"""Offline contracts for L-EXO40; all model and referee calls are mocked."""
import copy
import importlib.util
import json
from pathlib import Path
import os
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, os.path.dirname(os.path.dirname(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(__file__)), 'council'))
import exoplanet
import autoloop
import import_got
import validate
from lorelib import ROOT, load, dump


def sheet():
    return {'schema': 'cpore.derivation/1', 'world': 'test_exo', 'real': {
        'mass_earth': 1, 'radius_earth': 1, 'gravity_g': 1,
        'star_luminosity_lsun': 1, 'semi_major_axis_au': 1, 'teq_k': 278.3,
    }, 'chain': [dict(key=k, value={'class': 'water_carbon'} if k == 'biochemistry' else 'test',
                       formula_or_source='test source', inputs=['real.mass_earth'], confidence='speculative')
                 for k in exoplanet.CHAIN_KEYS], 'quantities': {
                     'gravity_g': dict(value=1, inputs={'mass_earth': 1, 'radius_earth': 1}, formula_or_source='M/R^2', confidence='derived'),
                     'teq_k': dict(value=278.3, inputs={'star_luminosity_lsun': 1, 'semi_major_axis_au': 1}, formula_or_source='radiative balance', confidence='derived')}}


class ExoplanetTests(unittest.TestCase):
    def test_because_multiple_keys_and_writing(self):
        for value in ['light', ' light, energy_source ', 'light;energy_source',
                      'light + energy_source', 'light and energy_source',
                      ['light', 'energy_source'], 'light, energy_source; hazards + day_locking and gravity_g']:
            with self.subTest(value=value):
                ch = dict(trait='test', because=value)
                before = copy.deepcopy(ch)
                self.assertEqual(exoplanet.validate_traits({'chains': [ch]}, sheet()), [])
                converted = import_got.convert_chain('test', 1, ch, {}, 0, 1, 'offline', '2026-11-24')
                self.assertIsInstance(converted['because'], list)
                self.assertEqual(exoplanet.validate_traits({'chains': [converted]}, sheet()), [])
                self.assertEqual(ch, before)

    def test_because_rejects_empty_malformed_and_names_unknown_keys(self):
        for value in [None, '', [], {}, 1, ['light', None], ['light', ['hazards']],
                      ['light', ''], 'light,,hazards', 'light +', ['light, hazards']]:
            with self.subTest(value=value):
                self.assertTrue(exoplanet.validate_traits({'chains': [{'because': value}]}, sheet()))
        for value in ['light, missing_one and missing_two', ['light', 'missing_one', 'missing_two']]:
            errors = exoplanet.validate_traits({'chains': [{'because': value}]}, sheet())
            self.assertIn('missing_one', errors[0])
            self.assertIn('missing_two', errors[0])
            self.assertNotIn("'light'", errors[0])

    def test_checked_state_labels_and_oxygen_alias(self):
        s = sheet()
        s['chain'][0]['value'] = {'class': 'probably_lifeless'}
        s['chain'][1]['value'] = {'choice': 'none'}
        s['real']['tidal_locking'] = 'likely'
        s['quantities']['o2_pct'] = {'value': 0}
        for key, value, unit in [('energy_source', 'none', 'energy_source'),
                                 ('real.tidal_locking', 'likely', 'lock_state'),
                                 ('biochemistry', 'probably_lifeless', 'habitability')]:
            fact = dict(claim='State label', value=value, unit=unit, provenance={'derivation_key': key})
            before = copy.deepcopy(fact)
            repaired, _ = exoplanet.repair_fact(fact, s)
            self.assertIsNotNone(repaired)
            self.assertNotIn('value', repaired)
            self.assertNotIn('unit', repaired)
            self.assertEqual(repaired['provenance']['derivation_key'], key)
            self.assertEqual(fact, before)
            fact['value'] = 'invented'
            self.assertIsNone(exoplanet.repair_fact(fact, s)[0])
        for value, expected in [(0, 'o2_pct'), (10, None)]:
            fact = dict(claim='Anoxic environment', value=value, unit='pO₂ %',
                        provenance={'derivation_key': 'oxygen'})
            repaired, _ = exoplanet.repair_fact(fact, s)
            self.assertEqual(repaired['provenance']['derivation_key'] if repaired else None, expected)

    def test_repair_units_ambiguity_unknowns_and_tolerance(self):
        s = sheet()
        s['quantities']['escape_velocity_m_s'] = dict(value=12000)
        for value, expected in [(12, 12000), ('12', 12000), (12.5, 12500)]:
            f, _ = exoplanet.repair_fact(dict(claim='Escape velocity', value=value, unit='km/s'), s)
            self.assertEqual(f['value'], expected)
            self.assertEqual(f['unit'], 'm/s')
            self.assertEqual(f['provenance']['derivation_key'], 'escape_velocity_m_s')
        s['real']['star_teff_k'] = 278.3
        s['real']['mass_earth'] = None
        for fact in [dict(claim='Unknown', value=1, unit='unknown'),
                     dict(claim='Mass', value=1, unit='M⊕'),
                     dict(claim='Temperature', unit='K'),
                     dict(claim='Gravity', value=float('nan'), unit='g'),
                     dict(claim='Gravity', value=True, unit='g'),
                     dict(claim='Gravity', value=1.1, unit='g'),
                     dict(claim='Equilibrium stellar temperature', value=278.3, unit='K'),
                     dict(claim='Life', value='state', unit='habitability')]:
            self.assertIsNone(exoplanet.repair_fact(fact, s)[0], fact)
        # Equalities apply to bounds too: a tiny mass cannot be laundered under an upper limit.
        s['real']['confidence'] = {'gravity_g': 'upper_limit'}
        self.assertIsNone(exoplanet.repair_fact(dict(claim='Gravity', value=.1, unit='g'), s)[0])
        s['real']['mass_earth'] = 1
        f, _ = exoplanet.repair_fact(dict(claim='Planet mass', value=1), s)
        self.assertEqual(f['provenance']['derivation_key'], 'real.mass_earth')
        f, _ = exoplanet.repair_fact(dict(claim='Unknown qualitative claim',
            provenance={'derivation_key': 'biochemistry'}), s)
        self.assertEqual(f['provenance']['derivation_key'], 'biochemistry')
        f, _ = exoplanet.repair_fact(dict(claim='Uncertain setting',
            provenance={'derivation_key': ['bad-key']}), s)
        self.assertEqual(f['provenance']['derivation_key'], 'chain')

    def test_sol_and_each_fallback_share_prompt_and_world_repair(self):
        for provider in ('sol', 'skeptic', 'qwen'):
            with self.subTest(provider=provider), tempfile.TemporaryDirectory() as d:
                s = sheet()
                w = dict(id='test_exo', kind='exoplanet', real=s['real'], name={'en': 'Test'},
                         system={'star': 'Sun', 'position': 'test', 'distance_ly_from_sol': 1},
                         derivation_file='lore/worlds/test_exo.derivation.json')
                os.makedirs(os.path.join(d, 'lore/worlds'))
                dump(s, os.path.join(d, w['derivation_file']))
                dump([], os.path.join(d, 'lore/references.json'))
                ctx = os.path.join(d, 'ctx.json'); dump(w, ctx)
                with patch.dict(os.environ, NAN_API_KEY='offline-test-placeholder',
                                LORE_CTX=ctx, LORE_RUNS_DIR=os.path.join(d, 'runs')):
                    spec = importlib.util.spec_from_file_location('offline_chair',
                        os.path.join(ROOT, 'tools/lore/council/council.py'))
                    council = importlib.util.module_from_spec(spec)
                    # ROOT is imported from lorelib during module loading.
                    with patch('lorelib.ROOT', d): spec.loader.exec_module(council)
                response = json.dumps(dict(facts=[dict(claim='Surface gravity', value=1, unit='g'),
                    dict(claim='Equilibrium temperature', value=278.3, unit='K', derivation_key='wrong'),
                    dict(claim='Planet mass', value=1, unit='M⊕', derivation_key='real.mass_earth'),
                    dict(claim='Surface gravity', value=99, unit='g', derivation_key='gravity_g')]))
                with patch.object(council, 'sol_chat', return_value=response if provider == 'sol' else '(failed)') as sol, \
                     patch.object(council, 'oc_chat', return_value=response if provider == 'skeptic' else '(failed)') as oc, \
                     patch.object(council, 'chat', return_value=response) as qwen:
                    doc = council._chair_ask('system', 'task')
                self.assertIn('real.mass_earth:', sol.call_args.args[1])
                self.assertIn('Example qualitative fact:', sol.call_args.args[1])
                self.assertEqual(oc.call_count, provider != 'sol')
                self.assertEqual(qwen.call_count, provider == 'qwen')
                dump(doc, os.path.join(d, 'chair_final.json'))
                with patch.object(autoloop, 'ROOT', d), patch.object(autoloop, 'log'):
                    self.assertEqual(autoloop.write_world(w, d), 3)
                self.assertEqual(exoplanet.validate_facts(load(os.path.join(d, 'lore/worlds/test_exo.json')), s), [])
                if provider == 'sol':
                    import subprocess
                    with patch.object(council.subprocess, 'run', return_value=
                                      subprocess.CompletedProcess([], 1, '', 'usage limit')) as run, \
                         patch.object(council.time, 'time', return_value=1000):
                        self.assertEqual(council.sol_chat('system', 'task'), '(failed)')
                        self.assertEqual(council.sol_chat('system', 'task'), '(failed)')
                        run.assert_called_once()
                    cooldown = os.path.join(d, 'sol_down_until')
                    self.assertEqual(float(Path(cooldown).read_text()), 4600)
                    os.remove(cooldown)
                    with patch.object(council.subprocess, 'run', side_effect=FileNotFoundError):
                        self.assertEqual(council.sol_chat('system', 'task'), '(failed)')

    def test_chair_facts_repaired_before_world_publication(self):
        s = sheet()
        w = dict(id='test_exo', kind='exoplanet', name={'en': 'Test'},
                 system={'star': 'Sun', 'position': 'test', 'distance_ly_from_sol': 1},
                 real=s['real'], derivation_file='lore/worlds/test_exo.derivation.json')
        facts = [dict(id='F1', claim='Surface gravity', value=1, unit='g'),
                 dict(id='F2', claim='Equilibrium temperature', value=278.3, unit='K', derivation_key='bogus'),
                 dict(id='F3', claim='Planet mass', value=1, unit='M⊕', derivation_key='real.mass_earth'),
                 dict(id='F4', claim='Surface gravity', value=99, unit='g', derivation_key='gravity_g'),
                 dict(id='F5', claim='Magic power', value=42, unit='watts'),
                 dict(id='F6', claim='Chemical redox supports metabolism'),
                 dict(id='F7', claim='An uncertain setting', derivation_key='bogus')]
        before = copy.deepcopy(facts)
        with tempfile.TemporaryDirectory() as d:
            os.makedirs(os.path.join(d, 'lore/worlds'))
            dump(s, os.path.join(d, w['derivation_file']))
            dump([], os.path.join(d, 'lore/references.json'))
            dump({'facts': facts}, os.path.join(d, 'chair_final.json'))
            with patch.object(autoloop, 'ROOT', d), patch.object(autoloop, 'log') as logs:
                self.assertEqual(autoloop.write_world(w, d), 5)
            doc = load(os.path.join(d, 'lore/worlds/test_exo.json'))
            self.assertEqual(exoplanet.validate_facts(doc, s), [])
            self.assertEqual([f['provenance']['derivation_key'] for f in doc['facts']],
                             ['gravity_g', 'teq_k', 'real.mass_earth', 'energy_source', 'chain'])
            self.assertTrue(logs.called)
            self.assertEqual(load(os.path.join(d, w['derivation_file'])), s)
        self.assertEqual(facts, before)

    def test_numeric_validation_cannot_hide_behind_chain_or_unknown(self):
        s = sheet()
        for key, value in [('chain', 1), ('biochemistry', '42'), ('real.missing', 1), ('teq_k', 999)]:
            world = dict(real=s['real'], facts=[dict(id='F1', value=value, unit='K',
                         provenance={'derivation_key': key})])
            self.assertTrue(exoplanet.validate_facts(world, s), key)

    def test_toisa_catalog_requires_honest_lifelessness_and_does_not_use_bad_age(self):
        seed = next(w for w in load(os.path.join(ROOT, 'tools/lore/council/worlds_seed.json'))
                    if w['id'] == 'exo_toisa_561b')
        catalog = exoplanet.derivation_catalog(seed)
        self.assertEqual(set(catalog['options']['biochemistry']), {'probably_lifeless'})
        choices = dict({k: dict(value=next(iter(v)), reason='Offline conditional scenario.')
                        for k, v in catalog['options'].items()}, violation=None)
        choices['tides']['value'] = 'rocky'
        # Replay the contradictory choices seen before fix 2: dependencies are
        # code-owned, so they cannot keep a hot global biosphere alive.
        choices['biochemistry']['value'] = 'silicon_hot'
        choices['solvent_temperature']['value'] = 'silicon_hot'
        choices['energy_source']['value'] = 'chemical'
        doc = exoplanet.assemble_sheet(seed, choices)
        self.assertEqual(doc['chain'][0]['value']['class'], 'probably_lifeless')
        self.assertEqual(doc['chain'][2]['value']['choice'], 'unknown')
        self.assertEqual(doc['chain'][1]['value']['choice'], 'none')
        self.assertIsNone(doc['chain'][5]['value']['locks_within_stellar_age_under_scenario'])
        self.assertEqual(doc['real'], seed['real'])

    def test_computed_dry_run_three_biochemistries(self):
        seeds = load(os.path.join(ROOT, 'tools/lore/council/worlds_seed.json'))
        for cls in ('water_carbon', 'silicon_hot', 'probably_lifeless'):
            seed = next(w for w in seeds if w.get('kind') == 'exoplanet'
                        and w['biochem_hint']['class'] == cls)
            before = copy.deepcopy(seed)
            def model(catalog):
                response = {k: {'value': cls if k == 'biochemistry' else next(iter(v)),
                                'reason': 'Conditional hypothesis for referee review.'}
                            for k, v in catalog['options'].items()}
                response['pressure']['value'] = 'dense'
                response['atmosphere']['value'] = 'nitrogen'
                response['oxygen']['value'] = 'anoxic'
                response['thermal']['value'] = 'radiative_proxy'
                response['exobase']['value'] = 'hot_extended'
                response['tides']['value'] = 'rocky'
                response['solvent_temperature']['value'] = cls
                response['violation'] = None
                return response
            with patch('exoplanet.choose', side_effect=model, create=True) as mock:
                doc = exoplanet.derive_sheet(seed, exoplanet.choose)
            self.assertEqual(mock.call_count, 1)
            self.assertEqual(doc['world'], seed['id'])
            self.assertEqual(doc['real'], before['real'])
            self.assertEqual(seed, before)
            self.assertEqual(doc['chain'][0]['value']['class'], cls)
            self.assertEqual(exoplanet.validate_sheet(doc, seed['real']), [])
            self.assertIn('escape_velocity_m_s', doc['quantities'])

    def test_choices_cannot_supply_physics_or_links(self):
        seed = dict(id='test', real=sheet()['real'])
        catalog = exoplanet.derivation_catalog(seed)
        response = {k: dict(value=next(iter(v)), reason='A conditional assumption.')
                    for k, v in catalog['options'].items()}
        response['violation'] = None
        for field, value in [('world', 'wrong'), ('real', {}), ('quantities', {}),
                             ('inputs', ['real.invented'])]:
            with self.assertRaises(ValueError):
                exoplanet.assemble_sheet(seed, dict(response, **{field: value}))
        for value in (99, 'invented'):
            bad = copy.deepcopy(response); bad['pressure']['value'] = value
            with self.assertRaises(ValueError): exoplanet.assemble_sheet(seed, bad)
        bad = copy.deepcopy(response); bad['pressure']['inputs'] = ['real.invented']
        with self.assertRaises(ValueError): exoplanet.assemble_sheet(seed, bad)

    def test_every_scenario_is_computed_and_checker_rejects_tampering(self):
        seed = dict(id='test', real=dict(sheet()['real'], star_teff_k=5772,
                    star_mass_msun=1, star_age_gyr=4.5))
        catalog = exoplanet.derivation_catalog(seed)
        baseline = {k: dict(value=next(iter(v)), reason='Conditional scenario for L-EXO40.')
                    for k, v in catalog['options'].items()}
        baseline['violation'] = None
        for key in ('pressure', 'atmosphere', 'oxygen', 'thermal', 'radiative', 'exobase', 'tides'):
            for option in catalog['options'][key]:
                choices = copy.deepcopy(baseline)
                for k, v in dict(pressure='dense', atmosphere='nitrogen', oxygen='oxygenated',
                                 thermal='greenhouse_proxy', exobase='warm_compact', tides='rocky').items():
                    choices[k]['value'] = v
                choices[key]['value'] = option
                doc = exoplanet.assemble_sheet(seed, choices)
                self.assertEqual(exoplanet.validate_sheet(doc, seed['real']), [], (key, option))
                bad = copy.deepcopy(doc)
                bad['quantities']['stellar_peak_wavelength_m']['value'] = 0
                self.assertTrue(exoplanet.validate_sheet(bad, seed['real']))
                for qkey, quantity in doc['quantities'].items():
                    if isinstance(quantity['value'], (int, float)):
                        bad = copy.deepcopy(doc)
                        bad['quantities'][qkey]['value'] = quantity['value'] * 2 + 10
                        self.assertTrue(exoplanet.validate_sheet(bad, seed['real']), qkey)

    def test_missing_data_stays_unknown_and_inconsistent_seed_fails_before_model(self):
        seed = dict(id='unknown', real={})
        def choose(catalog):
            return dict({k: dict(value=next(iter(v)), reason='Insufficient measured data.')
                         for k, v in catalog['options'].items()}, violation=None)
        doc = exoplanet.derive_sheet(seed, choose)
        self.assertTrue(all(q['value'] is None for q in doc['quantities'].values()))
        archive_only = dict(id='archive', real={'teq_k': 50})
        def archived_thermal(catalog):
            choices = choose(catalog)
            choices['thermal']['value'] = 'radiative_proxy'
            return choices
        archived = exoplanet.derive_sheet(archive_only, archived_thermal)
        self.assertIsNone(archived['quantities']['teq_k']['value'])
        self.assertEqual(archived['quantities']['temperature_k']['value'], 50)
        inconsistent = dict(id='bad', real=dict(sheet()['real'], teq_k=10))
        with patch('exoplanet.choose', create=True) as mock:
            with self.assertRaisesRegex(ValueError, 'seed data needs review'):
                exoplanet.derive_sheet(inconsistent, mock)
            mock.assert_not_called()

    def test_eleven_failed_seeds_have_offline_physics_paths(self):
        ids = ('exo_glisa_12b', 'exo_kepleria_1649c', 'exo_keplera_442b', 'exo_proxima_bruma',
               'exo_toya_700d', 'exo_trapista_1e', 'exo_trapista_1f', 'exo_tegarda_b',
               'exo_gejo_1214b', 'exo_geyota_9827d', 'exo_kadosbe')
        seeds = {w['id']: w for w in load(os.path.join(ROOT, 'tools/lore/council/worlds_seed.json'))}
        for wid in ids:
            def choose(catalog):
                return dict({k: dict(value=next(iter(v)), reason='Offline physics path, not referee approval.')
                             for k, v in catalog['options'].items()}, violation=None)
            doc = exoplanet.derive_sheet(seeds[wid], choose)
            self.assertEqual(exoplanet.validate_sheet(doc, seeds[wid]['real']), [], wid)

    def test_council_stage_requires_referee_acceptance_before_publication(self):
        import importlib.util
        import json
        seed = dict(id='test_exo', kind='exoplanet', real=sheet()['real'])
        catalog = exoplanet.derivation_catalog(seed)
        choices = dict({k: dict(value=next(iter(v)), reason='Offline conditional scenario.')
                        for k, v in catalog['options'].items()}, violation=None)
        for accepted in (False, True):
            with tempfile.TemporaryDirectory() as d:
                ctx = os.path.join(d, 'ctx.json'); dump(seed, ctx)
                runs = os.path.join(d, 'runs')
                with patch.dict(os.environ, NAN_API_KEY='offline-test-placeholder',
                                LORE_CTX=ctx, LORE_RUNS_DIR=runs):
                    spec = importlib.util.spec_from_file_location('offline_council',
                        os.path.join(ROOT, 'tools/lore/council/council.py'))
                    council = importlib.util.module_from_spec(spec)
                    spec.loader.exec_module(council)
                target = os.path.join(d, 'lore/worlds/test_exo.derivation.json')
                os.makedirs(os.path.dirname(target))
                def ask(role, system, user, **kwargs):
                    self.assertFalse(os.path.exists(target))
                    if role == 'physicist':
                        self.assertIn('CATALOG:', user)
                        return json.dumps(choices)
                    self.assertEqual(role, 'astrobio')
                    return json.dumps(dict(accepted=accepted, fixes=[] if accepted else ['Reconsider the biosphere.']))
                with patch.object(council, 'ROOT', d), patch.object(council, 'ask', side_effect=ask) as mock:
                    self.assertEqual(council.derivation_main(), 0 if accepted else 1)
                self.assertEqual(mock.call_count, 2 if accepted else 6)
                self.assertEqual(os.path.exists(target), accepted)
                if accepted:
                    self.assertEqual(exoplanet.validate_sheet(load(target), seed['real']), [])
                    self.assertTrue(load(os.path.join(runs, 'derivation_referee.json'))['accepted'])

    def test_new_physics_reference_values_and_unknown_numeric_input(self):
        self.assertAlmostEqual(exoplanet.calculate('escape_velocity_m_s', dict(mass_earth=1, radius_earth=1)), 11178, delta=2)
        self.assertEqual(exoplanet.calculate('insolation_from_orbit_searth', dict(star_luminosity_lsun=1, semi_major_axis_au=2)), .25)
        self.assertAlmostEqual(exoplanet.calculate('stellar_peak_wavelength_m', dict(star_teff_k=5772)), 5.02e-7, delta=1e-9)
        with self.assertRaisesRegex(ValueError, 'unknown numeric inputs'):
            exoplanet.calculate('gravity_g', dict(mass_earth=1, radius_earth=1, biochem_hint=1))

    def test_sheet_and_physical_contradiction(self):
        s = sheet()
        self.assertEqual(exoplanet.validate_sheet(s, s['real']), [])
        s['quantities']['gravity_g'] = dict(value=3, inputs={'mass_earth': 1, 'radius_earth': 1},
            formula_or_source='M/R^2', confidence='derived')
        self.assertTrue(any('gravity_g' in e for e in exoplanet.validate_sheet(s, s['real'])))

    def test_limits(self):
        s = sheet(); s['real']['gravity_g'] = 3
        s['real']['confidence'] = {'gravity_g': 'upper_limit'}
        self.assertEqual(exoplanet.validate_sheet(s, s['real']), [])
        s['real']['confidence']['gravity_g'] = 'measured_minimum'
        self.assertTrue(exoplanet.validate_sheet(s, s['real']))

    def test_real_block_and_chain_contract(self):
        s = sheet(); real = copy.deepcopy(s['real']); s['real']['mass_earth'] = 2
        self.assertTrue(any('real' in e for e in exoplanet.validate_sheet(s, real)))
        s = sheet(); s['chain'].reverse()
        self.assertTrue(exoplanet.validate_sheet(s, s['real']))
        s = sheet(); s['chain'][0].pop('confidence')
        self.assertTrue(exoplanet.validate_sheet(s, s['real']))
        s = sheet(); s['violation'] = [{}, {}]
        self.assertTrue(exoplanet.validate_sheet(s, s['real']))

    def test_calculations(self):
        s = sheet()
        cases = {'scale_height_m': ({'temperature_k': 288, 'molar_mass_g_mol': 28.97, 'gravity_g': 1}, 8429),
                 'water_boiling_k': ({'pressure_bar': 1.01325}, 373.15),
                 'jeans_parameter': ({'temperature_k': 1000, 'molecular_mass_u': 2, 'mass_earth': 1, 'radius_earth': 1}, 15.05)}
        for key, (inputs, value) in cases.items():
            s['quantities'][key] = dict(value=value, inputs=inputs, confidence='derived', formula_or_source='test')
            self.assertEqual(exoplanet.validate_sheet(s, s['real']), [], key)
            s['quantities'][key]['value'] *= 2
            self.assertTrue(exoplanet.validate_sheet(s, s['real']), key)
            del s['quantities'][key]

    def test_oxygen(self):
        s = sheet()
        s['quantities']['oxygen'] = dict(value={'o2_pct': 15, 'pressure_bar': 1, 'po2_bar': .15,
            'flame': True, 'wildfire': False, 'wet_wildfire': False, 'open_fire': False, 'underwater': False},
            inputs=['real.mass_earth'], confidence='estimated', formula_or_source='D-28')
        self.assertTrue(any('flame' in e for e in exoplanet.validate_sheet(s, s['real'])))
        s['quantities']['oxygen']['value']['flame'] = False
        self.assertEqual(exoplanet.validate_sheet(s, s['real']), [])

    def test_because(self):
        c = {'chains': [{'trait': 'sturdy legs', 'because': 'gravity_pressure'}]}
        self.assertEqual(exoplanet.validate_traits(c, sheet()), [])
        c['chains'][0].pop('because')
        self.assertTrue(exoplanet.validate_traits(c, sheet()))
        c['chains'][0]['because'] = 'invented'
        self.assertTrue(exoplanet.validate_traits(c, sheet()))

    def test_quota(self):
        seeds = load(os.path.join(ROOT, 'tools/lore/council/worlds_seed.json'))
        q = exoplanet.quota_report(seeds, {})
        self.assertEqual(q['hint']['counts']['water_carbon'], 13)
        self.assertEqual(q['hint']['silicon'], 11)
        self.assertTrue(q['hint']['passes'])
        self.assertFalse(q['derived']['complete'])
        exos = [w for w in seeds if w.get('kind') == 'exoplanet']
        sheets = {w['id']: sheet() for w in exos}
        q = exoplanet.quota_report(exos, sheets)
        self.assertFalse(q['derived']['passes'])
        self.assertTrue(q['derived']['complete'])

    def test_context_and_doi(self):
        w = next(w for w in load(os.path.join(ROOT, 'tools/lore/council/worlds_seed.json')) if w.get('kind') == 'exoplanet' and w.get('seed_refs'))
        with tempfile.TemporaryDirectory() as d:
            ctx, _ = autoloop.build_ctx(w, d)
        for k in ('real', 'biochem_hint', 'exo_kind', 'derivation_file', 'species'):
            self.assertEqual(ctx[k], w[k])
        self.assertEqual(import_got.csl_from_spec(w['seed_refs'][0])['DOI'], w['seed_refs'][0]['doi'])
        self.assertIn('probably lifeless', ctx['canon_text'])

    def test_kind_schema(self):
        w = load(os.path.join(ROOT, 'lore/worlds/primigenia.json'))
        w.update(kind='exoplanet', real={}, derivation_file='lore/worlds/primigenia.derivation.json', exo_kind='test')
        self.assertEqual(validate.schema_errors(w, load(os.path.join(ROOT, 'lore/schema/world.schema.json')), 'test'), [])

    def test_write_world_preserves_measurements_and_sheet(self):
        w = dict(id='test_exo', kind='exoplanet', name={'en': 'Test'}, system={'star': 'Sun', 'position': 'test', 'distance_ly_from_sol': 1},
                 real=sheet()['real'], derivation_file='lore/worlds/test_exo.derivation.json')
        with tempfile.TemporaryDirectory() as d:
            os.makedirs(os.path.join(d, 'lore/worlds'))
            dump(sheet(), os.path.join(d, w['derivation_file']))
            dump({'facts': []}, os.path.join(d, 'chair_final.json'))
            with patch.object(autoloop, 'ROOT', d), patch.object(autoloop, 'add_refs', return_value=[]):
                dump([], os.path.join(d, 'lore/references.json'))
                autoloop.write_world(w, d)
            doc = load(os.path.join(d, 'lore/worlds/test_exo.json'))
            self.assertEqual(doc['real'], w['real'])
            self.assertIn('DERIVATION', Path(d, 'planet_canon.md').read_text())

    def test_invalid_numbers_and_domains_fail(self):
        for key, inputs in [('gravity_g', {'mass_earth': -1, 'radius_earth': 1}),
                            ('teq_k', {'star_luminosity_lsun': 1, 'semi_major_axis_au': 1, 'albedo': 2}),
                            ('water_boiling_k', {'pressure_bar': 250})]:
            with self.assertRaises(ValueError): exoplanet.calculate(key, inputs)
        self.assertAlmostEqual(exoplanet.calculate('water_boiling_k', {'pressure_bar': 29.4}), 506.0, delta=2)
        s = sheet(); s['quantities']['gravity_g']['value'] = float('nan')
        self.assertTrue(exoplanet.validate_sheet(s, s['real']))
        s = sheet(); s['quantities']['gravity_g']['inputs']['mass_earth'] = 2
        self.assertTrue(any('input mass_earth' in e for e in exoplanet.validate_sheet(s, s['real'])))

    def test_limit_on_quantity_and_bounded_mass(self):
        s = sheet(); s['real']['mass_earth'] = 3; s['real']['gravity_g'] = 3
        s['real']['confidence'] = {'mass_earth': 'upper_limit', 'gravity_g': 'upper_limit'}
        self.assertEqual(exoplanet.validate_sheet(s, s['real']), [])
        s['quantities']['gravity_g']['value'] = 4
        self.assertTrue(exoplanet.validate_sheet(s, s['real']))

    def test_missing_computable_quantity_and_unknown_links(self):
        s = sheet(); s['quantities'].pop('gravity_g')
        self.assertTrue(any('required' in e for e in exoplanet.validate_sheet(s, s['real'])))
        s = sheet(); s['chain'][0]['inputs'] = ['quantities.absent']
        self.assertTrue(any('unknown input' in e for e in exoplanet.validate_sheet(s, s['real'])))
        s['chain'][0]['inputs'] = ['quantities.teq_k', 'gravity_pressure']
        self.assertEqual(exoplanet.validate_sheet(s, s['real']), [])

    def test_one_declared_violation_only(self):
        s = sheet(); v = dict(what='test', why='test', where_it_shows_in_play='test')
        s['violation'] = v
        self.assertEqual(exoplanet.validate_sheet(s, s['real']), [])
        s['chain'][0]['violation'] = v
        self.assertTrue(any('more than one' in e for e in exoplanet.validate_sheet(s, s['real'])))

    def test_malformed_sheet_reports_errors(self):
        for s in ([], {}, dict(sheet(), chain={}), dict(sheet(), quantities=[])):
            self.assertTrue(exoplanet.validate_sheet(s, sheet()['real']))
        s = sheet(); s['quantities']['gravity_g'] = 'oops'
        # Invalid item structure must be a reported error rather than a crash.
        self.assertTrue(exoplanet.validate_sheet(s, s['real']))

    def test_oxygen_boundaries(self):
        for pct in (0, 15.99, 16, 17.99, 18, 25, 25.01):
            for underwater in (False, True):
                s = sheet()
                v = dict(o2_pct=pct, pressure_bar=2, po2_bar=pct/50, underwater=underwater,
                         flame=pct >= 16 and not underwater, wildfire=pct >= 18 and not underwater,
                         wet_wildfire=pct > 25 and not underwater, open_fire=pct >= 18 and not underwater)
                s['quantities']['oxygen'] = dict(value=v, inputs=['gravity_pressure'], formula_or_source='D-28 starting values', confidence='estimated')
                self.assertEqual(exoplanet.validate_sheet(s, s['real']), [], (pct, underwater))
                v['po2_bar'] += 1
                self.assertTrue(exoplanet.validate_sheet(s, s['real']))
        s['quantities']['oxygen']['value'] = {}
        self.assertTrue(exoplanet.validate_sheet(s, s['real']))

    def test_import_preserves_because(self):
        fixture = os.path.join(ROOT, 'tools/lore/tests/fixtures/got')
        graph = load(os.path.join(fixture, 'graph.json'))
        for chains in graph['chains'].values():
            for chain in chains: chain['because'] = 'gravity_pressure'
        docs = import_got.build(graph, fixture, 'test', '2026-11-21', 'test_exo')
        for c in docs.values():
            self.assertTrue(all(ch['because'] == ['gravity_pressure'] for ch in c['chains']))

    def test_merge_normalises_legacy_because_without_mutating_input(self):
        fixture = os.path.join(ROOT, 'tools/lore/tests/fixtures/got')
        graph = load(os.path.join(fixture, 'graph.json'))
        doc = next(iter(import_got.build(graph, fixture, 'test', '2026-11-21', 'test_exo').values()))
        for ch in doc['chains']: ch['because'] = 'light, energy_source'
        before = copy.deepcopy(doc)
        merged, _ = import_got.merge(doc, copy.deepcopy(doc), '2026-11-24', 'offline')
        self.assertTrue(all(ch['because'] == ['light', 'energy_source'] for ch in merged['chains']))
        self.assertEqual(doc, before)

    def test_kadusta_files_and_recovered_facts(self):
        world = load(os.path.join(ROOT, 'lore/worlds/exo_kadusta_22b.json'))
        s = load(os.path.join(ROOT, world['derivation_file']))
        self.assertEqual(exoplanet.validate_sheet(s, world['real']), [])
        self.assertEqual(exoplanet.validate_facts(world, s), [])
        facts = {f['id']: f for f in world['facts']}
        self.assertTrue({'F21', 'F14', 'F17'} <= facts.keys())
        self.assertNotIn('F4', facts)  # Its only reference was rejected.
        self.assertEqual(facts['F17']['provenance']['derivation_key'], 'o2_pct')
        for fid in ['F21', 'F14']:
            self.assertNotIn('value', facts[fid])
            self.assertNotIn('unit', facts[fid])
        creatures = [load(p) for p in Path(ROOT, 'lore/creatures').glob('*.json')
                     if load(p).get('world') == world['id']]
        self.assertEqual(len(creatures), 4)
        schema = load(os.path.join(ROOT, 'lore/schema/creature.schema.json'))
        for c in creatures:
            self.assertEqual(exoplanet.validate_traits(c, s), [])
            self.assertEqual(validate.schema_errors(c, schema, c['id']), [])
            self.assertTrue(all(isinstance(ch['because'], list) for ch in c['chains']))

    def test_validator_integration_and_sidecar_readers(self):
        import shutil
        import render
        with tempfile.TemporaryDirectory() as d:
            shutil.copytree(os.path.join(ROOT, 'lore'), os.path.join(d, 'lore'))
            baseline, warnings = validate.validate_all(d)
            world = load(os.path.join(d, 'lore/worlds/primigenia.json'))
            wid = world['id'] = 'test_exo'
            world.update(kind='exoplanet', real=sheet()['real'], derivation_file='lore/worlds/test_exo.derivation.json')
            for f in world['facts']:
                f['refs'] = ['balbi_frank_2023_oxygen_bottleneck']
                f.pop('value', None)
                f.pop('unit', None)
                f['provenance'] = {'derivation_key': 'gravity_pressure'}
            wp = os.path.join(d, 'lore/worlds/test_exo.json')
            dp = os.path.join(d, world['derivation_file'])
            dump(world, wp); dump(sheet(), dp)
            errors, warns = validate.validate_all(d)
            self.assertEqual(errors, baseline)
            self.assertEqual(warns, warnings)
            self.assertIn('docs/lore/worlds/test_exo.md', render.render_all(d))
            world['facts'][0].update(value=2, provenance={'derivation_key': 'real.mass_earth'})
            dump(world, wp)
            self.assertTrue(any('numeric fact contradicts' in e for e in validate.validate_all(d)[0]))
            creature = load(os.path.join(d, 'lore/creatures/ecolumbre.json'))
            creature['world'] = wid
            dump(creature, os.path.join(d, 'lore/creatures/ecolumbre.json'))
            self.assertTrue(any('needs because' in e for e in validate.validate_all(d)[0]))
            os.remove(dp)
            self.assertTrue(any('missing or invalid derivation' in e for e in validate.validate_all(d)[0]))

    def test_offline_cli_does_not_launch_subprocesses(self):
        with tempfile.TemporaryDirectory() as d, patch.object(autoloop, 'RUNS', d), \
                patch.object(sys, 'argv', ['autoloop', '--only', 'exo_trapista_1e', '--dry-run']), \
                patch.object(autoloop, 'process', side_effect=AssertionError('no council allowed')), \
                patch.object(autoloop, 'git', side_effect=AssertionError('no git mutations allowed')):
            # Use a real seed id, without assuming a spelling convention.
            w = next(w for w in load(os.path.join(ROOT, 'tools/lore/council/worlds_seed.json')) if w.get('kind') == 'exoplanet')
            sys.argv[2] = w['id']
            autoloop.main()
            self.assertTrue(os.path.exists(os.path.join(d, w['id'], 'ctx.json')))

    def test_teq_explicit_assumptions_and_mismatch(self):
        s = sheet(); s['real']['teq_k'] = 234
        s['quantities']['teq_k']['value'] = 234
        s['quantities']['teq_k']['inputs']['albedo'] = .5
        self.assertEqual(exoplanet.validate_sheet(s, s['real']), [])
        s['quantities']['teq_k']['inputs']['albedo'] = 0
        self.assertTrue(any('teq_k' in e for e in exoplanet.validate_sheet(s, s['real'])))
        self.assertAlmostEqual(exoplanet.calculate('teq_k', dict(star_luminosity_lsun=1, semi_major_axis_au=1, redistribution_factor=4)), 393.58, delta=.1)

    def test_quota_at_boundaries_and_per_batch(self):
        worlds = [dict(id=str(i), kind='exoplanet', batch=2, biochem_hint={'class': 'water_carbon' if i < 16 else 'silicon_hot' if i < 20 else 'silicon_cold' if i < 24 else 'ammonia_carbon'}) for i in range(40)]
        sheets = {}
        for w in worlds:
            s = sheet(); s['chain'][0]['value'] = w['biochem_hint']; sheets[w['id']] = s
        self.assertTrue(exoplanet.quota_report(worlds, sheets)['derived']['passes'])
        sheets['24']['chain'][0]['value'] = {'class': 'water_carbon'}
        self.assertFalse(exoplanet.quota_report(worlds, sheets)['derived']['passes'])
        worlds[0]['batch'] = 3
        q = exoplanet.quota_report(worlds, sheets)
        self.assertEqual(q['by_batch']['3']['hint']['total'], 1)

    def test_seed_immutability_in_integration(self):
        import shutil
        with tempfile.TemporaryDirectory() as d:
            shutil.copytree(os.path.join(ROOT, 'lore'), os.path.join(d, 'lore'))
            os.makedirs(os.path.join(d, 'tools/lore/council'))
            world = load(os.path.join(d, 'lore/worlds/primigenia.json'))
            world.update(kind='exoplanet', real=sheet()['real'], derivation_file='lore/worlds/primigenia.derivation.json')
            seed = dict(id='primigenia', kind='exoplanet', real=copy.deepcopy(world['real']), biochem_hint={'class': 'ammonia_carbon'})
            seed['real']['mass_earth'] = 2
            dump([seed], os.path.join(d, 'tools/lore/council/worlds_seed.json'))
            dump(world, os.path.join(d, 'lore/worlds/primigenia.json'))
            s = sheet(); s['world'] = 'primigenia'; dump(s, os.path.join(d, world['derivation_file']))
            self.assertTrue(any('contradicts immutable seed' in e for e in validate.validate_all(d)[0]))

    def test_all_existing_worlds_keep_the_baseline(self):
        errors, warnings = validate.validate_all(ROOT)
        self.assertEqual(errors, [])
        self.assertEqual(len(warnings), 47)

    def test_world_cannot_hide_second_violation(self):
        s = sheet(); v = dict(what='test', why='test', where_it_shows_in_play='test')
        s['violation'] = v
        w = dict(real=s['real'], facts=[dict(id='F1', provenance={'derivation_key': 'light', 'violation': v})])
        self.assertTrue(any('more than one violation' in e for e in exoplanet.validate_facts(w, s)))

"""Offline exoplanet derivation contract and physics checks (L-EXO40).

Tolerances: 5% gravity/scale height/Jeans and 2 K boiling (rounding and
saturation-curve rounding); 15% Teq for heterogeneous archive albedo
conventions. Teq uses full redistribution, Bond albedo 0 unless stated.
These are validator tolerances, not gameplay values.
"""
import math
import re
from collections import Counter

CHAIN_KEYS = ('biochemistry', 'energy_source', 'solvent_temperature', 'gravity_pressure',
              'light', 'day_locking', 'oxygen_oxidisers', 'hazards')
CONFIDENCES = ('measured', 'derived', 'estimated', 'speculative')
FRAME = """
EXOPLANET: follow lore/rules/derivation.md. Derive FORWARD from the immutable
real block. Python owns all checked numbers and identity; choose only offered
scenarios and write qualitative reasons, with honest uncertainty. biochem_hint is a
candidate, never a fact: water is not the default. Derive solvent and backbone
from temperature, pressure and available elements, explain silicon vs carbon.
First write and audit the derivation sheet, then the BIOSPHERE (producers,
energy budget, food web), then creatures. Say 'probably lifeless' honestly;
extremophiles, future life and exotic chemistry must be marked speculative.
Every creature trait needs because: [<derivation key>, ...], one or more keys. Biosphere
before characters; at most one named violation of known physics per world.
Oxygen gates per lore/rules/technosphere.md: flame >=16% outside water,
dry wildfire >=18%, wet wildfire >25%, open fire/metallurgy >=18%.
These thresholds are starting values, not measured laws. State pressure and
pO2, fuel moisture, alternative heat paths and uncertainty near thresholds.
"""


def _number(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)


def _matches(actual, expected, confidence='', tolerance=.05, absolute=.005):
    if _number(expected) and not _number(actual): return False
    if not (_number(actual) and _number(expected)):
        return actual == expected
    margin = max(absolute, abs(expected) * tolerance)
    if confidence == 'upper_limit':
        return actual <= expected + margin
    if confidence in ('measured_minimum', 'lower_limit'):
        return actual >= expected - margin
    return abs(actual - expected) <= margin


def calculate(key, inputs):
    """No eval: only explicit dimensional formulas; invalid domains fail closed."""
    fields = {
        'tidal_lock_timescale_s': {'mass_earth', 'radius_earth', 'star_mass_msun', 'semi_major_axis_au', 'initial_rotation_s', 'moment_coefficient', 'tidal_q', 'love_k2'},
        'gravity_g': {'mass_earth', 'radius_earth'},
        'escape_velocity_m_s': {'mass_earth', 'radius_earth'},
        'teq_k': {'star_luminosity_lsun', 'semi_major_axis_au', 'albedo', 'redistribution_factor'},
        'insolation_from_orbit_searth': {'star_luminosity_lsun', 'semi_major_axis_au'},
        'stellar_peak_wavelength_m': {'star_teff_k'},
        'scale_height_m': {'temperature_k', 'molar_mass_g_mol', 'gravity_g'},
        'water_boiling_k': {'pressure_bar'},
        'jeans_parameter': {'temperature_k', 'molecular_mass_u', 'mass_earth', 'radius_earth', 'exobase_radius_earth'},
    }
    if key not in fields: raise ValueError(f'unsupported quantity {key}')
    if not isinstance(inputs, dict) or set(inputs) - fields[key]:
        raise ValueError(f'{key}: unknown numeric inputs')
    def positive(k):
        v = inputs[k]
        if not _number(v) or v <= 0:
            raise ValueError(f'{k} must be positive')
        return v
    if key == 'tidal_lock_timescale_s':
        # Constant-Q order-of-magnitude despinning, no spin/orbit integration.
        mass = positive('mass_earth') * 5.9722e24
        radius = positive('radius_earth') * 6371000
        star = positive('star_mass_msun') * 1.98847e30
        orbit = positive('semi_major_axis_au') * 149597870700
        inertia = positive('moment_coefficient') * mass * radius**2
        omega = 2 * math.pi / positive('initial_rotation_s')
        return omega * orbit**6 * inertia * positive('tidal_q') / (3 * 6.67430e-11 * star**2 * positive('love_k2') * radius**5)
    if key == 'escape_velocity_m_s':
        return math.sqrt(2 * 9.80665 * 6371000 * positive('mass_earth') / positive('radius_earth'))
    if key == 'insolation_from_orbit_searth':
        return positive('star_luminosity_lsun') / positive('semi_major_axis_au') ** 2
    if key == 'stellar_peak_wavelength_m':
        return 2.897771955e-3 / positive('star_teff_k')
    if key == 'gravity_g':
        return positive('mass_earth') / positive('radius_earth') ** 2
    if key == 'teq_k':
        a = inputs.get('albedo', 0)
        if not _number(a) or not 0 <= a < 1:
            raise ValueError('albedo must be in [0, 1)')
        f = inputs.get('redistribution_factor', 1)
        if not _number(f) or not 1 <= f <= 4: raise ValueError('redistribution_factor must be in [1, 4]')
        # Stefan-Boltzmann radiative balance; Lsun, AU, sigma -> 278.3 K.
        return 278.3 * (positive('star_luminosity_lsun') * (1-a) * f) ** .25 / math.sqrt(positive('semi_major_axis_au'))
    if key == 'scale_height_m':
        # Ideal gas hydrostatic H = R T / (mu g); CODATA R, standard gravity.
        return 8.314462618 * positive('temperature_k') / (positive('molar_mass_g_mol') / 1000 * 9.80665 * positive('gravity_g'))
    if key == 'water_boiling_k':
        # IAPWS saturation-pressure correlation (1992 release), water critical
        # point 647.096 K / 22.064 MPa; invert monotonically, no steam-table API.
        p = positive('pressure_bar')
        if not .00611657 <= p <= 220.64:
            raise ValueError('water saturation requires 0.00611657–220.64 bar (triple to critical point)')
        lo, hi = 273.16, 647.096
        for _ in range(70):
            t = (lo + hi) / 2
            tau = 1 - t/647.096
            terms = zip((-7.85951783, 1.84408259, -11.7866497, 22.6807411, -15.9618719, 1.80122502),
                        (1, 1.5, 3, 3.5, 4, 7.5))
            pressure = 220.64 * math.exp(647.096/t * sum(c*tau**power for c, power in terms))
            if pressure < p: lo = t
            else: hi = t
        return (lo + hi) / 2
    if key == 'jeans_parameter':
        if 'radius_earth' in inputs and 'exobase_radius_earth' in inputs:
            raise ValueError('choose exactly one exobase radius input')
        # lambda = GMm/(kTr); Earth GM/r = g0 Rearth; CODATA u/k.
        return (9.80665 * 6371000 * positive('mass_earth') / positive('exobase_radius_earth' if 'exobase_radius_earth' in inputs else 'radius_earth') *
                positive('molecular_mass_u') * 1.66053906660e-27 / (1.380649e-23 * positive('temperature_k')))
    raise ValueError(f'unsupported quantity {key}')


def declared_violations(obj):
    found = []
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k == 'violation' and v is not None:
                found.extend(v if isinstance(v, list) else [v])
            else: found.extend(declared_violations(v))
    elif isinstance(obj, list):
        for v in obj: found.extend(declared_violations(v))
    return found


def validate_sheet(sheet, real):
    errors = []
    if not isinstance(real, dict): return ["real block must be an object"]
    if not isinstance(sheet, dict):
        return ['derivation must be an object']
    if sheet.get('schema') != 'cpore.derivation/1': errors.append('invalid derivation schema')
    if sheet.get('real') != real: errors.append('derivation real block contradicts fixed measurements')
    chain = sheet.get('chain', [])
    if not isinstance(chain, list) or [x.get('key') if isinstance(x, dict) else None for x in chain] != list(CHAIN_KEYS):
        errors.append('derivation chain keys missing or out of order'); chain = []
    quantities = sheet.get('quantities', {})
    if not isinstance(quantities, dict): errors.append('quantities must be an object'); quantities = {}
    keys = set(CHAIN_KEYS) | set(quantities)
    def item_check(item, key):
        if not isinstance(item, dict): errors.append(f'{key}: item must be an object'); return False
        for field in ('value', 'formula_or_source', 'inputs', 'confidence'):
            if field not in item: errors.append(f'{key}: missing {field}')
        if item.get('confidence') not in CONFIDENCES: errors.append(f'{key}: invalid confidence')
        if not isinstance(item.get('formula_or_source'), str) or not item['formula_or_source'].strip(): errors.append(f'{key}: missing formula or source')
        inputs = item.get('inputs')
        if not isinstance(inputs, (dict, list)) or not inputs: errors.append(f'{key}: inputs must be nonempty')
        if isinstance(inputs, list):
            for link in inputs:
                if not isinstance(link, str) or not (link in keys or link.startswith('real.') and link[5:] in real or link.startswith('quantities.') and link[11:] in quantities):
                    errors.append(f'{key}: unknown input {link}')
        return True
    for item in chain: item_check(item, item['key'])
    bio = chain[0].get('value') if chain else None
    if not isinstance(bio, dict) or bio.get('class') not in ('water_carbon', 'silicon_hot', 'silicon_cold', 'ammonia_carbon', 'sulfuric_acid_carbon', 'supercritical_fluid', 'liquid_sulfur', 'probably_lifeless'): errors.append('biochemistry needs a derived class')
    violations = declared_violations(sheet)
    if len(violations) > 1: errors.append('more than one violation')
    for v in violations:
        if not isinstance(v, dict) or not all(isinstance(v.get(k), str) and v[k].strip() for k in ('what', 'why', 'where_it_shows_in_play')):
            errors.append('violation needs what, why, where_it_shows_in_play')
    for key in ('gravity_g', 'teq_k'):
        needed = ('mass_earth', 'radius_earth') if key == 'gravity_g' else ('star_luminosity_lsun', 'semi_major_axis_au')
        computable = all(_number(real.get(k)) and real[k] > 0 for k in needed)
        if computable and (not isinstance(quantities.get(key), dict) or quantities[key].get('value') is None):
            errors.append(f'{key}: computable quantity is required')
        if computable and _number(real.get(key)):
            assumptions = quantities.get(key, {}).get('inputs', {}) if isinstance(quantities.get(key), dict) else {}
            thermal = {k: assumptions[k] for k in ('albedo', 'redistribution_factor') if isinstance(assumptions, dict) and k in assumptions} if key == 'teq_k' else {}
            fixed = {k: real[k] for k in needed}
            try: expected = calculate(key, {**fixed, **thermal})
            except (ValueError, TypeError): expected = calculate(key, fixed)
            confidence = real.get('confidence', {}).get(key, '')
            # A derived gravity inherits bounds on M and inverse R².
            if key == 'gravity_g' and not confidence.endswith('limit') and confidence != 'measured_minimum':
                mc, rc = (real.get('confidence', {}).get(k) for k in needed)
                if mc == 'upper_limit' or rc == 'measured_minimum': confidence = 'upper_limit'
                elif mc == 'measured_minimum' or rc == 'upper_limit': confidence = 'measured_minimum'
            # real[key] is the bound; calculated value must satisfy that bound.
            if not _matches(expected, real[key], confidence, .15 if key == 'teq_k' else .05):
                errors.append(f'real.{key}: contradicts recomputed value {expected:.5g}')
    for key, item in quantities.items():
        if not item_check(item, key): continue
        value, inputs = item.get('value'), item.get('inputs')
        if key in ('pressure_bar', 'molar_mass_g_mol', 'o2_pct', 'temperature_k'):
            option = dict(pressure_bar='pressure', molar_mass_g_mol='atmosphere',
                          o2_pct='oxygen', temperature_k='thermal')[key]
            try: allowed = derivation_catalog({'real': real})['options'][option]
            except ValueError as e:
                errors.append(str(e)); continue
            expected = allowed.get(item.get('scenario'))
            if key == 'temperature_k' and expected and expected['value'] is not None:
                teq = quantities.get('teq_k', {})
                teq_value = teq.get('value') if isinstance(teq, dict) else None
                if teq_value is None: teq_value = real.get('teq_k')
                expected = dict(expected, value=teq_value * expected['inputs']['factor'] if _number(teq_value) else None)
            if expected is None or value != expected['value']:
                errors.append(f'{key}: not an allowed code-generated scenario')
            continue
        if value is None: continue  # Explicitly unknown; explanation required above.
        if key == 'oxygen':
            try:
                pct, pressure = value['o2_pct'], value['pressure_bar']
                if not isinstance(value['underwater'], bool): raise ValueError('underwater must be boolean')
                if not _number(pct) or not 0 <= pct <= 100 or not _number(pressure) or pressure <= 0: raise ValueError('invalid oxygen or pressure')
                if not _matches(value['po2_bar'], pct/100*pressure): errors.append('oxygen: incorrect po2_bar')
                for field, expected in dict(flame=pct >= 16 and not value['underwater'], wildfire=pct >= 18 and not value['underwater'], wet_wildfire=pct > 25 and not value['underwater'], open_fire=pct >= 18 and not value['underwater']).items():
                    if not isinstance(value[field], bool) or value[field] != expected: errors.append(f'oxygen: {field} contradicts D-28 threshold')
            except (KeyError, TypeError, ValueError) as e: errors.append(f'oxygen: {e}')
            continue
        try:
            if not isinstance(inputs, dict): raise ValueError('numeric quantity needs named numeric inputs')
            # Inputs that repeat fixed measurements may not quietly change them.
            for k, v in inputs.items():
                if real.get(k) is not None and not _matches(v, real[k], real.get('confidence', {}).get(k, '')):
                    raise ValueError(f'input {k} contradicts real block')
            expected = calculate(key, inputs)
            if not _number(value) or not _matches(value, expected, tolerance=.15 if key == 'teq_k' else .05, absolute=2 if key == 'water_boiling_k' else 1e-12 if key == 'stellar_peak_wavelength_m' else .005):
                errors.append(f'{key}: contradicts recomputed value {expected:.5g}')
            if real.get(key) is not None and not _matches(value, real[key], real.get('confidence', {}).get(key, ''), .15 if key == 'teq_k' else .05):
                errors.append(f'{key}: contradicts real block')
        except (KeyError, TypeError, ValueError, OverflowError) as e: errors.append(f'{key}: {e}')
    return errors


def because_keys(value):
    """Read legacy strings and JSON lists without silently dropping invalid entries."""
    if isinstance(value, str):
        value = re.split(r'[,;+]|\s+and\s+', value.strip())
    if not isinstance(value, list) or not value or any(not isinstance(k, str) or not k.strip() for k in value):
        raise ValueError('because needs one or more derivation keys as a string or list')
    return [k.strip() for k in value]


def validate_traits(creature, sheet):
    keys = {i['key'] for i in sheet.get('chain', []) if isinstance(i, dict) and 'key' in i} | set(sheet.get('quantities', {}))
    errors = []
    for i, ch in enumerate(creature.get('chains', [])):
        try:
            unknown = [k for k in because_keys(ch.get('because')) if k not in keys]
            if unknown: errors.append(f'chains[{i}]: trait needs because derivation keys; unknown: {", ".join(repr(k) for k in unknown)}')
        except ValueError as e:
            errors.append(f'chains[{i}]: trait needs because: {e}')
    return errors


def quota_report(seeds, sheets):
    worlds = [w for w in seeds if w.get('kind') == 'exoplanet']
    def summary(classes):
        counts = Counter(c for c in classes if c)
        n = len(worlds); water = counts['water_carbon']; silicon = sum(v for k, v in counts.items() if k.startswith('silicon_'))
        return dict(counts=dict(sorted(counts.items())), total=n, present=sum(counts.values()),
                    complete=sum(counts.values()) == n, water_carbon=water, silicon=silicon,
                    passes=(bool(n) and water <= n*.4 and silicon >= n*.2 and counts['silicon_hot'] > 0 and counts['silicon_cold'] > 0) if sum(counts.values()) == n else None)
    derived = {}
    for wid, s in sheets.items():
        for item in s.get('chain', []):
            if item.get('key') == 'biochemistry' and isinstance(item.get('value'), dict): derived[wid] = item['value'].get('class')
    result = dict(hint=summary([w.get('biochem_hint', {}).get('class') for w in worlds]),
                  derived=summary([derived.get(w['id']) for w in worlds]))
    batches = {str(w.get('batch', 'unassigned')) for w in worlds}
    if len(batches) > 1:
        result['by_batch'] = {batch: quota_report([w for w in worlds if str(w.get('batch', 'unassigned')) == batch], sheets) for batch in sorted(batches)}
    return result


# Canonical units and conservative claim vocabulary. Conversion changes representation,
# never the underlying quantity. Unknown or ambiguous numeric claims are discarded.
FACT_QUANTITIES = {
    'gravity_g': ('g', ('gravity', 'gravedad')),
    'teq_k': ('K', ('equilibrium', 'equilibrio', 'teq')),
    'temperature_k': ('K', ('surface temperature', 'thermal proxy', 'temperatura superficial')),
    'escape_velocity_m_s': ('m/s', ('escape',)),
    'scale_height_m': ('m', ('scale height', 'altura de escala')),
    'water_boiling_k': ('K', ('boiling', 'ebullición')),
    'jeans_parameter': ('1', ('jeans',)),
    'insolation_from_orbit_searth': ('S⊕', ('insolation', 'irradiation', 'insolación')),
    'insolation_searth': ('S⊕', ('insolation', 'irradiation', 'insolación')),
    'stellar_peak_wavelength_m': ('m', ('wavelength', 'wien', 'longitud de onda')),
    'pressure_bar': ('bar', ('pressure', 'presión')),
    'molar_mass_g_mol': ('g/mol', ('molar mass', 'molecular weight')),
    'o2_pct': ('%', ('oxygen', 'o2', 'oxid', 'oxígeno')),
    'tidal_lock_timescale_s': ('s', ('locking timescale', 'despin', 'tiempo de bloqueo')),
    'mass_earth': ('M⊕', ('planet mass', 'mass bound', 'earth masses', 'masa')),
    'radius_earth': ('R⊕', ('radius', 'radio')),
    'density_gcc': ('g/cm3', ('density', 'densidad')),
    'distance_ly': ('ly', ('distance', 'distancia')),
    'orbital_period_d': ('d', ('orbital period', 'year', 'period', 'órbita')),
    'semi_major_axis_au': ('AU', ('semi-major', 'semimajor', 'orbital distance')),
    'eccentricity': ('1', ('eccentricity', 'excentricidad')),
    'star_teff_k': ('K', ('star', 'stellar', 'host', 'estrella')),
    'star_age_gyr': ('Gyr', ('age', 'edad')),
    'star_luminosity_lsun': ('L⊙', ('luminosity', 'luminosidad')),
    'star_mass_msun': ('M⊙', ('star mass', 'stellar mass', 'host mass')),
    'star_radius_rsun': ('R⊙', ('star radius', 'stellar radius', 'host radius')),
    'star_metallicity_dex': ('dex', ('metallicity', 'metalicidad')),
    'discovery_year': ('year', ('discovery', 'discovered', 'descubrim')),
}
CHAIN_WORDS = {
    'biochemistry': ('biochem', 'silicon', 'carbon', 'life', 'biosphere', 'bioquímica'),
    'energy_source': ('energy', 'metabol', 'redox', 'photosynth', 'energía'),
    'solvent_temperature': ('solvent', 'temperature', 'phase', 'thermal', 'temperatura'),
    'gravity_pressure': ('gravity', 'pressure', 'atmosphere', 'envelope', 'gravedad'),
    'light': ('light', 'spectrum', 'wavelength', 'sky', 'luz'),
    'day_locking': ('tidal', 'locking', 'dayside', 'nightside', 'terminator', 'rotation'),
    'oxygen_oxidisers': ('oxygen', 'oxid', 'fire', 'combust', 'oxígeno'),
    'hazards': ('hazard', 'escape', 'erosion', 'radiation', 'flare', 'evapor', 'peligro'),
}
UNIT_ALIASES = {
    'g': ('g', 1), 'g⊕': ('g', 1), 'g_earth': ('g', 1),
    'k': ('K', 1), 'kelvin': ('K', 1), 'm/s': ('m/s', 1), 'km/s': ('m/s', 1000),
    'm': ('m', 1), 'km': ('m', 1000), 'nm': ('m', 1e-9), 'μm': ('m', 1e-6),
    'bar': ('bar', 1), 'pa': ('bar', 1e-5), 'kpa': ('bar', .01),
    '%': ('%', 1), 'po₂%': ('%', 1), 'o2%': ('%', 1),
    's⊕': ('S⊕', 1), 's_earth': ('S⊕', 1),
    'm⊕': ('M⊕', 1), 'm_earth': ('M⊕', 1), 'r⊕': ('R⊕', 1), 'r_earth': ('R⊕', 1),
    'm⊙': ('M⊙', 1), 'r⊙': ('R⊙', 1), 'l⊙': ('L⊙', 1),
    'g/mol': ('g/mol', 1), 'g/cm3': ('g/cm3', 1), 'g/cm³': ('g/cm3', 1),
    'ly': ('ly', 1), 'au': ('AU', 1), 'gyr': ('Gyr', 1), 'dex': ('dex', 1),
    'd': ('d', 1), 'days': ('d', 1), 's': ('s', 1), 'year': ('year', 1),
    '1': ('1', 1), 'dimensionless': ('1', 1), 'e': ('1', 1),
}


def fact_key_descriptions(sheet):
    """Exact valid key inventory, also shared by repair and the chair prompt."""
    result = {'chain': 'Generic qualitative link to the audited derivation; no numeric claims.'}
    result.update({k: 'Qualitative ' + k.replace('_', ' ') + ' causal chain.' for k in CHAIN_KEYS})
    for k, q in sheet.get('quantities', {}).items():
        result[k] = f"{k.replace('_', ' ')}; value={q.get('value')!r}" + (
            f"; unit={FACT_QUANTITIES[k][0]}" if k in FACT_QUANTITIES else '')
    for k, v in sheet.get('real', {}).items():
        result['real.' + k] = f"Immutable archive {k.replace('_', ' ')}; value={v!r}" + (
            f"; unit={FACT_QUANTITIES[k][0]}" if k in FACT_QUANTITIES else '')
    return result


def repair_fact(fact, sheet):
    """Return (copy, reason) or (None, reason); never fabricate or replace numbers."""
    import copy
    out = copy.deepcopy(fact)
    key = out.get('provenance', {}).get('derivation_key')
    # The chair sometimes puts exact audited state labels in numeric fields.
    # Only these explicit field/unit pairs are representation repairs; arbitrary
    # strings and unverified prose must still fail the numeric checks below.
    state_fields = {'energy_source': ('energy_source', 'choice'),
                    'habitability': ('biochemistry', 'class'),
                    'lock_state': ('real.tidal_locking', None)}
    state = state_fields.get(out.get('unit')) if isinstance(out.get('unit'), str) else None
    if state and key == state[0] and isinstance(out.get('value'), str):
        if state[1] is None:
            expected = sheet.get('real', {}).get('tidal_locking')
        else:
            link = next((c for c in sheet.get('chain', []) if c.get('key') == key), {})
            expected = link.get('value', {}).get(state[1]) if isinstance(link.get('value'), dict) else None
        if out['value'] == expected:
            del out['value']
            del out['unit']
            return out, 'checked qualitative state label'
    if 'value' not in out and not out.get('unit'):
        if not isinstance(key, str) or key not in fact_key_descriptions(sheet):
            claim = out.get('claim', '').casefold()
            scores = {k: sum(word in claim for word in words) for k, words in CHAIN_WORDS.items()}
            key = max(scores, key=scores.get) if any(scores.values()) else 'chain'
        out.setdefault('provenance', {})['derivation_key'] = key
        return out, 'qualitative link'
    value = out.get('value')
    if isinstance(value, str):
        try: value = float(value)
        except ValueError: return None, 'value/unit fact has no checkable numeric value'
    if not _number(value): return None, 'non-finite or missing numeric value'
    unit = UNIT_ALIASES.get(str(out.get('unit', '')).casefold().replace(' ', ''))
    if out.get('unit') and unit is None: return None, 'unknown numeric unit'
    if key == 'oxygen' and unit and unit[0] == '%': key = 'o2_pct'
    claim = out.get('claim', '').casefold()
    candidates = []
    for candidate in list(sheet.get('quantities', {})) + ['real.' + k for k in sheet.get('real', {})]:
        field = candidate.removeprefix('real.')
        spec = FACT_QUANTITIES.get(field)
        if not spec: continue
        canonical, words = spec
        if unit and unit[0] != canonical: continue
        score = sum(word in claim for word in words)
        if not score and candidate != key: continue
        expected = (sheet['real'][field] if candidate.startswith('real.') else sheet['quantities'][field].get('value'))
        converted = value * (unit[1] if unit else 1)
        # Fact equality remains strict even for archive upper/lower bounds.
        if not _number(expected) or not _matches(converted, expected, absolute=1e-12): continue
        candidates.append((candidate == key, score, candidate, converted, canonical))
    if not candidates: return None, 'no matching checked quantity/value/unit'
    candidates.sort(key=lambda c: (c[0], c[1]), reverse=True)
    best = candidates[0]
    if len(candidates) > 1 and best[:2] == candidates[1][:2]:
        # A measured and computed copy of the same field is unambiguous.
        if any(c[2].removeprefix('real.') != best[2].removeprefix('real.')
               for c in candidates if c[:2] == best[:2]):
            return None, 'ambiguous numeric quantity'
    out['value'] = best[3]
    if unit: out['unit'] = best[4]
    out.setdefault('provenance', {})['derivation_key'] = best[2]
    return out, 'checked numeric link'


def validate_facts(world, sheet):
    """Facts use explicit keys; do not try to infer numbers out of prose."""
    errors = []
    if len(declared_violations(world)) + len(declared_violations(sheet)) > 1:
        errors.append('more than one violation across world and derivation')
    real = world.get('real', {})
    quantities = sheet.get('quantities', {})
    keys = set(quantities) | set(CHAIN_KEYS) | {'chain'} | {'real.' + k for k in real}
    for fact in world.get('facts', []):
        key = fact.get('provenance', {}).get('derivation_key')
        fid = fact.get('id')
        if not isinstance(key, str) or key not in keys:
            errors.append(f'{fid}: missing or invalid derivation_key'); continue
        if 'value' not in fact and not fact.get('unit'): continue
        repaired, reason = repair_fact(fact, sheet)
        if repaired is None or repaired['provenance']['derivation_key'] != key:
            errors.append(f'{fid}: numeric fact contradicts or lacks checked quantity ({reason})')
    return errors

BIOCHEMISTRIES = {
    'water_carbon': 'carbon in liquid water',
    'silicon_hot': 'silicates/siloxanes in hot mineral media',
    'silicon_cold': 'silanes in cryogenic solvents',
    'ammonia_carbon': 'carbon in liquid ammonia',
    'sulfuric_acid_carbon': 'carbon in concentrated sulfuric acid droplets',
    'supercritical_fluid': 'chemistry in a supercritical fluid',
    'liquid_sulfur': 'chemistry in liquid sulfur',
    'probably_lifeless': 'no supported biosphere',
}
CONTRACT = """
Return ONLY a JSON object of choices, NOT a derivation sheet. For EVERY key
in catalog.options return {"value": "OPTION_ID", "reason": "qualitative justification"}.
Also return "violation": null or {"what": str, "why": str, "where_it_shows_in_play": str}.
No other fields. Never supply world, real, quantities, inputs, formulas or numbers.
Use only offered option ids. The catalog contains conditional assumptions, not
measurements. Unknown is honest. Explain solvent phase feasibility, why the
backbone fits (silicon vs carbon), energy budget and hazards; do not assume life.
No temperature proxy establishes a surface or solvent temperature. Atmospheric
profiles must remain consistent with the measured atmosphere description.
One violation at most; the astrobiology referee must still accept the result.
"""


def _record(value, source, inputs, confidence='derived'):
    return dict(value=value, formula_or_source=source, inputs=inputs, confidence=confidence)


def computed_quantities(real):
    """Compute only from available data. Missing data stays unknown, not imputed."""
    specs = {
        'gravity_g': (('mass_earth', 'radius_earth'), 'g/g0 = M_earth / R_earth^2'),
        'escape_velocity_m_s': (('mass_earth', 'radius_earth'), 'sqrt(2*g0*R_earth*M/R)'),
        'teq_k': (('star_luminosity_lsun', 'semi_major_axis_au'),
                  '278.3 K * L^0.25 / sqrt(a); Bond albedo 0, full redistribution'),
        'insolation_from_orbit_searth': (('star_luminosity_lsun', 'semi_major_axis_au'), 'L/a^2'),
        'stellar_peak_wavelength_m': (('star_teff_k',), 'Wien displacement: 2.897771955e-3 m K / T'),
    }
    out = {}
    for key, (fields, formula) in specs.items():
        inputs = {k: real.get(k) for k in fields}
        if all(_number(v) and v > 0 for v in inputs.values()):
            out[key] = _record(calculate(key, inputs), formula, inputs)
            bounds = {k: real.get('confidence', {}).get(k) for k in fields}
            out[key]['input_confidence'] = bounds
            if any(v not in (None, 'measured', 'derived') for v in bounds.values()):
                out[key]['confidence'] = 'estimated'
            out[key]['caveat'] = 'Input bounds and estimates propagate; this is not an exact measurement.'
        else:
            out[key] = _record(None, 'Unknown: missing positive ' + ', '.join(fields), inputs, 'estimated')
    return out


def derivation_catalog(seed):
    """Small, explicit scenario grid; its numbers are starting hypotheses for L-EXO40."""
    real = seed['real']
    quantities = computed_quantities(real)
    options = {
        'pressure': {
            'unknown': _record(None, 'Pressure is not measured; no pressure-dependent claim.', ['real.atmosphere'] if 'atmosphere' in real else ['gravity_pressure'], 'estimated'),
        },
        'atmosphere': {
            'unknown': _record(None, 'No quantitative bulk mixture established by the seed.', ['gravity_pressure'], 'estimated'),
            'hydrogen': _record(2.016, 'Conditional H2-dominated bulk gas; trace detections do not fix bulk composition.', ['gravity_pressure'], 'speculative'),
            'nitrogen': _record(28.014, 'Conditional N2-dominated bulk gas; requires a retention and chemistry argument.', ['gravity_pressure'], 'speculative'),
            'carbon_dioxide': _record(44.01, 'Conditional CO2-dominated bulk gas; requires a chemistry argument.', ['gravity_pressure'], 'speculative'),
        },
        'oxygen': {
            'unknown': _record(None, 'No measured free oxygen abundance.', ['oxygen_oxidisers'], 'estimated'),
            'anoxic': _record(0, 'Conditional anoxic atmosphere; no oxygen-producing biosphere assumed.', ['oxygen_oxidisers'], 'speculative'),
            'oxygenated': _record(21, 'Speculative Earth-like oxygen fraction; requires sustained production and sinks.', ['oxygen_oxidisers'], 'speculative'),
        },
        'radiative': {
            'blackbody': dict(albedo=0, redistribution_factor=1, reason='Full redistribution, no reflection; conventional global radiative upper temperature.'),
            'reflective': dict(albedo=.3, redistribution_factor=1, reason='Earth-like Bond albedo scenario, not a measurement.'),
            'cloudy': dict(albedo=.6, redistribution_factor=1, reason='Reflective cloud scenario, not a measurement.'),
            'dayside': dict(albedo=0, redistribution_factor=2, reason='Dayside-only reradiation scenario.'),
            'substellar': dict(albedo=0, redistribution_factor=4, reason='Substellar limiting scenario, not a global mean.'),
        },
        'tides': {
            'unknown': dict(initial_rotation_s=None, moment_coefficient=None, tidal_q=None, love_k2=None,
                            reason='Unknown dissipation and initial spin; no locking timescale can be fixed.'),
            'rocky': dict(initial_rotation_s=86400, moment_coefficient=.33, tidal_q=100, love_k2=.3,
                          reason='L-EXO40 starting rocky-body dissipation and initial day; constant-Q despinning approximation, referee tests suitability.'),
            'giant': dict(initial_rotation_s=86400, moment_coefficient=.25, tidal_q=100000, love_k2=.5,
                          reason='L-EXO40 starting giant-body dissipation and initial day; constant-Q approximation, referee tests suitability.'),
        },
        'exobase': {
            'unknown': dict(temperature_k=None, radius_factor=None, reason='Exobase not measured; Jeans escape remains unknown.'),
            'warm_compact': dict(temperature_k=1000, radius_factor=1, reason='L-EXO40 starting compact exobase scenario; referee must justify against irradiation.'),
            'hot_extended': dict(temperature_k=3000, radius_factor=1.1, reason='L-EXO40 starting hot extended exobase scenario; referee must justify against irradiation.'),
        },
        'thermal': {'unknown': _record(None, 'Surface temperature and greenhouse are unconstrained.', ['solvent_temperature'], 'estimated')},
        'biochemistry': {k: v for k, v in BIOCHEMISTRIES.items()},
        'energy_source': {k: v for k, v in dict(starlight='Photosynthetic primary production, if transmitted light permits.',
                          chemical='Chemical redox gradients, with replenishment required.',
                          geothermal='Internal heat driving chemical gradients, not heat alone as free energy.',
                          none='No supported primary production.').items()},
        'solvent_temperature': dict(unknown='No supported solvent phase window.', **BIOCHEMISTRIES),
        'gravity_pressure': dict(conditional='Use the computed gravity and selected pressure scenario; bounds remain bounds.'),
        'light': dict(conditional='Use stellar spectrum proxy; atmospheric transmission remains unknown.'),
        'day_locking': dict(conditional='Use seed tidal-locking estimate, not a measured rotation.'),
        'oxygen_oxidisers': dict(conditional='Use selected oxygen scenario and code-computed D-28 gates.'),
        'hazards': dict(conditional='Explain irradiation, escape, phase stability and uncertainties from this catalog.'),
    }
    # The model must not have to solve archive convention arithmetic. Offer
    # only radiative scenarios that satisfy the unchanged checker tolerance.
    if quantities['teq_k']['value'] is not None:
        radiative_inputs = quantities['teq_k']['inputs']
        compatible = {}
        for name, scenario in options['radiative'].items():
            inputs = dict(radiative_inputs, **{k: scenario[k] for k in ('albedo', 'redistribution_factor')})
            temperature = calculate('teq_k', inputs)
            if not _number(real.get('teq_k')) or _matches(temperature, real['teq_k'],
                    real.get('confidence', {}).get('teq_k', ''), tolerance=.15):
                compatible[name] = dict(scenario, teq_k=temperature)
        if not compatible:
            raise ValueError('No radiative scenario satisfies immutable real.teq_k; seed data needs review, not model arithmetic')
        options['radiative'] = compatible
        first = next(iter(compatible.values()))
        quantities['teq_k']['inputs'].update({k: first[k] for k in ('albedo', 'redistribution_factor')})
        quantities['teq_k']['value'] = first['teq_k']
        quantities['teq_k']['formula_or_source'] = '278.3 K * (L*(1-A)*f)^0.25 / sqrt(a); ' + first['reason']
        quantities['teq_k']['confidence'] = 'estimated'
    for name, pressure in [('thin', .1), ('terrestrial', 1), ('dense', 10), ('deep', 100)]:
        options['pressure'][name] = _record(pressure,
            'L-EXO40 starting scenario, not inferred pressure; referee must justify volatile inventory and retention.',
            ['gravity_pressure'], 'speculative')
        options['pressure'][name]['water_boiling_k'] = calculate('water_boiling_k', {'pressure_bar': pressure})
    # Explicit hypotheses, never call radiative Teq a surface measurement.
    teq = quantities['teq_k']['value']
    if teq is None and _number(real.get('teq_k')) and real['teq_k'] > 0:
        teq = real['teq_k']  # Archive estimate is available, but cannot be recomputed.
    if teq is not None:
        for name, factor in [('radiative_proxy', 1), ('greenhouse_proxy', 1.25)]:
            options['thermal'][name] = _record(teq * factor,
                'L-EXO40 starting thermal proxy: radiative Teq times scenario factor; not a measured surface temperature.',
                {'teq_k': teq, 'factor': factor}, 'speculative')
    # House silicon_hot window ends near 1500 K (lore/rules/derivation.md).
    # If even the coolest offered radiative scenario exceeds it, support no
    # global biosphere; localized cooler habitats need a separate audited model.
    ultra_hot = (bool(options['radiative']) and quantities['teq_k']['value'] is not None
                 and min(v.get('teq_k', math.inf) for v in options['radiative'].values()) > 1500)
    if ultra_hot:
        options['biochemistry'] = {'probably_lifeless': BIOCHEMISTRIES['probably_lifeless']}
        options['energy_source'] = {'none': 'No supported biological primary production in this ultra-hot scenario.'}
        options['solvent_temperature'] = {'unknown': 'No supported global biochemical solvent phase.'}
    return dict(quantities=quantities, options=options,
                tidal_locking=_record(real.get('tidal_locking'),
                    'Seed estimate only; Q, Love number, initial spin and rotation are not fixed; no numerical probability.',
                    ['real.tidal_locking'] if 'tidal_locking' in real else ['day_locking'], 'estimated'),
                observed_atmosphere=real.get('atmosphere'),
                caveat='All atmosphere, pressure, oxygen and thermal options are hypotheses for L-EXO40 referee review, not inferred measurements.')


def assemble_sheet(seed, choices):
    """Allowlist every model field; code alone owns identity, provenance and numbers."""
    import copy
    catalog = derivation_catalog(seed)
    options = catalog['options']
    if not isinstance(choices, dict) or set(choices) != set(options) | {'violation'}:
        raise ValueError('Return exactly the catalog choice keys plus violation')
    for key, item in choices.items():
        if key == 'violation': continue
        if not isinstance(item, dict) or set(item) != {'value', 'reason'}:
            raise ValueError(f'{key}: only value and reason allowed')
        if not isinstance(item['value'], str):
            raise ValueError(f'{key}: choose an offered option id')
        if not isinstance(item['reason'], str) or not item['reason'].strip():
            raise ValueError(f'{key}: qualitative reason required')
    choices = copy.deepcopy(choices)
    if set(options['biochemistry']) == {'probably_lifeless'}:
        for key, value in [('biochemistry', 'probably_lifeless'), ('energy_source', 'none'),
                           ('solvent_temperature', 'unknown')]:
            choices[key] = dict(value=value, reason='Code constraint from lore/rules/derivation.md: '
                'every offered radiative scenario exceeds the hot-biochemistry window; no supported global '
                'biosphere, biological energy budget or solvent. Seed hint superseded; cooler local habitats '
                'require a separate audited phase model. Abiotic redox is not metabolism.')
    elif choices.get('biochemistry', {}).get('value') == 'probably_lifeless':
        choices['energy_source'] = dict(value='none', reason='No supported biological primary production '
            'on a probably lifeless world; abiotic energy gradients do not establish metabolism.')
    selected = {}
    for key, allowed in options.items():
        item = choices[key]
        if item['value'] not in allowed:
            raise ValueError(f'{key}: choose an offered option id')
        selected[key] = allowed[item['value']]
    bio = choices['biochemistry']['value']
    if choices['solvent_temperature']['value'] not in ('unknown', bio):
        raise ValueError('Solvent must match the selected biochemistry or remain unknown')
    q = copy.deepcopy(catalog['quantities'])
    if q['teq_k']['value'] is not None:
        radiative = {k: selected['radiative'][k] for k in ('albedo', 'redistribution_factor')}
        q['teq_k']['inputs'].update(radiative)
        q['teq_k']['value'] = calculate('teq_k', q['teq_k']['inputs'])
        q['teq_k']['formula_or_source'] = '278.3 K * (L*(1-A)*f)^0.25 / sqrt(a); ' + selected['radiative']['reason']
        q['teq_k']['confidence'] = 'estimated'
        if selected['thermal']['value'] is not None:
            selected['thermal'] = copy.deepcopy(selected['thermal'])
            selected['thermal']['inputs']['teq_k'] = q['teq_k']['value']
            selected['thermal']['value'] = q['teq_k']['value'] * selected['thermal']['inputs']['factor']
    pressure, mu, pct, temperature = (selected[k]['value'] for k in ('pressure', 'atmosphere', 'oxygen', 'thermal'))
    for key, option in [('pressure_bar', 'pressure'), ('molar_mass_g_mol', 'atmosphere'),
                        ('o2_pct', 'oxygen'), ('temperature_k', 'thermal')]:
        q[key] = copy.deepcopy(selected[option])
        q[key].pop('water_boiling_k', None)
        q[key]['scenario'] = choices[option]['value']
        q[key]['reason'] = choices[option]['reason']
    tidal_inputs = {k: seed['real'].get(k) for k in ('mass_earth', 'radius_earth', 'star_mass_msun', 'semi_major_axis_au')}
    tidal_inputs.update({k: v for k, v in selected['tides'].items() if k != 'reason'})
    tidal_time = (calculate('tidal_lock_timescale_s', tidal_inputs)
                  if all(_number(v) and v > 0 for v in tidal_inputs.values()) else None)
    q['tidal_lock_timescale_s'] = _record(tidal_time,
        't = omega*a^6*I*Q/(3*G*Mstar^2*k2*R^5), I = c*M*R^2; ' + selected['tides']['reason'],
        tidal_inputs, 'speculative')
    # These are the selected code-owned assumptions; checked against the catalog
    # separately from physical equations by validate_sheet.
    for key, fields, formula in [
        ('scale_height_m', dict(temperature_k=temperature, molar_mass_g_mol=mu,
                               gravity_g=q['gravity_g']['value']), 'R*T/(mu*g), ideal-gas isothermal approximation'),
        ('water_boiling_k', dict(pressure_bar=pressure), 'IAPWS 1992 saturation curve, triple to critical point'),
        ('jeans_parameter', dict(temperature_k=selected['exobase']['temperature_k'], molecular_mass_u=mu,
                                mass_earth=seed['real'].get('mass_earth'), exobase_radius_earth=(seed['real'].get('radius_earth') * selected['exobase']['radius_factor']
                                if seed['real'].get('radius_earth') and selected['exobase']['radius_factor'] else None)),
         'GMm/(k*T_exobase*r_exobase); ' + selected['exobase']['reason']),
    ]:
        value = calculate(key, fields) if all(_number(v) and v > 0 for v in fields.values()) else None
        q[key] = _record(value, formula if value is not None else 'Unknown: required inputs unavailable. ' + formula, fields, 'speculative')
    oxygen = None
    if pct is not None and pressure is not None:
        oxygen = dict(o2_pct=pct, pressure_bar=pressure, po2_bar=pct/100*pressure,
                      underwater=False, flame=pct >= 16, wildfire=pct >= 18,
                      wet_wildfire=pct > 25, open_fire=pct >= 18)
    q['oxygen'] = _record(oxygen, 'D-28 starting gates; dry exposed-atmosphere scenario only; underwater all gates are false.',
                          ['quantities.pressure_bar', 'quantities.o2_pct'], 'speculative')
    chain = []
    for key in CHAIN_KEYS:
        value = {'class': bio, 'reason': choices[key]['reason']} if key == 'biochemistry' else {
            'choice': choices[key]['value'], 'reason': choices[key]['reason']}
        if key == 'day_locking':
            value['tidal_locking'] = catalog['tidal_locking']['value']
            age = seed['real'].get('star_age_gyr')
            value['locks_within_stellar_age_under_scenario'] = (tidal_time < age * 1e9 * 365.25 * 86400
                if tidal_time is not None and _number(age) and 0 < age <= 13.8 else None)
            value['age_caveat'] = ('Archive age unusable for locking comparison: missing, invalid or exceeds '
                                   'the 13.8 Gyr ceiling (seed real.nulls star.age_gyr_caveat).'
                                   if not _number(age) or not 0 < age <= 13.8 else '')
        chain.append(_record(value, 'Qualitative choice under code-generated conditional scenarios; ' + choices[key]['reason'],
                             ['quantities.' + k for k in q] + ['real.' + k for k in ('tidal_locking', 'star_age_gyr', 'atmosphere') if k in seed['real']], 'speculative'))
        chain[-1]['key'] = key
    doc = dict(schema='cpore.derivation/1', world=seed['id'], real=copy.deepcopy(seed['real']), chain=chain, quantities=q)
    doc['assumptions'] = {k: copy.deepcopy(choices[k]) for k in options if k not in CHAIN_KEYS}
    chain[5]['formula_or_source'] += ' ' + catalog['tidal_locking']['formula_or_source'] + ' Conditional indicator: t_lock < star_age_gyr * 1e9 * 365.25 * 86400 s.'
    if choices['violation'] is not None:
        violation = choices['violation']
        if not isinstance(violation, dict) or set(violation) != {'what', 'why', 'where_it_shows_in_play'}:
            raise ValueError('violation needs exactly what, why, where_it_shows_in_play')
        doc['violation'] = copy.deepcopy(violation)
    errors = validate_sheet(doc, seed['real'])
    if errors: raise ValueError('; '.join(errors))
    return doc


def derive_sheet(seed, choose):
    """Injectable offline seam shared by tests and the council's actual model call."""
    return assemble_sheet(seed, choose(derivation_catalog(seed)))

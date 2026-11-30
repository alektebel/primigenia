"""Offline GL-0 regression tests; no game, network or graphics dependencies."""
from contextlib import redirect_stdout, redirect_stderr
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

import curve

DATA = Path(__file__).resolve().parents[2] / 'docs/plans/growth-curve.json'


class CurveTests(unittest.TestCase):
    def setUp(self):
        self.data = json.loads(DATA.read_text())

    def result(self):
        return curve.evaluate(self.data)

    def failures(self):
        return '\n'.join(c['detail'] for c in self.result()['checks'] if not c['passed'])

    def test_tier_applies_only_to_action_sources(self):
        self.assertEqual(curve.source_dna(self.data, {'kill':1,'carcass':1,'fact':1}, 'hard'),29)

    def test_parity_uses_smaller_total_as_denominator(self):
        self.assertAlmostEqual(curve.relative_gap(100,115), .15)
        self.assertGreater(curve.relative_gap(100,116), .15)

    def test_gap_includes_opening_and_tail(self):
        self.assertEqual(curve.gaps([2,4,4], 20), [2,2,16])
        self.assertEqual(curve.gaps([],20), [20])

    def test_raw_rewards_flag_parity(self):
        self.assertIn('DNA parity',self.failures())

    def test_delayed_first_part_is_flagged(self):
        for row in self.data['rows']:
            if row['minute'] < 5:
                for e in row['events']:
                    e.pop('parts_shared',None)
        self.assertIn('first part',self.failures())

    def test_tail_gap_is_flagged(self):
        for row in self.data['rows']:
            if row['minute'] > 450:
                row['events'] = []
        self.assertIn('medium gap',self.failures())
        self.assertIn('nothing-new gap',self.failures())

    def test_spending_does_not_change_lifetime_or_stage(self):
        before=self.result()
        for row in self.data['rows']:
            for e in row['events']:
                e.pop('spend',None)
        after=self.result()
        self.assertEqual(before['paths']['hunter']['unlocks'],after['paths']['hunter']['unlocks'])
        self.assertEqual(before['paths']['hunter']['total'],after['paths']['hunter']['total'])
        self.assertGreater(after['paths']['hunter']['balance'],before['paths']['hunter']['balance'])

    def test_unreachable_stage_and_short_path_are_flagged(self):
        self.data['stages'][-1]['lifetime_dna_threshold']=100000
        self.data['duration_min']=300
        self.assertIn('S6 unlock',self.failures())
        self.assertIn('main path',self.failures())

    def test_bad_budget_and_negative_balance_are_flagged(self):
        self.data['starter_parts'][0]['points']=50
        self.data['rows'][0]['events'].append({'kind':'small','label':'bad purchase','spend':9999})
        self.assertIn('budget',self.failures())
        self.assertIn('balance',self.failures())

    def test_bond_cannot_award_other_species_parts(self):
        for row in self.data['rows']:
            for e in row['events']:
                if 'encounter' in e:
                    e['parts_befriender'][0]['id']='unrelated.organ'
                    self.assertIn('signature',self.failures())
                    return
        self.fail('fixture has no encounters')

    def test_missing_minute_and_invalid_source_are_rejected(self):
        self.data['rows'].pop(100)
        with self.assertRaises(ValueError):
            self.result()
        with self.assertRaises(ValueError):
            curve.source_dna(self.data, {'unknown':1},'easy')

    def test_end_to_end_report_svg_exit_and_repeatability(self):
        with tempfile.TemporaryDirectory() as tmp:
            command=[sys.executable,str(Path(curve.__file__)), '--data',str(DATA),'--output-dir',tmp]
            first=subprocess.run(command,capture_output=True,text=True)
            self.assertEqual(first.returncode,1,first.stderr)
            report=Path(tmp,'curve.md').read_text()
            self.assertIn('FAIL',report)
            self.assertIn('DNA parity',first.stdout)
            self.assertIn('S6',report)
            ET.parse(Path(tmp,'curve.svg'))
            ledger=Path(tmp,'ledger.csv').read_bytes()
            second=subprocess.run(command,capture_output=True,text=True)
            self.assertEqual(second.returncode,1)
            self.assertEqual(report,Path(tmp,'curve.md').read_text())
            self.assertEqual(ledger,Path(tmp,'ledger.csv').read_bytes())

    def test_malformed_input_cli(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp,'bad.json'); p.write_text('{}')
            run=subprocess.run([sys.executable,str(Path(curve.__file__)),'--data',str(p),'--output-dir',tmp],capture_output=True,text=True)
            self.assertEqual(run.returncode,2)
            self.assertIn('Invalid curve',run.stderr)

    def test_equalized_fixture_can_pass_all_rules(self):
        # A hypothetical reward change is a test fixture, never the shipped curve.
        self.data['dna_sources']['bond']=6
        self.data['dna_sources']['recruit']=3
        preliminary=self.result()
        for i,stage in enumerate(self.data['stages']):
            at_target=next(r for r in preliminary['paths']['hunter']['ledger'] if r['minute']==stage['target_min'])
            stage['lifetime_dna_threshold']=at_target['dna_total']
            stop=self.data['stages'][i+1]['target_min'] if i<5 else 474
            for path in curve.PATHS:
                gains=sum(r['dna_gained'] for r in preliminary['paths'][path]['ledger'] if stage['target_min']<r['minute']<=stop)
                stage['dna_per_min_assumption'][path]=gains/(stop-stage['target_min'])
        self.assertEqual(self.failures(),'')
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp,'pass.json'); p.write_text(json.dumps(self.data))
            with redirect_stdout(io.StringIO()):
                self.assertEqual(curve.main(['--data',str(p),'--output-dir',tmp]),0)

    def test_direct_cli_and_input_errors(self):
        with tempfile.TemporaryDirectory() as tmp:
            with redirect_stdout(io.StringIO()):
                self.assertEqual(curve.main(['--data',str(DATA),'--output-dir',tmp]),1)
            p=Path(tmp,'bad.json')
            for content in ['{}','not json']:
                p.write_text(content)
                with redirect_stderr(io.StringIO()):
                    self.assertEqual(curve.main(['--data',str(p),'--output-dir',tmp]),2)

    def test_structural_errors_are_rejected(self):
        mutations=[
            lambda d:d.update(schema_version=9),
            lambda d:d.update(duration_min=0),
            lambda d:d['stages'].pop(),
            lambda d:d['stages'][2].update(lifetime_dna_threshold=0),
            lambda d:d['rows'].reverse(),
            lambda d:d['dna_sources'].update(kill=-1),
            lambda d:d['rows'][0]['events'].append({'kind':'unknown','label':'bad'}),
            lambda d:d['rows'][0]['events'].append({'kind':'small','label':None}),
            lambda d:d['rows'][0]['events'].append({'kind':'small','label':'bad','spend':-1}),
        ]
        for mutation in mutations:
            with self.subTest(mutation=mutation):
                self.setUp(); mutation(self.data)
                with self.assertRaises(ValueError):
                    self.result()
        with self.assertRaises(ValueError):
            curve.source_dna(self.data,{},'unknown')


if __name__ == '__main__':
    unittest.main()

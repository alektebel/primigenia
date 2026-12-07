"""Offline tests for the build-limit variants; no game, network or graphics."""
import copy
import json
from pathlib import Path
import unittest

import limits

PLANS = Path(__file__).resolve().parents[2] / 'docs/plans'


class LimitTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.cfg = json.loads((PLANS / 'build-limits.json').read_text())
        cls.base = limits.load_base(PLANS / 'growth-curve.json')
        cls.runs = {item['variant']['id']: item for item in limits.run(cls.cfg, cls.base)}

    def failed(self, vid):
        return [c['name'] for c in self.runs[vid]['checks'] if not c['passed']]

    def test_base_curve_still_passes(self):
        self.assertEqual(self.base['base_pass'], self.base['base_total'])

    def test_merged_rules_leave_dna_unspent(self):
        self.assertEqual(self.runs['V0']['results']['hunter']['unspent'], 1214)
        self.assertIn('DNA not dead', self.failed('V0'))

    def test_budget_and_ownership_hold_in_every_point_variant(self):
        budgets = [s['parts_budget'] for s in self.base['stages']]
        for vid in ('V0', 'V0b', 'V1'):
            for path, result in self.runs[vid]['results'].items():
                for stage, record in enumerate(result['records']):
                    self.assertLessEqual(record['worn_points'], budgets[stage], (vid, path, stage))
                    self.assertTrue(set(record['main']) <= set(self.cfg['library'][path]))

    def test_no_variant_overspends(self):
        for vid, item in self.runs.items():
            for path, result in item['results'].items():
                self.assertGreaterEqual(result['unspent'], 0, (vid, path))
                self.assertAlmostEqual(result['spent'] + result['unspent'], result['lifetime'], msg=(vid, path))

    def test_one_mouth_and_level_cap(self):
        for vid, item in self.runs.items():
            for result in item['results'].values():
                for stage, record in enumerate(result['records']):
                    mouths = [p for p in record['main'] if 'mouth' in self.cfg['parts'][p]['tags']]
                    self.assertEqual(len(mouths), 1, (vid, stage))
                    self.assertLessEqual(record['top_level'], 5)

    def test_load_slows_travel_and_free_levels_fail(self):
        self.assertGreater(self.runs['V5']['results']['hunter']['times'][5], self.base['paths']['hunter']['unlocks'][5])
        cfg = copy.deepcopy(self.cfg)
        variant = next(v for v in cfg['variants'] if v['id'] == 'V1')
        variant['levels']['scale'] = 0.01
        variant['price_by_points'] = {'1': 0, '2': 0, '3': 0}
        cfg['variants'] = [variant]
        checks = limits.run(cfg, self.base)[0]['checks']
        self.assertIn('DNA not dead', [c['name'] for c in checks if not c['passed']])


if __name__ == '__main__':
    unittest.main()

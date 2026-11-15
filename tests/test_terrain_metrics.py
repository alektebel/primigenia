"""Known drainage topology and binary-dump rejection, no naturalness tautologies."""
import importlib.util
import math
import struct
import tempfile
import unittest
from pathlib import Path
spec=importlib.util.spec_from_file_location('terrain_metrics',Path(__file__).parents[1]/'tools/terrain/metrics.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)

class Metrics(unittest.TestCase):
    def test_known_strahler_tree(self):
        n=8; dirs=[-1]*64;flow=[0.0]*64
        # Four first-order tributaries form two second-order streams then one third.
        edges={(1,1):(2,2),(3,1):(2,2),(2,2):(3,3),
               (5,1):(5,2),(6,1):(5,2),(5,2):(4,3),(4,3):(3,3),(3,3):(3,4)}
        for (x,y),(a,b) in edges.items():
            dirs[y*n+x]=list(zip(m.DX,m.DY)).index((a-x,b-y))
            flow[y*n+x]=1/64;flow[b*n+a]=1/64
        result=m.metrics({'n':n,'size':8,'height':list(range(64)),
                          'flow':flow,'dir':dirs,'seed':1,'flags':0},.5)
        self.assertEqual(result['segments'],{1:4,2:2,3:1})
        self.assertAlmostEqual(result['rb'],2)
        self.assertAlmostEqual(result['hypsometric'],.5)
    def test_constant_height(self):
        result=m.metrics({'n':8,'size':8,'height':[2]*64,'flow':[1/64]*64,
                          'dir':[-1]*64,'seed':1,'flags':0},100)
        self.assertIsNone(result['rb']);self.assertIsNone(result['hack'])
        self.assertEqual(result['hypsometric'],0)
    def test_slope_distribution_on_plane(self):
        # A 20-degree plane, with every cell in the 42..192m low belt.
        rise=math.tan(math.radians(20))
        result=m.metrics({'n':8,'size':8,'height':[60+rise*x for y in range(8) for x in range(8)],
                          'flow':[1/64]*64,'dir':[-1]*64,'seed':1,'flags':0},100)
        self.assertAlmostEqual(result['low_slope_median_deg'],20)
        self.assertEqual(result['steep_land_fraction'],0)
        self.assertEqual(sum(result['slope_histogram_5deg']),64)
    def test_high_cliff_distribution(self):
        result=m.metrics({'n':8,'size':8,'height':[220+2*x for y in range(8) for x in range(8)],
                          'flow':[1/64]*64,'dir':[-1]*64,'seed':1,'flags':0},100)
        self.assertIsNone(result['low_slope_median_deg'])
        self.assertEqual(result['steep_land_fraction'],1)
        self.assertEqual(result['high_cliff_fraction'],1)
    def test_dump_validation(self):
        header=struct.pack('<8sIIifI',b'CPTER10\0',1,1,8,8.,0)
        blob=header+struct.pack('<192f',*([1.]*192))+struct.pack('<64b',*([-1]*64))
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/'map.bin';p.write_bytes(blob)
            self.assertEqual(m.load_dump(p)['n'],8)
            for bad in (b'bad',blob[:-1],blob+b'?',blob[:8]+struct.pack('<I',99)+blob[12:],blob[:-1]+b'\x08'):
                p.write_bytes(bad)
                with self.assertRaises(ValueError):m.load_dump(p)
    def test_acceptance_uses_actual_ranges(self):
        base={'valley_depth_m':5,'ridge_sharpness':.1}
        good={'seed':42,'valley_depth_m':12,'ridge_sharpness':.2,'rb':4,'hack':.55,
              'low_slope_median_deg':22,'steep_land_fraction':.15,'high_cliff_fraction':.8}
        m.check_pair(base,good)
        for key,value in [('rb',5.01),('hack',.499),('valley_depth_m',5),('ridge_sharpness',.09),
                          ('low_slope_median_deg',31),('steep_land_fraction',.26),('high_cliff_fraction',.59)]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                m.check_pair(base,{**good,key:value})
    def test_distance(self):
        self.assertEqual(m.dist_range(.4,.5,.6),.5-.4)
        self.assertEqual(m.dist_range(4,3,5),0)
        self.assertIsNone(m.dist_range(None,3,5))
if __name__=='__main__':unittest.main()

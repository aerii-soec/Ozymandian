import unittest,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'engine'))
from motion import axial,validate
class MotionTests(unittest.TestCase):
    def test_wave(self):
        s=axial(['a','b']); self.assertEqual(len(s['tracks']['a']),61); self.assertNotEqual(s['tracks']['a'][0],s['tracks']['b'][0])
    def test_invalid(self):
        with self.assertRaises(ValueError): validate({'duration':1,'tracks':{'a':[{'time':0,'rotation':[0,0,0,0]}]}})
if __name__=='__main__': unittest.main()

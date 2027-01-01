import unittest
from hellion import Ship, tick, repair

class SurvivalTests(unittest.TestCase):
    def test_determinism(self):
        self.assertEqual(tick(Ship()), tick(Ship()))
    def test_leak(self):
        self.assertLess(tick(Ship(hull=10)).oxygen, tick(Ship(hull=100)).oxygen)
    def test_repair(self):
        self.assertEqual(repair(Ship()).hull, 90)
        self.assertEqual(repair(Ship()).repair_kits, 1)
    def test_no_fuel(self):
        self.assertEqual(tick(Ship(fuel=0)).battery, 99)
    def test_death(self):
        dead = tick(Ship(oxygen=0.01, battery=0, fuel=0))
        self.assertFalse(dead.alive)
        self.assertEqual(tick(dead), dead)
    def test_invalid_time(self):
        for value in (-1, 2, float("nan")):
            with self.assertRaises(ValueError):
                tick(Ship(), value)
    def test_zero_time(self):
        self.assertEqual(tick(Ship(), 0), Ship())

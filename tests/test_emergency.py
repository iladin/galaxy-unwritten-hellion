import unittest
from emergency import Mission, step

class EmergencyTests(unittest.TestCase):
    def test_rescue(self):
        m = Mission()
        for action in ("repair", "salvage", "repair", "salvage", "repair"):
            m = step(m, action)
        self.assertEqual(m.outcome, "rescued")
        self.assertEqual(step(m, "wait"), m)
    def test_neglect(self):
        m = Mission()
        for _ in range(30):
            m = step(m, "wait")
        self.assertEqual(m.outcome, "lost")
    def test_finite_salvage(self):
        m = Mission()
        for _ in range(3):
            m = step(m, "salvage")
        self.assertEqual(m.wrecks, 0)
        self.assertEqual(m.ship.repair_kits, 3)
    def test_invalid_action(self):
        with self.assertRaises(ValueError):
            step(Mission(), "invalid")

import json
import unittest
from pathlib import Path

from readiness import WEIGHTS, assess

FULL = dict.fromkeys(WEIGHTS, "second")


class Readiness(unittest.TestCase):
    def test_published_examples(self):
        """The same figures as conscendo's published readiness guide."""
        path = Path(__file__).with_name("candidates.example.json")
        candidates = json.loads(path.read_text())
        reporting = assess(candidates["reporting-portal"])
        customer = assess(candidates["customer-portal"])
        self.assertEqual((reporting["score"], reporting["holds"]), (90, []))
        self.assertEqual(customer["score"], 95)
        self.assertEqual(customer["holds"], ["recovery has not been demonstrated"])

    def test_bounds_and_rounding(self):
        self.assertEqual(sum(WEIGHTS.values()), 100)
        self.assertEqual(assess(FULL)["score"], 100)
        self.assertEqual(assess(dict.fromkeys(WEIGHTS, "none"))["score"], 0)
        self.assertEqual(assess(FULL | {"security": "first"})["score"], 93)

    def test_unverified_controls_hold(self):
        self.assertTrue(assess(FULL | {"security": "first"})["holds"])

    def test_incomplete_or_unknown_answers(self):
        missing = {k: v for k, v in FULL.items() if k != "recovery"}
        for answers in (missing, FULL | {"recovery": "yes"}, FULL | {"extra": "none"}):
            with self.assertRaises(ValueError):
                assess(answers)


if __name__ == "__main__":
    unittest.main()

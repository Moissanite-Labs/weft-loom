import itertools
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))

from unified_graph_engine.algebra import cliff, minors, rne
from unified_graph_engine.alphabet import lattice, patterns
from unified_graph_engine.memory import restore, transform
from unified_graph_engine.telemetry import Sample, energy


class ExactTests(unittest.TestCase):
    def test_single_obstructions(self):
        up = [
            (4, 8),
            (1, 4, 5),
            (2, 4, 5),
            (1, 5, 6),
            (1, 2),
            (5, 6, 11),
            (5, 6, 7, 18),
            (1, 3),
            (1, 6, 10),
            (2, 5, 6),
        ]
        down = [(2, 4), (1, 4, 5), (1, 3, 4), (2, 3), (1, 2), (1, 3, 5), (1, 3, 7)]
        for sign, examples, prefix in [(1, up, "F"), (-1, down, "N")]:
            for i, ex in enumerate(examples, 1):
                result = patterns([sign * x for x in ex])
                self.assertEqual([k for k, v in result.items() if v], [prefix + str(i)])

    def test_free_counts(self):
        # Non-free is upward closed under set inclusion.
        def count(sign, chosen=(), lo=1):
            if any(patterns(chosen).values()):
                return 0
            return 1 + sum(
                count(sign, chosen + (sign * i,), i + 1) for i in range(lo, 21)
            )

        self.assertEqual(count(1), 611)
        self.assertEqual(count(-1), 2749)

    def test_quartets(self):
        for quartet in ((5, 6, 7, 18), (-3, -5, -7, -15), (-3, -7, -9, -19)):
            self.assertTrue(any(patterns(quartet).values()))
            for sub in itertools.combinations(quartet, 3):
                self.assertFalse(any(patterns(sub).values()))

    def test_half_lattice(self):
        self.assertEqual(
            lattice([i / 32 for i in range(-8, 8)]), (32, list(range(-8, 8)))
        )
        self.assertRaises(ValueError, lattice, [1] * 16)
        self.assertEqual(
            [rne(i) for i in range(-2, 8)], [-2, -1, 0, 0, 2, 4, 4, 4, 6, 8]
        )

    def test_walsh(self):
        self.assertEqual(minors(), {0: 54, 16: 16})
        for block in itertools.product(range(-2, 3), repeat=4):
            self.assertEqual(restore(transform(block + (0,) * 4)), block)
        self.assertRaises(ValueError, restore, (1, 0, 0, 0))

    def test_cliff(self):
        for d in range(3, 10):
            for row in cliff(d):
                for name in ("reencode", "per_row", "shared"):
                    self.assertTrue(row[name]["match"])

    def test_energy(self):
        samples = [Sample(i / 100, 20 + i, 45, 0, 0, 100, 42) for i in range(101)]
        v = energy(samples, 0.005, 0.995, 99, "NVML")
        self.assertAlmostEqual(v["nvml_avg_power_w"], 70)
        self.assertAlmostEqual(v["energy_j_per_tok"], 0.7)
        self.assertAlmostEqual(v["energy_wh_run"], 69.3 / 3600)
        self.assertAlmostEqual(v["measured_hz"], 100)
        self.assertRaises(RuntimeError, energy, samples, 0.5, 1.01, 10, "NVML")


if __name__ == "__main__":
    unittest.main()

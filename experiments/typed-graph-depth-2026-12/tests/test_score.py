import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from unified_graph_engine.scoring import binary, distribution, gates


class Decisions(unittest.TestCase):
    def test_boundaries(self):
        self.assertEqual(
            set(gates(0.99, 5, 0.995, 0.95, 1, 512, 10, 1, 0).values()), {"PASS"}
        )
        self.assertEqual(
            set(gates(0.98, 1.99, 0.9799, 0.799, 0.849, 1025, 2.99, 1.1, 1).values()),
            {"KILLED"},
        )
        x = gates(0.98, 2, 0.98, 0.8, 0.85, 1024, 3, 1, 0)
        self.assertEqual(list(x.values()).count("PARTIAL"), 6)
        self.assertEqual(gates(1, 4, 0.99, 1, 1, 0, 5, 1, 1)["accuracy"], "PARTIAL")

    def test_auc_ties(self):
        data = [
            {"target": t, "dispatch": True, "pred": p}
            for t, p in [(1, 0), (1, 1), (0, 1), (0, 0)]
        ]
        self.assertEqual(binary(data)["auroc"], 0.5)
        self.assertEqual(binary(data)["f1"], 0.5)

    def test_distribution(self):
        self.assertEqual(distribution([0, 1, 2])["sample_sd"], 1)


if __name__ == "__main__":
    unittest.main()

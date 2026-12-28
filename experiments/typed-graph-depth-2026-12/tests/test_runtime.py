import sys
import unittest
from dataclasses import replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from corridor import replay
from unified_graph_engine.engine import Engine
from unified_graph_engine.telemetry import require
from unified_graph_engine.workload import cases


class Capture:
    def infer(self, prompt, labels, mode, evidence):
        self.args = (prompt, labels, mode, evidence)
        return {"choice": 0, "scores": [1] * len(labels), "margin": 0}


class RuntimeTests(unittest.TestCase):
    def test_answer_blind(self):
        model = Capture()
        a, b = Engine(model, "D"), Engine(model, "D")
        for i, q in enumerate(cases()):
            result = a.run(q, i)
            args = model.args
            altered = b.run(replace(q, target=-999), i)
            self.assertEqual(model.args, args)
            self.assertEqual(result["pred"], altered["pred"])
            self.assertEqual(result["proof"], altered["proof"])
            if q.edges:
                self.assertIn("Answer " + chr(65 + q.target), args[-1])
            else:
                self.assertFalse(result["dispatch"])
                self.assertIsNone(args[-1])

    def test_rename_and_switched_edits(self):
        for arm in ("rename", "S1", "S2", "S3", "S4", "S5"):
            engine = Engine(Capture(), arm)
            for i, q in enumerate(cases()):
                result = engine.run(q, i)
                if q.edit:
                    self.assertEqual(result["edit"]["width"], 1)
                    self.assertEqual(engine.active.epoch, 1)
                if arm == "rename" and q.edges:
                    self.assertEqual(result["pred"], q.target)

    def test_corridor(self):
        r = replay(1)
        self.assertEqual(len(r["joint"]), 36)
        self.assertEqual(len(r["rows"]), 8)
        self.assertRaises(RuntimeError, require, False, "expected failure")


if __name__ == "__main__":
    unittest.main()

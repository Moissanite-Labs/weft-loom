"""The compiled theorem must describe the reported candidate and inputs."""
import json
from pathlib import Path
import unittest

from cascade_elites.lean_gate import check_source
from cascade_elites.quant import Quant


class LeanBinding(unittest.TestCase):
    def test_frozen_witness(self):
        root = Path(__file__).resolve().parents[1]
        source = root/"lean"/"CascadeProofs.lean"
        row = json.loads((root/"results"/"q4.jsonl").read_text().splitlines()[0])
        self.assertEqual((row["arm"],row["seed"]), ("elites",0))
        domain = Quant(0,4)
        check_source(domain,tuple(row["genome"]),source)
        with self.assertRaisesRegex(ValueError, "wrong Lean witness"):
            check_source(domain,(0,*domain.base),source)

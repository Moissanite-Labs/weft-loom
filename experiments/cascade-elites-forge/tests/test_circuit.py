"""Independent checks for the signed matrix multiplication circuits."""
import json
import unittest
from copy import deepcopy
from itertools import permutations, product
from random import Random

from cascade_elites.circuit import Circuit, _schedule, verify_certificate
from cascade_elites.engine import cascade


def run_certificate(cert, a, b):
    """Interpret the exported wire lists independently of the compiler."""
    order = [4*(2*i+k)+2*j+l for i, j, k, l in product(range(2), repeat=4)]

    def apply(key, values):
        def read(i):
            return table[abs(i)] * (1 if i > 0 else -1)

        table = [None, *values]
        for u, v in cert[key]["gates"]:
            table.append(read(u) + read(v))
        return [read(i) for i in cert[key]["outputs"]]

    left = apply("left", [a[i] for i in order])
    right = apply("right", [b[i] for i in order])
    out = apply("output", [x*y for x, y in zip(left, right, strict=True)])
    return [out[i] for i in order]


class MatrixCircuitTests(unittest.TestCase):
    def setUp(self):
        self.domain = Circuit(121)
        self.g = self.domain.sample(Random(122))

    def test_every_orientation_on_all_matrix_units(self):
        units = [[int(i == j) for j in range(16)] for i in range(16)]
        for axes in product(range(2), repeat=3):
            g = list(self.g)
            g[0], g[9], g[18] = axes
            trace = cascade(self.domain, tuple(g))
            self.assertTrue(all(stage["ok"] for stage in trace))
            cert = json.loads(json.dumps(self.domain.certificate(tuple(g))))
            self.assertEqual(verify_certificate(cert), -trace[2]["score"])
            for x, y in product(range(16), repeat=2):
                result = run_certificate(cert, units[x], units[y])
                expected = units[4*(x//4)+y%4] if x%4 == y//4 else [0]*16
                self.assertEqual(result, expected)

    def test_exact_minimum_in_separable_family(self):
        # Each local permutation is chosen independently. Lifting makes
        # exactly n copies of the first schedule and m of the second.
        total = 0
        best = []
        for p, n in enumerate((4, 4, 7)):
            m = 11 - n
            (s, a), (w, b) = (
                min((len(_schedule(p, v, perm).gates), perm)
                    for perm in permutations(range(n))) for v in range(2)
            )
            sw, ws = n*s + m*w, n*w + m*s
            total += min(sw, ws)
            best.extend((0, *a, *b) if sw <= ws else (1, *b, *a))
        self.assertEqual(total, 177)
        self.assertEqual(self.domain.test(tuple(best)), total)

    def test_malformed_schedules(self):
        for bad in (self.g[:-1], (2, *self.g[1:]), (1, 0, 0, *self.g[3:])):
            self.assertEqual(len(cascade(self.domain, bad)), 1)
            with self.assertRaises(ValueError):
                self.domain.certificate(bad)

    def test_forged_wire_lists(self):
        cert = self.domain.certificate(self.g)
        for value in (0, 17, True, "4"):
            bad = deepcopy(cert)
            bad["left"]["gates"][0][0] = value
            with self.assertRaises(ValueError):
                verify_certificate(bad)
        bad = deepcopy(cert)
        bad["right"]["outputs"][0] *= -1
        with self.assertRaisesRegex(ValueError, "coefficient mismatch"):
            verify_certificate(bad)
        cert["additions"] -= 1
        with self.assertRaisesRegex(ValueError, "addition count"):
            verify_certificate(cert)

    def test_inflated_score_fails_certificate_binding(self):
        report = self.domain.stage2(self.g)
        self.domain.stage2 = lambda g: dict(report, score=report["score"] + 1)
        verdict = cascade(self.domain, self.g)[-1]
        self.assertFalse(verdict["ok"])
        self.assertEqual(verdict["kind"], "certificate_mismatch")

    def test_structural_diagnostic_steers_same_random_move(self):
        for phase, op, start, length in ((0, 0, 1, 4), (2, 1, 26, 7)):
            feedback = {"extra": [[phase, op, 1, 4]]}
            child = self.domain.mutate(self.g, feedback, Random(0))
            changed = {i for i in range(len(child)) if child[i] != self.g[i]}
            self.assertEqual(len(changed), 2)
            self.assertTrue(changed.issubset(range(start, start+length)))
            self.assertTrue(self.domain.stage0(child)["ok"])

    def test_oracle_separates_probe_failure_from_symbolic_failure(self):
        # A broken compiler changes the final signs. Two all-zero probes
        # would miss the regression, but its linear coefficients differ.
        left, right, out = self.domain._compile(self.g)
        corrupt = out._replace(outputs=tuple(-i for i in out.outputs))
        self.domain._compile = lambda g: (left, right, corrupt)
        probes = self.domain.probes
        zero = ((0,)*16,)*3
        self.domain.probes = (zero, probes[1])
        trace = cascade(self.domain, self.g)
        self.assertEqual(len(trace), 3)
        self.assertEqual(trace[2]["split"], 1)
        self.domain.probes = (zero, zero)
        trace = cascade(self.domain, self.g)
        self.assertEqual(len(trace), 4)
        self.assertFalse(trace[-1]["ok"])
        self.assertIn("coefficient mismatch", trace[-1]["error"])


if __name__ == "__main__":
    unittest.main()

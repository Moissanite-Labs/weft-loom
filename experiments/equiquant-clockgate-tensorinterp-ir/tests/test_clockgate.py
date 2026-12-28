import itertools
from fractions import Fraction as F
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from clock_bench import SIZES, examples, kurtosis, trajectory
from clockgate import (DEPTH, MASS, advance, certificate, iterate, iterate_shared,
                       predict, quotient)


class AttentionClocks(unittest.TestCase):
    def test_quotient_removes_row_scale(self):
        x, y = [[2, 3, 6], [1, 1, 1]], [[12, 18, 36], [5, 5, 5]]
        for clock in ("l1", "fisher"):
            result = certificate(x, y, F(7, 8), clock)
            self.assertTrue(result["halt"])
            self.assertEqual(result["tail_squared"], {0: 0, 1: 0})
            self.assertFalse(certificate(x, y, F(7, 8), clock, output=1)["halt"])

    def test_strict_boundary(self):
        # Current lead = 1/5. Last L1 increment = 1/5. At q=1/2
        # this bounds the remaining motion by precisely the lead.
        for clock in ("l1", "fisher"):
            x, y = [[1, 1]], [[3, 2]]
            result = certificate(x, y, F(1, 2), clock)
            self.assertEqual(result["tail_squared"][1], F(1, 25))
            self.assertFalse(result["halt"])
            self.assertTrue(certificate(x, y, F(49, 100), clock)["halt"])

    def test_late_class_change_outside_contract(self):
        # Masked motion in a second token defeats looking at the first token alone.
        x = [[51, 49], [51, 49]]
        y = [[51, 49], [77, 123]]
        for clock in ("l1", "fisher"):
            self.assertTrue(certificate(x[:1], y[:1], F(3, 4), clock)["halt"])
            self.assertFalse(certificate(x, y, F(3, 4), clock)["halt"])
            self.assertEqual(iterate(x, [[51, 49], [1, 99]], [[0, 1], [0, 1]],
                                     F(3, 4), 9, clock)[0], 1)

    def test_exhaustive_binary(self):
        rows = [(i, 5-i) for i in range(1, 5)]
        for row, anchor, q in itertools.product(rows, rows, [0, F(1, 2), F(2, 3)]):
            full = iterate([row], [anchor], [[1]], q, 10, "full")
            for clock in ("l1", "fisher"):
                result = iterate([row], [anchor], [[1]], q, 10, clock)
                self.assertEqual(result[0], full[0])
                self.assertLessEqual(result[1], full[1])

    def test_fraction_oracle_vs_integer(self):
        for family in SIZES:
            for case in itertools.islice(examples(4, family), 6):
                p, b, keys = case
                for clock in ("full", "l1", "fisher"):
                    oracle = iterate([p[:3], p[3:]], [b[:3], b[3:]],
                                     [(i, 3-i) for i in keys], F(3, 4), DEPTH, clock)
                    self.assertEqual(predict(case, clock), oracle)

    def test_increments_contract_and_fisher_dominates_contrasts(self):
        p, b, keys = next(examples(0, "ordinary"))
        rate = None
        for t in range(DEPTH):
            y = advance(p, b, keys, 4**t)
            x0, x1 = [p[:3], p[3:]], [y[:3], y[3:]]
            u, v = quotient(x0), quotient(x1)
            d = [tuple(a-b for a, b in zip(left, right)) for left, right in zip(u, v)]
            new = [max(sum(map(abs, row)) for row in d)]
            new.extend(max(abs(row[i]-row[j]) for row in d)
                       for i, j in itertools.combinations(range(3), 2))
            if rate is not None:
                self.assertTrue(all(4*a <= 3*b for a, b in zip(new, rate)))
            result = certificate(x0, x1, F(3, 4), "fisher")
            for j, bound in result["tail_squared"].items():
                contrast = max(abs(row[result["winner"]]-row[j]) for row in d)
                self.assertLessEqual(9*contrast**2, bound)
            p, rate = y, new

    def test_falsifiers(self):
        for family, baseline in (("delayed", "entropy"), ("near_tie", "delta"),
                                 ("kurtosis", "delta")):
            n = 0
            for case in examples(0, family):
                path = trajectory(case)
                label, step = predict(case, baseline)
                if label == path[-1]:
                    continue
                n += 1
                for clock in ("l1", "fisher"):
                    label, certified_step = predict(case, clock)
                    self.assertGreater(certified_step, step)
                    self.assertEqual(set(path[certified_step-1:]), {label})
            self.assertGreater(n, 0)
        gaps = []
        for _, b, _ in examples(0, "kurtosis"):
            top, second, _ = sorted(b[:3], reverse=True)
            gaps.append(top-second)
        self.assertGreater(kurtosis(gaps), 20)

    def test_post_horizon_change(self):
        initial = (16382, 1, 1)
        anchor = (8180, 8203, 1)
        for clock in ("l1", "fisher"):
            self.assertEqual(predict((initial*2, anchor*2, (1, 2)), clock), (0, 22))
            # A full-depth result gives no certificate for later iterations.
            self.assertEqual(iterate([initial], [anchor], [[1]], F(3, 4), 30, clock),
                             (1, 26))

    def test_bad_inputs(self):
        for q in (-1, F(9, 8), 1, 0.5):
            with self.assertRaises(ValueError):
                certificate([[2, 1]], [[3, 1]], q)
        for row in ([0, 1], [-1, 2], [], [1]):
            with self.assertRaises(ValueError):
                certificate([row], [row], F(1, 2))
        with self.assertRaises(TypeError):
            quotient([[1.0, 2]])
        with self.assertRaises(ValueError):
            predict(((MASS, 1, 2)*2, (2, 4, 6)*2, (1, 2)), "l1")


class SharedBlocks(unittest.TestCase):
    def test_signed_loop_and_common_readout_shift(self):
        w = [[F(1, 3), -F(1, 4)], [F(1, 4), F(1, 3)]]
        base = [[2, 1], [-1, 5], [0, 3]]
        shifted = [[a+91, b-32] for a, b in base]
        early = 0
        for x in itertools.product(range(-2, 3), repeat=2):
            args = (x, w, [2, F(1, 3)])
            result = iterate_shared(*args, base, 18)
            self.assertEqual(result, iterate_shared(*args, shifted, 18))
            self.assertEqual(result[0], iterate_shared(*args, base, 18, early=False)[0])
            early += result[1] < 18
        self.assertGreater(early, 0)

    def test_fallback_and_equilibrium(self):
        r = [[1, 0], [0, 1]]
        self.assertEqual(iterate_shared([1, 0], [[0, 1], [1, 0]], [0, 0], r, 9), (1, 9))
        self.assertEqual(iterate_shared([1, 0], [[0, 0], [0, 0]], [0, 2], r, 9), (1, 1))
        self.assertEqual(iterate_shared([1, 0], [[0, 0], [0, 0]], [2, 2], r, 9), (0, 9))


if __name__ == "__main__":
    unittest.main()

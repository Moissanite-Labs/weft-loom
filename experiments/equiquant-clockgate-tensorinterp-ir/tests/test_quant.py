"""Rational regression tests for both the optimiser and its safety boundary."""

import itertools
import random
import sys
import unittest
from fractions import Fraction as Q
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from equiquant import (Quantized, _assign, _psd, anti_flip, guarded_ladder,
                       quantize)
from quant_bench import correct, cumulant_witness, predict, traps, uniform_round


class EquiQuantTests(unittest.TestCase):
    def test_zero_and_signed_rational_roundtrip(self):
        for w in (((0, 0), (0, 0)), ((-2, Q(1, 3)), (0, 2))):
            fitted = quantize(w, 3)
            self.assertEqual(fitted.decode(), w)
            self.assertEqual(len(fitted.levels), 8)
            self.assertEqual(fitted.levels, tuple(sorted(fitted.levels)))

    def test_single_active_code_weighted_fisher_optimum(self):
        # A structural zero consumes one magnitude. Importance is (1, 5, 1).
        fit = quantize(((1, 3, 0),), 2, ((0, 2, 0),))
        self.assertEqual(fit.scale, Q(8, 3))
        self.assertEqual(fit.decode(), ((Q(8, 3), Q(8, 3), 0),))

    def test_kl_boundaries(self):
        # 29/20 lies above 1/log(2), but below the Euclidean midpoint.
        self.assertEqual(_assign(Q(29, 20), [Q(1), Q(2)]), 1)
        self.assertEqual(_assign(Q(36, 25), [Q(1), Q(2)]), 0)
        # Challenge the comparison with adjacent rational approximants.
        cut = Q(144269504088896340735992468100189213742664595415298, 10**50)
        self.assertEqual(_assign(cut, [Q(1), Q(2)]), 0)
        self.assertEqual(_assign(cut+Q(1, 10**50), [Q(1), Q(2)]), 1)
        self.assertEqual(_assign(Q(100), [Q(1), Q(2**120)]), 0)

    def test_active_bins_reach_stationary_means(self):
        w = ((1, 2, 3, 4, 6, 9, 12, 13, 14, 9000),)
        fit = quantize(w, 3)
        decoded = fit.decode()[0]
        centres = sorted(set(decoded))
        self.assertEqual(len(centres), 4)
        for x, y in zip(w[0], decoded):
            self.assertEqual(centres[_assign(Q(x), centres)], y)
        for c in centres:
            assigned = [x for x, y in zip(w[0], decoded) if y == c]
            self.assertEqual(c*len(assigned), sum(assigned))
        scaled = quantize([[7*x for x in w[0]]], 3)
        self.assertEqual(scaled.scale, 7*fit.scale)
        self.assertEqual(scaled.codes, fit.codes)
        self.assertEqual(scaled.levels, fit.levels)

    def test_payload_and_shape_rejections(self):
        for q in (Quantized(2, ((-1,),), (0,)*4, 1),
                  Quantized(2, ((1,),), (0,)*3, 1),
                  Quantized(2, ((2,),), (0, 1, 2, 3), 1),
                  Quantized(2, ((1,),), (0,)*4, 0)):
            with self.assertRaises(ValueError):
                q.decode()
        for bad in ((), ((1,), ()), ((1, 2), (3,))):
            with self.assertRaises(ValueError):
                quantize(bad, 2)
        with self.assertRaises(TypeError):
            quantize(((0.1,),), 3)
        with self.assertRaises(ValueError):
            quantize(((3,),), 1)

    def test_scale_reversal_under_optimal_uniform_mse(self):
        case = next(traps())
        w, xs = case.weights, case.inputs
        labels = [predict(w, x) for x in xs]
        self.assertEqual(sum(labels), len(labels)//2)
        for bits, count in zip((5, 4, 3, 2), (32, 0, 32, 0)):
            for optimise in (False, True):
                q, _ = uniform_round(w, bits, optimise)
                self.assertEqual(correct(q, xs, labels), count)
                if optimise:
                    # An independent enumeration over every pair of integer codes.
                    m = (1 << (bits-1))-1
                    loss = sum((a-b)**2 for a, b in zip(w[0], q[0]))
                    best = min(Q((200*j-139*i)**2, i*i+j*j)
                               for i, j in itertools.product(range(m+1), repeat=2)
                               if i or j)
                    self.assertEqual(loss, best)
            self.assertEqual(quantize(w, bits).decode(), w)


class AntiFlipTests(unittest.TestCase):
    h = ((2, 1), (1, 2))
    d = ((0, Q(1, 4)), (Q(1, 4), 0))
    w = ((5, 0), (0, 5))

    def test_generalised_eigenvalue_threshold(self):
        # Difference direction (1,-1) requires rho >= 1/4.
        def test(rho):
            return anti_flip(self.w, self.w, ((1, 0),), self.h, self.d, rho)
        self.assertTrue(test(Q(1, 4)).accepted)
        self.assertEqual(test(Q(1, 4)-Q(1, 10**40)).reason, "spectrum")
        self.assertFalse(_psd(((Q(0), Q(1)), (Q(1), Q(5)))))
        self.assertTrue(_psd(((Q(0), Q(0)), (Q(0), Q(5)))))
        with self.assertRaises(ValueError):
            test(1)

    def test_singular_and_asymmetric(self):
        x = ((1, 1),)
        self.assertEqual(anti_flip(self.w, self.w, x, ((1, 1), (1, 1)),
                                   self.d, Q(1, 4)).reason, "metric")
        with self.assertRaises(ValueError):
            anti_flip(self.w, self.w, x, self.h, ((1, 0), (1, 1)), Q(1, 4))

    def test_strictness_and_conservative_refusal(self):
        for w, q, x in ((((1,), (0,)), ((0,), (0,)), ((1,),)),
                        (((1,), (1,)), ((1,), (1,)), ((1,),)),
                        (((1,), (0,)), ((2,), (0,)), ((1,),))):
            cert = anti_flip(w, q, x, ((1,),), ((0,),), 0)
            self.assertFalse(cert.accepted)
            self.assertEqual(cert.witness[-2], cert.witness[-1])

    def test_finite_distribution_impossibility(self):
        a, b = cumulant_witness().values()
        self.assertEqual(a["error_moments"], ["0", "4", "0"])
        self.assertEqual(a["error_moments"], b["error_moments"])
        self.assertEqual((a["flips"], b["flips"]), (0, 1))
        self.assertEqual((a["accepted"], b["accepted"]), (True, False))

    def test_flow_alone_reverses_guard_recovers(self):
        _, case = traps()
        w, xs = case.weights, case.inputs
        labels = [predict(w, x) for x in xs]
        at_three = quantize(w, 3, case.calibration)
        self.assertEqual(correct(at_three.decode(), xs, labels), 0)
        guard = guarded_ladder(w, xs, case.metric, case.delta, case.rho,
                               (5, 4, 3, 2), case.calibration)
        self.assertEqual(guard[3].bits, 2)
        for bits, q in guard.items():
            self.assertLessEqual(q.bits, bits)
            self.assertEqual(correct(q.decode(), xs, labels), len(xs))
        refused = guarded_ladder(w, xs, case.metric, case.delta, case.rho,
                                 (3,), case.calibration)
        self.assertIsNone(refused[3])

    def test_random_nondiagonal_metric(self):
        rng = random.Random(42)
        accepted = 0
        for _ in range(200):
            w = tuple(tuple(rng.randint(-7, 7) for _ in range(2)) for _ in range(3))
            q = tuple(tuple(v+rng.randint(-2, 2) for v in row) for row in w)
            x = tuple(rng.randint(-4, 4) for _ in range(2))
            cert = anti_flip(w, q, (x,), self.h, self.d, Q(1, 4))
            if cert.accepted:
                self.assertEqual(predict(w, x), predict(q, x))
                accepted += 1
        self.assertTrue(10 < accepted < 190)


if __name__ == "__main__":
    unittest.main()

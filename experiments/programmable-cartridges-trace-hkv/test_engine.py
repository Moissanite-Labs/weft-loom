from fractions import Fraction as F
from itertools import product
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

import numpy as np

import pipeline
import native
import score
from certificates import fixture, certify, root_upper
from engine import (CartridgeExtractor, CoherenceRouter as Router,
                    HKVCompressor, attention, basis, memory)
from experiment import Toy, fit


def cpp(command, *args):
    text = command+" "+" ".join(" ".join(str(x) for x in np.asarray(a).ravel()) for a in args)
    result = subprocess.run([os.environ["REPLAY"]], input=text, capture_output=True, text=True,
                            check=False, timeout=30)
    if result.returncode:
        raise RuntimeError(result.stderr)
    return np.fromstring(result.stdout, sep=" ")


class Extraction(unittest.TestCase):
    def setUp(self):
        self.model = Toy(61)
        self.d = self.model.sequence(n=24, depth=3)
        self.g, self.x = self.d["routes"], self.d["activations"]
        self.b = fit(self.d)

    def test_parity(self):
        a = cpp("bank", [24, 12, 16, 3], Toy.ranks, self.d["tasks"], self.g, self.x)
        np.testing.assert_equal(a[:12], self.b.owner)
        py = np.stack([self.b.compose(self.g, self.x), self.b.compose(self.g, self.x, (1, 2, 3)),
                       self.d["dense"]], axis=1)
        np.testing.assert_allclose(a[12:].reshape(py.shape), py, atol=2e-11, rtol=0)

    def test_nonorthogonal_raw(self):
        rng = np.random.default_rng(347)
        x = rng.normal(size=self.x.shape)
        y = self.d["tasks"]
        ranks = [3, 2, 2, 2]
        b = CartridgeExtractor().fit(y, self.g, x, ranks)
        a = cpp("bank", [24, 12, 16, 3], ranks, y, self.g, x)
        np.testing.assert_allclose(a[12:].reshape(24, 3, 16)[:, 1],
                                   b.compose(self.g, x, (1, 2, 3)), atol=2e-10, rtol=0)

    def test_pca_optimum(self):
        rng = np.random.default_rng(7)
        x = rng.normal(size=(31, 9))
        locked = np.eye(9)[:, :3]
        u = basis(x, 2, locked)
        s = np.linalg.svd(x[:, 3:], compute_uv=False)
        self.assertAlmostEqual(np.linalg.norm(x-x@u@u.T)**2, np.linalg.norm(x)**2-s[:2]@s[:2])
        self.assertLess(np.linalg.norm(u.T@locked), 1e-12)

    def test_more_than_one_domain(self):
        g = np.ones_like(self.g)
        x = np.random.default_rng(1).normal(size=self.x.shape)
        def z(*ids):
            return self.b.compose(g, x, ids)
        np.testing.assert_allclose(z(2, 1), z(1)+z(2)-z(), atol=1e-12)
        np.testing.assert_allclose(self.b.compose(g, x, (1, 2, 3), False), x.sum(1), atol=1e-12)
        self.assertRaises(ValueError, z, 1, 1)
        self.assertRaises(ValueError, z, -1)

    def test_empty_and_unknown(self):
        g = np.array([[1, 0], [1, 0]])
        b = CartridgeExtractor().fit([1, 2], g, np.ones((2, 2, 3)), [3, 1, 1])
        self.assertEqual([u.shape[1] for u in b.bases], [1, 0, 0])
        self.assertRaises(ValueError, b.compose, [[1, 1]], np.ones((1, 2, 3)))
        self.assertRaises(ValueError, b.assign, [1, 3], g)
        self.assertRaises(ValueError, b.assign, [1, 2], -g)
        self.assertRaises(ValueError, b.compose, [[1, 0]], np.full((1, 2, 3), np.nan))

    def test_head_split(self):
        r = np.random.default_rng(7)
        h, w = r.normal(size=(15, 3, 4)), r.normal(size=(12, 12))
        np.testing.assert_allclose(pipeline.head_contributions(h, w).sum(1),
                                   h.reshape(15, -1)@w.T, atol=1e-12)


class Cache(unittest.TestCase):
    def check_joint(self, k, v, q, s, c, r, b, budget=0):
        l, t, d = k.shape
        a = HKVCompressor(s, c, r, b).fit(k, v)
        records = cpp("archive", [l, t, d, s, c, r, b], budget, k, v, q)
        self.assertEqual(records[0], a.bytes[1])
        for i, line in enumerate(records[1:].reshape(l, d+t+2)):
            y = a.read(i, q[i], budget)
            np.testing.assert_allclose(line[:-2], np.r_[y.out, y.prob], atol=3e-10, rtol=0)
            self.assertEqual(line[-1], y.skipped)
            self.assertGreaterEqual(line[-2], float(y.mass_cap))
            self.assertLessEqual(line[-2], budget)
            dense, p = attention(q[i], *a.restore(i))
            self.assertLessEqual(abs(p-y.prob).sum(), 2*float(y.mass_cap)+1e-12)
            if y.skipped == 0:
                np.testing.assert_allclose(dense, y.out, atol=1e-12)
        for row in a.audit(k, v, q, budget):
            self.assertLessEqual(row["output"], row["output_cap"]+1e-12)
            self.assertLessEqual(row["l1"], row["l1_cap"]+1e-12)

    def test_partial_groups(self):
        rng = np.random.default_rng(22)
        for s, r in ((3, 4), (1, 7), (8, 2), (2, 7)):
            k, v = rng.normal(size=(2, 5, 23, 7))
            self.check_joint(k, v, rng.normal(size=(5, 7)), s, 4, r, 6)

    def test_dyadic(self):
        for l in (4, 8, 16):
            self.check_joint(*fixture(l), l, 8, 8, 32)

    def test_boxes(self):
        k = np.array([[[40, -4, 0, 0]]*7+[[0, 0, 0, 0]]], float)
        v = np.arange(k.size).reshape(k.shape)/40
        q = np.array([[-1, 1, 0, 0]])
        for r in (1, 4):
            self.check_joint(k, v, q, 1, 1, r, 4, .0001)
            a = HKVCompressor(1, 1, r, 4).fit(k, v)
            self.assertEqual(a.read(0, q[0], .0001).skipped, 7)
            self.assertEqual(a.read(0, -q[0], .0001).skipped, 0)
            self.assertEqual(a.read(0, q[0], 1e-20).skipped, 0)

    def test_current_and_ownership(self):
        k, v, q = fixture(4)
        a = HKVCompressor(2, 8, 8).fit(k, v)
        before = a.read(0, q[0]).out
        probe = np.concatenate((q[:, None], np.ones((4, 2, 16))), axis=1)
        fresh = cpp("current", [4, 75, 16, 2, 8, 8, 32, 0], k, v, probe)
        k.fill(0)
        v.fill(0)
        changed = a.read(0, q[0], current=np.ones((2, 16)))
        np.testing.assert_allclose(fresh[1:17], changed.out, atol=2e-11)
        self.assertGreater(np.linalg.norm(changed.out-before), .01)
        np.testing.assert_equal(a.read(0, q[0]).out, before)
        self.assertRaises(ValueError, a.read, -1, q[0])
        self.assertRaises(ValueError, a.read, 0, q[0], 1)
        self.assertRaises(ValueError, a.read, 0, q[0], .1, np.ones((2, 16)))
        self.assertRaises(ValueError, memory, 3, 3, 4, 1, 3, 1, 1)
        self.assertRaises(ValueError, memory, 3, 5, 4, 1, 3, 3, 1)

    def test_prefix_causal(self):
        m = Toy(19)
        h = m.rng.normal(size=(25, 16))
        tasks = 1+np.arange(25)%3
        a = m.block(h, tasks)[1]
        h[-1] *= 100
        b = m.block(h, tasks)[1]
        np.testing.assert_equal(a[:-1], b[:-1])

    def test_rational_audit(self):
        for x in (F(2, 5), F(4), F(0), F(3, 2**170)):
            upper = root_upper(x)
            self.assertGreaterEqual(upper**2, x)
            self.assertTrue(upper == 0 or (upper-F(1, 2**64))**2 < x)
        k, v, q = fixture(4)
        a = HKVCompressor(4, 8, 8).fit(k, v)
        self.assertTrue(certify(k, v, q, a)["passes"])
        v[1, 1, 0] += 1
        self.assertFalse(certify(k, v, q, a)["passes"])

    def test_depth_counterexample(self):
        k = np.array([[[1], [-1], [-100]], [[-1], [1], [-100]]], float)
        a = HKVCompressor(2, 1, 1).fit(k, k)
        self.assertGreater(a.audit(k, k, [[1], [1]])[0]["l1"], 4/3)


class Routing(unittest.TestCase):
    def test_integral_and_monotone(self):
        pairs = list(product(range(-2, 3), repeat=4))+[(-32768, 32767, 32767, -32768)]
        scores = [Router.measure(r[:2], r[2:]) for r in pairs]
        py = [Router.actions.index(Router.decide(r[:2], r[2:])) for r in pairs]
        np.testing.assert_equal(cpp("route", [len(pairs), 2], pairs), py)
        self.assertEqual([a for _, a in sorted(zip(scores, py))], sorted(py))
        self.assertEqual(Router.decide([0], [0]), "verify")
        for n in (3, 8):
            self.assertEqual(Router.measure([1]*n, [-1]+[1]*(n-1)), F(1, n))
        self.assertRaises(ValueError, Router.decide, [1.0], [0])

    def test_stream_commit(self):
        session = Router([1]*8, 1)
        probe = [-1]+[1]*7
        run = lambda j, e: (j, probe)
        self.assertRaises(ArithmeticError, session.step, probe, 2, run=run,
                          verify=lambda: (3, probe), check=lambda x: False)
        self.assertEqual(session.active, 1)
        self.assertEqual(session.reference, (1,)*8)
        self.assertEqual(session.step(probe, 2, run=run, verify=lambda: (1, probe),
                                      check=lambda x: x == 2), ("swap", 2))
        self.assertEqual(session.active, 2)
        self.assertEqual(session.reference, tuple(probe))

    def test_fail_closed(self):
        calls = []
        def step():
            calls.append(1)
            return False
        self.assertRaises(ArithmeticError, Router.dispatch, [1], [1], keep=step, swap=step,
                          loop=step, verify=step, check=bool)
        self.assertEqual(len(calls), 2)


class Workflow(unittest.TestCase):
    def test_roundtrip_and_overlap(self):
        with tempfile.TemporaryDirectory(dir=os.environ["TMPDIR"]) as folder:
            base = Path(folder)
            a = pipeline.demo(base)["audit"]
            self.assertEqual(a["kv"]["ratio"], 8)
            self.assertLess(a["relative"]["selected"], 1e-12)
            self.assertRaises(ValueError, pipeline.audit, base/"bank.npz", base/"donor.npz",
                              8, 8, 8, 32)
            data = pipeline.load(base/"test.npz")
            data["family"] = np.asarray("nemotron-decision")
            self.assertRaises(ValueError, pipeline.validate, data)
            for name in ("keys", "values", "queries"):
                del data[name]
            pipeline.validate(data)
            data["dense"] *= 0
            self.assertRaises(ValueError, pipeline.validate, data)

    def test_resident_bank(self):
        with tempfile.TemporaryDirectory(dir=os.environ["TMPDIR"]) as folder:
            expected = pipeline.demo(folder)["fit"]["sha256"]
            path = Path(folder)/"bank.npz"
            model = Toy(7)
            model.sequence()
            d = model.sequence()
            chosen = np.flatnonzero(d["tasks"] == 1)
            pack = native.ReadoutBank(path, [1], expected=expected)
            units = set()
            def features(u, rows):
                units.add(u)
                return d["hidden"][chosen[rows], u]
            y = pack.apply(d["routes"][chosen], features)
            np.testing.assert_allclose(y, d["dense"][chosen], atol=1e-12)
            self.assertEqual(pack.payload, 2960)
            self.assertEqual(units, set(range(6)))
            self.assertRaises(ValueError, native.ReadoutBank, path, [1], expected="bad")

    def test_capture(self):
        with tempfile.TemporaryDirectory(dir=os.environ["TMPDIR"]) as folder:
            path = Path(folder)/"capture.npz"
            x = np.arange(12).reshape(2, 3, 2)
            g = np.array([[.25, .5, .25], [.4, .1, .5]])
            pair = native.routed([[1, 1, 2], [3, 1, 0]], g, x, 4)
            native.record(path, tokens=[[2, 3], [2, 4]], tasks=[1, 2], bank_input=pair,
                          dense=np.einsum("nu,nud->nd", g, x), family="qwen4",
                          revision="unit-test", site="toy")
            a = pipeline.load(path)
            self.assertEqual(a["routes"][0, 1], .75)
            self.assertEqual(a["activations"].shape, (2, 4, 2))

    def test_paired_evaluation(self):
        rows = [{"arm": arm, "id": str(j), "task": "example", "pass": arm == "dense",
                 "answer": "x", "ms": ms, "kv_bytes": 0, "looped_out": False, "fallback": False}
                for arm, ms in [("dense", 2), ("core", 1)] for j in range(6)]
        summary = score.evaluate(rows)["core"]["example"]
        self.assertEqual(summary["losses"], 6)
        self.assertEqual(summary["median_speed_ratio"], 2)
        self.assertEqual(summary["paired_p"], 1/32)
        self.assertRaises(ValueError, score.evaluate, rows[:-1])
        self.assertRaises(ValueError, score.evaluate, rows+[rows[0]])

    def test_invalid_cpp(self):
        for command in ("archive", "route", "bank", "other"):
            self.assertRaises(RuntimeError, cpp, command, 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)


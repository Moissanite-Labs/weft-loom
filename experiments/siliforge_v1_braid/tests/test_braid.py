"""Checks beyond parity: independent clocks, controlled faults and packet mutation."""
from dataclasses import replace
from fractions import Fraction as F
from itertools import permutations
import json
import math
import os
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest
import zlib
import numpy as np

import audit
import braid as b
import codec

ROOT = Path(__file__).resolve().parents[1]


class BraidTests(unittest.TestCase):
    def test_exact_clash(self):
        # Both tolerances are valid. The true joint winner is different.
        single = b.error_bound(2, F(1, 2), 2, 0, 1, 1)
        both = b.error_bound(2, F(1, 2), 2, 2, 1, 1)
        self.assertEqual((single, both), (3, 6))
        b.require_margin(7, 0, single, 1, 0)
        for delta, tail, err, gamma, er in ((7, 0, both, 1, 0), (6, 0, 3, 1, 0),
                                           (15, 2, 6, 1, 0), (20, 0, 1, 2, 1)):
            self.assertRaises(ValueError, b.require_margin, delta, tail, err, gamma, er)
        self.assertRaises(ValueError, b.error_bound, 8, 1, 0, 0)
        self.assertEqual(b.error_bound(8, F(1, 2), 1, 0), F(255, 128))

    def test_tail_and_replay(self):
        g = np.random.default_rng(132)
        m = g.integers(-80, 81, size=(2, 800, 9), dtype=np.int64)
        a = g.integers(-8, 9, size=m.shape, dtype=np.int64)
        d = g.integers(-4, 5, size=m.shape, dtype=np.int64)
        perturbed = m+a+2*d
        called = []
        def replay(idx):
            called.extend(idx)
            return m[:, idx]
        y, v, retry, obs, _, tail, bound = b.clock(
            perturbed, abs(a).max(axis=(0, 2)), abs(d).max(axis=(0, 2)),
            adaptive=True, replay=replay)
        def unroll(f):
            # Direct weighted sum over all visits, no early stopping.
            return [sum(f[i % 2] * (1 << (8-t+1+i)) for i in range(t))
                    for t in range(2, 9, 2)]
        ref = unroll(m)[-1]
        h = unroll(perturbed)
        np.testing.assert_array_equal(y, ref.argmax(axis=1))
        np.testing.assert_array_equal(called, np.flatnonzero(retry))
        self.assertTrue(np.any(retry) and np.any(v < 8))
        self.assertTrue(np.all(abs(ref-h[-1]).max(axis=1) <= bound))
        for t in range(2, 9, 2):
            sel = v == t
            x = h[t//2-1]
            np.testing.assert_array_equal(obs[sel], x[sel].argmax(axis=1))
            np.testing.assert_array_equal(tail[sel], abs(x-h[-1])[sel].max(axis=1))
        self.assertRaises(ValueError, b.settle, m*2**45, False, bound)
        self.assertRaises(ValueError, b.clock, m, -bound, bound, adaptive=True, replay=replay)

    def test_walk_and_faults(self):
        g = np.random.default_rng(521)
        for n in (7, 109, 511):
            edges = g.integers(n, size=n)
            for hops in range(20):
                np.testing.assert_array_equal(b.walk(edges, hops, True), b.walk(edges, hops, False))
        self.assertRaises(ValueError, b.walk, np.array([0]), -1, True)
        self.assertRaises(ValueError, b.walk, np.array([-1]), 9, True)
        case = b.generate(5, 256)
        r = b.execute(case)
        self.assertIn(6, audit.paired_clash(r))
        self.assertTrue((r[0, 5, :, 1] != case.truth).any())
        self.assertTrue((r[0, 12, :, 2] != case.truth%4).any())
        for i in range(16):
            np.testing.assert_array_equal(r[1, i, :, 1], case.truth)
            np.testing.assert_array_equal(r[1, i, :, 0], r[0, 0, :, 0])
        r[1, 15, 7, 0] ^= 1
        self.assertRaises(ArithmeticError, audit.counts, case, r, 15, 1)
        self.assertRaises(ValueError, b.graph, replace(case, router=np.zeros_like(case.router)),
                          True, False)

    def test_all_orders(self):
        report = json.loads((ROOT/"results"/"matrix.json").read_text())
        v = report["matrix"]
        self.assertEqual(len(v), 16)
        self.assertEqual(len(report["seeds"]), 10)
        price = [x["guard_pair_bytes"] for x in v]
        lower = {bit: min(F(price[m], price[m | bit]) for m in range(16) if not bit & m)
                 for bit in (1, 2, 4, 8)}
        self.assertTrue(min(lower.values()) > 1)
        self.assertEqual(math.prod(lower.values()), F(report["product_floor"]))
        for order in permutations(lower):
            prev, gain = 0, F(1)
            for bit in order:
                gain *= F(price[prev], price[prev | bit])
                prev |= bit
            self.assertGreaterEqual(gain, math.prod(lower.values()))
            self.assertEqual(gain, F(report["speedup"]))

    def test_native_corruption_and_routes(self):
        binaries = [Path(k) for k in os.environ["BRAID_BINARIES"].split(os.pathsep)]
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/"case"
            c = b.generate(1, 64)
            c.save(path)
            good = path.read_bytes()
            fake = bytearray(good)
            struct.pack_into("<d", fake, 12+64*64*8, -1.)  # out-of-range edge
            def repair(buf):
                struct.pack_into("<I", buf, 8, zlib.crc32(buf[12:]))
                return bytes(buf)
            forged = bytearray(good)
            forged[-sum(c.sizes)+4] = 7
            for bad in (b"", good[:100], good+b"1", good[:-1]+bytes([good[-1]^1]),
                        repair(fake), repair(forged)):
                path.write_bytes(bad)
                for binary in binaries:
                    p = subprocess.run([binary, path], capture_output=True)
                    self.assertEqual(p.returncode, 2, p.stderr)
                    self.assertFalse(p.stdout)
                    self.assertIn(b"invalid", p.stderr)
            # Also exercise all three families in the native interpreter.
            for rate in range(2, 5):
                w = (c.router[0], c.up[0], c.down[0])
                panels = tuple(codec.encode(x, rate, kappa=k) for x, k in zip(w, [3, 50, 80]))
                arrays = [np.stack((x, codec.decode(blob))) for x, blob in zip(w, panels)]
                c2 = replace(c, router=arrays[0], up=arrays[1], down=arrays[2], panels=panels)
                c2.save(path)
                for binary in binaries:
                    audit.native(binary, [path], b.execute(c2))


if __name__ == "__main__":
    unittest.main()

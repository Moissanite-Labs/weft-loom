import tempfile
from pathlib import Path
import unittest

import numpy as np
import forge
import planner
import runtime


class RuntimeTests(unittest.TestCase):
    def test_store_to_clock(self):
        g = np.random.default_rng(517)
        plan = planner.fixture_plan()
        with tempfile.TemporaryDirectory() as tmp:
            source, output = Path(tmp)/"arrays", Path(tmp)/"bin"
            forge.demo_inputs(plan, source)
            store = forge.Store(plan, output, forge.convert(plan, source, output))
            x = g.normal(size=(17, 64))
            w = np.load(source/"embedding.npy", allow_pickle=False)
            h = np.rint(1024*(x @ w.T)).astype(np.int64)
            k = g.integers(-90, 90, size=(2, *h.shape), dtype=np.int64)
            q = runtime.projected_drive(store, "embedding", x, k//4*4)
            y = runtime.commit(*q, h, k)[0]
            state = np.zeros_like(h)
            for t in range(8):
                state = state//2+256*(h+2*k[t%2])
            np.testing.assert_array_equal(y, state.argmax(axis=1))
            self.assertRaises(ValueError, runtime.commit, *q, h, k.astype(float))

    def test_cache_and_cartridges(self):
        g = np.random.default_rng(8)
        k, v = g.normal(size=(2, 5, 133, 16))
        h = runtime.HKV(k, v, hot=9, span=2, rank=6)
        self.assertEqual(h.nbytes, 16*(5*9*16+3*124*6))
        q = g.normal(size=(8, 16))
        for t in range(5):
            x, y = k[t].copy(), v[t].copy()
            for a, origin in ((x, k), (y, v)):
                a[:-9, :6] = origin[min(t//2*2+1, 4), :-9, :6]
                a[:-9, 6:] = 0.
            p = np.exp(q @ x.T / 4)
            out = (p/p.sum(axis=1, keepdims=True)) @ y
            np.testing.assert_allclose(h.read(t, q), out, atol=1e-14)
        self.assertRaises(ValueError, h.read, 5, q)
        bank = g.normal(size=(4, 7, 16))
        view = runtime.CartridgeBank.mount(bank, [1, 2, 0])
        self.assertRaises(ValueError, runtime.CartridgeBank.mount, bank, [1, 1, 0])
        owner = np.arange(len(q))%3
        expected = np.stack([(bank[0]+bank[i+1]) @ x for i, x in zip(owner, q)])
        np.testing.assert_allclose(expected, view.read(q, owner), atol=1e-14)
        self.assertRaises(ValueError, view.read, q, owner+1)


if __name__ == "__main__":
    unittest.main()

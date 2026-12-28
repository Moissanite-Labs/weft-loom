"""Independent checks of moment arithmetic, packed formats and guard decisions."""
from fractions import Fraction as F
from hashlib import sha256
import unittest
import numpy as np

import codec as c
import sphere as sm


def reference_kurtosis(a):
    values = list(map(F, a.ravel().tolist()))
    mean = sum(values)/len(values)
    delta = [(x-mean)**2 for x in values]
    denom = sum(delta)**2
    return len(values)*sum(q*q for q in delta)/denom if denom else F(0)


def replace_and_seal(blob, start, data):
    edited = bytearray(blob)
    edited[start:start+len(data)] = data
    edited[32:64] = sha256(edited[:32]+edited[64:]).digest()
    return bytes(edited)


class CodecTests(unittest.TestCase):
    def test_integer_and_ieee_exact_moments(self):
        rng = np.random.default_rng(313)
        for dtype in ['<f2', '<f4', '>f4', 'f8', '>f8', 'i8', 'u8']:
            a = (rng.random(size=(6, 23))*50).astype(dtype)[:, ::3]
            if a.dtype.kind == 'f':
                info = np.finfo(dtype)
                a[0, :] = [0, -0., info.max, -info.max, info.tiny,
                           info.smallest_subnormal, -info.smallest_subnormal, 1]
            self.assertEqual(c.kurtosis(a), reference_kurtosis(a))
        # Largest possible absolute mantissa in every term of one full bin.
        for sign in [1., -1.]:
            a = np.full(32768, sign*np.finfo('f4').max, dtype='f4')
            self.assertEqual(c.kurtosis(a), 0)
            a = np.r_[a, a, np.float32(0.)]
            self.assertEqual(c.kurtosis(a), F(1+65536**3, 65536*65537))

    def test_exact_band_edges(self):
        # Two opposite impulses in n entries have Pearson kurtosis n/2.
        for n, band in [(80, 'W80'), (81, 'LUT'), (159, 'LUT'), (160, 'RVQ')]:
            x = np.zeros(n)
            x[:2] = [-1., 1.]
            self.assertEqual(c.kurtosis(x), F(n, 2))
            self.assertEqual(c.route(c.kurtosis(x)), band)
        self.assertEqual(c.route(40+F(1, 2**200)), 'LUT')
        self.assertEqual(c.route(80-F(1, 2**200)), 'LUT')
        self.assertRaises(ValueError, c.route, -1)
        self.assertRaises(ValueError, c.kurtosis, [1., np.nan])

    def test_symmetry_search(self):
        self.assertEqual(len(np.unique(c.W80, axis=0)), 80)
        np.testing.assert_allclose(np.linalg.norm(c.W80, axis=1), 1.)
        rng = np.random.default_rng(857)
        x = np.vstack((rng.normal(size=(1024, 4)), np.zeros((1, 4)), c.W80))
        selected = c.W80[c.w80_direction(x)]
        np.testing.assert_allclose(np.sum(x*selected, axis=1), (x @ c.W80.T).max(axis=1),
                                   rtol=2.e-15)

    def test_sphere_v4_golden_planes(self):
        # Digest of group words followed by fixed-rate packed code bytes.
        hashes = {
            2: '06ad3368ea81a3daee53ff1ae89b7ed13a72013e497e776aa98c7c1d652ac83b',
            3: '12a17e1b279449b36c6d3b7faec593816578edd8d6fee5918c84729c4cfcf86b',
            4: '4ccf67daa3f2d1ad573eb950887350b650ae792327b62212be9d25dc74804fb2',
        }
        w = ((np.arange(7*192, dtype=float)*109) % 997-498).reshape(7, 192)/512
        for bits, target in hashes.items():
            blob = c.encode(w, bits, kappa=55, guarded=False)
            self.assertEqual(sha256(blob[320+192:]).hexdigest(), target)

    def test_shapes_accounting_and_streaming(self):
        rng = np.random.default_rng(313)
        w = rng.normal(size=(12, 192)).astype('f4')
        for k, band in ((3, 'W80'), (55, 'LUT'), (100, 'RVQ')):
            for bits in (2, 3, 4):
                blob = c.encode(w, bits, kappa=k)
                self.assertEqual(c.inspect_blob(blob)['route'], band)
                self.assertEqual(len(blob), 320+192+(2+8*bits)*w.size//64)
                self.assertEqual(blob, c.encode(w, bits, kappa=k, chunk_rows=5))
                y = c.decode(blob)
                np.testing.assert_array_equal(y, np.concatenate(list(c.iter_decode(blob, 7))))
                self.assertLess(float(np.mean((w-y)**2)), .32)
                z = np.zeros((1, 64))
                np.testing.assert_array_equal(c.decode(c.encode(z, bits, kappa=k)), z)
        for spikes, family in ((20, 'W80'), (10, 'LUT'), (2, 'RVQ')):
            w = np.zeros((4, 128))
            w.flat[:spikes] = np.tile([-1., 1.], spikes//2)
            self.assertEqual(c.inspect_blob(c.encode(w))['route'], family)

    def test_residual_cannot_worsen(self):
        rng = np.random.default_rng(1)
        w = rng.normal(size=(16, 64))
        w[:, 3] *= 40
        for bits in (2, 3, 4):
            table = c._dictionary(w, bits, np.ones(64))
            meta, code = c._rvq_fit(w, bits, table)
            ids = sm.unpack(code, bits).reshape(-1, 2)
            first = table[0, ids[:, 0]].astype(float)
            both = first + table[1, ids[:, 1]]
            target = (w/sm.gain(meta, 9)[:, None]).reshape(-1, 2)
            self.assertTrue(np.all(np.sum((target-both)**2, axis=1)
                                   <= np.sum((target-first)**2, axis=1)))
            self.assertTrue(np.any(ids[:, 1]))

    def test_guard_and_schur(self):
        rng = np.random.default_rng(0)
        w = rng.normal(size=(17, 128))
        x = rng.normal(size=(20, 128))
        x[:, 64:] = x[:, :64]+x[:, 64:]*.05
        d = np.exp2(c.equiquant(w, x).astype(float))
        np.testing.assert_allclose(x @ w.T, (x*d) @ (w/d).T)
        h = ((x*d).T @ (x*d))/len(x)+np.eye(128)*1.e-4
        e = rng.normal(size=64)
        f = -e @ c.schur_feedback(x, d)[0]
        np.testing.assert_allclose((np.r_[e, f] @ h)[64:], 0., atol=1.e-12)
        base = c.decode(c.encode(w, 3, samples=x, guarded=False))
        proposal = c.encode(w, 3, samples=x)
        self.assertTrue(c.inspect_blob(proposal)['smoothed'])
        y = c.decode(proposal)
        self.assertLess(np.sum((x @ (w-y).T)**2), np.sum((x @ (w-base).T)**2))
        ref, old, new = [(x @ q.T).argmax(axis=1) for q in (w, base, y)]
        self.assertTrue(np.all((old != ref) | (new == ref)))
        self.assertFalse(c.anti_flip(1., .1, [1, 2], [1, 1], [2, 2]))
        self.assertFalse(c.anti_flip(1., 2., [1], [0], [1]))
        self.assertTrue(c.anti_flip(1., .5, [1], [0], [1]))

    def test_discrete_transition(self):
        self.assertEqual(c.ssm_guard(np.array([[-.5, .125], [.25, -.125]])), F(5, 8))
        self.assertEqual(c.ssm_guard([[-.5, .75]]), F(3, 4))
        self.assertRaises(ValueError, c.ssm_guard, [1., .75])
        self.assertRaises(ValueError, c.ssm_guard, [[.5, .5], [.1, 0.]])
        self.assertRaises(ValueError, c.ssm_guard, [[.5, .5, 0.], [.1, 0., 0.]])
        diagonal = np.linspace(-.5, .5, 64)[None, :]
        blob = c.encode(diagonal, 4, ssm=True)
        self.assertLess(c.ssm_guard(c.decode(blob)), 1)
        self.assertRaises(ValueError, c.encode, 2*diagonal, ssm=True)
        self.assertLess(c.ssm_guard(c.decode(c.encode(np.eye(64)*.1, 4, ssm=True))), 1)

    def test_reject_corruption_and_illegal_codes(self):
        w = np.ones((1, 64))
        blob = c.encode(w, 3)
        for pos in (0, 7, 32, 64, 321, len(blob)-1):
            bad = bytearray(blob)
            bad[pos] ^= 1
            self.assertRaises(ValueError, c.decode, bytes(bad))
        for bad in [blob[:-1], blob+b'X', b'', replace_and_seal(blob, 64, b'x'),
                    replace_and_seal(blob, 320, b'\x07'),
                    replace_and_seal(blob, 384, b'\xff\xff'),
                    replace_and_seal(blob, 386, b'\xf0')]:
            self.assertRaises(ValueError, c.decode, bad)
        self.assertRaises(ValueError, c.encode, w[:, :63])
        self.assertRaises(ValueError, c.encode, w, 5)
        self.assertRaises(ValueError, c.encode, w, 3, chunk_rows=0)
        self.assertRaises(ValueError, c.encode, w*np.nan)


if __name__ == '__main__':
    unittest.main()

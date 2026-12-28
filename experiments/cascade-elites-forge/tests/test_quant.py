import itertools
import json
from pathlib import Path
from random import Random
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from cascade_elites import CascadeElites, cascade
from cascade_elites.quant import Quant, ROTATIONS, D, weights


class QuantTests(unittest.TestCase):
    def test_reward_hacking_is_quarantined(self):
        q = Quant(300, 3, train=[5, 13]*128, guard=[95, -95]*32)
        honest, overfit = (0,4,14,37,95), (0,5,13,17,18)
        self.assertEqual(q.stage1(overfit), {"ok":True, "proxy":0})
        self.assertGreater(q.stage1(honest)["proxy"], 0)
        self.assertEqual(q.measure(overfit, 1)[0], 0)
        q.sample = lambda rng: honest
        q.mutate = lambda parent, d, rng: overfit
        run = CascadeElites(q, 5, "chain")
        self.assertEqual(run.run(2).genome, honest)
        self.assertEqual(run.visits, [2,2,2,1])
        self.assertEqual(run.failures, [0,0,1,0])
        rejection = json.loads(run.events[-1])["trace"][-1]
        self.assertEqual(rejection["kind"], "shift")
        self.assertEqual(rejection["error"], 64*(77*D)**2)
        self.assertEqual(rejection["limit"], 0)
        self.assertEqual(rejection["worst"], 0)
        self.assertEqual({x.genome for x in run.archive.frontier.values()}, {honest})
        self.assertFalse(any(x.genome == overfit for x in run.archive.cells[0].values()))

    def test_no_test_data_in_search(self):
        calls = []
        def draw(seed, split):
            self.assertNotEqual(split, "test")
            calls.append(split)
            return weights(seed, split)
        with patch("cascade_elites.quant.weights", draw):
            q = Quant(555, 4)
            g = CascadeElites(q, 9).run(80).genome
            q.certificate(g)
        self.assertEqual(calls, ["train", "guard"])
        self.assertGreater(q.test(g), 0)
        with self.assertRaises(ValueError):
            Quant(0, 4, train=(1,2), guard=(1,2))

    def test_independent_exhaustive_decoder(self):
        rng = Random(13)
        pairs = [(0,0), (-512,512), (512,511), (3,-9)]
        pairs += [(rng.randint(-512,512), rng.randint(-512,512)) for _ in range(28)]
        for bits in (3,4):
            q = Quant(521, bits, train=itertools.chain.from_iterable(pairs))
            for r,(a,b) in enumerate(ROTATIONS):
                self.assertEqual(a*a+b*b, D**2)
                g = (r, *q.sample(rng)[1:])
                out = q.measure(g, 1)
                levels = [sign*v for sign in (-1,1) for v in g[1:]]
                # Enumerate the full Cartesian product in unrotated coordinates.
                error = sum(min((D*x-a*u+b*v)**2 + (D*y-b*u-a*v)**2
                                for u,v in itertools.product(levels, repeat=2))
                            for x,y in pairs)
                self.assertEqual(out[0], error)
                self.assertEqual(q.ref[1][r].stats(g[1:]), (error, out[1]))
                self.assertEqual(sum(out[4:4+q.m]), len(pairs)*2)
                self.assertEqual(sum(out[-q.m:]), error)

    def test_invalid_and_tampered_tables(self):
        q = Quant(700, 3)
        for bad in [(0,1,2), (0,1,2,3,513), (0,1,1,2,3), (-1,1,2,3,4)]:
            self.assertFalse(cascade(q, bad)[0]["ok"])
        g = (0, *q.base)
        report = q.stage2(g)
        for key in ("score", "secondary", "features", "guard"):
            q.stage2 = lambda g: dict(report, **{key:[0,1] if key=="features" else 999})
            verdict = cascade(q, g)[-1]
            self.assertEqual((verdict["kind"], verdict["field"]), ("certificate_mismatch", key))

    def test_resume_after_migration(self):
        with TemporaryDirectory() as td:
            path = Path(td)/"quant"
            r = CascadeElites(Quant(111, 4), 201)
            r.run(57)
            pin = r.checkpoint(path)
            clone = CascadeElites.resume(Quant(111, 4), path, pin)
            self.assertEqual(clone.run(64), r.run(64))
            self.assertEqual(clone.events, r.events)
            with self.assertRaises(ValueError):
                CascadeElites.resume(Quant(111, 3), path, pin)

    def test_cascade_and_eager_agree(self):
        for b in (3, 4):
            q, rng = Quant(202, b), Random(201)
            for _ in range(60):
                g = q.sample(rng)
                z = [q.stage0(g), q.stage1(g), q.stage2(g), q.stage3(g)]
                self.assertEqual(cascade(q, g)[-1]["ok"], all(s["ok"] for s in z))

    def test_cpp_centroid_follows_feedback(self):
        q = Quant(100, 3)
        g = (0, *q.base)
        def step(j, v):
            return q.mutate(g, dict(channel=j, count=2, magnitude=v*D*2), Random(0))
        self.assertEqual(step(0, 8), (0,8,14,37,95))
        self.assertEqual(step(1, 17), (0,4,17,37,95))

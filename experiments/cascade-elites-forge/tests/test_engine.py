import hashlib
import json
import os
import sys
import tempfile
import time
import unittest
from fractions import Fraction
from itertools import product
from pathlib import Path
from random import Random

from assess import check_log, matched_null
from cascade_elites import Archive, Entry, CascadeElites, cascade
from cascade_elites.adapters import CommandMutator, apply_edit, isolated
from cascade_elites.engine import canonical, digest


class Toy:
    widths = (1,)
    identity = "toy.v1"

    def sample(self, rng):
        return (rng.randrange(2, 20),)

    def mutate(self, g, feedback, rng):
        return (g[0]+rng.choice((-2, -1, 1, 2)),)

    def stage0(self, g):
        return dict(ok=len(g)==1, length=len(g))

    def stage1(self, g):
        return dict(ok=g[0] >= 0, min=0)

    def stage2(self, g):
        return dict(ok=g[0] <= 20, max=20, features=[Fraction(g[0], 3)],
                    score=Fraction(g[0], 7), secondary=-g[0])

    def stage3(self, g):
        return dict(ok=g[0] != 13, forbidden=13, bind=dict(score=Fraction(g[0], 7)))


class EngineTests(unittest.TestCase):
    def test_every_cut_and_all_pass(self):
        dom = Toy()
        for index, g in enumerate([(), (-1,), (21,), (13,)]):
            t = cascade(dom, g)
            self.assertEqual(len(t), index+1)
            self.assertFalse(t[-1]["ok"])
        for n in range(-5, 26):
            full = all(fn((n,))["ok"] for fn in (dom.stage0, dom.stage1, dom.stage2, dom.stage3))
            self.assertEqual(cascade(dom, (n,))[-1]["ok"], full)

    def test_fail_closed_on_nonexact_or_missing_verdict(self):
        for x in (0.25, float("nan"), True, "1"):
            dom = Toy()
            dom.stage2 = lambda g: dict(ok=True, score=x, features=[0], secondary=1, err=0)
            with self.assertRaises(TypeError):
                cascade(dom, (5,))
        dom.stage2 = lambda g: {"score": 9}
        with self.assertRaises(ValueError):
            cascade(dom, (5,))

    def test_cell_ties_and_tradeoffs(self):
        a = Archive((5,), 3)
        self.assertEqual(a.bin([Fraction(-1, 8)]), (-1,))
        vals = [Entry((i,), Fraction(10**24, 3)+Fraction(score, 9), extra,
                      (i,), canonical({"conflict":i}))
                for i, (score, extra) in enumerate([(2,4), (1,8), (2,4), (3,3)])]
        for e in vals:
            a.insert(0, e)
        self.assertEqual(a.best[0], vals[-1])
        self.assertEqual(set(a.frontier.values()), set(vals[1:]))
        self.assertEqual(len(a.migrate()), 1)
        self.assertIsNone(a.best[2])
        self.assertEqual(a.best[1].feedback, {"conflict": 3})
        a.migrate()
        self.assertEqual(a.best[2], vals[-1])

    def test_monotone_fuzz(self):
        rng = Random(42)
        a = Archive((2, 3), 4)
        for i in range(280):
            old = {(j,k):e.rank for j,t in enumerate(a.cells) for k,e in t.items()}
            prior = list(a.frontier)
            e = Entry((i,), rng.randrange(8), rng.randrange(8),
                      (rng.randrange(8),rng.randrange(8)), b"{}")
            a.insert(i%4, e)
            if i%7 == 0:
                a.migrate()
            for (j,k), rank in old.items():
                self.assertGreaterEqual(a.cells[j][k].rank, rank)
            for x,y in prior+[(e.score,e.secondary)]:
                self.assertTrue(any(s>=x and t>=y for s,t in a.frontier))
            for (x,y),(s,t) in product(a.frontier, repeat=2):
                if (x,y) != (s,t):
                    self.assertFalse(x>=s and y>=t)

    def test_checkpoint_resume_tampering_and_domain_drift(self):
        with tempfile.TemporaryDirectory() as td:
            p = Path(td)/"state"
            a = CascadeElites(Toy(), 4, migration=12)
            a.run(69)
            pin = a.checkpoint(p)
            b = CascadeElites.resume(Toy(), p, pin)
            a.run(68)
            b.run(68)
            self.assertEqual((a.head, a.events, a.winner), (b.head, b.events, b.winner))
            other = Toy()
            other.identity = "toy.v2"
            with self.assertRaisesRegex(ValueError, "domain"):
                CascadeElites.resume(other, p, pin)
            data = json.loads(p.read_bytes())
            data["events"][2]["genome"][0] += 1
            p.write_bytes(canonical(data))
            with self.assertRaisesRegex(ValueError, "digest"):
                CascadeElites.resume(Toy(), p, pin)
            with self.assertRaisesRegex(ValueError, "oracle"):
                CascadeElites.resume(Toy(), p, digest(data))
            p.write_bytes(b"\n".join(a.events))
            check_log(p, digest(a.config), a.head, len(a.events))
            p.write_bytes(b"\n".join(a.events[::-1]))
            with self.assertRaises(ValueError):
                check_log(p, digest(a.config), a.head, len(a.events))

    def test_obstructions_are_delivered(self):
        observed = []
        dom = Toy()
        dom.sample = lambda r: (8,)
        def mutate(g, d, r):
            observed.append(d)
            return [(21,), (8,), (9,)][len(observed)-1]
        run = CascadeElites(dom, 2, "chain", mutator=mutate, mutator_id="feedback")
        self.assertEqual(run.run(4).genome, (9,))
        self.assertEqual(observed[1]["rejection"]["max"], 20)
        self.assertEqual(observed[2]["nonwinner"]["score"], Fraction(8,7))

    def test_process_timeout_and_crash(self):
        d = Toy()
        self.assertEqual(cascade(d, (3,)), isolated(d, (3,), 2))
        d.stage1 = lambda g: time.sleep(10)
        self.assertEqual(isolated(d, (3,), .05)[0]["kind"], "timeout")
        d.stage1 = lambda g: os._exit(9)
        self.assertEqual(isolated(d, (3,), 2)[0]["status"], 9)

    def test_mock_command(self):
        body = ('import json,sys; p=json.load(sys.stdin); '
                'print(json.dumps(dict(base=p["base"],search="7",replace=str(p["feedback"]["fix"]))))')
        cmd = CommandMutator((sys.executable, "-I", "-B", "-c", body))
        self.assertEqual(cmd((7,), {"fix": 11}, Random(1)), (11,))
        code = CommandMutator(cmd.argv, encoding="utf8")
        self.assertEqual(bytes(code(tuple(b"return 7"), {"fix": 9}, Random(1))), b"return 9")
        slow = CommandMutator((sys.executable, "-c", "import time; time.sleep(5)"), timeout=.05)
        with self.assertRaises(TimeoutError):
            slow((1,), {}, Random(1))

    def test_no_partial_ambiguous_or_stale_edit(self):
        base = hashlib.sha256(b"aaa").hexdigest()
        for bad in [dict(base=base, search="aa", replace="b"),
                    dict(base=base, search="b", replace="x"),
                    dict(base="x", search="aaa", replace="x"), dict(base=base, rewrite="x")]:
            with self.assertRaises(ValueError):
                apply_edit("aaa", bad)
        self.assertEqual(apply_edit("aaa", dict(base=base,rewrite="x"), True), "x")

    def test_matched_null(self):
        self.assertFalse(matched_null([0]*12)["passed"])
        self.assertFalse(matched_null([-1]*12)["passed"])
        self.assertEqual(matched_null([1]*10+[0])["one_sided"], "1/1024")
        deltas = [2,5,-1,1,0,-3,8]
        n = sum(sum(p) >= sum(deltas) for p in product(*[(d,-d) for d in deltas]))
        self.assertEqual(Fraction(matched_null(deltas)["one_sided"]), Fraction(n,128))

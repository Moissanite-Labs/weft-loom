"""Exhaustive small problems and independent inventory checks."""
import hashlib
import itertools
import json
from fractions import Fraction as F
from pathlib import Path
import random
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src" / "python"))
import planner as p


class AllocationTests(unittest.TestCase):
    def test_exhaustive(self):
        rng = random.Random(90217)
        for _ in range(128):
            rows = []
            for _ in range(rng.randint(1, 5)):
                weight = F(rng.randint(1, 40), rng.randint(1, 19))
                width = rng.randint(1, 16)
                rows.append([p.Choice(width*b, weight*(16 - F(256, 4**b)), b)
                             for b in (2, 3, 4)])
            starts = sum(r[0].cost for r in rows)
            cap = rng.randrange(starts, 2 * starts + 1)
            oracle = max((sum(x.gain for x in trial), -sum(x.cost for x in trial))
                         for trial in itertools.product(*rows) if sum(x.cost for x in trial) <= cap)
            spent, gain, path = p.allocate(rows, cap)
            self.assertEqual((gain, -spent), oracle)
            picked = [row[b-2] for row, b in zip(rows, path, strict=True)]
            self.assertEqual((spent, gain), (sum(x.cost for x in picked),
                                            sum(x.gain for x in picked)))

    def test_indivisible_upgrades(self):
        # The first upgrade has higher gain per byte but blocks a better pair.
        menus = [[p.Choice(0, 0, 2), p.Choice(c, F(v), 3)]
                 for c, v in ((5, 8), (4, 6), (4, 6))]
        self.assertEqual(p.allocate(menus, 8), (8, F(12), (2, 3, 3)))
        tiny = F(1, 1 << 120)
        self.assertEqual(p.allocate([[p.Choice(3, 1, 2), p.Choice(4, 1+tiny, 3)],
                                     [p.Choice(1, 0, 2), p.Choice(2, 1, 3)]], 5),
                         (5, 2, (2, 3)))
        self.assertEqual(p.allocate([[p.Choice(3, 1, 2), p.Choice(4, 1+tiny, 3)]], 4),
                         (4, 1+tiny, (3,)))

    def test_invalid(self):
        for rows, cap in (([[]], 1), ([[p.Choice(2, 3, 4)]], 1),
                          ([[p.Choice(0, .5, 3)]], 1), ([], -1), ([], 1.1)):
            with self.assertRaises(ValueError):
                p.allocate(rows, cap)

    def audit_plan(self, plan):
        m, h, cfg = plan["memory"], plan["host"], plan["profile"]
        self.assertEqual(m["budget"], {p.RTX: 7730941132, p.MAC: 55834574848}[plan["target"]])
        self.assertEqual(sum(m[k] for k in ("weights", "scales", "metadata", "kv", "scratch")),
                         m["total"])
        self.assertEqual(m["total"] + m["free"], m["budget"])
        self.assertGreaterEqual(m["free"], 0)
        self.assertEqual(m["scratch"], sum(plan["buffers"].values()))
        self.assertEqual(h["total"], sum(h[k] for k in ("weights", "scales", "metadata", "staging")))
        slots = plan["placement"]
        self.assertEqual(slots["hot_per_layer"] + slots["cold_per_layer"], cfg["experts"])
        if plan["target"] == p.MAC:
            self.assertEqual(h["total"], 0)
        if slots["cold_per_layer"]:
            self.assertEqual(plan["target"], p.RTX)
            self.assertGreater(h["staging"], 0)
            self.assertEqual(h["staging"], plan["buffers"]["pcie_double_buffer"])
            self.assertEqual((h["total"] - h["staging"]) * 2,
                             h["staging"] * slots["cold_per_layer"] * cfg["layers"])
        c = plan["cache"]
        n, w, visit = plan["context"], cfg["head_dim"], c["owners"]
        self.assertEqual(c["dense"], 4 * visit * n * cfg["kv_heads"] * w)
        old = n - c["hot"]
        groups = (visit + c["span"] - 1) // c["span"]
        packed = 4 * cfg["kv_heads"] * (visit*c["hot"]*w +
            groups*c["rank"]*(old + w + (old+c["block"]-1)//c["block"]))
        self.assertEqual(packed, m["kv"])
        names, digest, count = set(), hashlib.sha256(), 0
        sizes = {k: [0, 0, 0] for k in ("device", "host")}
        for x in p.tensors(plan):
            self.assertNotIn(x["name"], names)
            names.add(x["name"])
            digest.update((json.dumps(x, separators=(",", ":"), sort_keys=True)+"\n").encode())
            r, d = x["shape"]
            n, b = r*d, x["bits"]
            count += n
            self.assertEqual(d % 64, 0)
            if x["role"] == "linear":
                self.assertIn(b, p.RATES)
                fees = [n*b//8, n//32, 320+d]
            else:
                self.assertEqual(b, 32)
                fees = [4*n, 0, 0]
            if ".experts." in x["name"]:
                e = int(x["name"].split(".")[3])
                self.assertEqual(x["location"], "host" if e >= slots["hot_per_layer"] else "device")
            self.assertEqual(x["bytes"], sum(fees))
            for i, fee in enumerate(fees):
                sizes[x["location"]][i] += fee
        self.assertEqual(digest.hexdigest(), plan["inventory_sha256"])
        self.assertEqual(count, plan["parameters"])
        self.assertEqual(64*len(names), plan["index_bytes"])
        sizes["device"][2] += 64*len(names)
        for location, record in (("device", m), ("host", h)):
            self.assertEqual(sizes[location], [record[k] for k in ("weights", "scales", "metadata")])
        loss = gain = F(0)
        for g in plan["groups"]:
            if g["bits"] == 32:
                continue
            num = g["repeat"] * sum(r*d for _, r, d, _ in g["matrices"])
            z = num * F(g["sensitivity"])
            loss += z / 4**g["bits"]
            if g["location"] == "device":
                gain += z * (F(1, 16) - F(1, 4**g["bits"]))
        self.assertEqual(F(plan["optimization"]["gain_vs_2bit"]), gain)
        self.assertEqual(F(plan["optimization"]["loss"]), loss)

    def test_all_frozen_plans(self):
        seen = set()
        paths = list((ROOT / "results" / "manifests").glob("*.json"))
        self.assertEqual(len(paths), 14)
        for path in paths:
            for n in p.CONTEXTS:
                plan = p.read_plan(path, n)
                self.audit_plan(plan)
                seen.add((plan["model"], plan["target"], n))
        self.assertEqual(seen, set(itertools.product(p.PROFILES, p.LIMITS, p.CONTEXTS)))
        self.assertEqual(len(seen), 42)
        self.assertEqual(p.PROFILES["Glimmer-1.5"].mlp, 14336)
        self.audit_plan(p.fixture_plan())

    def test_residency_frontier(self):
        name = "Qwen4-35B-A3B"
        profile = p.PROFILES[name]
        for n in p.CONTEXTS:
            plan = p.make_plan(name, p.RTX, n)
            hot = plan["placement"]["hot_per_layer"]
            self.assertTrue(0 < hot < profile.experts)
            for count in range(hot, profile.experts + 1):
                groups, *_, fixed = p._resident(profile, count, plan["cache"], n)
                codes = sum(g.sizes(3)[0] for g in groups if g.prior and not g.host)
                self.assertEqual(codes + fixed <= plan["memory"]["budget"], count == hot)

    def test_tamper(self):
        for key in ("total", "budget", "metadata", "scales", "scratch", "kv"):
            plan = p.fixture_plan()
            plan["memory"][key] += 1
            with self.assertRaises(ValueError):
                list(p.tensors(plan))
        for field, replacement in (("bits", 32), ("repeat", True), ("location", "host"),
                                   ("first", -1), ("kappa_prior", "90")):
            plan = p.fixture_plan()
            plan["groups"][0][field] = replacement
            with self.assertRaises(ValueError):
                p.verify(plan)
        with tempfile.TemporaryDirectory(dir=ROOT.parent) as directory:
            file = Path(directory) / "bad.json"
            obj = p.manifest("Glimmer-1.5", p.MAC)
            obj["plans"][-1]["memory"]["free"] = 0
            for corrupt in [json.dumps(obj), '{"model":1,"model":2}', "null", "[]", "{"]:
                file.write_text(corrupt, encoding="utf-8")
                with self.assertRaises(ValueError):
                    p.read_plan(file, p.CONTEXTS[0])


if __name__ == "__main__":
    unittest.main()

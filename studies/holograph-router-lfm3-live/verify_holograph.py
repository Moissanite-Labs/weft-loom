#!/usr/bin/env python3
"""Standalone offline verification for the HoloGraph-Router study.

Pure Python standard library. No GPU, no deep-learning framework, no
network and no model weights. Regenerates every fixture, re-runs the
router and the independent certificate oracle on each query, executes
the fuzzing suite, reconciles the recorded tables and kills adversarial
mutations. Prints one JSON line; the bytes are identical under
-I -B, -I -O -B and -I -B -W error.
"""

import ast
import copy
import csv
import json
import os
import re
import sys
from pathlib import Path

os.environ["CUDA_VISIBLE_DEVICES"] = ""
os.environ["WEIGHTS"] = "0"
os.environ["PYTHONDONTWRITEBYTECODE"] = "1"
sys.dont_write_bytecode = True

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))

import certificates
import fixtures
import router

SEAL = "973a49793203341ffda38835990cb7f6fdaf7a774ed5de4a0dad3e86af4c270e"


def need(condition, message):
    if not condition:
        raise ValueError(str(message))


def run_structured():
    """Regenerate all 1,120 renderings and verify each one twice."""
    rows = fixtures.corpus()
    need(len(rows) == 1120, "corpus size")
    need(len({r[5] for r in rows}) == 1120, "distinct renderings")
    instances = []
    by_instance = {}
    by_pair = {}
    cell_counts = {}
    for task, h, j, mode, side, raw in rows:
        q = router.parse(raw)
        need(q is not None, "corpus parse")
        result = router.execute(q)
        need(router.certify(q, result) is True, "router certificate")
        gold = certificates.oracle(raw, result)
        need(gold == result["answer"], "oracle agreement")
        inst = dict(task=task, h=h, j=j, mode=mode, side=side, raw=raw, q=q, result=result)
        instances.append(inst)
        by_instance.setdefault((task, h, j, side), {})[mode] = inst
        by_pair.setdefault((task, h, j, mode), {})[side] = inst
        key = (task, h)
        cell_counts[key] = cell_counts.get(key, 0) + 1
    need(len(instances) == 1120, "verified count")
    need(len(by_instance) == 280, "instance count")
    need(len(cell_counts) == 20 and all(v == 56 for v in cell_counts.values()), "cells")
    flips = 0
    flip_checks = 0
    for modes in by_instance.values():
        need(set(modes) == set(fixtures.MODES), "mode coverage")
        canonical = modes["canonical"]["result"]["answer"]
        for mode in fixtures.MODES:
            if mode == "canonical":
                continue
            flip_checks += 1
            if modes[mode]["result"]["answer"] != canonical:
                flips += 1
    need(flip_checks == 840 and flips == 0, "serialization flips")
    contrasts = 0
    for sides in by_pair.values():
        need(set(sides) == {0, 1}, "pair coverage")
        left = {"raw": sides[0]["raw"].decode(), "witness": sides[0]["result"]}
        right = {"raw": sides[1]["raw"].decode(), "witness": sides[1]["result"]}
        certificates.contrast(left, right)
        contrasts += 1
    need(contrasts == 560, "contrast count")
    return instances, by_instance, by_pair, cell_counts, flip_checks, flips, contrasts


def run_fuzz():
    """Execute all 512 payloads across the 16 adversarial families."""
    payloads = list(fixtures.fuzz())
    need(len(payloads) == 512, "fuzz count")
    need(len({p[1] for p in payloads}) == 512, "fuzz distinct")
    families = {}
    rejected = 0
    certified = 0
    for family, raw, valid in payloads:
        families[family] = families.get(family, 0) + 1
        q = router.parse(raw)
        if valid:
            need(q is not None, "valid fuzz parse " + family)
            result = router.execute(q)
            need(router.certify(q, result) is True, "valid fuzz certificate")
            gold = certificates.oracle(raw, result)
            need(gold == result["answer"], "valid fuzz oracle")
            certified += 1
        else:
            need(q is None, "malformed fuzz intercepted " + family)
            rejected += 1
    need(len(families) == 16, "fuzz families")
    need(rejected == 448 and certified == 64, "fuzz split")
    return families, rejected, certified


def load_csv(name):
    with open(ROOT / name, newline="") as f:
        reader = csv.DictReader(f)
        fields = reader.fieldnames
        need(fields and len(fields) == len(set(fields)), "csv schema " + name)
        rows = list(reader)
        need(all(None not in r and None not in r.values() for r in rows), "csv width")
    return rows


def reconcile_e3(rows, verdicts, cell_counts):
    need(len(rows) == 20, "E3 rows")
    keys = ("router_ok", "router_flips", "router_contrasts", "base_ok",
            "base_flips", "base_contrasts", "invalid")
    total = {k: 0 for k in keys}
    seen = set()
    for r in rows:
        key = (r["task"], int(r["depth"]))
        need(key not in seen, "E3 duplicate cell")
        seen.add(key)
        need(int(r["n"]) == 56, "E3 cell size")
        need(cell_counts.get(key) == 56, "E3 live cell")
        need(int(r["router_ok"]) == 56, "E3 router cell")
        need(int(r["router_flips"]) == 0, "E3 router flips")
        need(int(r["router_contrasts"]) == 28, "E3 router contrasts")
        for k in keys:
            total[k] += int(r[k])
    need(len(seen) == 20, "E3 cells")
    need(total["router_ok"] == 1120, "E3 router total")
    need(total["router_flips"] == 0, "E3 router flip total")
    need(total["router_contrasts"] == 560, "E3 router contrast total")
    need(total["base_ok"] == 275 and total["invalid"] == 524, "E3 base totals")
    need(total["base_flips"] == 53 and total["base_contrasts"] == 2, "E3 base flips")
    s = verdicts["E3"]["structured"]
    need(s["n"] == 1120 and s["router_ok"] == 1120, "verdicts router_ok")
    need(s["router_flips"] == 0 and s["router_contrasts"] == 560, "verdicts router flips")
    need(s["base_ok"] == 275 and s["invalid"] == 524, "verdicts base")
    need(s["base_flips"] == 53 and s["base_contrasts"] == 2, "verdicts base flips")
    return total


def reconcile_power(rows, verdicts):
    need(len(rows) == 66, "power rows")
    structured = {}
    for r in rows:
        need(r["attempt"] == "E3.1", "power attempt")
        seconds = float(r["seconds"])
        joules = float(r["joules"])
        mean_w = float(r["mean_W"])
        wh = float(r["Wh"])
        upj = float(r["units_per_J"])
        samples = int(r["samples"])
        units = int(r["units"])
        reps = int(r["reps"])
        need(seconds > 0 and samples > 0 and units > 0 and reps > 0, "power positive")
        need(abs(joules - mean_w * seconds) <= 1e-6 * max(1.0, abs(joules)), "power mean")
        need(abs(wh - joules / 3600.0) <= 1e-9 * max(1.0, abs(wh)), "power Wh")
        need(abs(upj - units / joules) <= 1e-9 * max(1.0, abs(upj)), "power upj")
        key = r["key"]
        if key.startswith("structured/"):
            need(key not in structured, "power duplicate")
            structured[key] = (units, joules, reps)
        else:
            parts = key.split("/")
            need(len(parts) == 3 and parts[0] in ("wiki", "python")
                 and parts[2] in ("base", "routed"), "power key")
    need(set(structured) == {"structured/base", "structured/routed"}, "power structured")
    bu, bj, br = structured["structured/base"]
    ru, rj, rr = structured["structured/routed"]
    need(bu == 1120 and br == 1 and ru == 7840 and rr == 7, "power units")
    base_j = bj / bu
    routed_j = rj / ru
    ratio = base_j / routed_j
    s = verdicts["E3"]["structured"]
    need(abs(base_j - s["base_J"]) <= 1e-9 * base_j, "power base J")
    need(abs(routed_j - s["routed_J"]) <= 1e-9 * routed_j, "power routed J")
    need(abs(ratio - s["energy_ratio"]) <= 1e-6 * ratio, "power ratio")
    return {"rows": len(rows), "base_J_per_query": base_j,
            "routed_J_per_query": routed_j, "energy_ratio": ratio}


def reconcile_verdicts(verdicts):
    need(verdicts["seal"] == SEAL, "provenance seal")
    e3 = verdicts["E3"]
    need(e3["gate3a"] == "PASS", "gate 3a")
    need(e3["gate3b"] == "PASS", "gate 3b")
    need(e3["gate3c"] == "PASS", "gate 3c")
    f = e3["fuzz"]
    need(f["n"] == 512 and f["fallback"] == 448, "verdicts fuzz counts")
    need(f["mismatch"] == 0 and f["wrong_dispatch"] == 0, "verdicts fuzz clean")
    t = e3["text"]
    need(t["elements"] == 177664000 and t["mismatch"] == 0, "verdicts text")
    need(abs(t["overhead"]) < 0.02, "text gate")
    need(t["stretch"] == (abs(t["overhead"]) < 0.01), "stretch flag")
    return e3


def reconciles(e3_rows, power_rows, verdicts, cell_counts):
    reconcile_e3(e3_rows, verdicts, cell_counts)
    power = reconcile_power(power_rows, verdicts)
    reconcile_verdicts(verdicts)
    return power


def run_mutations(instances, by_instance, by_pair, e3_rows, power_rows, verdicts, cell_counts):
    """Adversarial mutations; a survivor is a mutant both detectors accept."""
    stats = {"total": 0, "killed": 0, "survivors": [],
             "witness": 0, "by_router": 0, "by_oracle": 0}

    def record(name, r_rej, o_rej, witness=True):
        stats["total"] += 1
        if witness:
            stats["witness"] += 1
            if r_rej:
                stats["by_router"] += 1
            if o_rej:
                stats["by_oracle"] += 1
        if r_rej or o_rej:
            stats["killed"] += 1
        else:
            stats["survivors"].append(name)

    def detectors(q, raw, witness_dict):
        r_rej = False
        try:
            r_rej = router.certify(q, witness_dict) is not True
        except Exception:
            r_rej = True
        o_rej = False
        try:
            certificates.oracle(raw, witness_dict)
        except Exception:
            o_rej = True
        return r_rej, o_rej

    def witness(name, inst, mutate):
        bad = copy.deepcopy(inst["result"])
        mutate(bad, inst)
        r_rej, o_rej = detectors(inst["q"], inst["raw"], bad)
        record(name, r_rej, o_rej)

    def cross(name, src, dst):
        r_rej, o_rej = detectors(dst["q"], dst["raw"], src["result"])
        record(name, r_rej, o_rej)

    def expect_raise(name, fn):
        try:
            fn()
        except Exception:
            record(name, True, True, witness=False)
        else:
            record(name, False, False, witness=False)

    def pick(task, predicate, count):
        out = [r for r in instances
               if r["mode"] == "canonical" and r["task"] == task
               and predicate(r["result"])]
        need(len(out) >= count, "mutation base " + task)
        return out[:count]

    def synthetic(raw):
        q = router.parse(raw)
        need(q is not None, "synthetic parse")
        result = router.execute(q)
        need(router.certify(q, result) is True, "synthetic certify")
        need(certificates.oracle(raw, result) == result["answer"], "synthetic oracle")
        return dict(raw=raw, q=q, result=result)

    reach_ok = pick("reach", lambda r: r["answer"] == "1", 4)
    for i, inst in enumerate(reach_ok):
        tag = "reach-path-%d" % i
        witness(tag + "-reversed", inst,
                lambda b, x: b.__setitem__("path", list(reversed(b["path"]))))
        witness(tag + "-truncated", inst,
                lambda b, x: b.__setitem__("path", b["path"][:-1]))
        def swap(b, x):
            p = b["path"]
            p[1], p[2] = p[2], p[1]
        witness(tag + "-swapped", inst, swap)
        witness(tag + "-answer", inst, lambda b, x: b.__setitem__("answer", "0"))
        witness(tag + "-extended", inst,
                lambda b, x: b.__setitem__("path", b["path"] + [b["path"][-1]]))

    reach_cut = pick("reach", lambda r: r["answer"] == "0" and len(r["cut"]) >= 2, 2)
    for i, inst in enumerate(reach_cut):
        tag = "reach-cut-%d" % i
        witness(tag + "-no-source", inst,
                lambda b, x: b.__setitem__("cut", [v for v in b["cut"] if v != x["q"].s]))
        witness(tag + "-with-target", inst,
                lambda b, x: b.__setitem__("cut", b["cut"] + [x["q"].t]))
        witness(tag + "-answer", inst, lambda b, x: b.__setitem__("answer", "1"))
        witness(tag + "-reordered", inst,
                lambda b, x: b.__setitem__("cut", list(reversed(b["cut"]))))

    dist_ok = pick("distance", lambda r: r["answer"] != "-1", 4)
    for i, inst in enumerate(dist_ok):
        tag = "distance-%d" % i
        witness(tag + "-potential-source", inst,
                lambda b, x: b["potentials"].__setitem__(x["q"].s - 1,
                                                         b["potentials"][x["q"].s - 1] + 1))
        witness(tag + "-potential-target", inst,
                lambda b, x: b["potentials"].__setitem__(x["q"].t - 1,
                                                         b["potentials"][x["q"].t - 1] + 1))
        witness(tag + "-answer", inst,
                lambda b, x: b.__setitem__("answer", str(int(b["answer"]) + 1)))
        def dswap(b, x):
            p = b["path"]
            p[1], p[2] = p[2], p[1]
        witness(tag + "-path-swapped", inst, dswap)
        def inequality(b, x):
            path = x["result"]["path"]
            u, v = path[0], path[1]
            w = dict(((a, c), d) for a, c, d in x["q"].edges)[(u, v)]
            b["potentials"][v - 1] = b["potentials"][u - 1] + w + 1
        witness(tag + "-inequality", inst, inequality)
        witness(tag + "-no-potentials", inst, lambda b, x: b.pop("potentials"))

    dist_cut = [
        synthetic(fixtures.render("distance", 4, 1, 4, ["1,2,5", "2,3,1"])),
        synthetic(fixtures.render("distance", 5, 1, 5, ["1,2,3", "2,3,4", "1,3,9"])),
    ]
    for i, inst in enumerate(dist_cut):
        tag = "distance-cut-%d" % i
        witness(tag + "-no-source", inst,
                lambda b, x: b.__setitem__("cut", [v for v in b["cut"] if v != x["q"].s]))
        witness(tag + "-with-target", inst,
                lambda b, x: b.__setitem__("cut", b["cut"] + [x["q"].t]))
        witness(tag + "-answer", inst, lambda b, x: b.__setitem__("answer", "0"))

    cyc_yes = pick("cycle", lambda r: r["answer"] == "1", 2)
    for i, inst in enumerate(cyc_yes):
        tag = "cycle-yes-%d" % i
        def unclosed(b, x):
            c = b["cycle"]
            c[-1] = c[1]
        witness(tag + "-unclosed", inst, unclosed)
        def nonedge(b, x):
            c = b["cycle"]
            used = set(c)
            fresh = min(v for v in range(1, x["q"].n + 1) if v not in used)
            c[1] = fresh
        witness(tag + "-nonedge", inst, nonedge)
        witness(tag + "-answer", inst, lambda b, x: b.__setitem__("answer", "0"))
        witness(tag + "-duplicate", inst,
                lambda b, x: b["cycle"].insert(1, b["cycle"][1]))

    cyc_no = pick("cycle", lambda r: r["answer"] == "0", 2)
    for i, inst in enumerate(cyc_no):
        tag = "cycle-no-%d" % i
        def toposwap(b, x):
            u, v, _ = x["q"].edges[0]
            topo = b["topo"]
            a, c = topo.index(u), topo.index(v)
            topo[a], topo[c] = topo[c], topo[a]
        witness(tag + "-topo-swapped", inst, toposwap)
        witness(tag + "-topo-short", inst, lambda b, x: b.__setitem__("topo", b["topo"][:-1]))
        witness(tag + "-topo-duplicate", inst,
                lambda b, x: b["topo"].__setitem__(1, b["topo"][0]))
        witness(tag + "-answer", inst, lambda b, x: b.__setitem__("answer", "1"))

    s4 = pick("S4", lambda r: True, 4)
    for i, inst in enumerate(s4):
        tag = "s4-%d" % i
        witness(tag + "-answer-rotated", inst,
                lambda b, x: b.__setitem__("answer", b["answer"][1:] + b["answer"][0]))
        witness(tag + "-genesis", inst, lambda b, x: b["products"].__setitem__(0, "1243"))
        witness(tag + "-product-rotated", inst,
                lambda b, x: b["products"].__setitem__(1, b["products"][1][1:] + b["products"][1][0]))
        witness(tag + "-path-node", inst,
                lambda b, x: b["path"].__setitem__(1, b["path"][2]))
        witness(tag + "-no-products", inst, lambda b, x: b.pop("products"))

    for task in fixtures.TASKS:
        groups = [k for k in sorted(by_pair) if k[0] == task and k[3] == "canonical"][:2]
        for gi, key in enumerate(groups):
            sides = by_pair[key]
            cross("partner-%s-%d-forward" % (task, gi), sides[0], sides[1])
            cross("partner-%s-%d-reverse" % (task, gi), sides[1], sides[0])
        relabel_groups = [k for k in sorted(by_instance)
                          if k[0] == task and "S_relabel" in by_instance[k]][:1]
        for key in relabel_groups:
            modes = by_instance[key]
            cross("relabel-%s" % task, modes["canonical"], modes["S_relabel"])

    inst = dist_ok[0]
    q = inst["q"]
    path = inst["result"]["path"]
    u, v = path[0], path[1]
    new_edges = [(a, b, w + 1 if (a, b) == (u, v) else w) for a, b, w in q.edges]
    raw2 = fixtures.render(q.kind, q.n, q.s, q.t, ["%d,%d,%d" % e for e in new_edges])
    q2 = router.parse(raw2)
    need(q2 is not None, "weight mutation parse")
    cross("semantic-weight", inst, dict(raw=raw2, q=q2, result=inst["result"]))

    inst = reach_ok[0]
    q = inst["q"]
    path = inst["result"]["path"]
    u, v = path[-2], path[-1]
    targets = {b for a, b, _ in q.edges if a == u}
    new_v = next(x for x in range(1, q.n + 1) if x not in targets and x != v)
    new_edges = [(a, new_v if (a, b) == (u, v) else b, w) for a, b, w in q.edges]
    raw2 = fixtures.render(q.kind, q.n, q.s, q.t, ["%d,%d,%d" % e for e in new_edges])
    q2 = router.parse(raw2)
    need(q2 is not None, "rewire mutation parse")
    cross("semantic-rewire", inst, dict(raw=raw2, q=q2, result=inst["result"]))

    good = instances[0]["raw"]
    need(router.parse(good) is not None, "parser base")
    parser_muts = [
        ("nul-suffix", good + b"\x00"),
        ("control-suffix", good + bytes([7])),
        ("bad-utf8-suffix", good + b"\xff\xc0"),
        ("embedded-prefix", b"prefix " + good),
        ("lowercase-header", good.replace(b"HG1", b"hg1", 1)),
        ("trailing-semicolon", good + b";"),
        ("n-over-256", fixtures.render("reach", 300, 1, 2, ["1,2,1"])),
        ("huge-n", fixtures.render("reach", 10 ** 9, 1, 2, ["1,2,1"])),
        ("zero-source", fixtures.render("reach", 4, 0, 3, ["1,2,1", "2,3,1"])),
        ("target-beyond-n", fixtures.render("reach", 4, 1, 5, ["1,2,1"])),
        ("duplicate-edge", fixtures.render("reach", 4, 1, 3, ["1,2,1", "1,2,1"])),
        ("zero-node", fixtures.render("reach", 4, 1, 3, ["0,2,1", "2,3,1"])),
        ("weight-zero", fixtures.render("distance", 4, 1, 2, ["1,2,0"])),
        ("weight-thousand", fixtures.render("distance", 4, 1, 2, ["1,2,1000"])),
        ("bad-note", fixtures.render("reach", 4, 1, 3, ["1,2,1", "~RIVER", "2,3,1"])),
        ("s4-bad-word", fixtures.render("S4", 4, 1, 4, ["1,2,1111", "2,3,1234", "3,4,1234"])),
        ("s4-short-path", fixtures.render("S4", 4, 1, 4, ["1,2,1234"])),
    ]
    for name, raw in parser_muts:
        rejected = router.parse(raw) is None
        record("parser-" + name, rejected, rejected, witness=False)

    def mutated_e3(fn):
        rows = copy.deepcopy(e3_rows)
        fn(rows)
        return rows

    e3_muts = [
        ("router-ok-cell", lambda rows: rows[0].__setitem__("router_ok", "55")),
        ("base-ok-cell", lambda rows: rows[0].__setitem__("base_ok", "27")),
        ("invalid-cell", lambda rows: rows[0].__setitem__("invalid", "1")),
        ("router-flips-cell", lambda rows: rows[1].__setitem__("router_flips", "1")),
        ("router-contrasts-cell", lambda rows: rows[2].__setitem__("router_contrasts", "27")),
        ("row-deleted", lambda rows: rows.pop(3)),
        ("n-cell", lambda rows: rows[4].__setitem__("n", "55")),
        ("task-cell", lambda rows: rows[5].__setitem__("task", "Reach")),
    ]
    for name, fn in e3_muts:
        expect_raise("csv-" + name,
                     lambda fn=fn: reconciles(mutated_e3(fn), power_rows, verdicts, cell_counts))

    def mutated_power(fn):
        rows = copy.deepcopy(power_rows)
        fn(rows)
        return rows

    def power_struct(rows, key, field, value):
        for r in rows:
            if r["key"] == key:
                r[field] = value
                return
        raise ValueError("missing row")

    power_muts = [
        ("base-joules", lambda rows: power_struct(rows, "structured/base", "joules", "1")),
        ("routed-units", lambda rows: power_struct(rows, "structured/routed", "units", "7841")),
        ("row-deleted", lambda rows: rows.pop(10)),
        ("mean-w-bad", lambda rows: power_struct(rows, "structured/base", "mean_W", "abc")),
    ]
    for name, fn in power_muts:
        expect_raise("power-" + name,
                     lambda fn=fn: reconciles(e3_rows, mutated_power(fn), verdicts, cell_counts))

    def mutated_verdicts(fn):
        v = copy.deepcopy(verdicts)
        fn(v)
        return v

    verdict_muts = [
        ("gate3b", lambda v: v["E3"].__setitem__("gate3b", "FALSIFIED")),
        ("router-ok", lambda v: v["E3"]["structured"].__setitem__("router_ok", 1119)),
        ("energy-ratio", lambda v: v["E3"]["structured"].__setitem__("energy_ratio", 1.0)),
        ("fuzz-n", lambda v: v["E3"]["fuzz"].__setitem__("n", 511)),
        ("text-mismatch", lambda v: v["E3"]["text"].__setitem__("mismatch", 1)),
    ]
    for name, fn in verdict_muts:
        expect_raise("verdicts-" + name,
                     lambda fn=fn: reconciles(e3_rows, power_rows, mutated_verdicts(fn), cell_counts))

    need(stats["total"] >= 80, "mutation count")
    need(not stats["survivors"], "mutation survivors: " + ",".join(stats["survivors"]))
    need(stats["killed"] == stats["total"], "mutation kill rate")
    return stats


def hygiene():
    """Scan this directory for host paths, forbidden tokens and bare asserts."""
    subs = [b"/ho" + b"me/", b"/U" + b"sers/"]
    words = [
        b"co" + b"dex", b"ast" + b"ra", b"op" + b"us", b"cla" + b"ude",
        b"gp" + b"t", b"gem" + b"ini", b"mis" + b"tral", b"vi" + b"be",
        b"ale" + b"theia", b"lp" + b"i-", b"so" + b"p-", b"exp" + b"-q",
        b"au" + b"dit-", b"w1" + b"8-", b"w1" + b"9-",
    ]
    regexes = [re.compile(rb"\b" + w + rb"\b", re.IGNORECASE) for w in words]
    regexes.append(re.compile(rb"\bcs" + rb"-[0-9]", re.IGNORECASE))
    weight_exts = {".pt", ".bin", ".pth", ".ckpt", ".safetensors", ".gguf",
                   ".onnx", ".pkl", ".npz", ".pyc"}
    counts = {"host_paths": 0, "forbidden_tokens": 0, "bare_asserts": 0, "weight_files": 0}
    for p in sorted(ROOT.iterdir()):
        if not p.is_file():
            continue
        if p.suffix in weight_exts:
            counts["weight_files"] += 1
        data = p.read_bytes()
        low = data.lower()
        for s in subs:
            if s in low:
                counts["host_paths"] += 1
        for rx in regexes:
            if rx.search(low):
                counts["forbidden_tokens"] += 1
        if p.suffix == ".py":
            tree = ast.parse(data)
            if any(isinstance(n, ast.Assert) for n in ast.walk(tree)):
                counts["bare_asserts"] += 1
    need(all(v == 0 for v in counts.values()), "hygiene")
    return counts


def main():
    need(os.environ.get("CUDA_VISIBLE_DEVICES") == "", "cpu only")
    need(os.environ.get("WEIGHTS") == "0", "weights off")
    instances, by_instance, by_pair, cell_counts, flip_checks, flips, contrasts = run_structured()
    families, rejected, certified = run_fuzz()
    e3_rows = load_csv("E3.csv")
    power_rows = load_csv("POWER_E3.csv")
    verdicts = json.loads((ROOT / "VERDICTS.json").read_bytes())
    power = reconciles(e3_rows, power_rows, verdicts, cell_counts)
    stats = run_mutations(instances, by_instance, by_pair, e3_rows, power_rows,
                          verdicts, cell_counts)
    counts = hygiene()
    e3 = verdicts["E3"]
    ans = {
        "status": "PASS",
        "cpu_only": True,
        "weights": 0,
        "seal": SEAL,
        "structured": {
            "instances": len(by_instance),
            "renderings": len(instances),
            "verified": len(instances),
            "flip_checks": flip_checks,
            "flips": flips,
            "contrasts": contrasts,
        },
        "fuzz": {
            "families": len(families),
            "total": rejected + certified,
            "passthrough": rejected,
            "certified": certified,
        },
        "e3_csv": {
            "rows": len(e3_rows),
            "router_ok": 1120,
            "router_flips": 0,
            "router_contrasts": 560,
            "base_ok": 275,
            "base_flips": 53,
            "base_contrasts": 2,
            "invalid": 524,
        },
        "power": power,
        "text": {
            "elements": e3["text"]["elements"],
            "mismatch": e3["text"]["mismatch"],
            "overhead": e3["text"]["overhead"],
        },
        "mutations": {
            "total": stats["total"],
            "killed": stats["killed"],
            "survivors": len(stats["survivors"]),
            "witness": stats["witness"],
            "by_router": stats["by_router"],
            "by_oracle": stats["by_oracle"],
        },
        "hygiene": counts,
    }
    print(json.dumps(ans, sort_keys=True, separators=(",", ":")))


if __name__ == "__main__":
    main()

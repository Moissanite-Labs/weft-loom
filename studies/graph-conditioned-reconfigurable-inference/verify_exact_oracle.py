"""Re-execute every trace and independently recover the endpoints and statistics."""
import ast
import json
import re
import sys
from collections import Counter
from fractions import Fraction as F
from hashlib import sha256
from itertools import combinations, permutations, product
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
import graph_interpreter as g
from graph_interpreter import require
from exact_checker import certify, accepts, check_template
from controllers import BASE
from run_pilot import experiment, result_bytes, protocol, cpu
from tables import tables, frontier
from sensitivity import supplement
from witnesses import rank, adversary

AXES = ("accuracy", "certified", "calls", "flops", "proposals", "checks")


def file_checks():
    for p in sorted(ROOT.rglob("*.py")):
        tree = ast.parse(p.read_bytes())
        require(not any(isinstance(n, ast.Assert) for n in ast.walk(tree)), p.name)
    for path in ("pilot_start.txt", "measurement.sha256"):
        lines = (ROOT/path).read_text().splitlines()
        if path.endswith("txt"):
            require((ROOT/"freeze.time").read_text().strip() < lines.pop(0), "freeze order")
        for line in lines:
            h, name = line.split("  ")
            require(sha256((ROOT/name).read_bytes()).hexdigest() == h, name)
    src = (ROOT/"lean"/"GraphCapacityObstructions.lean").read_text()
    require(re.findall(r"^import (.+)$", src, re.M) == ["Init"], "import boundary")
    require(not re.search(r"\b(sorry|admit|axiom|unsafe|implemented_by|native_decide|Float)\b",
                          src), "excluded declaration")
    names = []
    ns = ""
    for line in src.splitlines():
        if line.startswith("namespace "):
            ns = line.split()[1]
        if line.startswith("theorem "):
            names.append(ns+"."+line.split()[1])
    require(len(names) == 38 and names == re.findall(r"^#print axioms (.+)$", src, re.M),
            "missing dependency query")
    replay = (ROOT/"lean_replay.txt").read_text()
    require("4.37.1" in replay and "Build completed successfully" in replay and
            "leanchecker --fresh GraphCapacityObstructions" in replay and
            replay.endswith("exit 0\n"), "missing kernel replay")
    require(re.findall("'([^']+)' does not depend on any axioms", replay) == names,
            "theorem dependency")


def fixtures():
    rejected = []
    def reject(name, f):
        try:
            f()
        except ValueError:
            rejected.append(name)
        else:
            raise ValueError("accepted "+name)
    inputs = {"x": ("Z", 5), "y": ("Z", 2), "k": ("Class", 1)}
    edge = g.Edge("z", "unit", ("x", "y", "k"))
    fan = [edge, g.Edge("w", "unit", ("z", "x", "k"))]
    require(g.execute(inputs, fan, "w")["output"] == -2, "typed fork")
    require(g.term((5, 2), [(0, 1)], True)["answer"] == 3, "tape")
    require(g.guarded(3, int, lambda i: i-1, 3) == (0, [3, 2, 1, 0]), "guard")
    reject("type", lambda: g.execute(dict(inputs, k=("Z", 1)), fan, "w"))
    reject("shape", lambda: g.blocks((1, 2, 3), [0]))
    reject("boolean", lambda: g.check_port("Z", True))
    reject("lane", lambda: g.check_port("Lane", -1))
    reject("cycle", lambda: g.execute(inputs, [g.Edge("z", "unit", ("z", "x", "k"))], "z"))
    reject("duplicate", lambda: g.execute(inputs, [edge, edge], "z"))
    reject("arity", lambda: g.execute(inputs, [g.Edge("z", "unit", ("x",))], "z"))
    reject("inactive", lambda: g.term((1, 2), [(1, 0)]))
    reject("stall", lambda: g.guarded(2, int, lambda n: n, 2))
    reject("growth", lambda: g.guarded(2, int, lambda n: n+1, 2))
    reject("fuel", lambda: g.guarded(3, int, lambda n: n-1, 2))
    corrupt = (((2, 1, 1, 1),)+g.BANK[0][1:], g.BANK[1])
    reject("bank", lambda: g.verify_bank(corrupt, BASE))
    rules = [(("a", "b"), "ab"), (("ab", "c"), "abc")]
    c = g.closure(["a", "b"], rules)
    g.check_closure(["a", "b"], rules, "abc", c, False)
    g.check_closure(["a", "b", "c"], rules, "abc", g.closure(["a", "b", "c"], rules), True)
    reject("invalid deduction", lambda: g.check_closure(["a"], rules, "ab",
                                                         (["a", "ab"], [0]), True))
    reject("false closure", lambda: g.check_closure(["a", "b"], rules, "ab",
                                                      (["a", "b"], []), False))
    require(not accepts({0: 1}, 0, 2) and not check_template((0, 2), [(0, 0), (0, 2)]),
            "unguarded rule")
    task = dict(group="mixed", x=(3, 0, 0))
    require(certify(task, (0, 1), g.term(task["x"], [(1, 1), (0, 0)]))[:2] == (True, True),
            "valid certificate")
    require(certify(task, (0, 1), g.term(task["x"], [(0, 0), (0, 1)]))[:2] == (True, False),
            "lucky number")
    altered = g.term(task["x"], [(1, 1), (0, 0)])
    altered["calls"][0] = ((0, 0, 1), 9, 6, 1)
    require(not certify(task, (0, 1), altered)[1], "fabricated intermediate")
    require(adversary()["destructive_hits"] == 0, "adaptive erasure")
    return len(rejected)


def gold(t, dictionary, demos):
    """A stack evaluator, independent of both recursive parse and live-gap planner."""
    def op(k, a, b):
        return (a+b, a-b, 2*a+b, max(0, b-a))[k]
    def infix(vals, ks):
        values, ops = [vals[0]], []
        def pop():
            b, a = values.pop(), values.pop()
            values.append(op(ops.pop(), a, b))
        for k, y in zip(ks, vals[1:], strict=True):
            while ops and ops[-1] >= k:
                pop()
            ops.append(k)
            values.append(y)
        while ops:
            pop()
        return values[0]
    keys = [dictionary[str(a[0])] for a in t["tokens"]]
    if t["group"] == "cut":
        return sum(t["sensors"])//7
    x = t["x"]
    if t["group"] == "joint":
        return [1, int(0 in keys), int({0, 1} <= set(keys)), int({0, 1, 2} <= set(keys))]
    if t["group"] == "stream":
        return op(keys[0], infix(x[:3], demos[t["key"]]), x[3])
    return infix(x, keys)


def independent_proof(t, log, header):
    """Reconstruct symbolic dependencies from the port names alone."""
    if t["group"] == "cut":
        return log["phases"][1]["inputs"]["i"][1] != (t["a"]+t["b"]) % 8
    labels = [header["facts"][str(s)] for s, _, _ in t["tokens"]]
    if t["group"] == "joint":
        return [args[1] for args, _, _, _ in log["calls"]] == sorted(labels)
    stream = t["group"] == "stream"
    if stream:
        labels = header["demonstrations"][t["key"]]+labels
    def wanted(i, j):
        if i == j:
            return i
        p = j-1 if stream and j == 3 else min(range(i, j), key=lambda h:(labels[h], -h))
        return labels[p], wanted(i, p), wanted(p+1, j)
    tape = list(range(len(labels)+1))
    wires = {"x"+str(i): i for i in tape}
    for e in log["graph"]:
        left, right, unit = e["src"]
        k = log["inputs"][unit][1]
        if e["name"] == "reduce":
            i = log["inputs"][right][1]
            tape[i:i+2] = [(k, tape[i], tape[i+1])]
            wires[e["dst"]] = tape[0]
        else:
            wires[e["dst"]] = k, wires[left], wires[right]
    return wires[log["goal"]] == wanted(0, len(labels))


def audit_raw(cfg, result):
    indexed, count = [], 0
    for seed, run in zip(cfg["seeds"], result["by_seed"], strict=True):
        with (ROOT/"experiments"/f"seed_{seed}.jsonl").open() as f:
            h = json.loads(next(f))
            tasks = h["cases"]
            require(len(tasks) == 232 and len(h["examples"]) == 24 and
                    all(len(set(ys)) == 1 and len(xs) <= 2 for xs, ys in h["examples"]),
                    "training split")
            require(all(len({x[0] for x in t["tokens"]}) > 1 for t in tasks[:64]),
                    "overlap with homogeneous training")
            require(Counter(t["group"] for t in tasks) ==
                    dict(mixed=16, chain=16, branch=16, decoy=16, joint=96, cut=32, stream=40),
                    "suite sizes")
            require(len({tuple(t["x"]) for t in tasks[:64]}) == 64, "duplicate operands")
            expected = [gold(t, h["facts"], h["demonstrations"]) for t in tasks]
            totals = {}
            for arm, r in run.items():
                require(r["bank_before"] == r["bank_after"] == BASE and
                        r["policy_before"] == r["policy_after"], "weight drift")
                if arm in ("neural_policy_checker", "graph_only_exact"):
                    no = r["fit"]["unreachable"]
                    g.check_closure(no["facts"], no["rules"], "goal", no["certificate"], False)
                    require(sum(c["cost"]["acquired"] for c in r["lessons"]) == 4, "rule acquisition")
                if arm in ("fixed_adapt", "topology_plus_adapt"):
                    require(len({c["adapter"] for c in r["lessons"]}) == 4, "no updates")
                else:
                    require(not any(map(any, r["final_adapter"])), "unexpected updates")
            for line in f:
                arm, size, idx, log, cost, row, partial = json.loads(line)
                count += 1
                t = tasks[idx]
                hit = log["answer"] == expected[idx]
                valid = independent_proof(t, log, h)
                require(row["accuracy"] == hit and row["certified"] == (hit and valid),
                        "independent judgement")
                require(len(log["calls"]) == row["calls"] <= 6 and
                        all(p["calls"] == int(k) and not p["accuracy"] and not p["certified"]
                            for k, p in partial.items()), "prefix cost")
                if size != 24:
                    continue
                suite = ("ood" if idx < 64 else "retention" if idx >= 192 else t["group"])
                if suite == "retention" and not (t["stage"] == 3 and t["key"] < 3):
                    continue
                target = totals.setdefault((suite, arm), Counter())
                target.update({k: row[k] for k in AXES})
                target["n"] += 1
            for (suite, arm), cell in totals.items():
                require(all(run[arm]["caps"]["6"][suite][k] == v for k, v in cell.items()),
                        "independent endpoint")
            require(len(totals) == 52, "missing comparison cells")
            indexed.append(totals)
    require(count == 33344, "trace count")
    return indexed


def check_tests(cfg, results, rows):
    names = set()
    for a, b in combinations(cfg["arms"], 2):
        for suite in ("ood", "cut", "joint", "retention"):
            for k in AXES:
                names.add("/".join((suite, k, a, b)))
    names.update(("retention/accuracy/persisted/transient",
                  "ood/certified/policy_only/neural_policy_checker",
                  "retention/accuracy/fixed_adapt/fixed_frozen",
                  "retention/accuracy/topology_plus_adapt/learned_rewire_frozen",
                  "retention/accuracy/fixed_adapt/topology_plus_adapt",
                  "retention/accuracy/topology_plus_adapt/learned_rewire_frozen/minus/fixed_adapt/fixed_frozen"))
    tests = results["tests"]
    require(len(names) == 870 and tests.keys() == names, "incomplete family")
    ps = []
    for name in names:
        s, k, a, b, *rest = name.split("/")
        diffs = []
        for r in rows:
            def val(arm):
                return F(r[s, arm][k], r[s, arm]["n"])
            diffs.append(val(a)-val(b)-(val(rest[1])-val(rest[2]) if rest else 0))
        diffs_sorted = sorted(diffs)
        pos, neg = sum(d > 0 for d in diffs), sum(d < 0 for d in diffs)
        # Enumerate all possible sign assignments including the empty assignment.
        tails = sum(abs(sum(signs)) >= abs(pos-neg)
                    for signs in product((-1, 1), repeat=pos+neg))
        p = F(tails, 1 << (pos+neg))
        rec = tests[name]
        require(rec["differences"] == list(map(str, diffs)) and
                rec["median_interval"] == [str(min(diffs)), str(max(diffs))] and
                F(rec["median"]) == sum(diffs_sorted[3:5])/2 and
                F(rec["mean"]) == sum(diffs)/8 and F(rec["raw"]) == p and
                (rec["positive"], rec["negative"], rec["ties"]) == (pos, neg, 8-pos-neg),
                "sign test")
        ps.append((p, name))
    # Equivalent definition of the adjusted value over distinct probability levels.
    levels = {u for u, _ in ps}
    adjusted = {p: min(F(1), max(u*sum(q >= u for q, _ in ps) for u in levels if u <= p))
                for p in levels}
    for p, name in ps:
        require(F(tests[name]["holm"]) == adjusted[p] and
                tests[name]["reject"] == (adjusted[p] <= F(1, 20)), "Holm")
    require(set(adjusted.values()) == {1}, "unexpected rejection")


def check_witnesses(w):
    # Cross-check by column minors, exact diagonal energies and integer products.
    rows = w["rank"]["rows"]
    def det(a, b, c):
        return sum(a[i]*(b[(i+1)%3]*c[(i+2)%3]-b[(i+2)%3]*c[(i+1)%3]) for i in range(3))
    require(max(int(bool(det(*block))) for block in combinations(rows, 3)) == 1 and
            abs(det(*(rows[i] for i in w["rank"]["greedy"]))) == 1, "attainment")
    post = list(map(F, w["gain"]["post"]))
    require(sum(post) == F(9, 2) and len(post) == sum(y > 0 for y in post) == 8 and
            sum(y*y >= 1 for y in post) == 4, "gain threshold")
    for width, d in ((8, 5), (16, 10)):
        require((width-1)*5 < 8*d == width*5, "strict necessary width")
        for j, k in product(range(d), repeat=2):
            require(sum(1 if ((j ^ k) & i).bit_count() % 2 == 0 else -1 for i in range(width))
                    == width*int(j == k), "orthogonal frame")
    require(w["switch"]["static"] == 10 and w["switch"]["switched"] == 5, "switch")
    diff = []
    for c in (2, 3):
        ids = (0, 1, c)
        perms = []
        for order in permutations(ids):
            x = [1, 0, 0, 0]
            for k in order:
                i = min(k, 2)
                x[i+1] = max(0, x[i+1]+(-1 if k == 3 else 1)*x[i])
            perms.append(x[3])
        require(perms == w["joint"]["order_final"][c-2], "order")
        responses = w["joint"]["outputs"][c-2]
        diff.append(sum(v[3]*(1 if i in (1, 2, 4, 7) else -1) for i, v in enumerate(responses)))
    require(diff == [1, 0] and w["joint"]["energies"] == [[5,5,5,7,6,6,7,6,6]]*2,
            "three-way contrast")
    require(rank([[1, 0], [2, 0]]) == 1, "rank degeneracy")


def main():
    cpu()
    cfg = protocol()
    file_checks()
    print("PASS registration, measurement hashes, Python syntax, 38 Lean dependency records")
    n = fixtures()
    print("PASS interpreter, closure, independent proof rejection and cut fixtures,", n,
          "expected exceptions")
    raw = (ROOT/"results.json").read_bytes()
    data = json.loads(raw)
    require(raw == result_bytes(experiment(ROOT, replay=True)), "results replay mismatch")
    print("PASS results and all execution bytes", sha256(raw).hexdigest())
    rows = audit_raw(cfg, data)
    print("PASS independent scoring of 33344 traces and 104 bank checks before and after")
    check_tests(cfg, data, rows)
    print("PASS 870 paired tests, exact sign enumeration, intervals and Holm correction")
    check_witnesses(data["witnesses"])
    require(supplement(data) == (ROOT/"sensitivity.json").read_text(), "sensitivity checks")
    print("PASS rank, weighted cut, switching, joint ablations, order and supplementary checks")
    timing = json.loads((ROOT/"experiments"/"latency.json").read_bytes())
    for path, s in tables(data, timing).items():
        require((ROOT/path).read_text() == s, "derived table mismatch")
    for points in data["pareto"].values():
        require(all(frontier(points, p) == p["frontier"] for p in points), "frontier")
    require([data["gates"]["H"+str(i)] for i in range(1, 8)] ==
            ["FAILED", "FAILED", "FEASIBILITY-ONLY", "PASSED", "FAILED", "PASSED", "FAILED"]
            and data["gates"]["H5_conditional"] == "PASSED", "kill gates")
    print("PASS 108 Pareto points, timing records and all seven decisions")


if __name__ == "__main__":
    main()

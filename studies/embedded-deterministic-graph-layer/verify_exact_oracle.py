"""Rebuild the experiment, independent checks, exact tests and cost frontiers."""
import ast
import csv
from concurrent.futures import ThreadPoolExecutor
from fractions import Fraction
from hashlib import sha256
import io
from itertools import combinations, product
import json
from math import comb, isfinite
from pathlib import Path
from struct import pack
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
from data import (SEEDS, SUITES, Packet, generate, sign, ASK, ADD, LOOP, BIND,
                  LINK, ONE, ZERO, NEG, POS, PLUS, EMPTY)
from graph import solve, shortest, consistent
from arms import (ARMS, PARAMS, PANELS, fit_heads, centroids, evaluate, require)
from sequence import train, digest, zeros, initial, example, TEMP

COMMIT = "5a77bc169da463746a75bd127ec4cf7851076e5af17696956f18f98886b96e7c"
REG = json.loads((ROOT/"PREREGISTRATION.json").read_bytes())
PRIMARY = REG["primary"]["contrasts"]


def check_lock():
    for file, digest_text in (REG["implementation_sha256"] |
                              {"PREREGISTRATION.json": COMMIT}).items():
        require(sha256((ROOT/file).read_bytes()).hexdigest() == digest_text, file)
    require((ROOT/"PREREGISTRATION.sha256").read_text() ==
            COMMIT+"  PREREGISTRATION.json\n", "lock")
    require(list(SEEDS) == REG["seed_ids"] and list(ARMS) == list(REG["arms"]), "roster")
    require(PARAMS == REG["parameters"]["count"], "parameters")
    for file in ROOT.rglob("*.py"):
        require(not any(isinstance(x, ast.Assert) for x in ast.walk(ast.parse(file.read_bytes()))),
                "unconditional checks required")


def tail(w, l):
    n = w+l
    return min(Fraction(1), Fraction(2*sum(comb(n, j) for j in range(min(w, l)+1)), 2**n))


def holm(raw):
    adjusted, prev = {}, Fraction(0)
    for i, key in enumerate(sorted(raw, key=raw.get)):
        prev = min(Fraction(1), max(prev, (len(raw)-i)*raw[key]))
        adjusted[key] = prev
    return adjusted


def stats(runs, primary):
    pairs = [("flops", s, "split", a) for s, a in PRIMARY]
    if not primary:
        omit = {(p, s, frozenset([x, y])) for p, s, x, y in pairs}
        pairs = [(p, s, x, y) for p in PANELS for s in SUITES
                 for x, y in combinations(ARMS, 2) if (p, s, frozenset([x, y])) not in omit]
    require(len(pairs) == (8 if primary else 216), "family size")
    raw, tests = {}, {}
    for p, s, a, b in pairs:
        key = "/".join((p, s, a, b))
        diff = [r["suites"][s][p][a]["hits"] - r["suites"][s][p][b]["hits"] for r in runs]
        w, l = sum(v > 0 for v in diff), sum(v < 0 for v in diff)
        raw[key] = tail(w, l)
        tests[key] = dict(delta=sum(diff), wins=w, losses=l, ties=16-w-l, raw=str(raw[key]),
                          differences=diff)
    for key, p in holm(raw).items():
        test = tests[key]
        test["holm"] = str(p)
        test["win"] = p <= Fraction(1, 20) and test["delta"] > 0 and test["wins"] > test["losses"]
    return tests


def audit():
    require(tail(16, 0) == Fraction(1, 32768) and tail(0, 0) == 1 and
            tail(1, 15) == Fraction(17, 32768), "tails")
    require(holm({0: Fraction(1, 8), 1: Fraction(1, 7), 2: Fraction(1)}) ==
            {0: Fraction(3, 8), 1: Fraction(3, 8), 2: 1}, "Holm")
    w, item = initial(77), generate(77, 0)["C"][3]
    g = zeros(w)
    example(w, item, g)
    count = 0
    for i, row in enumerate(g[:-1]):
        j = max(range(len(row)), key=lambda j: abs(row[j]))
        if not row[j]:
            continue
        orig = w[i][j]
        w[i][j] = orig+1e-5
        a = example(w, item, zeros(w))
        w[i][j] = orig-1e-5
        b = example(w, item, zeros(w))
        w[i][j] = orig
        require(abs((a-b)/2e-5-row[j]) < 1e-7, "gradient")
        count += 1
    require(count >= 60, "gradient coverage")

    def packet(header, rows):
        return Packet(bytes(header)+b"".join(map(bytes, rows)), (EMPTY,)*(len(rows)+1))

    bad = [Packet(b"", ()), Packet(b"xxx?", (EMPTY,)),
           packet((0, 0, BIND), [(0, 1, LINK), (0, 0, ONE), (1, 1, ZERO)]),
           packet((0, 1, ADD), [(0, 1, PLUS), (0, 1, PLUS+1)]),
           packet((0, 0, LOOP), [(0, 1, NEG)]),
           packet((0, 1, ASK), [(0, 2, POS), (2, 3, POS)]),
           packet((0, 1, ASK), [(0, 1, NEG), (2, 2, NEG)])]
    for z in bad:
        require(not solve(z).ok, "bad witness")
    totals = {"gradients": count, "negative_fixtures": len(bad), "signed_graphs": 0,
              "loops": 0, "modular_paths": 0}
    for size in range(2, 6):
        pairs = list(combinations(range(size), 2))
        for vals in product((0, 1, 2) if size < 5 else (1, 2), repeat=len(pairs)):
            edges = [(i, j, v-1) for (i, j), v in zip(pairs, vals) if v]
            adj = {v: [] for v in range(size)}
            mat = [[0 if i == j else 99 for j in range(size)] for i in range(size)]
            for i, j, e in edges:
                adj[i].append((j, e))
                adj[j].append((i, e))
                mat[i][j] = mat[j][i] = 1
            for k, i, j in product(range(size), repeat=3):
                mat[i][j] = min(mat[i][j], mat[i][k]+mat[k][j])
            solutions = [x for x in product(range(2), repeat=size)
                         if all(x[i]^x[j] == e for i, j, e in edges)]
            require(consistent(adj, 2)[0] == bool(solutions), "consistent")
            for t in range(1, size):
                dist, p, _ = shortest(adj, 0, t, 2)
                require(dist == (-1 if mat[0][t] == 99 else mat[0][t]), "BFS")
                if dist >= 0:
                    require(all(x[0]^x[t] == p for x in solutions), "path relation")
            totals["signed_graphs"] += 1
    for n in range(2, 11):
        for vals in product((NEG, POS), repeat=n):
            rows = [(i, (i+1) % n, v) for i, v in enumerate(vals)]
            ans = solve(packet((0, 0, LOOP), rows[::-1]))
            require(ans.ok and ans.value == (-1)**vals.count(NEG), "loop parity")
            totals["loops"] += 1
    for vals in product(range(5), repeat=5):
        rows = [(i, i+1, PLUS+v) for i, v in enumerate(vals)]
        ans = solve(packet((0, 5, ADD), rows[::-1]))
        require(ans.ok and (ans.value > 0) == (sum(vals) % 5 in (1, 4)), "modulus")
        totals["modular_paths"] += 1
    return totals


def fingerprint(packets):
    h = sha256()
    for p in packets:
        h.update(bytes([len(p.raw)])+p.raw)
        for vec in p.cues:
            h.update(pack("<4d", *vec))
    return h.hexdigest()


def equivalent(item):
    pkt = item.packet
    raw = pkt.raw
    def rename(row):
        return bytes((25-row[0], 25-row[1], row[2]))
    alt = rename(raw[:3]) + b"".join(rename(raw[i:i+3]) for i in range(len(raw)-3, 0, -3))
    answer = solve(Packet(alt, pkt.cues[:1]+pkt.cues[:0:-1]), item.edges[::-1])
    expected = item.y if item.kind != "C" else item.route
    require(answer.ok and answer.value == expected, "equivariance")


def suite(items, w, early, heads, centers, s):
    info = dict(n=len(items), truth="", fires=0, frozen_fires=0, blind_fires=0,
                reasons={}, exact_fallback=0, work_equal=0,
                groups={}, packet_sha256=fingerprint(z.packet for z in items))
    for p in PANELS:
        info[p] = {a: dict(hits=0, predictions="", arithmetic=0, logical=0) for a in ARMS}
    cuts, hist = {}, [[0, 0, 0.] for _ in range(10)]
    path_hits = edge_hits = edge_n = 0
    brier = 0.
    for item in items:
        scores, fees, cert, inputs, controls, raw, frozen = evaluate(item.packet, w, early, heads, centers)
        info["truth"] += str(int(item.y > 0))
        info["fires"] += int(cert.ok)
        info["blind_fires"] += 1
        info["frozen_fires"] += int(frozen.ok)
        info["reasons"][cert.reason] = 1 + info["reasons"].get(cert.reason, 0)
        group = str(item.depth) if s == "C" else item.kind
        subtotal = info["groups"].setdefault(group, {a: 0 for a in (*ARMS, "n", "fires")})
        subtotal["n"] += 1
        subtotal["fires"] += int(cert.ok)
        for name, ans in controls.items():
            cuts[name] = cuts.get(name, 0) + int(ans == item.y)
        for p in PANELS:
            eq = pack("<d", scores[p]["dense"]) == pack("<d", scores[p]["split"])
            info["exact_fallback" if p == "flops" else "work_equal"] += int(eq)
            for name, value in scores[p].items():
                require(isfinite(value), "nonfinite logit")
                hit = int(sign(value) == item.y)
                stats_row = info[p][name]
                stats_row["hits"] += hit
                stats_row["predictions"] += str(int(value >= 0))
                stats_row["arithmetic"] += fees[p][name][0]
                stats_row["logical"] += fees[p][name][1]
                if p == "flops":
                    subtotal[name] += hit
        if s == "D":
            require(cert.reason == ("syntax" if item.kind == "partial" else "conflict"),
                    "decoy classification")
        if s in "AC":
            equivalent(item)
        if s == "C":
            require(cert.distance == item.depth, "depth")
            path_hits += int(cert.value == item.route)
            for u, v, confidence in zip(inputs[1], item.edges, inputs[2]):
                correct = int(u == v)
                edge_hits += correct
                edge_n += 1
                brier += (correct-confidence)**2
                entry = hist[min(int(10*confidence), 9)]
                entry[0] += 1
                entry[1] += correct
                entry[2] += confidence
    info["literal_hits"] = cuts["literal"]
    if s == "C":
        info.update(cuts=cuts, edges=edge_n, edges_correct=edge_hits, paths_correct=path_hits,
                    brier_sum=round(brier, 10),
                    bins=[[n, h, round(c, 9)] for n, h, c in hist])
    for panel in PANELS:
        for a in ARMS:
            record = info[panel][a]
            require(record["hits"] == sum(x == y for x, y in
                    zip(info["truth"], record["predictions"], strict=True)), "prediction trace")
    return info


def run(seed):
    check_lock()
    training, calibration, fitting, tests = [generate(seed, i) for i in range(4)]
    w, earlier, start, losses = train(seed, sum(training.values(), []), calibration["C"])
    before = digest(earlier)
    fit = sum(fitting.values(), [])
    heads = fit_heads(w, earlier, fit)
    centers = centroids(fit, seed)
    frozen_fit = digest(earlier)
    for bank in (earlier, w):
        for h in heads.values():
            require(sum(map(len, bank))+len(h) == PARAMS, "bank size")
    require(sum(len(v)+1 for v, vote in centers) == PARAMS, "solver size")
    known = {x.packet for dataset in (training, calibration, fitting)
             for group in dataset.values() for x in group}
    test = [x.packet for group in tests.values() for x in group]
    require(known.isdisjoint(test) and len(set(test)) == len(test), "packet overlap")
    require([len(tests[s]) for s in SUITES] == [64, 64, 72, 64], "test sizes")
    results = {s: suite(tests[s], w, earlier, heads, centers, s) for s in SUITES}
    end = digest(earlier)
    require(before == frozen_fit == end and start != end != digest(w), "frozen bank")
    return dict(seed=seed, initial=start, full=digest(w), frozen_before=before,
                frozen_after_fit=frozen_fit, frozen_after_test=end, loss=losses,
                temperature=w[TEMP][0], frozen_temperature=earlier[TEMP][0],
                suites=results)


def worker(seed):
    flags = ["-I", "-B"] + ["-O"]*sys.flags.optimize
    if "error" in sys.warnoptions:
        flags += ["-W", "error"]
    cmd = [sys.executable, *flags, str(Path(__file__).resolve()), "--seed", str(seed)]
    proc = subprocess.run(cmd, capture_output=True)
    require(not proc.stderr and proc.returncode == 0, proc.stderr.decode())
    return json.loads(proc.stdout)


def aggregate(runs):
    tests, secondary = stats(runs, True), stats(runs, False)

    def wins(s, other):
        return tests[f"flops/{s}/split/{other}"]["win"]

    def total(s, *path):
        z = 0
        for run_row in runs:
            v = run_row["suites"][s]
            for key in path:
                v = v[key]
            z += v
        return z

    def hits(s, a):
        return total(s, "flops", a, "hits")

    g1 = (total("B", "fires") == 0 and total("B", "exact_fallback") == 1024
          and tests["flops/B/split/dense"]["ties"] == 16 and wins("B", "add"))
    comparisons = [wins(s, a) for s, a in PRIMARY if s == "C"]
    rejected = sum(r["suites"]["D"]["reasons"].get("conflict", 0) for r in runs)
    syntax = sum(r["suites"]["D"]["reasons"].get("syntax", 0) for r in runs)
    g3 = (total("D", "fires") == 0 and total("D", "exact_fallback") == 1024
          and rejected == 768 and syntax == 256 and wins("D", "blind") and
          all(r["suites"]["D"]["groups"]["partial"]["fires"] == 0 for r in runs))
    tied_or_better = [a for a in ARMS if a != "split" and hits("C", a) >= hits("C", "split")]
    structured = min(hits("A", a) for a in ("split", "graph"))*100 >= 99*1024
    all_pass = g1 and all(comparisons) and g3 and structured and not tied_or_better
    verdicts = dict(G1="PASS" if g1 else "FAILED",
                    G2="PASS" if all(comparisons) else "PARTIAL" if any(comparisons) else "FAILED",
                    G3="PASS" if g3 else "FAILED", A_minimum=structured,
                    C_ties_or_better=tied_or_better,
                    overall="PASS" if all_pass else "PARTIAL" if g1 or g3 or any(comparisons) else "FAILED")
    rows = []
    for p, s in product(PANELS, SUITES):
        points = []
        for a in ARMS:
            h, f, u = (total(s, p, a, k) for k in ("hits", "arithmetic", "logical"))
            points.append((a, h, f, u))
        for a, h, f, u in points:
            frontier = not any(h2 >= h and f2 <= f and u2 <= u and (h2, f2, u2) != (h, f, u)
                               for _, h2, f2, u2 in points)
            rows.append([p, s, a, PARAMS, total(s, "n"), h, f, u, f+u, int(frontier)])
    out = io.StringIO()
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow("panel suite arm parameters cases hits arithmetic logical total frontier".split())
    writer.writerows(rows)
    summary = {s: {a: hits(s, a) for a in ARMS} for s in SUITES}
    stress = {s: {k: total(s, k) for k in ("n", "fires", "blind_fires", "exact_fallback", "work_equal")}
              for s in "BD"}
    stress["D"].update(conflicts=rejected, syntax=syntax)
    c = {k: total("C", k) for k in ("edges", "edges_correct", "paths_correct", "n")}
    c["cuts"] = {key: total("C", "cuts", key) for key in runs[0]["suites"]["C"]["cuts"]}
    c["brier"] = round(total("C", "brier_sum")/c["edges"], 8)
    c["calibration_gap"] = round(sum(abs(total("C", "bins", j, 1)-total("C", "bins", j, 2))
                                     for j in range(10))/c["edges"], 8)
    result = dict(commitment=COMMIT, audit=audit(), verdicts=verdicts, hits=summary,
                  fallback=stress, composition=c, primary=tests, secondary=secondary, seeds=runs)
    return json.dumps(result, sort_keys=True, indent=2)+"\n", out.getvalue(), result


def main():
    check_lock()
    if len(sys.argv) == 3 and sys.argv[1] == "--seed":
        print(json.dumps(run(int(sys.argv[2]))))
        return
    require(sys.argv[1:] in ([], ["--record"]), "mode")
    with ThreadPoolExecutor(max_workers=8) as pool:
        runs = list(pool.map(worker, SEEDS))
    results, pareto, result = aggregate(runs)
    for path, content in (("results.json", results), ("pareto.csv", pareto)):
        file = ROOT/path
        if sys.argv[1:] == ["--record"] and not file.exists():
            file.write_bytes(content.encode())
        require(file.read_bytes() == content.encode(), path + " mismatch")
        print(path, sha256(file.read_bytes()).hexdigest())
    print("locked", COMMIT)
    print("16 paired seeds, 480 parameters, 8 primary and 216 secondary tests")
    for key in ("audit", "hits", "fallback", "composition", "verdicts"):
        print(key, json.dumps(result[key], sort_keys=True))
    for k, v in result["primary"].items():
        print(k, v["wins"], v["losses"], v["ties"], v["raw"], v["holm"])
    print("Frozen hashes agree before fitting, after fitting and after inference in all 16 seeds.")


if __name__ == "__main__":
    main()

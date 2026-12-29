"""Integer-count selection, matched experiments and exact paired inference."""
import hashlib
import json
import math
import random
import subprocess
from fractions import Fraction
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# task id, quantization width (0 is continuous), commit with no master weight
CASES = {"T1": (1, 0, 0), "T2": (2, 0, 0), "Q1": (3, 1, 0),
         "Q2": (3, 2, 0), "Q4": (3, 4, 0), "T4": (4, 0, 0),
         "D1": (3, 1, 1), "D2": (3, 2, 1), "D4": (3, 4, 1), "real": (3, 0, 0)}
DEV = list(CASES)[:6]
SHORT = [201, 202, 203]
TUNE = [301, 302, 303]
TEST = list(range(1001, 1025))
RATES = list(range(-9, 2))
METHODS = ["local", "SGD", "Adam", "CHL", "FA", "flip", "permute", "center", "SGD-wide", "gated"]
REFERENCES = ["SGD", "Adam", "CHL", "center"]
PRIMARY = ["T1", "L16", "L32", "Q1", "Q2", "Q4", "D1", "D2", "D4", "T4"]
EDGES, STEPS, SIZE = 133, 768, 256


def check(ok, why):
    if not ok:
        raise ValueError(why)


def digest(obj):
    return hashlib.sha256(json.dumps(obj, sort_keys=True).encode()).hexdigest()


def compile_engines(folder):
    for name in ["blind_search", "benchmark"]:
        subprocess.run(["g++", "-std=c++17", "-O3", "-ffp-contract=off", "-Wall",
                        "-Wextra", "-Werror", str(ROOT / "src" / (name + ".cpp")),
                        "-o", str(folder / name)], check=True)


def archive(folder):
    lines = subprocess.check_output([str(folder / "blind_search")], text=True).splitlines()
    trials, count = map(int, lines[0].split())
    items = []
    for line in lines[1:]:
        a = list(map(int, line.split()))
        h = a[5:9]
        check(len(a) == 21 and h[0] % 2 == h[3] % 2 == 0, "invalid search record")
        items.append(dict(id=a[0], cell=a[1:5], hits=[h[0]//2, h[1], h[2], h[3]//2],
                          code=a[9:12]+a[13:], exponent=2*a[12]-7))
    check(count == len(items) and len({tuple(v["cell"]) for v in items}) == count,
          "archive collision")
    return dict(trials=trials, seeds=[101, 102], denominators=[192, 384, 576, 192],
                cells=items)


def shortlist(items):
    picks = {}
    for axis, limit in enumerate([24, 4, 4, 4, 4]):
        def key(v):
            a, b, c, d = v["hits"]
            scores = [6*a+3*b+2*c+6*d, a, b, c, d]
            return -scores[axis], v["code"][2], v["id"]
        seen = set()
        for item in sorted(items, key=key):
            code = tuple(item["code"])
            if code in seen:
                continue
            seen.add(code)
            picks.setdefault(code, item)
            if len(seen) == limit:
                break
    return list(picks.values())


def execute(folder, jobs):
    # Single-threaded child processes, deterministic contiguous shards.
    shards = [jobs[i::3] for i in range(3)]
    procs = []
    for i, batch in enumerate(shards):
        path = folder / str(i)
        path.write_text("".join(" ".join(map(str, j))+"\n" for j in batch))
        with path.open("rb") as source, path.with_suffix(".out").open("wb") as dest:
            procs.append(subprocess.Popen([str(folder / "benchmark")], stdin=source, stdout=dest))
    codes = [p.wait() for p in procs]
    check(not any(codes), "failed benchmark worker")
    rows = [None]*len(jobs)
    for i in range(3):
        part = (folder / f"{i}.out").read_text().splitlines()
        check(len(part) == len(shards[i]), "truncated benchmark")
        rows[i::3] = [list(map(int, row.split())) for row in part]
    for row in rows:
        check(len(row) == 5+2*len(METHODS) and 0 <= row[0] <= SIZE, "invalid counts")
    return iter(rows)


def batch(folder, panel, cases, seeds, steps, exponents):
    jobs = [(seed, *CASES[c], op, e, steps, *code)
            for op, code in panel.values() for c in cases for e in exponents for seed in seeds]
    it = execute(folder, jobs)
    result = {}
    for tag in panel:
        result[tag] = {}
        for c in cases:
            result[tag][c] = [[next(it) for _ in seeds] for _ in exponents]
    return result


def best(grid, exponents):
    # T2 never selects a separate rate for a different test length.
    totals, rates = {}, {}
    for c, rows in grid.items():
        scores = [sum(sum(r[1:3]) if c == "T2" else r[0] for r in group) for group in rows]
        totals[c] = scores
        rates[c] = exponents[scores.index(max(scores))]
    return {"e": rates, "sums": totals}


def select(folder, search):
    picks = shortlist(search["cells"])
    exps = [-7, -5, -3, -1]
    grid = batch(folder, {v["id"]: (0, v["code"]) for v in picks}, DEV, SHORT, 384, exps)
    ranking = []
    for v in picks:
        data = best(grid[v["id"]], exps)
        a, b, c, d, e, f = [max(data["sums"][k]) for k in DEV]
        ranking.append(dict(id=v["id"], code=v["code"], score=6*a+3*b+2*(c+d+e)+6*f, **data))
    ranking.sort(key=lambda r: (-r["score"], r["code"][2], r["id"]))
    return dict(seeds=SHORT, exponents=exps, denominator=24*len(SHORT)*SIZE, ranking=ranking)


def panel_for(ranking):
    main, other = (r["code"] for r in ranking[:2])
    panel = {"first": (0, main), "second": (0, other)}
    panel.update({s: (i, main) for i, s in enumerate(METHODS[:8]) if i})
    random_controls(panel, main, 8249)
    panel["third"] = (0, ranking[2]["code"])
    for name, r in [("off", 4), ("reverse", 5), ("tied", 2), ("fixed", 0)]:
        panel[name] = (0, [main[0], r, *main[2:]])
    return panel


def random_controls(panel, main, seed):
    rng = random.Random(seed)
    for index in range(8):
        code = [rng.randrange(12), main[1], main[2]] + [0]*8
        for i in range(main[2]):
            op = rng.randrange(12)
            code[3+2*i:5+2*i] = [op, rng.randrange(12) if op < 5 else 0]
        panel[f"draw{index}"] = (0, code)


def calibrate(folder, panel):
    grid = batch(folder, panel, CASES, TUNE, STEPS, RATES)
    return {s: best(grid[s], RATES) for s in panel}


def heldout(folder, panel, tuned, cases=CASES, seeds=TEST):
    jobs = [(seed, *CASES[c], op, tuned[tag]["e"][c], STEPS, *code)
            for tag, (op, code) in panel.items() for c in cases for seed in seeds]
    it = execute(folder, jobs)
    hits, diagnostics = {}, {}
    for tag in panel:
        hits[tag], diagnostics[tag] = {}, {}
        for c in cases:
            rows = [next(it) for _ in seeds]
            keys = ["L8", "L16", "L32"] if c == "T2" else [c]
            for j, key in enumerate(keys):
                hits[tag][key] = [r[j] for r in rows]
            diagnostics[tag][c] = [r[3:] for r in rows]
            for i, r in enumerate(rows):
                check(all(0 <= z <= SIZE for z in r[:len(keys)]), "invalid held-out hit count")
                check(0 <= r[4] <= r[3] <= STEPS*EDGES, "write count")
                check(r[3] == diagnostics["first"][c][i][0], "unmatched budget")
                check(c == "T4" or r[3] == STEPS*EDGES, "unexpected drop")
    return hits, diagnostics


def paired(hits, axes=PRIMARY, references=REFERENCES, target="first"):
    tests = []
    for axis in axes:
        for ref in references:
            ds = [a-b for a, b in zip(hits[target][axis], hits[ref][axis])]
            w, l = sum(x > 0 for x in ds), sum(x < 0 for x in ds)
            n = w+l
            p = Fraction(sum(math.comb(n, k) for k in range(w, n+1)), 2**n)
            tests.append(dict(axis=axis, reference=ref, wins=w, ties=len(ds)-n, losses=l,
                              mean_gain=str(Fraction(sum(ds), len(ds)*SIZE)), p=str(p)))
    tests.sort(key=lambda v: Fraction(v["p"]))
    adj = Fraction(0)
    for j, test in enumerate(tests):
        adj = min(Fraction(1), max(adj, (len(tests)-j)*Fraction(test["p"])))
        test["holm"] = str(adj)
        test["passes"] = (adj <= Fraction(1, 20) and test["wins"] >= 5
                          and Fraction(test["mean_gain"]) > 0)
    return tests


def decode(code):
    ports = ["x", "y", "X", "Y", "(X-x)", "(Y-y)", "w", "b", "f", "m", "clip(u-y)", "lag"]
    binary = ["add", "sub", "mul", "min", "max"]
    unary = ["neg", "clip", "sign", "Q2", "abs", "ge_half", "sign0"]
    v, r, length, *ops = code
    z = ports[v]
    for k in range(length):
        op, j = ops[2*k:2*k+2]
        z = f"{binary[op]}({z},{ports[j]})" if op < 5 else f"{unary[op-5]}({z})"
    return {"return": ["B", "-B", "V", "sign(V)", "0", "-sign(V)"][r], "gate": z}


def experiment(folder):
    compile_engines(folder)
    search = archive(folder)
    selection = select(folder, search)
    panel = panel_for(selection["ranking"])
    decoded = {s: {"code": code, **decode(code)} for s, (op, code) in panel.items() if not op}
    tuned = calibrate(folder, panel)
    frozen = digest([selection, panel, tuned])
    hits, audit = heldout(folder, panel, tuned)
    tests = paired(hits)
    follow = confirm(folder, selection["ranking"])
    return {"format": 2, "confirmation": follow, "archive": search, "selection": selection,
            "circuits": decoded, "method_codes": METHODS, "calibration": tuned,
            "frozen_selection_sha256": frozen, "calibration_seeds": TUNE, "exponents": RATES,
            "cases": CASES, "test_seeds": TEST, "test_size": SIZE, "steps": STEPS,
            "edges": EDGES, "hits": hits, "diagnostics": audit, "tests": tests,
            "totals": {s: {k: sum(z) for k, z in a.items()} for s, a in hits.items()},
            "outcome": "OUTCOME_A" if any(t["passes"] for t in tests) else "no_primary_win"}


def serialize(data):
    # Keep numeric vectors on one line and make individual records inspectable.
    def pretty(val, indent=""):
        raw = json.dumps(val, sort_keys=True, separators=(",", ":"))
        if len(raw) < 180 or not isinstance(val, (dict, list)):
            return raw
        child = indent+"  "
        if isinstance(val, dict):
            rows = (child+json.dumps(k)+": "+pretty(val[k], child) for k in sorted(val))
            return "{\n"+",\n".join(rows)+"\n"+indent+"}"
        if all(isinstance(x, int) for x in val):
            return raw
        rows = (child+pretty(x, child) for x in val)
        return "[\n"+",\n".join(rows)+"\n"+indent+"]"
    return pretty(data)+"\n"


def confirm(folder, ranking):
    candidate = ranking[2]["code"]
    refs = REFERENCES+["FA", "SGD-wide"]
    panel = {"first": (0, ranking[0]["code"]), "third": (0, candidate)}
    panel.update({s: (i, candidate) for i, s in enumerate(METHODS) if i})
    panel["off"] = (0, [candidate[0], 4, *candidate[2:]])
    panel["tied"] = (0, [candidate[0], 2, *candidate[2:]])
    random_controls(panel, candidate, 918044)
    tune, seeds = list(range(401, 409)), list(range(2001, 2065))
    grid = batch(folder, panel, ["Q1"], tune, STEPS, RATES)
    tuned = {s: best(grid[s], RATES) for s in panel}
    frozen = digest([panel, tuned])
    hits, audit = heldout(folder, panel, tuned, ["Q1"], seeds)
    tests = paired(hits, ["Q1"], refs, "third")
    return {"test_seeds": seeds, "calibration_seeds": tune, "calibration": tuned,
            "frozen_selection_sha256": frozen, "hits": hits, "diagnostics": audit,
            "totals": {s: sum(row["Q1"]) for s, row in hits.items()}, "tests": tests,
            "circuits": {s: {"code": code, **decode(code)}
                         for s, (op, code) in panel.items() if not op}}


def annotate(record):
    record["schema"] = {
        "cases": ["task", "bits (0 = continuous)", "direct projection"],
        "archive_axes": ["T1", "L16+L32", "Q1+Q2+Q4", "T4"],
        "archive_presentations": 192, "selection_presentations": 384,
        "code": ["initial port", "return route", "length", "four opcode,port pairs"],
        "diagnostics": ["accepted writes", "live weight changes",
                        "then (nonzero, positive product with SGD) in method_codes order"],
        "hits": "test hits in test_seeds order, denominator test_size",
        "sums": "calibration hits summed over seeds, both OOD lengths combined, in exponents order",
        "tests": "mean_gain and exact one-sided paired sign p and Holm p given as fractions",
        "learning_rate": "2^e",
        "master_box": [-1, 1], "layer_scale": {"T3": "1/4", "other": "1"},
        "per_training_run": {"trainable_parameters": EDGES, "edge_write_slots": STEPS*EDGES,
                             "forward_edges": STEPS*EDGES, "hidden_return_slots": STEPS*12},
        "first": "b=sign(V); H=Q(u+s*b*(t-o)); dW=eta*s*H*x; dV=eta*s*t*H",
        "third": "b=-B; dW=eta*s*clip(s*b*(t-o)*x); dV=eta*s*clip((t-o)*h)",
        "Q1_confirmation": "if t=o hold; else dW=b*t*x/16, dV=t*h/8; clip masters",
        "sign_tie": 1, "bias_feature": 1,
    }
    return record

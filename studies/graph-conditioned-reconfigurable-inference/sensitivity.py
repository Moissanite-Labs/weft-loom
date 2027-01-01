"""Supplementary deterministic calculations. These do not enter any test or gate."""
import json
from fractions import Fraction as Q
from itertools import product
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parent))
from graph_interpreter import require
from witnesses import matmul, transpose, eye, rank

ROOT = Path(__file__).resolve().parent


def twelve():
    # Construct a sign matrix directly and check every inner product.
    positives = {1, 3, 4, 5, 9}
    h = [[1]*12] + [[1]+[1 if (j-i) % 11 in positives else -1
                          for j in range(11)] for i in range(11)]
    require(matmul(transpose(h), h) == [[12*v for v in r] for r in eye(12)], "sign matrix")
    a = [r[:10] for r in h]
    b = [[Q(x, 12) for x in row] for row in transpose(a)]
    require(matmul(b, a) == eye(10), "width twelve")
    require(all(sum(x*x for x in a[j])*sum(y*y for y in transpose(b)[j]) == Q(25, 36)
                for j in range(12)) and 11*5 < 10*6, "budget")
    return dict(encoder=a, decoder="transpose / 12", exact_product="I10",
                channel_cap="5/6", width=12, width_11_max_mass="55/6")


def rank_failure():
    # Same local rank and same singular spectrum, opposite utility for a bit.
    support = list(product((-1, 1), (0,)))
    utility = []
    for a in ((0, 1), (1, 0)):
        images = [sum(x*y for x, y in zip(a, v)) for v in support]
        require(rank([a]) == 1 and sum(x*x for x in a) == 1, "equal spectrum")
        utility.append(len(set(images)))
    require(utility == [1, 2], "rank tie")
    return dict(projections=[[0,1], [1,0]], observed_classes=utility, rank=[1,1],
                entropy_effective_rank=[1,1], exact_bit_recovery=[False, True])


def expanded(data):
    # One axis per cost. No prices assigned to reads, comparisons or bytes.
    minimize = ("calls", "flops", "proposals", "checks", "integer_ops", "comparisons",
                "route_integer_ops", "lookup_comparisons", "priority_comparisons",
                "state_bytes", "graph_bytes", "failed_branches")
    def values(pt):
        c = pt["totals"]
        return [Q(c[k], c["n"]) for k in ("accuracy", "certified")] + [
            -Q(c[k], c["n"]) for k in minimize]
    def better(p, q):
        u, v = values(p), values(q)
        return u != v and all(a >= b for a, b in zip(u, v))
    result = {}
    for suite, points in data["pareto"].items():
        pts = [p for p in points if p["arm"] != "oracle_frozen"]
        result[suite] = [[p["arm"], p["cap"]] for p in pts if
                         not any(better(q, p) for q in pts)]
    return dict(minimize=minimize, maximize=["accuracy", "certified"], frontier=result)


def adapter_decomposition(data):
    """Replay the exact saved examples with the adapter as it stood at acquisition.
    This is a deterministic attribution of errors on the already scored probes.
    """
    from hashlib import sha256
    from graph_interpreter import encode
    from exact_checker import parse, apply_rule
    rows = []
    for seed, run in zip(data["seeds"], data["by_seed"], strict=True):
        with (ROOT/"experiments"/f"seed_{seed}.jsonl").open() as f:
            h = json.loads(next(f))
            chosen = {a: {} for a in ("fixed_adapt", "topology_plus_adapt")}
            for line in f:
                a, n, i, log, _, score, _ = json.loads(line)
                if a in chosen and n == 24 and 216 <= i < 228:
                    chosen[a][i] = (log["answer"], score["accuracy"])
        def decode(w, key):
            return tuple(max(range(4), key=lambda k: w[b+k][4]+w[b+k][key]) for b in (0, 4))
        w = [[Q(0)]*5 for _ in range(8)]
        snapshots = []
        for key, pair in enumerate(h["demonstrations"]):
            for i, r in enumerate(w):
                change = (int(i%4 == pair[i//4])-r[4]-r[key])/2
                r[key] += change
                r[4] += change
            numeric = [list(map(float, r)) for r in w]
            for arm in chosen:
                require(sha256(encode(numeric)).hexdigest() ==
                        run[arm]["lessons"][key]["adapter"], "adapter reconstruction")
            snapshots.append([r[:] for r in w])
            require(decode(w, key) == tuple(pair), "acquisition")
        for arm, records in chosen.items():
            require(len(records) == 12, "retention cells")
            changes = dict(neither=0, both=0, lost=0, gained=0, changed_pair=0)
            for i, (observed, correct) in records.items():
                t = h["cases"][i]
                key = t["key"]
                token = t["tokens"][0]
                s, a, b = token
                weights = run[arm]["fit"]["policy"]
                scores = [r[s]+a*r[4]+b*r[5] for r in weights]
                outer = max(range(4), key=scores.__getitem__)
                x, y, z, u = t["x"]
                def output(pair):
                    if arm == "fixed_adapt":
                        value = apply_rule(pair[1], apply_rule(pair[0], x, y), z)
                    else:
                        value = parse((x, y, z), pair)[0]
                    return apply_rule(outer, value, u)
                gold = apply_rule(h["facts"][str(s)],
                                  parse((x, y, z), h["demonstrations"][key])[0], u)
                prior = decode(snapshots[key], key)
                final = decode(snapshots[-1], key)
                changes["changed_pair"] += int(prior != final)
                require(output(final) == observed and (observed == gold) == correct,
                        "adapter log divergence")
                changes[("neither", "gained", "lost", "both")[2*int(output(prior) == gold)
                                                             +correct]] += 1
            rows.append(dict(seed=seed, arm=arm, counts=changes))
    return rows


def supplement(data):
    return json.dumps(dict(frame=twelve(), task_utility=rank_failure(), costs=expanded(data),
                           adapter_audit=adapter_decomposition(data)),
                      indent=2, sort_keys=True)+"\n"


if __name__ == "__main__":
    (ROOT/"sensitivity.json").write_text(supplement(json.loads((ROOT/"results.json").read_bytes())))

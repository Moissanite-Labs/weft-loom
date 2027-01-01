"""Exact arithmetic for all decisions. The decimal columns are for display."""
from fractions import Fraction as F
from itertools import combinations
from math import comb
from statistics import median
from graph_interpreter import require

SUITES = ("ood", "cut", "joint", "retention")
MEASURES = ("accuracy", "certified", "calls", "flops", "proposals", "checks")
TOTALS = MEASURES + ("integer_ops", "comparisons", "lookup_comparisons", "graph_bytes",
                     "state_bytes", "priority_comparisons", "reused", "unsigned",
                     "failed_branches", "complete", "search_checks", "judge_checks",
                     "route_integer_ops", "root_trials")


def aggregate(rows):
    require(bool(rows), "empty cell")
    return {"n": len(rows), **{k: sum(x[k] for x in rows) for k in TOTALS}}


def groups(cases, scores):
    pairs = list(zip(cases, scores, strict=True))
    filters = {"ood": lambda t: t["group"] in ("mixed", "chain", "branch", "decoy"),
               "retention": lambda t: t["group"] == "stream" and t["stage"] == 3 and t["key"] < 3,
               "acquired": lambda t: t["group"] == "stream" and t["stage"] == t["key"] < 3}
    for s in ("cut", "joint", "mixed", "chain", "branch", "decoy"):
        filters[s] = lambda t, s=s: t["group"] == s
    for stage in range(4):
        for key in range(stage+1):
            filters[f"stage{stage}_skill{key}"] = (
                lambda t, a=stage, b=key: t["group"] == "stream" and
                t["stage"] == a and t["key"] == b)
    for lane in range(8):
        filters[f"erased{lane}"] = (lambda t, lane=lane: t["group"] == "cut" and
                                    (t["a"]+t["b"]) % 8 == lane)
    return {k: aggregate([r for t, r in pairs if match(t)]) for k, match in filters.items()}


def pooled(seed_cells):
    return {k: sum(c[k] for c in seed_cells) for k in seed_cells[0]}


def rate(cell, key):
    return F(cell[key], cell["n"])


def dominates(a, b):
    directions = (1, 1, -1, -1, -1, -1)
    gains = [d*(rate(a, k)-rate(b, k)) for k, d in zip(MEASURES, directions)]
    return min(gains) >= 0 and max(gains) > 0


def curves(runs, protocol):
    result = {}
    for suite in SUITES:
        points = []
        for arm in protocol["arms"]:
            for limit in protocol["resource_contract"]["calls"]:
                c = pooled([r[arm]["caps"][str(limit)][suite] for r in runs])
                means = {k: round(float(rate(c, k)), 7) for k in TOTALS}
                ratio = str(F(c["accuracy"], c["calls"])) if c["calls"] else None
                points.append(dict(arm=arm, cap=limit, totals=c, means=means,
                                   exact_per_call=ratio))
        for pt in points:
            pt["frontier"] = not any(dominates(q["totals"], pt["totals"]) for q in points)
        result[suite] = points
    return result


def paired(delta):
    pos, neg = sum(x > 0 for x in delta), sum(x < 0 for x in delta)
    n = pos+neg
    p = min(F(1), F(2*sum(comb(n, i) for i in range(min(pos, neg)+1)), 2**n))
    return dict(differences=list(map(str, delta)), positive=pos, negative=neg,
                ties=len(delta)-n, mean=str(sum(delta)/len(delta)), median=str(median(delta)),
                median_interval=[str(min(delta)), str(max(delta))], raw=str(p))


def comparisons(runs, protocol):
    records = {}
    def compare(suite, axis, a, b, subtract=None):
        def value(run, name):
            return rate(run[name]["caps"]["6"][suite], axis)
        ds = [value(r, a)-value(r, b) for r in runs]
        name = "/".join((suite, axis, a, b))
        if subtract:
            c, d = subtract
            ds = [x-value(r, c)+value(r, d) for x, r in zip(ds, runs)]
            name += "/minus/"+c+"/"+d
        records[name] = paired(ds)
    for suite in SUITES:
        for axis in MEASURES:
            for a, b in combinations(protocol["arms"], 2):
                compare(suite, axis, a, b)
    fixed, _, _, learned, _, guided, _, _, adapt = protocol["arms"]
    compare("retention", "accuracy", "persisted", "transient")
    compare("ood", "certified", "policy_only", guided)
    for a, b in (("fixed_adapt", fixed), (adapt, learned), ("fixed_adapt", adapt)):
        compare("retention", "accuracy", a, b)
    compare("retention", "accuracy", adapt, learned, ("fixed_adapt", fixed))
    require(len(records) == 870, "wrong family")
    prev = F(0)
    for i, key in enumerate(sorted(records, key=lambda k: (F(records[k]["raw"]), k))):
        rec = records[key]
        prev = min(F(1), max(prev, (len(records)-i)*F(rec["raw"])))
        rec.update(holm=str(prev), reject=prev <= F(1, 20))
    return records


def decisions(stats, runs, protocol, witness):
    arms = protocol["arms"]
    learned = arms[3]
    def win(b):
        gains = {}
        for i, axis in enumerate(MEASURES):
            a1, a2 = sorted((learned, b), key=arms.index)
            direction = (1 if a1 == learned else -1)*(1 if i < 2 else -1)
            rec = stats["/".join(("ood", axis, a1, a2))]
            gains[axis] = (min(direction*F(x) for x in rec["differences"]) >= 0,
                           rec["reject"] and direction*F(rec["mean"]) > 0 and
                           direction*F(rec["median"]) > 0)
        return gains["accuracy"][1] or (all(x[0] for x in gains.values())
                                        and any(gains[k][1] for k in MEASURES[2:]))
    direct = {a: win(a) for a in (arms[0], arms[1], arms[7], arms[6])}
    h1 = all(direct[k] for k in (arms[0], arms[1], arms[7]))
    h3 = all(c["accuracy"] == c["n"] == c["certified"]
             for r in runs for c in r[arms[2]]["caps"]["6"].values())
    retention = stats["retention/accuracy/persisted/transient"]
    def verdict(x):
        return "PASSED" if x else "FAILED"
    return dict(H1=verdict(h1), H2=verdict(h1 and direct[arms[6]]),
                H3="FEASIBILITY-ONLY" if h3 else "FAILED",
                H4=verdict(witness["rank"]["attained"] and witness["joint"]["rank_tie"]),
                H5=verdict(witness["gain"]["rank_sufficient"]),
                H5_conditional=verdict(witness["gain"]["strict"] and witness["switch"]["strict"]),
                H6=verdict(witness["joint"]["interaction"]),
                H7=verdict(retention["reject"] and F(retention["mean"]) > 0 and
                           F(retention["median"]) > 0), direct_wins=direct)

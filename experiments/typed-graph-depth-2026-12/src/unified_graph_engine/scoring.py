"""Preregistered thresholds. Fractions except for explicitly named pp fields."""

from statistics import mean, stdev


def distribution(values):
    return {"values": values, "mean": mean(values), "sample_sd": stdev(values)}


def decision(passed, killed):
    if passed and killed:
        raise ValueError("overlapping thresholds")
    return "PASS" if passed else "KILLED" if killed else "PARTIAL"


def gates(accuracy, delta_pp, auroc, speed, efficiency, mib, gap_pp, rank, forbidden):
    return {
        "accuracy": decision(accuracy >= 0.99 and delta_pp >= 5, delta_pp < 2),
        "auroc": decision(auroc >= 0.995, auroc < 0.98),
        "throughput": decision(speed >= 0.95, speed < 0.80),
        "efficiency": decision(efficiency >= 1, efficiency < 0.85),
        "residency": decision(mib <= 512, mib > 1024),
        "null_gap": decision(gap_pp >= 10, gap_pp < 3),
        "rank": decision(rank == 1, rank > 1),
        "alphabet": decision(forbidden == 0, forbidden > 0),
    }


def binary(rows):
    def score(r):
        if r["dispatch"]:
            return r["pred"]
        from math import exp

        a, b = r["scores"]
        return 1 / (1 + exp(a - b))

    pos = [score(r) for r in rows if r["target"] == 1]
    neg = [score(r) for r in rows if r["target"] == 0]
    auc = mean(int(a > b) + 0.5 * (a == b) for a in pos for b in neg)
    tp = sum(r["target"] == r["pred"] == 1 for r in rows)
    fp = sum(r["pred"] == 1 and r["target"] == 0 for r in rows)
    fn = len(pos) - tp
    return {
        "auroc": auc,
        "f1": 2 * tp / (2 * tp + fp + fn),
        "tp": tp,
        "fp": fp,
        "fn": fn,
        "tn": len(neg) - fp,
    }


def quality(rows):
    return {
        "n": len(rows),
        "accuracy": mean(r["target"] == r["pred"] for r in rows),
        "neural": mean(r["target"] == r["choice"] for r in rows),
        "dispatched": mean(r["dispatch"] for r in rows),
        "abstained": sum(r["pred"] == -1 for r in rows),
    }


def summary(data, mixed):
    rows = data["rows"]
    result = {"metrics": data["metrics"]}
    if mixed:
        problem = [r for r in rows if r["regime"] == "R1"]
        audit = [r for r in rows if r["regime"] == "R2"]
        prose = [r for r in rows if r["regime"] == "R4"]
        result.update(
            contradiction=binary(audit),
            audit=quality(audit),
            post=quality([r for r in rows if r["post"]]),
            prose_wall_s=sum(r["wall_s"] for r in prose),
            prose_tokens=sum(r["tokens"] for r in prose),
            router_ns=mean(r["router_ns"] for r in prose),
            blocks=sum(r["blocks"] for r in prose),
            accepted=sum(r["accepted"] for r in prose),
        )
    else:
        problem = rows
        result.update(overall=quality(rows), early=mean(r["passes"] == 2 for r in rows))
    return dict(
        **result,
        dispatches=sum(r["dispatch"] for r in rows),
        orders=[quality([r for r in problem if r["order"] == k]) for k in range(1, 6)],
        multi=quality([r for r in problem if r["order"] >= 2]),
        hard=quality([r for r in problem if r["order"] in (3, 4)]),
    )

"""Preregistered Law-4 decision rules operating on CSV rows.

All thresholds are the sealed values. Decisions use individual seeds and
unrounded measurements parsed from the published CSV tables.
"""

SEEDS = [16007, 16033, 16061]
WAVES = ["BlockBase", "DilatedDiff", "DilatedInertial", "DilatedUnderdamped"]
GYROS = ["Base", "Fixed", "Adaptive", "WrongSign"]
TIMES = (64, 128, 256)


def need(condition, message):
    if not condition:
        raise ValueError(str(message))


def delta(a, b, k):
    return a[k] / b[k] - 1


def decide(e1, e2, e3):
    """Apply the sealed gates to parsed CSV row dicts.

    e1: list of dicts with keys seed, arm, nll64/128/256, parity64/128/256,
        chain64/128/256, ticks, train_ms_step
    e2: list of dicts with keys seed, arm, regime, nll64/128/256, osc64/128/256,
        train_ms_step, energy_tok_per_j, ticks
    e3: list of dicts with keys seed, overhead, correct, bag_correct, both,
        verified, bitwise
    Returns dict(E1=..., E2=..., E3=...) with verdicts and per-seed effects.
    """
    effects = []
    for seed in SEEDS:
        base, diff, wave, under = [
            next(r for r in e1 if (r["seed"], r["arm"]) == (seed, a))
            for a in WAVES
        ]
        effects.append(
            dict(
                seed=seed,
                op=[diff["nll" + str(t)] - base["nll" + str(t)] for t in TIMES],
                inertia=[
                    wave["nll" + str(t)] - diff["nll" + str(t)] for t in TIMES
                ],
                parity=[
                    wave["parity" + str(t)] - diff["parity" + str(t)]
                    for t in TIMES
                ],
                chain=[
                    wave["chain" + str(t)] - diff["chain" + str(t)]
                    for t in TIMES
                ],
                ticks=delta(wave, diff, "ticks"),
                time=delta(wave, diff, "train_ms_step"),
            )
        )
    wins = dict(
        nll=all(max(x["inertia"][1:]) <= -0.02 for x in effects),
        parity=all(min(x["parity"][1:]) >= 0.05 for x in effects),
        ticks=all(x["ticks"] <= -0.15 for x in effects),
        wall=all(x["time"] <= -0.15 for x in effects),
    )
    matched = all(
        min(x["inertia"][1:]) > -0.02 and max(x["parity"][1:]) < 0.05
        for x in effects
    )
    operator = all(max(x["op"][1:]) < 0 for x in effects)
    inertia = "PASS" if any(wins.values()) else "FALSIFIED" if matched else "PARTIAL"
    a = dict(
        inertia=inertia,
        operator="PASS" if operator else "FAIL",
        predictive_match=matched,
        criteria=wins,
        effects=effects,
    )
    skew = []
    for seed in SEEDS:
        for regime in ("L", "H"):
            base, ad = [
                next(
                    r
                    for r in e2
                    if (r["seed"], r["arm"], r["regime"])
                    == (seed, arm, regime)
                )
                for arm in ("Base", "Adaptive")
            ]
            wall = delta(ad, base, "train_ms_step")
            gain = delta(ad, base, "energy_tok_per_j")
            drift = max(
                abs(ad[p + str(t)] - base[p + str(t)])
                for p in ("nll", "osc")
                for t in TIMES
            )
            ok = (
                wall <= 0.02
                if regime == "L"
                else wall <= -0.20 and gain >= 0.20 and drift <= 0.005
            )
            skew.append(
                dict(
                    seed=seed,
                    regime=regime,
                    time=wall,
                    efficiency=gain,
                    drift=drift,
                    ticks=delta(ad, base, "ticks"),
                    passed=ok,
                )
            )
    b = dict(
        verdict="PASS" if all(x["passed"] for x in skew) else "FALSIFIED",
        comparisons=skew,
    )
    graph = []
    for seed in SEEDS:
        rows = [r for r in e3 if r["seed"] == seed]
        need(len(rows) == 48, "graph grid")
        latency = rows[0]["overhead"]
        quality = all(
            r["correct"] >= 32 * 0.995
            and r["bag_correct"] <= 16
            and r["both"] == 16
            and r["verified"] == 32
            and r["bitwise"]
            for r in rows
        )
        graph.append(
            dict(
                seed=seed,
                overhead=latency,
                quality=quality,
                passed=quality and latency < 0.05,
            )
        )
    c = dict(
        verdict="PASS"
        if all(g["passed"] for g in graph)
        else "PARTIAL"
        if all(g["quality"] for g in graph)
        else "FALSIFIED",
        comparisons=graph,
    )
    return dict(E1=a, E2=b, E3=c)

"""Regenerate CPU measurements and immutable logical records. Use an output directory."""
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
from hashlib import sha256
import json
from time import perf_counter_ns
from analysis_plan import aggregate, groups, curves, comparisons, decisions
from controllers import (BASE, NO_FIT, ADAPT, SEARCH, fit, learn_skill, predict,
                         negative_search)
from exact_checker import reference, certify, labels_for
from finite_tasks import training, composition, challenges, sequential
from graph_interpreter import BANK, require, verify_bank, encode, digest
from witnesses import witnesses

LOCK = "320f9404a0f1d70fb013daec728ab0b9a2b382b902ea4ec5e23935775d9a379f"


def protocol():
    p = (ROOT/"PREREGISTRATION.json").read_bytes()
    require(sha256(p).hexdigest() == LOCK and
            (ROOT/"PREREGISTRATION.sha256").read_text() == LOCK+"  PREREGISTRATION.json\n",
            "unregistered protocol")
    return json.loads(p)


def cpu():
    require(os.environ.get("CUDA_VISIBLE_DEVICES") == "", "disable devices")
    require(sys.dont_write_bytecode, "use -B")
    for name in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS"):
        os.environ[name] = "4"
    os.environ["PYTHONDONTWRITEBYTECODE"] = "1"


def summary(log, meter, judgement):
    hit, valid, checks = judgement
    return dict(accuracy=int(hit), certified=int(valid), calls=len(log["calls"]),
                complete=int(log["complete"]), integer_ops=sum(c[2] for c in log["calls"]),
                comparisons=sum(c[3] for c in log["calls"]), state_bytes=log["state_bytes"],
                graph_bytes=log["graph_bytes"], checks=meter["search_checks"]+checks,
                judge_checks=checks, failed_branches=len(meter["rejected"])+len(meter["failed_roots"]),
                **{k: meter[k] for k in ("flops", "proposals", "priority_comparisons",
                   "lookup_comparisons", "reused", "unsigned", "search_checks",
                   "route_integer_ops", "root_trials")})


def prepare(arm, examples, epochs):
    if arm in NO_FIT:
        return (), {"weights": 0, "base_cost": {"flops": 0}}
    w, cost = fit(examples, epochs)
    record = dict(weights=24, base_cost=cost, base_sha256=digest(w))
    if arm in ADAPT:
        w, cost = fit(examples, 1, w)
        record.update(correction_cost=cost, stream_weights=40)
    record["policy"] = w
    return w, record


def evaluate(arm, seed, idx, task, weights, facts, examples, book, cache, adapter, cap):
    # Oracle access is explicitly gated. All other proposals precede grading.
    oracle = None
    if arm == "oracle_frozen":
        oracle = reference(task, labels_for(task, facts, book))[1]
    start = perf_counter_ns()
    log, m = predict(task, arm, seed, idx, weights, facts, examples, book, cache,
                     adapter, cap, oracle=oracle)
    end = perf_counter_ns()
    result = certify(task, labels_for(task, facts, book), log)
    judged = perf_counter_ns()
    require(len(log["calls"]) <= cap and m["proposals"] <= 4*len(task["tokens"])+1,
            "budget overrun")
    return log, m, summary(log, m, result), (end-start, judged-end)


def run_arm(arm, seed, data, cfg, emit, times):
    before = verify_bank(BANK, BASE)
    facts, examples, tasks, stages = data
    w, info = prepare(arm, examples, cfg["training"]["epochs"])
    fitted = digest(w)
    adapter = [[0.0]*5 for _ in range(8)]
    book, cache = {}, {}
    costs = []
    limits = cfg["resource_contract"]["calls"]
    scores = {str(c): [] for c in limits}
    prefix = {}
    if arm in SEARCH:
        info["unreachable"] = negative_search(facts, arm, w)
    for idx, t in enumerate(tasks):
        if t["group"] == "stream" and t["stage"] not in book:
            k = t["stage"]
            costs.append(learn_skill(arm, adapter, k, stages[k][0], cache, book))
        log, m, stats, ns = evaluate(arm, seed, idx, t, w, facts, examples, book, cache,
                                      adapter, limits[-1])
        times.append(ns)
        partial = {}
        for cap in limits:
            sub = stats
            if stats["calls"] > cap:
                short, cm, sub, _ = evaluate(arm, seed, idx, t, w, facts, examples, book, cache,
                                               adapter, cap)
                require(short["calls"] == log["calls"][:cap] and cm == m and
                        not short["complete"], "prefix divergence")
                partial[str(cap)] = sub
            scores[str(cap)].append(sub)
        emit((arm, 24, idx, log, m, stats, partial))
    # Standalone sample-efficiency check. No stream state or probes are reused.
    if arm in cfg["arms"]:
        for size in cfg["training"]["prefixes"][:-1]:
            wp, detail = prepare(arm, examples[:size], cfg["training"]["epochs"])
            rows = []
            for idx, t in enumerate(tasks[:64]):
                log, m, stats, ns = evaluate(arm, seed, idx, t, wp, facts, examples[:size],
                                               {}, {}, (), limits[-1])
                times.append(ns)
                emit((arm, size, idx, log, m, stats, {}))
                rows.append(stats)
            prefix[str(size)] = dict(training=detail, ood=aggregate(rows))
    after = verify_bank(BANK, BASE)
    require(fitted == digest(w), "inference changed policy")
    return dict(bank_before=before, bank_after=after, policy_before=fitted, policy_after=digest(w),
                fit=info, context_bytes=len(encode((facts, examples))), lessons=costs,
                final_adapter=adapter, prefixes=prefix,
                caps={k: groups(tasks, values) for k, values in scores.items()})


def seed_data(seed):
    facts, examples = training(seed)
    stages = sequential(seed, facts)
    tasks = composition(seed, facts)+challenges(seed, facts)+[t for _, ts in stages for t in ts]
    return facts, examples, tasks, stages


def experiment(out, replay=False):
    cfg = protocol()
    cpu()
    directory = out/"experiments"
    if not replay:
        directory.mkdir(parents=True, exist_ok=True)
    runs, raw, timing = [], {}, {}
    for seed in cfg["seeds"]:
        data = seed_data(seed)
        inputs = dict(seed=seed, facts=data[0], examples=data[1], cases=data[2],
                      demonstrations=[pair for pair, _ in data[3]])
        dest = directory/f"seed_{seed}.jsonl"
        record = sha256()
        with dest.open("rb" if replay else "wb") as f:
            def emit(item):
                line = encode(item)+b"\n"
                record.update(line)
                if replay:
                    require(line == f.readline(), f"execution log mismatch {seed}")
                else:
                    f.write(line)
            emit(inputs)
            cells = {}
            timing[str(seed)] = {}
            for arm in cfg["arms"]+cfg["companions"]:
                times = []
                cells[arm] = run_arm(arm, seed, data, cfg, emit, times)
                timing[str(seed)][arm] = times
            if replay:
                require(not f.read(1), "unexpected execution records")
        raw[dest.name] = record.hexdigest()
        runs.append(cells)
    if not replay:
        (directory/"latency.json").write_bytes(encode(timing)+b"\n")
    measured = (directory/"latency.json").read_bytes()
    saved = json.loads(measured)
    require(saved.keys() == timing.keys(), "timing seed set")
    for k, arms in timing.items():
        require(arms.keys() == saved[k].keys(), "timing arm set")
        for arm, values in arms.items():
            recorded = saved[k][arm]
            require(len(recorded) == len(values) and all(len(v) == 2 and
                    all(type(t) is int and t > 0 for t in v) for v in recorded), "timing data")
    stats = comparisons(runs, cfg)
    w = witnesses()
    return dict(protocol_sha256=LOCK, bank_sha256=BASE, raw_sha256=raw,
                timing_sha256=sha256(measured).hexdigest(), seeds=cfg["seeds"],
                by_seed=runs, pareto=curves(runs, cfg), tests=stats, witnesses=w,
                gates=decisions(stats, runs, cfg, w))


def result_bytes(report):
    return json.dumps(report, sort_keys=True, indent=1, allow_nan=False).encode()+b"\n"


if __name__ == "__main__":
    out = Path(sys.argv[1]) if len(sys.argv) == 2 else ROOT
    require(not (out/"results.json").exists(), "choose a fresh output directory")
    result = experiment(out)
    (out/"results.json").write_bytes(result_bytes(result))
    print("bank", result["bank_sha256"])
    print("tests", len(result["tests"]))
    print("gates", result["gates"])

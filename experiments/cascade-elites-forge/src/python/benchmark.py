"""Fixed paired experiment. Run once for each domain, then summarise."""
import argparse
import json
import os
from pathlib import Path
from time import process_time_ns, perf_counter_ns

from cascade_elites import CascadeElites, cascade
from cascade_elites.circuit import Circuit, verify_certificate
from cascade_elites.engine import canonical, digest
from cascade_elites.quant import Quant, weights, D

SEEDS = range(32)
ARMS = ("elites", "chain", "random")
BUDGET = {"q3": 768, "q4": 768, "matmul": 1024}


def snapshot(run):
    e = run.winner
    if not e or run.failures[0] or run.failures[3]:
        raise ArithmeticError("invalid run")
    cells = run.archive.cells
    return dict(genome=e.genome, score=e.score, secondary=e.secondary,
                visits=run.visits.copy(), failures=run.failures.copy(),
                niches=len(set().union(*cells)), occupied=list(map(len, cells)),
                moves=run.moves, pareto=len(run.archive.frontier), head=run.head)


def trial(task, seed, arm, out):
    quant = task != "matmul"
    domain = Quant(seed, int(task[1])) if quant else Circuit(seed)
    budget = BUDGET[task]
    run = CascadeElites(domain, seed, arm, migration=256 if quant else 48)
    start, cpu = perf_counter_ns(), process_time_ns()
    run.run(budget)
    timing = dict(seed=seed, arm=arm, cpu_ns=process_time_ns()-cpu,
                  elapsed_ns=perf_counter_ns()-start)
    result = snapshot(run)
    if quant:
        # Supplemental comparison. Spend savings until the next proposal could
        # exceed the common cap on coordinates scored by the native oracle.
        proxy, train, guard = map(len, domain.data)
        full = train+guard
        cap = budget*(full+proxy)
        while run.visits[1]*proxy+run.visits[2]*full <= cap-full-proxy:
            run.step()
        result["quota"] = snapshot(run)
        result["quota"]["coordinates"] = run.visits[1]*proxy+run.visits[2]*full
        result["quota"]["cap"] = cap
        result["saved_coordinates"] = result["failures"][1]*full
        result["proxy_coordinates"] = budget*proxy
    # Freeze both winners before constructing any test data.
    for winner in [result, result["quota"]] if quant else [result]:
        g = winner["genome"]
        stages = cascade(domain, g)
        if not stages[-1]["ok"] or stages[2]["score"] != winner["score"]:
            raise ArithmeticError("invalid winner")
        winner["test"] = domain.test(g)
    if quant:
        result["energy"] = D*D*sum(x*x for x in weights(seed, "test"))
    cert = domain.certificate(result["genome"])
    if not quant and verify_certificate(cert) != result["test"]:
        raise ArithmeticError("certificate mismatch")
    result.update(seed=seed, arm=arm, config=digest(run.config), certificate=digest(cert))
    if arm == "elites":
        result["witness"] = cert
        if seed == 0:
            (out/f"{task}-events.jsonl").write_bytes(
                b"\n".join(run.events[:budget])+b"\n")
    return result, timing


def benchmark(task, out):
    rows, times = [], []
    for seed in SEEDS:
        # Rotate the order to balance first-run costs across arms.
        for k in range(len(ARMS)):
            arm = ARMS[(k+seed) % len(ARMS)]
            row, timing = trial(task, seed, arm, out)
            rows.append(row)
            times.append(timing)
        print(task, seed, "complete", flush=True)
    for key, array in ((task, rows), (task+"-timing", times)):
        (out/f"{key}.jsonl").write_bytes(b"".join(canonical(row)+b"\n" for row in array))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("task", choices=BUDGET)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    if os.environ.get("CUDA_VISIBLE_DEVICES") != "":
        raise SystemExit("requires CPU mode")
    args.out.mkdir(parents=True, exist_ok=True)
    benchmark(args.task, args.out)

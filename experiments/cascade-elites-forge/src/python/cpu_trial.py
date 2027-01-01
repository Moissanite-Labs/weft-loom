"""Additional CPU time comparison. The clock observes a deterministic stream."""
import argparse
import json
from pathlib import Path
from time import process_time_ns

from assess import ARMS, SEEDS, BUDGET, matched_null, require
from cascade_elites import CascadeElites
from cascade_elites.engine import canonical
from cascade_elites.circuit import Circuit
from cascade_elites.quant import Quant

CAP_NS = {"q3": 200_000_000, "q4": 200_000_000, "matmul": 900_000_000}


def trial(task, arm, seed, recorded=None):
    quant = task != "matmul"
    domain = Quant(seed, int(task[1])) if quant else Circuit(seed)
    run = CascadeElites(domain, seed, arm, migration=256 if quant else 48)
    cap = CAP_NS[task]
    if recorded is None:
        # The first proposal finishing late earns no credit.
        start = process_time_ns()
        elapsed = 0
        while True:
            head = run.head
            entry = run.winner
            run.step()
            end = process_time_ns()-start
            if end > cap:
                break
            elapsed = end
        n = len(run.events)-1
    else:
        n = recorded["proposals"]
        entry = run.run(n)
        head = run.head
        elapsed, end = recorded["last_ns"], recorded["next_ns"]
    require(entry is not None and 0 < elapsed <= cap < end, "invalid time window")
    result = dict(task=task, arm=arm, seed=seed, head=head, proposals=n,
                  genome=list(entry.genome), test=domain.test(entry.genome),
                  last_ns=elapsed, next_ns=end, cap_ns=cap)
    require(recorded is None or result == recorded, "time prefix replay failed")
    return result


def main(out, replay):
    previously = {}
    if replay:
        for line in replay.read_text().splitlines():
            r = json.loads(line)
            key = r["task"], r["arm"], r["seed"]
            require(key not in previously, "duplicate prefix")
            previously[key] = r
    rows, summary = [], {}
    for task in BUDGET:
        scores = {arm:[] for arm in ARMS}
        for seed in SEEDS:
            for arm in ARMS[seed%3:]+ARMS[:seed%3]:
                record = previously.pop((task,arm,seed)) if replay else None
                row = trial(task, arm, seed, record)
                rows.append(row)
                scores[arm].append(row["test"])
        summary[task] = dict(cap_ns=CAP_NS[task], totals={k:sum(v) for k,v in scores.items()})
        for other in ARMS[1:]:
            summary[task][other] = matched_null([x-y for x,y in zip(scores[other],scores["elites"])])
        print("Time comparison", task, summary[task], flush=True)
    require(not previously, "extra time record")
    (out/"cpu-prefixes.jsonl").write_bytes(b"".join(canonical(r)+b"\n" for r in rows))
    (out/"cpu-summary.json").write_text(json.dumps(summary, sort_keys=True, indent=2)+"\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("--replay", type=Path)
    args = parser.parse_args()
    main(args.out, args.replay)

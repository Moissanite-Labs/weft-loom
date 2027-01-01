"""Audit the evidence, compare matched losses and apply a paired null gate."""
from bisect import bisect_left
from fractions import Fraction
from hashlib import sha256
import json
from pathlib import Path
import sys

from benchmark import ARMS, SEEDS, BUDGET
from cascade_elites import cascade, CascadeElites
from cascade_elites.engine import canonical, digest
from cascade_elites.circuit import Circuit, verify_certificate
from cascade_elites.quant import D, Quant, weights


def require(ok, why):
    if not ok:
        raise ValueError(why)


def sign_sums(values):
    sums = [0]
    for v in values:
        sums = [x+s for s in sums for x in (v, -v)]
    return sums


def matched_null(deltas):
    """Exact one-sided paired randomisation tail, including equality and ties."""
    if not 1 <= len(deltas) <= 36 or any(type(v) is not int for v in deltas):
        raise ValueError("one to 36 integer differences required")
    n = len(deltas)//2
    right = sorted(sign_sums(deltas[n:]))
    observed = sum(deltas)
    count = sum(len(right)-bisect_left(right, observed-x) for x in sign_sums(deltas[:n]))
    p = Fraction(count, 2**len(deltas))
    return dict(wins=sum(x > 0 for x in deltas), ties=deltas.count(0),
                losses=sum(x < 0 for x in deltas), difference=observed,
                one_sided=str(p), passed=observed > 0 and p <= Fraction(1, 20))


def check_log(path, start, end, budget):
    head = start
    lines = path.read_bytes().splitlines()
    require(len(lines) == budget, "missing events")
    for i, line in enumerate(lines):
        event = json.loads(line)
        require(event["index"] == i and event["previous"] == head, "broken link")
        head = sha256(line).hexdigest()
    require(head == end, "unexpected chain head")


def read(path):
    rows = list(map(json.loads, path.read_text().splitlines()))
    table = {(r["arm"], r["seed"]): r for r in rows}
    require(len(rows) == len(table) and set(table) == {(a,s) for a in ARMS for s in SEEDS},
            "unpaired experiment")
    return table


def audit(task, folder, rows):
    quant = task.startswith("q")
    for seed in SEEDS:
        domain = Quant(seed, int(task[1])) if quant else Circuit(seed)
        for arm in ARMS:
            row = rows[arm, seed]
            cfg = CascadeElites(domain, seed, arm, migration=256 if quant else 48).config
            require(row["config"] == digest(cfg), "config digest")
            require(row["visits"][0] == BUDGET[task], "unequal proposals")
            cert = domain.certificate(tuple(row["genome"]))
            require(row["certificate"] == digest(cert), "certificate digest")
            if arm == "elites":
                require(canonical(cert) == canonical(row["witness"]), "witness")
                if not quant:
                    require(verify_certificate(row["witness"]) == row["test"], "gate count")
                if seed == 0:
                    check_log(folder/f"{task}-events.jsonl", row["config"], row["head"],
                              BUDGET[task])
            if quant:
                q = row["quota"]
                prefix, tr, gd = map(len, domain.data)
                require(row["energy"] == D*D*sum(x*x for x in weights(seed,"test")), "energy")
                used = q["visits"][1]*prefix+q["visits"][2]*(tr+gd)
                cap = BUDGET[task]*(prefix+tr+gd)
                require(used == q["coordinates"] and q["cap"] == cap
                        and 0 <= cap-used < prefix+tr+gd, "unequal coordinate allowance")
                require(row["saved_coordinates"] == row["failures"][1]*(tr+gd)
                        and row["proxy_coordinates"] == row["visits"][1]*prefix, "work")
            for result in ([row, q] if quant else [row]):
                v, f = result["visits"], result["failures"]
                require(v[1:] == [a-b for a,b in zip(v[:3], f[:3])] and f[0] == f[3] == 0,
                        "unaccounted rejection")
                g = tuple(result["genome"])
                trace = cascade(domain, g)
                require(trace[-1]["ok"] and trace[2]["score"] == result["score"]
                        and trace[2]["secondary"] == result["secondary"], "unverified score")
                require(domain.test(g) == result["test"], "test mismatch")


def analyse(task, rows, quota):
    data = {}
    for arm in ARMS:
        sample = [rows[arm, seed] for seed in SEEDS]
        if quota:
            sample = [r["quota"] for r in sample]
        data[arm] = dict(total=sum(r["test"] for r in sample),
                         minimum=min(r["test"] for r in sample),
                         proposals=sum(r["visits"][0] for r in sample),
                         failures=[sum(r["failures"][i] for r in sample) for i in range(4)],
                         min_niches=min(r["niches"] for r in sample),
                         max_niches=max(r["niches"] for r in sample),
                         min_per_island=min(min(r["occupied"]) for r in sample),
                         migrations=sum(r["moves"] for r in sample))
        if task == "matmul":
            data[arm]["at_177"] = sum(r["test"] == 177 for r in sample)
        elif quota:
            data[arm]["used"] = sum(r["coordinates"] for r in sample)
            data[arm]["cap"] = sum(r["cap"] for r in sample)
        else:
            data[arm]["energy"] = sum(r["energy"] for r in sample)
            data[arm]["saved"] = sum(r["saved_coordinates"] for r in sample)
            data[arm]["proxy"] = sum(r["proxy_coordinates"] for r in sample)
    for arm in ARMS[1:]:
        def loss(a, seed):
            row = rows[a, seed]
            return (row["quota"] if quota else row)["test"]
        data[arm]["comparison"] = matched_null([loss(arm, s)-loss("elites", s) for s in SEEDS])
    data["passed"] = all(data[a]["comparison"]["passed"] for a in ARMS[1:])
    return data


def main(folder):
    summary, timings = {}, {}
    for task, budget in BUDGET.items():
        rows = read(folder/f"{task}.jsonl")
        times = read(folder/f"{task}-timing.jsonl")
        audit(task, folder, rows)
        summary[task] = analyse(task, rows, False)
        if task.startswith("q"):
            summary[task+"_quota"] = analyse(task, rows, True)
        cpu = {a:sum(times[a,s]["cpu_ns"] for s in SEEDS) for a in ARMS}
        timings[task] = {a:dict(cpu_ns=cpu[a], proposals_per_cpu_second=
                           round(budget*len(SEEDS)*1e9/cpu[a], 2),
                           baseline_cpu_over_elites=round(cpu[a]/cpu["elites"], 5))
                         for a in ARMS}
    summary["all_primary_passed"] = all(summary[t]["passed"] for t in BUDGET)
    for key, value in (("summary",summary), ("timing",timings)):
        (folder/f"{key}.json").write_text(json.dumps(value, indent=2, sort_keys=True)+"\n")
    print("Paired gate:", summary["all_primary_passed"])


if __name__ == "__main__":
    main(Path(sys.argv[1]))

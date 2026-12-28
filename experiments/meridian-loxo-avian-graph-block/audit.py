"""Recompute denominators, timing summaries, byte counts and audit coverage."""
import csv
import json
import math
from pathlib import Path
import re
from statistics import median
import sys

root = Path(__file__).resolve().parent
folder = Path(sys.argv[1]) if len(sys.argv) == 2 else root / "results"


def require(ok, detail):
    if not ok:
        raise ValueError(detail)


def rows(name):
    with (folder / name).open() as f:
        return list(csv.DictReader(f))


def sweep():
    ms = rows("sweep.csv")
    require([int(m["length"]) for m in ms] == list(range(16,4097)), "coverage")
    total, running = 0, {}
    for row in ms:
        n = int(row["length"])
        trials = 8 if n & (n-1) == 0 else 1
        for key in ("trials","pointer","s5","boundary","cycle_flip","rejected","carry"):
            require(int(row[key]) == trials, (key,n))
        total += trials
        running[n] = total
    control = rows("reasoning.csv")
    require([int(r["end"]) for r in control] == [2**i for i in range(4,13)], "controls")
    for row in control:
        n = int(row["end"])
        w = 30/(n+29)
        require(math.isclose(float(row["first_weight"]), w), "odds")
        require(math.isclose(float(row["copy_positive_score"]), 2*w-1), "logit")
        require(int(row["copy_correct_of_2"]) == 1+(w>.5), "copy matched")
        require(int(row["bag_pair_max_correct"]) == 1, "collision")
        require(int(row["instances_cumulative"]) == running[n], "counts")
    print(len(ms),"lengths",total,"trials per task",total-running[16],"above training length")


def timings():
    times = rows("scaling.csv")
    require(len(times)==16, "benchmark coverage")
    missing = {(2**i,m) for i in range(6,14) for m in ("numpy","cpp")}
    for row in times:
        n, arm, reps = int(row["length"]),row["engine"],int(row["batch_calls"])
        missing.remove((n,arm))
        require((int(row["degree"]),int(row["d"])) == (4,32), "shape")
        if arm == "cpp":
            require(int(row["live_native_fwd_bytes"])==616*n+1800, "native bytes")
        require(int(row["dense_one_fp64_matrix_bytes"])==8*n*n,"dense bytes")
        for stage in ("fwd","bwd"):
            samples = json.loads(row["samples_"+stage+"_ns"])
            require(len(samples)==9 and min(samples)>0, "samples")
            t = median(samples)/reps
            require(float(row[stage+"_ns"]) == t, "sample median")
            require(round(1e9*n/t) == int(row[stage+"_tokens_s"]), "throughput")
    env = json.loads((folder/"runtime.json").read_text())["env"]
    require(env["CUDA_VISIBLE_DEVICES"]=="" and env["OMP_NUM_THREADS"]=="2"
            and env["PYTHONDONTWRITEBYTECODE"]=="1", "CPU environment")
    print("16 benchmark rows verified")


def checks():
    src = (root/"lean/Local42.lean").read_text()
    names = re.findall(r"^theorem (\w+)",src,re.M)
    replay = (folder/"lean.txt").read_text()
    require(names == re.findall(r"^'Local42\.(\w+)'",replay,re.M), "Lean audit coverage")
    require("fresh replay passed" in replay and "4.37.1" in replay, "Lean replay")
    lines = (folder/"tests.txt").read_text().splitlines()
    errors = [float(x) for s in lines if " central " in s for x in s.split()[-3:]]
    require(len(errors)==24 and all(0<=z<1e-6 for z in errors), "central differences")
    print(len(names), "theorems listed, worst tested derivative error",max(errors))


if __name__ == "__main__":
    sweep()
    timings()
    checks()

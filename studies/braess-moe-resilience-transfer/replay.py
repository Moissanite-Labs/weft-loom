#!/usr/bin/env -S python3 -I -B
"""Rebuild the seed endpoints and exact tests from CSV, independently of the simulator."""
import argparse
import csv
import hashlib
import json
import math
import subprocess
import sys
import tempfile
from collections import Counter
from fractions import Fraction as Q
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SIZES = dict(routing=268, outages=210, reserves=20, heads=72, thresholds=240,
             phase=2, drift=400, integral=45, pairs=16)


def demand(test, context):
    if not test:
        raise RuntimeError(context)


def read(folder, name):
    with (folder / (name+".csv")).open(encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f))
    demand(rows and all(None not in r and None not in r.values() for r in rows), name)
    return rows


def avg(a):
    return sum(a, Q(0))/len(a)


def recalculate(t):
    def route(rule, opened=1, game="wardrop", k="drop"):
        row, = [r for r in t["routing"] if r["game"] == game and r["case"] == "central"
                and r["rule"] == rule and int(r["open"]) == opened]
        return Q(row[k])

    def serving(rule, tier="full", k="served"):
        sub = [r for r in t["outages"] if r["rule"] == rule and r["tier"] == tier]
        demand(len(sub) == 21, "outage cells")
        return sum(Q(r[k])/(16 if r["nodes"] == "5" else 26) for r in sub)

    def errors(rule):
        a = [r["accept"] != r["stable"] for r in t["heads"] if r["rule"] == rule]
        demand(len(a) == 24, "head cells")
        return avg(a)

    def passes(rule, stream="noisy", predict=False):
        a = [r for r in t["drift"] if r["rule"] == rule and r["stream"] == stream and r["curvature"] == "0"]
        demand(len(a) == 20, "drift cells")
        if predict:
            return avg([8*Q(r["P"]) <= int(r["M"]) and 2*Q(r["P"]) <= int(r["D"]) for r in a])
        return avg([int(r["rate_ok"]) and int(r["band_ok"]) for r in a])

    def pi(rule):
        a = [int(r["passed"]) for r in t["integral"] if r["rule"] == rule and r["D"] == "0"]
        demand(len(a) == 5, "integral cells")
        return avg(a)

    return [
        (route("top1",k="p99"),route("top1",0,k="p99")),
        (route("top1"),route("top1",0)),
        (route("aux"),route("priced")),
        (route("hot"),route("priced")),
        (route("top1",1,"thermal"),route("top1",0,"thermal")),
        (serving("guided"),serving("uniform")),
        (serving("guided"),serving("naive")),
        (serving("shed","tight"),serving("guided","tight")),
        (serving("uniform",k="blackout"),serving("guided",k="blackout")),
        (errors("spectral"),errors("resistance")),
        (errors("frobenius"),errors("resistance")),
        (passes("hb","clean"),passes("hb","clean",True)),
        (passes("clip"),passes("hb")),
        (passes("adam"),passes("hb")),
        (passes("rms"),passes("hb")),
        (pi("midpoint"),pi("kick")),
    ]


def budgets(t):
    for r in t["routing"]:
        n, dropped = int(r["tokens"]), int(r["drops"])
        x,y,z = [int(r[k]) for k in ("x","y","z")]
        demand(n == dropped+int(r["served"]) and x+y+z == int(r["attempted"]) <= n, "token ledger")
        demand(Q(r["drop"]) == Q(dropped,n) and (r["open"] == "1" or z == 0), "admission")
        slots = [225,330,330,225,330] if r["game"] == "wardrop" else [330]*5
        demand(list(map(int,r["slots"].split())) == slots, "route slots")
        demand(all(0 <= u <= c for u,c in zip(map(int,r["used"].split()),slots,strict=True)), "occupied")
        demand(Q(r["loss"])*300 == Q(r["mean"])*(x+y+z), "delay units")
    budgets = {}
    for r in t["reserves"]:
        key = r["nodes"],r["tier"]
        amount = sum(map(int,r["capacity"].split()))
        demand(amount == int(r["total"]) == budgets.setdefault(key,amount), "cluster slots")
        demand(amount == sum(map(int,r["floor"].split()))+int(r["extra"]), "extra slots")
        demand(Q(r["pre_util"]) <= Q(2,3), "intact")
        for x,c in zip(map(Q,r["intact"].split()),map(int,r["capacity"].split()),strict=True):
            demand(math.ceil(abs(x))*100 < 67*c, "rounded occupancy")
    for r in t["outages"]:
        demand(int(r["budget"]) == budgets[r["nodes"],r["tier"]], "capacity ledger")
        demand((Q(r["served"]) == 0) == bool(int(r["blackout"])), "blackout")
    for r in t["heads"]:
        demand(Q(r["margin"]) == 1+Q(r["k"])*Q(r["R"]), "margin")
        demand((r["stable"] != r["accept"]) == bool(int(r["mistake"])), "classification")
    for name, metric in (("drift","offset"),("integral","amplitude")):
        for r in t[name]:
            success = float(r["peak"]) <= .125000001 and float(r[metric]) <= .500000001
            demand(success == bool(int(r["passed"])), "threshold")


def audit(folder):
    protocol = (ROOT / "PREREGISTRATION.json").read_bytes()
    demand(hashlib.sha256(protocol).hexdigest() == (ROOT / "PREREGISTRATION.sha256").read_text().split()[0],
           "preregistration")
    spec = json.loads(protocol)
    seeds = list(map(str,spec["seeds"]))
    family = list(spec["analysis"]["primary"])
    data = {name: read(folder,name) for name in SIZES}
    for name,n in SIZES.items():
        demand(Counter(r["seed"] for r in data[name]) == {s:n for s in seeds}, "coverage "+name)
    pairs = {h:[] for h in family}
    for seed in seeds:
        t = {k: [r for r in rows if r["seed"] == seed] for k, rows in data.items()}
        budgets(t)
        for h, pair, record in zip(family, recalculate(t), t["pairs"], strict=True):
            a,b = pair
            demand(record["id"] == h and [Q(record[k]) for k in ("left","right","diff")] ==
                   [a,b,a-b], "endpoint "+h)
            pairs[h].append(pair)
    summary = read(folder,"primary")
    demand([r["id"] for r in summary] == family and len(family) == 16, "Holm family")
    for r in summary:
        xy = pairs[r["id"]]
        a,b = map(avg,zip(*xy))
        demand([Q(r[k]) for k in ("left","right","delta")] == [a,b,a-b], "means")
        w,l,e = [sum((x>y)-(x<y) == k for x,y in xy) for k in (1,-1,0)]
        demand([int(r[k]) for k in ("positive","negative","ties")] == [w,l,e], "signs")
        # Count equally likely sign strings by repeated convolution.
        masses = [1]
        for _ in range(w+l):
            masses = [u+v for u,v in zip([0]+masses,masses+[0])]
        tail = sum(m for i,m in enumerate(masses) if abs(2*i-w-l) >= abs(w-l))
        demand(Q(tail,sum(masses)) == Q(r["p"]), "exact p")
    reject = 0
    adjusted = Q(0)
    for rank,r in enumerate(sorted(summary,key=lambda x:(Q(x["p"]),x["id"])),1):
        adjusted = min(1,max(adjusted,(17-rank)*Q(r["p"])))
        passed = adjusted <= Q(1,20)
        reject += passed
        outcome = "null" if not passed else "support" if int(r["positive"]) > int(r["negative"]) else "reverse"
        demand((rank,adjusted,passed,outcome) ==
               (int(r["rank"]),Q(r["holm"]),bool(int(r["reject"])),r["outcome"]), "adjustment")
    print("Recomputed 256 pairs and 16 exact tests. Holm rejections",reject)


def regenerate():
    flags = ["-I","-B"]
    if sys.flags.optimize:
        flags.append("-O")
    if "error" in sys.warnoptions:
        flags += ["-W","error"]
    with tempfile.TemporaryDirectory() as temp:
        dest = Path(temp)
        for script, args in (("verify_exact_oracle.py",[]),("study.py",["--out",temp])):
            p = subprocess.run([sys.executable,*flags,str(ROOT/script),*args],capture_output=True)
            demand(p.returncode == 0 and not p.stderr, (script,p.stderr))
            if not args:
                demand(p.stdout == (ROOT/"oracle_replay.txt").read_bytes(), "oracle transcript")
        audit(dest)
        for name in [*SIZES,"primary"]:
            filename = name+".csv"
            demand((dest/filename).read_bytes() == (ROOT/filename).read_bytes(), filename)
        print("Oracle and all CSV files match")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--audit",type=Path,help="audit an existing output directory")
    options = parser.parse_args()
    if options.audit:
        audit(options.audit)
    else:
        regenerate()

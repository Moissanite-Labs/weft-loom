"""Paired post-pause evaluation from a local native runner's JSON lines."""
from collections import defaultdict
from fractions import Fraction as F
import json
import math
from statistics import median
import sys


def evaluate(rows):
    records = defaultdict(dict)
    for row in rows:
        arm, uid = row["arm"], row["id"]
        if not all(isinstance(s, str) and s for s in (arm, uid, row["task"])):
            raise ValueError("missing record identity")
        if uid in records[arm]:
            raise ValueError("duplicate arm and sample")
        if any(type(row[k]) is not bool for k in ("pass", "fallback", "looped_out")):
            raise ValueError("expected boolean outcome")
        if not isinstance(row["answer"], str):
            raise ValueError("expected canonical answer")
        if not (math.isfinite(row["ms"]) and row["ms"] > 0 and
                type(row["kv_bytes"]) is int and row["kv_bytes"] >= 0):
            raise ValueError("invalid latency or memory")
        records[arm][uid] = row
    if "dense" not in records or len(records) < 2:
        raise ValueError("need dense reference and a candidate")
    base = records["dense"]
    report = {}
    for arm, data in records.items():
        if data.keys() != base.keys() or any(data[i]["task"] != base[i]["task"] for i in base):
            raise ValueError("unpaired tasks")
        report[arm] = {}
        for task in sorted(set(a["task"] for a in data.values())):
            ids = [i for i in base if base[i]["task"] == task]
            wins = sum(data[i]["pass"] and not base[i]["pass"] for i in ids)
            losses = sum(base[i]["pass"] and not data[i]["pass"] for i in ids)
            n = wins+losses
            # Two-sided exact sign test on discordant outcomes.
            tail = sum(math.comb(n, j) for j in range(min(wins, losses)+1))
            report[arm][task] = dict(
                n=len(ids), passed=sum(data[i]["pass"] for i in ids),
                wins=wins, losses=losses, paired_p=float(min(F(1), F(2*tail, 2**n))),
                same_answer=sum(data[i]["answer"] == base[i]["answer"] for i in ids),
                fallback=sum(data[i]["fallback"] for i in ids),
                looped_out=sum(data[i]["looped_out"] for i in ids),
                peak_kv_bytes=max(data[i]["kv_bytes"] for i in ids),
                median_ms=median(data[i]["ms"] for i in ids),
                median_speed_ratio=median(base[i]["ms"]/data[i]["ms"] for i in ids))
    return report


if __name__ == "__main__":
    with open(sys.argv[1], encoding="utf8") as f:
        print(json.dumps(evaluate(json.loads(line) for line in f), indent=2, allow_nan=False))


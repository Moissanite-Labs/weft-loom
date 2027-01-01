"""Regenerate all paired arms. Fail if either implementation differs at any row."""
import argparse
import csv
from fractions import Fraction as F
from hashlib import sha256
import json
import math
from pathlib import Path
import subprocess
import numpy as np
from braid import (A, B, C, D, DEPTH, GRID, BATCH, HOT, RANK, LENGTHS, NAMES,
                   generate, execute, error_bound)

SEEDS = tuple(range(10))


def label(mask):
    return "".join(ch for i, ch in enumerate("ABCD") if mask & (1 << i)) or "base"


def traffic(mask, case, visits, retries, guarded):
    """External traffic model in bytes for a batch of final queries.

    Assumes offline paired error envelopes. A second ledger charges
    additional reads at reference precision for online calibration.
    No measured latency enters either estimate.
    """
    n = len(case.x)
    hops = n//2 + 3
    rounds = hops.bit_length()-1+hops.bit_count() if mask & C else hops
    # Gather two indices, write one. Score the protected edges once.
    graph = n*(12*rounds+128)+256
    dense = 2*(128*64*2+5*4*64)
    kv = 4*16*n
    panels = sum(case.sizes[1:]) if mask & A else 2*(128*64*2)
    if mask & D:
        weights = (panels+2*2*4*64)*BATCH
        archive = 4*(HOT*16+(n-HOT)*RANK)*visits
    else:
        weights = (panels+2*5*4*64)*visits
        archive = kv*visits
    replay = retries*DEPTH*(dense+kv)
    checks = (16*BATCH if guarded and mask & (A | D) else 0)
    checks += 8*visits if mask & B else 0
    audit = 0
    if guarded:
        if mask & A:
            audit += dense*BATCH
        if mask & D:
            audit += 2*kv*BATCH
    total = graph + weights + archive + replay + checks
    # The quotient schedule keeps a panel across both phases of a pair.
    # Online probes supply exact phase inputs. On a retry these suffice
    # to replay the recurrence without rereading a matrix or prefix.
    # Include four int64 state reads and writes at each executed visit.
    pair_panels = (weights//BATCH)*(visits//2) if mask & D else weights
    paired = graph + pair_panels + archive + checks + audit + 64*(visits + retries*DEPTH)
    return dict(pair_bytes=paired, graph_bytes=graph, panel_bytes=weights, cache_bytes=archive,
                replay_bytes=replay, checks_bytes=checks, bytes=total, online_bytes=total+audit)


def counts(c, results, mask, guard):
    pred, dest, owner, visits, retry, obs, gap, tail, bound, eq, ek, bad = results[guard, mask].T
    ref, path = results[0, 0, :, :2].T
    if guard and (np.any(pred != ref) or np.any(dest != path) or np.any(owner != path%4)
                  or np.any(bad) or np.any(((gap <= 2*(tail+bound)) & (bound != 0)) != retry.astype(bool))
                  or np.any((visits < DEPTH) & (retry != 0))):
        raise ArithmeticError("invalid protected prediction")
    v, r = int(visits.sum()), int(retry.sum())
    return dict(queries=len(pred), flips=int(np.sum(pred != ref)),
                provisional_flips=int(np.sum(obs != ref)),
                wrong_exits=int(np.sum((visits < DEPTH) & (obs != ref))),
                early=int(np.sum(visits < DEPTH)), visits=v, retries=r,
                graph_errors=int(np.sum(dest != path)), wrong_owners=int(np.sum(owner != dest%4)),
                edge_errors=int(bad[0]), edges=len(c.x),
                **traffic(mask, c, v, r, guard))


def paired_clash(arr):
    # A and D alone preserve the top class. Neither route nor owner changes
    # in this comparison. The naive joint clock leaves with a wrong winner.
    ref = arr[0, 0, :, 0]
    joint = arr[0, A+B+D]
    hit = ((arr[0, A, :, 0] == ref) & (arr[0, D, :, 0] == ref) &
           (joint[:, 0] != ref) & (joint[:, 3] < DEPTH))
    return np.flatnonzero(hit)


def verify_bound(row):
    raw = dict(zip(NAMES, map(int, row), strict=True))
    b = GRID*error_bound(DEPTH, F(1, 2), raw["eps_q"], raw["eps_kv"])
    if b != raw["bound"]:
        raise ArithmeticError("bad rational guard")
    return raw


def native(binary, paths, expected):
    data = subprocess.run([binary, *paths], check=True, stdout=subprocess.PIPE).stdout
    rows = np.fromstring(data, dtype=np.int64, sep=" ").reshape(expected.shape)
    np.testing.assert_array_equal(rows, expected)


def write_csv(path, rows):
    with path.open("w", newline="") as out:
        w = csv.DictWriter(out, fieldnames=list(rows[0]), lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def audit(output, fixtures, binaries):
    output.mkdir(exist_ok=True)
    fixtures.mkdir(exist_ok=True)
    records, examples, traces = [], [], sha256()
    for seed in SEEDS:
        paths, ref = [], []
        for n in LENGTHS:
            c = generate(seed, n)
            paths.append(fixtures / f"{seed}-{n}.sfb")
            c.save(paths[-1])
            rows = execute(c)
            ref.append(rows)
            traces.update(rows.astype("<i8").tobytes())
            for idx in paired_clash(rows):
                trial = dict(seed=seed, length=n, query=int(idx))
                for m, g in ((0, 0), (A, 0), (D, 0), (A+B+D, 0), (A+B+D, 1)):
                    trial[label(m)+("_guard" if g else "")] = verify_bound(rows[g, m, idx])
                examples.append(trial)
            for mask in range(16):
                row = dict(mask=mask, arm=label(mask), seed=seed, length=n)
                for g, tag in enumerate(("naive", "guard")):
                    scores = counts(c, rows, mask, g)
                    row.update({tag+"_"+k: v for k, v in scores.items()})
                records.append(row)
        for binary in binaries:
            native(binary, paths, np.stack(ref))
    keys = list(records[0])[4:]
    summary = []
    for mask in range(16):
        arm = dict(mask=mask, arm=label(mask))
        for key in keys:
            arm[key] = sum(r[key] for r in records if r["mask"] == mask)
        summary.append(arm)
        for g in ("naive", "guard"):
            for kind in ("bytes", "online_bytes", "pair_bytes"):
                key = g+"_"+kind
                arm[key+"_speedup"] = str(F(summary[0][key], arm[key]))
    def price(m):
        return summary[m]["guard_pair_bytes"]
    # One factor per switch, independent of the order of addition. Each
    # lower bound is the worst of all eight matched pairs on this switch.
    edges = {label(bit): {label(m): F(price(m), price(m | bit))
                           for m in range(16) if not m & bit} for bit in (A, B, C, D)}
    factors = {k: min(v.values()) for k, v in edges.items()}
    floor = math.prod(factors.values())
    total = F(price(0), price(15))
    if min(factors.values()) <= 1 or floor > total:
        raise ArithmeticError("nonmultiplicative paired ledger")
    if not examples or not summary[5]["naive_graph_errors"] or not summary[12]["naive_wrong_owners"]:
        raise AssertionError("missing interference controls")
    report = dict(schema="siliforge.audit/1", seeds=SEEDS, lengths=LENGTHS,
                  queries_per_sequence=BATCH, visits=DEPTH, trace_sha256=traces.hexdigest(),
                  traffic_model="online paired probes, resident panels per quotient visit",
                  conditional_ratios={k: {m: str(r) for m, r in v.items()} for k, v in edges.items()},
                  worst_factors={k: str(v) for k, v in factors.items()},
                  product_floor=str(floor), speedup=str(total),
                  cold_replay_speedup=summary[15]["guard_online_bytes_speedup"],
                  cached_sensor_speedup=summary[15]["guard_bytes_speedup"],
                  paired_early_clashes=len(examples), witnesses=examples, matrix=summary)
    write_csv(output/"matrix.csv", summary)
    write_csv(output/"trials.csv", records)
    (output/"matrix.json").write_text(json.dumps(report, indent=2, sort_keys=True)+"\n")
    print("Paired early clashes", len(examples))
    print("Multipliers", *[float(f) for f in factors.values()], "floor", float(floor),
          "full", float(total), "cold replay", float(F(report["cold_replay_speedup"])))
    for row in summary:
        print(row["arm"], *(row[k] for k in ("naive_flips", "naive_graph_errors",
              "naive_wrong_owners", "guard_flips", "guard_early", "guard_retries")),
              round(float(F(row["guard_pair_bytes_speedup"])), 5))


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("output", type=Path)
    p.add_argument("fixtures", type=Path)
    p.add_argument("binaries", type=Path, nargs="+")
    args = p.parse_args()
    audit(args.output, args.fixtures, args.binaries)

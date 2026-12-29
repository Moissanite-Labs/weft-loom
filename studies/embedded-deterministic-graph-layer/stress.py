"""Exploratory checks specified after the primary result. No inferential tests."""
from concurrent.futures import ThreadPoolExecutor
from math import sumprod as dot
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
from verify_exact_oracle import check_lock
from arms import fit_heads, finish, require
from sequence import train, first, second, digest
from data import SEEDS, generate, sign, Packet, ASK, POS, EMPTY
from graph import solve


def closed_decoy(item):
    # Remove the extra inconsistent chord or repair the missing edge.
    # Keep the statistical target and the same measured query.
    rows = [item.packet.raw[i:i+3] for i in range(3, len(item.packet.raw), 3)]
    k = item.depth
    if item.kind == "partial":
        from data import OPEN
        rows = [row[:2]+bytes([POS]) if row[2] == OPEN else row for row in rows]
    else:
        # The generator defines a simple directed chain followed by a chord
        # before shuffling. Reconstruct only chain links using the outdegree.
        start = item.packet.raw[0]
        if item.kind == "parallel":
            rows.remove(next(row for row in rows if row[0] == start))
        elif item.kind == "triangle":
            links = [row for row in rows if row[0] == start]
            rows.remove(next(row for row in links if
                             sum(z[1] == row[1] for z in rows) == 2))
        else:
            keep = {start}
            for _ in range(k):
                keep.update([v for u, v, _ in rows if u in keep])
            rows = [row for row in rows if row[0] in keep]
    require(len(rows) == k, "closed decoy length")
    return Packet(item.packet.raw[:3]+b"".join(rows), (item.packet.cues[0],)+(EMPTY,)*k)


def stress(seed):
    check_lock()
    training = sum(generate(seed, 0).values(), [])
    # Preserve the original order for the independent moment estimator.
    data = training[:]
    w, early, _, _ = train(seed, data, generate(seed, 1)["C"])
    fitting = sum(generate(seed, 2).values(), [])
    head = fit_heads(w, early, fitting)["dense"]
    rows = generate(seed, 3)
    query_axis = [sum(z.t*z.packet.cues[0][j] for z in training if z.t) for j in range(4)]
    edge_axis = [sum(e*v[j] for z in training if z.kind == "C"
                     for e, v in zip(z.edges, z.packet.cues[1:])) for j in range(4)]

    def model(pkt):
        inputs = first(w, pkt)
        ans = solve(pkt, inputs[1])
        plain = second(w, pkt, inputs)
        dense = finish("dense", plain, 1, False, dot(head, plain[2]), False)
        if not ans.ok:
            return dense, dense, ans, plain, plain
        routed = second(w, pkt, inputs, route=ans.value)
        full = finish("split", routed, ans.value, True, dot(head, routed[2]), False)
        return dense, full, ans, plain, routed

    out = {}
    def count(name, yes):
        out[name] = out.get(name, 0) + int(yes)

    for z in rows["C"]:
        pkt = z.packet
        _, full, ans, plain, routed = model(pkt)
        require(ans.ok and pkt.raw[2] == ASK, "tree")
        g = ans.value
        # A sign on all values commutes with bias-free attention and odd feedforward maps.
        # The constant, quadratic and confidence coordinates are even.
        a, t, v = plain
        new = (g*a, g*t, [1.] + [g*x for x in v[1:9]] + v[9:])
        moved = finish("split", new, g, True, dot(head, new[2]), False)
        count("commuted_equal", full == moved)
        count("second_head_odd", routed[1] == g*t)
        count("product", sign(g*t) == z.y)
        count("full", sign(full) == z.y)
        count("oracle_route_product", sign(z.route*t) == z.y)
        inferred = [sign(dot(v, edge_axis)) for v in pkt.cues[1:]]
        rule = solve(pkt, inferred).value
        count("linear_product", rule*sign(dot(pkt.cues[0], query_axis)) == z.y)
        # Negating a cue and its latent noise defines a paired intervention.
        start = pkt.raw[0]
        j = next(i for i in range(1, len(pkt.cues)) if pkt.raw[3*i] == start)
        for key, index in (("edge", j), ("query", 0)):
            changed = list(pkt.cues)
            changed[index] = tuple(-a for a in changed[index])
            _, other, alt, _, _ = model(Packet(pkt.raw, tuple(changed)))
            count(key+"_flip", sign(full) != sign(other))
            count(key+"_route_flip", ans.value != alt.value)
            count(key+"_correct_pair", sign(full) == z.y and sign(other) == -z.y)
    for z in rows["B"]:
        base, _, _, _, _ = model(z.packet)
        candidate = solve(z.packet, certify=False).value
        count("unit_add_only", sign(base+candidate) == z.y)
        count("zero_on_missing", sign(base) == z.y)
    for z in rows["D"]:
        dense, value, ans, _, _ = model(closed_decoy(z))
        count("consistent_fires", ans.ok)
        count("consistent_dense", sign(dense) == z.y)
        count("consistent_split", sign(value) == z.y)
        _, _, invalid, _, _ = model(z.packet)
        count("classified_correctly", invalid.reason == ("syntax" if z.kind == "partial" else "conflict"))
    return dict(seed=seed, bank=digest(w), counts=out)


def worker(seed):
    flags = ["-I", "-B"] + ["-O"]*sys.flags.optimize
    if "error" in sys.warnoptions:
        flags.extend(["-W", "error"])
    res = subprocess.run([sys.executable, *flags, str(Path(__file__).resolve()), "--seed", str(seed)],
                         capture_output=True)
    require(res.returncode == 0 and not res.stderr, res.stderr.decode())
    return json.loads(res.stdout)


def main():
    check_lock()
    if len(sys.argv) == 3 and sys.argv[1] == "--seed":
        print(json.dumps(stress(int(sys.argv[2]))))
        return
    require(sys.argv[1:] in ([], ["--record"]), "mode")
    with ThreadPoolExecutor(max_workers=8) as pool:
        trials = list(pool.map(worker, SEEDS))
    ref = json.loads((ROOT/"results.json").read_bytes())
    for trial, run in zip(trials, ref["seeds"], strict=True):
        require(trial["seed"] == run["seed"] and trial["bank"] == run["full"], "bank")
        require(trial["counts"]["full"] == run["suites"]["C"]["flops"]["split"]["hits"], "C")
        require(trial["counts"]["classified_correctly"] == 64, "D reason")
    totals = {k: sum(t["counts"][k] for t in trials) for k in trials[0]["counts"]}
    doc = dict(status="Exploratory, after registration and primary scoring", totals=totals, trials=trials)
    expected = (json.dumps(doc, sort_keys=True, indent=2)+"\n").encode()
    path = ROOT/"stress.json"
    if sys.argv[1:] and not path.exists():
        path.write_bytes(expected)
    require(expected == path.read_bytes(), "stress mismatch")
    print(json.dumps(totals, sort_keys=True))


if __name__ == "__main__":
    main()

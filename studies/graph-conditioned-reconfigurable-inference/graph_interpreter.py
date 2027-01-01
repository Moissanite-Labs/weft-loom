"""Small typed straight-line language. Edges consume all their premises."""
from dataclasses import dataclass, asdict
from hashlib import sha256
import json


def require(test, message):
    if not test:
        raise ValueError(message)


def encode(obj):
    return json.dumps(obj, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def digest(obj):
    return sha256(encode(obj)).hexdigest()


def shear(i, sign):
    return tuple(tuple(int(r == c) + sign * int((r, c) == (i+1, i))
                       for c in range(4)) for r in range(4))


# Each scalar unit computes the maximum of two linear forms.
SCALAR = ((1, 1, 1, 1), (1, -1, 1, -1), (2, 1, 2, 1), (-1, 1, 0, 0))
BANK = (SCALAR, (shear(0, 1), shear(1, 1), shear(2, 1), shear(2, -1)))
bank_sha256 = digest(BANK)


def verify_bank(bank, expected):
    actual = digest(bank)
    require(actual == expected, "bank hash mismatch")
    return actual


# Ports have a semantic type as well as a shape. A bool is not an integer.
WIDTH = {"Z": 0, "Class": 0, "Slot": 0, "Lane": 0, "Vec": 4, "Sensors": 8,
         "Tape": 7}
SIG = {"unit": (("Z", "Z", "Class"), "Z"),
       "reduce": (("Tape", "Slot", "Class"), "Tape"),
       "block": (("Vec", "Class"), "Vec"),
       "read": (("Sensors", "Lane"), "Z")}


def check_port(t, v):
    require(t in WIDTH, "unknown type")
    if WIDTH[t]:
        require(type(v) is tuple and len(v) == WIDTH[t] and
                all(type(x) is int for x in v), "bad port shape")
    else:
        require(type(v) is int, "bad scalar type")
        if t != "Z":
            require(0 <= v < {"Class": 4, "Slot": 6, "Lane": 8}[t], "port range")


@dataclass(frozen=True)
class Edge:
    dst: str
    name: str
    src: tuple


def validate(inputs, edges, goal):
    env = {}
    for label, (t, v) in inputs.items():
        check_port(t, v)
        env[label] = t
    for e in edges:
        require(e.name in SIG and e.dst not in env, "operator or duplicate write")
        types, out = SIG[e.name]
        require(all(s in env for s in e.src), "cycle or missing premise")
        require(tuple(env[s] for s in e.src) == types, "type mismatch")
        env[e.dst] = out
    require(goal in env, "unbound goal")


def scalar(bank, x, y, k):
    a, b, c, d = bank[0][k]
    return max(a*x + b*y, c*x + d*y)


def primitive(name, args, bank):
    """Count integer additions and multiplications. Comparisons are separate."""
    if name == "unit":
        return scalar(bank, *args), 6, 1
    if name == "reduce":
        tape, i, k = args
        z = scalar(bank, tape[i], tape[i+1], k)
        return tape[:i] + (z,) + tape[i+2:] + (0,), 6, 1
    if name == "read":
        return args[0][args[1]], 0, 0
    require(name == "block", "unknown primitive")
    vec, k = args
    out = []
    for a, b, c, d in bank[1][k]:
        x, y, z, w = vec
        out.append(max(0, a*x + b*y + c*z + d*w))
    return tuple(out), 28, 4


def execute(inputs, edges, goal, budget=6, bank=BANK):
    validate(inputs, edges, goal)
    require(type(budget) is int and 0 <= budget <= 6, "bad budget")
    values = {s: v for s, (_, v) in inputs.items()}
    graph = [asdict(e) for e in edges]
    calls = []
    for e in edges[:budget]:
        args = tuple(values[s] for s in e.src)
        y, work, comps = primitive(e.name, args, bank)
        check_port(SIG[e.name][1], y)
        values[e.dst] = y
        calls.append((args, y, work, comps))
    return dict(inputs=inputs, graph=graph, goal=goal, calls=calls,
                output=values.get(goal), complete=len(edges) <= budget,
                graph_bytes=len(encode((graph, goal))),
                state_bytes=len(encode(values)))


def guarded(state, rank, step, bound):
    """A natural-valued variant strictly decreases. Only rank zero can return."""
    require(type(bound) is int and bound >= 0, "invalid fuel")
    before = rank(state)
    require(type(before) is int and 0 <= before <= bound, "fuel exhausted")
    history = [before]
    while before:
        state = step(state)
        after = rank(state)
        require(type(after) is int and 0 <= after < before, "non-halting step")
        before = after
        history.append(after)
    return state, history


def term(values, plan, tape=False, budget=6):
    """A reduction plan lists a live gap and a unit. Tape links never change."""
    require(len(values) == len(plan)+1 <= 7, "term size")
    inputs = {"x"+str(i): ("Z", v) for i, v in enumerate(values)}
    refs = list(inputs)
    if tape:
        inputs = {"t": ("Tape", tuple(values) + (0,)*(7-len(values)))}
    goal = "t" if tape else refs[0]
    edges = []
    for j, (gap, k) in enumerate(plan):
        check_port("Slot", gap)
        require(gap + 1 < len(refs), "inactive premise")
        op, pos, dst = "u"+str(j), "p"+str(j), "z"+str(j)
        inputs[op] = ("Class", k)
        if tape:
            inputs[pos] = ("Slot", gap)
            edges.append(Edge(dst, "reduce", (goal, pos, op)))
        else:
            edges.append(Edge(dst, "unit", (refs[gap], refs[gap+1], op)))
        refs[gap:gap+2] = [dst]
        goal = dst
    log = execute(inputs, edges, goal, budget)
    log["answer"] = (log["output"][0] if tape and log["complete"] else log["output"])
    return log


def blocks(x, classes, budget=6):
    data, edges, last = {"v": ("Vec", x)}, [], "v"
    for j, k in enumerate(classes):
        op, dst = "u"+str(j), "z"+str(j)
        data[op] = ("Class", k)
        edges.append(Edge(dst, "block", (last, op)))
        last = dst
    log = execute(data, edges, last, budget)
    log["answer"] = log["output"]
    return log


def sense(a, b, sensors, selector, budget=6):
    """Only the cue reaches the selector. A read commits to a single lane."""
    require(budget >= 2, "two steps needed")
    phases = []
    def step(phase):
        if phase == 0:
            phases.append(term((a, b), [(0, 0)]))
        else:
            lane = selector(phases[0]["answer"])
            data = {"s": ("Sensors", sensors), "i": ("Lane", lane)}
            phases.append(execute(data, [Edge("y", "read", ("s", "i"))], "y"))
        return phase + 1
    _, history = guarded(0, lambda s: 2-s, step, 2)
    return dict(phases=phases, variant=history, answer=phases[-1]["output"],
                graph_bytes=sum(p["graph_bytes"] for p in phases),
                state_bytes=max(p["state_bytes"] for p in phases),
                calls=[c for p in phases for c in p["calls"]], complete=True)


def closure(facts, rules):
    """Least closed set of a finite Horn theory and a constructive proof log."""
    known = set(facts)
    proof = []
    while True:
        for i, (src, dst) in enumerate(rules):
            if dst not in known and all(x in known for x in src):
                known.add(dst)
                proof.append(i)
                break
        else:
            return sorted(known), proof


def check_closure(facts, rules, goal, cert, possible):
    closed, proof = cert
    derived = set(facts)
    for i in proof:
        require(type(i) is int and 0 <= i < len(rules), "rule index")
        src, dst = rules[i]
        require(set(src) <= derived and dst not in derived, "invalid deduction")
        derived.add(dst)
    require(sorted(derived) == closed, "invented facts")
    require(all(not set(src) <= derived or dst in derived for src, dst in rules),
            "unsaturated certificate")
    require((goal in derived) == possible, "invalid goal claim")
    return True

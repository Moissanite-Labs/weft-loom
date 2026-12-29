"""Eight predictors, two inference budgets and a small graph diagnostic."""
from math import exp, tanh, sumprod as dot
from random import Random
from data import ASK, sign
from graph import solve
from sequence import first, second, ridge

ARMS = ("dense", "graph", "add", "gate", "hidden", "blind", "split", "frozen")
PANELS = ("flops", "work")
PARAMS = 480


def require(test, msg):
    if not test:
        raise ValueError(msg)


def dense_cost(n):
    # Byte sums, blocks, edge head, query bias, pooling, heads, products,
    # ridge and the five final scalar operations.
    f = 12*n + 2*n*(263 + 20*n) + 13*(n-1) + 4 + 4*n + 2*(n-1) + 16 + 8 + 37 + 5
    # Input gathers, two attention maxima and table reads per block,
    # threshold events and one decision.
    u = 4*n + 2*n*((n-1)+2) + (n-1) + 2
    return f, u


def gate_features(z, pkt):
    return [1. if pkt.raw[2] == ASK else -1.] + z[1:]


def fit_heads(w, earlier, training):
    normal, gate, hidden, early = [], [], [], []
    for item in training:
        pkt = item.packet
        inputs = first(w, pkt)
        cert = solve(pkt, inputs[1])
        raw = solve(pkt, certify=False)
        m, _, z = second(w, pkt, inputs)
        normal.append((z, item.y-m))
        gate.append((gate_features(z, pkt), 2*raw.value*(item.y-m)-1))
        a, _, b = second(w, pkt, inputs, inject=cert.value) if cert.ok else (m, 0, z)
        hidden.append((b, item.y-a))
        a, _, b = second(earlier, pkt, first(earlier, pkt))
        early.append((b, item.y-a))
    common = ridge(normal)
    return dict.fromkeys(ARMS, common) | {"gate": ridge(gate), "hidden": ridge(hidden),
                                         "frozen": ridge(early)}


def summary(pkt, raw):
    # All four real query coordinates plus three graph channels.
    return pkt.cues[0] + (float(raw.value), 1. if raw.distance >= 0 else -1.,
                          1. if pkt.raw[2] == ASK else -1.)


def centroids(training, seed):
    # The solver uses no sequence network. Numeric votes calibrate its result.
    xs = [(summary(z.packet, solve(z.packet, certify=False)), z.y) for z in training]
    centers = Random(seed+885).sample(xs, 60)
    for _ in range(6):
        clusters = [[] for _ in centers]
        for x, y in xs:
            d = [sum((a-b)**2 for a, b in zip(x, u)) for u, _ in centers]
            clusters[d.index(min(d))].append(x + (y,))
        for j, group in enumerate(clusters):
            if group:
                means = [sum(row)/len(row) for row in zip(*group)]
                centers[j] = (tuple(means[:-1]), means[-1])
    return centers


def partition(cost, top):
    # A vote can spend any integer in [top-7,top].
    count = (cost+top-1)//top
    short, remainder = divmod(count*top-cost, count)
    require(short + bool(remainder) <= 7, "small budget")
    return count, short, remainder


def kernel(x, graph, centers, target, work_panel, structural):
    # Each vote uses a different subset of rescaled coordinates.
    # Seven subtracts and squares, six adds, 0..7 scales, exp,
    # weight multiply and two additions. Two indexed lookups per vote.
    fixed = graph.work + 4
    amount = target - 2 - (fixed if work_panel else 0)
    count, short, r = partition(amount, 31 + 2*work_panel)
    scale = numerator = 0.
    for i in range(count):
        center, vote = centers[i % 60]
        factors = METRICS[i // 60]
        size = 7 - short - (i < r)
        terms = []
        for j, (u, v) in enumerate(zip(x, center)):
            d = u-v
            terms.append(d*d*factors[j] if j < size else d*d)
        k = exp(-sum(terms))
        numerator += k*vote
        scale += k
    # Unary sign changes are sign-bit operations.
    anchor = graph.value if structural else (.25 if graph.value > 0 else -.25)
    logit = numerator/scale + anchor
    logic = fixed + 2*count
    return logit, (2 + count*(31-short)-r, logic), count


# Public, fixed bandwidth schedule. The sign bit is folded into kernel evaluation.
METRICS = [tuple((.25, .5, .75, 1.25, 1.5)[(i*(2*j+1)+j+i//(j+1)) % 5]
                 for j in range(7)) for i in range(256)]


def read(weights, z, spare):
    acc = dot(weights, z)
    if not spare:
        return acc, 0, 0
    # Secondary panel averages the full read and cyclic submodels.
    # Dot, accumulator, optional scale, one mask lookup, one final division.
    n, short, r = partition(spare-1, 40)
    extra = 1
    for i in range(n):
        cost = 40 - short - (i < r)
        d = (cost-1)//2
        start = (7*i) % 19
        cols = MASKS[start][:d]
        y = dot([weights[j] for j in cols], [z[j] for j in cols])
        acc += y if cost % 2 else SCALES[d]*y
        extra += 2*d + (cost % 2 == 0)
    return acc/(n+1), n, extra


MASKS = [tuple((i+5*j) % 19 for j in range(19)) for i in range(19)]
SCALES = [19./j if j else 0. for j in range(20)]


def finish(name, features, value, active, correction, structural):
    m, t, _ = features
    if name == "gate":
        return m + value*(.5*(1.+tanh(correction)))
    if name == "add":
        return (m+value) + .65*tanh(m+correction)
    anchor = (value if structural else t) if active and name in ("split", "blind", "frozen") else m
    return anchor + .65*tanh(1.25*(m+correction))


def evaluate(pkt, w, earlier, heads, centers):
    n = len(pkt.cues)
    structural = pkt.raw[2] != ASK
    f, base = dense_cost(n)
    cap = f + base + 130*n + 512
    inputs = first(w, pkt)
    old = first(earlier, pkt)
    raw = solve(pkt, certify=False)
    blind = solve(pkt, inputs[1], False)
    checked = solve(pkt, inputs[1])
    frozen = solve(pkt, old[1])
    plain = second(w, pkt, inputs)
    mixed = second(w, pkt, inputs, inject=checked.value) if checked.ok else plain
    routed = second(w, pkt, inputs, route=-1) if not structural else plain
    old_route = frozen.value if frozen.ok and not structural else 1
    prior = second(earlier, pkt, old, route=old_route)
    graphs = dict(add=raw, gate=raw, hidden=checked, blind=blind, split=checked, frozen=frozen)
    scores, costs = {}, {}
    for panel in PANELS:
        work_panel = panel == "work"
        target = cap if work_panel else f
        values, fees = {}, {}
        for name in ARMS:
            if name == "graph":
                values[name], fees[name], _ = kernel(summary(pkt, raw), raw, centers,
                                                      target, work_panel, structural)
                continue
            result = graphs.get(name)
            active = result is not None and (result.ok or name in ("add", "gate", "blind"))
            value = result.value if result else 1
            branch = active and value < 0 and not structural
            features = plain
            if name == "frozen":
                features = prior
            elif name == "hidden":
                features = mixed
            elif name in ("split", "blind") and branch:
                features = routed
            z = features[2]
            if name == "gate":
                z = gate_features(z, pkt)
            extra = (result.work+2 if result else 0) + (name == "gate")
            if name in ("split", "blind", "frozen") and branch:
                extra += 4*n
            if name == "hidden" and active:
                extra += 4
            spare = cap-f-base-extra if work_panel else 0
            c, reads, arithmetic = read(heads[name], z, spare)
            values[name] = finish(name, features, value, active, c, structural)
            fees[name] = (f+arithmetic, base+extra+reads)
        for cost in fees.values():
            require((sum(cost) if work_panel else cost[0]) == target, "budget")
        scores[panel], costs[panel] = values, fees
    controls = dict(literal=raw.value,
                    bypass=sign(plain[1])*inputs[1][0],
                    no_extraction=sign(plain[1])*raw.value,
                    no_readout=checked.value, no_graph=sign(plain[1]))
    return scores, costs, checked, inputs, controls, raw, frozen

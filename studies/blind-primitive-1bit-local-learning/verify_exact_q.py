"""Independent arithmetic oracle. Only the final observations cross the boundary."""
from fractions import Fraction as F
from itertools import product
import json
from pathlib import Path

SIGNS = (-1, 1)
UNIT = 1 << 24


def require(condition, reason):
    if not condition:
        raise ArithmeticError(reason)


def sgn(a):
    return 1 if a >= 0 else -1


def sat(x):
    return max(-1, min(x, 1))


def nearest(x, width):
    # A definition by minimization, including the upward tie break.
    den = (1 << width)-1
    return min((F(i, den) for i in range(-den, den+1, 2)),
               key=lambda z: (abs(x-z), -z))


def scalar_audit():
    tests = 0
    for t, o, x, h, b in product(SIGNS, repeat=5):
        for e in range(-9, 2):
            eta = F(2)**e
            dw = eta/4 * sat(F(b*(t-o)*x, 4))
            dv = eta/4 * sat((t-o)*h)
            require(dw == (eta*b*t*x/8 if o != t else 0), "hidden reduction")
            require(dv == (eta*t*h/4 if o != t else 0), "readout reduction")
            # If a phase is held fixed the first rule uses these two increments.
            for z in [dw, dv, eta*x*h/4, eta*h*t/4]:
                require(-1 <= z < 1, "direct binary movement")
                for p in SIGNS:
                    require(nearest(sat(p+z), 1) == p, "binary projection")
                for k in range(-32, 33):
                    w = F(k, 32)
                    u = sat(w+z)
                    require((u == w) == (z == 0 or w == sgn(z)), "fixed set")
                    require(1-sgn(z)*u == max(0, 1-sgn(z)*w-abs(z)), "gap recursion")
                    tests += 1
    for width in (1, 2, 4):
        den = (1 << width)-1
        levels = [F(i, den) for i in range(-den, den+1, 2)]
        for k in range(-17, 18):
            z = F(k, 16*den)
            unchanged = all(nearest(sat(v+z), width) == v for v in levels)
            require(unchanged == (F(-1, den) <= z < F(1, den)), "sharp grid cell")
    # At the half-step boundary the two possible starting signs differ.
    for direction, size, count in product(SIGNS, [F(1, 16), F(1, 8)], range(34)):
        w = -direction
        for _ in range(count):
            w = sat(w+direction*size)
        require((sgn(w) == direction) == (count*size > 1 or
                (direction == 1 and count*size == 1)), "crossing time")
    return tests


def obstruction():
    xs = [[a]+[1]*9 for a in SIGNS]
    w = [F(1, 4)] + [F(1, 32)]*4 + [F(1, 4)]*4 + [F(-1, 4)]
    v = [F(1, 4)]*13

    def inputs(weights):
        return [sum(sgn(a)*b for a, b in zip(weights, x)) for x in xs]

    def classify(weights, readout):
        return [sgn(sum(sgn(a)*sgn(field) for a in readout[:12])+sgn(readout[-1]))
                for field in inputs(weights)]

    require(inputs(w) == [6, 8] and classify(w, v) == [1, 1], "witness setup")
    require(all(abs(F(field, 4)) > 1 for field in inputs(w)), "not saturated")
    # Exhaust all possible numbers of positive readout weights and both biases.
    for pos, bias in product(range(13), SIGNS):
        pred = classify(w, [1]*pos+[-1]*(12-pos)+[bias])
        require(sum(a == b for a, b in zip(pred, SIGNS)) == 1, "collision bound")
    fixed = [sat(a-F(c, 16)) for a, c in zip(w, xs[0])]
    out = [sat(a-F(1, 8)) for a in v]
    require(inputs(fixed) == [-2, 0] and classify(fixed, out) == [-1, 1], "restoration")
    require([k for k in range(10) if sgn(6-2*k) != sgn(8-2*k)] == [4], "crossings")
    # A second, opposed input can disturb an already correct decision.
    # Both samples below have the same label but nine opposite non-bias inputs.
    # The output bias is held positive. A mistake can flip all readout signs.
    strong = [F(1, 2)]*10
    negative, positive = [-1]*9+[1], [1]*10
    h = lambda w, x: sgn(sum(sgn(d)*e for d, e in zip(w, x)))
    old = [F(1, 16)]*12+[F(1, 4)]
    new = [v-F(1, 8) for v in old[:12]]+[old[-1]+F(1, 8)]
    after = [a+F(c, 16) for a, c in zip(strong, negative)]
    pred = lambda w, v, x: sgn(sum(sgn(a)*h(w, x) for a in v[:-1])+sgn(v[-1]))
    require([pred(strong, old, z) for z in (positive, negative)] == [1, -1] and
            [pred(after, new, z) for z in (positive, negative)] == [-1, 1], "interference")


# The rest regenerates binary problems from seed numbers alone. The network
# runs on sign bits packed into Python integers and scaled integer registers.
def sequence(start):
    mask = (1 << 64)-1
    counter = 1
    while True:
        x = (start+counter*11400714819323198485) & mask
        x = ((x ^ (x >> 30))*13787848793156543929) & mask
        x = ((x ^ (x >> 27))*10723151780598845931) & mask
        yield x ^ (x >> 31)
        counter += 1


def generator(seed, channel):
    return sequence(next(sequence(seed*2**32+channel)))


def shuffle(r, xs):
    for end in reversed(range(1, len(xs))):
        j = next(r) % (end+1)
        xs[j], xs[end] = xs[end], xs[j]


def problem(seed):
    r = generator(seed, 0)
    coords = list(range(9))
    shuffle(r, coords)
    sense = [(next(r) & 1) for _ in range(10)]
    ids = list(range(256))
    shuffle(r, ids)
    cases = []
    for rep in ids:
        label = sgn(2*sum((rep >> coords[j] & 1) == sense[j] for j in range(5))-5)
        cases.extend([(512+rep, label), (1023-rep, -label)])
    train, test = cases[:256], cases[256:]
    require(len({x for x, _ in cases}) == 512, "duplicate binary vector")
    require(not sum(y for _, y in train) and not sum(y for _, y in test), "label balance")
    shuffle(r, test)
    order = []
    for _ in range(3):
        shuffle(r, train)
        order.extend(train)
    init = generator(seed, 30)
    weights = [(next(init) >> 40)-UNIT//2 for _ in range(133)]
    feedback = [1-2*(next(init) & 1) for _ in range(12)]
    return weights, feedback, order, test


def pack(xs):
    return sum((v >= 0) << i for i, v in enumerate(xs))


def signals(bits, x):
    fields = [10-2*(x ^ r).bit_count() for r in bits[:12]]
    active = 4096+pack(fields)
    return fields, active, sgn(13-2*(bits[12] ^ active).bit_count())


def trial(problem_data, first, exponent):
    weights, feedback, order, test = problem_data
    layers = [weights[i:i+10] for i in range(0, 120, 10)]+[weights[120:]]
    bits = list(map(pack, layers))
    vstep = 1 << (22+exponent)
    changes = 0
    for x, target in order:
        fields, active, guess = signals(bits, x)
        if first:
            lifted = [z+(target-guess)*(1 if bits[12] >> j & 1 else -1)
                      for j, z in enumerate(fields)]
            active = pack(lifted)+4096
            amounts = [sgn(z)*vstep for z in lifted]
        elif guess != target:
            amounts = [target*r*(vstep//2) for r in feedback]
        else:
            continue
        for j, amount in enumerate(amounts+[target*vstep]):
            mask = x if j < 12 else active
            row = layers[j]
            word = 0
            for k, a in enumerate(row):
                b = a+amount if (mask >> k) & 1 else a-amount
                row[k] = UNIT if b > UNIT else -UNIT if b < -UNIT else b
                word |= (b >= 0) << k
            changes += (word ^ bits[j]).bit_count()
            bits[j] = word
    return sum(signals(bits, x)[2] == y for x, y in test), changes


def replay(path):
    data = json.loads(path.read_text())
    count = 0
    for panel in [data, data["confirmation"]]:
        for i, seed in enumerate(panel["test_seeds"]):
            fixture = problem(seed)
            for tag in ("first", "third"):
                e = panel["calibration"][tag]["e"]["Q1"]
                actual = trial(fixture, tag == "first", e)
                expected = (panel["hits"][tag]["Q1"][i], panel["diagnostics"][tag]["Q1"][i][1])
                require(actual == expected, (seed, tag, actual, expected))
                count += 1
    return count


def verify(path):
    n = scalar_audit()
    obstruction()
    runs = replay(path)
    require(runs == 176, "missing binary trajectories")
    return f"Exact checks passed for {n} scalar transitions and {runs} binary trajectories."


if __name__ == "__main__":
    print(verify(Path(__file__).resolve().with_name("results.json")))

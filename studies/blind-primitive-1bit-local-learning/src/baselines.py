"""Slow Python reference learners, checked against matched compiled runs.

The numerical integration here is separate from the compiled implementation.
It checks one seed per condition, including Adam's clock on rejected writes.
"""
import math


def stream(seed, tag):
    def words(start):
        mask = 2**64-1
        while True:
            start = (start+0x9e3779b97f4a7c15) & mask
            a = ((start ^ (start >> 30))*0xbf58476d1ce4e5b9) & mask
            a = ((a ^ (a >> 27))*0x94d049bb133111eb) & mask
            yield a ^ (a >> 31)
    return words(next(words(seed*2**32+tag)))


def shuffle(r, xs):
    for i in range(len(xs)-1, 0, -1):
        j = next(r) % (i+1)
        xs[j], xs[i] = xs[i], xs[j]


def sym(r):
    return (next(r) >> 40)/8388608-1


def coin(r):
    return 2*(next(r) % 2)-1


def sign(z):
    return 1. if z >= 0 else -1.


def clip(z):
    return -1. if z < -1 else 1. if z > 1 else z


def fixture(seed, kind):
    r = stream(seed, 0)
    perm = list(range(9))
    shuffle(r, perm)
    signs = [coin(r) for _ in range(10)]
    if kind == 3:
        ids = list(range(256))
        shuffle(r, ids)
        items = []
        for idx in ids:
            for flip in (1, -1):
                x = [flip*(2*((idx >> i) % 2)-1) for i in range(9)]
                items.append((x+[1], sign(sum(x[perm[i]]*signs[i] for i in range(5)))))
        block, test = items[:256], items[256:]
        shuffle(r, test)
        train = []
        for _ in range(3):
            shuffle(r, block)
            train.extend(block)
        return train, [test]

    def sample(random, length):
        if kind == 2:
            x = [coin(random) for _ in range(9)]
            target = x[perm[0]]*signs[0]
            for _ in range(1, length):
                x = [(15*v+sym(random))/16 for v in x]
        else:
            x = [0.]*9
            target = signs[0]
            for i, p in enumerate(perm):
                z = sym(random)
                if i < 3:
                    x[p] = sign(z)*(.75+.25*abs(z))
                    target *= sign(z)
                else:
                    x[p] = .125*z
        return x+[1], target
    start = 11 if kind == 2 else 21
    r = stream(seed, start)
    train = [sample(r, 8) for _ in range(768)]
    tests = []
    for j in range(3 if kind == 2 else 1):
        r = stream(seed, start+1+j)
        tests.append([sample(r, 8 << j) for _ in range(256)])
    return train, tests


def baseline(seed, case, data, method, rate):
    task, width, direct = case
    scale = .25 if task == 3 else 1.
    levels = 2**width-1

    def quant(z):
        if not levels:
            return clip(z)
        if levels == 1:
            return sign(z)
        i = int((clip(z)*levels+(levels+1))/2)
        return (2*i-levels)/levels

    r = stream(seed, 30)
    m = [sym(r)*.5 for _ in range(133)]
    w = list(map(quant, m))
    fb = [coin(r) for _ in range(12)]
    if direct:
        m = w.copy()
    drop = stream(seed, 32)
    history = [(0., 0., 1., 1.)]*133

    def forward(x):
        fields = []
        for start in range(0, 120, 10):
            z = 0.
            for i, xi in enumerate(x):
                z += xi*w[start+i]
            fields.append(scale*z)
        h = list(map(quant, fields))+[1.]
        v = w[-1]
        for j in range(12):
            v += h[j]*w[120+j]
        return fields, h, quant(scale*v)

    train, tests = data
    writes = changes = 0
    for x, target in train:
        fields, h, o = forward(x)
        d = target-o
        delta = []
        if method in ("CHL", "center"):
            drive = target if method == "CHL" else d
            plus = [quant(u+scale*w[120+j]*drive) for j, u in enumerate(fields)]+[1.]
            for j in range(12):
                delta.extend(scale*xi*(plus[j]-h[j]) for xi in x)
            delta.extend(scale*(p*target-a*o) for a, p in zip(h, plus))
        else:
            for j, u in enumerate(fields):
                link = fb[j] if method == "FA" else w[120+j]
                gate = abs(u) < 1 or method == "SGD-wide"
                delta.extend(scale*xi*scale*d*gate*link for xi in x)
            delta.extend(scale*a*d for a in h)
        for k, g in enumerate(delta):
            if task == 4 and next(drop) % 5 < 2:
                continue
            if method == "Adam":
                a, v, p, q = history[k]
                a, v, p, q = .9*a+.1*g, .999*v+.001*g*g, p*.9, q*.999
                history[k] = (a, v, p, q)
                g = (a/(1-p))/(math.sqrt(v/(1-q))+1e-8)
            m[k] = clip(m[k]+rate*g)
            new = quant(m[k])
            changes += (new != w[k])
            w[k] = new
            if direct:
                m[k] = new
            writes += 1
    scores = [sum(sign(forward(x)[2]) == y for x, y in group) for group in tests]
    return scores, [writes, changes]


def audit(results):
    count = 0
    for phase in [results, results["confirmation"]]:
        seed = phase["test_seeds"][0]
        for axis in phase["calibration"]["SGD"]["e"]:
            case = results["cases"][axis]
            data = fixture(seed, case[0])
            for name in ("SGD", "Adam", "FA", "CHL", "center", "SGD-wide"):
                if name not in phase["hits"]:
                    continue
                e = phase["calibration"][name]["e"][axis]
                scores, writes = baseline(seed, case, data, name, 2.**e)
                keys = ["L8", "L16", "L32"] if axis == "T2" else [axis]
                expected = [phase["hits"][name][k][0] for k in keys]
                counts = phase["diagnostics"][name][axis][0][:2]
                if (scores, writes) != (expected, counts):
                    raise ArithmeticError((name, axis, scores, expected, writes, counts))
                count += 1
    return count

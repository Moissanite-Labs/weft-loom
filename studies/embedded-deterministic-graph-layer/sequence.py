"""Two bidirectional attention blocks on packed byte triples with real cues."""
from math import cos, sin, exp, sqrt, sumprod as dot, tanh
from hashlib import sha256
from struct import pack
from random import Random
from data import sign

# Heads occupy the last three rows. Row 76 starts layer two.
D = 4
E, T, Y = 104, 105, 106
TEMP = 107
ROT = [(cos(i), sin(i), cos(.01*i), sin(.01*i)) for i in range(32)]


def initial(seed):
    r = Random(seed + 88777)
    bank = [[r.gauss(0, .055) for _ in range(4)] for _ in range(48)]
    for _ in range(2):
        bank += [[r.gauss(0, .19) for _ in range(4)] for _ in range(24)]
        bank += [[r.gauss(0, .14) for _ in range(8)] for _ in range(4)]
    bank += [[r.gauss(0, .12) for _ in range(4)] for _ in range(3)]
    bank.append([1.])
    return bank


def digest(bank):
    return sha256(b"".join(pack("<%dd" % len(row), *row) for row in bank)).hexdigest()


def zeros(bank):
    return [[0.] * len(w) for w in bank]


def add(a, b):
    return [x+y for x, y in zip(a, b)]


def addto(a, b):
    for i, v in enumerate(b):
        a[i] += v


def mv(w, x):
    return [dot(row, x) for row in w]


def back(w, grad, x, dy):
    dx = [0.] * len(x)
    for row, g, delta in zip(w, grad, dy):
        for i, a in enumerate(x):
            g[i] += delta*a
            dx[i] += delta*row[i]
    return dx


def rotate(x, i, inverse=False):
    a, b, c, d = x
    u, v, s, t = ROT[i]
    if inverse:
        v, t = -v, -t
    return [u*a-v*b, v*a+u*b, s*c-t*d, t*c+s*d]


def embed(w, pkt):
    raw, cues = pkt
    return [[a+b+c+d for a, b, c, d in zip(w[raw[i]], w[raw[i+1]], w[raw[i+2]], x)]
            for i, x in zip(range(0, len(raw), 3), cues)]


def block(w, x):
    q = [rotate(mv(w[:4], v), i) for i, v in enumerate(x)]
    k = [rotate(mv(w[4:8], v), i) for i, v in enumerate(x)]
    v = [mv(w[8:12], u) for u in x]
    vt = list(zip(*v))
    cache, out = [], []
    for a, b in zip(q, x):
        weights = [dot(a, key)*.5 for key in k]
        top = max(weights)
        weights = [exp(s-top) for s in weights]
        z = sum(weights)
        p = [s/z for s in weights]
        h = mv(vt, p)
        m = add(b, mv(w[12:16], h))
        f = [tanh(val) for val in mv(w[16:24], m)]
        y = add(m, mv(w[24:28], f))
        cache.append((p, h, m, f))
        out.append(y)
    return out, (x, q, k, v, cache)


def reverse(w, grad, saved, dy):
    x, q, k, v, history = saved
    dx, dk, dv = (zeros(x) for _ in range(3))
    for i, (p, h, m, f) in enumerate(history):
        df = back(w[24:], grad[24:], f, dy[i])
        dm = add(dy[i], back(w[16:24], grad[16:24], m,
                             [s*(1-a*a) for s, a in zip(df, f)]))
        dh = back(w[12:16], grad[12:16], h, dm)
        dp = mv(v, dh)
        shift = dot(dp, p)
        ds = [.5*b*(a-shift) for a, b in zip(dp, p)]
        dq = mv(zip(*k), ds)
        for j, (u, t) in enumerate(zip(ds, p)):
            for c in range(4):
                dk[j][c] += u*q[i][c]
                dv[j][c] += t*dh[c]
        dx[i] = add(dm, back(w[:4], grad[:4], x[i], rotate(dq, i, True)))
    for i, a in enumerate(x):
        addto(dx[i], back(w[4:8], grad[4:8], a, rotate(dk[i], i, True)))
        addto(dx[i], back(w[8:12], grad[8:12], a, dv[i]))
    return dx


def example(w, item, grad):
    pkt = item.packet
    h, l1 = block(w[48:76], embed(w, pkt))
    u = [add(h[0], w[pkt.raw[2]])] + h[1:]
    y, l2 = block(w[76:104], u)
    dh, dy = zeros(h), zeros(y)

    def loss(idx, vec, label, scale, dest):
        a = tanh(dot(w[idx], vec))
        diff = a - label
        d = scale*diff*(1-a*a)
        for j in range(4):
            dest[j] += w[idx][j]*d
            grad[idx][j] += vec[j]*d
        return .5*scale*diff*diff

    total = loss(Y, y[0], item.y, 1., dy[0])
    if item.t:
        total += loss(T, y[0], item.t, 1., dy[0])
    if item.kind == "C":
        for j, label in enumerate(item.edges, 1):
            total += loss(E, h[j], label, 2./len(item.edges), dh[j])
    dx = reverse(w[76:104], grad[76:104], l2, dy)
    addto(grad[pkt.raw[2]], dx[0])
    for a, b in zip(dh, dx):
        addto(a, b)
    de = reverse(w[48:76], grad[48:76], l1, dh)
    for j, z in enumerate(de):
        for key in pkt.raw[3*j:3*j+3]:
            addto(grad[key], z)
    return total


def calibrate(w, calibration):
    margins = []
    for item in calibration:
        h, _ = block(w[48:76], embed(w, item.packet))
        margins.extend(e*dot(w[E], a) for e, a in zip(item.edges, h[1:]))

    def brier(beta):
        return sum((1./(1.+exp(beta*a)))**2 for a in margins)

    w[TEMP][0] = min((.5, 1., 2., 4., 8., 12., 16., 24., 32.), key=brier)


def train(seed, items, calibration):
    r = Random(seed + 555)
    w = initial(seed)
    velocity = zeros(w)
    original = digest(w)
    losses = []
    for epoch in range(6):
        r.shuffle(items)
        cost = 0.
        for i in range(0, len(items), 8):
            g = zeros(w)
            for item in items[i:i+8]:
                cost += example(w, item, g)
            for row, v, grad in zip(w, velocity, g):
                for j, a in enumerate(grad):
                    v[j] = .8*v[j] - .005*max(-4., min(a, 4.))
                    row[j] += v[j]
        losses.append(round(cost/len(items), 7))
        if epoch == 3:
            early = [row[:] for row in w]
            calibrate(early, calibration)
    calibrate(w, calibration)
    return tuple(map(tuple, w)), tuple(map(tuple, early)), original, losses


def first(w, pkt):
    h, _ = block(w[48:76], embed(w, pkt))
    scores = [dot(w[E], z)*w[TEMP][0] for z in h[1:]]
    probs = [1./(1.+exp(-abs(s))) for s in scores]
    return h, [sign(s) for s in scores], probs, scores


def second(w, pkt, inputs, route=1, inject=0):
    h, bits, probs, scores = inputs
    # The hidden control uses a transverse direction in the same four slots.
    a, b, c, d = w[T]
    bias = {1: (-b, a, -d, c), -1: (b, -a, d, -c), 0: w[pkt.raw[2]]}[inject]
    x = [add(h[0], bias)] + h[1:]
    if route < 0:
        x = [[-u for u in row] for row in x]
    out, _ = block(w[76:104], x)
    q = out[0]
    mean = [sum(col)/len(out) for col in zip(*out)]
    t, y = dot(w[T], q), dot(w[Y], q)
    m = .5*(t+y)
    z = [1.] + q + mean + [q[i]*q[j] for i in range(4) for j in range(i)]
    z.extend((sum(scores)/len(bits), sum(probs)/len(bits), t*t, y*y))
    return m, t, z


def ridge(rows):
    # Unit penalty. Solve by Cholesky factorisation.
    a = [[float(i == j) for j in range(19)] for i in range(19)]
    b = [0.]*19
    for z, v in rows:
        for i, x in enumerate(z):
            b[i] += x*v
            for j in range(i+1):
                a[i][j] += x*z[j]
    for i in range(19):
        for j in range(i+1):
            s = a[i][j] - dot(a[i][:j], a[j][:j])
            a[i][j] = sqrt(s) if i == j else s/a[j][j]
        b[i] = (b[i] - dot(a[i][:i], b[:i]))/a[i][i]
    for i in reversed(range(19)):
        b[i] = (b[i] - sum(a[j][i]*b[j] for j in range(i+1, 19)))/a[i][i]
    return b

#!/usr/bin/env python3
"""Deterministic CPU checks, Python standard library only."""
import os
os.environ['CUDA_VISIBLE_DEVICES'] = ''
import math as m
import random
import sys
from fractions import Fraction as F
from functools import reduce
from statistics import mean

negatives = []


def check(ok, label):
    if not ok:
        raise ArithmeticError(label)


def reject(wrong_passes, label):
    check(not wrong_passes, 'surviving mutation: '+label)
    negatives.append(label)


def dot(x, y):
    return sum(a*b for a, b in zip(x, y, strict=True))


def norm(x):
    return m.sqrt(dot(x, x))


def scale(c, x):
    return [c*a for a in x]


def add(x, y):
    return [a+b for a, b in zip(x, y, strict=True)]


def sub(x, y):
    return add(x, scale(-1, y))


def unit(x):
    return scale(1/norm(x), x)


def cross(x, y):
    return [x[1]*y[2]-x[2]*y[1], x[2]*y[0]-x[0]*y[2], x[0]*y[1]-x[1]*y[0]]


def eye(n):
    return [[int(i == j) for j in range(n)] for i in range(n)]


def tr(a):
    return list(map(list, zip(*a, strict=True)))


def mm(a, b):
    cols = tr(b)
    return [[dot(x, y) for y in cols] for x in a]


def sm(s, a):
    return [scale(s, row) for row in a]


def plus(a, b, c=1):
    return [add(x, scale(c, y)) for x, y in zip(a, b, strict=True)]


def flat(a):
    return [x for row in a for x in row]


def fn(a):
    return norm(flat(a))


def delta(a, b):
    return fn(plus(a, b, -1))


def det(a):
    if len(a) == 1:
        return a[0][0]
    return sum((-1)**j*x*det([r[:j]+r[j+1:] for r in a[1:]])
               for j, x in enumerate(a[0]) if x)


def solve(a, b):
    n = len(a)
    t = [x+y for x, y in zip(a, b, strict=True)]
    for i in range(n):
        k = max(range(i, n), key=lambda j: abs(t[j][i]))
        t[i], t[k] = t[k], t[i]
        if t[i][i] == 0:
            raise ValueError('singular')
        t[i] = [v/t[i][i] for v in t[i]]
        for j in range(n):
            if i != j:
                t[j] = sub(t[j], scale(t[j][i], t[i]))
    return [r[n:] for r in t]


def block(a, d, lower=None, upper=None):
    lo = lower or [[0]*len(a) for _ in d]
    hi = upper or [[0]*len(d) for _ in a]
    return [x+y for x, y in zip(a+lo, hi+d, strict=True)]


def B(g):
    return [[1, -g], [g, 1]]


def exact_linear():
    k = [[F(1), F(-1)], [F(1), F(4)]]
    for r in (-3, 0, 2, F(5, 2), 3):
        b = B(F(r))
        a = mm(b, k)
        check(a[0][0]+a[1][1] == 5-2*r and det(a) == 5*(1+r*r), '2D wall')
        for w in (b, tr(b)):
            z = mm(tr(k), w)
            inv = solve(z, eye(2))
            check(mm(w, inv) == solve(tr(k), eye(2)), 'cancellation algebra')
            if r:
                reject(mm(inv, w) == solve(tr(k), eye(2)), 'wrong prefactor order')
    reject(det([[1, -1], [1, -3]]) > 0, 'indefinite stiffness')
    reject(mm(B(3), k)[0][0]+mm(B(3), k)[1][1] == 5+6, 'skew sign')
    # J-invariant stiff pair is the only skew block. Cheap bound = 3/2.
    for r in (F(3, 2), 3, 4, 5):
        a = mm(B(r), [[1, 0], [0, 2]])
        d = mm(B(r), [[3, -1], [1, 5]])
        check(d[0][0]+d[1][1] == 8-2*r and det(d) > 0, '4D wall')
        lo = [[0, 12], [-5, 0]]
        for t in range(5):  # 5 evaluations certify a degree-4 polynomial
            u, v = plus(a, eye(2), t), plus(d, eye(2), t)
            check(det(block(u, v, lo)) == det(u)*det(v), 'causal spectrum')
        reject(det(block(a, d, lo, eye(2))) == det(a)*det(d), 'feedback')
    # One true crossing in a diagonal channel block even with a huge causal input.
    g = F(5, 2)
    a = mm(B(g), k)
    check(mm(a, a) == sm(-det(a), eye(2)), 'center')
    reject(det(mm(tr([[1, 0], [0, 0]]), B(g))) != 0, 'singular')
    # S=I, A anticommutes with J. Symmetric part of BK is I for every g.
    z = sm(0, eye(2))
    h = [[1, 0], [0, -1]]
    c = block(z, z, sm(-1, h), h)
    a = mm(block(B(77), B(77)), plus(eye(4), c))
    check(plus(a, tr(a)) == sm(2, eye(4)), 'no crossing')
    print('Q wall=5/2 det=145/4; 4D (bound,wall)=(3/2,4),(1,infinity); causal charpoly OK')


def boost(s, b):
    q, t = dot(b, b), dot(s, b)
    return [((1-q)*x+2*(1+t)*y)/(1+2*t+q) for x, y in zip(s, b, strict=True)]


def rot(s, r):
    y = cross(r, s)
    return add(s, scale(2/(1+dot(r, r)), add(y, cross(r, y))))


def cay(s, v):
    a = dot(v, v)/4
    return scale(1/(1+a), add(scale(1-a, s), v))


def stereo(x):
    q = dot(x, x)
    return [(1-q)/(1+q)] + scale(2/(1+q), x)


def J(x):
    return [a for i in range(0, len(x), 2) for a in (-x[i+1], x[i])]


def gyro(s, b, k):
    # k = omega*dt/(2*sqrt(b.b + eps^2))
    q, j = dot(b, b), J(b)

    def apply(x):
        return scale(k, add(scale(q, J(x)), sub(scale(dot(j, x), b), scale(dot(b, x), j))))
    a = apply(s)
    return add(s, scale(2/(1+(k*q)**2), add(a, apply(a))))


def ball(s, b):
    t, p, q = dot(s, b), dot(b, b), dot(s, s)
    return scale(1/(1+2*t+p*q), add(scale(1-p, s), scale(1+2*t+q, b)))


def exact_spheres():
    for d in (2, 3, 4, 8, 16, 64):
        s = stereo([F(i % 5-2, 7) for i in range(d-1)])
        b = [F(i % 3-1, 20) for i in range(d)]
        t = rot(s, b) if d == 3 else gyro(s, b, F(1, 3))
        x = boost(t, b)
        check(dot(t, t) == dot(x, x) == 1 and dot(t, b) == dot(s, b), 'sphere')
        check(boost(x, scale(-1, b)) == t, 'inverse')
        # Delete the squared boost term in the denominator.
        wrong = scale((1+2*dot(t, b)+dot(b, b))/(1+2*dot(t, b)), x)
        reject(dot(wrong, wrong) == 1, 'denominator')
        v = sub(b, scale(dot(s, b), s))
        check(dot(cay(s, v), cay(s, v)) == 1, 'tangent Cayley')
    e = [F(1), F(0), F(0)]
    z = e[::-1]
    check(boost(rot(e, z), scale(F(4, 5), z)) == [0, F(9, 41), F(40, 41)], 'paper ex2')
    # tanh(chi/2)=3/5 with sqrt(1-b^2)=4/5. tan(theta/2)=3/4.
    b, r = scale(F(3, 5), z), scale(F(3, 4), z)
    bh, rh = scale(F(1, 3), z), scale(F(1, 3), z)
    for s in (e, scale(F(2, 5), e)):
        y = ball(rot(s, rh), bh)
        check(ball(rot(y, rh), bh) == ball(rot(s, r), b), 'dyadic')
    reject(boost(boost(e, scale(F(3, 10), z)), scale(F(3, 10), z)) == boost(e, b), 'linear half')
    y = boost(rot(e, scale(F(1, 3), e)), bh)
    reject(boost(rot(y, scale(F(1, 3), e)), bh) == boost(rot(e, scale(F(3, 4), e)), b), 'noncollinear')
    # Hex Cayley implemented independently in its expanded form
    s = stereo([F(1, 3), F(2, 7)])
    o = add(scale(F(-1, 5), z), scale(F(2, 3), cross(s, z)))
    q = dot(o, o)/4
    x = scale(1/(1+q), add(add(scale(1-q, s), cross(o, s)), scale(dot(o, s)/2, o)))
    check(x == rot(s, scale(F(1, 2), o)), 'Hex Cayley')
    t = F(-3, 5)
    s = [F(4, 5), F(0), t]
    check(dot(cross(s, z), cross(s, z))+t*t == 1, 'plateau')
    def residual(x):
        return dot(cross(x, z), cross(x, z))+min(0, dot(x, z))**2
    # Stereographic displacement, with speed 2 at zero.
    eps = F(1, 13)
    rp, rm = stereo([F(0), eps]), stereo([F(0), -eps])
    reject(residual(rm) != residual(e), 'plateau varies')
    check((residual(rp)-1)/(4*eps**2) == -1/(1+eps**2)**2, 'equator curvature')
    check(residual(rp[::-1])/(4*eps**2) == 1/(1+eps**2)**2, 'pole curvature')
    cap = F(2, 5)
    check(((1+cap)/(1-cap))**2 == F(49, 9), 'ceiling')
    print('Q norm/inverse D=2,3,4,8,16,64; ex2=(0,9,40)/41; S2/H3 dyadic, Hex Cayley, plateau OK')


def bloch(q):
    a, b = q
    z = a.conjugate()*b
    return [2*z.real, 2*z.imag, abs(a)**2-abs(b)**2]


def lift(s):
    a = m.sqrt((1+s[2])/2)
    return (a, complex(*s[:2])/(2*a))


def spin(q, b, r):
    def pauli(p, x):
        u, v, w = x
        a, h = p
        return w*a+complex(u, -v)*h, complex(u, v)*a-w*h
    y = [u-1j*v for u, v in zip(q, pauli(q, r))]
    x = [u+v for u, v in zip(y, pauli(y, b))]
    length = m.hypot(*map(abs, x))
    return [u/length for u in x]


def wall_test():
    worst = 0.
    dt = .02
    # H_xy = -K u, H_z=0. Both maps have derivative I-dt BK at north.
    def params(s, g):
        x, y = s[:2]
        field = [y-x, -x-4*y, 0.]
        p = scale(dt/2, field)
        return scale(1/(1+dot(p, p)/4), p), scale(-g, p)
    for g in (2., 2.5, 3.):
        a = mm(B(g), [[1., -1.], [1., 4.]])
        ref = plus(eye(2), a, -dt)
        for j in range(2):
            u = scale(1.e-7, eye(2)[j])
            s = u+[m.sqrt(1-dot(u, u))]
            b, r = params(s, g)
            for y in (boost(rot(s, r), b), bloch(spin(lift(s), b, r))):
                worst = max(worst, norm(sub(scale(1.e7, y[:2]), tr(ref)[j])))
        s = [1.e-5, 0., m.sqrt(1-1.e-10)]
        q = lift(s)
        for _ in range(160):
            b, r = params(s, g)
            s = boost(rot(s, r), b)
            q = spin(q, *params(bloch(q), g))
            worst = max(worst, abs(dot(s, s)-1), abs(sum(abs(u)**2 for u in q)-1),
                        norm(sub(s, bloch(q))))
        check((det(ref) < 1) == (g == 2.), 'discrete shift')
        if g == 2.5:
            check(norm(s[:2]) > 1.e-5, 'growth at continuous wall')
    # Genuine supercritical example H_xy=-(1+2r^2)u-Ju. At z=4/5
    # the radial derivative on the cycle is negative (6z^2 > 3).
    z = F(4, 5)
    s = [F(3, 5), 0, z]
    f = 3-2*z*z
    h = [-f*s[0], -s[0], 0]
    vel = add(sub(h, scale(dot(h, s), s)), scale(f*z, cross(s, h)))
    check(vel[0] == vel[2] == 0 and vel[1] != 0 and 6*z*z > 3, 'Hopf orbit')
    check(worst < 1.e-12, 'S2/S3 wall parity')
    print(f'FP wall S2/S3 max derivative/norm/path error={worst:.3e}; det(step@wall)={1+dt*dt*36.25:.6f}')


def step_integral(a, dt):
    # Simultaneous Taylor series of exp(-dt A) and integral exp(-t A)dt
    z = e = eye(len(a))
    integ = sm(dt, e)
    for j in range(1, 50):
        z = sm(-dt/j, mm(z, a))
        e = plus(e, z)
        integ = plus(integ, z, dt/(j+1))
    check(fn(z) < 1.e-25, 'Taylor tail')
    return e, integ


def settling():
    # First 2x2 input minor of head 0 of S7 champion A (inspect_s7.py).
    real = [[.005973530022856721, -.0012428306363290176],
            [.0020545557790683233, .005596411559963599]]
    k = block(sm(1000, real), [[1., -.15], [.15, 5.]], [[.8, -.4], [.3, .75]])
    check(delta(mm(k, tr(k)), mm(tr(k), k)) > 1, 'non-normal')
    target = solve(tr(k), eye(4))
    dt = .125
    print('FP S7-proxy g  forward  true-adjoint  written-integral (last >1e-8 + tick, horizon 150)')
    worst = 0.
    for g in (0., 2., -2., 3.25, -3.25):
        b = block(B(g), B(g))
        hits = []
        for i, a in enumerate((mm(b, k), mm(tr(k), tr(b)), mm(tr(k), b))):
            e, integral = step_integral(a, dt)
            x, accum, last = eye(4), sm(0., eye(4)), 0
            for n in range(1, 1201):
                if i:
                    accum = plus(accum, mm(integral, x))
                x = mm(e, x)
                if i:
                    rel = delta(mm(tr(b) if i == 1 else b, accum), target)/fn(target)
                else:
                    rel = fn(x)/2
                if rel > 1.e-8:
                    last = n
            check(rel < 1.e-12, 'stable integral/forward')
            worst = max(worst, rel)
            hits.append((last+1)*dt)
        print(f'{g:+5.2f}', *(f'{t:8.3f}' for t in hits))
        if not g:
            ref = hits
        elif g == 2.:
            check(max(t/u for t, u in zip(hits[:2], ref[:2])) < .9, 'acceleration')
        elif g == 3.25:
            check(min(t/u for t, u in zip(hits[:2], ref[:2])) > 1.2, 'slowdown')
    # A sign flip changes convergence, even though the formal inverses cancel.
    k = B(1.)
    check(mm(tr(k), B(-1.)) == [[0., 2.], [-2., 0.]], 'written wall')
    reject(det(mm(tr(k), B(-1.))) == 0, 'wall requires singularity')
    for label, a in [('singular', [[1., 0.], [0., 0.]]), ('wall', mm(tr(k), B(-1.))),
                     ('unstable', mm(tr(k), B(-2.)))]:
        e, _ = step_integral(a, .125)
        for _ in range(6):
            e = mm(e, e)
        check(fn(e) >= .999, label+' tail')
    print(f'FP stable max final relative error={worst:.3e}; singular, center, unstable tails persist')


def geometry():
    # Frozen unit field on S^2, transverse spin lifted on S^3 for comparison.
    z = [0., 0., 1.]
    start = [.8, 0., .6]
    err = 0.
    rng = random.Random(102)
    for d in (3, 4, 8, 16, 64):
        s = unit([rng.gauss(0, 1) for _ in range(d)])
        for _ in range(200):
            b = scale(.39, unit([rng.gauss(0, 1) for _ in s]))
            r = scale(.7, b)
            bh = scale(1/(1+m.sqrt(1-dot(b, b))), b)
            rh = scale(1/(1+m.sqrt(1+dot(r, r))), r)
            y = rot(s, r) if d == 3 else gyro(s, b, .7)
            full = boost(y, b)
            if d == 3:
                t = boost(rot(s, rh), bh)
                err = max(err, norm(sub(full, boost(rot(t, rh), bh))))
            err = max(err, abs(norm(full)-1), norm(sub(boost(full, scale(-1, b)), y)))
            s = unit(full)
    check(err < 1.e-12, 'dyadic/gyro FP')
    print(f'FP gyro, boost inverse, dyadic max={err:.3e}')
    w = .8
    print('FP T=1 endpoint / max |norm^2-1|: Mobius, tangent, Hex, BAOAB (kinetic reference)')
    # Independent high-resolution RK4 meridian reference for kinetic T=0 BAOAB.
    def rhs(y):
        return [y[1], -m.sin(y[0])-y[1]]
    y = [m.acos(.6), .3]
    step = 1/4096
    for _ in range(4096):
        p = rhs(y)
        q = rhs(add(y, scale(step/2, p)))
        r = rhs(add(y, scale(step/2, q)))
        t = rhs(add(y, scale(step, r)))
        y = add(y, scale(step/6, add(add(p, t), scale(2, add(q, r)))))
    kinetic = [m.sin(y[0]), 0., m.cos(y[0])]
    for n in (8, 16, 32, 64):
        h = 1/n
        ref = [m.cos(w)/m.cosh(1+m.log(2)), m.sin(w)/m.cosh(1+m.log(2)), m.tanh(1+m.log(2))]
        rows, errors = [], []
        for method in range(4):
            s, drift, vel = start, 0., [.18, 0., -.24]
            for _ in range(n):
                v = sub(z, scale(s[2], s))
                if method == 0:
                    s = boost(rot(s, scale(w*h/2, z)), scale(.4*m.tanh(h/.8), z))
                elif method == 1:
                    s = cay(s, scale(h, add(v, scale(w, cross(z, s)))))
                elif method == 2:
                    s = rot(s, scale(h/2, add(scale(w, z), cross(s, z))))
                else:
                    vel = add(vel, scale(h/2, v))
                    for j in range(2):
                        a = norm(vel)
                        c, t = m.cos(a*h/2), m.sin(a*h/2)
                        s, vel = add(scale(c, s), scale(t/a if a else h/2, vel)), sub(scale(c, vel), scale(a*t, s))
                        if not j:
                            vel = scale(m.exp(-h), vel)
                    vel = add(vel, scale(h/2, sub(z, scale(s[2], s))))
                drift = max(drift, abs(dot(s, s)-1))
            er = norm(sub(s, kinetic if method == 3 else ref))
            errors.append(er)
            check(drift < 1.e-12, 'norm drift')
            rows.append(f'{er:.3e}/{drift:.1e}')
        if n == 64:
            for ratio, order in zip([x/y for x, y in zip(prev, errors)], (2, 1, 1, 2)):
                check(abs(m.log2(ratio)-order) < .12, 'integrator order')
        prev = errors
        print(n, *rows)


def residuals():
    # One-sided geodesic quotients avoid cancellation via the exact sin^2 form.
    h = 1.e-7
    f = lambda t: -max(0., m.sin(t))**2
    check(f(-h) == 0. and abs(2*f(h)/h**2+2) < 1.e-12, 'one-sided equator')
    print('FP sphere  stops-at-wrong-pole(R0,R+)  GD-wrong(R0,R+,1-dot)  mean drift16:128(GD0,GD+,GDalign,flow)')
    rng = random.Random(726)
    for d in (3, 4):
        z = eye(d)[-1]
        points = [unit([rng.gauss(0, 1) for _ in z]) for _ in range(96)]
        points += [unit(scale(1.e-5, unit([rng.gauss(0, 1) for _ in z[:-1]]))+[-1.])
                   for _ in range(8)] + [scale(-1., z)]
        counts, wrong, drift = [0, 0], [0, 0, 0], []
        for mode in range(4):
            total = 0.
            for x in points:
                s = x
                stopped = [False, False]
                for n in range(129):
                    t = s[-1]
                    if n == 16:
                        saved = s
                    if mode == 3:
                        for j in range(2):
                            r = dot(s[:-1], s[:-1])+j*min(0., t)**2
                            if r < 1.e-8 and not stopped[j]:
                                counts[j] += int(t < 0)
                                stopped[j] = True
                        if n == 128:
                            check(t > .999999 or x[-1] == -1., 'fixed field flow')
                    if n == 128:
                        break
                    if mode == 3:
                        s = unit(boost(s, scale(.125, z)))
                    else:
                        alpha = (2*t, 2*max(0., t), 1.)[mode]
                        s = unit(cay(s, scale(.2*alpha, sub(z, scale(t, s)))))
                total += norm(sub(saved, s))
                if mode != 3:
                    wrong[mode] += int(s[-1] < 0)
            drift.append(total/len(points))
        check(counts == [9, 0] and wrong[0] == wrong[1] > wrong[2] == 1, 'antipodes')
        check(drift[0] >= drift[1] > 0, 'plateau drift')
        print(f'S{d-1}', *counts, '|', *wrong, '|', *(f'{v:.4g}' for v in drift))


# Scalar-first Hamilton quaternions. Matrix products always respect order.
def mul(a, b):
    w, x, y, z = a
    p, i, j, k = b
    return [w*p-x*i-y*j-z*k, w*i+x*p+y*k-z*j, w*j-x*k+y*p+z*i, w*k+x*j-y*i+z*p]


def conj(a):
    return a[:1]+scale(-1, a[1:])


def qa(a, b, c=1):
    return [[add(x, scale(c, y)) for x, y in zip(r, s, strict=True)]
            for r, s in zip(a, b, strict=True)]


def qm(a, b):
    return [[reduce(add, (mul(x, y) for x, y in zip(r, s, strict=True))) for s in tr(b)] for r in a]


def left(l, a):
    return [[mul(l, x) for x in r] for r in a]


def dagger(a):
    return [[conj(x) for x in r] for r in tr(a)]


def qi(d):
    return [[[x, 0, 0, 0] for x in row] for row in eye(d)]


def qnorm(a):
    return norm(flat(flat(a)))


def combine(x, y):
    # x earlier, y later
    a, r, c = x
    b, s, d = y
    return mul(b, a), qm(r, s), qa(left(b, qm(c, s)), d)


def token(v, rho, k, beta, y):
    row = dagger(k)
    return scale(rho, v), qa(qi(len(k)), qm(k, row), -beta), left([beta, 0, 0, 0], qm(y, row))


def wy(events):
    # product R1...Rt = I - W Y*, append w_i=beta_i(I-W Y*)k_i
    d = len(events[0][2])
    w, y = [[] for _ in range(d)], [[] for _ in range(d)]
    for _, _, k, beta, _ in events:
        col = qa(k, qm(w, qm(dagger(y), k)), -1) if w[0] else k
        for j in range(d):
            w[j].append(scale(beta, col[j][0]))
            y[j].append(k[j][0])
    return qa(qi(d), qm(w, dagger(y)), -1)


def balanced(xs):
    if len(xs) == 1:
        return xs[0]
    n = len(xs)//2
    return combine(balanced(xs[:n]), balanced(xs[n:]))


def serial(x, e):
    v, rho, k, beta, y = e
    a = left(scale(rho, v), x)
    return qa(a, qm(qa(y, qm(a, k), -1), dagger(k)), beta)


def quaternion():
    i, j, k = eye(4)[1:]
    check(mul(i, j) == k, 'ij')
    reject(mul(j, i) == k, 'rotor order')
    events = []
    for p, v in enumerate((i, j, k)):
        key = [[scale(F(3, 5), v)], [scale(F(4, 5), (j, k, i)[p])]]
        events.append((v, F(4, 5), key, (1, 2, F(1, 2))[p], [[j], [i]]))
    a, b, c = (token(*e) for e in events)
    check(combine(combine(a, b), c) == combine(a, combine(b, c)), 'affine associativity')
    l, r, bias = combine(combine(a, b), c)
    check(wy(events) == r, 'compact WY')
    check(qa(left(l, r), bias) == reduce(serial, events, qi(2)), 'serial delta')
    check(qm(serial(qi(2), events[0]), events[0][2]) == events[0][4], 'overwrite')
    check(qm(b[1], b[1]) == qi(2), 'reflection')
    reject(qm(a[1], b[1]) == qm(b[1], a[1]), 'key order')
    reject(qm(events[0][2], tr(events[0][2])) == qm(events[0][2], dagger(events[0][2])), 'conjugate')
    rng = random.Random(413)
    events = []
    d = 4
    def q():
        return [rng.gauss(0, 1) for _ in range(4)]
    for n in range(128):
        a = unit(flat([q() for _ in range(d)]))
        key = [[a[t:t+4]] for t in range(0, len(a), 4)]
        events.append((unit(q()), .965, key, rng.random()*2, [[q()] for _ in range(d)]))
    xs = list(map(lambda e: token(*e), events))
    # Inclusive prefix doubling; compare every prefix, plus four compact chunks.
    stride = 1
    while stride < len(xs):
        xs = xs[:stride]+[combine(x, y) for x, y in zip(xs, xs[stride:])]
        stride *= 2
    ref, err = qi(d), 0.
    for event, (l, r, bias) in zip(events, xs):
        ref = serial(ref, event)
        err = max(err, qnorm(qa(ref, qa(left(l, r), bias), -1)))
    chunks = [events[p:p+32] for p in range(0, 128, 32)]
    for chunk in chunks:
        r = balanced([token(*event) for event in chunk])[1]
        err = max(err, qnorm(qa(wy(chunk), r, -1)))
    check(err < 1.e-12, 'WY floating point')
    print(f'Q delta/reflection/WY OK; FP d=4 L=128 C=32 all-prefix/WY max={err:.3e}')
    d = 16
    chunk = []
    for _ in range(32):
        a = unit(flat([q() for _ in range(d)]))
        key = [[a[t:t+4]] for t in range(0, len(a), 4)]
        chunk.append((unit(q()), .965, key, rng.random()*2, [[q()] for _ in range(d)]))
    l, r, bias = balanced([token(*event) for event in chunk])
    err = max(qnorm(qa(r, wy(chunk), -1)),
              qnorm(qa(qa(left(l, r), bias), reduce(serial, chunk, qi(d)), -1)))
    check(err < 1.e-12, 'd=16 chunk')
    print(f'FP d=16 C=32 balanced vs serial, compact WY max={err:.3e}')


def hex_operators():
    # Reciprocal chiral bond, exactly differentiated quadratic by polarization.
    a = [[F(1), -2, 1], [2, 1, -3], [-1, 3, 1]]
    h = block(sm(0, eye(3)), sm(0, eye(3)), tr(a), a)
    x = stereo([F(1, 3), F(2, 3)])+stereo([F(1, 5), F(-1, 5)])
    field = [dot(r, x) for r in h]

    def energy(y):
        return -sum(t*dot(r, y) for t, r in zip(y, h))/2
    check([(energy(sub(x, v))-energy(add(x, v)))/2 for v in eye(6)] == field, 'DM derivative')
    reject([dot(r, x[:3]) for r in a] == field[3:], 'missing bond transpose')
    for j in (0, 3):
        s, b = x[j:j+3], field[j:j+3]
        v = add(scale(2, cross(b, s)), scale(F(3, 7), sub(b, scale(dot(s, b), s))))
        check(dot(s, v) == 0 and dot(v, b) == F(3, 7)*dot(cross(s, b), cross(s, b)), 'energy')
    # Meridian: overshoot increases energy for s=(3/5,0,4/5), dt=4, B=e_z.
    s = [F(3, 5), F(0), F(4, 5)]
    reject(rot(s, scale(2, cross(s, eye(3)[2])))[2] >= s[2], 'Euler-Cayley monotone')
    # One local branch of the pseudo-Huber pair. Algebra with rational sqrt.
    alpha, kap, g, u, root = F(1, 20), F(5), F(1), F(3, 2), F(5, 4)
    check(1+alpha*kap*g*g*u*u == root*root, 'Huber radical')
    force = scale(-kap*g*u/(2*root), [u, g])
    check(dot(force, [g, u]) == -kap*g*g*u*u/root, 'Euler identity')
    reject(dot(force, [g, u]) == -4*(root-1)/(2*alpha), 'Huber homogeneous')
    import cmath
    worst = 0.
    for g, u in ((1., 1.5), (-.2, 3.), (3., 0.)):
        w = 1/m.sqrt(1+.05*5*g*g*u*u)
        for i, v in enumerate(eye(2)):
            z = add([g, u], scale(1.e-20j, v))
            # Packed coefficient per branch is -kappa/4.
            p = (cmath.sqrt(1+.25*(z[0]*z[1])**2)-1)/.2
            worst = max(worst, abs(p.imag/1.e-20-1.25*g*u*w*[u, g][i]))
    # First displacement moments in Cartesian Hex coordinates.
    def moment(p, q):
        r, c = add(p, q)
        return m.degrees(m.atan2(m.sqrt(.75)*r, c+.5*r))
    check(abs(moment([0, 1], [1, 0])-30) < 1.e-12 and
          abs(moment([2, -1], [1, -2])-120) < 1.e-12, 'DM axes')
    def bias(r, c, deg):
        x, y = c+.5*r, m.sqrt(.75)*r
        t = m.radians(2*deg)
        q = x*x+y*y
        return 0. if not q else 4*m.exp(-m.sqrt(q)/5)*((x*x-y*y)*m.cos(t)+2*x*y*m.sin(t))/q
    for i in range(-10, 11):
        for j in range(-10, 11):
            for theta in (150, 60):
                v = bias(i, j, theta)
                worst = max(worst, abs(v-bias(j, i, 60-theta)), abs(v-bias(-i, -j, theta)))
    reject(abs(bias(1, 0, 150)-bias(0, 1, 150)) < 1.e-12, 'missing sigma exchange')
    # Stable diagonal and a large transient. Closing the edge destroys stability.
    t = [[F(4, 5), 0], [10, F(4, 5)]]
    check(det(plus(t, eye(2), -F(4, 5))) == 0 and dot(tr(t)[0], tr(t)[0]) > 100, 'XAXB')
    reject(det(plus([[F(4, 5), F(1, 100)], t[1]], eye(2), -1)) > 0, 'back-edge')
    e, _ = step_integral([[1., 0.], [10., 1.]], .125)
    for _ in range(3):
        e = mm(e, e)
    worst = max(worst, delta(e, sm(m.exp(-1), [[1, 0], [-10, 1]])))
    check(worst < 1.e-12, 'Yukawa/Huber/causal FP')
    print(f'Q reciprocal DM, dissipation, noncontractive XAXB OK; FP sigma/Huber/causal max={worst:.3e}')


def gram_eig(a):
    """Cyclic Jacobi for small real Gram matrices. Columns of V are eigenvectors."""
    g = mm(tr(a), a)
    n = len(g)
    v = eye(n)
    tol = fn(g)*1.e-15
    for _ in range(45):
        done = True
        for i in range(n):
            for j in range(i):
                x = g[i][j]
                if abs(x) <= tol:
                    continue
                done = False
                t = (g[j][j]-g[i][i])/(2*x)
                t = m.copysign(1., t)/(abs(t)+m.hypot(1., t))
                c = 1/m.hypot(1., t)
                s = c*t
                g[i][i] -= t*x
                g[j][j] += t*x
                g[i][j] = g[j][i] = 0.
                for k in range(n):
                    r = v[k]
                    r[i], r[j] = c*r[i]-s*r[j], s*r[i]+c*r[j]
                    if k != i and k != j:
                        r = g[k]
                        a0, b0 = r[i], r[j]
                        g[i][k] = r[i] = c*a0-s*b0
                        g[j][k] = r[j] = s*a0+c*b0
        if done:
            break
    check(done, 'Jacobi convergence')
    out = sorted(((m.sqrt(max(0., g[i][i])), w) for i, w in enumerate(tr(v))), reverse=True)
    check(abs(sum(s*s for s, _ in out)-fn(a)**2) < 1.e-10*fn(a)**2, 'trace')
    return out


def normal(n, rng):
    return [[rng.gauss(0, 1) for _ in range(n)] for _ in range(n)]


def matched(g, magnitude):
    return sm(magnitude/fn(g), g)


def orth(rows, basis=()):
    result = []
    for v in rows:
        for _ in range(2):
            for w in list(basis)+result:
                v = sub(v, scale(dot(v, w), w))
        check(norm(v) > 1.e-10, 'rank')
        result.append(unit(v))
    return result


def fit_basis(a, atoms):
    x = list(map(flat, atoms))
    beta = flat(solve(mm(x, tr(x)), [[dot(v, flat(a))] for v in x]))
    model = sm(0, a)
    for c, r in zip(beta, atoms):
        model = plus(model, r, c)
    return beta, model


def peel():
    atoms = [[[F(1), F(0)], [F(0), F(1)]], [[F(0), F(-1)], [F(1), F(0)]]]
    exact, _ = fit_basis([[F(4), F(-2)], [F(2), F(2)]], atoms)
    check(exact == [3, 2], 'orthogonal residual recovery')
    biased, _ = fit_basis([[F(4), F(-2)], [F(2), F(3)]], atoms)
    reject(biased == [3, 2], 'aligned noise')
    # Paired signed two-row readout. Matched random direction has covariance I.
    w = [1, -1]
    risk = dot(w, w)**2+dot(w, w)
    swap = (dot(w, w[::-1])-dot(w, w))**2
    check(risk == 6 and swap == 16, 'PRNG vs row mean')
    reject(risk > 8 or swap <= 8, 'identical interventions')
    check(dot(w, [1, 1]) == dot(w[::-1], [1, 1]) == 0, 'invariant readout')
    # Full gate x*h can be positive for x<0 despite a negative quartic.
    x = F(-1, 2)
    reject(x*(-(x+x*x)*x) <= 0, 'gate dissipation')
    n = 16
    rng = random.Random(904)
    turns = sm(0, eye(n))
    b = sm(0, eye(n))
    for i in range(0, n, 2):
        for j in range(2):
            b[i+j][i:i+2] = B(.7)[j]
            k = (i+2) % n
            turns[i+j][k+1-j] = turns[k+1-j][i+j] = 2*j-1
    atoms = [mm(sm(-1, b), a) for a in
             (eye(n), turns, [[1/n]*n for _ in range(n)], [[int(i == j == 0) for j in range(n)] for i in range(n)])]
    theta = [3., .4, .75, .6]
    target = reduce(plus, [sm(v, a) for v, a in zip(theta, atoms)])
    bulk = sm(.015, normal(n, rng))
    observed = plus(target, bulk)
    est, fitted = fit_basis(observed, atoms)
    _, proj = fit_basis(bulk, atoms)
    orth_noise = plus(bulk, proj, -1)
    clean, _ = fit_basis(plus(target, orth_noise), atoms)
    check(norm(sub(clean, theta)) < 1.e-12 and norm(sub(est, theta)) > 1.e-5, 'identifiability')
    print(f'FP plant fit |dtheta| iid={norm(sub(est, theta)):.4g} projected={norm(sub(clean, theta)):.3e}')
    # Empirical 99th percentile (nearest rank); RMS estimated anew for every draw.
    def edge(a):
        return 2*fn(a)/m.sqrt(n)
    null = []
    for _ in range(200):
        a = normal(n, rng)
        null.append(gram_eig(a)[0][0]/edge(a))
    threshold = sorted(null)[197]
    print(f'FP MP99/edge={threshold:.4f} trials=200; mean relative loss deltas over seeds 101,202,303')
    print('case         edgeRatio KS   r99     base     swap     perm     bulk     zero')
    reservoir = orth(normal(n, rng))
    heavy = matched([[rng.choice((-1, 1))*rng.paretovariate(1.4) for _ in range(n)]
                     for _ in range(n)], fn(bulk))
    blind = [[0.]*n for _ in range(n)]
    blind[0][-1] = fn(bulk)*10
    signal = sm(.2, atoms[2])
    locked = matched(normal(n, rng), m.sqrt(n))
    seeds = (101, 202, 303)
    def test(name, a, response, truth):
        denom = fn(truth)**2
        def loss(v):
            return delta(response(v), truth)**2/denom
        eig = gram_eig(a)
        z = sorted(x*n/fn(a) for x in flat(a))
        ks = max(abs((i+sh)/len(z)-.5*(1+m.erf(t/m.sqrt(2))))
                 for i, t in enumerate(z) for sh in (0, 1))
        keep = [q for s, q in eig if s > threshold*edge(a)]
        rank = len(keep)
        sig = mm(mm(a, tr(keep)), keep) if rank else sm(0, a)
        gram = mm(tr(a), a)
        check(max(norm(sub([dot(row, v) for row in gram], scale(s*s, v)))
                  for s, v in eig) < 1.e-12*fn(gram), 'Gram eigenresidual')
        left_basis = [unit([dot(r, q) for r in a]) for q in keep]
        tail = delta(a, sig)
        base = loss(a)
        results = []
        for seed in seeds:
            g = random.Random(seed)
            new = matched(normal(n, g), fn(a))
            perm = a[:]
            g.shuffle(perm)
            check(delta(mm(tr(perm), perm), mm(tr(a), a)) < 1.e-11, 'permuted Gram')
            u = orth(normal(n, g)[:n-rank], left_basis)
            v = orth(normal(n, g)[:n-rank], keep)
            rep = matched(mm(tr(u), v), tail)
            check(abs(fn(plus(sig, rep))-fn(a)) < 1.e-11, 'norm-matched swap')
            results.append([loss(t)-base for t in (new, perm, plus(sig, rep), sig)])
        ds = [mean(v) for v in tr(results)]
        print(f'{name:12} {eig[0][0]/edge(a):.3f} {ks:.3f} {rank:2}', *(f'{x:8.2g}' for x in [base]+ds))
        return rank, ds
    test('whole', observed, lambda a: a, target)
    test('iid-resid', plus(observed, fitted, -1), lambda a: plus(fitted, a), target)
    test('miss-rank1', plus(signal, bulk), lambda a: plus(target, plus(a, signal, -1)), target)
    test('heavy', heavy, lambda a: plus(target, a), target)
    rank, vals = test('null-col', blind, lambda a: plus(target, [r[:-1]+[0.] for r in a]), target)
    check(rank == 1 and vals[0] > .01 and abs(vals[1]) < 1.e-14, 'invisible direction')
    for name, a in [('orthogonal', reservoir), ('locked-iid', locked)]:
        rank, vals = test(name, a, lambda w: mm(tr(a), w), mm(tr(a), a))
        check(rank == 0 and min(vals[:2]) > .2, 'MP blind')
    # Reservoir retrain on coordinate basis under fixed full readout budget.
    # Rank bottleneck compared separately. Validation inputs never used for fitting.
    held = normal(n, random.Random(723))
    worst, flips = 0., 0
    for seed in seeds:
        g = matched(normal(n, random.Random(seed)), m.sqrt(n))
        readout = tr(solve(tr(g), eye(n)))
        out = mm(readout, mm(g, held))
        worst = max(worst, delta(out, held)/fn(held))
        flips += sum((a > 0) != (b > 0) for a, b in zip(flat(out), flat(held)))
    check(worst < 1.e-12 and not flips, 'test 3 generalization')
    # m=n/2, target first m inputs: original encoder works, random span misses it.
    enc = eye(n)[:n//2]
    err = []
    for seed in seeds:
        g = orth(normal(n, random.Random(seed))[:n//2])
        readout = mm(enc, tr(g))
        err.append((delta(mm(readout, g), enc)/fn(enc))**2)
    check(min(err) > .2, 'restricted span')
    print(f'FP reservoir refit max rel={worst:.3e} sign flips={flips}/768; rank8 population loss={mean(err):.4f}')


def main():
    check(sys.float_info.mant_dig == 53 and sys.float_info.radix == 2, 'binary64 required')
    exact_linear()
    exact_spheres()
    wall_test()
    settling()
    geometry()
    residuals()
    quaternion()
    hex_operators()
    peel()
    print(f'PASS rejected {len(negatives)} mutations/counterclaims ({len(set(negatives))} distinct)')


if __name__ == '__main__':
    main()

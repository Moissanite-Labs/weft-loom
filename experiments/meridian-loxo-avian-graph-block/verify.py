"""Independent finite differences, algebraic fixtures and failure cases."""
from fractions import Fraction as F
import numpy as np
import avian
import block
import geometry as geo
import graph
from native import Native


def check(cond, label):
    if not cond:
        raise AssertionError(label)


def error(a, b, tol=1e-11):
    z = float(np.max(np.abs(np.subtract(a, b))))
    check(z < tol, (z, tol))
    return z


def finite(fn, a, expected):
    val = np.zeros_like(a)
    h = 2e-6
    for i in np.ndindex(a.shape):
        old = a[i]
        a[i] = old+h
        pos = fn()
        a[i] = old-h
        neg = fn()
        a[i] = old
        val[i] = (pos-neg)/(2*h)
    return error(val, expected, 1e-6)


def gradients(rng, native):
    n, d = 7, 6
    x, g, f = (rng.normal(size=(n, k)) for k in (d, d, 5))
    ok = np.array([0.,1.,1.,0.,1.,1.,1.])
    p = block.initialize(d)
    p[0] = .13
    t = np.linspace(-1.5, 1.5, n)
    q = p[:d]
    beta, omega = np.split(q, 2)
    y = geo.transport(x, t, beta, omega)
    dx, dt, db, dw = geo.adjoint(x, t, beta, omega, g)
    vals = native.loxo(x, t, q, g)
    ref = (y, dx, dt, np.r_[db,dw])
    print("loxo parity", max(error(a,b) for a,b in zip(ref, vals)))
    for arm, fn, target in (
        ("numpy", lambda: geo.transport(x, t, beta, omega), ref),
        ("cpp", lambda: native.loxo(x, t, q), vals)):
        z = [finite(lambda: np.vdot(g, fn()), a, b) for a,b in zip((x,t,q), target[1:])]
        print("loxo", arm, "central x t params", *z)
    for mode in ("global","causal","local"):
        src = avian.neighbors(n, 3, mode, 1)
        unit = 1.7
        args = x, src, f, ok, p
        expected = block.backward(*args, g, unit)
        computed = native.backward(*args, g, unit)
        par = error(block.forward(*args, unit), native.forward(*args, unit))
        print(mode, "parity", max(par, *(error(a,b) for a,b in zip(expected,computed))))
        for arm, model, grad in (("numpy",block,expected), ("cpp",native,computed)):
            loss = lambda: np.vdot(g, model.forward(*args, unit))
            z = [finite(loss, a, b) for a,b in zip((x,p,f), grad)]
            print(mode, arm, "central x params features", *z)
    check(np.all(computed[2][ok==0] == 0), "masked feature gradient")


def chart():
    q = np.array([[.7, -.2]])
    a, w = np.array([.2]), np.array([1.4])
    t1, t2 = np.array([.75]), np.array([-2.5])
    def op(x,t):
        return geo.transport(x,t,a,w)
    error(op(op(q,t1),t2), op(q,t1+t2))
    error(op(op(q,t1),-t1), q)
    error(op(q,75/100), op(q,750/1000))
    z, h = 0.7-.2j, 1.1
    p, r = -.3+.5j, 4.3
    def invariant(z,h,p,r):
        return 1+(abs(z-p)**2+(h-r)**2)/(2*h*r)
    m = geo.upper_half(z,h,t1,a,w)
    s = geo.upper_half(p,r,t1,a,w)
    error(invariant(*m,*s), invariant(z,h,p,r))
    error(m[0], op(q,t1)[0] @ np.array([1, 1j]))
    log_r, angle = np.log(abs(z))-a*a*t1, np.angle(z)+w*t1
    point = geo.sphere(log_r, angle)
    error((point[:,0]+1j*point[:,1])/(1-point[:,2]), m[0])
    tails = geo.sphere(np.array([-2000.,0.,2000.]), 0.)
    error(np.linalg.norm(tails, axis=1), 1)
    lags = np.arange(8193)
    gain = np.linalg.norm(op(np.tile(q,(8193,1)),lags/64), axis=1)
    check(np.all(np.diff(gain)<0), "strict radial decay")
    # A single 1-radian rotary pair recurs at 710 (~113 full turns).
    print("lag 710 RoPE chord", abs(np.exp(710j)-1),
          "loxo gain", float(np.exp(-.04*710/64)))
    print("chart, lift, inverse, rescaling, pole and monotonicity checks passed")


def topology(rng):
    count = 0
    for n in range(1,40):
        for k in (2,3,4,7):
            src = avian.neighbors(n,k)
            p = avian.sync(np.eye(n),src)
            error(p.sum(0),1.)
            error(p.sum(1),1.)
            check(np.linalg.norm(p,2) <= 1+1e-12, "spectral bound")
            z, causal, power, stage = np.eye(n), np.eye(n), 1, 0
            while power < n:
                check(np.any(z==0), "early reach")
                z = p @ z
                causal = avian.sync(causal, avian.neighbors(n,k,"causal",stage))
                stage += 1
                power *= k
            check(np.all(z>0), "incomplete reach")
            check(np.max(z)-np.min(z) <= 1/power+1e-12, "balance")
            error(causal, np.tri(n)/power)
            count += 1
    for n in (2,8,32):
        m = avian.multiscale(np.eye(n))
        error(m,m.T)
        error(m.sum(0),1.)
        check(np.linalg.eigvalsh(m)[0] > 0, "tree PSD")
        cov = m @ m.T
        c = np.array([cov[0,2**j] for j in range(n.bit_length()-1)])
        check(np.all(c>0) and np.all(np.diff(c)<0), "nested correlation")
    n, d = 17, 8
    x, p = rng.normal(size=(n,d)), block.initialize(d)
    word = np.array([rng.permutation(5) for _ in range(n)])
    for stage in range(5):
        def causal(length):
            return block.run(x[:length], graph.Word(word[:length]),
                             avian.neighbors(length,2,"causal",stage),p)[0]
        full = causal(n)
        for length in range(1,n):
            error(causal(length),full[:length])
        x = full
    print(count, "small graphs, tree covariance and 80 prefix tests passed")


def graphs(rng, native):
    r = graph.Sparse(2, ((0,1,F(2,3)), (1,1,F(-7,5))), graph.Q)
    check(r.step([F(9,2),F(5,7)]) == [0,2], "rational semiring")
    b = graph.Sparse(2, ((0,1,1), (1,1,1)), graph.GF2)
    check(b.step([1,1]) == [0,0], "GF2")
    check(graph.Sparse(2, ((0,1,3), (1,1,7)), graph.Semiring(np.inf,min,int.__add__))
          .step([8,2]) == [np.inf,9], "min plus")
    for n in (1,2,5,17,129):
        u = rng.integers(n,size=n)
        ref = np.arange(n)
        for h in range(32):
            job = graph.Pointers(u,h)
            for engine in (None,native):
                error(graph.execute(job, engine).exact,ref)
            ref = u[ref]
        edges = rng.integers(n,size=(3*n,2))
        bits = rng.integers(2,size=3*n)
        demand = np.bincount(edges[bits==1].ravel(),minlength=n)%2
        jobs = [graph.Chain(edges,bits,demand), graph.Pointers(u,11),
                graph.Digits(rng.integers(10,size=(n,2))),
                graph.Word(np.array([rng.permutation(5) for _ in range(n)]))]
        for job in jobs:
            args = rng.normal(size=(n,6)), job, avian.neighbors(n), block.initialize(6)
            a, b = block.run(*args), block.run(*args,native=native)
            error(a[0], b[0])
            error(a[1].exact, b[1].exact)
            check(np.all(a[1].valid), "valid program rejected")
    # A bad chain must contribute zero. A valid but irrelevant word still passes.
    bad = graph.Chain([[0,1]],[1],[0,0])
    x, src, p = np.zeros((2,6)), avian.neighbors(2), block.initialize(6)
    error(block.run(x,bad,src,p,native=native)[0],x)
    ids = np.tile(np.arange(5), (2,1))
    check(np.any(block.run(x,graph.Word(ids),src,p)[0]), "relevance counterexample")
    for job in (graph.Pointers([1],2), graph.Pointers([0],-1),
                graph.Word([[1,1,1,1,1]]), graph.Digits([[10,0]]),
                graph.Chain([[0,1]],[2],[0,0]), graph.Chain([[0,2]],[0],[0,0])):
        try:
            graph.execute(job,native)
        except ValueError:
            continue
        raise AssertionError("bad packet accepted")
    print("typed graph, malformed inputs, decoy and rejection checks passed")


def train(rng, native):
    # Fit all continuous parameters to the outputs of another block.
    x = rng.normal(size=(32, 8))
    src = avian.neighbors(32)
    f = graph.execute(graph.Word(np.array([rng.permutation(5) for _ in x])))
    args = x, src, f.features, f.valid
    target = block.forward(*args, block.initialize(8,11), unit=4.)
    losses = []
    for engine in (block, native):
        p = block.initialize(8,7)
        m, v = np.zeros_like(p), np.zeros_like(p)
        for i in range(1, 151):
            diff = engine.forward(*args,p,4.)-target
            loss = np.mean(diff**2)
            if i == 1:
                start = loss
            grad = engine.backward(*args,p,2*diff/diff.size,4.)[1]
            m = .9*m + .1*grad
            v = .999*v + .001*grad**2
            p -= .02*(m/(1-.9**i))/(np.sqrt(v/(1-.999**i))+1e-8)
        check(loss < .05*start, "fit failed")
        losses.append(loss)
        print("teacher fit MSE", start, loss)
    error(*losses,1e-7)


if __name__ == "__main__":
    rng = np.random.default_rng(42)
    native = Native()
    gradients(rng,native)
    chart()
    topology(rng)
    graphs(rng,native)
    train(rng,native)

    x = rng.normal(size=(128,16))
    src = avian.neighbors(128,4,"causal",1)
    w = graph.Word(np.array([rng.permutation(5) for _ in x]))
    y, _ = block.run(x,w,src,block.initialize(16),native=native)
    cache = block.LastLayer(y,rng.normal(size=(16,8)))
    k = cache.keys
    v = k @ np.kron(np.eye(4),np.array([[0.,1.],[-1.,0.]]))
    for scale in (0., 1., 100.):
        for rows in ([0], [5, 6, 7, 5], np.arange(128)):
            q = scale*rng.normal(size=8)
            logits = k[rows] @ q / np.sqrt(8)
            weights = np.exp(logits-logits.max())
            ref = weights @ v[rows] / weights.sum()
            for arm in (None,native):
                error(cache.read(q,rows,arm),ref)
    print("tied last layer bytes",k.nbytes,"explicit K,V", k.nbytes+v.nbytes)

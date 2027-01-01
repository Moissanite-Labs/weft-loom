"""CPU experiments. Run with --time to collect timings, or omit for exact replay."""
import os
for var in ("OMP_NUM_THREADS", "MKL_NUM_THREADS", "OPENBLAS_NUM_THREADS", "NUMEXPR_NUM_THREADS"):
    os.environ[var] = "4"
os.environ["CUDA_VISIBLE_DEVICES"] = ""
import argparse
import hashlib
import itertools
import json
import math
from pathlib import Path
from time import perf_counter_ns

import numpy as np
import scipy
from scipy import sparse
from scipy.spatial.distance import cdist
from scipy.special import softmax
import torch
torch.set_num_threads(4)
torch.set_num_interop_threads(1)
torch.use_deterministic_algorithms(True)

SEEDS = range(8)
MODES = ["heat", "over", "critical", "under", "free"]
SIZES = (16, 32, 64, 128)


def require(test, message):
    if not test:
        raise ArithmeticError(message)


def rng(*keys):
    return np.random.default_rng(np.random.SeedSequence(keys))


def stencil(kind, L):
    dim = 2 if kind == "grid" else 1
    n = {"grid": (L // 2 + 1)**2, "ring": 2 * L}.get(kind, L + 1)
    ix = np.arange(n)
    source = 0
    target = 3 * L // 4
    if kind == "ring":
        ids = np.stack([(ix-1) % n, (ix+1) % n], 1)
    elif kind == "grid":
        w = L // 2 + 1
        target = 3 * L // 8 * (w + 1)
        ids = np.stack([np.where(ix % w, ix-1, ix), np.where((ix+1) % w, ix+1, ix),
                        np.where(ix >= w, ix-w, ix), np.where(ix+w < n, ix+w, ix)], 1)
    else:
        ids = np.stack([np.maximum(ix-1, 0), np.minimum(ix+1, n-1)], 1)
    degree = 2 * dim
    pi = np.ones(n)
    if kind == "attention":
        # A tied local self-attention head. Static two-coordinate keys and queries.
        ids = np.column_stack([ids, ix])
        theta = 0.47 * ix + 0.3 * np.sin(ix)
        q = np.column_stack((np.cos(theta), np.sin(theta)))
        scores = (q[:, None, :] * q[ids]).sum(2)
        pi = np.exp(scores).sum(1)
        weights = softmax(scores, axis=1)
        P = np.zeros((n, n))
        np.add.at(P, (ix[:, None], ids), weights)
        sym = np.sqrt(pi[:, None] / pi[None, :]) * P
        require(np.allclose(sym, sym.T), "static attention reversibility")
        lam = np.linalg.eigvalsh(degree * (np.eye(n)-sym))[1]
        weights *= degree
    else:
        m = (L//2 + 1) if dim == 2 else n
        lam = 2 - 2*math.cos((2 if kind == "ring" else 1) * math.pi / m)
        weights = np.ones_like(ids, dtype=float)
    return n, dim, source, target, ids, weights, pi, float(lam)


def propagate(kind, L):
    n, dim, s, t, ids, weights, pi, lam = stencil(kind, L)
    dt = 0.88 / math.sqrt(dim)
    crit = 2 * math.sqrt(lam)
    rates = [None, 6., crit, 0.35*crit, 0.]
    coeff = []
    degree = 2 * dim
    D = 0.4 / dim
    for rate in rates:
        if rate is None:
            coeff.append((1-degree*D, D, 0.))
        else:
            d = rate * dt / 2
            coeff.append(((2-degree*dt**2)/(1+d), dt**2/(1+d), (d-1)/(1+d)))
    a, b, c = torch.tensor(coeff, dtype=torch.float64).T
    # Two columns of the propagator per mode. Reversibility recovers its adjoint.
    x = torch.zeros((n, 2, len(rates)), dtype=torch.float64)
    x[s, 0], x[t, 1] = 1., 1.
    prev = x
    responses = []
    idx = torch.from_numpy(ids)
    wt = torch.from_numpy(weights)[:, :, None, None]
    slots = ids.shape[1]
    heat_depth = L * (2*slots+4) // (2*slots+2)
    for step in range(1, 2*L + 1):
        agg = (x[idx] * wt).sum(1)
        x, prev = a*x + b*agg + c*prev, x
        responses.append(x[t, 0].numpy().copy())
        if step == L:
            state = x.numpy().copy()
        if step == heat_depth:
            fast_row = x[:, 1, 0].numpy().copy() * pi / pi[t]
    row = state[:, 1] * (pi / pi[t])[:, None]
    require(np.max(np.abs(row[s] - state[t, 0])) < 1e-11, "adjoint mismatch")
    trace = np.stack(responses)
    # Continue slow modes for crossing diagnostics only. No extra task steps.
    H = sparse.csr_matrix((weights.ravel(), (np.repeat(np.arange(n), ids.shape[1]),
                                             ids.ravel())), shape=(n, n))
    extra = [[], []]
    for j in (0, 1):
        u, old = x[:, 0, j].numpy(), prev[:, 0, j].numpy()
        if trace[:, j].max() < .5/n:
            aa, bb, cc = coeff[j]
            for _ in range(4*L*L - 2*L):
                u, old = aa*u + bb*(H @ u) + cc*old, u
                extra[j].append(u[t])
                if u[t] >= .5/n:
                    break
    flops = n * L * (2*ids.shape[1]-1+5)
    meta = []
    for j, mode in enumerate(MODES):
        seq = np.r_[trace[:, j], extra[j]] if j < 2 else trace[:, j]
        hits = np.flatnonzero(seq >= .5/n)
        strong = np.flatnonzero(trace[:, j] >= .01)
        meta.append(dict(method=mode, n=n, diameter=L, graph=kind, distance=3*L//4,
                         rate=rates[j], gap=lam, dt=dt if j else None,
                         arrival=int(hits[0]+1) if hits.size else None, observed=len(seq),
                         arrival_001=int(strong[0]+1) if strong.size else None,
                         flops=flops, signal=float(row[s, j]), grad_norm=float(np.linalg.norm(row[:, j])),
                         impulse_norm=float(np.linalg.norm(state[:, 0, j])),
                         late_residual=float(np.linalg.norm(x[:, 0, j].numpy()-pi[s]/pi.sum())),
                         late_negative=float(np.mean(trace[L:, j] < 0))))
    return meta, np.column_stack((row, fast_row)), heat_depth, n * heat_depth * (2*slots+2)


def b1():
    rows = []
    for gi, graph in enumerate(("chain", "ring", "grid", "attention")):
        for L in SIZES:
            meta, row, depth, cost = propagate(graph, L)
            for seed in SEEDS:
                g = rng(1, gi, L, seed)
                y = g.choice([-1., 1.], 320)
                noise = .08 * g.normal(size=(len(y), len(row))) @ row
                out = noise + y[:, None]*row[0]
                # One fitted scalar per mode, 64 calibration and 256 held-out packets.
                head = (y[:64] @ out[:64]) / (1e-12 + np.sum(out[:64]**2, axis=0))
                for j, base in enumerate(meta):
                    acc = lambda z: float(np.mean((z >= 0) == (y[64:] > 0)))
                    snr = abs(row[0, j]) / np.std(noise[64:, j], ddof=1)
                    budget = {} if j else dict(optimised_flops=cost, optimised_depth=depth,
                                               optimised_accuracy=acc(out[64:, -1]*head[-1]))
                    rows.append(dict(base, **budget, seed=seed, head=float(head[j]), snr=float(snr),
                                     accuracy=acc(out[64:, j]*head[j]), raw=acc(out[64:, j])))
    return rows


def gap(mask):
    union = (mask | mask.T).astype(float)
    return float(max(0., np.linalg.eigvalsh(np.diag(union.sum(1))-union)[1]))


def b2():
    rows = []
    n, width = 128, 48
    for seed in SEEDS:
        g = rng(2, seed)
        xyz = g.random((n, 3))
        dist = cdist(xyz, xyz)
        np.fill_diagonal(dist, np.inf)
        order = np.argsort(dist, axis=1, kind="stable")
        radius = float(np.partition(dist.ravel(), n*7-1)[n*7-1])
        # Random planar label fields with independent noisy values.
        normal = g.normal(size=(3, width))
        field = (xyz - .5) @ normal
        values = field + .65*g.normal(size=field.shape)
        for axis in ("scale", "temperature"):
            for scale in (.1, .3, 1., 3., 10.):
                z = (dist / radius)**2
                cost = scale**2*z if axis == "scale" else z/scale
                for k in (3, 6, 7, 12, 24, 0):
                    mask = cost <= 1 if k == 0 else np.zeros((n, n), dtype=bool)
                    if k:
                        np.put_along_axis(mask, np.argsort(cost, axis=1, kind="stable")[:, :k], True, 1)
                        require(np.all(np.take_along_axis(mask, order[:, :k], 1)), "rank changed")
                    # Empty rows abstain and receive half credit.
                    empty = mask.sum(1) == 0
                    scores = np.where(mask, -cost, -np.inf)
                    scores[empty, 0] = 0.
                    attn = softmax(scores, axis=1)
                    attn[empty] = 0.
                    pred = attn @ values
                    accuracy = lambda p: float(np.mean(np.where(empty[:, None], .5,
                                                                 (p > 0) == (field > 0))))
                    m = int(mask.sum())
                    sparse_pred = sparse.csr_matrix(attn) @ values
                    require(np.max(np.abs(pred-sparse_pred)) < 1e-12, "sparse contraction")
                    rows.append(dict(seed=seed, axis=axis, scale=scale, k=k, radius=radius,
                                     edges=m, empty=int(empty.sum()), gap=gap(mask),
                                     components=int(sparse.csgraph.connected_components(
                                         sparse.csr_matrix(mask), directed=False, return_labels=False)),
                                     one_way=int(np.sum(mask & ~mask.T)), accuracy=accuracy(pred),
                                     mean_peak=float(attn.max(1).mean()), flops=2*m*width,
                                     matched_flops=2*n*n*width))
    return rows


def b3(timed):
    rows = []
    width = 16
    for n in (128, 256, 512, 1024, 2048):
        ix = np.arange(n)
        def window(k):
            offsets = np.r_[np.arange(-k//2, 0), np.arange(1, k//2+1)]
            targets = ((ix[:, None]+offsets) % n).ravel()
            return sparse.csr_matrix((np.full(n*k, 1/k), (np.repeat(ix, k), targets)), (n, n))
        short, near = window(2), window(8)
        h = np.ones((n, 1))
        v = h.T / n
        a2, a8, mean = short.toarray(), near.toarray(), h @ v
        swap = np.roll(np.eye(n), n//2, axis=0)
        for seed in SEEDS:
            g = rng(3, n, seed)
            y = g.choice([-1, 1], (1, width))
            x = .18*y + g.normal(size=(n, width))
            z = g.normal(size=x.shape)
            detail = near @ z
            stress = np.roll(x, n//2, axis=0)
            funcs = {
                "local2": (lambda: (short @ x, near @ z), a2, 10),
                "local8": (lambda: (near @ x, near @ z), a8, 16),
                "hybrid": (lambda: (h @ (v @ x), near @ z), mean, 10),
                "full": (lambda: (mean @ x, a8 @ z), mean, 2*n)}
            names = list(funcs)
            g.shuffle(names)
            for name in names:
                op, reference, work = funcs[name]
                first, second = op()
                # Dense execution of each mask with an identical contraction budget.
                err = max(float(np.max(np.abs(first-reference @ x))),
                          float(np.max(np.abs(second-a8 @ z))))
                require(err < 1e-11, "dense mask mismatch")
                samples = []
                if timed:
                    op()
                    for _ in range(7):
                        start = perf_counter_ns()
                        op()
                        samples.append(perf_counter_ns()-start)
                good = (first > 0) == (y > 0)
                fine = (second > 0) == (detail > 0)
                # In the stress task full changes its global head to a permutation.
                outlier = swap @ x if name == "full" else first
                rows.append(dict(seed=seed, n=n, method=name,
                                 consensus=float(good.mean()), detail=float(fine.mean()),
                                 joint=float((good & fine).mean()), max_error=err,
                                 stress=float(np.mean((outlier > 0) == (stress > 0))),
                                 flops=2*width*n*work, matched_flops=4*width*n*n,
                                 samples_ns=samples))
    return rows


def schedule(t):
    p, jobs = t.shape
    f = np.zeros((p+1, jobs+1))
    barriers = np.zeros(p+jobs-1)
    for i in range(p):
        for j in range(jobs):
            f[i+1, j+1] = max(f[i, j+1], f[i+1, j]) + t[i, j]
            barriers[i+j] = max(barriers[i+j], t[i, j])
    wave = float(f[-1, -1])
    sync = float(barriers.sum())
    require(wave <= sync + 1e-9, "invalid precedence bound")
    return wave, sync, float(f[-1, 1]), float(barriers[:p].sum())


def two_slot(t):
    f, w = 0., [0., 0.]
    for fetch, write in t.T:
        f = max(f, w[-2]) + fetch
        w.append(max(w[-1], f) + write)
    return float(w[-1])


def b4():
    rows, kernels = [], []
    k, alpha = .37, .09
    omega = math.sqrt(k*k-alpha*alpha)
    eta = 2*k*alpha/omega
    q = np.sqrt(omega**2+1j*eta*omega)
    lag = np.arange(128)
    green = 1j/(2*q) * np.exp(1j*q*lag)
    z = green/green[0]
    err = float(np.max(np.abs(z-np.exp((-alpha+1j*k)*lag))))
    require(err < 1e-13, "Green normalisation")
    for seed in SEEDS:
        for jitter in (0., .25, .75):
            g = rng(4, seed)
            speed = np.array([1., 1.4, .8, 1.15, 1.55, .7, 1.2, .9])
            t = speed[:, None]*np.exp(jitter*g.normal(size=(8, 128))-jitter**2/2)
            wave, sync, first, waited = schedule(t)
            if jitter == 0:
                require(abs(wave-speed.sum()-127*speed.max()) < 1e-9, "fixed pipeline")
            bounded = two_slot(t[:2])
            free = schedule(t[:2])[0]
            require(bounded+1e-9 >= free, "credit constraint")
            rows.append(dict(seed=seed, jitter=jitter, wave=wave, barrier=sync,
                             serial=float(t.sum()), work=1024, gain=sync/wave,
                             first=first, first_barrier=waited, wave_rate=128/wave,
                             barrier_rate=128/sync, two_slot=bounded, unlimited_pair=free))
        g = rng(5, seed)
        y = g.choice([-1., 1.], 512)
        noise = g.normal(size=(512, len(lag)))
        for task, template in (("packet", np.cos(k*lag)*np.exp(-alpha*lag)),
                               ("steady", np.ones(len(lag))), ("tone", np.cos(k*lag))):
            x = .43*y[:, None]*template+noise
            for name, weight in (("green", z.real), ("decay", np.exp(-alpha*lag)),
                                 ("phase", np.cos(k*lag))):
                w = weight/np.linalg.norm(weight)
                score = x @ w
                kernels.append(dict(seed=seed, task=task, method=name,
                                    accuracy=float(np.mean((score > 0) == (y > 0))),
                                    margin=float(np.mean(score*y)), flops=2*x.size))
    return rows, kernels, dict(k=k, alpha=alpha, omega=omega, eta=eta, max_error=err)


def holm(tests):
    out = []
    signs = np.array(list(itertools.product((-1., 1.), repeat=len(SEEDS))))
    for label, deltas in tests.items():
        d = np.array(deltas)
        p = np.mean(np.abs(signs @ d) >= abs(d.sum())-1.e-12)
        out.append(dict(test=label, paired=deltas, effect=float(d.mean()), p=float(p)))
    prev = 0.
    for j, row in enumerate(sorted(out, key=lambda x: x["p"])):
        prev = min(1., max(prev, (len(out)-j)*row["p"]))
        row["holm"] = prev
    return out


def tests(data):
    def values(key, metric, **filters):
        def matches(r):
            return all(r[k] in v if isinstance(v, tuple) else r[k] == v
                       for k, v in filters.items())
        return np.array([np.mean([r[metric] for r in data[key]
                                  if r["seed"] == s and matches(r)]) for s in SEEDS])
    def diff(key, metric, a, b, **kw):
        return (values(key, metric, method=a, **kw)-values(key, metric, method=b, **kw)).tolist()
    def shifts(k):
        return values("b2", "accuracy", k=k, scale=(.1, 10.))
    return holm({
        "routing_under_minus_heat": diff("b1", "accuracy", "under", "heat"),
        "extremes_top7_minus_threshold": (shifts(7)-shifts(0)).tolist(),
        "joint_hybrid_minus_local2": diff("b3", "joint", "hybrid", "local2"),
        "gain_minus_one_jitter075": (values("b4", "gain", jitter=.75)-1.).tolist(),
        "packet_green_minus_decay": diff("kernel", "accuracy", "green", "decay", task="packet"),
        "packet_green_minus_phase": diff("kernel", "accuracy", "green", "phase", task="packet")})


def canonical(data):
    return json.dumps(data, allow_nan=False, sort_keys=True, separators=(",", ":"))


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--time", action="store_true")
    ap.add_argument("--out", type=Path)
    args = ap.parse_args()
    data = dict(b1=b1(), b2=b2(), b3=b3(args.time))
    data["b4"], data["kernel"], data["green"] = b4()
    data["holm"] = tests(data)
    data["environment"] = dict(numpy=np.__version__, scipy=scipy.__version__,
                               torch=str(torch.__version__), threads=torch.get_num_threads(),
                               device="cpu", seeds=list(SEEDS))
    if args.out:
        args.out.write_text(json.dumps(data, sort_keys=True, indent=2, allow_nan=False)+"\n")
    for row in data["b3"]:
        row["samples_ns"] = []
    print(hashlib.sha256(canonical(data).encode()).hexdigest())


if __name__ == "__main__":
    main()

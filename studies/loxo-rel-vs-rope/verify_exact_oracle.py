"""Check exact identities, floating point behaviour, decoder and all paired tests."""
import os
for name in ("OMP_NUM_THREADS", "MKL_NUM_THREADS", "OPENBLAS_NUM_THREADS"):
    os.environ[name] = "4"
os.environ["CUDA_VISIBLE_DEVICES"] = ""
import ast
from fractions import Fraction as F
import itertools
import json
import math
from pathlib import Path
import runpy
import numpy as np
import torch

ROOT = Path(__file__).resolve().parent
bench = runpy.run_path(str(ROOT/"run_benchmark.py"))


def require(ok, message):
    if not ok:
        raise AssertionError(message)


def rotate(c, s, x, y):
    return c*x-s*y, s*x+c*y


def event(v, steps):
    t, z, x, y = v
    sign = 1 if steps >= 0 else -1
    for _ in range(abs(steps)):
        t, z = F(5, 4)*t+sign*F(3, 4)*z, sign*F(3, 4)*t+F(5, 4)*z
        x, y = rotate(F(3, 5), sign*F(4, 5), x, y)
    return t, z, x, y


def dot(p, q):
    return sum(a*b for a, b in zip(p, q, strict=True))


def eta(p, q):
    return 2*p[0]*q[0]-dot(p, q)


def exact():
    p = (5, 2, -1, 3)
    q = (2, -1, 5, 0)
    for m, n in itertools.product(range(-8, 9), repeat=2):
        a, b = event(p, m), event(q, n)
        r = event(q, n-m)
        require(eta(a, b) == eta(p, r), "boost and rotation")
        require(event(a, n) == event(p, m+n), "composition")
        require(eta(a, a) == eta(p, p), "determinant")
        require(a[0]+a[1] == F(2)**m*(p[0]+p[1]), "light coordinate")
        require(F(2)**(-m)*F(2)**n*dot(a[2:], b[2:]) ==
                F(2)**(n-m)*dot(p[2:], r[2:]), "paired transport")
    # A recurrent unnormalised bilinear read with scalar values.
    state = (0, 0)
    for m in range(25):
        v = m % 5 - 2
        state = tuple(x*v+y/2 for x, y in zip(q[2:], rotate(F(3, 5), F(-4, 5), *state)))
        dense = sum(F(2)**(n-m)*dot(p[2:], event(q, n-m)[2:])*(n % 5 - 2)
                    for n in range(m+1))
        require(dense == dot(p[2:], state), "stable recurrence")
    # A real meridian in a complex projective chart.
    def sphere(z):
        return (2*z/(1+z*z), (z*z-1)/(z*z+1))
    def ratio(z):
        a, b, c, d = z
        return (a-c)*(b-d)/((a-d)*(b-c))
    z = list(map(F, [0, 1, 2, 5]))
    require(ratio(z) == ratio([(3*t+1)/(2*t+1) for t in z]), "cross ratio")
    require(dot(sphere(z[0]), sphere(z[1])) == 0 and
            dot(sphere(z[0]), sphere(z[2])) == F(-3, 5), "sphere obstruction")
    require(F(2, 5)**2 != F(2, 17), "squared envelope")
    require(F(1, 2)**4*3 < 1 < 3, "suppression")
    require(F(1, 2)**4*3 < 2 < 3, "lost target")
    # A fixed ranking that no non-negative linear slope can recover.
    amplitudes = (F(9, 10), F(2), F(7))
    a, target, far = amplitudes
    require((far-target)/4 > target-a, "incompatible slopes")
    for anchor in (F(0), F(1, 100)):
        scores = [v*(anchor+(1-anchor)*F(1, 2)**d)
                  for v, d in zip(amplitudes, (0, 1, 5))]
        require(scores[1] > max(scores[0], scores[2]), "strict retrieval")
    # The two spinor envelopes have constant squared sum, variable determinant.
    def squared_envelopes(d):
        t = F(4)**d
        return 2/(1+t), 2*t/(1+t)
    for d in range(1, 16):
        x, y = squared_envelopes(d)
        require(x+y == 2 and x*y < 1 and x/y == F(4)**(-d), "projective envelope")
        require(squared_envelopes(2*d)[0] != x*x, "non-multiplicative lift")
    print("Exact checks passed for 289 position pairs and 25 recurrent reads")


def numerical():
    for dt in (torch.float16, torch.bfloat16, torch.float32, torch.float64):
        print(str(dt), "exp(+/-100)", torch.tensor([100., -100.], dtype=dt).exp().tolist())
    for dt in (np.float32, np.float64):
        v = np.array([5., 10., 20.], dtype=dt)
        print(dt.__name__, "cosh^2-sinh^2", (np.cosh(v)**2-np.sinh(v)**2).tolist())
    require(torch.isinf(torch.exp(torch.tensor(100.))).item(), "binary32 overflow")
    require(torch.exp(torch.tensor(-100., dtype=torch.float16)).item() == 0, "binary16 zero")
    # The same lag 1 at two large absolute positions.
    a = -.01
    rel = math.exp(a)
    recentred = math.exp(.5*a)*math.exp(.5*a)
    require(abs(rel-recentred) < 1e-15, "centred scale")
    print("Same lag at 10000 and 9999", format(recentred, ".12g"))
    for r in (.5, .8, .95):
        for x in (0., .25, 1., math.pi):
            z = r*np.exp(1j*x)
            g = sum(z**n for n in range(1024))
            require(abs((1-r)**2*abs(g)**2 -
                        (1-r)**2/((1-r)**2+2*r*(1-math.cos(x)))) < 1e-12, "spectrum")


def matrix(model, h, j, d, f):
    # Independent 2 by 2 construction, in the absolute query frame.
    freq = [1., .1, .01, .001][j]
    scale = 1/math.sqrt(8)
    if model == "NoPE":
        return np.eye(2)*scale
    if model == "YaRN-RoPE":
        g = max(0, min(1, (24*freq/(2*math.pi)-1)/31))
        freq *= g + (1-g)/f
        scale *= (1+.1*math.log(f))**2
    if model in ("Loxo-Rel-Pure", "Loxo-Rel-Hybrid"):
        if model == "Loxo-Rel-Pure" or h < 2:
            scale *= math.exp(-d*2**(-2-h))
    if model == "Lorentz":
        if j % 2 == 0:
            r = [.012, .008, .004, .002][h]*d
            c, s = math.cosh(r), math.sinh(r)
            return np.array([[c, -s], [s, -c]])*scale
        scale = -scale
    c, s = math.cos(freq*d), math.sin(freq*d)
    return np.array([[c, s], [-s, c]])*scale


def implementation():
    count = 0
    for model, f in itertools.product(bench["MODELS"], (1, 2, 4, 6)):
        length = 24*f
        diag, off, bias = (t.numpy() for t in bench["coefficients"](model, length))
        for i, h in itertools.product(range(length), range(4)):
            d = length-1-i
            b = -d*4**(-h-1) if model == "RoPE+ALiBi" else 0
            require(bias[i, h] == b, "bias")
            for j in range(4):
                a, u = diag[i, h, 2*j:2*j+2]
                v, w = off[i, h, 2*j:2*j+2]
                err = abs(np.array([[a, v], [w, u]])-matrix(model, h, j, d, f))
                require(err.max() < 1.e-7, (model, h, j, d, err.max()))
                count += 1
    print("Checked", count, "rotary, identity and Lorentz blocks")
    # Compare with a full causal pass including all queries and explicit mask.
    for model in bench["MODELS"]:
        torch.manual_seed(8)
        net = bench["Decoder"]("joint").double()
        ids, targets = bench["sample"](torch.Generator().manual_seed(99), "joint", 5, 24)
        require(torch.equal(targets[:, 1], ids[:, 0]-8), "needle label")
        for row, y in zip(ids, targets):
            require(row[-3-3*(row[-1]-16)] == y[0], "offset label")
        tab = bench["coefficients"](model, 24)
        fast = net(ids, tab)
        x = net.emb(ids)
        q, k, v = [u.reshape(5, 24, 4, 8) for u in net.qkv(net.norm(x)).chunk(3, -1)]
        d = torch.arange(24)[:, None]-torch.arange(24)
        diag, off, bias = (t[23-d.clamp_min(0)] for t in tab)
        swapped = k[..., [1, 0, 3, 2, 5, 4, 7, 6]]
        score = (q[:, :, None]*(k[:, None]*diag+swapped[:, None]*off)).sum(-1)+bias
        prob = score.masked_fill((d < 0)[..., None], -math.inf).softmax(2)
        x = x + net.proj(torch.einsum("bqkh,bkhd->bqhd", prob, v).flatten(2))
        full = net.read(x+net.ff(x))[:, -1].reshape(5, 2, 8)
        require((full-fast).abs().max() < 1e-12, "causal logits")
        for a, b in zip(*(torch.autograd.grad(t.square().sum(), tuple(net.parameters()))
                          for t in (fast, full)), strict=True):
            require((a-b).abs().max() < 1e-11, "causal gradients")
    print("Seven dense causal forward and backward comparisons passed")


def statistics(path):
    obj = json.loads(path.read_text(encoding="utf-8"))
    cfg, data, rows = obj["config"], obj["records"], obj["comparisons"]
    models = bench["MODELS"]
    require(cfg["seeds"] == list(range(39200, 39216)), "seed set")
    require(cfg["models"] == list(models), "model set")
    require(len(rows) == 252, "comparison count")
    hit = {}
    for task, f, a, b in itertools.product(bench["TASKS"], (1, 2, 4, 6), models, models):
        if models.index(a) >= models.index(b):
            continue
        ds, ls = [], []
        for seed in data[task]:
            x, y = (seed[m][str(f)] for m in (a, b))
            for r in (x, y):
                require(0 <= r["hits"] <= 512 and r["accuracy"] == r["hits"]/512, "accuracy")
                require(r["hits"] <= min(r["component_hits"]) and
                        sum(r["component_hits"])-512*(len(r["component_hits"])-1)
                        <= r["hits"], "joint bounds")
                require(math.isfinite(r["loss"]) and 0 <= r["loss"] and
                        abs(r["loss"]-np.mean(r["component_loss"])) < 1.e-10, "loss")
            ds.append(x["hits"]-y["hits"])
            ls.append(F(x["loss"])-F(y["loss"]))
        require(len(ds) == 16, "records")
        hit[task, f, a, b] = ds, ls
    # Enumerate fair sign strings by popcount, independently of binomial sums.
    by_n = {}
    for i in range(17):
        counts = [j.bit_count() for j in range(2**i)]
        by_n[i] = [F(sum(abs(2*k-i) >= abs(2*w-i) for k in counts), 2**i)
                   for w in range(i+1)]
    ps = []
    for r in rows:
        ds, ls = hit.pop((r["task"], r["factor"], r["a"], r["b"]))
        require(ds == r["hits_a_minus_b"] and [F(d, 512) for d in ds] ==
                list(map(F, r["accuracy_diff"])) and ls == list(map(F, r["loss_diff"])), "pairing")
        require(F(sum(ds), 8192) == F(r["mean_diff"]), "mean")
        w, t = sum(x > 0 for x in ds), ds.count(0)
        require((w, t, 16-w-t) == (r["wins"], r["ties"], r["losses"]), "sign counts")
        p = by_n[16-t][w]
        require(F(r["p_sign"]) == p, "raw p")
        ps.append(p)
    require(not hit, "unreported hypotheses")
    factors = {p: min(F(1), p*sum(x >= p for x in ps)) for p in set(ps)}
    for r, p in zip(rows, ps, strict=True):
        require(F(r["p_holm"]) == max(v for q, v in factors.items() if q <= p), "Holm")
    print("252 contrasts verified,", sum(F(r["p_holm"]) <= F(1, 20) for r in rows),
          "reject at family level 0.05")


if __name__ == "__main__":
    for f in ("verify_exact_oracle.py", "run_benchmark.py"):
        require(not any(isinstance(n, ast.Assert) for n in ast.walk(ast.parse((ROOT/f).read_text()))),
                "bare assertion")
    exact()
    numerical()
    implementation()
    statistics(ROOT/"results.json")

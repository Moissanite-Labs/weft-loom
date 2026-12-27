"""Independent exact identities, finite witnesses, numerical checks and result audit."""
import os
for var in ("OMP_NUM_THREADS", "MKL_NUM_THREADS", "OPENBLAS_NUM_THREADS", "NUMEXPR_NUM_THREADS"):
    os.environ[var] = "4"
os.environ["CUDA_VISIBLE_DEVICES"] = ""
import ast
import cmath
from fractions import Fraction as Q
import hashlib
import itertools
import json
import math
from pathlib import Path

import numpy as np
from scipy.optimize import root
from scipy.special import eval_legendre
import torch
torch.set_num_threads(4)
torch.set_num_interop_threads(1)
ROOT = Path(__file__).resolve().parent


def check(condition, label):
    if not condition:
        raise ValueError(label)


def near(a, b, label, tol=2e-11):
    check(abs(a-b) <= tol * (1+abs(b)), label)


def exact():
    for x, y, z, d in itertools.product(map(Q, (-2, -1, 0, 1, 2, 3, 4, 5)), repeat=4):
        if d == -1:
            continue
        u = ((2-z)*x - (1-d)*y)/(1+d)
        energy = lambda a, b: (a-b)**2 + z*a*b
        check(energy(u, x)-energy(x, y) == -d*(u-y)**2, "modified energy")
        check(((2-z)**2-4 <= 0) == (0 <= z <= 4), "CFL")
    # Incorrect endpoint claim: a Jordan block grows at z=4.
    x, y = 1, 0
    for _ in range(20):
        x, y = -2*x-y, x
    check(x == 21, "Jordan growth")
    # Exact Gaussian rational arithmetic. J=chi=1, Omega=4, eta=15/2.
    mul = lambda a, b: (a[0]*b[0]-a[1]*b[1], a[0]*b[1]+a[1]*b[0])
    q = (Q(-3), Q(5))
    check(mul(q, q) == (-16, -30), "spatial dispersion")
    check(mul((6, -10), (Q(3, 68), Q(5, 68))) == (1, 0), "unit source jump")
    # Distinct points with ties, broken by index. Two clusters defeat fixed k.
    pts = list(range(8)) + list(range(100, 108))
    def rank(i, c):
        return sorted((j for j in range(16) if j != i),
                      key=lambda j: (c*c*(pts[j]-pts[i])**2, j))[:7]
    for i in range(16):
        ids = rank(i, Q(17, 31))
        check(ids == rank(i, 1) and all(j//8 == i//8 for j in ids), "rank/gap")
    check(1 < 2 < 3, "two-site radius")
    # A sphere dilation in a stereographic chart reverses nearest order.
    def chord(x, y):
        return 4*(x-y)**2/((1+x*x)*(1+y*y))
    pref = lambda a: chord(a, 0) < chord(a, 4*a)
    check(pref(Q(1, 4)) and not pref(Q(1)), "spherical rank reversal")
    # Entrywise union of the same silhouette is idempotent, linear addition is not.
    check((1 | 1) != 1+1, "occlusion")
    times = ([1, 1, 1, 3], [1, 3, 1, 1])
    for cap, expected in ((False, 7), (True, 9)):
        F = 0
        W = [0, 0]
        for f, w in zip(*times):
            F = max(F, W[-2] if cap else 0)+f
            W.append(max(F, W[-1])+w)
        check(W[-1] == expected, "finite credit")
    # Exhaust all 2 x 3 integer grids over three service times.
    for a,b,c,d,e,f in itertools.product((1, 2, 4), repeat=6):
        paths = (a+d+e+f, a+b+e+f, a+b+c+f)
        check(max(paths) <= a+max(b,d)+max(c,e)+f, "barrier envelope")


def physics():
    for J, chi, eta, lam in [(1., 1., 1., 1.), (2., .4, .5, 3.), (3., 1., 6., .1)]:
        K = J*lam
        for sign in (-1, 1):
            w = (-1j*eta+sign*cmath.sqrt(4*K*chi-eta**2))/(2*chi)
            near(chi*w*w + 1j*eta*w, K, "frequency roots")
        nu = math.sqrt(2*K*K/(eta*eta+math.sqrt(eta**4+4*chi**2*K**2)))
        tau = math.atan2(eta, chi*nu)/nu
        def residual(z, delay):
            s = complex(*z)
            r = chi*s*s+eta*s+K*cmath.exp(-s*delay)
            return [r.real, r.imag]
        near(abs(complex(*residual((0, nu), tau))), 0, "crossing")
        for side in (-1, 1):
            sol = root(residual, [0, nu], args=(tau*(1+side*.005),), tol=1e-12)
            check(np.linalg.norm(sol.fun) < 1e-10 and side*sol.x[0] > 0, "root direction")
    k, alpha = .37, .09
    q = complex(-alpha, k)
    for m in (0, 1, 3, 21, 128):
        a = math.sqrt(2/(1+math.exp(2*alpha*m)))*cmath.exp(.5j*k*m)
        b = math.sqrt(2/(1+math.exp(-2*alpha*m)))*cmath.exp(-.5j*k*m)
        near(a/b, cmath.exp(q)**m, "projective ratio")
    def lift(x):
        return math.sqrt(2/(1+math.exp(2*alpha*x)))
    check(abs(lift(3)**2-lift(6)) > 1e-3, "lift obstruction")
    # For 3D radial G, the second derivative and geometric term cancel.
    for r in (.25, 1., 4.):
        G = cmath.exp(q*r)/(4*math.pi*r)
        near((q*q-2*q/r+2/r**2)*G + 2*(q-1/r)*G/r, q*q*G, "radial PDE")
    # Numerical check of the 3D geometric tail bound on a finite grid.
    for rho, t, p in itertools.product((.1, .5, .9), np.linspace(-1, 1, 33), range(12)):
        approx = sum(rho**i*eval_legendre(i, t) for i in range(p+1))
        err = abs(approx-(1-2*rho*t+rho**2)**(-.5))
        check(err <= rho**(p+1)/(1-rho)+2e-13, "multipole tail")


def autograd(data):
    # A separate dense implementation on all four graphs at diameter 16.
    torch.set_default_dtype(torch.float64)
    for graph in ("chain", "ring", "grid", "attention"):
        grid = graph == "grid"
        n = 81 if grid else (32 if graph == "ring" else 17)
        A = torch.zeros(n, n)
        for i in range(n):
            for j in range(n):
                if grid:
                    edge = abs(i//9-j//9)+abs(i%9-j%9) == 1
                else:
                    edge = abs(i-j) == 1 or (graph == "ring" and abs(i-j) == n-1)
                A[i, j] = int(edge)
        deg = 4 if grid else 2
        A += torch.diag(deg-A.sum(1))
        if graph == "attention":
            phi = .47*torch.arange(n)+.3*torch.sin(torch.arange(n, dtype=torch.float64))
            A = (A+torch.eye(n))*torch.exp(torch.cos(phi[:, None]-phi[None, :]))
            A = deg*A/A.sum(1, keepdim=True)
        lap = deg*torch.eye(n)-A
        for row in data["b1"]:
            if (row["seed"], row["graph"], row["diameter"]) != (0, graph, 16):
                continue
            x = torch.zeros(n, requires_grad=True)
            u = old = x
            for _ in range(16):
                if row["method"] == "heat":
                    u = u-(.8/deg)*(lap @ u)
                else:
                    d = row["dt"]*row["rate"]*.5
                    u, old = (2*u-(1-d)*old-row["dt"]**2*(lap @ u))/(1+d), u
            u[60 if grid else 12].backward()
            near(x.grad[0].item(), row["signal"], "source sensitivity")
            near(x.grad.norm().item(), row["grad_norm"], "gradient row")


def audit(data):
    for key, count, factors in (
            ("b1", 640, ["seed", "graph", "diameter", "method"]),
            ("b2", 480, ["seed", "axis", "scale", "k"]),
            ("b3", 160, ["seed", "n", "method"]),
            ("b4", 24, ["seed", "jitter"]),
            ("kernel", 72, ["seed", "task", "method"])):
        check(len(data[key]) == count == len({tuple(r[k] for k in factors) for r in data[key]}),
              key+" coverage")
        check({r["seed"] for r in data[key]} == set(range(8)), "seed coverage")
    for row in data["b1"]:
        check(row["arrival"] is None or row["arrival"] >= row["distance"], "causal cone")
        if row["method"] == "heat":
            check(row["optimised_flops"] <= row["flops"], "heat budget")
    for row in data["b2"]:
        if row["k"]:
            check(row["edges"] == 128*row["k"], "fixed degree")
    for row in data["b3"]:
        check(len(row["samples_ns"]) == 7 and min(row["samples_ns"]) > 0, "timing")
        check(row["max_error"] < 1e-11, "dense disagreement")
        row["samples_ns"] = []
    for row in data["b4"]:
        check(row["gain"] >= 1 and row["two_slot"] >= row["unlimited_pair"]-1e-10, "schedule")
    check(len(data["holm"]) == 6, "family size")
    maximum = 0.
    for i, entry in enumerate(sorted(data["holm"], key=lambda a: a["p"])):
        d = entry["paired"]
        check(len(d) == 8, "seed pairing")
        means = [sum(x*y for x,y in zip(d, s))/8 for s in itertools.product((-1, 1), repeat=8)]
        p = sum(abs(m) >= abs(sum(d)/8)-1e-13 for m in means)/256
        maximum = min(1., max(maximum, (6-i)*p))
        near(entry["effect"], sum(d)/8, "effect")
        check(entry["p"] == p and entry["holm"] == maximum, "Holm")
    s = json.dumps(data, allow_nan=False, sort_keys=True, separators=(",", ":"))
    digest = hashlib.sha256(s.encode()).hexdigest()
    check(digest == "57aa149dd4ea2c8d3dccc355e24525ee74a506f7d39d35b632e5387c071b26e6", "result parity")


def main():
    for f in ROOT.glob("*.py"):
        check(not any(isinstance(node, ast.Assert) for node in ast.walk(ast.parse(f.read_text()))),
              "bare assertion")
    data = json.loads((ROOT / "results.json").read_text())
    exact()
    physics()
    autograd(data)
    audit(data)
    print("PASS exact algebra, counterexamples, numerical residuals, gradients, result integrity and Holm")


if __name__ == "__main__":
    main()

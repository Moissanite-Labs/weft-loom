"""Batched local precession and true-adjoint pilot. Default NumPy smoke test.
The explicit --gpu path is for a later, exclusive RTX 3080 allocation only.
"""
import argparse
import json
import os
from statistics import median
from time import perf_counter

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--gpu', action='store_true')
args = p.parse_args()
if not args.gpu:
    os.environ['CUDA_VISIBLE_DEVICES'] = ''
os.environ.update(OPENBLAS_NUM_THREADS='1', OMP_NUM_THREADS='1', MKL_NUM_THREADS='1')
import numpy as np

if args.gpu:
    import torch
    if not torch.cuda.is_available() or '3080' not in torch.cuda.get_device_name(0):
        raise RuntimeError('expected reserved 3080')
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.set_grad_enabled(False)
    print(json.dumps(dict(device=torch.cuda.get_device_name(0), version=str(torch.__version__))))


def sync():
    if args.gpu:
        torch.cuda.synchronize()


def run(seed, dtype):
    # Independent RHS and modest causal heterogeneity. Diagonal blocks stay fixed.
    n = 4096 if args.gpu else 32
    runs = 9 if args.gpu else 1
    reps = 384
    dt = .125
    rng = np.random.default_rng(seed)
    k = np.tile(np.array([[5.973530022856721, -1.2428306363290176, 0, 0],
                          [2.0545557790683233, 5.596411559963599, 0, 0],
                          [.8, -.4, 1., -.15], [.3, .75, .15, 5.]]), (n, 1, 1))
    k[:, 2:, :2] += .15*rng.standard_normal((n, 2, 2))
    rhs = rng.standard_normal((n, 4, 1))
    kt = k.swapaxes(-2, -1)
    gold = np.concatenate((np.linalg.solve(k, rhs), np.linalg.solve(kt, rhs)), axis=0)
    tol = 1.e-5 if dtype == np.float32 else 1.e-9

    def arr(x):
        a = np.ascontiguousarray(x, dtype=dtype)
        return torch.from_numpy(a).to('cuda:0') if args.gpu else a

    def host(x):
        return x.cpu().numpy() if args.gpu else x

    for g in rng.permutation([0., 2., -2., 3.25, -3.25]):
        b = np.kron(np.eye(2), np.array([[1., -g], [g, 1.]]))
        # Effective adjoint y=B^T lambda obeys y'=B^T(rhs-K^T y).
        # Precompute midpoint affine maps once. Time only the recurrent action.
        a = np.concatenate((b@k, b.T@kt))
        f = np.concatenate((b@rhs, b.T@rhs))
        lhs = np.eye(4)+.5*dt*a
        r = arr(np.linalg.solve(lhs, np.eye(4)-.5*dt*a))
        bias = arr(np.linalg.solve(lhs, dt*f))
        init = arr(np.zeros_like(gold))
        x = init
        traj = []
        for _ in range(reps):
            x = r@x+bias
            traj.append(x)
        y = host(torch.stack(traj) if args.gpu else np.stack(traj))
        err = np.linalg.norm(y-gold, axis=-2)[..., 0]/np.linalg.norm(gold, axis=-2)[:, 0]
        if not np.isfinite(err).all():
            raise ArithmeticError('nonfinite trajectory')
        # Last failure plus one tick. End-of-horizon failures are censored.
        stops = 1+np.max(np.where(err > tol, np.arange(1, reps+1)[:, None], 0), axis=0)
        steps = int(np.max(stops))
        time_ms = []
        for _ in range(runs):
            x = init
            sync()
            start = perf_counter()
            for _ in range(min(steps, reps)):
                x = r@x+bias
            sync()
            time_ms.append((perf_counter()-start)*1000)
        row = dict(seed=seed, dtype=dtype.__name__, g=float(g), n=n, tol=tol,
                   forward=int(max(stops[:n])), adjoint=int(max(stops[n:])),
                   censored=int(sum(stops > reps)), max_final=float(err[-1].max()))
        if args.gpu:
            row.update(ms=median(time_ms), vram=torch.cuda.max_memory_allocated())
        print(json.dumps(row, sort_keys=True), flush=True)
        if g in (0., 2., -2.) and steps > reps:
            raise ArithmeticError('central arm failed to settle')


for seed in ((17, 18, 19, 20, 21) if args.gpu else (17,)):
    for dtype in (np.float64, np.float32):
        run(seed, dtype)

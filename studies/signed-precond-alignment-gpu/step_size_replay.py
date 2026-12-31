"""Exploratory post-review CPU tick comparison; not a GPU timing measurement."""
import json
import numpy as np
from pathlib import Path

s = json.loads(Path(__file__).with_name('PREREGISTRATION.json').read_text())['linear']
n = s['n']
for seed in s['test']:
    rng = np.random.default_rng(seed)
    k = np.tile(np.array(s['K']), (n, 1, 1))
    k[:, 2:, :2] += s['jitter']*rng.standard_normal((n, 2, 2))
    rhs = rng.standard_normal((n, 4, 1))
    k = np.concatenate((k, k.transpose(0, 2, 1)))
    rhs = np.concatenate((rhs, rhs))
    target = np.linalg.solve(k, rhs)
    scale = np.linalg.norm(target.reshape(-1, 4), axis=1)
    for name in ('float64', 'float32'):
        typ = getattr(np, name)
        for dt in (.125, .8):
            for gamma in (0, -2):
                b = np.array([[1, -gamma, 0, 0], [gamma, 1, 0, 0],
                              [0, 0, 1, -gamma], [0, 0, gamma, 1]], dtype=typ)
                paired = np.concatenate((np.broadcast_to(b, (n, 4, 4)),
                                         np.broadcast_to(b.T, (n, 4, 4))))
                a, f = paired @ k.astype(typ), paired @ rhs.astype(typ)
                eye = np.eye(4, dtype=typ)
                mf = np.linalg.solve(eye + typ(dt/2)*a,
                                     np.concatenate((eye - typ(dt/2)*a, typ(dt)*f), axis=-1))
                m, c = mf[:, :, :4], mf[:, :, 4:]
                x = np.zeros_like(c)
                last = 0
                for tick in range(1, s['ticks']+1):
                    x = m @ x + c
                    err = np.linalg.norm((x-target).reshape(-1, 4), axis=1)/scale
                    if not np.isfinite(err).all():
                        raise ValueError('nonfinite midpoint trajectory')
                    if err.max() > s['tol'][name]:
                        last = tick
                print(seed, name, dt, gamma, last+1)

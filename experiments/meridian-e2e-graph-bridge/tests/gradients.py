"""Dense matrix forward and reverse reference for two complete update steps."""
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'src'))
from reference import TASKS, SHAPES, predict, verify


def transitions(task, k):
    n = (4, 5, 16)[task]
    mats = np.zeros((k, n, n))
    for a in range(k):
        out = predict(task, [a], [0])
        for s in range(n):
            dest = out[s] if task < 2 else s ^ sum(b << i for i, b in enumerate(out))
            mats[a, s, dest] = 1
    return mats


def lattice(y):
    # Reconstruct transitions from observations by enumerating emissions.
    n = 2*len(y)
    mats = np.zeros((20, n, n))
    mats[0] = np.eye(n)
    for i, digit in enumerate(y[:-1]):
        for s in range(2):
            for a in range(19):
                carry, emitted = divmod(a+s, 10)
                if emitted == digit:
                    mats[1+a, 2*i+s, 2*i+2+carry] = 1
    return mats


def gradient(task, w, head, tau, penalty, examples):
    v, k, d = w.shape
    z = np.clip(w, -1, 1) @ head
    p = np.exp((z-z.max(axis=1, keepdims=True))/tau)
    p /= p.sum(axis=1, keepdims=True)
    dp, loss = np.zeros_like(p), 0.
    if task < 3:
        mats = transitions(task, k)
    for x, y in examples:
        if task == 3:
            mats = lattice(y)
            y = [2*len(y)-2 + y[-1]]
        if task == 2:
            y = [sum(b << i for i, b in enumerate(y))]
        n = mats.shape[-1]
        kernel = (p[x] @ mats.reshape(k, -1)).reshape(-1, n, n)
        states = [np.eye(n)[:len(y)]]
        for step in kernel:
            states.append(states[-1] @ step)
        ix = np.arange(len(y)), y
        end = states[-1][ix]
        loss -= np.log(end).mean()
        adj = np.zeros_like(states[-1])
        adj[ix] = -1/(len(y)*end)
        for i in reversed(range(len(x))):
            dp[x[i]] += mats.reshape(k, -1) @ (states[i].T @ adj).ravel()
            adj = adj @ kernel[i].T
    loss /= len(examples)
    dz = p*(dp-(p*dp).sum(axis=1, keepdims=True))/(tau*len(examples))
    order = z.argsort(axis=1)
    top, other = (np.arange(v), order[:, -1]), (np.arange(v), order[:, -2])
    gaps = np.maximum(6-z[top]+z[other], 0)
    loss += penalty*(gaps**2).mean()/2
    dz[top] -= penalty*gaps/v
    dz[other] += penalty*gaps/v
    dw = dz[..., None]*head*(np.abs(w) < 1)
    dh = dz.ravel() @ np.clip(w.reshape(-1, d), -1, 1)
    return loss, dw, dh


def check(directory):
    errors = {}
    for task, shape in enumerate(SHAPES):
        with (directory/(TASKS[task]+'.txt')).open() as f:
            def read(dtype=float):
                return np.fromstring(f.readline(), dtype=dtype, sep=' ')
            examples = [(read(int), read(int)) for _ in range(200)]
            w, head = read().reshape(shape), read()
            m, v = [0., 0.], [0., 0.]
            for step, tau, reg in [(1, 1., 0.), (2, .87, .06)]:
                loss, dw, dh = gradient(task, w, head, tau, reg, examples)
                for i, (weight, g, rate) in enumerate(((w, dw, .014), (head, dh, .004))):
                    m[i] = .9*m[i]+.1*g
                    v[i] = .999*v[i]+.001*g*g
                    factor = rate*np.sqrt(1-.999**step)/(1-.9**step)
                    weight -= factor*m[i]/(np.sqrt(v[i])+1e-10)
                for name, a in zip(('loss','features_grad','head_grad','features','head'),
                                   (loss, dw, dh, w, head), strict=True):
                    error = float(np.abs(np.ravel(a)-read()).max())
                    verify(error < 1e-12, f'{task} step {step} {name} error {error}')
                    errors[name] = max(error, errors.get(name, 0.))
    return errors


if __name__ == '__main__':
    errors = check(Path(sys.argv[1]))
    print(errors)
    Path(sys.argv[2]).write_text(json.dumps(errors, indent=2, sort_keys=True)+'\n')

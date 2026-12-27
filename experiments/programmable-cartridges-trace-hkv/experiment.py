"""Seeded synthetic GQA, routed experts and shared-weight recurrent attention."""
import json

import numpy as np

from certificates import ensure, fixture
from engine import CartridgeExtractor, CoherenceRouter, HKVCompressor


def relative(x, y):
    return float(np.linalg.norm(x-y)/max(np.linalg.norm(x), 1e-30))


class Toy:
    """Two experts and one head per group. Four query heads share one KV head."""
    ranks = (4, 3, 3, 3)
    d = 16

    def __init__(self, seed):
        rng = np.random.default_rng(seed)
        self.rng = rng
        self.wq = rng.normal(size=(4, 16, 16))/4
        self.wk, self.wv = rng.normal(size=(2, 16, 8))/5
        self.gate = rng.normal(size=(16, 8))/4
        self.w1 = rng.normal(size=(8, 16, 12))/4
        # Orthogonal output spaces with unequal dimensions, rotated away from axes.
        axes, _ = np.linalg.qr(rng.normal(size=(16, 16)))
        self.readout = []
        a = 0
        for r in self.ranks:
            for _ in range(3):
                self.readout.append(rng.normal(size=(12, r)) @ axes[:, a:a+r].T / 4)
            a += r
        self.readout = np.stack(self.readout)

    def kv(self, h):
        return tuple(np.pad(np.tanh(h @ w), ((0, 0), (0, 8))) for w in (self.wk, self.wv))

    def block(self, h, tasks, archive=None, layer=0, active=None):
        # For a read from a frozen prefix, h consists of one new row.
        k, v = self.kv(h)
        n = len(h)
        g = np.zeros((n, 12))
        x = np.zeros((n, 12, 16))
        hidden = np.zeros((n, 12, 12))
        logits = h @ self.gate
        for j in range(4):
            mask = np.ones(n, bool) if j == 0 else tasks == j
            if not mask.any():
                continue
            a = j*3
            scores = logits[mask, 2*j:2*j+2]
            p = np.exp(scores-scores.max(axis=1, keepdims=True))
            g[mask, a:a+2] = p/p.sum(axis=1, keepdims=True)
            g[mask, a+2] = 1
            if active is not None and j not in active:
                continue
            for u in range(2):
                hidden[mask, a+u] = np.tanh(h[mask] @ self.w1[2*j+u])
            q = h @ self.wq[j]
            if archive is None:
                z = q @ k.T/4
                z[np.triu_indices(n, 1)] = -np.inf
                weights = np.exp(z-z.max(1, keepdims=True))
                heads = (weights/weights.sum(1, keepdims=True)) @ v
            else:
                heads = archive.read(layer, q[0], current=[k[0], v[0]]).out[None]
            hidden[mask, a+2, :8] = heads[mask, :8]
            for u in range(a, a+3):
                x[mask, u] = hidden[mask, u] @ self.readout[u]
        return g, x, hidden, k, v

    def sequence(self, n=141, depth=8, step=1e-5):
        h = self.rng.normal(size=(n, self.d))/2
        start = h[-1:].copy()
        tasks = np.arange(n) % 3 + 1
        keys, values, queries = [], [], []
        for _ in range(depth):
            g, x, hidden, k, v = self.block(h, tasks)
            keys.append(k)
            values.append(v)
            queries.append(h[-1] @ self.wq[0])
            dense = np.einsum("nu,nud->nd", g, x)
            h = h+step*dense
        return dict(tasks=tasks, routes=g, activations=x, hidden=hidden, dense=dense,
                    keys=np.stack(keys), values=np.stack(values), queries=np.stack(queries),
                    start=start, end=h[-1:], step=step)

    def replay(self, data, bank, archive, domain, extra=0):
        h = data["start"]
        label = data["tasks"][-1:]
        for visit in range(len(data["keys"])+extra):
            layer = min(visit, len(data["keys"])-1)
            g, x, _, _, _ = self.block(h, label, archive, layer, (0, domain))
            h = h+data["step"]*bank.compose(g, x, [domain])
        return h


def fit(data):
    return CartridgeExtractor().fit(data["tasks"], data["routes"], data["activations"], Toy.ranks)


def maximum(rows):
    for a in rows:
        for m in ("l1", "output"):
            ensure(a[m] <= a[m+"_cap"]+1e-11, m+" bound")
    return {k: max(a[k] for a in rows) for k in rows[0]}


def cache_arm(data, span, rank, shuffled=None):
    k, v, q = (data[z] for z in ("keys", "values", "queries"))
    cold = k.shape[1]-8
    if shuffled is not None:
        perm = np.r_[shuffled.permutation(cold), np.arange(cold, cold+8)]
        # Same value multiset in a new order. Tests the association of keys to values.
        v_in = v[:, perm]
    else:
        v_in = v
    a = HKVCompressor(span, 8, rank).fit(k, v_in)
    return a, dict(bytes=a.bytes[1], ratio=a.bytes[0]/a.bytes[1],
                   **maximum(a.audit(k, v, q)))


def drift_trial(data, rng):
    # Paired fault injection into actual quantised queries. The first sample and
    # the verified reference for each next step come from the clean trace.
    q = np.rint(data["queries"]*2048).astype(np.int32)
    q = np.repeat(q, 16, axis=0)
    fault = np.zeros(len(q)-1, dtype=bool)
    fault[rng.choice(len(fault), 31, replace=False)] = True
    controller = CoherenceRouter(q[0], 1)
    alarms = []
    for i, bad in enumerate(fault, 1):
        probe = -q[i] if bad else q[i]
        action, _ = controller.step(probe, 2, run=lambda j, e: (j, probe),
                                    verify=lambda: (1, q[i]), check=lambda _: True)
        alarms.append(action != "keep")
    # A time permutation exactly preserves the count of alarms.
    alarms = np.array(alarms)
    null = rng.permutation(alarms)
    return dict(steps=len(fault), faults=int(fault.sum()), alarms=int(alarms.sum()),
                clean_alarms=int((~fault & alarms).sum()), hits=int((fault & alarms).sum()),
                shuffled_hits=int((fault & null).sum()))


def run_seed(seed):
    model = Toy(seed)
    train, test = model.sequence(n=96), model.sequence()
    bank = fit(train)
    g, x, z = test["routes"], test["activations"], test["dense"]
    full = bank.compose(g, x, (1, 2, 3))
    single = np.zeros_like(full)
    wrong = np.zeros_like(full)
    packed = np.zeros_like(full)
    sizes = []
    for j in range(4):
        idx, coeff, u = bank.pack_linear(model.readout, j)
        sizes.append(coeff.nbytes+u.nbytes+idx.nbytes)
        packed += np.einsum("nu,nuh,uhr->nr", g[:, idx], test["hidden"][:, idx], coeff) @ u.T
        if j:
            m = test["tasks"] == j
            single[m] = bank.compose(g[m], x[m], [j])
            wrong[m] = bank.compose(g[m], x[m], [j % 3 + 1])
    offdiag = bank.leakage()-np.eye(4)
    # Same number and types of units. Rotate donor labels within specialists.
    null = fit(train)
    null.owner = np.where(null.owner > 0, null.owner % 3 + 1, 0)
    random_bank = fit(train)
    axes, _ = np.linalg.qr(model.rng.normal(size=(16, 16)))
    random_bank.bases = np.split(axes[:, :13], (4, 7, 10), axis=1)
    arms = dict(core=relative(z, bank.compose(g, x)), single=relative(z, single),
                all=relative(z, full), packed=relative(z, packed), wrong=relative(z, wrong),
                same_support_random_basis=relative(z, random_bank.compose(g, x, (1, 2, 3))),
                rotated_owners=relative(z, null.compose(g, x, (1, 2, 3))),
                leakage=float(abs(offdiag).max()))
    ensure(max(arms[k] for k in ("single", "all", "packed", "leakage")) < 1e-10, "bank")
    ensure(min(arms[k] for k in ("core", "wrong", "rotated_owners",
                                 "same_support_random_basis")) > .1, "null")
    cases = {}
    for label, s, r in (("native", 1, 16), ("last", 8, 16), ("rank", 1, 8),
                        ("two_anchors", 4, 8), ("rank4", 8, 4), ("joint", 8, 8)):
        archive, cases[label] = cache_arm(test, s, r)
    _, cases["value_permutation"] = cache_arm(test, 8, 8, model.rng)
    _, cases["fast_drift"] = cache_arm(model.sequence(step=.08), 8, 8)
    ensure(cases["joint"]["l1"] < .001 < cases["fast_drift"]["l1"], "drift control")
    ensure(cases["rank4"]["output"] > .001, "rank control")
    # Recompute every current K,V and query in the closed loop. Prefix is immutable.
    domain = int(test["tasks"][-1])
    replay = lambda j, e=0: model.replay(test, bank, archive, j, e)
    base = test["end"]
    swapped = replay(domain)
    delta = relative(base, swapped)
    ensure(delta < 1e-6, "joint replay")
    # Alarm examples have the same energy. A cheap consistency check here is
    # replaced by a dense oracle so the benchmark can count false negatives.
    ref = [1]*8
    out = []
    for flips in (0, 1, 4, 6):
        initial = domain % 3+1 if flips == 1 else domain
        session = CoherenceRouter(ref, initial)
        action, state = session.step(
            [-1]*flips+[1]*(8-flips), domain, run=lambda j, e: (replay(j, e), ref),
            verify=lambda: (base, ref), check=lambda y: relative(y, base) < 1e-4)
        ensure(session.active == domain, "switch")
        out.append(dict(action=action, initial=initial, active=session.active,
                        relative=relative(state, base)))
    # A coherent but incorrect computation is indistinguishable to the sensor.
    action, _ = CoherenceRouter.dispatch(
        ref, ref, keep=lambda: replay(domain % 3+1), swap=lambda: swapped,
        loop=lambda: swapped, verify=lambda: base, check=lambda y: relative(y, base)<1e-6)
    ensure(action == "verify", "coherent error needs checker")
    ensure([row["action"] for row in out] == list(CoherenceRouter.actions), "action coverage")
    return dict(seed=seed, trace=arms, readout_bytes=dict(dense=model.readout.nbytes,
                core=sizes[0], core_plus_one=sum(sizes[:2]), all=sum(sizes)),
                cache=cases, replay_relative=delta, router=out, drift=drift_trial(test, model.rng), coherent_wrong=action)


def main():
    exact = {}
    for depth in (4, 8, 16):
        k, v, q = fixture(depth)
        a = HKVCompressor(depth, 8, 8).fit(k, v)
        exact[str(depth)] = maximum(a.audit(k, v, q))
    runs = [run_seed(s) for s in (7, 19, 37, 61, 103)]
    print(json.dumps(dict(runs=runs, dyadic=exact), sort_keys=True, indent=2))


if __name__ == "__main__":
    main()


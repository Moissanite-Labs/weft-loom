"""Offline extraction and held-out evaluation from local traces. No model loader."""
import argparse
from hashlib import sha256
import json
from pathlib import Path

import numpy as np

from engine import CartridgeExtractor, CoherenceRouter, HKVCompressor, array

FAMILIES = ("qwen4", "dory", "nemotron-decision", "gemma4", "glimmer", "synthetic")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(path):
    with open(path, "rb") as handle:
        return sha256_file(handle)


def sha256_file(handle):
    h = sha256()
    for chunk in iter(lambda: handle.read(1024*1024), b""):
        h.update(chunk)
    return h.hexdigest()


def dump(path, **data):
    with open(path, "xb") as f:
        np.savez(f, **data)


def head_contributions(heads, out_weight):
    """Premerge heads [samples,heads,d_h], weight in [out,in] layout. Excludes bias."""
    h = array(heads, 3)
    w = array(out_weight, 2)
    require(w.shape[1] == h.shape[1]*h.shape[2], "head concat layout")
    return np.einsum("nhd,ohd->nho", h, w.reshape(len(w), *h.shape[1:]))


def export(path, *, family, revision, site, sample_ids, tasks, routes, activations,
           dense, keys=None, values=None, queries=None, signals=None, weights=None):
    """One residual addition site, one KV head and one aligned sequence per shard."""
    data = dict(family=family, revision=revision, site=site, sample_ids=sample_ids,
                tasks=tasks, routes=routes, activations=activations, dense=dense)
    for name, a in (("keys", keys), ("values", values), ("queries", queries),
                    ("signals", signals), ("weights", weights)):
        if a is not None:
            data[name] = a
    data = {k: np.asarray(v) for k, v in data.items()}
    validate(data)
    dump(path, **data)


def validate(data):
    for name in ("revision", "family", "site"):
        require(data[name].shape == () and data[name].dtype.kind == "U"
                and str(data[name]).strip(), "missing model or site identity")
    require(str(data["family"]) in FAMILIES, "unknown family")
    x, g = array(data["activations"], 3), array(data["routes"], 2)
    y = data["tasks"]
    n, units, d = x.shape
    ids = data["sample_ids"]
    require(ids.shape == (n,) and ids.dtype.kind == "U" and all(s.strip() for s in ids),
            "use a nonempty source prompt ID on every row")
    require(g.shape == (n, units) and np.min(g) >= 0 and y.shape == (n,)
            and y.dtype.kind in "iu" and y.min() >= 1, "invalid tasks or gates")
    z = array(data["dense"], 2)
    require(z.shape == (n, d) and np.allclose(np.einsum("nu,nud->nd", g, x), z,
                                               rtol=1e-5, atol=1e-7), "dense parity failed")
    has_kv = [name in data for name in ("keys", "values", "queries")]
    if any(has_kv):
        require(all(has_kv) and str(data["family"]) != "nemotron-decision",
                "incomplete KV or bidirectional scorer")
        k = array(data["keys"], 3)
        require(array(data["values"], 3).shape == k.shape and
                array(data["queries"], 2).shape == (len(k), k.shape[-1]), "KV alignment")
    if "signals" in data:
        s = data["signals"]
        require(s.ndim == 2 and s.shape[0] >= 2 and s.shape[1] > 0 and s.dtype.kind in "iu",
                "missing integer signal history")
    if "weights" in data:
        w = array(data["weights"], 3)
        require(len(w) == units and w.shape[2] == d, "readout layout")


def load(path):
    with np.load(path, allow_pickle=False) as f:
        data = dict(f)
    validate(data)
    return data


def train(path, target, ranks):
    data = load(path)
    bank = CartridgeExtractor().fit(data["tasks"], data["routes"], data["activations"], ranks)
    info = dict(source=digest(path), ids=np.unique(data["sample_ids"]), owner=bank.owner,
                ranks=ranks, **{k: data[k] for k in ("family", "revision", "site")})
    for i, u in enumerate(bank.bases):
        info[f"basis{i}"] = u
        if "weights" in data:
            idx, coeff, _ = bank.pack_linear(data["weights"], i)
            info[f"units{i}"], info[f"coeff{i}"] = idx, coeff
    dump(target, **info)
    return dict(sha256=digest(target), rank=[u.shape[1] for u in bank.bases],
                units=[int(sum(bank.owner == j)) for j in range(len(ranks))],
                unseen=int(sum(bank.owner < 0)), leakage=bank.leakage().tolist())


def load_bank(path):
    with np.load(path, allow_pickle=False) as f:
        meta = dict(f)
    b = CartridgeExtractor()
    b.owner = meta["owner"]
    b.bases = tuple(array(meta[f"basis{j}"], 2) if meta[f"basis{j}"].size
                    else meta[f"basis{j}"] for j in range(len(meta["ranks"])))
    u = np.column_stack(b.bases)
    require(b.owner.ndim == 1 and b.owner.dtype.kind == "i" and len(b.bases) >= 3
            and b.owner.min() >= -1 and b.owner.max() < len(b.bases)
            and np.allclose(u.T @ u, np.eye(u.shape[1]), atol=1e-9, rtol=0), "invalid bank")
    return b, meta


def audit(bank_path, test_path, span, hot, rank, block, exact=False):
    test = load(test_path)
    bank, meta = load_bank(bank_path)
    require(all(meta[k] == test[k] for k in ("family", "revision", "site")),
            "mismatched checkpoint, revision, or site")
    require(not np.intersect1d(meta["ids"], test["sample_ids"]).size,
            "donor and test prompt overlap")
    x, g, y, z = (test[k] for k in ("activations", "routes", "tasks", "dense"))
    require(g.shape[1] == len(bank.owner) and int(y.max()) < len(bank.bases),
            "unit or task mismatch")
    fallback = np.any(g[:, bank.owner < 0] > 0, axis=1)
    # Evaluate only eligible rows. Never credit a dense replay to the sparse method.
    good = ~fallback
    report = dict(bank=digest(bank_path), donor=str(meta["source"]), test=digest(test_path),
                  family=str(meta["family"]), site=str(meta["site"]), revision=str(meta["revision"]),
                  dense_fallback=int(sum(fallback)), total=len(y))
    if good.any():
        x, g, y, z = (a[good] for a in (x, g, y, z))
        def loss(a):
            return float(np.linalg.norm(a-z)/max(np.linalg.norm(z), 1e-30))
        selected = np.zeros(z.shape)
        wrong = np.zeros(z.shape)
        tasks = len(bank.bases)-1
        for j in range(1, tasks+1):
            m = y == j
            if m.any():
                selected[m] = bank.compose(g[m], x[m], [j])
                wrong[m] = bank.compose(g[m], x[m], [j % tasks+1])
        report["relative"] = dict(core=loss(bank.compose(g, x)), selected=loss(selected),
                                  wrong=loss(wrong), all=loss(bank.compose(g, x, range(1, tasks+1))))
    if "keys" in test:
        k, v, q = (test[a] for a in ("keys", "values", "queries"))
        cache = HKVCompressor(span, hot, rank, block).fit(k, v)
        rows = cache.audit(k, v, q)
        peaks = {name: max(a[name] for a in rows) for name in rows[0]}
        report["kv"] = dict(dense=cache.bytes[0], packed=cache.bytes[1], rows=rows,
                            ratio=cache.bytes[0]/cache.bytes[1], peaks=peaks,
                            within_float_envelope=max(peaks["output_cap"], peaks["l1_cap"]) < .001)
        if exact:
            from certificates import certify
            report["kv"]["rational"] = certify(k, v, q, cache)
    elif exact:
        raise ValueError("exact KV requested on a shard without causal KV")
    if "signals" in test:
        s = test["signals"]
        report["actions"] = [CoherenceRouter.decide(x, y) for x, y in zip(s, s[1:])]
    return report


def demo(directory):
    from experiment import Toy
    out = Path(directory)
    out.mkdir(parents=True, exist_ok=True)
    model = Toy(7)
    for name in ("donor", "test"):
        seq = model.sequence()
        export(out/(name+".npz"), family="synthetic", revision="toy7", site="block8",
               sample_ids=[name]*len(seq["tasks"]), weights=model.readout,
               signals=np.rint(seq["queries"]*1024).astype(np.int32),
               **{k: seq[k] for k in ("tasks", "activations", "routes", "dense",
                                       "keys", "values", "queries")})
    bank = out/"bank.npz"
    return {"fit": train(out/"donor.npz", bank, Toy.ranks),
            "audit": audit(bank, out/"test.npz", 8, 8, 8, 32)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    cmds = parser.add_subparsers(required=True, dest="cmd")
    gen = cmds.add_parser("demo")
    gen.add_argument("directory")
    fit = cmds.add_parser("fit")
    fit.add_argument("donor")
    fit.add_argument("bank")
    fit.add_argument("--ranks", nargs="+", type=int, required=True)
    check = cmds.add_parser("audit")
    check.add_argument("bank")
    check.add_argument("test")
    check.add_argument("--exact", action="store_true", help="rational audit of all KV rows")
    for k, n in dict(span=8, hot=8, rank=8, block=32).items():
        check.add_argument("--"+k, type=int, default=n)
    a = parser.parse_args()
    if a.cmd == "fit":
        report = train(a.donor, a.bank, a.ranks)
    elif a.cmd == "demo":
        report = demo(a.directory)
    else:
        report = audit(a.bank, a.test, a.span, a.hot, a.rank, a.block, a.exact)
    print(json.dumps(report, indent=2, sort_keys=True, allow_nan=False))


if __name__ == "__main__":
    main()


"""Offline conversion from canonical, locally supplied arrays to indexed stores."""
import argparse
from contextlib import ExitStack
from fractions import Fraction
from hashlib import sha256
import json
from pathlib import Path
import struct
import tempfile

import numpy as np

import codec
import planner

# offset, bytes, rows, columns, bits, host flag, 6 reserved bytes, digest
INDEX = struct.Struct("<QQIIBB6x32s")
STORES = ("device", "host")


def ensure(ok, reason):
    if not ok:
        raise ValueError(reason)


def canonical(data):
    return (json.dumps(data, allow_nan=False, sort_keys=True, separators=(",", ":"))+"\n").encode()


def digest(path):
    h = sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def array(path, item, samples=False):
    w = np.load(path, allow_pickle=False, mmap_mode="r")
    shape = tuple(item["shape"])
    ensure(isinstance(w, np.memmap) and w.flags.c_contiguous and
           w.dtype in (np.dtype("<f4"), np.dtype("<f2")) and
           (w.shape == shape if not samples else
            w.ndim == 2 and w.shape[1] == shape[1] and 0 < len(w) <= 4096),
           "expected a row-major half or single precision array for "+item["name"])
    ensure(w.offset+w.nbytes == path.stat().st_size, "unexpected trailing bytes")
    return w


def validate_inputs(items, source):
    expected = {t["name"]+".npy" for t in items}
    entries = {p.name for p in source.iterdir()}
    ensure(entries - {"calibration"} == expected, "checkpoint inventory differs from plan")
    cal = source/"calibration"
    if cal.exists():
        ensure(cal.is_dir() and {p.name for p in cal.iterdir()} <=
               {t["name"]+".npy" for t in items if t["bits"] != 32}, "unknown sample")
    for item in items:
        name = item["name"]+".npy"
        w = array(source/name, item)
        if item["role"] == "transition":
            codec.ssm_guard(w)
        if (cal/name).exists():
            array(cal/name, item, True)


def entry(item, offset, sha):
    return INDEX.pack(offset, item["bytes"], *item["shape"], item["bits"],
                      item["location"] == "host", bytes.fromhex(sha))


def pack(item, source):
    name = item["name"]+".npy"
    file = source/name
    w = array(file, item)
    log = dict(name=item["name"], source_sha256=digest(file))
    if item["bits"] == 32:
        ensure(np.isfinite(w).all(), "nonfinite protected weight")
        data = w.astype("<f4", copy=False).tobytes()
        if item["role"] == "transition":
            log["radius_bound"] = str(codec.ssm_guard(w))
    else:
        cal = source/"calibration"/name
        x = array(cal, item, True) if cal.exists() else None
        k = codec.kurtosis(w)
        data = codec.encode(w, item["bits"], kappa=k, samples=x)
        info = codec.inspect_blob(data)
        ensure(info["route"] == codec.route(k), "wrong codebook")
        log.update(route=info["route"], smoothed=info["smoothed"], kappa=str(k),
                   calibration_sha256=digest(cal) if x is not None else None)
    ensure(len(data) == item["bytes"], "unexpected tensor size")
    log["sha256"] = sha256(data).hexdigest()
    return data, log


class Store:
    """Map a sealed pack to logical matrix names. Pin the returned seal on reload."""

    def __init__(self, plan, directory, seal):
        items = list(planner.tensors(plan))
        self.root = Path(directory)
        raw = (self.root/"report.json").read_bytes()
        ensure(sha256(raw).hexdigest() == seal, "report digest")
        report = json.loads(raw)
        ensure(report["plan_sha256"] == sha256(canonical(plan)).hexdigest(), "wrong plan")
        index = (self.root/"index.bin").read_bytes()
        ensure(len(index) == plan["index_bytes"] and
               sha256(index).hexdigest() == report["index_sha256"], "bad index")
        self.table = {}
        offset = dict.fromkeys(STORES, 0)
        for i, (item, meta) in enumerate(zip(items, report["records"], strict=True)):
            place, name = item["location"], item["name"]
            expected = entry(item, offset[place], meta["sha256"])
            ensure(index[i*64:(i+1)*64] == expected and meta["name"] == name, "bad descriptor")
            self.table[name] = (item, offset[place], meta)
            offset[place] += item["bytes"]
        for key in STORES:
            expected = (plan["host"]["total"] - plan["host"]["staging"] if key == "host"
                        else plan["memory"]["total"] - plan["memory"]["kv"]
                        - plan["memory"]["scratch"] - plan["index_bytes"])
            ensure(offset[key] == expected == (self.root/(key+".bin")).stat().st_size,
                   "store byte accounting")

    def blocks(self, name):
        item, offset, meta = self.table[name]
        with (self.root/(item["location"]+".bin")).open("rb") as f:
            f.seek(offset)
            raw = f.read(item["bytes"])
        ensure(sha256(raw).hexdigest() == meta["sha256"], "corrupt matrix "+name)
        if item["bits"] == 32:
            value = np.frombuffer(raw, "<f4").reshape(item["shape"])
            ensure(np.isfinite(value).all(), "bad raw weights")
            if item["role"] == "transition":
                ensure(str(codec.ssm_guard(value)) == meta["radius_bound"], "unstable scan")
            yield value
        else:
            info = codec.inspect_blob(raw)
            ensure(list(info["shape"]) == item["shape"] and info["bits"] == item["bits"]
                   and not info["ssm"] and info["smoothed"] == meta["smoothed"]
                   and info["route"] == meta["route"] == codec.route(Fraction(meta["kappa"])),
                   "matrix contract")
            yield from codec.iter_decode(raw)

    def linear(self, name, x):
        x = np.asarray(x, dtype=np.float64)
        ensure(x.ndim == 2 and np.isfinite(x).all(), "batch matrix required")
        return np.concatenate([x @ block.T for block in self.blocks(name)], axis=1)

    def verify(self):
        for name, (item, _, _) in self.table.items():
            rows = 0
            for block in self.blocks(name):
                ensure(np.isfinite(block).all(), "nonfinite reconstruction")
                rows += len(block)
            ensure(rows == item["shape"][0], "incomplete decode")
        return len(self.table)


def convert(plan, source, output):
    items = list(planner.tensors(plan))
    source, output = Path(source), Path(output)
    if output.exists() or output.is_symlink():
        raise FileExistsError(output)
    validate_inputs(items, source)
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        root = Path(tmp)/"stage"
        root.mkdir()
        records = []
        with ExitStack() as stack:
            streams = {k: stack.enter_context((root/(k+".bin")).open("xb")) for k in STORES}
            idx = stack.enter_context((root/"index.bin").open("xb"))
            for item in items:
                data, meta = pack(item, source)
                f = streams[item["location"]]
                idx.write(entry(item, f.tell(), meta["sha256"]))
                f.write(data)
                records.append(meta)
                del data
        report = canonical(dict(schema="siliforge.store/1",
                                plan_sha256=sha256(canonical(plan)).hexdigest(),
                                index_sha256=digest(root/"index.bin"), records=records))
        (root/"report.json").write_bytes(report)
        seal = sha256(report).hexdigest()
        Store(plan, root, seal).verify()
        if output.exists() or output.is_symlink():
            raise FileExistsError(output)
        root.rename(output)
    return seal


def demo_inputs(plan, dest):
    g = np.random.default_rng(630)
    dest.mkdir()
    (dest/"calibration").mkdir()
    for item in planner.tensors(plan):
        w = g.normal(size=item["shape"]).astype("<f4")*.04
        if item["name"] == "embedding":
            w.flat[0] = 4
        path = item["name"]+".npy"
        np.save(dest/path, w, allow_pickle=False)
        if item["bits"] != 32:
            samples = g.normal(size=(16, w.shape[1])).astype("<f4")
            np.save(dest/"calibration"/path, samples, allow_pickle=False)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    cmds = parser.add_subparsers(dest="action", required=True)
    demo = cmds.add_parser("demo")
    demo.add_argument("directory", type=Path)
    for op in ("inventory", "convert", "verify"):
        p = cmds.add_parser(op)
        p.add_argument("manifest", type=Path)
        p.add_argument("length", type=int)
        if op == "convert":
            p.add_argument("source", type=Path)
        if op != "inventory":
            p.add_argument("output", type=Path)
        if op == "verify":
            p.add_argument("seal")
    args = parser.parse_args()
    if args.action == "demo":
        plan = planner.fixture_plan()
        args.directory.mkdir()
        source, output = args.directory/"source", args.directory/"pack"
        demo_inputs(plan, source)
        print(convert(plan, source, output))
        return
    plan = planner.read_plan(args.manifest, args.length)
    if args.action == "inventory":
        for item in planner.tensors(plan):
            print(json.dumps(item, sort_keys=True))
    elif args.action == "convert":
        print(convert(plan, args.source, args.output))
    else:
        print(Store(plan, args.output, args.seal).verify(), "matrices verified")


if __name__ == "__main__":
    main()

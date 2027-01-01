"""Guarded evaluator. All clocks share the host monotonic time base."""

import gc
import hashlib
import json
import os
import random
import subprocess
import time
from itertools import pairwise
from pathlib import Path

import torch

from .alphabet import audit
from .engine import Engine
from .memory import Memory
from .telemetry import Sample, Sampler, energy, require
from .workload import SEED, cases

ROOT = Path.home() / "hf-releases" / "Dory-2.0-4B-SphereMap-v4-LUT4"
OUT = Path(__file__).resolve().parents[2] / "results"


def save(name, obj):
    (OUT / (name + ".json")).write_text(
        json.dumps(obj, allow_nan=False, separators=(",", ":")) + "\n"
    )


def measure(board, name, fn, repeats=1):
    torch.cuda.synchronize()
    torch.cuda.reset_peak_memory_stats()
    start = time.monotonic()
    rows, n = fn()
    torch.cuda.synchronize()
    end = time.monotonic()
    board.through(end)
    samples = [a for a, b in pairwise(board.samples) if a.t < end and b.t > start]
    samples.append(next(s for s in board.samples if s.t >= end))
    power = energy(samples, start, end, n, board.source)
    gap = power["max_sample_gap_s"] * 1000
    rec = dict(
        start=start,
        end=end,
        tokens=n,
        repeats=repeats,
        tok_s=n / (end - start),
        max_sample_gap_ms=gap,
        peak_mib=max(s.memory_mib for s in samples),
        allocator_peak_bytes=torch.cuda.max_memory_allocated(),
        **power,
    )
    save(name + "-nvml", {"columns": Sample._fields, "samples": samples})
    save(name, {"metrics": rec, "rows": rows})
    print(
        name,
        round(rec["tok_s"], 3),
        round(rec["energy_tok_per_j"], 4),
        round(gap, 2),
        flush=True,
    )
    require(gap < 50, "NVML gap")
    return rec


def residence(work):
    import tracemalloc

    def rss():
        return int(Path("/proc/self/statm").read_text().split()[1]) * os.sysconf(
            "SC_PAGE_SIZE"
        )

    gc.collect()
    tracemalloc.start()
    before = torch.cuda.memory_allocated()
    host = rss()
    graphs = [Memory(q.edges) for q in work if q.edges]
    cuda = torch.cuda.memory_allocated() - before
    ram = rss() - host
    live, peak = tracemalloc.get_traced_memory()
    tracemalloc.stop()
    return {
        "count": len(graphs),
        "edges": sum(len(g.clauses) for g in graphs),
        "gpu_delta_bytes": cuda,
        "rss_delta_bytes": ram,
        "heap_bytes": live,
        "heap_peak_bytes": peak,
    }


@torch.inference_mode()
def mixed(board):
    from .dory import Dory

    work = cases()
    mask = [bool(q.edges) for q in work]
    random.Random(SEED + 3).shuffle(mask)
    save("workload", {"seed": SEED, "cases": [vars(q) for q in work], "mask": mask})
    model = Dory(ROOT)
    save("prefill", model.parity)
    model.infer("Briefly define a queue.", None, "suffix-pld")
    copy = (
        "Copy the following code exactly. Return the whole code block.\n\n```python\n"
        + "".join(
            f"def compute_total_{i}(prices, quantities):\n    return sum(p * q for p, q in zip(prices, quantities))\n\n"
            for i in range(5)
        )
        + "```"
    )
    ids = model.decode.encode(model.tokenizer, copy)
    model.prepare(ids, 128)
    lookup = {}
    for mode in ("turbo", "suffix-pld"):
        lookup[mode] = model.session.generate(mode)
        lookup[mode]["cache"] = model.decode.fingerprint(model.session.cache)
    save("copy", lookup)
    require(
        all(lookup["turbo"][k] == lookup["suffix-pld"][k] for k in ("ids", "cache")),
        "copy drift",
    )
    print("copy blocks", lookup["suffix-pld"]["blocks"], flush=True)
    model.infer("Choose one.", "AB", "turbo")
    save("residence", residence(work))
    for arm in ("C", "B", "D", "A", "rename", "random", "S1", "S2", "S3", "S4", "S5"):
        engine = Engine(model, arm, mask)

        def run(engine=engine):
            rows = []
            for i, q in enumerate(work):
                t = time.monotonic()
                r = engine.run(q, i)
                r["wall_s"] = time.monotonic() - t
                rows.append(r)
            return rows, sum(r["tokens"] for r in rows)

        measure(board, "mixed-" + arm, run)


def main(suite):
    os.environ.setdefault("TRITON_DEFAULT_FP_FUSION", "1")
    OUT.mkdir(exist_ok=True)
    save("alphabet", audit(ROOT))
    require(torch.cuda.get_device_capability() == (8, 6), "expected SM 86")
    uuid = subprocess.check_output(
        ["nvidia-smi", "--id=0", "--query-gpu=uuid", "--format=csv,noheader"], text=True
    ).strip()
    info = {
        "gpu": torch.cuda.get_device_name(),
        "torch": str(torch.__version__),
        "cuda": torch.version.cuda,
        "kernel_sha256": hashlib.sha256(
            (ROOT / "v4_turbo/chunk_lut4_gemv.cu").read_bytes()
        ).hexdigest(),
    }
    stream = torch.cuda.Stream()
    stream.wait_stream(torch.cuda.current_stream())
    with Sampler(uuid) as board, torch.cuda.stream(stream):
        if suite == "mixed":
            mixed(board)
        elif suite == "core":
            from .core import benchmark

            benchmark(board)
        else:
            raise ValueError(suite)
    stream.synchronize()
    gc.collect()
    torch._C._cuda_clearCublasWorkspaces()
    torch.cuda.empty_cache()
    torch.cuda.synchronize()
    info["cleanup_bytes"] = torch.cuda.memory_allocated()
    save(suite + "-device", info)
    print(info, flush=True)
    require(info["cleanup_bytes"] == 0, "live device allocation")

"""Static batch-one graphs and typed closure on the same pointer histories."""

import hashlib
import os
import random
import subprocess
import tempfile
from pathlib import Path

import torch

from .benchmark import measure, save
from .dispatch import Runner
from .engine import solve
from .memory import Edge, Memory, route
from .model import BATCH, STEPS, N, V, samples, train
from .telemetry import require


def swaps(n, seed):
    """Five identity/transposition layers on two wires. Read the upper output."""
    rng = random.Random(seed)
    x = samples(seed, n)[0].cpu()
    targets = []
    for row in x:
        a, b = rng.sample(range(1, V + 1), 2)
        row[-12:] = 0
        base = N - 12
        row[base] = torch.tensor([a, base])
        row[base + 1] = torch.tensor([b, base + 1])
        for step in range(5):
            flip = rng.randrange(2)
            j = base + 2 * step
            row[j + 2, 1] = j + flip
            row[j + 3, 1] = j + 1 - flip
            if flip:
                a, b = b, a
        targets.append(b - 1)
    return x.cuda(), targets


def graph_input(history, swap, rng):
    literals = {str(i): v - 1 for i, (v, _) in enumerate(history) if v}
    parents = {i: t for i, (v, t) in enumerate(history) if not v}
    if rng is not None:
        if swap:
            # Independently switch the two wires at each layer.
            for j in range(N - 10, N, 2):
                if rng.randrange(2):
                    parents[j], parents[j + 1] = parents[j + 1], parents[j]
        else:
            tails = list(parents.values())
            rng.shuffle(tails)
            parents = dict(zip(parents, tails, strict=True))
    return tuple(Edge(str(i), "next", str(t)) for i, t in parents.items()), literals


def digest(x):
    return hashlib.sha256(x.cpu().numpy().tobytes()).hexdigest()


@torch.inference_mode()
def evaluate(board, model, train_data, seed, trace):
    test, y, h, _ = samples(73600 + seed, 2048)
    # Group by order so floor selection never requires the target symbol.
    idx = h.argsort(stable=True)
    test, y, h = test[idx], y[idx], h[idx]
    switch, targets = swaps(512, 74000 + seed)
    x = torch.cat((test, switch))
    train_rows = set(map(bytes, train_data[0].cpu().numpy()))
    held = set(map(bytes, x.cpu().numpy()))
    require(len(held) == len(x) and not held.intersection(train_rows), "split leak")
    orders = h.tolist() + [5] * len(switch)
    gold = y.tolist() + targets
    histories = x.tolist()
    split = sum(k < 3 for k in orders)
    stream = torch.cuda.current_stream()
    full = Runner(model, x, 4, None, stream)
    adaptive = Runner(model, x, 2, 0.25, stream)
    hard = Runner(model, x, 2, 0.25, stream, force=True)
    swap = Runner(model, x, 2, 0.25, stream, tail=3, force=True)
    five = Runner(model, x, 5, None, stream)
    for runner, depth in [(full, 4), (adaptive, 4), (hard, 4), (swap, 5), (five, 5)]:
        z, flags = runner.infer(x[:16])
        for i in range(16):
            path = model.path(x[i : i + 1], depth)
            if runner is adaptive:
                deep = model.confidence(model.read(path[1][:, -1])).item() < 0.25
                require(flags[i] == int(deep), "dispatch flag drift")
                if not deep:
                    path = path[:2]
            require(
                torch.equal(z[i : i + 1], model.read(path[-1][:, -1])), "capture drift"
            )
    save(
        "training",
        {
            "seed": seed,
            "training_seed": 1000 + seed,
            "test_seed": 73600 + seed,
            "swap_seed": 74000 + seed,
            "training_hash": train_data[-1],
            "test_hash": digest(x),
            "overlap": 0,
            "parameters": sum(p.numel() for p in model.parameters()),
            "loss_trace": trace,
            "weight_digest": hashlib.sha256(
                b"".join(p.cpu().numpy().tobytes() for p in model.parameters())
            ).hexdigest(),
        },
    )
    for arm in ["A", "B", "D", "five", "S1", "S2", "S3", "S4", "S5"]:
        hybrid = arm == "D" or arm.startswith("S")
        rng = (
            random.Random(10000 * int(arm[1:]) + seed) if arm.startswith("S") else None
        )
        fixtures = (
            [graph_input(row, k == 5, rng) for row, k in zip(histories, orders)]
            if hybrid
            else []
        )

        def run(hybrid=hybrid, arm=arm, fixtures=fixtures):
            if hybrid:
                a, f = adaptive.infer(x[:split])
                b, g = hard.infer(x[split : len(test)])
                c, j = swap.infer(x[len(test) :])
                z = torch.cat([a, b, c])
                passes = [2 + 2 * v for v in f + g] + [2 + 3 * v for v in j]
            else:
                z, flags = {"A": full, "B": adaptive, "five": five}[arm].infer(x)
                passes = (
                    [2 + 2 * v for v in flags]
                    if flags
                    else [5 if arm == "five" else 4] * len(x)
                )
            neural = z.argmax(-1).tolist()
            margins = model.confidence(z).tolist()
            support = (z > 0).sum(-1).tolist()
            rows = []
            for i, k in enumerate(orders):
                use = hybrid and route(k, support=support[i], margin=margins[i])
                pred = neural[i]
                if use:
                    edges, literals = fixtures[i]
                    target, _ = solve(Memory(edges), str(N - 1), ("next",) * k)
                    pred = literals.get(target, -1)
                rows.append(
                    {
                        "order": k,
                        "target": gold[i],
                        "pred": pred,
                        "choice": neural[i],
                        "margin": margins[i],
                        "positive_support": support[i],
                        "passes": passes[i],
                        "dispatch": use,
                    }
                )
            return rows, len(rows)

        # One full warmup per configuration, then eight identical timed passes.
        reference, _ = run()

        def repeated(run=run, reference=reference):
            for _ in range(8):
                rows, _ = run()
                require(rows == reference, "unstable core prediction")
            return rows, 8 * len(rows)

        measure(board, "core-" + arm, repeated, repeats=8)


def benchmark(board):
    from .probes import replay

    root = Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory() as temp:
        lib = str(Path(temp) / "dispatch.so")
        subprocess.run(
            [
                "nvcc",
                "-O3",
                "-arch=sm_86",
                "-Xcompiler",
                "-fPIC",
                "--shared",
                str(root / "dispatcher.cu"),
                str(root / "probes.cu"),
                "-o",
                lib,
            ],
            check=True,
        )
        os.environ["NATIVE_LIB"] = lib
        replay(lib)
        seed = 11
        data = samples(1000 + seed, STEPS * BATCH)
        model, trace = train(seed, data)
        evaluate(board, model, data, seed, trace)

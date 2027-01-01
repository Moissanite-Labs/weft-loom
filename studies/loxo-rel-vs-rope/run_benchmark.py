"""Paired CPU experiment. Run with no arguments for the complete design."""
import os
for var in ("OMP_NUM_THREADS", "MKL_NUM_THREADS", "OPENBLAS_NUM_THREADS"):
    os.environ[var] = "4"
os.environ["CUDA_VISIBLE_DEVICES"] = ""
import argparse
from fractions import Fraction as F
from itertools import combinations
import json
import math
from pathlib import Path
import sys
import torch
from torch import nn
from torch.nn import functional as fn

torch.set_num_threads(4)
torch.set_num_interop_threads(1)
torch.use_deterministic_algorithms(True)

MODELS = ("NoPE", "RoPE", "RoPE+ALiBi", "YaRN-RoPE", "Loxo-Rel-Pure",
          "Loxo-Rel-Hybrid", "Lorentz")
TASKS = ("offset", "needle", "joint")
SEEDS = tuple(range(39200, 39216))
L, H, D, C = 24, 4, 8, 8
W = H * D
B, STEPS, N = 32, 240, 512
FACTORS = (1, 2, 4, 6)
RATES = (.25, .125, .0625, .03125)
BOOST = (.012, .008, .004, .002)
LR = .005


def require(condition, msg):
    if not condition:
        raise AssertionError(msg)


def coefficients(model, length):
    """Fixed tables for q^T(diag*k + off*swap(k)) + bias, at d=m-n."""
    require(model in MODELS and length in [L*f for f in FACTORS], "unknown table")
    lag = torch.arange(length-1, -1, -1, dtype=torch.float64)[:, None, None]
    freq = 10000.0 ** (-torch.arange(D//2, dtype=torch.float64) * (2/D))
    temp = 1.
    if model == "NoPE":
        freq *= 0.
    if model == "YaRN-RoPE":
        ratio = length/L
        ramp = ((L*freq/(2*math.pi)-1)/31).clamp(0., 1.)
        freq = freq*((1-ramp)/ratio+ramp)
        temp = (1+.1*math.log(ratio))**2
    rate = torch.zeros(1, H, 1, dtype=torch.float64)
    bias = torch.zeros(length, H, dtype=torch.float64)
    if model == "RoPE+ALiBi":
        bias = -lag[:, :, 0]*torch.tensor([2.**(-2*(i+1)) for i in range(H)])
    if model.startswith("Loxo"):
        rate[0, :, 0] = torch.tensor(RATES)
        if model.endswith("Hybrid"):
            rate[:, 2:] = 0.
    amp = (-rate*lag).exp() * (temp/math.sqrt(D))
    c, s = amp*torch.cos(lag*freq), amp*torch.sin(lag*freq)
    diag = torch.stack((c, c), -1)
    off = torch.stack((s, -s), -1)
    if model == "Lorentz":
        # Order (t,z,x,y) twice per head. Apply eta times g(-lag).
        rap = -lag * torch.tensor(BOOST, dtype=torch.float64)[None, :, None]
        bc, bs = amp*rap.cosh(), amp*rap.sinh()
        diag[:, :, ::2] = torch.stack((bc, -bc), -1)
        off[:, :, ::2] = torch.stack((bs, -bs), -1)
        diag[:, :, 1::2] *= -1
        off[:, :, 1::2] *= -1
    return diag.flatten(-2).float(), off.flatten(-2).float(), bias.float()


def sample(generator, task, batch, length):
    tokens = torch.randint(C, (batch, length), generator=generator)
    selector = torch.randint(2, (batch,), generator=generator)
    local = tokens[torch.arange(batch), length-1-(2+3*selector)]
    distant = tokens[:, 0].clone()
    if task != "offset":
        tokens[:, 0] += C
    tokens[:, -1] = 2*C + (selector if task != "needle" else 2)
    targets = {"offset": (local,), "needle": (distant,), "joint": (local, distant)}
    return tokens, torch.stack(targets[task], 1)


class Decoder(nn.Module):
    """One pre-LN causal block. Only its last output is requested."""
    def __init__(self, task):
        super().__init__()
        self.emb = nn.Embedding(2*C+3, W)
        self.norm = nn.LayerNorm(W)
        self.qkv = nn.Linear(W, 3*W)
        self.proj = nn.Linear(W, W)
        self.ff = nn.Sequential(nn.LayerNorm(W), nn.Linear(W, 2*W),
                                nn.GELU(), nn.Linear(2*W, W))
        self.read = nn.Sequential(nn.LayerNorm(W), nn.Linear(W, C*(1+(task=="joint"))))

    def forward(self, ids, table):
        # Project each token type once, then gather repeated rows.
        batch, length = ids.shape
        x = self.emb(ids[:, -1])
        q, k, v = self.qkv(self.norm(self.emb.weight)).chunk(3, -1)
        q = q[ids[:, -1]].view(batch, 1, H, D)
        k = k[ids].view(batch, length, H, D)
        v = v[ids].view(batch, length, H, D)
        diag, off, bias = table
        rk = diag*k + off*k.unflatten(-1, (-1, 2)).flip(-1).flatten(-2)
        scores = (q*rk).sum(-1) + bias
        weights = scores.transpose(1, 2).softmax(-1).transpose(1, 2)
        x = x + self.proj((weights.unsqueeze(-1)*v).sum(1).reshape(batch, W))
        return self.read(x+self.ff(x)).reshape(batch, -1, C)


@torch.no_grad()
def evaluate(net, table, task, seed, length):
    gen = torch.Generator().manual_seed(10**7*seed + length)
    pred, targets = [], []
    for _ in range(N//64):
        x, y = sample(gen, task, 64, length)
        pred.append(net(x, table))
        targets.append(y)
    y = torch.cat(targets)
    logits = torch.cat(pred).double()
    correct = logits.argmax(-1) == y
    loss = fn.cross_entropy(logits.transpose(1, 2), y, reduction="none")
    require(torch.isfinite(loss).all().item(), "non-finite evaluation")
    hits = correct.all(1).sum().item()
    return dict(hits=hits, accuracy=hits/N, loss=loss.mean().item(),
                component_hits=correct.sum(0).tolist(), component_loss=loss.mean(0).tolist())


def trial(model, task, seed, tables):
    torch.manual_seed(seed)
    net = Decoder(task)
    gen = torch.Generator().manual_seed(10**6*seed)
    opt = torch.optim.AdamW(net.parameters(), lr=LR, weight_decay=.01, foreach=True)
    for step in range(STEPS):
        opt.param_groups[0]["lr"] = LR*(.55+.45*math.cos(math.pi*step/(STEPS-1)))
        x, y = sample(gen, task, B, L)
        opt.zero_grad(set_to_none=True)
        loss = fn.cross_entropy(net(x, tables[model, 1]).flatten(0, 1), y.flatten())
        loss.backward()
        opt.step()
    net.eval()
    return {str(f): evaluate(net, tables[model, f], task, seed, L*f) for f in FACTORS}


def sign(deltas):
    up, down = sum(d > 0 for d in deltas), sum(d < 0 for d in deltas)
    n = up+down
    p = min(F(1), F(2*sum(math.comb(n, i) for i in range(min(up, down)+1)), 2**n))
    return up, down, p


def analyse(data):
    rows, raw = [], []
    for task in TASKS:
        for f in FACTORS:
            for a, b in combinations(MODELS, 2):
                pairs = [(row[a][str(f)], row[b][str(f)]) for row in data[task]]
                diff = [x["hits"]-y["hits"] for x, y in pairs]
                # Exact subtraction of the stored binary64 mean losses.
                ce = [F(x["loss"])-F(y["loss"]) for x, y in pairs]
                pos, neg, p = sign(diff)
                raw.append(p)
                rows.append(dict(task=task, factor=f, a=a, b=b, hits_a_minus_b=diff,
                                 accuracy_diff=[str(F(d, N)) for d in diff],
                                 mean_diff=str(F(sum(diff), N*len(diff))),
                                 loss_diff=[str(d) for d in ce], wins=pos, losses=neg,
                                 ties=len(diff)-pos-neg, p_sign=str(p)))
    maximum = F(0)
    for rank, i in enumerate(sorted(range(len(raw)), key=raw.__getitem__)):
        maximum = min(F(1), max(maximum, (len(raw)-rank)*raw[i]))
        rows[i]["p_holm"] = str(maximum)
    return rows


def run(seeds):
    tables = {(m, f): coefficients(m, f*L) for m in MODELS for f in FACTORS}
    config = dict(seeds=seeds, train=L, factors=FACTORS, batch=B, steps=STEPS, test=N,
                  classes=C, heads=H, head_dim=D, depth=1, peak_lr=LR, rates=RATES,
                  boost=BOOST, models=MODELS, tasks=TASKS, torch=str(torch.__version__),
                  parameters={t:sum(p.numel() for p in Decoder(t).parameters()) for t in TASKS},
                  inference="Two-sided sign on exact matches. Drop ties. Holm across all pairs, tasks and lengths.")
    data = {t: [] for t in TASKS}
    for seed in seeds:
        for task in TASKS:
            row = {m: trial(m, task, seed, tables) for m in MODELS}
            require(row["RoPE"]["1"] == row["YaRN-RoPE"]["1"], "scale-one mismatch")
            data[task].append(row)
        print("completed", seed, file=sys.stderr, flush=True)
    return dict(config=config, records=data, comparisons=analyse(data))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=Path(__file__).with_name("results.json"))
    parser.add_argument("--smoke", action="store_true", help="one separate seed, stdout only")
    args = parser.parse_args()
    result = run((13,) if args.smoke else SEEDS)
    payload = json.dumps(result, indent=1, sort_keys=True, allow_nan=False)+"\n"
    if args.smoke:
        print(payload, end="")
    else:
        args.output.write_text(payload, encoding="utf-8")

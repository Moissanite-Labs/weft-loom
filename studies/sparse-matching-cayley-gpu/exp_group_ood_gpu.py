"""Short generator words, fixed-update fits, then a single length sweep."""
import argparse
import itertools
import json
import math
from pathlib import Path
import sys
import time
import torch
from torch import nn
from torch.nn import functional as F
sys.path.insert(0,str(Path(__file__).resolve().parent))
from gpu_common import start, clean, save, Meter

ARMS = ["MatchingCayley-g1","MatchingCayley-g4","EulerShift-Raw","EulerShift-RMSNorm",
        "Diagonal-Complex-SSM","PreNorm-Transformer-RoPE"]
STEPS = 3000
BATCH = 256
TEST = 4096
OUT = Path("GROUP_OOD_GPU.json")


def task(d):
    n = {12:5,16:6}[d]
    r = tuple(range(n))
    def cycle(*c):
        p = list(r)
        for a,b in zip(c,c[1:]+c[:1]):
            p[a] = b
        return tuple(p)
    gens = [cycle(0,1,2,3,4),cycle(4,3,2,1,0)]
    gens += [cycle(0,1),cycle(1,2)] if n==5 else [cycle(0,1,5),cycle(5,1,0)]
    # Right multiplication. Breadth first enumeration also gives shortest words.
    words = [()]
    group = {r:0}
    table = []
    for word in words:
        p = r
        for a in word:
            p = tuple(p[i] for i in gens[a])
        row = []
        for a,g in enumerate(gens):
            product = tuple(p[i] for i in g)
            if product not in group:
                group[product] = len(group)
                words.append(word+(a,))
            row.append(group[product])
        table.append(row)
    if len(group)!=(120 if n==5 else 360):
        raise ValueError("proper subgroup")
    return torch.tensor(table),words


def labels(x,table):
    h = torch.zeros_like(x[:,0])
    out = []
    for a in x.unbind(1):
        h = table[h,a]
        out.append(h)
    return torch.stack(out,1)


def short_words():
    code = torch.randperm(4**8,generator=torch.Generator().manual_seed(831))
    return (code[:,None] >> (2*torch.arange(8))) % 4


def plan(d,disconnected):
    # At width 12 split every sweep into three equal rounds, even for even cycles.
    passes = []
    for s in ([4]*4 if disconnected else [1,2,3,4]):
        g = math.gcd(d,s)
        m = d//g
        colors = [[] for _ in range(3 if d==12 else 2)]
        for r in range(g):
            for i in range(m):
                c = (([0,1,0,2][i]+r)%3 if d==12 and m==4 else i%len(colors))
                colors[c].append(((r+i*s)%d,(r+(i+1)*s)%d))
        for edges in colors:
            if len(set(sum(edges,())))!=2*len(edges) or len(edges)*len(colors)!=d:
                raise ValueError("unbalanced matching")
            passes.append(edges)
    return torch.tensor(passes).transpose(1,2).contiguous()


class Block(nn.Module):
    def __init__(self,d):
        super().__init__()
        self.qkv = nn.Linear(d,3*d,bias=False)
        self.o = nn.Linear(d,d,bias=False)
        self.ff = nn.Sequential(nn.Linear(d,11*d//2,bias=False),nn.GELU(),
                                nn.Linear(11*d//2,d,bias=False))

    def forward(self,x,c,s):
        shape = (x.size(-1),)
        q,k,v = self.qkv(F.layer_norm(x,shape)).chunk(3,-1)
        def rope(y):
            u,w = y.chunk(2,-1)
            return torch.cat((u*c-w*s,u*s+w*c),-1).unsqueeze(1)
        h = F.scaled_dot_product_attention(rope(q),rope(k),v.unsqueeze(1),is_causal=True)
        x = x+self.o(h.squeeze(1))
        return x+self.ff(F.layer_norm(x,shape))


class WordNet(nn.Module):
    def __init__(self,d,order,arm):
        super().__init__()
        self.arm,self.d = arm,d
        self.emb = nn.Parameter(torch.randn(4,d))
        self.head = nn.Linear(d,order,bias=False)
        if arm==5:
            self.layers = nn.ModuleList([Block(d),Block(d)])
            phase = torch.arange(256)[:,None]*10000**(-2*torch.arange(d//2)/d)
            self.register_buffer("c",phase.cos())
            self.register_buffer("s",phase.sin())
        else:
            width,out = (20*d,d//2) if arm==4 else (6*d,4*d)
            self.cond = nn.Sequential(nn.Linear(d,width,bias=False),nn.SiLU(),
                                      nn.Linear(width,out,bias=False))
            self.register_buffer("idx",plan(d,arm==1))
            self.register_buffer("eye",torch.eye(d))
            self.register_buffer("h0",torch.ones(d))

    def transitions(self):
        a = self.cond(self.emb)
        d = self.d
        if self.arm==4:
            c,s = a.cos(),a.sin()
            return torch.cat((torch.cat((c.diag_embed(),-s.diag_embed()),2),
                              torch.cat((s.diag_embed(),c.diag_embed()),2)),1)
        if self.arm>=2:
            u,v = self.idx.transpose(0,1).reshape(2,-1).unbind()
            b = a.new_zeros((4,d,d))
            b[:,v,u] = 2*a
            return self.eye+b-b.transpose(1,2)
        a = a.view(4,len(self.idx),-1)
        c,s = ((1-a.square())/(1+a.square())).unsqueeze(-1),(2*a/(1+a.square())).unsqueeze(-1)
        mat = self.eye.expand(4,-1,-1)
        for pair,co,si in zip(self.idx.unbind(),c.unbind(1),s.unbind(1)):
            u,v = pair.unbind()
            p,q = mat.index_select(1,u),mat.index_select(1,v)
            mat = mat.index_copy(1,u,co*p-si*q).index_copy(1,v,si*p+co*q)
        return mat

    def forward(self,x,mat=None):
        if self.arm==5:
            h = self.emb[x]
            base = h[:,-1]
            for b in self.layers:
                h = b(h,self.c[:x.size(1)],self.s[:x.size(1)])
        else:
            if mat is None:
                mat = self.transitions()
            h = base = self.h0.expand(len(x),-1)
            states = []
            for a in x.unbind(1):
                h = torch.bmm(mat.index_select(0,a),h.unsqueeze(-1)).squeeze(-1)
                if self.arm==3:
                    h = F.rms_norm(h,(self.d,),eps=1e-6)
                states.append(h)
            h = torch.stack(states,1)
        return self.head(h),h[:,-1],base


def fit(model,train,y,seed,steps):
    # Only short words enter this function. All optimizers see identical batches.
    rng = torch.Generator(device="cuda").manual_seed(200+seed)
    indices = torch.randint(len(train),(steps,BATCH),device="cuda",generator=rng)
    lr = torch.full((),.003,device="cuda")
    schedule = torch.linspace(0,math.pi,steps,device="cuda").cos()*.0014+.0016
    opt = torch.optim.AdamW(model.parameters(),lr=lr,weight_decay=.001,capturable=True,fused=True)
    rows = torch.empty_like(indices[0])
    def update():
        opt.zero_grad(set_to_none=True)
        logits,_,_ = model(train.index_select(0,rows))
        loss = F.cross_entropy(logits.flatten(0,1),y.index_select(0,rows).reshape(-1))
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(),1.)
        opt.step()
        return loss.detach()
    stream = torch.cuda.Stream()
    stream.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(stream):
        meter = Meter()
        meter.begin()
        for i in range(5):
            rows.copy_(indices[i])
            lr.copy_(schedule[i])
            update()
        graph = torch.cuda.CUDAGraph()
        with torch.cuda.graph(graph,stream=stream):
            loss = update()
        for i in range(5,steps):
            rows.copy_(indices[i])
            lr.copy_(schedule[i])
            graph.replay()
        stats = meter.finish(steps*BATCH*8)
        stats["final_batch_ce"] = float(loss)
    torch.cuda.current_stream().wait_stream(stream)
    return stats


def defect(mat,table,words):
    q = mat.cpu().double()
    states = [torch.eye(q.size(-1),dtype=q.dtype)]
    for word in words[1:]:
        t = states[0]
        for a in word:
            t = q[a]@t
        states.append(t)
    t = torch.stack(states)
    delta = q[None]@t[:,None]-t[table.cpu()]
    return float(delta.square().sum((-2,-1)).mean().sqrt()/math.sqrt(q.size(-1)))


@torch.no_grad()
def score(model,short,table,words):
    model.eval()
    if model.arm==2:
        model.double()
    mat = model.transitions() if model.arm!=5 else None
    results = {}
    rng = torch.Generator(device="cuda").manual_seed(417)
    meter = Meter()
    meter.begin()
    for length in (8,16,32,64,128,256):
        x = short if length==8 else torch.randint(4,(TEST,length),device="cuda",generator=rng)
        y = labels(x,table)
        hits = []
        ratios = []
        for a,b in zip(x.split(128),y.split(128)):
            logits,last,base = model(a,mat)
            hits.append(logits.argmax(-1)==b)
            ratios.append(last.double().norm(dim=1)/base.double().norm(dim=1))
        correct = torch.cat(hits)
        drift = (torch.cat(ratios)-1).abs()
        results[str(length)] = dict(terminal=int(correct[:,-1].sum())/TEST,
                                    prefix=int(correct.sum())/correct.numel(),
                                    terminal_hits=int(correct[:,-1].sum()),prefix_hits=int(correct.sum()),
                                    max_norm_drift=float(drift.max()),mean_norm_drift=float(drift.mean()))
    evaluation = meter.finish(TEST*504)
    return dict(scores=results,evaluation=evaluation,
                relation_rms=defect(mat,table,words) if model.arm in (0,1,4) else None)


def run(d,arm,seed,steps):
    table,words = task(d)
    table = table.cuda()
    data = short_words().cuda()
    x = data[TEST:]
    y = labels(x,table)
    torch.manual_seed(seed)
    model = WordNet(d,len(table),arm).cuda()
    params = sum(p.numel() for p in model.parameters())
    if params!=4*d+30*d*d+d*len(table):
        raise ValueError("unmatched")
    start_time = time.perf_counter()
    stats = fit(model,x,y,seed,steps)
    scores = score(model,data[:TEST],table,words)
    return dict(group="S5" if d==12 else "A6",arm=ARMS[arm],seed=seed,d=d,params=params,
                steps=steps,train=stats,peak_mib=torch.cuda.max_memory_allocated()/2**20,
                wall_s=time.perf_counter()-start_time,**scores)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--smoke",action="store_true")
    ap.add_argument("--group",choices=["S5","A6"])
    args = ap.parse_args()
    start()
    report = dict(batch=BATCH,test_words=TEST,train_pool=4**8-TEST,
                  power="Sampled laptop board only. Short evaluations may undersample.",runs=[])
    if OUT.exists() and not args.smoke:
        report = json.loads(OUT.read_text())
    for d,name in [(12,"S5"),(16,"A6")]:
        if args.group and name!=args.group:
            continue
        for seed in ([42] if args.smoke else [42,43,44]):
            for k in range(6):
                arm = (k+2*(seed-42))%6
                if any(r["d"]==d and r["seed"]==seed and r["arm"]==ARMS[arm] for r in report["runs"]):
                    continue
                r = run(d,arm,seed,20 if args.smoke else STEPS)
                clean()
                print(name,seed,ARMS[arm],r["wall_s"],r["train"]["final_batch_ce"],flush=True)
                report["runs"].append(r)
                if not args.smoke:
                    save(OUT,report)


if __name__=="__main__":
    main()

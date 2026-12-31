"""Fixed-clock byte prediction on local document splits."""
import argparse
import hashlib
import math
from pathlib import Path
import sys
import time
import json
import pyarrow.parquet as pq
import torch
from torch import nn
from torch.nn import functional as F
sys.path.insert(0,str(Path(__file__).resolve().parent))
from gpu_common import Meter, start, clean, save
from triton_matching_cayley import matching, schedule

ARMS = ["Transformer-RoPE", "EulerShift-Mixer", "MatchingCayley-g1-Hybrid",
        "MatchingCayley-g4-Ablation"]
OUT = Path("LM_RACE_GPU.json")
D = 256
BATCH = 32


def corpus(folder, wiki):
    docs = {"train": set(), "val": set()}
    ids = {k:set() for k in docs}
    files = sorted(folder.glob("train-*.parquet"))
    for path in files:
        for r in pq.ParquetFile(path).read(columns=[
                "messages","split","source_trajectory_sha256"]).to_pylist():
            k = r["split"]
            ids[k].add(r["source_trajectory_sha256"])
            docs[k].update(m["content"].strip().encode() for m in r["messages"]
                           if m["role"] in ("user","assistant") and m["content"])
    if ids["val"] & ids["train"] or not files:
        raise ValueError("trajectory overlap or missing input")
    overlap = len(docs["train"] & docs["val"])
    docs["val"] -= docs["train"]
    # Every shared 256-byte passage inside a message includes an aligned train anchor.
    anchors = {x[i:i+128] for x in docs["train"] for i in range(0,len(x)-127,128)}
    docs["val"] = {x for x in docs["val"] if not any(
        x[i:i+128] in anchors for i in range(len(x)-127))}
    raw = {k:b"\n\n".join(sorted(xs,key=lambda x:hashlib.sha256(x).digest()))
           for k,xs in docs.items()}
    if wiki:
        raw["external"] = wiki.read_bytes()
    meta = dict(shards=len(files), duplicate_messages=overlap,
                documents={k:len(v) for k,v in docs.items()},
                trajectories={k:len(v) for k,v in ids.items()},
                streams={k:[len(v),hashlib.sha256(v).hexdigest()] for k,v in raw.items()})
    return {k:torch.frombuffer(bytearray(v),dtype=torch.uint8) for k,v in raw.items()},meta


class Layer(nn.Module):
    def __init__(self, arm):
        super().__init__()
        self.arm = arm
        self.qkv = nn.Linear(D,3*D,bias=False)
        self.out = nn.Linear(D,D,bias=False)
        self.ff = nn.Linear(D,1280,bias=False)
        self.down = nn.Linear(640,D,bias=False)
        self.angle = nn.Parameter(torch.zeros(2,D//2))
        self.register_buffer("idx",schedule(D,[4 if arm==3 else 1],device="cpu"))

    def forward(self,x,c,s):
        b,l,_ = x.shape
        q,k,v = self.qkv(F.rms_norm(x,(D,),eps=1e-6)).view(b,l,3,4,64).transpose(1,3).unbind(2)
        def rot(t):
            p,r = t.chunk(2,-1)
            return torch.cat((c*p-s*r,c*r+s*p),-1)
        att = F.scaled_dot_product_attention(rot(q),rot(k),v,is_causal=True)
        x = x+self.out(att.transpose(1,2).reshape(b,l,D))
        if self.arm==0:
            x = x*(1+self.angle.flatten())
        elif self.arm==1:
            a = 2*self.angle.flatten()
            x = F.rms_norm(x+(a*x).roll(1,-1)-a*x.roll(-1,-1),(D,),eps=1e-6)
        else:
            x = matching(x,self.angle,self.idx)
        h,g = self.ff(F.rms_norm(x,(D,),eps=1e-6)).chunk(2,-1)
        return x+self.down(F.silu(h)*g)


class Model(nn.Module):
    def __init__(self,arm):
        super().__init__()
        self.emb = nn.Embedding(256,D)
        self.layers = nn.ModuleList(Layer(arm) for _ in range(4))
        self.head = nn.Linear(D,256,bias=False)
        phase = torch.arange(1024)[:,None]*10000**(-torch.arange(32)/32)
        self.register_buffer("c",phase.cos().bfloat16())
        self.register_buffer("s",phase.sin().bfloat16())

    def forward(self,x,trace=None):
        l = x.size(1)
        h = self.emb(x)
        if trace is not None:
            norm = h.norm()
        for layer in self.layers:
            h = layer(h,self.c[:l],self.s[:l])
            if trace is not None:
                trace.append(float(h.norm()/norm))
        return self.head(F.rms_norm(h,(D,),eps=1e-6)).flatten(0,1)


def step(model, opt, train, rng, lr):
    opt.zero_grad(set_to_none=True)
    opt.param_groups[0]["lr"] = lr
    i = torch.randint(len(train)-256,(BATCH,1),device="cuda",generator=rng)
    t = train[i+torch.arange(257,device="cuda")].long()
    with torch.autocast("cuda",torch.bfloat16):
        loss = F.cross_entropy(model(t[:,:-1]),t[:,1:].reshape(-1))
    loss.backward()
    torch.nn.utils.clip_grad_norm_(model.parameters(),1.)
    opt.step()
    return loss.detach()


@torch.no_grad()
def evaluate(model, streams):
    model.eval()
    results = {}
    trace = []
    nt = 0
    meter = Meter()
    meter.begin()
    for key in streams:
        if key=="train":
            continue
        seq = streams[key]
        n = (len(seq)-1)//1024*1024
        results[key] = {}
        for length in (256,512,1024):
            loss = torch.zeros((),device="cuda",dtype=torch.float64)
            for i in range(0,n,8192):
                size = min(8192,n-i)
                data = seq[i:i+size+1].long()
                with torch.autocast("cuda",torch.bfloat16):
                    logits = model(data[:-1].view(-1,length),trace if not trace else None)
                    loss += F.cross_entropy(logits,data[1:],reduction="sum")
            ce = float(loss)/n
            results[key][str(length)] = dict(bpb=ce/math.log(2),ppl=math.exp(ce),tokens=n)
            nt += n
    return dict(scores=results, layer_norm_ratios=trace, evaluation=meter.finish(nt))


def race(arm,seed,data,seconds):
    dev = {k:v.cuda() for k,v in data.items()}
    def init():
        torch.manual_seed(seed)
        net = Model(arm).cuda()
        return net,torch.optim.AdamW(net.parameters(),lr=.001,fused=True)
    model,opt = init()
    rng = torch.Generator(device="cuda").manual_seed(seed)
    for _ in range(6):
        step(model,opt,dev["train"],rng,.001)
    torch.cuda.synchronize()
    del model,opt
    model,opt = init()
    rng.manual_seed(1000+seed)
    steps = 0
    meter = Meter()
    begin = meter.begin()
    elapsed = 0
    while elapsed<seconds:
        lr = .001*min(1,(steps+1)/100)*(.55+.45*math.cos(math.pi*elapsed/seconds))
        loss = step(model,opt,dev["train"],rng,lr)
        steps += 1
        torch.cuda.synchronize()
        elapsed = time.perf_counter()-begin
    stats = meter.finish(steps*BATCH*256)
    result = evaluate(model,dev)
    return dict(arm=ARMS[arm],seed=seed,steps=steps,params=sum(p.numel() for p in model.parameters()),
                peak_mib=torch.cuda.max_memory_allocated()/2**20, last_train_ce=float(loss),
                **stats,**result)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data-dir",type=Path,required=True)
    ap.add_argument("--wiki",type=Path)
    ap.add_argument("--seed",type=int,choices=[42,43],required=True)
    ap.add_argument("--smoke",action="store_true")
    args = ap.parse_args()
    data,meta = corpus(args.data_dir,args.wiki)
    print(meta,flush=True)
    start()
    report = dict(data=meta,runs=[],seconds_target=120,
                  power="Laptop board draw only. No idle subtraction or host energy.")
    if OUT.exists() and not args.smoke:
        report = json.loads(OUT.read_text())
        if report["data"]!=meta:
            raise ValueError("split changed")
    for arm in (range(4) if args.seed==42 else reversed(range(4))):
        if any(r["arm"]==ARMS[arm] and r["seed"]==args.seed for r in report["runs"]):
            continue
        print("begin",args.seed,ARMS[arm],flush=True)
        r = race(arm,args.seed,data,.3 if args.smoke else 120)
        clean()
        print(r,flush=True)
        report["runs"].append(r)
        if not args.smoke:
            save(OUT,report)


if __name__=="__main__":
    main()

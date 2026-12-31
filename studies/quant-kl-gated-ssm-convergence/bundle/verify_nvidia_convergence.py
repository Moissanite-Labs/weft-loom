"""CPU-only reconstruction, invariant checks and immutable measurement comparison."""
import argparse
from fractions import Fraction as F
import getpass
import hashlib
import json
from pathlib import Path
import re
import sys
from functools import lru_cache

ROOT = Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT))
import independent_checks as independent
from independent_checks import Invalid
import exact
import report

CERT = "nvidia_convergence_certificates.json"
RAW = "gpu_results.json"
SEAL = "d34da1ab578dd7ea345dac8af751bd86f9f02ba72c2c18e6ddd97ca39833fc76"
DOCS = ("MANUSCRIPT.md","STUDY_REPORT.md")
SEEDS = [1729,2718,3141]
GATES = dict(defect="1e-10", zero="1e-12", attention="1e-5", scalar="1e-5",
             fp32="1e-5", bf16="0.05", product="1e-6", channel="1e-3",
             drift="0.1", factors=[2,10])
EPS = F(GATES["defect"])
IDLE, PEAK = 50<<20, 4<<30
GPU = "gpu_validate_nvidia_convergence.py"
METRICS = "crest defect forward free kl_bound log_bound log_max log_mean logit penalized prior_kl prior_log proxy ratio_var reverse span square var_bound".split()
STATE = "attention bf16 bf_ref channel fp32 mx near nv scalar".split()
# Character classes keep the deny list itself free of literal project identifiers.
LEAK = re.compile(
    r"(?i)a[s]tra|l[p]i|o[p]us|c[l]aude|c[o]dex|g[e]mini|m[i]stral|"
    r"(?:internal|track)[-_ ]?[0-9]+|(?:sop|exp)(?:-[a-z0-9]|_[0-9])|"
    r"/(?:home|Users)/[A-Za-z0-9._-]+|/(?:tmp|usr)/|[\u2013\u2014]")
PROSE = re.compile(r"(?i)nvidia|nv(labs|fp4|ml)|mxfp8|nemo|reinforce|rocketkv|kvpress|gateddelta|"
                   r"transformerengine|kda\b|torch|cuda|geforce|rtx|python|github|bash|sha256sum|--[a-z]|\.py\b")


def clean(text, prose=False):
    for user in {Path.home().name,getpass.getuser()} - {"","root"}:
        if re.search(r"(?i)(?<![a-z0-9])"+re.escape(user)+r"(?![a-z0-9])",text):
            return False
    if LEAK.search(text):
        return False
    return not prose or not PROSE.search(text.replace(report.CPU_COMMAND, ""))


def need(ok,label):
    if not ok:
        raise Invalid(label)


def sha(name):
    return hashlib.sha256((ROOT/name).read_bytes()).hexdigest()


def dump(obj):
    return json.dumps(obj,sort_keys=True,indent=2,allow_nan=False)+"\n"


def read(name):
    raw = (ROOT/name).read_bytes()
    def reject(token):
        raise Invalid("number")
    x = json.loads(raw,parse_float=reject,parse_constant=reject)
    need(dump(x).encode()==raw,"canonical")
    return x


def same(x,y,label):
    need(type(x) is type(y) and x==y,label)


def numeric(v,key):
    need(type(v) is str and re.fullmatch(r"-?\d\.\d{16}e[+-]\d{2}",v),key)
    return F(v)


def design_rules():
    text = (ROOT/"DESIGN.md").read_text()
    def capture(pattern):
        matches = re.findall(pattern, text)
        need(len(matches)==1, "design.parse")
        return matches[0]
    seeds = list(map(int,capture(r"Each cell has seeds ([\d, ]+)\.").split(", ")))
    attention,channel = capture(r"below (\S+) and channel discrepancy above (\S+)\.")
    single,brain,product = capture(r"tolerances (\S+) and (\S+) for single and brain floating point chunk parity and (\S+) for both inverse products")
    rules = dict(defect=capture(r"upper excess above (\S+),"),
                 zero=capture(r"reverse divergence at most (\S+)\."),
                 attention=attention,scalar=attention,fp32=single,bf16=brain,
                 product=product,channel=channel,drift=capture(r"drift below (\S+) at"),
                 factors=sorted(map(int,re.findall(r"(\d+) times",text))))
    return seeds,rules


def compare_design(seeds,rules):
    same(SEEDS,seeds,"design.seeds")
    for key,value in rules.items():
        same(GATES.get(key),value,"design."+key)
    same(EPS,F(rules["defect"]),"design.epsilon")


def check_seal(digest):
    need(digest==SEAL,"raw")


def reject_probe(fn,args,label):
    # A skipped comparison must also be observable on otherwise pristine input.
    try:
        fn(*args)
    except Invalid as failure:
        need(str(failure)==label,"probe."+label)
    else:
        raise Invalid("probe."+label)


def contract():
    seeds,rules = design_rules()
    compare_design(seeds,rules)
    reject_probe(compare_design,(seeds[:-1],rules),"design.seeds")
    reject_probe(compare_design,(seeds,dict(rules,defect="0")),"design.defect")
    check_seal(sha(RAW))
    reject_probe(check_seal,("0"*64,),"raw")
    independent.custody(sha(RAW),sha("DESIGN.md"),sha(GPU))
    archived = read(RAW)
    same(archived["design"],sha("DESIGN.md"),"design")
    same(archived["source"],sha(GPU),"source")
    same(archived["seeds"],seeds,"seeds")
    # The frozen supervisor, not the decision document, defines resource limits.
    source = (ROOT/GPU).read_text()
    for field,limit in (("before.used",IDLE),("post",IDLE),
                        ('result["reserved"]',PEAK),('data["nvml_peak"]',PEAK)):
        values = re.findall(re.escape(field)+r"<(\d+)<<(\d+)",source)
        need(values and all(int(n)<<int(power)==limit for n,power in values),"guard."+field)
    guard, = re.findall(r'os.environ.get\("([A-Z_]+)"\)=="1"',source)
    return dict(gates=rules,guard=guard,idle_bytes=IDLE,peak_bytes=PEAK,
                host_gib=10,timeout=300,tail_normals=3,spike=24,decay_span="0.01",
                attention_group=128,inverse_dimension=128)


def validate_gpu(g):
    constants = dict(seeds=SEEDS,chunk=64,shape=[128,256,256],hardware="SM_86",values=32,
                     capacity=8<<30,allocated=0,device="NVIDIA GeForce RTX 3080 Laptop GPU",
                     version="2.15.0+cu132",design=sha("DESIGN.md"),source=sha(GPU))
    numbers = "peak reserved nvml_peak before after samples compute_ns wall_ns".split()
    need(type(g) is dict and set(g)==set(constants)|set(numbers)|{"probes","policies","states"},"keys")
    for key,value in constants.items():
        same(g[key],value,key)
    for key in numbers:
        need(type(g[key]) is int and g[key]>=0,key)
    need(max(g["before"],g["after"])<IDLE,"idle")
    need(0<g["peak"]<=g["reserved"]<=g["nvml_peak"]<PEAK,"memory")
    need(0<g["compute_ns"]<g["wall_ns"]<300*10**9 and
         0<g["samples"]*20000000<=g["wall_ns"],"timing")
    p = g["probes"]
    fixed = dict(axis4=F(1,2),axis16=F(1,4),aligned4=1,aligned16=1,matched4=1,matched16=1,
                 mixed_det=F(3,64),uniform_det=0,uniform_rho=1,gate=F(209,1000),
                 repeat=0,swap=0,MX_spike=-97,NV_spike=514,drop0=1)
    need(type(p) is dict and set(p)==set(fixed)|{"offsets","pivots","mixed_rho","T","J","drop16"},"probe.keys")
    same(p["offsets"],[262143*8192,-2**31],"offsets")
    same(p["pivots"],[0,1,1],"pivots")
    for key,v in fixed.items():
        need(abs(numeric(p[key],key)-v)<EPS,key)
    r = numeric(p["mixed_rho"],"root")
    need(F(3,4)<r<1 and abs(r*r-F(21,16)*r+F(3,8))<EPS,"root")
    need(F(1999999,10**6)<numeric(p["drop16"],"drop16")<2,"drop16")
    for k in "TJ":
        need(0<numeric(p[k],k)<1,k)
    ids = [(s,c,a,f) for s in SEEDS for c in ("normal","tail","spike","inverse4","inverse16")
           for a in ("plain","H4","H16","R4","R16") for f in ("MX","NV")]
    states = [(s,d,l) for s in SEEDS for d in (64,128) for l in (1024,2048,4096,8192)]
    policies = {}
    for key,keys,metrics,order in (("policies",["seed","case","arm","fmt"],METRICS,ids),
                                  ("states",["seed","width","length"],STATE,states)):
        need(type(g[key]) is list and len(g[key])==len(order),key+".size")
        for row,idx in zip(g[key],order,strict=True):
            need(type(row) is dict and set(row)==set(keys+metrics),key+".schema")
            for field,value in zip(keys,idx):
                same(row[field],value,key+".order")
            z = {k:numeric(row[k],k) for k in metrics}
            for k,v in z.items():
                need(0<=v<10**45 and (k=="defect" or v>0),"range."+k)
            if key=="states":
                need(max(z[k] for k in ("scalar","channel","attention","fp32","bf16","bf_ref"))<1,"state.range")
                continue
            policies[idx] = z
            need(F(1,16)<=z["crest"]<=1,"crest")
            need(z["defect"]<=EPS,"defect")
            need(z["log_mean"]<=z["log_max"]<=z["log_bound"]+EPS and
                 z["log_bound"]<=z["span"]+EPS and z["span"]<=2*z["logit"]+EPS and
                 2*z["logit"]<=z["prior_log"]+EPS and z["span"]<64,"log")
            need(max(z["forward"],z["reverse"])<=min(z["prior_kl"],z["kl_bound"])+EPS and
                 z["kl_bound"]<=z["span"]**2/8+EPS,"kl")
            need(z["reverse"]<=z["ratio_var"]+EPS and z["ratio_var"]<=z["var_bound"]+EPS,"variance")
            need(z["forward"]**2<=z["square"]+EPS and z["square"]<=z["log_max"]**2+EPS,"square")
    for s in SEEDS:
        for f in ("MX","NV"):
            for n in ("4","16"):
                for k in ("log_mean","log_max","forward","reverse","ratio_var","crest"):
                    need(abs(policies[s,"inverse"+n,"R"+n,f][k]-policies[s,"spike","plain",f][k])<EPS,"matched")
    need(hashlib.sha256(dump(g).encode()).hexdigest()==SEAL,"custody")


@lru_cache(maxsize=1)
def oracle():
    result = exact.witnesses()
    independent.witnesses(result)
    return result


def build():
    spec = contract()
    g = read(RAW)
    validate_gpu(g)
    return dict(schema=2,sha256=SEAL,exact=oracle(),gpu=g,spec=spec,
                verdicts=report.ledger(g,GATES))


def verify(c,docs):
    need(type(c) is dict and set(c)=={"schema","sha256","exact","gpu","verdicts","spec"},"certificate")
    same(c["schema"],2,"schema")
    same(dump(c["spec"]),dump(contract()),"spec")
    same(c["sha256"],SEAL,"sha256")
    e = c["exact"]
    need(type(e) is dict and set(e)==set(oracle()),"exact")
    for k,v in oracle().items():
        same(dump(e[k]),dump(v),"exact."+k)
    validate_gpu(c["gpu"])
    decisions = report.ledger(c["gpu"],GATES)
    independent.decisions(c["gpu"],GATES,decisions)
    same(dump(c["verdicts"]),dump(decisions),"verdicts")
    independent.bindings(c, report.render)
    for name,ref in zip(DOCS,report.render(c),strict=True):
        need(clean(docs[name],True),"clean."+name)
        same(docs[name],ref,"text."+name)
        independent.ledger_rows(ref,decisions)


def load():
    return read(CERT),{name:(ROOT/name).read_bytes().decode() for name in DOCS}


def main():
    parser = argparse.ArgumentParser(allow_abbrev=False)
    parser.parse_args()
    c,docs = load()
    verify(c,docs)
    print(f"PASS exact={len(c['exact'])} policies={len(c['gpu']['policies'])} "
          f"checkpoints={len(c['gpu']['states'])} documents={len(docs)} "
          f"decisions={len(c['verdicts'])} custody={SEAL}")


if __name__=="__main__":
    main()

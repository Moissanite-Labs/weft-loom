"""Attributed input corruptions and isolated source edits on both sealing paths."""
import argparse
from concurrent.futures import ProcessPoolExecutor
from copy import deepcopy
import hashlib
import multiprocessing
import os
import shutil
import subprocess
from tempfile import TemporaryDirectory
from pathlib import Path
import sys

sys.path.insert(0,str(Path(__file__).resolve().parent))
import verify_nvidia_convergence as v


def cases(c,docs):
    for section,paths in {
        "recurrence":"condition fixed unrounded advantage_step.0 gram.0.0",
        "spike_tilt":"MX.1.forward.0 MX.4.variance.0 NV.16.reverse.1 NV.4.log_max.0 MX.16.span",
        "quant":"MX.radius MX.levels NV.radius NV.levels MX.full_sup NV.full_sup MX.sharp NV.sharp MX.cases.4.delta NV.cases.16.scale NV.tail_extreme MX.limit",
        "policy":"p.0 q.1 variance forward.0 reverse.1 sharp.0 quadratic ratio.0 span.1 log_max.0 zero_shift.1",
        "spectrum":"mixed.det mixed.threshold mixed.poly.3 mixed.matrix.1.0 uniform.mass reflection.matrix.0.0 edge.det unstable.stable oblique.poly.1",
        "wy":"solution.1 triangular.3.1 det states.3.1 gram.1.2",
        "spd":"-999.condition -999.T.0.0 -999.J.0.1 1.pivot 2.pivot 1023/1024.inv.0.0",
        "symmetry":"repeat swap fixed_swap erase_only decay_only gate scalar",
        "boundaries":"8192.base_row 8192.base_count 8192.base_elements 8193.column 1.first_element drop1.distortion drop3.mass",
        "crest":"4.axis 16.axis 4.matched 16.aligned 16.bad_probability 4.boundary.2"}.items():
        for path in paths.split():
            parts = ["exact",section,*path.split(".")]
            cur = c
            for i,k in enumerate(parts):
                if type(cur) is list:
                    parts[i] = int(k)
                cur = cur[parts[i]]
            val = cur+1 if type(cur) is int else ("0" if cur!="0" else "1")
            yield parts,val,"exact."+section
    yield ["sha256"],"0"*64,"sha256"
    yield ["schema"],True,"schema"
    yield ["verdicts","bf16"],"PASS","verdicts"
    for k,val,why in [
        ("capacity",4<<30,"capacity"),("before",50<<20,"idle"),("after",50<<20,"idle"),
        ("peak",0,"memory"),("reserved",1,"memory"),("nvml_peak",4<<30,"memory"),
        ("allocated",1,"allocated"),("samples",0,"timing"),("compute_ns",0,"timing"),
        ("wall_ns",300*10**9,"timing"),("design","0","design"),("source","0","source"),
        ("hardware","SM_90","hardware"),("device","other","device"),("values",16,"values"),
        ("chunk",32,"chunk"),("seeds",[1,2,3],"seeds"),("shape",[128,128,256],"shape"),
        ("version","unknown","version"),("policies",[],"policies.size"),("states",[],"states.size")]:
        yield ["gpu",k],val,why
    for k,val in c["gpu"]["probes"].items():
        yield ["gpu","probes",k],([] if type(val) is list else "3.0000000000000000e+00"),("root" if k=="mixed_rho" else k)
    small = "1.0000000000000000e-15"
    big = "2.0000000000000000e+00"
    for k,val,why in [
        ("arm","R4","policies.order"),("case","tail","policies.order"),
        ("fmt","NV","policies.order"),("seed",2718,"policies.order"),
        ("log_bound",small,"log"),("log_mean",big,"log"),("log_max",big,"log"),
        ("forward",big,"kl"),("reverse",big,"kl"),("span",big,"log"),("logit",small,"log"),
        ("kl_bound",small,"kl"),("prior_kl",small,"kl"),("prior_log",small,"log"),
        ("var_bound",small,"variance"),("ratio_var",big,"variance"),("square",big,"square"),
        ("crest",big,"crest"),("defect",big,"defect"),("proxy","NaN","proxy"),
        ("penalized",0,"penalized"),("free",small,"custody")]:
        yield ["gpu","policies",0,k],val,why
    for k in v.STATE:
        yield ["gpu","states",23,k],"-1.0000000000000000e+00","range."+k
    for k in ("width","length","seed"):
        yield ["gpu","states",0,k],0,"states.order"
    for name in v.DOCS:
        for old,new in [("SM_86","SM_80"),("262145","262144"),("0.0008162786","0.008162786"),
                        ("E2 R4 benefit | FAIL","E2 R4 benefit | PASS"),("3.822977e+41","3.822977e-41"),
                        ("209/1000","208/1000"),("1.117953e-06","1.117953e-07")]:
            v.need(old in docs[name],"missing document target "+old)
            yield ["docs",name],docs[name].replace(old,new,1),"text."+name
        for leak in ("NVIDIA","INTERNAL"+"-99","/"+"home/example","\u2014","python3"):
            yield ["docs",name],docs[name]+leak,"clean."+name


def trial(job):
    path,val,want = job
    c,docs = deepcopy(BASE)
    if path[0]=="docs":
        docs[path[1]] = val
    else:
        dest = c
        for k in path[:-1]:
            dest = dest[k]
        if type(dest[path[-1]])==type(val) and dest[path[-1]]==val:
            raise ValueError(path)
        dest[path[-1]] = val
    try:
        v.verify(c,docs)
    except v.Invalid as why:
        return None if str(why)==want else ("wrong",path,want,str(why))
    return ("survived",path)


INPUT_COUNT = 176
SOURCE_COUNT = 36


def source_cases():
    # Weaken local self-checks together with the affected expressions to
    # require a second derivation, including on the assembly path.
    for code, edits in [
        ("full", [("2*cap*gap","cap*gap"), ("separate>same","separate>0")]),
        ("spike", [("anchor+(n-1)*ext","anchor+(n-2)*ext")]),
        ("variance", [("var = dot(p,","var = 2*dot(p,"), ("var==F(1,8)","var>0")]),
        ("offset", [("m = 2**31","m = 2**31-1")]),
        ("det", [("prod(d)*(1-mass)","prod(d)*(1+mass)"), ('check(det(a)==determinant','check(True')]),
        ("poly", [("poly = prod(","poly = 1+prod("), ("check(poly==det(","check(poly-1==det(")]),
        ("wy", [("k[i],v[i])","k[i],-v[i])"), ('check(s==base,"prefix")','check(len(s)==len(base),"prefix")')]),
        ("pivot", [("pivot=det(a)","pivot=det(a)+1")]),
        ("rotation", [("e = max(map(peak,err))","e = 2*max(map(peak,err))")]),
        ("deletion", [("bound=2*a","bound=a")]),
        ("ratchet", [("bisect_left(G8,m/(6*a))","bisect_left(G8,m/(6*a)+(m==48))")]),
        ("fixed", [('s = scale(m,"NV")','s = scale(m,"NV")-1'), ('check(x==54','check(x>0')]),
    ]:
        yield "exact.py", edits, "independent."+code

    verifier = "verify_nvidia_convergence.py"
    for key, old, new in [
        ("defect","1e-10","1e-6"), ("zero","1e-12","1e-8"), ("attention","1e-5","1e-4"),
        ("fp32","1e-5","1e-4"), ("bf16","0.05","0.1"), ("product","1e-6","1e-5"),
        ("channel","1e-3","1e-5"), ("drift","0.1","0.5"),
    ]:
        yield verifier, [(f'{key}="{old}"',f'{key}="{new}"')], "design."+key
    yield verifier, [("50<<20, 4<<30","51<<20, 4<<30")], "guard.before.used"
    yield verifier, [("50<<20, 4<<30","50<<20, 8<<30")], 'guard.result["reserved"]'
    yield verifier, [('same(SEEDS,seeds,"design.seeds")','pass')], "probe.design.seeds"
    yield verifier, [('same(GATES.get(key),value,"design."+key)','pass'),
                     ('same(EPS,F(rules["defect"]),"design.epsilon")','pass')], "probe.design.defect"
    yield verifier, [('digest==SEAL','len(digest)==len(SEAL)')], "probe.raw"
    yield verifier, [("SEEDS = [1729,2718,3141]","SEEDS = [1729,2718]")], "design.seeds"
    # The raw sample and its local seal are changed together in this trial.
    yield verifier, [(v.SEAL,"REPLACEMENT_SEAL")], "independent.raw"

    for code, old, new in [
        ("ledger",'direction = 1 if case=="spike" else -1','direction = -1 if case=="spike" else 1'),
        ("ledger",'worst(s,"bf16")<F(gates["bf16"])','worst(s,"bf16")>F(gates["bf16"])'),
        ("binding.gate","combined discrepancy {sym['gate']}","combined discrepancy 209/1000"),
        ("binding.det","Mixed determinant | {mixed['det']}","Mixed determinant | 2/64"),
        ("binding.seeds","averages {seed_count} seeds","averages three seeds"),
        ("binding.deletion","{diameter}a$","a$"),
    ]:
        yield "report.py", [(old,new)], "independent."+code

    for code, old, new in [
        ("full","top * (top-grid[-2])","top * (top-grid[-2])/2"),
        ("variance","Q(1, 4)*(Q(3, 2)+3)","Q(1, 3)*(Q(3, 2)+3)"),
        ("wy","innovation = 5 -","innovation = 5 +"),
    ]:
        yield "independent_checks.py", [(old,new)], "independent."+code


def source_trial(job):
    filename, edits, want = job
    flags = ["-I","-B"]
    if sys.flags.optimize:
        flags.append("-O")
    if "error" in sys.warnoptions:
        flags.extend(["-W","error"])
    env = dict(os.environ, CUDA_VISIBLE_DEVICES="", PYTHONDONTWRITEBYTECODE="1")
    with TemporaryDirectory(prefix="verification-") as tmp:
        root = Path(tmp)
        for path in v.ROOT.iterdir():
            if path.is_file() and path.suffix in (".md",".json",".py",".txt"):
                shutil.copyfile(path,root/path.name)
        target = root/filename
        source = target.read_text()
        for old,new in edits:
            v.need(source.count(old)==1,"source target "+old)
            if new=="REPLACEMENT_SEAL":
                sample = v.read(v.RAW)
                sample["samples"] += 8
                data = v.dump(sample).encode()
                (root/v.RAW).write_bytes(data)
                new = hashlib.sha256(data).hexdigest()
            source = source.replace(old,new)
        target.write_text(source)
        for command in (["assemble.py"],["run_r4.py","--write","--jobs","1"]):
            result = subprocess.run([sys.executable,*flags,*command],cwd=root,env=env,
                                    text=True,capture_output=True,timeout=15)
            if result.returncode == 0:
                return ("survived",filename,edits,command)
            if (result.returncode != 1 or result.stdout or
                    result.stderr != "Invalid: "+want+"\n"):
                return ("wrong",filename,edits,command,want,result.stderr[-500:])
        v.need(not list(root.rglob("*.pyc")) and not list(root.rglob("__pycache__")),"cache")


def main():
    global BASE
    parser = argparse.ArgumentParser(allow_abbrev=False)
    parser.add_argument("--jobs",type=int,choices=(1,2),default=2)
    args = parser.parse_args()
    BASE = v.load()
    v.verify(*BASE)
    jobs = list(cases(*BASE))
    sources = list(source_cases())
    v.need(len(jobs)==INPUT_COUNT and len(sources)==SOURCE_COUNT,"coverage")
    with ProcessPoolExecutor(args.jobs,mp_context=multiprocessing.get_context("fork")) as pool:
        failures = [x for x in pool.map(trial,jobs,chunksize=3) if x]
        failures.extend(x for x in pool.map(source_trial,sources) if x)
    if failures:
        raise SystemExit(str(failures))
    count = len(jobs)+len(sources)
    print(f"mutants={count} killed={count} survivors=0 misattributions=0 exception_only=0",
          f"inputs={len(jobs)} sources={len(sources)}")


if __name__=="__main__":
    main()

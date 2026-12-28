"""One fresh process per implementation and length, all wall samples retained."""
import csv
import json
import os
from pathlib import Path
import platform
import resource
from statistics import median
import subprocess
import sys
from time import perf_counter_ns
import tracemalloc

import numpy as np
import avian
import block
import graph
from native import Native


def time_call(fn, n):
    for _ in range(2):
        fn()
    reps = max(1, 4096//n)
    wall = []
    for _ in range(9):
        start = perf_counter_ns()
        for _ in range(reps):
            fn()
        wall.append(perf_counter_ns()-start)
    return wall, reps


def worker(arm, n):
    d, k = 32, 4
    rng = np.random.default_rng(n)
    x, g = rng.normal(size=(2,n,d))
    src = avian.neighbors(n,k)
    p = block.initialize(d)
    ok = np.ones(n)
    steps = np.argsort(rng.random((n,5)), axis=1).astype(np.int32)
    if arm == "cpp":
        engine = Native()
        fwd, buffers = engine.prepare_word(x, src, steps, ok, p)
        fwd()
        feat = buffers[-2]
        fwd_bytes = sum(v.nbytes for v in buffers)
        if fwd_bytes != (16*d + 4*k + 88)*n + 8*(7*d+1):
            raise ArithmeticError("live buffer count")
    else:
        engine = block
        # Match the native prepared inputs. Skip packet validation for the prefix.
        def fwd():
            z = graph.prefix(steps)
            f = (z-2)*.5
            return block.forward(x,src,f,ok,p)
        feat = (graph.prefix(steps)-2)*.5
        fwd_bytes = None
    def bwd():
        return engine.backward(x,src,feat,ok,p,g)
    fw, reps = time_call(fwd,n)
    bw, _ = time_call(bwd,n)
    rss_kib = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
    tracemalloc.start()
    fwd()
    peak = tracemalloc.get_traced_memory()[1]
    tracemalloc.stop()
    return dict(engine=arm, length=n, d=d, degree=k, batch_calls=reps,
                fwd_ns=median(fw)/reps, bwd_ns=median(bw)/reps,
                fwd_tokens_s=round(n*1e9*reps/median(fw)),
                bwd_tokens_s=round(n*1e9*reps/median(bw)),
                live_native_fwd_bytes=fwd_bytes, traced_extra_fwd_bytes=peak,
                peak_process_kib=rss_kib, dense_one_fp64_matrix_bytes=n*n*8,
                samples_fwd_ns=fw, samples_bwd_ns=bw)


def main(out):
    rows = []
    for power in range(6,14):
        for arm in ("cpp","numpy"):
            data = subprocess.check_output([sys.executable,"-B",__file__,arm,str(2**power)])
            row = json.loads(data)
            rows.append(row)
            print(row["engine"],row["length"],row["fwd_tokens_s"],row["live_native_fwd_bytes"])
    with (out/"scaling.csv").open("w") as f:
        writer = csv.DictWriter(f, fieldnames=rows[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    cpu = next(s.split(":",1)[1].strip() for s in Path("/proc/cpuinfo").read_text().splitlines()
               if s.startswith("model name"))
    info = dict(cpu=cpu, os=platform.system(), kernel=platform.release(),
                python=platform.python_version(), numpy=np.__version__,
                compiler=subprocess.check_output([os.environ.get("CXX","g++"),"--version"],
                                                 text=True).splitlines()[0],
                env={key: os.environ[key] for key in ("CUDA_VISIBLE_DEVICES","OMP_NUM_THREADS",
                     "PYTHONDONTWRITEBYTECODE","OPENBLAS_NUM_THREADS","MKL_NUM_THREADS")})
    (out/"runtime.json").write_text(json.dumps(info,indent=2)+"\n")


if __name__ == "__main__":
    if len(sys.argv)==3:
        print(json.dumps(worker(sys.argv[1],int(sys.argv[2]))))
    else:
        main(Path(sys.argv[1]))


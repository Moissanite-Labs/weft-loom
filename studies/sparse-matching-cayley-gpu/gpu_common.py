"""Shared lifecycle, timing and board telemetry."""
import gc
import json
from pathlib import Path
import subprocess
import threading
import time
import torch


def start():
    torch.cuda.set_device(0)
    torch.cuda.init()
    torch.empty(1, device="cuda:0")
    if torch.cuda.get_device_capability(0) != (8, 6):
        raise RuntimeError("expected sm86")
    torch.cuda.set_per_process_memory_fraction(0.68)
    torch.cuda.reset_peak_memory_stats()
    torch.set_num_threads(2)


def clean():
    gc.collect()
    torch.cuda.synchronize()
    torch.cuda.empty_cache()
    n = torch.cuda.memory_allocated()
    if n or torch.cuda.max_memory_allocated() >= 6 * 2**30:
        raise RuntimeError(f"live bytes {n} or memory limit exceeded")
    print("live bytes", n, "peak MiB", torch.cuda.max_memory_allocated()/2**20, flush=True)
    torch.cuda.reset_peak_memory_stats()


def save(path, data):
    dest = Path(path)
    temp = dest.with_suffix(".partial")
    temp.write_text(json.dumps(data, indent=2, sort_keys=True, allow_nan=False)+"\n")
    temp.replace(dest)


class Meter:
    """Time-weighted board draw using midpoint timestamps and endpoint extension."""
    def __init__(self):
        self.end = threading.Event()
        self.p = []

    def sample(self):
        while True:
            t = time.perf_counter()
            s = subprocess.check_output(["nvidia-smi", "--query-gpu=power.draw",
                                         "--format=csv,noheader,nounits"], text=True)
            self.p.append(((t+time.perf_counter())/2, float(s.splitlines()[0])))
            if self.end.wait(max(0, .2-(time.perf_counter()-t))):
                return

    def begin(self):
        torch.cuda.synchronize()
        self.t = threading.Thread(target=self.sample, daemon=True)
        self.t.start()
        self.t0 = time.perf_counter()
        return self.t0

    def finish(self, tokens):
        torch.cuda.synchronize()
        stop = time.perf_counter()
        self.end.set()
        self.t.join()
        dt = stop-self.t0
        times = [self.t0]+[min(stop,max(self.t0,(a[0]+b[0])/2))
                           for a,b in zip(self.p,self.p[1:])]+[stop]
        joules = sum(w*(r-l) for (_,w),l,r in zip(self.p,times,times[1:]))
        return dict(seconds=dt, tokens=tokens, tok_s=tokens/dt, samples=len(self.p),
                    avg_power_w=joules/dt, energy_wh_run=joules/3600,
                    energy_j_per_tok=joules/tokens, energy_tok_per_j=tokens/joules)

"""Single-board measurements. Import only in a K-06 guarded child."""
from pathlib import Path
import os, sys, ctypes as C, gc, time, json, hashlib, threading, subprocess
from statistics import median

def need(test, msg):
    if not test:
        raise RuntimeError(msg)

P = Path('PREREGISTRATION.json')
R = Path('receipts')
def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()
seal = sha(P)
need(seal == 'f99d280829ac5254096d92aefbff07c7ed5d0cbb8a40d5c40a7f9de39a968e10', 'preregistration hash')
plan = json.loads(P.read_text())
need(sha('INPUT_SHA256SUMS') == plan['inputs_sha256'], 'input manifest')
for line in Path('INPUT_SHA256SUMS').read_text().splitlines():
    digest, name = line.split('  ')
    need(sha(Path(name).expanduser()) == digest, name)
for key, value in dict(ALETHEIA_RESOURCE_GUARD_ACTIVE='1', ALETHEIA_POOL_NAME='heavy',
                       CUDA_VISIBLE_DEVICES='0', WEIGHTS='0', NVIDIA_TF32_OVERRIDE='0',
                       PYTORCH_CUDA_ALLOC_CONF='expandable_segments:True').items():
    need(os.getenv(key) == value, key)
need(Path(os.environ['ALETHEIA_RESOURCE_GUARD_LOCK']).name=='heavy_model_loader.lock','heavy lock')
import numpy as np
import torch as T

def dump(path, data):
    tmp = path.with_suffix('.tmp')
    tmp.write_text(json.dumps(data, sort_keys=True, allow_nan=False, separators=(',',':'))+'\n')
    tmp.replace(path)

class Memory(C.Structure):
    _fields_ = [(n, C.c_ulonglong) for n in ('total','free','used')]

class Board:
    def __init__(self):
        self.lib = C.CDLL('libnvidia-ml.so.1')
        self.handle = C.c_void_p()
        self.call(self.lib.nvmlInit_v2)
        self.call(self.lib.nvmlDeviceGetHandleByIndex_v2, 0, C.byref(self.handle))
        self.peak = 0

    @staticmethod
    def call(fn, *args):
        rc = fn(*args)
        need(rc == 0, f'{fn.__name__} returned {rc}')

    def sample(self):
        p, m = C.c_uint(), Memory()
        self.call(self.lib.nvmlDeviceGetPowerUsage, self.handle, C.byref(p))
        now = time.monotonic_ns()
        self.call(self.lib.nvmlDeviceGetMemoryInfo, self.handle, C.byref(m))
        self.peak = max(self.peak, m.used)
        need(p.value>0 and self.peak<7.2*2**30, 'board ceiling or power')
        return [now, p.value, m.used]

    def measure(self, fn, depth=None):
        """fn completes one paired solve or one batch of K steps. No graph capture."""
        samples, errors, walls = [], [], []
        done = threading.Event()
        def poll():
            try:
                while not done.wait(0.01):
                    samples.append(self.sample())
            except BaseException as exc:
                errors.append(exc)
        fn()
        T.cuda.synchronize()
        T.cuda.reset_peak_memory_stats()
        thread = threading.Thread(target=poll, daemon=True)
        thread.start()
        try:
            a = self.sample()
            while True:
                tic = time.perf_counter_ns()
                fn()
                T.cuda.synchronize()
                walls.append((time.perf_counter_ns()-tic)*1e-6)
                if time.monotonic_ns()-a[0] >= 500000000 and (depth or len(walls)>=9):
                    break
            b = self.sample()
        finally:
            done.set()
            thread.join()
        if errors:
            raise errors[0]
        tr = [a]+[p for p in sorted(samples) if a[0]<p[0]<b[0]]+[b]
        seconds = (b[0]-a[0])*1e-9
        j = sum((y[0]-x[0])*(x[1]+y[1]) for x,y in zip(tr,tr[1:]))/2e12
        n = len(walls)
        units = n*4096
        row = dict(passes=n,seconds=seconds,trace=tr,joules=j,nvml_avg_power_w=j/seconds,
                   energy_wh_run=j/3600,board_mib=max(p[2] for p in tr)/2**20,
                   peak_mib=T.cuda.max_memory_allocated()/2**20)
        if depth:
            row.update(energy_j_per_tok=j/units,energy_tok_per_j=units/j,
                       energy_j_per_step=j/(n*depth),tok_s=units/seconds)
        else:
            row.update(energy_j_per_solve=j/units,energy_solves_per_j=units/j,
                       solves_s=units/seconds,wall_ms=walls[:9],median_wall_ms=median(walls[:9]))
        return row

def execute(phase, run):
    board = Board()
    T.manual_seed(9009)
    T.backends.cuda.matmul.allow_tf32 = False
    T.backends.cudnn.allow_tf32 = False
    T.cuda.init()
    need(T.cuda.device_count()==1 and 'RTX 3080' in T.cuda.get_device_name(), 'GPU')
    T.cuda.set_per_process_memory_fraction(0.795)
    info = dict(device=T.cuda.get_device_name(),torch=str(T.__version__),cuda=T.version.cuda,
                numpy=np.__version__,python=sys.version.split()[0],tf32=T.backends.cuda.matmul.allow_tf32,
                allocator=os.environ['PYTORCH_CUDA_ALLOC_CONF'],pool=os.environ['ALETHEIA_POOL_NAME'],
                prereg=seal,sources=sha(R/(phase+'.sources')),start_ns=time.time_ns(),pid=os.getpid())
    print(info)
    run(board)
    gc.collect()
    T.cuda.synchronize()
    T.cuda.empty_cache()
    info.update(live=T.cuda.memory_allocated(),reserved=T.cuda.memory_reserved(),
                peak_sampled_bytes=board.peak,end_ns=time.time_ns())
    print(info)
    dump(R/(phase+'.host.json'),info)
    board.call(board.lib.nvmlShutdown)
    need(info['live']==0,'live CUDA allocations')

"""Guarded CUDA lifecycle and board-only NVML power integration."""
import os, time, threading, gc, ctypes as C, sys, subprocess
import torch, triton
from inputs import ROOT,read,write,filehash,need,digest
LIMIT=6.8*2**30
class Memory(C.Structure):
    _fields_=[(k,C.c_ulonglong) for k in ('total','free','used')]

def integrate(tr,tokens):
    s=(tr[-1][0]-tr[0][0])/1e9
    j=sum((b[0]-a[0])*(b[1]+a[1]) for a,b in zip(tr,tr[1:]))/2e12
    return dict(tokens=tokens,wall_s=s,nvml_avg_power_w=j/s,energy_j_per_tok=j/tokens,
                energy_tok_per_j=tokens/j,energy_wh_run=j/3600,sample_hz=(len(tr)-1)/s)

class Board:
    def __init__(self):
        self.lib=C.CDLL('libnvidia-ml.so.1')
        self.call('nvmlInit_v2')
        self.handle=C.c_void_p()
        self.call('nvmlDeviceGetHandleByIndex_v2',0,C.byref(self.handle))
        self.trace=[]
        self.error=[]
        self.stop=threading.Event()
        self.meters={}
        self.thread=threading.Thread(target=self.track,daemon=True)
        self.thread.start()

    def call(self,name,*args):
        need(getattr(self.lib,name)(*args)==0,name)

    def sample(self):
        p=C.c_uint()
        mem=Memory()
        self.call('nvmlDeviceGetPowerUsage',self.handle,C.byref(p))
        self.call('nvmlDeviceGetMemoryInfo',self.handle,C.byref(mem))
        need(0<p.value and 0<mem.used<LIMIT,'power or board memory')
        return [time.monotonic_ns(),p.value,mem.used]

    def track(self):
        try:
            while not self.stop.is_set():
                self.trace.append(self.sample())
                self.stop.wait(.01)
        except BaseException as err:
            self.error.append(str(err))

    def measure(self,key,tokens,fn):
        need(key not in self.meters and not self.error,key)
        torch.cuda.synchronize()
        start=self.sample()
        out=fn()
        torch.cuda.synchronize()
        end=self.sample()
        trace=[start]+[v for v in self.trace if start[0]<v[0]<end[0]]+[end]
        m=integrate(trace,tokens)
        need(m['sample_hz']>=10 and len(trace)>=3 and not self.error,'sampling '+key)
        self.meters[key]=dict(**m,trace_ns_mW_bytes=trace)
        return out,m

    def close(self):
        self.stop.set()
        self.thread.join()
        self.call('nvmlShutdown')
        need(not self.error and self.trace,'NVML failed')

def cleanup():
    gc.collect()
    torch.cuda.synchronize()
    torch.cuda.empty_cache()

def run(name,fn):
    os.chdir(ROOT)
    seal=filehash('PREREGISTRATION.json')
    need(read('PREREGISTRATION.json')['gpu']== 'RTX 3080 Laptop GPU','device plan')
    need(seal==(ROOT/'PREREGISTRATION.sha256').read_text().split()[0],'seal')
    pre=read('PREREGISTRATION.json')
    need(os.environ.get('RESOURCE_GUARD_LOCK') and os.environ.get('HF_HUB_OFFLINE')=='1','guard')
    need(subprocess.run(['pgrep','-x','lake|lean|leanchecker']).returncode==1,'Lean')
    for path,sha in pre['files'].items():
        need(filehash(path)==sha,path)
    meta=dict(prereg=seal,script=filehash(sys.argv[0]),started_ns=time.time_ns(),
              torch=str(torch.__version__),cuda=torch.version.cuda,triton=triton.__version__)
    path=ROOT/'STAGE1_VERDICT.json'
    stage=read(path) if path.exists() else dict(prereg=seal,runs={})
    need(stage['prereg']==seal,'new preregistration')
    need(name not in stage['runs'] or stage['runs'][name].get('state')=='ERROR','duplicate')
    stage['runs'][name]=meta
    torch.set_num_threads(3)
    torch.cuda.set_device(0)
    torch.cuda.init()
    torch.empty(1,device='cuda:0')
    torch.cuda.reset_peak_memory_stats(0)
    torch.cuda.set_per_process_memory_fraction(.74,0)
    meta['device']=torch.cuda.get_device_name(0)
    need(pre['gpu'] in meta['device'],'wrong device')
    board=Board()
    try:
        out=fn(board,pre)
        torch.cuda.synchronize()
        write(name+'.json',out)
        del out
        meta.update(state='RECORDED',result=filehash(name+'.json'),power=digest(board.meters))
    except BaseException as e:
        meta.update(state='ERROR',error=str(e))
        raise
    finally:
        meta.update(peak_allocated=torch.cuda.max_memory_allocated(),peak_reserved=torch.cuda.max_memory_reserved(),
                    flushed_ns=time.time_ns())
        write(path,stage)
        board.close()
        write(name+'.power.json',dict(meters=board.meters,continuous_ns_mW_bytes=board.trace))
        meta.update(peak_nvml=max(x[2] for x in board.trace),trace=filehash(name+'.power.json'))
        del board
        cleanup()
        meta.update(cleanup_bytes=torch.cuda.memory_allocated(),teardown_ns=time.time_ns())
        write(path,stage)
        print(name,meta,flush=True)
        need(meta['cleanup_bytes']==0 and max(meta['peak_reserved'],meta['peak_nvml'])<LIMIT,'memory cleanup')

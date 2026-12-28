"""Guarded hardware metering. Clock times are monotonic seconds."""
import os, csv, gc, json, signal, threading, subprocess, time
from pathlib import Path
import torch
from time import perf_counter as now

def check(ok,message):
    if not ok:
        raise RuntimeError(message)

def save(name,rows):
    with open(name,'w',newline='') as f:
        writer=csv.DictWriter(f,fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)

def dump(name,data):
    Path(name).write_text(json.dumps(data,allow_nan=False,indent=2)+'\n')

class Meter:
    def __init__(self):
        self.samples=[]
        self.proc=subprocess.Popen(['nvidia-smi','-i','0','--query-gpu=power.draw,memory.used',
             '--format=csv,noheader,nounits','-lms','40'],stdout=subprocess.PIPE,text=True)
        self.thread=threading.Thread(target=self.read,daemon=True)
        self.thread.start()
    def read(self):
        for line in self.proc.stdout:
            w,m=line.split(',')
            self.samples.append((now(),float(w),int(m)))
            if int(m)>5400:
                os.kill(os.getpid(),signal.SIGINT)
    def close(self):
        self.proc.terminate()
        self.proc.wait(timeout=3)
        self.thread.join()
        self.proc.stdout.close()
    def window(self,t0,t1,count):
        samples=[(t,w,m) for t,w,m in self.samples if t0<=t<=t1]
        check(len(samples)>=2 and count>0,'insufficient telemetry')
        edges=[t0]+[(u[0]+v[0])/2 for u,v in zip(samples,samples[1:])]+[t1]
        j=sum(row[1]*(b-a) for a,b,row in zip(edges,edges[1:],samples))
        return dict(start=t0,end=t1,seconds=t1-t0,samples=len(samples),units=count,
                    nvml_avg_power_w=j/(t1-t0),energy_wh_run=j/3600,
                    energy_j_per_tok=j/count,energy_tok_per_j=count/j,
                    board_peak_mib=max(r[2] for r in samples))

def run(name,budget,work):
    check(os.environ.get('RESOURCE_GUARD_ACTIVE')=='1','guard required')
    def stop(*_):
        raise TimeoutError('compute budget')
    signal.signal(signal.SIGALRM,stop)
    signal.alarm(budget-8)
    t0=now()
    meter=Meter()
    info=dict(start=t0,torch=torch.__version__,cuda=torch.version.cuda)
    try:
        torch.cuda.init()
        torch.cuda.reset_peak_memory_stats()
        torch.cuda.set_per_process_memory_fraction(.49)
        props=torch.cuda.get_device_properties(0)
        info.update(name=props.name,sm=10*props.major+props.minor,memory=props.total_memory)
        check('3080 Laptop' in props.name and info['sm']==86,'device mismatch')
        info['driver'],clk=subprocess.check_output(['nvidia-smi','--query-gpu=driver_version,clocks.max.memory',
            '--format=csv,noheader,nounits','-i','0'],text=True).strip().split(',')
        import ctypes as c
        lib=c.CDLL('libnvidia-ml.so.1')
        dev=c.c_void_p()
        bus=c.c_uint()
        check(lib.nvmlInit_v2()==lib.nvmlDeviceGetHandleByIndex_v2(0,c.byref(dev))==0,'NVML init')
        check(lib.nvmlDeviceGetMemoryBusWidth(dev,c.byref(bus))==0,'memory bus')
        lib.nvmlShutdown()
        info.update(memory_clock_mhz=int(clk),bus_bits=bus.value,peak_gbs=2*int(clk)*bus.value/8000)
        print(info,flush=True)
        torch.manual_seed(42)
        work(meter,info)
        torch.cuda.synchronize()
    except BaseException as exc:
        import traceback
        traceback.print_exception(exc)
        traceback.clear_frames(exc.__traceback__)
        exc.__traceback__=None
        raise
    finally:
        signal.alarm(0)
        gc.collect()
        torch.cuda.empty_cache()
        info['final_allocated_bytes']=torch.cuda.memory_allocated()
        info['end']=now()
        info['elapsed_s']=info['end']-t0
        meter.close()
        info['board_peak_mib']=max((m for _,_,m in meter.samples),default=0)
        save(name+'_power.csv',[dict(time=t,power_w=w,mib=m) for t,w,m in meter.samples])
        dump(name+'_device.json',info)
        print(info,flush=True)
        check(info['final_allocated_bytes']==0 and 0<info['board_peak_mib']<=5632 and info['elapsed_s']<budget,'teardown')

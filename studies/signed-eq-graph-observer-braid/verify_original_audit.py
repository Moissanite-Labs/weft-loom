"""Original GPU-era audit script, preserved for reference only.

It requires the original training environment (CUDA stack, local model and
dataset caches, pyarrow and tokenizers) and the prior-study input directory,
none of which ship with this repository. Fresh-clone replay of every checkable
identity, gate and mutation uses verify_standalone.py instead.
"""
import ast, math, sys, hashlib, re, os, subprocess
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from inputs import A6,ROOT,read,encode,need,digest,filehash,inputs,lineage
from graph_fixture import corpus,DEPTHS,TASKS,SERIAL
import law4
from law4 import SOURCES,ARMS,RUNS,gross
SEAL='86c17e9c2e60666764e317344b8d263415605d7ba2ddc228a9f22ceecc7c8a63'
SEEDS=[14011,14029,14057]
SCRIPTS=dict(E1='exp1_signed_eq.py',E2='exp2_invariant_graph.py',E3='exp3_lfm3_deconv.py')

def close(a,b):
    return math.isclose(a,b,rel_tol=1.e-12,abs_tol=1.e-12)

def pin_file(name,content,pre):
    need(hashlib.sha256(content).hexdigest()==pre['files'][name],'source '+name)

def replay_spans():
    # Use the pinned local tokenizer and parquet reader without importing torch.
    import pyarrow.parquet as pq
    from tokenizers import Tokenizer
    from inputs import H
    tok=Tokenizer.from_file(str(Path(os.environ.get('TOKENIZER_FILE',str(H/'external/quantized-v2/tokenizer.json')))))
    windows=read('windows.json')
    checked=0
    exact=0
    for tag in SOURCES:
        plan=lineage(tag)
        for fn in plan['files']:
            if tag=='arabic':
                doc=read(H/fn)['full_text']
            else:
                rows=pq.read_table(H/fn).to_pylist()
                strings=[r['text' if tag=='wiki' else 'code'] for r in rows]
                byid={i if tag=='wiki' else r['task_id']:strings[i] for i,r in enumerate(rows)}
                split=Path(fn).name.split('-')[0]
                for name,records in windows.items():
                    if name.startswith(tag+'_'+split):
                        for row,offset,hexstr in records:
                            chunk=bytes.fromhex(hexstr)
                            need(strings[row].encode()[offset:offset+len(chunk)]==chunk,'span')
                            checked+=1
            for w in plan['windows']:
                if w['file']==fn:
                    k=w['record']
                    raw=doc[k:k+256] if tag=='arabic' else byid[k]
                    ids=tok.encode(raw[w['start_char']:],add_special_tokens=False).ids[:64]
                    need(ids==w['ids'],'re-tokenization')
                    exact+=1
    need(exact==192 and checked==2768,'source counts')

def check_seal(pre):
    need(digest(pre)==digest(read('PREREGISTRATION.json')) and filehash('PREREGISTRATION.json')==SEAL and
         Path('PREREGISTRATION.sha256').read_text()==SEAL+'  PREREGISTRATION.json\n','seal')
    need(pre['seeds']==SEEDS,'seeds')
    for name in pre['files']:
        pin_file(name,Path(name).read_bytes(),pre)
    for f in sorted(ROOT.glob('*.py')):
        need(not any(isinstance(n,ast.Assert) for n in ast.walk(ast.parse(f.read_bytes()))),'optimizable condition')
    need(inputs()==pre['inputs'],'inputs')
    python=Path(sys.executable)
    args=[str(python),'-I','-B']+(['-O'] if sys.flags.optimize else [])+(['-W','error'] if 'error' in sys.warnoptions else [])
    code="import sys; sys.path.insert(0,'.'); import verify_original_audit as v; v.replay_spans()"
    child=subprocess.run(args+['-c',code],capture_output=True,env=dict(os.environ,HF_HUB_OFFLINE='1',
                         TOKENIZERS_PARALLELISM='false',TMPDIR=str(ROOT/'.tmp')))
    need(child.returncode==0 and not child.stderr,'source replay '+child.stderr.decode(errors='replace'))
    windows=read('windows.json')
    for name,counts in [('wiki',[2048,128,256]),('python',[128,16,64])]:
        seen=set()
        for key,n in zip(['train','validation','test'],counts):
            rows=windows[name+'_'+key]
            need(len(rows)==n and len(set(i for i,j,x in rows))==n,'row count')
            for i,j,x in rows:
                b=bytes.fromhex(x)
                need(i>=0 and j>=0 and len(b)==65 and b[:64] not in seen and b[1:] not in seen,'split overlap')
                seen.update((b[:64],b[1:]))
    ids=set()
    for tag,n in [('wiki_test',64),('wiki_test128',128),('wiki_test256',256)]:
        for i,j,x in windows[tag]:
            need(i not in ids and len(bytes.fromhex(x))==n+1,'test overlap')
            ids.add(i)
    return windows

def check_host(stage,pre):
    need(stage['prereg']==SEAL and set(stage['runs'])==set(RUNS),'runs')
    times=[]
    for k,m in stage['runs'].items():
        need(m['prereg']==SEAL and m['script']==pre['files'][SCRIPTS[k]],'receipt source')
        need(m['state']=='RECORDED' and 'error' not in m,'incomplete run')
        need(m['device']=='NVIDIA GeForce RTX 3080 Laptop GPU' and
             all(m[f]==pre['host'][f] for f in ('torch','cuda','triton')),'stack')
        need(pre['sealed_ns']<m['started_ns']<m['flushed_ns']<m['teardown_ns']<m['started_ns']+900*10**9,'chronology')
        times.append((m['started_ns'],m['teardown_ns']))
        need(m['cleanup_bytes']==0,'live tensors')
        need(0<m['peak_allocated']<=m['peak_reserved']<6.8*2**30 and 0<m['peak_nvml']<6.8*2**30,'VRAM ceiling')
        need(0<=m['post_exit_mib']<50 and m['post_exit_mib']==int(Path(k+'.post_mib').read_text()),'post exit')
        log=Path(k+'.log').read_text()
        need(filehash(k+'.log')==m['log'] and 'PREREGISTRATION.json: OK' in log and
             k+' guard ' in log and 'no Lean' in log and 'post_exit_mib='+str(m['post_exit_mib'])+' rc=0' in log
             and m['result'] in log and m['power'] in log,'guard log')
    times.sort()
    need(all(a[1]<b[0] for a,b in zip(times,times[1:])),'overlap')
    need(times[-1][1]-times[0][0]<1680*10**9,'GPU budget')

def trace_check(tr):
    need(len(tr)>=3 and all(a[0]<b[0] for a,b in zip(tr,tr[1:])),'trace order')
    need(all(type(t)==int and 0<w<500000 and 0<used<6.8*2**30 for t,w,used in tr),'sensor range')
    v=gross(tr)
    need(v['sample_hz']>=10,'polling rate')
    return v

def check_meter(m,expected):
    tr=m['trace_ns_mW_bytes']
    v=trace_check(tr)
    need(m['tokens']==expected and expected>0,'power tokens')
    need(all(close(m[k],x) for k,x in v.items()),'integral')
    joules=v['energy_wh_run']*3600
    need(close(m['energy_j_per_tok'],joules/expected) and
         close(m['energy_tok_per_j'],expected/joules),'efficiency')

def check_power(powers,stage,counts):
    for k,p in powers.items():
        continuous=p['continuous_ns_mW_bytes']
        trace_check(continuous)
        need(max(s[2] for s in continuous)==stage['runs'][k]['peak_nvml'],'peak')
        need(p['meters'].keys()==counts[k].keys(),'meter coverage')
        ranges=[]
        for key,m in p['meters'].items():
            check_meter(m,counts[k][key])
            tr=m['trace_ns_mW_bytes']
            a,b=tr[0][0],tr[-1][0]
            ranges.append((a,b))
            need([v for v in continuous if a<v[0]<b]==tr[1:-1],'interior samples')
        ranges.sort()
        need(all(a[1]<b[0] for a,b in zip(ranges,ranges[1:])),'overlapping meters')

def check_solves(v,n):
    hist={int(k):count for k,count in v['hist'].items()}
    need(v['solves']==sum(hist.values())==n and all(0<k<=64 and c>0 for k,c in hist.items()),'solve budget')
    need(v['ticks']==sum(k*c for k,c in hist.items()),'tick accounting')
    need(len(v['max_ratio'])==len(v['max_residual'])==max(hist),'tick coverage')
    need(all(0<=x<4 for x in v['max_ratio']),'iterate norm')
    need(0<=v['worst_exit']<1.e-4 and all(0<=x<math.inf for x in v['max_residual']) and
         v['max_residual'][-1]<=v['worst_exit'],'residual')

def check_e1(data,meters):
    arms={'Base':0,'Signed':-2,'WrongSign':2,'InertialWave':None}
    order=[(s,list(arms)[(i+j)%4]) for i,s in enumerate(SEEDS) for j in range(4)]
    need([(r['seed'],r['arm']) for r in data]==order,'E1 coverage')
    need(len(set(r['parameters'] for r in data))==1 and data[0]['parameters']>400000,'parameter match')
    counts={}
    for r in data:
        key=str(r['seed'])+'/'+r['arm']+'/'
        need(r['gamma']==arms[r['arm']],'gamma')
        need(len(r['vjp'])==3 and all(0<=x<.001 for x in r['vjp']),'VJP')
        loss=r['losses']
        need(len(loss)==128 and all(len(l)==2 and min(l)>=0 for l in loss) and loss[0]!=loss[-1],'training')
        need(set(r['train'])=={'forward','adjoint'},'adjoint')
        for v in r['train'].values():
            check_solves(v,512)
        check_solves(r['decode']['solves']['forward'],256)
        check_solves(r['evaluation']['solves']['forward'],320)
        for phase,field,units,tok in [('train','train_ms_step',128,262144),('decode','decode_ms_tok',64,64)]:
            need(close(r[field],1000*meters[key+phase]['wall_s']/units),'wall time')
            counts[key+phase]=tok
        learned=r['evaluation']['learned']
        need(len(learned)==4,'blocks')
        for v in learned:
            need(.94999<v['a_mean']<1.05001 and .11999<v['b_mean']<.26001 and .11<v['ratio']<.28,'learned spectrum')
            if r['gamma'] is not None:
                need(0<=v['rho']<=v['rho_max']<1,'Cayley')
        ev=r['evaluation']['metrics']
        for name,n in [('wiki_validation',128),('wiki_test',256),('wiki_test128',64),('wiki_test256',64)]:
            win=ev[name]['windows']
            need(len(win)==n and min(win)>0 and close(sum(win)/n,ev[name]['nll']),'NLL aggregation')
        for t in ('64','128','256'):
            q=ev[t]
            need(q['total']==512 and 0<=q['correct']<=512 and q['accuracy']==q['correct']/512,'phase')
    return counts

def replay_graphs(w,pre):
    text=[list(bytes.fromhex(x)) for tag in ('wiki','python') for _,_,x in w[tag+'_test']]
    refs={}
    for seed in SEEDS:
        for h in DEPTHS:
            for task in TASKS:
                rows,train,gold,pin=corpus(seed,h,task,text)
                need(pre['E2']['graph_plans'][f'{seed}/{h}/{task}']==pin,'graph plan')
                need(len(train)==64 and len(gold)==32 and all(a!=b for a,b in zip(gold[::2],gold[1::2])),'pair balance')
                if task=='distance':
                    need(all(a%2!=b%2 for a,b in zip(gold[::2],gold[1::2])),'parity')
                for mode in SERIAL:
                    refs[seed,h,task,mode]=(pin,gold,sum(map(len,rows[mode])))
    return refs

def check_e2(data,meters,refs):
    need([r['seed'] for r in data]==SEEDS,'E2 coverage')
    counts={}
    for r in data:
        seed=r['seed']
        need(len(r['losses'])==144 and r['losses'][0]!=r['losses'][-1],'mixture training')
        need(set(r['arms'])==set(ARMS),'graph arms')
        base=r['arms']['Neural']
        for arm,rec in r['arms'].items():
            key=f'{seed}/{arm}/'
            if arm!='BagPool':
                need(all(rec[k]==base[k] for k in ('text_sha256','wiki_nll','python_nll')),'pass through')
            need(len(rec['text_wall_s'])==4,'rotations')
            for i,t in enumerate(rec['text_wall_s']):
                meter=key+'text'+str(i)
                need(t==meters[meter]['wall_s'],'text timing')
                counts[meter]=160*32*64
            expected=[(h,t,m) for h in DEPTHS for t in TASKS for m in SERIAL]
            need([(q['h'],q['task'],q['serialization']) for q in rec['graph']]==expected,'graph coverage')
            tokens=0
            for i,q in enumerate(rec['graph']):
                h,task,mode=expected[i]
                pin,gold,n=refs[seed,h,task,mode]
                need(q['fixture']==pin and q['gold']==gold and q['tokens']==n,'graph reference')
                tokens+=n
                pred=q['pred']
                need(len(pred)==32 and all(type(v)==int and 0<=v<256 for v in pred),'answer shape')
                routed=arm=='InvariantGraphLayer' or (arm=='SurfaceRouter' and mode=='canonical')
                need(q['verified']==[routed]*32,'witness')
                if routed:
                    need(pred==gold,'certified answer')
                if arm=='SurfaceRouter' and not routed:
                    need(pred==base['graph'][i]['pred'],'fallback')
                if arm=='BagPool':
                    need(pred[::2]==pred[1::2],'bag invariance')
                ok=[a==b for a,b in zip(gold,pred)]
                need(sum(ok)/32==q['accuracy'],'graph accuracy')
                need(sum(a and b for a,b in zip(ok[::2],ok[1::2]))/16==q['contrast'],'contrast')
            counts[key+'graph']=tokens
    return counts

def check_e3(data):
    need(data['slots']==153 and set(data['sources'])==set(SOURCES),'scale layout')
    counts={}
    perms=set()
    for name,src in data['sources'].items():
        p=lineage(name)
        need(src['study']==p['study'] and src['train']==digest([w['ids'] for w in p['windows'][:48]]) and
             src['test']==digest([w['ids'] for w in p['windows'][56:]]),'lineage')
        fit=src['fit']
        need((fit['n'],fit['rank'],fit['groups'])==(3072,16,64),'fit budget')
        need(0<fit['captured']<=1 and min(fit[k] for k in ('pred_trace','noise_trace','norm','mse','corrected_mse'))>0,'covariance')
        perms.add(fit['permutation'])
        old=read(A6/'receipts'/(name+'_cold.json'))['result']['arms']
        pins={'Raw':'raw_lut4','Teacher':'oracle_frame','M2':'m2_cov'}
        arms=src['arms']
        need(set(arms)==set(pins)|{'SpecDeconv','Permuted'},'observer arms')
        for arm,a in arms.items():
            counts[name+'/'+arm]=512
            need(len(a['windows'])==8 and re.fullmatch('[a-f0-9]{64}',a['logits_sha256']),'window count')
            if arm in pins:
                anchor=old[pins[arm]]
                need(a['logits_sha256']==anchor['logits']['sha256'],'cold logits')
                for f in ('kl','nll'):
                    need([q[f] for q in a['windows']]==anchor['test']['window_'+f],'pinned score')
            for f in ('kl','nll'):
                need(close(a[f],sum(q[f] for q in a['windows'])/8) and all(q[f]>=0 for q in a['windows']),'window mean')
            if arm in ('SpecDeconv','Permuted'):
                for v,b in zip(a['windows'],arms['M2']['windows']):
                    need(abs(v['kl']-b['kl']-v['log_partition']+v['teacher_shift'])<2e-6,'KL identity')
                    need(abs(v['nll']-b['nll']-v['log_partition']+v['label_shift'])<2e-6,'NLL identity')
                    need(v['fisher_half']>=0,'Fisher')
        need(len(set(a['logits_sha256'] for a in arms.values()))==5,'identical observer')
    need(len(perms)==3,'channel permutations')
    return counts

def check_gates(stage,data,pre,nvml):
    actual=law4.decisions(data,nvml,pre)
    need(actual==stage['decisions'],'gate replay')
    # Re-evaluate thresholds from the sufficient statistics with no rounding.
    a,b,c=[actual[k] for k in RUNS]
    other=all(x['nll_delta']<=.01 and all(x['sign']) for x in a['rows'])
    wins=sum(max(x['ratios'][i] for x in a['rows'])<=.85 for i in (0,2))
    wins+=sum(min(x['ratios'][i] for x in a['rows'])>=1.15 for i in (1,3))
    expected='FALSIFIED' if not other or wins==0 else 'PASS' if wins==4 else 'PARTIAL'
    need(a['verdict']==expected,'signed verdict')
    core=min(min(x['invariant_min'],x['contrast_min']) for x in b['rows'])>=.98
    ctrl=all(x['bag_max']<=.55 and x['surface_drop']>=.30 and x['text_overhead']<.15 for x in b['rows'])
    need(b['verdict']==('FALSIFIED' if not core else 'PASS' if ctrl else 'PARTIAL'),'graph verdict')
    r=c['vs_m2']
    ok=c['null_erased'] and min(r['wins'],c['vs_permuted']['wins'])>=2 and min(r['windows'],c['vs_permuted']['windows'])>=18
    need(c['verdict']==('PASS' if ok else 'PARTIAL' if r['pooled_win'] or r['wins']>=2 else 'FALSIFIED'),'observer verdict')
    need(stage['promotion']==(stage['all_attempts_cleanup_pass'] and all(x['verdict']=='PASS' for x in actual.values())),'promotion')

def check_excluded(stage):
    attempts=law4.excluded()
    need(stage['excluded_attempts']==attempts and len(attempts)==2,'excluded attempts')
    need(not stage['all_attempts_cleanup_pass'],'host failure disclosure')
    for i,rec in enumerate(attempts):
        h=rec['metadata']
        directory=Path(rec['folder'])
        need(h['state']=='ERROR' and h['error']=='sampling '+('14057' if i==0 else '14011')+'/BagPool/graph','retry reason')
        need(rec['rc']!=0 and h['cleanup_bytes']==47755264 and rec['post_exit_mib']<50,'retry cleanup')
        need(h['prereg']==SEAL and h['script']==stage['runs']['E2']['script'] and
             h['teardown_ns']<stage['runs']['E2']['started_ns'],'identical retry')
        need(filehash(directory/'E2.power.json')==h['trace'] and h['error'] in (directory/'E2.log').read_text(),'retry evidence')

def mutations(data,powers,stage,pre,nvml,refs):
    """Call the same semantic checks before digest checks, without modifying disk."""
    killed={}
    def reject(name,fn,why):
        try:
            fn()
        except ValueError as exc:
            need(str(exc)==why,name+' unexpected rejection '+str(exc))
            killed[name]=why
            return
        raise SystemExit('survived '+name)
    def change(name,obj,k,v,fn,why):
        old=obj[k]
        need(v!=old,'inert mutation '+name)
        obj[k]=v
        try:
            reject(name,fn,why)
        finally:
            obj[k]=old
    def host():
        check_host(stage,pre)
    for k,v,why in [('peak_nvml',7*2**30,'VRAM ceiling'),('post_exit_mib',50,'post exit'),
                   ('cleanup_bytes',1,'live tensors'),('started_ns',pre['sealed_ns']-1,'chronology'),
                   ('cuda','12','stack'),('state','ERROR','incomplete run'),('script','0'*64,'receipt source')]:
        change('host.'+k,stage['runs']['E1'],k,v,host,why)
    def signed():
        check_e1(data['E1'],powers['E1']['meters'])
    r=data['E1'][1]
    v=r['train']['adjoint']
    ev=r['evaluation']['metrics']
    for name,obj,k,x,why in [
        ('gamma',r,'gamma',2,'gamma'),('seed',r,'seed',14012,'E1 coverage'),('size',r,'parameters',1,'parameter match'),
        ('gradient',r['vjp'],1,.001,'VJP'),('training',r,'losses',r['losses'][:-1],'training'),
        ('adjoint',v,'solves',511,'solve budget'),('ticks',v,'ticks',1,'tick accounting'),
        ('truncated',v,'max_ratio',v['max_ratio'][:-1],'tick coverage'),('transient',v['max_ratio'],2,4.,'iterate norm'),
        ('tolerance',v,'worst_exit',.0001,'residual'),('setup',r,'train_ms_step',.1,'wall time'),
        ('test',ev['wiki_test'],'nll',1,'NLL aggregation'),('long',ev['256'],'total',511,'phase'),
        ('spectral',r['evaluation']['learned'][0],'rho_max',1.,'Cayley')]:
        change('E1.'+name,obj,k,x,signed,why)
    def graph():
        check_e2(data['E2'],powers['E2']['meters'],refs)
    arms=data['E2'][0]['arms']
    a=arms['InvariantGraphLayer']
    q=a['graph'][1]
    bag=arms['BagPool']['graph'][0]['pred']
    for name,obj,k,x,why in [
        ('query',q['gold'],0,500,'graph reference'),('degrees',q,'fixture','0'*64,'graph reference'),
        ('order',q,'serialization','canonical','graph coverage'),('certificate',q['verified'],0,False,'witness'),
        ('answer',q['pred'],0,1-q['pred'][0],'certified answer'),('accuracy',q,'accuracy',0,'graph accuracy'),
        ('contrast',q,'contrast',.5,'contrast'),('bag',bag,0,(bag[0]+1)%256,'bag invariance'),
        ('passthrough',a,'text_sha256','0'*64,'pass through'),('latency',a['text_wall_s'],0,.1,'text timing')]:
        change('E2.'+name,obj,k,x,graph,why)
    def observer():
        check_e3(data['E3'])
    src=data['E3']['sources']['wiki']
    w=src['arms']['SpecDeconv']['windows'][0]
    for name,obj,k,x,why in [
        ('slots',data['E3'],'slots',152,'scale layout'),('split',src,'train',src['test'],'lineage'),
        ('test',src,'test','0'*64,'lineage'),('rank',src['fit'],'rank',32,'fit budget'),
        ('fit',src['fit'],'n',3584,'fit budget'),('noise',src['fit'],'noise_trace',0,'covariance'),
        ('anchor',src['arms']['M2'],'logits_sha256','0'*64,'cold logits'),
        ('teacher',src['arms']['Teacher']['windows'][0],'nll',0,'pinned score'),
        ('KL',w,'teacher_shift',10,'KL identity'),('NLL',w,'label_shift',10,'NLL identity'),
        ('curvature',w,'fisher_half',-1,'Fisher'),('null',src['arms']['Permuted'],'kl',0,'window mean')]:
        change('E3.'+name,obj,k,x,observer,why)
    meter=powers['E1']['meters']['14011/Base/train']
    tr=meter['trace_ns_mW_bytes']
    def power():
        check_meter(meter,262144)
    for name,obj,k,x,why in [
        ('unit',meter,'tokens',64,'power tokens'),('integration',meter,'energy_wh_run',1,'integral'),
        ('inverse',meter,'energy_tok_per_j',1,'efficiency'),('mW',tr[2],1,0,'sensor range'),
        ('timestamp',tr[1],0,tr[0][0],'trace order'),('Hz',meter,'sample_hz',1,'integral')]:
        change('NVML.'+name,obj,k,x,power,why)
    for k in RUNS:
        change('verdict.'+k,stage['decisions'][k],'verdict','PASS',lambda:check_gates(stage,data,pre,nvml),'gate replay')
    change('promotion',stage,'promotion',True,lambda:check_gates(stage,data,pre,nvml),'promotion')
    for name,old,new in [
        ('exp1_signed_eq.py',"'Signed':-2","'Signed':2"),
        ('exp1_signed_eq.py','-gamma if adjoint','gamma if adjoint'),
        ('exp2_invariant_graph.py','range(144)','range(1)'),
        ('exp2_invariant_graph.py','residual=logits.tanh()','residual=logits'),
        ('exp3_lfm3_deconv.py','y[:48]','y[:56]'),
        ('exp3_lfm3_deconv.py','-16:','-32:'),
        ('graph_fixture.py','b[h+i]=(x,v,z)','b[h+i]=(x,y,z)'),
        ('nvml_meter.py','self.stop.wait(.01)','self.stop.wait(.5)'),
        ('guard.sh','--require-gpu-idle',''),
        ('guard.sh','--min-mem-gib 10','--min-mem-gib 1'),
        ('guard.sh','--timeout-seconds 900','--timeout-seconds 1800'),
        ('guard.sh','HF_HUB_OFFLINE=1','HF_HUB_OFFLINE=0'),
        ('guard.sh','used<50','used<500'),
        ('nvml_meter.py','LIMIT=6.8','LIMIT=7.9'),
        ('nvml_meter.py','b[1]+a[1]','b[1]+b[1]'),
        ('nvml_meter.py','torch.cuda.empty_cache()','pass'),
        ('exp1_signed_eq.py','EPS=1.e-4','EPS=1.e-2'),
        ('exp1_signed_eq.py','range(1,65)','range(1,80)'),
        ('exp1_signed_eq.py','xnorm<4','xnorm<40'),
        ('exp1_signed_eq.py','is_causal=True','is_causal=False'),
        ('exp1_signed_eq.py','r,a,b,gamma,2,Monitor()','r,a,b,0,2,Monitor()'),
        ('exp1_signed_eq.py','2*DT*a.sqrt()','DT*a.sqrt()'),
        ('exp1_signed_eq.py','lr=.002','lr=.003'),
        ('exp2_invariant_graph.py','bool(verified.all())','True'),
        ('exp2_invariant_graph.py','dist[row,s]=0','dist[row,s]=1'),
        ('exp2_invariant_graph.py','group[0][p,k]','group[0][k,p]'),
        ('exp2_invariant_graph.py','range(160)','range(16)'),
        ('exp3_lfm3_deconv.py','x[:,0]=124894','x[:,0]=0'),
        ('exp3_lfm3_deconv.py','y[56:]','y[48:56]'),
        ('exp3_lfm3_deconv.py','t[2]=13','t[2]=12'),
        ('exp3_lfm3_deconv.py','perm.argsort()','perm'),
        ('graph_fixture.py','r.randrange(1,h)','r.randrange(h)'),
        ('inputs.py','digest(sl)==','digest(w)==')]:
        blob=Path(name).read_bytes()
        need(old.encode() in blob,'missing target')
        mutated=blob.replace(old.encode(),new.encode(),1)
        reject('source.'+name+'.'+old,lambda:pin_file(name,mutated,pre),'source '+name)
    need(len(killed)>=30,'mutation count')
    return killed

def verify():
    os.chdir(ROOT)
    data,powers,pre,stage=law4.load()
    windows=check_seal(pre)
    check_host(stage,pre)
    check_excluded(stage)
    refs=replay_graphs(windows,pre)
    counts=dict(E1=check_e1(data['E1'],powers['E1']['meters']),E2=check_e2(data['E2'],powers['E2']['meters'],refs),
                E3=check_e3(data['E3']))
    check_power(powers,stage,counts)
    nvml=law4.telemetry(powers)
    need(nvml==read('NVML_TELEMETRY.json'),'telemetry report')
    check_gates(stage,data,pre,nvml)
    for k,v in law4.tables(data,nvml).items():
        need(Path(k+'.csv').read_text()==v,'table '+k)
    killed=mutations(data,powers,stage,pre,nvml,refs)
    for k,r in stage['runs'].items():
        need(filehash(k+'.json')==r['result'] and filehash(k+'.power.json')==r['trace'] and
             digest(powers[k]['meters'])==r['power'],'receipt hash')
    summary=dict(prereg=SEAL,stage=filehash('STAGE1_VERDICT.json'),killed=killed,kill_count=len(killed),
             meters=sum(map(len,counts.values())),excluded=len(stage['excluded_attempts']),
             graph_batches=len(refs),spans=2768,retokenized=192,verdicts={k:v['verdict'] for k,v in stage['decisions'].items()})
    return encode(summary)+b'\n'

if __name__=='__main__':
    try:
        sys.stdout.buffer.write(verify())
    except (ArithmeticError,ValueError,OSError,KeyError,TypeError,IndexError) as exc:
        raise SystemExit('REJECT '+str(exc)) from None

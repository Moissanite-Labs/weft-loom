"""ASTRA-9 CPU-only evidence replay. Standard library only, including under -I -O."""
from pathlib import Path
from fractions import Fraction as Q
from functools import lru_cache
from itertools import product, combinations_with_replacement
from collections import Counter
from statistics import median
import base64, hashlib, json, math, struct, zlib

ROOT = Path(__file__).resolve().parent
PRE = 'f99d280829ac5254096d92aefbff07c7ed5d0cbb8a40d5c40a7f9de39a968e10'
def check(ok, message):
    if not ok:
        raise ValueError(message)

def sha(path):
    return hashlib.sha256((ROOT/path).read_bytes()).hexdigest()

def strict(pairs):
    data = dict(pairs)
    check(len(data)==len(pairs),'duplicate JSON keys')
    return data

def read(name):
    def finite(x):
        a = float(x)
        check(math.isfinite(a),'nonfinite JSON')
        return a
    return json.loads((ROOT/name).read_text(),parse_constant=finite,parse_float=finite,object_pairs_hook=strict)

@lru_cache(maxsize=1)
def weights():
    # Factor each sorted bootstrap tuple into two four-index partial sums.
    halves = list(combinations_with_replacement(range(8),4))
    idx = {h:i for i,h in enumerate(halves)}
    w = []
    for draw in combinations_with_replacement(range(8),8):
        count = 40320//math.prod(math.factorial(k) for k in Counter(draw).values())
        w.append((idx[draw[:4]],idx[draw[4:]],count))
    check(len(w)==6435 and sum(v for _,_,v in w)==8**8,'multinomial mass')
    return halves,w

@lru_cache(maxsize=4096)
def interval(values,other=(0,)*8):
    # Subtractions, ranks and ties exact for the binary64 measurements.
    check(len(values)==len(other)==8,'batch count')
    diffs = [Q(x)-Q(y) for x,y in zip(values,other)]
    den = max(q.denominator for q in diffs)
    m = [int(q*den) for q in diffs]
    mean = sum(m)/(8*den)
    if min(m)==max(m):
        return [mean,mean,mean]
    halves,w = weights()
    p = [m[i]+m[j]+m[k]+m[l] for i,j,k,l in halves]
    ordered = sorted((p[i]+p[j],count) for i,j,count in w)
    mass = 0
    lo = None
    for value,count in ordered:
        mass += count
        if lo is None and mass*40 >= 8**8:
            lo = value/(8*den)
        if mass*40 >= 39*8**8:
            return [mean,lo,value/(8*den)]
    raise ValueError('quantile not reached')

BASE = 'R0-cayley'
ALIGN = 'align-cayley'
METRICS = ['wrong','near5','near2','ordinary','stop','nll','drift']
def summarize(obj):
    raw = {}
    for r in obj['eval']:
        for a in r['metrics']:
            key = r['D'],r['dtype'],r['arm'],a['K']
            batch = raw.setdefault(key,{})
            check(r['batch'] not in batch,'duplicate batch')
            batch[r['batch']] = a
    stats = []
    for (d,dtype,arm,k),data in sorted(raw.items()):
        check(sorted(data)==list(range(8)),'disjoint batches')
        finite = all(v['finite'] for v in data.values())
        rec = dict(D=d,dtype=dtype,arm=arm,K=k,finite=finite)
        stats.append(rec)
        if not finite:
            continue
        rec.update({name:max(v[name] for v in data.values()) for name in ['defect','peak_defect']})
        def vec(label,metric):
            return tuple(raw[d,dtype,label,k][i][metric] for i in range(8))
        rec['abs'] = {m:interval(vec(arm,m)) for m in METRICS}
        controls = {BASE,ALIGN}
        op = arm.split('-')[1]
        if arm.startswith('align-') and op!='safe40':
            controls.update(['R0-'+op,'Rplus-'+op])
        rec['vs'] = {c:{m:interval(vec(arm,m),vec(c,m)) for m in METRICS}
                     for c in sorted(controls) if all(x['finite'] for x in raw[d,dtype,c,k].values())}
    return stats

def spin_gates(stats):
    verdicts = []
    for r in stats:
        if r['K']!=128:
            continue
        arm = r['arm']
        flags = []
        cure = None
        if not r['finite']:
            flags.append('nonfinite')
        else:
            if r['peak_defect']>=1.e-5:
                flags.append('norm')
            if r['abs']['drift'][0]>.05:
                flags.append('absolute drift')
            for control in [BASE,ALIGN]:
                if control==arm or (control==ALIGN and not arm.startswith('align-')):
                    continue
                if control not in r['vs']:
                    flags.append('unavailable '+control)
                    continue
                diff = r['vs'][control]
                if diff['nll'][0]>0:
                    flags.append('NLL vs '+control)
                if diff['drift'][2]>=0:
                    flags.append('drift vs '+control)
            op = arm.split('-')[1]
            if arm.startswith('align-') and op!='safe40':
                cure = all(c in r['vs'] and r['vs'][c]['wrong'][2]<0 for c in ['R0-'+op,'Rplus-'+op])
        verdicts.append(dict(D=r['D'],dtype=r['dtype'],arm=arm,failed=flags,plateau=cure))
    return verdicts

# Exact rational operator tests. Matrix helpers intentionally independent of torch.
def dot(a,b):
    return sum(x*y for x,y in zip(a,b,strict=True))

def ax(a,b,c=1):
    return [x+c*y for x,y in zip(a,b,strict=True)]

def mul(c,a):
    return [c*x for x in a]

def tr(a):
    return list(map(list,zip(*a,strict=True)))

def mm(a,b):
    return [[dot(row,col) for col in tr(b)] for row in a]

def eye(n):
    return [[Q(i==j) for j in range(n)] for i in range(n)]

def add(a,b,c=1):
    return [ax(x,y,c) for x,y in zip(a,b,strict=True)]

def inv(a):
    n = len(a)
    rows = [x+y for x,y in zip(a,eye(n))]
    for i in range(n):
        k = next(k for k in range(i,n) if rows[k][i])
        rows[i],rows[k] = rows[k],rows[i]
        rows[i] = mul(Q(1)/rows[i][i],rows[i])
        for j in range(n):
            if i!=j:
                rows[j] = ax(rows[j],rows[i],-rows[j][i])
    return [r[n:] for r in rows]

def response(k,b,n):
    # Truncated midpoint response matrix to a constant source.
    a = mm(b,k)
    I = eye(len(a))
    left = inv(add(I,a,Q(1,16)))
    m = mm(left,add(I,a,Q(-1,16)))
    f = [mul(Q(1,8),r) for r in mm(left,b)]
    x = [[Q(0)]*len(a) for _ in a]
    for _ in range(n):
        x = add(mm(m,x),f)
    return x

def algebra():
    k = [[Q(str(v)) for v in row] for row in read('PREREGISTRATION.json')['linear']['K']]
    check(mm(tr(k),k)!=mm(k,tr(k)),'non-normal')
    J = [[0,-1,0,0],[1,0,0,0],[0,0,0,-1],[0,0,1,0]]
    for g in [Q(-13,4),-2,0,2,Q(13,4)]:
        b = add(eye(4),J,g)
        check(tr(b)==add(eye(4),J,-g),'skew transpose')
        check(tr(mm(b,k))==mm(tr(k),tr(b)),'generator order')
        for n in [1,2,5]:
            f = tr(response(k,b,n))
            check(f==response(tr(k),tr(b),n),'truncated transpose')
            check((f==response(tr(k),b,n))==(g==0),'written integral witness')
        for w in (b,tr(b)):
            check(mm(w,inv(mm(tr(k),w)))==inv(tr(k)),'limiting inverse')
    # Exact signed wall and explicit counterexample, irrespective of inverse existence.
    l = [[Q(1),Q(-1)],[Q(1),Q(1)]]
    check(mm(tr(l),tr(l))==[[0,2],[-2,0]] and mm(tr(l),l)==[[2,0],[0,2]],'center vs decay')
    # Contract the complete VJP with an arbitrary dense perturbation.
    r,g = [[Q(i)] for i in [2,3,-1,1]],[[Q(i)] for i in [-1,1,2,3]]
    dk = [[Q((i+1)**2-j,7) for j in range(4)] for i in range(4)]
    x,y = mm(inv(k),r),mm(inv(tr(k)),g)
    dx = mm(inv(k),add(g,mm(dk,x),-1))
    check(mm(tr(g),dx)[0][0]==mm(tr(y),g)[0][0]-
          sum(dot(a,b) for a,b in zip(mm(y,tr(x)),dk)),'full implicit VJP')
    # Polynomial identity in r=|s|^2, t=s.u, q=|u|^2 of separate degree <=2.
    for r,t,q in product(map(Q,range(3)),repeat=3):
        nn = (1-q)**2*r+4*(1-q)*(1+t)*t+4*(1+t)**2*q
        check(nn-(1+2*t+q)**2==(1-q)**2*(r-1),'off-sphere identity')
    for d in (3,4,7):
        e = eye(d)[-1]
        for j in (-1,0,1):
            s = [Q(4,5) if j else Q(1)]+[Q(0)]*(d-2)+[Q(3*j,5)]
            t = dot(s,e)
            h = ax(e,s,-t)
            check(dot(h,s)==0 and dot(h,h)==1-t*t,'projection')
            for field in (e, [Q(i+1,5) for i in range(d)]):
                area = sum((s[a]*field[b]-s[b]*field[a])**2 for a in range(d) for b in range(a))
                z = dot(s,field)
                check(area==dot(s,s)*dot(field,field)-z*z,'Gram')
                check(area+min(z,0)**2==dot(field,field)-max(z,0)**2,'Rplus')
            grad = ax(mul(2,s),e,-2*max(t,0))
            tangent = ax(grad,s,-dot(s,grad))
            check(tangent==mul(-2*max(t,0),h),'Rplus tangent')
            if t<0:
                # Smooth coefficient squared is rational and positive even with epsilon.
                check(dot(tangent,tangent)==0 and dot(h,h)/(1+Q(1,10**12))>0,'plateau and tilt')
            for u in (mul(Q(1,5),e),mul(Q(2,5),e),mul(Q(-3,10),eye(d)[0]),mul(0,e)):
                q,z = dot(u,u),dot(s,u)
                den = 1+2*z+q
                check(Q(9,25)<=den<=Q(49,25),'cap interval')
                nxt = mul(1/den,ax(mul(1-q,s),u,2*(1+z)))
                check(dot(nxt,nxt)==1,'boost')
                v = mul(2/(1+z),ax(u,s,-z))
                a = dot(v,v)/4
                check(nxt==mul(1/(1+a),ax(mul(1-a,s),v)),'tangent continuation')
                off = mul(Q(17,16),s)
                ss,ot = dot(off,off),dot(off,u)
                v = mul(2/(1+ot),ax(mul(ss,u),off,-ot))
                a = dot(v,v)/(4*ss)
                moved = ax(off,ax(v,off,-2*a),1/(1+a))
                check(dot(moved,moved)==ss,'radius preservation')
        for pole in (e,mul(-1,e)):
            check(ax(e,pole,-dot(e,pole))==mul(0,e),'exact pole')
    # Check the explicit control by independent stereographic lift and pushforward.
    for x,y,c,d in [(Q(1,4),Q(2,5),Q(1,3),Q(-1,9)),(Q(-1),Q(2),Q(3,8),Q(1,7))]:
        p = 1+x*x+y*y
        s = [2*x/p,2*y/p,2/p-1]
        v = ax([2*c/p,2*d/p,0],[x,y,1],-4*(x*c+y*d)/(p*p))
        a = dot(v,v)/4
        r = mul(1/(1+a),ax(mul(1-a,s),v))
        re,im = 1-(x*c+y*d)/p,(y*c-x*d)/p
        check(mul(1/(1+r[2]),r[:2])==ax([x,y],[c*re+d*im,d*re-c*im],1/(re**2+im**2)),'chart')

def telemetry(e,depth=None):
    tr = e['trace']
    check(len(tr)>=2 and all(y[0]>x[0] for x,y in zip(tr,tr[1:])),'NVML timestamps')
    check(all(0<p<1000000 and 0<mem<7.2*2**30 for t,p,mem in tr),'NVML range')
    dt = (tr[-1][0]-tr[0][0])*1.e-9
    j = sum((b[0]-a[0])*(a[1]+b[1]) for a,b in zip(tr,tr[1:]))/2.e12
    reps = e['passes']
    check(type(reps) is int and reps>0 and dt>=.5 and 0<e['peak_mib']<=e['board_mib']+2048,'metering span')
    expected = dict(joules=j,seconds=dt,nvml_avg_power_w=j/dt,energy_wh_run=j/3600,
                    board_mib=max(p[2] for p in tr)/2**20)
    units = reps*4096
    if depth is None:
        check(reps>=9 and len(e['wall_ms'])==9 and min(e['wall_ms'])>0,'wall samples')
        expected.update(energy_j_per_solve=j/units,energy_solves_per_j=units/j,solves_s=units/dt,
                        median_wall_ms=median(e['wall_ms']))
    else:
        expected.update(energy_j_per_tok=j/units,energy_tok_per_j=units/j,tok_s=units/dt,
                        energy_j_per_step=j/(reps*depth))
    check(all(e[k]==value for k,value in expected.items()),'energy recomputation')

def linear_row(r,selected):
    dtype = r['dtype']
    tol = {'float64':1.e-9,'float32':1.e-5}[dtype]
    check(r['tol']==tol,'stopping tolerance')
    paths = struct.unpack('<8192H',zlib.decompress(base64.b64decode(r['stops_u16_zlib'],validate=True)))
    check(1<=min(paths)<=max(paths)<=385,'stops range')
    check((r['forward'],r['adjoint'],r['worst'])==(max(paths[:4096]),max(paths[4096:]),max(paths)),'path ticks')
    check(r['censored']==paths.count(385) and r['censored_systems']==sum(max(x,y)==385 for x,y in
          zip(paths[:4096],paths[4096:])),'censor counts')
    check((r['final_rel']>tol)==(385 in paths) and (r['timed_rel']>tol)==(385 in paths),'error vs stop')
    check(len(r['cuda_ms'])==9 and min(r['cuda_ms'])>0 and median(r['cuda_ms'])==r['median_cuda_ms'],'events')
    check(r['bptt_n']==(64 if r['kind']=='chart' else 4096),'VJP coverage')
    keys = ['vs_direct','vs_fd','vs_bptt','bptt_direct','fd_direct']
    check(min(r[k] for k in keys+['scaled_residual','amplification','timed_rel','final_rel'])>=0,'negative error')
    if r['kind']=='true' and r['gamma'] in (0,selected):
        check(not r['censored'] and r['scaled_residual']<tol,'root or residual')
        if dtype=='float64':
            check(max(r[k] for k in keys)<1.e-6,'FP64 full VJP')
    telemetry(r['energy'])

def linear_check(cal,test):
    check(cal['end_ns']<test['start_ns'] and test['calibration_sha256']==sha('receipts/calibration.json'),'cal lock')
    check(cal['prereg']==test['prereg']==PRE,'linear design')
    arms = [('true',g) for g in (0,-2,2,-3.25,3.25)]+[('printed',g) for g in (-2,2,-3.25,3.25)]+[('chart',0)]
    def key(r):
        return r['seed'],r['dtype'],(r['kind'],r['gamma'])
    for obj,seeds in [(cal,[17,18]),(test,[19,20,21])]:
        expect = set(product(seeds,['float64','float32'],arms))
        check(len(obj['rows'])==len(expect) and set(map(key,obj['rows']))==expect,'arm coverage')
    def score(g):
        rr = [r for r in cal['rows'] if r['kind']=='true' and r['gamma']==g]
        return sum(r['censored'] for r in rr),max(r['worst'] for r in rr),sum(r['worst'] for r in rr),abs(g),g
    chosen = min([-2,2,-3.25,3.25],key=score)
    check(chosen==cal['selected']==test['selected'],'calibration replay')
    table = {key(r):r for r in cal['rows']+test['rows']}
    for row in table.values():
        linear_row(row,chosen)
        if row['kind']=='printed':
            k = (row['seed'],row['dtype'],('true',row['gamma']))
            check(row['matched_tick']==min(384,table[k]['worst']),'matched comparison')
    screen,full,lag = 0,0,0
    for seed,dtype in product([19,20,21],['float64','float32']):
        a,b = (table[seed,dtype,('true',g)] for g in [0,chosen])
        p = table[seed,dtype,('printed',chosen)]
        screen += 5*b['worst']<=4*a['worst'] and b['median_cuda_ms']<a['median_cuda_ms']
        full += b['energy']['median_wall_ms']<=.8*a['energy']['median_wall_ms']
        lag += p['matched_grad']>p['true_matched_grad']
    check((screen,full,lag)==(6,6,6),'held-out decisions')
    print(f'Linear gamma={chosen} | screen {screen}/6 | setup gain >=20% {full}/6 | matched lag {lag}/6')

def micro_check(m):
    check(0<=m['max_abs']<1.e-12 and 0<=m['poles_zero']<1.e-12,'one step/poles')
    check(0<=m['jvp']<1.e-7,'spin/field JVP')

def spin_row(r):
    check([m['K'] for m in r['metrics']]==[16,32,128],'depths')
    prev = 0
    for m in r['metrics']:
        check(m['finite'] is True and all(math.isfinite(m[k]) and m[k]>=0 for k in METRICS),'spin finite')
        check(max(m[k] for k in METRICS[:5])<=1,'fractions')
        check(abs(m['wrong']-(m['near5']+m['near2']+14*m['ordinary'])/16)<1.e-15,'strata')
        check(m['wrong']+m['stop']<=1,'no wrong stops')
        check(0<=m['defect']<=m['peak_defect'] and m['peak_defect']>=prev,'defects')
        check(m['K']!=16 or m['drift']==0,'anchor')
        prev = m['peak_defect']

def spin_check(s,analysis):
    dims,prec = [3,4],['float64','float32']
    labels = [a+'-'+b for a,b in product(['R0','Rplus','align'],['cayley','baoab','mob20','mob40'])]+['align-safe40']
    check(s['prereg']==PRE,'spin design')
    check(len(s['micro'])==6 and {(r['D'],r['cap'],r['safe']) for r in s['micro']}==
          {(d,c,safe) for d in dims for c,safe in [(.2,False),(.4,False),(.4,True)]},'micro coverage')
    for r in s['micro']:
        micro_check(r)
    inputs = {(x['D'],x['batch']):x['sha'] for x in s['inputs']}
    check(len(inputs)==len(s['inputs'])==16 and all(inputs[3,b][0]==inputs[4,b][0] for b in range(8)),'paired tokens')
    check(len({x[0] for x in inputs.values()})==8 and all(len({x[i] for x in inputs.values()})==16 for i in [1,2,3]),'distinct fixtures')
    for section,field,values in [('eval','batch',range(8)),('bench','K',[16,32,128])]:
        expected = set(product(dims,prec,labels,values))
        actual = {(r['D'],r['dtype'],r['arm'],r[field]) for r in s[section]}
        check(len(s[section])==len(expected) and actual==expected,'spin coverage')
    for r in s['bench']:
        telemetry(r['energy'],r['K'])
    for r in s['eval']:
        spin_row(r)
    stats = summarize(s)
    check(stats==analysis['stats'],'paired CI replay')
    verdicts = spin_gates(stats)
    check(verdicts==analysis['gates'],'norm, loss and drift gates')
    check(sum(r['plateau'] is True for r in verdicts)==16,'paired hemisphere')
    check(all(r['failed'] for r in verdicts if r['arm'].startswith('align-')),'alignment promotion')
    check(all('norm' in r['failed'] for r in verdicts if r['dtype']=='float32' and
              r['arm'].startswith('align-mob')),'transient failure retained')
    print('Spin 416 paired evaluations | 6435 count vectors, 16777216 draws | 16/16 plateau contrasts | no alignment promotion')

def host_check(info,ext):
    check('RTX 3080' in info['device'] and info['pool']=='heavy' and info['tf32'] is False,'device/guard')
    check(info['allocator']=='expandable_segments:True' and info['prereg']==PRE,'allocator or prereg')
    check(0<info['peak_sampled_bytes']<7.2*2**30 and info['live']==info['reserved']==0,'allocator teardown')
    check(ext['rc']==0 and ext['compute_apps']==[] and 0<=ext['post_mib']<50,'board teardown')

def mutations(test,spin,host,ext):
    # Semantic mutation tests bypass the file hashes intentionally.
    labels = set()
    def reject(label,check_fn,*args):
        try:
            check_fn(*args)
        except ValueError:
            check(label not in labels,'duplicate mutation')
            labels.add(label)
        else:
            raise ValueError('survived: '+label)
    r = next(a for a in test['rows'] if a['kind']=='true' and a['gamma']==-2 and a['dtype']=='float64')
    for key,value in [('tol',1.e-5),('censored',1),('censored_systems',1),('forward',0),('adjoint',0),
                      ('worst',385),('bptt_n',64),('vs_direct',1.e-6),('vs_bptt',1.e-6),('vs_fd',1.e-6),
                      ('scaled_residual',1.e-9),('timed_rel',.1),('final_rel',.1),('cuda_ms',[1.]*8),('median_cuda_ms',0)]:
        reject(key,linear_row,{**r,key:value},-2)
    e = r['energy']
    for k in ('nvml_avg_power_w','energy_j_per_solve','energy_solves_per_j','energy_wh_run','joules','seconds','median_wall_ms'):
        reject(k,telemetry,{**e,k:e[k]*1.1})
    reject('unordered NVML',telemetry,{**e,'trace':e['trace'][::-1]})
    b = spin['bench'][0]
    for k in ('energy_j_per_tok','energy_tok_per_j','energy_j_per_step'):
        reject(k,telemetry,{**b['energy'],k:0},b['K'])
    for k,v in [('max_abs',1.e-12),('jvp',1.e-7),('poles_zero',.1)]:
        reject(k,micro_check,{**spin['micro'][0],k:v})
    s = spin['eval'][0]
    for key,value in [('finite',False),('drift',1),('nll',-1),('wrong',2),('peak_defect',-1),('K',64)]:
        reject(key,spin_row,{**s,'metrics':[{**s['metrics'][0],key:value}]+s['metrics'][1:]})
    for k,v in [('live',1),('tf32',True),('allocator','default'),('prereg','0'*64)]:
        reject(k,host_check,{**host,k:v},ext)
    reject('50 MiB',host_check,host,{**ext,'post_mib':50})
    reject('compute client',host_check,host,{**ext,'compute_apps':[1]})
    # Attacks on the decision itself using a passing control as a witness.
    witness = next(t for t in read('receipts/analysis.json')['stats'] if
                   t['arm']=='Rplus-cayley' and t['K']==128 and t['dtype']=='float32')
    def accepted(row):
        check(not spin_gates([row])[0]['failed'],'gate')
    accepted(witness)
    reject('norm equality',accepted,{**witness,'peak_defect':1.e-5})
    for m,val in [('drift',[0.,-.001,0.]),('nll',[.01,0.,.02])]:
        reject('paired '+m,accepted,{**witness,'vs':{BASE:{**witness['vs'][BASE],m:val}}})
    check(len(labels)>=15,'mutation count')
    print('Rejected',len(labels),'distinct semantic mutations')

RECEIPT_SHA = '9de84aa71687c5a1b0542c2d91a88f9133af1aa3c9b950958710e531a91f6f42'
def manifest(path,expected):
    check(sha(path)==expected,'digest '+path)
    for line in (ROOT/path).read_text().splitlines():
        digest,name = line.split('  ')
        check(sha(name)==digest,'hash '+name)

def main():
    manifest('receipts/SHA256',RECEIPT_SHA)
    check(sha('PREREGISTRATION.json')==PRE,'preregistration digest')
    check(read('PREREGISTRATION.json')['inputs_sha256']==sha('INPUT_SHA256SUMS'),'inputs')
    cal,test,spin,stats = [read('receipts/'+s+'.json') for s in ['calibration','test','spin','analysis']]
    check((ROOT/'receipts/calibration.sha256').read_text()==sha('receipts/calibration.json')+'  receipts/calibration.json\n','calibration digest')
    end = 0
    for phase in ['linear','spin']:
        info,ext = [read('receipts/'+phase+'.'+t+'.json') for t in ['host','exit']]
        manifest('receipts/'+phase+'.sources',info['sources'])
        host_check(info,ext)
        check(end<info['start_ns']<info['end_ns'],'exclusive sequence')
        end = info['end_ns']
        for obj in ([cal,test] if phase=='linear' else [spin]):
            check(info['start_ns']<=obj['start_ns']<obj['end_ns']<=end,'child chronology')
    print('Receipt SHA256',RECEIPT_SHA)
    algebra()
    print('Q transpose, VJP, Gram plateau, tilt, stereographic Cayley and boost identities PASS')
    linear_check(cal,test)
    spin_check(spin,stats)
    print('NVML 256 traces replayed | 0 live bytes | both exits below 50 MiB')
    mutations(test,spin,info,ext)
    print('PASS ASTRA-9 receipt verification')

if __name__=='__main__':
    main()

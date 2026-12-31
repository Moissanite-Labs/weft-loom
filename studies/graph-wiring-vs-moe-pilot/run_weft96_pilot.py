"""Sealed, isolated CPU experiment. Python owns fixtures, replay, auditing and scoring."""
import argparse
import ctypes as ct
import hashlib
import itertools
import json
import math
import os
from pathlib import Path
import random
import subprocess
import tempfile
from collections import Counter
from fractions import Fraction as Q
from typing import NamedTuple

os.environ.update(CUDA_VISIBLE_DEVICES='', PYTHONDONTWRITEBYTECODE='1')
ROOT = Path(__file__).resolve().parent
SEAL = '57fe364c72a6ffa45b0623e35603051f59f5c681323281d6e3565388b716b6cd'
ARMS = ('000','001','010','011','100','101','110','111',
        'fixed','retrieval','plan','random','moe','oracle')
BASELINES = ('fixed','retrieval','plan','random','moe')
BUCKETS = ('nearest_answer','provenance','routing','bank_or_readout')
COST = ('rows tokens gate_votes expert_trials histograms spans attention_cells '
        'path_cells distances logits proposals calls products adaptations').split()
I = ct.c_int32


class Invalid(ValueError):
    pass


def guard(condition, reason):
    if not condition:
        raise Invalid(reason)


def dump(obj):
    return json.dumps(obj,sort_keys=True,indent=2,allow_nan=False)+'\n'


def digest(b):
    return hashlib.sha256(b).hexdigest()


def prereg():
    raw = (ROOT/'PREREGISTRATION.json').read_bytes()
    guard(digest(raw)==SEAL and (ROOT/'PREREGISTRATION.sha256').read_text()
          ==SEAL+'  PREREGISTRATION.json\n','seal')
    p=json.loads(raw)
    guard(tuple(p['arms'])==ARMS and p['counts']==dict(train=64,test=64,prefix=16,
          source=48,transfer=16,retention=16) and p['batch_sizes']==[1,7,64], 'design')
    return p


class Row(NamedTuple):
    raw: tuple
    label: tuple
    noise: tuple

    @property
    def k(self):
        return self.raw[0]

    def packet(self,i,pick):
        at=45+6*(2*i+pick)
        return self.raw[at:at+6]


def pad(values,n):
    return tuple(values)+(0,)*(n-len(values))


def trace(raw, picked, program, coeff, base):
    x=raw[2:4]
    log=[]
    for i,route in enumerate(program):
        pos=45+6*(2*i+picked[i])
        packet=raw[pos:pos+6]
        u=x[::-1] if route%2 else x
        v=u[::-1] if route>=2 else packet[4:6]
        x=tuple((coeff[packet[j+2]]*u[j]+v[j])%17 for j in range(2))
        for j in range(2):
            log.extend((u[j],v[j],x[j]))
    y=[]
    for j in range(2):
        other=x[1-j] if base==2 else 0
        y.append((coeff[raw[4]]*x[j]+other)%17)
        log.extend((x[j],other,y[-1]))
    return pad(picked,5)+pad(program,5)+pad(log,36)+tuple(y)


def make_row(rng, base, coeff, cues, idx, ood=False, literals=None):
    path=base==1
    k=4 if path else (4 if ood else 2)+idx%2
    hops=3 if ood and idx%4>=2 else 2
    pairs=[(0,2),(0,3),(1,2),(1,3)] if ood else [(0,1),(2,3)]
    modes=[0]*k
    if not path:
        if ood:
            t=rng.randrange(k-1)
            modes[t:t+2]=[2,2]
        elif rng.randrange(4):
            modes[rng.randrange(k)]=2
        modes=[m+rng.randrange(2) for m in modes]
    # Each proposal starts with a different key. Every layer is a bijection.
    n=2*k
    layers=[rng.sample(range(n),n) for _ in range(hops)]
    if hops==2:
        layers.append(list(range(n)))
    refs=rng.sample(range(n),n)
    live=[0]*n
    packets=[]
    picks=[]
    for i in range(k):
        pick=0 if path else rng.randrange(2)
        picks.append(pick)
        for b in range(2):
            ref=refs[2*i+b]
            root=ref
            for layer in layers:
                root=layer[root]
            live[root]=int(path or b==pick)
            if path:
                packet=(ref,0,0,0,*literals[i])
            else:
                mode=modes[i] if b==pick else (modes[i]+rng.randrange(1,4))%4
                first,second=rng.sample(rng.choice(pairs),2)
                packet=(ref,cues[mode],first,second,rng.randrange(17),rng.randrange(17))
            packets.extend(packet)
    header=(k,hops,0,0,0) if path else (k,hops,rng.randrange(17),rng.randrange(17),rng.randrange(4))
    raw=header+sum((pad(l,10) for l in layers),())+pad(live,10)+pad(packets,60)
    label=trace(raw,picks,modes,coeff,base)
    return Row(raw,label,pad([0 if path else rng.randrange(4) for _ in range(k)],5))


def rekey(row,kind):
    x=list(row.raw)
    for i in range(2*row.k):
        for offset in ((1,) if kind=='cue' else (2,3)):
            x[45+6*i+offset]^=1
    if kind=='operator':
        x[4]^=1
    return row._replace(raw=tuple(x))


def reverse(row):
    x=list(row.raw)
    label=list(row.label)
    for i in range(row.k):
        pos=45+12*i
        x[pos:pos+12]=row.packet(i,1)+row.packet(i,0)
        label[i]^=1
    return row._replace(raw=tuple(x),label=tuple(label))


def generate(seed,base):
    rng=random.Random(100*seed+base)
    train,test,retain=[],[],[]
    if base==1:
        coeff=[1]*4
        cues=list(range(4))
        for i in range(64):
            bag=list(zip(rng.sample(range(17),4),rng.sample(range(17),4)))
            train.append(make_row(rng,base,coeff,cues,i,literals=bag))
            test.append(make_row(rng,base,coeff,cues,i,literals=bag[::-1]))
    else:
        # Preserve the semantic block partition across seeds.
        coeff=sum([rng.sample(pair,2) for pair in rng.sample([(2,3),(4,5)],2)],[])
        cues=rng.sample(range(4),4)
        train=[make_row(rng,base,coeff,cues,i) for i in range(64)]
        test=[make_row(rng,base,coeff,cues,i,True) for i in range(64)]
        retain=[make_row(rng,base,coeff,cues,i) for i in range(16)]
    return train,test,retain,coeff,cues


def inspect(row,base,coeff,cues,ood):
    x,y=row.raw,row.label
    k=row.k
    guard(len(x)==105 and len(y)==48 and 2<=k<=5,'layout')
    n=2*k
    guard(all(sorted(x[p:p+n])==list(range(n)) for p in (5,15,25)) and
          sorted(x[45:45+6*n:6])==list(range(n)), 'foreign keys')
    prog=[]
    for i in range(k):
        alive=[]
        for b in range(2):
            key=row.packet(i,b)[0]
            for j in range(x[1]):
                key=x[5+10*j+key]
            alive.append(x[35+key])
        guard(alive[y[i]]==1 and sum(alive)==(2 if base==1 else 1),'closure')
        p=row.packet(i,y[i])
        a,b=coeff[p[2]],coeff[p[3]]
        r=y[5+i]
        guard(cues[r]==p[1],'cue')
        if base==2:
            guard(2<=a<=5 and 2<=b<=5 and a!=b and
                  ((a-2)//2 != (b-2)//2)==ood,'operator split')
            guard(all(((t[2]//2)!=(t[3]//2))==ood for t in
                      [row.packet(i,0),row.packet(i,1)]),'distractor split')
        prog.append((r,a,b))
    guard(trace(x,y[:k],y[5:5+k],coeff,base)==y,'trace labels')
    if base==2:
        guard((k in (4,5) if ood else k in (2,3)) and
              (any(u[0]>=2 and v[0]>=2 for u,v in zip(prog,prog[1:])) if ood else
               sum(u[0]>=2 for u in prog)<=1),'motif depth')
        # Independent linear propagation of basis directions, including readout.
        u,v=(1,0),(0,1)
        for mode,a,b in prog+[(2,coeff[x[4]],coeff[x[4]])]:
            if mode&1:
                u,v=v,u
            w=int(mode>=2)
            u,v=tuple((a*c+w*d)%17 for c,d in zip(u,v)),tuple((b*d+w*c)%17 for c,d in zip(u,v))
            guard((u[0]*v[1]-u[1]*v[0])%17!=0,'rank')
    return tuple(prog)+((coeff[x[4]],),)


def audit(data):
    categories=['A_raw','A_order','B_raw','B_program','B_depth','B_pairs','B_semantic_pairs']
    sets={key:[set(),set()] for key in categories}
    counts=Counter()
    for (_,base),(train,test,retain,coeff,cues) in data.items():
        def record(row,side,co,cs):
            prog=inspect(row,base,co,cs,side==1)
            if base==1:
                sets['A_raw'][side].add(row.raw)
                sets['A_order'][side].add(tuple(row.packet(i,0)[4:] for i in range(row.k)))
                return
            counts['B_ood' if side else 'B_support']+=1
            sets['B_raw'][side].add(row.raw)
            sets['B_program'][side].add(prog)
            sets['B_depth'][side].add(row.k+1)
            for i,(_,a,b) in enumerate(prog[:-1]):
                sets['B_semantic_pairs'][side].add(tuple(sorted((a,b))))
                sets['B_pairs'][side].add(tuple(sorted(row.packet(i,row.label[i])[2:4])))
        for side,rows in enumerate([train,test]):
            for row in rows:
                record(row,side,coeff,cues)
                if base==2 and (side or row in train[48:]):
                    record(rekey(row,'cue'),side,coeff,[c^1 for c in cues])
                    record(rekey(row,'operator'),side,[coeff[i^1] for i in range(4)],cues)
        for row in retain:
            record(row,0,coeff,cues)
        if base==1:
            guard([hist(r,r.label) for r in train]==[hist(r,r.label) for r in test],
                  'A reuse')
            guard(len({hist(r,r.label) for r in train})==64,'A unique neighbors')
    return disjoint(sets,counts)


def disjoint(sets,counts):
    report={}
    for key,(left,right) in sets.items():
        overlap=len(left & right)
        guard(not overlap and left and right,'overlap '+key)
        entry={'support':len(left),'held_out':len(right),'conflicts':overlap}
        for name,values in [('support',left),('held_out',right)]:
            entry[name+'_sha256']=digest(dump(sorted(values)).encode())
            if len(values)<=8:
                entry[name+'_values']=sorted(values)
        report[key]=entry
    return dict(conflicts=sum(t['conflicts'] for t in report.values()),checks=report,
                counts=dict(counts),intentional_A_bag_reuse=512,seal=SEAL)


def hist(row,picks):
    h=[0]*43
    for i in range(row.k):
        _,cue,a,b,s,t=row.packet(i,picks[i])
        for j in (s,17+t,34+cue,38+a,38+b):
            h[j]+=1
    h[-1]=row.k
    return tuple(h)


def machine(directory):
    lib=Path(directory)/'cpu.so'
    subprocess.run(['cc','-std=c11','-O2','-Wall','-Wextra','-Werror','-fPIC','-shared',
                    str(ROOT/'weft_cpu.c'),'-o',str(lib)],check=True,
                   env={**os.environ,'TMPDIR':str(directory)})
    cpu=ct.CDLL(str(lib))
    for f in ('batch','train','costs','clear_cost'):
        getattr(cpu,f).restype=None
    memory_check(cpu.weights_bytes(),cpu.model_bytes(),cpu.arena_bytes(),cpu.cost_bytes())
    return cpu


def memory_check(weights,model,arena,meter):
    expected_weights=4*(16+16+24)
    expected_model=expected_weights+64*4*(43+5+2)
    scratch=4*(43+5+5+2+2+6)
    expected_arena=((expected_model+expected_weights+200+scratch+7)//8)*8+2*8*len(COST)
    guard((weights,model,arena,meter)==
          (expected_weights,expected_model,expected_arena,8*len(COST)),'memory layout')


def config(arm):
    if arm in ARMS[:8]:
        return tuple(map(int,arm))+(0,)
    mode={'fixed':2,'retrieval':3,'plan':3,'random':4,'moe':6,'oracle':5}[arm]
    return 1,int(arm!='moe'),mode,int(arm=='retrieval')


def packed(rows,field,width):
    return (I*(width*len(rows)))(*(i for row in rows for i in row[field]))


def expected_cost(rows,train,mem=64,adapt=False):
    m=len(rows)
    stages=sum(r.k for r in rows)
    cells=sum((2*r.k)**2 for r in rows)
    steps=2*(stages+m)
    d=dict.fromkeys(COST,0)
    d.update(rows=m,tokens=m*105,histograms=5*stages)
    if train:
        d.update(gate_votes=4*stages,expert_trials=4*steps,adaptations=16*int(bool(adapt)))
    else:
        d.update(spans=2*stages,attention_cells=4*cells,path_cells=2*cells,
                 distances=m*mem*43,logits=4*(3*stages+steps),proposals=6*stages,
                 calls=steps,products=3*steps)
    return d


def check_cost(actual,goal):
    guard(actual==goal,'budget')


def check_batch(a,b):
    guard(a==b,'batch drift')


def check_state(rows,base,adapt,weights):
    # Independent supervision counts from teacher-forced records.
    prior=[0]*24
    gate=[0]*16
    bank=[0]*16
    for idx,row in enumerate(rows):
        support=bool(adapt and idx>=48)
        y=row.label
        for i in range(row.k):
            cue=row.packet(i,y[i])[1]
            if not support:
                prior[4*i+y[5+i]]+=1
                prior[20+y[5+i]]+=1
            if support==(adapt==1):
                gate[4*cue+y[5+i]]+=1
        if support==(adapt==2):
            for i in range(2*row.k+2):
                op=row.raw[4] if i>=2*row.k else row.packet(i//2,y[i//2])[2+i%2]
                x,v,t=y[10+3*i:13+3*i]
                for j in range(4):
                    bank[op*4+j]+=int(((base+j)*x+v-t)%17==0)
    guard(weights==gate+bank+prior,'trained state')


def fit(cpu,rows,base,adapt):
    arena=ct.create_string_buffer(cpu.arena_bytes())
    cpu.train(arena,packed(rows,0,105),packed(rows,1,48),len(rows),base,adapt)
    weights=list((I*56).from_buffer(arena))
    check_state(rows,base,adapt,weights)
    return arena,weights


def predict(cpu,arena,rows,train,base,arm,adapt,sizes):
    xs=packed(rows,0,105)
    hs=(I*(15*len(rows)))(*(i for r in rows for i in
        r.noise+(r.label[:10] if arm=='oracle' else (0,)*10)))
    n=48 if adapt else len(train)
    budget=[expected_cost(train,True,adapt=adapt),expected_cost(rows,False,n)]
    params=config(arm)
    reference=None
    for b in sizes:
        out=(I*(25*len(rows)))()
        cpu.clear_cost(arena)
        for i in range(0,len(rows),b):
            cpu.batch(arena,ct.byref(xs,420*i),ct.byref(hs,60*i),ct.byref(out,100*i),
                      min(b,len(rows)-i),n,base,*params)
        counters=(ct.c_uint64*(2*len(COST)))()
        cpu.costs(arena,counters)
        actual=[dict(zip(COST,counters[j:j+len(COST)])) for j in (0,len(COST))]
        check_cost(actual,budget)
        if reference is None:
            reference=bytes(out)
        check_batch(reference,bytes(out))
    return [tuple(out[i:i+25]) for i in range(0,len(out),25)],actual


def top(values):
    return values.index(max(values))


def replay(row,out,train,w,base,arm,cache):
    """Independent nearest-neighbor, policy, execution and answer checks."""
    k=row.k
    t,h,mode,nn=config(arm)
    picks=row.label[:k] if h or t or row.raw[1]==2 else (0,)*k
    if base==1 and arm!='oracle':
        picks=(0,)*k
    guard(out[:k]==picks,'picks')
    q=hist(row,picks)
    if q not in cache:
        if 'memory' not in cache:
            cache['memory']=[hist(r,r.label) for r in train]
        cache[q]=min(range(len(train)),key=lambda i:sum((p-s)**2
                    for p,s in zip(q,cache['memory'][i])))
    near=cache[q]
    guard(out[24]==near,'neighbor')
    example=train[near]
    x,y=row.raw[2:4]
    for i in range(k):
        _,cue,op0,op1,a,b=row.packet(i,picks[i])
        modal=w[32+i*4:36+i*4]
        r=(0,top(w[4*cue:4*cue+4]),top(modal if sum(modal) else w[52:56]),
           example.label[5+i%example.k],row.noise[i],row.label[5+i],
           top(w[4*cue:4*cue+4]))[mode]
        guard(r==out[5+i],'replayed route')
        c,d=(base+top(w[16+4*op:20+4*op]) for op in (op0,op1))
        guard((c,d)==out[10+2*i:12+2*i],'replayed weights')
        if r in (1,3):
            x,y=y,x
        if r>=2:
            a,b=y,x
        x,y=(c*x+a)%17,(d*y+b)%17
        guard((c*d-int(r>=2))%17!=0,'executed rank')
    op=row.raw[4]
    e=base+top(w[16+4*op:20+4*op])
    guard(out[10+2*k:12+2*k]==(e,e),'end weight')
    ans=((e*x+(base-1)*y)%17,(e*y+(base-1)*x)%17)
    guard(out[22:24]==(example.label[-2:] if nn else ans),'replayed answer')


def bucket(hit,arm,bad_pick,bad_route):
    if hit:
        return 'correct'
    if arm=='retrieval':
        return BUCKETS[0]
    if bad_pick:
        return BUCKETS[1]
    if bad_route:
        return BUCKETS[2]
    return BUCKETS[3]


def score(arm,rows,outputs):
    guard(len(rows)==len(outputs) and len(rows)>0,'score length')
    counts=Counter()
    for row,out in zip(rows,outputs):
        k=row.k
        label=row.label
        hit=out[22:24]==label[-2:]
        bad_pick=out[:k]!=label[:k]
        bad_route=out[5:5+k]!=label[5:5+k]
        counts[bucket(hit,arm,bad_pick,bad_route)]+=1
        counts['choice_mismatches']+=bad_pick
        counts['route_mismatches']+=bad_route
        counts[f'depth_{k+1}']+=hit
        counts[f'hops_{row.raw[1]}']+=hit
    for key in BUCKETS+('correct',):
        counts[key]+=0
    guard(counts['correct']+sum(counts[b] for b in BUCKETS)==len(rows),'error partition')
    return counts


def sign(diffs):
    n=sum(x!=0 for x in diffs)
    j=min(sum(x>0 for x in diffs),sum(x<0 for x in diffs))
    return min(Q(1),Q(2*sum(math.comb(n,k) for k in range(j+1)),2**n))


def compare(pairs):
    raw={k:sign(v) for k,v in pairs.items()}
    adjusted=Q(0)
    results={}
    for i,k in enumerate(sorted(raw,key=raw.get)):
        d=pairs[k]
        adjusted=max(adjusted,min(Q(1),raw[k]*(len(raw)-i)))
        results[k]=dict(deltas=d,accuracy_gain=str(Q(sum(d),64*len(d))),
                        seed_range=[min(d),max(d)],p=str(raw[k]),holm=str(adjusted),
                        win=adjusted<=Q(1,20) and sum(d)>0)
    return results


def effects(totals):
    effects={}
    for size in (1,2,3):
        for dims in itertools.combinations(range(3),size):
            s=sum(totals[a]['correct']*math.prod(2*int(a[i])-1 for i in dims)
                  for a in ARMS[:8])
            effects[''.join('THW'[i] for i in dims)]=str(Q(s,512*(2**(3-size))))
    return effects


def verdict(n,total):
    return 'PASS' if n==total else ('PARTIAL' if n else 'FAIL')


def gates(a,b,transfer):
    guard(all(a[k]['correct']==512 for k in ('111','fixed','retrieval')),'negative control')
    guard(b['oracle']['correct']>=b['111']['correct'],'oracle ceiling')
    def deltas(rows,x,y):
        return [r[x]-r[y] for r in rows]
    primary=compare({k:deltas(transfer['primary'],'111',k) for k in BASELINES})
    adapt=compare({k:deltas(transfer[k],'fast','weight') for k in ['cue','operator']})
    kg2=verdict(sum(v['win'] for v in primary.values()),5)
    kg3='PASS' if kg2=='PASS' and Q(effects(b)['W'])>0 else (
        'PARTIAL' if b['111']['correct']>b['fixed']['correct'] else 'FAIL')
    kg4=verdict(sum(v['win'] for v in adapt.values()),2)
    return dict(KG2=kg2,KG3=kg3,KG4=kg4,primary=primary,adaptation=adapt,
                oracle_gap=b['oracle']['correct']-b['111']['correct'])


def pilot(cpu,plan):
    seeds=plan['seeds']
    data={(s,b):generate(s,b) for s in seeds for b in (1,2)}
    audit_result=audit(data)
    ledger={}
    totals={}
    paired={}
    transfers={}
    sizes=plan['batch_sizes']
    budgets={}
    def record(group,cost):
        if group in budgets:
            check_cost(cost,budgets[group])
        budgets[group]=cost

    for base,key in [(1,'A'),(2,'B')]:
        total={name:Counter() for name in ARMS}
        paired[key]=[]
        for seed in seeds:
            train,test,_,_,_=data[seed,base]
            flip=[reverse(r) for r in test]
            row={'seed':seed}
            caches={tag:{} for tag in ('full','prefix')}
            for arm in ARMS:
                arena,w=fit(cpu,train,base,0)
                outputs,cost=predict(cpu,arena,test,train,base,arm,0,sizes)
                record(key,cost)
                flipped,rev_cost=predict(cpu,arena,flip,train,base,arm,0,sizes)
                check_cost(rev_cost,cost)
                for xs,ys in [(test,outputs),(flip,flipped)]:
                    for x,y in zip(xs,ys):
                        replay(x,y,train,w,base,arm,caches['full'])
                counts=score(arm,test,outputs)
                row[arm]=counts['correct']
                counts['reversed_correct']=score(arm,flip,flipped)['correct']
                counts['answer_flips']=sum(y[22:24]!=z[22:24] for y,z in zip(outputs,flipped))
                prefix=train[:16]
                small,sw=fit(cpu,prefix,base,0)
                first,small_cost=predict(cpu,small,test,prefix,base,arm,0,sizes)
                record(key+'_prefix',small_cost)
                for x,y in zip(test,first):
                    replay(x,y,prefix,sw,base,arm,caches['prefix'])
                counts['prefix_correct']=score(arm,test,first)['correct']
                total[arm].update(counts)
                ledger[f'{key}_{seed}_{arm}']=digest(dump([outputs,flipped,first]).encode())
            paired[key].append(row)
        for arm,c in total.items():
            c['point_ece']=str(Q(512-c['correct'],512))
        totals[key]=total
    for kind in ('cue','operator'):
        pairs=[]
        for seed in seeds:
            train,test,retain,_,_=data[seed,2]
            support=train[:48]+[rekey(r,kind) for r in train[48:]]
            target=[rekey(r,kind) for r in test]
            row={'seed':seed}
            caches={key:{} for key in ('target','retain')}
            for adapt,arm in [(1,'fast'),(2,'weight')]:
                arena,w=fit(cpu,support,2,adapt)
                for tag,rows in [('target',target),('retain',retain)]:
                    ys,cost=predict(cpu,arena,rows,support,2,'111',adapt,sizes)
                    record('transfer_'+tag,cost)
                    for x,y in zip(rows,ys):
                        replay(x,y,support[:48],w,2,'111',caches[tag])
                    counts=score('111',rows,ys)
                    row[arm if tag=='target' else arm+'_retained']=counts['correct']
                    ledger[f'{kind}_{seed}_{arm}_{tag}']=digest(dump([w,ys]).encode())
            pairs.append(row)
        transfers[kind]=pairs
    decision=gates(totals['A'],totals['B'],dict(primary=paired['B'],**transfers))
    guard(len(ledger)==len(seeds)*(len(ARMS)*2+8),'ledger coverage')
    for key in ('A','B'):
        for arm in ARMS:
            guard(sum(r[arm] for r in paired[key])==totals[key][arm]['correct']
                  and sum(totals[key][arm][b] for b in BUCKETS)+totals[key][arm]['correct']==512,
                  'paired totals')
    resource=dict(weights=56,adapted=16,model_bytes=cpu.model_bytes(),
                  arena_including_model_bytes=cpu.arena_bytes(),sample_bytes=420,
                  supervision_bytes=192,hints_bytes=60,output_bytes=100,
                  floating_point_ops=0,per_seed_fit_then_one_eval=budgets)
    results=dict(seal=SEAL,decision=decision,totals=totals,paired=paired,
                 contrasts={k:effects(t) for k,t in totals.items()},
                 transfer=transfers,budget=resource,trace_sha256=ledger,batches=sizes,
                 conflicts=audit_result['conflicts'],audit_sha256=digest(dump(audit_result).encode()))
    return {'PILOT_RESULTS.json':dump(results),'DISJOINTNESS_AUDIT.json':dump(audit_result)}


def main():
    parser=argparse.ArgumentParser(allow_abbrev=False)
    mode=parser.add_mutually_exclusive_group()
    mode.add_argument('--write',action='store_true')
    mode.add_argument('--check',action='store_true')
    mode.add_argument('--emit',action='store_true')
    args=parser.parse_args()
    plan=prereg()
    with tempfile.TemporaryDirectory(dir=ROOT) as directory:
        artifacts=pilot(machine(directory),plan)
    if args.emit:
        print(json.dumps(artifacts,sort_keys=True))
        return
    for name,content in artifacts.items():
        if args.check:
            guard((ROOT/name).read_bytes()==content.encode(),'stale '+name)
        else:
            (ROOT/name).write_bytes(content.encode())
        print(digest(content.encode()),name)


if __name__=='__main__':
    main()

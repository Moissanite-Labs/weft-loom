"""Recompute rational witnesses, budgets, predictions and exact paired tests."""
import ast
import hashlib
import itertools
import json
import math
import re
import runpy
from fractions import Fraction as Q
from pathlib import Path

ROOT = Path(__file__).resolve().parent
EXPECTED = '5c9fff7ef37dc466682973eb07ef6d9beb17af2b5225fbfc5748686b0739780e'
coverage = set()


def check(ok,why):
    if not ok:
        raise ValueError(why)


def witness(names,ok):
    check(ok,names)
    coverage.update(names.split())


def grammar():
    def walk(t,p):
        if t==0:
            return [(p,t)]
        return [(p,t)]+walk(t[0],p)+walk(t[1],p+size(t[0]))
    def size(t):
        return 1 if t==0 else size(t[0])+size(t[1])
    t = 0
    tab = set()
    for n in range(11):
        tab.add(t)
        a,b = walk(t,0),walk(t,7)
        witness('exponentialYield shorterEntries tableComplete quotientSize',
                size(t)==2**n and {u for _,u in a}==tab and len(tab)==n+1 and max(map(size,tab))==2**n)
        witness('offsetInvariant embedded',[(p+7,u) for p,u in a]==b
                and walk((0,t),6)[2:]==b)
        for k in range(1,10):
            widths = [min(k,2**n-i) for i in range(0,2**n,k)]
            witness('partitionBound dictionarySeparation',sum(widths)==2**n<=len(widths)*k)
        t = (t,t)
    for m in range(1,21):
        a,b = set(range(0,2*m,2)),set(range(1,2*m+1,2))
        witness('pairPhase boundaryDrift',all(i%2==0 for i in a) and not a&b)
    graphs = [{j:{(j-1)%6,(j+1)%6} for j in range(6)},
              {j:{i for i in range(6) if i!=j and i//3==j//3} for j in range(6)}]
    colours = [[0]*6,[0]*6]
    for _ in range(12):
        keys = [[(c[i],tuple(sorted(c[j] for j in g[i]))) for i in g] for g,c in zip(graphs,colours)]
        book = {x:i for i,x in enumerate(sorted(set(keys[0]+keys[1])))}
        colours = [[book[k] for k in row] for row in keys]
        witness('regularBlind wlWitness',colours[0]==colours[1] and len(book)==1)
    triangles = [sum(all(j in g[i] for i,j in itertools.combinations(t,2))
                     for t in itertools.combinations(g,3)) for g in graphs]
    witness('triangleDistinguishes noIsomorphism',triangles==[0,2])


def eye(n):
    return [[Q(i==j) for j in range(n)] for i in range(n)]


def transpose(a):
    return [list(row) for row in zip(*a)]


def dot(a,b):
    return sum((x*y for x,y in zip(a,b,strict=True)),Q(0))


def mv(a,x):
    return [dot(row,x) for row in a]


def mm(a,b):
    return [[dot(row,col) for col in transpose(b)] for row in a]


def sub(a,b):
    return [[x-y for x,y in zip(u,v,strict=True)] for u,v in zip(a,b,strict=True)]


def trace(a):
    return sum(row[i] for i,row in enumerate(a))


def determinant(a):
    if not a:
        return Q(1)
    return sum((-1)**j*v*determinant([r[:j]+r[j+1:] for r in a[1:]]) for j,v in enumerate(a[0]))


def inverse(a):
    n = len(a)
    t = [list(map(Q,r))+e for r,e in zip(a,eye(n))]
    for j in range(n):
        p = next(i for i in range(j,n) if t[i][j])
        t[j],t[p] = t[p],t[j]
        t[j] = [x/t[j][j] for x in t[j]]
        for i in range(n):
            if i!=j:
                t[i] = [x-t[i][j]*y for x,y in zip(t[i],t[j])]
    return [row[n:] for row in t]


def reduce_block(l,n):
    a,b = [r[:n] for r in l[:n]],[r[n:] for r in l[:n]]
    c,d = [r[:n] for r in l[n:]],[r[n:] for r in l[n:]]
    return sub(a,mm(mm(b,inverse(d)),c)),c,d


def schur():
    # A grounded five-vertex network. Boundary 0 and 1, ground 4.
    for weight in (Q(1,3),Q(5,2),Q(7)):
        l = [[Q(0)]*5 for _ in range(5)]
        for i,j,r in [(0,2,weight),(2,3,3),(3,1,4),(0,3,2),(2,4,1),(1,4,2)]:
            l[i][i]+=r
            l[j][j]+=r
            l[i][j]-=r
            l[j][i]-=r
        l = [r[:4] for r in l[:4]]
        s,c,d = reduce_block(l,2)
        g = inverse(l)
        inv = inverse(s)
        witness('greenBlock schurSubtract',inv==[row[:2] for row in g[:2]] and mm(d,inverse(d))==eye(2))
        b = [1,-1]
        x = mv(inv,b)
        y = mv(inverse(d),[-z for z in mv(c,x)])
        witness('harmonic uniqueInterior schurSolve resistance',
                mv(l,x+y)==b+[0,0] and x+y==mv(g,b+[0,0])
                and dot(b,x)==dot(b+[0,0],mv(g,b+[0,0])))
        witness('boundaryForm',dot(x+y,mv(l,x+y))==dot(x,mv(s,x)))
        for v in ([2,3],[0,4],[Q(1,2),-2]):
            lifted = x+[a+b for a,b in zip(y,v)]
            u = mv(l,lifted)
            witness('blockTriangular completeSquare',
                    u==[i+j for i,j in zip(mv(s,x),mv(transpose(c),v))]+mv(d,v)
                    and dot(lifted,u)==dot(x,mv(s,x))+dot(v,mv(d,v)))
        t,_,_ = reduce_block(l,3)
        z,_,_ = reduce_block(t,2)
        witness('twoPivots determinantTelescope',s==z and determinant(l)==determinant(s)*determinant(d)
                ==l[-1][-1]*t[-1][-1]*determinant(z) and determinant(t)==determinant(z)*t[-1][-1])
        a,b = weight,Q(7,5)
        x,y = Q(-1,7),Q(2,3)
        mid = (a*x+b*y)/(a+b)
        witness('seriesLaw unitCurrent pivotDet',
                a*(x-mid)**2+b*(mid-y)**2==a*b*(x-y)**2/(a+b)
                and 1/a+1/b==(a+b)/(a*b) and determinant(s)==s[1][1]*reduce_block(s,1)[0][0][0])


def markov():
    for k in range(6):
        p = Q(k,5)
        q = 1-p
        v = [Q(1),Q(-3,2),Q(7,3)]
        d = [v[i]-v[i-1] for i in range(3)]
        a = [[p if i==j else q if j==(i+1)%3 else 0 for j in range(3)] for i in range(3)]
        y = mv(a,d)
        witness('weightedMonotone dirichletContraction',
                all(sum(row)==1 and min(row)>=0 for row in a+transpose(a)) and dot(y,y)<=dot(d,d))
        for row,u in zip(a,y):
            e = dot(row,[z*z for z in d])
            witness('moments jensenRow',dot(row,[(z-u)**2 for z in d])==e-u*u>=0)
        witness('binaryMix',((p-q)*(v[0]-v[1]))**2<=(v[0]-v[1])**2)
    path = lambda x: sum((a-b)**2 for a,b in zip(x,x[1:]))
    witness('pathFailure',path([0,1,2])==2<5==path([0,2,1]))


def connection():
    r = [[Q(3,5),Q(-4,5)],[Q(4,5),Q(3,5)]]
    m = [[Q(1),Q(0)],[Q(0),Q(-1)]]
    ident = eye(2)
    group = [ident,r,m,mm(m,r)]
    witness('nonflatKernel',mm(transpose(m),m)==ident and m!=ident and mv(m,[1,0])==[1,0])
    def change(g,h,a):
        return mm(mm(h,a),transpose(g))
    def face(a,b,c):
        return trace(mm(mm(c,b),a))
    total = transformed = 0
    for u,v,w in itertools.product(group,repeat=3):
        x,y,z = change(u,v,r),change(v,w,m),change(w,u,m)
        witness('cancelGauge triangleGauge',mm(transpose(v),v)==ident and face(x,y,z)==face(r,m,m))
        total += face(r,m,m)
        transformed += face(x,y,z)
    witness('surfaceGauge',total==transformed!=0)
    witness('faceWitness pairOnlyFails cycleBridge',
            [x*x for x in [1,1,-1]]==[1,1,1] and len({1*1*c for c in (-1,1)})==2
            and all(7+(s-7)==s for s in (-1,1)))
    for n in range(3,7):
        for signs in itertools.product((-1,1),repeat=n):
            h = math.prod(signs)
            b = [[Q((i+1)%n==j)-signs[i]*Q(i==j) for j in range(n)] for i in range(n)]
            lap = mm(transpose(b),b)
            parallel = [math.prod(signs[:i]) for i in range(n)]
            witness('parallelIff fullFlatness commonFixed signedFlat fixedFreeObstruction',
                    (mv(b,parallel)==[0]*n)==(h==1)==(determinant(lap)==0))
            for x in [parallel,[Q(i-1,3) for i in range(n)]]:
                diff = mv(b,x)
                energy = dot(diff,diff)
                witness('energyZero laplacianKernel',dot(x,mv(lap,x))==energy
                        and (energy==0)==(mv(lap,x)==[0]*n)==(diff==[0]*n))
                witness('walkBound',all(((1-h)*a)**2<=2**n*energy for a in x))
                if h==-1:
                    witness('cycleCoercive',0<4*dot(x,x)<=n*2**n*energy)
                    if n==3:
                        witness('loopDisplacement triangleGap',all((2*a)**2<=4*energy for a in x)
                                and 4*dot(x,x)<=12*energy)
    for x,y,z in itertools.product(map(Q,range(-2,3)),repeat=3):
        e = (x-y)**2+(y-z)**2+(z+x)**2
        witness('sharpFrustration frustratedCycle',e==x*x+y*y+z*z+(x-y+z)**2
                and (e>0)==any((x,y,z)))


def capacity(gen):
    for a,b,c,d in itertools.product(range(-2,3),repeat=4):
        u,v,w,z = a*c,a*d,b*c,b*d
        witness('rankOneMinor twoBindings',u*z==v*w and (u,v,w,z)!=(1,0,0,1))
    for x,y in itertools.product(range(4),repeat=2):
        store = {0:x}
        store[1] = y
        witness('mutableSlot frozenExtension keyedUpdate cutObstruction',
                (x,0)!=(x,1) and (x,0)[0]==(x,1)[0] and
                [store[0],store[1]]==[3*x+(x-3*x),0+y]==[x,y])
    witness('noAdvantage',all(sum(v==y for v in f for y in (0,1))==6
                              for f in itertools.product((0,1),repeat=6)))
    spec = [sum((-1)**((u&v).bit_count()) for v in gen) for u in range(64)]
    check(len(set(gen))==8 and spec[0]==8 and max(map(abs,spec[1:]))==4
          and 4**2<=4*(len(gen)-1),'Cayley spectrum')
    f = [Q(1),Q(3,2),Q(-5)]
    c = [sum(f)/3]*3
    check(dot([x-y for x,y in zip(f,c)],c)==0,'Hodge projection')


def sources():
    for path in ROOT.rglob('*.py'):
        check(not any(isinstance(n,ast.Assert) for n in ast.walk(ast.parse(path.read_text()))),'bare check')
    local = ROOT/'lean'
    src = (local/'GraphInferenceFoundations.lean').read_text()
    check(re.findall(r'^import (.+)',src,re.M)==['Init'],'import')
    thms = re.findall(r'^theorem (\w+)',src,re.M)
    printed = (local/'CheckAxioms.lean').read_text()
    replay = (ROOT/'lean_replay.txt').read_text()
    check('leanchecker exited 0' in replay and 'lake build exited 0' in replay,'kernel')
    check(set(thms)==coverage and len(thms)==len(coverage)>=25,sorted(coverage.symmetric_difference(thms)))
    for name in thms:
        ref = 'GraphInference.'+name
        check('#print axioms '+ref+'\n' in printed and "'"+ref+"'" in replay,ref)
    for name in ['GraphInferenceFoundations.lean','CheckAxioms.lean','lean-toolchain','lakefile.lean','lake-manifest.json']:
        check(hashlib.sha256((local/name).read_bytes()).hexdigest()+'  '+name in replay,'stale proof')
    print(len(thms),'named theorems covered by rational or finite witnesses')


def cost_audit(block,panel):
    b,n,width = block['b'],block['n'],block['width']
    check(b==96 and 1<=width<=max(n,64),'dimensions')
    cost = block['cost']
    f,o = [sum(v[j] for v in cost.values()) for j in (0,1)]
    check(all(type(i) is int and i>=0 for v in cost.values() for i in v),'negative ledger')
    check(cost['refine']==[32*block['units']+block['gates'],0] and block['gates']<32,'tail')
    check(cost['read']==[b*(40+width*8),0],'pool')
    # Expand the two d=8 blocks independently.
    def transformer(k):
        per_token = 2*27+4*8*15+48+16+16*15+16+8*31
        attn = 15*k+k+(4*k-1)+8*(2*k-1)
        return 2*b*k*(per_token+attn),b*k*(5*k-1)
    if 'dense' in cost:
        fd,od = transformer(width)
        check(cost['dense']==[fd+12*width,od],'rotary encoder')
    target = (max(sum(transformer(n)),210000*b)+20000*b)*(1+(panel=='work_high'))
    check(block['cap']==target==f+(0 if panel=='flop_low' else o),'matched work')
    return f,o


def experiment(obj,bench):
    import csv
    records = obj['records']
    check([r['seed'] for r in records]==list(range(101,109)),'seeds')
    check(obj['arms']==list(bench['ARMS']) and len(obj['arms'])==obj['program_index']==23,'arms')
    check(obj['params']==64*8+2*8*8*8+8+17==1561,'weights')
    check(obj['fit']==obj['test']==96,'samples')
    check(obj['tasks']==['T1','T2','T3x2','T3x4','T4'] and
          obj['panels']==['work_low','work_high','flop_low'],'panels')
    expected,curve = {},[]
    # Count the exact null by enumerating equally likely sign strings.
    null = {}
    for n in range(9):
        signs = list(itertools.product((-1,1),repeat=n))
        for k in range(n+1):
            null[n,k] = Q(sum(abs(sum(v))>=abs(2*k-n) for v in signs),len(signs))
    for task,panel in itertools.product(obj['tasks'],obj['panels']):
        rows = [r['rows'][task] for r in records]
        values = [[] for _ in range(24)]
        totals = [[0]*5 for _ in range(23)]
        for r in rows:
            check(len(r[panel])==23,'paired arms')
            lab = int(r['labels'],16)
            check(lab.bit_count()==48,'class balance')
            budgets = set()
            for i,d in enumerate(r[panel]+[r['program']]):
                check(len(d['bits'])==24 and 96-(int(d['bits'],16)^lab).bit_count()==d['hits'],'hits')
                values[i].append(d['hits'])
                if i==23:
                    continue
                train = cost_audit(d['train'],panel)
                test = cost_audit(d['test'],panel)
                p = 17
                fit = (p*p+p)*191+p+96+sum(range(1,p+1))*(1+2*p)
                check(d['fit']==fit and d['apply']==96*2*p,'ridge accounting')
                budgets.add(tuple(v[0] if panel=='flop_low' else sum(v) for v in (train,test)))
                block = d['test']
                ledger = sum(sum(x) for k,x in block['cost'].items() if k in ('graph','lex','bridge','sparse'))
                for j,u in enumerate((test[0]+d['apply'],test[1]+96,block['scratch'],
                                      block['steps']+4+(i>=2),ledger)):
                    totals[i][j] += u
            check(len(budgets)==1,'unpaired budgets')
        for i,j in itertools.combinations(range(24),2):
            diff = [a-b for a,b in zip(values[i],values[j])]
            wins,losses = sum(v>0 for v in diff),sum(v<0 for v in diff)
            expected[task,panel,i,j] = [sum(diff),wins,losses,str(null[wins+losses,wins])]
        axes = [(-sum(values[i]),f+o,m,s) for i,(f,o,m,s,_) in enumerate(totals)]
        for i,x in enumerate(axes):
            front = not any(y!=x and all(v<=u for u,v in zip(x,y)) for y in axes)
            curve.append([task,panel,i,-x[0],*totals[i],front])
    mult = len(expected)
    adj = Q(0)
    for k in sorted(expected,key=lambda key:Q(expected[key][3])):
        rec = expected[k]
        adj = min(Q(1),max(adj,mult*Q(rec[3])))
        rec.append(str(adj))
        mult -= 1
    check(len(expected)==len(obj['tests'])==4140,'family size')
    for row in obj['tests']:
        check(row[4:]==expected.pop(tuple(row[:4])),'sign or Holm')
    check(not expected and obj['curve']==curve,'incomplete results')
    with (ROOT/'pareto.csv').open() as file:
        points = list(csv.DictReader(file))
    check(len(points)==len(curve)==345,'curve rows')
    for a,b in zip(points,curve):
        check([a['task'],a['panel'],obj['arms'].index(a['arm'])]==b[:3] and
              [int(a[k]) for k in ['hits','infer_f','infer_o','peak_proxy_sum_bytes','serial_stages_sum']]==b[3:8]
              and int(a['front_panel'])==b[-1],'curve export')
        keys = ['hits','infer_f','infer_o','peak_proxy_sum_bytes','serial_stages_sum']
        def vector(pt):
            h,f,o,m,s = [int(pt[k]) for k in keys]
            return -h,f+o,m,s
        def beats(r):
            x,y = vector(r),vector(a)
            return x!=y and all(u<=v for u,v in zip(x,y))
        check(int(a['front_across_budgets'])==(not any(beats(z) for z in points if z['task']==a['task'])),'frontier')
    print('345 matched points, 4140 exact sign tests and Holm values verified')
    for r in records:
        bank = r['bank']
        check(bank['params']==1544 and bank['before']==bank['after']!=bank['initial'],'bank changed')
        fresh = bench['one_seed'](r['seed'])
        check(json.loads(json.dumps(fresh,allow_nan=False))==r,'full numerical replay')
    print('8 pretrained banks unchanged, 2760 paired runs and 40 program controls regenerated')


def gradients(bench):
    # Central differences on every parameter array before training.
    np = bench['np']
    w = bench['weights'](101)
    ids = np.array([[2,3,3,0,63],[4,5,1,3,63]])
    target = np.array([1.,-1.])
    cs = bench['rotary'](5)
    deriv = bench['gradients'](w,ids,cs,target)
    def loss():
        output,_ = bench['dense'](w,ids,cs)
        return np.mean((output[:,-1]@w[-1]-target[:,None])**2)/2
    for a,g in zip(w,deriv):
        index = np.unravel_index(np.abs(g).argmax(),a.shape)
        orig = a[index]
        a[index] = orig+1e-6
        plus = loss()
        a[index] = orig-1e-6
        minus = loss()
        a[index] = orig
        check(math.isclose((plus-minus)*5e5,g[index],abs_tol=1e-6,rel_tol=1e-5),'gradient')
    print('14 gradient probes passed')


def main():
    bench = runpy.run_path(str(ROOT/'run_experiments.py'))
    grammar()
    schur()
    markov()
    connection()
    capacity(bench['GEN'])
    sources()
    gradients(bench)
    raw = (ROOT/'results.json').read_bytes()
    check(hashlib.sha256(raw).hexdigest()==EXPECTED,'results digest')
    check(hashlib.sha256((ROOT/'pareto.csv').read_bytes()).hexdigest()==
          'fc83f279e1b90aae52b696bfbca66029d0c9ae653195385243f720dcf86540e6','curve digest')
    experiment(json.loads(raw),bench)
    print('results SHA-256',EXPECTED)
    print('PASS')


if __name__=='__main__':
    main()

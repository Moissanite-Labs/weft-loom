"""Independent exact algebra, budget and inference checks. No simulation imports."""
import ast
import csv
import hashlib
import itertools
import json
import math
import statistics
from collections import Counter, defaultdict
from decimal import Decimal
from fractions import Fraction as Q
from pathlib import Path

ROOT = Path(__file__).resolve().parent
LOCK = "765366a735885036a2bbf5ac1472b8d30c8e0981e7c0de04a6388a8d4fd7f58d"
checks = Counter()


def check(ok, label):
    if not ok:
        raise ValueError(label)
    checks[label] += 1


raw = (ROOT/'PREREGISTRATION.json').read_bytes()
check(hashlib.sha256(raw).hexdigest() == LOCK, 'preregistration')
check((ROOT/'PREREGISTRATION.sha256').read_text()==LOCK+'  PREREGISTRATION.json\n','preregistration')
P = json.loads(raw)
seeds = set(P['test_seeds'])
check(len(seeds)==16 and seeds.isdisjoint(P['validation_seeds']), 'seeds')


def rows(table):
    with (ROOT/(table+'.csv')).open(newline='') as f:
        return list(csv.DictReader(f))


def det(A):
    a,b,c,d = A
    return a*d-b*c


def mul(A,B):
    a,b,c,d = A
    e,f,g,h = B
    return (a*e+b*g,a*f+b*h,c*e+d*g,c*f+d*h)


def tr(A):
    return A[0]+A[3]


def jury(A):
    return abs(tr(A))<1+det(A) and det(A)<1


def switching():
    A,B = (Q(3,2),1,0,Q(1,2)),(Q(1,2),0,-1,Q(3,2))
    a,b,c,d = T = mul(B,A)
    form = (3,1,1,1)
    check(mul((a,c,b,d),mul(form,T))==tuple(Q(9,16)*x for x in form),'contraction')
    check(not jury(A) and not jury(B) and jury(T) and T!=mul(A,B),'contraction')
    C,D = (2,0,0,Q(1,4)),(Q(1,4),0,0,2)
    check(mul(C,D)==mul(D,C)==(Q(1,2),0,0,Q(1,2)),'commuting')
    sl = [x for x in itertools.product(range(-2,3),repeat=4) if det(x)==1]
    for X,Y in itertools.product(sl,repeat=2):
        xy,yx = mul(X,Y),mul(Y,X)
        gap = -4*det(tuple(u-v for u,v in zip(xy,yx)))-(tr(X)**2-4)*(4-tr(xy)**2)
        check(gap==(2*tr(Y)-tr(X)*tr(xy))**2,'commutator')
    for i in range(1,13):
        r = Q(i,13)
        for k in [Q(j,10) for j in range(1,81)]+[(1-r)**2/r,(1+r*r)/r]:
            U,V = [(r*(2+s*k),-r,r,0) for s in (1,-1)]
            check((not jury(U) and jury(mul(U,V)) and jury(mul(V,U))) ==
                  ((1-r)**2<=r*k<1+r*r),'focusing')
    for j in range(1,257):
        l = Q(j,256)
        check(abs((1-3*l)*(1-l))<1,'step cycle')
    for K in (16,64,256):
        m,r = Q(K+1,2*K),Q(K-1,2*K)
        for l in (Q(1,K),m,Q(1)):
            q = ((m-l)**2-r*r/2)/(m*m-r*r/2)
            check(abs(q)==(K-1)**2/Q(K*K+6*K+1),'degree two')


# Complex rational pairs.
def plus(a,b):
    return a[0]+b[0],a[1]+b[1]


def scale(t,a):
    return t*a[0],t*a[1]


def times(a,b):
    return a[0]*b[0]-a[1]*b[1],a[0]*b[1]+a[1]*b[0]


def conj(a):
    return a[0],-a[1]


def sq(a):
    return a[0]**2+a[1]**2


def midpoint_schur(k,c,d,g,h):
    # Coefficients after substituting lambda = 2(z-1)/(h(z+1)).
    a = (4+2*h*d-h*h*k,2*h*g+h*h*c)
    b = (-8-2*h*h*k,2*h*h*c)
    f = (4-2*h*d-h*h*k,-2*h*g+h*h*c)
    gap = sq(a)-sq(f)
    residue = plus(times(conj(a),b),scale(-1,times(conj(b),f)))
    return gap>0 and sq(residue)<gap**2


def oscillators():
    for k,g,d,w,h in itertools.product([0,Q(1,4),1,2],[1,2,3],[Q(1,10),Q(1,2),2],
                                       [Q(i,4) for i in range(-14,3)],[Q(1,2),1,3]):
        check(midpoint_schur(k,-d*w,d,g,h)==(k+g*w+w*w<0),'complex Schur')
    for group in P['games']['cells_k_c_g_d'].values():
        for k,c,g,d in group:
            for h in P['games']['steps_turn']:
                check(midpoint_schur(Q(k),Q(c),Q(d),Q(g),Q(str(h))),'selected game domain')
    controls = defaultdict(list)
    for r in rows('oscillator'):
        controls[tuple(Q(r[k]) for k in ('damping','turn','penalty'))].append(r)
    check(len(controls)==7,'oscillator groups')
    for (d,w,p),data in controls.items():
        check(len(data)==16 and {int(r['seed']) for r in data}==seeds,'oscillator seeds')
        # Common integer denominator for exact midpoint iteration on a unit start.
        # z' = ((1+uD-u^2 F)z+2u v)/det, v' = (-2u Fz+(1-uD-u^2 F)v)/det
        u = Q(1,4)
        F,D = (p-1,-d*w),(d,3)
        div = plus((1,0),plus(scale(u,D),scale(u*u,F)))
        block = [plus((1,0),plus(scale(u,D),scale(-u*u,F))),(2*u,0),scale(-2*u,F),
                 plus((1,0),plus(scale(-u,D),scale(-u*u,F)))]
        coeff = [scale(1/sq(div),times(t,conj(div))) for t in block]
        den = math.lcm(*(v.denominator for x in coeff for v in x))
        A,B,C,E = [(int(x*den),int(y*den)) for x,y in coeff]
        z,v,bottom = (1,0),(0,0),1
        for i in range(1,257):
            z,v = plus(times(A,z),times(B,v)),plus(times(C,z),times(E,v))
            bottom *= den**2
            full = sq(z)+sq(v)
            if d==0:
                check(full<10*bottom,'neutral bound')
            if d==Q(1,10) and i==247:
                check(full>100*bottom,'growth witness')
            if w==Q(-3,2) and i==20:
                check(100*full<bottom,'turn witness')
            if i in (20,247,256):
                key = 'last' if i==256 else 'at'+str(i)
                for r in data:
                    check(math.isclose(full/bottom,float(r[key]),rel_tol=2e-12),'trajectory bridge')
        for r in data:
            rho = float(r['rho'])
            check((abs(rho-1)<1e-14 if d==0 else (rho<1 if 1+3*w+w*w<0 else rho>1)),
                  'oscillator radius')
    for i in range(1,481):
        h = Q(i,16)
        a,b = (2-h)**2+h*h,(2+h)**2+h*h
        check((2*a<b)==(h*h-6*h+2<0) and (4*a<3*b)==(h*h-14*h+2<0)
              and (4*a*a<3*b*b)==((h*h+2)**2-28*h*(h*h+2)+4*h*h<0),'rate boundaries')
        check(4*((1-h*h)**2+h*h)==3+(2*h*h-1)**2,'EG floor')
    for i in range(101):
        z = Q(i,100)
        # Rational parametrisations of both discriminant branches.
        ts = [(z/(1+z*z), (1-z*z)/(1+z*z),0)]
        if z!=1:
            ts.append(((1+z*z)/(2-2*z*z),0,2*z/(1-z*z)))
        for t,u,v in ts:
            lam = (Q(1+u,2),-t-Q(v,2))
            check(times(lam,lam)==plus(times((1,-2*t),lam),(0,t)) and
                  2*sq(lam)>=1,'OGDA floor')


def allocation():
    data = rows('allocation')
    seen = set()
    for r in data:
        s = int(r['seed'])
        seen.add((s,r['tariff'],r['policy']))
        n = [int(r['n'+str(i)]) for i in range(4)]
        a,b,c = [int(r[k]) for k in 'abc']
        mean = lambda f: sum(Q(j,120)*f(i) for i,j in enumerate(n))
        m = mean(lambda x:x)
        u = mean(lambda x:Q(x,1+x))
        cost = mean(lambda x:a*x*x+b*x+c)
        var = mean(lambda x:x*x)-m*m
        check(min(n)>=0 and sum(n)==120 and Q(r['raw'])==120*m and Q(r['charge'])==1440*u
              and Q(r['utility'])==u and Q(r['output'])==m and int(r['threshold'])==n[3],
              'allocation totals')
        check(cost==Q(r['risk']) and var==Q(r['variance']) and
              cost-(a*m*m+b*m+c)==Q(r['slack'])==a*var>=0,'quadratic slack')
        if r['tariff']=='raw':
            check(m==1 and u<=Q(1,2) and n[3]<=40,'raw ceiling')
            if r['policy']=='pulse':
                check(n[3]==40 and u==Q(1,4),'raw reversal')
        else:
            check(u==Q(1,2) and m<=2,'charged ceiling')
            if r['policy']=='pulse':
                check(n[3]==80 and m==2,'optimal pulse')
    check(len(data)==96 and seen==set(itertools.product(seeds,['raw','charged'],
                                                       ['uniform','pulse','other'])),'allocation panel')
    for J in range(1,33):
        for j in range(1,J*2):
            m = Q(j,2)
            duty = m*(1+J)/(J*(1+m))
            check(0<duty<1 and duty*Q(J,J+1)==m/(1+m) and
                  duty*J/m==(1+J)/(1+m),'general duty')
    data = rows('training')
    check(len(data)==48,'training size')
    for s in seeds:
        sample = [r for r in data if int(r['seed'])==s]
        check(len({r['start'] for r in sample})==1,'training pairing')
        loss = {}
        for r in sample:
            t = Q(r['first'])
            x = Q(r['start'])
            check(t+Q(r['second'])==1 and r['calls']=='2' and
                  Q(r['terminal'])==x*x*t*t*(1-t)**2/2,'two gradients')
            loss[t] = Q(r['terminal'])
        check(0==loss[0]<loss[Q(1,4)]<loss[Q(1,2)],'training reversal')


def audit():
    selected = {}
    groups = defaultdict(list)
    for r in rows('calibration'):
        groups[r['cell'],r['method']].append(r)
    check(len(groups)==114,'search cells')
    for key,data in groups.items():
        check([int(r['candidate']) for r in data]==list(range(12)) and
              all(math.isfinite(float(r['validation'])) for r in data),'search budgets')
        best = min(data,key=lambda r:float(r['validation']))
        check([r for r in data if int(r['chosen'])]==[best],'validation selection')
        selected[key] = best['setting']
    losses = defaultdict(list)
    for name,count in [('regression',960),('games',1344),('fixed_controls',288),('mixed_controls',192)]:
        data = rows(name)
        check(len(data)==count,'panel size')
        panel = defaultdict(list)
        for r in data:
            s,m = int(r['seed']),r['method']
            check(all(Decimal(r[k]).is_finite() and Decimal(r[k])>=0 for k in ('loss','peak','last')),
                  'finite errors')
            if 'task' in r:
                cell = r['task']+'/'+r['kappa']
                check(r['calls']=='512','regression budget')
                if name=='regression' and m in P['regression']['methods']:
                    check(r['setting']==selected[cell,m],'regression setting')
                    losses[r['task'],m,s].append(float(r['loss']))
            else:
                cell = '/'.join(r[k] for k in ('game','noise','budget'))
                n = int(r['steps'])
                calls = int(r['calls'])
                check(calls==n*(2 if m in ('EG','HGD') else 1) and
                      (calls==128 if r['budget']=='calls' else n==64) and
                      int(r['adjoints'])==(n if m=='HGD' else 0) and
                      int(r['forwards'])+int(r['adjoints'])==calls,'game budget')
                if m!='Average':
                    check(math.isclose(float(r['rho_per_call'])**(calls//n),float(r['rho'])),
                          'radius units')
                    if name=='games':
                        check(r['setting']==selected[cell,m],'game setting')
                if r['budget']=='calls' and name=='games':
                    losses['clean' if r['noise']=='0' else 'noisy',m,s].append(float(r['loss']))
            panel[cell,m].append(s)
        for ss in panel.values():
            check(set(ss)==seeds and len(ss)==16,'paired cells')
    contrasts = [(key,lab) for key,family in P['primary']['family'].items() for lab in family]
    records = rows('primary')
    check(len(contrasts)==16 and contrasts==[(r['task'],r['contrast']) for r in records],'family')
    for row in records:
        task = row['task']
        left,right = row['contrast'].split('-')
        diffs = []
        for s in sorted(seeds):
            a,b = losses[task,left,s],losses[task,right,s]
            check(len(a)==len(b)==3,'seed aggregation')
            diffs.append(math.fsum(a)/3-math.fsum(b)/3)
        w = len([x for x in diffs if x<0])
        l = len([x for x in diffs if x>0])
        n = w+l
        # Enumerate sign vectors instead of the binomial coefficient formula.
        p = Q(sum(abs(2*i.bit_count()-n)>=abs(w-l) for i in range(1<<n)),1<<n)
        check([w,l,16-n]==[int(row[k]) for k in ('wins','losses','ties')] and
              p==Q(row['p']) and statistics.median(diffs)==float(row['median_difference']),'exact signs')
    for row in records:
        p = Q(row['p'])
        probs = [Q(r['p']) for r in records]
        adjusted = min(Q(1),max(t*sum(z>=t for z in probs) for t in probs if t<=p))
        label = 'unresolved' if adjusted>Q(1,20) else (
            'win' if int(row['wins'])>int(row['losses']) else 'loss')
        check(adjusted==Q(row['holm']) and label==row['verdict'],'Holm')


if __name__=='__main__':
    for path in sorted(ROOT.rglob('*.py')):
        check(not any(isinstance(n,ast.Assert) for n in ast.walk(ast.parse(path.read_bytes()))),
              'no bare checks')
    switching()
    oscillators()
    allocation()
    audit()
    print(json.dumps(dict(checks=checks,total=sum(checks.values()),status='pass'),sort_keys=True,indent=2))

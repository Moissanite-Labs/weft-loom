"""Recompute every held-out row and all calibration scores with no external packages."""
import cmath
import csv
from decimal import Decimal
import hashlib
import json
import math
import random
import statistics
from fractions import Fraction as Q
from pathlib import Path

ROOT = Path(__file__).resolve().parent
LOCK = "765366a735885036a2bbf5ac1472b8d30c8e0981e7c0de04a6388a8d4fd7f58d"


def require(ok, detail):
    if not ok:
        raise ValueError(detail)


raw = (ROOT / 'PREREGISTRATION.json').read_bytes()
require(hashlib.sha256(raw).hexdigest() == LOCK and
        (ROOT / 'PREREGISTRATION.sha256').read_text() == LOCK + '  PREREGISTRATION.json\n', 'lock')
P = json.loads(raw)
R, G = P['regression'], P['games']
SEEDS, VAL = P['test_seeds'], P['validation_seeds']
MEAN = statistics.fmean
trials = []


def write(name, rows):
    with (ROOT / (name + '.csv')).open('w', newline='') as file:
        writer = csv.DictWriter(file, fieldnames=list(rows[0]), lineterminator='\n')
        writer.writeheader()
        for row in rows:
            require(all(not isinstance(x, float) or math.isfinite(x) for x in row.values()), name)
            writer.writerow(row)


def select(cell, method, choices, loss):
    require(len(choices) == 12, method)
    scores = [MEAN(loss(s, p) for s in VAL) for p in choices]
    best = min(range(12), key=scores.__getitem__)
    for i, p in enumerate(choices):
        trials.append(dict(cell=cell, method=method, candidate=i, setting=str(p),
                           validation=scores[i], chosen=int(i == best)))
    return choices[best]


def sequence(seed, drift):
    rng = random.Random(seed)
    target = [rng.gauss() for _ in range(10)]
    data = []
    for _ in range(R['horizon']):
        if drift:
            target = [v + .03*rng.gauss() for v in target]
            obs = [v + .2*rng.gauss() for v in target]
        else:
            obs = target
        data.append((target, obs))
    return data


def fit(data, cond, method, p):
    vals = [cond**(-i/4) for i in range(5) for _ in range(2)]
    lo = 1/cond
    mid, width = (1+lo)/2, (1-lo)/2
    q = (math.sqrt(cond)-1)/(math.sqrt(cond)+1)
    x = prev = [0.]*10
    alpha = beta = 0.
    if method == 'Nesterov':
        alpha, beta = p[0], p[1]*q
    elif method == 'Polyak':
        alpha, beta = p[0]*4/(1+math.sqrt(lo))**2, p[1]*q*q
    elif method == 'GD':
        alpha = p/mid
    elif method == 'Cycle':
        rates = [p/(mid+width/math.sqrt(2)), p/(mid-width/math.sqrt(2))]
    elif method == 'Edge':
        rates = [3, 1]
    elif method == 'High':
        alpha = 3
    losses, risks = [], []
    calls = 0
    for t, (target, obs) in enumerate(data):
        look = [a+beta*(a-b) for a, b in zip(x, prev)] if method == 'Nesterov' else x
        grad = [l*(a-b) for l, a, b in zip(vals, look, obs)]
        calls += 1
        if method in ('Pair', 'A', 'B', 'Diagonal'):
            err = [v/l for l, v in zip(vals, grad)]
            new = [a-e for a, e in zip(x, err)]
            if method == 'Diagonal':
                new = [a-p*e for a, e in zip(x, err)]
            else:
                first = method == 'A' or (method == 'Pair' and t % 2 == 0)
                for j in range(0, 10, 2):
                    u, v = err[j:j+2]
                    a, b = (1.5*u+v, .5*v) if first else (.5*u, 1.5*v-u)
                    new[j] += p*a
                    new[j+1] += p*b
        elif method == 'Nesterov':
            new = [a-alpha*v for a, v in zip(look, grad)]
        else:
            if method == 'Chebyshev':
                if t % p == 0:
                    alpha, beta = 1/mid, 0
                else:
                    r = width*width*alpha/(2 if t % p == 1 else 4)
                    alpha = 1/(mid-r)
                    beta = alpha*r
            elif method in ('Cycle', 'Edge'):
                alpha = rates[t % 2]
            new = [a-alpha*v+beta*(a-b) for a, b, v in zip(x, prev, grad)]
        prev, x = x, new
        if method == 'High':
            # The unstable stress control exceeds the binary64 range on squaring.
            sq = [Decimal(a-b)**2 for a,b in zip(x,target)]
            losses.append(sum(sq)/10)
            risks.append(sum(Decimal(l)*e for l,e in zip(vals,sq))/20)
            continue
        sq = [(a-b)**2 for a, b in zip(x, target)]
        losses.append(sum(sq)/10)
        risks.append(sum(l*e for l, e in zip(vals, sq))/20)
    require(calls == len(losses) == R['horizon'], 'gradient count')
    return dict(loss=statistics.mean(losses), last=losses[-1], peak=max(losses),
                risk=statistics.mean(risks), even_peak=max(losses[1::2]), calls=calls)


def regression():
    rows = []
    for task in ('tracking', 'stationary'):
        data = {s: sequence(s, task == 'tracking') for s in VAL+SEEDS}
        for cond in R['kappa']:
            settings = {}
            for m in R['methods']:
                pool = R['scale']
                if m in ('Polyak', 'Nesterov'):
                    pool = R['momentum_pairs_s_b']
                if m == 'Chebyshev':
                    pool = [512,256,128,64,32,16,8,6,4,3,2,1]
                settings[m] = select(f'{task}/{cond}', m, pool,
                                     lambda s, p: fit(data[s], cond, m, p)['loss'])
            if task == 'stationary':
                settings.update(PairUnit=1, A=1, B=1, High=3, Edge=1, GDoptimal=1)
            for m, p in settings.items():
                algorithm = {'PairUnit': 'Pair', 'GDoptimal': 'GD'}.get(m, m)
                for s in SEEDS:
                    rows.append(dict(task=task, kappa=cond, seed=s, method=m, setting=str(p),
                                     **fit(data[s], cond, algorithm, p)))
    return rows


def midpoint(v, field, slope, drag, h):
    # Solve for midpoint velocity, then recover the two endpoint increments.
    u = (v-h*field/2)/(1+h*drag/2+h*h*slope/4)
    return h*u, 2*u-v


def radius(method, p, plane):
    k, c, g, d = plane
    a = complex(-k, c)
    if method == 'Turn':
        b = complex(d, g)
        root = cmath.sqrt(b*b-4*a)
        return max(abs((2+p*u)/(2-p*u)) for u in ((-b+root)/2, (-b-root)/2))
    if method == 'GDA':
        return abs(1-p*a)
    if method == 'Decay':
        return abs(1-p[0]*(a+p[1]))
    if method == 'EG':
        return abs(1-p*a+(p*a)**2)
    if method == 'OGDA':
        root = cmath.sqrt(1+4*(p*a)**2)
        return max(abs((1-2*p*a+r)/2) for r in (root, -root))
    if method == 'HGD':
        return abs(1-p*(k*k+c*c))
    raise ValueError(method)


def stream(s, planes, sd):
    rng = random.Random(s+5000)
    draw = lambda: complex(rng.gauss(), rng.gauss())
    return [(draw(), [sd*draw() for _ in range(128)]) for _ in planes]


def play(inputs, planes, budget, method, p):
    cost = 2 if method in ('EG', 'HGD') else 1
    n = 128//cost if budget == 'calls' else 64
    path = [0.]*n
    require(len(inputs)==len(planes)>0, 'incomplete vector field')
    for (k, c, g, d), (centre, noise) in zip(planes, inputs):
        slope, drag = complex(-k, c), complex(d, g)
        z, mem = -centre, 0j
        forwards = adjoints = 0

        def observe(point):
            nonlocal forwards
            slot = forwards+adjoints
            forwards += 1
            return slope*point+noise[slot]

        def scaled_adjoint(field):
            nonlocal adjoints
            adjoints += 1
            return p*slope.conjugate()*field

        for i in range(n):
            f = observe(z)
            if method == 'Turn':
                inc, mem = midpoint(mem, f, slope, drag, p)
                z += inc
            elif method == 'GDA':
                z -= p*f
            elif method == 'Decay':
                z -= p[0]*(f+p[1]*(z+centre))
            elif method == 'EG':
                z -= p*observe(z-p*f)
            elif method == 'OGDA':
                z -= p*(2*f-(mem if i else f))
                mem = f
            elif method == 'HGD':
                z -= scaled_adjoint(f)
            elif method == 'Average':
                z -= (f/slope)/(i+1)
            else:
                raise ValueError(method)
            path[i] += abs(z)**2/(2*len(planes))
            require(forwards+adjoints==cost*(i+1), 'per-update work')
        # Planes form a single vector call. Every component must use the same slots.
        require(forwards==n*(2 if method=='EG' else 1) and
                adjoints==n*(1 if method=='HGD' else 0), 'vector budget')
    rho = max(radius(method, p, plane) for plane in planes) if method != 'Average' else None
    return dict(loss=MEAN(path[3*n//4:]), early=MEAN(path[:n//4]), last=path[-1],
                peak=max(path), steps=n, calls=forwards+adjoints, forwards=forwards,
                adjoints=adjoints, rho=rho,
                rho_per_call=rho**(1/cost) if rho is not None else None)


def games():
    rows = []
    for game, planes in G['cells_k_c_g_d'].items():
        moduli = [math.hypot(k,c) for k,c,_,_ in planes]
        L, low = max(moduli), min(moduli)
        for sd in G['noise_sd']:
            data = {s: stream(s, planes, sd) for s in VAL+SEEDS}
            for budget in G['budgets']:
                for m in G['methods']:
                    pool = [t/L for t in G['steps_t']]
                    if m == 'Turn':
                        pool = G['steps_turn']
                    if m == 'Decay':
                        pool = [(t/L, a*L) for t, a in G['decay_grid']]
                    if m == 'HGD':
                        pool = [(2/(1+(low/L)**2) if isinstance(t,str) else t)/L**2
                                for t in G['hgd_t']]
                    p = None if m == 'Average' else select(f'{game}/{sd}/{budget}', m, pool,
                             lambda s, u: play(data[s], planes, budget, m, u)['loss'])
                    for s in SEEDS:
                        rows.append(dict(game=game, noise=sd, budget=budget, method=m, seed=s,
                                         setting=str(p), **play(data[s], planes, budget, m, p)))
    return rows


def oscillator():
    rows = []
    for s in SEEDS:
        rng = random.Random(s+7000)
        start = complex(rng.gauss(), rng.gauss())
        for d,w,penalty in [(0,0,0),(.01,0,0),(.1,0,0),(.5,0,0),(.5,-1.5,0),
                            (.5,-.25,0),(0,0,.5)]:
            slope = complex(penalty-1,-d*w)
            z,v = start,0j
            ratios = []
            for _ in range(256):
                inc, v = midpoint(v,slope*z,slope,complex(d,3),.5)
                z += inc
                ratios.append((abs(z)**2+abs(v)**2)/abs(start)**2)
            rows.append(dict(seed=s, damping=d, turn=w, penalty=penalty,
                             rho=radius('Turn',.5,(1-penalty,-d*w,3,d)),
                             at20=ratios[19], at247=ratios[246], last=ratios[-1],
                             peak=max(ratios)))
    return rows


def allocation():
    rows, training = [], []
    cost = [0,6,8,9]
    for s in SEEDS:
        rng = random.Random(s+9000)
        a,b,c = rng.randint(1,9),rng.randint(-5,5),rng.randint(-5,5)
        x = rng.randint(1,100)*rng.choice([-1,1])
        for tariff, on in [('raw',40),('charged',80)]:
            weights = list(range(4)) if tariff == 'raw' else cost
            triples = [(i,j,k) for i in range(4) for j in range(4) for k in range(4)
                       if weights[i]+weights[j]+weights[k] == 3*weights[1]]
            for policy, levels in [('uniform',[1]*120),('pulse',[3]*on+[0]*(120-on)),
                                   ('other',[t for _ in range(40) for t in rng.choice(triples)])]:
                rng.shuffle(levels)
                total, charge = sum(levels),sum(cost[i] for i in levels)
                avg = Q(total,120)
                var = sum((i-avg)**2 for i in levels)/120
                obj = lambda i: a*i*i+b*i+c
                risk = Q(sum(obj(i) for i in levels),120)
                rows.append(dict(seed=s,tariff=tariff,policy=policy,a=a,b=b,c=c,
                                 n0=levels.count(0),n1=levels.count(1),n2=levels.count(2),
                                 n3=levels.count(3),raw=total,charge=charge,output=avg,
                                 threshold=levels.count(3),utility=Q(charge,1440),risk=risk,
                                 variance=var,slack=risk-obj(avg)))
        for t in [Q(1,2),Q(0),Q(1,4)]:
            end, calls = Q(x), 0
            for rate in (t,1-t):
                gradient = end
                calls += 1
                end -= rate*gradient
            training.append(dict(seed=s,start=x,first=t,second=1-t,calls=calls,terminal=end**2/2))
    return rows,training


def signs(reg, game):
    rows = []
    for task, contrasts in P['primary']['family'].items():
        for label in contrasts:
            a,b = label.split('-')
            def score(m,s):
                if task in ('clean','noisy'):
                    data = [r['loss'] for r in game if r['budget']=='calls' and
                            r['noise']==(0 if task=='clean' else .1) and
                            r['method']==m and r['seed']==s]
                else:
                    data = [r['loss'] for r in reg if r['task']==task and
                            r['method']==m and r['seed']==s]
                require(len(data)==3, label)
                return MEAN(data)
            xs,ys = [[score(m,s) for s in SEEDS] for m in (a,b)]
            delta = [x-y for x,y in zip(xs,ys)]
            w,l = sum(x<0 for x in delta),sum(x>0 for x in delta)
            n = w+l
            p = min(Q(1), Q(2*sum(math.comb(n,i) for i in range(min(w,l)+1)),2**n))
            rows.append(dict(task=task, contrast=label, mean_left=MEAN(xs),mean_right=MEAN(ys),
                             median_difference=statistics.median(delta),wins=w,losses=l,
                             ties=len(SEEDS)-n,p=p))
    highest = Q(0)
    for i,row in enumerate(sorted(rows,key=lambda r:r['p'])):
        highest = max(highest,min(Q(1),(len(rows)-i)*row['p']))
        row.update(holm=highest, verdict='unresolved' if highest>Q(1,20) else
                   ('win' if row['wins']>row['losses'] else 'loss'))
    return rows


def sensitivity():
    # Descriptive additions after reading the locked results. No further fitting.
    rows = []
    for s in SEEDS:
        for task in ('tracking','stationary'):
            data = sequence(s, task=='tracking')
            for cond in R['kappa']:
                for m in ('Pair','Cycle','Edge'):
                    rows.append(dict(task=task,kappa=cond,method=m,seed=s,scale=1,
                                     **fit(data,cond,m,1)))
    write('fixed_controls',rows)
    # Equalise slow and fast modal radii for fixed-step methods on the two slopes.
    lo,hi = .5,1/math.sqrt(3)
    for _ in range(60):
        t = (lo+hi)/2
        slow = .5*(1+math.sqrt(1-t*t/4))
        fast = .25+(t+math.sqrt(t*t-.25))**2
        if slow > fast:
            lo = t
        else:
            hi = t
    extra = []
    planes = G['cells_k_c_g_d']['mixed']
    for m,p in [('EG',2/math.sqrt(17)),('OGDA',(lo+hi)/4),('HGD',8/17)]:
        for sd in G['noise_sd']:
            for budget in G['budgets']:
                for s in SEEDS:
                    extra.append(dict(game='mixed',noise=sd,budget=budget,method=m,seed=s,
                                      setting=p,**play(stream(s,planes,sd),planes,budget,m,p)))
    write('mixed_controls',extra)


def main():
    reg, game = regression(),games()
    alloc, train = allocation()
    sensitivity()
    for name, rows in [('regression',reg),('games',game),('calibration',trials),
                       ('oscillator',oscillator()),('allocation',alloc),('training',train),
                       ('primary',signs(reg,game))]:
        write(name,rows)
        print(name,len(rows))


if __name__ == '__main__':
    main()

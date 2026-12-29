"""Deterministic final-query experiments. No third party imports or implicit tests."""
import cmath
from fractions import Fraction as F
from itertools import combinations
import json
import math
from pathlib import Path
from random import Random

HERE = Path(__file__).resolve().parent
PLAN = json.loads((HERE / "preregistration.json").read_text())
SEEDS = PLAN["seeds"]
ARMS = {k: d["arms"] for k, d in PLAN.items() if isinstance(d, dict)}
dot = math.sumprod


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def solve(A, b):
    rows = [list(row) + [v] for row, v in zip(A, b, strict=True)]
    for i in range(len(b)):
        j = max(range(i, len(b)), key=lambda j: abs(rows[j][i]))
        rows[i], rows[j] = rows[j], rows[i]
        piv = rows[i][i]
        require(abs(piv) > 1e-16, "singular fit")
        rows[i] = [x/piv for x in rows[i]]
        for j, r in enumerate(rows):
            if i != j:
                rows[j] = [x-r[i]*y for x, y in zip(r, rows[i])]
    return [r[-1] for r in rows]


def fit(X, y, penalty):
    cols = list(zip(*X))
    scale = [math.hypot(*col) or 1 for col in cols]
    Z = [[v/s for v in col] for col, s in zip(cols, scale)]
    A = [[dot(a, b)+penalty*(i == j) for i, a in enumerate(Z)] for j, b in enumerate(Z)]
    return [v/s for v, s in zip(solve(A, [dot(a, y) for a in Z]), scale)]


def softmax(score):
    z = max(score)
    w = [math.exp(s-z) for s in score]
    total = sum(w)
    return [x/total for x in w]


def roots(A, B):
    r = cmath.sqrt(A*A+4*B)
    return ((A+r)/2, (A-r)/2)


def add(out, family, key, task, metric, rows):
    names = ARMS[family]
    require(len(rows) == 16 and all(set(row) == set(names) for row in rows), "pairing")
    out.append(dict(family=family, cell=key, task=task, metric=metric,
                    scores={a: [str(row[a]) for row in rows] for a in names}))


def comparisons(cells):
    tests = []
    for i, c in enumerate(cells):
        for a, b in combinations(ARMS[c["family"]], 2):
            ds = [F(x)-F(y) for x, y in zip(c["scores"][a], c["scores"][b], strict=True)]
            u, v = sum(d > 0 for d in ds), sum(d < 0 for d in ds)
            n = u+v
            p = min(F(1), F(2*sum(math.comb(n, j) for j in range(min(u, v)+1)), 2**n))
            tests.append(dict(cell=i, a=a, b=b, wtl=[u, 16-n, v], differences=list(map(str, ds)),
                              delta=str(sum(ds)/16), p=str(p)))
    prev = F(0)
    for i, t in enumerate(sorted(tests, key=lambda t: F(t["p"]))):
        prev = min(F(1), max(prev, (len(tests)-i)*F(t["p"])))
        t["holm"] = str(prev)
    return tests


def frontier(points):
    # Maximise first coordinate. Minimise all resource coordinates.
    def better(x, y):
        return x != y and x[0] >= y[0] and all(a <= b for a, b in zip(x[1:], y[1:]))
    return [k for k, p in points.items() if not any(better(q, p) for q in points.values())]


FREQ = (1/8, 1/4, 3/8, 1/2, 3/4, 1)
POLES = [
    (.01,.08,.18,.32,.48,.6,.76,.86,.93,.97,.99,.998),
    (-.98,-.88,-.72,-.5,-.27,-.05,.12,.32,.55,.76,.93,.995),
    (-.75,-.4,-.1,.03,.25,.5,.68,.82,.90,.95,.98,.997)]


def coeff(name, h, grid=0):
    if name == "diagonal":
        return list(zip(POLES[grid][::2], POLES[grid][1::2]))
    b = h*{"weak": .025, "undamped": 0}.get(name, .25)
    pairs = []
    for f in FREQ:
        x = (f*h)**2
        if name == "one_sided":
            pairs.append((2-b-x, b-1))
        elif name == "forward":
            pairs.append((2-b, b-1-x))
        else:
            pairs.append(((2-x)/(1+b/2), (b/2-1)/(1+b/2)))
    return pairs


def recurrent(seq, pairs, diagonal):
    state = []
    for A, B in pairs:
        x = y = 0.
        if diagonal:
            for u in seq:
                x, y = A*x+u, B*y+u
        else:
            for u in seq:
                x, y = A*x+B*y+u, x
        state.extend((x, y))
    return state


def filters(name, h, n, grid=0):
    # Materialise linear responses for batched evaluation of the last token only.
    if name == "rotary":
        return [softmax([4*math.cos((d-offset)*f) for d in range(n)])
                for offset in (0, 5, 17) for f in (.025, .1, .41, 1.)]
    pairs = coeff(name, h, grid)
    state = recurrent([1.], pairs, name == "diagonal")
    hist = [state]
    for _ in range(n-1):
        z = []
        for i, (a, b) in enumerate(pairs):
            x, y = state[2*i:2*i+2]
            z.extend((a*x, b*y) if name == "diagonal" else (a*x+b*y, x))
        state = z
        hist.append(state)
    return list(zip(*hist))


def examples(r, n, count, kind):
    X, Y = [], []
    for _ in range(count):
        if kind == "phase":
            waves = [(r.uniform(.04, .14), r.random()*6.28), (r.uniform(.28,.55), r.random()*6.28),
                     (r.uniform(.74,1.1), r.random()*6.28)]
            def wave(t):
                return sum(math.cos(w*t+j) for w,j in waves)
            s = [wave(i)+r.gauss(0,.3) for i in range(n)]
            y = [wave(n+3)]
        elif kind == "last_write":
            s = [r.choice((-1.,1.)) if i == 0 or r.random() < .04 else 0. for i in range(n)]
            y = [next(u for u in reversed(s) if u)]
        else:
            s = [r.gauss(0,1) for i in range(n)]
            fast = slow = 0.
            for u in s:
                fast, slow = .6*fast+u, .97*slow+u
            y = [s[-6], s[-18], fast-.35*slow]
        X.append(s[::-1])
        Y.append([1 if v >= 0 else -1 for v in y])
    return X, list(zip(*Y))


def state_study(cells):
    plan = PLAN["state"]
    info = {}
    for n in plan["lengths"]:
        for kind, tasks in [("phase",["phase"]), ("last_write",["last_write"]),
                            ("noise",["offset5","offset17","tracking"])]:
            data = [examples(Random(100000*n+s), n, size, kind)
                    for s, size in [(991,160),(992,80)]+[(s,64) for s in SEEDS]]
            for h in plan["steps"]:
                key = f"{n}/{h}"
                row = info.setdefault(key, {})
                scores = {task: [{} for _ in SEEDS] for task in tasks}
                for arm in plan["arms"]:
                    best = {}
                    for g in range(3 if arm == "diagonal" else 1):
                        if arm == "rotary":
                            H = filters(arm,h,n)
                            Z = [[[dot(f,x) for f in H] for x in X] for X,_ in data]
                        else:
                            AB = coeff(arm,h,g)
                            Z = [[recurrent(x[::-1],AB,arm=="diagonal") for x in X] for X,_ in data]
                        for j, task in enumerate(tasks):
                            for penalty in (.000001,.001,.1):
                                w = fit(Z[0], data[0][1][j], penalty)
                                loss = sum((dot(x,w)-t)**2 for x,t in zip(Z[1], data[1][1][j]))
                                if task not in best or loss < best[task][0]:
                                    best[task] = loss, g, penalty, w, Z
                    for j, task in enumerate(tasks):
                        loss,g,penalty,w,Z = best[task]
                        for i, z in enumerate(Z[2:]):
                            y = data[i+2][1][j]
                            scores[task][i][arm] = F(sum((dot(x,w)>=0)==(t>0) for x,t in zip(z,y)), 64)
                        radius = None
                        if arm != "rotary":
                            AB = coeff(arm,h,g)
                            radius = max(abs(v) for p in AB for v in (p if arm=="diagonal" else roots(*p)))
                        peak = max(abs(t) for z in Z[2:] for x in z for t in x)
                        require(math.isfinite(peak+loss), "readout")
                        row.setdefault(task,{})[arm] = dict(grid=g, ridge=penalty,
                            radius=radius, peak_at_query=peak, weights=w)
                for task in tasks:
                    add(cells,"state",key,task,"accuracy",scores[task])
    return info


POINTS = ((1,1),(3,3),(4,3),(3,0),(0,2))
EDGES = [sorted((j for j in range(5) if j!=i),
                key=lambda j: math.dist(p, POINTS[j]))[:2] for i,p in enumerate(POINTS)]
UNION = [[j for j in range(5) if j in EDGES[i] or i in EDGES[j]] for i in range(5)]
DENSE = [softmax([-math.dist(p, q)**2/8 for q in POINTS[:i+1]]) for i,p in enumerate(POINTS)]


def spectrum():
    lo,hi = 0.,1.
    for _ in range(60):
        r = (lo+hi)/2
        if r*(r+1)**2 > 1:
            hi = r
        else:
            lo = r
    p, q = 3+r/2, math.sqrt(3*r*r+4*r)/2
    return p,q,q/math.sqrt(p),q/math.sqrt(p*(1-.5**2*p/4))


def routing_study(cells):
    p,q,c,s = spectrum()
    eta = {"calibrated":1.25*s, "continuous_only":1.01*c, "directed":0., "union":0.}
    depths = PLAN["routing"]["depths"]
    # Fixed positional softmax. Weights precomputed for every arm.
    costs = {a: (5 if a=="mean" else 25 if a=="dense" else
                 20+sum(map(len, UNION if a=="union" else EDGES))) for a in ARMS["routing"]}
    weights = {}
    for a,e in eta.items():
        graph = UNION if a=="union" else EDGES
        den = 1+.25*e
        weights[a] = [((2-.25*len(js))/den, (.25*e-1)/den, .25/den, js) for js in graph]
    rows = {(d,t):[] for d in depths for t in PLAN["routing"]["tasks"]}
    peaks = {a:0. for a in eta}
    for seed in SEEDS:
        r = Random(200000+seed)
        hits = {k:dict.fromkeys(ARMS["routing"],0) for k in rows}
        for _ in range(256):
            x = [r.gauss(0,1) for _ in range(5)]
            label = {"consensus":sum(x)>=0,"source":x[0]>=0}
            old = {a:x for a in eta}
            now = {a:x for a in eta}
            dense = x
            for d in range(1,65):
                dense = [dot(row,dense[:i+1]) for i,row in enumerate(DENSE)]
                for a,coefs in weights.items():
                    u,v = old[a],now[a]
                    old[a],now[a] = v, [A*v[i]+B*u[i]+C*sum(v[j] for j in js)
                                       for i,(A,B,C,js) in enumerate(coefs)]
                if d in depths:
                    pred = {a:v[-1] for a,v in now.items()}
                    pred.update(dense=dense[-1],mean=sum(x)/5)
                    for a in eta:
                        peaks[a] = max(peaks[a],max(map(abs,now[a])))
                    for t,y in label.items():
                        for a,z in pred.items():
                            hits[d,t][a] += ((z>=0)==y)
        for k,row in rows.items():
            row.append({a:F(v,256) for a,v in hits[k].items()})
    for (d,t),row in rows.items():
        add(cells,"routing",d,t,"accuracy",row)
        add(cells,"routing",d,t,"accuracy_per_op",
            [{a:v/(costs[a]*(1 if a=="mean" else d)) for a,v in z.items()} for z in row])
    return dict(real=p, imag=q, continuous=c, discrete=s, eta=eta, peaks=peaks, ops=costs,
                edges=EDGES, union=UNION)


def advance(x, prev, old, drive, e):
    return (2*x-(1-e/2)*prev-.16*old+drive)/(1+e/2)


def feedback(drives, lag, e, predict=False):
    states = [0.]*(lag+2)
    for t,u in enumerate(drives):
        stale = states[-lag-1]
        if predict:
            prev = states[-lag-2]
            for j in range(max(0,t-lag),t):
                stale,prev = advance(stale,prev,stale,drives[j],e),stale
        states.append(advance(states[-1],states[-2],stale,u,e))
    return states[lag+2:]


def feedback_study(cells):
    info = {}
    for lag in PLAN["feedback"]["lags"]:
        e = .16*lag+.1
        acc, err = [], []
        for seed in SEEDS:
            r = Random(300000+seed)
            drives = [r.gauss(0,.08)+.05*math.sin(.19*i) for i in range(512)]
            ref = feedback(drives,0,.1)[256:]
            hits, mse = {}, {}
            for a,d,h,p in [("stale",lag,.1,False), ("safe",lag,e,False),
                            ("predict",lag,.1,True), ("undamped",lag,0,False),
                            ("fresh_safe",0,e,False)]:
                vals = feedback(drives,d,h,p)[256:]
                hits[a] = F(sum((x>=0)==(y>=0) for x,y in zip(vals,ref)),256)
                mse[a] = -sum((F(x)-F(y))**2 for x,y in zip(vals,ref))/256
                require(a!="predict" or vals == ref,"checkpoint")
            acc.append(hits)
            err.append(mse)
        add(cells,"feedback",lag,"feedback","accuracy",acc)
        add(cells,"feedback",lag,"feedback","negative_mse",err)
        info[lag] = dict(eta=e, replay_updates=sum(min(t,lag) for t in range(512)))
    return info

# Four query heads. Two share an offset target. The others query a marker and a key.
RATES = (.25,.125,.0625,.03125)
ANGLES = (1., .1, .01, .001)
Z = tuple(cmath.exp(complex(-r, f)) for r in RATES[:2] for f in ANGLES)


def basis(rate, d):
    return [x for w in ANGLES for x in
            (math.exp(-rate*d)*math.cos(w*d), math.exp(-rate*d)*math.sin(w*d))]


def local_fit(rate, lag):
    return fit([basis(rate, d) for d in range(1,24)],
               [float(d==lag) for d in range(1,24)], .00001)


LOCAL = {k:[y*.5 for r in RATES[:2] for y in local_fit(r,k)] for k in (2,5)}


def local_state(values):
    # One complex pair per frequency and value. Advance once to the query site.
    rows = [[0j]*8 for _ in Z]
    for v in values:
        update_local(rows,v)
    return local_columns(rows)


def update_local(rows,v):
    for i,z in enumerate(Z):
        rows[i][v] += 1.
        rows[i] = [u*z for u in rows[i]]


def local_columns(rows):
    return [[a for row in rows for a in (row[v].real,row[v].imag)] for v in range(8)]


def tables(n, name, lag):
    out = []
    for j in range(4):
        rate = RATES[j] if name=="pure" or (name=="hybrid" and j<2) else 0.
        slope = 2.**(-2*(j+1)) if name=="bias" else 0.
        w = local_fit(rate,lag) if j < 2 else [0.]*6+[1.,0.]
        out.append([(14*dot(w,basis(rate,d)), -slope*d) for d in range(n,0,-1)])
    return out


def dense_query(pairs, target, tab, window):
    idx = [0]+list(range(len(pairs)-8,len(pairs))) if window else range(len(pairs))
    heads = []
    for j, t in enumerate(tab):
        scores = [t[i][0]*(j<2 or pairs[i][0]==(8 if j==2 else target))+t[i][1] for i in idx]
        votes = [0.]*8
        for i,w in zip(idx,softmax(scores)):
            votes[pairs[i][1]] += w
        heads.append(votes)
    return [x+y for x,y in zip(*heads[:2])], heads[2], heads[3]


def merge(left, right, size):
    # Flat key*8+value indices. Zero columns have implicit zero moments.
    # The left edge of the older half is the new origin.
    s, t = size, size*size
    for j,(a,b,c,d,e) in right.items():
        u,v,w,x,y = left.get(j,(0,0,0,0,0))
        left[j] = (u+a, v+b+s*a, w+c+2*s*b+t*a,
                   x+d+3*s*c+3*t*b+s*t*a, y+e+4*s*d+6*t*c+4*s*t*b+t*t*a)
    return left


def hierarchy(pairs, local=None):
    levels = []
    translations = 0
    peak = 0
    for pos,(k,v) in enumerate(pairs):
        if local is not None:
            update_local(local,v)
        cur = (pos,{8*k+v:(1,0,0,0,0)})
        j = 0
        while j < len(levels) and len(levels[j])==2:
            (start,left),(_,right) = levels[j]
            levels[j] = [cur]
            translations += len(right)
            cur = (start, merge(left,right,1<<j))
            j += 1
        if j == len(levels):
            levels.append([])
        levels[j].append(cur)
        peak = max(peak,sum(map(len,levels)))
    return [(s,1<<i,m) for i,layer in enumerate(levels) for s,m in layer],peak,translations


def evaluate_blocks(blocks, n, key):
    votes = [[0.]*8 for _ in range(5)]
    for start,size,mom in blocks:
        R = n-start
        require(2*(size-1) <= R, "unseparated block")
        for v in range(8):
            total = 0.
            for i, coeff in enumerate(mom.get(8*key+v,(0,)*5)):
                total += coeff/R**(i+1)
                votes[i][v] += total
    return votes


def inverse(pairs, key):
    values = [0.]*8
    for d,(k,v) in enumerate(reversed(pairs),1):
        if k==key:
            values[v] += 1/d
    return values


def top(x):
    return max(range(8),key=x.__getitem__)


def query(pairs, key, lag, dense):
    n = len(pairs)
    out,ops,slots = {},{},{}
    for name,tab in dense.items():
        window = name=="window_sink"
        out[name] = tuple(map(top,dense_query(pairs,key,tab,window)))
        m = 9 if window else n
        # Fixed positional tables. One product, bias, shift, exp, reduction,
        # normalisation and indexed accumulation. Sum costs m-1 additions.
        ops[name] = 4*(7*m-1)+8
        slots[name] = 2*m
    rows = [[0j]*8 for _ in Z]
    blocks,peak,translations = hierarchy(iter(pairs),rows)
    local = top([dot(col,LOCAL[lag]) for col in local_columns(rows)])
    local_ops = 8*n*(8*6+1)+8*31
    for start,size,_ in blocks:
        require(start+size<=n, "future")
    marker = evaluate_blocks(blocks,n,8)
    matched = evaluate_blocks(blocks,n,key)
    for p in (0,1,2,4):
        name = f"order{p}"
        out[name] = local,top(marker[p]),top(matched[p])
        # Precomputed binomial shifts. For degree i, i products and i+1 adds.
        ops[name] = local_ops + translations*(p+1)**2 + 16*len(blocks)*(2*p+2)
        slots[name] = 128+peak*(2+72*(p+1))
    out["direct"] = local,top(inverse(pairs,8)),top(inverse(pairs,key))
    ops["direct"] = local_ops + 2*sum(k in (8,key) for k,v in pairs)
    slots["direct"] = 128+2*n
    ring, last = [0]*5,[0]*9
    for i,(k,v) in enumerate(pairs):
        ring[i%5],last[k] = v,v
    out["table"] = ring[(n-lag)%5],last[8],last[key]
    slots["table"], ops["table"] = 14,0
    return out,ops,slots,peak,len(blocks)


def retrieval_study(cells):
    plan = PLAN["retrieval"]
    info = {}
    for length in plan["lengths"]:
        n = length-1
        tabs = {lag:{a:tables(n,a,lag) for a in plan["arms"][:5]} for lag in (2,5)}
        scores = {t:[] for t in plan["tasks"]}
        op_totals = dict.fromkeys(plan["arms"],0)
        for seed in SEEDS:
            r = Random(400000+seed+length*1000)
            hits = {t:dict.fromkeys(plan["arms"],0) for t in scores}
            for _ in range(128):
                pairs = [(8,r.randrange(8))]+[(r.randrange(8), r.randrange(8)) for _ in range(n-1)]
                lag = r.choice((2,5))
                key = r.choice(pairs[1:])[0]
                last = next(v for k,v in reversed(pairs) if k==key)
                gold = pairs[-lag][1], pairs[0][1], last
                pred,ops,slots,peak,count = query(pairs,key,lag,tabs[lag])
                require(pred["table"]==gold,"index")
                for a,(x,y,z) in pred.items():
                    op_totals[a] += ops[a]
                    hits["offset"][a] += x==gold[0]
                    hits["first"][a] += y==gold[1]
                    hits["joint"][a] += (x,y)==gold[:2]
                    hits["recall"][a] += z==gold[2]
            for t in hits:
                scores[t].append({a:F(h,128) for a,h in hits[t].items()})
        means = {a:F(x,128*16) for a,x in op_totals.items()}
        pareto = {}
        for task, rows in scores.items():
            add(cells,"retrieval",length,task,"accuracy",rows)
            points = {a:(sum(row[a] for row in rows)/16, slots[a], means[a]) for a in slots}
            pareto[task] = {"all":frontier(points),
                            "attention":frontier({a:p for a,p in points.items() if a!="table"})}
        info[length] = dict(peak_blocks=peak, final_blocks=count, slots=slots,
                            ops={a:str(x) for a,x in means.items()},pareto=pareto)
    return info

def schedule(T, cap=None):
    """Rows are stages, columns are batches. Release at downstream completion."""
    m,n = len(T), len(T[0])
    done = [[0]*n for _ in T]
    peaks = [0]*(m-1)
    released = [0]*(m-1)
    waits = 0
    for k in range(n):
        for i,row in enumerate(T):
            t = max(done[i-1][k] if i else 0, done[i][k-1] if k else 0)
            if i+1<m:
                # Shrink to two credits after a local long service.
                c = (2 if k and row[k-1]>=20 else 4) if cap=="adaptive" else (cap or n)
                if k>=c:
                    extra = max(0,done[i+1][k-c]-t)
                    waits += extra
                    t += extra
                while released[i]<k and done[i+1][released[i]]<=t:
                    released[i]+=1
                used = k+1-released[i]
                require(used<=c,"overflow")
                peaks[i] = max(peaks[i],used)
            done[i][k] = t+row[k]
    return dict(ticks=done[-1][-1],peak=peaks,blocked=waits)


def barrier(T):
    m,n = len(T),len(T[0])
    durations = [max(T[i][d-i] for i in range(m) if 0<=d-i<n) for d in range(m+n-1)]
    return sum(durations)


def rotating(m,q,a=3,b=19):
    return [[b if k%m==i else a for k in range(m*q)] for i in range(m)]


def experts(seed,m,n):
    # Four experts per stage, 32 tokens. A hot expert persists across batches.
    r = Random(500000+seed+m*1000)
    T = []
    for _ in range(m):
        row = []
        hot = r.randrange(4)
        burst = False
        for _ in range(n):
            if r.random()<.2:
                hot = r.randrange(4)
            burst = r.random()<(.65 if burst else .09)
            load = [0]*4
            for _ in range(32):
                load[hot if r.random()<(.65 if burst else .12) else r.randrange(4)] += 1
            row.append(4+max(load)+(24 if r.random()<.035 else 0))
        T.append(row)
    return T


def schedule_study(cells):
    plan = PLAN["schedule"]
    details = {}
    for m in plan["stages"]:
        q = plan["periods"]
        n=m*q
        T = rotating(m,q)
        B,W = barrier(T),schedule(T)["ticks"]
        bound = 16*((m-1)*q-m)
        require(B-W>=bound, "rotating")
        rows, records, sweep = [],[],[]
        for s in SEEDS:
            T = experts(s,m,n)
            b = barrier(T)
            free = schedule(T)
            adaptive = schedule(T,"adaptive")
            runs = [schedule(T,c) for c in range(1,n+1)]
            ticks = [r["ticks"] for r in runs]
            require(ticks[-1]==free["ticks"] and ticks[1]<=b and ticks==sorted(ticks,reverse=True),
                    "credit monotonicity")
            sweep.append(ticks)
            arms = {"free":free,"adaptive":adaptive,
                    **{f"credit{c}":runs[c-1] for c in (1,2,4,8)}}
            records.append(dict(barrier=b,runs=arms,credit_ticks=ticks))
            rows.append({"barrier":F(n,b), **{a:F(n,r["ticks"]) for a,r in arms.items()}})
        add(cells,"schedule",m,"experts","throughput",rows)
        tot = list(map(sum,zip(*sweep)))
        points = {c:(F(16*n,t),c*(m-1)) for c,t in enumerate(tot,1)}
        details[m] = dict(rotating=dict(barrier=B,free=W,gap=B-W,bound=bound,
                               credit=[schedule(rotating(m,q),c)["ticks"] for c in (1,2,4,8)]),
                          traces=records, total_ticks=tot, frontier=frontier(points))
    return details


def run():
    cells = []
    details = {}
    for k,fn in zip(("state","routing","feedback","retrieval","schedule"),
                    (state_study,routing_study,feedback_study,retrieval_study,schedule_study)):
        details[k] = fn(cells)
    tests = comparisons(cells)
    return dict(plan=PLAN, details=details, cells=cells, tests=tests)


if __name__ == "__main__":
    result = run()
    raw = json.dumps(result,sort_keys=True,allow_nan=False,separators=(",",":"))+"\n"
    (HERE / "results.json").write_text(raw)
    print("Paired seeds",len(SEEDS))
    print("Cells",len(result["cells"]))
    print("Holm family",len(result["tests"]))
    print("Rejected at 1/20",sum(F(t["holm"])<=F(1,20) for t in result["tests"]))

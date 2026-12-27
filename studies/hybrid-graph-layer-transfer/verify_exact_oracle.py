"""Independent checks of the emitted finite laws, certificates and paired analyses.
No imports from the training or simulation modules.
"""
import ast
import csv
import hashlib
import json
import math
import random
import sys
from collections import Counter, defaultdict
from fractions import Fraction as F
from functools import lru_cache
from itertools import combinations, product
from pathlib import Path

BASE = Path(__file__).resolve().parent
FROZEN = '2c8e04b25850266d2d766a775878e33ec3dda852b70900033f067b2d385e44f1'
Q = {'Z2':2, 'Z3':3, 'S3':6}


def check(ok, tag):
    if not ok:
        raise RuntimeError('verification failed: '+str(tag))


def read(root, table):
    with (root/(table+'.csv')).open(newline='') as f:
        return list(csv.DictReader(f))


def stream(*args):
    return random.Random('|'.join(str(a) for a in args))


@lru_cache(None)
def algebra(q):
    # S3 as the six affine maps on three points. Compose from left to right.
    affine = [(1,0),(-1,0),(-1,1),(1,1),(1,2),(-1,2)]
    if q == 6:
        op = [[affine.index((c*a, (c*b+d)%3)) for c,d in affine] for a,b in affine]
    else:
        op = [[(x+y)%q for y in range(q)] for x in range(q)]
    return op, [row.index(0) for row in op]


def paths(t, seeds):
    b = {(r['kernel'],int(r['L'])): r for r in t['boundary']}
    check(len(b)==265, 'boundary size')
    for k, expected in [('late',[1,1,F(1,2)]), ('funnel',[1,0,0]), ('permutation',[1,1,1])]:
        check([F(b[k,j]['alpha']) for j in (1,2,3)] == expected, k)
    for k, a in [('binary', F(4,5)), ('parser', F(9,10))]:
        for j in range(1,129):
            r = b[k,j]
            check(F(r['alpha']) == a**j and F(r['total_error']) == 1-a**j == 2*F(r['start0_to1']), k)
    check(F(b['binary',6]['alpha'])==F(4096,15625), 'binary')
    print('flip 1/10 L 6 TV 4096/15625 total error 11529/15625')
    print('horizon 3 permutation 1,1,1 funnel 1,0,0 late 1,1,1/2')
    print('independent parser error 1/20 binary drift at 6', b['parser',6]['start0_to1'])
    blocks = defaultdict(list)
    for r in t['trace']:
        blocks[int(r['seed']),r['group']].append(r)
    sq = {(int(r['seed']),r['group'],int(r['trial']),int(r['L'])):r for r in t['sequence']}
    check(len(sq)==len(t['sequence'])==len(seeds)*3*64*4, 'sequence size')
    check(len(blocks)==len(seeds)*3, 'blocks')
    for seed, name in product(seeds,Q):
        q = Q[name]
        op, inv = algebra(q)
        rows = blocks[seed,name]
        ref = sq[seed,name,0,1]
        p,r = F(ref['p1_given0']), F(ref['p1_given1'])
        d = r-p
        a = F(16,25)
        P = [[1-v,v] for v in (p,r)]
        K = [[a*(i==j)+(1-a)/q for j in range(q)] for i in range(q)]
        A = [[u*v for u in row for v in row2] for row in P for row2 in K]
        joint = max(sum(abs(x-y) for x,y in zip(h,l))/2 for h,l in combinations(A,2))
        check(len(rows)==128 and joint<1, 'joint')
        x = y = 0
        for j, row in enumerate(rows,1):
            c = int(row['command'])
            x = op[x][c]
            y = op[y][(c+1)%q if j==1 else c]
            free = p*(1-d**j)/(1-d)
            forced = free+(1-p)*d**(j-1)
            check(x == int(row['state']) != int(row['slipped']) == y and int(row['L'])==j, 'single slip')
            for key, expected in [('tv',a**j),('best_total_error',1-a**j),('correct_mass',a**j+(1-a**j)/q),
                ('token_alpha',abs(d)),('joint_alpha',joint),('free0',1-free),('free1',free),
                ('joint0',1-free),('joint1',free),('forced1',forced),('washout',abs(forced-free)),
                ('ceiling',abs(d)**(j-1))]:
                check(F(row[key])==expected,(key,j))
        source = stream(seed,name,'word')
        parser = stream(seed,name,'parser')
        coin = stream(seed,name,'latent')
        for trial in range(64):
            word = [source.randrange(q) for _ in range(128)]
            true = rigid = voted = latent = lm = faults = score = 0
            posterior = [1]+[0]*(q-1)
            for L,c in enumerate(word,1):
                if trial==0:
                    check(int(rows[L-1]['command'])==c,'trace input')
                true = op[true][c]
                nxt = int(not lm) if source.randrange(10) < 1+lm else lm
                score += (1000*nxt-int(P[lm][1]*1000))**2
                lm = nxt
                draw = coin.randrange(25*q*q)
                center = op[latent][c]
                # A row has a flat component of weight 9q and a spike of weight 16q^2.
                latent = next(i for i in range(q) if draw < 9*q*(i+1)+16*q*q*(i>=center))
                triple = [op[c][parser.randrange(1,q)] if parser.randrange(20)==0 else c for _ in range(3)]
                faults += triple[0] != c
                rigid = op[rigid][triple[0]]
                voted = op[voted][min(range(q),key=lambda i:-triple.count(i))]
                # Scatter posterior mass by right multiplication rather than inverse lookup.
                new = [0]*q
                for h in range(q):
                    likelihood = (19*(q-1))**triple.count(h)
                    for s, mass in enumerate(posterior):
                        new[op[s][h]] += likelihood*mass
                posterior = new
                if L in (1,6,32,128):
                    record = sq[seed,name,trial,L]
                    check(F(record['token_brier'])==F(score,10**6*L) and
                          F(record['p1_given0'])==p and F(record['p1_given1'])==r, 'lm')
                    expected = (true,true,latent,latent,rigid,voted,new.index(max(new)),faults)
                    check(tuple(int(record[k]) for k in ('truth','product','pure','series','rigid','vote',
                          'filter','first_faults'))==expected, 'sequence outcomes')
    print('sequence endpoints',len(sq),'prefix checks',len(t['trace']),'one-slip mismatches',len(t['trace']))
    print('language training 1024 transitions, 4 passes, hidden width 4, probability grid 1/1000')
    print('64 trials per cell, 3 extractions, Q = 4/5 I + 1/5 U, two passes give 16/25')


@lru_cache(None)
def structure(group, shape):
    n = int(shape[1])
    q = Q[group]
    op, inv = algebra(q)
    edges = list(combinations(range(n),2))
    if shape=='C6':
        edges = [uv for uv in edges if (uv[1]-uv[0]) in (1,n-1)]
    # Generate circuits by extending paths along edges.
    cycles = set()
    def extend(p):
        for a,b in edges:
            if p[-1] not in (a,b):
                continue
            v = b if a==p[-1] else a
            if v == p[0] and len(p)>2:
                cycles.add(min(p, p[:1]+p[1:][::-1])+(v,))
            elif v>p[0] and v not in p:
                extend(p+(v,))
    for v in range(n):
        extend((v,))
    # One bit per rooted assignment. Partition assignments by their exact set
    # of violated reports, then count without solving an optimization problem.
    labels = [[0]*q for _ in edges]
    vertices = [[0]*q for _ in range(n)]
    size = q**(n-1)
    for i, tail in enumerate(product(range(q),repeat=n-1)):
        potential = (0,)+tail
        for v,x in enumerate(potential):
            vertices[v][x] |= 1 << i
        for j,(u,v) in enumerate(edges):
            labels[j][op[inv[potential[u]]][potential[v]]] |= 1 << i
    return edges, sorted(cycles,key=lambda p:(len(p),p)), labels, vertices, (1<<size)-1


def graph_checks(rows):
    counts = Counter()
    op, inv = algebra(6)
    h = 0
    for s in (1,2,inv[1],inv[2]):
        h = op[h][s]
    check(h in (3,4), 'S3 order')
    print('S3 commutator index',h,'parity 0')
    check(F(19**2*2+19*3,19**2*2+2*19*3+2)==F(779,838), 'triangle')
    print('rejected triangle posterior 779/838 > 1/2')
    for r in rows:
        key = r['group'],r['shape']
        counts[r['mode']] += 1
        edges, cycles, masks, vertices, whole = structure(*key)
        q, n = Q[key[0]], len(vertices)
        op, inv = algebra(q)
        noisy = r['mode']=='noisy'
        lab = json.loads(r['labels'])
        C = json.loads(r['confidence_over20'])
        check(len(lab)==len(C)==len(edges) and all(c in (12,19) for c in C), 'reports')
        classes = [(whole,0,1)]
        for table,w,c in zip(masks,lab,C):
            sub = []
            for bits,d,mass in classes:
                if bits & table[w]:
                    sub.append((bits & table[w],d,mass*c*(q-1)))
                if bits & ~table[w]:
                    sub.append((bits & ~table[w],d+1,mass*(20-c)))
            classes = sub
        cost = min(d for bits,d,mass in classes)
        def violations(vec):
            return sum(op[vec[a]][w]!=vec[b] for (a,b),w in zip(edges,lab))
        check(cost==int(r['minimum'])==violations(json.loads(r['optimizer'])), 'optimality')
        def evaluate(p):
            x = 0
            support = set()
            check(p[0]==p[-1] and len(set(p[:-1]))==len(p)-1<=n, 'short walk')
            for a,b in zip(p,p[1:]):
                e = edges.index((min(a,b),max(a,b)))
                support.add(e)
                x = op[x][lab[e] if a<b else inv[lab[e]]]
            return x,support
        bad = {}
        for i,p in enumerate(cycles):
            x,s = evaluate(p)
            if x:
                bad[i] = s
        check(list(bad)==json.loads(r['bad']) and bool(bad)==bool(cost)==bool(int(r['audit_bad'])), 'audit')
        pot = json.loads(r['potential'])
        walk = json.loads(r['walk'])
        if cost:
            check(pot is None and evaluate(walk)[0]!=0, 'contradiction')
        else:
            check(not walk and pot[0]==0 and violations(pot)==0, 'satisfying')
        if key[1]=='C6' and r['mode']=='single':
            check(len(walk)==7,'ring')
            counts['tight_ring'] += 1
        used = set()
        greedy = []
        for i,s in bad.items():
            if not s & used:
                greedy.append(i)
                used |= s
        check(greedy==json.loads(r['greedy_ids']) and len(greedy)==int(r['greedy']), 'greedy')
        y = [(j,F(w)) for j,w in json.loads(r['weights'])]
        z = list(map(F,json.loads(r['cover'])))
        lp = F(r['lp'])
        check(len(z)==len(edges) and all(j in bad and w>0 for j,w in y) and min(z)>=0 and
              all(sum(w for j,w in y if e in bad[j])<=1 for e in range(len(z))) and
              all(sum(z[e] for e in s)>=1 for s in bad.values()) and
              sum(w for j,w in y)==lp==sum(z) and len(greedy)<=lp<=cost,'dual')
        if r['mode']=='odd':
            best = max(len(ss) for i in range(1,4) for ss in combinations(bad.values(),i)
                       if sum(map(len,ss))==len(set.union(*ss)))
            check((best,lp,cost)=={'K4':(1,2,2),'K5':(2,F(10,3),4)}[key[1]],'odd clique')
            check(all(w==F(1,n-2) for j,w in y) and len(y)==math.comb(n,3),'triangle weights')
        check(int(r['soft_bad'])==int(F(r['soft_score'])>=F(1,2)), 'threshold')
        if noisy:
            truth, pred = json.loads(r['truth']), json.loads(r['bp'])
            post = []
            for options in vertices:
                scores = [sum(mass*(bits & mask).bit_count() for bits,d,mass in classes) for mask in options]
                post.append(scores.index(max(scores)))
            check(post==json.loads(r['posterior']), 'posterior modes')
            for k,vec in [('bp_hits',pred),('posterior_hits',post),('hard_hits',pot)]:
                check(int(r[k])==(sum(a==b for a,b in zip(vec[1:],truth[1:])) if vec else 0),k)
            check(int(r['queries'])==n-1 and int(r['covered'])==(n-1 if pot else 0) and
                  F(r['fallback'])==(F(n-1,q) if cost else F(r['hard_hits'])), 'fallback')
    check(counts==Counter(consistent=576,single=576,random=576,noisy=768,odd=32,tight_ring=192),'graph cells')
    print('graph certificates',len(rows),dict(counts))
    print('K4 4 triangles weight 1/2 disjoint 1 LP 2 minimum 2')
    print('K5 10 triangles weight 1/3 disjoint 2 LP 10/3 minimum 4')
    print('graph budget 12 train and 6 test per clean generator, 8 noisy per cell, 6 rounds, 24 passes')
    print('confidence 3/5 or 19/20, 1/2 decision threshold')


@lru_cache(None)
def packed(k, task):
    r = 2**k
    rows = []
    for x in range(r):
        if task=='equality':
            rows.append(1<<x)
        else:
            rows.append(sum(1<<y for y in range(r) if bool(x & y)==(task=='fan_connectivity')))
    check(len(set(rows))==r,'distinct')
    return rows


def widths(rows):
    count = Counter()
    for record in rows:
        k, m = int(record['k']), int(record['M'])
        r, kind = 2**k,record['kind']
        table = packed(k,record['task'])
        check(int(record['transcripts'])==int(record['rows'])==r and int(record['pairs'])==r*r and
              int(record['bits'])==(m-1).bit_length(),'size')
        branches = json.loads(record['branches'])
        check(len(branches)==r and all(len(pair)==2 for pair in branches),'encoder')
        buckets = defaultdict(list)
        for x,pair in enumerate(branches):
            for j in pair:
                check(0<=j<m and (m<r or x==j),'message')
                buckets[j].append(x)
        loss = F(0)
        if kind=='private':
            # Pairwise distance between rows sharing each message, averaged
            # over the independent posterior draw of a possible sender.
            for xs in buckets.values():
                loss += F(sum((table[x]^table[y]).bit_count() for x,y in combinations(xs,2)),len(xs))
        else:
            check(all(a==b for a,b in branches),'point sender')
            for xs in buckets.values():
                xs = xs[::2]
                if len(xs)>1:
                    vote = sum(1<<j for j in range(r) if
                               2*sum((table[x]>>j)&1 for x in xs)>len(xs))
                    loss += sum((vote^table[x]).bit_count() for x in xs)
        check(loss/r**2==F(record['error'])==1-F(record['accuracy']) and
              (loss==0)==(r==m),'exhaustive error')
        if loss:
            x,y,msg,h,t = json.loads(record['failure'])
            xs = buckets[msg]
            correct = (table[x]>>y)&1
            check(x in xs and len(xs)==t and h==sum((table[j]>>y)&1 for j in xs) and
                  0<h<t and correct!=(2*h>t),'positive-error witness')
        count[kind,'below' if m<r else 'full'] += 1
    check(len(rows)==1200 and all(count[t,'below']==432 and count[t,'full']==144
          for t in ('deterministic','private')) and count['public_xor','below']==48,'width blocks')
    print('widths k=3,5,7, 1, half, one below, full, plus 3 public bits at k=7')
    print('bit training 256 examples 4 passes, 127 and 128 both cost 7 bits')
    print('subthreshold failures and full passes',dict(count))


def hash_checks(rows, seeds):
    actual = {(int(r['seed']),r['task'],r['case'],int(r['bits'])):r for r in rows}
    check(len(actual)==len(rows)==192,'stress cells')
    for seed in seeds:
        gen = stream(seed,'stress')
        totals = Counter()
        for _ in range(4096):
            gen.getrandbits(24)
            delta = gen.randrange(1,2**24)
            parity = [bin(gen.getrandbits(24)&delta).count('1')%2 for _ in range(10)]
            for j in range(10):
                gen.getrandbits(24)
            for b in (7,10):
                totals['unequal',b] += int(not any(parity[:b]))
            for mode in ('apart','one'):
                gen.getrandbits(24)
                gen.getrandbits(24)
                target = gen.randrange(24) if mode=='one' else None
                positions = gen.sample(range(24),10)
                for b in (7,10):
                    totals[mode,b] += mode=='one' and target not in positions[:b]
        for task in ('equality','disjointness','fan_connectivity'):
            for case in (('equal','unequal') if task=='equality' else ('apart','one')):
                for b in (7,10):
                    r = actual[seed,task,case,b]
                    theory = {'one':F(24-b,24),'unequal':F(1,2**b)}.get(case,F(0))
                    check(int(r['k'])==24 and int(r['trials'])==4096 and int(r['exact_errors'])==0 and
                          int(r['errors'])==totals[case,b] and F(r['rate'])==F(totals[case,b],4096) and
                          F(r['law'])==theory and F(r['delta'])==F(1,100 if b==7 else 1000),'coins')
    # Enumerate fair masks and nonzero differences on a smaller cube.
    check(all(sum((m&d).bit_count()%2 for m in range(128))==64 for d in range(1,128)), 'balance')
    for b in (7,10):
        delta = F(1,100 if b==7 else 1000)
        err = sum(int(actual[s,'equality','unequal',b]['errors']) for s in seeds)
        print('24 bits, 4096 per stratum per seed, public parity bits', b, 'mask bits',24*b,
              'law',F(1,2**b),'delta',delta,'pooled',F(err,65536),'meets target', F(err,65536)<=delta,
              'subset single-overlap law', F(24-b,24))


def avg(values):
    return F(sum(values),len(values))


def inference(t, spec):
    keys = [a for a,_ in spec['primary']]
    seeds = spec['seeds']
    pairs = {(int(r['seed']),r['comparison']):tuple(F(r[k]) for k in ('left','right','difference'))
             for r in t['pairs']}
    check(len(pairs)==len(t['pairs'])==176, 'paired family')
    for s in seeds:
        def get(table):
            return [r for r in t[table] if int(r['seed'])==s]
        sq,gs,ms,st = map(get,['sequence','graphs','interface','stress'])
        c = [r for r in gs if r['mode'] not in ('odd','noisy')]
        n = [r for r in gs if r['mode']=='noisy']
        check([len(x) for x in (sq,c,n,ms,st)]==[768,108,48,75,12], 'seed budget')
        def a(k):
            depth = '32' if k in ('filter','rigid','vote') else '128'
            return F(sum(r[k]==r['truth'] and r['L']==depth for r in sq),192)
        def consistency(k):
            return F(sum(int(r[k])==int(int(r['minimum'])!=0) for r in c),108)
        def rate(k):
            return sum(F(r[k]) for r in n)/192
        def interface(k):
            return avg([F(r['accuracy']) for r in ms if r['M']=='127' and r['kind']==k])
        def pair(name,x,y):
            check(pairs[s,name]==(x,y,x-y), name)
        pair('parallel_pure',a('product'),a('pure'))
        pair('parallel_series',a('product'),a('series'))
        pair('series_pure',a('series'),a('pure'))
        pair('filter_rigid',a('filter'),a('rigid'))
        pair('vote_rigid',a('vote'),a('rigid'))
        pair('audit_soft',consistency('audit_bad'),consistency('soft_bad'))
        pair('lp_greedy',avg([F(r['lp']) for r in c]),avg([F(r['greedy']) for r in c]))
        pair('soft_hard',rate('bp_hits'),rate('fallback'))
        pair('full_deterministic',1,interface('deterministic'))
        pair('full_private',1,interface('private'))
        pair('full_xor',1,1-next(F(r['rate']) for r in st if r['case']=='unequal' and r['bits']=='7'))
    byname = {r['comparison']:r for r in t['primary']}
    check(len(byname)==len(t['primary'])==len(keys)==11, 'tests')
    ps = []
    for key in keys:
        r = byname[key]
        ds = [pairs[s,key][2] for s in seeds]
        w, l = sum(x>0 for x in ds),sum(x<0 for x in ds)
        # Enumerate sign vectors directly, including a single empty vector under all ties.
        p = F(sum(abs(2*i.bit_count()-w-l)>=abs(w-l) for i in range(1<<(w+l))), 1<<(w+l))
        check((w,l,16-w-l,avg(ds),p)==(int(r['wins']),int(r['losses']),int(r['ties']),F(r['mean']),F(r['p'])),key)
        ps.append((p,key))
    ps.sort()
    for rank,(p,key) in enumerate(ps,1):
        adj = min(1,max(prob*(len(keys)-j) for j,(prob,_) in enumerate(ps[:rank])))
        r = byname[key]
        check(int(r['rank'])==rank and F(r['holm'])==adj and int(r['reject'])==int(adj<=F(1,20)),'Holm')
    print(len(seeds),'seeds',len(pairs),'pairs',len(ps),'tests, alpha 1/20, rejections',
          sum(int(r['reject']) for r in byname.values()))
    for r in t['primary']:
        print(*r.values())
    for r in t['summary']:
        check(F(r['numerator'])/int(r['denominator'])==F(r['value']),'ratio')
        print(*r.values())


def cross_check_summary(t):
    # Index directly from primitive rows. Reconstruct both numerator and
    # denominator so a changing coverage base cannot hide a score change.
    totals = defaultdict(lambda: [F(0),0])
    def put(section, cell, key, value, size=1):
        item = totals[section,cell,key]
        item[0] += value
        item[1] += size
    for r in t['sequence']:
        for group in ('all',r['group']):
            cell = group+'_'+r['L']
            for key in ('product','series','pure','filter','rigid','vote'):
                put('sequence',cell,key,int(r[key]==r['truth']))
            put('sequence',cell,'brier',F(r['token_brier']))
    for r in t['graphs']:
        for group in ('all',r['group']):
            if r['mode']=='noisy':
                for k in ('bp_hits','hard_hits','posterior_hits','covered','fallback'):
                    put('noisy',group,k,F(r[k]),int(r['queries']))
                put('noisy',group,'selective',int(r['hard_hits']),int(r['covered']))
            elif r['mode']!='odd':
                for k in ('audit_bad','greedy','soft_bad'):
                    put('clean',group,k,int(bool(int(r[k]))==bool(int(r['minimum']))))
                for k in ('greedy','lp','minimum'):
                    put('bound',group,k,F(r[k]))
                    put('tight',group,k,int(F(r[k])==int(r['minimum'])))
    for r in t['interface']:
        m = int(r['M'])
        scope = 'full' if m==int(r['rows']) else 'below'
        put('interface',scope,r['kind']+'_zero_error',int(F(r['error'])==0))
        if r['k']=='7' and (m==127 or (m==128 and r['kind']=='deterministic') or m==8):
            for group in ('all',r['task']):
                put('accuracy',group,r['kind']+r['M'],1-F(r['error']))
    for r in t['stress']:
        put('stress',r['task']+'_'+r['case'],r['bits'],int(r['errors']),int(r['trials']))
    for r in t['summary']:
        name = (r['section'],r['cell'],r['measure'])
        check(totals.pop(name)==[F(r['numerator']),int(r['denominator'])],name)
    check(not totals,'incomplete summary')


def interactive_example():
    # Supplementary exact protocol check, independent of the primary family.
    # Sender supplies a bit. Receiver returns a stopping bit. A stop means
    # disagreement (equality) or intersection (the other two predicates).
    for k in (3,5,7):
        for task in ('equality','disjointness','fan_connectivity'):
            out = packed(k,task)
            diagonal = set()
            leaves = {}
            for x,y in product(range(2**k),repeat=2):
                path = []
                for i in range(k):
                    u,v = (x>>i)&1,(y>>i)&1
                    stop = (u!=v) if task=='equality' else bool(u and v)
                    path.extend((u,int(stop)))
                    if stop:
                        break
                transcript = tuple(path)
                val = int(stop if task=='fan_connectivity' else not stop)
                check(val==(out[x]>>y)&1 and leaves.setdefault(transcript,val)==val,'interactive output')
                if y==(x if task=='equality' else 2**k-1-x):
                    diagonal.add(transcript)
            check(len(diagonal)==2**k<=len(leaves) and max(map(len,leaves))==2*k,'transcripts')
            print('supplemental interactive check',task,'k',k,'grid diagonal',len(diagonal),
                  'distinct transcripts',len(leaves),'max bits',2*k)


def verify(root=BASE):
    raw = (BASE/'PREREGISTRATION.json').read_bytes()
    check(hashlib.sha256(raw).hexdigest()==FROZEN and
          (BASE/'PREREGISTRATION.sha256').read_text()==FROZEN+'  PREREGISTRATION.json\n','digest')
    spec = json.loads(raw)
    print('protocol',FROZEN)
    for p in BASE.rglob('*.py'):
        check(not any(isinstance(n,ast.Assert) for n in ast.walk(ast.parse(p.read_text()))),'bare assertion')
    print('bare assertions 0')
    t = {k:read(root,k) for k in ('sequence','trace','boundary','graphs','stress','interface','pairs','primary','summary')}
    for k,rs in t.items():
        print(k,len(rs))
    paths(t,spec['seeds'])
    graph_checks(t['graphs'])
    widths(t['interface'])
    hash_checks(t['stress'],spec['seeds'])
    interactive_example()
    cross_check_summary(t)
    inference(t,spec)
    print('Exact checks passed.')


if __name__=='__main__':
    verify(Path(sys.argv[1]) if len(sys.argv)>1 else BASE)

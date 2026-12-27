"""A fitted token chain and three finite stochastic recurrences."""
import math
from fractions import Fraction as F
from common import Group, encode, require, rng, sigmoid


def token(x, stream):
    return x ^ (stream.randrange(10) < 1+x)


def fit(seed):
    stream = rng(seed, 'lm')
    x, data = 0, []
    for _ in range(1024):
        y = token(x, stream)
        data.append((x, y))
        x = y
    w, b, v = [[stream.uniform(-1, 1) for _ in range(4)] for _ in range(3)]
    bias = 0.0

    def forward(x):
        h = [math.tanh(a*x+c) for a, c in zip(w, b)]
        return h, sigmoid(bias+sum(a*t for a, t in zip(v, h)))

    for _ in range(4):
        for x, y in data:
            hidden, pred = forward(x)
            d = (y-pred)/20
            bias += d
            for i, h in enumerate(hidden):
                t = d*v[i]*(1-h*h)
                w[i] += t*x
                b[i] += t
                v[i] += d*h
    probs = [max(1, min(999, round(1000*forward(x)[1]))) for x in range(2)]
    return [[1000-p, p] for p in probs]


def kernels(g):
    # ReLU(onehot_s[i]+onehot_a[j]-1) selects the unique active row.
    # With one example per feature the exact smoothed categorical MLE is counts / row sum.
    q, S = g.q, g.states
    examples = [(s, a, g.mul[s][a]) for s in S for a in S]
    fitrows = [[[1]*q for _ in S] for _ in S]
    for s, a, y in examples:
        fitrows[a][s][y] += 4*q
    Q = [[1+4*q*(s == t) for t in S] for s in S]
    pure = [[[sum(fitrows[a][s][i]*Q[i][t] for i in S) for t in S] for s in S] for a in S]
    series = [[[sum(Q[s][i]*Q[g.mul[i][a]][t] for i in S) for t in S] for s in S] for a in S]
    den = (5*q)**2
    require(all(sum(row) == den for K in pure+series for row in K), 'transition mass')
    return pure, series, den


def push(x, P):
    return [sum(a*b for a, b in zip(x, col)) for col in zip(*P)]


def gap(x, y):
    return sum(abs(a-b) for a, b in zip(x, y))


def coeff(P, den):
    return F(max(gap(a, b) for a in P for b in P), 2*den)


def trace(seed, g, P, pure, series, den, word, rows):
    S = g.states
    start = [[int(i == j) for j in S] for i in (0, 1)]
    x, y = start
    u, v = start
    alpha = coeff(P, 1000)
    joint_alpha = max(coeff([[a*b for a in p for b in r] for p in P for r in K], 1000*den)
                      for K in pure+series)
    require(joint_alpha < 1 and all(coeff(K, den) == F(16, 25) for K in pure+series), 'mixing')
    free, joint = [1, 0], {(0, 0): 1}
    forced, state, slip = [1, 0], 0, 0
    norm = language = 1
    previous = F(1)
    for L, a in enumerate(word, 1):
        x, y = push(x, series[a]), push(y, series[a])
        u, v = push(u, pure[a]), push(v, pure[a])
        norm *= den
        tv = F(gap(x, y), 2*norm)
        best = F(sum(map(min, x, y)), norm)
        require(tv == F(16, 25)**L < previous and best == 1-tv and
                (x, y) == (u, v) and sum(x) == sum(y) == norm, 'loss or error floor')
        previous = tv
        new = {}
        for (i, h), mass in joint.items():
            for j, weight in enumerate(P[i]):
                target = j, g.mul[h][a]
                new[target] = new.get(target, 0)+mass*weight
        joint = new
        forced = [0, 1000] if L == 1 and state == 0 else push(forced, P)
        free = push(free, P)
        language *= 1000
        state = g.mul[state][a]
        slip = g.mul[slip][a if L > 1 else (a+1) % g.q]
        marginal = [sum(joint.get((i, h), 0) for h in S) for i in range(2)]
        wash = F(gap(forced, free), 2*language)
        require(marginal == free and sum(free) == language and state != slip and
                all(h == state for i, h in joint) and wash <= alpha**(L-1), 'guard or slip')
        require(F(x[state], norm) == tv+(1-tv)/g.q, 'wrong endpoint law')
        # All prefixes checked. Keep the entire trace, with exact values recoverable from exponents.
        rows.append(dict(seed=seed, group=g.name, L=L, command=a, state=state, slipped=slip,
                         token_alpha=alpha, joint_alpha=joint_alpha, tv=tv, best_total_error=best,
                         correct_mass=F(x[state], norm), free0=F(free[0], language),
                         joint0=F(marginal[0], language), free1=F(free[1], language),
                         joint1=F(marginal[1], language), forced1=F(forced[1], language),
                         washout=wash, ceiling=alpha**(L-1)))


def draw(row, number):
    for i, weight in enumerate(row):
        if number < weight:
            return i
        number -= weight
    raise ValueError('invalid draw')


def sequence(seed, spec, tables):
    P = fit(seed)
    for name in spec['groups']:
        g = Group(name)
        S, q = g.states, g.q
        pure, series, den = kernels(g)
        source, obs, coins = [rng(seed, name, tag) for tag in ('word', 'parser', 'latent')]
        likelihood = {}
        for trial in range(64):
            word = [source.randrange(q) for _ in range(max(spec['depths']))]
            if trial == 0:
                trace(seed, g, P, pure, series, den, word, tables['trace'])
            # The simulator holds the truth separately. A direct permutation product
            # on the points supplies an independent target for S3.
            target = tuple(range(3)) if q == 6 else 0
            if q == 6:
                import itertools
                perms = list(itertools.permutations(range(3)))
            lm = score = rigid = vote = product = soft = serial = faults = 0
            law = [1]+[0]*(q-1)
            for L, a in enumerate(word, 1):
                if q == 6:
                    target = tuple(perms[a][i] for i in target)
                    truth = perms.index(target)
                else:
                    truth = target = (target+a) % q
                next_lm = token(lm, source)
                score += (1000*next_lm-P[lm][1])**2
                lm = next_lm
                number = coins.randrange(den)
                soft = draw(pure[a][soft], number)
                serial = draw(series[a][serial], number)
                product = g.mul[product][a]
                require(product == truth, 'clean drift')
                triple = tuple(g.wrong(a, obs) if obs.randrange(20) == 0 else a for _ in range(3))
                faults += triple[0] != a
                rigid = g.mul[rigid][triple[0]]
                vote = g.mul[vote][max(S, key=triple.count)]
                if triple not in likelihood:
                    likelihood[triple] = [(19*(q-1))**triple.count(j) for j in S]
                like = likelihood[triple]
                law = [sum(mass*like[g.rel[i][t]] for i, mass in enumerate(law)) for t in S]
                if L in spec['depths']:
                    tables['sequence'].append(dict(seed=seed, group=name, trial=trial, L=L,
                        truth=truth, pure=soft, series=serial, product=product, rigid=rigid,
                        vote=vote, filter=max(S, key=law.__getitem__), first_faults=faults,
                        p1_given0=F(P[0][1], 1000), p1_given1=F(P[1][1], 1000),
                        token_brier=F(score, L*10**6)))


def boundaries(tables):
    for name, mat, d in [('permutation', [[0,1,0],[0,0,1],[1,0,0]], 1),
                          ('funnel', [[1,0,0],[1,0,0],[0,1,0]], 1),
                          ('late', [[0,2,0],[0,0,2],[1,1,0]], 2),
                          ('binary', [[9,1],[1,9]], 10), ('parser', [[19,1],[1,19]], 20)]:
        n = len(mat)
        M = [[int(i == j) for j in range(n)] for i in range(n)]
        for L in range(1, (128 if n == 2 else 3)+1):
            M = [push(row, mat) for row in M]
            a = coeff(M, d**L)
            if n == 2:
                require(a == F(d-2, d)**L and F(M[0][1], d**L) == (1-a)/2, 'binary drift')
            tables['boundary'].append(dict(kernel=name, n=n, horizon=n*(n-1)//2, L=L, alpha=a,
                                            total_error=1-a, start0_to1=F(M[0][1], d**L)))

"""Fresh counterfactual test pairs. Sweeps are descriptive and never change the fitted study."""
from collections import Counter
from fractions import Fraction as F
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from study import (ROOT, calibration, calibrate, directions, dump, infer, marker, registration,
                   require, sample, sign, stream, twin)

NOISE = (F(0), F(1,10), F(1,4), F(1,2))
PREVALENCE = (F(1,10), F(1,2), F(9,10))
THRESHOLDS = (F(0), F(1,10), F(1,4), F(1,2), F(3,4), F(9,10), F(1))
CONTEXTS = ('marked', 'mixed', 'neutral', 'reversed')


def corrupted_tables(seed, val):
    r = stream(seed, 'stress/calibration-errors')
    draws = [r.random() for _ in val]
    return {rate:calibrate(val, [d < rate for d in draws]) for rate in NOISE}


def observations(seeds):
    weights = json.loads((ROOT/'weights.json').read_text())
    for seed in seeds:
        r = stream(seed, 'stress/packets')
        flips = stream(seed, 'stress/outcome-errors')
        dirs = directions(seed)
        frozen = tuple(weights[str(seed)]['dual'])
        tables = corrupted_tables(seed, calibration(seed))
        require(tables[0] == frozen[8:], 'calibration replay')
        for j in range(144):
            s = sample(r, dirs, 'composition', 4+j%9, marker(r, True))
            t = twin(r, s, False)
            o = infer('dual', frozen, s.packet, 'arithmetic')
            require(o.route.valid and o.route.bound, 'unbound stress packet')
            dense = sign(o.fallback)
            graph = dense * o.route.value
            for item in (s,t):
                yield j, item, flips.random(), dense, graph, tables


def counts(seeds):
    # Aggregate before sweeping thresholds. Answer errors include accidental successes.
    freq = Counter()
    for j, item, noise, dense, graph, tables in observations(seeds):
        cue = item.packet.marker
        markers = dict(marked=cue, mixed=cue if j%2 else 0, neutral=0, reversed=-cue)
        for context, code in markers.items():
            settings = [(eta,F(0)) for eta in NOISE]
            if context == 'mixed':
                settings.extend((F(0), rate) for rate in NOISE[1:])
            for eta, label_noise in settings:
                p = F(tables[eta][code+3]).limit_denominator(450)
                y = -item.y if noise < label_noise else item.y
                freq[context,eta,label_noise,item.relevant,p,dense!=y,graph!=y] += 1
    grouped = {}
    for (context,eta,label_noise,rel,p,ed,eg),n in freq.items():
        for tau in THRESHOLDS:
            k = context,eta,label_noise,tau
            c = grouped.setdefault(k,{False:Counter(), True:Counter()})[rel]
            write = p >= tau
            c.update(n=n, routed=n*write, wrong=n*(eg if write else ed),
                     dense=n*ed, graph=n*eg)
    return grouped


def run():
    seeds = registration()['seeds']
    rows = []
    for (context,eta,noise,tau), pop in sorted(counts(seeds).items()):
        yes, no = pop[True],pop[False]
        n = yes['n']
        require(n == no['n'] == len(seeds)*144, 'stress size')
        alpha, beta = F(no['routed'],n), 1-F(yes['routed'],n)
        if context == 'neutral':
            require(alpha+beta==1, 'zero-signal violation')
        for delta in PREVALENCE:
            def err(key):
                return ((1-delta)*yes[key] + delta*no[key])/n
            switch = delta*alpha+(1-delta)*beta
            if context == 'neutral':
                require(switch >= min(delta,1-delta), 'routing ceiling')
            risks = dict(alpha=alpha, beta=beta, switch_error=switch,
                         dual_error=err('wrong'), dense_error=err('dense'),
                         valid_error=err('graph'))
            rows.append(dict(context=context, calibration_noise=str(eta), outcome_noise=str(noise),
                             prevalence=str(delta), tau=str(tau), prior_adjusted=delta==tau,
                             **{k:str(v) for k,v in risks.items()}))
    dump('stress.json',dict(per_class=144*len(seeds), rows=rows))
    print(len(rows),'stress cells with exact reweighted risks')


if __name__ == '__main__':
    run()

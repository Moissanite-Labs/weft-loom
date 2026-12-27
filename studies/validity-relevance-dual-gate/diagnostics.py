"""Descriptive checks added after primary scoring. No tests or threshold selection."""
from collections import Counter
from fractions import Fraction as F
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from study import (ROOT, dump, infer, pretrain, registration, require,
                   sign, suites, unit)
from stress import counts


def interval(pop):
    # For decoy prevalence x, require (1-x)A + xB > 0 for BOTH baseline advantages.
    lower, upper = F(0), F(1)
    left_open, right_open = False, False
    for arm in ('dense', 'graph'):
        a, b = (F(pop[k][arm]-pop[k]['wrong'],pop[k]['n']) for k in (True, False))
        if a <= 0 and b <= 0:
            return 'empty'
        if a <= 0:
            left_open = True
            lower = max(lower, a/(a-b))
        if b <= 0:
            right_open = True
            upper = min(upper, a/(a-b))
    if lower >= upper:
        return 'empty'
    return ('(' if left_open else '[') + f'{lower}, {upper}' + (')' if right_open else ']')


def run():
    seeds = registration()['seeds']
    weights = json.loads((ROOT/'weights.json').read_text())
    exposure, ties = {}, {}
    for seed in seeds:
        training = suites(seed, True)
        test = suites(seed)
        rows = training['B'] + training['C'] + training['D12'] + training['D3']
        # The last group repeats 64 query observations, exactly as in the joint loss.
        fitted = unit([sum(s.bit*s.packet.x[i] for s in rows) for i in range(4)])
        original = tuple(weights[str(seed)]['dual'])
        require(original[:8] == pretrain(training), 'pretraining replay')
        alt = fitted + original[4:]
        exposure[seed] = {g:sum(sign(infer('dual',alt,s.packet,'arithmetic').score)==s.y
                                for s in group) for g,group in test.items()}
        c = Counter()
        for s,t in zip(test['C'][:32],test['D3'][:32],strict=True):
            for arm in ('dense','valid','dual','soft','joint'):
                w = tuple(weights[str(seed)][arm])
                p = sign(infer(arm,w,s.packet,'arithmetic').score)
                c[arm] += (p==s.y)+(p==t.y)
                c[arm+'_conflict'] += int(s.y!=t.y)*((p==s.y)+(p==t.y))
        ties[seed] = dict(c)
    windows = {context:interval(pop) for (context,eta,noise,tau),pop in counts(seeds).items()
               if eta==noise==0 and tau==F(1,2)}
    dump('diagnostics.json', dict(exposure=exposure, twin_hits=ties, prevalence=windows))
    print('Descriptive checks',windows)


if __name__ == '__main__':
    run()

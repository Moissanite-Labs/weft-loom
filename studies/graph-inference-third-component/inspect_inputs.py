"""Counterfactual checks of the strings and typed records. No model fitting."""
import json
import runpy
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent
m = runpy.run_path(str(ROOT/'run_experiments.py'))


def require(cond,msg):
    if not cond:
        raise ValueError(msg)


def boundaries(text,table):
    lengths = {i:1 for i in m['CODE'].values()}
    ids = [m['CODE'][c] for c in text]
    for j,(a,b) in enumerate(table):
        symbol = m['START']+j
        lengths[symbol] = lengths[a]+lengths[b]
        ids,_ = m['replace'](ids,(a,b),symbol)
    cuts = set()
    k = 0
    for idx in ids:
        k += lengths[idx]
        cuts.add(len(text[:k].replace(' ','')))
    return cuts-{0}


def observations():
    totals = Counter()
    for rec in json.loads((ROOT/'results.json').read_text())['records']:
        tab = rec['bank']['merges']
        for task in m['TASKS']:
            test,_ = m['generate'](task,2,rec['seed'],96)
            for split,count in [(0,64),(1,96)]:
                train,_ = m['generate'](task,split,rec['seed'],count)
                require(set(train).isdisjoint(test),'ID overlaps held-out text')
            for s in test:
                if task=='T1':
                    compact = s.replace(' ','')
                    rename = compact.translate(str.maketrans({compact[0]:'a',compact[4]:'b'}))
                    raw,clean,new = [m['Workspace'](True,True,True,False).run(task,x)
                                     for x in (s,compact,rename)]
                    for other in (clean,new):
                        require(raw.interned==other.interned and raw.ids==other.ids and
                                (raw.msg==other.msg).all(),'renaming changed quotient')
                    totals['quotient_unchanged'] += 1
                    totals['space_changes_cut_set'] += boundaries(s,tab)!=boundaries(compact,tab)
                    totals['rename_changes_cut_set'] += boundaries(compact,tab)!=boundaries(rename,tab)
                    totals['distinct_nodes'] += len(raw.ids)
                elif task=='T2':
                    cycles = s.split(';')
                    require(sorted(map(len,cycles))==[3,3,3,5],'cycle lengths')
                    require(sum(row.count('-')%2 for row in cycles) in (0,2),'frustration count')
                elif task.startswith('T3'):
                    table,query = s.split('?')
                    nxt = dict(table.split(';'))
                    require(len(nxt)==(12 if task.endswith('2') else 24),'record count')
                    require(nxt[nxt[nxt[query]]] in '01','depth')
                else:
                    records,q = s.split('?')
                    score = sum((1 if r[-1]=='1' else -1)*sum(1 if a==b else -1 for a,b in zip(r[:-1],q,strict=True))
                                for r in records.split(';'))
                    totals['zero_clean_margin'] += score==0
                    totals['absolute_clean_margin'] += abs(score)
            if task=='T2':
                def signature(s):
                    cycles = s.split(';')
                    return tuple(sum(k<len(c) and c[k]=='-' for c in cycles) for k in range(5))
                def odd(s):
                    return any(c.count('-')%2 for c in s.split(';'))
                require(Counter(signature(s) for s in test if odd(s))==
                        Counter(signature(s) for s in test if not odd(s)),'column imbalance')
                totals['matched_signed_pairs'] += len(test)//2
    return dict(sorted(totals.items()))


if __name__=='__main__':
    print(json.dumps(observations(),sort_keys=True,indent=2))

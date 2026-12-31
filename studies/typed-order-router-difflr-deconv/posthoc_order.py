"""CPU sensitivity analysis of frozen routers. Never used in primary scoring."""
from pathlib import Path
import sys

import numpy as np

ROOT=Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT))
from analysis import seal,load_runs,write_json
import streams as st


def main():
    plan,digest=seal()
    data=load_runs(ROOT/'results')
    out=dict(prereg_sha256=digest,scope='post hoc. Same held-out rows. Fixed centroids. No retraining.',
             interventions='DAG reordered as paired copy. Each group swaps only port order with partner. Original payloads retained for group products.',
             rows=[])
    n=plan['streams']['test_per_class_per_length']
    for receipt in data['router']:
        seed=receipt['seed']
        centers=np.array(receipt['centers'])
        for l in plan['streams']['test_lengths']:
            rng=np.random.default_rng(seed+1000*l)
            positive=rng.permutation(n)<n//2
            full,alt=[],[]
            for i in range(n):
                rows=st.paired(rng,l,positive[i])
                full.extend(st.features(row) for row in rows)
                if st.graph(rows[1])!=st.graph(rows[0]):
                    raise ValueError('Changed DAG answer')
                alt.append(full[-4])
                for a,b in [(2,3),(3,2)]:
                    swapped=[(u,v,c,w) for (u,v,_,_),(_,_,c,w) in zip(rows[b],rows[a])]
                    if st.solve(swapped,a)!=st.solve(rows[a],a):
                        raise ValueError('Changed product')
                    alt.append(st.features(swapped))
            z=np.array(full)
            labels=np.tile(np.arange(4),n)
            changed=np.tile(np.arange(1,4),n)
            route=st.nearest(z,centers)
            cm=np.bincount(4*labels+route,minlength=16).reshape(4,4)
            if cm.tolist()!=receipt['lengths'][str(l)]['typed_confusion']:
                raise ValueError('Replay mismatch')
            counts={}
            for name,cols in [('primary',slice(0,4)),('extra',slice(4,9)),('join_reverse',slice(1,3))]:
                counts[name]=int((st.nearest(z[:,cols],centers[:,cols])==labels).sum())
            counts['changed_by_class']=(st.nearest(np.array(alt),centers)==changed).reshape(n,3).sum(0).tolist()
            out['rows'].append(dict(L=l,seed=seed,n=n,**counts))
            print(seed,l,counts,flush=True)
    write_json(ROOT/'results/posthoc_order_audit.json',out)


if __name__=='__main__':
    main()

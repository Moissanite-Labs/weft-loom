"""Replace one mathematical expression in memory. Require exactly one named failure."""
import argparse
from concurrent.futures import ProcessPoolExecutor
import json
from pathlib import Path
import sys

SOURCE = Path(__file__).with_name('verify_operators.py').read_text()
BASE = dict(graph=60,dynamics=63,cycles=66,order=3,schedule=552,partial=65,memory=50,symmetry=125)
# group, first failed certificate, original, substitution
TESTS = [
    ('partial','mixed floor','2111-8*m','2095-8*m'),
    ('partial','mixed floor','704+15*m','704+14*m'),
    ('partial','mixed floor','62712-8*m','62712-16*m'),
    ('graph','wedge rank','x[i]*y[j] - x[j]*y[i]','x[i]*y[j] - x[i]*y[j]'),
    ('graph','wrapped sign','(i+s) % d','(i-s) % d'),
    ('graph','wedge rank','d*len(h)','d*len(shifts)'),
    ('graph','wedge rank','d//2 in h','False'),
    ('graph','lie support','gcd(d, *shifts)','1'),
    ('graph','lie support','todo = list(edges)','todo = []'),
    ('graph','skew bracket','(f, -1)','(f, 1)'),
    ('graph','connectivity','(g == 1)','(g != 1)'),
    ('dynamics','drift','e = [a+step*u','e = [a+2*step*u'),
    ('dynamics','drift','step**2*dot','step*dot'),
    ('cycles','cycle solve','1-low[-1]*a','1+low[-1]*a'),
    ('cycles','cycle solve','r[-1]+dot','r[-1]-dot'),
    ('cycles','cycle solve','a[i]-last*b[i]','a[i]+last*b[i]'),
    ('dynamics','kernel','dot(row,[1]*5)','dot(row,[1,0,0,0,0])'),
    ('dynamics','midpoint','q = cayley(b, step)','q = cayley(b, -step)'),
    ('dynamics','orthogonal','q = cayley(b, step)','q = add(identity(d),b,step)'),
    ('cycles','cycle solve','w[0]-w[1]','w[0]+w[1]'),
    ('cycles','cycle solve','dot([x[i],-y[i]]','dot([-x[i],y[i]]'),
    ('cycles','cycle solve','v = bordered(w,u,step)','v = bordered(w,u,-step)'),
    ('cycles','split','split = mul(cayley(left,1),cayley(right,1))','split = cayley(add(left,right),1)'),
    ('order','order','i[1::-1]+[i[2]]','i'),
    ('order','order','mul(transpose(u),transpose(v))','mul(transpose(v),transpose(u))'),
    ('order','rotation','ring([1,0,0]),2','ring([-1,0,0]),2'),
    ('order','tied','p = ring([1]*5)','p = ring([0]*5)'),
    ('schedule','ledger','min(k,tail)','k'),
    ('schedule','ledger','groups + nodes + batch*cold','groups + batch*cold'),
    ('schedule','ledger','batch*cold\n    fixed','groups*cold\n    fixed'),
    ('schedule','ledger','(1<<j)-1','(1<<j)'),
    ('schedule','ledger','3*rounds+nexts','4*rounds+nexts'),
    ('schedule','ledger','10*rounds+nexts','10*rounds'),
    ('schedule','ledger','ceildiv(batch,width)','batch//width'),
    ('schedule','roof','(2,12,6,2,1)','(2,12,7,2,1)'),
    ('schedule','roof','(n+d-1)//d','n//d'),
    ('schedule','roof','return row(x)','return row(max(0,x-1))'),
    ('schedule','threshold','rows[k][0],k','rows[k][0],-k'),
    ('schedule','capacity','854*60','854*61'),
    ('memory','normal','identity(len(ht)),lam','identity(len(ht)),lam+1'),
    ('memory','dual','identity(3),lam),y','identity(3),lam+1),y'),
    ('memory','shrinkage','hat = mul(h,ridge(h,identity(3),lam))','hat = identity(3)'),
    ('memory','prototype','[[1],[2]],[[1],[1]]','[[1],[1]],[[1],[1]]'),
    ('symmetry','equivariance','2*x[i]-x[i-1]','(2+i)*x[i]-x[i-1]'),
    ('symmetry','feature defect','[1,0,-1],[2,1,0]','[1,1,1],[2,2,2]'),
    ('symmetry','readout defect','dot(u,u)+10','dot(u,u)+1'),
]


def evaluate(source):
    namespace = {'__name__':'subject'}
    exec(compile(source,'subject','exec'),namespace)
    return namespace['evaluate'](1)


def attempt(test):
    group,label,before,after = test
    if SOURCE.count(before) != 1 or before == after:
        return 'invalid site'
    try:
        result = evaluate(SOURCE.replace(before,after))
    except Exception as exc:
        return 'exception '+type(exc).__name__
    if result == BASE:
        return 'survived'
    if result == {**BASE,group:label}:
        return 'killed'
    return 'unexpected '+str({k:v for k,v in result.items() if v != BASE.get(k)})


if __name__ == '__main__':
    parser = argparse.ArgumentParser(allow_abbrev=False)
    parser.add_argument('--jobs',choices=list('1234'),default='1')
    jobs = int(parser.parse_args().jobs)
    if evaluate(SOURCE) != BASE or len(set(TESTS)) != len(TESTS):
        sys.exit('invalid control')
    if jobs == 1:
        outcomes = list(map(attempt,TESTS))
    else:
        with ProcessPoolExecutor(max_workers=jobs) as pool:
            outcomes = list(pool.map(attempt,TESTS))
    faults = {str(i+1):s for i,s in enumerate(outcomes) if s != 'killed'}
    survivors = outcomes.count('survived')
    by_group = {g:sum(t[0]==g and s=='killed' for t,s in zip(TESTS,outcomes)) for g in BASE}
    print(json.dumps(dict(total=len(TESTS),killed=sum(by_group.values()),groups=by_group,
                          survivors=survivors,misattributed=len(faults)-survivors,
                          faults=faults),sort_keys=True))
    sys.exit(int(bool(faults)))

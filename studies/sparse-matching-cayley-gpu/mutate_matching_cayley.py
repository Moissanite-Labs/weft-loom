"""Each mutation changes the implementation in memory and predicts its first failed invariant."""
import argparse
import concurrent.futures
import json
from pathlib import Path

CASES = [
    ("graphs","min(s % d, -s % d)","s % d","canonical"),
    ("graphs","if s % d}","if True}","canonical"),
    ("graphs","2 + m % 2","3","pass_count"),
    ("graphs","1 if m == 2 else 2","2 if m == 2 else 2","pass_count"),
    ("graphs","range(1 if m == 2 else m)","range(1 if m == 2 else m-1)","matching"),
    ("graphs","else i % 2","else 0","matching"),
    ("graphs","(r+(i+1)*s) % d","(r+i*s) % d","matching"),
    ("graphs","out[i,l] += x*y","out[i,l] -= x*y","bracket_sign"),
    ("graphs","out[k,j] -= x*y","out[k,j] += x*y","bracket_sign"),
    ("graphs","for f in q:","for f in q[:1]:","square_cancellation"),
    ("graphs","stack = sorted(edges)","stack = []","closure"),
    ("graphs","stack.append(target)","stack.clear()","closure"),
    ("graphs","part = parts[a] | parts[b]","part = parts[a]","cosets"),
    ("graphs","for r in range(g):","for r in range(1):","partition"),
    ("algebra","(1-a*a)/(1+a*a)","(1+a*a)/(1+a*a)","turn"),
    ("algebra","2*a/(1+a*a)","a/(1+a*a)","turn"),
    ("algebra","c*p-s*q","c*p+s*q","mid_u"),
    ("algebra","s*p+c*q","s*p-c*q","zero"),
    ("algebra","c*r+s*t","c*r-s*t","grad_u"),
    ("algebra","c*t-s*r","c*t+s*r","grad_v"),
    ("algebra","2*(t*p-r*q)","t*p-r*q","midpoint_counterexample"),
    ("algebra","2*(t*p-r*q)","2*(-t*p-r*q)","grad_a"),
    ("algebra","2*(t*p-r*q)/(1+a*a)","2*(t*p-r*q)/(1+a**4)","grad_a"),
    ("algebra","dh = 2*a*da","dh = a*da","grad_a"),
    ("algebra","-u*dh"," +u*dh","grad_a"),
    ("algebra","-v*dh"," +v*dh","grad_a"),
    ("algebra","-2*a*dq","-a*dq","grad_v"),
    ("algebra","2*a*dp","a*dp","grad_u"),
    ("algebra","rotate(z[i],z[j],-a)","rotate(z[i],z[j],a)","reverse"),
    ("algebra","reversed(range(len(ops)))","range(len(ops))","reverse"),
    ("algebra","work += ga*da[k]","work -= ga*da[k]","vjp"),
    ("algebra","value *= a[i][i]","value *= -a[i][i]","determinant"),
    ("representations","if n==5 or sign(p)==1","if sign(p)==1","order"),
    ("representations","signs[p]*(i+1)","i+1","special"),
    ("representations","signs[p]*(i+1)","signs[p]*(1+int(i>0))","injective"),
    ("representations","mat[abs(i)-1]","mat[abs(i)%n]","homomorphism"),
    ("representations","1 if i>0 else -1","1 if i>0 else 1","homomorphism"),
    ("representations","(v*v+w)//2-1-v","(v*v+w)//2-v","character_gram"),
    ("representations","(v*v-w)//2","(v*v+w)//2","character_gram"),
    ("representations","sg*sym,alt","sym,alt","character_gram"),
    ("representations","fixed-1-sym","fixed-sym","character_gram"),
    ("representations","order-dot(degrees,degrees)","order+1-dot(degrees,degrees)","remaining"),
    ("representations","int(p[i]==j)-int(p[5]==j)","int(p[i]==j)","standard_gram"),
    ("representations","for j in range(5)] for i in range(5)]","for j in range(5)] for i in (1,0,2,3,4)]","standard_det"),
    ("graphs","range(2,17)","range(2,16)","graph_coverage"),
    ("representations","for n in [5,6]:","for n in [5]:","representation_coverage"),
    ("algebra","range(-8,9)","range(-8,8)","rational_coverage"),
    ("graphs","z.update(bracket(e,f))","z.update(bracket(f,e))","pooled_sign"),
    ("representations","block_cap = n - 2","block_cap = n - 3","obstruction"),
    ("representations","block_cap = n - 2","block_cap = n - 1","obstruction"),
    ("representations","block_cap + 1","block_cap + 2","obstruction"),
    ("representations","block_cap + 1","block_cap","obstruction"),
    ("representations","first == block_cap","first + 1 == block_cap","obstruction"),
    ("representations","first == block_cap","first - 1 == block_cap","obstruction"),
    ("representations","degrees if i > 1","degrees if i > 0","obstruction"),
    ("representations","degrees if i > 1","degrees if i > 4","obstruction")
]


def trial(item):
    i,(section,before,after,expected) = item
    src = Path(__file__).with_name("verify_matching_cayley.py").read_text()
    if src.count(before)!=1:
        raise ValueError(before)
    env = {"__name__":"mutant"}
    observed = "survived"
    try:
        exec(compile(src.replace(before,after),"<variation>","exec"),env)
        env[section]()
    except Exception as exc:
        observed = str(exc) if type(exc) is env.get("Rejected") else "exception:"+type(exc).__name__
    return dict(case=i,expected=expected,observed=observed)


def campaign(jobs):
    with concurrent.futures.ThreadPoolExecutor(max_workers=jobs) as pool:
        results = list(pool.map(trial,enumerate(CASES,1)))
    errors = sum(r["observed"].startswith("exception:") for r in results)
    survivors = sum(r["observed"]=="survived" for r in results)
    killed = sum(r["expected"]==r["observed"] for r in results)
    return dict(killed=killed,total=len(results),survivors=survivors,exception_only=errors,
                misattributed=len(results)-errors-survivors-killed,trials=results)


if __name__=="__main__":
    ap = argparse.ArgumentParser(allow_abbrev=False)
    ap.add_argument("--jobs",type=int,default=1)
    data = campaign(ap.parse_args().jobs)
    print(json.dumps(data,sort_keys=True))
    if data["killed"]!=data["total"]:
        raise SystemExit(1)

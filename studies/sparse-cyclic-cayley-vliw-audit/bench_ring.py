"""Independent binary64 ring timing and residual study. CPU only."""
from statistics import median
from time import process_time_ns
import json
import math


def generate(a,b):
    return [a[i-1]*b[i]-b[i-1]*a[i] for i in range(len(a))]


def apply(c,x):
    # c[i] is the incoming oriented edge (i-1,i).
    return [
        c[(i+1)%len(x)]*x[(i+1)%len(x)]-c[i]*x[i-1] for i in range(len(x))]


def advance(c,x):
    # Solve (I-B/8)h = 2x with h=x+x'. Reserve vertex zero.
    e = [a/8 for a in c]
    diag = 1.0
    value = [0.0, 2*x[1]]
    slope = [0.0, -e[1]]
    upper = [0.0]
    for i in range(2,len(x)):
        factor = e[i]/diag
        upper.append(factor)
        value[-1] /= diag
        slope[-1] /= diag
        value.append(2*x[i]-e[i]*value[-1])
        slope.append(-e[i]*slope[-1])
        diag = 1.0+factor*e[i]
    value[-1] /= diag
    slope[-1] = (slope[-1]+e[0])/diag
    for i in range(len(x)-2,0,-1):
        value[i] += upper[i]*value[i+1]
        slope[i] += upper[i]*slope[i+1]
    first = ((2*x[0]+e[1]*value[1]-e[0]*value[-1]) /
             (1-e[1]*slope[1]+e[0]*slope[-1]))
    value[0] = first
    return [u+v*first-a for u,v,a in zip(value,slope,x)]


def norm2(x):
    return math.fsum(t*t for t in x)


def trial(n):
    x = [((19*i+7)%79-39)/40 for i in range(n)]
    b = [((11*i+1)%37-18)/19 for i in range(n)]
    c = generate(x,b)
    z = advance(c,x)
    action = apply(c,[p+q for p,q in zip(x,z)])
    residual = max(abs(q-p-a/8) for q,p,a in zip(z,x,action))
    euler = [p+a/4 for p,a in zip(x,apply(c,x))]
    y = x
    for _ in range(256):
        y = advance(c,y)
    defect = abs(norm2(y)/norm2(x)-1)
    gain = norm2(euler)/norm2(x)-1
    if not (residual < 1e-12 and defect < 1e-11 and gain > 0):
        raise ValueError(n)
    def time(fn):
        samples = []
        for _ in range(7):
            start = process_time_ns()
            for _ in range(128):
                fn()
            samples.append((process_time_ns()-start)//128)
        return median(samples)
    return dict(d=n, residual=residual, drift256=defect, euler1=gain,
                gen_ns=time(lambda: generate(x,b)), solve_ns=time(lambda: advance(c,x)))


if __name__ == '__main__':
    print(json.dumps([trial(n) for n in (16,64,256,1024)], indent=2))

#!/usr/bin/env -S python3 -I -B
"""Rational witnesses, exhaustive small routing checks and negative controls."""
import importlib.util
from fractions import Fraction as Q
from itertools import product
from pathlib import Path

spec = importlib.util.spec_from_file_location("study", Path(__file__).with_name("study.py"))
s = importlib.util.module_from_spec(spec)
spec.loader.exec_module(s)
check = s.require


def wardrop():
    # Enumerate support cases analytically in the common congestible load u.
    for al, be, ga in [(1,1,0), (2,3,Q(1,2)), (3,1,2)]:
        for i in range(1, 181):
            d = Q(i,60)
            u = max(d/2, min(d, Q(be-ga,al)))
            before, outer, skip = be+al*d/2, be+al*u, 2*al*u+ga
            after = min(outer, skip)
            check((d == u or outer == after) and (2*u == d or skip == after), "equilibrium")
            check((after > before) == (2*(be-ga) < 3*al*d and al*d < 2*(be-ga)), "window")
            check(3*after <= 4*before, "ceiling")
            if (al,be,ga,d) == (1,1,0,1):
                check(after/before == Q(4,3), "tight")
    print("Wardrop window and ceiling: 540 rational demands, tight 4/3")


def verify_routes():
    # Exhaust the whole simplex without assuming balanced outer counts.
    tested = 0
    for game, n in (("wardrop",270), ("thermal",600)):
        minima = [None]*5
        def scores(x,y,z):
            u,v = x+z,y+z
            if game == "wardrop":
                delay = 2*(u*u+v*v)+600*(x+y)
                private = u*(u+1)+v*(v+1)+600*(x+y)
                ok = max(u,v) <= 225 and max(x,y,z) <= 330
            else:
                delay = u*u+v*v+2*(x*x+y*y)+z*z
                private = (delay+u+v+2*(x+y)+z)//2
                ok = max(x,y,z,u,v) <= 330
            freq = 9*(x*(x+1)+y*(y+1)+z*(z+1))
            return [private, n*private+freq, n*private+100*freq, delay, delay if ok else None]
        for x in range(n+1):
            for y in range(n-x+1):
                tested += 1
                for i, v in enumerate(scores(x,y,n-x-y)):
                    if v is not None and (minima[i] is None or v < minima[i]):
                        minima[i] = v
        for i, rule in enumerate(("top1","aux","strong","priced","oracle")):
            c = s.plan(game,n,1,rule)
            check(sum(c) == n and scores(*c)[i] == minima[i], "finite optimum "+rule)
    check(s.plan("wardrop",270,1,"priced") == (120,120,30), "priced witness")
    check(s.plan("wardrop",270,1,"top1") == (0,0,270), "unpriced witness")
    print("Finite plans:", tested, "splits, five objectives each, exact minima agree")
    for opened, c, value in [(0,(300,300,0),3),(1,(240,240,120),Q(14,5))]:
        check(s.plan("thermal",600,opened,"priced") == c, "thermal optimum")
        check(Q(sum(x*t for x,t in zip(c,s.delays("thermal",c))),180000) == value, "loss")
        check(Q(330,300)*600/max(s.loads(*c)) == (Q(11,6) if opened else Q(11,5)), "capacity")
    print("Thermal total 3 to 14/5, peak 1 to 6/5, capacity 11/5 to 11/6")


def workers():
    edges,b = s.mesh(5)
    cap = [1,2,3,1,Q(3,2),1,1,1]
    f = s.flow(edges,b)
    check(f == (Q(2,3),Q(4,3),2,Q(2,3),1,Q(1,3),Q(2,3),Q(1,3)), "intact")
    check(max(abs(x)/c for x,c in zip(f,cap)) == Q(2,3), "initial margin")
    safe = [2,Q(5,2),3,Q(3,2),2,1,2,Q(3,2)]
    for l in range(len(edges)):
        post = s.predict(edges,b,f,l)
        check(all(abs(x) <= c for x,c in zip(post,safe)), "reserve")
    result = s.cascade(edges,b,cap,4)
    check(result == (0,[(3,),(1,),(2,)],[(Q(26,21),),(Q(9,4),),(5,)]), "cascade")
    print("Five-node outage 4: 3/1/2 at 26/21, 9/4, 5 then blackout. All 8 outages pass at raised limits.")
    served, trace, _ = s.cascade(edges,b,cap,4,True)
    print("Shortest-path detour: served", served, "rounds", trace)
    edges = ((0,1),(1,2),(2,0),(2,3))
    for b in ([2,0,-1,-1], [2,0,-2,0]):
        f = s.flow(edges,b)
        for l in range(4):
            check((s.predict(edges,b,f,l) is None) == (l == 3), "pendant bridge")
        check((s.flow(edges,b,(3,)) is None) == (b[-1] != 0), "island balance")
    print("Bridge self-share 1: balanced and unbalanced islands distinguished")


def phases():
    # Equal path sines give equal or opposite cosines. Opposite would require
    # sine 9/5. Five distinct points identify this degree-four polynomial.
    for q in map(Q, [-2,-1,0,1,2]):
        check(Q(81,25)-(1-q*q)*(1+2*q)**2 ==
              (2*q*q+q-Q(6,5))**2+Q(4,5)*(q-1)**2, "triangle obstruction")
    x,y = Q(3,5),Q(4,5)
    check(x*x+y*y == 1 and 2*x*x-1 == Q(-7,25) and y+2*x*y == Q(44,25), "triangle lock")
    edges = [(0,1),(1,2)]
    for w in (Q(2,5), Q(3,5), Q(1)):
        r = s.resistance(3,edges,[w,w],(0,2))
        check(r == 2/w, "path resistance")
        for k in (-Q(7,25), -1/r, -1/r-Q(1,100)):
            check(s.positive(s.laplacian(3,edges+[(0,2)],[w,w,k])) == (1+k*r > 0), "signed stiffness")
    print("Triangle 9/5 polynomial certified. At 44/25 cosine -7/25, R=10/3, margin 1/15.")


def shock():
    for m,d in product((6,8,10), (0,1,2)):
        k, x, v, energy = Q(1,2), Q(0), Q(0), Q(1)
        for step in range(1,17):
            u = (4*m*v+2*(1-k*x))/(4*m+2*d+k)
            v, x = 2*u-v, x+u
            new = (1-k*x)**2+k*m*v*v
            check(new == energy-2*k*d*u*u, "midpoint dissipation")
            energy = new
            if m == 6 and not d and step == 4:
                check(v > Q(1,2), "undersizing")
                print("Integral M=6, k=1/2, P=1, step 4 velocity", v)
            if m >= 8:
                check(abs(v) <= Q(1,2), "velocity bound")
    check(Q(4,5)*Q(1,8)+Q(3,32) == Q(31,160) > Q(1,8), "momentum counterexample")
    # Post-sweep boundary case. No registered seed uses P=1.
    x = v = Q(0)
    for _ in range(6):
        v += (1-x/2)/8
        x += v
    check(v == Q(4218015,8388608) > Q(1,2), "boundary kick")
    print("Post-sweep P=1, M=8, six explicit kicks",v)
    print("144 midpoint steps, exact energy. Heavy ball second step 31/160 exceeds 1/8.")


def main():
    s.registration()
    print("Protocol",s.DIGEST)
    wardrop()
    verify_routes()
    workers()
    phases()
    shock()
    check(s.sign(0,0) == 1 and s.sign(16,0) == Q(1,32768) and s.sign(1,15) == Q(17,32768), "sign")
    print("Exact checks passed")


if __name__ == "__main__":
    main()

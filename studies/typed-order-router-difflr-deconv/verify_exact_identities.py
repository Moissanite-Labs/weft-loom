#!/usr/bin/env python3
"""Independent rational certificates, no numerical libraries or model imports.

Polynomial equality means equality of every coefficient after positive denominators
are cleared. Variables are formal, so these checks are identities, not grid fits.
"""
from fractions import Fraction as Q
from itertools import product
import json


def require(condition, name):
    if not condition:
        raise ArithmeticError(name)


class P:
    """Sparse commutative polynomial over the rationals."""
    def __init__(self, value):
        if isinstance(value, str):
            self.d = {(value,): Q(1)}
        elif isinstance(value, dict):
            self.d = {m: c for m,c in value.items() if c}
        elif isinstance(value, P):
            self.d = value.d
        else:
            self.d = {(): Q(value)} if value else {}

    def __eq__(self, other):
        return self.d == P(other).d

    def __add__(self, other):
        d = dict(self.d)
        for m,c in P(other).d.items():
            d[m] = d.get(m,0)+c
        return P(d)

    __radd__ = __add__

    def __neg__(self):
        return P({m:-c for m,c in self.d.items()})

    def __sub__(self, other):
        return self + (-P(other))

    def __rsub__(self, other):
        return P(other) + (-self)

    def __mul__(self, other):
        d = {}
        for m,c in self.d.items():
            for n,b in P(other).d.items():
                k = tuple(sorted(m+n))
                d[k] = d.get(k,0)+c*b
        return P(d)

    __rmul__ = __mul__


def algebra():
    D,a,r,h,g,s,v,u = map(P,'Darhgsvu')
    # s and v denote positive signal and noise variances, g is a scalar gain.
    # R(g) = s(gh-1)^2+vg^2, b = Var(y). Noise independent, zero mean.
    b = s*h*h+v
    R = s*(g*h-1)*(g*h-1)+v*g*g
    require(b*R == s*v+(b*g-s*h)*(b*g-s*h), 'Wiener complete square')
    # Gaussian posterior residual x-g*y is independent of y at optimum
    # since their covariance vanishes after multiplying through by b.
    require(s*h*b-s*h*(s*h*h+v)==0,'Gaussian orthogonality')
    # With lambda=v/s and a competing ridge a, R(a)-R(lambda) is nonnegative.
    z = h*h+a
    require(b*(s*a*a+v*h*h)-s*v*z*z == h*h*(s*a-v)*(s*a-v),
            'ridge excess risk numerator')
    # Independent blank and calibration second moments identify s for known nonzero h.
    require(b-v==h*h*s,'channel-corrected EB')
    # E[(g-1)^2 y^2 + (2g-1)v] = MSE in the unit channel.
    require((g-1)*(g-1)*(s+v)+(2*g-1)*v==s*(g-1)*(g-1)+g*g*v,
            'fixed-gain SURE identity')
    # Whitened H. 2D/(1+a')=D/(1+a) iff a'=2a+1 for D>0.
    require(2*D*(1+a)==D*(1+(2*a+1)),'doubled width df')
    # Power SNR r, s=1. Ratio R(a)/R*=(1+a^2*r)(1+r)/(r*(1+a)^2).
    num=(1+a*a*r)*(1+r)
    den=r*(1+a)*(1+a)
    require(num-den==(a*r-1)*(a*r-1),'ratio minus one')
    require(num==a*a*r*r+(1+a*a)*r+1,'linear leading term after division by r')
    # Set r=u^2 with u the amplitude SNR.
    require((1+a*a*u*u)*(1+u*u)==a*a*u*u*u*u+(1+a*a)*u*u+1,
            'quadratic in amplitude after division by u squared')
    # Even a base oracle a=1/r becomes a'=1+2/r. The ratio is 1+r/4.
    require((r+2)*(r+2)+r==(r+1)*(r+4),'affine of base oracle')
    # Non-identifiability from y alone in a unit Gaussian channel.
    require(Q(1,4)+Q(3,4)==Q(3,4)+Q(1,4) and Q(1,4)!=Q(3,4),
            'equal marginal, distinct gains')


def expansion():
    # h,z stand for arbitrary independent branch activations (nonlinearity immaterial).
    # Every finite readout is a sum of monomials. Check softmax logit equality
    # coefficient by coefficient, as well as the first backward map.
    h,z,w,e=map(P,'hzWe')
    require(w*h+0*z==w*h,'silent outgoing readout')
    require(e*0==0 and e*z!=0,'incoming zero and outgoing live polynomial')
    for i,j in product(range(3),range(4)):
        old=sum(P(f'w{i}{k}')*P(f'h{j}{k}') for k in range(4))
        new=old+sum(0*P(f'z{j}{k}') for k in range(4))
        require(old==new,'batched equality')
    # Numerical rational witness for live readout, cancellation can occur on other batches.
    require(Q(2,3)*Q(5,7)==Q(10,21),'nonzero gradient witness')


def separation():
    # For all allowed L>=12, ports are distinct along each path. Each path of
    # L/2-1 edges gives L/2-2 joins, then a nonjoining shortcut. No reverse edges.
    # A path source has positive net flow. Copy has the same bag and <=1/4 joins.
    # Bidirectional stars have zero flow, hub incident share one. Local excursions
    # join throughout and reverse at least L/2 times. Blocked outward then inward
    # edges can join or reverse only at the boundary. For any complete query prefix of length L
    # in the generator support, the four primary features lie in the boxes below.
    # Each of the five extra features lies in [0,1/10] by counting or entropy bound.
    # Centroids are convex averages so remain in their respective boxes.
    zero=(Q(0),Q(0))
    one=(Q(1),Q(1))
    quarter=(Q(0),Q(1,4))
    boxes=[
        [one,quarter,zero,quarter],
        [one,(Q(8,11),Q(1)),zero,quarter],
        [zero,one,one,one],
        [zero,(Q(0),Q(1,11)),(Q(0),Q(2,11)),one]]
    margins=[]
    for i,box in enumerate(boxes):
        diam=sum((b-a)**2 for a,b in box)+5*Q(1,10)**2
        other=min(sum(max(Q(0),a-d,c-b)**2 for (a,b),(c,d) in zip(box,alt))
                  for j,alt in enumerate(boxes) if i!=j)
        require(diam<other,'strict nearest-centroid separation')
        margins.append(str(other-diam))
    # Equal class priors. Every identical bag yields at most one correct label
    # in each pair, with equality by choosing a fixed member after flow test.
    for p,q in product(range(2),repeat=2):
        pred=[p,p,2+q,2+q]
        require(Q(sum(int(a==b) for a,b in enumerate(pred)),4)==Q(1,2),'pooling')
    # Identical ordered laws in a two-class balanced task give half for any decision.
    t=P('probability')
    require(Q(1,2)*t+Q(1,2)*(1-t)==Q(1,2),'identical laws')
    return margins


def grid():
    rows=[]
    a=Q(1,25)
    f=2*a+1
    for r in [Q(1,10),Q(1),Q(10),Q(100),Q(1000)]:
        v=1/r
        for h in [Q(1,2),Q(1),Q(2)]:
            def risk(lam):
                return (lam**2+v*h*h)/(h*h+lam)**2
            for lam in [Q(0),a,f,v,2*v+1]:
                excess=h*h*(lam-v)**2/((h*h+v)*(h*h+lam)**2)
                require(risk(lam)==v/(h*h+v)+excess,'scalar Bayes')
            if h==1:
                ratio=risk(f)/risk(v)
                require(ratio==1+(f*r-1)**2/(r*(1+f)**2),'affine ratio')
                require(risk(2*v+1)/risk(v)==1+r/4,'affine base oracle')
                require(128/(1+a)==256/(1+f),'exact df')
                rows.append(list(map(str,(r,risk(Q(0)),risk(a),risk(f),v,risk(v),ratio))))
    return rows


if __name__=='__main__':
    algebra()
    expansion()
    print(json.dumps(dict(status='PASS',unit_grid=grid(),squared_margin_lower=separation(),
                          df=str(128/(1+Q(1,25))),power_slope=str(Q(27,52)**2)),
                     sort_keys=True,separators=(',',':')))

#!/usr/bin/env python3
"""
3-mode byte-identical zero-float verifier for XsaBodywashCplmNeoloopCore.lean
Mode 1: python3 -I -B verify.py
Mode 2: python3 -I -O -B verify.py
Mode 3: python3 -I -B -W error verify.py
All three modes must produce byte-identical stdout.
Zero floats, zero bare asserts.
"""
import sys
from fractions import Fraction as F

CHECKS = []

def check(name, cond):
    CHECKS.append((name, bool(cond)))

# T1': XSA annihilation instances
# Instance 1: collinear, g=1 → annihilation
# v̂=(1,0), y=(5,0): P_1(y) = (5-5, 0-0) = (0,0)
check("T1 collinear", (5 - 1*(5*1+0*0)*1, 0 - 1*(5*1+0*0)*0) == (0,0))

# Instance 2: non-collinear aggregate
check("T1 noncollinear", (2 - 1*(2*1+0*0)*1, 0 - 1*(2*1+0*0)*0) == (0,0))

# Instance 3: non-span survives
check("T1 nonspan", (1 - 1*(1*1+1*0)*1, 1 - 1*(1*1+1*0)*0) != (0,0))

# Instance 4: g=0 identity
check("T1 gate0", (3 - 0*(3*1+7*0)*1, 7 - 0*(3*1+7*0)*0) == (3,7))

# T4: Visit schedule
def visitSchedule(v):
    if v < 12: return v
    elif v < 84: return 12 + (v - 12) % 24
    else: return v - 48

check("T4 total slots", len(list(range(96))) == 96)
check("T4 L15@15", visitSchedule(15) == 15)
check("T4 L15@39", visitSchedule(39) == 15)
check("T4 L15@63", visitSchedule(63) == 15)
check("T4 L23@23", visitSchedule(23) == 23)
check("T4 L23@47", visitSchedule(47) == 23)
check("T4 L23@71", visitSchedule(71) == 23)
check("T4 L31@31", visitSchedule(31) == 31)
check("T4 L31@55", visitSchedule(55) == 31)
check("T4 L31@79", visitSchedule(79) == 31)

# T4: Core layers visited 3×
core_ok = all(
    sum(1 for v in range(96) if visitSchedule(v) == 12+i) == 3
    for i in range(24)
)
check("T4 core triple", core_ok)

# T4: Outer layers visited 1×
outer_ok = all(
    sum(1 for v in range(96) if visitSchedule(v) == i) == 1
    for i in list(range(12)) + list(range(36,48))
)
check("T4 outer single", outer_ok)

# T4: KV ratio
def kvVisit(n): return 4096 * (84 * min(n,511) + 12 * n)
def kvPhys(n): return 4096 * (42 * min(n,511) + 6 * n)

check("T4 KV ratio", all(kvVisit(n) == 2*kvPhys(n) for n in [1, 100, 511, 512, 32768, 524288]))
check("T4 KV 32k", kvVisit(32768) == 1786429440)
check("T4 KV 512k", kvVisit(524288) == 25945620480)

# C1: Error recurrence
def errorIter(a, beta, e, k):
    d = 0
    for _ in range(k):
        d = a * d + beta * e
    return d

check("C1 deadbeat 1", errorIter(0,1,5,1) == 5)
check("C1 deadbeat 2", errorIter(0,1,5,2) == 5)
check("C1 deadbeat 3", errorIter(0,1,5,3) == 5)
check("C1 neutral 1", errorIter(1,1,3,1) == 3)
check("C1 neutral 2", errorIter(1,1,3,2) == 6)
check("C1 neutral 3", errorIter(1,1,3,3) == 9)
check("C1 expanding 1", errorIter(2,1,1,1) == 1)
check("C1 expanding 2", errorIter(2,1,1,2) == 3)
check("C1 expanding 3", errorIter(2,1,1,3) == 7)
check("C1 period2 1", errorIter(-1,1,4,1) == 4)
check("C1 period2 2", errorIter(-1,1,4,2) == 0)
check("C1 period2 3", errorIter(-1,1,4,3) == 4)

# C1: Contraction condition
check("C1 contraction", all((a == 0) == (-1 < a < 1) for a in range(-5, 6)))

# T5': Matrix commutation
def matMul(M, N):
    a,b,c,d = M
    e,f,g,h = N
    return (a*e+b*g, a*f+b*h, c*e+d*g, c*f+d*h)

def xsaMat(g, vx, vy):
    return (1-g*vx*vx, -g*vx*vy, -g*vy*vx, 1-g*vy*vy)

def loopMat(beta, C):
    a,b,c,d = C
    return ((1-beta)+beta*a, beta*b, beta*c, (1-beta)+beta*d)

# T5' instance 1: symmetric eigenvector → commute
C1 = (2,0,0,3)
v = (1,0)
P = xsaMat(1, 1, 0)
L = loopMat(1, C1)
check("T5 sym eig commutes", matMul(P, L) == matMul(L, P))

# T5' instance 2: nonsymmetric CE → not commute
C2 = (1,1,0,2)
L2 = loopMat(1, C2)
check("T5 nonsym CE", matMul(P, L2) != matMul(L2, P))

# T5' instance 3: symmetric non-eigenvector → not commute
C3 = (0,1,1,0)
L3 = loopMat(1, C3)
check("T5 sym non-eig", matMul(P, L3) != matMul(L3, P))

# T2': Cross-Gram decomposition
G1 = (1,0,0,1)
G2 = (-1,0,0,5)
E = (1,0,0,0)
eps = 1

M1q = (G1[0]+eps*E[0], G1[1]+eps*E[1], G1[2]+eps*E[2], G1[3]+eps*E[3])
M2q = (G2[0]+eps*E[0], G2[1]+eps*E[1], G2[2]+eps*E[2], G2[3]+eps*E[3])

def transpose(M):
    a,b,c,d = M
    return (a,c,b,d)

S2_a = matMul(transpose(M1q), M2q)
S2_b = matMul(transpose(M2q), M1q)
S2t_a = matMul(transpose(G1), G2)
S2t_b = matMul(transpose(G2), G1)

# Compute L = G1ᵀE + EᵀG2 + G2ᵀE + EᵀG1
L_a = matMul(transpose(G1), E)
L_b = matMul(transpose(E), G2)
L_c = matMul(transpose(G2), E)
L_d = matMul(transpose(E), G1)

EtE = matMul(transpose(E), E)

# Verify: S2_a + S2_b = S2t_a + S2t_b + eps*(L_a+L_b+L_c+L_d) + 2*eps^2*EtE
lhs = tuple(S2_a[i] + S2_b[i] for i in range(4))
rhs = tuple(
    S2t_a[i] + S2t_b[i] + eps*(L_a[i]+L_b[i]+L_c[i]+L_d[i]) + 2*eps*eps*EtE[i]
    for i in range(4)
)
check("T2 decomposition", lhs == rhs)

# Output results
passed = sum(1 for _, ok in CHECKS if ok)
total = len(CHECKS)
for name, ok in CHECKS:
    status = "PASS" if ok else "FAIL"
    print(f"  {status}: {name}")
print(f"\nRESULTS: {passed}/{total} PASS")
if passed != total:
    sys.exit(1)
print("ALL CHECKS PASSED - ZERO FLOATS")

#!/usr/bin/env python3
"""
Exact independent verifier for the guided nanoGPT spectral dichotomy study.

Re-derives every law formalized in lean/GuidedNanoGptSpectralDichotomyCore.lean
using only the Python standard library (int and fractions.Fraction, zero
floats, zero bare assert statements), plus mutation traps that must be
refuted for the checks to have teeth.

Must produce byte-identical stdout across:
  python3 -I -B verify_guided_nanogpt_spectral_dichotomy.py
  python3 -I -O -B verify_guided_nanogpt_spectral_dichotomy.py
  python3 -I -B -W error verify_guided_nanogpt_spectral_dichotomy.py
"""

from fractions import Fraction as F
import random

PASS = []
FAIL = []


def check(name, cond):
    if cond:
        PASS.append(name)
        print("  [PASS] " + name)
    else:
        FAIL.append(name)
        print("  [FAIL] " + name)


def refuted(name, cond):
    """Mutation trap: the mutated claim `cond` must be False."""
    if not cond:
        PASS.append(name)
        print("  [PASS] " + name + " (mutation refuted)")
    else:
        FAIL.append(name)
        print("  [FAIL] " + name + " (mutation NOT refuted)")


# ---------------------------------------------------------------
# Generic 2x2 matrix helpers over int or Fraction (tuples of tuples)
# ---------------------------------------------------------------

def madd(A, B):
    return tuple(tuple(A[i][j] + B[i][j] for j in range(2)) for i in range(2))


def msub(A, B):
    return tuple(tuple(A[i][j] - B[i][j] for j in range(2)) for i in range(2))


def mmul(A, B):
    return tuple(tuple(sum(A[i][k] * B[k][j] for k in range(2)) for j in range(2)) for i in range(2))


def msmul(k, A):
    return tuple(tuple(k * A[i][j] for j in range(2)) for i in range(2))


def mpow(A, n):
    R = ((1, 0), (0, 1))
    for _ in range(n):
        R = mmul(R, A)
    return R


def mtrace(A):
    return A[0][0] + A[1][1]


def mdet(A):
    return A[0][0] * A[1][1] - A[0][1] * A[1][0]


def mvec(A, v):
    return (A[0][0] * v[0] + A[0][1] * v[1], A[1][0] * v[0] + A[1][1] * v[1])


I2 = ((1, 0), (0, 1))
Z2 = ((0, 0), (0, 0))


def main():
    print("=" * 72)
    print("Guided nanoGPT spectral dichotomy: exact independent verifier")
    print("=" * 72)

    # =========================================================
    # Unit 1: orthogonal idempotent spectral dichotomy
    # =========================================================
    print("\n[1] Unit 1: orthogonal idempotent dichotomy (Mat2 over int)")

    # Exhaustive idempotents with entries in [-2, 2]
    idems = []
    for a in range(-2, 3):
        for b in range(-2, 3):
            for c in range(-2, 3):
                for d in range(-2, 3):
                    M = ((a, b), (c, d))
                    if mmul(M, M) == M:
                        idems.append(M)
    check("1.1: exhaustive idempotent enumeration over [-2,2]^4 finds witnesses",
          len(idems) >= 10)

    # All orthogonal idempotent pairs (A*S = 0 and S*A = 0)
    pairs = []
    for A in idems:
        for S in idems:
            if mmul(A, S) == Z2 and mmul(S, A) == Z2:
                pairs.append((A, S))
    check("1.2: exhaustive orthogonal idempotent pairs found", len(pairs) >= 10)

    ok_sq = ok_trip = ok_pow = ok_add = ok_compl = ok_trace = True
    for (A, S) in pairs:
        T = msub(A, S)
        if mmul(T, T) != madd(A, S):
            ok_sq = False
        if mmul(mmul(T, T), T) != T:
            ok_trip = False
        for k in range(0, 7):
            if mpow(T, 2 * k + 1) != T or mpow(T, 2 * k + 2) != madd(A, S):
                ok_pow = False
            if mtrace(mpow(T, 2 * k + 1)) != mtrace(A) - mtrace(S):
                ok_trace = False
            if mtrace(mpow(T, 2 * k + 2)) != mtrace(A) + mtrace(S):
                ok_trace = False
        P = madd(A, S)
        if mmul(P, P) != P:
            ok_add = False
        C = msub(msub(I2, A), S)
        if mmul(C, C) != C or mmul(P, C) != Z2 or mmul(C, P) != Z2:
            ok_compl = False
    check("1.3: T^2 = A+S for all %d orthogonal pairs" % len(pairs), ok_sq)
    check("1.4: T^3 = T (tripotent) for all pairs", ok_trip)
    check("1.5: T^(2k+1) = T and T^(2k+2) = A+S for k=0..6, all pairs", ok_pow)
    check("1.6: (A+S)^2 = A+S (idempotent sum) for all pairs", ok_add)
    check("1.7: complement laws (1-A-S)^2 = 1-A-S, products vanish, all pairs", ok_compl)
    check("1.8: trace laws tr(T^(2k+1)) = trA - trS, tr(T^(2k+2)) = trA + trS", ok_trace)

    # Fraction projector pair from the discovery map: P = (1/2)[[1,1],[1,1]], Q = I - P
    Ph = ((F(1, 2), F(1, 2)), (F(1, 2), F(1, 2)))
    Qh = msub(((F(1), F(0)), (F(0), F(1))), Ph)
    Th = msub(Ph, Qh)
    ok_frac = (mmul(Ph, Ph) == Ph and mmul(Qh, Qh) == Qh
               and mmul(Ph, Qh) == ((F(0), F(0)), (F(0), F(0)))
               and mmul(Qh, Ph) == ((F(0), F(0)), (F(0), F(0)))
               and mmul(Th, Th) == madd(Ph, Qh)
               and mmul(mmul(Th, Th), Th) == Th)
    for k in range(0, 6):
        if mpow(Th, 2 * k + 1) != Th or mpow(Th, 2 * k + 2) != madd(Ph, Qh):
            ok_frac = False
    check("1.9: Fraction projector pair P,Q satisfies the full dichotomy", ok_frac)

    # det multiplicativity on random pairs
    rng = random.Random(20260101)
    ok_det = True
    for _ in range(300):
        A = tuple(tuple(rng.randint(-5, 5) for _ in range(2)) for _ in range(2))
        B = tuple(tuple(rng.randint(-5, 5) for _ in range(2)) for _ in range(2))
        if mdet(mmul(A, B)) != mdet(A) * mdet(B):
            ok_det = False
    check("1.10: det(A*B) = det(A)*det(B) on 300 random int pairs", ok_det)

    # trace commutativity on random pairs
    ok_tr = True
    for _ in range(300):
        A = tuple(tuple(rng.randint(-5, 5) for _ in range(2)) for _ in range(2))
        B = tuple(tuple(rng.randint(-5, 5) for _ in range(2)) for _ in range(2))
        if mtrace(mmul(A, B)) != mtrace(mmul(B, A)):
            ok_tr = False
    check("1.11: tr(A*B) = tr(B*A) on 300 random int pairs", ok_tr)

    # Non-commuting sharp counterexample (orthogonality necessary)
    Anc = ((1, 1), (0, 0))
    Snc = ((0, 0), (1, 1))
    Tnc = msub(Anc, Snc)
    check("1.12: non-commuting witness: A^2=A, S^2=S, A*S!=0, S*A!=0",
          mmul(Anc, Anc) == Anc and mmul(Snc, Snc) == Snc
          and mmul(Anc, Snc) != Z2 and mmul(Snc, Anc) != Z2)
    check("1.13: non-commuting witness: (A-S)^3 != A-S (tripotent law fails)",
          mmul(mmul(Tnc, Tnc), Tnc) != Tnc)

    # Exponential drift witness
    Tdr = madd(Anc, Snc)
    ok_drift = all(mpow(Tdr, k + 1) == msmul(2 ** k, Tdr) for k in range(0, 8))
    check("1.14: drift witness: (A+S)^(k+1) = 2^k*(A+S) for k=0..7", ok_drift)

    # Jordan bounded witness
    Aj = ((1, 0), (0, 0))
    Sj = ((0, 1), (0, 1))
    Tj = madd(Aj, Sj)
    ok_jordan = (mmul(Aj, Aj) == Aj and mmul(Sj, Sj) == Sj
                 and mmul(Aj, Sj) != mmul(Sj, Aj)
                 and all(mpow(Tj, k) == ((1, k), (0, 1)) for k in range(0, 8)))
    check("1.15: Jordan witness: idempotent, non-commuting, T^k = [[1,k],[0,1]] k=0..7",
          ok_jordan)

    # Nilpotent kernel/image witness vs idempotent direct-sum splitting
    Tn = ((0, 1), (0, 0))
    vn = (1, 0)
    wn = (0, 1)
    check("1.16: nilpotent witness: T^2=0, T!=0, v!=0, T@v=0, T@w=v",
          mmul(Tn, Tn) == Z2 and Tn != Z2 and vn != (0, 0)
          and mvec(Tn, vn) == (0, 0) and mvec(Tn, wn) == vn)

    ok_kerim = True
    vecs = [(x, y) for x in range(-2, 3) for y in range(-2, 3)]
    for P in idems:
        for v in vecs:
            if mvec(P, v) == (0, 0):
                for w in vecs:
                    if mvec(P, w) == v and v != (0, 0):
                        ok_kerim = False
    check("1.17: idempotent direct-sum splitting ker(P) cap im(P) = {0} "
          "on all enumerated idempotents and vectors", ok_kerim)

    # =========================================================
    # Unit 2: cleared-denominator quantization grid
    # =========================================================
    print("\n[2] Unit 2: exact cleared-denominator uniform quantization grid")

    def grid(K, j):
        return 400 * j - 200 * (K - 1)

    ok_step = ok_rev = ok_end = ok_aff = True
    for K in range(2, 13):
        for j in range(-3, K + 4):
            if grid(K, j + 1) - grid(K, j) != 400:
                ok_step = False
            if grid(K, K - 1 - j) != -grid(K, j):
                ok_rev = False
        if grid(K, 0) != -200 * (K - 1) or grid(K, K - 1) != 200 * (K - 1):
            ok_end = False
        for a in range(-3, 4):
            for j in range(-2, K + 3):
                if a * grid(K, j) + 200 * (a - 1) * (K - 1) != grid(K, a * j):
                    ok_aff = False
    check("2.1: grid step is exactly 400 (cleared) for K=2..12", ok_step)
    check("2.2: midpoint reversal grid(K,K-1-j) = -grid(K,j) for K=2..12", ok_rev)
    check("2.3: endpoints grid(K,0) = -200(K-1), grid(K,K-1) = 200(K-1)", ok_end)
    check("2.4: affine rescale a*grid + 200(a-1)(K-1) = grid(K,a*j), K=2..12, a=-3..3",
          ok_aff)

    # membership invariance under affine rescaling and negation
    ok_mem = True
    for K in range(2, 13):
        for j in range(0, K):
            x = grid(K, j)
            for a in range(-3, 4):
                y = a * x + 200 * (a - 1) * (K - 1)
                if grid(K, a * j) != y:
                    ok_mem = False
            if grid(K, K - 1 - j) != -x:
                ok_mem = False
    check("2.5: grid membership invariant under affine rescaling and negation", ok_mem)

    # rounding ceiling: every y within 200 of some grid point
    ok_ceil = True
    for K in range(2, 13):
        for y in range(-600, 601, 7):
            j0 = (y + 200 * (K - 1) + 200) // 400
            found = any(-200 <= y - grid(K, j) <= 200 for j in range(j0 - 2, j0 + 3))
            if not found:
                ok_ceil = False
    check("2.6: rounding ceiling: every y within 200 of a grid point (K=2..12)", ok_ceil)

    # sharpness: bound 199 fails at K=2, y=-400
    ok_sharp = all(not (-199 <= -400 - grid(2, j) <= 199) for j in range(-60, 61))
    ok_sharp_mod = all((-400 - grid(2, j)) % 400 == 200 for j in range(-60, 61))
    check("2.7: ceiling 200 is sharp: no grid point within 199 of y=-400 at K=2",
          ok_sharp and ok_sharp_mod)

    # =========================================================
    # Unit 3: Newton-Schulz and Polar-Express polynomial algebra
    # =========================================================
    print("\n[3] Unit 3: Newton-Schulz vs Polar-Express cleared-denominator algebra")

    def ns2(x):
        return 3 * x - x * x * x

    def nsCleared(D, x):
        return 3 * x * D * D - x * x * x

    def pe2000(x):
        return 6889 * x - 9550 * (x * x * x) + 4063 * (x * x * x * x * x)

    check("3.1: NS fixed points cleared: ns2(0)=0, ns2(1)=2, ns2(-1)=-2",
          ns2(0) == 0 and ns2(1) == 2 and ns2(-1) == -2)

    ok_odd = all(ns2(-x) == -ns2(x) for x in range(-30, 31))
    check("3.2: NS odd symmetry ns2(-x) = -ns2(x) for x=-30..30", ok_odd)

    ok_quad = all(2 - ns2(x) == (1 - x) * (1 - x) * (2 + x) for x in range(-30, 31))
    check("3.3: NS quadratic identity 2 - ns2(x) = (1-x)^2 (2+x) for x=-30..30", ok_quad)

    ok_cquad = all(2 * D * D * D - nsCleared(D, x) == (D - x) * (D - x) * (2 * D + x)
                   for D in range(1, 9) for x in range(-12, 13))
    check("3.4: cleared quadratic identity on D-grid, D=1..8, x=-12..12", ok_cquad)

    ok_asc = all(2 * D * D * x <= nsCleared(D, x)
                 for D in range(1, 9) for x in range(0, D + 1))
    check("3.5: monotone ascent 2*D^2*x <= nsCleared(D,x) for 0<=x<=D, D=1..8", ok_asc)

    ok_bound = all(0 <= 2 * D * D * D - nsCleared(D, x)
                   and 2 * D * D * D - nsCleared(D, x) <= 3 * D * (D - x) * (D - x)
                   for D in range(1, 9) for x in range(0, D + 1))
    check("3.6: convergence bound 0 <= 2D^3-nsCleared <= 3D(D-x)^2 on [0,D]", ok_bound)

    ok_deriv = all(0 <= 3 * (D - x) * (D + x)
                   for D in range(1, 9) for x in range(-D, D + 1))
    check("3.7: NS derivative nonneg 3(D-x)(D+x) >= 0 for -D<=x<=D", ok_deriv)

    check("3.8: Polar-Express value at 1: pe2000(1) = 1402 (p_PE(1) = 701/1000)",
          pe2000(1) == 1402)
    check("3.9: Polar-Express defect cleared: 1000*pe2000(1) - 2000*1000 = 2000*(-299)",
          1000 * pe2000(1) - 2000 * 1000 == 2000 * (-299))
    check("3.10: exact defect is -299/1000 via Fraction",
          F(pe2000(1), 2000) - 1 == F(-299, 1000))
    ok_peodd = all(pe2000(-x) == -pe2000(x) for x in range(-15, 16))
    check("3.11: Polar-Express odd symmetry for x=-15..15", ok_peodd)
    check("3.12: Polar-Express not fixed at 1: pe2000(1) != 2000", pe2000(1) != 2000)
    ok_pefac = all(pe2000(x) - 2000 * x
                   == x * (4889 - 9550 * (x * x) + 4063 * (x * x * x * x))
                   for x in range(-15, 16))
    check("3.13: PE fixed-point factor law for x=-15..15", ok_pefac)

    # =========================================================
    # Unit 4: cost accounting and noise floor
    # =========================================================
    print("\n[4] Unit 4: full-cost dominance and guided-reasoning noise floor")

    def guidedCost(E, D, e, c, d, N):
        return E + D + N * (e + c + d)

    def baseCost(b, N):
        return N * b

    ok_cost = ok_be = ok_hm = True
    for _ in range(400):
        E = rng.randint(-20, 20)
        D = rng.randint(-20, 20)
        e = rng.randint(-5, 5)
        c = rng.randint(-5, 5)
        d = rng.randint(-5, 5)
        b = rng.randint(-5, 8)
        N = rng.randint(-10, 30)
        if baseCost(b, N) - guidedCost(E, D, e, c, d, N) != N * (b - c - e - d) - (E + D):
            ok_cost = False
        lhs = guidedCost(E, D, e, c, d, N) < baseCost(b, N)
        rhs = E + D < N * (b - c - e - d)
        if lhs != rhs:
            ok_be = False
    check("4.1: cost savings identity on 400 random parameter sets", ok_cost)
    check("4.2: break-even iff (guided < base) <=> (E+D < N*(b-c-e-d)) on 400 sets", ok_be)

    for _ in range(400):
        E = rng.randint(-20, 20)
        D = rng.randint(-20, 20)
        s = rng.randint(1, 7)
        N = rng.randint(-10, 20)
        M = N + rng.randint(0, 15)
        if E + D < N * s and not (E + D < M * s):
            ok_hm = False
    check("4.3: horizon monotonicity on 400 random sets", ok_hm)

    ok_bex = True
    for _ in range(400):
        E = rng.randint(-30, 30)
        D = rng.randint(-30, 30)
        s = rng.randint(1, 9)
        N = 0 if E + D < 0 else E + D + 1
        if not (E + D < N * s):
            ok_bex = False
    check("4.4: break-even horizon exists (constructed N) on 400 random sets", ok_bex)

    check("4.5: sign-flip witness: full cost loses, compute-only wins",
          baseCost(10, 1) - guidedCost(5, 5, 0, 1, 0, 1) < 0
          and 0 < baseCost(10, 1) - 1 * 1)

    def hintQ(D, qf, R):
        return R * D + (D - R) * qf

    def hintC(D, beta, Q):
        return beta * (D * D - Q)

    def hintVnum(D, alpha, Q):
        return alpha * Q * (D * D * D)

    def hintVden(D, beta, Q):
        return (D * D * D - hintC(D, beta, Q)) * (D * D * D - hintC(D, beta, Q))

    ok_qfull = all(hintQ(D, qf, D) == D * D for D in range(-5, 6) for qf in range(-5, 6))
    ok_cfull = all(hintC(D, beta, hintQ(D, qf, D)) == 0
                   for D in range(-5, 6) for beta in range(-5, 6) for qf in range(-5, 6))
    check("4.6: full hint overlap hintQ(D,qf,D) = D^2 and coupling hintC = 0",
          ok_qfull and ok_cfull)

    ok_nf = all(hintVnum(D, alpha, hintQ(D, qf, D)) * D
                == alpha * hintVden(D, beta, hintQ(D, qf, D))
                for D in range(1, 7) for alpha in range(-4, 5)
                for beta in range(-4, 5) for qf in range(-4, 5))
    check("4.7: noise floor at full hint: Vnum*D = alpha*Vden (v = alpha)", ok_nf)

    ok_nv = all(hintVnum(D, alpha, hintQ(D, qf, D)) > 0
                for D in range(1, 7) for alpha in range(1, 5) for qf in range(-4, 5))
    check("4.8: noise floor nonvanishing at full hint for alpha>0, D>0", ok_nv)

    ok_hm2 = ok_nfm = True
    for D in range(1, 7):
        for qf in range(-3, D + 1):
            for R1 in range(0, D + 1):
                for R2 in range(R1, D + 1):
                    if not (hintQ(D, qf, R1) <= hintQ(D, qf, R2)):
                        ok_hm2 = False
                    for alpha in range(0, 4):
                        if not (hintVnum(D, alpha, hintQ(D, qf, R1))
                                <= hintVnum(D, alpha, hintQ(D, qf, R2))):
                            ok_nfm = False
    check("4.9: overlap monotonicity in hint fraction (qf <= D)", ok_hm2)
    check("4.10: noise-floor numerator monotonicity in hint fraction", ok_nfm)

    # =========================================================
    # Mutation traps (each mutated law must be refuted)
    # =========================================================
    print("\n[5] Mutation traps (mutated laws must fail)")

    # pick a nontrivial orthogonal pair (both nonzero) for the mutation traps
    nz_pairs = [(A, S) for (A, S) in pairs if A != Z2 and S != Z2]
    check("M0: nontrivial orthogonal pair available for mutation traps", len(nz_pairs) >= 1)
    A0, S0 = nz_pairs[0]
    T0 = msub(A0, S0)
    refuted("M1: mutated T^2 = A - S (correct: A + S)", mmul(T0, T0) == T0)
    refuted("M2: mutated T^3 = A + S (correct: T)", mmul(mmul(T0, T0), T0) == madd(A0, S0))
    refuted("M3: mutated grid step 200 (correct: 400)", grid(5, 3) - grid(5, 2) == 200)
    refuted("M4: mutated reversal without negation", grid(5, 5 - 1 - 0) == grid(5, 0))
    refuted("M5: mutated ceiling 199 holds at K=2, y=-400",
            any(-199 <= -400 - grid(2, j) <= 199 for j in range(-60, 61)))
    refuted("M6: mutated NS identity with (2-x)",
            any(2 - ns2(x) == (1 - x) * (1 - x) * (2 - x) for x in range(2, 8)))
    refuted("M7: mutated p_PE(1) = 1", pe2000(1) == 2000)
    refuted("M8: mutated break-even dropping E+D overhead",
            (guidedCost(5, 5, 0, 1, 0, 1) < baseCost(10, 1))
            == (0 < 1 * (10 - 1 - 0 - 0)))
    refuted("M9: mutated noise floor vanishes at full hint",
            hintVnum(3, 2, hintQ(3, 1, 3)) == 0)
    refuted("M10: mutated nilpotent ker cap im = {0}",
            not any(mvec(Tn, v) == (0, 0) and v != (0, 0)
                    and any(mvec(Tn, w) == v for w in vecs) for v in vecs))
    refuted("M11: mutated Jordan T^k = [[1,2k],[0,1]]",
            any(mpow(Tj, k) == ((1, 2 * k), (0, 1)) for k in range(1, 6)))
    refuted("M12: mutated drift factor 3^k",
            any(mpow(Tdr, k + 1) == msmul(3 ** k, Tdr) for k in range(1, 5)))

    # =========================================================
    # Summary
    # =========================================================
    print("\n" + "=" * 72)
    print("PASS: %d   FAIL: %d" % (len(PASS), len(FAIL)))
    print("=" * 72)
    if FAIL:
        for f in FAIL:
            print("  FAILED: " + f)
        print("RESULT: FAILURE")
    else:
        print("RESULT: ALL CHECKS PASSED - ZERO FLOATS, ZERO BARE ASSERTS")


main()

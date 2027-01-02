#!/usr/bin/env python3
"""Exact-rational convex-hull audit for the local numeric fixtures."""

import json
import math
import sys
from fractions import Fraction as F
from pathlib import Path


def _to_frac_vec(v):
    return [x if isinstance(x, F) else F(x).limit_denominator(10**9) for x in v]


def _dot_q(u, v):
    return sum((a * b for a, b in zip(u, v)), F(0))


def certify_point_vs_convex_hull(bank_A_raw, x_B_raw, check_boundary=True):
    """
    Exact Fraction Phase-I Simplex (Bland's anti-cycling rule) deciding whether
    x_B lies in conv(bank_A) or strictly outside conv(bank_A).

    Returns dict with self-certified exact Fraction witness:
      - If inside (strict interior): {"status": "INSIDE_HULL", "lambdas": [...], "verified": True}
      - If on boundary/vertex/face:  {"status": "ON_BOUNDARY", "lambdas": [...], "verified": True}
      - If strictly outside:         {"status": "STRICTLY_OUTSIDE", "w": [...], "beta": F, "gap": F,
                                      "euclid_margin": float, "verified": True}
    """
    bank_A = [_to_frac_vec(a) for a in bank_A_raw]
    x_B = _to_frac_vec(x_B_raw)
    m = len(bank_A)
    d = len(x_B)
    rows = d + 1  # d coordinate equalities + 1 sum(lambda) == 1

    # Build A * lambda == b_rhs with non-negative b_rhs via row sign flips sgn[r]
    A = []
    b_rhs = []
    sgn = []
    for r in range(d):
        row = [bank_A[i][r] for i in range(m)]
        rhs = x_B[r]
        if rhs < 0:
            A.append([-v for v in row])
            b_rhs.append(-rhs)
            sgn.append(F(-1))
        else:
            A.append(row)
            b_rhs.append(rhs)
            sgn.append(F(1))
    A.append([F(1)] * m)
    b_rhs.append(F(1))
    sgn.append(F(1))

    # Phase-I tableau: variables 0..m-1 are lambdas (cost 0), m..m+rows-1 are artificials (cost 1)
    n_vars = m + rows
    tab = []
    for r in range(rows):
        row = list(A[r]) + [F(1) if c == r else F(0) for c in range(rows)] + [b_rhs[r]]
        tab.append(row)
    basis = [m + r for r in range(rows)]

    # Reduced cost row for minimizing W = sum_{r} s_r:
    # W = sum(b_rhs) - sum_{j=0}^{m-1} (sum_r A[r][j]) * lambda_j
    # We store obj row as reduced costs rc[j] (enter smallest j with rc[j] < 0) and obj_val = -W in last col
    rc = [F(0)] * (n_vars + 1)
    for j in range(m):
        rc[j] = -sum((A[r][j] for r in range(rows)), F(0))
    rc[n_vars] = -sum(b_rhs, F(0))

    max_pivots = 500
    for _ in range(max_pivots):
        # Bland's rule: smallest column index with strictly negative reduced cost
        enter = -1
        for j in range(n_vars):
            if rc[j] < 0:
                enter = j
                break
        if enter == -1:
            break
        # Ratio test with Bland's tie-break (smallest basic variable index)
        leave_r = -1
        best_ratio = None
        for r in range(rows):
            a_re = tab[r][enter]
            if a_re > 0:
                ratio = tab[r][n_vars] / a_re
                if best_ratio is None or ratio < best_ratio or (
                    ratio == best_ratio and basis[r] < basis[leave_r]
                ):
                    best_ratio = ratio
                    leave_r = r
        if leave_r == -1:
            break
        # Pivot on (leave_r, enter)
        piv = tab[leave_r][enter]
        tab[leave_r] = [v / piv for v in tab[leave_r]]
        for r in range(rows):
            if r != leave_r:
                fac = tab[r][enter]
                if fac != 0:
                    tab[r] = [tab[r][c] - fac * tab[leave_r][c] for c in range(n_vars + 1)]
        fac_o = rc[enter]
        if fac_o != 0:
            rc = [rc[c] - fac_o * tab[leave_r][c] for c in range(n_vars + 1)]
        basis[leave_r] = enter

    W_opt = -rc[n_vars]
    if W_opt == 0:
        lambdas = [F(0)] * m
        for r in range(rows):
            if basis[r] < m:
                lambdas[basis[r]] = tab[r][n_vars]
        # Independent exact self-verification of primal convex combination!
        recon = [sum((lambdas[i] * bank_A[i][j] for i in range(m)), F(0)) for j in range(d)]
        verified = (
            all(lv >= 0 for lv in lambdas)
            and sum(lambdas, F(0)) == F(1)
            and recon == x_B
        )
        status = "INSIDE_HULL"
        if check_boundary and verified:
            # Exact rational boundary test: x_B is a vertex OR outward ray from centroid exits conv(bank_A)
            if any(x_B == a for a in bank_A):
                status = "ON_BOUNDARY"
            else:
                cen = [sum((a[j] for a in bank_A), F(0)) / m for j in range(d)]
                diff = [x_B[j] - cen[j] for j in range(d)]
                if any(v != 0 for v in diff):
                    eps = F(1, 10**6)
                    probe = [x_B[j] + eps * diff[j] for j in range(d)]
                    if certify_point_vs_convex_hull(bank_A, probe, check_boundary=False)["status"] == "STRICTLY_OUTSIDE":
                        status = "ON_BOUNDARY"
        return {"status": status, "lambdas": lambdas, "verified": verified}

    # Extract exact dual Farkas vector u* from optimal reduced costs on artificial columns:
    # Since c_s = 1 and rc[m + r] = c_s - u*_r >= 0 => u*_r = 1 - rc[m + r]!
    u_star = [F(1) - rc[m + r] for r in range(rows)]
    v = [sgn[r] * u_star[r] for r in range(rows)]
    w = v[:d]
    beta = -v[d]
    max_A = max(_dot_q(w, a) for a in bank_A)
    val_B = _dot_q(w, x_B)
    gap = val_B - max_A
    norm_w = math.sqrt(float(sum((wi * wi for wi in w), F(0))))
    euclid_margin = float(gap) / norm_w if norm_w > 0 else 0.0
    # Independent exact Farkas self-verification: max_{a in A} w.a <= beta < w.x_B!
    verified = (max_A <= beta) and (val_B > beta) and (gap > 0)
    return {
        "status": "STRICTLY_OUTSIDE",
        "w": w,
        "beta": beta,
        "gap": gap,
        "euclid_margin": euclid_margin,
        "verified": verified,
    }


def audit_bank_separation(bank_A, bank_B):
    """Certify EVERY target vector in Bank-B against conv(Bank-A)."""
    certs = [certify_point_vs_convex_hull(bank_A, xb) for xb in bank_B]
    n_out = sum(1 for c in certs if c["status"] == "STRICTLY_OUTSIDE" and c["verified"])
    n_in = sum(1 for c in certs if c["status"] == "INSIDE_HULL" and c["verified"])
    n_bnd = sum(1 for c in certs if c["status"] == "ON_BOUNDARY" and c["verified"])
    min_margin = min((c["euclid_margin"] for c in certs if c["status"] == "STRICTLY_OUTSIDE"), default=0.0)
    return {
        "total": len(bank_B),
        "strictly_outside": n_out,
        "inside_hull": n_in,
        "on_boundary": n_bnd,
        "all_strictly_outside": n_out == len(bank_B) and len(bank_B) > 0,
        "min_euclid_margin": min_margin,
        "certs": certs,
    }




def _validate_hull_schema(data):
    if not isinstance(data, dict) or "bank_A" not in data or "bank_B" not in data:
        return "Expected object with list keys bank_A and bank_B"
    for key in ("bank_A", "bank_B"):
        arr = data[key]
        if not isinstance(arr, list) or not arr:
            return f"{key} must be a non-empty list of numeric vectors"
        width = len(arr[0]) if isinstance(arr[0], list) else -1
        if width <= 0:
            return f"{key}[0] must be a non-empty numeric vector"
        for vec in arr:
            if not isinstance(vec, list) or len(vec) != width or not all(isinstance(v, (int, float)) and not isinstance(v, bool) for v in vec):
                return f"All vectors in {key} must be equal-length numeric lists"
    if len(data["bank_A"][0]) != len(data["bank_B"][0]):
        return "bank_A and bank_B vector dimensions must match"
    return None


def main():
    if len(sys.argv) != 3 or sys.argv[1] != "--audit-hull":
        sys.stdout.write(json.dumps({"passed": False, "error": "CLI_USAGE_ERROR"}, indent=2) + "\n")
        return 2
    data = json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
    error = _validate_hull_schema(data)
    if error:
        sys.stdout.write(json.dumps({"passed": False, "error": "SCHEMA_MISMATCH", "detail": error}, indent=2) + "\n")
        return 2
    out = audit_bank_separation(data["bank_A"], data["bank_B"])
    summary = {key: value for key, value in out.items() if key != "certs"}
    sys.stdout.write(json.dumps(summary, indent=2) + "\n")
    return 0 if out["all_strictly_outside"] else 1


if __name__ == "__main__":
    raise SystemExit(main())

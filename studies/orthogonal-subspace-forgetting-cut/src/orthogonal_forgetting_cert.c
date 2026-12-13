/* Exact C11 certifier and throughput benchmark for the orthogonal subspace
 * forgetting cut. Compiles cleanly under:
 *   cc -std=c11 -O3 -Wall -Wextra -Werror -pedantic
 *   cc -std=c11 -O1 -g -fsanitize=address,undefined -Wall -Wextra -Werror -pedantic
 *
 * Uses overflow-checked 128-bit exact integer arithmetic for all algebraic
 * invariants and strict IEEE-754 binary64 (-std=c11 disables FP contraction)
 * for the ill-conditioned Lauchli forgetting-leak controls.
 */

#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif

#include <inttypes.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

__extension__ typedef __int128 i128;
__extension__ typedef unsigned __int128 u128;

#define MAX_D 5
#define MAX_R 4
#define MAX_M 4
#define C_SWEEP_LEN 4
#define LAUCHLI_EXPONENT 27
#define LEAN_THEOREM_COUNT 72
#define LEAN_AXIOM_COUNT 0

static const int C_SWEEP_VALUES[C_SWEEP_LEN] = {-2, 0, 1, 3};

static u128 u128_max_i128_pos(void) {
    return (~(u128)0) >> 1;
}

static u128 i128_abs_u128(i128 x) {
    if (x >= 0) {
        return (u128)x;
    }
    return (u128)(-(x + 1)) + (u128)1;
}

static bool i128_add_checked(i128 a, i128 b, i128 *out) {
    i128 max_v = (i128)u128_max_i128_pos();
    i128 min_v = -max_v - 1;
    if (b > 0 && a > max_v - b) {
        return false;
    }
    if (b < 0 && a < min_v - b) {
        return false;
    }
    *out = a + b;
    return true;
}

static bool i128_sub_checked(i128 a, i128 b, i128 *out) {
    i128 max_v = (i128)u128_max_i128_pos();
    i128 min_v = -max_v - 1;
    if (b < 0 && a > max_v + b) {
        return false;
    }
    if (b > 0 && a < min_v + b) {
        return false;
    }
    *out = a - b;
    return true;
}

static bool i128_mul_checked(i128 a, i128 b, i128 *out) {
    if (a == 0 || b == 0) {
        *out = 0;
        return true;
    }
    bool neg = (a < 0) != (b < 0);
    u128 ua = i128_abs_u128(a);
    u128 ub = i128_abs_u128(b);
    u128 limit = neg ? (u128_max_i128_pos() + (u128)1) : u128_max_i128_pos();
    if (ua > limit / ub) {
        return false;
    }
    u128 prod = ua * ub;
    if (!neg) {
        *out = (i128)prod;
    } else if (prod == u128_max_i128_pos() + (u128)1) {
        i128 max_v = (i128)u128_max_i128_pos();
        *out = -max_v - 1;
    } else {
        *out = -(i128)prod;
    }
    return true;
}

static bool i128_mul_add_checked(i128 acc, i128 a, i128 b, i128 *out) {
    i128 prod = 0;
    if (!i128_mul_checked(a, b, &prod)) {
        return false;
    }
    return i128_add_checked(acc, prod, out);
}

static u128 u128_gcd(u128 a, u128 b) {
    while (b != 0) {
        u128 t = a % b;
        a = b;
        b = t;
    }
    return a;
}

static void i128_to_str(i128 val, char *buf, size_t cap) {
    char tmp[64];
    size_t idx = 0;
    bool neg = val < 0;
    u128 u = i128_abs_u128(val);
    if (u == 0) {
        tmp[idx++] = '0';
    } else {
        while (u > 0) {
            tmp[idx++] = (char)('0' + (int)(u % 10));
            u /= 10;
        }
    }
    size_t pos = 0;
    if (neg && pos + 1 < cap) {
        buf[pos++] = '-';
    }
    while (idx > 0 && pos + 1 < cap) {
        buf[pos++] = tmp[--idx];
    }
    buf[pos] = '\0';
}

static void f64_to_hex(double x, char *buf, size_t cap) {
    uint64_t bits = 0;
    memcpy(&bits, &x, sizeof(bits));
    (void)snprintf(buf, cap, "0x%016" PRIx64, bits);
}

static void f64_to_sci(double x, char *buf, size_t cap) {
    (void)snprintf(buf, cap, "%.12e", x);
}

/* Matrix container with small static capacity (up to 5x5). */
typedef struct {
    int rows;
    int cols;
    i128 v[MAX_D][MAX_D];
} Mat;

static Mat mat_zero(int rows, int cols) {
    Mat m;
    m.rows = rows;
    m.cols = cols;
    for (int i = 0; i < MAX_D; ++i) {
        for (int j = 0; j < MAX_D; ++j) {
            m.v[i][j] = 0;
        }
    }
    return m;
}

static Mat mat_identity(int n, i128 scale) {
    Mat m = mat_zero(n, n);
    for (int i = 0; i < n; ++i) {
        m.v[i][i] = scale;
    }
    return m;
}

static Mat mat_transpose(const Mat *a) {
    Mat t = mat_zero(a->cols, a->rows);
    for (int i = 0; i < a->rows; ++i) {
        for (int j = 0; j < a->cols; ++j) {
            t.v[j][i] = a->v[i][j];
        }
    }
    return t;
}

static bool mat_mul(const Mat *a, const Mat *b, Mat *out) {
    if (a->cols != b->rows) {
        return false;
    }
    Mat res = mat_zero(a->rows, b->cols);
    for (int i = 0; i < a->rows; ++i) {
        for (int j = 0; j < b->cols; ++j) {
            i128 acc = 0;
            for (int k = 0; k < a->cols; ++k) {
                if (!i128_mul_add_checked(acc, a->v[i][k], b->v[k][j], &acc)) {
                    return false;
                }
            }
            res.v[i][j] = acc;
        }
    }
    *out = res;
    return true;
}

static bool mat_add(const Mat *a, const Mat *b, Mat *out) {
    if (a->rows != b->rows || a->cols != b->cols) {
        return false;
    }
    Mat res = mat_zero(a->rows, a->cols);
    for (int i = 0; i < a->rows; ++i) {
        for (int j = 0; j < a->cols; ++j) {
            if (!i128_add_checked(a->v[i][j], b->v[i][j], &res.v[i][j])) {
                return false;
            }
        }
    }
    *out = res;
    return true;
}

static bool mat_sub(const Mat *a, const Mat *b, Mat *out) {
    if (a->rows != b->rows || a->cols != b->cols) {
        return false;
    }
    Mat res = mat_zero(a->rows, a->cols);
    for (int i = 0; i < a->rows; ++i) {
        for (int j = 0; j < a->cols; ++j) {
            if (!i128_sub_checked(a->v[i][j], b->v[i][j], &res.v[i][j])) {
                return false;
            }
        }
    }
    *out = res;
    return true;
}

static bool mat_scale(i128 s, const Mat *a, Mat *out) {
    Mat res = mat_zero(a->rows, a->cols);
    for (int i = 0; i < a->rows; ++i) {
        for (int j = 0; j < a->cols; ++j) {
            if (!i128_mul_checked(s, a->v[i][j], &res.v[i][j])) {
                return false;
            }
        }
    }
    *out = res;
    return true;
}

static bool mat_vec(const Mat *a, const i128 *vec, i128 *out) {
    for (int i = 0; i < a->rows; ++i) {
        i128 acc = 0;
        for (int k = 0; k < a->cols; ++k) {
            if (!i128_mul_add_checked(acc, a->v[i][k], vec[k], &acc)) {
                return false;
            }
        }
        out[i] = acc;
    }
    return true;
}

static bool mat_eq(const Mat *a, const Mat *b) {
    if (a->rows != b->rows || a->cols != b->cols) {
        return false;
    }
    for (int i = 0; i < a->rows; ++i) {
        for (int j = 0; j < a->cols; ++j) {
            if (a->v[i][j] != b->v[i][j]) {
                return false;
            }
        }
    }
    return true;
}

static bool mat_is_sym(const Mat *a) {
    if (a->rows != a->cols) {
        return false;
    }
    for (int i = 0; i < a->rows; ++i) {
        for (int j = i + 1; j < a->cols; ++j) {
            if (a->v[i][j] != a->v[j][i]) {
                return false;
            }
        }
    }
    return true;
}

static bool mat_is_zero(const Mat *a) {
    for (int i = 0; i < a->rows; ++i) {
        for (int j = 0; j < a->cols; ++j) {
            if (a->v[i][j] != 0) {
                return false;
            }
        }
    }
    return true;
}

static bool vec_is_zero(const i128 *v, int n) {
    for (int i = 0; i < n; ++i) {
        if (v[i] != 0) {
            return false;
        }
    }
    return true;
}

static bool mat_trace(const Mat *a, i128 *out) {
    i128 acc = 0;
    for (int i = 0; i < a->rows; ++i) {
        if (!i128_add_checked(acc, a->v[i][i], &acc)) {
            return false;
        }
    }
    *out = acc;
    return true;
}

static bool mat_frob_inner(const Mat *a, const Mat *b, i128 *out) {
    if (a->rows != b->rows || a->cols != b->cols) {
        return false;
    }
    i128 acc = 0;
    for (int i = 0; i < a->rows; ++i) {
        for (int j = 0; j < a->cols; ++j) {
            if (!i128_mul_add_checked(acc, a->v[i][j], b->v[i][j], &acc)) {
                return false;
            }
        }
    }
    *out = acc;
    return true;
}

static bool mat_frob_sq(const Mat *a, i128 *out) {
    return mat_frob_inner(a, a, out);
}

static bool mat_det_checked(const Mat *m, i128 *out) {
    int n = m->rows;
    if (n != m->cols) {
        return false;
    }
    if (n == 0) {
        *out = 1;
        return true;
    }
    if (n == 1) {
        *out = m->v[0][0];
        return true;
    }
    if (n == 2) {
        i128 p1 = 0, p2 = 0;
        if (!i128_mul_checked(m->v[0][0], m->v[1][1], &p1)) {
            return false;
        }
        if (!i128_mul_checked(m->v[0][1], m->v[1][0], &p2)) {
            return false;
        }
        return i128_sub_checked(p1, p2, out);
    }
    i128 total = 0;
    for (int col = 0; col < n; ++col) {
        Mat minor = mat_zero(n - 1, n - 1);
        for (int r = 1; r < n; ++r) {
            int mc = 0;
            for (int c = 0; c < n; ++c) {
                if (c == col) {
                    continue;
                }
                minor.v[r - 1][mc++] = m->v[r][c];
            }
        }
        i128 sub_det = 0;
        if (!mat_det_checked(&minor, &sub_det)) {
            return false;
        }
        i128 term = 0;
        if (!i128_mul_checked(m->v[0][col], sub_det, &term)) {
            return false;
        }
        if (col & 1) {
            if (!i128_sub_checked(total, term, &total)) {
                return false;
            }
        } else {
            if (!i128_add_checked(total, term, &total)) {
                return false;
            }
        }
    }
    *out = total;
    return true;
}

static bool mat_adjugate_checked(const Mat *m, Mat *out) {
    int n = m->rows;
    if (n != m->cols) {
        return false;
    }
    if (n == 1) {
        *out = mat_identity(1, 1);
        return true;
    }
    Mat adj = mat_zero(n, n);
    for (int i = 0; i < n; ++i) {
        for (int j = 0; j < n; ++j) {
            Mat minor = mat_zero(n - 1, n - 1);
            int mr = 0;
            for (int r = 0; r < n; ++r) {
                if (r == i) {
                    continue;
                }
                int mc = 0;
                for (int c = 0; c < n; ++c) {
                    if (c == j) {
                        continue;
                    }
                    minor.v[mr][mc++] = m->v[r][c];
                }
                mr++;
            }
            i128 sub_det = 0;
            if (!mat_det_checked(&minor, &sub_det)) {
                return false;
            }
            if ((i + j) & 1) {
                i128 neg_det = 0;
                if (!i128_sub_checked(0, sub_det, &neg_det)) {
                    return false;
                }
                adj.v[j][i] = neg_det;
            } else {
                adj.v[j][i] = sub_det;
            }
        }
    }
    *out = adj;
    return true;
}

static bool build_projector_from_u(
    const Mat *u,
    Mat *g_out,
    Mat *adj_out,
    i128 *det_out,
    Mat *pu_out,
    Mat *pperp_out
) {
    Mat ut = mat_transpose(u);
    Mat g;
    if (!mat_mul(&ut, u, &g)) {
        return false;
    }
    i128 det_g = 0;
    if (!mat_det_checked(&g, &det_g) || det_g <= 0) {
        return false;
    }
    Mat adj_g;
    if (!mat_adjugate_checked(&g, &adj_g)) {
        return false;
    }
    Mat ua, pu;
    if (!mat_mul(u, &adj_g, &ua) || !mat_mul(&ua, &ut, &pu)) {
        return false;
    }
    Mat id_scaled = mat_identity(u->rows, det_g);
    Mat pperp;
    if (!mat_sub(&id_scaled, &pu, &pperp)) {
        return false;
    }
    *g_out = g;
    *adj_out = adj_g;
    *det_out = det_g;
    *pu_out = pu;
    *pperp_out = pperp;
    return true;
}

/* --- Case Specifications --- */

typedef struct {
    const char *name;
    int d;
    int r;
    int m;
    i128 u_cols[MAX_R][MAX_D];
    i128 dw1[MAX_M][MAX_D];
    i128 dw2[MAX_M][MAX_D];
    i128 alpha[MAX_R];
    bool has_duality;
    i128 duality_n[MAX_D];
} ProjectionSpec;

typedef struct {
    const char *name;
    int d;
    int r;
    int m;
    i128 gram_det;
    i128 trace_pu;
    i128 trace_pperp;
    bool gram_symmetric;
    bool gram_adjugate_exact;
    bool pu_symmetric;
    bool pperp_symmetric;
    bool pu_scaled_idempotent;
    bool pperp_scaled_idempotent;
    bool cross_orthogonality_zero;
    bool trace_rank_exact;
    bool trace_codim_exact;
    bool task_a_drift_step1_zero;
    bool task_a_drift_step2_zero;
    i128 frobenius_cross_inner;
    i128 frobenius_dw_sq;
    i128 frobenius_scaled_total_sq;
    i128 frobenius_pu_sq;
    i128 frobenius_pperp_sq;
    bool pythagorean_exact;
    bool duality_normal_checked;
    bool duality_normal_exact;
    i128 duality_normal_norm_sq;
} ProjectionResult;

typedef struct {
    const char *name;
    int d;
    int r_a;
    int r_b;
    i128 u_a_cols[MAX_R][MAX_D];
    i128 u_b_cols[MAX_R][MAX_D];
} InterferenceSpec;

typedef struct {
    int c;
    i128 lhs_scaled;
    i128 rhs_scaled;
    i128 upper_bound_scaled;
    i128 capacity_ceiling_scaled;
    bool identity_exact;
    bool upper_bound_holds;
    bool upper_bound_tight;
    bool capacity_ceiling_holds;
} CSweepResult;

typedef struct {
    const char *name;
    int d;
    int r_a;
    int r_b;
    i128 g_a;
    i128 g_b;
    i128 tr_pq_num;
    i128 tr_pq_den;
    i128 pq_frob_sq_scaled;
    i128 comp_frob_sq_scaled;
    int pigeonhole_floor;
    bool pigeonhole_active;
    bool orthogonality_exact;
    bool cauchy_schwarz_holds;
    bool complement_identity_holds;
    bool pigeonhole_floor_holds;
    CSweepResult c_sweep[C_SWEEP_LEN];
} InterferenceResult;

typedef struct {
    const char *name;
    int d;
    int ranks[3];
    int rank_sum;
    i128 gram_dets[3];
    bool pairwise_orthogonal;
    bool combined_p12_symmetric;
    bool combined_p12_scaled_idempotent;
    bool combined_p12_orth_p3;
    bool capacity_holds;
} ThreeTaskResult;

typedef struct {
    int s_exponent;
    i128 s_value;
    i128 exact_det_3;
    double f64_g00_3;
    double f64_g01_3;
    double f64_det_3;
    bool f64_normal_eq_collapsed;
    i128 exact_drift_3;

    i128 exact_det_4;
    i128 exact_drift_4;
    double cgs_q0_q1_abs;
    double cgs_q1_q2_abs;
    double cgs_proj_x_l2;
    double cgs_drift_l2;
    double mgs_q1_q2_abs;
    double mgs_proj_x_l2;
    double mgs_drift_l2;
    bool cgs_orthogonality_lost;
    bool cgs_forgetting_leaked;
    bool mgs_forgetting_leaked;
} Binary64ControlsResult;

#define NUM_PROJ_CASES 6
#define NUM_INTERF_CASES 7

typedef struct {
    ProjectionResult proj[NUM_PROJ_CASES];
    InterferenceResult interf[NUM_INTERF_CASES];
    ThreeTaskResult three;
    Binary64ControlsResult ctrl;
} FullCertResult;

static Mat mat_from_cols(int d, int r, const i128 *cols_flat) {
    Mat u = mat_zero(d, r);
    for (int i = 0; i < d; ++i) {
        for (int j = 0; j < r; ++j) {
            u.v[i][j] = cols_flat[j * MAX_D + i];
        }
    }
    return u;
}

static Mat mat_from_rows(int rows, int cols, const i128 *rows_flat) {
    Mat m = mat_zero(rows, cols);
    for (int i = 0; i < rows; ++i) {
        for (int j = 0; j < cols; ++j) {
            m.v[i][j] = rows_flat[i * MAX_D + j];
        }
    }
    return m;
}

static void init_projection_specs(ProjectionSpec specs[NUM_PROJ_CASES], i128 zero_barrier) {
    i128 s = ((i128)1 << LAUCHLI_EXPONENT) + zero_barrier;
    memset(specs, 0, sizeof(ProjectionSpec) * NUM_PROJ_CASES);

    /* 0: d2_r1_oblique */
    specs[0].name = "d2_r1_oblique";
    specs[0].d = 2; specs[0].r = 1; specs[0].m = 2;
    specs[0].u_cols[0][0] = 3 + zero_barrier; specs[0].u_cols[0][1] = 2;
    specs[0].dw1[0][0] = 2; specs[0].dw1[0][1] = -1;
    specs[0].dw1[1][0] = 1; specs[0].dw1[1][1] = 3;
    specs[0].dw2[0][0] = -1; specs[0].dw2[0][1] = 2;
    specs[0].dw2[1][0] = 3; specs[0].dw2[1][1] = -2;
    specs[0].alpha[0] = 5;
    specs[0].has_duality = true;
    specs[0].duality_n[0] = -2; specs[0].duality_n[1] = 3 + zero_barrier;

    /* 1: d3_r1_general */
    specs[1].name = "d3_r1_general";
    specs[1].d = 3; specs[1].r = 1; specs[1].m = 2;
    specs[1].u_cols[0][0] = 2 + zero_barrier; specs[1].u_cols[0][1] = -1; specs[1].u_cols[0][2] = 3;
    specs[1].dw1[0][0] = 1; specs[1].dw1[0][1] = 2; specs[1].dw1[0][2] = -1;
    specs[1].dw1[1][0] = 3; specs[1].dw1[1][1] = -1; specs[1].dw1[1][2] = 2;
    specs[1].dw2[0][0] = -2; specs[1].dw2[0][1] = 1; specs[1].dw2[0][2] = 1;
    specs[1].dw2[1][0] = 0; specs[1].dw2[1][1] = 2; specs[1].dw2[1][2] = -3;
    specs[1].alpha[0] = -4;
    specs[1].has_duality = false;

    /* 2: d3_r2_gram_adjugate */
    specs[2].name = "d3_r2_gram_adjugate";
    specs[2].d = 3; specs[2].r = 2; specs[2].m = 3;
    specs[2].u_cols[0][0] = 1 + zero_barrier; specs[2].u_cols[0][1] = 2; specs[2].u_cols[0][2] = 1;
    specs[2].u_cols[1][0] = 2; specs[2].u_cols[1][1] = -1; specs[2].u_cols[1][2] = 3;
    specs[2].dw1[0][0] = 1; specs[2].dw1[0][1] = -2; specs[2].dw1[0][2] = 1;
    specs[2].dw1[1][0] = 0; specs[2].dw1[1][1] = 3; specs[2].dw1[1][2] = -1;
    specs[2].dw1[2][0] = 2; specs[2].dw1[2][1] = 1; specs[2].dw1[2][2] = -2;
    specs[2].dw2[0][0] = -1; specs[2].dw2[0][1] = 1; specs[2].dw2[0][2] = 2;
    specs[2].dw2[1][0] = 2; specs[2].dw2[1][1] = -1; specs[2].dw2[1][2] = 0;
    specs[2].dw2[2][0] = 1; specs[2].dw2[2][1] = -3; specs[2].dw2[2][2] = 1;
    specs[2].alpha[0] = 3; specs[2].alpha[1] = -2;
    specs[2].has_duality = true;
    specs[2].duality_n[0] = 7; specs[2].duality_n[1] = -1; specs[2].duality_n[2] = -5;

    /* 3: d3_r2_lauchli_2p27 */
    specs[3].name = "d3_r2_lauchli_2p27";
    specs[3].d = 3; specs[3].r = 2; specs[3].m = 3;
    specs[3].u_cols[0][0] = s; specs[3].u_cols[0][1] = 1; specs[3].u_cols[0][2] = 0;
    specs[3].u_cols[1][0] = s; specs[3].u_cols[1][1] = 0; specs[3].u_cols[1][2] = 1;
    specs[3].dw1[0][0] = 1; specs[3].dw1[0][1] = -2; specs[3].dw1[0][2] = 1;
    specs[3].dw1[1][0] = 0; specs[3].dw1[1][1] = 1; specs[3].dw1[1][2] = -1;
    specs[3].dw1[2][0] = 2; specs[3].dw1[2][1] = 0; specs[3].dw1[2][2] = 1;
    specs[3].dw2[0][0] = -1; specs[3].dw2[0][1] = 1; specs[3].dw2[0][2] = 2;
    specs[3].dw2[1][0] = 1; specs[3].dw2[1][1] = -2; specs[3].dw2[1][2] = 1;
    specs[3].dw2[2][0] = 0; specs[3].dw2[2][1] = 1; specs[3].dw2[2][2] = -1;
    specs[3].alpha[0] = 2; specs[3].alpha[1] = -3;
    specs[3].has_duality = true;
    specs[3].duality_n[0] = 1; specs[3].duality_n[1] = -s; specs[3].duality_n[2] = -s;

    /* 4: d4_r3_lauchli_2p27 */
    specs[4].name = "d4_r3_lauchli_2p27";
    specs[4].d = 4; specs[4].r = 3; specs[4].m = 4;
    specs[4].u_cols[0][0] = s; specs[4].u_cols[0][1] = 1; specs[4].u_cols[0][2] = 0; specs[4].u_cols[0][3] = 0;
    specs[4].u_cols[1][0] = s; specs[4].u_cols[1][1] = 0; specs[4].u_cols[1][2] = 1; specs[4].u_cols[1][3] = 0;
    specs[4].u_cols[2][0] = s; specs[4].u_cols[2][1] = 0; specs[4].u_cols[2][2] = 0; specs[4].u_cols[2][3] = 1;
    specs[4].dw1[0][0] = 1; specs[4].dw1[0][1] = -2; specs[4].dw1[0][2] = 1; specs[4].dw1[0][3] = 0;
    specs[4].dw1[1][0] = 0; specs[4].dw1[1][1] = 1; specs[4].dw1[1][2] = -1; specs[4].dw1[1][3] = 2;
    specs[4].dw1[2][0] = 2; specs[4].dw1[2][1] = 0; specs[4].dw1[2][2] = 1; specs[4].dw1[2][3] = -1;
    specs[4].dw1[3][0] = -1; specs[4].dw1[3][1] = 1; specs[4].dw1[3][2] = 2; specs[4].dw1[3][3] = 1;
    specs[4].dw2[0][0] = -1; specs[4].dw2[0][1] = 1; specs[4].dw2[0][2] = 0; specs[4].dw2[0][3] = 2;
    specs[4].dw2[1][0] = 2; specs[4].dw2[1][1] = -1; specs[4].dw2[1][2] = 1; specs[4].dw2[1][3] = 0;
    specs[4].dw2[2][0] = 0; specs[4].dw2[2][1] = 2; specs[4].dw2[2][2] = -1; specs[4].dw2[2][3] = 1;
    specs[4].dw2[3][0] = 1; specs[4].dw2[3][1] = 0; specs[4].dw2[3][2] = -2; specs[4].dw2[3][3] = 1;
    specs[4].alpha[0] = 2; specs[4].alpha[1] = -3; specs[4].alpha[2] = 5;
    specs[4].has_duality = true;
    specs[4].duality_n[0] = 1; specs[4].duality_n[1] = -s; specs[4].duality_n[2] = -s; specs[4].duality_n[3] = -s;

    /* 5: d5_r2_nonorth_general */
    specs[5].name = "d5_r2_nonorth_general";
    specs[5].d = 5; specs[5].r = 2; specs[5].m = 3;
    specs[5].u_cols[0][0] = 1 + zero_barrier; specs[5].u_cols[0][1] = -1; specs[5].u_cols[0][2] = 2; specs[5].u_cols[0][3] = 0; specs[5].u_cols[0][4] = 1;
    specs[5].u_cols[1][0] = 2; specs[5].u_cols[1][1] = 1; specs[5].u_cols[1][2] = 1; specs[5].u_cols[1][3] = 3; specs[5].u_cols[1][4] = 1;
    specs[5].dw1[0][0] = 1; specs[5].dw1[0][1] = 0; specs[5].dw1[0][2] = -1; specs[5].dw1[0][3] = 2; specs[5].dw1[0][4] = 1;
    specs[5].dw1[1][0] = -2; specs[5].dw1[1][1] = 1; specs[5].dw1[1][2] = 1; specs[5].dw1[1][3] = 0; specs[5].dw1[1][4] = -1;
    specs[5].dw1[2][0] = 0; specs[5].dw1[2][1] = 2; specs[5].dw1[2][2] = -1; specs[5].dw1[2][3] = 1; specs[5].dw1[2][4] = 2;
    specs[5].dw2[0][0] = 2; specs[5].dw2[0][1] = -1; specs[5].dw2[0][2] = 0; specs[5].dw2[0][3] = 1; specs[5].dw2[0][4] = -1;
    specs[5].dw2[1][0] = 1; specs[5].dw2[1][1] = 1; specs[5].dw2[1][2] = -2; specs[5].dw2[1][3] = 1; specs[5].dw2[1][4] = 0;
    specs[5].dw2[2][0] = -1; specs[5].dw2[2][1] = 0; specs[5].dw2[2][2] = 2; specs[5].dw2[2][3] = -1; specs[5].dw2[2][4] = 1;
    specs[5].alpha[0] = 3; specs[5].alpha[1] = -2;
    specs[5].has_duality = false;
}

static void init_interference_specs(InterferenceSpec specs[NUM_INTERF_CASES], i128 zero_barrier) {
    memset(specs, 0, sizeof(InterferenceSpec) * NUM_INTERF_CASES);

    /* 0: d4_orth_r2_r2 */
    specs[0].name = "d4_orth_r2_r2";
    specs[0].d = 4; specs[0].r_a = 2; specs[0].r_b = 2;
    specs[0].u_a_cols[0][0] = 1 + zero_barrier; specs[0].u_a_cols[0][1] = 1; specs[0].u_a_cols[0][2] = 0; specs[0].u_a_cols[0][3] = 0;
    specs[0].u_a_cols[1][0] = 2; specs[0].u_a_cols[1][1] = 0; specs[0].u_a_cols[1][2] = 1; specs[0].u_a_cols[1][3] = -1;
    specs[0].u_b_cols[0][0] = 1; specs[0].u_b_cols[0][1] = -1; specs[0].u_b_cols[0][2] = 0; specs[0].u_b_cols[0][3] = 2;
    specs[0].u_b_cols[1][0] = 1; specs[0].u_b_cols[1][1] = -1; specs[0].u_b_cols[1][2] = 1; specs[0].u_b_cols[1][3] = 3;

    /* 1: d3_partial_r1_r1 */
    specs[1].name = "d3_partial_r1_r1";
    specs[1].d = 3; specs[1].r_a = 1; specs[1].r_b = 1;
    specs[1].u_a_cols[0][0] = 1 + zero_barrier; specs[1].u_a_cols[0][1] = 1; specs[1].u_a_cols[0][2] = 0;
    specs[1].u_b_cols[0][0] = 1; specs[1].u_b_cols[0][1] = 0; specs[1].u_b_cols[0][2] = 1;

    /* 2: d4_oblique_r2_r2_nonorth */
    specs[2].name = "d4_oblique_r2_r2_nonorth";
    specs[2].d = 4; specs[2].r_a = 2; specs[2].r_b = 2;
    specs[2].u_a_cols[0][0] = 1 + zero_barrier; specs[2].u_a_cols[0][1] = 1; specs[2].u_a_cols[0][2] = 0; specs[2].u_a_cols[0][3] = 0;
    specs[2].u_a_cols[1][0] = 0; specs[2].u_a_cols[1][1] = 1; specs[2].u_a_cols[1][2] = 1; specs[2].u_a_cols[1][3] = 0;
    specs[2].u_b_cols[0][0] = 1; specs[2].u_b_cols[0][1] = 0; specs[2].u_b_cols[0][2] = 1; specs[2].u_b_cols[0][3] = 0;
    specs[2].u_b_cols[1][0] = 0; specs[2].u_b_cols[1][1] = 1; specs[2].u_b_cols[1][2] = 0; specs[2].u_b_cols[1][3] = 1;

    /* 3: d3_pigeonhole_r2_r2 */
    specs[3].name = "d3_pigeonhole_r2_r2";
    specs[3].d = 3; specs[3].r_a = 2; specs[3].r_b = 2;
    specs[3].u_a_cols[0][0] = 1 + zero_barrier; specs[3].u_a_cols[0][1] = 1; specs[3].u_a_cols[0][2] = 0;
    specs[3].u_a_cols[1][0] = 0; specs[3].u_a_cols[1][1] = 1; specs[3].u_a_cols[1][2] = 1;
    specs[3].u_b_cols[0][0] = 1; specs[3].u_b_cols[0][1] = 0; specs[3].u_b_cols[0][2] = 1;
    specs[3].u_b_cols[1][0] = 1; specs[3].u_b_cols[1][1] = -1; specs[3].u_b_cols[1][2] = 1;

    /* 4: d4_pigeonhole_r3_r2 */
    specs[4].name = "d4_pigeonhole_r3_r2";
    specs[4].d = 4; specs[4].r_a = 3; specs[4].r_b = 2;
    specs[4].u_a_cols[0][0] = 1 + zero_barrier; specs[4].u_a_cols[0][1] = 1; specs[4].u_a_cols[0][2] = 0; specs[4].u_a_cols[0][3] = 0;
    specs[4].u_a_cols[1][0] = 0; specs[4].u_a_cols[1][1] = 1; specs[4].u_a_cols[1][2] = 1; specs[4].u_a_cols[1][3] = 0;
    specs[4].u_a_cols[2][0] = 0; specs[4].u_a_cols[2][1] = 0; specs[4].u_a_cols[2][2] = 1; specs[4].u_a_cols[2][3] = 1;
    specs[4].u_b_cols[0][0] = 1; specs[4].u_b_cols[0][1] = 0; specs[4].u_b_cols[0][2] = -1; specs[4].u_b_cols[0][3] = 1;
    specs[4].u_b_cols[1][0] = 1; specs[4].u_b_cols[1][1] = 2; specs[4].u_b_cols[1][2] = 0; specs[4].u_b_cols[1][3] = -1;

    /* 5: d4_pigeonhole_r3_r3 */
    specs[5].name = "d4_pigeonhole_r3_r3";
    specs[5].d = 4; specs[5].r_a = 3; specs[5].r_b = 3;
    specs[5].u_a_cols[0][0] = 1 + zero_barrier; specs[5].u_a_cols[0][1] = 1; specs[5].u_a_cols[0][2] = 0; specs[5].u_a_cols[0][3] = 0;
    specs[5].u_a_cols[1][0] = 0; specs[5].u_a_cols[1][1] = 1; specs[5].u_a_cols[1][2] = 1; specs[5].u_a_cols[1][3] = 0;
    specs[5].u_a_cols[2][0] = 1; specs[5].u_a_cols[2][1] = 0; specs[5].u_a_cols[2][2] = 1; specs[5].u_a_cols[2][3] = 2;
    specs[5].u_b_cols[0][0] = 1; specs[5].u_b_cols[0][1] = 0; specs[5].u_b_cols[0][2] = 1; specs[5].u_b_cols[0][3] = 0;
    specs[5].u_b_cols[1][0] = 0; specs[5].u_b_cols[1][1] = 1; specs[5].u_b_cols[1][2] = 0; specs[5].u_b_cols[1][3] = 1;
    specs[5].u_b_cols[2][0] = 1; specs[5].u_b_cols[2][1] = -1; specs[5].u_b_cols[2][2] = 2; specs[5].u_b_cols[2][3] = 1;

    /* 6: d5_pigeonhole_r3_r4 */
    specs[6].name = "d5_pigeonhole_r3_r4";
    specs[6].d = 5; specs[6].r_a = 3; specs[6].r_b = 4;
    specs[6].u_a_cols[0][0] = 1 + zero_barrier; specs[6].u_a_cols[0][1] = 1; specs[6].u_a_cols[0][2] = 0; specs[6].u_a_cols[0][3] = 0; specs[6].u_a_cols[0][4] = 0;
    specs[6].u_a_cols[1][0] = 0; specs[6].u_a_cols[1][1] = 1; specs[6].u_a_cols[1][2] = 1; specs[6].u_a_cols[1][3] = 0; specs[6].u_a_cols[1][4] = 0;
    specs[6].u_a_cols[2][0] = 0; specs[6].u_a_cols[2][1] = 0; specs[6].u_a_cols[2][2] = 1; specs[6].u_a_cols[2][3] = 1; specs[6].u_a_cols[2][4] = 1;
    specs[6].u_b_cols[0][0] = 1; specs[6].u_b_cols[0][1] = 0; specs[6].u_b_cols[0][2] = 1; specs[6].u_b_cols[0][3] = 0; specs[6].u_b_cols[0][4] = 0;
    specs[6].u_b_cols[1][0] = 0; specs[6].u_b_cols[1][1] = 1; specs[6].u_b_cols[1][2] = 0; specs[6].u_b_cols[1][3] = 1; specs[6].u_b_cols[1][4] = 0;
    specs[6].u_b_cols[2][0] = 0; specs[6].u_b_cols[2][1] = 0; specs[6].u_b_cols[2][2] = 1; specs[6].u_b_cols[2][3] = 0; specs[6].u_b_cols[2][4] = 1;
    specs[6].u_b_cols[3][0] = 1; specs[6].u_b_cols[3][1] = -1; specs[6].u_b_cols[3][2] = 0; specs[6].u_b_cols[3][3] = 1; specs[6].u_b_cols[3][4] = -1;
}

static bool certify_projection_case(const ProjectionSpec *spec, ProjectionResult *out) {
    Mat u = mat_from_cols(spec->d, spec->r, &spec->u_cols[0][0]);
    Mat dw1 = mat_from_rows(spec->m, spec->d, &spec->dw1[0][0]);
    Mat dw2 = mat_from_rows(spec->m, spec->d, &spec->dw2[0][0]);
    Mat ut = mat_transpose(&u);

    Mat g, adj_g, pu, pperp;
    i128 det_g = 0;
    if (!build_projector_from_u(&u, &g, &adj_g, &det_g, &pu, &pperp)) {
        return false;
    }

    Mat ga, ag;
    if (!mat_mul(&g, &adj_g, &ga) || !mat_mul(&adj_g, &g, &ag)) {
        return false;
    }
    Mat id_r = mat_identity(spec->r, det_g);
    bool gram_sym = mat_is_sym(&g);
    bool ga_exact = mat_eq(&ga, &id_r) && mat_eq(&ag, &id_r);
    if (!gram_sym || !ga_exact) {
        return false;
    }

    Mat pu_sq, pperp_sq, det_pu, det_pperp, pu_pperp, pperp_pu;
    if (!mat_mul(&pu, &pu, &pu_sq) || !mat_mul(&pperp, &pperp, &pperp_sq)) {
        return false;
    }
    if (!mat_scale(det_g, &pu, &det_pu) || !mat_scale(det_g, &pperp, &det_pperp)) {
        return false;
    }
    if (!mat_mul(&pu, &pperp, &pu_pperp) || !mat_mul(&pperp, &pu, &pperp_pu)) {
        return false;
    }

    bool pu_sym = mat_is_sym(&pu);
    bool pperp_sym = mat_is_sym(&pperp);
    bool pu_idemp = mat_eq(&pu_sq, &det_pu);
    bool pperp_idemp = mat_eq(&pperp_sq, &det_pperp);
    bool cross_zero = mat_is_zero(&pu_pperp) && mat_is_zero(&pperp_pu);
    if (!pu_sym || !pperp_sym || !pu_idemp || !pperp_idemp || !cross_zero) {
        return false;
    }

    i128 tr_pu = 0, tr_pperp = 0, expected_tr_pu = 0, expected_tr_pperp = 0;
    if (!mat_trace(&pu, &tr_pu) || !mat_trace(&pperp, &tr_pperp)) {
        return false;
    }
    if (!i128_mul_checked((i128)spec->r, det_g, &expected_tr_pu) ||
        !i128_mul_checked((i128)(spec->d - spec->r), det_g, &expected_tr_pperp)) {
        return false;
    }
    bool trace_rank = (tr_pu == expected_tr_pu);
    bool trace_codim = (tr_pperp == expected_tr_pperp);
    if (!trace_rank || !trace_codim) {
        return false;
    }

    /* Task-A single-step and two-step activation invariance */
    i128 x_a[MAX_D] = {0};
    if (!mat_vec(&u, spec->alpha, x_a)) {
        return false;
    }
    Mat dw1_pperp, dw2_pperp, dw_sum_pperp;
    if (!mat_mul(&dw1, &pperp, &dw1_pperp) ||
        !mat_mul(&dw2, &pperp, &dw2_pperp) ||
        !mat_add(&dw1_pperp, &dw2_pperp, &dw_sum_pperp)) {
        return false;
    }
    i128 drift1_a[MAX_D] = {0}, pperp_x[MAX_D] = {0}, drift1_b[MAX_D] = {0}, drift2[MAX_D] = {0};
    if (!mat_vec(&dw1_pperp, x_a, drift1_a) ||
        !mat_vec(&pperp, x_a, pperp_x) ||
        !mat_vec(&dw1, pperp_x, drift1_b) ||
        !mat_vec(&dw_sum_pperp, x_a, drift2)) {
        return false;
    }
    bool drift1_zero = vec_is_zero(drift1_a, spec->m) && vec_is_zero(drift1_b, spec->m);
    bool drift2_zero = vec_is_zero(drift2, spec->m);
    if (!drift1_zero || !drift2_zero) {
        return false;
    }

    /* Frobenius orthogonality and Pythagorean balance */
    Mat dw1_pu;
    if (!mat_mul(&dw1, &pu, &dw1_pu)) {
        return false;
    }
    i128 cross_inner = 0, dw_sq = 0, det_sq = 0, scaled_total = 0, pu_frob = 0, pperp_frob = 0, rhs_sum = 0;
    if (!mat_frob_inner(&dw1_pu, &dw1_pperp, &cross_inner) ||
        !mat_frob_sq(&dw1, &dw_sq) ||
        !i128_mul_checked(det_g, det_g, &det_sq) ||
        !i128_mul_checked(det_sq, dw_sq, &scaled_total) ||
        !mat_frob_sq(&dw1_pu, &pu_frob) ||
        !mat_frob_sq(&dw1_pperp, &pperp_frob) ||
        !i128_add_checked(pu_frob, pperp_frob, &rhs_sum)) {
        return false;
    }
    bool pythag_exact = (cross_inner == 0) && (scaled_total == rhs_sum);
    if (!pythag_exact) {
        return false;
    }

    /* Codimension-1 duality normal check */
    bool duality_checked = spec->has_duality;
    bool duality_exact = false;
    i128 duality_norm_sq = 0;
    if (duality_checked) {
        Mat outer = mat_zero(spec->d, spec->d);
        for (int i = 0; i < spec->d; ++i) {
            if (!i128_mul_add_checked(duality_norm_sq, spec->duality_n[i], spec->duality_n[i], &duality_norm_sq)) {
                return false;
            }
            for (int j = 0; j < spec->d; ++j) {
                if (!i128_mul_checked(spec->duality_n[i], spec->duality_n[j], &outer.v[i][j])) {
                    return false;
                }
            }
        }
        i128 ut_n[MAX_D] = {0};
        if (!mat_vec(&ut, spec->duality_n, ut_n)) {
            return false;
        }
        duality_exact = (duality_norm_sq == det_g) && mat_eq(&outer, &pperp) && vec_is_zero(ut_n, spec->r);
        if (!duality_exact) {
            return false;
        }
    }

    out->name = spec->name;
    out->d = spec->d;
    out->r = spec->r;
    out->m = spec->m;
    out->gram_det = det_g;
    out->trace_pu = tr_pu;
    out->trace_pperp = tr_pperp;
    out->gram_symmetric = gram_sym;
    out->gram_adjugate_exact = ga_exact;
    out->pu_symmetric = pu_sym;
    out->pperp_symmetric = pperp_sym;
    out->pu_scaled_idempotent = pu_idemp;
    out->pperp_scaled_idempotent = pperp_idemp;
    out->cross_orthogonality_zero = cross_zero;
    out->trace_rank_exact = trace_rank;
    out->trace_codim_exact = trace_codim;
    out->task_a_drift_step1_zero = drift1_zero;
    out->task_a_drift_step2_zero = drift2_zero;
    out->frobenius_cross_inner = cross_inner;
    out->frobenius_dw_sq = dw_sq;
    out->frobenius_scaled_total_sq = scaled_total;
    out->frobenius_pu_sq = pu_frob;
    out->frobenius_pperp_sq = pperp_frob;
    out->pythagorean_exact = pythag_exact;
    out->duality_normal_checked = duality_checked;
    out->duality_normal_exact = duality_exact;
    out->duality_normal_norm_sq = duality_norm_sq;
    return true;
}

static bool certify_interference_case(const InterferenceSpec *spec, InterferenceResult *out) {
    Mat ua = mat_from_cols(spec->d, spec->r_a, &spec->u_a_cols[0][0]);
    Mat ub = mat_from_cols(spec->d, spec->r_b, &spec->u_b_cols[0][0]);
    Mat ga_mat, adj_a, pa, pa_perp;
    Mat gb_mat, adj_b, pb, pb_perp;
    i128 g_a = 0, g_b = 0;
    if (!build_projector_from_u(&ua, &ga_mat, &adj_a, &g_a, &pa, &pa_perp) ||
        !build_projector_from_u(&ub, &gb_mat, &adj_b, &g_b, &pb, &pb_perp)) {
        return false;
    }

    Mat pq, comp_prod;
    if (!mat_mul(&pa, &pb, &pq) || !mat_mul(&pa_perp, &pb_perp, &comp_prod)) {
        return false;
    }

    i128 tr_pq_scaled = 0, pq_frob_sq = 0, comp_frob_sq = 0;
    i128 g_ab = 0, scale_sq = 0, expected_pq_frob = 0;
    if (!mat_trace(&pq, &tr_pq_scaled) ||
        !mat_frob_sq(&pq, &pq_frob_sq) ||
        !mat_frob_sq(&comp_prod, &comp_frob_sq) ||
        !i128_mul_checked(g_a, g_b, &g_ab) ||
        !i128_mul_checked(g_ab, g_ab, &scale_sq) ||
        !i128_mul_checked(g_ab, tr_pq_scaled, &expected_pq_frob)) {
        return false;
    }
    if (pq_frob_sq != expected_pq_frob || tr_pq_scaled < 0 || comp_frob_sq < 0) {
        return false;
    }

    u128 gcd_v = u128_gcd((u128)tr_pq_scaled, (u128)g_ab);
    i128 tr_num = (i128)((u128)tr_pq_scaled / gcd_v);
    i128 tr_den = (i128)((u128)g_ab / gcd_v);

    /* Complement identity: ||PQ||_F^2 == (r_A + r_B - d) (g_a g_b)^2 + ||(I-P)(I-Q)||_F^2 */
    i128 excess = (i128)(spec->r_a + spec->r_b - spec->d);
    i128 excess_scaled = 0, comp_rhs = 0;
    if (!i128_mul_checked(excess, scale_sq, &excess_scaled) ||
        !i128_add_checked(excess_scaled, comp_frob_sq, &comp_rhs)) {
        return false;
    }
    bool comp_id_holds = (pq_frob_sq == comp_rhs);
    if (!comp_id_holds) {
        return false;
    }

    int floor_val = (spec->r_a + spec->r_b > spec->d) ? (spec->r_a + spec->r_b - spec->d) : 0;
    bool pigeon_active = (spec->r_a + spec->r_b) > spec->d;
    i128 floor_scaled = 0;
    if (!i128_mul_checked((i128)floor_val, scale_sq, &floor_scaled)) {
        return false;
    }
    bool floor_holds = (pq_frob_sq >= floor_scaled);
    bool orth_exact = (pq_frob_sq == 0);
    if (!floor_holds || (pigeon_active && orth_exact)) {
        return false;
    }
    if (orth_exact && !mat_is_zero(&pq)) {
        return false;
    }

    /* Frobenius Cauchy-Schwarz: tr_pq_scaled^2 <= r_a * r_b * (g_a * g_b)^2 */
    i128 tr_sq = 0, cs_rhs = 0;
    if (!i128_mul_checked(tr_pq_scaled, tr_pq_scaled, &tr_sq) ||
        !i128_mul_checked((i128)(spec->r_a * spec->r_b), scale_sq, &cs_rhs)) {
        return false;
    }
    bool cs_holds = (tr_sq <= cs_rhs);
    if (!cs_holds) {
        return false;
    }

    /* Interference c-sweep */
    Mat gb_pa, ga_pb, s_mat;
    i128 s_frob_sq = 0, tr_pa = 0, tr_pb = 0;
    if (!mat_scale(g_b, &pa, &gb_pa) ||
        !mat_scale(g_a, &pb, &ga_pb) ||
        !mat_add(&gb_pa, &ga_pb, &s_mat) ||
        !mat_frob_sq(&s_mat, &s_frob_sq) ||
        !mat_trace(&pa, &tr_pa) ||
        !mat_trace(&pb, &tr_pb)) {
        return false;
    }
    i128 gb_sq = 0, ga_sq = 0, t_a = 0, t_b_base = 0, two_pq = 0;
    if (!i128_mul_checked(g_b, g_b, &gb_sq) ||
        !i128_mul_checked(g_a, g_a, &ga_sq) ||
        !i128_mul_checked(g_a, gb_sq, &t_a) ||
        !i128_mul_checked(t_a, tr_pa, &t_a) ||
        !i128_mul_checked((i128)2, t_a, &t_a) ||
        !i128_mul_checked(ga_sq, g_b, &t_b_base) ||
        !i128_mul_checked(t_b_base, tr_pb, &t_b_base) ||
        !i128_mul_checked((i128)2, pq_frob_sq, &two_pq)) {
        return false;
    }

    out->name = spec->name;
    out->d = spec->d;
    out->r_a = spec->r_a;
    out->r_b = spec->r_b;
    out->g_a = g_a;
    out->g_b = g_b;
    out->tr_pq_num = tr_num;
    out->tr_pq_den = tr_den;
    out->pq_frob_sq_scaled = pq_frob_sq;
    out->comp_frob_sq_scaled = comp_frob_sq;
    out->pigeonhole_floor = floor_val;
    out->pigeonhole_active = pigeon_active;
    out->orthogonality_exact = orth_exact;
    out->cauchy_schwarz_holds = cs_holds;
    out->complement_identity_holds = comp_id_holds;
    out->pigeonhole_floor_holds = floor_holds;

    for (int idx = 0; idx < C_SWEEP_LEN; ++idx) {
        int c = C_SWEEP_VALUES[idx];
        i128 term_b = 0, lhs = 0, ub_coeff = 0, ub = 0, rhs = 0, cap_coeff = 0, cap = 0;
        if (!i128_mul_checked((i128)(2 * c), t_b_base, &term_b) ||
            !i128_add_checked(t_a, term_b, &lhs) ||
            !i128_sub_checked(lhs, s_frob_sq, &lhs)) {
            return false;
        }
        ub_coeff = (i128)(spec->r_a + (2 * c - 1) * spec->r_b);
        cap_coeff = (i128)(2 * spec->d - spec->r_a + (2 * c - 3) * spec->r_b);
        if (!i128_mul_checked(ub_coeff, scale_sq, &ub) ||
            !i128_sub_checked(ub, two_pq, &rhs) ||
            !i128_mul_checked(cap_coeff, scale_sq, &cap)) {
            return false;
        }
        bool id_ok = (lhs == rhs);
        bool ub_ok = (lhs <= ub);
        bool ub_tight = (lhs == ub);
        bool cap_ok = (lhs <= cap);
        if (!id_ok || !ub_ok || !cap_ok || (ub_tight != orth_exact)) {
            return false;
        }
        out->c_sweep[idx].c = c;
        out->c_sweep[idx].lhs_scaled = lhs;
        out->c_sweep[idx].rhs_scaled = rhs;
        out->c_sweep[idx].upper_bound_scaled = ub;
        out->c_sweep[idx].capacity_ceiling_scaled = cap;
        out->c_sweep[idx].identity_exact = id_ok;
        out->c_sweep[idx].upper_bound_holds = ub_ok;
        out->c_sweep[idx].upper_bound_tight = ub_tight;
        out->c_sweep[idx].capacity_ceiling_holds = cap_ok;
    }
    return true;
}

static bool certify_three_task_case(ThreeTaskResult *out, i128 zero_barrier) {
    i128 u1_cols[MAX_R][MAX_D] = {
        {1 + zero_barrier, 1, 1, 1, 0},
        {2, 0, 2, 0, 0},
        {0}, {0}
    };
    i128 u2_cols[MAX_R][MAX_D] = {
        {1, 1, -1, -1, 0},
        {0}, {0}, {0}
    };
    i128 u3_cols[MAX_R][MAX_D] = {
        {1, -1, -1, 1, 2},
        {1, -1, -1, 1, 6},
        {0}, {0}
    };
    Mat u1 = mat_from_cols(5, 2, &u1_cols[0][0]);
    Mat u2 = mat_from_cols(5, 1, &u2_cols[0][0]);
    Mat u3 = mat_from_cols(5, 2, &u3_cols[0][0]);

    Mat g1m, a1, p1, pp1, g2m, a2, p2, pp2, g3m, a3, p3, pp3;
    i128 g1 = 0, g2 = 0, g3 = 0;
    if (!build_projector_from_u(&u1, &g1m, &a1, &g1, &p1, &pp1) ||
        !build_projector_from_u(&u2, &g2m, &a2, &g2, &p2, &pp2) ||
        !build_projector_from_u(&u3, &g3m, &a3, &g3, &p3, &pp3)) {
        return false;
    }

    Mat p12_chk, p23_chk, p13_chk;
    if (!mat_mul(&p1, &p2, &p12_chk) ||
        !mat_mul(&p2, &p3, &p23_chk) ||
        !mat_mul(&p1, &p3, &p13_chk)) {
        return false;
    }
    bool pairwise_orth = mat_is_zero(&p12_chk) && mat_is_zero(&p23_chk) && mat_is_zero(&p13_chk);

    Mat s_p1, s_p2, p12, p12_sq, g12_p12, p12_p3;
    i128 g12 = 0, tr_p12 = 0, exp_tr_p12 = 0;
    if (!i128_mul_checked(g1, g2, &g12) ||
        !mat_scale(g2, &p1, &s_p1) ||
        !mat_scale(g1, &p2, &s_p2) ||
        !mat_add(&s_p1, &s_p2, &p12) ||
        !mat_mul(&p12, &p12, &p12_sq) ||
        !mat_scale(g12, &p12, &g12_p12) ||
        !mat_mul(&p12, &p3, &p12_p3) ||
        !mat_trace(&p12, &tr_p12) ||
        !i128_mul_checked((i128)3, g12, &exp_tr_p12)) {
        return false;
    }

    bool p12_sym = mat_is_sym(&p12);
    bool p12_idemp = mat_eq(&p12_sq, &g12_p12) && (tr_p12 == exp_tr_p12);
    bool p12_orth_p3 = mat_is_zero(&p12_p3);
    bool cap_holds = (2 + 1 + 2 <= 5);
    if (!pairwise_orth || !p12_sym || !p12_idemp || !p12_orth_p3 || !cap_holds) {
        return false;
    }

    out->name = "d5_three_task_r2_r1_r2";
    out->d = 5;
    out->ranks[0] = 2; out->ranks[1] = 1; out->ranks[2] = 2;
    out->rank_sum = 5;
    out->gram_dets[0] = g1; out->gram_dets[1] = g2; out->gram_dets[2] = g3;
    out->pairwise_orthogonal = pairwise_orth;
    out->combined_p12_symmetric = p12_sym;
    out->combined_p12_scaled_idempotent = p12_idemp;
    out->combined_p12_orth_p3 = p12_orth_p3;
    out->capacity_holds = cap_holds;
    return true;
}

static double f64_dot(const double *a, const double *b, int d) {
    double acc = 0.0;
    for (int i = 0; i < d; ++i) {
        double prod = a[i] * b[i];
        acc = acc + prod;
    }
    return acc;
}

static double f64_norm(const double *a, int d) {
    return sqrt(f64_dot(a, a, d));
}

typedef struct {
    double col[3][4];
} Basis4x3;

static void f64_cgs_4x3(const Basis4x3 *cols, Basis4x3 *q) {
    for (int j = 0; j < 3; ++j) {
        double v[4];
        for (int i = 0; i < 4; ++i) {
            v[i] = cols->col[j][i];
        }
        double dots[3] = {0.0, 0.0, 0.0};
        for (int k = 0; k < j; ++k) {
            dots[k] = f64_dot(q->col[k], cols->col[j], 4);
        }
        for (int k = 0; k < j; ++k) {
            for (int i = 0; i < 4; ++i) {
                double prod = dots[k] * q->col[k][i];
                v[i] = v[i] - prod;
            }
        }
        double nrm = f64_norm(v, 4);
        for (int i = 0; i < 4; ++i) {
            q->col[j][i] = v[i] / nrm;
        }
    }
}

static void f64_mgs_4x3(const Basis4x3 *cols, Basis4x3 *q) {
    for (int j = 0; j < 3; ++j) {
        double v[4];
        for (int i = 0; i < 4; ++i) {
            v[i] = cols->col[j][i];
        }
        for (int k = 0; k < j; ++k) {
            double dot = f64_dot(q->col[k], v, 4);
            for (int i = 0; i < 4; ++i) {
                double prod = dot * q->col[k][i];
                v[i] = v[i] - prod;
            }
        }
        double nrm = f64_norm(v, 4);
        for (int i = 0; i < 4; ++i) {
            q->col[j][i] = v[i] / nrm;
        }
    }
}

static void f64_project_perp_4x3(const Basis4x3 *q, const double x[4], double out[4]) {
    double coeffs[3];
    for (int k = 0; k < 3; ++k) {
        coeffs[k] = f64_dot(q->col[k], x, 4);
    }
    for (int i = 0; i < 4; ++i) {
        out[i] = x[i];
    }
    for (int k = 0; k < 3; ++k) {
        for (int i = 0; i < 4; ++i) {
            double prod = coeffs[k] * q->col[k][i];
            out[i] = out[i] - prod;
        }
    }
}

static bool certify_binary64_controls(Binary64ControlsResult *out, i128 zero_barrier) {
    i128 s_int = ((i128)1 << LAUCHLI_EXPONENT) + zero_barrier;
    double s_f64 = (double)(int64_t)s_int;

    /* 3x2 exact vs binary64 normal equations */
    i128 s_sq = 0, exact_det_3 = 0, exact_det_4 = 0;
    if (!i128_mul_checked(s_int, s_int, &s_sq) ||
        !i128_mul_checked((i128)2, s_sq, &exact_det_3) ||
        !i128_add_checked(exact_det_3, (i128)1, &exact_det_3) ||
        !i128_mul_checked((i128)3, s_sq, &exact_det_4) ||
        !i128_add_checked(exact_det_4, (i128)1, &exact_det_4)) {
        return false;
    }

    double s2_f64 = s_f64 * s_f64;
    double g00 = s2_f64 + 1.0;
    double g01 = s2_f64;
    double det_f64_3 = (g00 * g00) - (g01 * g01);

    /* Exact drift checks on 3x2 and 4x3 */
    i128 u3_cols[MAX_R][MAX_D] = {{s_int, 1, 0, 0, 0}, {s_int, 0, 1, 0, 0}, {0}, {0}};
    i128 dw3_rows[MAX_M][MAX_D] = {{1, -2, 1, 0, 0}, {0, 1, -1, 0, 0}, {2, 0, 1, 0, 0}, {0}};
    i128 alpha3[MAX_R] = {2, -3, 0, 0};
    Mat u3 = mat_from_cols(3, 2, &u3_cols[0][0]);
    Mat dw3 = mat_from_rows(3, 3, &dw3_rows[0][0]);
    Mat g3m, a3m, pu3, pperp3, dw3_pp;
    i128 d3_det = 0;
    i128 x3[MAX_D] = {0}, drift3_vec[MAX_D] = {0};
    if (!build_projector_from_u(&u3, &g3m, &a3m, &d3_det, &pu3, &pperp3) ||
        !mat_mul(&dw3, &pperp3, &dw3_pp) ||
        !mat_vec(&u3, alpha3, x3) ||
        !mat_vec(&dw3_pp, x3, drift3_vec)) {
        return false;
    }
    i128 exact_drift_3 = 0;
    for (int i = 0; i < 3; ++i) {
        if (!i128_mul_add_checked(exact_drift_3, drift3_vec[i], drift3_vec[i], &exact_drift_3)) {
            return false;
        }
    }

    i128 u4_cols[MAX_R][MAX_D] = {
        {s_int, 1, 0, 0, 0},
        {s_int, 0, 1, 0, 0},
        {s_int, 0, 0, 1, 0},
        {0}
    };
    i128 dw4_rows[MAX_M][MAX_D] = {
        {1, -2, 1, 0, 0},
        {0, 1, -1, 2, 0},
        {2, 0, 1, -1, 0},
        {-1, 1, 2, 1, 0}
    };
    i128 alpha4[MAX_R] = {2, -3, 5, 0};
    Mat u4 = mat_from_cols(4, 3, &u4_cols[0][0]);
    Mat dw4 = mat_from_rows(4, 4, &dw4_rows[0][0]);
    Mat g4m, a4m, pu4, pperp4, dw4_pp;
    i128 d4_det = 0;
    i128 x4_int[MAX_D] = {0}, drift4_vec[MAX_D] = {0};
    if (!build_projector_from_u(&u4, &g4m, &a4m, &d4_det, &pu4, &pperp4) ||
        !mat_mul(&dw4, &pperp4, &dw4_pp) ||
        !mat_vec(&u4, alpha4, x4_int) ||
        !mat_vec(&dw4_pp, x4_int, drift4_vec)) {
        return false;
    }
    i128 exact_drift_4 = 0;
    for (int i = 0; i < 4; ++i) {
        if (!i128_mul_add_checked(exact_drift_4, drift4_vec[i], drift4_vec[i], &exact_drift_4)) {
            return false;
        }
    }
    if (d3_det != exact_det_3 || d4_det != exact_det_4 || exact_drift_3 != 0 || exact_drift_4 != 0) {
        return false;
    }

    /* binary64 CGS and MGS on 4x3 Lauchli */
    Basis4x3 cols4 = {{
        {s_f64, 1.0, 0.0, 0.0},
        {s_f64, 0.0, 1.0, 0.0},
        {s_f64, 0.0, 0.0, 1.0}
    }};
    double x4_f64[4] = {
        (double)(int64_t)x4_int[0],
        (double)(int64_t)x4_int[1],
        (double)(int64_t)x4_int[2],
        (double)(int64_t)x4_int[3]
    };
    double dw4_f64[4][4] = {
        {1.0, -2.0, 1.0, 0.0},
        {0.0, 1.0, -1.0, 2.0},
        {2.0, 0.0, 1.0, -1.0},
        {-1.0, 1.0, 2.0, 1.0}
    };

    Basis4x3 q_cgs, q_mgs;
    f64_cgs_4x3(&cols4, &q_cgs);
    f64_mgs_4x3(&cols4, &q_mgs);

    double cgs_proj[4], mgs_proj[4];
    f64_project_perp_4x3(&q_cgs, x4_f64, cgs_proj);
    f64_project_perp_4x3(&q_mgs, x4_f64, mgs_proj);

    double cgs_drift_vec[4], mgs_drift_vec[4];
    for (int i = 0; i < 4; ++i) {
        cgs_drift_vec[i] = f64_dot(dw4_f64[i], cgs_proj, 4);
        mgs_drift_vec[i] = f64_dot(dw4_f64[i], mgs_proj, 4);
    }

    out->s_exponent = LAUCHLI_EXPONENT;
    out->s_value = s_int;
    out->exact_det_3 = exact_det_3;
    out->f64_g00_3 = g00;
    out->f64_g01_3 = g01;
    out->f64_det_3 = det_f64_3;
    out->f64_normal_eq_collapsed = (det_f64_3 == 0.0);
    out->exact_drift_3 = exact_drift_3;

    out->exact_det_4 = exact_det_4;
    out->exact_drift_4 = exact_drift_4;
    out->cgs_q0_q1_abs = fabs(f64_dot(q_cgs.col[0], q_cgs.col[1], 4));
    out->cgs_q1_q2_abs = fabs(f64_dot(q_cgs.col[1], q_cgs.col[2], 4));
    out->cgs_proj_x_l2 = f64_norm(cgs_proj, 4);
    out->cgs_drift_l2 = f64_norm(cgs_drift_vec, 4);
    out->mgs_q1_q2_abs = fabs(f64_dot(q_mgs.col[1], q_mgs.col[2], 4));
    out->mgs_proj_x_l2 = f64_norm(mgs_proj, 4);
    out->mgs_drift_l2 = f64_norm(mgs_drift_vec, 4);
    out->cgs_orthogonality_lost = (out->cgs_q1_q2_abs > 0.49);
    out->cgs_forgetting_leaked = (out->cgs_drift_l2 > 8.0);
    out->mgs_forgetting_leaked = (out->mgs_drift_l2 > 6.0);

    return out->f64_normal_eq_collapsed &&
           out->cgs_orthogonality_lost &&
           out->cgs_forgetting_leaked &&
           out->mgs_forgetting_leaked;
}

static bool certify_all(FullCertResult *res, i128 zero_barrier) {
    ProjectionSpec proj_specs[NUM_PROJ_CASES];
    InterferenceSpec interf_specs[NUM_INTERF_CASES];
    init_projection_specs(proj_specs, zero_barrier);
    init_interference_specs(interf_specs, zero_barrier);

    for (int i = 0; i < NUM_PROJ_CASES; ++i) {
        if (!certify_projection_case(&proj_specs[i], &res->proj[i])) {
            return false;
        }
    }
    for (int i = 0; i < NUM_INTERF_CASES; ++i) {
        if (!certify_interference_case(&interf_specs[i], &res->interf[i])) {
            return false;
        }
    }
    if (!certify_three_task_case(&res->three, zero_barrier)) {
        return false;
    }
    if (!certify_binary64_controls(&res->ctrl, zero_barrier)) {
        return false;
    }
    return true;
}

/* --- Dynamic String Buffer for Canonical JSON Output --- */

typedef struct {
    char *data;
    size_t len;
    size_t cap;
    bool oom;
} StrBuf;

static void sb_init(StrBuf *sb) {
    sb->cap = 32768;
    sb->len = 0;
    sb->oom = false;
    sb->data = (char *)malloc(sb->cap);
    if (!sb->data) {
        sb->oom = true;
        sb->cap = 0;
    } else {
        sb->data[0] = '\0';
    }
}

static void sb_free(StrBuf *sb) {
    free(sb->data);
    sb->data = NULL;
    sb->len = 0;
    sb->cap = 0;
}

static void sb_append_n(StrBuf *sb, const char *s, size_t n) {
    if (sb->oom) {
        return;
    }
    if (sb->len + n + 1 > sb->cap) {
        size_t new_cap = sb->cap ? sb->cap * 2 : 32768;
        while (new_cap < sb->len + n + 1) {
            new_cap *= 2;
        }
        char *grown = (char *)realloc(sb->data, new_cap);
        if (!grown) {
            sb->oom = true;
            return;
        }
        sb->data = grown;
        sb->cap = new_cap;
    }
    memcpy(sb->data + sb->len, s, n);
    sb->len += n;
    sb->data[sb->len] = '\0';
}

static void sb_append(StrBuf *sb, const char *s) {
    sb_append_n(sb, s, strlen(s));
}

static void sb_append_int(StrBuf *sb, int v) {
    char buf[32];
    (void)snprintf(buf, sizeof(buf), "%d", v);
    sb_append(sb, buf);
}

static void sb_append_bool(StrBuf *sb, bool b) {
    sb_append(sb, b ? "true" : "false");
}

static void sb_append_i128_str(StrBuf *sb, i128 v) {
    char buf[64];
    i128_to_str(v, buf, sizeof(buf));
    sb_append(sb, "\"");
    sb_append(sb, buf);
    sb_append(sb, "\"");
}

static void sb_append_kv_str(StrBuf *sb, const char *indent, const char *key, const char *val, bool comma) {
    sb_append(sb, indent);
    sb_append(sb, "\"");
    sb_append(sb, key);
    sb_append(sb, "\": \"");
    sb_append(sb, val);
    sb_append(sb, comma ? "\",\n" : "\"\n");
}

static void sb_append_kv_int(StrBuf *sb, const char *indent, const char *key, int val, bool comma) {
    sb_append(sb, indent);
    sb_append(sb, "\"");
    sb_append(sb, key);
    sb_append(sb, "\": ");
    sb_append_int(sb, val);
    sb_append(sb, comma ? ",\n" : "\n");
}

static void sb_append_kv_bool(StrBuf *sb, const char *indent, const char *key, bool val, bool comma) {
    sb_append(sb, indent);
    sb_append(sb, "\"");
    sb_append(sb, key);
    sb_append(sb, "\": ");
    sb_append_bool(sb, val);
    sb_append(sb, comma ? ",\n" : "\n");
}

static void sb_append_kv_i128(StrBuf *sb, const char *indent, const char *key, i128 val, bool comma) {
    sb_append(sb, indent);
    sb_append(sb, "\"");
    sb_append(sb, key);
    sb_append(sb, "\": ");
    sb_append_i128_str(sb, val);
    sb_append(sb, comma ? ",\n" : "\n");
}

static bool render_certificate_json(const FullCertResult *res, StrBuf *sb) {
    char num_a[64], num_b[64], frac_buf[132], f_buf[64];
    sb_append(sb, "{\n");
    sb_append_kv_str(sb, "  ", "schema_version", "orthogonal-subspace-forgetting-cut/v1", true);
    sb_append_kv_str(sb, "  ", "study", "orthogonal-subspace-forgetting-cut", true);

    sb_append(sb, "  \"lean_certificate\": {\n");
    sb_append_kv_str(sb, "    ", "module", "OrthogonalForgettingCert", true);
    sb_append_kv_str(sb, "    ", "toolchain", "leanprover/lean4:v4.29.0", true);
    sb_append_kv_int(sb, "    ", "theorem_count", LEAN_THEOREM_COUNT, true);
    sb_append_kv_int(sb, "    ", "axiom_count", LEAN_AXIOM_COUNT, false);
    sb_append(sb, "  },\n");

    sb_append(sb, "  \"projection_cases\": [\n");
    for (int i = 0; i < NUM_PROJ_CASES; ++i) {
        const ProjectionResult *p = &res->proj[i];
        sb_append(sb, "    {\n");
        sb_append_kv_str(sb, "      ", "name", p->name, true);
        sb_append_kv_int(sb, "      ", "d", p->d, true);
        sb_append_kv_int(sb, "      ", "r", p->r, true);
        sb_append_kv_int(sb, "      ", "m", p->m, true);
        sb_append_kv_i128(sb, "      ", "gram_det", p->gram_det, true);
        sb_append_kv_i128(sb, "      ", "trace_pu", p->trace_pu, true);
        sb_append_kv_i128(sb, "      ", "trace_pperp", p->trace_pperp, true);
        sb_append_kv_bool(sb, "      ", "gram_symmetric", p->gram_symmetric, true);
        sb_append_kv_bool(sb, "      ", "gram_adjugate_exact", p->gram_adjugate_exact, true);
        sb_append_kv_bool(sb, "      ", "pu_symmetric", p->pu_symmetric, true);
        sb_append_kv_bool(sb, "      ", "pperp_symmetric", p->pperp_symmetric, true);
        sb_append_kv_bool(sb, "      ", "pu_scaled_idempotent", p->pu_scaled_idempotent, true);
        sb_append_kv_bool(sb, "      ", "pperp_scaled_idempotent", p->pperp_scaled_idempotent, true);
        sb_append_kv_bool(sb, "      ", "cross_orthogonality_zero", p->cross_orthogonality_zero, true);
        sb_append_kv_bool(sb, "      ", "trace_rank_exact", p->trace_rank_exact, true);
        sb_append_kv_bool(sb, "      ", "trace_codim_exact", p->trace_codim_exact, true);
        sb_append_kv_bool(sb, "      ", "task_a_drift_step1_zero", p->task_a_drift_step1_zero, true);
        sb_append_kv_bool(sb, "      ", "task_a_drift_step2_zero", p->task_a_drift_step2_zero, true);
        sb_append_kv_i128(sb, "      ", "frobenius_cross_inner", p->frobenius_cross_inner, true);
        sb_append_kv_i128(sb, "      ", "frobenius_dw_sq", p->frobenius_dw_sq, true);
        sb_append_kv_i128(sb, "      ", "frobenius_scaled_total_sq", p->frobenius_scaled_total_sq, true);
        sb_append_kv_i128(sb, "      ", "frobenius_pu_sq", p->frobenius_pu_sq, true);
        sb_append_kv_i128(sb, "      ", "frobenius_pperp_sq", p->frobenius_pperp_sq, true);
        sb_append_kv_bool(sb, "      ", "pythagorean_exact", p->pythagorean_exact, true);
        sb_append_kv_bool(sb, "      ", "duality_normal_checked", p->duality_normal_checked, true);
        sb_append_kv_bool(sb, "      ", "duality_normal_exact", p->duality_normal_exact, true);
        sb_append_kv_i128(sb, "      ", "duality_normal_norm_sq", p->duality_normal_norm_sq, false);
        sb_append(sb, (i + 1 < NUM_PROJ_CASES) ? "    },\n" : "    }\n");
    }
    sb_append(sb, "  ],\n");

    sb_append(sb, "  \"interference_cases\": [\n");
    for (int i = 0; i < NUM_INTERF_CASES; ++i) {
        const InterferenceResult *ir = &res->interf[i];
        i128_to_str(ir->tr_pq_num, num_a, sizeof(num_a));
        i128_to_str(ir->tr_pq_den, num_b, sizeof(num_b));
        (void)snprintf(frac_buf, sizeof(frac_buf), "%s/%s", num_a, num_b);

        sb_append(sb, "    {\n");
        sb_append_kv_str(sb, "      ", "name", ir->name, true);
        sb_append_kv_int(sb, "      ", "d", ir->d, true);
        sb_append_kv_int(sb, "      ", "r_a", ir->r_a, true);
        sb_append_kv_int(sb, "      ", "r_b", ir->r_b, true);
        sb_append_kv_i128(sb, "      ", "g_a", ir->g_a, true);
        sb_append_kv_i128(sb, "      ", "g_b", ir->g_b, true);
        sb_append_kv_i128(sb, "      ", "tr_pq_num", ir->tr_pq_num, true);
        sb_append_kv_i128(sb, "      ", "tr_pq_den", ir->tr_pq_den, true);
        sb_append_kv_str(sb, "      ", "tr_pq_reduced", frac_buf, true);
        sb_append_kv_i128(sb, "      ", "pq_frob_sq_scaled", ir->pq_frob_sq_scaled, true);
        sb_append_kv_i128(sb, "      ", "comp_frob_sq_scaled", ir->comp_frob_sq_scaled, true);
        sb_append_kv_int(sb, "      ", "pigeonhole_floor", ir->pigeonhole_floor, true);
        sb_append_kv_bool(sb, "      ", "pigeonhole_active", ir->pigeonhole_active, true);
        sb_append_kv_bool(sb, "      ", "orthogonality_exact", ir->orthogonality_exact, true);
        sb_append_kv_bool(sb, "      ", "cauchy_schwarz_holds", ir->cauchy_schwarz_holds, true);
        sb_append_kv_bool(sb, "      ", "complement_identity_holds", ir->complement_identity_holds, true);
        sb_append_kv_bool(sb, "      ", "pigeonhole_floor_holds", ir->pigeonhole_floor_holds, true);
        sb_append(sb, "      \"c_sweep\": [\n");
        for (int j = 0; j < C_SWEEP_LEN; ++j) {
            const CSweepResult *cs = &ir->c_sweep[j];
            sb_append(sb, "        {\n");
            sb_append_kv_int(sb, "          ", "c", cs->c, true);
            sb_append_kv_i128(sb, "          ", "lhs_scaled", cs->lhs_scaled, true);
            sb_append_kv_i128(sb, "          ", "rhs_scaled", cs->rhs_scaled, true);
            sb_append_kv_i128(sb, "          ", "upper_bound_scaled", cs->upper_bound_scaled, true);
            sb_append_kv_i128(sb, "          ", "capacity_ceiling_scaled", cs->capacity_ceiling_scaled, true);
            sb_append_kv_bool(sb, "          ", "identity_exact", cs->identity_exact, true);
            sb_append_kv_bool(sb, "          ", "upper_bound_holds", cs->upper_bound_holds, true);
            sb_append_kv_bool(sb, "          ", "upper_bound_tight", cs->upper_bound_tight, true);
            sb_append_kv_bool(sb, "          ", "capacity_ceiling_holds", cs->capacity_ceiling_holds, false);
            sb_append(sb, (j + 1 < C_SWEEP_LEN) ? "        },\n" : "        }\n");
        }
        sb_append(sb, "      ]\n");
        sb_append(sb, (i + 1 < NUM_INTERF_CASES) ? "    },\n" : "    }\n");
    }
    sb_append(sb, "  ],\n");

    const ThreeTaskResult *tt = &res->three;
    sb_append(sb, "  \"three_task_capacity\": {\n");
    sb_append_kv_str(sb, "    ", "name", tt->name, true);
    sb_append_kv_int(sb, "    ", "d", tt->d, true);
    sb_append(sb, "    \"ranks\": [\n");
    for (int i = 0; i < 3; ++i) {
        sb_append(sb, "      ");
        sb_append_int(sb, tt->ranks[i]);
        sb_append(sb, (i < 2) ? ",\n" : "\n");
    }
    sb_append(sb, "    ],\n");
    sb_append_kv_int(sb, "    ", "rank_sum", tt->rank_sum, true);
    sb_append(sb, "    \"gram_dets\": [\n");
    for (int i = 0; i < 3; ++i) {
        sb_append(sb, "      ");
        sb_append_i128_str(sb, tt->gram_dets[i]);
        sb_append(sb, (i < 2) ? ",\n" : "\n");
    }
    sb_append(sb, "    ],\n");
    sb_append_kv_bool(sb, "    ", "pairwise_orthogonal", tt->pairwise_orthogonal, true);
    sb_append_kv_bool(sb, "    ", "combined_p12_symmetric", tt->combined_p12_symmetric, true);
    sb_append_kv_bool(sb, "    ", "combined_p12_scaled_idempotent", tt->combined_p12_scaled_idempotent, true);
    sb_append_kv_bool(sb, "    ", "combined_p12_orth_p3", tt->combined_p12_orth_p3, true);
    sb_append_kv_bool(sb, "    ", "capacity_holds", tt->capacity_holds, false);
    sb_append(sb, "  },\n");

    const Binary64ControlsResult *c = &res->ctrl;
    sb_append(sb, "  \"binary64_lauchli_controls\": {\n");
    sb_append_kv_int(sb, "    ", "s_exponent", c->s_exponent, true);
    sb_append_kv_i128(sb, "    ", "s_value", c->s_value, true);

    sb_append(sb, "    \"lauchli_3x2\": {\n");
    sb_append_kv_i128(sb, "      ", "exact_gram_det", c->exact_det_3, true);
    f64_to_hex(c->f64_g00_3, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "binary64_g00_hex", f_buf, true);
    f64_to_hex(c->f64_g01_3, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "binary64_g01_hex", f_buf, true);
    f64_to_hex(c->f64_det_3, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "binary64_det_hex", f_buf, true);
    f64_to_sci(c->f64_det_3, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "binary64_det_sci", f_buf, true);
    sb_append_kv_bool(sb, "      ", "binary64_normal_eq_collapsed", c->f64_normal_eq_collapsed, true);
    sb_append_kv_i128(sb, "      ", "exact_task_a_drift", c->exact_drift_3, false);
    sb_append(sb, "    },\n");

    sb_append(sb, "    \"lauchli_4x3\": {\n");
    sb_append_kv_i128(sb, "      ", "exact_gram_det", c->exact_det_4, true);
    sb_append_kv_i128(sb, "      ", "exact_task_a_drift", c->exact_drift_4, true);
    f64_to_sci(c->cgs_q0_q1_abs, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "cgs_q0_dot_q1_abs_sci", f_buf, true);
    f64_to_hex(c->cgs_q0_q1_abs, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "cgs_q0_dot_q1_abs_hex", f_buf, true);
    f64_to_sci(c->cgs_q1_q2_abs, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "cgs_q1_dot_q2_abs_sci", f_buf, true);
    f64_to_hex(c->cgs_q1_q2_abs, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "cgs_q1_dot_q2_abs_hex", f_buf, true);
    f64_to_sci(c->cgs_proj_x_l2, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "cgs_proj_x_l2_sci", f_buf, true);
    f64_to_hex(c->cgs_proj_x_l2, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "cgs_proj_x_l2_hex", f_buf, true);
    f64_to_sci(c->cgs_drift_l2, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "cgs_task_a_drift_l2_sci", f_buf, true);
    f64_to_hex(c->cgs_drift_l2, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "cgs_task_a_drift_l2_hex", f_buf, true);
    f64_to_sci(c->mgs_q1_q2_abs, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "mgs_q1_dot_q2_abs_sci", f_buf, true);
    f64_to_hex(c->mgs_q1_q2_abs, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "mgs_q1_dot_q2_abs_hex", f_buf, true);
    f64_to_sci(c->mgs_proj_x_l2, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "mgs_proj_x_l2_sci", f_buf, true);
    f64_to_hex(c->mgs_proj_x_l2, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "mgs_proj_x_l2_hex", f_buf, true);
    f64_to_sci(c->mgs_drift_l2, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "mgs_task_a_drift_l2_sci", f_buf, true);
    f64_to_hex(c->mgs_drift_l2, f_buf, sizeof(f_buf));
    sb_append_kv_str(sb, "      ", "mgs_task_a_drift_l2_hex", f_buf, true);
    sb_append_kv_bool(sb, "      ", "cgs_orthogonality_lost", c->cgs_orthogonality_lost, true);
    sb_append_kv_bool(sb, "      ", "cgs_forgetting_leaked", c->cgs_forgetting_leaked, true);
    sb_append_kv_bool(sb, "      ", "mgs_forgetting_leaked", c->mgs_forgetting_leaked, false);
    sb_append(sb, "    }\n");
    sb_append(sb, "  },\n");

    sb_append(sb, "  \"summary\": {\n");
    sb_append_kv_int(sb, "    ", "projection_case_count", NUM_PROJ_CASES, true);
    sb_append_kv_int(sb, "    ", "interference_case_count", NUM_INTERF_CASES, true);
    sb_append(sb, "    \"c_sweep_values\": [\n");
    for (int i = 0; i < C_SWEEP_LEN; ++i) {
        sb_append(sb, "      ");
        sb_append_int(sb, C_SWEEP_VALUES[i]);
        sb_append(sb, (i + 1 < C_SWEEP_LEN) ? ",\n" : "\n");
    }
    sb_append(sb, "    ],\n");
    sb_append_kv_bool(sb, "    ", "three_task_verified", true, true);
    sb_append_kv_bool(sb, "    ", "binary64_leak_reproduced", true, true);
    sb_append_kv_bool(sb, "    ", "all_exact_checks_pass", true, false);
    sb_append(sb, "  }\n");
    sb_append(sb, "}\n");
    return !sb->oom;
}

static uint64_t fold_result_checksum(const FullCertResult *res) {
    uint64_t h = UINT64_C(0xcbf29ce484222325);
    for (int i = 0; i < NUM_PROJ_CASES; ++i) {
        uint64_t lo = (uint64_t)(u128)res->proj[i].frobenius_scaled_total_sq;
        uint64_t hi = (uint64_t)((u128)res->proj[i].frobenius_scaled_total_sq >> 64);
        h = (h ^ lo) * UINT64_C(0x100000001b3);
        h = (h ^ hi) * UINT64_C(0x100000001b3);
        h = (h ^ (uint64_t)(u128)res->proj[i].gram_det) * UINT64_C(0x100000001b3);
    }
    for (int i = 0; i < NUM_INTERF_CASES; ++i) {
        h = (h ^ (uint64_t)(u128)res->interf[i].pq_frob_sq_scaled) * UINT64_C(0x100000001b3);
        for (int j = 0; j < C_SWEEP_LEN; ++j) {
            h = (h ^ (uint64_t)(u128)res->interf[i].c_sweep[j].lhs_scaled) * UINT64_C(0x100000001b3);
        }
    }
    h = (h ^ (uint64_t)(u128)res->three.gram_dets[2]) * UINT64_C(0x100000001b3);
    uint64_t cgs_bits = 0, mgs_bits = 0;
    memcpy(&cgs_bits, &res->ctrl.cgs_drift_l2, sizeof(cgs_bits));
    memcpy(&mgs_bits, &res->ctrl.mgs_drift_l2, sizeof(mgs_bits));
    h = (h ^ cgs_bits) * UINT64_C(0x100000001b3);
    h = (h ^ mgs_bits) * UINT64_C(0x100000001b3);
    return h;
}

static int run_check_file(const char *path, const StrBuf *expected) {
    FILE *fp = fopen(path, "rb");
    if (!fp) {
        fprintf(stderr, "ERROR: cannot open %s\n", path);
        return 1;
    }
    if (fseek(fp, 0, SEEK_END) != 0) {
        fclose(fp);
        fprintf(stderr, "ERROR: fseek failed on %s\n", path);
        return 1;
    }
    long fsize = ftell(fp);
    if (fsize < 0) {
        fclose(fp);
        fprintf(stderr, "ERROR: ftell failed on %s\n", path);
        return 1;
    }
    rewind(fp);
    size_t nbytes = (size_t)fsize;
    char *buf = (char *)malloc(nbytes + 1);
    if (!buf) {
        fclose(fp);
        fprintf(stderr, "ERROR: OOM reading %s\n", path);
        return 1;
    }
    size_t got = fread(buf, 1, nbytes, fp);
    fclose(fp);
    if (got != nbytes) {
        free(buf);
        fprintf(stderr, "ERROR: short read on %s\n", path);
        return 1;
    }
    buf[nbytes] = '\0';

    if (nbytes != expected->len || memcmp(buf, expected->data, nbytes) != 0) {
        size_t min_len = nbytes < expected->len ? nbytes : expected->len;
        size_t diff_at = 0;
        while (diff_at < min_len && buf[diff_at] == expected->data[diff_at]) {
            diff_at++;
        }
        fprintf(
            stderr,
            "ERROR: byte mismatch vs %s (file=%zu bytes, c11=%zu bytes, first_diff=%zu)\n",
            path,
            nbytes,
            expected->len,
            diff_at
        );
        free(buf);
        return 1;
    }
    free(buf);
    printf("C11_JSON_PARITY_PASS=1 bytes=%zu\n", nbytes);
    return 0;
}

static volatile int g_bench_zero_barrier = 0;
static volatile uint64_t g_bench_sink = 0;

static int run_benchmark(int iters) {
    if (iters < 1) {
        iters = 5000;
    }
    FullCertResult res;
    if (!certify_all(&res, (i128)g_bench_zero_barrier)) {
        fprintf(stderr, "ERROR: benchmark warmup certification failed\n");
        return 1;
    }
    uint64_t golden = fold_result_checksum(&res);

    struct timespec t0, t1;
    if (timespec_get(&t0, TIME_UTC) != TIME_UTC) {
        fprintf(stderr, "ERROR: timespec_get start failed\n");
        return 1;
    }

    uint64_t acc = UINT64_C(0xcbf29ce484222325);
    for (int iter = 0; iter < iters; ++iter) {
        i128 zb = (i128)g_bench_zero_barrier;
        if (!certify_all(&res, zb)) {
            fprintf(stderr, "ERROR: benchmark iteration %d failed\n", iter);
            return 1;
        }
        uint64_t h = fold_result_checksum(&res);
        if (h != golden) {
            fprintf(stderr, "ERROR: checksum drift at iteration %d\n", iter);
            return 1;
        }
        acc = (acc ^ (h + (uint64_t)iter)) * UINT64_C(0x100000001b3);
    }

    if (timespec_get(&t1, TIME_UTC) != TIME_UTC) {
        fprintf(stderr, "ERROR: timespec_get end failed\n");
        return 1;
    }
    g_bench_sink = acc;

    double elapsed_sec =
        (double)(t1.tv_sec - t0.tv_sec) + (double)(t1.tv_nsec - t0.tv_nsec) * 1e-9;
    if (elapsed_sec <= 0.0) {
        fprintf(stderr, "ERROR: non-positive elapsed time\n");
        return 1;
    }
    double sweeps_per_sec = (double)iters / elapsed_sec;
    double ns_per_sweep = (elapsed_sec * 1e9) / (double)iters;
    printf(
        "C11_BENCH_PASS=1 iters=%d elapsed_ms=%.3f sweeps_per_sec=%.1f ns_per_sweep=%.1f checksum=0x%016" PRIx64 " sink=0x%016" PRIx64 "\n",
        iters,
        elapsed_sec * 1e3,
        sweeps_per_sec,
        ns_per_sweep,
        golden,
        (uint64_t)g_bench_sink
    );
    return 0;
}

int main(int argc, char **argv) {
    const char *check_path = NULL;
    const char *emit_path = NULL;
    bool emit_stdout = false;
    bool do_bench = false;
    int bench_iters = 5000;

    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--check") == 0 && i + 1 < argc) {
            check_path = argv[++i];
        } else if (strcmp(argv[i], "--emit-json") == 0) {
            if (i + 1 < argc && argv[i + 1][0] != '-') {
                emit_path = argv[++i];
            } else {
                emit_stdout = true;
            }
        } else if (strcmp(argv[i], "--bench") == 0) {
            do_bench = true;
            if (i + 1 < argc && argv[i + 1][0] != '-') {
                bench_iters = atoi(argv[++i]);
            }
        } else {
            fprintf(
                stderr,
                "Usage: %s [--check <certificate.json>] [--emit-json [path]] [--bench [iters]]\n",
                argv[0]
            );
            return 2;
        }
    }

    FullCertResult res;
    if (!certify_all(&res, (i128)0)) {
        fprintf(stderr, "ERROR: exact certification failed\n");
        return 1;
    }

    StrBuf sb;
    sb_init(&sb);
    if (!render_certificate_json(&res, &sb)) {
        sb_free(&sb);
        fprintf(stderr, "ERROR: JSON rendering OOM\n");
        return 1;
    }

    if (emit_stdout) {
        (void)fwrite(sb.data, 1, sb.len, stdout);
        sb_free(&sb);
        return 0;
    }

    if (emit_path != NULL) {
        FILE *fp = fopen(emit_path, "wb");
        if (!fp) {
            sb_free(&sb);
            fprintf(stderr, "ERROR: cannot write %s\n", emit_path);
            return 1;
        }
        size_t wrote = fwrite(sb.data, 1, sb.len, fp);
        fclose(fp);
        if (wrote != sb.len) {
            sb_free(&sb);
            fprintf(stderr, "ERROR: short write to %s\n", emit_path);
            return 1;
        }
    }

    if (check_path != NULL) {
        int rc = run_check_file(check_path, &sb);
        sb_free(&sb);
        if (rc != 0) {
            return rc;
        }
        if (do_bench) {
            return run_benchmark(bench_iters);
        }
        return 0;
    }

    sb_free(&sb);

    if (do_bench) {
        return run_benchmark(bench_iters);
    }

    printf(
        "C11_CERT_PASS=1 projections=%d interferences=%d three_task=1 lauchli4_cgs_drift=%.12e lauchli4_mgs_drift=%.12e exact_drift=0\n",
        NUM_PROJ_CASES,
        NUM_INTERF_CASES,
        res.ctrl.cgs_drift_l2,
        res.ctrl.mgs_drift_l2
    );
    return 0;
}

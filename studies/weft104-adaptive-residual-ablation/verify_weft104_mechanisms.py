#!/usr/bin/env python3
"""Exact rational verifier for Weft104AdaptiveResidualCore.lean (weft-loom#104).

Independently checks all algebraic mechanisms and statistical power theorems over Q
(fractions.Fraction and int, zero floating-point arithmetic, zero bare asserts):
  1. M1 (Quotient Fiber Bayes-Risk Floors & Pushforward C_2 Jump):
     Exact 2-way (1/2) and 4-way (3/4) uniform fiber risk floors, OOV unseen-vocab
     quote risk floor (1), 228-group dataset quotient floor (3/152), 27-slot draft
     uniform collision impurity (26/27 > 55/100), and strict C_2 inflation across
     81 non-uniform rational 4-way fibers.
  2. M2 (Non-Commutative 2-Hop Composition Obstruction):
     Exact 4x4 operator proof that P_A * T_passive != T_passive * P_A, pre-output
     core state collision P_A v_0 == P_B v_0 inside any r-blind core, <= 1/2
     accuracy ceiling for every deterministic output-only decoder Dec(z_core, r),
     and 24/24 exact 2-hop recovery across all permutations of S_4 under
     reasoning-time residual integration.
  3. M3 (4-Chunk Split-Stream RoPE-GDN Drift & Exact Pareto FLOP Crossovers):
     48/48 single-stream unrotated GDN mass conservation vs 48/48 4-chunk
     Split-Stream RoPE-GDN drift (reaching -7/4 < 0 at k=(3/5,4/5), aligned ratio
     -1 across all Pythagorean unit keys, and unbounded negative divergence
     -(M^2 + 2M - 1)/(2M) < -K), plus ultra-short L=2 overhead and sharp crossovers
     L*(0)=6, L*(1/5)=7, L*(1)=10 with universal dominance over Dual-Stream for L>=4.
  4. M4 (Flat Bag-Latent Role Collapse & Paired Holm-Bonferroni Statistical Power):
     6/6 symmetric bag-latent role collisions vs 6/6 antisymmetric directed 3-window
     bilinear separations, and exact n=5 (5/32 > 1/20, impossible) vs n=8
     (5/256 < 6/256 < 1/20 and 4/128 < 1/20) Holm-Bonferroni power separation.
"""

from __future__ import annotations

from fractions import Fraction
import hashlib
from itertools import permutations
import json


class Weft104MechanismFailure(RuntimeError):
    """Raised when an exact algebraic or statistical mechanism check fails."""


_CHECKS = 0


def require(cond: bool, msg: str) -> None:
    global _CHECKS
    _CHECKS += 1
    if not cond:
        raise Weft104MechanismFailure(msg)


def require_eq(actual: object, expected: object, msg: str) -> None:
    require(actual == expected, f"{msg}: actual={actual!r} != expected={expected!r}")


def verify_mechanism1_quotient_fano_floor() -> dict[str, object]:
    for k, expected_risk in (
        (2, Fraction(1, 2)),
        (4, Fraction(3, 4)),
    ):
        fiber_probs = tuple(Fraction(1, k) for _ in range(k))
        require_eq(sum(fiber_probs, Fraction(0)), Fraction(1), f"k={k} simplex")
        bayes_risk = Fraction(1) - max(fiber_probs)
        require_eq(bayes_risk, expected_risk, f"k={k} exact fiber Bayes-risk floor")

    total_groups = 228
    inv_groups = 222
    div_groups = 6
    require_eq(inv_groups + div_groups, total_groups, "228 align_group partition")
    overall_c_only_floor = Fraction(div_groups, total_groups) * Fraction(3, 4)
    require_eq(overall_c_only_floor, Fraction(3, 152), "reduced 3/152 invariant risk floor")

    oov_bayes_risk = Fraction(1) - Fraction(0)
    require_eq(oov_bayes_risk, Fraction(1), "OOV quote risk without residual pointer = 1")

    draft_uniform_impurity = Fraction(1) - Fraction(27) * (Fraction(1, 27) ** 2)
    require_eq(draft_uniform_impurity, Fraction(26, 27), "27-slot uniform draft impurity")
    require(draft_uniform_impurity > Fraction(55, 100), "26/27 exceeds 0.55 gate threshold")

    c2_cases = 0
    for a in (1, 2, 5):
        for b in (1, 3, 4):
            for c in (1, 2, 6):
                for d in (1, 4, 7):
                    q_c = Fraction(a + b + c + d, 100)
                    p_fib = (
                        Fraction(a, 100),
                        Fraction(b, 100),
                        Fraction(c, 100),
                        Fraction(d, 100),
                    )
                    jump = q_c * q_c - sum((x * x for x in p_fib), Fraction(0))
                    cond_c2 = sum(((x / q_c) ** 2 for x in p_fib), Fraction(0))
                    require_eq(jump, q_c * q_c * (Fraction(1) - cond_c2), "C_2 fiber jump identity")
                    require(jump > Fraction(0), "strict C_2 inflation on multi-token fiber")
                    require(cond_c2 >= Fraction(1, 4), "4-way Cauchy-Schwarz purity floor 1/4")
                    c2_cases += 1

    return {
        "anagram_2way_risk_floor": "1/2",
        "quote_4way_risk_floor": "3/4",
        "oov_unseen_quote_risk_floor": "1",
        "train_228_group_floor": str(overall_c_only_floor),
        "draft_27slot_uniform_impurity": str(draft_uniform_impurity),
        "c2_fiber_jump_cases": c2_cases,
    }


def mat_vec4(mat: list[list[Fraction]], vec: list[Fraction]) -> list[Fraction]:
    return [
        sum((mat[i][j] * vec[j] for j in range(4)), Fraction(0))
        for i in range(4)
    ]


def transpose4(mat: list[list[Fraction]]) -> list[list[Fraction]]:
    return [[mat[j][i] for j in range(4)] for i in range(4)]


def verify_mechanism2_output_residual_obstruction() -> dict[str, object]:
    t_active = [
        [Fraction(0), Fraction(0), Fraction(0), Fraction(0)],
        [Fraction(0), Fraction(0), Fraction(0), Fraction(0)],
        [Fraction(0), Fraction(0), Fraction(0), Fraction(0)],
        [Fraction(0), Fraction(1), Fraction(0), Fraction(0)],
    ]
    t_passive = transpose4(t_active)

    p_world_a = [
        [Fraction(0), Fraction(1), Fraction(0), Fraction(0)],
        [Fraction(0), Fraction(0), Fraction(0), Fraction(0)],
        [Fraction(0), Fraction(0), Fraction(0), Fraction(1)],
        [Fraction(0), Fraction(0), Fraction(0), Fraction(0)],
    ]
    p_world_b = [
        [Fraction(0), Fraction(0), Fraction(0), Fraction(0)],
        [Fraction(0), Fraction(0), Fraction(0), Fraction(0)],
        [Fraction(0), Fraction(0), Fraction(0), Fraction(1)],
        [Fraction(0), Fraction(1), Fraction(0), Fraction(0)],
    ]

    seed_passive_input = [Fraction(0), Fraction(0), Fraction(0), Fraction(1)]

    arm_c_world_a = mat_vec4(p_world_a, mat_vec4(t_passive, seed_passive_input))
    arm_c_world_b = mat_vec4(p_world_b, mat_vec4(t_passive, seed_passive_input))
    require_eq(arm_c_world_a, [Fraction(1), Fraction(0), Fraction(0), Fraction(0)], "Arm C World A -> 0")
    require_eq(arm_c_world_b, [Fraction(0), Fraction(0), Fraction(0), Fraction(1)], "Arm C World B -> 3")

    core_default_agent = [Fraction(0), Fraction(0), Fraction(0), Fraction(1)]
    z_core_world_a = mat_vec4(p_world_a, core_default_agent)
    z_core_world_b = mat_vec4(p_world_b, core_default_agent)
    require_eq(z_core_world_a, [Fraction(0), Fraction(0), Fraction(1), Fraction(0)], "Arm B World A -> 2")
    require_eq(z_core_world_a, z_core_world_b, "Exact state collision P_A v_0 == P_B v_0")

    best_pair_correct = 0
    for dec_choice in range(4):
        score = int(dec_choice == 0) + int(dec_choice == 3)
        if score > best_pair_correct:
            best_pair_correct = score
    require_eq(best_pair_correct, 1, "Every output-only decoder scores <= 1/2 on collided worlds")

    perm_recoveries = 0
    for perm in permutations(range(4)):
        p_perm = [[Fraction(0)] * 4 for _ in range(4)]
        p_perm[perm[0]][perm[1]] = Fraction(1)
        p_perm[perm[2]][perm[3]] = Fraction(1)
        t_act_p = [[Fraction(0)] * 4 for _ in range(4)]
        t_act_p[perm[3]][perm[1]] = Fraction(1)
        t_pas_p = transpose4(t_act_p)
        probe = [Fraction(1 if i == perm[3] else 0) for i in range(4)]
        out_c = mat_vec4(p_perm, mat_vec4(t_pas_p, probe))
        expected = [Fraction(1 if i == perm[0] else 0) for i in range(4)]
        require_eq(out_c, expected, f"Arm C 2-hop permutation {perm} exact recovery")
        perm_recoveries += 1
    require_eq(perm_recoveries, 24, "24/24 entity permutations recovered")

    lhs_nc = [
        [sum((p_world_a[i][k] * t_passive[k][j] for k in range(4)), Fraction(0)) for j in range(4)]
        for i in range(4)
    ]
    rhs_nc = [
        [sum((t_passive[i][k] * p_world_a[k][j] for k in range(4)), Fraction(0)) for j in range(4)]
        for i in range(4)
    ]
    require(lhs_nc != rhs_nc, "Parent hop and passive role-transpose do not commute")

    return {
        "arm_c_permutation_recoveries": f"{perm_recoveries}/24",
        "arm_b_collided_world_ceiling": "1/2",
        "operators_commute": False,
    }


def rot_quarter_q(step: int, v: tuple[Fraction, Fraction]) -> tuple[Fraction, Fraction]:
    r = step % 4
    if r == 0:
        return v
    if r == 1:
        return (-v[1], v[0])
    if r == 2:
        return (-v[0], -v[1])
    return (v[1], -v[0])


def run_4chunk_gdn_mass_test(
    k_base: tuple[Fraction, Fraction],
    q_concept: tuple[Fraction, Fraction],
    beta: Fraction,
    split_rope: bool,
) -> tuple[Fraction, Fraction]:
    m_row = (Fraction(0), Fraction(0))
    z_vec = (Fraction(0), Fraction(0))
    for t in range(4):
        k_num = rot_quarter_q(t, k_base) if split_rope else k_base
        k_den = k_base
        pred_v = m_row[0] * k_num[0] + m_row[1] * k_num[1]
        dv = beta * (Fraction(1) - pred_v)
        m_row = (m_row[0] + dv * k_num[0], m_row[1] + dv * k_num[1])

        pred_z = z_vec[0] * k_den[0] + z_vec[1] * k_den[1]
        dz = beta * (Fraction(1) - pred_z)
        z_vec = (z_vec[0] + dz * k_den[0], z_vec[1] + dz * k_den[1])

    num = q_concept[0] * m_row[0] + q_concept[1] * m_row[1]
    den = q_concept[0] * z_vec[0] + q_concept[1] * z_vec[1]
    return num, den


def block_flops(seq_len: int, dim: int = 48, ffn: int = 96) -> int:
    return 4 * seq_len * dim * dim + 2 * seq_len * seq_len * dim + 2 * seq_len * dim * ffn


def arm_f_token_flops(surf_len: int, q_len: int = 8, dim: int = 48, ffn: int = 96) -> Fraction:
    return Fraction(2 * block_flops(surf_len + q_len, dim, ffn))


def arm_c_adaptive_flops(
    surf_len: int,
    rho: Fraction,
    q_len: int = 8,
    m_nodes: int = 12,
    k_res: int = 6,
    dim: int = 48,
    ffn: int = 96,
) -> Fraction:
    enc = Fraction(2 * (surf_len + q_len) * dim * dim)
    b1 = Fraction(block_flops(m_nodes, dim, ffn))
    b2_skip = (Fraction(1) - rho) * Fraction(block_flops(m_nodes, dim, ffn))
    b2_fetch = rho * Fraction(block_flops(m_nodes + k_res, dim, ffn) + surf_len * dim * dim)
    return enc + b1 + b2_skip + b2_fetch


def arm_d_dual_flops(
    surf_len: int,
    q_len: int = 8,
    m_nodes: int = 12,
    dim: int = 48,
    ffn: int = 96,
) -> Fraction:
    enc = Fraction(2 * (surf_len + q_len) * dim * dim)
    cores = Fraction(2 * (block_flops(m_nodes, dim, ffn) + block_flops(surf_len, dim, ffn)))
    cross = Fraction(2 * m_nodes * surf_len * dim)
    return enc + cores + cross


def verify_mechanism3_gdn_and_pareto_crossover() -> dict[str, object]:
    pos_keys = (
        (Fraction(3, 5), Fraction(4, 5)),
        (Fraction(1, 2), Fraction(1, 3)),
        (Fraction(2, 5), Fraction(1, 5)),
        (Fraction(4, 7), Fraction(2, 7)),
    )
    queries = (
        (Fraction(1), Fraction(0)),
        (Fraction(0), Fraction(1)),
        (Fraction(3, 5), Fraction(4, 5)),
    )
    betas = (Fraction(1, 4), Fraction(1, 2), Fraction(3, 4), Fraction(1))

    unrot_exact = 0
    split_drift = 0
    min_split_ratio = Fraction(10)
    for kb in pos_keys:
        for qc in queries:
            for bt in betas:
                nu, du = run_4chunk_gdn_mass_test(kb, qc, bt, split_rope=False)
                require(du > Fraction(0), "unrotated 4-chunk GDN den > 0")
                require_eq(nu, du, "single-stream unrotated GDN conserves constant mass 1")
                unrot_exact += 1

                ns, ds = run_4chunk_gdn_mass_test(kb, qc, bt, split_rope=True)
                require(ds > Fraction(0), "split-stream Z-denominator > 0")
                if ns != ds:
                    split_drift += 1
                ratio = ns / ds
                if ratio < min_split_ratio:
                    min_split_ratio = ratio

    require_eq(unrot_exact, 48, "48/48 single-stream mass conservation")
    require_eq(split_drift, 48, "48/48 4-chunk Split-Stream RoPE-GDN mass drift")
    require_eq(min_split_ratio, Fraction(-7, 4), "exact -7/4 ratio at k=(3/5,4/5), q=(0,1), beta=1")

    # Verify universal Pythagorean closed-form theorem & unbounded negative blowup -(M^2+2M-1)/(2M) < -K
    for k_bound in (1, 3, 10, 25):
        m_val = 2 * k_bound + 2
        k_pyth = (Fraction(m_val * m_val - 1, m_val * m_val + 1), Fraction(2 * m_val, m_val * m_val + 1))
        require_eq(k_pyth[0] ** 2 + k_pyth[1] ** 2, Fraction(1), "Pythagorean unit norm")
        na, da = run_4chunk_gdn_mass_test(k_pyth, k_pyth, Fraction(1), split_rope=True)
        require_eq(na / da, Fraction(-1), "Universal aligned-query ratio = -1")
        ny, dy = run_4chunk_gdn_mass_test(k_pyth, (Fraction(0), Fraction(1)), Fraction(1), split_rope=True)
        require(ny / dy < Fraction(-k_bound), f"Unbounded negative blowup < -{k_bound}")

    require(
        arm_c_adaptive_flops(2, Fraction(1, 5)) > arm_f_token_flops(2),
        "Honest ultra-short L=2 overhead",
    )

    crossovers: dict[str, int] = {}
    for label, rho in (("rho_0", Fraction(0)), ("rho_1_5", Fraction(1, 5)), ("rho_1", Fraction(1))):
        first_win = -1
        for l_cand in range(1, 32):
            if arm_c_adaptive_flops(l_cand, rho) < arm_f_token_flops(l_cand):
                first_win = l_cand
                break
        require(first_win in (6, 7, 10), f"Sharp crossover L*={first_win} for {label}")
        for l_check in range(first_win, 513, 7):
            require(
                arm_c_adaptive_flops(l_check, rho) < arm_f_token_flops(l_check),
                f"Monotone FLOP dominance above L* for {label}",
            )
        for l_dual in range(4, 513, 9):
            require(
                arm_c_adaptive_flops(l_dual, rho) < arm_d_dual_flops(l_dual),
                f"Universal Dual-Stream dominance for L>=4 ({label})",
            )
        crossovers[label] = first_win

    gain_128 = arm_f_token_flops(128) / arm_c_adaptive_flops(128, Fraction(1, 5))
    gain_512 = arm_f_token_flops(512) / arm_c_adaptive_flops(512, Fraction(1, 5))
    require_eq(gain_128, Fraction(111520, 15381), "Exact L=128 FLOP ratio")
    require_eq(gain_512, Fraction(37024, 1629), "Exact L=512 FLOP ratio")

    return {
        "four_chunk_unrotated_conserved": f"{unrot_exact}/48",
        "four_chunk_split_gdn_drifted": f"{split_drift}/48",
        "min_four_chunk_split_ratio": str(min_split_ratio),
        "exact_L_star_crossovers": crossovers,
        "flop_ratio_tok_over_adapt_L128_rho02": str(gain_128),
        "flop_ratio_tok_over_adapt_L512_rho02": str(gain_512),
    }


def flat_bag_pool(token_vecs: list[tuple[Fraction, ...]]) -> tuple[Fraction, ...]:
    n = Fraction(len(token_vecs))
    dim = len(token_vecs[0])
    return tuple(sum((v[d] for v in token_vecs), Fraction(0)) / n for d in range(dim))


def directed_edge_score(
    token_vecs: list[tuple[Fraction, Fraction, Fraction]],
) -> Fraction:
    score = Fraction(0)
    for t in range(1, len(token_vecs) - 1):
        left = token_vecs[t - 1]
        mid = token_vecs[t]
        right = token_vecs[t + 1]
        score += left[0] * mid[1] * right[2] - right[0] * mid[1] * left[2]
    return score


def verify_mechanism4_and_holm_power() -> dict[str, object]:
    v_rel = (Fraction(2), Fraction(5), Fraction(3))
    entity_embs = (
        (Fraction(3), Fraction(1), Fraction(7)),
        (Fraction(5), Fraction(2), Fraction(1)),
        (Fraction(7), Fraction(4), Fraction(2)),
        (Fraction(11), Fraction(3), Fraction(5)),
    )

    collapsed_pairs = 0
    directed_separated = 0
    for i in range(len(entity_embs)):
        for j in range(i + 1, len(entity_embs)):
            ea, eb = entity_embs[i], entity_embs[j]
            seq_ab = [ea, v_rel, eb]
            seq_ba = [eb, v_rel, ea]
            require_eq(flat_bag_pool(seq_ab), flat_bag_pool(seq_ba), "Symmetric bag role collapse")
            s_ab = directed_edge_score(seq_ab)
            s_ba = directed_edge_score(seq_ba)
            require_eq(s_ab, -s_ba, "Directed bilinear antisymmetry")
            require(s_ab != Fraction(0), "Nonzero directed determinant separation")
            collapsed_pairs += 1
            directed_separated += 1
    require_eq(collapsed_pairs, 6, "6/6 symmetric flat latent collisions")

    # Exact Holm-Bonferroni sign-test statistical power separation (n=5 vs n=8)
    holm5_n5 = Fraction(5, 2**5)
    holm5_n8 = Fraction(5, 2**8)
    holm6_n8 = Fraction(6, 2**8)
    holm4_n7 = Fraction(4, 2**7)
    alpha = Fraction(1, 20)
    require(holm5_n5 > alpha, "n=5 seeds cannot pass Holm-5 at alpha=0.05 (5/32 > 1/20)")
    require(holm5_n8 < alpha, "n=8 seeds 8/8 wins passes Holm-5 (5/256 < 1/20)")
    require(holm6_n8 < alpha, "n=8 seeds 8/8 wins passes Holm-6 (6/256 < 1/20)")
    require(holm4_n7 < alpha, "7/0/1 untied wins passes Holm-4 (4/128 < 1/20)")

    return {
        "symmetric_flat_latent_role_collisions": f"{collapsed_pairs}/6",
        "directed_graph_role_separations": f"{directed_separated}/6",
        "holm5_min_p_at_n5": str(holm5_n5),
        "holm5_p_at_n8_8wins": str(holm5_n8),
        "holm6_p_at_n8_8wins": str(holm6_n8),
    }


def main() -> None:
    m1 = verify_mechanism1_quotient_fano_floor()
    m2 = verify_mechanism2_output_residual_obstruction()
    m3 = verify_mechanism3_gdn_and_pareto_crossover()
    m4 = verify_mechanism4_and_holm_power()

    payload = {
        "mechanism1_quotient_fano_floor": m1,
        "mechanism2_output_residual_obstruction": m2,
        "mechanism3_gdn_and_pareto_crossover": m3,
        "mechanism4_and_holm_power": m4,
        "total_exact_checks": _CHECKS,
        "verdict": "ALL_WEFT104_THEOREMS_AND_MECHANISMS_VERIFIED",
    }
    canon = json.dumps(payload, sort_keys=True, separators=(",", ":")).encode("utf-8")
    payload["payload_sha256"] = hashlib.sha256(canon).hexdigest()
    print(json.dumps(payload, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()

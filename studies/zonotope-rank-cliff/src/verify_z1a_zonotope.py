#!/usr/bin/env python3
"""Independent exact verifier for Theorem Z1-A, the sparse-query zonotope rank cliff.

Pure stdlib plus the vendored counterfactual-harness. No code is shared with the
generator. All arithmetic is exact int and Fraction.

What is exhaustive here and what is not:
  * Distortion and enclosure of one explicit code are exhaustive. Both sides are
    linear on each cell of the arrangement of G columns, H columns and coordinate
    hyperplanes, so the extreme rays of the cells decide every k-sparse query.
  * Shared-subset codes are enumerated exhaustively. Per-row subset codes are
    enumerated exhaustively for the listed small shapes and for J_d - I_d at d = 3, 4.
    For J_d - I_d at d >= 5 only the sharp code is evaluated, so the per-row lower
    bound there rests on the Lean library.
  * Rank-r re-encodings cannot be enumerated. Impossibility rests on the kernel and
    rank facts checked here plus the Lean proof. Sample codes are only samples.
  * The diamond lower bound is sampled on a rational grid.
  * Instance checks are finite. Statements for all G belong to the Lean library.

Usage: python3 -I -B src/verify_z1a_zonotope.py [--root DIR] [--out-json PATH]
       [--fault-test] [--check-upstream-harness DIR]
Exit 0 all checks pass, 1 a check failed, 2 CS33_NO_INPUT.
"""
from __future__ import annotations

import argparse
import ast
from fractions import Fraction
from functools import lru_cache
import hashlib
from itertools import combinations, product
import json
from pathlib import Path
import re
import shutil
import sys
import tempfile

DEFAULT_ROOT = Path(__file__).resolve().parent.parent

# BEGIN PINS
PINS = {
    "audit": "6a188e97b94d9f5495deea0ecbad4cd1c6c2768ef10a54aca4ac6ee31dbe3035",
    "generator": "ae806faf80c86cd8887a91987fbb5dd3d352b0e09bbc70bd72b40750178341ba",
    "lean": {
        "lean/CheckSignatures.lean": "9a58a3841bf95aa12834e2d829a2ce77d68fc9fe85ccf328165a4594c0d17cad",
        "lean/VerifyAxioms.lean": "aabe403f79ba7b2e26edf917adedbf5ee416f0f4ad33d7d1fba986eea9429c3c",
        "lean/ZonotopeRankCliff.lean": "7d7d93bf42ed65e28b6d16022652d9351335e9b690051cdbba851421e72a6887",
        "lean/ZonotopeRankCliff/Attain.lean": "2498f819ceb45d3b932ba40a0676b8dc528f30db92233268f7ce83f940c78f53",
        "lean/ZonotopeRankCliff/Auerbach.lean": "7bf454f98691c0358cb9ca8ac31491732aebf9aeeeece0e96bc354e2c5a8c230",
        "lean/ZonotopeRankCliff/Cliff.lean": "e250ae1779b07e427a0a25f8b91665c38b703297166c3e1c7cc05b2044ad1147",
        "lean/ZonotopeRankCliff/Defs.lean": "a8a168efa27f9d3d7a42a1525d32e6b36269a4a4acd42d3dc78126c05eb2de54",
        "lean/ZonotopeRankCliff/Det.lean": "845fd30075e1773521f8146b7ea86bfa24129cee80427983b3dba91cd5022643",
        "lean/ZonotopeRankCliff/Dichotomy.lean": "81b340042cdde857c00bfba8077344db9651bf8f19d373878890ab2d65756ece",
        "lean/ZonotopeRankCliff/Field.lean": "1dfaa02adc2da97b178c26e45eecf5921eb065340c8166e4d735581f6035238c",
        "lean/ZonotopeRankCliff/Helly.lean": "baf6fd07ed4a74dd9d9e98a40b9a342e78b2b1c9b8274a8bd7507abe8eada9a6",
        "lean/ZonotopeRankCliff/JdMinusId.lean": "a7af0d4992285948314e09e385f589099734056b307125754b31249aa770b8b2",
        "lean/ZonotopeRankCliff/LinAlg.lean": "6574354d2659557112160a8436833cd3de4209611547dde49e6e583d49bd4a4b",
        "lean/ZonotopeRankCliff/Main.lean": "0a36745d1dc3f50ffc137efc117323f0fc420d678a3d1c9250a5007d3e413d5e",
        "lean/ZonotopeRankCliff/Planar.lean": "d596248ef131b1054983ccbcb62b886c5d50a3a759dbae68101c0833ee188359",
        "lean/ZonotopeRankCliff/Rational.lean": "c02768e44a3e57ea2b6c8f678c800adc4b9699b0567a61390488f71866c6b4cd",
        "lean/ZonotopeRankCliff/Ring.lean": "7790b538b6859eaf4ff3afdce011df1966729bddfb1aee38bdefa0de67bdc918",
        "lean/ZonotopeRankCliff/Uniform.lean": "55548fb122c5b1555945e297aac6fabce3cd8f00b849b5509cda61b04f8ed070",
        "lean/lake-manifest.json": "5e0adbac28d03c9adb7463f469bafb6329c46ec9915d7361fc36463ff06fadc5",
        "lean/lakefile.toml": "37a2daf8766d25658bceda5bbdee0f9e091a83bd764f95e5abfe5d9b08a6b26d",
        "lean/lean-toolchain": "582a63f8f9c5128067b688778c1051cf1464c3ca9d57b9325025c051c29b774a"
    },
    "readme": "ff760e956a6ade494b557dc1ad47034cecfe6a972cadf3f633658fb982e3e314",
    "receipt": "808c1295522317d7fb8d04477dd0025ec4843491fbf697d33666a5f0c6a60ffe",
    "router": "3d86d0db7e1db6c93c43d2dc0a8175f1a17fb2f5b7baec8de318892552827538",
    "task_spec": "c72fe892e433bdc4f13a36997597030b9d0013e7781043eec094e372562917b1",
    "vendor": {
        "vendor/counterfactual_harness/LICENSE": "08170992e0525ef66b8f9135cc81427ca0b667ef0ebb0f5ed34f40c31a36baf8",
        "vendor/counterfactual_harness/__init__.py": "2595cdbd941fa1d191ee408e3d1a85e3c1916f6dc08dd6f894b22b9a0621dbb1",
        "vendor/counterfactual_harness/__main__.py": "02b98e10eb345412a62def3e9b692e7f9a5f7079005effec5a3db986ec359e80",
        "vendor/counterfactual_harness/atif.py": "1ed7386066b97f5e9137e5a5c0bb073a75501dd6a8e3e35ef787303735bf64b0",
        "vendor/counterfactual_harness/cli.py": "7facbedfaaf050adfc26129c6268b046e8e275eca8d79ec8a1de047b70eaed5d",
        "vendor/counterfactual_harness/core.py": "4180e2d0267758d22a83051a373b785301ee77bf2fc3257d3facc8a05e45cb8a",
        "vendor/counterfactual_harness/gates.py": "d80f751180467fa43bb89ee1080bf32c1f3198518365894905f0d67e28bf011d",
        "vendor/counterfactual_harness/perturb.py": "ea345c7cc5b16719ea3a7470338837628a5e7f47f495127bb8523c63ec1d3604",
        "vendor/counterfactual_harness/prereq_dag.py": "af7e21443e2cc61d67271412d86a58e415d3f4695e84e37a929a6b27444b5bcd",
        "vendor/counterfactual_harness/py.typed": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
        "vendor/counterfactual_harness/sandbox.py": "20872ac1261791eaa412466b9e80b46da4608bf46b1d1c4f946d568a43f1fbfb",
        "vendor/counterfactual_harness/selftest.py": "b8ed24f13f413e733971c776adba28dffe84902250488cf65973af8bf7f5b18a"
    },
    "witness": "95cebdcf3598fb9e95225e1ba8f29db317f549e929e091e16614c18f8d056829"
}
# END PINS

STUDY_ID = "z1a_sparse_query_zonotope_rank_cliff"
RAW_SCHEMA = "z1a_zonotope_rank_cliff_raw_witnesses.v1"
TARGET_REPO = "Moissanite-Labs/weft-loom"
LEAN_TOOLCHAIN = "leanprover/lean4:v4.36.0"
RAW_NAME = "data/z1a_raw_witnesses.json"
VERDICT_NAME = "data/z1a_verdict.json"
LOCK_NAME = "data/z1a_claims_lock.json"
RECEIPT_NAME = "data/z1a_lean_axioms_receipt.txt"
ROUTER_NAME = "data/z1a_ant_router_log.json"
VERIFIER_NAME = "src/verify_z1a_zonotope.py"
GENERATOR_NAME = "src/generate_z1a_witnesses.py"
STUDY_DIRS = ("data", "lean", "lean/ZonotopeRankCliff", "src", "vendor", "vendor/counterfactual_harness")
STUDY_FILES = frozenset({
    "AUDIT_LOG.md", "README.md", "SHA256SUMS", "TASK_SPEC.md", "r4.sh", RAW_NAME, VERDICT_NAME, LOCK_NAME,
    RECEIPT_NAME, ROUTER_NAME, VERIFIER_NAME, GENERATOR_NAME,
})
BANNED_ARXIV = "1201." + "3666"
ROUTER_KEYS = frozenset({
    "applied_restricted", "author_family", "clean_room_verification_reserved", "destination", "domain",
    "domain_tier", "route", "task_modified", "task_sha256",
})
FAULT_COUNT = 111
PUBLIC_DECLARATIONS = 639
# Statements README.md must carry. The rest of its prose rests on the reviewed digest pin.
README_NEEDLES = (
    "R + (R + 1) * (2^n - 2^max(0, n - k))", f"{PUBLIC_DECLARATIONS} public declarations",
    f"makes {FAULT_COUNT} separate edits", "has 100 frames",
)
HOST_LEAKS = (b"/" + b"Users/", b"/" + b"home/")

TOP_KEYS = frozenset({
    "schema", "study", "target_repo", "ant_router_provenance", "citations", "frame_manifest",
    "base_cases", "decoy_cases", "equivariance_cases", "positive_controls", "valid_witness_slot_fixtures",
})

SLICE_IDS = (
    "z1a_tri_dichotomy_and_cliff", "z1a_uniform_construction_bound",
    "z1a_planar_constant_two", "z1a_helly_and_jd_minus_id",
)
# Case id: type, d, m, k, r. A required case cannot be replaced by another one under the same name.
CASE_SHAPES = {
    SLICE_IDS[0]: {
        "s1_obstruction_d3_m2_k2_r0": ("obstruction", 3, 2, 2, 0),
        "s1_obstruction_d4_m3_k2_r1": ("obstruction", 4, 3, 2, 1),
        "s1_obstruction_d5_m4_k3_r2": ("obstruction", 5, 4, 3, 2),
        "s1_obstruction_d6_m5_k3_r3": ("obstruction", 6, 5, 3, 3),
        "s1_obstruction_d6_m4_k4_r2": ("obstruction", 6, 4, 4, 2),
        "s1_obstruction_d5_m3_k2_r1": ("obstruction", 5, 3, 2, 1),
        "s1_tri_reenc_only": ("tri", 2, 2, 2, 1),
        "s1_tri_coord_only": ("tri", 4, 2, 2, 1),
        "s1_tri_all_three": ("tri", 3, 2, 2, 1),
        "s1_tri_none": ("tri", 4, 2, 2, 1),
        "s1_subset_d3_m3_k2_r1": ("subset_obstruction", 3, 3, 2, 1),
        "s1_subset_d3_m3_k2_r2": ("subset_obstruction", 3, 3, 2, 2),
        "s1_subset_d4_m2_k4_r2": ("subset_obstruction", 4, 2, 4, 2),
    },
    SLICE_IDS[1]: {
        "s2_near_dep_d2_eps3": ("construction", 2, 2, 2, 1),
        "s2_near_dep_d2_eps6": ("construction", 2, 2, 2, 1),
        "s2_near_dep_d3k3": ("construction", 3, 3, 3, 2),
        "s2_d3k2": ("construction", 3, 3, 2, 1),
        "s2_d4k2": ("construction", 4, 4, 2, 2),
        "s2_d4k4": ("construction", 4, 4, 4, 3),
        "s2_d5k2": ("construction", 5, 4, 2, 2),
        "s2_d6k3": ("construction", 6, 4, 3, 4),
        "s2_d6k2": ("construction", 6, 3, 2, 3),
        "s2_rank_deficient_d4k2": ("construction", 4, 3, 2, 2),
        "s2_tau_zero_d3k2": ("construction", 3, 2, 2, 1),
    },
    SLICE_IDS[2]: {
        "s3_trivial_row0_zero": ("planar", 2, 2, 2, 1),
        "s3_single_column": ("planar", 2, 1, 2, 1),
        "s3_square": ("planar", 2, 2, 2, 1),
        "s3_near_degenerate": ("planar", 2, 2, 2, 1),
        "s3_tiny_row0": ("planar", 2, 2, 2, 1),
        "s3_hexagon": ("planar", 2, 3, 2, 1),
        "s3_skew_m4": ("planar", 2, 4, 2, 1),
        "s3_rational_m5": ("planar", 2, 5, 2, 1),
        "s3_wide_spread": ("planar", 2, 3, 2, 1),
        "s3_diamond_m2": ("diamond", 2, 2, 2, 1),
        "s3_diamond_m5": ("diamond", 2, 5, 2, 1),
    },
    SLICE_IDS[3]: {
        "s4_helly_pos_tight": ("helly", 2, 2, 2, 1),
        "s4_helly_neg_pair": ("helly", 2, 2, 2, 1),
        "s4_helly_neg_single": ("helly", 2, 2, 2, 1),
        "s4_helly_pos_three": ("helly", 3, 2, 3, 1),
        "s4_helly_neg_three": ("helly", 3, 2, 3, 1),
        "s4_helly_pos_signed": ("helly", 2, 3, 2, 1),
        "s4_helly_neg_signed": ("helly", 2, 3, 2, 1),
        "s4_helly_pos_zero_h": ("helly", 3, 4, 3, 1),
        "s4_helly_pos_d4m5": ("helly", 4, 5, 4, 1),
        "s4_helly_neg_d4m5": ("helly", 4, 5, 4, 1),
        "s4_jd_d3": ("jd", 3, 3, 2, 1),
        "s4_jd_d4": ("jd", 4, 4, 2, 1),
        "s4_jd_d5": ("jd", 5, 5, 2, 1),
        "s4_jd_d6": ("jd", 6, 6, 2, 1),
        "s4_jd_d7": ("jd", 7, 7, 2, 1),
        "s4_jd_d8": ("jd", 8, 8, 2, 1),
        "s4_jd_d9": ("jd", 9, 9, 2, 1),
        "s4_jd_d10": ("jd", 10, 10, 2, 1),
    },
}
# Control id: d, k, m, r.
CONTROL_SHAPES = {
    "ctrl_obstruction_rank_two": (4, 2, 3, 1), "ctrl_diamond_exact_two": (2, 2, 2, 1),
    "ctrl_identical_rows_exact_one": (2, 2, 3, 1), "ctrl_jd3_octagonal_one": (3, 2, 3, 1),
}
SEPARATION_CASES = frozenset({"s2_near_dep_d2_eps3", "s2_near_dep_d2_eps6", "s2_near_dep_d3k3"})
SEPARATION_FLOOR = 500

# Decoy id: kind, target case, the one field it may change, the finding that change must cause, and
# the exact shift and inverse shift as they stand in the witness file, type included.
DECOYS = {
    "dc01": ("obstruction_rank_raise", "s1_obstruction_d4_m3_k2_r1", ("r",),
             "rank is not below min(m, d - ceil(d/k))", 1, -1),
    "dc02": ("obstruction_kernel_query_shift", "s1_obstruction_d5_m4_k3_r2", ("kernel_queries", 0, 0),
             "query 0 is not in the kernel", "1/2", "-1/2"),
    "dc03": ("tri_truth_flip", "s1_tri_reenc_only", ("coord",),
             "claimed coord flag differs from the kernel-support criterion", 1, -1),
    "dc04": ("construction_residual_shrink", "s2_d3k2", ("rho", 0),
             "pivot remainder is not the elimination error", "-1/1000000", "1/1000000"),
    "dc05": ("construction_distortion_understate", "s2_d4k2", ("kappa",),
             "claimed distortion is not the exact distortion", "-1/97", "1/97"),
    "dc06": ("construction_tau_shift", "s2_near_dep_d2_eps3", ("taus", 0), "tau is not the exact minimum", "1/1000000", "-1/1000000"),
    "dc07": ("planar_threshold_shift", "s3_hexagon", ("beta",), "beta is not the least threshold", "1/7", "-1/7"),
    "dc08": ("planar_distortion_understate", "s3_skew_m4", ("kappa",), "distortion claim fails", "-1/13", "1/13"),
    "dc09": ("diamond_below_two", "s3_diamond_m2", ("lower_bound",), "lower bound differs from the grid minimum", "-1/100", "1/100"),
    "dc10": ("helly_slack_removed", "s4_helly_pos_tight", ("rho", 1), "claimed containment is wrong", "-1/5", "1/5"),
    "dc11": ("jd_refuted_coord_d_minus_r_plus_1", "s4_jd_d4", ("table", 1, "coord_lower"),
             "r=2: exhaustive per-row optimum mismatch", 1, -1),
    "dc12": ("jd_shared_subset_overstate", "s4_jd_d6", ("table", 2, "sub_lower"),
             "r=3: exhaustive shared-subset optimum mismatch", 1, -1),
}

EQUIV_IDS = {
    "column_sign_flip_and_perm": ("s2_near_dep_d2_eps3", "s2_d3k2", "s2_d4k2", "s2_rank_deficient_d4k2", "s3_hexagon",
                                  "s3_skew_m4", "s3_near_degenerate", "s4_helly_pos_three", "s4_helly_neg_signed"),
    "row_signed_permutation": ("s2_near_dep_d2_eps6", "s2_d3k2", "s2_d4k4", "s2_tau_zero_d3k2", "s3_rational_m5",
                               "s3_wide_spread", "s4_helly_pos_signed", "s4_helly_neg_three", "s4_jd_d4"),
    "rational_homothety_x64": ("s2_near_dep_d3k3", "s2_d4k2", "s2_d5k2", "s3_tiny_row0", "s3_rational_m5",
                               "s4_helly_pos_d4m5", "s4_helly_neg_pair", "s4_jd_d3", "s4_jd_d5"),
}
FIXTURE_SLOTS = {
    "REENC_VS_SUBSET_SCOPE": ("reencoding_exists_at_rank_one", "shared_subset_exists_at_rank_one"),
    "SPARSE_VS_FULL_SCOPE": ("two_sparse_distortion_one", "all_query_distortion_one"),
    "PLANAR_SUPPORT_VS_AREA_SCOPE": ("planar_support_distortion", "planar_area_ratio"),
    "RANK1_HELLY_VS_GENERAL_SCOPE": ("pairwise_test_decides_rank_one", "pairwise_test_decides_every_rank"),
}
EXPECTED_TOTAL_FRAMES = 100

CITATION_NEEDLES = (
    "Gopalan", "10.1109/tit.2012.2208937", "arXiv:1106.3625", "Sadraddini", "Tedrake", "arXiv:1903.05214",
    "Kulmburg", "Althoff", "10.1016/j.ejcon.2021.06.028", "arXiv:2101.07716", "Combastel", "Girard", "Kopetzki",
    "Bourgain", "Lindenstrauss", "Milman", "Campi", "Auerbach", "Blatter", "Cheney", "Franchetti",
    "Stolfi", "Figueiredo", "centrally symmetric planar",
)
CITATION_IDS = (
    "gopalan_2012", "sadraddini_tedrake_2019", "kulmburg_althoff_2021", "order_reduction",
    "zonoid_and_auerbach", "projection_constant", "affine_arithmetic", "planar_area_ratio",
)
AUDIT_ROWS = {
    "Z1A-G01": "FALSIFIED", "Z1A-G02": "N0", "Z1A-G03": "N0", "Z1A-G04": "N0",
    "Z1A-G05": "N0", "Z1A-G06": "N0", "Z1A-G07": "N0", "Z1A-G08": "FALSIFIED",
}

CLAIMED_ARMS = [
    "Z1A: exact criteria for finite k-sparse distortion in three rank-r compression classes, with obstructions",
    "Z1A: rank d - ceil(d/k) rational construction with a distortion bound free of m, and the planar constant 2",
]
PUBLIC_CLAIMS = [
    {"claim_id": "Z1A-P1", "tier": "N2_CANDIDATE",
     "statement": "For fixed rational G, finite k-sparse distortion exists iff rank(G_I) <= r (re-encoding), iff every row in I has at most r nonzeros (per-row subsets), iff G_I has at most r nonzero columns (shared subset). The general statement rests on the Lean library. Python replays finite instances."},
    {"claim_id": "Z1A-P2-P3", "tier": "N2_CANDIDATE",
     "statement": "Below rank min(m, d - ceil(d/k)) some 0/1 matrix defeats every re-encoding. At rank d - ceil(d/k) a rational code exists with distortion at most R + (R+1)(2^n - 2^max(0,n-k)). The kernel-support rate ceiling is Gopalan et al. prior work (N0)."},
    {"claim_id": "Z1A-P4", "tier": "N2_CANDIDATE",
     "statement": "For d = k = 2 and r = 1 every rational matrix has a box-remainder code with support-function distortion at most 2. For every fixed m >= 2 the diamond shows that 2 is optimal in the worst case. At m = 1 the constant is 1. The general statements rest on the Lean library."},
    {"claim_id": "Z1A-P5", "tier": "N2_CANDIDATE",
     "statement": "Rank-1 containment is decided by row and pair conditions. On J_d - I_d a rank-1 re-encoding is exact on octagonal queries, while the optimal per-row subset distortion is d - r and the optimal shared-subset distortion is d - 1 at r = 1 and d - r + 1 for 2 <= r < d. The statements for all d rest on the Lean library. Python checks the per-row lower bound exhaustively at d = 3 and 4 only, and the shared-subset optimum at d = 3 to 10."},
    {"claim_id": "Z1A-C1", "tier": "CORRECTION",
     "statement": "The task specification claimed per-row subset distortion at least d - r + 1 on J_d - I_d. That is false. The exact optimum on octagonal queries is d - r."},
]

FORBIDDEN_SUFFIXES = (
    ".pyc", ".olean", ".so", ".dylib", ".o", ".a", ".bin", ".pkl", ".pickle", ".npy", ".npz", ".pt",
    ".safetensors", ".gguf", ".ilean",
)
FORBIDDEN_DIRS = frozenset({"__pycache__", ".lake"})
RATIO_RE = re.compile(r"-?[0-9]{1,60}(/[0-9]{1,60})?")
SHA_LINE_RE = re.compile(r"([0-9a-f]{64})  ([A-Za-z0-9._][A-Za-z0-9._/-]*)")


class VerifyError(ValueError):
    def __init__(self, kind, message):
        self.kind = kind
        self.message = message


# ---------------------------------------------------------------------------
# Strict parsing
# ---------------------------------------------------------------------------

def bad(message):
    return VerifyError("INVALID_WITNESS", message)


def need_int(value, label):
    if type(value) is not int:
        raise bad(f"{label}: expected int, got {type(value).__name__}")
    return value


def exact_typed_eq(a, b):
    """Recursive equality that also requires equal types, so False never stands for 0."""
    if type(a) is not type(b):
        return False
    if isinstance(a, dict):
        return ({(type(k).__name__, k) for k in a} == {(type(k).__name__, k) for k in b}
                and all(exact_typed_eq(value, b[k]) for k, value in a.items()))
    if isinstance(a, (list, tuple)):
        return len(a) == len(b) and all(exact_typed_eq(x, y) for x, y in zip(a, b))
    return a == b


def fractions_of(rows):
    return tuple(tuple(Fraction(x) for x in row) for row in rows)


def field(obj, key, label):
    if not isinstance(obj, dict) or key not in obj:
        raise bad(f"{label}: missing field {key}")
    return obj[key]


def number(value, label):
    if type(value) is int:
        return Fraction(value)
    if type(value) is str and RATIO_RE.fullmatch(value):
        parts = value.split("/")
        den = int(parts[1]) if len(parts) == 2 else 1
        if den != 0:
            return Fraction(int(parts[0]), den)
    raise bad(f"{label}: not an exact rational")


def vector(value, label, size=None):
    if not isinstance(value, list) or (size is not None and len(value) != size):
        raise bad(f"{label}: expected a list of length {size}")
    return tuple(number(x, label) for x in value)


def remainder(value, label, size):
    """The box part of a code. Every rho in the study is read here, so none can be negative."""
    rho = vector(value, label, size)
    if any(x < 0 for x in rho):
        raise bad(f"{label}: negative box remainder")
    return rho


def matrix(value, label, rows=None, cols=None):
    if not isinstance(value, list) or not value or (rows is not None and len(value) != rows):
        raise bad(f"{label}: wrong row count")
    width = cols if cols is not None else (len(value[0]) if isinstance(value[0], list) else -1)
    return tuple(vector(row, label, width) for row in value)


def no_float(token):
    raise VerifyError("FLOAT_FORBIDDEN", f"binary float literal {token[:40]}")


def utf8_text(data, name, errors):
    """The decoded text, or None after recording INVALID_UTF8. Line endings are kept."""
    try:
        return data.decode("utf-8")
    except UnicodeDecodeError as exc:
        errors.append(("INVALID_UTF8", f"{name}: invalid byte at offset {exc.start}"))
        return None


def parse_json(raw):
    def unique(pairs):
        out = {}
        for key, value in pairs:
            if key in out:
                raise VerifyError("DUPLICATE_KEY", f"duplicate JSON key {key[:40]}")
            out[key] = value
        return out

    try:
        return json.loads(raw.decode("utf-8"), object_pairs_hook=unique, parse_float=no_float, parse_constant=no_float)
    except VerifyError:
        raise
    except (ValueError, RecursionError) as exc:
        raise VerifyError("INVALID_JSON", str(exc)[:120]) from None


def sha(data):
    return hashlib.sha256(data).hexdigest()


def dumps(obj):
    return json.dumps(obj, sort_keys=True, indent=2, ensure_ascii=True, allow_nan=False) + "\n"


def frac_text(value):
    value = Fraction(value)
    return str(value.numerator) if value.denominator == 1 else f"{value.numerator}/{value.denominator}"


def quotient(a, b):
    return Fraction(a.numerator * b.denominator, a.denominator * b.numerator)


# ---------------------------------------------------------------------------
# Exact geometry, integer scaled
# ---------------------------------------------------------------------------

def common_scale(values):
    out = 1
    for value in values:
        den = value.denominator
        a, b = out, den
        while b:
            a, b = b, mod(a, b)
        out = out // a * den
    return out


def mod(a, n):
    return a - n * (a // n)


def scaled(value, scale):
    return value.numerator * (scale // value.denominator)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cols_of(rows, width):
    return tuple(tuple(row[c] for row in rows) for c in range(width))


def width_of(rows):
    return len(rows[0]) if rows else 0


def bareiss(rows):
    """Fraction-free integer determinant."""
    work = [list(r) for r in rows]
    n = len(work)
    if n == 0:
        return 1
    sign, prev = 1, 1
    for k in range(n - 1):
        if work[k][k] == 0:
            swap = next((i for i in range(k + 1, n) if work[i][k] != 0), None)
            if swap is None:
                return 0
            work[k], work[swap] = work[swap], work[k]
            sign = -sign
        for i in range(k + 1, n):
            for j in range(k + 1, n):
                work[i][j] = (work[i][j] * work[k][k] - work[i][k] * work[k][j]) // prev
        prev = work[k][k]
    return sign * work[n - 1][n - 1]


def primitive(vec):
    g = 0
    for x in vec:
        a, b = g, abs(x)
        while b:
            a, b = b, mod(a, b)
        g = a
    if g == 0:
        return None
    lead = next(x for x in vec if x != 0)
    if lead < 0:
        g = -g
    return tuple(x // g for x in vec)


def cell_rays_fresh(columns, d, k):
    """Extreme rays of the arrangement cells on every support of size k (up to sign)."""
    found = set()
    for support in combinations(range(d), k):
        normals = set()
        for col in columns:
            normal = primitive(tuple(col[j] for j in support))
            if normal is not None:
                normals.add(normal)
        for a in range(k):
            normals.add(tuple(1 if a == b else 0 for b in range(k)))
        for picked in combinations(sorted(normals), k - 1):
            cross = tuple(
                (-1 if i & 1 else 1) * bareiss([row[:i] + row[i + 1:] for row in picked]) for i in range(k)
            )
            ray = primitive(cross)
            if ray is None:
                continue
            full = [0] * d
            for j, x in zip(support, ray):
                full[j] = x
            found.add(tuple(full))
    return tuple(sorted(found))


cell_rays = lru_cache(maxsize=None)(cell_rays_fresh)


def integer_form(G, H, rho):
    d = len(G)
    if rho and (len(rho) != d or any(x < 0 for x in rho)):
        raise bad("box remainder must be one non-negative entry per row")
    everything = [x for row in G for x in row] + [x for row in H for x in row] + list(rho)
    scale = common_scale(everything)
    gi = tuple(tuple(scaled(x, scale) for x in row) for row in G)
    hi = tuple(tuple(scaled(x, scale) for x in row) for row in H)
    ri = tuple(scaled(x, scale) for x in rho)
    return d, cols_of(gi, width_of(G)), cols_of(hi, width_of(H)), ri, scale


def int_sup(columns, u):
    total = 0
    for col in columns:
        total += abs(dot(col, u))
    return total


def int_box(rho, u):
    return sum(r * abs(x) for r, x in zip(rho, u))


def distortion_fresh(G, H, rho, k):
    """Smallest admissible kappa >= 1 over k-sparse queries, None when infinite.

    The search starts at 1, the least value the definition allows. A code of the zero matrix
    has no query with a nonzero denominator, so its distortion is 1 when the code vanishes too."""
    d, gcols, hcols, ri, _ = integer_form(G, H, rho)
    worst_top, worst_low = 1, 1
    for u in cell_rays(gcols + hcols, d, k):
        top = int_sup(hcols, u) + int_box(ri, u)
        low = int_sup(gcols, u)
        if low == 0:
            if top != 0:
                return None
        elif top * worst_low > worst_top * low:
            worst_top, worst_low = top, low
    return Fraction(worst_top, worst_low)


distortion = lru_cache(maxsize=None)(distortion_fresh)


def encloses_fresh(G, H, rho):
    d, gcols, hcols, ri, _ = integer_form(G, H, rho)
    return all(int_sup(gcols, u) <= int_sup(hcols, u) + int_box(ri, u) for u in cell_rays(gcols + hcols, d, d))


encloses = lru_cache(maxsize=None)(encloses_fresh)


def kernel_support_fresh(G, k):
    d, gcols, _, _, _ = integer_form(G, (), ())
    out = set()
    for u in cell_rays(gcols, d, k):
        if int_sup(gcols, u) == 0:
            out.update(i for i, x in enumerate(u) if x != 0)
    return tuple(sorted(out))


kernel_support = lru_cache(maxsize=None)(kernel_support_fresh)


def min_slice_fresh(G, k, i):
    """tau_i: least h_G(u) over k-sparse u with u_i = 1."""
    d, gcols, _, _, scale = integer_form(G, (), ())
    best = None
    for u in cell_rays(gcols, d, k):
        if u[i] == 0:
            continue
        value = Fraction(int_sup(gcols, u), abs(u[i]) * scale)
        if best is None or value < best:
            best = value
    return best


min_slice = lru_cache(maxsize=None)(min_slice_fresh)


def echelon_rank(rows):
    work = [list(r) for r in rows]
    rank = 0
    for col in range(width_of(rows)):
        found = next((i for i in range(rank, len(work)) if work[i][col] != 0), None)
        if found is None:
            continue
        work[rank], work[found] = work[found], work[rank]
        for i in range(rank + 1, len(work)):
            factor = quotient(work[i][col], work[rank][col])
            work[i] = [a - factor * b for a, b in zip(work[i], work[rank])]
        rank += 1
    return rank


def cramer(columns_square, rhs):
    """Solve a square system given as rows, by Cramer's rule on integers or fractions."""
    n = len(rhs)
    values = [x for row in columns_square for x in row] + list(rhs)
    scale = common_scale(values)
    a = [[scaled(x, scale) for x in row] for row in columns_square]
    b = [scaled(x, scale) for x in rhs]
    base = bareiss(a)
    if base == 0:
        return None
    return [Fraction(bareiss([row[:j] + [b[i]] + row[j + 1:] for i, row in enumerate(a)]), base) for j in range(n)]


def residual_code(G, keeps):
    m = width_of(G)
    zero = Fraction(0)
    H = tuple(tuple(G[i][c] if c in keeps[i] else zero for c in range(m)) for i in range(len(G)))
    rho = tuple(sum((abs(G[i][c]) for c in range(m) if c not in keeps[i]), zero) for i in range(len(G)))
    return H, rho


def best_subset_fresh(G, k, r, shared):
    """Exact optimum over all keep-sets of size at most r. None means always infinite."""
    m = width_of(G)
    subsets = [s for size in range(min(r, m) + 1) for s in combinations(range(m), size)]
    choices = ([s] * len(G) for s in subsets) if shared else product(subsets, repeat=len(G))
    best = None
    for keeps in choices:
        H, rho = residual_code(G, keeps)
        value = distortion(G, H, rho, k)
        if value is not None and (best is None or value < best):
            best = value
    return best


best_subset = lru_cache(maxsize=None)(best_subset_fresh)


def vertex_contained(G, H, rho):
    """Rank-1 containment by direct interval intersection at every sign vertex."""
    one = Fraction(1)
    for eps in product((1, -1), repeat=width_of(G)):
        low, high = -one, one
        for row, h_row, ri in zip(G, H, rho):
            x, h = dot(row, eps), h_row[0]
            if h == 0:
                if abs(x) > ri:
                    return False
                continue
            a, b = quotient(x - ri, h), quotient(x + ri, h)
            low, high = max(low, min(a, b)), min(high, max(a, b))
        if low > high:
            return False
    return True


def helly_law(G, H, rho):
    zero = Fraction(0)
    for i, row in enumerate(G):
        if sum((abs(x) for x in row), zero) > abs(H[i][0]) + rho[i]:
            return False
    for i, j in combinations(range(len(G)), 2):
        hi, hj = H[i][0], H[j][0]
        if hi != 0 and hj != 0:
            lhs = sum((abs(hj * a - hi * b) for a, b in zip(G[i], G[j])), zero)
            if lhs > abs(hj) * rho[i] + abs(hi) * rho[j]:
                return False
    return True


def ceil_div(a, b):
    return (a + b - 1) // b


# ---------------------------------------------------------------------------
# Case checkers. Each returns a list of failures, empty when the claim holds.
# ---------------------------------------------------------------------------

def header(case):
    label = field(case, "case_id", "case")
    if type(label) is not str:
        raise bad("case_id must be a string")
    d, m, k, r = (need_int(field(case, key, label), f"{label}.{key}") for key in ("d", "m", "k", "r"))
    if not (1 <= d <= 10 and 1 <= m <= 10 and 1 <= k <= d and 0 <= r <= 10):
        raise bad(f"{label}: dimensions out of range")
    G = matrix(field(case, "G", label), f"{label}.G", d, m)
    return d, m, k, r, G


def sample_codes(case, d, r):
    out = []
    for code in field(case, "sample_codes", case["case_id"]):
        H = matrix(field(code, "H", "sample"), "sample.H", d, r)
        rho = remainder(field(code, "rho", "sample"), "sample.rho", d)
        out.append((H, rho))
    if not out:
        raise bad(f"{case['case_id']}: no sample codes")
    return out


def check_obstruction(case):
    d, m, k, r, G = header(case)
    fails = []
    if not (2 <= k and r < min(m, d - ceil_div(d, k))):
        return ["rank is not below min(m, d - ceil(d/k))"]
    expected = [[0] * m for _ in range(d)]
    for i in range(r + 1):
        expected[i][i] = 1
    for b in range(d - r - 1):
        for c in range(r + 1):
            if c // (k - 1) == b:
                expected[r + 1 + b][c] = 1
    if not exact_typed_eq(G, fractions_of(expected)):
        fails.append("G is not the stated obstruction matrix")
    queries = [vector(q, "kernel_query", d) for q in field(case, "kernel_queries", case["case_id"])]
    if len(queries) != r + 1:
        fails.append("need one kernel query per identity row")
    for i, q in enumerate(queries):
        if sum(1 for x in q if x != 0) > k or q[i] == 0:
            fails.append(f"query {i} is not k-sparse through row {i}")
        if any(dot(col, q) != 0 for col in cols_of(G, m)):
            fails.append(f"query {i} is not in the kernel")
    union = kernel_support(G, k)
    if not set(range(r + 1)) <= set(union):
        fails.append("kernel support misses an identity row")
    if echelon_rank([G[i] for i in range(r + 1)]) != r + 1 or echelon_rank([G[i] for i in union]) <= r:
        fails.append("rank of G on the kernel support does not exceed r")
    enclosing = 0
    for H, rho in sample_codes(case, d, r):
        if not encloses(G, H, rho):
            continue
        enclosing += 1
        hcols = cols_of(H, r)
        if not any(sum(abs(dot(c, q)) for c in hcols) + sum(a * abs(x) for a, x in zip(rho, q)) > 0 for q in queries):
            fails.append("a sample enclosure survives every kernel query")
    if not enclosing:
        fails.append("no sample code is an enclosure, so the samples test nothing")
    return fails


def check_tri(case):
    d, m, k, r, G = header(case)
    fails = []
    union = kernel_support(G, k)
    rows = [G[i] for i in union]
    truth = {
        "reenc": int((echelon_rank(rows) if rows else 0) <= r),
        "coord": int(all(sum(1 for x in row if x != 0) <= r for row in rows)),
        "sub": int(sum(1 for c in range(m) if any(row[c] != 0 for row in rows)) <= r),
    }
    for name, value in truth.items():
        if need_int(field(case, name, case["case_id"]), name) != value:
            fails.append(f"claimed {name} flag differs from the kernel-support criterion")
    if int(best_subset(G, k, r, True) is not None) != truth["sub"]:
        fails.append("exhaustive shared-subset search contradicts the criterion")
    if int(best_subset(G, k, r, False) is not None) != truth["coord"]:
        fails.append("exhaustive per-row search contradicts the criterion")
    if truth["reenc"]:
        code = field(case, "reenc_code", case["case_id"])
        H = matrix(field(code, "H", "reenc"), "reenc.H", d, r)
        rho = remainder(field(code, "rho", "reenc"), "reenc.rho", d)
        if not encloses(G, H, rho) or distortion(G, H, rho, k) is None:
            fails.append("re-encoding code is not an enclosure with finite distortion")
    else:
        enclosing = [c for c in sample_codes(case, d, r) if encloses(G, c[0], c[1])]
        if not enclosing:
            fails.append("no sample code is an enclosure, so the samples test nothing")
        if any(distortion(G, H, rho, k) is not None for H, rho in enclosing):
            fails.append("a sample enclosure has finite distortion")
    return fails


def check_subset(case):
    d, m, k, r, G = header(case)
    if d < 2 or k < 2 or r < 1:
        return ["needs d >= 2, k >= 2, r >= 1"]
    fails = []
    if not exact_typed_eq(G[0], G[1]) or any(x != 1 for x in G[0]):
        fails.append("rows 0 and 1 must be all ones")
    exists = need_int(field(case, "finite_subset_code_exists", case["case_id"]), "finite")
    if exists != int(r >= m):
        fails.append("claimed existence differs from r >= m")
    shared, per_row = best_subset(G, k, r, True), best_subset(G, k, r, False)
    if r < m and (shared is not None or per_row is not None):
        fails.append("some subset code has finite distortion below rank m")
    if r >= m and (shared != 1 or per_row != 1):
        fails.append("full-rank subset codes are not exact")
    return fails


def check_construction(case):
    d, m, k, r, G = header(case)
    label = case["case_id"]
    if k < 2:
        return ["needs k >= 2"]
    n = ceil_div(d, k)
    size = d - n
    fails = []
    if r != size:
        return ["rank is not d - ceil(d/k)"]
    H = matrix(field(case, "H", label), "H", d, size)
    rho = remainder(field(case, "rho", label), "rho", d)
    pivots = [need_int(p, "pivot") for p in field(case, "pivots", label)]
    queries = [vector(q, "query", d) for q in field(case, "queries", label)]
    taus = vector(field(case, "taus", label), "taus", n)
    basis = field(case, "sign_basis", label)
    if not isinstance(basis, list) or len(basis) != m or not all(isinstance(x, list) for x in basis):
        raise bad(f"{label}: sign_basis shape")
    rank = len(basis[0])
    if any(len(row) != rank or any(need_int(x, "sign") not in (1, -1) for x in row) for row in basis) or rank > size:
        raise bad(f"{label}: sign_basis entries")
    if len(pivots) != n or len(set(pivots)) != n or any(not 0 <= p < d for p in pivots) or len(queries) != n:
        return ["need n distinct pivot rows with queries"]
    rest = [i for i in range(d) if i not in pivots]
    if rank != echelon_rank([G[i] for i in rest]):
        fails.append("basis size differs from rank of G on the non-pivot rows")
    for i in rest:
        image = tuple(sum(G[i][c] * basis[c][j] for c in range(m)) for j in range(rank))
        if not exact_typed_eq(H[i][:rank], image) or any(x != 0 for x in H[i][rank:]):
            fails.append(f"row {i} of H is not G times the sign basis")
        if rho[i] != 0:
            fails.append("non-pivot row carries a remainder")
    chosen = []
    for i in rest:
        if echelon_rank([G[j] for j in chosen + [i]]) == len(chosen) + 1:
            chosen.append(i)
    if len(chosen) == rank and rank:
        scale = common_scale([x for i in chosen for x in G[i]])
        gi = [[scaled(x, scale) for x in G[i]] for i in chosen]
        images = [[dot(row, (1,) + tail) for row in gi] for tail in product((1, -1), repeat=m - 1)]
        largest = max(abs(bareiss([[pick[b][a] for b in range(rank)] for a in range(rank)]))
                      for pick in combinations(images, rank))
        mine = abs(bareiss([[scaled(H[i][j], scale) for j in range(rank)] for i in chosen]))
        if mine != largest or mine == 0:
            fails.append("sign basis is not a maximal-determinant basis")
    elif len(chosen) != rank:
        fails.append("basis rank mismatch")
    seen = set()
    elim = []
    for s, p in enumerate(pivots):
        u = queries[s]
        if p in seen:
            fails.append("pivot lies in an earlier query support")
        seen.update(i for i, x in enumerate(u) if x != 0)
        if sum(1 for x in u if x != 0) > k or u[p] != 1:
            fails.append("query is not k-sparse with a unit pivot entry")
        value = sum((abs(dot(col, u)) for col in cols_of(G, m)), Fraction(0))
        if value != taus[s] or taus[s] != min_slice(G, k, p):
            fails.append("tau is not the exact minimum")
        coeff = [-u[j] for j in rest]
        for t, q in enumerate(pivots[:s]):
            coeff = [a - u[q] * b for a, b in zip(coeff, elim[t])]
        elim.append(coeff)
        residual = [G[p][c] - sum((a * G[j][c] for a, j in zip(coeff, rest)), Fraction(0)) for c in range(m)]
        err = sum((abs(x) for x in residual), Fraction(0))
        if err > (1 << s) * taus[s]:
            fails.append("elimination error exceeds 2^(s-1) tau")
        if rho[p] != err:
            fails.append("pivot remainder is not the elimination error")
        if not exact_typed_eq(
                H[p], tuple(sum((a * H[j][col] for a, j in zip(coeff, rest)), Fraction(0)) for col in range(size))):
            fails.append("pivot row of H is not the same combination")
    if fails:
        return fails
    square = [list(H[i][:rank]) for i in chosen]
    for eps in product((1, -1), repeat=m):
        image = [dot(row, eps) for row in G]
        alpha = cramer(square, [image[i] for i in chosen]) if rank else []
        if alpha is None or any(abs(a) > 1 for a in alpha):
            fails.append("a sign vertex needs a coefficient outside [-1, 1]")
            break
        approx = [sum((H[i][j] * alpha[j] for j in range(rank)), Fraction(0)) for i in range(d)]
        if any(abs(image[i] - approx[i]) > rho[i] for i in range(d)):
            fails.append("a sign vertex leaves the enclosure")
            break
    if not encloses(G, H, rho):
        fails.append("enclosure fails on some query")
    kappa = distortion(G, H, rho, k)
    bound = need_int(field(case, "bound", label), "bound")
    if bound != size + (size + 1) * ((1 << n) - (1 << max(0, n - k))):
        fails.append("bound formula mismatch")
    if kappa is None or kappa != number(field(case, "kappa", label), "kappa"):
        fails.append("claimed distortion is not the exact distortion")
    elif not (kappa <= bound <= size + (size + 1) * ((1 << n) - 1)):
        fails.append("distortion exceeds the theorem bound")
    if label in SEPARATION_CASES:
        for key, shared in (("subset_kappa", True), ("coord_kappa", False)):
            best = best_subset(G, k, size, shared)
            if best is None or best != number(field(case, key, label), key) or best < SEPARATION_FLOOR:
                fails.append(f"{key} separation claim fails")
    return fails


def check_planar(case):
    d, m, k, r, G = header(case)
    label = case["case_id"]
    if (d, k, r) != (2, 2, 1):
        return ["planar case needs d = k = 2, r = 1"]
    H = matrix(field(case, "H", label), "H", 2, 1)
    rho = remainder(field(case, "rho", label), "rho", 2)
    zero = Fraction(0)
    norm = sum((abs(x) for x in G[0]), zero)
    fails = []
    if norm == 0:
        if not exact_typed_eq((H, rho), (((zero,), (sum((abs(x) for x in G[1]), zero),)), (zero, zero))):
            fails.append("trivial branch code mismatch")
        ceiling = 1
    else:
        ceiling = 2

        def f(t):
            return quotient(sum((abs(t * a + b) for a, b in zip(G[0], G[1])), zero), norm)

        points = sorted({quotient(-b, a) for a, b in zip(G[0], G[1]) if a != 0})
        floor = min(2 * f(t) - t for t in points)
        beta = number(field(case, "beta", label), "beta")
        if f(beta) - beta > floor:
            fails.append("beta is outside the up-ray")
        if beta != planar_threshold(G):
            fails.append("beta is not the least threshold")
        if any(abs(t - beta) + f(beta) > 2 * f(t) for t in points + [beta]):
            fails.append("threshold inequality fails at a breakpoint")
        if not exact_typed_eq((H, rho), (((norm,), (-norm * beta,)), (zero, norm * f(beta)))):
            fails.append("code is not the threshold code")
    if not encloses(G, H, rho):
        fails.append("enclosure fails")
    kappa = distortion(G, H, rho, 2)
    if kappa is None or kappa != number(field(case, "kappa", label), "kappa") or kappa > ceiling:
        fails.append("distortion claim fails")
    return fails


def diamond_grid_minimum_fresh():
    """Least max ratio over grid codes satisfying the two necessary enclosure conditions."""
    halves = [Fraction(a, 2) for a in range(-6, 7)]
    boxes = [Fraction(a, 2) for a in range(9)]
    best = None
    for h0, h1 in product(halves, halves):
        for r0, r1 in product(boxes, boxes):
            if abs(h0) + r0 < 2 or abs(h1) + r1 < 2:
                continue
            top = max(abs(h0 + h1), abs(h0 - h1)) + r0 + r1
            if top != abs(h0) + abs(h1) + r0 + r1:
                return None
            value = top * Fraction(1, 2)
            if best is None or value < best:
                best = value
    return best


diamond_grid_minimum = lru_cache(maxsize=None)(diamond_grid_minimum_fresh)


def check_diamond(case):
    d, m, k, r, G = header(case)
    label = case["case_id"]
    if (d, k, r) != (2, 2, 1) or m < 2:
        return ["diamond needs d = k = 2, r = 1, m >= 2"]
    fails = []
    pad = [0] * (m - 2)
    if not exact_typed_eq(G, fractions_of(([1, 1] + pad, [1, -1] + pad))):
        fails.append("G is not the padded diamond")
    H = matrix(field(case, "H", label), "H", 2, 1)
    rho = remainder(field(case, "rho", label), "rho", 2)
    lower = number(field(case, "lower_bound", label), "lower_bound")
    if lower != diamond_grid_minimum():
        fails.append("lower bound differs from the grid minimum")
    kappa = distortion(G, H, rho, 2)
    if not encloses(G, H, rho) or kappa != number(field(case, "kappa", label), "kappa") or kappa != lower:
        fails.append("attaining code fails")
    return fails


def check_helly(case):
    d, m, k, r, G = header(case)
    if k != d or r != 1:
        return ["Helly case needs k = d and r = 1"]
    label = case["case_id"]
    H = matrix(field(case, "H", label), "H", d, 1)
    rho = remainder(field(case, "rho", label), "rho", d)
    claimed = need_int(field(case, "contained", label), "contained")
    if claimed not in (0, 1):
        return ["malformed containment claim"]
    law, vertex, rays = helly_law(G, H, rho), vertex_contained(G, H, rho), encloses(G, H, rho)
    if not (law == vertex == rays):
        return ["pairwise law disagrees with direct containment"]
    return [] if int(law) == claimed else ["claimed containment is wrong"]


def octagonal_queries_fresh(d):
    out = []
    for i in range(d):
        out.append(tuple(1 if a == i else 0 for a in range(d)))
    for i, j in combinations(range(d), 2):
        for s in (1, -1):
            out.append(tuple(1 if a == i else s if a == j else 0 for a in range(d)))
    return tuple(out)


octagonal_queries = lru_cache(maxsize=None)(octagonal_queries_fresh)


def octagonal_ratio(columns_g, columns_h, rho, d, stop=None):
    """Worst ratio over octagonal queries, integers only. Early exit once >= stop."""
    top, low = 1, 1
    for u in octagonal_queries(d):
        num = int_sup(columns_h, u) + int_box(rho, u)
        den = int_sup(columns_g, u)
        if num * low > top * den:
            top, low = num, den
            if stop is not None and top * stop[1] >= stop[0] * low:
                return None
    return Fraction(top, low)


def jd_columns(d):
    return cols_of(tuple(tuple(0 if i == c else 1 for c in range(d)) for i in range(d)), d)


def jd_keep_ratio(d, keeps, stop=None):
    rows = tuple(tuple(1 if c in keeps[i] and c != i else 0 for c in range(d)) for i in range(d))
    rho = tuple(d - 1 - sum(row) for row in rows)
    return octagonal_ratio(jd_columns(d), cols_of(rows, d), rho, d, stop)


def jd_shared_optimum_fresh(d, r):
    best = None
    for size in range(r + 1):
        for chosen in combinations(range(d), size):
            value = jd_keep_ratio(d, [chosen] * d)
            if best is None or value < best:
                best = value
    return best


jd_shared_optimum = lru_cache(maxsize=None)(jd_shared_optimum_fresh)


def choose_one_each(options):
    out = [()]
    for row in options:
        out = [head + (item,) for head in out for item in row]
    return out


def jd_per_row_optimum_fresh(d, r):
    """Exhaustive over every keep-set per row. Identical rows are merged."""
    options = []
    for i in range(d):
        rows = set()
        for size in range(r + 1):
            for chosen in combinations(range(d), size):
                rows.add(tuple(c for c in chosen if c != i))
        options.append(sorted(rows))
    best = None
    for keeps in choose_one_each(options):
        stop = None if best is None else (best.numerator, best.denominator)
        value = jd_keep_ratio(d, keeps, stop)
        if value is not None and (best is None or value < best):
            best = value
    return best


jd_per_row_optimum = lru_cache(maxsize=None)(jd_per_row_optimum_fresh)


def check_jd(case):
    d, m, k, r, G = header(case)
    label = case["case_id"]
    if m != d or d < 3 or k != 2 or r != 1:
        return ["J_d - I_d needs m = d >= 3, k = 2 and r = 1"]
    fails = []
    if not exact_typed_eq(G, fractions_of([0 if i == c else 1 for c in range(d)] for i in range(d))):
        fails.append("G is not J - I")
    H = matrix(field(case, "H", label), "H", d, 1)
    rho = remainder(field(case, "rho", label), "rho", d)
    if any(row[0] != d - 2 for row in H) or any(x != 1 for x in rho):
        fails.append("rank-1 code is not ((d-2)1, 1)")
    if fails:
        return fails
    if not (helly_law(G, H, rho) and vertex_contained(G, H, rho)):
        fails.append("rank-1 containment fails")
    if d <= 5 and not encloses(G, H, rho):
        fails.append("rank-1 enclosure fails on a query")
    gi = jd_columns(d)
    hi = ((d - 2,) * d,)
    for u in octagonal_queries(d):
        if int_sup(hi, u) + int_box((1,) * d, u) != int_sup(gi, u):
            fails.append("rank-1 code is not exact on an octagonal query")
            break
    if number(field(case, "octagonal_kappa", label), "octagonal_kappa") != 1:
        fails.append("octagonal distortion claim is not 1")
    table = field(case, "table", label)
    if not isinstance(table, list) or not exact_typed_eq(
            [need_int(field(t, "r", label), "r") for t in table], list(range(1, d))):
        return fails + ["table must cover r = 1 .. d-1"]
    for row in table:
        rank = row["r"]
        coord_lower = need_int(field(row, "coord_lower", label), "coord_lower")
        sub_lower = need_int(field(row, "sub_lower", label), "sub_lower")
        keeps = field(row, "coord_keeps", label)
        chosen = field(row, "sub_set", label)
        sets = keeps + [chosen] if isinstance(keeps, list) and len(keeps) == d else None
        if sets is None or any(
            not isinstance(s, list) or len(set(s)) != len(s) or len(s) > rank
            or any(not 0 <= need_int(c, "col") < d for c in s) for s in sets
        ):
            fails.append(f"r={rank}: malformed keep-sets")
            continue
        if coord_lower != d - rank or jd_keep_ratio(d, keeps) != coord_lower:
            fails.append(f"r={rank}: per-row optimum claim is not attained at d - r")
        if sub_lower != (d - 1 if rank == 1 else d - rank + 1) or jd_keep_ratio(d, [chosen] * d) != sub_lower:
            fails.append(f"r={rank}: shared-subset value mismatch")
        if jd_shared_optimum(d, rank) != sub_lower:
            fails.append(f"r={rank}: exhaustive shared-subset optimum mismatch")
        if d <= 4 and jd_per_row_optimum(d, rank) != coord_lower:
            fails.append(f"r={rank}: exhaustive per-row optimum mismatch")
    return fails


def identity_findings(case):
    """The case must be the one its id names, and its code must respect the declared rank."""
    label = case["case_id"]
    known = {ident: shape for shapes in CASE_SHAPES.values() for ident, shape in shapes.items()}
    if label not in known:
        return ["this case id is not in the registry"]
    dims = [need_int(field(case, key, label), f"{label}.{key}") for key in ("d", "m", "k", "r")]
    if not exact_typed_eq([field(case, "type", label)] + dims, list(known[label])):
        return ["type or dimensions are not the ones registered for this case id"]
    if not exact_typed_eq(field(case, "slice_id", label), next(s for s in SLICE_IDS if label in CASE_SHAPES[s])):
        return ["the case is filed under another slice"]
    if "H" in case:
        H = matrix(case["H"], f"{label}.H", dims[0])
        if width_of(H) > dims[3] or echelon_rank(H) > dims[3]:
            return ["H has more columns or a larger rank than r"]
    return []


CHECKERS = {
    "obstruction": (check_obstruction, "OBSTRUCTION"),
    "tri": (check_tri, "TRI_DICHOTOMY"),
    "subset_obstruction": (check_subset, "SUBSET_OBSTRUCTION"),
    "construction": (check_construction, "UNIFORM_CONSTRUCTION"),
    "planar": (check_planar, "PLANAR_CONSTANT"),
    "diamond": (check_diamond, "DIAMOND_LOWER"),
    "helly": (check_helly, "HELLY_IFF"),
    "jd": (check_jd, "JD_SEPARATION"),
}


def check_case_text_fresh(text):
    case = parse_json(text.encode("utf-8"))
    kind = field(case, "type", str(field(case, "case_id", "case")))
    entry = CHECKERS.get(kind) if type(kind) is str else None
    if entry is None:
        raise bad("unknown case type")
    try:
        return tuple(entry[0](case))
    except VerifyError:
        raise
    except (KeyError, TypeError, ValueError, IndexError, AttributeError, ZeroDivisionError) as exc:
        raise bad(f"{case.get('case_id')}: {type(exc).__name__}") from None


check_case_text = lru_cache(maxsize=None)(check_case_text_fresh)


def check_case(case):
    return check_case_text(json.dumps(case, sort_keys=True))


# ---------------------------------------------------------------------------
# Decoys, equivariance, controls, fixtures
# ---------------------------------------------------------------------------

def walk(obj, path):
    if type(path) is not list or not path or any(type(key).__name__ not in ("str", "int") for key in path):
        raise bad("path must be a non-empty list of strings and integers")
    for key in path[:-1]:
        obj = obj[key]
    return obj, path[-1]


def shift_value(case, path, delta):
    clone = parse_json(json.dumps(case).encode("utf-8"))
    parent, key = walk(clone, path)
    old = parent[key]
    new = number(old, "decoy target") + delta
    if type(old) is int:
        if new.denominator != 1:
            raise bad("integer field shifted to a fraction")
        parent[key] = new.numerator
    else:
        parent[key] = frac_text(new)
    return clone


def evaluate_decoys(shifts, by_id, passing, errors):
    if not isinstance(shifts, list):
        raise bad("decoy_cases must be a list")
    ids, pairs, survivors, scored = set(), set(), 0, 0
    for dc in shifts:
        label = str(field(dc, "decoy_id", "decoy"))
        kind, target = field(dc, "kind", label), field(dc, "target_case_id", label)
        silent = None
        if label in ids or (kind, target) in pairs or label not in DECOYS:
            silent = "duplicate or unexpected decoy"
        elif not exact_typed_eq([kind, target, field(dc, "path", label)],
                                [DECOYS[label][0], DECOYS[label][1], list(DECOYS[label][2])]):
            silent = "kind, target or path is not the one pinned for this decoy"
        elif not exact_typed_eq([field(dc, "shift", label), field(dc, "inverse_shift", label)], list(DECOYS[label][4:])):
            silent = "shift or inverse shift is not the exact one pinned for this decoy"
        ids.add(label)
        pairs.add((kind, target))
        if silent is None and target not in by_id:
            silent = "unknown target"
        if silent is None:
            try:
                delta = number(field(dc, "shift", label), "shift")
                inverse = number(field(dc, "inverse_shift", label), "inverse_shift")
                if delta == 0 or inverse != -delta:
                    silent = "shift is zero or not inverted exactly"
                elif target in passing:
                    moved = shift_value(by_id[target], dc["path"], delta)
                    back = shift_value(moved, dc["path"], inverse)
                    if (exact_typed_eq(moved, by_id[target]) or not exact_typed_eq(back, by_id[target])
                            or check_case(back)):
                        silent = "inverse shift does not recover the case"
                    else:
                        scored += 1
                        findings = check_case(moved)
                        if not findings:
                            survivors += 1
                        elif DECOYS[label][3] not in findings:
                            silent = "the case fails, but not on the property this decoy names"
            except (VerifyError, KeyError, IndexError, TypeError):
                silent = "shift cannot be evaluated"
        if silent is not None:
            errors.append(("DECOY_SILENCE", f"{label}: {silent}"))
    if ids != set(DECOYS) or len(shifts) != len(DECOYS):
        errors.append(("DECOY_SILENCE", "decoy set is not the required twelve"))
    return Fraction(survivors, scored) if scored else Fraction(0)


def coded_form(case):
    """(G, H, rho, k) of a base case, parsed afresh."""
    G = matrix(case["G"], "G")
    H = matrix(case["H"], "H", len(G))
    rho = remainder(case["rho"], "rho", len(G))
    k = 2 if case["type"] == "jd" else case["k"]
    return G, H, rho, k


def planar_threshold(G):
    zero = Fraction(0)
    norm = sum((abs(x) for x in G[0]), zero)

    def drop(t):
        return quotient(sum((abs(t * a + b) for a, b in zip(G[0], G[1])), zero), norm) - t

    points = sorted({quotient(-b, a) for a, b in zip(G[0], G[1]) if a != 0})
    floor = min(2 * (drop(t) + t) - t for t in points)
    if drop(points[0]) <= floor:
        return points[0] - (floor - drop(points[0])) * Fraction(1, 2)
    for lo, hi in zip(points, points[1:]):
        if drop(hi) <= floor:
            return lo + quotient((drop(lo) - floor) * (hi - lo), drop(lo) - drop(hi))
    return None


def basis_determinant(case, G, H):
    rest = [i for i in range(case["d"]) if i not in case["pivots"]]
    chosen = []
    for i in rest:
        if echelon_rank([G[j] for j in chosen + [i]]) == len(chosen) + 1:
            chosen.append(i)
    size = len(chosen)
    scale = common_scale([x for i in chosen for x in H[i]])
    power = 1
    for _ in range(size):
        power *= scale
    return Fraction(abs(bareiss([[scaled(H[i][j], scale) for j in range(size)] for i in chosen])), power)


def check_equivariant_row(arm, case, row):
    G, H, rho, k = coded_form(case)
    d, m = len(G), len(G[0])
    fails = []
    if arm == "column_sign_flip_and_perm":
        perm = [need_int(x, "perm") for x in field(row, "column_perm", arm)]
        signs = [need_int(x, "sign") for x in field(row, "column_signs", arm)]
        if not exact_typed_eq(sorted(perm), list(range(m))) or len(signs) != m or any(s not in (1, -1) for s in signs):
            return ["malformed column transform"]
        G2 = tuple(tuple(signs[c] * line[perm[c]] for c in range(m)) for line in G)
        H2, rho2 = H, rho
    elif arm == "row_signed_permutation":
        perm = [need_int(x, "perm") for x in field(row, "row_perm", arm)]
        signs = [need_int(x, "sign") for x in field(row, "row_signs", arm)]
        if not exact_typed_eq(sorted(perm), list(range(d))) or len(signs) != d or any(s not in (1, -1) for s in signs):
            return ["malformed row transform"]
        G2 = tuple(tuple(signs[i] * x for x in G[perm[i]]) for i in range(d))
        H2 = tuple(tuple(signs[i] * x for x in H[perm[i]]) for i in range(d))
        rho2 = tuple(rho[perm[i]] for i in range(d))
    else:
        if need_int(field(row, "factor", arm), "factor") != 64:
            return ["homothety factor must be 64"]
        G2 = tuple(tuple(64 * x for x in line) for line in G)
        H2 = tuple(tuple(64 * x for x in line) for line in H)
        rho2 = tuple(64 * x for x in rho)
    given = (matrix(field(row, "G", arm), "G", d, m), matrix(field(row, "H", arm), "H", d, len(H[0])),
             remainder(field(row, "rho", arm), "rho", d))
    if not exact_typed_eq(given, (G2, H2, rho2)):
        fails.append("row is not the transform of its base case")
    if exact_typed_eq(given, (G, H, rho)):
        fails.append("row is an untransformed copy")
    if fails:
        return fails
    if encloses(G2, H2, rho2) != encloses(G, H, rho):
        fails.append("containment verdict changed")
    if distortion(G2, H2, rho2, k) != distortion(G, H, rho, k):
        fails.append("distortion changed")
    support = kernel_support(G, k)
    support2 = kernel_support(G2, k)
    if arm == "row_signed_permutation":
        if not exact_typed_eq(support2, tuple(sorted(i for i in range(d) if perm[i] in support))):
            fails.append("kernel support did not permute with the rows")
    elif not exact_typed_eq(support2, support):
        fails.append("kernel support changed")
    if arm == "rational_homothety_x64":
        _, gcols, _, _, scale = integer_form(G, (), ())
        _, gcols2, _, _, scale2 = integer_form(G2, (), ())
        for u in cell_rays(gcols, d, d):
            if Fraction(int_sup(gcols2, u), scale2) != 64 * Fraction(int_sup(gcols, u), scale):
                fails.append("support values did not scale by 64")
                break
    if arm == "column_sign_flip_and_perm":
        if case["type"] == "construction":
            basis = case["sign_basis"]
            moved = tuple(tuple(signs[c] * basis[perm[c]][j] for j in range(len(basis[0]))) for c in range(m))
            for i in range(d):
                if i in case["pivots"]:
                    continue
                image = tuple(sum(G2[i][c] * moved[c][j] for c in range(m)) for j in range(len(basis[0])))
                if not exact_typed_eq(image, H2[i][:len(basis[0])]):
                    fails.append("maximal-determinant basis did not follow the columns")
            if basis_determinant(case, G2, H2) != basis_determinant(case, G, H):
                fails.append("basis determinant changed")
        if case["type"] == "planar" and planar_threshold(G2) != planar_threshold(G):
            fails.append("planar threshold changed")
    return fails


def evaluate_equivariance(arms, by_id, passing, errors):
    if not isinstance(arms, dict) or not set(arms) <= set(EQUIV_IDS):
        raise bad("unknown equivariance arm")
    scores = {}
    for arm, required in EQUIV_IDS.items():
        if arm not in arms:
            continue
        rows = arms[arm]
        if not isinstance(rows, list):
            raise bad("equivariance arm must be a list")
        seen = [field(row, "base_case_id", arm) for row in rows]
        good = 0
        if not exact_typed_eq(sorted(seen), sorted(required)):
            errors.append(("EQUIVARIANCE", f"{arm}: coverage is not the required set of base cases"))
        for row in rows:
            base = row["base_case_id"]
            if base not in required:
                continue
            if base not in passing:
                # The failed base case is already an error, so the run cannot pass. It is
                # not counted twice here, which keeps every fault tied to one error kind.
                good += 1
                continue
            try:
                problems = check_equivariant_row(arm, by_id[base], row)
            except VerifyError:
                problems = ["row cannot be parsed"]
            if not problems:
                good += 1
        covered = len(set(seen) & set(required))
        exact = exact_typed_eq(sorted(seen), sorted(required))
        scores[arm] = Fraction(min(good, covered), len(required)) if exact else Fraction(0)
    return scores


def check_control(control):
    label = field(control, "control_id", "control")
    d, k, m, r = (need_int(field(control, key, label), f"{label}.{key}") for key in ("d", "k", "m", "r"))
    if type(label) is not str or not exact_typed_eq((d, k, m, r), CONTROL_SHAPES.get(label)):
        return False
    G = matrix(field(control, "G", label), "G", d, m)
    if label == "ctrl_obstruction_rank_two":
        union = kernel_support(G, k)
        rank = echelon_rank([G[i] for i in union])
        return rank == 2 == need_int(field(control, "rank_on_kernel_rows", label), "rank")
    H = matrix(field(control, "H", label), "H", d, r)
    rho = remainder(field(control, "rho", label), "rho", d)
    kappa = number(field(control, "kappa", label), "kappa")
    if not encloses(G, H, rho):
        return False
    if label == "ctrl_diamond_exact_two":
        return (exact_typed_eq(G, fractions_of(((1, 1), (1, -1))))
                and distortion(G, H, rho, k) == kappa == 2)
    if label == "ctrl_identical_rows_exact_one":
        return (exact_typed_eq(G, fractions_of([[1] * 3] * 2))
                and distortion(G, H, rho, k) == kappa == 1)
    if label == "ctrl_jd3_octagonal_one":
        if kappa != 1:
            return False
        if not exact_typed_eq(G, fractions_of([int(i != c) for c in range(3)] for i in range(3))):
            return False
        _, gcols, hcols, ri, _ = integer_form(G, H, rho)
        return octagonal_ratio(gcols, hcols, ri, 3) == 1 and all(
            int_sup(hcols, u) + int_box(ri, u) == int_sup(gcols, u) for u in octagonal_queries(3))
    return False


def zonotope_area(generators):
    return 4 * sum((abs(a[0] * b[1] - a[1] * b[0]) for a, b in combinations(generators, 2)), Fraction(0))


def check_slot(fixture_id, witness, slot):
    """True when the witness really supports the claim named by the slot."""
    G = matrix(field(witness, "G", fixture_id), "G")
    d, m = len(G), len(G[0])
    H = matrix(field(witness, "H", fixture_id), "H", d, 1)
    rho = remainder(field(witness, "rho", fixture_id), "rho", d)
    if fixture_id == "REENC_VS_SUBSET_SCOPE":
        k = need_int(field(witness, "k", fixture_id), "k")
        if k != 2 or d < 2:
            raise bad("this fixture is about two-sparse queries")
        if slot == "reencoding_exists_at_rank_one":
            return encloses(G, H, rho) and distortion(G, H, rho, k) is not None
        if slot == "shared_subset_exists_at_rank_one":
            return best_subset(G, k, 1, True) is not None
    if fixture_id == "SPARSE_VS_FULL_SCOPE":
        # Both slot names fix the sparsity, so the witness may not choose it.
        if need_int(field(witness, "k", fixture_id), "k") != 2:
            raise bad("this fixture needs k = 2")
        # Below d = 3 the two slots would ask the same question.
        if d < 3:
            raise bad("this fixture needs d >= 3")
        if slot == "two_sparse_distortion_one":
            return encloses(G, H, rho) and distortion(G, H, rho, 2) == 1
        if slot == "all_query_distortion_one":
            return encloses(G, H, rho) and distortion(G, H, rho, d) == 1
    if fixture_id == "PLANAR_SUPPORT_VS_AREA_SCOPE":
        claimed = number(field(witness, "kappa", fixture_id), "kappa")
        if d != 2:
            raise bad("this fixture needs d = 2")
        area = zonotope_area(cols_of(G, m))
        # A segment has no area ratio, so it cannot tell the two slots apart.
        if area <= 0:
            raise bad("this fixture needs a positive input area")
        if not encloses(G, H, rho):
            return False
        if slot == "planar_support_distortion":
            return distortion(G, H, rho, 2) == claimed
        if slot != "planar_area_ratio":
            return False
        zero = Fraction(0)
        code = [(H[0][0], H[1][0]), (rho[0], zero), (zero, rho[1])]
        return quotient(zonotope_area(code), area) == claimed
    if fixture_id == "RANK1_HELLY_VS_GENERAL_SCOPE":
        if d < 2:
            raise bad("this fixture needs a rank-one witness with d >= 2")
        other = field(witness, "refuter", fixture_id)
        G2 = matrix(field(other, "G", fixture_id), "G")
        H2 = matrix(field(other, "H", fixture_id), "H", len(G2))
        rho2 = remainder(field(other, "rho", fixture_id), "refuter.rho", len(G2))
        _, gcols, hcols, ri, _ = integer_form(G2, H2, rho2)
        pairwise = all(int_sup(gcols, u) <= int_sup(hcols, u) + int_box(ri, u)
                       for u in cell_rays(gcols + hcols, len(G2), 2))
        refutes = pairwise and not encloses(G2, H2, rho2) and echelon_rank(H2) >= 2
        if slot == "pairwise_test_decides_rank_one":
            return helly_law(G, H, rho) and encloses(G, H, rho) and vertex_contained(G, H, rho)
        if slot == "pairwise_test_decides_every_rank":
            return not refutes
    return False


def evaluate_fixtures(slots, errors):
    if not isinstance(slots, list):
        raise bad("fixtures must be a list")
    ids = [field(s, "fixture_id", "fixture") for s in slots]
    if not exact_typed_eq(ids, list(FIXTURE_SLOTS)):
        raise bad("fixtures must be the four required ids in order")
    good = 0
    for item in slots:
        name = item["fixture_id"]
        own, stronger = FIXTURE_SLOTS[name]
        claimed = field(item, "valid_claim_slot", name)
        forbidden = field(item, "stronger_forbidden_slot", name)
        witness = field(item, "witness", name)
        reason = f"witness does not fit slot {claimed} and only that"
        try:
            ok = (claimed in (own, stronger) and check_slot(name, witness, claimed)
                  and claimed == own and forbidden == stronger and not check_slot(name, witness, forbidden))
        except VerifyError as exc:
            ok, reason = False, exc.message
        except (KeyError, TypeError, ValueError, IndexError, ZeroDivisionError):
            ok = False
        if ok:
            good += 1
        else:
            errors.append((name, reason))
    return good


# ---------------------------------------------------------------------------
# Tree, source and document checks
# ---------------------------------------------------------------------------

def tree_files(root):
    """All non-directory paths relative to root, symlinks included, not followed."""
    out = []
    stack = [root]
    while stack:
        here = stack.pop()
        for p in here.iterdir():
            if p.is_symlink():
                out.append((p.relative_to(root).as_posix(), "link"))
            elif p.is_dir():
                if p.name in FORBIDDEN_DIRS:
                    out.append((p.relative_to(root).as_posix(), "forbidden_dir"))
                else:
                    stack.append(p)
            else:
                out.append((p.relative_to(root).as_posix(), "file"))
    return sorted(out)


def tree_dirs(root):
    """All real directories below root, relative, hidden and empty ones included."""
    out = []
    stack = [root]
    while stack:
        for p in stack.pop().iterdir():
            if p.is_dir() and not p.is_symlink():
                out.append(p.relative_to(root).as_posix())
                stack.append(p)
    return sorted(out)


def check_tree(root, errors):
    for rel in tree_dirs(root):
        if rel not in STUDY_DIRS:
            errors.append(("HYGIENE", f"unexpected directory: {rel}"))
    for rel, kind in tree_files(root):
        if kind != "file":
            errors.append(("HYGIENE", f"{kind}: {rel}"))
            continue
        if rel not in STUDY_FILES and not rel.startswith(("lean/", "vendor/")):
            errors.append(("HYGIENE", f"unexpected file: {rel}"))
        if rel.endswith(FORBIDDEN_SUFFIXES):
            errors.append(("HYGIENE", f"forbidden file type: {rel}"))
        if rel != "TASK_SPEC.md":
            data = root.joinpath(rel).read_bytes()
            if any(leak in data for leak in HOST_LEAKS):
                errors.append(("HYGIENE", f"host path in {rel}"))


# The numeric hygiene check is a closed world. Every import, syntax node, attribute, free name and
# module member must be on a list below, for each of the two files separately. Anything else is refused.
# An import is (module, symbol, alias), with "" for a part that is absent.
GENERATOR_IMPORTS = frozenset({
    ("__future__", "annotations", ""), ("argparse", "", ""), ("fractions", "Fraction", ""),
    ("itertools", "combinations", ""), ("itertools", "product", ""), ("json", "", ""), ("pathlib", "Path", ""),
})
VERIFIER_IMPORTS = GENERATOR_IMPORTS | {
    ("ast", "", ""), ("functools", "lru_cache", ""), ("hashlib", "", ""), ("re", "", ""), ("shutil", "", ""),
    ("sys", "", ""), ("tempfile", "", ""), ("counterfactual_harness", "", "harness"),
    ("counterfactual_harness.selftest", "run_self_test", ""),
}
GENERATOR_NODES = frozenset({
    "Add", "And", "Assign", "Attribute", "AugAssign", "BinOp", "BoolOp", "Break", "Call", "Compare",
    "Constant", "Continue", "Dict", "DictComp", "Eq", "Expr", "FloorDiv", "For", "FormattedValue",
    "FunctionDef", "GeneratorExp", "Gt", "GtE", "If", "IfExp", "Import", "ImportFrom", "In", "Is", "IsNot",
    "JoinedStr", "LShift", "List", "ListComp", "Load", "Lt", "LtE", "Module", "Mult", "Name", "Not", "NotEq",
    "NotIn", "Or", "Raise", "Return", "SetComp", "Slice", "Store", "Sub", "Subscript", "Tuple", "USub",
    "UnaryOp", "Yield", "alias", "arg", "arguments", "comprehension", "keyword",
})
VERIFIER_NODES = (GENERATOR_NODES - {"Yield"}) | {
    "BitAnd", "BitOr", "ClassDef", "ExceptHandler", "Lambda", "Set", "Try", "While", "With", "withitem",
}
GENERATOR_ATTRS = frozenset({
    "ArgumentParser", "add", "add_argument", "append", "denominator", "dumps", "items", "joinpath", "loads",
    "numerator", "out", "parent", "parse_args", "read_text", "resolve", "update", "values", "write_text",
})
VERIFIER_ATTRS = (GENERATOR_ATTRS - {"out"}) | {
    "Assign", "Attribute", "Call", "Compare", "Constant", "For", "FunctionDef", "Load", "Name", "Raise",
    "Subscript", "TemporaryDirectory", "__name__", "alias", "annotation", "arg", "args", "as_posix", "asname",
    "attr", "body", "check_upstream_harness", "compile", "comprehension", "conversion", "copytree", "count",
    "ctx", "decode", "decorator_list", "defaults", "dump", "encode", "end", "endswith", "exc", "expr",
    "extend", "fault_test", "find", "findall", "format_spec", "fullmatch", "func", "generators", "get",
    "grade_verdict", "group", "hexdigest", "id", "ignore_patterns", "index", "insert", "is_dir", "is_file",
    "is_symlink", "isalnum", "iter", "iter_child_nodes", "iter_fields", "iterdir", "join", "keys", "keyword",
    "keywords", "kind", "kw_defaults", "kwarg", "kwonlyargs", "level", "lineno", "lower", "lstrip", "match",
    "message", "mkdir", "module", "name", "names", "ops", "out_json", "parse", "partition", "path", "pop",
    "posonlyargs", "read_bytes", "relative_to", "remove", "removeprefix", "replace", "returns", "root",
    "rstrip", "search", "setdefault", "sha256", "split", "start", "startswith", "stdout", "stmt", "strip",
    "sub", "subn", "symlink_to", "target", "targets", "type_params", "unlink", "unparse", "value", "vararg",
    "walk", "write", "write_bytes",
}
# Builtins that code may use without binding the name itself.
GENERATOR_BUILTINS = frozenset({
    "ValueError", "abs", "all", "enumerate", "int", "len", "list", "max", "min", "next", "print", "range",
    "set", "sorted", "str", "sum", "tuple", "type", "zip",
})
VERIFIER_BUILTINS = (GENERATOR_BUILTINS - {"print"}) | {
    "AttributeError", "Exception", "IndexError", "KeyError", "OSError", "RecursionError", "RuntimeError",
    "StopIteration", "SyntaxError", "SystemExit", "TypeError", "UnicodeDecodeError", "ZeroDivisionError",
    "any", "bool", "dict", "frozenset", "id", "isinstance",
}
# (imports, syntax nodes, attributes, builtins) by file.
SCAN_POLICIES = {
    GENERATOR_NAME: (GENERATOR_IMPORTS, GENERATOR_NODES, GENERATOR_ATTRS, GENERATOR_BUILTINS),
    VERIFIER_NAME: (VERIFIER_IMPORTS, VERIFIER_NODES, VERIFIER_ATTRS, VERIFIER_BUILTINS),
}
# A module name may only appear as `module.attribute` with one of these attributes.
MODULE_ATTRS = {
    "argparse": {"ArgumentParser"},
    "ast": {"Assign", "Attribute", "Call", "Compare", "Constant", "For", "FunctionDef", "Load", "Name",
            "Raise", "Subscript", "alias", "arg", "comprehension", "dump", "expr", "iter_child_nodes",
            "iter_fields", "keyword", "parse", "stmt", "unparse", "walk"},
    "harness": {"grade_verdict"},
    "hashlib": {"sha256"},
    "json": {"dumps", "loads"},
    "re": {"compile", "findall", "fullmatch", "match", "search", "sub"},
    "shutil": {"copytree", "ignore_patterns"},
    "sys": {"path", "stdout"},
    "tempfile": {"TemporaryDirectory"},
}
# An imported symbol may only be called. The single exception is `type=Path` in an argument parser.
IMPORTED_SYMBOLS = frozenset({
    "Fraction", "Path", "annotations", "combinations", "lru_cache", "product", "run_self_test",
})
MODULE_DUNDERS = frozenset({"__doc__", "__file__", "__name__"})
# Refused in every position, bound or not, so that no shadowing trick can bring one of them back.
UNSAFE_BUILTINS = frozenset({
    "Ellipsis", "NotImplemented", "aiter", "anext", "ascii", "bin", "breakpoint", "bytearray", "bytes",
    "callable", "chr", "classmethod", "compile", "complex", "copyright", "credits", "delattr", "dir", "divmod",
    "eval", "exec", "exit", "filter", "float", "format", "getattr", "globals", "hasattr", "hash", "help",
    "hex", "input", "issubclass", "iter", "license", "locals", "map", "memoryview", "object", "oct", "open",
    "ord", "pow", "property", "quit", "repr", "reversed", "round", "setattr", "slice", "staticmethod", "super",
    "vars",
})
# Methods that change their object. On an attribute they could edit a syntax tree in place.
MUTATORS = frozenset({
    "add", "append", "clear", "extend", "insert", "pop", "remove", "reverse", "setdefault", "sort", "update",
})
# parse_float sees literals like 0.5 and parse_constant sees NaN and Infinity. Every read needs both.
JSON_HOOKS = frozenset({"parse_float", "parse_constant"})
# Parsed source holds the values of its literals. Only these two functions may parse, each exactly once
# and with exactly these two statements next to each other.
SOURCE_READERS = frozenset({"scan_python", "helper_digest"})
READ_STATEMENT = "src = path.read_text(encoding='utf-8')"
PARSE_STATEMENT = "tree = ast.parse(src)"
# The only class of the study, as ast.unparse prints it.
ERROR_CLASS = (
    "class VerifyError(ValueError):\n\n    def __init__(self, kind, message):\n"
    "        self.kind = kind\n        self.message = message"
)
# The functions that may receive a syntax tree. None of them returns it or changes it.
TREE_USERS = frozenset({
    "ast.walk", "attribute_refused", "free_names", "guard_is_sound", "module_names", "node_refused", "parse_is_locked",
})
PERCENT_SIGN = 37


def guard_is_sound(tree):
    """no_float is one plain top-level function whose whole body is a raise, and no other
    binding, attribute, import, parameter or declaration in the file uses that name."""
    defs = [node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == "no_float"]
    if len(defs) != 1:
        return False
    guard = defs[0]
    spec = guard.args
    plain = (len(spec.args) == 1 and not spec.posonlyargs and not spec.kwonlyargs and not spec.defaults
             and spec.vararg is None and spec.kwarg is None and not guard.decorator_list)
    if not plain or len(guard.body) != 1 or not isinstance(guard.body[0], ast.Raise) or guard.body[0].exc is None:
        return False
    # A yield would turn the function into a generator, and calling it would no longer raise.
    if any(type(node).__name__ in ("Yield", "YieldFrom", "Await") for node in ast.walk(guard)):
        return False
    for node in ast.walk(tree):
        if node is guard or isinstance(node, ast.Constant):
            continue
        if isinstance(node, ast.Name) and isinstance(node.ctx, ast.Load):
            continue
        for _, value in ast.iter_fields(node):
            if "no_float" in [x for x in (value if isinstance(value, list) else [value]) if isinstance(x, str)]:
                return False
    return True


def json_call_is_exact(node, guarded):
    """One positional argument, no unpacking, no unknown keyword, both hooks on a sound no_float."""
    if len(node.args) != 1 or type(node.args[0]).__name__ == "Starred":
        return False
    if not {kw.arg for kw in node.keywords} <= JSON_HOOKS | {"object_pairs_hook"}:
        return False
    hooks = {kw.arg for kw in node.keywords if isinstance(kw.value, ast.Name) and kw.value.id == "no_float"}
    return guarded and JSON_HOOKS <= hooks


def bound_names(body, params=None):
    """Names bound in one function scope. Nested functions, lambdas, classes and comprehensions keep
    their own names. Python makes every name bound anywhere in a function local to all of it."""
    names = set()
    if params is not None:
        names.update(a.arg for a in params.posonlyargs + params.args + params.kwonlyargs)
    stack = list(body)
    while stack:
        node = stack.pop()
        kind = type(node).__name__
        if kind == "Name" and type(node.ctx).__name__ == "Store":
            names.add(node.id)
        elif kind in ("FunctionDef", "ClassDef"):
            names.add(node.name)
        elif kind in ("Import", "ImportFrom"):
            names.update((a.asname or a.name).split(".")[0] for a in node.names)
        elif kind == "ExceptHandler" and node.name:
            names.add(node.name)
        if kind not in ("FunctionDef", "ClassDef", "Lambda", "ListComp", "SetComp", "DictComp", "GeneratorExp"):
            stack.extend(ast.iter_child_nodes(node))
    return names


def module_names(tree):
    """Names bound by plain statements at the top of the module. A binding inside `if`, `for` or `try`
    may never run, and then the name would still mean the builtin."""
    plain = [node for node in tree.body
             if type(node).__name__ in ("Assign", "FunctionDef", "ClassDef", "Import", "ImportFrom")]
    return bound_names(plain)


def free_names(node, scopes):
    """Every name that is read but bound in no enclosing scope, with its line."""
    kind = type(node).__name__
    if kind == "Name":
        known = type(node.ctx).__name__ != "Load" or any(node.id in names for names in scopes)
        return [] if known else [(node.id, node.lineno)]
    if kind in ("FunctionDef", "Lambda"):
        spec = node.args
        outer = spec.defaults + [x for x in spec.kw_defaults if x is not None]
        body = node.body if isinstance(node.body, list) else [node.body]
        inner = scopes + [bound_names(body, spec)]
        return ([hit for x in outer for hit in free_names(x, scopes)]
                + [hit for x in body for hit in free_names(x, inner)])
    if kind in ("ListComp", "SetComp", "DictComp", "GeneratorExp"):
        inner = scopes + [bound_names([g.target for g in node.generators])]
        first = node.generators[0].iter
        out = free_names(first, scopes)
        for part in ast.iter_child_nodes(node):
            if type(part).__name__ == "comprehension":
                pieces = [x for x in ast.iter_child_nodes(part) if x is not first]
            else:
                pieces = [part]
            out.extend(hit for x in pieces for hit in free_names(x, inner))
        return out
    # The names of a class body are not visible in its methods, and a missing one falls through to the
    # builtins. They are therefore not counted as bound.
    return [hit for x in ast.iter_child_nodes(node) for hit in free_names(x, scopes)]


def parse_is_locked(node, tree, parents):
    """`ast.parse` stands in the fixed pair of statements of one reader, and the reader binds each of
    `src`, `tree` and `path` exactly once."""
    call = parents[id(node)]
    statement = parents.get(id(call))
    reader = parents.get(id(statement))
    if (type(statement).__name__ != "Assign" or ast.unparse(statement) != PARSE_STATEMENT
            or type(reader).__name__ != "FunctionDef" or reader.name not in SOURCE_READERS):
        return False
    if [top.name for top in tree.body if isinstance(top, ast.FunctionDef)].count(reader.name) != 1:
        return False
    place = [i for i, x in enumerate(reader.body) if x is statement]
    if parents[id(reader)] is not tree or not place or place[0] == 0:
        return False
    if ast.unparse(reader.body[place[0] - 1]) != READ_STATEMENT:
        return False
    bound = [x.id for x in ast.walk(reader) if isinstance(x, ast.Name) and type(x.ctx).__name__ == "Store"]
    bound += [x.arg for x in ast.walk(reader) if isinstance(x, ast.arg)]
    calls = [x for x in ast.walk(reader) if isinstance(x, ast.Attribute) and x.attr == "parse"]
    return len(calls) == 1 and all(bound.count(name) == 1 for name in ("src", "tree", "path"))


def name_refused(node, parents):
    """Modules, imported symbols, `type`, `tree` and dunder names are allowed in fixed positions only."""
    up = parents.get(id(node))
    load = type(node.ctx).__name__ == "Load"
    called = isinstance(up, ast.Call) and up.func is node
    if node.id in UNSAFE_BUILTINS:
        return True
    if node.id in MODULE_ATTRS:
        return not (load and isinstance(up, ast.Attribute))
    if node.id in IMPORTED_SYMBOLS:
        return not (load and (called or node.id == "Path" and isinstance(up, ast.keyword) and up.arg == "type"))
    if node.id.startswith("__"):
        return not load or node.id not in MODULE_DUNDERS
    if node.id == "type":
        if not (load and called) or len(up.args) != 1 or up.keywords:
            return True
        if any(isinstance(x, ast.Name) and x.id == "type" for x in ast.walk(up.args[0])):
            return True
        top = parents.get(id(up))
        if isinstance(top, ast.Compare):
            return any(type(op).__name__ not in ("Is", "IsNot") for op in top.ops)
        return not (isinstance(top, ast.Attribute) and top.attr == "__name__")
    if not load and node.id in VERIFIER_BUILTINS | GENERATOR_BUILTINS:
        return True
    if node.id == "tree" and load:
        # The tree may be read through .body or handed to a function, never stored under another name.
        return not (isinstance(up, ast.Attribute) and up.attr == "body"
                    or isinstance(up, ast.Call) and up.func is not node and ast.unparse(up.func) in TREE_USERS
                    or isinstance(up, ast.Compare) and all(type(op).__name__ in ("Is", "IsNot") for op in up.ops))
    return False


def attribute_refused(node, tree, parents, allowed):
    up = parents.get(id(node))
    base = node.value.id if isinstance(node.value, ast.Name) else ""
    called = isinstance(up, ast.Call) and up.func is node
    if node.attr not in allowed or base in MODULE_ATTRS and node.attr not in MODULE_ATTRS[base]:
        return True
    if type(node.ctx).__name__ != "Load":
        # Only VerifyError.__init__ sets attributes, and its whole text is pinned.
        return base != "self" or type(parents.get(id(parents.get(id(up))))).__name__ != "ClassDef"
    if node.attr == "__name__":
        return not (isinstance(node.value, ast.Call) and isinstance(node.value.func, ast.Name)
                    and node.value.func.id == "type")
    if node.attr == "loads":
        return base != "json" or not called
    if node.attr == "parse":
        return base != "ast" or not called or not parse_is_locked(node, tree, parents)
    if node.attr == "body":
        # Read only. No method call on it, no plain second name for it, and for `tree` a loop or a count.
        if isinstance(up, ast.Subscript):
            return type(up.ctx).__name__ != "Load"
        if base == "tree":
            return not (isinstance(up, (ast.For, ast.comprehension)) and up.iter is node
                        or isinstance(up, ast.Call) and ast.unparse(up.func) in ("enumerate", "len"))
        return isinstance(up, (ast.Attribute, ast.Assign))
    if node.attr in MUTATORS and isinstance(node.value, ast.Attribute):
        return ast.unparse(node.value) != "sys.path"
    return False


def node_refused(node, tree, parents, guarded, policy):
    """True when one node of the tree breaks a rule. Free names are handled by free_names."""
    imports, nodes, attrs, builtins = policy
    kind = type(node).__name__
    if kind not in nodes:
        return True
    if kind == "Constant":
        shape = type(node.value).__name__
        if shape == "bytes":
            return PERCENT_SIGN in node.value
        # A percent sign can start a float format, so no text may hold one.
        return shape not in ("str", "int", "bool", "NoneType") or shape == "str" and PERCENT_SIGN in node.value.encode("utf-8")
    if kind == "Name":
        return name_refused(node, parents)
    if kind == "Attribute":
        return attribute_refused(node, tree, parents, attrs)
    if kind == "Import":
        return any((a.name, "", a.asname or "") not in imports for a in node.names)
    if kind == "ImportFrom":
        return node.level != 0 or any((node.module, a.name, a.asname or "") not in imports for a in node.names)
    if kind == "FormattedValue":
        return node.format_spec is not None or node.conversion != -1
    if kind == "keyword":
        return node.arg is None
    if kind == "Dict":
        return any(key is None for key in node.keys)
    if kind == "Subscript":
        return type(node.ctx).__name__ != "Load" and isinstance(node.value, ast.Attribute)
    if kind == "Call":
        func = node.func
        return (isinstance(func, ast.Attribute) and func.attr == "loads" and ast.unparse(func) == "json.loads"
                and not json_call_is_exact(node, guarded))
    if kind == "ClassDef":
        same = [x for x in tree.body if type(x).__name__ == "ClassDef"]
        return len(same) != 1 or same[0] is not node or ast.unparse(node) != ERROR_CLASS
    taken = UNSAFE_BUILTINS | IMPORTED_SYMBOLS | builtins | set(MODULE_ATTRS)
    if kind == "FunctionDef":
        return bool(node.decorator_list) or node.returns is not None or node.name in taken or bool(node.type_params)
    if kind == "arguments":
        return node.vararg is not None or node.kwarg is not None
    if kind == "arg":
        return node.annotation is not None or node.arg in taken or node.arg.startswith("__")
    if kind == "ExceptHandler":
        return node.name in taken
    return False


def scan_python(path, rel):
    """Findings for one source. This is a hygiene check on reviewed code and not a sandbox."""
    src = path.read_text(encoding="utf-8")
    tree = ast.parse(src)
    found = []
    policy = SCAN_POLICIES[rel]
    # A coding cookie would make Python read the file differently from this scan.
    if any("coding" in line for line in src.split("\n")[:2]) or "\ufeff" in src:
        found.append(("FLOAT_FORBIDDEN", 1))
    parents = {id(child): node for node in ast.walk(tree) for child in ast.iter_child_nodes(node)}
    guarded = guard_is_sound(tree)
    known = [module_names(tree)]
    for node in ast.walk(tree):
        line = node.lineno if isinstance(node, (ast.expr, ast.stmt, ast.arg, ast.keyword, ast.alias)) else 0
        if type(node).__name__ == "Assert":
            found.append(("BARE_ASSERT", line))
        elif node_refused(node, tree, parents, guarded, policy):
            found.append(("FLOAT_FORBIDDEN", line))
    found.extend(("FLOAT_FORBIDDEN", line) for name, line in free_names(tree, known)
                 if name not in policy[3] and name not in MODULE_DUNDERS)
    return tuple(sorted(set(found)))


# Findings by content digest and policy. The sources do not change between most fault copies.
SCAN_CACHE = {}


def scan_source(path, rel):
    key = (sha(path.read_bytes()), rel)
    if key not in SCAN_CACHE:
        SCAN_CACHE[key] = scan_python(path, rel)
    return SCAN_CACHE[key]


def check_python_sources(root, errors):
    for rel, kind in tree_files(root):
        if kind == "file" and rel.endswith(".py") and not rel.startswith("vendor/"):
            try:
                found = scan_source(root.joinpath(rel), rel if rel in SCAN_POLICIES else GENERATOR_NAME)
            except (SyntaxError, ValueError, RecursionError):
                errors.append(("HYGIENE", f"unparsable python: {rel}"))
                continue
            errors.extend((kind_, f"{rel}:{line}") for kind_, line in found)


CHAR_LITERAL_RE = re.compile(r"'(\\u[0-9a-fA-F]{4}|\\x[0-9a-fA-F]{2}|\\.|[^\\'\n])'")


def exact_literal(text):
    """A literal kept to the byte, without real spaces or line breaks."""
    return json.dumps(text).replace(" ", "\\u0020")


def lean_lex_fresh(source, keep):
    """(code, nested). Comments become blanks of the same width. With keep, every string and char
    literal is written out exactly. Without it only the brace parts of strings stay, since
    interpolated code lives there. nested tells whether a string ended inside an open brace, which
    means that a second string sits in an interpolation and this reader may have lost its place."""
    out = []
    i, n, depth, nested = 0, len(source), 0, False
    while i < n:
        two = source[i:i + 2]
        ch = source[i]
        if depth:
            if two in ("/-", "-/"):
                depth, i = depth + (1 if two == "/-" else -1), i + 2
                out.append("  ")
            else:
                out.append("\n" if ch == "\n" else " ")
                i += 1
            continue
        if two == "/-":
            depth, i = 1, i + 2
            out.append("  ")
            continue
        if two == "--":
            while i < n and source[i] != "\n":
                i += 1
            continue
        if ch == "\u00ab":
            end = source.find("\u00bb", i + 1)
            end = n - 1 if end < 0 else end
            out.append(source[i:end + 1])
            i = end + 1
            continue
        prev = source[i - 1] if i else " "
        if ch == "r" and not (prev.isalnum() or prev == "_"):
            j = i + 1
            while j < n and source[j] == "#":
                j += 1
            if j < n and source[j] == '"':
                close = '"' + "#" * (j - i - 1)
                end = source.find(close, j + 1)
                end = n if end < 0 else end + len(close)
                text = source[i:end]
                out.append(exact_literal(text) if keep else "".join("\n" if c == "\n" else " " for c in text))
                i = end
                continue
        if ch == "'" and not (prev.isalnum() or prev in "_'?!\u00bb"):
            match = CHAR_LITERAL_RE.match(source, i)
            if match:
                out.append(exact_literal(match.group(0)) if keep else " ")
                i = match.end()
                continue
        if ch == '"':
            begin = i
            i += 1
            braces = 0
            parts = [" "]
            while i < n and source[i] != '"':
                c = source[i]
                if c == "\\":
                    i += 2
                    continue
                if c == "{":
                    braces += 1
                if braces or c == "\n":
                    parts.append(c)
                if c == "}" and braces:
                    braces -= 1
                i += 1
            nested = nested or braces > 0
            i += 1
            out.append(exact_literal(source[begin:i]) if keep else "".join(parts) + " ")
            continue
        out.append(ch)
        i += 1
    return "".join(out), nested


lean_lex = lru_cache(maxsize=None)(lean_lex_fresh)


def lean_code_only(source):
    return lean_lex(source, False)[0]


def plain_identifiers(code):
    """Lean reads \u00abLean\u00bb and Lean as the same name, so the quotes go before any name is checked."""
    return code.replace("\u00ab", "").replace("\u00bb", "")


LEAN_BANNED = frozenset({
    "sorry", "admit", "axiom", "native_decide", "Float", "unsafe", "implemented_by", "extern", "partial",
    "opaque", "macro_rules", "elab_rules", "elab", "macro", "syntax", "addDecl", "set_option",
    "run_cmd", "run_elab", "run_meta", "run_tac", "by_elab", "initialize", "builtin_initialize", "simproc",
    "declare_syntax_cat", "notation", "infix", "infixl", "infixr", "postfix",
})
LEAN_BANNED_LIBRARY = frozenset({"sorryAx", "ofReduceBool", "skipKernelTC", "Classical.choice"})
LEAN_SIGNATURES = "lean/CheckSignatures.lean"
LEAN_AXIOMS = "lean/VerifyAxioms.lean"
LEAN_META = (LEAN_SIGNATURES, LEAN_AXIOMS)
# The one metaprogram of the study, and the digest of all code in its file. Comments, blank lines and
# spacing inside a line do not count. String contents and indentation do, since both change what Lean
# runs. This is separate from PINS on purpose: recomputing the pins does not accept a changed audit
# program.
LEAN_AUDIT_COMMAND = "run_cmd Elab.Command.liftCoreM do"
LEAN_AUDIT_CODE_SHA256 = "78262906849ef52ad00cc698715f6c58df667924c97ef76cd489a5c8ab2c2127"
LEAN_MODULES = (
    "Attain", "Auerbach", "Cliff", "Defs", "Det", "Dichotomy", "Field", "Helly", "JdMinusId", "LinAlg", "Main",
    "Planar", "Rational", "Ring", "Uniform",
)
LEAN_SOURCES = LEAN_META + ("lean/ZonotopeRankCliff.lean",) + tuple(
    f"lean/ZonotopeRankCliff/{name}.lean" for name in LEAN_MODULES)
LEAN_REQUIRED = LEAN_SOURCES + ("lean/lean-toolchain", "lean/lakefile.toml", "lean/lake-manifest.json")
AXIOM_COMMAND_RE = re.compile(r"#print axioms (\S+)")
AXIOM_LINE_RE = re.compile(r"'(\S+)' (?:does not depend on any axioms|depends on axioms: \[([A-Za-z., ]+)\])")


LEAN_IMPORTS_META = ["Lean", "ZonotopeRankCliff"]
LEAN_IMPORTS_LIBRARY = frozenset({"Init"} | {f"ZonotopeRankCliff.{name}" for name in LEAN_MODULES})
# The whole of lakefile.toml as (section, key, value). Every other setting is refused.
LAKEFILE_BINDINGS = [
    ("", "name", '"zonotope_rank_cliff"'), ("", "version", '"0.1.0"'), ("", "defaultTargets", '["ZonotopeRankCliff"]'),
    ("[leanOptions]", "autoImplicit", "false"), ("[leanOptions]", "warningAsError", "true"),
    ("[leanOptions]", "pp.unicode.fun", "true"),
    ("[[lean_lib]] 1", "name", '"ZonotopeRankCliff"'),
    ("[[lean_lib]] 2", "name", '"Audit"'), ("[[lean_lib]] 2", "roots", '["CheckSignatures", "VerifyAxioms"]'),
]


def lean_code_digest(source):
    lines = []
    for line in lean_lex(source, True)[0].split("\n"):
        if line.strip():
            indent = len(line) - len(line.lstrip())
            lines.append(" " * indent + " ".join(line.split()))
    return sha("\n".join(lines).encode("utf-8"))


def lakefile_bindings(text):
    """The bindings of a flat TOML file, or None when a line is not a comment, a section or one
    `key = value`. A # inside double quotes is text and any other # starts a comment."""
    section, sections, out = "", 0, []
    for line in text.split("\n"):
        quoted, end = False, len(line)
        for i, ch in enumerate(line):
            if ch == '"':
                quoted = not quoted
            elif ch == "#" and not quoted:
                end = i
                break
        line = line[:end].strip()
        if not line:
            continue
        if line.startswith("[["):
            sections += 1
            section = f"{line} {sections}"
        elif line.startswith("["):
            section = line
        else:
            key, equals, value = line.partition("=")
            if not equals:
                return None
            out.append((section, key.strip(), value.strip()))
    return out


def import_findings(code, rel):
    """Every import is a line `import Name` with a name from the list of its file."""
    names = re.findall(r"(?m)^import (\S+)[ ]*$", code)
    if len(names) != len(re.findall(r"\bimport\b", code)):
        return ["an import is not a plain line"]
    if rel in LEAN_META:
        return [] if names == LEAN_IMPORTS_META else ["imports differ from Lean and ZonotopeRankCliff"]
    return [f"import {name}" for name in names if name not in LEAN_IMPORTS_LIBRARY]


def axiom_targets(source):
    """Targets of VerifyAxioms.lean in order, and every code line that is not the expected form."""
    targets, strange, imports = [], [], []
    for line in lean_code_only(source).split("\n"):
        match = AXIOM_COMMAND_RE.fullmatch(line.rstrip())
        if match:
            targets.append(match.group(1))
        elif line.startswith("import ") and not targets:
            imports.append(line.rstrip())
        elif line.strip():
            strange.append(line.strip()[:60])
    if imports != ["import Lean", "import ZonotopeRankCliff"]:
        strange.append("imports")
    return targets, strange


def listed_declarations(source):
    """The names in the publicDeclarations list of CheckSignatures.lean."""
    match = re.search(r"def publicDeclarations : List Name := \[([^\]]*)\]", lean_code_only(source))
    return [name.strip().removeprefix("``") for name in match.group(1).split(",")] if match else []


def scan_lean_fresh(source, rel):
    code = plain_identifiers(lean_code_only(source))
    meta = rel in LEAN_META
    found = import_findings(code, rel)
    if lean_lex(source, False)[1]:
        found.append("a string inside an interpolated string")
    for number_, line in enumerate(code.split("\n"), 1):
        tokens = set(re.findall(r"[^\W\d][\w'?!]*", line))
        hit = sorted(tokens & LEAN_BANNED)
        if rel == LEAN_SIGNATURES and line.rstrip() == LEAN_AUDIT_COMMAND:
            hit.remove("run_cmd")
        # `#[` starts an array. Every other # starts a command such as #eval, #guard or #print.
        if re.search(r"#(?!\[)", line) and not (rel == LEAN_AXIOMS and AXIOM_COMMAND_RE.fullmatch(line.rstrip())):
            hit.append("# command")
        if not meta:
            hit += sorted(tokens & LEAN_BANNED_LIBRARY)
            if re.search(r"\bClassical\.choice\b", line):
                hit.append("Classical.choice")
        if hit:
            found.append(f"{number_}: {','.join(hit)}")
    if rel == LEAN_SIGNATURES:
        if len(re.findall(r"\brun_cmd\b", code)) != 1:
            found.append("the file must hold exactly one run_cmd")
        if lean_code_digest(source) != LEAN_AUDIT_CODE_SHA256:
            found.append("the audit code differs from the reviewed digest")
    if rel == LEAN_AXIOMS:
        found.extend(f"not a #print axioms line: {item}" for item in axiom_targets(source)[1])
    return tuple(found)


scan_lean = lru_cache(maxsize=None)(scan_lean_fresh)


def lean_inventory(root):
    return sorted(rel for rel, kind in tree_files(root) if kind == "file" and rel.startswith("lean/"))


def check_lean(root, pins, errors):
    present = lean_inventory(root)
    for rel in LEAN_REQUIRED:
        if rel not in present:
            errors.append(("LEAN_HYGIENE", f"missing {rel}"))
    for rel in present:
        if rel not in LEAN_REQUIRED:
            errors.append(("LEAN_HYGIENE", f"unexpected file {rel}"))
            continue
        data = root.joinpath(rel).read_bytes()
        text = utf8_text(data, rel, errors)
        if text is None:
            continue
        if rel.endswith(".lean"):
            for hit in scan_lean(text, rel):
                errors.append(("LEAN_HYGIENE", f"{rel}:{hit}"))
        elif rel == "lean/lean-toolchain" and text.strip() != LEAN_TOOLCHAIN:
            errors.append(("LEAN_HYGIENE", "toolchain mismatch"))
        elif rel == "lean/lakefile.toml" and lakefile_bindings(text) != LAKEFILE_BINDINGS:
            errors.append(("LEAN_HYGIENE", "lakefile settings differ from the reviewed ones"))
        elif rel == "lean/lake-manifest.json":
            try:
                if not exact_typed_eq(parse_json(data).get("packages"), []):
                    errors.append(("LEAN_HYGIENE", "lake manifest lists packages"))
            except (ValueError, AttributeError):
                errors.append(("LEAN_HYGIENE", "unreadable lake manifest"))
    actual = {rel: sha(root.joinpath(rel).read_bytes()) for rel in present}
    if actual != pins.get("lean"):
        errors.append(("LEAN_DIGEST", "lean file set or digests differ from the pins"))


def check_receipt(root, pins, errors):
    path = root.joinpath(RECEIPT_NAME)
    if not path.is_file():
        errors.append(("LEAN_RECEIPT", "missing axiom receipt"))
        return
    data = path.read_bytes()
    text = utf8_text(data, RECEIPT_NAME, errors)
    sources = [root.joinpath(rel) for rel in (LEAN_AXIOMS, LEAN_SIGNATURES)]
    if text is None or not all(p.is_file() for p in sources):
        return
    try:
        command_source, list_source = (p.read_bytes().decode("utf-8") for p in sources)
    except UnicodeDecodeError:
        return  # check_lean has reported it
    problems = []
    if sha(data) != pins.get("receipt"):
        problems.append("receipt digest differs from the pin")
    targets = axiom_targets(command_source)[0]
    if len(targets) != PUBLIC_DECLARATIONS or len(set(targets)) != len(targets):
        problems.append(f"VerifyAxioms.lean must name {PUBLIC_DECLARATIONS} distinct declarations, it names {len(set(targets))}")
    listed = listed_declarations(list_source)
    if len(listed) != PUBLIC_DECLARATIONS or listed != targets:
        problems.append("VerifyAxioms.lean and the list in CheckSignatures.lean differ in names or order")
    lines = text.split("\n")
    if lines.pop() != "" or len(lines) != PUBLIC_DECLARATIONS:
        problems.append(f"receipt must be {PUBLIC_DECLARATIONS} complete lines, it has {len(lines)}")
    names = []
    for number_, line in enumerate(lines, 1):
        match = AXIOM_LINE_RE.fullmatch(line)
        if match is None:
            problems.append(f"receipt line {number_} is not axiom output")
            continue
        names.append(match.group(1))
        if match.group(2) is not None and match.group(2) not in ("propext", "Quot.sound", "propext, Quot.sound"):
            problems.append(f"{match.group(1)} uses axioms outside propext and Quot.sound")
    if names != targets:
        problems.append("receipt names differ from the targets of VerifyAxioms.lean or their order")
    errors.extend(("LEAN_RECEIPT", p) for p in problems)


def split_row(line):
    cells, current, code = [], [], False
    text = line.strip()[1:]
    i = 0
    while i < len(text):
        ch = text[i]
        if ch == "\\" and i + 1 < len(text):
            current.append(text[i + 1])
            i += 2
            continue
        if ch == "`":
            code = not code
        if ch == "|" and not code:
            cells.append("".join(current).strip())
            current = []
        else:
            current.append(ch)
        i += 1
    if "".join(current).strip():
        cells.append("".join(current).strip())
    return cells


def long_lines(text):
    return [n for n, line in enumerate(text.split("\n"), 1) if len(line) >= 400 and not line.lstrip().startswith("|")]


def check_documents(root, pins, raw, errors):
    for name, key, digest_kind in (("AUDIT_LOG.md", "audit", "AUDIT_LOG_DIGEST"), ("README.md", "readme", "README_PARITY")):
        path = root.joinpath(name)
        if not path.is_file():
            errors.append((digest_kind, f"missing {name}"))
            continue
        data = path.read_bytes()
        text = utf8_text(data, name, errors)
        if text is None:
            continue
        if sha(data) != pins.get(key):
            errors.append((digest_kind, f"{name} bytes differ from the pin"))
        for needle in CITATION_NEEDLES:
            if needle.lower() not in text.lower():
                errors.append(("PRIOR_ART_N0_LOCK", f"{name} lacks {needle}"))
        if BANNED_ARXIV in text:
            errors.append(("PRIOR_ART_N0_LOCK", f"{name} carries the mangled arXiv id"))
        layout_kind = "README_PARITY" if key == "readme" else "AUDIT_LOG_INTEGRITY"
        if long_lines(text) or not data.endswith(b"\n") or b"\r" in data:
            errors.append((layout_kind, f"{name} layout: long line, missing newline or CR"))
        if key == "readme":
            if "Apache-2.0" not in text or not re.search(r"\bMIT\b", text):
                errors.append(("README_PARITY", "vendor license notice missing"))
            for needle in README_NEEDLES:
                if needle not in text:
                    errors.append(("README_PARITY", f"README.md lacks: {needle}"))
            continue
        if ";" in text:
            errors.append(("AUDIT_LOG_INTEGRITY", "semicolon in AUDIT_LOG.md"))
        rows = {}
        for line in text.split("\n"):
            if not line.lstrip().startswith("|"):
                continue
            cells = split_row(line)
            if cells and re.match(r"Z1A-", cells[0].strip("`* ")):
                rows.setdefault(cells[0].strip("`* "), []).append(cells)
        for ident, expected in AUDIT_ROWS.items():
            found = rows.get(ident, [])
            verdicts = [r[2] if len(r) >= 4 else "" for r in found]
            if verdicts == [expected]:
                continue
            if expected == "FALSIFIED":
                errors.append(("FALSIFIED_REOPEN", f"{ident} is no longer a single FALSIFIED row"))
            else:
                errors.append(("AUDIT_LOG_INTEGRITY", f"{ident} must have the single verdict {expected}"))
        if set(rows) - set(AUDIT_ROWS):
            errors.append(("AUDIT_LOG_INTEGRITY", "unknown Z1A rows"))
    citations = raw.get("citations")
    blob = json.dumps(citations)
    ids = [c.get("id") for c in citations if isinstance(c, dict)] if isinstance(citations, list) else []
    if not exact_typed_eq(ids, list(CITATION_IDS)) or any(c.get("label") != "N0" for c in citations if isinstance(c, dict)):
        errors.append(("PRIOR_ART_N0_LOCK", "witness citations must be the required N0 list"))
    for needle in CITATION_NEEDLES:
        if needle not in blob:
            errors.append(("PRIOR_ART_N0_LOCK", f"witness citations lack {needle}"))
    for rel in [RAW_NAME, GENERATOR_NAME] + [r for r in lean_inventory(root)]:
        path = root.joinpath(rel)
        if path.is_file() and BANNED_ARXIV.encode() in path.read_bytes():
            errors.append(("PRIOR_ART_N0_LOCK", f"mangled arXiv id in {rel}"))


def vendor_digests(root):
    base = root.joinpath("vendor")
    if not base.is_dir():
        return {}
    return {f"vendor/{rel}": sha(base.joinpath(rel).read_bytes()) if kind == "file" else kind
            for rel, kind in tree_files(base)}


def load_harness_fresh(vendor_dir, digest_key):
    sys.path.insert(0, vendor_dir)
    try:
        import counterfactual_harness as harness
        from counterfactual_harness.selftest import run_self_test
        report = run_self_test()
    finally:
        sys.path.remove(vendor_dir)
    return harness.grade_verdict, bool(report.get("all_passed"))


load_harness = lru_cache(maxsize=None)(load_harness_fresh)


def check_upstream(root, upstream, errors):
    """Byte parity with an upstream copy: a flat package directory, or a repository
    holding LICENSE and the counterfactual_harness package."""
    here = root.joinpath("vendor", "counterfactual_harness")
    mine = {rel: here.joinpath(rel).read_bytes() for rel, kind in tree_files(here) if kind == "file"}
    package = upstream.joinpath("counterfactual_harness")
    base = package if package.is_dir() else upstream
    theirs = {rel: base.joinpath(rel).read_bytes() for rel, kind in tree_files(base)
              if kind == "file" and not rel.endswith(".pyc")}
    if base == package and upstream.joinpath("LICENSE").is_file():
        theirs["LICENSE"] = upstream.joinpath("LICENSE").read_bytes()
    if len(mine) != 12 or mine != theirs:
        errors.append(("UPSTREAM_HARNESS_MISMATCH", "vendored files differ from the upstream directory"))


# ---------------------------------------------------------------------------
# Pins, lock, manifest
# ---------------------------------------------------------------------------

def helper_digest(path):
    """Digest of the program without its PINS table, which changes with every other file."""
    src = path.read_text(encoding="utf-8")
    tree = ast.parse(src)
    keep = [node for node in tree.body
            if not (isinstance(node, ast.Assign) and [t.id if isinstance(t, ast.Name) else None for t in node.targets] == ["PINS"])]
    return sha("\n".join(ast.dump(node, include_attributes=False) for node in keep).encode("utf-8"))


# Digests by file content, as in SCAN_CACHE.
HELPER_CACHE = {}


def source_digest(path):
    key = sha(path.read_bytes())
    if key not in HELPER_CACHE:
        HELPER_CACHE[key] = helper_digest(path)
    return HELPER_CACHE[key]


def file_digest(root, rel):
    path = root.joinpath(rel)
    return sha(path.read_bytes()) if path.is_file() else ""


def compute_pins(root):
    return {
        "audit": file_digest(root, "AUDIT_LOG.md"),
        "generator": file_digest(root, GENERATOR_NAME),
        "lean": {rel: file_digest(root, rel) for rel in lean_inventory(root)},
        "readme": file_digest(root, "README.md"),
        "receipt": file_digest(root, RECEIPT_NAME),
        "router": file_digest(root, ROUTER_NAME),
        "task_spec": file_digest(root, "TASK_SPEC.md"),
        "vendor": vendor_digests(root),
        "witness": file_digest(root, RAW_NAME),
    }


def build_lock(root, pins, final_score):
    dependencies = {
        "audit_log_sha256": pins.get("audit"),
        "expected_total_frames": EXPECTED_TOTAL_FRAMES,
        "generator_sha256": pins.get("generator"),
        "helper_ast_sha256": source_digest(root.joinpath(VERIFIER_NAME)),
        "lean_audit_code_sha256": LEAN_AUDIT_CODE_SHA256,
        "lean_files_sha256": pins.get("lean"),
        "lean_receipt_sha256": pins.get("receipt"),
        "raw_witnesses_sha256": pins.get("witness"),
        "readme_sha256": pins.get("readme"),
        "router_log_sha256": pins.get("router"),
        "task_spec_sha256": pins.get("task_spec"),
        "vendor_harness_sha256": pins.get("vendor"),
        "verdict_final_score": final_score,
    }
    return {
        "schema": "aletheia.claims_lock.v1",
        "study": STUDY_ID,
        "claimed_arms": CLAIMED_ARMS,
        "public_claims": PUBLIC_CLAIMS,
        "claims_sha256": sha(json.dumps([CLAIMED_ARMS, PUBLIC_CLAIMS], sort_keys=True).encode("utf-8")),
        "dependencies": dependencies,
        "dependency_sha256": sha(json.dumps(dependencies, sort_keys=True).encode("utf-8")),
    }


def manifest_paths(root):
    return [rel for rel, _ in tree_files(root) if rel != "SHA256SUMS"]


def tree_digest(lines):
    keep = sorted((ln for ln in lines if not ln.endswith("  r4.sh")), key=lambda ln: ln.split("  ", 1)[1].encode())
    return sha("".join(ln + "\n" for ln in keep).encode("utf-8"))


R4_PATTERNS = {
    "EXPECTED_MANIFEST_LINES": re.compile(r"(?m)^(EXPECTED_MANIFEST_LINES=)\"?[0-9A-Za-z_]*\"?$"),
    "EXPECTED_VERDICT_SHA256": re.compile(r"(?m)^(EXPECTED_VERDICT_SHA256=)\"?[0-9A-Za-z_]*\"?$"),
    "EXPECTED_BUNDLE_TREE_SHA256": re.compile(r"(?m)^(EXPECTED_BUNDLE_TREE_SHA256=)\"?[0-9A-Za-z_]*\"?$"),
}


def write_manifest(root):
    """Rewrite the three r4.sh constants and SHA256SUMS. Used by sealing and fault copies."""
    paths = sorted(manifest_paths(root), key=lambda p: p.encode())
    real = [p for p in paths if root.joinpath(p).is_file() and not root.joinpath(p).is_symlink()]
    lines = [f"{file_digest(root, p)}  {p}" for p in real]
    r4 = root.joinpath("r4.sh")
    if r4.is_file():
        values = {
            "EXPECTED_MANIFEST_LINES": str(len(lines)),
            "EXPECTED_VERDICT_SHA256": '"' + file_digest(root, VERDICT_NAME) + '"',
            "EXPECTED_BUNDLE_TREE_SHA256": '"' + tree_digest(lines) + '"',
        }
        text = r4.read_text(encoding="utf-8")
        for name, pattern in R4_PATTERNS.items():
            text, count = pattern.subn(lambda match: match.group(1) + values[name], text)
            if count != 1:
                raise VerifyError("MANIFEST_MISMATCH", f"r4.sh must assign {name} exactly once")
        r4.write_text(text, encoding="utf-8")
        lines = [f"{file_digest(root, p)}  {p}" for p in real]
    root.joinpath("SHA256SUMS").write_text("".join(ln + "\n" for ln in lines), encoding="utf-8")


def check_manifest(root, errors):
    path = root.joinpath("SHA256SUMS")
    if not path.is_file():
        errors.append(("MANIFEST_MISMATCH", "missing SHA256SUMS"))
        return
    text = utf8_text(path.read_bytes(), "SHA256SUMS", errors)
    if text is None:
        return
    lines = text.split("\n")[:-1]
    matches = [SHA_LINE_RE.fullmatch(ln) for ln in lines]
    if not text.endswith("\n") or not all(matches):
        errors.append(("MANIFEST_MISMATCH", "malformed SHA256SUMS"))
        return
    listed = [m.group(2) for m in matches]
    actual = [p for p in manifest_paths(root) if not root.joinpath(p).is_symlink() and root.joinpath(p).is_file()]
    if sorted(listed) != sorted(actual) or len(set(listed)) != len(listed):
        errors.append(("MANIFEST_MISMATCH", "file set differs from SHA256SUMS"))
        return
    if any(file_digest(root, m.group(2)) != m.group(1) for m in matches):
        errors.append(("MANIFEST_MISMATCH", "digest mismatch"))
    r4 = root.joinpath("r4.sh")
    if not r4.is_file():
        errors.append(("MANIFEST_MISMATCH", "missing r4.sh"))
        return
    script = utf8_text(r4.read_bytes(), "r4.sh", errors)
    if script is None:
        return
    wanted = (f"EXPECTED_MANIFEST_LINES={len(lines)}",
              f'EXPECTED_VERDICT_SHA256="{file_digest(root, VERDICT_NAME)}"',
              f'EXPECTED_BUNDLE_TREE_SHA256="{tree_digest(lines)}"')
    if any(item not in script.split("\n") for item in wanted):
        errors.append(("MANIFEST_MISMATCH", "r4.sh constants are stale"))


# ---------------------------------------------------------------------------
# Verification
# ---------------------------------------------------------------------------

def result(code, errors, extra=None):
    out = {
        "study": STUDY_ID, "all_ok": code == 0, "exit_code": code,
        "error_kinds": sorted({k for k, _ in errors}),
        "errors": [{"kind": k, "detail": d} for k, d in errors],
    }
    out.update(extra or {})
    return code, out


def evaluate(root, raw, errors):
    """Semantic replay. Returns (verdict payload, grade, frame counts)."""
    cases = field(raw, "base_cases", "raw")
    if not isinstance(cases, list):
        raise bad("base_cases must be a list")
    by_id = {}
    per_slice = {s: [0, 0] for s in SLICE_IDS}
    passing, contents = set(), set()
    for case in cases:
        ident = field(case, "case_id", "case")
        if not isinstance(ident, str):
            raise bad("case_id must be a string")
        if ident in by_id:
            errors.append(("DUPLICATE_CASE_ID", ident))
            continue
        by_id[ident] = case
        slice_id = field(case, "slice_id", ident)
        if slice_id not in per_slice:
            raise bad(f"{ident}: unknown slice")
        per_slice[slice_id][1] += 1
        misnamed = identity_findings(case)
        content = json.dumps({key: value for key, value in case.items() if key != "case_id"}, sort_keys=True)
        if content in contents:
            misnamed = misnamed + ["the case repeats the content of another case"]
        contents.add(content)
        if misnamed:
            errors.extend(("CASE_IDENTITY", f"{ident}: {p}") for p in misnamed)
            continue
        problems = check_case(case)
        if problems:
            kind = CHECKERS[case["type"]][1]
            errors.extend((kind, f"{ident}: {p}") for p in problems)
        else:
            per_slice[slice_id][0] += 1
            passing.add(ident)
    ids_ok = any(k == "DUPLICATE_CASE_ID" for k, _ in errors) or all(
        sorted(i for i, c in by_id.items() if c["slice_id"] == s) == sorted(CASE_SHAPES[s]) for s in SLICE_IDS)

    shifts = field(raw, "decoy_cases", "raw")
    decoy_errors = []
    decoy_score = evaluate_decoys(shifts, by_id, passing, decoy_errors)
    errors.extend(decoy_errors)
    arms = field(raw, "equivariance_cases", "raw")
    scores = evaluate_equivariance(arms, by_id, passing, errors)
    controls = field(raw, "positive_controls", "raw")
    if not isinstance(controls, list):
        raise bad("positive_controls must be a list")
    control_ids, control_good = [], 0
    for control in controls:
        control_ids.append(field(control, "control_id", "control"))
        if check_control(control):
            control_good += 1
    if not exact_typed_eq(control_ids, list(CONTROL_SHAPES)):
        control_good = 0
    slots = field(raw, "valid_witness_slot_fixtures", "raw")
    evaluate_fixtures(slots, errors)

    counts = {
        "base_count": len(cases), "decoy_count": len(shifts),
        "equivariance_count": sum(len(v) for v in arms.values()),
        "positive_control_count": len(controls), "fixture_count": len(slots),
    }
    counts["expected_total_frames"] = sum(counts.values())
    actual = counts["expected_total_frames"]
    manifest = field(raw, "frame_manifest", "raw")
    if not isinstance(manifest, dict) or set(manifest) != set(counts):
        raise bad("frame_manifest keys")
    for key in manifest:
        need_int(manifest[key], key)
    if not exact_typed_eq(manifest, counts) or not ids_ok:
        actual = -1 if actual == EXPECTED_TOTAL_FRAMES else actual
    payload = {
        "schema": "counterfactual_harness.verdict.v1",
        "eps": "1/20",
        "slices": [{"id": s, "raw": frac_text(Fraction(per_slice[s][0], max(1, per_slice[s][1]))),
                    "nop_floor": "0", "physical_ceiling": "1"} for s in SLICE_IDS],
        "gates": {
            "decoy_collapse": {"real_score": "1", "decoy_score": frac_text(decoy_score),
                               "max_decoy_ratio": "0", "chance": "0"},
            "equivariance": {"base_score": "1", "max_drop": "0", "required": sorted(EQUIV_IDS),
                             "perturbed_scores": {k: frac_text(v) for k, v in scores.items()} or {"none": "0"}},
            "positive_control": {"control_score": frac_text(Fraction(control_good, len(CONTROL_SHAPES))),
                                 "min_control": "1"},
            "frame_parity": {"expected_count": EXPECTED_TOTAL_FRAMES, "actual_count": max(0, actual)},
        },
    }
    grade_verdict, selftest_ok = load_harness(str(root.joinpath("vendor")), json.dumps(vendor_digests(root), sort_keys=True))
    if not selftest_ok:
        errors.append(("VENDOR_SELFTEST", "harness self-test failed"))
    grade = grade_verdict(payload)
    for gate, kind in (("decoy_collapse", "DECOY_COLLAPSE"), ("equivariance", "EQUIVARIANCE"),
                       ("positive_control", "POSITIVE_CONTROL"), ("frame_parity", "FRAME_PARITY")):
        if not grade["gates"][gate]["passed"]:
            errors.append((kind, grade["gates"][gate]["detail"]))
    return payload, grade, counts


def load_raw(root):
    raw = parse_json(root.joinpath(RAW_NAME).read_bytes())
    if not isinstance(raw, dict):
        raise bad(f"{RAW_NAME} is not a JSON object")
    if set(raw) != TOP_KEYS:
        raise bad("top-level key set")
    if raw["schema"] != RAW_SCHEMA or raw["study"] != STUDY_ID or raw["target_repo"] != TARGET_REPO:
        raise bad("schema, study or target repo")
    return raw


def sealed_json(root, rel, missing_kind, errors):
    """(True, object) for a file that holds one JSON object, else (False, {}) with the reason recorded.
    JSON null is a value like any other here, so it is refused and never taken for a parse failure."""
    path = root.joinpath(rel)
    if not path.is_file():
        errors.append((missing_kind, f"missing {rel}"))
        return False, {}
    try:
        data = parse_json(path.read_bytes())
    except VerifyError as exc:
        errors.append((exc.kind, f"{rel}: {exc.message}"))
        return False, {}
    if not isinstance(data, dict):
        errors.append((missing_kind, f"{rel} is not a JSON object"))
        return False, {}
    return True, data


def run_verification(root, pins=None, upstream=None):
    """Always returns (exit code, report). Input that no check foresaw becomes UNREADABLE_INPUT."""
    errors = []
    try:
        return verify_study(Path(root).resolve(), PINS if pins is None else pins, upstream, errors)
    except Exception as exc:
        return result(1, errors + [("UNREADABLE_INPUT", type(exc).__name__)])


def verify_study(root, pins, upstream, errors):
    raw_path = root.joinpath(RAW_NAME)
    if not raw_path.is_file() or not raw_path.read_bytes():
        return result(2, [("CS33_NO_INPUT", "missing or empty raw witness file")])
    check_tree(root, errors)
    check_python_sources(root, errors)
    if vendor_digests(root) != pins.get("vendor") or len(vendor_digests(root)) != 12:
        errors.append(("VENDOR_DIGEST_MISMATCH", "vendored harness file set or digests differ"))
        return result(1, errors)
    try:
        raw = load_raw(root)
        for name, rel, kind in (("witness", RAW_NAME, "WITNESS_DIGEST"), ("generator", GENERATOR_NAME, "GENERATOR_DIGEST"),
                                ("router", ROUTER_NAME, "ROUTER_LOG_DIGEST"),
                                ("task_spec", "TASK_SPEC.md", "TASK_SPEC_DIGEST")):
            if file_digest(root, rel) != pins.get(name) or not pins.get(name):
                errors.append((kind, f"{rel} differs from the pin"))
        router_ok, router = sealed_json(root, ROUTER_NAME, "PROVENANCE_LOCK", errors)
        if router_ok and (not exact_typed_eq(raw["ant_router_provenance"], router) or set(router) != ROUTER_KEYS
                          or router["task_modified"] is not False
                          or router.get("task_sha256") != pins.get("task_spec")):
            errors.append(("PROVENANCE_LOCK", "router provenance differs or task was modified"))
        check_lean(root, pins, errors)
        check_receipt(root, pins, errors)
        check_documents(root, pins, raw, errors)
        payload, grade, counts = evaluate(root, raw, errors)
    except VerifyError as exc:
        return result(1, errors + [(exc.kind, exc.message)])
    except (KeyError, TypeError, ValueError, IndexError, AttributeError, ZeroDivisionError, RecursionError) as exc:
        return result(1, errors + [("INVALID_WITNESS", f"{type(exc).__name__}")])
    if (sealed_json(root, VERDICT_NAME, "VERDICT_PARITY", errors)[0]
            and root.joinpath(VERDICT_NAME).read_bytes() != dumps(payload).encode("utf-8")):
        errors.append(("VERDICT_PARITY", "shipped verdict differs from the recomputed verdict"))
    wanted = build_lock(root, pins, grade["final_score"])
    lock_ok, lock = sealed_json(root, LOCK_NAME, "CLAIM_DIGEST", errors)
    if lock_ok and set(lock) != set(wanted):
        errors.append(("CLAIM_DIGEST", "lock key set differs"))
    elif lock_ok:
        if any(not exact_typed_eq(lock[k], wanted[k]) for k in ("schema", "study", "claimed_arms", "public_claims", "claims_sha256")):
            errors.append(("CLAIM_DIGEST", "locked claims differ"))
        if any(not exact_typed_eq(lock[k], wanted[k]) for k in ("dependencies", "dependency_sha256")):
            errors.append(("DEPENDENCY_DIGEST", "locked dependencies differ"))
    check_manifest(root, errors)
    if upstream is not None:
        check_upstream(root, Path(upstream), errors)
    return result(1 if errors else 0, errors, {
        "frames": counts["expected_total_frames"], "verdict_grade": grade,
        # The gates can score 1 while another check fails. The score counts only when this is true.
        "grade_accepted": not errors,
    })


# ---------------------------------------------------------------------------
# Fault injection
# ---------------------------------------------------------------------------

def reseal(root, skip=()):
    """Recompute every seal from a mutated copy, keeping the pins named in skip."""
    fresh = compute_pins(root)
    pins = {key: (PINS[key] if key in skip else value) for key, value in fresh.items()}
    try:
        payload, grade, _ = evaluate(root, load_raw(root), [])
    except (VerifyError, KeyError, TypeError, ValueError, IndexError, AttributeError, OSError):
        payload, grade = None, None
    if payload is not None:
        if "verdict" not in skip:
            root.joinpath(VERDICT_NAME).write_text(dumps(payload), encoding="utf-8")
        if "lock" not in skip:
            root.joinpath(LOCK_NAME).write_text(dumps(build_lock(root, pins, grade["final_score"])), encoding="utf-8")
    if "manifest" not in skip:
        write_manifest(root)
    return pins


def edit_text(root, rel, old, new, count=1):
    path = root.joinpath(rel)
    text = path.read_text(encoding="utf-8")
    if old not in text:
        raise RuntimeError(f"fault setup: {old} not found in {rel}")
    path.write_text(text.replace(old, new, count), encoding="utf-8")


def append_text(root, rel, extra):
    path = root.joinpath(rel)
    path.write_text(path.read_text(encoding="utf-8") + extra, encoding="utf-8")


def append_bytes(root, rel, extra):
    path = root.joinpath(rel)
    path.write_bytes(path.read_bytes() + extra)


def drop_axiom_target(root):
    """Remove one public definition from the commands and from the receipt alike."""
    edit_text(root, LEAN_AXIOMS, "#print axioms ZRC.elim\n", "")
    edit_text(root, RECEIPT_NAME, "'ZRC.elim' does not depend on any axioms\n", "")


def reduce_router(root):
    """Shrink the router record and the raw provenance together, so that they still agree."""
    keep = ("task_modified", "task_sha256")
    path = root.joinpath(ROUTER_NAME)
    small = {key: value for key, value in parse_json(path.read_bytes()).items() if key in keep}
    path.write_text(dumps(small), encoding="utf-8")
    raw_edit(lambda o: put(o, ["ant_router_provenance"], small))(root)


def raw_edit(change):
    def mutate(root):
        path = root.joinpath(RAW_NAME)
        obj = parse_json(path.read_bytes())
        change(obj)
        path.write_text(json.dumps(obj, sort_keys=True, indent=1) + "\n", encoding="utf-8")
    return mutate


def lock_edit(change):
    def mutate(root):
        path = root.joinpath(LOCK_NAME)
        obj = parse_json(path.read_bytes())
        change(obj)
        path.write_text(dumps(obj), encoding="utf-8")
    return mutate


def case_of(obj, ident):
    return next(c for c in obj["base_cases"] if c["case_id"] == ident)


def set_in(ident, path, value):
    def change(obj):
        parent, key = walk(case_of(obj, ident), path)
        if parent[key] == value:
            raise RuntimeError(f"fault setup: {ident} {path} already has that value")
        parent[key] = value
    return raw_edit(change)


def put(obj, path, value):
    parent, key = walk(obj, path)
    parent[key] = value


def set_fields(ident, parts):
    return raw_edit(lambda obj: case_of(obj, ident).update(parts))


def replace_case(source, ident):
    """Put the content of another case under this id and in this slice."""
    def change(obj):
        case = case_of(obj, ident)
        kept = {"case_id": ident, "slice_id": case["slice_id"]}
        fresh = dict(case_of(obj, source))
        fresh.update(kept)
        obj["base_cases"][obj["base_cases"].index(case)] = fresh
    return raw_edit(change)


def set_shift(label, shift, inverse):
    def change(obj):
        decoy = next(d for d in obj["decoy_cases"] if d["decoy_id"] == label)
        decoy.update({"shift": shift, "inverse_shift": inverse})
    return raw_edit(change)


def set_bytes(rel, data):
    return lambda root: root.joinpath(rel).write_bytes(data)


def negative_refuter(obj):
    """The compensated form: the extra column hides the negative entry from every tested width."""
    refuter = obj["valid_witness_slot_fixtures"][3]["witness"]["refuter"]
    refuter["H"] = [row + [extra] for row, extra in zip(refuter["H"], ("3", "0", "0"))]
    refuter["rho"] = ["-1", "2", "1"]


def swap_axiom_targets(root):
    """Exchange two neighbours in the commands and in the receipt alike."""
    first, second = "ZRC.jd_prefix_diff", "ZRC.jd_sub_sharp"
    edit_text(root, LEAN_AXIOMS, f"#print axioms {first}\n#print axioms {second}\n",
              f"#print axioms {second}\n#print axioms {first}\n")
    tail = " depends on axioms: [propext, Quot.sound]\n"
    edit_text(root, RECEIPT_NAME, f"'{first}'{tail}'{second}'{tail}", f"'{second}'{tail}'{first}'{tail}")


def set_witness(name, parts):
    """Change the mathematics of one scope fixture and leave both slot labels alone."""
    def change(obj):
        witness = next(s for s in obj["valid_witness_slot_fixtures"] if s["fixture_id"] == name)["witness"]
        if not set(parts) <= set(witness) or all(witness[key] == value for key, value in parts.items()):
            raise RuntimeError(f"fault setup: {name} witness is unchanged")
        witness.update(parts)
    return raw_edit(change)


def swap_slot(name):
    def change(obj):
        item = next(s for s in obj["valid_witness_slot_fixtures"] if s["fixture_id"] == name)
        item["valid_claim_slot"] = item["stronger_forbidden_slot"]
    return raw_edit(change)


# Every probe starts with these names bound, so that it is refused for its own reason.
PROBE_NAMES = "x = y = n = name = f = values = options = other = root = 0\n"
SOUND_GUARD = "import json\ndef no_float(token):\n    raise ValueError(token)\n"
EXACT_READ = "json.loads('0.5', parse_float=no_float, parse_constant=no_float)"
SOUND_READER = (
    "import ast\ndef helper_digest(path):\n    src = path.read_text(encoding='utf-8')\n    tree = ast.parse(src)\n"
)
# These must pass the scan of the verifier. They show that the probes below are refused for their own reason.
CLEAN_PROBES = (
    "", SOUND_GUARD + "a = " + EXACT_READ,
    SOUND_GUARD + "a = json.loads('0', object_pairs_hook=list, parse_float=no_float, parse_constant=no_float)",
    "import sys\nsys.stdout.write('x')", "a = type(x) is int", "a = type(x).__name__", "a = f'{x}'", "a = x // 2",
    "a = [i for i in range(3) if i]", "def g(v):\n    return [v + w for w in values]",
    SOUND_READER + "    return len([node for node in tree.body])",
)
FLOAT_PROBES = (
    "a = float(4)", "a = 4\na /= 2", "a = pow(2, -1)", "a = 1 / name", "a = 'x' / name", "a = 2 ** -1", "a = 2 ** n",
    "a **= 2", "a = 0.5", "a = 2j",
    "import operator\na = operator.itruediv(1, 2)", "import time\na = time.time()", "import datetime",
    "from builtins import float as f", "import struct", "import array", "import numbers", "import ctypes",
    "import math", "import cmath", "import random", "import decimal", "import statistics", "import csv", "import os",
    "import builtins", "import importlib", "from importlib import import_module", "import importlib.util",
    "p = __builtins__.pow", "m = __import__('math')", "a = x.__float__()", "a = x.float", "a = x.complex",
    "a = x.__complex__()", "a = x.__builtins__", "a = getattr(x, name)", "g = getattr",
    "import sys\na = sys.getswitchinterval()", "import sys\na = sys.float_info", "import sys\na = sys.float_repr_style",
    "import sys\na = sys.modules['time']", "import sys as s", "from sys import getswitchinterval",
    "import sys\ns = sys\na = s.path", "import sys\na = [sys]", "a = x.getswitchinterval()",
    "a = memoryview(b'12345678').cast('d')[0]", "a = object.__getattribute__(x, 'y')", "a = vars(x)", "a = locals()",
    "a = globals()", "a = x.__dict__", "import ast\na = ast.literal_eval('0.5')", "import ast\na = ast.parse('0.5')",
    "import ast\ndef f(source):\n    return ast.parse(source)", "a = Fraction.from_float(x)",
    "a = root.stat()", "a = root.lstat()", "a = x.st_mtime", "import shutil\na = shutil.disk_usage('.')",
    "import tempfile\na = tempfile._os", "a = (x for x in y).gi_frame.f_builtins",
    "from json import loads", "import json as j", "import json.decoder",
    "import json\ndecode = json.loads", "import json\nj = json", "import json\nd = json.JSONDecoder",
    SOUND_GUARD + "a = json.loads('0.5')",
    SOUND_GUARD + "a = json.loads('0.5', parse_float=None)",
    SOUND_GUARD + "a = json.load(f, parse_float=no_float, parse_constant=no_float)",
    SOUND_GUARD + "a = json.JSONDecoder(parse_float=no_float, parse_constant=no_float).decode('0.5')",
    SOUND_GUARD + "a = json.loads('NaN', parse_float=no_float)",
    SOUND_GUARD + "a = json.loads('0.5', parse_constant=no_float)",
    SOUND_GUARD + "a = json.loads('NaN', parse_float=no_float, parse_constant=str)",
    SOUND_GUARD + "a = json.loads('0.5', **options)",
    SOUND_GUARD + "a = json.loads(*values, parse_float=no_float, parse_constant=no_float)",
    SOUND_GUARD + "a = json.loads('0.5', parse_float=no_float, parse_constant=no_float, **options)",
    SOUND_GUARD + "a = json.loads('0.5', cls=other, parse_float=no_float, parse_constant=no_float)",
    SOUND_GUARD + "a = json.dumps(x, **options)",
    "import json\na = " + EXACT_READ,
    "import json\nno_float = lambda x: 0\na = " + EXACT_READ,
    "import json\ndef no_float(token):\n    return 0\na = " + EXACT_READ,
    "import json\ndef no_float(token):\n    raise ValueError((yield))\na = " + EXACT_READ,
    "import json\n@other\ndef no_float(token):\n    raise ValueError\na = " + EXACT_READ,
    "import json\nif x:\n    def no_float(token):\n        raise ValueError\na = " + EXACT_READ,
    SOUND_GUARD + "no_float = str\na = " + EXACT_READ,
    SOUND_GUARD + "def no_float(token):\n    raise ValueError\na = " + EXACT_READ,
    SOUND_GUARD + "def f(no_float):\n    return " + EXACT_READ,
    SOUND_GUARD + "for no_float in values:\n    a = " + EXACT_READ,
    SOUND_GUARD + "def f():\n    global no_float\na = " + EXACT_READ,
    SOUND_GUARD + "x.no_float = str\na = " + EXACT_READ,
    SOUND_GUARD + "class no_float:\n    pass\na = " + EXACT_READ,
    # Attributes and patterns that reach a clock, the os module or __float__.
    "from pathlib import Path\na = Path(__file__).parser.getmtime(__file__)",
    "from pathlib import Path\na = Path.parser.getatime(__file__)",
    "from pathlib import Path\na = Path.parser.os.times().elapsed",
    "from pathlib import Path\na = Path('.')._flavour.getmtime('.')",
    "def g():\n    match 1:\n        case int(__float__=v):\n            return v()",
    "match x:\n    case v:\n        pass", "a = x.real", "a = x.imag", "a = x.os", "a = x.elapsed",
    # Renamed modules and symbols.
    "from pathlib import Path\np = Path", "import ast\np = ast", "import json\np = [json]", "from fractions import Fraction\np = Fraction",
    "import json as sys", "from fractions import *", "from . import json", "from fractions import Fraction as g",
    "from fractions import math", "import re\na = re.enum",
    # Formats, percent signs and the operators that can leave the rationals.
    "a = f'{9007199254740993:.0f}'", "a = f'{x:d}'", "a = f'{x!r}'", "a = 'PERCENT.17g' PERCENT x", "a = b'PERCENT.1f'",
    "a = 'PERCENT'", "a = x PERCENT 2", "a = root / 'x'", "a = 4 ** 2", "a = 4\na PERCENT= 3", "a = x @ y",
    "a = '{:.1f}'.format(1)", "a = format(1, '.1f')", "a = round(1)", "a = divmod(1, 1)", "a = repr(x)",
    # Builtins that a binding elsewhere seems to cover.
    "def g(ascii):\n    pass\na = ascii(1)", "if False:\n    ascii = 1\na = ascii(1)", "a = [ascii for ascii in values]\nb = ascii(1)",
    "a = lambda ascii: 0\nb = ascii(1)", "def g():\n    ascii = 1\ndef h():\n    return ascii(1)", "a = ascii(1)\nascii = 1",
    "class C:\n    ascii = 1\na = ascii(1)", "try:\n    pass\nexcept ValueError as ascii:\n    pass\na = ascii(1)",
    "if False:\n    unseen = 1\na = unseen", "a = unseen", "a = open('x')", "a = object()", "a = super()", "a = bytearray(8)",
    # type may only name or compare a type.
    "a = type(type(1))('C', (), {})", "a = type(1)", "a = type('C', (), {})", "a = type", "a = type(1)(2)", "a = [type(1)]",
    "a = type(x) == int", "a = type(type(x)) is int", "a = type(1).x",
    # Statements outside the list.
    "@other\ndef g():\n    pass", "class C(ValueError):\n    pass", "class C(metaclass=other):\n    pass",
    "class VerifyError(ValueError):\n    pass", "async def g():\n    await x", "async def g():\n    async for v in x:\n        pass",
    "async def g():\n    async with x:\n        pass", "def g():\n    global x", "def g():\n    v = 1\n    def h():\n        nonlocal v",
    "a = (b := 1)", "del x", "try:\n    pass\nexcept* ValueError:\n    pass", "def g(*v):\n    pass", "def g(**v):\n    pass",
    "f(*x)", "f(**x)", "a = {**x}", "a = [*x]", "a: int = 1", "def g(v: int):\n    pass", "def g() -> int:\n    pass",
    "x.name = 1", "x.body.pop()", "x.body[0] = 1", "x.args.append(1)", "a = x.body", "str = 1",
    # The two statements that read source, and everything around them.
    "import ast\ndef helper_digest(path):\n    return ast.parse('0.5', mode='eval').body.value",
    "import ast\ndef helper_digest(path):\n    src = '0.5'\n    tree = ast.parse(src)",
    "import ast\ndef other_reader(path):\n    src = path.read_text(encoding='utf-8')\n    tree = ast.parse(src)",
    "import ast\ndef g():\n    def scan_python(path):\n        src = path.read_text(encoding='utf-8')\n        tree = ast.parse(src)",
    "import ast\np = ast.parse",
    SOUND_READER + "    probe = ast.parse('0.5', mode='eval').body.value",
    SOUND_READER + "    probe = ast.parse(src)",
    SOUND_READER + "    tree = 1", SOUND_READER + "    src = 1", SOUND_READER + "    src += '0.5'", SOUND_READER + "    path = 1",
    SOUND_READER + "    tree.body.pop()", SOUND_READER + "    tree.body[0] = 1", SOUND_READER + "    kept = tree",
    SOUND_READER + "    kept = tree.body", SOUND_READER + "    tree.body = []", SOUND_READER + "    tree.body += []",
    SOUND_READER + "    return tree", SOUND_READER + "def helper_digest(path):\n    pass",
    "import ast\ndef scan_python(path):\n    src = path.read_text(encoding='utf-8')\n    src += '0.5'\n    tree = ast.parse(src)",
    "import ast\ndef scan_python(path):\n    src = path.read_text(encoding='utf-8') + '0.5'\n    tree = ast.parse(src)",
    "import ast\ndef scan_python(path):\n    src = path.read_text(encoding='utf-8')\n    tree = ast.parse(src, mode='exec')",
)


def add_float_probes(root):
    """Every probe must be refused on its own by the rules of both files. Then all of them go into
    the generator copy."""
    percent = parse_json(b'"\\u0025"')
    texts = [probe.replace("PERCENT", percent) for probe in FLOAT_PROBES]
    path = root.joinpath("src", "probe.py")
    for probe in CLEAN_PROBES:
        path.write_text(PROBE_NAMES + probe + "\n", encoding="utf-8")
        if scan_python(path, VERIFIER_NAME):
            raise RuntimeError(f"clean probe refused: {probe}")
    for rel in (GENERATOR_NAME, VERIFIER_NAME):
        for probe in texts:
            path.write_text(PROBE_NAMES + probe + "\n", encoding="utf-8")
            if {kind for kind, _ in scan_python(path, rel)} != {"FLOAT_FORBIDDEN"}:
                raise RuntimeError(f"probe not refused under the rules of {rel}: {probe}")
        path.write_text("# coding: raw_unicode_escape\n" + PROBE_NAMES, encoding="utf-8")
        if not scan_python(path, rel):
            raise RuntimeError("a coding cookie was accepted")
    path.unlink()
    append_text(root, GENERATOR_NAME, "\n\n" + "\n".join(texts) + "\n")


# A fault listed here must also be reported with this text, which names the one check that it isolates.
EXPECTED_DETAILS = {
    "math_sparse_k_one": "needs k = 2", "math_sparse_d_two": "needs d >= 3",
    "math_planar_segment": "positive input area", "math_helly_one_row": "rank-one witness with d >= 2",
    "negative_rho_reenc": "negative box remainder", "negative_rho_planar": "negative box remainder",
    "negative_rho_helly": "negative box remainder", "negative_rho_refuter": "refuter.rho: negative box remainder",
    "negative_rho_diamond": "negative box remainder", "negative_rho_control": "negative box remainder",
    "case_content_repeated": "repeats the content", "threshold_not_least": "beta is not the least threshold", "verdict_null": "not a JSON object",
    "lock_null": "not a JSON object", "lock_list": "not a JSON object", "raw_null": "not a JSON object",
    "router_null": "not a JSON object", "lean_audit_string": "audit code differs", "lean_quoted_import": "import Lean",
    "lakefile_commented_warning": "lakefile settings differ", "axiom_order_swapped": "differ in names or order",
}


def fault_cases():
    """(name, expected kind, mutator, pins left unsealed, needs zero score, expected exit)."""
    arm = "column_sign_flip_and_perm"

    def untransformed(obj):
        row = obj["equivariance_cases"][arm][0]
        base = case_of(obj, row["base_case_id"])
        row["G"], row["column_perm"] = base["G"], [0, 1]
        row["column_signs"] = [1, 1]

    def duplicate_rows(obj):
        rows = obj["equivariance_cases"][arm]
        rows[1] = dict(rows[0])

    def drop_control(obj):
        obj["positive_controls"][1]["kappa"] = "3"

    nothing = ()
    return [
        ("no_input", "CS33_NO_INPUT", lambda p: p.joinpath(RAW_NAME).unlink(), nothing, False, 2),
        ("duplicate_json_key", "DUPLICATE_KEY",
         lambda p: edit_text(p, RAW_NAME, '"study":', '"study": "x",\n "study":'), nothing, False, 1),
        ("float_in_json", "FLOAT_FORBIDDEN",
         lambda p: edit_text(p, RAW_NAME, '"expected_total_frames": 100', '"expected_total_frames": 100.0'), nothing, False, 1),
        ("float_augdiv_pow_vardiv", "FLOAT_FORBIDDEN", add_float_probes, nothing, False, 1),
        ("bare_assert", "BARE_ASSERT", lambda p: append_text(p, GENERATOR_NAME, "\n\ndef g(x):\n    assert x\n"),
         nothing, False, 1),
        ("bool_dimension", "INVALID_WITNESS", set_in("s2_d4k2", ["r"], True), nothing, False, 1),
        ("host_path", "HYGIENE", lambda p: append_text(p, GENERATOR_NAME, "x = '/" + "Us" + "ers/someone'\n"),
         nothing, False, 1),
        ("nested_symlink", "HYGIENE", lambda p: p.joinpath("src", "link").symlink_to(p.joinpath("README.md")),
         nothing, False, 1),
        ("seeded_lake_dir", "HYGIENE", lambda p: p.joinpath("lean", ".lake").mkdir(), nothing, False, 1),
        ("witness_bytes", "WITNESS_DIGEST", lambda p: append_text(p, RAW_NAME, "\n"), ("witness",), False, 1),
        ("router_bytes", "ROUTER_LOG_DIGEST", lambda p: append_text(p, ROUTER_NAME, "\n"), ("router",), False, 1),
        ("task_spec_bytes", "TASK_SPEC_DIGEST", lambda p: append_text(p, "TASK_SPEC.md", "\n"), ("task_spec",), False, 1),
        ("provenance_modified", "PROVENANCE_LOCK",
         raw_edit(lambda o: o["ant_router_provenance"].update({"task_modified": True})), nothing, False, 1),
        ("citation_dropped", "PRIOR_ART_N0_LOCK", raw_edit(lambda o: o["citations"].pop()), nothing, False, 1),
        ("mangled_arxiv", "PRIOR_ART_N0_LOCK", lambda p: append_text(p, "README.md", "arXiv:" + BANNED_ARXIV + "\n"),
         nothing, False, 1),
        ("duplicate_case", "DUPLICATE_CASE_ID",
         raw_edit(lambda o: put(o, ["base_cases", 4], dict(o["base_cases"][0]))), nothing, False, 1),
        ("kernel_query", "OBSTRUCTION", set_in("s1_obstruction_d6_m5_k3_r3", ["kernel_queries", 0, 0], "5"),
         nothing, False, 1),
        ("tri_flag", "TRI_DICHOTOMY", set_in("s1_tri_coord_only", ["reenc"], 1), nothing, False, 1),
        ("subset_claim", "SUBSET_OBSTRUCTION", set_in("s1_subset_d3_m3_k2_r1", ["finite_subset_code_exists"], 1),
         nothing, False, 1),
        ("residual_shrunk", "UNIFORM_CONSTRUCTION", set_in("s2_d6k2", ["rho", 0], "0"), nothing, False, 1),
        ("basis_not_maximal", "UNIFORM_CONSTRUCTION",
         set_in("s2_d6k3", ["sign_basis"], [[1, 1, 1, 1]] * 4), nothing, False, 1),
        ("threshold_moved", "PLANAR_CONSTANT", set_in("s3_wide_spread", ["beta"], "0"), nothing, False, 1),
        ("diamond_bound", "DIAMOND_LOWER", set_in("s3_diamond_m5", ["lower_bound"], "3"), nothing, False, 1),
        ("helly_flag", "HELLY_IFF", set_in("s4_helly_neg_pair", ["contained"], 1), nothing, False, 1),
        ("refuted_coord_bound", "JD_SEPARATION", set_in("s4_jd_d4", ["table", 0, "coord_lower"], 4), nothing, False, 1),
        ("decoy_survives", "DECOY_COLLAPSE",
         set_in("s4_helly_pos_tight", ["rho", 1], "3"), nothing, True, 1),
        ("decoy_zero_shift", "DECOY_SILENCE",
         raw_edit(lambda o: o["decoy_cases"][0].update({"shift": 0, "inverse_shift": 0})), nothing, False, 1),
        ("decoy_wrong_field", "DECOY_SILENCE",
         raw_edit(lambda o: o["decoy_cases"][0].update({"path": ["k"], "shift": -1, "inverse_shift": 1})), nothing, False, 1),
        ("decoy_wrong_property", "DECOY_SILENCE",
         raw_edit(lambda o: o["decoy_cases"][0].update({"shift": -1, "inverse_shift": 1})), nothing, False, 1),
        ("equiv_wrong_coverage", "EQUIVARIANCE",
         raw_edit(lambda o: o["equivariance_cases"][arm][0].update({"base_case_id": "s2_d6k2"})), nothing, True, 1),
        ("equiv_noop_copy", "EQUIVARIANCE", raw_edit(untransformed), nothing, True, 1),
        ("equiv_duplicate_rows", "EQUIVARIANCE", raw_edit(duplicate_rows), nothing, True, 1),
        ("equiv_homothety_bad", "EQUIVARIANCE",
         raw_edit(lambda o: put(o, ["equivariance_cases", "rational_homothety_x64", 0, "rho", 0], "999")),
         nothing, True, 1),
        ("control_broken", "POSITIVE_CONTROL", raw_edit(drop_control), nothing, True, 1),
        ("frame_manifest_spoof", "FRAME_PARITY",
         raw_edit(lambda o: o["frame_manifest"].update({"positive_control_count": 5})), nothing, True, 1),
        ("slot_reenc_for_subset", "REENC_VS_SUBSET_SCOPE", swap_slot("REENC_VS_SUBSET_SCOPE"), nothing, False, 1),
        ("slot_sparse_for_full", "SPARSE_VS_FULL_SCOPE", swap_slot("SPARSE_VS_FULL_SCOPE"), nothing, False, 1),
        ("slot_support_for_area", "PLANAR_SUPPORT_VS_AREA_SCOPE", swap_slot("PLANAR_SUPPORT_VS_AREA_SCOPE"),
         nothing, False, 1),
        ("slot_rank1_for_general", "RANK1_HELLY_VS_GENERAL_SCOPE", swap_slot("RANK1_HELLY_VS_GENERAL_SCOPE"),
         nothing, False, 1),
        # In each pair the labels stay right. First the claimed slot is made false, then the forbidden one true.
        ("math_reenc_not_finite", "REENC_VS_SUBSET_SCOPE",
         set_witness("REENC_VS_SUBSET_SCOPE", {"rho": ["1", "0"]}), nothing, False, 1),
        ("math_shared_subset_works", "REENC_VS_SUBSET_SCOPE",
         set_witness("REENC_VS_SUBSET_SCOPE", {"G": [["1", "0"], ["1", "0"]], "H": [["1"], ["1"]]}), nothing, False, 1),
        ("math_two_sparse_not_exact", "SPARSE_VS_FULL_SCOPE",
         set_witness("SPARSE_VS_FULL_SCOPE", {"rho": ["2", "1", "1"]}), nothing, False, 1),
        ("math_all_queries_exact", "SPARSE_VS_FULL_SCOPE",
         set_witness("SPARSE_VS_FULL_SCOPE", {"G": [["1"], ["1"], ["1"]], "rho": ["0", "0", "0"]}), nothing, False, 1),
        ("math_one_sparse_witness", "SPARSE_VS_FULL_SCOPE",
         set_witness("SPARSE_VS_FULL_SCOPE", {"G": [["1"], ["1"]], "H": [["0"], ["0"]], "rho": ["1", "1"], "k": 1}), nothing, False, 1),
        ("math_support_value_wrong", "PLANAR_SUPPORT_VS_AREA_SCOPE",
         set_witness("PLANAR_SUPPORT_VS_AREA_SCOPE", {"kappa": "3"}), nothing, False, 1),
        ("math_area_value_equal", "PLANAR_SUPPORT_VS_AREA_SCOPE",
         set_witness("PLANAR_SUPPORT_VS_AREA_SCOPE", {"G": [["1", "0"], ["0", "1"]], "H": [["1"], ["0"]], "rho": ["0", "1"], "kappa": "1"}),
         nothing, False, 1),
        ("math_rank_one_not_enclosed", "RANK1_HELLY_VS_GENERAL_SCOPE",
         set_witness("RANK1_HELLY_VS_GENERAL_SCOPE", {"rho": ["0", "1", "1"]}), nothing, False, 1),
        ("math_refuter_encloses", "RANK1_HELLY_VS_GENERAL_SCOPE",
         set_witness("RANK1_HELLY_VS_GENERAL_SCOPE", {"refuter": {"G": [["1", "0"], ["0", "1"]], "H": [["1", "0"], ["0", "1"]], "rho": ["0", "0"]}}),
         nothing, False, 1),
        # The next two are valid witnesses except for the one precondition each of them breaks.
        ("math_sparse_k_one", "SPARSE_VS_FULL_SCOPE", set_witness("SPARSE_VS_FULL_SCOPE", {"k": 1}), nothing, False, 1),
        ("math_sparse_d_two", "SPARSE_VS_FULL_SCOPE",
         set_witness("SPARSE_VS_FULL_SCOPE", {"G": [["1"], ["1"]], "H": [["1"], ["1"]], "rho": ["0", "0"]}), nothing, False, 1),
        ("math_planar_segment", "PLANAR_SUPPORT_VS_AREA_SCOPE",
         set_witness("PLANAR_SUPPORT_VS_AREA_SCOPE", {"G": [["1"], ["1"]], "H": [["1"], ["1"]], "rho": ["0", "0"], "kappa": "1"}),
         nothing, False, 1),
        ("math_helly_one_row", "RANK1_HELLY_VS_GENERAL_SCOPE",
         set_witness("RANK1_HELLY_VS_GENERAL_SCOPE", {"G": [["1", "2"]], "H": [["3"]], "rho": ["0"]}), nothing, False, 1),
        # In each of these a larger H makes up for the negative entry, so the widths alone look right.
        ("negative_rho_reenc", "REENC_VS_SUBSET_SCOPE",
         set_witness("REENC_VS_SUBSET_SCOPE", {"H": [["3"], ["3"]], "rho": ["-1", "1"]}), nothing, False, 1),
        ("negative_rho_planar", "PLANAR_SUPPORT_VS_AREA_SCOPE",
         set_witness("PLANAR_SUPPORT_VS_AREA_SCOPE", {"G": [["1", "1"], ["1", "-1"]], "H": [["3"], ["0"]], "rho": ["-1", "2"]}),
         nothing, False, 1),
        ("negative_rho_helly", "RANK1_HELLY_VS_GENERAL_SCOPE",
         set_witness("RANK1_HELLY_VS_GENERAL_SCOPE", {"G": [["1", "0"], ["0", "1"]], "H": [["2"], ["0"]], "rho": ["-1", "1"]}),
         nothing, False, 1),
        ("negative_rho_refuter", "RANK1_HELLY_VS_GENERAL_SCOPE", raw_edit(negative_refuter), nothing, False, 1),
        ("negative_rho_diamond", "INVALID_WITNESS",
         set_fields("s3_diamond_m5", {"H": [["3"], ["0"]], "rho": ["-1", "2"]}), nothing, False, 1),
        ("negative_rho_control", "INVALID_WITNESS",
         raw_edit(lambda o: o["positive_controls"][1].update({"H": [["3"], ["0"]], "rho": ["-1", "2"]})), nothing, False, 1),
        ("threshold_not_least", "PLANAR_CONSTANT",
         set_fields("s3_square", {"beta": "0", "H": [["1"], ["0"]], "rho": ["0", "1"], "kappa": "1"}), nothing, False, 1),
        ("zero_matrix_distortion_zero", "PLANAR_CONSTANT",
         set_fields("s3_trivial_row0_zero", {"G": [["0", "0"], ["0", "0"]], "H": [["0"], ["0"]], "rho": ["0", "0"], "kappa": "0"}),
         nothing, False, 1),
        ("case_jd_dimension_lost", "CASE_IDENTITY", replace_case("s4_jd_d3", "s4_jd_d10"), nothing, False, 1),
        ("case_helly_as_diamond", "CASE_IDENTITY", replace_case("s4_helly_pos_three", "s3_diamond_m5"), nothing, False, 1),
        ("case_content_repeated", "CASE_IDENTITY", replace_case("s3_square", "s3_near_degenerate"), nothing, False, 1),
        ("case_jd_rank_zero", "CASE_IDENTITY", set_in("s4_jd_d10", ["r"], 0), nothing, False, 1),
        ("case_helly_rank_zero", "CASE_IDENTITY", set_in("s4_helly_pos_three", ["r"], 0), nothing, False, 1),
        ("case_jd_one_sparse", "CASE_IDENTITY", set_in("s4_jd_d10", ["k"], 1), nothing, False, 1),
        ("lean_audit_string", "LEAN_HYGIENE",
         lambda p: edit_text(p, LEAN_SIGNATURES, 'base.startsWith "Exp_"', 'base.startsWith "Disabled_"'), nothing, False, 1),
        ("lean_quoted_import", "LEAN_HYGIENE",
         lambda p: edit_text(p, "lean/ZonotopeRankCliff.lean", "import ", "import \u00abLean\u00bb\nimport "), nothing, False, 1),
        ("lakefile_commented_warning", "LEAN_HYGIENE",
         lambda p: edit_text(p, "lean/lakefile.toml", "warningAsError = true", "warningAsError = false # warningAsError = true"),
         nothing, False, 1),
        ("axiom_order_swapped", "LEAN_RECEIPT", swap_axiom_targets, nothing, False, 1),
        ("float_from_sys", "FLOAT_FORBIDDEN",
         lambda p: append_text(p, GENERATOR_NAME, "\n\ndef g():\n    import sys\n    return sys.getswitchinterval()\n"),
         nothing, False, 1),
        ("float_guard_is_lambda", "FLOAT_FORBIDDEN",
         lambda p: append_text(p, GENERATOR_NAME, "\n\nno_float = lambda x: 0\n"), nothing, False, 1),
        ("empty_cache_dir", "HYGIENE", lambda p: p.joinpath("src", "__pycache__").mkdir(), nothing, False, 1),
        ("empty_extra_dir", "HYGIENE", lambda p: p.joinpath("data", "extra").mkdir(), nothing, False, 1),
        ("readme_invalid_utf8", "INVALID_UTF8", lambda p: append_bytes(p, "README.md", b"\xff\n"), nothing, False, 1),
        ("lean_unused_module", "LEAN_HYGIENE",
         lambda p: p.joinpath("lean", "ZonotopeRankCliff", "Unused.lean").write_bytes(b"def unusedAudit : Nat := 1\n"),
         nothing, False, 1),
        ("lean_guard_command", "LEAN_HYGIENE",
         lambda p: append_text(p, "lean/ZonotopeRankCliff.lean", "\n#guard 1 == 1\n"), nothing, False, 1),
        ("lean_second_run_cmd", "LEAN_HYGIENE",
         lambda p: append_text(p, LEAN_SIGNATURES, "\nrun_cmd pure ()\n"), nothing, False, 1),
        ("lean_audit_weakened", "LEAN_HYGIENE",
         lambda p: edit_text(p, LEAN_SIGNATURES, "unless total == 1594 &&", "unless total == total &&"), nothing, False, 1),
        ("receipt_trailing_line", "LEAN_RECEIPT",
         lambda p: append_text(p, RECEIPT_NAME, "UNPARSED RECEIPT LINE\n"), nothing, False, 1),
        ("receipt_target_dropped", "LEAN_RECEIPT", drop_axiom_target, nothing, False, 1),
        ("verdict_duplicate_key", "DUPLICATE_KEY",
         lambda p: edit_text(p, VERDICT_NAME, '"eps":', '"eps": "0",\n  "eps":'), ("verdict",), False, 1),
        ("verdict_null", "VERDICT_PARITY", set_bytes(VERDICT_NAME, b"null\n"), ("verdict",), False, 1),
        ("lock_null", "CLAIM_DIGEST", set_bytes(LOCK_NAME, b"null\n"), ("lock",), False, 1),
        ("lock_list", "CLAIM_DIGEST", set_bytes(LOCK_NAME, b"[]\n"), ("lock",), False, 1),
        ("raw_null", "INVALID_WITNESS", set_bytes(RAW_NAME, b"null\n"), nothing, False, 1),
        ("router_null", "PROVENANCE_LOCK", set_bytes(ROUTER_NAME, b"null\n"), nothing, False, 1),
        ("lock_float", "FLOAT_FORBIDDEN",
         lambda p: edit_text(p, LOCK_NAME, '"expected_total_frames": 100', '"expected_total_frames": 100.0'), ("lock",), False, 1),
        ("router_reduced", "PROVENANCE_LOCK", reduce_router, nothing, False, 1),
        ("readme_formula", "README_PARITY",
         lambda p: edit_text(p, "README.md", "R + (R + 1) * (2^n", "R + (R + 2) * (2^n"), nothing, False, 1),
        ("vendor_tampered", "VENDOR_DIGEST_MISMATCH",
         lambda p: append_text(p, "vendor/counterfactual_harness/gates.py", "\n# tampered\n"), ("vendor",), False, 1),
        ("lean_sorry", "LEAN_HYGIENE",
         lambda p: append_text(p, "lean/ZonotopeRankCliff.lean", "\ntheorem faultStub : True := by sorry\n"),
         nothing, False, 1),
        ("lean_eval_after_comment_string", "LEAN_HYGIENE",
         lambda p: append_text(p, "lean/ZonotopeRankCliff.lean", '\ndef faultText : String := "/-"\n#eval 1\n'),
         nothing, False, 1),
        ("receipt_choice", "LEAN_RECEIPT",
         lambda p: append_text(p, RECEIPT_NAME, "'fault' depends on axioms: [Classical.choice]\n"), nothing, False, 1),
        ("lean_bytes", "LEAN_DIGEST", lambda p: append_text(p, "lean/ZonotopeRankCliff.lean", "\n-- edit\n"),
         ("lean",), False, 1),
        ("audit_n0_flipped", "AUDIT_LOG_INTEGRITY",
         lambda p: flip_audit_row(p, "Z1A-G02", "N0", "OPEN"), nothing, False, 1),
        ("audit_falsified_reopened", "FALSIFIED_REOPEN",
         lambda p: flip_audit_row(p, "Z1A-G08", "FALSIFIED", "VERIFIED"), nothing, False, 1),
        ("audit_bytes", "AUDIT_LOG_DIGEST", lambda p: append_text(p, "AUDIT_LOG.md", "\n"), ("audit",), False, 1),
        ("readme_bytes", "README_PARITY", lambda p: append_text(p, "README.md", "\n"), ("readme",), False, 1),
        ("lock_claim_weakened", "CLAIM_DIGEST",
         lock_edit(lambda o: o["public_claims"][0].update({"statement": "weaker"})), ("lock",), False, 1),
        ("helper_source_changed", "DEPENDENCY_DIGEST",
         lambda p: edit_text(p, VERIFIER_NAME, "def ceil_div(a, b):\n    return (a + b - 1) // b",
                             "def ceil_div(a, b):\n    return (a + b + 0 - 1) // b"), ("lock",), False, 1),
        ("verdict_corrupted", "VERDICT_PARITY", lambda p: edit_text(p, VERDICT_NAME, '"1/20"', '"1/10"'),
         ("verdict",), False, 1),
    ] + [
        # The reversed shift causes the same finding, so only the pinned value can refuse it.
        (f"decoy_reversed_{label}", "DECOY_SILENCE", set_shift(label, shift, inverse), nothing, False, 1)
        for label, shift, inverse in (
            ("dc03", -1, 1), ("dc04", "1/1000000", "-1/1000000"), ("dc05", "1/97", "-1/97"), ("dc08", "1/13", "-1/13"),
            ("dc09", "1/100", "-1/100"), ("dc11", 2, -2), ("dc12", -1, 1))
    ]


def flip_audit_row(root, ident, old, new):
    path = root.joinpath("AUDIT_LOG.md")
    lines = path.read_text(encoding="utf-8").split("\n")
    hits = 0
    for i, line in enumerate(lines):
        if line.lstrip().startswith("|") and split_row(line)[0].strip("`* ") == ident:
            lines[i] = re.sub(r"\|\s*" + old + r"\s*\|", f"| {new} |", line, count=1)
            hits += 1
    if hits != 1:
        raise RuntimeError(f"fault setup: audit row {ident}")
    path.write_text("\n".join(lines), encoding="utf-8")


def manifest_fault(root):
    path = root.joinpath("SHA256SUMS")
    lines = path.read_text(encoding="utf-8").split("\n")
    path.write_text("\n".join(lines[1:]), encoding="utf-8")


def run_fault_tests(root):
    root = Path(root).resolve()
    code, clean = run_verification(root)
    if code != 0:
        return {"fault_test_all_caught": False, "caught": 0, "total": 0, "baseline_errors": clean["errors"], "cases": []}
    cases = fault_cases() + [
        ("manifest_line_dropped", "MANIFEST_MISMATCH", manifest_fault, ("manifest",), False, 1),
        ("manifest_invalid_utf8", "INVALID_UTF8", lambda p: append_bytes(p, "SHA256SUMS", b"\xff\n"), ("manifest",), False, 1),
    ]
    rows = []
    for name, expected, mutate, skip, zero_score, expected_code in cases:
        with tempfile.TemporaryDirectory(prefix="z1a_fault_") as scratch:
            copy = Path(scratch).resolve().joinpath("study")
            shutil.copytree(root, copy, symlinks=True, ignore=shutil.ignore_patterns(".lake", "__pycache__"))
            try:
                if "manifest" in skip or expected == "CS33_NO_INPUT":
                    mutate(copy)
                    pins = None
                elif "lock" in skip or "verdict" in skip:
                    mutate(copy)
                    write_manifest(copy)
                    pins = None
                else:
                    mutate(copy)
                    pins = reseal(copy, skip)
                got, res = run_verification(copy, pins=pins)
            except (RuntimeError, VerifyError, OSError, StopIteration) as exc:
                rows.append({"case": name, "caught": False, "expected_kind": expected, "setup_error": str(exc)[:200]})
                continue
        kinds = res["error_kinds"]
        detail = EXPECTED_DETAILS.get(name, "")
        caught = got == expected_code and kinds == [expected] and any(detail in e["detail"] for e in res["errors"])
        if zero_score:
            grade = res.get("verdict_grade", {})
            caught = caught and grade.get("all_gates_passed") is False and grade.get("final_score") == "0.000000000000"
        rows.append({"case": name, "caught": caught, "expected_kind": expected, "actual_kinds": kinds,
                     "expected_rc": expected_code, "actual_rc": got})
    caught = sum(1 for r in rows if r["caught"])
    return {
        "fault_test_all_caught": caught == len(rows) == FAULT_COUNT,
        "caught": caught, "total": len(rows),
        "distinct_kinds": len({r["expected_kind"] for r in rows}), "cases": rows,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=DEFAULT_ROOT)
    parser.add_argument("--out-json", type=Path, default=None)
    parser.add_argument("--fault-test", action="store_true")
    parser.add_argument("--check-upstream-harness", type=Path, default=None, metavar="DIR")
    args = parser.parse_args()
    if args.fault_test:
        report = run_fault_tests(args.root)
        code = 0 if report["fault_test_all_caught"] else 1
    else:
        code, report = run_verification(args.root, upstream=args.check_upstream_harness)
    text = dumps(report)
    if args.out_json is not None:
        args.out_json.write_text(text, encoding="utf-8")
    else:
        sys.stdout.write(text)
    return code


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""Controlled 6-Arm Empirical SM_86 Neural Architecture Ablation for weft-loom#104.

Trains and evaluates parameter-matched, step-matched PyTorch neural models across
8 paired seeds (101..808) on the shared 1,797-row multilingual benchmark fixture
(ar, en, ja, tr + held-out sw, unseen worlds, held-out nested_passive) plus:
  - a 64-row clause-permuted multi-hop generalization split (testing true graph
    traversal vs positional entity-slot memorization),
  - a 64-row 2-hop compositional passive OOD split (testing reasoning-time vs
    output-only residual integration under unseen 'taughtby' morphology), and
  - a live negation-deletion re-parse intervention.

Arms tested (matched parameters within <=1.5%, matched AdamW steps & batch order):
  - arm_a_invariant_only      (#104 Arm B: C only, R discarded before core)
  - arm_b_output_residual     (#104 Arm C: core on C only, R read only at output head)
  - arm_c_adaptive_residual   (#104 Arm D: learned collision-impurity gate fetches top-k R into core)
  - arm_d1_dual_cross_attn    (#104 Arm E1: norm-conserving sigmoid-gated dual stream)
  - arm_d2_dual_split_gdn     (#104 Arm E2: 4-chunk split-stream RoPE numerator / unrotated Z GDN)
  - arm_e_nongraph_latent     (#104 Arm F: unstructured continuous latent bottleneck, same budget)
  - arm_f_token_transformer   (#104 Arm A: ordinary RoPE token transformer baseline)
  - ctrl_shuffled_graph       (#104 Null topology control: Arm C with permuted graph edges)

Safety & Hygiene:
  - ZERO bare asserts (explicit require() checks).
  - WEIGHTS=0 (zero checkpoints written to disk; models freed in RAM with 0 B VRAM leak).
  - Live zero-gold-leakage adversarial mutation test on all arms.
  - Timings scoped as UNCONTROLLED_LAPTOP_NOT_CLAIMED.
"""

from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import gc
import hashlib
import json
import math
from pathlib import Path
import random
import time
from typing import Any

import torch
import torch.nn as nn
import torch.nn.functional as F


class Weft104AblationError(RuntimeError):
    """Raised when a leakage, parameter-matching, or VRAM teardown gate fails."""


def require(cond: bool, msg: str) -> None:
    if not cond:
        raise Weft104AblationError(msg)


DEFAULT_SEEDS: tuple[int, ...] = (101, 202, 303, 404, 505, 606, 707, 808)
FIXED_ANSWERS: tuple[str, ...] = (
    "1",
    "2",
    "3",
    "4",
    "5",
    "6",
    "7",
    "ALL_UNSEALED",
    "BASE",
    "CAUSATIVE",
    "HEARSAY",
    "NEG",
    "NO",
    "SOME_UNSEALED",
    "UNCERTAIN",
    "WITNESSED",
    "YES",
    "L0",
    "L1",
    "L2",
    "L3",
)
FIXED_ANS_TO_IDX: dict[str, int] = {a: i for i, a in enumerate(FIXED_ANSWERS)}
NUM_FIXED = len(FIXED_ANSWERS)  # 21
MAX_ENTITIES = 6  # slots 21..26 -> ENT_0..ENT_5
MAX_SURF_LEN = 512
MAX_QUERY_LEN = 16
CONCEPT_NODES = 12  # [GLOBAL, QUERY, BIND, QUOTE, ORDER_PREFIX, NUM, ENT0..ENT5]
MAX_CLAUSE_PAIRS = 8
TOP_K_RESIDUAL = 6
CHAR_BUCKETS = 128
D_MODEL = 48
NEGATION_TOKENS = {"not", "ليس", "degil", "nai", "لا", "غير", "bukan", "si", "ない"}


def is_entity_name(tok: str) -> bool:
    """Deployable surface rule for capitalized 5-letter CVCVC proper names."""
    if len(tok) != 5 or not tok.isascii() or not tok[0].isupper():
        return False
    for ch in tok[1:]:
        if not ("a" <= ch <= "z"):
            return False
    cons = set("bdfghklmnprstvwz")
    vows = set("aeiou")
    low = tok.lower()
    return (
        low[0] in cons
        and low[1] in vows
        and low[2] in cons
        and low[3] in vows
        and low[4] in cons
    )


def strip_world_prefix(tokens: list[str]) -> list[str]:
    if tokens and len(tokens[0]) == 3 and tokens[0][0] == "w" and tokens[0][1:].isdigit():
        return tokens[1:]
    return tokens


def char_ngrams_hash(tok: str, buckets: int = CHAR_BUCKETS) -> list[int]:
    """Hash boundary prefix/suffix morphemes + interior trigrams into 1..buckets (0 = PAD)."""
    low = tok.lower()
    grams: list[str] = [
        f"^{low[:2]}",
        f"^{low[:3]}",
        f"{low[-2:]}$",
        f"{low[-3:]}$",
    ]
    if len(low) >= 3:
        step = max(1, (len(low) - 2) // 4)
        for i in range(0, len(low) - 2, step):
            if len(grams) >= 8:
                break
            grams.append(low[i : i + 3])
    out: list[int] = []
    for g in grams[:8]:
        h = 2166136261
        for ch in g:
            h ^= ord(ch)
            h = (h * 16777619) & 0xFFFFFFFF
        out.append((h % buckets) + 1)
    return out


def build_train_compositional_curriculum(
    train_vocab: set[str],
    train_entities_pool: list[tuple[str, str, str, str, str]],
) -> list[dict[str, Any]]:
    """Build deterministic train-only relational curriculum using ONLY train vocab & entities.

    Breaks positional entity-slot shortcuts on multi-hop chains by permuting parent
    clause presentation orders across (ar, en, ja, tr), and teaches active + in-vocab
    2-word passive ('taught' / 'taught by') composition with 1-hop and 2-hop teacher
    queries using strictly in-vocabulary words from train_worlds (ZERO 'taughtby',
    ZERO 'met', ZERO 'unseen', ZERO Swahili, ZERO test-world entity names).
    """
    parent_word = {"ar": "والد", "en": "parent", "ja": "親", "tr": "ebeveyn"}
    perms_4 = [
        (0, 1, 2, 3),
        (3, 2, 1, 0),
        (2, 0, 3, 1),
        (1, 3, 0, 2),
        (3, 0, 2, 1),
        (1, 2, 3, 0),
        (2, 3, 1, 0),
        (0, 2, 1, 3),
    ]
    aux_rows: list[dict[str, Any]] = []
    idx = 0

    # Part A: Clause-permuted multi-hop parent chains across ar, en, ja, tr (192 rows)
    for w_i, ents in enumerate(train_entities_pool[:6]):
        e0, e1, e2, e3, e4 = ents
        base_edges = [(e0, e1), (e1, e2), (e2, e3), (e3, e4)]
        for p_i, perm in enumerate(perms_4):
            lg = ("ar", "en", "ja", "tr")[p_i % 4]
            pw = parent_word[lg]
            clauses = [f"{base_edges[k][0]} {pw} {base_edges[k][1]} ." for k in perm]
            surf = f"w0{w_i} " + " ".join(clauses)
            for hop_k, gold in ((1, e3), (2, e2)):
                idx += 1
                q_txt = f"Who is hop {hop_k} above {e4} ?"
                aux_rows.append(
                    {
                        "align_group_id": f"aux_perm_hop.{w_i}.{p_i}.{hop_k}",
                        "composition_family": f"aux_perm_hop_d{hop_k}",
                        "gold_answer": gold,
                        "lang": lg,
                        "query_text": q_txt,
                        "requires_residual": False,
                        "seq_len_bucket": 16,
                        "split": "train_aux",
                        "surface_text": surf,
                        "target_lang": lg,
                        "task_family": "multi_hop_recall",
                    }
                )

    # Part B: In-vocabulary active ('taught') & 2-token passive ('taught by') 1-hop & 2-hop
    # teacher queries on train entities ONLY (192 rows)
    for w_i, ents in enumerate(train_entities_pool[:6]):
        m1, t1, m2, t2, _ = ents
        for swap_p in (False, True):
            for passive_two_tok in (False, True):
                for dir_b in (0, 1):
                    p_clauses = [f"{m1} parent {t1} .", f"{m2} parent {t2} ."]
                    if swap_p:
                        p_clauses.reverse()
                    if dir_b == 0:
                        teacher, student, mentor = t2, t1, m2
                    else:
                        teacher, student, mentor = t1, t2, m1
                    if passive_two_tok:
                        t_clause = f"{student} taught by {teacher} ."
                    else:
                        t_clause = f"{teacher} taught {student} ."

                    # 1-hop teacher identification ("Who is the teacher ?")
                    idx += 1
                    surf_1 = f"w0{w_i} {t_clause}"
                    aux_rows.append(
                        {
                            "align_group_id": f"aux_teach1.{idx}",
                            "composition_family": "aux_teacher_1hop",
                            "gold_answer": teacher,
                            "lang": "en",
                            "query_text": "Who is the teacher ?",
                            "requires_residual": False,
                            "seq_len_bucket": 16,
                            "split": "train_aux",
                            "surface_text": surf_1,
                            "target_lang": "en",
                            "task_family": "relational_reasoning",
                        }
                    )
                    # 2-hop parent-of-teacher ("Who is hop 1 above the teacher ?")
                    # Put teaching clause FIRST so teacher is in {ENT_0, ENT_1} while mentor
                    # alternates equiprobably between ENT_2 and ENT_3 across swap_p!
                    for repeat_i in (0, 1):
                        idx += 1
                        seq_c = [t_clause] + p_clauses
                        surf_2 = f"w0{w_i} " + " ".join(seq_c)
                        aux_rows.append(
                            {
                                "align_group_id": f"aux_teach2.{idx}.{repeat_i}",
                                "composition_family": "aux_teacher_2hop",
                                "gold_answer": mentor,
                                "lang": "en",
                                "query_text": "Who is hop 1 above the teacher ?",
                                "requires_residual": False,
                                "seq_len_bucket": 16,
                                "split": "train_aux",
                                "surface_text": surf_2,
                                "target_lang": "en",
                                "task_family": "relational_reasoning",
                            }
                        )

    # Verify strict zero-OOV / zero-heldout-token invariance
    forbidden = {"taughtby", "met", "one", "unseen", "passive", "via", "was"}
    for r in aux_rows:
        for tok in strip_world_prefix(r["surface_text"].split()) + r["query_text"].split():
            require(tok not in forbidden, f"Forbidden held-out token {tok} in train curriculum")
            if not is_entity_name(tok):
                require(tok in train_vocab, f"Aux token {tok} missing from train_worlds vocab")
    return aux_rows


def build_permuted_hop_test_split() -> list[dict[str, Any]]:
    """64 unseen-world clause-permuted dispersed multi-hop items (L up to ~235 across chunks)."""
    test_chains = [
        ("Dobab", "Fobab", "Gobab", "Hobab", "Vukeb"),
        ("Kobab", "Lobab", "Mobab", "Nobab", "Zukeb"),
        ("Pobab", "Robab", "Sobab", "Tobab", "Wukeb"),
        ("Bubab", "Dubab", "Fubab", "Gubab", "Tukeb"),
    ]
    perms = [
        (2, 0, 3, 1),
        (3, 1, 0, 2),
        (1, 3, 2, 0),
        (3, 2, 1, 0),
    ]
    parent_word = {"ar": "والد", "en": "parent", "ja": "親", "tr": "ebeveyn"}
    filler_by_lang = {
        "ar": "tayr ghanna .",
        "en": "bird sang .",
        "ja": "tori naita .",
        "tr": "kus otuyor .",
    }
    filler_counts = (0, 6, 16, 24)
    items: list[dict[str, Any]] = []
    idx = 0
    for w_i, (e0, e1, e2, e3, e4) in enumerate(test_chains):
        edges = [(e0, e1), (e1, e2), (e2, e3), (e3, e4)]
        for p_i, perm in enumerate(perms):
            for lg_i, lg in enumerate(("ar", "en", "ja", "tr")):
                hop_k = 1 if (p_i % 2 == 0) else 2
                gold = e3 if hop_k == 1 else e2
                pw = parent_word[lg]
                f_unit = filler_by_lang[lg]
                f_rep = filler_counts[(p_i + lg_i) % 4]
                inter_filler = (" " + " ".join([f_unit] * f_rep)) if f_rep > 0 else ""
                pieces = [f"{edges[k][0]} {pw} {edges[k][1]} .{inter_filler}" for k in perm]
                surf = f"w8{w_i} " + " ".join(pieces)
                idx += 1
                items.append(
                    {
                        "align_group_id": f"permhop.{w_i}.{p_i}.{hop_k}",
                        "composition_family": f"perm_hop_d{hop_k}",
                        "gold_answer": gold,
                        "item_id": f"PERMHOP-{idx:03d}",
                        "lang": lg,
                        "query_text": f"Who is hop {hop_k} above {e4} ?",
                        "requires_residual": False,
                        "seq_len_bucket": len(surf.split()),
                        "split": "test_permuted_hop",
                        "surface_text": surf,
                        "target_lang": lg,
                        "task_family": "multi_hop_recall",
                    }
                )
    require(len(items) == 64, "Expected 64 permuted multi-hop items")
    return items


def build_ood_2hop_passive_split() -> list[dict[str, Any]]:
    """Construct 64 held-out 2-hop compositional passive items (0 training overlap).

    Combines two parent clauses (swapped across orders) with the held-out fused
    morphological passive clause ('e1 met one taughtby e2 .') and asks
    'Who is hop 1 above the teacher ?'. Answering requires BOTH decoding the unseen
    morphological residual 'taughtby' AND traversing the directed parent graph edge.
    """
    names_pool = [
        ("Dobab", "Fobab", "Kobab", "Lobab"),
        ("Pobab", "Robab", "Tobab", "Vobab"),
        ("Bobab", "Gobab", "Mobab", "Nobab"),
        ("Subab", "Tubab", "Bubab", "Zubab"),
    ]
    items: list[dict[str, Any]] = []
    idx = 0
    for w_i, (m1, e1, m2, e2) in enumerate(names_pool):
        for swap_mentors in (False, True):
            for passive_dir in (0, 1):
                for filler_reps in (0, 12, 40, 80):
                    idx += 1
                    # Teaching clause placed FIRST so candidate teachers are ENT_0/ENT_1, while
                    # swap_mentors flips mentor between ENT_2 and ENT_3 (0 positional shortcut!)
                    if passive_dir == 0:
                        t_clause = f"{e1} met one taughtby {e2} ."
                        gold = m2
                    else:
                        t_clause = f"{e2} met one taughtby {e1} ."
                        gold = m1
                    p_clauses = [
                        f"{m1} parent {e1} .",
                        f"{m2} parent {e2} .",
                    ]
                    if swap_mentors:
                        p_clauses.reverse()
                    clauses = [t_clause] + p_clauses
                    filler = " ".join(["bird sang ."] * filler_reps)
                    surf = f"w9{w_i} " + " ".join(clauses)
                    if filler:
                        surf = surf + " " + filler
                    toks = surf.split()
                    items.append(
                        {
                            "align_group_id": f"ood2hop.{idx}",
                            "composition_family": "ood_2hop_passive",
                            "diagnostic_gold_C": {"unused": True},
                            "diagnostic_gold_R": {"unused": True},
                            "gold_answer": gold,
                            "gold_answer_concept": gold,
                            "hop_depth": 2,
                            "item_id": f"OOD2HOP-{idx:03d}",
                            "lang": "en",
                            "query_text": "Who is hop 1 above the teacher ?",
                            "requires_residual": True,
                            "seq_len_bucket": len(toks),
                            "split": "test_ood_2hop_passive",
                            "surface_text": surf,
                            "target_lang": "en",
                            "task_family": "relational_reasoning",
                        }
                    )
    require(len(items) == 64, "Expected 64 OOD 2-hop passive items")
    return items


class DeployablePreprocessor:
    """Zero-gold-leakage deployable vocabulary and tensorizer fit ONLY on train_worlds."""

    DEPLOYABLE_KEYS = (
        "surface_text",
        "query_text",
        "lang",
        "target_lang",
    )

    def __init__(self, train_rows: list[dict[str, Any]]) -> None:
        tok_counts: Counter[str] = Counter()
        langs: set[str] = set()
        for row in train_rows:
            s_toks = strip_world_prefix(row["surface_text"].split())
            q_toks = row["query_text"].split()
            langs.add(row["lang"])
            langs.add(row["target_lang"])
            for t in s_toks + q_toks:
                if not is_entity_name(t):
                    tok_counts[t] += 1
        specials = ["<PAD>", "<UNK>"] + [f"<ENT_{i}>" for i in range(MAX_ENTITIES)]
        vocab_list = specials + [t for t, _ in sorted(tok_counts.items())]
        self.tok2id = {t: i for i, t in enumerate(vocab_list)}
        self.id2tok = vocab_list
        self.lang2id = {l: i + 1 for i, l in enumerate(sorted(langs))}
        self.tok_counts = tok_counts
        self.period_id = self.tok2id.get(".", -99)

    def sanitize_deployable_view(self, row: dict[str, Any]) -> dict[str, str]:
        return {k: str(row[k]) for k in self.DEPLOYABLE_KEYS}

    def encode_item(
        self,
        view: dict[str, str],
        gold_answer: str | None = None,
    ) -> dict[str, Any]:
        s_raw = strip_world_prefix(view["surface_text"].split())[:MAX_SURF_LEN]
        q_raw = view["query_text"].split()[:MAX_QUERY_LEN]

        entities: list[str] = []
        for t in s_raw + q_raw:
            if is_entity_name(t) and t not in entities and len(entities) < MAX_ENTITIES:
                entities.append(t)
        ent_map = {name: i for i, name in enumerate(entities)}

        def map_tok(t: str) -> int:
            if t in ent_map:
                return self.tok2id[f"<ENT_{ent_map[t]}>"]
            return self.tok2id.get(t, 1)  # 1 = <UNK>

        s_ids = [map_tok(t) for t in s_raw]
        q_ids = [map_tok(t) for t in q_raw]

        s_concept_ids: list[int] = []
        in_quote = False
        quote_mask: list[int] = []
        ent_slot_at_pos: list[int] = []
        unk_mask: list[int] = []
        s_ngrams: list[list[int]] = []

        for t in s_raw:
            if t == '"':
                in_quote = not in_quote
                s_concept_ids.append(map_tok(t))
                quote_mask.append(1)
            elif in_quote and t not in ent_map:
                # Verbatim quoted surface string belongs strictly to R, masked to <UNK> in C
                s_concept_ids.append(1)
                quote_mask.append(1)
            else:
                s_concept_ids.append(map_tok(t))
                quote_mask.append(0)

            ent_slot_at_pos.append(ent_map.get(t, -1))
            is_unk = (t not in ent_map) and (t not in self.tok2id)
            unk_mask.append(1 if (is_unk or (in_quote and t != '"')) else 0)
            grams = char_ngrams_hash("<ENT>" if t in ent_map else t)
            s_ngrams.append((grams + [0] * 8)[:8])

        q_ngrams = [
            (char_ngrams_hash("<ENT>" if t in ent_map else t) + [0] * 8)[:8]
            for t in q_raw
        ]

        clause_id = 0
        pos_clause: list[int] = []
        for t in s_raw:
            pos_clause.append(clause_id)
            if t == ".":
                clause_id += 1

        # Pre-extract up to MAX_CLAUSE_PAIRS ordered intra-clause entity pairs (O(L) scan on CPU)
        # Each entry: [u*6 + v, i_prev, i_next, j_prev, j_next, valid_flag]
        n_s = len(s_raw)
        clause_ent_positions: dict[int, list[tuple[int, int]]] = defaultdict(list)
        for pos_i in range(n_s):
            u_sl = ent_slot_at_pos[pos_i]
            if u_sl >= 0 and quote_mask[pos_i] == 0:
                clause_ent_positions[pos_clause[pos_i]].append((pos_i, u_sl))

        pair_tuples: list[list[int]] = []
        for ent_list in clause_ent_positions.values():
            for idx_a in range(len(ent_list)):
                for idx_b in range(idx_a + 1, len(ent_list)):
                    pi, us = ent_list[idx_a]
                    pj, vs = ent_list[idx_b]
                    if us != vs and len(pair_tuples) < MAX_CLAUSE_PAIRS:
                        i_prev = pi - 1 if pi > 0 else pi
                        i_next = pi + 1 if (pi + 1) < n_s else pi
                        j_prev = pj - 1 if pj > 0 else pj
                        j_next = pj + 1 if (pj + 1) < n_s else pj
                        pair_tuples.append([us * MAX_ENTITIES + vs, i_prev, i_next, j_prev, j_next, 1])
        while len(pair_tuples) < MAX_CLAUSE_PAIRS:
            pair_tuples.append([0, 0, 0, 0, 0, 0])

        target_idx = -1
        if gold_answer is not None:
            if gold_answer in FIXED_ANS_TO_IDX:
                target_idx = FIXED_ANS_TO_IDX[gold_answer]
            elif gold_answer in ent_map:
                target_idx = NUM_FIXED + ent_map[gold_answer]
            else:
                for pos_i, tok_str in enumerate(s_raw):
                    if tok_str == gold_answer:
                        target_idx = NUM_FIXED + MAX_ENTITIES + pos_i
                        break

        return {
            "s_raw": s_raw,
            "q_raw": q_raw,
            "entities": entities,
            "s_ids": s_ids,
            "s_concept_ids": s_concept_ids,
            "q_ids": q_ids,
            "s_ngrams": s_ngrams,
            "q_ngrams": q_ngrams,
            "quote_mask": quote_mask,
            "ent_slot_at_pos": ent_slot_at_pos,
            "unk_mask": unk_mask,
            "pos_clause": pos_clause,
            "pair_tuples": pair_tuples,
            "lang_id": self.lang2id.get(view["lang"], 0),
            "target_lang_id": self.lang2id.get(view["target_lang"], 0),
            "s_len": max(1, len(s_ids)),
            "q_len": max(1, len(q_ids)),
            "target_idx": target_idx,
        }


def collate_batch_fast(items: list[dict[str, Any]], device: torch.device) -> dict[str, Any]:
    """Assemble batch on CPU in single contiguous buffers, then move to GPU in 14 H2D transfers."""
    bsz = len(items)
    max_s = max(x["s_len"] for x in items)
    max_q = max(x["q_len"] for x in items)

    s_ids = torch.zeros((bsz, max_s), dtype=torch.long)
    s_c_ids = torch.zeros((bsz, max_s), dtype=torch.long)
    s_mask = torch.zeros((bsz, max_s), dtype=torch.bool)
    s_ng = torch.zeros((bsz, max_s, 8), dtype=torch.long)
    q_ids = torch.zeros((bsz, max_q), dtype=torch.long)
    q_mask = torch.zeros((bsz, max_q), dtype=torch.bool)
    q_ng = torch.zeros((bsz, max_q, 8), dtype=torch.long)
    ent_pos = torch.full((bsz, max_s), -1, dtype=torch.long)
    quote_m = torch.zeros((bsz, max_s), dtype=torch.float32)
    unk_m = torch.zeros((bsz, max_s), dtype=torch.float32)
    clause_ids = torch.zeros((bsz, max_s), dtype=torch.long)
    pair_tuples = torch.zeros((bsz, MAX_CLAUSE_PAIRS, 6), dtype=torch.long)
    lang_ids = torch.zeros((bsz,), dtype=torch.long)
    tlang_ids = torch.zeros((bsz,), dtype=torch.long)
    targets = torch.full((bsz,), -1, dtype=torch.long)

    for i, it in enumerate(items):
        ls = len(it["s_ids"])
        lq = len(it["q_ids"])
        if ls > 0:
            s_ids[i, :ls] = torch.tensor(it["s_ids"], dtype=torch.long)
            s_c_ids[i, :ls] = torch.tensor(it["s_concept_ids"], dtype=torch.long)
            s_mask[i, :ls] = True
            s_ng[i, :ls] = torch.tensor(it["s_ngrams"], dtype=torch.long)
            ent_pos[i, :ls] = torch.tensor(it["ent_slot_at_pos"], dtype=torch.long)
            quote_m[i, :ls] = torch.tensor(it["quote_mask"], dtype=torch.float32)
            unk_m[i, :ls] = torch.tensor(it["unk_mask"], dtype=torch.float32)
            clause_ids[i, :ls] = torch.tensor(it["pos_clause"], dtype=torch.long)
        if lq > 0:
            q_ids[i, :lq] = torch.tensor(it["q_ids"], dtype=torch.long)
            q_mask[i, :lq] = True
            q_ng[i, :lq] = torch.tensor(it["q_ngrams"], dtype=torch.long)
        pair_tuples[i] = torch.tensor(it["pair_tuples"], dtype=torch.long)
        lang_ids[i] = it["lang_id"]
        tlang_ids[i] = it["target_lang_id"]
        targets[i] = it["target_idx"]

    return {
        "s_ids": s_ids.to(device),
        "s_c_ids": s_c_ids.to(device),
        "s_mask": s_mask.to(device),
        "s_ng": s_ng.to(device),
        "q_ids": q_ids.to(device),
        "q_mask": q_mask.to(device),
        "q_ng": q_ng.to(device),
        "ent_pos": ent_pos.to(device),
        "quote_m": quote_m.to(device),
        "unk_m": unk_m.to(device),
        "clause_ids": clause_ids.to(device),
        "pair_tuples": pair_tuples.to(device),
        "lang_ids": lang_ids.to(device),
        "tlang_ids": tlang_ids.to(device),
        "targets": targets.to(device),
        "max_s": max_s,
        "max_q": max_q,
        "raw_items": items,
    }


def prebuild_eval_batches(
    encoded_items: list[dict[str, Any]],
    raw_rows: list[dict[str, Any]],
    device: torch.device,
    batch_size: int = 64,
) -> list[tuple[dict[str, Any], list[dict[str, Any]], list[dict[str, Any]]]]:
    """Sort eval items by length into compact GPU batches once before the 64-run loop."""
    order = sorted(range(len(encoded_items)), key=lambda idx: encoded_items[idx]["s_len"])
    batches: list[tuple[dict[str, Any], list[dict[str, Any]], list[dict[str, Any]]]] = []
    for st in range(0, len(order), batch_size):
        idxs = order[st : st + batch_size]
        enc_chunk = [encoded_items[i] for i in idxs]
        row_chunk = [raw_rows[i] for i in idxs]
        b_gpu = collate_batch_fast(enc_chunk, device)
        batches.append((b_gpu, enc_chunk, row_chunk))
    return batches


def apply_rope(x: torch.Tensor) -> torch.Tensor:
    """Apply standard rotary position embedding to (B, H, L, D) with even D."""
    _, _, seq_len, dim = x.shape
    half = dim // 2
    pos = torch.arange(seq_len, device=x.device, dtype=x.dtype)
    inv_freq = 1.0 / (100.0 ** (torch.arange(0, half, device=x.device, dtype=x.dtype) / half))
    angles = torch.outer(pos, inv_freq)[None, None, :, :]
    cos_a = torch.cos(angles)
    sin_a = torch.sin(angles)
    x1 = x[..., :half]
    x2 = x[..., half:]
    return torch.cat([x1 * cos_a - x2 * sin_a, x1 * sin_a + x2 * cos_a], dim=-1)


class RMSNorm(nn.Module):
    def __init__(self, dim: int, eps: float = 1e-6) -> None:
        super().__init__()
        self.weight = nn.Parameter(torch.ones(dim))
        self.eps = eps

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        rms = torch.rsqrt(x.pow(2).mean(dim=-1, keepdim=True) + self.eps)
        return x * rms * self.weight


class TransformerBlock(nn.Module):
    def __init__(self, dim: int, heads: int, ffn_dim: int, use_rope: bool = False) -> None:
        super().__init__()
        self.heads = heads
        self.head_dim = dim // heads
        self.use_rope = use_rope
        self.norm1 = RMSNorm(dim)
        self.qkv = nn.Linear(dim, 3 * dim, bias=False)
        self.proj = nn.Linear(dim, dim, bias=False)
        self.norm2 = RMSNorm(dim)
        self.ffn1 = nn.Linear(dim, ffn_dim, bias=True)
        self.ffn2 = nn.Linear(ffn_dim, dim, bias=True)

    def forward(
        self,
        x: torch.Tensor,
        mask: torch.Tensor | None = None,
        adj_bias: torch.Tensor | None = None,
    ) -> torch.Tensor:
        bsz, seq_len, dim = x.shape
        h = self.norm1(x)
        qkv = self.qkv(h).view(bsz, seq_len, 3, self.heads, self.head_dim)
        q, k, v = qkv.unbind(dim=2)
        q = q.transpose(1, 2)
        k = k.transpose(1, 2)
        v = v.transpose(1, 2)
        if self.use_rope:
            q = apply_rope(q)
            k = apply_rope(k)
        scores = torch.matmul(q, k.transpose(-1, -2)) / math.sqrt(self.head_dim)
        if adj_bias is not None:
            scores = scores + adj_bias
        if mask is not None:
            scores = scores.masked_fill(~mask[:, None, None, :], -1e9)
        attn = torch.softmax(scores, dim=-1)
        out = torch.matmul(attn, v).transpose(1, 2).contiguous().view(bsz, seq_len, dim)
        x = x + self.proj(out)
        x = x + self.ffn2(F.gelu(self.ffn1(self.norm2(x))))
        return x


class Weft104UnifiedArmModel(nn.Module):
    """Unified parameter-matched neural family implementing all 6 arms + controls."""

    def __init__(
        self,
        arm_name: str,
        vocab_size: int,
        period_id: int = -99,
        num_langs: int = 8,
        dim: int = D_MODEL,
        ffn_dim: int = 96,
    ) -> None:
        super().__init__()
        self.arm_name = arm_name
        self.dim = dim
        self.ffn_dim = ffn_dim
        self.period_id = period_id

        self.tok_emb = nn.Embedding(vocab_size, dim, padding_idx=0)
        self.char_emb = nn.Embedding(CHAR_BUCKETS + 1, dim, padding_idx=0)
        self.lang_emb = nn.Embedding(num_langs + 2, dim)

        self.salience_scorer = nn.Linear(dim, 1)
        self.slot_queries = nn.Parameter(torch.randn(CONCEPT_NODES, dim) * 0.15)
        self.q_ent_marker = nn.Parameter(torch.randn(dim) * 0.2)
        self.ctx_fusion = nn.Linear(dim * 3, dim, bias=False)
        self.edge_q = nn.Linear(dim, dim // 2, bias=False)
        self.edge_k = nn.Linear(dim, dim // 2, bias=False)
        # O(L) intra-clause ordered entity-pair relation projector -> 4 fwd + 4 rev head biases
        self.clause_pair_rel = nn.Linear(dim * 4, 8, bias=True)

        self.register_buffer(
            "ent_vocab_ids",
            torch.arange(2, 2 + MAX_ENTITIES, dtype=torch.long),
            persistent=False,
        )
        self.register_buffer(
            "shuf_perm12",
            torch.tensor([5, 3, 10, 7, 1, 11, 8, 2, 6, 0, 9, 4], dtype=torch.long),
            persistent=False,
        )

        use_rope_core = arm_name == "arm_f_token_transformer"
        self.block1 = TransformerBlock(dim, heads=4, ffn_dim=ffn_dim, use_rope=use_rope_core)
        self.block2 = TransformerBlock(dim, heads=4, ffn_dim=ffn_dim, use_rope=use_rope_core)

        if arm_name in ("arm_d1_dual_cross_attn", "arm_d2_dual_split_gdn"):
            self.cross_q = nn.Linear(dim, dim, bias=False)
            self.cross_kv = nn.Linear(dim, 2 * dim, bias=False)
            self.cross_gate = nn.Linear(dim, dim, bias=True)
        elif arm_name in ("arm_c_adaptive_residual", "ctrl_shuffled_graph"):
            self.draft_head = nn.Linear(dim * 2, NUM_FIXED + MAX_ENTITIES, bias=False)
            self.gate_net = nn.Sequential(
                nn.Linear(4, 8, bias=True),
                nn.GELU(),
                nn.Linear(8, 1, bias=True),
            )
            self.res_ent_proj = nn.Linear(dim * 2, dim, bias=False)
            self.res_pair_rel = nn.Linear(dim * 4, 8, bias=True)
        elif arm_name == "arm_b_output_residual":
            self.res_ent_proj = nn.Linear(dim * 2, dim, bias=False)
            self.bottleneck_proj = nn.Linear(dim, dim // 2, bias=True)
            self.bottleneck_proj2 = nn.Linear(dim // 2, dim, bias=False)
        else:
            self.bottleneck_proj = nn.Linear(dim, dim, bias=True)
            self.bottleneck_proj2 = nn.Linear(dim, dim, bias=False)

        self.out_norm = RMSNorm(dim)
        self.fixed_cls_head = nn.Linear(dim * 2, NUM_FIXED, bias=True)
        self.ent_cls_head = nn.Linear(dim * 2, MAX_ENTITIES, bias=True)
        self.ent_node_q = nn.Linear(dim * 2, dim, bias=False)
        self.ent_node_k = nn.Linear(dim, dim, bias=False)
        self.ptr_q = nn.Linear(dim * 2, dim, bias=False)
        self.ptr_k = nn.Linear(dim, dim, bias=False)

    def embed_char_only(self, ngrams: torch.Tensor) -> torch.Tensor:
        ng_cnt = (ngrams > 0).sum(dim=2, keepdim=True).clamp_min(1).float()
        return self.char_emb(ngrams).sum(dim=2) / ng_cnt

    def embed_tokens(
        self,
        tok_ids: torch.Tensor,
        ngrams: torch.Tensor,
        use_char: bool = True,
    ) -> torch.Tensor:
        base = self.tok_emb(tok_ids)
        if not use_char:
            return base
        return base + 0.65 * self.embed_char_only(ngrams)

    def compute_clause_pair_bias(
        self,
        tok_stream: torch.Tensor,
        pair_tuples: torch.Tensor,
        scorer: nn.Linear | None = None,
    ) -> tuple[torch.Tensor, torch.Tensor]:
        """Fast O(1)-gather intra-clause ordered entity-pair relation edge biases (B, 4, 6, 6)."""
        bsz, max_s, dim = tok_stream.shape
        rel_layer = self.clause_pair_rel if scorer is None else scorer
        uv_idx = pair_tuples[:, :, 0]  # (B, P)
        i_prev = pair_tuples[:, :, 1].clamp(0, max_s - 1)
        i_next = pair_tuples[:, :, 2].clamp(0, max_s - 1)
        j_prev = pair_tuples[:, :, 3].clamp(0, max_s - 1)
        j_next = pair_tuples[:, :, 4].clamp(0, max_s - 1)
        valid_f = pair_tuples[:, :, 5].unsqueeze(-1).float()

        def g_pos(idx_p: torch.Tensor) -> torch.Tensor:
            return torch.gather(tok_stream, 1, idx_p.unsqueeze(-1).expand(bsz, MAX_CLAUSE_PAIRS, dim))

        rel_in = torch.cat([g_pos(i_prev), g_pos(i_next), g_pos(j_prev), g_pos(j_next)], dim=-1)
        rel_scores = rel_layer(rel_in) * valid_f  # (B, P, 8)
        pair_flat = torch.zeros((bsz, MAX_ENTITIES * MAX_ENTITIES, 8), device=tok_stream.device, dtype=tok_stream.dtype)
        pair_flat.scatter_add_(1, uv_idx.unsqueeze(-1).expand(-1, -1, 8), rel_scores)
        pair_mat = pair_flat.view(bsz, MAX_ENTITIES, MAX_ENTITIES, 8)
        fwd_bias = pair_mat[..., :4].permute(0, 3, 1, 2)
        rev_bias = pair_mat[..., 4:].permute(0, 3, 2, 1)
        return fwd_bias, rev_bias

    def extract_entity_res_ctx(
        self,
        r_source: torch.Tensor,
        em_all: torch.Tensor,
        cnt_all: torch.Tensor,
    ) -> torch.Tensor:
        """Pool left/right residual surface neighbor features onto each entity slot (B, 6, D)."""
        bsz = r_source.shape[0]
        pad_z = torch.zeros((bsz, 1, self.dim), device=r_source.device, dtype=r_source.dtype)
        r_prev = torch.cat([pad_z, r_source[:, :-1, :]], dim=1)
        r_next = torch.cat([r_source[:, 1:, :], pad_z], dim=1)
        r_lr = self.res_ent_proj(torch.cat([r_prev, r_next], dim=-1))
        return torch.bmm(em_all, r_lr) / cnt_all

    def score_entity_and_fixed(
        self,
        ctx: torch.Tensor,
        ent_nodes: torch.Tensor,
    ) -> torch.Tensor:
        fixed_logits = self.fixed_cls_head(ctx)
        node_scores = torch.bmm(
            self.ent_node_k(ent_nodes),
            self.ent_node_q(ctx).unsqueeze(-1),
        ).squeeze(-1) / math.sqrt(self.dim)
        ent_logits = node_scores + 0.35 * self.ent_cls_head(ctx)
        return torch.cat([fixed_logits, ent_logits], dim=-1)

    def build_concept_and_residual(
        self,
        batch: dict[str, Any],
        nongraph_flat: bool = False,
        shuffled_graph: bool = False,
        apply_concept_word_dropout: bool = False,
    ) -> tuple[torch.Tensor, torch.Tensor, torch.Tensor, torch.Tensor, torch.Tensor, torch.Tensor]:
        """Extract C in R^(B, 12, D), directed edge bias in R^(B, 4, 12, 12), and R in R^(B, L, D)."""
        s_mask = batch["s_mask"]
        q_mask = batch["q_mask"]
        bsz, max_s = batch["s_ids"].shape

        s_c_in = batch["s_c_ids"]
        eff_unk_m = batch["unk_m"]
        if apply_concept_word_dropout and self.training:
            # Example-level 25% concept dropout (masking 65% of content words within selected rows):
            # 75% of clean rows keep 0 <UNK> so gate stays closed at eval (~12-20% fetch rate),
            # while 25% force morphological & relational recovery purely from subword R!
            row_selected = torch.rand((bsz, 1), device=s_c_in.device) < 0.25
            can_drop = s_mask & (batch["ent_pos"] < 0) & (s_c_in != self.period_id) & (s_c_in > 1)
            drop_draw = row_selected & (torch.rand_like(eff_unk_m) < 0.65) & can_drop
            s_c_in = torch.where(drop_draw, torch.ones_like(s_c_in), s_c_in)
            eff_unk_m = torch.clamp(eff_unk_m + drop_draw.float(), 0.0, 1.0)

        s_c_emb = self.embed_tokens(s_c_in, batch["s_ng"], use_char=False)
        q_emb = self.embed_tokens(batch["q_ids"], batch["q_ng"], use_char=True)
        r_full = self.embed_tokens(batch["s_ids"], batch["s_ng"], use_char=True)

        sal_logits = self.salience_scorer(s_c_emb).squeeze(-1).masked_fill(~s_mask, -1e9)
        sal_w = torch.softmax(sal_logits, dim=-1)

        q_weights = torch.where(batch["q_ids"] == 1, 0.25, 1.0) * q_mask.float()
        q_mean = (q_emb * q_weights.unsqueeze(-1)).sum(dim=1) / q_weights.sum(
            dim=1, keepdim=True
        ).clamp_min(1e-6)

        pad_z = torch.zeros((bsz, 1, self.dim), device=s_c_emb.device, dtype=s_c_emb.dtype)
        left_ctx = torch.cat([pad_z, s_c_emb[:, :-1, :]], dim=1)
        right_ctx = torch.cat([s_c_emb[:, 1:, :], pad_z], dim=1)
        oriented_tok = self.ctx_fusion(torch.cat([left_ctx, s_c_emb, right_ctx], dim=-1))

        if hasattr(self, "bottleneck_proj"):
            oriented_tok = oriented_tok + 0.25 * self.bottleneck_proj2(
                F.gelu(self.bottleneck_proj(oriented_tok))
            )

        ent_arange = torch.arange(MAX_ENTITIES, device=s_c_emb.device).view(1, MAX_ENTITIES, 1)
        not_quote = (1.0 - batch["quote_m"]) * s_mask.float()
        em_all = ((batch["ent_pos"].unsqueeze(1) == ent_arange) & (not_quote.unsqueeze(1) > 0.5)).float()
        cnt_all = em_all.sum(dim=-1, keepdim=True).clamp_min(1.0)

        if nongraph_flat:
            bag_emb = s_c_emb
            scores = torch.matmul(
                self.slot_queries.unsqueeze(0).expand(bsz, -1, -1),
                bag_emb.transpose(-1, -2),
            ) / math.sqrt(self.dim)
            scores = scores.masked_fill(~s_mask.unsqueeze(1), -1e9)
            c_nodes = torch.matmul(torch.softmax(scores, dim=-1), bag_emb)
            c_nodes[:, 1, :] = c_nodes[:, 1, :] + q_mean
            zero_adj = torch.zeros((bsz, 4, CONCEPT_NODES, CONCEPT_NODES), device=s_c_emb.device)
            return c_nodes, zero_adj, r_full, s_c_emb, em_all, cnt_all, eff_unk_m

        c_nodes = self.slot_queries.unsqueeze(0).expand(bsz, -1, -1).clone()
        c_nodes[:, 0, :] = c_nodes[:, 0, :] + torch.bmm(sal_w.unsqueeze(1), oriented_tok).squeeze(1)
        c_nodes[:, 1, :] = c_nodes[:, 1, :] + q_mean

        bind_w = sal_w * not_quote
        bind_w = bind_w / bind_w.sum(dim=-1, keepdim=True).clamp_min(1e-6)
        c_nodes[:, 2, :] = c_nodes[:, 2, :] + torch.bmm(bind_w.unsqueeze(1), oriented_tok).squeeze(1)

        q_only = batch["quote_m"] * s_mask.float()
        q_w = q_only / q_only.sum(dim=-1, keepdim=True).clamp_min(1e-6)
        c_nodes[:, 3, :] = c_nodes[:, 3, :] + torch.bmm(q_w.unsqueeze(1), oriented_tok).squeeze(1)

        pos_idx = torch.arange(max_s, device=s_c_emb.device, dtype=torch.float32).unsqueeze(0)
        decay_w = torch.exp(-0.25 * pos_idx) * not_quote
        decay_w = decay_w / decay_w.sum(dim=-1, keepdim=True).clamp_min(1e-6)
        c_nodes[:, 4, :] = c_nodes[:, 4, :] + torch.bmm(decay_w.unsqueeze(1), oriented_tok).squeeze(1)
        c_nodes[:, 5, :] = c_nodes[:, 5, :] + (oriented_tok * not_quote.unsqueeze(-1)).sum(dim=1) / (
            not_quote.sum(dim=1, keepdim=True).clamp_min(1.0)
        )

        # Entity nodes 6..11 receive slot embedding, query-mention flag, and oriented surface contexts
        q_has_ent = (
            (batch["q_ids"].unsqueeze(1) == self.ent_vocab_ids.view(1, MAX_ENTITIES, 1))
            & q_mask.unsqueeze(1)
        ).any(dim=-1).float()
        ent_base = self.tok_emb(self.ent_vocab_ids).unsqueeze(0) + q_has_ent.unsqueeze(-1) * self.q_ent_marker
        pooled_ents = torch.bmm(em_all, oriented_tok) / cnt_all
        c_nodes[:, 6 : 6 + MAX_ENTITIES, :] = c_nodes[:, 6 : 6 + MAX_ENTITIES, :] + ent_base + pooled_ents

        # Global node-to-node bilinear edge logits + fast pre-indexed intra-clause entity-pair edges
        eq = self.edge_q(c_nodes)
        ek = self.edge_k(c_nodes)
        base_edge = (torch.matmul(eq, ek.transpose(-1, -2)) / math.sqrt(self.dim // 2)).unsqueeze(1)
        adj_bias = base_edge.expand(bsz, 4, CONCEPT_NODES, CONCEPT_NODES).clone()

        fwd_bias, rev_bias = self.compute_clause_pair_bias(s_c_emb, batch["pair_tuples"])
        adj_bias[:, :, 6 : 6 + MAX_ENTITIES, 6 : 6 + MAX_ENTITIES] = (
            adj_bias[:, :, 6 : 6 + MAX_ENTITIES, 6 : 6 + MAX_ENTITIES] + fwd_bias + rev_bias
        )

        if shuffled_graph:
            # Break graph edge-to-node topological correspondence across the 6 entity nodes
            # using a per-row cyclic derangement (0 fixed points) so static conjugation cannot invert it!
            derange6 = torch.tensor([7, 8, 9, 10, 11, 6], device=c_nodes.device, dtype=torch.long)
            ent_idx = torch.arange(6, 6 + MAX_ENTITIES, device=c_nodes.device, dtype=torch.long)
            if self.training:
                shift = int(batch["max_s"]) % 5 + 1
                perm_e = 6 + ((torch.arange(MAX_ENTITIES, device=c_nodes.device) + shift) % MAX_ENTITIES)
                adj_bias[:, :, ent_idx[:, None], ent_idx[None, :]] = adj_bias[
                    :, :, perm_e[:, None], derange6[None, :]
                ]
            else:
                adj_bias[:, :, ent_idx[:, None], ent_idx[None, :]] = adj_bias[
                    :, :, derange6[:, None], ent_idx[None, :]
                ]

        return c_nodes, adj_bias, r_full, s_c_emb, em_all, cnt_all, eff_unk_m

    def forward(self, batch: dict[str, Any]) -> dict[str, Any]:
        bsz, max_s = batch["s_ids"].shape
        max_q = batch["max_q"]
        tlang_vec = self.lang_emb(batch["tlang_ids"])

        if self.arm_name == "arm_f_token_transformer":
            s_emb = self.embed_tokens(batch["s_ids"], batch["s_ng"], use_char=True)
            q_emb = self.embed_tokens(batch["q_ids"], batch["q_ng"], use_char=True)
            seq = torch.cat([q_emb, s_emb], dim=1)
            mask = torch.cat([batch["q_mask"], batch["s_mask"]], dim=1)
            h = self.block1(seq, mask=mask)
            h = self.block2(h, mask=mask)
            h = self.out_norm(h)
            q_pool = (h[:, :max_q, :] * batch["q_mask"].unsqueeze(-1).float()).sum(dim=1) / (
                batch["q_mask"].sum(dim=1, keepdim=True).clamp_min(1).float()
            )
            s_out = h[:, max_q:, :]
            ctx = torch.cat([q_pool, tlang_vec], dim=-1)

            ent_arange = torch.arange(MAX_ENTITIES, device=seq.device).view(1, MAX_ENTITIES, 1)
            em_all = ((batch["ent_pos"].unsqueeze(1) == ent_arange) & batch["s_mask"].unsqueeze(1)).float()
            cnt_all = em_all.sum(dim=-1, keepdim=True).clamp_min(1.0)
            ent_out_nodes = torch.bmm(em_all, s_out) / cnt_all

            cls_logits = self.score_entity_and_fixed(ctx, ent_out_nodes)
            ptr_logits = torch.bmm(
                self.ptr_k(s_out), self.ptr_q(ctx).unsqueeze(-1)
            ).squeeze(-1) / math.sqrt(self.dim)
            ptr_logits = ptr_logits.masked_fill(~batch["s_mask"] | (batch["ent_pos"] >= 0), -1e9)
            L_tot = max_q + max_s
            flops = bsz * (
                2
                * (
                    4 * L_tot * self.dim * self.dim
                    + 2 * L_tot * L_tot * self.dim
                    + 2 * L_tot * self.dim * self.ffn_dim
                )
            )
            return {
                "logits": torch.cat([cls_logits, ptr_logits], dim=-1),
                "concept_state": q_pool.unsqueeze(1),
                "draft_logits": None,
                "gate_prob": torch.ones(bsz, device=seq.device),
                "fetch_mask": torch.ones(bsz, device=seq.device),
                "unk_m": batch["unk_m"],
                "base_flops": flops,
                "per_fetch_extra_flops": 0,
            }

        nongraph = self.arm_name == "arm_e_nongraph_latent"
        shuf = self.arm_name == "ctrl_shuffled_graph"
        use_drop = self.arm_name in (
            "arm_b_output_residual",
            "arm_c_adaptive_residual",
            "arm_d1_dual_cross_attn",
            "arm_d2_dual_split_gdn",
            "ctrl_shuffled_graph",
        )
        c_nodes, adj_bias, r_full, s_c_emb, em_all, cnt_all, eff_unk_m = self.build_concept_and_residual(
            batch,
            nongraph_flat=nongraph,
            shuffled_graph=shuf,
            apply_concept_word_dropout=use_drop,
        )

        enc_flops = bsz * ((max_s + max_q) * self.dim * self.dim * 2)
        b_core_1 = (
            4 * CONCEPT_NODES * self.dim * self.dim
            + 2 * CONCEPT_NODES * CONCEPT_NODES * self.dim
            + 2 * CONCEPT_NODES * self.dim * self.ffn_dim
        )

        if self.arm_name in ("arm_a_invariant_only", "arm_e_nongraph_latent"):
            h = self.block1(c_nodes, adj_bias=adj_bias)
            h = self.block2(h, adj_bias=adj_bias)
            h = self.out_norm(h)
            ctx = torch.cat([h[:, 0, :] + h[:, 1, :], tlang_vec], dim=-1)
            cls_logits = self.score_entity_and_fixed(ctx, h[:, 6 : 6 + MAX_ENTITIES, :])
            no_ptr = torch.full((bsz, max_s), -1e9, device=c_nodes.device)
            return {
                "logits": torch.cat([cls_logits, no_ptr], dim=-1),
                "concept_state": c_nodes,
                "draft_logits": None,
                "gate_prob": torch.zeros(bsz, device=c_nodes.device),
                "fetch_mask": torch.zeros(bsz, device=c_nodes.device),
                "unk_m": eff_unk_m,
                "base_flops": enc_flops + bsz * (2 * b_core_1),
                "per_fetch_extra_flops": 0,
            }

        if self.arm_name == "arm_b_output_residual":
            # Reasoning core runs strictly on C; R enters ONLY at the post-core output head!
            h = self.block1(c_nodes, adj_bias=adj_bias)
            h = self.block2(h, adj_bias=adj_bias)
            h = self.out_norm(h)
            ctx = torch.cat([h[:, 0, :] + h[:, 1, :], tlang_vec], dim=-1)
            r_morph = self.embed_char_only(batch["s_ng"]) * batch["s_mask"].unsqueeze(-1).float()
            ent_out = h[:, 6 : 6 + MAX_ENTITIES, :] + self.extract_entity_res_ctx(r_morph, em_all, cnt_all)
            cls_logits = self.score_entity_and_fixed(ctx, ent_out)
            ptr_logits = torch.bmm(
                self.ptr_k(r_full), self.ptr_q(ctx).unsqueeze(-1)
            ).squeeze(-1) / math.sqrt(self.dim)
            ptr_logits = ptr_logits.masked_fill(~batch["s_mask"] | (batch["ent_pos"] >= 0), -1e9)
            return {
                "logits": torch.cat([cls_logits, ptr_logits], dim=-1),
                "concept_state": c_nodes,
                "draft_logits": None,
                "gate_prob": torch.zeros(bsz, device=c_nodes.device),
                "fetch_mask": torch.zeros(bsz, device=c_nodes.device),
                "unk_m": eff_unk_m,
                "base_flops": enc_flops + bsz * (2 * b_core_1 + max_s * self.dim * self.dim),
                "per_fetch_extra_flops": 0,
            }

        if self.arm_name in ("arm_c_adaptive_residual", "ctrl_shuffled_graph"):
            # Stage 1: draft pass on C + collision-impurity (1 - C_2(p_draft)) adaptive gate
            h1 = self.block1(c_nodes, adj_bias=adj_bias)
            draft_ctx = torch.cat([h1[:, 0, :] + h1[:, 1, :], tlang_vec], dim=-1)
            draft_logits = self.draft_head(draft_ctx)
            draft_probs = torch.softmax(draft_logits.detach(), dim=-1)
            c2_impurity = 1.0 - (draft_probs * draft_probs).sum(dim=-1, keepdim=True)
            draft_ent = -(draft_probs * torch.log(draft_probs.clamp_min(1e-8))).sum(
                dim=-1, keepdim=True
            ) / math.log(NUM_FIXED + MAX_ENTITIES)
            quote_present = batch["quote_m"].sum(dim=-1, keepdim=True).clamp_max(1.0)
            unk_present = eff_unk_m.sum(dim=-1, keepdim=True).clamp_max(2.0)
            gate_in = torch.cat([c2_impurity, draft_ent, quote_present, unk_present], dim=-1)
            gate_prob = torch.sigmoid(self.gate_net(gate_in)).squeeze(-1)
            fetch_active = (gate_prob > 0.30).float()

            # Select top-k non-entity/non-period salient residual positions (k <= 6)
            k_sel = min(TOP_K_RESIDUAL, max_s)
            cand_mask = batch["s_mask"] & (batch["ent_pos"] < 0) & (batch["s_ids"] != self.period_id)
            fallback_mask = batch["s_mask"]
            use_mask = torch.where(cand_mask.any(dim=-1, keepdim=True), cand_mask, fallback_mask)
            res_scores = (
                self.salience_scorer(r_full).squeeze(-1)
                + 3.0 * eff_unk_m
                + 3.5 * batch["quote_m"]
            ).masked_fill(~use_mask, -1e9)
            _, top_idx = torch.topk(res_scores, k=k_sel, dim=-1)

            eff_gate = gate_prob if self.training else fetch_active
            top_r = torch.gather(r_full, 1, top_idx.unsqueeze(-1).expand(bsz, k_sel, self.dim))
            gated_r = top_r * eff_gate[:, None, None]

            # Sparse top-k subword residual injection into entity nodes & intra-clause edges BEFORE Block 2 hop!
            r_morph = self.embed_char_only(batch["s_ng"]) * batch["s_mask"].unsqueeze(-1).float()
            sparse_pos_mask = torch.zeros((bsz, max_s), device=r_full.device, dtype=r_full.dtype)
            sparse_pos_mask.scatter_(1, top_idx, 1.0)
            r_morph_sparse = r_morph * (sparse_pos_mask * eff_gate[:, None]).unsqueeze(-1)
            ent_r_delta = self.extract_entity_res_ctx(r_morph_sparse, em_all, cnt_all)
            h1_mod = h1.clone()
            h1_mod[:, 6 : 6 + MAX_ENTITIES, :] = h1_mod[:, 6 : 6 + MAX_ENTITIES, :] + ent_r_delta

            fwd_r, rev_r = self.compute_clause_pair_bias(
                r_morph_sparse, batch["pair_tuples"], scorer=self.res_pair_rel
            )
            adj_mod = adj_bias.clone()
            adj_mod[:, :, 6 : 6 + MAX_ENTITIES, 6 : 6 + MAX_ENTITIES] = (
                adj_mod[:, :, 6 : 6 + MAX_ENTITIES, 6 : 6 + MAX_ENTITIES] + fwd_r + rev_r
            )
            if shuf:
                derange6 = torch.tensor([7, 8, 9, 10, 11, 6], device=c_nodes.device, dtype=torch.long)
                ent_idx = torch.arange(6, 6 + MAX_ENTITIES, device=c_nodes.device, dtype=torch.long)
                adj_mod[:, :, ent_idx[:, None], ent_idx[None, :]] = adj_mod[
                    :, :, derange6[:, None], ent_idx[None, :]
                ]

            aug_nodes = torch.cat([h1_mod, gated_r], dim=1)
            pad_adj = F.pad(adj_mod, (0, k_sel, 0, k_sel), value=0.0)
            c_active = torch.ones((bsz, CONCEPT_NODES), dtype=torch.bool, device=c_nodes.device)
            r_active = (fetch_active > 0.5).unsqueeze(1).expand(bsz, k_sel)
            aug_mask = torch.cat([c_active, r_active], dim=1)
            h2 = self.out_norm(self.block2(aug_nodes, mask=aug_mask, adj_bias=pad_adj))
            ctx = torch.cat([h2[:, 0, :] + h2[:, 1, :], tlang_vec], dim=-1)
            cls_logits = self.score_entity_and_fixed(ctx, h2[:, 6 : 6 + MAX_ENTITIES, :])

            ptr_logits = torch.bmm(
                self.ptr_k(r_full), self.ptr_q(ctx).unsqueeze(-1)
            ).squeeze(-1) / math.sqrt(self.dim)
            ptr_logits = ptr_logits.masked_fill(~batch["s_mask"] | (batch["ent_pos"] >= 0), -1e9)
            if not self.training:
                ptr_logits = ptr_logits.masked_fill((fetch_active < 0.5).unsqueeze(-1), -1e9)

            M2 = CONCEPT_NODES + k_sel
            b_fetch_2 = (
                4 * M2 * self.dim * self.dim
                + 2 * M2 * M2 * self.dim
                + 2 * M2 * self.dim * self.ffn_dim
                + max_s * self.dim * self.dim
            )
            return {
                "logits": torch.cat([cls_logits, ptr_logits], dim=-1),
                "concept_state": c_nodes,
                "draft_logits": draft_logits,
                "gate_prob": gate_prob,
                "fetch_mask": fetch_active,
                "unk_m": eff_unk_m,
                "base_flops": enc_flops + bsz * (2 * b_core_1),
                "per_fetch_extra_flops": b_fetch_2 - b_core_1,
            }

        # Dual-Stream Arms (d1: Norm-Conserving Gated Cross-Attn vs d2: Split-Stream RoPE-GDN)
        h_c = self.block1(c_nodes, adj_bias=adj_bias)
        h_r = self.block1(r_full, mask=batch["s_mask"])

        q_cross = self.cross_q(h_c)
        kv_cross = self.cross_kv(h_r)
        k_cross, v_cross = kv_cross.chunk(2, dim=-1)

        if self.arm_name == "arm_d1_dual_cross_attn":
            scores = torch.matmul(q_cross, k_cross.transpose(-1, -2)) / math.sqrt(self.dim)
            scores = scores.masked_fill(~batch["s_mask"].unsqueeze(1), -1e9)
            fused = torch.matmul(torch.softmax(scores, dim=-1), v_cross)
            gate = torch.sigmoid(self.cross_gate(h_c))
            h_c = h_c + gate * fused
        else:
            # Arm d2: 4-chunk Split-Stream RoPE-GDN (diffusion#12 Pillar 1 collision!)
            # ReLU kernel applied first; RoPE applied ONLY to numerator keys while
            # denominator Z-stream accumulates unrotated ReLU(k_cross)!
            q_pos = F.relu(q_cross)
            k_pos = F.relu(k_cross) * batch["s_mask"].unsqueeze(-1).float()
            k_rot = apply_rope(k_pos.unsqueeze(1)).squeeze(1)

            num_chunks = 4
            chunk_len = max(1, (max_s + num_chunks - 1) // num_chunks)
            state_m = torch.zeros((bsz, self.dim, self.dim), device=h_c.device)
            state_z = torch.zeros((bsz, self.dim), device=h_c.device)
            beta_g = 0.85
            scale_k = 1.0 / math.sqrt(self.dim * chunk_len)
            for ch_i in range(num_chunks):
                st = ch_i * chunk_len
                en = min(max_s, (ch_i + 1) * chunk_len)
                if st >= en:
                    break
                kr_c = k_rot[:, st:en, :] * scale_k
                k_c = k_pos[:, st:en, :] * scale_k
                v_c = v_cross[:, st:en, :]
                pred_v = torch.matmul(kr_c, state_m.transpose(-1, -2))
                dv = beta_g * (v_c - pred_v)
                state_m = state_m + torch.matmul(dv.transpose(-1, -2), kr_c)
                z_hat = torch.matmul(k_c, state_z.unsqueeze(-1)).squeeze(-1)
                dz = beta_g * (1.0 - z_hat)
                state_z = state_z + (k_c * dz.unsqueeze(-1)).sum(dim=1)

            num_out = torch.matmul(q_pos, state_m.transpose(-1, -2))
            den_out = torch.matmul(q_pos, state_z.unsqueeze(-1))
            safe_den = torch.where(
                den_out.abs() < 1e-3,
                torch.ones_like(den_out) * 1e-3,
                den_out,
            )
            gdn_out = (num_out / safe_den).clamp(-25.0, 25.0)
            gate = torch.sigmoid(self.cross_gate(h_c))
            h_c = h_c + gate * gdn_out

        h_c2 = self.out_norm(self.block2(h_c, adj_bias=adj_bias))
        h_r2 = self.out_norm(self.block2(h_r, mask=batch["s_mask"]))
        ctx = torch.cat([h_c2[:, 0, :] + h_c2[:, 1, :], tlang_vec], dim=-1)
        ent_r2 = torch.bmm(em_all, h_r2) / cnt_all
        cls_logits = self.score_entity_and_fixed(ctx, h_c2[:, 6 : 6 + MAX_ENTITIES, :] + 0.5 * ent_r2)
        ptr_logits = torch.bmm(
            self.ptr_k(h_r2), self.ptr_q(ctx).unsqueeze(-1)
        ).squeeze(-1) / math.sqrt(self.dim)
        ptr_logits = ptr_logits.masked_fill(~batch["s_mask"] | (batch["ent_pos"] >= 0), -1e9)
        dual_flops = bsz * (
            2
            * (
                4 * (CONCEPT_NODES + max_s) * self.dim * self.dim
                + 2 * (CONCEPT_NODES * CONCEPT_NODES + max_s * max_s) * self.dim
                + 2 * (CONCEPT_NODES + max_s) * self.dim * self.ffn_dim
            )
            + 2 * CONCEPT_NODES * max_s * self.dim
        )
        return {
            "logits": torch.cat([cls_logits, ptr_logits], dim=-1),
            "concept_state": c_nodes,
            "draft_logits": None,
            "gate_prob": torch.ones(bsz, device=h_c.device),
            "fetch_mask": torch.ones(bsz, device=h_c.device),
            "unk_m": eff_unk_m,
            "base_flops": enc_flops + dual_flops,
            "per_fetch_extra_flops": 0,
        }


def decode_prediction(pred_idx: int, encoded_item: dict[str, Any]) -> str:
    if pred_idx < NUM_FIXED:
        return FIXED_ANSWERS[pred_idx]
    if pred_idx < NUM_FIXED + MAX_ENTITIES:
        ent_slot = pred_idx - NUM_FIXED
        ents = encoded_item["entities"]
        if 0 <= ent_slot < len(ents):
            return ents[ent_slot]
        return ents[0] if ents else "UNCERTAIN"
    span_pos = pred_idx - (NUM_FIXED + MAX_ENTITIES)
    s_raw = encoded_item["s_raw"]
    if 0 <= span_pos < len(s_raw):
        return s_raw[span_pos]
    return "UNCERTAIN"


def exact_one_sided_sign_p(wins: int, losses: int) -> float:
    n = wins + losses
    if n == 0:
        return 1.0
    tail = sum(math.comb(n, k) for k in range(wins, n + 1))
    return tail / (2**n)


def holm_bonferroni(p_vals: dict[str, float]) -> dict[str, float]:
    ordered = sorted(p_vals.items(), key=lambda kv: kv[1])
    m = len(ordered)
    adjusted: dict[str, float] = {}
    running_max = 0.0
    for rank_i, (k, p) in enumerate(ordered):
        adj = min(1.0, p * (m - rank_i))
        running_max = max(running_max, adj)
        adjusted[k] = running_max
    return adjusted


@torch.no_grad()
def verify_zero_gold_leakage_once(
    model: Weft104UnifiedArmModel,
    clean_batch_gpu: dict[str, Any],
    poison_batch_gpu: dict[str, Any],
) -> None:
    model.eval()
    p_clean = model(clean_batch_gpu)["logits"].argmax(dim=-1).cpu().tolist()
    p_poison = model(poison_batch_gpu)["logits"].argmax(dim=-1).cpu().tolist()
    require(
        p_clean == p_poison,
        f"GOLD LEAKAGE DETECTED in arm {model.arm_name}",
    )


@torch.no_grad()
def evaluate_prebuilt_split(
    model: Weft104UnifiedArmModel,
    prebuilt_batches: list[tuple[dict[str, Any], list[dict[str, Any]], list[dict[str, Any]]]],
    device: torch.device,
) -> dict[str, Any]:
    model.eval()
    total_flops = 0
    fetch_count = 0
    n_items = 0
    correct = 0
    by_family: dict[str, list[int]] = defaultdict(lambda: [0, 0])
    by_comp: dict[str, list[int]] = defaultdict(lambda: [0, 0])
    by_len: dict[str, list[int]] = defaultdict(lambda: [0, 0])
    res_req = [0, 0]
    non_res = [0, 0]

    if device.type == "cuda":
        torch.cuda.synchronize(device)
        ev_start = torch.cuda.Event(enable_timing=True)
        ev_end = torch.cuda.Event(enable_timing=True)
        ev_start.record()
    t0_cpu = time.perf_counter()

    batch_outputs: list[tuple[list[int], int, int, list[dict[str, Any]], list[dict[str, Any]]]] = []
    for b_gpu, enc_chunk, row_chunk in prebuilt_batches:
        out = model(b_gpu)
        pred_ids = out["logits"].argmax(dim=-1).cpu().tolist()
        n_f = int(out["fetch_mask"].sum().item())
        b_flops = int(out["base_flops"]) + n_f * int(out["per_fetch_extra_flops"])
        batch_outputs.append((pred_ids, b_flops, n_f, enc_chunk, row_chunk))

    if device.type == "cuda":
        ev_end.record()
        torch.cuda.synchronize(device)
        wall_ms = float(ev_start.elapsed_time(ev_end))
    else:
        wall_ms = (time.perf_counter() - t0_cpu) * 1000.0

    for pred_ids, b_flops, n_f, enc_chunk, row_chunk in batch_outputs:
        total_flops += b_flops
        fetch_count += n_f
        for pid, enc_it, row in zip(pred_ids, enc_chunk, row_chunk):
            n_items += 1
            pred_str = decode_prediction(pid, enc_it)
            ok = int(pred_str == row["gold_answer"])
            correct += ok
            fam = row["task_family"]
            comp = row["composition_family"]
            l_bkt = str(row.get("seq_len_bucket", 0))
            by_family[fam][0] += ok
            by_family[fam][1] += 1
            by_comp[comp][0] += ok
            by_comp[comp][1] += 1
            by_len[l_bkt][0] += ok
            by_len[l_bkt][1] += 1
            if row.get("requires_residual", False):
                res_req[0] += ok
                res_req[1] += 1
            else:
                non_res[0] += ok
                non_res[1] += 1

    n_tot = max(1, n_items)
    return {
        "n": n_items,
        "correct": correct,
        "accuracy": round(correct / n_tot, 6),
        "residual_required_acc": round(res_req[0] / max(1, res_req[1]), 6),
        "semantic_invariant_acc": round(non_res[0] / max(1, non_res[1]), 6),
        "fetch_rate": round(fetch_count / n_tot, 6),
        "e2e_flops": total_flops,
        "flops_per_correct": round(total_flops / max(1, correct), 2),
        "gpu_eval_wall_ms_uncontrolled": round(wall_ms, 4),
        "by_family": {k: round(v[0] / max(1, v[1]), 6) for k, v in sorted(by_family.items())},
        "by_comp": {k: round(v[0] / max(1, v[1]), 6) for k, v in sorted(by_comp.items())},
        "by_len": {k: round(v[0] / max(1, v[1]), 6) for k, v in sorted(by_len.items())},
    }


@torch.no_grad()
def evaluate_prebuilt_negation_reparse(
    model: Weft104UnifiedArmModel,
    b_orig_gpu: dict[str, Any],
    b_erased_gpu: dict[str, Any],
    orig_enc: list[dict[str, Any]],
    erased_enc: list[dict[str, Any]],
    neg_rows: list[dict[str, Any]],
) -> dict[str, Any]:
    model.eval()
    p_orig = model(b_orig_gpu)["logits"].argmax(dim=-1).cpu().tolist()
    p_erased = model(b_erased_gpu)["logits"].argmax(dim=-1).cpu().tolist()
    flips = 0
    orig_correct = 0
    for pid_o, pid_e, enc_o, enc_e, r in zip(p_orig, p_erased, orig_enc, erased_enc, neg_rows):
        ans_o = decode_prediction(pid_o, enc_o)
        ans_e = decode_prediction(pid_e, enc_e)
        if ans_o == r["gold_answer"]:
            orig_correct += 1
        if ans_o != ans_e:
            flips += 1
    n = max(1, len(neg_rows))
    return {
        "n": len(neg_rows),
        "orig_negated_acc": round(orig_correct / n, 6),
        "reparse_polarity_flip_rate": round(flips / n, 6),
    }


def slice_gpu_batch_nosync(
    full_gpu: dict[str, Any],
    idx_list: list[int],
    s_lens: list[int],
    q_lens: list[int],
    device: torch.device,
) -> dict[str, Any]:
    """Slice pre-loaded GPU dataset tensors using CPU-computed max_s/max_q (ZERO .item() syncs!)."""
    max_s = max(s_lens[i] for i in idx_list)
    max_q = max(q_lens[i] for i in idx_list)
    idx_t = torch.tensor(idx_list, dtype=torch.long, device=device)
    return {
        "s_ids": full_gpu["s_ids"].index_select(0, idx_t)[:, :max_s],
        "s_c_ids": full_gpu["s_c_ids"].index_select(0, idx_t)[:, :max_s],
        "s_mask": full_gpu["s_mask"].index_select(0, idx_t)[:, :max_s],
        "s_ng": full_gpu["s_ng"].index_select(0, idx_t)[:, :max_s, :],
        "q_ids": full_gpu["q_ids"].index_select(0, idx_t)[:, :max_q],
        "q_mask": full_gpu["q_mask"].index_select(0, idx_t)[:, :max_q],
        "q_ng": full_gpu["q_ng"].index_select(0, idx_t)[:, :max_q, :],
        "ent_pos": full_gpu["ent_pos"].index_select(0, idx_t)[:, :max_s],
        "quote_m": full_gpu["quote_m"].index_select(0, idx_t)[:, :max_s],
        "unk_m": full_gpu["unk_m"].index_select(0, idx_t)[:, :max_s],
        "clause_ids": full_gpu["clause_ids"].index_select(0, idx_t)[:, :max_s],
        "pair_tuples": full_gpu["pair_tuples"].index_select(0, idx_t),
        "lang_ids": full_gpu["lang_ids"].index_select(0, idx_t),
        "tlang_ids": full_gpu["tlang_ids"].index_select(0, idx_t),
        "targets": full_gpu["targets"].index_select(0, idx_t),
        "max_s": max_s,
        "max_q": max_q,
    }


def train_one_arm_seed(
    arm_name: str,
    ffn_dim: int,
    seed: int,
    vocab_size: int,
    period_id: int,
    full_train_gpu: dict[str, Any],
    s_lens: list[int],
    q_lens: list[int],
    length_buckets: list[list[int]],
    align_pairs: list[tuple[int, int]],
    device: torch.device,
    epochs: int = 28,
    batch_size: int = 64,
) -> tuple[Weft104UnifiedArmModel, float, int]:
    torch.manual_seed(seed)
    if device.type == "cuda":
        torch.cuda.manual_seed_all(seed)
    rng = random.Random(seed)

    model = Weft104UnifiedArmModel(
        arm_name=arm_name,
        vocab_size=vocab_size,
        period_id=period_id,
        dim=D_MODEL,
        ffn_dim=ffn_dim,
    ).to(device)
    optimizer = torch.optim.AdamW(model.parameters(), lr=3.8e-3, weight_decay=1e-4)

    n_align = len(align_pairs)
    n_concept_cls = NUM_FIXED + MAX_ENTITIES
    if device.type == "cuda":
        torch.cuda.reset_peak_memory_stats(device)
        torch.cuda.synchronize(device)
    t0 = time.perf_counter()

    model.train()
    step_counter = 0
    for _ep in range(epochs):
        epoch_chunks: list[list[int]] = []
        for bkt in length_buckets:
            bkt_copy = list(bkt)
            rng.shuffle(bkt_copy)
            for st in range(0, len(bkt_copy), batch_size):
                epoch_chunks.append(bkt_copy[st : st + batch_size])
        rng.shuffle(epoch_chunks)

        for chunk_idxs in epoch_chunks:
            step_counter += 1
            batch = slice_gpu_batch_nosync(full_train_gpu, chunk_idxs, s_lens, q_lens, device)
            out = model(batch)
            loss = F.cross_entropy(out["logits"], batch["targets"])

            # Cross-lingual conceptual invariance alignment on paired align_group_id items
            if arm_name != "arm_f_token_transformer" and n_align > 0 and (step_counter % 2 == 0):
                offset = (step_counter * 16) % n_align
                pair_sub = [align_pairs[(offset + k) % n_align] for k in range(16)]
                left_idxs = [p[0] for p in pair_sub]
                right_idxs = [p[1] for p in pair_sub]
                left_b = slice_gpu_batch_nosync(full_train_gpu, left_idxs, s_lens, q_lens, device)
                right_b = slice_gpu_batch_nosync(full_train_gpu, right_idxs, s_lens, q_lens, device)
                c_left, _, _, _, _, _, _ = model.build_concept_and_residual(
                    left_b,
                    nongraph_flat=(arm_name == "arm_e_nongraph_latent"),
                    shuffled_graph=(arm_name == "ctrl_shuffled_graph"),
                    apply_concept_word_dropout=False,
                )
                c_right, _, _, _, _, _, _ = model.build_concept_and_residual(
                    right_b,
                    nongraph_flat=(arm_name == "arm_e_nongraph_latent"),
                    shuffled_graph=(arm_name == "ctrl_shuffled_graph"),
                    apply_concept_word_dropout=False,
                )
                loss = loss + 0.12 * F.mse_loss(c_left, c_right)

            # Stage-1 draft collision-impurity supervision + compute-tariff gate calibration
            # (ZERO gold requires_residual boolean!)
            if arm_name in ("arm_c_adaptive_residual", "ctrl_shuffled_graph"):
                d_logits = out["draft_logits"]
                t_ans = batch["targets"]
                is_concept_ans = t_ans < n_concept_cls
                if bool(is_concept_ans.any()):
                    loss = loss + 0.35 * F.cross_entropy(
                        d_logits[is_concept_ans], t_ans[is_concept_ans]
                    )
                if bool((~is_concept_ans).any()):
                    # Surface-span targets (quotes/anagrams) lie outside C's 27 conceptual slots ->
                    # maximize draft entropy / minimize collision purity C_2(p_draft)!
                    log_p = F.log_softmax(d_logits[~is_concept_ans], dim=-1)
                    loss = loss + 0.55 * (-log_p.mean())

                with torch.no_grad():
                    d_probs = torch.softmax(d_logits, dim=-1)
                    c2_imp = 1.0 - (d_probs * d_probs).sum(dim=-1)
                    need_signal = (
                        (c2_imp > 0.55)
                        | (~is_concept_ans)
                        | (batch["quote_m"].sum(dim=-1) > 0)
                        | (out["unk_m"].sum(dim=-1) > 0)
                    ).float()
                loss = (
                    loss
                    + 0.35 * F.binary_cross_entropy(out["gate_prob"].clamp(1e-5, 1 - 1e-5), need_signal)
                    + 0.020 * out["gate_prob"].mean()
                )

            optimizer.zero_grad(set_to_none=True)
            loss.backward()
            torch.nn.utils.clip_grad_norm_(model.parameters(), 1.5)
            optimizer.step()

    if device.type == "cuda":
        torch.cuda.synchronize(device)
        peak_vram = int(torch.cuda.max_memory_allocated(device))
    else:
        peak_vram = 0
    train_ms = (time.perf_counter() - t0) * 1000.0
    del optimizer
    return model, train_ms, peak_vram


def calibrate_matched_ffn_dims(vocab_size: int) -> dict[str, tuple[int, int]]:
    """Choose FFN hidden width per arm so all arms match parameter count within <=1.5%."""
    arms = (
        "arm_a_invariant_only",
        "arm_b_output_residual",
        "arm_c_adaptive_residual",
        "arm_d1_dual_cross_attn",
        "arm_d2_dual_split_gdn",
        "arm_e_nongraph_latent",
        "arm_f_token_transformer",
        "ctrl_shuffled_graph",
    )
    ref_model = Weft104UnifiedArmModel("arm_f_token_transformer", vocab_size=vocab_size, ffn_dim=96)
    target_params = sum(p.numel() for p in ref_model.parameters())
    del ref_model

    chosen: dict[str, tuple[int, int]] = {}
    for arm in arms:
        best_ffn = 96
        best_diff = 10**9
        best_cnt = 0
        for cand_ffn in range(72, 113):
            m = Weft104UnifiedArmModel(arm, vocab_size=vocab_size, ffn_dim=cand_ffn)
            cnt = sum(p.numel() for p in m.parameters())
            if abs(cnt - target_params) < best_diff:
                best_diff = abs(cnt - target_params)
                best_ffn = cand_ffn
                best_cnt = cnt
            del m
        ratio = abs(best_cnt - target_params) / target_params
        require(
            ratio <= 0.015,
            f"Parameter mismatch for {arm}: {best_cnt} vs {target_params} ({ratio:.4f})",
        )
        chosen[arm] = (best_ffn, best_cnt)
    return chosen


def mean_std(vals: list[float]) -> dict[str, float]:
    n = len(vals)
    mu = sum(vals) / max(1, n)
    var = sum((x - mu) ** 2 for x in vals) / max(1, n - 1) if n > 1 else 0.0
    return {
        "mean": round(mu, 6),
        "std": round(math.sqrt(var), 6),
        "min": round(min(vals), 6),
        "max": round(max(vals), 6),
    }


def main() -> int:
    here = Path(__file__).resolve().parent
    default_fixture = here / "shared" / "triad_fixture.jsonl"
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--fixture",
        default=str(default_fixture),
        help="Path to 1,797-row triad_fixture.jsonl (SHA256 d96f2dbaf201...)",
    )
    parser.add_argument("--out", default=str(here / "RECEIPT_WEFT104_SM86_64MODELS.json"))
    parser.add_argument("--epochs", type=int, default=28)
    parser.add_argument(
        "--seeds",
        default=",".join(str(s) for s in DEFAULT_SEEDS),
        help="Comma-separated paired seeds",
    )
    args = parser.parse_args()
    seeds = tuple(int(x.strip()) for x in args.seeds.split(",") if x.strip())
    require(len(seeds) >= 1, "At least 1 seed required")

    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.use_deterministic_algorithms(False)

    require(torch.cuda.is_available(), "CUDA SM_86 GPU required for empirical ablation")
    device = torch.device("cuda:0")
    gpu_name = torch.cuda.get_device_name(device)
    gpu_cap = ".".join(str(x) for x in torch.cuda.get_device_capability(device))
    vram_before = int(torch.cuda.memory_allocated(device))
    require(vram_before == 0, f"Initial allocated VRAM must be 0, got {vram_before}")

    fixture_path = Path(args.fixture)
    require(fixture_path.is_file(), f"Missing benchmark fixture at {fixture_path.name}; pass --fixture path/to/triad_fixture.jsonl")
    raw_bytes = fixture_path.read_bytes()
    fixture_sha256 = hashlib.sha256(raw_bytes).hexdigest()
    rows = [json.loads(line) for line in raw_bytes.decode("utf-8").splitlines() if line.strip()]

    train_rows = [r for r in rows if r["split"] == "train_worlds"]
    val_rows = [r for r in rows if r["split"] == "val_worlds"]
    test_unseen_worlds = [r for r in rows if r["split"] == "test_unseen_worlds"]
    test_sw = [r for r in rows if r["split"] == "test_unseen_lang_sw"]
    test_heldout_fam = [r for r in rows if r["split"] == "test_heldout_family"]

    # Fit deployable vocabulary STRICTLY on original train_worlds
    pre = DeployablePreprocessor(train_rows)

    # Extract train-only 5-entity chains from train_worlds multi_hop_recall
    train_chains: list[tuple[str, str, str, str, str]] = []
    seen_chains: set[tuple[str, str, str, str, str]] = set()
    for r in train_rows:
        if r["task_family"] == "multi_hop_recall" and r["composition_family"] == "hop_d1":
            ents: list[str] = []
            for t in strip_world_prefix(r["surface_text"].split()):
                if is_entity_name(t) and t not in ents:
                    ents.append(t)
            if len(ents) >= 5:
                tup = (ents[0], ents[1], ents[2], ents[3], ents[4])
                if tup not in seen_chains:
                    seen_chains.add(tup)
                    train_chains.append(tup)
    require(len(train_chains) >= 6, f"Expected >=6 train entity chains, found {len(train_chains)}")

    train_aux_rows = build_train_compositional_curriculum(
        train_vocab=set(pre.tok2id.keys()),
        train_entities_pool=train_chains,
    )
    all_train_rows = train_rows + train_aux_rows

    test_perm_hop = build_permuted_hop_test_split()
    test_ood_2hop = build_ood_2hop_passive_split()
    neg_reparse_rows = [
        r
        for r in test_unseen_worlds
        if r["composition_family"] == "rel_negation"
        and any(t.lower() in NEGATION_TOKENS for t in r["surface_text"].split())
    ]

    train_encoded = [
        pre.encode_item(pre.sanitize_deployable_view(r), gold_answer=r["gold_answer"])
        for r in all_train_rows
    ]
    require(
        all(it["target_idx"] >= 0 for it in train_encoded),
        "All training rows must map to a valid conceptual, entity, or span target index",
    )

    # Pre-encode and pre-collate ALL evaluation splits + poison-leakage test ONCE up front!
    val_enc = [pre.encode_item(pre.sanitize_deployable_view(r), r["gold_answer"]) for r in val_rows]
    unseen_enc = [
        pre.encode_item(pre.sanitize_deployable_view(r), r["gold_answer"])
        for r in test_unseen_worlds
    ]
    sw_enc = [pre.encode_item(pre.sanitize_deployable_view(r), r["gold_answer"]) for r in test_sw]
    held_enc = [
        pre.encode_item(pre.sanitize_deployable_view(r), r["gold_answer"])
        for r in test_heldout_fam
    ]
    perm_hop_enc = [
        pre.encode_item(pre.sanitize_deployable_view(r), r["gold_answer"])
        for r in test_perm_hop
    ]
    ood2_enc = [
        pre.encode_item(pre.sanitize_deployable_view(r), r["gold_answer"])
        for r in test_ood_2hop
    ]

    ev_batches_val = prebuild_eval_batches(val_enc, val_rows, device)
    ev_batches_unseen = prebuild_eval_batches(unseen_enc, test_unseen_worlds, device)
    ev_batches_sw = prebuild_eval_batches(sw_enc, test_sw, device)
    ev_batches_held = prebuild_eval_batches(held_enc, test_heldout_fam, device)
    ev_batches_perm = prebuild_eval_batches(perm_hop_enc, test_perm_hop, device)
    ev_batches_ood2 = prebuild_eval_batches(ood2_enc, test_ood_2hop, device)

    poisoned_rows = []
    for r in test_unseen_worlds[:64]:
        pr = dict(r)
        pr["gold_answer"] = "__POISON_ANS__"
        pr["gold_answer_concept"] = "__POISON_CONCEPT__"
        pr["diagnostic_gold_C"] = {"poison": True}
        pr["diagnostic_gold_R"] = {"poison": True}
        pr["requires_residual"] = not bool(r.get("requires_residual", False))
        poisoned_rows.append(pr)
    clean_leak_gpu = collate_batch_fast(unseen_enc[:64], device)
    poison_leak_gpu = collate_batch_fast(
        [pre.encode_item(pre.sanitize_deployable_view(pr), gold_answer=None) for pr in poisoned_rows],
        device,
    )

    neg_orig_enc = [pre.encode_item(pre.sanitize_deployable_view(r)) for r in neg_reparse_rows]
    neg_erased_enc = []
    for r in neg_reparse_rows:
        v = pre.sanitize_deployable_view(r)
        kept = [t for t in v["surface_text"].split() if t.lower() not in NEGATION_TOKENS]
        v["surface_text"] = " ".join(kept)
        neg_erased_enc.append(pre.encode_item(v))
    b_neg_orig_gpu = collate_batch_fast(neg_orig_enc, device)
    b_neg_erased_gpu = collate_batch_fast(neg_erased_enc, device)

    # Cross-lingual alignment pairs on original train_worlds (excluding divergent quote answers)
    by_ag: dict[str, list[int]] = defaultdict(list)
    for idx_r, r in enumerate(train_rows):
        if r["composition_family"] != "fail_quote":
            by_ag[r["align_group_id"]].append(idx_r)
    align_pairs: list[tuple[int, int]] = []
    for grp in by_ag.values():
        if len(grp) >= 2:
            for a_i in range(len(grp) - 1):
                align_pairs.append((grp[a_i], grp[a_i + 1]))

    arm_configs = calibrate_matched_ffn_dims(vocab_size=len(pre.id2tok))

    full_train_gpu = collate_batch_fast(train_encoded, device)
    s_lens = [it["s_len"] for it in train_encoded]
    q_lens = [it["q_len"] for it in train_encoded]

    # Group training indices into 3 length buckets so short sentences aren't padded to L=512
    bkt_short = [i for i, sl in enumerate(s_lens) if sl <= 32]
    bkt_mid = [i for i, sl in enumerate(s_lens) if 32 < sl <= 160]
    bkt_long = [i for i, sl in enumerate(s_lens) if sl > 160]
    length_buckets = [b for b in (bkt_short, bkt_mid, bkt_long) if b]

    per_arm_results: dict[str, Any] = {}
    seed_acc_unseen: dict[str, list[float]] = defaultdict(list)
    seed_fpc_unseen: dict[str, list[float]] = defaultdict(list)
    seed_acc_ood2hop: dict[str, list[float]] = defaultdict(list)
    seed_acc_permhop: dict[str, list[float]] = defaultdict(list)

    for arm_name, (ffn_dim, param_cnt) in arm_configs.items():
        t_arm0 = time.perf_counter()
        seed_runs: list[dict[str, Any]] = []
        for s_idx, seed in enumerate(seeds):
            model, train_ms, peak_vram = train_one_arm_seed(
                arm_name=arm_name,
                ffn_dim=ffn_dim,
                seed=seed,
                vocab_size=len(pre.id2tok),
                period_id=pre.period_id,
                full_train_gpu=full_train_gpu,
                s_lens=s_lens,
                q_lens=q_lens,
                length_buckets=length_buckets,
                align_pairs=align_pairs,
                device=device,
                epochs=args.epochs,
            )
            if s_idx == 0:
                verify_zero_gold_leakage_once(model, clean_leak_gpu, poison_leak_gpu)

            ev_val = evaluate_prebuilt_split(model, ev_batches_val, device)
            ev_unseen = evaluate_prebuilt_split(model, ev_batches_unseen, device)
            ev_sw = evaluate_prebuilt_split(model, ev_batches_sw, device)
            ev_held = evaluate_prebuilt_split(model, ev_batches_held, device)
            ev_perm = evaluate_prebuilt_split(model, ev_batches_perm, device)
            ev_ood2 = evaluate_prebuilt_split(model, ev_batches_ood2, device)
            ev_neg = evaluate_prebuilt_negation_reparse(
                model, b_neg_orig_gpu, b_neg_erased_gpu, neg_orig_enc, neg_erased_enc, neg_reparse_rows
            )

            seed_acc_unseen[arm_name].append(ev_unseen["accuracy"])
            seed_fpc_unseen[arm_name].append(ev_unseen["flops_per_correct"])
            seed_acc_ood2hop[arm_name].append(ev_ood2["accuracy"])
            seed_acc_permhop[arm_name].append(ev_perm["accuracy"])

            seed_runs.append(
                {
                    "seed": seed,
                    "train_wall_ms_uncontrolled": round(train_ms, 3),
                    "peak_vram_bytes": peak_vram,
                    "val_worlds": ev_val,
                    "test_unseen_worlds": ev_unseen,
                    "test_unseen_lang_sw": ev_sw,
                    "test_heldout_family": ev_held,
                    "test_permuted_hop": ev_perm,
                    "test_ood_2hop_passive": ev_ood2,
                    "negation_deletion_reparse": ev_neg,
                }
            )
            del model

        gc.collect()
        torch.cuda.empty_cache()
        arm_sec = time.perf_counter() - t_arm0

        per_arm_results[arm_name] = {
            "ffn_dim": ffn_dim,
            "param_count": param_cnt,
            "unseen_worlds_accuracy": mean_std(seed_acc_unseen[arm_name]),
            "unseen_worlds_semantic_acc": mean_std(
                [r["test_unseen_worlds"]["semantic_invariant_acc"] for r in seed_runs]
            ),
            "unseen_worlds_residual_acc": mean_std(
                [r["test_unseen_worlds"]["residual_required_acc"] for r in seed_runs]
            ),
            "unseen_worlds_len512_acc": mean_std(
                [r["test_unseen_worlds"]["by_len"].get("512", 0.0) for r in seed_runs]
            ),
            "unseen_worlds_flops_per_correct": mean_std(seed_fpc_unseen[arm_name]),
            "unseen_worlds_eval_ms_uncontrolled": mean_std(
                [r["test_unseen_worlds"]["gpu_eval_wall_ms_uncontrolled"] for r in seed_runs]
            ),
            "unseen_worlds_fetch_rate": mean_std(
                [r["test_unseen_worlds"]["fetch_rate"] for r in seed_runs]
            ),
            "unseen_lang_sw_accuracy": mean_std(
                [r["test_unseen_lang_sw"]["accuracy"] for r in seed_runs]
            ),
            "unseen_lang_sw_quote_acc": mean_std(
                [r["test_unseen_lang_sw"]["by_comp"].get("fail_quote", 0.0) for r in seed_runs]
            ),
            "heldout_nested_passive_acc": mean_std(
                [r["test_heldout_family"]["accuracy"] for r in seed_runs]
            ),
            "permuted_hop_accuracy": mean_std(seed_acc_permhop[arm_name]),
            "ood_2hop_passive_accuracy": mean_std(seed_acc_ood2hop[arm_name]),
            "negation_reparse_flip_rate": mean_std(
                [r["negation_deletion_reparse"]["reparse_polarity_flip_rate"] for r in seed_runs]
            ),
            "per_seed": seed_runs,
        }
        info = per_arm_results[arm_name]
        print(
            f"[ARM DONE {arm_sec:4.1f}s] {arm_name:26s} params={param_cnt} "
            f"unseen={info['unseen_worlds_accuracy']['mean']:.4f}±{info['unseen_worlds_accuracy']['std']:.4f} "
            f"res={info['unseen_worlds_residual_acc']['mean']:.4f} "
            f"L512={info['unseen_worlds_len512_acc']['mean']:.4f} "
            f"sw_q={info['unseen_lang_sw_quote_acc']['mean']:.4f} "
            f"held1h={info['heldout_nested_passive_acc']['mean']:.4f} "
            f"permH={info['permuted_hop_accuracy']['mean']:.4f} "
            f"ood2h={info['ood_2hop_passive_accuracy']['mean']:.4f} "
            f"fetch={info['unseen_worlds_fetch_rate']['mean']:.3f} "
            f"fpc={info['unseen_worlds_flops_per_correct']['mean']:.0f}",
            flush=True,
        )

    # Paired sign tests (Holm-Bonferroni adjusted):
    # 1) FLOPs-per-correct dominance of Arm C over compute-heavy / unstructured / shuffled arms
    comparisons_fpc: dict[str, Any] = {}
    raw_p_fpc: dict[str, float] = {}
    for base_arm in (
        "arm_f_token_transformer",
        "arm_d1_dual_cross_attn",
        "arm_d2_dual_split_gdn",
        "arm_e_nongraph_latent",
        "ctrl_shuffled_graph",
    ):
        wins = sum(
            1
            for c_val, b_val in zip(seed_fpc_unseen["arm_c_adaptive_residual"], seed_fpc_unseen[base_arm])
            if c_val < b_val
        )
        losses = sum(
            1
            for c_val, b_val in zip(seed_fpc_unseen["arm_c_adaptive_residual"], seed_fpc_unseen[base_arm])
            if c_val > b_val
        )
        p_val = exact_one_sided_sign_p(wins, losses)
        raw_p_fpc[base_arm] = p_val
        comparisons_fpc[base_arm] = {"wins": wins, "losses": losses, "raw_sign_p": p_val}
    for k, adj_p in holm_bonferroni(raw_p_fpc).items():
        comparisons_fpc[k]["holm_adjusted_p"] = round(adj_p, 8)

    # 2) Accuracy dominance of Arm C over Arm A, Arm B, Arm E, ctrl_shuffled_graph on OOD 2-hop passive & unseen worlds
    comparisons_acc: dict[str, Any] = {}
    raw_p_acc: dict[str, float] = {}
    acc_pairs_spec = (
        ("unseen_vs_arm_a", seed_acc_unseen["arm_c_adaptive_residual"], seed_acc_unseen["arm_a_invariant_only"]),
        ("unseen_vs_arm_e", seed_acc_unseen["arm_c_adaptive_residual"], seed_acc_unseen["arm_e_nongraph_latent"]),
        ("unseen_vs_shuffled", seed_acc_unseen["arm_c_adaptive_residual"], seed_acc_unseen["ctrl_shuffled_graph"]),
        ("ood2hop_vs_arm_a", seed_acc_ood2hop["arm_c_adaptive_residual"], seed_acc_ood2hop["arm_a_invariant_only"]),
        ("ood2hop_vs_arm_b", seed_acc_ood2hop["arm_c_adaptive_residual"], seed_acc_ood2hop["arm_b_output_residual"]),
        ("ood2hop_vs_arm_e", seed_acc_ood2hop["arm_c_adaptive_residual"], seed_acc_ood2hop["arm_e_nongraph_latent"]),
    )
    for label, c_list, b_list in acc_pairs_spec:
        wins = sum(1 for cv, bv in zip(c_list, b_list) if cv > bv)
        losses = sum(1 for cv, bv in zip(c_list, b_list) if cv < bv)
        p_val = exact_one_sided_sign_p(wins, losses)
        raw_p_acc[label] = p_val
        comparisons_acc[label] = {"wins": wins, "losses": losses, "raw_sign_p": p_val}
    for k, adj_p in holm_bonferroni(raw_p_acc).items():
        comparisons_acc[k]["holm_adjusted_p"] = round(adj_p, 8)

    # Free ALL pre-collated GPU tensors and verify strict 0 B VRAM leak on teardown!
    del (
        full_train_gpu,
        ev_batches_val,
        ev_batches_unseen,
        ev_batches_sw,
        ev_batches_held,
        ev_batches_perm,
        ev_batches_ood2,
        clean_leak_gpu,
        poison_leak_gpu,
        b_neg_orig_gpu,
        b_neg_erased_gpu,
    )
    gc.collect()
    torch.cuda.empty_cache()
    torch.cuda.synchronize(device)
    vram_after = int(torch.cuda.memory_allocated(device))
    vram_leak = vram_after - vram_before
    require(vram_leak == 0, f"VRAM leak detected after teardown: {vram_leak} bytes")

    receipt: dict[str, Any] = {
        "schema_version": "weft104.sm86_neural_ablation.v1",
        "timing_scope": "UNCONTROLLED_LAPTOP_NOT_CLAIMED",
        "gpu_device": gpu_name,
        "gpu_compute_capability": gpu_cap,
        "torch_version": torch.__version__,
        "tf32_enabled": False,
        "weights_written_to_disk": 0,
        "vram_allocated_before_bytes": vram_before,
        "vram_allocated_after_bytes": vram_after,
        "vram_leak_bytes": vram_leak,
        "zero_gold_leakage_mutation_verified": True,
        "fixture_relpath": "shared/triad_fixture.jsonl",
        "fixture_sha256": fixture_sha256,
        "split_counts": {
            "train_worlds_fixture": len(train_rows),
            "train_compositional_curriculum_aux": len(train_aux_rows),
            "train_total": len(all_train_rows),
            "val_worlds": len(val_rows),
            "test_unseen_worlds": len(test_unseen_worlds),
            "test_unseen_lang_sw": len(test_sw),
            "test_heldout_family": len(test_heldout_fam),
            "test_permuted_hop": len(test_perm_hop),
            "test_ood_2hop_passive": len(test_ood_2hop),
            "negation_reparse_subset": len(neg_reparse_rows),
        },
        "seeds": list(seeds),
        "epochs_per_seed": args.epochs,
        "arms": per_arm_results,
        "paired_sign_tests_flops_per_correct_vs_arm_c": comparisons_fpc,
        "paired_sign_tests_accuracy_vs_arm_c": comparisons_acc,
    }

    def strip_clocks(obj: Any) -> Any:
        if isinstance(obj, dict):
            return {k: strip_clocks(v) for k, v in obj.items() if "uncontrolled" not in k}
        if isinstance(obj, list):
            return [strip_clocks(x) for x in obj]
        return obj

    canon_bytes = json.dumps(strip_clocks(receipt), sort_keys=True, separators=(",", ":")).encode("utf-8")
    receipt["canonical_metrics_sha256"] = hashlib.sha256(canon_bytes).hexdigest()

    out_path = Path(args.out)
    out_path.write_text(json.dumps(receipt, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(f"RECEIPT_WRITTEN={out_path.name}")
    print(f"CANONICAL_METRICS_SHA256={receipt['canonical_metrics_sha256']}")
    print(f"VRAM_LEAK_BYTES={vram_leak}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

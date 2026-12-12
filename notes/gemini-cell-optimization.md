# Gemini Cells: Alternating Twin-Harness Co-Optimization

Date: 2026-11-16 (distilled 2026-12-12)
Status: idea. Not adopted.
Owner: ahrazzle
Related design note & empirical record: [`weft-loom#48`](https://github.com/Moissanite-Labs/weft-loom/pull/48) (`notes/gemini-cells.md` and frozen pilot + Block 2 Part A record `experiments/gemini-cells-relay-2026-11-17/`).
Cross-repo pointer: [`Moissanite-Labs/siliquant#5`](https://github.com/Moissanite-Labs/siliquant/pull/5) (as noted by `@ahrazzle` on `#27`, parts of the cross-repo transposition overlap there).

---

## 1. Core Idea: Separating Control Plane from Execution Plane

A single self-modifying cell that edits its own harness entangles its control plane and execution plane: a broken tool schema, dispatcher bug, or serialization error can leave the cell unable to restart or recover.

The **Gemini-cell** proposal splits that seed into an alternating pair of identical starting harnesses $(H_A^{(0)}, H_B^{(0)})$:
- On odd turns, Twin $A$ runs inside its known-good harness $H_A^{(t)}$ to author and restart an upgrade for Twin $B$'s harness $H_B^{(t+1)}$.
- On even turns, Twin $B$ runs inside $H_B^{(t+1)}$ to author and restart an upgrade for Twin $A$'s harness $H_A^{(t+2)}$.
- Because the editing twin stays live outside the restarted target, it acts as an external live hypervisor that can inspect boot failures, read traces, or roll back regressions before handing over the turn.

---

## 2. Capabilities and Payoff Regimes

Each harness $H$ induces two coupled capabilities:
- **Task-solving capability $F(H)$**, measured directly by the benchmark.
- **Meta-engineering capability $C(H)$** (introspection, static checks, diff testing, state tooling), governing how effectively a twin upgrades its counterpart on the next turn.

How cross-coupled scoring $S_A = F(H_B)$ behaves depends on the selection objective:

1. **Zero-sum within-pair ranking ("Gilded Cage" trap):** If $A$ wins iff $S_A > S_B$, then $S_A - S_B = F(H_B) - F(H_A)$. Giving $B$ stronger meta-tooling $C(H_B)$ helps $B$ raise $F(H_A)$ on the next turn, hurting $A$'s relative lead — creating an incentive to inflate narrow task solvers in $H_B$ while starving $C(H_B)$.
2. **Myopic one-step cross-scoring:** Maximizing only immediate $F(H_B^{(t+1)})$ removes sabotage, but still allocates edit budget to immediate task helpers rather than meta-tools $C(H_B)$, plateauing near what $H_0$ can engineer in one hop.
3. **Collective pair scoring or multi-turn round-trip scoring:** Scoring the pair jointly ($S_{\mathrm{pair}} = F(H_A) + F(H_B)$ or round-trip $\Delta F(H_B^{(t+1)}) + \gamma \Delta F(H_A^{(t+2)})$) and competing *across* pairs rather than inside a pair makes investing in $C(H_B)$ instrumentally useful for pushing past the $H_0$ ceiling.

---

## 3. Two Collective-Scoring Sync Iterations (and a Hybrid)

Under collective pair scoring, two update topologies trade off diversity against compounding velocity:

1. **Iteration 1 — Free divergence (bicameral specialization):** No sync rule; Twin $B$ accumulates odd patches ($H_0 \oplus \Delta_1 \oplus \Delta_3 \dots$) and Twin $A$ accumulates even patches ($H_0 \oplus \Delta_2 \oplus \Delta_4 \dots$). Under a per-harness complexity cap $K$, the pair can hold up to $2K$ specialized capabilities and resists monoculture lock-in, at the cost of a growing foreign-codebase tax as $H_A$ and $H_B$ drift apart.
2. **Iteration 2 — Stacked trunk sync (conflict-free leapfrog relay):** Each surgeon fast-forwards its target to the surgeon's own current commit before stacking $\Delta_t$ ($H_0 \oplus \Delta_1 \oplus \Delta_2 \dots$). Sync is always a conflict-free fast-forward, every patch is immediately dogfooded by the next builder, and commit $t - 1$ remains a live $N - 1$ canary while commit $t$ boots — at the cost of collapsing architectural diversity into one trunk.
3. **Two-phase developmental schedule (proposed hybrid):** Run Iteration 2 for $T_{\mathrm{stem}}$ turns to build shared basal tooling on one trunk, then unlock Iteration 1 for specialization.

---

## 4. Proposed Structural Safeguards

- **Compete across dyads, cooperate within dyads:** Keep within-pair payoff positive-sum; select across pairs.
- **Immutable outer referee:** Isolate benchmark code, scoring, and held-out seeds outside both twins' write permissions.
- **Non-regression checkpointing:** Gate turn handoffs on boot checks and non-regression against held-out checks, reverting failed patches automatically.
- **Harness surface-area cap:** Bound total LOC / token / tool budget so twins consolidate rather than accrete brittle bloat.

---

## 5. Status and Link to Empirical Results

This note records only the original conceptual proposal distilled from `@ahrazzle`'s Nov 16 session (with raw browser capture artifacts and personal/session metadata removed). For the fuller scoped design note, game-theoretic prototype, pilot record, and preregistered Block 2 Part A empirical assay (where the pilot's building gap did not hold across the 19 fault-free harnesses assayed), see [`weft-loom#48`](https://github.com/Moissanite-Labs/weft-loom/pull/48).

# Topological Neural Persistence: Structural Monitoring and Weight-Space Limits

Date: 2026-11-17 (revised 2026-12-12)
Status: idea. Not adopted.
Owner: ahrazzle
Primary source: Rieck, Togninalli, Bock, Moor, Horn, Gumbsch & Borgwardt (ICLR 2019), *"Neural Persistence: A Complexity Measure for Deep Neural Networks Using Algebraic Topology"* ([arXiv:1812.09764](https://arxiv.org/abs/1812.09764)).
Related org code & findings: [`Moissanite-Labs/siliquant`](https://github.com/Moissanite-Labs/siliquant) (`persist/` implements 0-D layerwise neural persistence; [`siliquant#30`](https://github.com/Moissanite-Labs/siliquant/pull/30) documents an MST vs. Kirchhoff-Schur effective-resistance blind spot).

Marks: **source result** means a definition, theorem, or benchmark figure summarized from Rieck et al. (ICLR 2019) and not re-run in this note. **proposed** means an open question or potential experiment in this repository that has not been measured here.

---

## 1. Context: Weight-Space Monitoring vs. Input-Data Evaluation

Evaluating neural networks normally depends on running forward passes over a held-out validation split. When validation data is scarce or labels are heavily permuted, validation loss becomes noisy and withholds labeled examples from training. Zero-dimensional neural persistence (Rieck et al., ICLR 2019) monitors the internal connectivity of layer weight matrices directly in parameter space without evaluating input data.

| Feature | Input-Data Validation Monitoring | Topological Structural Monitoring (Neural Persistence, source claim) |
|---|---|---|
| Data dependency | High; requires repeated forward passes over held-out $(X_{\mathrm{val}}, Y_{\mathrm{val}})$. | None; computed directly on layer weight matrices $W_k$. |
| Sensitivity to validation size | Degrades when $N_{\mathrm{val}} \ll N_{\mathrm{total}}$ or when withholding a validation split hurts training. | Independent of validation split size. |
| Computational complexity | Scales with validation set size and network forward-pass cost ($O(N_{\mathrm{val}} \cdot C_{\mathrm{fwd}})$). | Per layer $G_k = (V_k \sqcup V_{k+1}, E_k)$: $O(|E_k| \log |E_k|)$ to sort weights plus $O(|E_k| \cdot \alpha(|V_k| + |V_{k+1}|))$ union-find. |
| Label-noise sensitivity | Noisy or permuted validation labels distort validation loss. | Computed from weights alone; does not read validation labels (training weights still reflect noisy gradients). |

---

## 2. Mathematical Foundations (Source Definitions with Corrected Vertex-Count Bounds)

### Stratified Graph and Edge Filtration (source definition)

Represent an $l$-layer feedforward network as a stratified multipartite graph $G = (V, E)$ with $V = V_0 \sqcup V_1 \sqcup \dots \sqcup V_l$, where edges connect adjacent layers only: layer $k$ is the bipartite subgraph $G_k = (V_k \sqcup V_{k+1}, E_k)$ with $E_k \subseteq V_k \times V_{k+1}$ and vertex count $n_k = |V_k| + |V_{k+1}|$.

Given scalar weights $\phi : E \to W$ and $w_{\max} = \max_{w \in W} |w| > 0$, define normalized edge magnitudes
$$\phi'(e) = \frac{|\phi(e)|}{w_{\max}} \in [0, 1].$$
Sorting the distinct transformed weights in non-ascending order $1 = w'_0 \ge w'_1 \ge \dots \ge w'_m = 0$ defines the superlevel edge filtration
$$G_k^{(0)} \subseteq G_k^{(1)} \subseteq \dots \subseteq G_k^{(m)} = G_k, \qquad G_k^{(i)} = \bigl(V_k \sqcup V_{k+1},\; \{e \in E_k : \phi'(e) \ge w'_i\}\bigr).$$

In 0-D persistent homology, all $n_k = |V_k| + |V_{k+1}|$ vertices are born at threshold $c = 1$. Whenever adding edge $e$ at threshold $d = \phi'(e)$ merges two disjoint connected components, the younger component dies, contributing the finite persistence point $(1, \phi'(e))$ with persistence $\mathrm{pers}(1, d) = 1 - d$. Computing these merges is equivalent to finding a maximum spanning forest via union-find.

**Definition 1 (Layer Neural Persistence, source definition).**
For $p \ge 1$, the raw layer neural persistence of $G_k$ is the $p$-norm of its 0-D persistence diagram $D_k$:
$$NP(G_k) := \|D_k\|_p = \left(\sum_{(c, d) \in D_k} |c - d|^p\right)^{1/p}.$$

### Corrected Upper Bound and Normalization

**Theorem 1 (Theoretical Bounds — corrected from edge count to spanning-tree vertex count).**
Let $G_k = (V_k \sqcup V_{k+1}, E_k)$ be a connected bipartite layer with $n_k = |V_k| + |V_{k+1}|$ vertices and transformed edge weights $\phi'_k(e) \in [0, 1]$. Because a spanning tree on $n_k$ vertices has at most $n_k - 1$ edges, at most $n_k - 1$ finite connected-component merges occur in 0-D persistent homology (plus 1 essential surviving component if recorded as $(1, 0)$). Over finite merges,
$$0 \le NP(G_k) \le \left(\max_{e \in E_k} \phi'_k(e) - \min_{e \in E_k} \phi'_k(e)\right) \cdot \bigl(|V_k| + |V_{k+1}| - 1\bigr)^{1/p}.$$
*(Note: the earlier draft wrote $(|V_k \times V_{k+1}| - 1)^{1/p}$ using total bipartite edges instead of vertices; on a $10 \times 10$ layer, a spanning tree has $|V_k| + |V_{k+1}| - 1 = 19$ finite merges, not $|V_k|\cdot|V_{k+1}| - 1 = 99$.)*

- *Lower bound:* if every edge has $\phi'_k(e) = 1$, all merges occur at $d = 1$, giving $NP(G_k^-) = 0$.
- *Upper bound:* let $b = \max \phi'_k(e)$ and $a = \min \phi'_k(e)$. Assigning $b$ to one edge and $a$ to all remaining edges creates one merge of persistence $0$ and at most $n_k - 2$ finite merges of persistence $b - a$ (or $n_k - 1$ points bounded by $b - a$ when all vertices are born at $b$), bounded above by $NP(G_k^+) := (b - a)\cdot(n_k - 1)^{1/p}$ (or $(n_k - 1)^{1/p}$ over $[0, 1]$).

**Definition 2 (Normalized and Mean Normalized Neural Persistence, source definition).**
For each layer $G_k$ with $NP(G_k^+) > 0$,
$$NfP(G_k) := \frac{NP(G_k)}{NP(G_k^+)} \in [0, 1], \qquad \bar{NP}(G) := \frac{1}{l} \sum_{k=0}^{l-1} NfP(G_k) \in [0, 1].$$

**Theorem 2 (Empirical Bounds — separating finite merges and essential component).**
For a connected layer $G_k$ with $n_k = |V_k| + |V_{k+1}|$ vertices and $m = |E_k| \ge n_k - 1$ edges sorted in non-ascending order $w'_0 \ge w'_1 \ge \dots \ge w'_{m-1}$, the 0-D persistence diagram selects $n_k - 1$ finite spanning-tree merge weights $\tilde{\mathbf{w}} \in [0, 1]^{n_k - 1}$ (plus the single surviving component $(1, 0)$ if included in the diagram convention, giving $n_k$ entries in total). Over the $n_k - 1$ finite merges,
$$\|\mathbf{1} - \mathbf{w}_{\max}\|_p \le NP_{\mathrm{finite}}(G_k) \le \|\mathbf{1} - \mathbf{w}_{\min}\|_p,$$
where $\mathbf{w}_{\max} = (w'_0, \dots, w'_{n_k - 2})^\top$ and $\mathbf{w}_{\min} = (w'_{m - (n_k - 1)}, \dots, w'_{m - 1})^\top$.

---

## 3. Summary of Reported Empirical Results (Rieck et al., ICLR 2019 — source results)

None of the experiments below were run in this repository; they summarize the findings reported in Rieck et al. (2019).

1. **Raw vs. normalized scale distinction (MNIST single-layer perceptron, SGD):**
   - Comparing converging SGD ($\eta = 0.5$, test accuracy $\approx 0.91$) against sabotaged SGD ($\eta = 10^{-5}$, test accuracy $0.38\text{--}0.65$), classical graph clustering coefficients overlapped ($0.40\text{--}0.61$).
   - **Scale clarification:** the unnormalized layer persistence values $NP(G_k)$ reported for that perceptron lie in $[18.2, 19.5]$ (converged) vs. $[23.1, 25.8]$ (sabotaged). Those are **unnormalized** $NP(G_k)$ values (which grow with $(|V_k| + |V_{k+1}| - 1)^{1/p}$), **not** normalized $\bar{NP}(G) \in [0, 1]$. Once divided by the layer upper-bound denominator $NP(G_k^+)$, the normalized metric $\bar{NP}(G)$ lies strictly in $[0, 1]$ (for example, $\bar{NP} \approx 0.45\text{--}0.50$ for converged perceptrons in the regime comparison below).
2. **Regularization on MNIST 2-layer FCN `[650, 650]` (Adam, 50 runs, normalized $\bar{NP} \in [0, 1]$):**
   - Unmodified baseline: $\bar{NP} \approx 0.495$ (test accuracy $\approx 98.1\%$).
   - Batch Normalization: $\bar{NP} \approx 0.525$.
   - Dropout (50%): $\bar{NP} \approx 0.585$ (test accuracy $\approx 98.7\%$).
3. **Validation-free early stopping (Algorithm 2 in Rieck et al. 2019, $\Delta_{\min} = 0$, patience $g$, burn-in $b$):**

| Dataset | Architecture | Mean $\Delta\text{Epochs}$ ($\bar{NP}$ vs. Val Loss) | $\bar{NP}$ Test Acc (%) | Val-Loss Test Acc (%) |
|---|---|---:|---:|---:|
| MNIST | FCN `[50, 50, 20]` | $+0.17$ | $96.16 \pm 0.24$ | $96.16 \pm 0.24$ |
| MNIST | FCN `[300, 100]` | $-0.42$ | $97.85 \pm 0.15$ | $97.85 \pm 0.15$ |
| Fashion-MNIST | FCN `[50, 50, 20]` | $-0.53$ | $86.72 \pm 0.43$ | $86.80 \pm 0.43$ |
| CIFAR-10 | FCN `[800, 300, 800]` | $-1.33$ | $52.19 \pm 3.40$ | $47.12 \pm 4.10$ |
| IMDB | FCN `[128, 64, 16]` | $-1.68$ | $87.35 \pm 0.03$ | $87.28 \pm 0.05$ |

4. **CNN filter approximation and known failure boundary (Algorithm 3 in Rieck et al. 2019):**
   - Approximating unrolled 2-D filter persistence without explicit Toeplitz matrix expansion reduced per-filter cost from $8.77\text{ s}$ to $0.00038\text{ s}$, using $\tau = m + n$ (one surviving component `(1, 0)` plus $m + n - 1$ merges).
   - However, edge-based 0-D persistence degraded early stopping on small CNN kernels (up to $4\%$ test-accuracy drop on Fashion-MNIST LeNet).

---

## 4. Known Limits and Proposed Follow-Up in This Org

1. **Existing implementation & proved blind spot:** `Moissanite-Labs/siliquant` already ships layerwise 0-D neural persistence in `persist/`. As shown by counterexample in `siliquant#30` (and consistent with `notes/flow-shapes-form.md`), 0-D persistence depends only on the maximum spanning tree of $|W|$ and is blind to redundant parallel paths: two bipartite layers with identical MST edge weights `[5, 5, 5, 5, 5]` (tree vs. redundant bipartite graph) have identical 0-D persistence yet differ by `3.22x` in Kirchhoff-Schur effective resistance ($3/5$ vs. $61/327$).
2. **Proposed open questions (unmeasured here):**
   - Whether combining 0-D persistence with effective resistance / spectral diagnostics or sign-lineage statistics (`weft-loom#44`) catches structural weight edits that MST-only persistence misses.
   - Whether persistence-based stopping transfers beyond small MLPs to Transformer linear projections and low-bit quantized training without regressing held-out perplexity.
   - Higher-dimensional persistent homology ($d \ge 1$) on clique/bipartite complexes and persistence-diagram distances across training trajectories.

## Disclosure

Initial draft summarized Rieck et al. (ICLR 2019) from an agent-assisted session without explicit citations or scale checks; this revision restores primary-source attribution, corrects the Theorem 1/2 vertex-count bounds, separates raw $NP$ from normalized $\bar{NP} \in [0, 1]$, and moves the note into the indexed `notes/` lane.

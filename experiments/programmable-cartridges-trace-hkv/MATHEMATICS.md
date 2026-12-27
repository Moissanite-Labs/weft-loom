# What the certificates cover

## Which part of the trace belongs to a task

Take one residual addition at a fixed site, with the same input and routing decisions in every comparison. Unit $u$ is an expert, an attention head after its share of the output projection, or another additive channel. At sample $n$ the contribution is $g_{nu}x_{nu}$ with nonnegative gate $g_{nu}$.

Keep biases and mandatory paths exactly once. Dense output here means $\sum_u g_{nu}x_{nu}$ before any subsequent nonlinearity.

Let $T_u$ contain the tasks for which $g_{nu}>0$ at least once. Give $u$ to the shared bank if $|T_u|\ge2$, to domain $j$ if $T_u=\{j\}$, and quarantine it if $T_u$ is empty. “Universal” means available to every task. No corpus can prove that this support contains every reasoning skill.

This policy never copies a unit between banks. Under the requirement that each observed use be available with only one domain mounted, every multiply used unit must be shared. Hence the policy uses the smallest possible shared support, also for positive per-unit costs. Dense heads with nonzero gates everywhere all remain shared.

Let $M_j$ be diagonal masks in unit space. Then $M_iM_j=0$ for distinct owners and their sum is the identity on observed units. Write $Z_j[n]=\sum_{u\in j}g_{nu}x_{nu}$. With unchanged gates and no unseen activations, summing all $Z_j$ recovers the dense output.

A single correct cartridge recovers each donor row. On held-out rows it can miss newly active known specialists. Unknown units require dense replay. Renormalising the survivors changes this identity.

## Orthogonal readouts

Process the core first, then positive task IDs in ascending order. Let $W$ concatenate previously selected orthonormal columns and $R=I-WW^\top$. Take the first $r_j$ nonzero right singular vectors of $Z_j R$ as $U_j$, with $P_j=U_jU_j^\top$. The rows of $Z_j$ contain **sums** of gated contributions, so their cross terms count. Centre nothing. Approximate the group by $Z_j P_j$.

For any admissible projector $P$ of rank at most $r$ orthogonal to $W$,

$$
\|Z-ZP\|_F^2=\|Z\|_F^2-\operatorname{tr}(P R Z^\top Z R).
$$

In the eigenbasis of $R Z^\top Z R$, the diagonal of $P$ lies in $[0,1]$ and sums to at most $r$. Moving this mass to the largest eigenvalues maximises retained energy and the chosen projector attains it. The loss is $\|Z W\|_F^2+\sum_{i>r}\sigma_i(ZR)^2$.

For any fixed subspace and $y$ in it, $\|x-y\|^2=\|x-Px\|^2+\|Px-y\|^2$. This proves both nearest-point projection and conditional rank optimality. Earlier choices constrain later tasks. There is no claim of a simultaneous optimum over task order or over nonlinear model weights.

For orthonormal frames the exact leakage is

$$
\|P_i P_j\|_2 = \|U_i^\top U_j\|_2 \le \|U_i^\top U_j\|_F.
$$

The outer factors are an isometry and a coisometry. The right singular vector attaining the middle norm lifts through $U_j$. The value is zero under deflation.

For arbitrary full-column matrices $A,B$ replace them by orthonormal bases, or use $\|A^\top B\|_2/(\sigma_{\min}(A)\sigma_{\min}(B))$ as an upper bound for leakage of their range projectors. Disjoint weight indices alone give no such guarantee in output space. Two separate units can write the very same vector.

For $S$ a set of domains define $Y_S=Z_0P_0+\sum_{j\in S}Z_jP_j$. In particular $Y_{\{a,b\}}=Y_{\{a\}}+Y_{\{b\}}-Y_\varnothing$. The corresponding sum of projectors is an orthogonal projector.

In the lifted space of unit traces the masks also remove cross terms. The total output error is at most the sum of the individual residual norms and norms of omitted groups. Equality with dense requires zero aggregate residual. A later dense mixing layer can recreate overlap. At a linear readout $H_u A_u$, store $A_u U_j$ and expand once by $U_j^\top$ after the gated sum.

## Executed depth and cache size

Let $L$ count actual attention visits including repeated visits to tied weights. Each visit has $T=H+C$ rows of width $d$ per KV head. The most recent $C\ge1$ are local. Partition visits in order into $G=\lceil L/s\rceil$ groups, each of span at most $s$. For the older $H$ rows store the last visit of each group.

For each of K and V separately, store $H\times r$ coefficients and a $d\times r$ basis if $r<d$. With $r=d$ store raw rows. Each key block of size at most $b$ has two length-$r$ extrema vectors.

For equal element width $w$ bytes, $B=\lceil H/b\rceil$, the exact **array payload** is

$$
D=2wLTd,\qquad M=2w\left(LCd+Gr(H+B+d\,\mathbf{1}_{r<d})\right),\qquad \rho=D/M.
$$

The factor two covers keys and values, or lower and upper key bounds. Add $m$ bytes of metadata, padding and private retained rows by replacing $M$ with $M+m$. For mixed precision sum the individual array sizes.

Separate unique KV heads from query heads. Compare against the actual baseline if layers already share KV. Host headers, allocator capacity, prefill workspace, dense fallback and weights are outside this payload. Disabling the index analytically, $G=1,r=d$ recovers the LastKV count $T+(L-1)C$ per feature. Tying weights by itself saves no cache slots.

**Causality.** The prefix must be complete at every visit before using its final anchor. A current token reads its own visit's query and local KV. A refit with later tokens is invalid for replaying earlier answers.

The engine fits a frozen prefix snapshot. For the next snapshot, refit from a newly finalised prefix or retain separate immutable chunks and charge each basis and index. A new loop visit that lacks dense history requires explicit prefix replay or an explicitly approximate anchor. The toy extra pass reuses the last available history and tests its result before accepting it.

## Perturbation of attention

Fix the same allowed keys and one query $q$. Use row Euclidean norm and define $Q\ge\|q\|_2$. Let $\delta_K$ bound the maximum row change between consecutive visits of a group, and let $\tau_K$ bound the anchor's maximum row reconstruction error. Use the analogous value quantities.

A rank-$r$ truncated SVD admits $\tau_K=\sigma_{r+1}(K_{\rm anchor})$ because every row norm is at most the operator norm. The squared omitted Frobenius tail gives another bound.

In singular coordinates the squared action on query coefficients $a_i$ is $\sum_{i>r}\sigma_i^2 a_i^2\le\sigma_{r+1}^2\sum_i a_i^2$.

Include quantisation and factor roundoff as additional residuals or directly certify reconstructed rows.

At distance $j$ from the anchor, put $E_K=j\delta_K+\tau_K$, $E_V=j\delta_V+\tau_V$ and $\epsilon=QE_K/\sqrt d$. The triangle inequality and Cauchy-Schwarz bound the worst logit change by $\epsilon$. For changed queries add $\|q-\hat q\|\max_i\|\hat k_i\|/\sqrt d$. Arbitrary masks, changed positions and omitted additive biases need separate treatment.

For probabilities $p$ the softmax derivative in direction $h$ has entries $p_i(h_i-\mathbb E_p h)$. Its one-norm is at most $\sqrt{\operatorname{Var}_p h}\le\|h\|_\infty$. Integrating along the logit segment gives $\|p-\hat p\|_1\le\epsilon$.

The log-partition second derivative along that segment is the same variance. Integrating with weight $1-t$ bounds either KL direction by $\epsilon^2/2$ for full support. Dropping any positive mass makes forward KL from the dense distribution infinite. The reported divergence is therefore **probability L1**.

### Bounding skipped blocks

In key coefficient coordinates put $z=U_K^\top q$. For each block compute the unscaled upper bound $u=z_+\cdot\mathrm{hi}+z_-\cdot\mathrm{lo}$ with $z_-=\min(z,0)$. The best hot dot product $m$ is always retained. For $u<m$, a block of $n$ tokens has probability at most

$$
n\exp(-(m-u)/\sqrt d)\le n(1+(m-u)/(64\lceil\sqrt d\rceil))^{-64}.
$$

This follows from $1+x\le e^x$. Accumulate only costs fitting the budget $\beta$. Python uses fractions of the actual binary inputs. C++ encloses projected query components and rounds bounds outward with adjacent doubles, using an upper enclosure of $\sqrt d$ instead of the integer ceiling.

Use IEEE binary64 with gradual underflow, default rounding, no contraction and no fast math. The two policies can legitimately skip different blocks.

Costs bound the mathematical softmax on the stored factors. Computed floating softmax roundoff is separate.

Renormalising after dropping mass $\alpha$ changes L1 by exactly $2\alpha$. With $V_*=\max_i\|v_i\|$ the end-to-end **single attention read** bounds are

$$
A=\min(2,\epsilon+2\beta),\qquad
\|p-p_{\rm kept}\|_1\le A,\qquad
\|y-y_{\rm kept}\|_2\le E_V+V_* A.
$$

Use dense $V$ for the distribution difference and the kept distribution for the value residual. Downstream error at visit $l$ obeys $e_{l+1}\le L_l e_l+b_l$ only with a valid Lipschitz constant $L_l$ for that transition and a local perturbation bound $b_l$. Unroll by substitution. Sharing weights or preserving a norm does not imply contraction.

### Exact depth test

For any layout the target interval is exactly $4M\le D\le16M$. A sufficient error test is $A<1/1000$ and $E_V+V_* A<1/1000$ using $j\le\min(s,L)-1$. These inequalities test a certificate. Failure leaves actual error open.

In the dyadic family use one group, $d=16,r=C=8,b=32$, $H=\lceil512L/31\rceil$. Then $H-\lceil H/32\rceil=16L$ and $M=2wTd$. Thus $\rho=L$. With $Q\le4$, $\delta_K,\tau_K\le1/16384$, $V_*\le1/4$, values scaled by $1/4$ and $\beta=1/100000$, the L1 envelope is $L/16384+1/50000$. The integer depths meeting both tests are exactly $4$ through $16$. At $17$ the L1 envelope crosses the threshold.

The verifier checks the combined row bound directly for all thirteen recorded layouts over rational interpretations of the stored binary factors. It does not assume that a numerical SVD is exact.

For a counterexample at arbitrarily large depth use a query giving logits $(1,-1)$ and an anchor giving $(-1,1)$. Their L1 distance is $2(e^2-1)/(e^2+1)>4/3$. Adding the same very negative hot logit preserves the violation. No depth alone certifies attention accuracy.

## Causal spectral monitor

For consecutive signed integer traces $x,y$ take the two-point Fourier components $x+y,x-y$. The fraction of energy at the alternating frequency is

$$
f=\frac{\|x-y\|^2}{2(\|x\|^2+\|y\|^2)}.
$$

For equal nonzero norms $f=(1-\cos\theta)/2$. The general form also responds to amplitude drift. The two-zero case abstains. Compare by integer cross products with $1/8,1/3,3/4$, using equality to enter the stronger action. The actions in order are keep, swap to a proposed domain, run one more pass and verify. Thresholds are explicit engineering choices with no fitted labels.

New trace quantisers or different scales can change the decisions. C++ accepts signed 16-bit lanes up to $2^{20}$ entries, so even $8\sum(x_i-y_i)^2<2^{56}$ fits signed 64-bit arithmetic.

The monitor observes drift. A correct computation and an incorrect one can have identical features, for example when the answer depends on a fact omitted from the trace.

Every deterministic sensor then returns the same decision in both worlds. No calibration-free sensor can certify factual truth on arbitrary inputs. The separate checker must have an independent specification. Dense replay checks consistency with a reference model and can repeat its mistakes.

## Formal boundary

Local43.lean works over rational forms with explicit symmetry, subtraction, nonnegativity, adjoint and isometry premises. It proves projection, least loss, cross effects, additive composition, mask union, the discarded singular-coordinate inequality and monotonic threshold comparisons.

The leakage lemma takes a bound on the coordinate overlap as its premise. The spectral lemma takes a bound on discarded axes and proves the action bound for arbitrary lists.

Neither imports a spectral decomposition theorem. Softmax analysis, cache layout, task semantics, real SVD existence, floating implementations and inference quality remain outside Lean.


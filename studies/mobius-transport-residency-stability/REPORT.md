# Operator convergence study

**Decision.** Pilot the directional mass gate for marked retrieval, keep the ordered graph lane for exact tasks, and use a two-sided loop-count test before tuning. The ball has a sharp one-step Euclidean gain **1.742068386…** for a common frozen field. Two steps already admit **1.948×** expansion. A state-dependent drive can exceed 1.81× in one step.

| What to share upstream as mathematics or CPU evidence | What to ship for internal evaluation | Stop condition |
|---|---|---|
| Fixed-axis boost cocycle, regularized order defect and the two-effect commutation theorem | weft-loom #81 and Weft: diagonal bypass, optional mass, exact graph answers retained | No demonstrated general sequence advantage. Hybrid ties mass alone on its replicated win |
| Loop window and a one-token feasibility loss | HoloEmit, SiliKernels and SiliQuant: `layout`, `plan`, `k_window`, `certified_frontier` with trusted build evidence | Reject incomplete logs, spills, FP32 failures or a noncompetitive measured frontier |
| Sharp frozen-field bound, two-step counterexample and antipode failure | HoloSphere and CrystalSpinor: scaled norms, pole tests and paired secants for the whole update | Reject universal contraction or norm-only validation |

**Scope and evidence.** N0 denotes an anchor fact or standard identity, N1 a local derivation or reproducible experiment, N2 a candidate contribution without a priority claim. No novelty search. Inputs were our earlier audit (sections 2-4), a reference README, theory, graph limits and two named test scripts, earlier operator audit findings, and an interface contract. The R4 receipt records their study-time hashes. Only audit equations and measurements enter from the restricted project. No access to its checkout, external models, networks, accelerators or organization writes. The pack is independent of those inputs at replay.

## 1 · A transport, a gate and a matrix average

| Operator | Composition and reversal | Key-only weighting at zero query | Source of order information |
|---|---|---|---|
| A · RoPE + ALiBi | Signed rotations form a group. The scalar prior multiplies along additive distances | Exponential distance prior | Slot phases and distances |
| B · Loxo-Rel | Signed similarities form a group. Bounded damping composes on monotone paths | Optional distance prior | Lag-dependent scores. Ordered products belong to the graph lane |
| C · board boost | Ideal one-axis subgroup before distance, cap, normalization and clipping restrictions | Direction and distance | Distance to query, plus a possible defect under reapplication |
| D · Hermitian average | Positive weights normalized jointly, no displacement group in general | Diagonal masses, possibly plane-content dependent | Positional inputs or masks. Matrix summation is permutation symmetric |
| E · braided score | B content times C mass in unnormalized attention | Same gate as C | Both lag and direction |

### From B to C

**N0.** With fixed length unit, $G_t=e^{-\beta^2t}R(\omega t)$ gives $G_tG_s=G_{t+s}$, including signed inverses. With $|t|$ in the gain, a path of variation $V$ incurs the extra factor $e^{-\beta^2(V-|\sum t|)}$. For a nonzero dilation this factor equals one exactly on monotone paths. A recovers the phase at zero dilation. Neither plane group is non-Abelian. On five states, executing $(01)$ then $(12)$ sends 0 to 2, reversing them sends it to 1. The graph fold distinguishes both at any padding length. Any fixed query using an unordered bag of the same records collides, including a matrix average. Distinct positional tags can remove that collision.

**N1 · mass is the homogeneous coordinate.** In the ideal chart write $u=k_0/n$, $v=k_\perp/n$, with $n=\|k\|>0$. Put $z=e^{-\phi}$, $t=(1-z^2)/(1+z^2)$, $s=2z/(1+z^2)$, $g=1+ut$. Acting on $(u,v,1)$ with

$$
L_z=\begin{pmatrix}a&0&b\\0&zI&0\\ b&0&a\end{pmatrix},
\qquad a=(1+z^2)/2,\quad b=(1-z^2)/2
$$

gives last coordinate $m=a+bu=ag$ and, after division, $F_z=((u+t)/g,sv/g)$. Use $k'=nF_z$ in $q^\top k'/\sqrt{d_h}-\delta d+\log m$, leaving the values unchanged. The lift has eigenvalues $1,z,z^2$ on fixed subspaces. Thus $L_z L_w=L_{zw}$ and $m_z(x)m_w(F_z x)=m_{zw}(x)$. The coordinate $v/(1+u)$ scales by $z$ away from the south pole, exactly the dilation chart of B. The verifier multiplies these lifts as polynomials.

For all signed rapidities this is an Abelian group. For uncapped nonnegative scalar distances it is a semigroup. For actual increments $a_1,a_2$, define $\phi_i=\min(8,\eta\|a_i\|)$ using the board metric. The path relative to the direct ideal map is $F_{\exp[-(\phi_1+\phi_2-\phi_{12})]}$, where $\phi_{12}$ uses $a_1+a_2$. This loop defect is distinct from the *commutator*, which is identity. Out and back costs $2\phi_1$. Equality as operators requires additive rapidity, though poles may coincide. Two saturated positive steps defeat a semigroup in distance.

**N2 · re-estimating the radius alone breaks commutation.** Use the audited $n^2=\|k\|^2+10^{-12}$ and start at zero. In units of $10^{-6}$, a first boost with parameter $a$ leaves axial coordinate $a$. The next norm is $h=\sqrt{1+a^2}$, so applying $b$ yields $(a+bh)/(1+ab/h)$. Take collinear grid distances 1 and 2 at $\eta=\log 2$, hence $a=3/5,b=15/17$ ($z=1/2,1/4$). The two orders lie in $(1.120,1.122)$ and $(1.203,1.205)$ by rational square bracketing. Distance 3 gives $63/65$. Neither clip nor cap binds. This is a defect of repeated key transformation, with no implied sequential application in ordinary attention.

At a fixed head and distance, $m>0$ and $\partial_u\log m=(1-z^2)/(2m)$ for $u$ clipped to $\pm0.999999$. Mass is purely positional on an allowed set iff $z=1$ or the clipped direction is constant there. Saturated clips identify keys within a plateau. Row constants cancel under softmax, and the diagonal fixes that gauge. At zero distance, returning the original key and unit mass restores **exact diagonal logits** for every query. Without bypass, equality requires $q_0(nu-k_0)=0$. For $\epsilon=10^{-12}, k_0=(1-\epsilon)/2,n=(1+\epsilon)/2$, clipping loses $999998000001/(2\cdot10^{18})$. Bypass cannot restore composition, continuity at a clipped key, unit self-attention probability or a continuum scale symmetry with fixed rates.

### D · positive effects and the limits of coupling

**N0/N1.** For plane energies $p_r$ summing to one, $a_r=e^{-(\lambda_r-l)\tau/2}$, $l=\min\lambda_r$, the rotated score uses $\sum_r a_r\langle q_r,k_r\rangle/\sqrt{\sum_r p_ra_r^2}$. Its head mass is $K=e^{-l\tau}\sum_r p_ra_r^2>0$. Combine paired scores with diagonal $\beta_i s_{ii}$ and cross term $\sqrt{\beta_1\beta_2}[\kappa_x(s_{12}+s_{21})-i\kappa_y(s_{12}-s_{21})]/2$. Preserve the scalar part and map a traceless radius $r_0>3$ to $3+\tanh(r_0-3)$. For the capped Hermitian $H=hI+u\cdot\sigma$ with Pauli matrices and $r=|u|<4$,

$$
W=D_K e^h(\cosh r\, I+\mathrm{sinhc}(r)u\cdot\sigma)D_K,\quad
D_K=\mathrm{diag}(\sqrt{K_1},\sqrt{K_2}),\quad \mathrm{sinhc}(0)=1 .
$$

Here $\mathrm{sinhc}(r)=\sinh(r)/r$ otherwise. Congruence gives $W\succ0$ and $\det W=K_1K_2 e^{2h}$. For $T=\sum W_j=\mu I+w\cdot\sigma$, $S=T^{-1/2}$,

$$
\det T=(\mu-|w|)(\mu+|w|),\qquad
\kappa_2(S)=\sqrt{(\mu+|w|)/(\mu-|w|)} .
$$

With $\rho=\sqrt{\det T}$, $S=\mathrm{adj}(T+\rho I)/(\rho\sqrt{\mathrm{tr}T+2\rho})$. Exact singularity for PSD inputs requires a common null direction, impossible with any strictly positive term. Zero masses from masking or underflow, cancellation in the determinant and global rescaling are separate hazards. $10^{-24}I$ has condition one. Unit diagonals with off-diagonal $1-10^{-12}$ give squared condition $2\cdot10^{12}-1$. Rescale jointly, test the relative gap, and flag singular or regularized cases. No universal absolute floor follows.

Increasing any $W$ in Loewner order increases $T$ and decreases $S$ by the positive resolvent integral for $T^{-1/2}$. Exponentiation preserves order on commuting logs. In general take $A=\mathrm{diag}(3,0)$, $B=I+3pp^\top$, $p=(35,12)/37$, in units $\log 2$. $B-A$ has positive first pivot and determinant $73/1369$, while $\det(2^B-2^A)=-3160/1369$. Neither cap binds. Even a fixed effect can redistribute. Increase $T$ from $I$ to $I+3(1,1)(1,1)^\top/2$ holding $W=\mathrm{diag}(1/2,1/8)$ fixed. Then $\det(W-SWS)<0$.

For $W_j=\mu_jI+w_j\cdot\sigma$, the commutator is $2i(w_i\times w_j)\cdot\sigma$. Both couplings can be nonzero with collinear axes. Nonparallel axes suffice even with only real cross terms. Matrix logarithms have parallel-to-original traceless axes, so the local BCH expansion of $\log(e^{t\log W_i}e^{t\log W_j})$ has order-sensitive quadratic term $t^2[\log W_i,\log W_j]/2$. The average uses a **sum**. Its effects $E_j=SW_jS$ are positive and sum to $I$, giving $y=\sum_j E_jv_j$. Two effects always commute. Three need not, as witnessed by $I+X/2,I+Z/2,2I-(X+Z)/2$ with Pauli $X,Z$ and total $4I$. Simultaneously diagonalizable effects reduce to two scalar probability mixtures in a common basis.

**N2 · exact XOR with two commuting effects.** Let $x,y=\pm1$, $W_1=I+8xX/9,\ W_2=I+8yZ/9$, $v_1=xe_2,\ v_2=ye_2$. These logs have traceless radius $\operatorname{atanh}(8/9)<3$, realizable with independent query axes, equal masses and a common scalar rescaling. Then $\rho=14/9$ and $(E_1v_1+E_2v_2)_1$ is zero for equal signs and $4/7$ otherwise. A **single scalar** softmax with local keys and values, fixed query and affine threshold has additive decision numerator after clearing its denominator. Opposite-corner sums must agree, ruling out XOR. With $h$ such heads an affine decision has degree at most $h$ after clearing positive denominators. Its correlation with parity on the uniform cube of more than $h$ independent bits is zero by monomial cancellation, excluding strict separation.

A separate limit holds for one D read of two exchangeable token types. In the count $t$ of type one, $T$ and the tensors $\sum W_j\otimes v_j$ are affine. Clear the positive whitening denominator. Any real affine threshold becomes $P_3(t)+\sqrt{\det T(t)}Q_2(t)$ by the adjugate formula, with degrees at most 3 and 2. Its zeros solve a polynomial of degree at most six after squaring. If that polynomial vanishes identically, analyticity on the SPD interval forces one factor identically zero, leaving zero or twice a polynomial times a positive radical. Strict count parity for seven or more bits is impossible. This latter bound assumes exchangeability. Neither argument excludes deeper position-aware networks.

### Matched CPU ablation · N1

Single causal read at the last slot. Two complex channels give four real components per Q, K, V and output. All arms share the exact examples, fixed encodings, and an affine ridge readout per task with **10 trainable scalars**, or **25** for five classes. Fit 800 balanced examples at length 16 with ridge 0.001 on slopes, freeze, and test 400 per length per seed (81, 137, 911, 2027, 4242). Binary64 scalar C++, no learned projections or graph outputs. Width and fitted count match. Arithmetic cost and fixed operator constants differ.

A uses $-0.21d$ relative angle. B adds $e^{-0.04d}$ content damping. All use $e^{-0.004d}$ prior except B0, our slope-free B control. C uses $\eta=0.55$ with cap 8 and diagonal bypass. E multiplies B weights by C mass only. D uses A phases, a single plane per head, common rate, both couplings one, $\beta_i=1/\sqrt2$ and the audited smooth radius cap. With one plane the differential attenuation cancels. These are restricted operator probes.

Targets are AB versus BA at two random slots among identities, the image of 0 after a random $S_5$ word, full bit parity, the most recent random sign, the sign at a unique positive axial key among negative keys with **zero query**, and XOR at the two newest slots with zero padding. The XOR encoding uses the two-axis construction before positional changes. Padding remains in every denominator. Labels use exact discrete generation, including forcing the last permutation to the sampled class. Accuracy in percent over 2,000 tests per row follows.

| Task | L | A | B | C | D | E | B0 |
|---|---:|---:|---:|---:|---:|---:|---:|
| order | 16 | 50.15 | 60.55 | 79.85 | 86.80 | 89.20 | 60.05 |
| order | 64 | 51.65 | 60.75 | 50.00 | 50.00 | 50.00 | 59.85 |
| order | 256 | 50.25 | 51.20 | 50.00 | 50.00 | 50.00 | 50.05 |
| order | 512 | 47.40 | 50.00 | 50.00 | 50.00 | 50.00 | 50.00 |
| S5 | 16 | 18.80 | 19.30 | 20.45 | 19.20 | 21.15 | 19.45 |
| S5 | 64 | 18.90 | 20.85 | 18.90 | 18.85 | 18.80 | 20.75 |
| S5 | 256 | 19.80 | 19.35 | 19.50 | 19.70 | 19.90 | 19.85 |
| S5 | 512 | 19.65 | 20.05 | 20.55 | 20.10 | 20.25 | 19.85 |
| GF2 | 16 | 49.80 | 50.75 | 51.00 | 49.35 | 49.35 | 50.95 |
| GF2 | 64 | 49.80 | 48.90 | 49.00 | 49.65 | 50.35 | 47.95 |
| GF2 | 256 | 48.05 | 50.95 | 50.00 | 50.15 | 50.05 | 49.75 |
| GF2 | 512 | 48.20 | 49.65 | 50.00 | 49.95 | 49.95 | 48.50 |
| latest | 16 | 70.80 | 72.70 | 61.40 | 80.70 | 72.70 | 72.45 |
| latest | 64 | 59.00 | 67.95 | 57.15 | 56.65 | 67.95 | 66.95 |
| latest | 256 | 55.00 | 60.25 | 52.60 | 52.70 | 60.25 | 56.85 |
| latest | 512 | 56.40 | 62.35 | 54.00 | 54.70 | 62.35 | 56.50 |
| marker | 16 | 60.50 | 60.50 | 76.30 | 60.50 | 76.30 | 60.45 |
| marker | 64 | 54.35 | 54.35 | 75.40 | 54.35 | 75.40 | 54.20 |
| marker | 256 | 53.30 | 53.30 | 61.30 | 53.30 | 61.30 | 52.60 |
| marker | 512 | 52.65 | 52.65 | 55.40 | 52.65 | 55.40 | 52.95 |
| xor | 16 | 48.80 | 48.80 | 63.45 | 100.00 | 48.80 | 48.80 |
| xor | 64 | 50.00 | 50.00 | 24.75 | 50.00 | 24.75 | 50.00 |
| xor | 256 | 50.00 | 50.00 | 50.00 | 50.00 | 50.00 | 50.00 |
| xor | 512 | 50.00 | 50.00 | 50.00 | 50.00 | 50.00 | 50.00 |

**Kill gates.** E’s order score fell from 89.2 to 50. D’s XOR score fell from 100 to 50. Shuffling records at length 16 gave 48.4 and 51.3 respectively. Full $S_5$ and GF(2) stay near chance. B and E tie on latest sign, beating A at both long lengths on every seed, while C and D trail. Across the main grid, shuffled-label scores span 47.75-52.60% binary and 19.15-21.90% five-class. These are descriptive comparisons across many probes.

**Marker replication.** At 512 the initial C/E win had 486 favorable versus 431 adverse disagreements against A or B (pooled two-sided binomial tail 0.07449). After that observation, before new runs, set a fresh gate of at least seven winning seeds out of eight at **each** long length and pooled null-label and broken-key accuracy within two points of 50%. Same settings, seeds 9001-9008, 1,000 tests per seed. All columns after length are counts out of 8,000.

| L | A=B=D | C=E | C null labels | C shuffled records | C keys only shuffled | C wins vs A | C losses vs A |
|---|---:|---:|---:|---:|---:|---:|---:|
| 256 | 4239 | 4799 | 4011 | 4797 | 4020 | 2059 | 1499 |
| 512 | 4064 | 4350 | 4010 | 4396 | 3971 | 1955 | 1669 |

**Pass only for mass on this task.** All eight seeds won at each length. Advantages were 7.0 and 3.575 percentage points. Moving intact records preserves the task, breaking the key-value pairing removes the gain. The zero query forces C and E to agree, ruling out evidence here for hybrid synergy. This narrow result leaves general training and graph execution advantages unestablished.

## 2 · A byte frontier for the specified sm_89 envelope

**N0 hardware inputs, N1 schedule.** The RTX 4060 budgets are 99,840 B safe, 101,376 B opt-in per CTA, 33,554,432 B L2 and 8,589,934,592 B VRAM. No other runtime reservations in this optimistic model. Batch one, full-width projections, $F=d_{\rm ff}$, $H\mid D$, $K$ loops. The requested anchors do not specify a production packing ABI. The following symmetric, group-64 W4A8/W8A8 profile is a proposed explicit contract. Change the grouping, buffers or actual concurrency and recompute.

### Phase polygon

Let $A(x)=16\lceil x/16\rceil$, $[x,\ldots]=\sum A(x)$. Fix input channels $C=4$, squeeze $s=16$, readout $q=16$, mass scratch on. Put $p=A(D)$, $h=4$ if $H\ge8$ and divisible by four, otherwise $h=H$, $a=hD/H$, $o=2(A(a)+8)$, $U=2N(p+8)$. Pin optional sphere state $t\in\{0,1\}$ and $M$ macro rows (both zero by default). No hidden eviction. Reserve one streamed 64-element weight and activation group with separate half scales, $b\in\{4,8\}$.

$$
\begin{aligned}
P_0&=[4ND,2NDt,4MD,U,4C]+[8b,2,64,2],\\
L_s&=A(2Np)+\max\{A(U),[6Na,8Nh,No\,{\bf1}_{H>h}],A(16D+4s)\},\\
L_f&=A(2N(A(F)+8)),\quad L_i=A(NC),\\
L_o&=A(12D+4q),\qquad L_m=[2Mp,6Ma,Mo],\\
P&=P_0+\max(L_s,L_f,L_i,L_o,L_m).
\end{aligned}
$$

For aligned base and mutually reusable phases, disjoint simultaneous extents force this peak and reusing the same suffix attains it. **R1** requires every $P_0+L_j\le S$ for the chosen cap (all five phases). Given the other tests, $F\le16\lfloor(\lfloor(S-P_0)/(2N)\rfloor-8)/16\rfloor$. These half-spaces form a feasibility polygon in allocation coordinates. Padding makes the shape boundary a staircase. R1 keeps computational state between ticks while streaming weights. For *all* weights and retained KV on chip as well, require $P+W+KJ\le S$. Computability, alignment, static SMEM, register use, specialization and occupancy need separate evidence.

### Residency and the actual crossing of 2×

Write $G_b(r,c)=[r\lceil bc/8\rceil,2r\lceil c/64\rceil]$ for byte-padded rows and one FP16 scale per row group in a separate aligned array. Thus

$$
W=4G_b(D,D)+2G_b(F,D)+G_b(D,F),\quad
A_8=G_8(N,D),\qquad J=2H G_8(N,D/H).
$$

**R2** after tiling uses two A8 buffers, one KV slice per loop retained, one shared weight block, no materialized score matrix or additional global scratch. Simultaneous live bytes $L=W+2A_8+KJ$ must fit L2. The untied VRAM requirement adds $(K-1)W$. Fitting permits residency. It cannot force hits.

Charge a write and a read for each activation and KV slice per tick, $X=2K(A_8+J)$, a declared common traffic budget. At the cold-fill boundary charge this whole budget and one load per distinct block. With equal work the intensity ratio is $(KW+X)/(W+X)$. At the SM link both move $KW+X$, giving **1×**. To price both links explicitly let $\lambda$ be the relative cost per SM-link byte and add $\lambda(KW+X)$ to both denominators. This model estimates sensitivity to link costs. For strict gain above two the exact hot window is

$$
s_\lambda=(1-\lambda)W-2(1+\lambda)(A_8+J)>0,\qquad
1+\left\lfloor\frac{2W}{s_\lambda}\right\rfloor\le K\le
\left\lfloor\frac{C_{L2}-W-2A_8}{J}\right\rfloor .
$$

This follows by cross multiplication. Also apply VRAM limits to any matched physical comparison. With $\lambda=1$ the window is empty. Cache hits on common traffic, recomputation or repeated weight fills change the equation. R2 includes hot schedules with gain at most two.

**N2 · exact boundary witnesses.** Default $K=4$. Each pair changes only the stated variable. All storage figures are bytes. The first three rows separate state persistence from full pinning.

| $D,F,H,b$ or fixed inputs | Change | Before → after |
|---|---|---|
| $N=64,D=96,H=8,b=4$ | $F=464\to465$ | 98,448 → 100,496 crosses safe |
| same | $F=480\to481$ | 100,496 → 102,544 crosses opt-in. Both W8 peaks add 32 |
| $N=D=48,H=4,b=4$ | $F=335,336,337$ | Full 100,336 / 100,368 / 102,048. Cold gains $5828/2915,2,1300/649$ |
| 512,2048,8,4 | $N=351\to352$ | Hot gains $104383/52159\to3265/1633$ straddle 2 |
| 512,2048,8,8 | $N=682\to683$ | $11261/5629\to202795/101419$ |
| 512,2048,8,4 with $\lambda=1/4$ | $N=140\to141$ | $104375/52151\to417985/209089$ |
| 512,2048,8,8 with $\lambda=1/4$ | $N=272\to273$ | $1535/767\to811045/405541$ |
| 1024,4096,16,4 | $N=2333\to2334$ | 33,550,144 → 33,560,448 crosses L2 |
| 1024,4096,16,8 | $N=1538\to1539$ | 33,544,320 → 33,554,624 crosses L2 |
| 8192,32768,128,4 | $N=94927\to94928$ | 8,589,860,352 → 8,589,942,784 crosses VRAM |
| 8192,32768,128,8 | $N=88572\to88573$ | 8,589,867,008 → 8,589,949,440 crosses VRAM |

**One token can remove every legal loop count.** At $D=1024,F=4096,H=16,\lambda=0$ the W4 window goes from $[9,9]$ to $[10,9]$ at $N=1094\to1095$. W8 goes from $[4,4]$ to $[5,4]$ at $1365\to1366$. Smaller weights ease residency but can reduce the benefit of tying.

**R3.** $L>C_{L2}$ excludes simultaneous residency. $L>C_{\rm VRAM}$ excludes a fully local allocation for this schedule. Streaming, host placement, recomputation or sharding remain choices. For fixed routed bytes on the directed 432-node fabric, $T\ge\max(\max_e b_e/C_e,\max_U b_{\rm req}(U)/C_{\rm out}(U),T_{\rm crit})$ by serialization, unavoidable outward demand after aggregation and dependency order. With the contract’s equal shortest-path split, 128 B per ordered pair, three outgoing lanes at 32 B/time each and a six-hop dependency at 100 time/hop, peak-edge, singleton-cut and path lower bounds are $3102,1724/3,600$. Peak coefficient $1551/2$ is an input from the contract. Tying alone removes no compulsory messages.

### Executable promotion policy

**N1.** The earlier audit observed 25/34 accepted records below 98% FP32 agreement. `qualify(trust, record)` and `certified_frontier(pairs)` implement a stricter decision layer.

* Bind SHA-256 identities for workload, plan, binary, toolchain, dataset, FP32 reference and results to independent evidence. Include the exact base/split inventory and raw log digests. Reject duplicate keys at ingestion. `fixture()` shows the typed schema using synthetic identifiers.
* Require one complete record per expected symbol, positive register count, static plus dynamic SMEM within budget and literal nonnegative integer stack/store/load counts all zero. Missing, duplicate, foreign and boolean fields fail. Fabricated defaults are forbidden at extraction. A trusted extractor must preserve absence and independently bind the numeric tuple. This layer cannot recover an absence erased by a parser.
* Require the full positive validation count and $98n\le100h\le100n$ separately for precision-matched and FP32 hits. Reject differing cohorts. Minimize latency and resident bytes and maximize both hit counts on the surviving frontier. Fail the sweep on invalid evidence. This is a policy and schema. Hardware logs, reference generation and timing remain integration work.

## 3 · Geometry and stability

Use Euclidean distance in scaled ball coordinates $x=\sqrt c\,x_{\rm physical}$ at fixed $c>0$. Gains are unchanged by a common scale. Sphere distances below are chords. All one-step bounds hold with a common frozen drive.

**N0 · Cayley and sphere.** For $A=[B]_\times$, the rotation $(I-A)^{-1}(I+A)$ has determinant one and preserves distances by skew symmetry. For Type 12 put $p=\tanh(\|B\|/2)\widehat B$, $a=1+\|p\|^2/4$, $d_x=a^2+\|p\|^2+2ap\cdot x$ and $C=a^2-\|p\|^2$. The action is $(Cx+2(a+p\cdot x)p)/d_x$. On the unit sphere it equals inversion about $-p/a$ followed by scaling and translation. Therefore

$$
d_x\ge (1-\|p\|/2)^4\ge 1/16,\quad
\frac{\|F(x)-F(y)\|^2}{\|x-y\|^2}=\frac{C^2}{d_xd_y},\quad
\mathrm{Lip}(F)=\left(\frac{1+\|p\|/2}{1-\|p\|/2}\right)^2\le9 .
$$

Approach the antipode tangentially for sharpness. Opposite fields invert the sphere action. A squared-norm defect multiplies by $C^2/d_x^2$, as large as 81 at the limiting antipode. Thus projection can fix length while losing direction.

**N0/N1 · ball trap and energy.** Set $\alpha=3/20,\ R=19161/20000,\ B_*=3/5$, $r=\|x\|$, $u=x/(1+\alpha r^2)$, $v=\sqrt c B/\sqrt{1+25c\|B\|^2/9}$, $b=\|v\|<B_*$. With $D_0=1+2u\cdot v+\|u\|^2b^2$,

$$
Y=\frac{(1+2u\cdot v+b^2)u+(1-\|u\|^2)v}{D_0},\qquad
1-\|Y\|^2=\frac{(1-\|u\|^2)(1-b^2)}{D_0}.
$$

Write $f(r)=r/(1+\alpha r^2)$. Its derivative is positive on $[0,R]$. The identity puts the largest radius at parallel drive, where $(f+b)/(1+fb)$ increases in both arguments. At the corner this is $65626295289/68500358815$, whose square is below $R^2=0.9178598025<0.91786$. Antiparallel drive gives $1/D_0\le(1-f(R)B_*)^{-2}<4.09$. This traps even changing fields. With zero drive $r^2$ is a strict Lyapunov function away from zero and $1/r'^2-1/r^2=2\alpha+\alpha^2r^2$. The derivative at zero is one. Under arbitrary forcing the origin need not be fixed.

### N2 · sharp common-field gain

The **least uniform one-step bound** on the trap is

$$
L=\frac{(1-B_*^2)(1-\alpha R^2)}{(1+\alpha R^2-RB_*)^2}
=\frac{35320669373440000000}{20275133660940648169}.
$$

A rational polynomial certificate covers the full three-dimensional Jacobian. In the plane of $x,v$ take $x=r$ real and $v=w+ih$. The map after radial damping is $(u+v)/(1+\bar u v)$. Put $\ell=1+\alpha r^2,\ m=2-\ell,\ E=|\ell+rv|^2$. Differentiating in orthonormal radial and tangential directions gives complex columns

$$
\frac{m(1-v^2)}{(\ell+rv)^2},\qquad
\frac{i[\ell(1+v^2)+2rv]}{(\ell+rv)^2}.
$$

The perpendicular direction is invariant because variations normal to both $x$ and $v$ leave the scalar dot products stationary to first order. Its multiplier is $N/E$ with $N=\ell(1+b^2)+2rw$. At the origin use continuity. For the planar Jacobian $J$, $\mathrm{tr}(J^\top J)=T/E^2$ and $\det J=U/E^2$ where

$$
\begin{aligned}
E &=\ell^2+2r\ell w+r^2b^2,\\
T &=m^2[(1+b^2)^2-4w^2]+\ell^2[(1-b^2)^2+4w^2]+4\ell rw(1+b^2)+4r^2b^2,\\
U &=m(1-b^2)[\ell(1+b^2)+2rw].
\end{aligned}
$$

Substitute $(r,b,w)=(RX,B_*Y,b(2Z-1))$ on the unit cube. Positive trace and nonnegative determinant of $L^2I-J^\top J$ reduce to signs of $2L^2 E^2-T$ and $L^4 E^4-L^2TE^2+U^2$. `spectral_cover` expands both exactly. In each variable replace $x^i$ by Bernstein coefficients $\binom{j}{i}/\binom{n}{i}$ for $j\ge i$, zero otherwise. All 135 trace coefficients are positive. Of 765 determinant coefficients, only index $(16,8,0)$ is zero, the rest positive. The normal-direction polynomials $LE\pm N$ each have 30 strictly positive coefficients at degrees $(4,2,1)$. The basis is nonnegative and sums to one. Convexity of the domain transfers the derivative bound to chords. The radial derivative approaches $L$ at the antiparallel corner, proving sharpness. The verifier also expands the column identities and checks polynomial corners and integrals.

**What survives the 1.81× challenge.** The bound excludes 1.81× for one frozen Type 13 step only. Start at axial radii 0.95804 and 0.95704 with $v=-1198800/1998001$, use the signed axial recurrence twice. Exact gain lies between 1.741 and $L$ after one step and between 1.948 and 1.949 after two. Reversing the second field gives gain below one. With feedback $B=x_{\rm physical}$ compare scaled inputs 0 and $8/133$. The latter gives $v=24/401$ and gain $70775152/35613373>1.81$. The earlier operator audit measured 1.810066 for a different Stage 2B map. No champion was replayed or modified. Radial damping alone cannot rule out its failure mode.

### FP32 kill tests · N1

Use $c=1/16$. For Cayley and ball take $M=\max(1,\max_i|B_i|)$, $w=B/M$, $t=1/M$. Add $2(tw\times x+w\times(w\times x))/(t^2+\|w\|^2)$ to $x$ for Cayley. Use $v=(w/4)/\sqrt{t^2+25\|w\|^2/144}$ for the ball. For the sphere handle zero separately, take $M=\max_i|B_i|$, and use $p=w\,\tanh(M\|w\|/2)/\|w\|$ with amplitude rounded to one when $M\ge64$. The saturation error is below $2e^{-64}<2^{-25}$, using $e>2$. Each squared scaled component is at most one. For extreme fields one is exactly one, so underflow of $t^2$ cannot erase the direction. This protects field preprocessing through $10^{38}$ per component, without guaranteeing that an already corrupted state is safe.

Scalar IEEE binary32, FMA contraction disabled, start $e_1$ on the sphere or $0.875e_1$ in the ball. Check 10,000 and 100,000 steps with no projection or every 64 steps. Sphere and rotation renormalize, ball clips only outside $R$. Reference uses scaled binary64 on identical rounded drives, with exact fixed points for sphere antipodes. Defect is maximum pre-projection absolute squared-norm error for unit states. For the ball the table gives maximum squared radius. Each pair is unprojected / periodic at 100,000. These are archived measurements from g++ (GCC) 16.2.1 20260810, not general properties of IEEE binary32; the archived libm/glibc version was not recorded. In particular, the sphere uses the float overload of tanh (tanhf), whose rounding is library-dependent.

| Drive and map | Defect or peak $r^2$ | Final Euclidean error |
|---|---:|---:|
| $(.1,.2,-.3)$ Cayley | 1.56e−5 / 1.67e−6 | 2.92e−5 / 1.63e−5 |
| Same, sphere | 1.91e−7 / 1.91e−7 | 6.87e−8 / 6.87e−8 |
| Same, ball | .635349 / .635349 | 3.10e−7 / 3.10e−7 |
| Alternating that vector, ball | .635349 / .635349 | 9.18e−7 / 9.18e−7 |
| Seven $+2400e_1$, one negative, ball | .917842 / .917842 | 8.40e−10 / 8.40e−10 |
| Alternating $10^{38}(1,-.5,.25)$, sphere | 1.27e−4 / 1.27e−4 | 5.89e−5 / 1.82e−5 |
| Same extreme, ball | .879761 / .879761 | 3.20e−7 / 3.20e−7 |
| $-3.25e_1$, sphere | .514937 / .514937 | **2 / 2** |

Independent review on x86_64, g++ 13.3.0, glibc 2.39, Python 3.13.18 found the same discrete CPU counts but 20 of 164 drift rows differed; 44 values exceeded the portable replay tolerance. For the rescaled unprojected sphere, the archived versus review norm defects were 1.91e−7 / 3.45e−7 (constant), 4.83e−8 / 4.77e−7 (reverse), and .515 / .868 (repeller); final errors for constant and reverse changed from 6.87e−8 / 3.55e−8 to 8.52e−8 / 2.38e−7. The reviewer found that replacing float tanh with double tanh in a separate copy eliminated those tolerance failures; the archived implementation is unchanged. The exact rational certificates are independent of this numerical sensitivity. The tight portable comparison passed on g++ 14.2.0 / glibc 2.41 but fails on the reviewed glibc 2.39 toolchain; it is not a portability guarantee.

At 10,000 steps the constant-drive Cayley defects were 7.07e−6 / 1.25e−6. The ball never triggered clipping. On the repelling pole even binary64 departed from the exact solution. At $-32e_1$ FP32 held the pole while binary64 failed, motivating the analytic reference. Naive $10^{20}e_1$ squared norms made Cayley nonfinite, left the sphere at $e_2$ and the ball at zero in the single-step controls. Across both axial and diagonal probes at $10^{10},10^{20},10^{38}$ the scaled versions had maximum error $6.86\cdot10^{-8}$ rounded up.

FP32 gains in the two-step constant, reversed and feedback runs were 1.94834, 0.60857 and 3.99997. A separate angular and radial sweep measured maxima 1.000208 for Cayley and 8.999966 for sphere (70,785 pairs each), 1.741090 for ball (283,140 pairs). Finite precision can exceed an exact isometry. The inequalities above rely on rational certificates, independently of these probes.

## Peel and replay

| Test | Transport | Storage | Dynamics |
|---|---|---|---|
| implementation | Check diagonal and both whitening factors | Require every compiled symbol and split | Scale before squaring and test exact poles |
| representation | Separate graph order from operator order | Charge tails, scales, KV and concurrent phases | Separate radial escape from pair distance |
| invert | Break key pairing, shuffle order, extend padding | Hold weights fixed and add one token | Reverse the drive, repeat a step, then close feedback |
| certificate | Lift product, order witness and XOR threshold | Piecewise capacity inequalities and directed cuts | Polynomial positivity and expanding rational pairs |

`verify_spinorflow_convergence.py` is standalone. Its scope is exact rational algebra after parameterization. It does not evaluate real transcendental functions as rational numbers. `run_cpu_ablation.py` compiles `cpu_study.cpp` locally and pins compiler identity, all per-seed counts, controls, paired disagreements, secants and trajectory summaries in `CPU_RECEIPT.json`. Bitwise numerical replay targets this toolchain and math library. From this directory run

```sh
export CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1
python3 -I -B run_r4.py --check
python3 -I -B mutate_spinorflow_convergence.py
sha256sum -c SHA256SUMS.txt
```

`--write` regenerates receipts and the eight-file manifest. R4 compares stdout bytes and requires zero stderr in isolated, optimized and warnings-as-errors modes, checks invalid flags and the exact AST, and binds both benchmark tables. **105/105 mutations** have their assigned failure, with no survivors or misattributions. Coverage includes missing evidence, numerical drift below threshold and altered mathematical formulas. The manifest excludes itself and pre-existing workspace files. No benchmark timings or GPU certificates are claimed.

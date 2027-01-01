# When a change of basis preserves scores but changes the update

## Abstract

A simultaneous orthogonal map preserves an inner product. Rounding and diagonal state gates can each destroy this symmetry. We separate the resulting errors into a local operator discrepancy and its propagation through normalization or recurrence. Exact rational examples show that reducing a peak can increase a score error. A paired device experiment tests when the same change of basis helps. A second experiment follows accumulated state error through 8192 steps.

## Scope of contributions

N0 covers nearest rounding, orthogonal invariance, rank one algebra, exponential tilting and triangular substitution. N1_prov labels the joint application of endpoint certificates, signed residual prediction and inverse matched controls. N2_prov is unclaimed. No priority or production equivalence claim follows from this synthesis.

For an orthogonal map Q and an operation F, compare the transformed result with the result on transformed inputs, transporting each output in its own space. For scalar scores the output map is identity. For a key by value state it is left multiplication by Q. If the transformed recurrence is affine with linear part A' and the local discrepancy on the exact state is e, the accumulated discrepancy satisfies

$$E_t=A'_t E_{t-1}+e_t.$$

Substitution gives a sum of local errors multiplied by subsequent ordered products, plus the propagated initial error. Rounding after a step adds its realized residual to e. Even a small one step discrepancy can persist. For scores the following normalization bounds take the place of this product.

## Exact grids and score errors

E4 uses blocks of 32. Nonnegative levels are j/512 for j from zero to 7, then $(1+j/8)2^e$ for the same j and exponents from -6 through 8, omitting the largest pair. E2 uses blocks of 16 and levels 0, 1/2, 1, 3/2, 2, 3, 4 and 6. Mirror each grid about zero. Divide by scale, round to nearest with ties to even level index, saturate and multiply back. The E4 block scale is the smallest power of two covering peak divided by 448 with exponent clamped to [-127, 127]. For E2 choose a common tensor power of two G covering tensor peak divided by 2688 with exponent clamped to [-126, 127]. Round block peak divided by 6G upward to a positive E4 level and multiply by G. Use minimum scales at zero. These are explicit simulation conventions. In the nearest control only, use the nearest positive block scale. Its upper endpoint can clip.

Write x,w for the jointly rotated operands and a,b for their reconstructions. On covered blocks the sharp coordinate radii are scale times 16 and 1 respectively, by taking half the widest gap. If an endpoint clips, include the excess beyond the grid in the maximum radius. Let r and t be the two radius vectors. The following identity and bound apply separately to every output.

$$\delta=z_{train}-z_{gen}=(x-a)^T w+a^T(w-b),\qquad |\delta|\le r^T|w|+|a|^T t=C.$$

Replacing $|a|$ by $|x|+r$ yields a fully prior bound. With fixed magnitudes and independent symmetric additive error boxes the resulting sum is sharp by aligning both errors outward and choosing consistent product signs. Real rounding constrains these choices. The measured scale estimate uses C. The signed residual method uses the identity itself. The maximum C bounds the infinity norm. If both paths round, subtract their residuals relative to the same score and add their radii.

### Sharp grid bounds

Fix scales, peaks and optional spike positions. Partition each signed coordinate interval by all grid midpoints, keeping the output constant on each cell. For fixed outputs the product error is bilinear plus a constant. Its extrema on the closure lie at rectangle corners by separate affinity. Keep only cells intersecting the allowed set with the correct tie rule. At a singleton use its actual rounded value. Enumerate one peak location per operand if maxima must be attained. Add coordinate extrema independently for each assignment, then take the largest absolute endpoint over assignments. This finite rational procedure gives the exact supremum, including one sided limits. It handles multiple blocks by summation given their peaks and the tensor factor. An orthogonal rational preprocessing map allows any such rotated block by taking its inverse image.

For unit scales and both peaks at the grid cap M, enumeration gives a free coordinate supremum $U=M^2-(M-r)^2$, with r the scalar radius. Coincident peaks give $(n-1)U$. Distinct peaks give $(n-2)U+2Mr$, the larger value. Approach the top midpoint from above on each free coordinate. This realizes aligned limits. For the spike example both operands have magnitude 49 at one shared position and independent backgrounds bounded by 3/8192 for E4 or 27/4 for E2. Scales are 1/8 and 9 for isolated blocks. Background endpoints are the midpoint between positive levels one and two. The single background supremum is the squared second reconstructed level minus the squared endpoint, namely 7/67108864 or 567/16. The even tie attains it. Independent signs align it with the peak error of magnitude 97 or 515. The table adds all background contributions. Its last 3 columns instead give signed generation minus training errors for the same vector (49, 1, 0, ...) on both sides.

| Grid | Levels incl zero | Radius | Full sup | Spike sup | Raw error | H4 error | H16 error |
| --- | --- | --- | --- | --- | --- | --- | --- |
| E4 | 127 | 16 | 436736 | 6509560025/67108864 | -97 | -98 | -98 |
| E2 | 8 | 1 | 166 | 16745/16 | 514 | 514 | 514 |

### Peaks under mixing

Let $H=W/\sqrt B$ with W the symmetric sign matrix obtained by doubling a unit entry into equal top blocks and opposite bottom blocks recursively. Then $W^TW=BI$ by induction. Apply H independently within groups of width B equal to 4 or 16, optionally after independent diagonal signs. Orthogonality preserves the norm. For nonzero x the crest shrinks exactly when every absolute signed row sum is strictly below $\sqrt B\|x\|_\infty$. With a peak M and remaining absolute sum T in one group, the transformed peak is at most $(M+T)/\sqrt B$. This is sharp with aligned signs. Thus $T<(\sqrt B-1)M$ suffices and equality can tie. Scaling is discrete, so a smaller peak need not change a scale.

The induced infinity norms of H and its inverse are both $\sqrt B$. An axis attains maximal shrinkage. A row direction attains maximal amplification by equality in the row sum bound. Necessity for maximal shrinkage follows by applying the inverse criterion to the output. For a fixed flat sign vector exactly 2B of the $2^B$ random sign choices give maximal amplification, probabilities 1/2 and 1/2048. For any fixed nonzero x in a group, independence and $\cosh u\le e^{u^2/2}$ by coefficient comparison bound each row moment generating function by $\exp(t^2\|x\|_2^2/(2B))$. Optimizing the exponential tail and summing both tails over rows bounds the probability of crest at least c by $2B\exp(-Bc^2/2)$. An input chosen after the signs can always invert the rotation. No deterministic protection follows.

## From scores to policies

Let p be the generation softmax and q the training softmax. Put $R=\max\delta-\min\delta\le2\max C$ and $K(t)=\log E_p e^{t\delta}$. Then $\ell=\log(q/p)=\delta-K(1)$, so $|\ell|\le R$. The supremum is sharp as one action becomes arbitrarily rare at the opposite endpoint. Both divergences vanish exactly for constant perturbations, including arbitrary common shifts. Otherwise strict convexity gives positive divergences. The ratio has mean one and zero variance exactly in the same case.

Differentiating the finite sum gives tilted mean and variance for the first two derivatives. Forward KL is $K(1)-K'(0)$, reverse is $K'(1)-K(1)$. Integrating the second derivative with weights $1-t$ and t respectively proves the common bound $R^2/8$, since variance about the midpoint is at most $R^2/4$. The quadratic coefficient is sharp in the small symmetric binary limit. For $V=\mathrm{Var}_p(\delta)$ the tilted density relative to p is at most $e^R$. Measuring about the original mean bounds tilted variance by $e^R V$. For $0\le R<64$ set $L=(1-R/64)^{-64}\ge e^R$ by the logarithm tangent inequality. Hence both divergences and the maximum log error obey

$$D\le U=\min(R^2/8,LV/2),\qquad \|\ell\|_\infty\le\min(R,\|\delta-E_p\delta\|_\infty+U).$$

These are rational operations for rational probabilities and scores. Larger R permits any integer larger than R in place of 64. The scale estimate uses $2\max C$ per row and its square divided by 8.

### Optimal range envelopes and exact enclosures

For positive R translate the minimum to zero and put $M=e^R$. At a fixed mean the chord of the exponential maximizes its expectation at the two endpoints. With upper mass h the forward objective is $\log(1+h(M-1))-hR$. The derivative vanishes at $h=1/R-1/(M-1)$ and the second derivative is negative. Writing $a=R/(M-1)$ gives the sharp maximum $a-1-\log a$. Exchanging p and q reverses the tilt with the same range, giving the same sharp reverse maximum. These are separate optima. For $Y=e^{\delta-\min\delta}$ the inequality $(Y-1)(Y-M)\le0$ bounds $E Y^2$ by $(1+M)E Y-M$. Divide by the squared mean and subtract one. Optimizing at $E Y=2M/(1+M)$ gives

$$\mathrm{Var}_p(q/p)\le (M-1)^2/(4M)\le (L-1)^2/(4L).$$

An endpoint law with upper mass $1/(1+M)$ attains the first bound. All range bounds extend continuously to zero. Oppositely signed weight rows can realize opposite score errors. For example, the self product spike and its negative yield two opposite perturbations. Independent unperturbed action biases allow arbitrary starting endpoint masses. Without those freedoms these remain upper bounds.

An exact rational number generally cannot equal a sharp finite range transcendental optimum. The certificate instead encloses it. For $x\ge1$ put $u=(x-1)/(x+1)$. Integrating the geometric series gives $\log x=2\sum_{i<n}u^{2i+1}/(2i+1)$ plus a remainder between zero and $2u^{2n+1}/((2n+1)(1-u^2))$. For rational R, bound $e^R$ by its degree n Taylor sum and that sum plus the next term divided by $1-R/(n+2)$ once positive. Interval substitution with refinement gives arbitrarily close rational certificates. The checked example has M equal to 2, p equal to (2/3, 1/3) and q equal to (1/2, 1/2). Variance is exactly 1/8. The two divergences are $\log(4/3)-\log(2)/3$ and $\log(2)/2-\log(4/3)$. Both enclosures have width below $10^{-16}$ and lie below the sharp maximum, itself strictly below the quadratic bound.

For a direct spike certificate, divide the two opposing self product scores by 1024 and set common action biases to make generation uniform. Let R be the resulting range and $b=\log((1+e^R)/2)$. The larger absolute log error equals b. Forward divergence is $b-R/2$, reverse divergence is $Re^R/(1+e^R)-b$, and ratio variance is $((e^R-1)/(e^R+1))^2$. Both rational endpoints agree at the displayed precision. Width 1 denotes no rotation.

| Grid | Width | Range | Max abs | Forward | Reverse | Variance |
| --- | --- | --- | --- | --- | --- | --- |
| E4 | 1 | 97/512 | 0.09920643 | 0.004479867 | 0.004466512 | 0.008919715 |
| E4 | 4 | 49/256 | 0.1002757 | 0.00457257 | 0.004558657 | 0.009103451 |
| E4 | 16 | 49/256 | 0.1002757 | 0.00457257 | 0.004558657 | 0.009103451 |
| E2 | 1 | 257/256 | 0.6229717 | 0.1210186 | 0.1117129 | 0.214973 |
| E2 | 4 | 257/256 | 0.6229717 | 0.1210186 | 0.1117129 | 0.214973 |
| E2 | 16 | 257/256 | 0.6229717 | 0.1210186 | 0.1117129 | 0.214973 |

### Policy experiment

Seeds 1729, 2718 and 3141 each generate 128 inputs of width 256 and 256 normal weight rows with standard deviation 1/16. Normalize inputs to norm 16. Use normal entries, a heavy tail from dividing each normal by the root mean square of 3 fresh normals, or one coordinate replaced by 24 before normalization. Use the same sign vector within a seed. Apply inverse signed maps to both spike inputs and weights to form matched controls. The corresponding signed arm restores the original pair. Generation uses reconstructed operands, training uses unrounded scores, and both softmax paths use double precision. These are full action distributions with no sampling noise.

For an action reward evenly spaced from -1 to 1, unclipped importance weighting gives $E_p[(q/p)r]=E_q r$. Its training logit gradient is $q(r-E_qr)$ componentwise. Take one unit ascent step. Compare it with steps subtracting the gradient of reverse KL, $q(\ell-E_q\ell)$, or of the separate proxy $E_p\ell^2/2$, namely $p\ell-qE_p\ell$. All coefficients are one. A penalty cannot enforce equality in general. Even at equality its gradient vanishes while a nonconstant reward moves the logits. The proxy and reverse divergence differ away from equality.

## State transition and stability

Take nonnegative diagonal $B=\mathrm{diag}(b)$, $D=\mathrm{diag}(d)$ with $0\le d_i\le1$, and $u=Bk$. The state follows $S'=AS+kv_*^T$ where $v_*=w\odot v$ and $A=(I-ku^T)D$. Write $m=\sum b_i k_i^2$. The determinant lemma, extended polynomially across repeated poles and zeros, gives

$$\det A=(1-m)\prod d_i,\qquad
\det(\lambda I-A)=\prod_i(\lambda-d_i)+\sum_i b_i k_i^2 d_i\prod_{j\ne i}(\lambda-d_j).$$

This specifies all eigenvalues with multiplicities. With $D=\alpha I$ they are $\alpha$ on the erase nullspace and $\alpha(1-m)$ along k for a nonzero edit. With scalar B the erase factor is symmetric and at m equal to 2 it is a reflection. Nonconstant D can destroy symmetry of the product even then. For general gates symmetry requires $k_i k_j(b_i d_i-b_j d_j)=0$ for every pair.

Set $h_i=\sqrt{b_i d_i}k_i$. The same polynomial belongs to $D-hh^T$. For positive diagonal weights this is conjugation by $\mathrm{diag}(\sqrt{b_i d_i})$, and the polynomial also works at zeros. Ordered eigenvalues interlace those of D by the variational principle restricted to the hyperplane orthogonal to h. The largest is at most $\max d_i$. For any positive r at least this maximum, the lower bound $\lambda_{min}\ge-r$ holds exactly when

$$\sum_i b_i d_i k_i^2/(r+d_i)\le1.$$

Indeed, normalize $rI+D-hh^T$ by the positive square root of $rI+D$. This gives the exact radius test at r equal to 1. Strict contraction in spectral radius additionally requires strict lower inequality and no surviving eigenvalue 1. If D reaches 1, its unit eigenspace must be one dimensional and coupled to h. For the checked mixed case the eigenvalues are 1/2, 1/4 and the two roots of $x^2-(21/16)x+3/8$. The determinant is 3/64.

For $0\le m\le2$ the symmetric erase in the B weighted norm is nonexpansive by its eigenvalues, giving a one step factor at most $\max d_i$ in that norm for positive B. A common B permits multiplying these bounds. A changing metric needs comparison factors. Spectral radius alone cannot bound transient Euclidean amplification. For $k=(1, 2)$, $b=(1, 0)$ and identity decay the first axis maps to (0, -2) despite radius 1.

### Chunk factorization and inverse boundaries

Let $P_{i:j}=D_i\cdots D_j$ with empty product identity. Introduce row innovations $c_i=v_{*,i}^T-u_i^TD_iS_{i-1}$. Substituting earlier innovations gives the unit lower triangular system

$$c_i+\sum_{j<i}u_i^TP_{i:j+1}k_j c_j=v_{*,i}^T-u_i^TP_{i:1}S_0,$$
$$S_i=P_{i:1}S_0+\sum_{j\le i}P_{i:j+1}k_j c_j.$$

Induction by one step proves both identities, including zero decays. This is a compact WY form. For invertible prefix products store columns $P_{j:1}^{-1}k_j$ and rows $u_i^TP_{i:1}$, take the strict lower part of their row by column product and add identity. Solve once, then reconstruct with a final prefix product. This faster expression requires nonzero prefixes. The exact 4 step witness uses the general version and ends at (71/128, 467/64).

For triangular matrix $L=I+N$ of order n, $L^{-1}=\sum_{j=0}^{n-1}(-N)^j$. Its Gram matrix is positive definite with determinant one and condition number $\kappa_2(L)^2$. This need not be small. For a two row shear with subdiagonal t the Gram eigenvalues are $(2+t^2\pm |t|\sqrt{t^2+4})/2$ by trace and determinant, with unbounded ratio. At t equal to 3/2 the eigenvalues are 4 and 1/4, giving Gram condition 16. Forming normal equations can square the conditioning cost.

Separately, $I-cuu^T$ with unit u in dimension at least two is positive definite exactly for $c<1$. Its condition there is $\max(1-c,1/(1-c))$ and its inverse adds $cuu^T/(1-c)$ to identity. At one the pivot vanishes and above one the matrix is indefinite. In contrast $I+A$ for symmetric positive semidefinite A has condition $(1+\lambda_{max})/(1+\lambda_{min})$ and inverse norm at most one by diagonalization. A perturbation of norm below the smallest eigenvalue preserves positivity for symmetric errors, with equality permitting singularity along a minimum eigenvector. The device checks 3 shifted rank one matrices of dimension 128 with eigenvalue ratio 1000 using normalized sign rows. It compares single precision Cholesky inversion followed by positive row scaling T or orthogonal left multiplication J to double precision analytic products. Separate diagonal pivot tests at 1/1024, zero and -1 gave success, failure and failure.

### What can rotate

The attention identity $(Qq)^T(Qk)=q^Tk$ follows from $Q^TQ=I$. Rotating only a key does not imply this identity. For the recurrence, transport S and k by Q and leave the value axis alone. Equality for every state and key requires $D'Q=QD$ by testing k equal to zero. With invertible decay, comparing the remaining rank one terms for all k then requires $B'Q=QB$. These conditions suffice by substitution. For singular D the exact erase requirement is $(Q^TB'Q-B)D=0$.

With fixed gates and positive decay, entries of Q can mix only coordinates having equal pairs of gate and decay. Arbitrary orthogonal maps are possible within such subspaces. Full orthogonal symmetry holds for scalar gates and isotropic decay. To carry the entire family of diagonal gates to diagonal gates by conjugation, every axis projector must remain diagonal. Each column of Q therefore has one entry of magnitude one, making Q a signed permutation. Conversely these matrices work with permuted gate labels. With fixed unequal labels even a swap can fail. The rational plane rotation with cosine 3/5 and sine 4/5 gives separate erase and decay discrepancies 7/125 and 103/500 and combined discrepancy 209/1000 on a 4 dimensional test. A repeated pair allows the same rotation exactly.

If a deleted token has probability a and value v, write y for the retained conditional mean. The output change is $a(v-y)$, with norm at most $2a$ for unit bounded values. Opposite endpoints attain equality and the supremum is 2 for finite scores approaching complete concentration. Two tokens are minimal for nonempty retention. Equal scores already give error 1. Unbounded values admit no finite worst case. The offset test also needs no large allocation. For zero based row i, stride s and column j the first invalid flat offset is $2^{31}$, the element count is 2147483649 and the first invalid row base is at $\lceil2^{31}/s\rceil$. At stride 8192 this means 262145 rows or 2147491840 elements in complete rows. The device integer probe gave 2147475456 and -2147483648 for successive bases. No invalid address was accessed.

### State experiment

For each policy seed plus the width, draw normalized normal keys, independent uniform erase and write gates, normal values with 32 channels and decay one minus 0.01 times a uniform variate per channel. Start at zero and sample at lengths 1024, 2048, 4096 and 8192. Use chunks of 64, a single precision triangular solve and prefix products, with input, matrix products and stored states at the tested precision. The brain floating point path is mixed precision. Attention compares the first and second groups of 128 keys as queries and keys once per sequence. Apply fixed width 16 rotation. Scalar controls use per step mean gates and decay. For drift, round the state after every step.

## Measurements and falsification

The SM_86 GPU with 8 GiB ran for 80.64682 seconds including worker startup and teardown. The synchronized experiment took 78.63322 seconds. Peak allocated and reserved bytes were 60804096 and 73400320. Across 3992 device memory samples the observed peak was 309329920 bytes. Live allocations ended at 0 bytes. Device usage went from 1114112 to 1114112 bytes across context creation and release. Sampling can miss short peaks.

E4 R4, E4 R16 and E2 R16 lowered both spike errors. E4 R4, E4 R16 and E2 R16 increased both errors on the matched inverse.

The reverse KL penalty and the squared log penalty beat the free step in every cell. Neither penalty restored zero divergence within tolerance. The chunk parity results were PASS for single precision and FAIL for brain floating point. No arm kept drift below 0.1 at every checkpoint.

The table gives the worst ratios of upper estimate to observation across spike seeds and maps. Log uses the maximum absolute log error. KL uses mean forward divergence. The largest combined positive excess or reconstruction or normalization defect was 7.771561e-15 against a tolerance of 1e-10.

| Grid | Residual log | Residual KL | Scale log | Scale KL |
| --- | --- | --- | --- | --- |
| E4 | 1.014101 | 1.312338 | 40.82109 | 7236.158 |
| E2 | 1.499013 | 2.766976 | 24.73249 | 2896.874 |

The scale estimate uses rounding radii and the rounded activation. The residual estimate uses signed errors of both operands and the rollout distribution. Its tightness cannot establish the accuracy of prediction from scales alone.

At a factor of 2, the grids meeting both error criteria were E4 for residuals and none for scales. At a factor of 10, the grids meeting both error criteria were E4 and E2 for residuals and none for scales.

### Policy measurements

Each cell averages 3 seeds except Max abs, the maximum across seeds, rows and actions. Mean abs weights all log errors uniformly. Forward and reverse are distributional KL in natural units. Var is rollout variance of the ratio. The Free, KL step and Proxy step columns give reverse KL after an unpenalized, reverse penalized or squared log penalized update. H is fixed and R is signed. The number gives the rotation width.

| Grid | Input | Map | Mean abs | Max abs | Forward | Reverse | Var | Free | KL step | Proxy step |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| E4 | normal | plain | 0.0302841 | 0.1964695 | 0.0007033017 | 0.0007032886 | 0.001407543 | 0.0007570841 | 0.0007423473 | 0.0007424047 |
| E4 | normal | H4 | 0.03004419 | 0.1670545 | 0.000699038 | 0.0006989656 | 0.001398769 | 0.0007458081 | 0.0007316175 | 0.0007316196 |
| E4 | normal | H16 | 0.02999552 | 0.1640054 | 0.0007027065 | 0.0007027415 | 0.001406566 | 0.0007486963 | 0.0007341021 | 0.0007341462 |
| E4 | normal | R4 | 0.02995193 | 0.183219 | 0.0006934101 | 0.0006934012 | 0.001387758 | 0.0007496835 | 0.0007350536 | 0.0007350896 |
| E4 | normal | R16 | 0.03001929 | 0.1799218 | 0.0007012225 | 0.000701197 | 0.001403352 | 0.0007441218 | 0.000729847 | 0.0007299137 |
| E4 | tail | plain | 0.03009054 | 0.2017007 | 0.0007086189 | 0.0007085739 | 0.001418147 | 0.0007535127 | 0.0007378497 | 0.0007378807 |
| E4 | tail | H4 | 0.02981469 | 0.1687452 | 0.0006951727 | 0.0006950615 | 0.001390892 | 0.000735172 | 0.0007204394 | 0.0007204722 |
| E4 | tail | H16 | 0.03002673 | 0.1782971 | 0.0007034495 | 0.0007031949 | 0.001406889 | 0.0007505061 | 0.0007348899 | 0.0007349203 |
| E4 | tail | R4 | 0.02995599 | 0.1717304 | 0.0007034448 | 0.0007034461 | 0.001407916 | 0.0007438784 | 0.0007291957 | 0.0007292556 |
| E4 | tail | R16 | 0.03001792 | 0.1889748 | 0.0007078519 | 0.0007075798 | 0.00141563 | 0.0007508016 | 0.00073629 | 0.000736253 |
| E4 | spike | plain | 0.03120934 | 0.256166 | 0.0008162786 | 0.0008195387 | 0.001647486 | 0.0008507095 | 0.0008253845 | 0.0008260587 |
| E4 | spike | H4 | 0.0286557 | 0.1933667 | 0.0006706156 | 0.0006704777 | 0.001341705 | 0.0007016066 | 0.0006863795 | 0.00068642 |
| E4 | spike | H16 | 0.02909661 | 0.180553 | 0.0006657721 | 0.0006656362 | 0.00133193 | 0.0007003845 | 0.0006859732 | 0.0006859957 |
| E4 | spike | R4 | 0.02837871 | 0.1990355 | 0.000652151 | 0.0006520694 | 0.001304938 | 0.0006951258 | 0.000680219 | 0.0006802334 |
| E4 | spike | R16 | 0.02921127 | 0.1738391 | 0.0006732005 | 0.0006732259 | 0.001347454 | 0.00070952 | 0.0006953776 | 0.0006953883 |
| E4 | inverse4 | plain | 0.0286557 | 0.1933667 | 0.0006706156 | 0.0006704777 | 0.001341705 | 0.0007016066 | 0.0006863795 | 0.00068642 |
| E4 | inverse4 | H4 | 0.02976217 | 0.2496194 | 0.0007361857 | 0.0007377508 | 0.001480101 | 0.0007812096 | 0.0007599001 | 0.0007603259 |
| E4 | inverse4 | H16 | 0.02885143 | 0.1833526 | 0.0006669806 | 0.0006669454 | 0.001334785 | 0.0006985611 | 0.0006841144 | 0.0006841378 |
| E4 | inverse4 | R4 | 0.03120934 | 0.256166 | 0.0008162786 | 0.0008195387 | 0.001647486 | 0.0008507095 | 0.0008253845 | 0.0008260587 |
| E4 | inverse4 | R16 | 0.02851793 | 0.1873821 | 0.0006583793 | 0.000658049 | 0.0013164 | 0.0006960037 | 0.0006803551 | 0.0006803091 |
| E4 | inverse16 | plain | 0.02909661 | 0.180553 | 0.0006657721 | 0.0006656362 | 0.00133193 | 0.0007003845 | 0.0006859732 | 0.0006859957 |
| E4 | inverse16 | H4 | 0.02884214 | 0.2121541 | 0.0006610188 | 0.0006608704 | 0.001322398 | 0.0006991249 | 0.0006839968 | 0.0006839702 |
| E4 | inverse16 | H16 | 0.03031623 | 0.2093768 | 0.0007349218 | 0.000734969 | 0.001471271 | 0.0007719908 | 0.0007546829 | 0.000754668 |
| E4 | inverse16 | R4 | 0.02851793 | 0.1873821 | 0.0006583793 | 0.000658049 | 0.0013164 | 0.0006960037 | 0.0006803551 | 0.0006803091 |
| E4 | inverse16 | R16 | 0.03120934 | 0.256166 | 0.0008162786 | 0.0008195387 | 0.001647486 | 0.0008507095 | 0.0008253845 | 0.0008260587 |
| E2 | normal | plain | 0.1169332 | 0.6219425 | 0.0102462 | 0.01025746 | 0.02075061 | 0.01028649 | 0.01007954 | 0.01007425 |
| E2 | normal | H4 | 0.1165235 | 0.6952942 | 0.0101845 | 0.01019387 | 0.0206151 | 0.0102432 | 0.01003147 | 0.01002529 |
| E2 | normal | H16 | 0.1166853 | 0.6390862 | 0.01022064 | 0.010221 | 0.02065164 | 0.01025308 | 0.0100418 | 0.0100337 |
| E2 | normal | R4 | 0.1160748 | 0.7008893 | 0.01015399 | 0.0101556 | 0.02052423 | 0.01021685 | 0.0100115 | 0.01000508 |
| E2 | normal | R16 | 0.1169035 | 0.6134754 | 0.01031025 | 0.01030768 | 0.02082478 | 0.01035783 | 0.01013931 | 0.0101309 |
| E2 | tail | plain | 0.1210539 | 0.6728155 | 0.01085019 | 0.01083811 | 0.02189096 | 0.01086532 | 0.01062565 | 0.01060803 |
| E2 | tail | H4 | 0.1200427 | 0.7436045 | 0.01085685 | 0.01084888 | 0.02192329 | 0.01084944 | 0.01061548 | 0.01060246 |
| E2 | tail | H16 | 0.1174333 | 0.6858379 | 0.01051308 | 0.01050188 | 0.02120883 | 0.01057325 | 0.01035769 | 0.01034823 |
| E2 | tail | R4 | 0.1199456 | 0.729076 | 0.01084378 | 0.01083291 | 0.02188825 | 0.01086401 | 0.01063244 | 0.01061832 |
| E2 | tail | R16 | 0.1174522 | 0.7448357 | 0.01043869 | 0.01043561 | 0.02109003 | 0.01049387 | 0.01028582 | 0.01027936 |
| E2 | spike | plain | 0.1246099 | 1.10155 | 0.0127696 | 0.01270216 | 0.02563251 | 0.01272987 | 0.01239662 | 0.01236364 |
| E2 | spike | H4 | 0.1403226 | 0.9312746 | 0.01386924 | 0.01379271 | 0.02786149 | 0.01381882 | 0.0134414 | 0.01337088 |
| E2 | spike | H16 | 0.1209212 | 0.7921783 | 0.01116927 | 0.01116456 | 0.0225806 | 0.01118054 | 0.01095521 | 0.01095122 |
| E2 | spike | R4 | 0.1396082 | 0.8735347 | 0.01379884 | 0.0137087 | 0.02765365 | 0.01373786 | 0.01338732 | 0.01332771 |
| E2 | spike | R16 | 0.1204038 | 0.7592893 | 0.01102173 | 0.01102124 | 0.02229552 | 0.01104716 | 0.01082726 | 0.01082509 |
| E2 | inverse4 | plain | 0.1403226 | 0.9312746 | 0.01386924 | 0.01379271 | 0.02786149 | 0.01381882 | 0.0134414 | 0.01337088 |
| E2 | inverse4 | H4 | 0.1303982 | 0.8425483 | 0.01307376 | 0.01301068 | 0.02626459 | 0.01303842 | 0.01271798 | 0.01268672 |
| E2 | inverse4 | H16 | 0.1307014 | 1.056156 | 0.01251761 | 0.01246765 | 0.02517565 | 0.01249677 | 0.01220745 | 0.0121766 |
| E2 | inverse4 | R4 | 0.1246099 | 1.10155 | 0.0127696 | 0.01270216 | 0.02563251 | 0.01272987 | 0.01239662 | 0.01236364 |
| E2 | inverse4 | R16 | 0.1395351 | 1.013644 | 0.01339911 | 0.01334446 | 0.02696209 | 0.01343625 | 0.0131225 | 0.01308719 |
| E2 | inverse16 | plain | 0.1209212 | 0.7921783 | 0.01116927 | 0.01116456 | 0.0225806 | 0.01118054 | 0.01095521 | 0.01095122 |
| E2 | inverse16 | H4 | 0.1248907 | 0.793582 | 0.0114725 | 0.01144129 | 0.02309768 | 0.01151764 | 0.01126209 | 0.01124353 |
| E2 | inverse16 | H16 | 0.1189722 | 0.7379113 | 0.01082159 | 0.0107877 | 0.02175874 | 0.01083614 | 0.01060293 | 0.01058981 |
| E2 | inverse16 | R4 | 0.1395351 | 1.013644 | 0.01339911 | 0.01334446 | 0.02696209 | 0.01343625 | 0.0131225 | 0.01308719 |
| E2 | inverse16 | R16 | 0.1246099 | 1.10155 | 0.0127696 | 0.01270216 | 0.02563251 | 0.01272987 | 0.01239662 | 0.01236364 |

### Recurrent measurements

Entries are the largest relative Frobenius errors across 3 seeds. Single and Brain compare chunk to step within precision. Brain vs single compares step results. Scalar and Channel compare rotated runs to the rotated original state.

All drift comparisons use the same single precision step reference. E4 and nearest E2 use single precision updates. Upward E2 uses double precision (float64) updates to keep the trajectory finite and observable after a CPU pilot overflowed single precision. This precision difference limits attribution.

| Width | Length | Single | Brain | Brain vs single | Scalar | Channel | E4 | E2 | E2 nearest |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 64 | 1024 | 3.383734e-07 | 0.04404998 | 0.03433108 | 3.922995e-07 | 0.3464308 | 0.1982197 | 1.565565e+11 | 1.558995 |
| 64 | 2048 | 3.305504e-07 | 0.04565901 | 0.03585178 | 3.7565e-07 | 0.3411335 | 0.2008246 | 1.010081e+24 | 1.560826 |
| 64 | 4096 | 3.31409e-07 | 0.04490064 | 0.03493098 | 3.771659e-07 | 0.339195 | 0.2059516 | 2.886622e+41 | 1.660514 |
| 64 | 8192 | 3.358359e-07 | 0.04265331 | 0.03356791 | 3.77539e-07 | 0.3357129 | 0.2046526 | 3.076414e+41 | 1.788596 |
| 128 | 1024 | 3.701771e-07 | 0.0576619 | 0.04345763 | 4.2733e-07 | 0.2817893 | 0.2746809 | 4.180417e+11 | 3.292089 |
| 128 | 2048 | 3.683088e-07 | 0.05848205 | 0.04476286 | 4.310577e-07 | 0.2821808 | 0.2799265 | 1.506287e+25 | 5.993541 |
| 128 | 4096 | 3.792863e-07 | 0.06086777 | 0.04707608 | 4.411724e-07 | 0.2837721 | 0.2943262 | 3.00748e+41 | 12.37329 |
| 128 | 8192 | 3.7069e-07 | 0.05942586 | 0.04504275 | 4.286596e-07 | 0.2825748 | 0.2790036 | 3.822977e+41 | 213.3262 |

Worst attention logit error was 1.192093e-07. Scalar state error peaked at 4.411724e-07. Channel error was at least 0.2689358. In a 4-coordinate probe the mixed rotation error was 0.209, falling to 2.220446e-16 for a repeated pair and 0 with transported permutation gates. The mixed determinant and spectral radius were 0.046875 and 0.8921823. The shifted inverse products T and J had relative errors 9.197006e-07 and 1.117953e-06 against 1e-6 (PASS and FAIL). Removing the final token changed the output by 1 at equal scores and 1.9999997749296758e+00 for a score gap of 16.

The upward E2 scale can ratchet. A peak just above 48 with tensor factor 1/32 selects scale 9 and can round to 54. Above 54 the next scale can increase to 10. With a coordinate initially 49, zero writes, no erase and decay 999/1000, rounding sends the first step to 54 and fixes it there while the exact state tends to zero. The large errors are observations specific to this scale convention. Peak relative error was 3.822977e+41 for upward rounding and 213.3262 for nearest rounding.

### Decision ledger

| Test | Decision | Test | Decision |
| --- | --- | --- | --- |
| E4 R4 benefit | PASS | E4 R4 reversal | PASS |
| E4 R16 benefit | PASS | E4 R16 reversal | PASS |
| E4 residual within 2 | PASS | E4 scale within 2 | FAIL |
| E4 residual within 10 | PASS | E4 scale within 10 | FAIL |
| E2 R4 benefit | FAIL | E2 R4 reversal | FAIL |
| E2 R16 benefit | PASS | E2 R16 reversal | PASS |
| E2 residual within 2 | FAIL | E2 scale within 2 | FAIL |
| E2 residual within 10 | PASS | E2 scale within 10 | FAIL |
| Pointwise bounds | PASS | penalized beats free | PASS |
| penalized restores zero | FAIL | proxy beats free | PASS |
| proxy restores zero | FAIL | fp32 | PASS |
| attention | PASS | scalar | PASS |
| bf16 | FAIL | channel obstruction | PASS |
| E4 drift | FAIL | E2 drift | FAIL |
| E2 nearest drift | FAIL | Product T | PASS |
| Product J | FAIL |  |  |

Benefit requires lower mean absolute log error and forward KL on spikes. Reversal requires both higher for the matched inverse. The pointwise test includes both KL directions and variance. Each penalty must beat its matched free step in all cells and restoration requires at most 1e-12. Attention, scalar and single use 1e-5, 1e-5 and 1e-5, respectively. Brain uses 0.05, drift uses 0.1 and channel obstruction requires discrepancy above 1e-3. Each inverse product must stay at or below 1e-6.

## Limits and attribution

The exact checks cover finite witnesses, interval arithmetic and algebraic identities. The general proofs above use real analysis. The measured cases are synthetic, use simulated grids and span only 3 seeds. No trained system, optimized production kernel, retrieval task or learning curve is evaluated. A failure here cannot diagnose a particular deployment.

## Reproduction

Run the standalone CPU verification from the study directory with `CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1 python3 -I -B run_r4.py --check --jobs 2`. This checks the archived measurements without executing device code.

The archived GPU script is unmodified to preserve its exact SHA-256 custody hash in `gpu_results.json`. A new device run requires a separate directory with the archived script and `DESIGN.md` and no existing results file. Launch the supervisor under a host resource guard that reserves an idle SM_86 device and 10 GiB of available host memory, enforces a 300 second timeout and sets `ALETHEIA_RESOURCE_GUARD_ACTIVE=1` for the supervisor and worker. The supervisor requires idle use below 50 MiB and peak use below 4 GiB. Keep new measurements separate from this archive.

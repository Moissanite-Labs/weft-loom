# Loxo-Rel versus RoPE on local and distant retrieval

Exponential damping helped a decoder copy nearby values and hurt its recall of a distant marker. After training on sequences of 24 tokens, the damped decoder scored 99.78% on local retrieval at length 144 and 13.84% on first-token recall. Ordinary rotary attention (RoPE) scored 12.32% and 99.93% respectively.

Both reversals held in all 16 paired seeds. The two-sided sign test gives $p=1/32768$ in each direction and Holm adjustment gives $63/8192$ across 252 tests. The local task rewards suppressing distant matches. On the recall task the distant match is the answer.

A second model kept two of its four heads free of decay. It gave the best mean on the combined task at every extended length. At 144 tokens its lead over rotary attention with an additive distance penalty was 38.64 percentage points, with 13 wins and three losses. The adjusted $p$ was 1. This experiment does not establish simultaneous superiority over the comparators.

## Which Loxo-Rel did we test?

The search found one public reconstruction under this name. [aleksejlazarevic-source/spinor-llg-bench](https://github.com/aleksejlazarevic-source/spinor-llg-bench/blob/d34448569842c5d77a30db9c3b500fb06b9c2055/loxo_rel/loxo_rel_benchmark.py) describes its equations as assumptions about an unpublished idea. Its attention uses paired complex channels, a learned rate per head and complex weights.

The repository's [three-seed comparison](https://github.com/aleksejlazarevic-source/spinor-llg-bench/blob/d34448569842c5d77a30db9c3b500fb06b9c2055/README.md) reports 98.6% against 89.7% for RoPE on offset retrieval from 64 to 128 tokens. Several operations changed together. Those figures come from a separate experiment.

**Law 4.** The search assigned N1 provisionally to the gap in published definitions of the name. The [arXiv exact-phrase query](https://export.arxiv.org/api/query?search_query=all:%22loxo-rel%22&max_results=5) returned zero records on 27 December 2026. This establishes neither priority nor the content of any private specification.

The documented mechanisms count as prior art (N0). The public code already supplies the complementary amplitudes and polar weights described below.

Our **Pure** and **Hybrid** conditions multiply rotary scores by exponential gains before ordinary real softmax. **Boost** tests a Lorentz pairing. We measured the effect of changing these score rules. The performance of the reconstructed complex attention and any unpublished method remains open in this comparison.

### Where the mechanisms already appear

|Primary source|Relevant operation and limit of the comparison|
|---|---|
|[Su et al., RoFormer, section 3](https://arxiv.org/pdf/2104.09864)|Pairs of channels rotate. The query and key inner product carries relative phase.|
|[Press et al., ALiBi, section 3](https://arxiv.org/pdf/2108.12409)|A distance penalty enters the logits before softmax. The experiment below adds it to rotary attention.|
|[Sun et al., xPos, Algorithm 1](https://arxiv.org/pdf/2212.10554)|Rotated queries and keys carry reciprocal powers of a scale. The paper already discusses half precision.|
|[Sun et al., RetNet, equations 3 to 7](https://arxiv.org/pdf/2307.08621)|A decaying oscillation admits a recurrent sum. Its retention readout differs from softmax.|
|[Peng et al., YaRN, equations 11 to 15](https://arxiv.org/pdf/2309.00071)|A ramp interpolates frequencies and a temperature rescales logits.|
|[Dai et al., HoPE, sections 3.1 and 3.2](https://arxiv.org/pdf/2509.05218)|Hyperbolic blocks with extra exponential damping address growth. Our Boost condition uses the undamped indefinite form.|
|[Zhang, Jordan-RoPE, section 3](https://arxiv.org/pdf/2605.04217)|Removing the nilpotent part of the generator gives damped rotary modes.|
|[Ji, HySPE, section 4](https://arxiv.org/pdf/2610.10154)|The hyperbolic shear construction uses a change of basis and centres blocks to control absolute scales.|

The linear operator therefore has direct precedents. The evidence supplied here consists of proofs, counterexamples and a controlled comparison. No priority is claimed for the proofs either.

## A. Which positional law does the score obey?

Write $d=m-n$ for causal lag and $\Delta=n-m=-d$. A query at $m$ may read $n\le m$. Set $J(x,y)=(-y,x)$ and $R(u)=\cos(u)I+\sin(u)J$. The query and key contents below are fixed as positions vary.

For a group action $G$ and **any** pairing $B$, the two conditions

$$
 B(G_m q,G_n k)=B(q,G_{n-m}k),\qquad
 B(G_m q,G_m k)=B(q,k)
$$

are equivalent when imposed for all inputs and times. Set $n=m$ in the first, or write $G_n=G_mG_{n-m}$ in the second. A function of time difference alone must in particular survive a simultaneous shift. For one-sided time one can compare two pairs by shifting the earlier pair forward.

### Rotation, dual scaling and bias

For the same linear action on both arguments with the Euclidean dot product, the second condition says $G_m^\top G_m=I$. This gives

$$
 \langle R(m\theta)q,R(n\theta)k\rangle
 =q^\top R(-d\theta)k.
$$

Each pair has unit gain. Summing phases can still produce cancellations, and the content can prefer short distances. A unit gain on each pair makes no promise about the learned attention distribution. [Barbero et al.](https://arxiv.org/pdf/2410.06205) examine the limits of a general decay interpretation of RoPE.

Because $I$ and $J$ commute, $L_m(a,\theta)=\exp(m(aI+\theta J))=e^{ma}R(m\theta)$. This is multiplication by a non-zero complex number. Give queries $Q_m=L_m(a,\theta)$ and keys $K_n=L_n(-a,\theta)$. Then

$$
 Q_m^\top K_n=e^{ad}R(-d\theta)=K_{n-m},\qquad
 L_m(a,\theta)^\top L_n(a,\theta)=e^{a(m+n)}R(-d\theta).
$$

The second formula explains why the dual matters. For invertible linear maps with $Q_0=K_0=I$, the zero-lag identity forces $K_m=Q_m^{-\top}$. A bound on forward gain for all $d\ge0$ requires $a\le0$. With the same exponential for both signs of unbounded lag only $a=0$ stays bounded.

For a spectrum of pairs the pitch $a_j/\theta_j$ measures log radius per radian when $\theta_j\ne0$. The pairs can have different pitches. For integer positions the angle has to be unwrapped before pitch is unique.

In a continuous family of independent rates, the all-zero rate vector has Lebesgue measure zero and lies on the boundary of the contractive region. That statement says nothing about the chance that a deliberately chosen zero rate works well.

For head $h$ of width $D$ define the following larger family of logits, with one additive slope per head.

$$
 \ell_h(d)=D^{-1/2}\sum_j e^{a_{hj}d}\,q_{hj}^{\top}R(-d\theta_{hj})k_{hj}+b_h d.
$$

RoPE sets $a=b=0$. Removing all angles as well gives attention without positional features. The reciprocal powers in xPos give $a_j=\log \zeta_j$, $b=0$ in units of one token. A change of scale base rescales $a_j$. Canonical ALiBi sets $a=\theta=0$ and $b_h<0$. Keeping the angles gives the combined baseline.

The distinction matters even for one score $s$. Applying a distance prior to a positive weight gives $e^{s+bd}=e^{bd}e^s$. Scaling a signed logit gives $e^{e^{ad}s}$. Equality for every $s$ at a positive distance first forces $b=0$ by taking $s=0$, then $a=0$ by taking $s=1$.

For a negative logit, damping can **raise** its softmax numerator. Turning off rotation alone cannot recover ALiBi. A separate bias or a constant channel with a linear distance feature is needed.

### Projective flow and its lift

On the complex projective line, points are rays $[u:v]$ with coordinate $z=u/v$. For $\lambda=e^{a+i\theta}$ the map $z\mapsto\lambda z$ fixes $0,\infty$. We include the untwisted hyperbolic case in the wider loxodromic family when $a\ne0$. Some authors reserve loxodromic for non-zero twist as well, as in this [classification of Lorentz transformations](https://arxiv.org/pdf/1205.4131#page=16).

Ratios of four differences such as $(z_1-z_3)(z_2-z_4)/((z_1-z_4)(z_2-z_3))$ survive. For a general Möbius map each difference gains a determinant and two denominators, which cancel in this ratio. In the upper half-space the extension $(z,t)\mapsto(\lambda z,|\lambda|t)$ preserves $(|dz|^2+dt^2)/t^2$. Both numerator and denominator scale by $|\lambda|^2$.

**Obstruction on the chart.** Let $M$ be any real two by two matrix of a bilinear form, including a non-symmetric one. With $G=|\lambda|R(\theta)$, simultaneous invariance gives $G^\top M G=M$. Taking the Frobenius norm gives $|\lambda|^2\|M\|_F=\|M\|_F$. Thus $M=0$ for $|\lambda|\ne1$. On the projective line itself a bilinear expression in representatives also changes with their arbitrary scale.

**Obstruction on the sphere.** A continuous invariant two-point function on the whole sphere is constant. Iteration sends every point except the repeller to the attractor. For pairs avoiding the repeller the value must equal the value at the limiting pair. Continuity extends this to the remaining pairs. The cross-ratio evades this argument because it uses four points and need not extend continuously to collisions.

**Obstruction on a spinor.** If $Au=\mu u$ with $u\ne0$, a positive invariant Hermitian form would give $H(u,u)=|\mu|^2H(u,u)$. This fails on either eigenline of the diagonal lift for $a\ne0$. A unitary representation can discard the radius and retain only the angle of a cyclic flow. That representation no longer implements its radial action.

**The full group in dimension two.** Even without continuity or positivity, any complex two-dimensional linear representation of $\mathrm{PSL}(2,\mathbb C)$ is trivial. A real two-dimensional representation would give a complex one by extending the scalar field. The defining spinor representation lives on the double cover because $-I$ acts by a sign.

The proof of `projectiveTrivial` pulls the representation back to determinant-one matrices, identifying opposite signs. Take

$$
 A=\operatorname{diag}(i,-i),\quad
 B=\begin{pmatrix}0&1\\-1&0\end{pmatrix}.
$$

The images $X,Y,XY$ of $A,B,AB$ are conjugate involutions, and $X,Y$ commute. Conjugators from $A$ to $B,AB$ have rows $(1,i/2),(i,1/2)$ and $(1,-1/2),(1,1/2)$ respectively.

A non-scalar involution in dimension two has trace zero. If all three traces vanish, the identity $XY+YX=\operatorname{tr}(XY)I$ for traceless two by two matrices would give $XY=0$, impossible. Otherwise $X$ is scalar and conjugacy forces $X=Y=XY=I$.

Conjugation by $A$ sends each upper or lower elementary shear with parameter $z$ to the shear with parameter $-z$. Their images agree. Squaring the image at $z/2$ therefore kills the shear at $z$. For a matrix with entries $a,b,c,d$ and $c\ne0$, the factorisation is $U((a-1)/c)L(c)U((d-1)/c)$. If $c=0$, first multiply by $L(1)$. This proves the assertion for every group element.

### The Lorentz alternative

Use coordinates $(t,z,x,y)$ and write $\eta(p,p)=t^2-z^2-x^2-y^2$. The [spinor construction](https://arxiv.org/pdf/hep-ph/0309309#page=5) can be written with the following choice of sign for $y$.

$$
 X(p)=\begin{pmatrix}t+z&x+iy\\x-iy&t-z\end{pmatrix},\qquad
 A=\operatorname{diag}(e^{(a+i\theta)/2},e^{-(a+i\theta)/2}).
$$

For any determinant-one $A$, $\det(AXA^\dagger)=\det X=\eta(p,p)$. For this diagonal $A$, $t+z$ gains $e^a$, $t-z$ gains $e^{-a}$ and $x+iy$ gains $e^{i\theta}$. Thus

$$
 g_m=\begin{pmatrix}\cosh(ma)&\sinh(ma)\\ \sinh(ma)&\cosh(ma)\end{pmatrix}
 \oplus R(m\theta).
$$

This path starts at the identity and stays in $\mathrm{SO}^+(1,3)$. Both arguments use the same action. Writing $p_\perp=(p_x,p_y)$ gives

$$
\begin{aligned}
 \eta(g_m p,g_n q)&=\eta(p,g_\Delta q)\\
 &=(p_tq_t-p_zq_z)\cosh(\Delta a)
 +(p_tq_z-p_zq_t)\sinh(\Delta a)
 -p_\perp^\top R(\Delta\theta)q_\perp .
\end{aligned}
$$

The map from the spin group identifies $A$ and $-A$. The usual isomorphism $\mathrm{PSL}(2,\mathbb C)\cong\mathrm{SO}^+(1,3)$ concerns four real coordinates. The Lean file proves the determinant identity and the explicit action and pairing used here. It does not formalise surjectivity of the covering map.

Take $p=(1,0,0,0)$ and $q=g_m p$. Both have squared Lorentz length one but $\eta(p,q)=\cosh(ma)>1$ for $ma\ne0$. Positive-space Cauchy-Schwarz fails. On the future unit hyperboloid this pairing is the hyperbolic cosine of distance. A negative distance score is possible, but it changes the readout and its factorisation. On unrestricted learned vectors the sign of the growing term depends on content.

### What normalisation preserves

Stereographic projection maps $z$ to $(2\Re z,2\Im z,|z|^2-1)/(1+|z|^2)$. The round dot product of the points for $0,1$ is zero. After dilation by two it is $-3/5$. The conjugated maps on the sphere still compose exactly. It is the round dot product that changes. A chart change by a Cayley transform also preserves composition.

Normalising a non-zero vector by $F_A(u)=Au/\|Au\|$ gives $F_A F_B=F_{AB}$. On a single planar block this operation cancels a common radial scale. On a spinor it changes the balance of the two components, with saturation near a pole. Composition alone does not supply an invariant positive bilinear score.

### Complementary spinor amplitudes and polar attention

The public implementation calls its causal lag $\Delta=m-n$. We use $d$ for that lag throughout, reserving $\Delta=n-m$ for the group action above. Before clipping, with $\sigma(x)=(1+e^{-x})^{-1}$, its two gains are

$$
a_+(d)=\sqrt{2\sigma(-2\gamma d)},\qquad
a_-(d)=\sqrt{2\sigma(+2\gamma d)},\qquad
a_+^2+a_-^2=2.
$$

The last equality follows from $\sigma(x)+\sigma(-x)=1$. Thus $\psi(d)=(a_+e^{i\omega d/2},a_-e^{-i\omega d/2})/\sqrt2$ lies on $S^3\subset\mathbb C^2$. The Hopf map sends this unit spinor to its complex ray in $\mathbb{CP}^1\simeq S^2$. Multiplying both entries by the same unit phase moves along its $U(1)$ fibre.

For $\gamma>0$, $a_+(d)\sim\sqrt2 e^{-\gamma d}$ while $a_-(d)\to\sqrt2$. Changing the sign swaps them. At zero both gains equal one. The larger gain is always at least one, so distance cannot suppress both channels exponentially. A key confined to the shrinking channel can still disappear, and complex terms can cancel.

The identity fixes the squared Frobenius norm of the diagonal operator at two. For input $(u,v)$, the squared output norm is $a_+^2|u|^2+a_-^2|v|^2$, which can depend on direction.

Equivalently $a_\pm=e^{\mp\gamma d/2}/\sqrt{\cosh(\gamma d)}$. The diagonal operator with these gains and opposite phases has determinant $a_+a_-=\operatorname{sech}(\gamma d)$. The common scale disappears on rays. Before taking rays, $e^\gamma=2$ gives $a_+^2(1)=2/5$ and $a_+^2(2)=2/17\ne(2/5)^2$. This disproves the matrix product law. Section B derives the stronger obstruction to a fixed linear state.

Let $Z_{mn}$ be the scaled complex sum of the two phased Hermitian products. For $\tau>0$ the implementation weights the complex values by

$$
p_{mn}=\operatorname{softmax}_{n\le m}\sqrt{|Z_{mn}|^2+10^{-6}},\qquad
w_{mn}=p_{mn}\frac{Z_{mn}}{\sqrt{|Z_{mn}|^2+\tau^2}},\qquad
y_m=\sum_{n\le m} w_{mn}v_n.
$$

This polar weight is $U(1)$-covariant. Replacing $Z$ by $e^{i\phi}Z$ leaves $p$ unchanged and multiplies $w$ by $e^{i\phi}$. Two equal magnitudes can therefore receive equal probability and contribute opposite values. The covariance concerns the weighting rule. It gives no such guarantee for the whole decoder.

## B. Distance, resolution and representation cost

### A gain bound and a strict ranking example

For $r=e^a\in(0,1)$ and non-negative integer $d$, the single real mode is $k_d=r^d\cos(d\theta)$. The sharp bound $|k_d|\le r^d$ is attained at phase returns $d\theta\in 2\pi\mathbb Z$. The undamped mode returns to one there. With period $P$, the supremum over $d\ge jP$ is $r^{jP}$ for the damped mode and one for the undamped mode.

For irrational turns there need be no exact return. Given finitely many phases, partition the unit torus into $M^h$ boxes for $h$ frequencies. Two of the first $M^h+1$ multiples share a box. Their positive difference puts every phase within $2\pi/M$ of a return. The differences grow unbounded along a subsequence or a fixed difference is an exact period. The return can lie beyond any useful context.

For a local positive target score $T$ and a farther phase match $S$ at extra lag $d>0$, damping reverses an erroneous ranking precisely when $T<S<r^{-d}T$. If the farther item is the target, any distractor with $r^d T<S<T$ reverses a correct ranking. Both intervals have positive width. These are fixed-score comparisons, before any retraining.

A single example separates the operators even after tuning the bias. Use $\theta=\pi/2$, $q=(1,0)$ and the following keys. Fold the common head scale into the keys. All other keys vanish. The desired lag is one.

|Lag|Key|Unrotated|Rotary|Rotary times $2^{-d}$|
|---:|---|---:|---:|---:|
|0|$(9/10,0)$|0.9|0.9|0.9|
|1|$(0,2)$|0|2|1|
|5|$(0,7)$|0|7|7/32|

With a penalty $-\beta d$ the target must beat lag zero, requiring $\beta<1.1$, and lag five, requiring $\beta>1.25$. No slope works. A positive temperature has no effect on the unpenalised ranking.

At a training length of 128 this frequency makes 32 turns, so the YaRN ramp used below leaves it unchanged. Pure decay and a score mixture with 1% undamped weight both retrieve the target. This constructed example uses a different frequency from the trained models.

### Frequency resolution

For the complex mode, a length $N$ rectangular window gives

$$
 H_N(x)=\sum_{d=0}^{N-1}(r e^{ix})^d=\frac{1-(r e^{ix})^N}{1-r e^{ix}},
$$

Here $x$ is frequency offset and the removable value at $r e^{ix}=1$ is $N$. At $r=1$ the first positive zero is $2\pi/N$ for $N>1$. At $r<1$ no real offset gives a zero. For $0<r<1$ the infinite response exists and its power divided by peak power is

$$
 P_r(x)=\frac{(1-r)^2}{(1-r)^2+2r(1-\cos x)}.
$$

Its minimum is $P_r(\pi)=((1-r)/(1+r))^2$. For $0<r<s<1$ and $\cos x<1$, $P_r(x)>P_s(x)$. After cross-multiplying, the sign follows from $2(1-\cos x)(s-r)(1-sr)>0$. The half-power offset satisfies $\cos x=1-(1-r)^2/(2r)$ if the right side is at least $-1$.

Damping shortens the response in time and broadens the peak in frequency. The positive floor above belongs to a single complex pole. A cosine combines two shifted responses, so interference matters. Undamped rectangular windows have exact spectral zeros. There is no positive floor for all rotary sums. Frequencies separated by $2\pi$ remain indistinguishable at equal radius.

### What adding heads can express

A finite bank with $a_j\le b<0$ satisfies

$$
 \left|\sum_j c_j e^{a_jd}\cos(d\theta_j)\right|
 \le e^{bd}\sum_j |c_j|.
$$

For fixed content the same estimate follows for dot products by using $\|q_j\|\|k_j\|$ as the coefficients. An undamped constant channel of weight $u$ gives the lower bound $|u|-e^{bd}\sum_j|c_j|$ on the absolute sum. A rotating anchor preserves operator norm, but its scalar projection can be zero. Independent softmax heads do not add their logits before normalisation.

Damped modes enlarge the family of finite rotary sums over all causal lags. Let $E$ shift a sequence one step. If $\sum_j c_j z_j^n=v u^n$ for every $n\ge0$ and $u\ne z_j$ for all $j$, apply $\prod_j(E-z_j)$. The left vanishes and the right at zero is $v\prod_j(u-z_j)$. Hence $v=0$. This also separates real damped cosines by including the conjugate pole and combining identical poles.

This proof concerns all lags. A finite Fourier basis can interpolate a finite table. Adding an anchor to a learned network does not guarantee that optimisation will put useful information there. The larger family contains the earlier score rules only when its independent parameters may be set to their respective special values. Hybrid sets two rates to zero and fixes the other two at negative values.

### Floating-point range and cancellation

Over positions $0,\ldots,L$ the largest and smallest absolute dual scale factors have ratio

$$
 \frac{\exp(L|a|)}{\exp(-L|a|)}=\exp(2L|a|).
$$

This is the range across factors. Each isolated scaled rotation has Euclidean condition number one. The direct sum of opposite scales at the endpoint has condition number $\exp(2L|a|)$.

For maximum finite value $M>0$, the large exact factor exceeds range iff $L|a|>\log M$. For a chosen positive floor $u$ the small factor falls below it iff $L|a|>-\log u$. The smallest normal, smallest subnormal and halfway threshold for rounding to zero are different floors. Lean proves these real inequalities. The following CPU outputs test specific rounding behaviour.

At $m=10^4$ and $a=-0.01$ the ratio is $e^{200}\simeq7.226\times10^{86}$. The oracle evaluates the two exponentials directly on the CPU.

|Format|$\exp(100)$|$\exp(-100)$|
|---|---:|---:|
|binary16|infinity|0|
|bfloat16|infinity|0|
|binary32|infinity|$3.784\times10^{-44}$|
|binary64|$2.688\times10^{43}$|$3.720\times10^{-44}$|

The true multiplier at $(10000,9999)$ is $e^{-0.01}=0.990049833749\ldots$. Subtracting a common centre $c$ from both indices preserves it. When both distances from $c$ are at most $C$, all four absolute factors are at most $e^{C|a|}$. For distant blocks one may use separate centres $c_q,c_k$ and restore the missing factor $e^{a(c_q-c_k)}$ and rotation $R((c_k-c_q)\theta)$.

The benchmark evaluates $e^{ad}$ at the lag directly. It never forms a large reciprocal. At extreme lags the relative gain itself can round to zero. Storing a log amplitude helps range, but adding that logarithm to a signed logit changes the model.

For boosts, light coordinates gain reciprocal scales within a single vector. The direct expression $\cosh^2r-\sinh^2r$ gave $1,0,8589934592$ in binary32 at $r=5,10,20$. Binary64 gave approximately $1,0.9999999851,0$. The exact answer is one. Computing directly at the lag avoids cancellation from two large absolute positions. It cannot prevent genuine growth at large relative rapidity.

### When a fixed amount of state suffices

For a linear readout put $T=rR(-\theta)$ and accumulate a matrix

$$
 S_m=T S_{m-1}+k_m v_m^\top,\qquad
 q_m^\top S_m=\sum_{n\le m}q_m^\top T^{m-n}k_n v_n^\top .
$$

Induction from zero proves the equality. At fixed width this needs constant memory in sequence length. If $\|k_m v_m^\top\|\le B$ and $r<1$, the state norm is at most $B/(1-r)$. The oracle checks 25 exact reads. There are no absolute reciprocal factors. A sum of poles can use one state per pole, even if the summed kernel is not multiplicative.

### Why the unclipped spinor gains need more state

An exact linear state of width $k$ compresses the past into $k$ numbers at any cut $M$. The influence of past inputs at $M-j$ on future outputs at $M+i$ must factor through those numbers. The resulting matrix $H_{ij}=h_{i+j}$, with $i\ge1$ and $j\ge0$, has rank at most $k$. This is the Hankel rank test. In the time-invariant case it follows directly from $h_{i+j}=c^\top T^i T^j b$.

For $\gamma>0$ put $r=e^{-\gamma}$. The squared gains and their product before clipping obey

$$
 a_-^2(d)=\frac{2}{1+r^{2d}},\qquad
 a_+^2(d)=\frac{2r^{2d}}{1+r^{2d}},\qquad
 a_+(d)a_-(d)=\frac{2r^d}{1+r^{2d}}.
$$

Take $i=1,\ldots,N$ and $j=0,\ldots,N-1$. Removing nonzero row and column factors from any of these three matrices leaves $C_{ij}=1/(1+x_i x_j)$, with $x_s=r^{2s}$. A zero combination of its columns gives a rational function $\sum_j c_j/(1+x x_j)$ vanishing at all $N$ distinct $x_i$.

The common numerator has degree at most $N-1$, so it vanishes identically. Substituting $-1/x_j$ into that numerator forces $c_j=0$ for every $j$. Thus each matrix has rank $N$ for every $N$.

This also rules out fixed rank for **each amplitude**. Squaring a sum of $k$ separable terms entry by entry gives at most $k^2$ separable terms. A phase $e^{\pm i\omega(i+j)/2}$ only rescales rows and columns. Either channel can be selected by the content. An exact associative linear state of size $O(1)$ in sequence length therefore cannot represent the unclipped pair for $\gamma\ne0$.

The implementation clips $2\gamma d$ to $[-30,30]$. For fixed $\gamma\ne0$ the gains are constant from $d=\lceil15/|\gamma|\rceil$ onwards. For a linear readout one can store that many recent inputs and use a rotating state for the tail. The bound grows as $|\gamma|$ approaches zero. At $\gamma=0$ the gains are constant from the start. Approximation at a chosen tolerance is another question.

Exact softmax imposes a separate restriction. Even without positions, the matrix $\exp(qk)$ with $q=0,\ldots,N-1$ and $N$ distinct real keys $k$ is Vandermonde on $e^k$ and has rank $N$. Thus no fixed finite feature sum gives this numerator for arbitrary real inputs. The same example with positive keys applies to $\exp(|qk|)$. These arguments concern exact linear factorisations and leave nonlinear algorithms open.

Smoothing the magnitude preserves this obstruction. At distinct positive query values $q_i$, the functions $f_i(k)=\exp(\sqrt{q_i^2k^2+10^{-6}})$ satisfy $f_i(k)\sim e^{q_i k}$ as $k\to+\infty$. In a vanishing linear combination, divide by the fastest exponential and take the limit. Its coefficient must be zero. Repeating the argument proves independence for any number of queries.

## C. Paired retrieval experiment

### Tasks and controls

Each sequence contains independent uniform draws from eight symbols. The final token is a query. In **Offset**, it asks for the symbol two or five positions back, with equal probability. In **Needle**, the first symbol carries a unique marker and the answer is its original value. In **Joint**, the marker and offset query occur together. Success requires both answers on the same example.

The marker lets a decoder solve Needle by content alone. A decoder that ignores position lacks the information to select a specific interior occurrence in Offset, although token counts can help it guess. Chance for one independent uniform guess is 12.5%. Joint has two output groups of eight classes each, and its loss averages their two cross-entropies.

We trained at length 24 and tested at 24, 48, 96 and 144. Each of 16 seeds (39200 to 39215) fixes initial weights, training batches and evaluation examples across the seven conditions within a task. Each test uses 512 examples per seed. The resulting 336 training runs give 1,344 evaluations per complete experiment.

One causal block has width 32, four heads of width eight and a feed-forward layer of width 64. The parameter counts are 9,480 for Offset and Needle and 9,744 for Joint in every condition. Training uses 240 steps of AdamW, batch size 32, weight decay 0.01 and learning rate $0.005(0.55+0.45\cos(\pi s/239))$ at steps $s=0,\ldots,239$.

Only the final query contributes to the loss. With one block, each key and value depends on its own token. Computing just the final row gives the same output and gradients as a full causal pass. All conditions use the same arithmetic on precomputed coefficient tables. Building those tables has different costs. No timing comparison follows from this design.

### The seven score rules

The base angular frequencies per head are $(1,0.1,0.01,0.001)$ radians per token. The table gives changes to the rotary score in section A. We use $d=m-n\ge0$ and a common dot product scale $1/\sqrt8$.

|Label|Rule used in `run_benchmark.py`|
|---|---|
|None|NoPE sets all angles and rates to zero.|
|Rotary|RoPE uses the base frequencies and unit gains.|
|Bias|RoPE+ALiBi adds $-d(1/4,1/16,1/64,1/256)$ across the four heads.|
|YaRN|YaRN-RoPE changes the test frequencies and logit scale as specified below.|
|Pure|Loxo-Rel-Pure uses $e^{ad}$ with $a=(-1/4,-1/8,-1/16,-1/32)$ across heads.|
|Hybrid|Loxo-Rel-Hybrid uses $a=(-1/4,-1/8,0,0)$. Each head has its own softmax.|
|Boost|Lorentz uses two $(t,z,x,y)$ blocks per head. The boost rates are $(0.012,0.008,0.004,0.002)$ and the spatial angles use frequencies $0.1$ and $0.001$.|

For the YaRN condition put $f=L/24$ and $u=\operatorname{clip}((24\theta/(2\pi)-1)/31,0,1)$. Replace $\theta$ by $\theta(u+(1-u)/f)$ and multiply the scaled dot product by $(1+0.1\log f)^2$. This is a fixed extrapolation rule. At $f=1$ every saved Rotary and YaRN record agrees exactly.

### Exact matches and loss

Each cell gives mean exact match in percent followed by mean cross-entropy in nats. Each percentage pools 8,192 answers with equal weight per seed. The two Joint outputs count as one answer.

|Task|Length|None|Rotary|Bias|YaRN|Pure|Hybrid|Boost|
|---|---:|---:|---:|---:|---:|---:|---:|---:|
|Offset|24|23.50 / 1.959|100.00 / 0.009|100.00 / 0.007|100.00 / 0.009|100.00 / 0.008|100.00 / 0.008|31.80 / 1.451|
|Offset|48|19.17 / 2.030|12.40 / 4.780|34.22 / 2.937|12.54 / 5.365|99.79 / 0.014|33.22 / 2.843|27.25 / 1.799|
|Offset|96|16.30 / 2.058|12.45 / 4.855|28.70 / 3.339|12.07 / 5.150|99.66 / 0.017|28.96 / 3.229|18.13 / 2.313|
|Offset|144|15.95 / 2.065|12.32 / 4.717|29.05 / 3.248|12.54 / 5.050|99.78 / 0.015|28.09 / 3.328|16.97 / 2.361|
|Needle|24|100.00 / 0.005|100.00 / 0.005|100.00 / 0.005|100.00 / 0.005|100.00 / 0.005|100.00 / 0.005|100.00 / 0.004|
|Needle|48|100.00 / 0.005|91.30 / 0.349|66.28 / 1.668|93.01 / 0.271|57.92 / 1.682|71.75 / 1.238|97.30 / 0.081|
|Needle|96|100.00 / 0.005|75.61 / 1.085|48.80 / 2.815|100.00 / 0.005|15.23 / 4.514|56.21 / 1.979|100.00 / 0.005|
|Needle|144|100.00 / 0.005|99.93 / 0.010|90.19 / 0.392|100.00 / 0.005|13.84 / 4.786|91.64 / 0.283|100.00 / 0.005|
|Joint|24|14.60 / 1.042|84.06 / 0.243|99.93 / 0.023|84.06 / 0.243|93.64 / 0.124|99.37 / 0.034|26.83 / 0.964|
|Joint|48|13.28 / 1.045|9.58 / 3.092|30.02 / 1.963|9.63 / 2.568|40.58 / 1.060|51.56 / 1.070|20.08 / 1.165|
|Joint|96|13.48 / 1.048|5.04 / 3.568|21.07 / 2.344|11.74 / 2.093|13.43 / 1.790|42.05 / 1.379|13.53 / 1.121|
|Joint|144|13.70 / 1.048|9.33 / 2.866|37.44 / 1.482|11.24 / 2.153|12.44 / 1.933|76.07 / 0.541|13.09 / 1.136|

The two component accuracies on Joint explain why a large gain on one output need not improve the pair. Each entry below gives local retrieval followed by first-token recall, in percent.

|Length|None|Rotary|Bias|YaRN|Pure|Hybrid|Boost|
|---:|---:|---:|---:|---:|---:|---:|---:|
|24|14.6 / 100.0|84.1 / 100.0|99.9 / 100.0|84.1 / 100.0|99.9 / 93.7|99.4 / 100.0|26.8 / 100.0|
|48|13.3 / 100.0|15.3 / 58.7|49.1 / 57.5|13.0 / 74.5|95.8 / 41.4|88.4 / 59.4|22.2 / 89.8|
|96|13.5 / 100.0|12.0 / 41.2|43.5 / 46.8|12.6 / 94.6|95.5 / 14.0|85.5 / 48.8|13.8 / 98.2|
|144|13.7 / 100.0|12.6 / 73.9|44.7 / 81.7|12.3 / 92.0|94.9 / 13.2|84.2 / 88.4|13.5 / 97.1|

At length 144, Pure still retrieved 94.9% of the local symbols on Joint but only 13.2% of the marked symbols. The slowest decaying head gives the first token a gain of $e^{-23/32}\simeq0.487$ during training and $e^{-143/32}\simeq0.0115$ at test. These factors multiply scores before softmax. They give neither attention probabilities nor upper bounds on accuracy.

Hybrid kept both component accuracies above 84% at length 144. Its joint mean rose from 42.05% at 96 to 76.07% at 144. RoPE also recovered on Needle between those lengths. These non-monotone results limit what one can infer about untested lengths.

### Paired differences and uncertainty

The unit of inference is a seed. For each pair we count positive and negative differences in exact matches, dropping ties. Under the null of independent fair signs among the non-ties, with $w$ wins and $l$ losses, the two-sided probability is

$$
 p=\min\left(1,2^{1-w-l}\sum_{i=0}^{\min(w,l)}{w+l\choose i}\right).
$$

We apply Holm's correction to $3\cdot4\cdot\binom72=252$ tests as one family. For sorted probabilities $p_{(j)}$, starting at $j=1$, the adjusted value is $\min(1,\max_{i\le j}(253-i)p_{(i)})$. There are 106 rejections at family level 0.05. The sign test measures consistency of direction. A difference in mean accuracy can be large even when its direction varies across seeds.

Each cell is the row variant minus the column condition in percentage points, calculated before rounding. A dagger (†) marks adjusted $p\le0.05$. A dot marks the same condition. `results.json` gives exact per-seed differences, win and tie counts, and both probabilities for every pair. Loss differences use the stored binary64 numbers and receive no significance test.

|Task|Length|Variant|None|Rotary|Bias|YaRN|Pure|Hybrid|Boost|
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|
|Offset|24|Pure|+76.50†|0|0|0|.|0|+68.20†|
|Offset|24|Hybrid|+76.50†|0|0|0|0|.|+68.20†|
|Offset|48|Pure|+80.63†|+87.39†|+65.58†|+87.26†|.|+66.58†|+72.55†|
|Offset|48|Hybrid|+14.05|+20.81†|-1.00|+20.68†|-66.58†|.|+5.97|
|Offset|96|Pure|+83.36†|+87.21†|+70.96†|+87.59†|.|+70.70†|+81.53†|
|Offset|96|Hybrid|+12.66|+16.50†|+0.26|+16.88†|-70.70†|.|+10.83|
|Offset|144|Pure|+83.83†|+87.46†|+70.73†|+87.24†|.|+71.69†|+82.81†|
|Offset|144|Hybrid|+12.13|+15.77|-0.96|+15.55†|-71.69†|.|+11.12|
|Needle|24|Pure|0|0|0|0|.|0|0|
|Needle|24|Hybrid|0|0|0|0|0|.|0|
|Needle|48|Pure|-42.08†|-33.37†|-8.36|-35.08|.|-13.83|-39.38†|
|Needle|48|Hybrid|-28.25†|-19.54|+5.47|-21.25|+13.83|.|-25.55|
|Needle|96|Pure|-84.77†|-60.38†|-33.57†|-84.77†|.|-40.98†|-84.77†|
|Needle|96|Hybrid|-43.79†|-19.40|+7.41|-43.79†|+40.98†|.|-43.79†|
|Needle|144|Pure|-86.16†|-86.08†|-76.34†|-86.16†|.|-77.80†|-86.16†|
|Needle|144|Hybrid|-8.36|-8.29|+1.45|-8.36|+77.80†|.|-8.36|
|Joint|24|Pure|+79.04†|+9.58|-6.29|+9.58|.|-5.73|+66.81†|
|Joint|24|Hybrid|+84.77†|+15.31†|-0.56|+15.31†|+5.73|.|+72.53†|
|Joint|48|Pure|+27.29|+30.99|+10.56|+30.94|.|-10.99|+20.50|
|Joint|48|Hybrid|+38.28|+41.98†|+21.55|+41.93†|+10.99|.|+31.48|
|Joint|96|Pure|-0.05|+8.39†|-7.64|+1.68|.|-28.63|-0.10|
|Joint|96|Hybrid|+28.58|+37.01†|+20.98|+30.31|+28.63|.|+28.53|
|Joint|144|Pure|-1.26|+3.11|-25.00|+1.20|.|-63.64†|-0.65|
|Joint|144|Hybrid|+62.38†|+66.75†|+38.64|+64.83†|+63.64†|.|+62.99†|

Pure beat all six alternatives on Offset at each extended length. It lost to all six on Needle at lengths 96 and 144. Each of these contrasts had 16 signs in the same direction and Holm $p=63/8192$. At length 24, five conditions tied on every Offset answer count and all seven tied on Needle.

On Joint, Hybrid beat Rotary on all 16 seeds at every extended length (Holm $p=63/8192$ each). Against Bias it won 13 and lost three at each of those lengths. The latter gives raw $p=697/32768$ and Holm $p=1$ each time. At length 144 the difference is $3165/8192$, or 38.64 percentage points. These data leave superiority over Bias unresolved.

## D. Which assumptions force a rotation?

**1. What makes the score relative?** Fix the content and shift the query and key by the same amount. The score must stay fixed. For a shared group action this is precisely the invariance in `relativeCriterion`. The argument applies to any pairing.

**2. What forces unit gain?** If both arguments use the same linear map and the score is the Euclidean dot product, the map must be orthogonal. In a plane, a continuous one-parameter family starting at the identity then consists of rotations. This explains a design advantage of RoPE without assuming why any particular implementation chose it.

**3. Which assumptions can change?** Reciprocal query and key scales preserve the relative score at the cost of absolute range. A Lorentz boost preserves an indefinite form with unbounded values even on unit timelike inputs. Normalising the spinor preserves its ray while changing the matrix product law. Each change has a separate cost.

**4. What would refute a general advantage?** A phase match can be a distractor or the target. The strict intervals in section B and the reversal between Offset and Needle rule out uniform improvement from damping. The marked token also explains why perfect Needle accuracy is possible with no positional features. It tests retrieval across distance, not recognition of an unmarked position.

### The connection to turning waves

[Attanasi et al., Appendix E, equation E1](https://arxiv.org/pdf/1303.7097#page=9) model a small heading fluctuation $\phi$ by $\chi\partial_t^2\phi+\eta\partial_t\phi-\rho_s\nabla^2\phi=0$. For one spatial Fourier mode of wave vector $k$, put $g=\eta/(2\chi)$ and $w^2=\rho_s|k|^2/\chi-g^2>0$. Choose $w>0$. Its real displacement $x$ and velocity $v$ obey

$$
 \dot x=v,\qquad \dot v=-(w^2+g^2)x-2gv.
$$

In coordinates $u=(wx,-(v+gx))$, differentiation gives $\dot u=(-gI+wJ)u$. The inverse is $x=u_1/w$, $v=-u_2-gu_1/w$. Thus the mode evolves by $e^{-gt}R(wt)$, exactly the planar operator in section A. Without friction it reduces to a rotation. The coordinate change is singular at critical damping.

This identity needs both displacement and velocity. At $x=0$, velocities zero and one give different derivatives of the same displacement. In the [inertial spin equations of Benedetto, Buttà and Caglioti](https://arxiv.org/pdf/1911.02447#page=3), a heading likewise has derivative proportional to spin crossed with heading. Changing transverse spin changes the derivative at the same point of $S^2$.

A flow on the heading sphere alone assigns a unique velocity at a point. It cannot reproduce all those initial states. The exact correspondence concerns one underdamped mode in phase space. It gives no equivalence between the full interacting flock and a Möbius flow.

### What the proofs and tests cover

|Claim|Selected results in `lean/LoxoRelVsRope.lean`|
|---|---|
|Relative scores, centring and scale thresholds|`rope`, `dual`, `boundary`, `centre`, `chunkBound`, `dualRatio`, `overflow`, `underflow`, `inevitable`|
|Spinor action and indefinite pairing|`detSpin`, `detHerm`, `spinAction`, `relative`, `isometry`, `csFails`|
|Limits on invariant forms and representations|`chartObstruction`, `eigenObstruction`, `spinModulus`, `projectiveTrivial`|
|Ranking, frequency response and finite mixtures|`aliasWinner`, `lostNeedle`, `transfer`, `powerLaw`, `minimumPower`, `wider`, `mixBound`, `anchor`, `strictExtension`|
|Bias, scaling and the normalisation counterexample|`alibiWeight`, `xpos`, `noBias`, `boundedNotMultiplicative`|
|One wave mode and loss of velocity information|`modeIntertwining`, `recoverMode`, `headingObstruction`|

The continuity argument on the sphere, the rank proofs and the identification of the physical mode are mathematical arguments in this report. The formal proofs cover the listed algebraic and analytic statements. `lean_replay.txt` records the build, fresh kernel replay and dependencies of every theorem.

`verify_exact_oracle.py` checks 289 position pairs and 25 recurrent reads in rational arithmetic. It compares 34,944 coefficient blocks against independent formulas and checks final logits and gradients against dense causal attention in all seven conditions. It also enumerates fair sign patterns to verify the probabilities in `results.json` without training.

The experiment concerns fixed rates, one decoder block and synthetic retrieval. A direct test of the public reconstruction would need to vary complementary gains, magnitude scoring and complex value aggregation independently at matched budgets. The current data cannot assign the public result to any one of those changes.

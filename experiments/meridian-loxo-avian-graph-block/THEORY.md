# Which guarantees survive composition?

The exact lane composes discrete transitions. The neural lane transports pairs of real channels along sparse edges. A learned gate lets the second read the first. The gate can learn the wrong association, even if every transition is correct.

## 1. A signed relative operator

Take an oriented lag $t=(i-j)/s$ from source $j$ to target $i$ with a positive fixed length unit $s$. A continuous scale and rotation with stationary increments must satisfy $g(0)=1$ and $g(t+u)=g(t)g(u)$. For differentiable multipliers, differentiating in $u$ at zero gives $g'(t)=g(t)g'(0)$. Set $g'(0)=-\beta^2+i\omega$ to choose the contracting forward direction. Each complex plane uses

$$
G_t z=e^{-\beta^2t}R(\omega t)z,\qquad
R(a)=\begin{pmatrix}\cos a&-\sin a\\\sin a&\cos a\end{pmatrix}.
$$

Here $i$ in the exponential generator is the imaginary unit. The two real channels store the real and imaginary parts. This specifies the Loxo-Rel variant used here. Generic nonzero dilation and nontrivial twist give a loxodromic screw. Zero dilation gives the rotary limit.

Direct multiplication proves $G_tG_u=G_{t+u}$, $G_t^{-1}=G_{-t}$ and $G_{a-b}G_{b-c}=G_{a-c}$. Replacing every position $i$ by $ci+b$ and $s$ by $cs$ for $c>0$ changes no factor. The paired score $q_i^\top G_{(i-j)/s}k_j$ can use dual absolute factors $G_{i/s}^\top q_i$ and $G_{-j/s}k_j$. Evaluating the relative argument directly avoids their reciprocal dynamic range.

**Three charts.** In the complex plane the derivative multiplies lengths by $e^{-\beta^2t}$ and preserves angles. On the sphere put $z=e^{u+i\phi}$, then stereographic inversion gives

$$
S(u,\phi)=(\operatorname{sech}u\cos\phi,\operatorname{sech}u\sin\phi,\tanh u).
$$

Its squared norm is one. The action sends $(u,\phi)$ to $(u-\beta^2t,\phi+\omega t)$ and fixes both poles by continuity. Conjugacy gives the same composition law. The spherical metric is $\operatorname{sech}^2u\,(du^2+d\phi^2)$, so the local length ratio is $\cosh u/\cosh(u-\beta^2t)$. It need not equal one. `sphere` computes the hyperbolic secant via $2q/(1+q^2)$ with $q=e^{-|u|}$.

In upper half space $(z,h)$, $h>0$, use $H_t(z,h)=(G_t z,e^{-\beta^2t}h)$. Both numerator and denominator of $(|dz|^2+dh^2)/h^2$ acquire the same factor. Equivalently,

$$
\cosh d(P,Q)=1+\frac{|z_P-z_Q|^2+(h_P-h_Q)^2}{2h_P h_Q}
$$

is unchanged. Thus $d(H_uP,H_vQ)=d(P,H_{v-u}Q)$. On the vertical axis the path length and distance coincide at $\beta^2|t|$, since every joining path has length at least $|\int dh/h|$.

**What is monotone?** The axis distance and absolute log gain $|\log(\|G_t z\|/\|z\|)|$ for nonzero $z$ increase strictly with $|t|$ when $\beta\ne0$. For $t\ge0$ the norm decreases strictly.

This gives a scale-invariant positional statistic under the joint unit change above. Far from the axis the twist can reverse the ordering of distances. The term $1-\cos(\omega t)$ already oscillates in the horizontal displacement. Content scores can also reverse the ordering.

**Signed versus bounded.** `geometry.transport` implements the signed group by default. The mixer uses $B_t=e^{-\beta^2|t|}R(\omega t)$. It agrees with the signed operator on causal edges and obeys composition along monotone paths. A reversal gives $B_tB_{-t}=e^{-2\beta^2|t|}I$.

A bounded contraction in both directions cannot have a contracting inverse, since $1\le\|G_t\|\|G_{-t}\|$. The default unit is 64 at every length. Replacing it by the observed sequence length would leak future length in streaming use.

The group identities concern exact arithmetic. In binary64 large negative signed lags can overflow and large positive lags can collapse to zero. Keep $|\beta^2t|$ small on the signed path and retain log gain if magnitude matters. Even a finite angle may lose low bits for huge offsets. No binary implementation has infinite resolution.

### Rotary recurrence and sink dilution

[RoFormer](https://arxiv.org/abs/2104.09864) also has exact relative composition. For finitely many rotary pairs, put their frequencies in turns per token $\alpha_j$. Partition the unit $p$-cube into $M^p$ equal boxes. Two of the $M^p+1$ points $\{n\alpha\}$, $0\le n\le M^p$, occupy one box. Subtracting their indices gives $1\le h\le M^p$ with each phase within $2\pi/M$ of a whole turn.

Hence $\|R_h-I\|_2\le2\pi/M$ on the direct sum. As $M$ grows, either these lags are unbounded or some exact period recurs, whose multiples also work. This proves arbitrarily close returns, without assigning a practical collision length to a specific trained head.

A one-radian pair at lag 710 has chord about $6.03\cdot10^{-5}$. With $\beta=.2,s=64$, the corresponding gain is 0.642. The angular recurrence remains. A decaying plane separates that return from identity but eventually maps distant signals close to zero.

[StreamingLLM](https://arxiv.org/abs/2309.17453) reports attention concentrated on initial tokens. With every logit in $[-B,B]$ the mass of any one token is at most $1/(1+(L-1)e^{-2B})$. Constant advantage $a$ over equal distractors gives exactly $e^a/(e^a+L-1)$.

This dilution holds for any bounded dense softmax. Zero queries give uniform weights with absolutely no preferential sink. Learned length-dependent logits or sparse masking can preserve a large weight. Neither sink formation nor cumulative numerical drift follows from rotary algebra alone.

### Backpropagation

For upstream $g$ and $y=G_t x$, set $r=g^\top y$ and $a=g^\top Jy$ where $J(x,y)=(-y,x)$. Then

$$
\nabla_x=G_t^\top g,\quad
\nabla_\beta=-2\beta t r,\quad
\nabla_\omega=t a,\quad
\nabla_t=-\beta^2 r+\omega a.
$$

For the two-way mixer replace the radial $t$ by $|t|$ and use its sign in the lag derivative, choosing zero for the envelope at the cusp. Lags in that mixer are fixed. Scatter source gradients over repeated edges and sum the parameter gradients. Initialization leaves one plane at $\beta=0$. Its dilation derivative stays zero under first-order updates, furnishing a persistent rotary channel.

## 2. Avian-Sync

[Field measurements](https://pubmed.ncbi.nlm.nih.gov/22427355/) motivate selecting neighbors by rank. [Correlation measurements](https://pubmed.ncbi.nlm.nih.gov/20547832/) motivate asking how the range changes with system size. These motivate distinct tests. Rank alone cannot guarantee fast dissemination. Two disjoint clusters can each contain every point's nearest neighbors.

The `local` control uses circular rank distance, counting self and breaking ties toward the predecessor. The `global` schedule uses a directed generalized de Bruijn graph. For $L\ge1,k\ge2$, output $i$ averages the $k$ source slots

$$
j=(ki+r)\bmod L,\qquad 0\le r<k.
$$

Count parallel edges with multiplicity. The $kL$ integers before taking residues visit each source $k$ times. Thus the averaging matrix $P$ is doubly stochastic. No similarity search, sorting or pairwise matrix is needed for an existing sequence order.

**Round bound.** After $m$ rounds the sources for a row have the form $(k^m i+u)\bmod L$ for every integer $0\le u<k^m$. Induct by appending a base-$k$ digit. Consequently all rows see all sources at $\lceil\log_k L\rceil$ rounds.

With at most $k$ inputs to an output including any self wire, induction bounds its ancestors by $k^m$. This meets the lower bound for dependency reach. The residual in the neural block can add a wire. The bound concerns the mixer alone.

Each round uses $O(Lkd)$ arithmetic and $O(Lk+Ld)$ streaming storage for width $d$. The NumPy implementation materializes $O(Lkd)$ intermediate values. Repeating to full reach costs an extra logarithmic factor. This counts rounds, without a claim of optimal wall time or lossless communication of all token values.

**Contraction.** For nonnegative weights with row and column sums at most one and edge maps $B_{ij}$ of norm at most one, add missing mass at zero and apply convexity,

$$
\sum_i\|\sum_j P_{ij}B_{ij}x_j\|^2
\le\sum_{ij}P_{ij}\|x_j\|^2\le\sum_j\|x_j\|^2.
$$

This covers the two-way transport. Pure averaging preserves constants. Its norm is one. If $k^m=qL+r$, each source occurs $q$ or $q+1$ times per row. For $r>0$, $P^m$ is $(1-r/k^m)$ times the uniform projector plus $(r/k^m)$ times a doubly stochastic matrix.

This bounds its norm on zero-mean signals by $r/k^m$. For $r=0$ the output is the exact mean. There is no assumption of a uniform one-step singular gap. Phase transport can cancel signals and the residual and gate can increase norms.

**Causal schedule.** At stage $a$ the source indices become $i-rk^a$. Missing predecessors contribute zeros with the same denominator $k$. Row and column sums stay at most one. After $m$ stages, pure averaging gives $k^{-m}\sum_{u=0}^{k^m-1} x_{i-u}$ with zero extension.

The final row sees all $L$ inputs at the same lower bound. This causal result requires causal graph features, such as word prefixes or low-to-high carry digits. Packet validity and arbitrary pointers can use future rows. A prefix model may consume those only after the packet closes.

**Scale dependence.** An optional self-adjoint operator `multiscale` uses dyadic rank blocks for $L=2^m$. Let $P_a$ average contiguous aligned blocks of size $2^a$. Mix them with $w_a\propto 2^{-pa}$ for fixed $p>0$. The $P_a$ are nested orthogonal projections with $P_a P_b=P_{\max(a,b)}$. The mixer has norm one and an upward and downward tree traversal takes $O(Ld)$ total work.

For independent unit-variance scalar inputs and two leaves first sharing a block at scale $h$, covariance is

$$
\sum_{a=h}^m 2^{-a}(w_a^2+2w_a\sum_{b<a}w_b).
$$

For $h\ge1$ the first term and the geometric tail bound this above and below by positive constants times $2^{-(1+p)h}$ independent of $m$. This is a power law in the smallest shared block size. It concerns dyadic distance and independent inputs. It does not imply criticality or a Euclidean correlation law in trained states. The default benchmark times one global round.


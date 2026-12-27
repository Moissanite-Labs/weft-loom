# When do alternating updates help learning?

An alternating filter can recover from two unstable updates and still lose to a fixed filter. A rotating damper can stabilise a game and still lose to a method that uses the game’s derivative. This study separates stability from prediction error and compares both under fixed evaluation budgets.

The sharpest reversal concerns allocation. Holding average input fixed favours uniform use of a concave utility. Holding average cost fixed when that same function prices input can double throughput. The two experiments have different budgets.

## Design and decision rule

The design and its digest were written before simulation. Four calibration seeds selected one setting per method, task and budget. Each search evaluated 12 candidates for the full horizon, including the analytical reference settings. The lowest average validation loss won, with ties going to the earlier candidate.

There were 114 searches and 1,368 candidate scores. On single planes two Hamiltonian candidates coincide. The four calibration seeds provide limited precision. The held-out comparisons take the selected settings as fixed.

The 16 held-out seeds were 101, 103, 107, 109, 113, 127, 131, 137, 139, 149, 151, 157, 163, 167, 173 and 179. Calibration used 211, 223, 227 and 229. Methods shared the random inputs within a seed. We averaged the three condition numbers or three games before comparing methods. A seed contributes one sign per comparison.

The loss difference is left minus right. Removing exact ties leaves $n$ signs, with $s$ the smaller count. The two-sided probability under equal sign chances is $\min(1,2^{1-n}\sum_{i=0}^s {n\choose i})$. With no signs the probability is one. Holm’s rule compares ordered probabilities to $0.05/(17-i)$ at rank $i$ starting at one, stopping at the first failure.

The test assumes independent seed signs with equal chances under the null. It measures the direction of the paired differences. It does not test equality of means.

A win needs rejection and more favourable signs. A reverse rejection is a loss. All other results are unresolved. A group win requires every registered comparison in that group to pass in the same favourable direction. Algebraic identities, per-task results, additional controls and equal-update comparisons carry no extra significance tests.

### All primary comparisons

Pair alternates two update matrices. Cycle alternates two scalar learning rates. Turn uses a rotating velocity damper. GD is gradient descent, EG is extragradient, OGDA is optimistic gradient descent and ascent, and HGD is Hamiltonian gradient descent. Each row gives the number of seeds with lower and higher loss on the left. None tied.

| Task | Left | Right | Lower / higher | Median difference | Holm probability | Result |
|---|---|---|---:|---:|---:|---|
| Tracking | Pair | GD | 15 / 1 | -0.01712 | 0.002594 | Win |
| Tracking | Pair | Cycle | 16 / 0 | -0.03307 | 0.000488 | Win |
| Tracking | Pair | Nesterov | 2 / 14 | 0.006469 | 0.012543 | Loss |
| Tracking | Pair | Polyak | 11 / 5 | -0.003443 | 0.210114 | Unresolved |
| Tracking | Pair | Chebyshev | 16 / 0 | -0.97695 | 0.000488 | Win |
| Tracking | Pair | Diagonal | 0 / 16 | 0.01940 | 0.000488 | Loss |
| Stationary | Pair | Polyak | 16 / 0 | -0.005432 | 0.000488 | Win |
| Stationary | Pair | Chebyshev | 16 / 0 | -0.005436 | 0.000488 | Win |
| Stationary | Pair | Diagonal | 0 / 16 | 2.47e-6 | 0.000488 | Loss |
| Stationary | Cycle | Polyak | 1 / 15 | 0.001357 | 0.002594 | Loss |
| Clean games | Turn | EG | 16 / 0 | -0.2478 | 0.000488 | Win |
| Clean games | Turn | OGDA | 16 / 0 | -0.2687 | 0.000488 | Win |
| Clean games | Turn | HGD | 16 / 0 | -4.46e-7 | 0.000488 | Win |
| Noisy games | Turn | EG | 16 / 0 | -0.2488 | 0.000488 | Win |
| Noisy games | Turn | OGDA | 16 / 0 | -0.2673 | 0.000488 | Win |
| Noisy games | Turn | HGD | 3 / 13 | 0.000540 | 0.042542 | Loss |

Only the pooled clean game group cleared every primary comparison. Its advantage over HGD came from one game. Two individual games favoured HGD even though all 16 pooled signs favoured Turn. The [exact table](primary.csv) retains rational probabilities and unrounded means.

## 1. Tracking and stationary regression

### Floquet stability of the alternating filter

The Floquet test looks at a whole period. A period matrix is strictly Schur stable if every eigenvalue has magnitude below one. A single update inside the period can still enlarge errors.

Each tick has a ten-dimensional target $\theta_t$ and an observation $y_t$. The observed quadratic has gradient $H(x-y_t)$, with five diagonal values $\kappa^{-i/4}$ for $i=0,\ldots,4$, each twice. We used $\kappa=16,64,256$. This is least squares with design $H^{1/2}$. All methods know $H$, start at zero and get one gradient at each of 512 ticks.

The initial target has independent standard normal coordinates. Stationary observations are exact. In tracking, fresh target increments have standard deviation 0.03 and observation errors have standard deviation 0.2. Both are independent Gaussian draws.

Loss is squared distance to the true target per coordinate, averaged after updates over all ticks. The tables also give final error, peak error and mean true quadratic risk.

On each repeated pair of coordinates set $e=x-y_t=H^{-1}\nabla f_t(x)$. Pair outputs $y_t+sM_t e$, alternating the matrices below. Diagonal outputs $x-se$. They share the inverse scaling. Both can run with one persistent decision vector. Momentum and the Chebyshev recurrence use a second vector. None learns extra weights.


$$
 A=\begin{pmatrix}3/2&1\\0&1/2\end{pmatrix},\qquad
 B=\begin{pmatrix}1/2&0\\-1&3/2\end{pmatrix}.
$$

With a fixed observation, each original matrix stretches an axis by $3/2$. In the order $A$ then $B$, the positive form $V=2x^2+(x+y)^2$ satisfies $V(s^2BAe)=9s^4V(e)/16$. The product is strictly stable at $s=1$. Every fixed convex mixture of the original matrices has trace two, so at least one eigenvalue has modulus at least one.

Noncommutation alone explains little. The two diagonal matrices with entries $(2,1/4)$ and $(1/4,2)$ commute and multiply to half the identity. With determinants one, the commutator $C=AB-BA$ does obey the sharper bound

$$
(\operatorname{tr}(A)^2-4)(4-\operatorname{tr}(AB)^2)\le -4\det C.
$$

The original matrices each have determinant $3/4$. Applying that bound to them would drop a hypothesis.

For the separate focusing recurrence, use companion matrices with top row $(r(2\pm k),-r)$ and bottom row $(r,0)$. The product has trace $2r^2-(rk)^2$ and determinant $r^4$. For $0<r<1$ and $k>0$, the positive polarity fails strict stability while the product passes precisely when

$$
(1-r)^2\le rk<1+r^2.
$$

Swapping polarities gives the second plane. The lower endpoint includes a neutral fixed mode. Pair instead scales the matrices $A,B$. Its scale differs from this focus strength.

### Strong fixed and polynomial controls

Write $l=1/\kappa$, $m=(1+l)/2$, $b=(1-l)/2$ and $q=(1-\sqrt l)/(1+\sqrt l)$. The best constant step for the worst endpoint is $1/m$. Equalising the endpoint magnitudes gives $(1-l)/(1+l)$. Moving the step either way increases at least one endpoint magnitude. The search also permits smaller steps to reduce noise or initial error.

Polyak uses step $4/(1+\sqrt l)^2$ and momentum $q^2$ before tuning. Nesterov uses a gradient at the lookahead point, with base step one and momentum $q$. Both include smaller step and momentum pairs. Diagonal includes gain one, which solves the noiseless problem immediately, and smaller gains for noisy observations.

Cycle repeats reciprocal steps $1/(m+b/\sqrt2)$ and $1/(m-b/\sqrt2)$ times a common scale. At unit scale its two-step residual has maximum magnitude $(\kappa-1)^2/(\kappa^2+6\kappa+1)$. The two factors commute. This is a degree-two Chebyshev schedule, so a win for it would give no evidence for a noncommutation effect.

The full Chebyshev control uses $T_j((mI-H)/b)/T_j(m/b)$ as its fixed-target residual after $j$ steps. It minimises the largest residual on the interval among degree-$j$ polynomials equal to one at zero. Any strict improvement would force a difference polynomial to change sign between all consecutive extrema and also vanish at zero, giving too many roots.

The implementation uses a three-term recurrence with restart lengths from one to 512. Validation chose the full horizon on all stationary tasks and one step on tracking. Restarting every step reduces to the worst-endpoint constant step. The tracking comparison therefore says little about Chebyshev acceleration on a fixed quadratic.

### Mean error per coordinate

| Method | Tracking 16 | 64 | 256 | Stationary 16 | 64 | 256 |
|---|---:|---:|---:|---:|---:|---:|
| Pair | 0.02872 | 0.02872 | 0.02872 | 3.42e-6 | 3.42e-6 | 3.42e-6 |
| Diagonal | 0.009345 | 0.009345 | 0.009345 | 0 | 8.85e-37 | 0 |
| GD | 0.01892 | 0.03589 | 0.08542 | 0.002718 | 0.01007 | 0.03461 |
| Cycle | 0.02544 | 0.04996 | 0.11425 | 0.001942 | 0.005419 | 0.01725 |
| Nesterov | 0.01493 | 0.02172 | 0.02977 | 0.002515 | 0.005675 | 0.01159 |
| Polyak | 0.01698 | 0.02906 | 0.05309 | 0.001813 | 0.004858 | 0.01099 |
| Chebyshev | 0.14684 | 0.56897 | 2.2908 | 0.001751 | 0.004433 | 0.009780 |

Pair’s fitted scales of 0.25 and 0.03125 gave individual radii of 0.375 and 0.046875. Both steps already contract spectrally. As the scale approaches zero the rule simply returns the current observation. Diagonal reaches that limit exactly at gain one. These results rule out attributing the fitted wins to the rescue of an unstable mode.

The inverse scaling cancels the condition number for both filters. Scalar methods have to cope with the entire spectrum. Even among scalar methods the outcome depends on the metric. Stationary Cycle lost to Polyak on parameter error, while its mean quadratic risk was 0.000218 against 0.000538. The registered metric determines the verdict.

### Stress beyond the fixed-step limit

With $s=1$, repeating $A$ or $B$ produced mean final errors of $2.03\times10^{180}$ and $2.21\times10^{180}$. Alternation brought that error below $3\times10^{-32}$ at all three conditions. But its mean peak was 1.954, and its time average of 0.01330 lost to Chebyshev and Polyak at every condition.

For a Hessian eigenvalue $0<\lambda\le1$, the steps 3 then 1 have residual $(1-3\lambda)(1-\lambda)$ in $[-1/3,1)$. Repeating step 3 doubles the magnitude in the stiffest coordinate each tick. Its mean final squared error was $2.91\times10^{307}$. Squaring some individual errors overflowed binary arithmetic. Decimal accumulation preserved the full run without clipping.

| Condition | Mean error, 3 then 1 | Mean error, minimax GD | Peak, 3 then 1 | Peak, minimax GD |
|---:|---:|---:|---:|---:|
| 16 | 0.002938 | 0.003200 | 0.918 | 0.474 |
| 64 | 0.009213 | 0.01343 | 1.085 | 0.678 |
| 256 | 0.03229 | 0.05170 | 1.215 | 0.799 |

The two-step schedule improved the average against worst-endpoint GD but increased peak error. At 16, tuned GD reversed the average comparison. A later fixed-scale check gave tracking error 0.2414 for the unscaled pair. Unit-scale Cycle rose from 0.411 to 6.82 across the same conditions. Time-varying targets inject fresh error between the two steps.

## 2. Damping and games

### What the gradient actually supplies

Let $x,y$ denote offsets from an unknown centre. The loss for the minimising and maximising players is

$$
 L(x,y)=-kx^2/2+ky^2/2-cxy.
$$

Writing $z=x+iy$ makes the descent-ascent field $F=(L_x,-L_y)=(-k+ic)z$. A bilinear game has $k=0$. For $k>0$ the players have the wrong curvature for a local minimax solution. The origin in offset coordinates is a stationary point. The unconstrained indefinite game has no finite minimax saddle.

The rotating rule introduces velocity $v$. With $a=-k+ic$, $D=d+ig$ and $c=-dw$, its deterministic equations are $z'=v$ and $v'=-az-Dv$. Thus $-dv+idwz$ is friction relative to a frame turning at $w$. The skew velocity term $-igv$ is supplied by the algorithm. A bilinear gradient alone supplies neither the negative stiffness nor this velocity coupling.

For step $h$ and one measured field $f=az+\xi$, solve the implicit midpoint equations for midpoint velocity $u$.

$$
 u=\frac{v-hf/2}{1+hD/2+h^2a/4},\qquad z^+=z+hu,\qquad v^+=2u-v.
$$

The denominator uses the known slope. A general gradient oracle cannot provide this solve for free. A fixed game fixes $dw$, so varying the turning rate independently at fixed $d$ would change the game.

### Exact discrete test

Write the two roots of $\lambda^2+D\lambda+a=0$ as $\alpha+i\mu,\beta+i\nu$. The midpoint multiplier of each root is $(2+h\lambda)/(2-h\lambda)$. Its squared numerator minus its squared denominator is $8h\operatorname{Re}\lambda$. For a positive step, a negative real part therefore puts the multiplier strictly inside the unit circle.

The sum and product of the roots give

$$
 \alpha\beta\big(d^2+(\mu-\nu)^2\big)=-d^2(k+gw+w^2).
$$

Since $\alpha+\beta=-d$, both real parts are negative for $d>0$ exactly when $k+gw+w^2<0$. The allowed rates lie strictly between $(-g\pm\sqrt{g^2-4k})/2$ when $g^2>4k$. At equality in the rate test a mode is neutral.

The strict condition implies a well-defined, stable midpoint map. A repeated root can add a factor linear in the iteration count to geometric decay. The reported radius is an asymptotic rate. It gives no guarantee that every step reduces position error.

For stationary velocity friction, $w=0$ and $k>0$ give opposite signs. When $g\ne0$ the growing mode has a finite midpoint multiplier for every positive step. Its coordinate $v-(\beta+i\nu)z$ is nonzero at a nonzero rest start if $\beta<0$. Its squared magnitude grows geometrically. A bounded full state could not support this growth.

### The Merkin comparison and weight decay

The stationary damping experiment isolates loss of gyroscopic stability under friction. A pure circulatory force would push sideways even without friction. That is a distinct instability. The rotating rule couples its sideways term to the damping coefficient.

The separate control uses $k=1,g=3,h=1/2$. At rest, the undamped frequencies solve $\mu^2+3\mu+1=0$ and are distinct and real. Both midpoint modes have unit magnitude. We measured $(|z|^2+|v|^2)/|z_0|^2$. Rotational symmetry makes this ratio independent of the random start. The 16 runs here test implementation consistency.

| Velocity friction | Turn rate | Position penalty | Radius | Step 20 | Step 247 | Step 256 |
|---:|---:|---:|---:|---:|---:|---:|
| 0 | 0 | 0 | 1 | 1.107 | 1.098 | 2.583 |
| 0.01 | 0 | 0 | 1.000847 | 1.169 | 2.102 | 2.791 |
| 0.1 | 0 | 0 | 1.008473 | 1.876 | 101.19 | 117.79 |
| 0.5 | 0 | 0 | 1.040171 | 7.121 | 4.16e8 | 8.45e8 |
| 0.5 | -1.5 | 0 | 0.915701 | 0.007503 | 4.82e-20 | 9.89e-21 |
| 0.5 | -0.25 | 0 | 1.013913 | 2.631 | 1404 | 1801 |
| 0 | 0 | 0.5 | 1 | 1.360 | 1.101 | 1.425 |

A force $-\gamma z$ in acceleration changes $k$ to $k-\gamma$. The last row stays neutral. Actual first-order weight decay gives a still sharper counterexample. For $F=2iz$ and step $1/4$, simultaneous descent and ascent multiplies squared distance by $5/4$. Adding unit decay gives $13/16$. The claim that ordinary weight decay always causes the damping instability is false.

### Matching the game solvers

Every plane starts with zero decision and an unknown centre drawn from independent standard normal coordinates. The three tasks use $(k,c,g,d)$ equal to $(0,2,2,2)$, $(1,3/4,3,1/2)$ and the pair $(0,1/2,2,2),(0,2,2,2)$. Each method has the same two or four real decision coordinates and knows every slope. Initial velocity is zero.

Simultaneous gradient descent and ascent (GDA) takes both player steps at the same point. A forward call returns the field on all planes. Noise has standard deviation zero or 0.1 per real coordinate. Seed, plane and call slot determine the draw. The exact adjoint product, which multiplies by the conjugate slope, uses a full slot. An adjoint slot adds no fresh noise. EG gets independent noise on both calls.

| Method | Update in decision coordinates $\theta$ | Calls per update | Extra persistent vector |
|---|---|---:|---|
| Simultaneous GDA | Subtract $\eta f$ | 1 | None |
| Decayed GDA | Subtract $\eta(f+\gamma\theta)$ | 1 | None |
| EG | Subtract $\eta F(\theta-\eta f)$ with a fresh draw | 2 | None |
| OGDA | Subtract $\eta(2f-f_{\rm prev})$, starting with the first field as previous | 1 | Previous field |
| HGD | Subtract $\eta\bar a f$, a step on half the squared field norm | 2 | None |
| Turn | Use the midpoint velocity above | 1 | Velocity |
| Average | Subtract $f/(ja)$ on update number $j=1,2,\ldots$ | 1 | None |

Average is a diagnostic with no fitted setting. Each new field gives a direct noisy estimate $\theta-f/a$ of the centre. Taking the running average uses the same known slopes as Turn. Decay acts on the actual decision, so it can shrink the radius while moving the fixed point away from the unknown centre.

The equal-call panel gives each method 128 units. EG and HGD make 64 updates. The equal-step panel gives everyone 64 updates, so EG and HGD spend 128 units and the others spend 64. Calibration repeats these budgets. This accounting matches oracle work in the first panel. Local arithmetic differs, especially the complex solve, vector storage and inverse scaling.

The simulation counts forward calls and adjoint products at each update on each plane. Each vector call covers all planes. Persistent state fits within two vectors for every method. The extra vector stores either velocity or a previous gradient. The slopes and scalar settings are fixed during the test.

### Errors and rates

Loss is squared distance per real coordinate averaged over the last quarter of updates. The equal-call panel averages either the last 32 or the last 16 updates. The equal-step panel averages the last 16. All entries are means over 16 seeds and three games.

| Method | Clean, 128 calls | Clean, 64 steps | Noisy, 128 calls | Noisy, 64 steps |
|---|---:|---:|---:|---:|
| Turn | 2.45e-11 | 4.82e-7 | 0.001433 | 0.002947 |
| Simultaneous GDA | 1.1744 | 1.1362 | 1.1746 | 1.1362 |
| Decayed GDA | 0.6805 | 0.7524 | 0.6818 | 0.7547 |
| EG | 0.4406 | 0.4406 | 0.4491 | 0.4491 |
| OGDA | 0.4779 | 0.4856 | 0.4872 | 0.5022 |
| HGD | 4.65e-7 | 4.65e-7 | 0.000870 | 0.000870 |
| Average | 1.74e-37 | 6.91e-37 | 0.0000767 | 0.000194 |

HGD has the smaller clean mean at equal steps, reversing the equal-call result. Average uses problem structure to solve every clean plane in one update in exact arithmetic. Residuals near machine precision reflect numerical roundoff. This comparison rules out a general advantage for Turn under the available information.

| Game at equal calls | Turn | EG | OGDA | HGD |
|---|---:|---:|---:|---:|
| Bilinear, clean | 4.39e-72 | 2.09e-7 | 2.16e-27 | 0 |
| Indefinite, clean | 7.35e-11 | 1.223 | 1.337 | 0 |
| Mixed, clean | 9.40e-34 | 0.09931 | 0.09635 | 1.40e-6 |
| Bilinear, noisy | 0.000317 | 0.004862 | 0.004529 | 0.000127 |
| Indefinite, noisy | 0.002480 | 1.222 | 1.337 | 0.000305 |
| Mixed, noisy | 0.001503 | 0.1200 | 0.1198 | 0.002178 |

The mixed game favours Turn over a single global Hamiltonian step. At equal updates with noise even this comparison reverses, 0.003656 against 0.002178. The indefinite game drives much of the pooled deficit for EG and OGDA. Both selected the smallest allowed step there and still expanded.

| Clean game | Turn step | Turn radius | EG radius | OGDA radius | HGD radius |
|---|---:|---:|---:|---:|---:|
| Bilinear | 1.41421 | 0.414214 | 0.866025 | 0.707107 | 0 |
| Indefinite | 0.75 | 0.908140 | 1.000800 | 1.000800 | 0 |
| Mixed | 3 | 0.705119 | 0.984747 | 0.992030 | 0.882353 |

A radius is the largest eigenvalue magnitude per update. Its square root gives the per-call rate for a two-call update. The raw game table gives both, alongside early, late, peak and final errors. For example, clean Turn on the indefinite game goes from mean first-quarter error 0.1303 to last-quarter error $7.35\times10^{-11}$ and ends at $1.05\times10^{-12}$.

### Exact crossover against optimally tuned scalar methods

On the single bilinear plane, $a=2i$ and $D=2+2i$ give a repeated root $-1-i$. Turn has squared radius $R=(h^2-2h+2)/(h^2+2h+2)$. It is minimised at $h=\sqrt2$. Write $t=2\eta$ for the competing step.

EG has squared radius $1-t^2+t^4=3/4+(t^2-1/2)^2$. OGDA has roots $(1-2it\pm\sqrt{1-4t^2})/2$. Its larger squared magnitude is $(1+\sqrt{1-4t^2})/2$ up to $t=1/2$, and $1/4+(t+\sqrt{t^2-1/4})^2$ above. The minimum is $1/2$. HGD has radius $|1-4\eta|$ and reaches zero.

| Opponent | Turn is faster exactly when | Polynomial test for $h>0$ |
|---|---|---|
| OGDA, either budget | $R<1/2$ | $h^2-6h+2<0$ |
| EG, equal updates | $R<3/4$ | $h^2-14h+2<0$ |
| EG, equal calls | $R^2<3/4$ | $(h^2+2)^2-28h(h^2+2)+4h^2<0$ |
| HGD, either budget | Never | $R>0$ |

Equality means a tie in exponential rate. The opposite strict sign means a loss. At $h=1$, $R=1/5$ beats EG and OGDA. Very small and very large positive steps lose to both. These are clean asymptotic comparisons. A finite noisy loss also depends on the forcing and the initial state.

For other slopes, compare the actual roots. The comparison radii are $|1-\eta a+(\eta a)^2|$ for EG, the larger magnitude of $(1-2\eta a\pm\sqrt{1+4(\eta a)^2})/2$ for OGDA, and $\left|1-\eta |a|^2\right|$ for HGD. Take the maximum over planes, then apply the per-call exponent when needed.

An additional check equalised slow and fast radii on the mixed game. EG at $\eta=2/\sqrt{17}$ reduced clean equal-call loss from 0.09931 to 0.04430. For OGDA, equating its two branch values at $t/4$ and $t$ gave 0.1047. HGD at $8/17$ matched the registered clean setting. The better EG step still lost to Turn.

## 3. What a pulse costs

### Separable risk and training have different equations

For an average of per-query costs, uniform use of the mean is never worse for every finite weighted schedule exactly when the cost is convex. Two levels give the defining inequality. Repeated mixing gives the finite case. For $C(b)=ab^2+db+c$ the excess is

$$
 \overline{C(b)}-C(\bar b)=a\,\overline{(b-\bar b)^2}.
$$

Here $a$ is half the second derivative. Strictly positive $a$ makes every nonconstant schedule worse at fixed mean.

The 120-query experiment drew $a$ uniformly from 1 to 9 and integer linear and constant terms from -5 to 5. The raw pulse had 40 levels of 3 and 80 zeros. Variance was two. Its cost excess was $2a$ in all 16 seeds and averaged 8. Random triples with the same total had mean excess 3.89375. The constant schedule won this cost comparison.

Training uses the previous iterate. On $x^2/2$ the final risk after rates $u,v$ is $x_0^2(1-u)^2(1-v)^2/2$. At the same two evaluations and rate sum one, equal halves give $x_0^2/32$. Rates $1/4,3/4$ give $9x_0^2/512$, a reduction of 43.75% on every nonzero start. Rates zero and one give zero loss. The positive-rate example costs two genuine gradient steps.

A further exact counterexample removes the restriction on the constant’s mean. Starting at $(1,1)$ with Hessian $\operatorname{diag}(1,2)$, steps $1/2,1$ eliminate both coordinates. Any constant step $t$ leaves twice the loss equal to $(1-t)^4+2(1-2t)^4>0$. Strong convexity of the training loss cannot supply the proposed scheduling theorem.

### Utility, completed queries and throughput

With $u(b)=b/(1+b)$, the tangent gap at mean $m$ satisfies

$$
 (1+b)\big(b+m^2-(1+m)^2u(b)\big)=(b-m)^2.
$$

Averaging gives $\overline{u(b)}\le u(m)$. A threshold reward pays only when $b\ge3$. At most 40 such queries fit into 120 units, and the raw pulse completes all 40. It wins on this different reward.

| Schedule | Active queries | Raw units | Charged operations | Mean utility | Mean output | Completions |
|---|---:|---:|---:|---:|---:|---:|
| Uniform level 1 | 120 | 120 | 720 | 0.5 | 1 | 0 |
| Raw budget pulse | 40 | 120 | 360 | 0.25 | 1 | 40 |
| Charged budget pulse | 80 | 240 | 720 | 0.5 | 2 | 80 |

The charged experiment assigns $12u(b)$ operations to level $b$, giving costs 0, 6, 8 and 9. This is a synthetic accounting rule. No measured hardware cost or inference accuracy enters the result. Every seed gave the table values. Other random schedules at charge 720 averaged output 1.7641.

For $0\le b\le J$, the chord inequality $b\le(1+J)u(b)$ has gap $b(J-b)/(1+b)$. If mean charge cannot exceed that of a constant $m$ with $0<m<J$, mean output obeys

$$
 \frac{\bar b}{m}\le \frac{1+J}{1+m}.
$$

The bound is attained by spending a fraction $m(1+J)/(J(1+m))$ of the time at $J$ and the rest at zero. In a finite batch this needs an integral number of active slots. At $m=1,J=3$ the duty is $2/3$. The gain of two requires twice the raw input. At fixed raw input the concave utility claim fails.

## Evidence and limits

The primary outcomes come from synthetic sequences and affine games. The extra fixed-scale tracking and mixed-radius controls were added after seeing the registered results. They did not change any fitted setting, primary contrast or original table. The additional two-coordinate training example is a proof, outside the statistical family.

The switching work law for a physical equilibrium cycle needs energies and a definition of exchanged work. These learning problems have neither. Counting gradient calls or assigned operations cannot establish a thermodynamic work floor. No gain here is attributed to that fourth law.

N0 covers classical matrix stability, polynomial iterations, game updates, midpoint integration and convexity. N1 covers the particular comparisons, budget reversals and their combined verification here. The labels give no claim of priority. There was no literature review or evaluation on a learned network.

### Proof and replay guide

The proof source in `Transfer.lean` uses only the core library. Its field calculations apply to linearly ordered fields. The root construction asks explicitly for square roots of nonnegative elements. The discrete stability theorem concerns strict modal radii. The passage to asymptotic decay of a finite matrix, including a repeated root, uses ordinary linear algebra in this report.

| Claim | Selected checked declarations |
|---|---|
| Two steps, static and commuting controls | `alternating_error`, `static_mixture_floor`, `commuting_diagonals`, `static_rate_floor`, `step_cycle` |
| Area and focusing conditions | `commutator_floor`, `focus_window` |
| Discrete mode and growing projection | `modal_equations`, `modal_update`, `stationary_mode`, `rest_excites`, `mode_growth_floor` |
| Rotation and position decay | `split_field`, `discrete_stability_iff`, `position_penalty_neutral`, `decay_counterexample` |
| Exact solver comparisons | `eg_floor`, `optimistic_floor`, `optimistic_attained`, `critical_modes`, `radius_boundaries`, `hgd_block` |
| Convex costs and training | `no_pulse_iff_convex`, `quadratic_slack`, `terminal_reversal`, `beat_every_constant` |
| Concave utility and priced output | `utility_uniform`, `threshold_limit`, `output_bound`, `optimal_duty` |

All 55 named theorems passed a fresh kernel replay. Their dependency lists contain only `propext`, `Classical.choice` and `Quot.sound`. The simulation and statistical code remain outside that proof. The independent checker used exact arithmetic for 984 focusing cases, 1,836 complex stability cases and the integer midpoint trajectories, then compared 336 checkpoints with the numerical runs.

The verifier also enumerated all sign patterns for each primary test. Three execution modes regenerated identical bytes for all nine tables. The [reproduction guide](README.md) lists the scripts and evidence files.

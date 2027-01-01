# How far can a turn travel before the signal fades?

For inference engineers, a turn in a flock poses a useful test. Can a local update carry a decision across a long sequence in time for the readout? On a path of diameter 128, an inertial update reached a site 96 edges away in 105 steps. A heat update took 4,359. Changing the path to local attention pushed the inertial crossing to step 131, past the deadline.

A narrow identity survives the transfer. At one frequency the normalised one-dimensional response of a damped wave is the scale and rotation of a complex coordinate. Keeping the geometry, the source normalisation or the full attention rule changes which equalities hold. Neither the field observations nor these experiments establish that a flock minimises latency.

## What counts as an explanation

Stage A records what was measured or modelled. Stage B replaces the organisms with a state space, a map, units, a boundary condition and an observable. A transfer requires an explicit change of variables that commutes with the update, or an error estimate in a stated norm. A similar output on one input can also occur when the operators differ.

I use four working tests for a proposed stopping point in the chain of explanations. These definitions specify how to repeat the analysis.

* **T1. Remove the name.** Can the claim be derived from a more elementary update, law or symmetry? If so, continue to that derivation.

* **T2. Vary the assumptions.** Change a scale, boundary, topology or resource. Identify a counterexample to any stronger statement.

* **T3. Check the map.** Preserve the domain, the observable, the units and the composition rule. Test the inverse or give a witness to the lost information.

* **T4. Check the stopping point.** Exhibit an identity, bound or counterexample checkable independently of the narrative. Specify the observation that would disqualify the proposed use.

The stopping points below are conditional mathematical statements. They separate identities checked in Lean, analytic derivations under stated hypotheses and finite measurements. Measurements cannot certify optimality. The definition of an experimental threshold remains a choice even when an equation predicting it is exact.

## 1. Angular inertia and the delay of a turn

### From a measured turn to a field equation

**Stage A.** [Attanasi and colleagues](https://arxiv.org/abs/1303.7097) reported approximately linear propagation with little attenuation during collective turns. [Cavagna and colleagues](https://arxiv.org/pdf/1403.1202) introduced rotational inertia and derived a phase equation on an ordered, slowly changing network. Their continuum stiffness absorbs factors from spacing and coordination.

**Stage B.** Freeze positions. Take a smooth orientation field $v\in S^2$, a tangent angular momentum $s$ with $s\cdot v=0$, inertia $\chi>0$, stiffness $J>0$ and drag $\eta\ge0$. Take periodic or zero-flux boundaries for integrated balances. In a frame following the mean flow, without stochastic torque or changes in density, set

$$
\partial_t v=\chi^{-1}s\times v,\qquad
\partial_t s=v\times f-(\eta/\chi)s,\qquad f=J\nabla^2 v .
$$

On a fixed symmetric graph $W\ge0$ take $A=D-W$, $D_{ii}=\sum_jW_{ij}$ and $f_i=-J(Av)_i$. The diagonal part vanishes in the torque, leaving $Jv_i\times\sum_j W_{ij}v_j$. Here $J/\chi$ has units of squared speed in the continuum and inverse squared time for a dimensionless graph. A lattice spacing converts the two.

On a regular mesh the centred second difference divided by spacing squared has error at most $h^2\sup|\partial_i^4 v|/12$ per coordinate and component. No such scalar approximation follows from neighbour count alone. An irregular graph can induce drift and anisotropy. [Silent Flocks](https://arxiv.org/abs/1410.2868) treats additional density and velocity modes.

### What is conserved and where the energy goes

Antisymmetry gives $\partial_t|v|^2=0$ and $\partial_t(s\cdot v)=-(\eta/\chi)s\cdot v$. The torque equals $J\partial_a(v\times\partial_a v)$ with a sum over spatial coordinates. Opposite edge torques cancel on a symmetric graph. Total spin is constant at zero drag and decays at rate $\eta/\chi$ otherwise. The length of $s$ can change under torque.

$$
H=\int\left(\frac{|s|^2}{2\chi}+\frac J2|\nabla v|^2\right)dx,\qquad
\dot H=\int\left(\frac{s}{\chi}\cdot\dot s-f\cdot\dot v\right)dx
=-\frac{\eta}{\chi^2}\int|s|^2dx .
$$

The graph potential is $J\sum_{ij} W_{ij}|v_i-v_j|^2/4$. Cancellation uses $s\cdot(v\times f)=f\cdot(s\times v)$. Time dependent weights contribute extra work. A directed neighbour list can even change total spin without drag.

### The reversible and dissipative brackets

Use the Lie algebra of rotations acting on translations. Write $F_s,F_v$ for functional derivatives. The Poisson bracket on its dual is

$$
\{F,G\}=\int s\cdot(F_s\times G_s)
+v\cdot(F_s\times G_v+F_v\times G_s)\,dx .
$$

The cross product satisfies Jacobi and $[a\times,b\times]=(a\times b)\times$ as operators. Thus the rotation action is a representation, giving Jacobi for this semidirect product and hence its linear Poisson bracket. The two pointwise Casimirs are $|v|^2$ and $v\cdot s$. On the unit, zero-projection leaf the phase space is $T^*S^2$, with $s=v\times p$ and $p=s\times v$.

The bracket gives $\dot v=H_s\times v$ and $\dot s=H_s\times s+H_v\times v$. Substituting $H_s=s/\chi$ and $H_v=-f$ recovers the reversible terms. Dissipation of $H$ rules out a closed energy-conserving representation with $H$ as the entire energy when $\eta>0$.

Introduce a scalar heat reservoir $e$, constant $T>0$, total energy $E=H+e$ and entropy $S=e/T$. Put $P_v=I-vv^\top$ and

$$
B F=P_v(F_s-(s/\chi)F_e),\qquad
[F,G]=\eta T\int BF\cdot BG\,dx,\qquad
\dot F=\{F,E\}+[F,S].
$$

This is an explicit instance of the [GENERIC bracket conditions](https://arxiv.org/pdf/0910.1460). The metric bracket is symmetric positive semidefinite. $BE=0$ and $\{F,S\}=0$ for every $F$. The dissipative terms are $0,-\eta s/\chi,\eta\int|s/\chi|^2 dx$ on $(v,s,e)$. Entropy production is nonnegative. The constant temperature is a bath assumption.

Ordinary Landau–Lifshitz–Gilbert dynamics on $S^2$ has the form $\dot v=a\,v\times f+b\,v\times(v\times f)$. This shares the tangent identity. Fix $v$ and $f=0$ and vary $s$. The inertial field can move with any tangent velocity while this first-order field stays still. The state dimensions differ, four and two per site. A normalised spinor modulo phase still has two.

Eliminating $s=\chi v\times\dot v$ gives $\chi P_v\ddot v+\eta\dot v=P_v f$. Its zero-inertia limit is the projected gradient term because $P_v f=-v\times(v\times f)$. Precession with arbitrary coefficient does not follow. [Inertial magnetisation models](https://arxiv.org/abs/2209.02914) also require a second derivative. Equality of complete dynamics would require matching all torques.

### Dispersion, three different clocks and a crossover

Linearise at $(v,s)=(e_3,0)$ with tangent perturbations $(u,\sigma)$. To first order, $\chi\dot u=\sigma\times e_3$ and $\dot\sigma=e_3\times J\Delta u-(\eta/\chi)\sigma$. The identity $(e_3\times w)\times e_3=w$ for tangent $w$ yields

$$
\chi u_{tt}+\eta u_t-J\Delta u=0,\qquad
\chi\ddot u_\lambda+\eta\dot u_\lambda+J\lambda u_\lambda=0 .
$$

The second equation uses an eigenvalue $\lambda$ of $A$. In the exact projected equation the tangential linearisation discards products. For example the ambient correction to $\chi v_{tt}+\eta v_t-J\Delta v$ is $(J|\nabla v|^2-\chi|v_t|^2)v$. Its norm is bounded by $J|\nabla v|^2+\chi|v_t|^2$.

With $e^{i(k\cdot x-\omega t)}$, write $k$ for the wavenumber magnitude. Completing the square gives

$$
\omega^2+i\frac{\eta}{\chi}\omega-\frac J\chi k^2=0,\qquad
\omega_\pm(k)=-i\frac{\eta}{2\chi}\pm\sqrt{\frac J\chi k^2-\left(\frac{\eta}{2\chi}\right)^2}.
$$

$$
c_s=\sqrt{J/\chi},\quad \beta=\eta/(2\chi),\quad
k_c=\eta/(2\sqrt{J\chi}),\quad L_c=2\sqrt{J\chi}/\eta.
$$

For $\eta>0$ and $k=1/L>0$, $4J\chi k^2>\eta^2\iff L<L_c$. Equality gives a repeated temporal root and a $t e^{-\beta t}$ solution. A wavelength uses $2\pi/k$. A bounded domain has its own lowest mode. At zero drag take $L_c=\infty$.

1. **Front.** The principal wave operator has speed $c_s$. For energy density $e_u=(\chi|u_t|^2+J|\nabla u|^2)/2$, the flux $-J u_t\cdot\nabla u$ has magnitude at most $c_s e_u$. The local balance has sink $-\eta|u_t|^2$. Integration outside a cone expanding at $c_s$ forbids energy ahead of a compact disturbance. Thus $T_{\rm front}=L/c_s=L\sqrt{\chi/J}$ for a direct nonzero front.

2. **Wave packet.** For $k>k_c$ the phase and group speeds are $c_s\sqrt{1-(k_c/k)^2}$ and $c_s/\sqrt{1-(k_c/k)^2}$. The amplitude factor is $e^{-\beta t}$, giving $e^{-L/L_c}$ over a front transit. The diverging group speed near cutoff cannot advance the front.

3. **Decay.** For $k<k_c$ the slow rate is $\beta-\sqrt{\beta^2-c_s^2k^2}$. Its reciprocal equals $\eta(1+\sqrt{1-(k/k_c)^2})/(2Jk^2)$. The heat equation $\eta u_t=J\Delta u$ has modal time $T_{\rm diff}=(\eta/J)L^2$, recovered at fixed $k$ as $\chi\to0$ after the fast transient.

For a packet confined to $k\ge k_0>k_c$, the relative frequency error from $c_sk$ is at most $(k_c/k_0)^2$. Comparing each forward Fourier factor after removing damping gives a norm error at most $tc_s k_c^2/k_0$ times the initial packet norm, by $|e^{ia}-e^{ib}|\le |a-b|$ and Parseval. Small distortion requires a band and a time horizon.

In the strict heat limit, an impulse on the infinite line has kernel $(4\pi Dt)^{-1/2}e^{-x^2/(4Dt)}$ with $D=J/\eta$. Differentiating its log at fixed $x=L$ places the peak at $L^2/(2D)$. There is no finite front in this limit. This gives a second quadratic clock with a different constant.

The two reference times satisfy $T_{\rm ball}<T_{\rm diff}\iff L>L_c/2$ for positive drag. The discriminant changes sign at $L_c$. Equating a heat decay time to a transit time does not locate that transition. Both local stencils have graph support out to one more edge per step. Observable amplitude and mixing time supply different latency tests.

### A specified delay and its stability wall

Delay the whole restoring force and keep drag instantaneous. For a nonconstant mode set $K=J\lambda>0$. The characteristic equation for $e^{st}$ is

$$
F(s)=\chi s^2+\eta s+K e^{-s\tau}=0 .
$$

At $s=i\nu$, $K\cos(\nu\tau)=\chi\nu^2$ and $K\sin(\nu\tau)=\eta\nu$. Squaring and adding fixes one positive frequency. For $\eta>0$,

$$
\nu^2=\frac{\sqrt{\eta^4+4\chi^2K^2}-\eta^2}{2\chi^2},\qquad
\tau_{\rm crit}=\frac{\operatorname{atan2}(\eta,\chi\nu)}{\nu}.
$$

The other crossings add $2\pi n/\nu$ for integers $n>0$. At zero delay both roots are stable. In the closed right half-plane $|s||\chi s+\eta|\le K$, hence $\chi |s|^2\le K$. No root enters from infinity. The argument principle therefore gives stability up to the first crossing. Implicit differentiation gives

$$
\Re\left[(ds/d\tau)^{-1}\right]_{i\nu}
=\frac{2\chi^2\nu^2+\eta^2}{\nu^2(\chi^2\nu^2+\eta^2)}>0 .
$$

Every crossing goes to the right. The critical pair is neutral at equality and grows past it. A stable finite amplitude cycle requires a nonlinear saturation argument. Zero drag has no strictly stable initial band. The uniform mode retains a constant orientation.

The threshold decreases as $K$ increases since $\nu$ increases and the positive angle decreases. Use the largest graph eigenvalue. An unbounded continuum spectrum has infimum zero. Delaying only neighbour input, adding communication buffers or sampling in time changes the polynomial. The numerical oracle follows the crossing pair at offsets of $\pm0.5\%$ for three parameter sets.

### From the field to a tied layer

For $X_n\in\mathbb R^{N\times d}$ and self-adjoint $A\succeq0$ in a fixed inner product, the heat layer is $X_{n+1}=(I-D A)X_n$. Here $D$ includes the step. Its mode factors are $1-D\lambda$. With $0<D\lambda_{\max}<2$, nonconstant modes of a connected graph vanish. On paths with constant stable step, $\lambda_2=\Theta(L^{-2})$ and fixed-factor attenuation takes $\Theta(L^2)$ steps.

Residual notation alone implies no such generator. A one-site shift can be written $I+(\mathrm{shift}-I)$ and moves a symbol one edge per step. Global attention can connect endpoints at once. Jacobi iterations depend on their splitting. The following transfer applies to fixed reciprocal mixing, including a tied attention head with frozen queries and keys.

Put $\delta=\eta\Delta t/(2\chi)$ and $Z=(J/\chi)\Delta t^2 A$. Advance the two-state layer by

$$
(1+\delta)X_{n+1}=(2I-Z)X_n-(1-\delta)X_{n-1}.
$$

Centred differences have equation residual bounded modewise by $\Delta t^2(\chi\sup|u^{(4)}|/12+\eta\sup|u^{(3)}|/6)$ on one step. At zero drag this is leapfrog. For scalar $z$ in the spectrum of $Z$, the transfer matrix on consecutive samples is $\left(\begin{smallmatrix}2-z&-1\\1&0\end{smallmatrix}\right)$, of determinant one. It preserves oriented area and

$$
E(x,y)=(x-y)^2+zxy=\tfrac14[(4-z)(x-y)^2+z(x+y)^2].
$$

The general update gives $E(x_{n+1},x_n)-E(x_n,x_{n-1})=-\delta(x_{n+1}-x_{n-1})^2$. Its determinant is $(1-\delta)/(1+\delta)$. Damping breaks symplecticity. The zero-drag roots solve $\mu^2-(2-z)\mu+1=0$. They both have unit modulus iff $0\le z\le4$.

Strict positive energy on nonzero modes requires $\Delta t\sqrt{J\lambda_{\max}/\chi}<2$. At either endpoint a repeated root permits linear growth. Set mean momentum to zero or remove the mean. For $0<z<4$, $E\ge\min(z,4-z)(x^2+y^2)/2$. Conditioning degrades at the edges. For positive drag the quadratic Schur conditions reduce to $z>0$, $4-z>0$ and $|1-\delta|<1+\delta$.

No scalar feature norm or gradient is protected by this result. At $z=1$, equal samples $x=y=1$ give next value zero. A separate spherical layer may rotate $v$ by $\exp(\Delta t[s]_\times/\chi)$, where $[s]_\times w=s\times w$. The generator is skew so each rotation is orthogonal. A torque kick at fixed $v$ preserves tangency. These facts leave the derivative of a state-dependent rotation unconstrained.

**When linear depth is exact.** On the infinite chain at Courant number one the recurrence is $u_i^{n+1}=u_{i-1}^n+u_{i+1}^n-u_i^{n-1}$. Initialise both slices as $f(i-n)$. Substitution gives that translation for every step. If $f$ vanishes on positive indices and $f(0)\ne0$, site $L$ first receives $f(0)$ at step $L$. This special solution avoids the growing endpoint mode.

An interior stability margin gives another linear-depth bound. On a path choose a fixed positive time step with $z_{\max}\le4-\epsilon$ and zero drag. Each mean-free mode rotates through $\vartheta=2\arcsin(\sqrt z/2)$ per step, so the slowest nonzero mode reaches a quarter period in $\lceil\pi/(2\vartheta_{\min})\rceil=\Theta(L)$ steps. This describes a mode, with no guarantee for arbitrary readouts.

Fixed positive drag eventually overdamps the longest modes. Maintaining the underdamped regime as $L$ grows needs $\eta/\chi=O(1/L)$ with a sufficiently small constant. At zero drag boundaries can return a pulse indefinitely. With $m$ whole steps of delayed stiffness the new characteristic equation is $\mu^m[(1+\delta)\mu^2-2\mu+1-\delta]+z\mu=0$ up to redundant zero roots. Check its roots afresh.

**Stopping tests for angular transport.** T1 reduces a turn to torque balance, then to the antisymmetric cross product and a quadratic. T2 changes drag, delay and boundary reflection. T3 preserves only the linear transverse mode in the graph update. T4 rejects deployment for an unstable root, a missed amplitude deadline or a failed readout. The rotation identity cannot rescue any of these failures.

## 2. Which part of a neighbourhood survives a scale change?

**Stage A.** [Ballerini and colleagues](https://pubmed.ncbi.nlm.nih.gov/18227508/) estimated an average of six to seven interacting neighbours from three-dimensional field data. This estimate concerns an observed interaction range. It supplies neither a universal connectivity threshold nor a bandwidth optimum.

**Stage B.** Given distinct indexed points $x_i\in\mathbb R^d$, sort $j\ne i$ by $(\|x_j-x_i\|^2,j)$. Let $B_{ij}$ indicate the first $k$ entries. A positive homothety multiplies squared distances by $\alpha^2$ and preserves ties. Thus $B(\alpha x)=B(x)$ entry by entry. Translation and a common orthogonal map also preserve the order.

For the unweighted union $W=\max(B,B^\top)$ or mutual graph $W=\min(B,B^\top)$, the degree matrix, Laplacian, eigenvalues and every cut remain identical. In particular the combinatorial gap $\lambda_2$ and conductance

$$
\Phi=\min_{0<\mathrm{vol}(U)\le\mathrm{vol}(V)/2}
\frac{\sum_{i\in U,j\notin U}W_{ij}}{\mathrm{vol}(U)},\qquad
\mathrm{vol}(U)=\sum_{i\in U}D_{ii}
$$

are invariant whenever defined. The normalised gap also follows for a fixed convention at isolates. The proof is equality of matrices. It permits a zero gap. Two separated clusters of $k+1$ sites each already defeat connectivity.

For a radius $\epsilon$, two points at $0,1$ are joined at $\epsilon=2$ and separated after tripling distances. Their Laplacian gap falls from 2 to 0. Dilation past $\epsilon/\min_{i\ne j}d_{ij}$ removes all edges. Compression below $\epsilon/\max_{ij} d_{ij}$ gives degree $N-1$ and $N(N-1)$ directed interactions. Quadratic growth concerns total work.

### Why seven cannot be a general threshold in three dimensions

Consider a unit-rate Poisson process in cubes of growing volume $V$. In a fixed ball put exactly $k+1$ points within radius $0.1$ of its centre. Leave the rest out to radius 6 empty except for small guard balls of radius $0.05$ centred at $\pm3e_i$ for the three axes, each with $k+1$ points. This finite event has positive probability for fixed $k$.

Each guard has $k$ closer companions than any central point. For an outside point at radius $r\ge6$ choose the axis with projection at least $r/\sqrt3$. The distance to every point in that guard is at most $\sqrt{r^2+9-2\sqrt3 r}+0.05<r-0.1$. Hence outside points cannot link to the centre either. The central component is isolated even in the union.

Disjoint copies give independent trials. A fixed $k$ therefore fails with probability tending to one. The construction also yields a logarithmic lower scale by multiplying all radii by $k^{1/3}$. Each prescribed count then has probability at least $e^{-Ck}$ for a fixed constant, by the Poisson mass formula and $(k+1)!\le(k+1)^{k+1}$. There are order $V/k$ trials.

For an upper scale tile a cube by cells of volume between $c\log V$ and $2c\log V$ for large $c$. A Poisson count of mean $\mu$ is empty with probability $e^{-\mu}$ and exceeds $2\mu$ with probability at most $(e/4)^\mu$ by the exponential moment at $\log 2$. A union bound gives occupied cells with $O(\log V)$ sites each with high probability.

Points in the same or face-adjacent cells are within $\sqrt6$ cell widths. A ball of that radius touches only a fixed number of cells. Thus sufficiently large $k=C'\log V$ includes the connecting edges. This proves the order for this model without claiming a sharp constant. The [planar critical-constant theorem](https://arxiv.org/abs/0708.4007) concerns a square and a different dimension.

### A routing map and a reciprocity check

For real scores $S\in\mathbb R^{N\times N}$ with diagonal excluded, retain the largest $k$ per row and apply a masked softmax to values $X\in\mathbb R^{N\times d}$. Every strictly increasing row transformation preserves support with fixed tie handling. A positive temperature leaves the order intact. With two scores $0,1$ the larger weight $1/(1+e^{-1/T})$ varies with $T$.

A score threshold can switch at any rescaling. The distance score $-\|x_i-x_j\|^2$ is a dot product of $(2x_i,-\|x_i\|^2,1)$ with $(x_j,1,\|x_j\|^2)$. The row offset matters for thresholding. Anisotropic changes can reorder candidates. If each score changes by at most $\varepsilon$, a boundary gap greater than $2\varepsilon$ protects membership.

Detailed balance for positive masses requires $\pi_iP_{ij}=\pi_jP_{ji}$. One unreciprocated edge suffices to rule it out. At coordinates $0,1,3$ with $k=1$, site 3 selects 1 and site 1 selects 0. Symmetric support alone also permits unequal forward and reverse products around a cycle. Symmetrise the weights before normalising and take $\pi_i\propto D_{ii}$ to restore balance.

For an undirected union, increasing $k$ only adds edges. Each added edge contributes a positive semidefinite rank-one form $(x_i-x_j)^2$, so the combinatorial gap cannot decrease by the Rayleigh quotient. This argument gives no monotonicity for the normalised gap or prediction accuracy.

The directed mask costs $Nk$ stored entries. The union has at most $2Nk$, with no per-row cap of $k$. Finding candidates by brute force still uses quadratic score work. A fixed causal prefix mask generally precludes reciprocal waves. Use a separate bidirectional block on already available context or give up that spectral proof.

**Stopping tests for ranks.** T1 reduces topology to order comparisons. T2 separates uniform scaling from rearrangement and fixed degree from connectivity. T3 transfers the support with a tie rule, losing probability invariance. T4 checks the actual connected components, edge budget and task score. Reject a wave coupling when detailed balance fails or the required minimum gap disappears.

## 3. What information fits in a projection?

**Stage A.** [Pearce and colleagues, equation 1 and its three-dimensional extension](https://arxiv.org/pdf/1407.2414) model a response to directions where the view changes between light and dark. They combine that direction with local alignment of visible neighbours and noise. The paper proposes a model. It does not establish a linear global sensor in a field experiment.

**Stage B.** For an observer at $x_i$, project opaque objects into sets $C_{ij}\subset S^2$ by ray intersection. The silhouette is $D_i=\bigcup_{j\ne i} C_{ij}$. The angular area and boundary operators are distinct observables,

$$
a_i=\int_{S^2}\mathbf1_{D_i}(n)\,d\Omega,\qquad
b_i=\frac{\int_{\partial D_i} n\,d\ell}{\int_{\partial D_i}d\ell}.
$$

Take $b_i=0$ for empty boundary. On the circle the second expression is the mean of unit vectors to transition angles. An explicit noiseless update with local alignment is $v'_i=\mathrm{normalise}(c_p b_i+c_a k_i^{-1}\sum_{j\in V_i}v_j+c_m v_i)$ with $V_i$ the nearest visible set. Use zero for an absent term and retain $v_i$ on a zero resultant.

The angular domain has area $4\pi$ and $b_i$ has three outputs. The union is idempotent. Superposing two identical opaque caps leaves the same boundary and area while addition doubles a nonzero response. Arbitrarily many disjoint small caps fit on the sphere. Building all boundaries need not cost constant work. Even for a linear scalar readout per site the joint matrix can be the identity of rank $N$.

The area error from a perturbed silhouette is at most the area of the symmetric difference. Boundary response has no such uniform guarantee. Add many tiny disjoint caps in one patch with radii proportional to $1/m$ for $m$ caps. Their total area tends to zero but boundary length stays finite. This defeats a general area-based error estimate for $b_i$.

### A different operator with a provable approximation

For scalar charges $q_j$ within radius $a$ of a centre, take a target at radius $R>a$, separation angle $\gamma_j$, source radii $\rho_j$ and potential $U=\sum_j q_j/|x-y_j|$. The generating function of Legendre polynomials gives

$$
U_p=\frac1R\sum_j q_j\sum_{\ell=0}^p (\rho_j/R)^\ell P_\ell(\cos\gamma_j),\qquad
|U-U_p|\le\frac{\sum_j |q_j|}{R-a}\left(\frac aR\right)^{p+1}.
$$

Indeed $|P_\ell(t)|\le1$ on $[-1,1]$, for instance by averaging $(t+i\sqrt{1-t^2}\cos u)^\ell$ over $u\in[0,\pi]$. Sum the geometric tail. The spherical harmonic addition formula separates each degree into $2\ell+1$ terms, hence rank at most $(p+1)^2$ per separated block. The bound applies per channel and needs a separation ratio bounded away from one.

The [fast multipole method for Laplace potentials](https://arxiv.org/abs/2008.00653) reuses expansions on a hierarchy. A single shared projection can instead be written

$$
X\mapsto SX+U(V^\top X),\qquad S\in\mathbb R^{N\times N},\
\mathrm{nnz}(S)\le Nk,\quad U,V\in\mathbb R^{N\times r}.
$$

With indices and factors supplied, this costs $O(Nd(k+r))$ and stores $O(N(k+r))$ coefficients. For a fixed far matrix $F$, the output error is bounded by $\|F-UV^\top\|_2\|X\|_F$. For an estimated normalised row with true numerator $n$, denominator $b\ge b_0>0$ and errors $e_n, |e_b|<b_0$, the error is at most

$$
\frac{\|e_n\|+\|n\||e_b|/b_0}{b_0-|e_b|}.
$$

This follows by subtracting the quotients. Neither an occluding boundary nor arbitrary softmax scores meet the Laplace expansion hypotheses. An opposite-site permutation has every singular value one, so a rank-$r<N$ approximation alone has spectral error at least one by testing a null vector. For a fixed local mask, restrict to separated source and target blocks to obtain the same obstruction up to their size.

An exact shared mean uses $U=\mathbf1,V=\mathbf1/N$. One logical reduction moves global information across a sequence. With fan-in at most $b>1$ it still requires at least $\lceil\log_b N\rceil$ communication levels. Pure local layers have zero sensitivity beyond their hop radius by induction on depth.

**Stopping tests for projection.** T1 distinguishes an integral over edges from an area and from superposition. T2 duplicates a cap and moves sources towards the expansion radius. T3 transfers a separable matrix only where the factorisation is supplied or certified. T4 rejects a rank budget on the withheld distant-copy task or when the tail exceeds the error allowance.

## 4. Phase, precedence and waiting for a buffer

**Stage A.** [Portugal and colleagues](https://pubmed.ncbi.nlm.nih.gov/24429637/) observed wingtip paths in spatial phase at offset positions in a V and opposite phasing directly behind. This does not show that every follower receives positive work or that a single sinusoid describes a wake.

**Stage B.** A transported harmonic $w$ satisfies $(\partial_t+U\partial_x)w=0$ for constant $U>0$, with $w(0,t)=A\cos\omega t$. At a downstream displacement $\Delta x$, its phase delay is $\omega\Delta x/U$. Let the receiver be $\cos(\omega t-\Delta\phi)$. The cycle-averaged product is

$$
\overline P=\tfrac12 A\cos(\Delta\phi-2\pi\Delta x/\lambda),\qquad
\lambda=2\pi U/\omega .
$$

For $A>0$ the optimum lag is $\Delta\phi=2\pi\Delta x/\lambda\bmod 2\pi$. A negative amplitude shifts it by $\pi$. Timing error $\epsilon$ costs at most $|A|\omega^2\epsilon^2/4$ in the optimised proxy. A phase error of $\pi/2$ erases the gain. Additional harmonics, a varying advection speed and lift dynamics require a new objective.

### What a phase schedule can promise

Convert position to transit time first. The lag angles are $\phi_i=\phi_0+\omega\Delta x_i/U$. For a fixed deterministic pipeline with per-stage times $t_i$, define $s_i=\sum_{a<i}t_a$, $B=\max_i t_i$, $W=\sum_i t_i$. Stage $i$ starts job $j$ at $s_i+jB$, indexed from zero. This schedule is feasible with one server per stage, available inputs and adequate buffers.

A fixed phase encodes $2\pi s_i/B\bmod 2\pi$. Carry the integer job and cycle indices too. A phase alone loses whole periods. Stage precedence gives the first completion at $W$. The bottleneck must process all $m$ jobs and has fixed upstream and downstream time. Its lower bound $W+(m-1)B$ is attained. Serialising jobs takes $mW$, giving gain $mW/[W+(m-1)B]$ and limiting rate $1/B$.

For variable service $t_{ij}$ let $C_{ij}$ denote the earliest finish, with out-of-bounds predecessors at time zero. The actual synchronous comparison here uses a barrier across each occupied antidiagonal,

$$
C_{ij}=t_{ij}+\max(C_{i-1,j},C_{i,j-1}),\qquad
D_\ell=\max_{i+j=\ell}t_{ij},\qquad
C_{ij}\le\sum_{\ell=0}^{i+j}D_\ell.
$$

Every path visits one cell per diagonal. Induction gives the bound. Equality at the last cell requires a monotone path through a maximum on every diagonal. The gain is the ratio of this sum to the longest path. It can be one. Unpredictable jitter requires readiness signals. A fixed nominal phase can start before the input exists.

### Two slots impose another dependency

Use a precise model for staggered double buffering. Fetch and write have separate serial engines, each item retains a slot until its write completes, and the next fetch reuses the slot from two jobs before. With missing indices set to zero,

$$
F_j=f_j+\max(F_{j-1},W_{j-2}),\qquad
W_j=w_j+\max(F_j,W_{j-1}).
$$

The mapping to a specific double-buffer implementation requires the same slot lifetime. Releasing on write start, using shared engines or allowing reordering changes the graph.

The unlimited two-stage update deletes $W_{j-2}$ from the first maximum. The schedules coincide iff the extra predecessor never delays a fetch in that unlimited schedule. For $f=(1,1,1,3)$ and $w=(1,3,1,1)$ the unlimited finish is 7 and the two-slot finish is 9. Matching one periodic example cannot identify the maps.

For key and value prefetch, use job indices for tiles, readiness for the producer and a release event from the last consumer of a slot. Add network and reduction dependencies explicitly. Reordering independent tiles cannot remove an all-reduce required by the computation. The transported harmonic composes by phase addition while the schedule composes by maxima and sums of service times.

**Stopping tests for scheduling.** T1 derives a lag from transport and a start time from predecessors. T2 flips the harmonic sign and exhausts a buffer. T3 maps only deterministic transit times to lag angles, keeping job indices. T4 rejects an early read, a slot overwrite or any claimed strict gain on a path that meets every diagonal maximum.

## 5. Is a damped turn the same operator as a loxodromic position map?

### Fix the source before comparing the kernels

Use a unit point source with time dependence $e^{-i\Omega t}$, $\Omega>0$, in the whole space. Taking the temporal Fourier component gives the outgoing resolvent

$$
[-J\Delta-(\chi\Omega^2+i\eta\Omega)]G=\delta_0,\qquad
Q^2=(\chi\Omega^2+i\eta\Omega)/J,\qquad Q=k+i\kappa .
$$

Take $k>0,\ \kappa\ge0$ and the outgoing limit for zero drag. Put $q=iQ=-\kappa+ik$. Matching real and imaginary parts gives $k^2-\kappa^2=\chi\Omega^2/J$ and $2k\kappa=\eta\Omega/J$. In particular $k>\kappa$ in this convention before sampling. Independently chosen position parameters need not admit that physical interpretation at a specified frequency and spacing.

In one dimension the outgoing solution off the origin is $Ae^{q|x|}$. Integrate across zero. Continuity removes a derivative of a delta and $-J[G'(0^+)-G'(0^-)]=-2JqA=1$. In three dimensions put $r=|x|$ and solve $(rG)''+Q^2(rG)=0$ for $r>0$. Unit flux $-4\pi Jr^2G'(r)\to1$ fixes the amplitude. The results are

$$
G_1(x)=\frac{i}{2JQ}e^{(-\kappa+ik)|x|},\qquad
G_3(r)=\frac{1}{4\pi Jr}e^{(-\kappa+ik)r}.
$$

A prefactor $1/(2\gamma)$ therefore needs $\gamma=-Jq$, generally complex. The undifferentiated three-dimensional kernel diverges at the source. There is no finite $G_3(0)$ normalisation. Multiplying by $4\pi Jr$ recovers a ray amplitude, which changes the operator. At zero frequency the one-dimensional static inverse has no decaying whole-line branch.

For lattice samples spaced by $h$ define $u=e^{qh}$, $\alpha=\kappa h$ and $\theta=kh\bmod 2\pi$. Then

$$
\frac{G_1(h(m-n))}{G_1(0)}
=e^{(-\alpha+i\theta)|m-n|}=u^{|m-n|},\qquad L_a L_b=L_{a+b},\quad L_a:z\mapsto u^a z.
$$

The composition law holds for increasing distance. Using signed displacements with the absolute value would make a trip from 0 to 1 and back multiply by $u^2$ instead of 1. The bilateral kernel is a matrix of ray coefficients. It is neither a signed translation representation nor the temporal initial-value propagator. Time-domain reconstruction integrates frequencies with different $q$.

Discretising the PDE before inversion also changes the answer. On the infinite centred-difference chain let $w=\chi\Omega^2+i\eta\Omega$. A discrete unit source has response $C\rho^{|j|}$ with $\rho+\rho^{-1}=2-h^2w/J$ and $C=h^2/[J(\rho^{-1}-\rho)]$ on the decaying branch. This follows by substitution at $j\ne0$ and then at $0$. Band edges require separate limiting analysis.

The continuum sample gives $2\cos(Qh)=2-h^2w/J+O(|Qh|^4)$, so the two multipliers generally differ. For real $\Omega$ with positive drag, the discrete decaying root still supplies a geometric kernel. A finite path adds boundary conditions. An arbitrary graph resolvent depends on eigenvectors and multiple paths.

### What the projective lift preserves

The diagonal matrix $\mathrm{diag}(e^{qh/2},e^{-qh/2})$ has determinant one. In the chart $z=\psi_+/\psi_-$ its action is $z\mapsto uz$. This extends to the Riemann sphere fixing zero and infinity, and to $(z,y)\mapsto(uz,|u|y)$ in the upper half-space model of hyperbolic three-space. Substitution preserves $(|dz|^2+dy^2)/y^2$.

For $|u|\ne1$ this is loxodromic in the convention including pure dilation. A nonzero rotation supplies a twist. For $|u|=1$ it is a rotation or identity. On the round sphere the local length factor is $|u|(1+|z|^2)/(1+|uz|^2)$. It varies over the chart for $|u|\ne1$. A unitary spin rotation would have factor one everywhere.

The [public Loxo-Rel reconstruction](https://github.com/aleksejlazarevic-source/spinor-llg-bench/blob/main/loxo_rel/loxo_rel_benchmark.py) describes its equations as assumptions about an unpublished design. Consider its stated diagonal factors before clipping, with $\sigma$ the logistic function and $d\ge0$,

$$
a_\pm(d)=\sqrt{2\sigma(\mp2\alpha d)}\,e^{\pm i\theta d/2},\qquad
\frac{a_+(d)}{a_-(d)}=e^{(-\alpha+i\theta)d}.
$$

The ratio follows from $\sigma(-x)/\sigma(x)=e^{-x}$. Thus the **projective coordinate** and normalised one-dimensional Green coefficient agree exactly for matched parameters. This equality uses both components. Neither coefficient by itself obeys the geometric rule in general. The common factor relative to the determinant-one lift is $1/\sqrt{\cosh(\alpha d)}$.

The code clamps $2\alpha d$ to $[-30,30]$. Beyond the positive limit the ratio magnitude stays at $e^{-15}$. The attention score sums the two channels and uses a row softmax of magnitudes and a regularised phase. Adding a third key can change the first weight with its distance held fixed. That fails the test for a fixed convolution. The benchmark below tests the bare real projection only.

### Can the other operators commute with that map?

A common planar similarity preserves Euclidean neighbour ranks, and scalar complex multiplication commutes with any fixed complex-linear matrix acting on sites. This permits simultaneous use of a fixed support and a ray multiplier. On the sphere take stereographic coordinates $a,0,4a$. Chord distance squared is $4|z-w|^2/[(1+|z|^2)(1+|w|^2)]$. At $a=1/4$ the first point prefers zero. At $a=1$ it prefers $4a$.

The spherical boundary integral also changes its measure by the local length factor, and solid angle by its square. A common rotation preserves both and rotates the vector result. General loxodromic dilation fails that test.

Even on a line the map $X_i\mapsto u^i X_i$ fails to commute with an edge $i\leftarrow j$ when $u^i\ne u^j$. A translation-invariant convolution on the infinite line does commute with the line Laplacian.

**Stopping tests for the combined operator.** T1 reaches a linear ordinary differential equation and the derivative jump. T2 changes dimension, order of discretisation and the sign of displacement. T3 identifies one projective ratio and rules out the entire nonlinear layer. T4 requires a small resolvent residual, a correct source jump and task-specific advantage over separate decay and phase controls.

## 6. Controlled CPU measurements

All runs used seeds 0 through 7, double precision for the numerical arrays and four threads per configured pool. The device was CPU. The operators use fixed coefficients apart from a scalar readout in the first experiment. Results concern synthetic tasks. The experiments do not measure trained language models, flight data, distributed hardware or energy consumption.

The work unit is one forward application per feature or packet as specified below. Dense contractions count a multiply and accumulation as two FLOPs. The stencil counts every multiply and addition explicitly.

Selection, exponentials, index construction, calibration and diagnostics are outside the contraction budgets. Natural sparse work and equal dense budgets appear separately. Timings measure application with prepared masks and factors.

### 6.1 How soon is a distant label readable?

Use a path of $L+1$ vertices, a cycle of $2L$, a square grid of side $L/2+1$ and a path with a looped local self-attention head. Every diameter is $L$. Source 0 is an endpoint, a designated cycle site or a corner. The receiver is at distance $3L/4$, along the grid diagonal for the square. Reflect missing edges into self loops. The cycle wraps.

Let $d_g=1$ on the lines and 2 on the grid. The stencil has $s=2d_g$ slots, plus one self slot for the attention path. The latter fixes query and key $q_i=(\cos b_i,\sin b_i)$ with $b_i=0.47i+0.3\sin i$, softmaxes $q_i^\top q_j$ over the three slots, and scales the result by two. This is a tied attention sublayer with a static positional stream. It has no feed-forward block or layer normalisation.

Every update computes $aX+b\,\mathrm{gatherSum}(X)+cX_{\rm prev}$ using $N(2s+4)$ FLOPs per scalar feature. Initialise equal slices. For heat, $D=0.4/d_g$ and $c=0$. For the four wave rows $J/\chi=1$, $\Delta t=0.88/\sqrt{d_g}$ and $\eta/\chi$ equals $6$, $2\sqrt{\lambda_2}$, $0.7\sqrt{\lambda_2}$ or zero. Criticality refers to the lowest nonconstant continuous mode.

The classification budget is $L$ steps. An additional heat control removes two operations per vertex and spends the savings on $\lfloor L(2s+4)/(2s+2)\rfloor$ steps. The impulse threshold is $1/(2N)$, half the uniform stationary level on regular graphs. On the attention path it is a size reference. Search up to $2L$, continuing the two slow controls up to $4L^2$ for this diagnostic only.

First positive crossings use the following order in each cell. Heat, large drag, critical, underdamped, free.

| Graph | 16 | 32 | 64 | 128 |
|:--|--:|--:|--:|--:|
| Path | 73,199,13,13,12 | 281,766,27,26,25 | 1101,3002,53,52,52 | 4359,11888,107,105,105 |
| Cycle | 68,184,13,12,12 | 270,736,26,25,25 | 1079,2942,53,52,51 | 4314,11766,106,105,104 |
| Grid | 61,117,14,13,12 | 224,431,27,26,25 | 856,1650,53,52,51 | 3345,6450,107,105,104 |
| Attention | 113,307,17,15,15 | 437,1193,33,32,31 | 1728,4713,66,64,64 | 6882,18770,133,131,130 |

The crossing is deterministic for a given operator. The seeds vary inputs. At the fixed threshold 0.01 within $2L$, heat and large drag miss all 16 configurations, critical misses three grids, and both faster waves reach all 16. These times measure first positive response. They do not measure convergence.

Each packet adds a random sign at the source to independent Gaussian noise of standard deviation 0.08 at every site. Fit one scalar by ridge least squares with penalty $10^{-12}$ on 64 packets and test on 256 fresh packets per seed and configuration. A negative fitted scalar can undo a phase reversal. The raw column uses the sign directly.

The receiver row of the $L$-step operator is its input gradient. Reversibility gives $P^L_{ti}=(\pi_i/\pi_t)P^L_{it}$ and the same identity for polynomials in $P$. This computes all test responses by a matrix product with one row. The oracle also differentiates dense recurrences at $L=16$. SNR is absolute source sensitivity divided by the sample standard deviation of received test noise.

| Method | Test | Raw | SNR | Gradient norm | Impulse norm | Residual at $2L$ | Negative fraction |
|:--|--:|--:|--:|--:|--:|--:|--:|
| Heat | .5007 | .5014 | .00223 | .1964 | .2543 | .1693 | 0 |
| Large drag | .4976 | .4962 | .000008 | .2480 | .3305 | .2423 | 0 |
| Critical | .7037 | .6493 | .6246 | .1421 | .1427 | .0084 | .0234 |
| Underdamped | .7537 | .4659 | .9058 | .3846 | .3411 | .1257 | .3018 |
| Free | .7948 | .3949 | 1.0893 | .9850 | .8607 | .8502 | .4468 |

Entries average equally over graphs, lengths and seeds. Residual is distance from the constant stationary projection of a unit source. Negative fraction counts negative receiver responses from $L+1$ to $2L$. The heat control with extra steps scored .4988. The free wave won after calibration, yet its raw sign failed and it had the largest residual norm.

At diameter 128 the underdamped path scored .7427 with source sensitivity $-0.021156$. The attention path scored .5020 with sensitivity $0.000621$. Its threshold crossing came three steps late. Damping calibrated to the diameter and a readout calibrated to a fixed path do not establish uniform reliability across depths.

### 6.2 Does fixed support protect the predictions?

Each seed draws 128 uniform sites in a unit cube and 48 Gaussian plane normals. Classify the sign of each centred plane field from neighbour values with independent noise of standard deviation .65. Exclude self. Choose the base radius at ordered distance number 896 across directed pairs. With $z=d^2/r^2$ use cost $s^2z$ for spatial scaling or $z/T$ for temperature.

Compare the smallest $k$ costs to cost at most one. Weights are a softmax of negative costs. An empty row abstains for half credit. The gap is for the union combinatorial Laplacian. Each pair of entries below is top seven followed by threshold. Mean directed edges can be fractional across seeds.

| Shift | Accuracy | Gap | Directed edges | Empty rows for threshold |
|:--|--:|--:|--:|--:|
| Scale .1 | .8143 / .5486 | .4774 / 128 | 896 / 16256 | 0 |
| Scale .3 | .8153 / .8288 | .4774 / 52.9272 | 896 / 12966.75 | 0 |
| Base | .8112 / .8053 | .4774 / .0575 | 896 / 896 | .75 |
| Scale 3 | .7334 / .5500 | .4774 / 0 | 896 / 37.25 | 95.125 |
| Scale 10 | .6867 / .5015 | .4774 / 0 | 896 / .75 | 127.25 |
| Temperature .1 | .7283 / .5442 | .4774 / 0 | 896 / 32.25 | 98.625 |
| Temperature .3 | .7822 / .6556 | .4774 / 0 | 896 / 166 | 39.5 |
| Temperature 3 | .8152 / .8743 | .4774 / 4.7628 | 896 / 3669.75 | 0 |
| Temperature 10 | .8153 / .8437 | .4774 / 44.4203 | 896 / 12089.75 | 0 |

The dense matched value contraction costs 1,572,864 FLOPs for each mask. Sparse work is 96 times directed edges. The base masks both use 86,016 FLOPs. Only two of eight base radius graphs are connected. Top seven is connected in all eight yet averages 199.25 one-way edges. Its mean largest probability changes from .1435 to .9688 with dilation. The weighted dynamics can change substantially.

| $k$ | Connected seeds | Gap | Accuracy | Sparse FLOPs |
|:--|--:|--:|--:|--:|
| 3 | 7 | .0447 | .7619 | 36,864 |
| 6 | 8 | .3423 | .8034 | 73,728 |
| 7 | 8 | .4774 | .8112 | 86,016 |
| 12 | 8 | 1.4052 | .8362 | 147,456 |
| 24 | 8 | 5.8468 | .8570 | 294,912 |

These finite samples give a cost curve. A larger neighbourhood improved the base score throughout this sweep. A radius mask also won at some intermediate and high temperatures. Computing all distances and sorting them in this reference implementation remains expensive.

### 6.3 Global consensus and local detail

On a ring, use two independent 16-channel streams. In the first, each channel carries one random sequence-wide sign with amplitude .18 plus unit Gaussian noise per site. The second is white Gaussian noise. Recover both the first sign and the sign of the eight-neighbour mean in the second. Score each site and channel jointly. All methods implement the same local detail head, which scores one by construction.

The first head uses two neighbours, eight neighbours, a factorised mean or a dense uniform attention matrix. The full method executes both matrices densely. Each method also runs its own two dense masks at $64N^2$ FLOPs as a matched reference.

The maximum absolute disagreement with the fast application is $4.45\times10^{-16}$ or less. The two-neighbour method and hybrid each cost $320N$ FLOPs under the contraction convention.

| $N$ | Joint local 2 | Joint local 8 | Joint hybrid and full | Hybrid FLOPs | Full FLOPs |
|:--|--:|--:|--:|--:|--:|
| 128 | .5997 | .6906 | .9766 | 40,960 | 1,048,576 |
| 256 | .5999 | .6899 | 1 | 81,920 | 4,194,304 |
| 512 | .5990 | .6904 | 1 | 163,840 | 16,777,216 |
| 1024 | .6038 | .7008 | 1 | 327,680 | 67,108,864 |
| 2048 | .6017 | .6947 | 1 | 655,360 | 268,435,456 |

Application time below is the mean across eight seeds of the median of seven calls, in microseconds. Each method has warm-up calls and a shuffled position per seed. The runs use SciPy sparse matrices and NumPy products. They include output allocation. They exclude mask and index preparation. Host load and memory traffic can dominate short calls.

| $N$ | Local 2 | Local 8 | Hybrid | Full |
|:--|--:|--:|--:|--:|
| 128 | 19.07 | 23.83 | 20.29 | 23.32 |
| 256 | 29.09 | 39.25 | 32.81 | 45.06 |
| 512 | 49.10 | 69.27 | 57.29 | 165.63 |
| 1024 | 64.11 | 95.00 | 75.32 | 589.71 |
| 2048 | 141.95 | 210.90 | 171.54 | 3901.87 |

The shared mean solves a task designed to admit a rank-one summary. The hybrid took longer than the equal-work local method at every size. In a separate stress test, change the first target to the sign of the antipodal token. Give the full head the matching permutation and retain the other heads. At 2048 the full score is 1, the hybrid .5714. A known permutation could also use a single sparse edge.

### 6.4 Equal work under jitter

The simulator uses eight serial stages and 128 jobs. Service times are $(1,1.4,.8,1.15,1.55,.7,1.2,.9)_i\exp(\sigma Z_{ij}-\sigma^2/2)$ for independent standard normal draws. All schedules use the same 1,024 service events. Times and rates are in simulation units and jobs per unit. There is no added barrier overhead. The two-stage pair uses the first two rows only.

| Jitter | Wave finish | Barrier finish | Mean gain | Wave rate | Barrier rate | First job wave / barrier | Two slots / unlimited pair |
|:--|--:|--:|--:|--:|--:|--:|--:|
| 0 | 205.55 | 206.90 | 1.0066 | .6227 | .6187 | 8.70 / 11.40 | 180.20 / 180.20 |
| .25 | 207.38 | 231.55 | 1.1166 | .6174 | .5530 | 8.40 / 11.93 | 185.48 / 180.84 |
| .75 | 219.47 | 359.09 | 1.6381 | .5855 | .3573 | 8.47 / 16.04 | 216.58 / 181.03 |

Gain averages the paired ratios. At zero jitter serialising jobs costs 1,113.6 units. The diagonal barrier already overlaps work, so replacing it saves only 1.35 units. The measurements do not price contention, network retries or a mandatory collective.

### 6.5 Does the bare complex coefficient help?

Set $h=J=\chi=1$, $k=.37$, $\kappa=.09$, $\Omega=\sqrt{k^2-\kappa^2}=.35888717$ and $\eta=2k\kappa/\Omega=.18557364$. Compute the complex square root from the PDE. On 128 lags the maximum difference between the normalised Green samples and the geometric kernel was $1.11\times10^{-16}$.

Use 512 random signs per seed, each multiplying a signal of amplitude .43 plus independent unit Gaussian noise per lag. The three signal shapes are $e^{-.09j}\cos(.37j)$, a constant, and $\cos(.37j)$. Use unit-norm real filters with 131,072 contraction FLOPs per method and task. Decide by the sign of the dot product. The same noise and signs appear in all paired comparisons.

| Signal | Damped wave | Decay only | Phase only |
|:--|--:|--:|--:|
| Damped packet | .7817 | .6191 | .6384 |
| Constant | .5969 | .9812 | .5117 |
| Sustained tone | .9150 | .5894 | .9995 |

The packet gives the damped filter its own template. Cauchy–Schwarz predicts this advantage for white noise. The other tasks reverse the ranking.

Setting $\theta=0$ gives exponential decay in space. A true heat impulse response is Gaussian in space at fixed positive time. A real exponential can represent a screened static or Laplace-domain inverse. Calling this ablation pure heat propagation would conflate the operators.

### 6.6 Paired evidence and its limits

The unit of inference is the seed. Average over the indicated configurations within each seed, then take paired differences. For each of six contrasts enumerate all $2^8$ sign flips and count absolute means at least as large as observed, allowing $10^{-12}$ tolerance on the sum. Order the six probabilities, multiply by the remaining family size, take running maxima and cap at one.

| Contrast | Mean difference | Two-sided $p$ | Holm |
|:--|--:|--:|--:|
| Underdamped minus heat, all graph and size pairs | .252991 | .0078125 | .046875 |
| Top seven minus threshold, both axes at .1 and 10 | .151647 | .0078125 | .046875 |
| Hybrid minus local 2, all sizes | .394479 | .0078125 | .046875 |
| Finish ratio minus one, jitter .75 | .638143 | .0078125 | .046875 |
| Packet damped minus decay | .162598 | .0078125 | .046875 |
| Packet damped minus phase | .143311 | .0078125 | .046875 |

Every paired difference in this family was positive. With eight seeds the smallest attainable two-sided value is $2/256$. The test is exact under independent sign symmetry of the paired null differences.

The scheduling inequality is deterministic and one-sided by construction, so its sign enumeration adds no evidence beyond the bound. Other tables are descriptive. No correction for an exploratory search outside this family is claimed.

## 7. An inference design with rejection criteria

A candidate implementation keeps the following operations separate. Their distinct state spaces make it possible to test each one before fitting a combined model.

1. **Select.** Retain the top $k$ prefix keys with a fixed tie rule. Measure recall against full retrieval and log the boundary gap. Reject the support if required endpoints disconnect. For reciprocal propagation take the union, symmetrise positive weights and use the symmetric normalised Laplacian. Its spectrum lies in $[0,2]$ by bounding each edge difference squared by twice the sum of squares.

2. **Propagate.** Keep two feature buffers. Choose $\Delta t$ using a certified spectral upper bound. Project out mean momentum. Calibrate damping on the supported diameters and test arrival by the actual readout step. Reject this configuration for a diameter-128 attention path with deadline 128. The test above recorded 131. Check the roots again after quantisation or added delay.

3. **Summarise.** Retain a local head and a separate rank-$r$ global head. For streaming reductions accumulate $V^\top X$ on available keys only. Test the omitted operator on distant copies and require error below the target tolerance. Use explicit retrieval for a missing destination. A running mean cannot provide arbitrary remote tokens.

4. **Filter.** A causal bare ray uses $y_m=x_m+u y_{m-1}$ with complex channels or a real two-coordinate block. For $|u|<1$, truncating after lag $p$ costs at most $\|x\|_\infty |u|^{p+1}/(1-|u|)$. A bilateral sequence needs a backward pass and subtraction of the repeated centre. Reject the filter on a distribution where a control wins.

5. **Schedule.** For key and value tiles keep producer completion, last consumer release and job index. Measure completed jobs and tail latency with that dependency graph. Reject a speed claim that counts a deleted compulsory reduction or a schedule that reads an incomplete tile.

The filter recurrence and the graph wave have different state contracts. Adding a reduction or a learned nonlinear block between wave steps invalidates the isolated energy proof unless the composite map has its own bound. No combined model or end-to-end acceleration is claimed here.

### Scope of the comparison

[Linear-time consensus](https://arxiv.org/abs/1411.4186), [graph oscillators](https://arxiv.org/abs/2202.02296) and [wave equation layers](https://arxiv.org/abs/2510.04304) give related computational constructions. [Sparse plus low-rank attention](https://arxiv.org/abs/2110.15343) and [retention](https://arxiv.org/abs/2307.08621) also precede this analysis. The present tests support no priority claim.

A spectral basis alone cannot identify a fast transform. On a three-site path the normalised Laplacian eigenvectors need not be sign vectors, and no orthogonal three-by-three matrix of equal-magnitude signs exists since any two rows have an odd number of products. Sparse support likewise does not identify a quantiser. Scaling a feature can preserve its neighbours while crossing a fixed rounding threshold.

A multipole expansion transfers only with the specified kernel and separation. An oscillating training trace supplies no spin variable, reciprocal generator or delay equation. Shared vocabulary about neural signals, information, optimisation or hardware throughput supplies no additional operator equality.

## 8. What the verification covers

The dependency-free Lean file uses ordered fields for real algebra, pairs of coordinates for the dispersion and root calculations, and a commutative ring with the exponential addition law for the sampled ray. Its square-root existence hypothesis holds on the reals. The file checks algebraic identities about first derivatives by the coefficient of a first-order increment.

| Declarations in `lean/AvianContinuumLatency.lean` | Scope |
|:--|:--|
| `jetProduct`, `spinTangency`, `preservesConstraint`, `llgTangency` | Product rule coefficient, tangent fields and power balance |
| `verlet`, `energySplit`, `centeredLoss` | Area, modified energy and dissipative decrement |
| `exactTravel`, `arrival` | Translation and first support on an integer chain |
| `dispersion`, `dispersionRoots`, `crossover`, `timeVsLength` | Both directions of the completed square, length threshold and reference-time comparison |
| `cfl`, `rootExists`, `bandIff` | Unit-circle criterion, including existence and both endpoints |
| `rayExp`, `compose`, `green`, `projectiveRatio` | Exponential samples, semigroup, algebraic off-source residual and unit jump, projective cross multiplication |
| `knn`, `homothety`, `metricBreak` | Tie-aware rank adjacency, 3D squared distances and a two-vertex cut |
| `waveBound`, `fixedStep`, `phaseBound` | Diagonal bound, constant-stage recurrence and serial comparison in integer time |

The distributional calculation, bracket argument, graph estimates and delay analysis are outside the Lean proof. Smooth solutions and the prescribed boundaries are assumptions.

`verify_exact_oracle.py` checks rational identities and finite counterexamples, then tests numerical roots, radial cancellation, multipole tails and independent gradients. Finite numerical tests do not prove the continuum statements.

### Reproduction

The package includes `results.json` with 640 routing rows, 480 mask rows, 160 projection rows, 24 scheduling rows and 72 filter rows. It stores all six paired vectors and all 1,120 measured durations in nanoseconds. The reference stack used NumPy 2.5.5, SciPy 1.18.1 and PyTorch 2.15.0 with CUDA hidden. The Lean toolchain is pinned to 4.37.1.

Run from the directory containing this report with `PY` set to the Python interpreter in that environment. The ordinary run prints a digest of sorted compact JSON after clearing only `samples_ns`. Add `--out` to save a replay. The oracle expects the bundled timed results and checks their numerical digest. Time samples vary between runs.

```bash
sha256sum -c SHA256SUMS
for script in run_benchmarks.py verify_exact_oracle.py
do
  "$PY" -I -B "$script"
  "$PY" -I -O -B "$script"
  "$PY" -I -B -W error "$script"
done
(cd lean && lake build && lake env leanchecker --fresh)
```

The numerical digest is `57aa149dd4ea2c8d3dccc355e24525ee74a506f7d39d35b632e5387c071b26e6`. A fresh timing run uses `"$PY" -I -B run_benchmarks.py --time --out replay.json`. Different numerical libraries or processors may change the last bits.

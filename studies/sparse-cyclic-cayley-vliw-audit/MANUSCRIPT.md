# Sparse Cyclic Cayley Lie Closure, VLIW Cut Bounds and Alpha-Perceptron Provenance

**Finding.** One channel shift can generate all rotation planes under brackets while observing only a small fraction in one pass. Exact norm preservation needs another operation. In the tree walk, the reported time excludes even a balanced version of a natural compiler plan. In digit recognition, two modern test counts reproduce, while the archival learning equation differs fundamentally.

## Evidence contract

The three source keys are A, Ji, [arXiv 2601.06793](https://arxiv.org/html/2601.06793v2), 15 February 2026, B, Manokhin, [Alpha comparison](https://hiddensovietai.com/who-invented-alpha-perceptron-vs-lecun), and C, Wetch, kernel account dated 27 December 2026. Public sources include arXiv 2601.06793, JPRS 37,803, LeCun et al. 1989 and 1998, and the public VLIW roofline specification. Inputs stayed read-only. No restricted repository implementation, simulator, submission or certificate code entered these experiments.

Laws 1-4 here mean rechecking source equations at each conflict, testing stronger formulations, using independent mathematical observations, and defaulting to N0 without a priority claim. Law 5 requires a map and a prediction or obstruction. The proofs are general within their hypotheses. The executable checks exhaust stated finite families or supply specific witnesses. The two numerical studies are separate observations. No training claim from A, private schedule, complete bibliography or minimum-overlap proof was replayed. All experiments used only the CPU. The source names A, B and C keep the analysis independent of brand and implementation labels.

## 1. A on its own terms

### From geometric product to arrays

Use $N=hw$ patch positions and $d$ real channels on a fixed grid. In $Cl(d,0)$, $e_i e_j+e_j e_i=2\delta_{ij}$. Grouping diagonal and opposite terms gives

$$
 uv=\langle u,v\rangle+u\wedge v,\qquad
 u\wedge v=\sum_{i<j}(u_i v_j-u_j v_i)e_i e_j .
$$

The scalar is one number. The squared area is $\|u\|^2\|v\|^2-\langle u,v\rangle^2$ by expanding the minors. A nonzero simple bivector carries scale and orientation as well as a plane. The zero blade defines no plane.

A §§3.2-3.4, Eqs. 1-8, proposes

$$
 \partial_t H=\mathcal F(H,C(H)),\quad
 \mathcal F(H,C)=\mathcal P((H\cdot C)\oplus(H\wedge C)),\quad
 L(H)=D_2(D_1(H)),\quad C=L(H)-\lambda H,\quad G=\operatorname{Avg}_{hw}H.
$$

Here $D_i$ are depthwise $3\times3$ filters, $\lambda=0,1$ denotes absolute or differential context. Eq. 4 omits an activation mentioned in the prose. Eq. 7 writes $\partial_t H=P_{\rm loc}(H C_{\rm loc})+\beta P_{\rm glo}(H G)$ with $\beta\in\{0,1\}$ and reuses the local symbol for a Laplacian approximation. Eq. 8 projects concatenated interaction channels. The gFFN-L, G and H choices in §3.7 use respectively $\Delta H,G,\Delta H+\beta G$. Separate projections of two interactions need not equal one interaction of the summed context, even with shared weights after a nonlinear activation.

For $T_s y_i=y_{i+s\bmod d}$, Eqs. 9-11 give, per site,

$$
 D_s=\operatorname{SiLU}(x\odot T_s y),\qquad
 W_s=x\odot T_s y-(T_s x)\odot y,\qquad [xy]_s=D_s\oplus W_s.
$$

Here $\operatorname{SiLU}(z)=z/(1+e^{-z})$. Only the sum **before** activation gives $x^\top T_s y$. That form need not be symmetric or positive. A nonzero shift does not directly include the diagonal $x_i y_i$. A wedge against $y-\lambda x$ is identical to the wedge against $y$ at every offset. The scalar-like branch generally changes. An offset indexes a diagonal in channel coordinates, with no frequency ranking implied.

Eq. 12 is Euler, $H'=H+\Delta t\,\mathcal F$. Eq. 13 specifies

$$
 H'=H+\gamma\odot(\operatorname{SiLU}(H)+\operatorname{Gate}(H,H_{\rm geo})\odot H_{\rm geo}).
$$

Algorithm 1, the local variant, resolves the pre-normalization and bypass. In compact mathematical form,

$$
 Z=\operatorname{LN}(X),\quad x=L_d Z,\quad
 y=\operatorname{SiLU}(\operatorname{BN}(\operatorname{DWConv}(Z)))-\lambda x,\quad
 U=L_p\,\operatorname{cat}_{s\in S}(W_s,D_s),
$$


$$
 a=\sigma(L_g[Z,U]),\qquad
 X'=X+\operatorname{Drop}\{\gamma\odot(\operatorname{SiLU}(Z)+a\odot U)\}.
$$

$L_d,L_p,L_g$ denote learned linear layers allowing biases. Single-stream modes retain just one kind of slice. This is a pre-normalized gated vector residual, with no explicit rotor action. Algorithm 1 gives one depthwise block symbol and subtracts the detail stream. One cannot infer the exact filter stack from Eq. 4 alone.

**Accounting.** A full explicit wedge emits $N\binom d2$ entries with two products and one difference each. Raw rolling emits $Nd|S|$ minors and as many activated products, with one reusable product per pair. Thus $\Theta(Nd|S|)$ for sampling, linear in $N$ at fixed width and shifts. A dense $2|S|d\to d$ projection alone costs $2N|S|d^2$ multiply-accumulates. Detail and gate maps can also cost quadratic width. A full wedge applied as $(xy^\top-yx^\top)z=x(y^\top z)-y(x^\top z)$ takes linear work without emitting entries. The output contract matters.

**PDE limits.** Section 5.2 calls coherence anisotropic diffusion and structural change reaction or vorticity. For a symmetric averaging stencil with nonnegative weights summing to one, $L-I$ kills constants and $\langle H,(L-I)H\rangle=-\frac12\sum w_{ij}\|H_i-H_j\|^2$ on a periodic grid. Learned filters need not satisfy either condition. Taking $L=2I$ already grows constants. Projected products can reverse signs, and $H\wedge\Delta H$ depends on neighbors, unlike a pointwise reaction. Two undilated stride-one $3\times3$ filters reach at most $5\times5$, even with an intervening pointwise activation. Outside global pooling or training-time batch statistics, channel rolls alone do not expand spatial reach. No continuum convergence, isotropy, dissipation or long-context stability follows.

**What was measured in A.** Tables 1-4 report 77.82% and 79.05% on 100-class images at 1.4M and 2.6M parameters, two and five shifts. The corresponding absolute-context scores are 76.41% and 77.63%. Adding the global branch gives 78.22% and 79.57% with increased budgets. The five-shift comparison reports inner 78.17%, wedge 77.76%, both 79.05%. Parameter counts differ for combined versus single branches. The 64-layer 82.46% row is inner only. Training times 79.9 vs 125.0 minutes and separately accelerated 57.64 vs 58.27 do not isolate shift count. The 200-epoch recipe varies path dropping across families. These are useful controls for an ablation, insufficient to establish universal FFN redundancy or an isolated wedge advantage.

### Theorem 1. Circulant-shift span, connectivity and algebra

Let $d\ge2$, $R=\{\min(s\bmod d,-s\bmod d):s\in S\}\setminus\{0\}$, $h=1$ if $d$ is even and $d/2\in R$, otherwise zero. Set $g=\gcd(d,S)$, with $g=d$ for empty shifts. Let $E$ be the undirected nonloop edges of $\operatorname{Cay}(\mathbb Z_d,\pm S)$. For the linear sampling map on $\Lambda^2$, equivalently the linear span of outputs over freely varying pairs,

$$
 r=|E|=d|R|-hd/2,\qquad
 r/\binom d2=(2|R|-h)/(d-1).
$$

The kernel consists of omitted coordinate planes. The Lie algebra generated by the independently accessible planes is

$$
 \bigoplus_{j=1}^g\mathfrak{so}(d/g),\qquad
 \dim=g\binom{d/g}{2}.
$$

It is all of $\mathfrak{so}(d)$ iff $g=1$. The one-pass plane span itself is bracket closed iff each component is a clique, including singletons.

**Proof.** Rows of the sampler are signed coordinate evaluations or zero. Reversals repeat a row up to sign, with an index shift. A non-antipodal distance gives $d$ distinct edges. The antipodal orbit visits each edge twice. Different unoriented distances are disjoint. Substituting basis vectors isolates every surviving coordinate, proving the claims about rank and kernel. For example at $d=128$, $\{1,2\}$ keeps $256/8128=4/127$ and $\{1,2,4,8,16\}$ keeps $640/8128=10/127$. Both generate the full Lie algebra. At $d=12$, $\{2,4\}$ keeps 24 of 66 and closes to 30 in two blocks. Even offsets obstruct mixing only when a common divisor survives. Odd offsets alone on an even ring can make it bipartite yet connected.

Reachable differences are sums of signed shifts, precisely multiples of $g$ by Bézout. Write $F_{ij}=e_i e_j^\top-e_j e_i^\top$. Multiplication of matrix units gives $[F_{ij},F_{jk}]=F_{ik}$ for distinct indices. Shorten simple paths inductively. Conversely block support survives every bracket. A connected nonclique has a shortest path with two successive edges and missing shortcut, proving the closure criterion. In Clifford coordinates the commutator of $e_i e_j$ and $e_j e_k$ is $2e_i e_k$. The **unital associative Clifford subalgebra** generated by the sampled blades has dimension $2^{d-g}$, since products have even parity in each component, every within-component pair follows by multiplying along a path, and pairing indices constructs every such basis monomial. Even complete coverage produces only the even subalgebra, of dimension $2^{d-1}$.

**Scope and nulls.** For fixed $x$ of full coordinate support, $W_{ij}=x_ix_j(y_j/x_j-y_i/x_i)$ has rank $d-g$ as a map in $y$, by incidence and componentwise constants. For support $A$, the rank is $|A|-c(G[A])+|\partial A|$ where $\partial A$ consists of outside neighbors. Interior edges give the same incidence proof and crossing edges each expose one outside coordinate. A single unmasked wedge has matrix rank at most two and obeys the Plücker relations. Masking may destroy simplicity. On a four-cycle $x=e_0+e_3,y=e_1+e_2$ retains only planes 01 and 23, giving rank four. Learned streams need not attain the free-input span. A projection may also mix disconnected components directly.

Circulant **support** permits independent edge values. Tying values per offset yields $B=\sum_s b_s(T_s-T_{-s})$, polynomials in one shift, hence all commute, with zero antipodal term and dimension at most $|R|-h$. A dense learned projection need preserve neither symmetry. For the unsigned regular graph the Fourier eigenvalues are $\sum_{a\in\pm S\setminus\{0\}}\exp(2\pi i ma/d)$ with duplicates removed. A unit ring is connected yet its normalized gap is $1-\cos(2\pi/d)$. Even arbitrary bounded-size cyclic generating sets cannot guarantee uniform expansion. Partition the unit cube in $k$ coordinates into $q^k<d$ boxes. Two of the $d$ phase vectors $(js_i/d\bmod1)_i$ share a box. Their nonzero difference gives normalized eigenvalue at least $1-2\pi^2/q^2$. For fixed $k$, take $q\to\infty$. Powers of two through the top binary digit give logarithmic diameter by binary expansion at logarithmic shift count. Five fixed offsets ending at 16 need at least $\lceil\lfloor d/2\rfloor/16\rceil$ hops to the opposite side. This distinguishes routing reachability from expansion and from a Cayley matrix transform.

### Theorem 2. Drift, finite transport and order

A literal $x+\alpha(x\wedge c)$ has grades 1 and 2. With the orthonormal blade coefficient norm its square is $\|x\|^2+\alpha^2\|x\wedge c\|^2$, but it leaves the vector type. A projection back to vectors can have either radial sign. In our proposed replacement let $B^\top=-B$ be frozen within the step and act on a vector $x$. Then

$$
 \|(I+\alpha B)x\|^2=\|x\|^2+\alpha^2\|Bx\|^2,\qquad
 Q_\alpha=(I-tB)^{-1}(I+tB)\in SO(d),\quad t=\alpha/2 .
$$

**Proof.** The mixed term vanishes by skew symmetry. Strict drift requires $\alpha Bx\ne0$. A nonzero skew circulant kills constants. Even the full $B=xc^\top-cx^\top$ gives $Bx=x(c^\top x)-c\|x\|^2$, zero for parallel inputs. The same norm expansion proves $I\pm tB$ invertible. They are transposes and commute, so $Q_\alpha^\top Q_\alpha=I$ and the determinant ratio is one. Replacing transpose by adjoint yields unitarity for skew-Hermitian generators. Expanding gives $I+\alpha B+\alpha^2B^2/2+O(\alpha^3)$, the [1/1] Padé approximation. In a rotation plane of frequency $\omega$ the exact angle is $2\arctan(t\omega)$, while Euler multiplies squared radius by $(1+\alpha^2\omega^2)^L$ after $L$ fixed steps. Normalized Euler in that plane rotates by $\arctan(\alpha\omega)$, and in several planes it can change relative amplitudes. A state-dependent $Q(x)$ still preserves each length but need not preserve pair distances or invert by recomputation at the endpoint.

For GGR write the full dropped increment as $r$. Conservation requires $2X^\top r+\|r\|^2=0$ at every step. A diagonal gate $D$ even on a skew action has symmetric part $(DB-BD)/2$, generally nonzero. With $U=0$, unit normalization gain, zero bias, no dropping, $X=(1,-1)$ and uniform positive scale, $X^\top\operatorname{SiLU}(Z)>0$. Negative small scale contracts. Pre-normalization conditions the branch and leaves the bypass free. If increments are bounded by $M_l$, length increases by at most $\sum_l M_l$ by triangle inequality. No gate bound proves convergence or controls the full Jacobian over long contexts. Depth is the paper's recurrence variable.

**Comparison with weft-loom #98.** The sphere-map study in that PR §§1-3 identifies the Möbius transport revision. With $tB=[b]_\times$ in dimension three the rotation equals the action of the unit quaternion $(1,b)/\sqrt{1+\|b\|^2}$ by conjugation. Indeed both expand to $x+2(b\times x+b\times(b\times x))/(1+\|b\|^2)$ using $[b]_\times^3=-\|b\|^2[b]_\times$. The two signs give the same rotation under $\operatorname{Spin}(3)\to SO(3)$. In the complex sphere chart this rotation subgroup is $PSU(2)\subset PSL(2,\mathbb C)$. The larger Möbius action preserves sphere membership and angles, with variable chord gain.

Specifically the study's sphere map takes $a=1+\|p\|^2/4$, $C=a^2-\|p\|^2$, $d_x=a^2+\|p\|^2+2a p^\top x$ and $F(x)=(Cx+2(a+p^\top x)p)/d_x$ with $\|p\|\le1$. On the sphere $F=p/a+(C/a^2)(x+p/a)/\|x+p/a\|^2$. Squaring the numerator gives $d_x^2$ and the inversion distance formula gives chord gain $C/\sqrt{d_x d_y}$. The limiting maximum is $(a+\|p\|)/(a-\|p\|)\le9$ near the antipode. For $p=e_1/2$ this maximum is $25/9$. The separately damped **ball** recurrence has a prior common-field bound about 1.74207 on its trap and a two-step witness about 1.948. Neither transfers to GGR. The prior diagonal boost chart composes by multiplying positive scalars, so that lane is Abelian even if accumulated distance differs from direct distance.

**Holonomy control.** With column actions let $A=(01),D=(12)$ in $S_3$. Then $DA(0)=2$, $AD(0)=1$ and $ADA^{-1}D^{-1}=(AD)^2$ has order three. These transpositions have determinant $-1$. Separately set $R=Q_2(F_{01}),S=Q_2(F_{12})$ in $SO(3)$. Direct multiplication gives $RS(x,y,z)=(z,-x,-y)$ and $SR(x,y,z)=(y,z,x)$. The commutator sends $(x,y,z)$ to $(y,-z,-x)$ with this convention, with cube identity. An ordered loop therefore discriminates paths whose unordered records coincide. This reproduces the ordered-fold test in §1 of the sphere-map study, without attributing it to a symmetric average, scalar chart or tied shift family.

### Exact mixer design and solve cost

**Construction.** Attach $w_{is}=x_i y_{i+s}-x_{i+s}y_i$ to $F_{i,i+s}$ and sum. An oriented occurrence costs two products and one subtraction to generate, two products and two accumulations to apply to another vector. Deduplicate opposite edges for the coordinate projection, or count both explicitly as in the directed-sum tests. The latter doubles antipodal weights. Freezing all coefficients from the input makes one implicit midpoint solve

$$
 (I-tB)z=(I+tB)x,\qquad 2(z-x)=\alpha B(z+x).
$$

A sparse generator alone gives no linear-time guarantee for that solve.

1. **One offset.** Traversing $i\mapsto i+s$ splits into $\gcd(d,s)$ cycles of length $d/\gcd(d,s)$. Lengths one and two use identity or the $2\times2$ block with diagonal $(1-u^2)/(1+u^2)$ and off-diagonals $\pm2u/(1+u^2)$, $u=tB_{01}$ in cycle order. For length $m\ge3$ border the final vertex. Write the matrix as $\left(\begin{smallmatrix}T&u\\-u^\top&1\end{smallmatrix}\right)$ where $T$ is open tridiagonal of size $n=m-1$. For RHS $(r,h)$ solve $Ta=r,Tb=u$. Then $z_m=(h+u^\top a)/(1+u^\top b)$ and $z_{\rm rest}=a-bz_m$. Substitution proves the formula. All leading blocks are identity plus skew, hence nonsingular. Also $u^\top b=\|b\|^2$. For preformed coefficients count each field operation once, ignoring unary signs. Elimination costs $3(n-1)$, each solve $2(n-1)+2(n-1)+n$. Exploiting two nonzero border entries costs nine more operations for the quotient and $2n$ for recovery, totaling $15n-2$ after RHS formation. This is one sparse count, independent of interpreter overhead. The exact implementation also supports dense dot evaluation of those border vectors.
2. **Bounded bandwidth.** For an open half-bandwidth $b$, pivot $j$ updates $q_j=\min(b,d-j)$ rows and columns in one-based indexing. A rectangular band loop uses $\sum_j(q_j+2q_j^2)$ operations for factorization, $d+4\sum_j q_j$ per RHS. No pivot exchange is needed over the reals by the same principal-block argument. For cyclic distance at most $b<d/2$, reserve $b$ consecutive vertices, eliminating the nonwrapping interior with $b+1$ RHS solves. The dense border complement costs $O(b^3)$ using only boundary contacts. Thus $O(db^2+b^3)$ work and $O(db)$ storage. A single far offset admits reordering. A small number of arbitrary offsets does not itself bound bandwidth or fill.
3. **Tied circulant.** On Fourier mode $j$, the eigenvalue is $\lambda_j=2i\sum_s b_s\sin(2\pi js/d)$, and the exact multiplier $(1+t\lambda_j)/(1-t\lambda_j)$ has modulus one. Two transforms plus $d$ scalar divisions with preformed factors give $O(d\log d)$ arithmetic with fast transforms. For radix two each transform has $(d/2)\log_2 d$ butterflies. Symbols can be computed by another transform or $O(d|S|)$ direct work. This assumes suitable roots of unity and arithmetic, without any guarantee of exact floating-point evaluation. Variable wedge entries generally violate tying.
4. **Linear-work braid.** Apply the individual cycle maps in a fixed order. The product is exactly orthogonal for frozen generators, costs $O(d|S|)$ field operations and $O(d)$ reusable scratch, and admits streaming or recomputation of weights. It agrees to first order with the single Cayley of the sum. For two factors in written order the second-order difference is $\alpha^2[B_1,B_2]/2$ by multiplication. Even commuting planar factors can have different finite angles from the single solve. Symmetric half-step composition cancels that second-order order defect by pairing opposite order terms. If $x$ is updated while generating weights, distinguish that feedback rule from frozen splitting. Rational bit lengths and parallel depth are separate costs.

**CPU control.** `bench_ring.py` independently eliminates with vertex zero reserved and solves for $z+x$ at $\alpha=1/4$. Deterministic modular inputs, fixed drive for 256 steps, binary64, median process nanoseconds per call across seven batches of 128, generator excluded from solve. `RING_CPU.json` archives the run.

| $d$ | generate ns | solve ns | first infinity residual | relative squared norm defect at 256 | one Euler relative gain |
|---:|---:|---:|---:|---:|---:|
|16|1196|7713|2.50e-16|3.44e-15|0.04064|
|64|4362|32206|2.57e-16|6.44e-15|0.04469|
|256|18261|134124|3.89e-16|2.44e-15|0.04691|
|1024|94679|543444|7.22e-16|5.66e-15|0.04417|

Timings are local samples. Finite defects preclude a bitwise isometry claim. Exact checks use rational elimination, transposed products and independently assembled midpoint residuals.

## 2. C on its own terms

The author reports 256 independent path walks, 147,734 simulated cycles in the baseline and 854 in the result, a ratio $73867/427\approx172.991$. The previous target of 892 differs by 38. The account explicitly withholds how the winner works. Its two first-place claims are dated self-reports. The supplied README distinguishes the slow starting point, an 18,532-cycle variant, the 1,487 threshold and the listed 1,363 run. It warns about changed tests. The supplied scoreboard shell carries no validated trace. Neither correct output nor absolute rank can be inferred from a number alone.

### Theorem 3. Integer issue and top-level hoisting

**Machine contract.** For a conditional comparison use the published descriptions in *Understanding VLIW Machines*, Part 1, slot table and tree walk, and the [independent scheduling account](https://sambhavg.github.io/blog/performance). The example assumes one core, eight words per vector, 1,536 scratch words, next-cycle visibility and simultaneous load, scalar ALU, vector ALU, store, flow capacities $(2,12,6,2,1)$. Arithmetic is word modular where applicable. The height is the maximum edge depth $H=10$ (11 levels), $B=256$, $R=16$ rounds. These assumptions supplement C. A variant with a different checker or instruction set requires a fresh comparison.

A schedule for a fixed instruction DAG assigns nonnegative integer times $\tau_i$ satisfying $\tau_j\ge\tau_i+\ell_{ij}$ for each dependence, resource counts at every tick at most $c_u$, and legal scratch lifetimes. For unit issue demands and one-tick completion,

$$
 T\ \ge\ \max\left(L_{\rm path},\max_u\left\lceil n_u/c_u\right\rceil\right).
$$

Sum each slot constraint over ticks and telescope along paths to prove it. Ignoring dependencies and storage, independently filling each resource's slots attains the resource maximum. A two-node dependent chain on different engines already separates that optimum from an actual schedule. For an ideal recurring task needing issue rate $p$ per tick with same-lane interval $\ell$, $p\ell$ independent lanes are necessary to sustain the rate by counting a length-$\ell$ window. Round-robin attains this special single-stage bound. Software pipelining overlaps loads, arithmetic and writes from different groups on a real DAG. It cannot advance an unknown next address without extra work or speculation.

**Traversal and count conventions.** For a perfect tree every walker starts at root. At depth $j$, write index $2^j-1+o$. Taking bit $b$ from the mixed value gives next offset $2o+b$, equivalently heap child $2i+1+b$. At leaves reset statically. This removes control divergence because depth is round-determined. Only final values are written in this contract. The arithmetic path can use one bit extraction and one multiply-add per live transition. Keeping the past branch bits also gives the selectors for a balanced mux tree.

For arbitrary integer $R,B,V\ge1$, $H\ge0$, $0\le k\le H+1$, set

$$
 D=H+1,\quad G=\lceil B/V\rceil,\quad P=2^k-1,\quad
 n_j=\lfloor R/D\rfloor+\mathbf1_{j<R\bmod D},\quad
 C=R-k\lfloor R/D\rfloor-\min(k,R\bmod D),\quad
 U=R-1-\lfloor(R-1)/D\rfloor .
$$

Every complete lap visits each depth once and a tail visits its prefix. Thus $C$ is cold rounds per path and $U$ counts nonleaf transitions before the last output. In one full lap $C=D-k$. For padding assume masked or padded contiguous I/O and full vector arithmetic, with scalar gathers for valid lanes only. Width changes are hypothetical profiles at fixed slot counts.

**Specified template.** Each top node is loaded once as a scalar and broadcast once. A hit at depth $j$ uses $2^j-1$ vector selects in the flow pipe per group because every internal mux consumes two children. Root use is free after broadcast. Every cold lookup uses a scalar address add and a scalar load. Keep value vectors live from one contiguous input load to one final store per group. Charge no spills, constants, pointer setup, extra masks or startup. Each mix uses three obligatory vector multiply-adds and ten lane-wise operations movable between vector and scalar pipes. This is an explicit test budget. For instance three stages of the form $(v+c)+(v\ll s)$ reduce to $(1+2^s)v+c$ in the word ring, three other three-operation stages plus one node combination give ten. It imposes no lower bound of thirteen on alternative expressions. For $x$ whole lane-wise instructions moved to scalar slots,

$$
 A=BC,\quad F=P+G(3R+U),\quad M=G(10R+U),\quad
 (n_L,n_A,n_V,n_S,n_F)=
 (G+P+BC,\ A+Vx,\ F+M-x,\ G,\ G\sum_{j<k} n_j(2^j-1)).
$$

Here $F$ without subscript counts fixed vector instructions. This complete ledger is exact for the template. A competing preload with contiguous vector loads may change $P$ in the load column. Requiring final indices changes transition and store costs. No implicit gather or free lane selection is assumed.

**Integer optimum.** The exact resource relaxation at $k$ is the maximum of five ceiling quotients evaluated at

$$
 x_k=\operatorname{clip}_{[0,M]}
 \left\lfloor\frac{12(F+M)-6A}{12+6V}\right\rfloor .
$$

The two unrounded compute times intersect at the displayed fraction. Below zero the scalar pipe already dominates, above $M$ the vector pipe dominates through the interval. In the interior take $T$ the ceiling of the common time. The vector constraint requires integer $x\ge F+M-6T$, which the floor of the intersection still satisfies. Rounding down also preserves scalar feasibility. Equivalently a horizon $T$ needs $12T\ge A$, $6T\ge F$ and $\lfloor(12T-A)/V\rfloor+6T-F\ge M$. This supplies an independent integer oracle. With two ALU tiers the same feasibility condition generalizes by replacing 12 and 6 by their respective slot counts. Denote the resulting maximum by $T_k$. Then

$$
 k^*=\min\operatorname*{argmin}_{0\le k\le D,\ V(2^k-1)\le W} T_k .
$$

Here $W$ is the scratch budget available to broadcasts after reservations, or unlimited in the unconstrained relaxation. Scanning the finite list resolves all ties. Adding level $k$ changes loads by $2^k-Bn_k$, fixed vector work by $2^k$, addresses by $-Bn_k$ and flow by $Gn_k(2^k-1)$. The exact positive-load-saving threshold $Bn_k>2^k$ is insufficient for throughput. With 1,536 total words even the table alone excludes $k\ge8$ for width eight.

|$k$|$C$|$x_k$|loads|ALU|VALU|stores|selects|cycles per engine in same order|$T_k$|
|---:|---:|---:|---:|---:|---:|---:|---:|---|---:|
|0|16|1100|4128|12896|6452|32|0|2064,1075,1076,16,0|2064|
|1|14|1152|3617|12800|6401|32|0|1809,1067,1067,16,0|1809|
|2|12|1203|3107|12696|6352|32|64|1554,1058,1059,16,64|1554|
|3|10|1255|2599|12600|6304|32|256|1300,1050,1051,16,256|1300|
|4|8|1308|2095|12512|6259|32|704|1048,1043,1044,16,704|**1048**|
|5|6|1363|1599|12440|6220|32|1664|800,1037,1037,16,1664|1664|
|6|5|1395|1375|12440|6220|32|2656|688,1037,1037,16,2656|2656|

Flow is nondecreasing, so no deeper row wins. The unconstrained optimum $k^*=4$ needs at least 120 words just for the table. This result survives any table-only cap allowing those 120 words. Live temporaries could make even this plan infeasible.

**Test the restriction.** Permit the fifth level to be resident but use it for only $m$ of its 64 group visits. Pay all 16 extra preloads and broadcasts. Each converted visit removes eight addresses and loads, adds 15 selects. In this range the two compute pipes balance in the interior. The optimum becomes

$$
 \min_{0\le m\le64}\max\left(\left\lceil(2111-8m)/2\right\rceil,\ 704+15m,\
 \left\lceil(62712-8m)/60\right\rceil\right)=1043 .
$$

The pooled numerator is $8(7583)+2048-8m$. At $m=17,\dots,22$ all cuts are at most 1043. Below 17 compute exceeds 1043 and above 22 flow exceeds it. Reaching 1042 would require $m\ge24$ on compute alone. Exhausting all 5,569 scalar allocations at every $m$ checks the result. This scan covers the fifth-level restriction family; the 13-operation mix bound (53,248 > 51,240) and the pooled compute bound (at least 1,037 > 854) are policy-independent across the template family.

**What 854 identifies.** At 854 the ceilings permit only 1,708 loads, 10,248 ALU, 5,124 VALU, 1,708 stores and 854 flow slots. Even with free setup at most six whole cold rounds of 256 scalar loads fit. With $k=4$ the load budget fails, with $k=5$ flow fails. Even the 13-operation mix alone would cost $13\cdot4096=53248$ scalar equivalents against $854\cdot60=51240$ available in the two arithmetic pipes. At least 2,008 equivalents must disappear or move elsewhere, before addressing. Its isolated bound is 888 ticks. A valid 854 under this machine contract requires some departure from the assumptions. The 194- and 189-cycle deficits relative to the two plans exclude those plans. Quoting a percent of the unknown winning roofline would require the actual mix, legality rules and dependence evidence.

**Search narrative.** C describes an evolving harness, personnel roles, delayed opinions, fresh independent starts, adversarial review, saved heuristics and pruning stale instructions while retaining observations. A change can reverse value as the bottleneck moves, as the $k=4\to5$ row illustrates. This motivates retesting under changed conditions. Persona selection, assistant-axis and simulator analogies, a hinge analogy, persistence rules and the hiring anecdote carry no issue counts. A causal test would randomize equal-budget searches against a fixed harness with the same immutable checker, deduplicate solutions, report validated minima and failure rates across runs, and audit altered tests. No such experiment is supplied.

## 3. B on its own terms

### Archival operator before retrospective comparison

B's headline attaches a 2,000-unit random feature fit to a 1962 machine. Its own first section distinguishes a physical feedback system from the modern evaluation. The distinction is essential.

* [Ivakhnenko, 1963, systems with positive feedback](https://djvu.online/file/CypZp2DLYTYui), discussion of Alpha around pp. 208-211 and Fig. 44, explicitly contrasts random wiring with complete connectivity. It describes $24\times24=576$ photoresistors, horizontal and vertical projections and sixteen engineered features including peak locations and symmetry. It names the Institute of Electrical Engineering of the Ukrainian academy. This challenges the unqualified 7×7, Institute of Cybernetics and random-bank claims. It does not exclude a separate variant. A [later Ukrainian historical account](https://uacademic.info/download/file/0407U004212/dis.doc#page=106) supports a 1962 system. Neither a precise first-build date nor the three-person cabinet attribution follows from the translation.
* [JPRS 37,803](https://gwern.net/doc/ai/1966-ivakhnenko.pdf#page=181), *Cybernetic Predicting Devices*, translates the 1965 Kyiv volume of Ivakhnenko and Lapa. Its cover confirms 23 September 1966 and a listed price of six dollars. The procurement page supports public distribution, without proving any particular readership. Printed pp. 151-153 distinguish earlier perceptron discussion from Alpha. Page 252, references 19 and 21, connects Voronova to a 1964 Alpha paper and points to the 1963 monograph. Coauthorship and construction roles are different evidence.
* Printed pp. 172-176, Fig. 58 and the equation inspected on scan page 181, describe attributes $v$, group poles $a_j$, scalar-product scores and maximum selection. With $m$ activations of the updated group and $k_0=1$, the encouragement law is

$$
 j^*\in\arg\max_j a_j^\top v,\quad
 a_{m+1}=\frac{\sum_{r=0}^{m-1}k_r v_{m-r}}{\sum_{r=0}^{m-1}k_r}.
$$

  The winning group is relearned in the self-learning example. Forgetting the past gives the latest exemplar. Equal weights give the centroid. Another law is $a_{m+1}=a_m+\delta(v_m-a_m)$, with relay increments also discussed. Thus online averaging is a documented option. Maximum dot product equals nearest squared distance for equal-norm poles, since the latter also adds $\|a_j\|^2$. For equal-length bipolar strings the score is length minus twice Hamming distance. The regression discussion beginning on p. 176 does not assign a ridge inverse to the comparator. No 2,000 Gaussian units, penalty ten or rectified hidden layer is established there.

**Separation by example.** For two scalar observations 1 and 2 assigned to the same group, equal-weight averaging gives $3/2$, latest-only gives 2 and ridge with targets one and penalty ten gives $3/15=1/5$. Even the decision can change. With one observation 1 for class A and two observations 2 for B, centroids favor B at positive input. To see a strict reversal instead give A three observations 1 and B one observation 2. Centroids still favor B but ridge scores are 3/13 and 1/7. The common operation is comparison by linear scores after feature extraction. Training and inputs differ.

### Modern benchmark and independent replay

For rows of normalized flattened pixels form $H=\phi(XA+\mathbf1 b^\top)$ with 784 inputs, 2,000 columns, Gaussian weights scaled by $1/28$, bias standard deviation $1/4$, and $\phi$ either strict positive indicator or positive part. Fit one-hot targets by ridge with $\lambda=10$ and decide by maximum score. The random matrix is frozen. No hidden gradients, convolution or iterative readout training are needed.

`audit_digits.py` is a fresh CPU calculation on the [standard compressed IDX files](https://storage.googleapis.com/cvdf-datasets/mnist/train-images-idx3-ubyte.gz), using the four names and full SHA-256 values in `DIGITS_CPU.json`. It checks headers, divides intensities by 255, draws a single shared PCG64 stream at seed 42 in single precision, tests both single and promoted weight scaling, and adds the penalty to the Gram diagonal. It uses the first 60,000 training and separate 10,000 test images in original order. The readout has no extra intercept for the hidden branches. One numerical library thread was used.

| fit | B correct per 10,000 | local correct | status |
|---|---:|---:|---|
|linear|8604|8542 without intercept, 8609 with penalized constant|B's supplied loop omits the linear fit. Both controls use penalty ten|
|step|9370|9370 in both precision paths|count reproduced|
|positive part|9566|9566 in both precision paths|count reproduced|

The reported 17.8 and 23.0 seconds lack a matched timing contract. A count match does not establish identical per-image predictions. The 1,568,000 random weights, 2,000 random biases and 20,000 fitted outputs cost storage and compute even though most weights are frozen. A dense primal fit costs $O(np^2+p^3+npq)$ after feature construction for $n$ examples, $p$ features, $q$ outputs. Streaming sufficient statistics reduces design storage. This is a useful baseline for vector data, including tabular tasks, with direct accuracy evidence here only for these digit inputs. No multiple-seed or tabular superiority claim.

### Theorem 4. Readout identity and symmetry separation

For any real $H\in\mathbb R^{n\times p},Y\in\mathbb R^{n\times q}$ and $\lambda>0$, the unique minimizer of $\|HW-Y\|_F^2+\lambda\|W\|_F^2$ is

$$
 W=(H^\top H+\lambda I)^{-1}H^\top Y
 =H^\top(HH^\top+\lambda I)^{-1}Y .
$$

**Proof.** The first variation vanishes iff $H^\top(Y-HW)=\lambda W$. The Hessian quadratic form on any nonzero perturbation is twice the sum of its squared image and its positive penalty. Thus the normal matrix is invertible and the critical point uniquely minimizes. Move $H^\top$ across the equal product $(H^\top H+\lambda I)H^\top=H^\top(HH^\top+\lambda I)$ to get the dual form. With $K=HH^\top$, the fitted-value map $P_\lambda=K(K+\lambda I)^{-1}$ has eigenvalues $\sigma^2/(\sigma^2+\lambda)$ at singular values $\sigma$. For nonzero design it is symmetric and **not idempotent**. True orthogonal projection occurs in the augmented design $[H;\sqrt\lambda I]$ on $[Y;0]$, or in the zero-penalty limit using a pseudoinverse.

For a memory storing row keys $H$ and values $Y$, the exact transfer is $W_{\rm mem}=W$, read at $h$ as $h^\top H^\top(K+\lambda I)^{-1}Y$. Rank is at most $\min(\operatorname{rank}H,\operatorname{rank}Y)$, which need not be small. Summing $h_i y_i^\top$ alone drops the inverse. A truncated memory agrees only if the discarded solution has zero effect on all queried directions. For a new pair $(h,y)$ let $C=(H^\top H+\lambda I)^{-1}$. Then

$$
 W'=W+Ch(y^\top-h^\top W)/(1+h^\top Ch).
$$

Multiplying by $C^{-1}+hh^\top$ recovers the updated normal RHS, proving the online identity. This correction uses global covariance, unlike a per-group centroid.

Let $T$ translate a finite periodic signal, $(Tx)_i=x_{i-1}$. A shared filter $(Kx)_i=\sum_j k_jx_{i-j}$ satisfies $KT=TK$ by substitution, and a shared pointwise nonlinearity commutes as well. Conversely a linear endomorphism commuting with $T$ has column $i$ equal to $T^i$ of its first column, hence is circular convolution. Summing output positions gives invariance. Padding boundaries, downsampling outside the stride subgroup and untied readouts can destroy these guarantees. Backpropagation is a derivative algorithm. Sharing is the structural hypothesis.

For the frozen bank $h(x)=((x_0-x_2)_+,(2x_0+x_1)_+)$, $h(e_0)=(1,2)$ and $h(Te_0)=(0,1)$. Neither their sums nor squared lengths agree. No orthogonal feature permutation or action intertwines this pair. Training on $e_0$ alone with unit target gives weights $(1,2)^\top/15$, producing $1/3$ and $2/15$. This also rules out guaranteed invariant ridge prediction. For a step bank a single detector $\mathbf1_{x_0>0}$ separates the same inputs. The witness refutes an architectural guarantee. A deliberately orbit-complete bank with tied pooling can restore invariance. With an isotropic random bank, distributional symmetry of the kernel under simultaneous input permutations does not imply invariance of each finite realization.

### Lineage and score audit

| comparison | surviving relationship | limit |
|---|---|---|
|[Mark I record](https://www.si.edu/object/electronic-neural-network-mark-i-perceptron%3Anmah_334414) and [Rosenblatt, 1962](https://gwern.net/doc/ai/nn/1962-rosenblatt-principlesofneurodynamics.pdf#page=296), Figs. 35-37|The 1958-era program and later monograph include fixed sensory-to-association connections and adjustable responses. The Mark I account gives 512 A-units and eight binary responses, with multiple training protocols.|A representative binary mistake correction is $w\gets w+\eta yh$ when $yw^\top h\le0$. A squared-error delta update instead uses $\eta(y-w^\top h)h$. At margin two the first stops while the second can change. Neither equals one batch ridge solve. A converged regularized least-squares iteration can target that same optimum.|
|Ivakhnenko-Lapa prediction work and [polynomial networks, 1971](https://www.gmdh.net/articles/history/polynomial.pdf)|The 1965 volume is a precursor. See also the [historical survey](https://faculty.sites.iastate.edu/tesfatsi/archive/tesfatsi/DeepLearningInNeuralNetworksOverview.JSchmidhuber2015.pdf#page=6). A typical GMDH node fits $1,u,v,uv,u^2,v^2$ by regression.|Selection by external error and recombination change the design matrix. Two layers can produce degree four by squaring a square. One fixed quadratic stage cannot do this on all real inputs. Keep the 1965 lineage distinct from the named late-1960s method and its 1971 exposition.|
|[Huang et al., 2006](https://web.njit.edu/~usman/courses/cs675/ELM-NC-2006.pdf)|Random hidden layer and pseudoinverse output are the closest training analogue.|The unregularized minimum-norm fit is $H^\dagger Y$. With identical features and penalty a ridge variant coincides exactly. The scalar design $H=Y=[1]$ gives 1 versus $1/11$.|
|[Rahimi and Recht, 2007](https://pages.cs.wisc.edu/~brecht/papers/07.rah.rec.nips.pdf)|Frozen randomized embedding followed by linear learning.|Uniform phase averaging of $2\cos(\omega^\top x+b)\cos(\omega^\top y+b)$ gives $\cos(\omega^\top(x-y))$. A spectral draw targets a chosen stationary kernel. The portal's biased rectifiers have input-dependent diagonal second moment. Stationarity in feature space and spatial image equivariance are different symmetries.|
|[Fukushima, 1980](https://pubmed.ncbi.nlm.nih.gov/7370364/)|Self-organized S/C hierarchy targeting displacement tolerance.|The portal's 1980/1986 grouping and 98.6% on a separate Japanese set lack a precise test protocol here. No matched MNIST result follows.|
|[LeCun et al., 1989](https://henriquetmaia.github.io/pdf/papers/lecun1989.pdf#page=7)|Shared local detectors trained through backpropagation. The article gives 102 test mistakes, 5.0% error, on normalized 16×16 postal digits.|95.0% is a rounded complement on a different corpus. Relative difficulty cannot be read off two accuracies.|
|[LeCun et al., 1998](https://gwern.net/doc/ai/nn/cnn/1998-lecun.pdf#page=13), pp. 2289-2292|Regular test errors are 12% linear with bias, 4.7% with 300 hidden units, 1.7% for the early convolutional design, and about 0.8% for the later convolutional design.|The summary appears in **Fig. 9**. The portal gives Table IX. The early design uses 16×16 downsampling centered in a 28×28 layer. Its 98.3% is a later comparison. Reference 35 points to conference work in 1989 published in 1990. The 27-year calendar subtraction does not date an MNIST experiment.|

The two replicated scores beat 88.0% by 5.70 and 7.66 percentage points, differ from 95.3% by −1.60 and +0.36 points, and trail 98.3% by 4.60 and 2.64 points. Common test-set name alone does not match training, input resolution, tuning budget or parameter count. Without paired errors and repeated seeds the 36-image difference supports no significance or priority inference.

### Bibliometric ledger

B reports author ID A5001226970, 389,053 incoming citations, 525 works, 4,808 verbatim references over 151 works and 15,617 graph edges. With within-source uniqueness and a common unit, union 16,076 implies intersection 4,349, with 459 and 11,268 unique to the respective channels. This is possible arithmetic. Bibliography occurrences, merged edges and incoming counts are distinct quantities.

* $39/16076=0.2426\%$ rounded, $18/4808=0.3744\%$ rounded, and $(39-20)/16076=0.1182\%$ rounded. Removing the 20 from the denominator too gives $19/16056$, a different estimand. The claimed Vapnik/Chervonenkis split, 48-plus later mentions across 34 papers, comparison rates 0.10% and 0.08%, and resulting ranking need the same dated coverage and coding rules.
* Direct inspection of the [1998 bibliography](https://gwern.net/doc/ai/nn/cnn/1998-lecun.pdf#page=44) confirms Tsypkin 1971 and 1973 as **[10] and [11]**. Items [93] and [94] concern object localization and postal addresses. The credit is real and B's pointers are wrong. The Kolmogorov 1965 attribution in a 1992 work, Nadaraya 1964 at [17] in a 2012 work and Polyak attribution remain unresolved without uniquely identified source records.
* No edge dump, matching decisions or exclusions accompany the source collection. The linked appendix was inaccessible during this check. Thus neither the four zeroes for Ivakhnenko, Galushkin, Muchnik and Bongard nor completeness across all works is established. The attached historical labels, particularly a 1974 multilayer method and a 1966 patch-and-pooling priority claim, need separate primary pages. A negative bibliographic search cannot certify absence of influence or establish appropriation.
* A replay needs snapshot dates, work IDs and versions, original indexed references, normalization of initials, transliterations and translations, stable citing-cited keys with multiplicity rules, pre-1991 publication and affiliation criteria, review of ambiguous matches, and a manual sample of excluded references. Recompute both source-specific and merged counts, preserving disagreements. This is an audit design, with no invented missing rows.

## 4. Recursive why-peel and transfer decisions

### Mismatch and why-peel tests

Read each row left to right. Start with the surprising claim, assume a working solution, then ask why the current path fails and what survives inversion. T1 varies parameters and checks implementation. T2 changes representation. T3 tests a dual, quotient or reverse path and identifies any structural obstruction. T4 gives the stopping certificate and explicitly leaves unproved frontiers open. A working transformation changes scope only where stated.

|surprise and future-back test|T1 · why this observation?|T2 · why this representation?|T3 · what survives inversion?|T4 · certificate and open boundary|
|---|---|---|---|---|
|A works with few shifts. Suppose all planes are reachable.|Two or five offsets sample few diagonals. Full shifts are the control.|Plane coordinates omit shortcuts. Repeated interactions can follow paths.|Relabeling vertices preserves component sizes. Tying coefficients instead kills brackets.|Theorem 1 gives exact missing dimensions. Learned controllability remains open.|
|A looks rotational. Suppose a deep stack stays on the sphere.|A small gate can hide second-order error. Reverse a step.|A projected vector residual need not be tangent. Even skew Euler forward then backward gives $I-\alpha^2B^2$.|Cayley reverses with frozen field. Paired chord distortion persists for Möbius maps.|Theorem 2 and the antipodal gain distinguish length, direction and pair stability. Feedback stability needs separate tests.|
|A generator is cheap. Suppose a complete fast implicit step exists.|Vary maximum offset at fixed count.|Permute one offset into cycles, then untie weights to break Fourier diagonalization.|A product restores linear work but order reversal changes its second-order term.|Border elimination and the $SO(3)$ loop certify the trade. General sparse solve complexity remains open here.|
|C reports 854. Suppose the only improvement was packing.|Count 4,096 visits and vary lane width and residency.|Replace individual loads by a mux and predication. Increasing $k$ eventually saturates flow.|Dual resource budgets exclude the whole template even with fractional scheduling relaxed to the available capacity.|Integer scan and partial-policy cuts reject that explanation. Winning instruction mix and makespan remain undisclosed.|
|C credits an evolving search. Suppose that improvement transfers.|Hold tests, budget, starts and score rules fixed.|Separate proposal distribution from the execution DAG.|A fixed legal DAG has identical cuts under any persona.|No causal estimate without randomized comparisons. Retain reproducible measurements when deleting stale advice.|
|B reproduces a high score. Suppose that identifies the historical learner.|Change precision, bias and feature activation independently.|Move from score equality to full learning operators and inspect the archive.|Unequal class counts reverse prototype and ridge rankings. A dual ridge computation retains the same function.|JPRS p. 174 and Theorem 4 settle the operator distinction. Cabinet variants and influence remain open.|
|B reports no citations to specific pioneers. Suppose the zeroes are complete.|Check named references against printed numbers.|Normalize work variants and graph units before counting.|A changed index can leave attribution intact. Missing records can erase a positive.|The Tsypkin cross-check corrects a concrete error. A corpus-wide zero needs the missing ledger.|

The three expectation mismatches reduce to equations. **Reach** uses $\dim\operatorname{Lie}(E)$ versus $|E|$. **Capacity** uses $53248>60\cdot854$. **Learning** uses group means versus $(H^\top H+\lambda I)^{-1}H^\top Y$. None can be repaired by rescaling the headline alone. Stronger nearby forms are ordered plane generation, a different arithmetic DAG, and a modern fixed-feature baseline. No universal negative beyond the specified hypotheses is claimed.

### Law-5 convergence and obstruction ledger

|source object → target object|map and falsifiable prediction|null or obstruction|verdict|
|---|---|---|---|
|offsets → cayley-fabric / weft-loom routing|vertex $i$ maps to rank $i$, forward and reverse offsets to legal links. Reachable ranks number $d/g$|preserve degree but change gcd. Connectivity alone gives no congestion or spectral guarantee|exact support transfer|
|independent skew planes → sphere-map study / SphereMap|use $tB=[b]_\times$ in triples or a higher-dimensional orthogonal action. Backtracking a frozen step returns the input|same-axis tie commutes, general sphere boost distorts chords, projected GGR lacks skew|exact after explicit replacement|
|sampled wedges → SiliKernels / HoloEmit|index edge endpoints in registers, form two products and one difference, stream cycle solves|compare to materialized rolls at identical width, same precision and same projection. Spills can erase savings|exact algebra, performance unmeasured|
|top tree → speculative-decode DAWG|cache a set $P$ of unique states and outgoing transitions. Saved scalar fetches equal covered visits less fill fetches for a one-word, no-eviction contract|merges change level counts, speculative rejection changes visits, fanout changes select costs|conditional accounting transfer|
|independent tree paths → collective schedule|time-expanded edges are tasks, link slots are capacities. Link volume divided by bandwidth and dependency path are lower bounds|ordered noncommuting payloads prohibit reordering inside a path. Link conflicts and buffers prevent equality|exact lower bound, no cycle equivalence|
|modern B → ridge memory|identify feature rows with keys and targets with values. Primal and dual outputs agree|discarding covariance or truncating active modes changes queries|exact under matched regularization|
|historical Alpha → modern B|both score against feature vectors|the class-count reversal breaks update equivalence|common scoring primitive only|
|C narrative → execution speed or historical influence|no measured intertwiner|same program, different description leaves cycles unchanged|unsupported|

**Residency calculation.** Section 2 of the sphere-map study uses aligned simultaneous extents plus a maximum over mutually exclusive phases. With $A(n)=16\lceil n/16\rceil$, persistent bytes $P_0$, phase sizes $L_i$ and permanent table of $s$ bytes, require

$$
 P_0+A(s)+\max_i L_i\le S .
$$

For a table confined to one phase add $A(s)$ only there. Count duplicate staging buffers, indices, edge weights, masks and alignment. On the prior 99,840-byte safe envelope, a persistent 15-node table of eight 32-bit copies consumes 480 bytes. A hypothetical peak of 99,376 then exceeds the limit by 16, even though one 60-byte scalar table rounds to only 64 and fits. This is a sensitivity calculation in the earlier envelope, distinct from the 1,536-word simulator. Likewise its cache condition $W+2A_8+KJ\le C_{L2}$ needs the added live bytes. Capacity grants permission for residence, never a hit rate. The prior study's matched hit counts and spill checks must accompany any speed comparison.

**Braiding test.** Freeze offsets and edge weights per block, topologically order cycle passes and retain a reference path per query. A compiler may interleave independent right-hand sides across cycles, stage hot routing transitions and accumulate ridge sufficient statistics. It must keep noncommuting transport order. Replacing ordered state by the pooled Gram statistic loses the transposition witness because row permutation preserves both $H^\top H$ and $H^\top Y$ under paired permutation. Use separate ordered and statistical lanes. With identical targets, compare each addition alone, every pair and the combined plan against an unfused baseline. Track exact small-input output, residuals, paired prediction disagreements, live bytes, stalls and elapsed time. Reject any wrong transition or order collision, a capacity breach or a gain disappearing under matched full costs. This is an experiment proposal.

### Ranked next strikes

1. **Moissanite-Labs/weft-loom.** Add an optional frozen-field cycle mixer next to the sphere-map rotation and ordered graph lane. Sweep connected, disconnected, tied and permuted offsets. Require rational midpoint equality per factor, inverse in reverse order, $S_3/SO(3)$ discrimination and matched directional retrieval. Reject norm-only success.
2. **Moissanite-Labs/kernels.** Generate direct endpoint loads, fused minors and one-cycle elimination in SiliKernels / HoloEmit. Separately compare a materialized implementation, split cycles and a true sum solve. Charge the projection and border work. Reject spills, numerical failures or lack of end-to-end improvement. The split-vs-sum accuracy budget must be specified before promotion.
3. **Both projects.** Collect visit counts on held-out DAWG batches and link contention on collective traces. Stage hot states by measured net fetch savings under the aligned peak, vary batch interleaving, and retain exact path order and acceptance. Compare against no cache and uniform prefixes. Keep the measured fastest correct frontier, with a separate ridge memory control.
4. **Minimum-overlap study.** The minimum-overlap README reports $0.380627425<\mu<0.3808585738345707361812673$ and a peak $10919977028984812147789295189227209/28672000000000000000000000000000000$. The upper decimal exceeds that fraction by $836372791/28672000000000000000000000000000000$. This checks rounding only. Start from [White's formulation](https://arxiv.org/abs/2201.05704) and independently licensed or authorized witness data. For a compact step density and its interval-supported complement, each cell-pair overlap under displacement is a positive part of a minimum of right endpoints minus a maximum of left endpoints. It is affine between endpoint-difference knots. Sum and check all knots and support extremes exactly after checking mass, range and the discrete-to-continuum bridge. Reconcile the claimed 14,337 cells and 86,017 knots. Separately prove full mean coverage, directed lower-certificate inequalities and tail bounds. Reject any uncovered interval. The numerical gap reduction of 21.8% needs earlier endpoints. No bound or priority is certified by this pack.

## 5. Reproduction and limits

`verify_lpi440_operators.py` counts 984 finite cases in eight groups. Graph cases cover every canonical distance subset for $2\le d\le9$, adding loops, repetitions and inverses, with elimination versus signed matrix-unit brackets. Dynamics covers three generator styles and three steps through width nine. Cycles cover every offset for $2\le d\le11$ and a split witness. Order covers two loops and a tied control. Scheduling checks 552 rows against a separate round ledger, plus 65 mixed plans with exhaustive allocation. Memory checks 50 small fits and symmetry covers 125 three-coordinate inputs over a five-value alphabet. Auxiliary identities are guards, not separately counted cases.

`mutate_lpi440_operators.py` changes one expression in memory per trial, runs every group and requires the exact named failure with all other baseline results unchanged. An exception, ambiguous edit, survivor or extra failure invalidates the run. During development an apparent rounding mutant proved equivalent because vector capacity is integral. The proof removed the redundant branch. Independent cyclic coefficient formation, the closed-form one-row readout and separate mixed-policy arithmetic prevent helper errors from masquerading as group-local detections.

`run_r4.py` checks isolated normal, optimized and warnings-as-errors runs against fixed output bytes, empty successful stderr, eleven invalid job forms per program per mode, syntax guards and cache absence. `--write` builds `R4_RECEIPT.json` and `SHA256SUMS.txt`. `--check` recomputes them offline. The inventory excludes itself and pre-existing workspace files. The manifest binds the numerical records but parity does not rerun them. To repeat the optional studies, execute `bench_ring.py` or supply the IDX directory as the sole argument to `audit_digits.py` with the numerical dependency version in the recorded output. Timings can change. These are independent observations, not additional exact certificates.

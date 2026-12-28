# What the graph can certify

Each input packet specifies a program. `graph.execute` returns its discrete answer, a five-channel view $F$ and validity bits $c$. The block keeps the exact answer outside the neural projection. Two different answers can have the same projection.

## Transition and edge semantics

| Packet | Exact output | Neural view |
|---|---|---|
| Word | All ordered prefix permutations on five states | Centered images of the five states, divided by two |
| Pointers | $p^h(i)$ for every vertex $i$ | One-hot destination modulo five |
| Digits | $L+1$ little-endian decimal digits | Signed one-hot per low digit, high carry retained separately |
| Chain | The full GF(2) boundary and a joint test against the demand | One-hot boundary per vertex, masked for any mismatch |

For a semiring with addition $\oplus$, product $\otimes$ and zero $0$, `Sparse.step` starts every output at $0$ and accumulates $w_{ij}\otimes x_i$ at target $j$. It stores one record per directed edge, including parallel edges.

Finite exact operands and their bit sizes matter. Rational arithmetic can grow in cost. Python uses `Fraction` and C++ uses GMP rationals. Both implementations also supply XOR and AND over bits. The Python test adds a minimum-plus example.

Two adjacent transition tables $a,b$ compose as $c[x]=b[a[x]]$. Evaluation at each $x$ proves associativity, and the identity table is neutral. Permutations are invertible. Carry transitions need only form a monoid. In NumPy, each doubling step composes the current interval with the preceding interval from the previous step. By induction a row at step $r$ covers the last $\min(i+1,2^r)$ maps ending at $i$.

For constant table size this prefix algorithm uses $O(L\log L)$ work, $O(\log L)$ parallel depth and $O(L)$ storage. C++ uses a contiguous serial fold with $O(L)$ work and depth. Both preserve order. Pointer jumping squares the successor map while applying the powers selected by the bits of $h$. Associativity gives $p^{a+b}=p^b\circ p^a$. Work is $O(L(1+\log(1+h)))$ for all destinations and memory is linear.

For digits $a_i,b_i$, the transfer on input carry $c$ is $[a_i+b_i+c\ge10]$. Composition applied to zero gives each outgoing carry. The remainder modulo ten gives the digit. Summing $a_i+b_i+c_i=d_i+10c_{i+1}$ with weights $10^i$ cancels the internal carries, proving the integer identity including the final bit.

## Cycle test

Column $e=(u,v)$ of $\partial_1$ is $e_u+e_v$ over GF(2). Toggle both endpoints of every selected edge. A loop toggles one vertex twice. The residual is $\partial_1x+b$. The certificate accepts precisely when all coordinates vanish. A walk toggles each internal endpoint twice, so adding a closed walk leaves the check unchanged. Two valid chains differ by an element of the cycle space.

The domain is a graph with no filled faces. Its first homology is $\ker\partial_1$ because $\mathrm{im}\,\partial_2=0$. The check tests membership in an affine cycle space. It cannot select the intended representative, identify a unique repair or decide relevance. Complexity is $O(V+E)$ time and $O(V)$ extra space.

## Differentiable interface

Let $M$ denote one sparse transport round, $P$ a $5\times d$ matrix and $w$ a length-$d$ vector. For each row,

$$
s=\sigma(xw+b),\quad v=\tanh(FP),\quad
y=x+M(x)+c\,s\,v.
$$

The row-validity bit $c$ has no derivative. For upstream $g$, put $\delta=c\,s(1-s)\langle g,v\rangle$ and $u=c\,s\,g\odot(1-v^2)$. Then the graph term adds $\delta w^\top$ to the input gradient, $\delta x^\top$ to the gate weight gradient, $\delta$ to its bias, $F^\top u$ to the projection and $uP^\top$ to the feature gradient. Shared parameters sum over rows.

The packed parameter order is $\beta,\omega,w,b,\mathrm{vec}(P)$ with the matrix in row order. The shape is $7d+1$. The feature derivative supports a continuous upstream encoder. Discrete indices, transitions and decisions are outside this gradient. A failed certificate zeros the graph contribution and its gradients. A valid decoy can still affect the result.

The optional final layer stores $K=YW_K$ with tied $V=JK$ per column-vector key, where $J$ rotates each pair by a quarter turn. Linearity lets the reader rotate the weighted key average. The C++ reader maintains a running maximum and rescales mass and numerator for each supplied row. This exactly represents that tied model in real arithmetic. It halves array storage against materializing both fields of that model.

A query over $m$ supplied indices costs $O(md_k)$. The cache cannot reconstruct arbitrary independent values. Its tests cover inference only. It implements no HKV block selection, host offload or cross-layer recovery. Reading all previous rows at every position would restore quadratic work.

## Two separations from softmax models

**Exact classification, no positions.** Consider a full-attention encoder with shared pointwise maps, no position or order-dependent masks, and a fixed query token.

Permuting data rows permutes queries, keys and values, conjugates the score matrix and permutes the row-softmax output. Residuals, multiple heads and shared pointwise operations preserve equivariance. The fixed query remains unchanged by induction at any depth.

Let $a=(01)$ and $b=(12)$ act on five states. Pad $ab$ and $ba$ with identity symbols to any length $L\ge2$. The bags agree and $ba(0)=2$ while $ab(0)=1$, writing functions right to left. Hence at most one of the two answers can be correct for any deterministic query decoder. The ordered graph gets both. The same proof works for repeated position labels by swapping at indistinguishable slots.

**Position-aware, fixed robust margin.** The argument below gives an explicit version of the sensitivity obstruction studied by [Hahn](https://aclanthology.org/2020.tacl-1.11/).

Assume fixed depth and head count, uniformly bounded logits $|z_{ij}|\le B$, values of norm at most $V$, and length-independent Lipschitz constants $K_z,K_v$ for the pairwise logits and values. Inputs differ in a single row by at most $D$. The final readout is Lipschitz at a separate, unchanged query.

Assume the same masks on both inputs. Each affected output sees at least $\rho L$ sources for constant $\rho>0$. This covers dense attention and causal attention when the change is in the second half and earlier states cannot be affected. Take pointwise maps, residuals and head combination to be uniformly Lipschitz with constants absorbed below.

Write $d_i$ for the norm of the row change. For one head, the logit difference is at most $K_z(d_i+d_j)$. Along a straight interpolation of the logits each attention weight is at most $C/L$, $C=e^{2B}/\rho$. Holding values fixed, the derivative of the result in logit $j$ is $p_j(v_j-\bar v)$ of norm at most $2Vp_j$. Bound the other term by averaging the value differences. This gives

$$
d'_i\le A d_i+\frac{H}{L}\sum_j d_j
$$

for nonnegative constants independent of length. Before pointwise and residual maps one can use $A=2VK_z$ and $H=C(2VK_z+K_v)$. Enlarge $A,H$ to dominate every layer. The mean projector $U$ satisfies $U^2=U$. Raising $AI+HU$ to depth $T$ bounds the unchanged query difference by $D((A+H)^T-A^T)/L$.

For a signed decision with readout Lipschitz constant $K_o$ and required margin $\gamma>0$, opposite labels need a score change of at least $2\gamma$. Thus no model in this class separates all pairs once

$$
L>\frac{K_oD((A+H)^T-A^T)}{2\gamma}.
$$

This applies to fixed-depth models trained at any fixed short length. The threshold may greatly exceed 4,096. Single-row witnesses can be placed near the end before a fixed query.

| Target bit | Change to a single input record |
|---|---|
| Word product moves state zero | Exchange identity with $(01)$ among identities |
| Final carry | Change a digit sum from nine to ten with no incoming carry and nines above |
| Cycle validity | Select one non-loop edge in an empty zero-demand chain |
| Destination equals a designated vertex | Redirect one middle vertex to a different absorbing successor, after a fixed starting vertex reaches it |

A discrete answer can emit $\pm1$ directly. The witnesses assume records have bounded embeddings and the answer is read only at the query. They establish a uniform-margin separation.

Arbitrarily small margins, length-growing logits, specially routed masks, a global sum readout and unrestricted precision require separate analysis. Even uniform attention can read a marked sign diluted to $\pm1/L$ if all other values are zero and a zero-threshold classifier suffices.

The position-free theorem covers exact labels without a margin. The bounded-logit theorem covers a larger class with a margin. Neither implies that every trained Transformer fails these finite tests. The graph has an explicit program, a different input interface and length-dependent computation depth.


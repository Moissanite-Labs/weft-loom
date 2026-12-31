"""Deterministic document rendering. All reductions use exact decimal parsing."""
from fractions import Fraction as F
from math import isqrt

CPU_COMMAND = 'CUDA_VISIBLE_DEVICES="" PYTHONDONTWRITEBYTECODE=1 python3 -I -B run_r4.py --check --jobs 2'

ARMS = ("plain","H4","H16","R4","R16")
CASES = ("normal","tail","spike","inverse4","inverse16")
FMTS = {"MX":"E4","NV":"E2"}


def groups(g):
    return {(f,c,a):[row for row in g["policies"] if (row["fmt"],row["case"],row["arm"])==(f,c,a)]
            for f in FMTS for c in CASES for a in ARMS}


def mean(rows,k):
    return sum(F(r[k]) for r in rows)/len(rows)


def worst(rows,k):
    return max(F(r[k]) for r in rows)


def factors(g,f):
    rows = [r for r in g["policies"] if r["case"]=="spike" and r["fmt"]==f]
    return [max(F(r[a])/F(r[b]) for r in rows) for a,b in
            (("log_bound","log_max"),("kl_bound","forward"),("prior_log","log_max"),("prior_kl","forward"))]


def verdict(x):
    return "PASS" if x else "FAIL"


def ledger(g,gates):
    p,s = groups(g),g["states"]
    d = {}
    for f,name in FMTS.items():
        for n in ("4","16"):
            for case in ("spike","inverse"+n):
                direction = 1 if case=="spike" else -1
                ok = all(direction*(mean(p[f,case,"plain"],k)-mean(p[f,case,"R"+n],k))>0
                         for k in ("log_mean","forward"))
                d[name+" R"+n+" "+("benefit" if direction==1 else "reversal")] = verdict(ok)
        a,b,c,e = factors(g,f)
        for n in gates["factors"]:
            d[name+" residual within "+str(n)] = verdict(max(a,b)<=n)
            d[name+" scale within "+str(n)] = verdict(max(c,e)<=n)
    d["Pointwise bounds"] = verdict(worst(g["policies"],"defect")<=F(gates["defect"]))
    for k in ("penalized","proxy"):
        d[k+" beats free"] = verdict(all(mean(r,k)<mean(r,"free") for r in p.values()))
        d[k+" restores zero"] = verdict(all(mean(r,k)<=F(gates["zero"]) for r in p.values()))
    for k in ("fp32","attention","scalar"):
        d[k] = verdict(worst(s,k)<F(gates[k]))
    d["bf16"] = verdict(worst(s,"bf16")<F(gates["bf16"]))
    d["channel obstruction"] = verdict(min(F(r["channel"]) for r in s)>F(gates["channel"]))
    for k in ("mx","nv","near"):
        d[{"mx":"E4","nv":"E2","near":"E2 nearest"}[k]+" drift"] = verdict(worst(s,k)<F(gates["drift"]))
    for k in "TJ":
        d["Product "+k] = verdict(F(g["probes"][k])<=F(gates["product"]))
    return d


def num(x):
    return format(F(x),".7g")


def table(labels,rows):
    def line(row):
        return "| "+" | ".join(map(str,row))+" |"
    return "\n".join([line(labels),line(["---"]*len(labels))]+[line(r) for r in rows])


def render(c):
    g,d,e,spec = c["gpu"],c["verdicts"],c["exact"],c["spec"]
    gates = spec["gates"]
    p,s = groups(g),g["states"]
    probes = g["probes"]
    mx,nv = e["quant"]["MX"],e["quant"]["NV"]
    a,b = mx["cases"]["1"],nv["cases"]["1"]
    crest,policy = e["crest"],e["policy"]
    mixed = e["spectrum"]["mixed"]
    sym,rec = e["symmetry"],e["recurrence"]
    lengths = sorted({r["length"] for r in s})
    widths = sorted({r["width"] for r in s})
    maps = sorted(crest,key=int)
    seed_count = len(g["seeds"])
    rows,width,actions = g["shape"]
    stride = -sum(probes["offsets"])
    offset = e["boundaries"][str(stride)]
    deletion = e["boundaries"]["drop1"]
    diameter = F(deletion["bound"])/F(deletion["mass"])
    final = ", ".join(e["wy"]["states"][-1])
    likelihood = max(map(F,policy["ratio"]))/min(map(F,policy["ratio"]))
    gain = " and ".join(str(1/F(crest[n]["axis"])) for n in maps)
    def joined(values, word="and"):
        return (", ".join(map(str,values[:-1]))+" "+word+" "+str(values[-1])
                if len(values)>1 else str(values[0]))
    def passing(tests):
        names = [name for name,key in tests if d[key]==verdict(True)]
        return joined(names) if names else "none"

    def policy_table(full):
        rows = []
        for (f,case,a),r in p.items():
            if not full and case!="spike" and not (case.startswith("inverse") and a in ("plain","R"+case[7:])):
                continue
            rows.append([FMTS[f],case,a,num(mean(r,"log_mean")),num(worst(r,"log_max"))]+
                        [num(mean(r,k)) for k in ("forward","reverse","ratio_var","free","penalized","proxy")])
        return table(["Grid","Input","Map","Mean abs","Max abs","Forward","Reverse","Var","Free","KL step","Proxy step"],rows)
    def state_table():
        rows = []
        for w in widths:
            for length in lengths:
                part = [r for r in s if r["length"]==length and r["width"]==w]
                rows.append([w,length]+[num(worst(part,k)) for k in ("fp32","bf16","bf_ref","scalar","channel","mx","nv","near")])
        return table(["Width","Length","Single","Brain","Brain vs single","Scalar","Channel","E4","E2","E2 nearest"],rows)
    factors_table = table(["Grid","Residual log","Residual KL","Scale log","Scale KL"],
                          [[name]+list(map(num,factors(g,f))) for f,name in FMTS.items()])
    exact_table = table(["Grid","Levels incl zero","Radius","Full sup","Spike sup","Raw error",*["H"+n+" error" for n in maps]],
                        [[FMTS[f],z["levels"],z["radius"],z["full_sup"],z["sharp"]]+[z["cases"][a]["delta"] for a in ("1",*maps)]
                         for f,z in e["quant"].items()])
    binary_rows = []
    for f in FMTS:
        for n in ("1",*maps):
            row = e["spike_tilt"][f][n]
            values = []
            for k in ("log_max","forward","reverse","variance"):
                low,high = map(F,row[k])
                if num(low)!=num(high):
                    raise ValueError("rounding interval")
                values.append(num(low))
            binary_rows.append([FMTS[f],n,row["span"],*values])
    binary = table(["Grid","Width","Range","Max abs","Forward","Reverse","Variance"],binary_rows)
    items = [(key,d[key]) for key in ledger(g,gates)]
    decisions = table(["Test","Decision","Test","Decision"],[list(a)+list(b) for a,b in zip(items[::2],items[1::2])]+
                      ([list(items[-1])+["",""]] if len(items)%2 else []))
    info = f"""The {g['hardware']} GPU with {F(g['capacity'],1<<30)} GiB ran for {num(F(g['wall_ns'],10**9))} seconds including worker startup and teardown. The synchronized experiment took {num(F(g['compute_ns'],10**9))} seconds. Peak allocated and reserved bytes were {g['peak']} and {g['reserved']}. Across {g['samples']} device memory samples the observed peak was {g['nvml_peak']} bytes. Live allocations ended at {g['allocated']} bytes. Device usage went from {g['before']} to {g['after']} bytes across context creation and release. Sampling can miss short peaks."""
    factor_results = " ".join(
        f"At a factor of {factor}, the grids meeting both error criteria were "
        f"{passing((name,f'{name} residual within {factor}') for name in FMTS.values())} for residuals and "
        f"{passing((name,f'{name} scale within {factor}') for name in FMTS.values())} for scales."
        for factor in gates["factors"])
    bounds = f"""The table gives the worst ratios of upper estimate to observation across spike seeds and maps. Log uses the maximum absolute log error. KL uses mean forward divergence. The largest combined positive excess or reconstruction or normalization defect was {num(worst(g['policies'],'defect'))} against a tolerance of {gates['defect']}.

{factors_table}

The scale estimate uses rounding radii and the rounded activation. The residual estimate uses signed errors of both operands and the rollout distribution. Its tightness cannot establish the accuracy of prediction from scales alone.

{factor_results}"""
    drop_gap = max(int(k.removeprefix("drop")) for k in probes if k.startswith("drop"))
    measurements = f"""Worst attention logit error was {num(worst(s,'attention'))}. Scalar state error peaked at {num(worst(s,'scalar'))}. Channel error was at least {num(min(F(r['channel']) for r in s))}. In a {len(mixed['matrix'])}-coordinate probe the mixed rotation error was {num(probes['gate'])}, falling to {num(probes['repeat'])} for a repeated pair and {num(probes['swap'])} with transported permutation gates. The mixed determinant and spectral radius were {num(probes['mixed_det'])} and {num(probes['mixed_rho'])}. The shifted inverse products T and J had relative errors {num(probes['T'])} and {num(probes['J'])} against {gates['product']} ({d['Product T']} and {d['Product J']}). Removing the final token changed the output by {num(probes['drop0'])} at equal scores and {probes['drop'+str(drop_gap)]} for a score gap of {drop_gap}."""
    legend = f"""Each cell averages {seed_count} seeds except Max abs, the maximum across seeds, rows and actions. Mean abs weights all log errors uniformly. Forward and reverse are distributional KL in natural units. Var is rollout variance of the ratio. The Free, KL step and Proxy step columns give reverse KL after an unpenalized, reverse penalized or squared log penalized update. H is fixed and R is signed. The number gives the rotation width."""
    state_note = f"""Entries are the largest relative Frobenius errors across {seed_count} seeds. Single and Brain compare chunk to step within precision. Brain vs single compares step results. Scalar and Channel compare rotated runs to the rotated original state.

All drift comparisons use the same single precision step reference. E4 and nearest E2 use single precision updates. Upward E2 uses double precision (float64) updates to keep the trajectory finite and observable after a CPU pilot overflowed single precision. This precision difference limits attribution."""
    arms = [f"{name} R{n}" for n in maps for name in FMTS.values()]
    def describe(tests,verb,empty):
        names = [name for name,key in tests if d[key]==verdict(True)]
        return (joined(names)+" "+verb if names else empty)+"."
    benefit = describe([(arm,arm+" benefit") for arm in arms],
                       "lowered both spike errors","No signed rotation lowered both spike errors")
    reversal = describe([(arm,arm+" reversal") for arm in arms],
                        "increased both errors on the matched inverse",
                        "No signed rotation increased both errors on the matched inverse")
    penalties = [("the reverse KL penalty","penalized"),("the squared log penalty","proxy")]
    def penalty_result(test,verb):
        names = [name for name,key in penalties if d[key+" "+test]==verdict(True)]
        subject = joined(names) if names else "Neither penalty"
        return subject[0].upper()+subject[1:]+" "+verb+"."
    drift = describe([(k.removesuffix(" drift"),k) for k in sorted(d) if k.endswith(" drift")],
                     f"kept drift below {gates['drift']} at every checkpoint",
                     f"No arm kept drift below {gates['drift']} at every checkpoint")
    overview = f"""{benefit} {reversal}

{penalty_result("beats free","beat the free step in every cell")} {penalty_result("restores zero","restored zero divergence within tolerance")} The chunk parity results were {d['fp32']} for single precision and {d['bf16']} for brain floating point. {drift}"""
    reproduction = f"""Run the standalone CPU verification from the study directory with `{CPU_COMMAND}`. This checks the archived measurements without executing device code.

The archived GPU script is unmodified to preserve its exact SHA-256 custody hash in `gpu_results.json`. A new device run requires a separate directory with the archived script and `DESIGN.md` and no existing results file. Launch the supervisor under a host resource guard that reserves an idle {g['hardware']} device and {spec['host_gib']} GiB of available host memory, enforces a {spec['timeout']} second timeout and sets `{spec['guard']}=1` for the supervisor and worker. The supervisor requires idle use below {spec['idle_bytes']>>20} MiB and peak use below {spec['peak_bytes']>>30} GiB. Keep new measurements separate from this archive."""
    # Coefficients of the mixed two-coordinate block from its trace and determinant.
    m = [[F(x) for x in row] for row in mixed["matrix"]]
    trace = m[0][0]+m[2][2]
    product = m[0][0]*m[2][2]-m[0][2]*m[2][0]
    ratios = list(map(F,policy["ratio"]))
    oblique = e["spectrum"]["oblique"]
    shift = max(F(z["condition"]) for z in e["spd"].values() if "condition" in z and F(z["matrix"][0][0])>1)
    pivot = 1/max(F(z["condition"]) for z in e["spd"].values() if "condition" in z)
    shear_root = isqrt(rec["condition"])
    spike_vector = "("+", ".join(map(str,mx["spike"]))+", ...)"
    norm = isqrt(width)
    exponent = (offset["first_element"]-1).bit_length()-1
    order = policy["exp_order"]
    midpoint,kl = policy["midpoint_denom"],policy["kl_denom"]
    reflection = e["spectrum"]["reflection"]["mass"]
    peaks = mx["peak_positions"]
    scales = list(map(F,rec["scales"]))
    paper = rf"""# When a change of basis preserves scores but changes the update

## Abstract

A simultaneous orthogonal map preserves an inner product. Rounding and diagonal state gates can each destroy this symmetry. We separate the resulting errors into a local operator discrepancy and its propagation through normalization or recurrence. Exact rational examples show that reducing a peak can increase a score error. A paired device experiment tests when the same change of basis helps. A second experiment follows accumulated state error through {lengths[-1]} steps.

## Scope of contributions

N0 covers nearest rounding, orthogonal invariance, rank one algebra, exponential tilting and triangular substitution. N1_prov labels the joint application of endpoint certificates, signed residual prediction and inverse matched controls. N2_prov is unclaimed. No priority or production equivalence claim follows from this synthesis.

For an orthogonal map Q and an operation F, compare the transformed result with the result on transformed inputs, transporting each output in its own space. For scalar scores the output map is identity. For a key by value state it is left multiplication by Q. If the transformed recurrence is affine with linear part A' and the local discrepancy on the exact state is e, the accumulated discrepancy satisfies

$$E_t=A'_t E_{{t-1}}+e_t.$$

Substitution gives a sum of local errors multiplied by subsequent ordered products, plus the propagated initial error. Rounding after a step adds its realized residual to e. Even a small one step discrepancy can persist. For scores the following normalization bounds take the place of this product.

## Exact grids and score errors

E4 uses blocks of {mx['block']}. Nonnegative levels are j/{F(mx['grid'][1]).denominator} for j from zero to {mx['subdivisions']-1}, then $(1+j/{mx['subdivisions']})2^e$ for the same j and exponents from {mx['exponents'][0]} through {mx['exponents'][1]}, omitting the largest pair. E2 uses blocks of {nv['block']} and levels {joined(nv['grid'])}. Mirror each grid about zero. Divide by scale, round to nearest with ties to even level index, saturate and multiply back. The E4 block scale is the smallest power of two covering peak divided by {mx['cap']} with exponent clamped to {mx['clamp']}. For E2 choose a common tensor power of two G covering tensor peak divided by {F(mx['cap'])*F(nv['cap'])} with exponent clamped to {nv['clamp']}. Round block peak divided by {nv['cap']}G upward to a positive E4 level and multiply by G. Use minimum scales at zero. These are explicit simulation conventions. In the nearest control only, use the nearest positive block scale. Its upper endpoint can clip.

Write x,w for the jointly rotated operands and a,b for their reconstructions. On covered blocks the sharp coordinate radii are scale times {mx['radius']} and {nv['radius']} respectively, by taking half the widest gap. If an endpoint clips, include the excess beyond the grid in the maximum radius. Let r and t be the two radius vectors. The following identity and bound apply separately to every output.

$$\delta=z_{{train}}-z_{{gen}}=(x-a)^T w+a^T(w-b),\qquad |\delta|\le r^T|w|+|a|^T t=C.$$

Replacing $|a|$ by $|x|+r$ yields a fully prior bound. With fixed magnitudes and independent symmetric additive error boxes the resulting sum is sharp by aligning both errors outward and choosing consistent product signs. Real rounding constrains these choices. The measured scale estimate uses C. The signed residual method uses the identity itself. The maximum C bounds the infinity norm. If both paths round, subtract their residuals relative to the same score and add their radii.

### Sharp grid bounds

Fix scales, peaks and optional spike positions. Partition each signed coordinate interval by all grid midpoints, keeping the output constant on each cell. For fixed outputs the product error is bilinear plus a constant. Its extrema on the closure lie at rectangle corners by separate affinity. Keep only cells intersecting the allowed set with the correct tie rule. At a singleton use its actual rounded value. Enumerate one peak location per operand if maxima must be attained. Add coordinate extrema independently for each assignment, then take the largest absolute endpoint over assignments. This finite rational procedure gives the exact supremum, including one sided limits. It handles multiple blocks by summation given their peaks and the tensor factor. An orthogonal rational preprocessing map allows any such rotated block by taking its inverse image.

For unit scales and both peaks at the grid cap M, enumeration gives a free coordinate supremum $U=M^2-(M-r)^2$, with r the scalar radius. Coincident peaks give $(n-1)U$. Distinct peaks give $(n-{peaks})U+{peaks}Mr$, the larger value. Approach the top midpoint from above on each free coordinate. This realizes aligned limits. For the spike example both operands have magnitude {a['peak']} at one shared position and independent backgrounds bounded by {mx['limit']} for E4 or {nv['limit']} for E2. Scales are {a['scale']} and {b['scale']} for isolated blocks. Background endpoints are the midpoint between positive levels one and two. The single background supremum is the squared second reconstructed level minus the squared endpoint, namely {mx['tail_extreme']} or {nv['tail_extreme']}. The even tie attains it. Independent signs align it with the peak error of magnitude {mx['anchor']} or {nv['anchor']}. The table adds all background contributions. Its last {len(mx['cases'])} columns instead give signed generation minus training errors for the same vector {spike_vector} on both sides.

{exact_table}

### Peaks under mixing

Let $H=W/\sqrt B$ with W the symmetric sign matrix obtained by doubling a unit entry into equal top blocks and opposite bottom blocks recursively. Then $W^TW=BI$ by induction. Apply H independently within groups of width B equal to {joined(maps,'or')}, optionally after independent diagonal signs. Orthogonality preserves the norm. For nonzero x the crest shrinks exactly when every absolute signed row sum is strictly below $\sqrt B\|x\|_\infty$. With a peak M and remaining absolute sum T in one group, the transformed peak is at most $(M+T)/\sqrt B$. This is sharp with aligned signs. Thus $T<(\sqrt B-1)M$ suffices and equality can tie. Scaling is discrete, so a smaller peak need not change a scale.

The induced infinity norms of H and its inverse are both $\sqrt B$. An axis attains maximal shrinkage. A row direction attains maximal amplification by equality in the row sum bound. Necessity for maximal shrinkage follows by applying the inverse criterion to the output. For a fixed flat sign vector exactly 2B of the $2^B$ random sign choices give maximal amplification, probabilities {joined([crest[n]['bad_probability'] for n in maps])}. For any fixed nonzero x in a group, independence and $\cosh u\le e^{{u^2/2}}$ by coefficient comparison bound each row moment generating function by $\exp(t^2\|x\|_2^2/(2B))$. Optimizing the exponential tail and summing both tails over rows bounds the probability of crest at least c by $2B\exp(-Bc^2/2)$. An input chosen after the signs can always invert the rotation. No deterministic protection follows.

## From scores to policies

Let p be the generation softmax and q the training softmax. Put $R=\max\delta-\min\delta\le2\max C$ and $K(t)=\log E_p e^{{t\delta}}$. Then $\ell=\log(q/p)=\delta-K(1)$, so $|\ell|\le R$. The supremum is sharp as one action becomes arbitrarily rare at the opposite endpoint. Both divergences vanish exactly for constant perturbations, including arbitrary common shifts. Otherwise strict convexity gives positive divergences. The ratio has mean one and zero variance exactly in the same case.

Differentiating the finite sum gives tilted mean and variance for the first two derivatives. Forward KL is $K(1)-K'(0)$, reverse is $K'(1)-K(1)$. Integrating the second derivative with weights $1-t$ and t respectively proves the common bound $R^2/{kl}$, since variance about the midpoint is at most $R^2/{midpoint}$. The quadratic coefficient is sharp in the small symmetric binary limit. For $V=\mathrm{{Var}}_p(\delta)$ the tilted density relative to p is at most $e^R$. Measuring about the original mean bounds tilted variance by $e^R V$. For $0\le R<{order}$ set $L=(1-R/{order})^{{-{order}}}\ge e^R$ by the logarithm tangent inequality. Hence both divergences and the maximum log error obey

$$D\le U=\min(R^2/{kl},LV/2),\qquad \|\ell\|_\infty\le\min(R,\|\delta-E_p\delta\|_\infty+U).$$

These are rational operations for rational probabilities and scores. Larger R permits any integer larger than R in place of {order}. The scale estimate uses $2\max C$ per row and its square divided by {kl}.

### Optimal range envelopes and exact enclosures

For positive R translate the minimum to zero and put $M=e^R$. At a fixed mean the chord of the exponential maximizes its expectation at the two endpoints. With upper mass h the forward objective is $\log(1+h(M-1))-hR$. The derivative vanishes at $h=1/R-1/(M-1)$ and the second derivative is negative. Writing $a=R/(M-1)$ gives the sharp maximum $a-1-\log a$. Exchanging p and q reverses the tilt with the same range, giving the same sharp reverse maximum. These are separate optima. For $Y=e^{{\delta-\min\delta}}$ the inequality $(Y-1)(Y-M)\le0$ bounds $E Y^2$ by $(1+M)E Y-M$. Divide by the squared mean and subtract one. Optimizing at $E Y=2M/(1+M)$ gives

$$\mathrm{{Var}}_p(q/p)\le (M-1)^2/({midpoint}M)\le (L-1)^2/({midpoint}L).$$

An endpoint law with upper mass $1/(1+M)$ attains the first bound. All range bounds extend continuously to zero. Oppositely signed weight rows can realize opposite score errors. For example, the self product spike and its negative yield two opposite perturbations. Independent unperturbed action biases allow arbitrary starting endpoint masses. Without those freedoms these remain upper bounds.

An exact rational number generally cannot equal a sharp finite range transcendental optimum. The certificate instead encloses it. For $x\ge1$ put $u=(x-1)/(x+1)$. Integrating the geometric series gives $\log x=2\sum_{{i<n}}u^{{2i+1}}/(2i+1)$ plus a remainder between zero and $2u^{{2n+1}}/((2n+1)(1-u^2))$. For rational R, bound $e^R$ by its degree n Taylor sum and that sum plus the next term divided by $1-R/(n+2)$ once positive. Interval substitution with refinement gives arbitrarily close rational certificates. The checked example has M equal to {likelihood}, p equal to ({', '.join(policy['p'])}) and q equal to ({', '.join(policy['q'])}). Variance is exactly {policy['variance']}. The two divergences are $\log({1/min(ratios)})-\log({likelihood})/{F(policy['p'][1]).denominator}$ and $\log({likelihood})/{F(policy['q'][1]).denominator}-\log({1/min(ratios)})$. Both enclosures have width below $10^{{-{policy['enclosure_digits']}}}$ and lie below the sharp maximum, itself strictly below the quadratic bound.

For a direct spike certificate, divide the two opposing self product scores by {policy['score_divisor']} and set common action biases to make generation uniform. Let R be the resulting range and $b=\log((1+e^R)/2)$. The larger absolute log error equals b. Forward divergence is $b-R/2$, reverse divergence is $Re^R/(1+e^R)-b$, and ratio variance is $((e^R-1)/(e^R+1))^2$. Both rational endpoints agree at the displayed precision. Width {min(map(int,mx['cases']))} denotes no rotation.

{binary}

### Policy experiment

Seeds {joined(g['seeds'])} each generate {rows} inputs of width {width} and {actions} normal weight rows with standard deviation {F(1,norm)}. Normalize inputs to norm {norm}. Use normal entries, a heavy tail from dividing each normal by the root mean square of {spec['tail_normals']} fresh normals, or one coordinate replaced by {spec['spike']} before normalization. Use the same sign vector within a seed. Apply inverse signed maps to both spike inputs and weights to form matched controls. The corresponding signed arm restores the original pair. Generation uses reconstructed operands, training uses unrounded scores, and both softmax paths use double precision. These are full action distributions with no sampling noise.

For an action reward evenly spaced from {rec['reward'][0]} to {rec['reward'][-1]}, unclipped importance weighting gives $E_p[(q/p)r]=E_q r$. Its training logit gradient is $q(r-E_qr)$ componentwise. Take one unit ascent step. Compare it with steps subtracting the gradient of reverse KL, $q(\ell-E_q\ell)$, or of the separate proxy $E_p\ell^2/2$, namely $p\ell-qE_p\ell$. All coefficients are one. A penalty cannot enforce equality in general. Even at equality its gradient vanishes while a nonconstant reward moves the logits. The proxy and reverse divergence differ away from equality.

## State transition and stability

Take nonnegative diagonal $B=\mathrm{{diag}}(b)$, $D=\mathrm{{diag}}(d)$ with $0\le d_i\le1$, and $u=Bk$. The state follows $S'=AS+kv_*^T$ where $v_*=w\odot v$ and $A=(I-ku^T)D$. Write $m=\sum b_i k_i^2$. The determinant lemma, extended polynomially across repeated poles and zeros, gives

$$\det A=(1-m)\prod d_i,\qquad
\det(\lambda I-A)=\prod_i(\lambda-d_i)+\sum_i b_i k_i^2 d_i\prod_{{j\ne i}}(\lambda-d_j).$$

This specifies all eigenvalues with multiplicities. With $D=\alpha I$ they are $\alpha$ on the erase nullspace and $\alpha(1-m)$ along k for a nonzero edit. With scalar B the erase factor is symmetric and at m equal to {reflection} it is a reflection. Nonconstant D can destroy symmetry of the product even then. For general gates symmetry requires $k_i k_j(b_i d_i-b_j d_j)=0$ for every pair.

Set $h_i=\sqrt{{b_i d_i}}k_i$. The same polynomial belongs to $D-hh^T$. For positive diagonal weights this is conjugation by $\mathrm{{diag}}(\sqrt{{b_i d_i}})$, and the polynomial also works at zeros. Ordered eigenvalues interlace those of D by the variational principle restricted to the hyperplane orthogonal to h. The largest is at most $\max d_i$. For any positive r at least this maximum, the lower bound $\lambda_{{min}}\ge-r$ holds exactly when

$$\sum_i b_i d_i k_i^2/(r+d_i)\le1.$$

Indeed, normalize $rI+D-hh^T$ by the positive square root of $rI+D$. This gives the exact radius test at r equal to 1. Strict contraction in spectral radius additionally requires strict lower inequality and no surviving eigenvalue 1. If D reaches 1, its unit eigenspace must be one dimensional and coupled to h. For the checked mixed case the eigenvalues are {m[1][1]}, {m[3][3]} and the two roots of $x^2-({trace})x+{product}$. The determinant is {mixed['det']}.

For $0\le m\le{reflection}$ the symmetric erase in the B weighted norm is nonexpansive by its eigenvalues, giving a one step factor at most $\max d_i$ in that norm for positive B. A common B permits multiplying these bounds. A changing metric needs comparison factors. Spectral radius alone cannot bound transient Euclidean amplification. For $k=({', '.join(map(str,oblique['key']))})$, $b=({', '.join(map(str,oblique['erase']))})$ and identity decay the first axis maps to ({', '.join(str(row[0]) for row in oblique['matrix'])}) despite radius 1.

### Chunk factorization and inverse boundaries

Let $P_{{i:j}}=D_i\cdots D_j$ with empty product identity. Introduce row innovations $c_i=v_{{*,i}}^T-u_i^TD_iS_{{i-1}}$. Substituting earlier innovations gives the unit lower triangular system

$$c_i+\sum_{{j<i}}u_i^TP_{{i:j+1}}k_j c_j=v_{{*,i}}^T-u_i^TP_{{i:1}}S_0,$$
$$S_i=P_{{i:1}}S_0+\sum_{{j\le i}}P_{{i:j+1}}k_j c_j.$$

Induction by one step proves both identities, including zero decays. This is a compact WY form. For invertible prefix products store columns $P_{{j:1}}^{{-1}}k_j$ and rows $u_i^TP_{{i:1}}$, take the strict lower part of their row by column product and add identity. Solve once, then reconstruct with a final prefix product. This faster expression requires nonzero prefixes. The exact {len(e['wy']['states'])} step witness uses the general version and ends at ({final}).

For triangular matrix $L=I+N$ of order n, $L^{{-1}}=\sum_{{j=0}}^{{n-1}}(-N)^j$. Its Gram matrix is positive definite with determinant one and condition number $\kappa_2(L)^2$. This need not be small. For a two row shear with subdiagonal t the Gram eigenvalues are $(2+t^2\pm |t|\sqrt{{t^2+4}})/2$ by trace and determinant, with unbounded ratio. At t equal to {rec['shear']} the eigenvalues are {shear_root} and {F(1,shear_root)}, giving Gram condition {rec['condition']}. Forming normal equations can square the conditioning cost.

Separately, $I-cuu^T$ with unit u in dimension at least two is positive definite exactly for $c<1$. Its condition there is $\max(1-c,1/(1-c))$ and its inverse adds $cuu^T/(1-c)$ to identity. At one the pivot vanishes and above one the matrix is indefinite. In contrast $I+A$ for symmetric positive semidefinite A has condition $(1+\lambda_{{max}})/(1+\lambda_{{min}})$ and inverse norm at most one by diagonalization. A perturbation of norm below the smallest eigenvalue preserves positivity for symmetric errors, with equality permitting singularity along a minimum eigenvector. The device checks {len(probes['pivots'])} shifted rank one matrices of dimension {spec['inverse_dimension']} with eigenvalue ratio {shift} using normalized sign rows. It compares single precision Cholesky inversion followed by positive row scaling T or orthogonal left multiplication J to double precision analytic products. Separate diagonal pivot tests at {pivot}, zero and {e['spd']['2']['pivot']} gave {joined(['success' if code==0 else 'failure' for code in probes['pivots']])}.

### What can rotate

The attention identity $(Qq)^T(Qk)=q^Tk$ follows from $Q^TQ=I$. Rotating only a key does not imply this identity. For the recurrence, transport S and k by Q and leave the value axis alone. Equality for every state and key requires $D'Q=QD$ by testing k equal to zero. With invertible decay, comparing the remaining rank one terms for all k then requires $B'Q=QB$. These conditions suffice by substitution. For singular D the exact erase requirement is $(Q^TB'Q-B)D=0$.

With fixed gates and positive decay, entries of Q can mix only coordinates having equal pairs of gate and decay. Arbitrary orthogonal maps are possible within such subspaces. Full orthogonal symmetry holds for scalar gates and isotropic decay. To carry the entire family of diagonal gates to diagonal gates by conjugation, every axis projector must remain diagonal. Each column of Q therefore has one entry of magnitude one, making Q a signed permutation. Conversely these matrices work with permuted gate labels. With fixed unequal labels even a swap can fail. The rational plane rotation with cosine {sym['plane'][0]} and sine {sym['plane'][1]} gives separate erase and decay discrepancies {sym['erase_only']} and {sym['decay_only']} and combined discrepancy {sym['gate']} on a {len(m)} dimensional test. A repeated pair allows the same rotation exactly.

If a deleted token has probability a and value v, write y for the retained conditional mean. The output change is $a(v-y)$, with norm at most ${diameter}a$ for unit bounded values. Opposite endpoints attain equality and the supremum is {diameter} for finite scores approaching complete concentration. Two tokens are minimal for nonempty retention. Equal scores already give error {deletion['distortion']}. Unbounded values admit no finite worst case. The offset test also needs no large allocation. For zero based row i, stride s and column j the first invalid flat offset is $2^{{{exponent}}}$, the element count is {offset['first_element']} and the first invalid row base is at $\lceil2^{{{exponent}}}/s\rceil$. At stride {stride} this means {offset['base_count']} rows or {offset['base_elements']} elements in complete rows. The device integer probe gave {joined(probes['offsets'])} for successive bases. No invalid address was accessed.

### State experiment

For each policy seed plus the width, draw normalized normal keys, independent uniform erase and write gates, normal values with {g['values']} channels and decay one minus {spec['decay_span']} times a uniform variate per channel. Start at zero and sample at lengths {joined(lengths)}. Use chunks of {g['chunk']}, a single precision triangular solve and prefix products, with input, matrix products and stored states at the tested precision. The brain floating point path is mixed precision. Attention compares the first and second groups of {spec['attention_group']} keys as queries and keys once per sequence. Apply fixed width {maps[-1]} rotation. Scalar controls use per step mean gates and decay. For drift, round the state after every step.
"""
    paper += f"""
## Measurements and falsification

{info}

{overview}

{bounds}

### Policy measurements

{legend}

{policy_table(True)}

### Recurrent measurements

{state_note}

{state_table()}

{measurements}

The upward E2 scale can ratchet. A peak just above {F(nv['cap'])*scales[0]} with tensor factor {rec['tensor']} selects scale {scales[1]} and can round to {rec['fixed']}. Above {rec['fixed']} the next scale can increase to {scales[2]}. With a coordinate initially {b['peak']}, zero writes, no erase and decay {rec['decay']}, rounding sends the first step to {rec['fixed']} and fixes it there while the exact state tends to zero. The large errors are observations specific to this scale convention. Peak relative error was {num(worst(s,'nv'))} for upward rounding and {num(worst(s,'near'))} for nearest rounding.

### Decision ledger

{decisions}

Benefit requires lower mean absolute log error and forward KL on spikes. Reversal requires both higher for the matched inverse. The pointwise test includes both KL directions and variance. Each penalty must beat its matched free step in all cells and restoration requires at most {gates['zero']}. Attention, scalar and single use {gates['attention']}, {gates['scalar']} and {gates['fp32']}, respectively. Brain uses {gates['bf16']}, drift uses {gates['drift']} and channel obstruction requires discrepancy above {gates['channel']}. Each inverse product must stay at or below {gates['product']}.

## Limits and attribution

The exact checks cover finite witnesses, interval arithmetic and algebraic identities. The general proofs above use real analysis. The measured cases are synthetic, use simulated grids and span only {seed_count} seeds. No trained system, optimized production kernel, retrieval task or learning curve is evaluated. A failure here cannot diagnose a particular deployment.

## Reproduction

{reproduction}
"""
    summary = f"""# Study report

{overview}

## Exact checks

E4 uses {mx['block']} entries per scale and E2 uses {nv['block']}. Full sup fixes each peak at the format maximum with unit scale. Spike sup fixes a shared peak {a['peak']} with background at most {mx['limit']} or {nv['limit']} respectively. Signed errors use the self product of {spike_vector}.

{exact_table}

| Result | Exact witness |
| --- | --- |
| Crest gain and inverse gain | {gain} at widths {joined(maps)} |
| Ratio variance at likelihood range factor {likelihood} | {policy['variance']} |
| First bad row count at stride {stride} | {offset['base_count']} |
| First unsafe flat element count | {offset['first_element']} |
| Mixed determinant | {mixed['det']} |
| Triangular Gram determinant | {e['wy']['det']} |
| Final state with a zero decay | ({final}) |
| Rotation discrepancy with distinct gates | {sym['gate']} |
| Equal scores and opposite unit values | deletion error {deletion['distortion']} |

## Spike and matched inverse tests

{legend} The paper includes the normal and heavy tail controls.

{policy_table(False)}

{bounds}

## State and inverse checks

{state_note}

{state_table()}

{measurements}

## Decisions

{decisions}

## Reproduction

{reproduction}

Seeds {joined(g['seeds'])} use {rows} rows, width {width} and {actions} actions. Compare the {len(ARMS)} maps on normalized normal, heavy tail, spike and matched inverse inputs. Recur for {lengths[-1]} steps with {g['values']} value channels and {g['chunk']} step chunks at widths {joined(widths)}.

{info}

The evidence covers synthetic operators only. No deployment failure or training outcome is inferred.
"""
    return paper,summary

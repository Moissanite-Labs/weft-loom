# Loxo-Rel versus RoPE on retrieval

Exponential damping helped local copying and hurt distant recall. The benchmark tests rotary scores with fixed gains and real softmax. It leaves the public complex attention rule untested.

## From 24 to 144 tokens

Each percentage uses 16 paired seeds with 512 examples each. Holm correction covers all 252 two-sided sign tests. The seed is the unit of inference.

|Task|Exact matches at length 144|Paired difference|Holm $p$|
|---|---|---:|---:|
|Offset|Pure 99.78% vs RoPE 12.32%|$+7165/8192$|$63/8192$|
|First token|Pure 13.84% vs RoPE 99.93%|$-7052/8192$|$63/8192$|
|Both answers|Hybrid 76.07% vs RoPE 9.33%|$+5468/8192$|$63/8192$|
|Both answers|Hybrid 76.07% vs RoPE+ALiBi 37.44%|$+3165/8192$|$1$|

The first three comparisons had 16 identical signs each (raw $p=1/32768$). Hybrid beat RoPE+ALiBi in 13 seeds and lost in three (raw $p=697/32768$). The results do not establish a universal advantage.

## Exact limits

For $d=m-n\ge0$, $Q_m^\top K_n=e^{ad}R(-d\theta)$. RoPE has $a=0$. Pure damps all four heads. Hybrid leaves two undamped. With $a<0$, a distant score can lose its lead whether it belongs to a distractor or the target.

Absolute dual scales span $\exp(2L|a|)$. Evaluating at the lag avoids large reciprocals. Non-unit dilation preserves no nonzero bilinear form on the real chart. The Lorentz lift gives $\eta(g_m p,g_n q)=\eta(p,g_{n-m}q)$ with indefinite sign and possible $\cosh(da)$ growth.

**Law 4.** [The public reconstruction](https://github.com/aleksejlazarevic-source/spinor-llg-bench/blob/d34448569842c5d77a30db9c3b500fb06b9c2055/loxo_rel/loxo_rel_benchmark.py) combines an $S^3$ Hopf spinor with $U(1)$-covariant polar weights (prior art, N0). The provisional N1 tag concerns only the gap in published definitions of the name. Priority remains open.

In the reconstruction's lag convention, $a_+(\Delta)=\sqrt{2\sigma(-2\gamma\Delta)}$, $a_-(\Delta)=\sqrt{2\sigma(+2\gamma\Delta)}$ and $a_+^2+a_-^2=2$. At least one gain stays at or above one. For $\gamma\ne0$ the unclipped amplitudes have unbounded Hankel rank, excluding an exact fixed linear state. Clipping gives constant tails.

`LOXO_REL_VS_ROPE_REPORT.md` gives proofs and tables. `lean/LoxoRelVsRope.lean` and `lean_replay.txt` cover formal results. `run_benchmark.py` produced `results.json`. `verify_exact_oracle.py` checks the data. See `README.md` for reproduction.

# Stability, recall and decode time

The centred recurrence stayed bounded in the stability gap. The diagonal state tracked two time scales more accurately. A small table solved all four retrieval tasks. Only the cycle simulator measures decode time here.

|Test|Candidate|Control|
|---|---:|---:|
|Offset 5, 512 tokens, step 15/8|Centred 929/1024|One-sided 820/1024|
|Tracking, same setting|Centred 857/1024|Diagonal 968/1024|
|Consensus, depth 64|Calibrated 3638/4096|Mean 4096/4096|
|Source, depth 64|Calibrated 2927/4096|Dense 4096/4096|
|Feedback agreement, lag 8|Safe 2131/4096|Replay 4096/4096|
|Joint retrieval, length 256|Order 2 1587/2048|Hybrid 2048/2048|
|Latest binding, length 256|Order 2 1788/2048|Pure 2036/2048|
|Seven stages, total ticks|Two credits 49965|Barrier 55522|

**Evidence.** The 16 paired seeds gave zero rejections in 1,988 two-sided sign tests. Even 16 wins give raw $p=1/32768$ and Holm $p=497/8192$. All score differences are descriptive.

**Stability.** For $b=ηΔt/χ>0$ and $x=Δt²Jλ/χ$, the centred interval is $0<x<4$ and the one-sided interval is $0<x<4-2b$. With positive friction the directed continuous condition is $Jχ(\Im μ)^2<η²\Re μ$. For $p+iq=Δt²Jμ/χ$, the centred sufficient condition is $4q²<b²p(4-p)$.

**Delay.** The limit is $τ_c=\arctan(η/(χω_c))/ω_c$ with $χ²ω_c^4+η²ω_c²=K²$ and $τ_c≥η/K$. At $K=4/25$, $η=1/10$, $χ=1$, it lies between 0.631488627830684 and 0.631488627830685 steps.

**Claims rejected.** Stable states did not guarantee better predictions. Damping changed the synchronous output. The aligned kernel error is bounded by $ρ^{p+1}/(1-ρ)$ times the absolute source mass divided by distance. Order 2 used 3,180 slots at length 256 against 510 dense slots and 14 for the exact table.

**Schedules.** For odd $M$ the unrestricted wavefront saves at least $(b-a)((M-1)q-M)$ ticks. Savings were 480, 960 and 1,440 against floors of 464, 944 and 1,424. One credit slowed all three pooled stochastic runs. Eight matched unrestricted time.

**Verification.** All 37 core-library proofs passed fresh replay with standard axioms. Both scripts agreed byte for byte in three modes. The [report](AVIAN_ML_SYNTHESIS_REPORT.md) gives the operator map, controls and cost assumptions.

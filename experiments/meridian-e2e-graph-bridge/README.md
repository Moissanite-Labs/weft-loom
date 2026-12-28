# Meridian

Meridian learns which graph operation an integer token calls for. It gives researchers a way to test whether a rule learnt on short examples still works on long inputs after weight compression.

Each training example contains a sequence and its answer. The trainer receives no action labels, carry trace or noise mask. Each task has its own fixed operations and randomly shuffled vocabulary. The experiment tests whether the learner can recover that vocabulary and reuse it at any length.

## What survived compression

At length 2,048, each of the two guarded settings returned all 8,000 answers correctly. Each cell below counts complete answers out of 2,000 per task across ten seeds. One wrong digit, endpoint or bit fails the whole answer.

| Method | Pointers | Permutations | Boundary | Addition |
| --- | ---: | ---: | ---: | ---: |
| Learned discrete routes | 2,000 | 2,000 | 2,000 | 2,000 |
| Guarded, 3 bits | 2,000 | 2,000 | 2,000 | 2,000 |
| Guarded, 4 bits | 2,000 | 2,000 | 2,000 | 2,000 |
| Uniform rounding, 3 bits | 217 | 23 | 451 | 0 |
| Uniform rounding, 4 bits | 644 | 16 | 1,087 | 0 |
| Soft routes | 2,000 | 2,000 | 2,000 | 2,000 |
| Attention | 210 | 4 | 130 | 0 |
| Multilayer perceptron | 146 | 2 | 128 | 0 |

A route is the action with the highest score. The margin is its lead over the best competing score. The smallest lead before compression was 6.6220. The largest absolute change in any score was 2.2301 at three bits and 0.8811 at four. Even if the leading score falls and a rival rises by that amount, the leader stays ahead.

The compressor chooses between W80, which shares a centre among several pairs, and a dictionary of signed pairs. The guard keeps the shared scoring weights intact and checks the margin over the whole vocabulary.

The complete files averaged 2.6000 and 3.6340 bits per parameter. These rates include the scoring weights and all storage needed to decode the other weights.

The controls matter here. Rounding after clipping the features also preserved every answer. So did giving the scoring weights their own rounding scale. The results show several ways to protect the decision. They give no evidence that the chosen compression method is uniquely necessary or that soft routing fails at 2,048 tokens.

## Reproduce the run

The package uses a local C++17 compiler with address and undefined behaviour checks, Python 3.10 or newer with NumPy, and the 4.37.1 Lean toolchain with its independent checker. The script uses local tools and removes its temporary build directory on exit. It can read NumPy from an existing wheel cache.

```
./reproduce.sh
```

This retrains all four methods on 200 examples per task and seed, evaluates 24 settings, checks the saved weights and reruns the proofs. It prints fresh timings. Timings vary with host load. The byte comparisons assume the same random sampling and floating point routines as the original build. Other standard libraries can generate different draws from the same seed.

For one prediction, the following command reads a saved three-bit file. It accepts one sequence per line. The last argument can also be `batch`.

```
./reproduce.sh predict results/models/addition_0_3.mrd 3 stream <<'END'
0 1 2 3
END
```

The answer is `7 6 3 0`. In this vocabulary, token 0 adds 8 and 9. Token 1 emits nothing. Token 2 adds 0 and 5 with the incoming carry, then token 3 adds 1 and 2. The final zero gives the outgoing carry.

## Scope of the certificate

The proof covers every word over a checked vocabulary. It includes 120 finite checks, one per task, seed and stored precision. The checker proves that the winner in every score row is unique and agrees with the reference action. A separate induction lifts agreement to every output and final state, including on empty input.

The reference actions describe a finite benchmark. The tokens for addition hide pairs of aligned digits, and the graph tasks use four or five vertices. The learner has no way to infer the meaning of an unseen token or to invent a new primitive. The proof assumes a correct implementation of the chosen operations. Independent numerical tests connect the stored weights to the verified score tables.

[Specification and results](SPECIFICATION.md) gives the training equations, exact failure counts, storage layout and timing protocol. The [score tables](results/scores.csv) and [per-seed trials](results/accuracy.csv) allow a separate audit.

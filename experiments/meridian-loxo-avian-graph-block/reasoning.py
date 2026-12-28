"""Length sweep. Only the short S5 decoder and a sensitivity control are fitted."""
import csv
from itertools import permutations
from pathlib import Path
import numpy as np
import avian
import block
import graph
from native import Native

S5 = np.array(list(permutations(range(5))), dtype=np.int32)
SEED = 424242


def require(cond, name):
    if not cond:
        raise AssertionError(name)


def fit_decoder(rng):
    """Learn an unknown symbol dictionary from supervised prefix states at length 16."""
    alphabet = rng.permutation(S5)
    ids = rng.permutation(np.tile(np.arange(120), 8)).reshape(-1, 16)
    before, after = [], []
    for row in ids:
        q = np.arange(5)
        for token in row:
            before.append(q)
            q = alphabet[token][q]
            after.append(q)
    # Cross-entropy over 5 output states for each (token, previous state).
    w = np.zeros((120, 5, 5))
    data = (ids.ravel()[:, None], np.asarray(before))
    labels = np.eye(5)[after]
    for _ in range(32):
        logits = w[data]
        score = np.exp(logits - logits.max(-1, keepdims=True))
        grad = score / score.sum(-1, keepdims=True) - labels
        np.add.at(w, data, -.125*grad)
    learned = w.argmax(-1).astype(np.int32)
    require(np.array_equal(learned, alphabet), "decoder did not recover all symbols")
    return alphabet, learned


def compare(job, expected, native, valid=True):
    a, b = graph.execute(job), graph.execute(job, native)
    for trace in (a, b):
        require(np.array_equal(trace.exact, expected), type(job).__name__)
        require(np.all(trace.valid == valid), "certificate")
    require(np.array_equal(a.features, b.features), "feature mismatch")
    return int(np.array_equal(a.exact, expected) and np.array_equal(b.exact, expected))


def trial(n, rng, alphabet, learned, native):
    order = rng.permutation(n)
    h = n//2 + 3
    table, answer = np.empty((2, n), dtype=np.int32)
    table[order], answer[order] = np.roll(order, -1), np.roll(order, -h)
    ptr = compare(graph.Pointers(table, h), answer, native)

    # The reference walks five independent labels through the original alphabet.
    tokens = rng.integers(120, size=n)
    reference = np.empty((n, 5), dtype=np.int32)
    state = np.arange(5)
    for i, token in enumerate(tokens):
        state = alphabet[token][state]
        reference[i] = state
    word = graph.Word(learned[tokens])
    s5 = compare(word, reference, native)

    # Boundary of a subset of a random cycle. Complement adds its fundamental cycle.
    e = np.column_stack((order, np.roll(order, -1)))
    x = rng.integers(2, size=n, dtype=np.int32)
    b = np.empty_like(x)
    b[order] = x ^ np.roll(x, 1)
    chain = compare(graph.Chain(e, x, b), b, native)
    flip = compare(graph.Chain(e, 1-x, b), b, native)
    j = int(rng.integers(n))
    x[j] ^= 1
    altered = b.copy()
    altered[e[j]] ^= 1
    bad = compare(graph.Chain(e, x, b), altered, native, False)

    ab = rng.integers(10, size=(n, 2), dtype=np.int32)
    if n % 17 == 0:
        ab[:, 0], ab[:, 1], ab[0, 1] = 9, 0, 1
    # Independent integer oracle, including zero high digit.
    a, c = (int(bytes(col[::-1].astype(np.uint8)+48)) for col in ab.T)
    ref = np.frombuffer(str(a+c).zfill(n+1).encode(), np.uint8)[::-1]-48
    carry = compare(graph.Digits(ab), ref, native)

    if n & (n-1) == 0:
        # Exercise both integrated paths, including gradient-independent exact lane.
        src, p, z = avian.neighbors(n), block.initialize(8), rng.normal(size=(n,8))
        y, trace = block.run(z, word, src, p)
        f, buffers = native.prepare_word(z, src, word.steps, trace.valid, p)
        require(np.max(abs(y-f())) < 1e-10 and np.array_equal(buffers[-3], reference),
                "integrated S5 block")
    return ptr, s5, chain, flip, bad, carry


def controls(n):
    # Fixed query reads two words with the same bag, distinct ordered products.
    i = np.arange(5)
    a, b = i[[1,0,2,3,4]], i[[0,2,1,3,4]]
    require(not np.array_equal(a[b], b[a]), "noncommutation")
    # Sum after sorting identical symbol multisets to avoid roundoff tie-breaking.
    words = np.zeros((2,n), dtype=int)
    words[:, :2] = [[1,2],[2,1]]
    ordered = np.sort(words, axis=1)
    logits = np.array([0.,1.,-1.])[ordered]
    weights = np.exp(logits)
    values = np.stack((i,a,b))[ordered]
    summary = (values*weights[...,None]).sum(1)/weights.sum(1)[:,None]
    require(np.array_equal(summary[0], summary[1]), "bag collision")
    recovered = [graph.execute(graph.Word(np.stack((i,a,b))[row])).exact[-1] for row in words]
    require(np.array_equal(recovered, np.stack((b[a],a[b]))), "ordered pair")
    # Copy a first sign with one location-biased softmax and fixed +/-1 values.
    # Smallest integer attention odds hitting +1/3 on the L=16 hard positive.
    odds = next(k for k in range(1,100) if 3*(k-15) >= k+15)
    logit = np.zeros(n)
    logit[0] = np.log(odds)
    w = np.exp(logit)/np.exp(logit).sum()
    positive = float(2*w[0]-1)
    return dict(bag_pair_max_correct=1, copy_correct_of_2=1+int(positive>0),
                copy_positive_score=positive, first_weight=float(w[0]))


def main(out):
    rng, native = np.random.default_rng(SEED), Native()
    alphabet, learned = fit_decoder(rng)
    sweep = []
    counts = np.zeros(6, dtype=int)
    rows = []
    for n in range(16, 4097):
        runs = 8 if n & (n-1) == 0 else 1
        successes = np.sum([trial(n, rng, alphabet, learned, native)
                            for _ in range(runs)], axis=0)
        counts += successes
        sweep.append((n, runs, *successes))
        if n & (n-1) == 0:
            rows.append(dict(end=n, instances_cumulative=int(counts[0]), trials_at_end=runs,
                             **controls(n)))
    with (out/"sweep.csv").open("w") as f:
        writer = csv.writer(f, lineterminator="\n")
        writer.writerow(("length","trials","pointer","s5","boundary","cycle_flip","rejected","carry"))
        writer.writerows(sweep)
    with (out/"reasoning.csv").open("w") as f:
        writer = csv.DictWriter(f, fieldnames=rows[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    print("seed", SEED, "lengths", 4081, "S5 learned entries", learned.size)
    print("full matches for pointer, S5, boundary, cycle flip, rejection, decimal:", *counts)
    print("All comparisons passed in NumPy and C++.")


if __name__ == "__main__":
    import sys
    main(Path(sys.argv[1]))


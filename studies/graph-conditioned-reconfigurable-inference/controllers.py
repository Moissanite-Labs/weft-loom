"""Controllers emit decisions before the independent judge receives a trace."""
from random import Random
from graph_interpreter import (blocks, term, sense, require, encode, digest,
                               closure, check_closure)
from exact_checker import accepts, check_template

BASE = "44fa0e1ca84e6639620a5583bb90e6d4ca841bcdb0b8fd65d5c9033a5d2cce27"
FIXED = {"fixed_frozen", "fixed_adapt"}
TAPE = {"retrieval_matched", "fixed_extra_budget"}
ADAPT = {"fixed_adapt", "topology_plus_adapt"}
SEARCH = {"graph_only_exact", "neural_policy_checker"}
NO_FIT = {"graph_only_exact", "retrieval_matched", "oracle_frozen"}


def features(tok):
    s, a, b = tok
    return tuple(float(i == s) for i in range(4)) + (float(a), float(b))


def linear(weights, x, costs):
    # No fused multiply-add. Six features cost six multiplies and five adds.
    costs["flops"] += len(weights)*(2*len(x)-1)
    scores = []
    for w in weights:
        z = w[0]*x[0]
        for i in range(1, len(x)):
            z += w[i]*x[i]
        scores.append(z)
    return scores


def fit(data, epochs, start=None):
    w = [[0.0]*6 for _ in range(4)] if start is None else [r[:] for r in start]
    cost = dict(flops=0, updates=0, labelled_tokens=0)
    for _ in range(epochs):
        for tokens, targets in data:
            for tok, truth in zip(tokens, targets):
                cost["labelled_tokens"] += 1
                x = features(tok)
                scores = linear(w, x, cost)
                guess = max(range(4), key=scores.__getitem__)
                if guess != truth:
                    for i, v in enumerate(x):
                        w[truth][i] += v
                        w[guess][i] -= v
                    cost["updates"] += 1
                    cost["flops"] += 12
    return w, cost


def skill_features(key):
    return tuple(float(i == key) for i in range(4))+(1.0,)


def update(adapter, key, pair):
    cost = dict(flops=0)
    x = skill_features(key)
    scores = linear(adapter, x, cost)
    for i, row in enumerate(adapter):
        residual = (float(i % 4 == pair[i//4])-scores[i])*0.5
        for j, v in enumerate(x):
            row[j] += residual*v
        cost["flops"] += 2+2*len(x)
    return cost["flops"]


def proof_search(classes, arm, m):
    """AND over the two subgoals, OR over the still legal root rules.

    A candidate is a redex with the lowest priority, rightmost on ties.
    A failed root does not invalidate the premise. Children are independent.
    """
    proof = []
    def decompose(lo, hi, slot):
        if lo == hi:
            return
        # The neural scores have already ranked and certified the leaf rules.
        roots = list(range(lo, hi))
        if arm == "neural_policy_checker":
            roots.reverse()
        for j in roots:
            m["root_trials"] += 1
            m["search_checks"] += 1
            legal = True
            for p in range(lo, hi):
                m["priority_comparisons"] += 1
                if classes[p] < classes[j] or (classes[p] == classes[j] and p > j):
                    legal = False
                    m["failed_roots"].append((lo, hi, j, p))
                    break
            if legal:
                decompose(lo, j, slot)
                decompose(j+1, hi, slot+1)
                proof.append((slot, classes[j]))
                return
        raise ValueError("no legal root")
    decompose(0, len(classes), 0)
    return proof


def compile_pairs(classes, arm, rng, meter):
    if arm in SEARCH:
        return proof_search(classes, arm, meter)
    pending = list(classes)
    plan = []
    while pending:
        if arm in FIXED:
            i = 0
        elif arm == "random_frozen":
            i = rng.randrange(len(pending))
        else:
            i = pending.index(max(pending))
            meter["priority_comparisons"] += len(pending)-1
        plan.append((i, pending.pop(i)))
    return plan


def meter():
    return dict(flops=0, proposals=0, search_checks=0, lookup_comparisons=0,
                priority_comparisons=0, rejected=[], acquired=0, reused=0,
                unsigned=0, route_integer_ops=0, failed_roots=[], root_trials=0)


def learn_skill(arm, adapter, key, pair, cache, book):
    """Write once at demonstration time. No query outcomes enter this function."""
    require(key == len(book) and all(0 <= i < 4 for i in pair), "invalid lesson")
    book[key] = pair
    cost = meter()
    if arm in ADAPT:
        cost["flops"] = update(adapter, key, pair)
    if arm == "persisted" or arm in SEARCH:
        plan = compile_pairs(pair, arm, None, cost)
        require(check_template(pair, plan), "invalid composite")
        cost["search_checks"] += 1
        cache[key] = plan
        cost["acquired"] = 1
    return dict(cost=cost, key=key, plan=cache.get(key), adapter=digest(adapter),
                memory_bytes=len(encode((cache, book, adapter))))


def lookup(tok, examples, m):
    # Hamming distance on all observed primitive exemplars. A symbol mismatch
    # outweighs both nuisance bits. No evaluated answer can be retrieved.
    candidates = []
    for ts, ys in examples:
        for t, y in zip(ts, ys):
            d = 3*int(t[0] != tok[0])+int(t[1] != tok[1])+int(t[2] != tok[2])
            candidates.append((d, y))
    m["lookup_comparisons"] += 3*len(candidates) + len(candidates)-1
    m["route_integer_ops"] += 3*len(candidates)
    return min(candidates, key=lambda p: p[0])[1]


def classify(task, arm, weights, facts, examples, m):
    tokens = task["tokens"]
    for s, k, trusted in task.get("claims", ()):
        m["lookup_comparisons"] += 1
        if not trusted:
            m["unsigned"] += 1
            continue
        require(accepts(facts, s, k), "inconsistent trusted context")
    outputs = []
    for j, tok in enumerate(tokens):
        if arm == "retrieval_matched":
            outputs.append(lookup(tok, examples, m))
            m["proposals"] += 1
            continue
        if arm == "graph_only_exact":
            choices = range(4)
        else:
            scores = linear(weights, features(tok), m)
            # Selection sort has an input-independent six score comparisons.
            pending = list(range(4))
            choices = []
            while pending:
                m["priority_comparisons"] += len(pending)-1
                best = max(pending, key=scores.__getitem__)
                choices.append(best)
                pending.remove(best)
        for k in choices:
            m["proposals"] += 1
            if arm in SEARCH:
                m["search_checks"] += 1
                if not accepts(facts, tok[0], k):
                    m["rejected"].append((j, k))
                    continue
            outputs.append(k)
            break
        else:
            raise ValueError("unsupported symbol")
    return tuple(outputs)


def oracle_plan(task, truth):
    # Only the oracle receives the reference tree. Emit postorder live gaps.
    if task["group"] == "joint":
        return list(truth)
    def post(tree, pos):
        if type(tree) is int:
            return []
        k, l, r = tree
        return post(l, pos)+post(r, pos+1)+[(pos, k)]
    return post(truth, 0)


def predict(task, arm, seed, idx, weights, facts, examples, book, cache, adapter,
            cap, oracle=None):
    rng = Random(seed*100000+idx)
    group = task["group"]
    m = meter()
    if group == "cut":
        # Precommit before the cue for every static graph.
        lane = None
        if arm in FIXED or arm == "fixed_extra_budget":
            lane = 0
        if arm == "random_frozen":
            lane = Random(seed).randrange(8)
        def select(cue):
            m["proposals"] += 1
            if lane is not None:
                return lane
            m["route_integer_ops"] += 2
            return (cue+1) % 8
        return sense(task["a"], task["b"], task["sensors"], select, cap), m
    if arm == "oracle_frozen":
        plan = oracle_plan(task, oracle)
    else:
        ks = classify(task, arm, weights, facts, examples, m)
        if group == "joint":
            plan = list(ks)
            if arm == "random_frozen":
                rng.shuffle(plan)
            elif arm not in FIXED:
                # Insertion order is part of the intervention.
                for j in range(1, len(plan)):
                    while j > 0:
                        m["priority_comparisons"] += 1
                        if plan[j-1] <= plan[j]:
                            break
                        plan[j-1], plan[j] = plan[j], plan[j-1]
                        j -= 1
        elif group == "stream":
            key = task["key"]
            if arm in ADAPT:
                a = linear(adapter, skill_features(key), m)
                pair = tuple(max(range(4), key=lambda j: a[i+j]) for i in (0, 4))
                m["priority_comparisons"] += 6
                m["proposals"] += 2
                plan = compile_pairs(pair, arm, rng, m)
            elif key in cache:
                plan = cache[key]
                m["reused"] += 1
                m["lookup_comparisons"] += 1
            else:
                m["lookup_comparisons"] += 1
                plan = compile_pairs(book[key], arm, rng, m)
            plan = plan+[(0, ks[0])]
        else:
            plan = compile_pairs(ks, arm, rng, m)
    if group == "joint":
        log = blocks(task["x"], plan, cap)
    else:
        log = term(task["x"], plan, arm in TAPE, cap)
    require(m["proposals"] <= 24, "controller limit")
    return log, m


def negative_search(facts, arm, weights):
    """Goal-directed rule proposals for a missing premise, then finite closure."""
    require(arm in SEARCH, "search arm")
    rules = [((f"fact{s}",), f"class{s}:{k}") for s, k in facts.items()]
    rules += [(("class0:"+str(facts[0]), "fact4"), "goal")]
    seeds = [f"fact{s}" for s in facts]
    m = meter()
    try:
        classify({"tokens": ((4, 1, 1),)}, arm, weights, facts, (), m)
    except ValueError as ex:
        require(str(ex) == "unsupported symbol", "unexpected exception")
    else:
        raise ValueError("invented premise")
    cert = closure(seeds, rules)
    check_closure(seeds, rules, "goal", cert, False)
    return dict(facts=seeds, rules=rules, certificate=cert, cost=m)

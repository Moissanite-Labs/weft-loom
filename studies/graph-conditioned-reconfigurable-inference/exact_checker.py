"""Specification side. No execution engine, fitted weights or planner imports."""


def apply_rule(k, a, b):
    if k == 0:
        return a+b
    if k == 1:
        return a-b
    if k == 2:
        return a+a+b
    if k == 3:
        return b-a if b > a else 0
    raise ValueError("no such deduction")


def parse(values, labels):
    """Rightmost minimum is the root. The tree includes leaf identities."""
    def subtree(i, j):
        if i == j:
            return values[i], i
        root = min(range(i, j), key=lambda p: (labels[p], -p))
        x, left = subtree(i, root)
        y, right = subtree(root+1, j)
        k = labels[root]
        return apply_rule(k, x, y), (k, left, right)
    return subtree(0, len(labels))


def vector(k, v):
    a, b, c, d = v
    if k == 0:
        return a, max(b+a, 0), c, d
    if k == 1:
        return a, b, max(b+c, 0), d
    if k == 2:
        return a, b, c, max(d+c, 0)
    if k != 3:
        raise ValueError("invalid block")
    return a, b, c, max(d-c, 0)


def labels_for(task, facts, memory):
    if task["group"] == "cut":
        return ()
    if task["group"] == "stream":
        return memory[task["key"]] + (facts[task["tokens"][0][0]],)
    return tuple(facts[t[0]] for t in task["tokens"])


def reference(task, labels):
    if task["group"] == "cut":
        addr = (task["a"] + task["b"]) % 8
        return task["sensors"][(addr+1) % 8], None
    if task["group"] == "joint":
        value = task["x"]
        for k in sorted(labels):
            value = vector(k, value)
        return value, tuple(sorted(labels))
    if task["group"] == "stream":
        v, tree = parse(task["x"][:3], labels[:2])
        return apply_rule(labels[2], v, task["x"][3]), (labels[2], tree, 3)
    return parse(task["x"], labels)


def certify(task, labels, log):
    """Check every step, including its parent values. Return answer and proof separately."""
    target, tree = reference(task, labels)
    hit = log["complete"] and log["answer"] == target
    if not log["complete"]:
        return False, False, 0
    calls = log["calls"]
    checks = len(calls) + 1
    if task["group"] == "cut":
        (args, cue, _, _), (read, v, _, _) = calls
        ok = (args == (task["a"], task["b"], 0) and cue == task["a"]+task["b"]
              and read[0] == task["sensors"] and read[1] != cue % 8
              and read[0][read[1]] == v == log["answer"] and log["variant"] == [2, 1, 0])
        return hit, hit and ok, checks
    if len(calls) != len(labels):
        return hit, False, checks
    if task["group"] == "joint":
        v = task["x"]
        good = True
        for k, (args, out, _, _) in zip(tree, calls):
            good &= args == (v, k)
            v = vector(k, v)
            good &= out == v
        return hit, hit and good, checks
    # Derivation trees are reconstructed from actual wires or from tape operations.
    x = task["x"]
    wires = {"x"+str(i): (v, i) for i, v in enumerate(x)}
    tape = list(wires.values())
    tape_mode = "t" in log["inputs"]
    last = "t"
    ok = len(log["graph"]) == len(calls)
    for edge, (args, y, _, _) in zip(log["graph"], calls):
        k = args[2]
        if tape_mode:
            pos = args[1]
            if not 0 <= pos < len(tape)-1:
                return hit, False, checks
            (a, left), (b, right) = tape[pos:pos+2]
            ok &= (edge["name"] == "reduce" and edge["src"][0] == last and
                   args[0] == tuple(t[0] for t in tape)+(0,)*(7-len(tape)))
        else:
            (a, left), (b, right) = [wires[r] for r in edge["src"][:2]]
            ok &= edge["name"] == "unit" and args[:2] == (a, b)
        step = (apply_rule(k, a, b), (k, left, right))
        last = edge["dst"]
        if tape_mode:
            tape[pos:pos+2] = [step]
            ok &= y == tuple(t[0] for t in tape)+(0,)*(7-len(tape))
        else:
            ok &= y == step[0]
            wires[last] = step
    got = tape[0] if tape_mode else wires[last]
    return hit, hit and ok and log["goal"] == last and got == (target, tree), checks


def accepts(facts, token, candidate):
    return type(candidate) is int and token in facts and facts[token] == candidate


def check_template(pair, plan):
    """Symbolic two-unit identity, independent of any demonstration values."""
    a, b = pair
    return tuple(plan) == (((1, b), (0, a)) if b > a else ((0, a), (0, b)))

"""Exact operations on the record language. Costs count abstract events."""
from collections import deque, namedtuple
from data import (ADD, LOOP, BIND, ASK, POS, NEG, SOFT, LINK, ZERO, ONE,
                  WORD0, WORD1, PLUS, sign)

Answer = namedtuple("Answer", "value ok reason work distance")


class Quotient:
    def __init__(self):
        self.parent = {}
        self.work = 0

    def find(self, a):
        self.work += 1
        while self.parent.get(a, a) != a:
            a = self.parent[a]
            self.work += 2
        return a

    def merge(self, a, b):
        x, y = self.find(a), self.find(b)
        if x != y:
            self.parent[x] = y
            self.work += 1


def consistent(adj, modulus):
    """Check every component, including edges outside the query path."""
    pot, work = {}, 0
    for root in adj:
        work += 1
        if root in pot:
            continue
        stack = [root]
        pot[root] = 0
        work += 2
        while stack:
            a = stack.pop()
            work += 2
            for b, d in adj[a]:
                work += 4
                v = (pot[a] + d) % modulus
                if b in pot:
                    work += 1
                    if pot[b] != v:
                        return False, work
                else:
                    stack.append(b)
                    pot[b] = v
                    work += 2
    return True, work


def shortest(adj, start, target, modulus):
    """BFS on unit lengths with a modular path value."""
    todo = deque([(start, 0, 0)])
    seen = {start}
    work = 2
    while todo:
        u, d, p = todo.popleft()
        work += 2
        if u == target:
            return d, p, work
        work += 1
        for v, e in adj.get(u, ()):
            work += 1
            if v not in seen:
                todo.append((v, d+1, (p+e) % modulus))
                seen.add(v)
                work += 5
    return -1, 0, work


def solve(packet, decoded=None, certify=True):
    raw, cues = packet
    work = 4
    if len(raw) < 6 or len(raw) % 3 or len(cues)*3 != len(raw):
        return Answer(1, False, "syntax", work, -1)
    start, target, tag = raw[:3]
    legal = start < 26 and target < 26 and tag in (ADD, LOOP, BIND, ASK)
    rows = [raw[i:i+3] for i in range(3, len(raw), 3)]
    work += 1 + 2*len(rows)
    q = Quotient()
    if tag == BIND:
        for a, b, op in rows:
            work += 3
            legal &= max(a, b) < 26 and (op == LINK or (op in (ZERO, ONE) and a == b))
            if op == LINK:
                q.merge(a, b)
        labels = {}
        valid = True
        for a, b, op in rows:
            work += 1
            if op != LINK:
                root = q.find(a)
                work += 3
                if certify and root in labels and labels[root] != op:
                    valid = False
                labels[root] = op
        t = q.find(start)
        closed = t in labels and start == target
        if certify:
            for a, b, op in rows:
                closed &= q.find(a) in labels
                work += 1
        reason = "syntax" if not legal or not closed else "conflict" if not valid else "pass"
        return Answer(1 if labels.get(t) == ONE else -1, reason == "pass",
                      reason, work + q.work + 4, -1)

    if tag == LOOP:
        # This is a measurement. A negative product is a legitimate answer.
        nxt, ends = {}, set()
        legal &= start == target
        for a, b, op in rows:
            work += 7
            legal &= max(a, b) < 26 and op in (POS, NEG) and a not in nxt and b not in ends
            nxt[a] = (b, 1 if op == POS else -1)
            ends.add(b)
        x, value = start, 1
        for _ in rows:
            work += 3
            if x not in nxt:
                break
            x, e = nxt.pop(x)
            value *= e
        legal &= x == start and not nxt
        return Answer(value, legal, "pass" if legal else "syntax", work+3, len(rows))

    adj, forward = {}, {}
    mod = 5 if tag == ADD else 2
    legal &= start != target
    for j, (a, b, op) in enumerate(rows):
        work += 11
        legal &= max(a, b) < 26
        if tag == ADD:
            legal &= PLUS <= op < PLUS+5
            d = op - PLUS
        else:
            legal &= op in (NEG, POS, SOFT)
            if op == SOFT:
                work += 2
                e = decoded[j] if decoded is not None else sign(cues[j+1][0])
                legal &= e in (-1, 1)
                d = int(e < 0)
            else:
                d = int(op in (NEG, WORD1, 31, 45))
        adj.setdefault(a, []).append((b, d))
        adj.setdefault(b, []).append((a, -d))
        forward.setdefault(a, []).append((b, d))
    dist, p, scans = shortest(forward if tag == ADD else adj, start, target, mod)
    work += scans + 5
    if dist < 0:
        # A permissive reader uses the first visible local relation.
        p = next(iter(forward.values()))[0][1]
        work += 2
    value = (1 if p in (1, 4) else -1) if tag == ADD else (1 if p == 0 else -1)
    valid = True
    if certify and legal:
        valid, checks = consistent(adj, mod)
        work += checks
    reason = "syntax" if not legal or dist < 0 else "conflict" if not valid else "pass"
    return Answer(value, reason == "pass", reason, work, dist)

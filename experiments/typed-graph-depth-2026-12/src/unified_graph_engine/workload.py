"""Fixed evaluation cases. Expected labels come from construction, never traversal."""

import random
from dataclasses import dataclass, replace

from .memory import Edge

SEED = 819603
PROSE = (
    "Explain why a steel spoon feels cold in a warm kitchen.",
    "Write a short note to a neighbour asking to borrow a garden rake.",
    "Describe a morning train ride through the mountains in 80 words.",
    "How can I dry fresh basil without an oven?",
    "Write a paragraph about how cicadas sound after sunset.",
    "Draft an invitation to a Saturday book exchange.",
    "Write a Python generator for positive triangular numbers.",
    "How does a JavaScript closure capture a local variable?",
    "Write a Rust function that returns the last nonempty line in a string.",
    "Write SQL to group completed jobs by month.",
    (
        "Change only the default size to 12. Copy the entire code exactly otherwise.\n"
        "def chunks(sequence, size=8):\n    for start in range(0, len(sequence), size):\n"
        "        yield sequence[start:start + size]\n"
    ),
    (
        "Repeat this code with the function renamed to total. Keep the body unchanged.\n"
        "def cost(prices, quantities):\n    return sum(price * quantity for price, quantity in zip(prices, quantities))\n"
    ),
)


@dataclass(frozen=True)
class Case:
    regime: str
    edges: tuple = ()
    start: str = ""
    relations: tuple = ()
    options: tuple = ()
    target: int = -1
    kind: str = ""
    prose: str = ""
    edit: tuple = ()

    @property
    def check(self):
        return self.regime == "R2"

    def facts(self):
        return [
            " ".join((a, ("!" if p < 0 else "") + r, b)) for a, r, b, p, _ in self.edges
        ]

    def question(self):
        if self.check:
            return (
                "Is there any contradiction? A consistent, B contradiction. "
                "owns is single-valued, before is a strict order, allows and denies exclude each other, ! negates."
            )
        return (
            f"From {self.start}, follow "
            + ", then ".join(self.relations)
            + ". Which endpoint?"
        )

    def prompt(self):
        if self.prose:
            return self.prose
        choices = " ".join(f"{chr(65 + i)}={v}" for i, v in enumerate(self.options))
        return "\n".join(
            [
                "Facts (source relation target):",
                *self.facts(),
                self.question(),
                choices,
                "Reply with one letter.",
            ]
        )

    def rename(self, seed):
        rng = random.Random(seed)
        keys = sorted(
            {s for e in self.edges for s in (e.head, e.tail)} | set(self.options)
        )
        mapping = dict(
            zip(keys, [f"Z{i}" for i in rng.sample(range(1000000, 9999999), len(keys))])
        )

        def swap(e):
            return e._replace(head=mapping[e.head], tail=mapping[e.tail])

        return replace(
            self,
            edges=tuple(map(swap, self.edges)),
            start=mapping.get(self.start, ""),
            options=tuple(map(mapping.get, self.options)),
            edit=tuple(map(swap, self.edit)),
        )


def scramble(edges, seed):
    rng = random.Random(seed)
    result = list(edges)
    # A switch keeps both endpoint degree sequences. Reject parallel facts.
    for _ in range(8 * len(edges)):
        i, j = rng.sample(range(len(edges)), 2)
        a, b = result[i], result[j]
        c, d = a._replace(tail=b.tail), b._replace(tail=a.tail)
        if (
            a.head != b.head
            and a.tail != b.tail
            and c.head != c.tail
            and d.head != d.tail
            and all(e[:4] not in (v[:4] for v in result) for e in (c, d))
        ):
            result[i], result[j] = c, d
    return tuple(result)


def cases():
    rng = random.Random(SEED)
    pool = iter(rng.sample(range(1000000, 9999999), 5000))

    def nodes():
        return [f"Q{next(pool)}" for _ in range(20)]

    chunks = []
    for k in range(1, 6):
        for j in range(16 + (4 if k in (3, 4) else 0)):
            x = nodes()
            rel = tuple(rng.choice(("red", "blue", "green")) for _ in range(k))
            chain = [Edge(x[i], r, x[i + 1]) for i, r in enumerate(rel)]
            distract = [Edge(x[7 + i], rng.choice(rel), x[8 + i]) for i in range(10)]
            distract.append(
                Edge(x[0], next(r for r in ("red", "blue") if r != rel[0]), x[7])
            )
            options = [x[k], x[18], *rng.sample(x[7:18], 6)]
            rng.shuffle(options)
            edges = chain + distract
            rng.shuffle(edges)
            dynamic = j >= 16
            case = Case(
                "R3" if dynamic else "R1",
                tuple(edges),
                x[0],
                rel,
                tuple(options),
                options.index(x[k]),
            )
            group = [case]
            if dynamic:
                a = chain[-1]
                b = a._replace(tail=x[18], epoch=1)
                group.append(
                    replace(
                        case,
                        edges=tuple(b if e == a else e for e in edges),
                        target=options.index(x[18]),
                        edit=(a, b),
                    )
                )
            chunks.append(group)
    for kind in ("cycle", "function", "exclusion", "polarity"):
        for k in (2, 3, 4):
            for bad in (0, 1):
                for _ in range(2):
                    x = nodes()
                    edges = [Edge(x[i], "before", x[i + 1]) for i in range(k - 1)]
                    v = x[k - 1]
                    other = v if bad else x[6]
                    if kind == "cycle":
                        edges.append(Edge(v, "before", x[0] if bad else x[6]))
                    if kind == "function":
                        edges.extend((Edge(v, "owns", x[7]), Edge(other, "owns", x[8])))
                    if kind == "exclusion":
                        edges.extend(
                            (Edge(v, "allows", x[7]), Edge(other, "denies", x[7]))
                        )
                    if kind == "polarity":
                        edges.extend(
                            (Edge(v, "red", x[7]), Edge(other, "red", x[7], -1))
                        )
                    edges.extend(
                        Edge(x[i], "owns" if i % 2 else "before", x[i + 1])
                        for i in range(9, 18)
                    )
                    rng.shuffle(edges)
                    chunks.append([Case("R2", tuple(edges), target=bad, kind=kind)])
    chunks.extend([Case("R4", prose=p)] for p in PROSE)
    rng.shuffle(chunks)
    return [q for group in chunks for q in group]

"""The same proof and dispatch functions serve both neural backends."""

from time import perf_counter_ns

from .memory import Memory, route
from .workload import scramble


def solve(store, start, relations, check=False):
    if check:
        return store.cert.C, store.cert.path
    if store.cert.C:
        return None, store.cert.path
    paths = store.compose(start, relations)
    if len(paths) != 1:
        return None, ()
    return next(iter(paths.items()))


def lexical(q, model, budget):
    words = set(q.question().replace(",", "").split())
    facts = sorted(q.facts(), key=lambda x: -len(set(x.split()) & words))
    return model.tokenizer.decode(
        model.tokens("\nNotes:\n" + "\n".join(facts))[:budget],
        skip_special_tokens=False,
    )


class Engine:
    def __init__(self, model, arm, random_mask=()):
        self.model, self.arm, self.mask = model, arm, random_mask
        self.active = None

    def run(self, q, i):
        arm = self.arm
        seed = 405000 + i - bool(q.edit)
        if arm == "rename":
            q = q.rename(seed)
        start = perf_counter_ns()
        use = False
        if arm == "random":
            use = self.mask[i]
        elif arm not in "ABC":
            use = route(
                len(q.relations), ood=q.start.startswith(("Q", "Z")), check=q.check
            )
        ns = perf_counter_ns() - start
        evidence = pred = update = None
        proof = ()
        if arm == "C" and not q.prose:
            evidence = lexical(q, self.model, 96)
        elif use:
            if arm.startswith("S"):
                edges = scramble(q.edges, seed + 10000 * int(arm[1:]))
                if q.edit:
                    # Relabel the unique affected tail in the switched graph.
                    store = self.active
                    old, new = q.edit
                    changed = next(
                        e for e in store.clauses.values() if e.tail == old.tail
                    )
                    update = store.edit(
                        [(changed, changed._replace(tail=new.tail, epoch=1))],
                        len(q.relations),
                    )
                else:
                    store = Memory(edges)
            elif q.edit and self.active is not None:
                store = self.active
                update = store.edit([q.edit], len(q.relations))
            else:
                store = Memory(q.edges)
            self.active = store
            if not q.prose:
                answer, proof = solve(store, q.start, q.relations, q.check)
                pred = (
                    answer
                    if q.check
                    else (q.options.index(answer) if answer in q.options else -1)
                )
                label = chr(65 + pred) if pred >= 0 else "unknown"
                evidence = (
                    f"\nCertificate {store.cert.reason or 'consistent'}. Answer {label}.\n"
                    + "\n".join(
                        f"{a} {'!' if p < 0 else ''}{r} {b}" for a, r, b, p, _ in proof
                    )
                )
        else:
            self.active = None
        mode = "turbo" if arm == "A" else "suffix-pld"
        labels = "" if q.prose else ("AB" if q.check else "ABCDEFGH")
        row = self.model.infer(q.prompt(), labels, mode, evidence)
        neural = row.get("choice")
        if labels and arm == "D":
            support = sum(x > 0 for x in row["scores"])
            retry = route(
                len(q.relations), check=q.check, support=support, margin=row["margin"]
            )
            row.update(positive_support=support, checkpoint=retry)
            if retry and not use:
                store = Memory(q.edges)
                answer, proof = solve(store, q.start, q.relations, q.check)
                pred = q.options.index(answer) if answer in q.options else -1
                use = True
        if pred is None:
            pred = neural
        row.update(
            i=i,
            regime=q.regime,
            order=len(q.relations),
            kind=q.kind,
            target=q.target,
            pred=pred,
            dispatch=use,
            proof=proof,
            edit=update,
            post=bool(q.edit),
            router_ns=ns,
            budget=96 if evidence is not None else 0,
        )
        return row

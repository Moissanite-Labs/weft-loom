import random
import sys
import unittest
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))

from unified_graph_engine.engine import solve
from unified_graph_engine.memory import Edge, Memory, route
from unified_graph_engine.workload import cases, scramble


def arc(a, b, r="before", epoch=0):
    return Edge(str(a), r, str(b), 1, epoch)


class GraphTests(unittest.TestCase):
    def test_breadth_first(self):
        g = Memory(
            [arc(0, 1), arc(1, 2), arc(0, 3), arc(3, 2), arc(2, 4), arc(0, 4, "other")]
        )
        self.assertEqual(
            g.shortest("0", "4", "before"), (arc(0, 1), arc(1, 2), arc(2, 4))
        )
        self.assertIsNone(g.shortest("0", "4", "before", 2))
        self.assertEqual(g.shortest("0", "4"), (arc(0, 4, "other"),))
        self.assertEqual(g.shortest("0", "0"), ())

    def test_all_hops(self):
        g = Memory([arc(i, i + 1) for i in range(6)])
        for i in range(1, 7):
            self.assertEqual(set(g.compose("0", ["before"] * i)), {str(i)})
        for i in (0, 7):
            self.assertRaises(ValueError, g.compose, "0", ["before"] * i)

    def test_typed_paths(self):
        g = Memory(
            [
                arc(0, 1, "a"),
                arc(0, 2, "b"),
                arc(1, 2, "b"),
                arc(1, 3, "b"),
                Edge("1", "b", "4", -1),
            ]
        )
        self.assertEqual(set(g.compose("0", "ab")), {"2", "3"})
        self.assertIsNone(solve(g, "0", "ab")[0])
        self.assertEqual(g.compose("0", "ba"), {})

    def test_clauses(self):
        for edges, reason in [
            ([arc(0, 1, "owns"), arc(0, 2, "owns")], "function"),
            ([arc(0, 1, "allows"), arc(0, 1, "denies")], "exclusion"),
            ([arc(0, 1), Edge("0", "before", "1", -1)], "polarity"),
            ([arc(0, 1), arc(1, 0)], "cycle"),
        ]:
            g = Memory(edges)
            self.assertEqual(g.cert.reason, reason)
            self.assertCountEqual(g.cert.path, edges)
            self.assertEqual(g.cert.C, 1)
            self.assertIsNone(solve(g, "0", ["before"])[0])

    def test_minimum_cycle(self):
        for n in range(1, 5):
            edges = [arc(i, (i + 1) % n) for i in range(n)]
            g = Memory([arc(i, 5 + (i - 4) % 6) for i in range(5, 11)] + edges)
            self.assertEqual(len(g.cert.path), n)
            self.assertCountEqual(g.cert.path, edges)

    def test_batch_cycle(self):
        g = Memory([arc(0, 1)])
        impact = g.edit([(None, arc(1, 2, epoch=1)), (None, arc(2, 0, epoch=1))], 4)
        self.assertEqual(impact["width"], 1)
        self.assertEqual(len(g.cert.path), 3)
        g.edit([(arc(2, 0, epoch=1), None)], 1)
        self.assertEqual(g.cert.C, 0)

    def test_overlap(self):
        g = Memory()
        for width in (2, 4):
            edits = [
                (None, arc(0, i, "owns", g.epoch + 1))
                for i in range(4 * g.epoch, 4 * g.epoch + 4)
            ]
            receipt = g.edit(edits, width)
            self.assertEqual(receipt["width"], width)
            self.assertEqual(g.cert.reason, "function")

    def test_rollback(self):
        g = Memory([arc(0, 1)])
        for edits in [
            [(arc(0, 2), None)],
            [(None, arc(1, 2))],
            [(None, arc(0, 1, epoch=1))],
            [(None, Edge("x", "z", "v", 2, 1))],
        ]:
            self.assertRaises(ValueError, g.edit, edits, 1)
            self.assertEqual(list(g.clauses.values()), [arc(0, 1)])
            self.assertEqual(g.epoch, 0)

    def test_incremental_against_rebuild(self):
        rng = random.Random(473)
        g = Memory()
        for _ in range(300):
            e = arc(
                rng.randrange(8),
                rng.randrange(8),
                rng.choice(["owns", "before", "allows", "denies"]),
                g.epoch + 1,
            )
            old = g.clauses.get(e[:4])
            g.edit([(old, None if old else e)], 3)
            rebuilt = Memory(g.clauses.values())
            self.assertEqual(
                (g.cert.C, len(g.cert.path)), (rebuilt.cert.C, len(rebuilt.cert.path))
            )

    def test_router(self):
        self.assertFalse(route(margin=0.01))
        self.assertFalse(route(1, margin=0.25))
        self.assertTrue(route(1, margin=0.249))
        self.assertTrue(route(1, ood=True))
        self.assertTrue(route(4, support=19))
        self.assertTrue(route(check=True))

    def test_fixtures(self):
        stream = cases()
        self.assertEqual(stream, cases())
        self.assertEqual(len(stream), 156)
        self.assertEqual(Counter(q.target for q in stream if q.check), {0: 24, 1: 24})
        for i, q in enumerate(stream):
            if not q.edges:
                continue
            for v in (q, q.rename(405000 + i - bool(q.edit))):
                g = Memory(v.edges)
                ans, path = solve(g, v.start, v.relations, v.check)
                self.assertEqual(ans if q.check else v.options.index(ans), v.target)
                if q.check and q.target:
                    self.assertEqual(g.cert.reason, q.kind)
                if not q.check:
                    self.assertEqual(len(path), len(q.relations))
            if q.edit:
                self.assertNotEqual(q.target, stream[i - 1].target)
                g = Memory(stream[i - 1].edges)
                g.edit([q.edit], len(q.relations))
                self.assertCountEqual(g.clauses.values(), q.edges)

    def test_degree_nulls(self):
        for i, q in enumerate(cases()):
            if not q.edges:
                continue
            for j in range(1, 6):
                moved = scramble(q.edges, 405000 + i - bool(q.edit) + 10000 * j)
                self.assertEqual(len(set(moved)), len(q.edges))
                for col in (0, 1, 2, 3):
                    self.assertCountEqual(
                        [e[col] for e in q.edges], [e[col] for e in moved]
                    )


if __name__ == "__main__":
    unittest.main()

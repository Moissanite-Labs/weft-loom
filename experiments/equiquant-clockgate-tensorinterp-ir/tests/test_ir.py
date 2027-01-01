import copy
from fractions import Fraction as F
from itertools import product
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
import forge
import ir_bench as example
import tensor_ir as ir


def toy():
    return dict(nodes=[
        dict(id="a", op="input", center=[0], radius=[2]),
        dict(id="b", op="affine", src="a", weight=[[1], [1]], bias=["1/2", 0]),
        dict(id="c", op="error", src="b", radius=["1/16", "1/16"])],
        outputs=["b", "c"], min_margin=0, max_lipschitz=1)


class TensorIR(unittest.TestCase):
    def test_cancellation(self):
        p = toy()
        z = ir.interpret(p)[0]["c"]
        self.assertLess(z.box[0][0], z.box[1][1])
        self.assertEqual(z.zone[0].diff(z.zone[1]).interval(), (F(3, 8), F(5, 8)))
        self.assertEqual(ir.analyse(p)["guards"]["c"]["certified_margin"], "3/8")
        p["min_margin"] = "3/8"
        with self.assertRaises(ir.Rejected) as cm:
            ir.analyse(p)
        self.assertEqual(cm.exception.witness["minimizing_noise"], {"c/0": -1, "c/1": 1})

    def test_clock_refuses_false_early_exit(self):
        # z1=(10,9), z2=(10,14). The injection alone has the wrong winner.
        p = dict(nodes=[
            dict(op="input", id="x", center=[10, 9], radius=[0, 0]),
            dict(op="loop", id="y", src="x", steps=1, weight=[[0, 0], ["1/2", 0]]),
            dict(op="clock", id="z", src="y")],
            outputs=["x", "z"], min_margin=0, max_lipschitz=2)
        with self.assertRaises(ir.Rejected) as cm:
            ir.analyse(p)
        self.assertEqual(cm.exception.witness["tail"], 20)
        p["nodes"][1]["steps"] = 3
        p["outputs"] = ["y", "z"]
        self.assertEqual(ir.analyse(p)["winner"], 1)
        p["nodes"][1]["weight"][1][0] = "-1"
        with self.assertRaises(ir.Rejected) as cm:
            ir.analyse(p)
        self.assertEqual(cm.exception.witness["maximizing_input"], [-1, 1])

    def test_scale_enclosure(self):
        op = dict(id="m", op="lut", src="x", bits=2, group=2,
                  scales=[[2, 1]], tolerance=[["1/2", "1/3"]], codes=[[0, 1, 2, 3]],
                  lut=[-2, -1, 1, 2], bias=[-1])
        p = dict(nodes=[dict(op="input", id="x", center=[1, -2, 3, 5], radius=[1]*4),
                        op], outputs=["m", "x"], min_margin=0, max_lipschitz=12)
        m = ir.interpret(p)[0]["m"]
        lo, hi = m.zone[0].interval()
        points = []
        for a, b, c, d, e, f in product((-1, 1), repeat=6):
            y = -1 + (2+F(e, 2))*(-2*a-b) + (1+F(f, 3))*(13+c+2*d)
            points.append(y)
            self.assertTrue(lo <= y <= hi)
        self.assertEqual(m.box[0], (min(points), max(points)))
        self.assertEqual(m.lip, F(23, 2))

    def test_signed_transport_group(self):
        def rot(t):
            return ir.loxo(2, "4/5", "3/5", "-4/5", t)
        for u, v in product(range(-5, 6), repeat=2):
            ab = [[sum(x*y for x, y in zip(row, col)) for col in zip(*rot(v))]
                  for row in rot(u)]
            self.assertEqual(ab, rot(u+v))
        with self.assertRaises(ir.Rejected):
            ir.loxo(2, 1, 1, 1, 1)
        with self.assertRaises(ir.Rejected):
            ir.loxo(3, 1, 1, 0, 1)

    def test_schema(self):
        for change in (dict(id="b"), dict(src="later"), dict(op="unknown"),
                       dict(extra=0), dict(radius=[True, 0]), dict(radius=[0.1, 0]),
                       dict(radius=[-1, 0]), dict(radius=["1/0", 0]), dict(radius=[1])):
            p = toy()
            p["nodes"][-1].update(change)
            with self.subTest(change=change), self.assertRaises(ir.Rejected):
                ir.analyse(p)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)/"bad"
            for raw in ('{"x":1,"x":2}', '0.2', 'NaN'):
                path.write_text(raw)
                with self.assertRaises(ir.Rejected):
                    ir.load(path)

    def test_replay_pins_payload_and_recomputes(self):
        p = toy()
        cert = ir.certify(p)
        ir.verify(p, json.loads(json.dumps(cert)))
        replacement = copy.deepcopy(p)
        replacement["nodes"][1]["bias"][0] = "2"
        with self.assertRaises(ir.Rejected) as cm:
            ir.verify(p, ir.certify(replacement))
        self.assertEqual(cm.exception.witness["path"], "/program/nodes/1/bias/0")
        cert["proof"]["nodes"]["a"]["box"][0][0] = "0"
        with self.assertRaises(ir.Rejected) as cm:
            ir.verify(p, cert)
        self.assertEqual(cm.exception.witness["expected"], "-2")
        cert = ir.certify(p)
        cert["proof"]["winner"] = False
        with self.assertRaises(ir.Rejected):
            ir.verify(p, cert)

    def test_network_and_exact_witnesses(self):
        p = example.network()
        self.assertEqual(len(ir.analyse(p)["guards"]), 5)
        self.assertGreater(example.stress(p, 2), 0)
        witnesses = example.falsifiers(p)
        self.assertEqual(witnesses["flip"]["node"], "out3")
        self.assertLess(witnesses["flip"]["lower_bound"], 0)
        fields = {r["field"] for r in example.corruptions(p, ir.certify(p))}
        self.assertTrue({"weight", "scales", "lut", "codes", "min_margin", "margins"} <= fields)


class Adapter(unittest.TestCase):
    def test_endianness(self):
        for bits in (2, 3, 4, 5):
            ids = [i % (1 << bits) for i in range(64)]
            raw = forge.pack(ids, bits)
            self.assertEqual(forge.unpack(raw, bits), ids)
            if bits == 4:
                self.assertEqual(raw[:4].hex(), "10325476")
            with self.assertRaises(ir.Rejected):
                forge.unpack(raw[1:], bits)
            with self.assertRaises(ir.Rejected):
                forge.pack(ids[:-1]+[1 << bits], bits)

    def test_binary_roundtrip(self):
        for bits in (3, 4):
            blob = forge.project([[i-40 for i in range(128)], [0]*128], bits)
            op = forge.sm4_decode(blob)
            self.assertEqual(forge.sm4_encode(op), blob)
            self.assertEqual(forge.weights(op)[1], (0,)*128)
            for i in range(len(blob)):
                test = bytearray(blob)
                test[i] ^= 1
                with self.assertRaises(ir.Rejected):
                    forge.sm4_decode(test)
            op["scales"][0][0] = "1/3"
            with self.assertRaises(ir.Rejected):
                forge.sm4_encode(op)

    def test_gain_boundaries(self):
        for i in (0, 1, 510, 511, 512, 1023, 3001, 15870):
            a, b = forge.gain(i), forge.gain(i+1)
            self.assertEqual(forge.gain_code(a), i)
            self.assertEqual(forge.gain_code((a+b)/2), i+1)
        with self.assertRaises(ir.Rejected):
            forge.gain(31*512)

    def test_guard(self):
        args = ([-3, 1], [1, 4], [2, 1])
        self.assertEqual(forge.logit_margin_uncertainty_box(*args), 14)
        self.assertFalse(forge.margin_sign_safe(14, *args))
        self.assertTrue(forge.margin_sign_safe(15, *args))
        with self.assertRaises(ir.Rejected):
            forge.margin_sign_safe(9, [1], [2], [-1])


if __name__ == "__main__":
    unittest.main()

"""Round-trip the exact same packer used by the seven production templates."""
import json
from pathlib import Path
import tempfile
import unittest
import numpy as np

import forge
import planner


class StoreTests(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        root = Path(work.name)
        self.src, self.dest = root/"source", root/"pack"
        self.plan = planner.fixture_plan()
        forge.demo_inputs(self.plan, self.src)

    def test_bytes_and_invocation(self):
        seal = forge.convert(self.plan, self.src, self.dest)
        reader = forge.Store(self.plan, self.dest, seal)
        self.assertEqual(reader.verify()*64, self.plan["index_bytes"])
        for name, (item, _, _) in reader.table.items():
            w = np.concatenate(list(reader.blocks(name)))
            ref = np.load(self.src/(name+".npy"), allow_pickle=False)
            self.assertEqual(w.shape, ref.shape)
            if item["bits"] == 32:
                np.testing.assert_array_equal(w, ref)
            else:
                self.assertLess(np.linalg.norm(w-ref), np.linalg.norm(ref))
            x = np.ones((2, w.shape[1]))
            np.testing.assert_allclose(reader.linear(name, x), x@w.T, atol=1e-12)
        self.assertEqual(seal, forge.convert(self.plan, self.src, self.dest.parent/"second"))
        self.assertRaises(FileExistsError, forge.convert, self.plan, self.src, self.dest)
        self.assertRaises(ValueError, forge.Store, self.plan, self.dest, "0"*64)

    def test_corrupt(self):
        seal = forge.convert(self.plan, self.src, self.dest)
        for file in ("device.bin", "index.bin", "report.json"):
            path = self.dest/file
            data = path.read_bytes()
            path.write_bytes(data[:-1]+bytes([data[-1]^1]))
            with self.assertRaises(ValueError):
                forge.Store(self.plan, self.dest, seal).verify()
            path.write_bytes(data)
        with self.assertRaises(ValueError):
            forge.Store(self.plan, self.dest, seal[:-1]).verify()
        self.assertEqual((self.dest/"index.bin").stat().st_size,
                         len(json.loads((self.dest/"report.json").read_text())["records"])*64)

    def test_fail_closed(self):
        diag = self.src/"layers.0.ssm.diagonal.npy"
        other = self.src/"final_norm.npy"
        for p, y in [(diag, np.ones((1, 64), dtype="f4")), (other, np.zeros((3, 7))),
                     (other, np.full((1, 64), np.nan, dtype="f4")),
                     (other, np.ones((1, 64), dtype=np.int64))]:
            original = p.read_bytes()
            np.save(p, y)
            self.assertRaises(ValueError, forge.convert, self.plan, self.src, self.dest)
            self.assertFalse(self.dest.exists())
            p.write_bytes(original)
        diag.unlink()
        self.assertRaises(ValueError, forge.convert, self.plan, self.src, self.dest)


if __name__ == "__main__":
    unittest.main()

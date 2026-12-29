"""Rebuild both experiments without modifying the reference observations."""
import hashlib
import os
from pathlib import Path
import runpy
import tempfile

HERE = Path(__file__).resolve().parent


def main():
    os.environ["CUDA_VISIBLE_DEVICES"] = ""
    for key in ("OMP_NUM_THREADS", "MKL_NUM_THREADS", "OPENBLAS_NUM_THREADS", "NUMEXPR_NUM_THREADS"):
        os.environ[key] = "1"
    runner = runpy.run_path(str(HERE / "src" / "benchmark.py"))
    with tempfile.TemporaryDirectory(prefix="local-rule-") as name:
        path = Path(name)
        data = runner["annotate"](runner["experiment"](path))
        blob = runner["serialize"](data).encode()
        if blob != (HERE / "results.json").read_bytes():
            raise RuntimeError("The regenerated results differ from the published experiment.")
        saved = path / "replay.json"
        saved.write_bytes(blob)
        oracle = runpy.run_path(str(HERE / "verify_exact_q.py"))
        print(oracle["verify"](saved))
    ref = runpy.run_path(str(HERE / "src" / "baselines.py"))
    n = ref["audit"](data)
    print(f"Python baseline trajectories checked: {n}")
    for phase in (data, data["confirmation"]):
        passes = [t["axis"]+"/"+t["reference"] for t in phase["tests"] if t["passes"]]
        print(len(phase["test_seeds"]), "seeds,", " ".join(passes))
    print(data["outcome"], hashlib.sha256(blob).hexdigest())


if __name__ == "__main__":
    main()

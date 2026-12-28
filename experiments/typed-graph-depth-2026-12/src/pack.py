"""Losslessly archive per-query records and traces, verifying every round trip."""

import gzip
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from score import NULLS, OUT
from unified_graph_engine.telemetry import require


def archive(path: Path):
    target = OUT / "raw" / (str(path.relative_to(OUT)) + ".gz")
    target.parent.mkdir(exist_ok=True, parents=True)
    data = path.read_bytes()
    target.write_bytes(gzip.compress(data, mtime=0))
    require(gzip.decompress(target.read_bytes()) == data, "archive drift")
    path.unlink()


if __name__ == "__main__":
    for path in (OUT / "initial").glob("*.json"):
        archive(path)
    for suite, arms in (
        ("mixed", ["A", "B", "C", "D", "rename", "random"]),
        ("core", ["A", "B", "D", "five"]),
    ):
        for arm in arms + NULLS:
            for suffix in ("", "-nvml"):
                path = OUT / f"{suite}-{arm}{suffix}.json"
                if path.is_file():
                    archive(path)

"""Optional integration check. Pass the local SphereMap v4 sphere.py path."""
import json
import sys
from pathlib import Path

import numpy as np

from cascade_elites.sphere_bridge import SphereBridge


def main(source):
    results = Path(__file__).resolve().parents[1]/"results"
    for bits in (3, 4):
        row = json.loads((results/f"q{bits}.jsonl").read_text().splitlines()[0])
        codec = SphereBridge(source, row["witness"], row["certificate"])
        w = np.random.default_rng(301).standard_t(3, size=(16,128))
        np.testing.assert_allclose(codec.rotate(codec.rotate(w), True), w, atol=1e-12)
        tagged = codec.encode(w)
        restored = codec.decode(tagged)
        if restored.shape != w.shape or not np.isfinite(restored).all():
            raise ValueError("invalid reconstruction")
        if tagged[1].bpw != bits+.25:
            raise ValueError("unexpected payload")
        try:
            codec.decode(("altered", tagged[1]))
        except ValueError:
            pass
        else:
            raise ValueError("expected rejection")
        print(bits, "bits, 2048 weights, verified round-trip shape, rate and tag rejection")


if __name__ == "__main__":
    main(sys.argv[1])

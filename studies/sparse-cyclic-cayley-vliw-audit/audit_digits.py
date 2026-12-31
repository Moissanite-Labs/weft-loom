"""Optional numerical replication on four local compressed IDX files, CPU only."""
import os
for name in ("OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS", "OMP_NUM_THREADS"):
    os.environ[name] = "1"
os.environ["CUDA_VISIBLE_DEVICES"] = ""

import gzip
import hashlib
import json
from pathlib import Path
import sys

import numpy as np


def read(folder, partition, count):
    arrays = []
    for stem, shape in (("images-idx3", (count, 28, 28)), ("labels-idx1", (count,))):
        name = f"{partition}-{stem}-ubyte.gz"
        raw = (folder / name).read_bytes()
        info["sha256"][name] = hashlib.sha256(raw).hexdigest()
        data = gzip.decompress(raw)
        header = np.array((2048 + len(shape), *shape), dtype=">u4").tobytes()
        if not data.startswith(header):
            raise ValueError(name)
        arrays.append(np.frombuffer(data, dtype="u1", offset=len(header)).reshape(shape))
    pixels, labels = arrays
    return pixels.reshape(count, -1).astype("f") / 255, labels


def score(features, category, penalty):
    n = len(train)
    design = features[:n]
    gram = design.T @ design
    gram.flat[::len(gram)+1] += penalty
    coeff = np.linalg.solve(gram, design.T @ targets)
    guesses = (features[n:] @ coeff).argmax(axis=1)
    info["correct"][category] = int(np.count_nonzero(guesses == truth))


if __name__ == "__main__":
    info = dict(sha256={}, correct={}, version=np.__version__)
    directory = Path(sys.argv[1])
    train, labels = read(directory, "train", 60000)
    test, truth = read(directory, "t10k", 10000)
    targets = (labels[:, None] == np.arange(10)).astype("f")
    pixels = np.vstack((train, test))
    score(pixels, "linear10", 10)
    with_bias = np.column_stack((pixels, np.ones(len(pixels), dtype='f')))
    score(with_bias, "linear10_bias_penalized", 10)
    del with_bias
    generator = np.random.Generator(np.random.PCG64(42))
    weights = generator.standard_normal((pixels.shape[1], 2000), dtype="f")
    bias = generator.standard_normal(2000, dtype="f") / 4
    for kind in ("single", "promoted"):
        divisor = 28 if kind == "single" else np.float64(28)
        response = pixels @ (weights / divisor)
        response += bias
        score((response > 0).astype("f"), kind + "_step", 10)
        response.clip(min=0, out=response)
        score(response, kind + "_relu", 10)
        del response
    print(json.dumps(info, sort_keys=True, indent=2))

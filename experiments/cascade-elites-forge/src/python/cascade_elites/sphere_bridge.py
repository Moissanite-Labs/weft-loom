"""Optional SphereMap v4 fixed-rate CPU bridge. No changes to host globals."""
from importlib.util import module_from_spec, spec_from_file_location
from math import sqrt

from .engine import digest
from .quant import D, ROTATIONS


class SphereBridge:
    """Use a trusted local copy of sphere.py and an independently pinned recipe."""

    def __init__(self, source, certificate, expected):
        if digest(certificate) != expected or certificate.get("ok") is not True:
            raise ValueError("untrusted table")
        levels = certificate["positive"]
        rotation = tuple(certificate["rotation"])
        if (len(levels) not in (4, 8) or list(levels) != sorted(set(levels)) or
                any(type(v) is not int or not 1 <= v <= 512 for v in levels) or
                rotation not in ROTATIONS or certificate["denominator"] != D):
            raise ValueError("invalid recipe")
        self.bits = len(levels).bit_length()
        self.pin = expected
        self.a, self.b = rotation
        spec = spec_from_file_location("_private_sphere_v4", source)
        if not spec or not spec.loader:
            raise ValueError("expected a local CPU reference")
        self.codec = module_from_spec(spec)
        spec.loader.exec_module(self.codec)
        scale = sqrt(sum(x*x for x in levels)/len(levels))
        self.codec.POS[self.bits] = [x/scale for x in levels]
        self.codec.levels.cache_clear()

    def rotate(self, w, inverse=False):
        w = self.codec.numeric(w)
        if w.ndim != 2 or w.shape[1] % 64:
            raise ValueError("expected rows in groups of 64")
        x, y = w[:, ::2], w[:, 1::2]
        out = self.codec.np.empty_like(w)
        a, b = self.a, -self.b if inverse else self.b
        out[:, ::2], out[:, 1::2] = (a*x+b*y)/D, (a*y-b*x)/D
        return out

    def encode(self, w):
        pack = self.codec.quantize(self.rotate(w), bits=self.bits, mixed=False, modes=(0,))
        return self.pin, pack

    def decode(self, tagged):
        pin, pack = tagged
        if pin != self.pin or pack.bits != self.bits or pack.mixed or (pack.meta >> 14).any():
            raise ValueError("wrong recipe or unsupported mode")
        return self.rotate(self.codec.dequantize(pack), inverse=True)

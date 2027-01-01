"""Optional proof for a frozen quantiser. Only integers enter the source template."""
from pathlib import Path

from .engine import cascade
from .quant import ROTATIONS


def render_proxy(domain, genome):
    """Independently check the exact loss bound on the 64-coordinate screen."""
    verdict = cascade(domain, genome)
    if not verdict[-1]["ok"] or len(domain.data[0]) > 64:
        raise ValueError("proof requires a verified, bounded screen")
    a, b = ROTATIONS[genome[0]]
    xs = domain.data[0]
    # The source contains raw inputs, table and rotation. The kernel reduces
    # the nearest-level search itself, including negative coordinates.
    pairs = ",\n    ".join(f"({x}, {y})" for x,y in zip(xs[::2], xs[1::2]))
    levels = ", ".join(str(v) for v in genome[1:])
    loss = verdict[1]["proxy"]
    threshold = domain.limits[0]
    return f"""namespace QuantWitness

def table : List Nat := [{levels}]

def sample : List (Int × Int) :=
  [ {pairs} ]

def nearest (x : Int) : Nat :=
  table.foldl (fun best p =>
    let delta := (x.natAbs : Int) - 65 * Int.ofNat p
    Nat.min best (delta * delta).natAbs) (2^48)

def squaredError : Nat :=
  sample.foldl (fun total w =>
    total + nearest ({a} * w.1 + {b} * w.2) + nearest ({a} * w.2 - {b} * w.1)) 0

set_option maxRecDepth 4096 in
set_option maxHeartbeats 4000000 in
theorem checkedScreen :
    squaredError = {loss} ∧ squaredError ≤ {threshold} := by decide

#print axioms checkedScreen

end QuantWitness
"""


def check_source(domain, genome, source):
    """Bind the verified suffix to the selected genome and its input data."""
    text = Path(source).read_text()
    if not text.endswith(render_proxy(domain, genome)):
        raise ValueError("wrong Lean witness")

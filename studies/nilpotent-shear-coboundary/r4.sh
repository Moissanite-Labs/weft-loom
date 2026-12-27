#!/bin/sh
set -eu
cd "$(dirname "$0")"

echo "[1/4] Verifying bidirectional SHA256SUMS completeness and digests..."
if grep -nvE '^[0-9a-f]{64}  [^ ]+$' SHA256SUMS; then
    echo "FAIL: malformed SHA256SUMS line" >&2
    exit 1
fi
manifest_list=$(awk '{print $2}' SHA256SUMS | LC_ALL=C sort)
disk_list=$(find . -path './.lake' -prune -o ! -type d ! -path './SHA256SUMS' -print | sed 's|^\./||' | LC_ALL=C sort)
if [ "$manifest_list" != "$disk_list" ]; then
    echo "FAIL: SHA256SUMS file inventory does not match disk (excluding .lake)" >&2
    exit 1
fi
shasum -a 256 --strict -c SHA256SUMS

echo "[2/4] Running hygiene checks..."
if find . -maxdepth 4 -name "__pycache__" | grep -q .; then
    echo "FAIL: __pycache__ directory present" >&2
    exit 1
fi
if grep -rnE '\bsorry\b|\badmit\b|\baxiom\b|native_decide|\bFloat\b' X1Coboundary.lean X1Coboundary/; then
    echo "FAIL: banned Lean token found" >&2
    exit 1
fi
python3 -I -B - <<'PY'
from pathlib import Path
bad_crlf = []
bad_host = []
bad_sep = []
needles = (b"/" + b"Users/", b"C:\\" + b"Users\\")
for p in sorted(Path(".").rglob("*")):
    if ".lake" in p.parts or not p.is_file():
        continue
    raw = p.read_bytes()
    if b"\r" in raw:
        bad_crlf.append(str(p))
    if any(n in raw for n in needles):
        bad_host.append(str(p))
    if b"\xe2\x80\xa8" in raw or b"\xe2\x80\xa9" in raw:
        bad_sep.append(str(p))
if bad_crlf:
    raise SystemExit("FAIL: CRLF bytes in " + ", ".join(bad_crlf))
if bad_host:
    raise SystemExit("FAIL: hardcoded host path in " + ", ".join(bad_host))
if bad_sep:
    raise SystemExit("FAIL: Unicode line separator in " + ", ".join(bad_sep))
print("Hygiene PASS (0 banned Lean tokens, 0 host leaks, 0 CRLF, 0 U+2028/U+2029, 0 __pycache__)")
PY

echo "[3/4] Running pure-Init Lean 4.36.0 build and fresh kernel check..."
lake build
lake env leanchecker --fresh X1Coboundary
echo "Lean 4.36.0 + leanchecker --fresh PASS"

echo "[4/4] Running 3-mode isolated Python verifier, counterfactual harness, and Aletheia fault suite..."
./python/verify_all.sh

echo "ALL_R4_CHECKS_PASSED"

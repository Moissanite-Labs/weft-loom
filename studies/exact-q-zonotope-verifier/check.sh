#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1
export CUDA_VISIBLE_DEVICES=""

# Pinned payload digest: covers per-layer ANE dot bounds, step scales, stream
# claims, diff bounds, all wire controls, bank base sweeps, and zonotope
# certificate results. Any change to a single layer bound, step scale, stream
# claim, or diff bound changes this digest.
EXPECTED_PAYLOAD_SHA256="4d61affacc2743b9ed5a5b9afd878578c4e9de894f5314523dc3e3b461d6d743"

# Pinned stdout SHA-256: the full stdout of the verifier must match exactly.
# Printing max_q15_16=1.00 or any other output deviation fails verification.
EXPECTED_STDOUT_SHA256="6639df1e6761118c1d2d2f4d1ea3898428507674352019d9bef3c220ff68b89d"

if ! command -v sha256sum >/dev/null; then
    sha256sum() { shasum -a 256 "$@"; }
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

python3 -I -B verify_tfp6_s8_codesign.py > "$tmp/r1"
python3 -I -O -B verify_tfp6_s8_codesign.py > "$tmp/r2"
python3 -I -B -W error verify_tfp6_s8_codesign.py > "$tmp/r3"
cmp -s "$tmp/r1" "$tmp/r2"
cmp -s "$tmp/r1" "$tmp/r3"
cat "$tmp/r1"

# Verify the pinned stdout digest matches.
actual_stdout=$(sha256sum < "$tmp/r1" | cut -d' ' -f1)
if [ "$actual_stdout" != "$EXPECTED_STDOUT_SHA256" ]; then
    echo "STDOUT DIGEST MISMATCH: expected $EXPECTED_STDOUT_SHA256, got $actual_stdout" >&2
    exit 1
fi
echo "STDOUT_DIGEST_PINNED=OK"

# Verify the pinned payload digest matches.
actual_payload=$(grep '^PAYLOAD_SHA256=' "$tmp/r1" | cut -d= -f2)
if [ "$actual_payload" != "$EXPECTED_PAYLOAD_SHA256" ]; then
    echo "PAYLOAD DIGEST MISMATCH: expected $EXPECTED_PAYLOAD_SHA256, got $actual_payload" >&2
    exit 1
fi
echo "PAYLOAD_DIGEST_PINNED=OK"

sha256sum -c SHA256SUMS
echo "ALL_CHECKS_PASS=1"

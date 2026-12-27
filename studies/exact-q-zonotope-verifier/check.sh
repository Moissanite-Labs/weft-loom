#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1
export CUDA_VISIBLE_DEVICES=""

# Pinned payload digest: covers per-layer ANE dot bounds, all wire controls,
# bank base sweeps, and zonotope certificate results. Any change to a single
# layer bound or wire coefficient changes this digest.
EXPECTED_PAYLOAD_SHA256="33e2011666b93196d22f261efdfbfd323c1c90909cb18021fe7b379e52ee00fa"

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
sha256sum < "$tmp/r1"

# Verify the pinned payload digest matches.
actual_payload=$(grep '^PAYLOAD_SHA256=' "$tmp/r1" | cut -d= -f2)
if [ "$actual_payload" != "$EXPECTED_PAYLOAD_SHA256" ]; then
    echo "PAYLOAD DIGEST MISMATCH: expected $EXPECTED_PAYLOAD_SHA256, got $actual_payload" >&2
    exit 1
fi
echo "PAYLOAD_DIGEST_PINNED=OK"

sha256sum -c SHA256SUMS
echo "ALL_CHECKS_PASS=1"

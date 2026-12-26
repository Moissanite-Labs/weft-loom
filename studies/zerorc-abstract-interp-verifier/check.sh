#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1
export CUDA_VISIBLE_DEVICES=""

echo "=== 1. Three-mode isolated Python determinism check ==="
out1=$(python3 -I -B verify_suite.py)
out2=$(python3 -I -O -B verify_suite.py)
out3=$(python3 -I -B -W error verify_suite.py)
h1=$(printf '%s\n' "$out1" | sha256sum | awk '{print $1}')
h2=$(printf '%s\n' "$out2" | sha256sum | awk '{print $1}')
h3=$(printf '%s\n' "$out3" | sha256sum | awk '{print $1}')
printf '%s\n' "$out1"
test "$h1" = "$h2"
test "$h2" = "$h3"
echo "THREE_MODE_STDOUT_SHA256=$h1"

echo "=== 2. Static hygiene checks (zero bare asserts, zero floats, zero pycache) ==="
python3 -I -B -c '
import ast, pathlib, sys
for name in ("verifier.py", "verify_suite.py"):
    tree = ast.parse(pathlib.Path(name).read_text(encoding="utf-8"), filename=name)
    for node in ast.walk(tree):
        if isinstance(node, ast.Assert):
            sys.exit(f"bare assert found in {name}:{node.lineno}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id == "float":
            sys.exit(f"float() call found in {name}:{node.lineno}")
print("STATIC_AST_GATE=PASS")
'
test "$(find . -name '__pycache__' -o -name '*.pyc' | wc -l)" -eq 0

echo "=== 3. Checksum seal verification ==="
sha256sum -c SHA256SUMS
echo "ALL_CHECKS_PASS=1"

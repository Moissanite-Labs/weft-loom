#!/usr/bin/env bash
set -euo pipefail

export CUDA_VISIBLE_DEVICES=""
export PYTHONDONTWRITEBYTECODE=1

STUDY_DIR="$(cd "$(dirname "$0")" && pwd)"
CERT_PATH="$STUDY_DIR/certificate.json"
LEAN_DIR="$STUDY_DIR/lean"
LEAN_FILE="$LEAN_DIR/OrthogonalForgettingCert.lean"
PY_VERIFIER="$STUDY_DIR/python/verify_orthogonal_forgetting.py"
C_SRC="$STUDY_DIR/src/orthogonal_forgetting_cert.c"
LOCK_FILE="${LEAN_BUILD_LOCK:-/tmp/lean_build.lock}"

TMP_DIR="$(mktemp -d)"
cleanup() {
    rm -rf "$TMP_DIR"
    rm -rf "$LEAN_DIR/.lake"
}
trap cleanup EXIT

echo "=== [1/4] Lean 4 pure-Init audit, build, leanchecker --fresh, and zero-axiom check ==="
if grep -nE '\b(sorry|admit|axiom|native_decide|Mathlib)\b|^import Init$' "$LEAN_FILE"; then
    echo "ERROR: forbidden token or umbrella import found in $LEAN_FILE" >&2
    exit 1
fi

THEOREM_COUNT="$(grep -cE '^theorem ' "$LEAN_FILE")"
if [ "$THEOREM_COUNT" -ne 72 ]; then
    echo "ERROR: expected 72 public theorems in $LEAN_FILE, found $THEOREM_COUNT" >&2
    exit 1
fi

LEANCHECKER_BIN=""
if command -v leanchecker >/dev/null 2>&1; then
    LEANCHECKER_BIN="$(command -v leanchecker)"
elif [ -x "${HOME}/.local/bin/leanchecker" ]; then
    LEANCHECKER_BIN="${HOME}/.local/bin/leanchecker"
else
    echo "ERROR: leanchecker binary not found in PATH or ~/.local/bin" >&2
    exit 1
fi

(
    cd "$LEAN_DIR"
    flock "$LOCK_FILE" lake build
    flock "$LOCK_FILE" lake env "$LEANCHECKER_BIN" --fresh OrthogonalForgettingCert
    python3 -I -B - "$LEAN_FILE" <<'PY' > "$TMP_DIR/check_axioms.lean"
import pathlib, re, sys
src = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
names = re.findall(r"^theorem\s+([A-Za-z0-9_']+)", src, flags=re.M)
print("import OrthogonalForgettingCert")
for name in names:
    print(f"#print axioms {name}")
PY
    flock "$LOCK_FILE" lake env lean "$TMP_DIR/check_axioms.lean" > "$TMP_DIR/axioms_out.txt"
)

python3 -I -B - "$TMP_DIR/axioms_out.txt" "$THEOREM_COUNT" <<'PY'
import pathlib, sys
lines = [ln.strip() for ln in pathlib.Path(sys.argv[1]).read_text(encoding="utf-8").splitlines() if ln.strip()]
expected = int(sys.argv[2])
if len(lines) != expected:
    sys.stderr.write(f"ERROR: expected {expected} axiom lines, got {len(lines)}\n")
    sys.exit(1)
bad = [ln for ln in lines if "does not depend on any axioms" not in ln]
if bad:
    sys.stderr.write(f"ERROR: non-empty axiom dependency detected:\n" + "\n".join(bad) + "\n")
    sys.exit(1)
print(f"LEAN_CHECK_PASS=1 theorems={expected} axioms=0")
PY

echo "=== [2/4] Python exact verifier (zero-assert AST, 3x -I parity, 80-mutant suite) ==="
python3 -I -B - "$PY_VERIFIER" <<'PY'
import ast, pathlib, sys
tree = ast.parse(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
asserts = [n.lineno for n in ast.walk(tree) if isinstance(n, ast.Assert)]
if asserts:
    sys.stderr.write(f"ERROR: bare assert statements found at lines {asserts}\n")
    sys.exit(1)
print("PYTHON_AST_ZERO_ASSERT=1")
PY

python3 -I -B "$PY_VERIFIER" --check "$CERT_PATH" --mutate
python3 -I -O -B "$PY_VERIFIER" --check "$CERT_PATH" --mutate
python3 -I -B -W error "$PY_VERIFIER" --check "$CERT_PATH" --mutate
python3 -I -B "$PY_VERIFIER" --emit-json > "$TMP_DIR/py_emit.json"
cmp -s "$CERT_PATH" "$TMP_DIR/py_emit.json"
echo "PYTHON_READONLY_PARITY=1"

echo "=== [3/4] C11 certifier (-O3 & ASan/UBSan, byte-identical JSON, un-hoistable bench) ==="
cc -std=c11 -O3 -Wall -Wextra -Werror -pedantic "$C_SRC" -o "$TMP_DIR/cert_o3" -lm
cc -std=c11 -O1 -g -fsanitize=address,undefined -Wall -Wextra -Werror -pedantic "$C_SRC" -o "$TMP_DIR/cert_asan" -lm

"$TMP_DIR/cert_o3" --check "$CERT_PATH"
"$TMP_DIR/cert_o3" --emit-json "$TMP_DIR/c11_o3.json"
cmp -s "$CERT_PATH" "$TMP_DIR/c11_o3.json"
echo "C11_O3_BYTE_PARITY=1"

"$TMP_DIR/cert_asan" --check "$CERT_PATH"
"$TMP_DIR/cert_asan" --emit-json "$TMP_DIR/c11_asan.json"
cmp -s "$CERT_PATH" "$TMP_DIR/c11_asan.json"
echo "C11_ASAN_UBSAN_BYTE_PARITY=1"

"$TMP_DIR/cert_o3" --bench 5000
"$TMP_DIR/cert_asan" --bench 200

echo "=== [4/4] Certificate digest & final verdict ==="
sha256sum "$CERT_PATH"
echo "ALL_CHECKS_PASS=1"

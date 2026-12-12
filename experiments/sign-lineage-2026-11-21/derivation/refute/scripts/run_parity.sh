#!/bin/bash
# Run the exact scripts under the three interpreter modes and compare outputs byte for byte
# in a scratch directory without modifying committed receipts. Exits non-zero on any child
# failure or parity mismatch. Pass --self-test to run negative controls on the wrapper itself.
set -u
cd "$(dirname "$0")" || exit 1
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT

check_cmd() {
  local label="$1"
  shift
  local f1="$TMP/m1.out" f2="$TMP/m2.out" f3="$TMP/m3.out"
  local e1 e2 e3 same
  python3 -I -B "$@" >"$f1" 2>&1; e1=$?
  python3 -I -O -B "$@" >"$f2" 2>&1; e2=$?
  python3 -I -B -W error "$@" >"$f3" 2>&1; e3=$?
  if cmp -s "$f1" "$f2" && cmp -s "$f1" "$f3"; then
    same=identical
  else
    same=DIFFER
  fi
  echo "$label: exits $e1 $e2 $e3, outputs $same"
  if [ "$e1" -ne 0 ] || [ "$e2" -ne 0 ] || [ "$e3" -ne 0 ] || [ "$same" != "identical" ]; then
    return 1
  fi
  return 0
}

run_self_test() {
  local fail_py="$TMP/ctrl_fail.py"
  local diff_py="$TMP/ctrl_diff.py"
  cat >"$fail_py" <<'EOF'
import sys
print("identical-failure-output")
sys.exit(2)
EOF
  cat >"$diff_py" <<'EOF'
print("opt" if not __debug__ else "dbg")
EOF
  if check_cmd "self-test-fail" "$fail_py" >/dev/null; then
    echo "SELF-TEST FAILED: failing child returned 0"
    return 1
  fi
  if check_cmd "self-test-diff" "$diff_py" >/dev/null; then
    echo "SELF-TEST FAILED: diverging output returned 0"
    return 1
  fi
  echo "self-test: failing-child and parity-mismatch controls both rejected"
  return 0
}

if [ "${1:-}" = "--self-test" ]; then
  run_self_test
  exit $?
fi

# Optional argument: the folder of the derivation scripts checked black-box (default ../../scripts).
THEIRS="${1:-$(cd ../../scripts && pwd)}"
status=0

if ! check_cmd "exact_refute.py" exact_refute.py; then
  status=1
elif [ -f ../out/exact_refute.txt ] && ! cmp -s "$TMP/m1.out" ../out/exact_refute.txt; then
  echo "exact_refute.py: committed ../out/exact_refute.txt DIFFERS"
  status=1
fi

check_cmd "tie_search.py" tie_search.py || status=1
check_cmd "blackbox_their_null.py" blackbox_their_null.py "$THEIRS" || status=1
run_self_test || status=1

exit "$status"

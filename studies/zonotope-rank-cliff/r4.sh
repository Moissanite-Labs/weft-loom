#!/bin/sh
# Offline check of the whole study. Stage 1 pins every file before any Lean or Python runs.
# Stage 2 builds and replays the Lean library from nothing. Stage 3 runs the exact Python
# checker in three interpreter modes, the empty-input check and 111 faults. Stage 4 checks
# that nothing in the study changed.
set -eu
LC_ALL=C
export LC_ALL

fail() {
    echo "r4.sh: $1" >&2
    exit 1
}

# Neither r4.sh nor the bundle directory may be a symlink. A symlink above the bundle is fine,
# since macOS has /tmp -> /private/tmp. BUNDLE_DIR is the path as the caller sees it, made
# absolute with . and .. removed. For ./r4.sh it is $PWD, so cd into a symlink is caught too.
if [ -L "$0" ] || [ -L "$(dirname -- "$0")" ]; then
    fail "stage 1: symlinked bundle root forbidden"
fi
ROOT="$(CDPATH= cd -P -- "$(dirname -- "$0")" && pwd -P)"
BUNDLE_DIR="$(CDPATH= cd -L -- "$(dirname -- "$0")" && pwd -L)"
if [ -L "$BUNDLE_DIR" ] || [ "$(CDPATH= cd -P -- "$BUNDLE_DIR" && pwd -P)" != "$ROOT" ]; then
    fail "stage 1: symlinked bundle root forbidden, run it from $ROOT"
fi
cd "$ROOT"

EXPECTED_MANIFEST_LINES=44
EXPECTED_VERDICT_SHA256="e2fe1f1e6cfaa3e230e5475beb3eebf057726fcdc28acb52c9fff678b3f7235d"
EXPECTED_BUNDLE_TREE_SHA256="08c6dfbb233e82739c6cbacf774008bbb7ad3c981ffe835b42932a3903a9ca9b"

EXPECTED_DIRS="data
lean
lean/ZonotopeRankCliff
src
vendor
vendor/counterfactual_harness"

sha256_of() {
    shasum -a 256 "$1" | awk '{print $1}'
}

tree_sha() {
    grep -v '  r4\.sh$' SHA256SUMS | LC_ALL=C sort -k2 | shasum -a 256 | awk '{print $1}'
}

check_absent() {
    if [ -e lean/.lake ] || [ -L lean/.lake ]; then
        fail "$1: lean/.lake must not exist"
    fi
    if [ -n "$(find . -type l)" ]; then
        fail "$1: symlink forbidden"
    fi
}

# The file lists below never mention an empty directory, so directories have their own list.
check_dirs() {
    if [ -n "$(find . -name __pycache__)" ]; then
        fail "$1: __pycache__ forbidden"
    fi
    ACTUAL_DIRS="$(find . -mindepth 1 -type d | sed 's|^\./||' | LC_ALL=C sort)"
    if [ "$ACTUAL_DIRS" != "$EXPECTED_DIRS" ]; then
        fail "$1: directories on disk differ from the pinned list"
    fi
}

check_file_set() {
    ACTUAL_FILES="$(find . ! -type d ! -path './SHA256SUMS' | sed 's|^\./||' | LC_ALL=C sort)"
    MANIFEST_FILES="$(sed 's/^[0-9a-f]*  //' SHA256SUMS | LC_ALL=C sort)"
    if [ "$ACTUAL_FILES" != "$MANIFEST_FILES" ]; then
        fail "$1: files on disk differ from SHA256SUMS"
    fi
}

check_digests() {
    if ! shasum -a 256 --strict -c SHA256SUMS > /dev/null 2>&1; then
        fail "$1: SHA256SUMS digest mismatch"
    fi
    if [ "$(tree_sha)" != "$EXPECTED_BUNDLE_TREE_SHA256" ]; then
        fail "$1: bundle tree digest mismatch"
    fi
    if [ "$(sha256_of data/z1a_verdict.json)" != "$EXPECTED_VERDICT_SHA256" ]; then
        fail "$1: data/z1a_verdict.json digest mismatch"
    fi
}

# Stage 1. No Lean, no Python, nothing written.
check_absent "stage 1"
check_dirs "stage 1"
if [ ! -f SHA256SUMS ] || [ -n "$(tail -c 1 SHA256SUMS)" ]; then
    fail "SHA256SUMS missing or without trailing newline"
fi
if grep -qvE '^[0-9a-f]{64}  [A-Za-z0-9._][A-Za-z0-9._/-]*$' SHA256SUMS; then
    fail "malformed SHA256SUMS line"
fi
if grep -qE '  (\.git/|lean/\.lake/|(.*/)?SHA256SUMS$|(.*/)?__pycache__/|(.*/)?\.\.?(/|$))' SHA256SUMS; then
    fail "forbidden path in SHA256SUMS"
fi
MANIFEST_LINES="$(wc -l < SHA256SUMS | tr -d '[:space:]')"
if [ "$MANIFEST_LINES" -ne "$EXPECTED_MANIFEST_LINES" ]; then
    fail "expected $EXPECTED_MANIFEST_LINES manifest lines, got $MANIFEST_LINES"
fi
check_file_set "stage 1"
check_digests "stage 1"
echo "Stage 1: $MANIFEST_LINES files match SHA256SUMS, 6 directories, tree and verdict pins match"

TMPDIR_R4="$(mktemp -d "${TMPDIR:-/tmp}/z1a_r4.XXXXXX")"
trap 'rm -rf "$TMPDIR_R4" "$ROOT/lean/.lake"' EXIT
trap 'exit 1' HUP INT TERM
# Stage 4 compares against these, so resealing SHA256SUMS during the run does not help.
cp SHA256SUMS "$TMPDIR_R4/SHA256SUMS.orig"
R4_ORIG_SHA="$(sha256_of r4.sh)"

# Run a command quietly. Show its output only when it fails.
quiet() {
    LOG="$TMPDIR_R4/$1.log"
    shift
    if ! "$@" > "$LOG" 2>&1; then
        cat "$LOG" >&2
        fail "command failed: $*"
    fi
}

# Stage 2. Cold Lean build, signature lock, axiom receipt and kernel replay.
LEAN_NUM_THREADS=1
export LEAN_NUM_THREADS
cd "$ROOT/lean"
quiet build lake build
quiet build_audit lake build Audit
if grep -qiE '(^|[^a-z])(warning|error):' "$TMPDIR_R4/build.log" "$TMPDIR_R4/build_audit.log"; then
    fail "Lean build is not free of warnings"
fi
quiet signatures lake env lean -DwarningAsError=true CheckSignatures.lean
if ! grep -q '^CheckSignatures OK: ' "$TMPDIR_R4/signatures.log"; then
    fail "CheckSignatures did not report success"
fi
quiet receipt lake env lean -DwarningAsError=true VerifyAxioms.lean
if ! cmp -s "$TMPDIR_R4/receipt.log" "$ROOT/data/z1a_lean_axioms_receipt.txt"; then
    fail "axiom output differs from data/z1a_lean_axioms_receipt.txt"
fi
# The three replays are independent, so they run side by side.
lake env leanchecker --fresh ZonotopeRankCliff > "$TMPDIR_R4/replay1.log" 2>&1 & PID1=$!
lake env leanchecker --fresh CheckSignatures > "$TMPDIR_R4/replay2.log" 2>&1 & PID2=$!
lake env leanchecker --fresh VerifyAxioms > "$TMPDIR_R4/replay3.log" 2>&1 & PID3=$!
REPLAY_OK=1
wait "$PID1" || REPLAY_OK=0
wait "$PID2" || REPLAY_OK=0
wait "$PID3" || REPLAY_OK=0
if [ "$REPLAY_OK" -ne 1 ]; then
    cat "$TMPDIR_R4/replay1.log" "$TMPDIR_R4/replay2.log" "$TMPDIR_R4/replay3.log" >&2
    fail "leanchecker --fresh failed"
fi
cd "$ROOT"
rm -rf "$ROOT/lean/.lake"
sed 's/^/Stage 2: /' "$TMPDIR_R4/signatures.log"
echo "Stage 2: cold build without warnings, axiom receipt identical, leanchecker --fresh passed on 3 modules"

# Stage 3. Exact Python checker. The runs only read the study, so they run side by side.
VERIFY=src/verify_z1a_zonotope.py
python3 -I -B "$VERIFY" --out-json "$TMPDIR_R4/m1.json" 2> "$TMPDIR_R4/m1.err" & PID1=$!
python3 -I -O -B "$VERIFY" --out-json "$TMPDIR_R4/m2.json" 2> "$TMPDIR_R4/m2.err" & PID2=$!
python3 -I -B -W error "$VERIFY" --out-json "$TMPDIR_R4/m3.json" 2> "$TMPDIR_R4/m3.err" & PID3=$!
python3 -I -B "$VERIFY" --fault-test --out-json "$TMPDIR_R4/faults.json" 2> "$TMPDIR_R4/faults.err" & PID4=$!
PY_OK=1
wait "$PID1" || PY_OK=0
wait "$PID2" || PY_OK=0
wait "$PID3" || PY_OK=0
wait "$PID4" || PY_OK=0
for run in m1 m2 m3 faults; do
    if [ -s "$TMPDIR_R4/$run.err" ] || [ ! -s "$TMPDIR_R4/$run.json" ]; then
        PY_OK=0
    fi
done
if [ "$PY_OK" -ne 1 ]; then
    cat "$TMPDIR_R4"/m?.err "$TMPDIR_R4/faults.err" >&2
    for run in m1 m2 m3 faults; do
        if [ -f "$TMPDIR_R4/$run.json" ]; then cat "$TMPDIR_R4/$run.json" >&2; fi
    done
    fail "Python checker failed"
fi
if ! cmp -s "$TMPDIR_R4/m1.json" "$TMPDIR_R4/m2.json" || ! cmp -s "$TMPDIR_R4/m1.json" "$TMPDIR_R4/m3.json"; then
    fail "the three Python modes disagree"
fi
python3 -I -B -c '
import json, sys
def _no_flt(tok):
    raise SystemExit(f"float or non-finite JSON token forbidden: {tok}")
with open(sys.argv[1], encoding="utf-8") as f:
    run = json.loads(f.read(), parse_float=_no_flt, parse_constant=_no_flt)
with open(sys.argv[2], encoding="utf-8") as f:
    faults = json.loads(f.read(), parse_float=_no_flt, parse_constant=_no_flt)
if not (isinstance(run, dict) and run.get("all_ok") is True
        and type(run.get("frames")) is int and run.get("frames") == 100
        and run.get("grade_accepted") is True
        and isinstance(run.get("verdict_grade"), dict)
        and run["verdict_grade"].get("final_score") == "1.000000000000"):
    raise SystemExit("verdict is not a full pass")
if not (isinstance(faults, dict) and faults.get("fault_test_all_caught") is True
        and type(faults.get("caught")) is int and faults.get("caught") == 111
        and type(faults.get("total")) is int and faults.get("total") == 111):
    raise SystemExit("fault suite is not 111/111")
' "$TMPDIR_R4/m1.json" "$TMPDIR_R4/faults.json"
if [ "$(sha256_of data/z1a_verdict.json)" != "$EXPECTED_VERDICT_SHA256" ]; then
    fail "data/z1a_verdict.json changed during the run"
fi
mkdir "$TMPDIR_R4/empty"
EMPTY_RC=0
python3 -I -B "$VERIFY" --root "$TMPDIR_R4/empty" > "$TMPDIR_R4/empty.json" || EMPTY_RC=$?
if [ "$EMPTY_RC" -ne 2 ] || ! grep -q CS33_NO_INPUT "$TMPDIR_R4/empty.json"; then
    fail "expected CS33_NO_INPUT with exit 2, got $EMPTY_RC"
fi
echo "Stage 3: 100 frames, score 1.000000000000 in 3 identical modes, empty input exits 2, 111/111 faults caught"

# Stage 4. The study is unchanged. The file and directory lists come last, so late extras are still seen.
if ! cmp -s "$TMPDIR_R4/SHA256SUMS.orig" SHA256SUMS; then
    fail "stage 4: SHA256SUMS changed during the run"
fi
if [ "$(sha256_of r4.sh)" != "$R4_ORIG_SHA" ]; then
    fail "stage 4: r4.sh changed during the run"
fi
if ! shasum -a 256 --strict -c "$TMPDIR_R4/SHA256SUMS.orig" > /dev/null 2>&1; then
    fail "stage 4: digest mismatch against the stage 1 manifest"
fi
if [ "$(tree_sha)" != "$EXPECTED_BUNDLE_TREE_SHA256" ]; then
    fail "stage 4: bundle tree digest mismatch"
fi
if [ "$(sha256_of data/z1a_verdict.json)" != "$EXPECTED_VERDICT_SHA256" ]; then
    fail "stage 4: data/z1a_verdict.json digest mismatch"
fi
echo "Stage 4: SHA256SUMS, r4.sh and all digests unchanged, checking for leftovers"
check_absent "stage 4"
check_file_set "stage 4"
check_dirs "stage 4"
echo "r4.sh: PASS"

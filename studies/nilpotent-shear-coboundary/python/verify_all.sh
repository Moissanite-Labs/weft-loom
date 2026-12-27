#!/bin/sh
set -eu
cd "$(dirname "$0")"

exec python3 -I -B - <<'PY'
import hashlib
import json
import subprocess
import sys


def require(condition, message):
    if not condition:
        raise SystemExit(message)


modes = (("-I", "-B"), ("-I", "-O", "-B"), ("-I", "-B", "-W", "error"))
baseline = None
for mode in modes:
    completed = subprocess.run(
        [sys.executable, *mode, "x1_fault_suite.py", "--verify-all"],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False,
    )
    status = " ".join(mode)
    if completed.stderr:
        sys.stderr.buffer.write(completed.stderr)
    require(completed.returncode == 0 and not completed.stderr,
            f"{status} failed or produced stderr (exit {completed.returncode})")
    require(completed.stdout and (baseline is None or completed.stdout == baseline),
            f"{status} produced different stdout")
    baseline = completed.stdout

report = json.loads(baseline)
algebra, faults, nanbeige = (report[key] for key in ("algebra", "faults", "nanbeige"))
require(algebra["offline"]["status"] == "PASS" and algebra["harness"]["all_gates_passed"]
        and algebra["suite_frames"] == 21600 and algebra["positive_controls"] == 4,
        "offline and harness evidence checks failed")
require(faults["status"] == "PASS" and faults["planted_faults"] == 48 and faults["clean_twins"] == 48
        and len(faults["killed"]) == 48 and faults["distinct_error_codes"] == 37 and report["syntax"] == "PASS",
        "planted fault, twin, or AST coverage is incomplete")
require(nanbeige["synthetic_rollout_grader"] == "PASS" and nanbeige["synthetic_prefixes"] == 4608
        and nanbeige["synthetic_replays"] == 9216 and nanbeige["acquisition_status"] == "PENDING_LIVE_SILICON_RUN",
        "wrong rollout evidence or scope")
sys.stdout.flush()
sys.stdout.buffer.write(baseline)
sys.stdout.flush()
print(f"PASS {len(modes)}/{len(modes)} isolated modes, byte-identical stdout, zero stderr")
print(f"stdout_sha256 {hashlib.sha256(baseline).hexdigest()}")
PY

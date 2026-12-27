#!/bin/sh
set -eu
cd "$(dirname "$0")"
lake build
lake env leanchecker --fresh Highway
output=$(lake env lean Audit.lean)
printf '%s\n' "$output"
printf '%s\n' "$output" | python3 -I -B -c '
from pathlib import Path
import re
import sys
source = Path("Highway.lean").read_text()
audit = Path("Audit.lean").read_text()
names = re.findall(r"^theorem (\w+)", source, re.M)
requested = re.findall(r"^#print axioms Highway\.(\w+)$", audit, re.M)
if not names or names != requested or len(names) != len(set(names)):
    raise SystemExit("Incomplete declaration coverage")
rows = sys.stdin.read().splitlines()
if len(rows) != len(names):
    raise SystemExit("Incomplete audit output")
for name, line in zip(names, rows):
    key = repr("Highway."+name)
    if line == key+" does not depend on any axioms":
        continue
    head = key+" depends on axioms: ["
    if not line.startswith(head) or not line.endswith("]"):
        raise SystemExit(line)
    if set(line[len(head):-1].split(", ")) - {"propext","Classical.choice","Quot.sound"}:
        raise SystemExit(line)
print(len(names), "named theorems checked")
'

#!/bin/sh
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
test "$(head -1 Transfer.lean)" = "import Init"
test "$(grep -c '^import ' Transfer.lean)" = 1
if grep -nE '\b(sor''ry|adm''it|axi''om|native_''decide|un''safe|implemented_''by|Flo''at)\b' ./*.lean; then
    exit 1
fi
awk '/^theorem /{print "#print axioms Transfer."$2}' Transfer.lean > "$tmp/needed"
grep '^#print axioms ' Check.lean > "$tmp/found"
diff -u "$tmp/needed" "$tmp/found"
lean --version
lake build
lake env leanchecker --fresh
echo "Fresh kernel replay completed"
lake env lean Check.lean > "$tmp/checked"
cat "$tmp/checked"
python3 -I -B - "$tmp/checked" <<'PY'
import re
import sys
from pathlib import Path
expected = re.findall(r'^theorem (\w+)', Path('Transfer.lean').read_text(), re.M)
out = Path(sys.argv[1]).read_text()
matches = re.findall(r"'Transfer\.(\w+)' (?:depends on axioms: \[([^\]]*)\]|does not depend on any axioms)", out)
if not expected or [name for name,_ in matches] != expected:
    raise SystemExit('Incomplete declaration audit')
base = set()
for name,items in matches:
    base.update(items.replace('\n','').replace(' ','').split(',') if items else [])
if base - {'propext','Classical.choice','Quot.sound'}:
    raise SystemExit('Unexpected dependency')
print(len(matches),'named theorems replayed')
print('Dependencies',', '.join(sorted(base)))
PY

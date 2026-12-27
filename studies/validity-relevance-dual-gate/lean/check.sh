#!/usr/bin/env bash
set -eu -o pipefail
cd "$(dirname "$0")"
export LEAN_NUM_THREADS=4
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
awk '/^theorem / {print "#print axioms Gate."$2}' Highway.lean > "$tmpdir/expected"
grep '^#print axioms ' Audit.lean > "$tmpdir/observed"
diff -u "$tmpdir/expected" "$tmpdir/observed"
if grep -Enw 'sorry|admit|axiom|native_decide|unsafe|implemented_by|Float' ./*.lean; then
    exit 1
fi
test "$(grep '^import ' Highway.lean)" = 'import Init'
test "$(grep '^import ' Audit.lean)" = 'import Highway'
lean --version
lake build
lake env leanchecker --fresh
echo "Fresh kernel replay passed"
lake env lean Audit.lean | tee "$tmpdir/deps"
awk '
/does not depend on any axioms/ {n++; next}
/depends on axioms:/ {
  sub(/^.*depends on axioms: /,"")
  gsub(/propext|Classical\.choice|Quot\.sound|\[|\]|,| /,"")
  if (length($0)) exit 1
  n++; next
}
{exit 1}
END {if (n!=want) exit 1; print n, "declarations checked"}' want="$(wc -l < "$tmpdir/observed")" "$tmpdir/deps"

#!/usr/bin/env bash
# Run in a throwaway copy of the Lean project.
set -euo pipefail
toolchain=leanprover/lean4:v4.37.1
[[ $(cat lean-toolchain) == "$toolchain" ]]
export ELAN_TOOLCHAIN="$toolchain"
installed="${ELAN_HOME:-$HOME/.elan}/toolchains/leanprover--lean4---v4.37.1"
if [[ -d "$installed/bin" ]]; then
  export PATH="$installed/bin:$PATH"
  export ELAN_HOME="$PWD/.elan"
  mkdir -p "$ELAN_HOME/toolchains"
  ln -s "$installed" "$ELAN_HOME/toolchains/leanprover--lean4---v4.37.1"
fi
lean --version | grep -F 'version 4.37.1'
[[ $(grep '^import ' SiliForge.lean) == "import Init" ]]
if grep -En '\b(sorry|admit|axiom|unsafe|native_decide)\b' SiliForge.lean; then exit 1; fi
lake build --wfail
lake env "$HOME/.local/bin/leanchecker" --fresh -v SiliForge
echo "Fresh replay passed"
cp SiliForge.lean Probe.lean
awk '/^theorem / {print "#print axioms SiliForge."$2}' SiliForge.lean >> Probe.lean
lake env lean Probe.lean > actual.txt
awk '/^theorem / {print "\047SiliForge."$2"\047 does not depend on any axioms"}' SiliForge.lean > expected.txt
[[ $(wc -l < expected.txt) -eq 32 ]]
diff -u expected.txt actual.txt
cat actual.txt

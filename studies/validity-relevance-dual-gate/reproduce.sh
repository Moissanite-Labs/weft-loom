#!/usr/bin/env bash
set -eu -o pipefail
cd "$(dirname "$0")"
source_dir=$PWD
if test -f SHA256SUMS; then
    sha256sum -c SHA256SUMS
fi
sha256sum -c PREREGISTRATION.sha256
export OMP_NUM_THREADS=4 CUDA_VISIBLE_DEVICES=""
work=$(mktemp -d)
trap 'python3 -I -B -c "import shutil, sys; shutil.rmtree(sys.argv[1])" "$work"' EXIT
cp ./*.py PREREGISTRATION.* "$work/"
mkdir "$work/lean"
cp lean/{*.lean,check.sh,lean-toolchain,lakefile.toml,lake-manifest.json} "$work/lean/"
cd "$work"
for script in benchmark.py stress.py diagnostics.py replay_modes.py; do
    python3 -I -B -W error "$script"
done
for file in *.csv *.json oracle_replay.txt; do
    cmp "$source_dir/$file" "$file"
done
./lean/check.sh > lean_replay.txt 2>&1 || { cat lean_replay.txt; exit 1; }
diff -u <(grep "^'Gate\." "$source_dir/lean_replay.txt") <(grep "^'Gate\." lean_replay.txt)
tail -1 lean_replay.txt
echo "All numerical artifacts and theorem dependencies reproduced"

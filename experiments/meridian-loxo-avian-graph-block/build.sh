#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
export CUDA_VISIBLE_DEVICES="" OMP_NUM_THREADS=2 PYTHONDONTWRITEBYTECODE=1
mkdir -p ../work/tmp
export TMPDIR="$PWD/../work/tmp"
flags=(-O3 -std=c++17 -Wall -Wextra -Werror -ffp-contract=off)
"${CXX:-g++}" "${flags[@]}" -fPIC -shared cpp/block.cpp -o ../work/block.so
"${CXX:-g++}" "${flags[@]}" cpp/test.cpp -lgmpxx -lgmp -o ../work/cpp_test
../work/cpp_test

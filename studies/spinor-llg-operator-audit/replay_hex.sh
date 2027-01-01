#!/usr/bin/env bash
# CPU-only replay, no writes to the external tree.
set -euo pipefail
cd "$(dirname "$0")"
export CUDA_VISIBLE_DEVICES="" OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 MKL_NUM_THREADS=1
ulimit -v 2600000
HEX="${1:?usage: bash replay_hex.sh /path/to/HexODE}"
PY="${PY_NUMPY:-python3}"
python3 -I -B inspect_s7.py "$HEX/weights" > s7_weights.txt
g++ -O1 -std=c++17 -mavx2 -mfma -mf16c -fPIC -shared -I"$HEX/src" s7_cpu.cpp -o s7_probe.so
"$PY" -I -B -W error probe_s7.py "$HEX" > s7_probe.txt
g++ -O1 -std=c++20 -mavx2 -mfma -mf16c -mbmi2 -mpopcnt -I"$HEX/src" "$HEX/tests/test_symmetry_and_parity.cpp" -pthread -o cpu_ref
./cpu_ref "$HEX"/{weights/hexode_champion_128k.bin,data/ref_vectors_champion.bin,weights/hexode_s7_28ep_128k.bin,data/ref_vectors_s7.bin,weights/hexode_s8_spinorflow_128k.bin,data/ref_vectors_s8.bin} > cpu_ref.txt
grep ' max ' s7_probe.txt
tail -1 cpu_ref.txt

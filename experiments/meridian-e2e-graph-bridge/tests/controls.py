"""Reconstruct rounding failures. Check model and result tampering."""
import csv
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np

from certify import indexed, read
from reference import DEN, GRID, SHAPES, TASKS, margin, predict, read_model, verify


def round_tensor(a, bits):
    # Round to nearest with ties away from zero, then put on the inference grid.
    step = np.abs(a).max()/((1 << (bits-1))-1)
    q = np.floor(np.abs(a)/step+.5)
    return (np.sign(a)*np.floor(q*step+.5)).astype(np.int64)


def audit_rounding(root):
    report = indexed(root, 'routing')
    hits = {(int(r['seed']), TASKS.index(r['task']), r['method']): int(r['correct'])
            for r in read(root, 'accuracy') if r['length'] == '2048'}
    details = []
    for seed in range(10):
        for t, (v, k, d) in enumerate(SHAPES):
            data = (root/'models'/f'{TASKS[t]}_{seed}_0.mrd').read_bytes()
            full, w, _ = read_model(data, t, 0)
            head = np.frombuffer(data, '<i4', d, 4).astype(np.int64)
            gold = full.argmax(axis=1)
            for rate in (3, 4):
                key = seed, t, 'rtn'+str(rate)
                row = report[key]
                x, h = round_tensor(w, rate), round_tensor(head, rate)
                z = np.clip(x, -GRID, GRID) @ h
                got = z.argmax(axis=1)
                wrong = np.nonzero(got != gold)[0]
                wrong_tie = sum(int(z[i, gold[i]] == z[i, got[i]]) for i in wrong)
                gap = margin(z, gold)
                verify(len(wrong) == int(row['wrong']) and int(row['gap_q40']) == gap*DEN
                       and int(row['epsilon_q40']) == int(np.abs(z-full).max()), 'RTN metrics')
                verify(row['token_gold_selected'].split() ==
                       [f'{i}/{gold[i]}/{got[i]}' for i in wrong], 'RTN wrong token list')
                verify(len(wrong) or hits[key] == 200, 'unexplained failures')
                details.append([seed, TASKS[t], rate, int(np.sum(x == 0)), x.size, str(gap),
                                wrong_tie, len(wrong)-wrong_tie, hits[key]])
    with (root/'failures.csv').open('w') as f:
        w = csv.writer(f, lineterminator='\n')
        w.writerow(['seed','task','bits','zero_weights','backbone','signed_margin',
                    'lost_tie','outscored','correct_2048_of_200'])
        w.writerows(details)


def check_timings(root):
    grouped = defaultdict(dict)
    for r in read(root, 'throughput'):
        t, n = r['task'], int(r['length'])
        verify(int(r['ns']) > 0 and int(r['tokens_per_s']) ==
               int(1.e9*n*int(r['repetitions'])/int(r['ns'])), 'timing')
        verify(int(r['peak_array_bytes']) >= n*4, 'array bytes')
        grouped[t, n][r['mode']] = r['checksum']
    verify(len(grouped) == 12 and all(set(g) == {'stream','batch','forward'}
           and len(set(g.values())) == 1 for g in grouped.values()), 'benchmark parity')


def negative_tests(root, exe, tmp):
    def call(model, bits, mode, sample, success):
        res = subprocess.run([exe, 'predict', model, str(bits), mode], input=sample,
                             text=True, capture_output=True, timeout=10)
        verify(res.returncode == (0 if success else 1), 'input validation')
        return res.stdout
    for t, name in enumerate(TASKS):
        path = root/'models'/f'{name}_0_3.mrd'
        raw = path.read_bytes()
        q, _, _ = read_model(raw, t, 3)
        for mode in ('stream', 'batch'):
            expected = predict(t, q.argmax(axis=1), [0,1,2,3])
            result = call(path, 3, mode, '0 1 2 3\n', True)
            verify(list(map(int, result.split())) == expected, 'raw prediction')
            for text in ('-1', str(q.shape[0]), '1 no', '99999999999999'):
                call(path, 3, mode, text, False)
        call(path, 4, 'batch', '1', False)
        call(path, 3, 'broken', '1', False)
        bad = tmp/'damaged.mrd'
        for altered in [raw[:-1], raw+b'x', raw[:4]+bytes([raw[4]^1])+raw[5:]]:
            bad.write_bytes(altered)
            call(bad, 3, 'stream', '0', False)
            try:
                read_model(altered, t, 3)
            except ValueError:
                continue
            raise RuntimeError('damaged model accepted')


if __name__ == '__main__':
    root, exe, tmp = map(Path, sys.argv[1:])
    audit_rounding(root)
    check_timings(root)
    negative_tests(root, exe.resolve(), tmp)
    print('rounding controls, timing parity and damaged inputs checked')

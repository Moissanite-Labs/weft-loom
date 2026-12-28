"""Replay packed scores, export closed kernel checks and audit all trials."""
import csv
import json
import sys
from collections import defaultdict
from fractions import Fraction
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'src'))
from reference import (DEN, SHAPES, TASKS, margin, predict, read_model,
                       reference_action, verify)


def ints(s):
    return list(map(int, s.split()))


def read(root, name):
    with (root/(name+'.csv')).open() as f:
        yield from csv.DictReader(f)


def indexed(root, name):
    rows = list(read(root, name))
    table = {(int(r['seed']), TASKS.index(r['task']), r['method']): r for r in rows}
    verify(len(table) == len(rows), 'duplicate key')
    return table


def check_models(root, lean):
    report = indexed(root, 'routing')
    rows = defaultdict(list)
    for r in read(root, 'scores'):
        rows[int(r['seed']), TASKS.index(r['task']), int(r['bits'])].append(r)
    verify(len(rows) == 120, 'model count')
    summaries, routes, substitutions = [], {}, {}
    source = ['namespace Images', 'set_option maxRecDepth 4096',
              'set_option maxHeartbeats 10000000']
    for seed in range(10):
        for t, (v, k, d) in enumerate(SHAPES):
            for b in (0, 3, 4):
                name = 'full' if not b else 'braid'+str(b)
                meta = report[seed, t, name]
                records = rows[seed, t, b]
                verify([int(r['token']) for r in records] == list(range(v)), 'missing token')
                symbols = [int(r['symbol']) for r in records]
                verify(sorted(symbols) == list(range(v)), 'invalid substitution')
                verify(substitutions.setdefault((seed, t), symbols) == symbols, 'inconsistent key')
                expected = [reference_action(t, s) for s in symbols]
                verify([int(r['reference']) for r in records] == expected, 'reference mismatch')
                data = (root/'models'/f'{TASKS[t]}_{seed}_{b}.mrd').read_bytes()
                q, features, vq = read_model(data, t, b)
                stored = np.array([ints(r['scores_q40']) for r in records], dtype=np.int64)
                verify(np.array_equal(q, stored), 'score mismatch')
                if not b:
                    full = q
                    gamma = margin(full, expected)
                    centered = features.astype(float)-features.mean()
                    kurt = (centered**4).mean()/(centered**2).mean()**2
                    verify(np.isclose(kurt, float(meta['kurtosis']), rtol=1e-12), 'kurtosis')
                else:
                    verify(vq == (kurt > 50) and meta['gate'] == ('vq' if vq else 'w80'), 'gate')
                    verify(int(meta['protected']) == d and d*100 < 3*(v*k+1)*d, 'head size')
                    verify(8*len(data) <= b*(v*k+1)*d, 'size')
                verify(len(data) == int(meta['bytes']), 'byte count')
                eps = Fraction(int(np.abs(q-full).max()), DEN)
                gap = margin(q, expected)
                verify(gamma > 2*eps and gap > 0 and meta['sufficient'] == '1', 'gap')
                verify(gap*DEN == int(meta['gap_q40']) and
                       eps*DEN == int(meta['epsilon_q40']), 'reported margin')
                routes[seed, t, b] = q.argmax(axis=1).tolist()
                verify(routes[seed, t, b] == expected, 'route')
                summaries.append(dict(seed=seed, task=TASKS[t], bits=b, gamma=str(gamma),
                                      gap=str(gap), epsilon=str(eps), bpw=8*len(data)/((v*k+1)*d)))
                # Positive shift is common to every image. This preserves
                # the exact score gaps, with no floating literals in the proof.
                label = f't{t}s{seed}b{b}'
                payload = ',\n'.join(f'({a}, {xs})' for a, xs in
                                     zip(expected, (q+2**52).tolist(), strict=True))
                source += [f'noncomputable def {label} : List Meridian.Table.Row := [',
                           payload+']',
                           f'theorem {label}_ok : Meridian.Table.check {label} = true := by decide',
                           f'#print axioms {label}_ok']
    source += ['end Images', '']
    if lean:
        verify(lean.read_text().endswith('\n'+'\n'.join(source)), 'stale proof table')
    return summaries, routes, substitutions


def audit(root, routes, substitutions):
    count = 0
    for r in read(root, 'probes'):
        seed, task = int(r['seed']), TASKS.index(r['task'])
        verify(ints(r['symbols']) == substitutions[seed, task], 'vocabulary')
        x, y = ints(r['input']), ints(r['answer'])
        for b in (0, 3, 4):
            verify(predict(task, routes[seed, task, b], x) == y, 'independent execution')
        verify(y == ints(r['stream']) == ints(r['scan']), 'scan')
        count += 1
    verify(count == 360, 'probe count')
    train = indexed(root, 'training')
    verify(len(train) == 160, 'training records')
    errors = []
    for (seed, t, method), r in train.items():
        v, k, d = SHAPES[t]
        verify(int(r['params']) == (v*k+1)*d, 'parameter count')
        verify(0 < int(r['max_length']) <= 16 and int(r['examples']) == 200, 'training range')
        if method == 'full':
            verify(float(r['initial_bridge_loss']) > float(r['loss'])
                   and int(r['train_correct']) == 200, 'training fit')
        errors.append(float(r['fd_error']))
    verify(all(0 <= e < 1e-8 for e in errors), 'gradient test')
    totals = defaultdict(lambda: defaultdict(lambda: [0, 0, 0, 0]))
    seen = set()
    for r in read(root, 'accuracy'):
        s, t, name, n = int(r['seed']), TASKS.index(r['task']), r['method'], int(r['length'])
        good = int(r['correct'])
        key = (s, t, name, n)
        verify(0 <= s < 10 and key not in seen and r['trials'] == '200'
               and 0 <= good <= 200, 'trial record')
        seen.add(key)
        if name in ('full', 'braid3', 'braid4'):
            verify(good == 200, 'generalisation')
        totals[name][n][t] += good
    verify(len(totals) == 24 and len(seen) == 40*24*7, 'coverage')
    for table in totals.values():
        verify(sorted(table) == [16, 32, 64, 128, 512, 1024, 2048], 'length coverage')
    verify(all(sum(totals['rtn'+b][2048]) < 8000 for b in ('3', '4')), 'RTN control')
    return dict(correct_by_task=totals, trials_per_task=2000, order=TASKS,
                max_fd=max(errors), probe_words=count, score_error=0, output_mismatches=0)


def main():
    root = Path(sys.argv[1])
    lean = Path(sys.argv[2]) if len(sys.argv) == 3 else None
    margins, routes, substitutions = check_models(root, lean)
    summary = audit(root, routes, substitutions)
    summary['images'] = margins
    (root/'summary.json').write_text(json.dumps(summary, indent=2, sort_keys=True)+'\n')
    print('verified', len(routes), 'images, maximum finite difference error', summary['max_fd'])


if __name__ == '__main__':
    main()

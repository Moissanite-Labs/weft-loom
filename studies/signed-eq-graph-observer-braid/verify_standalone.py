"""Standalone fresh-clone verifier for the sealed GPU study.

Stdlib only. No network, no GPU, no external caches, no bare asserts.
Replays every checkable identity and gate from the shipped records:

- the preregistration seal and the pinned hashes of the released scripts
- the exact modal contraction law rho_gamma^2 and the crossover rule
  rho_-2 < rho_0  iff  b/a > 2q/(1+q), against the recorded E1 diagnostics
- the exact KL/NLL split identity  dNLL - dKL = p^T d - d_y  on all 48
  decomposed E3 windows, against the M2 baseline rows
- every preregistered gate threshold, by recomputing the Law-4 decisions
  from E1/E2/E3.json plus NVML_TELEMETRY.json and comparing them to
  STAGE1_VERDICT.json, and by regenerating all four CSV tables byte for byte
- the NVML meter arithmetic, the completed and excluded energy totals,
  the E2 answer counts and the windows.json split disjointness
- the historical R4 receipt internal consistency
- 46 semantic and 16 source mutations, all of which must be rejected

Prints one deterministic JSON record to stdout. run_r4.py repeats this
program under -I -B, -I -O -B and -I -B -W error and requires byte-identical
stdout, empty stderr and exit code zero in all three modes.
"""
import ast
import copy
import csv
import hashlib
import io
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import law4
from inputs import ROOT, read, need

DT = .65
C = DT / 2
RUNS = ('E1', 'E2', 'E3')
DESIGN_THRESHOLD = 0.19728557402004587
COMPLETED_WH = 2.27624956757206
TOTAL_WH = 2.424005710253028
SPLIT_TOL = 1e-6


def sha256_bytes(b):
    return hashlib.sha256(b).hexdigest()


def close(a, b, tol=1e-9):
    return math.isclose(a, b, rel_tol=tol, abs_tol=tol)


def mean(xs):
    return sum(xs) / len(xs)


def rho2(a, b, g):
    q = C * C * (a * a + b * b)
    return (1 - 2 * C * (a - g * b) + (1 + g * g) * q) / (1 + 2 * C * (a - g * b) + (1 + g * g) * q)


# ---------------------------------------------------------------- checks

def check_seal(pre_text):
    seal = sha256_bytes(pre_text.encode())
    need((ROOT / 'PREREGISTRATION.sha256').read_text() == seal + '  PREREGISTRATION.json\n', 'seal')
    return seal


def check_pins(pre, overrides=None):
    overrides = overrides or {}
    for name, sha in pre['files'].items():
        content = overrides[name] if name in overrides else (ROOT / name).read_bytes()
        need(sha256_bytes(content) == sha, 'pin ' + name)


def check_no_asserts():
    for f in sorted(ROOT.glob('*.py')):
        tree = ast.parse(f.read_bytes())
        need(not any(isinstance(n, ast.Assert) for n in ast.walk(tree)), 'bare assert ' + f.name)


def check_gate_prose(pre):
    g1 = pre['E1']['gate']
    need('<=.85' in g1 and '>=1.15' in g1 and '<=.01' in g1, 'E1 gate prose')
    g2 = pre['E2']['gate']
    need('>=.98' in g2 and '<=.55' in g2 and '>=.30' in g2 and '<.15' in g2, 'E2 gate prose')
    g3 = pre['E3']['gate']
    need('>=2/3' in g3 and '>=18/24' in g3, 'E3 gate prose')
    need(pre['seeds'] == [14011, 14029, 14057], 'seeds')
    need(pre['host']['weights'] == 0, 'weights')
    need(pre['study'] == 'signed-eq-graph-observer-braid', 'study name')


def check_windows(w):
    for name, counts in (('wiki', [2048, 128, 256]), ('python', [128, 16, 64])):
        seen = set()
        for key, n in zip(['train', 'validation', 'test'], counts):
            rows = w[name + '_' + key]
            need(len(rows) == n and len(set(i for i, j, x in rows)) == n, 'row count ' + name)
            for i, j, x in rows:
                b = bytes.fromhex(x)
                need(i >= 0 and j >= 0 and len(b) == 65 and b[:64] not in seen and b[1:] not in seen,
                     'split overlap ' + name)
                seen.update((b[:64], b[1:]))
    ids = set()
    for tag, n in (('wiki_test', 64), ('wiki_test128', 128), ('wiki_test256', 256)):
        for i, j, x in w[tag]:
            need(i not in ids and len(bytes.fromhex(x)) == n + 1, 'test overlap ' + tag)
            ids.add(i)
    spans = sum(len(rows) for rows in w.values())
    need(spans == 2768, 'span count')
    return spans


def check_rho_law(e1):
    grid = 0
    for i in range(41):
        a = 0.9 + 0.005 * i
        for j in range(41):
            b = 0.10 + 0.005 * j
            q = C * C * (a * a + b * b)
            need((rho2(a, b, -2) < rho2(a, b, 0)) == (b / a > 2 * q / (1 + q)), 'crossover law')
            need(rho2(a, b, -2) == rho2(a, -b, 2), 'sign symmetry')
            grid += 1
    q = C * C * (1 + 0.19 * 0.19)
    thr = 2 * q / (1 + q)
    need(abs(thr - DESIGN_THRESHOLD) < 1e-12, 'design threshold')
    entries = 0
    for r in e1:
        g = r['gamma']
        if g is None:
            continue
        for blk in r['evaluation']['learned']:
            a, b = blk['a_mean'], blk['b_mean']
            q = C * C * (a * a + b * b)
            need((rho2(a, b, g) < rho2(a, b, 0)) == (b / a > 2 * q / (1 + q)), 'entry law')
            entries += 1
    need(entries == 36, 'entry count')
    ratios = [blk['ratio'] for r in e1 if r['arm'] == 'Signed' for blk in r['evaluation']['learned']]
    need(mean(ratios) < thr, 'learned ratio below crossover')
    rhos = {arm: mean([blk['rho'] for r in e1 if r['arm'] == arm for blk in r['evaluation']['learned']])
            for arm in ('Base', 'Signed', 'WrongSign')}
    need(rhos['Base'] < rhos['Signed'] < rhos['WrongSign'], 'rho ordering')
    return grid, entries, thr, mean(ratios)


def read_e3_rows(text):
    return list(csv.DictReader(io.StringIO(text)))


def check_split_identity(rows):
    base = {(r['source'], r['test_window']): r for r in rows if r['arm'] == 'M2'}
    n = 0
    for r in rows:
        if not r['log_partition']:
            continue
        b = base[(r['source'], r['test_window'])]
        dkl = float(r['kl']) - float(b['kl'])
        dnll = float(r['nll']) - float(b['nll'])
        A = float(r['log_partition'])
        pt = float(r['teacher_shift'])
        dy = float(r['label_shift'])
        need(abs(dkl - (A - pt)) < SPLIT_TOL, 'KL shift identity')
        need(abs(dnll - (A - dy)) < SPLIT_TOL, 'NLL shift identity')
        need(abs((dnll - dkl) - (pt - dy)) < SPLIT_TOL, 'split identity')
        n += 1
    need(n == 48, 'split rows')
    return n


def check_decisions(data, nv, pre, stage):
    dec = law4.decisions(data, nv, pre)
    need(dec == stage['decisions'], 'decisions replay')
    return dec


def check_tables(data, nv, texts=None):
    texts = texts or {}
    tables = law4.tables(data, nv)
    for k in ('E1', 'E2', 'E3', 'ENERGY'):
        disk = texts[k] if k in texts else (ROOT / (k + '.csv')).read_text()
        need(tables[k] == disk, 'csv ' + k)


def check_energy(nv):
    tot = sum(nv[k]['continuous']['energy_wh_run'] for k in RUNS)
    need(close(tot, COMPLETED_WH, 1e-12), 'completed Wh')
    exc = sum(x['energy_wh_run'] for x in nv['excluded_attempts'])
    need(close(tot + exc, TOTAL_WH, 1e-12), 'total Wh')
    need(len(nv['excluded_attempts']) == 2, 'excluded count')
    meters = 0
    for k in RUNS:
        ms = nv[k]['meters']
        need(close(nv[k]['metered_wh'], sum(m['energy_wh_run'] for m in ms.values()), 1e-12),
             'metered wh ' + k)
        for key, m in ms.items():
            need(close(m['energy_wh_run'], m['nvml_avg_power_w'] * m['wall_s'] / 3600), 'wh ' + key)
            need(close(m['energy_j_per_tok'] * m['tokens'], m['energy_wh_run'] * 3600), 'j/tok ' + key)
            need(close(m['energy_tok_per_j'] * m['energy_j_per_tok'], 1.0), 'tok/j ' + key)
            need(m['sample_hz'] >= 10, 'hz ' + key)
            meters += 1
    need(meters == 99, 'meter count')
    return meters, tot, exc


def check_e2_counts(e2):
    stressed = stressed_ok = canonical = canonical_ok = path = path_ok = 0
    for r in e2:
        for q in r['arms']['InvariantGraphLayer']['graph']:
            need(len(q['verified']) == 32, 'verified length')
            n = len(q['verified'])
            ok = sum(q['verified'])
            if q['serialization'] == 'canonical':
                canonical += n
                canonical_ok += ok
            else:
                stressed += n
                stressed_ok += ok
                if q['task'] in ('reach', 'distance'):
                    need(q['contrast'] == 1.0, 'path contrast')
                    path += n // 2
                    path_ok += ok // 2
    need(stressed == 3456 and stressed_ok == 3456, 'stressed answers')
    need(canonical == 1152 and canonical_ok == 1152, 'canonical answers')
    need(path == 1152 and path_ok == 1152, 'path pairs')
    return dict(stressed=stressed_ok, canonical=canonical_ok, path_pairs=path_ok)


def check_stage(stage, r4, dec):
    need(stage['promotion'] is False, 'promotion')
    need(stage['all_attempts_cleanup_pass'] is False, 'cleanup pass flag')
    need({k: v['verdict'] for k, v in stage['decisions'].items()}
         == {k: v['verdict'] for k, v in dec.items()}, 'verdicts')
    for k in RUNS:
        m = stage['runs'][k]
        need(m['state'] == 'RECORDED' and m['cleanup_bytes'] == 0 and 0 <= m['post_exit_mib'] < 50,
             'run ' + k)
        need(m['prereg'] == stage['prereg'], 'run prereg ' + k)
        need(m['result'] == sha256_bytes((ROOT / (k + '.json')).read_bytes()), 'result hash ' + k)
    need(len(stage['excluded_attempts']) == 2, 'excluded attempts')
    for x in stage['excluded_attempts']:
        need(x['metadata']['cleanup_bytes'] > 0 and 'error' in x['metadata'], 'excluded metadata')
    need(r4['prereg'] == stage['prereg'], 'r4 prereg')
    need(r4['stage'] == sha256_bytes((ROOT / 'STAGE1_VERDICT.json').read_bytes()), 'r4 stage hash')
    need(r4['byte_identical'] is True, 'r4 byte identical')
    need(r4['kill_count'] == len(r4['killed']) == r4['killed_count'] == r4['mutations'] >= 30, 'r4 kills')
    need(r4['kill_rate'] == 1.0, 'r4 kill rate')
    need(r4['semantic_mutations'] + r4['source_mutations'] == r4['mutations'], 'r4 mutation split')
    need(len(r4['modes']) == 3 and len(set(m['stdout_sha256'] for m in r4['modes'])) == 1, 'r4 modes')
    need(all(m['returncode'] == 0 and m['stderr_bytes'] == 0 for m in r4['modes']), 'r4 mode rc')
    need(r4['verdicts'] == {k: v['verdict'] for k, v in dec.items()}, 'r4 verdicts')


# ---------------------------------------------------------------- mutations

def expect_reject(name, fn):
    try:
        fn()
    except Exception:
        return
    raise SystemExit('mutation survived: ' + name)


def deep(x):
    return copy.deepcopy(x)


def mutate_csv_cell(text, pred, column, delta):
    rows = list(csv.DictReader(io.StringIO(text)))
    fields = list(rows[0].keys())
    target = next((r for r in rows if pred(r)), None)
    if target is None:
        raise SystemExit('csv mutation anchor missing: ' + column)
    target[column] = repr(float(target[column]) + delta)
    out = io.StringIO()
    w = csv.DictWriter(out, fieldnames=fields, lineterminator='\n')
    w.writeheader()
    w.writerows(rows)
    return out.getvalue()


SOURCE_MUTS = [
    ('exp1_signed_eq.py', 'EPS=1.e-4', 'EPS=1.e-3'),
    ('exp1_signed_eq.py', 'range(1,65)', 'range(1,64)'),
    ('exp1_signed_eq.py', 'DT=.65', 'DT=.60'),
    ('exp2_invariant_graph.py', 'range(144)', 'range(145)'),
    ('exp2_invariant_graph.py', 'dist[row,s]=0', 'dist[row,s]=1'),
    ('exp2_invariant_graph.py', 'bool(verified.all())', 'bool(verified.any())'),
    ('exp3_lfm3_deconv.py', 't[2]=13', 't[2]=12'),
    ('exp3_lfm3_deconv.py', 'x[:,0]=124894', 'x[:,0]=0'),
    ('exp3_lfm3_deconv.py', 'y[:48]', 'y[:56]'),
    ('graph_fixture.py', 'r.randrange(1,h)', 'r.randrange(0,h)'),
    ('inputs.py', "need(len(w)==64,'length')", "need(len(w)==63,'length')"),
    ('nvml_meter.py', 'LIMIT=6.8', 'LIMIT=6.9'),
    ('nvml_meter.py', 'self.stop.wait(.01)', 'self.stop.wait(.1)'),
    ('runtime.py', '-2.732421875,', '-2.732421876,'),
    ('guard.sh', '--min-mem-gib 10', '--min-mem-gib 9'),
    ('law4.py', 'tm<=.85', 'tm<=.80'),
    ('register.py', "gpu='RTX 3080 Laptop GPU'", "gpu='RTX 3080'"),
    ('verify_standalone.py', "need(meters == 99, 'meter count')\n    return meters",
     "need(meters == 98, 'meter count')\n    return meters"),
]


def run_semantic_mutations(ctx):
    pre, pre_text, data, nv, stage, r4, w, e3_text = ctx
    kills = []

    def mut(name, fn):
        expect_reject(name, fn)
        kills.append(name)

    def m_seal():
        bad = pre_text[:-2] + ('x' if pre_text[-2] != 'x' else 'y') + pre_text[-1:]
        check_seal(bad)
    mut('semantic prereg bytes', m_seal)

    def m_seeds():
        p = deep(pre)
        p['seeds'][0] = 14012
        check_gate_prose(p)
    mut('semantic prereg seeds', m_seeds)

    def m_gate(which, old, new):
        def fn():
            p = deep(pre)
            p[which]['gate'] = p[which]['gate'].replace(old, new)
            check_gate_prose(p)
        return fn
    mut('semantic E1 gate prose', m_gate('E1', '<=.85', '<=.80'))
    mut('semantic E2 gate prose', m_gate('E2', '>=.98', '>=.99'))
    mut('semantic E3 gate prose', m_gate('E3', '>=18/24', '>=16/24'))

    def m_weights():
        p = deep(pre)
        p['host']['weights'] = 1
        check_gate_prose(p)
    mut('semantic prereg weights', m_weights)

    def m_e1_train_ms():
        d = deep(data)
        row = next(r for r in d['E1'] if r['arm'] == 'Signed')
        row['train_ms_step'] *= 1.5
        check_decisions(d, nv, pre, stage)
    mut('semantic E1 train ms', m_e1_train_ms)

    def m_e1_nll():
        d = deep(data)
        row = next(r for r in d['E1'] if r['arm'] == 'Base')
        row['evaluation']['metrics']['wiki_test']['nll'] += 0.1
        check_decisions(d, nv, pre, stage)
    mut('semantic E1 test nll', m_e1_nll)

    def m_e1_ratio():
        d = deep(data)
        row = next(r for r in d['E1'] if r['arm'] == 'Signed')
        row['evaluation']['learned'][0]['ratio'] = 0.5
        check_rho_law(d['E1'])
    mut('semantic E1 learned ratio', m_e1_ratio)

    def m_e1_rho():
        d = deep(data)
        row = next(r for r in d['E1'] if r['arm'] == 'Base')
        row['evaluation']['learned'][0]['rho'] = 0.99
        check_rho_law(d['E1'])
    mut('semantic E1 learned rho', m_e1_rho)

    def m_e1_params():
        d = deep(data)
        d['E1'][0]['parameters'] += 1
        check_tables(d, nv)
    mut('semantic E1 parameters', m_e1_params)

    def m_e1_gamma():
        d = deep(data)
        row = next(r for r in d['E1'] if r['arm'] == 'Signed')
        row['gamma'] = 2
        check_tables(d, nv)
    mut('semantic E1 gamma', m_e1_gamma)

    def m_e1_ticks():
        d = deep(data)
        d['E1'][0]['train']['forward']['ticks'] += 1
        check_tables(d, nv)
    mut('semantic E1 ticks', m_e1_ticks)

    def m_e2_acc():
        d = deep(data)
        q = next(q for r in d['E2'] for q in r['arms']['InvariantGraphLayer']['graph']
                 if q['serialization'] != 'canonical')
        q['accuracy'] = 0.5
        check_decisions(d, nv, pre, stage)
    mut('semantic E2 stressed accuracy', m_e2_acc)

    def m_e2_contrast():
        d = deep(data)
        q = next(q for r in d['E2'] for q in r['arms']['InvariantGraphLayer']['graph']
                 if q['task'] in ('reach', 'distance') and q['serialization'] != 'canonical')
        q['contrast'] = 0.0
        check_decisions(d, nv, pre, stage)
    mut('semantic E2 path contrast', m_e2_contrast)

    def m_e2_bag():
        d = deep(data)
        q = next(q for r in d['E2'] for q in r['arms']['BagPool']['graph'])
        q['accuracy'] = 0.9
        check_decisions(d, nv, pre, stage)
    mut('semantic E2 BagPool accuracy', m_e2_bag)

    def m_e2_surface():
        d = deep(data)
        q = next(q for r in d['E2'] for q in r['arms']['SurfaceRouter']['graph']
                 if q['serialization'] == 'canonical')
        q['accuracy'] = 0.5
        check_decisions(d, nv, pre, stage)
    mut('semantic E2 surface accuracy', m_e2_surface)

    def m_e2_text():
        d = deep(data)
        d['E2'][0]['arms']['InvariantGraphLayer']['text_wall_s'][0] *= 2
        check_decisions(d, nv, pre, stage)
    mut('semantic E2 text wall', m_e2_text)

    def m_e2_verified():
        d = deep(data)
        q = next(q for r in d['E2'] for q in r['arms']['InvariantGraphLayer']['graph']
                 if q['serialization'] != 'canonical')
        q['verified'][0] = False
        check_e2_counts(d['E2'])
    mut('semantic E2 verified flag', m_e2_verified)

    def m_e2_seed():
        d = deep(data)
        d['E2'][0]['seed'] = 14012
        check_decisions(d, nv, pre, stage)
    mut('semantic E2 seed', m_e2_seed)

    def m_e3_spec_kl():
        d = deep(data)
        d['E3']['sources']['wiki']['arms']['SpecDeconv']['kl'] += 0.01
        check_decisions(d, nv, pre, stage)
    mut('semantic E3 SpecDeconv kl', m_e3_spec_kl)

    def m_e3_m2_nll():
        d = deep(data)
        d['E3']['sources']['wiki']['arms']['M2']['nll'] += 0.01
        check_decisions(d, nv, pre, stage)
    mut('semantic E3 M2 nll', m_e3_m2_nll)

    def m_e3_perm_kl():
        d = deep(data)
        d['E3']['sources']['wiki']['arms']['Permuted']['kl'] -= 0.01
        check_decisions(d, nv, pre, stage)
    mut('semantic E3 Permuted kl', m_e3_perm_kl)

    def m_e3_window():
        d = deep(data)
        d['E3']['sources']['wiki']['arms']['SpecDeconv']['windows'][0]['nll'] += 100
        check_decisions(d, nv, pre, stage)
    mut('semantic E3 window nll', m_e3_window)

    def m_e3_csv(column, delta):
        def fn():
            text = mutate_csv_cell(e3_text, lambda r: r['arm'] == 'SpecDeconv' and r['log_partition'],
                                   column, delta)
            check_split_identity(read_e3_rows(text))
        return fn
    mut('semantic E3 csv teacher_shift', m_e3_csv('teacher_shift', 0.001))
    mut('semantic E3 csv kl', m_e3_csv('kl', 0.001))
    mut('semantic E3 csv nll', m_e3_csv('nll', 0.001))

    def m_csv(name, pred, column, delta):
        def fn():
            text = mutate_csv_cell((ROOT / (name + '.csv')).read_text(), pred, column, delta)
            check_tables(data, nv, {name: text})
        return fn
    mut('semantic E1 csv cell', m_csv('E1', lambda r: r['arm'] == 'Signed' and r['seed'] == '14011',
                                      'train_ms_step', 0.5))
    mut('semantic E2 csv cell', m_csv('E2', lambda r: r['arm'] == 'InvariantGraphLayer'
                                      and r['serialization'] == 'S_perm', 'accuracy', -0.5))
    mut('semantic ENERGY csv cell', m_csv('ENERGY', lambda r: r['experiment'] == 'E1'
                                          and r['arm'] == 'Base' and r['phase'] == 'train',
                                          'energy_tok_per_j', 1.0))

    def m_nvml_tok_per_j():
        n = deep(nv)
        n['E1']['meters']['14011/Signed/train']['energy_tok_per_j'] *= 1.1
        check_decisions(data, n, pre, stage)
    mut('semantic NVML tok per j', m_nvml_tok_per_j)

    def m_nvml_wall():
        n = deep(nv)
        n['E1']['meters']['14011/Base/train']['wall_s'] += 1
        check_energy(n)
    mut('semantic NVML wall_s', m_nvml_wall)

    def m_nvml_continuous():
        n = deep(nv)
        n['E1']['continuous']['energy_wh_run'] += 0.1
        check_energy(n)
    mut('semantic NVML continuous Wh', m_nvml_continuous)

    def m_nvml_delete():
        n = deep(nv)
        del n['E1']['meters']['14011/Base/train']
        check_decisions(data, n, pre, stage)
    mut('semantic NVML deleted meter', m_nvml_delete)

    def m_nvml_hz():
        n = deep(nv)
        n['E1']['meters']['14011/Base/train']['sample_hz'] = 5
        check_energy(n)
    mut('semantic NVML sample hz', m_nvml_hz)

    def m_nvml_metered():
        n = deep(nv)
        n['E2']['metered_wh'] += 0.01
        check_energy(n)
    mut('semantic NVML metered Wh', m_nvml_metered)

    def m_stage_verdict():
        s = deep(stage)
        s['decisions']['E1']['verdict'] = 'PASS'
        check_decisions(data, nv, pre, s)
    mut('semantic stage verdict', m_stage_verdict)

    def m_stage_promotion():
        s = deep(stage)
        s['promotion'] = True
        check_stage(s, r4, law4.decisions(data, nv, pre))
    mut('semantic stage promotion', m_stage_promotion)

    def m_stage_cleanup():
        s = deep(stage)
        s['runs']['E1']['cleanup_bytes'] = 8
        check_stage(s, r4, law4.decisions(data, nv, pre))
    mut('semantic stage cleanup bytes', m_stage_cleanup)

    def m_stage_state():
        s = deep(stage)
        s['runs']['E2']['state'] = 'ERROR'
        check_stage(s, r4, law4.decisions(data, nv, pre))
    mut('semantic stage run state', m_stage_state)

    def m_stage_excluded():
        s = deep(stage)
        s['excluded_attempts'][0]['metadata']['cleanup_bytes'] = 0
        check_stage(s, r4, law4.decisions(data, nv, pre))
    mut('semantic stage excluded cleanup', m_stage_excluded)

    def m_stage_result():
        s = deep(stage)
        s['runs']['E1']['result'] = '0' * 64
        check_stage(s, r4, law4.decisions(data, nv, pre))
    mut('semantic stage result hash', m_stage_result)

    def m_r4_kills():
        r = deep(r4)
        r['kill_count'] = 85
        check_stage(stage, r, law4.decisions(data, nv, pre))
    mut('semantic R4 kill count', m_r4_kills)

    def m_r4_mode_sha():
        r = deep(r4)
        r['modes'][0]['stdout_sha256'] = '0' * 64
        check_stage(stage, r, law4.decisions(data, nv, pre))
    mut('semantic R4 mode digest', m_r4_mode_sha)

    def m_r4_byte_identical():
        r = deep(r4)
        r['byte_identical'] = False
        check_stage(stage, r, law4.decisions(data, nv, pre))
    mut('semantic R4 byte identical', m_r4_byte_identical)

    def m_windows_count():
        x = deep(w)
        x['wiki_train'].pop()
        check_windows(x)
    mut('semantic windows row count', m_windows_count)

    def m_windows_offset():
        x = deep(w)
        x['python_train'][0][1] = -1
        check_windows(x)
    mut('semantic windows offset', m_windows_offset)

    return kills


def run_source_mutations(pre):
    kills = []
    for fname, old, new in SOURCE_MUTS:
        content = (ROOT / fname).read_text()
        if content.count(old) != 1:
            raise SystemExit('source mutation anchor missing: ' + fname + ' ' + old)
        mutated = content.replace(old, new).encode()

        def fn(mutated=mutated, fname=fname):
            check_pins(pre, {fname: mutated})
        expect_reject('source ' + fname + ' ' + old, fn)
        kills.append(fname + ' ' + old)
    return kills


# ---------------------------------------------------------------- main

def main():
    pre_text = (ROOT / 'PREREGISTRATION.json').read_text()
    pre = json.loads(pre_text)
    seal = check_seal(pre_text)
    check_pins(pre)
    check_no_asserts()
    check_gate_prose(pre)
    data = {k: read(k + '.json') for k in RUNS}
    nv = read('NVML_TELEMETRY.json')
    stage = read('STAGE1_VERDICT.json')
    r4 = read('R4.json')
    w = read('windows.json')
    e3_text = (ROOT / 'E3.csv').read_text()
    grid, entries, thr, learned_ratio = check_rho_law(data['E1'])
    split_rows = check_split_identity(read_e3_rows(e3_text))
    dec = check_decisions(data, nv, pre, stage)
    check_tables(data, nv)
    meters, tot, exc = check_energy(nv)
    counts = check_e2_counts(data['E2'])
    spans = check_windows(w)
    check_stage(stage, r4, dec)

    ctx = (pre, pre_text, data, nv, stage, r4, w, e3_text)
    semantic = run_semantic_mutations(ctx)
    source = run_source_mutations(pre)
    total = len(semantic) + len(source)
    need(total >= 30, 'mutation count')

    record = {
        'verdicts': {k: v['verdict'] for k, v in dec.items()},
        'promotion': stage['promotion'],
        'seal': seal,
        'pinned_files': len(pre['files']),
        'csvs_byte_identical': ['E1', 'E2', 'E3', 'ENERGY'],
        'rho_law': {'grid_points': grid, 'entries': entries,
                    'crossover_threshold': thr, 'learned_mean_ratio': learned_ratio},
        'split_identity_rows': split_rows,
        'meters': meters,
        'completed_wh': tot,
        'total_wh_with_excluded': tot + exc,
        'e2_counts': counts,
        'windows_spans': spans,
        'mutations': total,
        'killed': total,
        'kill_rate': 1.0,
        'semantic_mutations': len(semantic),
        'source_mutations': len(source),
        'python': sys.version.split()[0],
    }
    print(json.dumps(record, sort_keys=True))


if __name__ == '__main__':
    main()

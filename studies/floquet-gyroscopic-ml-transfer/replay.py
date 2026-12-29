"""Run three full simulations in isolation, verify the delivered bytes and save logs."""
import hashlib
import json
from pathlib import Path
import runpy
import shutil
import tempfile

ROOT = Path(__file__).resolve().parent
api = runpy.run_path(str(ROOT/'check_modes.py'))
records = {}
for name in ('verify_exact_oracle.py','check_modes.py'):
    data,summary = api['repeated'](name,ROOT)
    records[name] = summary
    if name.startswith('verify'):
        oracle = data
expected = {p.name:p.read_bytes() for p in ROOT.glob('*.csv')}
simulations = []
for mode in api['MODES']:
    with tempfile.TemporaryDirectory() as tmp:
        for name in ['study.py','PREREGISTRATION.json','PREREGISTRATION.sha256']:
            shutil.copyfile(ROOT/name,Path(tmp)/name)
        out,info = api['checked']('study.py',mode,tmp)
        actual = {p.name:p.read_bytes() for p in Path(tmp).glob('*.csv')}
        if actual!=expected:
            raise ValueError([k for k in expected.keys()|actual.keys() if expected.get(k)!=actual.get(k)])
        simulations.append(out)
        records.setdefault('study.py',[]).append(info)
if len(set(simulations))!=1:
    raise ValueError('Simulation summaries differ')
record = dict(runs=records,stdout_identical_within_script=True,all_tables_byte_identical=True,
              tables={k:hashlib.sha256(v).hexdigest() for k,v in expected.items()})
(ROOT/'oracle_replay.txt').write_bytes(oracle)
(ROOT/'mode_checks.json').write_text(json.dumps(record,sort_keys=True,indent=2)+'\n')
print('Three modes passed for each of three scripts and',len(expected),'tables.')

"""Recompute in a new directory, compare all data bytes and replay exact checks."""
import contextlib
import hashlib
import io
import json
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import study
import verify_exact_oracle
from common import ROOT, require


def replay():
    with tempfile.TemporaryDirectory() as work:
        tmp = Path(work)
        with contextlib.redirect_stdout(io.StringIO()):
            study.run(tmp)
        output = {}
        require({p.name for p in tmp.glob('*.csv')} == {p.name for p in ROOT.glob('*.csv')} ==
                {k+'.csv' for k in study.NAMES}, 'CSV inventory')
        for p in sorted(tmp.glob('*.csv')):
            raw = p.read_bytes()
            require(raw==(ROOT/p.name).read_bytes(),'data mismatch '+p.name)
            output[p.name] = hashlib.sha256(raw).hexdigest()
        report = io.StringIO()
        with contextlib.redirect_stdout(report):
            verify_exact_oracle.verify(tmp)
        raw = report.getvalue().encode('utf8')
        require(raw==(ROOT/'oracle_replay.txt').read_bytes(),'oracle log differs')
        output['oracle_replay.txt'] = hashlib.sha256(raw).hexdigest()
        print(json.dumps(output, sort_keys=True))


if __name__=='__main__':
    replay()

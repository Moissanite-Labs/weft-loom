"""Recompute in a fresh directory under the caller's interpreter flags."""
import contextlib
import io
import runpy
import sys
import tempfile
from pathlib import Path

BASE = Path(__file__).resolve().parent
TABLES = ('activation', 'drift', 'drift_scan', 'intervals', 'kv', 'optima', 'paired',
          'primary', 'schedules')


def tables(folder):
    paths = {name+'.csv': (folder/(name+'.csv')).read_bytes() for name in TABLES}
    if set(paths) != {x.name for x in folder.glob('*.csv')}:
        raise ValueError('unexpected CSV set')
    return paths


def replay():
    expected = tables(BASE)
    with tempfile.TemporaryDirectory() as directory:
        dest = Path(directory)
        runpy.run_path(str(BASE/'study.py'))['run'](dest)
        for name, buf in tables(dest).items():
            if buf != expected[name]:
                raise ValueError('CSV mismatch '+name)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            runpy.run_path(str(BASE/'verify_exact_oracle.py'))['main'](dest)
        receipt = out.getvalue().encode('utf-8')
        if receipt != (BASE/'oracle_replay.txt').read_bytes():
            raise ValueError('oracle mismatch')
        sys.stdout.buffer.write(receipt)


if __name__ == '__main__':
    replay()

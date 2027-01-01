"""Build derived files from the pinned experiment. No device execution."""
from pathlib import Path
import argparse
import sys

sys.path.insert(0,str(Path(__file__).resolve().parent))
import verify_nvidia_convergence as v


def main():
    argparse.ArgumentParser(allow_abbrev=False).parse_args()
    c = v.build()
    docs = dict(zip(v.DOCS,v.report.render(c),strict=True))
    v.verify(c,docs)
    for name,data in {**docs,v.CERT:v.dump(c)}.items():
        (v.ROOT/name).write_bytes(data.encode())


if __name__=="__main__":
    try:
        main()
    except v.Invalid as error:
        raise SystemExit("Invalid: "+str(error)) from None

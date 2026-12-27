"""Build, inspect theorem dependencies and replay the project into a fresh kernel."""
import os
from pathlib import Path
import re
import subprocess
import tempfile

PROJECT = Path(__file__).resolve().parent / "lean"
MODULE = "AntiPriorMLRule"


def run(*args):
    result = subprocess.run(args, cwd=PROJECT, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True)
    print(result.stdout, end="", flush=True)
    result.check_returncode()
    return result.stdout


def main():
    os.environ.update(CUDA_VISIBLE_DEVICES="", LEAN_NUM_THREADS="2", OMP_NUM_THREADS="1")
    content = (PROJECT / (MODULE+".lean")).read_text()
    names = re.findall(r"^theorem (\w+)", content, re.MULTILINE)
    if len(names) != 25:
        raise ValueError("Unexpected theorem inventory")
    run("lake", "build")
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp)/"Audit.lean"
        path.write_text("import "+MODULE+"\n"+"".join(
            f"#print axioms AntiPrior.{n}\n" for n in names))
        report = run("lake", "env", "lean", str(path))
        for n in names:
            prefix = f"'AntiPrior.{n}' "
            info = [r[len(prefix):] for r in report.splitlines() if r.startswith(prefix)]
            if len(info) != 1:
                raise ValueError(f"No unique axiom report for {n}")
            if info[0] == "does not depend on any axioms":
                continue
            deps = re.fullmatch(r"depends on axioms: \[(.*)\]", info[0])
            if deps is None or set(deps.group(1).split(", ")) - {"propext", "Quot.sound"}:
                raise ValueError(f"Unexpected dependency for {n}")
    run("lake", "env", "leanchecker", "--fresh", MODULE)
    print(f"Fresh kernel replay passed for {len(names)} theorems.")


if __name__ == "__main__":
    main()

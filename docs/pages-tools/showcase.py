#!/usr/bin/env python3
"""Build the record-derived files of docs/pages and check the site against the records.

    python3 -B docs/pages-tools/showcase.py build   # rewrite assets/cloth.svg and assets/cloth.json
    python3 -B docs/pages-tools/showcase.py check   # figures, links and share metadata

Standard library only. It reads committed records and never changes them.
"""
from __future__ import annotations

import csv
import json
import struct
import sys
from fractions import Fraction
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[2]
SITE = ROOT / "docs" / "pages"
STUDIES = ROOT / "studies"
BASE_URL = "https://moissanite-labs.github.io/weft-loom/"
REPO_URL = "https://github.com/Moissanite-Labs/weft-loom/"


def rows(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as handle:
        return list(csv.DictReader(handle))


def load(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


# ---------------------------------------------------------------- hero cloth

CLOTH = [
    # key, story or record title, folder, (side A, tied, side B) as the record scores them
    ("routing", "Routing and shocks", "braess-moe-resilience-transfer",
     ("Went the registered way", "Tied", "Went the other way")),
    ("thresholds", "Thresholds", "bio-threshold-ml-transfer",
     ("Went the stated way", "Tied", "Reversed")),
    ("current", "Steady current", "transport-dissipation-ml-transfer",
     ("First side scored better", "Tied", "Second side scored better")),
    ("checkpoints", "Checkpointing", "reversible-pebbling-ml-transfer",
     ("Candidate scored better", "Tied", "Baseline scored better")),
    ("control", "Feedback control", "control-ml-transfer",
     ("Left score was lower", "Equal", "Left score was higher")),
]


def sign(value: Fraction) -> int:
    return (value > 0) - (value < 0)


def cloth_cells(key: str, folder: str):
    """Return [(contrast label, [sign for each of 16 seeds])] in registration order."""
    base = STUDIES / folder
    if key == "routing":
        names = load(base / "PREREGISTRATION.json")["analysis"]["primary"]
        source, ident, label = rows(base / "pairs.csv"), "id", lambda r: names[r["id"]]
        value = lambda r: Fraction(r["diff"])
    elif key == "thresholds":
        source, ident, label = rows(base / "pairs.csv"), "id", lambda r: f"{r['left']} against {r['right']}"
        value = lambda r: Fraction(r["benefit"])
    elif key == "current":
        names = {c[0]: f"{c[1]} against {c[2]}" for c in load(base / "PREREGISTRATION.json")["contrasts"]}
        source, ident, label = rows(base / "pairs.csv"), "contrast", lambda r: names[r["contrast"]]
        value = lambda r: Fraction(r["score"])
    elif key == "checkpoints":
        source, ident = rows(base / "paired.csv"), "id"
        label = lambda r: f"{r['method']} against {r['baseline']} ({r['slice']})"
        value = lambda r: -Fraction(r["delta"])  # lower is better, candidate minus baseline
    else:
        source, ident = rows(base / "data" / "pairs.csv"), "id"
        names = {c["id"]: f"{c['left']} against {c['right']}" for c in rows(base / "data" / "contrasts.csv")}
        label = lambda r: names[r["id"]]
        value = lambda r: Fraction(r["effect"])
    out: dict[str, tuple[str, dict[int, int]]] = {}
    for row in source:
        out.setdefault(row[ident], (label(row).replace("_", " "), {}))[1][int(row["seed"])] = sign(value(row))
    cells = []
    for text, by_seed in out.values():
        if len(by_seed) != 16:
            raise ValueError(f"{folder}: {text} has {len(by_seed)} seeds, expected 16")
        cells.append((text, [by_seed[s] for s in sorted(by_seed)]))
    return cells


CELL, GAP, TOP = 14, 22, 10


def build_cloth() -> tuple[str, str]:
    """A plain weave. Each weft row is a seed, each warp a registered contrast, each crossing one pair."""
    data, x = [], GAP // 2
    strands = {1: [], 0: [], -1: []}
    gloss, warps = [], []
    height = TOP * 2 + 16 * CELL
    column = 0
    for key, title, folder, words in CLOTH:
        cells = cloth_cells(key, folder)
        totals = [sum(s == want for _, signs in cells for s in signs) for want in (1, 0, -1)]
        data.append({"key": key, "title": title, "folder": folder, "x": x, "words": words, "totals": totals,
                     "contrasts": [[text, "".join("+0-"[1 - s] for s in signs)] for text, signs in cells]})
        for text, signs in cells:
            warps.append(f"M{x + 4} 0h6v{height}h-6z")
            for r, s in enumerate(signs):
                y = TOP + r * CELL + 2
                thick, lift = (10, 0) if s else (4, 3)
                if (r + column) % 2:  # weft passes over the warp
                    strands[s].append(f"M{x} {y + lift:g}h{CELL}v{thick}h-{CELL}z")
                    if s:
                        gloss.append(f"M{x} {y + 1}h{CELL}v1.5h-{CELL}z")
                else:  # weft dips under it
                    strands[s].append(f"M{x} {y + lift:g}h3v{thick}h-3zM{x + 11} {y + lift:g}h3v{thick}h-3z")
            x += CELL
            column += 1
        x += GAP
    width = x - GAP // 2
    edge = "".join(f"M0 {TOP + r * CELL + 6.5:g}h{width}v1h-{width}z" for r in range(16))
    svg = (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" width="{width}" height="{height}">'
        f'<path fill="#2a2e30" d="{edge}"/><path fill="#3a5559" d="{"".join(warps)}"/>'
        f'<path fill="#7b8083" d="{"".join(strands[0])}"/><path fill="#1fa3bd" d="{"".join(strands[1])}"/>'
        f'<path fill="#cfa75a" d="{"".join(strands[-1])}"/><path fill="#fff" opacity=".22" d="{"".join(gloss)}"/></svg>\n'
    )
    payload = {"cell": CELL, "top": TOP, "width": width, "height": height, "studies": data}
    return svg, json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n"


# ------------------------------------------------- figures quoted on the site

def count(value) -> str:
    return f"{int(value):,}"


def figures() -> dict[str, tuple[list[str], list[tuple[str, list[str]]]]]:
    """Expected table for every data-fig on the site: (column heads, [(row head, cells)])."""
    out = {}

    base = STUDIES / "typed-order-router-difflr-deconv" / "results"
    exp = load(base / "gpu_verdict.json")["exp1"]
    audit = load(base / "posthoc_order_audit.json")["rows"]
    table = []
    for length in ("24", "64", "128", "256"):
        group = [r for r in audit if r["L"] == int(length)]
        hits, n = sum(sum(r["changed_by_class"]) for r in group), sum(3 * r["n"] for r in group)
        table.append((f"Length {length}", [f"{exp[length]['typed_router']:.3f}", f"{hits / n:.3f}"]))
    out["router"] = (["As generated", "Serialisation changed"], table)
    arms = load(base / "gpu_verdict.json")["arms"]
    names = {"A": "Scratch", "B": "Shared learning rate", "C": "Differential learning rate",
             "D": "Differential, routed inference"}
    out["race"] = (["Validation loss (nats per symbol)", "Board tokens per joule"],
                   [(names[a], [f"{arms[a]['nll']:.6f}", f"{arms[a]['energy_tok_per_j']:,.0f}"]) for a in "ABCD"])

    base = STUDIES / "validity-relevance-dual-gate"
    total = {(r["subset"], r["arm"]): r for r in rows(base / "totals.csv") if r["panel"] == "arithmetic"}
    arms = [("dense", "No graph (frozen classifier)"), ("valid", "Validity check"), ("bound", "Validity and names"),
            ("dual", "Validity, names and context"), ("soft", "Learned soft mixture"), ("joint", "Joint training"),
            ("oracle", "Oracle told the relevance")]
    suites = [("D3", "Right names, wrong question"), ("D12", "Broken or unrelated graph"), ("A", "Exact answer wanted"),
              ("C", "Graph needed, noisy clue"), ("B", "Pure noise")]
    out["dual-gate"] = ([label for _, label in suites],
                        [(label, [count(total[s, a]["correct"]) for s, _ in suites]) for a, label in arms])
    lanes = [("D1", "Broken graph"), ("D2", "Unrelated names"), ("marked", "Right names, visible cue"),
             ("silent", "Right names, no cue")]
    out["gates"] = (["Decoys", "After validity", "After names", "After context"],
                    [(label, [count(total[s, "dense"]["n"])] + [count(total[s, a]["writes"]) for a in ("valid", "bound", "dual")])
                     for s, label in lanes])

    ticks = {}
    for line in (STUDIES / "signed-precond-alignment-gpu" / "STEP_SIZE_CPU.txt").read_text().split("\n"):
        if line:
            _, dtype, step, gamma, value = line.split()
            ticks.setdefault((dtype, step, gamma), set()).add(value)
    if any(len(v) != 1 for v in ticks.values()):
        raise ValueError("step-size replay differs between seeds")
    get = lambda *k: next(iter(ticks[k]))
    out["ticks"] = (["Double precision, step 0.125", "Double precision, step 0.8",
                     "Single precision, step 0.125", "Single precision, step 0.8"],
                    [(label, [get(d, s, g) for d in ("float64", "float32") for s in ("0.125", "0.8")])
                     for g, label in (("0", "Unsigned solver"), ("-2", "Signed preconditioner"))])

    pilot = load(STUDIES / "graph-wiring-vs-moe-pilot" / "PILOT_RESULTS.json")
    arms = [("111", "Learned wiring"), ("moe", "Fixed wiring with experts"), ("oracle", "Oracle"),
            ("plan", "Retrieve a similar plan"), ("random", "Random routing"), ("fixed", "One fixed tape"),
            ("retrieval", "Retrieve a similar answer")]
    out["wiring"] = (["Held-out programs solved"],
                     [(label, [str(pilot["totals"]["B"][a]["correct"])]) for a, label in arms])

    chains = {}
    for r in rows(STUDIES / "transport-dissipation-ml-transfer" / "samplers.csv"):
        if r["graph"] != "tree":
            chains.setdefault((r["seed"], r["graph"]), {})[r["method"]] = r
    table = []
    for (seed, graph), pair in chains.items():
        plain, driven = pair["balanced"], pair["driven"]
        table.append((f"{graph} {seed}", [plain["mixing"], driven["mixing"]]
                      + [f"{float(Fraction(m['normalised'])):.3f}" for m in (plain, driven)]))
    out["current"] = (["Updates to mix, no current", "Updates to mix, with current",
                       "Long-run variance, no current", "Long-run variance, with current"], table)

    table = []
    for r in rows(STUDIES / "reversible-pebbling-ml-transfer" / "schedules.csv"):
        double = lambda k: str(2 * int(r[k])) if r[k] else "cannot finish"
        table.append((f"{r['depth']} layers, {r['slots']} slots",
                      [r["revolve_ad_calls"], r["divide_ad_calls"] or "cannot finish", double("bennett")]))
    out["checkpoints"] = (["One-way (revolve)", "Best reversible split", "Bennett halving"], table)

    base = ROOT / "experiments" / "repair-signal-2026-11-20" / "results"
    tiers = []
    for stem in ("Qwen3.8-27B-AD-Q4_K_M", "gemma-4-E4B-it-Q8_0"):
        (result,) = load(base / f"{stem}-analysis.txt").values()
        tiers += [result["tiers"]["S"], result["tiers"]["M"]]
    arms = [("A", "Verdict only"), ("B", "Which constraint, and where"), ("C", "Plus the signed amount"),
            ("D", "Amount with its sign flipped")]
    heads = ["Mid-size model, easier set", "Mid-size model, harder set", "Small model, easier set", "Small model, harder set"]
    out["repair"] = (heads, [(label, [str(t["arms"][a]["pass"]) for t in tiers]) for a, label in arms])
    words = {"against": "against", "inconclusive": "inconclusive", "too_few_discordant_pairs": "cannot test"}
    verdict = []
    for head, t in zip(heads, tiers):
        c = t["comparisons"]["primary_C_vs_B"]
        verdict.append((head, [str(c["first_only"]), str(c["second_only"]), f"{c['p_pass_sign']:.3f}", words[t["verdict"]]]))
    out["repair-verdict"] = (["Solved only with the amount", "Solved only without it", "Sign test p", "Registered verdict"], verdict)

    result = load(STUDIES / "blind-primitive-1bit-local-learning" / "results.json")
    confirm = result["confirmation"]
    tests = {t["reference"]: t for t in confirm["tests"]}
    names = [("third", "Found rule"), ("SGD-wide", "Ungated SGD"), ("center", "Centred contrastive"), ("Adam", "Adam"),
             ("FA", "Feedback alignment"), ("CHL", "Contrastive"), ("SGD", "SGD")]
    table = []
    for key, label in names:
        cells = [f"{100 * confirm['totals'][key] / 16384:.2f}%"]
        t = tests.get(key) or tests.get({"center": "centered CHL", "SGD-wide": "SGD-wide"}.get(key, ""))
        cells += [f"{t['wins']} / {t['ties']} / {t['losses']}", f"{float(Fraction(t['holm'])):.4f}"] if t else ["", ""]
        table.append((label, cells))
    out["one-bit"] = (["Accuracy, 64 fresh seeds", "Found rule wins / ties / losses", "Adjusted p"], table)
    table = []
    for key, label in (("Q1", "Majority vote, one-bit weights"), ("L32", "Memory, sequences of 32"),
                       ("T4", "Parity, 2 in 5 writes dropped"), ("T1", "Parity"), ("D1", "Majority vote, no stored master weights")):
        accuracy = lambda arm: 100 * sum(result["hits"][arm][key]) / (24 * 256)
        table.append((label, [f"{accuracy('third'):.2f}%", f"{accuracy('Adam'):.2f}%"]))
    out["one-bit-limits"] = (["Found rule", "Adam"], table)
    return out


# -------------------------------------------------------------------- checks

class Page(HTMLParser):
    """Collect ids, links, metadata and the cells of every table that names a figure."""

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.ids, self.links, self.meta, self.tables = [], [], {}, {}
        self.canonical = None
        self._table = self._row = self._cell = None

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if "id" in a:
            self.ids.append(a["id"])
        for name in ("href", "src"):
            if a.get(name):
                self.links.append(a[name])
        if tag == "meta" and (a.get("property") or a.get("name")):
            self.meta[a.get("property") or a["name"]] = a.get("content", "")
        if tag == "link" and a.get("rel") == "canonical":
            self.canonical = a["href"]
        if tag == "table" and "data-fig" in a:
            self._table = self.tables.setdefault(a["data-fig"], [])
        elif self._table is not None and tag == "tr":
            self._row = []
            self._table.append(self._row)
        elif self._row is not None and tag in ("td", "th"):
            self._cell = []

    def handle_data(self, data):
        if self._cell is not None:
            self._cell.append(data)

    def handle_endtag(self, tag):
        if tag in ("td", "th") and self._cell is not None:
            self._row.append(" ".join("".join(self._cell).split()))
            self._cell = None
        elif tag == "tr":
            self._row = None
        elif tag == "table":
            self._table = None


def png_size(path: Path) -> tuple[int, int]:
    return struct.unpack(">II", path.read_bytes()[16:24])


def check() -> list[str]:
    errors: list[str] = []
    svg, payload = build_cloth()
    for name, text in (("cloth.svg", svg), ("cloth.json", payload)):
        path = SITE / "assets" / name
        if not path.exists() or path.read_text(encoding="utf-8") != text:
            errors.append(f"assets/{name} does not match the records; run build")

    pages = {}
    for path in sorted(SITE.rglob("*.html")):
        page = Page()
        page.feed(path.read_text(encoding="utf-8"))
        pages[path] = page

    expected, seen = figures(), set()
    for path, page in pages.items():
        name = path.relative_to(SITE).as_posix()
        if len(page.ids) != len(set(page.ids)):
            errors.append(f"{name}: duplicate id")
        for fig, table in page.tables.items():
            seen.add(fig)
            if fig not in expected:
                errors.append(f"{name}: unknown figure {fig}")
                continue
            heads, body = expected[fig]
            if table[0][1:] != heads or [(r[0], r[1:]) for r in table[1:]] != body:
                errors.append(f"{name}: table {fig} differs from the record")
        for link in page.links:
            parts = urlsplit(link)
            if link.startswith(REPO_URL):
                kind, _, rest = link[len(REPO_URL):].partition("/")
                if kind in ("tree", "blob"):
                    target = ROOT / unquote(rest.partition("/")[2].partition("#")[0])
                    if not target.exists() or (kind == "tree") != target.is_dir():
                        errors.append(f"{name}: {link} has no matching path in the repository")
            elif not parts.scheme and not link.startswith("data:"):
                local = parts.path
                if local.startswith("/weft-loom/"):
                    target = SITE / local[len("/weft-loom/"):]
                elif local.startswith("/"):
                    errors.append(f"{name}: root-relative link {link} leaves /weft-loom/")
                    continue
                else:
                    target = (path.parent / local).resolve() if local else path
                if target.is_dir():
                    target = target / "index.html"
                if not target.exists():
                    errors.append(f"{name}: broken link {link}")
                elif parts.fragment and target.suffix == ".html" and parts.fragment not in pages[target].ids:
                    errors.append(f"{name}: missing anchor {link}")
        if path.name == "404.html":
            continue
        url = BASE_URL + name.removesuffix("index.html")
        image = page.meta.get("og:image", "")
        if page.canonical != url or page.meta.get("og:url") != url:
            errors.append(f"{name}: canonical and og:url must be {url}")
        if not image.startswith(BASE_URL) or page.meta.get("twitter:image") != image:
            errors.append(f"{name}: share image must be the same absolute URL under {BASE_URL}")
        else:
            file = SITE / image[len(BASE_URL):]
            size = png_size(file) if file.exists() else "no file"
            if size != (1200, 630) or (page.meta.get("og:image:width"), page.meta.get("og:image:height")) != ("1200", "630"):
                errors.append(f"{name}: share image must be declared and sized 1200 by 630, found {size}")
        for key in ("description", "og:title", "og:description", "og:image:alt", "twitter:title", "twitter:description"):
            if not page.meta.get(key):
                errors.append(f"{name}: missing {key}")
        if page.meta.get("twitter:card") != "summary_large_image":
            errors.append(f"{name}: twitter:card must be summary_large_image")
    for fig in expected.keys() - seen:
        errors.append(f"figure {fig} is checked but not on any page")
    return errors


def main(argv: list[str]) -> int:
    if argv == ["build"]:
        svg, payload = build_cloth()
        (SITE / "assets" / "cloth.svg").write_text(svg, encoding="utf-8")
        (SITE / "assets" / "cloth.json").write_text(payload, encoding="utf-8")
        return 0
    if argv == ["check"]:
        errors = check()
        print("\n".join(errors) if errors else f"showcase ok: {len(figures())} figures match the records, links and metadata hold")
        return 1 if errors else 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))

"""Second derivations with only standard-library dependencies."""
from fractions import Fraction as Q


class Invalid(ValueError):
    """A named verification failure, distinct from a program error."""


def require(ok, code):
    if not ok:
        raise Invalid("independent." + code)


def grids(e):
    # Enumerate encoded magnitudes directly. The first exponent bin is subnormal.
    levels = [Q(i % 8 + 8 * (i >= 8), 512) * 2**max(0, i//8 - 1)
              for i in range(127)]
    small = [Q(x, 2) for x in (0, 1, 2, 3, 4, 6, 8, 12)]
    for fmt, grid, size, scale in (("MX", levels, 32, Q(1, 8)), ("NV", small, 16, Q(9))):
        z = e["quant"][fmt]
        require(list(map(Q, z["grid"])) == grid and z["block"] == size, "grid")
        # For the top cell, the gap times the sum of the two endpoint
        # magnitudes gives the loss in the square. Compare both peak placements.
        top = grid[-1]
        radius = (top - grid[-2]) / 2
        free = radius * (2*top - radius)
        distinct = free * (size-2) + top * (top-grid[-2])
        require(Q(z["full_sup"]) == max(distinct, (size-1)*free), "full")
        first = scale * grid[1]
        limit = 3*first/2
        extreme = 7*first**2/4
        rounded = min((scale*t for t in grid), key=lambda t: abs(t-49))
        peak = abs(rounded**2 - 49**2)
        require(Q(z["limit"]) == limit and Q(z["tail_extreme"]) == extreme and
                Q(z["sharp"]) == peak + extreme*(size-1), "spike")
        for width, root in ((1, 1), (4, 2), (16, 4)):
            row = z["cases"][str(width)]
            values = [49, 1] if width == 1 else [50, 48]*(width//2)
            def reconstruct(value):
                index = min(range(len(grid)), key=lambda i: (abs(grid[i]*scale-value), i%2))
                return grid[index]*scale/root
            delta = sum(reconstruct(x)**2 for x in values) - 2402
            require(Q(row["scale"]) == scale/root and Q(row["delta"]) == delta, "signed")

    # With tensor factor 1/32 the block scale is the first level covering
    # the magnitude. Test both boundaries, then iterate the decaying state.
    rec = e["recurrence"]
    def upward(magnitude):
        return next(t/32 for t in levels if 6*t >= 32*magnitude)
    require(list(map(Q, rec["scales"])) == [upward(x) for x in (48, 49, 55)]
            and Q(rec["tensor"]) == Q(1, 32), "ratchet")
    value = Q(49)
    for _ in range(2):
        target = value * Q(999, 1000)
        step = upward(target)
        value = min((x*step for x in small), key=lambda x: abs(x-target))
        require(value == Q(rec["fixed"]), "fixed")


def recurrence(e):
    # Expand the two coupled coordinates of the mixed block. The other
    # coordinates contribute independent linear factors to the determinant.
    def polynomial(x):
        return (x-Q(1, 2))*(x-Q(1, 4))*(x*x-Q(21, 16)*x+Q(3, 8))
    mixed = e["spectrum"]["mixed"]
    require(Q(mixed["det"]) == polynomial(0), "det")
    require(list(map(Q, mixed["poly"])) == [polynomial(x) for x in range(5)], "poly")
    # Apply the four scalar updates directly, including the zero carry.
    x, y = Q(2), Q(3)
    history = []
    x, y = Q(2), y/2
    history.append([x, y])
    innovation = -1 - 3*y/4
    x, y = innovation, y+innovation
    history.append([x, y])
    x, y = 3*x/4, Q(3)
    history.append([x, y])
    innovation = 5 - (x+y)/2
    history.append([x+innovation/2, y+innovation])
    require(history == [list(map(Q, pair)) for pair in e["wy"]["states"]], "wy")
    for c in (1, 2):
        # Expand the actual two-by-two determinant without the rank-one lemma.
        pivot = (25-9*c)*(25-16*c)-(12*c)**2
        require(Q(e["spd"][str(c)]["pivot"]) == Q(pivot, 625), "pivot")


def rotation(e):
    # Act on each normalized sign column, without constructing either matrix.
    def rotate(v):
        x, y, z, w = v
        return [(3*x-4*y)/5, (4*x+3*y)/5, z, w]

    def step(v, key, erase, decay):
        u = [x*y for x, y in zip(v, decay)]
        lost = sum(a*b*c for a, b, c in zip(u, key, erase))
        return [x-y*lost for x, y in zip(u, key)]

    key = [Q(1, 2)]*4
    for name in ("gate", "erase_only", "decay_only"):
        b = [Q(1, 2), Q(1, 4), 1, 0] if name != "decay_only" else key
        d = [1, Q(1, 2), Q(3, 4), Q(1, 4)] if name != "erase_only" else [1]*4
        errors = []
        for i in (-1, 1):
            for j in (-1, 1):
                v = [Q(x, 2) for x in (1, i, j, i*j)]
                a = rotate(step(v, key, b, d))
                other = step(rotate(v), rotate(key), b, d)
                errors.extend(abs(x-y) for x, y in zip(a, other))
        require(Q(e["symmetry"][name]) == max(errors), "rotation")


def witnesses(e):
    grids(e)
    p = e["policy"]
    variance = Q(1, 4)*(Q(3, 2)+3)-1  # E_p[(q/p)^2] minus the squared mean
    require(Q(p["variance"]) == variance, "variance")
    b = e["boundaries"]
    last = (1 << 31) - 1
    for stride in (1, 16, 32, 8192, 8193):
        row = b[str(stride)]
        count = last//stride + 2
        require(row["first_element"] == last+2 and row["base_count"] == count and
                row["base_elements"] == stride*count, "offset")
    for odds in (1, 3, 1048576):
        row = b["drop"+str(odds)]
        difference = 1 + Q(odds-1, odds+1)
        require(Q(row["bound"]) == Q(row["distortion"]) == difference, "deletion")
    recurrence(e)
    rotation(e)


def decisions(g, gates, actual):
    """Score all tests from individual observations, without the report reducers."""
    cells = {}
    for row in g["policies"]:
        key = row["fmt"], row["case"], row["arm"]
        cells.setdefault(key, []).append(row)
    expected = {}
    def record(label, ok):
        expected[label] = "PASS" if ok else "FAIL"
    def total(rows, metric):
        return sum(Q(r[metric]) for r in rows)
    for fmt, label in (("MX", "E4"), ("NV", "E2")):
        for width in ("4", "16"):
            for case, test in (("spike", "benefit"), ("inverse"+width, "reversal")):
                plain, signed = (cells[fmt, case, a] for a in ("plain", "R"+width))
                low, high = (signed, plain) if case == "spike" else (plain, signed)
                record(f"{label} R{width} {test}",
                       all(total(low, k) < total(high, k) for k in ("forward", "log_mean")))
        for kind, log, kl in (("residual", "log_bound", "kl_bound"), ("scale", "prior_log", "prior_kl")):
            for factor in gates["factors"]:
                record(f"{label} {kind} within {factor}", all(
                    Q(r[log]) <= factor*Q(r["log_max"]) and Q(r[kl]) <= factor*Q(r["forward"])
                    for r in g["policies"] if r["fmt"] == fmt and r["case"] == "spike"))
    record("Pointwise bounds", all(Q(r["defect"]) <= Q(gates["defect"]) for r in g["policies"]))
    for method in ("penalized", "proxy"):
        record(method+" beats free", all(total(rows, method) < total(rows, "free") for rows in cells.values()))
        record(method+" restores zero", all(total(rows, method) <= len(rows)*Q(gates["zero"])
                                             for rows in cells.values()))
    for field in ("attention", "scalar", "fp32", "bf16", "mx", "nv", "near"):
        label = {"mx":"E4 drift", "nv":"E2 drift", "near":"E2 nearest drift"}.get(field, field)
        limit = gates["drift" if label.endswith(" drift") else field]
        record(label, all(Q(r[field]) < Q(limit) for r in g["states"]))
    record("channel obstruction", all(Q(r["channel"]) > Q(gates["channel"]) for r in g["states"]))
    for product in "TJ":
        record("Product "+product, Q(g["probes"][product]) <= Q(gates["product"]))
    require(actual == expected, "ledger")


def custody(raw, design, source):
    require(raw == "d34da1ab578dd7ea345dac8af751bd86f9f02ba72c2c18e6ddd97ca39833fc76", "raw")
    require(design == "0b2afe8bb8f65cbbbac9e33533f749f631056a6c572f3388d90916a076cd15c3", "design")
    require(source == "9bcde7b6ad20ac34ae0c05806e4713ff9c8adfb8f1ea62efe4f33c5b9f4025e1", "source")


def bindings(c, render):
    """Verify sensitivity to changed data, even for a literal equal to today's value."""
    from copy import deepcopy
    sample = deepcopy(c)
    e = sample["exact"]
    e["symmetry"].update(gate="37/101", erase_only="23/91", decay_only="53/113")
    e["spectrum"]["mixed"]["det"] = "9/101"
    e["policy"]["variance"] = "5/127"
    e["wy"]["states"][-1] = ["31/87", "12/73"]
    e["boundaries"]["8192"].update(first_element=600001,base_count=500002)
    e["boundaries"]["drop1"]["bound"] = "3/2"
    e["quant"]["MX"]["full_sup"] = 700003
    sample["gpu"]["seeds"].append(4111)
    sample["verdicts"]["E2 R4 benefit"] = "CHANGED"
    paper, summary = render(sample)
    for doc in (paper, summary):
        for marker, code in (("37/101","gate"), ("9/101","det"), ("5/127","variance"),
                             ("31/87, 12/73","wy"), ("600001","flat"), ("500002","rows"),
                             ("700003","full"), ("averages 4 seeds","seeds"),
                             ("E2 R4 benefit | CHANGED","decision")):
            require(marker in doc, "binding."+code)
    require("23/91 and 53/113" in paper, "binding.parts")
    require("$3a$" in paper, "binding.deletion")


def ledger_rows(document, expected):
    rows = document.split("| Test | Decision | Test | Decision |\n")
    require(len(rows) == 2, "table")
    entries = []
    for line in rows[1].split("\n\n", 1)[0].splitlines()[1:]:
        fields = [cell.strip() for cell in line.strip("|").split("|")]
        require(len(fields) == 4, "table")
        entries.extend((key, value) for key, value in zip(fields[::2], fields[1::2]) if key or value)
    require(len(entries) == len(expected) and dict(entries) == expected, "table")

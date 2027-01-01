// Every chart is drawn from the table beside it, so the table stays the single copy of the numbers
// and the page still works without this script.

const root = document.documentElement;
document.getElementById("theme")?.addEventListener("click", () => {
  const light = root.dataset.theme !== "light";
  if (light) root.dataset.theme = "light"; else delete root.dataset.theme;
  try { localStorage.setItem("weft-theme", light ? "light" : "dark"); } catch { /* storage blocked */ }
});

const el = (tag, props = {}, ...kids) => {
  const node = Object.assign(document.createElement(tag), props);
  node.append(...kids);
  return node;
};
const svg = (tag, attrs = {}, text) => {
  const node = document.createElementNS("http://www.w3.org/2000/svg", tag);
  for (const [k, v] of Object.entries(attrs)) node.setAttribute(k, v);
  if (text !== undefined) node.textContent = text;
  return node;
};
const num = (text) => Number(text.replace(/[,%]/g, ""));
const readTable = (table) => {
  const line = (tr) => [...tr.cells].map((c) => c.textContent.trim());
  return { heads: line(table.tHead.rows[0]).slice(1), rows: [...table.tBodies[0].rows].map(line).map(([name, ...cells]) => ({ name, cells })) };
};

function segmented(labels, label, pick) {
  const box = el("div", { className: "seg", role: "group", ariaLabel: label });
  labels.forEach((text, i) => box.append(el("button", { type: "button", textContent: text, onclick: () => show(i) })));
  const show = (i) => {
    [...box.children].forEach((b, j) => b.setAttribute("aria-pressed", String(i === j)));
    pick(i);
  };
  return { box, show };
}

// Redraw when the width changes, never on height alone.
function onWidth(node, draw) {
  let last = 0;
  new ResizeObserver(([entry]) => {
    const w = Math.round(entry.contentRect.width);
    if (w && w !== last) draw(last = w);
  }).observe(node);
}

const charts = {
  bars(fig, plot, { heads, rows }) {
    const max = fig.dataset.max.split(",").map(Number);
    const notes = JSON.parse(fig.dataset.notes || "[]");
    const hot = (fig.dataset.hot || "").split(",").map(Number);
    const note = el("p", { className: "note", ariaLive: "polite" });
    const box = el("div", { className: "bars" });
    const marks = rows.map((r, i) => {
      const bar = el("div", { className: "bar" }), val = el("span", { className: "val" });
      box.append(el("div", { className: "row" + (hot.includes(i) ? " hot" : "") }, el("span", { className: "name", textContent: r.name }), el("div", { className: "track" }, bar, val)));
      return { bar, val };
    });
    const cells = fig.querySelector(".cells"), route = fig.querySelector("[data-route]");
    const paint = (v) => {
      marks.forEach((m, i) => {
        const text = rows[i].cells[v];
        m.bar.style.width = `calc((100% - 4.5rem) * ${num(text) / (max[v] ?? max[0])})`;
        m.val.textContent = text;
      });
      note.textContent = notes[v] ?? "";
      cells?.classList.toggle("moved", v === 1);
      if (route) route.textContent = route.dataset.route.split("|")[v];
    };
    if (heads.length > 1) {
      const seg = segmented(heads, "Choose what the bars show", paint);
      fig.querySelector(".sub").after(seg.box);
      seg.show(0);
    } else paint(0);
    plot.append(box);
    if (notes.length) plot.append(note);
  },

  // Three policies at one depth; the record leaves a cell empty when a clean finish is impossible.
  budgets(fig, plot, { rows }) {
    const parsed = rows.map((r) => ({ depth: r.name.split(",")[0], slots: r.name.split(", ")[1], cells: r.cells }));
    const depths = [...new Set(parsed.map((r) => r.depth))];
    const box = el("div", { className: "bars" }), note = el("p", { className: "note", ariaLive: "polite" });
    const seg = segmented(depths, "Network depth", (i) => {
      const group = parsed.filter((r) => r.depth === depths[i]);
      const top = Math.max(...group.flatMap((r) => r.cells.map(num)).filter(Number.isFinite));
      box.replaceChildren(...group.map((r) => {
        const stack = el("div", { className: "stack" });
        const blocked = !Number.isFinite(num(r.cells[1]));
        r.cells.forEach((text, k) => {
          if (blocked && k === 2) return;
          const bar = el("div", { className: "bar " + ["b", "a", ""][k] });
          bar.style.width = `calc((100% - 4rem) * ${num(text) / top})`;
          stack.append(el("div", { className: "track" }, ...(Number.isFinite(num(text)) ? [bar, el("span", { className: "val", textContent: text })] : [el("span", { className: "none", textContent: "Reversible schedules cannot finish cleanly" })])));
        });
        return el("div", { className: "row group" }, el("span", { className: "name", textContent: r.slots }), stack);
      }));
      const open = group.filter((r) => Number.isFinite(num(r.cells[1]))).length;
      note.textContent = `At ${depths[i]}, a clean reversible schedule exists for ${open} of ${group.length} slot budgets. One-way checkpointing runs in all ${group.length} and needs fewer block evaluations wherever both run.`;
    });
    plot.append(seg.box, box, note);
    seg.show(0);
  },

  // Two measured step sizes, one line per solver, one panel per precision.
  slopes(fig, plot, { rows }) {
    const box = el("div", { className: "pair-plots" });
    plot.append(box);
    ["Double precision", "Single precision"].forEach((title, p) => {
      const holder = el("div");
      box.append(el("div", {}, el("h3", { textContent: title }), holder));
      onWidth(holder, (w) => {
        const h = 270, top = 14, base = h - 46, left = 64, right = w - 64, y = (v) => base - (v / 180) * (base - top);
        const s = svg("svg", { width: w, height: h, role: "img", "aria-label": `${title}: ` + rows.map((r) => `${r.name} ${r.cells[2 * p]} ticks at step 0.125 and ${r.cells[2 * p + 1]} at step 0.8`).join("; ") });
        s.append(svg("line", { x1: left, x2: right, y1: base, y2: base, class: "axis" }));
        [[left, "Step 0.125"], [right, "Step 0.8"]].forEach(([x, t]) => {
          s.append(svg("line", { x1: x, x2: x, y1: top, y2: base, class: "grid" }), svg("text", { x, y: base + 22, "text-anchor": "middle" }, t));
        });
        rows.forEach((r, i) => {
          const [a, b] = [num(r.cells[2 * p]), num(r.cells[2 * p + 1])], color = i ? "var(--a)" : "var(--b)";
          s.append(svg("line", { x1: left, y1: y(a), x2: right, y2: y(b), stroke: color, "stroke-width": 2 }));
          [[left, a, "end", -12], [right, b, "start", 12]].forEach(([x, v, anchor, dx]) => {
            s.append(svg("circle", { cx: x, cy: y(v), r: 5, fill: color, stroke: "var(--surface)", "stroke-width": 2 }), svg("text", { x: x + dx, y: y(v) + 4.5, "text-anchor": anchor, class: "strong" }, v));
          });
        });
        holder.replaceChildren(s);
      });
    });
  },

  // Decoys as threads. Each gate is a warp they either pass or stop at; width is the recorded count.
  gates(fig, plot, { heads, rows }) {
    const holder = el("div");
    plot.append(holder);
    onWidth(holder, (w) => {
      const narrow = w < 620, lane = narrow ? 86 : 64, top = 34, left = narrow ? 0 : 200, right = w - 44, h = top + lane * rows.length + 8;
      const gate = [1, 2, 3].map((k) => left + ((right - left) * (k - .35)) / 3.1);
      const s = svg("svg", { width: w, height: h, role: "img", "aria-label": "How many of 512 decoys of each kind still get a graph answer after each check. The table below has the counts." });
      rows.forEach((r, i) => {
        const y = top + lane * i + (narrow ? 50 : lane / 2), counts = r.cells.map(num);
        s.append(svg("text", narrow ? { x: 0, y: y - 24, class: "ink" } : { x: 0, y: y + 5, class: "ink" }, r.name));
        const stops = [left, ...gate, right];
        counts.forEach((n, k) => {
          if (!n) return;
          const t = Math.max(2, (n / 512) * 24);
          s.append(svg("rect", { x: stops[k], y: y - t / 2, width: stops[k + 1] - stops[k], height: t, fill: k === 3 ? "var(--b)" : "var(--a)" }));
        });
        s.append(svg("text", { x: w, y: y + 5, "text-anchor": "end", class: "strong" }, counts[3]));
      });
      gate.forEach((x, k) => {
        const posts = narrow ? rows.map((_, i) => [top + lane * i + 32, 36]) : [[top - 6, h - top]]; // phones: leave room for the lane names
        posts.forEach(([y, height]) => s.append(svg("rect", { x: x - 4, y, width: 8, height, fill: "var(--ink-2)", stroke: "var(--surface)", "stroke-width": 2 })));
        s.append(svg("text", { x, y: 16, "text-anchor": "middle", class: "ink" }, ["Valid?", narrow ? "Names?" : "Right names?", narrow ? "Context?" : "Right context?"][k]));
      });
      holder.replaceChildren(s);
    });
  },

  // One stem per sampling problem, from the value without the current to the value with it.
  stems(fig, plot, { rows }) {
    const views = [{ at: 0, unit: "updates", top: 10, step: 2 }, { at: 2, unit: "variance", top: 14, step: 2 }];
    const notes = JSON.parse(fig.dataset.notes), note = el("p", { className: "note", ariaLive: "polite" });
    const holder = el("div", { className: "plot" }), tip = el("div", { className: "tip" });
    let view = 0, width = 0;
    const draw = () => {
      if (!width) return;
      const { at, unit, top: max, step } = views[view], w = width, h = 300, left = 30, base = h - 14, y = (v) => base - (v / max) * (base - 14);
      const data = rows.map((r) => ({ name: r.name, a: num(r.cells[at]), b: num(r.cells[at + 1]) })).sort((p, q) => (p.b - p.a) - (q.b - q.a) || p.a - q.a);
      const pitch = (w - left) / data.length, rad = Math.min(5, pitch * .42);
      const s = svg("svg", { width: w, height: h, role: "img", "aria-label": notes[view] });
      for (let v = 0; v <= max; v += step) s.append(svg("line", { x1: left, x2: w, y1: y(v), y2: y(v), class: v ? "grid" : "axis" }), svg("text", { x: left - 8, y: y(v) + 4.5, "text-anchor": "end" }, v));
      data.forEach((d, i) => {
        const x = left + pitch * (i + .5), color = d.b < d.a ? "var(--a)" : d.b > d.a ? "var(--b)" : "var(--rest)";
        if (d.a !== d.b) s.append(svg("line", { x1: x, x2: x, y1: y(d.a), y2: y(d.b), stroke: color, "stroke-width": 2 }), svg("circle", { cx: x, cy: y(d.a), r: rad - 1, fill: "var(--surface)", stroke: "var(--rest)", "stroke-width": 1.5 }));
        s.append(svg("circle", { cx: x, cy: y(d.b), r: rad, fill: color }));
      });
      const point = (event) => {
        const box = s.getBoundingClientRect(), i = Math.max(0, Math.min(data.length - 1, Math.floor((event.clientX - box.left - left) / pitch))), d = data[i];
        tip.textContent = `${d.name.replace(" ", ", seed ")}: ${d.a} to ${d.b} ${unit}`;
        tip.style.opacity = 1;
        tip.style.left = `${Math.max(0, Math.min(w - tip.offsetWidth, left + pitch * (i + .5) - tip.offsetWidth / 2))}px`;
        tip.style.top = `${y(Math.max(d.a, d.b)) - tip.offsetHeight - 14}px`;
      };
      s.addEventListener("pointermove", point);
      s.addEventListener("pointerdown", point);
      s.addEventListener("pointerleave", () => { tip.style.opacity = 0; });
      holder.replaceChildren(s, tip);
    };
    const seg = segmented(["Time to mix", "Long-run variance"], "Choose a measure", (i) => { view = i; note.textContent = notes[i]; draw(); });
    plot.append(seg.box, fig.querySelector(".key"), holder, note);
    seg.show(0);
    onWidth(holder, (w) => { width = w; draw(); });
  },

  // Dots on a shared axis. One value per row, or two joined by a line.
  dots(fig, plot, { heads, rows }) {
    const [lo, hi, step] = fig.dataset.axis.split(",").map(Number), pairs = fig.dataset.pairs !== undefined;
    const holder = el("div");
    plot.append(holder);
    onWidth(holder, (w) => {
      const narrow = w < 620, lane = narrow ? (pairs ? 76 : 54) : 40, left = narrow ? 18 : 280, right = w - (narrow ? 20 : 78), h = lane * rows.length + 34;
      const x = (v) => left + ((v - lo) / (hi - lo)) * (right - left);
      const s = svg("svg", { width: w, height: h, role: "img", "aria-label": rows.map((r) => `${r.name}: ${r.cells.slice(0, pairs ? 2 : 1).join(" against ")}`).join("; ") });
      for (let v = lo; v <= hi; v += step) s.append(svg("line", { x1: x(v), x2: x(v), y1: 4, y2: h - 30, class: "grid" }), svg("text", { x: x(v), y: h - 10, "text-anchor": "middle" }, `${v}%`));
      rows.forEach((r, i) => {
        const y = lane * i + (narrow ? lane - 18 : lane / 2), hot = pairs || i === Number(fig.dataset.hot);
        s.append(svg("text", { x: 0, y: narrow ? y - (pairs ? 36 : 16) : y + 4.5, class: hot && !pairs ? "strong" : "ink" }, r.name));
        const a = num(r.cells[0]), b = pairs ? num(r.cells[1]) : a;
        if (pairs) s.append(svg("line", { x1: x(a), x2: x(b), y1: y, y2: y, stroke: "var(--ui-line)", "stroke-width": 2 }), svg("circle", { cx: x(b), cy: y, r: 6, fill: "var(--b)", stroke: "var(--surface)", "stroke-width": 2 }));
        s.append(svg("circle", { cx: x(a), cy: y, r: 6, fill: hot ? "var(--a)" : "var(--rest)", stroke: "var(--surface)", "stroke-width": 2 }));
        if (narrow) s.append(pairs ? svg("text", { x: 0, y: y - 16 }, heads.map((name, k) => `${name} ${r.cells[k]}`).join(", ")) : svg("text", { x: w, y: y - 16, "text-anchor": "end", class: "ink" }, r.cells[0]));
        else if (pairs) [[a, b, r.cells[0]], [b, a, r.cells[1]]].forEach(([v, other, t]) => s.append(svg("text", { x: x(v) + (v > other ? 13 : -13), y: y + 4.5, "text-anchor": v > other ? "start" : "end", class: "ink" }, t)));
        else s.append(svg("text", { x: x(a) + 13, y: y + 4.5, class: "ink" }, r.cells[0]));
      });
      holder.replaceChildren(s);
    });
  },
};

for (const fig of document.querySelectorAll("figure[data-chart]")) {
  const plot = el("div", { className: "plot" }), details = fig.querySelector("details");
  details.before(plot);
  charts[fig.dataset.chart](fig, plot, readTable(details.querySelector("table")));
  details.open = false;
}

// The hero cloth: point, tap or use the arrow keys to read one recorded pair.
const field = document.getElementById("field");
if (field) {
  const data = await (await fetch(new URL("cloth.json", import.meta.url))).json();
  const say = document.getElementById("say"), rest = say.textContent;
  const [across, down, pick] = ["hair", "hair", "pick"].map((className) => field.appendChild(el("i", { className })));
  const columns = data.studies.flatMap((s) => s.contrasts.map(([label, signs], i) => ({ study: s, label, signs, x: s.x + i * data.cell })));
  let c = 0, r = 0;
  const px = (v, total) => `${(100 * v) / total}%`;
  const show = () => {
    const { study, label, signs, x } = columns[c], y = data.top + r * data.cell;
    field.classList.add("on");
    Object.assign(pick.style, { left: px(x, data.width), top: px(y, data.height), width: px(data.cell, data.width), height: px(data.cell, data.height) });
    Object.assign(down.style, { left: px(x, data.width), top: 0, width: px(data.cell, data.width), height: "100%" });
    Object.assign(across.style, { left: px(study.x, data.width), top: px(y, data.height), width: px(study.contrasts.length * data.cell, data.width), height: px(data.cell, data.height) });
    const outcome = study.words["+0-".indexOf(signs[r])];
    say.replaceChildren(el("strong", { textContent: `${outcome}. ` }), `${study.title}, seed ${r + 1} of 16: ${label}.`);
  };
  const at = (event) => {
    const box = field.getBoundingClientRect(), x = ((event.clientX - box.left) / box.width) * data.width, y = ((event.clientY - box.top) / box.height) * data.height;
    const hit = columns.findIndex((col) => x >= col.x && x < col.x + data.cell);
    if (hit < 0) return;
    c = hit;
    r = Math.max(0, Math.min(15, Math.floor((y - data.top) / data.cell)));
    show();
  };
  const clear = () => { field.classList.remove("on"); say.textContent = rest; };
  field.addEventListener("pointermove", (e) => { if (e.pointerType === "mouse") at(e); });
  field.addEventListener("click", at);
  field.addEventListener("pointerleave", (e) => { if (e.pointerType === "mouse" && document.activeElement !== field) clear(); });
  field.addEventListener("blur", clear);
  field.addEventListener("keydown", (e) => {
    const move = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key];
    if (!move) return;
    e.preventDefault();
    c = (c + move[0] + columns.length) % columns.length;
    r = (r + move[1] + 16) % 16;
    show();
    pick.scrollIntoView({ block: "nearest", inline: "nearest" });
  });
}

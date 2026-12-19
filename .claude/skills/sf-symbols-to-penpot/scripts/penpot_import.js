// Penpot MCP helpers for importing SF Symbols as components.
// Send this whole file as the `code` of one mcp__penpot__execute_code call; it registers
// helpers on `storage.sfs` (storage is wiped when the Penpot tab or plugin reloads — resend then).
//
// Data comes from chunks/chunk_NN.json produced by build_svgs.sh, served by cors_server.py:
//   entry = [weight, name, width, height, [[pathD, role], ...]]
//   role: "f" fill | "b" knockout base | "c" knockout cutter (subtracted from the base)

const sfs = {};

// Fetch every chunk from the local server (http://127.0.0.1:<port>/chunk_NN.json).
sfs.load = async (baseUrl, chunkCount) => {
  const all = [];
  for (let i = 0; i < chunkCount; i++) {
    const file = `chunk_${String(i).padStart(2, "0")}.json`;
    all.push(...await (await fetch(`${baseUrl}/${file}`)).json());
  }
  sfs.entries = all;
  return all.length;
};

const svgOf = (w, h, ds) =>
  `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">` +
  ds.map(d => `<path fill="#000000" d="${d}"/>`).join("") + `</svg>`;

// New shapes can land inside whatever board sits under them (and then can't become components),
// so reparent to the page root right away.
const fromSvg = (svg, x, y) => {
  const s = penpot.createShapeFromSvg(svg);
  penpot.root.appendChild(s);
  s.x = x; s.y = y;
  return s;
};

// Create one component "<groupPath> / <weight> / <name>" whose main instance sits at (x, y).
sfs.importSymbol = (entry, x, y, groupPath = "SF Symbols") => {
  const [weight, name, w, h, paths] = entry;
  const fills = paths.filter(p => p[1] === "f").map(p => p[0]);
  let shape;
  if (fills.length) {
    shape = fromSvg(svgOf(w, h, fills), x, y);
  } else {
    // Knockout: subtract only the path layers. The SVG importer adds a full-size
    // "base-background" rect to each group; subtracting that would erase everything.
    shape = fromSvg(svgOf(w, h, paths.filter(p => p[1] === "b").map(p => p[0])), x, y);
    const cut = fromSvg(svgOf(w, h, paths.filter(p => p[1] === "c").map(p => p[0])), x, y);
    const basePaths = shape.children.filter(c => c.type === "path");
    const cutPaths = cut.children.filter(c => c.type === "path");
    const bool = penpot.createBoolean("difference", [...basePaths, ...cutPaths]);
    shape.appendChild(bool);
    cut.children.forEach(c => c.remove());
    cut.remove();
  }
  // Keep the importer's background rect as a transparent "Frame": it preserves the symbol's
  // own padding box, so every symbol scales consistently (frame size × pt / 64).
  shape.children.forEach(c => {
    if (c.name === "base-background") { c.name = "Frame"; c.fills = []; c.strokes = []; }
    else c.name = "Glyph";
  });
  shape.name = name;
  const comp = penpot.library.local.createComponent([shape]);
  comp.name = name;
  comp.path = `${groupPath} / ${weight}`;
  comp.mainInstance().fills = [];
  return comp;
};

const labelFont = () =>
  penpot.fonts.all.find(f => f.name === "SF Pro Text") || penpot.fonts.all.find(f => f.name === "Inter");

const makeText = (str, x, y, size, weight, color, width) => {
  const t = penpot.createText(str);
  penpot.root.appendChild(t);
  const font = labelFont();
  if (font) font.applyToText(t, font.variants.find(v => v.fontWeight === String(weight) && v.fontStyle === "normal") || font.variants[0]);
  t.fontSize = String(size);
  t.fills = [{ fillColor: color, fillOpacity: 1 }];
  t.x = x; t.y = y;
  if (width) { t.resize(width, Math.ceil(size * 1.3)); t.align = "center"; t.growType = "auto-height"; }
  else t.growType = "auto-width";
  return t;
};

// Lay one weight out as a labeled grid on the current page. Skips symbols that already exist as
// components (so re-runs only add new ones). Returns { created, skipped }.
sfs.importWeight = (weight, sectionY, opts = {}) => {
  const { columns = 12, cellW = 130, cellH = 150, groupPath = "SF Symbols", only = null } = opts;
  const existing = new Set(penpot.library.local.components
    .filter(c => c.path === `${groupPath} / ${weight}`).map(c => c.name));
  const entries = sfs.entries.filter(e => e[0] === weight && (!only || only.includes(e[1])));
  const title = makeText(`${groupPath} — ${weight[0].toUpperCase() + weight.slice(1)} (64 pt, medium scale)`, 0, sectionY, 28, 700, "#000000");
  title.name = `Title / ${weight}`;
  const labels = [];
  let created = 0, skipped = 0;
  entries.forEach((e, i) => {
    const [, name, w, h] = e;
    if (existing.has(name)) { skipped++; return; }
    const cx = (i % columns) * cellW, cy = sectionY + 70 + Math.floor(i / columns) * cellH;
    sfs.importSymbol(e, cx + (cellW - 10 - w) / 2, cy + (100 - h) / 2, groupPath);
    labels.push(makeText(name, cx, cy + 108, 11, 400, "#6E6E73", cellW - 10));
    created++;
  });
  if (labels.length) { const g = penpot.group(labels); g.name = `Labels / ${weight}`; }
  return { created, skipped };
};

// Find a symbol component, e.g. sfs.component("semibold", "plus").
sfs.component = (weight, name, groupPath = "SF Symbols") =>
  penpot.library.local.components.find(c => c.path === `${groupPath} / ${weight}` && c.name === name);

// Color every glyph layer of an instance. color: "#RRGGBB" or ["#RRGGBB", opacity].
sfs.tint = (inst, color) => {
  const fill = Array.isArray(color) ? { fillColor: color[0], fillOpacity: color[1] } : { fillColor: color, fillOpacity: 1 };
  penpotUtils.findShapes(s => s.name === "Glyph", inst).forEach(g => {
    g.fills = [fill];
    if (g.type === "boolean") g.children.forEach(ch => { ch.fills = [fill]; });
  });
};

// Place an instance at point size `pt` (SwiftUI font size), centered on (cx, cy), inside `parent`.
sfs.place = (parent, weight, name, pt, cx, cy, color) => {
  const comp = sfs.component(weight, name);
  if (!comp) throw new Error(`missing component ${weight}/${name}`);
  const main = comp.mainInstance();
  const inst = comp.instance();
  parent.appendChild(inst);
  inst.resize(main.width * pt / 64, main.height * pt / 64);
  inst.x = cx - inst.width / 2; inst.y = cy - inst.height / 2;
  inst.name = `${name} (${weight}, ${pt}pt)`;
  if (color) sfs.tint(inst, color);
  return inst;
};

// Replace an existing icon shape with a symbol instance at the same center and z-order.
sfs.swapIcon = (old, weight, name, pt, color) => {
  const parent = old.parent;
  const idx = parent.children.findIndex(c => c.id === old.id);
  const inst = sfs.place(parent, weight, name, pt, old.x + old.width / 2, old.y + old.height / 2, color);
  parent.insertChild(idx, inst);
  old.remove();
  return inst;
};

storage.sfs = sfs;
return Object.keys(sfs);

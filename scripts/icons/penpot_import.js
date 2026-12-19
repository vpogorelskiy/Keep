// Penpot MCP helper: bring the Keep glyph set into the Penpot file as components "Phosphor / <weight> /
// <name>" (and "Keep / <weight> / <name>" for Keep's own drawings, such as split) on the page "Phosphor".
// Steps: design/icons/README.md → Penpot.
//
// Send this whole file as the `code` of one mcp__penpot__execute_code call; it registers `storage.glyphs`
// (plugin storage is wiped when the Penpot tab or plugin reloads; resend the file then). Then:
//   await storage.glyphs.load("http://127.0.0.1:8765/phosphor_glyphs.json")
//   await storage.glyphs.sync()
// sync() creates the components the file lacks, lays the page out by weight and returns
// { created, counts, notInManifest }. Components not in the manifest are reported, never deleted
// (other pages may use them).

const glyphs = {};
const WEIGHTS = ["regular", "bold", "fill"];
const GROUPS = ["Phosphor", "Keep"];
const GRID = { columns: 12, cellW: 130, cellH: 150, glyph: 64 };

glyphs.load = async (url) => {
  glyphs.entries = await (await fetch(url)).json(); // [[weight, name, [pathData…], group], …]
  return glyphs.entries.length;
};

const groupOf = e => e[3] || "Phosphor";

glyphs.component = (group, weight, name) =>
  penpot.library.local.components.find(c => c.path === `${group} / ${weight}` && c.name === name);

const labelFont = () =>
  penpot.fonts.all.find(f => f.name === "SF Pro Text") || penpot.fonts.all.find(f => f.name === "Inter");

const text = (str, x, y, size, weight, color, width) => {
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

// One component from Phosphor's 256-unit drawing, scaled to 64 × 64. The SVG importer's background rect
// stays as a transparent "Frame" so instances keep Phosphor's padding box; paths are named "Glyph".
glyphs.create = ([weight, name, paths, group = "Phosphor"], x, y) => {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">` +
    paths.map(d => `<path fill="#000000" d="${d}"/>`).join("") + `</svg>`;
  const shape = penpot.createShapeFromSvg(svg);
  penpot.root.appendChild(shape); // new shapes can land inside a board under them
  shape.children.forEach(c => {
    if (c.name === "base-background") { c.name = "Frame"; c.fills = []; c.strokes = []; }
    else c.name = "Glyph";
  });
  shape.resize(GRID.glyph, GRID.glyph);
  shape.x = x; shape.y = y;
  shape.name = name;
  const comp = penpot.library.local.createComponent([shape]);
  comp.name = name;
  comp.path = `${group} / ${weight}`;
  comp.mainInstance().fills = [];
  return comp;
};

glyphs.sync = async () => {
  if (!glyphs.entries) throw new Error("call storage.glyphs.load(url) first");
  let page = penpotUtils.getPageByName("Phosphor");
  if (!page) { page = penpot.createPage(); page.name = "Phosphor"; }
  await penpot.openPage(page);
  if (penpot.currentPage.id !== page.id) throw new Error("couldn't open the Phosphor page");

  const created = [];
  for (const e of glyphs.entries) {
    if (!glyphs.component(groupOf(e), e[0], e[1])) { glyphs.create(e, -2000, 0); created.push(`${groupOf(e)}/${e[0]}/${e[1]}`); }
  }

  // Lay out every weight as a titled grid; titles and labels are rebuilt, main instances moved.
  page.root.children.filter(s => /^(Title|Labels) \/ /.test(s.name)).forEach(s => s.remove());
  let y = 0;
  const counts = {};
  for (const group of GROUPS) for (const weight of WEIGHTS) {
    const comps = penpot.library.local.components
      .filter(c => c.path === `${group} / ${weight}`)
      .sort((a, b) => a.name.localeCompare(b.name));
    if (!comps.length) continue;
    counts[`${group}/${weight}`] = comps.length;
    const title = text(`${group} — ${weight[0].toUpperCase() + weight.slice(1)} (design/icons, 256 grid at 64)`, 0, y, 28, 700, "#000000");
    title.name = `Title / ${group} / ${weight}`;
    const labels = comps.map((c, i) => {
      const cx = (i % GRID.columns) * GRID.cellW, cy = y + 70 + Math.floor(i / GRID.columns) * GRID.cellH;
      const main = c.mainInstance();
      main.x = cx + (GRID.cellW - 10 - GRID.glyph) / 2; main.y = cy + 18;
      return text(c.name, cx, cy + 108, 11, 400, "#6E6E73", GRID.cellW - 10);
    });
    const labelGroup = penpot.group(labels);
    labelGroup.name = `Labels / ${group} / ${weight}`;
    y += 70 + Math.ceil(comps.length / GRID.columns) * GRID.cellH + 80;
  }

  const wanted = new Set(glyphs.entries.map(e => `${groupOf(e)} / ${e[0]}/${e[1]}`));
  const notInManifest = penpot.library.local.components
    .filter(c => GROUPS.some(g => c.path.startsWith(`${g} / `)) && !wanted.has(`${c.path}/${c.name}`))
    .map(c => `${c.path}/${c.name}`);
  return { created, counts, notInManifest };
};

storage.glyphs = glyphs;
return Object.keys(glyphs);

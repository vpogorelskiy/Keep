// Keep: App Store screenshots in Penpot (KEEP-037). Penpot plugin code for the Penpot MCP's execute_code.
//
// Send this whole file in ONE execute_code call. It registers `storage.store`; plugin storage is wiped when the
// Penpot tab or plugin reloads, so send it again when `storage.store` is missing. Usage and the whole flow:
// .claude/skills/ios-store-screenshots-penpot/SKILL.md.
//
// Page "App Store Screenshots": the en-US row of seven boards is the template, named
// "App Store / en-US / Light — <n> <Name>". Every other language is a copy of that row with the texts swapped,
// one row per language (rows in the order of texts.json, i.e. languages.json), a header "<Language> · <tag>" above.
// After the swap, fit rules redo by hand what SwiftUI does at runtime (wrap, truncate, grow), matching the app.
//
// Long work runs in the background (execute_code times out after 120 s): start it, then poll `storage.store.state`.

(() => {
  const BRIDGE = "http://127.0.0.1:8767";
  const PAGE = "App Store Screenshots";
  const SCREEN_W = 402; // the phone screen inside each board, in pt; board scale S = board width / SCREEN_W
  const ROW_GAP = 360; // between rows, room for the header
  const SLUGS = { 1: "shared", 2: "add-expense", 3: "voice", 4: "split", 5: "drafts", 6: "budget", 7: "overview" };
  const STORE_WIDTHS = [1206, 1320]; // 6.3" and 6.9"
  const LANG_NAMES = {
    "en-US": "English (US)", "en-GB": "English (UK)", "de-DE": "German", "fr-FR": "French", "es-ES": "Spanish",
    "it": "Italian", "nl-NL": "Dutch", "pt-PT": "Portuguese (Portugal)", "pt-BR": "Portuguese (Brazil)",
    "ru": "Russian", "uk": "Ukrainian", "pl": "Polish", "cs": "Czech", "sk": "Slovak", "hu": "Hungarian",
    "ro": "Romanian", "sv": "Swedish", "da": "Danish", "no": "Norwegian", "fi": "Finnish",
  };
  // Board texts that are the same in every language.
  const KEEP_AS_IS = new Set(["9:41", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", ".", " "]);

  const pg = () => penpot.currentPage;
  const wait = ms => new Promise(r => setTimeout(r, ms));
  const findAll = (root, pred) => { const r = []; const w = s => { if (!s) return; if (pred(s)) r.push(s); (s.children || []).forEach(w); }; w(root); return r; };
  const find1 = (root, pred) => findAll(root, pred)[0] || null;
  const texts = root => findAll(root, s => s.type === "text");

  const S = {
    boards: {}, // tag → {n: boardId}
    T: null, // tag → {key: text}, from texts.json
    order: [],
    state: null, // background job progress
  };

  // ---------- setup ----------

  // Opens the page and finds every language row by board name. Call first in a new session.
  S.discover = async () => {
    if (pg().name !== PAGE) await penpot.openPage(penpotUtils.getPageByName(PAGE));
    S.boards = {};
    for (const s of pg().root.children) {
      const m = s.type === "board" && /^App Store \/ (\S+) \/ Light — (\d) /.exec(s.name);
      if (m) (S.boards[m[1]] = S.boards[m[1]] || {})[m[2]] = s.id;
    }
    if (!S.boards["en-US"] || Object.keys(S.boards["en-US"]).length !== 7) throw new Error("en-US template row not found on " + PAGE);
    return Object.fromEntries(Object.entries(S.boards).map(([t, b]) => [t, Object.keys(b).length]));
  };

  // Loads the texts that bridge.py serves (mockup_texts.py output).
  S.loadTexts = async () => {
    const res = await fetch(BRIDGE + "/texts.json");
    if (!res.ok) throw new Error("bridge: " + res.status);
    S.T = await res.json();
    S.order = Object.keys(S.T);
    return S.order;
  };

  // English board texts that have no entry in texts.json (they would stay English). Run after a template change.
  S.checkTemplate = () => {
    const map = S.T["en-US"]; const misses = new Set();
    for (const [n, id] of Object.entries(S.boards["en-US"])) {
      for (const t of texts(pg().getShapeById(id))) {
        const en = t.characters;
        if (!t.hidden && !KEEP_AS_IS.has(en) && map[`${n}:${en}`] === undefined && map[en] === undefined) misses.add(`${n}:${en}`);
      }
    }
    return [...misses];
  };

  const rowHeight = () => pg().getShapeById(S.boards["en-US"][1]).height + ROW_GAP;
  const scaleOf = n => pg().getShapeById(S.boards["en-US"][n]).width / SCREEN_W;

  // ---------- build ----------

  S.removeLanguage = (tag) => {
    if (tag === "en-US") throw new Error("en-US is the template");
    for (const id of Object.values(S.boards[tag] || {})) { const b = pg().getShapeById(id); if (b) b.remove(); }
    for (const c of pg().root.children) if (c.name === `Row header / ${tag}`) c.remove();
    delete S.boards[tag];
  };

  const addHeader = (tag, y) => {
    const template = pg().root.children.find(c => c.name === "Row header / en-US");
    if (!template) throw new Error("Row header / en-US missing");
    const h = template.clone();
    h.characters = `${LANG_NAMES[tag] || tag} · ${tag}`;
    h.name = `Row header / ${tag}`;
    h.x = template.x; h.y = y + (template.y - pg().getShapeById(S.boards["en-US"][1]).y);
  };

  // Copies the en-US row into the language's row and swaps every text. Returns texts with no translation.
  S.buildLanguage = (tag) => {
    if (tag === "en-US") throw new Error("en-US is the template");
    const map = S.T[tag]; if (!map) throw new Error("no texts for " + tag);
    if (S.boards[tag]) S.removeLanguage(tag);
    const row = S.order.indexOf(tag); if (row < 0) throw new Error(tag + " not in texts.json");
    const misses = new Set();
    S.boards[tag] = {};
    const y0 = pg().getShapeById(S.boards["en-US"][1]).y + row * rowHeight();
    for (const [n, id] of Object.entries(S.boards["en-US"])) {
      const src = pg().getShapeById(id);
      const b = src.clone();
      b.x = src.x; b.y = y0 + (src.y - pg().getShapeById(S.boards["en-US"][1]).y);
      b.name = src.name.replace("/ en-US /", `/ ${tag} /`);
      S.boards[tag][n] = b.id;
      for (const t of texts(b)) {
        const en = t.characters;
        const val = map[`${n}:${en}`] !== undefined ? map[`${n}:${en}`] : map[en];
        if (val === undefined) { if (!t.hidden && !KEEP_AS_IS.has(en)) misses.add(`${n}:${en}`); } else if (val !== en) t.characters = val;
      }
    }
    addHeader(tag, y0);
    return [...misses];
  };

  // ---------- fit rules (each mirrors what the app's layout does) ----------

  // Shortens texts with "…" until they fit maxW; anchor 'center' keeps the centre. Never ends on a separator.
  const truncate = async (items) => {
    for (const it of items) { it.full = it.t.characters; it.cut = it.full.length; it.t.growType = "auto-width"; }
    await wait(1200);
    for (const it of items) it.center = it.t.x + it.t.width / 2;
    for (let iter = 0; iter < 40; iter++) {
      let changed = false;
      for (const it of items) {
        if (it.t.width > it.maxW + 0.5 && it.cut > 1) {
          it.cut = Math.max(1, it.cut - (it.t.width - it.maxW > 40 ? 3 : 1));
          it.t.characters = it.full.slice(0, it.cut).replace(/[\s·,→-]+$/, "") + "…";
          changed = true;
        }
      }
      if (!changed) break;
      await wait(700);
    }
    for (const it of items) if (it.anchor === "center") it.t.x = it.center - it.t.width / 2;
    return items.filter(i => i.cut < i.full.length).map(i => `"${i.full}" → "${i.t.characters}"`);
  };

  // Single-line texts that got longer: widen them, keeping their alignment.
  const fitTexts = async (tag) => {
    const cands = [];
    for (const [n, id] of Object.entries(S.boards[tag])) {
      const enB = pg().getShapeById(S.boards["en-US"][n]), b = pg().getShapeById(id);
      const en = texts(enB), tr = texts(b);
      for (let i = 0; i < tr.length; i++) {
        const t = tr[i], e = en[i];
        if (t.hidden || t.characters === e.characters || ["Headline", "Subline"].includes(t.name)) continue;
        const fs = Number(t.fontSize), lh = Number(t.lineHeight) || 1.2;
        if (e.height > fs * lh * 1.6) continue; // multi-line in the template: leave it
        cands.push({ t, n, ox: e.x - enB.x + b.x, oy: e.y - enB.y + b.y, ow: e.width, oh: e.height, grow: e.growType });
        t.growType = "auto-width";
      }
    }
    await wait(2500);
    const report = [];
    for (const c of cands) {
      const t = c.t, nw = t.width;
      if (nw <= c.ow + 0.5) { t.resize(c.ow, c.oh); t.growType = c.grow; t.x = c.ox; t.y = c.oy; continue; }
      if (t.align === "right") t.x = c.ox + c.ow - nw; else if (t.align === "center") t.x = c.ox + (c.ow - nw) / 2; else t.x = c.ox;
      t.y = c.oy;
      if (c.grow !== "auto-width") report.push(`${c.n} ${t.name} ${Math.round(c.ow)}→${Math.round(nw)} "${t.characters}"`);
    }
    return report;
  };

  // Tag chips on boards 2 and 4: capsule fits its label, chips stay 8 pt apart.
  const fitChips = (tag) => {
    for (const n of [2, 4]) {
      const chips = findAll(pg().getShapeById(S.boards[tag][n]), s => s.type === "group" && s.name.startsWith("Tag / ")).sort((a, c) => a.x - c.x);
      let prev = null;
      for (const c of chips) {
        const cap = c.children.find(x => x.type === "rectangle"), lbl = c.children.find(x => x.type === "text");
        if (!lbl) { prev = c.x + c.width; continue; }
        if (prev !== null) { const dx = prev + 8 - cap.x; for (const ch of c.children) ch.x += dx; }
        cap.resize(lbl.x + lbl.width + 12 - cap.x, cap.height);
        c.name = "Tag / " + lbl.characters; prev = cap.x + cap.width;
      }
    }
  };

  // Headline: at most 2 lines, subline 1; shrink in 0.5 pt steps, not below 28 / 13 pt.
  const fitHeadlines = async (tag) => {
    const out = [], items = [];
    for (const [n, id] of Object.entries(S.boards[tag])) {
      const b = pg().getShapeById(id), enB = pg().getShapeById(S.boards["en-US"][n]), s = scaleOf(n);
      for (const name of ["Headline", "Subline"]) {
        const h = b.children.find(c => c.name === name); if (!h) continue;
        const base = Number(enB.children.find(c => c.name === name).fontSize);
        h.fontSize = String(base);
        items.push({ n, name, h, s, base, fs: base, maxLines: name === "Headline" ? 2 : 1, min: (name === "Headline" ? 28 : 13) * s });
      }
    }
    await wait(1200);
    for (let iter = 0; iter < 30; iter++) {
      let changed = false;
      for (const it of items) {
        if (it.h.height > it.fs * 1.12 * (it.maxLines + 0.5) && it.fs > it.min) { it.fs -= 0.5 * it.s; it.h.fontSize = String(it.fs); changed = true; }
      }
      if (!changed) break;
      await wait(700);
    }
    for (const it of items) {
      if (it.fs !== it.base) out.push(`${it.n} ${it.name} → ${(it.fs / it.s).toFixed(1)}pt`);
      if (it.h.height > it.fs * 1.12 * (it.maxLines + 0.5)) out.push(`${it.n} ${it.name} STILL TOO LONG`);
    }
    return out;
  };

  // Favorites grid (board 3): titles one line with "…" (lineLimit 1); "Any amount" wraps and makes its row
  // taller; the Edit capsule fits its label.
  const fitFavorites = async (tag) => {
    const b = pg().getShapeById(S.boards[tag][3]);
    const grid = find1(b, s => s.name === "Favorites Grid");
    const cells = grid.children.filter(c => c.name.startsWith("Favorite Cell /") && !c.name.endsWith("New Favorite"));
    const any = S.T[tag]["Any amount"];
    const log = [];
    const sorted = c => c.children.filter(k => k.type === "text").sort((a, z) => a.y - z.y);
    const titles = cells.map(c => { const t = sorted(c)[0]; t.growType = "auto-width"; return { t, maxW: c.width - 2 * (t.x - c.x), anchor: "left" }; });
    log.push(...(await truncate(titles)).map(s => "title " + s));
    const rows = {};
    for (const c of cells) {
      const amt = sorted(c)[1]; if (!amt || amt.characters !== any) continue;
      amt.growType = "auto-width";
      (rows[Math.round(c.y)] = rows[Math.round(c.y)] || []).push({ c, amt, inner: c.width - 2 * (amt.x - c.x), h0: amt.height });
    }
    await wait(1500);
    for (const items of Object.values(rows)) for (const it of items) if (it.amt.width > it.inner) { it.amt.resize(it.inner, it.h0); it.amt.growType = "auto-height"; it.wrap = true; }
    await wait(1500);
    const extraByRow = {};
    for (const [y, items] of Object.entries(rows)) {
      const extra = Math.max(0, ...items.filter(i => i.wrap).map(i => i.amt.height - i.h0));
      if (extra > 0) extraByRow[y] = extra;
    }
    let shift = 0;
    for (const y of [...new Set(grid.children.map(c => Math.round(c.y)))].sort((a, z) => a - z)) {
      const extra = extraByRow[y] || 0;
      for (const c of grid.children.filter(k => Math.round(k.y) === y)) {
        c.y += shift;
        if (!extra) continue;
        const bg = c.children.find(k => k.type === "rectangle");
        c.resize(c.width, c.height + extra); // stretches the children; fixed below
        if (bg) bg.resize(bg.width, bg.height + extra);
        if (c.name.endsWith("New Favorite")) for (const k of c.children) if (k.type !== "rectangle") k.y += extra / 2;
      }
      if (extra) log.push(`row +${extra.toFixed(0)}`);
      shift += extra;
    }
    // Text tops line up with the tallest wrapped amount of their row.
    for (const y of [...new Set(grid.children.map(c => Math.round(c.y)))]) {
      const rowCells = grid.children.filter(c => Math.round(c.y) === y && !c.name.endsWith("New Favorite"));
      const amts = rowCells.map(c => sorted(c)[1]).filter(Boolean);
      if (!amts.length) continue;
      const tallest = Math.max(...amts.map(a => a.height));
      for (const c of rowCells) { const ts = sorted(c); const extra = tallest - ts[1].height; if (extra > 1) ts.forEach(t => t.y += extra); }
    }
    // Icons: the row resize stretched them; square them again, centred in their circle.
    for (const c of grid.children) {
      const ic = c.children.find(k => k.name === "Icon Image"), circ = c.children.find(k => k.name === "Icon Circle");
      if (ic && Math.abs(ic.height - ic.width) > 0.5) { ic.resize(ic.width, ic.width); if (circ) ic.y = circ.y + (circ.height - ic.height) / 2; }
    }
    const edit = find1(b, s => s.name === "Edit Button");
    if (edit) {
      const lbl = edit.children.find(k => k.type === "text"), bg = edit.children.find(k => k.type !== "text");
      lbl.growType = "auto-width"; await wait(1200);
      const need = lbl.width + 32;
      if (need > edit.width) { const right = edit.x + edit.width; edit.resize(need, edit.height); edit.x = right - need; if (bg) { bg.resize(need, bg.height); bg.x = edit.x; } log.push(`edit ${need.toFixed(0)}`); }
      lbl.x = edit.x + (edit.width - lbl.width) / 2;
    }
    return log;
  };

  // "New favorite" tile: the label wraps, centred (multilineTextAlignment(.center)).
  const fitNewFavorite = async (tag) => {
    const cell = find1(pg().getShapeById(S.boards[tag][3]), s => s.name === "Favorite Cell / New Favorite");
    const t = cell.children.find(c => c.name === "Title");
    if (t.width <= cell.width - 16) return null;
    t.resize(cell.width - 16, t.height); t.growType = "auto-height"; t.align = "center"; t.x = cell.x + 8;
    await wait(1200);
    const over = t.y + t.height - (cell.y + cell.height - 8);
    if (over > 0) for (const c of cell.children) c.y -= Math.min(over, 16);
    return "new favorite wrapped";
  };

  // Favorites nav title: centred if it fits between the toolbar buttons, else moved into the gap, else truncated.
  const fitFavTitle = async (tag) => {
    const nav = find1(pg().getShapeById(S.boards[tag][3]), s => s.name === "Navigation Bar");
    const title = nav.children.find(c => c.name === "Title"), edit = nav.children.find(c => c.name === "Edit Button"), gear = nav.children.find(c => c.name === "Settings Button");
    const cx0 = title.x + title.width / 2;
    title.growType = "auto-width"; await wait(1200);
    const gapL = gear.x + gear.width + 8, gapR = edit.x - 8, tw = title.width;
    if (cx0 - tw / 2 >= gapL && cx0 + tw / 2 <= gapR) { title.x = cx0 - tw / 2; return null; }
    const res = tw > gapR - gapL ? await truncate([{ t: title, maxW: gapR - gapL, anchor: "left" }]) : ["nav title shifted"];
    title.x = Math.min(Math.max(gapL, cx0 - title.width / 2), gapR - title.width);
    return res;
  };

  // Boards 2 and 4: the date chip grows leftwards to fit; the split screen's nav title truncates between buttons.
  const fitToolbars = async (tag) => {
    const log = [], items = [];
    for (const n of [2, 4]) {
      const b = pg().getShapeById(S.boards[tag][n]);
      const d = find1(b, s => s.type === "text" && s.name === "Date"); const tb = d.parent;
      const glass = tb.children.find(k => k.name === "Date Button Glass"), cap = tb.children.find(k => k.name === "Date Capsule");
      d.growType = "auto-width"; await wait(900);
      const delta = d.width + 28 - cap.width;
      if (delta > 0) { glass.x -= delta; glass.resize(glass.width + delta, glass.height); cap.x -= delta; cap.resize(cap.width + delta, cap.height); log.push(`${n} date chip +${delta.toFixed(0)}`); }
      d.x = cap.x + (cap.width - d.width) / 2;
      if (n === 4) {
        const title = find1(b, s => s.type === "text" && s.name === "Title" && s.parent.name.startsWith("Split Transaction"));
        const close = tb.children.find(k => k.name === "Close Button BG");
        if (title && close) {
          const left = close.x + close.width + 8, right = glass.x - 8, mid = title.x + title.width / 2;
          items.push({ t: title, maxW: 2 * Math.min(mid - left, right - mid), anchor: "center" });
        }
      }
    }
    if (items.length) log.push(...await truncate(items));
    return log;
  };

  // Rows with an amount (transactions, drafts, split lines, budget lines): title and subtitle end before it.
  const truncateRows = async (tag) => {
    const rows = [];
    for (const id of Object.values(S.boards[tag])) {
      rows.push(...findAll(pg().getShapeById(id), s => (s.type === "board" || s.type === "group") && !s.name.startsWith("Favorite Cell")
        && s.children && s.children.some(k => k.type === "text" && k.name === "Amount")
        && s.children.some(k => k.type === "text" && (k.name === "Title" || k.name === "Subtitle"))));
    }
    const amts = rows.map(r => { const a = r.children.find(k => k.type === "text" && k.name === "Amount"); const right = a.x + a.width, align = a.align; a.growType = "auto-width"; return { r, a, right, align }; });
    await wait(1500);
    const items = [];
    for (const { r, a, right, align } of amts) {
      if (align === "right") a.x = right - a.width;
      const limit = a.characters.trim() ? a.x - 8 : r.x + r.width - 16;
      for (const t of r.children.filter(k => k.type === "text" && (k.name === "Title" || k.name === "Subtitle") && !k.hidden)) items.push({ t, maxW: limit - t.x, anchor: "left" });
    }
    return truncate(items);
  };

  // Budgets spending card (board 6): the "days left · per day" detail wraps after "·" when it meets the
  // "… left" text, and the card grows (BudgetCards footer HStack).
  const fitBudgetFooter = async (tag) => {
    const b = pg().getShapeById(S.boards[tag][6]);
    const det = find1(b, s => s.name === "Footer Detail"), diff = find1(b, s => s.name === "Footer Difference");
    const sec = det.parent, card = sec.children.find(c => c.name === "Card");
    const right = card.x + card.width - 16, h0 = det.height;
    det.growType = "auto-width"; diff.growType = "auto-width"; await wait(1500);
    const maxW = right - (diff.x + diff.width + 8);
    if (det.width <= maxW) { det.x = right - det.width; return null; }
    if (!det.characters.includes("\n")) det.characters = det.characters.replace(" · ", " ·\n");
    await wait(900);
    det.resize(Math.min(maxW, det.width), det.height); det.growType = "auto-height"; det.align = "right"; det.x = right - det.width;
    await wait(1500);
    const extra = det.height - h0; if (extra <= 0) return "footer wrapped";
    card.resize(card.width, card.height + extra);
    const secBottom = sec.y + sec.height - extra;
    for (const k of sec.parent.children) if (k.id !== sec.id && k.y >= secBottom - 1 && !/Tab Bar|Home Indicator/.test(k.name)) k.y += extra;
    return `footer wrapped +${Math.round(extra)}`;
  };

  // Keypad amount + currency code centred as a pair (boards 2 and 4).
  const fitAmountPair = (tag) => {
    for (const n of [2, 4]) {
      const v = find1(pg().getShapeById(S.boards[tag][n]), s => s.name === "Amount Value");
      const cur = v.parent.children.find(x => x.name === "Currency"), bg = v.parent.children.find(x => x.name === "Amount Background");
      const x0 = bg.x + bg.width / 2 - (v.width + 6 + cur.width) / 2;
      v.x = x0; cur.x = x0 + v.width + 6;
    }
  };

  S.fitLanguage = async (tag) => {
    const log = [];
    log.push(...await fitTexts(tag));
    fitChips(tag);
    log.push(...await fitHeadlines(tag));
    log.push(...await fitFavorites(tag));
    log.push(...await fitToolbars(tag));
    log.push(...await truncateRows(tag));
    for (const f of [fitBudgetFooter, fitFavTitle, fitNewFavorite]) { const r = await f(tag); if (r) log.push(...[].concat(r)); }
    fitAmountPair(tag);
    return log;
  };

  // ---------- background jobs ----------

  const run = (label, steps) => {
    if (S.state && S.state.running) throw new Error(`busy: ${S.state.label} (${S.state.current})`);
    S.state = { label, running: true, done: 0, total: steps.length, current: null, log: {}, errors: [] };
    (async () => {
      for (const [name, fn] of steps) {
        S.state.current = name;
        try { const r = await fn(); if (r && (!Array.isArray(r) || r.length)) S.state.log[name] = r; } catch (e) { S.state.errors.push(`${name}: ${e.message}`); }
        S.state.done++;
      }
      S.state.running = false; S.state.current = null;
    })();
    return `${label}: ${steps.length} steps started; poll storage.store.state`;
  };

  // Builds and fits the given languages (default: every language in texts.json except en-US).
  S.startBuild = (tags) => {
    const list = (tags || S.order).filter(t => t !== "en-US");
    return run("build", list.map(tag => [tag, async () => { const misses = S.buildLanguage(tag); const log = await S.fitLanguage(tag); return misses.length ? [`MISSING: ${misses.join(" | ")}`, ...log] : log; }]));
  };

  // Exports every board of the given languages at both store widths and POSTs them to bridge.py.
  S.startExport = (tags) => {
    const list = tags || Object.keys(S.boards);
    const steps = [];
    for (const tag of list) for (const n of [1, 2, 3, 4, 5, 6, 7]) for (const W of STORE_WIDTHS) {
      const name = `${tag}/${String(n).padStart(2, "0")}_${SLUGS[n]}_${W}.png`;
      steps.push([name, async () => {
        const b = pg().getShapeById(S.boards[tag][n]);
        const bytes = await b.export({ type: "png", scale: W / b.width });
        const res = await fetch(`${BRIDGE}/${name}`, { method: "POST", body: bytes });
        if (!res.ok) throw new Error("bridge " + res.status);
      }]);
    }
    return run("export", steps);
  };

  // ---------- review helpers ----------

  // Groups rows temporarily so export_shape can show them at once (about 2 rows per image); ungroup afterwards.
  S.groupRows = (tags) => {
    const g = penpot.group(tags.flatMap(t => Object.values(S.boards[t]).map(id => pg().getShapeById(id))));
    g.name = "tmp review group"; S.reviewGroup = g.id; return g.id;
  };
  S.ungroupRows = () => { const g = S.reviewGroup && pg().getShapeById(S.reviewGroup); if (g) penpot.ungroup(g); S.reviewGroup = null; };

  storage.store = S;
})();
"storage.store registered: await storage.store.discover(), then loadTexts()";

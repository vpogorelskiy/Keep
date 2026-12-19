// Tests web/assets/lang.js against typical navigator.languages values.
// Usage: node scripts/test_lang_redirect.js [web/assets/lang.js]
const fs = require("fs"), vm = require("vm");
const code = fs.readFileSync(process.argv[2] || "web/assets/lang.js", "utf8");
const LANGS = "en cs da de en-GB es fi fr hu it nb nl pl pt pt-BR ro ru sk sr-Latn sv uk";
function run(languages, path, dataLangs = LANGS) {
  let target = null;
  const ctx = {
    document: { documentElement: { getAttribute: (n) => (n === "data-langs" ? dataLangs : null) } },
    navigator: { languages, language: languages && languages[0] },
    location: { pathname: path, search: "", hash: "", replace: (u) => { target = u; } },
  };
  vm.runInNewContext(code, ctx);
  return target;
}
const cases = [
  [["de-DE", "en"], "/", "/de/"], [["de"], "/support/", "/de/support/"], [["pt-BR"], "/privacy/", "/pt-BR/privacy/"],
  [["pt-PT"], "/", "/pt/"], [["pt"], "/", "/pt/"], [["no"], "/", "/nb/"], [["nb-NO"], "/", "/nb/"], [["nn-NO"], "/", "/nb/"],
  [["sr-RS"], "/", "/sr-Latn/"], [["sr-Latn-RS"], "/", "/sr-Latn/"], [["sr-Cyrl"], "/", "/sr-Latn/"],
  [["en-GB"], "/", "/en-GB/"], [["en-US"], "/", null], [["en"], "/", null], [["ja"], "/", null], [["ja", "de"], "/", "/de/"],
  [["ja", "en-US", "de"], "/", null], [[], "/", null], [["uk-UA"], "/", "/uk/"], [["ru-RU", "en"], "/support/", "/ru/support/"],
  [["ZH-hans"], "/", null], [["fr-CA"], "/", "/fr/"], [["es-419"], "/", "/es/"],
];
let bad = 0;
for (const [langs, path, want] of cases) {
  const got = run(langs, path);
  const ok = got === want; if (!ok) bad++;
  console.log((ok ? "ok  " : "FAIL"), JSON.stringify(langs), path, "->", got, ok ? "" : "(want " + want + ")");
}
console.log("no data-langs ->", run(["de"], "/", ""));
process.exit(bad ? 1 : 0);

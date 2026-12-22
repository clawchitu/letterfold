// No text the player can see may still carry a translator's TODO marker, in any catalog of App/Resources. Comments may.
// node tools/lint-strings.js [catalog.xcstrings …]   (run by sync-from-proto.sh, so by check-generated.sh too, and by sync-xmas.sh)
const fs = require('fs');
const path = require('path');
const dir = path.join(__dirname, '..', 'App', 'Resources');
const files = process.argv.length > 2 ? process.argv.slice(2) : fs.readdirSync(dir).filter((f) => f.endsWith('.xcstrings')).map((f) => path.join(dir, f));
if (!files.length) throw new Error(`no .xcstrings in ${dir}`);
// every text under a localization, plural and device variations included
const texts = (node) => (node && typeof node === 'object' ? Object.entries(node).flatMap(([k, v]) => (k === 'stringUnit' ? [v.value || ''] : texts(v))) : []);
let bad = 0;
for (const file of files) {
  for (const [key, entry] of Object.entries(JSON.parse(fs.readFileSync(file, 'utf8')).strings)) {
    for (const [lang, node] of Object.entries(entry.localizations || {})) {
      for (const text of texts(node)) if (text.includes('TODO')) { bad++; console.error(`${path.basename(file)}: ${key} (${lang}) shows TODO: ${text.slice(0, 60)}`); }
    }
  }
}
if (bad) process.exit(1);
console.log(`lint-strings: ${files.length} catalogs, no TODO in any text`);

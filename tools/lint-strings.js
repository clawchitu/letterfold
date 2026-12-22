// No text the player can see may still carry a translator's marker (TODO in any case or width, 待译), and no key may be without any
// text (the app would show the key), in any catalog of App/Resources. Comments may carry a marker.
// node tools/lint-strings.js [catalog.xcstrings …]   (run by sync-from-proto.sh, so by check-generated.sh too, and by sync-xmas.sh)
const fs = require('fs');
const path = require('path');
const dir = path.join(__dirname, '..', 'App', 'Resources');
const files = process.argv.length > 2 ? process.argv.slice(2) : fs.readdirSync(dir).filter((f) => f.endsWith('.xcstrings')).map((f) => path.join(dir, f));
if (!files.length) throw new Error(`no .xcstrings in ${dir}`);
// every text under a localization, plural and device variations included
const texts = (node) => (node && typeof node === 'object' ? Object.entries(node).flatMap(([k, v]) => (k === 'stringUnit' ? [v.value || ''] : texts(v))) : []);
// NFKC turns full-width ＴＯＤＯ into TODO; in other cases it must be a word of its own (mastodon is not a marker)
const marked = (text) => /TODO|待[译譯]/.test(text.normalize('NFKC')) || /\btodo\b/i.test(text.normalize('NFKC'));
let bad = 0;
const report = (line) => { bad++; console.error(line); };
for (const file of files) {
  for (const [key, entry] of Object.entries(JSON.parse(fs.readFileSync(file, 'utf8')).strings)) {
    if (!texts(entry.localizations).some((t) => t.trim())) report(`${path.basename(file)}: ${key} has no text in any language, the app would show the key`);
    for (const [lang, node] of Object.entries(entry.localizations || {})) {
      for (const text of texts(node)) if (marked(text)) report(`${path.basename(file)}: ${key} (${lang}) shows a translator's marker: ${text.slice(0, 60)}`);
    }
  }
}
if (bad) process.exit(1);
console.log(`lint-strings: ${files.length} catalogs, no translator's marker, no key without text`);

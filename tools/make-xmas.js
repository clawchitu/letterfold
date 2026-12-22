// The Christmas card's boards and words from the web prototype (docs/xmas-1.1.1.md), for tools/sync-xmas.sh:
//   node tools/make-xmas.js <fold-proto>
// Writes Packages/FoldCore/Sources/FoldCore/Resources/xmas.json (levels.json's format, solutions included) and
// App/Resources/Xmas.xcstrings (every key `xmas.*`). levels.json and the book's catalogs are never touched.
// The card's levels are the ones in levels.js marked `xmas: true`, `chapter: 'xmas'` or with an id starting with "xmas" (or
// XMAS_IDS=a,b,c,d); a prototype cut down to the card has only those. None yet: the drafts in tools/xmas-draft/.
const fs = require('fs'), path = require('path'), vm = require('vm');
const proto = path.resolve(process.argv[2]), here = path.join(__dirname, '..');
const req = (f) => require(path.join(proto, f));
const L = req('logic.js'), GEN = req('tools/gen.js'), { report } = req('tools/check.js');
let ALL = req('levels.js');
if (!Array.isArray(ALL)) ALL = ALL.XMAS || ALL.LEVELS || ALL.levels;
const ids = (process.env.XMAS_IDS || '').split(',').filter(Boolean);
let levels = ids.length ? ids.map((id) => ALL.find((l) => l.id === id) || (() => { throw new Error('no level ' + id); })())
  : ALL.filter((l) => l.xmas || l.chapter === 'xmas' || /^xmas/i.test(l.id));
if (!levels.length && ALL.length <= 6) levels = ALL;
const draft = !levels.length;
if (draft) levels = require('./xmas-draft/levels.js');
if (levels.length !== 4) throw new Error(`the card has four levels, found ${levels.length}: ${levels.map((l) => l.id)}`);

const out = levels.map((src, i) => {
  const lv = { id: `xmas.${i + 1}`, map: src.map, tier: src.tier || 'teach', needs: src.needs || [], expect: report(src) };
  if (src.lamp && src.lamp !== 'R') lv.lamp = src.lamp;
  const g = GEN.explore(GEN.prep(src)), bp = GEN.bestPath(g);
  if (!bp) throw new Error(`${src.id}: no solution`);
  lv.len = bp.par + bp.steps;
  let closed = false;
  lv.solution = bp.path.map((k) => { const s = g.nodes.get(k); closed = closed || s.a >= 155; return [s.c, s.r, s.a, closed ? 1 : 0, s.face]; });
  return lv;
});
const pack = { version: 2, columnsPerPage: L.N,
  thresholds: { closedMax: 180 - L.FOLD_MIN, popMin: 180 - L.POP_MAX, popMax: 180 - L.POP_MIN, shadeMax: 180 - L.SHADE_MIN }, levels: out };
fs.writeFileSync(path.join(here, 'Packages/FoldCore/Sources/FoldCore/Resources/xmas.json'),
  JSON.stringify(pack, null, 2).replace(/\[\n\s+(-?\d+),\n\s+(-?\d+),\n\s+(-?\d+),\n\s+(-?\d+),\n\s+(-?\d+)\n\s+\]/g, '[$1, $2, $3, $4, $5]') + '\n');

const LANG = ['zh', 'en', 'ja', 'ko'], CODE = { zh: 'zh-Hans', en: 'en', ja: 'ja', ko: 'ko' };
const ctx = { window: {}, localStorage: { getItem: () => null }, navigator: { languages: ['en'] } };
vm.runInNewContext(fs.readFileSync(path.join(proto, 'i18n.js'), 'utf8'), ctx);
const { strings, levelTexts } = ctx.window.I18N, own = require('./xmas-strings.js');
const cat = {}, missing = [];
const put = (key, vals, comment) => { cat[key] = { comment, extractionState: 'manual', localizations: Object.fromEntries(LANG.map((l, i) => [CODE[l], { stringUnit: { state: 'translated', value: vals[i] } }])) }; };
for (const [k, v] of Object.entries(own.ui)) put(`xmas.${k}`, v, 'The Christmas card. tools/xmas-strings.js. ja/ko: TODO-native-check.');
let web = 0;
for (const k of Object.keys(strings.zh || {}).filter((k) => /^xmas\./.test(k))) {
  web++; put(k, LANG.map((l) => String(strings[l][k] ?? strings.en[k] ?? strings.zh[k])), 'The Christmas card, from fold-proto i18n.js. ja/ko: TODO-native-check.');
}
levels.forEach((src, i) => {
  const t = LANG.map((l) => (levelTexts[l] || {})[src.id]), d = own.levels[src.id] || Object.values(own.levels)[i];
  if (!draft && !t.every(Array.isArray)) missing.push(src.id);
  ['name', 'line', 'hint'].forEach((part, j) => put(`xmas.${i + 1}.${part}`,
    LANG.map((l, n) => (!draft && Array.isArray(t[n]) ? t[n][j] : null) ?? d[n][j]), `Christmas card level ${i + 1} (${src.id}): ${part}. ja/ko: TODO-native-check.`));
});
const sorted = Object.fromEntries(Object.keys(cat).sort().map((k) => [k, cat[k]]));
fs.writeFileSync(path.join(here, 'App/Resources/Xmas.xcstrings'), JSON.stringify({ sourceLanguage: 'en', strings: sorted, version: '1.0' }, null, 2) + '\n');
console.log(`xmas.json: ${draft ? 'DRAFT boards (the prototype has none yet)' : levels.map((l) => l.id).join(' ')}; closes ${out.map((l) => l.solution.filter((s, i, a) => i && s[2] >= 155 && a[i - 1][2] < 155).length).join(' ')}`);
console.log(`Xmas.xcstrings: ${Object.keys(cat).length} keys, ${web} of them the prototype's` + (missing.length ? `; DRAFT texts kept for ${missing.join(' ')}` : ''));

// The Christmas card's boards and words from the web card (docs/xmas-1.1.1.md), for tools/sync-xmas.sh:
//   node tools/make-xmas.js <fold-proto>
// Writes Packages/FoldCore/Sources/FoldCore/Resources/xmas.json (levels.json's format, shortest solutions included) and
// App/Resources/Xmas.xcstrings (every key `xmas.*`). levels.json and the book's catalogs are never touched.
const fs = require('fs'), path = require('path'), vm = require('vm');
const proto = path.resolve(process.argv[2]), here = path.join(__dirname, '..');
const req = (f) => require(path.join(proto, f));
const L = req('logic.js'), { solve } = req('solve.js'), levels = req('levels.js');
if (levels.length !== 4) throw new Error(`the card has four levels, found ${levels.length}: ${levels.map((l) => l.id)}`);

const out = levels.map((src, i) => {
  const lv = { id: `xmas.${i + 1}`, map: src.map, tier: src.tier, needs: src.needs || [], lamp: src.lamp };
  if (src.mark) lv.mark = true;
  if (src.tree) lv.tree = src.tree;
  const a = solve(L.create(src));
  if (!a) throw new Error(`${src.id}: no solution`);
  if (a.dead) throw new Error(`${src.id}: ${a.dead} dead ends`);
  lv.len = a.moves + a.steps;
  if (src.len && src.len !== lv.len) throw new Error(`${src.id}: len ${src.len}, solved in ${lv.len}`);
  let closed = 0;
  lv.solution = a.path.map((s) => { if (s.shut) closed = 1; return [s.c, s.r, s.shut ? 180 : 0, closed, 0]; });
  return lv;
});
const pack = { version: 2, columnsPerPage: L.N,
  thresholds: { closedMax: 180 - L.FOLD_MIN, popMin: 180 - L.POP_MAX, popMax: 180 - L.POP_MIN, shadeMax: 180 - L.SHADE_MIN }, levels: out };
fs.writeFileSync(path.join(here, 'Packages/FoldCore/Sources/FoldCore/Resources/xmas.json'),
  JSON.stringify(pack, null, 2).replace(/\[\n\s+(-?\d+(?:,\n\s+-?\d+)*)\n\s+\]/g, (_, n) => `[${n.split(/,\s+/).join(', ')}]`) + '\n');

// what the web card's own engine says after every move of the shortest solutions: the boards, where the figure is, where it
// can go and whether that is her — XmasTests replays them in FoldCore
const NONE = new Map();
const replay = levels.map((src, i) => {
  const s = L.create(src), mode = (a) => (a ? 'fold' : 'open');
  const steps = out[i].solution.map(([c, r, a], k, all) => {
    s.char = { c, r };
    if (k && a > all[k - 1][2]) { if (L.crushed(s, s.char, 180)) throw new Error(src.id + ': crushed'); L.stamp(s); }
    const reach = [];
    for (let y = 0; y < s.h; y++) for (let x = 0; x < 2 * L.N; x++) if (L.findPath(s, { c: x, r: y }, mode(a), NONE)) reach.push(`${x},${y}`);
    return { at: `${c},${r}`, angle: a, grid: s.grid.map((row) => row.join('')), reach: reach.join(' '), won: !!L.isWin(s, mode(a)) };
  });
  return { id: `xmas.${i + 1}`, steps };
});
fs.writeFileSync(path.join(here, 'Packages/FoldCore/Tests/FoldCoreTests/Fixtures/xmas-replay.json'), JSON.stringify(replay, null, 1) + '\n');

const LANG = ['zh', 'en', 'ja', 'ko'], CODE = { zh: 'zh-Hans', en: 'en', ja: 'ja', ko: 'ko' };
const ctx = { window: {}, localStorage: { getItem: () => null }, navigator: { languages: ['en'] } };
vm.runInNewContext(fs.readFileSync(path.join(proto, 'i18n.js'), 'utf8'), ctx);
const { strings, levelTexts } = ctx.window.I18N, own = require('./xmas-strings.js');
const cat = {};
const put = (key, vals, comment) => {
  if (vals.some((v) => typeof v !== 'string' || !v)) throw new Error(`${key}: a language is missing`);
  cat[key] = { comment, extractionState: 'manual', localizations: Object.fromEntries(LANG.map((l, i) => [CODE[l], { stringUnit: { state: 'translated', value: vals[i] } }])) };
};
for (const [k, v] of Object.entries(own.ui)) put(`xmas.${k}`, v, 'The Christmas card. tools/xmas-strings.js. ja/ko: TODO-native-check.');
// the web's words, under the app's keys; `web` may join several (the poem's three lines)
for (const [k, web] of Object.entries(own.web)) {
  put(`xmas.${k}`, LANG.map((l) => [].concat(web).map((w) => strings[l][w]).join('\n')), `The Christmas card, from the web card's i18n.js (${[].concat(web).join(', ')}). ja/ko: TODO-native-check.`);
}
levels.forEach((src, i) => ['name', 'line', 'hint'].forEach((part, j) =>
  put(`xmas.${i + 1}.${part}`, LANG.map((l) => levelTexts[l][src.id][j]), `Christmas card level ${i + 1} (${src.id}): ${part}. ja/ko: TODO-native-check.`)));
const sorted = Object.fromEntries(Object.keys(cat).sort().map((k) => [k, cat[k]]));
fs.writeFileSync(path.join(here, 'App/Resources/Xmas.xcstrings'), JSON.stringify({ sourceLanguage: 'en', strings: sorted, version: '1.0' }, null, 2) + '\n');
console.log(`xmas.json: ${levels.map((l, i) => `${l.id} ${out[i].len}`).join(', ')}; Xmas.xcstrings: ${Object.keys(cat).length} keys`);

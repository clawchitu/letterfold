// Cut levels.json after chapter N, and add what export.js does not ship: `chapter`, `reply` / `waits` (vol. 5: she answers your
// steps; how many of them she waits out in the solution), `optional`, `lamp` (ch. 8), (「暗信」 side letters), the declared minimal solution
// length `len` (posture changes + steps, docs/difficulty-postmortem.md §6), and the proto solver's shortest solution
// (tools/gen.js bestPath: fewest postures, then fewest steps) as [c, r, foldAngle, stamped, face] states (face: vol. 2 ch. 6, which page faces the left page; a state that only changes it is a turn; a reply level's
// states go on with her square, [… face, hc, hr]), which the
// FoldCore tests replay and turn into the XCUITest playthrough plan.
// node tools/level-extras.js <fold-proto> <levels.json> <max chapter>
const fs = require('fs');
const path = require('path');
const { chapterOf } = require('./chapters.js');
const [proto, file, max] = process.argv.slice(2);
const LEVELS = require(path.resolve(proto, 'levels.js'));
const GEN = require(path.resolve(proto, 'tools', 'gen.js'));
const pack = JSON.parse(fs.readFileSync(file, 'utf8'));
// fold-proto 0053ff1 reuses the id 'lamp' for 8-1 (3-6 is 'lamp' too). Save slots and strings are keyed by id, so the
// native app ships the later one under its own id. export.js keeps levels.js order, so levels pair up by index.
const NATIVE_IDS = { 'lamp@8': 'leftLamp' };
pack.levels = pack.levels.filter((lv, i) => {
  const src = LEVELS[i];
  if (src.id !== lv.id) throw new Error(`levels.json #${i} is ${lv.id}, levels.js has ${src.id}`);
  const chapter = chapterOf(src, i);
  if (chapter > +max) return false;
  lv.chapter = chapter;
  const nid = NATIVE_IDS[`${src.id}@${src.chapter}`];
  if (nid) lv.id = nid;
  if (src.reply) lv.reply = true;
  if (src.waits != null) lv.waits = src.waits;
  if (src.optional) lv.optional = true;
  if (src.lamp && src.lamp !== 'R') lv.lamp = src.lamp;   // vol. 2 ch. 8 「灯位」: export.js does not ship it
  if (src.thaw) lv.thaw = true;   // vol. 4 ch. 16 「融」: spring, the water never freezes back (export.js does not ship it)
  if (src.trifold) lv.trifold = true;   // vol. 3 ch. 12 「三折」: the third page on the right page's outer edge (export.js does not ship it)
  const B = GEN.prep(src), g = GEN.explore(B), bp = GEN.bestPath(g);
  if (!bp) throw new Error(`${lv.id}: no solution`);
  lv.len = bp.par + bp.steps;
  if (src.len != null && src.len !== lv.len) throw new Error(`${lv.id}: declared len ${src.len}, measured ${lv.len}`);
  // `stamped`: the book has been closed by this state. gen.js's g > 0 meant that until vol. 3 ch. 9, where a roll (the hinge
  // passing 90°) also moves the grid chain on without a press, so the flag is read off the path: a close (or a turn) so far.
  let closed = false;
  // Trifold (ch. 12): face 2 = the third page's own crease (a = its angle), face 3 = the book with the third page folded onto the
  // right page; a press is a close, a turn (face 1) or the third page folding down (face 3).
  lv.solution = bp.path.map((k) => { const s = g.nodes.get(k); closed = closed || s.a >= 155 || s.face === 1 || s.face === 3; return [s.c, s.r, s.a, closed ? 1 : 0, s.face, ...(src.reply ? [s.hc, s.hr] : [])]; });
  return true;
});
if (pack.levels.at(-1).chapter !== +max) throw new Error(`asked for chapters up to ${max}, fold-proto ends at ${pack.levels.at(-1).chapter}`);
const ids = pack.levels.map((l) => l.id);
if (new Set(ids).size !== ids.length) throw new Error('duplicate level ids: ' + ids.filter((x, i) => ids.indexOf(x) !== i));
fs.writeFileSync(file, JSON.stringify(pack, null, 2).replace(/\[\n\s+(-?\d+(?:,\n\s+-?\d+){4,6})\n\s+\]/g, (_, n) => `[${n.split(/,\s+/).join(', ')}]`) + '\n');
console.log(`levels.json: ${pack.levels.length} levels, chapters 1–${pack.levels.at(-1).chapter}`);

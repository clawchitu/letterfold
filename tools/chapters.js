// Which chapter a fold-proto level or string belongs to, so the sync can stop at chapter N (LF_MAX_CHAPTER).
// levels.js carries `chapter` from chapter 6 on; chapters 1–5 are positions there (check.js CHAPTER_START, not exported).
const CHAPTER_START = [0, 5, 13, 19, 25];
const FIRST_DECLARED = 35;
function chapterOf(lv, i) {
  if (lv.chapter != null) return lv.chapter;
  if (i >= FIRST_DECLARED) throw new Error(`levels.js #${i} ${lv.id} has no chapter`);
  return CHAPTER_START.filter((s) => s <= i).length;
}
// Strings that arrive with a chapter: by the number in the key, else by this table (a trailing `.` is a prefix). A new
// chapter's other strings go here; one that is missing comes in with the next sync, too early but harmless.
const FIRST_CHAPTER_OF_VOLUME = { 5: 17 };
const STRING_CHAPTER = {
  17: ['herWaits', 'herCrushed', 'herGlue', 'herMelted', 'herFell', 'herHere', 'herRode', 'herFlew', 'herFlewAway', 'slip.reply.', 'crushed.over', 'crushedGlue.over', 'fell.over', 'melted.over', 'fellOff.over'],
  18: ['herBrake', 'herSwapped', 'slip.ferry.'],
  19: ['kind.s', 'noun.s', 'kind.w', 'noun.w', 'sealed', 'no.together', 'slip.seal.'],
  20: ['kind.v', 'no.flapHerStone', 'no.flapHerCover', 'herOff', 'slip.send.'],
};
function stringChapter(key) {
  const n = /^(?:chHead\.|ch\.|paper\.ch|letter\.)(\d+)(?:\.|$)/.exec(key), v = /^vol\.(\d+)$/.exec(key);
  if (n) return +n[1];
  if (v) return FIRST_CHAPTER_OF_VOLUME[v[1]] || 1;
  for (const [ch, keys] of Object.entries(STRING_CHAPTER)) if (keys.some((k) => (k.endsWith('.') ? key.startsWith(k) : key === k))) return +ch;
  return 1;
}
module.exports = { chapterOf, stringChapter };

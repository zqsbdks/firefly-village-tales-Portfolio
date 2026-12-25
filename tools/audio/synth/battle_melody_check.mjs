// 斗虫曲主旋律两两比较（2026-11-11，主管验收要求）：8 首（不含危急版）的主旋律（声部名以 lead 开头）按时间排成音符序列，
// 取每相邻 4 个音的音程（3 个数）当一个片段，两首之间的重合率 = 共有片段数 ÷ 两首里片段少的那首的片段数；要求两两都低于两成。
// 用法：node tools/audio/synth/battle_melody_check.mjs
import { MUSIC } from './songs_battle.mjs';

const ids = Object.keys(MUSIC).filter((id) => !id.endsWith('_hot'));
const grams = {};
for (const id of ids) {
  const S = MUSIC[id]();
  const notes = S.ev.filter((e) => e.part.startsWith('lead') && e.m != null)
    .map((e) => ({ b: e.b, m: Array.isArray(e.m) ? Math.max(...e.m) : e.m }))
    .sort((a, b) => a.b - b.b || b.m - a.m);
  const seq = [];
  for (const n of notes) if (!seq.length || Math.abs(seq[seq.length - 1].b - n.b) > 1e-6) seq.push(n);
  const set = new Set();
  for (let i = 0; i + 3 < seq.length; i++) set.add([1, 2, 3].map((k) => seq[i + k].m - seq[i + k - 1].m).join(','));
  grams[id] = set;
}
let worst = 0;
const rows = [];
for (let i = 0; i < ids.length; i++) for (let j = i + 1; j < ids.length; j++) {
  const A = grams[ids[i]], B = grams[ids[j]];
  let both = 0;
  for (const g of A) if (B.has(g)) both++;
  const r = both / Math.max(1, Math.min(A.size, B.size));
  worst = Math.max(worst, r);
  rows.push(`${ids[i]} × ${ids[j]}：${(r * 100).toFixed(1)}%（共有 ${both} 个片段）`);
}
console.log(ids.map((id) => `${id} ${grams[id].size} 个片段`).join('；'));
console.log(rows.join('\n'));
console.log(`最高 ${(worst * 100).toFixed(1)}%，${worst < 0.2 ? '两两都低于两成' : '有超过两成的'}`);
process.exit(worst < 0.2 ? 0 : 1);

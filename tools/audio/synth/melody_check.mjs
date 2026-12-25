// 几首曲子的主旋律两两比较（2026-11-11，标准同 battle_melody_check.mjs）：主旋律按时间排成音符序列（声部名以 lead 开头的；
// 没有就取 mel 写的声部里音最多的那条），每相邻 4 个音的 3 个音程当一个片段，两首的重合率 = 共有片段数 ÷ 片段少的那首的片段数。
// 用法：node tools/audio/synth/melody_check.mjs [编号…]（不写就比节日曲重写的 4 首），两两都低于两成退出码 0，否则 1。
import { CATALOG } from './catalog.mjs';

const ids = process.argv.slice(2).length ? process.argv.slice(2) : ['festival', 'fes_harvest', 'fes_joint'];
const grams = {};
for (const id of ids) {
  if (!CATALOG[id] || CATALOG[id].kind === 'sfx' || CATALOG[id].external) { console.error('不是曲子：' + id); process.exit(2); }
  const S = CATALOG[id].make();
  const cnt = {};
  for (const e of S.ev) if (e.chk === true && e.m != null) cnt[e.part] = (cnt[e.part] || 0) + 1;
  const leads = Object.keys(cnt).filter((p) => p.startsWith('lead'));
  const use = leads.length ? leads : Object.entries(cnt).sort((a, b) => b[1] - a[1]).slice(0, 1).map(([p]) => p);
  const notes = S.ev.filter((e) => use.includes(e.part) && e.chk === true && e.m != null)
    .map((e) => ({ b: e.b, m: Array.isArray(e.m) ? Math.max(...e.m) : e.m })).sort((a, b) => a.b - b.b || b.m - a.m);
  const seq = [];
  for (const n of notes) if (!seq.length || Math.abs(seq[seq.length - 1].b - n.b) > 1e-6) seq.push(n);
  const set = new Set();
  for (let i = 0; i + 3 < seq.length; i++) set.add([1, 2, 3].map((k) => seq[i + k].m - seq[i + k - 1].m).join(','));
  grams[id] = set;
}
let worst = 0;
for (let i = 0; i < ids.length; i++) for (let j = i + 1; j < ids.length; j++) {
  const A = grams[ids[i]], B = grams[ids[j]];
  let both = 0;
  for (const g of A) if (B.has(g)) both++;
  const r = both / Math.max(1, Math.min(A.size, B.size));
  worst = Math.max(worst, r);
  console.log(`${ids[i]} × ${ids[j]}：${(r * 100).toFixed(1)}%（共有 ${both} 个片段）`);
}
console.log(`最高 ${(worst * 100).toFixed(1)}%，${worst < 0.2 ? '两两都低于两成' : '有超过两成的'}`);
process.exit(worst < 0.2 ? 0 : 1);

// 全部曲子两两比较像不像（2026-11-11 声音检查）：斗虫曲第一版出过“8 首听着是同一首”（同一个生成函数只换音高），这里把所有音乐都拿来比。
// 比的东西（都从曲谱算，不用听）：
//   旋律句：主旋律（mel 写的声部里音最多的那条）每相邻 6 个音的 5 个音程连同时值比当一个片段，共有片段数 ÷ 片段少的那首的片段数；
//     另记两首主旋律最长的一段相同音程（几个音连着一样，8 个以上就是同一句）；
//   旋律节奏：主旋律每小节的起音位置（十六分音符格）分布，两首分布的重叠（各型占小节比例取小的加起来）；
//   伴奏型：非旋律、非打击的声部，每小节起音位置和音数（乐器不分）分布的重叠；
//   鼓型：打击声部每小节（鼓的种类＋位置）分布的重叠，两首都没鼓记 0；
//   乐器：用到的乐器集合的重合（Jaccard）；速度、拍子、调式（音级分布，不移调比较）。
// 综合分 = 旋律音程 0.3 + 旋律节奏 0.15 + 伴奏型 0.2 + 鼓型 0.1 + 乐器 0.1 + 调式 0.05 + 速度 0.05 + 拍子 0.05。
// 用法：node tools/audio/synth/music_similarity.mjs [--top N] [--json 输出文件]
// 不比的：同一首的危急版（xx 和 xx_hot），本来就是同一首加强；开场动画的标题曲剪辑版 op_title 和 title。
import fs from 'node:fs';
import { CATALOG } from './catalog.mjs';

const args = process.argv.slice(2);
const opt = (k, d) => { const i = args.indexOf(k); return i >= 0 ? args[i + 1] : d; };
const TOP = Number(opt('--top', 40));
const pc = (m) => ((Math.round(m) % 12) + 12) % 12;
const q16 = (x) => Math.round(x * 4);

const feat = {};
for (const [id, item] of Object.entries(CATALOG)) {
  if (item.kind !== 'music' || item.external) continue;  // 外部素材剪的曲子没有曲谱
  const S = item.make();
  const meter = S.meter;
  const evs = S.ev;
  // 主旋律：mel 写的（chk 为真）声部里音最多的
  const melCount = {};
  for (const e of evs) if (e.chk === true && e.m != null) melCount[e.part] = (melCount[e.part] || 0) + 1;
  const lead = Object.entries(melCount).sort((a, b) => b[1] - a[1])[0]?.[0];
  const mel = evs.filter((e) => e.part === lead && e.m != null).map((e) => ({ b: e.b, m: Array.isArray(e.m) ? Math.max(...e.m) : e.m })).sort((a, b) => a.b - b.b);
  const seq = [];
  for (const n of mel) if (!seq.length || Math.abs(seq[seq.length - 1].b - n.b) > 1e-6) seq.push(n);
  const grams = new Set(), ivs = [];
  for (let i = 1; i < seq.length; i++) ivs.push(seq[i].m - seq[i - 1].m);
  const iois = seq.map((n, i) => (i + 1 < seq.length ? seq[i + 1].b - n.b : 1));
  for (let i = 0; i + 5 < seq.length; i++) grams.add([1, 2, 3, 4, 5].map((k) => (seq[i + k].m - seq[i + k - 1].m) + '/' + (iois[i + k - 1] / iois[i] ).toFixed(2)).join(','));
  const barPat = (list) => {
    const bars = new Map();
    for (const e of list) { const bar = Math.floor(e.b / meter + 1e-9); const pos = q16(e.b - bar * meter); if (!bars.has(bar)) bars.set(bar, new Set()); bars.get(bar).add(pos + (e.tag ? ':' + e.tag : '')); }
    const out = new Map();
    for (const s of bars.values()) { const k = meter + '|' + [...s].sort().join(' '); out.set(k, (out.get(k) || 0) + 1 / bars.size); }
    return out;
  };
  const melRhythm = barPat(seq);
  const perc = new Set(Object.entries(S.parts).filter(([, p]) => p.inst === 'perc').map(([n]) => n));
  const accEv = evs.filter((e) => e.m != null && e.part !== lead && !perc.has(e.part) && e.chk !== true);
  const acc = new Map();
  const accParts = [...new Set(accEv.map((e) => e.part))];
  for (const part of accParts) for (const [p, w] of barPat(accEv.filter((e) => e.part === part).map((e) => ({ b: e.b, tag: Array.isArray(e.m) ? e.m.length : 1 })))) acc.set(p, (acc.get(p) || 0) + w / accParts.length);
  const drums = barPat(evs.filter((e) => e.kind).map((e) => ({ b: e.b, tag: e.kind })));
  const inst = new Set(Object.values(S.parts).map((p) => p.inst));
  const hist = new Array(12).fill(0);
  for (const e of evs) if (e.m != null) for (const m of (Array.isArray(e.m) ? e.m : [e.m])) hist[pc(m)] += e.d || 0.25;
  const leadInst = lead ? S.parts[lead]?.inst : '';
  feat[id] = { id, bpm: S.bpm, meter, grams, ivs, melRhythm, acc, drums, inst, hist, lead: lead + '(' + leadInst + ')', notes: seq.length, sections: S.sections.map((s) => s.label + s.bars).join('＋') };
}

const overlap = (A, B) => { if (!A.size || !B.size) return 0; let n = 0; for (const x of A) if (B.has(x)) n++; return n / Math.min(A.size, B.size); };
const inter = (A, B) => { let n = 0; for (const [k, w] of A) if (B.has(k)) n += Math.min(w, B.get(k)); return n; };
const lcs = (a, b) => { let best = 0; const prev = new Array(b.length + 1).fill(0); for (let i = 1; i <= a.length; i++) { let d = 0; for (let j = 1; j <= b.length; j++) { const t = prev[j]; prev[j] = a[i - 1] === b[j - 1] ? d + 1 : 0; if (prev[j] > best) best = prev[j]; d = t; } } return best; };
const jac = (A, B) => { let n = 0; for (const x of A) if (B.has(x)) n++; const u = A.size + B.size - n; return u ? n / u : 0; };
const cos = (a, b) => { let s = 0, x = 0, y = 0; for (let i = 0; i < 12; i++) { s += a[i] * b[i]; x += a[i] ** 2; y += b[i] ** 2; } return s / Math.sqrt(x * y + 1e-12); };

const ids = Object.keys(feat).sort();
const rows = [];
for (let i = 0; i < ids.length; i++) for (let j = i + 1; j < ids.length; j++) {
  const a = feat[ids[i]], b = feat[ids[j]];
  if (a.id + '_hot' === b.id || b.id + '_hot' === a.id) continue;
  if (/^(op_title|op_village|op_village_night|title)$/.test(a.id) && /^(op_title|op_village|op_village_night|title)$/.test(b.id)) continue;  // 开场动画用的标题曲剪辑版（2026-11-12）
  const r = {
    a: a.id, b: b.id,
    mel: overlap(a.grams, b.grams), run: lcs(a.ivs, b.ivs) + 1, rhy: inter(a.melRhythm, b.melRhythm), acc: inter(a.acc, b.acc), drum: a.drums.size && b.drums.size ? inter(a.drums, b.drums) : 0,
    inst: jac(a.inst, b.inst), key: cos(a.hist, b.hist), tempo: Math.max(0, 1 - Math.abs(a.bpm - b.bpm) / 40), meter: a.meter === b.meter ? 1 : 0,
  };
  r.score = 0.3 * r.mel + 0.15 * r.rhy + 0.2 * r.acc + 0.1 * r.drum + 0.1 * r.inst + 0.05 * r.key + 0.05 * r.tempo + 0.05 * r.meter;
  rows.push(r);
}
rows.sort((x, y) => y.score - x.score);
const pct = (x) => Math.round(x * 100) + '%';
console.log('曲子 ' + ids.length + ' 首，比较 ' + rows.length + ' 对。');
console.log('| 曲 A | 曲 B | 综合 | 旋律句 | 最长同句（音） | 旋律节奏 | 伴奏型 | 鼓型 | 乐器 | 调式 | 速度 A/B | 拍子 A/B |');
console.log('| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |');
for (const r of rows.slice(0, TOP)) console.log(`| ${r.a} | ${r.b} | ${pct(r.score)} | ${pct(r.mel)} | ${r.run} | ${pct(r.rhy)} | ${pct(r.acc)} | ${pct(r.drum)} | ${pct(r.inst)} | ${pct(r.key)} | ${feat[r.a].bpm}/${feat[r.b].bpm} | ${feat[r.a].meter}/${feat[r.b].meter} |`);
const melHigh = rows.filter((r) => r.mel >= 0.15 || r.run >= 8).sort((x, y) => y.run - x.run);
console.log('\n旋律句重合一成半以上、或有 8 个音以上连着相同的：' + (melHigh.length ? melHigh.map((r) => `${r.a}×${r.b} ${pct(r.mel)}/${r.run}音`).join('；') : '没有'));
const out = opt('--json', null);
if (out) fs.writeFileSync(out, JSON.stringify({ feat: Object.fromEntries(Object.entries(feat).map(([k, f]) => [k, { bpm: f.bpm, meter: f.meter, lead: f.lead, notes: f.notes, sections: f.sections, inst: [...f.inst] }])), rows }, null, 1));

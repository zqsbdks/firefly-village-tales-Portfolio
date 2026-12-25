// 外部素材（免费商用，2026-11-12 起）：不是代码合成的声音，从 tools/audio/external/<来源>/ 里读转好的 WAV（32 kHz 单声道 16 位），
// 去掉尾巴上的静音、按响度对到同类音效那一档，再走和合成音效同一条打包流程（catalog.mjs 把这里的项并进 SFX）。
// 每加一批外部素材：①原件和转好的 WAV、许可证原文或来源说明放进 tools/audio/external/<来源>/（目录里放空的 .gdignore，不让 Godot 去导入）；
// ②在下面登记；③写进 docs/systems/音效来源登记表.md（文件、来源网址、许可证）。转换命令见登记表。
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { zeros, scale, peak, db, dcblock, lufs, lp, limit, rng, hash, panGains } from './dsp.mjs';
import { PLAN, AMB_PLAN } from './external_plan.mjs';

const DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../external');
const SR = 32000;

function readWav(file) {
  const b = fs.readFileSync(file);
  if (b.readUInt16LE(22) !== 1 || b.readUInt32LE(24) !== SR || b.readUInt16LE(34) !== 16) throw new Error('外部素材要先转成 32 kHz 单声道 16 位：' + file);
  let o = 12;
  while (o < b.length) { const t = b.toString('ascii', o, o + 4), sz = b.readUInt32LE(o + 4); if (t === 'data') { o += 8; break; } o += 8 + sz; }
  const n = Math.floor((b.length - o) / 2), x = zeros(n);
  for (let i = 0; i < n; i++) x[i] = b.readInt16LE(o + i * 2) / 32768;
  return x;
}
// 变速（同时变音高）重采样：rate 大于 1 更短更尖。线性插值，对这些短促的单步声够用。
function resample(x, rate) {
  if (Math.abs(rate - 1) < 1e-6) return x;
  const n = Math.floor((x.length - 1) / rate), y = zeros(n);
  for (let i = 0; i < n; i++) { const p = i * rate, k = Math.floor(p), f = p - k; y[i] = x[k] * (1 - f) + x[k + 1] * f; }
  return y;
}
// 尾巴上低于峰值 -42 dB 的部分去掉（长尾巴会占着播放器），最后 12 毫秒淡出
function trimTail(x) {
  const w = 160, p = peak(x), th = p * Math.pow(10, -42 / 20);
  let end = x.length;
  while (end > w && (() => { let m = 0; for (let i = end - w; i < end; i++) m = Math.max(m, Math.abs(x[i])); return m < th; })()) end -= w;
  end = Math.min(x.length, end + w);
  const y = x.slice(0, end), fn = Math.min(end, Math.round(0.012 * SR));
  for (let i = 0; i < fn; i++) y[end - 1 - i] *= i / fn;
  return y;
}
// 和 loudness_check.mjs 同样的算法：0.4 秒窗最响的一段的响度（短于 0.4 秒就整段）
function momentary(x) {
  const w = Math.round(0.4 * SR), hop = Math.round(0.05 * SR);
  if (x.length <= w) return lufs([x]);
  let best = -99;
  for (let s = 0; s + w <= x.length; s += hop) best = Math.max(best, lufs([x.subarray(s, s + w)]));
  return best;
}
// 来源记号后面可以带 @起-止（秒）：只取那一段（比如 fs:文件@1.4-2.1）
const parseTok = (t) => { const i = t.indexOf('@'); if (i < 0) return [t, undefined]; const [a, b] = t.slice(i + 1).split('-').map(Number); return [t.slice(0, i), [a, b]]; };
// src 相对 tools/audio/external/；target 是要对到的 0.4 秒最响响度（LUFS），峰值再不超过 -1.5 dBFS；rate 变速
const ext = (src, target, rate = 1, o = {}) => () => {
  let x = readWav(path.join(DIR, src));
  if (o.slice) x = x.slice(Math.round(o.slice[0] * SR), Math.round(o.slice[1] * SR));
  if (o.loop) {  // 无缝循环：最后 o.loop 秒和开头等功率交叉淡化
    const X = Math.round(o.loop * SR), n = x.length - X, y = x.slice(0, n);
    if (o.lp) lp(x, o.lp);
    for (let i = 0; i < n; i++) y[i] = x[i];
    for (let i = 0; i < X; i++) { const u = i / X; y[i] = x[i] * Math.sin(0.5 * Math.PI * u) + x[n + i] * Math.cos(0.5 * Math.PI * u); }
    x = y;
  } else x = resample(trimTail(x), rate);
  if (o.lp && !o.loop) lp(x, o.lp);
  dcblock(x, 20);
  x = trimTail(x);
  { const fi = Math.round(0.003 * SR); for (let i = 0; i < fi && i < x.length; i++) x[i] *= i / fi; }
  // mix：再叠几段别的录音 [来源, 起始秒, 增益 dB]（先各自去尾、再按起始秒摆上去）
  if (o.mix) for (const [tk, at, g] of o.mix) {
    const y = trimTail(readWav(path.join(DIR, resolveSrc(tk)))), off = Math.round(at * SR), need = off + y.length;
    if (need > x.length) { const nx = zeros(need); nx.set(x); x = nx; }
    for (let i = 0; i < y.length; i++) x[off + i] += y[i] * db(g);
  }
  // 先按响度调到目标，峰值超过 -1.5 dBFS 的地方用限幅器压住（响度不够就让限幅器多顶一点，不再用整体降音量去迁就峰值）
  scale(x, db(target - momentary(x) + (o.gainDb || 0)));
  if (peak(x) > db(-1.5)) limit(x, Float32Array.from(x), -1.5, 0.002, 0.06);
  return x;
};

// 拼合：combos 的每一个是一个变体，由几层录音按起始秒、增益、变速摆在一起 [来源（可带 @起-止）, 起始秒, 增益 dB, 变速]（吃东西的“咔咔咔”三下、“咕咚咕咚咕咚”三口，2026-11-13）
const comboMake = (layers, target, o) => () => {
  let x = zeros(0);
  for (const [tk, at, g = 0, rate = 1] of layers) {
    const [t, sl] = parseTok(tk);
    let y = readWav(path.join(DIR, resolveSrc(t)));
    if (sl) y = y.slice(Math.round(sl[0] * SR), Math.round(sl[1] * SR));
    y = resample(trimTail(y), rate);
    { const fi = Math.round(0.003 * SR); for (let i = 0; i < fi && i < y.length; i++) y[i] *= i / fi; }
    const off = Math.round(at * SR), need = off + y.length;
    if (need > x.length) { const nx = zeros(need); nx.set(x); x = nx; }
    for (let i = 0; i < y.length; i++) x[off + i] += y[i] * db(g);
  }
  if (o.lp) lp(x, o.lp);
  dcblock(x, 20);
  x = trimTail(x);
  scale(x, db(target - momentary(x) + (o.gainDb || 0)));
  if (peak(x) > db(-1.5)) limit(x, Float32Array.from(x), -1.5, 0.002, 0.06);
  return x;
};

export const SFX_EXT = {};
const reg = (id, src, target, rate = 1) => { SFX_EXT[id] = ext(src, target, rate); };

// ---------- Kenney「Impact Sounds」(CC0) ----------
// 锄地：footstep_snow_000～004（用户试听叫“松土颗粒”，2026-11-12 定）。按峰值 -5 dB，再用 catalog.mjs 的 VOL_DB 拉齐响度。
const peakNorm = (src, pk) => () => { const x = trimTail(readWav(path.join(DIR, src))); const p = peak(x); return p > 0 ? scale(x, db(pk) / p) : x; };
for (let k = 0; k < 5; k++) SFX_EXT[`till_${k}`] = peakNorm(`kenney_impact/footstep_snow_00${k}.wav`, -5);
// 砍树：impactWood_heavy_000～004；敲石头、挖矿：impactMining_000～004（“干活和物件”档 -24）
for (let k = 0; k < 5; k++) { reg(`chop_${k}`, `kenney_impact/impactWood_heavy_00${k}.wav`, -23); reg(`rock_hit_${k}`, `kenney_impact/impactMining_00${k}.wav`, -23); }

// ---------- 走路按地面（脚步档 -34）：左右脚各一组，轮着挑，每一步在 audio_manager.gd 里再随机一点音高 ----------
// 编号 stp_<地面>_<l|r>_<序号>（不超过 16 个字）
const FOOT = -34;
const kn = (surface, name, L, R) => { L.forEach((k, i) => reg(`stp_${surface}_l_${i}`, `kenney_impact/footstep_${name}_00${k}.wav`, FOOT)); R.forEach((k, i) => reg(`stp_${surface}_r_${i}`, `kenney_impact/footstep_${name}_00${k}.wav`, FOOT)); };
kn('grass', 'grass', [0, 2, 4], [1, 3]);          // 草地
kn('concrete', 'concrete', [0, 2, 4], [1, 3]);    // 石板路、镇上铺砖
kn('wood', 'wood', [0, 2, 4], [1, 3]);            // 室内木地板
kn('carpet', 'carpet', [0, 2, 4], [1, 3]);        // 地毯、竹席
// 沙地、石头地：Fantozzi 本来就分左右脚
for (const [surface, name] of [['sand', 'Sand'], ['stone', 'Stone']]) for (const lr of ['L', 'R']) for (let k = 1; k <= 3; k++) reg(`stp_${surface}_${lr.toLowerCase()}_${k - 1}`, `oga_fantozzi/Fantozzi-${name}${lr}${k}.wav`, FOOT);
// 雪地：Corsica 的雪盖碎石路，6 个分左右
['02', '06', '13'].forEach((k, i) => reg(`stp_snow_l_${i}`, `oga_corsica/Corsica_S-Walking_on_snow_covered_gravel_${k}.wav`, FOOT));
['04', '09', '16'].forEach((k, i) => reg(`stp_snow_r_${i}`, `oga_corsica/Corsica_S-Walking_on_snow_covered_gravel_${k}.wav`, FOOT));
// kdd：碎石、落叶、泥地各只有一两个单步，右脚的用变速（音高差一点）做出来
reg('stp_gravel_l_0', 'oga_kdd/gravel.wav', FOOT); reg('stp_gravel_l_1', 'oga_kdd/gravel.wav', FOOT, 1.08);
reg('stp_gravel_r_0', 'oga_kdd/gravel.wav', FOOT, 0.93); reg('stp_gravel_r_1', 'oga_kdd/gravel.wav', FOOT, 0.86);
reg('stp_leaves_l_0', 'oga_kdd/leaves01.wav', FOOT); reg('stp_leaves_l_1', 'oga_kdd/leaves01.wav', FOOT, 1.08);
reg('stp_leaves_r_0', 'oga_kdd/leaves02.wav', FOOT); reg('stp_leaves_r_1', 'oga_kdd/leaves02.wav', FOOT, 0.92);
reg('stp_mud_l_0', 'oga_kdd/mud02.wav', FOOT); reg('stp_mud_l_1', 'oga_kdd/mud02.wav', FOOT, 1.1);
reg('stp_mud_r_0', 'oga_kdd/mud02.wav', FOOT, 0.93); reg('stp_mud_r_1', 'oga_kdd/mud02.wav', FOOT, 0.85);

// ---------- ACE-Step 1.5 本地生成的四季白天曲（2026-11-12，用户定换新版）----------
// 整曲（120 秒、48 kHz）不进仓库，在 F:\AI-Tools\ace_out\seasons\<季>\；循环点在 tools/audio/external/ace_seasons/loops.json（find_loops.mjs 找的）。
// 源文件不在的机器上这几项做不了：build.mjs 全部重做时跳过它们、保留已有的 .res 和清单（available() 为假）。
import { SRC_DIR, SEASONS, loadSeason } from '../external/ace_seasons/find_loops.mjs';
const LOOPS = JSON.parse(fs.readFileSync(path.join(DIR, 'ace_seasons/loops.json'), 'utf8'));
// 从 s 到 e 一圈；e 之后 xfade 秒和 s 之后 xfade 秒等功率交叉淡化（和环境声的 loopify 同一个做法），响度对到剪辑目标，峰值限到 -1 dBFS
function seasonLoop(name) {
  const p = LOOPS[name], X = Math.round(LOOPS.xfade * SR), i0 = Math.round(p.s * SR), n = Math.round((p.e - p.s) * SR);
  const [L0, R0] = loadSeason(name), L = zeros(n), R = zeros(n);
  for (const [src, dst] of [[L0, L], [R0, R]]) {
    for (let i = 0; i < n; i++) dst[i] = src[i0 + i];
    for (let i = 0; i < X; i++) { const u = i / X, a = Math.sin(0.5 * Math.PI * u), b = Math.cos(0.5 * Math.PI * u); dst[i] = src[i0 + i] * a + src[i0 + n + i] * b; }
  }
  const g = db(LOOPS.lufs - lufs([L, R]));
  scale(L, g); scale(R, g);
  limit(L, R, -1);
  return { L, R };
}
export const MUSIC_EXT = {};
for (const name of Object.keys(SEASONS)) {
  const id = LOOPS[name].id;
  MUSIC_EXT[id] = { make: () => seasonLoop(name), loop: true, external: true, available: () => fs.existsSync(path.join(SRC_DIR, name)) };
}

// ---------- 全部音效检查（2026-11-12，用户定）：真实录音换掉代码合成听着假的，清单见 external_plan.mjs ----------
// 来源记号 → 相对 tools/audio/external/ 的转好的 WAV 路径
export function resolveSrc(token) {
  token = parseTok(token)[0];
  const i = token.indexOf(':'), kind = token.slice(0, i), rest = token.slice(i + 1);
  if (kind === 'fs') return `freesound/${rest}.wav`;
  if (kind === 'kri') return `kenney_rpg_audio/${rest}.wav`;
  if (kind === 'kim') return `kenney_impact/${rest}.wav`;
  if (kind === 'kui') return `kenney_interface/${rest}.wav`;
  const slug = rest.slice(0, rest.indexOf('/'));
  return `oga_${slug}/${path.basename(rest)}.wav`;
}
export const REPLACED = new Set();
for (const [id, srcs, target, o = {}] of PLAN) {
  REPLACED.add(id);
  if (o.combos) { o.combos.forEach((layers, k) => { SFX_EXT[`${id}_${k}`] = comboMake(layers, target, o); }); continue; }
  const items = o.rates ? o.rates.map((r) => [srcs[0], r, o.slice]) : o.slices ? o.slices.map((sl) => [srcs[0], 1, sl]) : srcs.map((t) => { const [tk, sl] = parseTok(t); return [tk, o.rate ?? 1, sl ?? o.slice]; });
  items.forEach(([t, rate, slice], k) => { SFX_EXT[items.length === 1 ? id : `${id}_${k}`] = ext(resolveSrc(t), target, rate, { ...o, slice }); });
}

// ---------- 环境声：真实录音剪成无缝循环（AMB_PLAN）----------
// 大文件不进仓库：原件在 F:/AI-Tools/sfx_lib/oga_new/，转好的 32 kHz 立体声在 oga_new/32k/（import_plan.mjs 做）；源不在的机器上跳过、保留已有的 .res。
export const OGA_NEW = 'F:/AI-Tools/sfx_lib/oga_new';
export const ambSrcPath = (token) => token.startsWith('fs:') ? `${OGA_NEW}/32k/fs__${token.slice(3)}.wav` : `${OGA_NEW}/32k/${token.slice(4).split('/').join('__')}.wav`;
function readStereo(file) {
  const b = fs.readFileSync(file), nch = b.readUInt16LE(22);
  let o = 12;
  while (o < b.length) { const t = b.toString('ascii', o, o + 4), sz = b.readUInt32LE(o + 4); if (t === 'data') { o += 8; break; } o += 8 + sz; }
  const n = Math.floor((b.length - o) / (2 * nch)), L = zeros(n), R = zeros(n);
  for (let i = 0; i < n; i++) { L[i] = b.readInt16LE(o + i * nch * 2) / 32768; R[i] = nch > 1 ? b.readInt16LE(o + (i * nch + 1) * 2) / 32768 : L[i]; }
  return { L, R };
}
// 在 [from,to] 秒里找 len 秒的一段，使每秒响度（RMS）的起伏最小（最平稳、没有突然的鸟叫、车声）
function pickAuto(L, from, to, len, xfade) {
  const sec = SR, rms = [];
  for (let s = 0; (s + 1) * sec <= L.length; s++) { let e = 0; for (let i = s * sec; i < (s + 1) * sec; i++) e += L[i] * L[i]; rms.push(Math.sqrt(e / sec) + 1e-6); }
  let best = from, bestV = 1e9;
  const last = Math.min(to, Math.floor(L.length / SR) - Math.ceil(len + xfade) - 1);
  for (let st = Math.floor(from); st <= last; st++) {
    const w = rms.slice(st, st + Math.ceil(len)).map(Math.log);
    const m = w.reduce((a, b) => a + b, 0) / w.length, v = w.reduce((a, b) => a + (b - m) ** 2, 0) / w.length;
    if (v < bestV) { bestV = v; best = st; }
  }
  return best;
}
// 取一段 [start, start+len)，e 之后 xfade 秒和开头等功率交叉淡化，成无缝循环
function loopSeg(src, start, len, xfade) {
  const X = Math.round(xfade * SR), i0 = Math.round(start * SR);
  let n = Math.round(len * SR);
  if (i0 + n + X > src.L.length) n = src.L.length - i0 - X;
  const L = zeros(n), R = zeros(n);
  for (const [s, d] of [[src.L, L], [src.R, R]]) {
    for (let i = 0; i < n; i++) d[i] = s[i0 + i];
    for (let i = 0; i < X; i++) { const u = i / X; d[i] = s[i0 + i] * Math.sin(0.5 * Math.PI * u) + s[i0 + n + i] * Math.cos(0.5 * Math.PI * u); }
  }
  return { L, R };
}
function makeLoop(o) {
  const src = readStereo(ambSrcPath(o.src));
  if (o.lp) { lp(src.L, o.lp); lp(src.R, o.lp); }  // 低通先滤整段再剪，不然滤波器从零状态起、接缝处会有一下突变
  const len = o.len ?? (src.L.length / SR - (o.xfade ?? 2));
  const start = o.auto ? pickAuto(src.L, o.auto[0], o.auto[1], len, o.xfade ?? 2) : (o.start ?? 0);
  return loopSeg(src, start, len, o.xfade ?? 2);
}
function makeCompose(id, o) {
  const r = rng(hash(id)), n = Math.round(o.len * SR), L = zeros(n), R = zeros(n);
  const srcs = o.srcs.map((t) => { const s = readStereo(ambSrcPath(t)); const m = zeros(s.L.length); for (let i = 0; i < m.length; i++) m[i] = (s.L[i] + s.R[i]) * 0.5; const tm = trimTail(m); if (o.lp) lp(tm, o.lp); const fi = Math.round(0.004 * SR); for (let i = 0; i < fi && i < tm.length; i++) tm[i] *= i / fi; return tm; });
  for (let k = 0; k < o.count; k++) {
    const s = srcs[Math.floor(r() * srcs.length)], t = Math.floor(r() * n), g = 0.4 + 0.6 * r(), [a, b] = panGains(r() * 1.6 - 0.8);
    for (let i = 0; i < s.length; i++) { const j = (t + i) % n; L[j] += s[i] * g * a; R[j] += s[i] * g * b; }
  }
  if (o.bed) { const bed = makeLoop(o.bed), bg = db(o.bed.gainDb ?? -6); for (let i = 0; i < Math.min(n, bed.L.length); i++) { L[i] += bed.L[i] * bg; R[i] += bed.R[i] * bg; } }
  return { L, R };
}
export const AMB_EXT = {};
for (const [id, kind, o] of AMB_PLAN) {
  const srcs = kind === 'loop' ? [o.src] : [...o.srcs, ...(o.bed ? [o.bed.src] : [])];
  AMB_EXT[id] = {
    make: () => { const seg = kind === 'loop' ? makeLoop(o) : makeCompose(id, o); const g = db(o.target - lufs([seg.L, seg.R])); scale(seg.L, g); scale(seg.R, g); limit(seg.L, seg.R, -3); return seg; },
    loop: true, external: true, available: () => srcs.every((t) => fs.existsSync(ambSrcPath(t))),
  };
}

// ---------- 斗虫曲换成 ACE-Step 本地生成的新版（第三版 battle_v3，2026-11-12 用户定）----------
// 每首 30 秒整首高潮的整曲在 F:/AI-Tools/ace_out/battle_v3/<编号>/，激战版在 <编号>_hot/；循环点在 tools/audio/external/ace_battle/loops.json
// （find_loops.mjs 在小节线上找的，e 之后 xfade 秒和 s 之后 xfade 秒等功率交叉淡化）。响度按档：普通斗虫曲 -17.5、激战版 -16.5、斗虫大会会场（节日曲）-18.5。
// 源文件不在的机器上这几项做不了：build.mjs 全部重做时跳过、保留已有的 .res 和清单。
import { wavOf, load as loadBattle } from '../external/ace_battle/find_loops.mjs';
const BL_FILE = path.join(DIR, 'ace_battle/loops.json');
if (fs.existsSync(BL_FILE)) {
  const BL = JSON.parse(fs.readFileSync(BL_FILE, 'utf8'));
  for (const id of Object.keys(BL).filter((k) => typeof BL[k] === 'object')) {
    const p = BL[id];
    MUSIC_EXT[id] = {
      make: () => {
        const X = Math.round((p.xfade ?? BL.xfade) * SR), i0 = Math.round(p.s * SR), n = Math.round((p.e - p.s) * SR), [L0, R0] = loadBattle(id), L = zeros(n), R = zeros(n);
        for (const [src, dst] of [[L0, L], [R0, R]]) {
          for (let i = 0; i < n; i++) dst[i] = src[i0 + i];
          for (let i = 0; i < X; i++) { const u = i / X; dst[i] = src[i0 + i] * Math.sin(0.5 * Math.PI * u) + src[i0 + n + i] * Math.cos(0.5 * Math.PI * u); }
        }
        const target = id.endsWith('_hot') ? -16.5 : id === 'fes_bugcup' ? -18.5 : -17.5, g = db(target - lufs([L, R]));
        scale(L, g); scale(R, g); limit(L, R, -1);
        return { L, R };
      },
      loop: true, external: true, available: () => { try { return fs.existsSync(wavOf(id)); } catch { return false; } },
    };
  }
}

// 四季白天曲找循环点（2026-11-12，ACE-Step 本地生成的 120 秒整曲 → 能无缝循环的一段）。
// 做法：①48 kHz 浮点立体声重采样到 32 kHz；②算每帧的对数频带特征和“出现新声音”的强度，用梳状滤波器找速度和拍子的相位；
// ③在拍子格子上找一对点 s、e（相隔整数小节，30～66 秒）：s 后面一段和 e 后面一段的频带特征、低频波形越像越好
// （循环时从 e 接回 s，e 之后的几秒和 s 之后的几秒要差不多，再用等功率交叉淡化接起来）；④微调 e（±25 毫秒）让低频波形对齐。
// 用法：node find_loops.mjs [季…]   结果打印出来，同时写进 loops.json（build 时 external.mjs 按它剪）。
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
export const SRC_DIR = 'F:/AI-Tools/ace_out/seasons';
export const SEASONS = { 春: { id: 'spring_a', bpm: 96 }, 夏: { id: 'summer_a', bpm: 104 }, 秋: { id: 'autumn_a', bpm: 88 }, 冬: { id: 'winter_a', bpm: 72 } };
export const SR = 32000;

export function readWavFloat(file) {
  const b = fs.readFileSync(file);
  const fmt = b.readUInt16LE(20), nch = b.readUInt16LE(22), rate = b.readUInt32LE(24), bits = b.readUInt16LE(34);
  let o = 12;
  while (o < b.length) { const t = b.toString('ascii', o, o + 4), sz = b.readUInt32LE(o + 4); if (t === 'data') { o += 8; break; } o += 8 + sz; }
  const bytes = bits / 8, n = Math.floor((b.length - o) / (bytes * nch));
  const ch = Array.from({ length: nch }, () => new Float32Array(n));
  for (let i = 0; i < n; i++) for (let c = 0; c < nch; c++) {
    const p = o + (i * nch + c) * bytes;
    ch[c][i] = fmt === 3 ? b.readFloatLE(p) : bits === 16 ? b.readInt16LE(p) / 32768 : b.readIntLE(p, 3) / 8388608;
  }
  return { ch, rate };
}
// 加窗 sinc 重采样（48k → 32k）：截止 15 kHz，每边 24 个点
export function resample(x, from, to) {
  const ratio = from / to, n = Math.floor(x.length / ratio), y = new Float32Array(n), hw = 24, fc = Math.min(0.5, 0.5 * to / from) * 0.94;
  for (let i = 0; i < n; i++) {
    const p = i * ratio, k0 = Math.floor(p);
    let s = 0;
    for (let k = k0 - hw + 1; k <= k0 + hw; k++) {
      if (k < 0 || k >= x.length) continue;
      const d = k - p, w = 0.5 + 0.5 * Math.cos(Math.PI * d / hw), a = 2 * Math.PI * fc * d;
      s += x[k] * w * (Math.abs(d) < 1e-9 ? 2 * fc : Math.sin(a) / (Math.PI * d));
    }
    y[i] = s;
  }
  return y;
}
export function loadSeason(name) {
  const dir = path.join(SRC_DIR, name), f = fs.readdirSync(dir).find((x) => x.endsWith('.wav'));
  const { ch, rate } = readWavFloat(path.join(dir, f));
  return ch.map((c) => resample(c, rate, SR));
}

function fft(re, im) {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) { let bit = n >> 1; for (; j & bit; bit >>= 1) j ^= bit; j ^= bit; if (i < j) { [re[i], re[j]] = [re[j], re[i]]; [im[i], im[j]] = [im[j], im[i]]; } }
  for (let len = 2; len <= n; len <<= 1) {
    const ang = -2 * Math.PI / len, wr = Math.cos(ang), wi = Math.sin(ang);
    for (let i = 0; i < n; i += len) { let cr = 1, ci = 0; for (let j = 0; j < len / 2; j++) {
      const ur = re[i + j], ui = im[i + j], vr = re[i + j + len / 2] * cr - im[i + j + len / 2] * ci, vi = re[i + j + len / 2] * ci + im[i + j + len / 2] * cr;
      re[i + j] = ur + vr; im[i + j] = ui + vi; re[i + j + len / 2] = ur - vr; im[i + j + len / 2] = ui - vi;
      const t = cr * wr - ci * wi; ci = cr * wi + ci * wr; cr = t; } }
  }
}
const HOP = 512, NFFT = 2048, NB = 28;
// 每帧的对数频带（NB 个，约 60 Hz～10 kHz 按对数分）
export function features(mono) {
  const nf = Math.floor((mono.length - NFFT) / HOP), feat = [], re = new Float64Array(NFFT), im = new Float64Array(NFFT);
  const edges = Array.from({ length: NB + 1 }, (_, i) => 60 * Math.pow(10000 / 60, i / NB));
  const win = new Float64Array(NFFT).map((_, i) => 0.5 - 0.5 * Math.cos(2 * Math.PI * i / NFFT));
  for (let f = 0; f < nf; f++) {
    for (let i = 0; i < NFFT; i++) { re[i] = mono[f * HOP + i] * win[i]; im[i] = 0; }
    fft(re, im);
    const v = new Float32Array(NB);
    for (let b = 0; b < NB; b++) {
      let s = 0; const k0 = Math.max(1, Math.floor(edges[b] * NFFT / SR)), k1 = Math.max(k0 + 1, Math.floor(edges[b + 1] * NFFT / SR));
      for (let k = k0; k < k1; k++) s += re[k] ** 2 + im[k] ** 2;
      v[b] = Math.log(1e-7 + s / (k1 - k0));
    }
    feat.push(v);
  }
  return feat;
}
const FPS = SR / HOP;

// 速度：梳状滤波器，在 70～150 拍/分里按 0.1 拍的步长找，相位同时找
export function tempo(onset, hint) {
  let best = { score: -1 };
  for (let bpm = Math.max(60, hint * 0.75); bpm <= hint * 1.25; bpm += 0.1) {
    const T = 60 / bpm * FPS, ph = [];
    for (let p = 0; p < T; p += 0.5) {
      let s = 0, k = 0;
      for (let t = p; t < onset.length - 1; t += T, k++) { const i = Math.floor(t), f = t - i; s += onset[i] * (1 - f) + onset[i + 1] * f; }
      ph.push([s / k, p]);
    }
    const [sc, p] = ph.reduce((a, b) => (b[0] > a[0] ? b : a));
    if (sc > best.score) best = { score: sc, bpm, phase: p / FPS, T: 60 / bpm };
  }
  return best;
}

export function analyze(name) {
  const { bpm: hint } = SEASONS[name];
  const [L, R] = loadSeason(name), mono = L.map((v, i) => (v + R[i]) * 0.5);
  const feat = features(mono);
  const onset = feat.map((v, i) => (i ? v.reduce((s, x, b) => s + Math.max(0, x - feat[i - 1][b]), 0) : 0));
  // 速度分前后两半各算一次，看有没有漂
  const tm = tempo(onset, hint), t1 = tempo(onset.slice(0, onset.length >> 1), tm.bpm), t2 = tempo(onset.slice(onset.length >> 1), tm.bpm);
  return { name, L, R, mono, feat, onset, tm, drift: [t1.bpm, t2.bpm] };
}

// 低频波形（<300 Hz 一阶低通两次）
function lowpass(x, fc) { const a = Math.exp(-2 * Math.PI * fc / SR), y = new Float32Array(x.length); let s = 0, s2 = 0; for (let i = 0; i < x.length; i++) { s = (1 - a) * x[i] + a * s; s2 = (1 - a) * s + a * s2; y[i] = s2; } return y; }

export function findLoop(A, opt = {}) {
  const { tm, feat, mono } = A, T = tm.T, bar = 4 * T, X = opt.xfade ?? 2.5, W = Math.round(opt.window ?? 3.2 * FPS);
  const lo = lowpass(mono, 300);
  // 每帧特征去掉全曲均值，帧对帧算余弦相似度
  const mean = new Float32Array(NB); for (const v of feat) for (let b = 0; b < NB; b++) mean[b] += v[b] / feat.length;
  const nf = feat.map((v) => { const u = v.map((x, b) => x - mean[b]); const n = Math.hypot(...u) + 1e-9; return u.map((x) => x / n); });
  const sim = (f0, f1, n) => { let s = 0; for (let i = 0; i < n; i++) { const a = nf[f0 + i], b = nf[f1 + i]; let d = 0; for (let k = 0; k < NB; k++) d += a[k] * b[k]; s += d; } return s / n; };
  const total = mono.length / SR, cands = [];
  const bars = opt.bars ?? [];
  for (let s = tm.phase + 8 * bar; s < total - 30; s += T) {                  // s 在拍子格子上，跳过前 8 小节的引入
    for (const nb of bars) {
      const e = s + nb * bar;
      if (e + X + 6 > total - 8) continue;                                 // 结尾留 8 秒不用（多半是收尾）
      const f0 = Math.round(s * FPS), f1 = Math.round(e * FPS);
      if (f1 + W >= feat.length) continue;
      const sc = sim(f0, f1, W);
      cands.push({ s, e, nb, sc });
    }
  }
  cands.sort((a, b) => b.sc - a.sc);
  const out = [];
  for (const c of cands.slice(0, 40)) {
    // 微调 e（±25 毫秒）让 X 秒内的低频波形对齐
    const n = Math.round(X * SR), i0 = Math.round(c.s * SR);
    let bestD = 0, bestC = -2;
    for (let d = -Math.round(0.025 * SR); d <= Math.round(0.025 * SR); d++) {
      const j0 = Math.round(c.e * SR) + d; let ab = 0, aa = 0, bb = 0;
      for (let i = 0; i < n; i += 4) { const a = lo[i0 + i], b = lo[j0 + i]; ab += a * b; aa += a * a; bb += b * b; }
      const r = ab / Math.sqrt(aa * bb + 1e-12);
      if (r > bestC) { bestC = r; bestD = d; }
    }
    out.push({ ...c, eFine: c.e + bestD / SR, wave: bestC });
  }
  out.sort((a, b) => (b.sc + 0.5 * Math.max(0, b.wave)) - (a.sc + 0.5 * Math.max(0, a.wave)));
  return out;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const which = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(SEASONS);
  for (const name of which) {
    const A = analyze(name);
    console.log(`${name} 速度 ${A.tm.bpm.toFixed(1)} 拍/分（前半 ${A.drift[0].toFixed(1)}，后半 ${A.drift[1].toFixed(1)}），第一拍在 ${A.tm.phase.toFixed(3)} 秒，一小节 ${(4 * A.tm.T).toFixed(3)} 秒`);
    const res = findLoop(A, { bars: [8, 10, 12, 14, 16, 18, 20, 22, 24].filter((n) => n * 4 * A.tm.T >= 28 && n * 4 * A.tm.T <= 66) });
    for (const c of res.slice(0, 6)) console.log(`  s=${c.s.toFixed(2)} e=${c.eFine.toFixed(3)} 长 ${(c.eFine - c.s).toFixed(2)} 秒（${c.nb} 小节） 频带相似 ${c.sc.toFixed(3)} 低频波形 ${c.wave.toFixed(3)}`);
  }
}

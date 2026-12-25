// 斗虫曲（ACE-Step 本地生成，每首 30 秒，整首都是高潮）找无缝循环点（2026-11-12）。
// 做法同四季曲（tools/audio/external/ace_seasons/find_loops.mjs）：48 kHz 浮点立体声重采样到 32 kHz，找速度和拍子的相位，
// 在拍子格子上找一对点 s、e（相隔整数小节），使 s 之后和 e 之后几秒的频带特征、低频波形最像；30 秒的曲子里 s 取前 6 秒内、循环越长越好，
// e 之后留一小段（xfade）做等功率交叉淡化。结果写进 loops.json。
// 用法：node find_loops.mjs [曲子编号…]（不写就全部 18 首）
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { readWavFloat, resample, features, tempo, SR } from '../ace_seasons/find_loops.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
export const SRC = 'F:/AI-Tools/ace_out/battle_v3';
const listFile = 'F:/AI-Tools/ace_out/all_bgm/list.json';
const LIST = fs.existsSync(listFile) ? JSON.parse(fs.readFileSync(listFile, 'utf8')) : [];
export const IDS = LIST.map((x) => x.id);
export const wavOf = (id) => { const d = path.join(SRC, id); return path.join(d, fs.readdirSync(d).find((x) => x.endsWith('.wav'))); };
export function load(id) { const { ch, rate } = readWavFloat(wavOf(id)); return ch.map((c) => resample(c, rate, SR)); }
const HOP = 512, NB = 28, FPS = SR / HOP;
function lowpass(x, fc) { const a = Math.exp(-2 * Math.PI * fc / SR), y = new Float32Array(x.length); let s = 0, s2 = 0; for (let i = 0; i < x.length; i++) { s = (1 - a) * x[i] + a * s; s2 = (1 - a) * s + a * s2; y[i] = s2; } return y; }

export function analyzeLoop(id, hint, xfade = 0.5) {
  const [L, R] = load(id), mono = L.map((v, i) => (v + R[i]) * 0.5), total = mono.length / SR;
  const feat = features(mono);
  const onset = feat.map((v, i) => (i ? v.reduce((s, x, b) => s + Math.max(0, x - feat[i - 1][b]), 0) : 0));
  const tm = tempo(onset, hint), T = tm.T, bar = 4 * T;
  const mean = new Float32Array(NB); for (const v of feat) for (let b = 0; b < NB; b++) mean[b] += v[b] / feat.length;
  const nf = feat.map((v) => { const u = Array.from(v, (x, b) => x - mean[b]); const n = Math.hypot(...u) + 1e-9; return u.map((x) => x / n); });
  const W = Math.round(2.0 * FPS);
  const sim = (f0, f1) => { let s = 0, n = 0; for (let i = 0; i < W && f1 + i < nf.length; i++, n++) { const a = nf[f0 + i], b = nf[f1 + i]; let d = 0; for (let k = 0; k < NB; k++) d += a[k] * b[k]; s += d; } return n ? s / n : -1; };
  const lo = lowpass(mono, 300), cands = [];
  for (let s = tm.phase; s < 6.5; s += T) for (let nb = 4; nb <= 16; nb++) {
    const len = nb * bar, e = s + len;
    if (e + xfade > total - 0.05 || len < 12) continue;
    const sc = sim(Math.round(s * FPS), Math.round(e * FPS));
    cands.push({ s, e, nb, len, sc });
  }
  cands.sort((a, b) => (b.sc + 0.015 * b.len - 0.02 * b.s) - (a.sc + 0.015 * a.len - 0.02 * a.s));
  const out = [];
  for (const c of cands.slice(0, 12)) {
    const n = Math.round(xfade * SR), i0 = Math.round(c.s * SR);
    let bestD = 0, bestC = -2;
    for (let d = -Math.round(0.02 * SR); d <= Math.round(0.02 * SR); d++) {
      const j0 = Math.round(c.e * SR) + d; if (j0 + n > lo.length) continue;
      let ab = 0, aa = 0, bb = 0;
      for (let i = 0; i < n; i += 4) { const a = lo[i0 + i], b = lo[j0 + i]; ab += a * b; aa += a * a; bb += b * b; }
      const r = ab / Math.sqrt(aa * bb + 1e-12); if (r > bestC) { bestC = r; bestD = d; }
    }
    out.push({ ...c, eFine: c.e + bestD / SR, wave: bestC });
  }
  out.sort((a, b) => (b.sc + 0.4 * Math.max(0, b.wave) + 0.015 * b.len - 0.02 * b.s) - (a.sc + 0.4 * Math.max(0, a.wave) + 0.015 * a.len - 0.02 * a.s));
  return { tm, total, best: out[0], rest: out.slice(1, 3) };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (!LIST.length) throw new Error('重新寻找外部原曲的切点需要 ' + listFile);
  const want = process.argv.slice(2).length ? process.argv.slice(2) : IDS;
  const file = path.join(HERE, 'loops.json');
  const res = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : { 说明: '斗虫曲（ACE-Step 本地生成 30 秒）的循环点：从 s 到 e（秒，32 kHz 重采样后）是一圈，e 之后 xfade 秒和 s 之后 xfade 秒等功率交叉淡化。find_loops.mjs 找的。', xfade: 0.5, lufs: -17.5 };
  for (const id of want) {
    const hint = LIST.find((x) => x.id === id).bpm;
    const a = analyzeLoop(id, hint, res.xfade);
    const b = a.best;
    console.log(`${id.padEnd(14)} 速度 ${a.tm.bpm.toFixed(1)}（要的 ${hint}）第一拍 ${a.tm.phase.toFixed(2)} 秒 小节 ${(4 * a.tm.T).toFixed(2)} 秒；循环 s=${b.s.toFixed(2)} e=${b.eFine.toFixed(3)} 长 ${(b.eFine - b.s).toFixed(2)} 秒（${b.nb} 小节） 频带相似 ${b.sc.toFixed(3)} 低频波形 ${b.wave.toFixed(3)}`);
    res[id] = { s: +b.s.toFixed(3), e: +b.eFine.toFixed(3), bars: b.nb, bpm: +a.tm.bpm.toFixed(1), sim: +b.sc.toFixed(3), wave: +b.wave.toFixed(3) };
    fs.writeFileSync(file, JSON.stringify(res, null, 1) + '\n');
  }
}

// 乐器（2026-11-09）。拨弦按弦长做（Karplus-Strong，三阶拉格朗日小数延迟，可以推弦、滑音），
// 钢琴按琴弦的不谐和泛音、两段衰减、同音弦拍频做，木琴、铁琴、钟、鼓皮用模态合成（一组衰减的正弦），
// 笛子、尺八、口琴、弦乐独奏用“乐句”方式连着吹（连音滑过去、颤音慢慢起来、带气声），弦乐合奏是去谐的锯齿波。
// 音符乐器的签名都是 (midi, 秒, 力度0~1, 选项) → 单声道 Float32Array 或立体声 {L, R}。
import { SR, TAU, rng, mtof, clamp, zeros, secs, add, scale, norm, fade, filt, biquad, lp, hp, bp, eq, lp1, dcblock, SVF, white, modal, blep } from './dsp.mjs';

function clickNoise(n, r, tau) { const c = zeros(n); for (let i = 0; i < c.length; i++) c[i] = (r() * 2 - 1) * Math.exp(-i / (tau * SR)); return c; }

// ---------- 拨弦 ----------
export function pluck(m, o = {}) {
  const f = mtof(m + (o.detune ?? 0) / 100), r = rng(o.seed ?? 7);
  const vel = o.vel ?? 0.8, t60 = o.t60 ?? 2, hold = o.hold ?? 1e9, damp = o.damp ?? 0.1;
  const len = Math.min(o.max ?? 7, hold + damp * 1.5 + 0.05, t60 * 1.1 + 0.05);
  const n = Math.max(64, Math.ceil(len * SR)), out = zeros(n);
  const bright = clamp(o.bright ?? 0.5, 0, 1) * (0.7 + 0.3 * vel);
  let s = 0.5 - 0.42 * bright;
  const size = 8192, mask = size - 1, dl = new Float64Array(size), P = SR / f;
  // 激励：拨弦位置的三角形加一点噪声，按亮度过一阶低通
  const E = Math.max(4, Math.round(P)), ex = new Float64Array(E), p = clamp(o.pick ?? 0.2, 0.03, 0.5), nm = o.noise ?? 0.35;
  let z = 0, mean = 0, pk = 0;
  const a = 0.15 + 0.85 * bright;
  for (let i = 0; i < E; i++) {
    const x = i / E, tri = x < p ? x / p : (1 - x) / (1 - p);
    z += a * ((1 - nm) * tri + nm * (r() * 2 - 1) - z); ex[i] = z; mean += z;
  }
  mean /= E;
  for (let i = 0; i < E; i++) { ex[i] -= mean; pk = Math.max(pk, Math.abs(ex[i])); }
  for (let i = 0; i < E; i++) ex[i] /= pk || 1;
  let g = Math.pow(10, -3 / (t60 * f));
  const gd = Math.pow(10, -3 / (damp * f)), holdN = Math.round(hold * SR), bend = o.bend;
  let bi = 0, prev = 0, w = 0;
  for (let i = 0; i < n; i++) {
    let Pc = P;
    if (bend) {
      const t = i / SR;
      while (bi < bend.length - 1 && bend[bi + 1][0] <= t) bi++;
      const [t0, s0] = bend[bi], nx = bend[bi + 1];
      const st = nx ? s0 + (nx[1] - s0) * clamp((t - t0) / (nx[0] - t0), 0, 1) : s0;
      Pc = P / Math.pow(2, st / 12);
    }
    if (i === holdN) { g = gd; s = 0.5; }
    const rp = w - (Pc - s), ip = Math.floor(rp), x = rp - ip;
    const y0 = dl[(ip - 1) & mask], y1 = dl[ip & mask], y2 = dl[(ip + 1) & mask], y3 = dl[(ip + 2) & mask];
    const v = -x * (x - 1) * (x - 2) / 6 * y0 + (x + 1) * (x - 1) * (x - 2) / 2 * y1 - (x + 1) * x * (x - 2) / 2 * y2 + (x + 1) * x * (x - 1) / 6 * y3;
    const y = g * ((1 - s) * v + s * prev) + (i < E ? ex[i] : 0);
    prev = v; dl[w & mask] = y; out[i] = y; w++;
  }
  dcblock(out, 20);
  return fade(out, 0, 0.004);
}
function body(x, bands, lpf) { eq(x, bands); if (lpf) lp(x, lpf); return x; }

export function koto(m, d, v = 0.8, o = {}) {
  const r = rng(o.seed ?? m * 3 + 1);
  const x = pluck(m, { vel: v, t60: clamp(5 - (m - 50) * 0.07, 1.3, 5), bright: 0.8, pick: 0.1, noise: 0.75, bend: o.bend, seed: o.seed, hold: o.hold, damp: 0.25, max: 5 });
  add(x, hp(clickNoise(secs(0.006), r, 0.0012), 2500), 0, 0.3 * v);  // 爪子刮弦的“嚓”
  body(x, [[170, 1, 3], [420, 1.2, 1], [1150, 1, -1.5], [3000, 1.2, 4]], 11000);
  return scale(x, 0.5 * Math.pow(v, 1.3));
}
export function harp(m, d, v = 0.7, o = {}) {
  const x = pluck(m, { vel: v, t60: clamp(6 - (m - 40) * 0.06, 1.6, 6), bright: 0.42, pick: 0.3, noise: 0.22, seed: o.seed, max: 6 });
  body(x, [[220, 1, 2], [2800, 1, 1.5]], 9000);
  return scale(x, 0.55 * Math.pow(v, 1.2));
}
// 三味线：亮、短，拨子打在鼓皮上“啪”，第一根弦的“さわり”嗡嗡声
export function shamisen(m, d, v = 0.8, o = {}) {
  const r = rng(o.seed ?? m * 5 + 2);
  const x = pluck(m, { vel: v, t60: clamp(2.2 - (m - 50) * 0.03, 0.7, 2.2), bright: 0.88, pick: 0.07, noise: 0.5, bend: o.bend, seed: o.seed, hold: o.hold, damp: 0.12, max: 2.5 });
  sawari(x, 0.22, 0.7);
  const n = secs(0.12);
  add(x, modal([[225, 0.35, 0.07], [372, 0.22, 0.05], [615, 0.12, 0.035]], n), 0, v);
  add(x, bp(clickNoise(secs(0.02), r, 0.003), 2600, 0.7), 0, 0.5 * v);
  body(x, [[320, 1.3, 3], [1250, 1.6, 3.5], [3300, 2, 2]], 10000);
  return scale(x, 0.45 * Math.pow(v, 1.2));
}
export function biwa(m, d, v = 0.8, o = {}) {
  const r = rng(o.seed ?? m * 11 + 4);
  const x = pluck(m, { vel: v, t60: clamp(3 - (m - 45) * 0.03, 1.2, 3), bright: 0.72, pick: 0.09, noise: 0.5, bend: o.bend, seed: o.seed, max: 3.5 });
  sawari(x, 0.12, 1.1);
  add(x, modal([[150, 0.4, 0.1], [260, 0.25, 0.07]], secs(0.15)), 0, v);
  add(x, bp(clickNoise(secs(0.02), r, 0.003), 1800, 0.8), 0, 0.5 * v);
  body(x, [[160, 1, 3], [700, 1.4, 2.5], [2400, 2, 2]], 8000);
  return scale(x, 0.5 * Math.pow(v, 1.2));
}
// 弦碰到“さわり”：超过阈值的部分高通后叠回去，音量大时嗡嗡响，弱下去就没了
function sawari(x, th, mix) {
  let pk = 0; for (let i = 0; i < x.length; i++) pk = Math.max(pk, Math.abs(x[i]));
  const t = th * pk, bz = zeros(x.length);
  for (let i = 0; i < x.length; i++) { const v = x[i]; bz[i] = v > t ? v - t : v < -t ? v + t : 0; }
  hp(bz, 1600); hp(bz, 1600);
  add(x, bz, 0, mix);
}
export function nylon(m, d, v = 0.7, o = {}) {
  const x = pluck(m, { vel: v, t60: clamp(4.5 - (m - 40) * 0.05, 1.2, 4.5), bright: 0.48, pick: 0.15, noise: 0.32, seed: o.seed, hold: o.hold, damp: 0.12, max: 4.5 });
  body(x, [[98, 1.3, 4], [205, 1.4, 3], [420, 1.2, 0], [2600, 1, 1]], 9500);
  hp(x, 60);
  return scale(x, 0.55 * Math.pow(v, 1.2));
}
export function steelGtr(m, d, v = 0.7, o = {}) {
  const x = pluck(m, { vel: v, t60: clamp(5 - (m - 40) * 0.05, 1.5, 5), bright: 0.7, pick: 0.11, noise: 0.5, seed: o.seed, hold: o.hold, damp: 0.1, max: 5 });
  body(x, [[110, 1.2, 3], [225, 1.3, 2.5], [3100, 1.2, 3.5]], 12000);
  hp(x, 70);
  return scale(x, 0.5 * Math.pow(v, 1.2));
}
export function uke(m, d, v = 0.7, o = {}) {
  const x = pluck(m, { vel: v, t60: clamp(2.4 - (m - 60) * 0.03, 0.8, 2.4), bright: 0.6, pick: 0.2, noise: 0.42, seed: o.seed, hold: o.hold, damp: 0.1, max: 2.5 });
  body(x, [[270, 1.5, 4], [720, 1.5, 2], [2400, 1, 1]], 9000);
  hp(x, 120);
  return scale(x, 0.55 * Math.pow(v, 1.2));
}
// 夏威夷钢棒吉他（昭和年代流行）：长余音，从前一个音滑过来，带钢棒颤音
export function hawaii(m, d, v = 0.7, o = {}) {
  const from = o.from ?? m, slide = Math.abs(from - m) > 0.01 && Math.abs(from - m) <= 7;
  const bend = [];
  if (slide) { bend.push([0, from - m], [0.09, 0]); }
  else bend.push([0, 0]);
  const st = slide ? 0.09 : 0.02;
  for (let t = st; t < d + 3; t += 0.02) bend.push([t, 0.12 * Math.min(1, (t - st) / 0.4) * Math.sin(TAU * 5.4 * (t - st))]);
  const x = pluck(m, { vel: v, t60: 5, bright: 0.5, pick: 0.15, noise: 0.25, bend, seed: o.seed, hold: d + 0.4, damp: 0.35, max: d + 1.2 });
  const at = secs(0.03); for (let i = 0; i < at && i < x.length; i++) x[i] *= i / at;
  body(x, [[180, 1, 2], [1400, 1.2, 3], [3000, 1.5, 2]], 8000);
  return scale(x, 0.5 * Math.pow(v, 1.1));
}
// 低音提琴拨弦
export function ubass(m, d, v = 0.8, o = {}) {
  const r = rng(o.seed ?? m + 90);
  const x = pluck(m, { vel: v, t60: clamp(2.4 - (m - 28) * 0.03, 0.9, 2.4), bright: 0.2, pick: 0.27, noise: 0.15, seed: o.seed, hold: (o.hold ?? d) + 0.05, damp: 0.18, max: 3 });
  add(x, lp(clickNoise(secs(0.03), r, 0.006), 400), 0, 0.3 * v);
  body(x, [[75, 1.2, 4], [190, 1.5, 2], [900, 1, -3]], 3500);
  return scale(x, 0.75 * Math.pow(v, 1.1));
}
// 合成低音（2026-11-11，对战曲）：锯齿加方波，滤波器一开一合，短促有力，八分、十六分连着推不糊
export function sbass(m, d, v = 0.8, o = {}) {
  const f = mtof(m), n = secs(Math.min(d, 0.5) + 0.06), x = zeros(n), flt = new SVF();
  let ph = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR, dt = f / SR;
    ph += dt; if (ph >= 1) ph -= 1;
    let q2 = ph + 0.5; if (q2 >= 1) q2 -= 1;
    const saw = 2 * ph - 1 - blep(ph, dt), sq = saw - (2 * q2 - 1 - blep(q2, dt));
    if ((i & 15) === 0) flt.set(Math.min(SR * 0.4, 160 + 2400 * v * Math.exp(-t / 0.07) + f * 2), 1.1);
    flt.tick(saw * 0.7 + sq * 0.35 + Math.sin(TAU * ph) * 0.5);
    x[i] = flt.lp * Math.min(1, t / 0.003) * Math.exp(-t / 0.35) * Math.min(1, (n / SR - t) / 0.03);
  }
  return scale(x, 0.5 * Math.pow(v, 1.1));
}
export function pizz(m, d, v = 0.7, o = {}) {
  const x = pluck(m, { vel: v, t60: clamp(1 - (m - 55) * 0.01, 0.35, 1), bright: 0.3, pick: 0.2, noise: 0.2, seed: o.seed, max: 1.2 });
  body(x, [[300, 1, 2], [2500, 1.4, 2]], 7000);
  return scale(x, 0.5 * Math.pow(v, 1.2));
}

// ---------- 钢琴 ----------
export function piano(m, d, v = 0.7, o = {}) {
  const f0 = mtof(m), r = rng(o.seed ?? m * 17 + 5);
  const B = Math.pow(10, -4.4 + 0.021 * (m - 21));
  const tau1 = clamp(1.1 - (m - 48) * 0.016, 0.18, 1.6), tau2 = tau1 * 4.5;
  const ring = o.pedal ? Math.max(d, 3) : d;
  const len = Math.min(ring + 0.25, tau2 * 4.5);
  const n = Math.ceil(len * SR), out = zeros(n), relN = Math.min(n, Math.round(ring * SR));
  const slope = 1.15 + 1.5 * (1 - v), xs = 0.118 + r() * 0.012;
  for (let k = 1; k <= 48; k++) {
    const fk = k * f0 * Math.sqrt(1 + B * k * k);
    if (fk > SR * 0.46) break;
    const ak = Math.pow(k, -slope) * Math.abs(Math.sin(Math.PI * k * xs)) * (k === 1 ? 0.7 : 1.4) * (fk > 4000 ? Math.pow(4000 / fk, 0.8) : 1);
    if (ak < 2e-4) continue;
    const t1 = tau1 / (1 + 0.45 * (k - 1)), t2 = tau2 / (1 + 0.3 * (k - 1));
    const d1 = Math.exp(-1 / (t1 * SR)), d2 = Math.exp(-1 / (t2 * SR));
    const fb = (0.15 + r() * 0.9) * fk / 1000, bph = r() * TAU, beat = 0.22 + r() * 0.15;
    const w = TAU * fk / SR, c = Math.cos(w), s = Math.sin(w);
    let x = 0, y = 1, e1 = 0.62, e2 = 0.38, am = 1;
    const end = Math.min(n, relN + Math.round(0.4 * SR));
    for (let i = 0; i < end; i++) {
      if ((i & 63) === 0) am = 1 + beat * Math.cos(TAU * fb * i / SR + bph);
      out[i] += (e1 + e2) * x * ak * am;
      const nx = y * s + x * c; y = y * c - x * s; x = nx;
      e1 *= d1; e2 *= d2;
    }
  }
  // 琴槌的闷响
  const hm = lp(clickNoise(secs(0.03), r, 0.004), 1200 + 2500 * v);
  add(out, hm, 0, 0.06 * v);
  // 松键止音
  const rl = Math.round(0.11 * SR);
  for (let i = relN; i < n; i++) out[i] *= Math.exp(-(i - relN) / rl * 3);
  eq(out, [[240, 1, 1.5], [1800, 1, -1]]);
  return scale(fade(out, 0, 0.01), 0.42 * Math.pow(v, 1.1));
}

// ---------- 模态打击乐器 ----------
export function celesta(m, d, v = 0.7, o = {}) {
  const f = mtof(m), t = clamp(2.4 - (m - 60) * 0.04, 0.5, 2.6), r = rng(m * 7 + 1), n = secs(t * 1.1);
  const x = modal([[f, 1, t], [f * 1.0015, 0.3, t], [f * 2, 0.12, t * 0.3], [f * 4.02, 0.06, t * 0.15]], n);
  add(x, lp(clickNoise(secs(0.005), r, 0.001), 3000), 0, 0.15 * v);
  return scale(fade(x, 0, 0.01), 0.42 * v);
}
export function musicbox(m, d, v = 0.7, o = {}) {
  const f = mtof(m), t = clamp(3 - (m - 72) * 0.05, 0.8, 3), r = rng(m * 13 + 2), n = secs(t * 1.1);
  const x = modal([[f, 1, t], [f * 1.0009, 0.5, t * 0.9], [f * 5.93, 0.22, t * 0.18], [f * 16.2, 0.06, 0.06]], n);
  add(x, hp(clickNoise(secs(0.003), r, 0.0006), 4000), 0, 0.25 * v);
  return scale(fade(x, 0, 0.01), 0.4 * v);
}
export function glock(m, d, v = 0.7, o = {}) {
  const f = mtof(m), r = rng(m * 19 + 3), n = secs(2.8);
  const x = modal([[f, 1, 2.6], [f * 2.76, 0.4, 1], [f * 5.4, 0.2, 0.4], [f * 8.93, 0.07, 0.18]], n);
  add(x, hp(clickNoise(secs(0.004), r, 0.0008), 3500), 0, 0.2 * v);
  return scale(fade(x, 0, 0.01), 0.3 * v);
}
export function vibes(m, d, v = 0.7, o = {}) {
  const f = mtof(m), r = rng(m * 23 + 4), hold = o.hold ?? 99, n = secs(Math.min(4.5, hold + 0.4));
  const x = modal([[f, 1, 4.5], [f * 3.99, 0.22, 1.3], [f * 9.95, 0.05, 0.3]], n);
  add(x, lp(clickNoise(secs(0.006), r, 0.0015), 2500), 0, 0.12 * v);
  const tr = o.trem ?? 0.28, rate = 5.2, ph = r() * TAU;
  for (let i = 0; i < x.length; i++) {
    x[i] *= 1 - tr * 0.5 * (1 + Math.sin(TAU * rate * i / SR + ph));
    if (i > hold * SR) x[i] *= Math.exp(-(i - hold * SR) / (0.12 * SR));
  }
  return scale(fade(x, 0, 0.01), 0.42 * v);
}
export function marimba(m, d, v = 0.7, o = {}) {
  const f = mtof(m), t = clamp(1.6 - (m - 45) * 0.025, 0.35, 1.6), r = rng(m * 29 + 5), n = secs(t * 1.1);
  const x = modal([[f, 1, t], [f * 3.99, 0.3 * v, 0.3], [f * 9.8, 0.08 * v, 0.07]], n);
  add(x, lp(clickNoise(secs(0.008), r, 0.0015), 1800), 0, 0.2 * v);
  return scale(fade(x, 0, 0.01), 0.55 * v);
}
export function xylo(m, d, v = 0.7, o = {}) {
  const f = mtof(m), r = rng(m * 31 + 6), n = secs(0.6);
  const x = modal([[f, 1, 0.45], [f * 3, 0.32, 0.18], [f * 6.05, 0.1, 0.06]], n);
  add(x, hp(clickNoise(secs(0.004), r, 0.0008), 2500), 0, 0.25 * v);
  return scale(fade(x, 0, 0.01), 0.45 * v);
}
export function kalimba(m, d, v = 0.7, o = {}) {
  const f = mtof(m), r = rng(m * 37 + 7), n = secs(1.8);
  const x = modal([[f, 1, 1.6], [f * 1.002, 0.3, 1.5], [f * 5.4, 0.12, 0.25], [f * 2, 0.05, 0.4]], n);
  add(x, hp(clickNoise(secs(0.004), r, 0.001), 2000), 0, 0.2 * v);
  return scale(fade(x, 0, 0.01), 0.45 * v);
}

// ---------- 弦乐合奏（四把去谐的锯齿波，左右分开） ----------
export function strings(m, d, v = 0.6, o = {}) {
  const r = rng(o.seed ?? m * 41 + 9), f0 = mtof(m);
  const att = o.att ?? (0.12 + 0.4 * (1 - v)), rel = o.rel ?? 0.5;
  const n = secs(d + rel * 1.6 + 0.05), L = zeros(n), R = zeros(n);
  const fc = Math.min(11000, 1600 + f0 * 3 + 3800 * v), dn = Math.round(d * SR), an = Math.max(1, Math.round(att * SR)), rn = rel * SR / 4;
  const det = [-10, -3.5, 3, 9.5];
  for (let k = 0; k < 4; k++) {
    const fk = f0 * Math.pow(2, (det[k] + (r() - 0.5) * 3) / 1200);
    const vr = 4.7 + r() * 1.1, vph = r() * TAU, dr = 0.22 + r() * 0.3, dph = r() * TAU;
    const f1 = new SVF(), f2 = new SVF(); f1.set(fc, 0.6); f2.set(fc * 1.8, 0.5);
    const out = k % 2 ? R : L;
    let ph = r();
    for (let i = 0; i < n; i++) {
      const t = i / SR, f = fk * (1 + 0.0011 * Math.sin(TAU * vr * t + vph) * Math.min(1, t / 0.4) + 0.0006 * Math.sin(TAU * dr * t + dph));
      const dt = f / SR; ph += dt; if (ph >= 1) ph -= 1;
      const sw = 2 * ph - 1 - blep(ph, dt);
      let e = i < an ? 0.5 - 0.5 * Math.cos(Math.PI * i / an) : 1;
      if (i > dn) e *= Math.exp(-(i - dn) / rn);
      out[i] += f2.tick(f1.tick(sw)) * e;
    }
  }
  for (const x of [L, R]) { eq(x, [[280, 1, 2], [1100, 1, -2], [3200, 1.2, 3]]); lp(x, 11000); fade(x, 0, 0.02); scale(x, 0.16 * v); }
  return { L, R };
}

// ---------- 乐句乐器（笛、尺八、篠笛、口琴、手风琴旋律、篳篥、单簧管、弦乐独奏、人声） ----------
export const WIND = {
  flute: { osc: 'add', harm: [1, 0.3, 0.12, 0.05, 0.025], bx: 0.7, att: 0.05, rel: 0.1, glide: 0.04, vib: [5.1, 0.12, 0.22, 0.3], breath: 0.06, nf: 2.2, nq: 1.2, chiff: 0.18, air: 0.035, gain: 0.32 },
  shaku: { osc: 'add', harm: [1, 0.42, 0.16, 0.07, 0.03], bx: 0.9, att: 0.07, rel: 0.14, glide: 0.07, vib: [4.2, 0.26, 0.35, 0.5], breath: 0.2, nf: 1.6, nq: 0.8, chiff: 0.45, scoop: 0.7, scoopT: 0.12, swell: 0.18, air: 0.07, gain: 0.32 },
  fue: { osc: 'add', harm: [1, 0.55, 0.32, 0.18, 0.09, 0.05], bx: 0.6, att: 0.03, rel: 0.06, glide: 0.03, vib: [5.8, 0.14, 0.25, 0.2], breath: 0.11, nf: 3, nq: 1.4, chiff: 0.3, air: 0.05, gain: 0.26 },
  ocarina: { osc: 'add', harm: [1, 0.04, 0.02], bx: 0.5, att: 0.05, rel: 0.08, glide: 0.04, vib: [5, 0.08, 0.25, 0.3], breath: 0.05, nf: 1.5, nq: 1.5, chiff: 0.12, air: 0.02, gain: 0.34 },
  recorder: { osc: 'add', harm: [1, 0.12, 0.28, 0.05, 0.08], bx: 0.6, att: 0.025, rel: 0.06, glide: 0.03, vib: [5, 0.05, 0.3, 0.3], breath: 0.05, nf: 2.5, nq: 1.2, chiff: 0.35, air: 0.03, gain: 0.3 },
  harmonica: { osc: 'saw', uni: [-7, 7], cut: 3200, eq: [[1150, 2, 6], [2600, 2, 3], [300, 1, -3]], att: 0.03, rel: 0.07, glide: 0.03, vib: [5.6, 0.05, 0.3, 0.3], breath: 0.04, nf: 2, nq: 1, chiff: 0.1, gain: 0.2 },
  accordion: { osc: 'saw', uni: [-13, 0, 13], cut: 3600, eq: [[900, 1.5, 4], [2200, 2, 3], [250, 1, -2]], att: 0.04, rel: 0.08, glide: 0.02, vib: null, breath: 0.01, gain: 0.16 },
  hichiriki: { osc: 'saw', uni: [0], cut: 2500, eq: [[650, 2, 5], [1500, 3, 6], [2800, 2, 3]], att: 0.06, rel: 0.12, glide: 0.12, vib: [4, 0.15, 0.4, 0.4], scoop: 0.8, scoopT: 0.16, breath: 0.08, nf: 2, nq: 1, chiff: 0.2, gain: 0.18 },
  clarinet: { osc: 'pulse', uni: [0], cut: 2200, eq: [[1500, 1.5, 2]], att: 0.05, rel: 0.08, glide: 0.04, vib: [5, 0.03, 0.4, 0.3], breath: 0.03, nf: 2, nq: 1, chiff: 0.1, gain: 0.26 },
  cello: { legato: true, osc: 'saw', uni: [0], cut: 3000, eq: [[230, 1.4, 4], [1000, 2, -3], [2400, 1.5, 3], [3600, 2, 2]], att: 0.12, rel: 0.22, glide: 0.08, vib: [5.4, 0.2, 0.18, 0.3], breath: 0.03, nf: 3000, nq: 0.8, chiff: 0.08, swell: 0.12, air: 0.015, gain: 0.22 },
  violin: { legato: true, osc: 'saw', uni: [0], cut: 5000, eq: [[300, 1.4, 3], [1100, 2, -3], [2800, 1.5, 4], [4200, 2, 2]], att: 0.1, rel: 0.2, glide: 0.07, vib: [5.8, 0.22, 0.18, 0.25], breath: 0.03, nf: 4000, nq: 0.8, chiff: 0.06, swell: 0.1, air: 0.015, gain: 0.16 },
  section: { legato: true, osc: 'saw', uni: [-9, -3, 4, 10], cut: 4200, eq: [[280, 1, 2], [1100, 1, -2.5], [3000, 1.2, 1.5]], att: 0.16, rel: 0.4, glide: 0.09, vib: [5.2, 0.12, 0.2, 0.3], breath: 0, gain: 0.09, stereo: true },
  choir: { legato: true, osc: 'saw', uni: [-10, 0, 9], cut: 1700, eq: [[380, 3, 10], [900, 3, 6], [2600, 3, 2]], att: 0.3, rel: 0.5, glide: 0.1, vib: [4.8, 0.08, 0.3, 0.6], breath: 0.03, nf: 2, nq: 1, gain: 0.1, stereo: true },
  // 对战曲用（2026-11-11）：明亮的铜管（小号味，吹得越响越亮）、方波和 25% 脉冲波的合成主音、叠两层的锯齿主音
  brass: { osc: 'saw', uni: [-6, 6], cut: 4600, eq: [[450, 1.2, 2], [1300, 1.4, 4], [2700, 1.6, 4]], att: 0.018, rel: 0.05, glide: 0.012, vib: [5.6, 0.07, 0.22, 0.2], breath: 0.01, nf: 3, nq: 1, chiff: 0.12, sag: 0.1, gain: 0.2 },
  square: { osc: 'pulse', width: 0.5, uni: [0], cut: 9000, att: 0.004, rel: 0.025, glide: 0, vib: [6.2, 0.06, 0.18, 0.12], gain: 0.15 },
  pulse: { osc: 'pulse', width: 0.25, uni: [0], cut: 9000, att: 0.004, rel: 0.03, glide: 0, vib: [6, 0.05, 0.2, 0.15], gain: 0.17 },
  sawlead: { osc: 'saw', uni: [-9, 9], cut: 6500, att: 0.006, rel: 0.04, glide: 0.01, vib: [5.8, 0.06, 0.2, 0.15], gain: 0.15 },
  // 和音用（一音一句）：学校的脚踏风琴、手风琴和音、笙
  organ: { osc: 'saw', uni: [-5, 5], cut: 2400, eq: [[500, 1, 3], [1500, 2, 2]], att: 0.09, rel: 0.12, glide: 0, vib: null, breath: 0.01, gain: 0.12 },
  accChord: { osc: 'saw', uni: [-13, 0, 13], cut: 3000, eq: [[900, 1.5, 4], [2200, 2, 3]], att: 0.035, rel: 0.07, glide: 0, vib: null, breath: 0, gain: 0.1 },
  sho: { osc: 'add', harm: [1, 0.5, 0.35, 0.22, 0.14, 0.08, 0.05], bx: 0.3, att: 0.7, rel: 0.9, glide: 0, vib: null, breath: 0.02, nf: 3, nq: 1, swell: 0.25, gain: 0.12 },
};

// notes: [{t 秒, d 秒, m, v, slur, acc}]；返回 {buf (单声道或 {L,R}), t0 起点秒}
export function phrase(notes, P, seed = 1) {
  if (P.stereo) {
    const a = phrase(notes, { ...P, stereo: false, uni: P.uni.filter((_, i) => i % 2 === 0) }, seed);
    const b = phrase(notes, { ...P, stereo: false, uni: P.uni.filter((_, i) => i % 2 === 1) }, seed + 77);
    return { buf: { L: a.buf, R: b.buf }, t0: a.t0 };
  }
  const r = rng(seed);
  const t0 = notes[0].t - 0.15, last = notes[notes.length - 1];
  const n = Math.ceil((last.t + last.d - t0 + P.rel * 2.5 + 0.12) * SR);
  const pt = new Float32Array(n).fill(NaN), at = new Float32Array(n), jump = new Uint8Array(n), chf = new Float32Array(n), vdep = new Float32Array(n), scp = new Float32Array(n);
  for (let k = 0; k < notes.length; k++) {
    const nt = notes[k], nx = notes[k + 1], pv = notes[k - 1];
    const s = Math.max(0, Math.round((nt.t - t0) * SR));
    const legIn = !!pv && (pv.slur || P.legato) && nt.t - (pv.t + pv.d) < 0.045;
    const legOut = !!nx && (nt.slur || P.legato) && nx.t - (nt.t + nt.d) < 0.045;
    const e = Math.min(n, legOut ? Math.max(s + 1, Math.round((nx.t - t0) * SR)) : Math.round((nt.t + nt.d - t0) * SR));
    const v = nt.v * (nt.acc ? 1.12 : 1), len = Math.max(1, e - s);
    const swell = P.swell ?? 0, sag = P.sag ?? 0.06;
    const vd = P.vib ? P.vib[1] : 0, vdl = P.vib ? P.vib[2] * SR : 0, vrm = P.vib ? P.vib[3] * SR : 1;
    // 不连音的音尾巴留一点空，让音头吐得出来
    const eA = legOut ? e : Math.max(s + 1, e - Math.round(Math.min(0.045, len / SR * 0.2) * SR));
    for (let i = s; i < e; i++) {
      const u = (i - s) / len;
      pt[i] = nt.m;
      if (i < eA) at[i] = v * (1 - sag * u + swell * Math.sin(Math.PI * u)) * (nt.acc && i - s < 0.05 * SR ? 1.25 : 1);
      vdep[i] = vd * clamp((i - s - vdl) / vrm, 0, 1) * (len > 0.3 * SR ? 1 : 0.3);
    }
    if (!legIn) {
      jump[s] = 1;
      const cn = Math.round(0.035 * SR);
      for (let i = 0; i < cn && s + i < n; i++) chf[s + i] = (P.chiff ?? 0) * (nt.acc ? 1.4 : 1) * Math.exp(-i / (0.008 * SR));
      if (P.scoop) {
        const sc = P.scoop * (0.6 + 0.4 * r()), sn = Math.round((P.scoopT ?? 0.1) * SR);
        for (let i = 0; i < sn && s + i < n; i++) scp[s + i] = -sc * (1 - i / sn) ** 2;
      }
    }
  }
  // 平滑：音高（连音时滑过去）、音量（起音、收尾）、颤音深度
  const ga = Math.exp(-1 / Math.max(1, (P.glide || 0.001) * SR / 3));
  const aa = Math.exp(-1 / (P.att * SR / 3)), ar = Math.exp(-1 / (P.rel * SR / 3)), va = Math.exp(-1 / (0.15 * SR));
  let ps = NaN, as = 0, vs = 0;
  const pitch = new Float32Array(n), amp = new Float32Array(n), vib = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const target = pt[i];
    if (!Number.isNaN(target)) ps = Number.isNaN(ps) || jump[i] ? target : ga * ps + (1 - ga) * target;
    pitch[i] = Number.isNaN(ps) ? 60 : ps;
    const ta = at[i];
    as = ta > as ? aa * as + (1 - aa) * ta : ar * as + (1 - ar) * ta;
    amp[i] = as;
    vs = va * vs + (1 - va) * vdep[i]; vib[i] = vs;
  }
  // 合成
  const out = zeros(n), H = P.harm || [1], uni = P.uni || [0];
  const vr = P.vib ? P.vib[0] : 5, bx = P.bx ?? 0.6;
  const tone = new SVF(), nzf = new SVF();
  const phs = uni.map(() => r());
  let vph = r() * TAU, drift = 0, ph = r(), airz = 0;
  const width = P.width ?? 0.5;
  for (let i = 0; i < n; i++) {
    const a = amp[i];
    if (a < 1e-5 && chf[i] === 0) { out[i] = 0; continue; }
    drift += (r() - 0.5) * 0.002; drift *= 0.999;
    vph += TAU * (vr + drift * 3) / SR;
    const p = pitch[i] + vib[i] * Math.sin(vph) + scp[i] + drift * 0.15;
    const f = 440 * Math.pow(2, (p - 69) / 12);
    let y = 0;
    if (P.osc === 'add') {
      ph += f / SR; if (ph >= 1) ph -= 1;
      const th = TAU * ph, c2 = 2 * Math.cos(th);
      let s1 = Math.sin(th), s0 = 0, lvl = Math.pow(Math.min(1, a * 1.25), bx);
      let g = 1;
      for (let h = 0; h < H.length; h++) {
        if (f * (h + 1) > SR * 0.45) break;
        y += H[h] * g * s1;
        const s2 = c2 * s1 - s0; s0 = s1; s1 = s2; g *= lvl;
      }
    } else {
      for (let u = 0; u < uni.length; u++) {
        const fu = f * Math.pow(2, uni[u] / 1200), dt = fu / SR;
        let q = phs[u] + dt; if (q >= 1) q -= 1; phs[u] = q;
        if (P.osc === 'saw') y += 2 * q - 1 - blep(q, dt);
        else { let q2 = q + width; if (q2 >= 1) q2 -= 1; y += (2 * q - 1 - blep(q, dt)) - (2 * q2 - 1 - blep(q2, dt)); }
      }
      y /= Math.sqrt(uni.length);
      if ((i & 15) === 0) tone.set(Math.min(SR * 0.45, P.cut * (0.45 + 0.8 * a) + f * 1.5), 0.6);
      y = tone.tick(y);
    }
    let nz = 0;
    if (P.breath || chf[i]) {
      if ((i & 31) === 0) nzf.set(P.nf > 50 ? P.nf : Math.min(SR * 0.4, f * (P.nf || 2)), P.nq || 1);
      const w = (r() * 2 - 1);
      nzf.tick(w * (0.55 + 0.45 * Math.sin(TAU * ph)));
      nz = nzf.bp * ((P.breath || 0) * Math.pow(a, 0.7) + chf[i] * Math.min(1, a * 3 + 0.3));
    }
    if (P.air) { airz += 0.7 * ((r() * 2 - 1) - airz); nz += ((r() * 2 - 1) - airz) * P.air * Math.pow(a, 0.8); }
    out[i] = y * a + nz;
  }
  if (P.eq) eq(out, P.eq);
  dcblock(out, 25);
  scale(out, P.gain);
  return { buf: fade(out, 0.003, 0.02), t0 };
}

// ---------- 打击乐 ----------
function taikoHit(v, f0, t60, drop, r, bright = 1) {
  const n = secs(t60 * 1.1 + 0.05), x = zeros(n), tau = t60 / 6.9;
  let ph = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR, f = f0 * (1 + drop * (0.6 + 0.4 * v) * Math.exp(-t / 0.028));
    ph += TAU * f / SR; x[i] = Math.sin(ph) * Math.exp(-t / tau);
  }
  add(x, modal([[f0 * 1.59, 0.42, t60 * 0.5], [f0 * 2.14, 0.28, t60 * 0.36], [f0 * 2.65, 0.18, t60 * 0.26], [f0 * 3.16, 0.1, t60 * 0.18]], n));
  add(x, lp(clickNoise(secs(0.08), r, 0.011), (700 + 1600 * v) * bright), 0, 0.55 * v);
  add(x, hp(clickNoise(secs(0.01), r, 0.0015), 2400), 0, 0.22 * v * bright);
  for (let i = 0; i < n; i++) x[i] = Math.tanh(x[i] * 1.4) / 1.1;
  return x;
}
export function perc(kind, v = 0.8, o = {}) {
  const r = rng(o.seed ?? 5);
  let x;
  switch (kind) {
    case 'odaiko': x = taikoHit(v, 50, 2.2, 0.35, r, 0.8); break;
    case 'taiko': x = taikoHit(v, 80, 1.3, 0.3, r); break;
    case 'shime': x = taikoHit(v, 340, 0.28, 0.08, r, 1.6); break;
    case 'okedo': x = taikoHit(v, 160, 0.5, 0.15, r, 1.2); break;
    case 'ka': x = modal([[1150, 1, 0.08], [2260, 0.55, 0.05], [3420, 0.35, 0.035], [5200, 0.18, 0.02]], secs(0.12)); add(x, hp(clickNoise(secs(0.006), r, 0.001), 3000), 0, 0.4); break;
    case 'kick': x = zeros(secs(0.45)); { let ph = 0; for (let i = 0; i < x.length; i++) { const t = i / SR; ph += TAU * (48 + 75 * Math.exp(-t / 0.035)) / SR; x[i] = Math.sin(ph) * Math.exp(-t / 0.13); } } add(x, lp(clickNoise(secs(0.006), r, 0.0012), 3000), 0, 0.3); break;
    case 'brush': x = bp(clickNoise(secs(0.18), r, 0.045), 3200, 0.45); add(x, modal([[188, 0.25, 0.09], [330, 0.1, 0.06]], secs(0.12))); break;
    case 'swish': { x = white(secs(0.3), r); const n = x.length; for (let i = 0; i < n; i++) x[i] *= Math.sin(Math.PI * i / n) ** 2 * 0.5; bp(x, 3500, 0.5); break; }
    case 'snare': x = hp(clickNoise(secs(0.2), r, 0.05), 1200); add(x, modal([[190, 0.6, 0.1], [330, 0.3, 0.07]], secs(0.15))); break;
    case 'rim': x = modal([[1650, 1, 0.035], [3500, 0.45, 0.02]], secs(0.06)); add(x, hp(clickNoise(secs(0.004), r, 0.0008), 3000), 0, 0.5); break;
    case 'hat': case 'ohat': { const t = kind === 'hat' ? 0.05 : 0.38; x = modal([[3170, 0.3, t], [4400, 0.25, t], [5310, 0.25, t], [6830, 0.2, t], [8100, 0.15, t]], secs(t * 1.1 + 0.01)); add(x, hp(clickNoise(secs(t * 1.1), r, t / 5), 7000), 0, 0.8); hp(x, 3000); break; }
    case 'shaker': { const n = secs(0.09); x = white(n, r); for (let i = 0; i < n; i++) { const t = i / SR; x[i] *= Math.min(1, t / 0.012) * Math.exp(-Math.max(0, t - 0.012) / 0.022); } hp(x, 4500); break; }
    case 'tamb': { x = zeros(secs(0.25)); for (let k = 0; k < 3; k++) add(x, modal([[4100 + r() * 300, 0.5, 0.18], [5300 + r() * 300, 0.4, 0.15], [6700 + r() * 400, 0.35, 0.12], [8900 + r() * 400, 0.2, 0.1]], secs(0.22)), secs(0.004 * k), 1 - k * 0.25); add(x, hp(clickNoise(secs(0.1), r, 0.02), 6000), 0, 0.5); break; }
    case 'clap': { x = zeros(secs(0.15)); for (const [t, g] of [[0, 1], [0.009, 0.8], [0.018, 0.7], [0.031, 1]]) add(x, bp(clickNoise(secs(0.01), r, 0.002), 1250, 0.8), secs(t), g); add(x, bp(clickNoise(secs(0.12), r, 0.03), 1150, 0.7), secs(0.031), 0.5); break; }
    case 'wood': case 'woodlo': { const f = kind === 'wood' ? 1100 : 760; x = modal([[f, 1, 0.07], [f * 2.53, 0.35, 0.04]], secs(0.1)); add(x, hp(clickNoise(secs(0.003), r, 0.0006), 2500), 0, 0.3); break; }
    case 'moku': x = modal([[480, 1, 0.14], [1150, 0.35, 0.07], [2100, 0.15, 0.04]], secs(0.18)); add(x, lp(clickNoise(secs(0.01), r, 0.002), 1500), 0, 0.3); break;
    case 'hyoshi': { x = modal([[2050, 1, 0.11], [3100, 0.55, 0.08], [4600, 0.35, 0.05], [6800, 0.15, 0.03]], secs(0.16)); add(x, hp(clickNoise(secs(0.004), r, 0.0007), 3000), 0, 0.6); add(x, modal([[2010, 0.4, 0.08], [3050, 0.25, 0.06]], secs(0.12)), secs(0.007)); break; }
    case 'chan': case 'chanD': { const t = kind === 'chan' ? 1 : 0.22; x = modal([[1240, 1, 0.6 * t], [1251, 0.5, 0.6 * t], [2740, 0.6, 0.45 * t], [4120, 0.45, 0.3 * t], [5600, 0.25, 0.18 * t], [7300, 0.12, 0.1 * t]], secs(0.7 * t + 0.02)); add(x, hp(clickNoise(secs(0.005), r, 0.0008), 4000), 0, 0.5); break; }
    case 'suzu': { x = zeros(secs(0.6)); for (let k = 0; k < 6; k++) { const f = 3600 + r() * 2800; add(x, modal([[f, 0.5, 0.3], [f * 1.48, 0.25, 0.2], [f * 2.1, 0.12, 0.12]], secs(0.35)), secs(r() * 0.18)); } add(x, hp(clickNoise(secs(0.2), r, 0.05), 5000), 0, 0.15); break; }
    case 'furin': { const f = o.f ?? (2300 + r() * 600); x = modal([[f, 1, 2.2], [f * 1.0025, 0.6, 2.2], [f * 2.27, 0.35, 1.2], [f * 3.84, 0.18, 0.6], [f * 5.6, 0.07, 0.3]], secs(2.4)); add(x, hp(clickNoise(secs(0.003), r, 0.0006), 4000), 0, 0.3); break; }
    case 'tri': x = modal([[2450, 0.5, 2.2], [6420, 0.35, 1.5], [7750, 0.25, 1.2], [9800, 0.12, 0.8]], secs(2.3)); add(x, hp(clickNoise(secs(0.003), r, 0.0005), 5000), 0, 0.3); break;
    case 'bongo': case 'bongoL': { const f = kind === 'bongo' ? 390 : 265; x = taikoHit(v, f, 0.2, 0.06, r, 2); break; }
    case 'kane': x = modal([[920, 1, 0.9], [2150, 0.6, 0.6], [3500, 0.3, 0.4], [930, 0.4, 0.9]], secs(1)); add(x, hp(clickNoise(secs(0.004), r, 0.0008), 3000), 0, 0.4); break;
    case 'rin': { const f = o.f ?? 620; x = modal([[f, 1, 6], [f * 1.003, 0.6, 6], [f * 2.71, 0.45, 3.5], [f * 2.716, 0.3, 3.5], [f * 5.13, 0.15, 1.6]], secs(6.2)); add(x, lp(clickNoise(secs(0.01), r, 0.002), 2000), 0, 0.2); break; }
    case 'bonsho': { x = modal([[64, 0.7, 9], [64.25, 0.5, 9], [129, 1, 7], [129.6, 0.7, 7], [209, 0.55, 5], [312, 0.4, 3.5], [442, 0.25, 2.2], [623, 0.12, 1.4]], secs(9)); add(x, lp(clickNoise(secs(0.12), r, 0.025), 300), 0, 0.6); break; }
    case 'snap': x = bp(clickNoise(secs(0.03), r, 0.004), 2300, 1.2); break;
    case 'clave': x = modal([[2500, 1, 0.06], [6200, 0.2, 0.02]], secs(0.08)); break;
    case 'cym': { const d = o.d ?? 2; const n = secs(d + 1.5); x = white(n, r); hp(x, 3000); lp(x, 11000); const dn = d * SR; for (let i = 0; i < n; i++) x[i] *= i < dn ? (i / dn) ** 2 : Math.exp(-(i - dn) / (0.5 * SR)); scale(x, 0.4); break; }
    default: throw new Error('没有这种打击乐：' + kind);
  }
  return scale(norm(fade(x, 0.0005, 0.01), 0.8), v);
}

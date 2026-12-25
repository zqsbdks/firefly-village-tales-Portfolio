// 合成用的基础信号处理（2026-11-09）：只用 Node 自带功能，不依赖外部包。
// 单声道是 Float32Array，立体声是 {L, R}；采样率 32 kHz。
export const SR = 32000;
export const TAU = Math.PI * 2;

// 可复现的随机数（mulberry32）：同一个种子每次生成的声音一样，重做不改动文件。
export function rng(seed = 1) {
  let a = (Math.imul(seed | 0, 2654435761) ^ 0x9e3779b9) >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
export function hash(s) {
  let h = 2166136261;
  for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619);
  return h >>> 0;
}
export const mtof = (m) => 440 * Math.pow(2, (m - 69) / 12);
export const db = (d) => Math.pow(10, d / 20);
export const todb = (g) => 20 * Math.log10(Math.max(1e-12, g));
export const clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
export const zeros = (n) => new Float32Array(Math.max(1, Math.ceil(n)));
export const secs = (s) => Math.max(1, Math.round(s * SR));

export function add(dst, src, at = 0, gain = 1) {
  at = Math.round(at);
  const i0 = Math.max(0, -at), i1 = Math.min(src.length, dst.length - at);
  for (let i = i0; i < i1; i++) dst[at + i] += src[i] * gain;
  return dst;
}
// 绕回叠加：超出长度的部分接到开头（循环环境声用）
export function addWrap(dst, src, at = 0, gain = 1) {
  const n = dst.length;
  let p = ((Math.round(at) % n) + n) % n;
  for (let i = 0; i < src.length; i++) { dst[p] += src[i] * gain; if (++p >= n) p = 0; }
  return dst;
}
export function panGains(p) { const a = (clamp(p, -1, 1) + 1) * Math.PI / 4; return [Math.cos(a), Math.sin(a)]; }
export function scale(x, g) { for (let i = 0; i < x.length; i++) x[i] *= g; return x; }
export function peak(x) { let p = 0; for (let i = 0; i < x.length; i++) { const a = Math.abs(x[i]); if (a > p) p = a; } return p; }
export function norm(x, to = 1) { const p = peak(x); return p > 0 ? scale(x, to / p) : x; }
export function rms(x, i0 = 0, i1 = x.length) { let s = 0; i0 = Math.max(0, i0); i1 = Math.min(x.length, i1); for (let i = i0; i < i1; i++) s += x[i] * x[i]; return Math.sqrt(s / Math.max(1, i1 - i0)); }
export function concat(...xs) { const n = xs.reduce((a, x) => a + x.length, 0); const o = zeros(n); let p = 0; for (const x of xs) { o.set(x, p); p += x.length; } return o; }
export function slice(x, i0, i1) { return x.slice(Math.max(0, i0), Math.min(x.length, i1)); }

// 两头淡入淡出（防爆音）
export function fade(x, fin = 0.002, fout = 0.01) {
  const a = Math.min(x.length, Math.round(fin * SR)), b = Math.min(x.length, Math.round(fout * SR));
  for (let i = 0; i < a; i++) x[i] *= i / a;
  for (let i = 0; i < b; i++) x[x.length - 1 - i] *= i / b;
  return x;
}
// 包络：起音线性，之后指数衰减（t60 秒降 60 分贝）
export function envAD(n, att, t60) {
  const e = zeros(n), a = Math.max(1, Math.round(att * SR)), d = Math.pow(0.001, 1 / (Math.max(1e-3, t60) * SR));
  let g = 1;
  for (let i = 0; i < n; i++) { if (i < a) e[i] = i / a; else { e[i] = g; g *= d; } }
  return e;
}
export function mul(x, e) { for (let i = 0; i < x.length; i++) x[i] *= e[i] ?? 0; return x; }

// ---------- 滤波 ----------
// RBJ 双二阶：lp hp bp peak ls hs notch
export function biquad(type, fc, q = 0.7071, gdb = 0) {
  fc = clamp(fc, 5, SR * 0.49);
  const w = TAU * fc / SR, cw = Math.cos(w), sw = Math.sin(w), A = Math.pow(10, gdb / 40), al = sw / (2 * q);
  let b0, b1, b2, a0, a1, a2;
  if (type === 'lp') { b0 = (1 - cw) / 2; b1 = 1 - cw; b2 = b0; a0 = 1 + al; a1 = -2 * cw; a2 = 1 - al; }
  else if (type === 'hp') { b0 = (1 + cw) / 2; b1 = -(1 + cw); b2 = b0; a0 = 1 + al; a1 = -2 * cw; a2 = 1 - al; }
  else if (type === 'bp') { b0 = al; b1 = 0; b2 = -al; a0 = 1 + al; a1 = -2 * cw; a2 = 1 - al; }
  else if (type === 'notch') { b0 = 1; b1 = -2 * cw; b2 = 1; a0 = 1 + al; a1 = -2 * cw; a2 = 1 - al; }
  else if (type === 'peak') { b0 = 1 + al * A; b1 = -2 * cw; b2 = 1 - al * A; a0 = 1 + al / A; a1 = -2 * cw; a2 = 1 - al / A; }
  else {
    const sq = 2 * Math.sqrt(A) * al;
    if (type === 'ls') { b0 = A * ((A + 1) - (A - 1) * cw + sq); b1 = 2 * A * ((A - 1) - (A + 1) * cw); b2 = A * ((A + 1) - (A - 1) * cw - sq); a0 = (A + 1) + (A - 1) * cw + sq; a1 = -2 * ((A - 1) + (A + 1) * cw); a2 = (A + 1) + (A - 1) * cw - sq; }
    else { b0 = A * ((A + 1) + (A - 1) * cw + sq); b1 = -2 * A * ((A - 1) + (A + 1) * cw); b2 = A * ((A + 1) + (A - 1) * cw - sq); a0 = (A + 1) - (A - 1) * cw + sq; a1 = 2 * ((A - 1) - (A + 1) * cw); a2 = (A + 1) - (A - 1) * cw - sq; }
  }
  return [b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0];
}
export function filt(x, c, out = x) {
  const [b0, b1, b2, a1, a2] = c;
  let z1 = 0, z2 = 0;
  for (let i = 0; i < x.length; i++) { const v = x[i], y = b0 * v + z1; z1 = b1 * v - a1 * y + z2; z2 = b2 * v - a2 * y; out[i] = y; }
  return out;
}
export const lp = (x, fc, q = 0.7071) => filt(x, biquad('lp', fc, q));
export const hp = (x, fc, q = 0.7071) => filt(x, biquad('hp', fc, q));
export const bp = (x, fc, q = 1) => filt(x, biquad('bp', fc, q));
export const peq = (x, fc, q, g) => filt(x, biquad('peak', fc, q, g));
// 一串均衡：[[频率, Q, 增益分贝], ...]
export function eq(x, bands) { for (const [f, q, g] of bands) filt(x, biquad('peak', f, q, g)); return x; }
export function lp1(x, fc) { const a = 1 - Math.exp(-TAU * fc / SR); let z = 0; for (let i = 0; i < x.length; i++) { z += a * (x[i] - z); x[i] = z; } return x; }
export function dcblock(x, fc = 18) { const R = Math.exp(-TAU * fc / SR); let px = 0, py = 0; for (let i = 0; i < x.length; i++) { const y = x[i] - px + R * py; px = x[i]; py = y; x[i] = y; } return x; }

// 状态变量滤波（TPT 结构，截止频率可以逐点变，不会炸）
export class SVF {
  constructor() { this.ic1 = 0; this.ic2 = 0; this.lp = 0; this.bp = 0; this.hp = 0; this.set(1000, 0.7); }
  set(fc, q) {
    const g = Math.tan(Math.PI * clamp(fc, 10, SR * 0.48) / SR);
    this.k = 1 / q; this.a1 = 1 / (1 + g * (g + this.k)); this.a2 = g * this.a1; this.a3 = g * this.a2;
  }
  tick(x) {
    const v3 = x - this.ic2, v1 = this.a1 * this.ic1 + this.a2 * v3, v2 = this.ic2 + this.a2 * this.ic1 + this.a3 * v3;
    this.ic1 = 2 * v1 - this.ic1; this.ic2 = 2 * v2 - this.ic2;
    this.lp = v2; this.bp = v1; this.hp = x - this.k * v1 - v2;
    return v2;
  }
}

// ---------- 噪声 ----------
export function white(n, r) { const x = zeros(n); for (let i = 0; i < x.length; i++) x[i] = r() * 2 - 1; return x; }
export function pink(n, r) {
  const x = zeros(n); let b0 = 0, b1 = 0, b2 = 0;
  for (let i = 0; i < x.length; i++) { const w = r() * 2 - 1; b0 = 0.99765 * b0 + w * 0.099046; b1 = 0.963 * b1 + w * 0.2965164; b2 = 0.57 * b2 + w * 1.0526913; x[i] = (b0 + b1 + b2 + w * 0.1848) * 0.2; }
  return x;
}
export function brown(n, r) { const x = zeros(n); let z = 0; for (let i = 0; i < x.length; i++) { z = (z + 0.02 * (r() * 2 - 1)) * 0.998; x[i] = z * 3; } return x; }

// ---------- 振荡 ----------
// 一组衰减的正弦（模态合成）：[[频率, 振幅, t60, 相位?], ...]；钟、木琴、鼓皮、木头都用它
export function modal(modes, n) {
  const out = zeros(n);
  for (const md of modes) {
    const [f, a, t60] = md, ph = md[3] ?? 0;
    if (!(f > 0) || f >= SR * 0.47 || !a) continue;
    const w = TAU * f / SR, c = Math.cos(w), s = Math.sin(w), d = Math.pow(0.001, 1 / (Math.max(1e-3, t60) * SR));
    let x = Math.cos(ph) * a, y = Math.sin(ph) * a;
    const m = Math.min(out.length, Math.ceil(t60 * 1.15 * SR));
    for (let i = 0; i < m; i++) { out[i] += y; const nx = (x * c - y * s) * d; y = (x * s + y * c) * d; x = nx; }
  }
  return out;
}
// 频率随时间变的正弦：fn(t) 返回频率
export function sweep(n, fn, amp = null) {
  const out = zeros(n); let ph = 0;
  for (let i = 0; i < out.length; i++) { ph += TAU * fn(i / SR) / SR; out[i] = Math.sin(ph) * (amp ? amp(i / SR) : 1); }
  return out;
}
// 带限锯齿波的修正（PolyBLEP）
export function blep(t, dt) {
  if (t < dt) { t /= dt; return t + t - t * t - 1; }
  if (t > 1 - dt) { t = (t - 1) / dt; return t * t + t + t + 1; }
  return 0;
}

// ---------- FFT 与卷积混响 ----------
export function fft(re, im, inv = false) {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) {
    let bit = n >> 1;
    for (; j & bit; bit >>= 1) j ^= bit;
    j ^= bit;
    if (i < j) { let t = re[i]; re[i] = re[j]; re[j] = t; t = im[i]; im[i] = im[j]; im[j] = t; }
  }
  for (let len = 2; len <= n; len <<= 1) {
    const ang = (inv ? 2 : -2) * Math.PI / len, wr = Math.cos(ang), wi = Math.sin(ang), h = len >> 1;
    for (let i = 0; i < n; i += len) {
      let cr = 1, ci = 0;
      for (let j = 0; j < h; j++) {
        const a = i + j, b = a + h;
        const tr = re[b] * cr - im[b] * ci, ti = re[b] * ci + im[b] * cr;
        re[b] = re[a] - tr; im[b] = im[a] - ti; re[a] += tr; im[a] += ti;
        const nr = cr * wr - ci * wi; ci = cr * wi + ci * wr; cr = nr;
      }
    }
  }
  if (inv) for (let i = 0; i < n; i++) { re[i] /= n; im[i] /= n; }
}
// 立体声卷积（左进左出、右进右出，两路装进一次复数 FFT），输出长度 = 输入 + 冲激响应
export function convolve2(inL, inR, irL, irR) {
  const M = Math.max(irL.length, irR.length);
  let N = 1; while (N < M * 2) N <<= 1;
  const B = N - M + 1, outLen = inL.length + M;
  const hl = [new Float64Array(N), new Float64Array(N)], hr = [new Float64Array(N), new Float64Array(N)];
  hl[0].set(irL); fft(hl[0], hl[1]); hr[0].set(irR); fft(hr[0], hr[1]);
  const L = zeros(outLen), R = zeros(outLen);
  const zr = new Float64Array(N), zi = new Float64Array(N), wr = new Float64Array(N), wi = new Float64Array(N);
  for (let st = 0; st < inL.length; st += B) {
    zr.fill(0); zi.fill(0);
    const en = Math.min(st + B, inL.length);
    let any = false;
    for (let i = st; i < en; i++) { zr[i - st] = inL[i]; zi[i - st] = inR[i]; if (inL[i] !== 0 || inR[i] !== 0) any = true; }
    if (!any) continue;
    fft(zr, zi);
    for (let k = 0; k < N; k++) {
      const m = (N - k) & (N - 1), a = zr[k], b = zi[k], c = zr[m], d = zi[m];
      const xr = (a + c) / 2, xi = (b - d) / 2, yr = (b + d) / 2, yi = (c - a) / 2;
      wr[k] = xr * hl[0][k] - xi * hl[1][k] - (yr * hr[1][k] + yi * hr[0][k]);
      wi[k] = xr * hl[1][k] + xi * hl[0][k] + yr * hr[0][k] - yi * hr[1][k];
    }
    fft(wr, wi, true);
    for (let i = 0; i < N; i++) { const o = st + i; if (o >= outLen) break; L[o] += wr[i]; R[o] += wi[i]; }
  }
  return { L, R };
}
// 合成冲激响应：分频段按不同时间衰减的噪声（高频衰减快）、预延迟、几次早期反射，左右不相关
export const SPACES = {
  hall: { rt: 2.4, pre: 0.026, damp: 0.5, er: 0.35 },
  room: { rt: 0.75, pre: 0.007, damp: 0.7, er: 0.5 },
  plate: { rt: 1.7, pre: 0.01, damp: 0.3, er: 0.15 },
  temple: { rt: 3.1, pre: 0.035, damp: 0.62, er: 0.45 },
  cave: { rt: 4.4, pre: 0.05, damp: 0.55, er: 0.8 },
  open: { rt: 1.1, pre: 0.02, damp: 0.75, er: 0.3 },
};
export function makeIR(sp, seed = 3) {
  const { rt, pre, damp, er } = sp;
  const len = Math.ceil((pre + rt * 1.15) * SR), out = [];
  for (let ch = 0; ch < 2; ch++) {
    const r = rng(seed * 31 + ch * 977);
    const nz = zeros(len);
    for (let i = 0; i < len; i++) nz[i] = (r() + r() + r() - 1.5) * 1.15;
    const low = lp(Float32Array.from(nz), 300), high = hp(Float32Array.from(nz), 3500);
    const rtl = rt * 1.15, rtm = rt, rth = rt * (0.25 + 0.55 * (1 - damp));
    const dl = Math.pow(0.001, 1 / (rtl * SR)), dm = Math.pow(0.001, 1 / (rtm * SR)), dh = Math.pow(0.001, 1 / (rth * SR));
    const ir = zeros(len), p0 = Math.round(pre * SR), ramp = Math.round(0.018 * SR);
    let gl = 1, gm = 1, gh = 1;
    for (let i = p0; i < len; i++) {
      const v = nz[i], l = low[i], h = high[i], m = v - l - h;
      const on = i - p0 < ramp ? (i - p0) / ramp : 1;
      ir[i] = (l * gl * 0.9 + m * gm + h * gh * 0.8) * on;
      gl *= dl; gm *= dm; gh *= dh;
    }
    // 早期反射
    for (let k = 0; k < 9; k++) {
      const t = pre * 0.4 + r() * (0.012 + pre * 1.8 + 0.03), at = Math.round(t * SR);
      if (at < len) ir[at] += (r() < 0.5 ? -1 : 1) * er * (0.4 + r() * 0.6) * Math.exp(-t * 6);
    }
    lp(ir, 12000);
    let e = 0; for (let i = 0; i < len; i++) e += ir[i] * ir[i];
    scale(ir, 1 / Math.sqrt(e * 0.6));
    out.push(ir);
  }
  return out;
}
const irCache = new Map();
export function reverb(L, R, space = 'hall') {
  if (!irCache.has(space)) irCache.set(space, makeIR(SPACES[space] || SPACES.hall, hash(space) % 1000));
  const [irL, irR] = irCache.get(space);
  return convolve2(L, R, irL, irR);
}

// ---------- 总线：压缩、限幅、响度 ----------
export function compress(L, R, { thr = -20, ratio = 2, att = 0.015, rel = 0.25, knee = 6 } = {}) {
  const ap = Math.exp(-1 / (0.01 * SR)), aa = Math.exp(-1 / (att * SR)), ar = Math.exp(-1 / (rel * SR));
  let p = 0, gr = 0;
  for (let i = 0; i < L.length; i++) {
    p = ap * p + (1 - ap) * (L[i] * L[i] + R[i] * R[i]) * 0.5;
    const lv = 10 * Math.log10(p + 1e-12);
    const o = lv - thr;
    let want = 0;
    if (o > knee / 2) want = o * (1 - 1 / ratio);
    else if (o > -knee / 2) want = (1 - 1 / ratio) * (o + knee / 2) ** 2 / (2 * knee);
    gr = want > gr ? aa * gr + (1 - aa) * want : ar * gr + (1 - ar) * want;
    const g = Math.pow(10, -gr / 20);
    L[i] *= g; R[i] *= g;
  }
}
// 前瞻限幅：每点取后面一小段里需要的最小增益，再做滑动平均，峰值到来时增益已经降好
export function limit(L, R, ceilDb = -1, look = 0.004, rel = 0.12) {
  const c = db(ceilDb), n = L.length, W = Math.max(1, Math.round(look * SR));
  const need = new Float32Array(n);
  for (let i = 0; i < n; i++) { const a = Math.max(Math.abs(L[i]), Math.abs(R[i])); need[i] = a > c ? c / a : 1; }
  const m = new Float32Array(n), dq = new Int32Array(n + W + 1);
  let h = 0, t = 0;
  for (let i = n - 1; i >= 0; i--) {
    while (t > h && need[dq[t - 1]] >= need[i]) t--;
    dq[t++] = i;
    while (dq[h] > i + W) h++;
    m[i] = need[dq[h]];
  }
  const ar = Math.exp(-1 / (rel * SR));
  let g = 1;
  for (let i = 0; i < n; i++) { g = m[i] < g ? m[i] : ar * g + (1 - ar) * m[i]; if (g > m[i]) g = m[i]; m[i] = g; }
  let acc = 0; const buf = new Float32Array(W);
  for (let i = 0; i < W; i++) buf[i] = 1;
  acc = W;
  for (let i = 0; i < n; i++) {
    acc += m[i] - buf[i % W]; buf[i % W] = m[i];
    const gg = acc / W;  // 窗口里每个值都不大于这一点需要的增益，平均也不大于
    L[i] *= gg; R[i] *= gg;
  }
}
// ITU-R BS.1770 响度（LUFS），K 计权按 32 kHz 重算系数
function kweight(x) {
  const fs = SR;
  let K = Math.tan(Math.PI * 1681.974450955533 / fs), Q = 0.7071752369554196, G = 3.999843853973347;
  const Vh = Math.pow(10, G / 20), Vb = Math.pow(Vh, 0.4996667741545416);
  let a0 = 1 + K / Q + K * K;
  const s1 = [(Vh + Vb * K / Q + K * K) / a0, 2 * (K * K - Vh) / a0, (Vh - Vb * K / Q + K * K) / a0, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0];
  K = Math.tan(Math.PI * 38.13547087602444 / fs); Q = 0.5003270373238773; a0 = 1 + K / Q + K * K;
  const s2 = [1, -2, 1, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0];
  const y = Float32Array.from(x);
  filt(y, s1); filt(y, s2);
  return y;
}
export function lufs(chans) {
  const ks = chans.map(kweight), n = ks[0].length, blk = Math.round(0.4 * SR), hop = Math.round(0.1 * SR);
  const z = [];
  for (let s = 0; s + blk <= n; s += hop) {
    let sum = 0;
    for (const k of ks) { let e = 0; for (let i = s; i < s + blk; i++) e += k[i] * k[i]; sum += e / blk; }
    z.push(sum);
  }
  if (!z.length) { let sum = 0; for (const k of ks) { let e = 0; for (let i = 0; i < n; i++) e += k[i] * k[i]; sum += e / Math.max(1, n); } z.push(sum); }
  const L = (p) => -0.691 + 10 * Math.log10(p + 1e-15);
  let g = z.filter((p) => L(p) > -70);
  if (!g.length) return -70;
  const rel = L(g.reduce((a, b) => a + b, 0) / g.length) - 10;
  g = g.filter((p) => L(p) > rel);
  return L(g.reduce((a, b) => a + b, 0) / g.length);
}

// ---------- 写 WAV（16 位，TPDF 抖动） ----------
export function wavBytes(chans, seed = 1) {
  const nch = chans.length, n = chans[0].length, r = rng(seed);
  const b = Buffer.alloc(44 + n * nch * 2);
  b.write('RIFF', 0); b.writeUInt32LE(36 + n * nch * 2, 4); b.write('WAVE', 8); b.write('fmt ', 12);
  b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(nch, 22); b.writeUInt32LE(SR, 24);
  b.writeUInt32LE(SR * nch * 2, 28); b.writeUInt16LE(nch * 2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(n * nch * 2, 40);
  let o = 44;
  for (let i = 0; i < n; i++) for (let c = 0; c < nch; c++) {
    const v = Math.round(clamp(chans[c][i], -1, 1) * 32767 + (r() - r()));
    b.writeInt16LE(clamp(v, -32768, 32767), o); o += 2;
  }
  return b;
}

// ---------- 检查：峰值、响度、削波、直流、频段、循环接缝、头尾 ----------
export function analyze(chans, { loop = false, loopStart = 0 } = {}) {
  const n = chans[0].length, res = { seconds: +(n / SR).toFixed(2) };
  let pk = 0, clip = 0, dc = 0;
  for (const x of chans) for (let i = 0; i < n; i++) { const a = Math.abs(x[i]); if (a > pk) pk = a; if (a >= 0.999) clip++; dc += x[i]; }
  res.peak = +todb(pk).toFixed(1); res.clip = clip; res.dc = +(dc / (n * chans.length)).toFixed(5);
  res.lufs = +lufs(chans).toFixed(1);
  if (chans.length === 2) {
    let sl = 0, sr = 0, sx = 0;
    for (let i = 0; i < n; i++) { sl += chans[0][i] ** 2; sr += chans[1][i] ** 2; sx += chans[0][i] * chans[1][i]; }
    res.corr = +(sx / Math.sqrt(sl * sr + 1e-12)).toFixed(2);
  }
  // 频段占比（20-120 / 120-500 / 500-2k / 2k-6k / 6k 以上）
  const N = 4096, mono = zeros(n);
  for (const x of chans) for (let i = 0; i < n; i++) mono[i] += x[i] / chans.length;
  const edges = [20, 120, 500, 2000, 6000, SR / 2], band = [0, 0, 0, 0, 0];
  const segs = Math.max(1, Math.min(48, Math.floor(n / N)));
  const step = n > N ? Math.floor((n - N) / segs) : 0;
  for (let s = 0; s < segs; s++) {
    const re = new Float64Array(N), im = new Float64Array(N);
    for (let i = 0; i < N && s * step + i < n; i++) re[i] = mono[s * step + i] * (0.5 - 0.5 * Math.cos(TAU * i / N));
    fft(re, im);
    for (let k = 1; k < N / 2; k++) {
      const f = k * SR / N, p = re[k] * re[k] + im[k] * im[k];
      for (let b = 0; b < 5; b++) if (f >= edges[b] && f < edges[b + 1]) { band[b] += p; break; }
    }
  }
  const tot = band.reduce((a, b) => a + b, 0) || 1;
  res.bands = band.map((b) => Math.round(100 * b / tot));
  const w = Math.round(0.01 * SR);
  if (loop) {
    // 接缝：末尾到开头的跳变，相对于平时相邻两点的差；首尾 10 毫秒的响度差
    let jump = 0, avg = 0;
    const s0 = Math.round(loopStart * SR);  // 带引子的循环曲：尾巴接到引子后面
    for (const x of chans) { jump = Math.max(jump, Math.abs(x[s0] - x[n - 1])); for (let i = 1; i < n; i += 7) avg += Math.abs(x[i] - x[i - 1]); }
    avg /= (n / 7) * chans.length;
    res.seamJump = +(jump / (avg + 1e-9)).toFixed(2);
    res.seamDb = +(todb(rms(mono, s0, s0 + w * 5) + 1e-9) - todb(rms(mono, n - w * 5, n) + 1e-9)).toFixed(1);
  } else {
    let head = 0; const th = pk * 0.01;
    while (head < n && Math.abs(mono[head]) < th) head++;
    res.headMs = Math.round(head / SR * 1000);
    res.tailDb = +todb(rms(mono, n - w * 5, n) + 1e-9).toFixed(1);
  }
  return res;
}

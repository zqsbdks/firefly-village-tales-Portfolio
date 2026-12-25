// 音效和环境声（2026-11-09 重做，原创合成）。音效单声道、按峰值归一（脚步、界面声做得轻，碰撞声做得响）；
// 环境声立体声循环（事件绕回叠加、连续底噪首尾交叉淡化，接缝不断），按响度归一。
import { SR, TAU, rng, hash, zeros, secs, add, addWrap, scale, fade, lp, hp, bp, eq, white, pink, brown, modal, db, clamp, lufs, limit, reverb, dcblock, SVF, blep, panGains, peak, rms } from './dsp.mjs';
import * as I from './inst.mjs';

// ---------- 小工具 ----------
const at = (t) => Math.round(t * SR);
function mix(len, parts) { const x = zeros(secs(len)); for (const [b, t, g = 1] of parts) add(x, b, at(t), g); return x; }
// 噪声短脉冲：起音 a 秒、指数衰减时间常数 d 秒，高通 lo、低通 hi
function burst(r, len, a, d, lo, hi) {
  const n = secs(len), x = white(n, r);
  for (let i = 0; i < n; i++) { const t = i / SR; x[i] *= t < a ? t / a : Math.exp(-(t - a) / d); }
  if (lo) hp(x, lo); if (hi) lp(x, hi);
  return x;
}
// 颗粒：很多极短的噪声粒（沙沙、碎石、雪、纸、碎土）
function grains(r, len, { rate = 200, g = 0.004, lo = 2000, hi = 8000, shape = (u) => 1 - u } = {}) {
  const n = secs(len), x = zeros(n), gn = Math.max(4, secs(g)), cnt = Math.round(rate * len);
  for (let k = 0; k < cnt; k++) {
    const p = Math.floor(r() * Math.max(1, n - gn)), a = shape(p / n) * (0.3 + 0.7 * r()), s = r() < 0.5 ? -1 : 1;
    for (let i = 0; i < gn; i++) x[p + i] += s * (r() * 2 - 1) * a * Math.exp(-i / (gn / 3));
  }
  hp(x, lo); lp(x, hi);
  return x;
}
// 水泡：频率往上扬、很快衰减的正弦
function bubble(f, dur = 0.02, rise = 0.4) {
  const n = secs(dur * 4), x = zeros(n);
  let ph = 0;
  for (let i = 0; i < n; i++) { const t = i / SR; ph += TAU * f * (1 + rise * t / dur) / SR; x[i] = Math.sin(ph) * Math.exp(-t / dur) * Math.min(1, t / 0.0008); }
  return x;
}
function bubbles(r, len, rate, fLo, fHi, dLo = 0.006, dHi = 0.025, shape = () => 1) {
  const x = zeros(secs(len + dHi * 4));
  const cnt = Math.round(rate * len);
  for (let k = 0; k < cnt; k++) { const t = r() * len, f = fLo * Math.pow(fHi / fLo, r()); add(x, bubble(f, dLo + (dHi - dLo) * r(), 0.2 + r() * 0.6), at(t), (0.4 + 0.6 * r()) * shape(t / len) * Math.sqrt(1000 / f)); }
  return x;
}
// “呼”的一下：带通中心从 f0 滑到 f1
function whoosh(r, len, f0, f1, q = 1.2, pk = 0.5) {
  const n = secs(len), x = white(n, r), out = zeros(n), f = new SVF();
  for (let i = 0; i < n; i++) {
    const u = i / n;
    if ((i & 15) === 0) f.set(f0 * Math.pow(f1 / f0, u), q);
    f.tick(x[i]);
    const e = u < pk ? u / pk : (1 - u) / (1 - pk);
    out[i] = f.bp * e * e;
  }
  return out;
}
// 低沉的“咚”：音高往下滑的正弦，加一点闷响的噪声
function thump(r, f0, f1, dur) {
  const n = secs(dur * 5), x = zeros(n);
  let ph = 0;
  for (let i = 0; i < n; i++) { const t = i / SR; ph += TAU * (f1 + (f0 - f1) * Math.exp(-t / (dur * 0.6))) / SR; x[i] = Math.sin(ph) * Math.exp(-t / dur); }
  add(x, burst(r, 0.05, 0.001, 0.008, 0, 600), 0, 0.35);
  return x;
}
const knock = (modes, len) => modal(modes, secs(len));
// 共振峰的“嗓子”：锯齿波过几个带通（元音）。f0(u) 音高、amp(u) 音量、fm(u) → [[频率, Q, 增益], ...]
function voice(r, len, f0, amp, fm, { jitter = 0.012, noise = 0.06 } = {}) {
  const n = secs(len), out = zeros(n);
  let cur = fm(0);
  const fs = cur.map(() => new SVF());
  let ph = 0;
  for (let i = 0; i < n; i++) {
    const u = i / n, a = amp(u);
    if ((i & 31) === 0) { cur = fm(u); cur.forEach(([f, q], k) => fs[k].set(f, q)); }
    const f = f0(u) * (1 + jitter * (r() - 0.5)), dt = f / SR;
    ph += dt; if (ph >= 1) ph -= 1;
    const s = (2 * ph - 1 - blep(ph, dt)) * a + (r() * 2 - 1) * noise * a;
    let y = 0;
    for (let k = 0; k < fs.length; k++) { fs[k].tick(s); y += fs[k].bp * cur[k][2]; }
    out[i] = y;
  }
  return out;
}
const lerp = (pts) => (u) => { let i = 0; while (i < pts.length - 2 && pts[i + 1][0] < u) i++; const [u0, a] = pts[i], [u1, b] = pts[i + 1]; return a + (b - a) * clamp((u - u0) / (u1 - u0), 0, 1); };
const envAR = (a, r0) => (u) => Math.min(1, u / a) * Math.min(1, (1 - u) / r0);
// 鸟叫：一段音高曲线的正弦（带一点二次谐波）
function chirp(len, f, amp, h2 = 0.12) {
  const n = secs(len), x = zeros(n);
  let ph = 0;
  for (let i = 0; i < n; i++) { const u = i / n; ph += TAU * f(u) / SR; x[i] = (Math.sin(ph) + h2 * Math.sin(2 * ph)) * amp(u); }
  return x;
}
const hump = (u) => Math.sin(Math.PI * clamp(u, 0, 1));

// 变体（2026-11-11 主管定）：常响的音效做 3 个变体（<名字>_1～_3，连原来那个共 4 个），播放端轮着挑、不连着挑同一个。
// 写法：把声音写成 <名字>_v(r, q)，q 是音高比例（原来那个 q=1，文件不变），随机成分跟着各自编号的种子变。
// 音效：峰值 pk 分贝
const SFXDEF = {};
// o.squash（分贝，2026-11-11）：瞬态太尖、峰值顶住响度上不去的，先把峰值压掉这么多（限幅），再按峰值归一
function S(id, pk, fn, o = {}) { SFXDEF[id] = () => { const r = rng(hash(id)); const x = fn(r); dcblock(x, 20); fade(x, 0.001, 0.02); if (o.squash) { const p0 = peak(x); if (p0 > 0) { scale(x, 1 / p0); limit(x, Float32Array.from(x), -o.squash, 0.001, 0.008); } } const p = peak(x); return p > 0 ? scale(x, db(pk) / p) : x; }; }

// ---------- 脚步 ----------
function step(kind, r, v) {
  const toe = 0.055 + r() * 0.03, g2 = 0.45 + r() * 0.2;
  const one = (g) => {
    switch (kind) {
      case 'grass': return mix(0.25, [[burst(r, 0.06, 0.002, 0.012, 0, 400), 0, 0.5 * g], [grains(r, 0.16, { rate: 420, g: 0.003, lo: 2200, hi: 9000, shape: (u) => (1 - u) ** 1.5 }), 0.004, g]]);
      case 'dirt': return mix(0.2, [[burst(r, 0.06, 0.002, 0.014, 60, 500), 0, g], [grains(r, 0.08, { rate: 250, g: 0.003, lo: 900, hi: 3500 }), 0.003, 0.5 * g]]);
      case 'stone': return mix(0.15, [[burst(r, 0.006, 0.0003, 0.0012, 1500, 9000), 0, 0.8 * g], [knock([[1150 + r() * 300, 0.5, 0.04], [2400 + r() * 400, 0.3, 0.025], [3700, 0.15, 0.015]], 0.06), 0, g], [grains(r, 0.05, { rate: 200, lo: 2500, hi: 8000 }), 0.004, 0.25 * g]]);
      case 'wood': return mix(0.2, [[knock([[165 + r() * 20, 1, 0.1], [410 + r() * 30, 0.55, 0.07], [905, 0.3, 0.04], [1700, 0.12, 0.025]], 0.14), 0, g], [burst(r, 0.006, 0.0003, 0.001, 2000, 8000), 0, 0.35 * g]]);
      case 'snow': return mix(0.3, [[burst(r, 0.05, 0.004, 0.015, 0, 300), 0, 0.4 * g], [grains(r, 0.2, { rate: 650, g: 0.0025, lo: 900, hi: 5000, shape: (u) => hump(Math.min(1, u * 1.6)) }), 0.01, g]]);
      case 'sand': return mix(0.25, [[burst(r, 0.16, 0.03, 0.04, 500, 3500), 0, 0.6 * g], [grains(r, 0.12, { rate: 300, g: 0.002, lo: 2500, hi: 7000 }), 0.01, 0.4 * g]]);
    }
  };
  return mix(0.4, [[one(1), 0], [one(g2), toe]]);
}
for (const k of ['grass', 'dirt', 'stone', 'wood', 'snow', 'sand']) for (let i = 0; i < 3; i++) S(`step_${k}_${i}`, k === 'stone' || k === 'wood' ? -15 : -14, (r) => step(k, r));
S('step_water', -12, (r) => mix(0.5, [[burst(r, 0.2, 0.004, 0.05, 400, 3000), 0, 0.7], [bubbles(r, 0.25, 60, 350, 1400), 0.02, 0.9], [burst(r, 0.3, 0.05, 0.08, 800, 2500), 0.08, 0.3]]));

// ---------- 农活 ----------
const hoe_dig_v = (r, q = 1) => mix(0.6, [[whoosh(r, 0.13, 500 * q, 1400 * q, 1.4, 0.8), 0, 0.25], [thump(r, 140 * q, 60 * q, 0.05), 0.12, 1], [burst(r, 0.02, 0.0005, 0.004, 800, 6000), 0.12, 0.4], [grains(r, 0.32, { rate: 380, g: 0.004, lo: 500, hi: 3000, shape: (u) => (1 - u) ** 2 }), 0.125, 0.8]]);
S('hoe_dig', -5, (r) => hoe_dig_v(r));
S('hoe_dig_1', -5, (r) => hoe_dig_v(r, 1.07));
S('hoe_dig_2', -5, (r) => hoe_dig_v(r, 0.94));
S('hoe_dig_3', -5, (r) => hoe_dig_v(r, 1.03));
S('seed_sow', -10, (r) => { const x = zeros(secs(0.5)); for (let k = 0; k < 16; k++) add(x, burst(r, 0.006, 0.0002, 0.0009, 2500, 9000), at(0.02 + r() * 0.3), 0.4 + 0.6 * r()); add(x, burst(r, 0.08, 0.004, 0.02, 80, 600), at(0.3), 0.5); return x; });
const water_pour_v = (r, q = 1) => { const len = 0.95, x = mix(len + 0.2, [[bubbles(r, len, 260, 500 * q, 2600 * q, 0.004, 0.015, (u) => hump(u) ** 0.5), 0, 1], [grains(r, len, { rate: 500, g: 0.002, lo: 1500, hi: 6000, shape: (u) => hump(u) }), 0, 0.5]]); const st = burst(r, len, 0.08, 1, 900 * q, 4500 * q); for (let i = 0; i < st.length; i++) st[i] *= hump(i / st.length) * (0.7 + 0.3 * Math.sin(i / SR * 37)); return add(x, st, 0, 0.35); };
S('water_pour', -8, (r) => water_pour_v(r));
S('water_pour_1', -8, (r) => water_pour_v(r, 1.07));
S('water_pour_2', -8, (r) => water_pour_v(r, 0.94));
S('water_pour_3', -8, (r) => water_pour_v(r, 1.03));
S('water_refill', -8, (r) => { const len = 1.1, x = zeros(secs(len + 0.2)); for (let k = 0; k < 140; k++) { const t = r() * len, u = t / len; add(x, bubble(260 + 900 * u + r() * 200, 0.008 + r() * 0.02, 0.5), at(t), 0.4 + 0.6 * r()); } add(x, burst(r, len, 0.05, 1, 300, 1500), 0, 0.25); return x; });
const harvest_pop_v = (r, q = 1) => mix(0.5, [[grains(r, 0.18, { rate: 300, lo: 2000, hi: 8000 }), 0, 0.6], [chirp(0.05, (u) => (320 - 200 * u) * q, (u) => Math.exp(-u * 3)), 0.12, 1], [grains(r, 0.2, { rate: 200, lo: 600, hi: 2500 }), 0.14, 0.5]]);
S('harvest_pop', -6, (r) => harvest_pop_v(r));
S('harvest_pop_1', -6, (r) => harvest_pop_v(r, 1.07));
S('harvest_pop_2', -6, (r) => harvest_pop_v(r, 0.94));
S('harvest_pop_3', -6, (r) => harvest_pop_v(r, 1.03));
S('fertilize', -8, (r) => mix(0.6, [[grains(r, 0.4, { rate: 500, g: 0.002, lo: 3000, hi: 10000, shape: hump }), 0, 0.8], [burst(r, 0.08, 0.004, 0.02, 60, 500), 0.32, 0.6]]));
const grass_cut_v = (r, q = 1) => mix(0.35, [[whoosh(r, 0.16, 1200 * q, 4500 * q, 1.5, 0.7), 0, 0.6], [grains(r, 0.09, { rate: 900, g: 0.0018, lo: 3000, hi: 10000 }), 0.1, 1]]);
S('grass_cut', -6, (r) => grass_cut_v(r));
S('grass_cut_1', -6, (r) => grass_cut_v(r, 1.07));
S('grass_cut_2', -6, (r) => grass_cut_v(r, 0.94));
S('grass_cut_3', -6, (r) => grass_cut_v(r, 1.03));
S('tool_swing', -10, (r) => whoosh(r, 0.26, 350, 1300, 1.1, 0.6));
const item_pickup_v = (r, q = 1) => mix(0.8, [[I.marimba(q > 1.05 ? 84 : q < 0.95 ? 79 : q > 1 ? 88 : 84, 0.2, 0.7), 0, 1], [I.marimba(q > 1.05 ? 88 : q < 0.95 ? 84 : 91, 0.2, 0.7), 0.06, 0.9]]);
S('item_pickup', -9, (r) => item_pickup_v(r));
S('item_pickup_1', -9, (r) => item_pickup_v(r, 1.07));
S('item_pickup_2', -9, (r) => item_pickup_v(r, 0.94));
S('item_pickup_3', -9, (r) => item_pickup_v(r, 1.03));

// ---------- 伐木采石 ----------
const woodHit = (r, q = 1) => knock([[(210 + r() * 30) * q, 1, 0.12], [(520 + r() * 40) * q, 0.6, 0.08], [1240 * q, 0.35, 0.05], [2450 * q, 0.2, 0.03]], 0.16);
const axe_chop_v = (r, q = 1) => mix(0.45, [[burst(r, 0.01, 0.0003, 0.0015, 1500, 10000), 0, 0.7], [woodHit(r, q), 0, 1], [burst(r, 0.05, 0.001, 0.008, 1200 * q, 4500 * q), 0.004, 0.5], [grains(r, 0.18, { rate: 160, lo: 1500, hi: 6000 }), 0.02, 0.4]]);
S('axe_chop', -4, (r) => axe_chop_v(r));
S('axe_chop_1', -4, (r) => axe_chop_v(r, 1.07));
S('axe_chop_2', -4, (r) => axe_chop_v(r, 0.94));
S('axe_chop_3', -4, (r) => axe_chop_v(r, 1.03));
S('tree_fall', -3, (r) => {
  const creak = zeros(secs(0.9)), f = new SVF(), nz = white(creak.length, r);
  for (let i = 0; i < creak.length; i++) { const u = i / creak.length; if ((i & 15) === 0) f.set(320 + 260 * u + 40 * Math.sin(i / SR * 23), 9); f.tick(nz[i] * (1 + Math.sin(i / SR * 160))); creak[i] = f.bp * hump(u) ** 0.5; }
  return mix(3.2, [[creak, 0, 0.6], [burst(r, 0.12, 0.0005, 0.02, 600, 9000), 0.85, 1], [woodHit(r), 0.85, 0.7], [whoosh(r, 0.7, 600, 2500, 0.8, 0.6), 0.9, 0.35], [grains(r, 0.8, { rate: 300, lo: 2000, hi: 8000 }), 0.95, 0.4],
    [thump(r, 75, 38, 0.25), 1.6, 1], [grains(r, 0.6, { rate: 250, lo: 400, hi: 2500 }), 1.62, 0.6], [grains(r, 1.4, { rate: 120, lo: 2500, hi: 8000, shape: (u) => (1 - u) ** 2 }), 1.7, 0.35]]);
});
S('stump_break', -4, (r) => mix(0.9, [[burst(r, 0.08, 0.0005, 0.015, 500, 8000), 0, 1], [woodHit(r), 0, 0.8], [thump(r, 110, 55, 0.08), 0.02, 0.8], [grains(r, 0.5, { rate: 260, lo: 700, hi: 4000 }), 0.03, 0.6]]));
const pick_stone_v = (r, q = 1) => mix(0.4, [[knock([[(2280 + r() * 200) * q, 1, 0.12], [3720 * q, 0.55, 0.09], [5130 * q, 0.32, 0.06], [6900 * q, 0.15, 0.04]], 0.15), 0, 0.8], [burst(r, 0.05, 0.0005, 0.008, 150, 900), 0, 0.7], [grains(r, 0.12, { rate: 200, lo: 2500, hi: 9000 }), 0.005, 0.4]]);
S('pick_stone', -5, (r) => pick_stone_v(r));
S('pick_stone_1', -5, (r) => pick_stone_v(r, 1.07));
S('pick_stone_2', -5, (r) => pick_stone_v(r, 0.94));
S('pick_stone_3', -5, (r) => pick_stone_v(r, 1.03));
const crunch = (r, len = 0.7) => mix(len + 0.2, [[burst(r, 0.06, 0.0005, 0.012, 300, 9000), 0, 1], [burst(r, 0.05, 0.0005, 0.01, 400, 7000), 0.035, 0.7], [thump(r, 120, 50, 0.07), 0, 0.9], [grains(r, len, { rate: 320, g: 0.004, lo: 500, hi: 6000, shape: (u) => (1 - u) ** 1.5 }), 0.03, 0.8]]);
S('stone_break', -3, (r) => crunch(r));
S('ore_break', -3, (r) => { const x = crunch(r); for (let k = 0; k < 5; k++) { const f = 3000 + r() * 3000; add(x, knock([[f, 1, 0.25], [f * 1.51, 0.5, 0.15]], 0.3), at(0.03 + r() * 0.25), 0.18); } return x; });
S('stone_lift', -6, (r) => { const sc = burst(r, 0.4, 0.06, 0.2, 150, 900); for (let i = 0; i < sc.length; i++) sc[i] *= 1 + 0.6 * Math.sin(i / SR * 70); return mix(0.8, [[sc, 0, 0.8], [grains(r, 0.35, { rate: 150, lo: 800, hi: 4000 }), 0.02, 0.4], [thump(r, 100, 55, 0.07), 0.42, 1]]); });
S('leaves_rustle', -8, (r) => grains(r, 0.55, { rate: 700, g: 0.003, lo: 1800, hi: 9000, shape: (u) => hump(u) }));
S('grass_rustle', -9, (r) => grains(r, 0.45, { rate: 500, g: 0.0035, lo: 1400, hi: 7000, shape: (u) => hump(u) }));
S('puddle_splash', -7, (r) => mix(0.45, [[burst(r, 0.12, 0.002, 0.03, 500, 3500), 0, 0.7], [bubbles(r, 0.15, 70, 400, 1600), 0.01, 0.9]]));
S('splash', -4, (r) => mix(0.9, [[burst(r, 0.2, 0.002, 0.05, 250, 4000), 0, 1], [bubbles(r, 0.4, 90, 250, 1500, 0.008, 0.04), 0.02, 1], [burst(r, 0.5, 0.05, 0.15, 900, 3000), 0.1, 0.3]]));

// ---------- 钓鱼、捉虫、斗虫 ----------
const ratchet = (r, len, rate0, rate1) => { const x = zeros(secs(len + 0.05)); let t = 0; while (t < len) { add(x, knock([[3100 + r() * 300, 1, 0.012], [5200, 0.5, 0.008]], 0.02), at(t), 0.6 + 0.4 * r()); t += 1 / (rate0 + (rate1 - rate0) * t / len); } return x; };
S('rod_cast', -6, (r) => mix(1, [[whoosh(r, 0.32, 400, 2200, 1.2, 0.55), 0, 0.9], [chirp(0.45, (u) => 1500 + 1600 * u, (u) => hump(u) * 0.15), 0.15, 1], [ratchet(r, 0.45, 40, 8), 0.2, 0.35]]));
S('reel', -9, (r) => ratchet(r, 0.6, 26, 26));
// 钓鱼打磨（2026-11-11）：抛竿“嗖”、浮漂落水“扑通”、试探轻点水、咬钩急响、收线（程序按张力变调）、断线前警告、断线“嘣”、出水“哗啦”、空钩甩回、挣扎溅水。
S('fish_cast', -5, (r) => mix(0.7, [[whoosh(r, 0.24, 700, 4200, 1.6, 0.35), 0, 1], [chirp(0.3, (u) => 2400 + 2200 * u, (u) => (1 - u) * 0.12), 0.08, 1], [ratchet(r, 0.38, 70, 18), 0.1, 0.25]]));
S('fish_plop', -6, (r) => mix(0.7, [[thump(r, 260, 120, 0.035), 0, 0.8], [bubble(420, 0.035, 1.3), 0.004, 0.9], [burst(r, 0.08, 0.001, 0.02, 600, 4000), 0, 0.45], [bubbles(r, 0.18, 60, 500, 1800, 0.004, 0.015), 0.03, 0.5]]));
S('fish_nibble', -12, (r) => mix(0.25, [[bubble(980 + r() * 200, 0.01, 0.8), 0, 1], [burst(r, 0.03, 0.0005, 0.006, 1800, 6000), 0, 0.35], [bubble(1300, 0.008, 0.6), 0.06, 0.5]]));
S('fish_bite', -3, (r) => mix(0.8, [[burst(r, 0.16, 0.001, 0.04, 300, 5000), 0, 1], [thump(r, 180, 70, 0.05), 0, 0.8], [bubbles(r, 0.3, 120, 300, 2000, 0.006, 0.03), 0.02, 0.9],
  [knock([[2093, 1, 0.35], [4186, 0.4, 0.2], [6279, 0.15, 0.12]], 0.45), 0.01, 0.35], [knock([[2637, 1, 0.3], [5274, 0.35, 0.18]], 0.4), 0.09, 0.3]]));
S('fish_reel', -8, (r) => ratchet(r, 0.12, 34, 34));
S('fish_strain', -4, (r) => {
  const len = 0.5, n = secs(len), x = white(n, r), out = zeros(n + secs(0.05)), f = new SVF();
  for (let i = 0; i < n; i++) { const u = i / n; if ((i & 15) === 0) f.set(2600 + 500 * Math.sin(u * 37) + 300 * u, 22); f.tick(x[i]); out[i] = f.bp * hump(u) ** 0.4 * (0.7 + 0.3 * Math.sin(i / SR * TAU * 31)); }
  add(out, chirp(0.45, (u) => 1800 + 900 * u, (u) => hump(u) * 0.08), 0, 1);
  return out;
});
S('fish_snap', -3, (r) => { const tw = zeros(secs(0.5)); let ph = 0; for (let i = 0; i < tw.length; i++) { const t = i / SR; ph += TAU * (900 * Math.exp(-t / 0.05) + 180) / SR; tw[i] = Math.sin(ph) * Math.exp(-t / 0.09); } return mix(0.6, [[burst(r, 0.02, 0.0002, 0.003, 2500, 12000), 0, 1], [tw, 0, 0.7], [whoosh(r, 0.2, 2500, 600, 1.2, 0.2), 0.01, 0.4]]); });
S('fish_out', -3, (r) => mix(1.3, [[burst(r, 0.3, 0.004, 0.07, 250, 5000), 0, 1], [bubbles(r, 0.5, 160, 250, 2200, 0.006, 0.04), 0.01, 1], [whoosh(r, 0.35, 800, 3000, 1.0, 0.3), 0, 0.35],
  [grains(r, 0.8, { rate: 90, g: 0.012, lo: 700, hi: 4000, shape: (u) => (1 - u) ** 1.5 }), 0.3, 0.6], [bubbles(r, 0.6, 30, 600, 2400, 0.004, 0.012), 0.45, 0.6]]));
S('fish_whip', -6, (r) => mix(0.7, [[whoosh(r, 0.22, 3000, 700, 1.3, 0.3), 0, 0.9], [burst(r, 0.06, 0.001, 0.015, 900, 4000), 0, 0.35], [grains(r, 0.4, { rate: 40, g: 0.01, lo: 900, hi: 4000, shape: (u) => 1 - u }), 0.12, 0.5]]));
S('fish_thrash', -7, (r) => mix(0.5, [[burst(r, 0.12, 0.002, 0.03, 400, 4500), 0, 1], [bubbles(r, 0.2, 90, 350, 1800, 0.005, 0.02), 0.01, 0.8]]));
S('net_swing', -8, (r) => { const x = whoosh(r, 0.32, 300, 1800, 0.9, 0.5); for (let i = 0; i < x.length; i++) x[i] *= 0.75 + 0.25 * Math.sin(i / SR * TAU * 32); return x; });
S('bug_catch', -7, (r) => mix(0.6, [[burst(r, 0.07, 0.003, 0.015, 80, 900), 0, 0.8], [grains(r, 0.15, { rate: 300, lo: 2000, hi: 8000 }), 0, 0.4], [I.glock(88, 0.3, 0.6), 0.08, 0.35], [I.glock(93, 0.3, 0.5), 0.15, 0.3]]));
S('bug_escape', -9, (r) => { const len = 0.9, n = secs(len), x = white(n, r), f = new SVF(); for (let i = 0; i < n; i++) { const u = i / n; if ((i & 15) === 0) f.set(260 - 60 * u, 4); f.tick(x[i]); x[i] = f.bp * (1 + Math.sin(i / SR * TAU * (105 - 20 * u))) * (1 - u) ** 1.4 * Math.min(1, u * 20); } return x; });
const battle_hit_v = (r, q = 1) => mix(0.3, [[burst(r, 0.008, 0.0002, 0.0012, 2000, 12000), 0, 0.8], [knock([[1820 * q, 1, 0.05], [2930 * q, 0.6, 0.04], [4250 * q, 0.4, 0.03]], 0.07), 0, 0.8], [thump(r, 150 * q, 80 * q, 0.04), 0, 0.9]]);
S('battle_hit', -3, (r) => battle_hit_v(r));
S('battle_hit_1', -3, (r) => battle_hit_v(r, 1.07));
S('battle_hit_2', -3, (r) => battle_hit_v(r, 0.94));
S('battle_hit_3', -3, (r) => battle_hit_v(r, 1.03));
S('battle_crit', -2, (r) => mix(0.8, [[burst(r, 0.02, 0.0002, 0.003, 1000, 12000), 0, 1], [thump(r, 110, 50, 0.09), 0, 1], [knock([[1310, 1, 0.45], [2650, 0.6, 0.32], [3920, 0.4, 0.22], [5400, 0.2, 0.12]], 0.5), 0, 0.5], [whoosh(r, 0.25, 3000, 600, 1, 0.1), 0.01, 0.35]]));
S('battle_dodge', -7, (r) => whoosh(r, 0.16, 900, 3500, 1.5, 0.4));
S('battle_block', -5, (r) => mix(0.2, [[knock([[900, 1, 0.06], [1510, 0.5, 0.04], [2600, 0.25, 0.025]], 0.08), 0, 1], [burst(r, 0.01, 0.0003, 0.002, 300, 3000), 0, 0.6]]));
S('battle_flip', -4, (r) => mix(0.7, [[whoosh(r, 0.22, 400, 2400, 1, 0.8), 0, 0.6], [thump(r, 130, 60, 0.06), 0.22, 1], [grains(r, 0.25, { rate: 180, lo: 1500, hi: 6000 }), 0.23, 0.5]]));
// 斗虫特效音（2026-11-09，用户要求每个特效都配音效）：和 ui/battle/battle_fx.gd 的特效一一对应，特效出来的同一刻响。
const clack = (r, f = 2400) => mix(0.06, [[knock([[f, 1, 0.018], [f * 1.63, 0.5, 0.012], [f * 2.4, 0.25, 0.008]], 0.03), 0, 1], [burst(r, 0.004, 0.0002, 0.0008, 3000, 12000), 0, 0.5]]);
const flutter = (r, len, rate, f0, f1) => { const x = whoosh(r, len, f0, f1, 0.8, 0.5); for (let i = 0; i < x.length; i++) x[i] *= 0.5 + 0.5 * Math.sin(i / SR * TAU * rate); return x; };
const scuttle = (r, len, rate) => { const x = zeros(secs(len + 0.03)); for (let t = 0; t < len; t += (0.7 + 0.6 * r()) / rate) add(x, knock([[2900 + r() * 900, 1, 0.006], [5100, 0.4, 0.004]], 0.012), at(t), 0.4 + 0.6 * r()); return x; };
const crowd = (r, len, f0, bend, n) => { const x = zeros(secs(len + 0.3)); for (let k = 0; k < n; k++) { const ff = f0 * (0.8 + 0.5 * r()), d = len * (0.6 + 0.4 * r()), v = [[700 + r() * 200, 5, 1], [1150 + r() * 200, 7, 0.5], [2500, 8, 0.2]]; add(x, voice(r, d, (u) => ff * (1 + (bend - 1) * u), (u) => hump(Math.min(1, u * 1.5)) * (1 - u * 0.3), () => v, { noise: 0.35, jitter: 0.03 }), at(r() * len * 0.25), 0.3 + 0.4 * r()); } lp(x, 4000); return x; };
const hiss = (r, len, f0, f1, wob) => { const n = secs(len), x = white(n, r), f = new SVF(); for (let i = 0; i < n; i++) { const u = i / n; if ((i & 15) === 0) f.set(f0 + (f1 - f0) * u, 1.6); f.tick(x[i]); x[i] = f.bp * Math.min(1, u * 30) * (1 - u) ** 1.2 * (1 + 0.3 * Math.sin(i / SR * TAU * wob)); } return x; };
S('battle_heavy', -1, (r) => mix(0.6, [[thump(r, 90, 40, 0.12), 0, 1.3], [burst(r, 0.03, 0.0002, 0.006, 600, 9000), 0, 0.9], [knock([[1240, 1, 0.08], [2010, 0.6, 0.06]], 0.12), 0, 0.5], [grains(r, 0.3, { rate: 120, g: 0.003, lo: 2500, hi: 9000, shape: (u) => 1 - u }), 0.03, 0.45]]));
S('battle_pinch', -2, (r) => mix(0.4, [[whoosh(r, 0.1, 1500, 3500, 1.4, 0.7), 0, 0.4], [clack(r, 2100), 0.09, 1], [clack(r, 2650), 0.1, 0.8], [voice(r, 0.2, (u) => 170 - 60 * u, (u) => hump(u) * 0.5, () => [[900, 6, 1], [1800, 8, 0.4]], { noise: 0.4 }), 0.12, 0.35]]), { squash: 5 });
S('battle_butt', -2, (r) => mix(0.55, [[whoosh(r, 0.16, 300, 1200, 1, 0.8), 0, 0.5], [thump(r, 120, 55, 0.08), 0.13, 1.2], [whoosh(r, 0.3, 500, 3000, 0.9, 0.2), 0.14, 0.45]]));
S('battle_stab', -4, (r) => mix(0.25, [[whoosh(r, 0.09, 2500, 7000, 2.5, 0.8), 0, 0.7], [knock([[3600, 1, 0.02], [5800, 0.4, 0.012]], 0.03), 0.085, 1], [burst(r, 0.006, 0.0002, 0.001, 4000, 12000), 0.085, 0.6]]));
S('battle_slash', -3, (r) => mix(0.5, [[whoosh(r, 0.2, 1200, 6000, 1.6, 0.6), 0, 0.9], [knock([[4100, 1, 0.25], [6150, 0.5, 0.18], [8300, 0.25, 0.1]], 0.3), 0.12, 0.3]]));
S('battle_fan', -6, (r) => mix(0.8, [[flutter(r, 0.7, 18, 300, 900), 0, 1], [whoosh(r, 0.5, 600, 2200, 0.7, 0.4), 0.15, 0.6]]));
S('battle_spray', -4, (r) => mix(0.5, [[hiss(r, 0.45, 2500, 4000, 37), 0, 1], [thump(r, 200, 120, 0.03), 0, 0.5]]));
S('battle_splash', -6, (r) => mix(0.4, [[burst(r, 0.08, 0.001, 0.02, 400, 4000), 0, 0.8], [bubbles(r, 0.1, 120, 600, 2500, 0.004, 0.012), 0.005, 0.7]]));
S('battle_silk', -8, (r) => mix(0.8, [[chirp(0.6, (u) => 2800 + 900 * Math.sin(u * TAU * 2), (u) => hump(u) * 0.25, 0.3), 0, 1], [grains(r, 0.6, { rate: 400, g: 0.002, lo: 5000, hi: 11000, shape: hump }), 0, 0.3]]));
S('battle_glow', -7, (r) => mix(1.2, [[I.glock(93, 0.8, 0.5), 0, 0.6], [I.glock(100, 0.8, 0.4), 0.06, 0.5], [I.celesta(105, 0.6, 0.4), 0.12, 0.4], [whoosh(r, 0.5, 3000, 9000, 1, 0.3), 0, 0.2]]));
S('battle_chirp', -6, () => { const x = zeros(secs(0.7)); for (let k = 0; k < 3; k++) for (let p = 0; p < 4; p++) add(x, chirp(0.018, () => 4400, hump, 0.05), at(k * 0.2 + p * 0.03), 0.8); return x; });
S('battle_poison', -8, (r) => mix(0.8, [[bubbles(r, 0.6, 30, 250, 900, 0.01, 0.03), 0, 1], [chirp(0.5, (u) => 300 - 120 * u, (u) => hump(u) * 0.12, 0.4), 0.1, 1]]));
S('battle_buff', -6, () => mix(0.9, [[I.glock(84, 0.4, 0.5), 0, 1], [I.glock(88, 0.4, 0.5), 0.07, 1], [I.glock(91, 0.5, 0.55), 0.14, 1], [I.glock(96, 0.6, 0.5), 0.21, 1]]));
S('battle_debuff', -6, () => mix(0.9, [[I.marimba(79, 0.3, 0.6), 0, 1], [I.marimba(75, 0.3, 0.6), 0.09, 1], [I.marimba(70, 0.5, 0.6), 0.18, 1], [chirp(0.4, (u) => 500 - 250 * u, (u) => hump(u) * 0.15), 0.2, 1]]));
S('battle_heal', -7, (r) => mix(1.2, [[I.celesta(84, 0.7, 0.4), 0, 1], [I.celesta(88, 0.7, 0.35), 0.1, 1], [I.celesta(91, 0.8, 0.35), 0.2, 1], [whoosh(r, 0.8, 800, 3000, 0.7, 0.5), 0, 0.25]]));
S('battle_dash', -5, (r) => mix(0.45, [[scuttle(r, 0.3, 45), 0, 0.7], [whoosh(r, 0.3, 700, 2600, 1.2, 0.3), 0.02, 0.8], [grains(r, 0.3, { rate: 250, lo: 900, hi: 4000, shape: (u) => 1 - u }), 0.05, 0.4]]));
S('battle_turn', -7, (r) => mix(0.35, [[hiss(r, 0.28, 1800, 900, 60), 0, 1], [grains(r, 0.25, { rate: 200, lo: 1000, hi: 5000 }), 0.03, 0.5]]));
S('battle_fly', -7, (r) => { const n = secs(0.7), x = zeros(n); let ph = 0; for (let i = 0; i < n; i++) { const u = i / n; ph += TAU * (190 + 15 * Math.sin(u * 9)) / SR; x[i] = (Math.sin(ph) + 0.5 * Math.sin(2 * ph) + 0.25 * Math.sin(3 * ph)) * hump(u) * (0.6 + 0.4 * Math.sin(i / SR * TAU * 23)); } add(x, whoosh(r, 0.7, 400, 1500, 0.7, 0.5), 0, 0.5); return x; });
S('battle_dizzy', -9, () => mix(1.0, [[chirp(0.9, (u) => 1800 + 400 * Math.sin(u * TAU * 4), (u) => hump(u) * 0.3, 0.15), 0, 1], [I.glock(96, 0.3, 0.3), 0, 0.5], [I.glock(98, 0.3, 0.3), 0.3, 0.5], [I.glock(96, 0.3, 0.3), 0.6, 0.5]]));
S('battle_rise', -6, (r) => mix(0.4, [[whoosh(r, 0.18, 500, 1800, 1, 0.6), 0, 0.6], [thump(r, 160, 90, 0.04), 0.16, 1], [scuttle(r, 0.12, 50), 0.17, 0.5]]));
S('battle_tease', -7, (r) => mix(0.6, [[grains(r, 0.4, { rate: 600, g: 0.003, lo: 1600, hi: 8000, shape: hump }), 0, 1], [whoosh(r, 0.25, 800, 2500, 1, 0.5), 0.05, 0.5]]));
S('battle_spirit', -5, (r) => { const x = mix(0.9, [[whoosh(r, 0.7, 250, 2200, 0.7, 0.75), 0, 1], [thump(r, 90, 70, 0.15), 0.55, 0.6]]); for (let k = 0; k < 40; k++) add(x, burst(r, 0.006, 0.0002, 0.0012, 1500, 7000), at(0.1 + r() * 0.7), 0.3 * r()); return x; });
S('battle_sever', -1, (r) => mix(0.45, [[burst(r, 0.015, 0.0001, 0.002, 1500, 12000), 0, 1], [knock([[1700, 1, 0.03], [2600, 0.7, 0.025], [3900, 0.5, 0.02], [6100, 0.3, 0.012]], 0.04), 0, 1], [burst(r, 0.012, 0.0001, 0.002, 2000, 10000), 0.02, 0.6], [thump(r, 220, 120, 0.03), 0, 0.5]]), { squash: 8 });
S('battle_gore', -6, (r) => mix(0.5, [[burst(r, 0.12, 0.002, 0.03, 300, 3000), 0, 0.8], [bubbles(r, 0.12, 160, 400, 1800, 0.004, 0.012), 0, 0.8]]));
S('battle_pant', -10, (r) => mix(1.0, [[whoosh(r, 0.28, 1400, 900, 0.7, 0.3), 0, 1], [whoosh(r, 0.22, 1100, 1500, 0.7, 0.6), 0.32, 0.8], [whoosh(r, 0.28, 1400, 900, 0.7, 0.3), 0.6, 0.9]]));
S('battle_super', -4, (r) => mix(0.8, [[whoosh(r, 0.35, 5000, 800, 1.2, 0.1), 0, 0.6], [I.glock(91, 0.5, 0.5), 0.02, 0.6], [I.glock(98, 0.5, 0.4), 0.02, 0.5], [thump(r, 140, 60, 0.07), 0, 0.8]]));
S('battle_final', -1, (r) => { const x = mix(2.2, [[thump(r, 80, 30, 0.3), 0, 1.4], [burst(r, 0.05, 0.0002, 0.01, 400, 12000), 0, 1], [knock([[980, 1, 0.9], [1530, 0.6, 0.7], [2210, 0.4, 0.5]], 1.2), 0, 0.4], [whoosh(r, 0.6, 4000, 300, 1, 0.05), 0, 0.5]]); const w = reverb(x, Float32Array.from(x), 'hall'); add(x, w.L.slice(0, x.length), 0, 0.3); return x; });
S('battle_pose', -3, () => mix(1.4, [[I.perc('taiko', 0.9), 0, 1], [I.perc('taiko', 0.7), 0.18, 0.8], [I.perc('chan', 0.7), 0.36, 0.6], [I.glock(86, 0.8, 0.5), 0.36, 0.5], [I.glock(93, 0.8, 0.5), 0.36, 0.4]]));
S('battle_cheer', -6, (r) => { const x = crowd(r, 1.4, 230, 1.25, 16); add(x, grains(r, 1.3, { rate: 300, lo: 800, hi: 5000, shape: (u) => 1 - u }), at(0.1), 0.25); return x; });
S('battle_sigh', -8, (r) => crowd(r, 1.2, 200, 0.7, 12));
S('battle_gong', -3, () => mix(2.0, [[I.perc('chan', 1), 0, 1], [knock([[420, 1, 1.6], [655, 0.6, 1.2], [1030, 0.4, 0.8]], 1.8), 0, 0.5]]));
S('battle_confetti', -6, (r) => mix(1.4, [[burst(r, 0.02, 0.0002, 0.004, 800, 6000), 0, 1], [thump(r, 200, 100, 0.03), 0, 0.5], [grains(r, 1.2, { rate: 260, g: 0.004, lo: 2500, hi: 9000, shape: (u) => (1 - u) ** 1.5 }), 0.03, 0.6]]));
S('battle_slow', -6, (r) => mix(0.9, [[whoosh(r, 0.8, 3000, 200, 1.2, 0.15), 0, 1], [chirp(0.7, (u) => 220 - 120 * u, (u) => hump(u) * 0.3, 0.3), 0, 0.6]]));
S('battle_rewind', -8, (r) => { const x = zeros(secs(0.6)); for (let k = 0; k < 10; k++) add(x, chirp(0.04, (u) => 1600 + 800 * u, hump, 0.2), at(k * 0.05), 0.5); add(x, whoosh(r, 0.5, 500, 3000, 1.2, 0.9), 0, 0.4); return x; });
// 对战流程的特效音（2026-11-10）：抽签、派虫上台、换打法、收虫、被动起作用。
S('battle_lots', -5, (r) => { const x = zeros(secs(1.3)); for (let k = 0; k < 14; k++) add(x, clack(r, 1500 + r() * 900), at(k * 0.04 + r() * 0.015), 0.4 + 0.5 * r()); add(x, whoosh(r, 0.18, 800, 2600, 1, 0.6), at(0.55), 0.5); add(x, I.glock(91, 0.5, 0.5), at(0.8), 0.8); add(x, I.glock(96, 0.5, 0.45), at(0.86), 0.6); return x; });
S('battle_enter', -5, (r) => mix(0.5, [[whoosh(r, 0.15, 2000, 600, 1, 0.3), 0, 0.4], [thump(r, 180, 110, 0.04), 0.12, 1], [scuttle(r, 0.2, 40), 0.15, 0.6]]));
S('battle_switch', -6, (r) => mix(0.8, [[grains(r, 0.14, { rate: 400, lo: 2000, hi: 8000 }), 0, 0.6], [I.marimba(84, 0.3, 0.6), 0.06, 1], [I.marimba(91, 0.4, 0.6), 0.16, 1]]));
S('battle_recall', -6, (r) => mix(0.9, [[whoosh(r, 0.4, 400, 2400, 1, 0.7), 0, 0.8], [knock([[600, 1, 0.08], [1100, 0.5, 0.05]], 0.12), 0.38, 0.8], [scuttle(r, 0.15, 35), 0.3, 0.4]]));
S('battle_passive', -7, (r) => mix(0.8, [[I.glock(89, 0.4, 0.5), 0, 0.8], [I.celesta(96, 0.5, 0.4), 0.05, 0.6], [whoosh(r, 0.3, 2500, 7000, 1, 0.4), 0, 0.3]]));
// 招表新手法和特殊招的特效音（2026-11-10）：甩、夹住不放、上挑、顶着推、后腿蹬、俯冲、暴风、闪光、扬沙、缩壳、屏息、结网、吸取、反击。
S('battle_toss', -3, (r) => mix(0.7, [[whoosh(r, 0.3, 400, 2200, 1, 0.6), 0, 0.7], [thump(r, 140, 60, 0.08), 0.42, 1.1], [grains(r, 0.2, { rate: 250, lo: 900, hi: 4000 }), 0.44, 0.4]]));
S('battle_grip', -1, (r) => mix(0.6, [[clack(r, 900), 0, 0.9], [clack(r, 700), 0.05, 0.7], [grains(r, 0.4, { rate: 120, g: 0.006, lo: 600, hi: 2600, shape: hump }), 0.08, 0.5]]), { squash: 10 });
S('battle_lift', -2, (r) => mix(0.6, [[whoosh(r, 0.22, 250, 1800, 1, 0.8), 0, 0.6], [thump(r, 160, 70, 0.07), 0.16, 1.1], [whoosh(r, 0.3, 1200, 4200, 0.8, 0.3), 0.2, 0.4]]));
S('battle_shove', -4, (r) => mix(0.7, [[scuttle(r, 0.5, 38), 0, 0.7], [thump(r, 110, 60, 0.1), 0.1, 0.9], [thump(r, 100, 55, 0.1), 0.36, 0.8], [grains(r, 0.5, { rate: 220, lo: 700, hi: 3200 }), 0.05, 0.35]]));
S('battle_kick', -3, (r) => mix(0.4, [[whoosh(r, 0.1, 900, 2600, 1, 0.5), 0, 0.5], [thump(r, 220, 90, 0.05), 0.08, 1.2], [clack(r, 1200), 0.085, 0.5]]));
S('battle_dive', -3, (r) => mix(0.7, [[whoosh(r, 0.4, 3200, 500, 1, 0.8), 0, 0.7], [thump(r, 130, 50, 0.1), 0.38, 1.2], [grains(r, 0.25, { rate: 260, lo: 800, hi: 3600 }), 0.4, 0.4]]));
S('battle_gale', -5, (r) => mix(1.0, [[whoosh(r, 0.9, 300, 2400, 0.8, 0.9), 0, 0.9], [flutter(r, 0.8, 14, 250, 800), 0.05, 0.6], [whoosh(r, 0.5, 1500, 5000, 0.7, 0.4), 0.3, 0.4]]));
S('battle_flare', -6, (r) => mix(0.6, [[burst(r, 0.08, 0.002, 0.02, 3000, 12000), 0, 0.7], [I.glock(98, 0.5, 0.6), 0.01, 0.9], [I.celesta(103, 0.5, 0.4), 0.03, 0.6], [whoosh(r, 0.3, 4000, 9000, 1, 0.3), 0.02, 0.3]]));
S('battle_sand', -6, (r) => mix(0.7, [[scuttle(r, 0.25, 50), 0, 0.6], [grains(r, 0.6, { rate: 500, g: 0.003, lo: 1500, hi: 7000, shape: hump }), 0.1, 0.9], [whoosh(r, 0.3, 600, 2000, 1, 0.4), 0.12, 0.4]]));
S('battle_shell', -4, (r) => mix(0.6, [[clack(r, 800), 0, 0.9], [clack(r, 1000), 0.07, 0.8], [clack(r, 1300), 0.13, 0.7], [thump(r, 150, 90, 0.05), 0.18, 0.8]]));
S('battle_hush', -10, (r) => mix(0.8, [[whoosh(r, 0.6, 2400, 500, 0.7, 0.5), 0, 0.5], [I.celesta(72, 0.6, 0.3), 0.3, 0.4]]));
S('battle_web', -8, (r) => mix(1.0, [[chirp(0.8, (u) => 3200 - 1200 * u, (u) => hump(u) * 0.2, 0.3), 0, 0.9], [grains(r, 0.8, { rate: 300, g: 0.002, lo: 5000, hi: 11000, shape: hump }), 0, 0.3], [I.celesta(91, 0.4, 0.3), 0.6, 0.4]]));
S('battle_drain', -7, (r) => mix(0.7, [[chirp(0.5, (u) => 500 + 900 * u, (u) => hump(u) * 0.3, 0.2), 0, 0.9], [bubble(700), 0.2, 0.5], [bubble(900), 0.3, 0.5], [bubble(1150), 0.4, 0.5]]));
S('battle_counter', -3, (r) => mix(0.6, [[whoosh(r, 0.15, 2600, 700, 1, 0.5), 0, 0.5], [clack(r, 1600), 0.12, 0.9], [I.glock(86, 0.4, 0.6), 0.13, 0.8], [thump(r, 170, 80, 0.06), 0.14, 0.9]]));

// ---------- 界面（手账：木头、纸） ----------
const ui_click_v = (r, q = 1) => mix(0.05, [[knock([[1850 * q, 1, 0.014], [3150 * q, 0.4, 0.008]], 0.03), 0, 1], [burst(r, 0.004, 0.0002, 0.0007, 2500, 10000), 0, 0.3]]);
S('ui_click', -14, (r) => ui_click_v(r));
S('ui_click_1', -14, (r) => ui_click_v(r, 1.04));
S('ui_click_2', -14, (r) => ui_click_v(r, 0.96));
S('ui_click_3', -14, (r) => ui_click_v(r, 1.02));
S('ui_hover', -22, (r) => knock([[2650, 1, 0.01], [4100, 0.3, 0.006]], 0.02));
S('ui_open', -10, (r) => mix(0.35, [[whoosh(r, 0.18, 1200, 4000, 0.8, 0.5), 0, 0.5], [knock([[190, 1, 0.07], [430, 0.4, 0.05]], 0.1), 0.15, 0.8], [grains(r, 0.1, { rate: 300, lo: 2500, hi: 8000 }), 0.12, 0.3]]));
S('ui_close', -11, (r) => mix(0.3, [[knock([[170, 1, 0.07], [390, 0.4, 0.05]], 0.1), 0, 1], [whoosh(r, 0.12, 3000, 1200, 0.8, 0.3), 0, 0.3]]));
S('ui_page', -11, (r) => { const len = 0.35, n = secs(len), x = white(n, r); bp(x, 3500, 0.6); for (let i = 0; i < n; i++) { const u = i / n; x[i] *= hump(u) * (0.6 + 0.4 * Math.sin(i / SR * TAU * (45 - 30 * u))); } return x; });
S('ui_confirm', -9, () => mix(1.2, [[I.koto(81, 0.3, 0.6), 0, 1], [I.koto(88, 0.5, 0.65), 0.08, 1]]));
S('ui_error', -11, () => mix(0.4, [[knock([[420, 1, 0.08], [980, 0.35, 0.04]], 0.1), 0, 1], [knock([[315, 1, 0.1], [740, 0.35, 0.05]], 0.12), 0.11, 1]]));
S('ui_coin', -9, (r) => { const x = zeros(secs(0.6)); for (let k = 0; k < 3; k++) { const f = 3300 + r() * 1800; add(x, knock([[f, 1, 0.25], [f * 1.38, 0.6, 0.18], [f * 2.03, 0.3, 0.1]], 0.3), at(k * 0.045 + r() * 0.01), 1 - k * 0.2); } return x; });
S('ui_notify', -10, () => mix(1.6, [[I.celesta(88, 0.5, 0.6), 0, 1], [I.celesta(83, 0.5, 0.5), 0.1, 0.8]]));
const dialog_blip_v = (r, q = 1) => { const n = secs(0.035), x = zeros(n); for (let i = 0; i < n; i++) { const t = i / SR; x[i] = Math.sin(TAU * 720 * q * t) * Math.exp(-t / 0.008) * Math.min(1, t / 0.001); } return x; };
S('dialog_blip', -20, (r) => dialog_blip_v(r));
S('dialog_blip_1', -20, (r) => dialog_blip_v(r, 1.04));
S('dialog_blip_2', -20, (r) => dialog_blip_v(r, 0.96));
S('dialog_blip_3', -20, (r) => dialog_blip_v(r, 1.02));
S('dialog_next', -15, (r) => mix(0.06, [[knock([[2200, 1, 0.012]], 0.02), 0, 1], [burst(r, 0.02, 0.001, 0.004, 3000, 9000), 0, 0.3]]));
S('scene_change', -10, (r) => mix(1, [[whoosh(r, 0.8, 300, 3000, 0.7, 0.6), 0, 0.8], [I.celesta(86, 0.5, 0.4), 0.45, 0.4]]));

// ---------- 生活 ----------
// 昭和的玻璃推拉门：滑轮滚过去的嘎啦声加玻璃轻颤，最后木框一碰
const slide = (r, len) => { const x = grains(r, len, { rate: 260, g: 0.006, lo: 150, hi: 1200, shape: (u) => hump(u) ** 0.4 }); add(x, grains(r, len, { rate: 160, g: 0.003, lo: 2500, hi: 7000, shape: (u) => hump(u) }), 0, 0.35); return x; };
S('door_open', -8, (r) => mix(0.8, [[slide(r, 0.5), 0, 1], [knock([[230, 1, 0.06], [610, 0.4, 0.04]], 0.08), 0.5, 0.5]]));
S('door_close', -6, (r) => mix(0.8, [[slide(r, 0.38), 0, 0.9], [knock([[210, 1, 0.08], [560, 0.5, 0.05], [1300, 0.2, 0.03]], 0.1), 0.38, 1], [grains(r, 0.12, { rate: 300, lo: 2500, hi: 7000 }), 0.385, 0.4]]));
const creak = (r, len, f0, f1) => { const n = secs(len), x = white(n, r), f = new SVF(); for (let i = 0; i < n; i++) { const u = i / n; if ((i & 15) === 0) f.set(f0 + (f1 - f0) * u, 12); f.tick(x[i] * (1 + Math.sin(i / SR * TAU * 55))); x[i] = f.bp * hump(u) ** 0.6; } return x; };
S('chest_open', -8, (r) => mix(0.6, [[creak(r, 0.4, 380, 620), 0, 0.8], [knock([[160, 1, 0.08]], 0.1), 0.38, 0.5]]));
S('chest_close', -7, (r) => mix(0.4, [[knock([[150, 1, 0.1], [380, 0.5, 0.06]], 0.12), 0, 1], [grains(r, 0.12, { rate: 250, lo: 1000, hi: 5000 }), 0.01, 0.4]]));
S('ship_drop', -6, (r) => mix(0.5, [[knock([[135, 1, 0.12], [340, 0.5, 0.07], [800, 0.2, 0.04]], 0.15), 0, 1], [grains(r, 0.25, { rate: 220, lo: 800, hi: 5000 }), 0.01, 0.5]]));
S('eat_crunch', -7, (r) => { const x = zeros(secs(0.75)); for (let k = 0; k < 3; k++) add(x, grains(r, 0.1, { rate: 900, g: 0.003, lo: 800, hi: 5000 }), at(k * 0.22 + r() * 0.03), 1 - k * 0.15); return x; });
S('drink_gulp', -7, (r) => { const x = zeros(secs(0.7)); for (let k = 0; k < 2; k++) { add(x, chirp(0.07, (u) => 190 + 180 * u, (u) => hump(u)), at(k * 0.28), 1); add(x, burst(r, 0.04, 0.003, 0.01, 0, 400), at(k * 0.28 + 0.05), 0.4); } return x; });
S('cook_sizzle', -10, (r) => { const len = 1.1, x = burst(r, len, 0.05, 1, 3000, 10000); for (let i = 0; i < x.length; i++) x[i] *= hump(i / x.length) ** 0.3 * (0.7 + 0.3 * Math.sin(i / SR * 13)); for (let k = 0; k < 40; k++) add(x, burst(r, 0.004, 0.0002, 0.0008, 2000, 10000), at(r() * len), 0.8 * r()); return x; });
S('machine_start', -7, (r) => { const len = 0.9, n = secs(len), x = zeros(n); for (let i = 0; i < n; i++) { const t = i / SR, u = t / len, ph = (t * (18 + 22 * u)) % 1; x[i] = (ph < 0.15 ? 1 : 0) * hump(u) ** 0.4; } bp(x, 320, 1.5); return mix(1, [[knock([[260, 1, 0.08], [700, 0.4, 0.05]], 0.1), 0, 0.8], [x, 0.05, 1]]); });
S('machine_done', -7, (r) => mix(1.4, [[knock([[240, 1, 0.07]], 0.1), 0, 0.6], [knock([[1810, 1, 0.9], [4320, 0.4, 0.4], [1820, 0.5, 0.9]], 1), 0.08, 0.7]]));
S('mail_arrive', -7, (r) => mix(0.6, [[knock([[290, 1, 0.12], [720, 0.45, 0.07], [1650, 0.15, 0.04]], 0.15), 0, 1], [burst(r, 0.2, 0.03, 0.06, 1500, 6000), 0.03, 0.25]]));
S('letter_open', -9, (r) => mix(0.7, [[grains(r, 0.5, { rate: 400, g: 0.004, lo: 2000, hi: 9000, shape: hump }), 0, 1], [whoosh(r, 0.3, 2000, 5000, 0.8, 0.5), 0.15, 0.4]]));
S('hammer', -5, (r) => { const h = () => mix(0.2, [[knock([[410 + r() * 30, 1, 0.08], [960, 0.5, 0.05], [2150, 0.3, 0.03]], 0.1), 0, 1], [burst(r, 0.006, 0.0003, 0.001, 2000, 10000), 0, 0.6]]); return mix(0.6, [[h(), 0, 1], [h(), 0.24, 0.8]]); });
S('craft_done', -8, () => mix(1.6, [[I.celesta(84, 0.4, 0.6), 0, 1], [I.celesta(88, 0.4, 0.6), 0.08, 1], [I.celesta(91, 0.4, 0.6), 0.16, 1], [I.celesta(96, 0.8, 0.55), 0.24, 1]]));
S('faint', -7, (r) => mix(1.4, [[chirp(0.9, (u) => 700 * Math.pow(0.4, u) * (1 + 0.04 * Math.sin(u * 50)), (u) => hump(u) * 0.5, 0.3), 0, 1], [thump(r, 90, 45, 0.12), 0.9, 1]]));
S('animal_happy', -9, () => mix(0.3, [[chirp(0.08, (u) => 1100 + 500 * u, hump), 0, 1], [chirp(0.09, (u) => 1300 + 600 * u, hump), 0.1, 0.9]]));

// ---------- 动物（共振峰合成） ----------
S('cow', -5, (r) => lp(voice(r, 1.3, lerp([[0, 105], [0.3, 102], [1, 82]]), envAR(0.15, 0.25), lerp3([[0, [[310, 5, 1], [820, 6, 0.6], [2400, 8, 0.2]]], [0.4, [[560, 5, 1], [1000, 6, 0.6], [2450, 8, 0.25]]], [1, [[360, 5, 1], [760, 6, 0.5], [2400, 8, 0.15]]]]), { jitter: 0.02, noise: 0.1 }), 3000));
S('sheep', -6, (r) => voice(r, 0.85, (u) => (290 - 30 * u) * (1 + 0.035 * Math.sin(u * 0.85 * TAU * 11)), (u) => envAR(0.08, 0.3)(u) * (0.65 + 0.35 * Math.sin(u * 0.85 * TAU * 11)), () => [[750, 6, 1], [1250, 7, 0.6], [2600, 8, 0.25]], { noise: 0.1 }));
S('goat', -6, (r) => voice(r, 0.7, (u) => (380 - 40 * u) * (1 + 0.05 * Math.sin(u * 0.7 * TAU * 14)), (u) => envAR(0.05, 0.3)(u) * (0.6 + 0.4 * Math.sin(u * 0.7 * TAU * 14)), () => [[520, 6, 1], [1800, 8, 0.55], [2600, 8, 0.3]], { noise: 0.16, jitter: 0.03 }));
const quack = (r) => voice(r, 0.16, (u) => 250 - 50 * u, envAR(0.06, 0.4), () => [[1050, 4, 1], [2350, 5, 0.75], [3300, 6, 0.3]], { noise: 0.15, jitter: 0.04 });
S('duck', -6, (r) => mix(0.5, [[quack(r), 0, 1], [quack(r), 0.22, 0.85]]));
const cluck = (r, len, f) => voice(r, len, f, envAR(0.1, 0.5), () => [[920, 5, 1], [2050, 6, 0.5], [3100, 7, 0.2]], { noise: 0.12, jitter: 0.03 });
S('chicken', -6, (r) => mix(0.9, [[cluck(r, 0.07, (u) => 380 - 80 * u), 0, 0.8], [cluck(r, 0.07, (u) => 370 - 70 * u), 0.13, 0.8], [cluck(r, 0.28, lerp([[0, 400], [0.3, 640], [1, 450]])), 0.3, 1]]));
S('quail', -8, () => { const k = () => chirp(0.12, (u) => 2200 + 900 * Math.sqrt(u), (u) => hump(u), 0.2); return mix(0.6, [[k(), 0, 1], [k(), 0.18, 0.9]]); });
S('rabbit', -9, (r) => mix(0.4, [[thump(r, 130, 70, 0.025), 0, 1], [thump(r, 120, 65, 0.025), 0.11, 0.9], [burst(r, 0.05, 0.005, 0.012, 2500, 8000), 0.2, 0.25], [burst(r, 0.05, 0.005, 0.012, 2500, 8000), 0.28, 0.2]]));
S('cat_meow', -6, (r) => voice(r, 0.75, lerp([[0, 470], [0.35, 660], [1, 500]]), envAR(0.12, 0.3), lerp3([[0, [[300, 6, 0.6], [2200, 8, 0.4]]], [0.35, [[850, 6, 1], [1350, 7, 0.6]]], [1, [[430, 6, 0.8], [900, 7, 0.4]]]]), { noise: 0.05 }));
const woof = (r, f) => voice(r, 0.17, (u) => f - 50 * u, (u) => Math.min(1, u / 0.04) * (1 - u) ** 1.3, () => [[560, 3, 1], [1500, 4, 0.6], [2500, 5, 0.3]], { noise: 0.35, jitter: 0.06 });
S('dog_bark', -5, (r) => mix(0.6, [[woof(r, 210), 0, 1], [woof(r, 190), 0.26, 0.85]]));
function lerp3(pts) { return (u) => { let i = 0; while (i < pts.length - 2 && pts[i + 1][0] < u) i++; const [u0, a] = pts[i], [u1, b] = pts[i + 1], w = clamp((u - u0) / (u1 - u0), 0, 1); return a.map((f, k) => [f[0] + (b[k][0] - f[0]) * w, f[1], f[2] + (b[k][2] - f[2]) * w]); }; }

// ---------- 天气、村子、神社、节日、矿洞 ----------
S('thunder', -2, (r) => { const len = 5.5, rum = brown(secs(len), r); lp(rum, 220); for (let i = 0; i < rum.length; i++) { const t = i / SR; rum[i] *= Math.exp(-t / 1.6) * (0.6 + 0.4 * Math.sin(t * 7 + Math.sin(t * 2.3) * 2)) * Math.min(1, t / 0.15); } return mix(len, [[burst(r, 0.3, 0.001, 0.06, 200, 9000), 0, 0.9], [rum, 0.05, 2.5]]); });
S('bus_engine', -6, (r) => { const len = 2.6, n = secs(len), x = zeros(n); let ph = 0; for (let i = 0; i < n; i++) { const t = i / SR, f = t < 1.2 ? 28 : 28 + 18 * (t - 1.2) / 1.4; ph += f / SR; x[i] = (ph % 1 < 0.2 ? 1 : -0.25) * (t < 0.2 ? t / 0.2 : 1) * (t > 2.1 ? (len - t) / 0.5 : 1); } lp(x, 600); eq(x, [[120, 2, 6], [380, 3, 4]]); add(x, burst(r, len, 0.3, 1.5, 300, 2000), 0, 0.12); return x; });
S('boat_horn', -5, (r) => { const len = 1.8, n = secs(len), x = zeros(n); let p1 = 0, p2 = 0; for (let i = 0; i < n; i++) { const t = i / SR, e = Math.min(1, t / 0.12) * Math.min(1, (len - t) / 0.4); p1 += 110 / SR; p2 += 165.5 / SR; x[i] = ((p1 % 1) * 2 - 1 + (p2 % 1) * 2 - 1) * e; } lp(x, 1400); eq(x, [[330, 3, 6], [700, 3, 4]]); return x; });
S('shrine_bell', -5, (r) => { const x = zeros(secs(1.6)); for (let k = 0; k < 7; k++) { const f = 1350 + r() * 900; add(x, knock([[f, 1, 0.6], [f * 1.47, 0.5, 0.4], [f * 2.3, 0.25, 0.25]], 0.7), at(r() * 0.5), 0.5 + 0.5 * r()); } add(x, grains(r, 0.6, { rate: 120, g: 0.006, lo: 500, hi: 3000 }), 0, 0.5); return x; });
S('temple_bell', -3, () => I.perc('bonsho', 1));
S('clap', -3, (r) => { const c = () => mix(0.15, [[burst(r, 0.012, 0.0004, 0.002, 900, 4000), 0, 1], [burst(r, 0.08, 0.002, 0.02, 700, 2500), 0.002, 0.4]]); const x = mix(2.6, [[c(), 0, 1], [c(), 0.42, 1]]); const w = reverb(x, Float32Array.from(x), 'temple'); add(x, w.L.slice(0, x.length), 0, 0.15); return x; }, { squash: 6 });
S('firework_launch', -7, (r) => mix(1.5, [[chirp(1.2, (u) => 900 + 1900 * u, (u) => hump(u) ** 0.5 * 0.4, 0.3), 0, 1], [burst(r, 1.2, 0.2, 0.6, 2000, 8000), 0, 0.25]]));
S('firework_boom', -2, (r) => { const x = mix(3, [[thump(r, 70, 35, 0.35), 0, 1.4], [burst(r, 0.4, 0.001, 0.12, 100, 3000), 0, 0.8]]); for (let k = 0; k < 90; k++) add(x, burst(r, 0.01, 0.0003, 0.002, 2000, 9000), at(0.25 + r() * 1.6), (1 - k / 110) * 0.35); return x; });
S('festival_ball', -6, (r) => mix(0.5, [[whoosh(r, 0.2, 500, 1500, 1, 0.5), 0, 0.5], [thump(r, 180, 110, 0.05), 0.2, 1], [knock([[700, 0.5, 0.05]], 0.06), 0.2, 0.4]]));
S('festival_ring', -6, (r) => mix(0.9, [[whoosh(r, 0.2, 800, 2000, 1, 0.5), 0, 0.5], [knock([[2650, 1, 0.5], [3910, 0.5, 0.35], [5400, 0.25, 0.2]], 0.6), 0.2, 0.7], [knock([[300, 1, 0.05]], 0.06), 0.2, 0.5]]));
S('stamp', -6, (r) => mix(0.3, [[thump(r, 200, 120, 0.03), 0, 1], [burst(r, 0.03, 0.001, 0.006, 800, 5000), 0, 0.5]]));
S('lantern_found', -7, () => mix(2.4, [[I.perc('furin', 0.8, { f: 2600 }), 0, 1], [I.celesta(93, 0.4, 0.4), 0.12, 0.6]]));
S('mine_descend', -6, (r) => { const x = zeros(secs(3)); for (let k = 0; k < 4; k++) add(x, knock([[240 + r() * 30, 1, 0.08], [600, 0.4, 0.05]], 0.1), at(k * 0.22), 1 - k * 0.15); add(x, whoosh(r, 1, 200, 600, 0.8, 0.6), at(0.5), 0.5); const w = reverb(x, Float32Array.from(x), 'cave'); add(x, w.R.slice(0, x.length), 0, 0.25); return x; });
S('mine_ladder', -6, (r) => mix(1.2, [[grains(r, 0.25, { rate: 200, g: 0.006, lo: 300, hi: 3000 }), 0, 0.8], [knock([[220, 1, 0.1], [510, 0.4, 0.06]], 0.12), 0.22, 0.8], [I.glock(86, 0.4, 0.5), 0.3, 0.4], [I.glock(91, 0.4, 0.5), 0.4, 0.35]]));

// ---------- 环境声（立体声循环） ----------
const AMBDEF = {};
function cyc(n, r, k = 4, lo = 0, hi = 1) {
  // 首尾相接的平滑随机起伏（整数个周期的正弦相加）
  const a = [], ph = [];
  for (let j = 1; j <= k; j++) { a.push(r() / j); ph.push(r() * TAU); }
  const out = new Float32Array(n);
  let mn = 1e9, mx = -1e9;
  for (let i = 0; i < n; i += 64) { let v = 0; for (let j = 0; j < k; j++) v += a[j] * Math.sin(TAU * (j + 1) * i / n + ph[j]); out[i] = v; mn = Math.min(mn, v); mx = Math.max(mx, v); }
  for (let i = 0; i < n; i++) { if (i % 64) { const i0 = i - (i % 64), i1 = Math.min(n - 1, i0 + 64); out[i] = out[i0] + (out[i1 >= n ? i0 : i1] - out[i0]) * (i % 64) / 64; } }
  for (let i = 0; i < n; i++) out[i] = lo + (hi - lo) * (out[i] - mn) / (mx - mn + 1e-9);
  return out;
}
// 首尾相接的连续底噪：多生成一秒，尾巴交叉淡化到开头
function loopify(y, n) {
  const X = y.length - n, out = zeros(n);
  for (let i = 0; i < n; i++) out[i] = y[i];
  for (let i = 0; i < X; i++) { const u = i / X; out[i] = y[i] * Math.sqrt(u) + y[n + i] * Math.sqrt(1 - u); }
  return out;
}
function bed(n, r, proc, gen = white) { return loopify(proc(gen(n + secs(1), r)), n); }
function A(id, len, target, fn, { space = 'open', wet = 0.25 } = {}) {
  AMBDEF[id] = () => {
    const r = rng(hash(id)), n = secs(len), L = zeros(n), R = zeros(n), sL = zeros(n), sR = zeros(n);
    const put = (buf, t, pan = 0, g = 1, send = wet) => {
      const [a, b] = panGains(pan), p = at(t);
      addWrap(L, buf, p, g * a); addWrap(R, buf, p, g * b);
      if (send) { addWrap(sL, buf, p, g * a * send); addWrap(sR, buf, p, g * b * send); }
    };
    const putLR = (bl, br, g = 1) => { add(L, bl, 0, g); add(R, br, 0, g); };
    fn({ n, len, r, put, putLR });
    if (space) {
      const w = reverb(sL, sR, space);
      for (let i = 0; i < w.L.length; i++) { L[i % n] += w.L[i]; R[i % n] += w.R[i]; }
    }
    // 先接上两秒尾巴再滤波、限幅，接缝处滤波器和限幅器的状态是连续的
    const pre = Math.min(n, secs(2)), XL = zeros(pre + n), XR = zeros(pre + n);
    XL.set(L.subarray(n - pre), 0); XL.set(L, pre); XR.set(R.subarray(n - pre), 0); XR.set(R, pre);
    hp(XL, 30); hp(XR, 30);
    const g = db(target - lufs([XL.subarray(pre), XR.subarray(pre)]));
    scale(XL, g); scale(XR, g);
    limit(XL, XR, -3);
    return { L: XL.slice(pre), R: XR.slice(pre) };
  };
}
const bird = {
  // 树莺：长长的“呼——”接“霍凯kyo”
  uguisu: () => { const x = zeros(secs(2)); add(x, chirp(0.75, (u) => 1150 + 150 * u, (u) => Math.min(1, u * 8) * (1 - u ** 3), 0.08), 0); add(x, chirp(0.09, (u) => 2300 - 300 * u, hump), at(0.9)); add(x, chirp(0.08, (u) => 1900 + 100 * u, hump), at(1.02)); add(x, chirp(0.22, (u) => 2650 - 600 * u * u, (u) => hump(u) ** 0.6), at(1.13)); return x; },
  sparrow: (r) => { const x = zeros(secs(0.8)); const k = 2 + Math.floor(r() * 4); for (let i = 0; i < k; i++) add(x, chirp(0.04 + r() * 0.03, (u) => (5200 + r() * 800) - 1800 * u, hump, 0.2), at(i * (0.1 + r() * 0.06)), 0.6 + 0.4 * r()); return x; },
  warble: (r) => { const x = zeros(secs(1.6)); let t = 0; const k = 5 + Math.floor(r() * 8); for (let i = 0; i < k; i++) { const f0 = 2500 + r() * 2500, f1 = 2500 + r() * 2500, d = 0.04 + r() * 0.07; add(x, chirp(d, (u) => f0 + (f1 - f0) * u, hump, 0.1), at(t), 0.5 + 0.5 * r()); t += d + r() * 0.04; } return x; },
  hiyodori: (r) => chirp(0.45, (u) => 3600 - 1300 * u + 200 * Math.sin(u * 40), (u) => hump(u) ** 0.5, 0.3),
  mozu: (r) => { const x = zeros(secs(1.2)); for (let i = 0; i < 4; i++) add(x, chirp(0.09, (u) => 2900 - 400 * u, hump, 0.25), at(i * 0.22)); return x; },
  tit: (r) => { const x = zeros(secs(1.2)); for (let i = 0; i < 2; i++) { add(x, chirp(0.06, () => 5100, hump), at(i * 0.4)); add(x, chirp(0.06, () => 5100, hump), at(i * 0.4 + 0.1)); add(x, chirp(0.15, (u) => 3600 - 200 * u, hump), at(i * 0.4 + 0.2)); } return x; },
  cuckoo: () => { const x = zeros(secs(1)); add(x, chirp(0.25, () => 700, hump, 0.05), 0); add(x, chirp(0.35, () => 580, hump, 0.05), at(0.32)); return x; },
};
const breeze = (n, r, f = 1500, lo = 0.3, hi = 1) => { const m = cyc(n, r, 5, lo, hi); return bed(n, r, (x) => { lp(x, f); hp(x, 120); for (let i = 0; i < x.length; i++) x[i] *= m[i % n]; return x; }, pink); };
const distant = (x, f = 3500) => lp(Float32Array.from(x), f);

A('amb_birds', 40, -28, ({ n, len, r, put, putLR }) => {
  putLR(breeze(n, r, 1600, 0.15, 0.5), breeze(n, r, 1600, 0.15, 0.5), 0.25);
  for (const t of [3, 19, 31]) put(bird.uguisu(), t + r(), -0.5 + r() * 0.3, 0.8, 0.35);
  for (let k = 0; k < 26; k++) put(bird.sparrow(r), r() * len, r() * 1.6 - 0.8, 0.35 + 0.35 * r(), 0.2);
  for (let k = 0; k < 6; k++) put(distant(bird.warble(r)), r() * len, r() * 1.4 - 0.7, 0.3, 0.4);
  put(distant(bird.cuckoo(), 2500), 12, 0.6, 0.35, 0.5); put(distant(bird.cuckoo(), 2500), 26, 0.6, 0.3, 0.5);
});
A('amb_birds2', 40, -28, ({ n, len, r, put, putLR }) => {
  putLR(breeze(n, r, 1400, 0.1, 0.6), breeze(n, r, 1400, 0.1, 0.6), 0.25);
  for (const t of [5, 22, 33]) put(bird.hiyodori(r), t + r(), 0.4 - r() * 0.8, 0.6, 0.35);
  for (const t of [13, 29]) put(bird.mozu(r), t, -0.4, 0.45, 0.35);
  for (let k = 0; k < 16; k++) put(bird.sparrow(r), r() * len, r() * 1.6 - 0.8, 0.3 + 0.3 * r(), 0.2);
  for (let k = 0; k < 5; k++) put(grains(r, 0.6, { rate: 400, lo: 1800, hi: 8000, shape: hump }), r() * len, r() * 1.6 - 0.8, 0.15, 0.1);
});
A('amb_forest', 40, -28, ({ n, len, r, put, putLR }) => {
  putLR(breeze(n, r, 1200, 0.2, 1), breeze(n, r, 1200, 0.2, 1), 0.35);
  for (let k = 0; k < 6; k++) put(bird.tit(r), r() * len, r() * 1.6 - 0.8, 0.4, 0.35);
  for (let k = 0; k < 5; k++) put(distant(bird.warble(r), 3000), r() * len, r() * 1.4 - 0.7, 0.3, 0.5);
  for (const t of [9, 27]) { const d = zeros(secs(1)); for (let i = 0; i < 16; i++) add(d, knock([[820, 1, 0.03], [1650, 0.4, 0.02]], 0.04), at(i / 17), 1 - i / 20); put(distant(d, 2500), t, 0.5, 0.35, 0.5); }
  for (let k = 0; k < 6; k++) put(grains(r, 1.2, { rate: 500, lo: 1600, hi: 7000, shape: hump }), r() * len, r() * 1.6 - 0.8, 0.12, 0.15);
});
// 蝉：油蝉“滋——”连续的嘶声，鸣鸣蝉“明明明——”
const abura = (len, r) => { const n = secs(len), x = white(n, r), f = new SVF(); f.set(4800 + r() * 600, 2.2); for (let i = 0; i < n; i++) { f.tick(x[i]); x[i] = f.bp * (0.55 + 0.45 * Math.sin(i / SR * TAU * (85 + 20 * Math.sin(i / SR * 3)))); } return x; };
const minmin = (r) => { const len = 4.2, n = secs(len), x = zeros(n); let ph = 0; for (let i = 0; i < n; i++) { const t = i / SR, u = t / len, rate = 3 + 3 * u, gate = 0.5 + 0.5 * Math.sin(TAU * rate * t), f = 3000 + 500 * gate; ph += TAU * f / SR; x[i] = Math.sin(ph) * (0.6 + 0.4 * Math.sin(TAU * 150 * t)) * gate ** 2 * hump(u) ** 0.4; } return x; };
A('amb_cicadas', 32, -26, ({ n, len, r, put, putLR }) => {
  const one = () => { const m = cyc(n, r, 3, 0.35, 1), a = abura(len + 1, r); for (let i = 0; i < a.length; i++) a[i] *= m[i % n]; return loopify(a, n); };
  putLR(one(), one(), 0.5);
  for (const t of [2, 14, 23]) put(minmin(r), t + r() * 2, r() * 1.4 - 0.7, 0.6, 0.3);
}, { wet: 0.15 });
const higurashi = (r) => { const len = 3.6 + r(), n = secs(len), x = zeros(n); let ph = 0; for (let i = 0; i < n; i++) { const t = i / SR, u = t / len, rate = 9 - 3 * u, g = Math.max(0, Math.sin(TAU * rate * t)) ** 3, f = 4400 - 450 * u; ph += TAU * f / SR; x[i] = Math.sin(ph) * g * (1 - u) ** 0.7 * Math.min(1, t / 0.05); } return x; };
A('amb_higurashi', 40, -27, ({ n, len, r, put, putLR }) => {
  putLR(breeze(n, r, 900, 0.1, 0.4), breeze(n, r, 900, 0.1, 0.4), 0.2);
  for (const [t, p, g] of [[1, -0.6, 0.7], [8, 0.5, 0.55], [15, -0.2, 0.4], [21, 0.7, 0.6], [29, -0.7, 0.5], [34, 0.2, 0.35]]) put(t % 2 ? distant(higurashi(r), 4000) : higurashi(r), t + r(), p, g, 0.45);
}, { wet: 0.4 });
const suzumushi = (r) => { const n = secs(0.7), x = zeros(n); for (let i = 0; i < n; i++) { const t = i / SR; x[i] = Math.sin(TAU * 4550 * t) * (0.5 + 0.5 * Math.sin(TAU * 38 * t)) * hump(t / 0.7) ** 0.4; } return x; };
const matsumushi = (r) => { const x = zeros(secs(0.6)); add(x, chirp(0.06, () => 3900, hump), 0); for (let k = 0; k < 3; k++) add(x, chirp(0.035, () => 3800, hump), at(0.2 + k * 0.06), 0.8); return x; };
const korogi = (r) => { const n = secs(0.5), x = zeros(n); for (let i = 0; i < n; i++) { const t = i / SR; x[i] = Math.sin(TAU * 4200 * t) * Math.max(0, Math.sin(TAU * 22 * t)) ** 2 * (1 - t / 0.5); } return x; };
A('amb_crickets', 30, -28, ({ n, len, r, put, putLR }) => {
  putLR(breeze(n, r, 600, 0.1, 0.4), breeze(n, r, 600, 0.1, 0.4), 0.15);
  for (let b = 0; b < 4; b++) { const p = r() * 1.6 - 0.8, g = 0.25 + 0.35 * r(), per = 1.1 + r() * 0.5; for (let t = r(); t < len; t += per + r() * 0.2) put(suzumushi(r), t, p, g, 0.3); }
  for (let b = 0; b < 3; b++) { const p = r() * 1.6 - 0.8, g = 0.2 + 0.3 * r(), per = 1.8 + r(); for (let t = r() * 2; t < len; t += per + r() * 0.4) put(matsumushi(r), t, p, g, 0.3); }
  for (let b = 0; b < 3; b++) { const p = r() * 1.6 - 0.8, g = 0.15 + 0.25 * r(), per = 2.5 + r() * 1.5; for (let t = r() * 3; t < len; t += per + r()) put(korogi(r), t, p, g, 0.3); }
}, { wet: 0.3 });
const croak = (r, f) => { const len = 0.12 + r() * 0.12, n = secs(len), x = zeros(n); let ph = 0; for (let i = 0; i < n; i++) { const t = i / SR; ph += f / SR; x[i] = ((ph % 1) < 0.3 ? 1 : -0.4) * Math.max(0, Math.sin(TAU * 28 * t)) * hump(t / len); } bp(x, f * 1.8, 1.5); return x; };
A('amb_frogs', 30, -27, ({ n, len, r, put, putLR }) => {
  putLR(breeze(n, r, 600, 0.1, 0.3), breeze(n, r, 600, 0.1, 0.3), 0.15);
  for (let k = 0; k < 9; k++) { const f = 500 + r() * 500, p = r() * 1.8 - 0.9, g = 0.2 + 0.4 * r(), per = 0.8 + r() * 1.2; for (let t = r() * 2; t < len; t += per + r() * 0.8) { put(croak(r, f), t, p, g, 0.25); if (r() < 0.7) put(croak(r, f), t + 0.22, p, g * 0.9, 0.25); } }
  for (let b = 0; b < 2; b++) { const p = r() * 1.6 - 0.8; for (let t = r(); t < len; t += 1.5 + r() * 0.4) put(suzumushi(r), t, p, 0.15, 0.3); }
}, { wet: 0.3 });
const owl = (r) => { const x = zeros(secs(2)); for (const [t, d] of [[0, 0.35], [0.7, 0.18], [0.95, 0.4]]) add(x, chirp(d, (u) => 390 - 40 * u, (u) => hump(u) ** 0.8, 0.05), at(t)); add(x, burst(r, 1.4, 0.1, 0.5, 300, 900), 0, 0.03); return x; };
A('amb_night', 40, -31, ({ n, len, r, put, putLR }) => {
  putLR(breeze(n, r, 500, 0.15, 1), breeze(n, r, 500, 0.15, 1), 0.6);
  put(distant(owl(r), 1500), 9, -0.5, 0.5, 0.5); put(distant(owl(r), 1500), 28, -0.4, 0.4, 0.5);
}, { wet: 0.5 });
A('amb_wind', 40, -28, ({ n, len, r, putLR }) => {
  const one = () => { const m = cyc(n, r, 6, 0.1, 1), c = cyc(n, r, 4, 0, 1); return bed(n, r, (x) => { const f = new SVF(), out = zeros(x.length); for (let i = 0; i < x.length; i++) { if ((i & 31) === 0) f.set(260 + 700 * c[i % n], 0.9); f.tick(x[i]); out[i] = f.bp * m[i % n]; } return out; }, pink); };
  const wh = () => { const m = cyc(n, r, 5, 0, 1), c = cyc(n, r, 3, 0, 1); return bed(n, r, (x) => { const f = new SVF(), out = zeros(x.length); for (let i = 0; i < x.length; i++) { if ((i & 31) === 0) f.set(900 + 700 * c[i % n], 14); f.tick(x[i]); out[i] = f.bp * m[i % n] ** 3; } return out; }); };
  putLR(one(), one(), 1); putLR(wh(), wh(), 0.25);
}, { space: null });
A('amb_snow', 40, -32, ({ n, len, r, put, putLR }) => {
  putLR(breeze(n, r, 450, 0.2, 1), breeze(n, r, 450, 0.2, 1), 0.7);
  for (const t of [6, 18, 31]) put(mix(1, [[thump(r, 90, 50, 0.05), 0, 0.5], [grains(r, 0.7, { rate: 500, lo: 1500, hi: 6000, shape: (u) => (1 - u) ** 2 }), 0.02, 0.6]]), t + r() * 2, r() * 1.4 - 0.7, 0.4, 0.4);
}, { wet: 0.4 });
A('amb_rain', 30, -24, ({ n, len, r, put, putLR }) => {
  const hiss = () => bed(n, r, (x) => { hp(x, 500); lp(x, 7500); return x; }, pink);
  putLR(hiss(), hiss(), 0.5);
  for (let k = 0; k < len * 260; k++) put(burst(r, 0.004, 0.0002, 0.0008, 2500, 9000), r() * len, r() * 2 - 1, 0.25 * r(), 0.1);
  for (let k = 0; k < len * 3; k++) put(bubble(500 + r() * 1000, 0.012 + r() * 0.02, 0.5), r() * len, r() * 2 - 1, 0.25 * r(), 0.2);
}, { wet: 0.15 });
A('amb_storm', 40, -22, ({ n, len, r, put, putLR }) => {
  const hiss = () => bed(n, r, (x) => { hp(x, 300); lp(x, 8000); return x; }, pink);
  putLR(hiss(), hiss(), 0.7);
  const gust = () => { const m = cyc(n, r, 6, 0, 1); return bed(n, r, (x) => { lp(x, 700); hp(x, 120); for (let i = 0; i < x.length; i++) x[i] *= m[i % n] ** 2; return x; }, pink); };
  putLR(gust(), gust(), 0.8);
  for (let k = 0; k < len * 400; k++) put(burst(r, 0.004, 0.0002, 0.0008, 2000, 9000), r() * len, r() * 2 - 1, 0.3 * r(), 0.1);
  for (const t of [11, 30]) { const rum = brown(secs(5), r); lp(rum, 160); for (let i = 0; i < rum.length; i++) { const tt = i / SR; rum[i] *= Math.min(1, tt / 0.6) * Math.exp(-tt / 1.5); } put(rum, t, r() - 0.5, 1.6, 0.3); }
}, { wet: 0.2 });
A('amb_river', 30, -27, ({ n, len, r, put, putLR }) => {
  const w = () => { const m = cyc(n, r, 6, 0.6, 1); return bed(n, r, (x) => { bp(x, 1100, 0.6); for (let i = 0; i < x.length; i++) x[i] *= m[i % n]; return x; }, pink); };
  putLR(w(), w(), 0.5);
  for (let k = 0; k < len * 110; k++) put(bubble(300 * Math.pow(7, r()), 0.006 + r() * 0.02, 0.4 + r() * 0.6), r() * len, r() * 1.6 - 0.8, 0.25 * r(), 0.2);
}, { wet: 0.2 });
// 池塘（2026-11-11 钓鱼时）：静水轻拍岸、偶尔小鱼跳水和水泡，远处一两声蛙，比河安静
A('amb_pond', 30, -30, ({ n, len, r, put, putLR }) => {
  const lap = () => { const m = cyc(n, r, 4, 0.35, 1); return bed(n, r, (x) => { lp(x, 700); hp(x, 120); for (let i = 0; i < x.length; i++) x[i] *= m[i % n]; return x; }, pink); };
  putLR(lap(), lap(), 0.45);
  for (let k = 0; k < len * 14; k++) put(bubble(260 * Math.pow(5, r()), 0.008 + r() * 0.02, 0.4 + r() * 0.6), r() * len, r() * 1.4 - 0.7, 0.18 * r(), 0.25);
  for (const t of [4.5, 17.2, 26]) put(mix(0.5, [[burst(r, 0.08, 0.001, 0.02, 500, 3500), 0, 0.6], [bubbles(r, 0.15, 60, 400, 1600), 0.01, 0.7]]), t + r(), r() * 1.2 - 0.6, 0.35, 0.35);
  const frog = () => { const x = zeros(secs(0.5)); for (let i = 0; i < 3; i++) add(x, chirp(0.06, (u) => 420 - 80 * u, hump, 0.5), at(i * 0.09)); return lp(x, 2200); };
  put(frog(), 9.5, -0.6, 0.18, 0.5); put(frog(), 22.4, 0.55, 0.14, 0.5);
}, { wet: 0.25 });
const wave = (r) => { const len = 7.5, n = secs(len), sw = pink(n, r), cr = white(n, r); lp(sw, 500); hp(cr, 900); lp(cr, 8000); const x = zeros(n); for (let i = 0; i < n; i++) { const t = i / SR; x[i] = sw[i] * hump(Math.min(1, t / 3.2)) * (t < 3.2 ? 1 : Math.exp(-(t - 3.2) / 1.2)) * 1.5 + cr[i] * (t < 2.6 ? 0 : Math.min(1, (t - 2.6) / 0.3) * Math.exp(-(t - 2.9) / 1.6)) * 0.6; } add(x, grains(r, 3.5, { rate: 300, lo: 1500, hi: 6000, shape: (u) => (1 - u) ** 1.5 }), at(3.5), 0.4); return x; };
A('amb_sea', 40, -25, ({ n, len, r, put, putLR }) => {
  const surf = () => bed(n, r, (x) => { lp(x, 350); return x; }, brown);
  putLR(surf(), surf(), 0.5);
  for (let k = 0; k < 5; k++) put(wave(r), k * 8 + r() * 1.5, k % 2 ? 0.35 : -0.35, 0.9, 0.2);
  const gull = () => chirp(0.5, lerp([[0, 1800], [0.3, 2400], [1, 1500]]), (u) => hump(u) ** 0.5 * (0.7 + 0.3 * Math.sin(u * 90)), 0.4);
  put(distant(gull(), 3000), 13, 0.6, 0.25, 0.5); put(distant(gull(), 3000), 13.6, 0.6, 0.2, 0.5); put(distant(gull(), 3000), 31, -0.5, 0.2, 0.5);
}, { wet: 0.2 });
A('amb_onsen', 30, -28, ({ n, len, r, put, putLR }) => {
  const tr = () => bed(n, r, (x) => { hp(x, 1200); lp(x, 5000); return x; });
  putLR(tr(), tr(), 0.12);
  for (let k = 0; k < len * 22; k++) put(bubble(140 + r() * 450, 0.02 + r() * 0.04, 0.3), r() * len, r() * 1.2 - 0.6, 0.35 * r(), 0.3);
  for (let k = 0; k < len * 60; k++) put(bubble(1000 + r() * 2000, 0.004 + r() * 0.01, 0.6), r() * len, r() * 1.6 - 0.8, 0.1 * r(), 0.2);
}, { space: 'room', wet: 0.4 });
A('amb_cave', 30, -28, ({ n, len, r, put, putLR }) => {
  const rum = () => bed(n, r, (x) => { lp(x, 110); return x; }, brown);
  putLR(rum(), rum(), 1.2);
  for (let k = 0; k < len * 0.7; k++) put(bubble(900 + r() * 1400, 0.015 + r() * 0.02, 0.8), r() * len, r() * 1.6 - 0.8, 0.5 + 0.5 * r(), 0.9);
}, { space: 'cave', wet: 0.9 });
// 人声：音节长短不一、音高和元音随便变的“说话声”，远远的一片
const VOW = [[[730, 1090, 2440]], [[270, 2290, 3010]], [[300, 870, 2240]], [[530, 1840, 2480]], [[570, 840, 2410]]];
const talk = (r, len, f0) => { const x = zeros(secs(len + 0.6)); let t = 0; while (t < len) { const d = 0.08 + r() * 0.15, v = VOW[Math.floor(r() * VOW.length)][0], ff = f0 * (0.85 + 0.3 * r()); add(x, voice(r, d, (u) => ff * (1 + 0.1 * (0.5 - u)), hump, () => [[v[0], 5, 1], [v[1], 7, 0.5], [v[2], 8, 0.2]], { noise: 0.2 }), at(t), 0.5 + 0.5 * r()); t += d + (r() < 0.2 ? 0.3 + r() * 0.5 : 0.02 + r() * 0.05); } return x; };
A('amb_crowd', 30, -26, ({ n, len, r, put }) => {
  for (let k = 0; k < 12; k++) put(lp(talk(r, len, r() < 0.5 ? 120 + r() * 40 : 210 + r() * 60), 3200), r() * len, r() * 1.8 - 0.9, 0.3 + 0.3 * r(), 0.4);
  for (const t of [7, 21]) { const h = zeros(secs(1)); for (let i = 0; i < 4; i++) add(h, voice(r, 0.12, () => 260 - i * 10, hump, () => [[750, 5, 1], [1200, 7, 0.5]], { noise: 0.3 }), at(i * 0.17), 1 - i * 0.15); put(h, t, r() - 0.5, 0.5, 0.4); }
  for (let k = 0; k < 20; k++) put(grains(r, 0.12, { rate: 300, lo: 800, hi: 4000 }), r() * len, r() * 1.6 - 0.8, 0.12, 0.2);
}, { wet: 0.35 });
A('amb_town', 40, -30, ({ n, len, r, put, putLR }) => {
  putLR(breeze(n, r, 1200, 0.2, 0.6), breeze(n, r, 1200, 0.2, 0.6), 0.3);
  for (let k = 0; k < 5; k++) put(lp(talk(r, len, r() < 0.5 ? 125 : 220), 2000), r() * len, r() * 1.6 - 0.8, 0.2, 0.5);
  for (const t of [9, 27]) { const b = zeros(secs(1.2)); for (let i = 0; i < 2; i++) add(b, knock([[2620, 1, 0.5], [3930, 0.5, 0.35], [5240, 0.2, 0.2]], 0.6), at(i * 0.16)); put(b, t, r() - 0.5, 0.3, 0.4); }
  for (let w = 0; w < 2; w++) { const p = r() - 0.5; for (let t = r() * 5 + w * 18; t < w * 18 + 9; t += 0.45) put(knock([[1300 + r() * 200, 1, 0.03], [2600, 0.4, 0.02]], 0.04), t, p, 0.12, 0.4); }
}, { wet: 0.35 });
A('amb_furin', 30, -29, ({ n, len, r, put, putLR }) => {
  putLR(breeze(n, r, 900, 0.2, 1), breeze(n, r, 900, 0.2, 1), 0.4);
  const fs = [2350, 2780, 3150], pans = [-0.5, 0.1, 0.55];
  for (let k = 0; k < 3; k++) for (let t = r() * 3; t < len; t += 1.2 + r() * 3.5) put(I.perc('furin', 0.4 + 0.5 * r(), { f: fs[k] }), t, pans[k], 0.5, 0.35);
}, { wet: 0.35 });
A('amb_room', 30, -36, ({ n, len, r, put, putLR }) => {
  putLR(bed(n, r, (x) => { lp(x, 300); return x; }, pink), bed(n, r, (x) => { lp(x, 300); return x; }, pink), 0.15);
  for (let k = 0; k < len; k++) put(knock(k % 2 ? [[1650, 1, 0.025], [3300, 0.3, 0.015]] : [[2350, 1, 0.02], [4600, 0.3, 0.012]], 0.04), k, 0.25, 0.6, 0.5);
}, { space: 'room', wet: 0.5 });

// ---------- 单只鸣虫（2026-11-10，听声找虫） ----------
// 单声道循环，游戏里放在藏着这只虫的草丛上（AudioStreamPlayer2D 定位，分左右、越近越响）。每种会叫的虫一种叫法，
// 照现实里各自的音高、脉冲节奏、句子长短合成（开发定），听叫声就能认出是哪种。不加混响，远近交给游戏里的距离衰减。
function V(id, len, target, fn) {
  AMBDEF[id] = () => {
    const r = rng(hash(id)), n = secs(len), x = zeros(n);
    fn({ n, len, r, x, put: (buf, t, g = 1) => addWrap(x, buf, at(t), g) });
    // 和环境声一样先接上两秒尾巴再滤波、限幅，接缝处状态连续
    const pre = secs(2), X = zeros(pre + n);
    X.set(x.subarray(n - pre), 0); X.set(x, pre);
    hp(X, 300);
    scale(X, db(target - lufs([X.subarray(pre)])));
    limit(X, Float32Array.from(X), -3);
    return X.slice(pre);
  };
}
// 正弦载波按脉冲开合：f(u) 音高，每秒 rate 个脉冲、每个开 duty 的比例，env(u) 整句包络
function pulses(len, f, rate, duty, env, h2 = 0.08) {
  const n = secs(len), x = zeros(n);
  let ph = 0;
  for (let i = 0; i < n; i++) { const t = i / SR, q = (t * rate) % 1; ph += TAU * f(t / len) / SR; x[i] = (Math.sin(ph) + h2 * Math.sin(2 * ph)) * (q < duty ? Math.sin(Math.PI * q / duty) : 0) * env(t / len); }
  return x;
}
// 带毛刺的高频嘶声：噪声带通在 fc，按 rate 颤
function rasp(r, len, fc, q, rate, depth = 0.4) {
  const n = secs(len), x = white(n, r);
  bp(x, fc, q);
  for (let i = 0; i < n; i++) { const t = i / SR; x[i] *= (1 - depth + depth * Math.sin(TAU * rate * t)) * Math.min(1, t / 0.02) * Math.min(1, (len - t) / 0.03); }
  return x;
}
// 铃虫“铃——铃——”：4.5 kHz 很纯的颤音，一声半秒多，叫两到五声歇一会儿
V('sing_suzu', 12, -24, ({ len, r, put }) => {
  for (let t = 0.2; ;) {
    const k = 2 + Math.floor(r() * 4);
    for (let j = 0; j < k; j++) { const d = 0.45 + r() * 0.2; if (t + d > len) return; put(pulses(d, (u) => 4450 + 120 * Math.min(1, u * 6), 36 + r() * 4, 0.7, (u) => Math.min(1, u * 10) * (1 - u) ** 0.3), t, 0.8 + 0.2 * r()); t += d + 0.35 + r() * 0.25; }
    t += 1.2 + r() * 1.5;
  }
});
// 邯郸“噜噜噜——”：2.6 kHz 柔和连续的颤音，一句好几秒、慢慢变响，句间歇一两秒
V('sing_kantan', 16, -26, ({ len, r, put }) => {
  for (let t = 0.3; ;) {
    const d = 3.5 + r() * 3;
    if (t + d > len) return;
    put(pulses(d, (u) => 2550 + 60 * u, 42, 0.8, (u) => Math.min(1, u * 3) ** 1.5 * Math.min(1, (1 - u) * 12), 0.15), t);
    t += d + 1 + r() * 1.2;
  }
});
// 黄脸油葫芦“咕噜咕噜哩——”：4.2 kHz，一串四到六个短音，最后一个拖长、往下落；一串接一串，偶尔停
V('sing_emma', 12, -23, ({ len, r, put }) => {
  const row = () => {
    const k = 4 + Math.floor(r() * 3), x = zeros(secs(0.5));
    for (let j = 0; j < k - 1; j++) add(x, chirp(0.028, () => 4250, hump, 0.1), at(j * 0.05), 1 - 0.05 * j);
    add(x, chirp(0.08, (u) => 4350 - 300 * u, (u) => hump(u) ** 0.6, 0.1), at((k - 1) * 0.05), 0.9);
    return x;
  };
  for (let t = 0.2; ;) {
    const k = 3 + Math.floor(r() * 4);
    for (let j = 0; j < k; j++) { if (t + 0.5 > len) return; put(row(), t, 0.85 + 0.15 * r()); t += 0.55 + r() * 0.2; }
    t += 1 + r() * 1.2;
  }
});
// 纺织娘“嘎吱嘎吱”：先“嘶嘶”地低声起头，接着一阵很响很粗的“嘎吱”（宽频噪声，一秒九下多），叫几秒停一会儿
V('sing_kutsuwa', 14, -21, ({ len, r, put }) => {
  const gacha = () => { const x = burst(r, 0.07, 0.002, 0.02, 3500, 11000); add(x, burst(r, 0.04, 0.001, 0.012, 4500, 12000), at(0.035), 0.7); return x; };
  for (let t = 0.3; ;) {
    const warm = 0.8 + r() * 0.5, d = 3 + r() * 2.5;
    if (t + warm + d > len) return;
    const w = rasp(r, warm + 0.1, 5500, 1.5, 48, 0.9);
    for (let i = 0; i < w.length; i++) w[i] *= i / w.length;
    put(w, t, 0.35);
    for (let s = 0; s < d; s += 1 / 9.5) put(gacha(), t + warm + s, Math.min(1, 0.5 + s) * (0.85 + 0.15 * r()));
    t += warm + d + 2 + r() * 1.5;
  }
});
// 螽斯“唧——啾”：0.3 秒左右带毛刺的“唧——”（高频噪声，一秒一百来下颤），接一下短促的“啾”；一秒多一回，几回歇一下
V('sing_kirigiri', 12, -22, ({ len, r, put }) => {
  for (let t = 0.2; ;) {
    const k = 3 + Math.floor(r() * 5);
    for (let j = 0; j < k; j++) {
      const d = 0.25 + r() * 0.15;
      if (t + d + 0.25 > len) return;
      put(rasp(r, d, 7500, 1.2, 110), t, 0.8);
      put(burst(r, 0.06, 0.001, 0.015, 5000, 12000), t + d + 0.12, 1.2);
      t += 1 + r() * 0.5;
    }
    t += 1.5 + r() * 1.5;
  }
});
// 松虫“叮——叽噜铃”：一声清亮的“叮”，停一下，接三个快的短音（最后一个稍长），两秒左右一回
V('sing_matsu', 12, -24, ({ len, r, put }) => {
  const one = () => {
    const x = zeros(secs(0.5));
    add(x, chirp(0.075, () => 3950, (u) => hump(u) ** 0.5, 0.06), 0);
    add(x, chirp(0.035, () => 3850, hump, 0.06), at(0.22), 0.8);
    add(x, chirp(0.035, () => 3650, hump, 0.06), at(0.28), 0.75);
    add(x, chirp(0.09, (u) => 3900 - 150 * u, (u) => hump(u) ** 0.6, 0.06), at(0.34), 0.85);
    return x;
  };
  for (let t = 0.2; t + 0.5 < len; t += 1.6 + r() * 0.8 + (r() < 0.2 ? 1.5 : 0)) put(one(), t, 0.85 + 0.15 * r());
});
// 蝼蛄“嘟——”：从土里传上来的 1.7 kHz 低沉连续颤音（一秒六十几下），一直叫，响度慢慢起伏（频率取整到循环里整数个周期，接缝无缝）
V('sing_okera', 10, -25, ({ n, len, r, x }) => {
  const f = Math.round(1700 * len) / len, rate = Math.round(65 * len) / len, m = cyc(n, r, 3, 0.7, 1);
  for (let i = 0; i < n; i++) { const t = i / SR, q = (t * rate) % 1; x[i] = (Math.sin(TAU * f * t) + 0.12 * Math.sin(TAU * 2 * f * t)) * (q < 0.7 ? Math.sin(Math.PI * q / 0.7) : 0) * m[i]; }
});

// ---------- 2026-11-11 补的声音（主管定：报告里列的缺的声音全部补上） ----------
// 出货结算：第二天早上结算窗口亮出来时，一串金币越落越快，最后收银铃“叮”。
S('ship_tally', -10, (r) => {
  const x = zeros(secs(2.2));
  let t = 0;
  for (let k = 0; k < 14; k++) { const f = 2800 + r() * 2200; add(x, knock([[f, 1, 0.18], [f * 1.41, 0.6, 0.12], [f * 2.1, 0.3, 0.07]], 0.22), at(t), 0.55 + 0.45 * r()); t += 0.075 - k * 0.003; }
  add(x, grains(r, 0.6, { rate: 220, g: 0.003, lo: 3000, hi: 9000 }), at(0.05), 0.25);
  add(x, knock([[1760, 1, 0.9], [3520, 0.4, 0.5], [5280, 0.2, 0.3]], 1.0), at(1.08), 0.7);
  return x;
});
// 放下：摆家具、机器、箱子、灯，木头落地闷闷一声，带一点小碰响（原来是锤子“砰砰”）。
S('item_place', -8, (r) => mix(0.45, [[thump(r, 160, 90, 0.04), 0, 1], [knock([[310, 1, 0.05], [740, 0.5, 0.03], [1500, 0.25, 0.02]], 0.08), 0.005, 0.7], [grains(r, 0.1, { rate: 300, lo: 1500, hi: 6000 }), 0.01, 0.25]]));
// 制作：锉一下、敲两下、做好了“叮”（原来是锤子）。
S('craft_make', -6.5, (r) => mix(1.2, [[rasp(r, 0.32, 1900, 3, 24), 0, 0.6], [knock([[520, 1, 0.06], [1300, 0.4, 0.04]], 0.1), 0.4, 0.9], [knock([[560, 1, 0.06], [1400, 0.4, 0.04]], 0.1), 0.56, 0.8], [I.celesta(91, 0.3, 0.5), 0.74, 0.7]]));
// 进矿洞：脚步踩碎石，越往里回声越大，洞口的风往下灌（原来是开门声）。
S('cave_enter', -4, (r) => {
  const x = zeros(secs(2.2));
  for (let k = 0; k < 4; k++) add(x, step('dirt', r, 1), at(0.1 + k * 0.32), 0.6 + k * 0.1);
  add(x, whoosh(r, 1.6, 320, 120, 0.7, 0.3), 0, 0.45);
  const w = reverb(x, Float32Array.from(x), 'cave'), out = Float32Array.from(x);
  for (let i = 0; i < out.length; i++) out[i] += w.L[i] * 0.4 * Math.min(1, i / secs(1.2));
  return out;
});
// 出矿洞：回声慢慢没了，外面的风迎上来，远处一声鸟叫（原来是关门声）。
S('cave_leave', -17, (r) => {
  const x = zeros(secs(2.0));
  for (let k = 0; k < 4; k++) add(x, step('dirt', r, 1), at(0.05 + k * 0.32), 0.9 - k * 0.1);
  const w = reverb(x, Float32Array.from(x), 'cave'), out = Float32Array.from(x);
  for (let i = 0; i < out.length; i++) out[i] += w.L[i] * 0.4 * Math.max(0, 1 - i / secs(1.2));
  add(out, whoosh(r, 1.4, 150, 520, 0.7, 0.7), at(0.4), 0.4);
  add(out, chirp(0.18, lerp([[0, 3200], [0.5, 4200], [1, 3600]]), (u) => hump(u) * 0.3), at(1.55), 1);
  return out;
});
// 送了讨厌的礼物：对方闭着嘴“嗯—嗯”两声往下沉，带一点把东西推回来的纸声（原来是界面报错声）。
S('gift_hate', -9, (r) => mix(0.9, [[voice(r, 0.22, (u) => 190 - 25 * u, envAR(0.15, 0.4), () => [[400, 5, 1], [900, 6, 0.4]], { noise: 0.03 }), 0, 1], [voice(r, 0.32, (u) => 170 - 45 * u, envAR(0.1, 0.5), () => [[380, 5, 1], [850, 6, 0.35]], { noise: 0.03 }), 0.26, 0.9], [grains(r, 0.18, { rate: 300, lo: 1200, hi: 6000 }), 0.02, 0.15]]));
// 敲门：木门上“咚咚咚”三下（剧情旁白“敲门”，原来借矿洞敲梯子的声音）。
S('door_knock', -5, (r) => {
  const k = () => mix(0.2, [[knock([[180 + r() * 15, 1, 0.07], [420, 0.6, 0.05], [980, 0.3, 0.03]], 0.12), 0, 1], [burst(r, 0.01, 0.0005, 0.003, 800, 5000), 0, 0.3]]);
  return mix(0.9, [[k(), 0, 1], [k(), 0.17, 0.9], [k(), 0.34, 1.05]]);
});
// 风铃：玻璃风铃被风碰响几下，余音长（剧情旁白“风铃”，原来借神社铃）。
S('furin_ring', -11, (r) => {
  const x = zeros(secs(2.6)), f = 2150;
  for (const [t, g] of [[0, 1], [0.32, 0.6], [0.55, 0.8], [1.1, 0.45]]) add(x, knock([[f, 1, 1.4], [f * 1.003, 0.6, 1.4], [f * 2.76, 0.5, 0.6], [f * 5.4, 0.25, 0.25]], 1.5), at(t + r() * 0.03), g);
  return x;
});
// 牲畜（2026-11-11）：计划里的 10 种（鸡、乌骨鸡、鹌鹑、鸭、鹅、安哥拉兔、奶牛、山羊、绵羊、蚕）补齐鹅、乌骨鸡、蚕。
const honk = (r, f) => voice(r, 0.22, (u) => f + 60 * Math.sin(Math.PI * u), envAR(0.08, 0.35), () => [[700, 4, 1], [1400, 5, 0.7], [2600, 6, 0.3]], { noise: 0.12 });
S('goose', -7.5, (r) => mix(0.7, [[honk(r, 420), 0, 1], [honk(r, 380), 0.26, 0.85]]));
S('silkie', -7, (r) => mix(0.7, [[cluck(r, 0.09, (u) => 300 - 40 * u), 0, 0.8], [cluck(r, 0.09, (u) => 290 - 40 * u), 0.16, 0.7], [cluck(r, 0.18, lerp([[0, 310], [0.5, 380], [1, 300]])), 0.34, 0.9]]));
S('silkworm', -5, (r) => {
  const x = zeros(secs(1.2));
  for (let k = 0; k < 9; k++) add(x, grains(r, 0.06, { rate: 600, g: 0.002, lo: 2500, hi: 9000 }), at(k * 0.12 + r() * 0.02), 0.6 + 0.4 * r());
  add(x, grains(r, 1.1, { rate: 90, g: 0.004, lo: 800, hi: 4000 }), 0, 0.2);
  return x;
});
// 稀有收获的“叮”（2026-11-11 主管定）：很亮的小钟一声带一点闪；金星紫星作物、变异作物、四五星的虫在原来的声音上叠它，越稀有播得越高。
S('rare_ding', -6, (r) => mix(0.9, [[knock([[2637, 1, 0.5], [2637 * 1.004, 0.5, 0.5], [5274, 0.45, 0.3], [7911, 0.2, 0.15]], 0.8), 0, 1], [grains(r, 0.12, { rate: 400, g: 0.0015, lo: 6000, hi: 12000 }), 0, 0.15]]));
// 远处的钟声（2026-11-11 主管定）：钟楼的钟在风铃巷、九曲山道听到的样子——高频被山挡掉、余音散开、轻。
S('temple_bell_far', -10, () => {
  const x = I.perc('bonsho', 0.8);
  lp(x, 650);
  const w = reverb(x, Float32Array.from(x), 'temple'), out = zeros(x.length);
  for (let i = 0; i < out.length; i++) out[i] = x[i] * 0.5 + (w.L[i] || 0) * 0.8;
  return out;
});
// 冰雹（不带雷）：冰粒砸地的硬颗粒比雨亮、比雨“咔”，屋顶上弹几下，阵风；原来冰雹天借的是带雷的暴风雨。
A('amb_hail', 30, -24, ({ n, len, r, put, putLR }) => {
  const ice = (rate, g, lo, hi) => bed(n, r, (x) => x, (nn, rr) => grains(rr, nn / SR, { rate, g, lo, hi, shape: () => 1 }));
  putLR(ice(1300, 0.0012, 3000, 12000), ice(1300, 0.0012, 3000, 12000), 0.9);
  putLR(ice(260, 0.003, 900, 5000), ice(260, 0.003, 900, 5000), 0.6);
  const gust = () => { const m = cyc(n, r, 5, 0.2, 1); return bed(n, r, (x) => { lp(x, 600); hp(x, 100); for (let i = 0; i < x.length; i++) x[i] *= m[i % n] ** 2; return x; }, pink); };
  putLR(gust(), gust(), 0.5);
  for (let k = 0; k < 40; k++) put(knock([[900 + r() * 900, 1, 0.02], [2400 + r() * 1500, 0.5, 0.012]], 0.05), r() * len, r() * 1.6 - 0.8, 0.25 + 0.25 * r(), 0.2);
}, { space: 'open', wet: 0.15 });
// 雾：很轻的闷风，树叶上滴下的水，远处被雾闷住的鸟叫；原来雾天没有任何氛围声。
A('amb_fog', 40, -29, ({ n, len, r, put, putLR }) => {
  const hush = () => { const m = cyc(n, r, 4, 0.5, 1); return bed(n, r, (x) => { lp(x, 420); hp(x, 60); for (let i = 0; i < x.length; i++) x[i] *= m[i % n]; return x; }, pink); };
  putLR(hush(), hush(), 1);
  for (let k = 0; k < 26; k++) put(lp(bubble(700 + r() * 900, 0.012, 0.3), 2500), r() * len, r() * 1.4 - 0.7, 0.25 + 0.3 * r(), 0.4);
  for (const t of [7, 23, 34]) put(lp(chirp(0.35, lerp([[0, 2300], [0.4, 2900], [1, 2400]]), (u) => hump(u) * 0.5), 1600), t + r() * 2, r() * 1.2 - 0.6, 0.35, 0.6);
}, { space: 'open', wet: 0.45 });

// ---------- 斗虫类特效和新机制（2026-11-12，斗虫会话的清单 docs/systems/斗虫类特效音效清单.md） ----------
// 16 类招牌招加钻地、霜粉两条附加特效（18 个），新机制 6 个，另做飞行翅膀嗡声循环和招牌招慢放提示。原创合成，不用人声。
// 编号都用 bfx_ 开头：清单建议的 battle_cls_* 加上变体后缀超过 16 个字（测试工程路径太长，见 docs/HANDOFF.md）。
// 每个做 3 个（<编号>、_1、_2：音高差 6%、随机成分不同），audio_manager 轮着挑；开头就有声，0.3～0.85 秒。
const fam = (id, pk, fn, o) => { S(id, pk, (r) => fn(r, 1), o); S(id + '_1', pk, (r) => fn(r, 1.06), o); S(id + '_2', pk, (r) => fn(r, 0.94), o); };
const semi = (m, q) => Math.round(m + 12 * Math.log2(q));
// 湿的吸吮：带通从低往上走，带颤
const suck = (r, len, q) => { const n = secs(len), x = white(n, r), f = new SVF(); for (let i = 0; i < n; i++) { const u = i / n; if ((i & 15) === 0) f.set((500 + 900 * u) * q, 6); f.tick(x[i]); x[i] = f.bp * hump(u) * (0.6 + 0.4 * Math.sin(i / SR * TAU * 23)); } return x; };
// 弹簧“嘣”
const boing = (q) => { const n = secs(0.22), x = zeros(n); let ph = 0; for (let i = 0; i < n; i++) { const t = i / SR; ph += TAU * (180 + 380 * (1 - Math.exp(-t / 0.03))) * q / SR; x[i] = Math.sin(ph) * Math.exp(-t / 0.07) * (1 + 0.4 * Math.sin(t * TAU * 38)); } return x; };
// 翅膀嗡声
const buzz = (len, f, q, amp = 1) => { const n = secs(len), x = zeros(n); let ph = 0; for (let i = 0; i < n; i++) { const u = i / n; ph += TAU * f * q * (1 + 0.03 * Math.sin(u * 40)) / SR; x[i] = (Math.sin(ph) + 0.6 * Math.sin(2 * ph) + 0.35 * Math.sin(3 * ph) + 0.2 * Math.sin(4 * ph)) * hump(u) ** 0.5 * (0.7 + 0.3 * Math.sin(i / SR * TAU * 31)) * amp; } return x; };
// 一下急刺“嗖”
const zip = (r, q) => mix(0.08, [[whoosh(r, 0.06, 3000 * q, 9000 * q, 2.5, 0.85), 0, 1], [knock([[4200 * q, 1, 0.012]], 0.02), 0.055, 0.6]]);
// 滚动的轰隆
const rumble = (r, len, fc, q) => { const n = secs(len), x = white(n, r); bp(x, fc * q, 1.2); for (let i = 0; i < n; i++) { const u = i / n; x[i] *= Math.min(1, u * 4) * (0.55 + 0.45 * Math.sin(i / SR * TAU * (9 + 14 * u))); } return x; };

// 角斗类「掀翻」：硬角铲进去“咔”，往上挑的呼啸，落地闷响带尘
fam('bfx_toss', -3, (r, q) => mix(0.75, [[clack(r, 1100 * q), 0, 1], [burst(r, 0.02, 0.0003, 0.004, 800, 6000), 0, 0.6], [whoosh(r, 0.3, 450 * q, 2800 * q, 1.2, 0.75), 0.03, 0.75], [thump(r, 130 * q, 55, 0.08), 0.46, 1.1], [grains(r, 0.22, { rate: 260, lo: 900, hi: 4000 }), 0.47, 0.45]]));
// 坚壳类「缩壳反撞」：甲壳合拢“嗒”，被撞时短促的硬壳裂响，弹回去“咚”
fam('bfx_shell', -3, (r, q) => mix(0.6, [[clack(r, 950 * q), 0, 0.9], [burst(r, 0.025, 0.0002, 0.004, 1500, 11000), 0.12, 1], [knock([[1700 * q, 1, 0.05], [2900 * q, 0.6, 0.035], [4600 * q, 0.35, 0.02]], 0.08), 0.12, 0.9], [grains(r, 0.12, { rate: 400, g: 0.002, lo: 3000, hi: 10000, shape: (u) => 1 - u }), 0.13, 0.5], [thump(r, 170 * q, 85, 0.06), 0.3, 1]]));
// 疾走类「疾驰连咬」：擦地“唰”，紧跟两下清脆的咬合“咔咔”
fam('bfx_dash', -1.5, (r, q) => mix(0.5, [[whoosh(r, 0.18, 900 * q, 4200 * q, 1.4, 0.5), 0, 0.85], [grains(r, 0.18, { rate: 600, g: 0.002, lo: 1500, hi: 7000, shape: (u) => 1 - u }), 0, 0.5], [clack(r, 2300 * q), 0.19, 1], [clack(r, 2700 * q), 0.29, 0.9]]));
// 喷液类「喷臭液」：短促“噗嗤”，接着气体膨开的嘶声
fam('bfx_stink', -4, (r, q) => mix(0.75, [[thump(r, 160 * q, 90, 0.025), 0, 0.7], [burst(r, 0.06, 0.001, 0.015, 300, 3500), 0, 0.8], [hiss(r, 0.12, 2800 * q, 3600 * q, 50), 0.01, 0.7], [hiss(r, 0.55, 1800 * q, 700 * q, 9), 0.1, 0.8]]));
// 萤光类「闪光」：明亮的“叮”加一声嗡的光鸣，尾巴两下小闪烁
fam('bfx_glow', -6.5, (r, q) => {
  const hum = chirp(0.45, () => 523 * q, (u) => hump(Math.min(1, u * 1.4)) * 0.35, 0.4);
  for (let i = 0; i < hum.length; i++) hum[i] *= 0.7 + 0.3 * Math.sin(i / SR * TAU * 9);
  return mix(0.75, [[burst(r, 0.05, 0.001, 0.012, 4000, 12000), 0, 0.5], [I.glock(semi(96, q), 0.4, 0.75), 0, 1], [hum, 0.02, 1], [I.celesta(semi(103, q), 0.2, 0.4), 0.45, 0.5], [I.celesta(semi(108, q), 0.2, 0.35), 0.56, 0.45]]);
});
// 水虫类「抱住刺吸」：水花“啪”，接着短的湿吸声
fam('bfx_grab', -4, (r, q) => mix(0.7, [[burst(r, 0.1, 0.001, 0.025, 500, 4500), 0, 1], [bubbles(r, 0.15, 90, 350 * q, 1800 * q, 0.005, 0.02), 0.01, 0.8], [suck(r, 0.28, q), 0.22, 0.9], [bubble(700 * q, 0.012, 1.2), 0.5, 0.6]]));
// 蝶蛾类「撒鳞粉」：翅膀轻拍“扑”，细沙一样洒落的沙沙声，一点亮片
fam('bfx_powder', -5, (r, q) => mix(0.8, [[flutter(r, 0.14, 26, 300 * q, 900 * q), 0, 0.9], [burst(r, 0.05, 0.004, 0.015, 150, 1200), 0, 0.5], [grains(r, 0.6, { rate: 650, g: 0.0015, lo: 4000 * q, hi: 11000, shape: (u) => hump(Math.min(1, u * 1.6)) * (1 - u) }), 0.1, 0.8], [I.celesta(semi(100, q), 0.2, 0.2), 0.2, 0.3]]));
// 飞猎类「空中扑击」：由高到低的俯冲呼啸，落点一声脆的撞击
fam('bfx_dive', -3, (r, q) => mix(0.75, [[chirp(0.42, (u) => (2600 - 2000 * u ** 0.7) * q, (u) => Math.min(1, u * 6) * 0.25, 0.2), 0, 1], [whoosh(r, 0.42, 4200 * q, 600 * q, 1, 0.85), 0, 0.8], [burst(r, 0.015, 0.0002, 0.003, 1500, 12000), 0.42, 1], [clack(r, 2000 * q), 0.42, 0.9], [thump(r, 140 * q, 60, 0.07), 0.42, 1]]));
// 蝉类「蝉噪」：一阵密集的蝉鸣颤音（是“鸣”不是“打”）
fam('bfx_song', -9, (r, q) => { const x = pulses(0.62, (u) => (4300 + 300 * Math.sin(u * 9)) * q, 82, 0.55, (u) => Math.min(1, u * 8) * (1 - u) ** 0.6); add(x, rasp(r, 0.62, 5600 * q, 4, 82, 0.7), 0, 0.5); return x; });
// 鸣跳类「蹬腿跃击」：弹簧一样的起跳“嘣”，接一下有力的蹬踢
fam('bfx_kick', -3, (r, q) => mix(0.55, [[boing(q), 0, 0.8], [burst(r, 0.04, 0.001, 0.01, 200, 2500), 0, 0.4], [whoosh(r, 0.1, 900 * q, 2800 * q, 1.2, 0.6), 0.16, 0.6], [thump(r, 210 * q, 85, 0.06), 0.24, 1.2], [clack(r, 1300 * q), 0.245, 0.7]]));
// 伏击类「静伏突抓」：吸一口气似的轻响（几乎是静），两下快斩“嚓嚓”，交叉处金属感的“铮”
fam('bfx_scythe', -3, (r, q) => mix(0.8, [[whoosh(r, 0.07, 300 * q, 700 * q, 0.8, 0.25), 0, 0.4], [whoosh(r, 0.09, 2000 * q, 8000 * q, 2, 0.7), 0.07, 0.95], [whoosh(r, 0.09, 2400 * q, 9000 * q, 2, 0.7), 0.18, 0.95],
  [knock([[3150 * q, 1, 0.45], [3150 * 1.004 * q, 0.6, 0.45], [3150 * 2.76 * q, 0.5, 0.3], [9800, 0.2, 0.15]], 0.55), 0.24, 0.45], [burst(r, 0.008, 0.0002, 0.0012, 5000, 12000), 0.24, 0.5]]));
// 蜂类「飞刺连击」：翅膀嗡声底下三下急促的“嗖嗖嗖”，最后一滴毒液“嘀”
fam('bfx_sting', -4, (r, q) => mix(0.7, [[buzz(0.55, 240, q, 0.3), 0, 1], [zip(r, q), 0.04, 1], [zip(r, q * 1.05), 0.16, 1], [zip(r, q * 1.1), 0.28, 1.05], [bubble(1900 * q, 0.02, -0.4), 0.45, 0.8]]));
// 蚁类「群咬」：很多细小脚步越来越密，收尾几下小咬合
fam('bfx_swarm', -3.5, (r, q) => {
  const x = zeros(secs(0.8));
  let t = 0;
  while (t < 0.55) { add(x, knock([[(2800 + r() * 1400) * q, 1, 0.005], [5200 * q, 0.4, 0.003]], 0.01), at(t), (0.25 + 0.5 * t / 0.55) * (0.5 + 0.5 * r())); t += 1 / (30 + 170 * t / 0.55); }
  add(x, grains(r, 0.55, { rate: 300, g: 0.002, lo: 2000, hi: 8000, shape: (u) => u }), 0, 0.3);
  for (const tt of [0.56, 0.63, 0.68]) add(x, clack(r, (2600 + r() * 600) * q), at(tt), 0.8);
  return x;
});
// 蛛类「跳扑」带网：丝线绷紧的“嗡”，扑上去一声弹响，网扯开的细碎撕裂
fam('bfx_web', -6.5, (r, q) => { const hum = chirp(0.3, (u) => (300 + 60 * u) * q, (u) => Math.min(1, u * 5) * (1 - u) * 0.5, 0.5); return mix(0.8, [[hum, 0, 1], [I.pizz(semi(67, q), 0.3, 0.9), 0.24, 0.9], [whoosh(r, 0.12, 1500 * q, 4000 * q, 1.4, 0.7), 0.2, 0.5], [grains(r, 0.3, { rate: 420, g: 0.0025, lo: 3500, hi: 10000, shape: (u) => (1 - u) ** 0.5 }), 0.34, 0.75]]); });
// 毒螫类「钳住尾刺」：钳子夹紧“咔”，尾刺从上往下“嗖—噗”扎进去
fam('bfx_tail', -3, (r, q) => mix(0.7, [[clack(r, 1500 * q), 0, 1], [clack(r, 1750 * q), 0.03, 0.7], [whoosh(r, 0.2, 6500 * q, 1400 * q, 1.6, 0.6), 0.14, 0.85], [thump(r, 190 * q, 90, 0.04), 0.34, 0.9], [burst(r, 0.07, 0.001, 0.018, 300, 2500), 0.34, 0.7], [bubbles(r, 0.12, 60, 500 * q, 1500 * q, 0.004, 0.015), 0.36, 0.35]]));
// 卷甲类「卷球滚撞」：圆球滚动的咕噜声，一声硬的撞击和回弹
fam('bfx_roll', -3, (r, q) => mix(0.7, [[rumble(r, 0.36, 260, q), 0, 1.1], [grains(r, 0.36, { rate: 220, lo: 700, hi: 3500, shape: (u) => u }), 0, 0.4], [clack(r, 1050 * q), 0.36, 1], [thump(r, 140 * q, 60, 0.07), 0.36, 1.2], [thump(r, 180 * q, 90, 0.04), 0.52, 0.55], [clack(r, 1300 * q), 0.52, 0.4]]));
// 蝼蛄「钻地」从土里拱出：闷的挖土声，地面“轰”地拱开，土块落地
fam('bfx_burrow', -3, (r, q) => {
  const x = mix(0.85, [[lp(grains(r, 0.3, { rate: 260, g: 0.005, lo: 200, hi: 2000, shape: (u) => 0.4 + 0.6 * u }), 1200), 0, 0.9], [thump(r, 90 * q, 45, 0.06), 0.08, 0.5], [thump(r, 95 * q, 45, 0.06), 0.18, 0.6],
    [thump(r, 75 * q, 38, 0.14), 0.3, 1.3], [burst(r, 0.12, 0.002, 0.04, 80, 1500), 0.3, 1], [grains(r, 0.4, { rate: 300, lo: 600, hi: 4000, shape: (u) => (1 - u) ** 1.3 }), 0.32, 0.6]]);
  for (let k = 0; k < 5; k++) add(x, thump(r, (150 + r() * 80) * q, 80, 0.025), at(0.45 + r() * 0.3), 0.35);
  return x;
});
// 霜蝶「霜粉」：清冷的冰晶“叮铃”，带一点寒气的嘶声
fam('bfx_frost', -6.5, (r, q) => {
  const x = mix(0.8, [[hiss(r, 0.6, 6500 * q, 3800 * q, 4), 0, 0.5]]);
  for (let k = 0; k < 6; k++) { const f = (3600 + r() * 2600) * q; add(x, knock([[f, 1, 0.35], [f * 1.003, 0.5, 0.35], [f * 2.71, 0.4, 0.2]], 0.4), at(0.005 + k * 0.07 + r() * 0.03), 0.6 - k * 0.06); }
  return x;
});

// 新机制
// 蝼蛄钻进土里：快速刨土，沙土往下落
fam('bfx_burrow_in', -4, (r, q) => {
  const x = zeros(secs(0.75));
  for (let k = 0; k < 6; k++) add(x, mix(0.08, [[grains(r, 0.06, { rate: 900, g: 0.0025, lo: 500 * q, hi: 4500 * q, shape: (u) => 1 - u }), 0, 1], [thump(r, 120 * q, 70, 0.02), 0, 0.4]]), at(k * 0.07), 0.8);
  add(x, lp(grains(r, 0.4, { rate: 350, g: 0.004, lo: 300, hi: 2500, shape: (u) => (1 - u) ** 1.2 }), 1800), at(0.35), 0.7);
  add(x, thump(r, 80 * q, 40, 0.08), at(0.42), 0.6);
  return x;
});
// 龙虱憋气潜下去：短促的“咕嘟”入水声加几个气泡
fam('bfx_submerge', -4, (r, q) => mix(0.7, [[thump(r, 200 * q, 90, 0.04), 0, 0.6], [burst(r, 0.08, 0.002, 0.02, 300, 3000), 0, 0.6], [bubble(320 * q, 0.04, 1.6), 0.01, 1], [bubble(260 * q, 0.05, 1.4), 0.09, 0.8], [bubbles(r, 0.45, 40, 500 * q, 1600 * q, 0.006, 0.02), 0.12, 0.7]]));
// 枯叶蝶合翅隐身：翅膀合拢的轻“唰”，像枯叶摩擦
fam('bfx_hide', -4.5, (r, q) => mix(0.5, [[whoosh(r, 0.22, 700 * q, 2400 * q, 1, 0.6), 0, 0.6], [grains(r, 0.3, { rate: 420, g: 0.003, lo: 1800 * q, hi: 7000, shape: (u) => hump(u) }), 0, 0.9], [knock([[900 * q, 1, 0.02]], 0.03), 0.22, 0.3]]));
// 狐火甲放出三团磷火：幽幽的低鸣，三下轻轻的“噗”火苗声
fam('bfx_foxfire', -8.5, (r, q) => {
  const n = secs(0.8), hum = zeros(n);
  for (let i = 0; i < n; i++) { const t = i / SR, u = i / n; hum[i] = (Math.sin(TAU * 220 * q * t) + Math.sin(TAU * 223.5 * q * t) + 0.3 * Math.sin(TAU * 660 * q * t)) * hump(u) ** 0.6 * 0.3; }
  const x = mix(0.85, [[hum, 0, 1]]);
  for (const t of [0.08, 0.28, 0.48]) { add(x, burst(r, 0.12, 0.01, 0.04, 200, 1600), at(t), 0.8); add(x, whoosh(r, 0.15, 400 * q, 1400 * q, 1, 0.3), at(t), 0.4); }
  return x;
});
// 圣甲虫推出粪球：沉的滚动声，有点土粒摩擦
fam('bfx_dung_ball', -4, (r, q) => {
  const n = secs(0.7), x = white(n, r);
  bp(x, 160 * q, 1);
  for (let i = 0; i < n; i++) { const u = i / n; x[i] *= Math.min(1, u * 5) * (1 - u) ** 0.5 * (0.6 + 0.4 * Math.sin(i / SR * TAU * (5 + 3 * u))); }
  return mix(0.75, [[x, 0, 1.2], [grains(r, 0.7, { rate: 260, g: 0.004, lo: 600 * q, hi: 3500 * q, shape: (u) => hump(u) }), 0, 0.55], [thump(r, 100 * q, 50, 0.05), 0, 0.5]]);
});
// 椿象在脚下放臭气团：低的“噗”加气体慢慢散开的嘶声
fam('bfx_stinkcloud', -5.5, (r, q) => mix(0.85, [[thump(r, 110 * q, 60, 0.04), 0, 0.9], [burst(r, 0.08, 0.004, 0.025, 120, 1200), 0, 0.8], [hiss(r, 0.7, 1200 * q, 500 * q, 5), 0.06, 0.9], [bubbles(r, 0.3, 25, 200 * q, 600 * q, 0.01, 0.03), 0.1, 0.3]]));
// 招牌招特写的慢放提示：一下脆响，深沉的往下坠的音高，气流往下沉
fam('bfx_slowmo', -5, (r, q) => mix(0.7, [[clack(r, 3200 * q), 0, 0.6], [chirp(0.6, (u) => 420 * Math.pow(0.2, u) * q, (u) => Math.min(1, u * 20) * (1 - u) ** 0.8 * 0.6, 0.35), 0, 1], [whoosh(r, 0.6, 5000 * q, 300 * q, 0.9, 0.1), 0, 0.55], [thump(r, 70 * q, 35, 0.12), 0.02, 0.8]]));
// 飞猎类常态飞行时的翅膀嗡声（循环 1.2 秒，很轻；整数个周期首尾相接，不加淡入淡出）。清单里 loop 为真，斗虫画面用一台播放器循环放、落地就停。
SFXDEF['bfx_wing_loop'] = () => {
  const n = secs(1.2), x = zeros(n);
  for (let i = 0; i < n; i++) { const t = i / SR; const ph = TAU * 180 * t; x[i] = (Math.sin(ph) + 0.55 * Math.sin(2 * ph) + 0.3 * Math.sin(3 * ph) + 0.15 * Math.sin(4 * ph)) * (0.72 + 0.28 * Math.sin(TAU * 25 * t)) * (0.9 + 0.1 * Math.sin(TAU * 2.5 * t)); }
  const air = bed(n, rng(hash('bfx_wing_loop')), (y) => { bp(y, 1400, 0.7); return y; });
  add(x, air, 0, 0.25);
  return scale(x, db(-12) / peak(x));
};

// ---------- 开场动画（2026-11-12，开场重做，清单见主线分支 docs/gameplay/开场动画分镜.md 第四节） ----------
// 一下就完的是音效（单声道）；整镜一直响的是环境声循环（立体声），开场画面用 audio.ambient([...]) 和雨声、鸟叫这些叠着放，镜头长短改了也不用重做。
// 远处的声音：低通，再加几次越来越轻、越来越闷的回声（走廊、山谷）
const farAway = (x, f, taps) => {
  const y = lp(Float32Array.from(x), f), out = zeros(y.length + secs(taps[taps.length - 1][0] + 0.05));
  add(out, y, 0, 1);
  for (const [t, g] of taps) add(out, lp(Float32Array.from(y), f * 0.6), at(t), g);
  return out;
};
// 橡皮章盖在纸上（S02，3 下轮着用 3 个变体）：章面拍下去的闷“噗”、桌面木头的一下共鸣，抬起来时一点粘纸的“嚓”
fam('rubber_stamp', -4, (r, q) => mix(0.4, [[thump(r, 150 * q, 85 * q, 0.035), 0, 1], [burst(r, 0.04, 0.0008, 0.007, 250, 2800 * q), 0, 0.7],
  [knock([[310 * q, 1, 0.05], [780 * q, 0.4, 0.03], [1650 * q, 0.15, 0.02]], 0.08), 0.002, 0.35], [grains(r, 0.05, { rate: 500, g: 0.0015, lo: 2500, hi: 7000 }), 0.16, 0.12]]));
// 信封落到纸堆上（S02）：往下滑的一下“唰”，平拍在纸上的“啪”，纸边轻轻蹭开
S('paper_drop', -3, (r) => mix(0.7, [[whoosh(r, 0.22, 1800, 4500, 0.7, 0.75), 0, 0.35], [burst(r, 0.05, 0.001, 0.01, 350, 6000), 0.2, 1], [thump(r, 220, 140, 0.015), 0.2, 0.3], [grains(r, 0.28, { rate: 260, g: 0.004, lo: 1800, hi: 8000 }), 0.21, 0.4]]));
// 翻旧纸（S04）：手拨开几张旧纸，脆的纸响一阵一阵
S('paper_rustle', -8, (r) => { const x = zeros(secs(1.5)); for (const [t, d, g] of [[0, 0.32, 1], [0.42, 0.25, 0.7], [0.78, 0.4, 0.9], [1.15, 0.22, 0.5]]) { add(x, grains(r, d, { rate: 520, g: 0.004, lo: 1500, hi: 9000, shape: hump }), at(t), g); add(x, whoosh(r, d, 1500, 4000, 0.7, 0.4), at(t), 0.25 * g); } return x; });
// 走廊尽头一扇门关上（S03）：门扇带过去的风、门框闷响、门闩“咔”，低通加走廊回声
S('door_far', -6, (r) => farAway(mix(0.9, [[whoosh(r, 0.3, 300, 900, 0.8, 0.8), 0, 0.3], [knock([[190, 1, 0.12], [480, 0.5, 0.07], [1150, 0.2, 0.04]], 0.16), 0.3, 1], [burst(r, 0.02, 0.0005, 0.004, 1500, 5000), 0.3, 0.25]]),
  1800, [[0.07, 0.4], [0.15, 0.28], [0.26, 0.18], [0.4, 0.1], [0.58, 0.05]]));
// 拉开木抽屉（S04）：木头摩擦的低沉“咕——”、里面的东西晃一下，拉到头轻轻一碰
S('drawer_open', -8, (r) => mix(0.9, [[grains(r, 0.5, { rate: 900, g: 0.006, lo: 120, hi: 1300, shape: (u) => hump(Math.min(1, u * 1.3)) ** 0.5 }), 0, 1], [creak(r, 0.45, 260, 330), 0.03, 0.18],
  [knock([[240, 1, 0.07], [620, 0.4, 0.04]], 0.1), 0.5, 0.6], [grains(r, 0.18, { rate: 160, g: 0.003, lo: 2000, hi: 7000 }), 0.51, 0.35]]));
// 行李箱拉链（S06）：拉链齿一颗颗过去的密集“嗞——”，两下，先快后慢，最后拉头碰一下
const zipRun = (r, len, rate0, rate1) => { const x = zeros(secs(len + 0.03)); let t = 0; while (t < len) { const u = t / len; add(x, knock([[3600 + r() * 900, 1, 0.004], [6100 + r() * 800, 0.5, 0.003]], 0.008), at(t), (0.5 + 0.5 * r()) * hump(u) ** 0.3); t += (0.8 + 0.4 * r()) / (rate0 + (rate1 - rate0) * u); } add(x, whoosh(r, len, 2500, 6000, 1.2, 0.5), 0, 0.25); return x; };
S('suitcase_zip', -8, (r) => mix(1.3, [[zipRun(r, 0.55, 260, 380), 0, 1], [zipRun(r, 0.4, 330, 220), 0.68, 0.85], [knock([[2600, 1, 0.012]], 0.02), 1.08, 0.4]]));
// 机舱提示音（S07）：安全带灯亮时柔和的一声“叮——”，像从机舱喇叭里出来（去掉低频和高频）
S('cabin_chime', -12, (r) => { const x = knock([[988, 1, 0.9], [1976, 0.18, 0.4], [2964, 0.06, 0.25]], 1.6); fade(x, 0.012, 0.05); lp(x, 3500); hp(x, 300); return x; });
// 远处道口铃（S09）：“当、当、当”一秒两下半，两个音稍有不同地交替；从山谷那头传来，渐起渐落（车经过），低通带回声
S('crossing_bell', -9, (r) => { const len = 3.6, x = zeros(secs(len + 0.6)); for (let t = 0, k = 0; t < len; t += 0.41, k++) { const u = t / len; add(x, knock([[k % 2 ? 735 : 760, 1, 0.35], [1915, 0.45, 0.18], [3050, 0.2, 0.08]], 0.5), at(t), Math.min(1, u * 4) * Math.min(1, (1 - u) * 2.5)); }
  return farAway(x, 2600, [[0.09, 0.3], [0.2, 0.18], [0.34, 0.1]]); });
// 大巴转向灯（S10）：继电器“滴、答”，0.8 秒一个来回，四个来回
const relay = (r, f, g) => mix(0.1, [[knock([[f, 1, 0.025], [f * 1.8, 0.4, 0.015], [f * 0.4, 0.5, 0.03]], 0.08), 0, g], [burst(r, 0.01, 0.0003, 0.002, 1500, 8000), 0, 0.4 * g], [thump(r, 420, 300, 0.012), 0, 0.3 * g]]);
S('turn_signal', -1.5, (r) => { const x = zeros(secs(3.4)); for (let k = 0; k < 4; k++) { add(x, relay(r, 2300, 1), at(0.05 + k * 0.8)); add(x, relay(r, 1700, 0.75), at(0.45 + k * 0.8)); } return x; }, { squash: 6 });
// 小巴下车铃（S11）：按下按钮的“咔”，接着车里喇叭“叮——咚”
S('bus_stop_chime', -9, (r) => { const x = mix(1.8, [[clack(r, 1800), 0, 0.4], [knock([[1319, 1, 0.5], [2638, 0.12, 0.2]], 0.9), 0.08, 1], [knock([[1047, 1, 0.7], [2094, 0.12, 0.25]], 1.2), 0.5, 0.95]]); lp(x, 4500); return x; });
// 小巴车门（S12）：气阀“噗嘶——”放气，折叠门“哐”地收起，橡胶门边再碰一下
S('bus_door', -13, (r) => mix(1.3, [[burst(r, 0.02, 0.0005, 0.005, 300, 4000), 0, 0.5], [hiss(r, 0.75, 4500, 2200, 0), 0.01, 1], [knock([[180, 1, 0.07], [430, 0.6, 0.05], [1100, 0.3, 0.03]], 0.1), 0.62, 0.8],
  [grains(r, 0.25, { rate: 120, g: 0.004, lo: 800, hi: 5000 }), 0.3, 0.3], [thump(r, 120, 80, 0.03), 0.95, 0.5]]));
// 巴士开远（S12）：柴油机加油门、换一次挡，越开越远（越来越闷、越来越轻），轮胎压路面的沙沙声
S('bus_depart', -11, (r) => {
  const len = 4.6, n = secs(len), x = zeros(n); let ph = 0;
  for (let i = 0; i < n; i++) { const t = i / SR, f = t < 1.6 ? 26 + 14 * t / 1.6 : t < 1.9 ? 40 - 12 * (t - 1.6) / 0.3 : 28 + 8 * (t - 1.9) / 2.7; ph += f / SR; x[i] = ph % 1 < 0.2 ? 1 : -0.25; }
  lp(x, 700); eq(x, [[110, 2, 6], [360, 3, 4]]); add(x, burst(r, len, 0.5, 3, 300, 2500), 0, 0.15);
  const f = new SVF();
  for (let i = 0; i < n; i++) { const u = i / n; if ((i & 15) === 0) f.set(1400 * Math.pow(0.25, u), 0.7); f.tick(x[i]); x[i] = f.lp * Math.min(1, i / secs(0.15)) * Math.pow(1 - u, 1.6); }
  return x;
});
// 旧木院门（S15）：生锈门轴拉长的“吱——呀”（音高一上一下），门板晃过去碰到门柱
S('gate_creak', -10, (r) => mix(1.7, [[creak(r, 0.7, 420, 560), 0, 1], [creak(r, 0.55, 600, 380), 0.62, 0.8], [knock([[150, 1, 0.1], [390, 0.5, 0.06], [880, 0.2, 0.04]], 0.14), 1.25, 0.7], [grains(r, 0.12, { rate: 200, g: 0.003, lo: 1500, hi: 6000 }), 1.26, 0.3]]));
// 远处一声鸡叫（S17）：“喔、喔、喔——”四段，最后一段拉长往下落；低通加山谷回声
const crowSyl = (r, len, f0, f1) => voice(r, len, (u) => f0 + (f1 - f0) * u + 18 * Math.sin(u * 30), envAR(0.15, 0.3), () => [[900, 3, 1], [1900, 4, 0.6], [3000, 5, 0.25]], { noise: 0.18, jitter: 0.03 });
S('rooster_far', -15, (r) => farAway(mix(1.6, [[crowSyl(r, 0.12, 520, 640), 0, 0.7], [crowSyl(r, 0.13, 700, 780), 0.17, 0.8], [crowSyl(r, 0.16, 820, 860), 0.35, 0.9], [crowSyl(r, 0.62, 860, 560), 0.56, 1]]),
  3200, [[0.12, 0.3], [0.26, 0.17], [0.45, 0.09]]));
// 发动机“突突”声：f 赫兹的窄脉冲（循环长度里正好整数个周期），多生成一秒再首尾交叉淡化，低通加共鸣
const engine = (n, f, duty, cut, bands, wob = 0) => loopify((() => { const m = n + secs(1), x = zeros(m); let ph = 0; for (let i = 0; i < m; i++) { ph += f / SR; x[i] = (ph % 1 < duty ? 1 : -duty / (1 - duty)) * (1 + wob * Math.sin(TAU * i / n)); } lp(x, cut); eq(x, bands); return x; })(), n);
// 城里夜雨里远处的车声（S01～S04，和 amb_rain 叠着放）：低低的城市嗡声，隔一阵一辆车压着湿路面开过（“唰——”由远到近再远），远处偶尔一声短喇叭
A('amb_traffic', 30, -28, ({ n, len, r, put, putLR }) => {
  const hum = () => bed(n, r, (x) => { lp(x, 260); hp(x, 35); return x; }, brown);
  putLR(hum(), hum(), 1);
  for (let k = 0; k < 9; k++) { const d = 3 + r() * 2.5, f = 700 + r() * 700, pk = 0.35 + r() * 0.3; put(lp(mix(d, [[whoosh(r, d, f * 0.6, f, 0.6, pk), 0, 1], [whoosh(r, d, 2200, 4200, 0.8, pk), 0, 0.35]]), 2400), (k + r() * 0.6) * len / 9, r() * 1.6 - 0.8, 0.5 + 0.5 * r(), 0.3); }
  for (const t of [7.3, 21.8]) put(lp(mix(0.3, [[chirp(0.2, () => 415, hump, 0.4), 0, 1], [chirp(0.2, () => 523, hump, 0.4), 0, 0.8]]), 1400), t, r() - 0.5, 0.06, 0.6);
}, { space: 'open', wet: 0.3 });
// 面试走廊（S03）：安静走廊里空调的低嗡，墙上挂钟一秒一下“嗒”，走廊有点回声
A('amb_hall_clock', 12, -29, ({ n, len, put, putLR, r }) => {
  const air = () => bed(n, r, (x) => { lp(x, 400); hp(x, 60); return x; }, pink);
  putLR(air(), air(), 0.3);
  for (let k = 0; k < len; k++) put(knock(k % 2 ? [[2900, 1, 0.012], [5200, 0.3, 0.008], [1200, 0.25, 0.02]] : [[3300, 1, 0.012], [5800, 0.3, 0.008], [1350, 0.25, 0.02]], 0.04), k, 0.35, 0.8, 0.7);
}, { space: 'room', wet: 0.6 });
// 飞机机舱（S07）：发动机和气流的低沉宽频嗡声，一点点涡扇的高音（整数个周期，接缝不跳）
A('amb_cabin', 12, -27, ({ n, r, putLR }) => {
  const roar = () => bed(n, r, (x) => { lp(x, 900); hp(x, 50); eq(x, [[180, 1, 5], [450, 1.5, 3]]); return x; }, pink);
  putLR(roar(), roar(), 1);
  const air = () => bed(n, r, (x) => { bp(x, 2400, 0.8); return x; });
  putLR(air(), air(), 0.08);
  const tone = zeros(n); for (let i = 0; i < n; i++) { const t = i / SR; tone[i] = 0.02 * Math.sin(TAU * 105 * t) + 0.004 * Math.sin(TAU * 3150 * t); }
  putLR(tone, tone, 1);
}, { space: null });
// 特急列车里（S08）：车身低沉的轰鸣和风声，车轮过钢轨接缝“咔哒、咔哒”（每 0.75 秒前后两个转向架各两下）
const railClick = (r) => mix(0.12, [[knock([[620 + r() * 60, 1, 0.03], [1500 + r() * 100, 0.5, 0.02], [180, 0.8, 0.05]], 0.08), 0, 1], [thump(r, 120, 70, 0.02), 0, 0.5]]);
A('amb_express', 6, -27, ({ n, r, put, putLR }) => {
  const rum = () => bed(n, r, (x) => { lp(x, 500); hp(x, 40); eq(x, [[90, 1.2, 4]]); return x; }, brown);
  putLR(rum(), rum(), 1);
  const wind = () => bed(n, r, (x) => { bp(x, 1800, 0.6); return x; }, pink);
  putLR(wind(), wind(), 0.25);
  for (let k = 0; k < 8; k++) { const t = k * 0.75; put(railClick(r), t, -0.2, 1, 0.1); put(railClick(r), t + 0.085, -0.2, 0.8, 0.1); put(railClick(r), t + 0.36, 0.2, 0.55, 0.1); put(railClick(r), t + 0.445, 0.2, 0.45, 0.1); }
}, { space: 'room', wet: 0.15 });
// 一节车厢的柴油小火车（S09）：柴油机慢慢“突突突”，车开得慢，钢轨接缝 1.6 秒一组，吊环晃得轻轻吱一下
A('amb_diesel', 8, -27, ({ n, r, put, putLR }) => {
  const e = engine(n, 15, 0.15, 380, [[90, 2, 5], [300, 2, 3]], 0.12);
  putLR(e, e, 1);
  const rum = () => bed(n, r, (x) => { lp(x, 600); hp(x, 50); return x; }, brown);
  putLR(rum(), rum(), 0.6);
  for (let k = 0; k < 5; k++) { put(railClick(r), k * 1.6, -0.15, 0.8, 0.1); put(railClick(r), k * 1.6 + 0.16, -0.15, 0.65, 0.1); }
  for (const t of [1.1, 5.3]) put(creak(r, 0.3, 900, 1000), t, 0.5, 0.15, 0.3);
}, { space: 'room', wet: 0.2 });
// 大巴爬山（S10）：柴油机吃力的低吼（比小火车快一点、更粗），轮胎压路面的沙沙声
A('amb_coach', 8, -27, ({ n, r, putLR }) => {
  const e = engine(n, 22, 0.2, 520, [[110, 2, 6], [380, 3, 4]], 0.08);
  putLR(e, e, 1);
  const road = () => bed(n, r, (x) => { bp(x, 700, 0.5); return x; }, pink);
  putLR(road(), road(), 0.35);
}, { space: 'room', wet: 0.15 });
// 两个人走在碎石路上（S13、S14）：村长和主角，碎石被踩得“沙、嚓”；8 秒循环（两人各 16、15 步，首尾正好接上）
const gravelStep = (r, g = 1) => mix(0.3, [[burst(r, 0.05, 0.002, 0.012, 80, 600), 0, 0.6 * g], [grains(r, 0.2, { rate: 650, g: 0.003, lo: 1200, hi: 7000, shape: (u) => (1 - u) ** 1.2 }), 0.003, g], [grains(r, 0.12, { rate: 120, g: 0.006, lo: 600, hi: 3000 }), 0.02, 0.5 * g]]);
A('amb_walk_gravel', 8, -28, ({ r, put }) => {
  for (let k = 0; k < 16; k++) put(gravelStep(r, 0.8 + 0.25 * r()), k * 0.5 + 0.02 * r(), -0.25, 1, 0.12);
  for (let k = 0; k < 15; k++) put(gravelStep(r, 0.6 + 0.25 * r()), 0.21 + k * (8 / 15) + 0.02 * r(), 0.3, 0.85, 0.12);
}, { space: 'open', wet: 0.12 });
// 旧木屋的夜（S16，和 amb_frogs 叠着放）：屋里很静，木梁隔一阵“咯吱”一下，木板轻轻“嗒”，窗框被风推一下
A('amb_old_house', 20, -29, ({ n, r, put, putLR }) => {
  putLR(bed(n, r, (x) => { lp(x, 250); return x; }, pink), bed(n, r, (x) => { lp(x, 250); return x; }, pink), 0.2);
  for (const [t, f0, f1, d] of [[2.2, 300, 360, 0.5], [9.5, 420, 380, 0.35], [15.8, 260, 330, 0.6]]) put(creak(r, d, f0, f1), t, r() * 1.2 - 0.6, 0.5, 0.5);
  for (const t of [5.1, 12.4, 13.0, 18.6]) put(knock([[700 + r() * 300, 1, 0.02], [1600 + r() * 300, 0.4, 0.012]], 0.04), t, r() * 1.4 - 0.7, 0.6, 0.5);
  put(grains(r, 0.25, { rate: 80, g: 0.004, lo: 400, hi: 2500 }), 7.0, 0.6, 0.4, 0.4);
}, { space: 'room', wet: 0.45 });

// ---------- 电视（2026-11-13，主管派工）：开机一声、关机一声 ----------
S('tv_on', -5, (r) => mix(1.2, [[thump(r, 130, 55, 0.07), 0, 1], [burst(r, 0.04, 0.0005, 0.012, 600, 9000), 0, 0.6],
  [chirp(0.55, (u) => 1800 + 5200 * u * u, (u) => Math.min(1, u * 25) * Math.pow(1 - u, 0.6) * 0.3, 0.2), 0.03, 0.55],
  [burst(r, 0.5, 0.03, 0.14, 1800, 9500), 0.06, 0.22], [knock([[2600, 1, 0.04], [5200, 0.3, 0.03]], 0.08), 0.6, 0.25]]));
S('tv_off', -6, (r) => mix(0.7, [[chirp(0.28, (u) => 6500 - 5200 * u, (u) => Math.min(1, u * 40) * Math.pow(1 - u, 0.8) * 0.3, 0.2), 0, 0.6], [thump(r, 90, 45, 0.04), 0.26, 0.9], [burst(r, 0.03, 0.0005, 0.008, 800, 8000), 0.27, 0.5]]));

// ---------- 家具开关（2026-11-16，docs/gameplay/家具互动.md）：开关灯“咔哒”、点火“嚓—呼”、熄火“嘶”、收音机、唱针、帘子、障子；
// 火堆噼啪、风扇嗡嗡两段循环环境声（点着、开着时叠在屋里的环境声上）----------
S('switch_on', -9, (r) => mix(0.18, [[knock([[3400, 1, 0.012], [6900, 0.35, 0.006]], 0.05), 0, 1], [thump(r, 220, 140, 0.03), 0, 0.35], [knock([[2600, 0.5, 0.01]], 0.04), 0.035, 0.45]]));
S('switch_off', -10, (r) => mix(0.18, [[knock([[2500, 1, 0.012], [5200, 0.3, 0.006]], 0.05), 0, 1], [thump(r, 170, 110, 0.03), 0, 0.35], [knock([[1900, 0.5, 0.01]], 0.04), 0.03, 0.4]]));
S('fire_light', -8, (r) => mix(1.0, [[burst(r, 0.12, 0.002, 0.05, 2500, 9000), 0, 0.8], [grains(r, 0.12, { rate: 900, g: 0.002, lo: 3000, hi: 9000 }), 0, 0.6],
  [burst(r, 0.7, 0.12, 0.45, 180, 1400), 0.1, 0.9], [grains(r, 0.6, { rate: 40, g: 0.004, lo: 1500, hi: 6000, shape: (u) => hump(u) }), 0.35, 0.5]]));
S('fire_out', -11, (r) => mix(0.9, [[burst(r, 0.8, 0.01, 0.6, 2200, 9500), 0, 0.9], [burst(r, 0.3, 0.01, 0.2, 300, 1200), 0, 0.3]]));
S('radio_on', -10, (r) => mix(0.8, [[knock([[2900, 1, 0.012], [5800, 0.3, 0.006]], 0.05), 0, 1], [burst(r, 0.65, 0.05, 0.35, 900, 7000), 0.05, 0.45],
  [chirp(0.4, (u) => 900 + 1400 * u, (u) => hump(u) * 0.2, 0.1), 0.08, 0.35]]));
S('needle_drop', -11, (r) => mix(1.0, [[thump(r, 160, 90, 0.04), 0, 0.7], [grains(r, 0.9, { rate: 60, g: 0.003, lo: 1500, hi: 7000, shape: () => 1 }), 0.05, 0.6], [burst(r, 0.9, 0.05, 0.8, 300, 3000), 0.05, 0.15]]));
S('blind_roll', -11, (r) => mix(0.8, [[grains(r, 0.7, { rate: 160, g: 0.004, lo: 600, hi: 3500, shape: (u) => hump(u) }), 0, 1], [creak(r, 0.4, 320, 260), 0.1, 0.12], [knock([[900, 0.6, 0.02]], 0.06), 0.68, 0.5]]));
S('shoji_slide', -11, (r) => mix(0.7, [[grains(r, 0.5, { rate: 700, g: 0.003, lo: 400, hi: 2200, shape: (u) => hump(u) ** 0.6 }), 0, 1], [knock([[700, 1, 0.03], [1500, 0.4, 0.02]], 0.08), 0.48, 0.7]]));
A('amb_fire', 12, -30, ({ n, r, put, putLR }) => {
  putLR(bed(n, r, (x) => { lp(x, 400); return x; }, pink), bed(n, r, (x) => { lp(x, 400); return x; }, pink), 0.35);
  for (let k = 0; k < 70; k++) put(knock([[1800 + r() * 3200, 1, 0.006 + r() * 0.01]], 0.04), r() * 12, r() * 0.6 - 0.3, 0.25 + r() * 0.5, 0.15);
  for (let k = 0; k < 6; k++) put(grains(r, 0.4, { rate: 120, g: 0.003, lo: 1200, hi: 5000, shape: (u) => hump(u) }), r() * 12, r() * 0.4 - 0.2, 0.5, 0.2);
}, { space: 'room', wet: 0.2 });
A('amb_fan', 8, -33, ({ n, r, putLR }) => {
  const hum = (f) => bed(n, r, (x) => { lp(x, f); hp(x, 90); for (let i = 0; i < x.length; i++) x[i] *= 0.85 + 0.15 * Math.sin(TAU * 4 * (i % n) / n); return x; }, pink);
  putLR(hum(900), hum(900), 1);
}, { space: 'room', wet: 0.1 });

// ---------- 钓鱼手感（2026-11-14，docs/gameplay/钓鱼手感方案.md 第五节）----------
// 原来的收线声是一下金属“咔”每 0.15 秒重放、按张力变速，听着像拖拉机。改成三条持续声（循环）：收线齿轮声、线被拽出去的卸力器声、
// 线绷紧的细高音，由 ui/clear_farm/fishing_feel.gd 每帧调音量音高；再加提竿、鱼拽一下、冲刺、精准收线、咬钩低音几个一次性音效。
// 循环的做法：内容按周期 n 生成两遍（噪声平铺两遍、每个事件在 t 和 t+周期各放一次、音高取整数个周期），滤波后取后一遍，首尾正好接上。
// 不用 loopify 的交叉淡化：它是给不相关的噪声用的，周期信号交叉淡化会在中间鼓起来。
const tile2 = (x) => { const y = zeros(x.length * 2); y.set(x, 0); y.set(x, x.length); return y; };
const toRms = (x, n, v) => scale(x, v / Math.max(1e-9, rms(x, n, 2 * n)));
function LOOP(id, len, pk, fn) {
  SFXDEF[id] = () => { const n = secs(len), x = fn(rng(hash(id)), n, len).slice(n, 2 * n); return scale(x, db(pk) / peak(x)); };
}
// 摇把转动的起伏：每个循环 cycles 圈，深 depth
const crank = (n, cycles, depth, i) => 1 - depth + depth * (0.5 + 0.5 * Math.sin(TAU * cycles * i / n));
// 收线：卷线器齿轮“呜呜”——600～1800 Hz 带通噪声加齿轮啮合的细嗡（每秒 200 下），按摇把每 1.2 秒 4 圈轻轻起伏；
// 上面叠每秒约 12 下很轻的“嗒”（2.4～3 kHz、很短），音高、音量、间隔各随机一点，听不出机械重复
LOOP('fish_reel_loop', 1.2, -16, (r, n, len) => {
  const m = 2 * n, whir = tile2(white(n, r)), gear = zeros(m), ticks = zeros(m), x = zeros(m);
  bp(whir, 1100, 0.9); hp(whir, 550); toRms(whir, n, 1);
  for (let i = 0; i < m; i++) gear[i] = 2 * ((200 * i / SR) % 1) - 1;
  bp(gear, 1000, 1.4); toRms(gear, n, 0.4);
  const cnt = 14;
  for (let k = 0; k < cnt; k++) {
    const t = (k + 0.5 + (r() - 0.5) * 0.6) * len / cnt, f = 2400 + r() * 600, g = 1.4 + 1.2 * r();
    const tk = knock([[f, 1, 0.006], [f * 1.68, 0.35, 0.004]], 0.014);
    add(ticks, tk, at(t), g); add(ticks, tk, at(t) + n, g);
  }
  for (let i = 0; i < m; i++) { const a = crank(n, 4, 0.4, i); x[i] = (whir[i] + gear[i]) * a + ticks[i]; }
  return x;
});
// 线被鱼拽出去：卸力器“嗞——”，每秒约 52 下又快又亮的咔哒（3.4～4.8 kHz）密到连成一片嗡声，底下垫一点高频嘶声，每秒 4 阵轻轻起伏
LOOP('fish_drag_loop', 1.0, -8, (r, n, len) => {
  const m = 2 * n, clicks = zeros(m), hiss2 = tile2(white(n, r)), x = zeros(m);
  const cnt = 52;
  for (let k = 0; k < cnt; k++) {
    const t = (k + 0.5 + (r() - 0.5) * 0.5) * len / cnt, f = 3400 + r() * 1400, g = 0.6 + 0.4 * r();
    const c = knock([[f, 1, 0.003], [f * 1.57, 0.45, 0.002], [f * 0.52, 0.3, 0.004]], 0.008);
    add(clicks, c, at(t), g); add(clicks, c, at(t) + n, g);
  }
  bp(hiss2, 4200, 1.3); toRms(hiss2, n, 0.12);
  for (let i = 0; i < m; i++) x[i] = (clicks[i] + hiss2[i]) * crank(n, 4, 0.3, i);
  return x;
});
// 鱼线绷紧的细高音：2000 Hz 的细音（每秒 6 下轻微颤音、3 下起伏），叠一点窄带的摩擦噪声；持续的细音很扎耳，文件做得轻（约 -30 LUFS），越紧程序调得越响越高
LOOP('fish_line_hum', 1.0, -24, (r, n) => {
  const m = 2 * n, x = zeros(m), rub = tile2(white(n, r));
  let ph = 0;
  for (let i = 0; i < m; i++) { const t = i / SR; ph += TAU * (2000 + 22 * Math.sin(TAU * 6 * t)) / SR; x[i] = (Math.sin(ph) + 0.22 * Math.sin(3 * ph)) * (0.85 + 0.15 * Math.sin(TAU * 3 * t)); }
  bp(rub, 2000, 6); toRms(rub, n, 0.3);
  for (let i = 0; i < m; i++) x[i] += rub[i];
  return x;
});
// 提竿：甩竿“嗖”，接线一下绷紧的低“嘣”
S('fish_hookset', -4, (r) => {
  const tw = zeros(secs(0.45)); let ph = 0;
  for (let i = 0; i < tw.length; i++) { const t = i / SR; ph += TAU * (95 + 160 * Math.exp(-t / 0.025)) / SR; tw[i] = (Math.sin(ph) + 0.3 * Math.sin(2 * ph)) * Math.exp(-t / 0.11) * Math.min(1, t / 0.002); }
  return mix(0.7, [[whoosh(r, 0.2, 600, 3600, 1.4, 0.6), 0, 0.8], [tw, 0.16, 1], [burst(r, 0.03, 0.0005, 0.006, 1500, 7000), 0.16, 0.35], [thump(r, 140, 60, 0.05), 0.16, 0.5]]);
});
// 鱼拽一下：竿轻轻“咯”一下，线“铮”一声（3 个变体轮着放，音量按拽的大小）
const jerk_v = (r, q) => {
  const pl = zeros(secs(0.3)); let ph = 0;
  for (let i = 0; i < pl.length; i++) { const t = i / SR; ph += TAU * 1250 * q * (1 + 0.04 * Math.exp(-t / 0.02)) / SR; pl[i] = (Math.sin(ph) + 0.35 * Math.sin(2 * ph) + 0.15 * Math.sin(3 * ph)) * Math.exp(-t / 0.07) * Math.min(1, t / 0.001); }
  return mix(0.4, [[creak(r, 0.09, 520 * q, 380 * q), 0, 0.8], [pl, 0.01, 0.55], [burst(r, 0.015, 0.0003, 0.003, 2500, 9000), 0.01, 0.25]]);
};
fam('fish_jerk', -9, jerk_v);
// 鱼冲刺：一下水声，接一段又快又密的卸力器咔哒（线被猛拽出去）
const dragRun = (r, len, rate) => { const x = zeros(secs(len + 0.02)); let t = 0; while (t < len) { const u = t / len, f = 3400 + r() * 1400; add(x, knock([[f, 1, 0.003], [f * 1.57, 0.45, 0.002]], 0.008), at(t), (0.6 + 0.4 * r()) * (1 - u) ** 0.8); t += (0.75 + 0.5 * r()) / rate; } return x; };
S('fish_surge', -5, (r) => mix(0.8, [[burst(r, 0.18, 0.002, 0.05, 300, 4500), 0, 0.9], [bubbles(r, 0.25, 80, 300, 1800, 0.006, 0.025), 0.01, 0.7], [dragRun(r, 0.5, 60), 0.03, 0.8]]));
// 精准收线成功：卷线器一阵快转，收进一截
S('fish_burst_reel', -6, (r) => {
  const n = secs(0.32), w = white(n, r), f = new SVF();
  for (let i = 0; i < n; i++) { const u = i / n; if ((i & 15) === 0) f.set(900 + 900 * u, 1.1); f.tick(w[i]); w[i] = f.bp * hump(u) ** 0.5 * (0.6 + 0.4 * Math.sin(TAU * (8 + 10 * u) * i / SR)); }
  return mix(0.45, [[w, 0, 1], [ratchet(r, 0.28, 30, 55), 0, 0.25]]);
});
// 咬钩的低音“咚”：和 fish_bite（真实水花录音）一起放，和试探的轻点水拉开分量
S('fish_thud', -8, (r) => mix(0.6, [[thump(r, 120, 48, 0.09), 0, 1], [burst(r, 0.06, 0.002, 0.02, 60, 400), 0, 0.5]]));

// ---------- 钓鱼招牌动作（2026-11-15，docs/gameplay/钓鱼玩法深化方案.md 9.6、9.9）----------
// 每招的预兆一个短音，各 3 个变体（fam：音高 1、1.06、0.94，随机成分跟各自编号的种子变）。闭着眼靠“走向”分：
// 跃出往上扬、钻窝往下沉带沙沙、长跑线越拽越密越响、打转一圈圈晃、装死醒来是两下低的“咕嘟”。都用水泡、水声、卸力器咔哒这套料，和别的钓鱼声一套。
// 跃出甩钩：水面鼓包——水泡越冒越密越高，一股往上扬的水声，最后一声亮的“啵”
fam('fish_leap', -5, (r, q) => {
  const tone = chirp(0.4, (u) => (480 + 900 * u * u) * q, (u) => Math.min(1, u * 6) * (1 - u) * 0.5, 0.2);
  return mix(0.62, [[bubbles(r, 0.36, 90, 380 * q, 1500 * q, 0.005, 0.018, (u) => 0.25 + u), 0, 0.9], [whoosh(r, 0.42, 420 * q, 2800 * q, 1.4, 0.85), 0, 0.75],
    [tone, 0.02, 0.35], [bubble(950 * q, 0.03, 1.8), 0.39, 1.1], [burst(r, 0.05, 0.001, 0.012, 1200, 6000), 0.39, 0.3]]);
});
// 钻窝：掉头往下扎——一声往下沉的“咕咚”，低水泡，接着一阵水下的沙沙（叶子被挤开，闷在水里，没有高频）越来越近
fam('fish_burrow', -5, (r, q) => {
  const dive = zeros(secs(0.3)); let ph = 0;
  for (let i = 0; i < dive.length; i++) { const t = i / SR; ph += TAU * (90 + 200 * Math.exp(-t / 0.06)) * q / SR; dive[i] = Math.sin(ph) * Math.exp(-t / 0.09) * Math.min(1, t / 0.002); }
  const rustle = grains(r, 0.4, { rate: 420, g: 0.006, lo: 280 * q, hi: 2100 * q, shape: (u) => 0.3 + 0.7 * u });
  return mix(0.62, [[dive, 0, 0.9], [whoosh(r, 0.3, 1600 * q, 320 * q, 1.2, 0.25), 0, 0.5], [bubbles(r, 0.22, 60, 160 * q, 520 * q, 0.01, 0.03), 0.02, 0.7], [rustle, 0.16, 1.0]]);
});
// 长跑：线被慢慢绷直——卸力器咔哒越来越密、越来越响（和冲刺 fish_surge 反过来：那个一下猛、越来越稀），底下一根绷紧的线音往上走
const dragRise = (r, len, rate0, rate1) => { const x = zeros(secs(len + 0.02)); let t = 0; while (t < len) { const u = t / len, f = 3300 + r() * 1300; add(x, knock([[f, 1, 0.003], [f * 1.57, 0.45, 0.002]], 0.008), at(t), (0.5 + 0.3 * r()) * (0.25 + 0.75 * u)); t += (0.8 + 0.4 * r()) / (rate0 + (rate1 - rate0) * u); } return x; };
fam('fish_run', -5, (r, q) => {
  const line = chirp(0.5, (u) => (820 + 260 * u) * q, (u) => Math.min(1, u * 3) * (u < 0.92 ? 1 : (1 - u) / 0.08) * 0.5, 0.35);
  return mix(0.56, [[dragRise(r, 0.5, 14, 70), 0, 1.6], [line, 0, 0.08], [whoosh(r, 0.5, 500 * q, 1300 * q, 1.0, 0.9), 0, 0.12]]);
}, { squash: 12 });  // 咔哒很尖，先压掉 12 dB 峰值，响度才拉得上去（9 dB 时只到 -22.3 LUFS，录像里比别的预兆轻）
// 打转：身子卷起来——一股水声一圈圈地晃（带通中心和音量每秒约 6 圈一起一落），带一点颤的“呜呜”和散开的水泡
fam('fish_spin', -5, (r, q) => {
  const n = secs(0.6), w = white(n, r), f = new SVF(), sw = zeros(n); let ph = 0, cp = 0;
  for (let i = 0; i < n; i++) {
    const u = i / n, rate = 5 + 3 * u; cp += TAU * rate / SR; const c = 0.5 + 0.5 * Math.sin(cp);
    if ((i & 15) === 0) f.set((520 + 1500 * c) * q, 2.2);
    f.tick(w[i]); const env = hump(u) ** 0.7;
    ph += TAU * (560 + 160 * Math.sin(cp)) * q / SR;
    sw[i] = (f.bp * (0.45 + 0.55 * c) + Math.sin(ph) * 0.06 * (0.4 + 0.6 * c)) * env;
  }
  return mix(0.66, [[sw, 0, 1], [bubbles(r, 0.5, 40, 300 * q, 1100 * q, 0.006, 0.02, (u) => hump(u)), 0.04, 0.45]]);
});
// 装死醒来：翻着的鱼“咕嘟、咕嘟”两下（像心跳，第二下更响更高），紧跟一下短促的甩水
fam('fish_feint', -5, (r, q) => {
  const gulp = (f) => mix(0.2, [[bubble(f * q, 0.03, 0.7), 0, 1], [thump(r, 170 * q, 85 * q, 0.045), 0, 0.8]]);
  return mix(0.58, [[gulp(240), 0, 0.7], [gulp(290), 0.17, 1], [burst(r, 0.09, 0.001, 0.02, 700, 5200), 0.33, 0.55], [bubbles(r, 0.12, 80, 500 * q, 1600 * q, 0.004, 0.012), 0.33, 0.5]]);
});
// 破绽“叮”：清亮的两个音往上跳（G6 → D7，相隔 0.055 秒，玻璃似的泛音），底下一下短的水“噗”托住，听着爽快；
// 和庆祝（rare_ding 一口大钟、catch_ok 乐句）分开：短、两个音、往上
fam('fish_chance', -4, (r, q) => {
  const bell = (f, d) => knock([[f, 1, d], [f * 2.003, 0.32, d * 0.55], [f * 3.01, 0.14, d * 0.3], [f * 1.003, 0.4, d]], d * 1.1);
  return mix(0.62, [[bell(1568 * q, 0.32), 0, 0.75], [bell(2349 * q, 0.42), 0.055, 1], [burst(r, 0.012, 0.0003, 0.003, 3000, 11000), 0, 0.3],
    [thump(r, 210 * q, 110 * q, 0.03), 0, 0.35], [grains(r, 0.18, { rate: 260, g: 0.0015, lo: 6500, hi: 12500 }), 0.06, 0.12]]);
});
// 水草沙沙（持续声，缠在水草里时由 fishing_feel.gd 每帧续，越缠越久越响）：水下的叶子被扯来扯去——
// 闷着的沙沙颗粒（300～2400 Hz），每个循环 3 阵（加 5 阵的小起伏），偶尔一两个小水泡，底下一层很低的水流。两个变体，每次缠住挑一个。
const weeds_v = (cycles) => (r, n, len) => {
  const m = 2 * n, raw = zeros(m), x = zeros(m), body = tile2(white(n, r)), gn = secs(0.006), cnt = Math.round(520 * len);
  for (let k = 0; k < cnt; k++) {
    const p = Math.floor(r() * n), g = (0.3 + 0.7 * r()) * (r() < 0.5 ? -1 : 1), grain = zeros(gn);
    for (let i = 0; i < gn; i++) grain[i] = (r() * 2 - 1) * g * Math.exp(-i / (gn / 3));
    add(raw, grain, p); add(raw, grain, p + n);
  }
  hp(raw, 300); lp(raw, 2400); toRms(raw, n, 1);
  for (let k = 0; k < 5; k++) { const t = r() * len, b = bubble(260 + r() * 500, 0.012 + 0.01 * r(), 0.5); add(raw, b, at(t), 0.8); add(raw, b, at(t) + n, 0.8); }
  lp(body, 380); toRms(body, n, 0.35);
  const ph = r() * TAU;
  for (let i = 0; i < m; i++) { const a = 0.55 + 0.32 * Math.sin(TAU * cycles * i / n + ph) + 0.13 * Math.sin(TAU * 5 * i / n); x[i] = raw[i] * a + body[i]; }
  return x;
};
LOOP('fish_weeds', 1.2, -9, weeds_v(3));
LOOP('fish_weeds_1', 1.2, -9, weeds_v(4));
// 打击感的材料层（2026-11-15 用户：砍树、敲石头、割草没有打击感；ui/clear_farm/hit_feel.gd、config/hit_feel.json）：
// 工具接触声照旧是真实录音（chop、rock_hit、grass_cut），这里叠一层材料声，最后一下另有更重的一层。每种三个变体（音高 1、1.06、0.94）。
// hit_wood 木头闷响：低频“咚”加木头箱体的几个共振和一点纤维撕裂的噪声
fam('hit_wood', -7, (r, q) => mix(0.4, [[thump(r, 165 * q, 82 * q, 0.06), 0, 1], [knock([[(190 + r() * 20) * q, 1, 0.07], [430 * q, 0.55, 0.045], [960 * q, 0.22, 0.025]], 0.16), 0, 0.8],
  [burst(r, 0.06, 0.0008, 0.012, 350, 2600), 0.002, 0.45], [grains(r, 0.12, { rate: 140, g: 0.005, lo: 600, hi: 3500 }), 0.01, 0.3]]));
// hit_stone 石头清脆：高频的几个共振“叮”、极短的高频脆响和一点碎砂
fam('hit_stone', -7, (r, q) => mix(0.35, [[knock([[(2950 + r() * 150) * q, 1, 0.08], [4700 * q, 0.6, 0.06], [6500 * q, 0.35, 0.045], [1180 * q, 0.45, 0.05]], 0.15), 0, 0.9],
  [burst(r, 0.012, 0.0002, 0.0018, 2000, 12000), 0, 0.8], [grains(r, 0.1, { rate: 260, g: 0.002, lo: 3000, hi: 9000 }), 0.006, 0.35]]));
// hit_grass 草的“唰”：短促上扬的风声加密密的草叶断开的细颗粒
fam('hit_grass', -9, (r, q) => mix(0.3, [[whoosh(r, 0.14, 1800 * q, 6500 * q, 1.3, 0.35), 0, 0.8], [grains(r, 0.12, { rate: 1100, g: 0.0015, lo: 3500, hi: 11000 }), 0.03, 1]]));
// fin_wood 最后一下木头断开：几声连着的劈裂、一声闷的木头呻吟和低沉的一下
fam('fin_wood', -4, (r, q) => mix(0.9, [[burst(r, 0.03, 0.0003, 0.004, 900, 9000), 0, 0.9], [burst(r, 0.03, 0.0003, 0.004, 700, 8000), 0.035, 0.7], [burst(r, 0.03, 0.0003, 0.005, 600, 7000), 0.08, 0.5],
  [knock([[(150 + r() * 15) * q, 1, 0.1], [340 * q, 0.6, 0.07], [780 * q, 0.3, 0.04]], 0.3), 0, 0.9], [creak(r, 0.35, 320 * q, 170 * q), 0.03, 0.35], [thump(r, 95 * q, 45 * q, 0.12), 0.01, 1],
  [grains(r, 0.45, { rate: 220, g: 0.004, lo: 700, hi: 4500, shape: (u) => (1 - u) ** 1.5 }), 0.04, 0.5]]));
// fin_stone 石头碎开：低沉的一下、裂开的大噪声、碎石块各自落地的小“嗒”
fam('fin_stone', -4, (r, q) => { const x = mix(0.9, [[thump(r, 105 * q, 48 * q, 0.1), 0, 1], [burst(r, 0.08, 0.0005, 0.014, 300, 9000), 0, 0.9], [burst(r, 0.05, 0.0005, 0.01, 500, 7000), 0.03, 0.6],
  [grains(r, 0.5, { rate: 360, g: 0.004, lo: 600, hi: 7000, shape: (u) => (1 - u) ** 1.4 }), 0.02, 0.8]]);
  for (let k = 0; k < 6; k++) add(x, knock([[(1800 + r() * 2200) * q, 1, 0.02], [(4200 + r() * 1500) * q, 0.4, 0.012]], 0.05), at(0.12 + r() * 0.45), 0.25 + 0.3 * r());
  return x; });
// land_thud 大树倒地：很低的闷响、地面的一阵隆隆、枝叶拍在地上的沙沙和几根树枝折断
fam('land_thud', -3, (r, q) => { const x = mix(1.3, [[thump(r, 72 * q, 34 * q, 0.22), 0, 1], [burst(r, 0.3, 0.004, 0.08, 40, 450), 0, 0.8],
  [grains(r, 0.8, { rate: 420, g: 0.005, lo: 1400, hi: 7000, shape: (u) => (1 - u) ** 1.2 }), 0.01, 0.55]]);
  for (let k = 0; k < 3; k++) add(x, burst(r, 0.03, 0.0003, 0.005, 800, 6000), at(0.02 + r() * 0.25), 0.3 + 0.2 * r());
  return x; });
// ---------- 缠水草磨线、断线（2026-11-15 用户：“被水草给缠住之后，是有什么惩罚吗？我也没看出来”，方案第十一节）----------
// 磨线“吱”：尼龙线在硬草茎上一顿一顿地蹭（粘滑摩擦）——一串很密的脉冲（每秒 90～140 下）开合一个往上拐的细音（1.3～1.9 kHz），
// 带一层窄带的嘶（毛刺），尾巴一点湿的水声；0.16 秒，fishing_feel.gd 缠住时按磨了几成越放越密、越响、越高。3 个变体。
fam('fish_fray', -6, (r, q) => {
  const len = 0.16, f0 = (1300 + 300 * r()) * q, rate = 90 + 50 * r();
  const squeak = pulses(len, (u) => f0 * (1 + 0.35 * Math.sin(Math.PI * u)), rate, 0.45, (u) => Math.min(1, u * 12) * (1 - u) ** 0.6, 0.35);
  return mix(0.2, [[squeak, 0, 1], [rasp(r, len, 3200 * q, 6, rate, 0.6), 0, 0.35], [grains(r, 0.12, { rate: 160, g: 0.002, lo: 1800, hi: 7000 }), 0.02, 0.18]]);
});
// 断线“啪”：绷紧的线突然断开——一下很脆的爆裂（宽带噪声 0.3 毫秒起音），线头弹回去“咻”的一下（带通 3.5 kHz 往下滑到 700 Hz），
// 底下一下短的低音“嘣”（线的余震），最后一点水花。和地图上的 fish_snap（金属卡扣声）分开，全屏画面断线那一下放。
S('fish_line_snap', -2, (r) => {
  const twang = zeros(secs(0.32)); let ph = 0;
  for (let i = 0; i < twang.length; i++) { const t = i / SR; ph += TAU * (210 + 520 * Math.exp(-t / 0.03)) / SR; twang[i] = Math.sin(ph) * Math.exp(-t / 0.07) * Math.min(1, t / 0.001); }
  return mix(0.5, [[burst(r, 0.03, 0.0003, 0.004, 1800, 14000), 0, 1], [burst(r, 0.05, 0.0005, 0.012, 600, 5000), 0.003, 0.5], [twang, 0.002, 0.55],
    [whoosh(r, 0.24, 3500, 700, 1.6, 0.15), 0.01, 0.55], [bubbles(r, 0.12, 60, 500, 1800, 0.004, 0.012), 0.18, 0.25]]);
});
// 按响度拉齐（变体只差音高和随机成分，按峰值归一时响度会差 4 dB 以上）：预兆 -21 LUFS（介于冲刺和拽一下之间，压得过持续声），
// 破绽“叮”-19，水草沙沙 -24（程序再按缠的程度往下调）；峰值不超过 cap
const toLufs = (id, target, cap) => { const f = SFXDEF[id]; SFXDEF[id] = () => { const x = f(), g = db(target - lufs([x])), p = peak(x) * g; return scale(x, p > db(cap) ? g * db(cap) / p : g); }; };
for (const b of ['fish_leap', 'fish_burrow', 'fish_run', 'fish_spin', 'fish_feint']) for (const s of ['', '_1', '_2']) toLufs(b + s, -21, -3);
for (const s of ['', '_1', '_2']) toLufs('fish_chance' + s, -19, -2);
for (const id of ['fish_weeds', 'fish_weeds_1']) toLufs(id, -24, -6);
for (const s of ['', '_1', '_2']) toLufs('fish_fray' + s, -22, -4);  // 磨线吱吱：比水草沙沙亮一点，程序再按磨了几成往下调
toLufs('fish_line_snap', -15, -1);  // 断线啪：和钓起那一下的响度一档

export const SFX = SFXDEF;
export const AMB = AMBDEF;

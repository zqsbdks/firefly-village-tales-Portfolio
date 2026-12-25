// 斗虫红血警报（2026-11-19）：每个场地一条两小节的循环警报，和该场地斗虫曲同拍；曲子本身不动。
// 一圈 = 该曲两小节（曲子小节数都是偶数，起拍对齐后和曲子同相位）。清单 bpm 记成 bars*120/(e-s)，游戏里 240/bpm 秒就是一圈。
// 用户选定“低沉钟锣急敲＋上行警示音”：12 个场地各换钟音色、鼓和警示音，节奏相同。
const clickNoise = (n, r, tau) => { const c = zeros(n); for (let i = 0; i < c.length; i++) c[i] = (r() * 2 - 1) * Math.exp(-i / (tau * SR)); return c; };
import * as inst from './inst.mjs';
import { SR, TAU, zeros, secs, add, addWrap, db, mtof, lufs, scale, lp, hp, fade, rng, modal } from './dsp.mjs';
import fs from 'node:fs';

const loops = JSON.parse(fs.readFileSync(new URL('../external/ace_battle/loops.json', import.meta.url)));

// 波形按相位生成：sine、square、saw、tri
function wave(kind, ph) {
  const u = ph - Math.floor(ph);
  if (kind === 'square') return u < 0.5 ? 1 : -1;
  if (kind === 'saw') return 2 * u - 1;
  if (kind === 'tri') return 4 * Math.abs(u - 0.5) - 1;
  return Math.sin(TAU * u);
}
// 一个音：f(t) 给频率（赫兹），秒；att/rel 起止包络；breath 加气声
function tone(kind, f, dur, { att = 0.008, rel = 0.03, cut = 0, breath = 0, vib = 0, vibHz = 5.5, seed = 1 } = {}) {
  const n = secs(dur + rel), r = rng(seed), x = zeros(n), fn = typeof f === 'number' ? () => f : f;
  let ph = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    ph += fn(t) * (1 + vib * Math.sin(TAU * vibHz * t)) / SR;
    const env = Math.min(1, t / att) * (t < dur ? 1 : Math.max(0, 1 - (t - dur) / rel));
    x[i] = (wave(kind, ph) + breath * (r() * 2 - 1)) * env;
  }
  if (cut) lp(x, cut);
  return x;
}
const pitched = (name, note, d) => { const s = inst[name](note, d, 0.8, { att: 0.01, rel: 0.1 }); return s.L ?? s; };
const perc = (kind, seed = 5) => inst.perc(kind, 0.9, { seed });

// 红血警报定为候选 C（2026-11-19 用户选定）：钟锣每半拍急敲、低鼓压拍、每两拍一记短促上行警示音。
// 各场地换钟的音色（泛音比、衰减）、低鼓和警示音的音色，音高跟曲子的调（root）。一圈 8 拍。
const root = { prac: 10, field: 4, water: 7, forest: 9, hall: 6, fest: 5, final: 9, cave: 9, boss: 4, lacquer: 6, stone: 6, master: 9 };
const track = { prac: 'battle_prac', field: 'bt_field', water: 'bt_water', forest: 'bt_forest', hall: 'bt_hall', fest: 'bt_fest', final: 'bt_final', cave: 'bt_cave', boss: 'bt_boss', lacquer: 'bt_hall', stone: 'bt_hall', master: 'bt_final' };

// 钟：基音加几个泛音（比例, 相对音量），decay 为基音衰减秒数
const GONG = [[1, 1], [1.47, 0.7], [2.09, 0.55], [2.57, 0.4], [3.4, 0.25]];
const BELL = [[1, 1], [2.76, 0.5], [5.4, 0.25], [8.9, 0.1]];
const WOOD = [[1, 1], [2.53, 0.4], [4.2, 0.15]];
const HORN = [[1, 1], [2, 0.7], [3, 0.5], [4, 0.35], [5, 0.2]];
const IRON = [[1, 1], [2.32, 0.6], [3.9, 0.45], [5.7, 0.3]];
const CHIME = [[1, 1], [2.4, 0.5], [5.1, 0.3]];
function bell(m, parts, decay) {
  const f = mtof(m), x = modal(parts.map(([r, g]) => [f * r, g, decay / Math.sqrt(r)]), secs(decay * 1.6 + 0.05));
  add(x, hp(clickNoise(secs(0.004), rng(m), 0.0008), 2500), 0, 0.25);
  return fade(x, 0.0005, 0.02);
}
// 每个场地：钟(音级偏移, 泛音, 衰减)，鼓(音色)，警示音(波形, 起始音级偏移, 滤波, 每两拍位置偏移)
const cfg = {
  prac:    { gong: [72, WOOD, 0.12],  thud: () => lp(perc('kick'), 200),  chirp: ['tri', 72, 5200], gain: 0.9 },
  field:   { gong: [76, CHIME, 0.4],  thud: () => perc('okedo'),          chirp: ['sine', 72, 6000], gain: 0.95 },
  water:   { gong: [84, BELL, 0.7],   thud: () => lp(perc('kick'), 220),  chirp: ['sine', 79, 8000], gain: 0.9 },
  forest:  { gong: [64, HORN.slice(0, 3), 0.3], thud: () => perc('shime'), chirp: ['tri', 67, 4200], gain: 1 },
  hall:    { gong: [48, GONG, 1.0],   thud: () => lp(perc('taiko'), 260), chirp: ['tri', 60, 3600], gain: 1 },
  fest:    { gong: [80, BELL, 0.45],  thud: () => lp(perc('kick'), 240),  chirp: ['saw', 65, 3800], gain: 0.9 },
  final:   { gong: [43, GONG, 1.3],   thud: () => lp(perc('odaiko'), 200), chirp: ['saw', 57, 2600], gain: 1 },
  cave:    { gong: [31, HORN, 1.6],   thud: () => lp(perc('odaiko'), 160), chirp: ['saw', 43, 900], gain: 1.1 },
  boss:    { gong: [55, IRON, 0.5],   thud: () => lp(perc('kick'), 170),  chirp: ['square', 62, 3400], gain: 1 },
  lacquer: { gong: [70, WOOD, 0.18],  thud: () => perc('hyoshi'),         chirp: ['sine', 79, 7000], gain: 0.95 },
  stone:   { gong: [60, BELL, 1.0],   thud: () => perc('okedo'),          chirp: ['tri', 55, 2400], gain: 1 },
  master:  { gong: [36, GONG, 2.0],   thud: () => lp(perc('taiko'), 220), chirp: ['saw', 52, 2000], gain: 1 },
};
const designs = Object.fromEntries(Object.entries(cfg).map(([p, c]) => [p, (put, m, B) => {
  const g = bell(m + c.gong[0], c.gong[1], c.gong[2]);
  for (let j = 0; j < 16; j++) put(g, j * 0.5, (j % 2 ? 0.6 : 0.95) * c.gain, j % 2 ? 0.2 : -0.2);
  const thud = c.thud();
  for (let k = 0; k < 8; k += 2) put(thud, k, 0.8, 0);
  const f0 = mtof(m + c.chirp[1]);
  const up = tone(c.chirp[0], (t) => f0 * Math.pow(2, t / 0.28), 0.28, { att: 0.01, rel: 0.02, cut: c.chirp[2] });
  for (const k of [1, 3, 5, 7]) put(up, k, 0.7, 0);
}]));

function alarm(profile) {
  const t = loops[track[profile]], n = Math.round((t.e - t.s) / t.bars * 2 * SR), L = zeros(n), R = zeros(n);
  const put = (sound, beat, gain, pan) => {
    const a = (Math.max(-1, Math.min(1, pan)) + 1) * Math.PI / 4;
    addWrap(L, sound, beat * n / 8, gain * Math.cos(a));
    addWrap(R, sound, beat * n / 8, gain * Math.sin(a));
  };
  designs[profile](put, root[profile], (t.e - t.s) / t.bars / 4);
  // 响度对齐后用软限幅收住峰值
  const g = db(-17 - lufs([L, R]));
  for (const x of [L, R]) { scale(x, g); for (let i = 0; i < n; i++) x[i] = Math.tanh(x[i]); }
  return { L, R };
}

export const ALARMS = {};
for (const p of Object.keys(designs)) {
  const t = loops[track[p]];
  ALARMS['al_' + p] = { kind: 'music', external: true, loop: true, bpm: t.bars * 120 / (t.e - t.s), vol_db: 0, make: () => alarm(p) };
}

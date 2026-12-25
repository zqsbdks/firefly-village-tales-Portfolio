// 红血警报三个候选（2026-11-19，供用户挑选）：A 电子蜂鸣、B 上下扫频警笛、C 低钟急敲加上行警示音。
// 都按练习曲 battle_prac 的两小节一圈对拍。用法：node battle_alarm_candidates.mjs <输出目录>，写出 a.wav b.wav c.wav（32 kHz 立体声）。
import fs from 'node:fs';
import path from 'node:path';
import * as inst from './inst.mjs';
import { SR, TAU, zeros, secs, addWrap, db, lufs, scale, lp, hp, wavBytes } from './dsp.mjs';

const loops = JSON.parse(fs.readFileSync(new URL('../external/ace_battle/loops.json', import.meta.url)));
const t = loops.battle_prac, N = Math.round((t.e - t.s) / t.bars * 2 * SR), B = (t.e - t.s) / t.bars / 4;
const wave = (k, ph) => { const u = ph - Math.floor(ph); return k === 'square' ? (u < 0.5 ? 1 : -1) : k === 'saw' ? 2 * u - 1 : k === 'tri' ? 4 * Math.abs(u - 0.5) - 1 : Math.sin(TAU * u); };
function tone(kind, f, dur, att = 0.004, rel = 0.01) {
  const x = zeros(secs(dur + rel)); let ph = 0;
  for (let i = 0; i < x.length; i++) { const s = i / SR; ph += (typeof f === 'number' ? f : f(s)) / SR; x[i] = wave(kind, ph) * Math.min(1, s / att) * (s < dur ? 1 : Math.max(0, 1 - (s - dur) / rel)); }
  return x;
}
function make(build, target) {
  const L = zeros(N), R = zeros(N);
  build((snd, beat, g = 1, pan = 0) => { const a = (pan + 1) * Math.PI / 4; addWrap(L, snd, beat * N / 8, g * Math.cos(a)); addWrap(R, snd, beat * N / 8, g * Math.sin(a)); });
  const g = db(target - lufs([L, R]));
  for (const x of [L, R]) { scale(x, g); for (let i = 0; i < N; i++) x[i] = Math.tanh(x[i]); }
  return [L, R];
}
const cands = {
  // A：高频清脆的“嘀嘀嘀嘀”，四连短哔，每两拍一组，组间加一记高哔收尾
  a: () => make((put) => {
    const beep = tone('square', 2637, 0.045, 0.002, 0.008);
    for (const k of [0, 2, 4, 6]) for (let j = 0; j < 4; j++) put(beep, k + j * 0.25, 0.9);
    put(tone('square', 3136, 0.09, 0.002, 0.01), 1.5, 0.8); put(tone('square', 3136, 0.09, 0.002, 0.01), 3.5, 0.8);
    put(tone('square', 3136, 0.09, 0.002, 0.01), 5.5, 0.8); put(tone('square', 3136, 0.09, 0.002, 0.01), 7.5, 0.8);
  }, -14),
  // B：紧急警笛，呜—哇—呜—哇，两拍一升、两拍一降，锯齿加滤波，持续不断
  b: () => make((put) => {
    const lo = 640, hi = 1240;
    const sw = tone('saw', (s) => lo * Math.pow(hi / lo, s < 2 * B ? s / (2 * B) : Math.max(0, 2 - s / (2 * B))), 4 * B, 0.01, 0.02);
    lp(sw, 3800);
    for (const k of [0, 4]) put(sw, k, 0.85);
  }, -14),
  // C：低沉钟锣每半拍急敲，每两拍一记短促上行三连音警示
  c: () => make((put) => {
    const gong = lp(inst.perc('kane'), 1800), dong = lp(inst.perc('taiko'), 260);
    for (let j = 0; j < 16; j++) put(gong, j * 0.5, j % 2 ? 0.6 : 0.95);
    for (let k = 0; k < 8; k += 2) put(dong, k, 0.8);
    const up = tone('tri', (s) => 520 * Math.pow(2, s / 0.28 * 1), 0.28, 0.01, 0.02);
    for (const k of [1, 3, 5, 7]) put(up, k, 0.7);
  }, -14),
};
const out = process.argv[2]; fs.mkdirSync(out, { recursive: true });
for (const [id, f] of Object.entries(cands)) { const ch = f(); fs.writeFileSync(path.join(out, id + '.wav'), wavBytes(ch)); console.log(id, (N / SR).toFixed(3), 's', lufs(ch).toFixed(1), 'LUFS'); }

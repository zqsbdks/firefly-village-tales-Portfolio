// 作曲与编曲（2026-11-09）：旋律记谱、和弦、伴奏型、按乐器渲染、混响、总线压缩限幅、响度统一、循环接缝。
//
// 旋律记谱：空格分开，音名＋八度＋时值，例如 "d5q e5e f#5e a5h | ..."。
//   时值 w 全音符 h 二分 q 四分 e 八分 s 十六分 t 三连八分 T 三连四分 x 三连十六分，后加 . 为附点，几个字母相加（he = 2.5 拍）；
//   不写时值沿用上一个；r 休止；_q 把上一个音延长一拍；c4+e4+g4q 和音；
//   后缀 > 重音 ' 断奏 ~ 连到下一个音 ^ 从上方全音倚音 v 从下方倚音；{p} {mf} {f} 换力度；| 小节线（会检查拍数）。
// 和弦："G | D/F# | Em7 Am7 | D7sus4:3 D7:1"，一小节几个和弦平分，:拍数 指定长度，% 同上一个。
import { SR, rng, hash, mtof, db, clamp, zeros, add, panGains, scale, hp, filt, biquad, lufs, compress, limit, reverb, todb } from './dsp.mjs';
import * as I from './inst.mjs';

const LET = { c: 0, d: 2, e: 4, f: 5, g: 7, a: 9, b: 11 };
export function midi(s) {
  const mm = /^([a-g])([#b]?)(\d)$/.exec(s);
  if (!mm) throw new Error('音名不对：' + s);
  return 12 * (Number(mm[3]) + 1) + LET[mm[1]] + (mm[2] === '#' ? 1 : mm[2] === 'b' ? -1 : 0);
}
const NAMES = ['c', 'c#', 'd', 'eb', 'e', 'f', 'f#', 'g', 'ab', 'a', 'bb', 'b'];
export const noteName = (m) => NAMES[((m % 12) + 12) % 12] + (Math.floor(m / 12) - 1);
const DUR = { w: 4, h: 2, q: 1, e: 0.5, s: 0.25, t: 1 / 3, T: 2 / 3, x: 1 / 6 };
const DYN = { pp: 0.35, p: 0.48, mp: 0.6, mf: 0.72, f: 0.85, ff: 0.97 };
function durOf(code) {
  let d = 0;
  for (let i = 0; i < code.length; i++) { const c = code[i]; if (c === '.') continue; let v = DUR[c]; if (code[i + 1] === '.') v *= 1.5; d += v; }
  return d;
}
export function parseMel(str, meter = 4, label = '') {
  const out = [];
  let b = 0, dur = 1, vel = DYN.mf, bs = 0, bar = 1;
  const bad = (x) => { throw new Error(`${label} 第 ${bar} 小节是 ${+x.toFixed(3)} 拍，应为 ${meter} 拍`); };
  for (const tok of str.trim().split(/\s+/)) {
    if (!tok) continue;
    if (tok === '|') { if (Math.abs(b - bs - meter) > 1e-6) bad(b - bs); bs = b; bar++; continue; }
    if (tok[0] === '{') { vel = DYN[tok.slice(1, -1)] ?? vel; continue; }
    let mm = /^_([whqesTtx.]+)$/.exec(tok);
    if (mm) { const d = durOf(mm[1]); if (out.length) out[out.length - 1].d += d; b += d; continue; }
    mm = /^(r|[a-g][#b]?\d(?:\+[a-g][#b]?\d)*)([whqesTtx.]*)([>'~^v]*)$/.exec(tok);
    if (!mm) throw new Error(`${label} 记谱看不懂：${tok}`);
    if (mm[2]) dur = durOf(mm[2]);
    if (mm[1] !== 'r') {
      const ms = mm[1].split('+').map(midi), art = mm[3];
      out.push({ b, d: art.includes("'") ? dur * 0.5 : dur, m: ms.length === 1 ? ms[0] : ms, v: vel * (art.includes('>') ? 1.15 : 1), acc: art.includes('>'), slur: art.includes('~'), grace: art.includes('^') ? 2 : art.includes('v') ? -2 : 0 });
    }
    b += dur;
  }
  if (str.includes('|') && b - bs > 1e-6 && Math.abs(b - bs - meter) > 1e-6) bad(b - bs);
  return { notes: out, beats: b };
}

const QUAL = {
  '': [0, 4, 7], m: [0, 3, 7], 7: [0, 4, 7, 10], maj7: [0, 4, 7, 11], m7: [0, 3, 7, 10], m7b5: [0, 3, 6, 10], dim: [0, 3, 6], dim7: [0, 3, 6, 9],
  aug: [0, 4, 8], sus2: [0, 2, 7], sus4: [0, 5, 7], '7sus4': [0, 5, 7, 10], add9: [0, 4, 7, 14], madd9: [0, 3, 7, 14], 6: [0, 4, 7, 9], m6: [0, 3, 7, 9],
  9: [0, 4, 7, 10, 14], maj9: [0, 4, 7, 11, 14], m9: [0, 3, 7, 10, 14], 5: [0, 7], 69: [0, 4, 7, 9, 14], m11: [0, 3, 7, 10, 17], '7b9': [0, 4, 7, 10, 13], mmaj7: [0, 3, 7, 11],
};
const PCN = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
export function chord(sym) {
  const mm = /^([A-G])([#b]?)([a-z0-9#]*)(?:\/([A-G])([#b]?))?$/.exec(sym);
  if (!mm || !(mm[3] in QUAL)) throw new Error('和弦看不懂：' + sym);
  const acc = (a) => (a === '#' ? 1 : a === 'b' ? -1 : 0);
  const root = (PCN[mm[1]] + acc(mm[2]) + 12) % 12, ints = QUAL[mm[3]];
  return { sym, root, ints, pcs: ints.map((i) => (root + i) % 12), bass: mm[4] ? (PCN[mm[4]] + acc(mm[5]) + 12) % 12 : root };
}
export function parseChords(str, meter = 4) {
  const out = [];
  let b = 0, last = null;
  for (const bar of str.split('|')) {
    const toks = bar.trim().split(/\s+/).filter(Boolean);
    if (!toks.length) continue;
    const spec = toks.map((t) => { const [s, d] = t.split(':'); return { s, d: d ? Number(d) : null }; });
    const fixed = spec.reduce((a, x) => a + (x.d ?? 0), 0), free = spec.filter((x) => x.d === null).length;
    for (const x of spec) {
      const d = x.d ?? (meter - fixed) / free, c = x.s === '%' ? last : chord(x.s);
      out.push({ ...c, b, d }); last = c; b += d;
    }
  }
  return out;
}
const pcOf = (m) => ((m % 12) + 12) % 12;
export function bassNote(c, lo = 40) { return lo + ((c.bass - pcOf(lo)) + 12) % 12; }
// 和弦排位：在 [lo, hi] 里排 n 个音，挑和上一个排位走得最近的
export function voice(c, lo, hi, prev, n = 4) {
  const pcs = [...new Set(c.pcs)], cands = [];
  for (let r0 = 0; r0 < pcs.length; r0++) {
    const order = pcs.slice(r0).concat(pcs.slice(0, r0)), notes = [];
    let cur = lo - 1;
    for (let k = 0; notes.length < n; k++) { const pc = order[k % order.length]; let m = cur + 1; while (pcOf(m) !== pc) m++; notes.push(m); cur = m; }
    cands.push(notes);
  }
  const ok = cands.filter((v) => v[v.length - 1] <= hi + 2);
  const pool = ok.length ? ok : cands;
  if (!prev) return pool.reduce((a, v) => (v[v.length - 1] < a[a.length - 1] ? v : a));
  const cost = (v) => v.reduce((s, m, i) => s + Math.abs(m - (prev[i] ?? prev[prev.length - 1])), 0);
  return pool.reduce((a, v) => (cost(v) < cost(a) ? v : a));
}

// ---------- 乐器表 ----------
const W = I.WIND;
export const INST = {
  koto: { fn: I.koto }, shamisen: { fn: I.shamisen }, biwa: { fn: I.biwa }, harp: { fn: I.harp },
  nylon: { fn: I.nylon }, steel: { fn: I.steelGtr }, uke: { fn: I.uke }, hawaii: { fn: I.hawaii, slide: true },
  bass: { fn: I.ubass }, pizz: { fn: I.pizz }, sbass: { fn: I.sbass },
  piano: { fn: I.piano, cache: true }, celesta: { fn: I.celesta, cache: true }, musicbox: { fn: I.musicbox, cache: true },
  glock: { fn: I.glock, cache: true }, vibes: { fn: I.vibes, cache: true }, marimba: { fn: I.marimba, cache: true },
  xylo: { fn: I.xylo, cache: true }, kalimba: { fn: I.kalimba, cache: true },
  strings: { fn: I.strings, cache: true },
  flute: { wind: W.flute }, shaku: { wind: W.shaku }, fue: { wind: W.fue }, ocarina: { wind: W.ocarina }, recorder: { wind: W.recorder },
  harmonica: { wind: W.harmonica }, accordion: { wind: W.accordion }, hichiriki: { wind: W.hichiriki }, clarinet: { wind: W.clarinet },
  cello: { wind: W.cello }, violin: { wind: W.violin }, section: { wind: W.section }, choir: { wind: W.choir },
  organ: { wind: W.organ, poly: true }, accChord: { wind: W.accChord, poly: true }, sho: { wind: W.sho, poly: true },
  brass: { wind: W.brass }, stab: { wind: W.brass, poly: true }, square: { wind: W.square }, pulse: { wind: W.pulse }, sawlead: { wind: W.sawlead },
  perc: { perc: true },
};

// ---------- 曲子 ----------
export class Song {
  constructor(id, o = {}) {
    Object.assign(this, { id, bpm: 90, meter: 4, loop: false, space: 'hall', lufs: -19, swing: 0, human: 1, tail: 4, wet: 1 }, o);
    this.parts = {}; this.ev = []; this.chords = []; this.sections = []; this.bar = 0; this.ritA = null;
  }
  part(name, inst, o = {}) { if (!INST[inst]) throw new Error('没有这种乐器：' + inst); this.parts[name] = { inst, pan: 0, vol: 0, send: 0.25, width: 1, ...o }; return this; }
  sec(label, bars, fn) { const x = new Sec(this, this.bar * this.meter, bars, label); fn && fn(x); this.sections.push({ label, bars }); this.bar += bars; return x; }
  rit(fromBar, toBar, factor) { this.ritA = { s: fromBar * this.meter, e: toBar * this.meter, f: factor }; return this; }
  tsec(b) {
    const spb = 60 / this.bpm, r = this.ritA;
    if (!r || b <= r.s) return b * spb;
    const k = (r.f - 1) / (r.e - r.s), lnT = (x) => (Math.abs(k) < 1e-9 ? x * spb : (60 / (this.bpm * k)) * Math.log(1 + k * x));
    if (b <= r.e) return r.s * spb + lnT(b - r.s);
    return r.s * spb + lnT(r.e - r.s) + (b - r.e) * 60 / (this.bpm * r.f);
  }
}
class Sec {
  constructor(S, b0, bars, label) { Object.assign(this, { S, b0, bars, label, len: bars * S.meter, ch: [] }); }
  chords(str) {
    this.ch = parseChords(str, this.S.meter).map((c) => ({ ...c, b: c.b + this.b0 }));
    const tot = this.ch.reduce((a, c) => a + c.d, 0);
    if (Math.abs(tot - this.len) > 1e-6) throw new Error(`${this.S.id}/${this.label} 和弦共 ${tot} 拍，段落是 ${this.len} 拍`);
    this.S.chords.push(...this.ch);
    return this;
  }
  // 稀疏的随机高音（萤火、雪光、风铃）
  sparkle(part, pcs, o = {}) {
    const r = rng(hash(this.S.id + part + this.b0)), lo = o.lo ?? 76, hi = o.hi ?? 93, ms = [];
    for (let m = lo; m <= hi; m++) if (pcs.includes(pcOf(m))) ms.push(m);
    for (let k = 0; k < (o.n ?? 6); k++) this.S.ev.push({ part, b: this.b0 + Math.round(r() * (this.len - 1) * 2) / 2, d: 1, m: ms[Math.floor(r() * ms.length)], v: (o.v ?? 0.3) * (0.6 + 0.4 * r()), chk: false });
    return this;
  }
  mel(part, str, o = {}) {
    const { notes, beats } = parseMel(str, this.S.meter, `${this.S.id}/${this.label}/${part}`);
    if ((o.at ?? 0) + beats > this.len + 1e-6) throw new Error(`${this.S.id}/${this.label}/${part} 旋律 ${beats} 拍，超出段落 ${this.len} 拍`);
    const tr = o.tr ?? 0;
    for (const n of notes) this.S.ev.push({ part, b: this.b0 + (o.at ?? 0) + n.b, d: n.d * (o.len ?? 1), m: Array.isArray(n.m) ? n.m.map((x) => x + tr) : n.m + tr, v: n.v * (o.v ?? 1), acc: n.acc, slur: n.slur, grace: n.grace, chk: o.chk ?? true });
    return this;
  }
  note(part, b, d, m, v = 0.7, o = {}) { this.S.ev.push({ part, b: this.b0 + b, d, m: typeof m === 'string' ? midi(m) : m, v, ...o }); return this; }
  hit(part, kind, b, v = 0.8, o = {}) { this.S.ev.push({ part, b: this.b0 + b, d: 0.25, kind, v, o }); return this; }
  drum(part, kind, pat, o = {}) {
    const step = o.step ?? 0.5, P = pat.replace(/\s+/g, ''), from = o.from ?? 0, to = o.to ?? this.len;
    let k = 0;
    for (let b = from; b < to - 1e-9; b += step, k++) {
      const c = P[k % P.length];
      if (c === '.') continue;
      this.hit(part, kind, b, (o.v ?? 0.7) * (c === 'X' ? 1.3 : c === 'o' ? 0.5 : 1), o.o ?? {});
    }
    return this;
  }
  roll(part, kind, b, len, o = {}) {
    const step = o.step ?? 0.125, v0 = o.v0 ?? 0.3, v1 = o.v1 ?? 0.9;
    for (let x = 0; x < len - 1e-9; x += step) this.hit(part, kind, b + x, v0 + (v1 - v0) * x / len, o.o ?? {});
    return this;
  }
  each(fn) { let prev = null; for (const c of this.ch) prev = fn(c, prev) ?? prev; return this; }
  // 分解和弦：b 低音 B 低音高八度，数字是排位里第几个音（超出往上一个八度），. 空，- 延长上一个
  arp(part, pat, o = {}) {
    const step = o.step ?? 0.5, toks = pat.trim().split(/\s+/), lo = o.lo ?? 55, hi = o.hi ?? 76, n = o.n ?? 4, blo = o.blo ?? 40;
    let prev = null;
    for (const c of this.ch) {
      const vo = voice(c, lo, hi, prev, n), bn = bassNote(c, blo); prev = vo;
      let k = 0;
      for (let b = c.b; b < c.b + c.d - 1e-9; b += step, k++) {
        const t = toks[k % toks.length];
        if (t === '.' || t === '-') continue;
        let m;
        if (t === 'b') m = bn; else if (t === 'B') m = bn + 12;
        else { const i = parseInt(t, 10); m = vo[i % vo.length] + 12 * Math.floor(i / vo.length); }
        let hold = 1;
        while (toks[(k + hold) % toks.length] === '-' && b + hold * step < c.b + c.d - 1e-9) hold++;
        const down = Math.abs(((b - this.b0) % this.S.meter + this.S.meter) % this.S.meter) < 1e-9;
        this.S.ev.push({ part, b, d: step * hold * (o.ring ?? 1), m, v: (o.v ?? 0.55) * (down ? o.acc ?? 1.12 : 1) });
      }
    }
    return this;
  }
  // 扫弦：D 下扫 U 上扫（小写轻），. 空，- 延长
  strum(part, pat, o = {}) {
    const step = o.step ?? 0.5, toks = pat.trim().split(/\s+/), lo = o.lo ?? 52, hi = o.hi ?? 71, n = o.n ?? 4;
    let prev = null;
    for (const c of this.ch) {
      const vo = voice(c, lo, hi, prev, n), bn = bassNote(c, o.blo ?? 40); prev = vo;
      let k = 0;
      for (let b = c.b; b < c.b + c.d - 1e-9; b += step, k++) {
        const t = toks[k % toks.length];
        if (t === '.' || t === '-') continue;
        let hold = 1;
        while (toks[(k + hold) % toks.length] === '-' && b + hold * step < c.b + c.d - 1e-9) hold++;
        const down = t === 'D' || t === 'd', ms = down ? [bn, ...vo] : [...vo];
        this.S.ev.push({ part, b, d: step * hold, m: ms, v: (o.v ?? 0.55) * (t === 'd' || t === 'u' ? 0.6 : 1), strum: down ? 'D' : 'U' });
      }
    }
    return this;
  }
  // 和弦重音：x 正常 X 重 o 轻
  block(part, pat, o = {}) {
    const step = o.step ?? 0.5, P = pat.replace(/\s+/g, ''), lo = o.lo ?? 55, hi = o.hi ?? 74, n = o.n ?? 4;
    let prev = null;
    for (const c of this.ch) {
      const vo = voice(c, lo, hi, prev, n); prev = vo;
      let k = 0;
      for (let b = c.b; b < c.b + c.d - 1e-9; b += step, k++) {
        const t = P[k % P.length];
        if (t === '.') continue;
        this.S.ev.push({ part, b, d: o.len ?? step, m: [...vo], v: (o.v ?? 0.5) * (t === 'X' ? 1.25 : t === 'o' ? 0.6 : 1) });
      }
    }
    return this;
  }
  pad(part, o = {}) {
    let prev = null;
    for (const c of this.ch) {
      const vo = voice(c, o.lo ?? 52, o.hi ?? 72, prev, o.n ?? 4); prev = vo;
      const ms = o.bass ? [bassNote(c, o.blo ?? 36), ...vo] : vo;
      this.S.ev.push({ part, b: c.b, d: c.d + (o.over ?? 0.05), m: ms, v: o.v ?? 0.45 });
    }
    return this;
  }
  // 低音：1 根音 5 五度 8 高八度 3 三度 7 七度 a 引到下一个根音 . 空 - 延长
  bass(part, pat, o = {}) {
    const step = o.step ?? 1, toks = pat.trim().split(/\s+/), lo = o.lo ?? 36, r = rng(hash(this.S.id + part + this.b0));
    this.ch.forEach((c, ci) => {
      const root = bassNote(c, lo), rootPc = c.root, nx = this.ch[ci + 1] ?? c;
      const third = c.pcs.find((p) => [3, 4].includes((p - rootPc + 12) % 12)) ?? (rootPc + 4) % 12;
      const sev = c.pcs.find((p) => [10, 11].includes((p - rootPc + 12) % 12)) ?? (rootPc + 10) % 12;
      const up = (pc) => root + ((pc - pcOf(root)) + 12) % 12;
      let k = 0;
      for (let b = c.b; b < c.b + c.d - 1e-9; b += step, k++) {
        const t = toks[k % toks.length];
        if (t === '.' || t === '-') continue;
        let hold = 1;
        while (toks[(k + hold) % toks.length] === '-' && b + hold * step < c.b + c.d - 1e-9) hold++;
        let m;
        if (t === '1') m = root; else if (t === '5') m = up((rootPc + 7) % 12); else if (t === '8') m = root + 12;
        else if (t === '3') m = up(third); else if (t === '7') m = up(sev);
        else if (t === 'a') { const nr = bassNote(nx, lo); m = nr + (r() < 0.6 ? -1 : 2); if (Math.abs(m - root) > 9) m = nr - 1; }
        else if (t === '4') m = up((rootPc + 5) % 12); else if (t === '6') m = up((rootPc + 9) % 12); else m = root;
        if (m < lo - 5) m += 12;
        this.S.ev.push({ part, b, d: step * hold * (o.len ?? 0.95), m, v: (o.v ?? 0.7) * (k === 0 ? 1.08 : 1) });
      }
    });
    return this;
  }
  // 副旋律：每个和弦按节奏挑离上一个音最近的和弦音
  counter(part, o = {}) {
    const rh = (o.rh ?? 'h h').trim().split(/\s+/).map(durOf), lo = o.lo ?? 60, hi = o.hi ?? 74;
    let last = o.start ?? Math.round((lo + hi) / 2), k = 0;
    for (const c of this.ch) {
      for (let b = c.b; b < c.b + c.d - 1e-9;) {
        const d = Math.min(rh[k++ % rh.length], c.b + c.d - b);
        const cand = [];
        for (let m = lo; m <= hi; m++) if (c.pcs.includes(pcOf(m)) && m !== last) cand.push(m);
        const m = cand.reduce((a, x) => (Math.abs(x - last) < Math.abs(a - last) ? x : a), cand[0] ?? last);
        this.S.ev.push({ part, b, d, m, v: o.v ?? 0.5 });
        last = m; b += d;
      }
    }
    return this;
  }
  // 筝的刮奏（さらりん）：在 pcs 这些音上从 from 刮到 to
  gliss(part, b, len, from, to, pcs, o = {}) {
    const a = typeof from === 'string' ? midi(from) : from, z = typeof to === 'string' ? midi(to) : to, ms = [];
    for (let m = Math.min(a, z); m <= Math.max(a, z); m++) if (pcs.includes(pcOf(m))) ms.push(m);
    if (a > z) ms.reverse();
    ms.forEach((m, i) => this.S.ev.push({ part, b: this.b0 + b + len * i / ms.length, d: 1, m, v: (o.v ?? 0.5) * (0.7 + 0.3 * i / ms.length), chk: false }));
    return this;
  }
}

// ---------- 渲染 ----------
const gauss = (r) => (r() + r() + r() - 1.5) * 1.15;
function mixMono(dst, src, at, g) { add(dst, src, Math.round(at * SR), g); }
export function renderSong(S) {
  const totalB = S.bar * S.meter, loopS = S.tsec(totalB);
  const N = Math.ceil((loopS + (S.loop ? 7 : S.tail)) * SR);
  const dL = zeros(N), dR = zeros(N), sL = zeros(N), sR = zeros(N);
  for (const [name, P] of Object.entries(S.parts)) {
    const inst = INST[P.inst], r = rng(hash(S.id + '/' + name));
    const evs = S.ev.filter((e) => e.part === name).sort((a, b) => a.b - b.b);
    if (!evs.length) continue;
    const M = zeros(N), L = zeros(N), R = zeros(N);
    let stereo = false;
    const when = (e) => {
      let b = e.b;
      if (S.swing && Math.abs((b % 1) - 0.5) < 1e-6) b += S.swing / 6;
      return S.tsec(b) + gauss(r) * (inst.perc ? 0.0025 : 0.006) * S.human + (P.delay ?? 0);
    };
    const durS = (e) => S.tsec(e.b + e.d) - S.tsec(e.b);
    if (inst.perc) {
      const cache = new Map();
      evs.forEach((e, i) => {
        const key = e.kind + '|' + Math.round(e.v * 12) + '|' + (i % 3) + '|' + JSON.stringify(e.o ?? {});
        if (!cache.has(key)) cache.set(key, I.perc(e.kind, clamp(e.v, 0.05, 1.3), { ...(e.o || {}), seed: hash(key) % 9973 }));
        mixMono(M, cache.get(key), Math.max(0, when(e)), 1 + (r() - 0.5) * 0.06);
      });
    } else if (inst.wind && !inst.poly) {
      // 按换气分句：两个音之间空了 0.3 秒以上就另起一句
      const notes = [];
      for (const e of evs) {
        const ms = Array.isArray(e.m) ? e.m : [e.m];
        const t = Math.max(0.2, when(e)), d = Math.max(0.05, durS(e));
        if (e.grace) notes.push({ t: t - 0.06, d: 0.06, m: ms[0] + e.grace, v: e.v * 0.85, slur: true });
        notes.push({ t, d, m: ms[0], v: clamp(e.v * (1 + (r() - 0.5) * 0.06), 0.05, 1.1), slur: e.slur, acc: e.acc });
      }
      let start = 0;
      for (let i = 1; i <= notes.length; i++) {
        if (i === notes.length || notes[i].t - (notes[i - 1].t + notes[i - 1].d) > 0.3) {
          const { buf, t0 } = I.phrase(notes.slice(start, i), inst.wind, hash(S.id + name) + start);
          if (buf.L) { stereo = true; add(L, buf.L, Math.round(t0 * SR)); add(R, buf.R, Math.round(t0 * SR)); } else add(M, buf, Math.round(t0 * SR));
          start = i;
        }
      }
    } else {
      const cache = new Map();
      let lastM = null;
      evs.forEach((e, ei) => {
        const ms = Array.isArray(e.m) ? [...e.m] : [e.m];
        if (e.strum === 'U') ms.sort((a, b) => b - a); else ms.sort((a, b) => a - b);
        const t = Math.max(0, when(e)), d = Math.max(0.05, durS(e));
        ms.forEach((m, k) => {
          const v = clamp(e.v * (1 + (r() - 0.5) * 0.08) * (e.strum ? 1 - 0.035 * k : 1), 0.05, 1.1);
          const off = e.strum ? k * (0.012 + r() * 0.005) : 0;
          let buf;
          if (inst.wind) buf = I.phrase([{ t: 0.15, d, m, v }], inst.wind, hash(S.id + name) + ei * 7 + k).buf;
          else {
            const opt = { ...(P.opt || {}), ...(e.o || {}) };
            if (inst.slide) opt.from = lastM ?? m;
            if (P.damp) opt.hold = d;  // 闷音：按住多久就响多久
            const key = inst.cache && !inst.slide ? `${m}|${Math.round(v * 10)}|${Math.round(d * 10)}|${(ei + k) % 3}|${JSON.stringify(P.opt || {})}` : null;
            if (key && cache.has(key)) buf = cache.get(key);
            else { buf = inst.fn(m, d, v, { ...opt, seed: hash(S.id + name) + ((ei + k) % 3) * 101 + m }); if (key) cache.set(key, buf); }
          }
          const at = (inst.wind ? t - 0.15 : t) + off;
          if (buf.L) { stereo = true; add(L, buf.L, Math.round(at * SR)); add(R, buf.R, Math.round(at * SR)); } else add(M, buf, Math.round(Math.max(0, at) * SR));
        });
        lastM = ms[ms.length - 1];
      });
    }
    // 声像、音量、混响送量
    const g = db(P.vol), [pl, pr] = panGains(P.pan), wdt = P.width;
    const bl = P.pan > 0 ? 1 - P.pan : 1, br = P.pan < 0 ? 1 + P.pan : 1;
    for (let i = 0; i < N; i++) {
      let l = M[i] * pl * g, rr = M[i] * pr * g;
      if (stereo) {
        const mid = (L[i] + R[i]) * 0.5, side = (L[i] - R[i]) * 0.5 * wdt;
        l += (mid + side) * bl * g; rr += (mid - side) * br * g;
      }
      dL[i] += l; dR[i] += rr;
      sL[i] += l * P.send * S.wet; sR[i] += rr * P.send * S.wet;
    }
  }
  const wet = reverb(sL, sR, S.space);
  let L, R;
  // 循环曲可以带一段只放一次的引子（introBars 小节，2026-11-11 对战曲）：尾巴折回到引子后面，游戏里从那里循环
  const n0 = S.loop && S.introBars ? Math.round(S.tsec(S.introBars * S.meter) * SR) : 0;
  if (S.loop) {
    const n = Math.round(loopS * SR), span = n - n0;
    L = zeros(n); R = zeros(n);
    const fold = (dst, src) => { for (let i = 0; i < src.length; i++) dst[i < n ? i : n0 + (i - n0) % span] += src[i]; };
    fold(L, dL); fold(R, dR); fold(L, wet.L); fold(R, wet.R);
  } else {
    const n = wet.L.length;
    L = zeros(n); R = zeros(n);
    add(L, dL); add(R, dR); add(L, wet.L); add(R, wet.R);
  }
  master(L, R, S, n0);
  if (!S.loop) {
    // 开头 4 毫秒淡入（2026-11-11 声音检查）：第 0 拍的音从第一个样点就起音，从静音直接跳上去会“咔”一下（day_end 最明显）
    const fi = Math.min(L.length, Math.round(0.004 * SR));
    for (let i = 0; i < fi; i++) { const g = Math.sin(0.5 * Math.PI * i / fi) ** 2; L[i] *= g; R[i] *= g; }
    // 去掉结尾的静音，最后渐弱
    let end = L.length;
    const th = S.trim ?? 3e-4;  // 短乐句收得早一些，免得音乐被压低太久
    while (end > SR && Math.max(Math.abs(L[end - 1]), Math.abs(R[end - 1])) < th) end--;
    end = Math.min(L.length, end + Math.round(0.2 * SR));
    if (S.maxSec) end = Math.min(end, Math.round(S.maxSec * SR));  // 到这么多秒就收（开场乙曲要正好 24 秒，2026-11-12）
    L = L.slice(0, end); R = R.slice(0, end);
    const fn = Math.min(end, Math.round((S.fadeOut ?? 1.2) * SR));
    for (let i = 0; i < fn; i++) { const g = (i / fn) ** 2; L[end - 1 - i] *= g; R[end - 1 - i] *= g; }
  }
  return { L, R, loopStart: n0 / SR, warnings: checkHarmony(S), sections: S.sections.map((s) => `${s.label}${s.bars}`).join('＋'), bars: S.bar };
}

// 总线：低切、先粗调到 -21 LUFS 再轻压缩、调到目标响度、限幅到 -1 dBFS；循环曲先接上一段尾巴再处理，接缝处不跳
export function master(L, R, S, n0 = 0) {
  if (S.loop && n0 > 0) {
    // 带引子的循环：摊开成“引子＋循环＋循环”过一遍总线，引子取第一遍的，循环取第二遍的（压缩、限幅的状态已经稳定，接缝不跳）
    const n = L.length, span = n - n0, X = zeros(n + span), Y = zeros(n + span);
    X.set(L, 0); Y.set(R, 0); X.set(L.subarray(n0), n); Y.set(R.subarray(n0), n);
    chain(X, Y, S);
    const xf = Math.min(span, Math.round(0.03 * SR));
    for (let i = 0; i < n0; i++) { L[i] = X[i]; R[i] = Y[i]; }
    for (let i = n0; i < n; i++) { const u = i - n0 < xf ? (i - n0) / xf : 1; L[i] = X[i] * (1 - u) + X[i + span] * u; R[i] = Y[i] * (1 - u) + Y[i + span] * u; }
    return;
  }
  const pre = S.loop ? Math.min(L.length, Math.round(3 * SR)) : 0, post = S.loop ? Math.min(L.length, Math.round(0.05 * SR)) : 0;
  const n = L.length, X = zeros(pre + n + post), Y = zeros(pre + n + post);
  for (let i = 0; i < pre; i++) { X[i] = L[n - pre + i]; Y[i] = R[n - pre + i]; }
  X.set(L, pre); Y.set(R, pre);
  for (let i = 0; i < post; i++) { X[pre + n + i] = L[i]; Y[pre + n + i] = R[i]; }
  chain(X, Y, S);
  for (let i = 0; i < n; i++) { L[i] = X[pre + i]; R[i] = Y[pre + i]; }
}
function chain(X, Y, S) {
  hp(X, 28); hp(Y, 28);
  const air = biquad('hs', 6000, 0.7, 1.5); filt(X, air); filt(Y, air);
  let g = db(-21 - lufs([X, Y]));
  scale(X, g); scale(Y, g);
  compress(X, Y, { thr: -25, ratio: 1.7, att: 0.02, rel: 0.3, knee: 8 });
  g = db(S.lufs - lufs([X, Y]));
  scale(X, g); scale(Y, g);
  limit(X, Y, -1.0);
}

// 和声检查：落在强拍、一拍以上的旋律音不在和弦里（九度、六度算色彩音）就记一笔
function checkHarmony(S) {
  const warns = [], ch = [...S.chords].sort((a, b) => a.b - b.b);
  for (const e of S.ev) {
    if (!e.chk || e.kind || e.m == null || Array.isArray(e.m) || e.d < 0.9) continue;
    const bb = ((e.b % S.meter) + S.meter) % S.meter;
    if (!(bb < 1e-6 || (S.meter === 4 && Math.abs(bb - 2) < 1e-6))) continue;
    let c = null;
    for (const x of ch) if (x.b <= e.b + 1e-6) c = x;
    if (!c) continue;
    const pc = pcOf(e.m), rel = (pc - c.root + 12) % 12;
    if (c.pcs.includes(pc) || rel === 2 || (rel === 9 && !c.ints.includes(10))) continue;
    warns.push(`${e.part} 第${Math.floor(e.b / S.meter) + 1}小节 ${noteName(e.m)}/${c.sym}`);
  }
  return warns;
}

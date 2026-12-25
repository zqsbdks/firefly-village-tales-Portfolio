// 斗虫对战曲（2026-11-11 第三版，原创）。
// 用户看了新虫斗虫录像说“斗虫 BGM 还是没有战斗的感觉”，要日式 RPG 对战曲那种感觉，但不能抄、也不能听着像哪一首现成的曲子。
// 用户定的感觉要点（每首都照做）：
//   速度 150～170 拍、4/4；低音一直推着走（八分或十六分反复、八度跳）；军鼓打二、四拍，踩镲十六分，每四小节一个加花，乐句开头一声镲；
//   主旋律用明亮的铜管或方波、脉冲波合成器；小调里带半音经过音；和弦多用 i–♭VI–♭VII 往前推；发展段升调把情绪推上去。
// 结构：开头两小节冲击引子（只放一次，对上开场闪电分屏；游戏里从引子后面循环，见清单的 loop_start）→ 主题 A、A2 → 发展 B、B2（升一个全音或半音，
//   换伴奏型、加对位旋律）→ 两小节转回 → A'（主题加一层）→ 回到 A。危急版（<编号>_hot）没有引子：加速、升调、低音更密、多一层鼓，不是同一段加大音量。
// 各场地的旋律、调、速度、主奏和对位乐器、伴奏型、低音型、底鼓型都各写各的（见各首注释）；鼓的规矩和段落次序是用户定的，所以共用一个骨架。
// 旋律全部原创：不用任何现成对战曲的引子音型或主旋律音型（引子都是往上冲的分解和弦和号角，不用半音下行的快速音阶）。
// 主旋律的声部名以 lead 开头，`node tools/audio/synth/melody_check.mjs bt_field bt_water …` 查两两 4 音片段重合率（低于两成）。
import { Song } from './music.mjs';

// 和弦整体移调（升 k 个半音）
const NOTE = ['C', 'C#', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B'], PC = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
const up = (n, k) => NOTE[(PC[n[0]] + (n[1] === '#' ? 1 : n[1] === 'b' ? -1 : 0) + k + 120) % 12];
const trC = (str, k) => (!k ? str : str.split(/\s+/).map((t) => {
  const m = /^([A-G][#b]?)([^/:]*)(?:\/([A-G][#b]?))?(:[\d.]+)?$/.exec(t);
  return m ? up(m[1], k) + m[2] + (m[3] ? '/' + up(m[3], k) : '') + (m[4] || '') : t;
}).join(' '));
const bars = (m, a, b) => m.split('|').slice(a, b).map((s) => s.trim()).join(' | ');

// 加花：每四小节末两拍
function fill(x, kind, b) {
  if (kind === 'tom') x.hit('tom', 'okedo', b + 2, 0.7).hit('tom', 'okedo', b + 2.5, 0.75).hit('tom', 'taiko', b + 3, 0.85).hit('tom', 'taiko', b + 3.5, 0.95);
  else if (kind === 'taiko') x.hit('tom', 'taiko', b + 2, 0.8).hit('tom', 'taiko', b + 2.75, 0.8).hit('tom', 'odaiko', b + 3, 0.9).hit('tom', 'taiko', b + 3.5, 0.85).hit('tom', 'odaiko', b + 3.75, 1);
  else if (kind === 'flam') x.drum('sn', 'snare', 'x x . x x x', { step: 0.25, v: 0.8, from: b + 2.5, to: b + 4 }).hit('tom', 'okedo', b + 2, 0.7);
  else x.roll('sn', 'snare', b + 2, 2, { v0: 0.35, v1: 0.95, step: 0.25 });
}
// 鼓：军鼓二四拍、踩镲十六分、乐句开头一声镲、每四小节末加花；底鼓型、踩镲轻重型、加花用什么鼓各首自己定
function kit(x, c, hot, o) {
  if (o.intro) {
    // 引子：第一拍底鼓和镲砸下去，军鼓从轻到重滚两小节，最后一小节后半太鼓接上
    x.hit('kick', 'kick', 0, 0.95).hit('cy', 'cym', 0, 0.7).roll('sn', 'snare', 0.5, 7.5, { v0: 0.2, v1: 1, step: 0.25 })
      .hit('kick', 'kick', 4, 0.9).hit('tom', 'taiko', 6, 0.8).hit('tom', 'taiko', 6.5, 0.85).hit('tom', 'odaiko', 7, 0.9).hit('tom', 'odaiko', 7.5, 1);
    return;
  }
  x.drum('kick', 'kick', c.kick, { step: c.kickStep ?? 0.5, v: 0.8 }).drum('sn', 'snare', '. x', { step: 1, v: 0.72 })
    .drum('hh', 'hat', c.hat ?? 'x o x o', { step: 0.25, v: 0.36 });
  for (let b = 0; b < x.len; b += 16) x.hit('cy', 'cym', b, 0.55);
  for (let b = 12; b + 4 <= x.len; b += 16) fill(x, c.fill, b);
  if (o.lastFill) x.roll('sn', 'snare', x.len - 4, 4, { v0: 0.3, v1: 1, step: 0.25 }).hit('tom', 'odaiko', x.len - 1, 0.9).hit('tom', 'odaiko', x.len - 0.5, 1);
  if (hot) c.hot(x);
}

// 骨架：引子（只放一次）→ A → A2 → B（升调）→ B2（升调、加对位）→ 转回 → A'。c 是这一首自己的全部内容。
function battle(id, hot, c) {
  const k = hot ? c.hotUp ?? 1 : 0, dev = c.dev ?? 2;
  const S = new Song(id, { bpm: c.bpm + (hot ? c.hotBpm ?? 10 : 0), loop: true, introBars: hot ? 0 : 2, space: c.space ?? 'hall', lufs: c.lufs ?? (hot ? -16.5 : -17.5), wet: c.wet ?? 0.9 });
  c.parts(S);
  S.part('kick', 'perc', { send: 0.06, vol: c.kickVol ?? -8 }).part('sn', 'perc', { pan: 0.08, send: 0.18, vol: c.snVol ?? -11 }).part('hh', 'perc', { pan: 0.3, send: 0.06, vol: c.hhVol ?? -21 })
    .part('cy', 'perc', { send: 0.3, vol: -17 }).part('tom', 'perc', { pan: -0.2, send: 0.25, vol: -11 }).part('hot', 'perc', { pan: -0.25, send: 0.2, vol: -13 });
  const lt = (t) => t + (c.leadTr ?? 0);  // 主音整体移八度（方波、脉冲波、锯齿写在高八度上，实际低一个八度才不刺耳）
  const sec = (label, n, chords, shift, fn, o = {}) => S.sec(label, n, (x) => { x.chords(trC(chords, k + shift)); kit(x, c, hot, o); c.acc(x, hot, label); fn(x, k + shift); });
  if (!hot) sec('引子', 2, c.introCh, 0, (x, t) => c.intro(x, t, lt(t)), { intro: true });
  sec('A', 8, c.A, 0, (x, t) => x.mel('lead', c.mA, { tr: lt(t) }));
  sec('A2', 8, c.A2, 0, (x, t) => x.mel('lead', c.mA2, { tr: lt(t) }));
  sec('B', 8, c.B, dev, (x, t) => x.mel('lead', c.mB, { tr: lt(t) }));
  sec('B2', 6, bars(c.B, 0, 6), dev, (x, t) => { x.mel('lead', bars(c.mB, 0, 6), { tr: lt(t) }); c.counter(x, t); });
  sec('转回', 2, c.turnCh, 0, (x, t) => x.mel('lead', c.mTurn, { tr: lt(t) }), { lastFill: true });
  sec("A'", 8, c.A2, 0, (x, t) => { x.mel('lead', c.mA2, { tr: lt(t) }); c.double(x, t); });
  return S;
}

// ---------- 各场地 ----------
// 田园切磋（广场、田埂、草地）：A 小调（发展段 B 小调），156；方波主音，蹦蹦跳跳又好胜；筝十六分分解和弦，铜管和音切分点三下，
// 低音八分音符八度弹跳，第四拍拍手；发展段筝改成八分流动、篠笛在上面拉长音对位。
const FIELD = {
  bpm: 156, space: 'open', kick: 'x . . . x . x .', fill: 'roll', leadTr: -12,
  parts: (S) => S.part('lead', 'square', { pan: 0.05, send: 0.22 }).part('ctr', 'fue', { pan: -0.2, send: 0.3, vol: -6 }).part('koto', 'koto', { pan: 0.3, send: 0.2, vol: -9 })
    .part('stab', 'stab', { pan: -0.25, send: 0.2, vol: -12 }).part('bass', 'sbass', { send: 0.04, vol: -6 }).part('clap', 'perc', { pan: -0.15, send: 0.25, vol: -17 }),
  introCh: 'Am | E', A: 'Am | Am | F | G | Am | Am | F G | E', A2: 'Am | Am | F | G | F | G | Am | Am', B: 'F | G | Am | Am | F | G | E | E', turnCh: 'E | E',
  mA: 'a5e a5e e6e a5e a6e a5e e6e a5e | a5q e6e e6e a6q a5q | f5e f5e c6e f5e f6e f5e c6e f5e | g5q d6e d6e g6q g5q | a5e e6e a6e e6e a5e e6e a6e e6e | a6q. e6e a5q e6q | f6e c6e f5e c6e g6e d6e g5e d6e | e6q b5q e6h',
  mB: 'c6h f6q c6q | d6h g6q d6q | e6h a6q e6q | a6q e6q a5h | c6h f6q c7q | d7h g6q d6q | e6h b5q e6q | b6q e6q b5h',
  mTurn: 'e6e e6e b6e e6e e7e e6e b6e e6e | e6q b6q e7h',
  intro: (x, t, lt) => x.mel('lead', 'rq a5e e6e a6e e6e a6q | e6e b5e e6e b6e e7h', { tr: lt }).block('stab', 'X . . x . . x x', { step: 0.5, lo: 55, hi: 70, n: 3, len: 0.3, v: 0.5 }).bass('bass', '1 1 1 1 1 1 1 1', { step: 0.5, len: 0.45, v: 0.8 }),
  acc: (x, hot, label) => {
    if (label === '引子') return;
    const dev = label[0] === 'B';
    x.bass('bass', hot ? '1 1 8 1 1 1 8 1' : '1 8 1 8 1 8 1 8', { step: hot ? 0.25 : 0.5, len: 0.45, v: 0.8 });
    if (dev) x.arp('koto', 'b 1 2 3 2 1 2 3', { step: 0.5, lo: 60, hi: 81, n: 3, v: 0.36 }).pad('stab', { lo: 55, hi: 69, n: 3, v: 0.22 });
    else x.arp('koto', '0 2 1 2 3 2 1 2', { step: 0.25, lo: 60, hi: 79, n: 4, v: 0.3 }).block('stab', 'x . . x . . x .', { step: 0.5, lo: 55, hi: 70, n: 3, len: 0.3, v: 0.4 });
    x.drum('clap', 'clap', '. . . x', { step: 1, v: 0.45 });
  },
  counter: (x, t) => x.mel('ctr', 'a6w | b6w | c7h. b6q | a6w | c7w | d7h b6h', { tr: t - 12, chk: false, v: 0.8 }),
  double: (x, t) => x.mel('ctr', FIELD.mA2, { tr: t, v: 0.45, chk: false }),
  hot: (x) => x.drum('hot', 'okedo', 'x o o x o x o o', { step: 0.25, v: 0.5 }), hotUp: 1, hotBpm: 10,
};
FIELD.mA2 = bars(FIELD.mA, 0, 4) + ' | f6e f5e c6e f5e f6e c6e f5e c6e | g6e g5e d6e g5e g6e d6e g5e d6e | a6q. e6e a6e e6e a5q | a5h. rq';

// 水边切磋（河边、沙滩）：D 小调（发展段 E 小调），152；25% 脉冲波主音，旋律是附点四分的切分（三三二），像浪一推一推；
// 竖琴八分分解和弦，低音八分按三三二跳八度，沙锤十六分；发展段主音换成一上一下的八分音浪，马林巴在反拍对位。
const WATER = {
  bpm: 152, kick: 'x . . x . . x .', fill: 'tom', hat: 'x o o x o o x o', wet: 1.05, leadTr: -12,
  parts: (S) => S.part('lead', 'pulse', { pan: 0.05, send: 0.25 }).part('ctr', 'marimba', { pan: -0.25, send: 0.28, vol: -4 }).part('harp', 'harp', { pan: 0.3, send: 0.28, vol: -8 })
    .part('pad', 'strings', { send: 0.35, vol: -16 }).part('bass', 'sbass', { send: 0.04, vol: -6 }).part('sk', 'perc', { pan: -0.3, send: 0.15, vol: -21 }),
  introCh: 'Dm | A', A: 'Dm | Dm | Bb | C | Dm | Dm | Bb | A', A2: 'Dm | Dm | Bb | C | Gm | A | Dm | Dm', B: 'Bb | C | Dm | Dm | Bb | C | A | A', turnCh: 'A | A',
  mA: 'd6q. e6q. f6q | g6e a6e g6e f6e e6h | f6q. g6q. a6q | bb6e a6e g6e f6e g6h | a6q. bb6q. c7q | d7e c#7e d7e c7e bb6e a6e g6q | f6q. g6q. bb6q | a6q g6e f6e e6h',
  mB: 'd6e e6e f6e g6e a6e g6e f6e e6e | c6e d6e e6e f6e g6e f6e e6e d6e | f6q. e6q. d6q | e6e f6e g6e a6e bb6h | a6e g6e f6e e6e d6e e6e f6e g6e | a6e bb6e c7e bb6e a6e g6e e6q | a6q. b6q. c#7q | d7e c#7e b6e a6e e6h',
  mTurn: 'a5e b5e c#6e d6e e6e f6e g6e a6e | bb6e a6e g6e f6e e6q a6q',
  intro: (x, t, lt) => x.mel('lead', 'rq d5e e5e f5e g5e a5q | bb5e a5e g5e a5e bb5e c#6e e6q', { tr: lt }).mel('ctr', 'rq d5e e5e f5e g5e a5q | bb5e a5e g5e a5e bb5e c#6e e6q', { tr: t, v: 0.5, chk: false })
    .bass('bass', '1 1 8 1 1 8 1 8', { step: 0.5, len: 0.45, v: 0.8 }),
  acc: (x, hot, label) => {
    if (label === '引子') return;
    const dev = label[0] === 'B';
    x.bass('bass', hot ? '1 1 8 1 1 8 1 8' : '1 1 8 1 1 8 1 8', { step: hot ? 0.25 : 0.5, len: 0.45, v: 0.78 });
    if (dev) x.block('harp', 'x . . x . . x .', { step: 0.5, lo: 57, hi: 76, n: 4, len: 1.2, v: 0.4 }).pad('pad', { lo: 55, hi: 72, v: 0.3 });
    else x.arp('harp', 'b 1 2 3 2 1 2 3', { step: 0.5, lo: 57, hi: 79, n: 3, v: 0.4 });
    x.drum('sk', 'shaker', 'x o o x o o x o', { step: 0.25, v: 0.4 });
  },
  counter: (x, t) => x.mel('ctr', 'rq d6q rq f6q | rq e6q rq g6q | rq f6q rq a6q | rq f6q rq d6q | rq f6q rq bb6q | rq g6q rq c7q', { tr: t, chk: false, v: 0.75 }),
  double: (x, t) => x.mel('ctr', WATER.mA2, { tr: t - 12, v: 0.5, chk: false }),
  hot: (x) => x.drum('hot', 'taiko', 'x . . x . . x .', { step: 0.5, v: 0.55 }), hotUp: 2, hotBpm: 10,
};
WATER.mA2 = bars(WATER.mA, 0, 4) + ' | bb6q. a6q. g6q | a6e b6e c#7e d7e e7q c#7q | d7q. c7e bb6e a6e g6q | f6e e6e d6h.';

// 林地切磋：E 小调（发展段升 F 小调），160；小号主奏，同音反复加十六分小连音，像号角；三味线十六分固定音型，底鼓四拍踩满、木鱼打反拍，
// 低音八分同音反复带八度；发展段三味线改成反拍和音，尺八拉长音对位。
const FOREST = {
  bpm: 160, space: 'open', kick: 'x . x . x . x .', fill: 'flam',
  parts: (S) => S.part('lead', 'brass', { pan: 0.05, send: 0.24 }).part('ctr', 'shaku', { pan: -0.25, send: 0.32, vol: -4 }).part('sam', 'shamisen', { pan: 0.28, send: 0.15, vol: -8 })
    .part('bass', 'sbass', { send: 0.04, vol: -6 }).part('wd', 'perc', { pan: -0.3, send: 0.15, vol: -17 }),
  introCh: 'Em | B', A: 'Em | Em | C | D | Em | Em | C | B', A2: 'Em | Em | C | D | Am | B | Em | Em', B: 'C | D | Em | Em | C | D | B | B', turnCh: 'B | B',
  mA: 'e5e e5e e5s f#5s e5e g5e g5e g5s a5s g5e | b5q b5e a5e b5h | c6e c6e c6s d6s c6e b5e b5e b5s c6s b5e | a5q a5e g5e a5h | b5e b5e b5s c6s b5e e6e e6e e6s f#6s e6e | d#6e e6e e6e d6e b5h | c6e c6e c6s b5s c6e e6e e6e e6s d6s e6e | d#6q d#6e d#6e f#6h',
  mB: 'g5h g5q a5q | a5h a5q b5q | b5h b5q c6q | b5q a5q b5h | c6h c6q d6q | d6h d6q e6q | d#6h d#6q e6q | f#6q e6q d#6h',
  mTurn: 'b5e b5e b5s c6s b5e d#6e d#6e d#6s e6s d#6e | f#6q f#6e f#6e f#6h',
  intro: (x, t) => x.mel('lead', 'rh e5e e5e e5s f#5s e5e | b5e b5e b5s c6s b5e d#6q f#6q', { tr: t }).arp('sam', '0 0 2 0 1 0 2 0', { step: 0.25, lo: 52, hi: 71, n: 3, v: 0.5 }).bass('bass', '1 . . 1 . . 1 .', { step: 0.5, len: 0.45, v: 0.8 }),
  acc: (x, hot, label) => {
    if (label === '引子') return;
    const dev = label[0] === 'B';
    x.bass('bass', hot ? '1 8 1 8 1 8 1 8' : '1 1 8 1 1 1 8 1', { step: hot ? 0.25 : 0.5, len: 0.45, v: 0.8 });
    if (dev) x.block('sam', '. x . x . x . x', { step: 0.5, lo: 52, hi: 69, n: 3, len: 0.3, v: 0.42 });
    else x.arp('sam', '0 0 2 0 1 0 2 0', { step: 0.25, lo: 52, hi: 71, n: 3, v: 0.42 });
    x.drum('wd', 'wood', '. x', { step: 0.5, v: 0.4 });
  },
  counter: (x, t) => x.mel('ctr', 'b5w | a5w | g5h b5h | e6w | g6w | f#6w', { tr: t, chk: false, v: 0.8 }),
  double: (x, t) => x.mel('ctr', FOREST.mA2, { tr: t + 12, v: 0.4, chk: false }),
  hot: (x) => x.drum('hot', 'hyoshi', 'x . x x', { step: 0.25, v: 0.4 }), hotUp: 1, hotBpm: 10,
};
FOREST.mA2 = bars(FOREST.mA, 0, 4) + ' | a5e a5e a5s b5s a5e c6e c6e c6s d6s c6e | b5e b5e b5s c6s b5e d#6e d#6e d#6s e6s d#6e | e6q e6e d6e e6q b5q | e5h. rq';

// 试炼之窟（古斗虫台）：C 小调（发展段 D 小调），150；低音铜管主奏，附点重音、沉；琵琶切分的和音、风琴压底，低音八分从高八度往下砸，
// 底鼓“咚——咚咚”，大太鼓每两小节一下，加花用太鼓；发展段风琴换成长和弦、合唱在上面一级一级往上爬。
const CAVE = {
  bpm: 150, space: 'cave', wet: 0.75, kick: 'x . . x x . . .', fill: 'taiko', kickVol: -7,
  parts: (S) => S.part('lead', 'brass', { pan: 0.05, send: 0.3 }).part('ctr', 'choir', { pan: -0.2, send: 0.4, vol: -5 }).part('biwa', 'biwa', { pan: 0.28, send: 0.25, vol: -7 })
    .part('org', 'organ', { send: 0.3, vol: -15 }).part('bass', 'sbass', { send: 0.04, vol: -5 }).part('od', 'perc', { send: 0.35, vol: -9 }),
  introCh: 'Cm | G', A: 'Cm | Cm | Ab | Bb | Cm | Cm | Ab | G', A2: 'Cm | Cm | Ab | Bb | Fm | G | Cm | Cm', B: 'Ab | Bb | Cm | Cm | Ab | Bb | G | G', turnCh: 'G | G',
  mA: 'c4q. f4e bb4q c5q | g4h c5q bb4q | eb4q. ab4e bb4q c5q | f4h bb4q ab4q | c5q. f5e bb5q c6q | g5h c6q bb5q | ab5q. eb5e ab5q bb5q | c6q g5q d5h',
  mB: 'eb5h. ab5q | bb5h. f5q | g5h c6h | bb5q f5q c5h | eb5h. ab5q | bb5h. f5q | g5h d5h | g5q d6q g5h',
  mTurn: 'g4q d5q g5q d5q | g5q. d5e g5h',
  intro: (x, t) => x.mel('lead', 'rq c4q f4q bb4q | c5q g4q d5h', { tr: t }).hit('od', 'odaiko', 0, 1).hit('od', 'odaiko', 2, 0.8).hit('od', 'odaiko', 4, 0.9).pad('org', { lo: 48, hi: 63, n: 3, v: 0.3 })
    .bass('bass', '1 . . 1 1 . . .', { step: 0.5, len: 0.45, v: 0.85 }),
  acc: (x, hot, label) => {
    if (label === '引子') return;
    const dev = label[0] === 'B';
    x.bass('bass', hot ? '8 1 1 8 1 1 8 1' : '8 1 1 8 1 1 8 1', { step: hot ? 0.25 : 0.5, len: 0.45, v: 0.82 });
    if (dev) x.pad('org', { lo: 48, hi: 65, n: 4, v: 0.3 }).arp('biwa', 'b . 1 . 2 . 1 .', { step: 0.5, lo: 48, hi: 66, n: 3, v: 0.45 });
    else x.block('biwa', 'x . . x . x . .', { step: 0.5, lo: 48, hi: 64, n: 3, len: 0.4, v: 0.5 }).pad('org', { lo: 48, hi: 63, n: 3, v: 0.2 });
    for (let b = 0; b < x.len; b += 8) x.hit('od', 'odaiko', b, 0.8);
  },
  counter: (x, t) => x.mel('ctr', 'c5w | d5w | eb5w | g5w | c6w | d6w', { tr: t, chk: false, v: 0.8 }),
  double: (x, t) => x.mel('ctr', CAVE.mA2, { tr: t + 12, v: 0.4, chk: false }),
  hot: (x) => x.drum('hot', 'taiko', 'x . x x . x x .', { step: 0.5, v: 0.55 }), hotUp: 2, hotBpm: 12,
};
CAVE.mA2 = bars(CAVE.mA, 0, 4) + ' | f4q. bb4e eb5q f5q | g5h d5q g5q | c6q. g5e c5q g5q | c5h. rq';

// 斗虫馆（段位赛、限定挑战、陪练、擂台、观赛）：G 小调（发展段 A 小调），164；小号吹附点的号角主题，弦乐切分的和音，
// 低音十六分“嗒嗒咚嗒”带八度，铃鼓八分；发展段弦乐改成八分跑动的对位线，再加一条高音长线，最后一遍弦乐低八度跟主题。
const HALL = {
  bpm: 164, kick: 'x . . x . x . .', fill: 'roll',
  parts: (S) => S.part('lead', 'brass', { pan: 0.05, send: 0.25 }).part('ctr', 'section', { pan: -0.2, send: 0.32, vol: -7 }).part('run', 'violin', { pan: 0.25, send: 0.3, vol: -10 })
    .part('str', 'strings', { send: 0.3, vol: -11 }).part('bass', 'sbass', { send: 0.04, vol: -6 }).part('tb', 'perc', { pan: -0.3, send: 0.15, vol: -19 }),
  introCh: 'Gm | D', A: 'Gm | Eb | F | Gm | Gm | Eb | F | D', A2: 'Gm | Eb | F | Gm | Cm | D | Gm | Gm', B: 'Eb | F | Gm | Gm | Eb | F | D | D', turnCh: 'D | D',
  mA: 'g5e. bb5s d6e bb5e g5q d5q | eb5e. g5s bb5e eb6e bb5h | f5e. a5s c6e a5e f5q c5q | d5e. g5s bb5e g5e d6h | bb5e. g5s d5e g5e bb5q d6q | eb6e. bb5s g5e bb5e eb6h | f6e. c6s a5e c6e f5q a5q | f#5q a5q d6h',
  mB: 'g4q bb4q eb5h | f5q c5q a4h | g4q bb4q d5h | g5q d5q bb4h | eb5q g5q bb5h | c6q a5q f5h | f#5q a5q d6h | a5q f#5q d5h',
  mTurn: 'd5e. f#5s a5e d6e a5q f#5q | a5e. f#5s d5e f#5e a5h',
  intro: (x, t) => x.mel('lead', 'rq g4e. bb4s d5e g5e d5q | f#5e. a5s d6e a5e f#5h', { tr: t }).block('str', 'X . . . x . x .', { step: 0.5, lo: 55, hi: 72, n: 4, len: 0.4, v: 0.55 })
    .bass('bass', '1 1 8 1 1 1 8 1', { step: 0.25, len: 0.2, v: 0.8 }),
  acc: (x, hot, label) => {
    if (label === '引子') return;
    const dev = label[0] === 'B';
    x.bass('bass', hot ? '1 8 1 8 1 1 8 1' : '1 1 8 1 1 1 8 1', { step: 0.25, len: 0.22, v: 0.78 });
    if (dev) x.arp('run', '1 2 3 2 1 2 3 4', { step: 0.5, lo: 62, hi: 81, n: 4, v: 0.5 }).pad('str', { lo: 55, hi: 70, v: 0.32 });
    else x.block('str', 'x . x . . x . x', { step: 0.5, lo: 55, hi: 72, n: 4, len: 0.35, v: 0.42 });
    x.drum('tb', 'tamb', 'x x', { step: 0.5, v: 0.4 });
  },
  counter: (x, t) => x.mel('ctr', 'd6w | c6w | bb5h d6h | g6w | bb6w | a6w', { tr: t, chk: false, v: 0.8 }),
  double: (x, t) => x.mel('ctr', HALL.mA2, { tr: t - 12, v: 0.6, chk: false }),
  hot: (x) => x.drum('hot', 'kick', '. . x . . . x x', { step: 0.25, v: 0.6 }), hotUp: 2, hotBpm: 10,
};
HALL.mA2 = bars(HALL.mA, 0, 4) + ' | c6e. g5s eb5e g5e c6q eb6q | d6e. a5s f#5e a5e d6h | g5q bb5q d6q. bb5e | g5h. rq';

// 夏斗虫大会：F 小调（发展段 G 小调），168；小号主奏、最后一遍篠笛同度跟上，旋律从反拍抢进来，祭典的热闹；手风琴和音打反拍，
// 低音八分根音、八度、五度来回跳，底鼓四拍踩满、拍手跟着军鼓，钲“锵—锵锵”；发展段和音改成长音，木琴在反拍上跳着对位。
const FEST = {
  bpm: 168, space: 'open', kick: 'x . x . x . x .', fill: 'taiko',
  parts: (S) => S.part('lead', 'brass', { pan: 0.08, send: 0.24 }).part('lead2', 'fue', { pan: -0.12, send: 0.28, vol: -7 }).part('ctr', 'xylo', { pan: 0.3, send: 0.25, vol: -6 })
    .part('acc', 'accChord', { pan: -0.28, send: 0.18, vol: -12 }).part('bass', 'sbass', { send: 0.04, vol: -6 }).part('kn', 'perc', { pan: 0.3, send: 0.2, vol: -19 }).part('clap', 'perc', { pan: -0.15, send: 0.25, vol: -17 }),
  introCh: 'Fm | C', A: 'Fm | Db | Eb | Fm | Fm | Db | Eb | C', A2: 'Fm | Db | Eb | Fm | Bbm | C | Fm | Fm', B: 'Db | Eb | Fm | Fm | Db | Eb | C | C', turnCh: 'C | C',
  mA: 'rq f5e ab5e bb5q c6e bb5e | ab5e f5e c6e bb5e ab5q. f5e | re eb5e f5e ab5e bb5q ab5e bb5e | c6q bb5e ab5e f5h | rq c6e eb6e f6q eb6e c6e | eb6e c6e bb5e c6e eb6q. c6e | re bb5e c6e eb6e f6q eb6q | e6q c6q g5h',
  mB: 'ab5q. bb5e c6q bb5q | g5q. bb5e c6q eb6q | f6q. eb6e c6q bb5q | ab5e bb5e c6e bb5e ab5h | f5q. ab5e bb5q db6q | eb6q. db6e bb5q g5q | c6q. bb5e g5q e5q | g5e bb5e c6e e6e c6h',
  mTurn: 'c6e bb5e g5e bb5e c6e eb6e e6q | c6q e6q c6h',
  intro: (x, t) => x.mel('lead', 'rh f5e ab5e bb5q | c6e bb5e g5e bb5e c6h', { tr: t }).mel('lead2', 'rh f5e ab5e bb5q | c6e bb5e g5e bb5e c6h', { tr: t, v: 0.6 })
    .drum('kn', 'kane', 'X . x x', { step: 0.25, v: 0.5 }).bass('bass', '1 8 5 8 1 8 5 8', { step: 0.5, len: 0.45, v: 0.8 }),
  acc: (x, hot, label) => {
    if (label === '引子') return;
    const dev = label[0] === 'B';
    x.bass('bass', hot ? '1 8 5 8 1 8 5 8' : '1 8 5 8 1 8 5 8', { step: hot ? 0.25 : 0.5, len: 0.45, v: 0.78 });
    if (dev) x.pad('acc', { lo: 58, hi: 72, n: 3, v: 0.3 });
    else x.block('acc', '. x . x . x . x', { step: 0.5, lo: 58, hi: 72, n: 3, len: 0.2, v: 0.42 });
    x.drum('kn', 'kane', 'x . x x x . x x', { step: 0.25, v: 0.4 }).drum('clap', 'clap', '. x', { step: 1, v: 0.45 });
  },
  counter: (x, t) => x.arp('ctr', '. 2 . 3 . 2 . 1', { step: 0.5, lo: 72, hi: 91, n: 4, v: 0.45 }),
  double: (x, t) => x.mel('lead2', FEST.mA2, { tr: t, v: 0.6 }),
  hot: (x) => x.drum('hot', 'shime', 'x x o x x o x x', { step: 0.25, v: 0.5 }), hotUp: 1, hotBpm: 8,
};
FEST.mA2 = bars(FEST.mA, 0, 4) + ' | rq bb5e db6e eb6q db6e bb5e | c6e bb5e g5e bb5e c6q e6q | f6q. eb6e c6e bb5e ab5q | f5h. rq';

// 大会决赛：降 B 小调（发展段 C 小调），170；叠两层的锯齿主音，十六分分解和弦往上冲再大跳；铜管和音砸重拍，弦乐铺底，
// 低音十六分一高一低八度交替，底鼓十六分的连踩，加花用太鼓；发展段方波在主音的长音后面一句一句地答，最后一遍小号同度跟主题。
const FINAL = {
  bpm: 170, kick: 'x . x x . . x . x . x x . . x .', kickStep: 0.25, fill: 'tom', kickVol: -9, leadTr: -12,
  parts: (S) => S.part('lead', 'sawlead', { pan: 0.05, send: 0.25 }).part('ctr', 'square', { pan: -0.25, send: 0.25, vol: -9 }).part('br', 'brass', { pan: 0.2, send: 0.25, vol: -7 })
    .part('stab', 'stab', { pan: -0.2, send: 0.22, vol: -11 }).part('str', 'strings', { send: 0.32, vol: -14 }).part('bass', 'sbass', { send: 0.04, vol: -6 }),
  introCh: 'Bbm | F', A: 'Bbm | Gb | Ab | Bbm | Bbm | Gb | Ab | F', A2: 'Bbm | Gb | Ab | Bbm | Ebm | F | Bbm | Bbm', B: 'Gb | Ab | Bbm | Bbm | Gb | Ab | F | F', turnCh: 'F | F',
  mA: 'bb5q gb6e f6e db7q c7e bb6e | db6q bb6e ab6e gb6h | eb6q c7e bb6e ab6q c7q | db7q. c7e bb6h | f6q db7e c7e bb6q f6q | gb6q eb7e db7e bb6h | ab6q f7e eb7e c7q ab6q | a6q f7e e7e c7h',
  mB: 'db6h bb6h | eb6h c7h | db7q. c7e bb6q f6q | db6h bb6h | gb6h eb7h | ab6h f7h | e7q. f7e c7q a6q | c7h a6h',
  mTurn: 'f6q c7e a6e f7q c7q | a6q f7e e7e f7h',
  intro: (x, t, lt) => x.mel('lead', 'rq bb5q gb6e f6e db7q | c7q a6e f6e c7h', { tr: lt }).block('stab', 'X . . x . . x .', { step: 0.5, lo: 53, hi: 70, n: 4, len: 0.3, v: 0.55 })
    .bass('bass', '1 8 1 8 1 8 1 8', { step: 0.25, len: 0.2, v: 0.8 }),
  acc: (x, hot, label) => {
    if (label === '引子') return;
    const dev = label[0] === 'B';
    x.bass('bass', hot ? '1 8 8 1 8 8 1 8' : '1 8 1 8 1 8 1 8', { step: 0.25, len: 0.22, v: 0.78 }).pad('str', { lo: 53, hi: 72, v: 0.3 });
    if (dev) x.block('stab', 'x . . . . . x .', { step: 0.5, lo: 53, hi: 70, n: 4, len: 0.5, v: 0.4 });
    else x.block('stab', 'X . . x . . x .', { step: 0.5, lo: 53, hi: 70, n: 4, len: 0.3, v: 0.42 });
  },
  counter: (x, t) => x.mel('ctr', 'rh bb5e db6e gb6q | rh c6e eb6e ab6q | rh db6e f6e bb6q | rh f6e db6e bb5q | rh db6e gb6e bb6q | rh eb6e ab6e c7q', { tr: t - 12, chk: false, v: 0.8 }),
  double: (x, t) => x.mel('br', FINAL.mA2, { tr: t - 12, v: 0.7, chk: false }),
  hot: (x) => x.drum('hot', 'taiko', 'x . x x x . x x', { step: 0.25, v: 0.45 }), hotUp: 2, hotBpm: 10,
};
FINAL.mA2 = bars(FINAL.mA, 0, 4) + ' | gb6q eb7e db7e bb6q gb6q | a6q f7e e7e c7q a6q | bb6q gb7e f7e db7q bb6q | bb5h. rq';

// 远古虫、强敌：升 C 小调（发展段只升半音到 D 小调，更压人），150；低音铜管和风琴一起奏，三全音的大跳、慢而狠；弦乐十六分的颤音和音，
// 低音十六分同音反复、小节末半音靠向下一个和弦，底鼓稀而重，大太鼓压每小节第一拍；发展段两个二分音符一级一级往上逼，小提琴组高音长线对位。
const BOSS = {
  bpm: 150, space: 'temple', wet: 0.8, kick: 'x . . . . . x . x . . . . x . .', kickStep: 0.25, fill: 'taiko', kickVol: -7, dev: 1,
  parts: (S) => S.part('lead', 'brass', { pan: 0.05, send: 0.3 }).part('org', 'organ', { pan: -0.1, send: 0.35, vol: -10 }).part('ctr', 'section', { pan: 0.2, send: 0.35, vol: -8 })
    .part('str', 'strings', { send: 0.3, vol: -13 }).part('bass', 'sbass', { send: 0.04, vol: -5 }).part('od', 'perc', { send: 0.4, vol: -8 }),
  introCh: 'C#m | G#', A: 'C#m | C#m | A | B | C#m | C#m | A | G#', A2: 'C#m | C#m | A | B | F#m | G# | C#m | C#m', B: 'A | B | C#m | C#m | A | B | G# | G#', turnCh: 'G# | G#',
  mA: 'c#4h g4q. g#4e | d4q c#4q c5h | a4h d#5q. e5e | f5q e5q d#5h | c#5h g5q. g#5e | d5q c#5q c6h | a5q g#5q d5h | d#5q e5q d#5h',
  mB: 'e4h f4h | f#4h g4h | g#4h c#5h | d5q c#5q g4h | a4h a#4h | b4h c5h | c#5h d5h | d#5q e5q d#5h',
  mTurn: 'g#4q d5q d#5h | g#5q d6q d#6h',
  intro: (x, t) => x.mel('lead', 'rq c#4q g4h | g#4q d5q d#5h', { tr: t }).hit('od', 'odaiko', 0, 1).hit('od', 'odaiko', 4, 0.9).hit('od', 'odaiko', 6, 0.8).pad('org', { lo: 49, hi: 64, n: 4, v: 0.4 })
    .bass('bass', '1 1 1 1 1 1 1 1', { step: 0.25, len: 0.2, v: 0.85 }),
  acc: (x, hot, label) => {
    if (label === '引子') return;
    const dev = label[0] === 'B';
    x.bass('bass', hot ? '1 1 8 1 1 1 8 a' : '1 1 1 1 1 1 1 a', { step: 0.25, len: 0.22, v: 0.82 });
    if (dev) x.pad('org', { lo: 49, hi: 66, n: 4, v: 0.36 }).block('str', 'x x x x', { step: 0.25, lo: 56, hi: 72, n: 3, len: 0.2, v: 0.3 });
    else x.block('str', 'x x x x', { step: 0.25, lo: 56, hi: 72, n: 3, len: 0.2, v: 0.32 }).pad('org', { lo: 49, hi: 61, n: 2, v: 0.25 });
    for (let b = 0; b < x.len; b += 4) x.hit('od', 'odaiko', b, 0.75);
  },
  counter: (x, t) => x.mel('ctr', 'c#6w | d#6w | e6w | g6w | a6w | b6w', { tr: t, chk: false, v: 0.8 }),
  double: (x, t) => x.mel('org', BOSS.mA2, { tr: t, v: 0.7, chk: false }),
  hot: (x) => x.drum('hot', 'taiko', '. x x . x x . x', { step: 0.5, v: 0.6 }), hotUp: 1, hotBpm: 14,
};
BOSS.mA2 = bars(BOSS.mA, 0, 4) + ' | c#5h g5q. f#5e | g#5q a5q g#5q d5q | c#5q d5q c#5q g4q | c#4h. rq';

// 练习赛（家里）：G 小调（发展段 A 小调），150；25% 脉冲波断奏，跳着走、带休止，轻；拨弦分解和弦，低音八分，鼓轻、踩镲很轻；
// 发展段主音改成四分音符的大步，木琴在反拍对位。没有危急版（练习不急）。
const PRAC = {
  bpm: 150, space: 'room', wet: 1.1, lufs: -18, kick: 'x . . . x . . .', fill: 'flam', kickVol: -11, snVol: -15, hhVol: -24,
  parts: (S) => S.part('lead', 'pulse', { pan: 0.05, send: 0.22, vol: -2 }).part('ctr', 'xylo', { pan: -0.25, send: 0.25, vol: -6 }).part('pz', 'pizz', { pan: 0.28, send: 0.2, vol: -5 })
    .part('bass', 'sbass', { send: 0.04, vol: -9 }),
  introCh: 'Gm | D', A: 'Gm | Gm | Eb | F | Gm | Gm | Eb F | D', A2: 'Gm | Gm | Eb | F | Cm | D | Gm | Gm', B: 'Eb | F | Gm | Gm | Eb | F | D | D', turnCh: 'D | D',
  mA: "g5e' bb5e' a5e' c6e' bb5e' d6e' c6q | d6e' bb5e' c6e' a5e' bb5h | eb5e' g5e' f5e' a5e' g5e' bb5e' a5q | c6e' a5e' bb5e' g5e' a5h | g5e' bb5e' a5e' c6e' bb5e' d6e' c6e' eb6e' | d6e' f#6e' g6q rq d6q | eb6e' c6e' d6e' bb5e' c6e' a5e' bb5e' g5e' | f#5q a5q d6h",
  mB: 'eb5q g5q f5q a5q | g5q bb5q a5q c6q | bb5q d6q c6q eb6q | d6h bb5h | g5q bb5q a5q c6q | a5q c6q bb5q d6q | c6q eb6q d6q f#6q | a6q f#6q d6h',
  mTurn: "a5e' c6e' bb5e' d6e' c6e' eb6e' d6q | f#6q d6q a5h",
  intro: (x, t) => x.mel('lead', "rh g5e' bb5e' a5e' c6e' | bb5e' d6e' c6e' eb6e' d6h", { tr: t }).arp('pz', 'b 1 2 1 b 1 2 1', { step: 0.5, lo: 55, hi: 74, n: 3, v: 0.5 }).bass('bass', '1 8 1 8 5 8 1 8', { step: 0.5, len: 0.45, v: 0.7 }),
  acc: (x, hot, label) => {
    if (label === '引子') return;
    const dev = label[0] === 'B';
    x.bass('bass', '1 8 1 8 5 8 1 8', { step: 0.5, len: 0.45, v: 0.7 });
    if (dev) x.block('pz', '. x . x . x . x', { step: 0.5, lo: 58, hi: 74, n: 3, len: 0.3, v: 0.5 });
    else x.arp('pz', 'b 1 2 1 b 1 2 1', { step: 0.5, lo: 55, hi: 74, n: 3, v: 0.5 });
  },
  counter: (x, t) => x.arp('ctr', '. 3 . 2 . 3 . 1', { step: 0.5, lo: 70, hi: 89, n: 4, v: 0.45 }),
  double: (x, t) => x.mel('ctr', PRAC.mA2, { tr: t + 12, v: 0.45, chk: false }),
  hot: () => {},
};
PRAC.mA2 = bars(PRAC.mA, 0, 4) + " | c6e' eb6e' d6e' f6e' eb6e' g6e' f6q | f#6e' d6e' e6e' c6e' d6h | g6e' eb6e' f6e' d6e' eb6e' c6e' d6e' bb5e' | g5h. rq";

const SONGS = { bt_field: FIELD, bt_water: WATER, bt_forest: FOREST, bt_cave: CAVE, bt_hall: HALL, bt_fest: FEST, bt_final: FINAL, bt_boss: BOSS };
export const MUSIC = { battle_prac: () => battle('battle_prac', false, PRAC) };
for (const [id, c] of Object.entries(SONGS)) {
  MUSIC[id] = () => battle(id, false, c);
  MUSIC[id + '_hot'] = () => battle(id + '_hot', true, c);
}

const J = (id, bpm, fn, o = {}) => () => { const S = new Song(id, { bpm, space: 'hall', lufs: -17, tail: 3, trim: 0.004, fadeOut: 0.5, ...o }); fn(S); return S; };
export const JINGLE = {
  // 终结一击：大太鼓、钲、镲一样的重音，弦乐和篠笛一个长音往下落。
  bt_finish: J('bt_finish', 120, (S) => {
    S.part('fue', 'fue', { send: 0.35 }).part('str', 'strings', { send: 0.4, vol: -4 }).part('od', 'perc', { send: 0.4, vol: -5 })
      .part('ch', 'perc', { pan: 0.3, send: 0.4, vol: -10 }).part('cy', 'perc', { send: 0.5, vol: -16 });
    S.sec('', 1, (x) => x.chords('Em').hit('od', 'odaiko', 0, 1).hit('ch', 'chan', 0, 0.8).hit('cy', 'cym', 0, 0.6, { d: 0.05 }).hit('od', 'taiko', 0.5, 0.7)
      .note('str', 0, 3.5, [40, 52, 59, 64], 0.65).mel('fue', 'e6h. b5q', { chk: false }));
  }, { tail: 2.5 }),
  // 胜利（2026-11-11 重写，要凯旋的感觉）：C 大调，两支小号的号角——四度往上喊、三度叠着，弦乐和合成低音托底，
  // 军鼓滚奏推到每小节的重拍，镲和大太鼓砸开头和结尾，最后停在高音 C 的长音上。
  bt_win: J('bt_win', 144, (S) => {
    S.part('br', 'brass', { pan: 0.1, send: 0.3 }).part('br2', 'brass', { pan: -0.15, send: 0.3, vol: -4 }).part('str', 'strings', { send: 0.4, vol: -7 })
      .part('bass', 'sbass', { send: 0.05, vol: -6 }).part('sn', 'perc', { pan: 0.1, send: 0.25, vol: -12 }).part('od', 'perc', { send: 0.4, vol: -7 }).part('cy', 'perc', { send: 0.45, vol: -14 });
    S.sec('', 4, (x) => x.chords('C | F G | Am F | C')
      .mel('br', 'rq g4e c5e e5q g5q | a5q. f5e b5q. g5e | c6q. a5e c6q a5e c6e | e6w', { chk: false })
      .mel('br2', 'rq e4e g4e c5q e5q | f5q. c5e g5q. d5e | e5q. e5e f5q f5e a5e | g5w', { chk: false })
      .pad('str', { lo: 55, hi: 74, v: 0.4 }).bass('bass', '1 1 . 1 1 . 1 1', { step: 0.5, len: 0.45, v: 0.8 })
      .hit('od', 'odaiko', 0, 1).hit('cy', 'cym', 0, 0.7).roll('sn', 'snare', 3, 1, { v0: 0.3, v1: 0.9, step: 0.125 }).roll('sn', 'snare', 7, 1, { v0: 0.3, v1: 0.9, step: 0.125 })
      .roll('sn', 'snare', 10, 2, { v0: 0.3, v1: 1, step: 0.125 }).hit('od', 'odaiko', 12, 1).hit('cy', 'cym', 12, 0.8));
  }),
  // 胜利画面·输：A 小调，尺八往下走一句，筝两下，低太鼓。
  bt_lose: J('bt_lose', 92, (S) => {
    S.part('sh', 'shaku', { send: 0.35 }).part('koto', 'koto', { pan: -0.2, send: 0.3, vol: -4 }).part('str', 'strings', { send: 0.4, vol: -9 }).part('od', 'perc', { send: 0.35, vol: -10 });
    S.sec('', 2, (x) => x.chords('Am | Em').mel('sh', 'e5q d5q c5q b4q | a4h. rq', { chk: false }).arp('koto', 'b 1 2 3', { lo: 52, hi: 69, n: 3, v: 0.35 })
      .pad('str', { lo: 52, hi: 67, v: 0.3 }).hit('od', 'odaiko', 0, 0.6).hit('od', 'taiko', 4, 0.5));
  }),
};

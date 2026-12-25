// 场面的曲子和短乐句（2026-11-09，原创）：斗虫、钓鱼、剧情（温馨、悲伤、紧张）；早上、睡觉、成就、委托、升级、节日开始、钓到、跑了。
import { Song } from './music.mjs';

export const MUSIC = {
  // 钓鱼（一次接一次地钓时连着放）：轻松里带点专注。G 大调，马林巴唱（留着空等咬钩），尼龙吉他，低音，沙锤。循环。
  fishing() {
    const S = new Song('fishing', { bpm: 100, loop: true, space: 'hall', lufs: -20 });
    S.part('mar', 'marimba', { pan: 0.15, send: 0.25 })
      .part('gtr', 'nylon', { pan: -0.3, send: 0.18, vol: -5 })
      .part('pz', 'pizz', { pan: 0.3, send: 0.2, vol: -8 })
      .part('bass', 'bass', { send: 0.05, vol: -11 })
      .part('sk', 'perc', { pan: 0.4, send: 0.1, vol: -21 });
    const A = 'G | Em | C | D | G | Em | Am7 D7 | G';
    const mA = 'd5e g5e rq b5q rq | e5e g5e rq b4q rq | c5e e5e g5e e5e c6q g5q | a5q. f#5e d5h | b5e a5e g5e d5e rq g5q | e5e f#5e g5e b5e e6q rq | c6q. b5e a5q f#5q | g5h. rq';
    const B = 'C | D | Bm | Em | Am7 | D | G | D7';
    const mB = 'e5q g5q c6q. b5e | a5h f#5h | d5q. f#5e b5q a5q | g5h. rq | c6q. a5e e5q g5q | f#5h a5h | b5q. a5e g5q d5q | c6h. rq';
    const acc = (x) => x.arp('gtr', 'b . 1 2 B . 2 1', { lo: 55, hi: 72, n: 3, v: 0.42 }).bass('bass', '1 . 5 .', { v: 0.55 }).drum('sk', 'shaker', 'x o o o', { step: 0.5, v: 0.4 });
    S.sec('A', 8, (x) => acc(x.chords(A)).mel('mar', mA));
    S.sec('B', 8, (x) => acc(x.chords(B)).mel('mar', mB).counter('pz', { lo: 62, hi: 74, rh: 'q q q q', v: 0.4 }));
    S.sec("A'", 8, (x) => acc(x.chords(A)).mel('mar', mA).mel('pz', mA, { tr: -12, v: 0.5 }));
    return S;
  },

  // 好感剧情：温馨。D 大调，钢琴唱，第二遍长笛，弦乐托着。循环。
  heart() {
    const S = new Song('heart', { bpm: 72, loop: true, space: 'hall', lufs: -20 });
    S.part('pno', 'piano', { pan: 0.05, send: 0.3 })
      .part('pnoL', 'piano', { pan: -0.15, send: 0.3, vol: -7, opt: { pedal: true } })
      .part('fl', 'flute', { pan: 0.15, send: 0.35, vol: -1 })
      .part('sec', 'section', { send: 0.4, vol: -7 })
      .part('str', 'strings', { send: 0.42, vol: -12 });
    const A = 'D | F#m7 | Gmaj7 | A | Bm7 | F#m7 | Gmaj7 | A7sus4 A7';
    const mA = 'f#5q. e5e d5q a5q | a5h. f#5q | g5q. f#5e g5q b5q | a5w | b5q. a5e f#5q d5q | c#6q. b5e a5q e5q | d6q. c#6e b5q g5q | a5h g5h';
    const B = 'Gmaj7 | A | F#m7 | Bm7 | Em7 | A | D/F# G | A7';
    const mB = 'b5q. a5e g5q d5q | c#6h. a5q | a5q. f#5e c#5q e5q | d5h. b4q | g5q. f#5e e5q b5q | c#6h a5h | f#5h g5h | e5h c#5h';
    const lh = (x) => x.arp('pnoL', 'b 1 2 3 2 1 2 1', { lo: 54, hi: 69, n: 3, v: 0.34, blo: 38 });
    S.sec('A', 8, (x) => lh(x.chords(A)).mel('pno', mA).pad('str', { lo: 54, hi: 71, v: 0.26 }));
    S.sec('B', 8, (x) => lh(x.chords(B)).mel('fl', mB).counter('sec', { lo: 57, hi: 69, rh: 'w', v: 0.38 }));
    S.sec("A'", 8, (x) => lh(x.chords(A)).mel('fl', mA).counter('pno', { lo: 69, hi: 81, rh: 'h h', v: 0.32 }).pad('str', { lo: 54, hi: 71, v: 0.3 }));
    return S;
  },

  // 悲伤剧情：A 小调，大提琴唱，钢琴、筝。循环。
  sad() {
    const S = new Song('sad', { bpm: 60, loop: true, space: 'hall', lufs: -21 });
    S.part('vc', 'cello', { pan: -0.05, send: 0.4 })
      .part('pno', 'piano', { pan: 0.1, send: 0.35, vol: -2 })
      .part('pnoL', 'piano', { pan: -0.15, send: 0.35, vol: -8, opt: { pedal: true } })
      .part('koto', 'koto', { pan: 0.3, send: 0.38, vol: -9 })
      .part('str', 'strings', { send: 0.45, vol: -13 });
    const A = 'Am | Fmaj7 | Dm7 | E7 | Am | Fmaj7 | Bm7b5 | E7';
    const mA = 'e5h. c5q | c5q. b4e a4h | f4h a4h | g#4w | a4q. b4e c5q e5q | f5h. e5q | d5q. c5e b4h | b4w';
    const B = 'Fmaj7 | G | Em7 | Am | Dm7 | G | Cmaj7 | E7';
    const mB = 'a5q. g5e f5q c5q | d5h. b4q | e5q. d5e b4q g4q | a4w | f5q. e5e d5q a4q | b4h d5h | e5q. d5e c5q g4q | g#4h. rq';
    const lh = (x) => x.arp('pnoL', 'b - 1 - 2 - 1 -', { lo: 52, hi: 67, n: 3, v: 0.3, blo: 33 });
    S.sec('A', 8, (x) => lh(x.chords(A)).mel('vc', mA).pad('str', { lo: 52, hi: 69, v: 0.24 }));
    S.sec('B', 8, (x) => lh(x.chords(B)).mel('pno', mB, { v: 0.8 }).counter('vc', { lo: 45, hi: 57, rh: 'w', v: 0.4 }).sparkle('koto', [9, 0, 2, 4, 7], { lo: 72, hi: 84, n: 4, v: 0.35 }));
    return S;
  },

  // 紧张剧情：C 小调，低音大提琴断奏固定音型，太鼓心跳，长笛的不协和长音，那不勒斯和弦（降 D）。循环。
  tense() {
    const S = new Song('tense', { bpm: 96, loop: true, space: 'hall', lufs: -20 });
    S.part('vc', 'cello', { pan: -0.1, send: 0.25, vol: -3 })
      .part('fl', 'flute', { pan: 0.15, send: 0.4, vol: -4 })
      .part('sec', 'section', { send: 0.4, vol: -6 })
      .part('pz', 'pizz', { pan: 0.3, send: 0.25, vol: -9 })
      .part('dr', 'perc', { send: 0.35, vol: -9 })
      .part('ka', 'perc', { pan: 0.3, send: 0.3, vol: -20 });
    const A = 'Cm | Cm | Ab | G | Cm | Cm | Db | G7';
    const mA = 'g5w | ab5h g5h | c6h. b5q | b5w | eb6h d6h | c6h g5h | ab5h db6h | b5w';
    const B = 'Ab | Bb | Gm | Cm | Ab | Db | G | G7';
    const mB = 'c6w | d6w | bb5w | c6w | eb6h c6h | db6w | b5h d6h | f6h. rq';
    const ost = (x) => x.bass('vc', '1 1 1 1 1 1 1 1', { step: 0.5, lo: 36, len: 0.5, v: 0.55 }).drum('dr', 'taiko', 'x . . x . . . . . . . . . . . .', { step: 0.25, v: 0.6 })
      .drum('ka', 'ka', 'x x x x', { step: 1, v: 0.35 }).arp('pz', '. 0 . 1 . 2 . 1', { lo: 55, hi: 67, n: 3, v: 0.4 });
    S.sec('A', 8, (x) => ost(x.chords(A)).mel('fl', mA, { chk: false }));
    S.sec('B', 8, (x) => ost(x.chords(B)).mel('sec', mB, { chk: false }).mel('fl', mB, { tr: 12, v: 0.4, chk: false }));
    S.sec("A'", 8, (x) => ost(x.chords(A)).mel('fl', mA, { chk: false }).pad('sec', { lo: 48, hi: 60, n: 2, v: 0.3 }));
    return S;
  },

  // 开场动画甲曲“城里”（2026-11-12，开场重做，分镜 S01～S06）：钢琴独奏，E 小调，80 拍，一小节 3 秒，11 小节正好 33 秒。不循环。
  // 前 7 小节小调，力度低、音色暗、左手稀；第 6、7 小节（15～21 秒，S04 翻抽屉）渐弱变稀；第 8 小节（21 秒，S05 读信）
  // 借 Am7 转到 G 大调，旋律升高、左手铺满变暖；最后一小节停在 D7sus4 上踩着踏板响，正好接乙曲开头的 G。
  op_city() {
    const S = new Song('op_city', { bpm: 80, space: 'room', lufs: -19.5, tail: 3.5, fadeOut: 1.2 });
    S.part('rh', 'piano', { pan: 0.08, send: 0.32, vol: -1 })
      .part('lh', 'piano', { pan: -0.12, send: 0.32, vol: -7 });
    const ped = { o: { pedal: true } };
    S.sec('雨夜', 5, (x) => x.chords('Em | Cmaj7 | Am7 | B7sus4 B7 | Em')
      .mel('rh', '{p} rh b4q. a4e | g4h. e4q | rq c5q b4q a4q | a4h f#4h | rq b4e c5e d5q. b4e', { v: 0.85 })
      .arp('lh', 'b 1 2 3 - 2 1 -', { lo: 47, hi: 64, n: 3, v: 0.3, blo: 38, ring: 1.6 }));
    S.sec('抽屉', 2, (x) => x.chords('Cmaj7 | Am7 D7sus4')
      .mel('rh', '{p} e5h. d5e b4e | {pp} c5q. b4e a4h', { v: 0.85 })
      .arp('lh', 'b - 1 - 2 - - -', { lo: 47, hi: 64, n: 3, v: 0.22, blo: 38, ring: 1.6 }));
    S.sec('读信', 3, (x) => x.chords('G | D/F# | Em7 Cmaj7')
      .mel('rh', '{mp} rq d5q g5q. f#5e | f#5q. g5e a5h | g5q. e5e d5q g5q', { v: 0.95 })
      .arp('lh', 'b 1 2 3 4 3 2 1', { lo: 50, hi: 67, n: 4, v: 0.34, blo: 38, ring: 1.4 }));
    S.sec('收尾', 1, (x) => x.chords('Am7 D7sus4')
      .mel('rh', '{mp} e5h rh', { v: 0.9 })
      .arp('lh', 'b 1 2 3 . . . .', { lo: 50, hi: 67, n: 4, v: 0.3, blo: 38, ring: 1.4 })
      .note('rh', 2, 2, 'd5', 0.42, ped).note('rh', 2, 2, 'g4', 0.3, ped)
      .note('lh', 2, 2, 'd3', 0.34, ped).note('lh', 2.5, 1.5, 'a3', 0.26, ped).note('lh', 3, 1, 'c4', 0.24, ped));
    return S;
  },

  // 开场动画乙曲“旅程”（2026-11-12，分镜 S07～S12）：G 大调，104 拍，一小节约 2.31 秒，12 小节约 27.7 秒，尾巴淡出到 29 秒左右。不循环。
  // 每换一辆车加一件乐器：1～2 小节（S07 飞机）钢弦木吉他扫弦；3～4（S08 特急）加弦乐；5～6（S09 小火车）加口琴唱旋律；
  // 7～8（S10 山路大巴）加低音、沙锤、钟琴，最满；9～10（S11 末班小巴）收小，吉他改分解、长笛轻轻接，最后落在主和弦 G 上，约 20.5 秒起淡出、24 秒收完
  // （2026-11-12 开场改方向：旅程只到 S11 共 24 秒，终点站以后在游戏里演，原来的第 11～12 小节“终点站”去掉了）。
  op_journey() {
    const S = new Song('op_journey', { bpm: 104, space: 'hall', lufs: -19.5, tail: 0.2, fadeOut: 3.4, maxSec: 24 });
    S.part('gtr', 'steel', { pan: -0.22, send: 0.18, vol: -3 })
      .part('str', 'strings', { send: 0.42, vol: -10 })
      .part('hm', 'harmonica', { pan: 0.12, send: 0.28, vol: -4 })
      .part('fl', 'flute', { pan: 0.15, send: 0.34, vol: -3 })
      .part('bass', 'bass', { send: 0.06, vol: -8 })
      .part('sh', 'perc', { pan: 0.4, send: 0.1, vol: -19 })
      .part('glk', 'glock', { pan: 0.35, send: 0.4, vol: -15 });
    const st = 'D . D U . U D U', gv = { lo: 52, hi: 71, n: 4, v: 0.5 }, pick = 'b 2 1 3 B 2 1 3', pv = { lo: 55, hi: 72, n: 3, v: 0.4, blo: 40 };
    S.sec('飞机', 2, (x) => x.chords('G | Cadd9').strum('gtr', st, { ...gv, v: 0.42 }));
    S.sec('特急', 2, (x) => x.chords('Em7 | Dsus4 D').strum('gtr', st, gv).pad('str', { lo: 52, hi: 69, v: 0.28 }));
    S.sec('小火车', 2, (x) => x.chords('G | D/F#').strum('gtr', st, gv).pad('str', { lo: 52, hi: 69, v: 0.3 })
      .mel('hm', '{mf} b4e d5e g5q. f#5e e5e d5e | d5q. a4e d5q e5q'));
    S.sec('山路', 2, (x) => x.chords('Em7 | Cadd9 D').strum('gtr', st, { ...gv, v: 0.55 }).pad('str', { lo: 52, hi: 69, v: 0.34 })
      .mel('hm', '{mf} g5q. f#5e e5e d5e b4q | c5q e5q d5h').bass('bass', '1 - 5 a', { v: 0.55 })
      .drum('sh', 'shaker', 'oxox', { v: 0.5 }).sparkle('glk', [7, 11, 2], { lo: 79, hi: 91, n: 3, v: 0.3 }));
    S.sec('末班车', 2, (x) => x.chords('Cadd9 | G').arp('gtr', pick, pv).pad('str', { lo: 52, hi: 67, v: 0.2 })
      .mel('fl', '{p} e5h. d5e c5e | b4h g4h'));
    return S;
  },
};

// 短乐句：不循环，按 -18 LUFS
const J = (id, bpm, fn, o = {}) => () => { const S = new Song(id, { bpm, space: 'hall', lufs: -18, tail: 3, trim: 0.004, fadeOut: 0.5, ...o }); fn(S); return S; };
// 电视节目片头：约 3 秒（超过 3.4 秒的余音截掉并淡出）
const JT = (id, bpm, fn, o = {}) => J(id, bpm, fn, { maxSec: 3.4, fadeOut: 1.0, ...o });
export const JINGLE = {
  // 早上：筝的上行琶音接长笛一句全作主题的开头
  morning: J('morning', 96, (S) => {
    S.part('koto', 'koto', { pan: 0.2, send: 0.3 }).part('fl', 'flute', { send: 0.35 }).part('str', 'strings', { send: 0.4, vol: -10 }).part('glk', 'glock', { pan: -0.3, send: 0.4, vol: -12 });
    S.sec('', 2, (x) => x.chords('D | D').gliss('koto', 0, 1.5, 'd4', 'a5', [2, 4, 6, 9, 11], { v: 0.5 }).mel('fl', 'a4e d5e e5q f#5q a5h.', { at: 1.5, chk: false }).pad('str', { lo: 57, hi: 74, v: 0.3 }).note('glk', 4, 2, 'a6', 0.5).note('glk', 5, 2, 'f#6', 0.4));
  }, { tail: 3 }),
  // 睡觉：八音盒的摇篮曲
  day_end: J('day_end', 84, (S) => {
    S.part('mb', 'musicbox', { pan: 0.1, send: 0.45 }).part('harp', 'harp', { pan: -0.2, send: 0.4, vol: -5 }).part('str', 'strings', { send: 0.45, vol: -12 });
    S.sec('', 2, (x) => x.chords('G | D').mel('mb', 'b5q g5q e5q f#5q | d5h. rq', { tr: 0, chk: false }).arp('harp', 'b 1 2 3', { lo: 55, hi: 71, n: 3, v: 0.35 }).pad('str', { lo: 55, hi: 69, v: 0.25 }));
  }),
  // 成就：筝刮奏上去，钟和弦乐的大和弦
  achievement: J('achievement', 100, (S) => {
    S.part('koto', 'koto', { pan: 0.25, send: 0.35 }).part('str', 'strings', { send: 0.4, vol: -4 }).part('glk', 'glock', { pan: -0.25, send: 0.45, vol: -6 }).part('cel', 'celesta', { pan: 0.3, send: 0.45, vol: -6 }).part('dr', 'perc', { send: 0.5, vol: -10 });
    S.sec('', 2, (x) => x.chords('D | D').gliss('koto', 0, 1, 'd4', 'd6', [2, 4, 6, 9, 11], { v: 0.55 }).note('str', 1, 4.5, [50, 57, 62, 66, 69], 0.6).mel('glk', 'rq d6q a6h | d7w', { chk: false }).note('cel', 1, 3, 'f#6', 0.5).hit('dr', 'odaiko', 1, 0.6).hit('dr', 'chan', 1, 0.4));
  }),
  // 委托完成：马林巴和吉他的终止式
  quest_done: J('quest_done', 112, (S) => {
    S.part('mar', 'marimba', { pan: 0.15, send: 0.3 }).part('gtr', 'nylon', { pan: -0.25, send: 0.25, vol: -3 }).part('glk', 'glock', { pan: 0.3, send: 0.4, vol: -12 });
    S.sec('', 2, (x) => x.chords('G A | D').mel('mar', 'e5e f#5e g5e a5e b5q c#6q | d6h. rq', { chk: false }).strum('gtr', 'D . . . D . . .', { lo: 50, hi: 67, n: 4, v: 0.5, step: 0.5 }).note('glk', 4, 2, 'a6', 0.5));
  }),
  // 升级：钢片琴快速上行，竖琴，闪一下
  level_up: J('level_up', 100, (S) => {
    S.part('cel', 'celesta', { pan: 0.2, send: 0.4 }).part('harp', 'harp', { pan: -0.25, send: 0.4, vol: -2 }).part('str', 'strings', { send: 0.45, vol: -8 }).part('tri', 'perc', { pan: 0.35, send: 0.5, vol: -14 });
    S.sec('', 2, (x) => x.chords('D | D').mel('cel', 'd5x f#5x a5x d6x f#6x a6x d7h. | rw', { chk: false }).gliss('harp', 0, 1, 'd4', 'a5', [2, 6, 9]).note('str', 1, 4, [62, 66, 69, 74], 0.5).hit('tri', 'tri', 1, 0.6));
  }),
  // 节日开始：太鼓滚奏、钲、篠笛一句
  festival_start: J('festival_start', 120, (S) => {
    S.part('fue', 'fue', { send: 0.3 }).part('tk', 'perc', { send: 0.3, vol: -8 }).part('ch', 'perc', { pan: 0.3, send: 0.3, vol: -14 }).part('od', 'perc', { send: 0.35, vol: -8 });
    S.sec('', 2, (x) => x.chords('D | D').roll('tk', 'shime', 0, 2, { v0: 0.3, v1: 1, step: 0.125 }).hit('od', 'odaiko', 2, 0.9).hit('ch', 'chan', 2, 0.7).hit('ch', 'chanD', 2.5, 0.5).hit('ch', 'chan', 3, 0.6)
      .mel('fue', 'rh a5e b5e d6e e6e | d6h. rq', { chk: false }).hit('od', 'taiko', 4, 0.8).hit('ch', 'chan', 4, 0.7));
  }, { space: 'open' }),
  // 钓到了
  catch_ok: J('catch_ok', 120, (S) => {
    S.part('xy', 'xylo', { pan: 0.15, send: 0.3 }).part('gtr', 'steel', { pan: -0.25, send: 0.2, vol: -4 }).part('glk', 'glock', { pan: 0.3, send: 0.4, vol: -10 });
    S.sec('', 2, (x) => x.chords('G | G').mel('xy', 'g5e b5e d6e g6h.', { chk: false }).strum('gtr', 'D . . . . . . .', { lo: 50, hi: 67, n: 5, v: 0.55 }).note('glk', 1.5, 2, 'g6', 0.45));
  }),
  // 钓到稀有鱼（三星，2026-11-11）：木琴往上跑两个八度、钢片琴闪一下、弦乐托底
  catch_rare: J('catch_rare', 126, (S) => {
    S.part('xy', 'xylo', { pan: 0.15, send: 0.3 }).part('cel', 'celesta', { pan: -0.2, send: 0.4, vol: -4 }).part('str', 'strings', { send: 0.45, vol: -9 }).part('glk', 'glock', { pan: 0.3, send: 0.45, vol: -9 });
    S.sec('', 2, (x) => x.chords('D | G D').mel('xy', 'd5s f#5s a5s d6s e6e f#6e a6h | g6e. f#6s d6h.', { chk: false }).mel('cel', 'rh rq a6e b6e | d7h. rq', { chk: false }).note('str', 0, 4, [62, 66, 69], 0.45).note('glk', 1.5, 2, 'a6', 0.5).note('glk', 3, 2, 'd7', 0.45));
  }),
  // 钓到很稀有的鱼（四、五星）：竖琴刮奏、钟琴、弦乐和一声小锣，更长更亮
  catch_epic: J('catch_epic', 112, (S) => {
    S.part('harp', 'harp', { pan: -0.25, send: 0.45 }).part('xy', 'xylo', { pan: 0.15, send: 0.3 }).part('glk', 'glock', { pan: 0.3, send: 0.5, vol: -6 }).part('str', 'strings', { send: 0.5, vol: -7 }).part('tri', 'perc', { pan: 0.35, send: 0.5, vol: -12 });
    S.sec('', 3, (x) => x.chords('C | F G | C').gliss('harp', 0, 1, 'c4', 'g6', [0, 4, 7]).mel('xy', 'rq c6e e6e g6q c7q | a6e. g6s f6e a6e g6q b6q | c7w', { chk: false })
      .note('str', 1, 8, [60, 64, 67, 72], 0.5).note('glk', 4, 2, 'e7', 0.5).note('glk', 8, 4, 'c7', 0.5).hit('tri', 'tri', 8, 0.7));
  }),
  // 钓上来的是杂物：马林巴“咚咚”往下掉，有点好笑
  catch_junk: J('catch_junk', 132, (S) => {
    S.part('mar', 'marimba', { pan: 0.1, send: 0.25 }).part('bass', 'bass', { send: 0.1, vol: -6 });
    S.sec('', 1, (x) => x.chords('C').mel('mar', 'g5s e5s c5e. g4s c4q', { chk: false }).note('bass', 1, 1, 'c2', 0.5));
  }),
  // 跑了
  catch_fail: J('catch_fail', 100, (S) => {
    S.part('mar', 'marimba', { pan: 0.1, send: 0.3 }).part('bass', 'bass', { send: 0.1, vol: -4 });
    S.sec('', 2, (x) => x.chords('Em | Em').mel('mar', 'e5e d5e b4e g4h.', { chk: false }).note('bass', 2, 2, 'e2', 0.5));
  }),
  // ---------- 2026-11-11 补的短乐句（主管定）：恋爱三段、好感升心 ----------
  // 开始交往：竖琴分解和弦托着长笛一句，害羞又甜；降 E 大调加九音，最后钟琴点两下。
  love_date: J('love_date', 84, (S) => {
    S.part('fl', 'flute', { pan: 0.1, send: 0.4 }).part('harp', 'harp', { pan: -0.25, send: 0.4, vol: -3 }).part('str', 'strings', { send: 0.45, vol: -10 }).part('glk', 'glock', { pan: 0.3, send: 0.45, vol: -12 });
    S.sec('', 2, (x) => x.chords('Ebadd9 Abmaj7 | Bb Eb').mel('fl', 'g5e bb5e eb6q d6e c6e bb5q | c6q d6q eb6h', { chk: false })
      .arp('harp', 'b 1 2 3', { lo: 55, hi: 74, n: 3, v: 0.35 }).pad('str', { lo: 55, hi: 70, v: 0.25 }).note('glk', 6, 2, 'g6', 0.45).note('glk', 6.5, 2, 'bb6', 0.35));
  }),
  // 求婚：小提琴一句往上，弦乐慢慢涌上来，大提琴托底，竖琴一划、钢片琴三点，停在明亮的 C 大调上。
  love_propose: J('love_propose', 76, (S) => {
    S.part('vn', 'violin', { pan: 0.05, send: 0.4 }).part('str', 'strings', { send: 0.45, vol: -6 }).part('cel', 'celesta', { pan: 0.3, send: 0.45, vol: -8 })
      .part('harp', 'harp', { pan: -0.3, send: 0.4, vol: -6 }).part('vc', 'cello', { pan: -0.15, send: 0.35, vol: -8 });
    S.sec('', 2, (x) => x.chords('Fmaj7 G | C').mel('vn', 'e5q a5q c6q. b5e | c6w', { chk: false }).mel('vc', 'f3h g3h | c3w', { chk: false })
      .pad('str', { lo: 55, hi: 72, v: 0.3 }).gliss('harp', 4, 1, 'c4', 'c6', [0, 4, 7]).note('cel', 4, 2, 'e6', 0.45).note('cel', 4.25, 2, 'g6', 0.4).note('cel', 4.5, 2, 'c7', 0.4));
  }),
  // 结婚：神社的婚礼——笙的和音，筝刮上去，筚篥唱一句，铃串一摇，钟琴两点；喜庆又庄重，D 大调。婚礼过场开头放。
  love_wed: J('love_wed', 72, (S) => {
    S.part('hi', 'hichiriki', { pan: 0.05, send: 0.4 }).part('sho', 'sho', { send: 0.45, vol: -8 }).part('koto', 'koto', { pan: 0.3, send: 0.35, vol: -3 })
      .part('sz', 'perc', { pan: -0.3, send: 0.5, vol: -12 }).part('glk', 'glock', { pan: 0.25, send: 0.5, vol: -12 });
    S.sec('', 2, (x) => x.chords('G A | D').gliss('koto', 0, 1, 'd4', 'd6', [2, 4, 6, 9, 11], { v: 0.55 }).mel('hi', 'rq b4q e5q. f#5e | d5w', { chk: false })
      .pad('sho', { lo: 62, hi: 79, n: 4, v: 0.3 }).hit('sz', 'suzu', 0, 0.7).hit('sz', 'suzu', 4, 0.8).note('glk', 4, 2, 'f#6', 0.45).note('glk', 4.5, 2, 'a6', 0.4));
  }, { space: 'temple' }),
  // 好感升心：两下轻轻的心跳，八音盒往上跳一个六度再落下来，弦乐暖暖地托一下；短，不和升级（钢片琴快速上行）撞。
  // ---------- 电视节目（2026-11-13，主管派工，用户定）：七档节目各一小段约 3 秒的片头，天气预报一段 ----------
  // 料理：马林巴蹦蹦跳跳的上行加吉他拨弦，G 大调，最后叮一声（像锅铲碰锅沿）
  tv_cook: JT('tv_cook', 150, (S) => {
    S.part('mar', 'marimba', { pan: 0.1, send: 0.25 }).part('gtr', 'nylon', { pan: -0.25, send: 0.2, vol: -3 }).part('pz', 'pizz', { send: 0.1, vol: -6 }).part('glk', 'glock', { pan: 0.3, send: 0.4, vol: -8 });
    S.sec('', 2, (x) => x.chords('G | D G').mel('mar', 'd5e g5e b5e d6e b5e g5e d5e g5e | b5q d6q g6h', { chk: false }).strum('gtr', 'D . u . D . u .', { lo: 50, hi: 67, n: 4, v: 0.5 }).bass('pz', '1 . 5 .', { v: 0.6 }).note('glk', 6, 1.5, 'g6', 0.55));
  }, { tail: 1.5 }),
  // 虫：沙沙的拇指琴小快步加钢片琴，E 小调五声，最后一颗小音（像虫子停在叶子上）
  tv_bug: JT('tv_bug', 150, (S) => {
    S.part('kal', 'kalimba', { pan: -0.2, send: 0.3 }).part('cel', 'celesta', { pan: 0.25, send: 0.4, vol: -5 }).part('pz', 'pizz', { send: 0.1, vol: -6 });
    S.sec('', 2, (x) => x.chords('Em | Em').mel('kal', 'e5s g5s a5s b5s d6s b5s a5s g5s e5s g5s a5s b5s d6e a5e | e6q b5e g5e e5h', { chk: false }).mel('cel', 'rh rq e6e g6e | b6q rq rh', { v: 0.6, chk: false }).bass('pz', '1 . . 5', { v: 0.55 }));
  }, { tail: 1.5 }),
  // 鱼：竖琴的水波琶音加颤音琴，F 大调，最后冒一个泡
  tv_fish: JT('tv_fish', 132, (S) => {
    S.part('harp', 'harp', { pan: -0.2, send: 0.4 }).part('vib', 'vibes', { pan: 0.25, send: 0.4, vol: -4 }).part('str', 'strings', { send: 0.45, vol: -12 });
    S.sec('', 2, (x) => x.chords('Fmaj7 | Bbmaj7 F').mel('harp', 'f4e a4e c5e f5e a5e c6e f6e c6e | a5q f5q c5h', { chk: false }).mel('vib', 'rw | f5h rh', { chk: false }).pad('str', { lo: 53, hi: 72, v: 0.3 }));
  }, { tail: 1.8 }),
  // 农事：吉他刷弦和手风琴的小民谣调，D 大调，鸡啼似的上扬收尾
  tv_farm: JT('tv_farm', 140, (S) => {
    S.part('gtr', 'steel', { pan: -0.3, send: 0.2 }).part('acc', 'accordion', { pan: 0.2, send: 0.25, vol: -2 }).part('bass', 'bass', { send: 0.06, vol: -6 });
    S.sec('', 2, (x) => x.chords('D | A D').mel('acc', 'd5q d5e e5e f#5q a5q | b5q a5q d6h', { chk: false }).strum('gtr', 'D . d u D . d u', { lo: 52, hi: 69, n: 4, v: 0.55 }).bass('bass', '1 . 5 .', { v: 0.6 }));
  }, { tail: 1.5 }),
  // 山野和矿洞：篠笛的呼唤加太鼓的闷响，A 小调，余音拉长
  tv_mount: JT('tv_mount', 150, (S) => {
    S.part('fl', 'shaku', { pan: 0.1, send: 0.4 }).part('sh', 'sho', { send: 0.4, vol: -10 }).part('dr', 'perc', { send: 0.4, vol: -4 });
    S.sec('', 2, (x) => x.chords('Am | Am').mel('fl', 'a4q e5e a5e g5q e5q | a5h. rq', { chk: false }).pad('sh', { lo: 57, hi: 76, n: 3, v: 0.4 }).hit('dr', 'odaiko', 0, 0.8).hit('dr', 'taiko', 2, 0.6).hit('dr', 'odaiko', 4, 0.9));
  }, { tail: 2.2 }),
  // 村里一周：铜管的新闻式号角加钟琴，降 B 大调，明亮干脆
  tv_week: JT('tv_week', 150, (S) => {
    S.part('br', 'brass', { send: 0.3 }).part('glk', 'glock', { pan: 0.3, send: 0.4, vol: -6 }).part('sd', 'perc', { send: 0.2, vol: -8 }).part('str', 'strings', { send: 0.4, vol: -10 });
    S.sec('', 2, (x) => x.chords('Bb | Bb F').mel('br', 'bb4e d5e f5e bb5e d6q bb5q | f6h. rq', { chk: false }).mel('glk', 'rh rh | bb6w', { v: 0.6, chk: false }).roll('sd', 'snare', 0, 1, { v0: 0.2, v1: 0.8, step: 0.125 }).hit('sd', 'snare', 4, 0.7).pad('str', { lo: 53, hi: 72, v: 0.3 }));
  }, { tail: 1.5 }),
  // 斗虫：铜管的冲锋短句加低音鼓点，D 小调，最后一记重音
  tv_battle: JT('tv_battle', 170, (S) => {
    S.part('br', 'brass', { send: 0.25 }).part('sb', 'sbass', { send: 0.06, vol: -4 }).part('dr', 'perc', { send: 0.2, vol: -3 });
    S.sec('', 2, (x) => x.chords('Dm | Bb A').mel('br', 'd5e d5e f5e d5e a5q g5q | d6h. rq', { chk: false }).bass('sb', '1 1 8 1', { v: 0.7, step: 0.5 }).drum('dr', 'kick', 'x . x . x . x .', { v: 0.8, step: 0.5 }).drum('dr', 'snare', '. . x . . . x .', { v: 0.7, step: 0.5 }).hit('dr', 'cym', 0, 0.5).hit('dr', 'cym', 6, 0.7).hit('dr', 'kick', 6, 1));
  }, { tail: 1.6 }),
  // 天气预报：颤音琴加吉他的轻快小曲，C 大调，4 小节约 8 秒（播预报文字时垫着，不循环）
  tv_weather: J('tv_weather', 120, (S) => {
    S.part('vib', 'vibes', { pan: 0.2, send: 0.3 }).part('gtr', 'nylon', { pan: -0.25, send: 0.2, vol: -3 }).part('bass', 'bass', { send: 0.06, vol: -7 }).part('br', 'perc', { pan: 0.3, send: 0.1, vol: -16 });
    S.sec('', 4, (x) => x.chords('C | Am | F | G7 C').mel('vib', 'e5q g5e a5e g5q e5q | c5q d5e e5e d5h | a5q g5e f5e a5q c6q | d6q b5q c6h', { chk: false }).arp('gtr', 'b 1 2 3 2 1 2 3', { lo: 52, hi: 69, n: 3, v: 0.4, blo: 40 }).bass('bass', '1 . 5 .', { v: 0.5 }).drum('br', 'brush', 'x . x . x . x .', { v: 0.5, step: 0.5 }));
  }, { tail: 2 }),
  heart_up: J('heart_up', 100, (S) => {
    S.part('mb', 'musicbox', { pan: 0.1, send: 0.45 }).part('str', 'strings', { send: 0.45, vol: -10 }).part('hb', 'perc', { send: 0.2, vol: -10 });
    S.sec('', 1, (x) => x.chords('Fadd9').hit('hb', 'kick', 0, 0.45).hit('hb', 'kick', 0.4, 0.35).mel('mb', 'rq c6e a6q g6e f6q', { chk: false }).pad('str', { lo: 60, hi: 72, v: 0.25 }));
  }, { tail: 2 }),
};

// 标题、四季、夜里、天气的曲子（2026-11-09，原创）。记谱和伴奏写法见 music.mjs 开头。
// 四季白天各两首轮换、傍晚一首（同季主题换配器放慢）；夜里分暖（春夏）冷（秋冬）；雨两首、雪一首。
import { Song } from './music.mjs';

const bars = (m, a, b) => m.split('|').slice(a, b).join('|');
// 春 A 的主题（G 大调）：傍晚曲移调再用
const SA_A = 'd5e d5e b4e d5e e5q d5q | a4e b4e a4e f#4e a4h | g4e a4e b4e d5e e5q. d5e | b4h. rq | e5e e5e g5e e5e d5q e5q | d5e b4e a4e b4e d5h | c5q. b4e a4q e5q | d5h. rq';
const SA_A2 = 'd5q. b4e d5q e5q | f#5q. e5e d5q a4q | g4e a4e b4e d5e e5h | d5q b4q f#4h | e5q. g5e e5q d5q | f#5h a5h | e5q. d5e b4q a4q | g4h. rq';
const SA_B = 'g5q. e5e g5q a5q | f#5q. e5e d5h | d5q. b4e d5q f#5q | e5h b4h | c5q. e5e a5q g5q | f#5q. a5e d6h | b5q. a5e g5q e5q | g5h f#5h';
// 秋 A 的 B 段（F 大调）：秋天傍晚再用
const AU_B = 'F | C | Dm | Am | Bb | F | Gm7 | A7';
const AU_MB = 'c5q. f5e a5q f5q | g5h e5h | f5q. e5e d5q a5q | e5h. rq | d5q. f5e bb5q a5q | a5q. g5e f5h | g5q. f5e d5q bb4q | c#5h. e5q';

// 标题曲的和弦和旋律（标题曲和开场动画的剪辑版 op_title 共用）
const TI_h = 're a4e d5q. e5e f#5q | e5q. d5e c#5h | d5q b4q f#5q. e5e | d5h rq a4q';
const TI = {
  IN: 'D | Bm7 | Gmaj7 | A7sus4 A7',
  A: 'D | A/C# | Bm7 | Bm7/A | Gmaj7 | D/F# | Em7 | A7sus4 A7',
  A2: 'D | A/C# | Bm7 | Bm7/A | Gmaj7 | D/F# | Em7 A7 | D',
  B: 'Bm | G | D | A | Bm | G | Em7 | A7sus4 A7',
  mA: TI_h + ' | b4q d5q g5q. f#5e | f#5q. e5e d5q a4q | b4q. d5e e5q g5q | e5h. rq',
  mA2: TI_h + ' | b4q d5q g5q b5q | a5q. f#5e d5q e5q | e5q. f#5e g5q. e5e | d5w',
  mB: 'f#5q. a5e b5q f#5q | g5h d5q e5q | f#5q. e5e f#5q a5q | e5h. c#5q | d5q. f#5e b5q a5q | g5q. a5e b5q d6q | b5q. a5e g5q e5q | d5h c#5h',
  arp: 'b 1 2 3 4 3 2 1', pv: { lo: 57, hi: 76, n: 4, v: 0.42, blo: 38 }, kt: { step: 0.25, lo: 69, hi: 88, n: 4, v: 0.3 },
};

export const MUSIC = {
  // 开场动画第三段“流萤村”（2026-11-12，分镜 S13～S17，约 37 秒）：标题曲的剪辑版，同样的乐器和主题，不循环。
  // 原曲从前奏到高潮（B 段）要 60 秒，开场这一段只有 37 秒，所以压成 13 小节（80 拍，一小节 3 秒）：
  // 前奏 2 小节（0～6 秒，S13 村长走来）→ A 段前 6 小节长笛唱主题（6～24 秒，S13～S15）→ A 段后 2 小节只剩钢琴和长笛、很轻（24～30 秒，S16 第一晚）
  // → 高潮 2 小节弦乐唱 B 段的顶点、长笛高八度、大太鼓（30～36 秒，S17 清晨全景、标题淡入）→ 落在 D 上淡出（36 秒起）。
  op_title() {
    const S = new Song('op_title', { bpm: 80, space: 'hall', lufs: -19.5, tail: 3, fadeOut: 2.5 });
    S.part('pno', 'piano', { pan: -0.12, send: 0.28, vol: -4 })
      .part('fl', 'flute', { pan: 0.05, send: 0.32 })
      .part('sec', 'section', { send: 0.4, vol: -3, width: 0.8 })
      .part('str', 'strings', { send: 0.42, vol: -10 })
      .part('koto', 'koto', { pan: 0.32, send: 0.3, vol: -6 })
      .part('bass', 'bass', { send: 0.08, vol: -8 })
      .part('dr', 'perc', { send: 0.5, vol: -11 })
      .part('bell', 'perc', { pan: 0.4, send: 0.5, vol: -18 });
    const { A, mA, mB, arp, pv, kt } = TI;
    const top = bars(mB, 5, 7);
    S.sec('前奏', 2, (x) => x.chords('D | A7sus4 A7').arp('pno', arp, { ...pv, v: 0.36 }).pad('str', { lo: 50, hi: 69, v: 0.25 }).hit('bell', 'furin', 0, 0.45)
      .mel('koto', 'rw | rh a5e f#5e e5e d5e', { v: 0.6, chk: false }));
    S.sec('A', 6, (x) => x.chords(bars(A, 0, 6)).mel('fl', bars(mA, 0, 6)).arp('pno', arp, pv).pad('str', { lo: 50, hi: 69, v: 0.3 }).bass('bass', '1 - 5 -', { v: 0.45 }));
    S.sec('夜', 2, (x) => x.chords(bars(A, 6, 8)).mel('fl', bars(mA, 6, 8), { v: 0.7 }).arp('pno', arp, { ...pv, v: 0.3 }).pad('str', { lo: 50, hi: 67, v: 0.18 }));
    S.sec('高潮', 2, (x) => x.chords('G | A7sus4 A7').mel('sec', top).mel('fl', top, { tr: 12, v: 0.7 })
      .block('pno', 'x . . . x . . .', { lo: 55, hi: 74, v: 0.45, len: 2 }).bass('bass', '1 - 5 -', { v: 0.6 }).pad('str', { lo: 47, hi: 67, v: 0.42 })
      .arp('koto', '0 1 2 3 . . . .', kt).hit('dr', 'odaiko', 0, 0.7).hit('dr', 'odaiko', 4, 0.5).hit('dr', 'odaiko', 6, 0.6));
    S.sec('尾', 1, (x) => x.chords('D').mel('sec', 'f#5w', { v: 0.8 }).mel('fl', 'd6w', { v: 0.55 }).arp('pno', 'b 1 2 3 4 . . .', { ...pv, ring: 3 })
      .pad('str', { lo: 50, hi: 69, v: 0.35 }).bass('bass', '1 - - -', { v: 0.5 }).hit('dr', 'odaiko', 0, 0.55).hit('bell', 'furin', 1, 0.4));
    return S;
  },

  // 开场到流萤村以后在游戏里演（2026-11-12 开场改方向）：长短看玩家点对白快慢（约 20～40 秒），能循环的轻柔村子曲。
  // 标题曲的前奏加长笛主题前 8 小节，很轻（长笛 -4 dB、钢琴分解和弦、弦乐铺底、偶尔风铃）；24 秒一圈，结尾 A7sus4 回到开头的 D，接缝是自然的和声进行。
  op_village() {
    const S = new Song('op_village', { bpm: 80, loop: true, space: 'hall', lufs: -21.5 });
    S.part('pno', 'piano', { pan: -0.12, send: 0.28, vol: -4 })
      .part('fl', 'flute', { pan: 0.05, send: 0.34, vol: -4 })
      .part('str', 'strings', { send: 0.42, vol: -10 })
      .part('bell', 'perc', { pan: 0.4, send: 0.5, vol: -19 });
    const { A, mA, arp, pv } = TI;
    S.sec('主题', 8, (x) => x.chords(A).mel('fl', mA, { v: 0.8 }).arp('pno', arp, { ...pv, v: 0.34 }).pad('str', { lo: 50, hi: 69, v: 0.24 }).hit('bell', 'furin', 0, 0.4).hit('bell', 'furin', 16, 0.3));
    return S;
  },
  // 第一晚在屋里（上面那首的“收小”版）：不要长笛，只留钢琴分解和弦和弦乐，更轻更慢地铺着。
  op_village_night() {
    const S = new Song('op_village_night', { bpm: 72, loop: true, space: 'hall', lufs: -24 });
    S.part('pno', 'piano', { pan: -0.12, send: 0.34, vol: -3 })
      .part('str', 'strings', { send: 0.45, vol: -9 });
    const { A, arp, pv } = TI;
    S.sec('夜', 8, (x) => x.chords(A).arp('pno', arp, { ...pv, v: 0.3, ring: 1.4 }).pad('str', { lo: 50, hi: 67, v: 0.22 }));
    return S;
  },

  // 标题（全作主题）：D 大调，长笛→尺八→弦乐唱，钢琴分解和弦，远处大太鼓。循环。
  title() {
    const S = new Song('title', { bpm: 80, loop: true, space: 'hall' });
    S.part('pno', 'piano', { pan: -0.12, send: 0.28, vol: -4 })
      .part('fl', 'flute', { pan: 0.05, send: 0.32 })
      .part('sh', 'shaku', { pan: -0.05, send: 0.35, vol: -1 })
      .part('sec', 'section', { send: 0.4, vol: -3, width: 0.8 })
      .part('str', 'strings', { send: 0.42, vol: -10 })
      .part('koto', 'koto', { pan: 0.32, send: 0.3, vol: -6 })
      .part('bass', 'bass', { send: 0.08, vol: -8 })
      .part('dr', 'perc', { send: 0.5, vol: -11 })
      .part('bell', 'perc', { pan: 0.4, send: 0.5, vol: -18 });
    const { IN, A, A2, B, mA, mA2, mB, arp, pv, kt } = TI;
    S.sec('前奏', 4, (x) => x.chords(IN).arp('pno', arp, pv).pad('str', { lo: 50, hi: 69, v: 0.3 }).hit('bell', 'furin', 0, 0.5).hit('bell', 'furin', 9, 0.35)
      .mel('koto', 'rw | rh a5e f#5e e5e d5e | rw | rh. e5e a5e', { v: 0.6, chk: false }));
    S.sec('A', 8, (x) => x.chords(A).mel('fl', mA).arp('pno', arp, pv).pad('str', { lo: 50, hi: 69, v: 0.3 }));
    S.sec("A'", 8, (x) => x.chords(A2).mel('sh', mA2).arp('pno', arp, pv).pad('str', { lo: 50, hi: 69, v: 0.35 }).arp('koto', '0 1 2 3 . . . .', kt).bass('bass', '1 - 5 -', { v: 0.5 }));
    S.sec('B', 8, (x) => x.chords(B).mel('sec', mB).mel('fl', bars(mB, 4), { at: 16, tr: 12, v: 0.7 })
      .block('pno', 'x . . . x . . .', { lo: 55, hi: 74, v: 0.45, len: 2 }).bass('bass', '1 - 5 -', { v: 0.6 }).pad('str', { lo: 47, hi: 67, v: 0.42 })
      .hit('dr', 'odaiko', 0, 0.6).hit('dr', 'odaiko', 16, 0.7).hit('dr', 'odaiko', 24, 0.5).hit('dr', 'odaiko', 28, 0.65));
    S.sec("A''", 8, (x) => x.chords(A2).mel('fl', mA2).counter('sec', { lo: 62, hi: 74, rh: 'h h', v: 0.45 }).arp('pno', arp, pv)
      .arp('koto', '0 1 2 3 . . . .', kt).bass('bass', '1 - 5 -', { v: 0.55 }).pad('str', { lo: 50, hi: 69, v: 0.35 }));
    return S;
  },

  // 春天白天 A：走在田埂上。G 大调，旋律多用 ヨナ抜き（G A B D E），筝先唱、长笛接，尼龙吉他分解和弦。
  spring_a() {
    const S = new Song('spring_a', { bpm: 100, space: 'hall' });
    S.part('gtr', 'nylon', { pan: -0.3, send: 0.16, vol: -3 })
      .part('koto', 'koto', { pan: 0.22, send: 0.24 })
      .part('fl', 'flute', { pan: -0.08, send: 0.3, vol: -1 })
      .part('fl2', 'flute', { pan: 0.3, send: 0.35, vol: -9 })
      .part('bass', 'bass', { send: 0.06, vol: -8 })
      .part('glk', 'glock', { pan: 0.35, send: 0.4, vol: -12 })
      .part('str', 'strings', { send: 0.4, vol: -12 })
      .part('sh', 'perc', { pan: 0.45, send: 0.1, vol: -20 });
    const A = 'G | D/F# | Em | Bm | C | G/B | Am7 | D7', A2 = 'G | D/F# | Em | Bm | C | D | G | G';
    const pick = 'b 2 1 3 B 2 1 3', gv = { lo: 55, hi: 72, n: 3, v: 0.5 };
    S.sec('前奏', 2, (x) => x.chords('G | Cadd9/G').arp('gtr', pick, gv).mel('glk', 'd6h b5h | g5w', { chk: false }));
    S.sec('A', 8, (x) => x.chords(A).mel('koto', SA_A).arp('gtr', pick, gv).bass('bass', '1 - 5 -').mel('glk', 'b5h rh | rw | rw | rw | e6h rh | rw | rw | rw', { chk: false }));
    S.sec("A'", 8, (x) => x.chords(A2).mel('fl', SA_A2).arp('gtr', pick, gv).bass('bass', '1 - 5 -').arp('koto', '. 2 . 1 . 2 . 3', { lo: 67, hi: 84, n: 3, v: 0.32 }));
    S.sec('B', 8, (x) => x.chords('C | D | Bm | Em | Am7 | D | G/B C | D7sus4 D7').mel('fl', SA_B).mel('koto', SA_B, { tr: -12, v: 0.55, len: 0.9 })
      .arp('gtr', pick, gv).bass('bass', '1 - 5 -').pad('str', { lo: 55, hi: 72, v: 0.4 }).drum('sh', 'shaker', 'x o x o x o x o', { step: 0.5, v: 0.5 }));
    S.sec("A''", 8, (x) => x.chords(A2).mel('koto', bars(SA_A, 0, 4) + '|' + bars(SA_A2, 4))
      .counter('fl2', { lo: 74, hi: 86, rh: 'h h' }).arp('gtr', pick, gv).bass('bass', '1 - 5 -').pad('str', { lo: 55, hi: 72, v: 0.35 })
      .drum('sh', 'shaker', 'x o x o x o x o', { step: 0.5, v: 0.45, to: 28 }));
    S.sec('尾声', 2, (x) => x.chords('Cadd9 | G').arp('gtr', 'b 2 1 3 B 3 2 1', gv).gliss('koto', 0, 2, 'g6', 'd5', [7, 9, 11, 2, 4], { v: 0.4 })
      .note('koto', 4, 4, 'g4', 0.6).note('koto', 4, 4, 'd5', 0.5).note('glk', 4, 4, 'g6', 0.5).note('bass', 4, 4, 'g2', 0.6));
    S.rit(34, 36, 0.78);
    return S;
  },

  // 春天白天 B：樱花飘落、略带惆怅。F 大调三拍子，尺八唱，钢琴圆舞曲伴奏，弦乐、钢片琴；第 12 小节借降 B 小六和弦（昭和歌谣的味道）。
  spring_b() {
    const S = new Song('spring_b', { bpm: 84, meter: 3, space: 'hall' });
    S.part('pno', 'piano', { pan: -0.15, send: 0.3, vol: -4 })
      .part('sh', 'shaku', { pan: 0.05, send: 0.38 })
      .part('fl', 'flute', { pan: 0.1, send: 0.35, vol: -1 })
      .part('sec', 'section', { send: 0.42, vol: -3 })
      .part('str', 'strings', { send: 0.42, vol: -11 })
      .part('cel', 'celesta', { pan: 0.35, send: 0.4, vol: -9 })
      .part('harp', 'harp', { pan: -0.3, send: 0.35, vol: -6 });
    const A1 = 'F | Am | Bb | F | Dm | Gm7 | C7 | C7', A2 = 'F | Am | Bb | Bbm6 | F/C | Dm7 | Gm7:2 C7:1 | F';
    const m1 = 'a4h c5q | e5h d5q | d5q. c5e bb4q | c5h. | a4q d5q f5q | g5h f5q | e5q. d5e c5q | g4h.';
    const m2 = 'a4h c5q | e5h g5q | f5q. e5e d5q | db5h. | c5h a4q | d5q. e5e f5q | g5h e5q | f5h.';
    const mB = 'f5q. e5e d5q | d5h bb4q | c5q. a4e c5q | g5h. | a5q. g5e f5q | f5h d5q | g5q. f5e d5q | e5h c5q';
    const waltz = (x, v = 0.42) => x.bass('pno', '1 . .', { lo: 36, v: v + 0.08 }).block('pno', '. x x', { step: 1, lo: 57, hi: 72, n: 3, v, len: 0.8 });
    S.sec('前奏', 4, (x) => { x.chords('F | Bb | F/C | C7'); waltz(x, 0.38); x.mel('cel', 'c6q a5q f5q | d6h. | c6q a5q f5q | e5h.', { chk: false }); });
    S.sec('A', 16, (x) => { x.chords(A1 + ' | ' + A2); waltz(x); x.mel('sh', m1 + ' | ' + m2).pad('str', { lo: 53, hi: 69, v: 0.3 }); });
    S.sec('B', 8, (x) => { x.chords('Dm | Bb | F | C | Dm | Bb | Gm7 | C7'); waltz(x, 0.45); x.mel('sec', mB).mel('fl', bars(mB, 4), { at: 12, tr: 12, v: 0.65 }).arp('cel', '. . 2', { step: 1, lo: 72, hi: 88, n: 3, v: 0.35 }); });
    S.sec("A'", 8, (x) => { x.chords(A2); waltz(x); x.mel('fl', m2).counter('sh', { lo: 62, hi: 74, rh: 'h.', v: 0.42 }).pad('str', { lo: 53, hi: 69, v: 0.32 }); });
    S.sec('尾声', 4, (x) => { x.chords('Bb | Bbm6 | F | F'); waltz(x, 0.35); x.gliss('harp', 6, 3, 'f4', 'f6', [5, 7, 9, 0, 2]).mel('cel', 'rh. | rh. | rh. | f6h.', { chk: false }); });
    S.rit(36, 40, 0.75);
    return S;
  },

  // 春天傍晚（2026-11-11 重写，原创；原来借了春天白天 A 的主题，主管定另写）：夕阳里落樱，安静，有点舍不得这一天。
  // 6/8（附点四分 64，按四分音符 96、每小节 3 拍写），降 A 大调；尼龙吉他弹旋律，大提琴第二段接过去，
  // 钢琴 6/8 分解和弦，弦乐铺底，钟琴偶尔几点像花瓣落下；没有鼓。歌单曲，不循环，尾声放慢。
  spring_eve() {
    const S = new Song('spring_eve', { bpm: 96, meter: 3, space: 'hall', lufs: -19.5, wet: 1.2 });
    S.part('lead', 'nylon', { pan: 0.1, send: 0.3 }).part('vc', 'cello', { pan: -0.15, send: 0.3, vol: -3 })
      .part('pno', 'piano', { pan: -0.2, send: 0.3, vol: -8 }).part('str', 'strings', { send: 0.45, vol: -14 })
      .part('glk', 'glock', { pan: 0.35, send: 0.45, vol: -16 }).part('bass', 'bass', { send: 0.1, vol: -13 });
    const acc = (x) => x.arp('pno', 'b 1 2 3 2 1', { step: 0.5, lo: 56, hi: 75, n: 3, v: 0.36 }).pad('str', { lo: 56, hi: 72, v: 0.24 })
      .bass('bass', '1 - -', { step: 1, len: 1, v: 0.45 });
    const petals = (x) => x.sparkle('glk', [8, 0, 3, 5, 10], { n: 3, lo: 80, hi: 92, v: 0.25 });
    const mA = 'eb5q. c5e db5e eb5e | f5q. ab5q. | ab5q g5e f5q c5e | eb5q. rq. | db5e f5e ab5e db6q c6e | c6q. ab5q. | bb5q ab5e f5q db5e | eb5q. rq.';
    const mA2 = 'eb5q. c5e db5e eb5e | f5q. db6q. | c6q bb5e ab5q f5e | g5q. eb5q. | f5e g5e ab5e c6q bb5e | ab5q. f5q. | g5q ab5e bb5q. | ab5q. rq.';
    const mB = 'c4q. ab3q. | db4q eb4e f4q. | eb4q. c4q. | bb3q. g3q. | ab3e c4e f4e ab4q g4e | f4q. db4q. | bb3q c4e db4q. | eb4q. rq.';
    S.sec('前奏', 2, (x) => petals(acc(x.chords('Ab | Db'))));
    S.sec('A', 8, (x) => acc(x.chords('Ab | Db | Fm | Eb | Db | Ab/C | Bbm7 | Eb7')).mel('lead', mA));
    S.sec("A'", 8, (x) => petals(acc(x.chords('Ab | Db | Bbm7 | Eb | Fm | Db | Eb7 | Ab'))).mel('lead', mA2));
    S.sec('B', 8, (x) => x.chords('Fm | Db | Ab | Eb | Fm | Db | Bbm7 | Eb7').arp('lead', 'b 1 2 3 2 1', { step: 0.5, lo: 55, hi: 74, n: 3, v: 0.32 })
      .pad('str', { lo: 56, hi: 72, v: 0.28 }).mel('vc', mB));
    S.sec("A''", 8, (x) => petals(acc(x.chords('Ab | Db | Bbm7 | Eb | Fm | Db | Eb7 | Ab'))).mel('lead', mA2).mel('glk', mA2, { tr: 12, v: 0.3 }));
    S.sec('尾声', 2, (x) => acc(x.chords('Dbmaj7 | Ab')).mel('lead', 'c6q. eb6q. | ab5q. rq.'));
    S.rit(34, 36, 0.7);
    return S;
  },

  // 夏天白天 A：晴朗、无忧无虑。A 大调，轻摇摆，复音口琴唱，钢弦吉他扫弦、木琴、马林巴、刷子鼓。
  summer_a() {
    const S = new Song('summer_a', { bpm: 112, swing: 0.55, space: 'plate' });
    S.part('hm', 'harmonica', { pan: 0.05, send: 0.22 })
      .part('gtr', 'steel', { pan: -0.35, send: 0.15, vol: -7 })
      .part('xy', 'xylo', { pan: 0.35, send: 0.25, vol: -4 })
      .part('mar', 'marimba', { pan: 0.25, send: 0.25, vol: -3 })
      .part('bass', 'bass', { send: 0.05, vol: -11 })
      .part('kk', 'perc', { send: 0.05, vol: -16 })
      .part('br', 'perc', { pan: -0.15, send: 0.15, vol: -14 })
      .part('sk', 'perc', { pan: 0.4, send: 0.1, vol: -19 });
    const A = 'A | C#m | D | A | Bm7 | E7 | A | E7', A2 = 'A | C#m | D | A | Bm7 | E7 | A | A';
    const h = 'e5q c#5e e5e a5q f#5q | e5h. c#5q | f#5q. e5e d5q f#5q | e5w';
    const mA = h + ' | d5q. c#5e b4q d5q | e5q. f#5e g#5q b5q | a5h. e5q | b4h. rq';
    const mA2 = h + ' | d5q. e5e f#5q d5q | b4q. c#5e d5q b4q | c#5q. b4e a4h | rw';
    const mB = 'a5q f#5q d5q f#5q | g#5h e5h | e5q. c#5e g#4q c#5q | a4h. rq | d5q f#5q a5q f#5q | g#5q. f#5e e5q d5q | c#5q e5q a5q c#6q | b5h g#5h';
    const fill = 'rw | rw | rw | rw | rw | rw | rw | e5e f#5e a5e c#6e e6q rq';
    const groove = (x, to) => x.strum('gtr', 'D . D U . U D U', { lo: 52, hi: 69, n: 4, v: 0.5 }).bass('bass', '1 . 5 a', { v: 0.7 })
      .drum('kk', 'kick', 'x . x .', { step: 1, v: 0.6, to }).drum('br', 'brush', '. x . x', { step: 1, v: 0.6, to }).drum('sk', 'shaker', 'x o', { step: 0.5, v: 0.5, to });
    S.sec('前奏', 4, (x) => groove(x.chords('A | D | A | E7')).mel('xy', 'e5e f#5e a5e c#6e e6q c#6q | d6q. c#6e a5h | e5e f#5e a5e c#6e e6q c#6q | b5h. rq', { chk: false }));
    S.sec('A', 8, (x) => groove(x.chords(A)).mel('hm', mA));
    S.sec("A'", 8, (x) => groove(x.chords(A2)).mel('hm', mA2).mel('xy', fill, { chk: false }));
    S.sec('B', 8, (x) => groove(x.chords('D | E | C#m | F#m | Bm7 | E7 | A | E7')).mel('mar', mB).counter('hm', { lo: 61, hi: 73, rh: 'h h', v: 0.45 }));
    S.sec("A''", 8, (x) => groove(x.chords(A2)).mel('hm', mA2).counter('mar', { lo: 73, hi: 85, rh: 'q. e h', v: 0.38 }).mel('xy', fill, { chk: false }));
    S.sec('尾声', 2, (x) => x.chords('D | A').strum('gtr', 'D . D U . U D .', { lo: 52, hi: 69, n: 4, v: 0.5 }).bass('bass', '1 - - -')
      .note('hm', 4, 3, 'e5', 0.6).note('xy', 4, 1, 'a5', 0.6).note('xy', 4, 1, 'e6', 0.5).hit('kk', 'kick', 4, 0.6).hit('br', 'brush', 4, 0.6));
    S.rit(38, 40, 0.85);
    return S;
  },

  // 夏天白天 B：午后屋檐下打盹。降 E 大调大七和弦，颤音琴唱，尼龙吉他、长笛，偶尔风铃。
  summer_b() {
    const S = new Song('summer_b', { bpm: 84, space: 'hall', lufs: -20 });
    S.part('vib', 'vibes', { pan: 0.12, send: 0.32 })
      .part('fl', 'flute', { pan: -0.1, send: 0.35, vol: -2 })
      .part('gtr', 'nylon', { pan: -0.3, send: 0.2, vol: -4 })
      .part('vibc', 'vibes', { pan: 0.3, send: 0.35, vol: -12 })
      .part('bass', 'bass', { send: 0.06, vol: -8 })
      .part('str', 'strings', { send: 0.42, vol: -14 })
      .part('fu', 'perc', { pan: 0.45, send: 0.5, vol: -19 })
      .part('sk', 'perc', { pan: -0.4, send: 0.15, vol: -22 });
    const A = 'Ebmaj7 | Cm7 | Abmaj7 | Bb7sus4 Bb7 | Ebmaj7 | Gm7 | Fm7 | Bb7';
    const mA = 'g5q. bb5e d6h | c6q bb5q g5h | ab5q. c6e eb6q c6q | bb5h ab5h | g5q. f5e eb5q bb4q | d5h f5h | ab5q. g5e f5q c5q | d5h. rq';
    const B = 'Abmaj7 | Gm7 | Fm7 | Bb7 | Abmaj7 | Gm7 C7 | Fm7 | Bb7sus4 Bb7';
    const mB = 'c6q. bb5e ab5q eb5q | f5q. g5e bb5h | ab5q. g5e f5q eb5q | d5w | eb5q ab5q c6q eb6q | d6h c6q bb5q | ab5h. f5q | eb5h d5h';
    const gtr = (x) => x.arp('gtr', 'b . 1 2 B . 2 1', { lo: 55, hi: 72, n: 3, v: 0.45 }).bass('bass', '1 - 5 -', { v: 0.55 });
    S.sec('前奏', 2, (x) => gtr(x.chords('Abmaj7 | Bb7sus4')).hit('fu', 'furin', 0, 0.6).hit('fu', 'furin', 5.5, 0.4));
    S.sec('A', 8, (x) => gtr(x.chords(A)).mel('vib', mA).pad('str', { lo: 55, hi: 72, v: 0.28 }).hit('fu', 'furin', 14, 0.4).hit('fu', 'furin', 27, 0.35));
    S.sec('B', 8, (x) => gtr(x.chords(B)).mel('fl', mB).block('vibc', 'x . . . . . . .', { lo: 60, hi: 76, v: 0.35, len: 3 }).drum('sk', 'shaker', 'x o o o', { step: 0.5, v: 0.4 }));
    S.sec("A'", 8, (x) => gtr(x.chords(A)).mel('vib', mA).counter('fl', { lo: 70, hi: 82, rh: 'h h', v: 0.4 }).pad('str', { lo: 55, hi: 72, v: 0.3 }).hit('fu', 'furin', 18, 0.4));
    S.sec('尾声', 2, (x) => x.chords('Abmaj7 | Ebmaj7').arp('gtr', 'b 1 2 3 4 3 2 1', { lo: 55, hi: 72, n: 3, v: 0.4 }).bass('bass', '1 - - -', { v: 0.5 })
      .note('vib', 4, 4, 'g5', 0.5).note('vib', 4, 4, 'bb5', 0.4).note('vib', 4, 4, 'd6', 0.35).hit('fu', 'furin', 4, 0.5));
    S.rit(26, 28, 0.8);
    return S;
  },

  // 夏天傍晚：晚霞、暮蝉。A 小调，尺八唱，筝、弦乐、大提琴的长音。
  summer_eve() {
    const S = new Song('summer_eve', { bpm: 72, space: 'hall', lufs: -20 });
    S.part('sh', 'shaku', { pan: -0.05, send: 0.4 })
      .part('koto', 'koto', { pan: 0.25, send: 0.32, vol: -2 })
      .part('kotoA', 'koto', { pan: -0.28, send: 0.3, vol: -8 })
      .part('str', 'strings', { send: 0.45, vol: -11 })
      .part('vc', 'cello', { pan: -0.15, send: 0.35, vol: -7 })
      .part('rin', 'perc', { send: 0.6, vol: -18 });
    const A = 'Am | Fmaj7 | G | Em7 | Am | Dm7 | Esus4 | E';
    const mA = 'e5h. c5e d5e | e5q. d5e c5h | d5q. b4e g4q b4q | b4h. rq | a4q. c5e e5q a5q | f5q. e5e d5q c5q | a4h b4h | g#4h. rq';
    const B = 'F | G | Em | Am | Dm7 | G | Cmaj7 Fmaj7 | Bm7b5 E7';
    const mB = 'c5q. a4e c5q f5q | d5h. b4q | e5q. g5e b5q g5q | a5h. rq | f5q. e5e d5q a4q | b4h d5h | e5q. g5e e5q c5q | d5h b4h';
    const ka = { lo: 57, hi: 76, n: 3, v: 0.36 };
    S.sec('A', 8, (x) => x.chords(A).mel('sh', mA).arp('kotoA', '0 . 1 . 2 . 1 .', ka).pad('str', { lo: 52, hi: 69, v: 0.3 }).bass('vc', '1 - - -', { lo: 36, v: 0.5 }).hit('rin', 'rin', 0, 0.5));
    S.sec('B', 8, (x) => x.chords(B).mel('koto', mB).pad('str', { lo: 52, hi: 69, v: 0.34 }).counter('sh', { lo: 62, hi: 74, rh: 'w', v: 0.35 }).bass('vc', '1 - - -', { lo: 36, v: 0.5 }));
    S.sec("A'", 8, (x) => x.chords(A).mel('sh', mA).counter('koto', { lo: 69, hi: 81, rh: 'q q q q', v: 0.32 }).arp('kotoA', '0 . 1 . 2 . 1 .', ka).pad('str', { lo: 52, hi: 69, v: 0.3 }).bass('vc', '1 - - -', { lo: 36, v: 0.5 }));
    S.sec('尾声', 2, (x) => x.chords('Fmaj7 | Am').gliss('koto', 0, 3, 'a6', 'a4', [9, 11, 0, 4, 5]).note('kotoA', 4, 4, 'a3', 0.5).note('kotoA', 4.1, 4, 'e4', 0.45)
      .note('koto', 4.2, 4, 'a4', 0.5).note('vc', 0, 8, 'a2', 0.45).pad('str', { lo: 52, hi: 69, v: 0.3 }).hit('rin', 'rin', 4, 0.6));
    S.rit(24, 26, 0.8);
    return S;
  },

  // 秋天白天 A：丰收、乡土。D 多利亚，三味线唱，手风琴的反拍和弦，梆子。
  autumn_a() {
    const S = new Song('autumn_a', { bpm: 96, space: 'hall' });
    S.part('sam', 'shamisen', { pan: 0.12, send: 0.2 })
      .part('acc', 'accordion', { pan: -0.15, send: 0.25, vol: -1 })
      .part('accC', 'accChord', { pan: -0.3, send: 0.2, vol: -6 })
      .part('bass', 'bass', { send: 0.05, vol: -14 })
      .part('wb', 'perc', { pan: 0.3, send: 0.15, vol: -14 })
      .part('wb2', 'perc', { pan: -0.3, send: 0.15, vol: -16 })
      .part('hy', 'perc', { pan: 0.1, send: 0.3, vol: -14 });
    const A = 'Dm | G | F | C | Dm | G | Am | Am', A2 = 'Dm | G | F | C | Bb | C | Dm | Dm';
    const h = 'd5e d5e f5e d5e a5q g5e f5e | g5q. b4e d5q g5q | a5e g5e f5e a5e c6q a5q | g5h. rq';
    const mA = h + ' | f5e e5e d5e f5e a5q d5q | b4q. d5e g5q b4q | c5e b4e a4e c5e e5q a4q | a4h. rq';
    const mA2 = h + ' | f5e g5e f5e d5e bb4q d5q | e5q. g5e c6q e5q | f5q. e5e d5q a4q | d5h. rq';
    const groove = (x) => x.bass('bass', '1 5 1 5', { v: 0.65 }).block('accC', '. x . x', { step: 1, lo: 55, hi: 69, n: 3, v: 0.45, len: 0.6 })
      .drum('wb', 'woodlo', 'x . . . x . . .', { step: 0.5, v: 0.6 }).drum('wb2', 'wood', '. . x . . . x .', { step: 0.5, v: 0.5 });
    S.sec('前奏', 2, (x) => groove(x.chords('Dm | G')).mel('sam', 'd5e a4e d5e f5e g5e f5e d5e a4e | b4e d5e g5e d5e b4e g4e a4e b4e', { chk: false }).hit('hy', 'hyoshi', 0, 0.7));
    S.sec('A', 8, (x) => groove(x.chords(A)).mel('sam', mA));
    S.sec("A'", 8, (x) => groove(x.chords(A2)).mel('sam', mA2).counter('acc', { lo: 62, hi: 74, rh: 'h h', v: 0.42 }));
    S.sec('B', 8, (x) => groove(x.chords(AU_B)).mel('acc', AU_MB).arp('sam', '0 . 1 . 2 . 1 .', { lo: 62, hi: 79, n: 3, v: 0.35 }).hit('hy', 'hyoshi', 0, 0.6));
    S.sec("A''", 8, (x) => groove(x.chords(A2)).mel('sam', mA2).mel('acc', mA2, { tr: -12, v: 0.5 }));
    S.sec('尾声', 2, (x) => x.chords('G | Dm').mel('sam', 'b4e d5e g5e b5e a5q g5q | d5h. rq', { chk: false }).note('accC', 4, 3, [62, 65, 69], 0.5).note('bass', 0, 2, 'g2', 0.6).note('bass', 4, 3, 'd2', 0.6)
      .hit('hy', 'hyoshi', 4, 0.8).hit('wb', 'woodlo', 4, 0.7));
    S.rit(34, 36, 0.8);
    return S;
  },

  // 秋天白天 B：落叶、温暖的伤感。A 小调 6/8（每小节两大拍），大提琴唱，钢琴分解和弦，筝。
  autumn_b() {
    const S = new Song('autumn_b', { bpm: 60, meter: 2, space: 'hall', lufs: -20 });
    S.part('pno', 'piano', { pan: -0.12, send: 0.32, vol: -3 })
      .part('vc', 'cello', { pan: 0.1, send: 0.38 })
      .part('koto', 'koto', { pan: 0.28, send: 0.3, vol: -2 })
      .part('str', 'strings', { send: 0.42, vol: -12 });
    const A1 = 'Am | Am/G | Fmaj7 | E7 | Am | Dm7 | G | Cmaj7', A2 = 'Fmaj7 | G | Em7 | Am | Dm7 | Bm7b5 | E7sus4 | E7';
    const m1 = 'e4q a4T b4t | c5h | a4q c5T e5t | d5q b4q | c5q a4q | f5T e5t d5q | d5T b4t g4q | g4h';
    const m2 = 'a4q c5T a4t | b4q d5q | g5T e5t b4q | c5h | d5T e5t f5q | f5T e5t d5q | a4h | g#4h';
    const mB = 'c5q a4T c5t | d5q b4q | e5T g5t e5q | a4h | f5q d5T f5t | g5q d5q | e5T d5t c5q | b4h';
    const acc = (x, v = 0.4) => x.arp('pno', 'b 1 2 3 2 1', { step: 1 / 3, lo: 57, hi: 72, n: 3, v, blo: 36 });
    S.sec('前奏', 2, (x) => acc(x.chords('Am | Am/G'), 0.36));
    S.sec('A', 16, (x) => acc(x.chords(A1 + ' | ' + A2)).mel('vc', m1 + ' | ' + m2).pad('str', { lo: 52, hi: 69, v: 0.26 }));
    S.sec('B', 8, (x) => acc(x.chords('F | G | Em | Am | Dm7 | G | C | E7')).mel('koto', mB).counter('vc', { lo: 50, hi: 62, rh: 'h', v: 0.45 }).pad('str', { lo: 52, hi: 69, v: 0.3 }));
    S.sec("A'", 8, (x) => acc(x.chords('Am | Am/G | Fmaj7 | E7 | Am | Dm7 | E7 | Am')).mel('vc', bars(m1, 0, 6) + ' | d5T b4t g#4q | a4h').counter('koto', { lo: 69, hi: 81, rh: 'q q', v: 0.3 }));
    S.sec('尾声', 2, (x) => acc(x.chords('Fmaj7 | Am'), 0.32).note('koto', 2, 2, 'a5', 0.45).note('koto', 2.33, 2, 'e5', 0.4).note('vc', 0, 4, 'a3', 0.4));
    S.rit(34, 36, 0.8);
    return S;
  },

  // 秋天傍晚：秋 A 的 B 段，小提琴独奏，竖琴、弦乐，第二遍长笛高八度。
  autumn_eve() {
    const S = new Song('autumn_eve', { bpm: 66, space: 'hall', lufs: -20 });
    S.part('vn', 'violin', { pan: 0.05, send: 0.4, vol: -1 })
      .part('harp', 'harp', { pan: -0.25, send: 0.35, vol: -3 })
      .part('fl', 'flute', { pan: 0.25, send: 0.4, vol: -5 })
      .part('str', 'strings', { send: 0.45, vol: -11 })
      .part('bass', 'bass', { send: 0.1, vol: -12 });
    const hp = { lo: 53, hi: 72, n: 3, v: 0.4, blo: 36 }, arp = 'b 1 2 3 2 1 2 3';
    const end = bars(AU_MB, 0, 6) + ' | g5q. f5e e5q c5q | f5w';
    S.sec('A', 8, (x) => x.chords(AU_B).mel('vn', AU_MB).arp('harp', arp, hp).pad('str', { lo: 53, hi: 70, v: 0.28 }).bass('bass', '1 - - -', { v: 0.45 }));
    S.sec("A'", 8, (x) => x.chords('F | C | Dm | Am | Bb | F | Gm7 C7 | F').mel('vn', end).mel('fl', end, { tr: 12, v: 0.5 }).arp('harp', arp, hp).pad('str', { lo: 53, hi: 70, v: 0.3 }).bass('bass', '1 - - -', { v: 0.45 }));
    S.sec('尾声', 2, (x) => x.chords('Bb | F').gliss('harp', 0, 3, 'f4', 'c6', [5, 7, 9, 0, 2]).pad('str', { lo: 53, hi: 70, v: 0.28 }).note('harp', 4, 4, 'f3', 0.5).note('harp', 4.1, 4, 'c4', 0.45).note('harp', 4.2, 4, 'a4', 0.45));
    S.rit(16, 18, 0.8);
    return S;
  },

  // 冬天白天 A：雪后清晨。C 大调（D/C 带利底亚色彩），钢片琴唱，钢琴、弦乐、八音盒。
  winter_a() {
    const S = new Song('winter_a', { bpm: 72, space: 'hall' });
    S.part('cel', 'celesta', { pan: 0.15, send: 0.38 })
      .part('pno', 'piano', { pan: -0.15, send: 0.3, vol: -5 })
      .part('sec', 'section', { send: 0.45, vol: -3 })
      .part('str', 'strings', { send: 0.45, vol: -11 })
      .part('mb', 'musicbox', { pan: 0.35, send: 0.45, vol: -10 })
      .part('glk', 'glock', { pan: -0.3, send: 0.5, vol: -16 })
      .part('bass', 'bass', { send: 0.08, vol: -12 });
    const A = 'Cmaj7 | D/C | Bm7 | Em7 | Am7 | D7 | Gmaj7 | G7sus4 G7';
    const mA = 'e5q g5q b5q. a5e | f#5h. d5q | d5q f#5q a5q. g5e | g5h. rq | c6q. b5e a5q e5q | f#5q. e5e d5q c5q | b4q d5q f#5q. g5e | g5h f5h';
    const B = 'Fmaj7 | Em7 | Dm7 | Cmaj7 | Fmaj7 | E7 | Am7 | D7 G7';
    const mB = 'a5q. g5e f5q e5q | g5h b4h | f5q. e5e d5q a5q | g5h. rq | c6q. a5e f5q a5q | g#5h b5h | c6q. b5e a5q e5q | f#5h f5h';
    const A3 = 'Cmaj7 | D/C | Bm7 | Em7 | Am7 | D7 | Dm7 G7 | Cmaj7';
    const mA3 = bars(mA, 0, 6) + ' | a5q. g5e f5q d5q | e5w';
    const pa = (x, v = 0.4) => x.arp('pno', 'b 1 2 3 . 3 2 1', { lo: 55, hi: 74, n: 3, v, blo: 36 });
    S.sec('前奏', 2, (x) => pa(x.chords('Cmaj7 | D/C'), 0.36).sparkle('mb', [0, 2, 4, 7, 9, 11], { lo: 79, hi: 91, n: 4, v: 0.35 }));
    S.sec('A', 8, (x) => pa(x.chords(A)).mel('cel', mA).pad('str', { lo: 52, hi: 71, v: 0.28 }).bass('bass', '1 - - -', { v: 0.4 }));
    S.sec('B', 8, (x) => x.chords(B).mel('sec', mB).block('pno', 'x . . . x . . .', { lo: 52, hi: 72, v: 0.4, len: 2 }).bass('bass', '1 - - -', { v: 0.45 }).pad('str', { lo: 50, hi: 69, v: 0.34 }).sparkle('mb', [0, 2, 4, 5, 7, 9], { lo: 79, hi: 91, n: 5, v: 0.3 }));
    S.sec("A'", 8, (x) => pa(x.chords(A3)).mel('cel', mA3).mel('glk', mA3, { v: 0.5 }).counter('sec', { lo: 60, hi: 72, rh: 'h h', v: 0.4 }).pad('str', { lo: 52, hi: 71, v: 0.3 }));
    S.sec('尾声', 2, (x) => pa(x.chords('Fmaj7 | Cmaj7'), 0.34).gliss('mb', 0, 4, 'c6', 'c7', [0, 2, 4, 7, 9]).note('cel', 4, 4, 'e5', 0.45).note('cel', 4, 4, 'b5', 0.4));
    S.rit(26, 28, 0.8);
    return S;
  },

  // 冬天白天 B：寒冷、寂静。E 的都节色彩，尺八、筝，笙的持续和音。
  winter_b() {
    const S = new Song('winter_b', { bpm: 60, space: 'temple', lufs: -21 });
    S.part('sh', 'shaku', { pan: -0.08, send: 0.45 })
      .part('koto', 'koto', { pan: 0.25, send: 0.38, vol: -2 })
      .part('sho', 'sho', { send: 0.5, vol: -7 })
      .part('rin', 'perc', { send: 0.6, vol: -16 });
    const A = 'Am/E | Fmaj7/E | Am/E | Em | Dm/F | Fmaj7 | Esus4 | E';
    const mA = 'e5h. f5q | e5q. c5e a4h | b4h. c5q | b4w | a4q. c5e d5h | f5h. e5q | a4h. b4q | e5w';
    const B = 'Fmaj7 | Em | Dm | Am | Fmaj7 | E | Am | Esus4 E';
    const mB = 'c5q. e5e f5q e5q | b4h e5h | f5q. e5e d5h | c5w | a5q. f5e e5q c5q | b4w | a4q. c5e e5h | a4h g#4h';
    const kt = { lo: 52, hi: 69, n: 3, v: 0.35 };
    S.sec('A', 8, (x) => x.chords(A).mel('sh', mA).pad('sho', { lo: 64, hi: 81, n: 4, v: 0.35 }).arp('koto', '0 - 1 - 2 - - -', kt).hit('rin', 'rin', 0, 0.6));
    S.sec('B', 8, (x) => x.chords(B).mel('koto', mB).counter('sh', { lo: 60, hi: 72, rh: 'w', v: 0.32 }).pad('sho', { lo: 64, hi: 81, n: 4, v: 0.3 }).hit('rin', 'rin', 0, 0.5));
    S.sec("A'", 8, (x) => x.chords('Am/E | Fmaj7/E | Am/E | Em | Dm/F | Fmaj7 | Esus4 E | Am').mel('sh', bars(mA, 0, 6) + ' | a4h g#4h | a4w')
      .pad('sho', { lo: 64, hi: 81, n: 4, v: 0.33 }).arp('koto', '0 - 1 - 2 - - -', kt).hit('rin', 'rin', 0, 0.5).hit('rin', 'rin', 28, 0.6));
    return S;
  },

  // 冬天傍晚：炉边的暮色。降 B 大调，学校的脚踏风琴弹众赞歌式和声，铁琴唱，钢片琴接。
  winter_eve() {
    const S = new Song('winter_eve', { bpm: 66, space: 'room', lufs: -20, wet: 1.5 });
    S.part('org', 'organ', { send: 0.3, vol: -4 })
      .part('glk', 'glock', { pan: 0.25, send: 0.4, vol: -5 })
      .part('cel', 'celesta', { pan: -0.2, send: 0.4, vol: -3 })
      .part('bass', 'bass', { send: 0.1, vol: -12 });
    const A = 'Bb | F/A | Gm | Eb | Bb/F | Eb | F7sus4 F7 | F7';
    const mA = 'd5q. c5e bb4q f5q | f5h. c5q | d5q. eb5e d5q bb4q | g5h. rq | f5q. eb5e d5q f5q | eb5q. f5e g5q bb5q | bb5h a5h | c5w';
    const B = 'Gm | Dm | Eb | Bb | Cm7 | F7 | Bb | Bb';
    const mB = 'bb4q. c5e d5q g5q | f5h. a4q | g5q. f5e eb5q bb4q | d5h. rq | eb5q. d5e c5q g5q | a5q. g5e f5q eb5q | d5w | bb4w';
    const org = { lo: 53, hi: 70, n: 4, v: 0.4, bass: true, blo: 34 };
    S.sec('A', 8, (x) => x.chords(A).pad('org', org).mel('glk', mA, { tr: 12 }));
    S.sec('B', 8, (x) => x.chords(B).pad('org', org).mel('cel', mB, { tr: 12 }).bass('bass', '1 - - -', { v: 0.4 }));
    S.sec('尾声', 2, (x) => x.chords('Eb | Bb').pad('org', { ...org, v: 0.35 }).gliss('glk', 0, 3, 'bb5', 'bb6', [10, 0, 2, 5, 7]).note('cel', 4, 4, 'd6', 0.4).note('cel', 4, 4, 'bb5', 0.35));
    S.rit(16, 18, 0.8);
    return S;
  },

  // 春夏夜里：萤火虫、温暖的夜。降 E 大调，陶笛唱，竖琴、颤音琴，钢片琴零星的高音像萤火。
  night_warm() {
    const S = new Song('night_warm', { bpm: 64, space: 'hall', lufs: -22 });
    S.part('oc', 'ocarina', { pan: 0.05, send: 0.45 })
      .part('harp', 'harp', { pan: -0.25, send: 0.4, vol: -4 })
      .part('vib', 'vibes', { pan: 0.3, send: 0.45, vol: -11, opt: { trem: 0.35 } })
      .part('vibm', 'vibes', { pan: 0.15, send: 0.42, vol: -2, opt: { trem: 0.2 } })
      .part('cel', 'celesta', { pan: 0.4, send: 0.6, vol: -16 })
      .part('str', 'strings', { send: 0.5, vol: -15 });
    const A = 'Ebmaj7 | Abmaj7/Eb | Ebmaj7 | Abmaj7/Eb | Cm7 | Fm7 | Abmaj7 | Bb7sus4';
    const mA = 'g5h. bb5q | c6h. ab5q | g5q. f5e eb5h | c5w | eb5h. g5q | ab5q. g5e f5h | eb5h c5h | eb5w';
    const B = 'Cm7 | Abmaj7 | Bb | Gm7 | Cm7 | Fm7 | Abmaj7 Bb7 | Ebmaj7';
    const mB = 'g5q bb5q c6h | c6q. bb5e ab5h | f5h d5h | bb4w | eb5q. f5e g5q bb5q | c6h ab5h | g5h f5h | eb5w';
    const hp = { lo: 55, hi: 75, n: 4, v: 0.34, blo: 39 }, pen = [3, 5, 7, 10, 0];
    S.sec('A', 8, (x) => x.chords(A).mel('oc', mA).arp('harp', 'b 1 2 3 4 3 2 1', hp).block('vib', 'x . . . . . . .', { lo: 60, hi: 76, v: 0.3, len: 3 }).pad('str', { lo: 51, hi: 70, v: 0.26 }).sparkle('cel', pen, { n: 6 }));
    S.sec('B', 8, (x) => x.chords(B).mel('vibm', mB).arp('harp', 'b 1 2 3 4 3 2 1', hp).counter('oc', { lo: 63, hi: 75, rh: 'w', v: 0.35 }).sparkle('cel', pen, { n: 5 }));
    S.sec("A'", 8, (x) => x.chords(A.replace('Bb7sus4', 'Ebmaj7')).mel('oc', mA).arp('harp', 'b 1 2 3 4 3 2 1', hp).block('vib', 'x . . . . . . .', { lo: 60, hi: 76, v: 0.3, len: 3 }).pad('str', { lo: 51, hi: 70, v: 0.26 }).sparkle('cel', pen, { n: 7 }));
    S.rit(22, 24, 0.8);
    return S;
  },

  // 秋冬夜里：清冷的夜空。升 F 小调，钢琴独奏（踩着踏板），弦乐长音，B 段大提琴。
  night_cool() {
    const S = new Song('night_cool', { bpm: 60, space: 'hall', lufs: -22 });
    S.part('pno', 'piano', { pan: 0.05, send: 0.4, opt: { pedal: true } })
      .part('pnoL', 'piano', { pan: -0.1, send: 0.4, vol: -6, opt: { pedal: true } })
      .part('str', 'strings', { send: 0.5, vol: -14 })
      .part('vc', 'cello', { pan: 0.15, send: 0.45, vol: -9 });
    const A = 'F#m | Dmaj7 | Bm7 | C#7sus4 C#7 | F#m | Dmaj7 | Bm7 E7 | Amaj7';
    const mA = 'c#5h. a4q | f#5h. e5q | d5q. c#5e b4h | f#4h e#4h | a4q. c#5e f#5h | a5h. f#5q | d5q. c#5e d5h | c#5w';
    const B = 'Dmaj7 | C#m7 | Bm7 | Amaj7 | Dmaj7 | C#7 | F#m | C#7sus4 C#7';
    const mB = 'a5q. f#5e c#6h | b5h g#5h | f#5q. d5e a5h | e5w | f#5q a5q c#6q. b5e | b5h e#5h | c#6q. a5e f#5h | f#5h e#5h';
    const lh = (x) => x.arp('pnoL', 'b - 1 - 2 - 1 -', { lo: 54, hi: 69, n: 3, v: 0.32, blo: 30 });
    S.sec('A', 8, (x) => lh(x.chords(A)).mel('pno', mA, { v: 0.85 }).pad('str', { lo: 54, hi: 69, v: 0.24 }));
    S.sec('B', 8, (x) => lh(x.chords(B)).mel('pno', mB, { v: 0.85 }).counter('vc', { lo: 45, hi: 57, rh: 'w', v: 0.4 }).pad('str', { lo: 54, hi: 69, v: 0.28 }));
    S.sec("A'", 8, (x) => lh(x.chords(A)).mel('pno', mA, { tr: 12, v: 0.75 }).pad('str', { lo: 54, hi: 69, v: 0.26 }));
    S.rit(22, 24, 0.8);
    return S;
  },

  // 下雨 A：安静、温柔。F 大调，钢琴，弦乐。
  rain_a() {
    const S = new Song('rain_a', { bpm: 76, space: 'hall', lufs: -21 });
    S.part('pno', 'piano', { pan: 0.05, send: 0.32 })
      .part('pnoL', 'piano', { pan: -0.12, send: 0.32, vol: -6, opt: { pedal: true } })
      .part('str', 'strings', { send: 0.45, vol: -13 })
      .part('sec', 'section', { send: 0.45, vol: -8 });
    const A = 'F | C/E | Dm7 | Bbmaj7 | F/A | Gm7 | C7sus4 | C7';
    const mA = 'a5q. g5e f5q c5q | e5h. g5q | f5q. e5e d5q a4q | d5w | c5q. d5e f5q a5q | bb5q. a5e g5q f5q | f5h. g5q | e5w';
    const B = 'Dm | Am | Bbmaj7 | F | Gm7 | Am7 | Bbmaj7 | C7sus4 C7';
    const mB = 'd6q. c6e a5q f5q | e5h. c5q | d5q. f5e a5q c6q | c6h a5h | bb5q. a5e g5q d5q | c5h e5h | f5q. e5e d5q f5q | f5h e5h';
    const lh = (x) => x.arp('pnoL', 'b . 2 . 1 . 2 .', { lo: 53, hi: 69, n: 3, v: 0.36, blo: 36 });
    S.sec('A', 8, (x) => lh(x.chords(A)).mel('pno', mA).pad('str', { lo: 53, hi: 70, v: 0.26 }));
    S.sec('B', 8, (x) => lh(x.chords(B)).mel('pno', mB).counter('sec', { lo: 57, hi: 69, rh: 'w', v: 0.38 }));
    S.sec("A'", 8, (x) => lh(x.chords('F | C/E | Dm7 | Bbmaj7 | F/A | Gm7 | C7 | F')).mel('pno', bars(mA, 0, 6) + ' | g5q. f5e e5q c5q | f5w').counter('sec', { lo: 57, hi: 69, rh: 'h h', v: 0.34 }).pad('str', { lo: 53, hi: 70, v: 0.26 }));
    S.sec('尾声', 2, (x) => lh(x.chords('Bbmaj7 | F')).note('pno', 4, 4, 'a5', 0.45).note('pno', 4, 4, 'f5', 0.4).note('pno', 4, 4, 'c6', 0.35));
    S.rit(24, 26, 0.78);
    return S;
  },

  // 下雨 B：沉思。D 小调带弗里几亚（降 E）色彩，筝唱，尺八接，大提琴长音。
  rain_b() {
    const S = new Song('rain_b', { bpm: 70, space: 'temple', lufs: -21 });
    S.part('koto', 'koto', { pan: 0.18, send: 0.35 })
      .part('kotoL', 'koto', { pan: -0.25, send: 0.32, vol: -8 })
      .part('sh', 'shaku', { pan: -0.05, send: 0.42, vol: -1 })
      .part('str', 'strings', { send: 0.48, vol: -14 })
      .part('vc', 'cello', { pan: -0.15, send: 0.4, vol: -10 });
    const A = 'Dm | Ebmaj7 | Dm | Gm7 | Bbmaj7 | Ebmaj7 | Gm | Asus4 A';
    const mA = 'a4q. d5e a5h | g5q. eb5e d5h | d5q. eb5e d5q a4q | bb4w | d5q. f5e a5q bb5q | g5h. eb5q | d5q. bb4e g4h | d5h c#5h';
    const B = 'Gm | Dm | Ebmaj7 | Bb | Gm7 | Asus4 | Bbmaj7 | A7';
    const mB = 'g5h. bb5q | a5h. f5q | g5q. eb5e bb4h | d5w | f5q. g5e bb5h | a5h. d5q | d5h. f5q | e5h c#5h';
    const kl = { lo: 55, hi: 69, n: 3, v: 0.34, blo: 38 };
    S.sec('A', 8, (x) => x.chords(A).mel('koto', mA).arp('kotoL', 'b . 1 . 2 . 1 .', kl).pad('str', { lo: 50, hi: 67, v: 0.26 }).bass('vc', '1 - - -', { lo: 38, v: 0.45 }));
    S.sec('B', 8, (x) => x.chords(B).mel('sh', mB).counter('koto', { lo: 67, hi: 79, rh: 'h h', v: 0.32 }).pad('str', { lo: 50, hi: 67, v: 0.28 }).bass('vc', '1 - - -', { lo: 38, v: 0.45 }));
    S.sec("A'", 8, (x) => x.chords('Dm | Ebmaj7 | Dm | Gm7 | Bbmaj7 | Ebmaj7 | Gm A7 | Dm').mel('koto', bars(mA, 0, 6) + ' | d5h c#5h | d5w').counter('sh', { lo: 62, hi: 74, rh: 'w', v: 0.3 })
      .arp('kotoL', 'b . 1 . 2 . 1 .', kl).bass('vc', '1 - - -', { lo: 38, v: 0.45 }));
    S.rit(22, 24, 0.8);
    return S;
  },

  // 下雪：静谧、闪烁。E 大调，钢片琴唱，竖琴、弦乐，铁琴在第二遍跟着。
  snow() {
    const S = new Song('snow', { bpm: 66, space: 'hall', lufs: -21 });
    S.part('cel', 'celesta', { pan: 0.1, send: 0.42 })
      .part('glk', 'glock', { pan: 0.3, send: 0.5, vol: -13 })
      .part('harp', 'harp', { pan: -0.25, send: 0.4, vol: -6 })
      .part('str', 'strings', { send: 0.5, vol: -11 })
      .part('sec', 'section', { send: 0.5, vol: -6 })
      .part('bell', 'perc', { pan: -0.35, send: 0.6, vol: -22 });
    const A = 'Emaj7 | C#m7 | Amaj7 | B | G#m7 | C#m7 | F#m7 | B7sus4 B7';
    const mA = 'g#5q. b5e d#6h | e6q. c#6e b5h | c#6q. b5e a5q e5q | f#5w | b5q. a#5e g#5q d#5q | e5h. g#5q | a5q. g#5e f#5q c#5q | e5h d#5h';
    const B = 'Amaj7 | B | G#m7 | C#m7 | F#m7 | B7 | Emaj7 | F#m7 B7';
    const mB = 'e5q a5q c#6q e6q | d#6h. b5q | b5q. g#5e d#5h | e5w | a5q. b5e c#6q a5q | a5h f#5h | g#5h. b5q | a5h. b5q';
    const mA3 = bars(mA, 0, 6) + ' | a5q. g#5e f#5q a5q | g#5w';
    const hp = { lo: 56, hi: 75, n: 4, v: 0.33, blo: 40 }, arp = 'b 1 2 3 4 3 2 1';
    S.sec('A', 8, (x) => x.chords(A).mel('cel', mA).arp('harp', arp, hp).pad('str', { lo: 52, hi: 71, v: 0.26 }).hit('bell', 'tri', 0, 0.5));
    S.sec('B', 8, (x) => x.chords(B).mel('sec', mB).arp('cel', '. 2 . 3', { step: 1, lo: 68, hi: 86, n: 4, v: 0.3 }).arp('harp', arp, hp).hit('bell', 'tri', 0, 0.4));
    S.sec("A'", 8, (x) => x.chords('Emaj7 | C#m7 | Amaj7 | B | G#m7 | C#m7 | F#m7 B7 | Emaj7').mel('cel', mA3).mel('glk', mA3, { v: 0.5 }).counter('sec', { lo: 59, hi: 71, rh: 'h h', v: 0.36 }).arp('harp', arp, hp).pad('str', { lo: 52, hi: 71, v: 0.26 }));
    S.sec('尾声', 2, (x) => x.chords('Amaj7 | Emaj7').arp('harp', arp, hp).gliss('cel', 0, 3, 'e6', 'e7', [4, 6, 8, 11, 1]).note('cel', 4, 4, 'b5', 0.4).note('cel', 4, 4, 'g#5', 0.38).hit('bell', 'tri', 4, 0.45));
    S.rit(24, 26, 0.8);
    return S;
  },
};

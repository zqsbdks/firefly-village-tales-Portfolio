// 各地点的曲子（2026-11-09，原创）：村子、海边、森林、湖、神社、温泉、神秘、矿洞、矿洞深处、试炼之窟、家里、店里。
import { Song } from './music.mjs';

const bars = (m, a, b) => m.split('|').slice(a, b).join('|');

export const MUSIC = {
  // 村子（商店街、樱坂、风铃巷白天）：昭和商店街的热闹亲切。降 B 大调两拍子，手风琴唱，吉他闷音反拍，铁琴点缀，B 段单簧管。循环。
  village() {
    const S = new Song('village', { bpm: 104, loop: true, space: 'hall' });
    S.part('acc', 'accordion', { pan: 0.08, send: 0.2 })
      .part('cl', 'clarinet', { pan: -0.1, send: 0.25, vol: -1 })
      .part('gtr', 'steel', { pan: -0.35, send: 0.12, vol: -9, damp: true })
      .part('glk', 'glock', { pan: 0.35, send: 0.35, vol: -13 })
      .part('bass', 'bass', { send: 0.05, vol: -10 })
      .part('br', 'perc', { pan: -0.2, send: 0.12, vol: -15 })
      .part('wb', 'perc', { pan: 0.35, send: 0.15, vol: -18 });
    const A = 'Bb | Gm | Cm7 | F7 | Bb | Gm | Cm7 F7 | Bb';
    const h = 'f5q. d5e f5q g5q | bb5h g5q f5q | g5q. f5e eb5q c5q | f5h. rq';
    const mA = h + ' | d5q. c5e bb4q d5q | g5q. f5e d5q bb4q | c5q. d5e eb5q a4q | bb4h. rq';
    const mA2 = h + ' | d6q. c6e bb5q f5q | g5q. a5e bb5q d6q | c6q. bb5e a5q f5q | bb5h. rq';
    const mB = 'g5q. f5e eb5q bb4q | d5h f5h | eb5q. d5e c5q g5q | a5h. f5q | bb5q. g5e eb5q g5q | f5q. d5e bb4h | c5q. d5e eb5q g5q | f5h a5h';
    const two = (x) => x.bass('bass', '1 . 5 .', { v: 0.7 }).block('gtr', '. x . x', { step: 1, lo: 55, hi: 70, n: 4, v: 0.5, len: 0.25 })
      .drum('br', 'brush', '. x . x', { step: 1, v: 0.55 }).drum('wb', 'wood', 'x . . x . . x .', { step: 0.5, v: 0.4 });
    S.sec('A', 8, (x) => two(x.chords(A)).mel('acc', mA).mel('glk', 'f6h rh | rw | rw | rw | d6h rh | rw | rw | rw', { chk: false }));
    S.sec("A'", 8, (x) => two(x.chords(A)).mel('acc', mA2).counter('cl', { lo: 58, hi: 70, rh: 'h h', v: 0.4 }));
    S.sec('B', 8, (x) => two(x.chords('Eb | Bb | Cm7 | F7 | Eb | Bb/D | Cm7 | F7')).mel('cl', mB).arp('acc', '. 0 . 1 . 2 . 1', { lo: 58, hi: 72, n: 3, v: 0.3 }));
    S.sec("A''", 8, (x) => two(x.chords(A)).mel('acc', mA).mel('glk', mA, { tr: 12, v: 0.4 }));
    return S;
  },

  // 海边：海风。E 大调，夏威夷钢棒吉他滑音唱（昭和年间流行的味道），尤克里里扫弦、马林巴、邦戈鼓。
  beach() {
    const S = new Song('beach', { bpm: 92, space: 'plate', lufs: -20 });
    S.part('stg', 'hawaii', { pan: 0.1, send: 0.3 })
      .part('uke', 'uke', { pan: -0.3, send: 0.15, vol: -6 })
      .part('mar', 'marimba', { pan: 0.25, send: 0.25, vol: -2 })
      .part('mar2', 'marimba', { pan: -0.2, send: 0.25, vol: -11 })
      .part('bass', 'bass', { send: 0.05, vol: -11 })
      .part('bg', 'perc', { pan: 0.35, send: 0.12, vol: -15 })
      .part('sk', 'perc', { pan: -0.4, send: 0.1, vol: -21 });
    const A = 'E | E7 | A | Am | E/G# | C#7 | F#7 | B7';
    const mA = 'b4q e5q g#5q b5q | d6h. b5q | c#6q. b5e a5q e5q | c6h. a5q | b5q. g#5e e5q g#5q | e#5h. c#5q | a#5q. f#5e c#6q a#5q | a5h f#5h';
    const B = 'A | B7 | G#m7 | C#m7 | F#m7 | B7 | E | B7';
    const mB = 'e5q a5q c#6q e6q | d#6h. b5q | b5q. g#5e d#5q f#5q | e5h. rq | a5q. c#6e a5q f#5q | f#5h d#5h | e5q g#5q b5q e6q | d#6h. rq';
    const groove = (x) => x.strum('uke', 'D . D U . U D U', { lo: 60, hi: 76, n: 4, v: 0.45 }).bass('bass', '1 . 5 .', { v: 0.6 })
      .drum('bg', 'bongo', 'x . o x . x o .', { step: 0.5, v: 0.6 }).drum('bg', 'bongoL', '. . x . . . x .', { step: 0.5, v: 0.6 }).drum('sk', 'shaker', 'x o', { step: 0.5, v: 0.4 });
    S.sec('前奏', 2, (x) => groove(x.chords('E | B7')).mel('mar', 'b5e g#5e e5e g#5e b5q e6q | d#6q. c#6e b5h', { chk: false }));
    S.sec('A', 8, (x) => groove(x.chords(A)).mel('stg', mA).arp('mar2', '0 1 2 1', { lo: 64, hi: 80, n: 3, v: 0.32 }));
    S.sec('B', 8, (x) => groove(x.chords(B)).mel('mar', mB).counter('stg', { lo: 64, hi: 76, rh: 'w', v: 0.4 }));
    S.sec("A'", 8, (x) => groove(x.chords('E | E7 | A | Am | E/G# | C#7 | F#7 B7 | E')).mel('stg', bars(mA, 0, 6) + ' | a#5q. f#5e a5q f#5q | e5w').arp('mar2', '0 1 2 1', { lo: 64, hi: 80, n: 3, v: 0.32 }));
    S.sec('尾声', 2, (x) => x.chords('A | E').strum('uke', 'D . D U . . D .', { lo: 60, hi: 76, n: 4, v: 0.4 }).note('stg', 4, 4, 'b5', 0.5).note('mar', 4, 2, 'e6', 0.45).note('bass', 4, 4, 'e2', 0.5).hit('bg', 'bongoL', 4, 0.6));
    S.rit(26, 28, 0.8);
    return S;
  },

  // 森林、竹林、山道：好奇、林间。E 多利亚，竖笛唱，筝像竖琴一样分解，拨弦，木鱼，B 段拇指琴。
  forest() {
    const S = new Song('forest', { bpm: 88, space: 'hall', lufs: -20 });
    S.part('rec', 'recorder', { pan: 0.05, send: 0.3 })
      .part('kal', 'kalimba', { pan: 0.2, send: 0.32, vol: -2 })
      .part('koto', 'koto', { pan: -0.25, send: 0.3, vol: -8 })
      .part('pz', 'pizz', { pan: 0.3, send: 0.2, vol: -8 })
      .part('bass', 'bass', { send: 0.06, vol: -12 })
      .part('wb', 'perc', { pan: -0.35, send: 0.2, vol: -18 });
    const A = 'Em | A | Em | A | G | D | Bm | Em';
    const mA = 'b4q e5q g5q. f#5e | e5h c#5h | b4q. a4e g4q b4q | a4w | d5q. e5e g5q b5q | a5h f#5h | f#5q. e5e d5q b4q | e5w';
    const B = 'G | A | Bm | Em | G | A | F#m | Bm';
    const mB = 'd5q g5q b5q. a5e | a5h e5h | f#5q. d5e b4q d5q | e5h. rq | b5q. a5e g5q d5q | c#6h a5h | a5q. f#5e c#5q f#5q | b4h. rq';
    const acc = (x) => x.arp('koto', 'b 1 2 3', { lo: 59, hi: 76, n: 3, v: 0.4, blo: 40 }).bass('pz', '1 . 5 .', { lo: 45, v: 0.6 }).drum('wb', 'moku', 'x . . o . . x .', { step: 0.5, v: 0.5 });
    S.sec('A', 8, (x) => acc(x.chords(A)).mel('rec', mA).bass('bass', '1 - - -', { v: 0.45 }));
    S.sec('B', 8, (x) => acc(x.chords(B)).mel('kal', mB).counter('rec', { lo: 64, hi: 76, rh: 'h h', v: 0.32 }));
    S.sec("A'", 8, (x) => acc(x.chords(A)).mel('rec', mA).mel('kal', mA, { tr: 12, v: 0.45 }).bass('bass', '1 - - -', { v: 0.45 }));
    S.sec('尾声', 2, (x) => x.chords('A | Em').arp('koto', 'b 1 2 3 4 3 2 1', { lo: 59, hi: 76, n: 3, v: 0.36, blo: 40 }).note('kal', 4, 3, 'e5', 0.5).note('kal', 4, 3, 'b5', 0.45).note('bass', 4, 4, 'e2', 0.45));
    S.rit(24, 26, 0.8);
    return S;
  },

  // 湖（天镜湖、芦花栈道、青叶峡）：宁静、流动。D 大调三拍子，长笛唱，竖琴流水般的分解和弦，弦乐。
  lake() {
    const S = new Song('lake', { bpm: 72, meter: 3, space: 'hall', lufs: -20 });
    S.part('fl', 'flute', { pan: 0.08, send: 0.38 })
      .part('harp', 'harp', { pan: -0.22, send: 0.38, vol: -3 })
      .part('sec', 'section', { send: 0.45, vol: -6 })
      .part('str', 'strings', { send: 0.45, vol: -13 })
      .part('cel', 'celesta', { pan: 0.4, send: 0.5, vol: -15 });
    const A = 'D | Gmaj7/D | D | A/C# | Bm | G | Em7 | A7';
    const mA = 'f#5h a5q | b5h. | a5q. f#5e d5q | e5h. | d5q f#5q b5q | d6h b5q | b5q. a5e g5q | e5h.';
    const B = 'Bm | F#m | G | D | Em7 | F#m | G | A7sus4';
    const mB = 'f#5q. e5e d5q | c#5h. | d5q g5q b5q | a5h. | g5q. f#5e e5q | a5h c#6q | b5q. a5e g5q | d5h e5q';
    const hp = { step: 0.5, lo: 57, hi: 76, n: 3, v: 0.36, blo: 38 };
    S.sec('A', 8, (x) => x.chords(A).mel('fl', mA).arp('harp', 'b 1 2 3 2 1', hp).pad('str', { lo: 54, hi: 69, v: 0.26 }));
    S.sec('B', 8, (x) => x.chords(B).mel('sec', mB).arp('harp', 'b 1 2 3 2 1', hp).counter('fl', { lo: 74, hi: 86, rh: 'h.', v: 0.3 }).sparkle('cel', [2, 4, 6, 9, 11], { n: 4 }));
    S.sec("A'", 8, (x) => x.chords('D | Gmaj7/D | D | A/C# | Bm | G | Em7 A7:1 | D').mel('fl', bars(mA, 0, 7) + ' | d5h.').arp('harp', 'b 1 2 3 2 1', hp).pad('str', { lo: 54, hi: 69, v: 0.28 }));
    S.sec('尾声', 2, (x) => x.chords('Gmaj7 | D').gliss('harp', 0, 3, 'd4', 'a6', [2, 4, 6, 9, 11]).pad('str', { lo: 54, hi: 69, v: 0.26 }).note('cel', 3, 3, 'f#6', 0.35));
    S.rit(24, 26, 0.78);
    return S;
  },

  // 神社（御岳白天、社务所）：庄严、清净。D 的律音阶，笙的和音，篳篥似的管子唱，筝，小钲。
  shrine() {
    const S = new Song('shrine', { bpm: 58, space: 'temple', lufs: -21 });
    S.part('sho', 'sho', { send: 0.45, vol: -5 })
      .part('hi', 'hichiriki', { pan: -0.08, send: 0.42 })
      .part('fue', 'fue', { pan: 0.15, send: 0.45, vol: -6 })
      .part('koto', 'koto', { pan: 0.28, send: 0.38, vol: -3 })
      .part('pc', 'perc', { pan: -0.2, send: 0.5, vol: -14 });
    const A = 'Dsus2 | Gsus2 | Dsus2 | Asus4 | Em7 | Gsus2 | Asus4 | Dsus2';
    const mA = 'a4h. b4q | d5h a4h | e5q. d5e b4h | a4w | b4h. d5q | e5h d5h | b4h. a4q | d5w';
    const B = 'Gsus2 | Em7 | Asus4 | Dsus2 | Gsus2 | Em7 | Asus4 | Asus4';
    const mB = 'g5h. a5q | b5h. a5q | e5q. d5e a4h | d5w | a5q. g5e d5h | e5h g5h | a5h. e5q | d5w';
    const sho = { lo: 62, hi: 81, n: 5, v: 0.35 };
    S.sec('A', 8, (x) => x.chords(A).pad('sho', sho).mel('hi', mA).arp('koto', '0 1 2 . . . . .', { lo: 50, hi: 67, n: 3, v: 0.4 }).hit('pc', 'kane', 0, 0.6).hit('pc', 'kane', 16, 0.5));
    S.sec('B', 8, (x) => x.chords(B).pad('sho', sho).mel('koto', mB).counter('fue', { lo: 74, hi: 86, rh: 'w', v: 0.3 }).hit('pc', 'kane', 0, 0.55).roll('pc', 'shime', 29, 3, { v0: 0.15, v1: 0.5, step: 0.25 }));
    S.sec("A'", 8, (x) => x.chords(A).pad('sho', sho).mel('hi', mA).mel('fue', mA, { tr: 12, v: 0.35 }).arp('koto', '0 1 2 . . . . .', { lo: 50, hi: 67, n: 3, v: 0.4 }).hit('pc', 'kane', 0, 0.6).hit('pc', 'kane', 28, 0.6));
    return S;
  },

  // 云隐温泉：放松。C 五声，筝唱，尺八接，三味线轻轻点低音。
  onsen() {
    const S = new Song('onsen', { bpm: 70, space: 'room', lufs: -21, wet: 1.6 });
    S.part('koto', 'koto', { pan: 0.18, send: 0.3 })
      .part('kotoL', 'koto', { pan: -0.25, send: 0.28, vol: -9 })
      .part('sh', 'shaku', { pan: -0.05, send: 0.38, vol: -1 })
      .part('sam', 'shamisen', { pan: 0.3, send: 0.25, vol: -13 })
      .part('bass', 'bass', { send: 0.06, vol: -13 });
    const A = 'C | Am | F | G | C | Am | Dm7 G7 | C';
    const mA = 'e5q. g5e e5q d5q | c5h. a4q | c5q. d5e c5q a4q | g4h. rq | c5q. d5e e5q g5q | a5h. g5q | f5q. e5e d5q b4q | c5w';
    const B = 'F | G | Em | Am | F | G | Am | G';
    const mB = 'a5h. g5q | g5q. e5e d5h | e5h. d5q | c5w | c6q. a5e g5q f5q | d6h b5h | a5q. g5e e5q c5q | d5w';
    const acc = (x) => x.arp('kotoL', 'b . 1 . 2 . 1 .', { lo: 55, hi: 69, n: 3, v: 0.36, blo: 36 }).bass('sam', '1 . . . 5 . . .', { step: 0.5, lo: 48, v: 0.4 }).bass('bass', '1 - - -', { v: 0.4 });
    S.sec('A', 8, (x) => acc(x.chords(A)).mel('koto', mA));
    S.sec('B', 8, (x) => acc(x.chords(B)).mel('sh', mB));
    S.sec("A'", 8, (x) => acc(x.chords(A)).mel('koto', mA).counter('sh', { lo: 64, hi: 76, rh: 'w', v: 0.3 }));
    S.sec('尾声', 2, (x) => x.chords('F | C').gliss('koto', 0, 3, 'c7', 'c5', [0, 2, 4, 7, 9]).note('kotoL', 4, 4, 'c4', 0.45).note('kotoL', 4.1, 4, 'g4', 0.4).note('bass', 4, 4, 'c2', 0.4));
    S.rit(24, 26, 0.8);
    return S;
  },

  // 神秘（伏流洞、御岳的夜里、隐藏结局剧情）：E 都节音阶，琵琶，笙，人声般的长音，远处的低太鼓。循环。
  mystery() {
    const S = new Song('mystery', { bpm: 56, loop: true, space: 'cave', lufs: -22 });
    S.part('biwa', 'biwa', { pan: -0.12, send: 0.4 })
      .part('cho', 'choir', { send: 0.5, vol: -3 })
      .part('sho', 'sho', { send: 0.5, vol: -10 })
      .part('vib', 'vibes', { pan: 0.3, send: 0.6, vol: -14, opt: { trem: 0 } })
      .part('dr', 'perc', { send: 0.5, vol: -12 });
    const A = 'Am/E | Fmaj7 | Am/E | Esus4 | Fmaj7 | Dm/F | Esus4 | E';
    const mA = 'e5h. f5q | e5q. c5e a4h | b4h. c5q | a4w | c5q. b4e a4q f4q | f4h a4h | b4h. a4q | e4w';
    const B = 'Fmaj7 | Em | Dm/F | Am | Fmaj7 | Esus4 | Am | Esus4 E';
    const mB = 'a4h c5h | b4w | a4h. f4q | e4w | c5h e5h | b4w | a4h c5h | b4h g#4h';
    S.sec('A', 8, (x) => x.chords(A).mel('biwa', mA).pad('sho', { lo: 64, hi: 79, n: 4, v: 0.3 }).hit('dr', 'odaiko', 0, 0.5).hit('dr', 'odaiko', 16, 0.4).sparkle('vib', [4, 5, 9, 11, 0], { lo: 76, hi: 88, n: 4, v: 0.3 }));
    S.sec('B', 8, (x) => x.chords(B).mel('cho', mB).arp('biwa', '0 . . . 1 . . .', { lo: 52, hi: 64, n: 2, v: 0.4 }).pad('sho', { lo: 64, hi: 79, n: 4, v: 0.28 }).hit('dr', 'odaiko', 0, 0.45));
    S.sec("A'", 8, (x) => x.chords(A).mel('biwa', mA, { tr: 12, v: 0.8 }).mel('cho', mA, { v: 0.5 }).pad('sho', { lo: 64, hi: 79, n: 4, v: 0.3 }).hit('dr', 'odaiko', 0, 0.5).hit('dr', 'odaiko', 24, 0.45));
    return S;
  },

  // 矿洞（浅层）：探索。D 小调，马林巴固定音型，拇指琴唱，拨弦低音，C 段单簧管。循环。
  mine() {
    const S = new Song('mine', { bpm: 84, loop: true, space: 'cave', lufs: -20 });
    S.part('mar', 'marimba', { pan: -0.2, send: 0.3, vol: -5 })
      .part('kal', 'kalimba', { pan: 0.18, send: 0.35 })
      .part('cl', 'clarinet', { pan: 0.05, send: 0.35, vol: -1 })
      .part('pz', 'pizz', { pan: 0.3, send: 0.25, vol: -6 })
      .part('vc', 'cello', { send: 0.3, vol: -10 })
      .part('pc', 'perc', { pan: 0.35, send: 0.3, vol: -18 });
    const A = 'Dm | Dm | Bb | C | Dm | Dm | Gm | A7';
    const mA = 'a4q. d5e f5q a4q | d5h. rq | f5q. d5e bb4q d5q | e5h. rq | a5q. f5e d5q a4q | f5h. e5q | d5q. bb4e g4q bb4q | c#5h. rq';
    const B = 'Bb | F | Gm | Dm | Bb | C | A7 | A7';
    const mB = 'd5q. f5e bb5q f5q | a5h. f5q | g5q. f5e d5q bb4q | a4w | f5q. d5e f5q bb5q | g5h e5h | e5q. c#5e e5q g5q | a5h. rq';
    const C = 'Gm | Dm | Gm | A | Bb | Gm | Em7b5 | A7';
    const mC = 'bb4h. d5q | f5h. e5q | d5q. bb4e g4h | a4w | d5h f5h | g5q. f5e d5q bb4q | g5h. e5q | c#5w';
    const ost = (x) => x.arp('mar', '0 1 2 1 0 2 1 2', { lo: 50, hi: 67, n: 3, v: 0.45 }).bass('vc', '1 - - -', { lo: 38, v: 0.45 }).drum('pc', 'ka', '. . x . . . . x', { step: 0.5, v: 0.35 });
    S.sec('A', 8, (x) => ost(x.chords(A)).mel('kal', mA));
    S.sec('B', 8, (x) => ost(x.chords(B)).mel('pz', mB, { v: 0.9 }).counter('kal', { lo: 69, hi: 81, rh: 'h h', v: 0.32 }));
    S.sec("A'", 8, (x) => ost(x.chords(A)).mel('kal', mA).mel('pz', mA, { tr: -12, v: 0.6 }));
    S.sec('C', 8, (x) => ost(x.chords(C)).mel('cl', mC));
    return S;
  },

  // 矿洞深处（2026-11-11 接上：两座矿第 30 层起放；响度 -21 改 -20 进档）：压迫。升 C 小调，低音大提琴断奏，太鼓心跳，琵琶，人声长音。循环。
  mine_deep() {
    const S = new Song('mine_deep', { bpm: 70, loop: true, space: 'cave', lufs: -20 });
    S.part('vc', 'cello', { pan: -0.1, send: 0.3, vol: -8 })
      .part('biwa', 'biwa', { pan: 0.15, send: 0.4 })
      .part('cho', 'choir', { send: 0.5, vol: -5 })
      .part('dr', 'perc', { send: 0.35, vol: -10 })
      .part('ka', 'perc', { pan: 0.3, send: 0.35, vol: -18 });
    const A = 'C#m | C#m | A | B | C#m | C#m | F#m | G#7';
    const mA = 'c#5h. e5q | d#5q. c#5e g#4h | a4h. c#5q | b4w | e5q. d#5e c#5q g#4q | c#5h. rq | a4q. g#4e f#4h | g#4w';
    const B = 'A | E | F#m | C#m | A | B | G#7 | G#7';
    const mB = 'e5w | g#4w | a4w | g#4w | c#5w | d#5w | f#5h. d#5q | b#4w';
    const pulse = (x) => x.bass('vc', '1 1 1 1 1 1 1 1', { step: 0.5, lo: 37, len: 0.55, v: 0.55 }).drum('dr', 'taiko', 'x . . . x . . .', { step: 0.5, v: 0.5 }).drum('ka', 'ka', '. . . . . . x .', { step: 0.5, v: 0.4 });
    S.sec('A', 8, (x) => pulse(x.chords(A)).mel('biwa', mA));
    S.sec('B', 8, (x) => pulse(x.chords(B)).mel('cho', mB).arp('biwa', '0 . . . . . . .', { lo: 49, hi: 61, n: 2, v: 0.45 }));
    S.sec("A'", 8, (x) => pulse(x.chords(A)).mel('biwa', mA, { tr: 12, v: 0.8 }).pad('cho', { lo: 56, hi: 68, n: 3, v: 0.3 }));
    return S;
  },

  // 试炼之窟的斗虫试炼（2026-11-10 接进斗虫画面的试炼之窟场地）：仪式感、紧张。E 都节音阶，太鼓群，三味线快速音型，篠笛。循环。
  trial() {
    const S = new Song('trial', { bpm: 120, loop: true, space: 'temple', lufs: -18 });
    S.part('fue', 'fue', { pan: 0.1, send: 0.35 })
      .part('sam', 'shamisen', { pan: -0.2, send: 0.2, vol: -4 })
      .part('od', 'perc', { send: 0.35, vol: -8 })
      .part('tk', 'perc', { pan: -0.25, send: 0.3, vol: -11 })
      .part('sm', 'perc', { pan: 0.3, send: 0.25, vol: -17 })
      .part('ka', 'perc', { pan: 0.15, send: 0.25, vol: -15 });
    const A = 'Am | Am | F | E | Am | Am | Dm | E';
    const riff = { Am: 'a4e e5e a4e f5e e5e c5e b4e c5e', F: 'f4e c5e f4e a4e c5e a4e f4e a4e', E: 'e4e b4e e4e f4e b4e a4e g#4e b4e', Dm: 'd4e a4e d4e f4e a4e f4e e4e f4e' };
    const rf = (seq) => seq.split(' ').map((c) => riff[c]).join(' | ');
    const mA = 'e6q. c6e b5q a5q | c6h. rq | a5q. c6e f6q e6q | b5h. rq | a5q. b5e c6q e6q | e6q. f6e e6q c6q | d6q. f6e a6q f6q | e6h. rq';
    const B = 'F | E | F | E | Dm | E | F | E';
    const mB = 'c6w | b5w | a5w | g#5w | f5w | e5h b5h | c6h a5h | b5h g#5h';
    const drums = (x) => x.drum('od', 'odaiko', 'x . . . . . . . x . . . . . x .', { step: 0.5, v: 0.75 }).drum('tk', 'taiko', '. . x . x x . x', { step: 0.5, v: 0.6 })
      .drum('sm', 'shime', 'x o o o x o x o', { step: 0.25, v: 0.5 }).drum('ka', 'ka', '. . . x . . . x', { step: 0.5, v: 0.5 });
    S.sec('A', 8, (x) => drums(x.chords(A)).mel('fue', mA).mel('sam', rf('Am Am F E Am Am Dm E'), { chk: false }));
    S.sec('B', 8, (x) => drums(x.chords(B)).mel('fue', mB, { v: 0.85 }).mel('sam', rf('F E F E Dm E F E'), { chk: false, v: 1.1 }));
    S.sec("A'", 8, (x) => drums(x.chords(A)).mel('fue', mA).mel('sam', rf('Am Am F E Am Am Dm E'), { chk: false }));
    S.sec("B'", 8, (x) => drums(x.chords(B)).mel('fue', mB, { tr: 12, v: 0.75 }).mel('sam', rf('F E F E Dm E F E'), { chk: false, v: 1.1 }).roll('sm', 'shime', 28, 4, { v0: 0.3, v1: 1, step: 0.25 }));
    return S;
  },

  // 家里（自己家、村民家）：安心、温暖。F 大调，长笛唱，尼龙吉他，钢琴。循环。
  home() {
    const S = new Song('home', { bpm: 76, loop: true, space: 'room', lufs: -20, wet: 1.5 });
    S.part('fl', 'flute', { pan: 0.08, send: 0.3 })
      .part('gtr', 'nylon', { pan: -0.28, send: 0.2, vol: -3 })
      .part('pno', 'piano', { pan: 0.2, send: 0.25, vol: -5 })
      .part('bass', 'bass', { send: 0.06, vol: -11 });
    const A = 'F | Dm7 | Gm7 | C7 | F | Am7 | Bb | C7';
    const mA = 'c5q. f5e a5q g5q | f5h. d5q | bb4q. d5e g5q f5q | e5h. rq | a5q. g5e f5q c5q | e5h c5h | d5q. f5e bb5q a5q | g5h. rq';
    const B = 'Bbmaj7 | Am7 | Gm7 | F | Bbmaj7 | Am7 | Gm7 | C7sus4 C7';
    const mB = 'f5q. d5e bb4q a4q | c5h e5h | d5q. bb4e g4q bb4q | a4w | d5q f5q a5q. g5e | g5h e5h | f5q. g5e bb5q d5q | f5h e5h';
    const gt = (x) => x.arp('gtr', 'b 1 2 3 2 1 2 3', { lo: 55, hi: 72, n: 3, v: 0.42, blo: 36 }).bass('bass', '1 - 5 -', { v: 0.45 });
    S.sec('A', 8, (x) => gt(x.chords(A)).mel('fl', mA));
    S.sec('B', 8, (x) => gt(x.chords(B)).mel('pno', mB, { v: 0.85 }).counter('fl', { lo: 69, hi: 81, rh: 'w', v: 0.3 }));
    S.sec("A'", 8, (x) => gt(x.chords(A)).mel('pno', mA, { v: 0.85 }).counter('fl', { lo: 69, hi: 81, rh: 'h h', v: 0.32 }));
    return S;
  },

  // 店里（杂货店、餐馆、铁匠铺、诊所、邮务站、集会所、小学校）：轻快。降 B 大调摇摆，颤音琴唱，钢琴跨步伴奏，行走低音，刷子鼓。循环。
  shop() {
    const S = new Song('shop', { bpm: 108, loop: true, swing: 0.6, space: 'room', wet: 1.4 });
    S.part('vib', 'vibes', { pan: 0.18, send: 0.25, opt: { trem: 0.15 } })
      .part('pno', 'piano', { pan: -0.08, send: 0.22, vol: -1 })
      .part('pnoL', 'piano', { pan: -0.18, send: 0.2, vol: -7 })
      .part('bass', 'bass', { send: 0.05, vol: -9 })
      .part('br', 'perc', { pan: -0.2, send: 0.12, vol: -15 })
      .part('ht', 'perc', { pan: 0.3, send: 0.1, vol: -21 });
    const A = 'Bbmaj7 | G7 | Cm7 | F7 | Dm7 | G7 | Cm7 F7 | Bbmaj7';
    const h = 'd5q f5q a5q. f5e | b4h. d5q | eb5q. d5e c5q g5q | a5h. rq';
    const mA = h + ' | f5q. e5e d5q a4q | b4q. d5e f5q d5q | eb5q. d5e c5q a4q | bb4h. rq';
    const mA2 = h + ' | a5q. g5e f5q d5q | g5q. f5e d5q b4q | c5q. eb5e g5q f5q | d5h. rq';
    const B = 'Ebmaj7 | Ebm6 | Dm7 | G7 | Cm7 | F7 | Bbmaj7 | F7';
    const mB = 'g5q. bb5e d6q bb5q | gb5h. eb5q | f5q. a5e c6q a5q | b5h. rq | eb5q. g5e bb5q g5q | a5h. f5q | d5q f5q a5q f5q | c5h. rq';
    const comp = (x) => x.bass('pnoL', '1 . 5 .', { lo: 36, v: 0.5 }).block('pnoL', '. x . x', { step: 1, lo: 55, hi: 70, n: 3, v: 0.4, len: 0.5 })
      .bass('bass', '1 3 5 a', { v: 0.6 }).drum('br', 'brush', '. x . x', { step: 1, v: 0.6 }).drum('br', 'swish', 'x . . . x . . .', { step: 0.5, v: 0.35 }).drum('ht', 'hat', '. . x . . . x x', { step: 0.5, v: 0.5 });
    S.sec('A', 8, (x) => comp(x.chords(A)).mel('vib', mA));
    S.sec("A'", 8, (x) => comp(x.chords(A)).mel('vib', mA2).counter('pno', { lo: 67, hi: 79, rh: 'h h', v: 0.32 }));
    S.sec('B', 8, (x) => comp(x.chords(B)).mel('pno', mB, { v: 0.9 }));
    S.sec("A''", 8, (x) => comp(x.chords(A)).mel('vib', mA).mel('pno', mA, { tr: 12, v: 0.4 }));
    return S;
  },
};

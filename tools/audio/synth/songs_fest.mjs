// 节日的曲子（2026-11-09 重做，原创）：通用节日曲和 11 场节日各一首，全部循环。
// 祭囃子编制为主（篠笛、长胴太鼓、締太鼓、钲“チャンチキ”、三味线），马戏团用木琴手风琴进行曲，钓鱼大会、工艺展用轻的编制。
// 2026-11-11（主管定）：通用、秋丰收祭、两社联合祭典、夏斗虫大会会场原来是同一套祭囃子（band、kit、samArp）只换旋律，
// 重写成各不相同：通用 2/4 陶笛、丰收祭 3/4 小提琴、联合祭典 6/8 合唱和筝对答、斗虫大会会场 4/4 摇摆单簧管（チンドン屋），
// 主旋律两两 4 音片段重合率最高 17.5%（`node tools/audio/synth/melody_check.mjs`，标准同斗虫曲）。band、kit、samArp 现在只有花火祭、舟宴在用，bells 是岁末祈福在用。
import { Song } from './music.mjs';

// 祭囃子的乐手和鼓点
const band = (S, o = {}) => S.part('fue', 'fue', { pan: 0.08, send: 0.3 }).part('fue2', 'fue', { pan: -0.25, send: 0.35, vol: -9 })
  .part('sam', 'shamisen', { pan: -0.3, send: 0.18, vol: o.sam ?? -9 }).part('tk', 'perc', { pan: -0.15, send: 0.25, vol: -10 })
  .part('sm', 'perc', { pan: 0.25, send: 0.2, vol: -17 }).part('ch', 'perc', { pan: 0.35, send: 0.25, vol: -16 }).part('od', 'perc', { send: 0.3, vol: -9 });
const kit = (x, o = {}) => x.drum('tk', 'taiko', o.tk ?? 'X . . x . . x .', { step: 0.5, v: o.v ?? 0.65 }).drum('sm', 'shime', o.sm ?? 'x o x x o x x o', { step: 0.25, v: 0.45 })
  .drum('ch', 'chan', o.ch ?? 'x . . . x . . .', { step: 0.5, v: 0.5 }).drum('ch', 'chanD', o.cd ?? '. . x x . . x .', { step: 0.5, v: 0.38 });
const samArp = (x, v = 0.4) => x.arp('sam', '0 1 2 1', { lo: 57, hi: 74, n: 3, v });
// 每四小节撞一次大钟
const bells = (x, every = 16) => { for (let b = 0; b < x.len; b += every) x.hit('bell', 'bonsho', b, 0.7); return x; };

export const MUSIC = {
  // 通用节日曲（2026-11-11 重写，原创）：两社联合祭典的剧情、没有专属曲子的节日用。夏夜庙会的灯笼、捞金鱼、棉花糖，甜而热闹。
  // 原来和丰收祭、联合祭典、斗虫大会会场是同一套祭囃子写法（同调同伴奏同鼓型），这一版拍子、调式、速度、主奏、伴奏、鼓都各写各的：
  // 2/4，C 阳音阶（C D F G A），104；陶笛唱，筝在长音上回一句，尤克里里反拍“嚓”，低音根音五音，
  // 締太鼓轻轻的十六分，木鱼点反拍，拍子木每两小节一响，乐句尾摇一串铃。
  festival() {
    const S = new Song('festival', { bpm: 104, meter: 2, loop: true, space: 'open', lufs: -18.5 });
    S.part('lead', 'ocarina', { pan: 0.05, send: 0.3 }).part('koto', 'koto', { pan: 0.3, send: 0.25, vol: -4 })
      .part('uke', 'uke', { pan: -0.3, send: 0.15, vol: -7 }).part('bass', 'bass', { send: 0.05, vol: -9 })
      .part('sm', 'perc', { pan: 0.2, send: 0.18, vol: -19 }).part('wd', 'perc', { pan: -0.25, send: 0.2, vol: -16 })
      .part('hy', 'perc', { send: 0.3, vol: -14 }).part('sz', 'perc', { pan: 0.35, send: 0.35, vol: -16 });
    const kit = (x) => {
      x.strum('uke', '. D . d', { step: 0.5, lo: 60, hi: 72, n: 3, v: 0.45 }).bass('bass', '1 5', { step: 1, v: 0.62 })
        .drum('sm', 'shime', 'x o o x o o x o', { step: 0.25, v: 0.4 }).drum('wd', 'wood', '. x', { step: 0.5, v: 0.4 });
      for (let b = 0; b < x.len; b += 4) x.hit('hy', 'hyoshi', b, 0.6);
      return x.hit('sz', 'suzu', x.len - 2, 0.5);
    };
    const mA = 'g5e a5e c6q | a5e g5e f5q | f5e g5e a5e c6e | g5h | a5q. g5e | f5e d5e c5q | d5e f5e g5e a5e | g5h';
    const mA2 = 'c6e d6e c6e a5e | g5q f5q | d5e f5e g5e a5e | g5h | f5e a5e c6e d6e | a5q g5q | f5e g5e d5q | c5h';
    const mB = 'c6q. d6e | c6q a5q | g5e a5e g5e f5e | g5h | d5e f5e a5q | g5q. f5e | d5e c5e d5e f5e | g5h';
    const mC = 'a5s c6s d6s c6s a5q | g5e a5e c6q | f5s g5s a5s c6s a5e g5e | f5h | d5e f5e g5e a5e | c6q a5q | g5e f5e d5e f5e | g5h';
    // 筝在长音上回一句
    const echo = (x) => x.mel('koto', 'c6s a5s g5s a5s c6q', { at: 6 }).mel('koto', 'd6s c6s a5s g5s a5q', { at: 14 });
    S.sec('前奏', 4, (x) => kit(x.chords('C | F | C | G')).gliss('koto', 0, 1, 'c5', 'c6', [0, 2, 5, 7, 9]).mel('lead', 'rh | rh | rh | rq d5e f5e'));
    S.sec('A', 8, (x) => echo(kit(x.chords('C | C | F | C | Am | F | G | C')).mel('lead', mA)));
    S.sec("A'", 8, (x) => kit(x.chords('C | F | Dm | G | F | C | G | C')).mel('lead', mA2));
    S.sec('B', 8, (x) => kit(x.chords('F | F | C | C | Dm | G | F | G')).mel('lead', mB).mel('koto', mB, { tr: -12, v: 0.45 }));
    S.sec('C', 8, (x) => kit(x.chords('F | C | F | F | Dm | F | Dm | G')).mel('koto', mC, { v: 1.05 }));
    S.sec("A''", 8, (x) => echo(kit(x.chords('C | F | Dm | G | F | C | G | C')).mel('lead', mA2)));
    return S;
  },

  // 春巡回马戏团：C 大调进行曲（昭和马戏团的乐队味道），木琴唱，手风琴，咚—嗒的低音和和弦，小军鼓。
  fes_circus() {
    const S = new Song('fes_circus', { bpm: 120, loop: true, space: 'open', lufs: -18 });
    S.part('xy', 'xylo', { pan: 0.2, send: 0.25 }).part('acc', 'accordion', { pan: -0.1, send: 0.25 }).part('accC', 'accChord', { pan: -0.3, send: 0.2, vol: -7 })
      .part('glk', 'glock', { pan: 0.35, send: 0.35, vol: -13 }).part('bass', 'bass', { send: 0.05, vol: -13 }).part('kk', 'perc', { send: 0.05, vol: -16 }).part('sn', 'perc', { pan: -0.15, send: 0.15, vol: -15 });
    const A = 'C | G7 | G7 | C | C | F | G7 | C', B = 'F | F | C | C | D7 | D7 | G | G7';
    const mA = 'g5e e5e g5e c6e e6q c6q | b5e d6e b5e g5e f5q d5q | f5e a5e g5e f5e d5q b4q | c5q e5q g5q rq | c6e b5e c6e e6e g6q e6q | f6q. e6e d6q a5q | g5e f5e e5e d5e b4q d5q | c5h. rq';
    const mB = 'a5q. g5e f5q c5q | a5h. c6q | g5q. f5e e5q c5q | e5h. g5q | f#5q. e5e d5q a4q | c5q. b4e a4q f#4q | g4q b4q d5q g5q | f5h. rq';
    const march = (x) => x.bass('bass', '1 . 5 .', { v: 0.75 }).block('accC', '. x . x', { step: 1, lo: 55, hi: 69, n: 3, v: 0.5, len: 0.4 })
      .drum('kk', 'kick', 'x . x .', { step: 1, v: 0.7 }).drum('sn', 'snare', '. . x . . . x x', { step: 0.5, v: 0.5 });
    S.sec('A', 8, (x) => march(x.chords(A)).mel('xy', mA).mel('glk', mA, { v: 0.4 }));
    S.sec('B', 8, (x) => march(x.chords(B)).mel('acc', mB).counter('xy', { lo: 72, hi: 84, rh: 'q q q q', v: 0.35 }));
    S.sec("A'", 8, (x) => march(x.chords(A)).mel('xy', mA).mel('acc', mA, { tr: -12, v: 0.5 }).roll('sn', 'snare', 28, 4, { v0: 0.3, v1: 0.9, step: 0.25 }));
    return S;
  },

  // 春山巡游盖章赛：G 大调，竖笛唱，尼龙吉他，木鱼，像走路。
  fes_stamp() {
    const S = new Song('fes_stamp', { bpm: 108, loop: true, space: 'open', lufs: -19 });
    S.part('rec', 'recorder', { pan: 0.05, send: 0.25 }).part('gtr', 'nylon', { pan: -0.3, send: 0.15, vol: -4 }).part('bass', 'bass', { send: 0.05, vol: -10 })
      .part('wb', 'perc', { pan: 0.3, send: 0.15, vol: -16 }).part('glk', 'glock', { pan: 0.35, send: 0.35, vol: -14 });
    const A = 'G | C | G | D | G | C | D | G', B = 'Em | C | G | D | Em | Am | D | D7';
    const mA = 'd5q g5q g5q. a5e | e5q g5q c6h | b5q. a5e g5q d5q | a5h. rq | d5q g5q b5q. a5e | g5q e5q c5q e5q | d5q. e5e f#5q a5q | g5h. rq';
    const mB = 'b4q. e5e g5q b5q | c6h g5h | d5q. g5e b5q d6q | a5h. rq | g5q. f#5e e5q b4q | c5q. e5e a5q c6q | a5q. b5e a5q f#5q | d5h. rq';
    const walk = (x) => x.strum('gtr', 'D . U . D . U .', { lo: 52, hi: 69, n: 4, v: 0.45 }).bass('bass', '1 . 5 .', { v: 0.6 }).drum('wb', 'wood', 'x . o . x . o .', { step: 0.5, v: 0.5 });
    S.sec('A', 8, (x) => walk(x.chords(A)).mel('rec', mA));
    S.sec('B', 8, (x) => walk(x.chords(B)).mel('rec', mB).mel('glk', mB, { tr: 12, v: 0.35 }));
    S.sec("A'", 8, (x) => walk(x.chords(A)).mel('rec', mA).counter('glk', { lo: 79, hi: 91, rh: 'h h', v: 0.35 }));
    return S;
  },

  // 夏斗虫大会会场（2026-11-11 重写，原创）：像街头宣传的小乐队（チンドン屋）在会场里吹吹打打，热闹、带点滑稽，等着看斗虫。
  // 4/4 摇摆（八分音符三连音感），降 B 大调，112；单簧管吹旋律，手风琴和音在反拍“嚓”，拨弦低音走路，
  // 钲“锵—锵锵”、大鼓打一三拍、小军鼓轻点，桥段拍手，最后一遍钟琴高八度跟着。
  fes_bugcup() {
    const S = new Song('fes_bugcup', { bpm: 112, loop: true, space: 'open', lufs: -18.5, swing: 0.9 });
    S.part('lead', 'clarinet', { pan: 0.1, send: 0.22 }).part('acc', 'accChord', { pan: -0.25, send: 0.18, vol: -9 })
      .part('pz', 'pizz', { send: 0.08, vol: -5 }).part('glk', 'glock', { pan: 0.3, send: 0.3, vol: -14 })
      .part('kn', 'perc', { pan: 0.3, send: 0.2, vol: -15 }).part('od', 'perc', { send: 0.2, vol: -10 })
      .part('sn', 'perc', { pan: -0.15, send: 0.18, vol: -17 }).part('cl', 'perc', { send: 0.3, vol: -15 });
    const kit = (x) => x.drum('kn', 'kane', 'X . x x', { step: 0.5, v: 0.5 }).drum('od', 'odaiko', 'x . x .', { step: 1, v: 0.6 })
      .drum('sn', 'snare', 'o . o o', { step: 0.5, v: 0.35 }).block('acc', '. x', { step: 0.5, lo: 58, hi: 72, n: 3, len: 0.25, v: 0.45 })
      .bass('pz', '1 3 5 a', { step: 1, v: 0.7 });
    const head = 'f5e d5e f5e d5e bb5q f5q | g5e f#5e g5e eb5e c5h | eb5e g5e bb5e g5e c6q. bb5e | bb5q f5q d5h | f5e d5e f5e a5e bb5q d6q | d6e c#6e d6e bb5e g5h';
    const mA = head + ' | e5e g5e c6e bb5e a5e g#5e g5q | f5h. rq';
    const mA2 = head + ' | c6e c6e c6e a5e eb6q c6q | bb5h. rq';
    const mB = 'g5q. bb5e g5q eb5q | bb5h. g5q | f5q. d5e bb4q d5q | f5h. rq | g5e g5e g5e e5e bb5q g5q | c6h. bb5q | a5e bb5e c6e a5e f5q eb5q | c5e d5e eb5e e5e f5q rq';
    S.sec('前奏', 4, (x) => kit(x.chords('Bb | Bb | F7 | F7')).mel('lead', 'rw | rw | rw | rh c5e d5e eb5e e5e'));
    S.sec('A', 8, (x) => kit(x.chords('Bb | Bb | Eb | Bb | Bb | Gm | C7 | F7')).mel('lead', mA));
    S.sec("A'", 8, (x) => kit(x.chords('Bb | Bb | Eb | Bb | Bb | Gm | F7 | Bb')).mel('lead', mA2));
    S.sec('B', 8, (x) => kit(x.chords('Eb | Eb | Bb | Bb | C7 | C7 | F7 | F7')).drum('cl', 'clap', '. x', { step: 1, v: 0.45 }).mel('lead', mB));
    S.sec("A''", 8, (x) => kit(x.chords('Bb | Bb | Eb | Bb | Bb | Gm | F7 | Bb')).mel('lead', mA2).mel('glk', mA2, { tr: 12, v: 0.4 }));
    return S;
  },

  // 泉水花火祭：降 B 五声，篠笛唱，筝，轻轻的太鼓，风铃。夏夜的祭。
  fes_fireworks() {
    const S = new Song('fes_fireworks', { bpm: 96, loop: true, space: 'open', lufs: -19 });
    band(S);
    S.part('koto', 'koto', { pan: 0.3, send: 0.3, vol: -6 }).part('fu', 'perc', { pan: -0.4, send: 0.5, vol: -18 });
    const A = 'Bb | Gm | Eb | F | Bb | Gm | Cm7 F | Bb', B = 'Eb | F | Dm | Gm | Eb | F | Gm | F';
    const mA = 'f5q. g5e bb5q g5q | g5h. d5q | g5q. f5e eb5q bb4q | c5h. rq | d5q. f5e g5q bb5q | d6h bb5h | c6q. bb5e g5q f5q | bb5h. rq';
    const mB = 'bb5q. g5e eb5q g5q | f5h. c5q | d5q. f5e a5q f5q | g5h. rq | g5q. bb5e c6q bb5q | a5h f5h | g5q. f5e d5q bb4q | c5h. rq';
    const soft = { tk: 'x . . . x . . .', sm: 'x . o . x . o o', ch: 'x . . . . . . .', cd: '. . . . x . . .', v: 0.5 };
    S.sec('A', 8, (x) => kit(x.chords(A), soft).mel('fue', mA).arp('koto', 'b 1 2 3', { lo: 58, hi: 74, n: 3, v: 0.36, blo: 46 }).hit('fu', 'furin', 2, 0.5).hit('fu', 'furin', 21, 0.4));
    S.sec('B', 8, (x) => kit(x.chords(B), soft).mel('koto', mB, { v: 1.1 }).counter('fue', { lo: 70, hi: 82, rh: 'w', v: 0.35 }).hit('fu', 'furin', 9, 0.45));
    S.sec("A'", 8, (x) => kit(x.chords(A), soft).mel('fue', mA).mel('koto', mA, { tr: -12, v: 0.5 }).hit('fu', 'furin', 14, 0.45).hit('od', 'odaiko', 0, 0.6));
    return S;
  },

  // 海上舟宴：F 大调 6/8（每小节两大拍），像船一样一拍重一拍轻，篠笛唱，三味线，太鼓。
  fes_boat() {
    const S = new Song('fes_boat', { bpm: 66, meter: 2, loop: true, space: 'open', lufs: -19 });
    band(S, { sam: -7 });
    const A = 'F | F | Bb | F | Dm | Gm | C | F', B = 'Bb | C | Am | Dm | Bb | C | F | C';
    const mA = 'c6q a5T c6t | f6h | d6T c6t bb5q | a5h | a5q d6T a5t | g5q bb5q | g5T a5t bb5q | a5h';
    const mB = 'f6q d6q | e6h | c6T a5t e5q | f5h | d6q f6T d6t | e6q c6q | a5T c6t f6q | g5h';
    const rock = (x) => x.drum('tk', 'taiko', 'X . . x . .', { step: 1 / 3, v: 0.65 }).drum('sm', 'shime', 'x o o x o o', { step: 1 / 3, v: 0.4 }).drum('ch', 'chan', 'x . . . . .', { step: 1 / 3, v: 0.45 })
      .arp('sam', 'b 1 2 1 2 1', { step: 1 / 3, lo: 57, hi: 72, n: 3, v: 0.38, blo: 41 });
    S.sec('A', 8, (x) => rock(x.chords(A)).mel('fue', mA));
    S.sec('B', 8, (x) => rock(x.chords(B)).mel('fue', mB).mel('fue2', mB, { tr: -12, v: 0.5 }));
    S.sec("A'", 8, (x) => rock(x.chords(A)).mel('fue', mA).mel('fue2', mA, { tr: -12, v: 0.5 }).hit('od', 'odaiko', 0, 0.7));
    S.sec("B'", 8, (x) => rock(x.chords(B)).mel('fue', mB).hit('od', 'odaiko', 0, 0.7).hit('od', 'odaiko', 8, 0.6));
    return S;
  },

  // 秋丰收祭（2026-11-11 重写，原创）：收割完一村人围着圈跳的乡村圆舞，暖、土、高兴。
  // 3/4，G 混合利底亚（F 不升，土气），126；小提琴拉旋律（像乡下的提琴手），大提琴后半跟一个八度，
  // 钢弦吉他“嘭—嚓—嚓”，风琴压一个持续的和音，大鼓踩第一拍、铃鼓打二三拍、沙锤八分。
  fes_harvest() {
    const S = new Song('fes_harvest', { bpm: 126, meter: 3, loop: true, space: 'open', lufs: -18.5 });
    S.part('lead', 'violin', { pan: 0.08, send: 0.24 }).part('vc', 'cello', { pan: -0.15, send: 0.22, vol: -8 })
      .part('gtr', 'steel', { pan: -0.3, send: 0.15, vol: -6 }).part('org', 'organ', { pan: 0.25, send: 0.3, vol: -15 })
      .part('bass', 'bass', { send: 0.05, vol: -10 })
      .part('kick', 'perc', { send: 0.1, vol: -13 }).part('tb', 'perc', { pan: 0.3, send: 0.2, vol: -16 }).part('sk', 'perc', { pan: -0.3, send: 0.15, vol: -20 });
    const kit = (x, bass = '1 . .') => x.strum('gtr', '. . D . d .', { step: 0.5, lo: 52, hi: 69, n: 4, v: 0.5 })
      .bass('bass', bass, { step: 1, v: 0.7 })
      .drum('kick', 'kick', 'x . .', { step: 1, v: 0.7 }).drum('tb', 'tamb', '. x x', { step: 1, v: 0.5 })
      .drum('sk', 'shaker', 'x o x o x o', { step: 0.5, v: 0.4 }).pad('org', { lo: 55, hi: 67, n: 2, v: 0.22 });
    const A = 'G | G | F | G | G | C | F | G', A2 = 'G | G | F | C | G | F | Dm | G';
    const mA = 'g5e d5e g5e b5e d6q | c6e b5e c6e a5e f5q | c6e a5e f5e a5e c6q | b5q g5h | d6e b5e g5e b5e d6q | e6e c6e g5e c6e e6q | f6q c6e a5e f5q | g5h rq';
    const mA2 = 'b5e g5e d5e g5e b5q | a5q. g5e f5q | a5e c6e f6e c6e a5q | g5q. e5e c5q | d5e g5e b5e d6e g6q | f6q. c6e a5q | d6e a5e f5e a5e d6q | b5q g5h';
    const mB = 'e6h. | g6q e6q c6q | d6h b5q | g5h. | a5h c6q | f6q c6q a5q | g5q. c6e e6q | c6q. f5e a5q';
    S.sec('前奏', 4, (x) => kit(x.chords('G | F | G | F')).mel('lead', 'rh. | rh. | rh. | rq g4e b4e d5e f5e'));
    S.sec('A', 8, (x) => kit(x.chords(A)).mel('lead', mA));
    S.sec("A'", 8, (x) => kit(x.chords(A2)).mel('lead', mA2));
    S.sec('B', 8, (x) => kit(x.chords('C | C | G | G | F | F | C | F'), '1 . 5').mel('lead', mB).counter('vc', { lo: 43, hi: 57, rh: 'h.', v: 0.42 }));
    S.sec("A''", 8, (x) => kit(x.chords(A2)).mel('lead', mA2).mel('vc', mA2, { tr: -12, v: 0.45 }));
    return S;
  },

  // 秋钓鱼大会：G 大调，马林巴唱，尼龙吉他，悠闲。
  fes_fishing() {
    const S = new Song('fes_fishing', { bpm: 96, loop: true, space: 'open', lufs: -19 });
    S.part('mar', 'marimba', { pan: 0.15, send: 0.25 }).part('gtr', 'nylon', { pan: -0.3, send: 0.15, vol: -4 }).part('bass', 'bass', { send: 0.05, vol: -10 })
      .part('sk', 'perc', { pan: 0.4, send: 0.1, vol: -20 }).part('fl', 'flute', { pan: -0.1, send: 0.3, vol: -6 });
    const A = 'G | Em | Am7 | D7 | G | Em | Am7 D7 | G', B = 'C | D | Bm | Em | C | D | G | D7';
    const mA = 'b5q. a5e g5q d5q | e5h. g5q | c6q. b5e a5q e5q | f#5h. a5q | g5q. a5e b5q d6q | e6h. d6q | c6q. b5e a5q f#5q | g5h. rq';
    const mB = 'e5q g5q c6q e6q | d6h. a5q | b5q. a5e f#5q d5q | e5h. rq | g5q. e5e c6q g5q | a5q. f#5e d5q a5q | b5q. a5e g5q b5q | c6h. rq';
    const acc = (x) => x.arp('gtr', 'b . 1 2 B . 2 1', { lo: 55, hi: 72, n: 3, v: 0.4 }).bass('bass', '1 - 5 -', { v: 0.55 }).drum('sk', 'shaker', 'x o o o', { step: 0.5, v: 0.4 });
    S.sec('A', 8, (x) => acc(x.chords(A)).mel('mar', mA));
    S.sec('B', 8, (x) => acc(x.chords(B)).mel('fl', mB).counter('mar', { lo: 67, hi: 79, rh: 'h h', v: 0.35 }));
    S.sec("A'", 8, (x) => acc(x.chords(A)).mel('mar', mA).counter('fl', { lo: 74, hi: 86, rh: 'w', v: 0.3 }));
    return S;
  },

  // 百鬼夜行祭：D 都节音阶 76，慢慢走的太鼓和拍子木，篠笛，笙的长音，琵琶，诡异里带着好玩。
  fes_parade() {
    const S = new Song('fes_parade', { bpm: 76, loop: true, space: 'temple', lufs: -19 });
    S.part('fue', 'fue', { pan: 0.08, send: 0.38 }).part('sho', 'sho', { send: 0.45, vol: -9 }).part('biwa', 'biwa', { pan: -0.25, send: 0.35, vol: -6 })
      .part('tk', 'perc', { send: 0.35, vol: -10 }).part('hy', 'perc', { pan: 0.3, send: 0.4, vol: -13 }).part('mk', 'perc', { pan: -0.3, send: 0.3, vol: -18 });
    const A = 'Dm | Ebmaj7 | Dm | Gm | Bb | Ebmaj7 | Gm | Dm', B = 'Gm | Dm | Ebmaj7 | Dm | Gm | Dm | Ebmaj7 | Dm';
    const mA = 'a5h. bb5q | g5h. eb5q | d5q. eb5e d5q a4q | bb4h. rq | d5q. g5e bb5q a5q | g5h eb5h | d5q. bb4e g4q bb4q | a4h. rq';
    const mB = 'bb5h. a5q | a5h. f5q | g5q. eb5e bb4h | a4w | g5h bb5h | a5h d5h | eb5q. d5e bb4q g4q | a4w';
    const walk = (x) => x.drum('tk', 'taiko', 'X . . . . . x .', { step: 0.5, v: 0.6 }).drum('mk', 'moku', '. . x . . . x .', { step: 0.5, v: 0.5 }).drum('hy', 'hyoshi', 'x . . . . . . . . . . . . . . .', { step: 0.5, v: 0.7 })
      .pad('sho', { lo: 62, hi: 77, n: 3, v: 0.3 }).arp('biwa', '0 . . . . . 1 .', { lo: 50, hi: 62, n: 2, v: 0.45 });
    S.sec('A', 8, (x) => walk(x.chords(A)).mel('fue', mA));
    S.sec('B', 8, (x) => walk(x.chords(B)).mel('biwa', mB, { v: 1.1 }).counter('fue', { lo: 74, hi: 86, rh: 'w', v: 0.3 }));
    S.sec("A'", 8, (x) => walk(x.chords(A)).mel('fue', mA).mel('biwa', mA, { tr: -12, v: 0.5 }));
    return S;
  },

  // 冬物产与工艺展：C 大调 84，钢片琴唱，筝，竖琴，安静。
  fes_craft() {
    const S = new Song('fes_craft', { bpm: 84, loop: true, space: 'hall', lufs: -20 });
    S.part('cel', 'celesta', { pan: 0.15, send: 0.38 }).part('koto', 'koto', { pan: 0.28, send: 0.32, vol: -2 }).part('harp', 'harp', { pan: -0.25, send: 0.35, vol: -5 })
      .part('str', 'strings', { send: 0.45, vol: -13 }).part('bass', 'bass', { send: 0.06, vol: -13 });
    const A = 'C | Am | F | G | C | Am | F G | C', B = 'Am | Em | F | C | Dm | G | Em | G7';
    const mA = 'e5q. g5e c6q g5q | a5h. e5q | f5q. a5e c6q a5q | g5h. rq | e6q. d6e c6q g5q | a5q. c6e e6q c6q | c6q. a5e b5q g5q | c6h. rq';
    const mB = 'c5q. e5e a5q e5q | b4h. g4q | a4q. c5e f5q c5q | e5h. rq | f5q. e5e d5q a4q | b4h d5h | e5q. g5e b5q g5q | f5h. rq';
    const hp = (x) => x.arp('harp', 'b 1 2 3 2 1 2 3', { lo: 55, hi: 72, n: 3, v: 0.36 }).bass('bass', '1 - - -', { v: 0.4 });
    S.sec('A', 8, (x) => hp(x.chords(A)).mel('cel', mA).pad('str', { lo: 55, hi: 71, v: 0.25 }));
    S.sec('B', 8, (x) => hp(x.chords(B)).mel('koto', mB).counter('cel', { lo: 76, hi: 88, rh: 'h h', v: 0.3 }));
    S.sec("A'", 8, (x) => hp(x.chords(A)).mel('cel', mA).mel('koto', mA, { tr: -12, v: 0.45 }).pad('str', { lo: 55, hi: 71, v: 0.27 }));
    return S;
  },

  // 岁末祈福祭：D 律音阶 60，筝唱，篳篥接，笙，铃；每四小节撞一下大钟。
  fes_yearend() {
    const S = new Song('fes_yearend', { bpm: 60, loop: true, space: 'temple', lufs: -20 });
    S.part('koto', 'koto', { pan: 0.2, send: 0.38 }).part('hi', 'hichiriki', { pan: -0.1, send: 0.42, vol: -2 }).part('sho', 'sho', { send: 0.45, vol: -7 })
      .part('su', 'perc', { pan: 0.35, send: 0.5, vol: -17 }).part('bell', 'perc', { send: 0.5, vol: -7 });
    const A = 'Dsus2 | Gsus2 | Dsus2 | Asus4 | G | Em7 | Asus4 | Dsus2', B = 'Gsus2 | Dsus2 | Em7 | Asus4 | Gsus2 | Dsus2 | Asus4 | Dsus2';
    const mA = 'd5h. e5q | g5h. e5q | a5q. g5e e5h | d5w | b4h. d5q | e5h g5h | a5h. e5q | d5w';
    const mB = 'g5h. a5q | a5h. e5q | e5q. d5e b4h | a4w | d5h. e5q | e5q. d5e a4h | d5h. e5q | d5w';
    S.sec('A', 8, (x) => bells(x.chords(A)).mel('koto', mA).pad('sho', { lo: 62, hi: 79, n: 4, v: 0.32 }).hit('su', 'suzu', 0, 0.6).hit('su', 'suzu', 16, 0.5));
    S.sec('B', 8, (x) => bells(x.chords(B)).mel('hi', mB).counter('koto', { lo: 62, hi: 74, rh: 'h h', v: 0.32 }).pad('sho', { lo: 62, hi: 79, n: 4, v: 0.3 }).hit('su', 'suzu', 0, 0.55));
    return S;
  },

  // 两社联合祭典（2026-11-11 重写，原创）：两座神社的神轿在广场会合，两边一唱一答，最后一起唱；庄重又欢腾。
  // 6/8（附点四分 104，按四分音符 156、每小节 3 拍写），降 E 大调；左边合唱（低声部“啊”）先唱两小节，右边筝答两小节（第二遍钟琴跟着），
  // 桥段两边一起唱、筝在下面流动；笙铺底、竖琴八分流动，大太鼓打每小节第一拍、桶胴太鼓轻重交替、铙钹点第三和第六个八分，每四小节撞一声大钟。
  fes_joint() {
    const S = new Song('fes_joint', { bpm: 156, meter: 3, loop: true, space: 'temple', lufs: -18.5, wet: 1.1 });
    S.part('lead', 'choir', { pan: -0.3, send: 0.35, vol: 2 }).part('lead2', 'koto', { pan: 0.3, send: 0.28, vol: 1 })
      .part('glk', 'glock', { pan: 0.35, send: 0.35, vol: -12 }).part('sho', 'sho', { send: 0.4, vol: -13 })
      .part('harp', 'harp', { pan: 0.15, send: 0.3, vol: -9 }).part('bass', 'bass', { send: 0.08, vol: -13 })
      .part('od', 'perc', { send: 0.3, vol: -13 }).part('ok', 'perc', { pan: -0.2, send: 0.2, vol: -14 })
      .part('cy', 'perc', { pan: 0.25, send: 0.25, vol: -18 }).part('bell', 'perc', { send: 0.45, vol: -10 });
    const kit = (x) => {
      x.drum('od', 'odaiko', 'X . . . . .', { step: 0.5, v: 0.7 }).drum('ok', 'okedo', '. . x . x o', { step: 0.5, v: 0.5 })
        .drum('cy', 'chan', '. . x . . x', { step: 0.5, v: 0.4 }).arp('harp', 'b 1 2 3 2 1', { step: 0.5, lo: 58, hi: 79, n: 3, v: 0.35 })
        .bass('bass', '1 - - 5 - -', { step: 0.5, len: 1.4, v: 0.6 }).pad('sho', { lo: 63, hi: 79, n: 4, v: 0.22 });
      for (let b = 0; b < x.len; b += 12) x.hit('bell', 'bonsho', b, 0.65);
      return x;
    };
    const A = 'Eb | Cm | Bb | Eb | Cm | Ab | Bb | Eb';
    const call1 = 'bb4q. eb5q. | g5q f5e eb5q.', ans1 = 'd5e f5e bb5e ab5q f5e | g5q. rq.';
    const call2 = 'c5q. g5q. | ab5q bb5e c6q.', ans2 = 'd6e bb5e f5e ab5q c6e | eb6q. rq.';
    const callAnswer = (x, glk) => {
      x.mel('lead', call1, { tr: -12 }).mel('lead2', ans1, { at: 6 }).mel('lead', call2, { at: 12, tr: -12 }).mel('lead2', ans2, { at: 18 });
      if (glk) x.mel('glk', ans1, { at: 6, tr: 12, v: 0.5 }).mel('glk', ans2, { at: 18, tr: 12, v: 0.5 });
      return x;
    };
    const mB = 'c6q. bb5q. | d6q. f6q. | d6q. bb5q. | c6q. g5q. | ab5q. c6q. | bb5q. f5q. | g5q. c6e bb5e g5e | eb5q. rq.';
    const mC = 'g5e ab5e g5e eb5q c5e | eb5q. ab5q. | g5e bb5e g5e eb5q bb4e | d5q. f5q. | g5e ab5e c6e eb6q c6e | ab5q. c6q. | bb5e f5e d5e f5q bb5e | f5q. rq.';
    S.sec('前奏', 4, (x) => kit(x.chords('Eb | Ab | Eb | Bb')).sparkle('glk', [3, 5, 7, 10, 0], { n: 4, lo: 79, hi: 91, v: 0.35 }));
    S.sec('A', 8, (x) => callAnswer(kit(x.chords(A)), false));
    S.sec("A'", 8, (x) => callAnswer(kit(x.chords(A)), true));
    S.sec('B', 8, (x) => kit(x.chords('Ab | Bb | Gm | Cm | Fm | Bb | Eb | Eb')).mel('lead', mB, { tr: -12 })
      .arp('lead2', '1 2 3 4 3 2', { step: 0.5, lo: 67, hi: 86, n: 4, v: 0.3 }));
    S.sec('C', 8, (x) => kit(x.chords('Cm | Ab | Eb | Bb | Cm | Ab | Bb | Bb')).mel('lead2', mC));
    S.sec("A''", 8, (x) => callAnswer(kit(x.chords(A)), true).roll('ok', 'okedo', 21, 3, { v0: 0.3, v1: 0.9, step: 0.25 }));
    return S;
  },
};

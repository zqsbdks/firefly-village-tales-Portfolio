// 全部 BGM 的 ACE-Step 生成清单（2026-11-12，声音会话）：写 F:/AI-Tools/ace_out/all_bgm/list.json，并把现在每首的 WAV 拷到 now/<id>.wav。
import fs from 'node:fs';
import path from 'node:path';
const man = JSON.parse(fs.readFileSync('assets/audio/audio_manifest.json', 'utf8'));
const TAIL = ' Instrumental only, no vocals, loops seamlessly, original composition.';
// [id, 中文名, 英文描述, 速度, 调, 秒数]
const L = [
  ['title', '标题曲', 'Main theme of a cozy Japanese countryside farming game: noble, nostalgic and hopeful melody carried first by a solo flute, then shakuhachi and warm strings, over arpeggiated piano, soft koto sparkles and wind-chime bells; the middle section lifts with a string-section melody and distant deep taiko drum hits; warm, homesick, cinematic but intimate', 80, 'D major', 120],
  ['op_title', '开场第三段（标题曲剪辑，到村口）', 'Arrival at a quiet mountain village at dawn: soft piano arpeggios and bells intro, a gentle flute melody over warm strings and bass, quiet and moving, swelling to a hopeful climax with strings, high flute and a deep taiko, then settling softly on a held chord', 80, 'D major', 40],
  ['op_city', '开场第一段·城里', 'Lonely solo piano piece for a rainy city night, slow and muffled, sparse left hand, sad and tired in E minor, then in the last third turning warm and hopeful in G major, ending on an unresolved suspended chord', 80, 'E minor', 36],
  ['op_journey', '开场第二段·旅程', 'Light travelling music for a long journey by plane, express train, little diesel train and mountain bus: bright steel-string acoustic guitar strumming, strings join, then harmonica melody, then soft bass, shaker and glockenspiel, hopeful and forward moving, getting quieter at the end as the last bus arrives', 104, 'G major', 32],
  ['spring_a', '春·白天一', 'Spring daytime in a peaceful Japanese countryside village: fingerpicked acoustic guitar and a light wooden flute play a hopeful flowing melody, soft marimba and pizzicato strings, birdsong feeling, fresh and cheerful, cherry blossoms in the breeze', 96, 'D major', 120],
  ['spring_b', '春·白天二', 'Gentle spring morning walk through rice-field paths: soft piano, shakuhachi and flute trading a pentatonic melody, celesta and harp sparkles, light string pad, calm, airy and slightly dreamy, unhurried', 84, 'F major', 120],
  ['spring_eve', '春·傍晚', 'Spring evening at golden hour, warm nylon-string guitar arpeggios, a tender cello melody, soft piano and glockenspiel, relaxed and a little wistful, slow walk home', 96, 'G major', 100],
  ['summer_a', '夏·白天一', 'Summer daytime on a sunny farm by the sea: bright ukulele and steel-string guitar strumming, playful glockenspiel melody, light hand percussion and shaker, relaxed lazy afternoon heat, carefree and sunny', 104, 'G major', 120],
  ['summer_b', '夏·白天二', 'Lazy summer afternoon: vibraphone and flute playing a breezy melody over nylon guitar and walking bass, soft strings, light brushed percussion, cool shade and iced tea feeling, relaxed swing', 84, 'Eb major', 110],
  ['summer_eve', '夏·傍晚', 'Summer dusk with cicadas fading: shakuhachi and koto in a calm A minor pentatonic melody, soft cello and strings, quiet taiko heartbeat, nostalgic and peaceful, a festival is far away', 72, 'A minor', 100],
  ['autumn_a', '秋·白天一', 'Autumn daytime harvest in the countryside: warm nylon guitar and clarinet melody, gentle accordion and soft upright bass, slightly nostalgic and cozy, golden fields and falling maple leaves, contented and mellow', 88, 'F major', 120],
  ['autumn_b', '秋·白天二', 'Quiet autumn reflection: warm felt piano and cello in A minor, soft koto plucks, string pad, slow and tender, rustling leaves and cool air, contemplative', 60, 'A minor', 110],
  ['autumn_eve', '秋·傍晚', 'Autumn sunset: solo violin with harp arpeggios and soft flute over a gentle string pad and bass, melancholic but warm, slow, golden light', 66, 'F major', 90],
  ['winter_a', '冬·白天一', 'Winter daytime in a snowy quiet village: soft felt piano and celesta play a tender calm melody, warm string pad and gentle music box sparkle, peaceful and introspective, snow falling softly', 72, 'D minor', 120],
  ['winter_b', '冬·白天二', 'Still winter day: shakuhachi and koto in A minor with a sustained sho mouth-organ drone, sparse soft percussion, very slow and spacious, frozen pond and breath in the cold air', 60, 'A minor', 110],
  ['winter_eve', '冬·傍晚', 'Winter evening by the fireplace: small pipe-organ chords, glockenspiel and celesta bells over warm bass, slow and cozy, Christmas-lights glow without being a carol', 66, 'Bb major', 90],
  ['night_warm', '春夏夜', 'Warm summer night under stars: ocarina and harp melody with soft vibraphone and celesta sparkles over a string pad, dreamy, calm, fireflies drifting', 64, 'Eb major', 110],
  ['night_cool', '秋冬夜', 'Cold clear autumn-winter night: slow solo piano in F# minor with a thin string pad and low cello, lonely but peaceful, stars and moonlight', 60, 'F# minor', 110],
  ['rain_a', '雨天一', 'Rainy day in a village: soft piano with a warm string section, slow gentle melody in F major, droplets feeling, cozy indoors, melancholic but comforting', 76, 'F major', 110],
  ['rain_b', '雨天二', 'Misty rain over rice terraces: koto and shakuhachi with cello, D minor, sparse and spacious, quiet pizzicato droplets, serene', 70, 'D minor', 110],
  ['snow', '雪天', 'Snowfall: celesta, glockenspiel and harp in sparkling slow melody, soft strings and woodwind pad, hushed and magical, gentle bell-like percussion, silent white world', 66, 'E major', 110],
  ['village', '村中心·镇上', 'Cheerful village market-street theme: accordion and clarinet play a bouncy folksy melody, steel-string guitar strumming, glockenspiel, walking bass and light brushed drums, busy friendly small town, warm and playful', 104, 'Bb major', 100],
  ['beach', '海边', 'Relaxed seaside: Hawaiian slide guitar and ukulele, marimba melody, soft bass and shaker, easy island breeze, sunny and carefree', 92, 'E major', 110],
  ['forest', '森林', 'Deep green forest walk: recorder and kalimba trading a playful woodland melody, plucked koto, pizzicato strings and soft bass, light percussion like footsteps, curious and mysterious but friendly', 88, 'E minor', 110],
  ['lake', '湖边', 'Calm lakeside at morning mist: flute and harp over a soft string section, celesta twinkles on the water, D major, slow, serene and spacious', 72, 'D major', 110],
  ['shrine', '神社', 'Solemn Shinto shrine grounds: sho mouth organ chords, hichiriki and fue flute melody in a Japanese pentatonic mode, sparse koto, soft temple drum and bell, sacred, quiet and dignified, very slow', 58, 'D major', 110],
  ['onsen', '温泉', 'Relaxing hot spring: koto, shakuhachi and shamisen playing a laid-back warm melody, soft bass, steam rising, easy and cozy, gentle Japanese lounge feeling', 70, 'C major', 110],
  ['mystery', '神秘（地下河、御岳夜里）', 'Mysterious ancient place: biwa plucks, wordless choir pad, sho drone and vibraphone, slow A minor, suspended and awe-inspiring, quiet reverb space, a hint of something old waking up', 56, 'A minor', 100],
  ['mine', '九曲旧矿', 'Old mine exploration: marimba and kalimba playing a curious bouncing riff, clarinet, pizzicato cello and light percussion like pickaxe taps, D minor, adventurous but not scary, steady walking pulse', 84, 'D minor', 100],
  ['mine_deep', '矿洞深处', 'Deep underground cave: low cello and biwa, dark choir pad, slow deep percussion, C# minor, echoing, tense and heavy atmosphere with sparse notes', 70, 'C# minor', 100],
  ['trial', '试炼之窟', 'Trial dungeon with rising tension: driving shamisen riff and urgent fue flute, rolling taiko and wood percussion, A minor, fast pulse, determined and dangerous but still Japanese folk-flavored', 120, 'A minor', 100],
  ['home', '家里', 'Cozy home interior: gentle nylon guitar and soft piano with a warm flute melody and round bass, relaxed and safe, tea-time, F major', 76, 'F major', 100],
  ['shop', '商店', 'Cheerful shop interior: vibraphone and piano with walking bass and light brushed drums, upbeat jazzy small-shop vibe, D minor turning bright, friendly', 108, 'D minor', 100],
  ['fishing', '钓鱼', 'Relaxed fishing at the pond: marimba and nylon guitar with pizzicato bass and soft shaker, patient waiting feeling with gaps in the melody, G major, easygoing', 100, 'G major', 100],
  ['heart', '好感剧情', 'Tender romantic story scene: solo piano and flute with a gentle string section, A major, warm and slightly bittersweet, slow, heart-warming', 72, 'A major', 100],
  ['sad', '悲伤剧情', 'Sad farewell scene: solo cello and soft piano, sparse koto notes, string pad, A minor, slow and heavy-hearted, quiet and tearful', 60, 'A minor', 100],
  ['tense', '紧张剧情', 'Tense story moment: staccato low cello ostinato, taiko heartbeat, dissonant sustained flute and string section, C minor, uneasy and suspenseful, building', 96, 'C minor', 100],
  ['festival', '通用节日', 'General Japanese festival day: ocarina and koto melody over ukulele strumming, bouncing bass and festive hand percussion, C major, cheerful and bright, lanterns and food stalls', 104, 'C major', 110],
  ['fes_circus', '马戏团', 'Whimsical traveling circus: xylophone and accordion waltz-like oom-pah march, glockenspiel flourishes, bouncy bass and snare, C major, playful and slightly silly', 120, 'C major', 100],
  ['fes_stamp', '盖章赛', 'Stamp-rally fair: recorder and nylon guitar in a skipping melody, light percussion with tick-tock woodblocks, glockenspiel, G major, busy and cheerful', 108, 'G major', 100],
  ['fes_bugcup', '斗虫大会会场', 'Bug-fighting tournament arena atmosphere (not the fight itself): clarinet melody with accordion chords, pizzicato strings, glockenspiel and snare rolls, Bb major, excited crowd energy, sporty and proud', 112, 'Bb major', 100],
  ['fes_fireworks', '烟花大会', 'Summer fireworks night: fue flute and shamisen with deep taiko, koto sparkles like bursts, Bb major, festive but wistful, slowly building to joyful', 96, 'Bb major', 100],
  ['fes_boat', '船祭', 'Harbor boat festival: fue flute and shamisen with steady rolling taiko like oars and waves, F major, slow solemn-joyful sea shanty feeling', 66, 'F major', 100],
  ['fes_harvest', '丰收祭', 'Harvest festival hoedown: lively fiddle and cello, steel-string guitar strumming, church-style organ, stomping drums and bass, G major, folk dance energy, joyful and fast', 126, 'G major', 100],
  ['fes_fishing', '钓鱼大会', 'Fishing tournament day: marimba, nylon guitar and flute, upbeat but relaxed, steady drums, G major, sunny and competitive friendly', 96, 'G major', 100],
  ['fes_parade', '百鬼夜行', 'Night parade of spirits and lanterns: fue flute, sho and biwa, slow eerie march with soft drums, G minor, playful-spooky, paper lanterns glowing in a procession', 76, 'G minor', 100],
  ['fes_craft', '工艺展', 'Craft fair: celesta, koto and harp with soft strings and bass, C major, delicate and refined, quiet pride of handmade things', 84, 'C major', 100],
  ['fes_yearend', '岁末祈福祭', 'Year-end blessing ceremony at midnight: koto, hichiriki and sho, very slow, D major, sacred and calm with soft temple bell and drum, hopeful for the new year', 60, 'D major', 100],
  ['fes_joint', '两社联合祭典（终盘）', 'Grand finale of a village festival, triumphant and emotional: wordless choir, koto, glockenspiel and sho, harp, powerful drums and bass, Eb major, fast majestic celebration building to a big climax', 156, 'Eb major', 110],
  ['battle_prac', '斗虫·练习', 'Friendly practice bug-battle: bouncy square-wave chiptune-flavored lead, xylophone and pizzicato strings, punchy synth bass and drums, A minor, fast 150 bpm, energetic and light-hearted, driving octave bass', 150, 'A minor', 90],
  ['bt_field', '斗虫·田野（村民切磋）', 'Energetic field duel theme with strong battle feel: very fast 4/4, driving eighth-note octave-jumping synth bass pushing forward, snare on beats 2 and 4, constant sixteenth hi-hats, bright square-wave and flute melody with koto stabs, A minor with rising key change in the second half, heroic and fun', 156, 'A minor', 90],
  ['bt_field_hot', '斗虫·田野（激战）', 'Urgent final-phase version of a field duel theme: faster, key raised, denser bass and drum fills, bright square-wave and flute lead with koto and stabs, tense and heroic, relentless forward drive', 166, 'Bb minor', 90],
  ['bt_water', '斗虫·水边', 'Fast duel by the water: pulse-wave lead and marimba riffs with harp glissandi, strings stabs, driving synth bass, D minor, flowing but aggressive, splashing energy, snare on 2 and 4', 152, 'D minor', 90],
  ['bt_water_hot', '斗虫·水边（激战）', 'Climactic version of a water-side duel theme, faster with raised key, rushing marimba and harp runs, strings stabs, thunderous bass and drum fills, desperate and exciting', 162, 'Eb minor', 90],
  ['bt_forest', '斗虫·森林', 'Forest duel with heavy brass: bold trumpet-like brass melody, shakuhachi and shamisen accents, rolling driving octave bass and tight drums, E minor, wild and fast, dark green aggression, key lifts in the second half', 160, 'E minor', 90],
  ['bt_forest_hot', '斗虫·森林（激战）', 'Final-phase forest duel: faster, key up a semitone, brass lead more urgent, shamisen riffs, denser bass and drum fills, frantic', 170, 'F minor', 90],
  ['bt_cave', '斗虫·洞窟', 'Dark cave duel: powerful low brass melody, wordless choir hits, biwa and organ stabs, relentless low synth bass and heavy drums, C minor, dangerous and heavy, fast', 150, 'C minor', 90],
  ['bt_cave_hot', '斗虫·洞窟（激战）', 'Desperate climax of a cave duel: faster, raised key, brass screaming over choir and organ, thundering bass and drum fills, apocalyptic energy', 162, 'C# minor', 90],
  ['bt_hall', '斗虫·斗虫馆', 'Arena hall duel theme, heroic and fast: trumpet brass lead with string section runs and violin, driving octave bass, snare on 2 and 4, crash cymbals, G minor, triumphant dramatic tournament energy, key change up in the middle', 164, 'G minor', 90],
  ['bt_hall_hot', '斗虫·斗虫馆（激战）', 'Climax version of arena hall duel: faster, higher key, brass and strings at full power, dense drums with fills, intense', 174, 'Ab minor', 90],
  ['bt_fest', '斗虫·夏斗虫大会', 'Festival tournament duel: bright trumpet brass, fue flute, xylophone and accordion chords, driving bass and festive snare rolls, F minor, fast and fiery but celebratory', 168, 'F minor', 90],
  ['bt_fest_hot', '斗虫·夏斗虫大会（激战）', 'Final-phase festival duel: faster, raised key, blazing brass and xylophone, accordion stabs, frantic drums', 176, 'F# minor', 90],
  ['bt_final', '斗虫·大会决赛', 'Grand final duel, the most epic battle theme: layered sawtooth lead and square wave with brass stabs and string section, huge driving octave bass, pounding drums with crashes, Bb minor, 170 bpm, heroic, dramatic and emotional, key lifts to climax', 170, 'Bb minor', 90],
  ['bt_final_hot', '斗虫·大会决赛（激战）', 'Last-stand version of the grand final duel: faster, key up, everything louder, sawtooth and brass lead screaming, relentless drums with fills', 180, 'B minor', 90],
  ['bt_boss', '斗虫·强敌', 'Boss duel against a mighty rival: heavy brass fanfare, church organ and string section, menacing yet heroic, driving heavy bass and big toms, C# minor, powerful and ominous, fast', 150, 'C# minor', 90],
  ['bt_boss_hot', '斗虫·强敌（激战）', 'Boss duel final phase: faster, key up, brass and organ at maximum intensity, relentless drums and bass, desperate', 164, 'D minor', 90],
];
// 主管更正（2026-11-12）：只要斗虫相关的曲子（bt_*、battle_prac、fes_bugcup）；激战版和普通版同一主题，更快更满
const KEEP = (id) => /^bt_/.test(id) || id === 'battle_prac' || id === 'fes_bugcup';
for (let i = L.length - 1; i >= 0; i--) if (!KEEP(L[i][0])) L.splice(i, 1);
for (const e of L) if (/_hot$/.test(e[0])) { const base = L.find((x) => x[0] === e[0].replace(/_hot$/, '')); e[2] = 'Faster, fuller and higher-key final-phase version of the SAME theme as the normal version (same melody, same instruments, same feel; only more urgent): ' + e[2] + ' Paired with: ' + (base ? base[2] : ''); }
const ids = Object.keys(man.music).filter(KEEP);
const missing = ids.filter((i) => !L.some((x) => x[0] === i)), extra = L.filter((x) => !ids.includes(x[0])).map((x) => x[0]);
console.log('清单外的曲子：', missing.join(',') || '无', '；清单里多的：', extra.join(',') || '无');
const OUT = 'F:/AI-Tools/ace_out/all_bgm';
fs.mkdirSync(path.join(OUT, 'now'), { recursive: true });
const list = L.map(([id, name, cap, bpm, key, dur]) => ({ id, name, caption: cap + '.' + TAIL, bpm, key, duration: dur }));
fs.writeFileSync(path.join(OUT, 'list.json'), JSON.stringify(list, null, 1));
let n = 0;
for (const id of ids) { const src = `.test_runs/audio_wav/music/${id}.wav`; if (fs.existsSync(src)) { fs.copyFileSync(src, path.join(OUT, 'now', id + '.wav')); n++; } else console.log('没有 WAV：', id); }
console.log('写了 ' + list.length + ' 首的清单，拷了 ' + n + ' 个 WAV');

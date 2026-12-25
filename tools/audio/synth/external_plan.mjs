// 音效换真实录音素材的清单（2026-11-12，用户定：代码合成听着假、和画面对不上的，都换成真实录音；全部 CC0）。
// 这份既是 external.mjs 注册用的数据，也是 docs/systems/音效替换清单.md 的来源（tools/audio/external/make_list.mjs 生成）。
// 来源记号：kri＝Kenney RPG Audio、kim＝Kenney Impact Sounds、kui＝Kenney Interface Sounds、oga:<页面名>/<相对路径，不带扩展名>＝OpenGameArt 的 CC0 页面。
// 每项：[编号, 来源文件们, 响度目标（0.4 秒最响的 LUFS，档位见 loudness_check.mjs）, 选项]
//   选项：rates 变速版本（每个速度一个变体）、rate 整体变速、slice [起, 止] 秒、lp 低通 Hz（远处的声音）。
// 来源文件有几个就做几个变体（编号_0、_1…，播放时轮着挑）；只有一个就用原编号。原来合成的同编号和 _1～_3 变体删掉。
// 一条计划里用到的全部来源记号（主来源、mix、combos 的各层）
export const allTokens = ([, srcs, , o = {}]) => [...srcs, ...(o.mix || []).map((m) => m[0]), ...(o.combos || []).flat().map((l) => l[0])];
export const UI_SOFT = -31, UI_LOUD = -26, WORK = -24, BIG = -16, ANIMAL = -20, BATTLE = -20;

const sw = (n) => `oga:swishes-sound-pack/swishes/swishes/swish-${n}`;
const tiny = (n) => `oga:fantasy-sound-effects-tinysized-sfx/tinysized/sfx-cc0/${n}`;
const more = (d, n) => `oga:202-more-sound-effects/MoreSounds/${d}/${n}`;
const splash = (n) => `oga:6-short-water-splashes/ezwa-water_splash/ezwa-water_splash/water_splash-0${n}`;
const crunch = (n) => `oga:7-eating-crunches/crunch_-_tito/crunch.${n}`;
const brk = (n) => `oga:5-break-crunch-impacts/independent_nu_ljudbank-break_crunch_impact/impcrunch/impactcrunch0${n}.mp3`;
const ws = (n) => `oga:68-workshop-sounds/workshop/workshop/workshop - ${n}`;
const rustle = (n) => `oga:20-rustles-dry-leaves/qubodup-rustle/rustle/rustle${String(n).padStart(2, '0')}`;
const squish = (n) => `oga:8-wet-squish-slurp-impacts/independent_nu_ljudbank-wet_squish_slurp_impacts/impsplat/impactsplat0${n}.mp3`;
const kimv = (name, ks) => ks.map((k) => `kim:${name}_00${k}`);

export const PLAN = [
  // ---------- 界面（Kenney Interface Sounds）----------
  ['ui_click', ['kui:click_001', 'kui:click_002', 'kui:click_003'], UI_SOFT],
  ['ui_hover', ['kui:tick_001', 'kui:tick_002'], UI_SOFT],
  ['ui_open', ['kui:open_001', 'kui:open_002'], UI_SOFT],
  ['ui_close', ['kui:close_001', 'kui:close_002'], UI_SOFT],
  ['ui_page', ['kri:bookFlip1', 'kri:bookFlip2', 'kri:bookFlip3'], UI_SOFT],
  ['ui_confirm', ['kui:confirmation_002', 'kui:confirmation_004'], UI_LOUD],
  ['ui_error', ['kui:error_004', 'kui:error_001'], UI_SOFT],
  ['ui_coin', ['kri:handleCoins', 'kri:handleCoins2'], UI_LOUD],
  ['ui_notify', ['kui:bong_001'], UI_LOUD],
  ['dialog_blip', ['kui:tick_004'], UI_SOFT],
  ['dialog_next', ['kui:select_008'], UI_SOFT],
  ['scene_change', ['kui:scroll_001'], WORK],
  // ---------- 干活、采集 ----------
  ['hoe_dig', ['oga:shovel-sound/shovel'], WORK, { rates: [1, 0.94, 1.07] }],
  ['seed_sow', ['kri:handleSmallLeather', 'kri:handleSmallLeather2', tiny('cloth-pouch-shake-01')], WORK],
  ['water_pour', [tiny('water-pour-01'), 'fs:fs_浇水壶_121201@0.03-0.4'], WORK],
  ['water_refill', [tiny('water-vial-fill-01'), splash(4)], WORK],
  ['harvest_pop', kimv('impactSoft_medium', [0, 2, 4]), WORK, { rate: 1.25 }],
  // 浇水：出水那一帧起放 water_pour（倒水开头），水流声 water_stream（雨声低通：水落在泥土和叶子上的沙沙）垫着，收壶时停（audio_manager.gd 的 pour_start）
  ['water_stream', ['fs:fs_浇水壶_516257'], WORK, { slice: [0.03, 0.62], loop: 0.12 }],
  ['fertilize', ['kri:cloth1', 'kri:cloth3', 'kri:clothBelt'], WORK],
  ['grass_cut', [tiny('scissors-close-01'), 'kri:knifeSlice', 'kri:knifeSlice2'], WORK],
  ['tool_swing', [sw(1), sw(3), sw(5)], WORK],
  // 镰刀破风声（2026-11-14 用户：镰刀像星露谷那样快速往前一划、有破风声）：最亮的短嗖声叠一段长一点的，都放慢一点让声音长、厚，比挥斧镐的风声响一档
  ['scythe_swish', [], WORK + 6, { combos: [
    [[sw(9), 0, 0, 0.78], [sw(13), 0.015, -1, 0.85]],
    [[sw(1), 0, 0, 0.78], [sw(10), 0.015, -1, 0.85]],
    [[sw(9), 0, 0, 0.72], [sw(11), 0.015, -2, 0.9]]] }],
  ['net_swing', [sw(6), sw(8), sw(9)], WORK],
  ['item_pickup', ['kri:cloth2', 'kri:cloth4', tiny('plastic-bag-pickup-01')], WORK],
  // 捡东西的“啵”（2026-11-17 用户：捡东西的音效太普通了）：水滴声变快当“啵”的底，再按物品类别叠一层质感；
  // 每类三个变体轮着放，连着捡时 audio_manager.gd 的 pickup_pop 把音高一个比一个抬一点。
  ['pick_light', [], WORK, { combos: [
    [[tiny('water-drop-01'), 0, 0, 1.45], [rustle(1) + '@0-0.16', 0.0, -9, 1.2]],
    [[tiny('water-drop-02'), 0, 0, 1.5], [rustle(5) + '@0-0.16', 0.0, -9, 1.2]],
    [[tiny('water-drop-03'), 0, 0, 1.4], [rustle(9) + '@0-0.16', 0.0, -9, 1.2]]] }],
  ['pick_wood', [], WORK, { combos: [
    [['kim:impactWood_light_000', 0, 0, 1.25], [tiny('water-drop-01'), 0.0, -7, 1.3]],
    [['kim:impactWood_light_001', 0, 0, 1.2], [tiny('water-drop-02'), 0.0, -7, 1.3]],
    [['kim:impactWood_light_002', 0, 0, 1.3], [tiny('water-drop-03'), 0.0, -7, 1.3]]] }],
  ['pick_stone', [], WORK, { combos: [
    [['kim:impactMining_000@0-0.25', 0, 0, 1.15], [tiny('water-drop-01'), 0.0, -9, 0.95]],
    [['kim:impactMining_002@0-0.25', 0, 0, 1.1], [tiny('water-drop-02'), 0.0, -9, 0.95]],
    [['kim:impactGeneric_light_000', 0, 0, 1.0], [tiny('water-drop-03'), 0.0, -9, 0.95]]] }],
  ['pick_bug', [], WORK - 2, { combos: [
    [['kri:cloth2@0-0.18', 0, -2, 1.35], [tiny('water-drop-02'), 0.0, -3, 1.7]],
    [['kri:cloth4@0-0.18', 0, -2, 1.35], [tiny('water-drop-03'), 0.0, -3, 1.75]],
    [['kri:cloth2@0-0.18', 0, -2, 1.45], [tiny('water-drop-01'), 0.0, -3, 1.65]]] }],
  ['pick_fish', [], WORK, { combos: [
    [[squish(2) + '@0-0.2', 0, 0, 1.3], [tiny('water-drop-01'), 0.0, -3, 1.15]],
    [[squish(4) + '@0-0.2', 0, 0, 1.3], [tiny('water-drop-02'), 0.0, -3, 1.15]],
    [[squish(6) + '@0-0.2', 0, 0, 1.35], [tiny('water-drop-03'), 0.0, -3, 1.1]]] }],
  ['pick_item', [], WORK, { combos: [
    [[tiny('water-drop-01'), 0, 0, 1.25], ['kri:cloth4@0-0.15', 0.0, -8, 1.2]],
    [[tiny('water-drop-02'), 0, 0, 1.3], ['kri:cloth2@0-0.15', 0.0, -8, 1.2]],
    [[tiny('water-drop-03'), 0, 0, 1.2], ['kri:handleSmallLeather@0-0.15', 0.0, -8, 1.2]]] }],
  ['item_place', kimv('impactSoft_heavy', [0, 1]), UI_LOUD],
  ['tree_fall', ['oga:tree-chop-fall-thud/chop-tree-fall'], BIG],
  ['stump_break', kimv('impactPlank_medium', [0, 1, 2]), WORK],
  ['stone_break', [brk(1), brk(2), brk(3)], WORK],
  ['ore_break', [brk(4), brk(5), 'kim:impactMetal_heavy_001'], WORK],
  ['stone_lift', kimv('impactPlate_heavy', [0, 2]), UI_LOUD],
  ['leaves_rustle', [rustle(1), rustle(5), rustle(9)], WORK],
  ['grass_rustle', [rustle(2), rustle(6), rustle(12)], WORK],
  // ---------- 水、钓鱼 ----------
  ['puddle_splash', [splash(2), splash(5)], WORK],
  ['splash', [splash(1), splash(6)], WORK],
  ['rod_cast', [sw(2), sw(10)], UI_LOUD],
  ['fish_cast', [sw(12), sw(4)], UI_LOUD],
  ['reel', ['kri:metalClick'], UI_LOUD],
  ['fish_reel', ['kri:metalClick'], UI_LOUD],
  ['fish_plop', ['oga:skippy-fish-water-sound-collection/waterReentry', tiny('water-drop-01')], WORK],
  ['fish_nibble', [tiny('water-drop-02'), tiny('water-drop-03')], UI_LOUD],
  ['fish_bite', [splash(2), splash(3)], WORK],
  ['fish_strain', ['kri:creak1', 'kri:creak2', 'kri:creak3'], UI_LOUD],  // 2026-11-14 钓鱼手感：竿嘎吱做 3 个变体轮换
  ['fish_snap', ['kri:metalLatch'], UI_LOUD],
  ['fish_out', [splash(4)], WORK],
  ['fish_whip', [sw(7), sw(11)], UI_LOUD],
  ['fish_thrash', [splash(5), splash(3)], WORK],
  ['bug_catch', ['kri:handleSmallLeather2', 'kri:cloth4'], WORK],
  ['bug_escape', [sw(13), sw(12)], UI_LOUD],
  // ---------- 门、箱子、物件 ----------
  ['door_open', ['kri:doorOpen_1', 'kri:doorOpen_2'], WORK],
  ['door_close', ['kri:doorClose_1', 'kri:doorClose_2', 'kri:doorClose_3', 'kri:doorClose_4'], WORK],
  ['door_knock', kimv('impactWood_light', [0, 1, 2]), WORK],
  ['chest_open', ['kri:creak3', tiny('drawer-open-01')], WORK],
  ['chest_close', [tiny('drawer-close-01'), 'kim:impactWood_medium_001'], WORK],
  ['mine_ladder', kimv('impactMetal_light', [0, 1, 2]), WORK],
  ['mail_arrive', ['kri:bookPlace1', 'kri:bookPlace2'], WORK],
  ['letter_open', ['kri:bookOpen', tiny('cover-paper-tear-01')], WORK],
  ['stamp', kimv('impactSoft_medium', [1]), WORK],
  ['rubber_stamp', kimv('impactSoft_medium', [1, 2, 3]), WORK],
  ['paper_drop', [tiny('plastic-bag-drop-01'), 'kri:bookPlace3'], WORK],
  ['paper_rustle', [tiny('book-page-01'), tiny('book-page-02'), tiny('cover-paper-tear-02')], WORK],
  ['drawer_open', [tiny('drawer-open-01')], WORK],
  ['door_far', ['kri:doorClose_3'], WORK, { lp: 1800, gainDb: -1 }],
  ['gate_creak', ['kri:creak1', 'kri:creak3'], WORK],
  ['suitcase_zip', [tiny('compressed-air-spray-01')], WORK],
  ['faint', kimv('impactSoft_heavy', [2, 4]), WORK],
  // ---------- 吃喝、做饭、做东西 ----------
  ['eat_crunch', [crunch(2), crunch(3), crunch(5)], WORK],
  ['drink_gulp', [more('Drink', 'Drink_01'), more('Drink', 'Drink_03'), more('Drink', 'Drink_05')], WORK],
  // 吃东西（2026-11-13，美术会话的吃东西动作要“咬一口”“吞下”两个时间点）：按食物类型挑咬一口的声音——生的蔬果脆（苹果切、嚼脆的）、做好的料理面包软（湿软的嚼）、喝的一小口；吞下“咕嘟”；吃完回体力一声轻快提示
  // 重做（2026-11-13 用户：原来的像切菜）：吃＝嘴里嚼的“咔、咔、咔”连着三下（短、脆、带嘴里的闷感，间隔约 0.22～0.25 秒，每下音高略有起伏），
  // 用 7 Eating Crunches 里每个文件里的一下“咬”（单下，嚼脆的真实录音）三个拼一组，低通出嘴里的闷感；生蔬果更脆（高频多），料理软一点（低通低、再叠一点湿软的 squish）；
  // 喝＝“咕咚、咕咚、咕咚”三口吞咽，约 0.3 秒一口，每口带一点液体的声音（滴水）；吞下 swallow 只在吃（嚼完三下）后接一声轻的。
  ['bite_crisp', [], WORK, { lp: 6500, combos: [
    [[crunch(3) + '@0.16-0.5', 0, 0, 1.0], [crunch(5) + '@0.28-0.6', 0.23, -1, 0.95], [crunch(6) + '@0.13-0.5', 0.47, -1.5, 1.07]],
    [[crunch(4) + '@0.1-0.4', 0, 0, 1.05], [crunch(2) + '@0.37-0.72', 0.22, -1, 0.95], [crunch(7) + '@0.14-0.5', 0.46, -2, 1.0]],
    [[crunch(6) + '@0.13-0.5', 0, 0, 0.97], [crunch(3) + '@0.16-0.5', 0.24, -1, 1.06], [crunch(4) + '@0.1-0.4', 0.47, -1.5, 0.93]]] }],
  ['bite_soft', [], WORK, { lp: 2600, combos: [
    [[crunch(3) + '@0.16-0.5', 0, -2, 0.88], [squish(2), 0.02, -9, 1.2], [crunch(5) + '@0.28-0.6', 0.25, -3, 0.84], [crunch(6) + '@0.13-0.5', 0.5, -3, 0.9]],
    [[crunch(4) + '@0.1-0.4', 0, -2, 0.9], [crunch(2) + '@0.37-0.72', 0.25, -3, 0.86], [squish(4), 0.27, -9, 1.2], [crunch(7) + '@0.14-0.5', 0.5, -3, 0.82]],
    [[crunch(6) + '@0.13-0.5', 0, -2, 0.86], [crunch(3) + '@0.16-0.5', 0.24, -3, 0.9], [crunch(4) + '@0.1-0.4', 0.49, -3, 0.84], [squish(6), 0.5, -9, 1.2]]] }],
  ['bite_drink', [], WORK, { combos: [
    [[more('Drink', 'Drink_01'), 0, 0, 1.0], [tiny('water-drop-01'), 0.0, -9, 1], [more('Drink', 'Drink_02'), 0.3, -1, 0.95], [tiny('water-drop-02'), 0.3, -9, 1], [more('Drink', 'Drink_03'), 0.62, -1.5, 1.06], [tiny('water-drop-03'), 0.62, -9, 1]],
    [[more('Drink', 'Drink_03'), 0, 0, 1.04], [tiny('water-drop-02'), 0.0, -9, 1], [more('Drink', 'Drink_01'), 0.31, -1, 0.94], [tiny('water-drop-03'), 0.31, -9, 1], [more('Drink', 'Drink_02'), 0.62, -2, 1.0], [tiny('water-drop-01'), 0.62, -9, 1]]] }],
  ['swallow', [more('Drink', 'Drink_01'), more('Drink', 'Drink_02'), more('Drink', 'Drink_03')], WORK - 3, { rates: undefined }],
  ['eat_done', ['kui:confirmation_003'], UI_SOFT + 3],
  ['cook_sizzle', ['oga:fire-crackling/fire-1'], WORK],
  ['machine_start', [ws('drill short 2')], WORK],
  ['machine_done', [ws('ping2')], WORK],
  ['craft_make', [ws('dull hammering')], WORK, { slice: [0, 1.4] }],
  ['craft_done', [ws('ping'), ws('ping2')], WORK],
  ['hammer', ['oga:blacksmiths-hammer/blacksmithhammer', tiny('metal-hammer-hit-01'), tiny('metal-hammer-hit-02')], WORK],
  ['ship_drop', kimv('impactWood_medium', [2, 3]), WORK],
  ['ship_tally', ['kri:handleCoins', 'kri:handleCoins2'], WORK],
  // ---------- 动物 ----------
  ['sheep', ['oga:sheep-baa/sheep_baa'], ANIMAL, { rates: [1, 0.93, 1.08] }],
  ['cat_meow', ['oga:meow/Meow', 'oga:kitten-mew/kitten_mew-1', 'oga:cat-purr-meow/cat_softmew'], ANIMAL],
  ['dog_bark', ['oga:dog-sounds/dog/Dog/Dog Bark 1', 'oga:dog-sounds/dog/Dog/Dog Bark 2', 'oga:dog-sounds/dog/Dog/Dog Bark 3'], ANIMAL],
  ['gift_hate', ['kui:error_003'], WORK],
  // ---------- 钟、节日、大场面 ----------
  ['shrine_bell', ['kim:impactBell_heavy_001'], BIG, { rate: 1.15 }],
  ['temple_bell', ['kim:impactBell_heavy_000'], BIG, { rate: 0.6 }],
  ['temple_bell_far', ['kim:impactBell_heavy_000'], WORK, { rate: 0.6, lp: 1200 }],
  ['lantern_found', ['kim:impactBell_heavy_002'], BIG, { rate: 1.8 }],
  ['rare_ding', ['kim:impactBell_heavy_003'], BIG, { rate: 2.2 }],
  ['battle_gong', ['kim:impactBell_heavy_004'], BATTLE, { rate: 0.5 }],
  ['furin_ring', [tiny('chimes-wood-rattle')], WORK, { slice: [0.7, 4.4] }],
  ['clap', ['oga:applause-in-a-large-hall-or-church/applause-clapping-church-crowd-immersive'], WORK + 1, { slice: [3, 5.6] }],
  ['battle_cheer', ['oga:applause-in-a-large-hall-or-church/applause-clapping-church-crowd-immersive'], BATTLE, { slice: [10, 11.7] }],
  // ---- Freesound 的 CC0 录音（主管下好放 F:/AI-Tools/sfx_lib/freesound/，来源见 来源.txt；2026-11-12）----
  ['cow', ['fs:513565__spurioustransients__cow-moo-8@2.3-5.2', 'fs:fs_牛_667470@0.65-3.3'], ANIMAL],
  ['goat', ['fs:fs_山羊_200333_原始@1.4-2.15', 'fs:fs_山羊_200333_原始@4.9-5.45', 'fs:fs_山羊_581240@0.4-1.15', 'fs:fs_山羊_581240@2.1-2.9'], ANIMAL],
  ['duck', ['fs:fs_鸭_719115@0.1-0.5', 'fs:fs_鸭_719115@0.55-1.2'], ANIMAL, { rate: 1 }],
  ['chicken', ['fs:fs_鸡_823065@0.15-0.55', 'fs:fs_鸡_823065@2.3-2.75', 'fs:fs_鸡_549927@60.1-61.0'], ANIMAL],
  ['silkie', ['fs:fs_鸡_823065@0.15-0.55', 'fs:fs_鸡_823065@2.3-2.75'], ANIMAL, { rate: 1.2 }],
  ['goose', ['fs:fs_鹅_740196@0.25-2.5', 'fs:fs_鹅_805297@0.1-0.7'], ANIMAL],
  ['quail', ['fs:fs_鹌鹑_188042@0.7-1.45'], ANIMAL, { rates: [1, 0.92, 1.1] }],
  ['rabbit', ['fs:fs_兔子_386007@0.55-0.9', 'fs:fs_兔子_386007@3.8-4.1'], ANIMAL],
  ['firework_launch', ['fs:fs_烟花_349830@0.25-1.6'], BIG],
  ['firework_boom', ['fs:fs_烟花_349830@2.5-3.8', 'fs:fs_烟花_694374@11.2-12.6', 'fs:fs_烟花_861406@2.6-5.2'], BIG],
  ['cave_enter', ['fs:fs_矿洞回声_679103@6.7-8.9'], WORK],
  ['cave_leave', ['fs:fs_矿洞回声_679103@9.0-11.2'], WORK],
  ['mine_descend', ['fs:fs_矿洞回声_708014@2.85-5.5'], WORK],
  // 小巴进站刹车（2026-11-12 开场改方向新要的）：发动机熄火减速的真实录音（变慢）垫底，1 秒后气阀“嗤—”放气，最后停车手刹一声
  ['bus_brake', ['oga:car-sound-effects-pack-low-quality/car_sound_effects_pack/Car_Engine_Turning_Off'], WORK, { rate: 0.75, mix: [['oga:car-sound-effects-pack-low-quality/car_sound_effects_pack/Car_Parking_Brake', 2.0, -2], ['oga:fantasy-sound-effects-tinysized-sfx/tinysized/sfx-cc0/compressed-air-spray-02', 1.0, -3]] }],
  // 冬天标题画面“偶尔一两声”的单发虫鸣（玩家体验会话每隔 20～40 秒随机放一次）：真实蟋蟀的两小段短鸣，低通 6500 Hz，很轻
  ['winter_chirp', ['oga:cricket-sounds/cricketsounds090613@8.05-9.4', 'oga:cricket-sounds/cricketsounds090613@27.3-28.6'], WORK - 8, { lp: 6500 }],
  ['bus_engine', ['oga:car-sound-effects-pack-low-quality/car_sound_effects_pack/Car_Acceleration'], BIG, { rate: 0.8 }],
  // ---------- 斗虫（只换真实碰撞类；幻想、特效类保留合成）----------
  ['battle_hit', kimv('impactPunch_medium', [0, 1, 2]), BATTLE],
  ['battle_crit', kimv('impactPunch_heavy', [0, 1, 2]), BATTLE],
  ['battle_heavy', kimv('impactMetal_heavy', [0, 2, 3]), BATTLE],
  ['battle_block', kimv('impactMetal_light', [3, 4]), BATTLE],
  ['battle_dodge', [sw(13), sw(11)], BATTLE],
  ['battle_pinch', ['kri:knifeSlice', 'kri:knifeSlice2'], BATTLE],
  ['battle_slash', ['kri:drawKnife1', 'kri:drawKnife2', 'kri:drawKnife3'], BATTLE],
  ['battle_stab', ['kri:drawKnife3', 'kim:impactGeneric_light_000'], BATTLE],
  ['battle_butt', kimv('impactSoft_heavy', [1, 3]), BATTLE],
  ['battle_shove', kimv('impactSoft_medium', [0, 4]), BATTLE],
  ['battle_kick', kimv('impactPunch_medium', [3, 4]), BATTLE],
  ['battle_gore', [squish(1), squish(3)], BATTLE],
  ['battle_sever', [squish(5), 'kri:knifeSlice2'], BATTLE],
  // 打雷：rain-long-thunder 里三次雷的位置（低频能量峰在 22.5、25.7、29.0 秒），低通去掉雨的嘶声
  ['thunder', ['oga:rain-long-thunder/rain-thunder'], BIG, { slices: [[22.2, 26.0], [25.4, 29.0], [28.7, 32.5]], lp: 1200 }],
  ['battle_confetti', ['oga:applause-in-a-large-hall-or-church/applause-clapping-church-crowd-immersive'], BATTLE, { slice: [20, 21.4] }],
];

// 环境声（循环）：从很长的真实录音里挑最平稳的一段（auto＝在 [from,to] 秒里找 1 秒响度起伏最小的 len 秒），首尾等功率交叉淡化 xfade 秒成无缝循环；
// compose＝把很多短录音（蛙叫、海浪）随机摆在 len 秒里首尾相接地循环（事件绕回叠加）。响度目标按环境声档（-28±2，雨、暴风雨不查）。
// 大文件不进仓库：原件放 F:/AI-Tools/sfx_lib/oga_new/，转好的 32 kHz 立体声在 oga_new/32k/；源不在的机器上全部重做会跳过这些项、保留已有的 .res。
export const AMB_PLAN = [
  ['amb_rain', 'loop', { src: 'oga:rain-loopable/RainOGG/1', xfade: 2, target: -24 }],
  ['amb_storm', 'loop', { src: 'oga:rain-long-thunder/rain-thunder', start: 1, len: 40, xfade: 2, target: -22 }],
  ['amb_hail', 'loop', { src: 'oga:rain-loopable/RainOGG/4', xfade: 2, target: -22 }],
  ['amb_wind', 'loop', { src: 'oga:park-ambiences/park_ambience_wind', auto: [0, 110], len: 40, xfade: 3, target: -28 }],
  ['amb_snow', 'loop', { src: 'oga:park-ambiences/park_ambience_wind', auto: [120, 230], len: 40, xfade: 3, target: -31, lp: 1600 }],
  ['amb_fog', 'loop', { src: 'oga:park-ambiences/park_ambience_wind', auto: [130, 250], len: 40, xfade: 3, target: -32, lp: 900 }],
  ['amb_birds', 'loop', { src: 'oga:ambient-bird-sounds/birds-isaiah658', xfade: 2, target: -28 }],
  ['amb_birds2', 'loop', { src: 'oga:park-ambiences/park_ambience_birds', auto: [0, 400], len: 40, xfade: 3, target: -29 }],
  ['amb_forest', 'compose', { srcs: Array.from({ length: 10 }, (_, i) => `oga:forest-bird-sounds/forest_birds/Forest Birds/Forest Birds ${i + 1}`), len: 40, count: 22, target: -29, bed: { src: 'oga:park-ambiences/park_ambience_wind', auto: [180, 240], len: 40, xfade: 3, gainDb: -8, lp: 3000 } }],
  ['amb_cicadas', 'loop', { src: 'oga:cicada-sounds/082526-cicadasounds2', xfade: 2, target: -28 }],
  ['amb_crickets', 'loop', { src: 'oga:crickets-ambient-noise-loopable/crickets-oneloop', xfade: 2, target: -29 }],
  ['amb_night', 'loop', { src: 'oga:cricket-sounds/cricketsounds090613', auto: [0, 8], len: 30, xfade: 3, target: -31, lp: 5000 }],
  ['amb_frogs', 'compose', { srcs: ['oga:frog-croaks/croak_01', 'oga:frog-croaks/croak_02', 'oga:frog-croaks/croak_03', 'oga:frog-croaks/croak_04', 'oga:ribbit-frog-sounds/ribbit_01', 'oga:ribbit-frog-sounds/ribbit_02', 'oga:ribbit-frog-sounds/ribbit_03'], len: 30, count: 26, target: -28 }],
  ['amb_river', 'loop', { src: 'oga:park-ambiences/park_ambience_river', auto: [0, 480], len: 40, xfade: 3, target: -28 }],
  // 远处蛙声（标题画面夏夜用，2026-11-12 玩家体验会话要）：同样的真实蛙叫，低通 1800 Hz 去掉高频、更轻、更稀，听着像隔着一片田
  ['amb_frogs_far', 'compose', { srcs: ['oga:frog-croaks/croak_01', 'oga:frog-croaks/croak_03', 'oga:frog-croaks/croak_04', 'oga:ribbit-frog-sounds/ribbit_01', 'oga:ribbit-frog-sounds/ribbit_02', 'oga:ribbit-frog-sounds/ribbit_03'], len: 36, count: 16, target: -34, lp: 1800 }],
  ['amb_sea', 'compose', { srcs: [1, 2, 3, 4].map((i) => `oga:beach-ocean-waves/wave_0${i}_cc0-18363__jasinski__alkaibeach`), len: 40, count: 8, target: -27 }],
  ['amb_onsen', 'loop', { src: 'oga:boiling-water-loops/cooking_without_cover_01', xfade: 1.5, target: -30 }],
  ['amb_cave', 'loop', { src: 'oga:dripping-water-loop/atmo', xfade: 2, target: -29 }],
  ['amb_cabin', 'loop', { src: 'fs:fs_飞机舱_361505', auto: [10, 400], len: 30, xfade: 3, target: -27 }],
  ['amb_express', 'loop', { src: 'fs:fs_火车车厢_474618', xfade: 2, target: -27 }],
  ['amb_coach', 'loop', { src: 'fs:fs_大巴车厢_580637', auto: [12, 44], len: 28, xfade: 3, target: -27 }],
  ['amb_crowd', 'loop', { src: 'oga:crowd-shoutingspeaking-ambience/crowd_shouting', xfade: 2, target: -30 }],
];

// 暂时没有合适的 CC0 真实录音、保留合成的（和原因），写进清单的“缺”一栏
export const MISSING = [
  ['silkworm', '蚕的叫声', '没有蚕的录音（蚕本来也几乎不出声），保留合成；牛、山羊、鸭、鸡、鹅、鹌鹑、兔、乌骨鸡已经换成 Freesound 的 CC0 录音（兔子本来几乎不叫，用的是很轻的小声，乌骨鸡用鸡的录音变速）'],
  ['animal_happy', '照料动物时的开心小叫', '没有对应的真实录音，先保留'],
  ['thunder', '打雷', 'OpenGameArt 的 rain-thunder 有雷，但混着雨，要切出单个雷声再处理；见下面环境声一节'],
  ['boat_horn', '船汽笛', '没有 CC0 的船汽笛录音'],
  ['festival_ball、festival_ring', '节日小游戏的提示音', '游戏提示音，不是真实声音，保留'],
  ['battle_* 的魔法、特效类（glow、buff、debuff、heal、poison、spirit、rise、rewind、slow、tease、pose、sigh、lots、enter、switch、recall、passive、flare、drain、counter、gale、hush、web、silk、splash、spray、sand、toss、grip、lift、dive、fly、dizzy、pant、turn、fan、chirp、shell、super、final）', '斗虫里虫子的招式特效', '幻想、特效音，没有真实录音可对应，保留合成（和画面的特效图是一套）'],
  ['bfx_*（26 种 76 个）', '斗虫类特效和新机制（刚做的）', '同上，保留'],
  ['sing_*、amb_higurashi、amb_furin、amb_room', '鸣虫叫声、蜩（日暮）、风铃巷、屋里底噪', '没有对应的 CC0 真实录音（鸣虫是“听声找虫”的游戏提示，每种虫一种叫法），保留'],
  ['amb_diesel、amb_traffic、amb_hall_clock、amb_walk_gravel、amb_old_house', '开场动画的环境声（柴油小火车、车流、走廊、碎石路、旧木屋）', '没有对应的 CC0 录音，保留；机舱、列车、大巴已经换成 Freesound 的 CC0 录音'],
  ['jingle 短乐句、音乐', '乐曲', '不属于音效，这次不动'],
];

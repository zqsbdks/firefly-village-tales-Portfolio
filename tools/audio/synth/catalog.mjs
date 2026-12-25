// 全部声音的目录（2026-11-09）：编号 → {kind, make}。编号不超过 16 个字（测试工程目录深，见 docs/HANDOFF.md）。
import { MUSIC as M1 } from './songs_main.mjs';
import { MUSIC as M2 } from './songs_place.mjs';
import { MUSIC as M3, JINGLE } from './songs_scene.mjs';
import { MUSIC as M4 } from './songs_fest.mjs';
import { MUSIC as M5, JINGLE as J2 } from './songs_battle.mjs';
import { ALARMS } from './battle_alarm.mjs';
import { SFX, AMB } from './sfx.mjs';
import { SFX_EXT, MUSIC_EXT, AMB_EXT, REPLACED } from './external.mjs';
import { renderSong } from './music.mjs';
import { zeros, db as dbOf, lufs as lufsOf, scale as scaleBuf } from './dsp.mjs';
export const CATALOG = {};
Object.assign(CATALOG, ALARMS);
// 换成外部真实录音的音效（external_plan.mjs）：原来合成的同编号和 _0～_9 变体删掉，免得和新的混着轮换
// 不再用的老合成音效（砍树、敲石头换成 chop_*、rock_hit_* 以后没有任何地方引用）：一并删掉
for (const id of ['axe_chop', 'pick_stone']) REPLACED.add(id);
for (const id of REPLACED) for (const k of Object.keys(SFX)) if (k === id || (k.startsWith(id + '_') && /^[0-9]$/.test(k.slice(id.length + 1)))) delete SFX[k];
for (const [id, make] of Object.entries({ ...M1, ...M2, ...M3, ...M4, ...M5 })) CATALOG[id] = { kind: 'music', make };
for (const [id, make] of Object.entries({ ...JINGLE, ...J2 })) CATALOG[id] = { kind: 'jingle', make };
for (const [id, make] of Object.entries({ ...SFX, ...SFX_EXT })) CATALOG[id] = { kind: 'sfx', make };
for (const [id, make] of Object.entries(AMB)) CATALOG[id] = { kind: 'ambient', make, loop: true };
// 四季白天 A 曲换成 ACE-Step 本地生成的新版（2026-11-12，用户定）：覆盖 songs_main.mjs 里原来合成的 spring_a、summer_a、autumn_a、winter_a
for (const [id, item] of Object.entries(MUSIC_EXT)) CATALOG[id] = { kind: 'music', ...item };
// 开场标题 S17 单独 7 秒（2026-11-12 开场改方向）：从 op_title 渲染好的 30 秒（高潮开始）切到 37 秒（落在 D 上），开头 0.12 秒淡入、最后 2.4 秒淡出，响度对到剧情曲档
CATALOG.op_title_end = {
  kind: 'music', external: true, loop: false,
  make: () => {
    const out = renderSong(CATALOG.op_title.make()), SRr = 32000, a = Math.round(30 * SRr), n = Math.round(7 * SRr), L = zeros(n), R = zeros(n);
    for (let i = 0; i < n; i++) { L[i] = out.L[a + i] ?? 0; R[i] = out.R[a + i] ?? 0; }
    const fi = Math.round(0.12 * SRr), fo = Math.round(2.4 * SRr);
    for (let i = 0; i < fi; i++) { const u = i / fi; L[i] *= u; R[i] *= u; }
    for (let i = 0; i < fo; i++) { const u = (i / fo) ** 1.5; L[n - 1 - i] *= u; R[n - 1 - i] *= u; }
    const g = dbOf(-19.5 - lufsOf([L, R])); scaleBuf(L, g); scaleBuf(R, g);
    return { L, R };
  },
};
// 环境声换成真实录音剪的无缝循环（2026-11-12，external_plan.mjs 的 AMB_PLAN）
for (const [id, item] of Object.entries(AMB_EXT)) CATALOG[id] = { kind: 'ambient', ...item };
// 循环的音效（2026-11-12）：飞行时的翅膀嗡声、浇水的水流声；2026-11-14 钓鱼的收线、出线、线绷紧三条持续声
for (const id of ['bfx_wing_loop', 'water_stream', 'fish_reel_loop', 'fish_drag_loop', 'fish_line_hum', 'fish_weeds', 'fish_weeds_1']) CATALOG[id].loop = true;  // 2026-11-15 水草沙沙

// 音量微调（2026-11-11 声音检查，分贝，写进清单的 vol_db，播放时加上）：把出档的拉回各自那一档的边上（档位见 loudness_check.mjs，暂定）。
// 文件本身不重做；以后重写某个声音时直接按档位做响度，再把这里那一项删掉。往上调的都留出了峰值余量（不超过 -1 dBFS）。
export const VOL_DB = {
  // 音乐：夜曲、神秘曲、雨雪、神社、温泉往上一点，大会和联合祭典、决赛曲往下一点（原来最轻 -22、最响 -15 LUFS）
  night_warm: 1.5, night_cool: 1.5, mystery: 1.5, winter_b: 1, rain_a: 1, rain_b: 1, snow: 1, shrine: 1, onsen: 1, sad: 0.5, trial: -1,
  battle_prac: 1, fes_craft: 0.5, fes_yearend: 1, bt_final: -0.5, bt_final_hot: -0.5,
  // 脚步：石板、木地板、泥地原来比沙地轻 8～10 dB，拉平
  step_dirt_0: 2, step_dirt_1: 2, step_stone_0: 5, step_stone_1: 3, step_stone_2: 2, step_wood_0: 1.5, step_wood_1: 2, step_wood_2: 2,
  step_snow_1: -1, step_sand_0: -2, step_sand_1: -3.5, step_sand_2: -2, step_water: -1.5,
  // 变体里和原来那个差一点的
  bfx_glow_1: -0.5, bfx_web_2: -1, bfx_hide_2: 0.5,
  till_0: 2.5, till_2: 0, till_3: 3.5, till_4: 3.5,  // 外部素材（Kenney footstep_snow）按响度拉齐，peak 都不过 -1.5 dBFS
  water_pour_2: -2.5, axe_chop_1: 0.5, axe_chop_2: 0.5, axe_chop_3: 0.5,
  // 干活、物件
  seed_sow: 5.5, water_pour: -1, water_refill: -1.5, tree_fall: 1.5, chest_close: 2, drink_gulp: -2.5, cook_sizzle: -1.5, machine_done: -1,
  mail_arrive: 2, hammer: 1, craft_done: -4.5, ship_drop: 0.5, faint: -4.5,
  // 斗虫：眩晕、吐丝、鸣叫、亮相、结网原来比普通打击响 8～10 dB；夹住、格挡太轻
  battle_block: 3.5, battle_spray: -1, battle_silk: -3.5, battle_chirp: -4, battle_buff: -1.5, battle_heal: -1.5, battle_dash: 1,
  battle_dizzy: -5, battle_gore: 1, battle_pant: 1.5, battle_pose: -3.5, battle_confetti: 1, battle_rewind: -2, battle_lots: 1.5,
  battle_recall: 2, battle_web: -2.5, battle_hit: 1,
  // 界面：翻页、金币、提示原来比点按钮响 6～12 dB
  ui_page: -3.5, ui_coin: -1, ui_notify: -4.5, ui_hover: 0.5,
  // 动物：鹌鹑、猫比牛还响，兔子太轻
  animal_happy: -1, cow: -1, goat: -1, quail: -4, rabbit: 3.5, cat_meow: -4, sheep: -1, dog_bark: 0.5,
  // 大场面：烟花升空比炸开还响
  firework_launch: -2,
  // 环境声：冬夜、下雪太轻，海浪偏响
  amb_night: 1, amb_snow: 2, amb_sea: -1,
};
for (const [id, v] of Object.entries(VOL_DB)) {
  if (REPLACED.has(id.replace(/_[0-9]$/, ''))) continue;  // 换成外部录音的音效：响度已经在 external.mjs 里对到档位，旧的微调作废
  if (!CATALOG[id]) throw new Error('VOL_DB 里没有这一项：' + id);
  CATALOG[id].vol_db = v;
}
// 变体（<名字>_1～_3）跟着原来那个的微调走
for (const id of Object.keys(CATALOG)) { const m = /^(.*)_[1-9]$/.exec(id); if (m && !REPLACED.has(m[1]) && VOL_DB[m[1]] != null && VOL_DB[id] == null) CATALOG[id].vol_db = VOL_DB[m[1]]; }

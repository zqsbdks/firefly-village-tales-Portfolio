// 生成 docs/systems/音效替换清单.md（2026-11-12）：每个音效现在是什么、用在哪、换成哪个文件，缺什么。数据来自 external_plan.mjs。
// 用法：node tools/audio/external/make_list.mjs
import fs from 'node:fs';
import { PLAN, AMB_PLAN, MISSING } from '../synth/external_plan.mjs';

const WHAT = {
  ui_click: '所有按钮点下去', ui_hover: '鼠标移到按钮上', ui_open: '打开窗口、菜单', ui_close: '关闭窗口、菜单', ui_page: '翻页（手账、图鉴、虫箱）', ui_confirm: '确定、完成', ui_error: '做不了（失败）', ui_coin: '买卖、花钱', ui_notify: '提示、通知弹出', dialog_blip: '对话逐字出字', dialog_next: '对话翻下一句', scene_change: '剧情换场',
  hoe_dig: '种树、放陷阱、宠物刨土（锄地本身用 till）', seed_sow: '播种', water_pour: '浇水开头（倒水）', water_stream: '浇水的水流声（真实水壶录音循环，出水那一帧起、收壶时停）', water_refill: '水壶装水', harvest_pop: '收获', fertilize: '施肥', grass_cut: '镰刀割草', tool_swing: '挥斧、镐、锄的风声（挥下那一帧）', net_swing: '挥捕虫网', item_pickup: '捡东西', item_place: '放下东西', tree_fall: '树倒', stump_break: '树桩刨碎', stone_break: '石头敲碎', ore_break: '矿石敲碎', stone_lift: '翻石头', leaves_rustle: '拨开树叶、灌木', grass_rustle: '拨开草丛、喂牲畜',
  puddle_splash: '踩水坑、小游戏里的水花', splash: '大水花（落水、斗虫水场）', rod_cast: '抛竿', fish_cast: '钓鱼画面抛竿', reel: '收线（小游戏）', fish_reel: '收线（地图上）', fish_plop: '浮漂落水', fish_nibble: '鱼试探', fish_bite: '鱼咬钩', fish_strain: '鱼线绷紧', fish_snap: '鱼线断', fish_out: '鱼出水', fish_whip: '甩竿提鱼', fish_thrash: '鱼在手里扑腾', bug_catch: '网到虫', bug_escape: '虫跑了',
  door_open: '开门', door_close: '关门', door_knock: '敲门（剧情）', chest_open: '开箱子、虫箱', chest_close: '关箱子', mine_ladder: '矿洞梯子', mail_arrive: '早上收到信', letter_open: '拆信', stamp: '盖章赛盖章', rubber_stamp: '开场动画盖章', paper_drop: '开场动画信封落下', paper_rustle: '开场动画翻旧纸', drawer_open: '开场动画拉抽屉', door_far: '开场动画远处关门', gate_creak: '开场动画旧院门', suitcase_zip: '开场动画行李箱拉链', faint: '累倒、昏倒',
  eat_crunch: '吃东西', drink_gulp: '喝东西', cook_sizzle: '做饭', machine_start: '机器开工', machine_done: '机器做好', craft_make: '制作中', craft_done: '制作完成', hammer: '修东西、锤子', ship_drop: '放进出货箱', ship_tally: '出货结算',
  sheep: '绵羊叫', cat_meow: '猫叫', dog_bark: '狗叫', gift_hate: '送了讨厌的礼物', cow: '牛叫', goat: '山羊叫', duck: '鸭叫', chicken: '鸡叫', silkie: '乌骨鸡叫', goose: '鹅叫', quail: '鹌鹑叫', rabbit: '兔子（很轻的小声）', firework_launch: '烟花升空', firework_boom: '烟花炸开', boat_horn: '船汽笛', cave_enter: '进矿洞', cave_leave: '出矿洞', mine_descend: '下矿层', amb_cabin: '开场·飞机舱', amb_express: '开场·列车车厢', amb_coach: '开场·大巴车厢',
  shrine_bell: '神社铃、开场', temple_bell: '祭典大钟、钟楼', temple_bell_far: '风铃巷、山道听到的远处钟声', lantern_found: '百鬼夜行认出灯', rare_ding: '稀有收获“叮”', battle_gong: '斗虫锣', furin_ring: '风铃（剧情旁白）', clap: '鼓掌', battle_cheer: '斗虫胜利欢呼', bus_engine: '巴士开动', thunder: '打雷',
  battle_hit: '斗虫普通命中', battle_crit: '暴击', battle_heavy: '重击', battle_block: '硬壳减伤', battle_dodge: '闪避', battle_pinch: '钳夹', battle_slash: '斩击', battle_stab: '刺击', battle_butt: '顶撞', battle_shove: '推', battle_kick: '踢', battle_gore: '见血（断肢设置打开时）', battle_sever: '断肢', battle_confetti: '胜利彩纸',
  amb_rain: '下雨', amb_storm: '暴风雨', amb_hail: '冰雹', amb_wind: '风', amb_snow: '雪天', amb_fog: '雾天', amb_birds: '白天鸟叫', amb_birds2: '白天鸟叫（另一版）', amb_forest: '森林', amb_cicadas: '夏天蝉鸣', amb_crickets: '夜里虫鸣', amb_night: '夜里', amb_frogs: '蛙鸣', amb_river: '河边', amb_sea: '海边', amb_onsen: '温泉', amb_cave: '洞里滴水', amb_crowd: '节日人群',
};
const NAME = (t) => {
  const i = t.indexOf(':'), k = t.slice(0, i), rest = t.slice(i + 1);
  if (k === 'kri') return 'Kenney RPG Audio 的 ' + rest;
  if (k === 'kim') return 'Kenney Impact Sounds 的 ' + rest;
  if (k === 'kui') return 'Kenney Interface Sounds 的 ' + rest;
  const parts = rest.split('/');
  return parts[0] + ' 的 ' + parts[parts.length - 1];
};
const NOW = (id) => id.startsWith('amb_') ? '代码合成的循环底噪（噪声加零散事件）' : id.startsWith('battle_') ? '代码合成（噪声脉冲、共振）' : id.startsWith('ui_') || id.startsWith('dialog_') ? '代码合成的小提示音（正弦、短噪声）' : id === 'thunder' ? '代码合成（低频噪声加隆隆）' : '代码合成（噪声脉冲、共振模态）';

const rows = [];
for (const [id, srcs, , o = {}] of PLAN) {
  const names = [...new Set(srcs.map(NAME))].join('、');
  const extra = [o.rates ? `变速 ${o.rates.join('/')} 做 ${o.rates.length} 个变体` : '', o.rate ? `变速 ${o.rate}` : '', o.slice ? `截 ${o.slice[0]}～${o.slice[1]} 秒` : '', o.slices ? `三次雷各截一段` : '', o.lp ? `低通 ${o.lp} Hz` : ''].filter(Boolean).join('，');
  rows.push(`| \`${id}\` | ${WHAT[id] || ''} | ${NOW(id)} | ${names}${extra ? '（' + extra + '）' : ''} |`);
}
const ambRows = AMB_PLAN.map(([id, kind, o]) => {
  const src = kind === 'loop' ? NAME(o.src) : [...new Set(o.srcs.map(NAME))].slice(0, 3).join('、') + (o.srcs.length > 3 ? ' 等 ' + o.srcs.length + ' 个' : '') + (o.bed ? ' 加风声垫底' : '');
  const how = kind === 'loop' ? (o.auto ? `在 ${o.auto[0]}～${o.auto[1]} 秒里找最平稳的 ${o.len} 秒` : o.len ? `${o.start ?? 0} 秒起 ${o.len} 秒` : '整段') + `，首尾交叉淡化 ${o.xfade} 秒` + (o.lp ? `，低通 ${o.lp} Hz` : '') : `短录音随机摆 ${o.count} 次在 ${o.len} 秒里循环`;
  return `| \`${id}\` | ${WHAT[id] || ''} | ${NOW(id)} | ${src}（${how}） |`;
});
const md = `# 音效替换清单（2026-11-12，用户定：代码合成听着假的换成真实录音）

主管派工：全部音效检查一遍，代码合成的、听着假的、和画面对不上的，换成真实录音素材（来源优先级：已下好的 → OpenGameArt 的 CC0 → Kenney 的包）。所有外部文件登记在 [音效来源登记表](音效来源登记表.md)（文件、来源网址、许可证）。这份清单由 \`tools/audio/external/make_list.mjs\` 从 \`tools/audio/synth/external_plan.mjs\` 生成，改了计划就重新生成。

**我没有听过这些声音**（不能放声音听），挑文件靠文件名、时长和响度分析；响度都对到了各自的档位（\`loudness_check.mjs\` 检查）。哪个听着不对，改 \`external_plan.mjs\` 里那一行的来源文件再重做就行。

## 一、换成真实录音的音效（${PLAN.length} 个编号）

每个编号有几个来源文件就做几个变体（\`编号_0\`、\`_1\`…），播放时轮着挑；原来合成的同编号和旧变体已删。

| 编号 | 用在哪 | 现在 | 换成 |
|---|---|---|---|
${rows.join('\n')}

## 二、换成真实录音的环境声（${AMB_PLAN.length} 个）

循环的真实录音：挑最平稳的一段，首尾等功率交叉淡化成无缝循环；响度按环境声档。大文件（几分钟的公园录音）不进仓库，放 \`F:/AI-Tools/sfx_lib/oga_new/\`，源不在的机器上全部重做会跳过、保留已有的 \`.res\`。

| 编号 | 用在哪 | 现在 | 换成 |
|---|---|---|---|
${ambRows.join('\n')}

## 三、没换的（缺真实素材，或本来就不是真实声音）

| 编号 | 是什么 | 为什么 |
|---|---|---|
${MISSING.map(([a, b, c]) => `| ${a} | ${b} | ${c} |`).join('\n')}

## 四、需要主管下载的包（Kenney 网站要在浏览器里点下载）

- 农场动物、烟花、船汽笛、矿洞回声、浇水壶、开场三段环境声已经换成 Freesound 的 CC0 录音（主管下载）。还缺：蚕的叫声、柴油小火车和车流等开场环境声。
- Kenney 的包里和这次相关、可以再下的：**Kenney「UI Audio」**（比 Interface Sounds 更像真实按键的咔嗒声，可选）、**「Digital Audio」**（提示音，可选）。这次的界面声已经用了 Kenney Interface Sounds（OpenGameArt 上同样是 CC0，免下载）。
`;
fs.writeFileSync('docs/systems/音效替换清单.md', md);
console.log('写好了，换了 ' + PLAN.length + ' 个音效编号、' + AMB_PLAN.length + ' 个环境声');

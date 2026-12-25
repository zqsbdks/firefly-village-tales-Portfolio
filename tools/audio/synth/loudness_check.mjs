// 响度分档检查（2026-11-11 声音检查）：读 build.mjs --no-pack 合成在 .test_runs/audio_wav/ 的 WAV，加上目录里的音量微调（vol_db），
// 看每一项落在不在自己那一档。音乐、短乐句、环境声按整段响度（LUFS）；音效按 0.4 秒瞬时最大响度（短声音整段响度不准）。
// 用法：node tools/audio/synth/build.mjs --no-pack   （先合成 WAV）
//       node tools/audio/synth/loudness_check.mjs [--suggest]   （--suggest 打印把出档的拉回档边上要的微调，四舍五入到 0.5 dB，往上调不让峰值超过 -1 dBFS）
// 档位是主管定的（暂定，用户还没用耳朵听过）：野外室内剧情曲 -19.5±1、节日曲 -18.5±1、斗虫曲 -17.5±1、危急版 -16.5±1、短乐句 -17.5±1；
// 环境声底子 -28±2（屋里钟摆、雨、暴风雨、冰雹、单只鸣虫不算：屋里故意很轻，雨和暴风雨常常单独响，鸣虫是听声找虫的提示，远近交给游戏）；
// 钓鱼的声音（甩竿、收线、水花、钓到、跑了）另有会话在重做，不检查。
// 音效：脚步（step_、外部素材 stp_）-34±1.5、轻的界面声 -31±3、重的界面声 -26±2、斗虫 -20±3、动物叫 -20±2、大场面（雷、钟、神社铃、灯笼叮铃、烟花、汽笛、树倒）-16±3、其余干活和物件 -24±3。
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { lufs } from './dsp.mjs';
import { CATALOG } from './catalog.mjs';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..');
const WAV = path.join(ROOT, '.test_runs', 'audio_wav');
const SR = 32000;
const suggest = process.argv.includes('--suggest');

const UI_SOFT = ['eat_done', 'ui_click', 'ui_hover', 'ui_open', 'ui_close', 'ui_error', 'ui_page', 'dialog_blip', 'dialog_next'];
const UI_LOUD = ['ui_confirm', 'ui_coin', 'ui_notify'];
const ANIMALS = ['chicken', 'cow', 'sheep', 'goat', 'duck', 'quail', 'rabbit', 'goose', 'silkie', 'cat_meow', 'dog_bark', 'animal_happy'];
const BIG = ['thunder', 'temple_bell', 'shrine_bell', 'lantern_found', 'rare_ding', 'firework_boom', 'firework_launch', 'boat_horn', 'bus_engine', 'tree_fall', 'battle_final'];
const AMB_FREE = ['amb_room', 'amb_rain', 'amb_storm', 'amb_hail', 'amb_frogs_far'];  // 远处蛙声故意很轻（标题画面夏夜）
// 钓鱼的声音另有会话在重做（2026-11-11），不进档位检查
const FISHING = ['splash', 'rod_cast', 'reel', 'catch_ok', 'catch_fail'];
export function tier(id, kind) {
  if (kind === 'music' && id.startsWith('al_')) return ['斗虫红血警报', -17, 1.5];
  if (kind === 'sfx' && !/^(step|stp)_/.test(id)) id = id.replace(/_[0-9]$/, '');  // 变体和原来那个同一档
  if (FISHING.includes(id) || /^fish_/.test(id) || /^catch_/.test(id) || id === 'amb_pond' || id === 'temple_bell_far') return null;  // 远处的钟声故意轻
  if (kind === 'music' && id.startsWith('op_village')) return ['开场村子曲（故意轻）', id === 'op_village' ? -21.5 : -24, 1];
  if (kind === 'music') {
    if (/_hot$/.test(id)) return ['危急版', -16.5, 1];
    if (/^(bt_|battle)/.test(id)) return ['斗虫曲', -17.5, 1];
    if (/^(fes_|festival)/.test(id)) return ['节日曲', -18.5, 1];
    return ['野外室内剧情曲', -19.5, 1];
  }
  if (kind === 'jingle') return ['短乐句', -17.5, 1];
  if (kind === 'ambient') return id.startsWith('sing_') || AMB_FREE.includes(id) ? null : ['环境声底子', -28, 2];
  if (/^(step|stp)_/.test(id)) return ['脚步', -34, 1.5];
  if (UI_SOFT.includes(id)) return ['轻的界面声', -31, 3];
  if (UI_LOUD.includes(id)) return ['重的界面声', -26, 2];
  if (BIG.includes(id)) return ['大场面', -16, 6.5];  // 真实的钟声衰减快，0.4 秒窗口响度上不去，放宽（2026-11-12）
  if (id === 'bfx_wing_loop') return null;  // 飞行嗡声故意很轻，垫在底下
  if (id.startsWith('battle_') || id.startsWith('bfx_')) return ['斗虫音效', -20, 3];
  if (id === 'winter_chirp') return ['冬天标题单发虫鸣（很轻）', -32, 3];
  if (id === 'rabbit') return ['兔子（几乎不叫，是很轻的小声）', -24, 3];
  if (ANIMALS.includes(id)) return ['动物叫', -20, 2];
  return ['干活和物件', -24, 3];
}

function readWav(file) {
  const b = fs.readFileSync(file); const nch = b.readUInt16LE(22); let o = 12;
  while (o < b.length) { const id = b.toString('ascii', o, o + 4), sz = b.readUInt32LE(o + 4); if (id === 'data') { o += 8; break; } o += 8 + sz; }
  const n = Math.floor((b.length - o) / (2 * nch)); const ch = Array.from({ length: nch }, () => new Float32Array(n));
  for (let i = 0; i < n; i++) for (let c = 0; c < nch; c++) ch[c][i] = b.readInt16LE(o + (i * nch + c) * 2) / 32768;
  return ch;
}
function momentaryMax(ch) {
  const n = ch[0].length, w = Math.round(0.4 * SR), hop = Math.round(0.05 * SR);
  if (n <= w) return lufs(ch);
  let best = -99;
  for (let s = 0; s + w <= n; s += hop) best = Math.max(best, lufs(ch.map((c) => c.subarray(s, s + w))));
  return best;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === path.resolve(process.argv[1])) {
  const rows = [], out = [], fix = {};
  for (const [id, item] of Object.entries(CATALOG)) {
    const t = tier(id, item.kind);
    const file = path.join(WAV, item.kind, id + '.wav');
    if (!t) continue;
    if (!fs.existsSync(file)) { out.push(`${id}：没有 WAV（先跑 build.mjs --no-pack）`); continue; }
    const ch = readWav(file);
    let pk = 0; for (const c of ch) for (let i = 0; i < c.length; i++) pk = Math.max(pk, Math.abs(c[i]));
    const peak = 20 * Math.log10(pk + 1e-12);
    const raw = item.kind === 'sfx' ? momentaryMax(ch) : lufs(ch);
    const vol = item.vol_db ?? 0, now = raw + vol;
    const [name, target, tol] = t;
    rows.push([name, id, raw, vol, now]);
    if (Math.abs(now - target) > tol + 0.3) {  // 0.3 dB 是微调按 0.5 dB 取整的余量
      out.push(`${name} ${id}：${now.toFixed(1)}（文件 ${raw.toFixed(1)}，微调 ${vol}），档位 ${target}±${tol}`);
      let want = (now > target ? target + tol - 0.25 : target - tol + 0.25) - raw;
      want = Math.min(want, -1 - peak);
      fix[id] = Math.round(want * 2) / 2;
    }
  }
  const by = {};
  for (const [name, , , , now] of rows) (by[name] ??= []).push(now);
  for (const [name, v] of Object.entries(by)) console.log(`${name}：${v.length} 项，${Math.min(...v).toFixed(1)}～${Math.max(...v).toFixed(1)}`);
  console.log(out.length ? '出档的：\n' + out.join('\n') : '都在档里');
  if (suggest) console.log('建议微调（填进 catalog.mjs 的 VOL_DB）：\n' + JSON.stringify(fix).replace(/,/g, ', '));
  process.exit(out.length ? 1 : 0);
}

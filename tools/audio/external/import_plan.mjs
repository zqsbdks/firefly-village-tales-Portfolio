// 把 external_plan.mjs 里用到的外部素材拷进 tools/audio/external/<来源>/，并转成 32 kHz 单声道 16 位 WAV（原件也留着）。
// 用法：node tools/audio/external/import_plan.mjs <ffmpeg 路径> [oga 下载目录]
//   oga 下载目录默认 .test_runs/sound_audit/oga（OpenGameArt 页面下载、解压后的样子：<页面名>/…）；Kenney 的包在 F:/AI-Tools/sfx_lib/。
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { PLAN, AMB_PLAN, allTokens } from '../synth/external_plan.mjs';
import { resolveSrc, ambSrcPath, OGA_NEW } from '../synth/external.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const FF = process.argv[2];
const OGA = path.resolve(process.argv[3] || path.join(HERE, '../../../.test_runs/sound_audit/oga'));
const LIB = 'F:/AI-Tools/sfx_lib';
const EXTS = ['wav', 'flac', 'ogg', 'mp3', 'aiff'];
const parseTok = (t) => { const i = t.indexOf('@'); if (i < 0) return [t, undefined]; const [a, b] = t.slice(i + 1).split('-').map(Number); return [t.slice(0, i), [a, b]]; };

function origin(token) {
  token = parseTok(token)[0];
  const [kind, rest] = [token.slice(0, token.indexOf(':')), token.slice(token.indexOf(':') + 1)];
  const bases = { kri: `${LIB}/kenney_rpg_audio/Audio/${rest}`, kim: `${LIB}/kenney_impact/Audio/${rest}`, kui: `${OGA}/interface-sounds/kenney_interfaceSounds/Audio/${rest}`, oga: `${OGA}/${rest}`, fs: `${LIB}/freesound/${rest}` };
  const b = bases[kind];
  if (fs.existsSync(b) && fs.statSync(b).isFile()) return b;
  for (const e of EXTS) if (fs.existsSync(`${b}.${e}`)) return `${b}.${e}`;
  throw new Error('找不到原件：' + token + '（' + b + '）');
}
// 每个原件转多长：用到的切片的最大终点加 1 秒；没写切片的最多转 12 秒（短音效用不到更长的）
const maxEnd = new Map();
for (const e of PLAN) for (const t0 of allTokens(e)) { const o = e[3] || {}; const [t, sl] = parseTok(t0); const ends = [...(o.slices || []), ...(o.slice ? [o.slice] : []), ...(sl ? [sl] : [])].map((s) => s[1] + 1); maxEnd.set(t, Math.max(maxEnd.get(t) ?? 0, ...ends)); }
const seen = new Set();
for (const e0 of PLAN) for (const t0 of allTokens(e0)) {
  const t = parseTok(t0)[0];
  if (seen.has(t)) continue; seen.add(t);
  const o = origin(t), rel = resolveSrc(t), dir = path.join(HERE, path.dirname(rel)), wav = path.join(HERE, rel);
  fs.mkdirSync(dir, { recursive: true });
  const keep = path.join(dir, path.basename(o));
  if (!fs.existsSync(keep) && fs.statSync(o).size < 1.2e6) fs.copyFileSync(o, keep);  // 大原件不拷（在 F:/AI-Tools/sfx_lib 里）
  execFileSync(FF, ['-y', '-loglevel', 'error', '-i', o, '-t', String(maxEnd.get(t) || 12), '-ac', '1', '-ar', '32000', '-c:a', 'pcm_s16le', wav]);
  if (!fs.existsSync(path.join(dir, '.gdignore'))) fs.writeFileSync(path.join(dir, '.gdignore'), '');
}
console.log('拷贝并转换了 ' + seen.size + ' 个原件');
// 环境声的原件很大，不进仓库：拷到 F:/AI-Tools/sfx_lib/oga_new/<页面名>/，转 32 kHz 立体声放 oga_new/32k/
const ambSeen = new Set();
for (const [, kind, o] of AMB_PLAN) for (const t of kind === 'loop' ? [o.src] : [...o.srcs, ...(o.bed ? [o.bed.src] : [])]) {
  if (ambSeen.has(t)) continue; ambSeen.add(t);
  const src = origin(t), dst = ambSrcPath(t), keep = path.join(OGA_NEW, t.startsWith('fs:') ? 'freesound' : t.slice(4).split('/')[0], path.basename(src));
  fs.mkdirSync(path.dirname(dst), { recursive: true }); fs.mkdirSync(path.dirname(keep), { recursive: true });
  if (!fs.existsSync(keep)) fs.copyFileSync(src, keep);
  if (!fs.existsSync(dst)) execFileSync(FF, ['-y', '-loglevel', 'error', '-i', src, '-ac', '2', '-ar', '32000', '-c:a', 'pcm_s16le', dst]);
}
console.log('环境声原件 ' + ambSeen.size + ' 个转好放在 ' + OGA_NEW);

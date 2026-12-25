// 生成游戏的音乐、短乐句、环境声、音效（2026-11-09，代替原来的 tools/audio/synth_audio.py）。
// 用法：node tools/audio/synth/build.mjs [编号…] [--godot <Godot 控制台程序>] [--no-pack] [--jobs N]
//   --vol-only：不合成，只把 catalog.mjs 的音量微调（VOL_DB）写进清单的 vol_db（2026-11-11）。
//   不写编号就全部重做（清单整个重写，删掉 assets/audio 里不再用的旧文件）；写了编号只重做这几项，清单里别的保留。
//   先多线程合成 WAV 到 .test_runs/audio_wav/，再在 .test_runs/audio_pack/ 的空工程里让 Godot 存成 .res（音乐、环境声 QOA 压缩），
//   拷进 assets/audio/<类>/，更新 assets/audio/audio_manifest.json，检查结果写 reports/audio_20261109/检查.md。
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { SR, wavBytes, analyze, hash } from './dsp.mjs';
import { renderSong } from './music.mjs';
import { CATALOG } from './catalog.mjs';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..');
const WAV_DIR = path.join(ROOT, '.test_runs', 'audio_wav');
const PACK_DIR = path.join(ROOT, '.test_runs', 'audio_pack');
const ASSETS = path.join(ROOT, 'assets', 'audio');
const MANIFEST = path.join(ASSETS, 'audio_manifest.json');
let REPORT = path.join(ROOT, 'reports', 'audio_20261109');

function make(id) {
  const item = CATALOG[id];
  const t0 = Date.now();
  let chans, loop = !!item.loop, info = {};
  if (item.external) {
    // 外部素材剪出来的曲子（四季白天曲）：直接是立体声缓冲
    const out = item.make();
    chans = [out.L, out.R];
    if (item.bpm) info.bpm = +item.bpm.toFixed(5);
  } else if (item.kind === 'music' || item.kind === 'jingle') {
    const S = item.make();
    loop = S.loop;
    const out = renderSong(S);
    chans = [out.L, out.R];
    info = { sections: out.sections, bars: out.bars, bpm: S.bpm, warnings: out.warnings, loopStart: out.loopStart || 0 };
  } else {
    const out = item.make();
    chans = out.L ? [out.L, out.R] : [out];
  }
  const file = path.join(WAV_DIR, item.kind, id + '.wav');
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, wavBytes(chans, hash(id)));
  return { id, kind: item.kind, loop, file, frames: chans[0].length, stats: analyze(chans, { loop, loopStart: info.loopStart || 0 }), info, ms: Date.now() - t0 };
}

if (!isMainThread) {
  for (const id of workerData.ids) {
    try { parentPort.postMessage({ ok: true, res: make(id) }); }
    catch (e) { parentPort.postMessage({ ok: false, id, err: String(e && e.stack || e) }); }
  }
} else {
  const args = process.argv.slice(2);
  const opt = (k) => { const i = args.indexOf(k); return i >= 0 ? args.splice(i, 2)[1] : null; };
  const godot = opt('--godot') || process.env.GODOT || path.join(ROOT, 'tools/godot/Godot_v4.6.3-stable_win64_console.exe');
  const jobs = Number(opt('--jobs') || Math.max(1, Math.min(8, os.cpus().length - 1)));
  REPORT = path.resolve(ROOT, opt('--report-dir') || REPORT);
  const noPack = args.includes('--no-pack');
  if (args.includes('--vol-only')) {
    const man = JSON.parse(fs.readFileSync(MANIFEST, 'utf8'));
    for (const k of Object.keys(man)) for (const id of Object.keys(man[k])) man[k][id].vol_db = CATALOG[id]?.vol_db ?? 0;
    fs.writeFileSync(MANIFEST, JSON.stringify(man, null, 1) + '\n');
    console.log('清单的 vol_db 按 catalog.mjs 的 VOL_DB 更新了');
    process.exit(0);
  }
  const ids = args.filter((a) => !a.startsWith('--'));
  const all = ids.length === 0;
  let todo = all ? Object.keys(CATALOG) : ids;
  // 源文件（不进仓库的外部素材原件）不在这台机器上的项：全部重做时跳过、保留已有的 .res 和清单；点名要做就报错
  const missing = todo.filter((id) => CATALOG[id]?.available && !CATALOG[id].available());
  if (missing.length && !all) { console.error('源文件不在，做不了：' + missing.join('、')); process.exit(1); }
  if (missing.length) { console.log('源文件不在，跳过并保留已有的：' + missing.join('、')); todo = todo.filter((id) => !missing.includes(id)); }
  for (const id of todo) if (!CATALOG[id]) { console.error('没有这一项：' + id); process.exit(1); }
  for (const id of todo) if (id.length > 16) { console.error('名字太长（不超过 16 个字，见 docs/HANDOFF.md 的路径长度问题）：' + id); process.exit(1); }
  fs.mkdirSync(WAV_DIR, { recursive: true });
  fs.writeFileSync(path.join(WAV_DIR, '.gdignore'), '');
  // 按估计的工作量轮流分给几个线程
  const weight = (id) => (CATALOG[id].kind === 'music' ? 10 : CATALOG[id].kind === 'ambient' ? 4 : 1);
  const order = [...todo].sort((a, b) => weight(b) - weight(a));
  const buckets = Array.from({ length: Math.min(jobs, order.length) }, () => ({ ids: [], w: 0 }));
  for (const id of order) { const b = buckets.reduce((a, x) => (x.w < a.w ? x : a)); b.ids.push(id); b.w += weight(id); }
  const t0 = Date.now(), results = [], errors = [];
  await Promise.all(buckets.map((b) => new Promise((resolve) => {
    const w = new Worker(fileURLToPath(import.meta.url), { workerData: { ids: b.ids } });
    w.on('message', (m) => {
      if (m.ok) { results.push(m.res); const s = m.res.stats; console.log(`${m.res.kind.padEnd(7)} ${m.res.id.padEnd(12)} ${String(s.seconds).padStart(6)}s LUFS ${s.lufs} 峰值 ${s.peak} ${m.res.loop ? '接缝 ' + s.seamJump + '/' + s.seamDb + 'dB' : ''} ${m.res.ms}ms`); }
      else { errors.push(m); console.error('失败 ' + m.id + '\n' + m.err); }
    });
    w.on('error', (e) => { errors.push({ err: String(e) }); console.error(e); });
    w.on('exit', resolve);
  })));
  console.log(`合成 ${results.length} 项，${((Date.now() - t0) / 1000).toFixed(1)} 秒`);
  if (errors.length) process.exit(1);
  // 清单
  let man = { music: {}, jingle: {}, ambient: {}, sfx: {} };
  if (!all && fs.existsSync(MANIFEST)) man = JSON.parse(fs.readFileSync(MANIFEST, 'utf8'));
  if (all && missing.length && fs.existsSync(MANIFEST)) { const old = JSON.parse(fs.readFileSync(MANIFEST, 'utf8')); for (const id of missing) man[CATALOG[id].kind][id] = old[CATALOG[id].kind][id]; }
  for (const r of results) {
    man[r.kind][r.id] = { path: `res://assets/audio/${r.kind}/${r.id}.res`, loop: r.loop, seconds: r.stats.seconds, vol_db: CATALOG[r.id].vol_db ?? 0 };
    if (r.info.bpm) man[r.kind][r.id].bpm = r.info.bpm;
    if (r.info.loopStart) man[r.kind][r.id].loop_start = +r.info.loopStart.toFixed(5);  // 引子只放一次，之后从这里循环（秒）
  }
  for (const k of Object.keys(man)) man[k] = Object.fromEntries(Object.entries(man[k]).sort(([a], [b]) => a.localeCompare(b)));
  // 检查报告（全部重做时整个重写，只做几项时更新对应行）
  fs.mkdirSync(REPORT, { recursive: true });
  const statFile = path.join(REPORT, 'stats.json');
  const stats = !all && fs.existsSync(statFile) ? JSON.parse(fs.readFileSync(statFile, 'utf8')) : {};
  if (all && missing.length && fs.existsSync(statFile)) { const old = JSON.parse(fs.readFileSync(statFile, 'utf8')); for (const id of missing) if (old[id]) stats[id] = old[id]; }
  for (const r of results) stats[r.id] = { kind: r.kind, loop: r.loop, ...r.stats, ...r.info };
  fs.writeFileSync(statFile, JSON.stringify(stats, null, 1));
  writeReport(stats);
  if (noPack) process.exit(0);
  // Godot 存成 .res
  if (!fs.existsSync(godot)) { console.error('找不到 Godot：' + godot + '（用 --godot 指定，或加 --no-pack 只合成 WAV）'); process.exit(1); }
  fs.rmSync(PACK_DIR, { recursive: true, force: true });
  fs.mkdirSync(PACK_DIR, { recursive: true });
  fs.writeFileSync(path.join(PACK_DIR, 'project.godot'), 'config_version=5\n[application]\nconfig/name="audio_pack"\n');
  fs.copyFileSync(path.join(ROOT, 'tools/audio/synth/pack_audio.gd'), path.join(PACK_DIR, 'pack_audio.gd'));
  const packJobs = results.map((r) => ({ wav: r.file.replace(/\\/g, '/'), out: `res://${r.kind}_${r.id}.res`, compress: r.kind === 'sfx' ? 0 : 2, loop: r.loop, frames: r.frames, loop_begin: Math.round((r.info.loopStart || 0) * SR) }));
  const jf = path.join(PACK_DIR, 'jobs.json');
  fs.writeFileSync(jf, JSON.stringify(packJobs));
  const outp = execFileSync(godot, ['--headless', '--path', PACK_DIR, '--script', 'res://pack_audio.gd', '--', jf], { timeout: 300000, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  console.log(outp.split('\n').filter((l) => l.startsWith('PACKED')).join('\n'));
  for (const r of results) {
    const dst = path.join(ASSETS, r.kind, r.id + '.res');
    fs.mkdirSync(path.dirname(dst), { recursive: true });
    fs.copyFileSync(path.join(PACK_DIR, `${r.kind}_${r.id}.res`), dst);
    for (const old of [r.id + '.wav', r.id + '.wav.import']) fs.rmSync(path.join(ASSETS, r.kind, old), { force: true });
  }
  if (all) {
    // 全部重做：删掉清单里没有的旧文件
    for (const k of ['music', 'jingle', 'ambient', 'sfx']) {
      const dir = path.join(ASSETS, k);
      if (!fs.existsSync(dir)) continue;
      for (const f of fs.readdirSync(dir)) {
        const id = f.replace(/\.(wav|res)(\.import)?$/, '');
        if (f.endsWith('.wav') || f.endsWith('.wav.import') || !man[k][id]) fs.rmSync(path.join(dir, f), { force: true });
      }
    }
  }
  fs.writeFileSync(MANIFEST, JSON.stringify(man, null, 1) + '\n');
  console.log('写好了 ' + results.length + ' 个 .res 和清单');
}

function writeReport(stats) {
  const rows = Object.entries(stats).sort(([a, x], [b, y]) => (x.kind + a).localeCompare(y.kind + b));
  const lines = ['# 声音检查（2026-11-09，build.mjs 自动生成）', '',
    '自己听不到，就看数据：响度按 ITU-R BS.1770（LUFS）；峰值不超过 -1 dBFS、削波点数为 0；频段是 20-120、120-500、500-2k、2k-6k、6k 以上各占的能量百分比；',
    '循环的看接缝（首尾跳变相对平时相邻两点差的倍数，几倍以内听不出；首尾 50 毫秒响度差）；不循环的看开头多久出声、结尾是否收干净。', '',
    '| 类 | 编号 | 秒 | LUFS | 峰值 | 削波 | 频段% | 声道相关 | 接缝/开头 | 结构 | 和声提示 |', '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |'];
  for (const [id, s] of rows) {
    const seam = s.loop ? `跳变 ${s.seamJump} 倍，差 ${s.seamDb} dB` : `开头 ${s.headMs} ms，结尾 ${s.tailDb} dB`;
    lines.push(`| ${s.kind} | ${id} | ${s.seconds} | ${s.lufs} | ${s.peak} | ${s.clip} | ${(s.bands || []).join('/')} | ${s.corr ?? '单声道'} | ${seam} | ${s.sections ?? ''} | ${(s.warnings || []).length} |`);
  }
  fs.writeFileSync(path.join(REPORT, '检查.md'), lines.join('\n') + '\n');
}

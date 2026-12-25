// 把“全部音效检查”换进来的外部素材登记进 docs/systems/音效来源登记表.md（标记之间的部分整段重写）。
// 用法：node tools/audio/external/make_sources.mjs（先有 oga_sources.json：每个 OpenGameArt 页面的作者、许可证）
import fs from 'node:fs';
import { PLAN, AMB_PLAN, allTokens } from '../synth/external_plan.mjs';
const meta = JSON.parse(fs.readFileSync('tools/audio/external/oga_sources.json', 'utf8'));
const use = new Map(); // 包 → 编号集合
const add = (pack, id) => { if (!use.has(pack)) use.set(pack, new Set()); use.get(pack).add(id); };
const tok = (t, id) => { t = t.split('@')[0]; const k = t.slice(0, t.indexOf(':')); if (k === 'oga') add(t.slice(4).split('/')[0], id); else if (k === 'fs') add('fs:' + (/(\d{5,7})/.exec(t)?.[1] || t), id); else add(k, id); };
for (const e of PLAN) allTokens(e).forEach((t) => tok(t, e[0]));
for (const [id, kind, o] of AMB_PLAN) { if (kind === 'loop') tok(o.src, id); else { o.srcs.forEach((t) => tok(t, id)); if (o.bed) tok(o.bed.src, id); } }
const ids = (p) => [...use.get(p)].sort().map((i) => '`' + i + '`').join('、');
const kenney = [
  ['kri', 'Kenney「RPG Audio」', 'https://kenney.nl/assets/rpg-audio', 'tools/audio/external/kenney_rpg_audio/（License.txt 原文在里面）', 'CC0 1.0'],
  ['kim', 'Kenney「Impact Sounds」', 'https://kenney.nl/assets/impact-sounds', 'tools/audio/external/kenney_impact/（License.txt）', 'CC0 1.0'],
  ['kui', 'Kenney「Interface Sounds」', 'https://kenney.nl/assets/interface-sounds（OpenGameArt 页面 https://opengameart.org/content/interface-sounds 同一个包）', 'tools/audio/external/kenney_interface/（License.txt）', 'CC0 1.0'],
];
let md = '<!-- 外部素材清单开始（make_sources.mjs 生成，别手改） -->\n## 全部音效检查（2026-11-12）换进来的外部素材\n\n原件和转好的 WAV 在 `tools/audio/external/<来源>/`（小文件）；环境声用的大录音不进仓库，放 `F:/AI-Tools/sfx_lib/oga_new/`，页面链接在下面。换哪个编号、为什么见 [音效替换清单](音效替换清单.md)。\n\n### Kenney 的包\n\n| 包 | 来源 | 许可证原文 | 许可证 | 用在 |\n|---|---|---|---|---|\n';
for (const [k, name, url, lic, l] of kenney) md += `| ${name} | ${url} | ${lic} | ${l} | ${ids(k)} |\n`;
md += '\n### OpenGameArt 的包（全部只标 CC0，下载前逐个核对了页面的许可证；压缩包里多数没有单独的许可证文件，所以以页面标注为准，见各目录的 `来源.txt`）\n\n| 页面 | 作者 | 许可证 | 用在 |\n|---|---|---|---|\n';
for (const s of Object.keys(meta).sort()) if (use.has(s)) md += `| [${meta[s].title}](${meta[s].url}) | ${meta[s].author} | ${meta[s].license} | ${ids(s)} |\n`;
// Freesound：主管下载（2026-11-12），来源.txt 里逐个核对了页面许可证是 Creative Commons 0
const fsMeta = JSON.parse(fs.readFileSync('tools/audio/external/freesound_sources.json', 'utf8'));
md += '\n### Freesound 的录音（主管下载；每个页面的许可证都核对过是 Creative Commons 0；高音质试听 mp3 为主，牛和山羊各有一个原始文件）\n\n文件在 `F:/AI-Tools/sfx_lib/freesound/`（小的拷在 `tools/audio/external/freesound/`），逐个的来源在 `tools/audio/external/freesound/来源.txt`；没写作者的只记了页面编号，链接用 https://freesound.org/s/编号/ 能打开。\n\n| 页面 | 作者 | 许可证 | 用在 |\n|---|---|---|---|\n';
for (const p of [...use.keys()].filter((x) => x.startsWith('fs:')).sort()) { const id = p.slice(3), m = fsMeta[id] || {}; md += `| [${m.label || 'Freesound ' + id}](${m.url || 'https://freesound.org/s/' + id + '/'}) | ${m.author || '（见页面）'} | CC0 1.0 | ${ids(p)} |\n`; }
md += '<!-- 外部素材清单结束 -->\n';
const f = 'docs/systems/音效来源登记表.md';
let doc = fs.readFileSync(f, 'utf8');
const a = doc.indexOf('<!-- 外部素材清单开始'), b = doc.indexOf('<!-- 外部素材清单结束 -->');
doc = a >= 0 ? doc.slice(0, a) + md + doc.slice(b + '<!-- 外部素材清单结束 -->\n'.length) : doc.replace('## OpenGameArt（全部 CC0）', md + '\n## OpenGameArt（全部 CC0）');
fs.writeFileSync(f, doc);
// 每个 OpenGameArt 页面的目录里写来源说明
for (const s of Object.keys(meta)) if (use.has(s) && fs.existsSync('tools/audio/external/oga_' + s)) fs.writeFileSync(`tools/audio/external/oga_${s}/来源.txt`, `${meta[s].title}\n作者：${meta[s].author}\n来源：${meta[s].url}\n许可证：${meta[s].license}（OpenGameArt 页面标注，http://creativecommons.org/publicdomain/zero/1.0/）\n拿到文件的日期：2026-11-12（下载自上面的页面；压缩包里没有单独的许可证文件时以页面标注为准）\n`);
console.log('登记了 ' + use.size + ' 个包');

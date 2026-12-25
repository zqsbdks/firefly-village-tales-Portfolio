# 项目大整理第一步：盘点（2026-11-18 主管，只读不改）
#   python tools/cleanup/inventory_20261118.py  → reports/cleanup_20261118/盘点清单.md
import os, re, subprocess, json
from pathlib import Path

ROOT = Path("F:/gg_game_cloud")
OUT = Path(__file__).resolve().parents[2] / "reports/cleanup_20261118"
OUT.mkdir(parents=True, exist_ok=True)


def git(*a):
    return subprocess.run(["git", "-C", str(ROOT), *a], capture_output=True, text=True, encoding="utf-8").stdout


def size(p: Path) -> int:
    t = 0
    for dp, dn, fn in os.walk(p):
        for f in fn:
            try: t += os.path.getsize(os.path.join(dp, f))
            except OSError: pass
    return t


GB = 1024 ** 3
L = ["# 项目大整理盘点清单（2026-11-18）", ""]

# 一、分支和工作目录
merged = [b.strip(" *+") for b in git("branch", "--merged", "main").splitlines()]
alll = [b.strip(" *+") for b in git("branch").splitlines()]
keep = {"main", "claude/stardew-style-map-creation-111b4e", "codex/regress_fix"}
L += ["## 一、分支", f"- 全部 {len(alll)} 个，已合进 main {len(merged)} 个。", "- 准备删（已合并、不是主线和主管分支）：" + "、".join(b for b in merged if b not in keep), ""]
unmerged = [b for b in alll if b not in merged and b not in keep]
if unmerged: L += ["- **没合并的（不删，单列）**：" + "、".join(unmerged), ""]
wt = [l.split(" ", 1)[1] for l in git("worktree", "list", "--porcelain").splitlines() if l.startswith("worktree ")]
L += ["## 二、工作目录（git worktree）"] + [f"- {w}" for w in wt] + [""]

# 三、大目录
L += ["## 三、大目录（GB）"]
for p in [ROOT / "art_work", ROOT / "reports", ROOT / ".claude/worktrees", ROOT / ".git", ROOT / ".godot", Path("F:/gg_codex"), Path("F:/gg_agy")]:
    if p.exists(): L.append(f"- {p}: {size(p)/GB:.1f}")
L.append("")

# 四、文档里的过期字样
pat = re.compile(r"还差|没做|未做|待补|下一步|还没")
L += ["## 四、含“还差/没做/下一步”的文档（不含 design_source、history）"]
n = 0
for f in sorted((ROOT / "docs").rglob("*.md")):
    rel = f.relative_to(ROOT).as_posix()
    if "/design_source/" in rel or "/history/" in rel: continue
    hits = sum(1 for line in f.read_text(encoding="utf-8", errors="ignore").splitlines() if pat.search(line))
    if hits: L.append(f"- {rel}：{hits} 处"); n += hits
L += [f"- 合计 {n} 处", ""]

# 五、同一功能多版文档（文件名带 v2、第二版、方案、对照、草案）
L += ["## 五、疑似同一功能多版本的文档"]
for f in sorted((ROOT / "docs/gameplay").rglob("*.md")):
    if re.search(r"(_v\d|第[一二三四五]版|草案|对照|候选|旧)", f.stem): L.append(f"- {f.relative_to(ROOT).as_posix()}")
L.append("")

# 六、代码里提到占位的地方
L += ["## 六、代码里提到占位、程序画的地方（素材换新时逐个查）"]
for f in sorted(list((ROOT / "ui").rglob("*.gd")) + list((ROOT / "runtime").rglob("*.gd"))):
    t = f.read_text(encoding="utf-8", errors="ignore")
    c = len(re.findall(r"占位|placeholder|程序画|临时图", t))
    if c: L.append(f"- {f.relative_to(ROOT).as_posix()}：{c} 处")
L.append("")

(OUT / "盘点清单.md").write_text("\n".join(L), encoding="utf-8")
print("写好", OUT / "盘点清单.md", "过期字样", n)

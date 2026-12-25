"""回归清单一键入口（2026-11-20 验收会话建，清单见 docs/qa/回归清单.md）。

一条命令：先跑清单里点名的测试组，再出五段固定画面（人物大小、光照、风车、上床、开场），每段拼一张总览图，
有上一轮结果时再拼一张“上次｜这次”对比图，最后写 reports/regression_<日期>/结果.md。有不通过的项退出码为 1。

用法（在工程根目录，PIL 走 uv 缓存）：
    uv run --offline --with pillow python tools/qa/regression/run_regression.py
常用参数：
    --skip-tests            只出画面（测试另跑过时）
    --skip-shots            只跑测试
    --only 风车,上床         只出这几段画面
    --suite 名字 ...         只跑这些测试组（默认取清单里点名的全部）
    --tag 20261120_合并前     输出目录名后缀（默认今天日期）
    --baseline <目录>        和哪一轮比（默认 reports/ 下最近一轮 regression_*）
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
PROJECT = ROOT  # 被测工程（--project 可指到别的分支的工作目录；清单、输出仍在本工程）
GODOT_DEFAULT = "F:/gg_game_cloud/tools/godot/Godot_v4.6.3-stable_win64_console.exe"
CHECKLIST = ROOT / "docs" / "qa" / "回归清单.md"
# 固定画面：段名 → 脚本、时限（秒）
SHOTS = {
    "人物大小": ("shot_body.gd", 600),
    "光照": ("shot_lighting.gd", 900),
    "风车": ("shot_windmill.gd", 900),
    "上床": ("shot_beds.gd", 1800),
    "开场": ("shot_opening.gd", 1800),
}
FONT = "C:/Windows/Fonts/msyh.ttc"
# 逐帧图、日志、录像放仓库外（项目惯例：原片和逐帧图不进仓库）；仓库里只留结果.md 和每段一张 ≤1MB 的总览图
EVIDENCE_ROOT = Path("F:/gg_api/验收证据")
MAX_SHEET = 1024 * 1024


def sh(cmd: list[str], log: Path, timeout: int) -> int:
    with log.open("w", encoding="utf-8", errors="replace") as f:
        try:
            return subprocess.run(cmd, cwd=PROJECT, stdout=f, stderr=subprocess.STDOUT, timeout=timeout).returncode
        except subprocess.TimeoutExpired:
            f.write(f"\n超时 {timeout} 秒\n")
            return -1


def checklist_suites() -> list[str]:
    """清单表格“怎么检查”一列里用反引号写的测试组名（tests/ 下有 test_<名>.gd 的才算）。"""
    have = {p.stem[5:] for p in (PROJECT / "tests").rglob("test_*.gd")}
    names = set(re.findall(r"`([a-z0-9_]+)`", CHECKLIST.read_text(encoding="utf-8")))
    missing = sorted(n for n in names if n not in have and not n.startswith("shot_"))
    if missing:
        print("清单里写了但 tests/ 下没有的组（跳过）：", "、".join(missing))
    return sorted(n for n in names if n in have)


def run_tests(godot: str, suites: list[str], out: Path) -> dict:
    cmd = [sys.executable, str(PROJECT / "tools/test/run_windows_tests.py"), "--godot", godot, "--jobs", "8"]
    for s in suites:
        cmd += ["--suite", s]
    log = out / "测试.log"
    print(f"跑测试 {len(suites)} 组……")
    t = time.time()
    code = sh(cmd, log, 4 * 3600)
    text = log.read_text(encoding="utf-8", errors="replace")
    m = re.findall(r"Summary: (.+summary\.json)", text)
    rows = []
    if m and Path(m[-1].strip()).exists():
        summary = json.loads(Path(m[-1].strip()).read_text(encoding="utf-8"))
        for st in summary.get("stages", []):
            if st["stage"].startswith("suite_"):
                rows.append({"组": st["stage"][6:], "通过": bool(st.get("passed")), "断言": st.get("checks"), "秒": st.get("elapsed_seconds")})
    done = {r["组"] for r in rows}
    for s in suites:
        if s not in done:
            rows.append({"组": s, "通过": False, "断言": None, "秒": None, "说明": "没跑到（看 测试.log）"})
    print(f"测试结束，退出码 {code}，用时 {time.time() - t:.0f} 秒")
    return {"退出码": code, "组": sorted(rows, key=lambda r: (r["通过"], r["组"])), "summary": m[-1].strip() if m else ""}


def run_shot(godot: str, name: str, out: Path) -> dict:
    script, limit = SHOTS[name]
    d = out / name
    d.mkdir(parents=True, exist_ok=True)
    cmd = [godot, "--path", str(PROJECT), "--position", "-6000,-6000", "--resolution", "1280x720", "--fixed-fps", "30",
           "--script", f"res://tools/qa/regression/{script}", "--", f"out={d.as_posix()}"]
    print(f"出画面：{name}……")
    t = time.time()
    code = sh(cmd, d / "godot.log", limit)
    checks = []
    if (d / "checks.json").exists():
        checks = json.loads((d / "checks.json").read_text(encoding="utf-8"))
    else:
        checks = [{"id": name, "pass": False, "what": f"{name} 没跑完（退出码 {code}，看 {name}/godot.log）", "value": None}]
    errs = [l for l in (d / "godot.log").read_text(encoding="utf-8", errors="replace").splitlines() if "SCRIPT ERROR" in l]
    if errs:
        checks.append({"id": name, "pass": False, "what": f"脚本报错 {len(errs)} 处：{errs[0][:160]}", "value": None})
    print(f"  {name}：{sum(1 for c in checks if c['pass'])}/{len(checks)} 通过，{time.time() - t:.0f} 秒")
    return {"段": name, "检查": checks, "退出码": code}


def _font(size: int):
    from PIL import ImageFont
    try:
        return ImageFont.truetype(FONT, size)
    except OSError:
        return ImageFont.load_default()


def save_small(im, dest: Path) -> None:
    """存成 JPEG，压到 1MB 以内（先降质量，再缩小）。"""
    im = im.convert("RGB")
    q = 85
    while True:
        im.save(dest, "JPEG", quality=q, optimize=True)
        if dest.stat().st_size <= MAX_SHEET:
            return
        if q > 60:
            q -= 10
        else:
            im = im.resize((im.width * 4 // 5, im.height * 4 // 5))


def contact_sheet(frames: list[Path], dest: Path, title: str) -> None:
    from PIL import Image, ImageDraw
    if not frames:
        return
    n = len(frames)
    cols = 4 if n <= 8 else (6 if n <= 40 else 12)
    width = 1920
    tw = width // cols
    thumbs = []
    cap = 22 if cols <= 6 else 16
    prefix = dest.parent.name + "_"
    for p in frames:
        im = Image.open(p).convert("RGB")
        th = max(1, round(im.height * tw / im.width))
        stem = p.stem.removeprefix(prefix)
        limit = max(4, int(tw / (cap - 4) * 1.6))  # 字幕截到一格宽以内，不叠到隔壁
        thumbs.append((stem if len(stem) <= limit else stem[:limit - 1] + "…", im.resize((tw, th), Image.LANCZOS)))
    rows = (n + cols - 1) // cols
    row_h = max(t.height for _, t in thumbs) + cap + 6
    sheet = Image.new("RGB", (width, 50 + rows * row_h), (30, 30, 30))
    dr = ImageDraw.Draw(sheet)
    dr.text((10, 10), title, fill=(255, 255, 255), font=_font(26))
    for i, (stem, t) in enumerate(thumbs):
        x, y = (i % cols) * tw, 50 + (i // cols) * row_h
        sheet.paste(t, (x, y))
        dr.text((x + 4, y + t.height + 2), stem, fill=(230, 230, 200), font=_font(cap - 4))
    save_small(sheet, dest)


def compare_sheet(name: str, cur: Path, base: Path, dest: Path) -> list[tuple[str, float]]:
    """同名帧“上次｜这次”并排，按差别从大到小最多 16 对；返回每帧平均差（0～255）。"""
    from PIL import Image, ImageChops, ImageDraw, ImageStat
    pairs = []
    for p in sorted((cur / "frames").glob("*.png")):
        q = base / "frames" / p.name
        if not q.exists():
            continue
        a, b = Image.open(q).convert("RGB"), Image.open(p).convert("RGB")
        if a.size != b.size:
            pairs.append((p.stem, 255.0, a, b))
            continue
        diff = sum(ImageStat.Stat(ImageChops.difference(a, b)).mean) / 3
        pairs.append((p.stem, diff, a, b))
    if not pairs:
        return []
    show = sorted(pairs, key=lambda x: -x[1])[:16]
    tw = 640
    rows = []
    for stem, diff, a, b in show:
        h = round(a.height * tw / a.width)
        rows.append((stem, diff, a.resize((tw, h)), b.resize((tw, round(b.height * tw / b.width)))))
    H = sum(max(r[2].height, r[3].height) + 30 for r in rows) + 50
    sheet = Image.new("RGB", (tw * 2 + 10, H), (30, 30, 30))
    dr = ImageDraw.Draw(sheet)
    dr.text((10, 10), f"{name}：左上次（{base.parent.name}） 右这次，按差别从大到小", fill=(255, 255, 255), font=_font(24))
    y = 50
    for stem, diff, a, b in rows:
        dr.text((6, y), f"{stem}  平均差 {diff:.1f}", fill=(255, 220, 120) if diff > 8 else (200, 200, 200), font=_font(20))
        sheet.paste(a, (0, y + 28))
        sheet.paste(b, (tw + 10, y + 28))
        y += max(a.height, b.height) + 30
    save_small(sheet, dest)
    return [(s, d) for s, d, _, _ in pairs]


def git(*args: str) -> str:
    return subprocess.run(["git", *args], cwd=PROJECT, capture_output=True, text=True, encoding="utf-8").stdout.strip()


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot", default=GODOT_DEFAULT)
    ap.add_argument("--tag", default=dt.date.today().strftime("%Y%m%d"))
    ap.add_argument("--skip-tests", action="store_true")
    ap.add_argument("--skip-shots", action="store_true")
    ap.add_argument("--only", default="", help="逗号分隔的画面段名：" + "、".join(SHOTS))
    ap.add_argument("--suite", action="append", default=[])
    ap.add_argument("--baseline", default="")
    ap.add_argument("--project", default="", help="被测工程目录（默认本工程）；画面脚本临时复制进去，跑完删掉")
    ap.add_argument("--out", default="", help="完整输出目录（默认仓库外 F:/gg_api/验收证据/<tag>_回归清单）")
    ap.add_argument("--repo-dir", default="", help="复制结果.md 和总览图回仓库的目录（默认 reports/regression_<tag>；写 - 不复制）")
    a = ap.parse_args()
    global PROJECT
    copied = []
    if a.project:
        PROJECT = Path(a.project).resolve()
        dst = PROJECT / "tools" / "qa" / "regression"
        if dst.resolve() != Path(__file__).resolve().parent:
            dst.mkdir(parents=True, exist_ok=True)
            for f in Path(__file__).resolve().parent.glob("*.gd"):
                if not (dst / f.name).exists():
                    (dst / f.name).write_bytes(f.read_bytes())
                    copied.append(dst / f.name)
    out = Path(a.out).resolve() if a.out else EVIDENCE_ROOT / f"{a.tag}_回归清单"
    out.mkdir(parents=True, exist_ok=True)
    head = git("rev-parse", "--short", "HEAD")
    branch = git("rev-parse", "--abbrev-ref", "HEAD")
    started = dt.datetime.now().strftime("%Y-%m-%d %H:%M")
    tests = None
    saved = out / "测试结果.json"
    if not a.skip_tests:
        tests = run_tests(a.godot, a.suite or checklist_suites(), out)
        tests["提交"] = git("rev-parse", "HEAD")
        saved.write_text(json.dumps(tests, ensure_ascii=False, indent=1), encoding="utf-8")
    elif saved.exists():  # 只重跑画面时沿用这一轮已跑的测试结果——只在同一个提交上跑的才沿用
        old = json.loads(saved.read_text(encoding="utf-8"))
        if old.get("提交") == git("rev-parse", "HEAD"):
            tests = old
            tests["沿用"] = True
        else:
            print(f"测试结果是在 {str(old.get('提交', '未记录'))[:9]} 上跑的，和当前 {head} 不同，不沿用；要测试结果请去掉 --skip-tests 重跑")
            saved.unlink()
    shots = []
    if not a.skip_shots:
        names = [n for n in (a.only.split(",") if a.only else SHOTS) if n]
        for n in names:
            if n not in SHOTS:
                print("没有这段画面：", n)
                continue
            shots.append(run_shot(a.godot, n, out))
    # 这次没重跑的段沿用目录里已有的结果（只重跑几段时结果.md 仍是完整的一轮）
    rerun = {x["段"] for x in shots}
    for n in SHOTS:
        f = out / n / "checks.json"
        if n not in rerun and f.exists():
            shots.append({"段": n, "检查": json.loads(f.read_text(encoding="utf-8")), "退出码": None, "沿用": True})
    shots.sort(key=lambda x: list(SHOTS).index(x["段"]))
    # 总览图和对比图
    base_root = Path(a.baseline) if a.baseline else None
    if base_root is None:
        older = sorted((p for p in EVIDENCE_ROOT.glob("*_回归清单") if p.is_dir() and p != out and (p / "结果.md").exists()), key=lambda p: p.stat().st_mtime)
        base_root = older[-1] if older else None
    changed = {}
    for s in shots:
        if s.get("沿用"):
            continue
        d = out / s["段"]
        frames = sorted((d / "frames").glob("*.png"))
        contact_sheet(frames, d / "总览.jpg", f"{s['段']}（{head}，{started}）")
        if base_root is not None and (base_root / s["段"] / "frames").exists():
            diffs = compare_sheet(s["段"], d, base_root / s["段"], d / "对比上次.jpg")
            changed[s["段"]] = [x for x in diffs if x[1] > 8]
    # 结果.md
    bad_tests = [r for r in (tests or {}).get("组", []) if not r["通过"]]
    bad_checks = [(s["段"], c) for s in shots for c in s["检查"] if not c["pass"]]
    L = [f"# 回归清单结果 {a.tag}", "",
         f"- 被测工程 `{PROJECT}`，分支 `{branch}`，提交 `{head}`；开始 {started}，结束 {dt.datetime.now().strftime('%H:%M')}",
         f"- 完整输出（逐帧图、日志、检查数据）在仓库外 `{out}`；仓库里只留本文件和每段总览图",
         f"- 清单：[docs/qa/回归清单.md](../../docs/qa/回归清单.md)；入口 `tools/qa/regression/run_regression.py`",
         f"- 结论：{'全部通过' if not bad_tests and not bad_checks else f'不通过：测试组 {len(bad_tests)} 组、画面检查 {len(bad_checks)} 项'}"
         + ("" if base_root is None else f"；对比的上一轮 `{base_root.name}`"), ""]
    if tests is None and a.skip_tests:
        L += ["## 测试组", "", "本轮没跑测试（--skip-tests，且没有同一提交上的测试结果可沿用）。", ""]
    if tests is not None:
        L += ["## 测试组", "", f"测试跑在提交 `{str(tests.get('提交', ''))[:9]}` 上" + ("（沿用，和本轮画面同一提交）" if tests.get("沿用") else "") + "；" + f"运行器退出码 {tests['退出码']}；汇总 `{tests['summary']}`", "", "| 组 | 结果 | 断言 | 秒 |", "|---|---|---|---|"]
        for r in tests["组"]:
            L.append(f"| {r['组']} | {'通过' if r['通过'] else '**不通过**'} {r.get('说明', '')} | {r['断言'] or ''} | {r['秒'] or ''} |")
        L.append("")
    for s in shots:
        L += [f"## 画面：{s['段']}" + ("（沿用先前结果）" if s.get("沿用") else ""), "", f"总览 [{s['段']}_总览.jpg]({s['段']}_总览.jpg)"
              + (f"；对比上次 [{s['段']}_对比上次.jpg]({s['段']}_对比上次.jpg)" if (out / s['段'] / '对比上次.jpg').exists() else "")
              + f"；逐帧图 `{out / s['段'] / 'frames'}`", "",
              "| 清单项 | 结果 | 检查 |", "|---|---|---|"]
        for c in s["检查"]:
            L.append(f"| {c['id']} | {'通过' if c['pass'] else '**不通过**'} | {c['what']} |")
        if changed.get(s["段"]):
            L += ["", "和上一轮比画面变化大的帧（平均差 > 8，人工看对比图）：" + "、".join(f"{n}（{v:.0f}）" for n, v in changed[s["段"]])]
        L.append("")
    (out / "结果.md").write_text("\n".join(L), encoding="utf-8")
    for s in shots:  # 总览图平铺到输出根目录，和结果.md 里的链接一致
        for name in ("总览.jpg", "对比上次.jpg"):
            src = out / s["段"] / name
            if src.exists():
                (out / f"{s['段']}_{name}").write_bytes(src.read_bytes())
    if a.repo_dir != "-":
        import shutil
        repo = (ROOT / a.repo_dir) if a.repo_dir else ROOT / "reports" / f"regression_{a.tag}"
        repo.mkdir(parents=True, exist_ok=True)
        shutil.copy2(out / "结果.md", repo / "结果.md")
        for f in out.glob("*_*.jpg"):
            shutil.copy2(f, repo / f.name)
        print(f"结果.md 和总览图复制到 {repo}")
    for f in copied:  # 复制进被测工程的画面脚本删掉（含 Godot 生成的 .uid）
        for g in (f, f.with_name(f.name + ".uid")):
            if g.exists():
                g.unlink()
    try:
        (PROJECT / "tools" / "qa" / "regression").rmdir()
    except OSError:
        pass
    print(f"结果写在 {out / '结果.md'}")
    return 1 if bad_tests or bad_checks else 0


if __name__ == "__main__":
    sys.exit(main())

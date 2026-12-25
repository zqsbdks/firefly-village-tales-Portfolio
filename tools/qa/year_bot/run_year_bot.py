"""整年自动试玩检查器的运行入口：并行跑三条年度路线，收集日志里的脚本报错，生成报告。

用法（在项目根目录）：
    python tools/qa/year_bot/run_year_bot.py                         # 三条路线各玩一整年（112 天），报告写到 reports/year_bot_<今天>/
    python tools/qa/year_bot/run_year_bot.py --days 28 --routes balanced
    python tools/qa/year_bot/run_year_bot.py --report-only .test_runs/year_bot/<某次运行>   # 只用已有结果重出报告
    python tools/qa/year_bot/run_year_bot.py --resume .test_runs/year_bot/<某次运行>        # 被打断后从各路线最近的季末断点接着跑

运行记录（每条路线的日志、result.json、关键日结档位置）放在 .test_runs/year_bot/<时间>/，报告只放汇总。
同一路线、同一种子、同一份代码跑出来的结果一样，问题清单里的“怎么复现”按这个写。
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
ROUTES = ["balanced", "farming", "explore_social"]
sys.path.insert(0, str(HERE))
import make_report  # noqa: E402


def find_godot(explicit: str | None) -> Path:
    if explicit:
        return Path(explicit)
    names = ["Godot_v4.6.3-stable_win64_console.exe", "Godot_v4.6.3-stable_win64.exe", "godot"]
    roots = [ROOT]
    # 工作树里没有引擎时去主检出找（git 公共目录的上一级）
    try:
        common = subprocess.run(["git", "rev-parse", "--git-common-dir"], cwd=ROOT, capture_output=True, text=True, check=True).stdout.strip()
        roots.append((ROOT / common).resolve().parent)
    except Exception:
        pass
    for r in roots:
        for n in names:
            p = r / "tools" / "godot" / n
            if p.exists():
                return p
    env = os.environ.get("GODOT_BIN")
    if env:
        return Path(env)
    raise SystemExit("找不到 Godot，可用 --godot 或环境变量 GODOT_BIN 指定")


def kill_tree(proc: subprocess.Popen) -> None:
    if os.name == "nt":
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(proc.pid)], capture_output=True)
    else:
        proc.kill()


def git_head() -> str:
    try:
        return subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True, check=True).stdout.strip()
    except Exception:
        return ""


def script_errors(log: Path) -> list[dict]:
    """日志里的 SCRIPT ERROR：配上它前面最近的“@@ day=”标记，算出是哪一天。"""
    out: list[dict] = []
    if not log.exists():
        return out
    day = 0
    lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
    for i, line in enumerate(lines):
        m = re.match(r"@@ day=(\d+)", line)
        if m:
            day = int(m.group(1))
            continue
        if line.startswith("SCRIPT ERROR") or (line.startswith("ERROR:") and "Unreferenced" not in line and "leaked" not in line):
            where = lines[i + 1].strip() if i + 1 < len(lines) else ""
            out.append({"day": day, "text": line.strip(), "where": where})
    return out


def collect(run_dir: Path) -> dict:
    """读各路线目录里的 result.json（跑到一半的是每季末写的阶段结果），配上日志里的脚本报错。"""
    results = {}
    for d in sorted(p for p in run_dir.iterdir() if p.is_dir() and p.name in ROUTES):
        res = d / "result.json"
        errs = script_errors(d / "log.txt")
        data = None
        if res.exists():
            try:
                data = json.loads(res.read_text(encoding="utf-8"))
            except Exception:
                data = None
        if data is None:
            data = {"route": d.name, "missing": True, "timeout": (d / "timeout.txt").exists()}
        data["script_errors"] = errs
        results[d.name] = data
    return results


def ckpt_day(d: Path) -> int:
    """这条路线最近断点在第几天早上（没有断点为 1）。"""
    p = d / "checkpoint" / "latest.txt"
    try:
        return int(p.read_text(encoding="utf-8").strip().split("_")[-1])
    except Exception:
        return 1


def finished(d: Path) -> bool:
    try:
        return not json.loads((d / "result.json").read_text(encoding="utf-8")).get("partial", True)
    except Exception:
        return False


def main() -> int:
    sys.stdout.reconfigure(line_buffering=True)
    ap = argparse.ArgumentParser(description="整年自动试玩检查器")
    ap.add_argument("--routes", default=",".join(ROUTES))
    ap.add_argument("--days", type=int, default=112)
    ap.add_argument("--seed", default="20261109")
    ap.add_argument("--save-check", type=int, default=1, help="每几天做一次存档读档对照，0 为不做")
    ap.add_argument("--jobs", type=int, default=3)
    ap.add_argument("--timeout", type=int, default=6 * 3600, help="每条路线最多跑多少秒（续跑时从这次启动算）")
    ap.add_argument("--godot")
    ap.add_argument("--out", help="报告目录，默认 reports/year_bot_<今天>")
    ap.add_argument("--report-only", help="不跑，只用这个运行目录里的结果重出报告")
    ap.add_argument("--resume", help="被打断后接着跑：给原来的运行目录，参数照那次的，每条路线从最近的季末断点接着跑")
    a = ap.parse_args()

    if a.resume:
        run_dir = Path(a.resume)
        saved = json.loads((run_dir / "run_args.json").read_text(encoding="utf-8"))
        for k in ("routes", "days", "seed", "save_check", "out", "commit"):
            if k in saved:
                setattr(a, k, saved[k])
    out = Path(a.out) if a.out else ROOT / "reports" / ("year_bot_" + dt.date.today().strftime("%Y%m%d"))
    if a.report_only:
        run_dir = Path(a.report_only)
    else:
        godot = find_godot(a.godot)
        if not (ROOT / ".godot" / "imported").exists():
            print("工程还没导入过资源，先导入一次（几分钟）……")
            subprocess.run([str(godot), "--headless", "--path", str(ROOT), "--editor", "--import"], cwd=ROOT, capture_output=True)
        if not a.resume:
            stamp = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
            run_dir = ROOT / ".test_runs" / "year_bot" / stamp
            run_dir.mkdir(parents=True, exist_ok=True)
            a.commit = git_head()
            (run_dir / "run_args.json").write_text(json.dumps({"routes": a.routes, "days": a.days, "seed": a.seed, "save_check": a.save_check,
                                                              "out": str(out), "commit": a.commit}, ensure_ascii=False, indent=1), encoding="utf-8")
        routes = [r for r in a.routes.split(",") if r]
        commit = getattr(a, "commit", "") or git_head()
        # 物品来源静态分析（几秒）先跑：阶段报告和最后的报告都用它区分“游戏里拿不到”和“自动玩家没去做”
        if not (run_dir / "物品来源.json").exists():
            try:
                subprocess.run([str(godot), "--headless", "--path", str(ROOT), "--script", "res://tools/qa/year_bot/source_check.gd",
                                "--", "--out", str(run_dir)], cwd=ROOT, capture_output=True, timeout=300)
            except Exception as exc:  # 分析失败不挡报告
                print(f"物品来源分析没跑成：{exc}")
        pending = [r for r in routes if not finished(run_dir / r)]
        running: dict[str, tuple[subprocess.Popen, float, object]] = {}
        print(f"运行目录 {run_dir}；路线 {', '.join(pending)}；{a.days} 天；种子 {a.seed}；提交 {commit}" + ("（续跑）" if a.resume else ""))
        stage_year = min([(ckpt_day(run_dir / r) - 1) // 112 for r in routes] + [99])
        last_poll = 0.0
        while pending or running:
            while pending and len(running) < max(1, a.jobs):
                r = pending.pop(0)
                d = run_dir / r
                d.mkdir(parents=True, exist_ok=True)
                resume = (d / "checkpoint" / "latest.txt").exists()
                log = open(d / "log.txt", "a" if resume else "w", encoding="utf-8")
                cmd = [str(godot), "--headless", "--path", str(ROOT), "--script", "res://tools/qa/year_bot/year_bot.gd", "--",
                       "--route", r, "--days", str(a.days), "--out", str(d), "--seed", str(a.seed), "--save-check", str(a.save_check), "--commit", commit]
                if resume:
                    cmd += ["--resume", "1"]
                running[r] = (subprocess.Popen(cmd, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT), time.time(), log)
                print(f"  {dt.datetime.now():%H:%M} 开始 {r}" + (f"（从第 {ckpt_day(d)} 天接着跑）" if resume else ""))
            time.sleep(5)
            for r in list(running):
                proc, t0, log = running[r]
                if proc.poll() is not None:
                    log.close()
                    print(f"  {dt.datetime.now():%H:%M} 结束 {r}：退出码 {proc.returncode}，这次用时 {time.time() - t0:.0f} 秒")
                    del running[r]
                elif time.time() - t0 > a.timeout:
                    kill_tree(proc)
                    log.close()
                    (run_dir / r / "timeout.txt").write_text(f"超过 {a.timeout} 秒被结束\n", encoding="utf-8")
                    print(f"  超时结束 {r}")
                    del running[r]
            # 每分钟看一次断点：三条路线都过了新的一年就出一份阶段报告（覆盖上一份）
            if time.time() - last_poll > 60:
                last_poll = time.time()
                year = min((a.days // 112 if finished(run_dir / r) else (ckpt_day(run_dir / r) - 1) // 112) for r in routes)
                if year > stage_year:
                    stage_year = year
                    try:
                        make_report.write(collect(run_dir), run_dir / "阶段报告", run_dir)
                        print(f"  {dt.datetime.now():%H:%M} 三条路线都玩完第 {year} 年，阶段报告：{run_dir / '阶段报告'}")
                    except Exception as exc:
                        print(f"  阶段报告没出成：{exc}")
    results = collect(run_dir)
    out.mkdir(parents=True, exist_ok=True)
    if not (run_dir / "物品来源.json").exists():
        try:
            subprocess.run([str(find_godot(a.godot)), "--headless", "--path", str(ROOT), "--script", "res://tools/qa/year_bot/source_check.gd",
                            "--", "--out", str(run_dir)], cwd=ROOT, capture_output=True, timeout=300)
        except Exception as exc:
            print(f"物品来源分析没跑成：{exc}")
    make_report.write(results, out, run_dir)
    print(f"报告：{out}")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())

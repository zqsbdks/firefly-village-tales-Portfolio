"""钓鱼难度模拟的并行运行和汇总（2026-11-15，见 docs/gameplay/钓鱼手感方案.md 第十节）。

每个星级开一个 Godot 跑 fishing_sim.gd，跑完合成一张 Markdown 表（每格“bite 3 → bite 4”）。
  python tools/qa/fishing_sim/run_sim.py --godot <Godot 控制台程序> --n 300 [--tug overload_seconds=0.4,jerk_size=0.03:0.06] [--out .test_runs/fishing_sim/x]
其余参数（--bites、--skills、--rod）原样转给 fishing_sim.gd。
"""
import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
NAMES = {"novice": "新手", "average": "一般", "skilled": "熟练", "perfect": "熟练求完美", "bot": "试玩器", "bot_old": "试玩器旧拉法", "bot_v8": "试玩器（bite 8 拉法）", "casual": "普通玩家", "sharp": "熟练玩家", "calm": "沉得住气"}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", required=True)
    ap.add_argument("--n", default="300")
    ap.add_argument("--stars", default="1,2,3,4,5")
    ap.add_argument("--skills", default="novice,average,skilled,bot")
    ap.add_argument("--bites", default="5,6")
    ap.add_argument("--stages", default="start,mid,late", help="玩家阶段：start 开局、mid 中期、late 后期（见 fishing_sim.gd 的 STAGES）")
    ap.add_argument("--late_tackle", default="", help="后期装的浮漂钓具（物品编号，none 是不装）")
    ap.add_argument("--tug", default="")
    ap.add_argument("--sig", default="", help="覆盖 bite 5 招牌动作数值，写法同 --tug；reel1=一星收线速度")
    ap.add_argument("--fish", default="", help="覆盖 bite 6 难度换算表 bite6.fish，JSON，如 {\"tension_gain\":[0.7,2.0]}")
    ap.add_argument("--growth", default="", help="覆盖 bite 6 成长表 bite6.growth，JSON，如 {\"skill\":{\"window\":0.05}}")
    ap.add_argument("--out", default=str(ROOT / ".test_runs" / "fishing_sim" / time.strftime("%Y%m%d_%H%M%S")))
    a = ap.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    procs = []
    # 每个“星级×玩家阶段”开一个 Godot（2026-11-15 起有三个阶段，一个星级一个进程太慢）
    parts = [(star, stage) for star in a.stars.split(",") for stage in a.stages.split(",")]
    for star, stage in parts:
        args = [a.godot, "--headless", "--path", str(ROOT), "-s", "res://tools/qa/fishing_sim/fishing_sim.gd", "--",
                "--n", a.n, "--stars", star, "--skills", a.skills, "--bites", a.bites, "--stages", stage, "--out", str(out / f"star{star}_{stage}.json")]
        if a.tug:
            args += ["--tug", json.dumps(parse_tug(a.tug))]
        if a.sig:
            args += ["--sig", json.dumps(parse_tug(a.sig))]
        if a.late_tackle:
            args += ["--late_tackle", a.late_tackle]
        for key in ("fish", "growth"):
            if getattr(a, key):
                args += ["--" + key, json.dumps(json.loads(getattr(a, key)), separators=(",", ":"))]
        log = open(out / f"star{star}_{stage}.log", "w", encoding="utf-8")
        procs.append((f"{star}_{stage}", subprocess.Popen(args, stdout=log, stderr=subprocess.STDOUT), log))
    for name, p, log in procs:
        p.wait()
        log.close()
        if p.returncode != 0:
            print(f"★{name} 出错，见 {out / f'star{name}.log'}")
    rows = []
    for star, stage in parts:
        f = out / f"star{star}_{stage}.json"
        if f.exists():
            rows += json.loads(f.read_text(encoding="utf-8"))["rows"]
    table = make_matrix(rows, a.bites.split(",")[-1], a.stages.split(",")) + "\n" + make_table(rows, a.bites.split(","))
    (out / "表.md").write_text(table, encoding="utf-8")
    (out / "rows.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1), encoding="utf-8")
    print(table)
    print(f"写好 {out / '表.md'}")
    return 0


def parse_tug(text):
    """--tug 写 JSON，或者 键=值,键=值（范围写 低:高），后者在 PowerShell 里不用管引号。"""
    if text.strip().startswith("{"):
        return json.loads(text)
    out = {}
    for part in text.split(","):
        k, v = part.split("=")
        out[k.strip()] = [float(x) for x in v.split(":")] if ":" in v else float(v)
    return out


def pct(x, n):
    return 100.0 * x / max(1, n)


GROUPS = {1: "一星", 2: "二星", 3: "三星", 4: "四星", 5: "传说鱼·较易（难度 90～95）", 6: "传说鱼·最难（难度 100～110）"}
STAGE_NAMES = {"start": "开局", "mid": "中期", "late": "后期"}


def make_matrix(rows, bite, stages):
    """钓上率总表：行是组×水平，列是玩家阶段（只看最新的 bite），格里写“钓上率（断线 / 跑掉）”。"""
    cells = {(r["stage"], r["stars"], r["skill"]): r for r in rows if str(r["bite"]) == str(bite)}
    keys = sorted({(r["stars"], r["skill"]) for r in rows}, key=lambda k: (k[0], list(NAMES).index(k[1]) if k[1] in NAMES else 9))
    lines = ["| 鱼 | 水平 | " + " | ".join(STAGE_NAMES.get(s, s) for s in stages) + " |", "|" + "---|" * (2 + len(stages))]
    for group, skill in keys:
        vals = []
        for s in stages:
            r = cells.get((s, group, skill))
            if r is None:
                vals.append("-")
                continue
            n = r["n"]
            vals.append(f"{pct(r['caught'], n):.0f}%（断 {pct(r['line_broken'], n):.0f}% / 跑 {pct(r['escaped'], n):.0f}%）")
        lines.append(f"| {GROUPS.get(group, group)} | {NAMES.get(skill, skill)} | " + " | ".join(vals) + " |")
    return f"钓上率（bite {bite}，括号里是断线、跑掉）\n\n" + "\n".join(lines) + "\n"


def make_table(rows, bites):
    cells = {}
    for r in rows:
        cells[(r.get("stage", ""), r["stars"], r["skill"], str(r["bite"]))] = r
    keys = sorted({(r.get("stage", ""), r["stars"], r["skill"]) for r in rows}, key=lambda k: (list(STAGE_NAMES).index(k[0]) if k[0] in STAGE_NAMES else 9, k[1], list(NAMES).index(k[2]) if k[2] in NAMES else 9))
    head = "| 阶段 | 鱼 | 水平 | 钓上率 | 断线率 | 跑掉率 | 平均用时（秒） | 完美率 | 见红 | 每竿松手 | 每竿被拽 | 张力起伏（每秒） |"
    lines = ["每格“" + " → ".join("bite " + b for b in bites) + "”", "", head, "|" + "---|" * 12]
    for stage, star, skill in keys:
        parts = []
        for metric in ["caught", "line_broken", "escaped", "time", "perfect", "red", "releases", "jerks", "swing"]:
            vals = []
            for b in bites:
                r = cells.get((stage, star, skill, b))
                if r is None:
                    vals.append("-")
                    continue
                n = r["n"]
                c = max(1, r["caught"])
                if metric == "releases" and skill.startswith("bot"):
                    vals.append("-")  # 试玩器每步都看张力，没有“松手”这一下
                elif metric == "time":
                    vals.append(f"{r['caught_seconds'] / c:.1f}")
                elif metric == "perfect":
                    vals.append(f"{pct(r['perfect'], c):.0f}%")
                elif metric in ("releases", "jerks", "swing"):
                    vals.append(f"{r[metric] / n:.{2 if metric == 'swing' else 1}f}")
                else:
                    vals.append(f"{pct(r[metric], n):.1f}%")
            parts.append(" → ".join(vals))
        lines.append(f"| {STAGE_NAMES.get(stage, stage)} | {GROUPS.get(star, star)} | {NAMES.get(skill, skill)} | " + " | ".join(parts) + " |")
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    sys.exit(main())

"""系统检查（2026-11-15 全面检查·系统）：在当前目录逐个直接跑和玩法系统相关的会话测试（不复制工程、不是完整回归），
记下每个测试过没过、失败的几行。用法（项目根目录）：
    python tools/qa/system_audit/run_system_tests.py --jobs 2 --out .test_runs/qa_sys_tests
结果：<out>/summary.json 和每个测试的日志。
"""
from __future__ import annotations

import argparse
import concurrent.futures as cf
import json
import re
import subprocess
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
GODOT = "F:/gg_game_cloud/tools/godot/Godot_v4.6.3-stable_win64_console.exe"

# 和玩法系统有关的测试（界面、美术、性能、地图格式另有领域查）
TESTS = """
achievements animal_tools backpack barn battle_ai boat capture_maps capture_spots catch_audit chronicle codex_book cooking
day_settlement debris feeding festival festival_closeout festival_games festival_years first_week fish_book forage fusion gates
gifts grandparents greenhouse gu_jar halls harvest_fertilizer heart_events hero_actions injuries insect_bag insect_boxes
insect_finding insect_rearing insect_roster insect_storage insect_unlock item_sources kinship land letters lightning load_errors
machines main_story market mine museum naturalist notebook npc_mail opening orchard_chop outdoor pet rod rod_gift rules_tables
save_guard save_size season_orders session social_loop social_ties social_year supernatural talents talent_choice tree_planting
tv upgrade_rooms villagers village_duels weather_calendar wild_species wind wishes world_objects world_routes
""".split()

FAIL_PAT = re.compile(r"(FAIL|failed|SCRIPT ERROR|ERROR:|assert|不通过|失败)", re.I)


def run_one(name: str, out: Path, timeout: int) -> dict:
    script = f"res://tests/clear_farm/test_clear_farm_{name}.gd"
    log = out / f"{name}.log"
    t0 = time.time()
    try:
        p = subprocess.run([GODOT, "--headless", "--path", str(ROOT), "--script", script], cwd=ROOT,
                           capture_output=True, timeout=timeout)
        text = (p.stdout + p.stderr).decode("utf-8", errors="replace")
        code = p.returncode
    except subprocess.TimeoutExpired as e:
        text = ((e.stdout or b"") + (e.stderr or b"")).decode("utf-8", errors="replace") + "\n[超时]"
        code = -999
        subprocess.run(["taskkill", "/F", "/IM", "Godot_v4.6.3-stable_win64_console.exe", "/FI", f"WINDOWTITLE eq {name}"], capture_output=True)
    log.write_text(text, encoding="utf-8")
    bad = [ln for ln in text.splitlines() if FAIL_PAT.search(ln) and "Unreferenced" not in ln and "leaked" not in ln
           and "PagedAllocator" not in ln][:12]
    return {"test": name, "code": code, "seconds": round(time.time() - t0, 1), "bad_lines": bad}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--out", default=".test_runs/qa_sys_tests")
    ap.add_argument("--timeout", type=int, default=900)
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    out = ROOT / a.out
    out.mkdir(parents=True, exist_ok=True)
    names = a.only.split(",") if a.only else TESTS
    res = []
    with cf.ThreadPoolExecutor(a.jobs) as ex:
        for r in ex.map(lambda n: run_one(n, out, a.timeout), names):
            res.append(r)
            print(("通过" if r["code"] == 0 else "失败"), r["test"], r["code"], r["seconds"], flush=True)
    (out / "summary.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()

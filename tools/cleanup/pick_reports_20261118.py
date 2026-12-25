# 大整理：挑出没被代码、测试、工具引用的旧报告目录（2026-11-18）
# 输出 .test_runs/reports_drop.txt，每行一个要删的 reports/ 下的目录名
import re
from pathlib import Path

names = {p.name for p in Path("reports").iterdir()}
pat = re.compile(r"reports/([^/\"'\s)]+)")
ref = set()
for root in ["tests", "tools", "ui", "runtime", "core", "config", "examples"]:
    for f in Path(root).rglob("*"):
        if f.is_file() and f.suffix in (".gd", ".py", ".json", ".sh", ".tscn", ".cfg"):
            for m in pat.finditer(f.read_text(encoding="utf-8", errors="ignore")):
                ref.add(m.group(1))
today = {"cleanup_20261118", "interior_redo_20261117", "insect_box_layout_20261117", "seat_fix_20261117",
         "regress_fix_20261117", "cursor_hint_20261117", "insect_box_zoom_20261117", "全物品总览"}
keep = (ref & names) | (today & names)
drop = sorted(names - keep)
Path(".test_runs/reports_drop.txt").write_text("\n".join(drop), encoding="utf-8")
print("保留", len(keep), "删", len(drop))

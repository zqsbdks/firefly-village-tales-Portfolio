"""活人感改写（2026-11-19）辅助：代码里用 Loc.wrap("键", "中文") 写死原文的条目不能只改文本表，
检查器报“中文漂移”的条目一律退回 HEAD 版本（中文、状态、说明都还原）。用法：python -X utf8 tools/data/text_rewrite_restore_wrap.py"""
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
out = subprocess.run([sys.executable, "-X", "utf8", str(ROOT / "tools/data/check_localization.py")],
                     capture_output=True, cwd=ROOT).stdout.decode("utf-8")
keys = set(re.findall(r"中文漂移：\S+ (\S+) 代码里是", out))
index = json.loads((ROOT / "config/localization/index.json").read_text(encoding="utf-8"))
n = 0
for name in index["tables"]:
    path = ROOT / "config/localization" / name
    doc = json.loads(path.read_text(encoding="utf-8"))
    hit = [k for k in doc["entries"] if k in keys]
    if not hit:
        continue
    head = json.loads(subprocess.run(["git", "show", f"HEAD:config/localization/{name}"], capture_output=True, cwd=ROOT).stdout.decode("utf-8"))
    for k in hit:
        doc["entries"][k] = head["entries"][k]
        n += 1
    path.write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
print("退回", n, "条：", sorted(keys)[:40])

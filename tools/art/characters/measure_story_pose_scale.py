"""量每位村民剧情动作表 poses.png 比走路图大多少，把缩放写进 assets/characters/pose_anchors.json 的 "story_scale"（2026-11-16）。

用户看开场录像：村长从怀里拿出信、递过来那一下人“变大一圈”。剧情动作表（4×4，每格 128×160）里的人画得比走路图大约一成。
量法和 measure_pose_scale.py 一样：走路图朝下站立那格（第 0 行第 0 格）和动作表第 9 格“背着手站”（编号 8，站姿、手不挡头），
各取人物不透明部分上面 40% 高度里最宽的一行当头宽；缩放 = 走路图头宽 ÷ 动作表头宽，夹在 0.7～1.0。
游戏里 npc_sprite.gd 画剧情动作（poses、专属动作 props）时以脚底线为基准乘这个数。
用法：uv run --offline --with pillow python -X utf8 tools/art/characters/measure_story_pose_scale.py
"""
import json
from pathlib import Path
from PIL import Image
from measure_pose_scale import head_width

ROOT = Path(__file__).resolve().parents[3]
CHARS = ROOT / "assets/characters"
ANCHORS = CHARS / "pose_anchors.json"

data = json.loads(ANCHORS.read_text(encoding="utf-8"))
rows = []
for d in sorted(CHARS.iterdir()):
    walk, poses = d / "walk.png", d / "poses.png"
    if not (walk.exists() and poses.exists()):
        continue
    hw, _ = head_width(Image.open(walk).convert("RGBA").crop((0, 0, 96, 128)))
    hp, _ = head_width(Image.open(poses).convert("RGBA").crop((0, 160 * 2, 128, 160 * 3)))  # 第 9 格“背着手站”：第 3 行第 1 格
    if hw <= 0 or hp <= 0:
        continue
    s = round(max(0.7, min(1.0, hw / hp)), 3)
    data.setdefault(d.name, {})["story_scale"] = s
    rows.append((d.name, hw, hp, s))
ANCHORS.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
for r in rows:
    print("%-22s 走路头宽 %3d  动作表头宽 %3d  缩放 %.3f" % r)
print("共", len(rows), "人")

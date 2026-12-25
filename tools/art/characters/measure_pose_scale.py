"""量每位村民坐姿图比走路图大多少，把统一缩放写进 assets/characters/pose_anchors.json（2026-11-16）。

用户看录像：坐下那一刻人“变大”。坐姿表 pose.png 里的人画得比走路图 walk.png 大一圈（头更大）。
量法：走路图朝下站立那格（第 0 行第 0 格）和坐姿表“坐椅子朝下”那格（第 0 格），各取人物不透明部分上面 40% 高度里
最宽的一行当头宽（帽子两边都有，一起算）；缩放 = 走路图头宽 ÷ 坐姿图头宽，夹在 0.6～1.0。
写进每人的 "scale"（游戏里 npc_sprite.gd 画坐姿、泡汤图时以脚底线、水面线为基准乘这个数），并打印一张表给美术重出时参考。
用法：uv run --offline --with pillow python -X utf8 tools/art/characters/measure_pose_scale.py
"""
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
CHARS = ROOT / "assets/characters"
CELL = (96, 128)


def head_width(cell: Image.Image):
    a = cell.getchannel("A").point(lambda v: 255 if v > 128 else 0)
    box = a.getbbox()
    if box is None:
        return 0, 0
    x0, y0, x1, y1 = box
    px = a.load()
    best = 0
    for y in range(y0, y0 + max(1, int((y1 - y0) * 0.4))):
        xs = [x for x in range(x0, x1) if px[x, y]]
        if xs:
            best = max(best, xs[-1] - xs[0] + 1)
    return best, y1 - y0


def main() -> None:
    path = CHARS / "pose_anchors.json"
    anchors = json.loads(path.read_text(encoding="utf-8"))
    rows = []
    for who in sorted(anchors):
        walk, pose = CHARS / who / "walk.png", CHARS / who / "pose.png"
        if not walk.exists() or not pose.exists() or not isinstance(anchors[who], dict):
            continue
        w = Image.open(walk).convert("RGBA").crop((0, 0, CELL[0], CELL[1]))
        p = Image.open(pose).convert("RGBA").crop((0, 0, CELL[0], CELL[1]))
        ww, wh = head_width(w)
        pw, ph = head_width(p)
        if ww == 0 or pw == 0:
            continue
        scale = round(min(1.0, max(0.6, ww / pw)), 3)
        anchors[who]["scale"] = scale
        rows.append((who, ww, pw, wh, ph, scale))
    path.write_text(json.dumps(anchors, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("| 人物 | 走路图头宽 | 坐姿图头宽 | 走路图身高 | 坐姿图坐高 | 缩放 |\n| --- | --- | --- | --- | --- | --- |")
    for r in rows:
        print("| %s | %d | %d | %d | %d | %.3f |" % r)
    s = [r[5] for r in rows]
    print("共 %d 人，缩放 %.3f～%.3f，平均 %.3f" % (len(s), min(s), max(s), sum(s) / len(s)))


if __name__ == "__main__":
    main()

# 给旧房子图做“底图 + 部件框”（2026-11-16）：组件的正式输入是房子图、去掉可动部件的底图（assets/map_world/<季节>/house_<名>_底.png）
# 和 anim_parts.json 里每件的 box（格式见 docs/art/房子动态细节_20261116.md）。新房子由出图那边给底图；旧图没有底图，
# 这个脚本按下面 PARTS 的“找点填充、矩形、多边形、GrabCut、圆”框出部件、把那块补成墙面，存成四季底图，并把部件框写进 anim_parts.json。
# 集会所、木工坊、铁匠铺三栋样例就是这样做的。
#
# 用法：uv run --with opencv-python-headless --with numpy --with pillow python tools/art/house_motion/mark_assist.py
#
# 框法（mask）：
#   flood  从 seed 点往外填，遇到深色描边（明度 <= 75）停，限在 win 框里；再外扩 grow 像素把描边、上下盖子带上（灯笼）
#   rect   整块矩形（布帘：框里全是布）
#   poly   多边形（描边不够深、填不住的，如木工坊吊灯）
#   grab   框里用 GrabCut 分前景（形状不规则的晾衣）
#   disk   圆（火：不补底，只给框）
# 补底（fill）：rows 每行按洞左右两边插值（墙板、横梁、屋脊横着走）；below 每列把洞下沿的像素往上抄（布帘后面的门洞）。
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ART = HERE.parents[2] / "assets" / "map_world"
SEASONS = ["spring", "summer", "autumn", "winter"]

LANTERN_X = [171, 235, 287, 341, 395, 446, 498, 550, 620]
## 部件：kind 用 motion_rules.json 的种类；其余键（seasons、daynight、amp_px……）原样写进 anim_parts.json。
PARTS = {
    "house_集会所": [
        *[{"part": "檐下灯笼%d" % (i + 1), "kind": "灯", "mask": "flood", "seed": [x, 278], "win": [x - 34, 250, x + 34, 318], "grow": 4,
           "cap": [x, 248], "fill": "rows", "amp_deg": 12.0} for i, x in enumerate(LANTERN_X)],
        {"part": "左端条纹布帘", "kind": "帘", "mask": "rect", "box": [58, 262, 154, 303], "fill": "rows",
         "by_season": {"summer": {"amp_px": 4.0, "lift": 0.05}}},
        {"part": "右端条纹布帘", "kind": "帘", "mask": "rect", "box": [632, 262, 739, 303], "fill": "rows",
         "by_season": {"summer": {"amp_px": 4.0, "lift": 0.05}}},
    ],
    "house_木工坊": [
        {"part": "店里吊灯", "kind": "灯", "mask": "poly", "fill": "rows", "amp_deg": 7.0,
         "poly": [[457, 388], [475, 388], [477, 396], [491, 403], [493, 414], [471, 417], [449, 417], [439, 414], [440, 403], [455, 396]]},
        {"part": "右门暖帘", "kind": "帘", "mask": "rect", "box": [661, 373, 760, 434], "fill": "below", "daynight": {"show": [7.0, 21.0]}},
        {"part": "屋顶三花猫", "kind": "动物", "mask": "rect", "box": [641, 46, 729, 94], "fill": "rows", "foot": [684, 85], "range": [652, 716]},
    ],
    "house_铁匠铺": [
        {"part": "门口暖帘", "kind": "帘", "mask": "rect", "box": [349, 410, 521, 473], "fill": "below", "daynight": {"show": [7.0, 21.0]}},
        {"part": "二楼晾的蓝布", "kind": "晒", "mask": "grab", "box": [464, 206, 516, 272], "fill": "rows", "skip": 3, "amp_px": 14.0, "lift": 0.28},
        {"part": "二楼晾的毛巾", "kind": "晒", "mask": "grab", "box": [517, 206, 568, 275], "fill": "rows", "skip": 3, "amp_px": 14.0, "lift": 0.28},
        {"part": "二楼晾的围裙", "kind": "晒", "mask": "grab", "box": [569, 206, 631, 283], "fill": "rows", "skip": 3, "amp_px": 14.0, "lift": 0.28},
        {"part": "炉口火苗", "kind": "火", "mask": "disk", "center": [470, 515], "radius": 30},
    ],
}
## 只给切图用、不写进 anim_parts.json 的键
ASSIST_KEYS = ("mask", "seed", "win", "grow", "cap", "poly", "grab", "fill", "skip", "center", "radius")


def part_mask(rgba: np.ndarray, p: dict) -> np.ndarray:
    h, w = rgba.shape[:2]
    m = np.zeros((h, w), np.uint8)
    kind = p.get("mask", "rect")
    if kind == "flood":
        v = cv2.cvtColor(rgba[..., :3], cv2.COLOR_RGB2HSV)[..., 2]
        x0, y0, x1, y1 = p["win"]
        win = np.zeros((h, w), np.uint8)
        win[y0:y1, x0:x1] = 1
        ok = ((v > 75) & (win == 1)).astype(np.uint8)
        _, lab = cv2.connectedComponents(ok, connectivity=4)
        sx, sy = p["seed"]
        m = (lab == lab[sy, sx]).astype(np.uint8)
        g = int(p.get("grow", 3))
        m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * g + 1, 2 * g + 1)))
        ys, xs = np.nonzero(m)
        cx = int(round(xs.mean()))
        # 下盖子（灯笼底下的黑盖）和挂绳
        m[ys.max() - 2: ys.max() + 6, cx - 12: cx + 13] = 1
        if "cap" in p:
            m[p["cap"][1]: ys.min() + 2, cx - 5: cx + 6] = 1
    elif kind == "poly":
        cv2.fillPoly(m, [np.array(p["poly"], np.int32)], 1)
    elif kind == "rect":
        x0, y0, x1, y1 = p["box"]
        m[y0:y1, x0:x1] = 1
    elif kind == "grab":
        x0, y0, x1, y1 = p["box"]
        gm = np.zeros((h, w), np.uint8)
        bgd = np.zeros((1, 65), np.float64)
        fgd = np.zeros((1, 65), np.float64)
        cv2.grabCut(np.ascontiguousarray(rgba[..., :3][..., ::-1]), gm, (x0, y0, x1 - x0, y1 - y0), bgd, fgd, 6, cv2.GC_INIT_WITH_RECT)
        m = ((gm == cv2.GC_FGD) | (gm == cv2.GC_PR_FGD)).astype(np.uint8)
        m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
        # 只留最大的一块，再外扩两像素把描边带上
        n, lab, st, _ = cv2.connectedComponentsWithStats(m)
        if n > 1:
            big = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
            m = (lab == big).astype(np.uint8)
        m = cv2.dilate(m, np.ones((5, 5), np.uint8))
        m[:y0] = 0
        m[y1:] = 0
    m[rgba[..., 3] == 0] = 0
    return m


def fill_base(base: np.ndarray, m: np.ndarray, how: str, skip: int, union: np.ndarray) -> None:
    """补一件部件留下的洞。union 是这栋所有部件的洞（插值只取洞外的原图像素，不会混进别的部件）。"""
    ys, xs = np.nonzero(m)
    if how == "below":
        # 每列从洞的下沿往下找第一个不在洞里的像素，整段往上抄（布帘后面多半是门洞、墙板，竖着延续）
        for x in range(xs.min(), xs.max() + 1):
            col = np.nonzero(m[:, x])[0]
            if len(col) == 0:
                continue
            y = col.max() + 1
            while y < base.shape[0] - 1 and union[y, x]:
                y += 1
            base[col, x] = base[y, x]
        return
    if how == "rows":
        # 每行按洞左右两边的原图像素线性插值（墙板、横梁、屋脊是横着走的）
        w = base.shape[1]
        for y in range(ys.min(), ys.max() + 1):
            row = np.nonzero(m[y])[0]
            if len(row) == 0:
                continue
            for seg in np.split(row, np.nonzero(np.diff(row) > 1)[0] + 1):
                a, b = seg[0] - 1, seg[-1] + 1
                while a > 0 and union[y, a]:
                    a -= 1
                while b < w - 1 and union[y, b]:
                    b += 1
                a, b = max(a - skip, 0), min(b + skip, w - 1)   # 再往外跳几格，避开贴着洞的深色描边
                ca, cb = base[y, a].astype(np.float32), base[y, b].astype(np.float32)
                t = ((seg - a) / float(b - a))[:, None]
                base[y, seg] = (ca * (1 - t) + cb * t).astype(np.uint8)
        return
    grown = cv2.dilate(m, np.ones((3, 3), np.uint8))
    rgb = np.ascontiguousarray(base[..., :3][..., ::-1])
    out = cv2.inpaint(rgb, grown, 5, cv2.INPAINT_TELEA)
    base[..., :3][grown > 0] = out[..., ::-1][grown > 0]


def main() -> None:
    reg_path = HERE / "anim_parts.json"
    reg = json.loads(reg_path.read_text(encoding="utf-8")) if reg_path.exists() else {}
    for house, parts in PARTS.items():
        boxes = {}
        for season in SEASONS:
            src = ART / season / (house + ".png")
            if not src.exists():
                continue
            rgba = np.array(Image.open(src).convert("RGBA"))
            h, w = rgba.shape[:2]
            base = rgba.copy()
            masks = []
            union = np.zeros((h, w), np.uint8)
            for i, p in enumerate(parts):
                if p["mask"] == "disk":
                    m = np.zeros((h, w), np.uint8)
                    cv2.circle(m, tuple(p["center"]), int(p["radius"]), 1, -1)
                    if season == "spring":
                        ys, xs = np.nonzero(m)
                        boxes[i] = [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1]
                    continue
                m = part_mask(rgba, p)
                if season == "spring":
                    ys, xs = np.nonzero(m)
                    boxes[i] = [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1]
                union |= m
                masks.append((m, p))
            for m, p in masks:
                fill_base(base, m, p.get("fill", "rows"), int(p.get("skip", 0)), union)
            Image.fromarray(base).save(ART / season / (house + "_底.png"))
        reg[house] = [{**{k: v for k, v in p.items() if k not in ASSIST_KEYS}, "box": boxes[i]} for i, p in enumerate(parts)]
    reg_path.write_text(json.dumps(reg, ensure_ascii=False, indent=1), encoding="utf-8")
    print("底图和部件框已写好：", ", ".join(PARTS))


if __name__ == "__main__":
    main()

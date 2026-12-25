"""整图渲染的自动检查（2026-11-15 全面检查·地图）。读 render_maps.gd 出的整图和 cells.json，查：
1. 空气墙：挡路、地面本来能走、不是墙身高台、不是屋里墙区，画面上这格却几乎没有东西（“东西”层覆盖不到一成）；
2. 灰盒色块露出来（没画美术的格）；3. 紫块（品红没去干净、缺图）；4. 空白（镜头范围里什么都没画）；
5. 换季：夏秋冬和春天比，画面变了的格占几成，冬天哪些东西没换。
另出给人看的图：每张图四季拼图（JPG）、有问题的图在春天整图上框出问题格。
用法：uv run --offline --with pillow --with numpy python tools/qa/map_audit/analyze_render.py [渲染目录] [报告图目录]
默认 .test_runs/qa_maps/render/ → reports/qa_20261115/地图/整图/，文字结果写进渲染目录上一层 render_analysis.md / .json。
"""
import json
import sys
from collections import Counter
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SRC = Path(sys.argv[1] if len(sys.argv) > 1 else ".test_runs/qa_maps/render")
SHOTS = Path(sys.argv[2] if len(sys.argv) > 2 else "reports/qa_20261115/地图/整图")
SEASONS = ["spring", "summer", "autumn", "winter"]
SEASON_ZH = {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
CLEAR = np.array([77, 77, 77])


def cell_mean(a, size, cell=16):
    w, h = size
    a = a[: h * cell, : w * cell]
    return a.reshape(h, cell, w, cell, *a.shape[2:]).mean(axis=(1, 3))


def clusters(cells):
    """把格子按上下左右连成团。"""
    left = set(cells)
    out = []
    while left:
        s = left.pop()
        group = [s]
        todo = [s]
        while todo:
            x, y = todo.pop()
            for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (x + d[0], y + d[1])
                if n in left:
                    left.remove(n)
                    group.append(n)
                    todo.append(n)
        out.append(group)
    out.sort(key=len, reverse=True)
    return out


def box(group):
    xs = [c[0] for c in group]
    ys = [c[1] for c in group]
    return min(xs), min(ys), max(xs), max(ys)


def main():
    SHOTS.mkdir(parents=True, exist_ok=True)
    report = {"maps": {}, "issues": []}
    for d in sorted(p for p in SRC.iterdir() if p.is_dir()):
        m = d.name
        if not (d / "cells.json").exists() or not (d / "full_spring.png").exists():
            continue
        info = json.loads((d / "cells.json").read_text(encoding="utf-8"))
        W, H = info["size"]
        cells = info["cells"]
        indoor = info["indoor"]
        full = {s: np.asarray(Image.open(d / f"full_{s}.png").convert("RGB")).astype(np.int16) for s in SEASONS if (d / f"full_{s}.png").exists()}
        art = np.asarray(Image.open(d / "art.png").convert("RGBA"))
        gray = np.asarray(Image.open(d / "gray.png").convert("RGBA"))
        art_cov = cell_mean((art[..., 3] > 40).astype(np.float32), (W, H))
        gray_cov = cell_mean((gray[..., 3] > 40).astype(np.float32), (W, H))
        sp = full["spring"]
        r, g, b = sp[..., 0], sp[..., 1], sp[..., 2]
        magenta = cell_mean(((r > 170) & (b > 170) & (g < 90)).astype(np.float32), (W, H))
        blank = cell_mean((np.abs(sp - CLEAR).sum(axis=2) < 4).astype(np.float32), (W, H))
        stat = {"indoor": indoor}
        marks = []

        def at(x, y):
            return cells[y * W + x]

        # 1. 空气墙：“东西”层盖不到一成，而且整图上这格看着和旁边 3 格内能走的同种地面差不多（屋里墙图、洞里岩壁这种
        #    地面层自己画出来的墙颜色差得远，不算）
        cmean = cell_mean(sp.astype(np.float32), (W, H))
        air = []
        for y in range(H):
            for x in range(W):
                c = at(x, y)
                if c["b"] != 1 or not c["cam"] or not c["gw"] or c["wall"] or c["cliff"] or c["room"] or c["w"] > 0:
                    continue
                if art_cov[y, x] >= 0.10:
                    continue
                ref = [cmean[yy, xx] for yy in range(max(0, y - 3), min(H, y + 4)) for xx in range(max(0, x - 3), min(W, x + 4))
                       if at(xx, yy)["b"] == 0 and at(xx, yy)["g"] == c["g"] and art_cov[yy, xx] < 0.3]
                if len(ref) < 2:
                    continue
                if np.abs(cmean[y, x] - np.mean(ref, axis=0)).sum() < 45:
                    air.append((x, y))
        for grp in clusters(air):
            why = Counter()
            for x, y in grp:
                c = at(x, y)
                if c["o"]:
                    for n in c["o"]:
                        why[n.split("_")[0] if n.startswith("美术") is False else "_".join(n.split("_")[:2])] += 1
                elif c["ov"] is False:
                    why["改写·走路画了不可走"] += 1
                else:
                    why["其他"] += 1
            x0, y0, x1, y1 = box(grp)
            report["issues"].append({"map": m, "kind": "空气墙", "cell": f"{x0},{y0}～{x1},{y1}", "n": len(grp),
                                     "why": "、".join(f"{k}×{v}" for k, v in why.most_common(4)),
                                     "cells": [f"{x},{y}" for x, y in grp[:8]]})
            marks.append(((x0, y0, x1, y1), (255, 0, 0)))
        stat["air_cells"] = len(air)
        # 2. 灰盒色块
        grayc = [(x, y) for y in range(H) for x in range(W) if gray_cov[y, x] > 0.3 and at(x, y)["cam"]]
        for grp in clusters(grayc):
            x0, y0, x1, y1 = box(grp)
            report["issues"].append({"map": m, "kind": "灰盒色块露在画面上", "cell": f"{x0},{y0}～{x1},{y1}", "n": len(grp), "why": "", "cells": [f"{x},{y}" for x, y in grp[:8]]})
            marks.append(((x0, y0, x1, y1), (255, 160, 0)))
        stat["gray_cells"] = len(grayc)
        # 3. 紫块（各季）
        for s, img in full.items():
            r, g, b = img[..., 0], img[..., 1], img[..., 2]
            mg = cell_mean(((r > 170) & (b > 170) & (g < 90)).astype(np.float32), (W, H))
            mc = [(x, y) for y in range(H) for x in range(W) if mg[y, x] > 0.06 and at(x, y)["cam"]]
            for grp in clusters(mc):
                x0, y0, x1, y1 = box(grp)
                report["issues"].append({"map": m, "kind": f"紫块（{SEASON_ZH[s]}）", "cell": f"{x0},{y0}～{x1},{y1}", "n": len(grp), "why": "", "cells": [f"{x},{y}" for x, y in grp[:8]]})
                if s == "spring":
                    marks.append(((x0, y0, x1, y1), (200, 0, 255)))
        # 4. 空白
        bc = [(x, y) for y in range(H) for x in range(W) if blank[y, x] > 0.5 and at(x, y)["cam"]]
        for grp in clusters(bc):
            x0, y0, x1, y1 = box(grp)
            report["issues"].append({"map": m, "kind": "空白（什么都没画）", "cell": f"{x0},{y0}～{x1},{y1}", "n": len(grp), "why": "", "cells": [f"{x},{y}" for x, y in grp[:8]]})
            marks.append(((x0, y0, x1, y1), (0, 200, 255)))
        stat["blank_cells"] = len(bc)
        # 5. 换季
        cam = np.array([[at(x, y)["cam"] for x in range(W)] for y in range(H)])
        for s in ["summer", "autumn", "winter"]:
            if s not in full:
                continue
            diff = cell_mean(np.abs(full[s] - sp).sum(axis=2).astype(np.float32), (W, H))
            changed = (diff > 6) & cam
            stat[f"changed_{s}"] = round(float(changed.sum()) / max(1, int(cam.sum())), 3)
            if s == "winter":
                # 冬天没变的挡路东西：按东西名字数格
                still = Counter()
                for y in range(H):
                    for x in range(W):
                        c = at(x, y)
                        if cam[y, x] and diff[y, x] <= 6 and c["o"] and art_cov[y, x] > 0.3:
                            for n in c["o"]:
                                still[n.rsplit("_", 1)[0]] += 1
                stat["winter_same_objects"] = still.most_common(12)
        report["maps"][m] = stat
        # 给人看的图：四季拼图
        tiles = [Image.fromarray(full[s].astype(np.uint8)) for s in SEASONS if s in full]
        scale = min(1.0, 700 / tiles[0].width)
        tw, th = int(tiles[0].width * scale), int(tiles[0].height * scale)
        sheet = Image.new("RGB", (tw * 2 + 6, th * 2 + 6), (20, 20, 20))
        for i, t in enumerate(tiles):
            sheet.paste(t.resize((tw, th), Image.LANCZOS), ((i % 2) * (tw + 6), (i // 2) * (th + 6)))
        sheet.save(SHOTS / f"{m}_四季.jpg", quality=72)
        if marks:
            im = Image.fromarray(sp.astype(np.uint8))
            dr = ImageDraw.Draw(im)
            for (x0, y0, x1, y1), col in marks:
                dr.rectangle([x0 * 16 - 3, y0 * 16 - 3, (x1 + 1) * 16 + 2, (y1 + 1) * 16 + 2], outline=col, width=3)
            sc = min(1.0, 1600 / im.width)
            im.resize((int(im.width * sc), int(im.height * sc)), Image.LANCZOS).save(SHOTS / f"{m}_问题框.jpg", quality=78)
        print(m, stat.get("air_cells"), stat.get("gray_cells"), stat.get("blank_cells"), stat.get("changed_winter"))
    out = SRC.parent
    (out / "render_analysis.json").write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
    md = ["# 整图渲染自动检查", "", "| 类别 | 地图 | 格 | 格数 | 挡路的是什么 | 例 |", "| --- | --- | --- | --- | --- | --- |"]
    for i in report["issues"]:
        md.append(f"| {i['kind']} | {i['map']} | {i['cell']} | {i['n']} | {i['why']} | {' '.join(i['cells'][:4])} |")
    md += ["", "## 换季（画面变了的格占镜头范围的比例）", "", "| 地图 | 夏 | 秋 | 冬 | 冬天没换的东西（格数） |", "| --- | --- | --- | --- | --- |"]
    for m, s in report["maps"].items():
        md.append(f"| {m} | {s.get('changed_summer', '')} | {s.get('changed_autumn', '')} | {s.get('changed_winter', '')} | {'、'.join(f'{k}×{v}' for k, v in s.get('winter_same_objects', [])[:8])} |")
    (out / "render_analysis.md").write_text("\n".join(md) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""
户外地图 1:1 高清手绘底图规划与烘焙工具（每格 64x64 源像素，1024x1024 无损区块）：
- plan: 根据 base_master.png / guide_master.png / structures.json 规划重叠区图（默认 <= 1408x960 标准画幅），导出区图裁剪。
- bake: 将 art_work/handpainted_rebuild_20261202/<map_id>/ 下的重绘区图按余弦羽化（外边界不羽化）无缝融合到 base_master.png，
        切分为 assets/map_format/handpainted/<map_id>/spring/chunk_<c>_<r>.png，并写 generation_records.json。
- check: 校验任意地图春季度底图拼接尺寸、锐度指标（高频梯度均值 / Laplacian 方差）及 .import 无损配置。
"""
from __future__ import annotations

import argparse
import json
import math
import os
import time
from pathlib import Path
from typing import Any

from PIL import Image, ImageChops, ImageFilter

ROOT = Path(__file__).resolve().parents[3]
WORK_ROOT = ROOT / ".test_runs" / "backdrop_work"
ART_WORK_ROOT = ROOT / "art_work" / "handpainted_rebuild_20261202"
HANDPAINTED_ROOT = ROOT / "assets" / "map_format" / "handpainted"

STANDARD_BOXES = [
    (1024, 1024),  # 1:1
    (1280, 960),   # 4:3
    (960, 1280),   # 3:4
    (1344, 896),   # 3:2
    (896, 1344),   # 2:3
    (1408, 792),   # 16:9
    (792, 1408),   # 9:16
]


def _clamp_box(cx: float, cy: float, bw: int, bh: int, map_w: int, map_h: int) -> tuple[int, int, int, int]:
    bw = min(bw, map_w)
    bh = min(bh, map_h)
    x0 = int(round(cx - bw / 2.0))
    y0 = int(round(cy - bh / 2.0))
    x0 = max(0, min(map_w - bw, x0))
    y0 = max(0, min(map_h - bh, y0))
    return (x0, y0, x0 + bw, y0 + bh)


def _pick_box_size(w_need: float, h_need: float) -> tuple[int, int]:
    candidates = [s for s in STANDARD_BOXES if s[0] >= w_need and s[1] >= h_need]
    if candidates:
        candidates.sort(key=lambda s: (s[0] * s[1], abs((s[0] / s[1]) - (w_need / max(1.0, h_need)))))
        return candidates[0]
    # 超过单个标准盒尺寸时返回最大对应朝向标准盒（外层会切分）
    if w_need >= h_need:
        return (1408, 792) if w_need / max(1.0, h_need) > 1.45 else (1280, 960)
    return (792, 1408) if h_need / max(1.0, w_need) > 1.45 else (960, 1280)


def _split_large_rect(x0: float, y0: float, x1: float, y1: float, map_w: int, map_h: int, margin: int = 160) -> list[tuple[int, int, int, int]]:
    rx0 = max(0.0, x0 - margin)
    ry0 = max(0.0, y0 - margin)
    rx1 = min(float(map_w), x1 + margin)
    ry1 = min(float(map_h), y1 + margin)
    rw, rh = rx1 - rx0, ry1 - ry0
    if (rw <= 1344 and rh <= 1024) or (rh <= 1344 and rw <= 1024):
        bw, bh = _pick_box_size(rw, rh)
        return [_clamp_box((rx0 + rx1) / 2.0, (ry0 + ry1) / 2.0, bw, bh, map_w, map_h)]
    # 使用合适朝向的标准大画幅切分大区域，重叠 >= 192px
    if rw > rh * 1.25:
        bw, bh = (1408, 792)
    elif rh > rw * 1.25:
        bw, bh = (960, 1280)
    else:
        bw, bh = (1280, 960)
    xs = _cover_axis(int(math.floor(rx0)), int(math.ceil(rx1)), bw, map_w, min_overlap=192)
    ys = _cover_axis(int(math.floor(ry0)), int(math.ceil(ry1)), bh, map_h, min_overlap=192)
    out = []
    for y in ys:
        for x in xs:
            out.append((x, y, x + bw, y + bh))
    return out


def _cover_axis(a0: int, a1: int, size: int, limit: int, min_overlap: int = 160) -> list[int]:
    span = max(1, a1 - a0)
    if span <= size:
        start = max(0, min(limit - size, a0 - (size - span) // 2))
        return [start]
    step_max = max(64, size - min_overlap)
    n = math.ceil((span - min_overlap) / step_max)
    n = max(2, n)
    starts = []
    s0 = max(0, min(limit - size, a0))
    s_last = max(0, min(limit - size, a1 - size))
    if s_last <= s0:
        return [s0]
    for i in range(n):
        t = i / (n - 1)
        starts.append(int(round(s0 + t * (s_last - s0))))
    return starts


def _rects_overlap(a: list[float], b: list[float], pad: float) -> bool:
    return not (a[2] + pad < b[0] or b[2] + pad < a[0] or a[3] + pad < b[1] or b[3] + pad < a[1])


def _cluster_rects(rects: list[list[float]], pad: float = 160.0) -> list[list[float]]:
    if not rects:
        return []
    n = len(rects)
    parent = list(range(n))

    def find(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    def union(i: int, j: int) -> None:
        ri, rj = find(i), find(j)
        if ri != rj:
            parent[ri] = rj

    for i in range(n):
        for j in range(i + 1, n):
            if _rects_overlap(rects[i], rects[j], pad):
                # 只有合并后不会大得离谱时才直接并成一个簇，超过 1152x864 保留分别覆盖以免整幅变巨
                u = [
                    min(rects[i][0], rects[j][0]),
                    min(rects[i][1], rects[j][1]),
                    max(rects[i][2], rects[j][2]),
                    max(rects[i][3], rects[j][3]),
                ]
                if (u[2] - u[0]) <= 1088 and (u[3] - u[1]) <= 768:
                    union(i, j)

    groups: dict[int, list[list[float]]] = {}
    for i, r in enumerate(rects):
        groups.setdefault(find(i), []).append(r)

    merged: list[list[float]] = []
    for grp in groups.values():
        merged.append([
            min(r[0] for r in grp),
            min(r[1] for r in grp),
            max(r[2] for r in grp),
            max(r[3] for r in grp),
        ])
    # 再次把完全被另一个盒子包含的小盒子吸收
    merged.sort(key=lambda r: (r[2] - r[0]) * (r[3] - r[1]), reverse=True)
    kept: list[list[float]] = []
    for r in merged:
        contained = False
        for k in kept:
            if r[0] >= k[0] and r[1] >= k[1] and r[2] <= k[2] and r[3] <= k[3]:
                contained = True
                break
        if not contained:
            kept.append(r)
    kept.sort(key=lambda r: (round(r[1] / 512), r[0]))
    return kept


def _box_stems(meta: dict[str, Any], box: list[int] | tuple[int, int, int, int]) -> list[str]:
    bx = [float(box[0]), float(box[1]), float(box[2]), float(box[3])]
    return sorted({
        s["stem"]
        for s in meta.get("structures", [])
        if _rects_overlap(
            [s["rect_px"][0], s["rect_px"][1], s["rect_px"][0] + s["rect_px"][2], s["rect_px"][1] + s["rect_px"][3]],
            bx,
            0.0,
        )
    })


def cmd_plan(args: argparse.Namespace) -> None:
    map_id = args.map_id
    wdir = WORK_ROOT / map_id
    base_p = wdir / "base_master.png"
    guide_p = wdir / "guide_master.png"
    struct_p = wdir / "structures.json"
    if not guide_p.exists() or not struct_p.exists():
        raise FileNotFoundError(f"Missing capture outputs in {wdir}; run capture_backdrop_guide.gd first")

    meta = json.loads(struct_p.read_text(encoding="utf-8"))
    map_w, map_h = int(meta["size_px"][0]), int(meta["size_px"][1])
    guide = Image.open(guide_p).convert("RGBA")
    base = Image.open(base_p).convert("RGBA")

    zones: list[dict[str, Any]] = []
    if args.boxes:
        for spec in args.boxes:
            zid, _, coords_str = spec.partition(":")
            x0, y0, x1, y1 = [int(v) for v in coords_str.split(",")]
            if not (0 <= x0 < x1 <= map_w and 0 <= y0 < y1 <= map_h):
                raise ValueError(f"Invalid box {spec} for map {map_w}x{map_h}")
            zones.append({
                "id": zid.strip(),
                "rect": [x0, y0, x1, y1],
                "kind": "custom_boxes",
                "stems": _box_stems(meta, [x0, y0, x1, y1]),
            })
    elif args.mode == "grid":
        bw, bh = (1280, 960) if args.tile == "4:3" else (1408, 792) if args.tile == "16:9" else (1280, 1280)
        xs = _cover_axis(0, map_w, bw, map_w, min_overlap=args.overlap)
        ys = _cover_axis(0, map_h, bh, map_h, min_overlap=args.overlap)
        idx = 0
        for r_idx, y in enumerate(ys):
            for c_idx, x in enumerate(xs):
                idx += 1
                box = [x, y, x + bw, y + bh]
                zones.append({
                    "id": f"z{idx:02d}_r{r_idx}_c{c_idx}",
                    "rect": box,
                    "kind": "grid_full",
                    "stems": _box_stems(meta, box),
                })
    else:
        sub_rects: list[list[float]] = []
        for s in meta.get("structures", []):
            srs = s.get("sub_rects_px") or [s["rect_px"]]
            for r in srs:
                x, y, w, h = float(r[0]), float(r[1]), float(r[2]), float(r[3])
                sub_rects.append([x, y, x + w, y + h])
        clusters = _cluster_rects(sub_rects, pad=128.0)
        seen_boxes: set[tuple[int, int, int, int]] = set()
        idx = 0
        for cl in clusters:
            for box in _split_large_rect(cl[0], cl[1], cl[2], cl[3], map_w, map_h, margin=192):
                if box in seen_boxes:
                    continue
                seen_boxes.add(box)
                idx += 1
                zones.append({
                    "id": f"z{idx:02d}",
                    "rect": list(box),
                    "kind": "structures",
                    "stems": _box_stems(meta, box),
                })

    # 若传入额外手动区域（格式 x0,y0,x1,y1:name），也并入规划
    for extra in args.extra_zone or []:
        coords_str, _, zname = extra.partition(":")
        x0, y0, x1, y1 = [int(v) for v in coords_str.split(",")]
        zname = zname or f"extra_{len(zones)+1:02d}"
        zones.append({
            "id": zname,
            "rect": [x0, y0, x1, y1],
            "kind": "manual",
            "stems": _box_stems(meta, [x0, y0, x1, y1]),
        })

    crops_guide_dir = wdir / "crops_guide"
    crops_base_dir = wdir / "crops_base"
    crops_guide_dir.mkdir(parents=True, exist_ok=True)
    crops_base_dir.mkdir(parents=True, exist_ok=True)
    art_dir = ART_WORK_ROOT / map_id
    art_dir.mkdir(parents=True, exist_ok=True)

    for z in zones:
        x0, y0, x1, y1 = z["rect"]
        zw, zh = x1 - x0, y1 - y0
        g_crop = guide.crop((x0, y0, x1, y1))
        b_crop = base.crop((x0, y0, x1, y1))
        gp = crops_guide_dir / f"{z['id']}.png"
        bp = crops_base_dir / f"{z['id']}.png"
        g_crop.save(gp)
        b_crop.save(bp)
        z["size"] = [zw, zh]
        z["guide_crop"] = str(gp.relative_to(ROOT)).replace("\\", "/")
        z["base_crop"] = str(bp.relative_to(ROOT)).replace("\\", "/")
        z["output_png"] = str((art_dir / f"{z['id']}.png").relative_to(ROOT)).replace("\\", "/")

    plan_path = wdir / "zones_plan.json"
    plan_obj = {
        "map_id": map_id,
        "size_px": [map_w, map_h],
        "mode": args.mode,
        "zones": zones,
    }
    plan_path.write_text(json.dumps(plan_obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"[plan] {map_id}: {map_w}x{map_h} px, {len(zones)} zones -> {plan_path.relative_to(ROOT)}")
    for z in zones:
        print(f"  {z['id']}: rect={z['rect']} size={z['size']} stems={z['stems']}")


def _feather_mask(w: int, h: int, fx: int, fy: int, edges: tuple[bool, bool, bool, bool]) -> Image.Image:
    """生成带余弦羽化边缘的 L 模式蒙版；edges=(left, top, right, bottom) 为 True 才羽化，贴地图外缘保持 255。"""
    f_l, f_t, f_r, f_b = edges
    x_weights = [1.0] * w
    for x in range(w):
        wl = 1.0 if (not f_l or x >= fx) else 0.5 * (1.0 - math.cos(math.pi * (x + 0.5) / max(1, fx)))
        wr = 1.0 if (not f_r or (w - 1 - x) >= fx) else 0.5 * (1.0 - math.cos(math.pi * (w - x - 0.5) / max(1, fx)))
        x_weights[x] = min(wl, wr)

    y_weights = [1.0] * h
    for y in range(h):
        wt = 1.0 if (not f_t or y >= fy) else 0.5 * (1.0 - math.cos(math.pi * (y + 0.5) / max(1, fy)))
        wb = 1.0 if (not f_b or (h - 1 - y) >= fy) else 0.5 * (1.0 - math.cos(math.pi * (h - y - 0.5) / max(1, fy)))
        y_weights[y] = min(wt, wb)

    data = bytearray(w * h)
    for y in range(h):
        wy = y_weights[y]
        row_off = y * w
        if wy >= 0.999:
            for x in range(w):
                data[row_off + x] = int(round(x_weights[x] * 255.0))
        else:
            for x in range(w):
                data[row_off + x] = int(round(x_weights[x] * wy * 255.0))
    return Image.frombytes("L", (w, h), bytes(data))


def _border_color_match(src: Image.Image, ref: Image.Image, border: int = 40) -> Image.Image:
    """对区图外圈做轻微均值漂移对齐（钳位 +-8 RGB），减少拼接色阶跳跃。"""
    w, h = src.size
    sp = src.load()
    rp = ref.load()
    sums_s = [0.0, 0.0, 0.0]
    sums_r = [0.0, 0.0, 0.0]
    cnt = 0
    step = 4
    for y in range(0, h, step):
        for x in range(0, w, step):
            if x < border or x >= w - border or y < border or y >= h - border:
                sr = sp[x, y]
                rr = rp[x, y]
                for c in range(3):
                    sums_s[c] += sr[c]
                    sums_r[c] += rr[c]
                cnt += 1
    if cnt == 0:
        return src
    deltas = [max(-8.0, min(8.0, (sums_r[c] - sums_s[c]) / cnt)) for c in range(3)]
    if max(abs(d) for d in deltas) < 1.0:
        return src
    r_lut = [max(0, min(255, int(round(i + deltas[0])))) for i in range(256)]
    g_lut = [max(0, min(255, int(round(i + deltas[1])))) for i in range(256)]
    b_lut = [max(0, min(255, int(round(i + deltas[2])))) for i in range(256)]
    r, g, b, a = src.split()
    return Image.merge("RGBA", (r.point(r_lut), g.point(g_lut), b.point(b_lut), a))


def _smooth_1d(vals: list[float], valid: list[bool], radius: int = 6, zero_invalid: bool = False) -> list[float]:
    n = len(vals)
    out = [0.0] * n
    for i in range(n):
        if zero_invalid and not valid[i]:
            out[i] = 0.0
            continue
        acc = 0.0
        cnt = 0
        for k in range(max(0, i - radius), min(n, i + radius + 1)):
            if valid[k]:
                acc += vals[k]
                cnt += 1
        out[i] = (acc / cnt) if cnt > 0 else vals[i]
    return out


def _seam_color_align(src: Image.Image, ref: Image.Image, edges: tuple[bool, bool, bool, bool], reach: int = 260, align_bottom_sea: bool = False) -> Image.Image:
    """在 1/8 尺度上计算内部拼接边窄带(约32px)的低频 RGB 差异并余弦衰减回贴图，消除区图亮度/色偏跳变同时完整保留手绘高频笔触。"""
    f_l, f_t, f_r, f_b = edges
    f_b_sea_only = (not f_b) and align_bottom_sea
    f_b_eff = f_b or f_b_sea_only
    if not (f_l or f_t or f_r or f_b_eff):
        return src
    zw, zh = src.size
    sw = max(16, zw // 8)
    sh = max(16, zh // 8)
    band = 4

    s_sm = src.convert("RGB").resize((sw, sh), Image.Resampling.BILINEAR)
    r_sm = ref.convert("RGB").resize((sw, sh), Image.Resampling.BILINEAR)
    sp = s_sm.load()
    rp = r_sm.load()

    def edge_profile(axis_len: int, is_vertical_edge: bool, x_range: range, y_range_fn, sea_only: bool = False) -> list[list[float]]:
        prof = [[0.0] * axis_len for _ in range(3)]
        valid = [False] * axis_len
        for idx in range(axis_len):
            sums = [0.0, 0.0, 0.0]
            cnt = 0
            xs = [idx] if not is_vertical_edge else x_range
            ys = y_range_fn(idx) if is_vertical_edge else x_range
            for y in ys:
                for x in xs:
                    sr = sp[x, y]
                    # 跳过高亮白色浪花像素，只对齐底层水色与地面色调
                    if (sr[0] + sr[1] + sr[2]) > 645:
                        continue
                    rr = rp[x, y]
                    if sea_only and not (rr[2] > rr[0] + 20 and rr[1] > rr[0] + 5):
                        continue
                    for c in range(3):
                        sums[c] += float(rr[c] - sr[c])
                    cnt += 1
            if cnt > 0:
                valid[idx] = True
                for c in range(3):
                    prof[c][idx] = sums[c] / cnt
        for c in range(3):
            sm_c = _smooth_1d(prof[c], valid, radius=6, zero_invalid=sea_only)
            prof[c] = [max(-42.0, min(42.0, v)) for v in sm_c]
        return prof

    prof_l = edge_profile(sh, True, range(0, min(band, sw)), lambda y: (y,)) if f_l else None
    prof_r = edge_profile(sh, True, range(max(0, sw - band), sw), lambda y: (y,)) if f_r else None
    prof_t = edge_profile(sw, False, range(0, min(band, sh)), lambda x: (x,)) if f_t else None
    prof_b = edge_profile(sw, False, range(max(0, sh - band), sh), lambda x: (x,), sea_only=f_b_sea_only) if f_b_eff else None

    pos_sm = Image.new("RGB", (sw, sh))
    neg_sm = Image.new("RGB", (sw, sh))
    pp = pos_sm.load()
    np_ = neg_sm.load()
    reach_f = float(max(32, reach))
    scale_x = float(zw) / float(sw)
    scale_y = float(zh) / float(sh)

    for sy in range(sh):
        dy_t = sy * scale_y
        dy_b = (sh - 1 - sy) * scale_y
        wt = 0.5 * (1.0 + math.cos(math.pi * dy_t / reach_f)) if (f_t and dy_t < reach_f) else 0.0
        wb = 0.5 * (1.0 + math.cos(math.pi * dy_b / reach_f)) if (f_b_eff and dy_b < reach_f) else 0.0
        for sx in range(sw):
            dx_l = sx * scale_x
            dx_r = (sw - 1 - sx) * scale_x
            wl = 0.5 * (1.0 + math.cos(math.pi * dx_l / reach_f)) if (f_l and dx_l < reach_f) else 0.0
            wr = 0.5 * (1.0 + math.cos(math.pi * dx_r / reach_f)) if (f_r and dx_r < reach_f) else 0.0
            wsum = wl + wr + wt + wb
            if wsum <= 1e-5:
                pp[sx, sy] = (0, 0, 0)
                np_[sx, sy] = (0, 0, 0)
                continue
            denom = max(1.0, wsum)
            pr = [0, 0, 0]
            nr = [0, 0, 0]
            for c in range(3):
                d = 0.0
                if wl > 0.0:
                    d += wl * prof_l[c][sy]
                if wr > 0.0:
                    d += wr * prof_r[c][sy]
                if wt > 0.0:
                    d += wt * prof_t[c][sx]
                if wb > 0.0:
                    d += wb * prof_b[c][sx]
                d = max(-42.0, min(42.0, d / denom))
                iv = int(round(d))
                if iv >= 0:
                    pr[c] = iv
                else:
                    nr[c] = -iv
            pp[sx, sy] = (pr[0], pr[1], pr[2])
            np_[sx, sy] = (nr[0], nr[1], nr[2])

    pos_full = pos_sm.resize((zw, zh), Image.Resampling.BILINEAR)
    neg_full = neg_sm.resize((zw, zh), Image.Resampling.BILINEAR)
    rgb = ImageChops.subtract(ImageChops.add(src.convert("RGB"), pos_full), neg_full)
    r, g, b = rgb.split()
    a = src.split()[3] if src.mode == "RGBA" else Image.new("L", (zw, zh), 255)
    return Image.merge("RGBA", (r, g, b, a))


def _sharpness_metrics(im: Image.Image) -> dict[str, float]:
    # 下采样步长 1 直接在源图中心/全图算与之前完全一致的高频与拉普拉斯指标
    gray = im.convert("L")
    w, h = gray.size
    # 如果图很大，取等距条带或全图（5120x2560 全图也就 ~13M 像素，PIL ImageFilter.Kernel 秒出）
    blurred = gray.filter(ImageFilter.BoxBlur(1))
    # 高频梯度差 mean(|gray - boxblur1|)
    g_bytes = gray.tobytes()
    b_bytes = blurred.tobytes()
    # 使用 stride=2 采样即可稳定且极快（<0.1s）
    hf_sum = 0
    lap_sum = 0
    n = 0
    for y in range(1, h - 1, 2):
        row = y * w
        prev_row = (y - 1) * w
        next_row = (y + 1) * w
        for x in range(1, w - 1, 2):
            idx = row + x
            v = g_bytes[idx]
            hf_sum += abs(v - b_bytes[idx])
            lap = -4 * v + g_bytes[idx - 1] + g_bytes[idx + 1] + g_bytes[prev_row + x] + g_bytes[next_row + x]
            lap_sum += abs(lap)
            n += 1
    return {
        "high_freq_mean": round(hf_sum / max(1, n), 3),
        "laplacian_abs_mean": round(lap_sum / max(1, n), 3),
    }


def cmd_bake(args: argparse.Namespace) -> None:
    map_id = args.map_id
    wdir = WORK_ROOT / map_id
    base_p = wdir / "base_master.png"
    plan_p = wdir / "zones_plan.json"
    if not base_p.exists():
        raise FileNotFoundError(base_p)

    canvas = Image.open(base_p).convert("RGBA")
    map_w, map_h = canvas.size
    used_zones: list[dict[str, Any]] = []

    if plan_p.exists() and not args.base_only:
        plan = json.loads(plan_p.read_text(encoding="utf-8"))
        for z in plan.get("zones", []):
            zp = ROOT / z["output_png"]
            if not zp.exists():
                if args.require_all:
                    raise FileNotFoundError(f"Missing generated zone: {zp}")
                print(f"[bake] skip missing optional zone {zp.name}")
                continue
            x0, y0, x1, y1 = z["rect"]
            zw, zh = x1 - x0, y1 - y0
            zim = Image.open(zp).convert("RGBA")
            if zim.size != (zw, zh):
                src_ar = zim.width / max(1.0, float(zim.height))
                dst_ar = zw / max(1.0, float(zh))
                drift = abs(src_ar - dst_ar) / max(1e-6, dst_ar)
                if drift > 0.05:
                    print(f"[WARN] aspect drift {zp.name}: src={zim.size} (ar={src_ar:.3f}) vs target={(zw, zh)} (ar={dst_ar:.3f}, drift={drift:.1%})")
                print(f"[bake] resize {zp.name}: {zim.size} -> {(zw, zh)}")
                zim = zim.resize((zw, zh), Image.Resampling.LANCZOS)
            ref_crop = canvas.crop((x0, y0, x1, y1))
            if args.color_match:
                zim = _border_color_match(zim, ref_crop)
            edges = (x0 > 0, y0 > 0, x1 < map_w, y1 < map_h)
            if args.seam_blend:
                zim = _seam_color_align(zim, ref_crop, edges, reach=args.seam_reach, align_bottom_sea=args.align_bottom_sea)
            mask = _feather_mask(zw, zh, args.feather, args.feather, edges)
            zim.putalpha(mask)
            blended = Image.alpha_composite(ref_crop, zim)
            canvas.paste(blended, (x0, y0))
            used_zones.append({
                "id": z["id"],
                "rect": z["rect"],
                "output_png": z["output_png"],
                "kind": z.get("kind", ""),
                "stems": z.get("stems", []),
            })

    out_dir = HANDPAINTED_ROOT / map_id / "spring"
    out_dir.mkdir(parents=True, exist_ok=True)
    # 清理超出新行列的旧 chunk
    cols = math.ceil(map_w / 1024)
    rows = math.ceil(map_h / 1024)
    valid_names = {f"chunk_{c}_{r}.png" for c in range(cols) for r in range(rows)}
    for old_f in out_dir.glob("chunk_*.png"):
        if old_f.name not in valid_names:
            old_f.unlink()

    rgb_canvas = canvas.convert("RGB")
    for c in range(cols):
        for r in range(rows):
            cx0 = c * 1024
            cy0 = r * 1024
            cx1 = min(map_w, cx0 + 1024)
            cy1 = min(map_h, cy0 + 1024)
            chunk = rgb_canvas.crop((cx0, cy0, cx1, cy1))
            chunk_path = out_dir / f"chunk_{c}_{r}.png"
            tmp_path = out_dir / f".tmp_chunk_{c}_{r}.png"
            for attempt in range(4):
                try:
                    chunk.save(tmp_path, format="PNG", optimize=True)
                    os.replace(tmp_path, chunk_path)
                    break
                except OSError:
                    if attempt == 3:
                        raise
                    time.sleep(0.15)

    # 写正式留档图以便人工复查
    art_dir = ART_WORK_ROOT / map_id
    art_dir.mkdir(parents=True, exist_ok=True)
    metrics = _sharpness_metrics(rgb_canvas)
    rec = {
        "map_id": map_id,
        "season": "spring",
        "size_px": [map_w, map_h],
        "chunks": f"{cols}x{rows}={cols*rows}",
        "feather_px": args.feather,
        "color_match": bool(args.color_match),
        "seam_blend": bool(args.seam_blend),
        "base_only": bool(args.base_only),
        "zones_applied": used_zones,
        "sharpness": metrics,
        "references": [
            "docs/art/references/01_基础画风.png",
            "assets/map_format/handpainted/shop_street/spring/chunk_2_2.png",
        ],
    }
    rec_path = art_dir / "generation_records.json"
    rec_path.write_text(json.dumps(rec, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"[bake] {map_id}: {cols}x{rows} chunks written, zones={len(used_zones)}, sharpness={metrics}")


def _check_one(map_id: str) -> tuple[bool, dict[str, Any]]:
    sdir = HANDPAINTED_ROOT / map_id / "spring"
    lay_p = ROOT / "tools" / "art" / "map_grid" / "layouts" / f"{map_id}.json"
    lay = json.loads(lay_p.read_text(encoding="utf-8"))
    exp_w, exp_h = int(lay["size"][0]) * 64, int(lay["size"][1]) * 64
    cols, rows = math.ceil(exp_w / 1024), math.ceil(exp_h / 1024)
    stitched = Image.new("RGB", (exp_w, exp_h))
    bad_imports = []
    missing_chunks = []
    for c in range(cols):
        for r in range(rows):
            cp = sdir / f"chunk_{c}_{r}.png"
            if not cp.exists():
                missing_chunks.append(cp.name)
                continue
            with Image.open(cp) as cim:
                cw, ch = cim.size
                ew = min(1024, exp_w - c * 1024)
                eh = min(1024, exp_h - r * 1024)
                if (cw, ch) != (ew, eh):
                    missing_chunks.append(f"{cp.name}({cw}x{ch}!={ew}x{eh})")
                stitched.paste(cim.convert("RGB"), (c * 1024, r * 1024))
            imp = cp.with_name(cp.name + ".import")
            if imp.exists():
                itxt = imp.read_text(encoding="utf-8")
                if "compress/mode=0" not in itxt or "mipmaps/generate=false" not in itxt:
                    bad_imports.append(cp.name)
    metrics = _sharpness_metrics(stitched)
    min_hf = 1.65 if map_id == "shionone_beach" else 2.0
    ok = (not missing_chunks) and (not bad_imports) and metrics["high_freq_mean"] >= min_hf and metrics["laplacian_abs_mean"] >= 6.0
    return ok, {
        "map_id": map_id,
        "size_px": [exp_w, exp_h],
        "missing_or_size_err": missing_chunks,
        "bad_imports": bad_imports,
        **metrics,
        "ok": ok,
    }


def cmd_check(args: argparse.Namespace) -> None:
    if args.map_id == "all":
        ids = [
            "sea_slope", "shiomi_harbor", "shionone_beach",
            "underground_stream", "misake", "cicada_forest", "mirror_lake",
            "star_crater", "cedar_forest", "hinata_slope", "aoba_gorge",
            "tadokoro_ranch", "sakurazaka", "reed_boardwalk", "cloud_onsen", "shop_street",
            "jizo_path", "kyokyoku_trail", "furinkoji", "bamboo_grove", "bus_stop",
        ]
    else:
        ids = args.map_id.split(",")
    all_ok = True
    for mid in ids:
        ok, info = _check_one(mid.strip())
        all_ok = all_ok and ok
        flag = "OK" if ok else "FAIL"
        print(f"[check] {flag:4s} {info['map_id']:20s} {info['size_px'][0]}x{info['size_px'][1]} hf={info['high_freq_mean']:6.3f} lap={info['laplacian_abs_mean']:6.3f} err={info['missing_or_size_err']} imp_err={info['bad_imports']}")
    if args.strict and not all_ok:
        raise SystemExit(1)


def main() -> None:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_plan = sub.add_parser("plan")
    p_plan.add_argument("map_id")
    p_plan.add_argument("--mode", choices=["grid", "structures"], default="structures")
    p_plan.add_argument("--tile", choices=["16:9", "4:3", "1:1"], default="16:9")
    p_plan.add_argument("--overlap", type=int, default=192)
    p_plan.add_argument("--boxes", action="append", help="id:x0,y0,x1,y1")
    p_plan.add_argument("--extra-zone", action="append", help="x0,y0,x1,y1:name")

    p_bake = sub.add_parser("bake")
    p_bake.add_argument("map_id")
    p_bake.add_argument("--feather", type=int, default=96)
    p_bake.add_argument("--color-match", action="store_true")
    p_bake.add_argument("--seam-blend", action="store_true")
    p_bake.add_argument("--seam-reach", type=int, default=260)
    p_bake.add_argument("--align-bottom-sea", action="store_true")
    p_bake.add_argument("--base-only", action="store_true")
    p_bake.add_argument("--require-all", action="store_true")

    p_chk = sub.add_parser("check")
    p_chk.add_argument("map_id")
    p_chk.add_argument("--strict", action="store_true")

    args = ap.parse_args()
    if args.cmd == "plan":
        cmd_plan(args)
    elif args.cmd == "bake":
        cmd_bake(args)
    elif args.cmd == "check":
        cmd_check(args)


if __name__ == "__main__":
    main()

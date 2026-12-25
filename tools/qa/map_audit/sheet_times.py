"""分时段截图（capture_times.gd 出的 640×360 JPG）拼图和自动比对（2026-11-15 全面检查·地图）。
每个取景点一张 4 列（春夏秋冬）× 3 行（白天、傍晚、夜里）的拼图，存到报告目录；同时算：
- 紫块：画面里（去掉上下界面条）品红像素多的；
- 大片纯黑：镜头照到地图外面（屋里墙外的暗边不算，只报户外）；
- 换季：同一取景点同一时段，夏秋冬和春天几乎一样的（季节没换图）；
- 傍晚：傍晚和白天、夜里比，看有没有过渡；夜里亮点：夜里画面里比白天还亮的像素占比（灯、窗光）。
用法：uv run --offline --with pillow --with numpy python tools/qa/map_audit/sheet_times.py [截图目录] [拼图目录]
"""
import json
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

try:
    FONT = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 12)
except OSError:
    FONT = None

SRC = Path(sys.argv[1] if len(sys.argv) > 1 else ".test_runs/qa_maps/times")
OUT = Path(sys.argv[2] if len(sys.argv) > 2 else "reports/qa_20261115/地图/时段")
SEASONS = ["spring", "summer", "autumn", "winter"]
TIMES = ["白天", "傍晚", "夜里"]
TW, TH = 320, 180
OUT.mkdir(parents=True, exist_ok=True)
groups = defaultdict(dict)
for p in SRC.glob("*.jpg"):
    stem = p.stem
    base, s, t = stem.rsplit("_", 2)
    groups[base][(s, t)] = p
rows = []
for base in sorted(groups):
    g = groups[base]
    m = base.rsplit("_", 1)[0]
    arr = {k: np.asarray(Image.open(v).convert("RGB")).astype(np.int16) for k, v in g.items()}
    view = {k: a[40:300, :, :] for k, a in arr.items()}  # 去掉顶栏和底下工具栏
    info = {"spot": base, "map": m}
    mg = max(float(((a[..., 0] > 170) & (a[..., 2] > 170) & (a[..., 1] < 90)).mean()) for a in view.values())
    info["magenta"] = round(mg, 4)
    blk = max(float((a.sum(axis=2) < 25).mean()) for k, a in view.items() if k[1] == "白天")
    info["black_day"] = round(blk, 3)
    same = []
    for s in SEASONS[1:]:
        if ("spring", "白天") in view and (s, "白天") in view:
            d = float(np.abs(view[(s, "白天")] - view[("spring", "白天")]).mean())
            if d < 3.0:
                same.append(s)
            info[f"diff_{s}"] = round(d, 1)
    info["season_same"] = same
    if ("spring", "白天") in view and ("spring", "傍晚") in view and ("spring", "夜里") in view:
        dy, ev, nt = (view[("spring", t)].mean() for t in TIMES)
        info["bright"] = [round(float(dy), 1), round(float(ev), 1), round(float(nt), 1)]
        lit = (view[("spring", "夜里")].sum(axis=2) > view[("spring", "白天")].sum(axis=2) + 30).mean()
        info["night_lit"] = round(float(lit), 4)
    rows.append(info)
    sheet = Image.new("RGB", (TW * 4 + 3 * 4, TH * 3 + 3 * 3 + 18), (25, 25, 25))
    d = ImageDraw.Draw(sheet)
    d.text((4, 3), base + "   列：春 夏 秋 冬   行：10:00 / 18:30 / 22:00", fill=(255, 255, 255), font=FONT)
    for i, s in enumerate(SEASONS):
        for j, t in enumerate(TIMES):
            if (s, t) in g:
                im = Image.open(g[(s, t)]).convert("RGB").resize((TW, TH), Image.LANCZOS)
                sheet.paste(im, (i * (TW + 4), 18 + j * (TH + 3)))
    sheet.save(OUT / f"{base}.jpg", quality=70)
(SRC.parent / "times_analysis.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1), encoding="utf-8")
print("拼图", len(rows))
for r in rows:
    flag = []
    if r["magenta"] > 0.001: flag.append(f"紫 {r['magenta']}")
    if r["black_day"] > 0.08: flag.append(f"黑 {r['black_day']}")
    if r["season_same"]: flag.append("季同 " + ",".join(r["season_same"]))
    if flag: print(r["spot"], " ".join(flag))

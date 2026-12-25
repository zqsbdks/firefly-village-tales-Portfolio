# 北路石阶口试做的格子检查图（2026-11-22，方法分析第四节第 1 步“灰盒与保护层”）：只给主管看，不进游戏。
# 机位 (48,20) 一屏约 x33～63、y11.6～28.4，外加一圈：画 x30～66、y10～30。
# 颜色：上层台面、草唇、石壁、石阶、台下、池水、池岸（布局里的岸格）、土路、石板；红框 = 试做后新挡住的格；
# 红圆 = 正式图石阶口那对石灯笼的脚底（试做后落进石壁行，要挪）；橙星 = 运行时的捉虫点；蓝点 = 截图里主角站的地方。
# 用法：uv run --offline --with pillow python tools/art/map_grid/samples/north_stairs_check_map.py <输出.png>
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[4]
d = json.loads((ROOT / "tools/art/map_grid/layouts/shop_street.json").read_text(encoding="utf-8"))
rows, codes = d["rows"], d["codes"]
X0, X1, Y0, Y1 = 30, 67, 10, 31
S = 40
TOP = (4, 63, -1, 21)
STAIRS = {(35, y) for y in (21, 22, 23)} | {(36, y) for y in (21, 22, 23)} | {(37, y) for y in (21, 22, 23)}
NEW_BLOCK = {(x, y) for y in (21, 22) for x in list(range(4, 35)) + list(range(38, 64))} | {(63, y) for y in list(range(5, 10)) + list(range(11, 19)) + [20]} | {(4, 19)}
COL = {"上层台面": (176, 214, 140), "草唇": (122, 178, 60), "石壁": (150, 100, 60), "石阶": (240, 170, 60), "台下": (96, 150, 80),
       "池水": (70, 140, 210), "池岸": (120, 200, 220), "土路": (226, 196, 130), "石板": (190, 188, 180)}


def kind(x, y):
    if (x, y) in STAIRS: return "石阶"
    in_top = TOP[0] <= x <= TOP[1] and TOP[2] <= y <= TOP[3]
    if TOP[0] <= x <= TOP[1] and y in (22, 23): return "石壁"
    c = rows[y][x]
    g = codes[c]["ground"]
    if c == "w": return "池水"
    if c == "h": return "池岸"
    if in_top and y == 21: return "草唇"
    if g in ("dirt", "soil"): return "土路"
    if g == "stone": return "石板"
    return "上层台面" if in_top else "台下"


font = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 15)
small = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 12)
W, H = (X1 - X0) * S, (Y1 - Y0) * S
img = Image.new("RGB", (W + 230, H + 30), (250, 250, 246))
dr = ImageDraw.Draw(img)
for y in range(Y0, Y1):
    for x in range(X0, X1):
        px, py = (x - X0) * S + 30, (y - Y0) * S + 30
        dr.rectangle([px, py, px + S - 1, py + S - 1], fill=COL[kind(x, y)], outline=(255, 255, 255))
        if (x, y) in NEW_BLOCK:
            dr.rectangle([px + 2, py + 2, px + S - 3, py + S - 3], outline=(220, 30, 30), width=3)
for x in range(X0, X1, 2):
    dr.text(((x - X0) * S + 34, 6), str(x), fill=(60, 60, 60), font=small)
for y in range(Y0, Y1):
    dr.text((4, (y - Y0) * S + 40), str(y), fill=(60, 60, 60), font=small)
for fx, fy in [(34.5, 22.95), (39.6, 22.95)]:   # 正式图石阶口那对石灯笼的脚底
    cx, cy = (fx - X0) * S + 30, (fy - Y0) * S + 30
    dr.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], outline=(220, 30, 30), width=4)
cx, cy = (63.5 - X0) * S + 30, (21.5 - Y0) * S + 30   # 捉虫点 bush_shop_street_1
dr.regular_polygon((cx, cy, 11), 5, fill=(255, 140, 0))
for fx, fy in [(39.5, 25.0), (36.5, 19.0)]:   # 截图里主角站的地方
    cx, cy = (fx - X0) * S + 30, (fy - Y0) * S + 30
    dr.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=(40, 80, 220))
# 机位框
x0, y0 = (33 - X0) * S + 30, (11.6 - Y0) * S + 30
dr.rectangle([x0, y0, x0 + 30 * S, y0 + 16.8 * S], outline=(20, 20, 20), width=3)
lx = W + 50
ly = 30
for k, c in COL.items():
    dr.rectangle([lx, ly, lx + 22, ly + 22], fill=c, outline=(80, 80, 80))
    dr.text((lx + 30, ly + 1), k, fill=(20, 20, 20), font=font)
    ly += 32
dr.rectangle([lx, ly, lx + 22, ly + 22], outline=(220, 30, 30), width=3); dr.text((lx + 30, ly + 1), "试做后新挡住", fill=(20, 20, 20), font=font); ly += 32
dr.ellipse([lx + 2, ly + 2, lx + 20, ly + 20], outline=(220, 30, 30), width=4); dr.text((lx + 30, ly + 1), "正式图双灯脚底", fill=(20, 20, 20), font=font); ly += 32
dr.regular_polygon((lx + 11, ly + 11, 11), 5, fill=(255, 140, 0)); dr.text((lx + 30, ly + 1), "捉虫点", fill=(20, 20, 20), font=font); ly += 32
dr.ellipse([lx + 4, ly + 4, lx + 18, ly + 18], fill=(40, 80, 220)); dr.text((lx + 30, ly + 1), "主角站位", fill=(20, 20, 20), font=font); ly += 32
dr.rectangle([lx, ly, lx + 22, ly + 22], outline=(20, 20, 20), width=3); dr.text((lx + 30, ly + 1), "机位 (48,20)", fill=(20, 20, 20), font=font)
img.save(sys.argv[1] if len(sys.argv) > 1 else "check_map.png")
print("检查图好了")

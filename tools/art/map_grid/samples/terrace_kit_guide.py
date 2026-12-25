# 北阶试做第二关（2026-11-22，方法分析第四节“准备哪些图”）：给 ChatGPT 网页的两张附图。
# 1) 布局参考图 terrace_guide.png：1536×1024，每格 96 像素（16×10 格）。一块长方形高台（顶面 1～4 行、1～14 列），
#    南面石壁在 5～6 行；石壁中间 9～11 列是三格宽石阶，8、12 列是石阶两侧的挡墙；西头 1 列、东头 14 列往北拐成侧边。
#    品红 = 不画（台下地面、台顶中间都由游戏地面自己画）；黄绿 = 草唇一圈；米色 = 石壁；橙 = 石阶；深米 = 石阶两侧挡墙；浅灰 = 侧边露出的一窄条石壁。
# 2) 现有材质拼图 terrace_materials.jpg：商店街已用的米色石材（石桥、广场石板、旧石垣）和现在的崖套件（只看结构，颜色不要）。
# 用法：uv run --offline --with pillow python tools/art/map_grid/samples/terrace_kit_guide.py <输出目录>
import sys
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT.mkdir(parents=True, exist_ok=True)
G = 96
MAG = (255, 0, 255)
LIP = (170, 210, 70)
WALL = (214, 196, 160)
CHEEK = (176, 156, 122)
STAIR = (240, 160, 70)
SIDE = (190, 190, 190)

img = Image.new("RGB", (1536, 1024), MAG)
d = ImageDraw.Draw(img)
X0, X1, Y0, Y1 = 1, 14, 1, 4          # 顶面
rim = int(G * 0.35)
# 顶面一圈草唇（北沿、西侧、东侧、南沿）
d.rectangle([X0 * G, Y0 * G, (X1 + 1) * G - 1, Y0 * G + rim], fill=LIP)
d.rectangle([X0 * G, Y0 * G, X0 * G + rim, (Y1 + 1) * G - 1], fill=LIP)
d.rectangle([(X1 + 1) * G - rim, Y0 * G, (X1 + 1) * G - 1, (Y1 + 1) * G - 1], fill=LIP)
d.rectangle([X0 * G, (Y1 + 1) * G - rim, (X1 + 1) * G - 1, (Y1 + 1) * G - 1], fill=LIP)
# 东西两侧露出的一窄条石壁（在顶面最外一列的外侧）
side = int(G * 0.22)
d.rectangle([(X1 + 1) * G - side, (Y0 + 1) * G, (X1 + 1) * G - 1, (Y1 + 1) * G - 1], fill=SIDE)
d.rectangle([X0 * G, (Y0 + 1) * G, X0 * G + side, (Y1 + 1) * G - 1], fill=SIDE)
# 南面石壁两行
d.rectangle([X0 * G, (Y1 + 1) * G, (X1 + 1) * G - 1, (Y1 + 3) * G - 1], fill=WALL)
# 三格宽石阶（9～11 列，从墙脚爬到草唇）和两侧挡墙（8、12 列）
d.rectangle([9 * G, (Y1 + 1) * G - rim, 12 * G - 1, (Y1 + 3) * G - 1], fill=STAIR)
for k in range(6):
    y = (Y1 + 1) * G - rim + int(k * (2 * G + rim) / 6)
    d.line([9 * G, y, 12 * G - 1, y], fill=(150, 90, 40), width=3)
for cx in (8, 12):
    d.rectangle([cx * G, (Y1 + 1) * G - rim - 10, (cx + 1) * G - 1, (Y1 + 3) * G - 1], fill=CHEEK)
# 格子线
for x in range(0, 1537, G):
    d.line([x, 0, x, 1023], fill=(60, 60, 60), width=2)
for y in range(0, 1025, G):
    d.line([0, y, 1535, y], fill=(60, 60, 60), width=2)
img.save(OUT / "terrace_guide.png")

# 材质拼图：石桥、广场石板、旧石垣（米色石材的颜色和描边）＋ 现在的崖套件（只看结构）
A = ROOT / "assets"
parts = [
    Image.open(A / "map_shop_street/spring/bridge_stone.png").convert("RGBA"),
    Image.open(A / "map_shop_street/spring/plaza_floor.png").convert("RGBA").crop((0, 0, 512, 300)),
    Image.open(A / "map_shop_street/spring/ledge_straight.png").convert("RGBA"),
    Image.open(A / "map_format/cliff_kit/spring/cliff_kit.png").convert("RGBA"),
]
parts = [p.crop(p.getbbox()) for p in parts]
W = 1400
rows = []
for p in parts:
    k = min(W / p.width, 300 / p.height)
    rows.append(p.resize((int(p.width * k), int(p.height * k)), Image.LANCZOS))
H = sum(r.height for r in rows) + 30 * (len(rows) + 1)
sheet = Image.new("RGBA", (W + 60, H), (250, 250, 246, 255))
y = 30
for r in rows:
    sheet.alpha_composite(r, (30, y))
    y += r.height + 30
sheet.convert("RGB").save(OUT / "terrace_materials.jpg", quality=92)
print("参考图好了", OUT)

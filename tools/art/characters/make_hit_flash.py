# 打中闪光图（2026-11-15 打击感返工，用户：斧头带一套木屑、树自己又带一套，两套特效）。
# 工具打中特效 assets/characters/fx/hit_<工具>.png 里画了木片、石块、草叶；碎片改由 impact_fx.gd 的新碎屑图出，
# 打中特效只留冲击的闪光。这里从 hit_pickaxe.png 只取火星闪光那几道（暖色：红明显高于蓝的像素），石块、石子、灰色描边去掉，
# 转成浅灰白（游戏里按材料上色：木头偏暖白、石头偏黄），排法不变：1 行 6 帧、每格 96×96、打中点 (48,64)。不是新画的图。
# 用法：uv run --offline --with pillow python tools/art/characters/make_hit_flash.py ，之后 --import。
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
SRC = ROOT / "assets/characters/fx/hit_pickaxe.png"
OUT = ROOT / "assets/characters/fx/hit_flash.png"

im = Image.open(SRC).convert("RGBA")
out = Image.new("RGBA", im.size, (0, 0, 0, 0))
px = im.load()
po = out.load()
for y in range(im.height):
    for x in range(im.width):
        r, g, b, a = px[x, y]
        if a < 8 or r < 110 or r - b < 60:
            continue
        # 亮的芯（黄、白）接近白，红色描边变中灰：亮度 = 绿通道（火星里黄芯绿高、红描边绿低）
        v = int(150 + (255 - 150) * min(1.0, g / 230.0))
        po[x, y] = (v, v, v, a)
out.save(OUT)
print("写好", OUT)

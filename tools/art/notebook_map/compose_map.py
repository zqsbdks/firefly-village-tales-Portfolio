# 手账地图纸成品：以第一张生成图 map_r1 为底，从同一对话的 map_r3 切出“竹林小湖＋牌子”“防风松＋牌子”两小块，
# 羽化后贴到月影竹林、潮风坂的位置（ChatGPT 两次局部修改都整张重画，故手工拼）；再按地图板 600:538 裁上下。
# 用法：uv run --offline --with pillow python tools/art/notebook_map/compose_map.py <批次目录> <输出.png>
import sys
from PIL import Image, ImageDraw, ImageFilter

# (r3 里的区域, 缩放, 贴到 r1 的中心)
PATCHES = [
	((330, 390, 550, 572), 0.85, (325, 595)),   # 月影竹林：竹丛、小圆池、空白牌子
	((320, 800, 510, 915), 0.85, (490, 935)),   # 潮风坂：防风松、空白牌子
]


def main(batch, out):
	base = Image.open(f"{batch}/raw/map_r1.png").convert("RGB")
	src = Image.open(f"{batch}/raw/map_r3.png").convert("RGB")
	for box, k, (cx, cy) in PATCHES:
		p = src.crop(box)
		p = p.resize((round(p.width * k), round(p.height * k)), Image.LANCZOS)
		# 椭圆羽化遮罩，外圈约 20 像素渐隐；中间实心盖住原来的树
		m = Image.new("L", p.size, 0)
		ImageDraw.Draw(m).ellipse([p.width * 0.06, p.height * 0.06, p.width * 0.94, p.height * 0.94], fill=255)
		m = m.filter(ImageFilter.GaussianBlur(14))
		base.paste(p, (cx - p.width // 2, cy - p.height // 2), m)
	w, h = base.size
	ch = round(w * 538 / 600)
	top = (h - ch) // 2
	base.crop((0, top, w, top + ch)).save(out, optimize=True)
	print(out, w, ch)


if __name__ == "__main__":
	main(sys.argv[1], sys.argv[2])

# 手账地图纸的布局参考图：按 ui/clear_farm/notebook.gd 的 MAP_LAYOUT（示意图像素）画 22 区色块、河、海、山，
# 给 ChatGPT 出图当构图依据。不写字。
# 用法：uv run --offline --with pillow python tools/art/notebook_map/make_guide.py <输出.png>
import sys
from PIL import Image, ImageDraw

LAYOUT = {
	"farm": [412, 362, 80, 65], "shop_street": [300, 330, 96, 72], "sakurazaka": [204, 334, 80, 64], "furinkoji": [308, 250, 80, 64],
	"tadokoro_ranch": [508, 360, 80, 64], "misake": [320, 130, 144, 104], "cicada_forest": [408, 250, 120, 96],
	"shiomi_harbor": [292, 474, 112, 64], "shionone_beach": [428, 470, 120, 64], "cloud_onsen": [404, 58, 80, 56],
	"hinata_slope": [96, 194, 96, 72], "bamboo_grove": [232, 256, 64, 56], "bus_stop": [124, 350, 64, 32], "sea_slope": [308, 418, 80, 40],
	"jizo_path": [140, 280, 80, 40], "kyokyoku_trail": [96, 130, 72, 48], "reed_boardwalk": [560, 194, 80, 40],
	"cedar_forest": [544, 250, 112, 88], "mirror_lake": [540, 82, 120, 96], "star_crater": [72, 18, 96, 96],
	"aoba_gorge": [184, 102, 112, 80], "underground_stream": [184, 6, 112, 80]}
# 每区底色（地貌）
COLOR = {
	"farm": "#d9c27a", "shop_street": "#e0b48a", "sakurazaka": "#f0bcc8", "furinkoji": "#e3c49a", "tadokoro_ranch": "#c9d97a",
	"misake": "#d98a6a", "cicada_forest": "#5f9a4a", "shiomi_harbor": "#d8b890", "shionone_beach": "#f0dca0", "cloud_onsen": "#a8d8d0",
	"hinata_slope": "#a8c860", "bamboo_grove": "#9ad08a", "bus_stop": "#c8b8a0", "sea_slope": "#9ab86a", "jizo_path": "#b8a880",
	"kyokyoku_trail": "#8aa070", "reed_boardwalk": "#c8c890", "cedar_forest": "#3f7a4a", "mirror_lake": "#7ab8e0", "star_crater": "#8a8aa8",
	"aoba_gorge": "#9a8aa0", "underground_stream": "#5a5468"}
W, H = 600, 538          # 地图板（示意图像素，原点在 x=66,y=2）
OX, OY = 66, 2
S = 1024 / W             # 输出 1024 宽
TOP = (1024 - round(H * S)) // 2


def p(x, y):
	return ((x - OX) * S, (y - OY) * S + TOP)


def center(a):
	r = LAYOUT[a]
	return p(r[0] + r[2] / 2, r[1] + r[3] / 2)


def main(out):
	im = Image.new("RGB", (1024, 1024), "#f4e8cc")
	d = ImageDraw.Draw(im)
	# 北边群山带
	d.rectangle([0, TOP, 1024, p(0, 60)[1]], fill="#cbbd9c")
	for x in range(30, 1024, 90):
		y = p(0, 40)[1]
		d.polygon([(x, y + 40), (x + 45, y - 30), (x + 90, y + 40)], fill="#a8987a")
	# 南边海
	d.rectangle([0, p(0, 505)[1], 1024, 1024 - TOP], fill="#6aa8d8")
	# 区之间的路（出入口）
	links = [("shop_street", "farm"), ("shop_street", "sakurazaka"), ("shop_street", "furinkoji"), ("shop_street", "sea_slope"),
		("sakurazaka", "bus_stop"), ("sakurazaka", "jizo_path"), ("jizo_path", "hinata_slope"), ("hinata_slope", "kyokyoku_trail"),
		("kyokyoku_trail", "star_crater"), ("furinkoji", "misake"), ("furinkoji", "bamboo_grove"), ("misake", "cloud_onsen"),
		("misake", "aoba_gorge"), ("aoba_gorge", "underground_stream"), ("misake", "cicada_forest"), ("farm", "cicada_forest"),
		("farm", "tadokoro_ranch"), ("cicada_forest", "cedar_forest"), ("cedar_forest", "reed_boardwalk"), ("reed_boardwalk", "mirror_lake"),
		("sea_slope", "shiomi_harbor"), ("shiomi_harbor", "shionone_beach"), ("tadokoro_ranch", "shionone_beach")]
	for a, b in links:
		d.line([center(a), center(b)], fill="#b08850", width=7)
	for a, r in LAYOUT.items():
		x0, y0 = p(r[0], r[1])
		x1, y1 = p(r[0] + r[2], r[1] + r[3])
		d.rounded_rectangle([x0 + 3, y0 + 3, x1 - 3, y1 - 3], 18, fill=COLOR[a], outline="#7a5a3a", width=3)
	# 湖
	for a, f in [("mirror_lake", 0.62), ("star_crater", 0.5)]:
		cx, cy = center(a)
		r = LAYOUT[a][2] * S * f / 2
		d.ellipse([cx - r, cy - r * 0.8, cx + r, cy + r * 0.8], fill="#4a90d0", outline="#3a6a9a", width=4)
	cx, cy = center("bamboo_grove")
	d.ellipse([cx - 22, cy + 8, cx + 22, cy + 30], fill="#4a90d0")
	# 泉川：御岳 → 风铃巷 → 商店街 → 潮风坂 → 汐见港
	sen = [p(372, 200), p(360, 280), p(352, 360), p(350, 440), p(345, 515)]
	d.line(sen, fill="#3a80d0", width=8, joint="curve")
	# 萤川：御岳东 → 天镜湖 → 芦花栈道 → 千年杉林 → 蝉时雨森林 → 田所牧场 → 潮音滩
	hot = [p(440, 170), p(520, 150), p(590, 130), p(600, 230), p(590, 290), p(470, 300), p(500, 340), p(540, 400), p(520, 480), p(515, 515)]
	d.line(hot, fill="#3a80d0", width=8, joint="curve")
	# 每区中间留的浅色空白（叠地名和图钉的位置）
	for a, r in LAYOUT.items():
		cx, cy = center(a)
		w = min(r[2] * S * 0.62, 70)
		d.rounded_rectangle([cx - w / 2, cy - 11, cx + w / 2, cy + 11], 6, fill="#fff6dc", outline="#c8a878", width=2)
	im.save(out)


if __name__ == "__main__":
	main(sys.argv[1])

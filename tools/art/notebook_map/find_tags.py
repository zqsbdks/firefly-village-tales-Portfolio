# 找出手绘地图纸上画好的空白小牌子（浅米色圆角条），按最近的地区中心对上 MAP_LAYOUT 的地区，
# 输出每个地区牌子中心在地图板上的坐标（地图板 600×538，原点同 notebook.gd 的 x-66、y-2）。
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/notebook_map/find_tags.py <裁好的地图.png>
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from make_guide import LAYOUT, OX, OY, W, H


def main(path):
	im = Image.open(path).convert("RGB")
	a = np.asarray(im).astype(int)
	r, g, b = a[..., 0], a[..., 1], a[..., 2]
	cream = (r > 240) & (g > 228) & (g < 250) & (b > 182) & (b < 218)
	lab, n = ndimage.label(cream)
	sx, sy = W / im.width, H / im.height
	tags = []
	for i, sl in enumerate(ndimage.find_objects(lab)):
		h = sl[0].stop - sl[0].start
		w = sl[1].stop - sl[1].start
		fill = (lab[sl] == i + 1).mean()
		if w * sx < 25 or h * sy < 7 or h * sy > 25 or w / h < 1.8 or fill < 0.7: continue
		tags.append(((sl[1].start + w / 2) * sx, (sl[0].start + h / 2) * sy, w * sx, h * sy))
	left = dict(LAYOUT)
	out = {}
	for cx, cy, w, h in sorted(tags, key=lambda t: t[2] * t[3], reverse=True):
		best = min(left, key=lambda k: (left[k][0] - OX + left[k][2] / 2 - cx) ** 2 + (left[k][1] - OY + left[k][3] / 2 - cy) ** 2, default=None)
		if best is None: break
		out[best] = [round(cx), round(cy), round(w), round(h)]
		del left[best]
	for k, v in out.items(): print(f'"{k}": {v},')
	print("找到牌子", len(tags), "没对上的地区", list(left))


if __name__ == "__main__":
	main(sys.argv[1])

# -*- coding: utf-8 -*-
"""主角高清预览图（2026-11-22 用户：创建页、读档页、选人物页的小人用高清大图画，像旁边木牌一样细腻；换装已删，只要默认形象）。
从现在这套走路图的原图（第四版，art_work/hero_walk4_20261114，原图 1536×1024、每帧约 384×512，人物高约 340～400 像素）直接切，
不经过游戏里 96×128 的小图，所以细节是原图的。

- 每帧和游戏里现有的那一帧对位：比例 = 游戏帧人物外框高 ÷ 原图帧人物外框高（一张原图 8 帧取中位数），位置按外框底边中点对齐，
  所以高清帧缩到游戏大小时和地图上的小人重合。
- 四个方向的站姿把 anchors.json 的 sheet_scale.walk、sheet_foot.walk（各方向画的大小不同、脚底高低不同）烤进图里：
  四张站姿一样高、脚底在同一条线上，画的时候不用再按方向缩放。
- 颜色：原图衣服是标记色（绿上衣、蓝裤子、红鞋），照 slice_hero_motion.split_layers 转灰度，再乘游戏里的默认色（parts.json 的 01 号）。
- 输出 assets/characters/<主角>/preview_hd.png：8 列 × 2 行，每格 360×480（游戏一格 96×128 的 3.75 倍）。
  小人在屏幕上最大是 2560×1440 下的选人物页，游戏原图的 3.6 倍（创建页 3.0 倍），所以画的时候都是缩小、不会放大。
  第 1 行朝下走 8 帧（同走路图朝下那行），第 2 行前 4 格是站姿：朝下、朝上、朝左、朝右。
  原图本身只有游戏的 3.4～3.9 倍大：男主角朝下是从原图缩小（0.96 倍），侧面、朝上站姿约 1 倍；女主角原图画得小一点，朝下放大 3%、侧面站姿放大 7%、朝上站姿放大 12%。

用法：uv run --offline --with pillow --with numpy python -X utf8 tools/art/characters/build_hero_hd.py [原图目录]
原图默认在 F:/gg_api/美术原图备份_20261118/lead/art_work/hero_walk4_20261114/raw（hw4_walk_<m|f>_<down|right|up>.png）。
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops

sys.path.insert(0, str(Path(__file__).resolve().parent))
import slice_hero_motion as S  # noqa: E402

ROOT = Path(S.ROOT)
RAW = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("F:/gg_api/美术原图备份_20261118/lead/art_work/hero_walk4_20261114/raw")
F = 3.75
CELL = (96, 128)
HD = (round(CELL[0] * F), round(CELL[1] * F))
ROW = {"down": 0, "up": 1, "left": 2, "right": 3}
GAME_LAYERS = ["body", "hairskin", "bottom", "top", "shoes", "hair"]
SEEN = 100  # 透明度超过这个数算人物外框


def box_of(alpha: np.ndarray):
	ys, xs = np.nonzero(alpha > SEEN)
	return (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1) if len(xs) else None


def game_boxes(folder: str) -> dict:
	"""游戏里现有走路图每格的人物外框：{行: [8 个 (x0, y0, x1, y1)，格内坐标]}。"""
	d = ROOT / "assets/characters" / folder
	comp = None
	for name in GAME_LAYERS:
		p = d / ("walk_%s.png" % name)
		if p.exists():
			im = Image.open(p).convert("RGBA")
			comp = im if comp is None else Image.alpha_composite(comp, im)
	a = np.asarray(comp)[..., 3]
	return {r: [box_of(a[r * CELL[1]:(r + 1) * CELL[1], i * CELL[0]:(i + 1) * CELL[0]]) for i in range(a.shape[1] // CELL[0])] for r in range(4)}


def tints(folder: str) -> dict:
	parts = json.loads((ROOT / "assets/characters" / folder / "parts.json").read_text(encoding="utf-8"))
	out = {}
	for slot in ("top", "bottom", "shoes"):
		col = next((str(i.get("color", "")) for i in parts.get(slot, []) if i.get("id") == "01"), "")
		out[slot] = tuple(int(col[i:i + 2], 16) for i in (0, 2, 4)) + (255,) if col else (255, 255, 255, 255)
	return out


def despill(im: Image.Image) -> Image.Image:
	"""去底残留的品红（缩到游戏大小看不出，高清图上是描边外一圈紫边、袖子和马尾之间的粉点）：红、蓝同时比绿高出一截的像素，
	把多出来的品红成分减掉（描边回到深色）；又亮又粉的孤立点直接去掉。人物本身没有紫色、品红色。"""
	a = np.asarray(im).astype(np.float64)
	r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
	m = np.minimum(r, b) - g
	hit = (al > 0) & (m > 20)
	a[..., 3] = np.where(hit & (np.minimum(r, b) > 150), 0, al)
	a[..., 0] = np.where(hit, r - m, r)
	a[..., 2] = np.where(hit, b - m, b)
	return Image.fromarray(a.round().astype(np.uint8), "RGBA")


def colored(frame: Image.Image, tint: dict) -> Image.Image:
	"""原图帧（标记色衣服）→ 游戏里默认那身的颜色。"""
	layers = S.split_layers(frame)
	# 红鞋的高光、暗部不够“纯红”，split_layers 留在身体层（缩到游戏大小看不出，高清图上是鞋面一块粉红）：
	# 人物最下面四分之一里、身体层偏红的像素并进鞋层（头发、皮肤的红没这么偏，也不在脚这一段）
	body = np.asarray(layers["body"]).astype(np.float64)
	shoes = np.asarray(layers["shoes"]).astype(np.float64)
	r, g, b, al = body[..., 0], body[..., 1], body[..., 2], body[..., 3]
	ys = np.nonzero((np.asarray(frame)[..., 3] > 0).any(1))[0]
	if len(ys):
		low = np.zeros(al.shape, bool)
		low[int(ys[0] + (ys[-1] - ys[0]) * 0.75):] = True
		more = low & (al > 0) & (r > g + 45) & (r > b + 45)
		v = np.clip(np.maximum(np.maximum(r, g), b) / S.MARK["shoes"] * 235.0, 0, 255)
		for c in range(3):
			shoes[..., c] = np.where(more, v, shoes[..., c])
		shoes[..., 3] = np.where(more, al, shoes[..., 3])
		body[..., 3] = np.where(more, 0, al)
		layers["body"] = Image.fromarray(body.round().astype(np.uint8), "RGBA")
		layers["shoes"] = Image.fromarray(shoes.round().astype(np.uint8), "RGBA")
	out = despill(layers["body"])
	for slot in ("bottom", "top", "shoes"):
		out = Image.alpha_composite(out, ImageChops.multiply(layers[slot], Image.new("RGBA", frame.size, tint[slot])))
	return out


def build(g: str, folder: str) -> None:
	anchors = json.loads((ROOT / "assets/characters" / folder / "anchors.json").read_text(encoding="utf-8"))
	ks = anchors.get("sheet_scale", {}).get("walk", 1.0)
	fs = anchors.get("sheet_foot", {}).get("walk", 0.0)
	boxes = game_boxes(folder)
	tint = tints(folder)
	cells = {}
	for d in ("down", "right", "up"):
		row = ROW[d]
		k = float(ks[row]) if isinstance(ks, list) else float(ks)
		lift = float(fs[row]) if isinstance(fs, list) else float(fs)
		frames = [f for r in S.split(S.A.keyed(RAW / ("hw4_walk_%s_%s.png" % (g, d))), 2, 4) for f, _, _ in r]
		raw_boxes = [box_of(np.asarray(f)[..., 3]) for f in frames]
		s = float(np.median([(gb[3] - gb[1]) / (rb[3] - rb[1]) for gb, rb in zip(boxes[row], raw_boxes)]))
		use = range(len(frames)) if d == "down" else [len(frames) // 2 - 1]  # 朝下 8 帧都要；别的方向只要站立帧（同 prop.gd 的 walk_frame）
		for i in use:
			stand = d != "down" or i == len(frames) // 2 - 1
			gb, rb = boxes[row][i], raw_boxes[i]
			for kind in (["walk"] if d == "down" else []) + (["stand"] if stand else []):
				kk, ll = (k, lift) if kind == "stand" else (1.0, 0.0)  # 朝下走路那 8 帧不缩放（朝下这行 k=1、lift=0）
				scale = s * F * kk
				q = colored(S.A.scale(frames[i], scale), tint)
				# 游戏里：格子底边中点 (48, 128) 为基准乘 kk，再往上抬 ll 源像素
				gx = CELL[0] / 2 + ((gb[0] + gb[2]) / 2 - CELL[0] / 2) * kk
				gy = CELL[1] - (CELL[1] - gb[3]) * kk - ll
				x = round(gx * F - (rb[0] + rb[2]) / 2 * scale)
				y = round(gy * F - rb[3] * scale)
				canvas = Image.new("RGBA", HD, (0, 0, 0, 0))
				S.paste(canvas, q, x, y)
				cells[(kind, d, i)] = canvas
		print("  %s %s 原图到游戏 %.4f，高清图里原图按 %.3f 倍（站姿再乘 %.3f）" % (folder, d, s, s * F, k))
	sheet = Image.new("RGBA", (HD[0] * 8, HD[1] * 2), (0, 0, 0, 0))
	for i in range(8):
		sheet.alpha_composite(cells[("walk", "down", i)], (i * HD[0], 0))
	stand_i = 8 // 2 - 1
	right = cells[("stand", "right", stand_i)]
	for col, im in enumerate([cells[("stand", "down", stand_i)], cells[("stand", "up", stand_i)], right.transpose(Image.FLIP_LEFT_RIGHT), right]):
		sheet.alpha_composite(im, (col * HD[0], HD[1]))
	S.A.save(sheet, "assets/characters/%s/preview_hd.png" % folder)


if __name__ == "__main__":
	for g, folder in S.HEROES.items():
		build(g, folder)

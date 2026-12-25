"""人物大小统一（2026-11-19，人物忽大忽小回退修复；用户：任何动作人都不能变大变小，站着时大人一样高、小孩明显小）。

两件事，都只量人体、不量手里的东西（举过头顶的物品、鱼竿、食物、工具都不算）：
1. 动作表修正 sheet_scale：同一个人各张动作表画得大小不一（跑步图头大一圈，主角吃、喝、钓竿、收鱼大一成，举东西小两成多），
   以脚底为基准缩回和他自己的走路图一样大。
   - 主角（分层图）：头宽 = 头发层的宽，身高 = 头发层顶到身体、鞋层底（双手举过头顶也不算高）；
     缩放 = √(走路头宽 ÷ 这张头宽 × 走路身高 ÷ 这张身高)，取朝下那一行各帧中位数。举东西（carry）也走这一套，原 carry_scale 不再用。
   - 村民跑步图（整张图）：头宽 = 每格不透明部分上面 25% 高度里最宽一行（帽子在同季节两张图里一样，互相抵消），身高 = 中线头顶到脚底；
     同样取几何平均。坐姿、剧情动作表另有 pose_anchors.json 的 scale / story_scale（measure_pose_scale.py 等）。
   差不到 4% 的不写（当 1）；结果夹在 0.7～1.45。
   2026-11-22 用户试玩：四个方向站着、跑着大小都不一样（女主角走路图侧面画到 126 源像素、朝下 104）。原来只量朝下那一行，
   现在主角每张四行的表存 4 个数（朝下、朝上、朝左、朝右）：朝上、朝左、朝右按这一行的“直立身高”（各帧身高从高到低取前一半的中位数，
   弯腰、跳起的帧不算）和朝下那行对齐（同一张表四个方向姿势一样，比值就是画的大小差）；走路、跑步、浴巾走路的朝下那行直接按直立身高
   对齐走路站姿（hero_stand），其他表朝下那行照旧按头宽×身高。
   同时写 "sheet_foot"：走路类的表每一行贴地帧的脚底要往上抬多少源像素才和站姿脚底在同一条线上（见 heroes()）。
   走路、浴巾走路每个方向按这一行的站立帧定缩放和脚底线（迈步帧伸出去的脚不算），跑步按直立帧身高和贴地帧脚底。
   村民写进 assets/characters/pose_anchors.json 每人的 "sheet_scale"；主角写进 assets/characters/<主角>/anchors.json 的 "sheet_scale"。
2. 站姿身高 config/character_heights.json：量每人走路图站立帧的身高写进 "stand_src"，人生阶段从设定原件抄进 "life_stage"；
   "adult_src"（成人基准身高）、"tiers"（各阶段倍数）、"personal"（设定里写明偏高偏矮的个人修正）是手定的，脚本不改。
   游戏里每人整体缩放 = adult_src × tiers[阶段] × personal ÷ stand_src（runtime/character_heights.gd）。
游戏里 npc_sprite.gd、prop.gd 画人时以脚底为基准乘“整体缩放 × 动作表修正”；坐卧整张图（人连家具）不缩。
测试 tests/clear_farm/test_clear_farm_regress_body.gd 用同样量法核对。
用法：uv run --offline --with pillow python -X utf8 tools/art/characters/measure_sheet_scale.py
"""
import json
import statistics
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
CHARS = ROOT / "assets/characters"
HEIGHTS = ROOT / "config/character_heights.json"
NPC_SOURCE = ROOT / "docs/design_source/npc_v4_1/source_v3_3/farm_npc_characters_v3_3.json"
CELL = (96, 128)
WORK = (224, 224)
BODY_LAYERS = ["body", "shoes", "bottom", "top"]
HERO_LAYERS = ["body", "hairskin", "bottom", "top", "shoes", "hair", "face"]
HERO_SHEETS = {"run": CELL, "carry": CELL, "pickup": CELL, "hold_low": CELL, "walk_towel": CELL,
	"stash": WORK, "fishcast": WORK, "fishwait": WORK}
HEROES = ["protagonist", "protagonist_female"]
SEASONS = ["", "_summer", "_autumn", "_winter"]
TOL = 0.04
HERO_TOL = 0.015  # 主角 2026-11-22 收到 1.5%：四向、走跑身高差在 2 源像素以内
HERO_THR = 127  # 主角逐方向、逐帧量的时候透明度 128 及以上算看得见（女主角工具表朝左第一帧脚上有一排透明度正好 128 的像素，按“大于 128”会漏掉）


def alpha_box(cell: Image.Image, thr: int = 128):
	return cell.getchannel("A").point(lambda v: 255 if v > thr else 0).getbbox()


def head_width(cell: Image.Image) -> int:
	a = cell.getchannel("A").point(lambda v: 255 if v > 128 else 0)
	bb = a.getbbox()
	if bb is None:
		return 0
	x0, y0, x1, y1 = bb
	px = a.load()
	best = 0
	for y in range(y0, y0 + max(1, int((y1 - y0) * 0.25))):
		xs = [x for x in range(x0, x1) if px[x, y]]
		if xs:
			best = max(best, xs[-1] - xs[0] + 1)
	return best


def center_height(cell: Image.Image, band: int = 8) -> int:
	a = cell.getchannel("A").point(lambda v: 255 if v > 100 else 0)
	bb = a.getbbox()
	if bb is None:
		return 0
	cx = (bb[0] + bb[2]) // 2
	col = a.crop((cx - band, 0, cx + band, cell.height)).getbbox()
	return bb[3] - col[1] if col else 0


def row0(im: Image.Image, cell, fn) -> float:
	vals = [fn(im.crop((i * cell[0], 0, (i + 1) * cell[0], cell[1]))) for i in range(im.width // cell[0])]
	vals = [v for v in vals if v > 0]
	return statistics.median(vals) if vals else 0.0


def clamp(s: float, tol: float = TOL) -> float:
	s = max(0.7, min(1.45, s))
	return 1.0 if abs(s - 1.0) < tol else round(s, 3)


# ---------- 主角：分层图，只量人体 ----------

def layer(d: Path, sheet: str, name: str):
	p = d / f"{sheet}_{name}.png"
	return Image.open(p).convert("RGBA") if p.exists() else None


def hero_body(d: Path, sheet: str, cell) -> tuple:
	"""(头宽, 身高) 朝下那一行各帧中位数：头宽 = 头发层宽；身高 = 头发层顶到身体、鞋层底。"""
	hair = layer(d, sheet, "hair")
	body = [im for im in (layer(d, sheet, n) for n in BODY_LAYERS) if im is not None]
	if hair is None or not body:
		return 0.0, 0.0
	ws, hs = [], []
	for i in range(hair.width // cell[0]):
		box = (i * cell[0], 0, (i + 1) * cell[0], cell[1])
		hb = alpha_box(hair.crop(box))
		bottoms = [b[3] for b in (alpha_box(im.crop(box)) for im in body) if b]
		if hb and bottoms:
			ws.append(hb[2] - hb[0])
			hs.append(max(bottoms) - hb[1])
	return (statistics.median(ws), statistics.median(hs)) if ws else (0.0, 0.0)


def hero_stand(d: Path) -> float:
	"""走路图站立格（第 3 帧，朝下）的身高：头发层顶到身体、鞋层底。"""
	hair = layer(d, "walk", "hair")
	box = (3 * CELL[0], 0, 4 * CELL[0], CELL[1])
	hb = alpha_box(hair.crop(box))
	bottoms = [b[3] for b in (alpha_box(im.crop(box)) for im in (layer(d, "walk", n) for n in BODY_LAYERS) if im) if b]
	return float(max(bottoms) - hb[1])


def hero_rows(d: Path, sheet: str, cell) -> list:
	"""每一行的直立身高：各帧身高（头发层顶到身体、鞋层底）从高到低取前一半的中位数。"""
	hair = layer(d, sheet, "hair")
	body = [im for im in (layer(d, sheet, n) for n in BODY_LAYERS) if im is not None]
	if hair is None or not body:
		return []
	out = []
	for r in range(hair.height // cell[1]):
		hs = []
		for i in range(hair.width // cell[0]):
			box = (i * cell[0], r * cell[1], (i + 1) * cell[0], (r + 1) * cell[1])
			hb = alpha_box(hair.crop(box), HERO_THR)
			bottoms = [b[3] for b in (alpha_box(im.crop(box), HERO_THR) for im in body) if b]
			if hb and bottoms:
				hs.append(max(bottoms) - hb[1])
		hs.sort()
		out.append(statistics.median(hs[len(hs) // 2:]) if hs else 0.0)
	return out


UPRIGHT = {"walk", "run", "walk_towel"}  # 朝下那行直接按直立身高对齐走路站姿


def hero_frames(d: Path, sheet: str, cell) -> list:
	"""每一行每一帧的 (身高, 脚底离格子底)：身高 = 头发层顶到身体、鞋层底；量不到的帧是 None。"""
	hair = layer(d, sheet, "hair")
	body = [im for im in (layer(d, sheet, n) for n in BODY_LAYERS) if im is not None]
	if hair is None or not body:
		return []
	out = []
	for r in range(hair.height // cell[1]):
		row = []
		for i in range(hair.width // cell[0]):
			box = (i * cell[0], r * cell[1], (i + 1) * cell[0], (r + 1) * cell[1])
			hb = alpha_box(hair.crop(box), HERO_THR)
			bottoms = [b[3] for b in (alpha_box(im.crop(box), HERO_THR) for im in body) if b]
			row.append((float(max(bottoms) - hb[1]), float(cell[1] - max(bottoms))) if hb and bottoms else None)
		out.append(row)
	return out


def hero_heads(d: Path, sheet: str, cell) -> list:
	"""每一行头有多大：头发层加额头皮肤层看得见的像素面积开方，各帧取中位数（2026-11-23：跑步按头对齐，马尾、刘海甩动对面积影响小）。"""
	hair = layer(d, sheet, "hair")
	skin = layer(d, sheet, "hairskin")
	if hair is None:
		return []
	out = []
	for r in range(hair.height // cell[1]):
		vals = []
		for i in range(hair.width // cell[0]):
			box = (i * cell[0], r * cell[1], (i + 1) * cell[0], (r + 1) * cell[1])
			a = hair.crop(box).getchannel("A")
			if skin is not None:
				a = Image.composite(Image.new("L", a.size, 255), a, skin.crop(box).getchannel("A").point(lambda v: 255 if v > HERO_THR else 0))
			n = sum(1 for v in a.getdata() if v > HERO_THR)
			if n:
				vals.append(n ** 0.5)
		out.append(statistics.median(vals) if vals else 0.0)
	return out


HEAD_SHEETS = {"run"}  # 2026-11-23 用户：跑步头比站着大——跑步表每个方向按头的大小对齐走路图同方向（乘走路那一行的缩放后），不按直立身高


GROUNDED = {"walk", "walk_towel"}  # 走路类的表：每个方向按这一行的站立帧（8 帧的表是第 3 帧）定缩放和脚底线


def heroes() -> dict:
	table = {}
	for name in HEROES:
		d = CHARS / name
		ww, wh = hero_body(d, "walk", CELL)
		stand = hero_stand(d)
		# 站姿脚底离格子底：走路图朝下站立帧（8 帧的表是第 3 帧，同 prop.gd 的 walk_frame）
		walk_frames = hero_frames(d, "walk", CELL)
		stand_gap = walk_frames[0][len(walk_frames[0]) // 2 - 1][1]
		sheets = {"walk": CELL, **HERO_SHEETS}
		for p in sorted(d.glob("work_*_hair.png")):
			sheets[p.name[:-len("_hair.png")]] = WORK
		scales = {}
		foots = {}
		for sheet, cell in sheets.items():
			rows = hero_rows(d, sheet, cell)
			if not rows or not rows[0]:
				continue
			frames = hero_frames(d, sheet, cell) if cell == CELL else []
			if sheet in UPRIGHT:
				k0 = stand / rows[0]
			else:
				sw, sh = hero_body(d, sheet, cell)
				k0 = (ww / sw * wh / sh) ** 0.5 if sw and sh else 1.0
			ks = [clamp(k0 * rows[0] / h, HERO_TOL) if h else clamp(k0, HERO_TOL) for h in rows]
			# 走路、浴巾走路：每个方向按这一行站立帧的身高对齐站姿（2026-11-22：女主角朝上走路，迈步帧后脚朝镜头伸得低、
			# 身高比站立帧多 5 像素，按各帧中位数算站着就矮 3 像素、脚悬空）；差不到 0.5% 的当 1
			stand_at = lambda row: row[len(row) // 2 - 1] if row and row[len(row) // 2 - 1] else None
			if sheet in GROUNDED and len(frames) == 4:
				ks = [clamp(stand / stand_at(row)[0], 0.005) if stand_at(row) else ks[r] for r, row in enumerate(frames)]
			# 脚底线（2026-11-22）：走路类的表（96×128 格）按格子底缩放后，脚底离格子底各表、各方向不一样（跑步图的脚画得比走路图低 2 像素），
			# sheet_foot = 站姿脚底离格子底 − 这一行基准帧脚底离格子底 × 这一行的缩放（源像素，正数＝画的时候往上抬这么多）。
			# 基准帧：走路、浴巾走路是这一行的站立帧；跑步、举东西、捡东西是脚最低的那帧（贴地帧）。
			lifts = []
			if len(frames) == 4 and len(ks) == 4:
				for r, row in enumerate(frames):
					got = [f for f in row if f]
					ref = stand_at(row) if sheet in GROUNDED else None
					lifts.append(round(stand_gap - (ref[1] if ref else min(g for _, g in got)) * ks[r], 2) if got else 0.0)
			if sheet in HEAD_SHEETS and len(ks) == 4:
				wh_, rh_ = hero_heads(d, "walk", CELL), hero_heads(d, sheet, cell)
				wk = scales.get("walk", [1.0] * 4)
				ks = [round((wk[r] if isinstance(wk, list) else wk) * wh_[r] / rh_[r], 3) if rh_[r] else ks[r] for r in range(4)]
				# 有的方向跑步图头画得相对身子小（女主角背面），按头对齐人会比站着高：直立身高最多比站姿高 2.5 源像素，头差仍在 2% 内
				ks = [min(ks[r], round((stand + 2.5) / rows[r], 3)) if rows[r] else ks[r] for r in range(4)]
				lifts = []
				for r, row in enumerate(frames):
					got = [f for f in row if f]
					lifts.append(round(stand_gap - min(g for _, g in got) * ks[r], 2) if got else 0.0)
			if len(ks) == 4:
				if any(k != 1.0 for k in ks):
					scales[sheet] = ks
			elif ks[0] != 1.0:
				scales[sheet] = ks[0]
			if lifts and any(abs(v) >= 0.5 for v in lifts):
				foots[sheet] = lifts
		path = d / "anchors.json"
		data = json.loads(path.read_text(encoding="utf-8"))
		data.pop("carry_scale", None)
		data["sheet_scale"] = scales
		data["sheet_foot"] = foots
		path.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
		table[name] = scales
	return table


# ---------- 村民跑步图 ----------

def run_scale(walk: Image.Image, run: Image.Image) -> float:
	hw, hr = row0(walk, CELL, head_width), row0(run, CELL, head_width)
	tw, tr = row0(walk, CELL, center_height), row0(run, CELL, center_height)
	if not (hw and hr and tw and tr):
		return 1.0
	return clamp((hw / hr * tw / tr) ** 0.5)


def villager_dirs() -> list:
	return [d for d in sorted(CHARS.iterdir()) if (d / "walk.png").exists() and not d.name.startswith("protagonist")]


def villagers() -> dict:
	path = CHARS / "pose_anchors.json"
	data = json.loads(path.read_text(encoding="utf-8"))
	table = {}
	for d in villager_dirs():
		scales = {}
		for season in SEASONS:
			walk, run = d / f"walk{season}.png", d / f"run{season}.png"
			if walk.exists() and run.exists():
				k = run_scale(Image.open(walk).convert("RGBA"), Image.open(run).convert("RGBA"))
				if k != 1.0:
					scales["run" + season] = k
		entry = data.setdefault(d.name, {})
		if scales:
			entry["sheet_scale"] = scales
		else:
			entry.pop("sheet_scale", None)
		table[d.name] = scales
	path.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
	return table


# ---------- 站姿身高 ----------

def villager_stand(d: Path) -> float:
	"""走路图朝下那一行各帧里最高的身高（中线头顶到脚底；迈步帧会矮一点，取最高那帧当站直）。"""
	im = Image.open(d / "walk.png").convert("RGBA")
	return float(max(center_height(im.crop((i * CELL[0], 0, (i + 1) * CELL[0], CELL[1]))) for i in range(im.width // CELL[0])))


def heights() -> dict:
	data = json.loads(HEIGHTS.read_text(encoding="utf-8")) if HEIGHTS.exists() else {}
	src = json.loads(NPC_SOURCE.read_text(encoding="utf-8"))
	stage = {str(p["id"]).removeprefix("npc."): p["life_stage"] for p in src["people"]}
	data.setdefault("adult_src", 114)
	data.setdefault("tiers", {"年轻成年人": 1.0, "成熟成年人": 1.0, "成年人": 1.0, "老年人": 0.96, "青少年": 0.86, "儿童": 0.74})
	data.setdefault("personal", {})
	data["life_stage"] = dict({h: "成年人" for h in HEROES}, **{d.name: stage.get(d.name, "成年人") for d in villager_dirs()})
	data["stand_src"] = dict({h: hero_stand(CHARS / h) for h in HEROES}, **{d.name: villager_stand(d) for d in villager_dirs()})
	HEIGHTS.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
	return data


if __name__ == "__main__":
	for who, s in heroes().items():
		print(who, s)
	v = villagers()
	print("村民跑步图要缩的：", sum(1 for s in v.values() if s), "人")
	h = heights()
	for who, st in h["stand_src"].items():
		k = h["adult_src"] * h["tiers"][h["life_stage"][who]] * float(h["personal"].get(who, 1.0)) / st
		print(f"  {who:20s} {h['life_stage'][who]:6s} 站姿 {st:5.1f} → 整体缩放 {k:.3f}")

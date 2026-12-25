extends RefCounted
## 流萤商店街 2026-11-22 改版（布局 A 河湾广场）专用的摆图：build_map_art.gd 在几处调这里，别的图不受影响。
## 素材在 assets/map_shop_street/<季节>/（ChatGPT 出图、art_work/shop_street_outdoor_20261122/cut.py 切的），换季照 /spring/ 换目录。
## - 林子按片挑树种：布局 JSON 的 forests 是每片林子的名字和轮廓（shop_street_layout.py 画的），一片一种树；
## - 灌木、篱笆、几种设施换成这批新图；石垣换新横条，过坎处摆石阶件、两头摆端头；
## - dressing：布局里逐件手摆的东西（名字、脚底格坐标、可选左右翻），按名字前缀分进贴地层或摆设层。

const SS := "res://assets/map_shop_street/spring/"
const ART := "res://assets/map_world/spring/"
const T := 16.0
const FOREST := {"扁柏林": "hinoki", "山毛榉林": "beech", "椎树林": "shii", "朴树林": "enoki", "梅林": "ume", "竹林": "bamboo", "东边竹林": "bamboo"}
const SHRUBS := ["shrub_camellia", "shrub_boxwood", "shrub_gardenia", "shrub_nandina", "shrub_hagi"]
## 设施标签 → 新图（没列的照用原来的图；长椅、路灯、告示板、水井有功能或测试对图名，不换）
const PROPS := {"木箱": "crate_stack", "柴垛": "firewood_small", "晒衣竿": "clothesline_a", "花坛": "planter_stone_round",
	"雨水桶": "barrel", "邮筒": "mailbox_wood", "站牌": "signpost_arrows",
	"石碑": "stele"}   # 2026-11-22 比例尺重画：石碑 1.2×2（商店街另存一份，不改各图共用的图）。长椅 2026-11-22 换成重画的 park_bench.png，各图共用，在 build_map_art.gd 的 PROPS 里换
const FLAT := ["tuft_", "edge_", "sand_", "grass_dark_", "pebbles_", "shell_", "lily_", "plaza_", "curb_", "stepping_", "pond_stones"]
const NODE := [["forest_", "林子"], ["shrub_", "灌木"], ["hedge_", "灌木"], ["meadow_", "灌木"], ["tea_row", "灌木"], ["fence_", "围栏"],
	["garden_arch", "围栏"], ["reed_", "芦苇"], ["cattail", "芦苇"], ["iris_", "芦苇"], ["boulder_", "大石"], ["wisteria_", "棚架"]]


static func tex(name: String) -> Texture2D:
	var p := SS + name + ".png"
	return load(p) if ResourceLoader.exists(p) else null


static func _in_poly(p: Vector2, pts: Array) -> bool:
	var hit := false
	var j := pts.size() - 1
	for i in pts.size():
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[j][0], pts[j][1])
		if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x: hit = not hit
		j = i
	return hit


## 这棵林子树（脚底所在格）落在哪片林子：返回树种（hinoki、bamboo……），不在任何一片里返回 ""。
static func forest_species(ctx: Dictionary, cell: Vector2i) -> String:
	var p := Vector2(cell) + Vector2(0.5, 0.5)
	for f in ctx.data.get("forests", []):
		if _in_poly(p, f.poly): return str(FOREST.get(str(f.name), ""))
	# 林缘被收边补出来的林子格（不在画的轮廓里）：找最近的一片
	var best := ""
	var bd := INF
	for f in ctx.data.get("forests", []):
		for q in f.poly:
			var d := p.distance_squared_to(Vector2(q[0], q[1]))
			if d < bd:
				bd = d
				best = str(FOREST.get(str(f.name), ""))
	return best


static func forest_tex(species: String, key_hash: float) -> Texture2D:
	if species == "bamboo":
		var b := ART + "bamboo_clump.png"
		return load(b) if ResourceLoader.exists(b) else null
	if species == "": return null
	return tex("forest_%s_%s" % [species, "big" if key_hash < 0.6 else "small"])


## 石垣过坎处的石阶件、两头的端头（横条本身由 build_map_art 的 _cliffs 用 ledge_straight 画）。
static func ledge_extras(ctx: Dictionary, b) -> void:
	var W: int = ctx.W
	var kind := "坎、石垣、山崖"
	var stairs := tex("ledge_stairs_soft")
	var end_l := tex("ledge_end_l_soft")
	var end_r := tex("ledge_end_r_soft")
	if stairs != null:
		for comp in b._comps(ctx, ["石阶"]):
			var foot := Vector2((comp[1] + comp[3]) / 2.0 * T, comp[4] * T)
			b._add(ctx.objects, stairs, foot, "石垣阶")
			for c in comp[0]: ctx.cover[c.y * W + c.x] = 1
	for y in ctx.H:
		for x in W:
			if ctx.names[y * W + x] != kind: continue
			var left: String = b._name(ctx, Vector2i(x - 1, y))
			var right: String = b._name(ctx, Vector2i(x + 1, y))
			# 上下错开一行的接口（左边这段的头挨着右边另一段的尾）：摆一件内凹转角，不再两头各摆端头
			var jog_l: bool = b._name(ctx, Vector2i(x - 1, y - 1)) == kind or b._name(ctx, Vector2i(x - 1, y + 1)) == kind
			var jog_r: bool = b._name(ctx, Vector2i(x + 1, y - 1)) == kind or b._name(ctx, Vector2i(x + 1, y + 1)) == kind
			if left != kind and left != "石阶" and end_l != null and not jog_l:
				b._add(ctx.objects, end_l, Vector2(x * T + end_l.get_width() / 8.0 - 6.0, (y + 1) * T), "石垣端")
			if right != kind and right != "石阶" and end_r != null and not jog_r:
				b._add(ctx.objects, end_r, Vector2((x + 1) * T - end_r.get_width() / 8.0 + 6.0, (y + 1) * T), "石垣端")
			var corner := tex("ledge_corner_in")
			if right != kind and right != "石阶" and jog_r and corner != null:
				var lower: int = y + 1 if b._name(ctx, Vector2i(x + 1, y + 1)) == kind else y
				b._add(ctx.objects, corner, Vector2((x + 1) * T, (lower + 1) * T), "石垣角")


## 桥：整张图按两岸之间的宽度等比缩放（桥头各搭上岸一格），不用横条拉伸（拉伸会把拱桥画成一块石墩）；宽两格的是小木桥。
static func bridge(ctx: Dictionary, b, comp: Array) -> bool:
	var h: int = comp[4] - comp[2]
	var t := tex("bridge_wood" if h <= 2 else "bridge_stone")
	if t == null: return false
	var left: float = comp[1] - 1.0
	var right: float = comp[3] + 1.0
	var k := (right - left) * T / float(t.get_width())
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.scale = Vector2(k, k)
	s.position = Vector2(left * T, (comp[2] + comp[4]) / 2.0 * T - t.get_height() * k * 0.55)
	s.name = "美术_桥_%d" % ctx.bridges.get_child_count()
	ctx.bridges.add_child(s)
	for c in comp[0]: ctx.cover[c.y * int(ctx.W) + c.x] = 1
	b._counts["桥"] = int(b._counts.get("桥", 0)) + 1
	return true


static func node_of(name: String) -> String:
	for n in NODE:
		if name.begins_with(n[0]): return n[1]
	return "设施"


## 布局里逐件手摆的东西：[名字, 脚底 x 格, 脚底 y 格, 翻转?]；贴地的进贴地层，别的进摆设层（会按背景规则表挡路、让路）。
static func dressing(ctx: Dictionary, b) -> void:
	for d in ctx.data.get("dressing", []):
		var name := str(d[0])
		var t := tex(name)
		if t == null:
			b._counts["缺图"] = int(b._counts.get("缺图", 0)) + 1
			continue
		var foot := Vector2(float(d[1]) * T, float(d[2]) * T)
		var flip: bool = d.size() > 3 and bool(d[3])
		var flat := false
		for p in FLAT:
			if name.begins_with(p): flat = true
		if flat:
			# 深色草斑网页画得太艳、像灌木：压暗、半透明，只给草地加深浅（美术标准 §18 草地成片深色草斑）
			var tint := Color(0.55, 0.72, 0.52, 0.5) if name.begins_with("grass_dark_") else Color.WHITE
			var o: Sprite2D = b._add(ctx.flat, t, foot, "贴地", 0.0, tint, flip)
			o.offset = Vector2(-t.get_width() / 2.0, -t.get_height() / 2.0)   # 贴地的按中心摆
		else:
			var node := node_of(name)
			if node == "林子":
				# 村里成丛的装饰树（2026-11-22 第五轮）：会摇、人走到后面变淡，树下一块椭圆影子；挡路按背景规则表只挡脚下那格（树干）
				var tr: Sprite2D = b._add(ctx.objects, t, foot, "村树", 3.0, Color.WHITE, flip, true)
				tr.set_meta("dressing", true)
				ctx.shadows.append([Vector4(foot.x, foot.y - 2.0, t.get_width() / 4.0 * 0.55 / 2.0, 7.0), 0.3])
				continue
			var sway := 3.0 if node in ["灌木", "芦苇"] else 0.0
			var o: Sprite2D = b._add(ctx.objects, t, foot, node, sway, Color.WHITE, flip, node == "设施" and t.get_height() > 96)
			o.set_meta("dressing", true)
			if node != "芦苇":
				ctx.shadows.append([Vector4(foot.x, foot.y - 1.0, t.get_width() / 4.0 * 0.4, 3.0), 0.2])


## 地面过渡平滑层（art_ground_smooth.gd）：挂在“地面”节点下，遮罩由 shop_street_smooth.py 按布局生成。
static func ground_smooth(ctx: Dictionary, b) -> void:
	var g: Node = ctx.m.get_node("地面")
	var old := g.get_node_or_null("美术_地面过渡")
	if old != null: old.free()
	var raw := "res://assets/map_shop_street/ground_raw.png"
	var sm := "res://assets/map_shop_street/ground_smooth.png"
	if not ResourceLoader.exists(raw) or not ResourceLoader.exists(sm): return
	var n := Node2D.new()
	n.set_script(load("res://tools/art/map_grid/art_ground_smooth.gd"))
	n.name = "美术_地面过渡"
	n.set("raw_mask", load(raw))
	n.set("smooth_mask", load(sm))
	n.set("cells", Vector2(ctx.W, ctx.H))
	n.set("texture", tex("plaza_floor"))
	g.add_child(n)
	b._counts["地面过渡"] = 1


# ---------------- 去重叠（2026-11-22 返工，主管：东西互相重叠、树压篱笆、花盆压长椅）----------------
# 摆完所有东西以后、算挡路之前跑：按每件图实际不透明的像素两两比，
# - 房子、石垣（横条、端头、转角、石阶）、篱笆、桥、按标签摆的设施（长椅、路灯、告示板、水井……）、装饰树不动；
# - 手摆的东西（meta dressing）压到别的就在附近挪（左右 4 单位一步、上下整格，最远 2 格），挪不开就去掉；
# - 林子边上的树、林缘灌木、灌木格的灌木压到别的就去掉，那一格改成草地（之后挡路按草地算，画面上空着的放开）。
# 同一结构的件之间不算：同一片林子（林子、林缘灌木、林子边灌木）、篱笆和篱笆、石垣各件之间。
const FIXED := ["房子", "石垣", "围栏", "桥", "装饰树"]
const FOREST_KINDS := ["林子", "林缘灌木", "灌木"]


static func _cat(o: Node) -> String:
	var n := String(o.name).trim_prefix("美术_")
	return n.get_slice("_", 0)


static func _info(o: Node) -> Dictionary:
	if not (o is Sprite2D) or o.texture == null: return {}
	var img: Image = o.texture.get_image()
	if img == null: return {}
	if img.is_compressed(): img.decompress()
	var sc: Vector2 = o.scale.abs()
	var tl: Vector2 = o.position + (o.offset if not o.centered else -o.texture.get_size() / 2.0) * o.scale
	var used := img.get_used_rect()
	return {"o": o, "img": img, "tl": tl, "sc": sc, "flip": o.flip_h, "w": o.texture.get_width(),
		"rect": Rect2(tl + Vector2(used.position) * sc, Vector2(used.size) * sc), "cat": _cat(o), "dressing": o.has_meta("dressing")}


static func _strip_info(o: Node) -> Dictionary:
	var img: Image = o.texture.get_image()
	if img.is_compressed(): img.decompress()
	var h: float = o.texture.get_height() * 0.25
	var r := Rect2(o.position + Vector2(0, -h), Vector2(float(o.length_px) * 0.25, h))
	return {"o": o, "img": img, "tl": r.position, "sc": Vector2(0.25, 0.25), "flip": false, "w": o.texture.get_width(), "rect": r,
		"cat": "石垣", "dressing": false, "strip": true, "start": float(o.start_px)}


static func _hit(it: Dictionary, p: Vector2) -> bool:
	var img: Image = it.img
	var q: Vector2 = (p - Vector2(it.tl)) / Vector2(it.sc)
	var x := int(q.x)
	var y := int(q.y)
	if it.get("strip", false): x = int(fposmod(float(it.start) + q.x, float(it.w)))
	elif it.flip: x = int(it.w) - 1 - x
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height(): return false
	return img.get_pixel(x, y).a > 0.5


static func overlap_px(a: Dictionary, b: Dictionary) -> int:
	var r: Rect2 = Rect2(a.rect).intersection(Rect2(b.rect))
	if r.size.x <= 0.0 or r.size.y <= 0.0: return 0
	var n := 0
	var y := r.position.y + 0.5
	while y < r.end.y:
		var x := r.position.x + 0.5
		while x < r.end.x:
			if _hit(a, Vector2(x, y)) and _hit(b, Vector2(x, y)): n += 1
			x += 1.0
		y += 1.0
	return n


static func same_structure(a: Dictionary, b: Dictionary) -> bool:
	var ca: String = a.cat
	var cb: String = b.cat
	if ca.begins_with("石垣") and cb.begins_with("石垣"): return true
	if ca == "围栏" and cb == "围栏": return true
	if not a.dressing and not b.dressing and ca in FOREST_KINDS and cb in FOREST_KINDS: return true
	return false


static func declutter(ctx: Dictionary, b) -> void:
	var items: Array = []
	for o in ctx.objects.get_children():
		if o.get_script() != null and o.get_script().resource_path.get_file() == "art_strip.gd" and o.texture != null: items.append(_strip_info(o))
		else:
			var it := _info(o)
			if not it.is_empty(): items.append(it)
	for o in ctx.bridges.get_children():
		var it := _info(o)
		if not it.is_empty():
			it.cat = "桥"
			items.append(it)
	var W: int = ctx.W
	var removed := 0
	var moved := 0
	# 先处理林子边的树和灌木（没有手摆标记的），再处理手摆的东西（按摆的顺序）
	var order: Array = items.filter(func(it): return not it.dressing and String(it.cat) in FOREST_KINDS)
	order.append_array(items.filter(func(it): return it.dressing))
	var gone := {}
	var shifts := []   # [原脚底, 新脚底或 null]，最后改地面影子
	for it in order:
		var clash := false
		for other in items:
			if other == it or gone.has(other.o) or same_structure(it, other): continue
			if not Rect2(it.rect).intersects(Rect2(other.rect)): continue
			if other.dressing and order.find(other) > order.find(it): continue   # 后摆的手摆件让前面的
			if overlap_px(it, other) > 6:
				clash = true
				break
		if not clash: continue
		var o: Sprite2D = it.o
		if it.dressing:
			var home := o.position
			var placed := false
			for r in range(1, 9):
				for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r), Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r)]:
					if absf(d.y) > 2.0: continue
					o.position = home + Vector2(d.x * 4.0, d.y * T)   # 上下按整格挪：脚底在格内的位置不变，挡路格和脚底格对得上（按 4 单位挪会把脚底挪到格边、挡路格错一行）
					var c := Vector2i(floori(o.position.x / T), floori((o.position.y - 1.0) / T))
					if c.x < 0 or c.y < 0 or c.x >= W or c.y >= int(ctx.H) or not str(ctx.names[c.y * W + c.x]) in ["草地", "捕虫草地（高草）", "沙滩", "土路"]: continue
					var ni := _info(o)
					var ok := true
					for other in items:
						if other == it or gone.has(other.o) or same_structure(ni, other): continue
						if Rect2(ni.rect).intersects(Rect2(other.rect)) and overlap_px(ni, other) > 6:
							ok = false
							break
					if ok:
						it.merge(ni, true)
						placed = true
						break
				if placed: break
			if placed:
				moved += 1
				shifts.append([home, o.position])
				continue
			o.position = home
		# 去掉：林子格、灌木格改成草地（之后挡路按草地算）
		var c := Vector2i(floori(o.position.x / T), floori((o.position.y - 1.0) / T))
		if not it.dressing and c.x >= 0 and c.y >= 0 and c.x < W and c.y < int(ctx.H) and str(ctx.names[c.y * W + c.x]) in ["林子（装饰，砍不动）", "灌木、石头"]:
			ctx.names[c.y * W + c.x] = "草地"
		gone[o] = true
		shifts.append([o.position, null])
		o.free()
		removed += 1
	# 影子跟着挪、跟着去掉（影子中心在脚底上方 1～2 单位）
	var keep := []
	for sh in ctx.shadows:
		var v: Vector4 = sh[0]
		var hit = null
		for m in shifts:
			if absf(v.x - m[0].x) < 0.6 and absf(v.y - m[0].y) < 2.6: hit = m
		if hit == null: keep.append(sh)
		elif hit[1] != null: keep.append([Vector4(hit[1].x, v.y + (hit[1].y - hit[0].y), v.z, v.w), sh[1]])
	ctx.shadows.clear()
	ctx.shadows.append_array(keep)
	b._counts["去重叠挪开"] = moved
	b._counts["去重叠去掉"] = removed


## 这件（刚补的林缘灌木、林子树）会不会压到林子以外的东西（build_map_art 的 _collide 补林子空格时问）
static func clashes(ctx: Dictionary, o: Sprite2D) -> bool:
	var it := _info(o)
	if it.is_empty(): return false
	for other in ctx.objects.get_children():
		if other == o: continue
		var ot: Dictionary
		if other.get_script() != null and other.get_script().resource_path.get_file() == "art_strip.gd" and other.texture != null: ot = _strip_info(other)
		else: ot = _info(other)
		if ot.is_empty() or same_structure(it, ot) or not Rect2(it.rect).intersects(Rect2(ot.rect)): continue
		if overlap_px(it, ot) > 6: return true
	return false

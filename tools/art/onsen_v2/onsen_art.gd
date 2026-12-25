extends RefCounted
## 云隐温泉摆美术（2026-11-12 重做，build_map_art.gd 在 cloud_onsen 上调）：设计说明 docs/gameplay/云隐温泉重做方案.md，
## 图在 assets/map_world/spring/onsen/（tools/art/onsen_v2/cut_onsen.py 切的）。
## - 地面另画一层（onsen_ground.gd）：硫磺沉积（地狱谷、汤畑底下）、钙华池边、四种颜色的源泉，边线按四角拼接；
## - 摆件：喷气孔、泥泉、汤畑木槽、木栈道（按格铺木板）和看台、竹篱、石灯笼、长椅、火山岩、池边岩、足汤；
## - 白汽（onsen_steam.gd，放“最前”）：每个喷气孔、泉池、木槽、泥泉一直冒；淡雾（onsen_fog.gd，放“贴地”）铺满整张图。
## 碰撞全按布局格子（这些格本来就挡路），摆件名字不进 _collide 的矮东西表，不另补挡路。
## 四种源泉池的格子地面记“温泉”（地图格式的温泉水，2026-11-15 登记成水面、站在岸上能钓温泉鱼），通用地面层照旧按泥路铺底。

const Ground := preload("res://tools/art/onsen_v2/onsen_ground.gd")
const Steam := preload("res://tools/art/onsen_v2/onsen_steam.gd")
const Fog := preload("res://tools/art/onsen_v2/onsen_fog.gd")
const Fill := preload("res://tools/art/map_grid/art_fill.gd")
const ON := "res://assets/map_world/spring/onsen/"
const T := 16.0
## 泉池：格子名 → [表面贴图, 流动]
const POOLS := {"源泉池·乳白": ["water_onsen_milky", Vector2(1.5, 0.6)], "源泉池·碧蓝": ["water_onsen_blue", Vector2(-1.2, 0.8)],
	"源泉池·翠绿": ["water_onsen_green", Vector2(1.0, -0.6)], "源泉池·赭红": ["water_onsen_ochre", Vector2(-0.8, -0.5)]}
const CRUST := ["硫磺、钙华沉积（烫）", "喷气孔", "冒泡泥泉", "汤畑木槽（引水降温）"]
## 看台：木栈道北头那块 5×2 的平台（布局 maps_batch3.py 的 g.rect("j", 58, 9, 5, 2)）
const LOOKOUT := Rect2i(58, 9, 5, 2)


static func _comps(ctx: Dictionary, name: String) -> Array:
	var W: int = ctx.W
	var names: PackedStringArray = ctx.names
	var seen := {}
	var out := []
	for i in names.size():
		if names[i] != name or seen.has(i): continue
		var comp := []
		var todo := [i]
		seen[i] = true
		while not todo.is_empty():
			var j: int = todo.pop_back()
			comp.append(Vector2i(j % W, j / W))
			for d in [1, -1, W, -W]:
				var k: int = j + d
				if k < 0 or k >= names.size() or seen.has(k) or names[k] != name: continue
				if absi(d) == 1 and k / W != j / W: continue
				seen[k] = true
				todo.append(k)
		out.append(comp)
	return out


static func _box(comp: Array) -> Rect2i:
	var r := Rect2i(comp[0], Vector2i.ONE)
	for c in comp: r = r.expand(c).merge(Rect2i(c, Vector2i.ONE))
	return r


static func build(ctx: Dictionary, b) -> void:
	if ctx.id != "cloud_onsen": return
	var W: int = ctx.W
	var H: int = ctx.H
	var names: PackedStringArray = ctx.names
	var objects: Node2D = ctx.objects
	var root: Node = objects.get_parent()
	for n in ["最前", "贴地", "桥码头"]:
		for c in root.get_node(n).get_children():
			if String(c.name).begins_with("美术_温泉"): c.free()
	if root.has_node("美术_温泉地面"): root.get_node("美术_温泉地面").free()
	var cells_of := func(list: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in names.size():
			if names[i] in list: out.append(Vector2(i % W, i / W))
		return out
	# 1) 地面层：沉积、钙华（池子底下也铺，池边一圈白）、四种泉池
	# 房子、门口、竹篱、石灯笼、长椅、足汤的格子数据是草地，底下补一层砂砾（不然露出一块块草）
	var layers := [{"name": "砂砾", "cells": cells_of.call(["公共建筑", "门", "门前格、出口格", "竹篱", "足汤", "设施、装饰（告示板、水井、长椅……）"]),
		"surf": b._t(ON + "ground_volcanic_gravel.png")}]
	# 砂砾地不是一整片灰（主管 2026-11-12）：靠近源泉、地狱谷的泛黄白（硫磺），往外渐变成灰；
	# 灰的地方夹着一块块湿润的深色岩面，离热的地方远的角落零星几块苔藓。按到最近的热格（泉池、沉积、钙华、喷气孔、泥泉、木槽）的距离和噪声分。
	var hot := CRUST + POOLS.keys() + ["钙华台阶、池边岩"]
	var dist := PackedInt32Array()
	dist.resize(W * H)
	dist.fill(999)
	var todo := []
	for i in names.size():
		if names[i] in hot:
			dist[i] = 0
			todo.append(i)
	var head := 0
	while head < todo.size():
		var i: int = todo[head]
		head += 1
		for d in [1, -1, W, -W]:
			var j: int = i + d
			if j < 0 or j >= W * H or (absi(d) == 1 and j / W != i / W) or dist[j] <= dist[i] + 1: continue
			dist[j] = dist[i] + 1
			todo.append(j)
	var noise := FastNoiseLite.new()
	noise.seed = 1112
	noise.frequency = 0.09
	var yellow := PackedVector2Array()
	var wet := PackedVector2Array()
	var moss := PackedVector2Array()
	for i in names.size():
		if names[i] != "火山砂砾地": continue
		var c := Vector2(i % W, i / W)
		var n := noise.get_noise_2d(c.x, c.y) * 0.5 + 0.5
		var n2 := noise.get_noise_2d(c.x * 1.7 + 300.0, c.y * 1.7) * 0.5 + 0.5
		if dist[i] <= 1 or (dist[i] <= 4 and n > 0.25 + dist[i] * 0.1): yellow.append(c)
		elif dist[i] >= 3 and n2 > 0.64: wet.append(c)
		elif dist[i] >= 7 and n < 0.26: moss.append(c)
	# 泛黄、湿岩、苔藓去掉孤零零的格（周围四格同类不到两格的），只留成片的
	for arr in [yellow, wet, moss]:
		var set_ := {}
		for c in arr: set_[Vector2i(c)] = true
		var keep := PackedVector2Array()
		for c in arr:
			var n4 := 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if set_.has(Vector2i(c) + d): n4 += 1
			if n4 >= 2: keep.append(c)
		arr.clear()
		arr.append_array(keep)
	layers.append({"name": "泛黄", "cells": yellow, "surf": b._t(ON + "ground_sulfur_crust.png"), "edge": b._t(ON + "onsen_crust_edge.png"), "wash": 0.3,
		"tint": Vector3(0.96, 0.93, 0.86)})
	layers.append({"name": "湿岩", "cells": wet, "surf": b._t(ON + "ground_volcanic_gravel.png"), "tint": Vector3(0.62, 0.6, 0.58)})
	# 苔藓不整块铺（铺出来像贴上去的绿方块），在离热地远的成片格上零星撒几丛矮草（贴地，不挡路）
	for c in moss:
		if (int(c.x) * 5 + int(c.y) * 3) % 3 != 0: continue
		var tuft: String = ["tuft_grass_a_h44", "tuft_clover_h44", "tuft_grass_b_h44"][(int(c.x) + int(c.y)) % 3]
		b._add(ctx.flat, b._t("res://assets/map_village_c/spring/" + tuft + ".png"), Vector2((c.x + 0.5) * T, (c.y + 0.9) * T), "温泉苔草", 0.0, Color(0.8, 0.88, 0.72))
	layers += [
		{"name": "沉积","cells": cells_of.call(CRUST), "surf": b._t(ON + "ground_sulfur_crust.png"), "edge": b._t(ON + "onsen_crust_edge.png")},
		{"name": "钙华", "cells": cells_of.call(["钙华台阶、池边岩"] + POOLS.keys()), "surf": b._t(ON + "ground_sulfur_crust.png"),
		 "edge": b._t(ON + "onsen_rim_edge.png"), "wash": 0.62}]
	for p in POOLS:
		layers.append({"name": p, "cells": cells_of.call([p]), "surf": b._t(ON + POOLS[p][0] + ".png"), "edge": b._t(ON + "onsen_rim_edge.png"),
			"flow": POOLS[p][1], "ripple": 1.6})
	var g := Node2D.new()
	g.set_script(Ground)
	g.name = "美术_温泉地面"
	g.size = Vector2i(W, H)
	g.layers = layers
	# 挂在地图根节点、“玩家地砖”层前面（2026-11-15，原来在“桥码头”里）：泉池 2026-11-15 起能钓鱼，钓鱼的落点涟漪、试探小涟漪画在
	# “玩家地砖”前面的水面层（ui/clear_farm/fishing_view.gd 的 surface），泉池画在它上面会把涟漪盖住。仍在地面之上、人之下，样子不变。
	root.add_child(g)
	root.move_child(g, root.get_node("玩家地砖").get_index())
	g.owner = root
	# 2) 木栈道：按格铺木板（同别的图的栈道），看台另摆
	var walk := Node2D.new()
	walk.set_script(Fill)
	walk.name = "美术_温泉栈道"
	walk.texture = b._t("res://assets/map_world/spring/deck_planks.png")
	walk.edge_dark = 0.45
	walk.edge_px = 1.5
	walk.lip = 3.0
	walk.cells = cells_of.call(["木栈道"])
	ctx.bridges.add_child(walk)
	walk.owner = root
	b._add(objects, b._t(ON + "lookout_deck.png"), Vector2((LOOKOUT.position.x + LOOKOUT.size.x / 2.0) * T, LOOKOUT.end.y * T), "温泉看台")
	var emit := PackedVector3Array()
	# 3) 喷气孔、泥泉
	for comp in _comps(ctx, "喷气孔"):
		var r := _box(comp)
		var cx := (r.position.x + r.end.x) / 2.0 * T
		b._add(objects, b._t(ON + ("vent_big.png" if comp.size() >= 3 else "vent_small.png")), Vector2(cx, r.end.y * T), "温泉喷气孔")
		emit.append(Vector3(cx, (r.position.y + 0.4) * T, 0))
	for comp in _comps(ctx, "冒泡泥泉"):
		var r := _box(comp)
		var cx := (r.position.x + r.end.x) / 2.0 * T
		b._add(objects, b._t(ON + ("mudpot_big.png" if comp.size() >= 4 else "mudpot_small.png")), Vector2(cx, r.end.y * T), "温泉泥泉")
		emit.append(Vector3(cx, (r.position.y + 0.6) * T, 3))
	# 4) 汤畑木槽：每道一列，北头进水口、中间直段、南头出水口
	for comp in _comps(ctx, "汤畑木槽（引水降温）"):
		var r := _box(comp)
		var cx := (r.position.x + 0.5) * T
		var y := r.position.y + 1
		while y < r.end.y:
			b._add(objects, b._t(ON + "yubatake_trough.png"), Vector2(cx, mini(y + 4, r.end.y - 1) * T), "温泉木槽")
			y += 3
		b._add(objects, b._t(ON + "yubatake_trough_top.png"), Vector2(cx, (r.position.y + 1) * T), "温泉木槽")
		b._add(objects, b._t(ON + "yubatake_trough_end.png"), Vector2(cx, r.end.y * T), "温泉木槽")
		for yy in range(r.position.y + 1, r.end.y, 3): emit.append(Vector3(cx, yy * T, 2))
	# 5) 泉池上的汽：池里隔几格一处
	for p in POOLS:
		for c in cells_of.call([p]):
			if (int(c.x) * 3 + int(c.y) * 5) % 7 == 0: emit.append(Vector3((c.x + 0.5) * T, (c.y + 0.6) * T, 1))
	# 6) 竹篱（南北向一道道）、石灯笼、长椅、足汤
	for comp in _comps(ctx, "竹篱"):
		var r := _box(comp)
		var cx := (r.position.x + r.end.x) / 2.0 * T
		var y := r.position.y + 3
		while y <= r.end.y:
			b._add(objects, b._t(ON + "bamboo_fence_v.png"), Vector2(cx, y * T), "温泉竹篱")
			y += 3
		b._add(objects, b._t(ON + "bamboo_fence_post.png"), Vector2(cx, (r.position.y + 1) * T), "温泉竹篱")
		b._add(objects, b._t(ON + "bamboo_fence_post.png"), Vector2(cx, r.end.y * T), "温泉竹篱")
	for comp in _comps(ctx, "设施、装饰（告示板、水井、长椅……）"):
		var r := _box(comp)
		var tex: String = "stone_lantern_onsen.png" if comp.size() == 1 else "onsen_bench.png"
		b._add(objects, b._t(ON + tex), Vector2((r.position.x + r.end.x) / 2.0 * T, r.end.y * T - 1.0), "温泉设施")
	for comp in _comps(ctx, "足汤"):
		var r := _box(comp)
		b._add(objects, b._t(ON + "footbath.png"), Vector2((r.position.x + r.end.x) / 2.0 * T, r.end.y * T), "温泉足汤")
		emit.append(Vector3((r.position.x + r.end.x) / 2.0 * T, (r.position.y + 0.8) * T, 1))
	# 7) 火山岩，池边一左一右两块池边岩
	var rocks := ["onsen_rock_l1", "onsen_rock_l2", "onsen_rock_m1", "onsen_rock_m2"]
	# 一组组的大岩石（主管 2026-11-12：像地狱谷那样成组、带硫磺黄）：每块岩石格隔一格摆一块，大的带黄结晶的在前排
	var group := ["lava_rock_big", "onsen_rock_l1", "lava_rock_mid", "onsen_rock_l2", "lava_rock_big", "onsen_rock_m2"]
	var gi := 0
	for comp in _comps(ctx, "礁石、岩石"):
		var r := _box(comp)
		var cells: Array = comp.duplicate()
		cells.sort_custom(func(a, c): return a.y < c.y or (a.y == c.y and a.x < c.x))
		for c in cells:
			if (c.x + c.y * 3) % 3 != 0 and c != cells[-1]: continue
			var front: bool = c.y == r.end.y - 1
			var tex: String = "lava_rock_big" if front and comp.size() >= 4 else group[gi % group.size()]
			gi += 1
			var jx := float((c.x * 7 + c.y * 13) % 5 - 2)
			b._add(objects, b._t(ON + tex + ".png"), Vector2((c.x + 0.5) * T + jx, (c.y + 1) * T), "温泉岩")
	# 砂砾地上零星的小石块（贴地，不挡路）
	for i in names.size():
		if names[i] != "火山砂砾地" or (i * 2654435761) % 1000 >= 45: continue
		var c := Vector2i(i % W, i / W)
		b._add(ctx.flat, b._t(ON + ("onsen_rock_s1.png" if i % 2 == 0 else "onsen_rock_s2.png")), Vector2((c.x + 0.3 + (i % 5) * 0.1) * T, (c.y + 0.9) * T), "温泉小石")
	var k := 0
	for comp in _comps(ctx, "钙华台阶、池边岩"):
		var r := _box(comp)
		if comp.size() < 6: continue
		for side in [r.position.x, r.end.x - 1]:
			var best := Vector2i(-1, -1)
			for c in comp:
				if c.x == side and (best.x < 0 or c.y > best.y): best = c
			if best.x >= 0:
				b._add(objects, b._t(ON + rocks[k % rocks.size()] + ".png"), Vector2((best.x + 0.5) * T, (best.y + 1) * T), "温泉池边岩")
				k += 1
	# 8) 白汽、淡雾
	var st := Node2D.new()
	st.set_script(Steam)
	st.name = "美术_温泉白汽"
	st.emitters = emit
	root.get_node("最前").add_child(st)
	st.owner = root
	var fog := Node2D.new()
	fog.set_script(Fog)
	fog.name = "美术_温泉淡雾"
	fog.area = Rect2(0, 0, W * T, H * T)
	ctx.flat.add_child(fog)
	fog.owner = root
	# 这些格都画好了（砂砾地由地面层的泥地纹理画）
	var done := ["火山砂砾地", "木栈道", "竹篱", "足汤", "礁石、岩石", "钙华台阶、池边岩", "设施、装饰（告示板、水井、长椅……）"] + CRUST + POOLS.keys()
	for i in names.size():
		if names[i] in done: ctx.cover[i] = 1

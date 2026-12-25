extends SceneTree
## 门口接路（2026-11-17 房子重新设计，主管：村务所、村长家门前直接是草地，没有路通到门口，房子像孤零零放在草地上）。
## 每扇门（布局里名字是“门”的格）从门下面那格出发，只走草地，广度优先找最近的路（土路、石板路、广场、石阶），
## 找到就把经过的草地铺成 2 格宽的小路，材质照接上的那条路（土路接土路、石板接石板）。门前两格内已经挨着路的跳过；超过 MAX_LEN 格找不到路的不铺。
## 地面层（地面/地面数据）和布局 JSON 的 rows 一起改（再跑 keep_layout_format.py 保持格式）；能耕格变了就不存。跑完要重建地图资料缓存。
## Godot_console --headless --path . -s res://tools/qa/walls_hitch/connect_door_paths.gd -- 地图1 地图2 ...
const Builder := preload("res://tools/art/map_format/demo/demo_builder.gd")
const Defs := preload("res://tools/art/map_format/map_defs.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
const MAX_LEN := 45
const MAIN_MIN := 30  # 连成 30 格以上的路才算主路；门前一小截断头路不算
const ROAD_NAMES := ["土路", "石板路、广场", "石阶"]


func _initialize() -> void:
	for id in OS.get_cmdline_user_args():
		_fix(id)
	quit()


func _fix(id: String) -> void:
	var lpath := "res://tools/art/map_grid/layouts/%s.json" % id
	if not FileAccess.file_exists(lpath):
		print(id, " 没有布局，跳过")
		return
	var lay: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(lpath))
	var rows: Array = lay.rows
	var codes: Dictionary = lay.codes
	var door := ""
	var grass := ""
	var roads := {}   # 编码 → 地面 id（dirt / stone）
	for k in codes:
		var c: Dictionary = codes[k]
		if c.name == "门": door = k
		if c.name == "草地": grass = k
		if c.name in ROAD_NAMES: roads[k] = c.get("ground", "dirt")
	if door == "" or grass == "" or roads.is_empty():
		print(id, " 布局里找不到门／草地／路编码，跳过")
		return
	var road_code := {}   # 地面 id → 布局编码（铺路时用）
	for k in roads:
		if not road_code.has(roads[k]): road_code[roads[k]] = k
	var m: Node = load(TileMaps.MAPS[id].scene).instantiate()
	var g: TileMapLayer = m.get_node("地面/地面数据")
	var till_before: PackedByteArray = m.till_grid()
	var H := rows.size()
	var W: int = rows[0].length()
	var at := func(p: Vector2i) -> String:
		return rows[p.y][p.x] if p.x >= 0 and p.y >= 0 and p.y < H and p.x < W else ""
	# 路的连通块：小块（门前断头路）可以穿过，但不算接上了
	var comp := {}
	var csize := {}
	var cid := 0
	for yy in H:
		for xx in W:
			var s0 := Vector2i(xx, yy)
			if comp.has(s0) or not roads.has(at.call(s0)): continue
			var st := [s0]
			comp[s0] = cid
			var cnt := 0
			while not st.is_empty():
				var a: Vector2i = st.pop_back()
				cnt += 1
				for d in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
					var b: Vector2i = a + d
					if not comp.has(b) and roads.has(at.call(b)):
						comp[b] = cid
						st.append(b)
			csize[cid] = cnt
			cid += 1
	var is_main := func(p: Vector2i) -> bool:
		return comp.has(p) and int(csize[comp[p]]) >= MAIN_MIN
	var made := 0
	var doors := 0
	for y in H:
		for x in W:
			if rows[y][x] != door: continue
			var start := Vector2i(x, y + 1)
			if at.call(start) == "": continue
			# 门前两格内已经有路：跳过
			var near := false
			for q in [start, start + Vector2i.DOWN, start + Vector2i.LEFT, start + Vector2i.RIGHT]:
				if is_main.call(q): near = true
			if near: continue
			# 只走草地（门前格“o”也算能走），找最近的路；方向先下、再左右、最后上，路形更像从门口往外走
			var prev := {start: start}
			var queue := [start]
			var found := Vector2i(-1, -1)
			var dist := {start: 0}
			while not queue.is_empty():
				var p: Vector2i = queue.pop_front()
				if int(dist[p]) > MAX_LEN: break
				for d in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
					var q: Vector2i = p + d
					if prev.has(q): continue
					var ch: String = at.call(q)
					if is_main.call(q):
						prev[q] = p
						found = q
						break
					if ch == grass or roads.has(ch):
						prev[q] = p
						dist[q] = int(dist[p]) + 1
						queue.append(q)
				if found.x >= 0: break
			if found.x < 0: continue
			doors += 1
			var ground: String = roads[at.call(found)]
			var paint_code: String = road_code.get(ground, road_code.values()[0])  # 只铺草地格，穿过的断头路不动
			var paint_at := Defs.atlas_coords(Defs.find(Defs.GROUND, ground))
			# 铺 2 格宽：泥路边缘是软过渡，1 格宽的路会被两边的草吃掉看不出来。竖着走的段往右加一格，横着走的段往下加一格
			var p: Vector2i = prev[found]
			var path := []
			while true:
				path.append(p)
				if p == start: break
				p = prev[p]
			for i in path.size():
				var c: Vector2i = path[i]
				var nxt: Vector2i = path[i - 1] if i > 0 else found
				var side := Vector2i.DOWN if nxt.y == c.y else Vector2i.RIGHT
				for q in [c, c + side]:
					if at.call(q) == grass:
						rows[q.y] = rows[q.y].substr(0, q.x) + paint_code + rows[q.y].substr(q.x + 1)
						g.set_cell(q, g.get_cell_source_id(q), paint_at)
						made += 1
	if m.till_grid() != till_before:
		push_error("%s 能耕格变了，不存" % id)
		m.free()
		return
	print(id, " 接路的门 ", doors, " 扇，铺 ", made, " 格")
	if made > 0:
		print(Builder.save(m, TileMaps.MAPS[id].scene))
		lay.rows = rows
		var f := FileAccess.open(lpath, FileAccess.WRITE)
		f.store_string(JSON.stringify(lay, " ", false) + "\n")
		f.close()
	m.free()

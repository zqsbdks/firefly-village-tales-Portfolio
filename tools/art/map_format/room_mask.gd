extends Node2D
## 室内按房间遮黑（2026-11-22 用户定，照星露谷：房间外一律纯黑，不露出相邻房间；规则见 docs/systems/地图格式.md“室内按房间遮黑”）。
## 读地图“房间”层：地板格按 4 邻接连成房间，一格宽的地板（左右都不是地板，或上下都不是地板）算门洞，不算房间。
## 每个房间能看见的格 = 它的地板 + 连着它的门洞 + 地板正上方连着的墙纸格，再往外扩一格（只扩进墙和空格，不扩进别的房间的地板）。
## 主角站在哪个房间就只露这个房间，其余（包括地图外）画纯黑；站在门洞上时保持上一个房间。没有“房间”层的图不建这个节点。

const TILE := 16.0
const FAR := 4000.0  # 地图外的黑边画多远（世界单位）

var size := Vector2i.ZERO
var room_of := {}         # 地板格 -> 房间号；门洞格不在里面
var visible_cells: Array = []  # 房间号 -> {格: true}
var rects: Array = []     # 房间号 -> Rect2（世界单位，能看见的格的外框）
var current := -1


## 按地图根节点的“房间”层建好房间表。没有房间层或一个房间都没有返回 false。
func setup(root: Node, map_size: Vector2i) -> bool:
	size = map_size
	if not root.has_node("房间"): return false
	var layer: TileMapLayer = root.get_node("房间")
	var kind := {}  # 格 -> "floor" / "wall"
	for c in layer.get_used_cells():
		var id: String = root.tile_id(layer, c)
		if id.begins_with("floor"): kind[c] = "floor"
		elif id.begins_with("wall"): kind[c] = "wall"
	var floor_at := func(c: Vector2i) -> bool: return kind.get(c, "") == "floor"
	var doors := {}
	for c in kind:
		if kind[c] != "floor": continue
		var narrow_x: bool = not floor_at.call(c + Vector2i.LEFT) and not floor_at.call(c + Vector2i.RIGHT)
		var narrow_y: bool = not floor_at.call(c + Vector2i.UP) and not floor_at.call(c + Vector2i.DOWN)
		if narrow_x or narrow_y: doors[c] = true
	var dirs := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for c in kind:
		if kind[c] != "floor" or doors.has(c) or room_of.has(c): continue
		var id := visible_cells.size()
		var cells := {}
		var stack := [c]
		room_of[c] = id
		while not stack.is_empty():
			var p: Vector2i = stack.pop_back()
			cells[p] = true
			for d in dirs:
				var q: Vector2i = p + d
				if floor_at.call(q) and not doors.has(q) and not room_of.has(q):
					room_of[q] = id
					stack.append(q)
		# 连着的门洞（门洞连门洞也算）
		var door_stack: Array = []
		for p in cells.keys():
			for d in dirs:
				if doors.has(p + d) and not cells.has(p + d):
					cells[p + d] = true
					door_stack.append(p + d)
		while not door_stack.is_empty():
			var p: Vector2i = door_stack.pop_back()
			for d in dirs:
				if doors.has(p + d) and not cells.has(p + d):
					cells[p + d] = true
					door_stack.append(p + d)
		# 地板正上方连着的墙纸
		for p in cells.keys():
			var up: Vector2i = p + Vector2i.UP
			while kind.get(up, "") == "wall" and not cells.has(up):
				cells[up] = true
				up += Vector2i.UP
		# 往外扩一格：只扩进墙和空格（细隔墙、墙边描线），不扩进别的房间的地板
		for p in cells.keys():
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var q: Vector2i = p + Vector2i(dx, dy)
					if not cells.has(q) and not floor_at.call(q): cells[q] = true
		var lo := Vector2i(1 << 20, 1 << 20)
		var hi := -lo
		for p in cells:
			lo = lo.min(p)
			hi = hi.max(p)
		visible_cells.append(cells)
		rects.append(Rect2(Vector2(lo) * TILE, Vector2(hi - lo + Vector2i.ONE) * TILE))
	return not visible_cells.is_empty()


## 世界坐标所在的房间号；门洞、墙上返回 -1。
func room_at(pos: Vector2) -> int:
	return room_of.get(Vector2i((pos / TILE).floor()), -1)


## 按主角位置换房间（门洞上不换）。房间变了返回 true。
func follow(pos: Vector2) -> bool:
	var r := room_at(pos)
	if r < 0 and current >= 0: return false
	if r < 0:  # 刚进图就站在门洞上：取最近的房间
		var best := INF
		for i in rects.size():
			var d: float = (rects[i] as Rect2).get_center().distance_squared_to(pos)
			if d < best:
				best = d
				r = i
	if r == current: return false
	current = r
	queue_redraw()
	return true


func current_rect() -> Rect2:
	return rects[current] if current >= 0 else Rect2()


func _draw() -> void:
	if current < 0: return
	var cells: Dictionary = visible_cells[current]
	var black := Color.BLACK
	var w := Vector2(size) * TILE
	# 地图外四周
	draw_rect(Rect2(-FAR, -FAR, w.x + FAR * 2.0, FAR), black)
	draw_rect(Rect2(-FAR, w.y, w.x + FAR * 2.0, FAR), black)
	draw_rect(Rect2(-FAR, 0, FAR, w.y), black)
	draw_rect(Rect2(w.x, 0, FAR, w.y), black)
	# 地图里：每行连着的看不见的格并成一段
	for y in size.y:
		var start := -1
		for x in size.x + 1:
			var hidden := x < size.x and not cells.has(Vector2i(x, y))
			if hidden and start < 0: start = x
			elif not hidden and start >= 0:
				draw_rect(Rect2(start * TILE, y * TILE, (x - start) * TILE, TILE), black)
				start = -1

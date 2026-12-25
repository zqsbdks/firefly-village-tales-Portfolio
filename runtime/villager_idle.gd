extends RefCounted
## 站着的村民不发呆（2026-11-16，用户走进杂货店：“他们不应该干点什么事吗？买东西也好、看货也好、聊天也好”）。
## 日程里在某个点站着做事的人，按规则表 config/villager_idle.json 在附近几格里走一两步、停下、转向；在店里看货架、偶尔去柜台结账；
## 店主在柜台后偶尔转身整理身后的货架。坐着、泡汤、睡觉、赶路、节日站位，和表里写的固定动作（钓鱼、打铁、做菜……）不动。
## 只由“这个人、哪天、在哪个点、到了以后过了多久”算出来（同一刻算几遍都一样，不记状态）：村民日程 villagers.gd 的 _locate 用它，
## 会话、对话距离、气泡、存读档看的都是同一个位置，不进存档。
##
## 算法：到点以后的时间按每人一个“一拍”的长度（停一会儿 + 走的时间）切开，第 k 拍在拍里随机的一刻从上一个停靠点走到这一拍的停靠点
## （不走的拍原地按机会转个方向）。停靠点是附近能走的格（店里是看货站、结账站），走的路线用村民寻路（绕开货架、柜台）。
const Routes = preload("villager_routes.gd")
const TileMaps = preload("tile_maps.gd")
const PATH := "res://config/villager_idle.json"
const TILE := 16.0
const DIRS := ["down", "up", "left", "right"]
const DEPTH := 12   ## 往前找上一个停靠点最多找几拍（找不到就当在原地）

static var _doc := {}
static var _near := {}   ## "图|x,y|半径|只左右" → 附近能去的停靠点（世界坐标）
static var _kinds := {}  ## "图|点|在做的事|原点" → kind_of 的结果（逐个比词太贵，村民每 0.25 秒刷新一次）
static var _setup := {}  ## "人|天|点|原点" → 这个人在这个点不变的那些：分类、拍长、错开量、停靠点、是不是客人
static var _setup_day := -1


static func rules() -> Dictionary:
	if _doc.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_doc = data if data is Dictionary else {"kinds": {"rows": []}}
	return _doc


## 规则表换了（测试里改表）就清掉记住的停靠点。
static func reload() -> void:
	_doc = {}
	_near.clear()
	_kinds.clear()
	_setup.clear()


static func _shop_of(area: String, base: Vector2) -> Dictionary:
	var s: Variant = rules().get("shops", {}).get(area)
	if not s is Dictionary: return {}
	var c := Vector2i((base / TILE).floor())
	var r: Array = s.rect
	if c.x < int(r[0]) or c.y < int(r[1]) or c.x > int(r[2]) or c.y > int(r[3]): return {}
	return s


## 这个人在这个点按哪一类走动（规则表 kinds 的一行，带 shop 时多一项 _shop：那家店的表）；不动返回 {}。
static func kind_of(area: String, base: Vector2, place_id: String, act: String) -> Dictionary:
	var key := "%s|%s|%s|%d,%d" % [area, place_id, act, int(base.x), int(base.y)]
	if not _kinds.has(key): _kinds[key] = _find_kind(area, base, place_id, act)
	return _kinds[key]


static func _find_kind(area: String, base: Vector2, place_id: String, act: String) -> Dictionary:
	var t := rules()
	var spot := place_id.get_slice("/", 1)
	var skip: Dictionary = t.get("skip", {})
	for w in skip.get("words", []):
		if act.contains(str(w)): return {}
	for p in skip.get("places", []):
		if spot.begins_with(str(p)): return {}
	var rows: Array = t.get("kinds", {}).get("rows", [])
	for row in rows:
		for p in row.get("places", []):
			if spot.begins_with(str(p)): return row
		if bool(row.get("shop", false)):
			var shop := _shop_of(area, base)
			if not shop.is_empty():
				var r: Dictionary = row.duplicate()
				r["_shop"] = shop
				return r
		for w in row.get("words", []):
			if act.contains(str(w)): return row
	return rows[-1] if not rows.is_empty() and not rows[-1].has("words") and not rows[-1].has("places") else {}


## 0～1 的随机数，只由这几样决定。
static func _rand(seed: int, k: int, salt: int) -> float:
	return float(hash([seed, k, salt]) & 0xFFFFFF) / float(0xFFFFFF)


static func _between(range_: Variant, r: float) -> float:
	if range_ is Array and range_.size() == 2: return lerpf(float(range_[0]), float(range_[1]), r)
	return float(range_)


static func _pick_face(faces: Variant, r: float) -> String:
	if not faces is Dictionary or faces.is_empty(): return DIRS[int(r * 4.0) % 4]
	var total := 0.0
	for k in faces: total += float(faces[k])
	var x := r * total
	for k in faces:
		x -= float(faces[k])
		if x <= 0.0: return str(k)
	return str(faces.keys()[-1])


## 原地附近能去的停靠点：radius 格以内能走、不在门口、走过去不绕远的格（格心）。pace 只要同一行的。
static func _spots(area: String, base: Vector2, radius: int, pace: bool) -> Array:
	var key := "%s|%d,%d|%d|%s" % [area, int(base.x), int(base.y), radius, pace]
	if _near.has(key): return _near[key]
	var out: Array = []
	if TileMaps.has(area) and radius > 0:
		var avoid := {}
		for e in TileMaps.facts(area).get("exits", []):
			for c in e.cells:
				for d in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]: avoid[Vector2i(c) + d] = true
		var home := Vector2i((base / TILE).floor())
		for dy in range(-radius, radius + 1):
			if pace and dy != 0: continue
			for dx in range(-radius, radius + 1):
				if dx == 0 and dy == 0: continue
				var c := home + Vector2i(dx, dy)
				var at := (Vector2(c) + Vector2(0.5, 0.5)) * TILE
				if avoid.has(c) or not TileMaps.walkable(area, at): continue   # 只有村民能站的格（池里）不去
				var r: Dictionary = Routes.route(area, base, area, at)
				if not r.ok or float(r.length) > float(radius) * 1.5 + 1.0: continue   # 隔着墙、柜台要绕一大圈的不去
				out.append(at)
	_near[key] = out
	return out


## 第 k 拍走不走、走到哪：{move, to, face}（不走时 to 为空、face 是原地转的方向或空）。
static func _beat(row: Dictionary, seed: int, k: int, base: Vector2, spots: Array, buyer: bool) -> Dictionary:
	if _rand(seed, k, 1) < float(row.get("move", 0.5)):
		var shop: Dictionary = row.get("_shop", {})
		if not shop.is_empty():
			var c: Array = shop.counter
			if buyer and _rand(seed, k, 2) < float(row.get("counter", 0.0)):
				return {"move": true, "to": (Vector2(c[0], c[1]) + Vector2(0.5, 0.5)) * TILE, "face": str(c[2]), "counter": true}
			var b: Array = shop.browse
			if not b.is_empty():
				var s: Array = b[int(_rand(seed, k, 3) * b.size()) % b.size()]
				return {"move": true, "to": (Vector2(s[0], s[1]) + Vector2(0.5, 0.5)) * TILE, "face": str(s[2]), "shelf": true}
		elif not spots.is_empty():
			# 停靠点里加上原地：走一阵会回到原来的点
			var n := spots.size() + 1
			var i := int(_rand(seed, k, 3) * n) % n
			return {"move": true, "to": base if i == spots.size() else spots[i], "face": ""}
	if _rand(seed, k, 4) < float(row.get("turn", 0.0)):
		return {"move": false, "face": _pick_face(row.get("faces"), _rand(seed, k, 5))}
	return {"move": false, "face": ""}


## 这个人在这个点不变的那些（记住，见 _setup）。
static func _make_setup(id: String, day: int, area: String, base: Vector2, place_id: String, act: String) -> Dictionary:
	var row := kind_of(area, base, place_id, act)
	if row.is_empty(): return {"ok": false}
	var seed := hash([id, day, place_id])
	var pause := _between(row.get("pause", [5, 10]), _rand(seed, 0, 6))
	var beat := pause + float(row.get("travel", 2.0))   # 一拍 = 停一会儿 + 留给走路的时间
	var shift := _rand(seed, 0, 7) * beat   # 一起到的人别同时迈步
	var buyer := false
	for w in row.get("counter_words", []):
		if act.contains(str(w)): buyer = true
	return {"ok": true, "row": row, "seed": seed, "pause": pause, "beat": beat, "shift": shift, "first": int(floor(shift / beat)), "buyer": buyer,
		"spots": [] if row.has("_shop") else _spots(area, base, int(row.get("radius", 1)), bool(row.get("pace", false)))}


## 一个人这一刻在原地附近的哪儿：{pos, face（停下时朝哪，空字符串是照走路最后的方向）, moving（正在走那一两步）, kind, at（"counter" 在结账、"shelf" 在看货、"turn" 原地转身）}；
## 不动返回 {}。since 是到这个点以后过了几游戏分钟（走到之前、刚到时都在原点）。
static func drift(id: String, day: int, area: String, base: Vector2, place_id: String, act: String, since: float) -> Dictionary:
	if since < 0.0 or area == "": return {}
	if day != _setup_day:
		_setup.clear()
		_setup_day = day
	var skey := "%s|%d|%s|%d,%d" % [id, day, place_id, int(base.x), int(base.y)]
	var st: Dictionary = _setup.get(skey, {})
	if st.is_empty():
		st = _make_setup(id, day, area, base, place_id, act)
		_setup[skey] = st
	if not st.ok: return {}
	var row: Dictionary = st.row
	var seed: int = st.seed
	var pause: float = st.pause
	var beat: float = st.beat
	var t := since + float(st.shift)
	var k := int(floor(t / beat))
	var first: int = st.first
	var into := t - float(k) * beat
	var spots: Array = st.spots
	var buyer: bool = st.buyer
	# 这一拍的安排（上一个停靠点、这一拍走不走、去哪、哪一刻动、路线）记在 st 里，拍数没变就不重算（村民每 0.25 秒刷新一次）
	if int(st.get("k", -999999)) != k: _plan_beat(st, k, area, base)
	var free := bool(row.get("face_free", false))
	var rest := str(row.get("rest_face", ""))   # 有平常朝向的（店主朝着柜台前的客人）：转身只转一小会儿，过后转回来
	var out := {"pos": st.prev, "face": "" if free else str(st.prev_face), "moving": false, "kind": str(row.id), "at": st.prev_at}
	var now: Dictionary = st.now
	var start: float = st.start
	if k == first or into < start: return out
	if not bool(now.move):
		if str(now.face) != "" and not free:
			if rest != "" and into - start > float(st.turn_for): return out
			out.face = str(now.face)
			out.at = "turn"
		return out
	var r: Dictionary = st.route
	if r.is_empty():   # 原地或走不过去
		if not free and Vector2(now.to).distance_to(st.prev) < 0.5: out.face = str(now.face)
		return out
	# 绕路长的（2026-11-22：看海坡长椅改成挡路后，两落点之间要绕开长椅）这一拍里走不完，下一拍就从终点算起、一下闪过去；
	# 走不完的这一步加快到刚好在这一拍结束前走到
	var budget := maxf(0.01, float(st.beat) - start)
	var walked := (into - start) * maxf(float(row.get("speed", 1.0)), float(r.length) / budget)
	if walked < float(r.length):
		out.pos = Routes.along(r, walked).position
		out.moving = true
		out.face = ""
		out.at = ""
		return out
	out.pos = now.to
	out.face = "" if free else str(now.face)
	out.at = "counter" if now.get("counter", false) else ("shelf" if now.get("shelf", false) else "")
	return out


## 算第 k 拍的安排，记进 st：prev（上一个停靠点：往前找最近一次走动的拍，刚到的那一拍以前都算在原点）、prev_face、prev_at、
## now（这一拍走不走、去哪）、start（这一拍里哪一刻动）、route（路线，原地或走不过去是空的）、turn_for（店主转身多久）。
static func _plan_beat(st: Dictionary, k: int, area: String, base: Vector2) -> void:
	var row: Dictionary = st.row
	var seed: int = st.seed
	var first: int = st.first
	var prev := base
	var prev_face := ""
	var prev_at := ""
	var j := k - 1
	while j > first and j > k - DEPTH:   # 刚到的那一拍（first）在原点不动，不能算走过（2026-11-22：算进去会从到达点瞬移到那一拍的目标格）
		var b := _beat(row, seed, j, base, st.spots, st.buyer)
		if prev_face == "" and str(b.face) != "": prev_face = str(b.face)
		if bool(b.move):
			prev = b.to
			prev_at = "counter" if b.get("counter", false) else ("shelf" if b.get("shelf", false) else "")
			break
		j -= 1
	if k == first: prev_face = ""
	var rest := str(row.get("rest_face", ""))
	if rest != "": prev_face = rest
	var now := _beat(row, seed, k, base, st.spots, st.buyer)
	var route := {}
	if bool(now.move) and Vector2(now.to).distance_to(prev) >= 0.5:
		var r: Dictionary = Routes.route(area, prev, area, now.to)
		if r.ok: route = r
	st.k = k
	st.prev = prev
	st.prev_face = prev_face
	st.prev_at = prev_at
	st.now = now
	st.start = _rand(seed, k, 8) * float(st.pause) * 0.6
	st.route = route
	st.turn_for = _between(row.get("turn_for", [1.5, 3]), _rand(seed, k, 9))

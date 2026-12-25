extends SceneTree
## 钓鱼玩法深化第一版录像（2026-11-15，docs/gameplay/钓鱼玩法深化方案.md 第八节）：5 种招牌动作、破绽猛收、水草缠线、雨天、傍晚、夜里、
## 钓起庆祝、破纪录都录到。分三段（-- a、-- b、-- c 各录一个文件），每段两竿：
##   a：跃出甩钩（白天晴）、钻窝缠进水草再解开（雨天）
##   b：长跑（傍晚）、打转（夏夜萤火虫）
##   c：装死（破纪录演出）、第一次钓到（没钓到过的鱼影，钓起时庆祝）
## 挑鱼：每竿先在同一帧里“抛竿、不是要的那一招就收竿”换几次（不出画面），挑到了再照正常玩法切竿、按用工具键抛竿。
## 天气、时间、季节、认不认得、鱼谱纪录只改全屏画面的输入（set_scene_light、set_catch_info、known），不碰存档和结算——录像看效果用。
## 拉法照会玩的人：预兆一出来（跃出、长跑、打转）就松手，破绽来了先松一下再两键一起按；钻窝那竿故意不拦，让它钻进水草，再往反方向拉解开。
## 录像：Godot_console --path . --resolution 1280x720 --write-movie <输出.avi> --fixed-fps 30 --script res://tools/art/fishing/record_fishing_v1.gd -- a
## 原片放 .test_runs/，转成 MP4 放 reports/。只录不改玩法。阶段、破绽、缠住、钓起都打印帧号，方便抽帧。

const World = preload("res://runtime/clear_world.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
const FarmFishing = preload("res://runtime/game_fishing.gd")
## 每竿：[要的招牌动作, 天气, 几点（分钟）, 季节, 认得（画真鱼）, 破纪录, 钻窝时不拦, 只在室外钓点挑（地下河有岩顶，不跟天气时间变）]
const PARTS := {
	"a": [["leap", "sun", 600, "spring", true, false, false, false], ["burrow", "rain", 640, "spring", true, false, true, true]],
	"b": [["run", "sun", 1070, "summer", true, false, false, true], ["leap", "sun", 1290, "summer", true, false, false, true]],
	"c": [["spin", "sun", 720, "spring", true, false, false, false], ["feint", "sun", 700, "spring", true, true, false, false], ["", "sun", 760, "spring", false, false, false, true]],
	# d：专用声音（2026-11-15，方案 9.9）——5 招各一竿，预兆、破绽“叮”都响一遍，钻窝那竿不拦、缠进水草听沙沙越缠越响
	# 2026-11-15 新图那次（第 9 列：全屏画面换成哪处水，只换画面——背景、水草那一套、水花染色）：雪天海边、湖、雨天河、海、溪，五套水草和雪都录到
	"d": [["leap", "snow", 600, "winter", true, false, false, true, "sea"], ["burrow", "sun", 640, "spring", true, false, true, true, "lake"], ["run", "rain", 660, "spring", true, false, false, true, "river"],
		["spin", "sun", 720, "spring", true, false, false, false, "sea"], ["feint", "sun", 700, "spring", true, false, false, false, "stream"]],
	# 2026-11-15 加 e 段：没钓到过的鱼影也要有招牌动作的身姿（摆尾、跃出拉直）
	"e": [["leap", "sun", 600, "spring", false, false, false, false]],
}
const AREAS := ["shop_street", "cicada_forest", "underground_stream"]
const ZOOM := 2.0

var farm
var plan: Array = []
var spots: Array = []     ## [地图, 站的位置, 面朝]
var step := -1
var phase := ""
var wait := 0
var frames := 0
var bite_frames := 0
var resting := false
var burst := 0
var tried_window := -1
var seen := {}
var showing := false


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	var part := "a"
	for a in OS.get_cmdline_user_args():
		if PARTS.has(a): part = a
	plan = PARTS[part]
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://record_fishing_v1/"
	root.add_child(farm)
	await process_frame
	print("RECORD 开新档 ", farm.start_new_game().get("ok", false), " 第 ", part, " 段")
	farm._close_modal()
	_empty_bag()
	farm._set_zoom(ZOOM)
	for area in AREAS: _find_spots(area)
	print("RECORD 钓点 ", spots.map(func(s): return s[0]))
	process_frame.connect(_tick)
	_next()


func _find_spots(area: String) -> void:
	_go(area, farm.player.position)
	var f: Dictionary = TileMaps.facts(area)
	var size: Vector2i = f.size
	var best := []
	for y in size.y:
		for x in size.x:
			if f.blocked[y * size.x + x] == 1: continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			farm.player.position = pos
			for d in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				if farm._cast_spot(d) == Vector2.INF or World.fishing_site_near(area, pos, d) == "" or World.water_kind_at(area, pos + d * 14.0) == "": continue
				var mid := Vector2(size) * 8.0
				if best.is_empty() or pos.distance_to(mid) < best[1].distance_to(mid): best = [area, pos, d]
	if not best.is_empty(): spots.append(best)


func _go(area: String, pos: Vector2) -> void:
	if farm.session.current_area() != area:
		farm.session._area = area
		farm.session.player_position = pos
		farm._arrive({"ok": true, "area": area, "position": pos})
	farm.player.position = pos
	farm.session.set_player_position(pos)
	farm._update_camera()


## 只留工具、鱼饵和一根竹竿；体力补满（挑鱼时抛好多竿）。只是录像用，不进存档。
func _empty_bag() -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.slots = doc.state.slots.filter(func(slot): return slot != null and (str(slot.id) in ["hoe", "watering_can", "axe", "pickaxe", "rod", "net", "bait"]))
	if doc.state.slots.filter(func(slot): return str(slot.id) == "rod").is_empty(): doc.state.slots.append({"id": "rod", "quantity": 1, "quality": 0})
	for key in ["stamina", "energy"]:
		if doc.state.has(key) and (doc.state[key] is float or doc.state[key] is int): doc.state[key] = maxf(float(doc.state[key]), 200.0)
	var candidate = s._ledger()
	candidate.load_json(JSON.stringify(doc))
	s.ledger = candidate
	farm._sync_view()


func _hold_rod() -> void:
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	for i in slots.size():
		if slots[i] == null or not farm._is_rod(str(slots[i].id)): continue
		if i / 12 == farm.hotbar_row: farm._select_slot(i % 12)
		else:
			farm._hold_item(str(slots[i].id))
			farm._sync_held(true)
		return


## 同一帧里抛竿、看上钩的是哪一招、不是就收竿，换着钓点试，挑到为止（不出画面）。返回挑到的钓点下标，-1 没挑到。
func _pick(want: String, outdoor: bool) -> int:
	if want == "": return 0
	for tries in 60:
		for i in spots.size():
			if outdoor and spots[i][0] == "underground_stream": continue
			_go(spots[i][0], spots[i][1])
			farm.player.facing = spots[i][2]
			_hold_rod()
			farm.mouse_target = false
			if not farm.cast_rod().get("ok", false):
				_empty_bag()
				continue
			var sp := str(farm.session.fishing_encounter_view().get("species", ""))
			if FarmFishing.signature_of(sp) == want: return i  # 挑中就用这一竿（浮漂这才飞出去，后面的帧照常录到）
			farm._abandon_fishing()
	return -1


func _next() -> void:
	step += 1
	_keys(false, false)
	if step >= plan.size():
		print("RECORD 录完，帧数 ", frames)
		quit()
		return
	_empty_bag()
	resting = false
	burst = 0
	tried_window = -1
	phase = "pick"
	wait = 2


func _keys(left: bool, right: bool) -> void:
	if left: farm.held_keys[KEY_A] = true
	else: farm.held_keys.erase(KEY_A)
	if right: farm.held_keys[KEY_D] = true
	else: farm.held_keys.erase(KEY_D)


func _t() -> String:
	return "帧 %d（%.1f 秒）" % [frames, frames / 30.0]


func _tick() -> void:
	frames += 1
	farm.focused = true
	if frames > 30 * 400:
		print("RECORD 超时")
		quit()
		return
	if not farm._catch_wait.is_empty() and not showing:
		showing = true
		print("RECORD 第 ", step + 1, " 竿钓起那一段开演 ", _t(), " 多演 ", "%.1f" % farm.fishing_canvas.catch_show_extra(), " 秒")
	elif farm._catch_wait.is_empty() and showing:
		showing = false
		print("RECORD 第 ", step + 1, " 竿回地图 ", _t())
	if wait > 0:
		wait -= 1
		return
	var row: Array = plan[step]
	match phase:
		"pick":
			var at := _pick(str(row[0]), bool(row[7]))
			if at < 0:
				print("RECORD 第 ", step + 1, " 竿没挑到 ", row[0])
				_next()
				return
			seen["spot"] = at
			if str(row[0]) == "":
				# 不挑招（第一次钓到那竿）：照正常玩法切竿、按用工具键抛
				_go(spots[at][0], spots[at][1])
				farm.player.facing = spots[at][2]
				phase = "stand"
				wait = 20
				return
			phase = "cast_done"
		"stand":
			_hold_rod()
			phase = "cast"
			wait = 16
		"cast", "cast_done":
			if phase == "cast":
				farm.player.facing = spots[int(seen.spot)][2]
				farm.mouse_target = false
				farm._use_pressed()
			if farm.fishing_id.is_empty():
				_next()
				return
			var sp := str(farm.session.fishing_encounter_view().get("species", ""))
			var sig := FarmFishing.signature_of(sp)
			var info: Dictionary = FarmFishing.ecology().species.get(sp, {})
			print("RECORD 第 ", step + 1, " 竿 抛竿 ", info.get("original_name", sp), " ", int(info.get("difficulty_stars", 1)), " 星 招牌动作 ", sig, " 在 ", spots[int(seen.spot)][0], " ", _t())
			phase = "wait_bite"
			bite_frames = 0
		"wait_bite":
			if farm.session.fishing_session == null or farm.fishing_id.is_empty():
				phase = "result"
				wait = 40
				return
			# 录像省时间：还没试探时引擎多走 0.2 秒一帧（试探、咬钩照常速）
			if str(farm.session.fishing_session.snapshot().get("state", "")) == "WAIT": farm.session.fishing_session.advance(0.2)
			if str(farm.session.fishing_session.snapshot().get("state", "")) == "BITE":
				bite_frames += 1
				if bite_frames == 9:
					farm._pull_hook()
					_dress(row)
					print("RECORD 第 ", step + 1, " 竿拉竿 ", _t())
					phase = "fight"
		"fight":
			if farm.session.fishing_session == null or not is_instance_valid(farm.fishing_canvas):
				_keys(false, false)
				phase = "result"
				wait = 110
				return
			_hands(farm.session.fishing_session.snapshot(), bool(row[6]))
		"result":
			print("RECORD 第 ", step + 1, " 竿结束：", farm.message_text() if farm.has_method("message_text") else "")
			_next()


## 拉进全屏后改画面的输入：天气、时间、季节、认不认得、纪录（只给画面看）。
func _dress(row: Array) -> void:
	var c = farm.fishing_canvas
	if not is_instance_valid(c): return
	c.season = str(row[3])
	if row.size() > 8 and str(row[8]) != "":
		c.fishing_scene = str(row[8])
		c._weeds_ready = false  # 水草按新的那处水重排
	c.set_scene_light(str(row[1]), int(row[2]), farm.session.current_area() == "underground_stream" and not (row.size() > 8 and str(row[8]) != ""))
	c.known = bool(row[4])
	var enc: Dictionary = farm.session.fishing_encounter_view()
	var size := int(enc.get("size_cm", 0))
	c.set_catch_info(int(enc.get("stars", 0)), size, maxi(1, size - 3) if bool(row[5]) else (size + 50 if bool(row[4]) else 0))


## 会玩的人的拉法（照试玩器 tools/qa/year_bot/fish_hands.gd，钻窝那竿故意不拦）。
func _hands(fs: Dictionary, let_burrow: bool) -> void:
	var sg: Dictionary = fs.get("signature", {})
	var pr: Dictionary = fs.get("precision", {})
	var t := float(fs.get("tension", 0.0))
	var now := "opening" if bool(sg.get("opening", false)) else ("omen" if bool(sg.get("omen", false)) else str(sg.get("action", "")))
	if now != str(seen.get("now", "")):
		seen["now"] = now
		if now != "": print("RECORD 第 ", step + 1, " 竿 ", sg.get("kind", ""), " ", now, " ", _t())
	var ev: Dictionary = sg.get("event", {})
	if int(ev.get("id", 0)) != int(seen.get("ev", 0)):
		seen["ev"] = int(ev.get("id", 0))
		if str(ev.get("kind", "")) in ["snag", "unsnag"]: print("RECORD 第 ", step + 1, " 竿 ", ev.kind, " ", _t())
	var feel = farm.get("fishing_feel")
	if feel != null and int(sg.get("snag", 0)) != 0 and frames % 15 == 0: print("RECORD 第 ", step + 1, " 竿 水草沙沙 音量 %.2f 缠了 %.2f " % [float(feel.weed_level), float(sg.get("snag_wear", 0.0))], _t())
	var pev: Dictionary = pr.get("event", {})
	if int(pev.get("id", 0)) != int(seen.get("pev", 0)):
		seen["pev"] = int(pev.get("id", 0))
		print("RECORD 第 ", step + 1, " 竿 双键收线 ", pev.get("kind", ""), " 破绽" if pev.get("opening", false) else "", " ", _t())
	# 破绽：等 0.15 秒（看得到鱼身一闪、“现在”图标），先松一下再两键一起按 3 帧
	if burst > 0:
		burst -= 1
		var both := burst <= 3
		_keys(both, both)
		return
	if bool(pr.get("window_open", false)) and not bool(pr.get("window_used", false)) and int(pr.get("window_id", -1)) != tried_window and (now == "opening" or float(pr.get("window_remaining", 0.0)) < 0.45):
		tried_window = int(pr.get("window_id", -1))
		burst = 8
		_keys(false, false)
		return
	var snag := int(sg.get("snag", 0))
	if snag == 0 and (now in ["leap", "run", "spin"] or (now == "omen" and str(sg.get("kind", "")) in ["leap", "run", "spin"])):
		_keys(false, false)  # 预兆一出来就松手、等它做完
		return
	if snag == 0 and let_burrow and str(sg.get("kind", "")) == "burrow" and now in ["omen", "burrow"]:
		_keys(false, false)  # 钻窝那竿不拦，让它钻进水草
		return
	if snag != 0 and let_burrow and float(sg.get("snag_wear", 0.0)) < 0.6:
		_keys(false, false)  # 缠住先不拉，等缠到六成（约 1.8 秒，水草沙沙越来越响）再往回拉解开
		return
	if t >= 0.82: resting = true
	elif t < 0.55: resting = false
	var d := int(fs.get("swim_direction", 0))
	var pull := not resting or snag != 0 and t < 0.9
	_keys(pull and d >= 0, pull and d < 0)

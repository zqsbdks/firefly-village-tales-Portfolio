extends "res://tools/art/fishing/record_fishing_v1.gd"
## 2026-11-15 用户看完整版录像后的反馈录像（docs/gameplay/钓鱼玩法深化方案.md 第十一节），沿用 record_fishing_v1.gd 的挑鱼、抛竿、拉竿、画面打扮。
##   f：夏夜萤火虫（少而精）＋钻窝的鱼缠进水草——第一竿磨到七成多才拉开（看碎屑、毛刺、吱吱、发红、张力条闪、进度往回退），
##      第二竿一直不拉，磨断线（“啪”、线弹回、鱼拖着断线游走、断线图标）。
##   g：“普通玩家”拉法（tools/qa/year_bot/fish_hands.gd 的 casual_keys：反应晚 0.3～0.4 秒、一成拉反、三成破绽没抓），
##      开局（技能 0、竹竿、没钓具）钓三星、四星、较易传说鱼（汤主，难度 95）、最难传说鱼（惊蛰鲤，难度 110）各几竿。
## 传说鱼在录像的钓点、时间不一定上钩：那几竿把这次进程里的鱼表缓存（game_fishing.gd 的 _source、_diffs、_sigs）临时改成
## “每种鱼都是这条传说鱼的星级、性格、难度、招牌动作”，上钩的鱼按传说鱼的数值拉（抛竿记录和结算前后一致，核对得过），
## 全屏画面画传说鱼（setup_fish 只改画面）；这一行录完就改回来。只录像用，不进存档。
## 录像：Godot_console --path . --resolution 1280x720 --write-movie <输出.avi> --fixed-fps 30 --script res://tools/art/fishing/record_fishing_feedback.gd -- f

const Hands = preload("res://tools/qa/year_bot/fish_hands.gd")
## 每竿：[要的鱼, 天气, 几点, 季节, 认得, 破纪录, 钻窝时不拦, 只在室外, 画面换成哪处水, 拉法]
## 要的鱼：招牌动作名（照 v1）、"s3"/"s4" 几星鱼、"L:<编号>" 按这条传说鱼的数值。拉法：{"unsnag_at": 缠住磨到几成才拉开（2 = 不拉）} 或 {"casual": true}。
const PARTS2 := {
	"f": [["burrow", "sun", 1290, "summer", true, false, true, true, "stream", {"unsnag_at": 0.72}],
		["burrow", "sun", 1295, "summer", true, false, true, true, "stream", {"unsnag_at": 2.0}]],
	"g": [["s3", "sun", 600, "spring", true, false, false, true, "", {"casual": true}], ["s3", "sun", 600, "spring", true, false, false, true, "", {"casual": true}],
		["s4", "sun", 600, "spring", true, false, false, true, "", {"casual": true}], ["s4", "sun", 600, "spring", true, false, false, true, "", {"casual": true}],
		["s4", "sun", 600, "spring", true, false, false, true, "", {"casual": true}],
		["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}], ["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}],
		["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}],
		["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}], ["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}]],
	# 传说鱼那几竿要各自开新档录（钓过别的鱼后再改鱼表，存档里的钓鱼记录核对不过 invalid_fishing_state），g2、g3 录完和 g 前五竿接起来
	"g2": [["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}], ["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}],
		["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}], ["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}],
		["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}]],
	"g3": [["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}], ["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}]],
	# bite 8（2026-11-15 预兆至少 0.6 秒、难度从猛拽和每竿劲头来，方案第十二节）：h 开局三星两竿、四星三竿；h2 较易传说鱼汤主四竿（各自开新档）
	"h": [["s3", "sun", 600, "spring", true, false, false, true, "", {"casual": true}], ["s3", "sun", 600, "spring", true, false, false, true, "", {"casual": true}],
		["s4", "sun", 600, "spring", true, false, false, true, "", {"casual": true}], ["s4", "sun", 600, "spring", true, false, false, true, "", {"casual": true}],
		["s4", "sun", 600, "spring", true, false, false, true, "", {"casual": true}]],
	"h2": [["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}], ["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}],
		["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}], ["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"casual": true}]],
	# bite 9（2026-11-15 手上功夫值钱、开场别冤死，方案第十三节）：熟练玩家拉法。k 开局四星四竿；k2 较易传说鱼汤主三竿；k3 最难传说鱼惊蛰鲤两竿（各自开新档）
	"k": [["s4", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}], ["s4", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}],
		["s4", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}], ["s4", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}]],
	"k2": [["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}], ["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}],
		["L:fish_56_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}]],
	"k3": [["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}], ["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}]],
	# bite 10（2026-11-16 传说鱼第一招放轻，方案 13.8）：熟练玩家钓最难传说鱼惊蛰鲤四竿
	"m2": [["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}], ["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}],
		["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}], ["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}]],
	"m": [["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}], ["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}],
		["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}], ["L:fish_59_1", "sun", 600, "spring", true, false, false, true, "", {"sharp": true}]],
}

var _hand_state := {}
var _hand_rng := RandomNumberGenerator.new()
var _saved := {}
var _results: Array = []
var _last_result := {}
var _part := "f"
var _clock_set := -1.0


func _start() -> void:
	for a in OS.get_cmdline_user_args():
		if PARTS2.has(a): _part = a
	plan = PARTS2[_part]
	_hand_rng.seed = hash("casual|" + _part)
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://record_fishing_feedback/"
	root.add_child(farm)
	await process_frame
	print("RECORD 开新档 ", farm.start_new_game().get("ok", false), " 第 ", _part, " 段")
	farm._close_modal()
	_empty_bag()
	farm._set_zoom(ZOOM)
	for area in AREAS: _find_spots(area)
	print("RECORD 钓点 ", spots.map(func(s): return s[0]))
	process_frame.connect(_tick)
	_next()


func _next() -> void:
	# 同一条传说鱼连着几竿时鱼表一直改着（中间改回去，前一竿的钓鱼记录就核对不过了）
	if step + 1 >= plan.size() or str(plan[step + 1][0]) != str(_saved.get("code", "")): _unpatch()
	if step >= 0 and step < plan.size():
		_results.append([str(plan[step][0]), str(_last_result.get("reason", "?")), float(_last_result.get("fight_seconds", 0.0))])
		print("RECORD 第 ", step + 1, " 竿结果 ", plan[step][0], " ", _last_result.get("reason", "?"), " 用时 %.1f 秒" % float(_last_result.get("fight_seconds", 0.0)))
	_last_result = {}
	_hand_state = {}
	if step + 1 >= plan.size(): print("RECORD 汇总 ", JSON.stringify(_results))
	super._next()


## 挑鱼：招牌动作照 v1；"sN" 抛到 N 星鱼为止；"L:<编号>" 先把鱼表临时改成这条传说鱼的数值，抛到哪条都行。
func _pick(want: String, outdoor: bool) -> int:
	if not (want.begins_with("s") and want.length() == 2) and not want.begins_with("L:"): return super._pick(want, outdoor)
	if want.begins_with("L:") and str(_saved.get("code", "")) != want: _patch(want.substr(2))
	for tries in 60:
		for i in spots.size():
			if outdoor and spots[i][0] == "underground_stream": continue
			_go(spots[i][0], spots[i][1])
			farm.player.facing = spots[i][2]
			_hold_rod()
			farm.mouse_target = false
			var cast: Dictionary = farm.cast_rod()
			if not cast.get("ok", false):
				if tries == 0: print("RECORD 抛竿失败 ", cast.get("error", cast))
				_empty_bag()
				continue
			var sp := str(farm.session.fishing_encounter_view().get("species", ""))
			if sp == "" or not FarmFishing.ecology().species.has(sp):
				_drop()
				continue
			if want.begins_with("L:") or int(FarmFishing.ecology().species[sp].difficulty_stars) == int(want.substr(1)): return i
			_drop()
	return -1


## 挑鱼时收竿：2026-11-16 起收竿后农场先演一段收尾（_catch_wait）才放下钓鱼，挑鱼在同一帧里连着抛，这里直接演完。
func _drop() -> void:
	farm._abandon_fishing()
	if not farm._catch_wait.is_empty():
		farm.skip_catch_show()
		farm._advance_fishing(0.0)


## 只留工具、鱼饵和一根竹竿；体力补满。v1 只改了账本里的体力，时钟里那份没改，抛到第五竿起“stamina_mismatch”抛不出去，
## 这里两份一起改成一样的数。
func _empty_bag() -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.slots = doc.state.slots.filter(func(slot): return slot != null and (str(slot.id) in ["hoe", "watering_can", "axe", "pickaxe", "rod", "net", "bait"]))
	if doc.state.slots.filter(func(slot): return str(slot.id) == "rod").is_empty(): doc.state.slots.append({"id": "rod", "quantity": 1, "quality": 0})
	_clock_set = -1.0
	_sync_clock(doc, 200.0)  # 时钟体力补到 200（不超过上限），账本跟它一样
	for key in ["stamina", "energy"]:
		if _clock_set >= 0.0 and doc.state.has(key) and (doc.state[key] is float or doc.state[key] is int): doc.state[key] = _clock_set
	var candidate = s._ledger()
	candidate.load_json(JSON.stringify(doc))
	s.ledger = candidate
	farm._sync_view()


## 存档里时钟那份（域数据里的 "clock" JSON 字符串）的体力改成 value。
func _sync_clock(node: Variant, value: float) -> void:
	if node is Dictionary:
		for k in node:
			if str(k) == "clock" and node[k] is String:
				var c = JSON.parse_string(node[k])
				if c is Dictionary:
					var inner: Dictionary = c.get("state", c) if c.get("state") is Dictionary else c
					if inner.has("stamina"):
						inner.stamina = maxf(float(inner.stamina), minf(value, float(inner.get("max_stamina", value))))
						_clock_set = float(inner.stamina)
						node[k] = JSON.stringify(c)
			else: _sync_clock(node[k], value)
	elif node is Array:
		for v in node: _sync_clock(v, value)


## 这一行的鱼按传说鱼 id 的星级、性格、难度、招牌动作算（只改这个进程里的缓存，_unpatch 改回）。
func _patch(id: String) -> void:
	FarmFishing.ecology()
	var L: Dictionary = FarmFishing._source.species[id]
	var d := FarmFishing.difficulty_of(id, 5)
	var sg := FarmFishing.signature_of(id)
	_saved = {"diffs": FarmFishing._diffs.duplicate(), "sigs": FarmFishing._sigs.duplicate(), "source": FarmFishing._source.duplicate(true), "cache": FarmFishing.Ecology._cache.duplicate(true), "id": id, "code": "L:" + id}
	for sp in FarmFishing._source.species:
		FarmFishing._diffs[sp] = d
		FarmFishing._sigs[sp] = sg
		FarmFishing._source.species[sp].difficulty_stars = 5
		FarmFishing._source.species[sp].engine_style = L.engine_style
	FarmFishing.Ecology._cache = FarmFishing._source.duplicate(true)  # 鱼表核对和缓存比，两边一起改才核对得过
	print("RECORD 这一竿按传说鱼 ", L.get("original_name", id), " 算：难度 ", d, " 招牌动作 ", sg, " 性格 ", L.engine_style)


func _unpatch() -> void:
	if _saved.is_empty(): return
	FarmFishing._diffs = _saved.diffs
	FarmFishing._sigs = _saved.sigs
	FarmFishing._source = _saved.source
	FarmFishing.Ecology._cache = _saved.cache
	_saved = {}


func _dress(row: Array) -> void:
	super._dress(row)
	var c = farm.fishing_canvas
	if not is_instance_valid(c): return
	if str(row[0]).begins_with("L:"):
		var id := str(row[0]).substr(2)
		c.setup_fish(id, true, str(FarmFishing._source.species[id].engine_style), "bamboo", "")
		var enc: Dictionary = farm.session.fishing_encounter_view()
		c.set_catch_info(5, int(enc.get("size_cm", 0)), int(enc.get("size_cm", 0)) + 50)
	if not farm.session.fishing_session.finished.is_connected(_on_finished): farm.session.fishing_session.finished.connect(_on_finished)


func _on_finished(r: Dictionary) -> void:
	_last_result = r


func _hands(fs: Dictionary, let_burrow: bool) -> void:
	var row: Array = plan[step]
	var how: Dictionary = row[9] if row.size() > 9 and row[9] is Dictionary else {}
	if bool(how.get("casual", false)) or bool(how.get("sharp", false)):
		_log(fs)
		# 熟练玩家（bite 9，2026-11-15）：同普通玩家的路数，反应 0.15～0.2 秒、一成破绽没抓、不拉反（模拟器的 sharp）
		if bool(how.get("sharp", false)) and not _hand_state.has("react"): _hand_state.merge({"react": [0.15, 0.2], "miss": 0.1, "wrong_p": 0.0})
		var keys: Array = Hands.casual_keys(fs, _hand_state, _hand_rng, 1.0 / 30.0)
		_keys(keys[0], keys[1])
		return
	var sg: Dictionary = fs.get("signature", {})
	var snag := int(sg.get("snag", 0))
	if snag != 0 and frames % 10 == 0:
		var fc = farm.fishing_canvas
		print("RECORD 第 ", step + 1, " 竿 缠着 磨了 %.2f 远近 %.3f 吱 %d 声 张力条闪 %.2f 碎屑 %d " % [float(sg.get("snag_wear", 0.0)), float(fs.get("depth", 0.0)),
			int(farm.fishing_feel.fray_count) if farm.fishing_feel != null else -1, float(fc.gauge_hot()) if is_instance_valid(fc) else 0.0, fc._fray_bits.size() if is_instance_valid(fc) else 0], _t())
	if snag != 0 and float(sg.get("snag_wear", 0.0)) < float(how.get("unsnag_at", 0.6)):
		_log(fs)
		_keys(false, false)  # 缠住先不拉，磨到 unsnag_at 再往回拉（2 = 一直不拉，磨断）
		return
	super._hands(fs, let_burrow)


## 普通玩家那几竿也打印阶段、缠住、双键（照 v1 的 _hands 前半截）。
func _log(fs: Dictionary) -> void:
	var sg: Dictionary = fs.get("signature", {})
	var pr: Dictionary = fs.get("precision", {})
	var now := "opening" if bool(sg.get("opening", false)) else ("omen" if bool(sg.get("omen", false)) else str(sg.get("action", "")))
	if now != str(seen.get("now", "")):
		seen["now"] = now
		if now != "": print("RECORD 第 ", step + 1, " 竿 ", sg.get("kind", ""), " ", now, " 张力 %.2f " % float(fs.get("tension", 0.0)), _t())
	var ev: Dictionary = sg.get("event", {})
	if int(ev.get("id", 0)) != int(seen.get("ev", 0)):
		seen["ev"] = int(ev.get("id", 0))
		if str(ev.get("kind", "")) in ["snag", "unsnag"]: print("RECORD 第 ", step + 1, " 竿 ", ev.kind, " ", _t())
	var pev: Dictionary = pr.get("event", {})
	if int(pev.get("id", 0)) != int(seen.get("pev", 0)):
		seen["pev"] = int(pev.get("id", 0))
		print("RECORD 第 ", step + 1, " 竿 双键收线 ", pev.get("kind", ""), " ", _t())
	var tev: Dictionary = fs.get("tug", {}).get("event", {})
	if int(tev.get("id", 0)) != int(seen.get("tev", 0)):
		seen["tev"] = int(tev.get("id", 0))
		if str(tev.get("kind", "")) != "jerk": print("RECORD 第 ", step + 1, " 竿 猛拽 ", tev.get("kind", ""), " %.2f 张力 %.2f " % [float(tev.get("size", 0.0)), float(fs.get("tension", 0.0))], _t())

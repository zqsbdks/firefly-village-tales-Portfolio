extends SceneTree
## 钓鱼重做第 2 步录像（2026-11-12，野外）：开新档，在农场池塘录两竿。
## 第一竿竹竿什么都没装：看等鱼咬钩时右上角的钟照走、拉扯、举鱼后收鱼（鱼缩小飞进快捷栏那一格，格子弹一下，左下角弹卡片）；
## 第二竿先打开碳素竿的钓竿卡片，挂上蚯蚓、装上玉浮漂、挂上招财铃，再拿着碳素竿钓：看黑色的竿、红白圆球浮漂、竿梢的铃铛、等咬钩变快。
## 2026-11-12 第 3 步起拉鱼是全屏画面（ui/clear_farm/fishing_screen.gd）：第二竿刚开始故意拉反 1.3 秒，看竿边的鼠标提示；钓上后有结算卡。
## 拉扯照 record_fishing.gd 的自动玩家（张力低于六成就按住，方向跟着鱼游的方向）。
## Godot_console --path . --resolution 1280x720 --write-movie <输出.avi> --fixed-fps 30 --script res://tools/art/fishing/record_fishing_step2.gd
## 原片放 .test_runs/，不进仓库。只录不改任何玩法。

const World = preload("res://runtime/clear_world.gd")
const TileMaps := preload("res://runtime/tile_maps.gd")
const Names = preload("res://runtime/item_names.gd")
const ZOOM := 2.0
const GIVE := {"碳素竿": 1, "蚯蚓": 10, "玉浮漂": 1, "招财铃": 1}

var farm
var spot := Vector2.ZERO
var steps: Array = []
var step := -1
var phase := ""
var wait := 0
var bite_frames := 0
var fight_frames := 0
var frames := 0


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://record_fishing_step2/"
	root.add_child(farm)
	await process_frame
	print("RECORD 开新档 ", farm.start_new_game("", {"name": "小禾", "gender": "male", "farm": ""}).get("ok", false))
	farm._close_modal()
	farm._hide_tip()
	farm.guide.enabled = false
	_stock_bag()
	farm._set_zoom(ZOOM)
	_find_spot()
	var carbon := Names.id("碳素竿")
	steps = [{"kind": "cast", "rod": "rod"},
		{"kind": "card", "rod": carbon, "equip": [["bait", Names.id("蚯蚓")], ["tackle", Names.id("玉浮漂")], ["charm", Names.id("招财铃")]]},
		{"kind": "cast", "rod": carbon}]
	print("RECORD 钓点 ", spot)
	process_frame.connect(_tick)
	_next()


## 背包只留工具，再放碳素竿、蚯蚓、玉浮漂、招财铃在最前面（录像用，不进存档）。
func _stock_bag() -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	var keep: Array = doc.state.slots.filter(func(slot): return slot != null and (str(slot.id) in ["hoe", "watering_can", "axe", "pickaxe", "rod", "net"]))
	var front := []
	# 2026-11-12 起开局不给竿（第 2 天渔具摊送），录像先补一根竹竿
	if keep.filter(func(slot): return str(slot.id) == "rod").is_empty(): front.append({"id": "rod", "quantity": 1, "quality": 0})
	for n in GIVE: front.append({"id": Names.id(n), "quantity": GIVE[n], "quality": 0})
	doc.state.slots = keep + front
	var candidate = s._ledger()
	print("RECORD 备背包 ", candidate.load_json(JSON.stringify(doc)).get("ok", false))
	s.ledger = candidate
	farm._sync_view(true)


func _find_spot() -> void:
	var f: Dictionary = TileMaps.facts("farm")
	var size: Vector2i = f.size
	var mid := Vector2(size) * 8.0
	var best := Vector2.INF
	for y in size.y:
		for x in size.x:
			if f.blocked[y * size.x + x] == 1: continue
			var pos := (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
			farm.player.position = pos
			# 2026-11-12 起抛竿只往正前方：要有一面（上下左右）抛竿距离内有水、而且是能钓的地方
			var ok := false
			for d in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				if farm._cast_spot(d) != Vector2.INF and World.fishing_site_near("farm", pos, d) != "": ok = true
			if not ok: continue
			if best == Vector2.INF or pos.distance_to(mid) < best.distance_to(mid): best = pos
	spot = best


func _stand() -> void:
	farm.player.position = spot
	farm.session.set_player_position(spot)
	farm._update_camera()


func _hold(rod: String) -> void:
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	for i in slots.size():
		if slots[i] is Dictionary and str(slots[i].get("id", "")) == rod:
			farm.hotbar_row = i / 12
			farm.hotbar_index = i % 12
	farm._sync_view(true)


func _next() -> void:
	step += 1
	_keys(false, false)
	if step >= steps.size():
		print("RECORD 录完，帧数 ", frames)
		quit()
		return
	_stand()
	phase = "card" if steps[step].kind == "card" else "stand"
	wait = 30


func _keys(left: bool, right: bool) -> void:
	if left: farm.held_keys[KEY_A] = true
	else: farm.held_keys.erase(KEY_A)
	if right: farm.held_keys[KEY_D] = true
	else: farm.held_keys.erase(KEY_D)


func _tick() -> void:
	frames += 1
	farm.focused = true
	if frames > 30 * 300:
		print("RECORD 超时")
		quit()
		return
	if wait > 0:
		wait -= 1
		return
	var now: Dictionary = steps[step]
	match phase:
		"card":
			# 钓竿卡片：先整张看一眼，再一格一格点空格子、挑东西装上
			var equip: Array = now.equip
			var k := int(now.get("done", 0))
			if k == 0 and not now.has("opened"):
				now["opened"] = true
				farm.show_rod_card(now.rod)
				wait = 45
				return
			if k >= equip.size():
				print("RECORD 钓竿卡片装好了")
				farm._close_modal()
				_next()
				return
			if not now.has("picked"):
				now["picked"] = true
				farm.show_rod_card(now.rod, equip[k][0])
				wait = 30
				return
			farm._rod_equip(now.rod, equip[k][0], equip[k][1])
			now.erase("picked")
			now["done"] = k + 1
			wait = 40
		"stand":
			_hold(now.rod)
			var r: Dictionary = farm.start_fishing()
			print("RECORD 第 ", step + 1, " 步 拿着 ", farm.held_id, " 抛竿 ", r.get("ok", false), " ", r.get("error", ""), " 时刻 ", farm.state.get("minute", 0))
			if not r.get("ok", false):
				_next()
				return
			phase = "wait_bite"
			bite_frames = 0
		"wait_bite":
			if farm.session.fishing_session == null or farm.fishing_id.is_empty():
				phase = "result"
				wait = 60
				return
			var snap: Dictionary = farm.session.fishing_session.snapshot()
			if str(snap.get("state", "")) == "BITE":
				bite_frames += 1
				if bite_frames == 10:
					print("RECORD 咬钩，时刻 ", farm.state.get("minute", 0))
					farm._pull_hook()
					fight_frames = 0
					phase = "fight"
		"fight":
			if farm.session.fishing_session == null or not is_instance_valid(farm.fishing_canvas):
				_keys(false, false)
				phase = "result"
				wait = 170  # 鱼飞出水、举过头顶、收鱼飞进格子
				return
			var fs: Dictionary = farm.session.fishing_session.snapshot()
			var pull: bool = float(fs.get("tension", 0.0)) < 0.60
			var d: float = float(fs.get("swim_direction", 0.0))
			fight_frames += 1
			if step == 2 and fight_frames < 40:  # 第二竿刚开始故意拉反 1.3 秒：看竿边的鼠标提示（开头 1.5 秒鱼不会跑）
				_keys(d < 0.0, d > 0.0)
				return
			_keys(pull and d >= 0.0, pull and d < 0.0)
		"result":
			print("RECORD 第 ", step + 1, " 步结束")
			_next()

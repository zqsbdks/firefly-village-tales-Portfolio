extends SceneTree
## 矿层面板（2026-11-11 野外检查补）：最深一层（试炼之窟 100、九曲旧矿 60）不给“下到下一层”；
## 体力不够再敲一下时送回地面（档案 §12“体力耗尽会被送回地面”），不卡在洞里只剩“体力不足”。
const MineView = preload("res://ui/clear_farm/mine_view.gd")
const Config = preload("res://runtime/game_config.gd")
const ClearMap = preload("res://runtime/clear_farm_map.gd")

var checks := 0
var failures := 0
var farm


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/mine_view_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	check(farm.start_new_game().get("ok", false), "开新档")
	farm._close_modal()
	test_bottom_floor()
	await test_stamina_out()
	print("Clear farm mine view: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _labels(view) -> Array:
	return view._buttons().map(func(b): return str(b[0]))


func test_bottom_floor() -> void:
	check(int(farm.session.mine_status().get("floors", 0)) == Config.MINE_FLOORS, "试炼之窟的面板数据带总层数")
	var view = MineView.new()
	view.farm = farm
	var layer := CanvasLayer.new()
	farm.add_child(layer)
	layer.add_child(view)
	for case in [[99, 100, true], [100, 100, false], [59, 60, true], [60, 60, false]]:
		view.status = {"floor": case[0], "floors": case[1], "nodes": [], "ladder": true, "trial": ""}
		check(("descend" in _labels(view)) == case[2], "第 %d 层（总共 %d 层）找到梯子后%s“下到下一层”" % [case[0], case[1], "有" if case[2] else "没有"])
	layer.free()


func _patch(f: Callable) -> void:
	var s = farm.session
	var doc = JSON.parse_string(s.ledger.to_json())
	f.call(doc)
	var c = s._ledger()
	check(c.load_json(JSON.stringify(doc)).get("ok", false), "夹具存档有效")
	s.ledger = c


func test_stamina_out() -> void:
	# 夹具：给修山门的材料和钱，人站到庙前修好山门（2026-11-12 起修好山门就开试炼之窟）。
	_patch(func(doc):
		doc.state.money = 1000
		for pair in [["wood", 20], ["stone", 15], ["fiber", 5]]: doc.state.slots.append({"id": pair[0], "quantity": pair[1], "quality": 0}))
	var at := Vector2(ClearMap.TEMPLE_SITE.position[0], ClearMap.TEMPLE_SITE.position[1]) + Vector2(0, 12)
	farm.session._area = str(ClearMap.TEMPLE_SITE.area)
	farm.session.set_player_position(at)
	check(farm.session.command("temple_repair", {"id": "ruin_01"}).get("ok", false), "修好山门")
	farm._arrive({"ok": true})
	farm.player.position = at
	farm._enter_mine(1)
	check(int(farm.session.mine_status().floor) == 1 and is_instance_valid(farm.investigate_view), "进了第 1 层")
	# 夹具：体力只剩 1（账本和时钟各存一份，两边一起改）。
	_patch(func(doc):
		var cd = JSON.parse_string(doc.state.domains.game.clock)
		(cd.state if cd.has("state") else cd).stamina = 1
		doc.state.domains.game.clock = JSON.stringify(cd)
		doc.state.stamina = 1)
	farm.state = farm.session.view()
	var view = farm.investigate_view
	view._hit(0)
	await process_frame
	check(int(farm.session.mine_status().floor) == 0, "体力 1 敲不动（一下要 2）就被送回地面")
	check(not is_instance_valid(view) or view.is_queued_for_deletion(), "矿层面板关上")

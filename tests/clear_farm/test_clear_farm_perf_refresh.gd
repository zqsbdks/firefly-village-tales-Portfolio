extends SceneTree
const Map = preload("res://runtime/clear_farm_map.gd")
const Arena = preload("res://core/battle_arena.gd")
const Config = preload("res://runtime/game_config.gd")
var checks := 0
var failures := 0
var farm

class FarmProbe extends "res://ui/clear_farm/farm.gd":
	var soil_syncs := 0
	var drawn_crops := []
	var hud_draws := {"static":0,"values":0,"hint":0}
	var hud_texts := {"static":[],"values":[],"hint":[]}
	func _draw_hud() -> void:
		hud_draws.static += 1
		hud_texts.static.clear()
		super._draw_hud()
	func _draw_hud_values() -> void:
		hud_draws["values"] += 1
		hud_texts["values"].clear()
		super._draw_hud_values()
	func _draw_hud_hint() -> void:
		hud_draws.hint += 1
		hud_texts.hint.clear()
		super._draw_hud_hint()
	func _text(surface: CanvasItem, pos: Vector2, text: String, size: int = 10, color: Color = Color("294d52")) -> void:
		var part = "static" if surface==hud else "values" if surface==hud_values else "hint"
		hud_texts[part].append([pos,text,size,color])
		super._text(surface,pos,text,size,color)
	func _sync_soil() -> void:
		soil_syncs += 1
		super._sync_soil()
	func _draw_crop(_canvas: CanvasItem, pos: Vector2, crop: String, stage: String, _tint: Color = Color.WHITE) -> void:
		drawn_crops.append([pos,crop,stage])

class CanvasProbe extends Node:
	var last := {}
	var time_scale := 1.0
	func present(_kind: String, snap: Dictionary, _paused: bool, _events: Array = []) -> void:
		last = snap

func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func test_maps() -> void:
	for destination in ["home", "farm"]:
		farm.session._area = destination
		farm._apply_area()
		var active := 0
		for id in farm.tile_maps:
			var map = farm.tile_maps[id]
			if map.process_mode != Node.PROCESS_MODE_DISABLED: active += 1
			# 2026-11-13 起不在的图块地图不真隐藏，透明度设 0（渲染器整棵跳过，拼好的绘制块留着）；看得见＝显示且不透明。
			check((map.visible and map.modulate.a > 0.0) == (id == destination), "隐藏地图可见性 " + str(id))
		check(active == (1 if farm.tile_maps.has(destination) else 0), "只让当前图块地图处理动画和脏更新")
		# 2026-11-23 主角家改成按级的正式场景（home_overlay.gd），人挂在当前那一级的摆设层（active_objects），按游戏自己的取法核对
		var holder = farm._area_holder(destination)
		check(farm.player.get_parent() == holder, "切图后主角仍挂入正确容器")

func test_soil_and_crops() -> void:
	var before: int = farm.soil_syncs
	farm._sync_view()
	check(farm.soil_syncs == before, "相同投影不重扫土层")
	var advanced: Dictionary = farm.session.advance_time(10.0, false)
	check(advanced.get("ok", false), "纯时间提交成功")
	farm._sync_view()
	check(farm.soil_syncs == before, "纯时间提交不重扫未变的土层")
	farm.plots = {}
	for tile in [Vector2i(12,50),Vector2i(2,4),Vector2i(1,4),Vector2i(8,8)]:
		farm.plots[Map.plot_id(tile)] = {"cultivated": true, "crop": "turnip", "stage": "seed", "watering_coverage": {"covered_today": false}}
	farm.plots[Map.plot_id(Vector2i(3,4))] = {"cultivated": true, "crop": "", "watering_coverage": {"covered_today": true}}
	farm._sync_soil()
	var soil = farm.tile_maps.farm.get_node("耕地/耕地数据")
	check(soil.get_used_cells().size() == 5, "显示夹具显式同步仍更新五块土层")
	farm.overview = true
	farm._update_camera()
	farm.drawn_crops.clear()
	farm._draw_crops()
	check(farm.drawn_crops.map(func(c): return c[0]) == [Vector2(16,64),Vector2(32,64),Vector2(128,128),Vector2(192,800)], "稀疏索引仍按先行后列绘制作物")
	check(farm.last_visible_plot_count == 5, "可见已耕格计数包含空耕地")
	check(farm.crop_target != farm.crop_canvas, "作物和目标框使用独立画布")
	farm._refresh_crop_canvas()
	check(not farm._crops_dirty, "作物脏标记在刷新后被消费")
	var bounds: Rect2i = farm._crop_bounds
	farm._refresh_crop_canvas()
	check(farm._crop_bounds == bounds and not farm._crops_dirty, "静止重复刷新保持相同作物缓存")
	farm.overview = false
	farm.plots.clear()
	farm._sync_soil()
	check(soil.get_used_cells().is_empty(), "移除已耕格同时清土层")
	farm._sync_view()
	farm._update_camera()

func test_markers() -> void:
	farm.state.lamps = [{"id":"test_lamp","area":"farm","x":100,"y":100,"insects":[]}]
	farm.state.honey_trees = [{"key":"farm|1:1","area":"farm","x":80,"y":80}]
	farm.state.leaf_piles = [{"id":"leaves","area":"farm","x":120,"y":100,"available":true}]
	farm.state.errand = {"find":{"area":"farm","x":140,"y":100},"found":false,"done":false}
	farm._sync_dynamic_markers()
	var lamp = farm.lamp_nodes.test_lamp
	var honey = farm.honey_nodes["farm|1:1"]
	var leaves = farm.leaf_nodes.leaves
	var errand = farm.errand_nodes.spot
	farm._sync_dynamic_markers()
	check(farm.lamp_nodes.test_lamp == lamp and farm.honey_nodes["farm|1:1"] == honey and farm.leaf_nodes.leaves == leaves and farm.errand_nodes.spot == errand, "相同标记复用全部稳定节点")
	farm.state.lamps = [{"id":"test_lamp","area":"farm","x":105,"y":108,"insects":[{"species":"probe","slot":1,"species_name":"测试虫"}]}]
	farm._sync_dynamic_markers()
	check(farm.lamp_nodes.test_lamp == lamp and lamp.position == Vector2(105,108), "灯位置变化更新原节点")
	check(lamp.get_meta("display").insects.size() == 1, "灯的绘制读取最新虫子投影")
	farm.state.lamps = []
	farm.state.honey_trees = []
	farm.state.leaf_piles = []
	farm.state.errand = {}
	farm._sync_dynamic_markers()
	check(farm.lamp_nodes.is_empty() and lamp.is_queued_for_deletion() and honey.is_queued_for_deletion() and leaves.is_queued_for_deletion() and errand.is_queued_for_deletion(), "消失的标记被删除")
	farm._sync_view()

func settle_hud() -> void:
	farm._refresh_hud()
	for i in 2: await process_frame

func test_hud() -> void:
	# 11-18 首次教程补齐后，新便签可能在这时冒出来占住提示行；这里只测 HUD 刷新，先当便签都看过
	for id in farm.guide.ids(): farm.guide.seen[id] = true
	farm._close_modal()
	farm.message_time = 0
	await settle_hud()
	var before: Dictionary = farm.hud_draws.duplicate()
	check(before.static>0 and before["values"]>0 and before.hint>0, "三层 HUD 都真实执行过绘制")
	check(farm.hud_values.get_parent()==farm.hud and farm.hud_hint.get_parent()==farm.hud and farm.hud_values.get_index()<farm.hud_hint.get_index(), "变化值在固定底框上方，提示在变化值上方")
	# 2026-11-22 起右上的按钮放进 hud_right（非 16:9 窗口整组贴右边），比的是这一组在 HUD 里的先后
	check(farm.zoom_reset_button.get_parent().get_parent()==farm.hud_right and farm.hud_right.get_parent()==farm.hud and farm.hud_hint.get_index()<farm.hud_right.get_index(), "按钮仍盖在所有 HUD 绘制层上方")
	check(not farm._hud_dirty and not farm._hud_hint_dirty, "HUD 首次刷新消费脏标记")
	await settle_hud()
	check(farm.hud_draws==before, "静止 HUD 三层均不重复绘制")
	farm.player.position += Vector2(1,0)
	await settle_hud()
	check(farm.hud_draws.static==before.static and farm.hud_draws["values"]==before["values"] and farm.hud_draws.hint>before.hint, "走动仅重画附近提示，不重画日期与快捷栏")
	before = farm.hud_draws.duplicate()
	farm.tell("新的提示")
	await settle_hud()
	check(farm.hud_draws.static==before.static and farm.hud_draws["values"]==before["values"] and farm.hud_draws.hint>before.hint, "消息出现仅刷新提示层")
	# 11-18 界面核对改成底部消息最多三条堆叠滑出（MessageBox），消息不再画在提示行里
	var box = farm.message_box
	var newest = box.get_child(box.get_child_count()-1).find_child("MessageToastText", true, false) if is_instance_valid(box) and box.get_child_count()>0 else null
	check(newest != null and str(newest.text) == "新的提示", "消息进底部消息栏（最新一条在最下面）")
	before = farm.hud_draws.duplicate()
	farm.player.position += Vector2(1,0)
	await settle_hud()
	# 2026-11-12 附近提示改成头顶气泡（跟着人走、和消息同时在）：走动只重画提示层
	check(farm.hud_draws.static==before.static and farm.hud_draws["values"]==before["values"], "消息显示期间走动只重画提示层")
	farm.message_time = 0
	await settle_hud()
	check(farm.hud_draws.static==before.static and farm.hud_draws["values"]==before["values"] and farm.hud_draws.hint>before.hint, "消息到期重新绘制附近提示")
	farm.mouse_target = true
	farm.mouse_screen_position = Vector2(80,120)
	await settle_hud()
	# 2026-11-16：缩放时右上角“− 100% +”一排亮 1.5 秒当读数；按键说明条还挂着时连带一行缩放说明，静态层跟着重画一次。
	# 读数亮着以后接着缩放，不再重画静态层。
	farm._change_zoom(1)
	await settle_hud()
	before = farm.hud_draws.duplicate()
	farm._change_zoom(-1)
	await settle_hud()
	check(farm.hud_draws.static==before.static and farm.hud_draws["values"]==before["values"] and farm.hud_draws.hint>before.hint, "静止鼠标缩放后仅刷新改变世界命中的提示")
	var at: Vector2 = farm.player.position + Vector2(24,0)
	farm.player.facing = Vector2.RIGHT
	farm.mouse_target = false
	farm.characters = [{"id":"probe","name":"测试村民","area":"farm","visible":true,"position":[at.x,at.y]}]
	await settle_hud()
	check(farm._character("probe").name == "测试村民" and farm.local_characters.size() == 1, "本图候选及 ID 索引一致")
	var hint: String = farm._world_hint()
	check(hint.contains("右键 / X 与测试村民交谈"), "世界提示使用正确交互键")
	var cue: Dictionary = farm._world_cue()
	check(cue.act == "talk" and cue.at == at + Vector2(0,-36) and not farm.hud_texts.hint.any(func(t): return str(t[1]).contains("测试村民")), "附近提示是村民头顶的气泡（按键图标加动作图标），画面上不写字")
	before = farm.hud_draws.duplicate()
	farm.characters = [{"id":"probe","name":"测试村民","area":"farm","visible":true,"position":[at.x+100,at.y+100]}]
	await settle_hud()
	check(farm.hud_draws.static==before.static and farm.hud_draws["values"]==before["values"] and farm.hud_draws.hint>before.hint, "NPC 移走只刷新提示，不重画固定 HUD 与数值")
	check(not farm._world_hint().contains("测试村民"), "NPC 新位置立即用于提示距离判断")
	before = farm.hud_draws.duplicate()
	farm.hotbar_index = (farm.hotbar_index+1)%12
	await settle_hud()
	check(farm.hud_draws.static==before.static and farm.hud_draws["values"]>before["values"] and farm.hud_draws.hint==before.hint, "快捷栏选择只刷新变化值层")
	before = farm.hud_draws.duplicate()
	farm.state.money = 4321
	farm.state.minute = 500
	farm._hud_dirty = true
	await settle_hud()
	var values: Array = farm.hud_texts["values"].map(func(row): return row[1])
	check(farm.hud_draws.static==before.static and farm.hud_draws["values"]>before["values"], "提交数值只刷新变化层，不重画固定边框")
	check(("08:20" in values and "4321" in values) or "08:20   4321 G" in values, "变化值层真实绘出提交后的时间与金钱，保留无图标回退")
	before = farm.hud_draws.duplicate()
	farm.grid_enabled = not farm.grid_enabled
	await settle_hud()
	check(farm.hud_draws.static>before.static and farm.hud_draws["values"]==before["values"], "网格说明变化刷新静态层，不重画数值与快捷栏")
	before = farm.hud_draws.duplicate()
	farm.art.revision += 1
	await settle_hud()
	check(farm.hud_draws.static==before.static and farm.hud_draws["values"]>before["values"], "素材版本变化仍刷新快捷栏图标")
	farm.grid_enabled = false
	farm._sync_view()
	farm._update_npcs()
	await settle_hud()

func actor(id: String) -> Dictionary:
	return {"id":id,"element":"甲","stats":{"血量":100000,"攻击":0,"防御":100000,"耐久":50,"速度":1,"敏捷":1},"skills":[]}

func test_battle_skip() -> void:
	var original = Arena.new()
	var batched = Arena.new()
	var options: Dictionary = Config.arena()
	check(original.configure(actor("left"),actor("right"),options,20261109).ok, "同种子完整对战参考初始化")
	check(batched.configure(actor("left"),actor("right"),options,20261109).ok, "分帧对战初始化")
	var update := {}
	for i in 6000:
		update = original.advance(0.1)
		if not update.get("result",{}).is_empty(): break
	check(not update.get("result",{}).is_empty(), "参考对战按原步长正常结束")
	var canvas := CanvasProbe.new()
	root.add_child(canvas)
	farm._close_modal()
	farm.focused = true
	farm.battle_id = "replay"
	farm.replay_arena = batched
	farm.battle_canvas = canvas
	farm.battle_skip = true
	farm._advance_battle(0.05)
	check(farm.battle_id == "replay" and batched.snapshot().result.is_empty(), "跳过的首帧不再跑完整场对战")
	for frame in 7000:
		if farm.battle_id.is_empty(): break
		farm._advance_battle(0.05)
	check(farm.battle_id.is_empty(), "分帧跳过最终完成回放")
	check(canvas.last == original.snapshot(), "分帧跳过的全部演员快照和结果与原批次完全一致")
	canvas.queue_free()

func run() -> void:
	seed(20261109)
	farm = FarmProbe.new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	root.add_child(farm)
	farm.set_process(false)
	farm.save_root = "user://perf_refresh/"
	farm.settings.set_value("view_scale", 1.0)  # 2026-11-16 缩放会记进设置：这里固定从 100% 开始（只改内存里的，不写设置文件）
	check(farm.start_new_game().get("ok",false), "性能回归正常新局")
	test_maps()
	test_soil_and_crops()
	test_markers()
	await test_hud()
	test_battle_skip()
	farm.queue_free()
	await process_frame
	print("CLEAR FARM PERF REFRESH: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

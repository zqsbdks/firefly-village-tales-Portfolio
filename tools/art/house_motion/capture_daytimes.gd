extends SceneTree
## 一天各时刻的真实游戏截图（2026-11-17，用户：晚上太亮了；主管要 2:00、5:00、5:30、6:00、12:00、17:00、18:00、19:00、20:00、0:00 的对比图）。
## 开新档，站到商店街广场，按时刻改画面用的分钟数（farm.state.minute → 户外色调、map_env.gd 的时间，灯、窗光、房子部件都跟着），
## 打烊部件直接切到那个时刻的样子；界面层藏起来只看画面；只改画面，不推游戏时钟、不过夜。每张等灯淡入完再截。
## 用法：Godot_console --path . --resolution 1920x1080 --position -6000,-6000 --script res://tools/art/house_motion/capture_daytimes.gd -- out=<目录> [area=shop_street] [at=720,688]
## 原图放 .test_runs/，拼好的对比图放 reports/。

var TIMES := [120, 300, 330, 360, 720, 1020, 1080, 1140, 1200, 0]
var no_lights := false
var fire := false   ## 农场上摆一支火把、一个篝火（只塞进画面数据，不进存档），看火苗和火光跳
var hold := 90
var lamp := false   ## 主角腰上挂随身灯笼（wardrobe_rules 的 lantern_01）
var walk := 0.0     ## 录像用：每个时刻主角往右走几秒（镜头跟着）
var _walked := 0.0     ## 每个时刻停几帧（录像时调长）
const Map := preload("res://runtime/clear_farm_map.gd")

var farm
var out_dir := "res://.test_runs/daytimes/"
var area := "shop_street"
var at := Vector2(-1, -1)   ## 站哪；不给：商店街广场，别的图站中间附近能走的格子
var idx := -1
var areas: Array = []   ## areas=a,b,c：一次开档轮着截几张图（每张图按 TIMES 截），图名前加地图名
var area_i := 0
var wait := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		elif a.begins_with("area="): area = a.substr(5)
		elif a.begins_with("areas="): areas = Array(a.substr(6).split(","))
		elif a.begins_with("times="): TIMES = Array(a.substr(6).split(",")).map(func(t): return int(t))
		elif a == "no_lights": no_lights = true   # 排查用：关掉所有 2D 点光源
		elif a == "fire": fire = true
		elif a == "lamp": lamp = true
		elif a.begins_with("walk="): walk = float(a.substr(5))
		elif a.begins_with("hold="): hold = int(a.substr(5))
		elif a.begins_with("at="):
			var p := a.substr(3).split(",")
			at = Vector2(float(p[0]), float(p[1]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _start() -> void:
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://daytimes/"
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080)
	for i in 10: await process_frame
	print("DAYTIMES 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.session.advance_time(240.0)
	farm._sync_view()
	if not areas.is_empty(): area = str(areas[0])
	if at.x < 0: at = Vector2(720, 688) if area == "shop_street" else _middle(area)
	farm.session._area = area
	farm.session.player_position = at
	farm.player.position = at
	farm._arrive({"ok": true})
	farm._update_camera()
	if fire:   # 玩家右边一支火把、左边一个篝火，都点着
		var tile := Vector2i(floori(at.x / Map.TILE), floori(at.y / Map.TILE))
		var ms := []
		var on := {}
		for d in [[Vector2i(3, 3), "equip_04_1"], [Vector2i(-3, 1), "equip_04_2"], [Vector2i(-5, 5), "equip_04_1"]]:
			var id := Map.plot_id(tile + d[0])
			ms.append({"plot_id": id, "device": d[1], "busy": false, "ready": false, "quantity": 0, "output": "", "input": ""})
			on["m:" + id] = 1
		farm.state["machines"] = ms
		farm.state["furniture_on"] = on
		farm._sync_machines()
		farm._farm_glows_dirty = true
	# 对比的是画面色调和灯光：界面层（快捷栏、提示框、时钟）藏起来，免得新手提示挡住画面
	for c in farm.find_children("*", "CanvasLayer", true, false): c.visible = false
	if no_lights:
		for l in farm.find_children("*", "PointLight2D", true, false): l.enabled = false
	print("DAYTIMES 点光源 ", farm.find_children("*", "PointLight2D", true, false).map(func(l): return "%s@%s 范围%s" % [l.name, l.global_position, l.texture_scale]))
	if "no_halo" in OS.get_cmdline_user_args():   # 排查用：藏掉地上光圈（窗下光、房前灯光）
		for n in farm.find_children("动静_*", "Node2D", true, false):
			if String(n.name).begins_with("动静_窗下光") or String(n.name).begins_with("动静_房前灯光"): n.visible = false; print("DAYTIMES 藏 ", n.name)
	if "probe" in OS.get_cmdline_user_args():   # 排查用：镜头和地图里带材质的节点
		var cam := root.get_viewport().get_camera_2d()
		print("DAYTIMES 镜头 ", cam.global_position if cam else null, " 缩放 ", cam.zoom if cam else null)
		var mp: Node = farm.tile_maps.get(area)
		var seen := {}
		for n in mp.find_children("*", "CanvasItem", true, false):
			var ci := n as CanvasItem
			var key := "%s|%s|%s|%s" % [ci.get_class(), ci.material.shader.resource_path if ci.material is ShaderMaterial and ci.material.shader else (ci.material.get_class() if ci.material else "-"), ci.z_index, ci.get_parent().name]
			seen[key] = int(seen.get(key, 0)) + 1
		for k in seen: print("DAYTIMES 节点 ", k, " ×", seen[k])
	for i in 30: await process_frame
	process_frame.connect(_tick)


func _apply(m: int) -> void:
	farm.state["minute"] = m
	farm.tint.color = farm._area_tint(m)
	if lamp:
		if str(farm.player.look.get("lamp", {}).get("id", "")) != "lantern_01":
			farm.player.look["lamp"] = {"id": "lantern_01"}
			farm.player._sync_carry_lamp()
		farm.player.set_lamp_dark(farm._lamp_dark(farm.tint.color))
	if walk > 0.0 and wait > 0 and _walked < walk:   # 往右走：每帧挪一点、播走路帧，镜头跟着
		var d := 1.0 / 30.0
		_walked += d
		farm.player.position += Vector2(42.0 * d, 0)
		farm.session.player_position = farm.player.position
		farm.player.set("facing", Vector2.RIGHT)
		farm.player.set("moving", true)
		farm._update_camera()


func _tick() -> void:
	if idx >= 0: _apply(TIMES[idx])
	if wait > 0:
		wait -= 1
		if wait == mini(30, hold - 1):   # 时间已写进地图环境：打烊部件直接切到这个时刻的样子
			for n in root.find_children("动静_房子细节", "", true, false):
				if n.has_method("snap_closed"): n.call("snap_closed")
		if wait == 0:
			var name := "%02d%02d" % [TIMES[idx] / 60, TIMES[idx] % 60]
			if not areas.is_empty(): name = area + "_" + name
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
			print("DAYTIMES 截图 ", name, " 色调 ", farm.tint.color)
			if fire: print("DAYTIMES 火光 ", farm._farm_glows.map(func(g): return "%s r%s" % [g.at, g.r]), " 玩家 ", farm.player.position)
		return
	idx += 1
	if idx >= TIMES.size() and area_i + 1 < areas.size():   # 下一张图
		area_i += 1
		area = str(areas[area_i])
		_goto(area, _middle(area))
		idx = 0
	if idx >= TIMES.size():
		print("DAYTIMES 截完")
		quit()
		return
	wait = hold
	_walked = 0.0


## 这张图中间附近能走的一格。
func _middle(id: String) -> Vector2:
	var f: Dictionary = preload("res://runtime/tile_maps.gd").facts(id)
	var size: Vector2i = f.size
	var c := Vector2(size) * 0.5
	var best := c
	var bd := INF
	for y in size.y:
		for x in size.x:
			if f.blocked[y * size.x + x] == 1: continue
			var d := Vector2(x, y).distance_to(c)
			if d < bd: bd = d; best = Vector2(x, y)
	return (best + Vector2(0.5, 0.9)) * 16.0


func _goto(id: String, pos: Vector2) -> void:
	farm._close_modal()
	farm.session._area = id
	farm.session.player_position = pos
	farm.player.position = pos
	farm._arrive({"ok": true})
	farm._update_camera()
	for c in farm.find_children("*", "CanvasLayer", true, false): c.visible = false

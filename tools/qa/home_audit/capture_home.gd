extends SceneTree
## 家园走查截图（2026-11-11，家园会话）：开新档，在正式游戏界面里按玩家的顺序走一遍——
## 0 级家、布置菜单、升 1/2/3 级（厨房、后屋、二楼）、摆各种家具（地毯、桌上小件、挂墙、转向、高柜）、人站在高家具后面、
## 存读档、结婚后的配偶房、修温室进去种地、牧棚和扩建牧棚、惊蛰宫三殿。每步停一会儿截一张图。
## 只看画面和打印检查结果，不改玩法；夹具（钱、材料、心愿、婚姻）照测试的写法直接改账本。
## Godot_console --path . --resolution 1280x720 --position -6000,-6000 --script res://tools/qa/home_audit/capture_home.gd [-- out=res://.test_runs/home_audit/ only=l3,spouse]
## 图存 .test_runs/home_audit/（不进仓库）。

const Map = preload("res://runtime/clear_farm_map.gd")
const World = preload("res://runtime/clear_world.gd")
const HomeLayout = preload("res://runtime/home_layout.gd")
const Config = preload("res://runtime/game_config.gd")
var farm
var s
var out_dir := "res://.test_runs/home_audit/"
var only := []
var mode := "home"   # mode=rooms：村民室内（room_*）每间一张，人放在屋子中间能站的格、藏起来，整间屋入镜


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		elif a.begins_with("only="): only = Array(a.substr(5).split(","))
		elif a.begins_with("mode="): mode = a.substr(5)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _frames(n: int) -> void:
	for i in n: await process_frame


func shot(name: String) -> void:
	await _frames(30)
	if is_instance_valid(farm.area_banner): farm.area_banner.queue_free()
	if is_instance_valid(farm.tip_panel): farm.tip_panel.visible = false
	await _frames(2)
	if only.is_empty() or only.any(func(o): return name.begins_with(o)):
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("SHOT ", name, " 地图=", s._area, " 人=", farm.player.position, " 房子=", World.home_level)


## 改账本（测试夹具的写法）：cb 收到整份文档。
func patch(cb: Callable) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	cb.call(doc)
	var c = s._ledger()
	var r: Dictionary = c.load_json(JSON.stringify(doc))
	if r.get("ok", false): s.ledger = c
	else: print("CHECK 夹具失败 ", r)
	farm._sync_view()


func give(items: Dictionary, money: int = 0) -> void:
	patch(func(doc):
		doc.state.money = int(doc.state.money) + money
		doc.state.domains[s.NS]["backpack"] = 3
		for id in items:
			var left := int(items[id])
			while left > 0:
				doc.state.slots.append({"id": id, "quantity": mini(left, 99), "quality": 0})
				left -= 99)


func run(action: String, args: Dictionary = {}) -> Dictionary:
	var r: Dictionary = s.command(action, args)
	print("CMD ", action, " ", args, " -> ", "ok" if r.get("ok", false) else str(r.get("error", r)))
	farm._sync_view()
	return r


func until(minute: int) -> void:
	for i in 300:
		if int(s.view().minute) >= minute: return
		s.advance_time(10.0, false)


## 测试用的瞬移（和 capture_rooms.gd 一样）：会话、界面一起换图、放人。
func place(area: String, pos: Vector2) -> void:
	farm._close_modal()
	s._area = area
	s.set_player_position(pos)
	farm.player.position = s.player_position
	farm._arrive({"ok": true, "area": area, "position": s.player_position})
	farm._sync_view()
	farm._update_camera()
	farm.story_check = false   # 走查不演剧情（婚礼等会盖住画面）


func at_site(id: String) -> void:
	place(Map.SITES[id].area, Vector2(Map.SITES[id].position[0], Map.SITES[id].position[1]))


func enter_home() -> void:
	place("farm", Map.SPAWN)
	farm._enter_home()
	farm._update_camera()
	farm.story_check = false


func upgrade(stars: Array) -> void:
	if not stars.is_empty():
		patch(func(doc):
			var n = doc.state.domains[s.NS].social.npcs["npc.morita_tetsuo"]
			n.wishes = stars
			n.points = maxi(int(n.points), 100 * int(stars.max())))
	until(480)
	at_site("azhu_workshop")
	if run("upgrade_house").get("ok", false): farm._house_upgraded(World.home_level)   # 商店升级后的提示，回家时放镜头


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_home/"
	root.add_child(farm)
	await process_frame
	print("SHOT 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false   # 首周引导的小提示框会挡住画面
	s = farm.session
	if mode == "insect_box_zoom":
		await insect_box_zoom()
		quit()
		return
	if mode == "rooms":
		await villager_rooms()
		quit()
		return
	give({"wood": 950, "stone": 450, "iron_ore": 20, "gold_ore": 20}, 300000)
	# 0 级
	enter_home()
	await shot("l0_entry")
	farm.show_decor()
	await shot("l0_decor_menu")
	farm._close_modal()
	place("home", Vector2(17 * 16, 4.4 * 16))
	print("CHECK 0 级灶台旁 ", farm._home_spot())
	await shot("l0_stove")
	# 1 级（先看一眼木工坊的家具货架）
	until(540)
	at_site("azhu_workshop")
	farm.show_shop("azhu_workshop"); farm.finish_rows()
	await shot("shop_decor")
	farm._close_modal()
	upgrade([])
	enter_home()
	await shot("l1_entry")
	place("home", Vector2(22.5 * 16, 4.4 * 16))
	print("CHECK 1 级灶台旁 ", farm._home_spot())
	await shot("l1_kitchen")
	# 2 级
	upgrade([1, 3])
	enter_home()
	await shot("l2_entry")
	place("home", Vector2(9.5 * 16, 6.9 * 16))
	await shot("l2_back")
	# 后屋最下一排（被起居室北边隔墙的墙面盖住的那排）
	place("home", Vector2(3.5 * 16, 10.9 * 16))
	await shot("l2_back_bottom")
	place("home", Vector2(24.5 * 16, 15.9 * 16))
	await shot("l2_kitchen")
	# 3 级
	upgrade([1, 3, 5, 7])
	enter_home()
	await shot("l3_entry")
	place("home", Vector2(5.5 * 16, 15.9 * 16))
	await shot("l3_stairs")
	place("home", HomeLayout.stairs_rect(3).get_center())
	var up: Dictionary = s.travel("home_up")
	farm.player.position = s.player_position
	farm._arrive(up); farm._sync_view(); farm._update_camera()
	await shot("l3_2f")
	place("home_2f", Vector2(20.5 * 16, 10.9 * 16))
	await shot("l3_2f_east")
	await furniture()
	await greenhouse()
	await barns()
	await spouse()
	for hall in ["temple_haiden", "temple_honden", "temple_treasury"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % hall))
		place(hall, Vector2(data.exits[0].arrive[0], data.exits[0].arrive[1]) * 16.0)
		await shot(hall)
	quit()


## 每种摆法挑一件有图的新家具。
func pick(test: Callable) -> String:
	var ids: Array = Config.DECOR.keys()
	ids.sort()
	for id in ids:
		var info: Dictionary = Config.DECOR[id]
		if info.place == "indoor" and str(info.get("art", "")) != "" and not info.get("reward", false) and test.call(str(id), info): return str(id)
	return ""


## 在前屋起居室里从左上往右下找第一块摆得下的地方。
func put(id: String, dir: String = "down", area_rect: Rect2i = Rect2i(4, 13, 15, 8)) -> Rect2i:
	for y in range(area_rect.position.y, area_rect.end.y):
		for x in range(area_rect.position.x, area_rect.end.x):
			var args := {"item_id": id, "x": x, "y": y}
			if dir != "down": args.dir = dir
			if s.command("decor_place", args).get("ok", false):
				farm._sync_view()
				var value := id if dir == "down" else id + "@" + dir
				print("CMD 摆 ", id, "（", Config.DECOR[id].name, "，", Config.decor_kind(value), "）在 ", x, ",", y)
				return Rect2i(Vector2i(x, y), Config.decor_size(value))
	print("CHECK 摆不下 ", id)
	return Rect2i()


func furniture() -> void:
	var bed := pick(func(id, i): return Config.is_bed(id) and int(i.get("dirs", 1)) >= 4)
	var table := pick(func(id, i): return Config.decor_kind(id) == "surface" and i.size == [2, 1])
	var small := pick(func(id, i): return Config.decor_kind(id) == "top")
	var rug := pick(func(id, i): return Config.decor_kind(id) == "rug" and i.size[0] >= 2)
	var wall := pick(func(id, i): return Config.decor_kind(id) == "wall")
	var chair := pick(func(id, i): return not Config.is_bed(id) and int(i.get("dirs", 1)) >= 4)
	var tall := pick(func(id, i): return "书架" in str(i.name) or "衣柜" in str(i.name))
	var lamp := pick(func(id, i): return str(i.name).ends_with("灯") and Config.decor_kind(id) == "block")
	print("CHECK 挑的家具 ", [bed, table, small, rug, wall, chair, tall, lamp])
	var bag := {}
	for id in [bed, table, small, rug, wall, chair, tall, lamp]:
		if id != "": bag[id] = int(bag.get(id, 0)) + (2 if id in [chair, small] else 1)
	give(bag)
	enter_home()
	place("home", Vector2(10.5 * 16, 21.9 * 16))
	var rug_at := put(rug, "down", Rect2i(6, 15, 8, 5))
	var table_at := put(table, "down", Rect2i(rug_at.position.x, rug_at.position.y, 3, 3))
	if small != "" and table_at.has_area(): put(small, "down", table_at)
	if chair != "" and table_at.has_area():
		put(chair, "right", Rect2i(table_at.position.x - 1, table_at.position.y, 1, 2))
		put(chair, "left", Rect2i(table_at.end.x, table_at.position.y, 1, 2))
	if wall != "": put(wall, "down", Rect2i(4, 12, 14, 1))
	var tall_at := put(tall, "down", Rect2i(14, 13, 4, 4))
	put(lamp, "down", Rect2i(16, 17, 2, 3))
	put(bed, "left", Rect2i(4, 17, 6, 4))
	await shot("l3_furniture")
	# 人站在高家具后面（北边那格），看有没有被家具挡住
	if tall_at.has_area():
		place("home", Vector2((tall_at.position.x + tall_at.size.x / 2.0) * 16, tall_at.position.y * 16 - 1))
		await shot("l3_behind_tall")
	# 人站在桌子后面
	if table_at.has_area():
		place("home", Vector2((table_at.position.x + 0.5) * 16, table_at.position.y * 16 - 1))
		await shot("l3_behind_table")
	# 菜单：站在起居室朝左
	place("home", Vector2(10.5 * 16, 21.9 * 16))
	farm.player.facing = Vector2.LEFT
	farm.show_decor()
	await shot("l3_decor_menu")
	farm._close_modal()
	# 拿在手上摆（2026-11-11）：面前绿框能摆；对着墙红框不能摆
	give({"decor_plant": 1})
	place("home", Vector2(9.5 * 16, 18.9 * 16))
	farm.player.facing = Vector2.DOWN
	farm._decor_hold_start("decor_plant")
	farm._update_decor_hold()
	await shot("hold_green")
	place("home", Vector2(9.5 * 16, 12.9 * 16))
	farm.player.facing = Vector2.UP
	farm._update_decor_hold()
	print("CHECK 对着墙 ", farm.decor_hold.get("error", ""))
	await shot("hold_red")
	farm._decor_cancel()
	# 存读档
	var file := "user://capture_home/home_check.json"
	var saved: Dictionary = s.save_game(file)
	var loaded = load("res://runtime/game_session.gd").new()
	loaded.configure_map("clear_farm")
	var ok: bool = saved.get("ok", false) and loaded.load_game(file).get("ok", false)
	print("CHECK 存读档家具一致 ", ok and loaded.view().decor == s.view().decor)


func spouse() -> void:
	for i in 3:
		place("farm", Map.SPAWN)
		run("sleep", {"expected_day": int(s.view().day)})
	var day := int(s.view().day)
	patch(func(doc):
		var n = doc.state.domains[s.NS].social.npcs["npc.kuno_saku"]
		n.merge({"points": 1400, "wishes": [1, 3, 5, 7, 9, 11, 13], "relationship": "married", "proposal_day": day - 3, "wedding_day": day}, true))
	print("CHECK 配偶房 ", s.view().get("spouse_room", []).map(func(p): return p.name))
	enter_home()
	place("home", Vector2(15.5 * 16, 7.9 * 16))
	await shot("spouse_kuno")
	# 站在配偶房摆设的位置上（摆设不挡路）
	var pieces: Array = s.view().get("spouse_room", [])
	if not pieces.is_empty():
		var r: Array = pieces[0].rect
		place("home", Vector2((r[0] + r[2] / 2.0) * 16, (r[1] + r[3]) * 16 - 2))
		print("CHECK 站在配偶摆设上 能站=", s.player_position.distance_to(Vector2((r[0] + r[2] / 2.0) * 16, (r[1] + r[3]) * 16 - 2)) < 1.0)
		await shot("spouse_overlap")


func greenhouse() -> void:
	var onion: String = "wild_onion"
	give({"wild_onion": 1, "wild_berry": 1, "mushroom": 1, Config.item_id_by_name("松茸"): 1, "corn_seed": 6, "iron_ore": 10, "wood": 100, "stone": 100})
	place("farm", Map.SPAWN)
	for item in ["wild_onion", "wild_berry", "mushroom", Config.item_id_by_name("松茸")]: run("naturalist_donate", {"item_id": item})
	run("naturalist_claim", {"chapter": "wild"})
	until(540)
	at_site("azhu_workshop")
	if not run("repair_greenhouse").get("ok", false):
		# 店主不在柜台时直接记成修好（只为看室内）
		var day := int(s.view().day)
		patch(func(doc): doc.state.domains[s.NS]["greenhouse"] = {"repaired_day": day})
	var door := ""
	var front := Vector2.ZERO
	for e in World.TileMaps.facts("farm").exits:
		if e.to == "greenhouse":
			door = e.name
			front = (Vector2(e.cells[0]) + Vector2(0.5, 1.5)) * 16
	place("farm", front)
	await shot("gh_door_outside")
	var r: Dictionary = s.travel_tile(door)
	farm.player.position = s.player_position
	farm._arrive(r); farm._sync_view(); farm._update_camera()
	await shot("gh_entry")
	var n := 0
	for y in range(Map.GREENHOUSE_TILES.position.y, Map.GREENHOUSE_TILES.end.y):
		for x in range(Map.GREENHOUSE_TILES.position.x, Map.GREENHOUSE_TILES.end.x):
			if n >= 6: break
			var plot := Map.plot_id(Vector2i(x, y))
			s._area = "greenhouse"
			s.set_player_position(Map.tile_center(Vector2i(x, y)))
			if s.command("till", {"plot_id": plot}).get("ok", false) and s.command("sow", {"plot_id": plot, "crop_id": "corn"}).get("ok", false): n += 1
	farm.player.position = s.player_position
	farm._sync_view(); farm._update_camera()
	print("CHECK 温室种下 ", n)
	await shot("gh_planted")


func villager_rooms() -> void:
	const TileMaps := preload("res://runtime/tile_maps.gd")
	var ids: Array = TileMaps.MAPS.keys().filter(func(id): return String(id).begins_with("room_") or String(id).begins_with("vacant_"))
	ids.sort()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir.path_join("room")))
	farm.player.visible = false
	until(600)
	for id in ids:
		var f: Dictionary = TileMaps.facts(id)
		var size: Vector2i = f.size
		var best := Vector2.ZERO
		var best_d := INF
		for y in size.y:
			for x in size.x:
				if f.blocked[y * size.x + x] == 1: continue
				var d := Vector2(x, y).distance_squared_to(Vector2(size) / 2.0)
				if d < best_d:
					best_d = d
					best = (Vector2(x, y) + Vector2(0.5, 0.9)) * 16.0
		s._area = id
		s.player_position = best
		farm.player.position = best
		farm._arrive({"ok": true, "area": id, "position": best})
		farm._sync_view()
		farm.player.visible = false
		farm._update_camera()
		await shot("room/" + id)


func barns() -> void:
	give({"hay": 4, "wood": 400, "stone": 400}, 0)
	until(560)
	at_site("suhe_ranch")
	run("animal_buy", {"species": "chicken"})
	run("animal_buy", {"species": "cow"})
	var rect: Rect2 = Map.pen_rect()
	place("farm", Vector2(rect.get_center().x, rect.end.y + 24))
	await shot("pen_outside")
	farm._enter_room(s.enter_barn())
	farm._update_camera()
	await shot("barn")
	at_site("azhu_workshop")
	run("expand_barn")
	place("farm", Vector2(rect.get_center().x, rect.end.y + 24))
	farm._enter_room(s.enter_barn())
	farm._update_camera()
	await shot("barn_big")


## 虫箱镜头验收：只替换截图用的视图投影，不写存档和玩法状态。
## -- mode=insect_box_zoom out=res://reports/insect_box_layout_20261117/
func insect_box_zoom() -> void:
	root.size = Vector2i(1280, 720)
	farm.set_process(false)
	farm.story_check = false
	farm.settings.set_value("insect_look", "real") # 只改截图进程内的设置，不保存偏好
	farm._close_modal()
	farm.state = farm.state.duplicate(true)
	farm.state.insect_boxes = []
	farm.state.insect_cage = {}
	farm.state.insects = []
	var names := ["独角仙", "锹形虫", "瓢虫", "天牛"]
	for tier in ["s", "m", "l"]:
		var box := {"id": "capture:" + tier, "kind": "kuchiki", "tier": tier, "area": "home", "name": "朽木箱", "capacity": {"s": 8, "m": 16, "l": 30}[tier], "insect_ids": []}
		var count: int = {"s": 4, "m": 8, "l": 16}[tier]
		for i in count:
			var id := "capture:%s:%d" % [tier, i]
			farm.state.insects.append({"id": id, "name": names[i % names.size()]})
			box.insect_ids.append(id)
		farm.state.insect_boxes.append(box)
	farm.show_insect_box("capture:s")
	await _frames(2)
	var view = farm.insect_box_view
	view.set_process(false)
	for tier in ["s", "m", "l"]:
		view._jump(view.group.find("capture:" + tier))
		var columns: int = 2 if tier == "s" else 4
		var rows: int = 4 if tier == "l" else 2
		for i in columns * rows:
			var bug: Dictionary = view.bugs["capture:%s:%d" % [tier, i]]
			bug.pos = view._inner().position + view._inner().size * Vector2((i % columns + 0.5) / columns, (floori(float(i) / columns) + 0.5) / rows)
			bug.node.position = bug.pos
			bug.node.rotation = -0.4 + (i % 4) * 0.35
		view.show_all()
		await shot({"s": "小箱_整箱", "m": "中箱_整箱", "l": "大箱_整箱"}[tier])
		print("虫箱镜头：档次=", tier, " 世界=", view.world, " 最小=", view.min_zoom(), " 最大=", view.max_zoom(), " 地面=", view.bg.ground_mode, " 摆件=", view.bg.placements.size())
	view.set_view(view.max_zoom(), view.bugs["capture:l:10"].pos)
	await shot("大箱_下半部放大")

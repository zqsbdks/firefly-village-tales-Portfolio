extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 固定大障碍（用户 2026-11-16 定工具五级、每级一样新东西）：布局 JSON 的 big_obstacles 摆在野外图块地图上，挡路，
## 按总表每级要敲几下用斧头、镐子打开，等级不够弹回，开了存档记住、不再刷、掉落落地。
const WorldObjects = preload("res://runtime/world_objects.gd")
const TileMapsReg = preload("res://runtime/tile_maps.gd")

const PLACED = {"cicada_forest": "boulder", "cedar_forest": "ancient_root", "aoba_gorge": "obsidian_boulder", "misake": "thunder_log", "star_crater": "meteorite"}


## 开箱时站的格（布局 chest.stand，选址脚本写的）。
func _stand(area: String, b: Dictionary) -> Vector2i:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % area))
	var st: Array = d.big_obstacles[0].chest.stand
	return Vector2i(int(st[0]), int(st[1]))


## 从 start 出发、在 start 周围 20 格里走得到哪些格（洪水填充，按 World.walkable）。
func _reach(area: String, start: Vector2i, big_cleared: Array) -> Dictionary:
	var seen := {start: true}
	var todo := [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + step
			if seen.has(n) or absi(n.x - start.x) > 20 or absi(n.y - start.y) > 20: continue
			if not World.walkable(area, Vector2(n) * 16.0 + Vector2(8, 8), {}, [], [], big_cleared): continue
			seen[n] = true
			todo.append(n)
	return seen


func test_placed() -> void:
	var kinds = {}
	for area in PLACED:
		var list: Array = World.big_obstacles(area)
		check(not list.is_empty(), "%s 摆了大障碍" % area)
		for b in list:
			kinds[str(b.kind)] = true
			check(str(b.kind) == PLACED[area], "%s 摆的是 %s" % [area, PLACED[area]])
			for c in b.cells:
				var at := Vector2(c) * 16.0 + Vector2(8, 8)
				check(TileMapsReg.walkable(area, at), "%s 的 %s 摆在能走的地上 %s" % [area, b.id, c])
				check(not World.walkable(area, at), "%s 没打开时挡路 %s" % [b.id, c])
				check(World.walkable(area, at, {}, [], [], [str(b.id)]), "%s 打开以后能走 %s" % [b.id, c])
			var below = World.big_foot(b) + Vector2(0, 10)
			check(TileMapsReg.walkable(area, below), "%s 前面站得住人" % b.id)
			# 小角落：围墙、宝箱摆在能走的地上、一直挡路；障碍没打开时从外面走不进去，打开后走得到宝箱跟前
			check(not b.walls.is_empty() and not b.chest.is_empty(), "%s 补了围挡、里面有旧宝箱" % b.id)
			var on_ground := 0
			for w in b.walls:
				var wat := Vector2(w.cell) * 16.0 + Vector2(8, 8)
				if TileMapsReg.walkable(area, wat): on_ground += 1
				check(not World.walkable(area, wat, {}, [], [], [str(b.id)]), "%s 的墙挡路 %s" % [b.id, w.cell])
			# 墙大多摆在空地上；个别角接上成图里本来就挡路的林子、石堆也行
			check(on_ground * 10 >= b.walls.size() * 8, "%s 的墙大多摆在空地上（%d/%d）" % [b.id, on_ground, b.walls.size()])
			var front := Vector2i((below / 16.0).floor())
			var inner: Vector2i = _stand(area, b)
			check(TileMapsReg.walkable(area, Vector2(inner) * 16.0 + Vector2(8, 8)), "%s 宝箱前那格在成图里能走" % b.id)
			check(not _reach(area, front, []).has(inner), "%s 没打开时绕不进角落" % b.id)
			check(_reach(area, front, [str(b.id)]).has(inner), "%s 打开后走得到宝箱跟前" % b.id)
	# 五级阶梯：铜镐大石头、金斧古根、金镐黑曜岩、铂斧神木、铂镐陨石都摆进了地图
	check(kinds.size() == 5, "五种新障碍都摆进地图：%s" % [kinds.keys()])
	check(WorldObjects.min_level("boulder") == 1 and WorldObjects.min_level("ancient_root") == 3 and WorldObjects.min_level("obsidian_boulder") == 3 and WorldObjects.min_level("thunder_log") == 4 and WorldObjects.min_level("meteorite") == 4, "门槛：铜、金、金、铂、铂")


func test_open() -> void:
	for kind in ["ancient_root", "meteorite"]:
		var area := "cedar_forest" if kind == "ancient_root" else "star_crater"
		var tool := "axe" if kind == "ancient_root" else "pickaxe"
		var other := "pickaxe" if tool == "axe" else "axe"
		var s = new_session()
		var b: Dictionary = World.big_obstacles(area)[0]
		goto(s, area, World.big_foot(b) + Vector2(0, 10))
		reject(s, "big_hit", {"id": str(b.id), "tool_id": other}, "%s 用错工具" % kind)
		var weak: Dictionary = s.command("big_hit", {"id": str(b.id), "tool_id": tool})
		check(not weak.get("ok", false) and str(weak.get("error", "")) == "tool_too_weak", "%s 普通工具打不动（弹回）" % kind)
		var top := 4
		set_tool_level(s, tool, top)
		var need := int(WorldObjects.hits(kind)[top])
		var stamina := int(s.view().stamina)
		var last := {}
		for i in need:
			last = run(s, "big_hit", {"id": str(b.id), "tool_id": tool})
			if i < need - 1: check(not last.result.big.cleared and int(last.result.big.strikes[0]) == i + 1 and int(last.result.big.strikes[1]) == need, "%s 第 %d 下还在，界面写 %s" % [kind, i + 1, last.result.big.strikes])
		check(last.result.big.cleared and str(b.id) in s.view().big_cleared, "%s 满级 %d 下打开" % [kind, need])
		check(int(s.view().stamina) == stamina - need * 2, "每下扣 2 体力")
		check(World.walkable(area, Vector2(b.cells[0]) * 16.0 + Vector2(8, 8), {}, [], [], s.view().big_cleared), "打开以后那几格能走")
		reject(s, "big_hit", {"id": str(b.id), "tool_id": tool}, "%s 打开过就没了" % kind)
		var before = s.ledger.resource_snapshot().slots.duplicate(true)
		s.pick_ground_drops()
		check(s.ledger.resource_snapshot().slots != before, "%s 掉的东西落在地上、走近捡得到" % kind)
		var path = temp_root + "/big_%s.json" % kind
		var loaded = Session.new(); loaded.configure_map("clear_farm")
		check(s.save_game(path).ok and loaded.load_game(path).ok and str(b.id) in loaded.view().big_cleared, "%s 打开过存档记住、不再刷" % kind)


func test_chest() -> void:
	var s = new_session()
	var b: Dictionary = World.big_obstacles("star_crater")[0]
	var inner := Vector2(_stand("star_crater", b)) * 16.0 + Vector2(8, 8)
	goto(s, "star_crater", World.big_foot(b) + Vector2(0, 10))
	reject(s, "nook_chest", {"id": str(b.id)}, "障碍没打开开不了宝箱")
	set_tool_level(s, "pickaxe", 4)
	for i in int(WorldObjects.hits("meteorite")[4]): run(s, "big_hit", {"id": str(b.id), "tool_id": "pickaxe"})
	goto(s, "star_crater", inner)
	var before = s.ledger.resource_snapshot().slots.duplicate(true)
	var opened = run(s, "nook_chest", {"id": str(b.id)})
	check(not opened.result.items.is_empty() and s.ledger.resource_snapshot().slots != before and str(b.id) in s.view().big_chests, "打开旧宝箱拿到东西：%s" % [opened.result.items])
	reject(s, "nook_chest", {"id": str(b.id)}, "旧宝箱只能开一次")
	var path = temp_root + "/big_chest.json"
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(path).ok and loaded.load_game(path).ok and str(b.id) in loaded.view().big_chests, "开过的宝箱存档记住")


func test_partial_save() -> void:
	var s = new_session()
	var b: Dictionary = World.big_obstacles("cicada_forest")[0]
	goto(s, "cicada_forest", World.big_foot(b) + Vector2(0, 10))
	set_tool_level(s, "pickaxe", 1)
	run(s, "big_hit", {"id": str(b.id), "tool_id": "pickaxe"})
	var dmg := int(s.view().big_damage.get(str(b.id), 0))
	check(dmg == WorldObjects.power_of(WorldObjects.hits("boulder"), 1), "铜镐敲大石头一下扣一份")
	var path = temp_root + "/big_partial.json"
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(path).ok and loaded.load_game(path).ok and int(loaded.view().big_damage.get(str(b.id), 0)) == dmg, "敲了一半存读档还在")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_placed(); test_open(); test_chest(); test_partial_save()
	print("Clear farm big obstacles: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

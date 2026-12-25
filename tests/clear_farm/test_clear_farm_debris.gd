extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 每天补杂物（2026-11-13，runtime/wild_debris.gd，说明 docs/gameplay/每天补杂物.md）：
## 农场每夜在空地上零星补杂草、小石头，有上限，不长在耕地、设备旁边，冬天不长草；野外在补杂物区补（地图会话标区，这里临时注入一块区测）；
## 同一个存档同一天结果固定，存读档不重刷；镰刀、镐子、斧头各打各的；高草割了留草茬，三天后原地长回。
const WildDebris = preload("res://runtime/wild_debris.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	create_timer(300.0).timeout.connect(func(): quit(124))
	test_farm_daily()
	test_hits()
	test_ground_drops()
	test_wild_zone()
	test_debris_sprites_catalog()
	test_farm_grass()
	print("Clear farm debris: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func sleep_days(s, n: int) -> void:
	for i in n:
		home(s)
		run(s, "sleep")


func farm_spots(s) -> Dictionary:
	var out := {}
	var all: Dictionary = s.view().get("debris", {})
	for key in all:
		if str(key).begins_with("farm|"): out[key] = all[key]
	return out


func test_farm_daily() -> void:
	var s = new_session()
	check(loose_farm_spots(farm_spots(s)).size() <= WildDebris.FARM_PER_NIGHT, "第 1 天最多补了一夜的杂物量")
	sleep_days(s, 6)
	var spots: Dictionary = farm_spots(s)
	var loose := loose_farm_spots(spots)
	check(loose.size() >= 4 and loose.size() <= WildDebris.FARM_CAP, "过了几夜农场空地上补了些杂物：%d 件" % loose.size())
	check(loose.all(func(r): return str(r.kind) in ["weeds", "pebble"]), "农场随机杂物仍是杂草和小石头")
	check(int(s._snapshot().get("debris", {}).get("day", 0)) == int(s.view().day) - 1, "睡觉那条命令是前一天的，新的一天还没写进存档")
	run(s, "tool_swing", {"tool_id": "hoe", "charge": 0, "empty": true})
	var snap: Dictionary = s._snapshot()
	check(int(snap.get("debris", {}).get("day", 0)) == int(s.view().day), "新的一天第一条命令把补好的写进存档")
	var after: Array = farm_spots(s).keys()
	var before: Array = spots.keys()
	after.sort()
	before.sort()
	check(after == before, "写进存档前后看到的一样（不重刷）")
	check(spots.keys().all(func(k): return not s._debris_blocked(snap, str(k))), "都不在耕地、设备、老障碍物旁边")
	# 同一天结果固定，存读档不重刷
	check(s._debris_now(snap, int(s.view().day)).spots == s._debris_now(snap, int(s.view().day)).spots, "同一天算两次一样")
	check(s.save_game(temp_root + "/debris.json").ok, "存档")
	var back = Session.new()
	back.configure_map("clear_farm")
	check(back.load_game(temp_root + "/debris.json").ok, "读档（杂物过得了存档核对）")
	var kinds := func(d: Dictionary) -> Dictionary:
		var o := {}
		for k in d: o[k] = str(d[k].kind)
		return o
	check(kinds.call(farm_spots(back)) == kinds.call(spots), "读档后杂物一样（位置、种类）")
	# 补满就不再补
	var full: Dictionary = WildDebris.advance({}, 200, "cap_test", func(_k): return false)
	var n := 0
	for key in full.spots:
		if str(key).begins_with("farm|"): n += 1
	check(n <= WildDebris.FARM_CAP, "补很多天也不超过上限：%d" % n)
	# 冬天（第 85～112 天）不长草
	var winter: Dictionary = WildDebris.advance({"day": 84, "spots": {}, "stubble": {}}, 100, "winter_test", func(_k): return false)
	check(not winter.spots.is_empty() and winter.spots.values().all(func(r): return not str(r.kind) in WildDebris.GRASS), "冬天只补小石头这类，不长草")
	# 旧档没有 debris 字段：照样能读、从空开始
	check(WildDebris.valid({"day": 3, "spots": {}, "stubble": {}}, 3) and not WildDebris.valid({"day": 9, "spots": {}}, 3), "存档核对认得对错")

func loose_farm_spots(spots: Dictionary) -> Array:
	return spots.values().filter(func(row): return not str(row.kind) in [WildDebris.PASTURE,"tallgrass"])


func test_farm_grass() -> void:
	var s = new_session()
	var spots := farm_spots(s)
	var grown := spots.keys().filter(func(key): return spots[key].kind == WildDebris.PASTURE)
	check(grown.size()==24, "新局在牧棚前有 24 丛实物牧草，实际 %d 丛" % grown.size())
	if grown.is_empty(): return
	var day := 1
	var ready: Dictionary = s._debris_now(s._snapshot(),day)
	var fed := WildDebris.graze(ready,day,["animal_1","animal_2"])
	check(fed.size()==2 and ready.pasture_stubble.size()==2 and grown.all(func(key): return ready.spots.has(key) != ready.pasture_stubble.has(key)), "每兽扣一丛且留下独立再生记录")
	var after_two := WildDebris.advance(ready,3,"pasture",func(_key): return false,Callable(),[],true)
	var after_three := WildDebris.advance(after_two,4,"pasture",func(_key): return false,Callable(),[],true)
	check(after_two.pasture_stubble.size()==2 and ready.pasture_stubble.keys().all(func(key): return after_three.spots.get(key,{}).get("kind") == WildDebris.PASTURE), "吃过的草在第三晚原地长回")
	ready.day=84
	for key in ready.pasture_stubble: ready.pasture_stubble[key]=84
	var frost := WildDebris.advance(ready,90,"pasture",func(_key): return false,Callable(),[],true)
	check(frost.pasture_stubble.size()==2 and WildDebris.graze(frost,90,["animal_3"]).is_empty(), "冬季停长且牧草不供食")
	var source := Vector2i(70,35)
	var target := WildDebris.key_of("farm",source+Vector2i.RIGHT)
	var st := {"day":1,"spots":{},"stubble":{},"pasture_stubble":{}}
	var first := ""
	for i in 150:
		var candidate := "spread-%d" % i
		if WildDebris._hash("%s|grass|2|%s" % [candidate,target]) % 100 < WildDebris.GRASS_SPREAD_PERCENT:
			first=candidate
			break
	check(not first.is_empty(), "找到决定性蔓延测试种子")
	var run_spread := WildDebris.advance(st,2,first,func(key): return key!=target,Callable(),[[source,"tallgrass"],[source+Vector2i(2,0),"tallgrass"]],true)
	check(run_spread.spots.size()==1 and run_spread.spots.get(target,{}).get("kind")=="tallgrass", "两个邻居只对同一个空格生成一丛")
	var occupied := WildDebris.advance(st,2,first,func(_key): return true,Callable(),[[source,"tallgrass"]],true)
	check(not occupied.spots.has(target), "占用格不能蔓延")
	var tile: Vector2i=WildDebris.parse_key(str(grown[0])).cell
	goto(s,"farm",Map.tile_center(tile))
	var cut: Dictionary=run(s,"debris_hit",{"key":grown[0],"tool_id":"tool_05_1"}).get("result",{})
	check(cut.get("debris",{}).get("rewards",[]).any(func(item): return item.id=="hay" and int(item.quantity)==1), "割成熟牧草掉一份干草")


func find_spot(s, kind: String) -> String:
	for key in farm_spots(s):
		if str(farm_spots(s)[key].kind) == kind: return str(key)
	return ""


func test_hits() -> void:
	var s = new_session()
	sleep_days(s, 10)
	var pebble: String = find_spot(s, "pebble")
	var weed: String = find_spot(s, "weeds")
	check(pebble != "" and weed != "", "农场上有小石头和杂草")
	if pebble == "" or weed == "": return
	at(s, WildDebris.parse_key(pebble).cell)
	reject(s, "debris_hit", {"key": pebble, "tool_id": "axe"}, "斧头敲小石头")
	var stone: int = s._quantity("stone")
	run(s, "debris_hit", {"key": pebble, "tool_id": "pickaxe"})
	var piles: Array = s.view().ground_drops
	check(s._quantity("stone") == stone and piles.size() == 1, "工具打掉的先掉在地上（2026-11-14 照星露谷）")
	var dropped := int(piles[0].quantity) if piles.size() == 1 else 0
	check(s.pick_ground_drops().get("ok", false), "走近捡起地上的掉落物")
	check(dropped in [1,2,3] and s._quantity("stone") == stone + dropped and not farm_spots(s).has(pebble), "镐子敲碎小石头，地上掉的 1～3 块石头如数入包")
	reject(s, "debris_hit", {"key": pebble, "tool_id": "pickaxe"}, "敲过的再敲")
	at(s, WildDebris.parse_key(weed).cell)
	var stamina: float = float(s.view().stamina)
	var r: Dictionary = run(s, "debris_hit", {"key": weed, "tool_id": "tool_05_1"})
	check(is_equal_approx(stamina - float(s.view().stamina), 1.0), "镰刀割杂草 1 点体力")
	check(r.get("result", {}).get("items", []).all(func(it): return str(it.id) == "fiber" and int(it.quantity) <= 1), "杂草掉纤维 0～1")
	goto(s, "farm", Map.SPAWN)
	var far: String = find_spot(s, "weeds")
	if far != "" and s.player_position.distance_to(Vector2(WildDebris.parse_key(far).cell) * 16.0) > 60: reject(s, "debris_hit", {"key": far, "tool_id": "tool_05_1"}, "离太远")


## 地上的掉落物（2026-11-14 照星露谷）：工具打掉的先落地，存读档还在，够不着不能捡，过夜没捡的消失。
func test_ground_drops() -> void:
	var s = new_session()
	sleep_days(s, 10)
	var pebble: String = find_spot(s, "pebble")
	check(pebble != "", "掉落：农场上有小石头")
	if pebble == "": return
	at(s, WildDebris.parse_key(pebble).cell)
	run(s, "debris_hit", {"key": pebble, "tool_id": "pickaxe"})
	var drops: Array = s.view().ground_drops
	check(drops.size() == 1 and str(drops[0].item) == "stone" and str(drops[0].area) == "farm", "掉落：石头落在地上")
	check(s.save_game(temp_root + "/drops.json").ok, "掉落：存档")
	var back = Session.new()
	back.configure_map("clear_farm")
	check(back.load_game(temp_root + "/drops.json").ok and back.view().ground_drops.size() == 1, "掉落：读档后还在地上")
	goto(back, "farm", Map.SPAWN)
	if back.player_position.distance_to(Vector2(float(drops[0].x), float(drops[0].y))) > 60.0:
		check(back.command("drops_pick", {"ids": [str(drops[0].id)]}).get("error", "") == "drop_out_of_reach", "掉落：离太远捡不到")
	check(back.command("drops_pick", {"ids": ["d_none"]}).get("ok", true) == false, "掉落：没有的编号捡不到")
	sleep_days(s, 1)
	check(s.view().ground_drops.is_empty(), "掉落：过夜没捡的消失")


## 野外：临时给蝉时雨森林标一块补杂物区（地图会话标好以前用），看补的位置和高草的草茬。
func test_wild_zone() -> void:
	var area := "cicada_forest"
	var layout: Dictionary = WildDebris._layout(area).duplicate(true)
	var rows: Array = layout.get("rows", [])
	check(not rows.is_empty(), "蝉时雨森林有布局")
	layout["debris_zones"] = [{"kind": "land", "rect": [0, 0, str(rows[0]).length(), rows.size()]}]
	WildDebris._layouts[area] = layout
	WildDebris._cells.erase(area)
	WildDebris._areas.clear()
	var cells: Array = WildDebris.cells(area).get("land", [])
	check(cells.size() > 30 and area in WildDebris.areas(), "补杂物区筛出能补的格：%d" % cells.size())
	check(cells.all(func(c): return World.walkable(area, Vector2(c) * 16.0 + Vector2(8, 8)) and not WildDebris._cell_name(area, c).contains("路")), "只补能走、不是路的格")
	var st: Dictionary = WildDebris.advance({}, 20, "wild_test", func(_k): return false)
	var mine: Array = st.spots.keys().filter(func(k): return str(k).begins_with(area + "|"))
	check(mine.size() > 0 and mine.size() <= WildDebris.cap(area), "野外补了 %d 件，上限 %d" % [mine.size(), WildDebris.cap(area)])
	# 高草割了留草茬，三天后长回
	var s = new_session()
	var tall := ""
	for d in range(2, 40):
		var probe: Dictionary = WildDebris.advance({}, d, s._save_id, func(_k): return false)
		for key in probe.spots:
			if str(key).begins_with(area + "|") and str(probe.spots[key].kind) == "tallgrass": tall = str(key)
		if tall != "":
			sleep_days(s, d - int(s.view().day))
			break
	check(tall != "" and s.view().get("debris", {}).has(tall), "蝉时雨森林长出了高草")
	if tall == "": return _restore(area)
	var cell: Vector2i = WildDebris.parse_key(tall).cell
	goto(s, area, Vector2(cell) * 16.0 + Vector2(8, 8))
	reject(s, "debris_hit", {"key": tall, "tool_id": "axe"}, "斧头砍高草")
	var r: Dictionary = run(s, "debris_hit", {"key": tall, "tool_id": "tool_05_1"})
	check(r.get("result", {}).get("debris", {}).get("stubble", false) and s.view().get("debris_stubble", {}).has(tall), "割了留草茬")
	check(r.get("result", {}).get("items", []).all(func(it): return str(it.id) == "fiber" and int(it.quantity) >= 1 and int(it.quantity) <= 3), "高草掉纤维 1～3")
	var day: int = int(s.view().day)
	var later: Dictionary = s._debris_now(s._snapshot(), day + WildDebris.STUBBLE_DAYS)
	check(later.spots.has(tall) and str(later.spots[tall].kind) == "tallgrass", "%d 天后原地长回高草" % WildDebris.STUBBLE_DAYS)
	_restore(area)


func _restore(area: String) -> void:
	WildDebris._layouts.erase(area)
	WildDebris._cells.erase(area)
	WildDebris._areas.clear()


func test_debris_sprites_catalog() -> void:
	var cat_raw = JSON.parse_string(FileAccess.get_file_as_string("res://assets/clear_farm/standard_v1/catalog.json"))
	var assets: Dictionary = cat_raw.get("assets", {}) if cat_raw is Dictionary else {}
	check(not assets.is_empty(), "读到 standard_v1 catalog.json")
	for kind in WildDebris.KINDS:
		for art in WildDebris.KINDS[kind].get("art", []):
			check(assets.has(str(art)), "杂物 %s 的基础图 %s 在图库里" % [kind, art])
	for extra in ["pebble_beach", "pebble_beach_winter", "pebble_cave", "pebble_cave_2", "pebble_winter", "pebble_2_winter", "stubble", "stubble_winter"]:
		check(assets.has(extra), "杂物变体图 %s 在图库里" % extra)
	for area in WildDebris.areas():
		check(not WildDebris.cells(area).is_empty(), "补杂物地点 %s 有可补格子" % area)

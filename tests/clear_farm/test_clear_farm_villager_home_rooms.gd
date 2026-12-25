extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 村民在家按房间活动测试（2026-11-18）：
## 抽查几户在早饭做饭、早饭、晚饭、晚上看电视、睡前浴室、孩子自己房间各在哪个房间，
## 并验证全村 21 户点位可达、同户人不挤在同一格、无对应家具则跳过、出门/约会/节日不受影响。
const Villagers = preload("res://runtime/villagers.gd")
const VillagerHome = preload("res://runtime/villager_home.gd")
const Routes = preload("res://runtime/villager_routes.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("_run_all")


func _run_all() -> void:
	test_matsubara_household()
	test_mayor_household()
	test_skip_missing_furniture()
	test_no_overlap_and_reachable()
	test_schedule_invariants()
	print("Clear farm villager home rooms: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _ctx(minute: float, day := 1, festival := "", appointments := {}, weather := "sun") -> Dictionary:
	return {"day": day, "minute": minute, "season": "spring", "weather": weather,
		"festival": festival, "appointments": appointments}


func _who(v: Villagers, id: String, minute: float, day := 1, festival := "", appointments := {}, weather := "sun") -> Dictionary:
	var res: Dictionary = v.view(_ctx(minute, day, festival, appointments, weather))
	for c in res.characters:
		if str(c.id) == id: return c
	return {}


## 1. 松原家（杂货店：有灶台、饭桌、电视、洗手间、孩子叶太在二楼房间）
func test_matsubara_household() -> void:
	var v := Villagers.new()
	check(v.configure().ok, "村民系统初始化")
	# 早上做早饭（6:40 = 400）
	var noriko_cook := _who(v, "npc.matsubara_noriko", 400.0)
	check(str(noriko_cook.location_id) == "room_grocery/灶台前" and str(noriko_cook.activity) == "做早饭",
		"松原纪子 6:40 在灶台前做早饭（%s / %s）" % [noriko_cook.location_id, noriko_cook.activity])
	var yota_morning := _who(v, "npc.matsubara_yota", 400.0)
	check(str(yota_morning.area) == "room_grocery_2f" and str(yota_morning.location_id).contains("房间·"),
		"松原叶太 6:40 在二楼自己房间（%s）" % yota_morning.location_id)

	# 早饭（7:15 = 435）：家人在饭桌坐下吃早饭
	var kosuke_bf := _who(v, "npc.matsubara_kosuke", 435.0)
	var noriko_bf := _who(v, "npc.matsubara_noriko", 435.0)
	check(str(kosuke_bf.location_id).begins_with("room_grocery/饭桌") and str(kosuke_bf.stance) == "sit",
		"松原恒介 7:15 坐在饭桌吃早饭（%s, stance=%s）" % [kosuke_bf.location_id, kosuke_bf.stance])
	check(str(noriko_bf.location_id).begins_with("room_grocery/饭桌") and str(noriko_bf.stance) == "sit",
		"松原纪子 7:15 坐在饭桌吃早饭（%s, stance=%s）" % [noriko_bf.location_id, noriko_bf.stance])
	check(kosuke_bf.position != noriko_bf.position, "夫妻早饭不挤在同一个点位")

	# 孩子雨天放学在家（15:30 = 930）在自己房间玩
	var yota_pm := _who(v, "npc.matsubara_yota", 930.0, 1, "", {}, "rain")
	check(str(yota_pm.area) == "room_grocery_2f" and str(yota_pm.location_id).contains("房间·松原叶太"),
		"松原叶太放学后在自己房间待着（%s）" % yota_pm.location_id)

	# 晚饭（18:20 = 1100）
	var yota_din := _who(v, "npc.matsubara_yota", 1100.0)
	check(str(yota_din.location_id).begins_with("room_grocery/饭桌") and str(yota_din.activity) == "吃晚饭",
		"松原叶太 18:20 在饭桌吃晚饭（%s）" % yota_din.location_id)

	# 晚上看电视（19:15 = 1155，纪子在家看电视）
	var noriko_tv := _who(v, "npc.matsubara_noriko", 1155.0)
	check(str(noriko_tv.location_id).begins_with("room_grocery/看电视") or str(noriko_tv.location_id).begins_with("room_grocery/客厅座位"),
		"松原纪子 19:15 在客厅看电视（%s）" % noriko_tv.location_id)

	# 睡前浴室：叶太 20:00 睡，19:45 去浴室；大人 22:00 睡，睡前错开去浴室
	# 2026-11-22 新稿日程睡觉时刻变了：洗漱按各人睡前往前推，在睡前两小时里找。
	var yota_bath := _bath_minutes(v, "npc.matsubara_yota", "room_grocery/浴室")
	check(not yota_bath.is_empty(), "松原叶太睡前去浴室洗漱（%s）" % str(yota_bath))


## 2. 藤野家（村长家：有灶台、饭桌、电视+客厅椅、浴缸/洗手间）
func test_mayor_household() -> void:
	var v := Villagers.new()
	v.configure()
	# 早饭 7:15
	var sohei_bf := _who(v, "npc.fujino_sohei", 435.0)
	var harue_bf := _who(v, "npc.fujino_harue", 435.0)
	check(str(sohei_bf.location_id).begins_with("room_mayor/饭桌座位") and str(sohei_bf.stance) == "sit",
		"藤野宗平 7:15 坐饭桌吃早饭（%s）" % sohei_bf.location_id)
	check(str(harue_bf.location_id).begins_with("room_mayor/饭桌座位") and str(harue_bf.stance) == "sit",
		"藤野春枝 7:15 坐饭桌吃早饭（%s）" % harue_bf.location_id)
	# 晚饭 18:20
	var sohei_din := _who(v, "npc.fujino_sohei", 1100.0)
	check(str(sohei_din.location_id).begins_with("room_mayor/饭桌座位"), "藤野宗平 18:20 在饭桌吃晚饭")
	# 晚上 19:30（1170）看电视（坐沙发/椅子）
	var sohei_tv := _who(v, "npc.fujino_sohei", 1170.0)
	check((str(sohei_tv.location_id).begins_with("room_mayor/客厅座位") or str(sohei_tv.location_id) == "room_mayor/看电视")
		and str(sohei_tv.activity) == "看电视",
		"藤野宗平 19:30 在客厅看电视（%s）" % sohei_tv.location_id)
	# 睡前错开进浴室（藤野夫妻 21:00=1260 睡，20:20~20:40 与 20:40~21:00 错开洗漱）
	var s_bath := _bath_minutes(v, "npc.fujino_sohei", "room_mayor/浴室")
	var h_bath := _bath_minutes(v, "npc.fujino_harue", "room_mayor/浴室")
	check(not s_bath.is_empty() and not h_bath.is_empty() and not s_bath.any(func(m): return m in h_bath), "藤野夫妻睡前错开各自去一次浴室（%s / %s）" % [s_bath, h_bath])


## 睡前两小时里，这人在自家浴室洗漱的分钟（每 5 分钟看一次）。
func _bath_minutes(v: Villagers, id: String, place: String) -> Array:
	var sleep := int(Villagers.person(id).sleep)
	var out := []
	for m in range(sleep - 120, sleep, 5):
		var c := _who(v, id, float(m))
		if str(c.get("location_id", "")) == place and str(c.get("activity", "")) == "洗漱": out.append(m)
	return out


## 3. 家里没有的跳过（朝仓家无电视、久野家无饭桌无电视）
func test_skip_missing_furniture() -> void:
	var v := Villagers.new()
	v.configure()
	var masaomi_eve := _who(v, "npc.asakura_masaomi", 1155.0)
	check(str(masaomi_eve.location_id) == "room_asakura/家里" and str(masaomi_eve.activity) != "看电视",
		"朝仓家没有电视：19:15 跳过看电视（%s / %s）" % [masaomi_eve.location_id, masaomi_eve.activity])
	var kuno_din := _who(v, "npc.kuno_saku", 1100.0, 2)
	check(str(kuno_din.location_id) == "room_kuno/家里",
		"久野家没有饭桌：18:20 跳过饭桌（%s）" % kuno_din.location_id)
	var kuno_tv := _who(v, "npc.kuno_saku", 1155.0, 2)
	check(str(kuno_tv.location_id) == "room_kuno/家里",
		"久野家没有电视：19:15 跳过看电视（%s）" % kuno_tv.location_id)


## 4. 全村 21 户：所有生成点位可走、不挤在同一格
func test_no_overlap_and_reachable() -> void:
	var v := Villagers.new()
	v.configure()
	for m in [400.0, 435.0, 1100.0, 1155.0, 1300.0]:
		var res: Dictionary = v.view(_ctx(m))
		var seen := {}
		for c in res.characters:
			if bool(c.walking) or str(c.area) == "": continue
			var pos := Vector2(float(c.position[0]), float(c.position[1]))
			check(Routes.walkable(str(c.area), pos), "%.0f 分钟 %s 在 %s 站位可走" % [m, c.id, c.location_id])
			if str(c.area).begins_with("room_"):
				var cell := Vector2i((pos / 16.0).floor())
				var key := "%s|%d,%d" % [c.area, cell.x, cell.y]
				check(not seen.has(key), "%.0f 分钟 %s 与别人(%s)不挤在同一格 %s" % [m, c.id, seen.get(key, ""), key])
				seen[key] = str(c.id)


## 5. 不改出门时刻、不影响约会和节日
func test_schedule_invariants() -> void:
	var v := Villagers.new()
	v.configure()
	# 9:00（540）上班时间，松原恒介必须在店里柜台后
	var kosuke_work := _who(v, "npc.matsubara_kosuke", 540.0)
	check(str(kosuke_work.location_id) == "room_grocery/柜台后" and not bool(kosuke_work.walking),
		"9:00 松原恒介准时站在杂货店柜台后（%s）" % kosuke_work.location_id)
	# 约会不受影响
	var ap := {"npc.asakura_chinatsu": {"from": 1080, "to": 1200, "place": "sakurazaka/公园"}}
	var chinatsu_date := _who(v, "npc.asakura_chinatsu", 1100.0, 1, "", ap)
	check(str(chinatsu_date.location_id) == "sakurazaka/公园" and str(chinatsu_date.activity) == "赴约",
		"约会行程不受在家细分影响（%s / %s）" % [chinatsu_date.location_id, chinatsu_date.activity])
	# 节日不受影响（春 13 日赏花祭）
	var fest := Villagers.festival_on("spring", 13)
	if fest != "":
		var kosuke_fest := _who(v, "npc.matsubara_kosuke", 660.0, 13, fest)
		check(str(kosuke_fest.activity) == Villagers.FESTIVAL_ACT,
			"节日行程不受在家细分影响（%s）" % kosuke_fest.activity)

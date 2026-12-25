extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 开局与玩法解锁·野外两项（2026-11-12，docs/gameplay/开局与玩法解锁.md）：
## ① 开局没有钓竿，第 2 天起第一次到滨野渔具摊（营业、滨野庄吉在柜台），他送竹竿和 5 个鱼饵，只给一次，读档后不能再领；
## ② 镰刀 tool_05_1 只割杂草、草丛、树苗，每次 1 点体力；石头、树割不了（地图上还没有杂草，先核对规则）。


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	old_start_kit = false
	call_deferred("_run_all")


func _run_all() -> void:
	test_rod_gift()
	test_sickle()
	print("Clear farm rod gift: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func wait_keeper(s) -> void:
	for i in 90:
		if s._keeper_here("laozhou_fishing"): break
		s.advance_time(15.0, false)
	check(s._keeper_here("laozhou_fishing"), "滨野庄吉到摊上了（%d 分）" % int(s.view().minute))


func test_rod_gift() -> void:
	var s = new_session()
	check(s._quantity("rod") == 0 and s._quantity("bait") == 0, "开局没有钓竿和鱼饵")
	check(not s.rod_gift_ready(), "第 1 天渔具摊还不送竿")
	at_site(s, "laozhou_fishing")
	wait_keeper(s)
	reject(s, "rod_gift", {}, "第 1 天领竿")
	home(s)
	run(s, "sleep")
	check(s.rod_gift_ready(), "第 2 天渔具摊出“打招呼”")
	reject(s, "rod_gift", {}, "不在渔具摊领竿")
	at_site(s, "laozhou_fishing")
	# 非营业天气不可领取；等实际开摊日的第一分钟再领。
	for day in 14:
		var stall: Dictionary = s.merchants_view().filter(func(m): return m.id=="laozhou_fishing")[0]
		if stall.available: break
		reject(s, "rod_gift", {}, "摊位休息领不了竿")
		home(s)
		run(s, "sleep")
		at_site(s, "laozhou_fishing")
	check(int(s.view().minute)==360 and s._keeper_here("laozhou_fishing"), "开摊日六点已有人可领竿")
	var got := run(s, "rod_gift")
	check(s._quantity("rod") == 1 and s._quantity("bait") == 5, "收到竹竿和 5 个鱼饵：竿 %d 饵 %d" % [s._quantity("rod"), s._quantity("bait")])
	check(str(got.get("result", {}).get("rod_gift", {}).get("npc", "")) == "滨野庄吉", "是滨野庄吉送的")
	check(not s.rod_gift_ready(), "送过以后不再出“打招呼”")
	reject(s, "rod_gift", {}, "第二次领竿")
	check(s.save_game(temp_root + "/rod_gift.json").ok, "存档")
	var back = Session.new()
	back.configure_map("clear_farm")
	check(back.load_game(temp_root + "/rod_gift.json").ok, "读档（送竿记录和获得记录对得上）")
	at_site(back, "laozhou_fishing")
	check(not back.rod_gift_ready(), "读档后也不再送")
	reject(back, "rod_gift", {}, "读档后再领竿")


func test_sickle() -> void:
	# 镰刀规则：割杂草、高草（原来开局的草丛）、树苗，1 点体力。
	check(Map.tool_fits("weeds", "tool_05_1") and Map.tool_fits("tallgrass", "tool_05_1"), "镰刀能割杂草、高草")
	check(not Map.tool_fits("pebble", "tool_05_1") and not Map.tool_fits("oak", "tool_05_1"), "镰刀割不了石头、树")
	check(int(Map.TOOL_STAMINA.get("tool_05_1", 0)) == 1, "镰刀每次 1 点体力")
	# 新农场开局杂物（地图会话 7cf206638）：游戏界面开局才摆上，测试这里打开，割完关掉。
	Map.use_farm_debris(true)
	var objects = Map.objects()
	var weed := Vector2i(-1, -1)
	for tile in objects:
		if objects[tile].kind in ["weeds", "tallgrass"]:
			weed = tile
			break
	var s = new_session()
	check(weed.x >= 0, "新农场开局有杂草、草丛")
	if weed.x < 0:
		Map.use_farm_debris(false)
		reject(s, "clear_obstacle", {"plot_id": at(s, Vector2i(10, 10)), "tool_id": "tool_05_1"}, "面前没有杂草时镰刀")
		return
	var stamina := float(s.view().stamina)
	var cut := run(s, "clear_obstacle", {"plot_id": at(s, weed), "tool_id": "tool_05_1"})
	check(bool(cut.get("result", {}).get("clearing", {}).get("cleared", false)), "镰刀一下割掉杂草")
	check(is_equal_approx(stamina - float(s.view().stamina), 1.0), "割一下 1 点体力")
	var got: Array = cut.get("result", {}).get("clearing", {}).get("rewards", [])
	check(got.all(func(it): return str(it.id) == "fiber" and int(it.quantity) <= 1), "割杂草只出纤维 0～1：%s" % [got])
	var rock := Vector2i(-1, -1)
	for tile in objects:
		if objects[tile].kind == "pebble":
			rock = tile
			break
	if rock.x >= 0: reject(s, "clear_obstacle", {"plot_id": at(s, rock), "tool_id": "tool_05_1"}, "镰刀割石头")
	Map.use_farm_debris(false)

extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 捉虫玩法解锁（2026-11-12 主管定，docs/gameplay/开局与玩法解锁.md 第三节“捉虫”“没网之前”“虫包、虫箱”“饲养箱、繁殖”）：
## 第一次在斗虫用品店见到榊怜司（营业时间、他在柜台）送捕虫网、一只 1 级瓢虫，同时给捉虫套件（存档 insect_kit，只给一次）；
## 没网之前翻石块、摇树这些只掉东西不出虫，草丛里的虫捉不了；捉虫解锁前买不了虫包、做不了饲养箱。
## 主线会话改开局（不再给捕虫网）之前，这里用背包夹具把网拿掉，造出“没网”的开局。
const UnlockLife = preload("res://runtime/game_insect_life.gd")

func strip_net(s) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	fixture_slots(s, doc.state.slots.filter(func(slot): return str(slot.id) != "net"))
	check(s._quantity("net") == 0, "no net in the backpack")

## 斗虫用品店每周休一天（closed_weekdays 0），第 1 天正好休息；第 2 天 11:00 榊怜司在柜台。
func to_shop_day2(s) -> void:
	home(s)
	run(s, "sleep")
	at_site(s, "ahu_insect_shop")
	s.advance_time(300.0, false)

func test_no_net() -> void:
	var s = new_session()
	strip_net(s)
	check(not s._insect_unlocked(s._snapshot()), "catching is still locked at the start")
	# 翻石块、摇树这些：原来会出虫的地方，没网都不出。
	var d = s._domains()
	var day := int(s.view().day)
	var would := 0
	for stone in s._stones_today(s._save_id, day):
		var area = s.ClearMap.stone_area(stone)
		if UnlockLife.found_species(s._save_id, "stone", area, day, stone, {}) != "": would += 1
		check(s._found_species("stone", area, day, stone, d) == "", "no insect under stone %s without a net" % stone)
	check(would > 0, "some stones today would hide an insect with a net (%d)" % would)
	# 草丛里的虫照样在，走近了也捉不了，原因是没网。
	var point = {}
	for p in s.view().capture_points:
		if p.get("available", false) and str(p.get("species", "")) != "": point = p; break
	check(not point.is_empty(), "an insect roams in the grass today")
	if not point.is_empty():
		goto(s, str(point.area), Vector2(float(point.position[0]), float(point.position[1])))
		var near = s.view().capture_points.filter(func(p): return p.id == point.id)[0]
		check(str(near.blocked_reason) == "capture_net_required" and str(near.species) != "", "walking up to it: still there, but needs a net")
	# 捉虫解锁前：买不了虫包，做不了饲养箱。
	to_shop_day2(s)
	reject(s, "insect_bag_buy", {"size": "medium"}, "no insect bag before catching is unlocked")
	check(str(s.quote_craft({"recipe_id": "breeding_box"}).get("error", "")) == "insect_locked", "no breeding box recipe before catching is unlocked")

func test_gift_unlocks() -> void:
	var s = new_session()
	strip_net(s)
	at_site(s, "ahu_insect_shop")
	reject(s, "npc_gift", {"gift_id": "ahu_welcome"}, "at 6:00 the shop is shut, no gift")
	s.advance_time(300.0, false)
	reject(s, "npc_gift", {"gift_id": "ahu_welcome"}, "day 1 is the shop's day off, no gift")
	to_shop_day2(s)
	check(s._keeper_here("ahu_insect_shop"), "day 2, 11:00: Sakaki is at the counter")
	var done = run(s, "npc_gift", {"gift_id": "ahu_welcome"})
	var gift: Dictionary = done.get("result", {}).get("gift", {})
	check(s._quantity("net") == 1 and gift.get("items", []).map(func(it): return str(it.id)) == ["net"], "Sakaki hands over a net")
	check(UnlockLife.metadata(str(gift.get("species", ""))).get("name", "") == "瓢虫" and s._snapshot().get("insect_storage", {}).has(done.result.insect_id), "and a ladybug, waiting in the new cage")
	check(int(s._snapshot().get("insect_kit", 0)) == int(s.view().day) and gift.get("insect_kit", false), "the catching kit is granted and remembered")
	check(int(gift.get("insect_bag", 0)) == 3 and not done.result.has("insect_bag_gift") and int(s.view().get("insect_bag", {}).get("slots", 0)) == 3, "榊怜司当面一并送 3 格小虫包，不再走“第一次得到虫自动送”")
	check(str(gift.get("text", "")).contains("虫包"), "见面礼台词讲了虫包是干什么的")
	check(s._insect_unlocked(s._snapshot()), "catching is unlocked")
	reject(s, "npc_gift", {"gift_id": "ahu_welcome"}, "only once")
	check(s._grant_insect_kit(s._snapshot().duplicate(true), 2) == false, "the kit is never granted twice")
	check(str(s.quote_craft({"recipe_id": "breeding_box"}).get("error", "")) != "insect_locked", "the breeding box recipe opens up")
	# 存档往返：解锁记录核对得过；改成未来的日子读不进。
	var path = temp_root + "/unlock.json"
	check(s.save_game(path).ok, "save after the gift")
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok and loaded._insect_unlocked(loaded._snapshot()), "the unlock survives a reload")
	patch_game(s, func(game): game["insect_kit"] = 99)
	check(not s.save_game(temp_root + "/unlock_bad.json").get("ok", false) or not Session.new().load_game(temp_root + "/unlock_bad.json").get("ok", false), "a kit dated in the future does not validate")

## 镰刀割草蹦虫（2026-11-12）：割一丛草 2% 蹦出虫（用户 2026-11-12 从 15% 改），露出来以后 5 秒内捉得到，超时蹦走；给野外会话调的是 _grass_pop。
func test_grass_pop() -> void:
	var s = new_session()
	var d = s._domains()
	var day := int(s.view().day)
	var revealed := {}
	var spot := ""
	for i in 2000:
		var result := {}
		s._grass_pop(d, "grass_test|%d" % i, "farm", day, result)
		if result.has("revealed"): revealed = result.revealed; spot = "grass_test|%d" % i; break
	check(not revealed.is_empty() and revealed.get("window", 0) == s.INVESTIGATION_WINDOW, "some clump of grass hides an insect (%s)" % spot)
	var done = run(s, "investigate_catch", {})
	check(done.get("result", {}).has("insect_id"), "caught within the window")
	var result2 := {}
	for i in range(2000, 4000):
		s._grass_pop(d, "grass_test|%d" % i, "farm", day, result2)
		if result2.has("revealed"): break
	s.investigation_advance(0.5)
	for k in 12: s.investigation_advance(0.5)
	reject(s, "investigate_catch", {}, "after the window it has hopped away")
	check(s.SICKLE == "tool_05_1", "only the sickle (tool_05_1) makes insects hop out when clearing grass")

func test_old_kit_still_unlocked() -> void:
	# 老开局（有网）和测试帮手补回网的局：照旧算解锁，原来的测试不受影响。
	var s = new_session()
	check(s._quantity("net") > 0 and s._insect_unlocked(s._snapshot()), "with a net in hand catching counts as unlocked")

## 界面：没网走近草丛里的虫提示一句；拿到第一只虫之前按虫箱键只提示，不开窗口；斗虫用品店没有虫包货架。
func test_screen() -> void:
	var farm = preload("res://ui/clear_farm/farm.gd").new()
	farm.session = FixedSession.new()
	farm.session.fixture_seed = "insect_unlock_ui"
	farm.session.quiet = true
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.save_root = temp_root + "/ui/"
	check(farm.start_new_game().get("ok", false), "new game on the screen")
	farm.story_check = false
	strip_net(farm.session)
	farm._sync_view()
	check(not farm._insects_open(), "no insect box before the first insect")
	farm._run_action("insects")
	check(not is_instance_valid(farm.modal) or str(farm.modal_kind) != "insects", "the box key only says to visit the shop: " + str(farm.message))
	var point = {}
	for p in farm.state.get("capture_points", []):
		if p.get("available", false) and str(p.get("species", "")) != "": point = p; break
	if not point.is_empty():
		goto(farm.session, str(point.area), Vector2(float(point.position[0]), float(point.position[1])))
		farm.area = str(point.area)
		farm.player.position = Vector2(float(point.position[0]), float(point.position[1]))
		farm._sync_view()
		farm._no_net_hint()
		check("捕虫网" in str(farm.message), "walking up to an insect without a net says to get one: " + str(farm.message))
	farm.queue_free()
	await process_frame

func _initialize() -> void: call_deferred("run_all")

func run_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_no_net()
	test_gift_unlocks()
	test_grass_pop()
	test_old_kit_still_unlocked()
	await test_screen()
	print("Clear farm insect unlock: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

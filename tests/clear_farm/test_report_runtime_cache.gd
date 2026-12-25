extends SceneTree
const StartKit = preload("res://tests/support/start_kit.gd")  # 2026-11-12 起开局不给网、竿、鱼饵、种子，照老开局写的测试补回来
## 真实提交的视图/社交缓存及规范化账本的一致性边界。
const Session = preload("res://runtime/game_session.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const Config = preload("res://runtime/game_config.gd")
const Ledger = preload("res://runtime/session_ledger.gd")
const Inventory = preload("res://core/inventory_ledger.gd")
var checks := 0
var failures := 0

class CountingSession extends "res://tests/support/deterministic_session.gd":
	var mutation_calls := 0
	var social_calls := 0
	func _mutation_info(crop_id: Variant, fertilizer_id: Variant, crops: Dictionary, fertilizers: Dictionary, items: Dictionary) -> Dictionary:
		mutation_calls += 1
		return super._mutation_info(crop_id, fertilizer_id, crops, fertilizers, items)
	func _village_social_context(social) -> Dictionary:
		social_calls += 1
		return super._village_social_context(social)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	test_ledger()
	test_session()
	print("REPORT RUNTIME CACHE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func test_ledger() -> void:
	var ledger = Ledger.new()
	check(ledger.configure({"item":{"stack_max":99.0}}, {"capacity":4.0}, "save:cache").ok, "配置候选账本")
	check(ledger.commit_sequence(0, 1, {}, {}, {"world":{"old":{"number":1.0},"keep":[2.0,2.5,-0.0,{"nested":[3.0,0.25]}]}}).ok, "提交含浮点域的合法状态")
	var before = ledger.to_json()
	var replacement = {"clock":{"minute":370.0,"remainder":0.5}}
	var result = ledger.with_domain_fields("world", replacement)
	check(result.ok, "时间候选字段更新成功")
	if result.ok:
		var candidate = result.ledger
		# 2026-11-15 存档越大越慢：没换的项不再顺手整份规整，原样和上一版共用（写盘编码时照样规整，写出的文本和原办法逐字一样）。
		check(is_same(candidate.engine._state.domains.world.old, ledger.engine._state.domains.world.old), "旧域没换的项原样共用")
		check(candidate.engine._state.domains.world.clock.minute is int, "新域整数值浮点规范化")
		var slow = ledger.duplicated()
		check(slow.engine.replace_domain_fields("world", replacement).ok and slow.to_json() == candidate.to_json(), "写出的文本和原办法（整份深拷贝再规整）逐字相同")
		replacement.clock.minute = 999
		check(candidate.domain_snapshot("world").clock.minute == 370, "候选不别名调用者输入")
		var restored = Ledger.new()
		restored.configure({"item":{"stack_max":99}}, {"capacity":4}, "save:cache")
		check(restored.load_json(candidate.to_json()).ok and restored.to_json() == candidate.to_json(), "规范化结果经完整读档校验同值")
	check(ledger.to_json() == before, "成功候选没有提前改权威账本")
	check(not ledger.with_domain_fields("world", {"bad":NAN}).ok, "非有限数仍拒绝")
	check(not ledger.with_domain_fields("missing", {}).ok, "未知命名空间仍拒绝")
	var full = ledger.with_domain_fields("world", {"large":"x".repeat(16000000)})
	check(not full.ok and full.error == "save_capacity", "完整存档容量上限仍生效")
	check(ledger.to_json() == before, "失败候选不改变原账本")

func test_session() -> void:
	var session = CountingSession.new()
	session.configure_map("clear_farm")
	check(session.new_game().ok, "固定身份在建域前开局")
	StartKit.give_old(session)
	var planted := 0
	for y in 80:
		for x in 96:
			var tile = Vector2i(x, y)
			if not Map.cultivable(tile) or Map.reserved(tile) or Map.greenhouse_tile(tile) or not Map.walkable(Map.tile_center(tile)): continue
			session.set_player_position(Map.tile_center(tile))
			var id = Map.plot_id(tile)
			if not session.command("till", {"plot_id":id}).ok: continue
			check(session.command("sow", {"plot_id":id,"crop_id":"turnip"}).ok, "真实播种同种作物")
			planted += 1
			if planted == 2: break
		if planted == 2: break
	check(planted == 2, "两块同作物田")
	# 菜单选项本来就逐作物调用公开 mutation_info；先独立建立菜单缓存，
	# 此处只计量田地投影的组合去重，仍严格要求两块同种田只计算一次。
	var menu_domains = session._domains_for_tick()
	var menu = session._crop_choices(str(menu_domains.clock.calendar().season), session.ledger.resource_snapshot().slots)
	check(menu.size() == Config.crops().size(), "菜单独立准备后仍覆盖全部作物")
	session.mutation_calls = 0
	var view = session.view()
	check(session.mutation_calls == 1, "田地投影按作物和肥料只计算一次，实际=%d" % session.mutation_calls)
	var crops = view.plots.filter(func(p): return p.crop != "")
	check(crops.size() == 2, "真实投影包含两块田")
	if crops.size() == 2:
		check(crops[0].mutation == session.mutation_info("turnip"), "批量缓存与公开单次查询同值")
		crops[0].mutation.strange_fertilizer.chance = -1
		check(crops[1].mutation.strange_fertilizer.chance >= 0, "各田变异记录没有可变别名")
	var first = session.live_characters()
	var social_count = session.social_calls
	var second = session.live_characters()
	check(first == second and session.social_calls == social_count, "稳定账本的实时人物投影复用社交资料")
	check(session.advance_time(0.5).ok, "时间小步推进")
	var domains = session._domains_for_tick()
	var actual = session.live_characters()
	var expected = session._characters_projection(domains.village, domains.clock, domains.social)
	# 2026-11-16 d93124c3d、65790d9eb 起 live_characters 在日程投影上叠加坐椅、躺床（_seat_villagers），无缓存投影也叠加同一层再比
	check(expected.ok and actual == session._seat_villagers(expected.characters), "精确分钟位置与无缓存投影同值")
	var context = session._village_context(domains.clock, domains.social, true)
	var original_key = domains.village._ctx(context).key
	context.minute += 0.25
	check(domains.village._ctx(context).key == original_key, "分钟变化不失效全天日程签名")
	context.rel[session.Village.ids()[0]] = "married"
	check(domains.village._ctx(context).key != original_key, "候选关系变化立即失效签名")
	var raw_context = session._village_context(domains.clock, domains.social, true)
	check(raw_context.rel[session.Village.ids()[0]] != "married", "命令候选上下文不会污染已提交社交缓存")

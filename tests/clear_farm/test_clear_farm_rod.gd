extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 钓竿、饵、浮漂钓具（2026-11-11 主管定：照新物品总表接进钓鱼，效果数值开发定·暂定）：
## 竿在滨野渔具摊买、铁匠铺不再升；钓鱼用身上最好的竿（竹竿 0 级、和竿 2 级、玻璃钢竿 4 级再慢一成、碳素竿 6 级）；
## 竹竿挂不了饵，只有碳素竿能装浮漂钓具；饵和钓具一竿用一个，记进这一竿的记录，读档照着核对。
## 档案 §11：每级钓竿张力涨得慢 6%。
const FarmFishing = preload("res://runtime/game_fishing.gd")
const Names = preload("res://runtime/item_names.gd")
const Economy = preload("res://runtime/game_economy.gd")

func give(s, names: Dictionary) -> void:
	var extra := []
	for n in names:
		check(Names.id(str(n)) != "", "物品表里有「%s」" % n)
		extra.append({"id": Names.id(str(n)), "quantity": int(names[n]), "quality": 0})
	fixture_resources(s, int(s.view().money), extra)

## 抛一竿，取这一竿的记录和操作数值，再放弃。
func cast(s, args: Dictionary) -> Dictionary:
	var started: Dictionary = s.command("fish_start", args)
	check(started.get("ok", false), "抛竿 %s：%s" % [args, started.get("error", "")])
	if not started.get("ok", false): return {}
	var out := {"context": s._snapshot().fishing_state.active.duplicate(true), "config": s.fishing_session._config.duplicate(true)}
	run(s, "activity_discard", {"session_id": started.result.session_id})
	return out

## 同一竿不带竿、饵、钓具时的操作数值（对照）。
func plain(s, context: Dictionary) -> Dictionary:
	var host: Dictionary = context.cast_context.duplicate(true)
	host.day = int(host.day); host.minute = int(host.minute)
	return FarmFishing.prepare_context(host, s._save_id, int(context.start_seq), false, 0.0, 0, 3, 0, false, true, false, false, true,
		FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {}, 1, FarmFishing.BITE_VERSION).engine_config

func near(a: float, b: float) -> bool:
	return absf(a - b) < 0.000001

func test_rods() -> void:
	# 饵、浮漂钓具、竿饰装在竿上（用户 2026-11-12 定）：用手里那根竿和它装着的东西。
	var s = new_session()
	var bamboo := FarmFishing.plain_rod()
	var worm := FarmFishing.plain_bait()
	check(FarmFishing.rods().size() == 4 and FarmFishing.baits().size() == 12 and FarmFishing.tackles().size() == 7 and FarmFishing.charms().size() == 9, "四根竿、十二种饵、七种浮漂钓具、九件竿饰都在物品表里")
	check(s._rod_item() == bamboo and s._rod_level() == 0, "开局是竹竿，相当于 0 级")
	check(s._quantity(worm) == 0, "开局不再送蚯蚓（竹竿挂不了饵）")
	var gear: Dictionary = s.view().fishing_gear
	check(gear.rods.has(bamboo) and gear.rods[bamboo].slots.is_empty() and str(gear.best) == bamboo, "视图：竹竿一个格子都没有")
	# 铁匠铺不再升钓竿
	give(s, {"铜锭": 5})
	fixture_resources(s, 5000, [])
	at_site(s, "laotie_blacksmith")
	while s.view().minute < 540: s.advance_time(10.0, false)
	var smith: Dictionary = s.command("upgrade_tool", {"tool_id": "rod"})
	check(not smith.get("ok", false) and str(smith.get("error", "")) == "rod_sold_at_stall", "铁匠铺不再升钓竿：%s" % smith.get("error", ""))
	# 竹竿：挂不了饵，不挂能钓，记录里没有竿和饵
	goto(s, "farm", water_position())
	give(s, {"蚯蚓": 2})
	check(str(s.command("rod_equip", {"rod": bamboo, "slot": "bait", "item_id": worm}).get("error", "")) == "rod_cannot_bait", "竹竿挂不了饵")
	var c0 := cast(s, {"site_id": "pond", "bait": true})
	check(not c0.context.has("gear") and not c0.context.has("rod_level") and not c0.context.bait.used and s._quantity(worm) == 2, "竹竿这一竿不记竿、不挂饵，背包里的蚯蚓不动")
	# 和竿：2 级，只有饵格
	var wazao := Names.id("和竿")
	give(s, {"和竿": 1, "蚯蚓": 3})
	check(s._rod_level() == 2 and s.view().fishing_gear.rods[wazao].slots == ["bait"] and int(s.view().tool_levels.rod) == 2, "和竿相当于 2 级，只有饵格")
	var put: Dictionary = s.command("rod_equip", {"rod": wazao, "slot": "bait", "item_id": worm, "quantity": 3})
	check(put.get("ok", false) and s._quantity(worm) == 2 and int(s.view().fishing_gear.rods[wazao].bait.count) == 3, "和竿挂上 3 个蚯蚓：背包少 3 个，竿上 3 个")
	var c1 := cast(s, {"site_id": "pond", "bait": false, "rod": wazao})
	check(c1.context.get("gear", {}) == {"rod": wazao} and int(c1.context.rod_level) == 2 and c1.context.bait.used, "用和竿：记下竿；挂着蚯蚓就用饵（不看 bait 参数）")
	check(int(c1.context.get("fish_pool", 0)) == FarmFishing.FISH_POOL_VERSION and FarmFishing.FISH_POOL_VERSION == 2, "新抛竿记下鱼池第 2 版")
	check(int(s.view().fishing_gear.rods[wazao].bait.count) == 2 and s._quantity(worm) == 2 and near(float(c1.context.bait.wait_multiplier), 0.5), "竿上的蚯蚓用掉一个，背包里的不动，等咬钩 ×0.5")
	check(near(float(c1.config.tension_gain), float(plain(s, c1.context).tension_gain) * (1.0 - 0.06 * 2)), "和竿张力涨得慢 12%")
	var c1b := cast(s, {"site_id": "pond", "bait": false, "rod": bamboo})
	check(not c1b.context.has("gear") and not c1b.context.bait.used, "手里拿竹竿就用竹竿，和竿上的饵不跟过去")
	# 换饵：先取下才能换另一种；取下的整摞回背包
	give(s, {"红虫": 2, "毛钩": 1, "面团饵": 1})
	var red := Names.id("红虫")
	check(str(s.command("rod_equip", {"rod": wazao, "slot": "bait", "item_id": red}).get("error", "")) == "rod_slot_taken", "饵格挂着蚯蚓时不能直接换红虫")
	check(s.command("rod_unequip", {"rod": wazao, "slot": "bait"}).get("ok", false) and s._quantity(worm) == 4 and not s.view().fishing_gear.rods[wazao].has("bait"), "取下：竿上 2 个蚯蚓回到背包")
	check(s.command("rod_equip", {"rod": wazao, "slot": "bait", "item_id": red}).get("ok", false) and s._quantity(red) == 0, "不给数量：整摞红虫挂上去")
	var c2 := cast(s, {"site_id": "pond", "bait": false, "rod": wazao})
	check(c2.context.gear.get("bait", "") == red and int(s.view().fishing_gear.rods[wazao].bait.count) == 1, "用红虫：竿上剩 1 个")
	check(near(float(c2.context.bait.wait_multiplier), 0.4) and near(float(c2.config.wait_seconds), float(plain(s, c2.context).wait_seconds) * 0.4), "红虫等咬钩 ×0.4")
	cast(s, {"site_id": "pond", "bait": false, "rod": wazao})
	check(not s.view().fishing_gear.rods[wazao].has("bait") and not s._snapshot().has("rod_gear"), "竿上的红虫用完，饵格空了")
	var c3 := cast(s, {"site_id": "pond", "bait": true, "rod": wazao})
	check(not c3.context.bait.used and s._quantity(worm) == 4, "饵格空着就空钩钓，不再自动从背包拿")
	check(str(s.command("rod_equip", {"rod": wazao, "slot": "bait", "item_id": Names.id("木材", "wood")}).get("error", "")) == "not_rod_bait", "不是饵的东西挂不上")
	give(s, {"铅坠": 1})
	var sinker := Names.id("铅坠")
	check(str(s.command("rod_equip", {"rod": wazao, "slot": "tackle", "item_id": sinker}).get("error", "")) == "rod_cannot_tackle", "和竿装不了浮漂钓具")
	# 玻璃钢竿：4 级，张力再慢一成；2026-11-12 起能装钓具
	var glass := Names.id("玻璃钢竿")
	give(s, {"玻璃钢竿": 1})
	check(s.view().fishing_gear.rods[glass].slots == ["bait", "tackle"], "玻璃钢竿有饵格、钓具格")
	var c6 := cast(s, {"site_id": "pond", "bait": false})
	check(s._rod_level() == 4 and str(c6.context.gear.rod) == glass, "不传竿：用身上最好的玻璃钢竿")
	check(near(float(c6.config.tension_gain), float(plain(s, c6.context).tension_gain) * (1.0 - 0.06 * 4) * 0.9), "玻璃钢竿张力涨得慢 24%，再慢一成")
	check(s.command("rod_equip", {"rod": glass, "slot": "tackle", "item_id": sinker}).get("ok", false) and s._quantity(sinker) == 0, "玻璃钢竿装上铅坠")
	var c7 := cast(s, {"site_id": "pond", "bait": false, "rod": glass})
	check(c7.context.gear.get("tackle", "") == sinker and int(s.view().fishing_gear.rods[glass].tackle.left) == 29, "用了 1 竿，铅坠还能用 29 竿")
	check(near(float(c7.config.escape_speed), float(plain(s, c7.context).escape_speed) * 0.9), "铅坠：鱼往远处冲得慢一成")
	# 碳素竿：6 级，饵、钓具、竿饰三格
	var carbon := Names.id("碳素竿")
	give(s, {"碳素竿": 1, "倒刺鱼钩": 1, "玉浮漂": 1, "羽根浮漂": 1})
	check(s._rod_level() == 6 and s.view().fishing_gear.rods[carbon].slots == ["bait", "tackle", "charm"], "碳素竿相当于 6 级，三格")
	var c8 := cast(s, {"site_id": "pond", "bait": false, "rod": carbon})
	check(not c8.context.gear.has("tackle") and s._quantity(Names.id("玉浮漂")) == 1, "碳素竿没装：不用钓具")
	var hook := Names.id("倒刺鱼钩")
	s.command("rod_equip", {"rod": carbon, "slot": "tackle", "item_id": hook})
	var c9 := cast(s, {"site_id": "pond", "bait": false, "rod": carbon})
	check(near(float(c9.config.tension_gain), float(plain(s, c9.context).tension_gain) * (1.0 - 0.06 * 6) * 0.9), "倒刺鱼钩：张力再慢一成")
	check(s.command("rod_unequip", {"rod": carbon, "slot": "tackle"}).get("ok", false) and s._quantity(hook) == 1 and int(s._snapshot().gear_wear[hook]) == 1, "取下用过 1 竿的倒刺鱼钩：回背包，用过的竿数记在背包")
	s.command("rod_equip", {"rod": carbon, "slot": "tackle", "item_id": Names.id("玉浮漂")})
	var c10 := cast(s, {"site_id": "pond", "bait": false, "rod": carbon})
	check(near(float(c10.config.precision.skill_swim_scale), float(plain(s, c10.context).precision.skill_swim_scale) * 0.8), "玉浮漂（2026-11-12 起）：鱼猛冲时冲得慢两成")
	s.command("rod_unequip", {"rod": carbon, "slot": "tackle"})
	s.command("rod_equip", {"rod": carbon, "slot": "tackle", "item_id": Names.id("羽根浮漂")})
	var c11 := cast(s, {"site_id": "pond", "bait": false, "rod": carbon})
	check(int(c11.config.tease_count) == maxi(1, int(plain(s, c11.context).tease_count) - 1), "羽根浮漂：鱼少试探一次（最少 1 次）")
	check(str(s.command("rod_equip", {"rod": carbon, "slot": "charm", "item_id": worm}).get("error", "")) == "not_rod_charm", "饵不能挂在竿饰格")
	# 每一份顶 30 竿：玻璃钢竿上的铅坠用了 1 竿，再抛 28 竿还在，第 30 竿用满没了
	endure(s)
	for i in 28: cast(s, {"site_id": "pond", "bait": false, "rod": glass})
	check(int(s.view().fishing_gear.rods[glass].tackle.left) == 1, "铅坠用了 29 竿还在竿上")
	check(s.save_game(temp_root + "/rod_wear.json").ok, "竿上装着东西的存档能存")
	var worn = Session.new()
	worn.configure_map("clear_farm")
	check(worn.load_game(temp_root + "/rod_wear.json").ok and int(worn._snapshot().rod_gear[glass].tackle.used) == 29, "竿上的东西和用过的竿数读档还在")
	cast(s, {"site_id": "pond", "bait": false, "rod": glass})
	check(not s.view().fishing_gear.rods[glass].has("tackle") and s._quantity(sinker) == 0, "第 30 竿用满，铅坠没了")
	# 背包里用过 1 竿的倒刺鱼钩装上去，用过的竿数跟着走
	check(s.command("rod_equip", {"rod": glass, "slot": "tackle", "item_id": hook}).get("ok", false) and int(s._snapshot().rod_gear[glass].tackle.used) == 1 and not s._snapshot().get("gear_wear", {}).has(hook), "背包里用过 1 竿的倒刺鱼钩装上去，用过的竿数跟着走")
	# 假饵也是每一份顶 30 竿，等咬钩 ×0.7
	var fly := Names.id("毛钩")
	check(s.command("rod_equip", {"rod": carbon, "slot": "bait", "item_id": fly}).get("ok", false), "碳素竿挂上毛钩")
	var c12 := cast(s, {"site_id": "pond", "bait": false, "rod": carbon})
	check(int(s.view().fishing_gear.rods[carbon].bait.count) == 1 and int(s.view().fishing_gear.rods[carbon].bait.left) == 29 and near(float(c12.context.bait.wait_multiplier), 0.7), "毛钩：一竿没用掉，还能用 29 竿，等咬钩 ×0.7")
	check(FarmFishing.gear_uses(fly) == 30 and FarmFishing.gear_uses(Names.id("拟饵小鱼")) == 30 and FarmFishing.gear_uses(red) == 1 and FarmFishing.gear_uses(worm) == 1, "假饵能用 30 竿，真饵一竿一个")
	# 存档核对：格子和竿对不上、用过的竿数用满了都不行
	check(not s._valid_rod_gear({wazao: {"tackle": {"id": sinker, "used": 0}}}) and not s._valid_rod_gear({glass: {"tackle": {"id": sinker, "used": 30}}}) and s._valid_rod_gear({glass: {"tackle": {"id": sinker, "used": 3}}}), "存档核对：和竿不能有钓具、用过的竿数不能用满")
	# 读档：带竿、饵、钓具的记录核对得过
	check(s.save_game(temp_root + "/rod.json").ok, "抛过这些竿后能存档")
	var again = Session.new()
	again.configure_map("clear_farm")
	check(again.load_game(temp_root + "/rod.json").ok, "带竿、饵、钓具的抛竿记录读档核对得过")
	check(again._rod_level() == 6, "读档后身上最好的还是碳素竿")
	# 鱼谱 9 种的奖励：送再好一档的竿
	check(s._next_rod() == "" and s.fish_book_status().rod_max, "已经有碳素竿：没有更好的了")
	var fresh = new_session()
	check(fresh._next_rod() == Names.id("和竿") and not fresh.fish_book_status().rod_max, "只有竹竿：下一根是和竿")
	give(fresh, {"和竿": 1})
	check(fresh._next_rod() == Names.id("玻璃钢竿"), "有和竿：下一根是玻璃钢竿")

## 夹具：体力补满（账本和时钟各存一份）。
func endure(s) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	var clock = JSON.parse_string(doc.state.domains.game.clock)
	clock.state.stamina = 100; clock.state.exhausted = false
	doc.state.domains.game.clock = JSON.stringify(clock); doc.state.stamina = 100
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "体力夹具有效")
	s.ledger = candidate

## 夹具：只留下符合条件的背包格。
func patch_slots(s, keep: Callable) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.slots = doc.state.slots.filter(keep)
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "背包夹具有效")
	s.ledger = candidate

func _ctx(host: Dictionary, seq: int, bait: bool, rod_level: int, gear: Dictionary, fish_pool: int = FarmFishing.FISH_POOL_VERSION) -> Dictionary:
	return FarmFishing.prepare_context(host, "rod_test", seq, bait, 0.0, rod_level, 3, 0, false, true, false, false, true,
		FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], gear, fish_pool)

## 测试用：钓鱼等级当作够高（买竿要钓鱼 2、5、8 级），别的照真会话。
class SkilledSession extends "res://tests/support/deterministic_session.gd":
	func _shop_unlocks() -> Array:
		var out: Array = super._shop_unlocks()
		for lv in range(1, 9):
			if not ("fishing_lv%d" % lv) in out: out.append("fishing_lv%d" % lv)
		return out

func offer_of(item: String) -> String:
	for entry in Economy.offers():
		if str(entry.get("item", "")) == item and str(entry.get("shop", "")) == "laozhou_fishing": return str(entry.reference_id)
	return ""

## 在渔具摊买一件（店主不在就等到他来）。
func buy_at_stall(s, item: String) -> Dictionary:
	var offer := offer_of(item)
	check(offer != "", "渔具摊卖「%s」" % Names.name_of(item))
	var r: Dictionary = {}
	for i in 80:
		at_site(s, "laozhou_fishing")
		r = s.command("buy", {"offer_id": offer, "quantity": 1})
		if r.get("ok", false) or not str(r.get("error", "")) in ["shop_keeper_away", "shop_closed"]: break
		s.advance_time(10.0, false)
	return r

## 开局不送蚯蚓，第一次买能挂饵的竿时渔具摊送 10 个，每档一次（2026-11-12 数值会话定）。
func test_rod_gift() -> void:
	var made = SkilledSession.new()
	made.fixture_seed = "test_clear_farm_rod#gift"
	made.quiet = true
	var s = new_session(made)
	var worm := FarmFishing.plain_bait()
	var rod := Names.id("和竿")
	fixture_resources(s, 30000, [])
	check(s._quantity(worm) == 0 and not s._snapshot().has("rod_bait_gift"), "开局没有蚯蚓，也还没送过")
	var first := buy_at_stall(s, rod)
	check(first.get("ok", false), "买到和竿：%s" % first.get("error", ""))
	if not first.get("ok", false): return
	check(s._quantity(rod) == 1 and s._quantity(worm) == s.ROD_GIFT_BAIT and s.ROD_GIFT_BAIT == 10, "第一次买和竿，附送 10 个蚯蚓")
	check(first.result.get("gift", {}) == {"id": worm, "quantity": 10} and int(s._snapshot().rod_bait_gift) == int(s.view().day), "结果里写明送了什么，存档记下哪天送的")
	var second := buy_at_stall(s, Names.id("玻璃钢竿"))
	check(second.get("ok", false) and not second.result.has("gift") and s._quantity(worm) == 10, "再买别的竿不再送")
	check(s.save_game(temp_root + "/rod_gift.json").ok, "买竿送饵以后能存档")
	var again = Session.new()
	again.configure_map("clear_farm")
	check(again.load_game(temp_root + "/rod_gift.json").ok and int(again._snapshot().rod_bait_gift) > 0, "带附送记录的存档读得回来")
	# 先从鱼谱奖励拿到和竿、没买过的，第一次买玻璃钢竿时送
	var later = SkilledSession.new()
	later.fixture_seed = "test_clear_farm_rod#gift2"
	later.quiet = true
	later = new_session(later)
	fixture_resources(later, 30000, [{"id": rod, "quantity": 1, "quality": 0}])
	var glass := buy_at_stall(later, Names.id("玻璃钢竿"))
	check(glass.get("ok", false) and later._quantity(worm) == 10, "没买过和竿的，第一次买玻璃钢竿时送")

## 鱼池版本（2026-11-12 主管定）：新抛竿按第 2 版（鲤鱼、泥鳅、金鱼加了地下河、温泉）；没记版本的旧记录按第 1 版核对。
func test_fish_pool_version() -> void:
	var cave := {"runtime_map_id": "functional_farm", "site_id": "underground", "day": 3, "season": "spring", "minute": 600, "weather": "sun",
		"player_position": [0, 0], "verified_gates": {"bridge_repaired": false}, "area": "underground_stream"}
	var old_names := {}; var new_names := {}
	for seq in range(2, 202):
		var a := _ctx(cave, seq, false, 0, {}, 1)
		var b := _ctx(cave, seq, false, 0, {})
		if a.ok: old_names[str(a.context.encounter.name)] = true
		if b.ok: new_names[str(b.context.encounter.name)] = true
	check(old_names.keys() == ["灯盲鱼"], "第 1 版伏流洞只有灯盲鱼：%s" % str(old_names.keys()))
	check(new_names.has("鲤鱼") and new_names.has("泥鳅") and new_names.has("灯盲鱼"), "第 2 版伏流洞多了鲤鱼、泥鳅：%s" % str(new_names.keys()))
	var onsen: Dictionary = cave.duplicate(true)
	onsen.site_id = "hotspring"; onsen.area = "cloud_onsen"
	check(not _ctx(onsen, 5, false, 0, {}, 1).ok and _ctx(onsen, 5, false, 0, {}).ok, "温泉春天：第 1 版没鱼，第 2 版有鱼")
	var legacy := _ctx(cave, 7, false, 0, {}, 1)
	check(legacy.ok and not legacy.context.has("fish_pool") and FarmFishing.validate_context(legacy.context, "rod_test", 100000), "没记版本的旧记录按第 1 版核对得过")
	var current := _ctx(cave, 7, false, 0, {})
	check(int(current.context.fish_pool) == 2 and FarmFishing.validate_context(current.context, "rod_test", 100000), "记了第 2 版的记录核对得过")
	var stripped: Dictionary = current.context.duplicate(true)
	stripped.erase("fish_pool")
	check(str(current.context.encounter.name) == "灯盲鱼" or not FarmFishing.validate_context(stripped, "rod_test", 100000), "抹掉版本号：钓到新加的鱼的记录核对不过")
	check(not _ctx(cave, 7, false, 0, {}, 3).ok and not _ctx(cave, 7, false, 0, {}, 0).ok, "没有的版本号不行")
	check(FarmFishing.pool_missing(1, "pond").is_empty() and FarmFishing.pool_missing(2, "underground").is_empty() and FarmFishing.pool_missing(1, "underground").size() == 2, "池塘两版一样；第 1 版地下河少两种")

func test_time_while_waiting() -> void:
	# 等鱼咬钩时时间照走（2026-11-12 用户定），只有拉扯小游戏时停；等的时候到了半夜 2 点先作废这一竿再睡。
	var s = new_session()
	goto(s, "farm", water_position())
	var started: Dictionary = s.command("fish_start", {"site_id": "pond", "bait": false})
	check(started.get("ok", false), "能抛竿：%s" % started.get("error", ""))
	if not started.get("ok", false): return
	var before := int(s.view().minute)
	check(s.advance_time(60.0).get("ok", false), "等鱼时推时间成功")
	check(int(s.view().minute) > before and s.fishing_session != null and str(s.fishing_session._state) == "WAIT", "浮漂在水里等鱼时时间照走，鱼还在等（%d → %d）" % [before, int(s.view().minute)])
	var steps := 0
	while str(s.fishing_session._state) != "BITE" and steps < 6000:
		s.fishing_session.advance(0.01)
		steps += 1
	check(s.fishing_session.pull_hook(), "咬钩后提竿进拉扯")
	var fighting := int(s.view().minute)
	s.advance_time(60.0)
	check(int(s.view().minute) == fighting, "拉扯小游戏时时间停")
	s.fishing_session.cancel()
	s.command("activity_discard", {"session_id": started.result.session_id})
	# 半夜：再抛一竿，不推鱼，只推时间到 2 点
	var again: Dictionary = s.command("fish_start", {"site_id": "pond", "bait": false})
	check(again.get("ok", false), "再抛一竿：%s" % again.get("error", ""))
	if not again.get("ok", false): return
	var day := int(s.view().day)
	for i in 400:
		if int(s.view().day) != day: break
		var r: Dictionary = s.advance_time(30.0)
		if not r.get("ok", false):
			check(false, "推到半夜出错：%s" % r.get("error", ""))
			break
	check(int(s.view().day) == day + 1, "等鱼等到半夜 2 点也照样过夜")
	check(str(s._snapshot().get("active_fish", "")) == "" and s.fishing_session == null, "过夜前这一竿作废了")


func _ctx2(host: Dictionary, seq: int, bait: bool, rod_level: int, gear: Dictionary) -> Dictionary:
	return FarmFishing.prepare_context(host, "rod_test", seq, bait, 0.0, rod_level, 3, 0, false, true, false, false, true,
		FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], gear, FarmFishing.FISH_POOL_VERSION, FarmFishing.BITE_VERSION)

func test_new_gear_effects() -> void:
	# 2026-11-12 新饵、新钓具、竿饰的效果（方案第六节，开发定·暂定）。
	var eco: Dictionary = FarmFishing.ecology()
	var carbon := Names.id("碳素竿")
	var host := {"runtime_map_id": "functional_farm", "site_id": "stream", "day": 3, "season": "spring", "minute": 600, "weather": "sun",
		"player_position": [0, 0], "verified_gates": {"bridge_repaired": false}, "area": "cicada_forest"}
	var night := host.duplicate(true); night.minute = 1100
	var base := _ctx2(host, 9, true, 6, {"rod": carbon})
	check(base.ok, "碳素竿挂蚯蚓的对照：%s" % str(base.get("errors", "")))
	if not base.ok: return
	var lug := _ctx2(host, 9, true, 6, {"rod": carbon, "bait": Names.id("沙蚕")})
	check(lug.ok and near(float(lug.context.bait.wait_multiplier), 0.6), "沙蚕不在海里：等咬钩 ×0.6")
	var glow_day := _ctx2(host, 9, true, 6, {"rod": carbon, "bait": Names.id("萤石粉团")})
	var glow_night := _ctx2(night, 9, true, 6, {"rod": carbon, "bait": Names.id("萤石粉团")})
	check(glow_day.ok and glow_night.ok and near(float(glow_day.context.bait.wait_multiplier), 0.6) and near(float(glow_night.context.bait.wait_multiplier), 0.35), "萤石粉团：白天 ×0.6，18 点以后 ×0.35")
	var secret := _ctx2(host, 9, true, 6, {"rod": carbon, "bait": Names.id("滨野家的秘方饵")})
	check(secret.ok and near(float(secret.engine_config.hook_window), float(base.engine_config.hook_window) * 1.3), "秘方饵：提竿时间长三成")
	var cunning_bran := 0; var cunning_worm := 0
	for seq in range(2, 302):
		var a := _ctx2(host, seq, true, 6, {"rod": carbon, "bait": Names.id("米糠团")})
		var b := _ctx2(host, seq, true, 6, {"rod": carbon})
		if a.ok and str(eco.species[a.context.encounter.species_id].engine_style) == "cunning": cunning_bran += 1
		if b.ok and str(eco.species[b.context.encounter.species_id].engine_style) == "cunning": cunning_worm += 1
	check(cunning_bran > cunning_worm, "米糠团：狡猾型的鱼上钩多（%d 对 %d）" % [cunning_bran, cunning_worm])
	var bamboo := _ctx2(host, 9, true, 6, {"rod": carbon, "tackle": Names.id("竹节浮子")})
	check(bamboo.ok and near(float(bamboo.engine_config.precision.turn_seconds), float(base.engine_config.precision.turn_seconds) + 0.15), "竹节浮子：转身预兆长 0.15 秒")
	var tung := _ctx2(host, 9, true, 6, {"rod": carbon, "tackle": Names.id("桐木浮子")})
	check(tung.ok and near(float(tung.engine_config.release_rate), float(base.engine_config.release_rate) * 1.2), "桐木浮子：松线时张力降得快两成")
	var antler := _ctx2(host, 9, true, 6, {"rod": carbon, "tackle": Names.id("鹿角钩")})
	check(antler.ok and near(float(antler.engine_config.precision.fatigue_seconds), float(base.engine_config.precision.fatigue_seconds) * 1.3), "鹿角钩：鱼累了的时间长三成")
	var jade := _ctx2(host, 9, true, 6, {"rod": carbon, "tackle": Names.id("玉浮漂")})
	check(jade.ok and near(float(jade.engine_config.precision.skill_swim_scale), float(base.engine_config.precision.skill_swim_scale) * 0.8) and near(float(jade.engine_config.hook_window), float(base.engine_config.hook_window)), "玉浮漂（新）：猛冲时冲得慢两成，提竿时间不变")
	check(not _ctx2(host, 9, true, 4, {"rod": Names.id("玻璃钢竿"), "charm": Names.id("招财铃")}).ok, "玻璃钢竿挂不了竿饰")
	# 竿饰：数 300 竿
	var counts := {}
	for charm in ["", "招财铃", "净水符", "流萤御守", "红白穗子", "双鲤结", "藤编小鱼", "龙神鳞"]:
		var row := {"treasure": 0.0, "junk": 0, "rare": 0, "double": 0, "up": 0, "size": 0, "ok": 0}
		for seq in range(2, 302):
			var gear := {"rod": carbon}
			if charm != "": gear["charm"] = Names.id(charm)
			var c := _ctx2(host, seq, true, 6, gear)
			if not c.ok: continue
			row.ok += 1
			row.treasure = maxf(row.treasure, float(c.engine_config.treasure_chance))
			if str(c.context.get("junk", "")) != "": row.junk += 1; continue
			if int(eco.species[c.context.encounter.species_id].difficulty_stars) >= 3: row.rare += 1
			var got: Array = FarmFishing.catch_items(c.context, {"caught": true, "perfect": false, "treasure": false}, "rod_test")
			if int(got[0].quantity) == 2: row.double += 1
			if int(got[0].quality) > FarmFishing.catch_quality(c.context.duplicate(true).merged({"gear": {"rod": carbon}}, true), false): row.up += 1
			row.size += int(c.context.get("size_cm", 0))
		counts[charm] = row
	var none: Dictionary = counts[""]
	check(counts.values().all(func(r): return int(r.ok) == 300), "七种竿饰挂在碳素竿上 300 竿都能抛")
	check(near(float(counts["招财铃"].treasure), float(none.treasure) * 1.5), "招财铃：宝箱机会 ×1.5（%.2f）" % float(counts["招财铃"].treasure))
	var junk_plain := 0; var junk_charm := 0
	for seq in range(2, 3002):
		if FarmFishing.junk_for("rod_test", seq, "stream", 0) != "": junk_plain += 1
		if FarmFishing.junk_for("rod_test", seq, "stream", 0, 0.5) != "": junk_charm += 1
	check(junk_charm < junk_plain * 0.7 and junk_charm > 0 and int(counts["净水符"].junk) <= int(none.junk), "净水符：杂物机会减半（3000 竿 %d 对 %d）" % [junk_charm, junk_plain])
	check(int(counts["流萤御守"].rare) > int(none.rare), "流萤御守：三星以上的鱼多（%d 对 %d）" % [int(counts["流萤御守"].rare), int(none.rare)])
	check(int(counts["双鲤结"].double) > 10 and int(none.double) == 0, "双鲤结：约一成一竿两条（%d 竿）" % int(counts["双鲤结"].double))
	check(int(counts["红白穗子"].up) > 30 and int(none.up) == 0, "红白穗子：约两成品质升一档（%d 竿）" % int(counts["红白穗子"].up))
	check(int(counts["藤编小鱼"].size) > int(none.size), "藤编小鱼：鱼的尺寸偏大")
	check(int(counts["龙神鳞"].ok) == 300, "龙神鳞挂上能钓")


func test_bite3() -> void:
	# 2026-11-12 用户看全屏样张后定（bite 3，数值暂定）：鱼从远处 0.8 开始、开头 1.5 秒不会逃、宝箱进度拉错会退。
	var Engine3 = load("res://core/fishing_session.gd")
	var host := {"runtime_map_id": "functional_farm", "site_id": "stream", "day": 3, "season": "spring", "minute": 600, "weather": "sun",
		"player_position": [0, 0], "verified_gates": {"bridge_repaired": false}, "area": "cicada_forest"}
	var c := _ctx2(host, 9, false, 0, {})
	check(c.ok and int(c.context.get("bite", 0)) >= 3 and near(float(c.engine_config.start_depth), 0.8) and near(float(c.engine_config.escape_grace), 1.5) and near(float(c.engine_config.treasure_decay), 0.5), "bite 3 起：起始距离 0.8、开头 1.5 秒不逃、宝箱会退")
	var old: Dictionary = FarmFishing.prepare_context(host, "rod_test", 9, false, 0.0, 0, 3, 0, false, true, false, false, true, FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {}, 1, 2)
	check(old.ok and near(float(old.engine_config.start_depth), 0.5) and not old.engine_config.has("escape_grace") and FarmFishing.validate_context(old.context, "rod_test", 100000), "bite 2 的旧记录照旧：起始距离 0.5、没有开头不逃")
	# 拉扯手感（2026-11-14，bite 4）：新抛竿记 bite 4、引擎配置带 tug；bite 3 的旧记录照旧核对得过、没有 tug；把 bite 4 改成 3 核对不过
	# 招牌动作（2026-11-15，bite 5）：引擎配置带这种鱼的招牌动作；bite 4 的旧记录照旧核对得过、没有招牌动作、一星鱼收线照旧
	# 难度分层（2026-11-15，bite 6）：新抛竿记 bite 6，按鱼的难度值和玩家成长换算；bite 5 的旧记录照旧核对得过（拉扯照 bite 4、没有猛拽随机）
	# 缠水草的代价（2026-11-15，bite 7）：新抛竿记 bite 7，招牌动作里多了缠住时往回退（snag_drift）；bite 6 的旧记录照旧核对得过（没有 snag_drift）
	# 预兆来得及反应（2026-11-15，bite 8）：新抛竿记 bite 8，所有预兆至少 0.6 秒；bite 7 的旧记录照旧核对得过，把 8 改成 7 核对不过
	# 手上功夫值钱、开场别冤死（2026-11-15，bite 9）：新抛竿记 bite 9，带第一招力度、钻窝给破绽；bite 8 的旧记录照旧核对得过，把 9 改成 8 核对不过
	check(FarmFishing.BITE_VERSION == 10 and c.ok and int(c.context.get("bite", 0)) == 10 and c.engine_config.get("tug", {}).has("kick_spread") and c.engine_config.get("signature", {}).has("snag_drift") and c.engine_config.get("signature", {}).has("first_scale") and FarmFishing.validate_context(c.context, "rod_test", 100000), "新抛竿记 bite 10，引擎配置带拉扯手感、猛拽随机、缠住往回退和第一招力度")
	if c.ok:
		check(float(c.engine_config.signature.omen_seconds) >= 0.6 and float(c.engine_config.precision.warning_seconds) >= 0.6 and float(c.engine_config.precision.turn_seconds) >= 0.6, "bite 9 的预兆、转身都至少 0.6 秒")
		var b8: Dictionary = FarmFishing.prepare_context(host, "rod_test", 9, false, 0.0, 0, 3, 0, false, true, false, false, true, FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {}, FarmFishing.FISH_POOL_VERSION, 8)
		check(b8.ok and int(b8.context.get("bite", 0)) == 8 and not b8.engine_config.signature.has("first_scale") and FarmFishing.validate_context(b8.context, "rod_test", 100000), "bite 8 的旧记录照旧核对得过（没有第一招力度、钻窝照旧接累了）")
		var down9: Dictionary = c.context.duplicate(true)
		down9.bite = 8
		check(not FarmFishing.validate_context(down9, "rod_test", 100000), "把 bite 10 改成 8 核对不过")
		var b9: Dictionary = FarmFishing.prepare_context(host, "rod_test", 9, false, 0.0, 0, 3, 0, false, true, false, false, true, FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {}, FarmFishing.FISH_POOL_VERSION, 9)
		check(b9.ok and int(b9.context.get("bite", 0)) == 9 and FarmFishing.validate_context(b9.context, "rod_test", 100000), "bite 9 的旧记录照旧核对得过")
		var b7: Dictionary = FarmFishing.prepare_context(host, "rod_test", 9, false, 0.0, 0, 3, 0, false, true, false, false, true, FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {}, FarmFishing.FISH_POOL_VERSION, 7)
		check(b7.ok and int(b7.context.get("bite", 0)) == 7 and is_equal_approx(float(b7.engine_config.precision.warning_seconds), 0.3) and FarmFishing.validate_context(b7.context, "rod_test", 100000), "bite 7 的旧记录照旧核对得过（预兆照旧 0.3 秒）")
		var down8: Dictionary = c.context.duplicate(true)
		down8.bite = 7
		check(not FarmFishing.validate_context(down8, "rod_test", 100000), "把 bite 8 改成 7 核对不过")
	if c.ok:
		var sid := str(c.context.encounter.species_id)
		var want_sig := FarmFishing.signature_of(sid)
		check(want_sig in ["leap", "burrow", "run", "spin", "feint"] and str(c.engine_config.get("signature", {}).get("kind", "")) == want_sig, "bite 8 引擎配置带这种鱼的招牌动作：" + want_sig)
		var b6: Dictionary = FarmFishing.prepare_context(host, "rod_test", 9, false, 0.0, 0, 3, 0, false, true, false, false, true, FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {}, FarmFishing.FISH_POOL_VERSION, 6)
		check(b6.ok and int(b6.context.get("bite", 0)) == 6 and not b6.engine_config.get("signature", {}).has("snag_drift") and b6.engine_config.get("tug", {}).has("kick_spread") and FarmFishing.validate_context(b6.context, "rod_test", 100000), "bite 6 的旧记录照旧核对得过（缠住不往回退、磨断照 3 秒换算前）")
		var down7: Dictionary = c.context.duplicate(true)
		down7.bite = 6
		check(not FarmFishing.validate_context(down7, "rod_test", 100000), "把 bite 8 的记录写成 bite 6 也核对不过")
		var b5: Dictionary = FarmFishing.prepare_context(host, "rod_test", 9, false, 0.0, 0, 3, 0, false, true, false, false, true, FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {}, FarmFishing.FISH_POOL_VERSION, 5)
		var sig5 := FarmFishing.signature_for(5, want_sig)
		check(b5.ok and int(b5.context.get("bite", 0)) == 5 and b5.engine_config.get("tug", {}) == FarmFishing.BITE4_TUG and b5.engine_config.get("signature", {}) == sig5 and FarmFishing.validate_context(b5.context, "rod_test", 100000), "bite 5 的旧记录照旧核对得过（拉扯和招牌动作数值照 bite 5）")
		var down6: Dictionary = c.context.duplicate(true)
		down6.bite = 5
		check(not FarmFishing.validate_context(down6, "rod_test", 100000), "把 bite 6 改成 5 核对不过")
		var e6 = Engine3.new()
		check(e6.configure(c.engine_config, 7, "bite8").is_empty() and Engine3.new().configure(b6.engine_config, 7, "bite6").is_empty(), "引擎认 bite 8、bite 6 的配置")
		var b4: Dictionary = FarmFishing.prepare_context(host, "rod_test", 9, false, 0.0, 0, 3, 0, false, true, false, false, true, FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {}, FarmFishing.FISH_POOL_VERSION, 4)
		check(b4.ok and int(b4.context.get("bite", 0)) == 4 and not b4.engine_config.has("signature") and b4.engine_config.get("tug", {}) == FarmFishing.BITE4_TUG and FarmFishing.validate_context(b4.context, "rod_test", 100000), "bite 4 的旧记录照旧核对得过（没有招牌动作）")
		var down5: Dictionary = c.context.duplicate(true)
		down5.bite = 4
		check(not FarmFishing.validate_context(down5, "rod_test", 100000), "把 bite 5 改成 4 核对不过")
		check(FarmFishing.reel_for(1, 5) > FarmFishing.reel_for(1, 4) and is_equal_approx(FarmFishing.reel_for(1, 4), FarmFishing.reel_speed_for(1)) and is_equal_approx(FarmFishing.reel_for(3, 5), FarmFishing.reel_speed_for(3)), "bite 5 一星鱼收线快一截，别的星照旧")
	# 60 种鱼每种都配了一种招牌动作
	var no_sig := []
	for id in FarmFishing.ecology().species:
		if not FarmFishing.signature_of(str(id)) in ["leap", "burrow", "run", "spin", "feint"]: no_sig.append(id)
	check(no_sig.is_empty() and FarmFishing.ecology().species.size() >= 60, "每种鱼都有招牌动作：" + str(no_sig))
	var b3: Dictionary = FarmFishing.prepare_context(host, "rod_test", 9, false, 0.0, 0, 3, 0, false, true, false, false, true, FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {}, FarmFishing.FISH_POOL_VERSION, 3)
	check(b3.ok and int(b3.context.get("bite", 0)) == 3 and not b3.engine_config.has("tug") and near(float(b3.engine_config.escape_grace), 1.5) and FarmFishing.validate_context(b3.context, "rod_test", 100000), "bite 3 的旧记录照旧核对得过，引擎照原来算（没有拉扯手感）")
	if c.ok:
		var down: Dictionary = c.context.duplicate(true)
		down.bite = 3
		check(not FarmFishing.validate_context(down, "rod_test", 100000), "把 bite 6 改成 3 核对不过（引擎配置哈希对不上）")
	if not c.ok: return
	var run_until := func(e, seconds: float, left: bool, right: bool) -> void:
		for i in int(seconds * 100.0): e.advance(0.01, left, right)
	# 开头不逃：鱼往外跑得很快（0.4 秒就到边），1.5 秒里还在，过了才跑
	var fast: Dictionary = c.engine_config.duplicate(true)
	fast.escape_speed = 0.5
	for grace in [true, false]:
		var cfg := fast.duplicate(true)
		if not grace: cfg.erase("escape_grace")
		var e = Engine3.new()
		check(e.configure(cfg, 7, "bite3_grace").is_empty(), "引擎认 bite 3 的配置")
		while e.snapshot().state != "BITE": e.advance(0.01)
		e.pull_hook()
		run_until.call(e, 1.0, false, false)
		if grace:
			check(str(e.snapshot().state) == "FIGHT" and float(e.snapshot().depth) <= 1.0, "开头 1 秒鱼冲到边上也不算跑")
			run_until.call(e, 0.6, false, false)
			check(str(e.snapshot().result.get("reason", "")) == "escaped", "过了 1.5 秒才跑掉")
		else:
			check(str(e.snapshot().result.get("reason", "")) == "escaped", "没有开头不逃时 1 秒内就跑了")
	# 宝箱进度：必有宝箱，先拉对再拉错，进度先涨后退
	var chest: Dictionary = c.engine_config.duplicate(true)
	chest.treasure_chance = 1.0
	var t = Engine3.new()
	t.configure(chest, 7, "bite3_chest")
	while t.snapshot().state != "BITE": t.advance(0.01)
	t.pull_hook()
	for i in 60:
		var d := int(t.snapshot().swim_direction)
		t.advance(0.01, d > 0, d < 0)
	var up := float(t.snapshot().treasure_progress)
	var wrong := 0
	for i in 40:
		var d := int(t.snapshot().swim_direction)
		if d == 0 or str(t.snapshot().state) != "FIGHT": continue
		t.advance(0.01, d < 0, d > 0)
		wrong += 1
	var down := float(t.snapshot().treasure_progress)
	check(up > 0.1 and wrong > 0 and down < up and t.snapshot().has("treasure_ratio"), "宝箱进度拉对时涨（%.2f），拉错时退（%.2f）" % [up, down])


func test_random_bite() -> void:
	# 咬钩随机（2026-11-12 用户定）：bite 2 的抛竿等待 4～20 秒、挂饵 ×0.5、试探 1～3 次、每次 0.5～1.5 秒，宝箱 10%。
	var Engine2 = load("res://core/fishing_session.gd")
	var host := {"runtime_map_id": "functional_farm", "site_id": "stream", "day": 3, "season": "spring", "minute": 600, "weather": "sun",
		"player_position": [0, 0], "verified_gates": {"bridge_repaired": false}, "area": "cicada_forest"}
	var waits := []; var counts := {}; var gaps_ok := true; var all_ok := true; var engine_ok := true; var bait_ok := true
	for seq in range(2, 62):
		var plain: Dictionary = FarmFishing.prepare_context(host, "rod_test", seq, false, 0.0, 0, 3, 0, false, true, false, false, true, 1, FarmFishing.TUNING_VERSION, 0, [], {}, 1, 2)
		var baited: Dictionary = FarmFishing.prepare_context(host, "rod_test", seq, true, 0.0, 0, 3, 0, false, true, false, false, true, 1, FarmFishing.TUNING_VERSION, 0, [], {}, 1, 2)
		if not plain.ok or not baited.ok or not FarmFishing.validate_context(plain.context, "rod_test", 100000) or int(plain.context.get("bite", 0)) != 2:
			all_ok = false
			continue
		var cfg: Dictionary = plain.engine_config
		waits.append(float(cfg.wait_seconds))
		counts[int(cfg.tease_count)] = true
		for gap in cfg.tease_gaps:
			if float(gap) < 0.5 or float(gap) > 1.5: gaps_ok = false
		if absf(float(baited.engine_config.wait_seconds) - float(cfg.wait_seconds) * 0.5) > 0.001: bait_ok = false
		if absf(float(cfg.treasure_chance) - 0.10) > 0.0001 and float(cfg.treasure_chance) != 0.0: all_ok = false
		# 引擎里从抛竿到咬钩的时间正好是等待加上每次试探的间隔
		if seq < 12:
			var engine = Engine2.new()
			if not engine.configure(cfg, FarmFishing.seed_for("rod_test", seq), "bite_test").is_empty():
				engine_ok = false
				continue
			var total := float(cfg.wait_seconds)
			var teases := int(cfg.tease_count) + (2 if str(cfg.style) == "cunning" else 0)
			for i in teases: total += float(cfg.tease_gaps[i])
			var steps := 0
			while engine.snapshot().state != "BITE" and steps < 4000:
				engine.advance(0.01)
				steps += 1
			if absf(steps * 0.01 - total) > 0.03: engine_ok = false
	check(all_ok, "咬钩随机的抛竿记录都核对得过、记着 bite 2")
	check(waits.min() >= 4.0 and waits.max() <= 20.0 and waits.max() - waits.min() > 8.0, "没挂饵等 4～20 秒，而且每竿不一样")
	check(bait_ok, "挂饵（蚯蚓）等待正好 ×0.5")
	check(counts.has(1) and counts.has(3) and not counts.has(0) and not counts.has(4), "试探 1～3 次都出现过")
	check(gaps_ok, "每次试探间隔在 0.5～1.5 秒")
	check(engine_ok, "引擎里从抛竿到咬钩的时间是等待加每次试探间隔")
	var again: Dictionary = FarmFishing.prepare_context(host, "rod_test", 7, false, 0.0, 0, 3, 0, false, true, false, false, true, 1, FarmFishing.TUNING_VERSION, 0, [], {}, 1, 2)
	var first: Dictionary = FarmFishing.prepare_context(host, "rod_test", 7, false, 0.0, 0, 3, 0, false, true, false, false, true, 1, FarmFishing.TUNING_VERSION, 0, [], {}, 1, 2)
	check(float(again.engine_config.wait_seconds) == float(first.engine_config.wait_seconds) and again.engine_config.tease_gaps == first.engine_config.tease_gaps, "同一竿算两次一样（读档不变）")
	var old: Dictionary = FarmFishing.prepare_context(host, "rod_test", 7, false, 0.0, 0, 3, 0, false, true, false, false, true, 1, FarmFishing.TUNING_VERSION, 0, [], {}, 1)
	check(old.ok and not old.context.has("bite") and float(old.engine_config.wait_seconds) == 1.0 and not old.engine_config.has("tease_gaps"), "旧记录（没有 bite）照旧固定等 1 秒")
	var seeker: Dictionary = FarmFishing.prepare_context(host, "rod_test", 7, false, 0.0, 0, 3, 0, false, true, false, true, true, 1, FarmFishing.TUNING_VERSION, 0, [], {}, 1, 2)
	check(seeker.ok and (float(seeker.engine_config.treasure_chance) == 0.0 or absf(float(seeker.engine_config.treasure_chance) - 0.20) < 0.0001), "寻宝天赋宝箱 20%")
	var forged: Dictionary = first.context.duplicate(true)
	forged.erase("bite")
	check(not FarmFishing.validate_context(forged, "rod_test", 100000), "把 bite 删掉就核对不过")
	check(not FarmFishing.prepare_context(host, "rod_test", 7, false, 0.0, 0, 3, 0, false, false, false, false, false, 1, FarmFishing.TUNING_VERSION, 0, [], {}, 1, 2).ok, "旧式（不记尺寸）的抛竿不能用 bite 2")


func test_bait_effects() -> void:
	var eco: Dictionary = FarmFishing.ecology()
	var rod := Names.id("和竿")
	var host := {"runtime_map_id": "functional_farm", "site_id": "stream", "day": 3, "season": "spring", "minute": 600, "weather": "sun",
		"player_position": [0, 0], "verified_gates": {"bridge_repaired": false}, "area": "cicada_forest"}
	# 毛钩在溪流里更容易上大鱼：同一竿尺寸只会一样或更大，200 竿里总有变大的
	var fly := Names.id("毛钩")
	var bigger := 0; var smaller := 0
	for seq in range(2, 202):
		var a := _ctx(host, seq, true, 2, {"rod": rod})
		var b := _ctx(host, seq, true, 2, {"rod": rod, "bait": fly})
		if not a.ok or not b.ok or str(a.context.encounter.species_id) != str(b.context.encounter.species_id): continue
		if int(b.context.size_cm) > int(a.context.size_cm): bigger += 1
		if int(b.context.size_cm) < int(a.context.size_cm): smaller += 1
	check(bigger > 10 and smaller == 0, "毛钩在溪流里：200 竿里 %d 竿更大，没有更小的" % bigger)
	var pond: Dictionary = host.duplicate(true)
	pond.site_id = "pond"; pond.area = "farm"
	var changed := 0
	for seq in range(2, 102):
		var a := _ctx(pond, seq, true, 2, {"rod": rod})
		var b := _ctx(pond, seq, true, 2, {"rod": rod, "bait": fly})
		if a.ok and b.ok and int(a.context.size_cm) != int(b.context.size_cm): changed += 1
	check(changed == 0, "毛钩在池塘里不加大鱼")
	# 拟饵小鱼：猛冲型的鱼更爱咬
	var lure := Names.id("拟饵小鱼")
	var sea: Dictionary = host.duplicate(true)
	sea.site_id = "sea"; sea.area = "shionone_beach"
	var rush_plain := 0; var rush_lure := 0
	for seq in range(2, 402):
		var a := _ctx(sea, seq, true, 2, {"rod": rod})
		var b := _ctx(sea, seq, true, 2, {"rod": rod, "bait": lure})
		if a.ok and str(eco.species[a.context.encounter.species_id].engine_style) == "rush": rush_plain += 1
		if b.ok and str(eco.species[b.context.encounter.species_id].engine_style) == "rush": rush_lure += 1
	check(rush_lure > rush_plain and rush_plain > 0, "拟饵小鱼在海边 400 竿：猛冲型 %d → %d" % [rush_plain, rush_lure])
	# 对不上的记录核对不过
	check(not _ctx(host, 5, true, 0, {"rod": rod}).ok, "和竿配 0 级对不上")
	check(not _ctx(host, 5, false, 2, {"rod": rod, "bait": fly}).ok, "没挂饵却记了饵")
	check(not _ctx(host, 5, true, 0, {"bait": fly}).ok, "竹竿记了饵")
	check(not _ctx(host, 5, false, 2, {"rod": rod, "tackle": Names.id("铅坠")}).ok, "和竿记了钓具")
	check(not _ctx(host, 5, false, 0, {"rod": FarmFishing.plain_rod()}).ok, "竹竿不该记进去")
	check(not _ctx(host, 5, false, 2, {"rod": rod, "hook": "x"}).ok, "多余的项不行")
	var good := _ctx(host, 5, true, 6, {"rod": Names.id("碳素竿"), "bait": fly, "tackle": Names.id("铅坠")})
	check(good.ok and FarmFishing.validate_context(good.context, "rod_test", 100000), "碳素竿加毛钩加铅坠的记录核对得过")
	var forged: Dictionary = good.context.duplicate(true)
	forged.gear.erase("tackle")
	check(not FarmFishing.validate_context(forged, "rod_test", 100000), "改掉钓具就核对不过")
	check(FarmFishing.prepare_context(host, "rod_test", 5, false, 0.0, 1, 3).ok, "没有记竿的旧记录（旧钓竿等级）照原样核对")
	for calm in [0.2 + 0.2, 0.3 + 0.2]:
		var both: Dictionary = FarmFishing.prepare_context(host, "rod_test", 6, false, calm, 1, 3)
		check(both.ok and FarmFishing.validate_context(both.context, "rod_test", 100000), "烤鱼和钓运护身符同时生效（收线张力 %.1f）也能抛竿、记录核对得过" % calm)
	check(not FarmFishing.prepare_context(host, "rod_test", 5, false, 0.0, 7, 3).ok, "超过 6 级的不行")

## 钓鱼难度分层（2026-11-15，bite 6）：每种鱼一个难度值；越难拽得越猛、张力涨得越快、破绽越短；玩家技能、竿、料理让它好钓一点。
func test_bite6_difficulty() -> void:
	var eco: Dictionary = FarmFishing.ecology()
	var bad := []
	var legend_min := 999.0
	for id in eco.species:
		var stars := int(eco.species[id].difficulty_stars)
		var d := FarmFishing.difficulty_of(str(id), stars)
		if d < 10.0 or d > 110.0 or not FarmFishing._diffs.has(str(id)): bad.append([id, d])
		if stars == 5: legend_min = minf(legend_min, d)
	check(bad.is_empty() and legend_min >= 90.0, "每种鱼都在物品表写了难度值（10～110），五星传说鱼 90 以上：" + str(bad))
	# 同一份 bite 5 的配置，按难度 20 和 105 换算
	var host := {"runtime_map_id": "functional_farm", "site_id": "stream", "day": 3, "season": "spring", "minute": 600, "weather": "sun",
		"player_position": [0, 0], "verified_gates": {"bridge_repaired": false}, "area": "cicada_forest"}
	var c5: Dictionary = FarmFishing.prepare_context(host, "rod_test", 9, false, 0.0, 0, 3, 0, false, true, false, false, true, FarmFishing.TREASURE_POOL_VERSION, FarmFishing.TUNING_VERSION, FarmFishing.JUNK_RULE_VERSION, [], {}, FarmFishing.FISH_POOL_VERSION, 5)
	check(c5.ok, "bite 5 对照配置")
	if not c5.ok: return
	var tuned := func(d: float, level: int, rod: int, food: float) -> Dictionary:
		var cfg: Dictionary = c5.engine_config.duplicate(true)
		FarmFishing.tune_bite6(cfg, 6, d, level, rod, food)
		return cfg
	var easy: Dictionary = tuned.call(20.0, 0, 0, 0.0)
	var hard: Dictionary = tuned.call(105.0, 0, 0, 0.0)
	check(float(hard.tension_gain) > float(easy.tension_gain) and float(hard.tug.surge_kick) > float(easy.tug.surge_kick) * 5.0 and float(hard.signature.opening_seconds) < float(easy.signature.opening_seconds)
		and float(hard.signature.omen_seconds) < float(easy.signature.omen_seconds) and float(hard.escape_speed) > float(easy.escape_speed), "难的鱼：张力涨得快、猛拽大得多、破绽和预兆短、松线跑得快")
	var Eng = load("res://core/fishing_session.gd")
	check(Eng.validate_config(easy).is_empty() and Eng.validate_config(hard).is_empty() and Eng.validate_config(tuned.call(110.0, 10, 6, 0.5)).is_empty() and Eng.validate_config(tuned.call(10.0, 0, 0, 0.0)).is_empty(), "换算后的配置引擎都收")
	var grown: Dictionary = tuned.call(105.0, 10, 6, 0.3)
	check(float(grown.tension_gain) < float(hard.tension_gain) and float(grown.signature.opening_seconds) > float(hard.signature.opening_seconds) and float(grown.tug.overload_seconds) > float(hard.tug.overload_seconds) and float(grown.tug.surge_kick) < float(hard.tug.surge_kick), "技能 10 级、碳素竿、吃了料理：张力涨得慢、破绽长、扛得久、猛拽小")
	var bite5_again: Dictionary = c5.engine_config.duplicate(true)
	FarmFishing.tune_bite6(bite5_again, 5, 105.0, 10, 6, 0.3)
	check(bite5_again == c5.engine_config, "bite 5 以前不换算")
	# bite 7（2026-11-15 缠水草的代价）：难鱼缠住时往回退得快、磨断得快；技能和竿让线扛得久；bite 6 不带 snag_drift、磨断时间照 3 秒
	var t7 := func(d: float, level: int, rod: int, bite: int = 7) -> Dictionary:
		var cfg: Dictionary = c5.engine_config.duplicate(true)
		FarmFishing.tune_bite6(cfg, bite, d, level, rod, 0.0)
		return cfg
	var e7: Dictionary = t7.call(20.0, 0, 0)
	var h7: Dictionary = t7.call(105.0, 0, 0)
	var g7: Dictionary = t7.call(105.0, 10, 6)
	var o6: Dictionary = t7.call(105.0, 10, 6, 6)
	check(float(h7.signature.snag_drift) > float(e7.signature.snag_drift) and float(h7.signature.snag_limit) < float(e7.signature.snag_limit) and float(e7.signature.snag_drift) > 0.0, "bite 7：难的鱼缠住时往回退得快、磨断得快")
	check(float(g7.signature.snag_limit) > float(h7.signature.snag_limit) and is_equal_approx(float(g7.signature.snag_drift), float(h7.signature.snag_drift)), "技能 10 级、碳素竿：磨断得慢（往回退的速度只看鱼）")
	check(not o6.signature.has("snag_drift") and is_equal_approx(float(o6.signature.snag_limit), float(c5.engine_config.signature.snag_limit)), "bite 6 不带缠住往回退，磨断时间不换算")
	check(Eng.validate_config(h7).is_empty() and Eng.validate_config(g7).is_empty(), "bite 7 换算后的配置引擎都收")
	# bite 8（2026-11-15 用户：“钓鱼没什么难度”、预兆反应不过来）：预兆、转身至少 0.6 秒（按物品表难度值，不受校准和劲头影响）；
	# 破绽和累了的空当和 bite 7 一样长（不靠缩短反应时间变难）；难度改从猛拽来：劲头大的一竿、招牌动作校准得多的更狠
	var t8 := func(d: float, vigor: float, sig: String, level: int = 0, rod: int = 0) -> Dictionary:
		var cfg: Dictionary = c5.engine_config.duplicate(true)
		cfg.signature.kind = sig
		FarmFishing.tune_bite6(cfg, 8, d, level, rod, 0.0, vigor)
		return cfg
	var omens_ok := true
	var all_valid := true
	for sig in ["leap", "burrow", "run", "spin", "feint"]:
		for d in [10.0, 50.0, 90.0, 110.0]:
			for vg in [0.0, 1.0]:
				var x: Dictionary = t8.call(d, vg, sig)
				if float(x.signature.omen_seconds) < 0.6 or float(x.precision.warning_seconds) < 0.6 or float(x.precision.turn_seconds) < 0.6: omens_ok = false
				if not Eng.validate_config(x).is_empty() or not Eng.validate_config(t8.call(d, vg, sig, 10, 6)).is_empty(): all_valid = false
	check(omens_ok, "bite 8：每一招、每种难度、每种劲头，预兆和转身都至少 0.6 秒")
	check(all_valid, "bite 8 换算后的配置引擎都收")
	var h7l: Dictionary = c5.engine_config.duplicate(true)
	h7l.signature.kind = "leap"
	FarmFishing.tune_bite6(h7l, 7, 105.0, 0, 0, 0.0)
	var h8: Dictionary = t8.call(105.0, 0.5, "leap")
	check(is_equal_approx(float(h8.signature.opening_seconds), float(h7l.signature.opening_seconds)) and is_equal_approx(float(h8.precision.fatigue_seconds), float(h7l.precision.fatigue_seconds)) and float(h8.signature.omen_seconds) > float(h7l.signature.omen_seconds) * 1.5, "bite 8：破绽和累了的空当和 bite 7 一样长，预兆长得多")
	check(float(t8.call(90.0, 1.0, "leap").tug.surge_kick) > float(t8.call(90.0, 0.0, "leap").tug.surge_kick) and float(t8.call(90.0, 0.5, "spin").tug.surge_kick) > float(t8.call(90.0, 0.5, "leap").tug.surge_kick), "bite 8：劲头大的一竿猛拽更狠；打转校准得多，同一难度值猛拽比跃出狠")
	check(float(t8.call(105.0, 0.5, "leap", 10, 6).tug.surge_kick) < float(h8.tug.surge_kick), "bite 8：技能和竿照旧让猛拽变小")
	# bite 9（2026-11-15 主管定：手上功夫值钱、开场别冤死）：头 3 秒只试探（一星照旧快）、第一招七折、钻窝打完给破绽；
	# 破绽和累了的空当按物品表难度值、最少 0.25 秒；累了的空当收得多；预兆照旧至少 0.6 秒；劲头比 bite 8 小
	var t9 := func(d: float, vigor: float, sig: String, level: int = 0, rod: int = 0) -> Dictionary:
		var cfg: Dictionary = c5.engine_config.duplicate(true)
		cfg.signature.kind = sig
		FarmFishing.tune_bite6(cfg, 9, d, level, rod, 0.0, vigor)
		return cfg
	var ok9 := true
	var valid9 := true
	for sig in ["leap", "burrow", "run", "spin", "feint"]:
		for d in [10.0, 50.0, 90.0, 110.0]:
			for vg in [0.0, 1.0]:
				var x: Dictionary = t9.call(d, vg, sig)
				if float(x.signature.omen_seconds) < 0.6 or float(x.precision.warning_seconds) < 0.6 or float(x.precision.turn_seconds) < 0.6: ok9 = false
				if float(x.signature.opening_seconds) < 0.25 or float(x.precision.fatigue_seconds) < 0.25: ok9 = false
				if not Eng.validate_config(x).is_empty() or not Eng.validate_config(t9.call(d, vg, sig, 10, 6)).is_empty(): valid9 = false
	check(ok9, "bite 9：预兆和转身至少 0.6 秒，破绽和累了的空当至少 0.25 秒")
	check(valid9, "bite 9 换算后的配置引擎都收")
	var h9: Dictionary = t9.call(105.0, 0.5, "leap")
	check(is_equal_approx(float(h9.signature.first_rest), 3.0) and is_equal_approx(float(h9.signature.first_scale), 0.7) and int(h9.signature.burrow_opening) == 1 and float(h9.precision.burst_reel) > float(h8.precision.burst_reel) * 1.5, "bite 9：头 3 秒只试探、第一招七折、钻窝给破绽、累了的空当收得多")
	check(float(h9.precision.fatigue_seconds) < float(h8.precision.fatigue_seconds) and is_equal_approx(float(t9.call(105.0, 0.0, "leap").precision.fatigue_seconds), float(t9.call(105.0, 1.0, "leap").precision.fatigue_seconds)), "bite 9：难鱼累了的空当比 bite 8 短，且只看难度值（劲头不影响）")
	var gap8 := float(t8.call(90.0, 1.0, "leap").tug.surge_kick) / float(t8.call(90.0, 0.0, "leap").tug.surge_kick)
	var gap9 := float(t9.call(90.0, 1.0, "leap").tug.surge_kick) / float(t9.call(90.0, 0.0, "leap").tug.surge_kick)
	check(gap9 > 1.0 and gap9 < gap8, "bite 9：劲头的随机比 bite 8 小（猛拽最大比最小 %.2f 倍，bite 8 是 %.2f 倍）" % [gap9, gap8])
	var one: Dictionary = c5.engine_config.duplicate(true)
	one.precision.difficulty = 1
	FarmFishing.tune_bite6(one, 9, 20.0, 0, 0, 0.0)
	check(is_equal_approx(float(one.signature.first_rest), float(c5.engine_config.signature.first_rest)), "一星鱼照旧很快出第一招（不用头 3 秒）")
	# bite 10（2026-11-16 传说鱼开场别冤死）：五星鱼第一招单独放轻（legend_first_scale），别的鱼照 bite 9
	var five: Dictionary = c5.engine_config.duplicate(true)
	five.precision.difficulty = 5
	var five9: Dictionary = five.duplicate(true)
	FarmFishing.tune_bite6(five, 10, 105.0, 0, 0, 0.0)
	FarmFishing.tune_bite6(five9, 9, 105.0, 0, 0, 0.0)
	var four10: Dictionary = c5.engine_config.duplicate(true)
	four10.precision.difficulty = 4
	FarmFishing.tune_bite6(four10, 10, 80.0, 0, 0, 0.0)
	check(is_equal_approx(float(five.signature.first_scale), float(FarmFishing.BITE10.legend_first_scale)) and float(five.signature.first_scale) < float(five9.signature.first_scale) and is_equal_approx(float(four10.signature.first_scale), 0.7), "bite 10：传说鱼第一招比 bite 9 轻，四星照旧七折")
	var r1 := FarmFishing.vigor_roll_for("rod_test", 9)
	check(r1 >= 0.0 and r1 < 1.0 and is_equal_approx(r1, FarmFishing.vigor_roll_for("rod_test", 9)) and not is_equal_approx(r1, FarmFishing.vigor_roll_for("rod_test", 10)), "这一竿的劲头从存档编号和第几竿派生，同一竿复算不变")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_bite6_difficulty()
	test_rods()
	test_bait_effects()
	test_random_bite()
	test_bite3()
	test_new_gear_effects()
	test_time_while_waiting()
	test_rod_gift()
	test_fish_pool_version()
	print("Clear farm rod: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

extends "res://tests/clear_farm/social_loop_base.gd"
## 56 人社交闭环（2026-11-10，路线图 M1-06）之一：检查脚本（tools/data/social_loop_audit.gd）硬问题为零——
## 生日、喜好、370 个心愿、370 段剧情、1601 封来信和原件、物品来源对得上，每人每天找得到，第一年的链两年里接得上。
## 第一年的链实走在 test_clear_farm_social_year，约定、婚后在 test_clear_farm_social_ties。

var audit


func _initialize() -> void:
	_started = Time.get_ticks_msec()
	test_audit()
	_lap("检查脚本")
	print("Clear farm social loop: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_audit() -> void:
	audit = Audit.new()
	audit.run()
	for line in audit.errors: push_error("社交闭环硬问题：" + str(line))
	check(audit.errors.is_empty(), "社交闭环检查没有硬问题（%d 条）" % audit.errors.size())
	check(audit.people.size() == 56 and audit.wishes.size() == 370 and audit.events.size() == 370, "56 人、370 个心愿、370 段剧情都查到了")
	# 2026-11-22 村民新稿：第一年会碰到的交物心愿个数照新稿算（1、3 心里的交物类）。
	var early_give := 0
	for id in Villagers.ids():
		for star in ["1", "3"]:
			if str(Villagers.person(id).wishes[star].kind) == "give": early_give += 1
	check(int(audit.summary.get("wish_first_year_give", 0)) == early_give, "第一年会碰到的交物心愿都查过了：%d" % early_give)
	# 原来写死“交物心愿只剩 2 个、卡季节的只有 1 个”是绑定旧内容的计数，按新稿不可能成立；换成规则（主管 2026-11-22 定，不是放宽）：
	# 第一年能碰到的交物心愿，要的东西第一年都弄得到；带季节限制的，检查脚本按第一年各季来源核对，拿不到的记成硬问题（“第一年拿不到”）。
	check(not audit.errors.any(func(line): return "第一年拿不到" in str(line) or "没有常规来源" in str(line)), "第一年碰到的交物心愿要的东西那时都弄得到")
	check(not audit.mismatches.any(func(line): return "不是开春就有的东西" in str(line)), "1 心要交的都是开春就有的东西")
	check(audit.chain.size() == 56 and audit.chain.values().all(func(c): return int(c.first2) > 0 and int(c.first4) > 0), "56 人的 2 心、4 心剧情两年里都接得上")
	# 1、3 心的谢礼逐人不同（2026-11-10）：同一个人的 1 心和 3 心不再给一样的东西，同一户的人也各给各的。
	var same := []
	var by_home := {}
	for id in Villagers.ids():
		var r1: Dictionary = Config.WISH_INFO[id]["1"][1].get("items", {})
		var r3: Dictionary = Config.WISH_INFO[id]["3"][1].get("items", {})
		if not r1.is_empty() and r1 == r3: same.append(Villagers.name_of(id))
		var household := str(Villagers.person(id).household)
		for r in [r1, r3]:
			if r.is_empty(): continue
			var key := household + "|" + str(r)
			if by_home.has(key): same.append("%s 和 %s" % [Villagers.name_of(id), by_home[key]])
			by_home[key] = Villagers.name_of(id)
	check(same.is_empty(), "1 心、3 心的谢礼每人、每次都不一样：" + str(same))

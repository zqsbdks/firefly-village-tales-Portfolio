extends SceneTree
## 家里的电视（用户 2026-11-13 定）：runtime/tv_programs.gd 的天气预报和每周七档节目。
const TV = preload("res://runtime/tv_programs.gd")
const Loc = preload("res://runtime/localization.gd")
const Village = preload("res://runtime/villagers.gd")
const Arena = preload("res://core/battle_arena.gd")
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func text_of(p: Dictionary) -> String:
	return "\n".join(p.lines)


func _initialize() -> void:
	# 天气预报：今天、明天两句，七种天气说法各不相同，文字都在文本表里
	var seen := {}
	for w in TV.WEATHERS:
		var f: Dictionary = TV.forecast(w, w)
		check(f.lines.size() == 2 and str(f.lines[0]) == Loc.t("tv.weather.today." + w) and str(f.lines[1]) == Loc.t("tv.weather.tomorrow." + w), "天气预报：%s 今天、明天两句" % w)
		seen[str(f.lines[0])] = true
	check(seen.size() == TV.WEATHERS.size(), "七种天气说法各不相同")
	# 周一到周日七档
	for d in range(1, 8):
		check(str(TV.program(d).show) == TV.SHOWS[d - 1], "第 %d 天是%s" % [d, TV.SHOWS[d - 1]])
	# 第一年每档每季四期，各不相同、没有缺字、不是重播
	var by := {}
	for day in range(1, 113):
		var p: Dictionary = TV.program(day)
		var key := "%s|%d" % [p.show, (day - 1) / 28]
		if not by.has(key): by[key] = {}
		by[key][text_of(p)] = true
		check(not text_of(p).contains("【") and not text_of(p).contains(Loc.t("tv.rerun")), "第 %d 天%s有内容、不缺字" % [day, p.show])
	for key in by: check(by[key].size() == 4, "%s 这一季四期不重样" % key)
	# 料理：说清材料去哪弄，教不教菜谱只说去哪学，不送
	var cook: Dictionary = TV.program(1)
	check(cook.lines.size() >= 3 and (str(cook.lines[-1]) == Loc.t("tv.cook.basic") or str(cook.lines[-1]).contains("菜谱")), "料理节目最后说菜谱哪儿学（不送菜谱）")
	check(str(cook.get("icon", "")) != "", "料理节目画面上有那道菜的小图")
	# 虫、鱼、农事都说了在哪（2026-11-22 电视文字换成新稿，关键词跟着换）
	check(text_of(TV.program(2)).contains("露面") and text_of(TV.program(3)).contains("抛竿") and (text_of(TV.program(4)).contains("买得到") or text_of(TV.program(4)).contains("买不着")), "虫、鱼、农事都说了去哪找")
	# 村里一周：春 6 日（周六）预告春 8 日的马戏团
	var circus := Village.festival_on("spring", 8)
	check(text_of(TV.program(6)).contains(str(Village.festival(circus).name)), "周六预告这周的节日")
	# 斗虫：相克和对战规则一致
	var battle: Dictionary = TV.program(7)
	var me := str(Arena.ELEMENTS[0])
	var good := ""
	for other in Arena.ELEMENTS:
		if Arena.element_multiplier(me, other) > 1.0: good = other
	check(str(battle.lines[0]).begins_with("%s系克着%s系好打" % [me, good]), "斗虫节目的相克和对战规则一致")
	# 超自然虫的传说期（2026-11-13）：修好后山小祠以后单数周的周二讲，见过的不讲，没修好照常讲虫
	check(not TV.program(9).has("legend"), "后山小祠没修好：第 2 周周二照常讲虫")
	var ctx := {"spirit": true, "caught": []}
	var tale: Dictionary = TV.program(9, ctx)
	check(tale.has("legend") and str(tale.lines[0]) == Loc.t("tv.legend.intro") and str(tale.lines[1]) == Loc.t("tv.legend." + str(TV.LEGENDS[tale.legend])), "修好以后第 2 周周二讲一段传说")
	check(not TV.program(2, ctx).has("legend") and not TV.program(16, ctx).has("legend"), "双数周的周二照常讲虫")
	var names: Array = TV.LEGENDS.keys()
	var last: String = names[-1]
	var only := {"spirit": true, "caught": names.slice(0, names.size() - 1)}
	check(str(TV.program(9, only).get("legend", "")) == last and str(TV.program(23, only).get("legend", "")) == last, "见过的不再讲，只剩没见过的那种")
	check(not TV.program(9, {"spirit": true, "caught": names}).has("legend"), "十种都见过了就不讲传说")
	for n in names: check(not Loc.t("tv.legend." + str(TV.LEGENDS[n])).begins_with("tv."), "传说 %s 在文本表里" % n)
	var told := {}
	for w in 40:
		var p2: Dictionary = TV.program(9 + 7 * w, ctx)
		if p2.has("legend"): told[p2.legend] = true
	check(told.size() == names.size(), "一轮下来十种传说都讲得到")
	print("Clear farm tv: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

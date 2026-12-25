extends SceneTree
## 56 人社交闭环检查（路线图 M1-06）：跑 tools/data/social_loop_audit.gd，把结果写成报告。在项目根目录运行：
##   写报告：godot --headless --path . -s res://tools/data/check_social_loop.gd
##   只检查（不写文件；有硬问题退出码 1）：后面加 -- --check
## 报告：reports/social_loop_m1_06/社交闭环检查.md（概况、硬问题、原件和游戏对不上的、提醒、逐人一览、第一年心愿和剧情）。
const Audit = preload("res://tools/data/social_loop_audit.gd")
const Village = preload("res://runtime/villagers.gd")
const OUT_DIR := "res://reports/social_loop_m1_06"
const OUT := OUT_DIR + "/社交闭环检查.md"


func _init() -> void:
	var check_only := "--check" in OS.get_cmdline_user_args()
	var a = Audit.new()
	a.run()
	print("社交闭环检查：硬问题 %d、原件对不上 %d、提醒 %d" % [a.errors.size(), a.mismatches.size(), a.notes.size()])
	for line in a.errors: print("  硬问题：", line)
	if not check_only:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
		var f := FileAccess.open(OUT, FileAccess.WRITE)
		f.store_string(report(a))
		f.close()
		print("报告写到 ", OUT)
	quit(1 if not a.errors.is_empty() else 0)


static func _cell(text: Variant) -> String:
	return str(text).replace("|", "／").replace("\n", " ")


static func report(a) -> String:
	var out := []
	out.append("# 56 人社交闭环检查（路线图 M1-06）")
	out.append("")
	out.append("由 `tools/data/check_social_loop.gd` 生成，别手改；检查做什么见 `tools/data/social_loop_audit.gd` 开头。")
	out.append("对照的原件：`docs/design_source/npc_v4_1/source_v3_3/farm_npc_characters_v3_3.json`（人物、礼物方向、370 段剧情）、`all_npc_odd_heart_wishes_v4_1.json`（370 个心愿）。")
	out.append("")
	out.append("## 一、概况")
	out.append("")
	out.append("- 村民 %d 人，生日每季 %s 人。" % [int(a.summary.get("people", 0)), str(a.summary.get("birthdays_per_season", []))])
	var w: Dictionary = a.summary.get("wishes", {})
	out.append("- 心愿 370 个：交物 %d、商量 %d、约定 %d、在家 %d；第一年会碰到的交物心愿 %d 个，要交的东西第一年都拿得到，卡季节的 %d 个。" % [int(w.get("give", 0)), int(w.get("talk", 0)), int(w.get("meet", 0)), int(w.get("home", 0)), int(a.summary.get("wish_first_year_give", 0)), int(a.summary.get("wish_seasonal", 0))])
	out.append("- 好感剧情 %d 段，其中 %d 段标题跟着修订稿改过；第一年走得完“1 心心愿 → 2 心剧情 → 3 心心愿 → 4 心剧情”的 %d 人。" % [int(a.summary.get("events", 0)), int(a.summary.get("event_titles_changed", 0)), int(a.summary.get("chain_first_year", 0))])
	out.append("- 来信：%s。" % str(a.summary.get("mail", {})))
	out.append("- 硬问题 %d 条、原件和游戏对不上 %d 条、提醒 %d 条。" % [a.errors.size(), a.mismatches.size(), a.notes.size()])
	out.append("")
	out.append("## 二、硬问题（演不了、拿不到、数据坏了）")
	out.append("")
	if a.errors.is_empty(): out.append("没有。")
	for line in a.errors: out.append("- " + str(line))
	out.append("")
	out.append("## 三、原件和现在游戏对不上的")
	out.append("")
	if a.mismatches.is_empty(): out.append("没有。")
	for line in a.mismatches: out.append("- " + str(line))
	out.append("")
	out.append("## 四、提醒（不卡，但要知道）")
	out.append("")
	if a.notes.is_empty(): out.append("没有。")
	for line in a.notes: out.append("- " + str(line))
	out.append("")
	out.append("## 五、逐人一览")
	out.append("")
	out.append("| 村民 | 生日 | 原件礼物方向 | 最爱（点名的） | 1 心心愿：要交 → 谢礼 | 3 心心愿：类别 → 谢礼 | 2 心剧情最早 | 4 心剧情最早 | 链最早走完 |")
	out.append("|---|---|---|---|---|---|---|---|---|")
	var wish_of := {}
	for row in a.wishes: wish_of["%s|%d" % [str(row.npc), int(row.star)]] = row
	var event_of := {}
	for row in a.events: event_of[str(row.id)] = row
	for p in a.people:
		var w1: Dictionary = wish_of.get("%s|1" % str(p.id), {})
		var w3: Dictionary = wish_of.get("%s|3" % str(p.id), {})
		var e2: Dictionary = event_of.get("%s.heart_02" % str(p.id), {})
		var e4: Dictionary = event_of.get("%s.heart_04" % str(p.id), {})
		out.append("| %s | %s | %s | %s | %s → %s | %s%s → %s | %s（%s） | %s（%s） | %s |" % [_cell(p.name), _cell(p.get("birthday", "")), _cell(p.get("direction", "")), _cell(p.get("love", "")),
			_cell(w1.get("need", "")), _cell(w1.get("reward", "")),
			_cell(Audit.KIND_NAMES.get(str(w3.get("kind", "")), "")), ("（%s）" % _cell(w3.get("need", ""))) if str(w3.get("kind", "")) == "give" else "", _cell(w3.get("reward", "")),
			_cell(Audit.day_text(int(e2.get("first", 0)))), _cell(e2.get("when", "")), _cell(Audit.day_text(int(e4.get("first", 0)))), _cell(e4.get("when", "")),
			_cell(Audit.day_text(int(a.chain.get(str(p.id), {}).get("first4", 0))))])
	out.append("")
	out.append("## 六、全部心愿要交的东西")
	out.append("")
	out.append("只列交物心愿（%d 个）。“第一年”是按第一年常规来源推得到；1、3 心另查不卡季节。" % a.wishes.filter(func(w): return str(w.get("kind", "")) == "give").size())
	out.append("")
	out.append("| 村民 | 心 | 心愿 | 要交 | 谢礼 | 第一年拿得到 |")
	out.append("|---|---|---|---|---|---|")
	for row in a.wishes:
		if str(row.kind) != "give": continue
		out.append("| %s | %d | %s | %s | %s | %s |" % [_cell(row.name), int(row.star), _cell(row.title), _cell(row.need), _cell(row.reward), "是" if row.first_year else "否"])
	out.append("")
	out.append("## 七、全部好感剧情的触发")
	out.append("")
	out.append("“最早”是从开局算起条件第一次凑得齐的日子（不看好感够不够）。有备注的是生成时照剧本文字对不上、取了近似的。")
	out.append("")
	out.append("| 村民 | 心 | 剧情 | 地点 | 时候 | 最早 | 备注 |")
	out.append("|---|---|---|---|---|---|---|")
	for row in a.events:
		out.append("| %s | %d | %s | %s | %s | %s | %s |" % [_cell(row.name), int(row.heart), _cell(row.title), _cell(row.where), _cell(row.when), _cell(Audit.day_text(int(row.first))), _cell("；".join(row.notes))])
	out.append("")
	return "\n".join(out)

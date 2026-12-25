extends "res://tests/clear_farm/test_clear_farm_battle_ai.gd"
## 给虫子取名字（2026-11-16 用户：“还要加一个给虫子取名字的功能”，入口在虫箱）：
## 名字的规则（去空格、长度）；取名、改名、清空的命令；存读档、没取过名字的存档照常读、坏名字的存档读不进；
## 放进拿出虫包名字还在；斗虫战报里叫名字；界面上详情里的改名按钮、输入框边打边截、第一次问只问一次、
## 派虫虫卡、状态栏、战后小结都显示名字。
## 一次来好几只合成一张列表（每只一行、都能留空、一条命令一起记）；融合出的新虫能沿用原来的名字；虫没了名字跟着清掉。
const InsectNames = preload("res://runtime/insect_names.gd")
const ShowScript = preload("res://ui/battle/battle_show.gd")
const FocusNav = preload("res://ui/components/focus_nav.gd")

class NameFarm extends "res://ui/clear_farm/farm.gd":
	pass


## 假的虫子模块：只有一只活动的虫（查“还在的虫”用）。
class OneBug:
	func snapshot() -> Dictionary:
		return {"bugs": {"bug:box": {}}}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	call_deferred("names")


func names() -> void:
	rules()
	session_side()
	await ui_side()
	await cage_side()
	print("CLEAR FARM INSECT NAMES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func rules() -> void:
	check(InsectNames.clean("  小黑　") == "小黑" and InsectNames.clean("\t小 黑\n") == "小 黑", "去掉首尾空格（全角也算）和换行制表，中间的空格留着")
	check(InsectNames.clean("   ") == "" and InsectNames.clean("　　") == "", "全是空格就是空的（不取名）")
	check(InsectNames.width("小黑") == 4 and InsectNames.width("Rex") == 3 and InsectNames.width("小黑Rex") == 7, "汉字算两格，英文字母算一格")
	check(InsectNames.fits("一二三四五六") and not InsectNames.fits("一二三四五六七"), "最长 6 个汉字")
	check(InsectNames.fits("abcdefghijkl") and not InsectNames.fits("abcdefghijklm"), "最长 12 个英文字母")
	check(InsectNames.fits("") and InsectNames.clipped("一二三四五六七八") == "一二三四五六" and InsectNames.clipped("ab cd") == "ab cd", "输入框边打边截到合规，不动空格")
	check(InsectNames.valid_book({}) and InsectNames.valid_book({"bug:1": "小黑", "bug:2": ""}), "名字表：空的、问过没取的都合法")
	check(not InsectNames.valid_book({"bug:1": " 小黑"}) and not InsectNames.valid_book({"bug:1": "一二三四五六七"}) and not InsectNames.valid_book({"": "a"}) and not InsectNames.valid_book({"bug:1": 3}) and not InsectNames.valid_book([]),
		"名字表：带首尾空格、超长、空编号、不是文字、不是表都不合法")
	check(InsectNames.shown("小黑", "锹形虫") == "小黑" and InsectNames.shown("", "锹形虫") == "锹形虫", "取了名字显示名字，没取显示虫种名")
	var book := {"bug:1": "小黑", "bug:2": "", "bug:3": "Rex"}
	check(InsectNames.pruned(book, {"bug:1": true, "bug:3": true}) == {"bug:1": "小黑", "bug:3": "Rex"} and book.size() == 3, "清名字：只留还在的虫，不改原来那张表")
	check(is_same(InsectNames.pruned(book, {"bug:1": true, "bug:2": true, "bug:3": true, "bug:4": true}), book) and InsectNames.pruned(null, {}) == {}, "没有要清的原样返回")


func bug_row(s, id: String) -> Dictionary:
	for row in s.view().insects:
		if str(row.id) == id: return row
	return {}


## 在一层层的字典里找带这个键的那一层（改存档用）。
func holder_of(data: Variant, key: String) -> Variant:
	if data is Dictionary:
		if data.has(key): return data
		for k in data:
			var found = holder_of(data[k], key)
			if found != null: return found
	return null


func session_side() -> void:
	var s = new_session()
	# 还在的虫：虫箱里的、捕虫笼、临时笼、养蛊瓮里的、赌虫输掉被扣着的（能赢回来）都算，名字都留着。
	var alive: Dictionary = s._insect_alive({"insect_storage": {"bug:cage": {}}, "insect_porch": {"bug:porch": {}}, "gu_jars": {"plot": {"bugs": {"bug:jar": {}}}}, "dojo": {"held": {"3": {"bug": {"id": "bug:held"}}}}}, {"insects": OneBug.new()})
	var alive_ids: Array = alive.keys(); alive_ids.sort()
	check(alive_ids == ["bug:box", "bug:cage", "bug:held", "bug:jar", "bug:porch"], "还在的虫：虫箱、捕虫笼、临时笼、养蛊瓮、被守关人扣着的 " + str(alive_ids))
	check(["sleep", "insect_release", "insect_fuse", "gu_open", "battle_finish"].all(func(a): return a in InsectNames.PRUNE_AFTER), "放走、融合、开瓮、打完一场之后清名字，过夜兜底")
	var bug := one_insect(s)
	check(bug != "", "抓到一只成虫")
	if bug == "": return
	var kind := str(bug_row(s, bug).name)
	check(str(bug_row(s, bug).nickname) == "" and not bug_row(s, bug).name_asked and not s._snapshot().has("insect_names"), "刚捉到的虫没有名字、没问过，存档里也没有名字表")
	# 没取过名字的存档（就是旧档的样子）照常存读。
	var plain: String = temp_root + "/names_plain.json"
	check(s.save_game(plain).get("ok", false), "没取名字的存档能存")
	var old = Session.new(); old.configure_map("clear_farm")
	check(old.load_game(plain).get("ok", false) and str(bug_row(old, bug).nickname) == "", "没有名字表的存档照常读，虫显示虫种名")
	# 取名、改名。
	var named: Dictionary = run(s, "insect_name", {"insect_id": bug, "name": "  小黑 "})
	check(str(named.get("result", {}).get("insect_name", {}).get("name", "")) == "小黑", "取名：去掉首尾空格")
	check(str(bug_row(s, bug).nickname) == "小黑" and bug_row(s, bug).name_asked and str(bug_row(s, bug).name) == kind, "虫带上了名字，虫种名不变")
	run(s, "insect_name", {"insect_id": bug, "name": "Rex"})
	check(str(bug_row(s, bug).nickname) == "Rex", "随时能改")
	# 不合规的拦住，原来的名字不动。
	check(str(s.command("insect_name", {"insect_id": bug, "name": "一二三四五六七"}).get("error", "")) == "insect_name_too_long", "超过 6 个汉字不行")
	check(str(s.command("insect_name", {"insect_id": bug, "name": "abcdefghijklm"}).get("error", "")) == "insect_name_too_long", "超过 12 个英文字母不行")
	check(str(s.command("insect_name", {"insect_id": bug, "name": 7}).get("error", "")) == "invalid_insect_name", "名字得是文字")
	check(str(s.command("insect_name", {"insect_id": "bug:nobody", "name": "小黑"}).get("error", "")) == "unknown_insect", "没有这只虫")
	check(str(bug_row(s, bug).nickname) == "Rex", "没取成的不改原来的名字")
	# 清空：恢复虫种名，但算问过了。
	run(s, "insect_name", {"insect_id": bug, "name": "   "})
	check(str(bug_row(s, bug).nickname) == "" and bug_row(s, bug).name_asked, "全是空格就是清空：显示虫种名，算问过了")
	run(s, "insect_name", {"insect_id": bug, "name": "小黑"})
	# 一次给好几只取名（第一次放进虫箱时的那张列表）：一条命令一起记，有一只不对整条不算。
	var mate := one_insect(s)
	check(mate != "" and mate != bug, "抓到第二只成虫")
	if mate != "" and mate != bug:
		check(str(s.command("insect_name_many", {"names": {bug: "阿大", mate: "一二三四五六七"}}).get("error", "")) == "insect_name_too_long" and str(bug_row(s, bug).nickname) == "小黑" and not bug_row(s, mate).name_asked,
			"一起取名：有一只太长，整条不算，别的也不改")
		check(str(s.command("insect_name_many", {"names": {bug: "阿大", "bug:nobody": "阿二"}}).get("error", "")) == "unknown_insect" and str(bug_row(s, bug).nickname) == "小黑", "一起取名：有一只不是自己的虫，整条不算")
		check(str(s.command("insect_name_many", {"names": {}}).get("error", "")) == "invalid_insect_name" and str(s.command("insect_name_many", {"names": [bug]}).get("error", "")) == "invalid_insect_name"
			and str(s.command("insect_name_many", {"names": {bug: 3}}).get("error", "")) == "invalid_insect_name", "一起取名：空表、不是表、名字不是文字都不行")
		var many: Dictionary = run(s, "insect_name_many", {"names": {bug: " 阿大 ", mate: "  "}})
		check(many.get("result", {}).get("insect_names", {}) == {bug: "阿大", mate: ""}, "一起取名：各自去掉首尾空格")
		check(str(bug_row(s, bug).nickname) == "阿大" and str(bug_row(s, mate).nickname) == "" and bug_row(s, mate).name_asked, "填了的取上名字；留空的不取，但算问过了")
		run(s, "insect_name", {"insect_id": bug, "name": "小黑"})
	# 放进拿出虫包，名字还在。
	if s.command("insect_bag", {"insect_id": bug, "put": false}).get("ok", false):
		check(str(bug_row(s, bug).nickname) == "小黑", "拿出虫包名字还在")
		run(s, "insect_bag", {"insect_id": bug, "put": true})
	check(str(bug_row(s, bug).nickname) == "小黑", "放进虫包名字还在")
	# 存读档。
	var file: String = temp_root + "/names.json"
	check(s.save_game(file).get("ok", false), "取了名字的存档能存")
	var again = Session.new(); again.configure_map("clear_farm")
	check(again.load_game(file).get("ok", false) and str(bug_row(again, bug).nickname) == "小黑", "读档后名字还在")
	# 坏档：名字表里放一个超长的名字，读不进。
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var data: Dictionary = JSON.parse_string(doc.payload)
	var at = holder_of(data, "insect_names")
	check(at != null and str(at.insect_names.get(bug, "")) == "小黑", "名字存在存档的名字表里，按虫的编号记")
	if at != null:
		at.insect_names[bug] = "一二三四五六七八九十"
		doc.payload = JSON.stringify(data); doc.checksum = str(doc.payload).sha256_text()
		var bad: String = temp_root + "/names_bad.json"
		var out := FileAccess.open(bad, FileAccess.WRITE); out.store_string(JSON.stringify(doc)); out.close()
		var broken = Session.new(); broken.configure_map("clear_farm")
		check(str(broken.load_game(bad).get("error", "")) == "invalid_insect_names", "名字不合规的存档读不进")
	# 斗虫：战后说明里叫它的名字。
	home(s)
	var started: Dictionary = s.command("battle_start", {"insect_id": bug})
	check(started.get("ok", false), "开一场练习赛 " + str(started.get("error", "")))
	if started.get("ok", false):
		check(str(s.battle_arena.snapshot().actors[0].get("label", "")) == "小黑", "对局里我方的虫叫取的名字")
		while s.battle_arena.snapshot().result.is_empty(): s.battle_arena.advance(0.5)
		var done: Dictionary = s.command("battle_finish", {"session_id": started.session_id})
		var report: Dictionary = done.get("result", {}).get("report", {})
		var text := str(report.get("headline", "")) + str(report.get("why", "")) + "".join(report.get("reasons", []))
		check("小黑" in text and not ("我方" + kind) in text, "战后说明里写名字 " + str(report.get("headline", "")))


func texts_of(node: Node) -> Array:
	var out := []
	for child in node.get_children():
		if child is Label or child is Button: out.append(str(child.text))
		out.append_array(texts_of(child))
	return out


func ui_side() -> void:
	seed(20261116)
	var farm = NameFarm.new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	root.add_child(farm)
	farm.set_process(false)
	farm.save_root = "user://insect_names_ui/"
	check(farm.start_new_game().get("ok", false), "新局")
	StartKit.give_old(farm.session)
	var bug := one_insect(farm.session)
	check(bug != "", "抓到一只成虫")
	if bug == "":
		farm.queue_free(); await process_frame
		return
	farm._sync_view()
	farm.focused = true
	farm._close_modal()
	var kind := str(farm._insect_entry(bug).name)
	check(farm._insect_name(bug) == kind and farm._bug_title(farm._insect_entry(bug)) == kind, "没取名字的到处显示虫种名")
	# 一、虫子详情里名字旁边的笔：点开输入框，边打边截，确认后各处改过来。
	farm.show_insect_detail(bug)
	var layer: Control = farm.insect_detail
	check(is_instance_valid(layer) and layer.find_child("detail_rename", true, false) != null and layer.find_child("detail_species", true, false) == null, "详情里名字旁边有改名的笔；没取名字时不另写虫种名")
	layer.find_child("detail_rename", true, false).pressed.emit()
	check(farm.modal_kind == "insect_rename", "点笔弹出取名的小窗口")
	var input: LineEdit = farm.modal.find_child("insect_name_input", true, false)
	check(input != null and input.text == "" and input.placeholder_text == kind, "输入框空着，底纹是虫种名")
	input.text = "一二三四五六七八"; input.text_changed.emit(input.text)
	check(input.text == "一二三四五六", "输入框边打边截到 6 个汉字")
	input.text = "小黑"
	farm.modal.find_child("insect_name_save", true, false).pressed.emit()
	check(not is_instance_valid(farm.modal) and str(farm._insect_entry(bug).nickname) == "小黑", "点“就叫这个”取好名字，窗口关掉")
	layer = farm.insect_detail
	check(str(layer.find_child("detail_name", true, false).text) == "小黑" and str(layer.find_child("detail_species", true, false).text) == kind, "详情里写名字，底下小字是虫种名")
	check(farm._insect_name(bug) == "小黑" and farm._bug_title(farm._insect_entry(bug)) == "小黑（%s）" % kind, "提示里叫名字；列表里名字后面带虫种名")
	# 回车也能确认；清空恢复虫种名。
	layer.find_child("detail_rename", true, false).pressed.emit()
	input = farm.modal.find_child("insect_name_input", true, false)
	check(input.text == "小黑" and input.has_selection() and input.get_selected_text() == "小黑", "改名时输入框里是现在的名字，整个选中（直接打字就换掉）")
	input.text = "大将"; input.text_submitted.emit(input.text)
	check(str(farm._insect_entry(bug).nickname) == "大将" and not is_instance_valid(farm.modal), "回车确认")
	farm.insect_detail.find_child("detail_rename", true, false).pressed.emit()
	farm.modal.find_child("insect_name_none", true, false).pressed.emit()
	check(str(farm._insect_entry(bug).nickname) == "" and farm.insect_detail.find_child("detail_species", true, false) == null and str(farm.insect_detail.find_child("detail_name", true, false).text) == kind, "点“不要名字”清空，恢复显示虫种名")
	# 太长的名字（绕过输入框直接提交）：给提示，名字不变。
	farm._save_insect_name(bug, "一二三四五六七")
	check(str(farm._insect_entry(bug).nickname) == "" and "太长" in str(farm.message), "太长的名字取不成，有提示 " + str(farm.message))
	InsectDetailClose.close(farm)
	# 二、第一次问：问过的不再问；没问过的弹一次，能直接跳过。
	farm.ask_insect_names([bug])
	check(farm.modal_kind != "insect_rename", "问过（取过又清空）的虫不再问")
	var second := one_insect(farm.session)
	farm._sync_view()
	farm._close_modal()
	if second != "" and second != bug:
		check(farm.insect_names_pending([bug, second]) == [second], "只有没问过的要问")
		var went := [false]
		farm.ask_insect_names([bug, second], func(): went[0] = true)
		check(farm.modal_kind == "insect_rename" and farm.modal.find_child("insect_name_none", true, false) != null, "新来的虫弹取名窗口，有“先不取”")
		farm.modal.find_child("insect_name_none", true, false).pressed.emit()
		check(not is_instance_valid(farm.modal) and went[0] and farm._insect_entry(second).name_asked and str(farm._insect_entry(second).nickname) == "", "点“先不取”直接跳过，记下问过了，接着做后面的事")
		farm.ask_insect_names([second])
		check(farm.modal_kind != "insect_rename", "跳过的也不再问")
	else: check(false, "抓到第二只成虫")
	# 三、斗虫里显示：派虫虫卡、状态栏、解说用的称呼、战后小结。
	farm._save_insect_name(bug, "小黑")
	farm.start_match("practice")
	var show = farm.battle_canvas
	check(show is ShowScript and show.phase == "dispatch", "开练习赛")
	if show is ShowScript and show.phase == "dispatch":
		var card: Dictionary = show.dispatch_info.cards.filter(func(c): return str(c.id) == bug)[0]
		check(str(card.get("nick", "")) == "小黑" and str(card.name) == kind, "派虫信息里带名字，虫种名照旧")
		show.lots.skip()
		check(str(show._cards[bug].info.nick) == "小黑", "虫卡上写名字")
		show._on_pick(bug); show._on_button("send")
		check(str(show.content_visuals.get("nicks", {}).get(bug, "")) == "小黑", "派上台后把名字交给对局画面")
		farm._advance_battle(0.1) # 画面拿到第一帧对局才摆出两只虫
		check(show.phase == "prefight" and str(show.nicks[0]) == "小黑" and show.shown_name(0) == "小黑" and str(show.names[0]) == kind and str(show.nicks[1]) == "", "状态栏、解说叫名字；骨架和动作还是按虫种名找；对方没有名字")
		check(str(show.cutscene._info[0].get("nick", "")) == "小黑", "对决画面的名牌带名字")
		show._on_button("fight")
		show._on_button("skip")
		for frame in 4000:
			if farm.battle_id.is_empty(): break
			farm._advance_battle(0.1)
		check(farm.battle_id.is_empty() and farm.modal_kind == "battle_report", "打完弹战后小结")
		if is_instance_valid(farm.modal):
			var lines := "".join(texts_of(farm.modal)) + str(farm.modal_text.text if is_instance_valid(farm.modal_text) else "")
			check("小黑" in lines, "战后小结里写名字 " + lines.left(60))
	farm._close_modal()
	# 四、一次来好几只：不连着弹，合成一张列表，每只一行，都能留空。
	var third := one_insect(farm.session)
	var fourth := one_insect(farm.session)
	var fifth := one_insect(farm.session)
	farm._sync_view()
	farm._close_modal()
	if third != "" and fourth != "" and fifth != "" and [bug, second, third, fourth, fifth].all(func(id): return [bug, second, third, fourth, fifth].count(id) == 1):
		var after := [0]
		farm.ask_insect_names([bug, third, fourth], func(): after[0] += 1)
		var first_row: LineEdit = farm.modal.find_child("insect_name_input_0", true, false) if is_instance_valid(farm.modal) else null
		var second_row: LineEdit = farm.modal.find_child("insect_name_input_1", true, false) if is_instance_valid(farm.modal) else null
		check(farm.modal_kind == "insect_rename" and first_row != null and second_row != null and farm.modal.find_child("insect_name_input_2", true, false) == null, "一次来两只没问过的：只弹一个窗口，列表里每只一行（问过的不在里面）")
		if first_row != null and second_row != null:
			check(first_row.placeholder_text == str(farm._insect_entry(third).name) and first_row.text == "" and second_row.text == "", "每行都空着，底纹是各自的虫种名")
			check("".join(texts_of(farm.modal)).contains(str(farm._insect_entry(fourth).name)) and farm.modal.find_child("insect_name_save", true, false) != null and farm.modal.find_child("insect_name_none", true, false) != null, "每行写着虫种名；底下有“好了”和“都先不取”")
			# 手柄：方向键在行之间挪，在输入框上按确认出屏幕键盘，键盘打的字照样边打边截。
			await process_frame
			check(FocusNav.current(farm.modal) == first_row, "窗口一开焦点在第一行的输入框")
			farm._pad_ui("move_down")
			check(FocusNav.current(farm.modal) == second_row, "手柄往下挪到第二行的输入框")
			farm._pad_ui("move_up")
			check(FocusNav.current(farm.modal) == first_row, "往上挪回第一行")
			farm._pad_ui("interact")
			check(is_instance_valid(farm.screen_keyboard), "在输入框上按确认出屏幕键盘")
			if is_instance_valid(farm.screen_keyboard):
				for ch in "一二三四五六七": farm.screen_keyboard.type_char(ch)
				check(first_row.text == "一二三四五六", "屏幕键盘打的字也截到 6 个汉字")
				farm.close_screen_keyboard()
			first_row.text = ""
			first_row.grab_focus()
			first_row.text = "一二三四五六七八"; first_row.text_changed.emit(first_row.text)
			check(first_row.text == "一二三四五六", "列表里的输入框也边打边截")
			first_row.text = "阿一"; first_row.text_submitted.emit(first_row.text)
			check(is_instance_valid(farm.modal) and farm.modal_kind == "insect_rename" and str(farm._insect_entry(third).nickname) == "" and after[0] == 0, "列表里回车是跳到下一行，不是确认")
			farm.modal.find_child("insect_name_save", true, false).pressed.emit()
			check(not is_instance_valid(farm.modal) and after[0] == 1, "点“好了”窗口关掉，接着做后面的事（只接一次）")
			check(str(farm._insect_entry(third).nickname) == "阿一" and str(farm._insect_entry(fourth).nickname) == "" and farm._insect_entry(fourth).name_asked, "填了的取上名字；留空的不取，也算问过了")
			farm.ask_insect_names([third, fourth])
			check(farm.modal_kind != "insect_rename", "列表里问过的都不再问")
		# 融合出来的新虫：原来两只取过的名字能点一下沿用（没取过的那只不出按钮）。
		farm.ask_insect_names([fifth], Callable(), {fifth: ["小黑", ""]})
		var reuse: Button = farm.modal.find_child("insect_name_reuse_0_0", true, false) if is_instance_valid(farm.modal) else null
		check(reuse != null and "小黑" in reuse.text and farm.modal.find_child("insect_name_reuse_0_1", true, false) == null, "融合出的新虫：输入框旁边有“沿用「小黑」”，没取过名字的那只不出按钮")
		if reuse != null:
			reuse.pressed.emit()
			var only: LineEdit = farm.modal.find_child("insect_name_input_0", true, false)
			check(only.text == "小黑", "点一下就填上原来的名字")
			only.text_submitted.emit(only.text)
			check(not is_instance_valid(farm.modal) and str(farm._insect_entry(fifth).nickname) == "小黑", "只有一行时回车就是确认")
	else: check(false, "再抓到三只成虫")
	# 养蛊开瓮的窗口和回放提示：取了名字的叫名字，没取的叫虫种名。
	farm.gu_names = {"a": "瓢虫", "b": "锹形虫"}; farm.gu_nicks = {"a": "小黑"}
	check(farm._gu_called("a") == "小黑" and farm._gu_called("b") == "锹形虫" and farm._gu_called("draw", "平局") == "平局", "养蛊开瓮：取了名字的叫名字，没取的叫虫种名")
	farm.queue_free()
	await process_frame


## 带捕虫笼的存档（现在的新开局都是）：笼里的虫第一次放进虫箱时问名字，问完回到箱子；笼里的虫取的名字装回笼子也在；放走的虫名字清掉。
func cage_side() -> void:
	var farm = NameFarm.new()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	root.add_child(farm)
	farm.set_process(false)
	farm.save_root = "user://insect_names_cage/"
	check(farm.start_new_game().get("ok", false), "新局（开局没有网）")
	var s = farm.session
	s.autosave_path = temp_root + "/insect_names_cage_auto.json"
	home(s); run(s, "sleep")
	var got := false
	for k in 6:
		at_site(s, "ahu_insect_shop")
		s.advance_time(300.0, false)
		at_site(s, "ahu_insect_shop")
		if s.command("npc_gift", {"gift_id": "ahu_welcome"}).get("ok", false):
			got = true
			break
	check(got and s._cage_mode(s._snapshot()) and s._snapshot().get("insect_storage", {}).size() == 1, "领到捉虫套件：有笼子，笼里一只瓢虫")
	if not got:
		farm.queue_free(); await process_frame
		return
	var caged := str(s._snapshot().insect_storage.keys()[0])
	check(not s.view().insect_storage[0].name_asked and str(s.view().insect_storage[0].nickname) == "", "笼里的虫还没问过名字")
	goto(s, "home", Vector2(184, 200))
	farm._apply_area()
	farm._sync_view()
	farm.focused = true
	farm._close_modal()
	# 还在笼里的虫也问得了名字（融合出来的新虫先进笼子，当场问，这时还知道原来两只叫什么）；提示里叫得出它的虫种名。
	check(farm.insect_names_pending([caged]) == [caged] and farm._insect_name(caged) == str(s.view().insect_storage[0].name) and farm._insect_name(caged) != "虫子", "笼里的虫：能问名字，提示里叫虫种名")
	farm.ask_insect_names([caged], Callable(), {caged: ["旧名", ""]})
	check(farm.modal_kind == "insect_rename" and farm.modal.find_child("insect_name_reuse_0_0", true, false) != null and "".join(texts_of(farm.modal)).contains(str(s.view().insect_storage[0].name)), "笼里的虫弹得出取名列表，带“沿用”按钮")
	farm._close_modal() # 不答就关掉：不算问过，放进虫箱时照样问
	farm.show_insect_box("home:11,11")
	var view = farm.insect_box_view
	check(is_instance_valid(view), "打开家里的虫箱")
	if is_instance_valid(view):
		view._put_all()
		check(farm.modal_kind == "insect_rename" and not view.visible, "笼里的放进来：第一次进虫箱的虫弹取名窗口，箱子先让开")
		if farm.modal_kind == "insect_rename":
			var input: LineEdit = farm.modal.find_child("insect_name_input_0", true, false)
			input.text = "阿瓢"; input.text_submitted.emit(input.text)
			check(not is_instance_valid(farm.modal) and str(farm._insect_entry(caged).nickname) == "阿瓢", "取好名字，窗口关掉")
			view._process(0.05)
			check(view.visible, "问完回到箱子")
		view._put_all()
		check(farm.modal_kind != "insect_rename", "再点一次不再问")
		# 从箱子里点虫：详情面板要在箱子那一层上面（原来加在界面层，被箱子盖住）；点笔改名时箱子让开，改完面板回来。
		farm.show_insect_detail(caged)
		check(is_instance_valid(farm.insect_detail) and farm.insect_detail.get_parent() == view.get_parent() and farm.insect_detail.z_index > 0, "箱子里打开的详情面板盖在箱子上面")
		# 右页：“练习赛”“放进虫包”这排按钮固定在页脚，不用往下滚；没有能喂的东西那行字横着写。
		await process_frame
		var flight: Label = farm.insect_detail.find_child("detail_flight", true, false)
		var badges: Control = farm.insect_detail.find_child("detail_badges", true, false)
		var size_badge: Control = badges.get_child(0)
		check(flight.get_line_count() == 1 and badges.get_rect().size.y == size_badge.size.y
			and size_badge.size.y == farm.settings.ui_size(14), "飞行档横排一行，体型徽章保持原高")
		var practice: Control = farm.insect_detail.find_child("detail_practice", true, false)
		var scrolled := false
		var up: Node = practice.get_parent() if practice != null else null
		while up != null:
			if up is ScrollContainer: scrolled = true
			up = up.get_parent()
		var cover: Control = farm.insect_detail.find_child("DetailCover", true, false)
		check(practice != null and not scrolled and cover.get_global_rect().encloses(practice.get_global_rect()), "“练习赛”这排按钮固定在右页页脚，在本子里面、不用滚")
		var no_food: Control = farm.insect_detail.find_child("detail_no_food", true, false)
		check(no_food == null or no_food.size.x > 60.0, "没有能喂的东西那行字横着写，不挤成一个字一行")
		farm.insect_detail.find_child("detail_rename", true, false).pressed.emit()
		check(farm.modal_kind == "insect_rename" and not view.visible, "点笔改名：箱子让开，露出取名窗口")
		var again: LineEdit = farm.modal.find_child("insect_name_input", true, false)
		again.text = "瓢将军"; again.text_submitted.emit(again.text)
		check(str(farm._insect_entry(caged).nickname) == "瓢将军" and is_instance_valid(farm.insect_detail) and str(farm.insect_detail.find_child("detail_name", true, false).text) == "瓢将军", "改完详情面板回来，写新名字")
		view._process(0.05)
		check(view.visible, "箱子也回来了")
		# 大场景不挂文字签，名字数据与详情沿用原功能。
		check(not view.bugs[caged].has("tag") and str(view._bug(caged).nickname) == "瓢将军", "箱内不挂文字签，名字保留")
		view._process(0.05)
		check(str(farm.insect_detail.find_child("detail_name", true, false).text) == "瓢将军", "详情仍显示自取名字")
		run(s, "insect_name", {"insect_id": caged, "name": ""})
		farm._sync_view(); view._refresh()
		check(not view.bugs[caged].has("tag") and str(view._bug(caged).nickname) == "", "清空名字后视图同步、箱内仍无文字")
		run(s, "insect_name", {"insect_id": caged, "name": "瓢将军"})
		farm._sync_view(); view._refresh()
		check(not view.bugs[caged].has("tag") and str(view._bug(caged).nickname) == "瓢将军", "再取名后视图同步、箱内仍无文字")
		preload("res://ui/clear_farm/insect_detail.gd").close(farm)
		# 装回笼子，名字跟着走；笼子列表里也带名字。
		if s.command("insect_store", {"insect_id": caged, "put": true}).get("ok", false):
			farm._sync_view()
			var rows: Array = farm.state.get("insect_storage", []).filter(func(r): return str(r.id) == caged)
			check(rows.size() == 1 and str(rows[0].nickname) == "瓢将军" and rows[0].name_asked, "装回笼子名字还在")
			run(s, "insect_move", {"insect_id": caged, "box_id": "home:11,11"})
			farm._sync_view()
			check(str(farm._insect_entry(caged).nickname) == "瓢将军" and farm.insect_names_pending([caged]).is_empty(), "再放进虫箱名字还在，也不再问")
		# 存读档名字还在；放走的虫，名字跟着从表里清掉。
		var file: String = temp_root + "/names_cage.json"
		var back = Session.new(); back.configure_map("clear_farm")
		check(s.save_game(file).get("ok", false) and back.load_game(file).get("ok", false) and str(back._snapshot().get("insect_names", {}).get(caged, "")) == "瓢将军", "带笼子的存档存读后名字还在")
		var freed: Dictionary = s.command("insect_release", {"insect_id": caged})
		check(freed.get("ok", false) and not s._snapshot().get("insect_names", {}).has(caged), "放走的虫，名字从表里清掉 " + str(freed.get("error", "")))
	farm.queue_free()
	await process_frame


## 关详情面板（详情脚本的静态函数）。
class InsectDetailClose:
	static func close(farm) -> void:
		preload("res://ui/clear_farm/insect_detail.gd").close(farm)

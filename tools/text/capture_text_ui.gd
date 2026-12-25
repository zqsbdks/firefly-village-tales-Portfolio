extends SceneTree
## 文字放不放得下（文本会话，2026-11-11）：开新档，依次打开建人物、手账各页、最长的村民对白、最长的信、
## 最长的剧情句和选项、商店、信箱、风物志、惊蛰宫、节日小节目、盖章赛报名，每屏截图，并逐个查看得见的文字控件：
## 超出屏幕、文字比控件宽（会被截断或挤出）、行数超过能显示的行数。只看不改玩法。
## 用法：Godot_console --path . --resolution 1280x720 --position -6000,-6000 --script res://tools/text/capture_text_ui.gd -- <输出目录> [只拍名字里含这几个字的屏]
## 输出：<目录>/NN_名字.png 和 <目录>/overflow.json。

const Notebook = preload("res://ui/clear_farm/notebook.gd")
const Economy = preload("res://runtime/game_economy.gd")
const Village = preload("res://runtime/villagers.gd")
const FestivalYears = preload("res://runtime/festival_years.gd")

var farm
var out_dir := ""
var report := []
var only := ""  # 第二个参数：只存名字里含这几个字的截图（别的照样打开，只是不存、不查）


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir() + "/text_capture"
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")


func _wait(n := 3) -> void:
	for i in n: await process_frame


func _run() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://text_capture/"
	root.add_child(farm)
	await _wait()
	farm.text_speed = 0.0
	farm.show_create_character()
	await _shot("00_建人物")
	print("TEXT 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	_fill_bag()
	await _shot("01_农场界面")
	for page in Notebook.ids():
		if page == "exit": continue
		farm.show_menu(page)
		await _shot("02_手账_" + page)
	# 最长的一句日常对白
	var talk := _longest_daily()
	farm._show_dialogue(talk.npc, {"name": talk.name, "text": talk.text, "gain": 45})
	await _shot("03_最长对白")
	# 最长的一封信
	var mail := _longest_mail()
	farm._show_letter({"title": mail.subject, "sender": mail.signoff, "day": 12, "body": mail.body, "signoff": mail.signoff})
	await _shot("04_最长的信")
	farm.show_mailbox()
	await _shot("05_信箱")
	# 剧情：最长的一句和最长的选项
	var story := _longest_story()
	farm.play_story("text_probe", story)
	await _wait(2)
	farm.story_view.advance()
	await _shot("06_剧情最长句")
	farm.story_view.advance()
	await _shot("07_剧情最长选项")
	if is_instance_valid(farm.story_view): farm.story_view.queue_free()
	await _wait(2)
	farm.show_shop("mira_grocery"); farm.finish_rows()
	await _shot("08_杂货店")
	farm.show_shop("laotie_blacksmith"); farm.finish_rows()
	await _shot("09_铁匠铺")
	farm.show_chronicle()
	await _shot("10_风物志")
	farm.show_temple()
	await _shot("11_惊蛰宫")
	farm._festival_annual_show(_annual_probe())
	await _shot("12_节日小节目")
	farm._show_dialogue("npc.asakura_masaomi", {"text": "今天天气不错。", "gain": 0}, true)  # 2026-11-16 村民面板去掉了
	await _shot("13_村民")
	farm._new_modal(farm._stamp_title(), "", "festival", farm._close_modal)
	farm._stamp_menu({"registration_open":true}, {"registered":true})
	await _shot("14_盖章赛报名")
	farm._stamp_host_say("decline")
	await _shot("15_盖章赛不参加")
	var file := FileAccess.open(out_dir + "/overflow.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	print("TEXT 完成，问题 ", report.size(), " 处，输出 ", out_dir)
	quit()


func _shot(name: String) -> void:
	if only != "" and not name.contains(only): return
	await _wait(4)
	var image := root.get_texture().get_image()
	image.save_png(out_dir + "/" + name + ".png")
	var view := root.get_visible_rect()
	var scale: float = float(image.get_width()) / 640.0
	_scan(root, name, Rect2(Vector2.ZERO, Vector2(640, 360)) if scale > 1.01 else view)


## 逐个查看得见的文字控件。
func _scan(node: Node, shot: String, view: Rect2) -> void:
	if node is CanvasItem and not node.is_visible_in_tree(): return
	if node is Label or node is Button:
		var text: String = node.text
		if text.strip_edges() != "":
			var rect: Rect2 = node.get_global_rect()
			var font: Font = node.get_theme_font("font")
			var size: int = node.get_theme_font_size("font_size")
			var widest := 0.0
			for line in text.split("\n"): widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
			var wraps: bool = node is Label and node.autowrap_mode != TextServer.AUTOWRAP_OFF
			var problems := []
			if not _inside_scroll(node) and (rect.position.x < view.position.x - 1 or rect.end.x > view.end.x + 1 or rect.position.y < view.position.y - 1 or rect.end.y > view.end.y + 1):
				problems.append("超出屏幕")
			if not wraps and widest > rect.size.x + 2:
				problems.append("比控件宽 %d/%d" % [int(widest), int(rect.size.x)])
			if node is Label and node.max_lines_visible > 0 and node.get_line_count() > node.max_lines_visible:
				problems.append("行数 %d 超过 %d" % [node.get_line_count(), node.max_lines_visible])
			if not problems.is_empty():
				report.append({"shot": shot, "node": str(node.get_path()).get_file(), "class": node.get_class(), "problems": problems,
					"rect": [int(rect.position.x), int(rect.position.y), int(rect.size.x), int(rect.size.y)], "text": text.left(80)})
	for child in node.get_children(): _scan(child, shot, view)


func _inside_scroll(node: Node) -> bool:
	var p := node.get_parent()
	while p != null:
		if p is ScrollContainer: return true
		p = p.get_parent()
	return false


func _fill_bag() -> void:
	var items: Dictionary = Economy.items()
	var names := []
	for id in items: names.append([str(items[id].get("name", "")).length() + str(items[id].get("description", "")).length() / 40, id])
	names.sort_custom(func(a, b): return a[0] > b[0])
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	for row in names.slice(0, 12): doc.state.slots.append({"id": row[1], "quantity": 99, "quality": 0})
	var ledger = farm.session._ledger()
	if ledger.load_json(JSON.stringify(doc)).ok: farm.session.ledger = ledger
	farm._sync_view()


func _longest_daily() -> Dictionary:
	var doc = JSON.parse_string(FileAccess.get_file_as_string("res://config/npc_dialogues.json"))
	var best := {"npc": "", "text": "", "name": ""}
	for npc in doc.npcs:
		for row in doc.npcs[npc]:
			var text := "\n".join(row.text)
			if text.length() > best.text.length(): best = {"npc": npc, "text": text, "name": Village.name_of(npc)}
	return best


func _longest_mail() -> Dictionary:
	var doc = JSON.parse_string(FileAccess.get_file_as_string("res://config/npc_mail.json"))
	var best: Dictionary = doc.letters[0]
	for row in doc.letters:
		if str(row.body).length() > str(best.body).length(): best = row
	return best


## 剧情里最长的一句台词、最长的一组选项，拼成一段两句的小剧情。
func _longest_story() -> Dictionary:
	var doc = JSON.parse_string(FileAccess.get_file_as_string("res://config/heart_events.json"))
	var say := {}
	var choose := {}
	var choose_len := 0
	for id in doc.events:
		for line in doc.events[id].lines:
			if str(line.get("t", "")) == "say" and str(line.get("text", "")).length() > str(say.get("text", "")).length(): say = line
			if line.has("options"):
				var total := 0
				for o in line.options: total = maxi(total, str(o.get("text", "")).length())
				if total > choose_len:
					choose_len = total
					choose = line
	var cast := [str(say.get("who", ""))]
	return {"title": "文字长度探针", "cast": cast, "backdrop": true, "lines": [say, choose]}


func _annual_probe() -> Dictionary:
	var program: Dictionary = FestivalYears.program("festival.autumn_harvest", 3)
	return {"festival_id": "festival.autumn_harvest", "variant": "C", "annual": {"title": str(program.get("title", "")), "label": str(program.get("ui_label", "")),
		"intro": "\n".join(program.get("intro", [])), "steps": program.get("steps", []), "prompt": str(program.get("choice_prompt", "")),
		"options": program.get("options", []).map(func(o): return str(o.label)), "option_ids": program.get("options", []).map(func(o): return str(o.id))}}

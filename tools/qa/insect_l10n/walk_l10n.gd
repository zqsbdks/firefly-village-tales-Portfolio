extends "res://tests/clear_farm/test_clear_farm_insect_l10n.gd"
## 暂停：用户 2026-11-20 定多语言先不做、只做中文，本脚本（英日检查）暂不使用，保留到恢复多语言时。
## 验收会话的虫类界面三语复查（2026-11-20）：沿用被测分支三语走查的流程和夹具，另加三项更严的检查：
## ① 英文界面里任何汉字都记下（玩家昵称“小黑”和测试昵称除外）；② 每个面板查文字截断、控件出框；③ 每个界面三语都截图。
## 临时复制到被测工程 res://tools/qa/insect_l10n/ 用窗口模式跑，跑完删掉：
## --position -6000,-6000 --resolution 1280x720 --fixed-fps 30 --script res://tools/qa/insect_l10n/walk_l10n.gd -- evidence=<目录>
var han := RegEx.create_from_string("[\\x{3400}-\\x{9fff}]")
var lines := []
var en_han := {}
var cut_rows := {}
var shot_no := 0

func write_report() -> void:
	var keep := lines.duplicate()
	var f := FileAccess.open(evidence.path_join("复查.txt"), FileAccess.WRITE)
	lines.append("英文界面里的汉字：%d 处" % en_han.size())
	for k in en_han: lines.append("  " + k)
	lines.append("截断出框：%d 处" % cut_rows.size())
	for k in cut_rows: lines.append("  " + k)
	f.store_string("\n".join(lines))
	f.close()
	lines = keep
	print("REVIEW 英文汉字 %d 处，截断出框 %d 处，截图 %d 张" % [en_han.size(), cut_rows.size(), shot_no])

func scan_text(value: String, where: String) -> void:
	super.scan_text(value, where)
	if Loc.language != "en" or value.is_empty(): return
	var rest := value
	for allowed in ["小黑"]: rest = rest.replace(allowed, "")
	if han.search(rest) != null:
		en_han["%s：%s" % [where, value.replace("\n", " ").left(80)]] = true
		write_report()

func _font_w(c: Control, text: String) -> float:
	return c.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x

func cuts(box: Control) -> Array:
	var found := []
	if box == null or not is_instance_valid(box): return found
	var frame: Rect2 = box.get_global_rect().grow(1.5)
	for c in box.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c.size.x <= 0: continue
		var r: Rect2 = c.get_global_rect()
		var scroll: Node = c.get_parent()
		while scroll != null and not scroll is ScrollContainer and scroll != box: scroll = scroll.get_parent()
		if scroll is ScrollContainer:
			var lim: Rect2 = (scroll as Control).get_global_rect().grow(1.5)
			if r.position.x < lim.position.x or r.end.x > lim.end.x: found.append("出框 「%s」" % str(c.get("text")).left(24))
		elif (c is Label or c is Button) and not frame.encloses(r):
			found.append("出框 「%s」" % str(c.get("text")).left(24))
		if c is Label and c.text != "" and c.autowrap_mode == TextServer.AUTOWRAP_OFF:
			for line in c.text.split("\n"):
				if _font_w(c, line) > c.size.x + 1.0: found.append("截断 「%s」需 %d 有 %d" % [line.left(24), _font_w(c, line), c.size.x])
		elif c is Button and c.text != "" and (c.clip_text or c.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING) and _font_w(c, c.text) > c.size.x:
			found.append("截断按钮 「%s」" % c.text.left(24))
	return found

func page(panel: Control, tag: String, expected: Array, capture := false) -> void:
	await super.page(panel, tag, expected, false)
	var c := cuts(panel)
	for row in c: cut_rows["%s/%s %s" % [tag, Loc.language, row]] = true
	lines.append("%s/%s：%s" % [tag, Loc.language, "无截断出框" if c.is_empty() else "；".join(c)])
	await RenderingServer.frame_post_draw
	shot_no += 1
	root.get_texture().get_image().save_png(evidence.path_join("%s_%02d_%s.png" % [Loc.language, shot_no, tag]))
	if tag == "斗虫用品店" or tag == "领虫来信":
		pass
	write_report()
	if tag == "换虫":
		lines.append("捕捉提示/%s：%s" % [Loc.language, farm.message])

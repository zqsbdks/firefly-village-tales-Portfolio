extends SceneTree
## 图鉴右页解说放不放得下（文本会话，2026-11-12）：开新档，把图鉴每一条的详情页都画一遍（用手账自己的
## _item_page／_specimen，鱼虫给一份收集记录），查解说（codex_note）是否超出右页、超出屏幕；
## 再给鱼、虫、矿石、料理各拍一张（挑这一类解说最长的那条）。只看不改玩法，不存档。
## 用法：Godot_console --path . --resolution 1280x720 --position -6000,-6000 --script res://tools/text/capture_codex_notes.gd -- <输出目录> [shots]
## 输出：<目录>/图鉴_<类>_<名字>.png 和 <目录>/codex_overflow.json。

const Notebook = preload("res://ui/clear_farm/notebook.gd")
const CodexBook = preload("res://runtime/codex_book.gd")
const Loc = preload("res://runtime/localization.gd")

var farm
var out_dir := ""
var report := []
var checked := 0
var missing := []
var shots_only := false  # 第二个参数写 shots：只拍四张图，不重查全部


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir() + "/codex_capture"
	shots_only = args.size() > 1 and args[1] == "shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")


func _wait(n := 3) -> void:
	for i in n: await process_frame


func _run() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://codex_capture/"
	root.add_child(farm)
	await _wait()
	print("CODEX 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.story_check = false
	var groups := {"fish": [], "insect": []}
	for rid in farm.session.FarmFishing.MAP_IDS: groups.fish.append([str(rid), Notebook.Cat_key(str(rid))])
	for sid in farm.session.InsectLife.species().keys(): groups.insect.append([str(sid), Notebook.insect_art_key(farm, str(sid))])
	for g in CodexBook.GROUPS:
		groups[str(g[0])] = CodexBook.entries(str(g[0])).map(func(rid): return [str(rid), Notebook.Cat_key(str(rid))])
	var shots := {}
	for kind in groups:
		var longest := ["", "", -1]
		for i in groups[kind].size():
			var pair: Array = groups[kind][i]
			var key := "codex.note." + str(pair[1])
			if not Loc.has(key):
				missing.append("%s %s" % [kind, pair[1]])
				continue
			if Loc.t(key).length() > int(longest[2]): longest = [pair[0], pair[1], Loc.t(key).length(), i]
			if shots_only: continue
			await _open(kind, str(pair[0]), i + 1)
			_check(kind, str(pair[1]))
		shots[kind] = longest
	for kind in ["fish", "insect", "mineral", "food"]:
		var pick: Array = shots[kind]
		await _open(kind, str(pick[0]), int(pick[3]) + 1)
		await create_timer(2.5).timeout  # 右页是逐行淡入的，等动画放完再拍
		var name := "图鉴_%s_%s" % [CodexBook.group_name(kind), _item_name(kind, str(pick[0]))]
		root.get_texture().get_image().save_png(out_dir + "/" + name + ".png")
		print("CODEX 截图 ", name, " 解说 ", pick[2], " 字")
	if shots_only:
		quit()
		return
	var f := FileAccess.open(out_dir + "/codex_overflow.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"checked": checked, "problems": report, "no_note": missing}, "  "))
	f.close()
	print("CODEX 查了 %d 条，有问题 %d 条，没写解说 %d 条" % [checked, report.size(), missing.size()])
	quit()


func _item_name(kind: String, id: String) -> String:
	if kind == "insect": return str(farm.session.InsectLife.metadata(id).get("name", id))
	return farm._item_name(id)


## 打开图鉴这一类，清掉左右页，用手账自己的详情页画法画这一条。
func _open(kind: String, id: String, number: int) -> void:
	farm.codex_kind = kind
	farm.book_detail = ""
	farm.book_spread = 0
	farm.show_menu("codex")
	for page in [farm.book_left, farm.modal_body]:
		for child in page.get_children():
			page.remove_child(child)
			child.queue_free()
	if kind in ["fish", "insect"]:
		var shown := {"id": id, "name": _item_name(kind, id), "category": kind, "count": 1, "best_size": 30, "size_known": kind == "fish"}
		Notebook._specimen(farm, kind, id, number, shown)
	else:
		Notebook._item_page(farm, kind, id, number)
	await _wait(3)


func _check(kind: String, key: String) -> void:
	checked += 1
	var note = farm.modal_body.find_child("codex_note", true, false)
	if note == null:
		report.append({"kind": kind, "key": key, "problem": "右页没显示解说"})
		return
	var page: Control = farm.modal_body
	while page.get_parent() is Control and page.get_parent() != farm.modal and not (page.get_parent() is ScrollContainer):
		if page.get_parent() is PanelContainer: break
		page = page.get_parent()
	var paper: Rect2 = page.get_global_rect()
	var rect: Rect2 = note.get_global_rect()
	var view := Rect2(Vector2.ZERO, Vector2(640, 360))
	var problems := []
	if rect.end.y > paper.end.y + 1: problems.append("超出右页底边 %d" % int(rect.end.y - paper.end.y))
	if rect.end.x > paper.end.x + 1: problems.append("超出右页右边 %d" % int(rect.end.x - paper.end.x))
	if rect.end.y > view.end.y + 1 or rect.end.x > view.end.x + 1: problems.append("超出屏幕")
	if not problems.is_empty():
		report.append({"kind": kind, "key": key, "problems": problems, "lines": note.get_line_count(), "note": [int(rect.position.y), int(rect.end.y)], "page": [int(paper.position.y), int(paper.end.y)]})

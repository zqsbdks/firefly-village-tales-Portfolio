extends RefCounted
## 流萤村博物馆的界面（2026-11-13，设计见 docs/gameplay/博物馆.md）：服务台（馆长佐伯史郎）、各展厅的捐赠窗口、展柜上摆出来的展品。
## 只摆界面：读 farm.state.museum 和会话的只读查询，捐赠一律走 farm._command（museum_donate / museum_donate_insect / naturalist_donate）。
const Ruler = preload("res://ui/components/outdoor_scale.gd")
const Museum = preload("res://runtime/museum.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const Loc = preload("res://runtime/localization.gd")
const ExhibitView = preload("res://ui/museum/exhibit_view.gd")   # 参观式展区（2026-11-16，水族馆试点）
const P = preload("res://ui/clear_farm/paper_cards.gd")

## 佐伯史郎在服务台的话（口吻照 npc_v4_1 他的资料：说话谨慎，猜想就说是猜想；开发写·暂定，等文本会话润色）。
const DESK_LINES := ["ui.museum.desk.1", "ui.museum.desk.2", "ui.museum.desk.3", "ui.museum.desk.4"]


static func fish_ids(farm) -> Array:
	return farm.session.FarmFishing.MAP_IDS


static func insect_ids(farm) -> Array:
	return farm.session.InsectLife.species().keys()


static func donated(farm) -> Dictionary:
	return farm.state.get("museum", {}).get("donated", {})


## 一个编号的名字和小图（鱼、物品用物品图，虫用虫图）。
static func entry_name(farm, key: String) -> String:
	if key in insect_ids(farm): return Loc.insect(str(farm.session.InsectLife.metadata(key).get("name", key)))
	return farm._item_name(key)


static func entry_icon(farm, key: String, usage := "icon") -> Texture2D:
	if key in insect_ids(farm): return Notebook.species_icon(farm, "insect", key, str(farm.session.InsectLife.metadata(key).get("name", key)), usage)
	if key in fish_ids(farm): return Notebook.species_icon(farm, "fish", key, entry_name(farm, key), usage)
	return Notebook.item_picture(farm, key, usage)


## 服务台：佐伯说一句，下面是捐东西、博物笔记、看各厅进度。
## 服务台（2026-11-16 界面图形化）：佐伯史郎的头像和一句话；总进度条；每个展厅一张卡（展厅图标、名字、捐了几种 / 共几种、进度条，点卡进去捐），最后一张是博物笔记。
const HALL_ICONS := {"fish": "codex_tab_fish", "crop": "codex_tab_crop", "forage": "codex_tab_forage", "relic": "codex_tab_relic"}
static func show_desk(farm) -> void:
	var line: String = Loc.t(DESK_LINES[int(farm.state.get("day", 1)) % DESK_LINES.size()])
	farm._new_modal(Loc.wrap("ui.museum.desk_title", "博物馆服务台"), "", "museum", farm._close_modal)
	if is_instance_valid(farm.modal_text): farm.modal_text.visible = false
	var have: Dictionary = donated(farm)
	var total: int = int(farm.state.get("museum", {}).get("total", 0))
	var head := P.row(8)
	head.add_child(P.avatar(farm, "佐伯史郎", 30.0))
	var said: Label = farm._label(Loc.t("ui.museum.saeki_said", {"line": line}), 10)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(said)
	farm.modal_body.add_child(head)
	var sum := P.row(6)
	sum.name = "museum_total"
	sum.add_child(P.ink(farm, Loc.wrap("ui.museum.count", "已捐 {count} / {total} 种", {"count": have.size(), "total": total}), 11, P.INK, true))
	var bar := P.bar(float(have.size()) / maxf(1.0, float(total)), 200, Color("c0782a"), 5)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sum.add_child(bar)
	farm.modal_body.add_child(sum)
	var grid := GridContainer.new()
	grid.name = "museum_halls"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	for h in Museum.HALLS:
		var ids := Museum.entries(str(h[0]), fish_ids(farm), insect_ids(farm))
		var n: int = ids.filter(func(k): return have.has(str(k))).size()
		var icon: Texture2D = P.UiSkin.tex(HALL_ICONS.get(str(h[0]), ""))
		if icon == null and not ids.is_empty(): icon = Notebook.item_picture(farm, str(ids[0])) if str(h[0]) != "insect" else Notebook.species_icon(farm, "insect", str(ids[0]), "")
		grid.add_child(_hall_card(farm, "hall_" + str(h[0]), icon, Loc.content(str(h[1])), "%d / %d" % [n, ids.size()], float(n) / maxf(1.0, float(ids.size())), show_hall.bind(farm, str(h[0])), n >= ids.size() and ids.size() > 0))
	grid.add_child(_hall_card(farm, "hall_naturalist", P.UiSkin.tex("icon_collection"), Loc.wrap("ui.museum.naturalist_short", "博物笔记"), "", -1.0, farm.show_naturalist, false, Loc.wrap("ui.museum.naturalist", "博物笔记（呈交藏品领谢礼）")))
	farm.modal_body.add_child(grid)


static func _hall_card(farm, node_name: String, icon: Texture2D, title: String, count: String, ratio: float, callback: Callable, full: bool, tip := "") -> Button:
	var box := P.column(1)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var pic := P.pic(icon, Vector2(24, 24))
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(pic)
	var name := P.ink(farm, title, 9, P.INK, true)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.clip_text = true
	name.custom_minimum_size.x = 84
	box.add_child(name)
	if count != "":
		var c := P.ink(farm, count, 9, P.FADED)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(c)
	if ratio >= 0.0:
		var bar := P.bar(ratio, 70, P.GREEN, 3)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(bar)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 3)
	margin.add_child(box)
	var card := P.card("ur_slot", Vector2(96, 70), callback, margin)
	card.name = node_name
	card.tooltip_text = tip if tip != "" else "%s　%s" % [title, count]
	if full: P.stamp_on(card, "ur_stamp_done", 22, Vector2(70, 2), 12)
	return card


## 一个展厅：进度、能捐的东西（背包里这一类还没捐过的；虫厅是捕虫笼里的虫）。
static func show_hall(farm, hall_id: String) -> void:
	# 参观式展区的展柜（spot_near 返回 "exhibit:<展柜>"）：切到这个展柜的高清特写。
	if hall_id.begins_with("exhibit:"):
		ExhibitView.open(farm, hall_id.substr(8))
		return
	var h := Museum.hall(hall_id)
	if h.is_empty(): return
	var have: Dictionary = donated(farm)
	var ids := Museum.entries(hall_id, fish_ids(farm), insect_ids(farm))
	var n: int = ids.filter(func(k): return have.has(str(k))).size()
	farm._new_modal(Loc.content(str(h[1])), Loc.wrap("ui.museum.hall_hint", "当前摆出 {count} / {total} 种。同一样只收头一件。", {"count": n, "total": ids.size()}), "museum", farm._close_modal)
	var rows := 0
	if hall_id == "insect":
		for row in farm.state.get("insect_storage", []):
			var species := str(row.get("species", ""))
			if have.has(species) or not species in ids: continue
			farm.modal_body.add_child(farm._trade_row("%s Lv%d" % [farm._bug_shown(row), int(row.get("level", 1))], [[Loc.wrap("ui.museum.donate", "捐赠"), _donate_insect.bind(farm, str(row.id), hall_id), true]], entry_icon(farm, species)))
			rows += 1
	else:
		var seen := {}
		for slot in farm.state.get("inventory", []):
			var item := str(slot.get("id", ""))
			var key := Museum.donation_key(item)
			if item == "" or seen.has(key) or have.has(key) or not key in ids: continue
			seen[key] = true
			farm.modal_body.add_child(farm._trade_row(farm._item_name(item), [[Loc.wrap("ui.museum.donate", "捐赠"), _donate_item.bind(farm, item, hall_id), true]], entry_icon(farm, key)))
			rows += 1
	if rows == 0: farm.modal_body.add_child(farm._label(Loc.wrap("ui.museum.nothing", "包里头眼下没带这座展厅缺的藏品。"), 10))


static func _donate_item(farm, item: String, hall_id: String) -> void:
	_after(farm, farm._command("museum_donate", {"item_id": item}), hall_id)


static func _donate_insect(farm, uid: String, hall_id: String) -> void:
	_after(farm, farm._command("museum_donate_insect", {"insect_id": uid}), hall_id)


## 捐完：佐伯说一句、有奖励说一句，展柜重画，窗口留在这个厅。
static func _after(farm, done: Dictionary, hall_id: String) -> void:
	if not done.get("ok", false): return
	var row: Dictionary = done.get("result", {}).get("museum", {})
	if not row.is_empty():
		farm.tell(Loc.wrap("ui.museum.thanks", "佐伯史郎欢喜收下了{name}，赶写完说明牌便搁进展柜。", {"name": str(row.name)}))
		if str(row.get("note", "")) != "": farm.tell(Loc.t("ui.museum.plaque", {"note": str(row.note)}))
		if row.get("hall_complete", false): farm.tell(Loc.wrap("ui.museum.hall_complete", "{hall}那整排展柜全都填满咯。", {"hall": Loc.content(str(Museum.hall(hall_id)[1]))}))
		if row.has("reward"): farm.tell(Loc.wrap("ui.museum.reward", "佐伯史郎：先我少讲一句——馆里攒下这份微薄谢意，万勿推辞！"))
	farm._update_main_marks()
	show_hall(farm, hall_id)


## 展柜上摆出来的展品：在每个展柜点位上画已捐展品的地图小图（同柜多件定时轮展）。
static func add_cases(farm, area: String, parent: Node, marks: Array) -> void:
	if not area in Museum.AREAS or not farm.session.TileMaps.has(area): return
	ExhibitView.add(farm, area, parent, marks)
	var points: Dictionary = farm.session.TileMaps.facts(area).get("points", {})
	var have: Dictionary = donated(farm)
	for h in Museum.HALLS:
		if str(h[2]) != area: continue
		var ids := Museum.entries(str(h[0]), fish_ids(farm), insect_ids(farm))
		for number in range(1, int(h[4]) + 1):
			var name := Museum.case_point(str(h[0]), number)
			if not points.has(name): continue
			var shown: Array = []
			for i in range((number - 1) * int(h[5]), mini(ids.size(), number * int(h[5]))):
				if have.has(str(ids[i])): shown.append(entry_icon(farm, str(ids[i]), "map"))
			var node := Node2D.new()
			node.name = "museum_case_" + name
			node.set_meta("museum_case", name)
			# 和展柜同在摆设层、按脚底排前后：节点放在展柜脚底下一点（展柜在点位正上方一格，脚底是点位往上 8），
			# 这样展品盖在展柜上，站在展柜前的人又盖在展品上。
			node.position = points[name] + Vector2(0, -7.5)
			node.set_meta("shown", shown.size())
			node.set_meta("display_index", 0)
			node.draw.connect(_draw_case.bind(node, shown, "relic" if h[0]=="relic" else "exhibit"))
			if shown.size() > 1:
				var clock := Timer.new()
				clock.wait_time = 4.0
				clock.autostart = true
				clock.timeout.connect(func():
					node.set_meta("display_index", (int(node.get_meta("display_index")) + 1) % shown.size())
					node.queue_redraw())
				node.add_child(clock)
			parent.add_child(node)
			marks.append(node)


## 单格展柜按登记顺序轮展，展满时也保留每件展品的型号。
static func _draw_case(node: Node2D, shown: Array, model: String) -> void:
	if shown.is_empty(): return
	var tex: Texture2D = shown[int(node.get_meta("display_index"))]
	if tex == null: return
	var src := Ruler.bounds(tex)
	var size := Ruler.visible_size(src,Ruler.frame_tiles(model))
	node.draw_texture_rect_region(tex, Rect2(Vector2(0,-12) - size * 0.5,size),src)


## 站在哪个展厅的展柜前（没有返回 ""），站在服务台前返回 "desk"。
static func spot_near(farm, area: String, at: Vector2) -> String:
	if not area in Museum.AREAS or not farm.session.TileMaps.has(area): return ""
	var points: Dictionary = farm.session.TileMaps.facts(area).get("points", {})
	for desk in [Museum.DESK, Museum.DESK_FRONT]:
		if points.has(desk) and at.distance_to(points[desk]) <= Museum.REACH: return "desk"
	var exhibit := ExhibitView.case_near(farm, area, at)
	if exhibit != "": return "exhibit:" + exhibit
	for h in Museum.HALLS:
		if str(h[2]) != area: continue
		for number in range(1, int(h[4]) + 1):
			var name := Museum.case_point(str(h[0]), number)
			if points.has(name) and at.distance_to(points[name]) <= Museum.REACH: return str(h[0])
	return ""

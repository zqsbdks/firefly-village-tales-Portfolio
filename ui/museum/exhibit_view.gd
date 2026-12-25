extends RefCounted
## 参观式展区的界面入口（2026-11-16，水族馆试点；设计 docs/gameplay/博物馆展区.md）：
## 进图时在每个展柜位置摆展柜节点（exhibit_case.gd），站在展柜前调查打开高清特写（exhibit_closeup.gd）。
## museum_view.gd 调这里；只读 farm.state.museum 和会话的只读查询，不改状态。展品资料按种类取（现在只有鱼，以后加虫、作物）。

const Exhibit = preload("res://core/museum_exhibit.gd")
const CaseNode = preload("res://ui/museum/exhibit_case.gd")
const Closeup = preload("res://ui/museum/exhibit_closeup.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const FishEcology = preload("res://runtime/fishing_ecology_catalog.gd")
const Loc = preload("res://runtime/localization.gd")

static var _tex := {}


static func donated(farm) -> Dictionary:
	return farm.state.get("museum", {}).get("donated", {})


static func _points(farm, area: String) -> Dictionary:
	if not farm.session.TileMaps.has(area): return {}
	return farm.session.TileMaps.facts(area).get("points", {})


static func _load(path: String) -> Texture2D:
	if path == "": return null
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


## 展品的资料：地图小图、高清图、体长、名字、在哪找到、一句说明。
static func item_info(farm, item_id: String) -> Dictionary:
	var sp: Dictionary = farm.session.FarmFishing.ecology().get("species", {}).get(item_id, {})
	var eco: Dictionary = sp.get("ecology", {})
	var places: Array = eco.get("locations_any", []).map(func(w): return str(FishEcology.LOCATION_NAMES.get(w, w)))
	var seasons: Array = eco.get("seasons_any", []).map(func(s): return Notebook.season_name(str(s)))
	var where := Loc.wrap("ui.museum.exhibit_where", "{places}·{seasons}", {"places": "、".join(places), "seasons": "".join(seasons)})
	var note := ""
	for key in [Notebook.codex_note_key(item_id), Notebook.codex_note_key(Notebook.Cat_key(item_id))]:
		if Loc.has(key):
			note = Loc.t(key)
			break
	var name := str(farm._item_name(item_id))
	return {"id": item_id, "name": name, "where": where, "note": note, "size_cm": sp.get("source_size_cm_range", []),
		"icon": Notebook.species_icon(farm, "fish", item_id, name, "icon"),
		"codex": Notebook.species_icon(farm, "fish", item_id, name, "codex")}


## 进图时摆展柜：每个展柜一个节点，放在展柜脚底，和摆设一起排前后。
static func add(farm, area: String, parent: Node, marks: Array) -> void:
	var cases := Exhibit.cases_in(area)
	if cases.is_empty(): return
	var points := _points(farm, area)
	var have := donated(farm)
	for c in cases:
		var p: Variant = points.get(Exhibit.point_name(str(c.id)))
		if not p is Vector2: continue
		var r := Exhibit.world_rect(c, p)
		var items: Array = []
		for it in Exhibit.shown(c, have):
			var info := item_info(farm, str(it[0]))
			items.append({"id": str(it[0]), "tex": info.icon, "motion": str(it[1]), "depth": float(it[2]),
				"length": Exhibit.map_length(info.size_cm)})
		var node := CaseNode.new()
		node.name = "exhibit_" + str(c.id)
		node.position = Vector2(r.get_center().x, r.end.y - 0.5)
		node.setup(c, r.size, _load(str(Exhibit.theme(c).get("map", ""))), items, Exhibit.plaques(c, have))
		parent.add_child(node)
		marks.append(node)


## 站在哪个展柜前（没有返回 ""）。
static func case_near(farm, area: String, at: Vector2) -> String:
	if Exhibit.cases_in(area).is_empty(): return ""
	return Exhibit.case_near(area, _points(farm, area), at)


## 调查一个展柜：切到它的高清特写。
static func open(farm, case_id: String) -> Control:
	var c := Exhibit.find_case(case_id)
	if c.is_empty(): return null
	var have := donated(farm)
	var items: Array = []
	for it in Exhibit.shown(c, have):
		var info := item_info(farm, str(it[0]))
		info["tex"] = info.codex if info.codex != null else info.icon
		info["motion"] = str(it[1])
		info["depth"] = float(it[2])
		items.append(info)
	return Closeup.open(farm, c, _load(str(Exhibit.theme(c).get("closeup", ""))), items, Exhibit.plaques(c, have))

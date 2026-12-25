extends SceneTree
## 生成 docs/art/村民睡哪张床_20261116.md（2026-11-16 卧室门会话，主管派：美术按这张表画每人的躺床整图）。
## 按实际地图上的床位（runtime/seats.gd 按图认出、config/seats.json 里能躺的）和配床规则（同 game_session.gd 的 bed_plan：
## 同一张图里床边点和床位按离得近的先配）算出每人睡哪张床。用法：
##   Godot_console --headless --path . --script res://tools/data/list_villager_beds.gd
const Villagers = preload("res://runtime/villagers.gd")
const Seats = preload("res://runtime/seats.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const OUT := "res://docs/art/村民睡哪张床_20261116.md"
const NAMES := {"f01_04": "低床台", "f02_05": "简式木床", "f03_04": "细框床", "f04_04": "软包床（双人）", "f05_04": "铁框床",
	"f06_04": "藤背床", "f08_04": "简式板床", "f09_04": "平台床（双人）", "f_bed": "旧单人木床",
	"ni_g_bedroom_1_1": "双人被褥（和室）", "ni_g_bedroom_1_4": "单人被褥（和室）", "ni_f04_grocery_1_2": "虫图案小床（孩子）",
	"ni_f07_kashiwagi_1_5": "星星儿童小床", "ni_f20_nomura_1_2": "小熊儿童小床", "ni_f11_forester_1_3": "阁楼矮床（横躺）"}


func _initialize() -> void:
	var cfg := Villagers.config()
	var by_area := {}
	for id in cfg.people:
		for rule in cfg.people[id].get("rules", []):
			if str(rule.get("act", "")) == "睡觉":
				var parts := str(rule.place).split("/")
				by_area[parts[0]] = by_area.get(parts[0], []) + [[id, parts[1]]]
				break
	var rows := []
	var missing := []
	for area in by_area:
		var pts: Dictionary = TileMaps.facts(area).points
		var layout: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % area))
		var beds: Array = Seats.map_seats(area).filter(func(x): return str(x.pose) == "lie")
		var pairs := []
		for who in by_area[area]:
			for b in beds: pairs.append([(pts[who[1]] as Vector2).distance_to(b.pos), who[0], b])
		pairs.sort_custom(func(a, b): return a[0] < b[0])
		var got := {}
		var used := {}
		for p in pairs:
			if got.has(p[1]) or used.has(p[2].id): continue
			got[p[1]] = p[2]; used[p[2].id] = true
		for who in by_area[area]:
			var b = got.get(who[0])
			var room := "?"
			var at: Vector2 = pts[who[1]] / 16.0
			if layout is Dictionary:
				for r in layout.get("rooms", []):
					if Rect2(r.rect[0], r.rect[1], r.rect[2], r.rect[3]).has_point(at): room = str(r.name)
			if b == null:
				missing.append(Villagers.name_of(who[0]))
				rows.append([Villagers.name_of(who[0]), "%s·%s" % [area, room], "（没床）", "", "", ""])
				continue
			var fam := str(Seats.art_family(str(b.art))[0])
			var mates := []
			for other in by_area[area]:
				var ob = got.get(other[0])
				if other[0] != who[0] and ob != null and ob.foot == b.foot: mates.append(Villagers.name_of(other[0]))
			var n_seats: int = beds.filter(func(x): return x.foot == b.foot).size()
			var face := str(b.face)
			rows.append([Villagers.name_of(who[0]), "%s·%s" % [area, room], NAMES.get(fam, fam), str(b.art).trim_prefix("res://"),
				("双人床，和%s同睡" % "、".join(mates)) if not mates.is_empty() else ("双人床，一人睡" if n_seats > 1 else "单人"),
				"朝下（头朝里）" if face == "down" else ("横躺，头在左" if face == "right" else face)])
	rows.sort_custom(func(a, b): return a[1] < b[1] or (a[1] == b[1] and a[0] < b[0]))
	var lines := ["# 村民睡哪张床（2026-11-16）", "",
		"主管 2026-11-16 派（卧室门会话做）：原来 20 人夜里没床可躺（15 人卧室里的床没登记成能躺的，5 位老人卧室里根本没床）。现在：",
		"- 5 位老人（久世守一、黑川源藏、滨野庄吉、浦田岩男、三枝登志）的和室卧室补了**单人被褥**（`npc/ni_g_bedroom_1_4`，原来画了没摆），摆在衣柜下面、床边点左边，不挡门不挡路。",
		"- 夫妻房原来就是两张单人床并排（一张旧单人木床 `f_bed` + 一张风格床），旧木床、松原和片山家的双人被褥、三张儿童小床、早濑树的阁楼矮床有图但没登记成床，补登记进 `config/seats.json`（`tools/data/build_seats.py`）。",
		"- 配床照打击感会话的做法：同一张图里床边点和床位按离得近的先配（`game_session.gd` 的 `bed_plan`）。本表由 `tools/data/list_villager_beds.gd` 按实际地图生成，改了床或床边点重跑。",
		"- 床都只朝下摆（正四向里的“下”：床头靠后墙）。躺点在 `build_seats.py` 里暂定，美术画躺床整图时按图对。", "",
		"| 村民 | 图·房间 | 床 | 床的图 | 单人 / 同睡 | 躺的方向 |", "| --- | --- | --- | --- | --- | --- |"]
	for r in rows: lines.append("| %s |" % " | ".join(r))
	lines.append("")
	lines.append("共 %d 人；没床的：%s。" % [rows.size(), "无" if missing.is_empty() else "、".join(missing)])
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("村民睡哪张床：%d 人，没床 %d 人" % [rows.size(), missing.size()])
	quit(0)

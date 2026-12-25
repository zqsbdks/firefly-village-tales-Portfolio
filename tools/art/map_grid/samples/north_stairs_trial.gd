extends RefCounted
## 北路石阶口试做（2026-11-22，reports/map_method_20261122/方法分析.md 第四节，方案 C 第一步）：
## 不改正式地图文件，只改游戏里已载入的商店街这一张图（内存里）：
## - 北边上层台面涂进“高台数据”（x4～63、y0～21），用现有四季崖套件（map_cliff.gd：草唇一行＋石壁两行、圆角、侧边草唇）自动摆；
##   石壁下缘对准正式图的北坎（第 23 行），石阶三列（x35～37）标成南向石阶，在“改写·走路”层开通；
## - 撤掉正式图北坎的石垣横条、端头、石阶件，关掉地面过渡层画在水里的岸坡（只看图块自带的 16 态岸块）；
## - terrain_only 时再藏掉摆设、贴地小件、影子（只看地形和人）。
## 改完返回挡路表，供和正式版逐格比对。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const T := 16.0
const TOP := Rect2i(4, -1, 60, 23)           # 上层台面 x4～63、y-1～21（往图外多涂一行，北沿不出草唇、不挡北出口；第 21 行是草唇，第 22、23 行是石壁）
const STAIRS := [Vector2i(35, 21), Vector2i(36, 21), Vector2i(37, 21)]
const OLD_LEDGE_Y := 24.0 * T                 # 正式图北坎（第 23 行）的脚底线


static func apply(m: Node2D, terrain_only: bool) -> Dictionary:
	var report := {"removed": [], "hidden": []}
	# 1) 上层台面和南向石阶
	var cliff: Node2D = m.get_node("高台")
	var data: TileMapLayer = cliff.data_layer()
	data.clear()
	for y in range(TOP.position.y, TOP.end.y):
		for x in range(TOP.position.x, TOP.end.x):
			data.set_cell(Vector2i(x, y), 0, Defs.atlas_coords(0))
	var st: Array[Vector2i] = []
	for c in STAIRS: st.append(c)
	cliff.south_stairs = st
	cliff.rebuild()
	# 2) 石阶开通（石阶三列、草唇和石壁三行）
	var walk: TileMapLayer = m.get_node("属性/改写·走路")
	for c in STAIRS:
		for r in 3:
			walk.set_cell(c + Vector2i(0, r), 0, Defs.override_coords("pass"))
	# 3) 撤掉正式北坎的石垣横条、端头、石阶件
	for o in m.get_node("摆设").get_children():
		var n := String(o.name)
		if not (n.begins_with("美术_石垣") or n.begins_with("美术_石垣端") or n.begins_with("美术_石垣阶")): continue
		var foot_y: float = o.position.y
		if absf(foot_y - OLD_LEDGE_Y) <= 1.0 and o.position.x < 66.0 * T:
			report.removed.append(n)
			o.queue_free()
	# 4) 地面过渡层不画水里的岸坡
	var smooth := m.get_node_or_null("地面/美术_地面过渡")
	if smooth != null and smooth.material is ShaderMaterial:
		(smooth.material as ShaderMaterial).set_shader_parameter("draw_bank", false)
	report["blocked"] = m.blocked_grid()   # 先算挡路（藏起来的东西不算挡路）
	# 5) 只看地形和人
	if terrain_only: report.hidden = hide_decor(m)
	return report


## 藏掉原场景里的装饰件（房子、树、花草、摆件、小草、影子），留下石垣石阶这类地形件和运行时加进来的人、村民。
static var last_hidden: Array = []
static func hide_decor(m: Node2D) -> Array:
	var hidden := []
	last_hidden = []
	for layer in ["摆设", "贴地", "最前"]:
		var node := m.get_node_or_null(layer)
		if node == null: continue
		var n := 0
		for c in node.get_children():
			var name := String(c.name)
			if not name.begins_with("美术_") and c.owner != m: continue   # 运行时加的人、村民
			if name.begins_with("美术_石垣") or name.begins_with("美术_墙脚"): continue   # 地形件
			if c is CanvasItem and c.visible:
				c.visible = false
				last_hidden.append(c)
				n += 1
		hidden.append("%s %d 件" % [layer, n])
	var sh := m.get_node_or_null("阴影")
	if sh != null and sh.visible:
		sh.visible = false
		last_hidden.append(sh)
		hidden.append("阴影")
	return hidden


## 把 hide_decor 藏掉的恢复（藏起来的东西不算挡路，比对挡路表前要恢复）
static func show_decor() -> void:
	for c in last_hidden:
		if is_instance_valid(c): c.visible = true
	last_hidden = []

extends Node2D
## 能互动物品的试验（规则见美术标准 §24），挂在商店街 C 图块版的试玩里（play_village_c_tilemap.gd），试验区在池塘西南边（T 跳过去）。
## 一件东西按用途用不同的图（assets/item_test/，prepare_items.gd 从同一张母版做出）：地图上是地图版，背包格和举过头顶是背包图标，
## 图鉴是图鉴大图；鱼在地图上不画（也不画鱼影，用户 11-05 定），对着水按 E 就能钓。影子、摇晃、倒下、浮动、高亮、图鉴的全黑剪影都是程序做的。
## 能做的事：砍杉树（三下倒、留树桩、掉木头）、捡野生香菇、R 在耕地上种胡萝卜（浇了水过一天长一段，换季枯萎）、E 收、
## 对着池塘按 E 钓鲫鱼、E 拿起储物箱 F 放下、C 开图鉴（只有鱼和虫有图鉴，虫子沿用现有美术，这里只放鱼）。
## 只是试美术的外壳：不进正式存档，不改正式游戏的物品、掉落和数值。

const ART := "res://assets/item_test/"
const TILE := 16.0
const PPU := 4.0
const SHADOW_COLOR := Color(0.05, 0.12, 0.08)
const NAMES := {"carrot_seed": "胡萝卜种子", "carrot": "胡萝卜", "mushroom": "香菇", "wood": "木头", "crucian": "鲫鱼", "chest": "储物箱"}
## 试验区（格）：跳过来站的位置、树、香菇、五个阶段排一行（种下、发芽、半熟、可收获、枯萎）、空耕地、储物箱
const ENTRY := Vector2(88.5, 38.9)
const TREE_CELL := Vector2i(78, 34)
const MUSHROOM_CELLS := [Vector2i(98, 39), Vector2i(100, 40), Vector2i(99, 42)]
const STAGE_ROW := Vector2i(88, 40)
const PLOT := Rect2i(88, 42, 4, 1)
const CHEST_CELL := Vector2i(97, 41)
const TREE_HITS := 3
const STUMP_HITS := 2

var play: Node2D
var map: Node2D
var tex := {}
var bag := {}
var order: Array = []
var caught := 0
var crops := {}
var watered := {}
var tree: Sprite2D
var tree_hits := 0
var stump: Sprite2D
var stump_hits := 0
var forage := {}
var chest: Sprite2D
var drops: Array = []
var _fishing := false
var season := ""
var lit: CanvasItem
var plants: Node2D
var shown: Sprite2D
var shown_t := 0.0
var _shadow_tex: GradientTexture2D
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var slots: Array = []
var hint: Label
var note: Label
var note_t := 0.0
var codex: Panel
var codex_pic: TextureRect
var codex_icon: TextureRect
var codex_name: Label
var codex_text: Label


func setup(p: Node2D) -> void:
	play = p
	map = p.map
	_rng.seed = 7
	for f in DirAccess.get_files_at(ART):
		if f.ends_with(".png"):
			tex[f.get_basename()] = load(ART + f)
	var g := Gradient.new()
	g.set_color(0, Color(SHADOW_COLOR, 1.0))
	g.set_color(1, Color(SHADOW_COLOR, 0.0))
	_shadow_tex = GradientTexture2D.new()
	_shadow_tex.gradient = g
	_shadow_tex.fill = GradientTexture2D.FILL_RADIAL
	_shadow_tex.fill_from = Vector2(0.5, 0.5)
	_shadow_tex.fill_to = Vector2(1.0, 0.5)
	# 作物、掉落物、倒下的树不挡路，放进摆设层自己的一组里，和人、东西一起按脚底排前后
	plants = Node2D.new()
	plants.name = "物品试验"
	plants.y_sort_enabled = true
	map.get_node("摆设").add_child(plants)
	shown = Sprite2D.new()
	shown.z_index = 30
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shown.visible = false
	map.add_child(shown)
	for i in 5:
		var c := STAGE_ROW + Vector2i(i, 0)
		if map.till(c, true):
			_plant(c, i)
	for x in range(PLOT.position.x, PLOT.end.x):
		map.till(Vector2i(x, PLOT.position.y), true)
	chest = _place(CHEST_CELL, "storage_chest", "chest_map", 0.8, 5.0, 0.2)
	_regrow()
	_give("carrot_seed", 5, false)
	map.map_changed.connect(_check_soil)
	_ui()
	season = map.season


## 砍掉的树、捡走的香菇重新长出来（开场和每次按 T 回来时）。
func _regrow() -> void:
	if tree == null and stump == null:
		tree = _place(TREE_CELL, "test_cedar", "tree_cedar_map", 0.55, 0.0, 0.3, 2.0)
		tree_hits = 0
	for c in MUSHROOM_CELLS:
		if not forage.has(c):
			var o := _place(c, "test_mushroom", "mushroom_map", 0.8, 4.5, 0.4)
			if o != null:
				forage[c] = o


## 在地图上放一件挡路的东西（用地图的放置接口，和玩家放的箱子一样挡脚下一格），底下加程序画的影子（§12.4）。
## w 是影子宽占画布宽的比例；h 是影子高（单位），0 = 大树的算法（高取宽的三分之一，最多 14）。
func _place(c: Vector2i, id: String, art: String, w: float, h: float, a: float, dy := 0.0) -> Sprite2D:
	var t: Texture2D = tex[art]
	var o: Sprite2D = map.place_object(c, id, t, Vector2(t.get_width() / 2.0, t.get_height() - 2.0), true)
	if o == null:
		push_warning("物品试验：%s 放不下 %s" % [id, c])
		return null
	var sw := t.get_width() / PPU * w
	_shadow(o, sw, h if h > 0.0 else minf(14.0, sw / 3.0), a, dy)
	return o


func _shadow(o: Node2D, w: float, h: float, a: float, dy := 0.0) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _shadow_tex
	s.show_behind_parent = true
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.scale = Vector2(w, h) / 64.0 / o.scale
	s.position = Vector2(0, -dy) / o.scale
	s.modulate.a = a
	o.add_child(s)
	return s


# ---------- 按键 ----------

func _unhandled_input(event: InputEvent) -> void:
	if not play.input_enabled or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_E:
			interact()
		KEY_R:
			sow()
		KEY_F:
			put_chest()
		KEY_C:
			codex.visible = not codex.visible
		KEY_T:
			go()
		KEY_7:
			new_day()


func go() -> void:
	play.player.position = ENTRY * TILE
	play._walk_row = 1
	_regrow()


## 对面前一格：砍树、砍树桩、捡香菇、拿起储物箱、收胡萝卜（或清掉枯萎的）、钓鱼。返回做没做成。
func interact() -> bool:
	var c: Vector2i = play.front_cell()
	var ok := true
	if tree != null and c == TREE_CELL:
		_chop_tree()
	elif stump != null and c == TREE_CELL:
		_chop_stump()
	elif forage.has(c):
		map.remove_object(forage[c].name)
		forage.erase(c)
		_give("mushroom", 1, true)
	elif chest != null and _cell(chest) == c:
		map.remove_object(chest.name)
		chest = null
		_give("chest", 1, true)
	elif crops.has(c) and crops[c].stage >= 3:
		var stage: int = crops[c].stage
		crops[c].node.queue_free()
		crops.erase(c)
		if stage == 3:
			_give("carrot", 1, true)
	elif map.cell_info(c)["能钓鱼"]:
		ok = _cast(c)
	else:
		ok = false
	if not ok:
		play._flash.show_at(c, false)
	return ok


## R：在面前那格耕地上种一包胡萝卜种子。
func sow() -> bool:
	var c: Vector2i = play.front_cell()
	var ok: bool = bag.get("carrot_seed", 0) > 0 and map.cell_info(c)["已耕"] and not crops.has(c)
	if ok:
		_plant(c, 0)
		_give("carrot_seed", -1, false)
	play._flash.show_at(c, ok)
	return ok


## F：把背包里的储物箱放到面前那格。
func put_chest() -> bool:
	var c: Vector2i = play.front_cell()
	var ok: bool = bag.get("chest", 0) > 0 and chest == null
	if ok:
		chest = _place(c, "storage_chest", "chest_map", 0.8, 5.0, 0.2)
		ok = chest != null
		if ok:
			_give("chest", -1, false)
	play._flash.show_at(c, ok)
	return ok


## 过一天（7）：今天浇过水的作物长一段（浇没浇水每帧记一次，不管试玩外壳先把地晒干还是先轮到这里）。
func new_day() -> void:
	for c in crops:
		if watered.has(c) and crops[c].stage < 3:
			_set_stage(c, crops[c].stage + 1)


# ---------- 树 ----------

func _chop_tree() -> void:
	tree_hits += 1
	_shake(tree)
	if tree_hits < TREE_HITS:
		return
	# 倒下：复制一张在原地往背着人的方向转倒、淡掉；地图上的树换成树桩，掉三块木头
	var dir := 1.0 if play.player.position.x <= tree.position.x else -1.0
	var fall := Sprite2D.new()
	fall.texture = tree.texture
	fall.centered = false
	fall.offset = tree.offset
	fall.scale = tree.scale
	fall.position = tree.position
	plants.add_child(fall)
	var at := tree.position
	map.remove_object(tree.name)
	tree = null
	stump = _place(TREE_CELL, "test_cedar_stump", "stump_cedar_map", 0.8, 5.0, 0.2)
	stump_hits = 0
	var t := fall.create_tween()
	t.tween_property(fall, "rotation", dir * deg_to_rad(84.0), 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(fall, "modulate:a", 0.0, 0.35).set_delay(0.65)
	t.tween_callback(fall.queue_free)
	for i in 3:
		_drop("wood", at, at + Vector2(dir * (14.0 + i * 11.0), 3.0 - i * 4.0), 0.75 + i * 0.08)


func _chop_stump() -> void:
	stump_hits += 1
	_shake(stump)
	if stump_hits < STUMP_HITS:
		return
	var at := stump.position
	map.remove_object(stump.name)
	stump = null
	_drop("wood", at, at + Vector2(10.0, 4.0), 0.0)


func _shake(o: Node2D) -> void:
	var x := o.position.x
	var t := o.create_tween()
	t.tween_property(o, "position:x", x + 1.5, 0.04)
	t.tween_property(o, "position:x", x - 1.5, 0.08)
	t.tween_property(o, "position:x", x, 0.04)


# ---------- 掉落物：地图版，弹出来落地、慢慢上下浮动，人走近自己飞过来 ----------

func _drop(item: String, from: Vector2, to: Vector2, delay: float) -> void:
	var t: Texture2D = tex[item + "_map"]
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.offset = -Vector2(t.get_width() / 2.0, t.get_height() - 2.0)
	s.scale = Vector2.ONE / PPU
	s.position = from
	s.visible = delay <= 0.0
	plants.add_child(s)
	_shadow(s, t.get_width() / PPU * 0.8, 4.5, 0.4)
	var d := {"node": s, "item": item, "base": s.offset.y, "phase": _rng.randf() * TAU, "ready": false}
	drops.append(d)
	var tw := s.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func(): s.visible = true)
	tw.tween_method(func(k: float): s.position = from.lerp(to, k) + Vector2(0, -sin(k * PI) * 10.0), 0.0, 1.0, 0.45)
	tw.tween_callback(func(): d.ready = true)


func _update_drops(delta: float) -> void:
	var feet: Vector2 = play.player.position
	for d in drops.duplicate():
		var s: Sprite2D = d.node
		if not d.ready:
			continue
		s.offset.y = d.base - (sin(_time * 3.0 + d.phase) + 1.0) * 3.0
		if s.position.distance_to(feet) < 22.0:
			s.position = s.position.move_toward(feet, 140.0 * delta)
			if s.position.distance_to(feet) < 3.0:
				drops.erase(d)
				s.queue_free()
				_give(d.item, 1, false)


# ---------- 作物 ----------

func _plant(c: Vector2i, stage: int) -> void:
	var s := Sprite2D.new()
	s.centered = false
	s.scale = Vector2.ONE / PPU
	# 根部立在格子正中（种子、小苗也在格子中间），长高了往上一格伸
	s.position = (Vector2(c) + Vector2(0.5, 0.62)) * TILE
	plants.add_child(s)
	crops[c] = {"node": s, "stage": 0}
	_set_stage(c, stage)


func _set_stage(c: Vector2i, stage: int) -> void:
	var s: Sprite2D = crops[c].node
	var t: Texture2D = tex["carrot_stage_%d" % stage]
	s.texture = t
	s.offset = -Vector2(t.get_width() / 2.0, t.get_height())
	crops[c].stage = stage


## 地不是耕地了（按 4 恢复），上面的作物也没了。
func _check_soil() -> void:
	for c in crops.keys():
		if not map.cell_info(c)["已耕"]:
			crops[c].node.queue_free()
			crops.erase(c)


# ---------- 钓鱼：地图上不画鱼、也不画鱼影（用户 11-05 定），对着水按 E，等一会儿上钩 ----------

func _cast(_c: Vector2i) -> bool:
	if _fishing:
		return true
	_fishing = true
	_say("抛竿……")
	get_tree().create_timer(0.8).timeout.connect(func():
		_fishing = false
		caught += 1
		_give("crucian", 1, true)
		if caught == 1:
			_say("图鉴登记：鲫鱼（C 打开图鉴）")
		_update_codex())
	return true


# ---------- 背包、举过头顶 ----------

func _give(item: String, n: int, show: bool) -> void:
	bag[item] = bag.get(item, 0) + n
	if bag[item] > 0 and not order.has(item):
		order.append(item)
	if bag[item] <= 0:
		bag.erase(item)
		order.erase(item)
	if n > 0 and item != "carrot_seed":
		_say("+%d %s" % [n, NAMES[item]])
	if show:
		shown.texture = tex[item + "_icon"]
		shown.scale = Vector2.ONE * TILE / shown.texture.get_width()
		shown_t = 1.1
	_update_slots()


func _update_shown(delta: float) -> void:
	shown.visible = shown_t > 0.0
	if not shown.visible:
		return
	shown_t -= delta
	var rise := clampf((1.1 - shown_t) / 0.2, 0.0, 1.0)
	shown.position = play.player.position + Vector2(0, -34.0 - rise * 4.0)
	shown.modulate.a = clampf(shown_t / 0.2, 0.0, 1.0)


func _say(text: String) -> void:
	note.text = text
	note_t = 1.8


# ---------- 面前一格的东西：高亮（程序调亮）、提示 ----------

func _focus(c: Vector2i) -> Array:
	if tree != null and c == TREE_CELL:
		return [tree, "E 砍杉树（还要 %d 下）" % (TREE_HITS - tree_hits)]
	if stump != null and c == TREE_CELL:
		return [stump, "E 砍树桩（还要 %d 下）" % (STUMP_HITS - stump_hits)]
	if forage.has(c):
		return [forage[c], "E 捡香菇"]
	if chest != null and _cell(chest) == c:
		return [chest, "E 拿起储物箱"]
	if crops.has(c):
		var stage: int = crops[c].stage
		if stage == 3:
			return [crops[c].node, "E 收胡萝卜"]
		if stage == 4:
			return [crops[c].node, "E 清掉枯萎的胡萝卜"]
		return [null, "胡萝卜还在长：6 浇水，7 过一天"]
	var info: Dictionary = map.cell_info(c)
	if info["能钓鱼"]:
		return [null, "E 钓鱼"]
	if info["已耕"] and bag.get("carrot_seed", 0) > 0:
		return [null, "R 种胡萝卜（还有 %d 包）" % bag["carrot_seed"]]
	return [null, ""]


func _update_focus() -> void:
	var f := _focus(play.front_cell())
	var target: CanvasItem = f[0]
	if target != lit:
		if is_instance_valid(lit):
			lit.self_modulate = Color.WHITE
		lit = target
		if lit != null:
			lit.self_modulate = Color(1.22, 1.22, 1.22)
	hint.text = ("面前：" + f[1] + "\n" if f[1] != "" else "") + "物品试验　E 互动（砍、捡、收、钓、拿）　R 种　F 放箱子　C 图鉴　T 回试验区"


func _cell(o: Node2D) -> Vector2i:
	return Vector2i(floori(o.position.x / TILE), floori((o.position.y - 1.0) / TILE))


func _process(delta: float) -> void:
	if hint == null:
		return
	_time += delta
	if map.season != season:
		season = map.season
		for c in crops:
			if crops[c].stage < 4:
				_set_stage(c, 4)
		_say("换季了，没收的胡萝卜都枯萎了")
	watered.clear()
	for c in crops:
		if map.cell_info(c)["已浇水"]:
			watered[c] = true
	_update_drops(delta)
	_update_shown(delta)
	_update_focus()
	if note_t > 0.0:
		note_t -= delta
		note.modulate.a = clampf(note_t / 0.4, 0.0, 1.0)


# ---------- 界面：底下一排背包格（背包图标 128 缩到 64），图鉴（图鉴大图 512 缩到 256） ----------

func _style(bg: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color(0.48, 0.32, 0.18)
	s.set_border_width_all(3)
	s.set_corner_radius_all(8)
	return s


func _label(size: int, outline := true) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	if outline:
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 5)
	else:
		l.add_theme_color_override("font_color", Color(0.3, 0.2, 0.1))
	return l


func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = -387
	bar.offset_right = 387
	bar.offset_top = -86
	bar.offset_bottom = -14
	layer.add_child(bar)
	for i in 10:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(72, 72)
		p.add_theme_stylebox_override("panel", _style(Color(0.97, 0.92, 0.8, 0.94)))
		var icon := TextureRect.new()
		icon.position = Vector2(4, 4)
		icon.size = Vector2(64, 64)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		p.add_child(icon)
		var n := _label(16)
		n.position = Vector2(44, 46)
		n.size = Vector2(24, 22)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		p.add_child(n)
		bar.add_child(p)
		slots.append([icon, n])
	hint = _label(17)
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -500
	hint.offset_right = 500
	hint.offset_top = -146
	hint.offset_bottom = -92
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	layer.add_child(hint)
	note = _label(22)
	note.anchor_left = 0.5
	note.anchor_right = 0.5
	note.anchor_top = 1.0
	note.anchor_bottom = 1.0
	note.offset_left = -400
	note.offset_right = 400
	note.offset_top = -190
	note.offset_bottom = -152
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.modulate.a = 0.0
	layer.add_child(note)
	codex = Panel.new()
	codex.add_theme_stylebox_override("panel", _style(Color(0.97, 0.93, 0.83)))
	codex.anchor_left = 0.5
	codex.anchor_right = 0.5
	codex.anchor_top = 0.5
	codex.anchor_bottom = 0.5
	codex.offset_left = -310
	codex.offset_right = 310
	codex.offset_top = -200
	codex.offset_bottom = 180
	codex.visible = false
	layer.add_child(codex)
	var title := _label(24, false)
	title.text = "图鉴 · 鱼"
	title.position = Vector2(22, 14)
	codex.add_child(title)
	var entry := Panel.new()
	entry.add_theme_stylebox_override("panel", _style(Color(0.93, 0.86, 0.7)))
	entry.position = Vector2(22, 60)
	entry.size = Vector2(76, 76)
	codex.add_child(entry)
	codex_icon = TextureRect.new()
	codex_icon.position = Vector2(6, 6)
	codex_icon.size = Vector2(64, 64)
	codex_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	codex_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	codex_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	codex_icon.texture = tex["crucian_icon"]
	entry.add_child(codex_icon)
	codex_pic = TextureRect.new()
	codex_pic.position = Vector2(112, 52)
	codex_pic.size = Vector2(256, 256)
	codex_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	codex_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	codex_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	codex_pic.texture = tex["crucian_codex"]
	codex.add_child(codex_pic)
	codex_name = _label(24, false)
	codex_name.position = Vector2(388, 70)
	codex.add_child(codex_name)
	codex_text = _label(17, false)
	codex_text.position = Vector2(388, 112)
	codex_text.size = Vector2(210, 180)
	codex_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	codex.add_child(codex_text)
	var foot := _label(15, false)
	foot.text = "图鉴只有鱼和虫；虫子沿用现有美术，这里只试鱼。C 关闭"
	foot.position = Vector2(22, 336)
	codex.add_child(foot)
	_update_codex()
	_update_slots()


func _update_slots() -> void:
	for i in slots.size():
		var item: String = order[i] if i < order.size() else ""
		slots[i][0].texture = tex[item + "_icon"] if item != "" else null
		slots[i][1].text = str(bag[item]) if item != "" and bag[item] > 1 else ""


## 没钓到：图鉴大图和格子里的图标都显示全黑剪影（程序做，不另画，用户 11-05 定，增加神秘感）；钓到了显示原图。
func _update_codex() -> void:
	var dark := Color.BLACK if caught == 0 else Color.WHITE
	codex_pic.modulate = dark
	codex_icon.modulate = dark
	codex_name.text = "鲫鱼" if caught > 0 else "？？？"
	codex_text.text = ("钓到 %d 条。\n池塘里常见的鱼，四季都能钓到。（试验用说明）" % caught) if caught > 0 else "还没钓到。"

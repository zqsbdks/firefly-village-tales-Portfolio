extends RefCounted
## 家里储物箱（2026-11-16 界面图形化，样张 reports/ui_text_audit_20261116/samples/02_储物箱.png）。
## 左边箱子格子、右边背包格子：点一格把整组搬到另一边，右键一次搬一个，也能按住拖到另一边；手柄移焦点、确认键整组搬。
## 中间一个“一键堆叠”：背包里箱子已有的东西全叠进去（右上角小绿点标出来）。爷爷奶奶的纪念品显示在箱子格子里，点了取出。鼠标停在格子上，下面一行写名字和数量。
## 只换表现：存取还是 chest_put、chest_take、keepsake_take 命令，箱子容量、哪些东西能存都照原规则（工具不能存）。

const P = preload("res://ui/clear_farm/paper_cards.gd")
const Loc = preload("res://runtime/localization.gd")
const HomeLayout = preload("res://runtime/home_layout.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")

const CELL := Vector2(34, 34)
const COLUMNS := 6
const GameConfig = preload("res://runtime/game_config.gd")
const Grandparents = preload("res://runtime/grandparents.gd")
## 一键堆叠的快捷键：键盘按“恢复空地”键（默认 R），手柄按“用工具”键（默认 X）；都能在设置里改。
const STACK_KEY := "restore"
const STACK_PAD := "use_tool"


static func show_storage(farm) -> void:
	var stacks: Array = farm.state.get("home_storage", [])
	farm._new_modal(Loc.t("ui.storage.title"), Loc.wrap("ui.storage.hint", "单点一格整堆挪去对面，按右键一趟搬单个，顺手拖过去也成。常用工具安稳留在包里。"), "home_storage", farm._close_modal)
	# 说明那一行收进下面的提示栏（2026-11-16 主管）：平时写怎么用，鼠标停在格子上写名字和数量，移开再回到说明
	if is_instance_valid(farm.modal_text): farm.modal_text.visible = false
	var hint := Loc.wrap("ui.storage.hint", "单点一格整堆挪去对面，按右键一趟搬单个，顺手拖过去也成。常用工具安稳留在包里。")
	var tip: Label = P.ink(farm, hint, 9, P.FADED)
	tip.name = "storage_tip"
	tip.set_meta("hint", hint)
	tip.custom_minimum_size.y = 12
	var line := P.row(6)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(_chest_side(farm, stacks, tip))
	line.add_child(_middle(farm, stacks, tip))
	line.add_child(_bag_side(farm, stacks, tip))
	farm.modal_body.add_child(line)
	farm.modal_body.add_child(tip)


## 箱子这边：标题行“已用 / 容量”＋细条，下面 6×4 格。
static func _chest_side(farm, stacks: Array, tip: Label) -> PanelContainer:
	var col := P.column(3)
	var head := P.row(4)
	head.add_child(_indent())
	var used := P.ink(farm, "%d / %d" % [stacks.size(), HomeLayout.STORAGE_SLOTS], 10, P.INK, true)
	used.name = "storage_used"
	head.add_child(used)
	var bar := P.bar(float(stacks.size()) / float(HomeLayout.STORAGE_SLOTS), 120, Color("8a6a3a"))
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(bar)
	col.add_child(head)
	var grid := _grid("chest_grid")
	# 爷爷奶奶的纪念品（主线翻出来、还没取出的）接在箱子里的东西后面，当物品显示；不算进 24 格容量，空格不够就往后多开格子
	var keeps: Array = farm.session.main_story_status().get("keepsakes", [])
	var cells: int = maxi(HomeLayout.STORAGE_SLOTS, stacks.size() + keeps.size())
	cells = int(ceil(float(cells) / COLUMNS)) * COLUMNS
	for i in cells:
		if i < stacks.size(): grid.add_child(_cell(farm, "chest", i, stacks[i], tip, true))
		elif i - stacks.size() < keeps.size(): grid.add_child(_keepsake_cell(farm, keeps[i - stacks.size()], tip))
		else: grid.add_child(_cell(farm, "chest", i, null, tip, false))
	col.add_child(grid)
	return _side(farm, col, "storage_chest", "chest", grid)


## 一件还没取出的纪念品：图标就是这件东西，悬停写名字和一句来历；点一下、右键、拖到背包都是取出（keepsake_take，照主线原来的规则）。
static func _keepsake_cell(farm, keep: Dictionary, tip: Label) -> Button:
	var cell := Button.new()
	cell.name = "keepsake_" + str(keep.id).get_slice(".", 1)
	cell.focus_mode = Control.FOCUS_NONE
	cell.custom_minimum_size = CELL
	var base := P.skin("ur_slot")
	for key in ["normal", "hover", "pressed", "disabled"]: cell.add_theme_stylebox_override(key, base)
	cell.add_theme_stylebox_override("focus", P._focus_ring())
	var pic := P.pic(icon_of(farm, str(keep.item)), Vector2(26, 26))
	pic.position = Vector2(4, 3)
	pic.size = Vector2(26, 26)
	cell.add_child(pic)
	var lore: Dictionary = farm.MainStory.LORE.get(str(keep.id), {})
	var story := str(lore.get("text", "")).get_slice("。", 0)
	var words := str(keep.title) + ("：" + story + "。" if story != "" else "")
	cell.tooltip_text = words
	cell.pressed.connect(farm._take_keepsake.bind(str(keep.id)))
	cell.gui_input.connect(_keepsake_right.bind(farm, str(keep.id)))
	cell.set_drag_forwarding(_keepsake_drag.bind(farm, keep, cell), Callable(), Callable())
	UiMotion.lively(cell, false)
	return cell


## 物品图标；纪念品（物品图标表里没有图）用主线资料里那件东西的图。
static func icon_of(farm, item_id: String) -> Texture2D:
	var icon: Texture2D = P.Notebook.item_icon(farm, item_id)
	if icon != null: return icon
	for lore_id in Grandparents.KEEPSAKE_ITEMS:
		if str(Grandparents.KEEPSAKE_ITEMS[lore_id]) == item_id:
			var path := str(farm.MainStory.LORE.get(lore_id, {}).get("image", ""))
			if path != "" and ResourceLoader.exists(path): return load(path)
	return null


static func _keepsake_right(event: InputEvent, farm, id: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT: farm._take_keepsake(id)


static func _keepsake_drag(_at: Vector2, farm, keep: Dictionary, cell: Button) -> Variant:
	var preview := Control.new()
	var pic := P.pic(icon_of(farm, str(keep.item)), Vector2(22, 22), Color(1, 1, 1, 0.85))
	pic.size = Vector2(22, 22)
	pic.position = Vector2(-11, -11)
	preview.add_child(pic)
	preview.scale = cell.get_global_transform_with_canvas().get_scale()
	cell.set_drag_preview(preview)
	return {"storage_from": "chest", "keepsake": str(keep.id)}


## 背包这边：背包图标，下面背包的全部格子（和手账背包同样的顺序）。
static func _bag_side(farm, stacks: Array, tip: Label) -> PanelContainer:
	var col := P.column(3)
	var head := P.row(4)
	head.add_child(_indent())
	head.add_child(P.ui_pic("icon_bag", Vector2(14, 14)))
	head.add_child(P.ink(farm, Loc.wrap("ui.storage.bag", "背包"), 10, P.INK, true))
	col.add_child(head)
	var in_chest := {}
	for s in stacks: in_chest[str(s.id)] = true
	var grid := _grid("bag_grid")
	var slots: Array = farm.state.get("bag", {}).get("slots", [])
	for i in slots.size():
		var item = slots[i]
		var cell := _cell(farm, "bag", i, item, tip, item != null and storable(farm, str(item.id)))
		if item != null and in_chest.has(str(item.id)) and storable(farm, str(item.id)):
			var dot := Panel.new()  # 箱子里已有同类：右上角小绿点
			dot.name = "same_in_chest"
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.add_theme_stylebox_override("panel", P.flat_box(P.GREEN, Color.TRANSPARENT, 3))
			dot.position = Vector2(CELL.x - 8, 3)
			dot.size = Vector2(5, 5)
			cell.add_child(dot)
		grid.add_child(cell)
	col.add_child(grid)
	return _side(farm, col, "storage_bag", "bag", grid)


## 中间：只有一键堆叠一个按钮（2026-11-16 主管：同类全存和它重复，删掉；纪念品改进箱子格子）。
static func _middle(farm, _stacks: Array, tip: Label) -> VBoxContainer:
	var col := P.column(8)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_vertical = Control.SIZE_FILL
	var stack := P.card("ur_slot", Vector2(36, 36), stack_all.bind(farm))
	stack.name = "storage_stack"
	var glyph := _stack_glyph()
	glyph.position = Vector2(2, 2)
	stack.add_child(glyph)
	stack.disabled = _stackable(farm).is_empty()
	if stack.disabled: stack.modulate.a = 0.45
	var stack_words := Loc.wrap("ui.storage.stack", "顺手归堆（{button}）：把包里跟箱中原有的同样物品直接堆进，手头抓着的不挪", {"button": farm.binds.key_only(STACK_KEY) if farm.binds.last_device != "pad" else farm.binds.prompt(STACK_PAD)})
	stack.tooltip_text = stack_words
	col.add_child(stack)
	col.add_child(key_cap(farm, STACK_KEY if farm.binds.last_device != "pad" else STACK_PAD))
	return col


## 卡片左上角有一截装饰丝带，标题行往右让一点。
static func _indent() -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(30, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap



## 键帽小图（2026-11-16 主管：按钮下面那个“R”字改成按键图标）：键盘画键帽、手柄画手柄按钮，上面写这个动作现在绑的键。
static func key_cap(farm, action: String) -> Control:
	var pad: bool = farm.binds.last_device == "pad"
	var text := str(farm._cue_key(action))
	var w := 14.0 if text.length() <= 1 else 22.0
	var box := Control.new()
	box.name = "stack_key"
	box.custom_minimum_size = Vector2(w, 13)
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := P.ui_pic("ur_pad_button" if pad else ("ur_key" if w <= 14.0 else "ur_key_wide"), Vector2(w, 13))
	cap.size = Vector2(w, 13)
	box.add_child(cap)
	var l := P.ink(farm, text, 8, P.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, 0)
	l.size = Vector2(w, 12)
	box.add_child(l)
	return box


## 一键堆叠的图标（缺正式图 ur_ic_stack，先用纸色小块拼）：左边两小叠 → 向右箭头 → 右边合成一高叠。
static func _stack_glyph() -> Control:
	var g := Control.new()
	g.name = "stack_glyph"
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := Color("6b4a32")
	var block := func(at: Vector2, fill: Color) -> void:
		var p := Panel.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := P.flat_box(fill, ink, 1)
		st.set_border_width_all(1)
		p.add_theme_stylebox_override("panel", st)
		p.position = at
		p.size = Vector2(6, 5)
		g.add_child(p)
	var gold := Color("f0c870")
	var leaf := Color("9fc56a")
	for at in [Vector2(3, 15), Vector2(3, 19)]: block.call(at, gold)
	for at in [Vector2(10, 15), Vector2(10, 19)]: block.call(at, leaf)
	var arrow := P.ui_pic("ur_arrow_r", Vector2(7, 7))
	arrow.position = Vector2(16, 14)
	arrow.size = Vector2(7, 7)
	g.add_child(arrow)
	for i in 4: block.call(Vector2(23, 7 + i * 4), gold if i < 2 else leaf)
	return g


## 半边的底：整块（连格子之间的缝）都能放下拖来的东西。
static func _side(farm, content: Control, node_name: String, which: String, grid: GridContainer) -> PanelContainer:
	var side := PanelContainer.new()
	side.name = node_name
	side.add_theme_stylebox_override("panel", P.skin("ur_card"))
	side.add_child(content)
	for c in [side, content, grid]:
		c.mouse_filter = Control.MOUSE_FILTER_STOP if c == side else Control.MOUSE_FILTER_PASS
		c.set_drag_forwarding(Callable(), _drop_ok.bind(which, null), _drop_on.bind(farm, which))
	return side


static func _grid(node_name: String) -> GridContainer:
	var g := GridContainer.new()
	g.name = node_name
	g.columns = COLUMNS
	g.add_theme_constant_override("h_separation", 2)
	g.add_theme_constant_override("v_separation", 2)
	return g


## 工具、钓竿这些不是“货物”的东西不能存（规则在会话里，这里只是先把格子变淡）。
static func storable(farm, id: String) -> bool:
	return farm.Config.survival_items().get(id, {}).get("type", "goods") == "goods"


## 一格：物品图标、右下角数量、品质星（有品质时左上角一颗小星）。side 是 "chest" 或 "bag"。
static func _cell(farm, side: String, i: int, item, tip: Label, movable: bool) -> Button:
	var cell := Button.new()
	cell.name = "%s_%d" % [side, i]
	cell.focus_mode = Control.FOCUS_NONE
	cell.custom_minimum_size = CELL
	var base := P.skin("ur_slot")
	for key in ["normal", "hover", "pressed", "disabled"]: cell.add_theme_stylebox_override(key, base)
	cell.add_theme_stylebox_override("focus", P._focus_ring())
	if item != null:
		var icon: Texture2D = icon_of(farm, str(item.id))
		var pic := P.pic(icon, Vector2(26, 26), Color.WHITE if movable else Color(1, 1, 1, 0.4))
		pic.position = Vector2(4, 3)
		pic.size = Vector2(26, 26)
		cell.add_child(pic)
		if int(item.quantity) > 1:
			var n := P.ink(farm, str(int(item.quantity)), 8)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			n.position = Vector2(2, CELL.y - 12)
			n.size = Vector2(CELL.x - 5, 10)
			n.add_theme_color_override("font_outline_color", Color("fff8e6"))
			n.add_theme_constant_override("outline_size", 3)
			cell.add_child(n)
		if int(item.get("quality", 0)) > 0:
			var q_pic: Control = P.UiSkin.quality_node(int(item.quality), farm.settings.marks_bad(), farm.font, 10.0)
			if q_pic != null:
				q_pic.position = Vector2(2, 2)
				cell.add_child(q_pic)
			else:
				var star := P.ink(farm, "★", 8, [Color.WHITE, Color("8fa3b8"), Color("d9a520"), Color("a05ad0")][clampi(int(item.quality), 0, 3)])
				star.position = Vector2(2, 0)
				cell.add_child(star)
		var words := "%s ×%d" % [farm._item_name(str(item.id)), int(item.quantity)]
		if not movable: words += "　" + Loc.wrap("ui.storage.tool_stays", "（工具随身留背包里）")
		cell.tooltip_text = words
		if movable:
			cell.pressed.connect(_move.bind(farm, side, item, int(item.quantity)))
			cell.gui_input.connect(_right_click.bind(farm, side, item))
			cell.set_drag_forwarding(_drag_from.bind(farm, side, item, cell), _drop_ok.bind(side, cell), _drop_on.bind(farm, side))
		else:
			cell.disabled = true
	else:
		cell.disabled = true  # 空格不抢手柄焦点；拖进来照样能放（放到这一边哪一格都行）
		cell.set_drag_forwarding(Callable(), _drop_ok.bind(side, cell), _drop_on.bind(farm, side))
	if movable: UiMotion.lively(cell, false)
	return cell


## 搬：箱子格子里的取回背包，背包格子里的存进箱子。数量不超过这一组。
static func _move(farm, side: String, item: Dictionary, quantity: int) -> void:
	var action := "chest_take" if side == "chest" else "chest_put"
	farm._home_storage_command(action, str(item.id), int(item.get("quality", 0)), maxi(1, quantity))


static func _right_click(event: InputEvent, farm, side: String, item: Dictionary) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_move(farm, side, item, 1)



# ---------------------------------------------------------------- 一键堆叠（2026-11-16，规则在 config/game_rules.json 的 CHEST_STACK）
## 背包里能堆进去的种类（箱子里已有、不是工具、不是手上举着的那一种）：只给按钮变灰用，真正放多少由会话的 chest_stack 定。
static func _stackable(farm) -> Array:
	var kinds := {}
	for s in farm.state.get("home_storage", []): kinds["%s|%d" % [s.id, int(s.get("quality", 0))]] = true
	var held = farm._held()
	var out := []
	for item in farm.state.get("inventory", []):
		var key := "%s|%d" % [item.id, int(item.get("quality", 0))]
		if not kinds.has(key) or not storable(farm, str(item.id)) or key in out: continue
		if held != null and str(held.id) == str(item.id) and int(held.get("quality", 0)) == int(item.get("quality", 0)): continue
		out.append(key)
	return out


static func stack_all(farm) -> void:
	if farm.modal_kind != "home_storage": return
	var held = farm._held()
	var keep := {"item": "", "quality": 0}
	if held != null: keep = {"item": str(held.id), "quality": int(held.get("quality", 0))}
	var done: Dictionary = farm._command("chest_stack", {"plot_id": HomeLayout.STORAGE, "keep_item": keep.item, "keep_quality": keep.quality})
	if not done.get("ok", false):
		farm.tell(Loc.wrap("ui.storage.stack_none", "包里没找见能跟箱中原物凑成一堆的东西。"))
		return
	var info: Dictionary = done.get("result", {}).get("chest_stack", {})
	farm.tell(Loc.wrap("ui.storage.stack_done", "麻利叠进去 {n} 样东西。", {"n": int(info.get("kinds", 0))}))
	farm.show_home_storage()
	_flash(farm, info.get("slots", []))


## 放进去的格子闪一下（亮一下再退回；“减少动态效果”时只亮一下不渐变）。
static func _flash(farm, slots: Array) -> void:
	var seconds := float(GameConfig.CHEST_STACK.get("flash_seconds", 0.6))
	for i in slots:
		var cell = farm.modal_body.find_child("chest_%d" % int(i), true, false) if is_instance_valid(farm.modal_body) else null
		if cell == null: continue
		var glow := Panel.new()
		glow.name = "stack_flash"
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := P.flat_box(Color(1.0, 0.93, 0.55, 0.75), Color("e0a030"), 4)
		s.set_border_width_all(2)
		glow.add_theme_stylebox_override("panel", s)
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cell.add_child(glow)
		if UiMotion.reduced:
			glow.get_tree().create_timer(seconds).timeout.connect(glow.queue_free)
			continue
		var t := glow.create_tween()
		t.tween_property(glow, "modulate:a", 0.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(glow.queue_free)
		UiMotion.pop(cell)


# ---------------------------------------------------------------- 拖放
static func _drag_from(_at: Vector2, farm, side: String, item: Dictionary, cell: Button) -> Variant:
	var preview := Control.new()
	var pic := P.pic(icon_of(farm, str(item.id)), Vector2(22, 22), Color(1, 1, 1, 0.85))
	pic.size = Vector2(22, 22)
	pic.position = Vector2(-11, -11)
	preview.add_child(pic)
	preview.scale = cell.get_global_transform_with_canvas().get_scale()
	cell.set_drag_preview(preview)
	cell.modulate = Color(1, 1, 1, 0.45)
	preview.tree_exited.connect(func(): if is_instance_valid(cell): cell.modulate = Color.WHITE)
	return {"storage_from": side, "item": item}


## 只能拖到另一边（箱子拖到背包、背包拖到箱子）；那一格亮一下。
static func _drop_ok(_at: Vector2, data: Variant, side: String, cell: Button) -> bool:
	var ok: bool = data is Dictionary and data.has("storage_from") and str(data.storage_from) != side
	if cell == null: return ok
	if is_instance_valid(cell): cell.self_modulate = Color(1.15, 1.05, 0.75) if ok else Color.WHITE
	if ok and not cell.mouse_exited.is_connected(_unhint.bind(cell)): cell.mouse_exited.connect(_unhint.bind(cell))
	return ok


static func _unhint(cell: Button) -> void:
	if is_instance_valid(cell): cell.self_modulate = Color.WHITE


static func _drop_on(_at: Vector2, data: Variant, farm, _side: String) -> void:
	if data.has("keepsake"):
		farm._take_keepsake(str(data.keepsake))
		return
	var item: Dictionary = data.item
	_move(farm, str(data.storage_from), item, int(item.quantity))

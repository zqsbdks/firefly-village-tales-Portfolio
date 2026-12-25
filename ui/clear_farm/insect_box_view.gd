extends "res://ui/components/closeup_view.gd"
## 虫箱内部大场景：小箱 1×1、中箱 2×1、大箱 2×2 屏，虫身按档案体型和斗虫外框校正。
## 镜头与水族馆共用；只读会话投影，喂食、搬虫仍由原命令处理。
const UiSkin = preload("res://ui/components/ui_skin.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const InsectRig = preload("res://ui/components/insect_rig.gd")
const InsectFit = preload("res://ui/components/insect_fit.gd")
const InsectMotion = preload("res://ui/components/insect_motion.gd")
## 虫和箱里的东西互动（2026-11-17 虫子动作四点①）：停下来时有一半机会做一件事——按箱子种类挑：
## 朽木、旧木箱、洞穴钻进去躲一会儿再钻出来；叶、竹、花园箱爬枝（离地慢爬）；水箱里水生虫划水（身后一圈圈水纹），
## 别的虫在水边喝水；哪种箱子都会低头吃东西。只是表现，不碰喂食、心情这些规则。
const ACTS := {"kuchiki": ["burrow", "eat"], "old": ["burrow", "eat"], "cave": ["burrow", "eat"], "amber": ["eat"],
	"leaf": ["climb", "eat"], "bamboo": ["climb", "eat"], "garden": ["climb", "eat"], "sand": ["burrow", "eat"], "water": ["paddle", "drink"]}
const WATER_KINDS := ["waterbug", "strider"]
const BURROW_IN := 1.0 ## 钻进去、钻出来各多久

const Backdrop = preload("res://ui/clear_farm/insect_box_scenery.gd")
const SCENE_SIZE := {"s": Vector2(1280, 720), "m": Vector2(2560, 720), "l": Vector2(2560, 1440)}
const Ruler = preload("res://ui/components/outdoor_scale.gd")
const Config = preload("res://runtime/game_config.gd")

var farm
var box_id := ""
var group: Array = []  ## 这一组的箱子编号（翻箱用）
var bugs := {}  ## 虫编号 → {node, pos, to, wait, t}
var rng := RandomNumberGenerator.new()
var bar: HBoxContainer
var picker: VBoxContainer
var bg: Backdrop
var scene_root: Node2D
var _scene_box := ""
var _selected := ""
const CAGE_ART := "res://assets/items/insect_boxes/insect_cage_%s_icon.png"
var pager = null  ## 共用的无字翻页器
var _hidden_for_modal := false
var ripples: Node2D ## 水纹画在背景上、虫底下
var _rings: Array = [] ## {p, age}


func setup(owner_farm, id: String) -> void:
	farm = owner_farm
	box_id = id
	rng.seed = hash(id)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	maximum_zoom = 4.0
	scene_root = Node2D.new(); scene_root.name = "BoxWorld"; add_child(scene_root)
	bg = Backdrop.new(); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; scene_root.add_child(bg)
	ripples = Node2D.new(); ripples.z_index = 1; ripples.draw.connect(_draw_ripples); scene_root.add_child(ripples)
	bar = HBoxContainer.new(); bar.add_theme_constant_override("separation", 8); add_child(bar)
	view_changed.connect(_sync_camera)
	clicked.connect(_pick_bug)



## 进了画面、有了大小再摆虫（刚建出来时大小是 0）；大小变了重画背景。
func _ready() -> void:
	super._ready()
	_sound("chest_open")
	_refresh()
	queue_redraw()


func _box() -> Dictionary:
	for b in farm.state.get("insect_boxes", []):
		if str(b.id) == box_id: return b
	return {}


func _bug(id: String) -> Dictionary:
	for b in farm.state.get("insects", []):
		if str(b.id) == id: return b
	return {}


## 重新读视图：这一组有哪些箱子、这一箱住了谁，按钮和虫跟着换。
func _refresh() -> void:
	var box := _box()
	if box.is_empty(): _close(); return
	group = farm.state.get("insect_boxes", []).filter(func(b): return str(b.area) == str(box.area)).map(func(b): return str(b.id))
	var scene_key := "%s/%s/%s" % [box_id, box.get("kind", "old"), box.get("tier", "s")]
	if _scene_box != scene_key:
		_scene_box = scene_key
		world = SCENE_SIZE.get(str(box.get("tier", "s")), SCENE_SIZE.s)
		bg.configure(str(box.get("kind", "old")), box_id, world)
		_selected = ""
		_rings.clear()
		show_all()
	var cage: Dictionary = farm.state.get("insect_cage", {})
	if pager == null:
		pager = preload("res://ui/components/pager_dots.gd").new()
		add_child(pager)
		pager.page_changed.connect(_jump)
	pager.set_pages(group.size(), group.find(box_id))
	for c in bar.get_children(): bar.remove_child(c); c.queue_free()
	bar.add_child(_icon_button("FeedBox", Notebook.item_icon(farm, preload("res://runtime/rule_tables.gd").presentation().box_feed_icon), _pick_food))
	if int(cage.get("count", 0)) + int(cage.get("porch", 0)) > 0:
		var put := _icon_button("PutAll", UiSkin.tex("ur_cage_to_box"), _put_all)
		put.tooltip_text = preload("res://runtime/localization.gd").t("guide.put_all")
		put.accessibility_name = put.tooltip_text
		bar.add_child(put)
		if farm.guide.enabled and not farm.guide.seen.has("path_cage"):
			put.focus_mode = Control.FOCUS_ALL
			_focus_put_if_visible.call_deferred()
	bar.add_child(_icon_button("CloseBox", UiSkin.tex("ur_ic_back"), _close))
	# 虫：没了的去掉，新来的放进去。
	for id in bugs.keys():
		if not id in box.insect_ids:
			bugs[id].node.queue_free(); bugs.erase(id)
	for id in box.insect_ids:
		if bugs.has(str(id)): continue
		var info := _bug(str(id))
		var node := _bug_node(str(info.get("name", "")),info)
		scene_root.add_child(node)
		var at := _random_spot()
		node.position = at
		bugs[str(id)] = {"node": node, "pos": at, "to": at, "wait": rng.randf_range(0.2, 2.0), "t": rng.randf() * 10.0}
	_sync_camera()
	queue_redraw()


func _focus_put_if_visible() -> void:
	var put := bar.get_node_or_null("PutAll") as Button
	if put != null and put.is_visible_in_tree():
		put.grab_focus()


func _icon_button(id: String, texture: Texture2D, callback: Callable) -> Button:
	var button: Button = farm._button("", callback)
	button.name = id
	button.icon = texture
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(40, 40)
	return button


func _sync_camera() -> void:
	if scene_root == null: return
	scene_root.position = _offset()
	scene_root.scale = Vector2.ONE * zoom


## 以一屏高度作近看基准，大箱加高也不把最大倍率减半；水族馆保持原行为。
func fit_zoom() -> float:
	return maxf(min_zoom(), size.y / 720.0) if size.y > 0 else 1.0


func _bug_node(insect_name: String, info: Dictionary = {}) -> Node2D:
	var grade := str(Config._insect_data(insect_name).get("size","medium"))
	if info.has("fusion_plan"):
		grade = ["tiny","small","medium","large","huge"][int(info.fusion_plan.grade)-1]
	var body_px := float(Ruler.TABLE.data.box_body_px) * float(Ruler.TABLE.data.box_grades[grade])
	var path: String = farm._individual_rig(info) if info.has("fusion_plan") else farm._own_rig(insect_name)
	if path != "":
		var rig = InsectRig.new()
		rig.setup({"rig": path})
		rig.scale = Vector2.ONE * InsectFit.scale_for(rig, body_px)
		rig.set_meta("radius", InsectFit.reach(rig) * rig.scale.x)
		rig.z_index = 5  # 腿是 z_index -3（压在身体下面），整只虫抬高，不然腿落到背景底下看不见（2026-11-17 用户：独角仙没有脚）
		return rig
	var holder := Node2D.new()
	holder.z_index = 5
	var shown = farm._insect_map_visual(insect_name)
	if not shown[0].is_empty() and ResourceLoader.exists(str(shown[0].variant.path)):
		var s := Sprite2D.new()
		s.texture = load(str(shown[0].variant.path))
		s.region_enabled = true
		s.region_rect = Ruler.bounds(s.texture)
		s.scale = Vector2.ONE * Ruler.fit(s.region_rect.size,Vector2.ONE * body_px)
		holder.set_meta("radius",s.region_rect.size.length() * s.scale.x * 0.5)
		holder.add_child(s)
	return holder


## 箱壁留固定宽度，场景向左右、上下扩展时活动空间同步变大。
func _area() -> Rect2:
	return Rect2(Vector2.ZERO, world)


func _inner() -> Rect2:
	var margin := Vector2.ONE * (Backdrop.RIM + float(Ruler.TABLE.data.box_body_px))
	return Rect2(margin, world - margin * 2.0)


func _random_spot() -> Vector2:
	var r := _inner()
	return r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)


func _process(delta: float) -> void:
	if _hidden_for_modal:
		reset_pointer()
		if not is_instance_valid(farm.modal):
			_hidden_for_modal = false; visible = true; farm._sync_view(); _refresh()
		return
	if not _detail_open() and not is_instance_valid(picker): super._process(delta)
	else: reset_pointer()
	if pager != null: pager.position = Vector2(20, size.y - pager.size.y - 20)
	bar.position = Vector2(size.x - bar.size.x - 20, size.y - 56)
	if UiMotion.reduced:
		return
	for id in bugs:
		var b: Dictionary = bugs[id]
		b.t = float(b.t) + delta
		var node: Node2D = b.node
		if str(b.get("act", "")) != "":
			_act_step(b, delta)
			continue
		if float(b.wait) > 0.0:
			b.wait = float(b.wait) - delta
			if node.has_method("pose"): node.pose("idle", float(b.t))
			if float(b.wait) <= 0.0:
				b.to = _random_spot()
				_maybe_act(b)
			continue
		var step: Vector2 = (b.to - b.pos)
		if step.length() < 2.0:
			b.wait = rng.randf_range(0.8, 3.0)
			continue
		var move: Vector2 = step.normalized() * minf(step.length(), 28.0 * delta)
		b.pos = b.pos + move
		node.position = b.pos
		node.rotation = lerp_angle(node.rotation, move.angle() + PI * 0.5, minf(1.0, delta * 6.0))
		if node.has_method("pose"): node.pose("crawl", float(b.t))
	for r in _rings: r.age = float(r.age) + delta
	_rings = _rings.filter(func(r): return float(r.age) < 1.4)
	if is_instance_valid(ripples): ripples.queue_redraw()


## 停下来时挑一件和箱子里东西有关的事做（有骨架的虫才做）。
func _maybe_act(b: Dictionary) -> void:
	var node: Node2D = b.node
	if not node.has_method("pose") or rng.randf() > 0.5: return
	var kind := str(_box().get("kind", "old"))
	var choices: Array = ACTS.get(kind, ["eat"]).duplicate()
	var body := InsectMotion.kind(node)
	if "paddle" in choices and not body in WATER_KINDS: choices.erase("paddle")
	if "drink" in choices and body in WATER_KINDS and choices.size() > 1: choices.erase("drink")
	if "climb" in choices and body in InsectMotion.FLYERS: choices.erase("climb")
	if choices.is_empty(): return
	var act := str(choices[rng.randi() % choices.size()])
	b.act = act; b.act_t = 0.0
	b.act_len = {"burrow": BURROW_IN * 2.0 + rng.randf_range(2.0, 4.0), "eat": rng.randf_range(2.5, 4.5), "drink": rng.randf_range(2.0, 3.5),
		"climb": rng.randf_range(2.5, 4.0), "paddle": rng.randf_range(2.5, 4.0)}[act]


## 做着一件事：按进度摆姿势，做完回到“停一会儿再走”。
func _act_step(b: Dictionary, delta: float) -> void:
	var node: Node2D = b.node
	b.act_t = float(b.act_t) + delta
	var t := float(b.act_t)
	var total := float(b.act_len)
	match str(b.act):
		"eat": node.pose("eat", t)
		"drink": node.pose("drink", t)
		"burrow":
			# 钻进去 → 躲着（只剩一点影子）→ 钻出来
			var u := clampf(t / BURROW_IN, 0.0, 1.0) if t < total - BURROW_IN else clampf((total - t) / BURROW_IN, 0.0, 1.0)
			node.pose("burrow", u)
			node.modulate.a = 1.0 - 0.85 * InsectMotion.smooth(clampf((u - 0.3) / 0.7, 0.0, 1.0))
		"climb":
			# 爬上枝条：离地慢慢往箱子上方挪
			node.pose("climb", t)
			var r := _inner()
			b.pos = Vector2(b.pos.x, maxf(r.position.y, float(b.pos.y) - 9.0 * delta))
			node.position = b.pos
			node.rotation = lerp_angle(node.rotation, 0.0, minf(1.0, delta * 3.0))
		"paddle":
			# 划水：往前滑一段，身后一圈圈水纹
			node.pose("crawl", t * 1.6)
			var dir := Vector2.from_angle(node.rotation - PI * 0.5)
			var r2 := _inner()
			var next: Vector2 = b.pos + dir * 22.0 * delta
			if not r2.has_point(next): node.rotation += PI * 2.4 * delta
			else: b.pos = next
			node.position = b.pos
			if fmod(t, 0.45) < delta: _rings.append({"p": b.pos - dir * 8.0, "age": 0.0})
	if t >= total:
		b.act = ""; b.wait = rng.randf_range(0.6, 2.0)
		node.modulate.a = 1.0


func _draw_ripples() -> void:
	if bugs.has(_selected):
		ripples.draw_arc(bugs[_selected].pos, float(bugs[_selected].node.get_meta("radius",Ruler.TABLE.data.box_body_px)), 0, TAU, 48, Color("f4d580"), 2.0 / zoom)
	for r in _rings:
		var k := float(r.age) / 1.4
		ripples.draw_arc(r.p, 6.0 + 16.0 * k, 0.0, TAU, 24, Color(1, 1, 1, 0.45 * (1.0 - k)), 1.2)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("2a1d12"))


## 玩家体验会话的详情面板开着时（farm.insect_detail），箱子场景不处理按键和点击，免得把面板后面的箱子翻走。
func _detail_open() -> bool:
	return "insect_detail" in farm and is_instance_valid(farm.insect_detail)


func _gui_input(event: InputEvent) -> void:
	if _detail_open() or _hidden_for_modal or is_instance_valid(picker): reset_pointer(); return
	super._gui_input(event)


func _pick_bug(at: Vector2) -> void:
	var best := ""
	var near := INF
	for id in bugs:
		var distance := to_screen(bugs[id].pos).distance_to(at)
		var radius := float(bugs[id].node.get_meta("radius",Ruler.TABLE.data.box_body_px))
		if distance < near and distance <= maxf(12.0,radius * zoom): near = distance; best = id
	if best != "": _open_bug(best)


## 箱子快捷操作先于底层农场；方向键不再翻箱，免得平移时误切。
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _detail_open() or _hidden_for_modal: return
	if is_instance_valid(picker) and event.is_action_pressed("ui_accept"): return
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(picker): picker.queue_free()
		else: _close()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_Q: if not is_instance_valid(picker): _flip(-1)
			KEY_E: if not is_instance_valid(picker): _flip(1)
			KEY_F: _pick_food()
			KEY_P: if not is_instance_valid(picker): _put_all()
			KEY_HOME: if not is_instance_valid(picker): show_all()
			KEY_TAB: if not is_instance_valid(picker): _select_next()
			KEY_ENTER, KEY_KP_ENTER:
				if not is_instance_valid(picker): _open_selected()
			KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_EQUAL, KEY_MINUS, KEY_KP_ADD, KEY_KP_SUBTRACT, KEY_PAGEUP, KEY_PAGEDOWN:
				if is_instance_valid(picker): return
			_: return
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_LEFT_SHOULDER: if not is_instance_valid(picker): _flip(-1)
			JOY_BUTTON_RIGHT_SHOULDER: if not is_instance_valid(picker): _flip(1)
			JOY_BUTTON_Y: _pick_food()
			JOY_BUTTON_BACK: if not is_instance_valid(picker): _put_all()
			JOY_BUTTON_RIGHT_STICK: if not is_instance_valid(picker): show_all()
			JOY_BUTTON_X: if not is_instance_valid(picker): _select_next()
			JOY_BUTTON_A: if not is_instance_valid(picker): _open_selected()
			_: return
	else: return
	get_viewport().set_input_as_handled()


func _select_next() -> void:
	if bugs.is_empty(): return
	var ids := bugs.keys()
	_selected = str(ids[(ids.find(_selected) + 1) % ids.size()])
	set_view(maxf(zoom, fit_zoom()), bugs[_selected].pos)


func _open_selected() -> void:
	if not bugs.has(_selected): _select_next()
	if bugs.has(_selected): _open_bug(_selected)


## 点一只虫：玩家体验会话的详情面板 farm.show_insect_detail(编号, 关闭回调)，单独一层盖在箱子上，关掉时告诉我有没有改动；
## 那边还没合进来时退回喂食窗口（先把箱子藏起来，窗口关掉再回来）。
func _open_bug(id: String) -> void:
	reset_pointer()
	if farm.has_method("show_insect_detail"):
		farm.show_insect_detail(id, _detail_closed)
		return
	farm.show_feed(id)
	_hidden_for_modal = true
	visible = false


func _detail_closed(changed: bool) -> void:
	if not changed or not is_inside_tree(): return
	farm._sync_view()
	_refresh()


func _flip(step: int) -> void:
	if group.is_empty(): return
	var i := group.find(box_id)
	_jump((i + step + group.size()) % group.size())


func _jump(index: int) -> void:
	if index < 0 or index >= group.size() or group[index] == box_id: return
	if is_instance_valid(picker): picker.queue_free()
	box_id = group[index]
	_sound("ui_page")
	for id in bugs.keys(): bugs[id].node.queue_free()
	bugs.clear()
	_refresh()


func _put_all() -> void:
	var done: Dictionary = farm._command("insect_put_all", {"box_id": box_id})
	if done.get("ok", false):
		var moved: Array = done.get("result", {}).get("moved", [])
		if not moved.is_empty(): _sound("item_place")
		var left := int(done.result.get("cage_left", 0))
		farm.tell(preload("res://runtime/localization.gd").t("ui.insect_box.put_all_left", {"moved": moved.size(), "left": left}) if left > 0 else preload("res://runtime/localization.gd").t("ui.insect_box.put_all", {"moved": moved.size()}))
		# 第一次放进虫箱的顺带问一次要不要取名（2026-11-16），能直接跳过；窗口在箱子下面那一层，先把箱子藏起来，问完再回来。
		farm._sync_view() # 刚放进来的虫要先同步进界面数据，才查得到它们问过名字没有
		var came: Array = moved.map(func(m): return str(m.get("insect_id", "")) if m is Dictionary else str(m))
		if farm.has_method("ask_insect_names") and not farm.insect_names_pending(came).is_empty():
			_refresh() # 箱子里先把新来的虫摆上，问完名字回来就是摆好的
			_hidden_for_modal = true
			visible = false
			farm.ask_insect_names(came)
			return
	_refresh()


## 喂这一箱：列出背包里虫能吃的东西，选一种给每只今天没喂过的各喂一次。
func _pick_food() -> void:
	if is_instance_valid(picker): picker.queue_free(); return
	picker = VBoxContainer.new()
	add_child(picker)
	var foods := {}
	for slot in farm.state.get("inventory", []):
		var item := str(slot.get("id", ""))
		if not farm.session.Config.feed_profile(item, int(slot.get("quality", 0))).is_empty():
			foods[item] = int(foods.get(item, 0)) + int(slot.get("quantity", 0))
	if foods.is_empty():
		farm.tell(preload("res://runtime/localization.gd").t("ui.insect_box.no_food")); picker.queue_free(); return
	for item in foods:
		var button := _icon_button("Food_" + str(item), Notebook.item_icon(farm, str(item)), _feed_all.bind(item))
		button.focus_mode = Control.FOCUS_ALL
		picker.add_child(button)
	if picker.get_child_count() > 0: picker.get_child(0).grab_focus()
	picker.position = Vector2(size.x - 260, size.y - 80 - 44 * foods.size())


func _feed_all(item: String) -> void:
	if is_instance_valid(picker): picker.queue_free()
	var fed := 0
	for id in _box().get("insect_ids", []):
		if bool(_bug(str(id)).get("fed_today", false)): continue
		if not farm._command("feed", {"insect_id": str(id), "item_id": item, "quality": 0}).get("ok", false): break
		fed += 1
	farm.tell(preload("res://runtime/localization.gd").t("ui.insect_box.fed", {"count": fed}) if fed > 0 else preload("res://runtime/localization.gd").t("ui.insect_box.fed_none"))
	_refresh()


func _close() -> void:
	_sound("chest_close")
	queue_free()


## 音效（ui/audio/audio_manager.gd，自动加载在 /root/Audio；单跑测试时没有就不响）。
func _sound(id: String) -> void:
	var audio = get_node_or_null("/root/Audio")
	if audio != null: audio.sfx(id)

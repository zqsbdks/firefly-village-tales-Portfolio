extends Control
const Loc = preload("res://runtime/localization.gd")
## 试炼之窟 floor screen: click a node to strike it with the pickaxe, find the ladder under a stone,
## go down or leave. Every outcome comes from the session (mine_hit / mine_descend / mine_leave);
## the trial at every tenth floor is fought through the farm's normal battle screen.
const ContentSprite = preload("res://ui/components/content_sprite.gd")
const ImpactFx = preload("res://ui/components/impact_fx.gd")  # 敲一下矿点抖、飞石屑火星，敲碎裂开（2026-11-13）
const UiMotion = preload("res://ui/components/ui_motion.gd")
const UiSkin = preload("res://ui/components/ui_skin.gd")
const COLUMNS = 5
const CELL = Vector2(56,48)
## 矿洞美术（2026-11-11，美术检查补图 art_work/art_audit_20261111/，切图 tools/art/audit/slice_audit_art.py）：
## 两个洞各一张地面背景 bg_<洞>.png；矿点按名字取 node_<图>.png，九曲旧矿的矿脉按种类取 node_ore1～6（按画面大小预先缩好，一比一画，脚底贴格子底）。
## 图不在照旧纯色底、登记表里的 scenery:mine_* 图。
const MINE_ART := "res://assets/minigames/mine/"
const NODE_ART := {"刻纹石": "carved", "琥珀石": "amber", "石头": "stone", "大石头": "bigstone", "煤石": "coal",
	"宝石点": "gem", "晶洞": "geode", "化石石": "fossil"}
var _art := {}
var _shake := {}  # 矿点序号 → 还要抖几秒

var farm
var cave := "trial" ## trial 试炼之窟、old 九曲旧矿（2026-11-09）
var status := {}
var note := ""
## 手柄、键盘也能玩（2026-11-10，路线图 M3-01）：移动键挑矿点（四行五列，最下面一行是按钮），确认键（用工具或查看互动）敲或按，手账键回地面。
## sel 是选中的矿点序号（0～19），按钮是 100 + 第几个；-1 是还没用手柄、键盘挑过（只用鼠标时不画框）。
var sel := -1

func setup(owner_farm) -> void:
	farm = owner_farm
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # 背景按窗口大小缩放，线性取色不起锯齿
	var audio = farm.get_node_or_null("/root/Audio")  # 洞里换成洞窟的曲子和滴水声，出来再换回去
	if audio != null:
		audio.push_ambient(["amb_cave"])
	refresh()

## 洞里的曲子（2026-11-11 主管定）：试炼之窟放 trial、九曲旧矿放 mine，第 30 层起都换成矿洞深处 mine_deep。
var _tune := ""
func _sync_music() -> void:
	var audio = farm.get_node_or_null("/root/Audio")
	var want := "mine_deep" if int(status.get("floor",0))>=30 else ("trial" if cave=="trial" else "mine")
	if audio == null or want==_tune: return
	if _tune!="": audio.pop_music(_tune)
	audio.push_music(want)
	_tune = want

func _exit_tree() -> void:
	var audio = get_node_or_null("/root/Audio")
	if audio != null:
		if _tune!="": audio.pop_music(_tune)
		audio.pop_ambient()

func refresh() -> void:
	status = farm.session.old_mine_status() if cave=="old" else farm.session.mine_status()
	if int(status.get("floor",0))<1:
		queue_free()
		return
	_sync_music()
	queue_redraw()

func _mine_tex(name: String) -> Texture2D:
	if not _art.has(name):
		var path := MINE_ART + name + ".png"
		_art[name] = load(path) if name != "node_" and ResourceLoader.exists(path) else null
	return _art[name]

## 一比一画，脚底中点在 base；没图返回 false。
func _draw_node(tex: Texture2D, base: Vector2) -> bool:
	if tex == null: return false
	draw_texture(tex, (base - Vector2(tex.get_width() / 2.0, tex.get_height())).round())
	return true

func _origin() -> Vector2:
	var vp = get_viewport_rect().size
	return vp/2.0-Vector2(COLUMNS*CELL.x,4*CELL.y)/2.0+Vector2(0,10)

func _node_at(at: Vector2) -> int:
	var local = at-_origin()
	if local.x<0 or local.y<0: return -1
	var col = int(local.x/CELL.x); var row = int(local.y/CELL.y)
	if col>=COLUMNS or row>=4: return -1
	return row*COLUMNS+col

func _buttons() -> Array:
	var vp = get_viewport_rect().size; var y = vp.y/2.0+4*CELL.y/2.0+20
	# 背包（2026-11-11 主管定）：背包满了敲不碎时能打开背包扔东西，不用回地面。
	var out = [["leave",Loc.t("ui.mine.btn.leave"),Rect2(vp.x/2.0+60,y,90,18)],["bag",Loc.t("ui.mine.btn.bag_full" if farm.bag_is_full() else "ui.mine.btn.bag"),Rect2(vp.x/2.0-45,y,90,18)]]
	# 最深一层（试炼之窟 100、九曲旧矿 60）没有再往下的路，不给“下到下一层”（2026-11-11 野外检查）。
	if status.get("ladder",false) and status.get("trial","")=="" and not _bottom(): out.append(["descend",Loc.t("ui.mine.btn.descend"),Rect2(vp.x/2.0-150,y,90,18)])
	if status.get("trial","")!="": out.append(["trial",Loc.t("ui.mine.btn.trial"),Rect2(vp.x/2.0-150,y,90,18)])
	# 按画面从左到右排（手柄、方向键在按钮之间左右挪就是画面上的左右）。
	out.sort_custom(func(a, b): return a[2].position.x < b[2].position.x)
	return out

func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT): return
	accept_event()
	for button in _buttons():
		if button[2].has_point(event.position):
			_press(str(button[0]))
			return
	var node = _node_at(event.position)
	if node>=0 and node<status.get("nodes",[]).size() and not status.nodes[node].broken: _hit(node)

## 打开背包时面板先藏起来（背包在下面一层画），背包关上就回来。
func _process(delta: float) -> void:
	if not visible and farm != null and not is_instance_valid(farm.modal):
		visible = true
		refresh()
	# 打击感的震屏（2026-11-15，hit_feel 表的 mine 行）：矿洞是全屏画面，地图镜头被盖住，整个画面跟着震（世界单位按 2 倍换成画面像素）
	var feel = farm.hit_feel if farm != null else null
	var off: Vector2 = (feel.shake_offset() * 2.0).round() if feel != null else Vector2.ZERO
	if position != off: position = off
	if _shake.is_empty(): return
	for i in _shake.keys():
		_shake[i] -= delta
		if _shake[i] <= 0.0: _shake.erase(i)
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo: return
	if not visible: return
	if event.keycode==KEY_ESCAPE:
		_press("leave")
		accept_event()
		return
	if farm != null and "binds" in farm and input_action(farm.binds.action_of_key(event.physical_keycode), true): accept_event()


## 手柄、键盘的动作：移动键挑、确认键敲或按、手账键离开。只吃按下，松开照常交回去。
func input_action(action: String, pressed: bool) -> bool:
	if not pressed or not visible: return false
	match action:
		"move_up": _step(Vector2i(0, -1))
		"move_down": _step(Vector2i(0, 1))
		"move_left": _step(Vector2i(-1, 0))
		"move_right": _step(Vector2i(1, 0))
		"use_tool", "interact": confirm()
		"menu": _press("leave")
		_: return false
	return true


## 按确认：选中矿点就敲，选中按钮就按；还没挑过就先落到第一块没碎的矿点。
func confirm() -> void:
	if sel < 0:
		_step(Vector2i.ZERO)
		return
	if sel >= 100:
		var buttons := _buttons()
		if sel - 100 < buttons.size(): _press(str(buttons[sel - 100][0]))
		return
	var nodes: Array = status.get("nodes", [])
	if sel < nodes.size() and not nodes[sel].broken: _hit(sel)


## 往一个方向挪一格（跳过敲碎的）；第 4 行往下是按钮行，按钮行往上回第 4 行。
func _step(dir: Vector2i) -> void:
	var nodes: Array = status.get("nodes", [])
	var buttons := _buttons()
	if sel < 0:
		sel = 0
		for i in nodes.size():
			if not nodes[i].broken:
				sel = i
				break
		queue_redraw()
		return
	if sel >= 100:
		var at := sel - 100
		if dir.y < 0:
			# 回到最后一行离这个按钮最近的那一列
			var bx: float = buttons[clampi(at, 0, buttons.size() - 1)][2].get_center().x if not buttons.is_empty() else 0.0
			sel = mini(3 * COLUMNS + clampi(int(floor((bx - _origin().x) / CELL.x)), 0, COLUMNS - 1), nodes.size() - 1)
		elif dir.x != 0:
			sel = 100 + clampi(at + dir.x, 0, buttons.size() - 1)
		queue_redraw()
		return
	var col := sel % COLUMNS
	var row := sel / COLUMNS
	while true:
		col += dir.x
		row += dir.y
		if col < 0 or col >= COLUMNS or row < 0: break
		if row >= 4:
			# 落到离这一列最近的按钮
			if not buttons.is_empty():
				var x := _origin().x + (col + 0.5) * CELL.x
				var best := 0
				for b in buttons.size():
					if absf(buttons[b][2].get_center().x - x) < absf(buttons[best][2].get_center().x - x): best = b
				sel = 100 + best
			break
		var i := row * COLUMNS + col
		if i < nodes.size() and not nodes[i].broken:
			sel = i
			break
	queue_redraw()

## 矿点脚底在画面上的位置、它的图（没有专门的图返回 null）。
func _node_base(i: int) -> Vector2:
	return _origin()+Vector2(i%COLUMNS,i/COLUMNS)*CELL+Vector2(CELL.x/2.0,CELL.y-4)

func _node_texture(node: Dictionary) -> Texture2D:
	var node_kind := str(node.get("kind",""))
	return _mine_tex("node_" + (node_kind if node_kind.begins_with("ore") else str(NODE_ART.get(str(node.get("name","")),""))))

func _hit(node: int) -> void:
	var before: Dictionary = status.get("nodes",[])[node] if node < status.get("nodes",[]).size() else {}
	var done = farm._command(_act("mine_hit"),{"node":node})
	if str(done.get("error",""))=="pickaxe_too_weak":  # 镐子等级不够：弹回、闷响、矿点轻晃，不出碎屑（2026-11-16 照星露谷）
		farm.mine_bounce_feel()
		if not UiMotion.reduced: _shake[node] = 0.12
	if done.get("ok",false):
		var mine = done.get("result",{}).get("mine",{})
		farm.mine_hit_feel(mine.get("broken",false))  # 顿帧、石头材料层声音、震屏、手柄震动（2026-11-15 打击感）
		var tex := _node_texture(before)
		var base := _node_base(node)
		if mine.get("broken",false):
			if tex != null: ImpactFx.shatter(self,tex,base,tex.get_size())
			else: ImpactFx.chips(self,base+Vector2(0,-10),"stone",10)
		else:
			if not UiMotion.reduced: _shake[node] = 0.22
			ImpactFx.chips(self,base+Vector2(0,-(tex.get_height()*0.45 if tex != null else 10.0)),"stone",6)
		var items = done.get("result",{}).get("items",[])
		if mine.get("broken",false):
			var parts = []
			for item in items: parts.append("%s ×%d" % [farm._item_name(str(item.id)),int(item.quantity)])
			note = (Loc.t("ui.mine.broke_drops", {"kind": _node_name(mine.kind), "drops": "、".join(parts)}) if not parts.is_empty() else Loc.t("ui.mine.broke_empty", {"kind": _node_name(mine.kind)})) + (Loc.t("ui.mine.ladder_found") if mine.get("ladder",false) and not _bottom() else "")
		else: note = Loc.t("ui.mine.strikes_left", {"kind": _node_name(mine.kind), "hits": int(mine.get("strikes",[mine.hits,mine.durability])[0]), "total": int(mine.get("strikes",[mine.hits,mine.durability])[1])})  # 2026-11-16 五级：按镐子等级写下数
	elif str(done.get("error",""))=="inventory_full": note = Loc.t("ui.mine.bag_full")
	else: note = farm._error_text(done.get("error","failed"))
	# 体力敲不动下一下（只剩 1 点、一下要 2 点）也算耗尽，同样送回地面（2026-11-11 野外检查）。
	if int(farm.state.get("stamina",1))<=0 or str(done.get("error",""))=="insufficient_stamina":
		farm._command(_act("mine_leave"),{})
		farm.tell(Loc.t("ui.mine.exhausted"))
	refresh()

func _bottom() -> bool:
	return int(status.get("floor",0))>=int(status.get("floors",0)) and int(status.get("floors",0))>0

func _act(action: String) -> String:
	return "old_"+action if cave=="old" else action

func _node_name(kind: String) -> String:
	for node in status.get("nodes",[]):
		if node.kind==kind: return str(node.name)
	return kind

func _press(action: String) -> void:
	match action:
		"leave":
			farm._command(_act("mine_leave"),{})
			queue_free()
		"bag":
			visible = false
			farm.show_inventory()
		"descend":
			var done = farm._command(_act("mine_descend"),{})
			note = Loc.t("ui.mine.floor_arrived", {"floor": int(done.get("result",{}).get("mine_floor",0))}) if done.get("ok",false) else farm._error_text(done.get("error","failed"))
			refresh()
		"trial":
			var trial = str(status.get("trial",""))
			var bugs = farm.state.get("insects",[])
			if bugs.is_empty():
				note = Loc.t("ui.mine.need_bug")
				queue_redraw()
				return
			queue_free()
			# 试炼斗虫台（用户 2026-11-09 确认）：不设 NPC，台上刻条件，按对战流程一次派一只。
			farm.start_match("trial",trial)

func _draw() -> void:
	var vp = get_viewport_rect().size
	var bg := _mine_tex("bg_" + cave)
	if bg != null:
		var k: float = maxf(vp.x / bg.get_width(), vp.y / bg.get_height())  # 铺满窗口，多出来的居中裁掉
		var size := Vector2(bg.get_width(), bg.get_height()) * k
		draw_texture_rect(bg, Rect2((vp - size) / 2.0, size), false)
	else: draw_rect(Rect2(Vector2.ZERO,vp),Color("1d1a17"))
	var font = get_theme_default_font()
	var title = str(status.get("title", Loc.t("ui.mine.default_title")))+(" · "+str(status.segment) if status.has("segment") else "")
	# 矿里时间照常走（2026-11-11），地图上的时间栏被面板盖住，这里写上；过了半夜变红，撑到 2 点会累倒。
	var minute = int(farm.state.get("minute",360))
	draw_string(font,Vector2(0,24),Loc.t("ui.mine.status_bar", {"title": title, "floor": int(status.get("floor",0)), "hour": "%02d" % (minute/60), "min": "%02d" % (minute%60), "stamina": int(farm.state.get("stamina",0))}),HORIZONTAL_ALIGNMENT_CENTER,vp.x,13,Color("ff9a8a") if minute>=1440 else Color.WHITE)
	draw_string(font,Vector2(0,42),note if not note.is_empty() else _hint(),HORIZONTAL_ALIGNMENT_CENTER,vp.x,10,Color("e8d8a8"))
	if not farm._art_loaded: return
	for node in status.get("nodes",[]):
		var cell = _origin()+Vector2(int(node.index)%COLUMNS,int(node.index)/COLUMNS)*CELL
		var base = cell+Vector2(CELL.x/2.0,CELL.y-4)
		if _shake.has(int(node.index)): base.x += sin(float(_shake[int(node.index)])*90.0)*1.5*float(_shake[int(node.index)])/0.22
		if node.broken:
			if int(node.index)==int(status.get("ladder_index",-1)):
				if not _draw_node(_mine_tex("node_ladder"),base):
					ContentSprite.draw_variant(self,base,farm.art.visual("scenery:mine_ladder",{"usage":"map"}),0.0,2.5)
			continue
		# 九曲旧矿的矿脉（ore1～6：铜、铁、银、金、钨、钛）按种类取图，别的按名字
		var node_kind := str(node.get("kind",""))
		if _draw_node(_mine_tex("node_" + (node_kind if node_kind.begins_with("ore") else str(NODE_ART.get(str(node.get("name","")),"")))),base): continue
		ContentSprite.draw_variant(self,base,farm.art.visual("scenery:"+str(node.get("art","mine_"+str(node.kind))),{"usage":"map"}),0.0,2.5)
	# 按钮用和别的界面一样的手账纸按钮（2026-11-15 界面检查 UI-27：原来深色方块白字）；皮肤没读到照旧画方块
	var skin: StyleBox = UiSkin.hi("ur_button")
	for button in _buttons():
		if skin != null:
			skin.draw(get_canvas_item(), button[2])
			draw_string(font,button[2].position+Vector2(0,13),str(button[1]),HORIZONTAL_ALIGNMENT_CENTER,button[2].size.x,10,Color("3b2a1a"))
		else:
			draw_rect(button[2],Color("4a3f33"))
			draw_rect(button[2],Color("e8d8a8"),false,1.0)
			draw_string(font,button[2].position+Vector2(0,13),str(button[1]),HORIZONTAL_ALIGNMENT_CENTER,button[2].size.x,10,Color.WHITE)
	# 手柄、键盘挑中的矿点或按钮画金框
	if sel >= 100 and sel - 100 < _buttons().size():
		draw_rect(_buttons()[sel - 100][2].grow(2.0), Color("ffd27a"), false, 2.0)
	elif sel >= 0:
		draw_rect(Rect2(_origin() + Vector2(sel % COLUMNS, sel / COLUMNS) * CELL, CELL).grow(-2.0), Color("ffd27a"), false, 2.0)


## 提示随设备：手柄、键盘写“挑矿点、敲”的键，鼠标写点击。
func _hint() -> String:
	if farm == null or not "binds" in farm: return Loc.t("ui.mine.hint_default")
	var b = farm.binds
	if b.last_device == "pad":
		return Loc.t("ui.mine.hint_pad", {"move": b.prompt("move_up"), "hit": b.key_only("use_tool"), "leave": b.key_only("menu")})
	return Loc.t("ui.mine.hint_kb", {"move": b.prompt("move_up"), "hit": b.key_only("use_tool"), "leave": b.key_only("menu")})

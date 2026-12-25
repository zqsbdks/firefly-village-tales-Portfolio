extends SceneTree
const StartKit = preload("res://tests/support/start_kit.gd")  # 2026-11-12 起开局不给网、竿、鱼饵、种子，照老开局写的测试补回来
const Map = preload("res://runtime/clear_farm_map.gd")
const World = preload("res://runtime/clear_world.gd")
const Loc = preload("res://runtime/localization.gd")
const CursorHint = preload("res://ui/clear_farm/cursor_hint.gd")
var failures = 0
var checks = 0
var farm
var test_root = "user://clear_farm_ui_test_%d_%s/" % [OS.get_process_id(),Crypto.new().generate_random_bytes(6).hex_encode()]
var capture = "--capture" in OS.get_cmdline_user_args()

const StorageView = preload("res://ui/clear_farm/storage_view.gd")

## Test fixture: items the pre-backpack starting kit carried (档案 §1 now starts with 12 slots).
func kit(items: Dictionary) -> void:
	var doc=JSON.parse_string(farm.session.ledger.to_json())
	for id in items: doc.state.slots.append({"id":id,"quantity":int(items[id]),"quality":0})
	var known=farm.session._acquisition().observe(doc.state.domains.game.acquisition_history,items.keys(),[])
	check(known.ok,"starting kit known")
	doc.state.domains.game.acquisition_history=known.candidate
	var ledger=farm.session._ledger();check(ledger.load_json(JSON.stringify(doc)).ok,"starting kit fixture");farm.session.ledger=ledger
	farm._sync_view()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): push_error("Clear farm UI test timed out"); quit(1))
	seed(20261109)
	# 2026-11-03 地图上已去掉可破坏、可拾取的点；这里临时放回删除前的点位，继续检验这些系统的规则。
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	call_deferred("run")

func key(code: int, pressed: bool = true) -> InputEventKey:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	return event

func _villager(id: String) -> Dictionary:
	for c in farm.session.live_characters():
		if str(c.id)==id: return c
	return {}

## 用键盘 X 的朝向模式筛选，不能继承此前鼠标点选的位置。
func e_clear(pos: Vector2, keep: String = "") -> bool:
	var old = farm.player.position
	var old_mouse = farm.mouse_target
	farm.player.position = pos
	farm.mouse_target = false
	var hits = [farm._nearby_capture(), farm._nearby_puddle(), farm._nearby_bush(), farm._nearby_leaves(), farm._nearby_npc()]
	if keep != "stone": hits.append(farm._nearby_stone())
	farm.player.position = old
	farm.mouse_target = old_mouse
	return hits.all(func(h): return h == null or ((h is String or h is Dictionary or h is Array) and h.is_empty()))

func reset_world_input() -> void:
	farm._close_modal()
	if is_instance_valid(farm.investigate_view): farm.investigate_view._close()
	farm.focused = true
	farm.mouse_target = false
	farm.held_keys.clear()
	farm.stick_keys.clear()
	# 消耗关闭弹窗后的恢复保护，不推进世界时间。
	farm._process(0.0)

func context_diagnostic() -> String:
	return "存档=%s；日=%s；天气=%s；朝向=%s；鼠标模式=%s" % [farm.session._save_id, str(farm.state.day), str(farm.state.weather), str(farm.player.facing), str(farm.mouse_target)]

func goto(area: String, pos: Vector2) -> void:
	# Test placement only; players switch areas through edge exits.
	farm.session._area = area
	farm.session.set_player_position(pos)
	farm._apply_area()
	farm.player.position = pos

func place(tile: Vector2i) -> void:
	if farm.area!="farm": goto("farm",Map.tile_center(tile))
	farm.player.position = Map.tile_center(tile)
	farm.session.set_player_position(farm.player.position)
	farm.mouse_target = false

func click(button: Button) -> void:
	var position = root.get_final_transform()*button.get_global_rect().get_center()
	await mouse_click(position)

func mouse_click(position: Vector2) -> void:
	_restore_capture_focus()
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await process_frame
	_restore_capture_focus()

func _restore_capture_focus() -> void:
	# Offscreen captures have no OS focus. Synthetic input tests explicitly
	# assume focus; the dedicated focus-loss assertions below still test pausing.
	if capture and not farm.focused:
		print("TEST FIXTURE: restore focus for offscreen input")
		farm.focused = true

func shot(name: String) -> void:
	if not capture: return
	farm._update_camera()
	farm.queue_redraw()
	farm.hud.queue_redraw()
	for index in 3: await process_frame
	await RenderingServer.frame_post_draw
	var path = test_root+name+".png"
	root.get_texture().get_image().save_png(path)
	print("CAPTURE "+ProjectSettings.globalize_path(path))
	_restore_capture_focus()

## 2026-11-09 料理换成新物品：番茄炒蛋下架，改用可乐饼（土豆 2、面粉 1、鸡蛋 1，平底锅，厨房 1 级）。
func croquette() -> String: return preload("res://runtime/game_config.gd").item_id_by_name("可乐饼")
func flour() -> String: return preload("res://runtime/game_config.gd").item_id_by_name("面粉")
func cooking_button(prefix: String) -> Button:
	for child in farm.modal_body.get_children():
		if child is Button and child.text.begins_with(prefix): return child
		# 一行“文字 + 按钮”；带图标的行（2026-11-11 界面重设计）第一个不是文字，跳过
		if child is HBoxContainer and child.get_child_count()>1 and child.get_child(0) is Label and child.get_child(0).text.begins_with(prefix): return child.get_child(1)
	# 附加服务的说明是整张图卡的悬停，动作按钮在卡里。
	for card in farm.modal_body.find_children("*","PanelContainer",true,false):
		if not card.tooltip_text.begins_with(prefix): continue
		for icon_button in card.find_children("*","Button",true,false):
			if icon_button.icon != null: return icon_button
	return null

## 窗口里逐层找第一个字以 prefix 开头的按钮（2026-11-16 界面图形化后，按钮不都在窗口第一层）。
func deep_button(prefix: String) -> Button:
	for b in farm.modal_body.find_children("*","Button",true,false):
		if str(b.text).begins_with(prefix): return b
	return null

## 畜栏（2026-11-16 界面图形化）：名字以 prefix 开头的那只动物的卡。
func pen_card(prefix: String) -> Control:
	for card in farm.modal_body.find_children("animal_*","PanelContainer",true,false):
		var n = card.find_child("animal_name",true,false)
		if n!=null and str(n.text).begins_with(prefix): return card
	return null

## 料理窗口（2026-11-16 界面图形化）：点这道菜的卡片，返回右边详情里的“做”按钮。
func dish_cook(id: String) -> Button:
	var card=farm.modal_body.find_child("dish_"+id,true,false)
	if card!=null: card.pressed.emit()
	return farm.modal_body.find_child("cook_button",true,false)

## 商店货架（2026-11-12 界面重设计）：点货架上名字开头是 prefix 的那一格，返回右边物品卡的“买”按钮；货架上没有就返回 null。
func shelf_buy(prefix: String) -> Button:
	var grid=farm.modal.find_child("shop_grid",true,false)
	if grid==null:return null
	for cell in grid.get_children():
		if str(cell.tooltip_text).begins_with(prefix):
			cell.pressed.emit()
			return farm.modal.find_child("shop_buy",true,false)
	return null

func test_fish_book_ui() -> void:
	check(farm.start_new_game().ok,"fresh fish book UI scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	goto(Map.SITES.laozhou_fishing.area,Vector2(Map.SITES.laozhou_fishing.position[0],Map.SITES.laozhou_fishing.position[1])+Vector2(0,14))
	farm._sync_view()
	# A windy day can drop a branch beside the stall; E picks that up first.
	for attempt in 3:
		farm.context_action(); farm.finish_rows()
		if farm.modal_kind=="shop": break
	check(farm.modal_kind=="shop","old Zhou opens fish stall")
	farm.finish_rows()  # 2026-11-15 起行多的窗口第一次打开分几帧（先挂窗口框，下一帧算各行，之后几帧挂行）
	for prefix in ["3 种","6 种","9 种"]:
		var button=cooking_button(prefix)
		check(button!=null and button.disabled,"unearned fish reward disabled: "+prefix)
	var count_text = "0/%d" % int(farm.session.fish_book_status().total)
	var counts = farm.modal_body.find_children("*","Label",true,false)
	var tips = farm.modal_body.find_children("*","PanelContainer",true,false)
	check(counts.any(func(n): return n.text==count_text) and not tips.any(func(n): return n.tooltip_text.contains("地下四种")),"book counts the fish actually in the game (2026-11-09)")
	await shot("fish_book")
	farm._close_modal()

func test_pickaxe_restore_ui() -> void:
	check(farm.start_new_game().ok,"fresh pickaxe restore scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	var tile=Vector2i(60,20)
	place(tile);farm.tool=2
	check(farm.act(tile).ok,"prepare empty tilled soil")
	var before=farm.session.ledger.to_json()
	farm.tool=0
	check(not farm.act(tile).ok and farm.session.ledger.to_json()==before,"axe does not restore soil")
	farm.tool=1
	var stamina=int(farm.state.stamina)
	check(farm.act(tile).ok and not farm.plots.has(Map.plot_id(tile)) and farm.state.stamina==stamina-2,"pickaxe restores empty soil and pays two stamina")
	await shot("pickaxe_restored")
	farm.tool=2;check(farm.act(tile).ok,"prepare crop protection test")
	farm.tool=4;farm.selected_crop="turnip"
	check(farm.act(tile).ok,"sow crop before pickaxe")
	before=farm.session.ledger.to_json();farm.tool=1
	check(not farm.act(tile).ok and farm.session.ledger.to_json()==before,"pickaxe cannot destroy living crop or spend stamina")
	await shot("pickaxe_crop_protected")
	place(tile+Vector2i(8,0));before=farm.session.ledger.to_json()
	check(not farm.act(tile).ok and farm.session.ledger.to_json()==before,"pickaxe restore rejects distant soil")

## 家门口的水井能打水（2026-11-11 主管定）：井旁按互动键直接打满，拿水壶对着井用也行。
func test_well_ui() -> void:
	check(farm.start_new_game().ok,"fresh well UI")
	StartKit.give_old(farm.session); farm._sync_view(true)
	var well:Vector2=Map.farm_point("水井")
	check(well.x>0.0,"the farm map has a well")
	goto("farm",well+Vector2(0,20));farm._sync_view()
	var doc=JSON.parse_string(farm.session.ledger.to_json())
	for slot in doc.state.slots:
		if slot.get("id","")=="water": slot.quantity=1
	var ledger=farm.session._ledger();check(ledger.load_json(JSON.stringify(doc)).ok,"nearly empty can fixture");farm.session.ledger=ledger;farm._sync_view()
	check(farm._world_hint().contains("打水"),"standing by the well offers water")
	farm.context_action(); farm.finish_rows()
	check(farm._quantity("water")==int(farm.state.get("water_capacity",20)),"interact by the well fills the can")
	farm.message_time=0

func test_pet_ui() -> void:
	check(farm.start_new_game().ok,"fresh pet UI")
	StartKit.give_old(farm.session); farm._sync_view(true)
	# 2026-11-11 去掉家门口菜单：宠物窝旁按互动键照顾宠物
	goto("farm",Map.farm_point("宠物窝"));farm._sync_view();farm.context_action()
	check(farm.modal_kind=="pet" and farm.modal_body.get_child(0).text.contains("第 2 天"),"the pet bed explains adoption without creating a pet")
	var ranch=Vector2(Map.SITES.suhe_ranch.position[0],Map.SITES.suhe_ranch.position[1])+Vector2(0,14)
	goto(Map.SITES.suhe_ranch.area,ranch);farm._sync_view();farm.show_shop("suhe_ranch");farm.finish_rows()
	check(cooking_button("领进门").disabled,"day one adoption button disabled")
	farm._close_modal();goto("farm",Map.SPAWN)
	check(farm._command("sleep").ok,"advance adoption date")
	farm._close_modal();check(farm.session.advance_time(180.0,false).ok,"ranch opens")
	goto(Map.SITES.suhe_ranch.area,ranch);farm._sync_view();farm.show_shop("suhe_ranch");farm.finish_rows()
	var button=cooking_button("领进门")
	check(button!=null and not button.disabled,"day two cat offered")
	await shot("pet_adoption")
	button.pressed.emit()
	# 2026-11-15 起这些店里的动作也分帧：先走几帧再看。
	for i in 60: farm._process(0.0)
	check(farm.state.livestock.pet.name=="小花" and cooking_button("领进门")==null,"UI adopts once and removes adoption buttons")
	for item in ["pet_food","pet_toy"]:
		var offer=""
		for merchant in farm.state.merchants:
			if merchant.id=="suhe_ranch":
				for row in merchant.offers:
					if row.item_id==item:offer=row.offer_id
		check(offer!="" and farm._command("buy",{"offer_id":offer,"quantity":1}).ok,"real purchase of "+item)
	farm._close_modal();goto("farm",Map.farm_point("宠物窝"));farm._sync_view();farm.context_action()
	check(farm.modal_kind=="pet","the pet bed opens pet care")
	# 2026-11-16 界面图形化：照料、训练是成排的图标按钮（不在窗口第一层），逐层找
	for prefix in ["摸摸","喂宠物粮","喂水","用皮球"]:
		button=deep_button(prefix)
		check(button!=null and not button.disabled,"care offered: "+prefix)
		button.pressed.emit()
		check(deep_button(prefix).disabled,"completed care disabled: "+prefix)
	check(farm.state.livestock.pet.affection==50 and farm.state.livestock.pet.training==10,"UI reflects authoritative care totals")
	await shot("pet_daily_care")
	deep_button("改名字").pressed.emit()
	await process_frame
	var input := farm.modal_body.find_child("PetRenameInput", true, false) as LineEdit
	check(input != null and input.has_focus(),"rename field receives keyboard focus")
	if input == null: return
	input.select_all()
	var typed=InputEventKey.new();typed.keycode=KEY_A;typed.unicode=97;typed.pressed=true
	root.push_input(typed);await process_frame
	check(input.text=="a" and farm.modal_kind=="pet_rename","typing stays in rename field")
	input.text="小团子"
	var save_name := farm.modal_body.find_child("PetRenameSave", true, false) as Button
	check(save_name != null and save_name.icon != null, "pet rename has a save icon")
	if save_name == null: return
	save_name.pressed.emit()
	check(farm.state.livestock.pet.name=="小团子" and farm.modal_kind=="pet","rename saves through session and returns to care")
	await shot("pet_renamed")
	farm._close_modal()

## 睡前结算（用户 2026-11-02 取消绘日记，参考星露谷）。
func test_day_settlement_ui() -> void:
	check(farm.start_new_game().ok,"fresh settlement scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	goto("farm",Map.SPAWN)
	check(farm._command("sleep").ok,"a quiet first day settles")
	var shown=""
	for label in farm.modal.find_children("*","Label",true,false): shown+=label.text
	check(farm.modal_kind=="day_report" and shown.contains("春 1 日结算") and shown.contains(preload("res://runtime/localization.gd").t("ui.report.none_shipped")) and shown.contains("当天合计") and shown.contains("+0 G") and farm.modal.find_child("receipt_total",true,false)!=null,"a quiet day still gets a settlement")
	farm._close_modal()
	kit({"turnip":3,"fish":2})
	var bin=Map.SITES.shipping_bin
	goto("farm",Vector2(bin.position[0],bin.position[1])+Vector2(0,14))
	check(farm._command("ship",{"item_id":"turnip","quantity":3}).ok and farm._command("ship",{"item_id":"fish","quantity":2}).ok,"ship crops and fish")
	goto("farm",Map.SPAWN)
	check(farm._command("sleep").ok,"the second day settles")
	shown=""
	for label in farm.modal.find_children("*","Label",true,false): shown+=label.text
	check(shown.contains("春 2 日结算") and shown.contains("种田") and shown.contains("钓鱼") and shown.contains("出货收入+") and farm.modal.find_child("receipt_stamp",true,false)!=null,"shipments listed by kind")  # 收据上左边是字、右边是金额，两个标签连起来没有空格
	await shot("day_settlement")
	farm._close_modal()
	farm.show_pause_menu()
	check(cooking_button("日记")==null,"the diary is gone from the pause menu")
	farm._close_modal()

func test_barn_upgrade_ui() -> void:
	check(farm.start_new_game().ok,"fresh barn upgrade UI")
	# 2026-11-12 开局牧棚是旧的：先在木工坊修好（2000 G、木材 100、石头 50，暂定），才能扩建、买动物。
	StartKit.give_old(farm.session); farm._sync_view(true)
	var doc=JSON.parse_string(farm.session.ledger.to_json());doc.state.money=6000
	doc.state.slots.append_array([{"id":"wood","quantity":99,"quality":0},{"id":"wood","quantity":99,"quality":0},{"id":"wood","quantity":2,"quality":0},{"id":"stone","quantity":99,"quality":0},{"id":"stone","quantity":31,"quality":0}])
	var ledger=farm.session._ledger();check(ledger.load_json(JSON.stringify(doc)).ok,"expansion material fixture");farm.session.ledger=ledger
	goto(Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]));farm._sync_view();farm.show_shop("azhu_workshop");farm.finish_rows()
	check(cooking_button("牧棚 8")==null,"an old barn cannot be expanded")
	var fix=cooking_button("在农场东北角建起牧棚")
	check(fix!=null and fix.disabled,"closed workshop disables the barn repair")
	farm._close_modal();check(farm.session.advance_time(120.0,false).ok,"workshop opens at eight")
	farm._sync_view();farm.show_shop("azhu_workshop");farm.finish_rows();fix=cooking_button("在农场东北角建起牧棚")
	check(fix!=null and not fix.disabled,"affordable barn repair is offered")
	fix.pressed.emit()
	# 2026-11-15 起这些店里的动作、手收作物也分帧（点的那一帧只提交命令，界面数据、提示、重开窗口在后面几帧）：先走几帧再看。
	for i in 60: farm._process(0.0)
	check(farm.state.money==4000 and not bool(farm.state.get("barn_old",true)) and cooking_button("在农场东北角建起牧棚")==null,"UI repairs the old barn for 2000 G")
	var button=cooking_button("牧棚 8")
	check(button!=null and not button.disabled,"affordable expansion is offered")
	await shot("barn_offer")
	button.pressed.emit()
	# 2026-11-15 起这些店里的动作也分帧：先走几帧再看。
	for i in 60: farm._process(0.0)
	check(farm.state.livestock.capacity==12 and farm.state.money==0,"UI command pays exact fee and expands")
	check(cooking_button("牧棚 8")==null,"completed expansion removes purchase button")
	await shot("barn_expanded")
	farm._close_modal()
	var rect=Map.pen_rect();goto("farm",Vector2(rect.get_center().x,rect.end.y+8));farm.show_pen()
	check(farm.state.livestock.capacity==12 and farm.modal_kind=="pen","pen reflects expanded capacity")
	await shot("barn_capacity")
	farm._close_modal()

func test_animal_tools_ui() -> void:
	check(farm.start_new_game().ok,"fresh animal tool UI scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	kit({"hay":4})
	var doc=JSON.parse_string(farm.session.ledger.to_json());doc.state.money=5000
	doc.state.domains[farm.session.NS].erase("barn_repair") # 牧棚算修好的（2026-11-12 起新档开局是旧的）
	var ledger=farm.session._ledger();check(ledger.load_json(JSON.stringify(doc)).ok,"animal purchase money fixture");farm.session.ledger=ledger
	check(farm.session.advance_time(180.0,false).ok,"ranch opens")
	goto(Map.SITES.suhe_ranch.area,Vector2(Map.SITES.suhe_ranch.position[0],Map.SITES.suhe_ranch.position[1])+Vector2(0,14))
	check(farm._command("animal_buy",{"species":"cow"}).ok,"buy real cow")
	var rect=Map.pen_rect();var pen=Vector2(rect.get_center().x,rect.end.y+24)
	goto("farm",pen)
	check(farm._command("animal_grazing",{"enabled":false}).ok and farm._command("animal_feed",{"quantity":1}).ok,"prepare real overnight feeding")
	goto("farm",Map.SPAWN);check(farm._command("sleep").ok,"cow produces after feeding and sleep");farm._close_modal()
	goto("farm",pen);farm._sync_view();farm.show_pen()
	# 2026-11-16 界面图形化：一只动物一张卡（animal_<编号>），照料、收集是卡上的图标按钮（care、collect），缺工具写在收集按钮的悬停提示里
	var cow_row=pen_card("牛")
	check(cow_row!=null and cow_row.find_child("collect",true,false).disabled and cow_row.find_child("collect",true,false).tooltip_text.contains("挤奶桶"),"pen disables collection and explains missing milker")
	await shot("milker_missing")
	farm._close_modal();check(farm.session.advance_time(180.0,false).ok,"next morning ranch opens")
	goto(Map.SITES.suhe_ranch.area,Vector2(Map.SITES.suhe_ranch.position[0],Map.SITES.suhe_ranch.position[1])+Vector2(0,14));farm._sync_view();farm.show_shop("suhe_ranch");farm.finish_rows()
	farm._shop_tab("suhe_ranch","用品");farm.finish_rows()  # 2026-11-11 货单分页签：挤奶桶在“用品”页
	var buy=shelf_buy("挤奶桶")
	check(buy!=null and not buy.disabled,"milker available in ranch UI")
	if buy==null:return
	# 物品卡：名字、数量加减（按钮上的总价跟着变）、买完还剩多少钱
	var one_price=int(farm.state.money)-int(str(farm.modal.find_child("shop_note",true,false).text).to_int())
	check(str(farm.modal.find_child("shop_item_name",true,false).text)=="挤奶桶" and one_price>0 and buy.text.contains(str(one_price)),"the item card names the pick and prices one: "+buy.text)
	farm.modal.find_child("shop_more",true,false).pressed.emit()
	check(str(farm.modal.find_child("shop_count",true,false).text)=="2" and farm.modal.find_child("shop_buy",true,false).text.contains(str(one_price*2)),"the stepper doubles the total")
	farm.modal.find_child("shop_less",true,false).pressed.emit()
	buy=farm.modal.find_child("shop_buy",true,false)
	check(str(farm.modal.find_child("shop_count",true,false).text)=="1" and not buy.disabled,"back to one")
	buy.pressed.emit();farm._close_modal()
	goto("farm",pen);farm._sync_view();farm.show_pen()
	cow_row=pen_card("牛")
	check(not cow_row.find_child("collect",true,false).disabled,"owned milker enables collect button")
	cow_row.find_child("collect",true,false).pressed.emit()
	check(farm._quantity("milk")==1 and farm._quantity("milker")==1,"UI collects milk and retains tool")
	# 2026-11-11：收完、照料完畜栏窗口接着开着，挨个照顾不用反复开关。
	check(farm.modal_kind=="pen","pen stays open after collecting")
	cow_row=pen_card("牛")
	cow_row.find_child("care",true,false).pressed.emit()
	check(farm.modal_kind=="pen" and cow_row!=null,"pen stays open after caring")
	farm._close_modal()

func test_fertilizer_ui() -> void:
	check(farm.start_new_game().ok,"fresh fertilizer UI scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	var doc=JSON.parse_string(farm.session.ledger.to_json())
	# 2026-11-09 开局就会合成的肥料是草木灰（木材 3 → 5 份）。
	var ash=preload("res://runtime/game_config.gd").item_id_by_name("草木灰")
	for item in [["wood",3],["fertilizer_normal",1]]:
		doc.state.slots.append({"id":item[0],"quantity":item[1],"quality":0})
	var ledger=farm.session._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok,"explicit fertilizer materials fixture")
	farm.session.ledger=ledger;farm._sync_view()
	# 2026-11-11 去掉家门口菜单：站在家门口直接翻手账的制作页
	farm.show_menu("craft")
	farm._book_pick("craft",ash)
	var make=cooking_button("制作")
	check(make!=null and not make.disabled,"wood ash recipe visible and affordable on the notebook's craft page")
	if make==null:return
	make.pressed.emit()
	check(farm._quantity(ash)==5 and farm.message.contains("草木灰"),"UI craft reports actual product")
	farm.show_inventory();cooking_button("选择肥料").pressed.emit()
	check(farm.modal_kind=="fertilizers","backpack opens fertilizer choices")
	await shot("fertilizer_choices")
	# 2026-11-16 界面图形化：选肥料是一格一种（fertilizer_<编号>，名字在悬停提示里）
	var choice=null
	for cell in farm.modal_body.find_children("fertilizer_*","Button",true,false):
		if str(cell.tooltip_text).begins_with("草木灰"): choice=cell
	check(choice!=null,"new fertilizer can be selected alongside normal fertilizer")
	if choice==null:return
	choice.pressed.emit()
	check(farm.tool==5 and farm.selected_fertilizer=="ash","selection equips fertilizer tool")
	var cells=[Vector2i(60,20),Vector2i(61,20),Vector2i(62,20),Vector2i(60,21),Vector2i(62,21),Vector2i(60,22)]
	for tile in cells:
		goto("farm",Map.tile_center(tile)+Vector2(0,16))
		check(farm._command("till",{"plot_id":Map.plot_id(tile)}).ok,"prepare UI fertilizer target")
		if tile!=cells.back():check(farm.act(tile).ok and farm.plots[Map.plot_id(tile)].fertilizer=="ash","apply selected wood ash")
		else:
			var before=farm.session.ledger.to_json()
			check(not farm.act(tile).ok and farm.session.ledger.to_json()==before,"exhausted selected fertilizer does not fall back")
	check(farm._quantity(ash)==0 and farm._quantity("fertilizer_normal")==1,"normal fertilizer remains untouched")
	await shot("fertilizer_used_up")

## 档案 §1 快捷栏: number keys and the wheel pick a slot; what is held decides the action.
## 背包满了怎么办（2026-11-13，28 天试玩：矿石塞满背包、玩家找不到清理办法）：背包页给提示，站在出货箱旁能整格放进去；矿洞面板的背包按钮写“满了”。
func test_full_bag_ui() -> void:
	check(farm.start_new_game().ok,"fresh full bag scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	check(not farm.bag_is_full(),"a new bag is not full")
	var doc=JSON.parse_string(farm.session.ledger.to_json())
	var coal=preload("res://runtime/game_config.gd").item_id_by_name("煤")
	var cap=int(farm.state.bag.capacity)
	var kept=doc.state.slots.size()
	var ores=[]
	for id in preload("res://runtime/item_catalog.gd").items():
		var info=preload("res://runtime/item_catalog.gd").items()[id]
		if str(info.get("category",""))=="mineral" and ores.size()<cap: ores.append(str(id))
	check(ores.size()>=cap-kept+1,"enough different minerals to pack the bag")
	for i in cap-kept+1: doc.state.slots.append({"id":ores[i],"quantity":1+i,"quality":0}) # 有一格（水壶里的水）不占背包格，多放一堆
	coal=ores[0]
	var ledger=farm.session._ledger();check(ledger.load_json(JSON.stringify(doc)).ok,"a bag packed with ore");farm.session.ledger=ledger
	farm._sync_view(true)
	check(farm.bag_is_full(),"every slot taken means a full bag: cap=%d filled=%d ledger=%d" % [int(farm.state.bag.capacity),farm.state.bag.slots.size()-farm.state.bag.slots.count(null),doc.state.slots.size()])
	farm.show_inventory()
	var texts=[]
	for page in [farm.book_left,farm.modal_body]:
		for label in page.find_children("*","Label",true,false): texts.append(str(label.text))
	check(texts.any(func(t): return t.begins_with(preload("res://runtime/localization.gd").t("ui.notebook.bag.full_tip").get_slice("：", 0))),"the bag page explains how to clear a full bag")
	var ore=-1
	for i in farm.state.bag.slots.size():
		var slot=farm.state.bag.slots[i]
		if slot!=null and slot.id==(coal if coal!="" else "stone"): ore=i
	farm._pick_bag_slot(ore)
	var ship_button=null
	for b in farm.find_children("*","Button",true,false):
		if str(b.text).begins_with("整格放进出货箱"): ship_button=b
	check(ship_button==null,"away from the shipping bin there is no ship button")
	farm._close_modal()
	goto("farm",Map.tile_center(Vector2i(6,6)))
	var site=Map.SITES.shipping_bin
	goto(site.area,Vector2(site.position[0],site.position[1]))
	farm._sync_view(true);farm.show_inventory();farm._pick_bag_slot(ore)
	ship_button=null
	for b in farm.find_children("*","Button",true,false):
		if str(b.text).begins_with("整格放进出货箱"): ship_button=b
	check(farm.near_shipping_bin() and ship_button!=null,"next to the shipping bin the stack can go straight in: near=%s picked=%s ore=%d quote=%s" % [farm.near_shipping_bin(),farm.state.bag.slots[ore],ore,str(farm.session.quote_trade("ship",{"item_id":str(farm.state.bag.slots[ore].id),"quality":int(farm.state.bag.slots[ore].quality),"quantity":int(farm.state.bag.slots[ore].quantity)})).substr(0,200)])
	if ship_button!=null:
		var before=farm.state.bag.slots[ore]
		ship_button.pressed.emit()
		check(farm.state.bag.slots[ore]==null and int(farm.state.shipping.get("pending",0))>0,"the whole stack went into the shipping bin: "+str(before))
	farm._close_modal()

func test_hotbar_ui() -> void:
	check(farm.start_new_game().ok,"fresh hotbar scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	check(farm.tool==2 and farm._held().id=="hoe","a new game holds the hoe")
	farm._unhandled_input(key(KEY_1))
	check(farm._held().id=="tool_05_1","1 picks the sickle (2026-11-12 开局快捷栏：镰刀、锄头、镐子、斧头、水壶)")
	farm._unhandled_input(key(KEY_2))
	check(farm.tool==2 and farm._held().id=="hoe","2 picks the hoe")
	var slots=farm.state.bag.slots; var seed=-1
	for i in slots.size():
		if slots[i]!=null and slots[i].id=="potato_seed": seed=i
	farm._select_slot(seed)
	check(farm.tool==4 and farm.selected_crop=="potato","holding seeds sows them")
	var wheel=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN; wheel.pressed=true
	var zoom_was=farm.view_zoom  # 2026-11-16 缩放会记住（设置 view_scale），不一定是默认值；这里只查不带 Ctrl 的滚轮不动缩放
	farm._input(wheel)
	check(farm.hotbar_index==posmod(seed+1,12) and farm.view_zoom==zoom_was,"the wheel moves along the hotbar")
	farm._unhandled_input(key(KEY_EQUAL))
	check(farm.hotbar_index==11 and farm._held()==null and farm.tool==-1,"= picks the last slot, an empty hand")
	check(not farm.act(farm.target_tile()).ok,"an empty hand does nothing")
	farm._unhandled_input(key(KEY_TAB))
	check(farm.hotbar_row==1,"Tab shows the second row: a new farm has two rows (2026-11-11)")
	farm._unhandled_input(key(KEY_TAB))
	check(farm.hotbar_row==0,"Tab wraps back to the first row")
	farm.show_inventory()
	farm._pick_bag_slot(0); farm._pick_bag_slot(11)
	check(farm.state.bag.slots[11].id=="tool_05_1" and farm.state.bag.slots[0]==null and farm._held().id=="tool_05_1","swapping in the bag page moves the sickle into the held slot")
	farm._close_modal()

func test_orchard_chop_ui() -> void:
	check(farm.start_new_game().ok,"fresh orchard chop UI scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	kit({"peach_sapling":1})
	var tile=Vector2i(Map.ORCHARD_TILES.orchard_01[0],Map.ORCHARD_TILES.orchard_01[1])
	goto("farm",Map.orchard_center("orchard_01")+Vector2(0,16))
	check(farm._command("tree_plant",{"plot_id":"orchard_01","species":"peach"}).ok,"plant real tree for axe input")
	# 2026-11-15 照星露谷：刚种下的树苗斧头一下就挖起来（还回树苗），先睡几觉让它长过树苗那一段再测一下下砍
	for i in 30:
		if farm.state.trees.is_empty() or int(farm.state.trees[0].growth)>=10: break
		goto("farm",Map.SPAWN); farm._command("sleep"); farm._close_modal(); farm._sync_view(true)
	check(not farm.state.trees.is_empty() and int(farm.state.trees[0].growth)>=10,"the planted tree grew past the sapling stage")
	goto("farm",Map.orchard_center("orchard_01")+Vector2(0,16))
	farm.tool=1
	var before=farm.session.ledger.to_json()
	check(not farm.act(tile).ok and farm.session.ledger.to_json()==before,"pickaxe cannot chop fruit tree")
	farm.tool=0
	# 2026-11-17 f02340bdd 起耐久按每级敲几下的表算（果树不再是 10），面板改写“要砍几下、已砍几下”
	var full_hp := int(farm.state.trees[0].hp)
	check(farm.act(tile).ok and int(farm.state.trees[0].hp)<full_hp,"axe targets planted tree root")
	farm.show_orchard("orchard_01")
	var text=""
	for child in farm.modal_body.get_children():
		if child is Control:text+=child.tooltip_text
	check(text.contains("已砍 1 下") and text.contains("选斧头"),"orchard UI shows damage and axe instructions")
	await shot("orchard_damage")
	farm._close_modal()
	for i in 9:check(farm.act(tile).ok,"remaining axe use")
	farm.session.pick_ground_drops(); farm._sync_view()
	check(farm.state.trees.is_empty() and farm._quantity("wood")>=8,"axe input clears tree and receives wood")
	await shot("orchard_removed")

## 2026-11-15 照星露谷：拿着果树苗、野树种子对着农场空地按使用键就种在面前那一格；种在别的格的果树也画得出、按互动键打得开果树窗口；
## 刚种下的果树苗锄头一下挖起；种下的野树冒芽能走过去。
func test_plant_anywhere_ui() -> void:
	check(farm.start_new_game().ok,"fresh plant-anywhere UI scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	var acorn = preload("res://runtime/item_names.gd").id("橡子")
	kit({"peach_sapling":1,acorn:1})
	var snap = farm.session._snapshot(); var day = int(farm.state.day)
	var spot = Vector2i(-1,-1); var seed_spot = Vector2i(-1,-1)
	for y in range(18,30):
		for x in range(36,60):
			var t = Vector2i(x,y)
			if Map.ORCHARD_TILES.values().any(func(v): return Vector2i(v[0],v[1])==t) or not Map.walkable(Map.tile_center(t)+Vector2(0,16)): continue
			if spot.x<0 and farm.session._tree_plant_error(snap,day,t,"fruit")=="": spot = t
			elif spot.x>=0 and seed_spot.x<0 and (t-spot).length_squared()>16 and farm.session._tree_plant_error(snap,day,t,"wild")=="": seed_spot = t
	check(spot.x>=0 and seed_spot.x>=0,"found open farm ground for a fruit tree and a seed: %s %s" % [spot,seed_spot])
	if spot.x<0 or seed_spot.x<0: return
	place(spot+Vector2i(0,1))
	var saplings = farm._quantity("peach_sapling")
	farm._hold_item("peach_sapling"); farm._sync_held(true)
	check(farm.act(spot).get("ok",false) and farm._fruit_tree_at(spot).get("species","")=="peach","holding a sapling plants it on the tile in front, not only on the six orchard spots")
	farm._sync_view(true)
	check(farm.orchard_nodes.has(Map.plot_id(spot)),"a fruit tree planted off the orchard spots gets its own marker")
	farm.context_action(); farm.finish_rows()
	check(farm.modal_kind=="orchard","E next to that tree opens the orchard window")
	farm._close_modal()
	farm.tool=2
	check(farm.act(spot).get("ok",false) and farm._fruit_tree_at(spot).is_empty(),"a hoe digs the fresh sapling back up")
	farm.session.pick_ground_drops(); farm._sync_view(true)
	check(farm._quantity("peach_sapling")==saplings and not farm.orchard_nodes.has(Map.plot_id(spot)),"the sapling is back in the bag and the extra marker is gone")
	place(seed_spot+Vector2i(0,1))
	farm._hold_item(acorn); farm._sync_held(true)
	check(farm.act(seed_spot).get("ok",false),"holding an acorn plants it on open farm ground")
	farm._sync_view(true)
	var key = "farm|"+Map.plot_id(seed_spot)
	check(str(farm.state.wild.get(key,{}).get("stage",""))=="sprout" and farm.farm_wild_nodes.has(key),"the planted acorn shows as a sprout on the farm")
	check(farm._walkable(Map.tile_center(seed_spot)),"a sprout can be walked over (same as in the wild)")
	await shot("plant_anywhere")

func test_investigate_ui() -> void:
	check(farm.start_new_game().ok,"fresh close-up search scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	reset_world_input()
	var stone=""
	# 2026-11-05 只剩农场一张户外图，每天只有三块石块：当天都没虫就睡一觉再找。
	for attempt in 10:
		for point in farm.state.get("stones",[]):
			if stone!="" or farm.session._found_species("stone",str(point.area),int(farm.state.day),str(point.id),farm.session._domains_for_tick())=="": continue
			# 2026-11-08：石块旁边不能有当天随机刷的捕虫点、水洼和人，不然按 E 先碰到它们（偶发失败）
			goto(Map.stone_area(point.id),Map.stone_spot(point.id)+Vector2(6,0)); farm._sync_view()
			farm.mouse_target=false
			farm.player.facing=Vector2.LEFT
			if farm._nearby_stone()==str(point.id) and e_clear(farm.player.position,"stone"): stone=point.id
		if stone!="": break
		goto("farm",Map.SPAWN); check(farm._command("sleep").ok,"sleep to look again"); farm._sync_view()
	check(stone!="","找到适合当天天气且不被其他互动抢占的石块；"+context_diagnostic())
	if stone=="": return
	goto(Map.stone_area(stone),Map.stone_spot(stone)+Vector2(6,0))
	farm._sync_view()
	# 完整回归同时开很多窗口，测试窗口可能丢焦点（丢了焦点按 E 算暂停）
	farm.focused=true
	# 键盘互动（X）：前面测过鼠标点地图（点击会记下鼠标位置、让人转向），这里清掉，面向石块（人站在石块右边）
	farm.mouse_target=false
	farm.player.facing=Vector2.LEFT
	var target_ok = farm._nearby_stone()==stone and e_clear(farm.player.position,"stone")
	check(target_ok,"正式键盘互动仍指向石块 %s；%s" % [stone,context_diagnostic()])
	if not target_ok:
		reset_world_input()
		return
	print("石块场景：目标=",stone,"；",context_diagnostic())
	farm.context_action(); farm.finish_rows()
	var view=farm.investigate_view
	check(is_instance_valid(view) and view.kind=="stone","X (interact) opens the stone close-up")
	if not is_instance_valid(view):
		reset_world_input()  # 失败也收回误开的弹窗，避免后项级联失败
		return
	var before=farm.session._snapshot().insects.bugs.size()
	for step in 60: view._drag(view._center()+view.stone_offset,Vector2(6,0))
	check(view.state=="revealed","dragging the stone aside reveals the insect: %s %s %s" % [view.state,view.note,farm.message if "message" in farm else ""])
	view._catch()
	check(farm.session._snapshot().insects.bugs.size()==before+1,"clicking the insect catches it")
	view._close()
	await process_frame

func test_forage_ui() -> void:
	check(farm.start_new_game().ok,"fresh forage UI scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	var spot=Map.forage_spot("forage_forest_1")
	goto(Map.forage_area("forage_forest_1"),spot+Vector2(8,0))
	farm._sync_view()
	var marker=farm.forage_nodes.get("forage_forest_1")
	check(marker!=null and marker.get_parent()==farm.area_roots[Map.forage_area("forage_forest_1")],"forage marker lives on its map")
	check(farm._nearby_forage()=="forage_forest_1","E key finds the forage spot")
	var visual=farm.art.visual(str(farm._forage_point("forage_forest_1").content_id),{"usage":"map"})
	# 2026-11-09 野生物产换成新物品：地图上用新图（item: 编号的 map 图），这个点这季长什么照配置。
	check(not visual.get("variant",{}).is_empty() and visual.variant.id in ["map","map_placeholder"],"map picture comes from the registered art")
	var picked=str(farm._forage_point("forage_forest_1").item)
	farm.context_action(); farm.finish_rows()
	check(farm._quantity(picked)==1 and farm._nearby_forage()=="","E picks the seasonal forage and empties the spot (weather %s, modal %s)" % [farm.state.weather,farm.modal_kind])
	check(not farm._art_visual(farm._art_id("item","wild_onion"),{"usage":"icon"}).is_empty(),"backpack icon uses the registered placeholder version")

func test_naturalist_ui() -> void:
	# 2026-11-09 采集点每季长什么按配置，不一定是野蒜：这里放一个野蒜进背包再捐。
	var onion_doc=JSON.parse_string(farm.session.ledger.to_json()); onion_doc.state.slots.append({"id":"wild_onion","quantity":1,"quality":0})
	var onion_ledger=farm.session._ledger(); check(onion_ledger.load_json(JSON.stringify(onion_doc)).ok,"wild onion fixture"); farm.session.ledger=onion_ledger
	# 2026-11-11 去掉家门口菜单：博物笔记在屋里书架上（档案 §17），站在书架下面一格按互动键
	goto("farm",Map.SPAWN);farm._sync_view();farm.context_action()
	check(farm.area=="home","the door goes straight inside")
	var shelf=""
	for key in farm.state.get("decor",{}).get("home",{}):
		if str(farm.state.decor.home[key]).begins_with("decor_shelf"): shelf=key
	var shelf_size=preload("res://runtime/game_config.gd").decor_size(farm.state.decor.home.get(shelf,""))
	goto("home",Vector2(int(shelf.get_slice(",",0))*16+8,(int(shelf.get_slice(",",1))+shelf_size.y)*16+6));farm._sync_view()
	check(shelf!="" and farm._home_spot()=="shelf" and farm._world_hint().contains("博物笔记"),"standing by the bookshelf offers the naturalist notes")
	farm.context_action(); farm.finish_rows()
	check(farm.modal_kind=="naturalist","the bookshelf opens the naturalist notes")
	# 2026-11-16 界面图形化：一章一张卡，标本是格子（specimen_<编号>，名字在悬停里），奖励是小图（原话在悬停里）
	var text="";var donate:Button=null
	for n in farm.modal_body.find_children("*","Control",true,false):
		if n is Label: text+=n.text
		text+=str(n.tooltip_text)
		if n is Button and str(n.name).begins_with("specimen_") and str(n.tooltip_text).begins_with("野蒜"): donate=n
	check(farm.modal_kind=="naturalist" and text.contains("山野之章") and text.contains("洒水器×4"),"notes list chapters and rewards")
	# 2026-11-13 博物馆开馆后，家里书架上的博物笔记只能翻看，去博物馆服务台交。
	check(donate!=null and donate.disabled,"at home the notes are read-only once the museum is open")
	goto("museum_1f",farm.session.TileMaps.facts("museum_1f").points["服务台前"]);farm._sync_view()
	farm.show_naturalist()
	donate=null
	for n in farm.modal_body.find_children("specimen_*","Button",true,false):
		if str(n.tooltip_text).begins_with("野蒜"): donate=n
	check(donate!=null and not donate.disabled,"at the museum desk the wild onion can be donated")
	donate.pressed.emit()
	check(farm.session.naturalist_status().chapters[4].items[0].donated and farm._quantity("wild_onion")==0,"donate button hands in the specimen")
	farm._close_modal()

func test_lightning_ui() -> void:
	reset_world_input()
	await process_frame
	# 2026-11-05 森林删了，用农场的树（测试放回的旧农场树），站在树的南边。
	var cleared=farm.session._cleared(farm.session._snapshot()); var key=""; var tree_tile=Vector2i(-1,-1)
	for tile in Map.objects():
		if Map.TREE_KINDS.has(Map.objects()[tile].kind) and not cleared.has(Map.plot_id(tile)) and World.walkable("farm",Map.tile_center(tile)+Vector2(0,20),cleared):
			key="farm|"+Map.plot_id(tile); tree_tile=tile; break
	check(key!="","found a farm tree to strike")
	if key=="": return
	var doc=JSON.parse_string(farm.session.ledger.to_json())
	doc.state.domains.game.lightning={"day":int(farm.state.day),"minute":360,"burnt":{key:int(farm.state.day)},"damage":{},"removed":{}}
	var candidate=farm.session._ledger(); check(candidate.load_json(JSON.stringify(doc)).ok,"burnt tree fixture")
	farm.session.ledger=candidate
	goto("farm",farm.session.tree_place(key).position+Vector2(0,20));farm._sync_view()
	check(farm.burnt_nodes.has(key),"burnt farm tree shows burnt wood")
	farm.tool=0
	farm.focused=true
	check(not farm.is_paused(),"焦木场景开始时未暂停；"+context_diagnostic())
	if farm.is_paused(): return
	for i in 4:
		var chopped: Dictionary = farm.act(tree_tile)
		check(chopped.get("ok",false),"第 %d 次砍焦木：%s；%s" % [i+1,str(chopped),context_diagnostic()])
		if not chopped.get("ok",false): return
	farm.session.pick_ground_drops()
	farm._sync_view()
	check(not farm.burnt_nodes.has(key) and farm._quantity("charcoal")>=2,"axe input chops burnt wood into charcoal")

func test_machine_ui() -> void:
	goto("farm",Map.SPAWN);farm._sync_view();farm.show_menu("craft")
	var devices=0
	# 2026-11-16 界面图形化：制作页左页是一格一件（craft_<编号>，名字在悬停提示里）
	for child in farm.book_left.find_children("craft_*","Button",true,false):
		# 2026-11-09 新机器：腌菜桶、果酱锅、晒架、堆肥箱、织布机、熏鱼棚都在制作页上。
		if ["腌菜桶","果酱锅","晒架","堆肥箱","织布机","熏鱼棚"].any(func(n): return child.tooltip_text.begins_with(n)): devices+=1
	check(farm.modal_kind=="book" and farm.book_page=="craft" and devices==6,"six device recipes listed (%d)" % devices)
	farm._close_modal()
	# 腌菜桶用物品图和时钟表示配料、天数，悬停显示说明；缺盐时禁用原有放入操作。
	var salt = preload("res://runtime/game_config.gd").item_id_by_name("盐")
	var jar_made: Array = preload("res://runtime/game_config.gd").machines().pickle_jar.inputs.turnip
	check(jar_made[2].has(salt),"pickles need salt")
	var doc=JSON.parse_string(farm.session.ledger.to_json())
	for item in [["pickle_jar",1],["turnip",2]]: doc.state.slots.append({"id":item[0],"quantity":item[1],"quality":0})
	var ledger=farm.session._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok,"pickle jar fixture")
	farm.session.ledger=ledger
	var spot := Vector2i(-1,-1)
	var cleared = farm.session._cleared(farm.session._snapshot())
	for y in range(15,40):
		for x in range(50,75):
			var t := Vector2i(x,y)
			if spot.x<0 and Map.walkable(Map.tile_center(t),cleared) and not Map.reserved(t) and not Map.greenhouse_tile(t) and not farm.session._snapshot().farm.plots.has(Map.plot_id(t)) and not farm.session._snapshot().get("machines",{}).has(Map.plot_id(t)) and Map.obstacle_at(t,cleared).is_empty(): spot = t
	place(spot)
	check(farm.session.command("machine_place",{"plot_id":Map.plot_id(spot),"item_id":"pickle_jar"}).get("ok",false),"pickle jar placed")
	farm._sync_view()
	farm.show_machine(Map.plot_id(spot))
	var load := farm.modal_body.find_child("Load_turnip_0", true, false) as Button
	var salt_chip := farm.modal_body.find_child("Ingredient_" + salt, true, false) as Control
	var days_chip := farm.modal_body.find_child("RecipeDays", true, false) as Control
	check(load!=null and load.text.is_empty() and load.icon!=null and load.disabled and salt_chip!=null and salt_chip.tooltip_text.contains(farm._item_name(salt)) and days_chip!=null and days_chip.tooltip_text.contains("天"),"pickle recipe shows the salt and clock, with localized hints and a disabled load action")
	check(not farm._error_text_zh("machine_ingredient_required").begins_with("未完成"),"missing-ingredient error has Chinese text")
	farm._close_modal()

func test_season_order_ui() -> void:
	var front=Vector2(Map.ORDER_BOARD.position[0],Map.ORDER_BOARD.position[1])+Vector2(0,10)
	goto(Map.ORDER_BOARD.area,front);farm._sync_view()
	check(farm.area_roots[Map.ORDER_BOARD.area].get_node_or_null("OrderBoard")!=null,"order board stands on its map")
	check(not farm._art_visual("scenery:order_board",{"usage":"map"}).is_empty(),"order board uses its registered placeholder version")
	farm.context_action(); farm.finish_rows()
	# 2026-11-16 界面图形化：委托是便签、季节大订单是底下一条长卡（奖励在 order_reward 里，是图标和数字）
	var notes=farm.modal_body.find_children("board_note_*","Button",true,false)
	var reward=farm.modal_body.find_child("order_reward",true,false)
	check(farm.modal_kind=="season_order" and reward!=null and reward.get_child_count()>0,"E opens the season order with its reward")
	check(notes.size()==farm.state.board.size(),"one note per board request")
	if not notes.is_empty() and not farm.state.board[0].taken:
		notes[0].pressed.emit()
		check(farm.state.board[0].taken and farm.modal_kind=="season_order","clicking a note takes the request")
		farm.show_journal()
		var mine=farm.modal_body.find_children("quest_note_*","Button",true,false)
		check(farm.modal_kind=="journal" and mine.size()==1,"the taken request shows as a note on the journal page")
	farm._close_modal()

func test_cooking_ui() -> void:
	check(farm.start_new_game().ok,"fresh isolated cooking UI scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	# Explicit inventory/money fixture; all learning, installation and upgrades use UI commands.
	var doc=JSON.parse_string(farm.session.ledger.to_json())
	doc.state.money=5000
	# 信件改造后（2026-11-21）首收后松原莉央的料理信到了才开灶：这里记成已读过这封信。
	var game_state=doc.state.domains[farm.session.NS]; var read=game_state.get("letters",{}); read["matsubara_cooking"]=1; game_state.letters=read
	for item in [["wood",99],["wood",51],["recipe_"+croquette(),1],["frying_pan",1],["potato",2],[flour(),1],["egg",1],["grilled_fish",1]]:
		doc.state.slots.append({"id":item[0],"quantity":item[1],"quality":0})
	var ledger=farm.session._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok,"cooking UI inventory fixture")
	farm.session.ledger=ledger
	farm._sync_view()
	farm.context_action(); farm.finish_rows()
	check(farm.area=="home" and not is_instance_valid(farm.modal),"the door goes straight inside, no doorstep menu (2026-11-11)")
	farm._close_modal()
	# 灶台按互动键做料理（2026-11-09）：0 级灶台在 (16,2) 占 2×2，站在灶台下面一格。
	goto("home",Vector2(264,72));farm._sync_view()
	check(farm._home_spot()=="stove" and farm._world_hint().contains("做料理"),"standing by the stove offers cooking")
	farm.context_action(); farm.finish_rows()
	check(farm.modal_kind=="cooking","the stove opens the cooking window")
	if farm.modal_kind!="cooking": return
	# 2026-11-16 界面图形化：背包里的菜谱、厨具是窗口上方的图标格（learn_<菜>、install_<厨具>），菜是卡片、做菜按钮在右边详情里
	var learn=farm.modal_body.find_child("learn_"+croquette(),true,false)
	check(learn!=null,"owned recipe has learn button")
	if learn==null: return
	learn.pressed.emit()
	farm.modal_body.find_child("install_frying_pan",true,false).pressed.emit()
	check(dish_cook(croquette()).disabled,"installed pan still requires level one kitchen")
	check(farm.modal_body.find_children("dish_*","Button",true,false).size()>1,"every recipe has a card (unlearned ones as silhouettes)")
	farm._close_modal()
	goto(Map.SITES.azhu_workshop.area,Vector2(Map.SITES.azhu_workshop.position[0],Map.SITES.azhu_workshop.position[1]))
	farm._sync_view()
	farm.context_action(); farm.finish_rows()
	check(farm.modal_kind=="shop" and cooking_button("房屋 0").disabled,"closed workshop disables house service")
	farm._close_modal()
	for i in 100:
		if farm.session.view().minute>=480: break
		farm.session.advance_time(10.0,false)
	farm._sync_view()
	farm.context_action(); farm.finish_rows()
	var upgrade=cooking_button("房屋 0")
	check(upgrade!=null and not upgrade.disabled,"open workshop offers affordable house upgrade")
	if upgrade==null: return
	upgrade.pressed.emit()
	# 2026-11-15 起这些店里的动作、手收作物也分帧（点的那一帧只提交命令，界面数据、提示、重开窗口在后面几帧）：先走几帧再看。
	for i in 60: farm._process(0.0)
	# 升级后翻出的旧记窗口会顶掉木工坊窗口（原来下一帧开头弹，2026-11-15 起开着行多的窗口时先关、再下一帧弹）：关掉再开木工坊看下一级。
	check(farm.state.kitchen.house==1 and farm.modal_kind in ["grandparents","shop"],"upgrade updates kitchen: "+str(farm.modal_kind))
	farm._close_modal(); farm.context_action(); farm.finish_rows()
	check(cooking_button("房屋 1")!=null and cooking_button("房屋 1").disabled,"upgrade disables unaffordable next tier")
	farm._close_modal()
	goto("farm",Map.SPAWN)
	farm._sync_view()
	farm.show_cooking()
	check(not dish_cook(croquette()).disabled,"upgraded kitchen enables recipe")
	dish_cook(croquette()).pressed.emit()
	check(farm._quantity(croquette())==1 and farm.message.contains("可乐饼"),"cooking UI makes dish and names it correctly")
	check(farm._command("eat",{"item_id":"grilled_fish","quality":0}).ok,"eat the grilled fish")
	check(farm._buff_text()=="收线张力 -20%% · 余 %d 分钟" % int(preload("res://runtime/game_config.gd").dish_foods().grilled_fish.buff.minutes),"HUD displays buff and duration even at full stamina")
	await shot("cooking_buff")

## 储物箱（2026-11-16 界面图形化）：背包格子点一下整组存进箱子，箱子格子点一下整组取回；拖到另一边一样；工具格是灰的不能点。
func test_storage_ui() -> void:
	farm.session.enter_home(); farm._apply_area()
	var decor: Dictionary = farm.state.get("decor",{}).get("home",{})
	var key = decor.keys().filter(func(k): return decor[k]=="decor_storage")
	check(not key.is_empty(),"home has a storage box")
	if key.is_empty(): return
	var at=Vector2i(int(str(key[0]).get_slice(",",0)),int(str(key[0]).get_slice(",",1)))
	goto("home",(Vector2(at)+Vector2(0.5,-0.5))*16); farm._sync_view()
	var doc=JSON.parse_string(farm.session.ledger.to_json())
	doc.state.slots.append({"id":"stone","quantity":7,"quality":0})
	var ledger=farm.session._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok,"storage UI fixture")
	farm.session.ledger=ledger; farm._sync_view()
	farm.show_home_storage()
	for i in 3:
		if farm.modal_kind!="home_storage": farm._close_modal(); farm.show_home_storage()  # 第一次打开可能翻出旧记
	var stone_cell: Button=null
	var tool_cell: Button=null
	for cell in farm.modal_body.find_children("bag_*","Button",true,false):
		var slot = farm.state.bag.slots[int(str(cell.name).get_slice("_",1))]
		if slot!=null and str(slot.id)=="stone": stone_cell=cell
		if slot!=null and slot.get("tool",false): tool_cell=cell
	check(farm.modal_kind=="home_storage" and stone_cell!=null,"storage shows bag slots as cells")
	if stone_cell==null: return
	check(tool_cell==null or tool_cell.disabled,"tools can't be put in the box")
	var before=farm._quantity("stone")
	stone_cell.pressed.emit()
	var box: Array=farm.state.get("home_storage",[])
	check(box.any(func(x): return str(x.id)=="stone" and int(x.quantity)==before) and farm._quantity("stone")==0,"clicking a bag cell stores the whole stack")
	var chest=farm.modal_body.find_child("chest_0",true,false)
	check(chest!=null and not chest.disabled,"the stored stack shows in the box grid")
	StorageView._drop_on(Vector2.ZERO,{"storage_from":"chest","item":box[0]},farm,"bag")
	check(farm._quantity(str(box[0].id))>=int(box[0].quantity) and farm.state.get("home_storage",[]).is_empty(),"dropping a box stack on the bag takes it back")
	# 顺手归堆（2026-11-16）：箱子里留一个石头，背包里其余的按圆钮一下全叠进去，格子闪一下，提示“麻利叠进去 1 样”
	farm._command("chest_put",{"plot_id":"home_storage","item_id":"stone","quality":0,"quantity":1})
	farm.show_home_storage()
	var stack=farm.modal_body.find_child("storage_stack",true,false)
	check(stack!=null and not stack.disabled,"quick stack button is ready when the bag has what the box holds")
	if stack!=null: stack.pressed.emit()
	check(farm._quantity("stone")==0 and farm.message.contains("1") and farm.modal_body.find_children("stack_flash","Panel",true,false).size()>0,"quick stack moves the stack, flashes the slot and says how many kinds")
	stack=farm.modal_body.find_child("storage_stack",true,false)
	check(stack!=null and stack.disabled,"nothing left to stack: the button greys out")
	# 2026-11-16 主管：中间只留一键堆叠；爷爷奶奶的纪念品（第一次存东西翻出的针线盒）显示在箱子格子里，点一下取出，取出后能像普通东西放回去
	check(farm.modal_body.find_child("storage_put_same",true,false)==null,"the duplicate store-same button is gone")
	var keep=farm.modal_body.find_child("keepsake_sewing_box",true,false)
	check(keep!=null and str(keep.tooltip_text).begins_with("针线盒"),"the sewing box keepsake sits in the box grid with its story")
	if keep!=null:
		keep.pressed.emit()
		check(farm._quantity("keepsake_sewing_box")==1 and farm.modal_body.find_child("keepsake_sewing_box",true,false)==null,"clicking the keepsake takes it out")
		var put_back=null
		for cell in farm.modal_body.find_children("bag_*","Button",true,false):
			var slot = farm.state.bag.slots[int(str(cell.name).get_slice("_",1))]
			if slot!=null and str(slot.id)=="keepsake_sewing_box": put_back=cell
		check(put_back!=null and not put_back.disabled,"the keepsake can go back in like anything else")
		if put_back!=null:
			put_back.pressed.emit()
			check(farm.state.home_storage.any(func(t): return str(t.id)=="keepsake_sewing_box"),"put back into the box")
	farm._close_modal()
	goto("farm",Map.SPAWN); farm._sync_view()

## 温室里耕种时的目标格高亮（2026-11-09）：苗床上够得着的绿框，走道上红框。
func test_greenhouse_target_ui() -> void:
	farm.mouse_target=false;farm.player.facing=Vector2.DOWN
	goto("greenhouse",Vector2(14.5,8.5)*16);farm._sync_view();farm._refresh_crop_canvas()
	check(farm.greenhouse_target!=null and farm._gh_target_allowed,"a bed tile in reach is highlighted in the greenhouse")
	goto("greenhouse",Vector2(12.5,8.5)*16);farm._refresh_crop_canvas()
	check(not farm._gh_target_allowed,"the greenhouse walkway is not a bed")
	var prev_json: String = farm.session.ledger.to_json()
	var prev_row: int = farm.hotbar_row
	var prev_idx: int = farm.hotbar_index
	kit({"sprinkler": 1})
	var gh_doc = JSON.parse_string(farm.session.ledger.to_json())
	var gc := preload("res://runtime/game_config.gd")
	var donated: Dictionary = gh_doc.state.domains.game.get("naturalist", {}).get("donated", {}).duplicate(true)
	var claimed: Dictionary = gh_doc.state.domains.game.get("naturalist", {}).get("claimed", {}).duplicate(true)
	for req_id in gc.NATURALIST_CHAPTERS["wild"].items: donated[req_id] = 1
	claimed["wild"] = 1
	gh_doc.state.domains.game.naturalist = {"donated": donated, "claimed": claimed}
	gh_doc.state.domains.game.greenhouse = {"repaired_day": 1}
	var gh_ledger = farm.session._ledger()
	check(gh_ledger.load_json(JSON.stringify(gh_doc)).ok, "repaired greenhouse fixture for UI test")
	farm.session.ledger = gh_ledger
	farm._sync_view(true)
	var sp_slot := -1
	for i in farm.state.bag.slots.size():
		if farm.state.bag.slots[i] != null and farm.state.bag.slots[i].id == "sprinkler": sp_slot = i; break
	check(sp_slot >= 0, "sprinkler fixture granted in bag")
	if sp_slot >= 0:
		var border := Vector2i(13, 10)
		var border_pid := Map.machine_plot_id("greenhouse", border)
		var border_node := "Machine_" + border_pid.replace(":", "_")
		goto("greenhouse", Map.tile_center(Vector2i(13, 9)))
		farm.player.facing = Vector2.DOWN
		farm.hotbar_row = int(sp_slot / 12)
		farm._select_slot(sp_slot)
		farm._sync_view(); farm._refresh_crop_canvas()
		check(farm._held() != null and farm._held().id == "sprinkler" and farm._gh_target_allowed, "holding sprinkler allows highlighting greenhouse border tile (13, 10)")
		var placed: Dictionary = farm.act(border)
		check(placed.get("ok", false), "left-click places sprinkler on greenhouse border tile (%s)" % str(placed))
		farm._sync_view()
		check(farm.area_roots["greenhouse"].get_node_or_null(border_node) != null, "placed greenhouse machine node lives under area_roots[greenhouse]")
		check(farm._placed_blocks(Map.tile_center(border)) and not farm._walkable(Map.tile_center(border)), "placed greenhouse machine blocks walking")
		check(CursorHint.pick(farm, Map.tile_center(border)).get("kind", "") == "hand", "hovering placed greenhouse machine shows hand cursor")
		farm.tool = 1
		var took: Dictionary = farm.act(border)
		check(took.get("ok", false), "pickaxe removes placed greenhouse machine (%s)" % str(took))
		farm._sync_view()
		var removed_node = farm.area_roots["greenhouse"].get_node_or_null(border_node)
		check((removed_node == null or removed_node.is_queued_for_deletion()) and not farm._placed_blocks(Map.tile_center(border)) and farm._walkable(Map.tile_center(border)), "removed greenhouse machine clears node and restores walkability")
	var restore = farm.session._ledger()
	check(restore.load_json(prev_json).ok, "restore pre-greenhouse-machine UI ledger")
	farm.session.ledger = restore
	farm.hotbar_row = prev_row
	farm.hotbar_index = prev_idx
	farm._sync_held(true)
	goto("farm",Map.SPAWN);farm._sync_view(true)

func test_public_life_ui() -> void:
	# 2026-11-07 村长藤野宗平早上在自己家（樱坂的村长家，屋里），进屋按 E 和他说话。
	check(farm.start_new_game().ok,"fresh mayor UI scenario")
	StartKit.give_old(farm.session); farm._sync_view(true)
	var m = _villager("npc.fujino_sohei")
	goto(str(m.area),Vector2(m.position[0],m.position[1])+Vector2(16,0))
	farm._sync_view()
	farm._update_npcs()
	var node = farm.npc_nodes.get("npc.fujino_sohei")
	check(farm.area=="room_mayor" and node!=null and node.visible and node.get_parent()==farm.area_roots.room_mayor,"mayor visible at home in the morning, sorted with the room objects")
	# 2026-11-13 起不在的图块地图不真隐藏、透明度设 0（拼好的绘制块留着），按“看得见”判断。
	var farm_hidden: bool = not farm.farm_root.visible or (farm.tile_maps.has("farm") and farm.tile_maps.farm.modulate.a==0.0)
	check(farm.tile_maps.room_mayor.visible and farm.tile_maps.room_mayor.modulate.a>0.0 and farm_hidden and farm.player.get_parent()==farm.area_roots.room_mayor,"the room tile map shows and the player stands in its object layer")
	# 游戏画布 640×360、1080p 整数放大 3 倍：默认 4/3 倍镜头就是每格 64 屏幕像素，图块版地图和农场用同一个镜头。
	check(is_equal_approx(farm.camera.zoom.x,farm.view_zoom),"tile maps share the farm camera (64 screen pixels per tile at 1080p)")
	# 2026-11-16：对着村民按互动键直接对话，不再先弹村民面板
	farm._hold_item("hoe"); farm._sync_held(true)
	farm.context_action(); farm.finish_rows()
	check(farm.modal_kind=="dialogue" or not farm._character("npc.fujino_sohei").get("available", true),"E at the mayor talks at once (no villager panel)")  # 2026-11-22 新稿村长 6:30 起床，还睡着时不对话
	farm._close_modal()
	goto(str(m.area),Vector2(m.position[0],m.position[1])+Vector2(-28,28))
	farm.view_zoom=0.5
	farm._update_camera()
	if capture: await create_timer(0.35).timeout
	await shot("public_life")
	farm.view_zoom=farm.DEFAULT_ZOOM

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_root))
	if capture:
		root.position = Vector2i(-5000,-3000)
		root.size = Vector2i(1920,1080)
	var prior_size = root.content_scale_size
	farm = load("res://clear_farm.tscn").instantiate()
	farm.session = preload("res://tests/support/deterministic_session.gd").new()
	farm.session.fixture_seed = "clear_farm_ui"
	farm.save_root = test_root
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	await shot("startup")
	check(root.content_scale_size==Vector2i(640,360),"640x360 logical area")
	check(root.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,"native resolution rendering")
	check(root.content_scale_stretch==Window.CONTENT_SCALE_STRETCH_INTEGER,"integer display scaling")
	# 2026-11-06 正式农场灰盒：测试放回的旧障碍物撒在能耕的田里（房子一带、捕虫点和积水点一圈不撒）。
	# 2026-11-09 农场边上的灌木、石头补了碰撞，被挡住的格不能耕、也不撒，1338 件变成 1282 件。
	# 2026-11-11 农场改版（摆上牧棚、池塘和野草地改形）：能耕的格少了 126，1282 件变成 1274 件。
	# 2026-11-14 大树桩占 2×2 格（地上的东西总表）：每个大树桩多占右、上三格（占不下的不摆），1274 件变成 1439 件（其中 264 格是大树桩多占的）。
	# 2026-11-16 用户试玩：大树桩改占根部 2×1（图只有一格高，上排是空气墙），每个大树桩只多占右边一格，1439 件变成 1335 件。
	check(farm.objects==Map.objects() and farm.objects.size()==1335,"one authoritative object layout (legacy obstacles spread over the new farm's fields) 实际 %d" % farm.objects.size())
	check(farm.modal_kind=="start" and farm.session.ledger==null,"startup never overwrites/starts a game")
	farm._cancel_modal()
	check(farm.session.ledger==null and farm.is_paused(),"cancel startup leaves state uninitialized")
	# 2026-11-08：新游戏不选存档位，存进一个新文件；2026-11-09 先在新建人物页起名字、选男女，再开局演开场
	farm.request_new_game()
	check(farm.modal_kind=="hero" and not farm.started,"选人物页先出来（2026-11-12）")
	farm.show_create_character()
	check(farm.modal_kind=="create" and not farm.started,"new character page comes first")
	farm.create_name_edit.text="测试"
	farm._confirm_create()
	# 2026-11-12 开场重做：到村子那段在游戏里演（opening_village.gd），无界面测试不演，直接记开场看过、第 1 天早上在家里醒来；不再有开场对白框。
	# 存档位置定为 farm_1.json，文件和以前一样第一次睡觉时才写。
	await process_frame
	check(farm.started and farm.session.ledger!=null and farm.current_save==test_root+"farm_1.json","new game starts straight away, saving to farm_1.json")
	check(farm.session.main_story_status().seen.has("opening") and farm.area=="home","开场记为看过，在家里醒来")
	var guard=0
	while is_instance_valid(farm.story_view) and not farm.story_view.is_queued_for_deletion() and guard<300:
		if farm.story_view.waiting_choice: farm.story_view.choose(0)
		else: farm.story_view.advance()
		guard+=1
	# 开场演完的收尾（记笔记等）在下一帧，等它落在这一局上，再开干净的新局。
	await process_frame
	check(farm.start_new_game().ok,"new clear game")
	StartKit.give_old(farm.session); farm._sync_view(true)
	check(farm.player.position==Map.SPAWN and farm.state.day==1,"new game correct spawn/day")
	check(farm.state.money==500 and farm._quantity("water")==20,"HUD resources from session")
	reset_world_input()
	var walked = []
	for multiplier in [1.0,0.3]:
		farm.player.position = Map.SPAWN+Vector2(0,40)
		farm.session.set_player_position(farm.player.position)
		var start = farm.player.position
		farm.held_keys[KEY_D] = true
		farm.state.weather = "sun"
		farm.state.buff = {}
		farm.wind_timer = 0.0
		farm.wind_factor = 1.0
		farm.state.movement_multiplier = multiplier
		farm._process(0.05)
		farm.held_keys.erase(KEY_D)
		walked.append(farm.player.position.x-start.x)
	check(walked[0]>0 and absf(walked[1]-walked[0]*0.3)<0.01,"晴天同一路段 UI 移速倍率为 30%%：%s；%s" % [str(walked),context_diagnostic()])
	# 用户 2026-11-08 只留标准一档：现实 15 秒走游戏 10 分钟
	var before_minute = int(farm.session.view().minute)
	farm._process(60.0)
	check(absi(int(farm.session.view().minute)-before_minute-40)<=10,"time runs 15 s per 10 game minutes")
	check(not "time_speed" in farm,"no slow/fast time setting")
	# 上一步推进了时钟刻度，界面把取视图、应用视图错开在后两帧（_advance_tick_sync）；先排空，免得下面手改 state.weather 被新视图盖掉。
	for i in 3: farm._process(0.0)
	var gusts = []
	# 当天可能本来就刮风（计时器在半路），先清零再数。
	farm.wind_timer = 0.0
	for i in 8:
		farm.state.weather = "wind"
		farm._process(1.0)
		gusts.append(farm.wind_factor)
	check(gusts.all(func(g): return g>=0.65 and g<=1.35) and gusts[0]==gusts[1] and gusts[0]==gusts[2],"wind re-rolls walking speed within 65%%-135%% every 3 seconds: %s" % str(gusts))
	farm.state.weather = "sun"
	farm._process(0.05)
	check(farm.wind_factor==1.0,"calm weather restores normal speed")
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	doc.state.slots.append_array([{"id":"recipe_"+croquette(),"quantity":1,"quality":0},{"id":"frying_pan","quantity":1,"quality":0}])
	var stocked = farm.session._ledger()
	check(stocked.load_json(JSON.stringify(doc)).get("ok",false),"recipe and pan fixture")
	farm.session.ledger = stocked
	farm._sync_view()
	farm._install_bought_cookware()
	check(farm.state.kitchen.cookware.has("frying_pan") and farm._quantity("frying_pan")==0,"bought cookware goes straight into the kitchen away from home")
	farm.show_inventory()
	var learn_button = null
	for child in farm.modal_body.get_children():
		if child is Button and child.text.begins_with("学会："): learn_button = child
	check(learn_button!=null,"backpack offers to learn a held recipe")
	if learn_button!=null: learn_button.pressed.emit()
	check(croquette() in farm.state.kitchen.learned,"recipe learned from the backpack")
	farm._close_modal()
	await shot("farm_default")
	var tile = Vector2i(65,19)
	check(Map.cultivable(tile),"open courtyard candidate")
	place(tile)
	farm.tool = 2
	check(farm.act(tile).ok,"UI tills freely selected cell")
	check(farm.plots.has(Map.plot_id(tile)) and farm.plots[Map.plot_id(tile)].cultivated,"UI uses authoritative grid plot")
	farm._select_seed("turnip")
	check(farm.tool==4 and farm.selected_crop=="turnip","seed selection changes current crop/tool")
	check(farm.act(tile).ok,"UI sows current selected crop")
	farm.tool = 3
	check(farm.act(tile).ok,"UI watering")
	check(farm._quantity("water")==19 and farm.plots[Map.plot_id(tile)].watered,"HUD water and wet soil use actual state")
	await shot("seed_and_water")
	var ledger_before = farm.session.ledger.to_json()
	farm.show_inventory()
	check(not farm.act(tile).ok,"modal blocks world action")
	farm._unhandled_input(key(KEY_SPACE))
	farm._process(1200)
	check(farm.session.ledger.to_json()==ledger_before,"modal blocks held actions and time")
	farm.held_keys[KEY_W] = true
	farm._input(key(KEY_W,false))
	check(farm.held_keys.is_empty(),"release handled while modal active")
	farm._close_modal()
	farm.held_keys[KEY_W] = true
	farm._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	farm._unhandled_input(key(KEY_SPACE))
	farm._process(1200)
	check(farm.held_keys.is_empty() and farm.session.ledger.to_json()==ledger_before,"focus loss clears input and pauses")
	farm._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	farm._process(1200)
	check(farm.session.ledger.to_json()==ledger_before,"focus return discards suspended frame delta")
	farm.tool = 0
	var occupied = Map.objects().keys()[0]
	check(not farm.act(occupied).ok and farm.objects==Map.objects(),"axes cannot clear blockers")
	var old_tool = farm.tool
	var wheel = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.ctrl_pressed = true
	farm._input(wheel)
	check(farm.view_zoom==farm.DEFAULT_ZOOM+farm.ZOOM_STEP and farm.tool==old_tool,"ctrl + wheel zooms without tool change")
	farm._set_zoom(50)
	check(farm.view_zoom==farm.MAX_ZOOM and farm.zoom_reset_button.text=="200%","zoom max 200%")
	farm._set_zoom(-5)
	check(farm.view_zoom==farm.MIN_ZOOM and farm.zoom_reset_button.text=="75%","zoom min 75% (the oldest 40x22-tile view)")
	farm._set_zoom(1.75)
	farm._unhandled_input(key(KEY_M))
	farm._update_camera()
	check(farm.overview and farm.camera.zoom.x<=0.32 and farm.camera.zoom.x>0.2,"M enters full map (the whole farm fits)")
	farm._unhandled_input(key(KEY_M))
	check(not farm.overview and farm.view_zoom==1.75,"M restores prior zoom")
	farm.overview = true
	farm._change_zoom(1)
	check(not farm.overview and farm.view_zoom==1.75,"overview wheel leaves the full map and keeps the remembered zoom (2026-11-16：缩放记进设置，不再跳到 75%)")
	for zoom in [1.0,4.0/3.0,2.0,8.0/3.0]:
		farm._set_zoom(zoom)
		var half = farm.get_viewport_rect().size/(2.0*zoom)
		check(farm.camera.position.x>=half.x and farm.camera.position.x<=Map.WORLD.x-half.x,"camera x bounds %s" % zoom)
		check(farm.camera.position.y>=half.y and farm.camera.position.y<=Map.WORLD.y-half.y+farm.HUD_BOTTOM/zoom,"camera y bounds %s（底边多让出快捷栏一条）" % zoom)
	farm._set_zoom(farm.DEFAULT_ZOOM)
	await click(farm.zoom_in_button)
	check(farm.view_zoom==farm.DEFAULT_ZOOM+farm.ZOOM_STEP,"real GUI click zoom in (%s, want %s, overview %s, modal %s)" % [farm.view_zoom,farm.DEFAULT_ZOOM+farm.ZOOM_STEP,farm.overview,farm.modal_kind])
	await click(farm.zoom_out_button)
	check(farm.view_zoom==farm.DEFAULT_ZOOM,"real GUI click zoom out (%s)" % farm.view_zoom)
	farm._set_zoom(1.75)
	await click(farm.zoom_reset_button)
	check(farm.view_zoom==farm.DEFAULT_ZOOM and farm.zoom_reset_button.text=="100%","real GUI reset click")
	check(farm.session.ledger.to_json()==ledger_before,"GUI zoom clicks never perform world actions (minute %s, day %s, area %s)" % [farm.session.view().minute,farm.state.day,farm.area])
	farm.tool = 2
	for index in 4:
		var target = Vector2i(66,19)
		place(tile)
		farm._set_zoom([0.5,1.0,2.0,3.0][index])
		var screen_position = root.get_final_transform()*farm.get_global_transform_with_canvas()*Map.tile_center(target)
		await mouse_click(screen_position)
		farm.finish_hero_action()  # 锄地动作落下那一帧才结算（2026-11-10）
		check(farm.plots.has(Map.plot_id(target)),"physical click maps to exact tile at zoom %d" % index)
		check(farm._command("restore_soil",{"plot_id":Map.plot_id(target)}).ok,"reset click probe for next zoom")
	farm._set_zoom(1.0)
	farm.show_pause_menu()
	var labels = []
	for child in farm.modal_body.get_children(): if child is Button: labels.append(child.text)
	check(farm.modal_kind=="book" and not "保存游戏" in labels,"Esc opens the notebook; no mid-day save")
	farm._close_modal()
	check(farm.session.save_game(farm.current_save).ok and FileAccess.file_exists(farm.current_save),"this game's own save file on the isolated path")
	var identity = farm.state.save_id
	farm.request_new_game()
	check(farm.modal_kind=="confirm","a new game in the middle of one asks first")
	farm._cancel_modal()
	check(farm.state.save_id==identity and farm.book_page=="exit","cancel new game preserves current identity")
	farm._close_modal()
	farm.request_load(farm.current_save)
	check(farm.modal_kind=="confirm","load confirmation")
	farm._cancel_modal()
	check(farm.state.save_id==identity,"cancel load preserves current identity")
	farm._close_modal()
	check(farm._load_save(farm.current_save).ok and farm.plots[Map.plot_id(tile)].crop=="turnip","UI restores crop and coordinates")
	for day in range(1,5):
		place(tile)
		farm._command("water",{"plot_id":Map.plot_id(tile)})
		farm.player.position = Map.SPAWN
		farm.session.set_player_position(Map.SPAWN)
		# Something dropped at the door (a windy day's find) is picked up first; then E goes inside (2026-11-11: no doorstep menu).
		for attempt in 3:
			farm.context_action(); farm.finish_rows()
			if farm.area=="home": break
			farm._close_modal()
		check(farm.area=="home","the door goes straight inside day %d" % day)
		# 睡觉在屋里床边按互动键（2026-11-09）；门口照旧能睡（家里没床时用），这里回到门口睡，测换天流程。
		goto("farm",Map.SPAWN)
		farm.request_sleep()
		check(farm.modal_kind=="confirm","sleep confirmation day %d" % day)
		_first_choice().pressed.emit()
		check(farm.state.day==day+1,"sleep advances exactly one day")
		check(farm.modal_kind=="day_report","settled diary opens on waking")
		farm._close_modal()
	check(farm.plots[Map.plot_id(tile)].stage=="harvest","four-stage crop reaches maturity")
	place(tile)
	farm.player.position += Vector2(19,0)
	farm.player.facing = Vector2.LEFT
	farm.session.set_player_position(farm.player.position)
	farm._set_zoom(2.0)
	await shot("mature_crop")
	farm.show_load_menu()
	await shot("load_menu")
	farm._close_modal()
	check(farm.session.autosave_path==farm.current_save,"the loaded save stays the day-end target")
	check(not FileAccess.file_exists(test_root+"autosave.json"),"day-end settlement writes this game's save, not a separate autosave")
	var slot_doc = JSON.parse_string(FileAccess.get_file_as_string(farm.current_save))
	check(slot_doc!=null and farm.session.load_game(farm.current_save).ok and farm.session.view().day==farm.state.day,"the save holds the latest settled day")
	place(tile)
	farm.player.facing = Vector2.LEFT
	# Target the cell immediately in front of the farmer, as real E input does.
	farm.player.position = Map.tile_center(tile)+Vector2(19,0)
	farm.session.set_player_position(farm.player.position)
	farm.context_action(); farm.finish_rows()
	# 2026-11-15 起这些店里的动作、手收作物也分帧（点的那一帧只提交命令，界面数据、提示、重开窗口在后面几帧）：先走几帧再看。
	for i in 60: farm._process(0.0)
	check(farm.plots[Map.plot_id(tile)].crop=="" and farm._quantity("turnip")>0,"E harvest adds real inventory")
	farm.request_restore(tile)
	check(farm.modal_kind=="confirm","empty soil restoration confirmation")
	_first_choice().pressed.emit()
	check(not farm.plots.has(Map.plot_id(tile)),"restored sparse soil removed")
	var rock = Vector2i(-1,-1)
	for candidate in farm.objects:
		if farm.objects[candidate].kind=="pebble" and Map.walkable(Map.tile_center(candidate)+Vector2(0,16)):
			rock = candidate
			break
	check(rock.x>=0,"rock beside walkable ground")
	if farm.area!="farm": goto("farm",Map.SPAWN)
	farm.player.position = Map.tile_center(rock)+Vector2(0,16)
	farm.session.set_player_position(farm.player.position)
	farm.tool = 0
	check(farm.act(rock).get("error","")=="wrong_tool","axe refused on rock in UI")
	farm.tool = 1
	farm.act(rock)  # 小石头一下就碎（2026-11-14 总表）
	check(not farm.state.get("ground_drops",[]).is_empty() and farm.drop_nodes.size()==farm.state.ground_drops.size(),"rock drops show on the ground")
	farm.session.pick_ground_drops(); farm._sync_view()
	check(farm.drop_nodes.is_empty(),"picked drops leave the ground")
	check(not farm.obstacle_props[rock].visible and farm.cleared.has(Map.plot_id(rock)) and farm._quantity("stone")>0,"pickaxe clears rock, hides prop and yields stone")
	check(Map.walkable(Map.tile_center(rock),farm.cleared),"cleared rock no longer blocks movement")
	reset_world_input()
	farm.player.facing = Vector2.DOWN
	var shore = Vector2(-1,-1)
	# 2026-11-06 正式农场：在西南大池塘北岸一带找；2026-11-08 起还要求附近没有当天随机刷的捕虫点、水洼等（按 E 会先查它们，测试偶发失败）
	if farm.area!="farm": goto("farm",Map.SPAWN)
	for y in range(48,56):
		for x in range(6,24):
			var p = Map.tile_center(Vector2i(x,y))
			if shore.x<0 and Map.walkable(p,farm.cleared) and Map.near_water(p,farm.cleared) and preload("res://runtime/clear_world.gd").fishing_site_near("farm",p)!="" and e_clear(p): shore = p
	check(shore.x>=0,"找到无高优先级互动干扰的岸格；"+context_diagnostic())
	if shore.x<0:
		farm.queue_free()
		await process_frame
		print("CLEAR FARM UI: %d checks, %d failures" % [checks,failures])
		quit(1)
		return
	farm.player.position = shore
	farm.session.set_player_position(shore)
	farm.mouse_target = false
	farm.focused = true
	farm.context_action(); farm.finish_rows()
	check(not is_instance_valid(farm.modal),"interacting at the shore only hints (fishing is cast with the rod, Stardew style)")
	# 钓鱼照星露谷（用户 2026-11-09）：抛竿后浮漂漂在地图上，咬钩时点一下才进小游戏
	farm.start_fishing()  # 2026-11-12 抛竿只往正前方：先转向有水那面
	check(not farm.fishing_id.is_empty() and is_instance_valid(farm.bobber) and not is_instance_valid(farm.fishing_canvas) and farm.session.fishing_session!=null,"casting floats a bobber on the map before the mini-game")
	var bit = false
	for index in 4000:
		farm._process(0.05)
		if farm.session.fishing_session==null: break
		if str(farm.session.fishing_session.snapshot().state)=="BITE":
			farm._process(0.0)
			bit = is_instance_valid(farm.bobber) and farm.bobber.bite
			farm._pull_hook()
			break
	check(bit,"a bite shows on the map (bobber sinks, ! over the head)")
	check(is_instance_valid(farm.fishing_canvas),"clicking on the bite opens the fishing mini-game")
	for index in 5: farm._process(0.05)
	check(is_instance_valid(farm.fishing_canvas) and farm.fishing_canvas.kind=="fish","fishing canvas presents live state")
	await shot("fishing")
	farm.request_fishing_abandon()
	check(farm.modal_kind=="confirm","Esc-style abandon asks first once a fish is hooked")
	_first_choice().pressed.emit()
	check(farm.fishing_id.is_empty() and farm.session.fishing_session==null and not is_instance_valid(farm.fishing_overlay) and not is_instance_valid(farm.bobber),"abandon closes fishing")
	farm._update_npcs()
	check(farm.npc_nodes.size()==56,"villager placeholders drawn")
	var villager = {}
	for c in farm.characters:
		if c.available: villager = c
	if not villager.is_empty():
		goto(str(villager.area),Vector2(villager.position[0],villager.position[1]))
		farm.session.set_player_position(farm.player.position)
		farm.player.position += Vector2(18,10)
		await shot("villager_world")
		farm.player.position -= Vector2(18,10)
		farm._hold_item("hoe"); farm._sync_held(true)
		farm.context_action(); farm.finish_rows()
		check(farm.modal_kind=="dialogue","E beside villager talks at once")
		await shot("villager")
		farm._close_modal()
	if farm.area!="farm": goto("farm",Map.SPAWN)
	farm.player.position = Map.orchard_center("orchard_02")+Vector2(0,14)
	farm.session.set_player_position(farm.player.position)
	farm.context_action(); farm.finish_rows()
	check(farm.modal_kind=="orchard","E at orchard site opens orchard menu")
	farm._close_modal()
	if farm.area!="farm": goto("farm",Map.SPAWN)
	var pen = Map.pen_rect()
	farm.player.position = Vector2(pen.get_center().x,pen.end.y+8)
	farm.session.set_player_position(farm.player.position)
	await shot("farmstead")
	farm.context_action(); farm.finish_rows()
	check(farm.modal_kind=="pen","E at pen opens pen menu")
	farm._close_modal()
	farm.show_journal()
	check(farm.modal_kind=="journal" and farm.modal_body.get_child_count()>0,"journal lists commissions")
	farm.modal_body.find_child("journal_skills",true,false).pressed.emit()
	# 2026-11-08 起技能和天赋在手账的技能页：左页七项技能，右页选中那项的天赋
	check(farm.modal_kind=="book" and farm.book_page=="skills" and farm.book_left.get_child_count()==7 and farm.modal_body.get_child_count()>=3,"the notebook's skills page lists seven skills and their talents")
	farm.show_weather()
	check(farm.modal_kind=="weather","weather forecast opens")
	farm._close_modal()
	# 2026-11-13 家里的电视：当天第一次看是天气预报，再看播当天那档节目
	farm.tv_weather_day = 0
	farm.show_tv()
	var weather_screen := farm.modal_body.find_child("tv_screen",true,false) as Control
	check(farm.modal_kind=="tv_weather" and weather_screen!=null and weather_screen.tooltip_text.split("\n").size()>=2,"电视当天第一次是天气预报，图卡悬停显示今明播报")
	farm._close_tv()
	farm.show_tv()
	check(farm.modal_kind=="tv_show" and farm.modal_body.get_child_count()>=2,"同一天再看播当天那档节目")
	farm._close_tv()
	var bug_point = ""
	for point in farm.state.get("capture_points",[]):
		if point.available and bug_point.is_empty(): bug_point = point.id
	if not bug_point.is_empty():
		goto(Map.capture_area(bug_point),Map.capture_spot(bug_point))
		farm.session.set_player_position(farm.player.position)
		var before_bugs = farm.state.get("insects",[]).size()
		farm.context_action(); farm.finish_rows()
		farm.finish_hero_action()  # 挥网落下那一帧才捉（2026-11-10）
		check(farm.state.capture_points.filter(func(p): return p.id==bug_point)[0].used>0,"E at grass swings net")
		farm.show_insects()
		check(farm.modal_kind=="insects","K insect box opens")
		var adults = farm.state.insects.filter(func(b): return b.get("adult",true))
		if farm.state.insects.size()>before_bugs and not adults.is_empty():
			farm.start_battle(str(adults[0].id)) # 幼虫不能上场
			check(not farm.battle_id.is_empty() and farm.session.battle_arena!=null,"practice battle overlay starts")
			for index in 5: farm._process(0.05)
			await shot("battle")
			farm._abandon_battle()
			check(farm.battle_id.is_empty() and farm.session.battle_arena==null,"battle abandon closes overlay")
		else: farm._close_modal()
	var soil = Vector2i(65,20)
	place(soil)
	farm.tool = 2
	farm.act(soil)
	farm.tool = 5
	check(farm.act(soil).get("error","")=="no_fertilizer","fertilizer tool needs owned fertilizer")
	goto(Map.TEMPLE_SITE.area,Vector2(Map.TEMPLE_SITE.position[0],Map.TEMPLE_SITE.position[1])+Vector2(0,12))
	farm.session.set_player_position(farm.player.position)
	farm.context_action(); farm.finish_rows()
	var temple_cards := []
	var temple_tips := []
	if farm.modal_kind=="temple":
		temple_cards = farm.modal_body.find_children("ruin_*","PanelContainer",true,false)
		for chip in farm.modal_body.get_child(0).get_children(): temple_tips.append(chip.tooltip_text)
	var main: Dictionary = farm.session.main_story_status()
	var expected_tips := [Loc.t("ui.temple.deadline_left", {"date": main.deadline_text, "days": main.days_left}),Loc.t("ui.temple.mine_locked")]
	var unlocks: Dictionary = farm.session.unlock_status()
	for feature in ["fusion","village_duels","gu_jar"]:
		expected_tips.append(Loc.t("ui.temple.unlock_after", {"need": unlocks[feature].need, "name": unlocks[feature].name}))
	check(farm.modal_kind=="temple" and temple_cards.size()==11 and expected_tips.all(func(tip): return tip in temple_tips),"E at ruins opens eleven building cards with deadline and unlock tooltips")
	await shot("temple")
	farm._close_modal()
	var bin = Vector2(Map.SITES.shipping_bin.position[0],Map.SITES.shipping_bin.position[1])
	check(farm.area_roots.room_grocery.has_node("Site_mira_grocery") and not farm.farm_root.has_node("Site_shipping_bin"),"grocery site sits at its counter inside the shop (since 2026-11-07); bin reuses shipping_box art")
	goto("farm",bin+Vector2(0,14))
	farm.session.set_player_position(farm.player.position)
	var crops = farm._quantity("turnip")
	farm.context_action(); farm.finish_rows()
	check(farm.modal_kind=="shipping","E at bin opens shipping")
	farm.finish_rows()  # 2026-11-15 起行多的窗口第一次打开分几帧
	await shot("shipping")
	var shipped = false
	# 2026-11-16 界面图形化：出货箱是一格一件（ship_<编号>_<品质>），点一下整组放进去
	var turnip_cell = farm.modal_body.find_child("ship_turnip_0",true,false)
	if turnip_cell!=null:
		turnip_cell.pressed.emit()
		shipped = true
	# 2026-11-15 起买卖、出货按钮分帧（点的那一帧只提交命令，界面数据、重开窗口在后面几帧补上）：先走几帧再看。
	for i in 10: farm._process(0.05)
	check(shipped and farm._quantity("turnip")==0 and int(farm.state.shipping.pending)>0 and farm.modal_kind=="shipping","ship all moves crops into bin "+str(crops))
	farm._close_modal()
	goto(Map.SITES.mira_grocery.area,Vector2(Map.SITES.mira_grocery.position[0],Map.SITES.mira_grocery.position[1])+Vector2(0,14))
	farm.session.set_player_position(farm.player.position)
	await shot("trade_sites")
	farm.message = ""
	farm.context_action(); farm.finish_rows()
	check(farm.modal_kind=="shop","E at grocery opens shop (got %s, npc %s, pos %s, message %s, wind %s, weather %s)" % [farm.modal_kind,str(farm._nearby_npc()),str(farm.player.position),farm.message,farm._nearby_wind(),str(farm.state.get("weather",""))])
	await shot("shop")
	farm._close_modal()
	goto("farm",Map.SPAWN)
	await test_cooking_ui()
	test_storage_ui()
	test_greenhouse_target_ui()
	await test_public_life_ui()
	await test_fish_book_ui()
	await test_orchard_chop_ui()
	await test_plant_anywhere_ui()
	test_hotbar_ui()
	test_full_bag_ui()
	test_forage_ui()
	test_naturalist_ui()
	test_season_order_ui()
	test_machine_ui()
	await test_investigate_ui()
	await test_lightning_ui()
	await test_fertilizer_ui()
	await test_animal_tools_ui()
	await test_pickaxe_restore_ui()
	await test_barn_upgrade_ui()
	test_well_ui()
	await test_pet_ui()
	await test_day_settlement_ui()
	var before_scene_exit = root.content_scale_size
	farm.queue_free()
	await process_frame
	check(before_scene_exit==Vector2i(640,360) and root.content_scale_size==prior_size,"display configuration restored on exit")
	print("CLEAR FARM UI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


## 窗口里第一颗选择按钮：确认窗口（2026-11-15 两颗按钮并排）是“确认”，别的窗口是正文第一行。
func _first_choice():
	var yes = farm.modal.find_child("ConfirmYes", true, false) if is_instance_valid(farm.modal) else null
	return yes if yes != null else farm.modal_body.get_child(0)

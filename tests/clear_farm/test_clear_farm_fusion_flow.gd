extends "res://tests/clear_farm/test_clear_farm_fusion.gd"
## 同一个真实界面流程也可用 --write-movie 录制。-- evidence=<目录> 额外取画面样本。
const Loc = preload("res://runtime/localization.gd")
var farm
var evidence := ""
var movie := false
var pointer: Sprite2D

func _run_all() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("evidence="): evidence=arg.trim_prefix("evidence=")
	movie = not evidence.is_empty()
	await flow()
	print("Clear farm fusion flow: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func hold(frames: int) -> void:
	for i in (frames if movie else 3):
		if is_instance_valid(farm):
			farm.focused = true
			farm._fit_modal_panel()
		await process_frame

func frame_sample(label: String) -> void:
	if not movie: return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(evidence+"/"+label+".png")==OK,"写出录像取样 "+label)

func press_button(container: Node, words: String) -> bool:
	if is_instance_valid(container):
		for button in container.find_children("*","Button",true,false):
			if button.is_visible_in_tree() and not button.disabled and (button.text==words or button.tooltip_text==words):
				if not movie: button.pressed.emit()
				else:
					var ancestor: Node = button.get_parent()
					while ancestor!=null:
						if ancestor is ScrollContainer: ancestor.ensure_control_visible(button)
						ancestor=ancestor.get_parent()
					await hold(2)
					var target: Vector2 = button.get_global_transform_with_canvas() * (button.size/2)
					var start_pos := pointer.position
					for step in 6:
						pointer.position = start_pos.lerp(target,(step+1)/6.0)
						await process_frame
					var viewport_pos: Vector2 = root.get_final_transform()*target
					var triggered := [false]
					button.pressed.connect(func(): triggered[0]=true,CONNECT_ONE_SHOT)
					for down in [true,false]:
						var event := InputEventMouseButton.new()
						event.button_index=MOUSE_BUTTON_LEFT
						event.pressed=down
						event.position=viewport_pos; event.global_position=viewport_pos
						Input.parse_input_event(event)
						await hold(2)
					if not triggered[0]:
						check(false,"实际点击未命中 "+words)
						return false
				return true
	check(false,"缺少可点击按钮 "+words)
	return false

func flow() -> void:
	var s=new_session()
	prepare_hall(s)
	var pair := prepare_parents(s)
	var board: Vector2=MainStory.board_at("ruin_04")
	goto(s,"misake",board+Vector2(16,14))
	var file := temp_root+"/hall.json"
	check(s.save_game(file).ok,"准备已修殿和两只满级虫的存档")
	farm=load("res://clear_farm.tscn").instantiate()
	farm.save_root=temp_root+"/"
	root.add_child(farm)
	farm.set_process(false)
	check(farm._load_save(file).ok,"从正式存档进入")
	farm.focused=true
	farm.mouse_target=false
	farm.insect_look_due=false
	farm.guide.enabled=false
	farm.key_help_until=0
	if movie:
		var layer := CanvasLayer.new()
		layer.layer=120
		root.add_child(layer)
		pointer=Sprite2D.new()
		pointer.centered=false
		pointer.texture=preload("res://ui/components/ui_skin.gd").tex("ur_cursor")
		pointer.scale=Vector2.ONE*0.085
		pointer.position=Vector2(300,230)
		layer.add_child(pointer)
		farm.set_process(true)
	await hold(14)
	await frame_sample("01_board")
	farm.mouse_target=false
	farm.context_action()
	await hold(12)
	if not await press_button(farm.modal,Loc.t("ui.ruin.enter_hall")): return
	await hold(16)
	check(farm.area=="temple_honden","从御岳的修复牌进入本殿")
	var start: Vector2=farm.player.position
	for i in 24:
		var at_pos: Vector2=start.lerp(ALTAR,(i+1)/24.0)
		farm.player.position=at_pos
		farm.session.set_player_position(at_pos)
		if movie: await process_frame
	farm.mouse_target=false
	farm.context_action()
	await hold(14)
	check(farm.modal_kind=="fusion","在本殿供品台按互动键")
	await frame_sample("02_parents")
	if not await press_button(farm.modal,"小黑"): return
	await hold(12)
	var second: String=s.InsectLife.metadata(s._snapshot().insects.bugs[pair[1]].species).name
	if not await press_button(farm.modal,second): return
	await hold(18)
	var preview: Dictionary=farm.fusion.preview
	var rig: Node=farm.modal.find_child("FusionPreview",true,false).rig
	check(rig.layout.parts.size()>2,"预览装上真实部件")
	var layout: String=s.Ledger._encode(rig.layout)
	var stage: Control=rig.get_parent()
	var bounds: Rect2=rig.transform*stage.fusion_bounds
	check(Rect2(Vector2.ZERO,stage.size).encloses(bounds),"预览包含完整角、翅和足")
	var skill: String=preview.skills[0]
	if not await press_button(farm.modal,farm.BattleText.skill(skill)): return
	await hold(12)
	var side: String=preview.passives.keys().back()
	var passive: String=farm.BattleText.passive_name(farm.session.fusion_passive_kind(preview,side))
	if side!="default": passive=Loc.t("ui.fusion.passive_choice",{"n":1 if side=="a" else 2,"passive":passive})
	if not await press_button(farm.modal,passive): return
	await hold(14)
	check(farm.fusion.skills==[skill] and farm.fusion.passive==side,"主动和习性都可选择")
	await frame_sample("03_preview")
	if not await press_button(farm.modal,Loc.t("ui.fusion.confirm_btn")): return
	await hold(14)
	var ids: Array=farm.session.fusion_roster().filter(func(b): return b.fused)
	if ids.size()!=1: check(false,"生成一只融合虫"); return
	var uid: String=ids[0].id
	if farm.modal_kind=="insect_rename": farm._skip_insect_names([uid])
	await hold(18)
	if not is_instance_valid(farm.insect_detail): check(false,"融合后能看虫详情"); return
	check(layout==s.Ledger._encode(farm.insect_detail.get_meta("stage").rig.layout),"预览与虫详情是同一只")
	for i in 5:
		var row: Label=farm.insect_detail.find_child("Harmony"+str(i),true,false)
		var pts=preview.score["items"][i]
		check(row!=null and (row.text.contains(str(int(pts))) if pts!=null else row.text.contains(Loc.t("ui.fusion.unrated"))),"展开第 %d 项实得分"%i)
	check(farm.insect_detail.find_child("detail_trait",true,false)==null,"融合虫没有特征字段")
	var flight_label: Label = farm.insect_detail.find_child("detail_flight",true,false)
	check(flight_label != null and flight_label.text==Loc.t("ui.insect_detail.flight_"+preview.plan.flight_tier),"详情展示收据飞行档")
	if not await press_button(farm.insect_detail,Loc.t("ui.fusion.sources")): return
	var sources: VBoxContainer=farm.insect_detail.find_child("FusionSources",true,false)
	check(sources.visible and sources.get_child_count()==preview.plan.parts.values().filter(func(p):return p.source!=null).size(),"展开所有已装部件来源")
	await hold(18)
	await frame_sample("04_detail")
	check(farm.session.save_game(file).ok,"保存融合后的游戏")
	farm.InsectDetail.close(farm)
	await hold(4)
	# 换一个会话并清掉派生的绘制缓存，确保读回必须根据磁盘上的部件重建。
	for key in farm._fusion_handles: farm.InsectDetail.InsectRig.memory_layouts.erase(key)
	farm._fusion_handles.clear()
	farm.session=Session.new()
	farm.session.configure_map("clear_farm")
	# 和手账读档走同一个确认与载入画面。
	farm.set_process(false)
	farm.request_load(file)
	await hold(15)
	if not await press_button(farm.modal,Loc.t("ui.confirm.yes")): return
	await hold(5)
	check(farm.session.ledger!=null and farm.current_save==file,"正式读档成功")
	if movie: farm.set_process(true)
	farm.insect_look_due=false
	farm.key_help_until=0
	farm.focused=true
	await hold(12)
	farm.mouse_target=false
	farm.context_action()
	await hold(9)
	var restored: Dictionary=farm.session.fusion_information(uid)
	if restored.is_empty(): check(false,"重新读档能找到融合新虫"); return
	if not await press_button(farm.modal,restored.name): return
	await hold(18)
	check(layout==s.Ledger._encode(farm.insect_detail.get_meta("stage").rig.layout),"新会话重建的画面布局与预览完全一致")
	if not await press_button(farm.insect_detail,Loc.t("ui.fusion.sources")): return
	await hold(16)
	await frame_sample("05_restored")
	farm.InsectDetail.close(farm)
	await hold(8)
	if not await press_button(farm.modal,Loc.t("ui.fusion.book")): return
	await hold(22)
	var book: Array=farm.state.fusion_book
	check(book.size()==1 and int(book[0].best)==int(preview.score.total),"图鉴实录和协调度最高分")
	await frame_sample("06_book")
	farm.set_process(false)
	var audio=root.get_node_or_null("Audio")
	if audio!=null: audio.stop_all()
	await hold(8)
	farm.free()
	if is_instance_valid(pointer): pointer.get_parent().free()
	await process_frame

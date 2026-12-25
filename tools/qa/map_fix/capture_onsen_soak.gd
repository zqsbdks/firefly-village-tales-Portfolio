extends SceneTree
## 汤屋泡汤截图（2026-11-16 地图修复）：进男汤、女汤，把在这几个点泡汤的村民放到点上、姿势设成泡汤，截图看是不是泡在池水里。
## 村民位置平时由界面每 0.25 秒按日程设，这里停掉界面帧处理后手动摆（画法同游戏）。日程是否真的走到这些点由 clear_farm_villagers 查。
## Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720 -s res://tools/qa/map_fix/capture_onsen_soak.gd -- [out=<目录>]
const TileMaps = preload("res://runtime/tile_maps.gd")
const SHOTS := [["room_onsen_men", {"npc.kuze_moriichi": "男汤·2", "npc.asakura_masaomi": "男汤·1", "npc.hayase_seiichi": "男汤·5"}],
	["room_onsen_women", {"npc.oribe_saya": "女汤·5", "npc.hayase_azusa": "女汤·6", "npc.kuze_kozumi": "女汤·3"}]]
var farm
var out_dir := "res://.test_runs/map_fix/onsen_shots/"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_run")


func _run() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://qa_onsen_soak/"
	root.add_child(farm)
	await process_frame
	farm.start_new_game()
	farm._close_modal()
	for shot in SHOTS:
		var map: String = shot[0]
		var pts: Dictionary = TileMaps.facts(map).points
		var pos := Vector2(8.5, 14.9) * 16.0
		farm.set_process(true)
		farm.set_physics_process(true)
		farm.session._area = map
		farm.session.player_position = pos
		farm._arrive({"ok": true, "area": map, "position": pos})
		farm.story_check = false
		farm._close_modal()
		for i in 20: await process_frame
		farm.set_process(false)
		farm.set_physics_process(false)
		for id in shot[1]:
			var node = farm.npc_nodes.get(id)
			if node == null: continue
			node.position = Vector2(pts[shot[1][id]]).round()
			node.stance = "soak"
			node.z_index = 1  # 同 farm.gd _update_npcs：泡汤画在池子上一层
			node.face = ""
			node.visible = true
			farm._hold(node, map)
			node.queue_redraw()
			print("SOAK ", map, " ", id, " → ", shot[1][id], " ", node.position, " 水面格 ", Vector2i((node.position / 16.0).floor()), " 可见 ", node.is_visible_in_tree(), " 父 ", node.get_parent().name, " 全局 ", node.global_position, " 主角全局 ", farm.player.global_position)
		if is_instance_valid(farm.tip_panel): farm.tip_panel.visible = false
		for i in 12: await process_frame
		for id in shot[1]:
			var nd = farm.npc_nodes.get(id)
			if nd != null: print("DBG ", id, " mod ", nd.modulate, " self ", nd.self_modulate, " z ", nd.z_index, " 父可见 ", nd.get_parent().is_visible_in_tree(), " 父mod ", nd.get_parent().modulate, " 祖 ", nd.get_parent().get_parent().name, " walk ", nd._walk != null, " pose ", nd._pose_sheet != null, " 可见 ", nd.visible)
		var img := root.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(out_dir.path_join(map + ".png")))
		print("SOAK 截图 ", map)
		# 再站到北边露天岩汤那头拍一张（镜头跟人）
		farm.player.position = Vector2(12.5, 4.9) * 16.0
		farm.session.player_position = farm.player.position
		for i in 12:
			farm._update_camera()
			await process_frame
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(map + "_露天.png")))
		print("SOAK 截图 ", map, " 露天")
	quit()

extends SceneTree
## 固定大障碍实景截图（2026-11-16 工具五级每级一样新东西）：正式界面开新档、上午十点，逐处站到每块大障碍跟前截一张，
## 再把对应工具升满级打开，走进角落站在旧宝箱前截一张“打开后”。1920×1080，存到 reports/big_obstacles_20261117/。
## 用法：Godot_v4.6.3-stable_win64_console.exe --path . --position -6000,-6000 -s res://tools/qa/big_obstacles/capture_big_obstacles.gd
##   （要窗口渲染，不能加 --headless；新目录先 --import）。可传 -- --out <目录> 改存放处。
const World = preload("res://runtime/clear_world.gd")
const WorldObjects = preload("res://runtime/world_objects.gd")
const AREAS := ["cicada_forest", "cedar_forest", "aoba_gorge", "misake", "star_crater"]
var out := "res://reports/big_obstacles_20261117/"
var farm


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--out")
	if i >= 0 and i + 1 < args.size(): out = args[i + 1].trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	call_deferred("_start")


func _start() -> void:
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://big_obstacles_shot_%d/" % OS.get_process_id()
	root.add_child(farm)
	for i in 10: await process_frame
	root.size = Vector2i(1920, 1080)
	for i in 5: await process_frame
	farm.start_new_game()
	farm._close_modal()
	farm.session.advance_time(240.0)
	farm._sync_view(true)
	farm.set_process(false)
	for area in AREAS:
		for b in World.big_obstacles(area):
			var name := str(b.id).replace("|", "_")
			# 挡住：站在入口前，镜头看着整个小角落
			await _go(area, World.big_foot(b) + Vector2(0, 30))
			await _shot("%s_%s_挡住.png" % [name, b.kind])
			# 打开：对应工具升满级，打到开
			var tool: String = WorldObjects.tools(str(b.kind))[0]
			await _go(area, World.big_foot(b) + Vector2(0, 12))
			var doc = JSON.parse_string(farm.session.ledger.to_json())
			doc.state.domains.game.production.tools[tool] = 4
			var candidate = farm.session._ledger(); candidate.load_json(JSON.stringify(doc)); farm.session.ledger = candidate
			for k in 6:
				var r: Dictionary = farm.session.command("big_hit", {"id": str(b.id), "tool_id": tool})
				if not r.get("ok", false) or r.get("result", {}).get("big", {}).get("cleared", false): break
			farm.session.pick_ground_drops()
			farm._sync_view(true)
			# 打开后：走进角落，站在宝箱前
			var lay = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % area))
			var st: Array = lay.big_obstacles[0].chest.stand
			await _go(area, Vector2(int(st[0]), int(st[1])) * 16.0 + Vector2(8, 8))
			await _shot("%s_%s_打开后.png" % [name, b.kind])
	print("SHOT done")
	quit()


func _go(area: String, at: Vector2) -> void:
	farm.session._area = area
	farm.session.set_player_position(at)
	farm._arrive({"ok": true})
	farm.player.position = at
	farm._update_camera()
	await create_timer(0.6).timeout


func _shot(name: String) -> void:
	farm._sync_view(true)
	farm._update_camera()
	farm.hud.queue_redraw()
	for i in 6: await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out + name))
	print("SHOT ", out + name)

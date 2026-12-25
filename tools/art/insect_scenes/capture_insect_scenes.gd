extends SceneTree
## 捉虫近景检查截图（2026-11-10）：不进游戏，直接打开落叶堆、朽木、树洞三种近景，各截两张（盖着的、拨开露出虫的），存 .test_runs/ins_capture/。
## Godot_console --path . --resolution 1280x720 --script res://tools/art/insect_scenes/capture_insect_scenes.gd [-- autumn]
## 图没到齐时截到的是色块；切图（prepare_insect_scenes.gd）、导入后再跑一次看位置和大小，要调就改 investigate_view.gd 的 SCENE 表。
## 加 autumn 截秋天的落叶堆（红黄落叶那套）。虫子这里只画成小黑点（没接素材登记表）。
const View = preload("res://ui/clear_farm/investigate_view.gd")
const OUT := "res://.test_runs/ins_capture/"


class StubSession:
	func investigation_advance(_delta): return {}
	func investigation_cancel(): pass


## 近景只向农场画面要这几样：发命令、提示、刷新、季节。
class StubFarm extends Node:
	var _art_loaded := false
	var session := StubSession.new()
	var season := "summer"
	func _command(_action, _args = {}): return {"ok": false}
	func tell(_text): pass
	func _sync_view(): pass
	func _art_season(): return season


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# 和游戏里一样按 640×360 的界面坐标放大到窗口
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var farm := StubFarm.new()
	farm.season = "autumn" if OS.get_cmdline_user_args().has("autumn") else "summer"
	root.add_child(farm)
	for kind in ["leaves", "log", "hollow"]:
		for shot in ["covered", "open"]:
			var view = View.new()
			view.setup(farm, kind, "capture")
			root.add_child(view)
			view.elapsed = 1.0  # 跳过打开时的推近淡入
			if shot == "open":
				# 和真玩时一样拨开：朽木挪开 95（判定 90），每一把落叶、每块盖片往外挪 50 以上（判定 45）
				view.stone_offset = Vector2(88, -36)
				for i in view.clumps.size():
					var side := signf(view.clumps[i].base.x) if absf(view.clumps[i].base.x) > 1.0 else (-1.0 if i % 2 == 0 else 1.0)
					view.clumps[i].offset = Vector2(side * 62, -8 + i * 3)
				view.insect_name = "虫子"
				view.insect_at = Vector2(-12, 6)
				view.state = "revealed"
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw
			var file := OUT + "%s_%s_%s.png" % [kind, shot, farm.season]
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(file))
			print("INSECT_CAPTURE " + file)
			view.queue_free()
			await process_frame
	quit()

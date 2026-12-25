extends SceneTree
## 创建人物页截图（2026-11-22）：四种窗口大小（1280×720、1600×900、1920×1080、2560×1440）下，男、女主角各截两张——
## 原来的像素版小人、高清图小人（ui/clear_farm/hero_preview.gd 的 use_hd 开关）。小人都停在走路第 0 帧，两版同一帧好对比。
## 文件名：创建页_<宽>x<高>_<男|女>_<像素版|高清>.png；同时打印小人在屏幕上是游戏原图的几倍，小人控件的屏幕位置写进 rects.json。
## 用法：Godot_console --path . --position -6000,-6000 --script res://tools/art/characters/capture_create_page.gd -- out=<目录> [sizes=1280x720,1920x1080]
const HeroPreview = preload("res://ui/clear_farm/hero_preview.gd")

var farm
var out_dir := "res://.test_runs/create_page/"
var sizes := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var rects := {}  ## 每张截图里小人控件在屏幕上的位置 [x, y, 宽, 高]，写进 rects.json，拼对比图时按它裁


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		if a.begins_with("sizes="):
			sizes = []
			for s in a.substr(6).split(","):
				sizes.append(Vector2i(int(s.get_slice("x", 0)), int(s.get_slice("x", 1))))
	call_deferred("_start")


func _save(name: String) -> void:
	var path := out_dir.path_join(name + ".png")
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("存 ", path)


func _start() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	root.size = sizes[0]
	for i in 3: await process_frame
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://create_page_shot/"
	root.add_child(farm)
	for i in 10: await process_frame
	farm.guide.enabled = false
	for size in sizes:
		root.size = size
		for i in 10: await process_frame
		for hd in [false, true]:
			HeroPreview.use_hd = hd
			for g in ["male", "female"]:
				farm.create_gender = g
				farm.create_look = {}
				farm.show_create_character()
				for i in 100: await process_frame  # 等本子翻开的动画停稳
				var fig = farm.create_preview
				fig.set_process(false)
				fig.phase = 0.0
				fig.queue_redraw()
				for i in 4: await process_frame
				var xf: Transform2D = fig.get_viewport().get_final_transform() * fig.get_global_transform_with_canvas()
				var px: float = xf.get_scale().x
				var name := "创建页_%dx%d_%s_%s" % [size.x, size.y, "女" if g == "female" else "男", "高清" if hd else "像素版"]
				var at: Vector2 = xf * Vector2.ZERO
				rects[name] = [at.x, at.y, fig.size.x * px, fig.size.y * px]
				print("%dx%d %s %s：小人是游戏原图的 %.2f 倍" % [size.x, size.y, g, "高清" if hd else "像素版", fig.zoom / 4.0 * px])
				_save(name)
	HeroPreview.use_hd = true
	var jp := out_dir.path_join("rects.json")
	var f := FileAccess.open(ProjectSettings.globalize_path(jp) if jp.begins_with("res://") else jp, FileAccess.WRITE)
	f.store_string(JSON.stringify(rects, " "))
	f.close()
	quit()

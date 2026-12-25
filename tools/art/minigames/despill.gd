extends SceneTree
## 去紫边（2026-11-08）：品红底抠图后，半透明的影子、白色光效边缘会留下品红色（影子发紫、白光发粉）。
## 只处理红、蓝都比绿高的像素（品红残留），减去红蓝共同高出绿的那部分；金、红、橙、蓝、绿色不受影响。原地改写。
## Godot_console --headless --path . --script res://tools/art/minigames/despill.gd -- <png 或目录> [更多…]（目录里只处理 .png）

func _initialize() -> void:
	var n := 0
	for arg in OS.get_cmdline_user_args():
		var path: String = ProjectSettings.globalize_path(arg) if arg.begins_with("res://") else arg
		if DirAccess.dir_exists_absolute(path):
			for f in DirAccess.get_files_at(path):
				if f.ends_with(".png"):
					n += _fix(path.path_join(f))
		elif FileAccess.file_exists(path):
			n += _fix(path)
	print("DESPILL 改了 %d 张" % n)
	quit()


func _fix(path: String) -> int:
	var img := Image.load_from_file(path)
	img.convert(Image.FORMAT_RGBA8)
	var d := img.get_data()
	var changed := false
	for i in range(0, d.size(), 4):
		if d[i + 3] == 0:
			continue
		var excess := mini(d[i], d[i + 2]) - d[i + 1]
		if excess > 8:
			d[i] -= excess
			d[i + 2] -= excess
			changed = true
	if not changed:
		return 0
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)
	img.save_png(path)
	return 1

extends SceneTree
## 斗虫骨架布局检查（2026-11-10）：把 art_work/battle_art_20261110/process.py 写出的 *_rig.json 交给游戏里真正的骨架组件，
## 每个动作（含招式动作、翻倒换腹面图）都摆几帧，确认布局的字段、部件图都对得上、不报错。只读，不改文件。
## Godot_console --headless --path . --script res://tools/art/battle_art/check_rigs.gd -- <rig.json 或目录> [更多…]
const Rig = preload("res://ui/components/insect_rig.gd")
const RigMoves = preload("res://ui/battle/rig_moves.gd")
const BASE := ["idle", "crawl", "attack", "bite", "charge", "spit", "clamp", "flurry", "harden", "rest", "push", "hit", "fly", "flip", "toss",
	"on_back", "right", "struggle", "crouch", "leap", "dead", "lose", "power", "cast"]

func _initialize() -> void:
	var files := []
	for arg in OS.get_cmdline_user_args():
		var path: String = arg if arg.begins_with("res://") else ProjectSettings.localize_path(arg)
		if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)):
			for f in DirAccess.get_files_at(path):
				if f.ends_with("_rig.json"): files.append(path.path_join(f))
		else: files.append(path)
	var bad := 0
	var actions: Array = BASE.duplicate()
	for a in RigMoves.LENGTHS: actions.append(a)
	for file in files:
		var why := _check(file, actions)
		if why != "":
			bad += 1
			print("不行 %s：%s" % [file, why])
	print("骨架检查：%d 个布局，%d 个有问题，每个摆了 %d 种动作" % [files.size(), bad, actions.size()])
	quit(1 if bad > 0 else 0)


func _check(file: String, actions: Array) -> String:
	if not FileAccess.file_exists(file): return "找不到文件"
	var layout = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not (layout is Dictionary) or not layout.has("parts"): return "不是骨架布局"
	for key in ["thorax", "head", "abdomen"]:
		if not layout.parts.has(key): return "缺 %s" % key
	for key in layout.get("legs", ["leg_front", "leg_mid", "leg_hind"]):
		if not layout.parts.has(key): return "legs 里的 %s 没有部件" % key
	if layout.has("leg_base") and layout.leg_base.size() != layout.get("legs", []).size(): return "leg_base 和 legs 个数不一样"
	for key in layout.parts:
		var spec: Dictionary = layout.parts[key]
		if spec.has("file") and not FileAccess.file_exists(file.get_base_dir().path_join(str(spec.file))): return "部件图不在：%s" % str(spec.file)
	var rig = Rig.new()
	root.add_child(rig)
	rig.setup({"rig": file})
	for action in actions:
		for t in [0.0, 0.2, 0.5, 0.9]: rig.pose(str(action), float(t))
	rig.queue_free()
	return ""

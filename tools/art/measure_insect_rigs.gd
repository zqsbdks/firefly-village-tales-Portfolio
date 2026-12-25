extends SceneTree
## 量每只虫的骨架（2026-11-11 斗虫会话）：身体长、静止姿态整只外框（含腿、触角、尾须），外框最长边是身体长的几倍，
## 以及按 ui/components/insect_fit.gd 的规则画出来时身体和外框各是普通虫的几成。OUTLINE_REF（普通虫的倍数）取这里的中位数。
## 用法：Godot --headless --path . -s res://tools/art/measure_insect_rigs.gd
const InsectRig = preload("res://ui/components/insect_rig.gd")
const Motion = preload("res://ui/components/insect_motion.gd")
const Fit = preload("res://ui/components/insect_fit.gd")
const Session = preload("res://runtime/game_session.gd")

func _initialize() -> void: call_deferred("go")

func go() -> void:
	var s = Session.new(); s.configure_map("clear_farm")
	var items: Dictionary = preload("res://runtime/game_config.gd").Catalog.doc().get("items", {})
	var rows := []
	for id in s.InsectLife.species():
		var m = s.InsectLife.metadata(id)
		if not m.get("adult", false): continue
		var rel := str(items.get(str(id), {}).get("rig", ""))
		if rel == "" or not FileAccess.file_exists("res://" + rel):
			print("没有骨架：", m.get("name", id)); continue
		var rig = InsectRig.new(); root.add_child(rig)
		var look := {"rig": "res://" + rel}
		var kind := Motion.kind_for(str(m.get("name", "")))
		if kind != "": look["motion"] = kind
		rig.setup(look)
		var body: float = rig.body_length()
		var k: float = Fit.factor(rig)
		rows.append([Fit.longest(rig) / body, str(m.get("name", id)), body, Fit.longest(rig), float(s.Config.insect_size(str(m.get("name", "")))), k, k * Fit.longest(rig) / body / Fit.OUTLINE_REF])
		rig.queue_free()
	rows.sort_custom(func(a, b): return a[0] < b[0])
	print("外框是身长的几倍 · 名字 · 身长 · 外框最长边 · 体型 · 身体画成按身长算的几成 · 整只是普通虫的几倍")
	for r in rows: print("%.2f\t%s\t%.0f\t%.0f\t%.2f\t%.2f\t%.2f" % r)
	print("中位数 %.2f（insect_fit.gd 的 OUTLINE_REF 现在是 %.2f），共 %d 只" % [rows[rows.size() / 2][0], Fit.OUTLINE_REF, rows.size()])
	quit(0)

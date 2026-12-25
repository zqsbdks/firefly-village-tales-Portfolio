extends SceneTree
## 融合特征的数据契约与容易串到错误器官的例子。
var checks := 0
var failures := 0


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(124))
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func table(path: String, field: String) -> Variant:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		return data.get(field)
	return null


func run() -> void:
	var roster = table("res://docs/gameplay/虫子名单_v3.json", "insects")
	var atlas = table("res://config/insect_fusion_parts.json", "species")
	var signatures = table("res://config/insect_fusion_signatures.json", "species")
	check(roster is Array and atlas is Dictionary and signatures is Dictionary, "三份输入可读")
	if failures == 0:
		check(roster.size() == 100 and signatures.size() == 100, "完整虫种数")
		for insect in roster:
			var id: String = "insect_v3_" + insect.no
			var entries = signatures.get(id)
			check(entries is Array and atlas.has(id), id + " 有独立记录")
			if entries is not Array or not atlas.has(id):
				continue
			var descriptions := []
			for entry in entries:
				descriptions.append(entry["说明"])
				var note: String = entry.get("note", "")
				check(entry.how in ["auto", "manual"] and (entry.how != "manual" or not note.is_empty()), id + " 来源")
				check(not entry.slots.is_empty() or (entry.how == "manual" and note.contains("不参与")), id + " 参与判据")
				for slot in entry.slots:
					var native = atlas[id].slots.get(slot, {}).get("native")
					var pieces: Array = atlas[id].plugs.get(native, {}).get("pieces", [])
					check(not pieces.is_empty() and pieces.all(func(p): return atlas[id].pieces.has(p)), id + " 实有部件 " + slot)
			check(descriptions == insect.parts, id + " 名单原文和顺序")
		# 示例锚定供体插槽的语义；多足按运行时原生足枚举。
		for sample in [["001", 0, ["H"]], ["001", 1, ["C"]], ["003", 0, ["head"]],
				["030", 0, ["W1", "W2"]], ["030", 1, []], ["034", 1, ["W2"]],
				["040", 0, ["W1"]], ["060", 0, ["L1"]], ["087", 0, ["body"]], ["087", 1, ["T"]]]:
			var entries: Array = signatures.get("insect_v3_" + str(sample[0]), [])
			check(entries.size() > sample[1] and entries[sample[1]].slots == sample[2], "特征归属 " + str(sample))
		for no in ["088", "089"]:
			var id: String = "insect_v3_" + no
			var legs: Array = atlas[id].slots.keys().filter(func(s): return s.begins_with("L") and atlas[id].slots[s].native != null)
			var entries: Array = signatures.get(id, [])
			check(not legs.is_empty() and not entries.is_empty() and entries.back().slots.size() == legs.size()
					and legs.all(func(s): return s in entries.back().slots), id + " 含全部真实足位")
	print("Insect fusion signatures: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

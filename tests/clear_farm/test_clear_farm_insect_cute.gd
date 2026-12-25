extends SceneTree
## 虫子可爱版（2026-11-12，docs/gameplay/虫子可爱版.md）：画风开关（InsectLook，玩家体验会话做的）切到可爱版时，
## 画了可爱版的虫，骨架（斗虫、捉虫近景）和图标、图鉴图、地图小图都换成可爱版；还没画的照旧写实版；切回写实版全部恢复。
## 可爱版分批画：assets/items/insect_parts_v3_cute/ 里有几种就查几种，每种骨架引用的图、三种尺寸的图都要在。
const FixedSession = preload("res://tests/support/deterministic_session.gd")
const InsectLook = preload("res://ui/components/insect_look.gd")
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	# 可爱版有哪几种：按目录里的骨架 JSON 数。
	var cute_nos := []
	for f in DirAccess.get_files_at("res://assets/items/insect_parts_v3_cute"):
		if f.ends_with("_rig.json"): cute_nos.append(f.trim_prefix("insect_v3_").trim_suffix("_rig.json"))
	check(cute_nos.size() >= 4, "some insects already have a cute version (%d)" % cute_nos.size())
	for no in cute_nos:
		var rig: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/items/insect_parts_v3_cute/insect_v3_%s_rig.json" % no))
		var missing := []
		for part in rig.get("parts", {}).values():
			if part is Dictionary and part.has("file") and not ResourceLoader.exists("res://assets/items/insect_parts_v3_cute/" + str(part.file)): missing.append(str(part.file))
		for use in ["icon", "codex", "map"]:
			if not ResourceLoader.exists("res://assets/items/insect_v3_cute/insect_v3_%s_%s.png" % [no, use]): missing.append(use)
		check(missing.is_empty(), "cute %s has every picture its rig and item need: %s" % [no, missing])
	var farm = preload("res://ui/clear_farm/farm.gd").new()
	farm.session = FixedSession.new()
	farm.session.fixture_seed = "insect_cute"
	farm.session.quiet = true
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.save_root = "user://insect_cute_test/"
	check(farm.start_new_game().get("ok", false), "new game")
	farm.story_check = false
	var icon_path = func(name: String) -> String:
		return str(farm._art_visual(farm._art_id_by_name(name, "insect"), {"usage": "icon"}).get("variant", {}).get("path", ""))
	InsectLook.enabled = true  # 可爱版暂停（2026-11-22）：这里照样试取图规则
	InsectLook.set_look("real")
	check("/insect_parts_v3/" in farm._own_rig("跳蛛") and "/insect_v3/" in icon_path.call("跳蛛"), "realistic look: the jumping spider is drawn realistic")
	InsectLook.set_look("cute")
	check("/insect_parts_v3_cute/" in farm._own_rig("跳蛛") and "/insect_v3_cute/" in icon_path.call("跳蛛"), "cute look: the jumping spider's rig and icon switch to the cute ones")
	check("/insect_parts_v3/" in farm._own_rig("独角仙") and "/insect_v3/" in icon_path.call("独角仙"), "an insect without a cute version yet stays realistic")
	check("/insect_parts_v3_cute/" in farm._battle_rig("跳蛛（异色）"), "battles use the cute rig too (shiny names included)")
	# 换画风时打开着的虫箱马上重画。
	var Life = farm.session.InsectLife
	var bug: Dictionary = Life.generated("cute_test", Life.Catalog.species_id("跳蛛"), "cute|跳蛛")
	bug.merge({"name": "跳蛛", "fed_today": false, "skill_names": [], "in_bag": false, "mark_names": []}, true)
	farm.state["insects"] = [bug]
	farm.show_insects()
	var before = farm.modal
	InsectLook.set_look("real")
	check(is_instance_valid(farm.modal) and str(farm.modal_kind) == "insects", "switching the look while the box is open keeps it open, redrawn")
	check("/insect_v3/" in icon_path.call("跳蛛"), "and back to realistic pictures")
	farm.queue_free()
	await process_frame
	print("Clear farm insect cute: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

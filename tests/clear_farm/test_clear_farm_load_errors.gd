extends SceneTree
## 读档失败时界面给玩家看的话（2026-11-11 找 bug）：会话带了中文说明（旧版本存档“请开新档”）就显示那句，
## 不显示错误码。夹具：真实日结存档的版本号改成旧的。
const Session = preload("res://runtime/game_session.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const Guard = preload("res://runtime/save_guard.gd")
var checks := 0
var failures := 0
var temp_root := "user://load_errors_test_%d" % OS.get_process_id()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func _initialize() -> void: call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	var path := temp_root + "/farm_1.json"
	var s = Session.new()
	check(s.configure_map("clear_farm").get("ok", false), "configure clear map")
	s.autosave_path = path
	check(s.new_game().get("ok", false), "new clear farm")
	s._area = "farm"
	s.set_player_position(Map.SPAWN)
	check(s.command("sleep").get("ok", false), "day end saves")
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	envelope.version = Guard.CLEAR_SAVE_VERSION - 1
	var old := temp_root + "/old_version.json"
	var f := FileAccess.open(old, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
	var farm = preload("res://ui/clear_farm/farm.gd").new()
	root.add_child(farm)
	farm.set_process(false)
	await process_frame
	var result: Dictionary = farm._load_save(old)
	check(not result.get("ok", true) and str(result.get("error", "")) == "unsupported_save_version" and not farm.started, "an old-version save is refused and the game does not start")
	check("请开新档" in str(farm.message), "the player is told to start a new save: " + str(farm.message))
	check(not "unsupported_save_version" in str(farm.message), "the message is not a raw error code: " + str(farm.message))
	farm.queue_free()
	await process_frame
	Guard.remove_backups(path)
	for name in ["farm_1.json", "old_version.json"]:
		if FileAccess.file_exists(temp_root.path_join(name)): DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_root.path_join(name)))
	for empty in [temp_root.path_join("backups"), temp_root]:
		if DirAccess.dir_exists_absolute(empty): DirAccess.remove_absolute(ProjectSettings.globalize_path(empty))
	print("Clear farm load errors: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

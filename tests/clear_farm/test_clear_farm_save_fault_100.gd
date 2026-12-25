extends SceneTree
## Q11：在运行器隔离的 user:// 下随机注入故障，走正式读档、手账确认和日结。
const Session = preload("res://tests/support/deterministic_session.gd")
const Guard = preload("res://runtime/save_guard.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const Loc = preload("res://runtime/localization.gd")
const SEED := 20261118
const ROUNDS := 100
const FAULTS := [
	"power_tmp", "write_full", "verify", "replace", "open_tmp", "backup_write", "rotation_tmp",
	"truncated", "bad_json", "checksum", "missing", "missing_migration", "newest_bad", "all_bad", "bad_payload",
	"old_version", "new_version", "invalid_version", "map_mismatch", "unknown_config",
	"migration_blocked", "migration_tmp", "restore_write", "restore_keep",
]

var test_root := "user://save_fault_%d" % OS.get_process_id()
var farm
var other_path: String
var test_seat_id: String
var saves := {}
var payloads := {}
var migration_bytes: PackedByteArray
var migration_payload: String
var checks := 0
var failures := 0
var context := "fixture"


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		push_error("save fault suite exceeded 300 seconds: " + context)
		quit(1)
	)
	call_deferred("_run")


func check(value: bool, message: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		push_error("%s: %s" % [context, message])
	return value


func _write(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not check(file != null, "open injection file " + path): return false
	file.store_buffer(bytes)
	file.close()
	return check(FileAccess.get_file_as_bytes(path) == bytes, "write and verify injection file " + path)


func _mkdir(path: String) -> bool:
	return check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path)) == OK, "create " + path)


func _remove(path: String) -> void:
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "remove injected obstruction or file " + path)


func _sleep(session) -> Dictionary:
	session._area = "farm"
	session.set_player_position(Map.SPAWN)
	return session.command("sleep")


func _day(path: String) -> int:
	var env := Guard.read_envelope(path)
	return Guard.game_day(env.doc) if env.ok else 0


func _fixture() -> bool:
	var path := test_root.path_join("fixture/farm_1.json")
	other_path = path.get_base_dir().path_join("farm_2.json")
	if not _mkdir(path.get_base_dir()): return false
	var session := Session.new()
	session.quiet = true
	if not check(session.configure_map("clear_farm").ok, "configure farm"): return false
	session.autosave_path = other_path
	if not check(session.new_game({"name":"小夏","farm":"另一份农场"}).ok and _sleep(session).ok, "save a distinct farm"): return false
	session.autosave_path = path
	if not check(session.new_game({"name":"小满","farm":"星野农场","gender":"female"}).ok, "new farm"): return false
	# 夹具只加 3 个作物。第 3 天真实出货，日结的钱、库存、结算回执都经正式命令生成。
	var doc: Dictionary = JSON.parse_string(session.ledger.to_json())
	doc.state.slots.append({"id":"turnip","quality":0,"quantity":3})
	var candidate = session._ledger()
	var prepared: Dictionary = candidate.load_json(JSON.stringify(doc))
	if not check(prepared.ok, "seed fixture backpack: " + str(prepared)): return false
	session.ledger = candidate
	for day in range(2, 6):
		if day == 4:
			var money := int(session.ledger.resource_snapshot().money)
			session.set_player_position(Map.site_position("shipping_bin") + Vector2(0,14))
			var shipped: Dictionary = session.command("ship", {"item_id":"turnip","quality":0,"quantity":2})
			if not check(shipped.ok, "ship two crops through the game command: " + str(shipped)): return false
			if not check(_sleep(session).ok and int(session.ledger.resource_snapshot().money) > money and session._quantity("turnip") == 1, "settle shipment once"): return false
		elif not check(_sleep(session).ok, "create day %d fixture" % day): return false
		var env := Guard.read_envelope(path)
		if not check(env.ok and Guard.game_day(env.doc) == day, "fixture persisted day %d" % day): return false
		saves[day] = FileAccess.get_file_as_bytes(path)
		payloads[day] = env.doc.payload
	# 以一次无故障升级作为对照，校验尝试重来后账本完全一致。
	var old: Dictionary = JSON.parse_string(saves[4].get_string_from_utf8())
	old.config_hash = Session.PRIOR_CLEAR_FINGERPRINTS.back()
	migration_bytes = JSON.stringify(old).to_utf8_buffer()
	var migration_path := path.get_base_dir().path_join("migration.json")
	if not _write(migration_path, migration_bytes): return false
	var migrated := session.load_game(migration_path)
	if not check(migrated.ok and migrated.migration_backup != "", "the prior-fingerprint control migrates: " + str(migrated)): return false
	migration_payload = session.ledger.to_json()
	return true


func _run() -> void:
	Loc.set_language("zh")
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = test_root.path_join("init") + "/"
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	# 正式场景打开开局杂物后再建基准档，确保对照与恢复使用同一地图规则。
	if not _fixture():
		quit(1)
		return
	var seats: Array = farm.session.seats("bug_tower_2f")
	if not check(not seats.is_empty(), "fixture has a real seat for checking session-only state"):
		quit(1)
		return
	test_seat_id = seats[0].id

	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	# 先不放回抽到每种故障，再有放回抽取；用同一随机源选截断位置。
	var bag := FAULTS.duplicate()
	var counts := {}
	for fault in FAULTS: counts[fault] = [0, 0]
	var other_bytes := FileAccess.get_file_as_bytes(other_path)
	for round in range(1, ROUNDS + 1):
		var fault: String = bag.pop_at(rng.randi_range(0,bag.size()-1)) if not bag.is_empty() else FAULTS[rng.randi_range(0,FAULTS.size()-1)]
		context = "round %03d %s" % [round, fault]
		var prior := failures
		_trial(round, fault, rng)
		check(FileAccess.get_file_as_bytes(other_path) == other_bytes, "a different farm stays byte-for-byte unchanged")
		counts[fault][0] += 1
		if failures == prior: counts[fault][1] += 1
		print("SAVE_FAULT_ROUND %03d %s %s" % [round, fault, "PASS" if failures == prior else "FAIL"])
		await process_frame
	farm.queue_free()
	await process_frame
	var passed := 0
	for fault in FAULTS:
		passed += int(counts[fault][1])
		print("SAVE_FAULT_CASE %s rounds=%d passed=%d" % [fault, counts[fault][0], counts[fault][1]])
	print("Save fault seed=%d rounds=%d passed=%d checks=%d failures=%d" % [SEED, ROUNDS, passed, checks, failures])
	quit(1 if failures else 0)


func _trial(round: int, fault: String, rng: RandomNumberGenerator) -> void:
	farm.save_root = test_root.path_join("%03d" % round) + "/"
	var path: String = farm.save_root + "farm_1.json"
	var dir := Guard.backup_dir(path)
	var latest := dir.path_join("day_1.json")
	var older := dir.path_join("day_2.json")
	if not (_mkdir(dir) and _write(path, saves[4]) and _write(latest, saves[3]) and _write(older, saves[2])): return
	farm._close_modal()
	farm.started = false
	var session = farm.session
	if not check(session.load_game(other_path).ok, "prime current session with a different farm"): return
	session.autosave_path = other_path
	var other: String = session.ledger.to_json()
	if not check(session.take_seat("test_sitter",test_seat_id).ok, "seat a test occupant"): return
	var occupied: Dictionary = session._seated.duplicate(true)

	if fault in ["write_full", "verify", "replace", "open_tmp", "backup_write"]:
		_write_failure(path, fault)
		return

	var status := "damaged"
	var error := "save_damaged"
	var reason := ""
	var days := [3, 2]
	var loaded_day := 0
	var replace_error := ""
	var obstruction := ""
	var env: Dictionary = JSON.parse_string(saves[4].get_string_from_utf8())
	match fault:
		"power_tmp", "rotation_tmp":
			var scratch := path + ".tmp" if fault == "power_tmp" else dir.path_join("day_new.json")
			var bytes: PackedByteArray = saves[5].slice(0, rng.randi_range(32, saves[5].size() - 2)) if fault == "power_tmp" else saves[4]
			if not _write(scratch, bytes): return
			status = "ok"
			error = ""
			loaded_day = 4
		"truncated":
			if not _write(path, saves[4].slice(0,rng.randi_range(32,128))): return
		"bad_json":
			if not _write(path, ("X" + saves[4].get_string_from_utf8()).to_utf8_buffer()): return
		"checksum":
			env.checksum = "0".repeat(64)
			if not _write(path, JSON.stringify(env).to_utf8_buffer()): return
			error = "save_checksum"
		"missing", "missing_migration":
			_remove(path)
			status = "missing"
			error = "save_not_found"
			if fault == "missing_migration":
				_remove(latest)
				_remove(older)
				if not _write(dir.path_join("migrate_1.json"), migration_bytes): return
				days = [4]
			check(farm._new_save_path() == farm.save_root + "farm_2.json", "new game reserves a slot that still has backups")
			farm.show_load_menu()
			var button := _find("save_recover") as Button
			if not check(_find("save_farm_1") != null and button != null, "load book exposes a missing main with backups"): return
			button.pressed.emit()
			check(farm.modal_kind == "recovery", "the missing slot's load-book button opens recovery")
		"newest_bad", "all_bad":
			if not (_write(path, PackedByteArray()) and _write(latest, PackedByteArray([1]))): return
			days = [2]
			if fault == "all_bad":
				if not _write(older, PackedByteArray([2])): return
				days = []
		"bad_payload":
			env.payload = '{"config":{},"state":{"domains":[]}}'
			env.checksum = env.payload.sha256_text()
			if not _write(path, JSON.stringify(env).to_utf8_buffer()): return
			farm.show_load_menu()
			check(_find("save_recover") != null, "malformed inner values still expose the recovery action")
			status = "ok"
			error = "invalid_save_identity"
		"old_version", "new_version", "invalid_version", "map_mismatch", "unknown_config":
			status = "unsupported"
			days = []
			error = "unsupported_save_version"
			match fault:
				"old_version":
					env.version = Guard.CLEAR_SAVE_VERSION - rng.randi_range(1, 4)
					reason = "too_old"
				"new_version":
					env.version = Guard.CLEAR_SAVE_VERSION + rng.randi_range(1, 4)
					reason = "too_new"
				"invalid_version":
					env.version = "18"
					reason = "invalid"
				"map_mismatch":
					env.map_id = "different_map"
					error = "save_map_mismatch"
				"unknown_config":
					env.config_hash = "0".repeat(64)
					error = "save_version_or_config"
			if not _write(path, JSON.stringify(env).to_utf8_buffer()): return
		"migration_blocked", "migration_tmp":
			if not _write(path, migration_bytes): return
			var migrating := dir.path_join("migrate_new.json")
			status = "ok"
			if fault == "migration_blocked":
				obstruction = migrating + ".tmp"
				if not _mkdir(obstruction): return
				error = "migration_backup_failed"
			else:
				if not _write(migrating, migration_bytes.slice(0,128)): return
				error = ""
				loaded_day = 4
		"restore_write", "restore_keep":
			if not _write(path, "{".to_utf8_buffer()): return
			if fault == "restore_write":
				obstruction = path + ".tmp"
				replace_error = "save_open_failed"
			else:
				obstruction = dir.path_join("damaged_new.json.tmp")
			if not _mkdir(obstruction): return

	var had_main := FileAccess.file_exists(path)
	var original := FileAccess.get_file_as_bytes(path) if had_main else PackedByteArray()
	var latest_bytes := FileAccess.get_file_as_bytes(latest)
	var older_bytes := FileAccess.get_file_as_bytes(older)
	var rec: Dictionary = session.save_recovery(path)
	check(rec.status == status and rec.backups.map(func(b): return int(b.day)) == days, "unexpected recovery metadata: " + str(rec))
	if status != "ok":
		check(rec.error == error and rec.get("reason","") == reason and rec.message != "", "recovery provides the expected reason")
	check(session.ledger.to_json() == other and session._seated == occupied and session.autosave_path == other_path, "query is read-only")

	var result: Dictionary = farm._load_save(path)
	check(FileAccess.file_exists(path) == had_main and (not had_main or FileAccess.get_file_as_bytes(path) == original), "load never replaces main")
	if loaded_day > 0:
		if not check(result.ok and farm.started and farm.modal == null, "healthy main loads normally: " + str(result)): return
		if fault == "migration_tmp":
			check(result.get("migration_backup","") == dir.path_join("migrate_1.json") and FileAccess.get_file_as_bytes(dir.path_join("migrate_1.json")) == original, "migration retries and backs up the exact original")
	else:
		if not check(not result.ok and not farm.started, "load refusal stays at title: " + str(result)): return
		check(result.error == error, "official load returns the exact failure: " + str(result))
		check(session.ledger.to_json() == other and session._seated == occupied and session.autosave_path == other_path, "failed load preserves other farm, including session-only seats")
		var diags := Guard.read_diagnostics(path)
		check(not diags.is_empty() and diags[-1].event == "load_failed" and diags[-1].status == status and diags[-1].backups_found == days.size(), "local load diagnostic carries status and candidate count")
		if status == "unsupported":
			check(result.get("reason","") == reason and farm.modal_kind == "load" and farm.message == rec.message, "unsupported save shows the reason and stays on the load page")
			var refused: Dictionary = session.recover_save(path, latest)
			check(not refused.ok and refused.error == error and FileAccess.get_file_as_bytes(path) == original and not FileAccess.file_exists(dir.path_join("damaged_1.json")), "direct recovery also rejects incompatible main without writing")
		else:
			var cards := _find("recovery_cards")
			var restore := _find("recovery_restore") as Button
			if not check(farm.modal_kind == "recovery" and cards != null and restore != null, "load failure opens restoration book"): return
			if days.is_empty():
				check(restore.disabled and cards.get_child_count() == 1 and cards.get_child(0) is Label, "no valid backup: show explanation, disable restore")
				var refused: Dictionary = session.recover_save(path, latest)
				check(not refused.ok and session.ledger.to_json() == other and FileAccess.get_file_as_bytes(path) == original, "a bad backup cannot replace main even when called directly")
			else:
				check(not restore.disabled and cards.get_child_count() == days.size() and _find("recovery_figure") != null, "book shows candidates, default preview and enabled restore")
				if fault == "migration_blocked":
					check(farm.message == Loc.t("err.migration_backup_failed"), "the UI explains why upgrading could not proceed")
					_remove(obstruction)
					result = farm._load_save(path)
					if check(result.ok and FileAccess.get_file_as_bytes(str(result.get("migration_backup",""))) == original, "unblocked upgrade keeps the original and reloads the newest checkpoint"):
						_continue(path, 4, migration_payload)
					return
				var selected: String = dir.path_join("migrate_1.json") if fault == "missing_migration" else (latest if days[0] == 3 else older)
				restore.pressed.emit()
				var yes := _find("ConfirmYes") as Button
				if not check(yes != null and farm.modal_kind == "confirm" and str(farm.modal_text.text).contains("春 %d 日" % days[0]), "confirmation shows selected backup date"): return
				yes.pressed.emit()
				diags = Guard.read_diagnostics(path)
				if fault == "restore_keep":
					check(not farm.started and farm.modal_kind == "recovery" and diags[-1].event == "recovery_failed" and diags[-1].error == "damaged_backup_failed", "refuse to restore without preserving damaged original")
					check(session.ledger.to_json() == other and FileAccess.get_file_as_bytes(path) == original, "failed preservation leaves session and bytes intact")
				else:
					loaded_day = days[0]
					check(farm.started and farm.current_save == path and diags[-1].event == "recovery_succeeded" and diags[-1].backup_file == selected.get_file(), "confirmed recovery uses most recent available backup")
					check(diags[-1].replaced == replace_error.is_empty(), "diagnostic records whether main was replaced")
					if fault == "restore_write":
						var retry: Dictionary = session.recover_save(path, selected)
						check(retry.ok and retry.day == loaded_day and not retry.replaced and retry.replace_error == replace_error, "replacement failure still returns the recovered day and precise write error")
					var restored_bytes: PackedByteArray = migration_bytes if fault == "missing_migration" else saves[loaded_day]
					check(FileAccess.get_file_as_bytes(path) == (restored_bytes if replace_error.is_empty() else original), "main is replaced only after successful writes")
					check((had_main and FileAccess.file_exists(dir.path_join("damaged_1.json")) and FileAccess.get_file_as_bytes(dir.path_join("damaged_1.json")) == original) or (not had_main and not FileAccess.file_exists(dir.path_join("damaged_1.json"))), "exact damaged bytes retained when main existed")
	if not obstruction.is_empty(): _remove(obstruction)
	check(FileAccess.get_file_as_bytes(latest) == latest_bytes and FileAccess.get_file_as_bytes(older) == older_bytes, "read/recovery preserves both daily backups")
	if fault == "restore_keep":
		var retried: Dictionary = farm._perform_save_recovery(path, latest)
		if check(retried.ok and retried.day == 3 and retried.replaced, "restore succeeds when preservation is available"): loaded_day = 3
	if loaded_day > 0:
		_continue(path, loaded_day, migration_payload if fault in ["missing_migration","migration_tmp"] else "")


func _find(node_name: String) -> Node:
	return farm.modal.find_child(node_name, true, false) if is_instance_valid(farm.modal) else null


func _write_failure(path: String, fault: String) -> void:
	var session = farm.session
	if not check(farm._load_save(path).ok, "load baseline before save injection"): return
	var before: String = session.ledger.to_json()
	var temporary := path + ".tmp"
	var requested := {"write_full":"write", "verify":"verify", "replace":"replace", "backup_write":"backup"}
	if fault == "open_tmp" and not _mkdir(temporary): return
	session._save_fault = requested.get(fault,"")
	var result: Dictionary = _sleep(session) if fault == "backup_write" else farm._command("sleep")
	session._save_fault = ""
	if fault == "open_tmp": _remove(temporary)
	var last_day := 4
	if fault == "backup_write":
		last_day = 5
		check(result.ok and session.last_save.backup_error == "backup_failed" and session.save_recovery(path).backups.map(func(b): return int(b.day)) == [3,2], "backup failure is reported and does not block the autosave")
	else:
		var expected: String = {"write_full":"save_write_failed","verify":"save_verify_failed","replace":"save_replace_failed","open_tmp":"save_open_failed"}[fault]
		check(not result.ok and result.error == expected and farm.message == farm._error_text(expected) and farm.message != Loc.t("errors.fallback"), "save refusal displays a specific error: " + str(result))
		check(session.ledger.to_json() == before and FileAccess.get_file_as_bytes(path) == saves[4], "failed day end preserves ledger and main bytes")
		if fault == "write_full":
			var partial := FileAccess.get_file_as_bytes(temporary)
			check(not partial.is_empty() and partial.size() < saves[5].size(), "simulated short write leaves actual partial temp file")
	farm._return_to_title()
	if check(farm._load_save(path).ok and farm.started, "last committed save reloads after save failure"): _continue(path, last_day)


func _continue(path: String, loaded_day: int, migrated_payload := "") -> void:
	var session = farm.session
	var checkpoint: String = payloads[loaded_day] if migrated_payload.is_empty() else migrated_payload
	if not check(session.ledger.to_json() == checkpoint and session.autosave_path == path, "full ledger equals selected checkpoint, including identity, inventory and rewards"): return
	var wallet: int = session.ledger.resource_snapshot().money
	var crop: int = session._quantity("turnip")
	if not check(_sleep(session).ok and _day(path) == loaded_day + 1, "next real day end saves back to original path"): return
	if not migrated_payload.is_empty():
		check(Guard.read_envelope(path).doc.config_hash == session._save_fingerprint(), "the next save uses the current fingerprint")
	check(session.ledger.resource_snapshot().money == wallet and session._quantity("turnip") == crop, "day end does not repeat shipment rewards")
	var expected: String = session.ledger.to_json()
	check(session.load_game(path).ok and session.ledger.to_json() == expected, "following day reloads with identical full ledger")

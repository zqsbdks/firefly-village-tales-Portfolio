extends SceneTree
## 存档保护（路线图 M0-02）：日结备份和轮换、写盘中途失败保住最后一份好档、损坏档从备份恢复、
## 迁移前备份、不支持的版本说清楚。日结都走真实的睡觉命令；坏档、旧指纹、旧版本号是测试里改写的夹具。
const Session = preload("res://runtime/game_session.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const Guard = preload("res://runtime/save_guard.gd")
var checks := 0
var failures := 0
var temp_root := "user://save_guard_test_%d" % OS.get_process_id()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func new_session(path: String):
	var s = Session.new()
	check(s.configure_map("clear_farm").get("ok", false), "configure clear map")
	s.autosave_path = path
	check(s.new_game().get("ok", false), "new clear farm")
	return s

func blank_session():
	var s = Session.new()
	s.configure_map("clear_farm")
	return s

func sleep(s) -> Dictionary:
	s._area = "farm"
	s.set_player_position(Map.SPAWN)
	return s.command("sleep")

func day_of(s) -> int:
	return int(JSON.parse_string(str(s.ledger.domain_snapshot(s.NS).clock)).state.day)

func file_day(path: String) -> int:
	var envelope = Guard.read_envelope(path)
	return Guard.game_day(envelope.doc) if envelope.ok else 0

func write_text(path: String, text: String) -> void:
	var file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func test_day_backups() -> void:
	var path = temp_root + "/days/farm_1.json"
	var s = new_session(path)
	check(sleep(s).get("ok", false), "first day end saves")
	var info = s.save_recovery(path)
	check(info.status == "ok" and info.day == 2 and info.backups.is_empty(), "first save has nothing earlier to back up: " + str(info))
	var first = FileAccess.get_file_as_bytes(path)
	check(sleep(s).get("ok", false), "second day end saves")
	info = s.save_recovery(path)
	check(info.day == 3 and info.backups.size() == 1 and info.backups[0].kind == "day" and info.backups[0].day == 2, "second day end keeps the previous good save as a day backup: " + str(info.backups))
	check(info.backups.size() == 1 and FileAccess.get_file_as_bytes(info.backups[0].path) == first, "day backup is the previous save byte for byte")
	check(info.backups.size() == 1 and s.last_save.backup == info.backups[0].path and s.last_save.backup_error == "", "last_save reports the backup for the UI")
	for i in 8: check(sleep(s).get("ok", false), "day end %d" % (i + 3))
	info = s.save_recovery(path)
	var days = info.backups.map(func(b): return int(b.day))
	check(info.day == 11 and days == [10, 9, 8, 7, 6, 5, 4], "rotation keeps the latest 7 day backups, newest first: " + str(days))
	var dir = Guard.backup_dir(path)
	check(file_day(dir + "/day_1.json") == 10 and file_day(dir + "/day_7.json") == 4 and not FileAccess.file_exists(dir + "/day_8.json"), "day_1 is the newest backup and the oldest beyond 7 are dropped")
	# 备份放在 backups/ 子目录，存档列表（只列存档目录里的文件）看不到；也不留临时文件。
	check(dir.begins_with(path.get_base_dir() + "/backups/") and not FileAccess.file_exists(path + ".tmp") and not FileAccess.file_exists(dir + "/day_new.json"), "backups live in their own folder and no temporary file is left")
	Guard.remove_backups(path)
	check(not DirAccess.dir_exists_absolute(Guard.backup_dir(path)) and FileAccess.file_exists(path), "deleting backups with a save removes the backup folder only")

func test_write_failures() -> void:
	var path = temp_root + "/faults/farm_1.json"
	var s = new_session(path)
	check(sleep(s).get("ok", false) and sleep(s).get("ok", false), "two good day ends")
	var good = FileAccess.get_file_as_bytes(path)
	var day = day_of(s)
	for fault in ["write", "verify", "replace"]:
		var before = s.ledger.to_json()
		s._save_fault = fault
		var result = sleep(s)
		s._save_fault = ""
		check(not result.get("ok", false), fault + " failure rejects the day end")
		check(s.ledger.to_json() == before and day_of(s) == day, fault + " failure leaves today unsettled")
		check(FileAccess.get_file_as_bytes(path) == good, fault + " failure leaves the last good save untouched")
		if fault == "write": check(FileAccess.get_file_as_bytes(path + ".tmp").size() < good.size(), "write failure stops halfway in the temporary file")
		check(blank_session().load_game(path).get("ok", false), fault + ": last good save still loads")
	var backups = s.save_recovery(path).backups.size()
	s._save_fault = "backup"
	var kept = sleep(s)
	s._save_fault = ""
	check(kept.get("ok", false) and day_of(s) == day + 1 and file_day(path) == day + 1, "a failed backup does not block the day end")
	check(s.last_save.backup_error == "backup_failed" and s.save_recovery(path).backups.size() == backups, "failed backup is reported and adds nothing")
	check(sleep(s).get("ok", false) and s.last_save.backup_error == "", "the next day end backs up again")
	var latest = s.save_recovery(path).backups
	check(not latest.is_empty() and latest[0].day == day + 1, "the newest backup is the save from before that day end")

func test_damaged_recovery() -> void:
	var path = temp_root + "/damaged/farm_1.json"
	var s = new_session(path)
	for i in 3: check(sleep(s).get("ok", false), "day end %d" % (i + 1))
	var text = FileAccess.get_file_as_string(path)
	# 断电截断：只剩前一半。
	write_text(path, text.left(text.length() / 2))
	var damaged = FileAccess.get_file_as_bytes(path)
	var before = s.ledger.to_json()
	check(not s.load_game(path).get("ok", false) and s.ledger.to_json() == before, "a damaged save is refused without touching the running game")
	var t = blank_session()
	var info = t.save_recovery(path)
	check(info.status == "damaged" and info.error == "save_damaged" and info.message != "", "truncated save is reported as damaged: " + str(info))
	check(info.backups.size() == 2 and info.backups[0].day == 3 and info.backups[1].day == 2 and info.backups[0].saved_at > 0, "recovery lists both day backups newest first with their days")
	check(t.recover_save(path, temp_root + "/elsewhere.json").get("error", "") == "backup_not_for_save", "only this save's own backups can restore it")
	if info.backups.size() < 2: return
	# 坏掉的备份不列出来，硬要恢复也读不进、当前会话不变。
	var broken = info.backups[1].path
	write_text(broken, "{\"version\":17")
	check(t.save_recovery(path).backups.size() == 1, "a damaged backup is not offered")
	check(not t.recover_save(path, broken).get("ok", false) and t.ledger == null, "restoring from a damaged backup changes nothing")
	var result = t.recover_save(path, info.backups[0].path)
	check(result.get("ok", false) and result.get("day", 0) == 3 and result.get("replaced", false), "restore from the latest day backup: " + str(result))
	check(t.ledger != null and day_of(t) == 3 and t.autosave_path == path, "restored game is on the backup's day and keeps saving to the original file")
	check(FileAccess.get_file_as_bytes(path) == FileAccess.get_file_as_bytes(info.backups[0].path), "original file is replaced by the backup")
	check(str(result.get("kept_damaged", "")) != "" and FileAccess.get_file_as_bytes(str(result.get("kept_damaged", ""))) == damaged, "damaged original is kept byte for byte")
	check(t.save_recovery(path).status == "ok", "the save reads fine after recovery")
	check(sleep(t).get("ok", false) and file_day(path) == 4, "play continues and the next day end saves to the original file")
	# 正文被改、校验和对不上。
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	envelope.checksum = "0".repeat(64)
	write_text(path, JSON.stringify(envelope))
	check(blank_session().load_game(path).get("error", "") == "save_checksum" and t.save_recovery(path).error == "save_checksum", "checksum mismatch is refused and reported as damaged")
	# 存档文件不见了也能从备份找回来。
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var u = blank_session()
	info = u.save_recovery(path)
	check(info.status == "missing" and not info.backups.is_empty(), "a missing save still lists its backups")
	result = u.recover_save(path, info.backups[0].path) if not info.backups.is_empty() else {}
	check(result.get("ok", false) and str(result.get("kept_damaged", "x")) == "" and FileAccess.file_exists(path), "a missing save is restored from its backup")

func test_migration_backup() -> void:
	var path = temp_root + "/migrate/farm_1.json"
	var s = new_session(path)
	check(sleep(s).get("ok", false), "day end saves")
	# 测试夹具：当前正文配登记过的旧指纹，走旧档升级那条路（不冒充旧版实机档）。
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	envelope.config_hash = Session.PRIOR_CLEAR_FINGERPRINTS.back()
	write_text(path, JSON.stringify(envelope))
	var original = FileAccess.get_file_as_bytes(path)
	var refused = blank_session()
	refused._save_fault = "migration_backup"
	check(refused.load_game(path).get("error", "") == "migration_backup_failed" and refused.ledger == null, "no upgrade without a migration backup")
	var t = blank_session()
	var result = t.load_game(path)
	check(result.get("ok", false) and str(result.get("migration_backup", "")).ends_with("migrate_1.json"), "upgrading an old save keeps a migration backup first: " + str(result))
	t.autosave_path = path
	var backup = str(result.get("migration_backup", ""))
	check(backup != "" and FileAccess.get_file_as_bytes(backup) == original, "migration backup is the file before the upgrade")
	check(FileAccess.get_file_as_bytes(path) == original, "loading never rewrites the source file")
	check(blank_session().load_game(path).get("migration_backup", "") == backup and Guard._list(Guard.backup_dir(path), "migrate", Guard.MIGRATION_KEEP).size() == 1, "loading the same old file again keeps a single backup")
	check(t.save_recovery(path).backups.any(func(b): return b.kind == "migrate" and b.path == backup), "migration backup is offered for recovery")
	var from_backup = blank_session().load_game(backup)
	check(from_backup.get("ok", false) and from_backup.get("migration_backup", "x") == "" and not DirAccess.dir_exists_absolute(Guard.backup_dir(backup)), "loading a backup does not back it up again")
	check(sleep(t).get("ok", false) and JSON.parse_string(FileAccess.get_file_as_string(path)).config_hash == t._save_fingerprint(), "the first day end after the upgrade writes the current fingerprint")
	check(t.save_recovery(path).backups.any(func(b): return b.kind == "day"), "and the old-format save becomes a day backup")

## 虫子配置（虫池、星级、喂养上限）改过以后的旧档（2026-11-11：第五批存档在第六批读不进、报 invalid_insect_ecology）：
## 按旧指纹升级时换成现在的虫子配置指纹；不走升级的存档指纹不对照样拒绝。夹具：当前正文里的虫子配置指纹改成旧值。
func test_insect_config_upgrade() -> void:
	var path = temp_root + "/insects/farm_1.json"
	var s = new_session(path)
	check(sleep(s).get("ok", false), "day end saves")
	var current: String = preload("res://runtime/game_insect_life.gd").config_hash(preload("res://runtime/game_insect_life.gd").CAPTURE_VERSION)
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(envelope.payload.count(current) == 1, "the save records the current insect configuration hash once")
	envelope.payload = envelope.payload.replace(current, "0".repeat(64))
	envelope.checksum = envelope.payload.sha256_text()
	var stale = temp_root + "/insects/current.json"
	write_text(stale, JSON.stringify(envelope))
	var refused = blank_session().load_game(stale)
	check(refused.get("error", "") == "invalid_insect_ecology", "a current-format save with a wrong insect hash is still refused: " + str(refused))
	envelope.config_hash = Session.PRIOR_CLEAR_FINGERPRINTS.back()
	write_text(path, JSON.stringify(envelope))
	var t = blank_session()
	var result = t.load_game(path)
	check(result.get("ok", false), "an old save made before an insect configuration change upgrades: " + str(result))
	check(t.ledger != null and str(t.ledger.domain_snapshot(t.NS).insect_ecology.config_hash) == current, "the upgraded save carries the current insect configuration hash")

## 畜牧、采集配置（动物价格、掉落表等）改过以后的旧档（2026-11-11 找 bug）：按旧指纹升级时这两项的配置指纹也换成现在的，
## 和农田、生产、商店、果树、进度一样。夹具：当前正文里这两项的配置指纹改成旧值。
func test_domain_config_upgrade() -> void:
	var path = temp_root + "/domains/farm_1.json"
	var s = new_session(path)
	check(sleep(s).get("ok", false), "day end saves")
	var game = s.ledger.domain_snapshot(s.NS)
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	for domain in ["livestock"]:  # 采集（旧杂草那套）2026-11-14 删了
		var current = str(game[domain].config_hash)
		check(envelope.payload.count(current) == 1, domain + " records its configuration hash once")
		envelope.payload = envelope.payload.replace(current, (domain + "_old_configuration").sha256_text())
	envelope.checksum = envelope.payload.sha256_text()
	envelope.config_hash = Session.PRIOR_CLEAR_FINGERPRINTS.back()
	write_text(path, JSON.stringify(envelope))
	var t = blank_session()
	var result = t.load_game(path)
	check(result.get("ok", false), "an old save made before a livestock or gathering configuration change upgrades: " + str(result))
	if t.ledger != null:
		var loaded = t.ledger.domain_snapshot(t.NS)
		for domain in ["livestock"]:
			check(str(loaded[domain].config_hash) == str(game[domain].config_hash), domain + " carries the current configuration hash after the upgrade")

func test_versions() -> void:
	var path = temp_root + "/versions/farm_1.json"
	var s = new_session(path)
	check(sleep(s).get("ok", false), "day end saves")
	var good = FileAccess.get_file_as_string(path)
	for row in [[17, "too_old"], [16, "too_old"], [19, "too_new"], ["18", "invalid"]]:
		var envelope = JSON.parse_string(good)
		envelope.version = row[0]
		var bad = temp_root + "/versions/v_%s.json" % str(row[0])
		write_text(bad, JSON.stringify(envelope))
		var t = blank_session()
		var result = t.load_game(bad)
		check(result.get("error", "") == "unsupported_save_version" and result.get("reason", "") == row[1] and str(result.get("message", "")) != "" and result.get("supported", []) == [18] and t.ledger == null, "version %s refused as %s: %s" % [str(row[0]), row[1], str(result)])
		var info = t.save_recovery(bad)
		check(info.status == "unsupported" and info.get("reason", "") == row[1], "version %s reported as unsupported, not damaged" % str(row[0]))
	var old = blank_session().load_game("res://tests/fixtures/clear_farm_v15_pre_temple.json")
	check(old.get("reason", "") == "too_old" and int(old.get("version", 0)) == 15 and "v15" in str(old.get("message", "")) and "请开新档" in str(old.get("message", "")), "the v15 fixture is refused as too old, asking for a new game: " + str(old))

## 系统-03：11-13 的整年试玩存档（第 756 天，夜虫之坛供奉过灯笼蛾；还记着改图前翻过的浅滩点）能读进，
## 灯笼蛾换成同位的透翅天蛾，睡一觉、再存再读一致。先复制到临时目录（读档升级会在存档旁边写备份）。
func test_altar_upgrade() -> void:
	var path = temp_root + "/altars/farm_1.json"
	write_text(path, FileAccess.get_file_as_string("res://tests/fixtures/clear_farm_v18_altars_20261113.json"))
	var s = blank_session()
	s.autosave_path = temp_root + "/altars/auto.json"
	var loaded = s.load_game(path)
	check(loaded.get("ok", false), "11-13 save with the old night altar loads: " + str(loaded))
	if not loaded.get("ok", false): return
	var night = s.view().altars.filter(func(a): return a.id == "night")[0]
	check(night.offered == ["独角仙", "金钟儿", "透翅天蛾"] and not "灯笼蛾" in night.species, "offered lantern moth becomes the clearwing moth in its place: " + str(night.offered))
	check(sleep(s).get("ok", false), "upgraded altar save sleeps")
	var again = temp_root + "/altars/again.json"
	check(s.save_game(again).get("ok", false), "upgraded altar save writes")
	var t = blank_session()
	check(t.load_game(again).get("ok", false) and t.ledger.to_json() == s.ledger.to_json(), "upgraded altar save reloads identically")

## 删掉本测试写的文件和目录（按名字删，不列目录：测试运行器的用户目录很深，Windows 上列不出来）。
func cleanup() -> void:
	for sub in ["days", "faults", "damaged", "migrate", "versions", "insects", "domains", "altars"]:
		var folder = temp_root.path_join(sub)
		var save = folder.path_join("farm_1.json")
		Guard.remove_backups(save)
		for name in ["farm_1.json", "farm_1.json.tmp", "v_15.json", "v_16.json", "v_17.json", "v_18.json", "current.json", "again.json", "auto.json"]:
			if FileAccess.file_exists(folder.path_join(name)): DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(name)))
		for empty in [folder.path_join("backups"), folder]:
			if DirAccess.dir_exists_absolute(empty): DirAccess.remove_absolute(ProjectSettings.globalize_path(empty))
	if DirAccess.dir_exists_absolute(temp_root): DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_root))

func _initialize() -> void:
	for sub in ["days", "faults", "damaged", "migrate", "versions", "insects", "domains", "altars"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root.path_join(sub)))
	test_day_backups()
	test_write_failures()
	test_damaged_recovery()
	test_migration_backup()
	test_insect_config_upgrade()
	test_domain_config_upgrade()
	test_versions()
	test_altar_upgrade()
	cleanup()
	print("Clear farm save guard: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

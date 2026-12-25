extends RefCounted
## Read-only save browser. Only fully validated saves expose day/time/money.
## Inspecting a slot never loads over the active Session or writes any save bytes.
const Session = preload("res://runtime/game_session.gd")
const Config = preload("res://runtime/game_config.gd")
const Loc = preload("res://runtime/localization.gd")
const MANUAL_PATHS = ["user://cloud_manual_slot_1.json","user://cloud_manual_slot_2.json","user://cloud_manual_slot_3.json"]
const AUTOSAVE_PATH = "user://cloud_autosave.json"
const LEGACY_PATH = "user://cloud_playable_farm_v1.json"
const MAX_BYTES := 20000000

static func allowed_paths() -> Array:
	return MANUAL_PATHS+[AUTOSAVE_PATH,LEGACY_PATH]

static func inspect(path: String) -> Dictionary:
	var index = MANUAL_PATHS.find(path)+1
	var kind = "manual" if index>0 else ("auto" if path==AUTOSAVE_PATH else ("legacy" if path==LEGACY_PATH else "unknown"))
	var title = Loc.t("ui.save.slot_n", {"index": index}) if index>0 else (Loc.t("ui.save.auto") if kind=="auto" else (Loc.t("ui.save.legacy") if kind=="legacy" else Loc.t("ui.save.unavailable")))
	var info = {"path":path,"title":title,"label":title,"kind":kind,"index":index,"exists":false,"status":"empty","error":"","file_signature":""}
	if not path in allowed_paths(): return _status(info,"unreadable","slot_path_not_allowed")
	var first = _read_slot(path,true)
	info.exists = first.exists
	info.file_signature = first.get("signature","")
	if not first.ok: return _status(info,"corrupt" if first.error=="save_invalid_utf8" else "unreadable",first.error)
	if not first.exists: return _status(info,"empty","")
	# Parse expected corruption without JSON.parse_string's error logging. The
	# Session still performs all semantic/checksum/domain validation for valid syntax.
	var parser = JSON.new()
	if parser.parse(first.text)!=OK or not parser.data is Dictionary: return _status(info,"corrupt","save_invalid_json")
	var envelope: Dictionary = parser.data
	if not _is_version(envelope.get("version")) or not envelope.get("config_hash") is String or not envelope.get("payload") is String or not envelope.get("checksum") is String:
		return _status(info,"corrupt","save_invalid_envelope")
	var syntax_error = _nested_syntax_error(envelope)
	if not syntax_error.is_empty(): return _status(info,"corrupt",syntax_error)
	# A fresh validation Session is deliberately never exposed to the current world.
	var candidate = Session.new()
	var validated: Dictionary = candidate.load_game(path)
	if not validated.get("ok",false):
		var error = str(validated.get("error","save_unreadable"))
		var status = "corrupt"
		if error in ["save_unreadable","save_not_found"]: status = "unreadable"
		elif error in ["unsupported_save_version","save_version_or_config"]:
			if _is_version(envelope.get("version")) and envelope.version != Config.SAVE_VERSION: status = "incompatible"
			elif envelope.has("config_hash") and envelope.config_hash is String and envelope.config_hash != Config.fingerprint(): status = "incompatible"
		return _status(info,status,error)
	# Hash the bytes again after full validation. A concurrent replacement must not
	# mix metadata from one file with the overwrite guard for another file.
	var second = _read_slot(path,false)
	if not second.ok or not second.exists or second.signature != first.signature:
		info.file_signature = ""
		return _status(info,"unreadable","save_changed_during_inspection")
	var view: Dictionary = candidate.view()
	if view.is_empty(): return _status(info,"corrupt","invalid_game_state")
	info.day = int(view.day); info.minute = int(view.minute); info.money = int(view.money)
	info.status = "ok"
	info.migrated_from=int(validated.get("migrated_from",0))
	info.label = Loc.t("ui.save.summary", {"title": title, "day": info.day, "hour": "%02d" % (info.minute/60), "min": "%02d" % (info.minute%60), "money": info.money})
	if info.migrated_from>0: info.label+=Loc.t("ui.save.migrate", {"from_v": info.migrated_from, "to_v": Config.SAVE_VERSION})
	return info

static func slots() -> Array:
	var result: Array = []
	for path in MANUAL_PATHS+[AUTOSAVE_PATH]: result.append(inspect(path))
	var legacy = inspect(LEGACY_PATH)
	if legacy.exists: result.append(legacy)
	return result

static func _status(info: Dictionary, status: String, error: String) -> Dictionary:
	info.status = status; info.error = error
	var words = {"empty":Loc.t("ui.save.status.empty"),"incompatible":Loc.t("ui.save.status.incompatible"),"corrupt":Loc.t("ui.save.status.corrupt"),"unreadable":Loc.t("ui.save.status.unreadable")}
	info.label = info.title+" · "+str(words.get(status,status))
	return info

static func _is_version(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=1 and floor(float(value))==float(value)

static func _nested_syntax_error(envelope: Dictionary) -> String:
	if envelope.get("version")!=Config.SAVE_VERSION or envelope.get("config_hash")!=Config.fingerprint(): return ""
	if not envelope.get("payload") is String: return ""
	var parser = JSON.new()
	if parser.parse(envelope.payload)!=OK: return "save_invalid_payload_json"
	var payload = parser.data
	if not payload is Dictionary or not payload.get("state") is Dictionary: return ""
	if not payload.state.get("domains") is Dictionary or not payload.state.domains.get("game") is Dictionary: return ""
	var clock = payload.state.domains.game.get("clock")
	if clock is String and parser.parse(clock)!=OK: return "save_invalid_clock_json"
	return ""

static func _read_slot(path: String, include_text: bool) -> Dictionary:
	# Called only with the fixed allowlist. Reads are capped at the Session's limit.
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)):
		return {"ok":false,"exists":true,"error":"slot_is_directory"}
	if not FileAccess.file_exists(path): return {"ok":true,"exists":false,"signature":""}
	var file = FileAccess.open(path,FileAccess.READ)
	if file == null: return {"ok":false,"exists":true,"error":"save_unreadable"}
	var length = file.get_length()
	if length>MAX_BYTES:
		file.close(); return {"ok":false,"exists":true,"error":"save_too_large"}
	var digest = HashingContext.new(); digest.start(HashingContext.HASH_SHA256)
	var data = PackedByteArray()
	var read = 0
	while read<length:
		var wanted = mini(65536,length-read)
		var chunk = file.get_buffer(wanted)
		if chunk.size()!=wanted:
			file.close(); return {"ok":false,"exists":true,"error":"save_unreadable"}
		digest.update(chunk); read += chunk.size()
		if include_text: data.append_array(chunk)
	file.close()
	var info = {"ok":true,"exists":true,"signature":digest.finish().hex_encode()}
	if include_text:
		if not _valid_utf8(data): return {"ok":false,"exists":true,"error":"save_invalid_utf8","signature":info.signature}
		info.text = data.get_string_from_utf8()
	return info

static func _valid_utf8(bytes: PackedByteArray) -> bool:
	# Avoid decoder error logs for corrupt arbitrary bytes before the safe JSON parse.
	var i = 0
	while i<bytes.size():
		var lead = int(bytes[i])
		if lead<0x80: i+=1; continue
		var count = 0
		if lead>=0xc2 and lead<=0xdf: count=1
		elif lead>=0xe0 and lead<=0xef: count=2
		elif lead>=0xf0 and lead<=0xf4: count=3
		else: return false
		if i+count>=bytes.size(): return false
		for offset in range(1,count+1):
			var next = int(bytes[i+offset])
			if next<0x80 or next>0xbf: return false
		var second = int(bytes[i+1])
		if (lead==0xe0 and second<0xa0) or (lead==0xed and second>0x9f) or (lead==0xf0 and second<0x90) or (lead==0xf4 and second>0x8f): return false
		i += count+1
	return true

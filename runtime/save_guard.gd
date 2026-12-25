extends RefCounted
## 存档保护（路线图 M0-02）：日结备份、迁移前备份、损坏原档留底、从备份恢复用到的文件操作。
## 这里只管文件和存档外壳（版本、正文、校验和）；存档内容能不能读进游戏，仍由 game_session.gd 的 load_game 判断。
## 备份放在存档旁边的 backups/<存档名>/ 里（存档列表只列存档目录里的文件，不会把备份当存档）：
##   day_1.json～day_7.json          日结备份：日结写新档替换前，把上一份好档复制一份
##   migrate_1.json～migrate_3.json  迁移前备份：读档时要按旧指纹升级，先把原文件复制一份
##   damaged_1.json～damaged_3.json  从备份恢复时，被替换掉的原档（多半是坏档）原样留底
## 编号 1 最新。新备份先写成 <种类>_new.json 并核对，再把已有的依次往后挪一位（超出份数的最旧一份删掉），最后改名成 <种类>_1.json。
## 和已有同类备份内容完全一样就不重复留。只按名字查文件、不列目录（Windows 上全路径超过 260 字时列不出目录，文件照样能读写）。
## 说明见 docs/systems/存档保护.md。

## 本轮支持的存档版本：只有 v18（2026-11-11 虫子换成第三版名单，旧档作废）。更早的（旧本体 v6～v14、v15、v16、v17）已作废，不尝试恢复。
const CLEAR_SAVE_VERSION := 18
const SUPPORTED_CLEAR_VERSIONS := [18]
const DAY_KEEP := 7
const MIGRATION_KEEP := 3
const DAMAGED_KEEP := 3
const DIAGNOSTIC_KEEP := 100
const MAX_BYTES := 20000000

static func backup_dir(path: String) -> String:
	return path.get_base_dir().path_join("backups").path_join(path.get_file().get_basename())

## 主档丢失时，读档页还要找到这份存档，新局也不能占用它的编号。
static func has_recovery_files(path: String) -> bool:
	var dir := backup_dir(path)
	return not _list(dir,"day",DAY_KEEP).is_empty() or not _list(dir,"migrate",MIGRATION_KEEP).is_empty()

static func diagnostic_path(path: String) -> String:
	return path.get_base_dir().path_join("diagnostics").path_join("save_diagnostics.jsonl")

## 在本地写一份存档诊断记录（JSON Lines，不上传），保留最近 DIAGNOSTIC_KEEP 条。
static func record_diagnostic(path: String, entry: Dictionary) -> String:
	var diag := diagnostic_path(path)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(diag.get_base_dir())) != OK:
		return ""
	var row := {
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"unix": Time.get_unix_time_from_system(),
		"save_file": path.get_file(),
		"save_version": CLEAR_SAVE_VERSION,
	}
	row.merge(entry, true)
	var lines: PackedStringArray = []
	if FileAccess.file_exists(diag):
		var existing := FileAccess.get_file_as_string(diag).split("\n", false)
		for line in existing:
			if not line.strip_edges().is_empty(): lines.append(line)
	lines.append(JSON.stringify(row))
	if lines.size() > DIAGNOSTIC_KEEP:
		lines = lines.slice(lines.size() - DIAGNOSTIC_KEEP)
	var text := "\n".join(lines) + "\n"
	if not write_atomic(diag, text.to_utf8_buffer()).ok: return ""
	return diag

## 读出本地诊断记录（按时间顺序，最新在后）。
static func read_diagnostics(path: String) -> Array:
	var diag := diagnostic_path(path)
	if not FileAccess.file_exists(diag): return []
	var out: Array = []
	for line in FileAccess.get_file_as_string(diag).split("\n", false):
		var parsed = JSON.parse_string(line)
		if parsed is Dictionary: out.append(parsed)
	return out

## 这个文件本身就在某份存档的 backups/ 里。
static func is_backup(path: String) -> bool:
	return path.get_base_dir().get_base_dir().get_file()=="backups"

## backup 是不是 path 这份存档自己的、能拿来恢复的备份（日结或迁移前；损坏留底的不算）。
static func owns(path: String, backup: String) -> bool:
	if backup.get_base_dir()!=backup_dir(path): return false
	return _slot(backup.get_file(),"day",DAY_KEEP)>0 or _slot(backup.get_file(),"migrate",MIGRATION_KEEP)>0

## 读文件并核对外壳：能读、是 JSON 对象、正文是字符串、校验和对得上。不解读正文。
static func read_envelope(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {"ok":false,"error":"save_not_found"}
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null: return {"ok":false,"error":"save_unreadable"}
	if file.get_length()>MAX_BYTES:
		file.close()
		return {"ok":false,"error":"save_unreadable"}
	var bytes=file.get_buffer(file.get_length()); file.close()
	var text=bytes.get_string_from_utf8()
	if text.to_utf8_buffer()!=bytes: return {"ok":false,"error":"save_damaged"}
	var parser=JSON.new()
	if parser.parse(text)!=OK or not parser.data is Dictionary: return {"ok":false,"error":"save_damaged"}
	var doc: Dictionary=parser.data
	if not doc.get("payload") is String or not doc.get("checksum") is String: return {"ok":false,"error":"save_damaged"}
	if doc.checksum!=doc.payload.sha256_text(): return {"ok":false,"error":"save_checksum"}
	return {"ok":true,"text":text,"doc":doc}

## 版本不在支持范围时的原因和给玩家看的话；支持就返回空字典。
static func version_problem(version: Variant, supported: Array) -> Dictionary:
	var listed=", ".join(supported.map(func(v): return "v%d" % int(v)))
	if (version is int or version is float) and is_finite(float(version)) and floor(float(version))==float(version):
		var v=int(version)
		if v in supported: return {}
		if v<int(supported.min()):
			return {"reason":"too_old","version":v,"supported":supported.duplicate(),"message":"这是旧版本（v%d）的存档。游戏版本已更新（现在是 %s），旧存档读不了，请开新档。" % [v,listed]}
		return {"reason":"too_new","version":v,"supported":supported.duplicate(),"message":"这是更新版本游戏（v%d）存的档，本版本只能读 %s 的存档，请更新游戏后再读。" % [v,listed]}
	return {"reason":"invalid","version":null,"supported":supported.duplicate(),"message":"存档的版本号读不出来，文件可能已损坏。"}

## 外壳完好的存档能不能被这一版读：版本、地图、配置指纹（当前或登记过的旧指纹）。能读返回空字典。
static func compatibility(doc: Dictionary, supported: Array, map_id: String, known: Array) -> Dictionary:
	var problem=version_problem(doc.get("version"),supported)
	if not problem.is_empty():
		problem["error"]="unsupported_save_version"
		return problem
	if map_id!="" and doc.get("map_id")!=map_id: return {"error":"save_map_mismatch","message":"这不是本游戏地图的存档。"}
	if not doc.get("config_hash") is String or not doc.config_hash in known: return {"error":"save_version_or_config","message":"这份存档是较早的版本存的，游戏改过以后没法升级，读不进来，请开新档。"}
	return {}

## 给界面查一份存档（只读）：status 是 ok（外壳完好；能否读进来以 load_game 为准，读失败也可以选备份恢复）、
## missing（文件不在）、damaged（读不出、不是存档、校验和对不上）、unsupported（版本、地图或配置不对，不能当坏档恢复）；
## backups 是能拿来恢复的备份（外壳完好且这一版能读），最近的在前。
static func inspect(path: String, supported: Array, map_id: String, known: Array) -> Dictionary:
	var info={"path":path,"status":"ok","error":"","message":"","day":0,"backups":[]}
	var main=read_envelope(path)
	if not main.ok:
		info.status="missing" if main.error=="save_not_found" else "damaged"
		info.error=main.error
		info.message="存档文件不见了。" if info.status=="missing" else "存档文件损坏，读不出来。"
		info.backups=backups(path,supported,map_id,known)
		return info
	var problem=compatibility(main.doc,supported,map_id,known)
	if not problem.is_empty():
		info.status="unsupported"; info.error=problem.error; info.message=problem.message
		if problem.has("reason"): info["reason"]=problem.reason; info["version"]=problem.version; info["supported"]=problem.supported
		return info
	info.day=game_day(main.doc)
	info.backups=backups(path,supported,map_id,known)
	return info

## 能拿来恢复的备份：day（日结）在前、migrate（迁移前）在后，各自最新的在前；每份带游戏里第几天（day，开局第 1 天）和存的时间（saved_at，系统时间秒）。
static func backups(path: String, supported: Array, map_id: String, known: Array) -> Array:
	var out=[]
	var dir=backup_dir(path)
	for kind in [["day",DAY_KEEP],["migrate",MIGRATION_KEEP]]:
		for entry in _list(dir,kind[0],kind[1]):
			var envelope=read_envelope(entry.path)
			if not envelope.ok or not compatibility(envelope.doc,supported,map_id,known).is_empty(): continue
			out.append({"path":entry.path,"kind":kind[0],"day":game_day(envelope.doc),"saved_at":FileAccess.get_modified_time(entry.path),"version":int(envelope.doc.version)})
	return out

## 存档正文里的游戏日（第几天，开局第 1 天）；读不出是 0。
static func game_day(doc: Dictionary) -> int:
	var parser=JSON.new()
	if not doc.get("payload") is String or parser.parse(doc.payload)!=OK or not parser.data is Dictionary: return 0
	var state=parser.data.get("state")
	var game=state.get("domains",{}).get("game") if state is Dictionary and state.get("domains") is Dictionary else null
	if not game is Dictionary or not game.get("clock") is String or parser.parse(game.clock)!=OK: return 0
	var clock=parser.data
	return int(clock.state.get("day",0)) if clock is Dictionary and clock.get("state") is Dictionary else 0

## 日结写新档替换前调用：原档外壳完好才留一份日结备份（坏档不当备份；第一次存还没有原档）。
static func keep_day_backup(path: String, fail := false) -> Dictionary:
	if not FileAccess.file_exists(path): return {"ok":true,"backup":""}
	var current=read_envelope(path)
	if not current.ok: return {"ok":true,"backup":"","skipped":current.error}
	return _keep(path,"day",current.text.to_utf8_buffer(),DAY_KEEP,fail)

## 读档要按旧指纹升级时调用：把升级前的原文件留一份。读的本来就是备份、或是 res:// 里的只读文件（不会被覆盖）时不留。
static func keep_before_migration(path: String, text: String, fail := false) -> Dictionary:
	if is_backup(path) or path.begins_with("res://"): return {"ok":true,"backup":""}
	var kept=_keep(path,"migrate",text.to_utf8_buffer(),MIGRATION_KEEP,fail)
	if not kept.ok: kept.error="migration_backup_failed"
	return kept

## 从备份恢复前调用：原档还在就原样（按字节）留一份 damaged_ 底。
static func keep_damaged(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {"ok":true,"backup":""}
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null: return {"ok":false,"error":"damaged_backup_failed"}
	var length := file.get_length()
	var bytes := file.get_buffer(length)
	file.close()
	if bytes.size()!=length: return {"ok":false,"error":"damaged_backup_failed"}
	var kept=_keep(path,"damaged",bytes,DAMAGED_KEEP,false)
	if not kept.ok: kept.error="damaged_backup_failed"
	return kept

## 用备份替换原档（原子替换：写 .tmp、读回核对、改名）。
static func restore_file(path: String, backup: String) -> Dictionary:
	var source=read_envelope(backup)
	if not source.ok: return {"ok":false,"error":"backup_damaged"}
	var written=write_atomic(path,source.text.to_utf8_buffer())
	written["day"]=game_day(source.doc)
	return written

## 删存档时一起删它的备份（目录里认得的备份文件和临时文件），然后删空目录。
static func remove_backups(path: String) -> void:
	var dir=backup_dir(path)
	for kind in [["day",DAY_KEEP],["migrate",MIGRATION_KEEP],["damaged",DAMAGED_KEEP]]:
		var names=["%s_new.json" % kind[0]]
		for i in range(1,kind[1]+1): names.append("%s_%d.json" % [kind[0],i])
		for name in names:
			for file in [dir.path_join(name),dir.path_join(name)+".tmp"]:
				if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	if DirAccess.dir_exists_absolute(dir): DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))

## 先写 path.tmp，按字节读回核对，再改名替换 path；任何一步失败 path 原样不动。
static func write_atomic(path: String, bytes: PackedByteArray) -> Dictionary:
	var temporary=path+".tmp"
	var file=FileAccess.open(temporary,FileAccess.WRITE)
	if file==null: return {"ok":false,"error":"save_open_failed"}
	file.store_buffer(bytes); file.flush()
	var error=file.get_error(); file.close()
	if error!=OK: return {"ok":false,"error":"save_write_failed"}
	if FileAccess.get_file_as_bytes(temporary)!=bytes: return {"ok":false,"error":"save_verify_failed"}
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path))!=OK: return {"ok":false,"error":"save_replace_failed"}
	return {"ok":true,"path":path}

static func _keep(path: String, kind: String, bytes: PackedByteArray, keep: int, fail: bool) -> Dictionary:
	var dir=backup_dir(path)
	if fail or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))!=OK: return {"ok":false,"error":"backup_failed"}
	var digest=_sha256(bytes)
	for entry in _list(dir,kind,keep):
		if FileAccess.get_sha256(entry.path)==digest: return {"ok":true,"backup":entry.path,"duplicate":true}
	var fresh=dir.path_join("%s_new.json" % kind)
	if not write_atomic(fresh,bytes).ok: return {"ok":false,"error":"backup_failed"}
	var oldest=_slot_path(dir,kind,keep)
	if FileAccess.file_exists(oldest): DirAccess.remove_absolute(ProjectSettings.globalize_path(oldest))
	for i in range(keep-1,0,-1):
		var from=_slot_path(dir,kind,i)
		if FileAccess.file_exists(from): DirAccess.rename_absolute(ProjectSettings.globalize_path(from),ProjectSettings.globalize_path(_slot_path(dir,kind,i+1)))
	var target=_slot_path(dir,kind,1)
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(fresh),ProjectSettings.globalize_path(target))!=OK: return {"ok":false,"error":"backup_failed"}
	return {"ok":true,"backup":target}

## 目录里某类备份，最新（编号 1）在前。
static func _list(dir: String, kind: String, keep: int) -> Array:
	var out=[]
	for i in range(1,keep+1):
		var file=_slot_path(dir,kind,i)
		if FileAccess.file_exists(file): out.append({"path":file,"slot":i})
	return out

static func _slot_path(dir: String, kind: String, slot: int) -> String:
	return dir.path_join("%s_%d.json" % [kind,slot])

## 文件名是第几号备份（1 起）；不是这一类就是 0。
static func _slot(name: String, kind: String, keep: int) -> int:
	for i in range(1,keep+1):
		if name=="%s_%d.json" % [kind,i]: return i
	return 0

static func _sha256(bytes: PackedByteArray) -> String:
	var context=HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty(): context.update(bytes)
	return context.finish().hex_encode()

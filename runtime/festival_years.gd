extends RefCounted
## 节日逐年变化（2026-11-09，M2-07；设计 docs/gameplay/节日逐年变化.md）。
## 原件 festival_mail_v1_4 的 09、11：日历第 1/2/3 年对应 A/B/C（第 4 年回 A），B、C 年每场多一段可跳过的小节目，
## 56 人有节前、节后、年度主题句，18 位可婚角色有交往、婚后句。数据 config/festival_dialogues.json（tools/data/build_festival_dialogues.py 生成）。
## 一次性奖励：纪念页和各档印记各自第一次达到时记一次（存档 festival_album），以后不再发。
## 这里只放纯规则；存档读写在会话，界面只显示。

const PATH := "res://config/festival_dialogues.json"
const CYCLE := ["A", "B", "C"]
const DAYS_PER_YEAR := 112
## 印记（原件各场第 7 节的收藏标记；未绑定实体物品，只记在纪念页）。
const MARK_NAMES := {"circus_skilled": "熟练印记", "circus_brilliant": "精彩印记", "fish_gold": "金鱼纹", "fish_silver": "银鱼纹", "fish_bronze": "铜鱼纹",
	"lantern_all": "寻灯印记", "craft_fine": "佳作展签", "craft_good": "匠心展签", "harvest_gold": "金穗展签", "harvest_silver": "银穗展签",
	"cup_gold": "冠军奖牌", "cup_silver": "亚军奖牌", "cup_bronze": "季军奖牌",
	"stamp_finish": "ui.festival.stamp_award_finish", "stamp_gold": "ui.festival.stamp_award_gold",
	"stamp_silver": "ui.festival.stamp_award_silver", "stamp_bronze": "ui.festival.stamp_award_bronze"}

## 展台和图样卡的图（2026-11-10）：tools/art/festival_booths/cut_booths.py 切好后写的登记；图没画好时没有这份文件，界面只用文字。
const ART_PATH := "res://config/festival_booths.json"

static var _data := {}
static var _art := {}
static var _art_read := false


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary: _data = parsed
	return _data


static func art() -> Dictionary:
	if not _art_read:
		_art_read = true
		if FileAccess.file_exists(ART_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ART_PATH))
			if parsed is Dictionary: _art = parsed
	return _art


## 这场这一年展台的图（res:// 路径），没登记或没导入为 ""。
static func booth_texture(fid: String, variant: String) -> String:
	var path := str(art().get("booths", {}).get(fid, {}).get(variant, {}).get("texture", ""))
	return path if path != "" and ResourceLoader.exists(path) else ""

## 换会场时用独立的画面登记。坐标是脚底的地图格坐标，可带半格偏移。
static func venue_booth(fid: String, area: String, uses_variant: bool) -> Dictionary:
	if not uses_variant: return {}
	var booth: Dictionary = art().get("venue_booths", {}).get(fid, {})
	if booth.is_empty() or str(booth.area) != area or not ResourceLoader.exists(str(booth.texture)):
		return {}
	return booth.duplicate(true)

## 小节目一个选项的图样卡（res:// 路径），没登记或没导入为 ""。
static func card_texture(fid: String, variant: String, option_id: String) -> String:
	var id := "%s.annual.%s.%s" % [fid, variant, option_id]
	var replacement := str(art().get("card_overrides", {}).get(id, ""))
	if replacement != "" and ResourceLoader.exists(replacement): return replacement
	var path := str(art().get("cards", {}).get(id, ""))
	return path if path != "" and ResourceLoader.exists(path) else ""


static func festival(fid: String) -> Dictionary:
	return data().get("festivals", {}).get(fid, {})


static func year_of(day: int) -> int:
	return maxi(1, (day - 1) / DAYS_PER_YEAR + 1)


## 三年循环里的第几年（1、2、3），第 4 年回到 1。
static func cycle_pos(year: int) -> int:
	return (maxi(1, year) - 1) % CYCLE.size() + 1


static func variant(year: int) -> String:
	return CYCLE[cycle_pos(year) - 1]


static func variant_of_day(day: int) -> String:
	return variant(year_of(day))


## 核心开始的分钟（原件日历 show_time_candidate）；没有原件数据的场次（盖章赛）为 -1。
static func core_minute(fid: String) -> int:
	return int(festival(fid).get("core", -1))


static func before_core(fid: String, minute: float) -> bool:
	var core := core_minute(fid)
	return core < 0 or minute < float(core)


## 报名截止（2026-11-10 主管定：照原件日历 registration_cutoff_candidate）；盖章赛原件没写，开发定·暂定 12:00（五张图走完要两三个钟头）。
## 没有报名的（联合祭典）为 -1。截止后没开始参加的不能再报，开始了的能做完（规则在 FestivalGames.started）。
const DEV_CUTOFF := {"festival.spring_stamp_rally": 720}


static func cutoff_minute(fid: String) -> int:
	return int(festival(fid).get("cutoff", DEV_CUTOFF.get(fid, -1)))


## 本年的小节目（B、C 年），A 年或没有原件数据为 {}。
static func program(fid: String, year: int) -> Dictionary:
	var v := variant(year)
	if v == "A": return {}
	return festival(fid).get("programs", {}).get(v, {})


## 节日当天这个人可说的节日句（按顺序，一句一天一次；原件 07 四个可调用层）。
## rel：single/dating/engaged/married；restored：惊蛰宫 11 处都修好。
static func npc_lines(fid: String, npc: String, day: int, minute: float, rel: String, restored: bool) -> Array:
	var row: Dictionary = festival(fid).get("npc", {}).get(npc, {})
	if row.is_empty(): return []
	var phase := "before_core" if before_core(fid, minute) else "after_core"
	var out := []
	var bond := "married" if rel == "married" else "dating" if rel in ["dating", "engaged"] else ""
	if bond != "" and row.has(bond) and str(row[bond].get("phase", "")) in ["", phase]:
		out.append({"id": "%s:%s:%s" % [fid, bond, npc], "text": row[bond].text})
	var venue := "restored" if restored else "ruined"
	if row.has(venue): out.append({"id": "%s:%s:%s" % [fid, venue, npc], "text": row[venue]})
	var timed := "pre" if phase == "before_core" else "post"
	if row.has(timed): out.append({"id": "%s:%s:%s" % [fid, timed, npc], "text": row[timed]})
	var v := variant(year_of(day))
	if v != "A" and phase == "before_core" and row.has(v): out.append({"id": "%s:annual_%s:%s" % [fid, v, npc], "text": row[v]})
	return out


static func host_line(fid: String, key: String) -> String:
	var lines: Array = festival(fid).get("host_lines", {}).get(key, [])
	# 九场之外的春山巡游盖章赛沿用 SPR01～SPR15 的编号与时机。
	if lines.is_empty(): lines = data().get("extra_host_lines", {}).get(fid, {}).get("lines", {}).get(key, [])
	return "\n".join(lines)


static func dev(fid: String) -> Dictionary:
	return data().get("dev_lines", {}).get(fid, {})

static func letter_text(template: String) -> Dictionary:
	return data().get("other_mail", {}).get(template, {})

static func mark_name(mark: String) -> String:
	var label := str(MARK_NAMES.get(mark, mark))
	return preload("localization.gd").t(label) if mark.begins_with("stamp_") else label

## 一次成绩带来的印记（各档独立，只给这次达到的那一档，不自动补低档；原件“不自动发低档”）。
static func marks_for(game: String, record: Dictionary) -> Array:
	match game:
		"stamps":
			var place := int(record.get("place", 0))
			var marks := ["stamp_finish"]
			if place in [1, 2, 3]: marks.append(["stamp_gold", "stamp_silver", "stamp_bronze"][place - 1])
			return marks
		"circus":
			var total := int(record.get("total", 0))
			return ["circus_brilliant"] if total >= 70 else ["circus_skilled"] if total >= 40 else []
		"fishing":
			var place := int(record.get("place", 0))
			return [["fish_gold", "fish_silver", "fish_bronze"][place - 1]] if place >= 1 and place <= 3 else []
		"lanterns":
			return ["lantern_all"]
		"craft":
			var score := int(record.get("score", 0))
			return ["craft_fine"] if score >= 80 else ["craft_good"] if score >= 50 else []
		"bug_cup":
			# 斗虫大会名次奖牌（2026-11-10，原件第 7 节“首次取得各名次解锁对应奖牌收藏标记”）：冠军、亚军、并列第三各一枚，只参赛没有。
			var placing := int(record.get("placing", 0))
			return [["cup_gold", "cup_silver", "cup_bronze"][placing - 1]] if placing >= 1 and placing <= 3 else []
		"harvest":
			# 原件：80 以上金穗、50～79 银穗；缺自种来源只展示，不给档。
			if not record.get("grown", false): return []
			var points := int(record.get("score", 0))
			return ["harvest_gold"] if points >= 80 else ["harvest_silver"] if points >= 50 else []
	return []


## 记进纪念页：page 为真时第一次记下纪念页年份；marks 里没得过的记下年份。返回 {album, page_new, new_marks}。
static func album_add(album: Dictionary, fid: String, year: int, page: bool, marks: Array) -> Dictionary:
	var out := album.duplicate(true)
	var entry: Dictionary = out.get(fid, {})
	var page_new := page and int(entry.get("first", 0)) <= 0
	if page_new: entry.first = year
	var got: Dictionary = entry.get("marks", {})
	var new_marks := []
	for m in marks:
		if MARK_NAMES.has(m) and not got.has(m):
			got[m] = year
			new_marks.append(m)
	if not got.is_empty(): entry.marks = got
	if not entry.is_empty(): out[fid] = entry
	return {"album": out, "page_new": page_new, "new_marks": new_marks}


## 存档里的纪念页结构对不对（读档时核对）。
static func valid_album(v: Variant) -> bool:
	if not v is Dictionary or v.size() > 16: return false
	for fid in v:
		var e: Variant = v[fid]
		if not fid is String or not str(fid).begins_with("festival.") or not e is Dictionary or e.size() > 3: return false
		for k in e:
			if not k in ["first", "marks", "annual"]: return false
		if e.has("first") and not _year(e.first): return false
		if e.has("marks"):
			if not e.marks is Dictionary or e.marks.size() > MARK_NAMES.size(): return false
			for m in e.marks:
				if not MARK_NAMES.has(m) or not _year(e.marks[m]): return false
		if e.has("annual"):
			if not e.annual is Dictionary or e.annual.size() > 400: return false
			for y in e.annual:
				if not str(y).is_valid_int() or int(y) < 1 or not e.annual[y] is String or str(e.annual[y]).length() > 32: return false
	return true


static func _year(v: Variant) -> bool:
	return (v is int or (v is float and v == floorf(v))) and int(v) >= 1 and int(v) <= 1000

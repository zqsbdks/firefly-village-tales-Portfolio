extends RefCounted
## 手记里的“随手记”和“想做的事”（2026-11-13，教程与引导第二步，见 docs/gameplay/教程与引导清单.md）。
## 用户：别照搬星露谷（任务日志、来信送工具、举过头顶）。这里是主角自己写的笔记：
## - 随手记 NOTES：第一次做成某件事后主角记一笔（第一人称，顺带写怎么做的），手记里能回看，就是“小贴士”；
## - 想做的事 TODOS：听村民说了才记下的事（村民见面第一句提到，没碰见就第二天起别人闲聊里传开），做了自己划掉；
##   没有奖励、不排顺序，玩家可以不管。村民那句台词归村民会话，这里只记主角听说了什么。
## 记过的存在存档里（会话 guide_record 的 note、todo、done，每个存档各一份）。只读界面视图判断，不改玩法。
## 文字走文本表 guide.json 的 notes.<编号>、todo.<编号>；天数、条件都是暂定。
const Loc = preload("res://runtime/localization.gd")
const Config = preload("res://runtime/game_config.gd")

## 随手记：编号 → 做过哪个命令（会话命令名，第一次成功就记）。
const NOTES := {
	"till": ["till"], "harvest": ["harvest"], "ship": ["ship"], "clear": ["wild_chop", "clear_obstacle", "debris_hit", "big_hit"],
	"capture": ["capture", "investigate_catch"], "search": ["stone_flip", "bush_search", "leaves_search", "log_roll"],
	"battle": ["match_start", "battle_start"], "fish": ["fish_finish"], "talk": ["talk"], "gift": ["gift"],
	"cook": ["cook"], "craft": ["craft"], "upgrade": ["upgrade_tool"], "mine": ["old_mine_enter", "mine_enter"],
	"forage": ["forage_gather"], "fertilize": ["fertilize"], "breed": ["breed_start"], "pet": ["pet_adopt"],
	"decor": ["decor_buy", "decor_place"], "repair": ["temple_repair", "ruin_task"], "donate": ["naturalist_donate"],
}
## 想做的事：编号 → [听谁说（空 = 不用听，自己就知道，比如来信）, 出现条件, 做完的命令（任一）]。
## 出现条件在 _ready 里按视图判断；听谁说见文件头。
const TODOS := {
	"craft_box": ["", "craft_box", ["craft"]],
	"net": ["", "net", ["capture"]],
	"rod": ["", "rod", ["fish_finish"]],  # 2026-11-16 走查：原来要先和庄吉本人说过话才记，新玩家不知道鱼竿去哪拿；改成和捕虫网一样到日子自己记
	"pet": ["npc.tadokoro_sumie", "pet", ["pet_adopt"]],
	"furniture": ["npc.morita_tetsuo", "furniture", ["decor_buy", "decor_place", "upgrade_house"]],
	"old_mine": ["npc.kurokawa_genzo", "old_mine", ["old_mine_enter"]],
	"barn": ["npc.tadokoro_sumie", "barn", ["repair_barn"]],
	"bug_tools": ["npc.sakaki_reiji", "bug_tools", ["lamp_place", "trap_place", "stone_flip", "bush_search", "leaves_search", "log_roll"]],
	"breeding": ["npc.sakaki_reiji", "breeding", ["breed_start"]],
	"fertilize": ["npc.matsubara_rio", "fertilize", ["fertilize"]],
}
## 第一次做成以后才记、又没在 NOTES 里的：技能升级学会的配方（skill_<技能>_<级>），按需要加。

var notes := {}   # 编号 → 第几天
var todo := {}
var done := {}
var since := {}   # 想做的事：条件成立的那天（不存，读档后重新判断）
var heard := {}   # 今天听谁说过话（村民编号 → true）


func load_record(record: Dictionary) -> void:
	notes = _book(record, "note")
	todo = _book(record, "todo")
	done = _book(record, "done")
	since.clear()
	heard.clear()


static func _book(record: Dictionary, kind: String) -> Dictionary:
	var out := {}
	var b = record.get(kind, {})
	if b is Dictionary:
		for id in b: out[str(id)] = int(b[id])
	return out


## 一条命令成功了：返回要新记的 [[种类, 编号], …]。npc 是说话的对象（talk 时）。
func on_action(farm, action: String, npc: String = "") -> Array:
	var out := []
	var day := int(farm.state.get("day", 1))
	for id in NOTES:
		if not notes.has(id) and action in NOTES[id]:
			notes[id] = day
			out.append(["note", id])
	for id in todo:
		if not done.has(id) and action in TODOS.get(id, ["", "", []])[2]:
			done[id] = day
			out.append(["done", id])
	if action == "talk" and npc != "":
		heard[npc] = day
		out.append_array(tick(farm))
	return out


## 条件已成立、还没记过的想做的事（村民提示台词 runtime/villager_hints.gd 的 pick 用）。
func ready_ids(farm) -> Array:
	var day := int(farm.state.get("day", 1))
	return TODOS.keys().filter(func(id): return not todo.has(id) and _ready(farm, str(TODOS[id][1]), day))


## 进了某个店就听对方说的（不走聊天，村民会话定）：铁匠铺黑川说旧矿、杂货店莉央说施肥。返回要说的编号，没有就空。
const SHOP_HINTS := {"room_smithy": "old_mine", "room_grocery": "fertilize"}
func shop_hint(farm) -> String:
	var id: String = SHOP_HINTS.get(str(farm.area), "")
	if id == "" or todo.has(id): return ""
	return id if id in ready_ids(farm) else ""


## 当面听说了一件事，马上记下（不用等条件成立的第二天）。
func hear(farm, id: String) -> Array:
	if todo.has(id) or not TODOS.has(id): return []
	todo[id] = int(farm.state.get("day", 1))
	return [["todo", id]]


## 隔一会儿问一次：有没有新听说的事（条件成立 + 听相关的人说了，或者条件成立的第二天起和随便谁聊过）。
func tick(farm) -> Array:
	var out := []
	var day := int(farm.state.get("day", 1))
	for id in TODOS:
		if todo.has(id): continue
		if not _ready(farm, str(TODOS[id][1]), day):
			since.erase(id)
			continue
		if not since.has(id): since[id] = day
		var who: String = TODOS[id][0]
		var told := who == "" or heard.has(who) or (day > int(since[id]) and heard.values().any(func(d): return int(d) >= day))
		if told:
			todo[id] = day
			out.append(["todo", id])
	return out


## 命令结果里带的：第一次读到一份文书（lore.first，爷爷的残页、石刻、信件……）记 lore:<编号>；
## 干活第一次捡到爷爷笔记的散页（grandpa_page）记 grandpa_page。
## 主线会话给的页走 grandparents 行（[{id, title, text}]，界面 _records_quiet 收进旧记、出一张小纸条）：爷爷的窍门页（tip.grandpa.*）、
## 奶奶四季日记（diary.<季>，睡觉进到新的一季时给）。日记在这里已经翻开过，就把那一季记成看过，免得季节第一天回家又翻一次；
## 开场（main_story_finish）给的春季那页界面不弹，留给季节第一天回家时翻。
func on_result(farm, result: Dictionary, action: String = "") -> Array:
	var out := []
	var rows = result.get("grandparents", [])
	if rows is Array:
		for row in rows:
			if not row is Dictionary or str(row.get("id", "")) == "": continue
			var rid := str(row.id)
			if rid.begins_with("diary."):
				if action != "main_story_finish":
					var cal: Dictionary = farm.state.get("calendar", {})
					out.append_array(mark_note(farm, "diary_%s_%d" % [rid.substr(6), int(cal.get("year", 1))]))
				continue
			var id := "lore:" + rid
			if id.length() <= 48 and not notes.has(id):
				notes[id] = int(farm.state.get("day", 1))
				out.append(["note", id])
	var lore = result.get("lore", {})
	if lore is Dictionary and lore.get("first", false) and str(lore.get("id", "")) != "":
		var id := "lore:" + str(lore.id)
		if id.length() <= 48 and not notes.has(id):
			notes[id] = int(farm.state.get("day", 1))
			out.append(["note", id])
	if result.has("grandpa_page"): out.append_array(mark_note(farm, "grandpa_page"))
	return out


## 不是命令带出来的随手记（抽签 fortune、奶奶日记 diary_<季>_<年>）：没记过就记。
func mark_note(farm, id: String) -> Array:
	if notes.has(id): return []
	notes[id] = int(farm.state.get("day", 1))
	return [["note", id]]


## 技能升级：这一级学会了哪些配方（名字），记一条 skill_<技能>_<级>。
func on_level_up(farm, skill_id: String, level: int) -> Array:
	var id := "skill_%s_%d" % [skill_id, level]
	if notes.has(id) or learned_at(farm, skill_id, level).is_empty(): return []
	notes[id] = int(farm.state.get("day", 1))
	return [["note", id]]


static func learned_at(farm, skill_id: String, level: int) -> Array:
	var names := []
	for rid in Config.production().recipes:
		var learn := Config.craft_learn(str(rid)).split(":")
		if learn.size() != 3 or learn[0] != "skill" or int(learn[2]) != level: continue
		if str(Config.Catalog.SKILL_NAMES.get(learn[1], learn[1])) != skill_id: continue
		names.append(farm._item_name(str(rid)))
	return names


func _ready(farm, cond: String, day: int) -> bool:
	match cond:
		"craft_box": return notes.has("till") and farm.plots.values().any(func(p): return p.get("watered", false))  # 种地三步做完（浇过第一遍水）以后想起爷爷的制作台；原来第一下锄地就冒出来，和种地便签撞在一起
		"net": return day >= 2 and farm._quantity("net") <= 0                    # 领网信（用户自己提的，保留）
		"rod": return day >= 2 and not _has_rod(farm)
		"pet": return day >= 3
		"furniture": return day >= 5
		"old_mine": return day >= 6 and str(farm.area) == "room_smithy"            # 第一次进铁匠铺时黑川当面说
		"barn": return day >= 8 and bool(farm.state.get("barn_old", false))
		"bug_tools": return _bugs(farm).size() >= 3
		"breeding": return _two_of_a_kind(farm)
		"fertilize": return notes.has("harvest") and str(farm.area) == "room_grocery"
	return false


static func _has_rod(farm) -> bool:
	for rod in farm.session.FarmFishing.rods():
		if farm._quantity(str(rod)) > 0: return true
	return false


static func _bugs(farm) -> Array:
	var bugs = farm.state.get("insects", [])
	return bugs if bugs is Array else []


static func _two_of_a_kind(farm) -> bool:
	var seen := {}
	for b in _bugs(farm):
		var sp := str(b.get("species", ""))
		if sp == "": continue
		if seen.has(sp): return true
		seen[sp] = true
	return false


## 一条随手记的文字（技能那种按这一级学会的配方拼）。
static func note_text(farm, id: String) -> String:
	if id.begins_with("skill_"):
		var parts := id.split("_")
		var level := int(parts[parts.size() - 1])
		var skill_id := id.substr(6, id.length() - 6 - str(level).length() - 1)
		return Loc.t("notes.skill", {"names": "、".join(learned_at(farm, skill_id, level)), "level": level})
	if id.begins_with("lore:"):
		var title := id.substr(5)
		for row in farm.session.main_story_status().get("lore", []):
			if str(row.get("id", "")) == id.substr(5): title = str(row.get("title", title))
		return Loc.t("notes.lore", {"title": title})
	if id.begins_with("diary_"):
		return Loc.t("notes.diary", {"season": Loc.t("diary.season." + id.split("_")[1])})
	return Loc.t("notes." + id)


static func todo_text(id: String) -> String:
	return Loc.t("todo." + id)

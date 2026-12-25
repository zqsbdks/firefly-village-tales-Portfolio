extends RefCounted
## 首周引导（2026-11-10，路线图 M1-10 前半，开发定·暂定）：手账便签式的小提示，做法见 docs/gameplay/首周引导.md。
## 这里只管“该不该出哪条”和“看过哪些”；显示、存文件在 farm.gd（_guide_tick、_show_tip、_guide_problem）。
## 不改玩法：只读 farm 上的视图（state、plots、附近的村民和捉虫点）判断。
const Loc = preload("res://runtime/localization.gd")
const World = preload("res://runtime/clear_world.gd")
const Economy = preload("res://runtime/game_economy.gd")

## pad_search（第一次用手柄翻石头提示轻推摇杆）由翻石头近景自己出，这里只登记，好在设置里回看（2026-11-10）。
## [便签, 分组]：day1 首日（翻土→播种→浇水按顺序，出货、睡觉各自判断）、week 首周和第一次碰到、problem 遇到问题。
## 2026-11-13（用户：开局种地教程短一点、只出一遍）：翻土、播种、浇水三条并成一条 day1_farm；加一条斧头、镐子、镰刀第一次用的 day1_tools。
## 看过的便签记在存档里（会话 guide_record 的 tip，每个存档各教一遍），设置文件只留总开关。
## battle_first（第一次斗虫开打时按钮旁边贴的几张便签）由斗虫画面自己出（battle_coach.gd），这里只登记，好记进存档、在设置里回看。
const TIPS := [["day1_seedbag", "day1"], ["day1_farm", "day1"], ["day1_tools", "day1"], ["day1_ship", "day1"], ["day1_sleep", "day1"],
	["week_mail", "week"], ["week_villager", "week"], ["week_insects", "week"], ["week_journal", "week"], ["week_rain", "week"], ["pad_search", "week"],
	["week_fishing", "week"], ["week_stamina", "week"], ["week_dojo", "week"], ["battle_first", "week"], ["week_cooking", "week"], ["week_old_mine", "week"], ["week_ranch", "week"],
	["week_forage", "week"], ["week_trees", "week"], ["week_pet", "week"], ["week_decor", "week"], ["week_greenhouse", "week"], ["week_museum", "week"],
	["prob_bag_full", "problem"], ["prob_stamina", "problem"], ["prob_tool", "problem"], ["prob_keeper", "problem"], ["prob_closed", "problem"],
	["prob_season", "problem"], ["prob_water", "problem"], ["prob_seeds", "problem"],
	["path_cage", "week"], ["path_detail", "week"], ["path_bag", "week"], ["path_practice", "week"]]  # 捉虫到练习赛一路（2026-11-16，farm.gd 的 _insect_path_step 自己出，不走 tick）
## 2026-11-16 用户定：这些教程统一是“翻开奶奶的持家手记的一页”（奶奶知道孙辈要来，提前一点一点写下的）：手写页、页名、小插图、奶奶的口气；
## 只改外观和出处，出不出、什么时候出、只出一次照旧。看过的页收在手账“奶奶的手记”页（notebook.gd _handbook）。
## battle_first（第一次斗虫）由斗虫画面自己的教程讲（battle_coach.gd），讲完调 farm.grandma_page_seen 收进手记；tick 不自动出它。
## path_*（捉虫到练习赛一路）由 farm.gd 的 _insect_path_step 自己出，同样收进手记“虫子”类。
const BATTLE_PAGE := "battle_first"
## 每页的样子（小插图、手写字、旧纸）在 grandma_page.gd。
## 2026-11-16 用户定（覆盖“没解锁的页”方案）：开局手记里只有奶奶亲手写的基础三页（种地、浇水、清理农场），一开始整本可看；
## 其余都是主角往后学到时接着写在后面空白页上的（主角的字迹、墨色，开头写跟谁学的），没学到的不显示、目录不留空位——越写越厚。
const GRANDMA := ["day1_farm", "prob_water", "day1_tools"]
## 目录按内容分类（2026-11-16 用户定，覆盖“奶奶写的 / 我记的”分两部分）：谁写的不分区，靠字迹区分，同一类里奶奶的在前、主角后补的在后。
## 某类一条都还没有就不显示；有新条目时那一类旁边亮小红点，点开看过就灭。触发时机（首日、首周、遇到问题）只在程序里用，不上界面。
const CATEGORY := {"day1_farm": "farm", "prob_water": "farm", "day1_seedbag": "farm", "day1_ship": "farm", "week_rain": "farm",
	"prob_season": "farm", "prob_seeds": "farm", "week_ranch": "farm", "week_trees": "farm", "week_pet": "farm", "week_decor": "farm", "week_greenhouse": "farm",
	"day1_tools": "clear", "prob_tool": "clear",
	"week_old_mine": "wild", "week_forage": "wild",
	"week_fishing": "fish",
	"week_insects": "bugs", "pad_search": "bugs", "path_cage": "bugs", "path_detail": "bugs", "path_bag": "bugs", "path_practice": "bugs",
	"week_dojo": "battle", "battle_first": "battle",
	"week_cooking": "kitchen",
	"week_villager": "village", "week_journal": "village", "week_mail": "village", "prob_keeper": "village", "prob_closed": "village", "week_museum": "village",
	"day1_sleep": "controls", "week_stamina": "controls", "prob_stamina": "controls", "prob_bag_full": "controls"}
const CATEGORIES := ["farm", "clear", "wild", "fish", "bugs", "battle", "kitchen", "village", "controls"]
var read := {}               # 手账里点开看过的页（存档 guide 的 read）


## 这一类里现在有哪些页（奶奶写的一直在，其余要学到过），奶奶的在前。
func pages_in(cat: String) -> Array:
	var ids: Array = CATEGORY.keys().filter(func(id): return CATEGORY[id] == cat and (id in GRANDMA or seen.has(id)))
	ids.sort_custom(func(a, b): return (a in GRANDMA and not b in GRANDMA) or ((a in GRANDMA) == (b in GRANDMA) and ids().find(a) < ids().find(b)))
	return ids


## 谁当面教的（暂定，按人物设定排；当面教的演出以后接 farm.handbook_learn，现在仍按首次教程的时机翻到那页）。
const TEACHER := {"day1_ship": "藤野宗平", "week_villager": "藤野宗平", "week_journal": "藤野宗平",
	"week_insects": "榊怜司", "pad_search": "榊怜司", "week_dojo": "榊怜司", "battle_first": "榊怜司",
	"path_cage": "榊怜司", "path_detail": "榊怜司", "path_bag": "榊怜司", "path_practice": "榊怜司",
	"week_fishing": "滨野庄吉", "week_cooking": "松原莉央", "week_old_mine": "黑川源藏", "week_ranch": "田所澄江",
	"week_forage": "三枝登志", "week_trees": "森田哲夫", "week_pet": "田所澄江", "week_decor": "森田哲夫",
	"week_greenhouse": "森田哲夫", "week_museum": "佐伯史郎"}


static func by_grandma(id: String) -> bool:
	return id in GRANDMA
const SEQUENCE := ["day1_seedbag", "day1_farm"]
## 错误码 -> 便签（第一次碰到时多解释一句怎么办）。材料不够按手上的东西分成水壶空了、种子用完。
const PROBLEMS := {"inventory_full": "prob_bag_full", "insufficient_stamina": "prob_stamina", "wrong_tool": "prob_tool",
	"pickaxe_too_weak": "prob_tool", "gate_tool_required": "prob_tool", "shop_keeper_away": "prob_keeper", "shop_closed": "prob_closed",
	"wrong_season": "prob_season", "season_mismatch": "prob_season", "out_of_season": "prob_season"}
const STAMINA_LOW := 0.2    # 体力低于上限的这一成数时出“快用完了”的便签
const FIRST_DAYS := 3        # 首日便签在前三天里还没学会就照样教
const MAIL_NEAR := 96.0      # 离邮筒 6 格以内才提醒看信
const GAP := 12.0            # 自动出的便签之间至少隔这么多秒
const SHOW_SECONDS := 10.0   # 一条便签显示多久

var enabled := true
var seen := {}               # 看过（或已经会了）的便签
var used := {}               # 这一局里玩家自己做过的事（till、sow、water、ship、sleep、notebook……），不存
var current := ""            # 正在显示的便签
var remaining := 0.0
var last_shown := -1000.0


static func ids() -> Array:
	return TIPS.map(func(t): return t[0])


static func group_of(id: String) -> String:
	for t in TIPS:
		if t[0] == id: return t[1]
	return ""


## 便签文字（输入占位由界面 binds.fill 换成键位）。
static func text(id: String) -> String:
	return Loc.t("guide." + id)


## 奶奶手记里这一页的页名。
static func title(id: String) -> String:
	return Loc.t("guide.page." + id)


func load_from(cfg: ConfigFile) -> void:
	enabled = bool(cfg.get_value("guide", "enabled", true))


## 开新档、读档时按这个存档记的看过哪些（会话 guide_record()；旧档没有就是都没看过）。
func load_record(record: Dictionary) -> void:
	seen.clear()
	used.clear()
	current = ""
	remaining = 0.0
	var tips = record.get("tip", {})
	if tips is Dictionary:
		for id in tips:
			if str(id) in ids(): seen[str(id)] = true
	read.clear()
	var pages = record.get("read", {})
	if pages is Dictionary:
		for id in pages: read[str(id)] = true


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("guide", "enabled", enabled)
	if cfg.has_section_key("guide", "seen"): cfg.erase_section_key("guide", "seen")  # 以前记在设置里，2026-11-13 起记在存档里


func reset() -> void:
	seen.clear()
	current = ""
	remaining = 0.0
	last_shown = -1000.0


func note(what: String) -> void:
	used[what] = true


## 每隔一会儿问一次：现在该出哪条（空就是不出）。已经会了的顺手记成看过，不打断。now 是界面的累计秒数。
func tick(farm, now: float) -> String:
	if not enabled: return ""
	# 到了现场才有用的两条（拿着竿站到水边、拿着网走到虫旁边）不排队：别的便签刚出过、还挂着也立刻换上
	# （2026-11-16 走查：钓鱼便签被起床那条挤掉，第一次钓鱼全程没有说明）
	for id in ["week_fishing", "week_insects"]:
		if seen.has(id) or current == id or _known(farm, id): continue
		if _due(farm, id, int(farm.state.get("day", 1))): return id
	if remaining > 0.0 or now - last_shown < SHOW_SECONDS + GAP: return ""  # 上一条收起后再隔 GAP 秒（2026-11-16：原来从贴出算起，收起 2 秒就能出下一条）
	var day := int(farm.state.get("day", 1))
	if day <= FIRST_DAYS:
		for id in SEQUENCE:
			if seen.has(id): continue
			if _known(farm, id):
				seen[id] = true
				continue
			if _due(farm, id, day): return id
			break
	for id in ["day1_tools", "day1_ship", "day1_sleep", "week_stamina", "week_mail", "week_villager", "week_insects", "week_fishing", "week_journal", "week_rain",
			"week_dojo", "week_cooking", "week_old_mine", "week_ranch", "week_forage", "week_trees", "week_pet", "week_decor", "week_greenhouse", "week_museum"]:
		if seen.has(id): continue
		if _known(farm, id):
			seen[id] = true
			continue
		if _due(farm, id, day): return id
	return ""


## 第一次碰到这个问题时该出的便签（空就是不出）。
func problem_tip(farm, code: String) -> String:
	if not enabled: return ""
	var id := str(PROBLEMS.get(code, ""))
	if code == "insufficient_items": id = "prob_water" if int(farm.tool) == 3 else ("prob_seeds" if int(farm.tool) == 4 else "")
	if id == "" or seen.has(id): return ""
	return id


func shown(id: String, now: float) -> void:
	seen[id] = true
	current = id
	remaining = SHOW_SECONDS
	last_shown = now


## 已经会了：玩家自己做过，或者状态上已经做到了。
func _known(farm, id: String) -> bool:
	var plots: Dictionary = farm.plots
	match id:
		# 打开种子袋（《开局与玩法解锁》第四节，主线会话 2026-11-12）：视图 seed_bag 为 true 是还没开；开过、旧档没有都是 false
		"day1_seedbag": return used.has("seed_bag_open") or not bool(farm.state.get("seed_bag", false))
		"day1_farm": return used.has("water") or plots.values().any(func(p): return p.get("watered", false))
		"day1_tools": return used.has("wild_chop") or used.has("clear_obstacle") or used.has("debris_hit")
		"day1_ship": return used.has("ship") or not farm.state.get("shipping", {}).get("lines", []).is_empty()
		"day1_sleep": return used.has("sleep") or int(farm.state.get("day", 1)) > 1
		"week_notebook": return true  # 2026-11-12 去掉：第一晚开场里就翻开《流萤手记》扉页教过了
		"week_insects": return used.has("capture")
		"week_fishing": return used.has("fish_finish")
		"week_forage": return used.has("forage_gather") or used.has("wind_pick")
		"week_trees": return used.has("tree_plant") or used.has("wild_plant")
		"week_pet": return used.has("pet_care") or used.has("pet_play")
		"week_decor": return used.has("decor_place")
		"week_museum": return used.has("museum_donate") or used.has("museum_donate_insect")
	return false


func _due(farm, id: String, day: int) -> bool:
	var plots: Dictionary = farm.plots
	var on_farm: bool = str(farm.area) == World.FARM
	match id:
		"day1_seedbag": return true  # 开场演完就出（人在农场或家里都行，文字不写“在屋里醒来”）
		"day1_farm": return on_farm and not str(farm.state.get("weather", "")) in ["rain", "storm"]
		# 第一次拿起斧头、镐子或镰刀（种地那条看过以后）
		"day1_tools": return seen.has("day1_farm") and (int(farm.tool) in [0, 1] or str(farm.held_id) == str(farm.SICKLE))
		"day1_ship": return day <= 7 and _has_shippable(farm)
		"day1_sleep": return day == 1 and int(farm.state.get("minute", 360)) >= 1080
		"week_mail": return on_farm and farm.session.unread_letters() > 0 and farm.player != null and farm.player.position.distance_to(farm.Map.farm_point("邮筒")) <= MAIL_NEAR  # 走到信箱附近才提醒（2026-11-16：原来在远处田里播种播到一半弹出来）
		"week_notebook": return day >= 2
		"week_villager": return str(farm._nearby_npc()) != ""
		# 《开局与玩法解锁》第四节（2026-11-12）：捉虫便签拿到捕虫网后、第一次走到草丛边才出（没网时草丛提示由虫子会话做）
		"week_insects": return farm._quantity("net") > 0 and str(farm._nearby_capture()) != ""
		# 钓鱼：拿到钓竿后第一次走到水边（钓竿第 2 天起在滨野渔具摊拿，野外会话做）
		"week_fishing": return farm._is_rod(str(farm.held_id)) and _near_water(farm)  # 2026-11-16 走查：手里拿着钓竿站到水边才出（原来背包里有竿、跑过桥就弹，真去钓鱼时已经算看过了）
		# 下面四条是“第一次开放”：条件先按现在看得到的状态（暂定），各会话的解锁接口做好后换
		"week_dojo": return not farm.state.get("insect_bag", {}).get("ids", []).is_empty()       # 虫包里有虫了，斗虫馆让进
		"week_cooking": return str(farm.area) in ["home", "home_2f"] and str(farm._home_spot()) == "stove" and _cooking_open(farm)
		"week_old_mine": return str(farm._world_act().get("id", "")) == "mine"                    # 走到打开了的旧矿入口
		"week_ranch": return _animal_count(farm) > 0                                                  # 有了第一只鸡、牛
		"week_journal": return day >= 3 and not str(farm.area) in ["home", "home_2f", "home_upstairs"]  # 出了门再提（原来起床就贴，把到了现场的便签挤掉）
		# 体力第一次快用完（低于上限两成，2026-11-13 主管定，28 天试玩：玩家不知道能吃东西补体力）：教拿着食物按使用键吃。
		"week_stamina": return float(farm.state.get("stamina", 0)) < STAMINA_LOW * float(maxi(1, int(farm.state.get("max_stamina", 100))))
		"week_rain": return str(farm.state.get("weather", "")) in ["rain", "storm"] and plots.values().any(func(p): return str(p.get("crop", "")) != "")
		"week_forage": return day >= 2 and (not str(farm._nearby_forage()).is_empty() or not str(farm._nearby_hand_debris()).is_empty())
		"week_trees": return str(farm._fruit_species(str(farm.held_id))) != "" or str(farm.Map.seed_species(str(farm.held_id))) != ""
		"week_pet": return not farm.state.get("livestock", {}).get("pet", {}).is_empty()
		"week_decor": return _has_decor_item(farm)
		"week_greenhouse": return str(farm.area) == "greenhouse"
		"week_museum": return str(farm.area) in ["museum_1f", "museum_2f", "museum_aquarium"]
	return false


func _has_decor_item(farm) -> bool:
	for slot in farm.state.get("inventory", []):
		if farm.GameConfig.DECOR.has(str(slot.get("id", ""))): return true
	return false


## 手里有没有钓竿（哪一根都算）
func _has_rod(farm) -> bool:
	for rod in farm.session.FarmFishing.rods():
		if farm._quantity(str(rod)) > 0: return true
	return false


## 站在能钓鱼的水边
func _near_water(farm) -> bool:
	if farm.player == null: return false
	if str(farm.area) == World.FARM and farm.Map.near_water(farm.player.position, farm.cleared): return true
	return World.fishing_site_near(str(farm.area), farm.player.position, farm.player.facing) != ""


## 灶台能不能用：农牧会话把灶台挂在松原莉央的料理信后面（2026-11-12）；会话给出开关前照现在算能用
func _cooking_open(farm) -> bool:
	if farm.session.has_method("cooking_unlocked"): return bool(farm.session.cooking_unlocked())
	return not bool(farm.state.get("kitchen", {}).get("locked", false))


func _animal_count(farm) -> int:
	var animals = farm.state.get("livestock", {}).get("animals", [])
	return animals.size() if animals is Array or animals is Dictionary else 0


## 背包里有没有能卖的收获（不算工具、水、种子、鱼饵）；按售价表判断，不看人站在哪。
func _has_shippable(farm) -> bool:
	for item in farm.state.get("inventory", []):
		var id := str(item.get("id", ""))
		if id in ["water", "bait"] or id.ends_with("_seed"): continue
		if str(Economy.item_metadata(id).get("category", "")) in ["tool", "animal_tool"]: continue
		if Economy.quote_price(id, int(item.get("quality", 0)), 1).get("ok", false): return true
	return false

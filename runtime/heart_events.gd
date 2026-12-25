extends RefCounted
const StoryText = preload("res://runtime/story_text.gd")
## 好感剧情（2026-11-07）：config/heart_events.json，由 tools/data/build_heart_events.py 从 docs/gameplay/好感剧情剧本/ 生成。
## 照星露谷：心级到了、前一段看过，走进剧情那张图时季节、天气、星期、日期、时段都对上就演，演完才记进好感核心的 stories。
## 过节那天只演写明在节日里的剧情；一次只演一段，几个人同时该演时按编号先后。触发条件是开发侧照剧本文字对的，暂定。
const PATH = "res://config/heart_events.json"
const Social = preload("../core/social_progression.gd")
const Loc = preload("res://runtime/localization.gd")
static var _cfg := {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_cfg = parsed if parsed is Dictionary and parsed.get("events") is Dictionary else {"events": {}}
	return _cfg


static func event(id: String) -> Dictionary:
	return config().events.get(id, {})


## 剧情里递给玩家的东西（2026-11-22 主管定，第一处是恒介 2 心的布袋和豆种）：台词里 {"t": "give", "items": {物品中文名: 数量}, "text": 旁白}，结算时按名字换运行编号。
## 照演出的走法（story_view.gd 的 _next_line、choose）按玩家选过的选项走一遍，收集走到的 give；seen、partner 是演出用的同一套判断。
## 选项序号对不上就当没走到。
static func given_items(id: String, choices: Array, seen: Callable, partner: Callable) -> Dictionary:
	var out := {}
	var chosen: Array = []
	var queue: Array = event(id).get("lines", []).duplicate(true)
	var at := 0
	while not queue.is_empty():
		var line: Dictionary = queue.pop_front()
		if line.has("if_chose") and not chosen.any(func(t): return str(line.if_chose) in str(t)): continue
		if line.has("if_seen") and not seen.call(str(line.if_seen)): continue
		if line.has("if_unseen") and seen.call(str(line.if_unseen)): continue
		if line.has("if"):
			queue = line.get("lines" if partner.call(line["if"]) else "else", []) + queue
			continue
		match str(line.get("t", "")):
			"give":
				for item in line.get("items", {}): out[str(item)] = int(out.get(str(item), 0)) + int(line.items[item])
			"choice":
				if at >= choices.size(): break
				var i := int(choices[at]); at += 1
				var options: Array = line.get("options", [])
				if i < 0 or i >= options.size(): break
				chosen.append(str(options[i].get("text", "")))
				queue = options[i].get("lines", []).duplicate(true) + queue
	return out


static func id_for(npc: String, heart: int) -> String:
	return "%s.heart_%02d" % [npc, heart]


static func _ints(values: Variant) -> Array:
	return values.map(func(v): return int(v)) if values is Array else []


static func seen(event_id: String, npcs: Dictionary) -> bool:
	var e := event(event_id)
	return not e.is_empty() and int(e.heart) in _ints(npcs.get(e.npc, {}).get("stories", []))


## 读档时，只有配置过跨人前置的段落可以在已看心级中留空。
static func can_defer(npc: String, heart: int) -> bool:
	return not event(id_for(npc, heart)).get("trigger", {}).get("after_events", []).is_empty()


## bind 把人物与本次的权威快照附在心级参数之后；触发与结算用相同判据。
static func waiting(heart: int, npc: String, npcs: Dictionary) -> bool:
	var required: Array = event(id_for(npc, heart)).get("trigger", {}).get("after_events", [])
	return required.any(func(id): return not seen(id, npcs))


## 剧情那张图、那个时候对不对得上。c：day、minute、season、weather、festival；rest：这人的休息日（星期几，0 是周一）。
static func matches(t: Dictionary, area: String, c: Dictionary, rest: Array) -> bool:
	if str(t.get("area", "")) != area: return false
	var seasons: Array = t.get("seasons", [])
	if not seasons.is_empty() and not str(c.season) in seasons: return false
	var weather: Array = t.get("weather", [])
	if not weather.is_empty() and not str(c.weather) in weather: return false
	var weekday: int = (int(c.day) - 1) % 7
	var weekdays := _ints(t.get("weekdays", []))
	if not weekdays.is_empty() and not weekday in weekdays: return false
	if t.get("rest_day", false) and not weekday in (_ints(rest) if not rest.is_empty() else [5, 6]): return false
	var day_of_season: int = (int(c.day) - 1) % 28 + 1
	var days := _ints(t.get("days", []))
	if days.size() == 2 and (day_of_season < days[0] or day_of_season > days[1]): return false
	if str(c.get("festival", "")) != "" and not t.get("festival_day", false): return false
	return int(c.minute) >= int(t.get("from", 0)) and int(c.minute) < int(t.get("to", 0))


## 走进 area 时该演的剧情编号（没有为 ""）。npcs：好感核心存档里的 npcs；rest：编号 → 休息日。
static func due(area: String, c: Dictionary, npcs: Dictionary, rest: Dictionary) -> String:
	var ids: Array = npcs.keys()
	ids.sort()
	for npc in ids:
		var heart := Social.next_story(npcs[npc], int(c.day), waiting.bind(npc, npcs))
		if heart == 0: continue
		var e := event(id_for(str(npc), heart))
		if not e.is_empty() and matches(e.trigger, area, c, rest.get(npc, [])): return id_for(str(npc), heart)
	return ""


## 玩家起的名字、农场名（2026-11-09 新建人物时起，存在存档的 profile 里；会话开局、读档时设好）。没起名的旧存档用“你”。
## 农场名空着表示用默认名（主管 2026-11-10 定）：显示时按当前语言翻（简中“流萤农场”，2026-11-16 前是“清透农场”）；老存档里写死的名字照原样显示。
static var player_name := ""
static var farm_name := ""


static func set_names(person: String, farm: String) -> void:
	player_name = person
	farm_name = farm


## 演出用的台词：按选过的选项、看过的剧情挑出要演的句子，换掉玩家名、农场名。
static func text(s: String) -> String:
	return s.replace("{玩家名}", player_name if player_name != "" else "你").replace("{农场名}", farm_display(farm_name))


## 农场名怎么显示：起了名就用起的名，空着用当前语言的默认名。
static func farm_display(farm: String) -> String:
	return farm if farm != "" else Loc.wrap("ui.create.farm_default", "流萤农场")


## 婚礼过场（2026-11-07 编写，2026-11-09 授权润色；原件没有婚礼的写法）：清源神社拜殿前的神前婚礼，宫司朝仓正臣主持，村长藤野宗平说一句。
## 婚礼那天早上看完日报演，只是过场，不记存档。
static func wedding(spouse: String, spouse_name: String) -> Dictionary:
	var priest := "npc.asakura_masaomi"
	var mayor := "npc.fujino_sohei"
	return {"npc": spouse, "heart": 0, "title": "婚礼", "backdrop": true, "trigger": {"area": "misake"}, "cast": [spouse, priest, mayor], "lines": [
		{"t": "narr", "text": StoryText.text("清源神社的拜殿前。村里的人都来了，站满了参道两边。")},
		{"t": "say", "who": priest, "name": "朝仓正臣", "text": StoryText.text("今天，%s与你在神前结为夫妇。请上前来。") % spouse_name},
		{"t": "narr", "text": StoryText.text("宫司念完祝词。你和%s各饮了三口神酒，交换了戒指。") % spouse_name},
		{"t": "say", "who": mayor, "name": "藤野宗平", "text": StoryText.text("流萤村又多了一户人家。往后的日子，大家多照应。")},
		{"t": "say", "who": spouse, "name": spouse_name, "text": StoryText.text("……以后，也请多关照。")},
		{"t": "narr", "text": StoryText.text("%s的东西已经搬进了农场的家。") % spouse_name}]}

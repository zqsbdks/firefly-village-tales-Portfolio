extends RefCounted
## 随身灯规则（2026-11-22，读 config/carry_lamp_rules.json）：有哪几种灯、各自对应的物品和光。
## 用户定删换装后，随身灯不再手选：背包里有哪几盏灯，就自动带着最亮的那盏（runtime/game_session.gd 的 carry_lamp），没有就不带。

const PATH := "res://config/carry_lamp_rules.json"
static var _rules := {}


static func rules() -> Dictionary:
	if _rules.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_rules = parsed if parsed is Dictionary else {"lamps": []}
	return _rules


## 随身灯（不含 hidden 的，hidden 是留好接口、还不出现的）
static func lamps(include_hidden := false) -> Array:
	return (rules().get("lamps", []) as Array).filter(func(l): return include_hidden or not l.get("hidden", false))


static func lamp(id: String) -> Dictionary:
	for l in rules().get("lamps", []):
		if str(l.get("id", "")) == id: return l
	return {}


## 亮度：光照距离（灯笼 radius，手电 length）× energy
static func brightness(l: Dictionary) -> float:
	var light: Dictionary = l.get("light", {})
	return float(light.get("radius", light.get("length", 0.0))) * float(light.get("energy", 1.0))


## has_item(物品 id) -> bool：拥有的灯里最亮那盏的 id，一盏都没有返回 ""
static func brightest(has_item: Callable) -> String:
	var best := ""
	var best_score := -1.0
	for l in lamps():
		var item := str(l.get("item", ""))
		if item == "" or not has_item.call(item): continue
		if brightness(l) > best_score:
			best_score = brightness(l)
			best = str(l.id)
	return best

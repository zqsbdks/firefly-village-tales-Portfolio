extends RefCounted
## NPC 名册（内容接入阶段②）：56 名原 NPC 的稳定身份、家庭、暧昧关系、偶数心事件与奇数心心愿 ID。
## 数据由 tools/data/build_npc_roster.py 从 NPC V4.1 身份锁定资料生成，这里只读取和校验，不改写人物设定。
## 可婚只看原名册的 marriage_candidate，且必须是成年人；儿童、青少年永远不能恋爱，也不随游戏年份成年。
## 普通 NPC 有 1、3、5、7、9 心心愿与 2～10 心事件；可婚 NPC 延长到 19 心心愿与 20 心事件。

const PATH = "res://config/npc_roster.json"
const ADULT_STAGES = ["年轻成年人", "成熟成年人", "老年人"]

static var _cache: Dictionary = {}

static func data() -> Dictionary:
	if _cache.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		var problem = validate(parsed)
		if problem != "":
			push_error("npc_roster invalid: " + problem)
			return {}
		_cache = parsed
	return _cache

static func ids() -> Array:
	return data().get("people", []).map(func(p): return str(p.id))

static func person(id: String) -> Dictionary:
	for p in data().get("people", []):
		if p.id == id: return p
	return {}

static func romanceable(id: String) -> bool:
	var p = person(id)
	return not p.is_empty() and bool(p.marriage_candidate) and bool(p.adult)

static func top_heart(id: String) -> int:
	return 20 if romanceable(id) else 10

static func event_ids(id: String) -> Array:
	var out = []
	for heart in range(2, top_heart(id) + 1, 2): out.append("%s.heart_%02d" % [id, heart])
	return out

static func wish_ids(id: String) -> Array:
	var out = []
	for heart in range(1, top_heart(id), 2): out.append("%s.wish_%02d" % [id, heart])
	return out

static func retired(old_id: String) -> Dictionary:
	return data().get("retired", {}).get(old_id, {})

## 返回第一个问题的说明；空字符串表示通过。
static func validate(d: Variant) -> String:
	if not d is Dictionary or int(d.get("version", 0)) != 1: return "version"
	for key in ["people", "households", "romance_edges", "event_ids", "wish_ids"]:
		if not d.get(key) is Array or d[key].is_empty(): return "missing_" + key
	var homes = {}
	for h in d.households:
		if not h is Dictionary or not str(h.get("id", "")).begins_with("home.") or homes.has(h.id): return "household"
		homes[h.id] = true
	var people = {}
	for p in d.people:
		if not p is Dictionary or not str(p.get("id", "")).begins_with("npc.") or people.has(p.id): return "person_id"
		if not homes.has(p.get("household_id")) or not p.get("name") is String or str(p.name).is_empty(): return "person_" + str(p.id)
		if not p.get("marriage_candidate") is bool or not p.get("adult") is bool or bool(p.adult) != (p.get("life_stage") in ADULT_STAGES): return "stage_" + str(p.id)
		if p.marriage_candidate and not p.adult: return "minor_candidate_" + str(p.id)
		people[p.id] = p
	for e in d.romance_edges:
		if not e is Dictionary or not people.has(e.get("a")) or not people.has(e.get("b")) or e.a == e.b: return "romance_edge"
	var events = {}
	var wishes = {}
	for id in people:
		var top = 20 if people[id].marriage_candidate and people[id].adult else 10
		for heart in range(2, top + 1, 2): events["%s.heart_%02d" % [id, heart]] = true
		for heart in range(1, top, 2): wishes["%s.wish_%02d" % [id, heart]] = true
	if d.event_ids.size() != events.size() or d.event_ids.any(func(x): return not events.has(x)): return "event_ids"
	if d.wish_ids.size() != wishes.size() or d.wish_ids.any(func(x): return not wishes.has(x)): return "wish_ids"
	if not d.get("retired") is Dictionary: return "retired"
	for old in d.retired:
		if str(old).begins_with("npc.") or not people.has(d.retired[old].get("role_successor")): return "retired_" + str(old)
	return ""

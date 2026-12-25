extends RefCounted
## 日程活动配哪个补画动作（2026-11-22，规则 config/villager_work_poses.json）：扫地、写字、站着干活；对不上返回 -1。

const PATH := "res://config/villager_work_poses.json"
static var _rules: Array = []
static var _cache := {}


static func pose_for(activity: String) -> int:
	if activity == "": return -1
	if _cache.has(activity): return _cache[activity]
	if _rules.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_rules = data.get("rules", []) if data is Dictionary else []
	var out := -1
	for r in _rules:
		if (r.words as Array).any(func(w): return activity.contains(str(w))) and not (r.get("not", []) as Array).any(func(w): return activity.contains(str(w))):
			out = int(r.pose)
			break
	_cache[activity] = out
	return out

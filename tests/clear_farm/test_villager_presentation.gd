extends SceneTree
## 静态人物模板与旧投影逐字同值，动态日程、坐标、交谈和公开副本仍独立。
## 2026-11-09 复查定稿后日程、生日、喜好的状态字样改成“开发定（用户 2026-11-09 授权）”，旧实现副本跟着改。
## 2026-11-12 投影加了 stance（姿势），旧实现副本跟着加。
## 2026-11-16 站着的人有小动作（runtime/villager_idle.gd）：位置按 _locate_all（站着走动的人互相不踩同一格），投影加 idle_face、idle、idle_kind，旧实现副本跟着改。
const Villagers = preload("res://runtime/villagers.gd")
var checks := 0
var failures := 0

class CountingVillage extends "res://runtime/villagers.gd":
	var profile_builds := 0
	func _build_character_profile(id: String) -> Dictionary:
		profile_builds += 1
		return super._build_character_profile(id)

class LegacyVillage extends "res://runtime/villagers.gd":
	func view(context: Variant) -> Dictionary:
		var c := _ctx(context)
		if not c.ok: return c
		var out := []
		var all := _locate_all(c)
		for id in ids():
			var p := person(id)
			var at: Dictionary = all[id]
			var visible: bool = at.area != ""
			var t: Dictionary = _state.talks[id]
			var where := str(place(str(at.place)).get("name", "节日会场" if at.act == FESTIVAL_ACT else ""))
			# 11-18 村民在家按房间活动：家里的分区（厨房、客厅等）显示“某家·厨房”，对照实现同步这一条
			if where == "" and VillagerHome.is_home_subplace(str(p.get("room", "")), str(at.place)):
				var home_title := str(place(str(p.get("home", ""))).get("name", "")).get_slice("·", 0)
				where = VillagerHome.subplace_name(str(at.place), home_title)
			out.append({"id": id, "name": p.name, "role": p.role, "identity": p.role, "area": at.area, "position": [at.pos.x, at.pos.y],
				"destination": [at.to_pos.x, at.to_pos.y] if at.has("to_pos") else [at.pos.x, at.pos.y], "location_id": at.place,
				"location_name": ("去" + str(where)) if at.walking and at.act != FESTIVAL_ACT else str(where), "activity": ("赶路" if at.get("running", false) else "在路上") if at.walking and at.act != FESTIVAL_ACT else str(at.act),
				"face": at.get("face", ""),
				"idle_face": at.get("idle_face", ""), "idle": at.get("idle", ""), "idle_kind": at.get("idle_kind", ""), "idle_moving": at.get("strolling", false),
				"stance": "" if at.walking else stance_of(str(at.area), str(at.place), str(at.act)),  # 2026-11-12 村民生活改造加的姿势（停用时恒为空）
				"running": at.get("running", false),
				"available": visible and at.act != SLEEP, "asleep": at.act == SLEEP, "walking": at.walking, "visible": visible,
				"portrait_color": p.color, "can_knock": false, "provisional": true, "content_notice": config().content_notice,
				"schedule_status": "开发定（用户 2026-11-09 授权）", "met": bool(t.met), "talked_today": int(t.day) == int(c.day),
				"birthday_status": "开发定（用户 2026-11-09 授权）", "birthday_known": person(id).has("birthday"), "birthday": int(person(id).get("birthday", 0)), "preferences_status": "开发定（用户 2026-11-09 授权）"})
		return {"ok": true, "characters": out}


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func ctx(day: int = 2, minute: float = 600.0, weather: String = "sun", extra: Dictionary = {}) -> Dictionary:
	var season: String = ["spring", "summer", "autumn", "winter"][((day - 1) / 28) % 4]
	var result := {"day": day, "minute": minute, "season": season, "weather": weather}
	result.merge(extra, true)
	return result

func same_view(village, legacy, context: Dictionary, label: String) -> void:
	var actual: Dictionary = village.view(context)
	var expected: Dictionary = legacy.view(context)
	check(actual.get("ok", false) and JSON.stringify(actual) == JSON.stringify(expected), label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var village := CountingVillage.new()
	var legacy := LegacyVillage.new()
	check(village.configure().ok and legacy.configure().ok, "两种村民投影配置成功")
	same_view(village, legacy, ctx(), "首次投影的字段、顺序和数值与旧实现逐字相同")
	check(village.profile_builds == 56, "首轮每名人物只构建一次静态模板")
	var profile: Dictionary = village._character_profiles[Villagers.ids()[0]]
	for minute in [360.0, 430.25, 600.125, 900.5, 1400.0, 1500.0]:
		same_view(village, legacy, ctx(2, minute), "精确分钟变化仍用原定位公式：%s" % minute)
	for weather in ["rain", "storm", "hail", "wind", "fog"]:
		same_view(village, legacy, ctx(2, 600.25, weather), "天气即时更新日程：" + weather)
	same_view(village, legacy, ctx(86, 870.25, "snow"), "冬季雪天日程同值")
	var spouse: String = Villagers.ids().filter(func(id): return Villagers.romance(id))[0]
	same_view(village, legacy, ctx(2, 400.25, "sun", {"rel": {spouse: "married"}}), "婚后位置不从静态资料取值")
	var appointment := {spouse: {"from": 620, "to": 720, "place": Villagers.person(spouse).home}}
	same_view(village, legacy, ctx(2, 650.125, "sun", {"appointments": appointment}), "约会位置即时更新")
	same_view(village, legacy, ctx(2, 370.25, "sun", {"repairs": 7, "repaired": ["ruin_01", "ruin_02", "ruin_03", "ruin_04", "ruin_05", "ruin_06", "ruin_07"], "unlocked": ["cedar_forest"]}), "修复和解锁变化更新动态日程")
	for festival in Villagers.config().festivals:
		var extra := {"festival": festival, "repairs": 7, "unlocked": ["mirror_lake"]}
		same_view(village, legacy, ctx(2, 800.25, "sun", extra), "节日位置和朝向同值：" + str(festival))
	check(village.profile_builds == 56 and is_same(profile, village._character_profiles[Villagers.ids()[0]]), "天气、分钟和日程变化复用静态模板")
	var context := ctx()
	var normalized: Dictionary = village._ctx(context)
	var walk_found := false
	for id in Villagers.ids():
		for leg in village._plan(id, normalized):
			if leg.route.is_empty() or float(leg.arr) - float(leg.dep) < 1.0: continue
			var minute := (float(leg.arr) + float(leg.dep)) * 0.5
			var a: Dictionary = village.where(id, ctx(2, minute))
			var b: Dictionary = village.where(id, ctx(2, minute + 0.125))
			if a.area != b.area or a.pos == b.pos: continue
			same_view(village, legacy, ctx(2, minute), "行走中的分数分钟位置同值")
			same_view(village, legacy, ctx(2, minute + 0.125), "连续分数分钟仍推进位置")
			walk_found = true
			break
		if walk_found: break
	check(walk_found, "真实日程包含可验证的连续行走段")
	var public: Dictionary = village.view(context)
	public.characters[0].name = "调用者改名"
	public.characters[0].position[0] = -9999
	public.characters[0].destination[0] = -9999
	public.characters.pop_back()
	same_view(village, legacy, context, "修改公开人物、两组坐标和数组不污染模板或下一次投影")
	var initial: Dictionary = village.snapshot()
	var candidate := CountingVillage.new()
	check(candidate.configure().ok, "候选村民单独配置")
	var saved: Dictionary = initial.duplicate(true)
	var npc: String = Villagers.ids()[0]
	saved.day = 2
	saved.talks[npc].met = true
	saved.talks[npc].day = 2
	saved.talks[npc].count = 1
	check(candidate.restore(saved, context).ok, "候选恢复自己的交谈状态")
	check(candidate.view(context).characters[0].met, "候选投影读取候选交谈状态")
	same_view(village, legacy, context, "候选恢复没有泄漏到原村民投影")
	check(village.restore(saved, context).ok and legacy.restore(saved, context).ok, "两种投影恢复同一交谈状态")
	same_view(village, legacy, context, "恢复后交谈标志立即更新")
	same_view(village, legacy, ctx(3), "跨日 talked_today 即时变化")
	check(village.profile_builds == 56, "交谈、恢复和跨日不重建静态资料")
	var invalid: Dictionary = saved.duplicate(true)
	invalid.talks[npc].met = false
	check(not village.restore(invalid, context).ok, "非法恢复仍拒绝")
	same_view(village, legacy, context, "失败恢复不污染已提交投影")
	check(village.configure().ok and legacy.configure().ok, "重新配置成功")
	same_view(village, legacy, context, "重新配置重置交谈并重建静态模板")
	check(village.profile_builds == 112 and not is_same(profile, village._character_profiles[Villagers.ids()[0]]), "重新配置确实失效静态模板")
	check(village.view({}) == legacy.view({}), "无效上下文仍按原样拒绝")
	print("VILLAGER PRESENTATION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

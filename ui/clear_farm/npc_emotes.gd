extends RefCounted
## 村民头顶气泡什么时候冒（2026-11-16，用户：“村民头上的那个气泡，我好像没看到”；村民日程设计.md：“村民之间在地图上闲聊只用朝向、动作、头顶表情”）。
## 规则都在 config/villager_emotes.json：按在做的事隔一阵冒一次、两人闲聊一来一往、天气和节日、对着主角的反应、同屏上限和间隔。
## 纯表现：只读界面已经拿到的村民信息（在哪、在做什么、姿势），只往气泡组件（ui/components/emote_bubbles.gd）里塞请求；
## 不进存档，不碰日程和好感。界面每隔一小会儿调一次 tick()，停着（弹窗、过场）时不调。
const RuleTables = preload("res://runtime/rule_tables.gd")

var rng := RandomNumberGenerator.new()
var _clock := 0.0
var _next := {}    # 人 → 下次按“在做的事”冒的时刻
var _last := {}    # 人 → 上次冒的时刻（同一个人两次之间的最短间隔）
var _chat := {}    # "甲|乙" → {at 下次冒的时刻, who 该谁, left 这一轮还剩几句}
var _react := {}   # "反应|人" → 这个反应的冷却到什么时候
var _near := {}    # 人 → 上一次主角在不在跟前（走近的那一下才反应；拿着东西的反应用的距离）
var _near_friend := {}   # 同上，熟人反应用的距离
var _close := {}   # 人 → 主角贴着他已经多少秒
var _idle_was := {}  # 人 → 上次看到的小动作状态（走到柜台前、转身整理货架的那一下早点冒）
var _dt := 0.0


static func rules() -> Dictionary:
	return RuleTables.villager_emotes()


## 按“在做的事”认规则、认闲聊词都是逐条比字符串，每人每次都比一遍太贵（2026-11-16 卡顿：村民刷新那一帧约 2 毫秒）。
## 结果按（睡没睡、姿势、在做的事）记住；规则表换了（测试里改表）就清掉重算。
static var _rule_cache := {}
static var _chat_cache := {}
static var _cache_of: Dictionary = {}
static func _caches() -> void:
	var t := rules()
	if not is_same(t, _cache_of):
		_cache_of = t
		_rule_cache.clear()
		_chat_cache.clear()


func reset() -> void:
	_clock = 0.0
	for d in [_next, _last, _chat, _react, _near, _near_friend, _close, _idle_was]: d.clear()


## 这个人现在按哪一条“在做的事”冒气泡（没有对得上的返回空）。row：{activity 在做的事, stance 姿势, asleep 睡着}。
static func activity_rule(row: Dictionary) -> Dictionary:
	_caches()
	var act := str(row.get("activity", ""))
	var key := "%s|%s|%s" % [bool(row.get("asleep", false)), str(row.get("stance", "")), act]
	if not _rule_cache.has(key): _rule_cache[key] = _find_rule(row, act)
	return _rule_cache[key]


static func _find_rule(row: Dictionary, act: String) -> Dictionary:
	for r in rules().get("activities", {}).get("rows", []):
		if r.get("asleep", false) and bool(row.get("asleep", false)): return r
		if str(r.get("stance", "")) != "" and str(r.stance) == str(row.get("stance", "")): return r
		for w in r.get("words", []):
			if act.contains(str(w)): return r
	return {}


## 这两个人算不算在闲聊：都站定、醒着、离得够近，而且在做同一件事，或至少一人在做的事带闲聊的词、以“和、找、跟……”开头。
static func chatting(a: Dictionary, b: Dictionary) -> bool:
	var c: Dictionary = rules().get("chat", {})
	if bool(a.get("walking", false)) or bool(b.get("walking", false)) or bool(a.get("asleep", false)) or bool(b.get("asleep", false)): return false
	if str(a.get("stance", "")) == "soak" or str(b.get("stance", "")) == "soak": return false
	if Vector2(a.pos).distance_to(Vector2(b.pos)) > float(c.get("distance", 30)): return false
	# 两个人在同一处做同一件事（“饭后散步”“周五小聚”）就是一起的
	if bool(c.get("same_activity", true)) and str(a.get("activity", "")) != "" and str(a.get("activity", "")) == str(b.get("activity", "")): return true
	return _chatty(str(a.get("activity", ""))) or _chatty(str(b.get("activity", "")))


## 这件在做的事带不带闲聊的词、是不是“和、找、跟……”开头（记住结果）。
static func _chatty(act: String) -> bool:
	_caches()
	if _chat_cache.has(act): return _chat_cache[act]
	var c: Dictionary = rules().get("chat", {})
	var yes := false
	for w in c.get("words", []):
		if act.contains(str(w)): yes = true
	for w in c.get("with", []):
		if act.begins_with(str(w)): yes = true
	_chat_cache[act] = yes
	return yes


## 走一小段时间。actors：眼前这张图上看得见的村民 [{id, pos, activity, stance, walking, asleep, stars, birthday}]；
## ctx：{player 主角位置, weather 天气, season 季节, minute 一天里第几分钟, outdoors 这张图淋不淋雨, festival 今天过节, held_tier 可调用（村民编号 → 主角手里那样东西他是哪一档，不知道返回空）}。
## 返回 {fired: [[人, 气泡, 原因]], facing: {人: 朝向}}（闲聊的两人面朝对方；界面只给站着、没有固定朝向的人用）。
func tick(delta: float, actors: Array, ctx: Dictionary, emotes) -> Dictionary:
	var out := {"fired": [], "facing": {}}
	if delta <= 0.0 or emotes == null: return out
	_dt = minf(delta, 1.0)
	_clock += _dt
	var t: Dictionary = rules()
	var lim: Dictionary = t.get("limits", {})
	var player: Vector2 = ctx.get("player", Vector2.INF)
	var here := []
	var seen := {}
	for a in actors:
		if Vector2(a.pos).distance_to(player) > float(lim.get("reach", 150)): continue
		here.append(a)
		seen[str(a.id)] = true
	for d in [_next, _near, _near_friend, _close, _idle_was]:
		for id in d.keys():
			if not seen.has(id): d.erase(id)
	_player_reactions(here, ctx, t.get("player", {}), emotes, out)
	var talking := _chat_turns(here, t.get("chat", {}), lim, emotes, out)
	# 按在做的事（天气、节日、生日盖过它）
	for a in here:
		var id := str(a.id)
		if talking.has(id): continue
		var rule := _ambient_rule(a, ctx, t)
		# 小动作（villager_idle.gd）：走到柜台前结账、在货架前看货、店主转身整理货架、走路被挡住等人让开时换成表里 idle 那一节的气泡；刚变成这个状态时早点冒
		var idle := str(a.get("idle", ""))
		var idle_row: Variant = t.get("idle", {}).get(idle)
		if rule.is_empty() and not idle_row is Dictionary:
			_next.erase(id)
			_idle_was[id] = idle
			continue
		if idle_row is Dictionary and str(_idle_was.get(id, "")) != idle and _next.has(id):
			_next[id] = minf(float(_next[id]), _clock + _between(t.get("idle", {}).get("react", [0.4, 1.2])))
		_idle_was[id] = idle
		if not _next.has(id):
			_next[id] = _clock + _between(lim.get("first_delay", [2, 7]))
			continue
		if _clock < float(_next[id]): continue
		if _can_fire(id, lim, emotes):
			var mood := _mood(a, ctx, rule, t) if not idle_row is Dictionary else ""
			var pick := _pick(idle_row.emotes) if idle_row is Dictionary else _pick(rule.get("emotes", {}))
			_fire(id, mood if mood != "" else pick, (("idle_" + idle) if idle_row is Dictionary else str(rule.get("id", rule.get("name", "")))) if mood == "" else "mood_" + mood, lim, emotes, out)
			_next[id] = _clock + _between(rule.get("every", [10, 16]))
		else:
			_next[id] = _clock + rng.randf_range(1.0, 2.5)   # 人太多、刚冒过：过一会儿再看
	return out


func _ambient_rule(a: Dictionary, ctx: Dictionary, t: Dictionary) -> Dictionary:
	var w: Dictionary = t.get("weather", {})
	if bool(a.get("asleep", false)): return activity_rule(a)
	if bool(a.get("birthday", false)): return t.get("player", {}).get("birthday", {})
	if bool(ctx.get("outdoors", false)) and bool(a.get("walking", false)) and str(ctx.get("weather", "")) in w.get("rain_walk", {}).get("weather", []):
		return w.rain_walk
	if bool(ctx.get("festival", false)): return w.get("festival", {})
	return activity_rule(a)


## 顺带的感觉（冷、热、饿了）：轮到按“在做的事”冒时，条件对上就按机会换成这一个。只换活动那几条，天气、节日、生日不换。
func _mood(a: Dictionary, ctx: Dictionary, rule: Dictionary, t: Dictionary) -> String:
	var rid := str(rule.get("id", ""))
	if rid == "" or bool(a.get("asleep", false)): return ""
	var minute := int(ctx.get("minute", -1))
	for m in t.get("moods", {}).get("rows", []):
		if rid in m.get("skip", []): continue
		if bool(m.get("outdoors", false)) and not bool(ctx.get("outdoors", false)): continue
		if m.has("seasons") and not str(ctx.get("season", "")) in m.seasons: continue
		if m.has("minutes") and (minute < int(m.minutes[0]) or minute >= int(m.minutes[1])): continue
		if rng.randf() < float(m.get("chance", 0.0)): return str(m.get("emote", ""))
	return ""


## “在做什么”的专用气泡图不在时，按表里的后备挑一个现有的心情气泡。
func _resolve(emote: String, emotes) -> String:
	if emote == "" or emotes.has_art(emote): return emote
	var back: Variant = rules().get("fallback", {}).get(emote)
	if not back is Dictionary: return ""
	var usable := {}
	for k in back:
		if emotes.has_art(k): usable[k] = back[k]
	return _pick(usable)


## 对着主角的反应：走近熟人、拿着他最爱或讨厌的东西走近、贴着他站太久。
func _player_reactions(here: Array, ctx: Dictionary, p: Dictionary, emotes, out: Dictionary) -> void:
	var player: Vector2 = ctx.get("player", Vector2.INF)
	var friend: Dictionary = p.get("friend", {})
	var held: Dictionary = p.get("held", {})
	var blocked: Dictionary = p.get("blocked", {})
	var held_tier: Variant = ctx.get("held_tier")
	for a in here:
		var id := str(a.id)
		var dist := Vector2(a.pos).distance_to(player)
		var asleep := bool(a.get("asleep", false))
		# 贴着他站太久
		if not asleep and dist <= float(blocked.get("distance", 13)):
			_close[id] = float(_close.get(id, 0.0)) + _dt
			if float(_close[id]) >= float(blocked.get("seconds", 2.5)) and _cooled("blocked", id):
				_close[id] = 0.0
				_react["blocked|" + id] = _clock + float(blocked.get("again", 10))
				_fire(id, str(blocked.get("emote", "question")), "blocked", {}, emotes, out)
		else:
			_close.erase(id)
		# 走近的那一下：拿着东西的反应和熟人的反应各按各的距离算“走近”（慢慢走过来时两个距离不是同一帧跨过去的）
		var near_h := dist <= float(held.get("distance", 44))
		var near_f := dist <= float(friend.get("distance", 40))
		var edge_h := near_h and not bool(_near.get(id, false))
		var edge_f := near_f and not bool(_near_friend.get(id, false))
		_near[id] = near_h
		_near_friend[id] = near_f
		if asleep or not (edge_h or edge_f): continue
		var tier := str(held_tier.call(id)) if held_tier is Callable else ""
		var has_taste: bool = held.get("tiers", {}).has(tier)
		if edge_h and has_taste and _cooled("held", id):
			_react["held|" + id] = _clock + float(held.get("again", 30))
			_fire(id, str(held.tiers[tier]), "held_" + tier, {}, emotes, out)
		if edge_f and not has_taste and int(a.get("stars", 0)) >= int(friend.get("stars", 4)) and _cooled("friend", id):
			_react["friend|" + id] = _clock + float(friend.get("again", 45))
			if rng.randf() < float(friend.get("chance", 0.7)):
				_fire(id, "heart" if int(a.get("stars", 0)) >= int(friend.get("heart_stars", 8)) else "happy", "friend", {}, emotes, out)


func _cooled(kind: String, id: String) -> bool:
	return _clock >= float(_react.get(kind + "|" + id, 0.0))


## 两人闲聊：配成对（离得最近的先配），轮流冒。返回在聊的人。
func _chat_turns(here: Array, c: Dictionary, lim: Dictionary, emotes, out: Dictionary) -> Dictionary:
	var talking := {}
	var pairs := []
	var reach := float(c.get("distance", 30))
	for i in here.size():
		for j in range(i + 1, here.size()):
			var d := Vector2(here[i].pos).distance_to(Vector2(here[j].pos))
			if d <= reach and chatting(here[i], here[j]): pairs.append([d, i, j])
	pairs.sort()
	var alive := {}
	for p in pairs:
		var a: Dictionary = here[p[1]]
		var b: Dictionary = here[p[2]]
		var ia := str(a.id)
		var ib := str(b.id)
		if talking.has(ia) or talking.has(ib): continue
		talking[ia] = true
		talking[ib] = true
		var dx: float = Vector2(b.pos).x - Vector2(a.pos).x
		var dy: float = Vector2(b.pos).y - Vector2(a.pos).y
		if absf(dx) >= absf(dy):
			out.facing[ia] = "right" if dx > 0 else "left"
			out.facing[ib] = "left" if dx > 0 else "right"
		else:
			out.facing[ia] = "down" if dy > 0 else "up"
			out.facing[ib] = "up" if dy > 0 else "down"
		var key := ia + "|" + ib if ia < ib else ib + "|" + ia
		alive[key] = true
		if not _chat.has(key):
			_chat[key] = {"at": _clock + rng.randf_range(0.6, 2.0), "who": ia if rng.randf() < 0.5 else ib, "left": int(round(_between(c.get("turns", [3, 5]))))}
			continue
		var st: Dictionary = _chat[key]
		if _clock < float(st.at): continue
		var who := str(st.who)
		if emotes.busy(who) or emotes.visible_count() >= int(lim.get("max_bubbles", 4)):
			st.at = _clock + rng.randf_range(0.5, 1.2)
			continue
		var say := _pick(c.get("emotes", {}))
		if rng.randf() < float(c.get("own_activity", 0.0)):   # 有时冒自己在做的事（一起喝酒的人聊着也冒喝酒）
			var own := activity_rule(a if who == ia else b)
			if not own.is_empty(): say = _pick(own.get("emotes", {}))
		_fire(who, say, "chat", lim, emotes, out)
		st.who = ib if who == ia else ia
		st.left = int(st.left) - 1
		if int(st.left) <= 0:
			st.left = int(round(_between(c.get("turns", [3, 5]))))
			st.at = _clock + _between(c.get("pause", [6, 10]))
		else:
			st.at = _clock + _between(c.get("turn", [2.6, 4.0]))
	for key in _chat.keys():
		if not alive.has(key): _chat.erase(key)
	return talking


func _can_fire(id: String, lim: Dictionary, emotes) -> bool:
	if emotes.busy(id) or emotes.visible_count() >= int(lim.get("max_bubbles", 4)): return false
	return not _last.has(id) or _clock - float(_last[id]) >= float(lim.get("actor_gap", 9))


func _fire(id: String, emote: String, why: String, lim: Dictionary, emotes, out: Dictionary) -> void:
	emote = _resolve(emote, emotes)
	if emote == "": return
	if emotes.trigger(id, emote, 0, float(lim.get("seconds", rules().get("limits", {}).get("seconds", 2.4)))):
		_last[id] = _clock
		out.fired.append([id, emote, why])


func _between(range_: Variant) -> float:
	if range_ is Array and range_.size() >= 2: return rng.randf_range(float(range_[0]), float(range_[1]))
	return float(range_) if (range_ is float or range_ is int) else 0.0


func _pick(weights: Dictionary) -> String:
	var total := 0.0
	for k in weights: total += float(weights[k])
	if total <= 0.0: return ""
	var roll := rng.randf() * total
	for k in weights:
		roll -= float(weights[k])
		if roll <= 0.0: return str(k)
	return str(weights.keys()[weights.size() - 1])

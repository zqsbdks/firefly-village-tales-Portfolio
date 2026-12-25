extends RefCounted
## 斗虫对战流程（用户 2026-11-09 确认，docs/gameplay/斗虫对战流程.md；数值暂定）：一场比赛里谁先派、一次派一只、
## 赢的虫留在台上接着打（体力不回满、伤势照旧）、输的一方看着它后派，打到一方派完或输光为止。所有斗虫通用。
## 只管派虫的轮次和每对之间带过去的血量、伤势；斗盆里怎么打仍由 battle_arena 结算。随机只用传入的种子，同输入同结果。
## 赛前不看对手：view() 只给已经派上台的对手虫的样子（种类、体型、系），其余只有剩几只。
const Arena = preload("battle_arena.gd")
var _sides: Array = [] ## 每方 {"roster": {编号: 斗虫一方}, "order": [编号…]}
var _state: Dictionary = {}
var _rng := RandomNumberGenerator.new()

static func _fail(code: String) -> Dictionary: return {"ok": false, "error": code}

## player、rival：双方能派的虫（完整的斗虫一方，id 不重复）；options：limit 每方最多派几只（0 为不限），
## rival_tier 对手的难度档（决定它怎么挑虫），first 强制谁先派（测试用，0 我方、1 对方）。
func configure(player: Array, rival: Array, seed_value: int, options: Dictionary = {}) -> Dictionary:
	if not _sides.is_empty(): return _fail("match_single_use")
	if player.is_empty() or rival.is_empty(): return _fail("empty_roster")
	var seen := {}
	for side in [player, rival]:
		var entry := {"roster": {}, "order": []}
		for actor in side:
			var error := Arena.validate_actor(actor)
			if error != "": return _fail(error)
			if seen.has(actor.id): return _fail("duplicate_actor_id")
			seen[actor.id] = true
			entry.roster[actor.id] = actor.duplicate(true); entry.order.append(actor.id)
		_sides.append(entry)
	var limit := int(options.get("limit", 0))
	if limit < 0 or limit > 12: return _fail("invalid_limit")
	var tier := int(options.get("rival_tier", 1))
	if tier < 1 or tier > 10: return _fail("invalid_rival_tier")
	_rng.seed = seed_value
	var first: int = int(options.first) if options.has("first") and int(options.first) in [0, 1] else (0 if _rng.randf() < 0.5 else 1)
	_state = {"first": first, "turn": first, "phase": "dispatch", "stage": ["", ""], "hp": {}, "injuries": {}, "tactics": {}, "same_species": bool(options.get("same_species", false)), "blind": bool(options.get("blind", false)), "no_grass": bool(options.get("no_grass", false)),
		"lost": [[], []], "sent": [[], []], "pairs": [], "winner": -1, "limit": limit, "tier": tier}
	return {"ok": true, "first": first}

func snapshot() -> Dictionary: return _state.duplicate(true)
func phase() -> String: return str(_state.get("phase", ""))
func turn() -> int: return int(_state.get("turn", -1))
func winner() -> int: return int(_state.get("winner", -1))
func on_stage(side: int) -> String: return str(_state.stage[side])

## 这一方还能派的虫（没输过、没超出只数限制；已经在台上的不算）。
func available(side: int) -> Array:
	var out := []
	var sent: Array = _state.sent[side]
	for id in _sides[side].order:
		if id in _state.lost[side] or id == _state.stage[side]: continue
		if int(_state.limit) > 0 and not id in sent and sent.size() >= int(_state.limit): continue
		# 一族：派过一只以后只能派同一种虫。
		if _state.get("same_species", false) and not sent.is_empty() and str(_sides[side].roster[id].get("species", "")) != str(_sides[side].roster[sent[0]].get("species", "")): continue
		out.append(id)
	return out

## 派一只上台（tactic 是这只虫这一对暗中选的打法，可为空）。双方都在台上后进入 ready，可以开打。
func dispatch(side: int, id: String, tactic: Dictionary = {}) -> Dictionary:
	if phase() != "dispatch": return _fail("not_dispatching")
	if side != turn(): return _fail("not_your_turn")
	if not id in available(side): return _fail("insect_unavailable")
	if not tactic.is_empty() and not preload("battle_tactics.gd").valid_playstyle(tactic): return _fail("invalid_tactic")
	_state.stage[side] = id
	if not tactic.is_empty(): _state.tactics[id] = tactic.duplicate()
	else: _state.tactics.erase(id)
	if not id in _state.sent[side]: _state.sent[side].append(id)
	if _state.stage[1 - side] == "": _state.turn = 1 - side
	else: _state.phase = "ready"; _state.turn = -1
	return {"ok": true, "phase": phase()}

## 对手挑虫（对战流程：档位低的随手派，档位高的会挑克制台上那只的虫；开发定（用户 2026-11-09 授权））：
## 1～3 档随手挑；4～5 档一半随手、一半挑克制；6 档起挑克制（系别能克台上那只的优先，再看属性总量）。台上没虫时挑最强的一只（档位 4 以下随手）。
func rival_pick(side: int = 1) -> String:
	var pool := available(side)
	if pool.is_empty(): return ""
	var tier := int(_state.tier)
	var roll := _rng.randf()
	var smart := tier >= 6 or (tier >= 4 and roll < 0.5)
	if not smart: return str(pool[mini(pool.size() - 1, int(floor(_rng.randf() * pool.size())))])
	var foe_id := "" if _state.get("blind", false) else on_stage(1 - side)
	var best := ""; var top := -1e9
	for id in pool:
		var me: Dictionary = _sides[side].roster[id]
		var score := _budget(me.stats)
		if foe_id != "":
			var foe: Dictionary = _sides[1 - side].roster[foe_id]
			score *= Arena.element_multiplier(me.element, foe.element) / Arena.element_multiplier(foe.element, me.element)
		if score > top: top = score; best = id
	return best

static func _budget(stats: Dictionary) -> float:
	return float(stats["血量"]) * 0.2 + float(stats["攻击"]) + float(stats["防御"]) + float(stats["耐久"]) + float(stats["速度"]) + float(stats["敏捷"])

## 这一对的双方（左我方、右对方），带上之前留下的血量比例、伤势和这一对选的打法；对方自动引草（规则见 battle_arena）。
func pair_actors() -> Array:
	if phase() != "ready": return []
	var out := []
	for side in 2:
		var id := on_stage(side)
		var actor: Dictionary = _sides[side].roster[id].duplicate(true)
		if _state.hp.has(id): actor["hp_ratio"] = float(_state.hp[id])
		if _state.injuries.has(id): actor["injuries"] = _state.injuries[id].duplicate(true)
		actor.erase("tactic")
		if _state.tactics.has(id): actor["tactic"] = _state.tactics[id].duplicate()
		elif _sides[side].roster[id].has("tactic") and side == 1: actor["tactic"] = _sides[side].roster[id].tactic.duplicate()
		if side == 1: actor["auto_grass"] = true
		if _state.get("no_grass", false): actor["no_grass"] = true
		out.append(actor)
	_state.phase = "fight"
	return out

## 一对打完：赢的留在台上带着剩下的血，输的下台；平局两只都下台。输的一方接着后派；一方没虫可派时比赛结束。
func finish_pair(arena_snapshot: Dictionary) -> Dictionary:
	if phase() != "fight": return _fail("not_fighting")
	var result: Dictionary = arena_snapshot.get("result", {})
	if result.is_empty(): return _fail("pair_not_finished")
	var ids := [on_stage(0), on_stage(1)]
	for side in 2:
		var actor: Dictionary = arena_snapshot.actors[side]
		_state.hp[ids[side]] = clampf(float(actor.hp) / maxf(1.0, float(actor.stats["血量"])), 0.0, 1.0)
		if actor.has("injuries"): _state.injuries[ids[side]] = actor.injuries.duplicate(true)
	var won := -1
	for side in 2:
		if str(result.get("winner", "")) == str(arena_snapshot.actors[side].id): won = side
	var losers := [0, 1] if won == -1 else [1 - won]
	for side in losers:
		_state.lost[side].append(ids[side]); _state.stage[side] = ""
	if _state.get("blind", false):
		_state.stage = ["", ""] # 盲派：赢的虫也回到队里重新选
	_state.pairs.append({"ids": ids, "winner": won, "reason": str(result.get("reason", "")), "seconds": float(result.get("seconds", 0.0))})
	var out := [_state.stage[0] == "" and available(0).is_empty(), _state.stage[1] == "" and available(1).is_empty()]
	if out[0] or out[1]:
		_state.phase = "done"
		if out[0] and out[1]:
			# 平局后两边都没虫：输掉的只数多的一方输，一样多算对方赢（开发定）。
			_state.winner = 1 if _state.lost[0].size() >= _state.lost[1].size() else 0
		else: _state.winner = 1 if out[0] else 0
		return {"ok": true, "done": true, "winner": winner()}
	_state.phase = "dispatch"
	_state.turn = 0 if _state.get("blind", false) else (losers[0] if losers.size() == 1 else int(_state.first))
	return {"ok": true, "done": false, "turn": turn()}

## 认输：整场比赛算输（和收虫不同，收虫只输这一对）。
func concede(side: int) -> Dictionary:
	if phase() == "done": return _fail("match_over")
	_state.phase = "done"; _state.winner = 1 - side
	return {"ok": true, "winner": winner()}

## 界面看得到的：轮到谁、台上双方（对方只给样子）、各剩几只、每对结果。赛前不显示对手阵容。
func view(side: int = 0) -> Dictionary:
	var stage := []
	for s in 2:
		var id := on_stage(s)
		if id == "": stage.append({}); continue
		var actor: Dictionary = _sides[s].roster[id]
		stage.append({"id": id, "label": str(actor.get("label", "")), "species": str(actor.get("species", "")), "size": float(actor.get("size", 1.0)),
			"element": str(actor.element), "hp_ratio": float(_state.hp.get(id, 1.0))})
	return {"phase": phase(), "turn": turn(), "first": int(_state.first), "stage": stage, "winner": winner(), "blind": bool(_state.get("blind", false)), "no_grass": bool(_state.get("no_grass", false)),
		"left": [available(0).size() + (1 if on_stage(0) != "" else 0), available(1).size() + (1 if on_stage(1) != "" else 0)],
		"available": available(side), "pairs": _state.pairs.duplicate(true), "hp": _state.hp.duplicate()}

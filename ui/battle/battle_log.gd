extends RefCounted
## 一场斗虫的对局记录（2026-11-09）：画面边播边从核心事件里记，给榊怜司写战报、给片山文挑解说时机、给回放打分。
## 只读事件和快照，不影响结算。0 是玩家这边，1 是对手。

const Arena = preload("res://core/battle_arena.gd")
const Loc = preload("res://runtime/localization.gd")
const LIMBS := {"legs":"insect.limb.leg", "wings":"ui.injury.wing", "jaws":"ui.injury.jaw"}

var sides: Array = [_side(), _side()]
var winner := -1
var elements := ["", ""]
var hp_ratio := [1.0, 1.0]
var duration := 0.0
var _energy_max := [0.0, 0.0]


static func _side() -> Dictionary:
	return {"damage": 0.0, "hits": 0, "crits": 0, "misses": 0, "dodges": 0, "flips": 0, "flipped_them": 0, "severed": [],
		"adv_hits": 0, "adv_taken": 0, "tired": 0.0, "teases": 0, "moves": {}}


## 这一下的属性克制倍率（攻击招的系对防守方的系）。普通攻击按无属性。
static func advantage(event: Dictionary, state: Dictionary) -> float:
	var actors: Array = state.get("actors", [])
	var a := int(event.get("attacker", -1)); var b := int(event.get("target", -1))
	if a < 0 or b < 0 or a >= actors.size() or b >= actors.size() or a == b: return 1.0
	var element := "neutral"
	for skill in actors[a].get("skills", []):
		if str(skill.get("id", "")) == str(event.get("skill", "")): element = str(skill.get("element", "neutral"))
	return Arena.defense_multiplier(element, actors[b])


## 断掉的部位按当前语言呈现：legs L0 → 左前腿，wings R → 右翅，jaws L → 左颚。
static func part_label(sever: Dictionary) -> String:
	var part := str(sever.get("part", "")); var key := str(sever.get("key", ""))
	var side := Loc.t("ui.injury.side.left" if key.begins_with("L") else "ui.injury.side.right")
	if part == "legs" and key.length() > 1: return side + Loc.t("insect.limb." + ["front","mid","hind"][clampi(int(key.substr(1)), 0, 2)])
	return side + Loc.t(LIMBS[part]) if LIMBS.has(part) else side + part


func consume(events: Array, state: Dictionary, dt: float) -> void:
	duration += dt
	var actors: Array = state.get("actors", [])
	for i in mini(2, actors.size()):
		var a: Dictionary = actors[i]
		elements[i] = str(a.get("element", ""))
		var hp_max := float(a.get("stats", {}).get("血量", 1.0))
		hp_ratio[i] = clampf(float(a.get("hp", 0.0)) / maxf(hp_max, 0.001), 0.0, 1.0)
		var energy := float(a.get("energy", 0.0))
		_energy_max[i] = maxf(_energy_max[i], energy)
		if _energy_max[i] > 0.0 and energy / _energy_max[i] < 0.2 and hp_ratio[i] > 0.0: sides[i].tired += dt
	for e in events:
		var a := int(e.get("attacker", -1)); var b := int(e.get("target", -1))
		if a < 0 or a > 1 or b < 0 or b > 1: continue
		var move := str(e.get("move", e.get("kind", "")))
		sides[a].moves[move] = int(sides[a].moves.get(move, 0)) + 1
		if e.get("miss", false):
			sides[a].misses += 1; sides[b].dodges += 1
			continue
		var dmg := float(e.get("damage", 0.0))
		if dmg > 0.0:
			sides[a].damage += dmg; sides[a].hits += 1
			if e.get("critical", false): sides[a].crits += 1
			if advantage(e, state) > 1.01: sides[a].adv_hits += 1; sides[b].adv_taken += 1
		if e.has("flip"): sides[b].flips += 1; sides[a].flipped_them += 1
		if e.has("sever"): sides[b].severed.append(part_label(e.sever))
	if winner < 0 and actors.size() >= 2:
		if hp_ratio[0] <= 0.0: winner = 1
		elif hp_ratio[1] <= 0.0: winner = 0
	var result: Dictionary = state.get("result", {})
	if winner < 0 and result.has("winner"):
		var w = result.winner
		if w is int or w is float: winner = int(w)
		elif actors.size() >= 2 and str(w) != "draw": winner = 0 if str(w) == str(actors[0].get("id", "")) else 1


func tease(side: int) -> void:
	if side >= 0 and side <= 1: sides[side].teases += 1

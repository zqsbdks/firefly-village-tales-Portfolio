extends RefCounted
## 淘汰赛签表（周六擂台赛、斗虫大会通用；用户 2026-11-09 确认）：4 或 8 人单败，半决赛输的两人并列第三。
## 只管谁对谁、谁晋级、名次；每一场怎么打由会话决定（玩家那场真打，其余按实力掷骰）。随机只用传入的种子。
## 存档存 snapshot()，读档用 valid() 核对后 restore()。
const PLAYER := "player"
var _state: Dictionary = {}

static func _fail(code: String) -> Dictionary: return {"ok": false, "error": code}

## entrants：参赛者编号（玩家写 "player"），4 或 8 个、不重复；按种子洗牌后排签。
func configure(entrants: Array, seed_value: int) -> Dictionary:
	if not entrants.size() in [4, 8]: return _fail("bracket_size")
	var seen := {}
	for e in entrants:
		if not e is String or e == "" or seen.has(e): return _fail("bracket_entrant")
		seen[e] = true
	var order := entrants.duplicate()
	var rng := RandomNumberGenerator.new(); rng.seed = seed_value
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = order[i]; order[i] = order[j]; order[j] = tmp
	_state = {"entrants": order, "round": 0, "pairs": _pairs(order), "winners": [], "lost": {}, "champion": ""}
	return {"ok": true}

static func _pairs(names: Array) -> Array:
	var out := []
	for i in range(0, names.size(), 2): out.append([names[i], names[i + 1]])
	return out

func restore(state: Dictionary) -> void: _state = state.duplicate(true)
func snapshot() -> Dictionary: return _state.duplicate(true)
func done() -> bool: return str(_state.get("champion", "")) != ""
func round_index() -> int: return int(_state.get("round", 0))

## 这一轮里谁还没打完（对手编号；已经决出的跳过）。
func pending() -> Array:
	var out := []
	for i in _state.pairs.size():
		if i >= _state.winners.size() or str(_state.winners[i]) == "": out.append(i)
	return out
## 某人这一轮的对手（没在这一轮或已打完返回空）。
func opponent_of(name: String) -> String:
	for i in pending():
		var pair: Array = _state.pairs[i]
		if pair[0] == name: return str(pair[1])
		if pair[1] == name: return str(pair[0])
	return ""
func alive(name: String) -> bool: return not _state.lost.has(name)

## 记一场的胜负：winner 必须在这一轮还没打完的某一对里。
func record(winner: String) -> Dictionary:
	for i in pending():
		var pair: Array = _state.pairs[i]
		if winner in pair:
			while _state.winners.size() < _state.pairs.size(): _state.winners.append("")
			_state.winners[i] = winner
			var loser: String = pair[1] if pair[0] == winner else pair[0]
			_state.lost[loser] = round_index()
			return {"ok": true, "loser": loser}
	return _fail("not_pending")

## 这一轮都打完就进下一轮；只剩一人就是冠军。
func advance() -> bool:
	if not pending().is_empty() or done(): return false
	var winners: Array = _state.winners.duplicate()
	if winners.size() == 1:
		_state.champion = winners[0]
		return true
	_state.round = round_index() + 1
	_state.pairs = _pairs(winners); _state.winners = []
	return true

## 名次：冠军 1、决赛输 2、半决赛输 3（并列）、更早输 5（8 人签）；还没决出返回 0。
func placing(name: String) -> int:
	if str(_state.get("champion", "")) == name: return 1
	if not _state.lost.has(name): return 0
	var rounds := 3 if _state.entrants.size() == 8 else 2
	var out_round := int(_state.lost[name])
	if out_round == rounds - 1: return 2
	if out_round == rounds - 2: return 3
	return 5

## 存档核对：参赛者是给定的那些，轮次、对阵、胜者、出局都对得上。
static func valid(state: Variant, allowed: Array) -> bool:
	if not state is Dictionary or state.size() != 6: return false
	for key in ["entrants", "round", "pairs", "winners", "lost", "champion"]:
		if not state.has(key): return false
	if not state.entrants is Array or not state.entrants.size() in [4, 8]: return false
	for e in state.entrants:
		if not e is String or not e in allowed or state.entrants.count(e) != 1: return false
	if not (state.round is int or state.round is float) or int(state.round) < 0 or int(state.round) > 2: return false
	if not state.pairs is Array or state.pairs.is_empty() or not state.winners is Array or state.winners.size() > state.pairs.size(): return false
	for pair in state.pairs:
		if not pair is Array or pair.size() != 2 or not pair[0] in state.entrants or not pair[1] in state.entrants: return false
	for w in state.winners:
		if not w is String or (w != "" and not w in state.entrants): return false
	if not state.lost is Dictionary or not state.champion is String: return false
	for k in state.lost:
		if not k in state.entrants or not (state.lost[k] is int or state.lost[k] is float): return false
	return state.champion == "" or state.champion in state.entrants

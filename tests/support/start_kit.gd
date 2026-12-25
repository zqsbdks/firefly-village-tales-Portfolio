extends RefCounted
## 测试帮手（2026-11-12）：清透农场开局改成只给镰刀、锄头、镐子、斧头、水壶，种子在家里床边的种子袋里
## （docs/gameplay/开局与玩法解锁.md）。原来的测试是照老开局写的（开局就有捕虫网、钓竿、芜菁种子 8、土豆种子 4；鱼饵 11-12 起 main 也不送了），
## give_old 把这几样补进背包，标成已经见过（不算新得到）。
## 测开局本身、捉虫解锁、送竿这些的测试直接 new_game，不调它。
const OLD_KIT := [["net", 1], ["rod", 1], ["turnip_seed", 8], ["potato_seed", 4]]

static func give_old(s) -> bool:
	var doc = JSON.parse_string(s.ledger.to_json())
	var ids := []
	for pair in OLD_KIT:
		doc.state.slots.append({"id": pair[0], "quantity": pair[1], "quality": 0})
		ids.append(pair[0])
	var known = s._acquisition().observe(doc.state.domains[s.NS].acquisition_history, ids, [])
	if not known.ok: return false
	doc.state.domains[s.NS].acquisition_history = known.candidate
	var candidate = s._ledger()
	if not candidate.load_json(JSON.stringify(doc)).get("ok", false): return false
	s.ledger = candidate
	return true

extends SceneTree
## 难度档逐档标定（2026-11-10，开发定：按用户 11-01 的原目标重新标定 DUEL_TIER_FACTORS）。
## 用法：Godot --headless --path . -s tools/test/battle_tier_calib.gd -- <档> <系数,系数,...｜-1 用配置> <玩家虫,...> <每种局数> <输出文件>
## 玩家虫：wild 刚抓的同种同级野虫；mid 中等培养（个体七成、每项喂上限的一半：六项轮流 4、3 点、本种打法熟练度一半）；full 满培养（个体满、每项喂到上限 NOURISH_CAP、打法熟练度满）。
## 每行输出：档、系数、玩家虫、胜率、局数。各档可以开多个进程并行跑。
const Session = preload("res://runtime/game_session.gd")
const Arena = preload("res://core/battle_arena.gd")
const Config = preload("res://runtime/game_config.gd")
const LEVEL := 7
const NAMES := ["七星瓢虫", "铃虫", "菜粉蝶", "日本弓背蚁", "无霸勾蜓", "大刀螳螂", "日本独角仙", "蝇虎", "日本蜜蜂", "赤条蝽", "东亚飞蝗", "鼠妇", "油蝉", "盲蛛", "稻蝗", "星天牛"]
var s

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var tier := int(a[0]); var factors := Array(a[1].split(",")).map(func(x): return float(x))
	var kinds := Array(a[2].split(",")); var rounds := int(a[3]); var file := a[4]
	s = Session.new(); s.configure_map("clear_farm")
	var lines := []
	for factor in factors:
		for kind in kinds:
			var wins := 0.0; var games := 0
			for n in NAMES.size():
				var id := str(s.InsectLife.Catalog.species_id(NAMES[n]))
				var me := player(id, kind, NAMES[n])
				var rival = s._duel_actor([id, LEVEL], tier, "tier|%s|%d" % [NAMES[n], tier], factor)
				if me.is_empty() or rival.is_empty(): continue
				var r := series(me, rival.actor, rounds, tier * 101 + n)
				wins += r[0]; games += r[1]
			var line := "%d\t%.3f\t%s\t%.1f\t%d" % [tier, factor, kind, 100.0 * wins / maxi(1, games), games]
			print(line); lines.append(line)
	var f := FileAccess.open(file, FileAccess.WRITE); f.store_string("\n".join(lines) + "\n")
	quit()

func player(id: String, kind: String, name: String) -> Dictionary:
	if kind == "wild":
		var w = s._rival_actor(id, LEVEL, "tier_wild", "tier_wild|%s" % name)
		return {} if w.is_empty() else w.actor
	var q := 0.7 if kind == "mid" else 1.0
	var limit := int(s.Insects.NOURISH_CAP); var k := 0
	var bug = s.InsectLife.generated("tier_wild", id, "tier_wild|%s" % name)
	if bug.is_empty(): return {}
	bug["nourish"] = {}
	for attr in s.Insects.ATTRS:
		var span = s.InsectLife.core_config().species_data[id].range[attr]
		bug.stats[attr] = int(round(float(span[0]) + (float(span[1]) - float(span[0])) * q))
		bug.nourish[attr] = limit if kind == "full" else (int(ceil(limit / 2.0)) if k % 2 == 0 else int(limit / 2))
		k += 1
	bug.level = LEVEL
	var box = s.Insects.new(s.InsectLife.core_config(), 42)
	var reg = box.register(bug)
	if not reg.ok:
		push_error("register " + str(reg)); return {}
	var stats = box.stats(bug.id)
	var cap = s.BattlePassive.resolve(id)
	var actor := {"id": "me", "element": bug.element, "stats": stats.values, "affection": 0, "passive": cap.passive, "skills": s.InsectLife.battle_skills(s.InsectLife.skills_for(id, LEVEL))}
	s._fighter_traits(actor, str(bug.id), id)
	s.BattlePassive.apply(actor, id)
	actor["tactic"] = {"id": {"brawler": "guard", "skirmisher": "skirmish", "scrapper": "grapple"}.get(str(actor.style), "assault"), "skill": 0.5 if kind == "mid" else 1.0}
	return actor

func play(left: Dictionary, right: Dictionary, seed_value: int) -> Dictionary:
	var a := left.duplicate(true); var b := right.duplicate(true)
	a.id = "L"; b.id = "R"
	var arena = Arena.new()
	var setup = arena.configure(a, b, Config.arena(), seed_value)
	if not setup.ok:
		push_error("configure " + str(setup.error)); return {}
	while arena.snapshot().result.is_empty(): arena.advance(0.5)
	return arena.snapshot()

func series(left: Dictionary, right: Dictionary, rounds: int, salt: int) -> Array:
	var wins := 0.0; var games := 0
	for r in rounds:
		for swap in [false, true]:
			var snap := play(right if swap else left, left if swap else right, 7001 + r * 7919 + salt)
			if snap.is_empty(): continue
			var winner := str(snap.result.winner)
			games += 1
			if winner == "draw": wins += 0.5
			elif winner == ("R" if swap else "L"): wins += 1.0
	return [wins, games]

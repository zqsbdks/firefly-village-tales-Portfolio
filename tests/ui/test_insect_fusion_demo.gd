extends SceneTree

const Demo = preload("res://runtime/insect_fusion_demo.gd")
const Rig = preload("res://ui/components/insect_rig.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	create_timer(300.0, true, false, true).timeout.connect(func(): quit(124))
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func run() -> void:
	for row in [["076", "028", 42, 3, false], ["003", "001", 42, 3, false], ["088", "036", 8, 21, true]]:
		var d := Demo.assemble(row[0], row[1], row[2]) if row[4] else Demo.replay_v2(row[0], row[1], row[2])
		check(d.has("layout"), "assemble %s %s" % [row, d.get("error", "")])
		if not d.has("layout"): continue
		var plan: Dictionary = d.plan
		check(plan.can_fly == (not row[4]) and d.quality.issues.is_empty(), "旧样能飞；蜈蚣借窄翅翼载过大")
		var fighter := Demo.fighter(d)
		var size: float = Demo.EngineV3.SCALES[int(plan.grade)-1] if row[4] else plan.body_px / 200.0
		check(fighter.body.legs == row[3] and fighter.size == size, "body grade and actual limb count")
		check(fighter.skills.size() == 4 and fighter.passive_name == plan.passive, "four moves and one passive")
		for move in fighter.skills:
			check(move.id in plan.skills and not plan.excluded.has(move.id), "legal equipped move")
		var rig := Rig.new()
		var handle := "fusion://test"
		Rig.memory_layouts[handle] = d.layout
		root.add_child(rig)
		rig.setup({"rig": handle})
		check(rig.legs.size() == int(row[3]) * 2 and rig.wings.size() == 2, "live paired limbs and wings")
		rig.pose("idle", 0)
		var wing: Node2D = rig.wings[1]
		var rest := wing.transform
		rig.wings_open(1, 1)
		check(not wing.transform.is_equal_approx(rest), "wing animation")
		if row[0] == "003":
			check(rig.horns.size() == 2 and d.layout.parts.has("extra_H"), "forehead horn plus jaws")
			var jaw: Node2D = rig.horns[1]
			var before := jaw.rotation
			rig._jaws(30)
			check(not is_equal_approx(before, jaw.rotation), "jaw joint opens")
		if row[0] == "076":
			check(plan.excluded.has("举重") and not plan.skills.has("举重"), "parent move rejected without mandibles")
			check(not plan.tags.has("角") and not plan.skills.has("角推"), "no horn move")
		rig.free()
		Rig.memory_layouts.erase(handle)
		var battle := Demo.matchup(d, "insect_v3_017", int(row[2]))
		check(battle.has("arena"), "real arena accepts actor")
		if not battle.has("arena"): continue
		var cast := {}
		var equipped_cast := {}
		var arena: Demo.Arena = battle.arena
		for i in 601:
			var res := arena.advance(0.5)
			for e in res.events:
				if int(e.get("attacker",-1)) == 0 and e.get("skill","") in plan.skills:
					equipped_cast[e.skill] = true
				if int(e.get("attacker", -1)) == 0 and e.get("skill", "") in plan.allowed:
					cast[e.skill] = true
			if not res.result.is_empty(): break
		check(not arena.snapshot().result.is_empty(), "battle resolves")
		if row[4]:
			check(equipped_cast.size()>=2 and equipped_cast.keys().all(func(s):return not plan.excluded.has(s)),
				"过载构型能打出两种合法招式，飞行招被排除")
		else:
			check(cast.size() >= 2, "two distinct inherited moves actually cast " + str(cast))
	var natural := Demo.assemble("088", "089", 2)
	check(natural.has("plan") and not natural.plan.can_fly and natural.plan.parts.W1.source == null
			and natural.plan.parts.W2.source == null, "two non-insects receive no wings")
	for example in [["051",4,true],["001",4,true],["020",1,false],["069",4,false]]:
		var d := Demo.assemble("088",example[0],example[1])
		check(d.has("plan") and d.plan.body == 0 and d.plan.can_fly == example[2], "flight from actual wing " + example[0])
		if not d.has("layout"): continue
		check(d.plan.parts.W1.source == null and d.layout.parts.has("hindwing") == example[2], "rejected forewing " + example[0])
		if example[2]:
			check(d.layout.wings_spread and not d.layout.parts.has("elytron"),"uncovered hindwings visible at rest")
			var rig := Rig.new()
			Rig.memory_layouts["fusion://hind"] = d.layout
			root.add_child(rig)
			rig.setup({"rig":"fusion://hind"})
			rig.pose("idle",0)
			check(rig.wings.is_empty() and rig.hind.size()==2 and rig.hind[1].visible,"hind pair without covers")
			rig.free()
			Rig.memory_layouts.erase("fusion://hind")
	var wingless := Demo.replay_v2("088", "036", 4)
	check(wingless.has("plan") and wingless.plan.body == 1 and not wingless.plan.can_fly, "dragonfly body can inherit empty wings")
	if wingless.has("plan"):
		check(not Demo.Tactics.flight_rules(Demo.fighter(wingless)).cruise, "身体身法不能绕过缺翅")
	var again := Demo.replay_v2("003", "001", 42)
	var repeat := Demo.replay_v2("003", "001", 42)
	check(again.has("plan") and again == repeat, "seed reproduces every socket, skill, texture and joint")
	if not again.has("plan"):
		print("insect_fusion_demo checks=", checks, " failures=", failures)
		quit(1)
		return
	var a := Demo.fighter(again)
	var b := a.duplicate(true)
	b.element = "刃"
	b.secondary_element = "翅"
	var skill := {"element": "刃", "kind": "physical", "power": 30}
	var compound := Demo.Arena.damage(a, b, skill, false, false)
	b.erase("secondary_element")
	var single := Demo.Arena.damage(a, b, skill, false, false)
	check(is_equal_approx(compound / single, 1.5), "actual damage includes second defense element")
	b.element = "甲"
	b.secondary_element = "翅"
	check(is_equal_approx(Demo.Arena.defense_multiplier("刃", b), 0.67 * 1.5), "strength times resistance")
	print("insect_fusion_demo checks=", checks, " failures=", failures)
	quit(1 if failures else 0)

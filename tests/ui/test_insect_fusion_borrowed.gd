extends SceneTree

const Fusion = preload("res://runtime/insect_fusion.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	create_timer(300.0,true,false,true).timeout.connect(func(): quit(124))
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func run() -> void:
	var engine := Fusion.new()
	var receivers := 0
	for id in engine.atlas:
		var host: Dictionary = engine.atlas[id]
		if host.insect: continue
		receivers += 1
		var parent := engine.parent(id)
		for slot in ["W1","W2"]:
			check(host.slots[slot].borrowed and host.slots[slot].native == null and not host.plugs.has(slot),id+" "+slot)
		var geo := engine._geometry([parent,parent],int(parent.grade),0)
		var table: Dictionary = geo.table
		var fore: int = table.slots.find("W1")
		var installed := false
		var parents := [parent, engine.parent("036")]
		for seed_value in range(1,257):
			var sample := engine.draw(parents,seed_value)
			if sample.plan.body != 0 or sample.plan.parts.W1.source == null: continue
			var traits := engine.battle_traits(sample.plan)
			installed = sample.plan.parts.W2.source == "W2"
			check(traits.can_fly == (sample.plan.flight_tier != "none"),id+" 借翅按实际翼载给飞行资格")
			if installed: break
		check(installed,id+" 普通抽取能保留身体并装上两对借翅")
		for other in engine.atlas:
			var donor: Dictionary = engine.atlas[other]
			var profiles: Array = table.pairs[str(int(other.right(3)))]
			var valid := true
			for heads in profiles:
				for ctx in heads:
					for i in [fore,fore+1]:
						var slot: String = table.slots[i]
						var native: Dictionary = table.recipes[ctx.p[i][0]][0]
						var foreign: Dictionary = table.recipes[ctx.p[i][1]][0]
						var plug: Dictionary = donor.plugs.get(slot,{})
						var allowed: bool = donor.insect and plug.get("type","") in ["膜翅","鳞翅"]
						valid = valid and native.source == null and native.donor == 0 and foreign.donor == 1
						valid = valid and foreign.source == (slot if allowed else null)
						if allowed and plug.hidden_rest:
							valid = valid and foreign.get("exposed",false)
			check(valid,"%s × %s 前后翅的六种几何上下文" % [id,other])
	check(receivers == 16,"全部 16 种借用身体")
	print("insect_fusion_borrowed checks=",checks," failures=",failures)
	quit(1 if failures else 0)

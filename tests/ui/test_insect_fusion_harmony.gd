extends SceneTree

const EngineV3 = preload("res://runtime/insect_fusion.gd")
const Demo = preload("res://runtime/insect_fusion_demo.gd")
const Rig = preload("res://ui/components/insect_rig.gd")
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

func equal_numbers(left: Array, right: Array) -> bool:
	if left.size() != right.size(): return false
	for i in left.size():
		if left[i] != right[i]: return false
	return true

func run() -> void:
	var engine := EngineV3.new()
	check(engine.parent("锹形虫").id == engine.parent("003").id,"demo parent names resolve")
	var fixtures = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/insect_fusion_harmony_v3.json"))
	var output := []
	var status := OS.execute("python",[ProjectSettings.globalize_path("res://tools/art/insect_fusion/harmony.py")],output,true)
	check(status == 0 and str(output[0]).strip_edges() == str(fixtures.size()),"current Python agrees with fixtures "+str(output))
	for f in fixtures:
		var parents := [engine.parent("%03d"%int(f.parents[0])),engine.parent("%03d"%int(f.parents[1]))]
		var data := engine.draw(parents,int(f.seed))
		var label := str(f.parents)+" "+str(f.seed)
		check(data.has("plan"),"valid "+label)
		if not data.has("plan"): continue
		check(data.plan.body == f.owner and data.plan.grade == f.grade and data.plan.mask == f.mask,"draw "+label)
		check(data.retries == f.retries,"retries "+label)
		check(equal_numbers(data.area,f.area),"visible areas "+label+" "+str(data.area)+" "+str(f.area))
		check(equal_numbers(data.score.items,f.score.items),"five scores "+label+" "+str(data.score.items)+" "+str(f.score.items))
		check(data.score.total == f.score.total and data.score.band == f.score.band,"score and tier "+label)
		var restored := engine.restore(JSON.parse_string(JSON.stringify(data.plan)))
		check(restored.get("score") == data.score,"serialized replay "+label+" "+str(restored.get("error","")))
		if f.has("plan"):
			var from_python := engine.restore(f.plan)
			check(from_python.get("score") == data.score,"Python receipt replays in Godot "+label)
	var parents := [engine.parent("003",{"length_mm":25}),engine.parent("001",{"length_mm":75})]
	var variants := {}
	var previous := {}
	for i in 12:
		var data := engine.draw(parents)
		if data.has("plan"):
			var shape := [data.plan.body,data.plan.mask,data.plan.grade]
			variants[shape] = true
			check(previous.get("shape",[]) != shape,"consecutive fresh draws")
			previous.shape = shape
	check(variants.size()>1,"fresh draws vary within one pair")
	var enabled := false
	var fallback := false
	var ordinary_attempts: int = engine.settings.attempts
	engine.settings.attempts = 1
	for i in 80:
		var open := engine.draw(parents,i,false)
		var strict := engine.draw(parents,i,true)
		if open.has("error") or strict.has("error"):
			check(false,"exhaustion")
			break
		var area: Array = strict.area
		check(maxi(area[0],area[1]) < 0.9*(area[0]+area[1]),"strict fallback still balanced")
		enabled = enabled or strict.plan.mask != open.plan.mask
		fallback = fallback or strict.fallback
	check(enabled and fallback,"side switch and forced fallback")
	engine.settings.attempts = ordinary_attempts
	var data := Demo.assemble("003","001",42)
	check(data.has("layout") and data.has("score"),"normal demo uses engine")
	if data.has("layout"):
		var actor := Demo.fighter(data)
		check(actor.skills.size()==4 and data.plan.tags.size()>0,"real actor")
		check(actor.size == EngineV3.SCALES[int(data.plan.grade)-1],"grade displayed")
		var rig := Rig.new()
		var key := "fusion://harmony/test"
		Rig.memory_layouts[key] = data.layout
		root.add_child(rig)
		rig.setup({"rig":key})
		rig.pose("idle",0)
		check(rig.legs.size()==2*data.layout.legs.size(),"live rig uses recorded slots")
		for key_name in data.layout.legs:
			if data.layout.parts[key_name].has("knee"):
				check(data.layout.parts[key_name].has("halves"),"offline knee textures")
		rig.free()
		Rig.memory_layouts.erase(key)
	var cost := PackedInt64Array()
	for seed_value in 128:
		var start := Time.get_ticks_usec()
		engine.draw(parents,seed_value)
		cost.append(Time.get_ticks_usec()-start)
	cost.sort()
	print("harmony warm draw (us) median=",cost[64]," p95=",cost[121])
	for file in [
		"res://reports/insect_fusion38_20261120/协调度分布.png",
		"res://reports/insect_fusion38_20261120/独角仙×红蜻蜓.png",
		"res://reports/insect_fusion38_20261120/独角仙×凤蝶.png",
		"res://reports/insect_fusion38_20261120/长戟大兜虫×螳螂.png",
		"res://reports/insect_fusion38_20261120/独角仙×晶石蝎.png",
		"res://reports/insect_fusion38_20261120/图层示意图.png",
	]:
		var plate := Image.load_from_file(ProjectSettings.globalize_path(file))
		check(plate != null and not plate.is_empty(),"review plate PNG "+file)
	print("insect_fusion_harmony checks=",checks," failures=",failures)
	quit(1 if failures else 0)

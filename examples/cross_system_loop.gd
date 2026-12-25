extends RefCounted
## Trusted mechanics fixture, not production game data or a client event endpoint.
const Ledger = preload("../core/inventory_ledger.gd")
const Farm = preload("../core/farming_domain.gd")
const Clock = preload("../core/world_clock.gd")
const Capture = preload("../core/capture_sources.gd")
const Insects = preload("../core/insect_domain.gd")
const Production = preload("../core/production_domain.gd")
const Social = preload("../core/social_progression.gd")
const Progress = preload("../core/progression_domain.gd")
const Arena = preload("../core/battle_arena.gd")
const NS = "cross_loop"
const HARVEST_XP = 10 # Explicit fixture reward, never supplied by a command.
var ledger
var capacity = 20

static func definitions() -> Dictionary:
	return {"hoe":{"tool":true},"net":{"tool":true},"watering_can":{"tool":true},"water":{},"seed":{},"raw":{},"meal":{},"feed":{},"filler":{}}
static func production_config() -> Dictionary:
	return {"items":definitions().keys(),"house":[{}, {}, {}],"tools":{},"kitchen":{},"devices":{},"foods":{},"recipes":{"fixture_meal":{"kind":"cook","basic":true,"cost":{"items":{"raw":2}},"reward":{"items":{"meal":1}}}}}
static func social_config() -> Dictionary:
	return {"overflow_policy":"bank","loss_policy":"bank_first","rounding":"floor","dating_item":"meal","proposal_item":"meal","quality":{"normal":1.0},"npcs":{"fixture_npc":{"romance":false,"birthday":112,"preferences":{"meal":"love"},"wishes":{"1":{"fixture_gate":1},"3":{"fixture_gate":1},"5":{"fixture_gate":1},"7":{"fixture_gate":1},"9":{"fixture_gate":1}}}}}
static func progression_config() -> Dictionary:
	var c = {"items":definitions().keys(),"facts":["trial_depth","chronicle_complete","at_altar"],"skills":{},"catalog":{"fixture_beetle":"insect"},"quests":{},"regions":[],"hidden":{"chronicle_complete":1,"at_altar":1},"templates":{"quiet":"Mechanics fixture only"}}
	for id in Progress.SKILLS:
		c.skills[id] = {"thresholds":[10,20,30,40,50,60,70,80,90,100],"talents":{"5":["fixture_a","fixture_b"],"10":["fixture_c","fixture_d"]}}
	for n in 11: c.regions.append({"id":"fixture_region_"+str(n),"requires":[],"cost":{},"trial_depth":0})
	return c
static func bug(uid: String) -> Dictionary:
	var b = {"id":uid,"species":"fixture_beetle","element":"甲","adult":true,"level":1,"affection":0,"stars":1,"stats":{},"fed":{},"growth":{},"skills":[]}
	for a in Insects.ATTRS:
		b.stats[a]=15; b.fed[a]=0; b.growth[a]=1
	return b
func _domains(s: Dictionary = {}) -> Dictionary:
	var f = Farm.new()
	var r = f.configure({"fixture_crop":{"seed_item":"seed","product":"raw","seasons":["spring"],"stage_days":[1,1,1],"yield":2}}, {"none":{"quality":[1,0,0,0],"bonus_chance":0,"mutation_chance":0}}, {"fixture_plot":{"cultivable":true}},71,"spring")
	if not r.ok: return r
	var p=Production.new(); r=p.configure(production_config())
	if not r.ok: return r
	var social=Social.new(); r=social.configure(social_config())
	if not r.ok: return r
	var progress=Progress.new(); r=progress.configure(progression_config())
	if not r.ok: return r
	var clock=Clock.new(); var cfg=Clock.defaults()
	for season in Clock.SEASONS: cfg.weights[season]=[1,0,0,0,0,0,0]
	r=clock.configure(cfg)
	if not r.ok: return r
	var capture=Capture.new(); var rules=Capture.defaults()
	rules.net.pool=[{"id":"fixture_beetle","kind":"insect","weight":1,"catch_chance":1}]
	rules.net.chance=1
	r=capture.configure(42,rules,{"fixture_net":{"source":"net","map":"fixture","x":1,"y":1}})
	if not r.ok: return r
	r=capture.begin_day(1,"spring","sun")
	if not r.ok: return r
	var insects=Insects.new({},42)
	if not s.is_empty():
		for result in [f.load_snapshot(s.farm),p.load_snapshot(s.production),clock.load_json(s.clock),capture.restore(s.capture),insects.load_snapshot(s.insects),progress.load_snapshot(s.progress)]:
			if not result.ok: return result
		r=social.restore(s.social,int(clock.snapshot().day))
		if not r.ok: return r
		if f.snapshot().day != clock.snapshot().day or capture.snapshot().day != clock.snapshot().day or insects.snapshot().day != clock.snapshot().day-1: return {"ok":false,"error":"calendar_mismatch"}
	return {"ok":true,"farm":f,"production":p,"social":social,"progress":progress,"clock":clock,"capture":capture,"insects":insects}
func _plain(v: Variant) -> Variant:
	if v is StringName: return str(v)
	if v is Array:
		var a=[]
		for x in v: a.append(_plain(x))
		return a
	if v is Dictionary:
		var out={}
		for k in v: out[str(k)]=_plain(v[k])
		return out
	return v
func _save(d: Dictionary, s: Dictionary) -> Dictionary:
	for k in ["farm","production","social","progress","capture","insects"]: s[k]=d[k].snapshot()
	s.clock=d.clock.to_json()
	return _plain(s)
func configure(slot_capacity: int = 20, saved: String = "") -> Dictionary:
	capacity=slot_capacity; ledger=Ledger.new()
	# 账本体力要和时钟起点一致（2026-11-13 起 300、封顶 1000，同 GameSession 建账本的写法）
	var r=ledger.configure(definitions(),{"capacity":capacity,"stamina":int(Clock.defaults_max_stamina()),"stamina_max":int(Clock.MAX_STAMINA_CAP)})
	if not r.ok: return r
	if saved != "":
		r=ledger.load_json(saved)
		if not r.ok: return r
		if snapshot().is_empty(): return {"ok":false,"error":"missing_loop_namespace"}
		return _domains(snapshot())
	var d=_domains()
	if not d.ok: return d
	var starter={"items":[{"id":"hoe","quantity":1},{"id":"net","quantity":1},{"id":"watering_can","quantity":1},{"id":"water","quantity":10},{"id":"seed","quantity":2},{"id":"feed","quantity":2}]}
	return ledger.commit(0,"fixture_boot",{},starter,{NS:_save(d,{"commands":{},"uid":"","battle":{}})})
func snapshot() -> Dictionary: return ledger.domain_snapshot(NS)
func execute(op: String, action: String) -> Dictionary:
	if not action in ["till","sow","water","harvest","cook","gift","capture","feed","battle","end_day"]: return {"ok":false,"error":"unknown_action"}
	var s=snapshot()
	if s.commands.has(op):
		if s.commands[op].action != action: return {"ok":false,"error":"operation_id_conflict"}
		return {"ok":true,"replayed":true,"result":s.commands[op].result.duplicate(true)}
	if ledger.snapshot().receipts.has(op): return {"ok":false,"error":"operation_id_conflict"}
	var required_tool={"till":"hoe","water":"watering_can","capture":"net"}.get(action,"")
	if required_tool!="" and not ledger.snapshot().slots.any(func(slot): return slot.id==required_tool and slot.quantity>=1): return {"ok":false,"error":"missing_tool"}
	var d=_domains(s)
	if not d.ok: return d
	if d.clock.snapshot().stamina != ledger.snapshot().stamina: return {"ok":false,"error":"stamina_mismatch"}
	var cost={}; var reward={}; var r={}; var day=int(d.clock.snapshot().day)
	var now=(day-1)*1440+int(d.clock.snapshot().minute)
	match action:
		"till": r=d.farm.till("fixture_plot")
		"sow": r=d.farm.sow("fixture_plot","fixture_crop")
		"water": r=d.farm.water("fixture_plot")
		"harvest":
			r=d.farm.harvest("fixture_plot")
			if r.ok:
				reward={"items":[{"id":r.product,"quantity":r.quantity,"quality":r.quality}]}
				var pp=d.progress.plan({"event_id":"harvest:"+str(r.event_id).sha256_text(),"action":"xp","day":day,"skill":"farming","amount":HARVEST_XP})
				if not pp.ok: return pp
				if not d.progress.load_snapshot(pp.candidate).ok: return {"ok":false,"error":"progress_candidate"}
		"cook":
			r=d.production.plan(op,{"action":"make","id":"fixture_meal"},now)
			if r.ok:
				cost=r.cost; reward=r.reward
				if not d.production.load_snapshot(r.candidate).ok: return {"ok":false,"error":"production_candidate"}
		"gift":
			r=d.social.gift("fixture_npc","meal","normal")
			if r.ok: cost={"items":[{"id":r.cost.item,"quantity":r.cost.count,"quality":0}]}
		"capture":
			r=d.capture.interact("fixture_net",int(d.clock.snapshot().minute),"net",float(now),0)
			if r.ok:
				cost={"stamina":r.event.stamina}
				if r.event.get("result",{}).get("kind") != "insect": return {"ok":false,"error":"fixture_capture_empty"}
				s.uid="bug:"+str(r.event.event_id).sha256_text()
				var registered=d.insects.register(bug(s.uid))
				if not registered.ok: return registered
				var pp=d.progress.plan({"event_id":"catalog:"+str(r.event.event_id).sha256_text(),"action":"catalog","day":day,"id":r.event.result.id,"size":0})
				if not pp.ok: return pp
				if not d.progress.load_snapshot(pp.candidate).ok: return {"ok":false,"error":"progress_candidate"}
		"feed":
			r=d.insects.feed(s.uid,2,{"攻击":1}) # trusted fixture feed definition
			cost={"items":[{"id":"feed","quantity":1}]}
		"battle":
			r=d.insects.stats(s.uid)
			if r.ok:
				var b=d.insects.snapshot().bugs[s.uid]
				var actor={"id":s.uid,"element":b.element,"stats":r.values,"affection":b.affection,"passive":"none","skills":[]}
				var opponent=actor.duplicate(true); opponent.id="fixture_opponent"
				var arena=Arena.new()
				r=arena.configure(actor,opponent,{"radius":10.0,"melee_range":1.0,"move_scale":0.1,"turn_scale":0.1,"left_position":[-0.4,0.0],"right_position":[0.4,0.0],"left_heading":0.0,"right_heading":PI},42)
				if r.ok: r=arena.advance(0.1)
				# Only a summary is saved: Godot's JSON parser can miss a long float's last bit, so raw
				# positions and headings would not survive repeated save/load byte for byte.
				if r.ok:
					var actors=[]
					for fighter in arena.snapshot().actors: actors.append({"id":fighter.id,"hp":snappedf(float(fighter.hp),0.01)})
					s.battle={"input":actor,"snapshot":{"actors":actors}}
		"end_day":
			d.clock.sleep()
			var prepared=d.clock.prepare_day_end(d.clock.snapshot().pending.id)
			if not prepared.ok: return prepared
			var current_weather=d.clock.snapshot().weather
			r=d.clock.load_json(prepared.next_save_json)
			if not r.ok: return r
			# Settle the OLD day with OLD rain and NEXT season, not next day's rain.
			r=d.farm.settle_day(day,d.clock.calendar().season,current_weather in ["rain","storm","snow"])
			if not r.ok: return r
			for step in [d.capture.settle_day(day),d.capture.begin_day(day+1,d.clock.calendar().season,d.clock.snapshot().weather),d.insects.advance_day(day),d.social.advance_day(day+1)]:
				if not step.ok: return step
			r=d.production.plan(op,{"action":"sleep"},day*1440+360)
			if not r.ok: return r
			if not d.production.load_snapshot(r.candidate).ok: return {"ok":false,"error":"production_candidate"}
			reward={"stamina":int(d.clock.snapshot().stamina)-int(ledger.snapshot().stamina)}
	if not r.get("ok",false): return r
	if r.has("costs"):
		cost={"stamina":r.costs.get("stamina",0),"items":[]}
		for id in r.costs.get("items",{}): cost.items.append({"id":id,"quantity":r.costs.items[id]})
		if r.costs.get("water",0)>0: cost.items.append({"id":"water","quantity":r.costs.water})
	if cost.get("stamina",0)>0:
		if not d.clock.spend_stamina(cost.stamina).ok: return {"ok":false,"error":"clock_stamina"}
	s=_save(d,s)
	# Store a small durable result, not nested candidate snapshots.
	var result={"action":action,"day":day,"uid":s.uid}
	s.commands[op]={"action":action,"result":result}
	var committed=ledger.commit(ledger.snapshot().revision,op,cost,reward,{NS:s})
	if committed.ok: committed.result=result
	return committed

extends RefCounted
const Loc = preload("res://runtime/localization.gd")
## Transient presentation accounting only. It never changes HP or a battle receipt.
const MAX_LOG := 3
const MAX_FLASHES := 8
const MAX_SEQUENCE := 1000000000
var recent_events: Array[String] = []
var mitigation_totals_by_target: Dictionary = {}
var event_count := 0
var id_scope := ""
var last_sequence := 0
var seen_attack_counts := [0,0]
var last_processed_tick := -1
var last_batch_signature := ""
var last_event: Dictionary = {}

static func _number(value: Variant, minimum: float = 0) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=minimum
static func _integer(value: Variant, minimum: int = 0) -> bool:
	return _number(value,minimum) and float(value)==floor(float(value)) and float(value)<=MAX_SEQUENCE
static func _side(value: Variant) -> bool: return _integer(value) and int(value) in [0,1]
static func _close(left: float, right: float) -> bool:
	return absf(left-right)<=maxf(0.000000001,maxf(absf(left),absf(right))*0.00000001)

static func mitigation_for(event: Dictionary) -> Dictionary:
	if not event.get("kind") is String or event.kind!="physical" or not event.get("mitigation") is Dictionary: return {}
	var value: Dictionary = event.mitigation
	if not value.get("passive") is String or value.passive!="hard_shell": return {}
	for key in ["multiplier","damage_before","prevented_damage"]:
		if not _number(value.get(key)): return {}
	if not _number(event.get("damage")) or not _close(float(value.multiplier),0.85): return {}
	if not _close(float(event.damage),float(value.damage_before)*0.85): return {}
	if not _close(float(value.prevented_damage),float(value.damage_before)-float(event.damage)): return {}
	return value.duplicate(true)

static func event_name(event: Dictionary) -> String:
	const KINDS := {"physical": "battle.feedback.kind.physical", "magic": "battle.feedback.kind.magic", "poison": "battle.feedback.kind.poison", "heal": "battle.feedback.kind.heal", "buff": "battle.feedback.kind.buff", "debuff": "battle.feedback.kind.debuff"}
	if event.get("skill","basic")=="basic": return Loc.t("battle.feedback.basic")
	var k := str(event.get("kind",""))
	return Loc.t(KINDS[k]) if KINDS.has(k) else Loc.t("battle.feedback.skill")
static func event_text(event: Dictionary) -> String:
	var text = Loc.t("battle.side.mine" if int(event.get("attacker",0))==0 else "battle.side.theirs")+" · "+event_name(event)
	if event.get("miss",false): text += Loc.t("battle.feedback.miss")
	if _number(event.get("damage")): text += " %.1f" % float(event.damage)
	if event.get("critical",false): text += Loc.t("battle.feedback.crit")
	if event.get("back",false): text += Loc.t("battle.feedback.back")
	if _number(event.get("healing")): text += " +%.1f" % float(event.healing)
	var mitigation = mitigation_for(event)
	if not mitigation.is_empty(): text += Loc.t("battle.feedback.mitigation", {"val": "%.2f" % float(mitigation.prevented_damage)})
	return text

static func _presentation_id(event: Dictionary) -> Dictionary:
	var value = event.get("presentation_id","")
	if not value is String or value.length()>256: return {}
	var split = value.rfind(":")
	if split<=0: return {}
	var sequence = value.substr(split+1)
	if not sequence.is_valid_int() or not _integer(sequence.to_int(),1): return {}
	return {"scope":value.left(split),"sequence":sequence.to_int()}

func consume(events: Array, state: Dictionary) -> Dictionary:
	var accepted: Array = []
	var priority = 0
	var cue := ""
	var count = 0
	var actors: Array = state.get("actors",[]) if state.get("actors",[]) is Array else []
	var counters_valid = actors.size()==2
	for actor in actors:
		if not actor is Dictionary or not _integer(actor.get("attacks")): counters_valid=false
	var incoming := [0,0]
	for event in events:
		if event is Dictionary and not event.has("presentation_id") and _side(event.get("attacker")): incoming[int(event.attacker)]+=1
	var ordinals := [0,0]
	if counters_valid:
		for i in 2: ordinals[i]=maxi(0,int(actors[i].attacks)-incoming[i])
	var old_seen = seen_attack_counts.duplicate()
	var old_sequence = last_sequence
	var batch_sequences: Dictionary = {}
	var tick = int(state.get("ticks",0)) if _integer(state.get("ticks",0)) else 0
	var batch_signature = JSON.stringify(events).sha256_text() if not counters_valid and not events.is_empty() else ""
	var replayed_unidentified_batch = not counters_valid and (tick<last_processed_tick or (tick==last_processed_tick and batch_signature==last_batch_signature))
	for source in events:
		if not source is Dictionary or not _side(source.get("attacker")) or not _side(source.get("target")): continue
		var attacker = int(source.attacker)
		if counters_valid and not source.has("presentation_id"): ordinals[attacker]+=1
		var identity = _presentation_id(source)
		if source.has("presentation_id") and identity.is_empty(): continue
		if not identity.is_empty():
			if id_scope.is_empty(): id_scope=identity.scope
			if identity.scope!=id_scope or identity.sequence<=old_sequence or batch_sequences.has(identity.sequence): continue
			batch_sequences[identity.sequence]=true
			last_sequence=maxi(last_sequence,int(identity.sequence))
		elif counters_valid:
			if ordinals[attacker]<=old_seen[attacker]: continue
		elif replayed_unidentified_batch: continue
		if counters_valid: seen_attack_counts[attacker]=maxi(seen_attack_counts[attacker],int(actors[attacker].attacks) if not identity.is_empty() else ordinals[attacker])
		var event: Dictionary = source.duplicate(true)
		var mitigation = mitigation_for(event)
		if mitigation.is_empty(): event.erase("mitigation")
		else:
			event.mitigation=mitigation
			var target = str(int(event.target))
			var total: Dictionary = mitigation_totals_by_target.get(target,{"hits":0,"damage_before":0.0,"prevented_damage":0.0})
			total.hits+=1
			total.damage_before+=float(mitigation.damage_before)
			total.prevented_damage+=float(mitigation.prevented_damage)
			mitigation_totals_by_target[target]=total
		event_count+=1; count+=1
		last_event=event
		recent_events.push_front(event_text(event))
		if recent_events.size()>MAX_LOG: recent_events.pop_back()
		accepted.append(event)
		if accepted.size()>MAX_FLASHES: accepted.pop_front()
		var event_priority = 3 if event.get("critical",false) else (2 if event.get("skill","basic")!="basic" else 1)
		if event_priority>priority:
			priority=event_priority
			cue="critical" if event_priority==3 else ("skill" if event_priority==2 else "impact")
	if count>0:
		last_processed_tick=maxi(last_processed_tick,tick)
		last_batch_signature=batch_signature
	return {"events":accepted,"cue":cue,"count":count}

func summary_lines() -> Array[String]:
	var lines: Array[String] = []
	for side in ["0","1"]:
		if not mitigation_totals_by_target.has(side): continue
		var total: Dictionary = mitigation_totals_by_target[side]
		lines.append(Loc.t("battle.feedback.summary", {"side": Loc.t("battle.side.mine" if side=="0" else "battle.side.theirs"), "val": "%.2f" % float(total.prevented_damage), "hits": int(total.hits)}))
	return lines
func snapshot() -> Dictionary:
	return {"version":1,"recent_events":recent_events.duplicate(),"mitigation_totals_by_target":mitigation_totals_by_target.duplicate(true),"event_count":event_count,"id_scope":id_scope,"last_sequence":last_sequence,"seen_attack_counts":seen_attack_counts.duplicate(),"last_processed_tick":last_processed_tick,"last_batch_signature":last_batch_signature,"last_event":last_event.duplicate(true)}
func restore(value: Dictionary) -> bool:
	if not _integer(value.get("version"),1) or value.version!=1: return false
	if not value.get("recent_events") is Array or value.recent_events.size()>MAX_LOG: return false
	for text in value.recent_events:
		if not text is String or text.length()>2048: return false
	if not value.get("mitigation_totals_by_target") is Dictionary or value.mitigation_totals_by_target.size()>2: return false
	for side in value.mitigation_totals_by_target:
		if not side in ["0","1"]: return false
		var total = value.mitigation_totals_by_target[side]
		if not total is Dictionary or not _integer(total.get("hits")) or not _number(total.get("damage_before")) or not _number(total.get("prevented_damage")): return false
		if not _close(float(total.prevented_damage),float(total.damage_before)*0.15): return false
	for field in ["event_count","last_sequence"]:
		if not _integer(value.get(field)): return false
	if not _integer(value.get("last_processed_tick"),-1) or not value.get("id_scope") is String or value.id_scope.length()>256: return false
	if not value.get("last_batch_signature","") is String or value.get("last_batch_signature","").length()>64: return false
	if not value.get("seen_attack_counts") is Array or value.seen_attack_counts.size()!=2: return false
	for number in value.seen_attack_counts:
		if not _integer(number): return false
	if not value.get("last_event") is Dictionary: return false
	var next_lines: Array[String] = []
	for text in value.recent_events: next_lines.append(text)
	recent_events=next_lines
	mitigation_totals_by_target=value.mitigation_totals_by_target.duplicate(true)
	event_count=int(value.event_count); id_scope=value.id_scope; last_sequence=int(value.last_sequence)
	seen_attack_counts=value.seen_attack_counts.duplicate(); last_processed_tick=int(value.last_processed_tick)
	last_batch_signature=value.get("last_batch_signature",""); last_event=value.last_event.duplicate(true)
	return true

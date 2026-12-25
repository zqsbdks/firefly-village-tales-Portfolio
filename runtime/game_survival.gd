extends RefCounted
## Pure host policy for source §1. No inventory, RNG state, clock, or filesystem mutation.
const Ledger=preload("../core/inventory_ledger.gd")
const PROTECTED_TYPES=["tool","animal_tool","souvenir","recipe","cookware","egg","insect_egg"]
const PROTECTED_IDS=["ring","bracelet"]
static func protected_item(id: String, definition: Dictionary, metadata: Dictionary) -> bool:
	return definition.get("tool",false) or id in PROTECTED_IDS or metadata.get("type","") in PROTECTED_TYPES or metadata.get("important",false) or metadata.get("quest_item",false)
static func plan(request: Dictionary, slots: Array, money: int, definitions: Dictionary, metadata: Dictionary, save_id: String) -> Dictionary:
	if not request.get("reason") in ["sleep","timeout","faint"] or not Ledger._integer(request.get("day"),1) or not Ledger._id(save_id) or not Ledger._integer(money): return {"ok":false,"error":"invalid_day_end_request"}
	var losses=[]; var count=0; var eligible=[]
	if request.reason!="sleep":
		var selection=request.get("loss_selection_request")
		if not selection is Dictionary or not Ledger._integer(selection.get("count"),1,3) or not Ledger._integer(selection.get("seed"),0,2147483646): return {"ok":false,"error":"invalid_loss_request"}
		count=int(selection.count)
		for index in slots.size():
			var slot=slots[index]
			if not slot is Dictionary or not slot.get("id") is String or not definitions.has(slot.id) or not Ledger._integer(slot.get("quality"),0,3) or not Ledger._integer(slot.get("quantity"),1): return {"ok":false,"error":"invalid_loss_slot"}
			if not protected_item(slot.id,definitions[slot.id],metadata.get(slot.id,{})):
				# Stable hash ordering, no global RNG or retries/sequence in the draw.
				var key=Ledger._encode([save_id,request.day,selection.seed,index,slot.id,slot.quality]).sha256_text()
				eligible.append({"index":index,"key":key})
		eligible.sort_custom(func(a,b): return a.key<b.key if a.key!=b.key else a.index<b.index)
		for n in mini(count,eligible.size()):
			var index=int(eligible[n].index); var slot=slots[index]
			losses.append({"slot_index":index,"id":slot.id,"name":definitions[slot.id].name,"quality":int(slot.quality),"quantity":1})
	return {"ok":true,"medical_fee":0 if request.reason=="sleep" else mini(100,money),"losses":losses,"requested_loss_count":count}
static func valid_report(v: Variant, day: int, max_hp: float, max_stamina: float, definitions: Dictionary, metadata: Dictionary, home: Array) -> bool:
	if not v is Dictionary: return false
	if v.is_empty(): return day==1
	if day<=1: return false
	var keys=["id","day","next_day","reason","medical_fee","money_before","losses","requested_loss_count","recovery_fraction","hp","stamina","home_position"]
	if v.size()!=keys.size() or not Ledger._keys(v,keys): return false
	if not Ledger._integer(v.day,day-1,day-1) or not Ledger._integer(v.next_day,day,day) or not v.id is String or v.id!="day_end:%d" % int(v.day) or not v.reason in ["sleep","timeout","faint"]: return false
	if not Ledger._integer(v.money_before) or not Ledger._integer(v.medical_fee,0,100) or not v.losses is Array or not v.home_position is Array or Ledger._encode(v.home_position)!=Ledger._encode(home): return false
	var manual=v.reason=="sleep"; var fraction=1.0 if manual else 0.5
	for pair in [[v.recovery_fraction,fraction],[v.hp,max_hp*fraction],[v.stamina,max_stamina*fraction]]:
		if not (pair[0] is int or pair[0] is float) or not is_finite(float(pair[0])) or pair[0]!=pair[1]: return false
	if v.medical_fee!=(0 if manual else mini(100,int(v.money_before))) or not Ledger._integer(v.requested_loss_count,0 if manual else 1,0 if manual else 3) or v.losses.size()>v.requested_loss_count: return false
	var seen={}
	for loss in v.losses:
		if not loss is Dictionary or loss.size()!=5 or not Ledger._keys(loss,["slot_index","id","name","quality","quantity"]): return false
		if not Ledger._integer(loss.slot_index,0,9999) or seen.has(str(loss.slot_index)) or not loss.id is String or not definitions.has(loss.id) or not loss.name is String or loss.name!=definitions[loss.id].name or not Ledger._integer(loss.quality,0,3) or not Ledger._integer(loss.quantity,1,1): return false
		if protected_item(loss.id,definitions[loss.id],metadata.get(loss.id,{})): return false
		seen[str(loss.slot_index)]=true
	return true

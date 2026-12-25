extends RefCounted
## Pure presentation-history planner. No wallet/XP/grants or live ledger mutation.
const L=preload("../core/inventory_ledger.gd")
const VERSION=1
const FIELDS=["version","known_items","known_insects","uncertain_items","uncertain_insects","first_sequences"]
var _items={}
var _species={}
func configure(items:Variant,species:Variant)->Dictionary:
 if not _items.is_empty():return _fail("already_configured")
 if not items is Array or not species is Array or items.is_empty() or items.size()>10000 or species.size()>10000:return _fail("invalid_acquisition_configuration")
 var defs={};var bugs={}
 for pair in [[items,defs],[species,bugs]]:
  for id in pair[0]:
   if not L._id(id) or pair[1].has(id):return _fail("invalid_acquisition_identity")
   pair[1][id]=true
 _items=defs;_species=bugs
 return {"ok":true}
static func _fail(error:String)->Dictionary:return {"ok":false,"error":error}
static func empty()->Dictionary:
 return {"version":VERSION,"known_items":{},"known_insects":{},"uncertain_items":{},"uncertain_insects":{},"first_sequences":{"items":{},"insects":{}}}
func validate(value:Variant)->Dictionary:
 if _items.is_empty():return _fail("acquisition_not_configured")
 if not value is Dictionary or value.size()!=FIELDS.size() or not L._keys(value,FIELDS) or not L._json_safe(value) or not L._integer(value.get("version"),VERSION,VERSION):return _fail("invalid_acquisition_history")
 if not value.get("first_sequences") is Dictionary or value.first_sequences.size()!=2 or not L._keys(value.first_sequences,["items","insects"]):return _fail("invalid_first_sequences")
 for kind in ["items","insects"]:
  var allowed=_items if kind=="items" else _species
  for prefix in ["known_","uncertain_"]:
   var values=value.get(prefix+kind)
   if not values is Dictionary or values.size()>allowed.size():return _fail("invalid_acquisition_history")
   for id in values:
    if not id is String or not allowed.has(id) or not values[id] is bool or not values[id]:return _fail("invalid_acquisition_history")
  for id in value["known_"+kind]:
   if value["uncertain_"+kind].has(id):return _fail("acquisition_history_overlap")
  var first=value.first_sequences.get(kind)
  if not first is Dictionary or first.size()>allowed.size():return _fail("invalid_first_sequences")
  for id in first:
   if not id is String or not value["known_"+kind].has(id) or not L._integer(first[id],2):return _fail("invalid_first_sequences")
 return {"ok":true}
func observe(value:Variant,items:Variant,species:Variant)->Dictionary:
 var r=validate(value)
 if not r.ok:return r
 if not items is Array or not species is Array:return _fail("invalid_acquisition_facts")
 var next=value.duplicate(true)
 for pair in [[items,"items",_items],[species,"insects",_species]]:
  for id in pair[0]:
   if not id is String or not pair[2].has(id):return _fail("invalid_acquisition_facts")
   next["known_"+pair[1]][id]=true;next["uncertain_"+pair[1]].erase(id)
 return {"ok":true,"candidate":next}
func migrate(items:Array,species:Array,baseline_items:Array,baseline_species:Array)->Dictionary:
 var r=observe(empty(),items,species)
 if not r.ok:return r
 var next=r.candidate
 for pair in [[baseline_items,"items",_items],[baseline_species,"insects",_species]]:
  for id in pair[0]:
   if not id is String or not pair[2].has(id):return _fail("invalid_acquisition_baseline")
   if not next["known_"+pair[1]].has(id):next["uncertain_"+pair[1]][id]=true
 return {"ok":true,"candidate":next}
func consistent(value:Variant,items:Array,species:Array)->bool:
 var r=observe(value,items,species)
 return r.ok and L._encode(r.candidate)==L._encode(value)
func _counts(slots:Variant)->Dictionary:
 if not slots is Array or slots.size()>10000:return _fail("invalid_acquisition_slots")
 var counts={}
 for slot in slots:
  if not slot is Dictionary or slot.size()!=3 or not L._keys(slot,["id","quality","quantity"]):return _fail("invalid_acquisition_slots")
  if not slot.get("id") is String or not _items.has(slot.id) or not L._integer(slot.get("quality"),0,3) or not L._integer(slot.get("quantity"),1):return _fail("invalid_acquisition_slots")
  if not counts.has(slot.id):counts[slot.id]=[0,0,0,0]
  counts[slot.id][int(slot.quality)]+=int(slot.quantity)
  if counts[slot.id][int(slot.quality)]>L.LIMIT:return _fail("acquisition_count_limit")
 return {"ok":true,"counts":counts}
static func event_id(identity:String,seq:int,kind:String,id:String)->String:
 return "acquire:"+L._encode({"save_id":identity,"seq":seq,"kind":kind,"id":id}).sha256_text()
func _event(next:Dictionary,identity:String,seq:int,kind:String,id:String,groups:Array)->Dictionary:
 var key="items" if kind=="item" else "insects"
 var first=not next["known_"+key].has(id) and not next["uncertain_"+key].has(id)
 next["known_"+key][id]=true;next["uncertain_"+key].erase(id)
 if first:next.first_sequences[key][id]=seq
 var count=0
 for group in groups:count+=int(group.quantity)
 var event={"event_id":event_id(identity,seq,kind,id),"kind":kind,"quantity":count,"qualities":groups,"first":first}
 event["item_id" if kind=="item" else "species"]=id
 return event
func plan(value:Variant,before:Variant,after:Variant,captured:Variant,identity:Variant,seq:Variant)->Dictionary:
 var r=validate(value)
 if not r.ok:return r
 if not L._id(identity) or not L._integer(seq,2):return _fail("invalid_acquisition_context")
 var a=_counts(before);var b=_counts(after)
 if not a.ok:return a
 if not b.ok:return b
 if not captured is Array or captured.size()>10000:return _fail("invalid_acquired_insects")
 var next=value.duplicate(true);var events=[]
 # Already physically held items cannot become a new first merely due to another quality.
 for id in a.counts:next.known_items[id]=true;next.uncertain_items.erase(id)
 var ids=b.counts.keys();ids.sort()
 for id in ids:
  var old=a.counts.get(id,[0,0,0,0]);var now=b.counts[id];var budget=0
  for q in 4:budget+=now[q]-old[q]
  if budget>L.LIMIT:return _fail("acquisition_count_limit")
  if budget<=0:continue
  var groups=[]
  # Provisional presentation attribution only: total ID-net gain, highest quality first.
  for q in range(3,-1,-1):
   var count=mini(budget,maxi(0,now[q]-old[q]))
   if count>0:groups.append({"quality":q,"quantity":count});budget-=count
  events.append(_event(next,identity,int(seq),"item",id,groups))
 var species_counts={}
 for insect in captured:
  if not insect is Dictionary or insect.size()!=3 or not L._keys(insect,["species","quality","quantity"]):return _fail("invalid_acquired_insects")
  if not insect.get("species") is String or not _species.has(insect.species) or not L._integer(insect.get("quality"),0,4) or not L._integer(insect.get("quantity"),1):return _fail("invalid_acquired_insects")
  if not species_counts.has(insect.species):species_counts[insect.species]=[0,0,0,0,0]
  species_counts[insect.species][int(insect.quality)]+=int(insect.quantity)
  if species_counts[insect.species][int(insect.quality)]>L.LIMIT:return _fail("acquisition_count_limit")
 ids=species_counts.keys();ids.sort()
 for id in ids:
  var groups=[]
  for q in range(4,-1,-1):
   if species_counts[id][q]>0:groups.append({"quality":q,"quantity":species_counts[id][q]})
  var total=0
  for group in groups:total+=int(group.quantity)
  if total>L.LIMIT:return _fail("acquisition_count_limit")
  events.append(_event(next,identity,int(seq),"insect",id,groups))
 return {"ok":true,"candidate":next,"events":events}
func valid_events(value:Variant,history:Dictionary,identity:String,seq:int)->bool:
 if not value is Array or value.is_empty() or value.size()>_items.size()+_species.size():return false
 var seen={}
 for event in value:
  if not event is Dictionary or not event.get("kind") is String or not event.kind in ["item","insect"]:return false
  var key="item_id" if event.kind=="item" else "species";var allowed=_items if event.kind=="item" else _species
  if event.size()!=8 or not L._keys(event,["event_id","kind",key,"name","content_id","quantity","qualities","first"]):return false
  if not event.get(key) is String or not allowed.has(event[key]) or seen.has(event.kind+":"+event[key]):return false
  if not event.get("event_id") is String or event.event_id!=event_id(identity,seq,event.kind,event[key]):return false
  if not event.get("name") is String or event.name.is_empty() or event.name.length()>256 or not (event.get("content_id")==null or event.content_id is String):return false
  if not event.get("first") is bool or event.first!=(int(history.first_sequences["items" if event.kind=="item" else "insects"].get(event[key],0))==seq):return false
  if not L._integer(event.get("quantity"),1) or not event.get("qualities") is Array or event.qualities.is_empty():return false
  var sum=0;var qualities={};var max_quality=3 if event.kind=="item" else 4
  for group in event.qualities:
   if not group is Dictionary or group.size()!=2 or not L._keys(group,["quality","quantity"]) or not L._integer(group.get("quality"),0,max_quality) or not L._integer(group.get("quantity"),1) or qualities.has(int(group.quality)):return false
   qualities[int(group.quality)]=true;sum+=int(group.quantity)
  if sum!=int(event.quantity):return false
  if not history["known_items" if event.kind=="item" else "known_insects"].has(event[key]):return false
  seen[event.kind+":"+event[key]]=true
 return true

func valid_provenance(history:Dictionary,committed_seq:int,compacted_through:int,commands:Dictionary)->bool:
 for kind in ["items","insects"]:
  for id in history.first_sequences[kind]:
   var seq=int(history.first_sequences[kind][id])
   if seq>committed_seq:return false
   if seq<=compacted_through:continue
   var receipt=commands.get("seq:%d"%seq)
   if not receipt is Dictionary or not receipt.get("result") is Dictionary:return false
   var events=receipt.result.get("acquisitions")
   if not events is Array:return false
   var found=false
   for event in events:
    if event is Dictionary and event.get("kind") is String and event.kind==("item" if kind=="items" else "insect") and event.get("item_id" if kind=="items" else "species") is String and event["item_id" if kind=="items" else "species"]==id and event.get("first") is bool and event.first:found=true
   if not found:return false
 return true

## Already typed events must exactly equal independently derived physical outcomes.
func matches_outcomes(events:Array,items:Variant,captured:Variant)->bool:
 if not items is Array:return false
 var slots=[]
 for entry in items:
  if not entry is Dictionary or not entry.get("id") is String or not L._integer(entry.get("quantity"),1) or not L._integer(entry.get("quality",0),0,3):return false
  slots.append({"id":entry.id,"quality":int(entry.get("quality",0)),"quantity":int(entry.quantity)})
 var expected=plan(empty(),[],slots,captured,"proof",2)
 if not expected.ok or expected.events.size()!=events.size():return false
 var a=[];var b=[]
 for pair in [[events,a],[expected.events,b]]:
  for event in pair[0]:
   # Insects no longer have a quality (2026-11-01): older receipts recorded one, so only counts are compared.
   var groups=event.qualities.duplicate(true) if event.kind=="item" else [];groups.sort_custom(func(x,y):return x.quality>y.quality)
   pair[1].append({"kind":event.kind,"id":event.get("item_id",event.get("species")),"quantity":event.quantity,"qualities":groups})
  pair[1].sort_custom(func(x,y):return x.kind+":"+x.id<y.kind+":"+y.id)
 return L._encode(a)==L._encode(b)

## Called only with fully validated domain facts, never arbitrary user claims.
func facts(slots:Array,game:Dictionary,catalog:Dictionary)->Dictionary:
 var counted=_counts(slots)
 if not counted.ok:return counted
 var items=counted.counts.duplicate(true);var species={}
 for id in catalog:
  if _items.has(id):items[id]=true
  elif _species.has(id):species[id]=true
 if not game.get("insects",{}) is Dictionary or not game.get("insect_ecology",{}) is Dictionary or not game.get("last_day_end",{}) is Dictionary:return _fail("invalid_acquisition_facts")
 var insects=game.get("insects",{}).get("bugs",{})
 if not insects is Dictionary:return _fail("invalid_acquisition_facts")
 for bug in insects.values():
  if not bug is Dictionary or not bug.get("species") is String or not _species.has(bug.species):return _fail("invalid_acquisition_facts")
  species[bug.species]=true
 var origins=game.get("insect_ecology",{}).get("origins",{})
 if not origins is Dictionary:return _fail("invalid_acquisition_facts")
 for origin in origins.values():
  if not origin is Dictionary or not origin.get("kind") is String or not origin.kind in ["capture","legacy_v8","found","bred","fused","won","gift","revived","hatched","traded","restored","spirit"]:return _fail("invalid_acquisition_facts")
  if origin.kind=="legacy_v8" and not origin.get("initial") is Dictionary:return _fail("invalid_acquisition_facts")
  var id=origin.get("species") if origin.kind in ["capture","found","won","gift","revived","hatched","restored","traded","spirit"] else origin.initial.get("species")
  if not id is String:return _fail("invalid_acquisition_facts")
  if not _species.has(id):return _fail("invalid_acquisition_facts")
  species[id]=true
 var losses=game.get("last_day_end",{}).get("losses",[])
 if not losses is Array:return _fail("invalid_acquisition_facts")
 for loss in losses:
  if not loss is Dictionary or not loss.get("id") is String:return _fail("invalid_acquisition_facts")
  if _items.has(loss.id):items[loss.id]=true
 # Retained committed physical trade/harvest records are positive historical facts.
 # Unrecognized old receipt shapes remain uncertain; no fabricated replay events.
 var commands=game.get("commands",{})
 if not commands is Dictionary:return _fail("invalid_acquisition_facts")
 for receipt in commands.values():
  if not receipt is Dictionary or not receipt.get("result") is Dictionary:continue
  var result=receipt.result;var action=result.get("action","")
  if not action is String:continue
  if action in ["buy","sell","ship"]:
   var trade=result.get("trade")
   if trade is Dictionary and trade.get("item") is String and _items.has(trade.item) and L._integer(trade.get("quantity"),1):items[trade.item]=true
  elif action in ["trader_buy","trader_collect"]:
   if result.get("item") is String and _items.has(result.item) and L._integer(result.get("quantity"),1):items[result.item]=true
  elif action=="harvest":
   var harvest=result.get("harvest")
   if harvest is Dictionary and harvest.get("product") is String and _items.has(harvest.product) and L._integer(harvest.get("quantity"),1):items[harvest.product]=true
  elif action in ["pet_fetch","wish_complete","leaves_search","shallow_search","log_roll","hollow_peek","trap_collect","lamp_take","lamp_catch","battle_finish","mine_hit","investigate_catch","bush_search","tree_shake","honey_collect","puddle_scoop","stone_flip","tree_harvest","forage_gather","wind_pick","pet_dig","machine_collect","machine_take","chest_take","naturalist_claim","animal_collect","animal_care"]:_record_item_facts(result.get("items",[]),items)
  elif action=="burnt_chop":
   if result.get("burnt") is Dictionary:_record_item_facts(result.burnt.get("rewards",[]),items)
  elif action=="gather_hit":
   if result.get("gathering") is Dictionary:_record_item_facts(result.gathering.get("rewards",[]),items)
  elif action=="craft":
   if result.get("crafting") is Dictionary:
    for bundle in [result.crafting.get("cost",{}),result.crafting.get("reward",{})]:
     if bundle is Dictionary:_record_item_facts(bundle.get("items",[]),items)
  elif action=="feed":
   var food=result.get("food")
   if food is Dictionary and food.get("item_id") is String and _items.has(food.item_id):items[food.item_id]=true
 return {"ok":true,"items":items.keys(),"species":species.keys()}
func _record_item_facts(value:Variant,items:Dictionary):
 if not value is Array:return
 for entry in value:
  if entry is Dictionary and entry.get("id") is String and _items.has(entry.id) and L._integer(entry.get("quantity"),1):items[entry.id]=true

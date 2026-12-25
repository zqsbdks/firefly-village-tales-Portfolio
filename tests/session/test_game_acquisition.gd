extends SceneTree
const A=preload("res://runtime/game_acquisition.gd")
const L=preload("res://core/inventory_ledger.gd")
const HostLedger=preload("res://runtime/session_ledger.gd")
var checks=0
var failures=0
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func item(id:String,q:int,n:int)->Dictionary:return {"id":id,"quality":q,"quantity":n}
func named(event:Dictionary)->Dictionary:
 var e=event.duplicate(true);e["name"]="actual name";e["content_id"]=null;return e
func _initialize():
 var a=A.new();check(a.configure(["wood","turnip","water"],["ladybug","larva"]).ok,"configure closed IDs")
 var empty=A.empty();check(a.validate(empty).ok,"empty new history")
 for reserved in [0,1]:check(not a.plan(empty,[],[item("wood",0,1)],[],"save:test",reserved).ok,"sequence1 is reserved for silent initial state, helper cannot produce invalid provenance")
 var initial=a.observe(empty,["water"],[]);check(initial.ok and initial.candidate.known_items=={"water":true},"initial silent known facts")
 var p=a.plan(initial.candidate,[item("water",0,2)],[item("water",0,3),item("wood",0,2),item("wood",3,1)],[],"save:test",2)
 check(p.ok and p.events.size()==2,"actual positive item groups")
 for e in p.events:
  if e.item_id=="wood":check(e.first and e.quantity==3 and e.qualities==[{"quality":3,"quantity":1},{"quality":0,"quantity":2}],"sameID combines true quality groups")
  else:check(not e.first and e.quantity==1,"already known refill short stow")
 check(p.candidate.first_sequences.items=={"wood":2} and p.candidate.first_sequences.insects.is_empty(),"only genuine first owns durable sequence")
 check(a.valid_events(p.events.map(func(e):return named(e)),p.candidate,"save:test",2),"strict presentation event schema")
 var same=a.plan(p.candidate,[item("wood",0,2)],[item("wood",0,2)],[],"save:test",3)
 check(same.ok and same.events.is_empty(),"no positive resources no acquisition")
 same=a.plan(p.candidate,[item("wood",0,2)],[item("wood",3,2)],[],"save:test",3)
 check(same.ok and same.events.is_empty(),"pure sameID quality replacement is not new item count")
 same=a.plan(empty,[item("wood",0,3)],[item("wood",0,2),item("wood",3,2)],[],"save:test",3)
 check(same.ok and same.events.size()==1 and same.events[0].quantity==1 and same.events[0].qualities==[{"quality":3,"quantity":1}] and not same.events[0].first,"netID budget high-quality-first temporary presentation policy")
 var legacy=a.migrate(["water"],["larva"],["wood","turnip","water"],["ladybug","larva"])
 check(legacy.ok and legacy.candidate.known_items=={"water":true} and legacy.candidate.uncertain_items=={"wood":true,"turnip":true},"legacy uncertainty distinct from known")
 check(legacy.candidate.first_sequences=={"items":{},"insects":{}},"migration never invents first sequence")
 check(not legacy.candidate.known_insects.has("ladybug") and legacy.candidate.uncertain_insects.has("ladybug"),"insect uncertainty distinct")
 var after=a.plan(legacy.candidate,[],[item("wood",0,1)],[{"species":"ladybug","quality":4,"quantity":1}],"save:legacy",4)
 check(after.ok and after.events.size()==2,"old uncertain actual acquisitions")
 for e in after.events:check(not e.first,"uncertain never fabricates historical first")
 check(after.candidate.known_items.has("wood") and not after.candidate.uncertain_items.has("wood") and after.candidate.known_insects.has("ladybug"),"only real reacquisition records known")
 check(a.valid_events(after.events.map(func(e):return named(e)),after.candidate,"save:legacy",4),"orange actual insect quality4 valid")
 var newborn=a.plan(empty,[],[],[{"species":"ladybug","quality":0,"quantity":1},{"species":"ladybug","quality":4,"quantity":1}],"save:new",2)
 check(newborn.ok and newborn.events.size()==1 and newborn.events[0].first and newborn.events[0].quantity==2,"species not UID/quality is first key")
 var morph=a.observe(newborn.candidate,[],["larva"])
 check(morph.ok and morph.candidate.known_insects.has("larva") and not morph.has("events"),"silent species fact cannot fabricate second capture")
 for value in [null,[],{},true,1,"bad"]:check(not a.validate(value).ok,"bad history type/shape")
 for field in ["known_items","known_insects","uncertain_items","uncertain_insects"]:
  for value in [null,[],true,1,"bad"]:
   var bad=empty.duplicate(true);bad[field]=value;check(not a.validate(bad).ok,"bad map type")
  for value in [false,1,[],{},null,"true"]:
   var bad=empty.duplicate(true);bad[field]={"wood" if field.ends_with("items") else "ladybug":value};check(not a.validate(bad).ok,"strict true only")
 var bad=empty.duplicate(true);bad.known_items.wood=true;bad.uncertain_items.wood=true;check(not a.validate(bad).ok,"known/uncertain cannot overlap")
 bad=empty.duplicate(true);bad.known_items.unknown=true;check(not a.validate(bad).ok,"unknown IDs rejected")
 for slots in [[item("wood",4,1)],[item("wood",0,0)],[{"id":[],"quality":0,"quantity":1}],[],null,{},true]:
  if slots is Array and slots.is_empty():continue
  check(not a.plan(empty,[],slots,[],"save:test",2).ok,"bad resource projection")
 for value in [null,{},true,[{"species":"ladybug","quality":5,"quantity":1}],[{"species":[],"quality":0,"quantity":1}]]:check(not a.plan(empty,[],[],value,"save:test",2).ok,"bad capture projection")
 var event=named(newborn.events[0]);var valid=[event]
 for patch in [func(e):e.first=1,func(e):e.first=false,func(e):e.quantity+=1,func(e):e.species=[],func(e):e.name=null,func(e):e.event_id="acquire:forged",func(e):e.content_id=[],func(e):e.qualities.append(e.qualities[0]),func(e):e.extra=true,func(e):e.kind=[],func(e):e.qualities[0].quality=5]:
  var events=valid.duplicate(true);patch.call(events[0]);check(not a.valid_events(events,newborn.candidate,"save:new",2),"malformed saved receipt rejected")
 check(not a.valid_events(valid,newborn.candidate,"save:foreign",2) and not a.valid_events(valid,newborn.candidate,"save:new",3),"event identity bound to farm/seq")
 for value in [null,[],true,{}, {"items":{},"insects":[],}, {"items":{"wood":2},"insects":{}}, {"items":{"water":1},"insects":{}}]:
  var invalid=initial.candidate.duplicate(true);invalid.first_sequences=value;check(not a.validate(invalid).ok,"first sequence strict shape/known association/minimum")
 check(not a.valid_provenance(p.candidate,1,0,{}) and not a.valid_provenance(p.candidate,2,0,{}),"first future or missing retained receipt rejected")
 check(a.valid_provenance(p.candidate,70,6,{}),"retired first sequence remains durable")
 check(a.matches_outcomes(p.events,[item("water",0,1),item("wood",0,2),item("wood",3,1)],[]),"physical quantities/qualities match exactly")
 check(not a.matches_outcomes(p.events,[item("water",0,1),item("wood",0,999),item("wood",3,1)],[]),"balanced but fabricated quantity rejected against source")
 check(a.consistent(p.candidate,["water","wood"],[]) and not a.consistent(initial.candidate,["wood"],[]),"external facts cannot be silently lost")
 # Resource preview calls the authoritative engine, but never adopts even successful state.
 var ledger=HostLedger.new();check(ledger.configure({"wood":{"name":"wood","stack_max":99}},{"capacity":1,"money":100},"save:preview").ok,"preview ledger")
 check(ledger.commit_sequence(0,1,{},{"items":[item("wood",0,99)]},{}).ok,"real full stack")
 var stable=ledger.to_json();check(not ledger.preview_resources({}, {"items":[item("wood",0,1)]}).ok and ledger.to_json()==stable,"fullbag dry run failure leaves source exact")
 var preview=ledger.preview_resources({"items":[item("wood",0,1)]},{"items":[item("wood",3,1)]})
 check(not preview.ok and ledger.to_json()==stable,"quality replacement needs second stack and cannot fake capacity")
 preview=ledger.preview_resources({"items":[item("wood",0,99)]},{"items":[item("wood",3,1)]})
 check(preview.ok and preview.slots==[item("wood",3,1)] and ledger.to_json()==stable,"successful preview uses exact actual debit and quality, no adoption")
 print("GAME_ACQUISITION: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

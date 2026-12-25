extends SceneTree
const SL=preload("res://runtime/session_ledger.gd")
var checks=0
var failures=0
func check(v:bool,label:String):
 checks+=1
 if not v:failures+=1;printerr("FAIL: "+label)
func _initialize():
 var ledger=SL.new();check(ledger.configure({"bait":{"name":"鱼饵"},"rod":{"name":"钓竿","tool":true}},{"capacity":48,"money":500},"save:discard-unit").ok,"adapter configure")
 var slots=[]
 for i in 48:slots.append({"id":"bait","quantity":99})
 check(ledger.commit_sequence(0,1,{},{"items":slots},{"game":{}}).ok,"real full48 ledger")
 var item={"slot_index":22,"id":"bait","name":"鱼饵","quality":0,"quantity":99}
 var receipt={"action":"fish_free_slot","session_id":"unit-session","discarded":item.duplicate(true)}
 var domains={"game":{"commands":{"seq:2":{"fingerprint":"a".repeat(64),"result":receipt}}}}
 var before=ledger.to_json();var revision=ledger.resource_snapshot().revision
 for wrong in [{}, {"game":1},{"game":[]},{"game":{"commands":[]}}, {"game":{"commands":{"seq:2":null}}}, {"game":{"commands":{"seq:2":{"result":[]}}}}]:
  var r=ledger.commit_fishing_discard(revision,2,wrong,item)
  check(not r.get("ok",false) and ledger.to_json()==before,"bad bound receipt type rejects without mutation")
 for change in [func(x):x.slot_index=-1,func(x):x.slot_index=48,func(x):x.id="unknown",func(x):x.name="wrong",func(x):x.quality=1,func(x):x.quantity=98,func(x):x.quantity=true,func(x):x.extra=true]:
  var bad=item.duplicate(true);change.call(bad);var r=ledger.commit_fishing_discard(revision,2,domains,bad)
  check(not r.ok and ledger.to_json()==before,"exact stack mismatch atomic")
 check(not ledger.commit_fishing_discard(revision+1,2,domains,item).ok and not ledger.commit_fishing_discard(revision,3,domains,item).ok and ledger.to_json()==before,"revision/sequence enforce original candidate")
 check(ledger.commit_fishing_discard(revision,2,domains,item).ok,"one bound exact whole stack removed")
 check(ledger.resource_snapshot().slots.size()==47 and ledger.resource_snapshot().money==500,"no reward/money side effects")
 var after=ledger.to_json();check(not ledger.commit_fishing_discard(revision,2,domains,item).ok and ledger.to_json()==after,"adapter itself never repeats old deletion")
 var restored=SL.new();restored.configure({"bait":{"name":"鱼饵"},"rod":{"name":"钓竿","tool":true}},{"capacity":48,"money":500},"save:discard-unit")
 check(restored.load_json(after).ok and restored.to_json()==after,"same canonical protocol survives full restore")
 print("FISHING_DISCARD_LEDGER: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

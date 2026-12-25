extends SceneTree
const F=preload("res://runtime/game_fishing.gd")
const L=preload("res://core/inventory_ledger.gd")
var checks=0
var failures=0
func check(v:bool,label:String):
 checks+=1
 if not v:failures+=1;printerr("FAIL: "+label)
func host()->Dictionary:return {"runtime_map_id":"functional_farm","site_id":"farm_pond","day":29,"season":"summer","minute":600,"weather":"rain","player_position":[1080,550]}
func _initialize():
 var identity="save:fish-context";var p=F.prepare_context(host(),identity,2)
 check(p.ok and F.validate_context(p.context,identity,2),"real source context self-valid")
 check(p.context.tuning_version==2 and is_equal_approx(p.engine_config.precision.miss_tension,0.10) and is_equal_approx(p.engine_config.treasure_seconds,2.0),"新抛竿使用开发定的误按惩罚与宝箱时间")
 var old_tuning=F.prepare_context(host(),identity,2,false,0.0,0,2,0,false,false,false,false,false,1,1)
 check(old_tuning.ok and not old_tuning.context.has("tuning_version") and F.validate_context(old_tuning.context,identity,2),"无调参版本的历史抛竿仍可复算")
 check(is_equal_approx(old_tuning.engine_config.precision.miss_tension,0.14) and is_equal_approx(old_tuning.engine_config.treasure_seconds,1.0),"旧抛竿保持原来的 0.14 和 1 秒")
 var stripped=p.context.duplicate(true);stripped.erase("tuning_version")
 check(not F.validate_context(stripped,identity,2),"新记录不能删除调参版本后伪装为旧记录")
 for bad_version in [null,true,1,2.5,3,"2",[],{}]:
  var invalid=p.context.duplicate(true);invalid.tuning_version=bad_version
  check(not F.validate_context(invalid,identity,2),"伪造调参版本被拒绝")
 var fixture=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/clear_farm_v15_pre_fish_maps.json"))
 var old_payload=JSON.parse_string(fixture.payload)
 var old_cast=old_payload.state.domains.game.fishing_state.last
 var old_host=old_cast.cast_context.duplicate(true)
 old_host.day=int(old_host.day);old_host.minute=int(old_host.minute)
 # 夹具早于地图来源改名；只复核旧操作参数哈希，不要求退役来源上下文仍被当前生态接受。
 # 2026-11-09 换成新物品总表后鱼全换了、旧存档作废，v15 夹具的钓获不再按原样重放（鱼和配置哈希都变了）；这里核对同一旧上下文重放两次结果一致。
 var replayed=F.prepare_context(old_host,old_payload.config.save_id,int(old_cast.start_seq),old_cast.bait.used,0.0,0,int(old_cast.version),0,false,false,false,false,false,1,1)
 var again=F.prepare_context(old_host,old_payload.config.save_id,int(old_cast.start_seq),old_cast.bait.used,0.0,0,int(old_cast.version),0,false,false,false,false,false,1,1)
 check(replayed.ok and again.ok and replayed.context.encounter.species_id==again.context.encounter.species_id and replayed.context.engine_config_hash==again.context.engine_config_hash,"旧上下文重放两次结果一致（换表前的钓获不再原样重放）")
 check(L._encode(F.prepare_context(host(),identity,2))==L._encode(p),"same local identity selection and profile exact")
 var restored=JSON.parse_string(JSON.stringify(p.context));check(F.validate_context(restored,identity,2),"whole JSON floats safely restored")
 check(not F.validate_context(restored,"save:other",2) and not F.validate_context(restored,identity,1),"foreign identity/future start forbidden")
 for seq in [null,true,0,1,2.5,"2",[],{}]:check(not F.prepare_context(host(),identity,seq).ok,"bad or reserved sequence")
 for value in [null,true,[],{},"context"]:check(not F.validate_context(value,identity,2),"bad wrapper type")
 for patch in [func(c):c.version=999,func(c):c.origin=[],func(c):c.origin="legacy_carp",func(c):c.start_seq=1,func(c):c.session_id="fish:other",func(c):c.engine_config_hash="0".repeat(64),func(c):c.cast_context.day=0,func(c):c.cast_context.minute=1560,func(c):c.cast_context.day=true,func(c):c.cast_context.player_position=[0,0],func(c):c.cast_context.weather="snow",func(c):c.encounter.name="fake",func(c):c.encounter.species_id="fish",func(c):c.encounter.source_sale_price+=1,func(c):c.encounter.measured_size_cm=100,func(c):c.encounter.xp_rank=5,func(c):c.extra=true]:
  var bad=restored.duplicate(true);patch.call(bad);check(not F.validate_context(bad,identity,2),"forged frozen selection/source/profile rejected")
 var initial=F.initial_state();check(F.validate_state(initial,identity,1,"",{}),"silent newgame policy starts2")
 var state=F.initial_state();state.active=p.context
 check(F.validate_state(state,identity,2,p.context.session_id,{}),"internal live cast state exact")
 check(not F.validate_state(state,identity,2,"",{}),"cannot hide live context as inactive")
 state.active={};state.last=p.context;state.last_binding=F.bind_last(p.context,{"session_id":p.context.session_id,"treasure":false},identity,3)
 check(F.validate_state(state,identity,3,"",{"session_id":p.context.session_id,"treasure":false}),"finished context associated with strict engine summary")
 for patch in [func(s):s.policy_start_seq=1,func(s):s.policy_start_seq=5,func(s):s.last.start_seq=4,func(s):s.active=true,func(s):s.extra=true]:
  var bad=state.duplicate(true);patch.call(bad);check(not F.validate_state(bad,identity,3,"",{"session_id":p.context.session_id,"treasure":false}),"bad fishing state")
 var legacy=F.migrate_state(F.FixedV13.initial_state(10,{"validator_version":12,"save_id":identity,"committed_seq":9,"source_config_hash":F.LEGACY_CONFIG_HASH,"source_payload_hash":"a".repeat(64)}),identity,9,F.V13_CONFIG_HASH,"b".repeat(64));legacy.last=F.legacy_context()
 check(L._json_safe(legacy),"migration helper returns directly JSON-safe String keys")
 var prior_style=F.FixedV13.initial_state(10,legacy.legacy_boundary);prior_style.version=2;prior_style.bait_policy_start_seq=10;prior_style.bait_boundary=legacy.bait_boundary.duplicate(true);prior_style.last=legacy.last.duplicate(true)
 check(not L._json_safe(prior_style) and L._encode(prior_style)==L._encode(legacy),"String-key correction preserves prior canonical saved bytes exactly")
 check(F.validate_state(legacy,identity,9,"",{"session_id":"fish:8"}),"old identity truth no fabricated ecological history")
 var old=F.result_species({"session_id":"fish:8"},9,legacy,identity);check(old.ok and old.species_id=="fish","old receipt retains exact carp")
 check(not F.result_species({"session_id":"fish:8"},10,legacy,identity).ok,"new-era result cannot omit context")
 var next=F.prepare_context(host(),identity,10);var result={"action":"fish_finish","session_id":next.context.session_id,"catch_context":next.context,"treasure":false}
 check(F.result_species(result,11,legacy,identity).ok,"new-era fixed receipt context accepted")
 check(not F.result_species(result,9,legacy,identity).ok and not F.result_species(result,10,legacy,identity).ok,"cannot splice future cast into old or same-seq finish")
 var hidden=F.presentation(p.context,false);var shown=F.presentation(p.context,true)
 check(not hidden.reveal_identity and hidden.species_id=="" and hidden.content_id==null and hidden.name=="未辨认的鱼","identity hidden before actual caught")
 check(shown.reveal_identity and shown.species_id==p.context.encounter.species_id and shown.name==p.context.encounter.name and not shown.size_known and shown.measured_size_cm==null,"actual caught identity revealed but no invented size")
 var seen={}
 for seq in range(2,300):
  var context=F.prepare_context(host(),identity,seq);check(context.ok and F.validate_context(context.context,identity,seq),"deterministic summer source candidate")
  seen[context.context.encounter.species_id]=true
  if seen.size()==8:break
 check(seen.size()==8 and not seen.has(F.IDS[1]),"eight valid summer rain fish only; no crucian/out-of-farm")
 print("GAME_FISHING_CONTEXT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

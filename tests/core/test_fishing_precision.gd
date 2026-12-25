extends SceneTree
const Fishing=preload("res://core/fishing_session.gd")
const Old=preload("res://runtime/save_validators/v13_fishing_session.gd")
const F=preload("res://runtime/game_fishing.gd")
const L=preload("res://core/inventory_ledger.gd")
var checks=0
var failures=0
func check(value:bool,label:String):
 checks+=1
 if not value:failures+=1;printerr("FAIL: "+label)
func config(difficulty:int=1,style:String="endurance",overrides:Dictionary={})->Dictionary:
 var c=F.configuration().profiles[style].engine_config.duplicate(true)
 c.precision=F.precision_profile(difficulty,style)
 c.merge({"wait_seconds":0.02,"tease_seconds":0.02,"hook_window":1.0,"start_depth":0.9,"swim_speed":0.0,"escape_speed":0.0,"reel_speed":0.0,"control_speed":0.0,"tension_gain":0.0},true)
 c.merge(overrides,true);return c
func start(c:Dictionary):
 var s=Fishing.new();check(s.configure(c,71,"precision-test").is_empty(),"explicit artificial motion-isolated config")
 for i in 100:
  if s.snapshot().state=="BITE":break
  s.advance(.01)
 check(s.pull_hook(),"actual hook transition");return s
func until_phase(s,phase:String,limit:int=10000):
 for i in limit:
  if s.snapshot().phase==phase:return true
  if s.snapshot().state=="TERMINAL":return false
  s.advance(.01)
 return false
func test_validation():
 for difficulty in range(1,6):
  for style in Fishing.STYLES:
   var c=config(difficulty,style);check(Fishing.validate_config(c).is_empty(),"all source difficulty/style independent valid")
   check(Fishing.validate_config(JSON.parse_string(JSON.stringify(c))).is_empty(),"JSON whole-number config supported")
 for value in [null,true,[],{},"x"]:
  var c=config();c.precision=value;check(not Fishing.validate_config(c).is_empty(),"invalid precision type rejected")
 for patch in [func(p):p.difficulty=true,func(p):p.difficulty=1.5,func(p):p.difficulty=6,func(p):p.version=[],func(p):p.skills=["invented"],func(p):p.skills=["quick_turn","quick_turn"],func(p):p.turn_seconds=.29,func(p):p.warning_seconds=.29,func(p):p.fatigue_seconds=.24,func(p):p.rest_seconds=.99,func(p):p.burst_reel=INF,func(p):p.miss_tension=true,func(p):p.extra=1]:
  var c=config();patch.call(c.precision);check(not Fishing.validate_config(c).is_empty(),"invalid precision profile rejected")
func test_stage_matrix():
 for difficulty in range(1,6):
  for style in Fishing.STYLES:
   var c=config(difficulty,style);c.precision.dive_speed=.0001
   var s=start(c);var seen={};var trace=[];var previous="";var started=0.0;var elapsed=0.0
   for i in 6000:
    var snap=s.snapshot();var key=str(snap.precision.window_id)+":"+snap.phase
    if key!=previous:
     if not previous.is_empty():trace.append({"phase":previous.split(":")[1],"seconds":elapsed-started})
     previous=key;started=elapsed
    if snap.phase=="fatigue":
     check(snap.precision.window_open and snap.precision.window_duration==c.precision.fatigue_seconds,"true fatigue window authoritative")
     seen[snap.precision.skill]=true
     if seen.size()==difficulty:break
     # Skip to its end with held-neutral input; no events or resources are fabricated.
     var skip=maxf(.01,snap.precision.window_remaining)
     s.advance(skip);elapsed+=skip;continue
    if snap.phase=="feint":check(not snap.precision.window_open and snap.precision.skill=="feint","fake fatigue never authorizes precise reward")
    if snap.phase=="turning":check(snap.precision.next_direction==-snap.swim_direction,"readable next direction distinct from current pulling direction")
    s.advance(.01);elapsed+=.01
   check(seen.size()==difficulty,"exact configured skill count visited")
   check(s.snapshot().precision.event.is_empty(),"pure stage simulation never fabricates button rewards")
   for entry in trace:
    if entry.phase in ["warning","turning"]:check(entry.seconds>=.3-.000001,"every special turn/rush/dive has>=0.3 telegraph")
    if entry.phase=="steady":check(entry.seconds>=c.precision.rest_seconds-.000001,"every cycle preserves mandatory breathing interval")
   if difficulty==1:check(seen.keys()==["quick_turn"],"one-star fish has only gentle turn regardless style")
func test_edges():
 var s=start(config());check(until_phase(s,"fatigue"),"actual fatigue reached")
 var before=s.snapshot();s.advance(.01,true,true);var after=s.snapshot()
 check(after.precision.event.kind=="success" and after.precision.event.id==1 and after.precision.window_used,"new both edge succeeds once in real window")
 check(is_equal_approx(before.depth-after.depth,.10) and after.precision.event.depth_gain==.10,"actual short depth burst, not instant catch/quality grant")
 s.advance(.2,true,true);check(s.snapshot().precision.event.id==1,"holding both never repeats")
 s.advance(.01);s.advance(.01,true,true)
 check(s.snapshot().precision.event.id==2 and s.snapshot().precision.event.kind=="miss" and s.snapshot().precision.event.depth_gain==0.0,"released/rearmed same used window cannot yield twice")
 var event=s.snapshot().precision.event.duplicate(true);s.advance(10,true,true)
 check(s.snapshot().precision.event==event,"hold across future windows never auto-fires")
 var time=s._fight_time;var depth=s.snapshot().depth;var result=s.snapshot().result
 s.reset_input();check(s._fight_time==time and s.snapshot().depth==depth and s.snapshot().result==result and not s.snapshot().precision.armed,"focus/reset is pure disarm without time/reward")
 s.advance(.01,true,true);check(s.snapshot().precision.event==event,"resume still-held both cannot synthesize edge")
 s.advance(.01);check(s.snapshot().precision.armed,"actual full release tick rearms")
 s.advance(.01,true,false);s.advance(.01,true,true)
 check(s.snapshot().precision.event.id==event.id+1,"new fresh both after actual full release evaluated once")
 var a=start(config(5,"cunning"));var b=start(config(5,"cunning"))
 a.advance(.01);b.advance(.01)
 a.advance(10,true,true)
 for i in 1000:b.advance(.01,true,true)
 check(L._encode(a.snapshot())==L._encode(b.snapshot()),"large delta across stages equals split fixed ticks, no free extra edge")
 var stopped=a.snapshot();check(not a.advance(-1,true,true) and a.snapshot()==stopped,"invalid delta cannot change edge bookkeeping")
func test_feint_and_risk():
 var s=start(config(5,"cunning"))
 check(until_phase(s,"feint"),"real scheduled fake fatigue")
 var before=s.snapshot();s.advance(.01,true,true)
 check(s.snapshot().precision.event.kind=="miss" and s.snapshot().precision.event.depth_gain==0.0 and not s.snapshot().precision.window_open and not s.snapshot().precision.window_used,"fake fatigue gives no burst and does not spend later real window")
 check(s.snapshot().tension>before.tension,"wrong double press has actual tension cost")
 var event=s.snapshot().precision.event
 for i in 300:
  if s.snapshot().phase=="fatigue":break
  s.advance(.01,true,true)
 check(s.snapshot().precision.window_open and s.snapshot().precision.event==event,"holding through warning/rush into real window cannot auto-win")
 s.advance(.01);s.advance(.01,true,true)
 check(s.snapshot().precision.event.kind=="success" and s.snapshot().precision.event.id==event.id+1,"readable real window still rewards fresh rearmed timing")
 var risky=start(config(1,"endurance",{"release_rate":0.0}))
 for i in 12:
  if risky.snapshot().state=="TERMINAL":break
  risky.advance(.01);risky.advance(.01,true,true)
 check(risky.snapshot().result.get("reason")=="line_broken","repeated mistimed impulses can actually lose; no guaranteed success")
func test_failure_priority():
 var c=config(1,"endurance",{"start_depth":.05,"start_tension":.98,"release_rate":0.0})
 var s=start(c);check(until_phase(s,"fatigue"),"high tension fixture reaches true fatigue")
 s.advance(.01,true,true)
 check(s.snapshot().result.reason=="line_broken" and not s.snapshot().result.caught and s.snapshot().peak_danger==1.0,"same-step precision crosses catch and line limit: failure wins, bounded peak")
 var summary=s.snapshot().result;check(summary.size()==7 and not summary.has("precision"),"transient event never leaks into seven-field terminal receipt")
 var event=s.snapshot().precision.event;s.reset_input();s.advance(.1,true,true)
 check(s.snapshot().result==summary and s.snapshot().precision.event==event,"terminal/reset cannot apply another impulse")
func test_legacy_exact():
 for style in Fishing.STYLES:
  var c=F.configuration().profiles[style].engine_config;var a=Fishing.new();var b=Old.new()
  check(a.configure(c,71,"old").is_empty() and b.configure(c,71,"old").is_empty(),"legacy config on both engines")
  for i in 1500:
   if a.snapshot().state=="BITE":a.pull_hook();b.pull_hook()
   var left=i%7<3;var right=i%11<5
   a.advance(.01,left,right);b.advance(.01,left,right)
   check(a.snapshot()==b.snapshot(),"no precision profile retains exact old state/RNG/input result")
   if a.snapshot().state=="TERMINAL":break
func _initialize():
 test_validation();test_stage_matrix();test_edges();test_feint_and_risk();test_failure_priority();test_legacy_exact()
 print("FISHING_PRECISION: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

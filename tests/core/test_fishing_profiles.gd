extends SceneTree
## Scripted controller coverage, not a human-usability study. Uses real engine
## numbers for the nine enabled source species, never changes source difficulty.
const F=preload("res://runtime/game_fishing.gd")
const Fishing=preload("res://core/fishing_session.gd")
var checks=0
var failures=0
func check(value:bool,label:String):
 checks+=1
 if not value:failures+=1;printerr("FAIL: "+label)
func profile(species:Dictionary)->Dictionary:
 var c=F.configuration().profiles[species.engine_style].engine_config.duplicate(true)
 c.precision=F.precision_profile(int(species.difficulty_stars),species.engine_style)
 c.reel_speed=F.reel_speed_for(int(species.difficulty_stars));return c
func run_fight(species:Dictionary,seed:int,strategy:String)->Dictionary:
 var fish=Fishing.new();check(fish.configure(profile(species),seed,"profile-test").is_empty(),"source-bound provisional config")
 var used={};var actions={};var windows={};var history=[];var last_event=0;var misses=0
 for i in 20000:
  var state=fish.snapshot()
  if state.state=="TERMINAL":break
  if state.state=="BITE":fish.pull_hook()
  state=fish.snapshot()
  if state.state=="FIGHT":
   if state.phase in ["quick_turn","surge","dive","feint"]:used[state.precision.skill]=true;actions[state.precision.window_id]=true
   if state.precision.window_open:windows[state.precision.window_id]=true
  history.append(state.duplicate(true))
  var observed=history[maxi(0,history.size()-21)] if strategy=="delayed_200ms" else state
  if not state.precision.event.is_empty() and state.precision.event.id!=last_event:
   last_event=state.precision.event.id
   if state.precision.event.kind=="miss":misses+=1
  var pull=observed.tension<.60
  if strategy=="release":fish.advance(.01)
  elif strategy=="wrong":fish.advance(.01,observed.swim_direction<0,observed.swim_direction>=0)
  elif strategy=="never_release":fish.advance(.01,observed.swim_direction>=0,observed.swim_direction<0)
  elif strategy in ["precise","delayed_200ms"] and observed.state=="FIGHT" and observed.precision.window_open and not observed.precision.window_used:fish.advance(.01,observed.precision.armed,observed.precision.armed)
  else:fish.advance(.01,pull and observed.swim_direction>=0,pull and observed.swim_direction<0)
 var result=fish.snapshot().result
 check(result.size()==7 and not result.has("precision"),"strict result contains no transient action metadata")
 return {"species":species.original_name,"difficulty":species.difficulty_stars,"style":species.engine_style,"seed":seed,"strategy":strategy,"caught":result.get("caught",false),"reason":result.get("reason","unfinished"),"fight_seconds":result.get("fight_seconds",0),"skill_count":used.size(),"skills":used.keys(),"skill_activations":actions.size(),"fatigue_windows":windows.size(),"precision_misses":misses,"peak":result.get("peak_danger",0)}
func _initialize():
 var source=F.ecology();var rows=[]
 check(F.IDS.size()==60,"all sixty fish (2026-11-09 new table)")
 for id in F.IDS:
  var species=source.species[id]
  check(profile(species).precision.difficulty==species.difficulty_stars and profile(species).precision.skills.size()==species.difficulty_stars,"actual source difficulty is distinct from style/XP/quality")
  for seed in [17,42,71,997]:
   var single=run_fight(species,seed,"single");var precise=run_fight(species,seed,"precise");var delayed=run_fight(species,seed,"delayed_200ms")
   rows.append_array([single,precise,delayed])
   check(single.caught and precise.caught and delayed.caught,"reasonable scripted policies are solvable; not human ease claim")
   check(precise.fight_seconds<single.fight_seconds,"timed precision has actual measurable optional benefit")
   check(single.fatigue_windows>0 and precise.fatigue_windows>0,"actual fatigue opportunities not merely config")
   if species.difficulty_stars==1:check(single.fight_seconds>=4.0 and single.fight_seconds<=7.0 and single.skill_count==1,"simple fish short and one skill")
   if species.difficulty_stars==5:check(single.fight_seconds>=18.0 and single.fight_seconds<=30.0 and single.skill_count==5 and precise.skill_count>=3,"hard fish really demonstrates multiple skills")
 var hard=source.species[F.IDS[4]]
 for strategy in ["release","wrong","never_release"]:
  var outcome=run_fight(hard,71,strategy);rows.append(outcome)
  check(not outcome.caught and outcome.reason in ["escaped","line_broken"],"unsafe policy actually risks failure: "+strategy)
 var target=OS.get_environment("FISH_PROFILE_REPORT")
 if not target.is_empty():
  var file=FileAccess.open(target,FileAccess.WRITE);check(file!=null,"optional matrix evidence path")
  if file!=null:file.store_string(JSON.stringify(rows,"\t"));file.close()
 print("FISHING_PROFILES: %d checks, %d failures; %d actual scripted fights"%[checks,failures,rows.size()]);quit(1 if failures else 0)

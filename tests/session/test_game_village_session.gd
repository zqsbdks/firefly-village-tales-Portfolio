extends SceneTree
const Session=preload("res://runtime/game_session.gd")
const Config=preload("res://runtime/game_config.gd")
var checks=0
var failures=0
var serial=0
var folder="user://gg_village_session_%d_%s" % [OS.get_process_id(),Crypto.new().generate_random_bytes(8).hex_encode()]
func check(v: bool,label: String):
	checks+=1
	if not v: failures+=1; push_error(label)
func fresh():
	serial+=1; var s=Session.new(); s.autosave_path=folder+"/auto_%d.json" % serial
	check(s.new_game().ok,"new village session"); return s
func npc(s,id: String) -> Dictionary:
	for n in s.view().characters:
		if n.id==id: return n
	return {}
func approach(s,id: String):
	var p=npc(s,id).position; s.set_player_position(Vector2(p[0],p[1]))
func run(s,action,args={}):
	var r=s.command(action,args); check(r.get("ok",false),action+" "+str(r)); return r
func request(s,args: Dictionary,label: String) -> Dictionary:
	var a=args.duplicate(true); a["operation_id"]=label; a["request_seq"]=s.view().next_request_seq; a["save_id"]=s.view().save_id; return a
func reject(s,action,args,label):
	var before=s.ledger.to_json(); check(not s.command(action,args).ok,label+" rejected"); check(s.ledger.to_json()==before,label+" atomic")
func fixture(s,patch: Callable):
	var doc=JSON.parse_string(s.ledger.to_json()); patch.call(doc)
	var l=s._ledger(); check(l.load_json(JSON.stringify(doc)).ok,"valid fixture"); s.ledger=l
func write_save(path: String,doc: Dictionary):
	var f=FileAccess.open(path,FileAccess.WRITE); f.store_string(JSON.stringify(doc)); f.close()
func mutate_save(source: String,target: String,patch: Callable):
	var e=JSON.parse_string(FileAccess.get_file_as_string(source)); var p=JSON.parse_string(e.payload); patch.call(p.state.domains.game)
	e.payload=JSON.stringify(p); e.checksum=e.payload.sha256_text(); write_save(target,e)
## 2026-11-07 起村民是名册上的 56 人（runtime/villagers.gd），取代旧的白村长、老神官、巫女；这里在旧的功能农场上验会话接入：
## 交谈、送礼、重放、按时钟走路、存读档、坏档拒绝、睡着了叫不醒、过夜、好感停在心愿星、生日原件未定不加倍。
const MAYOR="npc.fujino_sohei"
const PRIEST="npc.kuze_moriichi"
const KEEPER="npc.kuze_kozumi"
const CHILD="npc.matsubara_yota"
func _initialize():
	DirAccess.make_dir_recursive_absolute(folder)
	var s=fresh()
	check(s.view().characters.size()==56 and s.view().social.keys().size()==56 and not s.view().social.has("mayor"),"the 56 roster villagers")
	check(npc(s,MAYOR).name=="藤野宗平" and npc(s,PRIEST).name=="久世守一" and npc(s,KEEPER).name=="久世小澄","roster names")
	# 生日原件没给；2026-11-07 用户授权开发侧先定（暂定），每人一天。
	check(s.view().characters.all(func(c): return int(c.birthday)>=2 and c.birthday_known),"provisional birthdays for everyone")
	while int(s.view().minute)<600: s.advance_time(10.0,false)  # 2026-11-22 新稿村长 6:30 起床、8:30 到村务所
	reject(s,"talk",{"npc_id":MAYOR},"out-of-reach conversation")
	reject(s,"talk",{"npc_id":"mayor"},"retired villager")
	for id in [MAYOR,PRIEST,KEEPER]:
		approach(s,id)
		var first=request(s,{"npc_id":id},"first_"+id.replace(".","_"))
		var spoken=run(s,"talk",first)
		check(spoken.result.npc_id==id and spoken.result.dialogue_key=="first" and not spoken.result.text.is_empty(),"first meeting dialogue")
		check(npc(s,id).met and npc(s,id).talked_today,"first meeting recorded")
		var before=s.ledger.to_json()
		check(s.command("talk",first).get("replayed",false) and s.ledger.to_json()==before,"first dialogue replay no second encounter")
		var repeat=run(s,"talk",{"npc_id":id})
		check(repeat.result.dialogue_key=="slot2" and repeat.result.gain==0 and s.view().social[id].npc.points==20,"second talk of the day gives no extra points")
		check(s._snapshot().village.talks[id].count==2,"actual dialogue counter")
	# 送礼：按实际品质算；失败不占次数；每人每天一次（2026-11-09）。土豆对久世守一是普通档（料理他都喜欢）。
	approach(s,PRIEST)
	reject(s,"gift",{"npc_id":PRIEST,"item_id":"potato"},"missing gift item")
	check(s.view().social[PRIEST].npc.gift_count==0,"failed gift weekly quota retained")
	fixture(s,func(doc): doc.state.slots.append({"id":"potato","quantity":1,"quality":2}))
	reject(s,"gift",{"npc_id":PRIEST,"item_id":"potato","quality":0},"cannot silently downgrade gift quality")
	var gift=request(s,{"npc_id":PRIEST,"item_id":"potato","quality":2},"gold_meal")
	var given=run(s,"gift",gift)
	check(given.result.dialogue_key=="gift_neutral" and given.result.gain==26 and s._quantity("potato")==0,"neutral taste with the gold multiplier")
	var before=s.ledger.to_json(); check(s.command("gift",gift).get("replayed",false) and s.ledger.to_json()==before,"gift replay no duplicate points/cost")
	fixture(s,func(doc): doc.state.slots.append({"id":"hay","quantity":2,"quality":0}))
	reject(s,"gift",{"npc_id":PRIEST,"item_id":"hay"},"one gift per npc per day")
	check(s.gift_candidates(PRIEST).blocked_reason=="gift_daily_limit","the gift menu says a gift was already given today")
	reject(s,"gift",{"npc_id":PRIEST,"item_id":"hay","quality":"0"},"strict gift quality")
	# 位置跟着时钟走（上学的孩子 7:50 在路上）；读档后投影一样。
	while s.view().weather in ["rain","storm","snow","hail"]: run(s,"sleep")
	check(s.advance_time(110).ok,"advance to 7:50")
	check(s.view().characters.any(func(c): return c.walking),"someone is on the way at 7:50")
	var path=folder+"/walking.json"; check(s.save_game(path).ok,"save moving villagers")
	var loaded=Session.new(); check(loaded.load_game(path).ok,"load moving villagers")
	check(Session.Ledger._encode(loaded.view().characters)==Session.Ledger._encode(s.view().characters),"position/dialogue projection identical after load")
	check(loaded.view().social[PRIEST].npc.points==s.view().social[PRIEST].npc.points,"distinct social values restored")
	var bad=folder+"/bad.json"; before=loaded.ledger.to_json()
	for patch in [func(g): g.erase("village"),func(g): g.village.day+=1,func(g): g.village.talks[KEEPER].met=false,func(g): g.village.talks[MAYOR].day=0,func(g): g.social.npcs[MAYOR].stories=[1]]:
		mutate_save(path,bad,patch)
		check(not loaded.load_game(bad).ok and loaded.ledger.to_json()==before,"bad village/story save rejected atomically")
	var old=JSON.parse_string(FileAccess.get_file_as_string(path)); old.version=4; write_save(bad,old)
	check(loaded.load_game(bad).get("error")=="unsupported_save_version","v4 before-three-villagers explicitly rejected")
	# 夜里：睡着了叫不醒（孩子 20:00 睡），不动经济。
	check(s.advance_time(1320.0-float(s.view().minute)).ok and s.view().minute==1320,"advance to 22:00")
	approach(s,CHILD); reject(s,"talk",{"npc_id":CHILD},"asleep villager unavailable")
	reject(s,"gift",{"npc_id":CHILD,"item_id":"hay"},"asleep villager takes no gift")
	var old_day=s.view().day; check(s.advance_time(240).ok and s.view().day==old_day+1,"26h village day advances with all domains")
	check(s._snapshot().village.day==s.view().day and not npc(s,MAYOR).talked_today,"next-day encounter status")
	# 心愿还没接（路线第 4 步）：好感停在 1 心的心愿星，不编完成的剧情。
	var friendship=fresh()
	for i in 6:
		while int(friendship.view().minute)<600: friendship.advance_time(10.0,false)  # 新稿村长 6:30 起床
		approach(friendship,MAYOR); run(friendship,"talk",{"npc_id":MAYOR})
		if i<5: run(friendship,"sleep")
	check(friendship.view().social[MAYOR].stars==1 and friendship._snapshot().social.npcs[MAYOR].stories.is_empty(),"friendship stops at the pending wish without fake stories")
	reject(friendship,"complete_wish",{"npc_id":MAYOR,"star":1,"facts":{}},"no fabricated wish completion endpoint")
	# 村长生日冬 27 日（2026-11-09 开发定）：平时送不加倍。
	var birthdays=fresh()
	fixture(birthdays,func(doc): doc.state.slots.append({"id":"fish","quantity":1,"quality":0}))
	for i in 3: run(birthdays,"sleep")
	while int(birthdays.view().minute)<600: birthdays.advance_time(10.0,false)  # 新稿村长 6:30 起床
	approach(birthdays,MAYOR)
	check(run(birthdays,"gift",{"npc_id":MAYOR,"item_id":"fish"}).result.gain==20,"no birthday multiplier off the birthday")
	print("GAME_VILLAGE_SESSION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

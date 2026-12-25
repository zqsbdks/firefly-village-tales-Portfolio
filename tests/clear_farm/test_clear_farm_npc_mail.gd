extends "res://tests/clear_farm/clear_farm_world_base.gd"
## 信件投递与旧档专项。新版中性模板在本测试进程内装载。
const NpcMail = preload("res://runtime/npc_mail.gd")
const Villagers = preload("res://runtime/villagers.gd")


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	var cfg := NpcMail.config()
	test_mail_data()
	# 历史回归使用可回看的 V1.4 模板；Gemini 整表启用后仍然能测旧档。
	var active: Array=cfg.letters
	if active.any(func(l): return l.get("new_format",false)):
		cfg.letters=cfg.archive.filter(func(l): return not str(l.kind).begins_with("wish_"))
	test_mail_rules()
	test_mail_rotation()
	test_mail_session()
	test_receipts_and_rebuy()
	cfg.letters=active
	test_new_templates()
	print("Clear farm npc mail: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_mail_data() -> void:
	var cfg := NpcMail.config()
	var legacy: Array=(cfg.letters+cfg.archive).filter(func(l): return not l.get("new_format",false))
	check(legacy.size()==1601 and cfg.archive.filter(func(l): return str(l.kind).begins_with("wish_")).size()==1110,"V1.4 原有模板全部可寻址，心愿模板只在旧档索引")
	check(cfg.letters.all(func(l): return not str(l.kind).begins_with("wish_")),"现役模板没有心愿信")
	var bad := []
	for l in cfg.letters:
		if not (Villagers.ids().has(str(l.npc)) or l.npc in ["parent","mother","father","office","clinic"]) or str(l.body) == "" or str(l.subject) == "": bad.append(str(l.id))
		for item in l.attachments:
			if not Session.Config.items().has(str(item)): bad.append(str(l.id) + " " + str(item))
		if str(l.kind).begins_with("wish_") and not l.has("star"): bad.append(str(l.id) + " star")
	check(bad.is_empty(), "every letter has a villager, a body and real attachments: " + str(bad.slice(0, 5)))


func _facts(day: int, extra := {}) -> Dictionary:
	var f := {"day": day, "season": ["spring", "summer", "autumn", "winter"][((day - 1) / 28) % 4], "year": (day - 1) / 112 + 1,
		"met": {}, "hearts": {}, "wishes": {}, "open": {}, "rel": {}, "box": {}}
	f.merge(extra, true)
	return f


func test_mail_rules() -> void:
	var mayor := "npc.fujino_sohei"
	check(NpcMail.due(_facts(2)).is_empty(), "nobody met, no letters")
	check(NpcMail.due(_facts(2, {"met": {mayor: true}})) == ["mail.daily.notice.welcome"], "the mayor's welcome note on day 2")
	var everyone := {}
	var two := {}
	for id in Villagers.ids():
		everyone[id] = true
		two[id] = 2
	var box := {}
	for l in NpcMail.config().letters:
		if not str(l.kind) in ["seasonal_letter", "annual_letter"]: box[str(l.id)] = 1
	var seasonal := 0
	for day in range(1, 29):
		var got := NpcMail.due(_facts(day, {"met": everyone, "hearts": two, "box": box}))
		check(got.size() <= 2, "at most two letters a day")
		for inst in got:
			box[inst] = day
			if str(NpcMail.letter(inst).kind) in ["seasonal_letter", "annual_letter"]: seasonal += 1
	check(seasonal == 5, "five season letters in spring at most: %d" % seasonal)
	var wish := "%s:1" % mayor
	var f := _facts(10, {"met": {mayor: true}, "hearts": {mayor: 1}, "open": {wish: 10}, "box": {"mail.daily.notice.welcome": 2}})
	for on in [10,16,17]:
		f.day=on
		check(NpcMail.due(f).all(func(id): return not id.contains(".wish_")),"心愿开出或超过一周也不寄信")
	f.notices={"wish_tip":""}
	check(NpcMail.due(f).has("mail.daily.notice.wish_tip"),"实际接受后才寄说明")
	var nao := "npc.asakura_nao"
	var d := _facts(20, {"met": {nao: true}, "hearts": {nao: 10}, "rel": {nao: ["dating", 15]}})
	check(not NpcMail.due(d).has("mail.ext.asakura_nao.dating_letter.1"), "dating letters wait a week")
	d.day = 22
	check(NpcMail.due(d).has("mail.ext.asakura_nao.dating_letter.1") and not NpcMail.due(d).has("mail.ext.asakura_nao.dating_letter.2"), "the first dating letter after a week")
	d.box = {"mail.ext.asakura_nao.dating_letter.1": 22}
	d.day = 35
	check(not NpcMail.due(d).has("mail.ext.asakura_nao.dating_letter.2"), "the second waits for three weeks of dating")
	d.day = 36
	check(NpcMail.due(d).has("mail.ext.asakura_nao.dating_letter.2"), "the second after three weeks of dating, a week after the first")


## 2026-11-11 村民与节日检查：季节信、年度信轮着寄（原来三年只有排在前面的 5 人寄季节信、20 人寄年度信）；
## 同一人一天最多一封（原件 §3）；心愿当天开出当天做完、没寄过开口信，道谢信照样寄（原件 §6）。
func test_mail_rotation() -> void:
	var everyone := {}
	var hearts := {}
	for id in Villagers.ids():
		everyone[id] = true
		hearts[id] = 4
	var box := {}
	var senders := {}
	var twice := 0
	var per_season := {}
	for day in range(1, 337):
		var got := NpcMail.due(_facts(day, {"met": everyone, "hearts": hearts, "box": box}))
		var today := {}
		for inst in got:
			var l := NpcMail.letter(inst)
			box[inst] = day
			if not l.kind in NpcMail.config().timely:
				if today.has(str(l.npc)): twice += 1
				today[str(l.npc)] = true
			if str(l.kind) in ["seasonal_letter", "annual_letter"]:
				senders[str(l.npc)] = true
				var season := (day - 1) / 28
				per_season[season] = int(per_season.get(season, 0)) + 1
	check(twice == 0, "one letter a day from the same villager at most: %d" % twice)
	check(senders.size() == 56, "season and year letters take turns over three years: %d of 56" % senders.size())
	check(per_season.values().all(func(n): return int(n) <= 5), "still five season letters a season at most: " + str(per_season))
	var mayor := "npc.fujino_sohei"
	var f := _facts(12, {"met": {mayor: true}, "hearts": {mayor: 1}, "wishes": {mayor: [1]}, "box": {"mail.daily.notice.welcome": 2}})
	check(NpcMail.due(f).all(func(id): return not id.contains(".wish_")),"当面结算不发道谢信")


func test_mail_session() -> void:
	var s = new_session()
	var mayor := "npc.fujino_sohei"
	while int(s.view().minute) < 600: s.advance_time(10.0, false)
	var m := {}
	for c in s.live_characters():
		if str(c.id) == mayor: m = c
	goto(s, str(m.area), Vector2(m.position[0], m.position[1]))
	run(s, "talk", {"npc_id": mayor})
	home(s)
	run(s, "sleep")
	var mail: Dictionary = s.letters_status()
	var welcome := {}
	for l in mail.letters:
		if str(l.id) == "mail.daily.notice.welcome": welcome = l
	check(not welcome.is_empty() and str(welcome.body) != "" and str(welcome.sender) == "藤野宗平" and int(welcome.day) == 2, "the welcome note is in the mailbox on day 2")
	home(s)
	var read = run(s, "letter_read", {"letter_id": "mail.daily.notice.welcome"})
	check(str(read.result.letter.body) == str(welcome.body), "reading shows the body")
	reject(s, "letter_read", {"letter_id": "mail.ext.fujino_sohei.wish_01.wish_offer"}, "a letter that has not come")
	var doc = JSON.parse_string(s.ledger.to_json())
	doc.state.domains.game.social.npcs[mayor].points = 100
	var patched = s._ledger()
	check(patched.load_json(JSON.stringify(doc)).get("ok", false), "one heart with the mayor (fixture)")
	s.ledger = patched
	home(s)
	run(s, "sleep")
	check(not s._snapshot().mail.box.has("mail.ext.fujino_sohei.wish_01.wish_offer"),"心级到达不寄托付信")
	while int(s.view().minute)<600: s.advance_time(10.0,false)
	for c in s.live_characters():
		if c.id==mayor: goto(s,c.area,Vector2(c.position[0],c.position[1]))
	run(s,"wish_accept",{"npc_id":mayor,"star":1})
	home(s); run(s,"sleep")
	check(s._snapshot().mail.box.has("mail.daily.notice.wish_tip"),"当面接心愿后收到一次说明")
	var archived := "mail.ext.fujino_sohei.wish_01.wish_offer"
	_slots(s,func(old): old.state.domains.game.mail.box[archived]=2;old.state.domains.game.letters[archived]=2)
	var path: String = temp_root + "/mail.json"
	check(s.save_game(path).ok, "save with letters")
	var loaded = Session.new()
	loaded.configure_map("clear_farm")
	check(loaded.load_game(path).ok and loaded._snapshot().mail.box.size() == s._snapshot().mail.box.size(), "the mailbox survives a reload")
	check(loaded.letters_status().letters.any(func(l): return l.id==archived and l.read and not l.body.is_empty()),"旧档已读心愿信可回看")
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	var payload = JSON.parse_string(envelope.payload)
	payload.state.domains.game.mail.box["mail.nowhere"] = 3
	envelope.payload = JSON.stringify(payload)
	envelope.checksum = envelope.payload.sha256_text()
	var bad: String = temp_root + "/mail_bad.json"
	var f := FileAccess.open(bad, FileAccess.WRITE)
	f.store_string(JSON.stringify(envelope))
	f.close()
	check(not loaded.load_game(bad).ok, "an unknown letter in the mailbox is rejected")


## 邮件回执、配方补买（2026-11-07，原件 V1.4 邮件总规则）：满包时信照读、附件待领，空出位置再领；
## 配方信的附件领过以后，配方没学、配方纸又不在了，可以从原信付费补买一张（草莓酱 500G）。
func _slots(s, edit: Callable) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	edit.call(doc)
	var candidate = s._ledger()
	check(candidate.load_json(JSON.stringify(doc)).get("ok", false), "inventory fixture")
	s.ledger = candidate


func test_receipts_and_rebuy() -> void:
	var s = new_session()
	var id := "mail.daily.recipe.strawberry_jam"
	# 2026-11-09 草莓酱下架，这封信附的菜谱换成大福（tools/data/build_npc_mail.py 的 RECIPE_SWAP）。
	var page: String = "recipe_" + str(s.Config.item_id_by_name("大福"))
	var copy_price: int = maxi(500, int(s.Config.Economy.item_metadata(page).get("source_sale_price", 0)))
	var limit: int = s._bag_limit(s._snapshot())
	_slots(s, func(doc):
		if not doc.state.domains.game.has("mail"): doc.state.domains.game["mail"] = {"box": {}, "open": {}, "rel": {}}
		doc.state.domains.game.mail.box[id] = 1
		doc.state.money = 1000
		while doc.state.slots.size() < limit: doc.state.slots.append({"id": "stone", "quantity": 99, "quality": 0}))
	home(s)
	var read = run(s, "letter_read", {"letter_id": id})
	check(read.result.letter.has("pending") and read.result.letter.attachments.is_empty() and s._quantity(page) == 0, "a full bag still reads the letter; the recipe waits")
	var row := {}
	for l in s.letters_status().letters:
		if str(l.id) == id: row = l
	check(row.get("read", false) and row.get("pending", false) and int(row.get("rebuy", 0)) == 0, "the mailbox shows the attachment waiting")
	reject(s, "letter_claim", {"letter_id": id}, "still no room for the attachment")
	_slots(s, func(doc): doc.state.slots = doc.state.slots.filter(func(x): return str(x.id) != "stone"))
	run(s, "letter_claim", {"letter_id": id})
	check(s._quantity(page) == 1, "with room the waiting recipe is collected")
	reject(s, "letter_claim", {"letter_id": id}, "collected once")
	reject(s, "letter_rebuy", {"letter_id": id}, "no copy while the page is still in the bag")
	_slots(s, func(doc): doc.state.slots = doc.state.slots.filter(func(x): return str(x.id) != page))
	var money := int(s.view().money)
	for l in s.letters_status().letters:
		if str(l.id) == id: row = l
	check(int(row.get("rebuy", 0)) == copy_price, "after the page is gone a copy costs the source 500G or the page's price")
	run(s, "letter_rebuy", {"letter_id": id})
	check(s._quantity(page) == 1 and int(s.view().money) == money - copy_price, "the copy is bought from the letter")
	run(s, "learn_recipe", {"recipe_id": page.trim_prefix("recipe_")})
	reject(s, "letter_rebuy", {"letter_id": id}, "no copy once the recipe is learned")



func test_new_templates() -> void:
	var cfg := NpcMail.config()
	var old: Array = cfg.letters
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/npc_mail_v2.json")).letters
	for l in rows:
		l.priority=cfg.priority[l.kind]
		l.new_format=true
	cfg.letters=rows
	NpcMail._index_templates()
	var npc := "npc.asakura_chinatsu"
	var event := npc+".heart_02"
	var f := _facts(6,{"seed":"mail-test","weather":"sun","festival":"","met":{npc:true},"hearts":{npc:3},
		"npcs":{npc:{"points":300}},"seen":{},"notices":{"pet_adopt":"","fish_shop_weather":""},
		"rescue":{"reason":"timeout","area":"old_mine","finder":""},"rel":{npc:["dating",1]},"savings":{"1":1}})
	var due := NpcMail.due(f)
	check(due.slice(0,4)==["v2.test.unlock","v2.test.story_invite","v2.test.shop_notice/d6","v2.test.rescue_mine/d6"],"三封行动通知和唯一矿内事故信全部优先："+str(due))
	check(due.has("v2.test.family") and due.has("v2.test.dating"),"父母无见面门槛，交往邀请使用交往日")
	var trigger: Dictionary = NpcMail.HeartEvents.event(event).trigger
	var prerequisite := "npc.asakura_nao.heart_02"
	trigger.after_events=[prerequisite]
	check(not NpcMail.due(f).has("v2.test.story_invite"),"其他人的前置未看不发约见")
	f.npcs["npc.asakura_nao"]={"stories":[2]}
	check(NpcMail.due(f).has("v2.test.story_invite"),"跨人前置满足时补约")
	trigger.erase("after_events")
	f.npcs[npc].stories=[2]
	f.seen[event]={"day":5}
	f.box={"v2.test.family":2,"v2.test.dating":3}
	due=NpcMail.due(f)
	check(due.has("v2.test.recipe") and due.has("v2.test.story_followup") and not due.has("v2.test.story_invite"),"三心菜谱与演完次晨后续")
	f.day=113; f.rel={npc:["married",1]}; f.away=[npc]; f.weather="rain"
	f.box["v2.test.recipe"]=6
	due=NpcMail.due(f)
	check(due.has("v2.test.anniversary/d113") and due.has("v2.test.spouse_away") and due.has("v2.test.news"),"实婚周年、外出行程及春雨近况")
	f.box["v2.test.news"]=7
	var gift: Dictionary=rows[0]
	for on in range(114,1114):
		f.day=on
		if not NpcMail.due(f).has(NpcMail.instance(gift,f)): continue
		f.box[NpcMail.instance(gift,f)]=on
		var index := NpcMail.pool_index(gift,f.seed,on)
		check(index==NpcMail.pool_index(gift,f.seed,on) and index>=0,"重复礼物的附件稳定抽取")
		f.day+=1
		check(not NpcMail.due(f).has(NpcMail.instance(gift,f)),"礼物跨日冷却")
		break
	check(f.box.keys().any(func(id): return id.begins_with("v2.test.random_gift/d")),"随机礼物按日实例寄达")
	# 真实日结：已见过寄信人且三心，写信箱并学菜，不依赖拆信或背包容量。
	var session=new_session()
	while int(session.view().minute)<660: session.advance_time(10.0,false)
	for c in session.live_characters():
		if c.id==npc: goto(session,c.area,Vector2(c.position[0],c.position[1]))
	run(session,"talk",{"npc_id":npc})
	_slots(session,func(doc):
		doc.state.domains.game.social.npcs[npc].points=300
		doc.state.domains.game.social.npcs[npc].wishes=[1])
	home(session);run(session,"sleep")
	check(session._snapshot().mail.box.has("v2.test.recipe") and "food_01_3" in session.view().kitchen.learned,"菜谱寄达即学会")
	var rod: Dictionary=session.letters_status().letters.filter(func(l): return l.id=="hamano_rod")[0]
	check(rod.title=="固定编号校验" and not session._snapshot().mail.box.has("v2.test.rod"),"领竿信原编号覆盖，一次寄到")
	home(session);run(session,"letter_read",{"letter_id":"hamano_rod"})
	check(session.letters_status().letters.any(func(l): return l.id=="hamano_rod" and l.read and l.title=="固定编号校验"),"读后仍显示本版文字")
	_slots(session,func(doc): doc.state.domains.game.mail.erase("editions"))
	check(session.letters_status().letters.any(func(l): return l.id=="hamano_rod" and l.read and l.title!="固定编号校验"),"旧档已读系统信保留原文")
	var recipe_path: String=temp_root+"/mail_recipe_v2.json"
	check(session.save_game(recipe_path).ok,"保存自动学会的食谱")
	var recovered=Session.new();recovered.configure_map("clear_farm")
	var loaded=recovered.load_game(recipe_path)
	check(loaded.ok and "food_01_3" in recovered.view().kitchen.learned,"日结学会的食谱读档："+str(loaded))
	# 次日只留礼物、里程碑和救援稿，强制抽中以检查写盘和附件发放。
	cfg.letters=rows.filter(func(l): return l.kind in ["random_gift","family","rescue"])
	var chance=cfg.gift_roll.base_percent
	cfg.gift_roll.base_percent=100
	_slots(session,func(doc): doc.state.money=1500)
	goto(session,"shiomi_harbor",Vector2(160,160))
	var timed=session.advance_time(1600.0,false)
	check(timed.ok,"港口强制过夜："+str(timed))
	var state: Dictionary=session._snapshot()
	var morning := int(session.view().day)
	var rescue_id := "v2.test.rescue/d%d" % morning
	var gift_id := "v2.test.random_gift/d%d" % morning
	check(state.mail.box.has(rescue_id) and state.mail.details[rescue_id].area=="shiomi_harbor" and int(state.mail.details[rescue_id].fee)==100,"事故信记录原地点与实际诊费")
	check(state.mail.box.has("v2.test.family") and int(state.mail.savings["1"])<morning,"权威余额首次达档后寄父母信")
	check(state.mail.draws.has(gift_id),"抽中的实物及数量已入档")
	var restored=Session.new()
	restored.configure_map("clear_farm")
	var save_path: String=temp_root+"/mail_incident.json"
	check(session.save_game(save_path).ok and restored.load_game(save_path).ok,"事故与礼物实例可重载")
	if restored.ledger!=null and state.mail.draws.has(gift_id):
		var draw: Dictionary=state.mail.draws[gift_id]
		var before: int=restored._quantity(draw.item)
		home(restored);run(restored,"letter_read",{"letter_id":gift_id})
		check(restored._quantity(draw.item)==before+int(draw.quantity),"领取的是投递时固定的物品")
		reject(restored,"letter_read",{"letter_id":gift_id},"礼物不能领第二次")
	cfg.gift_roll.base_percent=chance
	cfg.letters=old
	NpcMail._index_templates()

extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 2026-11-09 复查建议：验证概率分布、容量边界、经验与迁移，不涉及移交玩法。
const Config = preload("res://runtime/game_config.gd")

func test_distributions() -> void:
	# 宠物挖宝 2026-11-10 主管定加了面子、玻璃弹珠、铁皮玩具车（各 1），总权重 103：按总权重均匀取样。
	for entry in [[Config.WIND_GROUND_WEIGHTS,[60,10,30]],[Config.PET_TREASURE_WEIGHTS,[25,15,10,10,15,5,3,15,1,1,1,1,1]],[Config.DUEL_KIND_WEIGHTS,[70,15,15]]]:
		var counts=[]
		counts.resize(entry[0].size()); counts.fill(0)
		var total=0
		for w in entry[1]: total+=int(w)
		for i in total: counts[Config.weighted_index(entry[0],(i+0.5)/float(total))]+=1
		check(counts==entry[1],"掉落及种类权重符合授权分布")
	check(Config.BACKPACK_PRICES==[2000,8000,20000],"背包升级费用")
	for pair in [[0,2],[16,2],[17,3],[33,3],[34,4],[50,5],[67,6],[84,7],[100,8]]:
		check(Session._pet_pack_slots({"drills":{"pack":pair[0]}})==pair[1],"小背包扩容边界 %d" % pair[0])
	var s=new_session()
	for day in range(1,113):
		var season=["spring","summer","autumn","winter"][int((day-1)/28)]
		var spots=s._herb_spots(s._save_id,day,season)
		check(spots.size()==3 and spots==s._herb_spots(s._save_id,day,season),"采药人每日稳定选择三个点")
		for spot in spots: check(Config.forage()[Config.forage_point(spot,season)].item!="lingzhi","采药人排除灵芝")
	# 构造来自旧选择算法的真实候选，验证迁移前一天留下的领取记录也能读。
	var checked_prior=false
	for day in range(1,113):
		var season=["spring","summer","autumn","winter"][int((day-1)/28)]
		var old_spots=s._herb_spots("review_herb",day,season,true)
		var new_spots=s._herb_spots("review_herb",day,season)
		if old_spots==new_spots: continue
		var picks={"day":day,"spots":old_spots}
		check(s._valid_herb_picks(picks,"review_herb",day+2,day+1),"迁移前一天的旧采药记录有效")
		check(s._valid_herb_picks(picks,"review_herb",day+2,day),"迁移当天的旧采药记录有效")
		check(not s._valid_herb_picks(picks,"review_herb",day+2,maxi(0,day-1)),"迁移后的采药记录不能使用旧稀有点")
		checked_prior=true
		break
	# 2026-11-09 新物品表没有灵芝，采药点里不再有灵芝点，新旧选点完全相同；有灵芝点时才要求找到有差别的日子。
	var has_lingzhi=Config.forage().values().any(func(p): return str(p.item)=="lingzhi")
	check(checked_prior or not has_lingzhi,"旧采药兼容用例覆盖新旧候选确有差异的日期")
	check(is_equal_approx(Session.PET_FETCH_CHANCE,0.2),"正式晨间叼物概率20%")
	check(Config.livestock().pet_pickup_chance==null,"旧核心不另发一次叼物奖励")

func test_progression_values() -> void:
	var rules=Config.progression(); var bridge=Session.Progression.new()
	var configured=bridge.configure(rules,"review_xp",32)
	check(configured.ok,"配置生活经验")
	if not configured.ok: return
	var saved=bridge.initial_snapshot(); var seq=1
	for category in ["insect","fish"]:
		for rank in [1,2,3,4,5]:
			var candidates=rules.species.keys().filter(func(id): return rules.species[id].category==category and int(rules.species[id].rank)==rank)
			if candidates.is_empty(): continue
			var outcome={"id":candidates[0]}
			if category=="fish": outcome.merge({"size":10,"perfect":false})
			var before=bridge.inspect(saved)
			var r=bridge.plan_observation(saved,seq,"insect_caught" if category=="insect" else "fish_caught",outcome,{"day":1})
			check(r.ok,"已确认星级能结算经验")
			if not r.ok: continue
			var amount=5+rank*5+(20 if category=="insect" else 0)
			var skill="catching" if category=="insect" else "fishing"
			check(int(r.view.xp.get(skill,0))-int(before.view.xp.get(skill,0))==amount,"按星级发经验，首见奖励独立")
			saved=r.candidate; seq+=1
	var species=rules.species.keys().filter(func(id):return rules.species[id].category=="insect")[0]
	var old=int(bridge.inspect(saved).view.xp.get("raising",0))
	var result=bridge.plan_observation(saved,seq,"insect_metamorphosed",{"id":species},{"day":1})
	check(result.ok and int(result.view.xp.get("raising",0))==old+15,"成功蜕变给予15养虫经验")
	if result.ok: check(not bridge.plan_observation(result.candidate,seq,"insect_metamorphosed",{"id":species},{"day":1}).ok,"同一父事务不能再次记经验")

func test_review_migration() -> void:
	var s=new_session()
	print("REVIEW_CURRENT_FINGERPRINT=",s._save_fingerprint())
	var path=temp_root+"/pre_review.json"
	check(s.save_game(path).ok,"保存迁移测试输入")
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(path)); var root=JSON.parse_string(envelope.payload)
	# 用旧观察配置构造兼容输入，清楚标为测试夹具，不冒充旧版实机档。
	var old_config=Config.progression()
	for species in old_config.species.values(): species.rank=1
	var old_bridge=Session.Progression.new()
	check(old_bridge.configure(old_config,s._save_id,32).ok,"构造复查前经验配置")
	root.state.domains.game.progression.config_hash=old_bridge._hash
	envelope.config_hash="f419ace65671b29ec052bd81fe980e89d8160d148b9736e4db2f21a280f755ca"
	envelope.payload=JSON.stringify(root); envelope.checksum=envelope.payload.sha256_text()
	write_text(path,JSON.stringify(envelope))
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	var result=loaded.load_game(path)
	check(result.ok,"复查前配置迁移成功："+str(result))
	if result.ok:
		check(loaded.view().money==s.view().money,"迁移不改已有钱数")
		check(int(loaded._snapshot().review_rules_day)==int(s.view().day),"迁移当天保留旧随机点规则")
		check(loaded.save_game(path).ok,"迁移后能重存")
		check(loaded.load_game(path).ok,"新指纹档可再次读取")

func _initialize() -> void:
	preload("res://tests/clear_farm/legacy_world.gd").apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_distributions(); test_progression_values(); test_review_migration()
	print("复查建议: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

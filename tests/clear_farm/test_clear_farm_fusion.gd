extends "res://tests/clear_farm/test_clear_farm_main_story.gd"
## 本殿融合。预备亲本用已有赛奖夹具，修殿、融合、存读、解体均走正式入口。
const ALTAR := Vector2(176,168)

func prepare_hall(s) -> void:
	materials(s)
	deep(s,50)
	needs_done(s)
	goto(s,"misake",MainStory.board_at("ruin_02"))
	run(s,"main_story_finish",{"scene_id":"shrine"})
	for id in ["ruin_01","ruin_02","ruin_03","ruin_04"]:
		goto(s,"misake",MainStory.board_at(id))
		run(s,"temple_repair",{"id":id})

func prepare_parents(s) -> Array:
	give_bugs(s,["独角仙","锹形虫"])
	var ids: Array = s._snapshot().insects.bugs.keys()
	patch(s,func(game):
		for id in ids:
			var bug: Dictionary = game.insects.bugs[id]
			bug.level = 10
			bug.xp = s.Insects.xp_for_level(10)
			bug.affection = 42
			bug.skills = s.InsectLife.skills_for(bug.species,10)
		game.insects.bugs[ids[0]].shiny = true
		if game.has("insect_cage"): game.insect_boxes["home:11,11"].ids.append_array(ids),"两只满级亲本")
	run(s,"insect_name",{"insect_id":ids[0],"name":"小黑"})
	return ids

func test_fusion() -> void:
	var s = new_session()
	home(s)
	reject(s,"craft",{"recipe_id":"fusion_table"},"农场不能制作融合台")
	var rules: Dictionary=s.InsectLife.fusion_engine().settings
	check(rules.reroll_if_one_sided and is_equal_approx(rules.one_sided_threshold,0.9),"一边倒重抽开启且阈值为 0.9")
	var args := {"plot_id":"","insect_a":"a","insect_b":"b","skills":[],"passive":"a","seed":890}
	goto(s,"temple_honden",ALTAR)
	check(refused(s,"insect_fuse",args,"未修复的本殿")=="feature_locked","修复解锁")
	prepare_hall(s)
	var pair := prepare_parents(s)
	args.insect_a=pair[0]; args.insect_b=pair[1]
	var before: Dictionary = s._snapshot().insects.bugs
	goto(s,"misake",Vector2(1520,736))
	check(refused(s,"insect_fuse",args,"室外旧修复牌")=="temple_out_of_reach","室外不能融合")
	goto(s,"misake",MainStory.board_at("ruin_04"))
	check(s.enter_hall("ruin_04").ok,"从木牌进入已修复本殿")
	reject(s,"insect_fuse",args,"殿门口与供品台有距离")
	goto(s,"temple_honden",ALTAR)
	var preview: Dictionary=s.fusion_preview(pair[0],pair[1])
	check(preview.ok,"本殿可以预览")
	if not preview.ok: return
	args.seed=preview.plan.seed
	args.skills=[preview.skills[0]]; args.passive=preview.passives.keys()[0]
	reject(s,"insect_fuse",args.merged({"insect_b":pair[0]},true),"不能和自己融合")
	reject(s,"insect_fuse",args.merged({"skills":["虚构招式"]},true),"拒绝越过预览的招式")
	reject(s,"insect_fuse",args.merged({"skills":[preview.skills[0],preview.skills[0]]},true),"拒绝重复招")
	reject(s,"insect_fuse",args.merged({"passive":"c"},true),"拒绝未提供的被动")
	var illegal: Dictionary = before[pair[0]].duplicate(true)
	var sample: Dictionary = s._snapshot()
	sample.insects.bugs[pair[0]]=illegal
	illegal.adult=false
	check(s._fusion_pair(sample,pair[0],pair[1],42).error=="fusion_needs_max_level","幼虫不能融合")
	illegal.adult=true; illegal.level=9
	check(s._fusion_pair(sample,pair[0],pair[1],42).error=="fusion_needs_max_level","九级成虫不能融合")
	for species in s.InsectLife.species():
		if not s.InsectLife.metadata(species).get("ancient",false): continue
		var p: Dictionary=s.InsectLife.generated("fusion_test",species,"ancient")
		var own: String=s.InsectLife.own_kit(species).unique
		if own!="":
			p.skills=[own]
			check(not own in s.InsectLife.fusion_parent(p).skills,"远古专属招不参与继承 "+own)
	var done=run(s,"insect_fuse",args)
	if not done.ok: return
	var uid: String=done.result.insect_id
	var bug: Dictionary=s._snapshot().insects.bugs[uid]
	check(s.Ledger._encode(bug.fusion_plan)==s.Ledger._encode(preview.plan) and s.Ledger._encode(bug.harmony)==s.Ledger._encode(preview.score),"现场预览和确认完全相同")
	check(bug.species==bug.parts[int(preview.plan.body)] and bug.level==1 and not bug.get("shiny",false),"身体来自收据，融合不产生异色")
	check(bug.skills==args.skills and done.result.fused.from_names==["小黑",""],"自选一招，保留亲本名字")
	for stat in s.Insects.ATTRS:
		check(int(bug.stats[stat])==maxi(before[pair[0]].stats[stat],before[pair[1]].stats[stat]),"属性取高 "+stat)
	check(s.fusion_information(uid).parent_names[0]=="小黑" and bug.harmony["items"].size()==5,"详情列五项及个体来源")
	check(s._snapshot().insects.bugs.size()==1 and not s._snapshot().insect_names.has(pair[0]),"亲本离开虫箱")
	check(s.view().fusion_book.size()==1 and s.view().fusion_book[0].best==bug.harmony.total and done.result.fused.new_combo,"首个组合及最高分")
	var frozen_path := temp_root+"/fusion.json"
	check(s.save_game(frozen_path).ok,"写入存档")
	var again=Session.new(); again.configure_map("clear_farm")
	var loaded: Dictionary=again.load_game(frozen_path)
	check(loaded.ok,"整档读回 "+str(loaded))
	if not loaded.ok: return
	var engine=s.InsectLife.fusion_engine()
	check(engine.restore(again.fusion_information(uid).fusion_plan,true).layout==engine.restore(preview.plan,true).layout,"存读前后每个摆放和切图一致")
	goto(again,"temple_honden",ALTAR)
	check(again._fusion_pair(again._snapshot(),uid,pair[0],42).error=="fused_cannot_fuse","融合虫不能再次融合")
	var wrong: Dictionary=again._snapshot()
	wrong.insect_ecology.origins[uid].initial.stats["攻击"]+=1
	check(not s.InsectLife.valid_state(wrong.insect_ecology,wrong.insects,wrong.capture,s._save_id,int(s.view().day)),"伪造的出生属性被拒")
	var wrong_plan: Dictionary=again._snapshot()
	wrong_plan.insects.bugs[uid].fusion_plan.mask=int(bug.fusion_plan.mask)^2
	check(not s.InsectLife.valid_state(wrong_plan.insect_ecology,wrong_plan.insects,wrong_plan.capture,s._save_id,int(s.view().day)),"篡改部件收据被拒")
	var fighter: Dictionary=again._player_fighter(again._domains_for_tick(),uid)
	check(fighter.skills==s.InsectLife.battle_skills(args.skills) and fighter.element==bug.element,"正式斗虫携带确认过的招式与系别")
	_test_historical_pack(s,frozen_path,uid,preview.plan)
	_test_old_save(s,frozen_path,uid)
	home(again); run(again,"sleep")
	reject(again,"insect_unfuse",{"insect_id":uid},"家里不能解体")
	goto(again,"temple_honden",ALTAR)
	var split=run(again,"insect_unfuse",{"insect_id":uid})
	if not split.ok: return
	var after: Dictionary=again._snapshot().insects.bugs
	for id in pair:
		var expected: Dictionary=before[id].duplicate(true)
		expected.reared+=1
		check(s.Ledger._encode(after.get(id))==s.Ledger._encode(expected),"返还原个体及饲养天数 "+str(id))
	check(again._snapshot().insect_names.get(pair[0])=="小黑","返还亲本名字")
	reject(again,"insect_unfuse",{"insect_id":uid},"不能重复领取")
	var reverse: Dictionary=again.fusion_preview(pair[1],pair[0])
	if not reverse.ok: check(false,"返还后可再次融合"); return
	var second=run(again,"insect_fuse",args.merged({"insect_a":pair[1],"insect_b":pair[0],"seed":reverse.plan.seed,"skills":[],"passive":reverse.passives.keys()[0]},true))
	check(second.ok and not second.result.fused.new_combo and again.view().fusion_book.size()==1 and again.view().fusion_book[0].best==maxi(bug.harmony.total,reverse.score.total),"对调双亲只保留同一条最高分")

## 当前包更新后，正式读档须从旧包找回当时的几何、分数与图件。
func _test_historical_pack(s, file: String, uid: String, plan: Dictionary) -> void:
	var active = s.InsectLife.fusion_engine()
	var history: String = temp_root+"/history"
	var directory := history.path_join(str(plan.get("art_version",plan.lookup_sha256)))
	var images := history.path_join("images")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(images))
	for suffix in ["lookup.zip","skins.zip","parts.json","rules.json","signatures.json"]:
		var name: String = "insect_fusion_"+suffix
		check(DirAccess.copy_absolute("res://config/"+name,directory.path_join(name))==OK,"准备旧包 "+suffix)
	if plan.has("art_version"):
		var marker := FileAccess.open(directory.path_join("insect_fusion_version.json"),FileAccess.WRITE)
		marker.store_string(JSON.stringify(plan.art_version))
		marker.close()
	var inventory := {}
	for parent in plan.parents:
		for piece in active.atlas[parent.id].pieces.values():
			var name: String = piece.file
			if inventory.has(name): continue
			var source := "res://assets/items/insect_parts_v3/"+name
			var key := FileAccess.get_sha256(source)+".png"
			check(DirAccess.copy_absolute(source,images.path_join(key))==OK,"历史原图 "+name)
			inventory[name]=key
	var index := FileAccess.open(directory.path_join("originals.json"),FileAccess.WRITE)
	index.store_string(JSON.stringify(inventory))
	index.close()
	var current: Dictionary = active.restore(plan,true).layout
	var default_history: String = s.InsectLife._fusion_history
	s.InsectLife._fusion_history = history
	active.release_id = "另一个美术版本".sha256_text()
	var offline: Dictionary = plan.duplicate(true)
	offline.erase("art_version")
	check(active.restore(offline).has("plan"),"演示及离线工具的 3.8 收据无需游戏版本字段")
	var stamped: Dictionary = offline.duplicate(true)
	stamped.art_version = active.release_id
	check(active.restore(stamped).get("plan",{}).get("art_version")==stamped.art_version,"新游戏收据固定美术版本")
	var reopened=Session.new()
	reopened.configure_map("clear_farm")
	var loaded: Dictionary=reopened.load_game(file)
	check(loaded.ok,"现行包已换，整份旧游戏仍能加载 "+str(loaded.get("error","")))
	if loaded.ok:
		var record: Dictionary = reopened.fusion_information(uid)
		var historical = s.InsectLife.fusion_engine(record.fusion_plan)
		var restored: Dictionary = historical.restore(record.fusion_plan,true)
		check(historical.pack_dir==directory and s.Ledger._encode(restored.score)==s.Ledger._encode(record.harmony),"找回历史包及原协调度")
		var layout: Dictionary = restored.layout.duplicate(true)
		var all_pixels := true
		for key in layout.parts:
			var piece: Dictionary = layout.parts[key]
			var original: String = current.parts[key].file
			if original.is_empty(): continue
			all_pixels = all_pixels and FileAccess.get_sha256(layout.parts_dir.path_join(piece.file))==FileAccess.get_sha256(current.parts_dir.path_join(original))
			piece.file=original
		layout.parts_dir=current.parts_dir
		check(all_pixels and s.Ledger._encode(layout)==s.Ledger._encode(current),"换包后逐件原图与绘制布局完全相同")
	active.release_id = plan.get("art_version",plan.lookup_sha256)
	s.InsectLife._fusion_history = default_history
	s.InsectLife._previous_fusion = null
	# 旧换头包早于飞行档发布。模拟现役表随下一次换头换了几何指纹。
	var old_rules: Dictionary = active.rules.duplicate()
	old_rules.erase("flight")
	var rule_file := FileAccess.open(directory.path_join("insect_fusion_rules.json"),FileAccess.WRITE)
	rule_file.store_string(JSON.stringify(old_rules))
	rule_file.close()
	var engine_type = s.InsectLife.FusionEngine
	var original_table: Dictionary = engine_type.Tables.doc(engine_type.FLIGHT)
	var after_head_change := original_table.duplicate()
	after_head_change.geometry_sha256 = "下次换头".sha256_text()
	engine_type.Tables._docs[engine_type.FLIGHT] = after_head_change
	var archived = engine_type.new(directory)
	var legacy := plan.duplicate(true)
	legacy.erase("flight_tier")
	var replay: Dictionary = archived.restore(legacy)
	check(replay.has("plan") and archived.battle_traits(legacy).flight_tier == plan.flight_tier,
		"无飞行查表的历史换头包能复原，并按旧翼源得到飞行档")
	engine_type.Tables._docs[engine_type.FLIGHT] = original_table

func _test_old_save(s, path: String, uid: String) -> void:
	var doc=JSON.parse_string(FileAccess.get_file_as_string(path))
	var payload=JSON.parse_string(doc.payload)
	var g: Dictionary=payload.state.domains.game
	var origin: Dictionary=g.insect_ecology.origins[uid]
	for b in [g.insects.bugs[uid],origin.initial]: b.fusion_plan.erase("flight_tier")
	for row in origin.return_parents: row.bug.erase("flight_tier")
	doc.payload=JSON.stringify(payload); doc.checksum=doc.payload.sha256_text()
	var earlier := FileAccess.open(temp_root+"/round4.json",FileAccess.WRITE)
	earlier.store_string(JSON.stringify(doc)); earlier.close()
	var round4=Session.new(); round4.configure_map("clear_farm")
	check(round4.load_game(temp_root+"/round4.json").ok,"第四轮无飞行档的完整存档可读")
	origin.erase("return_parents")
	for b in [g.insects.bugs[uid],origin.initial]:
		for field in ["fusion_plan","harmony","fusion_passive","secondary_element"]: b.erase(field)
		b.looks={"body":b.parts[0],"head":b.parts[1]}
		b.species=b.parts[0]
		b.skills=s.InsectLife.skills_for(b.species,1)
	var pair: Array=origin.initial.parts
	g.fusion_book={"|".join(pair):1,"%s|%s"%[pair[1],pair[0]]:1}
	doc.payload=JSON.stringify(payload); doc.checksum=doc.payload.sha256_text()
	var file=FileAccess.open(temp_root+"/old.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(doc)); file.close()
	var old=Session.new(); old.configure_map("clear_farm")
	var loaded: Dictionary=old.load_game(temp_root+"/old.json")
	check(loaded.ok,"旧版五部件虫和整数日期图鉴读档 "+str(loaded))
	if loaded.ok:
		check(old.view().fusion_book.size()==1 and old.view().fusion_book[0].best==-1,"旧双向记录合并，未评分")
		goto(old,"temple_honden",ALTAR)
		check(refused(old,"insect_unfuse",{"insect_id":uid},"旧融合没有亲本快照")=="fusion_no_parents","保留原虫")
		# 历史六属性草稿档仍沿用版本 2 → 3 → 4 的原迁移。
		var game: Dictionary=old._snapshot()
		game.insects.version=2
		var ranges: Dictionary=s.InsectLife.core_config().species_data
		for b in [game.insects.bugs[uid],game.insect_ecology.origins[uid].initial]:
			b.stats=s.Insects.rescale(b.stats,ranges[b.species].range,s.InsectLife._ranges_v2[b.species])
		var up=s.InsectLife.upgrade_insects(game.insects,game.insect_ecology,s._save_id)
		if up.ok: up=s.InsectLife.upgrade_adults(up.insects,up.ecology,s._save_id)
		check(up.ok and s.InsectLife.valid_state(up.ecology,up.insects,game.capture,s._save_id,int(old.view().day)),"版本 2 的融合虫仍能迁移")

func test_caged_parents() -> void:
	old_start_kit=false
	var s=new_session()
	home(s); run(s,"sleep")
	at_site(s,"ahu_insect_shop"); s.advance_time(300.0,false)
	run(s,"npc_gift",{"gift_id":"ahu_welcome"})
	prepare_hall(s)
	var pair := prepare_parents(s)
	goto(s,"home",Vector2(184,200))
	for uid in pair: run(s,"insect_store",{"insect_id":uid,"put":true})
	goto(s,"misake",MainStory.board_at("ruin_04"))
	check(s.enter_hall("ruin_04").ok,"带着捕虫笼进殿")
	goto(s,"temple_honden",ALTAR)
	var preview: Dictionary=s.fusion_preview(pair[0],pair[1])
	check(preview.ok,"两只笼里的成虫可预览")
	if not preview.ok: return
	var args={"plot_id":"","insect_a":pair[0],"insect_b":pair[1],"skills":[preview.skills[0]],"passive":preview.passives.keys()[0],"seed":preview.plan.seed}
	var done=run(s,"insect_fuse",args)
	if not done.ok: return
	var uid: String=done.result.insect_id
	check(s._snapshot().insect_storage.has(uid) and not s.fusion_information(uid).is_empty(),"融合虫在笼里也可看收据")
	var path:=temp_root+"/caged.json"
	check(s.save_game(path).ok,"笼里融合虫可存档")
	var again=Session.new(); again.configure_map("clear_farm")
	check(again.load_game(path).ok,"笼里融合虫可读档")
	goto(again,"temple_honden",ALTAR)
	var split=run(again,"insect_unfuse",{"insect_id":uid})
	if split.ok:
		var cage: Dictionary=again._snapshot().insect_storage
		check(cage.has(pair[0]) and cage.has(pair[1]) and not cage.has(uid),"两只原虫都返还捕虫笼")

func _run_all() -> void:
	test_fusion()
	test_caged_parents()
	print("Clear farm fusion: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

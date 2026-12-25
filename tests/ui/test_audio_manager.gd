extends SceneTree
## 声音（2026-11-08，ui/audio/audio_manager.gd）：清单里的文件都在、读得出来，音乐和环境声首尾循环；会话命令的音效、脚步声都有；
## 各地图、季节、时段、天气挑出来的曲子和环境声都在清单里；播放、换曲、压栈、音量、按钮点击声都正常。只管表现，不碰存档。
## 2026-11-09 音乐重做：野外按歌单放（放完留空、换歌单不硬切），暴风雨只听风雨声，钓鱼曲、各地点的曲子。
const AudioManager = preload("res://ui/audio/audio_manager.gd")
const FishingFeel = preload("res://ui/clear_farm/fishing_feel.gd")
var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + label)


func _initialize() -> void:
	call_deferred("run")


## 钓鱼手感的声音（2026-11-14，docs/gameplay/钓鱼手感方案.md 第五节）：三条持续声是循环、一次性音效都在；
## hold 续着就响、音量回 0 就停、没人续自己停、hush 全停；fishing_feel.gd 按引擎快照开关三条持续声，钓完全停。
func _fishing_feel_sounds(audio) -> void:
	for id in ["fish_reel_loop", "fish_drag_loop", "fish_line_hum"]:
		check(audio.has_sound("sfx", id) and bool(audio.manifest.sfx[id].get("loop", false)), "钓鱼持续声 %s 是循环" % id)
	for id in ["fish_hookset", "fish_jerk", "fish_surge", "fish_burst_reel", "fish_thud"]:
		check(audio._variant(id) != "", "钓鱼音效 " + id)
	check(audio._variants.get("fish_jerk", []).size() == 3, "鱼拽一下有 3 个变体")
	audio._variant("fish_strain")
	check(audio._variants.get("fish_strain", []).size() == 3, "竿嘎吱有 3 个变体")
	check(audio._variant("fish_reel_loop") == "fish_reel_loop" and not audio._variants.get("fish_reel", []).has("fish_reel_loop"), "收线持续声不混进老收线声的变体")
	audio.hold("fish_reel_loop", 1.0, 1.05)
	await process_frame
	await process_frame
	check(audio.holding("fish_reel_loop"), "持续声续着就响")
	for i in 12:
		audio.hold("fish_reel_loop", 0.0)
		await create_timer(0.05).timeout
	check(not audio.holding("fish_reel_loop") and audio._holds.has("fish_reel_loop"), "音量回 0 就停（播放器留着下次用）")
	audio.hold("fish_drag_loop", 0.8)
	await process_frame
	await process_frame
	check(audio.holding("fish_drag_loop"), "卸力器声响了")
	await create_timer(0.7).timeout
	check(not audio.holding("fish_drag_loop"), "没人续自己淡出停掉")
	audio.hold("fish_line_hum", 1.0)
	audio.hold("fish_reel_loop", 1.0)
	await process_frame
	audio.hush()
	check(audio._holds.is_empty() and not audio.holding("fish_line_hum"), "hush 全停")
	# fishing_feel.gd：拉对方向鱼在变近只响收线声；松手鱼在变远只响（轻一半的）卸力器声；张力过七成鱼线唱起来；钓完全停
	var feel = FishingFeel.new(audio)
	var snap := {"state": "FIGHT", "depth": 0.6, "x": 0.1, "tension": 0.3, "phase": "steady"}
	for i in 12:
		snap.depth -= 0.002
		feel.fight(0.02, snap.duplicate(), true, false)
		await process_frame
	check(float(feel.last.reel) > 0.5 and float(feel.last.drag) == 0.0 and audio.holding("fish_reel_loop"), "真收线时收线声响、卸力器不响")
	for i in 12:
		snap.depth += 0.0012
		feel.fight(0.02, snap.duplicate(), false, false)
		await process_frame
	check(float(feel.last.reel) == 0.0 and float(feel.last.drag) > 0.0 and float(feel.last.drag) <= 0.5, "松手放线：收线声停，卸力器轻轻响")
	snap.tension = 0.9
	feel.fight(0.02, snap.duplicate(), true, false)
	check(float(feel.last.hum) > 0.5, "张力过七成鱼线唱起来")
	snap.phase = "surge"
	feel.fight(0.02, snap.duplicate(), false, true)
	check(float(feel.last.drag) >= 0.8, "冲刺时线被猛拽出去")
	feel.stop()
	check(audio._holds.is_empty(), "钓完三条持续声全停")
	await _signature_sounds(audio)
	_pickup_sounds(audio)


## 有没有一台音效播放器正在放这一类声音（编号或它的变体）
## 捡东西的“啵”（2026-11-17）：六类各 3 个变体都在清单里、能读；按物品类别挑声音；连着捡音高一个比一个高，断了从头；
## 地上掉落物吸到身上、采集、捡被风吹落的东西都走这个（不再是通用的 item_pickup）。
func _pickup_sounds(audio) -> void:
	for kind in ["light", "wood", "stone", "bug", "fish", "item"]:
		for k in 3:
			check(audio.has_sound("sfx", "pick_%s_%d" % [kind, k]), "拾取音 pick_%s_%d 在清单里" % [kind, k])
	var cases := {"wood": "wood", "stone": "stone", "copper_ore": "stone", "calcite": "stone", "forage_01_1": "light", "flower_01_1": "light",
		"insect_v3_001": "bug", "fish_04_1": "fish", "fiber": "light"}
	for id in cases:
		check(audio.pickup_kind(id) == cases[id], "%s 算 %s 类（%s）" % [id, cases[id], audio.pickup_kind(id)])
	audio._pick_ms = -100000
	var p0: float = audio.pickup_pop("wood")
	check(audio.last_sfx.begins_with("pick_wood"), "木头响木声（%s）" % audio.last_sfx)
	var p1: float = audio.pickup_pop("stone")
	var p2: float = audio.pickup_pop("stone")
	check(audio.last_sfx.begins_with("pick_stone"), "石头响石声（%s）" % audio.last_sfx)
	check(p1 > p0 + 0.02 and p2 > p1 + 0.02, "连着捡音高递升（%.3f %.3f %.3f）" % [p0, p1, p2])
	for i in 10: audio.pickup_pop("stone")
	check(audio._pick_streak == audio.PICKUP_MAX_STREAK, "递升有上限")
	audio._pick_ms -= audio.PICKUP_STREAK_MS + 10
	var again: float = audio.pickup_pop("stone")
	check(again < 1.02, "断了从头（%.3f）" % again)
	audio.pickup_hint = "fish_04_1"
	audio.on_command("drops_pick", {"ok": true, "result": {}}, {"ids": ["d1"]})
	check(audio.last_sfx.begins_with("pick_fish") and audio.pickup_hint == "", "掉落物吸到身上按 farm 给的物品响（%s）" % audio.last_sfx)
	audio.on_command("forage_gather", {"ok": true, "result": {"items": [{"id": "forage_01_1", "quantity": 1}]}}, {})
	check(audio.last_sfx.begins_with("pick_light"), "采集野菜响轻的（%s）" % audio.last_sfx)


func _heard(audio, base: String) -> bool:
	for p in audio._sfx:
		if p.playing and p.stream != null and str(p.stream.resource_path).get_file().get_basename().trim_suffix("_1").trim_suffix("_2") == base: return true
	return false


## 招牌动作的专用声音（2026-11-15，钓鱼玩法深化方案 9.9）：5 种预兆、破绽“叮”各 3 个变体，水草沙沙两个循环；
## fishing_feel.gd 预兆那一刻放这一招的音、破绽放“叮”（不再借 rare_ding），缠住时水草沙沙越缠越响、解开停、钓完全停；都在音效总线上，关声音时不响。
func _signature_sounds(audio) -> void:
	for base in ["fish_leap", "fish_burrow", "fish_run", "fish_spin", "fish_feint", "fish_chance"]:
		audio._variant(base)
		check(audio._variants.get(base, []).size() == 3, base + " 有 3 个变体")
	for id in FishingFeel.WEED_LOOPS:
		check(audio.has_sound("sfx", id) and bool(audio.manifest.sfx[id].get("loop", false)), "水草沙沙 %s 是循环" % id)
	var feel = FishingFeel.new(audio)
	var sig := {"kind": "", "omen": false, "action": "", "opening": false, "snag": 0, "snag_wear": 0.0, "event": {}}
	var snap := {"state": "FIGHT", "depth": 0.5, "x": 0.0, "tension": 0.3, "phase": "warning", "signature": sig}
	for kind in FishingFeel.SIG_OMEN_SOUND:
		for p in audio._sfx: p.stop()
		sig.kind = kind
		sig.omen = false
		feel.fight(0.02, snap.duplicate(true), false, false)
		sig.omen = true
		feel.fight(0.02, snap.duplicate(true), false, false)
		check(_heard(audio, str(FishingFeel.SIG_OMEN_SOUND[kind])), "预兆 %s 放专用的 %s" % [kind, FishingFeel.SIG_OMEN_SOUND[kind]])
	for p in audio._sfx: p.stop()
	sig.omen = false
	sig.opening = true
	feel.fight(0.02, snap.duplicate(true), false, false)
	check(_heard(audio, "fish_chance") and not _heard(audio, "rare_ding"), "破绽放专用的“叮”")
	sig.opening = false
	sig.snag = 1
	sig.snag_wear = 0.0
	feel.fight(0.02, snap.duplicate(true), true, false)
	var first: float = feel.weed_level
	await process_frame
	await process_frame
	var weed := str(feel._weed_id)
	check(weed in FishingFeel.WEED_LOOPS and audio.holding(weed), "缠住时水草沙沙响")
	check(audio._holds.has(weed) and str(audio._holds[weed].player.bus) == "SFX", "水草沙沙在音效总线上（设置里的音效音量管得住）")
	sig.snag_wear = 0.9
	feel.fight(0.02, snap.duplicate(true), true, false)
	check(feel.weed_level > first + 0.4 and float(audio._holds[weed].pitch_to) > 1.0, "缠得越久越响越高")
	sig.snag = 0
	for i in 8:
		feel.fight(0.02, snap.duplicate(true), true, false)
		await create_timer(0.05).timeout
	check(feel.weed_level == 0.0 and not audio.holding(weed), "解开后水草沙沙停")
	sig.snag = 1
	feel.fight(0.02, snap.duplicate(true), true, false)
	feel.stop()
	check(audio._holds.is_empty(), "钓完水草沙沙也停")
	audio.enabled = false
	feel.fight(0.02, snap.duplicate(true), true, false)
	check(audio._holds.is_empty(), "关了声音不续水草沙沙")
	audio.enabled = true
	feel.stop()
	# 缠水草磨线、断线（2026-11-15，方案第十一节）：磨线“吱”3 个变体，缠住时隔一会儿响一声；断线那一下“啪”
	audio._variant("fish_fray")
	check(audio._variants.get("fish_fray", []).size() == 3 and audio.has_sound("sfx", "fish_line_snap"), "磨线吱吱 3 个变体、断线啪都有")
	var f2 = FishingFeel.new(audio)
	for p in audio._sfx: p.stop()
	sig.snag = 1
	sig.snag_wear = 0.8
	for i in 30: f2.fight(0.02, snap.duplicate(true), true, false)
	check(f2.fray_count > 0 and (_heard(audio, "fish_fray") or _heard(audio, "fish_fray_1") or _heard(audio, "fish_fray_2")), "缠住磨线时“吱”")
	for p in audio._sfx: p.stop()
	var broke := snap.duplicate(true)
	broke.state = "TERMINAL"
	broke.result = {"reason": "line_broken"}
	f2.fight(0.02, broke, false, false)
	check(_heard(audio, "fish_line_snap"), "断线那一下“啪”")
	f2.stop()


func run() -> void:
	var audio = root.get_node_or_null("Audio")
	if audio == null:
		audio = AudioManager.new()
		audio.name = "Audio"
		root.add_child(audio)
	await process_frame
	check(not audio.enabled, "无界面运行时默认不出声")
	audio.enabled = true
	check(not audio.manifest.is_empty(), "清单读到了")
	for kind in ["music", "jingle", "ambient", "sfx"]:
		check(not audio.manifest.get(kind, {}).is_empty(), "清单里有 " + kind)
		for id in audio.manifest.get(kind, {}):
			var s = audio.stream_of(kind, id)
			check(s is AudioStreamWAV and s.get_length() > 0.005, "%s %s 能读" % [kind, id])
			if s is AudioStreamWAV and (kind == "ambient" or bool(audio.manifest[kind][id].get("loop", false))):
				check(s.loop_mode == AudioStreamWAV.LOOP_FORWARD and s.loop_end > 0, "%s %s 循环" % [kind, id])
	for action in audio.COMMAND_SFX:
		check(audio._variant(audio.COMMAND_SFX[action]) != "", "命令 %s 的音效 %s 在清单里" % [action, audio.COMMAND_SFX[action]])
	for surface in ["grass", "dirt", "wood", "stone", "sand", "snow"]:
		check(audio._variant("step_" + surface) != "", "脚步（合成的老声音，外部素材缺时退回用） " + surface)
	for surface in ["grass", "concrete", "wood", "carpet", "sand", "stone", "snow", "gravel", "leaves", "mud"]:
		for foot in ["l", "r"]:
			check(audio._variant("stp_%s_%s" % [surface, foot]) != "", "外部素材脚步 %s 的%s脚" % [surface, "左" if foot == "l" else "右"])
	check(audio.has_sound("sfx", "step_water"), "水里的脚步")
	for id in ["battle_hit", "battle_crit", "battle_dodge", "battle_block", "battle_flip", "reel", "puddle_splash", "door_open", "door_close", "mail_arrive", "net_swing", "tool_swing", "ui_hover"]:
		check(audio._variant(id) != "", "音效 " + id)  # 换成真实录音的音效只有 id_0、id_1… 没有原编号
	for id in ["day_end", "morning", "achievement", "catch_ok", "catch_fail"]:
		check(audio.has_sound("jingle", id), "短乐句 " + id)
	for id in ["title", "heart", "sad", "tense", "bt_hall", "fishing", "festival", "mine", "mine_deep", "trial", "mystery", "village", "home", "shop"]:
		check(audio.has_sound("music", id) and bool(audio.manifest.music[id].loop), "循环曲 " + id)
	# 歌单（2026-11-09）：野外的曲子不循环，放完留空再放下一首
	for pl in audio.PLAYLISTS:
		check(audio.has_music(pl), "歌单 %s 的曲子都在" % pl)
		for t in audio.PLAYLISTS[pl].tracks:
			# 四季白天 A 曲（spring_a、summer_a、autumn_a、winter_a）是 ACE-Step 剪的无缝循环段，按圈数放；其余不循环
			var looped: bool = t in ["spring_a", "summer_a", "autumn_a", "winter_a"]
			check(bool(audio.manifest.music.get(t, {}).get("loop", true)) == looped, "歌单里的 %s %s" % [t, "循环（按圈数收）" if looped else "不循环"])
	var areas := ["farm", "shop_street", "shionone_beach", "mirror_lake", "cloud_onsen", "underground_stream", "misake", "home", "room_grocery", "cicada_forest"]
	for area in areas:
		for season in ["spring", "summer", "autumn", "winter"]:
			for minute in [420, 1080, 1320]:
				for weather in ["sun", "rain", "storm", "snow", "wind", "hail"]:
					var pick = audio.pick_world({"area": area, "interior": area == "home" or area.begins_with("room_"), "season": season, "minute": minute, "weather": weather})
					check(audio.has_music(pick.music), "曲子 %s %s %d %s → %s" % [area, season, minute, weather, pick.music])
					for amb in pick.ambient:
						check(audio.has_sound("ambient", amb), "环境声 %s（%s %s %d %s）" % [amb, area, season, minute, weather])
	check(audio.pick_world({"area": "shop_street", "festival": true}).music == "festival", "节日在会场放节日曲")
	# 每场节日一首专属曲子（2026-11-09），室内会场也放，清单里没有的节日放通用曲
	for fid in ["festival.spring_circus", "festival.spring_stamp_rally", "festival.summer_insect_tournament", "festival.spring_water_fireworks", "festival.sea_boat_banquet",
			"festival.autumn_harvest", "festival.autumn_fishing", "festival.autumn_night_parade", "festival.winter_craft_exhibition", "festival.year_end_prayer", "festival.joint_festival"]:
		var tune := str(audio.FESTIVAL_TUNES.get(fid, ""))
		check(tune != "" and tune.length() <= 16 and audio.has_sound("music", tune) and audio.pick_world({"area": "misake", "festival": true, "festival_id": fid}).music == tune, "节日专属曲子 %s → %s（名字短，免得测试目录路径超长）" % [fid, tune])
	check(audio.pick_world({"area": "room_hall", "interior": true, "festival": true, "festival_id": "festival.winter_craft_exhibition"}).music == "fes_craft", "工艺展在集会所大厅里也放节日曲")
	check(audio.pick_world({"area": "shop_street", "festival": true, "festival_id": "festival.unknown"}).music == "festival", "没有专属曲子的节日放通用节日曲")
	for id in ["stamp", "lantern_found", "temple_bell"]:
		check(audio._variant(id) != "", "音效 " + id)  # 换成真实录音的音效只有 id_0、id_1… 没有原编号
	check(audio.pick_world({"area": "farm", "minute": 1320, "season": "summer"}).ambient.has("amb_frogs"), "夏夜有蛙声")
	check(audio.pick_world({"area": "farm", "minute": 600, "season": "summer"}).ambient.has("amb_cicadas"), "夏天白天有蝉")
	check(audio.pick_world({"area": "farm", "minute": 1140, "season": "summer"}).ambient.has("amb_higurashi"), "夏天傍晚有蝉")
	check(audio.pick_world({"area": "shionone_beach", "minute": 600}).ambient.has("amb_sea"), "海边有浪声")
	check(audio.pick_world({"area": "farm", "minute": 600, "weather": "rain"}).music == "rain", "下雨放雨天的曲子")
	check(audio.pick_world({"area": "home", "interior": true, "minute": 600, "weather": "rain"}).ambient.has("amb_rain"), "屋里也听得到雨")
	# 按季节、时段、天气、地点挑曲子（2026-11-09）
	for season in ["spring", "summer", "autumn", "winter"]:
		check(audio.pick_world({"area": "farm", "season": season, "minute": 600}).music == season, "%s 白天放这一季的歌单" % season)
		check(audio.pick_world({"area": "farm", "season": season, "minute": 1080}).music == season + "_eve", "%s 傍晚放这一季的傍晚曲" % season)
	check(audio.pick_world({"area": "farm", "season": "summer", "minute": 1320}).music == "night_warm", "夏夜放暖的夜曲")
	check(audio.pick_world({"area": "farm", "season": "autumn", "minute": 1320}).music == "night_cool", "秋夜放冷的夜曲")
	var sn = audio.pick_world({"area": "farm", "season": "winter", "minute": 600, "weather": "snow"})
	check(sn.music == "snow" and sn.ambient.has("amb_snow"), "下雪放雪天的曲子和雪声")
	var st = audio.pick_world({"area": "farm", "minute": 600, "weather": "storm"})
	check(st.music == "" and st.ambient.has("amb_storm"), "暴风雨只听风雨声")
	for pair in [["shop_street", "village"], ["shionone_beach", "beach"], ["cicada_forest", "forest"], ["mirror_lake", "lake"], ["misake", "shrine"], ["cloud_onsen", "onsen"], ["underground_stream", "mystery"]]:
		check(audio.pick_world({"area": pair[0], "season": "spring", "minute": 600}).music == pair[1], "%s 白天放 %s" % pair)
	check(audio.pick_world({"area": "misake", "minute": 1320}).music == "mystery", "御岳的夜里放神秘的曲子")
	check(not audio.pick_world({"area": "misake", "season": "summer", "minute": 1140}).ambient.has("amb_crickets"), "东回廊未修好时夏天傍晚御岳无虫鸣")
	check(audio.pick_world({"area": "misake", "season": "summer", "minute": 1140, "east_corridor": true}).ambient.has("amb_crickets"), "东回廊修好后夏天傍晚御岳有回廊虫鸣")
	check(not audio.pick_world({"area": "misake", "season": "summer", "minute": 1140, "east_corridor": true, "weather": "rain"}).ambient.has("amb_crickets"), "下雨时御岳不叠加回廊虫鸣")
	check(audio.pick_world({"area": "furinkoji", "minute": 600}).ambient.has("amb_furin"), "风铃巷有风铃声")
	for pair in [["home", "home"], ["room_kuno", "home"], ["room_grocery", "shop"], ["room_school", "shop"], ["room_shrine_office", "shrine"]]:
		check(audio.pick_world({"area": pair[0], "interior": true, "minute": 600}).music == pair[1], "%s 里放 %s" % pair)
	check(audio.sfx("hoe_dig"), "能放音效")
	check(audio.ui("ui_click"), "能放界面声")
	check(audio.jingle("achievement"), "能放短乐句")
	audio.update_world({"area": "farm", "season": "spring", "minute": 600, "weather": "sun"})
	check(audio.current_music == "spring", "春天白天的农场放春天的曲子")
	check(audio._track in ["spring_a", "spring_b"] and audio._music[audio._music_index].playing, "春天的歌单放着其中一首")
	check(audio.ambient_ids == ["amb_birds"], "春天白天有鸟叫")
	var first: String = audio._track
	audio.update_world({"area": "farm", "season": "spring", "minute": 1030, "weather": "sun"})
	check(audio.current_music == "spring_eve" and audio._track == first, "到了傍晚换歌单，正在放的这首放完再换，不硬切")
	audio._music[audio._music_index].stop()
	audio._process(0.1)
	check(audio._gap > 0.0, "一首放完先留一段空白")
	audio._process(100.0)
	check(audio._track == "spring_eve" and audio._music[audio._music_index].playing, "空白过了放傍晚曲")
	audio.update_world({"area": "farm", "season": "spring", "minute": 600, "weather": "sun"})
	audio.push_music("heart")
	check(audio.current_music == "heart", "剧情时换温馨曲")
	audio.update_world({"area": "farm", "season": "spring", "minute": 610, "weather": "sun"})
	check(audio.current_music == "heart", "剧情没完不被地图的曲子顶掉")
	audio.pop_music("heart")
	check(audio.current_music == "spring", "剧情完了换回来")
	audio.push_ambient(["amb_cave"])
	check(audio.ambient_ids == ["amb_cave"], "进矿洞换成滴水声")
	audio.pop_ambient()
	check(audio.ambient_ids == audio.world_ambient, "出矿洞换回来")
	audio.on_command("till", {"ok": true, "result": {}})
	check(audio.last_sfx.begins_with("till_"), "开垦有声（Kenney 的五个松土变体里的一个）")
	var tills := {}
	for k in 60:
		audio._recent.clear()
		audio.on_command("till", {"ok": true, "result": {}})
		tills[audio.last_sfx] = true
	check(tills.size() == 5, "开垦 60 次五个变体都轮到过（%d 个）" % tills.size())
	for k in 5: check(audio.has_sound("sfx", "till_%d" % k), "清单里有 till_%d" % k)
	audio.on_command("tree_chop", {"ok": true, "result": {"tree_chop": {}}})
	check(audio.last_sfx.begins_with("chop_"), "砍树用 Kenney 的木头重击")
	var chops := {}
	for k in 60:
		audio._recent.clear()
		audio.on_command("tree_chop", {"ok": true, "result": {"tree_chop": {}}})
		chops[audio.last_sfx] = true
	check(chops.size() == 5, "砍树五个变体都轮到过（%d 个）" % chops.size())
	audio.on_command("mine_hit", {"ok": true, "result": {"mine": {"broken": false}}})
	check(audio.last_sfx.begins_with("rock_hit_"), "敲石头、挖矿用 Kenney 的敲击")
	var rocks := {}
	for k in 60:
		audio._recent.clear()
		audio.on_command("mine_hit", {"ok": true, "result": {"mine": {"broken": false}}})
		rocks[audio.last_sfx] = true
	check(rocks.size() == 5, "敲石头五个变体都轮到过（%d 个）" % rocks.size())
	audio.on_command("clear_obstacle", {"ok": true, "result": {"clearing": {"kind": "pebble", "cleared": true}}})
	check(audio.last_sfx.begins_with("stone_break"), "敲碎石头")
	audio.on_command("clear_obstacle", {"ok": true, "result": {"clearing": {"kind": "weeds", "cleared": true}}})
	check(audio.last_sfx.begins_with("grass_cut"), "割杂草")
	audio.on_command("mine_hit", {"ok": true, "result": {"mine": {"broken": true, "kind": "copper", "ladder": true}}})
	check(audio.last_sfx.begins_with("mine_ladder"), "矿洞敲出梯子")
	audio.on_command("sleep", {"ok": true, "result": {}})
	check(audio.last_sfx == "day_end", "睡觉放晚安的乐句")
	audio.on_command("harvest", {"ok": true, "result": {"achievements": ["first_harvest"]}})
	check(audio.last_sfx == "achievement", "达成成就放乐句")
	audio.on_command("buy", {"ok": false, "error": "insufficient_money"})
	check(audio.last_sfx.begins_with("ui_error"), "做不了轻轻响一下")
	audio.on_command("till", {"ok": false, "error": "not_cultivable"})
	check(audio.last_sfx.begins_with("tool_swing"), "挥锄头没刨着：呼地挥一下")
	audio.on_command("gift", {"ok": true, "result": {"gain": 80}})
	check(audio.last_sfx.begins_with("item_pickup"), "很喜欢的礼物亮晶晶一声")
	audio.on_command("festival_point", {"ok": true, "result": {"festival_point": {"game": "stamps"}}})
	check(audio.last_sfx.begins_with("stamp"), "盖章赛盖章“啪”一声")
	audio.on_command("festival_point", {"ok": true, "result": {"festival_point": {"game": "lanterns"}}})
	check(audio.last_sfx.begins_with("lantern_found"), "百鬼夜行认出一盏灯“叮铃”一声")
	audio.music_stack.clear()
	audio.update_world({"area": "farm", "season": "winter", "minute": 600})
	audio.update_world({"area": "misake", "season": "winter", "minute": 1100, "festival": true, "festival_id": "festival.year_end_prayer"})
	check(audio.world_music == "fes_yearend" and audio.last_sfx.begins_with("temple_bell"), "走进岁末祈福祭会场换专属曲子，听见一声大钟")
	# 钓鱼（2026-11-09）：抛竿换钓鱼曲，钓完二十秒不再抛竿换回地图的曲子
	audio.music_stack.clear()
	audio.update_world({"area": "farm", "season": "summer", "minute": 600})
	audio.on_command("fish_start", {"ok": true, "result": {}})
	check(audio.current_music == "fishing" and audio.last_sfx.begins_with("rod_cast"), "抛竿换钓鱼曲")
	audio.on_command("fish_start", {"ok": true, "result": {}})
	check(audio.music_stack.count("fishing") == 1, "接着钓不重新压栈")
	audio.jingle("catch_ok")
	check(absf(audio._fish_hold - 20.0) < 0.01 and audio._duck <= 3.5, "钓到了：二十秒内不抛竿就换回去；短乐句压低音乐不超过 3.5 秒")
	audio._process(21.0)
	check(audio.current_music == "summer" and not audio.music_stack.has("fishing"), "停手一阵换回地图的曲子")
	audio.on_command("gift", {"ok": true, "result": {"gain": -20}})
	check(audio.last_sfx.begins_with("gift_hate"), "讨厌的礼物：对方闷闷地嗯两声")
	audio.on_command("capture", {"ok": true, "result": {"capture": {"caught": true}}})
	check(audio.last_sfx.begins_with("bug_catch"), "网到虫子")
	audio.on_command("capture", {"ok": true, "result": {"capture": {"caught": false}}})
	check(audio.last_sfx.begins_with("bug_escape"), "虫子跑了")
	audio.footstep("grass", false, 1.0)
	check(audio.last_sfx.begins_with("stp_grass_"), "草地脚步（外部素材）")
	var feet := []
	for k in 6:
		audio._recent.clear(); audio._step_time = 0.0
		audio.footstep("sand", false, 1.0)
		feet.append(audio.last_sfx.begins_with("stp_sand_l_"))
	check(feet == [feet[0], not feet[0], feet[0], not feet[0], feet[0], not feet[0]], "沙地脚步左右脚交替 " + str(feet))
	var gaps := []
	audio._step_time = 0.0; audio.footstep("grass", true, 1.0); gaps.append(audio._step_time)
	audio._step_time = 0.0; audio.footstep("grass", false, 1.0); gaps.append(audio._step_time)
	check(gaps[0] < gaps[1], "跑步比走路步子密 " + str(gaps))
	audio._step_time = 0.0; audio.footstep("dirt", false, 1.0)
	check(audio.last_sfx.begins_with("stp_mud_"), "老名字 dirt 当泥地")
	audio._step_time = 0.0; audio.footstep("water", false, 1.0)
	check(audio.last_sfx == "step_water", "水里的脚步")
	var A = audio.get_script()
	var cells := [
		[{"脚步声": "草"}, "", false, false, "spring", "grass", "草地"],
		[{"脚步声": "草"}, "", false, false, "winter", "snow", "冬天草地是雪"],
		[{"脚步声": "草", "区域": "海边"}, "", false, false, "winter", "sand", "海边是沙（冬天也是）"],
		[{"脚步声": "草", "区域": "林地"}, "", false, false, "autumn", "leaves", "秋天林地是落叶"],
		[{"脚步声": "草", "区域": "林地"}, "", false, false, "spring", "grass", "春天林地还是草"],
		[{"脚步声": "土"}, "", false, false, "summer", "mud", "泥路"],
		[{"脚步声": "土", "地砖": "碎石路"}, "", false, false, "summer", "gravel", "碎石路"],
		[{"脚步声": "土", "已耕": true}, "", false, false, "summer", "mud", "耕地"],
		[{"脚步声": "石"}, "", false, false, "summer", "concrete", "镇上铺砖"],
		[{"脚步声": "石"}, "", false, true, "summer", "stone", "洞里石头地"],
		[{"脚步声": "草"}, "", false, true, "summer", "gravel", "洞里的泥地草地"],
		[{"脚步声": "木"}, "", false, false, "winter", "wood", "木桥冬天也是木"],
		[{"脚步声": "水"}, "", false, false, "summer", "water", "浅水"],
		[{"脚步声": "草"}, "floor_darkwood", true, false, "spring", "wood", "室内木地板"],
		[{"脚步声": "草"}, "", true, false, "spring", "wood", "室内没写地板种类也是木"],
		[{"脚步声": "草"}, "floor_tatami", true, false, "spring", "carpet", "竹席是地毯声"],
		[{"脚步声": "草"}, "floor_tatami_mat", true, false, "spring", "carpet", "榻榻米是地毯声"],
		[{"脚步声": "草"}, "floor_slate", true, false, "spring", "concrete", "石板地"],
		[{"脚步声": "草"}, "floor_doma", true, false, "spring", "concrete", "土间"]]
	for c in cells: check(A.step_surface(c[0], c[1], c[2], c[3], c[4]) == c[5], "脚下 %s → %s" % [c[6], c[5]])
	# 歌单里循环的曲子：放满圈数最后淡出；换歌单时放完这一圈再换
	audio._playlist = "spring"
	audio._play_track("spring_a", 0.0)
	var now_ms := Time.get_ticks_msec()
	var track_len := float(audio.manifest.music.spring_a.seconds)
	check(audio._loop_stop_ms - now_ms > int(track_len * (audio.PLAYLIST_LOOPS - 0.5) * 1000.0) and audio._loop_stop_ms - now_ms <= int(track_len * audio.PLAYLIST_LOOPS * 1000.0) + 200, "循环曲按 %d 圈收" % audio.PLAYLIST_LOOPS)
	audio._finish_loop_soon()
	check(audio._loop_stop_ms - Time.get_ticks_msec() <= int(track_len * 1000.0) + 200, "换歌单时放完这一圈就收")
	audio._loop_stop_ms = Time.get_ticks_msec() + 1000
	audio._process(0.1)
	check(audio._loop_stop_ms == 0, "最后 3 秒开始淡出")
	# 脚步挂在动画帧上（2026-11-12）：帧表里脚着地的帧才响
	var hero = load("res://ui/clear_farm/prop.gd").new()
	hero.kind = "farmer"
	hero.set_hero_gender("male")
	check(hero.foot_frames("walk") == [0, 4] and hero.foot_frames("run") == [0, 4], "8 帧走路、跑步图脚着地在第 0、4 帧 " + str(hero.foot_frames("walk")))
	check(hero.foot_steps(-0.001, 0.1, false) == 1, "起步第一步（第 0 帧）马上响")
	# 走路一圈的长度读 prop.gd 的 WALK_STRIDE（2026-11-14 从 40 放到 60，走路换成放松的图）。
	var ws: float = hero.WALK_STRIDE
	check(hero.foot_steps(0.1, ws * 0.475, false) == 0, "走路前半圈（第 0 帧到第 4 帧之前）不响")
	check(hero.foot_steps(0.1, ws * 0.525, false) == 1, "走过第 4 帧响一声")
	check(hero.foot_steps(0.1, ws + 0.05, false) == 2, "走路一整圈响两声（左右脚各一）")
	check(hero.foot_steps(0.1, 42.1, true) == 2, "跑步一整圈（42 单位）响两声")
	check(hero.foot_steps(5.0, 5.0, false) == 0, "没挪动不响")
	hero._table_override = {"foot": {"walk": {"8": [1, 5]}}}
	check(hero.foot_frames("walk") == [1, 5] and hero.foot_steps(0.1, ws / 8.0 + 0.1, false) == 1, "帧表（actions.json）的 foot 盖过默认，换图不用改声音")
	hero.free()
	audio._swing_ms = -100000
	audio.swing()
	check(audio.last_sfx.begins_with("tool_swing"), "挥工具响风声")
	audio.last_sfx = ""
	audio.on_command("till", {"ok": false})
	check(audio.last_sfx == "", "风声刚响过，打空不再补一声")
	audio._swing_ms = -100000
	audio.on_command("till", {"ok": false})
	check(audio.last_sfx.begins_with("tool_swing"), "没有挥过（没动画）时打空补一声风声")
	# 浇水：出水那一帧起放倒水开头和水流声，收壶时停
	audio.pour_hold = 0.4
	audio.on_command("water", {"ok": true, "result": {}})
	check(audio.last_sfx.begins_with("water_pour"), "浇水放倒水开头")
	check(audio._pour != null and audio._pour.playing and audio._pour.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "水流声（循环）垫着")
	check(audio._pour_tw != null and audio._pour_tw.is_valid() and audio.pour_hold == 0.5, "收壶时淡出停掉")
	# 动物叫：换成真实录音的只有变体，没有原编号，has_sfx 要认得（farm 的 _animal_voice 用它）
	for sp in ["cow", "sheep", "goat", "duck", "chicken", "goose", "quail", "rabbit", "silkie", "silkworm", "cat_meow", "dog_bark"]: check(audio.has_sfx(sp), "动物 %s 有叫声" % sp)
	# 斗虫曲是 ACE-Step 的无缝循环版（2026-11-12）：没有引子，开打马上进，激战版 0.6 秒交叉淡化接上，不接着放
	for t in ["bt_field", "bt_water", "bt_forest", "bt_cave", "bt_hall", "bt_fest", "bt_final", "bt_boss"]:
		for id in [t, t + "_hot"]:
			var row: Dictionary = audio.manifest.music.get(id, {})
			check(not row.is_empty() and bool(row.loop) and float(row.get("loop_start", 0.0)) == 0.0 and float(row.seconds) > 10.0, "斗虫曲 %s 是无缝循环版" % id)
	check(audio.is_battle_tune("bt_hall_hot") and audio.is_battle_tune("battle_prac") and not audio.is_battle_tune("fes_bugcup") and not audio.is_battle_tune("spring_a"), "斗虫对战曲的判断")
	# 红血警报（2026-11-19）：每个场地一条两小节循环，和曲子同拍，起停不动曲子本身
	for p in ["prac", "field", "water", "forest", "hall", "fest", "final", "cave", "boss", "lacquer", "stone", "master"]:
		var arow: Dictionary = audio.manifest.music.get("al_" + p, {})
		check(not arow.is_empty() and bool(arow.loop) and float(arow.seconds) > 2.0 and float(arow.seconds) < 3.5 and float(arow.bpm) > 40.0, "警报 al_%s 是两小节循环" % p)
		check(not audio.is_battle_tune("al_" + p), "警报 al_%s 不算斗虫曲" % p)
	check(audio.manifest.music.keys().filter(func(k): return k.begins_with("tn_")).is_empty(), "不再有血量危机配乐层")
	audio.music("bt_hall", 0.0)
	var base_player: AudioStreamPlayer = audio._music[audio._music_index]
	audio.set_battle_alarm("al_hall", true)
	check(audio._alarm_wait and audio._alarm_player == null, "红血先等曲子走到下一个两小节线")
	audio._alarm_bar = -1
	audio._alarm_step()
	check(audio._alarm_player != null and audio._alarm_player.playing and audio._alarm_player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "到拍线起警报并循环")
	check(audio._music[audio._music_index] == base_player and base_player.stream.get_class() != "AudioStreamSynchronized", "曲子原样播放")
	audio.set_battle_alarm("al_hall", false)
	check(audio._alarm_player == null, "回血脱险警报淡出收走")
	audio.set_battle_alarm("al_hall", true)
	audio.set_battle_alarm("al_hall", false)
	check(not audio._alarm_wait, "没等到拍线就脱险，不再响")
	audio.set_battle_alarm("al_hall", true)
	audio._alarm_bar = -1
	audio._alarm_step()
	audio.music("bt_water", 0.0)
	check(audio._alarm_player == null and not audio._alarm_want, "换曲、收虫撤掉警报")
	audio._playlist = ""
	audio._play_track("bt_hall", 1.6)
	audio._remember()
	audio.current_music = "bt_hall"
	audio._remember()
	check(audio._resume_point("bt_hall").is_empty(), "斗虫曲不接着放")
	# 开场改方向（2026-11-12）：村子曲能循环、标题收尾 7 秒、小巴进站刹车（旅程曲 op_journey 随旧胶片 2026-11-22 删了）
	check(bool(audio.manifest.music.op_village.loop) and bool(audio.manifest.music.op_village_night.loop), "村子曲和夜里收小版能循环")
	check(absf(float(audio.manifest.music.op_title_end.seconds) - 7.0) < 0.2 and not bool(audio.manifest.music.op_title_end.loop), "标题收尾 7 秒")
	check(audio._variant("bus_brake") != "", "小巴进站刹车")
	# 标题画面按季节配的虫鸣（2026-11-12）：冬天单发虫鸣、远处蛙声
	check(audio.has_sfx("winter_chirp") and audio.has_sound("ambient", "amb_frogs_far") and bool(audio.manifest.ambient.amb_frogs_far.loop), "冬天单发虫鸣和远处蛙声")
	# 吃东西（2026-11-13）：咬一口按食物类型、吞下、吃完提示
	for id in ["bite_crisp", "bite_soft", "bite_drink", "swallow", "eat_done"]: check(audio.has_sfx(id), "吃东西的声音 " + id)
	var dishes: Dictionary = audio.GameConfig.dish_foods()
	if not dishes.is_empty():
		var dish_id: String = str(dishes.keys()[0])
		check(audio.food_kind(dish_id) in ["dish", "drink"], "料理的类型 " + audio.food_kind(dish_id))
	audio._recent.clear(); audio.eat_bite("wild_berry")
	check(audio.last_sfx.begins_with("bite_"), "咬一口响 bite_")
	audio.eat_swallow()
	check(audio.last_sfx.begins_with("swallow"), "吞下")
	audio._recent.clear(); audio.eat_done(5.0)
	check(audio.last_sfx == "eat_done", "回体力一声提示")
	audio.eat_cues_external = true
	# 主角吃东西的动作播完才发 eat 命令，咬一口、吞下、吃完都由动作的时间点调，命令里一声都不再响
	audio._recent.clear(); audio.last_sfx = ""; audio.on_command("eat", {"ok": true, "result": {"item_id": "wild_berry", "stamina_gain": 4}}, {"item_id": "wild_berry"})
	check(audio.last_sfx == "", "动作自己放吃东西音效时，吃完才发的命令不再响咬一口")
	audio.eat_cues_external = false
	audio._recent.clear(); audio.on_command("eat", {"ok": true, "result": {"item_id": "wild_berry", "stamina_gain": 4}}, {"item_id": "wild_berry"})
	check(audio.last_sfx.begins_with("bite_"), "没有动作（直接吃）时命令成功先响咬一口")
	audio.eat_cues_external = false
	# 电视（2026-11-13）：开机、七档节目片头、天气预报
	check(audio.has_sfx("tv_on") and audio.has_sfx("tv_off"), "电视开机关机的声音")
	for show in audio.TV_SHOWS:
		check(audio.has_sound("jingle", "tv_" + show) and float(audio.manifest.jingle["tv_" + show].seconds) < 3.6, "电视节目 %s 的片头（不到 3.6 秒）" % show)
	check(audio.tv_show("cook") and audio.last_sfx == "tv_cook" and not audio.tv_show("nothing"), "tv_show 放片头、不认识的节目不放")
	check(audio.tv_weather() and audio.last_sfx == "tv_weather" and audio._duck == 0.0 and audio._duck_soft > 8.0, "天气预报垫乐，音乐让到放完")
	audio._recent.clear(); audio.tv_on()
	check(audio.last_sfx == "tv_on", "电视开机")
	audio.set_volume("Music", 0.4)
	check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) - linear_to_db(0.4)) < 0.01, "音乐音量")
	audio.set_volume("SFX", 0.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "音效调到 0 就静音")
	audio.set_volume("SFX", 0.9)
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "调回来不静音")
	var b := Button.new()
	root.add_child(b)
	await process_frame
	audio.last_sfx = ""
	b.pressed.emit()
	check(audio.last_sfx.begins_with("ui_click"), "按钮点下有声")
	b.queue_free()
	# 一首刚开始淡出、马上又换回来（开场动画放完紧接着演剧情）：淡出那台播放器不能把新放的曲子停掉。
	audio.music("title", 0.05)
	audio.music("", 0.05)
	audio.music("title", 0.05)
	await create_timer(0.25).timeout
	check(audio._music.any(func(p): return p.playing and p.stream == audio.stream_of("music", "title")), "淡出中又换回来，曲子还在放")
	await _fishing_feel_sounds(audio)
	audio.stop_all()
	audio.enabled = false
	# 换曲上百次后，声音服务器放开播放实例要等几帧；退得太快会报“资源还在用”（2026-11-09 偶发过一次）。
	for i in 30: await process_frame
	await create_timer(0.3).timeout
	print("AUDIO_MANAGER ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

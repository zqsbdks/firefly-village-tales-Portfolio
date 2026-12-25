extends Node
## 游戏声音（2026-11-08，用户要求游戏里要声音的地方全部做上；2026-11-09 音乐音效整套重做）：音乐、环境声、音效、短乐句都从这里播。
## 声音文件和清单由 tools/audio/synth/build.mjs 合成（assets/audio/ 的 .res，代码合成的原创声音）。只管表现，不读写存档、不改玩法。
## 用法：Audio.sfx("hoe_dig")、Audio.ui("ui_click")、Audio.jingle("achievement")、Audio.music("spring")、Audio.push_music("heart")；
## farm.gd 每隔一两秒把地图、季节、时段、天气交给 update_world()，这里按表挑背景音乐和环境声；走路时调 footstep()。
## 野外的曲子按歌单放（PLAYLISTS）：一首放完留一段空白只剩环境声，再放下一首；野外之间换歌单时正在放的这首放完再换，不硬切。
## 作为自动加载节点挂在 /root/Audio（project.godot 的 [autoload]）。

const MANIFEST := "res://assets/audio/audio_manifest.json"
const GameConfig = preload("res://runtime/game_config.gd")
const BUSES := ["Music", "Ambient", "SFX", "UI"]
const DEFAULT_VOLUME := {"Master": 1.0, "Music": 0.7, "Ambient": 0.8, "SFX": 0.9, "UI": 0.8}
const MUSIC_DB := -4.0
## 各类地图（2026-11-09 按新曲目重分）：海边、有水声的地方、村镇、森林山道、湖边、店和公共屋子、神社的屋子。
const BEACH := ["shionone_beach", "shiomi_harbor", "sea_slope"]
const WATER := ["mirror_lake", "reed_boardwalk", "aoba_gorge", "star_crater"]
const TOWN := ["shop_street", "sakurazaka", "furinkoji"]
const FOREST := ["cicada_forest", "cedar_forest", "bamboo_grove", "kyokyoku_trail", "star_crater"]
const LAKE := ["mirror_lake", "reed_boardwalk", "aoba_gorge"]
const SHOPS := ["room_grocery", "room_bug_shop", "room_restaurant", "room_smithy", "room_repair", "room_carpenter", "room_dyework", "room_post", "room_clinic", "room_office", "room_hall", "room_school"]
const SHRINE_ROOMS := ["room_shrine_office", "room_kuze"]
## 歌单：曲子不循环，放完等 gap 秒（随机）再放下一首；四季白天两首轮换，傍晚、夜里、天气、野外各地点各有一组。
const PLAYLISTS := {
	"spring": {"tracks": ["spring_a", "spring_b"], "gap": [10.0, 30.0]},
	"summer": {"tracks": ["summer_a", "summer_b"], "gap": [10.0, 30.0]},
	"autumn": {"tracks": ["autumn_a", "autumn_b"], "gap": [10.0, 30.0]},
	"winter": {"tracks": ["winter_a", "winter_b"], "gap": [12.0, 35.0]},
	"spring_eve": {"tracks": ["spring_eve"], "gap": [25.0, 60.0]},
	"summer_eve": {"tracks": ["summer_eve"], "gap": [25.0, 60.0]},
	"autumn_eve": {"tracks": ["autumn_eve"], "gap": [25.0, 60.0]},
	"winter_eve": {"tracks": ["winter_eve"], "gap": [25.0, 60.0]},
	"night_warm": {"tracks": ["night_warm"], "gap": [40.0, 90.0]},
	"night_cool": {"tracks": ["night_cool"], "gap": [40.0, 90.0]},
	"rain": {"tracks": ["rain_a", "rain_b"], "gap": [15.0, 40.0]},
	"snow": {"tracks": ["snow", "winter_b"], "gap": [20.0, 45.0]},
	"beach": {"tracks": ["beach"], "gap": [15.0, 40.0]},
	"forest": {"tracks": ["forest"], "gap": [15.0, 40.0]},
	"lake": {"tracks": ["lake"], "gap": [20.0, 45.0]},
	"shrine": {"tracks": ["shrine"], "gap": [25.0, 50.0]},
	"onsen": {"tracks": ["onsen"], "gap": [20.0, 45.0]},
}
## 会话命令 → 成功时的音效（clear_obstacle、mine_hit 另外按打的是什么挑）。
const COMMAND_SFX := {
	"till": "till", "sow": "seed_sow", "water": "water_pour", "harvest": "harvest_pop", "clear_withered": "grass_rustle",
	"restore_soil": "till", "refill": "water_refill", "buy": "ui_coin", "sell": "ui_coin", "ship": "ship_drop", "fertilize": "fertilize",
	"upgrade_tool": "hammer", "learn_recipe": "ui_page", "install_cookware": "hammer", "upgrade_house": "hammer", "expand_barn": "hammer",
	"repair_greenhouse": "hammer", "temple_repair": "shrine_bell", "tree_plant": "hoe_dig", "tree_harvest": "leaves_rustle", "tree_chop": "chop",
	"burnt_chop": "chop", "animal_buy": "animal_happy", "animal_feed": "grass_rustle", "animal_care": "animal_happy", "animal_collect": "item_pickup",
	"animal_grazing": "ui_confirm", "quest_accept": "ui_page", "quest_deliver": "ui_confirm", "quest_claim": "ui_coin", "craft": "craft_make",
	"cook": "cook_sizzle", "eat": "eat_crunch", "pet_adopt": "animal_happy", "pet_care": "animal_happy", "pet_rename": "ui_confirm",
	"insect_bag": "grass_rustle", "insect_bag_buy": "ui_coin", "stone_flip": "stone_lift", "bush_search": "grass_rustle", "puddle_scoop": "puddle_splash",
	"leaves_search": "leaves_rustle", "tree_shake": "leaves_rustle", "honey_collect": "item_pickup", "forage_gather": "item_pickup", "wind_pick": "item_pickup", "drops_pick": "item_pickup",
	"investigate_catch": "bug_catch", "lamp_catch": "bug_catch", "lamp_place": "item_place", "lamp_take": "item_pickup", "mine_descend": "mine_descend",
	"mine_enter": "cave_enter", "mine_leave": "cave_leave", "machine_load": "machine_start", "machine_collect": "machine_done", "machine_take": "item_pickup",
	"machine_place": "item_place", "chest_put": "chest_close", "chest_take": "chest_open", "chest_place": "item_place", "gift": "ui_confirm", "letter_read": "letter_open",
	"order_deliver": "ui_confirm", "naturalist_donate": "ui_confirm", "wish_complete": "ui_confirm", "decor_place": "item_place", "decor_take": "item_pickup",
	"boat_ride": "boat_horn", "festival_join": "ui_confirm", "chronicle_claim": "ui_coin", "naturalist_claim": "ui_confirm", "trainer_wager": "ui_coin",
	"breed_start": "grass_rustle", "insect_fuse": "craft_done", "choose_talent": "ui_confirm", "errand_search": "grass_rustle", "errand_complete": "ui_confirm",
	"talk": "dialog_next", "fish_start": "rod_cast", "festival_point": "ui_confirm", "festival_game": "ui_confirm", "main_story_finish": "ui_confirm",
	"lore_read": "ui_page", "story_finish": "ui_confirm", "evaluation_claim": "ui_coin",
	# 2026-11-11 声音检查补的：原来表里写错名字（machine_put、specimen_donate、breeding_put、fusion、talent_choose、errand_deliver、chapter_claim）或漏了的命令，先用现有的声音
	"breed_collect": "item_pickup", "insect_learn": "ui_page", "insect_trade": "ui_confirm", "insect_train": "ui_confirm", "amber_revive": "machine_start",
	"amber_sell": "ui_coin", "amber_specimen": "ui_confirm", "gu_seal": "chest_close", "gu_open": "chest_open", "npc_gift": "item_pickup", "rod_gift": "item_pickup", "seed_bag_open": "item_pickup",
	"wish_accept": "ui_page", "evaluation_request": "ui_page", "letter_claim": "item_pickup", "letter_rebuy": "ui_coin", "backpack_upgrade": "ui_coin",
	"decor_buy": "ui_coin", "decor_style": "ui_confirm", "pet_toy_buy": "ui_coin", "pet_gift": "item_pickup", "pet_dig": "hoe_dig", "sheep_unlock": "ui_confirm",
	"boat_repair": "hammer", "altar_offer": "shrine_bell", "gate_open": "door_open", "honey_apply": "fertilize", "capture_scare": "bug_escape",
	"trap_place": "hoe_dig", "trap_collect": "hoe_dig", "shallow_search": "puddle_splash", "log_roll": "stone_lift", "hollow_peek": "leaves_rustle",
	"dating_start": "item_pickup", "propose": "item_pickup",
}
var manifest := {}
var streams := {}
var volumes := DEFAULT_VOLUME.duplicate()
var current_music := ""
var music_stack: Array = []
var world_music := ""
var ambient_ids: Array = []
var enabled := true
var last_sfx := ""
var _music: Array[AudioStreamPlayer] = []
var _music_index := 0
var _amb := {}
var _sfx: Array[AudioStreamPlayer] = []
var _ui: Array[AudioStreamPlayer] = []
## 短乐句两台轮流放：上一段没放完又来一段（睡觉的晚安接早上的乐句）时旧的 0.3 秒淡出，不硬掐（2026-11-11）
var _jingles: Array[AudioStreamPlayer] = []
var _jingle_i := 0
var _jingle_tw: Array = [null, null]
var _step_time := 0.0
## 短乐句压低音乐：还要压几秒；压低做在音乐总线的增益效果上，平滑压下、放开，不和换曲的淡入淡出抢音量（2026-11-11）
var _duck := 0.0
var _duck_db := 0.0
var _duck_fx: AudioEffectAmplify
const DUCK_DB := -10.0
## 重要的音效（咬钩、稀有收获的“叮”）响的时候音乐也让一下：压 5 dB、0.7 秒（2026-11-11 主管定）
const SOFT_DUCK_DB := -5.0
const IMPORTANT_SFX := ["fish_bite", "rare_ding"]
var _duck_soft := 0.0
## 同一个音效 40 毫秒内只响一次（同一帧连发的叠在一起会突然响一倍、还会相位打架）
var _recent := {}
const SAME_SFX_MS := 40


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# 无界面运行（自动测试）默认不出声：退出时还在放的声音来不及放开会报“资源还在用”；测试声音本身时手动打开。
	enabled = DisplayServer.get_name() != "headless"
	for name in BUSES:
		if AudioServer.get_bus_index(name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, name)
			AudioServer.set_bus_send(index, "Master")
	# 背景音乐单走一条子总线 MusicBed（送进 Music）：短乐句压低只压它；短乐句直接走 Music，跟着“音乐”音量（主管 2026-11-11 定）
	if AudioServer.get_bus_index(MUSIC_BED) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, MUSIC_BED)
	AudioServer.set_bus_send(AudioServer.get_bus_index(MUSIC_BED), "Music")
	_load_manifest()
	for i in 2: _music.append(_player(MUSIC_BED))
	for i in 10: _sfx.append(_player("SFX"))
	for i in 4: _ui.append(_player("UI"))
	for i in 2: _jingles.append(_player("Music"))
	_bus_effects()
	for bus in volumes: set_volume(bus, volumes[bus])
	get_tree().node_added.connect(_on_node_added)


## 总输出加限幅（很多声音同时响时不爆音）；背景音乐子总线加一个增益效果给短乐句压低音乐用（2026-11-11 声音检查）。
const MUSIC_BED := "MusicBed"
func _bus_effects() -> void:
	var master := AudioServer.get_bus_index("Master")
	var has_limiter := false
	for i in AudioServer.get_bus_effect_count(master):
		if AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter: has_limiter = true
	if not has_limiter:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -0.5
		AudioServer.add_bus_effect(master, limiter)
	var music_bus := AudioServer.get_bus_index(MUSIC_BED)
	for i in AudioServer.get_bus_effect_count(music_bus):
		if AudioServer.get_bus_effect(music_bus, i) is AudioEffectAmplify: _duck_fx = AudioServer.get_bus_effect(music_bus, i)
	if _duck_fx == null:
		_duck_fx = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(music_bus, _duck_fx)
	_duck_fx.volume_db = 0.0


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _load_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST): return
	var data = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if data is Dictionary: manifest = data


## 音效有没有（换成真实录音的音效只有 id_0、id_1… 变体，没有原编号，所以看变体）。
func has_sfx(id: String) -> bool:
	return not _variant(id).is_empty()


func has_sound(kind: String, id: String) -> bool:
	return manifest.get(kind, {}).has(id)


## 按种类和编号取声音（第一次用时才读文件）；循环的音乐、环境声在这里设成首尾相接循环。
func stream_of(kind: String, id: String) -> AudioStream:
	var key := kind + ":" + id
	if streams.has(key): return streams[key]
	var row = manifest.get(kind, {}).get(id)
	if row == null: return null
	var s = load(str(row.path))
	if s is AudioStreamWAV and bool(row.get("loop", false)):
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = int(float(row.get("loop_start", 0.0)) * s.mix_rate)  # 带引子的曲子（对战曲）：引子只放一次，从引子后面循环
		s.loop_end = int(s.get_length() * s.mix_rate)
	streams[key] = s
	return s


func _vol_of(kind: String, id: String) -> float:
	return float(manifest.get(kind, {}).get(id, {}).get("vol_db", 0.0))


## 有几个变体就挑一个：<编号> 本身和 <编号>_0、_1…都算（脚步 step_grass_0～2；2026-11-11 起开垦、浇水、收获、斧头、敲石头、割草、
## 拾取、点按钮、逐字出字、斗虫普通打击各有 4 个）。轮着挑：不连着挑同一个。
var _variants := {}  # 编号 → 可挑的文件编号
var _last_variant := {}
func _variant(id: String) -> String:
	if not _variants.has(id):
		var found := []
		if has_sound("sfx", id): found.append(id)
		for k in 6:
			if has_sound("sfx", "%s_%d" % [id, k]): found.append("%s_%d" % [id, k])
		_variants[id] = found
	var picks: Array = _variants[id]
	if picks.is_empty(): return ""
	if picks.size() == 1: return picks[0]
	var at := randi() % picks.size()
	if picks[at] == str(_last_variant.get(id, "")): at = (at + 1 + randi() % (picks.size() - 1)) % picks.size()
	_last_variant[id] = picks[at]
	return picks[at]


## 都在响的时候挤掉放得最久的那个（原来总是挤掉第一台，可能把刚响的雷声、钟声掐断）。
func _free_player(pool: Array[AudioStreamPlayer]) -> AudioStreamPlayer:
	var oldest := pool[0]
	var longest := -1.0
	for p in pool:
		if not p.playing: return p
		var at := p.get_playback_position()
		if at > longest:
			longest = at
			oldest = p
	return oldest


func sfx(id: String, extra_db: float = 0.0, jitter: float = 0.06) -> bool:
	return _play_on(_sfx, id, extra_db, jitter)


## 指定音高放一个音效（2026-11-11：钓鱼收线声随鱼线张力变高）。
func sfx_pitch(id: String, pitch: float, extra_db: float = 0.0) -> bool:
	var p := _start(_sfx, id, extra_db, 0.0)
	if p == null: return false
	p.pitch_scale = clampf(pitch, 0.5, 2.0)
	return true


## 持续声（2026-11-14 钓鱼手感，docs/gameplay/钓鱼手感方案.md 第五节）：一条循环音效一台专门的播放器（音效总线）。
## hold(编号, 音量 0～1, 音高) 每帧续一次，音量、音高约 0.08 秒平滑地跟过去，音量回到 0 就停（播放器留着下次用）；
## 超过 0.25 秒没人续（弹窗盖住、画面关了）自己淡出停掉。hush(编号) 立刻停掉并放开，不给编号就全停（钓完、换图、关声音）。
const HOLD_SMOOTH := 0.08
const HOLD_STALE_MS := 250
var _holds := {}  # 编号 → {player, level, target, pitch, pitch_to, fed}
func hold(id: String, level: float, pitch: float = 1.0) -> void:
	if not enabled or not has_sound("sfx", id):
		hush(id)
		return
	var h: Dictionary = _holds.get(id, {})
	if h.is_empty() or not is_instance_valid(h.player):
		if level <= 0.001: return
		var p := _player("SFX")
		p.stream = stream_of("sfx", id)
		h = {"player": p, "level": 0.0, "pitch": clampf(pitch, 0.5, 2.0)}
		_holds[id] = h
	h.target = clampf(level, 0.0, 1.0)
	h.pitch_to = clampf(pitch, 0.5, 2.0)
	h.fed = Time.get_ticks_msec()


func hush(id: String = "") -> void:
	for key in (_holds.keys() if id.is_empty() else [id]):
		var h = _holds.get(key)
		if h != null and is_instance_valid(h.player):
			h.player.stop()
			h.player.stream = null
			h.player.queue_free()
		_holds.erase(key)


## 这条持续声此刻在不在响（测试和录像检查用）。
func holding(id: String) -> bool:
	var h = _holds.get(id)
	return h != null and is_instance_valid(h.player) and h.player.playing


func _hold_step(delta: float) -> void:
	if _holds.is_empty(): return
	if not enabled:
		hush()
		return
	var now := Time.get_ticks_msec()
	var k := 1.0 - exp(-delta / HOLD_SMOOTH)
	for id in _holds.keys():
		var h: Dictionary = _holds[id]
		if not is_instance_valid(h.player):
			_holds.erase(id)
			continue
		var p: AudioStreamPlayer = h.player
		if now - int(h.fed) > HOLD_STALE_MS: h.target = 0.0
		h.level = lerpf(float(h.level), float(h.target), k)
		h.pitch = lerpf(float(h.pitch), float(h.pitch_to), k)
		if float(h.target) <= 0.001 and float(h.level) < 0.01:
			h.level = 0.0
			if p.playing: p.stop()
			continue
		p.pitch_scale = float(h.pitch)
		p.volume_db = _vol_of("sfx", id) + linear_to_db(maxf(float(h.level), 0.0001))
		if not p.playing: p.play()


func ui(id: String, extra_db: float = 0.0) -> bool:
	return _play_on(_ui, id, extra_db, 0.0)


func _play_on(pool: Array[AudioStreamPlayer], id: String, extra_db: float, jitter: float) -> bool:
	if not enabled: return false
	var now := Time.get_ticks_msec()
	if now - int(_recent.get(id, -100000)) < SAME_SFX_MS:
		var again := _variant(id)
		if again.is_empty(): return false
		last_sfx = again
		return true
	if _start(pool, id, extra_db, jitter) == null: return false
	_recent[id] = now
	return true


func _start(pool: Array[AudioStreamPlayer], id: String, extra_db: float, jitter: float) -> AudioStreamPlayer:
	if not enabled: return null
	var name := _variant(id)
	if name.is_empty(): return null
	if id in IMPORTANT_SFX: _duck_soft = 0.7
	var p := _free_player(pool)
	p.stream = stream_of("sfx", name)
	p.volume_db = _vol_of("sfx", name) + extra_db
	p.pitch_scale = 1.0 + randf_range(-jitter, jitter)
	p.play()
	last_sfx = name
	return p


## 短乐句（升级、成就、新的一天）：播的时候把音乐压低一点（最多压 3.5 秒，余音长的乐句不让音乐一直低着）。
func jingle(id: String) -> bool:
	if not enabled or not has_sound("jingle", id): return false
	var old := _jingles[_jingle_i]
	if old.playing:
		var fade_old := create_tween()
		fade_old.tween_property(old, "volume_db", old.volume_db - 40.0, 0.3)
		fade_old.tween_callback(old.stop)
		_jingle_tw[_jingle_i] = fade_old
	_jingle_i = 1 - _jingle_i
	var tw = _jingle_tw[_jingle_i]
	if tw != null and tw.is_valid(): tw.kill()
	var p := _jingles[_jingle_i]
	p.stream = stream_of("jingle", id)
	p.volume_db = _vol_of("jingle", id)
	p.play()
	_duck = minf(p.stream.get_length(), 3.5)
	last_sfx = id
	if id in ["catch_ok", "catch_fail"] and music_stack.has("fishing"): _fish_hold = 20.0  # 钓完这一竿，二十秒内不再抛竿就换回地图的曲子
	return true


## 钓鱼（2026-11-09）：一次接一次地钓时连着放钓鱼曲，停手一阵（上一竿钓完二十秒、或抛竿后一分半没动静）换回地图的曲子；节日会场里照放节日曲。
var _fish_hold := 0.0
func _fishing_music(hold: float) -> void:
	if _is_festival_tune(world_music) or not has_sound("music", "fishing"): return
	if not music_stack.has("fishing"): push_music("fishing")
	_fish_hold = hold


## 换背景音乐（同一首不重来），两台播放器交叉淡入淡出。
## 每台播放器记着自己的淡入淡出：换回一台还在淡出的播放器时先掐掉旧的，免得它淡完把新曲子停掉（2026-11-09 开场动画一结束就演剧情时碰到过）。
var _music_tw: Array = [null, null]
var _track := ""  # 正在放的曲子文件编号（歌单里的某一首或单曲）
var _playlist := ""  # 正在按歌单放的歌单编号；单曲循环或静音时为空
var _pl_next := {}  # 歌单 → 下一首的序号
var _gap := -1.0  # 歌单里一首放完后还要等几秒放下一首；小于 0 表示没在等
## 歌单里的曲子是循环的（2026-11-12 四季白天 A 曲换成 ACE-Step 剪出来的无缝循环段）：放满 PLAYLIST_LOOPS 圈，最后 3 秒淡出，再按歌单的空白等下一首；
## 换歌单（换季、傍晚、下雨…）时不硬切，放完这一圈再换。0 表示这一首不按圈数收。
const PLAYLIST_LOOPS := 3
var _loop_stop_ms := 0
func _finish_loop_soon() -> void:
	if _loop_stop_ms <= 0: return
	var p := _music[_music_index]
	var len := p.stream.get_length() if p.stream != null else 0.0
	if len <= 0.0: return
	_loop_stop_ms = mini(_loop_stop_ms, Time.get_ticks_msec() + int((len - fmod(p.get_playback_position(), len)) * 1000.0))
func _fade_music(i: int, to_db: float, fade: float, stop_after: bool) -> void:
	var old_tw = _music_tw[i]
	if old_tw != null and old_tw.is_valid(): old_tw.kill()
	var p := _music[i]
	var tween := create_tween()
	tween.tween_property(p, "volume_db", to_db, fade)
	if stop_after: tween.tween_callback(p.stop)
	_music_tw[i] = tween


## 编号可以是曲子，也可以是歌单（PLAYLISTS）；空字符串是静音（暴风雨）。
func has_music(id: String) -> bool:
	if id.is_empty() or has_sound("music", id): return true
	if not PLAYLISTS.has(id): return false
	for t in PLAYLISTS[id].tracks:
		if not has_sound("music", t): return false
	return true


func music(id: String, fade: float = 1.6) -> void:
	if id == current_music: return
	var soft := PLAYLISTS.has(id) and PLAYLISTS.has(current_music)
	if enabled and not soft: _remember()
	current_music = id
	if not enabled: return
	var back := _resume_point(id)
	if PLAYLISTS.has(id):
		_playlist = id
		# 野外之间换歌单（白天到傍晚、换季、走到别的野外图、下雨）不硬切：正在放的这首放完再换
		if soft and _music[_music_index].playing:
			_finish_loop_soon()
			return
		_gap = -1.0
		if back.is_empty(): _play_track(_next_track(id), fade)
		else: _play_track(str(back.track), fade, float(back.pos))
	else:
		_playlist = ""
		_gap = -1.0
		_play_track(id, fade, float(back.get("pos", 0.0)))


## 接着放（2026-11-11 主管定）：进屋、进店、斗虫、剧情把曲子换下去时记住放到哪了，十分钟内换回同一个曲子或歌单就从那里接着放，
## 不再每次出门都从头放一首新的。带冲击引子的对战曲不接（每次都从引子起）；快放完的（剩不到 4 秒）也不接。
const RESUME_MS := 600000
var _resume := {}  # 曲子或歌单编号 → {track, pos, at}
func _remember() -> void:
	var p := _music[_music_index]
	if current_music.is_empty() or _track.is_empty() or not p.playing: return
	_resume[current_music] = {"track": _track, "pos": p.get_playback_position(), "at": Time.get_ticks_msec()}


func _resume_point(id: String) -> Dictionary:
	var back: Dictionary = _resume.get(id, {})
	_resume.erase(id)
	if back.is_empty() or Time.get_ticks_msec() - int(back.at) > RESUME_MS or not has_sound("music", str(back.track)): return {}
	var row: Dictionary = manifest.music[str(back.track)]
	if is_battle_tune(str(back.track)) or float(row.get("loop_start", 0.0)) > 0.0 or float(back.pos) > float(row.get("seconds", 0.0)) - 4.0: return {}
	return back


## 斗虫对战曲（bt_ 开头和练习曲）：开打从头放、不接着放
static func is_battle_tune(track: String) -> bool:
	return track.begins_with("bt_") or track == "battle_prac"


func _next_track(pl: String) -> String:
	var tracks: Array = PLAYLISTS[pl].tracks.filter(func(t): return has_sound("music", t))
	if tracks.is_empty(): return ""
	var i := int(_pl_next.get(pl, randi() % tracks.size())) % tracks.size()
	if tracks[i] == _track and tracks.size() > 1: i = (i + 1) % tracks.size()  # 不连着放同一首
	_pl_next[pl] = (i + 1) % tracks.size()
	return tracks[i]


func _play_track(track: String, fade: float, from: float = 0.0) -> void:
	if track == _track and _music[_music_index].playing: return
	_stop_alarm()
	_track = track
	# 带冲击引子的曲子（对战曲，2026-11-11）：不淡入，第一拍直接砸下来；被换下去的那首很快收掉
	if float(manifest.get("music", {}).get(track, {}).get("loop_start", 0.0)) > 0.0: fade = 0.0
	# 斗虫曲（2026-11-12 换成 ACE-Step 的无缝循环版，开头就是高潮）：开打马上进、不拖长淡入；血量低换激战版时 0.6 秒交叉淡化接上，不突兀
	elif is_battle_tune(track): fade = minf(fade, 0.6 if track.ends_with("_hot") else 0.3)
	var old_i := _music_index
	_music_index = 1 - _music_index
	if _music[old_i].playing: _fade_music(old_i, -60.0, fade if fade > 0.0 else 0.35, true)
	var p := _music[_music_index]
	if track.is_empty() or not has_sound("music", track):
		_track = ""
		if p.playing: _fade_music(_music_index, -60.0, fade, true)
		return
	p.stream = stream_of("music", track)
	p.volume_db = -60.0 if fade > 0.0 else _vol_of("music", track) + MUSIC_DB
	p.play(maxf(from, 0.0))
	_fade_music(_music_index, _vol_of("music", track) + MUSIC_DB, maxf(fade, 0.01), false)
	_loop_stop_ms = 0
	var row = manifest.get("music", {}).get(track, {})
	if _playlist != "" and bool(row.get("loop", false)) and float(row.get("loop_start", 0.0)) <= 0.0:
		var len := float(row.get("seconds", 0.0))
		_loop_stop_ms = Time.get_ticks_msec() + int(maxf(len * PLAYLIST_LOOPS - maxf(from, 0.0), len * 0.5) * 1000.0)


## 红血警报（2026-11-19）：和斗虫曲同拍的循环警报，另用一个播放器叠在曲子上；曲子本身不变。
## 一圈是一小节，等当前曲子走到下一小节线再起，之后和曲子同相位循环；回血脱险、收虫、换曲淡出。
const ALARM_FADE := 0.7
var _alarm_player: AudioStreamPlayer
var _alarm_id := ""
var _alarm_want := false
var _alarm_wait := false
var _alarm_bar := 0
var _alarm_bar_sec := 1.0

func set_battle_alarm(id: String, on: bool) -> void:
	if on == _alarm_want and (not on or id == _alarm_id): return
	_alarm_want = on
	if not on:
		_alarm_wait = false
		_fade_alarm()
		return
	if not enabled or not has_sound("music", id) or not is_battle_tune(_track): return
	_alarm_id = id
	_alarm_bar_sec = 240.0 / float(manifest.music[id].get("bpm", 120.0))
	_alarm_bar = floori(_music[_music_index].get_playback_position() / _alarm_bar_sec)
	_alarm_wait = true

func _alarm_step() -> void:
	if not _alarm_wait: return
	var p := _music[_music_index]
	if get_tree().paused or not p.playing or floori(p.get_playback_position() / _alarm_bar_sec) == _alarm_bar: return
	_alarm_wait = false
	if _alarm_player == null: _alarm_player = _player("Music")
	_alarm_player.stream = stream_of("music", _alarm_id)
	_alarm_player.volume_db = _vol_of("music", _alarm_id)
	_alarm_player.play()

func _fade_alarm() -> void:
	if _alarm_player == null or not _alarm_player.playing: return
	var old := _alarm_player
	_alarm_player = null
	var tw := create_tween()
	tw.tween_property(old, "volume_db", -60.0, ALARM_FADE)
	tw.tween_callback(old.queue_free)

func _stop_alarm() -> void:
	_alarm_want = false
	_alarm_wait = false
	_fade_alarm()


## 剧情、斗虫、节日小游戏这类场面临时换曲子，结束时 pop 回地图的曲子。
func push_music(id: String) -> void:
	music_stack.append(id)
	music(id)


func pop_music(id: String = "") -> void:
	if id.is_empty():
		if not music_stack.is_empty(): music_stack.pop_back()
	else:
		var at := music_stack.rfind(id)
		if at >= 0: music_stack.remove_at(at)
	music(music_stack.back() if not music_stack.is_empty() else world_music)


## 环境声：给一组编号，没在组里的慢慢淡出，新的慢慢淡入。
func ambient(ids: Array, fade: float = 2.5) -> void:
	ambient_ids = ids.duplicate()
	if not enabled: return
	for id in _amb.keys():
		if not ids.has(id):
			var old: AudioStreamPlayer = _amb[id]
			_amb.erase(id)
			var tw := create_tween()
			tw.tween_property(old, "volume_db", -60.0, fade)
			tw.tween_callback(old.queue_free)
	for id in ids:
		if _amb.has(id) or not has_sound("ambient", id): continue
		var p := _player("Ambient")
		p.stream = stream_of("ambient", id)
		p.volume_db = -60.0
		p.play()
		_amb[id] = p
		create_tween().tween_property(p, "volume_db", _vol_of("ambient", id), fade)


## 岁末祈福祭、两社联合祭典：走进会场听见一声大钟（2026-11-09）
const BELL_FESTIVALS := ["festival.year_end_prayer", "festival.joint_festival"]


## 每场节日的专属曲子（2026-11-09）。文件名要短：测试工程目录很深，Godot 给音频生成的编辑器状态文件名带两段哈希，名字长了超过 Windows 路径上限。
const FESTIVAL_TUNES := {"festival.spring_circus": "fes_circus", "festival.spring_stamp_rally": "fes_stamp", "festival.summer_insect_tournament": "fes_bugcup",
	"festival.spring_water_fireworks": "fes_fireworks", "festival.sea_boat_banquet": "fes_boat", "festival.autumn_harvest": "fes_harvest",
	"festival.autumn_fishing": "fes_fishing", "festival.autumn_night_parade": "fes_parade", "festival.winter_craft_exhibition": "fes_craft",
	"festival.year_end_prayer": "fes_yearend", "festival.joint_festival": "fes_joint"}


## 这场节日放哪首：对照表里有、清单里也有就放专属曲子，否则放通用的 festival。
func festival_tune(festival_id: String) -> String:
	var tune := str(FESTIVAL_TUNES.get(festival_id, ""))
	return tune if tune != "" and has_sound("music", tune) else "festival"


## 按地图、季节、时段、天气挑背景音乐和环境声。info：area、interior、season、minute、weather、festival、festival_id。
## 返回的 music 是歌单或曲子编号（has_music 认得），空字符串表示只听环境声（暴风雨）。
func pick_world(info: Dictionary) -> Dictionary:
	var area := str(info.get("area", "farm"))
	var interior := bool(info.get("interior", false))
	var season := str(info.get("season", "spring"))
	if not season in ["spring", "summer", "autumn", "winter"]: season = "spring"
	var hour := int(info.get("minute", 600)) / 60
	var weather := str(info.get("weather", "sunny"))
	var night := hour >= 20 or hour < 5
	var evening := hour >= 17 and hour < 20
	var storm := weather in ["storm", "thunder", "hail"]
	var wet := storm or weather == "rain"
	var tune := season
	var amb: Array = []
	if bool(info.get("festival", false)):  # 界面只在这场节日有人的图上给 true；室内会场（工艺展的集会所大厅）也放
		tune = festival_tune(str(info.get("festival_id", "")))
		amb.append("amb_crowd")
	elif interior:
		tune = "shop" if area in SHOPS else ("shrine" if area in SHRINE_ROOMS else "home")
		amb.append("amb_room")
		if wet: amb.append("amb_rain")
	elif area == "underground_stream":
		tune = "mystery"
		amb.append("amb_cave")
	elif storm:
		tune = ""  # 暴风雨、冰雹只听风雨声
		amb.append("amb_hail" if weather == "hail" else "amb_storm")  # 冰雹不带雷（2026-11-11）
	elif wet:
		tune = "rain"
		amb.append("amb_rain")
	elif night:
		tune = "mystery" if area == "misake" else ("night_warm" if season in ["spring", "summer"] else "night_cool")
	elif weather == "snow":
		tune = "snow"
	elif evening:
		tune = season + "_eve"
	elif area in TOWN:
		tune = "village"
	elif area in BEACH:
		tune = "beach"
	elif area in LAKE:
		tune = "lake"
	elif area in FOREST:
		tune = "forest"
	elif area == "misake":
		tune = "shrine"
	elif area == "cloud_onsen":
		tune = "onsen"
	if not interior and not wet and area != "underground_stream":
		if weather == "snow":
			amb.append("amb_snow")
		elif night:
			amb.append({"spring": "amb_frogs", "summer": "amb_frogs", "autumn": "amb_crickets", "winter": "amb_night"}[season])
			if season == "summer": amb.append("amb_crickets")
		elif evening:
			amb.append({"spring": "amb_birds", "summer": "amb_higurashi", "autumn": "amb_crickets", "winter": "amb_wind"}[season])
		elif area in FOREST:
			amb.append({"spring": "amb_forest", "summer": "amb_cicadas", "autumn": "amb_forest", "winter": "amb_wind"}[season])
		else:
			amb.append({"spring": "amb_birds", "summer": "amb_cicadas", "autumn": "amb_birds2", "winter": "amb_wind"}[season])
		if not night and area in TOWN: amb.append("amb_furin" if area == "furinkoji" else "amb_town")
		if area == "misake" and bool(info.get("east_corridor", false)) and season in ["summer", "autumn"] and (evening or night) and weather != "snow" and not amb.has("amb_crickets"):
			amb.append("amb_crickets")  # 东回廊修好后夏秋傍晚/夜里在御岳播放回廊虫鸣
		if weather == "wind" and not amb.has("amb_wind"): amb.append("amb_wind")
		if weather == "fog": amb.append("amb_fog")  # 雾天：闷风、水滴、远处闷住的鸟（2026-11-11）
	if not interior:
		if area in BEACH: amb.append("amb_sea")
		elif area in WATER: amb.append("amb_river")
		elif area == "cloud_onsen": amb.append("amb_onsen")
	return {"music": tune, "ambient": amb}


func _is_festival_tune(tune: String) -> bool:
	return tune == "festival" or tune in FESTIVAL_TUNES.values()


func update_world(info: Dictionary) -> void:
	var pick := pick_world(info)
	if _is_festival_tune(str(pick.music)) and not _is_festival_tune(world_music) and music_stack.is_empty():
		jingle("festival_start")  # 走进节日会场
		if str(info.get("festival_id", "")) in BELL_FESTIVALS: sfx("temple_bell", -4.0)
	world_music = pick.music
	world_ambient = pick.ambient
	_bell_check(info)
	if music_stack.is_empty(): music(world_music)
	if ambient_stack.is_empty() and pick.ambient != ambient_ids: ambient(pick.ambient)


## 钟楼的钟（2026-11-11 主管定）：惊蛰宫的钟楼修好后（farm.gd 交来 bell 为真），每天 6 点、18 点敲三下；
## 在御岳听得清，在风铃巷、九曲山道像远处传来（轻、闷的那一版），别处和屋里听不到。
const BELL_MINUTES := [360, 1080]
const BELL_NEAR := ["misake"]
const BELL_FAR := ["furinkoji", "kyokyoku_trail"]
var _bell_minute := -1
func _bell_check(info: Dictionary) -> void:
	var minute := int(info.get("minute", 0))
	var before := _bell_minute
	_bell_minute = minute
	if before < 0 or not bool(info.get("bell", false)) or bool(info.get("interior", false)): return
	if minute < before: before = -1  # 过了一天
	var area := str(info.get("area", ""))
	var id := "temple_bell" if area in BELL_NEAR else ("temple_bell_far" if area in BELL_FAR else "")
	if id == "": return
	for at in BELL_MINUTES:
		if before < at and minute >= at and minute < at + 30:
			for k in 3: get_tree().create_timer(0.05 + k * 4.2).timeout.connect(func(): sfx(id, -3.0 if id == "temple_bell" else 0.0, 0.0))


## 矿洞这类全屏场面临时换环境声，结束时 pop 回地图的环境声。
var ambient_stack: Array = []
var world_ambient: Array = []
func push_ambient(ids: Array) -> void:
	ambient_stack.append(ids)
	ambient(ids)


func pop_ambient() -> void:
	if not ambient_stack.is_empty(): ambient_stack.pop_back()
	ambient(ambient_stack.back() if not ambient_stack.is_empty() else world_ambient)


## 走路的脚步声（2026-11-12 换成外部素材，按脚下地块挑，见 docs/systems/音效来源登记表.md）：
## surface 是 grass、concrete、wood、carpet、sand、stone、snow、gravel、leaves、mud、water（老名字 dirt 当 mud）；每帧走着时调用。
## 左右脚交替（编号 stp_<地面>_l_<序号>、stp_<地面>_r_<序号>，每组里轮着挑），每一步再随机一点音高；跑步（running）比走路密。
## 没有这种地面的外部素材时退回合成的 step_<地面>。
var _foot_left := false
## 按固定时间间隔的老接口（测试、没有动画帧的地方用）；游戏里走路改成挂在动画帧上，见 foot_step。
func footstep(surface: String, running: bool, delta: float) -> void:
	_step_time -= delta
	if _step_time > 0.0: return
	_step_time = 0.24 if running else 0.34
	foot_step(surface, running)


## 脚落地的这一下（farm.gd 在帧表里脚着地的那一帧调，2026-11-12 用户定：声音要在脚踩下去那一帧响）。
func foot_step(surface: String, running: bool) -> void:
	if surface == "water":
		sfx("step_water", 0.0, 0.08)
		return
	if surface == "dirt": surface = "mud"
	_foot_left = not _foot_left
	var id := "stp_%s_%s" % [surface, "l" if _foot_left else "r"]
	if _variant(id).is_empty(): id = "step_" + surface
	sfx(id, 1.5 if running else 0.0, 0.08)


## 浇水（2026-11-12 用户要换，真实录音）：从出水那一帧起放倒水开头 water_pour，水流声 water_stream（水落在泥土和叶子上）垫着，
## 收壶时淡出停掉。pour_hold 是 farm.gd 在出水帧（_on_hero_hit）写的“出水到收壶还有几秒”（帧表算的），没写就按半秒。
var pour_hold := 0.5
var _pour: AudioStreamPlayer
var _pour_tw: Tween
func pour_start(seconds: float = -1.0) -> void:
	if not enabled: return
	var hold := maxf(0.15, pour_hold if seconds < 0.0 else seconds)
	sfx("water_pour")
	if not has_sound("sfx", "water_stream"): return
	if _pour == null or not is_instance_valid(_pour):
		_pour = _player("SFX")
	if _pour_tw != null and _pour_tw.is_valid(): _pour_tw.kill()
	_pour.stream = stream_of("sfx", "water_stream")
	_pour.volume_db = -40.0 + _vol_of("sfx", "water_stream")
	_pour.play()
	var up := _vol_of("sfx", "water_stream") - 6.0
	_pour_tw = create_tween()
	_pour_tw.tween_property(_pour, "volume_db", up, 0.06)
	_pour_tw.tween_interval(maxf(0.0, hold - 0.06 - 0.12))
	_pour_tw.tween_property(_pour, "volume_db", -40.0, 0.12)
	_pour_tw.tween_callback(_pour.stop)
	pour_hold = 0.5


## 挥斧、镐、锄的风声；打空时（on_command 里）0.7 秒内响过就不再补一声。
var _swing_ms := -100000
func swing() -> void:
	_swing_ms = Time.get_ticks_msec()
	sfx("tool_swing", -5.0)


## 脚下这一格是什么地面（2026-11-12）。info 是图块版地图 cell_info 的结果（脚步声、地砖、区域、已耕），
## floor_style 是这格所在地板区的地板种类（室内用，没有就空），cave 是不是洞里，season 是季节。
## 规则（暂定，用户听了再调）：水→水；室内只看地板种类（室内的地面数据全是“石板”，不能看脚步声）：竹席、榻榻米是地毯，石板、瓷砖、水泥、砖、土间等是石板路声，其余木地板；
## 室外→木→木板；石→洞里石头声、镇上石板路声；土→碎石路碎石、海边沙、冬天雪、其余泥；草→海边沙、冬天雪、秋天林地落叶、其余草。
static var CARPET_FLOORS: Array = preload("res://runtime/rule_tables.gd").presentation().carpet_floors
static var HARD_FLOORS: Array = preload("res://runtime/rule_tables.gd").presentation().hard_floors
static func step_surface(info: Dictionary, floor_style: String, interior: bool, cave: bool, season: String) -> String:
	var step := str(info.get("脚步声", ""))
	if step == "水": return "water"
	if interior:
		if floor_style in CARPET_FLOORS: return "carpet"
		if floor_style in HARD_FLOORS: return "concrete"
		return "wood"
	if step == "木": return "wood"
	if step == "石": return "stone" if cave else "concrete"
	var coast := str(info.get("区域", "")) == "海边"
	if coast: return "sand"
	if cave: return "gravel"
	if season == "winter": return "snow"
	if step == "土": return "gravel" if str(info.get("地砖", "")) == "碎石路" else "mud"
	if str(info.get("区域", "")) == "林地" and season == "autumn": return "leaves"
	return "grass"


## 会话命令做完后的音效（farm._command 调）：成功按动作挑，失败轻轻响一下。
func on_command(action: String, result: Dictionary, args: Dictionary = {}) -> void:
	# 九曲旧矿的进出、敲矿、下层和试炼之窟一样响（2026-11-11 声音检查：old_mine_* 原来一点声音都没有）
	if action.begins_with("old_mine_"): action = action.trim_prefix("old_")
	if not result.get("ok", false):
		# 挥工具没打着东西：呼地挥一下，不响“做不了”（2026-11-09）
		if action in ["till", "clear_obstacle", "mine_hit", "tree_chop", "burnt_chop", "wild_chop"]:
			if Time.get_ticks_msec() - _swing_ms > 700: sfx("tool_swing", -4.0)
		elif action == "capture": sfx("net_swing", -4.0)
		elif action != "sleep": ui("ui_error", -6.0)
		return
	if action == "fish_start": _fishing_music(90.0)
	var r = result.get("result", {})
	if not r is Dictionary: r = {}
	if action == "sleep":
		jingle("day_end")
	elif action == "capture":
		sfx("net_swing")
		var cap = r.get("capture", {})
		if cap is Dictionary and bool(cap.get("caught", false)): sfx("bug_catch", -2.0)
		else: sfx("bug_escape", -4.0)
	elif action == "clear_obstacle":
		var c = r.get("clearing", {})
		var kind := str(c.get("kind", "")) if c is Dictionary else ""
		var done := bool(c.get("cleared", false)) if c is Dictionary else false
		# 种类名照总表 config/world_objects.json（2026-11-14）：开局的树砍倒留树桩（stump 为真），树桩砍掉才清空
		var felled := bool(c.get("stump", false)) if c is Dictionary else false
		# 2026-11-15 打击感：这里只放工具接触声，材料层（木头闷响、石头清脆、草的唰）、最后一下的断开碎开、树落地的闷响由 ui/clear_farm/hit_feel.gd 叠；
		# 树倒原来放整段的 tree_fall（砍、倒、落地连在一起，和画面落地对不上），改成接触声 chop，落地那一刻 hit_feel 放 land_thud
		if kind in ["grass", "tallgrass", "weeds", "sapling"]: sfx("grass_cut")
		elif kind in ["rock", "pebble"]: sfx("stone_break" if done else "rock_hit")
		elif felled: sfx("chop")
		else: sfx("stump_break" if done else "chop")
	elif action in PICKUP_ACTIONS:
		pickup_pop(_picked_item(r))
	elif action == "debris_hit":
		# 每天补的杂物（2026-11-15 补：原来打掉一点声音都没有）：用手捡的响拾取，工具打的放接触声（材料层同上由 hit_feel 叠）
		var dk := str(r.get("debris", {}).get("kind", "")) if r.get("debris", {}) is Dictionary else ""
		if str(args.get("tool_id", "")) == "hand": pickup_pop(_picked_item(r))
		elif dk == "pebble": sfx("stone_break")
		elif dk == "twig": sfx("stump_break")
		else: sfx("grass_cut")
	elif action == "mine_hit":
		var m = r.get("mine", {})
		if m is Dictionary and bool(m.get("broken", false)):
			sfx("stone_break" if str(m.get("kind", "")) in ["stone", "rock", "boulder"] else "ore_break")
			if bool(m.get("ladder", false)): sfx("mine_ladder", -2.0)
		else:
			sfx("rock_hit")
	elif action == "tree_chop":
		var chop = r.get("tree_chop", {})
		sfx("tree_fall" if chop is Dictionary and bool(chop.get("removed", false)) else "chop")
	elif action == "wild_chop":
		# 野外的树（2026-11-11 补）：砍倒剩树桩是树倒，把树桩刨掉是树桩碎，其余每一斧
		var wild = r.get("wild", {})
		var felled := bool(wild.get("felled", false)) if wild is Dictionary else false
		# 大树砍倒剩树桩：接触声 chop，落地闷响由 hit_feel 在倒下动画落地时放（2026-11-15，原来是整段 tree_fall）
		sfx(("chop" if str(wild.get("state", "")) == "stump" else "stump_break") if felled else "chop")
	elif action == "dating_start":
		jingle("love_date")  # 恋爱的短乐句（2026-11-11）；婚礼的在婚礼过场开头放（story_view.gd）
	elif action == "propose":
		jingle("love_propose")
	elif action == "eat":
		# 吃东西（2026-11-13）：咬一口（按食物类型：生的蔬果脆、料理面包软、喝的一小口）→ 吞下“咕嘟” → 回了体力一声轻快的提示。
		# 主角吃东西的动作做好以后，动作在“咬一口”“吞下”“吃完”的时间点自己调 eat_bite、eat_swallow、eat_done，并把 eat_cues_external 设成 true，这里就不再自己排时间。
		var food := str(args.get("item_id", ""))
		var gain := float(r.get("stamina_gain", 0.0)) + maxf(0.0, float(r.get("health_gain", 0.0)))
		if not eat_cues_external:
			eat_bite(food)  # 播吃东西动作时命令在吃完才发（2026-11-13 美术会话），咬一口已由动作调过，这里不再响
			# 吃：嚼三下（约 0.8 秒）→ 0.95 秒吞下 → 1.4 秒提示；喝：三口咕咚（约 1 秒，已经含了吞咽，不再另加）→ 1.05 秒提示
			if food_kind(food) == "drink":
				get_tree().create_timer(1.05).timeout.connect(eat_done.bind(gain))
			else:
				get_tree().create_timer(0.95).timeout.connect(eat_swallow)
				get_tree().create_timer(1.4).timeout.connect(eat_done.bind(gain))
	elif action == "gift":
		# 送礼按对方喜不喜欢响（2026-11-09）：很喜欢亮晶晶一声，讨厌闷一声，其余照常
		var g := int(r.get("gain", 0))
		if g >= 80: sfx("item_pickup")
		elif g < 0: sfx("gift_hate")  # 讨厌：对方闷闷地“嗯—嗯”（2026-11-11，原来是界面报错声）
		else: ui("ui_confirm")
	elif action in ["quest_claim", "wish_complete", "order_deliver", "chronicle_claim", "errand_complete", "evaluation_claim"]:
		sfx(COMMAND_SFX[action])
		jingle("quest_done")  # 交完委托、心愿、订单，领到风物志一篇
	elif action == "festival_point":
		# 盖章赛盖一个章“啪”，百鬼夜行认出一盏灯“叮铃”（2026-11-09）；钓鱼大会开赛照旧
		var fp = r.get("festival_point", {})
		var game := str(fp.get("game", "")) if fp is Dictionary else ""
		sfx("stamp" if game == "stamps" else "lantern_found" if game == "lanterns" else COMMAND_SFX[action])
	elif action == "water":
		pour_start()
	elif COMMAND_SFX.has(action):
		sfx(COMMAND_SFX[action])
	if r.get("found_insect", {}) is Dictionary and not r.get("found_insect", {}).is_empty(): sfx("bug_catch", -2.0)
	rare_ding(rarity_of(r))
	if r.get("achievements", []) is Array and not r.get("achievements", []).is_empty(): jingle("achievement")


## 捡东西的“啵”（2026-11-17 用户：捡东西的音效太普通了）：按物品类别换声音——草、花、种子、蔬果轻，木头木声，石头矿石重一点，
## 虫、鱼各自一种，别的一个通用的；连着捡（上一个 0.7 秒内）音高一个比一个高一点（每个 +4.5%，最多 6 级），断了从头。
## 声音是 tools/audio/synth/external_plan.mjs 里 pick_* 那几行用已有 CC0 录音叠出来的（docs/systems/音效来源登记表.md）。
const PICKUP_ACTIONS := ["drops_pick", "forage_gather", "wind_pick", "honey_collect", "animal_collect"]
const PICKUP_STREAK_MS := 700
const PICKUP_STEP := 0.045
const PICKUP_MAX_STREAK := 6
const PICKUP_LIGHT := ["forage", "flower", "seed", "veg", "fruit", "fruitveg", "sapling", "tree_seed", "grain", "feed", "insect_food"]
static var PICKUP_WOOD_IDS: Array = preload("res://runtime/rule_tables.gd").presentation().pickup_wood_ids
const PICKUP_STONE := ["ore", "mineral", "gem", "ingot", "relic"]
static var PICKUP_STONE_IDS: Array = preload("res://runtime/rule_tables.gd").presentation().pickup_stone_ids
var pickup_hint := ""  # 掉落物飞到身上时 farm 先写上是什么（命令结果里没有物品编号）
var _pick_ms := -100000
var _pick_streak := 0
static var _item_cls := {}

static func pickup_kind(item_id: String) -> String:
	if _item_cls.is_empty():
		var doc: Dictionary = GameConfig.Catalog.doc()
		for key in doc.get("items", {}):
			var e: Dictionary = doc.items[key]
			_item_cls[str(e.get("rid", key))] = str(e.get("cls", ""))
	var id := item_id
	if id in PICKUP_WOOD_IDS or id.contains("wood"): return "wood"
	var cls := str(_item_cls.get(id, ""))
	if cls in PICKUP_STONE or id in PICKUP_STONE_IDS or id.ends_with("_ore"): return "stone"
	if cls == "insect" or id.begins_with("insect"): return "bug"
	if cls == "fish" or id.begins_with("fish") or id.begins_with("content:fish"): return "fish"
	if cls in PICKUP_LIGHT or id == "fiber": return "light"
	return "item"

func _picked_item(r: Dictionary) -> String:
	var hint := pickup_hint
	pickup_hint = ""
	if hint != "": return hint
	for key in ["items", "drops", "rewards"]:
		var list = r.get(key, [])
		if list is Array and not list.is_empty() and list[0] is Dictionary: return str(list[0].get("id", list[0].get("item_id", "")))
	for key in ["item_id", "item"]:
		if r.get(key) is String: return str(r[key])
	return ""

## 放一声捡东西；返回这一声的音高（测试用）。
func pickup_pop(item_id: String) -> float:
	var now := Time.get_ticks_msec()
	_pick_streak = mini(_pick_streak + 1, PICKUP_MAX_STREAK) if now - _pick_ms < PICKUP_STREAK_MS else 0
	_pick_ms = now
	var pitch := 1.0 + PICKUP_STEP * _pick_streak + randf_range(-0.012, 0.012)
	var id := "pick_" + pickup_kind(item_id)
	if not has_sound("sfx", id + "_0") and not has_sound("sfx", id): id = "item_pickup"
	sfx_pitch(id, pitch)
	return pitch


## 稀有收获（2026-11-11 主管定）：金星作物、四星的虫“叮”一声；紫星作物、五星的虫高一个小三度；变异作物再高一点、连响两声。
## 叠在原来的声音后面一点点（0.12 秒），响的时候音乐让一下。钓到稀有鱼是钓鱼那边自己的乐句（catch_rare、catch_epic），这里不管。
const InsectLife = preload("res://runtime/game_insect_life.gd")
const DING_PITCH := [1.0, 1.0, 1.19, 1.335]
func rare_ding(tier: int) -> void:
	if tier <= 0 or not enabled: return
	var pitch: float = DING_PITCH[clampi(tier, 1, 3)]
	get_tree().create_timer(0.12).timeout.connect(func(): sfx_pitch("rare_ding", pitch))
	if tier >= 3: get_tree().create_timer(0.3).timeout.connect(func(): sfx_pitch("rare_ding", pitch * 1.122))


## 这次命令的结果里有多稀有的东西：0 没有，1～3 越来越稀有。
func rarity_of(r: Dictionary) -> int:
	var tier := 0
	var h = r.get("harvest", {})
	if h is Dictionary and not h.is_empty():
		if bool(h.get("mutated", false)): tier = 3
		else: tier = clampi(int(h.get("quality", 0)) - 1, 0, 2)
	for key in ["capture", "found_insect"]:
		var c = r.get(key, {})
		if c is Dictionary and str(c.get("species", "")) != "":
			tier = maxi(tier, clampi(int(InsectLife.metadata(str(c.species)).get("stars", 0)) - 3, 0, 2))
	return tier


## 换天（2026-11-11）：不是睡觉换的天（体力耗尽昏倒、深夜两点累倒）先“咚”地倒下；昨天有出货收入，结算窗口亮出来时金币哗啦一声。
## farm.gd 在弹出结算窗口时调（睡觉的 slept 为真）；黑幕约 2 秒后亮起来，金币声跟着那时候响。
func on_day_end(report: Dictionary, slept: bool) -> void:
	if not enabled: return
	if not slept: sfx("faint")
	if int(report.get("shipping_income", 0)) > 0:
		get_tree().create_timer(2.2).timeout.connect(func(): sfx("ship_tally"))


## 电视（2026-11-13，村民会话调）：tv_on() 开机一声（约 1.2 秒，CRT 的“噗”、高频嗡嗡上扫、雪花一闪），tv_off() 关机一声；
## tv_show(节目) 放七档节目各自的片头（约 3.4 秒，原创）：cook 料理、bug 虫、fish 鱼、farm 农事、mount 山野矿洞、week 村里一周、battle 斗虫；
## tv_weather() 放天气预报的垫乐（约 10 秒，颤音琴加吉他的轻快小曲，不循环，放的时候背景音乐轻轻让路 -5 dB 一直让到放完）。片头放的时候背景音乐按短乐句的规矩压低几秒。
const TV_SHOWS := ["cook", "bug", "fish", "farm", "mount", "week", "battle"]
func tv_on() -> void:
	if sfx("tv_on"): _duck_soft = maxf(_duck_soft, 1.2)
func tv_off() -> void:
	sfx("tv_off")
func tv_show(show: String) -> bool:
	return show in TV_SHOWS and jingle("tv_" + show)
func tv_weather() -> bool:
	if not jingle("tv_weather"): return false
	_duck = 0.0
	_duck_soft = float(manifest.jingle.tv_weather.seconds)
	return true


## 吃东西的声音（2026-11-13，用户嫌第一版像切菜，当天重做）：吃＝嘴里嚼的“咔、咔、咔”三下（间隔约 0.23 秒，一共约 0.8 秒），喝＝“咕咚”三口（间隔约 0.3 秒，约 1 秒），吃完回体力一声轻快的提示。食物类型：喝的（按名字认，见下）→ bite_drink；做好的料理、面包（GameConfig.dish_foods）→ bite_soft（湿软的嚼）；
## 其余（能生吃的野菜、野果、菌菇）→ bite_crisp（脆）。
var eat_cues_external := false
func food_kind(item_id: String) -> String:
	if is_drink(item_id): return "drink"
	return "dish" if GameConfig.dish_foods().has(item_id) else "raw"
func eat_bite(item_id: String) -> void:
	sfx({"drink": "bite_drink", "dish": "bite_soft", "raw": "bite_crisp"}[food_kind(item_id)])
func eat_swallow() -> void:
	sfx("swallow")
func eat_done(gain: float = 1.0) -> void:
	if gain > 0.0: sfx("eat_done", 0.0, 0.0)


## 喝的东西（2026-11-11）：按名字认——茶、果汁、汽水、咖啡、苏打、可可、甘酒、饮料、牛奶结尾的是喝的（茶泡饭、茶碗蒸这类不算）。
static var DRINK_ENDS: Array = preload("res://runtime/rule_tables.gd").presentation().drink_ends
func is_drink(item_id: String) -> bool:
	var name := str(GameConfig.item_name(item_id, ""))
	for end in DRINK_ENDS:
		if name.ends_with(end): return true
	return false


func set_volume(bus: String, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	var index := AudioServer.get_bus_index(bus)
	if index == -1: return
	AudioServer.set_bus_mute(index, volumes[bus] <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volumes[bus], 0.001)))


## 立刻全停（不淡出），并放开声音资源。
func stop_all() -> void:
	if _alarm_player != null: _alarm_player.stop()
	_alarm_want = false; _alarm_wait = false
	hush()
	_pour = null
	current_music = ""
	ambient_ids = []
	_track = ""
	_playlist = ""
	_gap = -1.0
	_loop_stop_ms = 0
	_fish_hold = 0.0
	_duck = 0.0
	_duck_soft = 0.0
	_resume.clear()
	_bell_minute = -1
	_duck_db = 0.0
	if _duck_fx != null: _duck_fx.volume_db = 0.0
	for tw in _music_tw:
		if tw != null and tw.is_valid(): tw.kill()
	_music_tw = [null, null]
	for id in _amb.keys():
		_amb[id].queue_free()
	_amb.clear()
	for p in get_children():
		if p is AudioStreamPlayer:
			p.stop()
			p.stream = null


## 退出时先停掉、放开声音资源，免得退出时报“资源还在用”。
func _exit_tree() -> void:
	for p in get_children():
		if p is AudioStreamPlayer:
			p.stop()
			p.stream = null
	_amb.clear()
	streams.clear()


func _process(delta: float) -> void:
	_alarm_step()
	_hold_step(delta)
	if _duck > 0.0: _duck -= delta
	if _duck_soft > 0.0: _duck_soft -= delta
	var duck_to := DUCK_DB if _duck > 0.0 else (SOFT_DUCK_DB if _duck_soft > 0.0 else 0.0)
	if _duck_db != duck_to:
		# 约 0.15 秒压下去，约 0.8 秒放回来
		_duck_db = move_toward(_duck_db, duck_to, (70.0 if duck_to < _duck_db else 12.0) * delta)
		if _duck_fx != null: _duck_fx.volume_db = _duck_db
	if _fish_hold > 0.0:
		_fish_hold -= delta
		if _fish_hold <= 0.0 and music_stack.has("fishing"): pop_music("fishing")
	# 循环的歌单曲：圈数到了（或换歌单在等这一圈放完）最后 3 秒淡出
	if _loop_stop_ms > 0 and _music[_music_index].playing:
		var left := _loop_stop_ms - Time.get_ticks_msec()
		if left <= 3000:
			_loop_stop_ms = 0
			_fade_music(_music_index, -60.0, maxf(left / 1000.0, 0.3), true)
	# 歌单：这一首放完了就等一段空白，再放下一首
	if not enabled or _playlist.is_empty(): return
	if _gap < 0.0:
		if not _music[_music_index].playing:
			var g: Array = PLAYLISTS[_playlist].gap
			_gap = randf_range(float(g[0]), float(g[1]))
	else:
		_gap -= delta
		if _gap <= 0.0:
			_gap = -1.0
			_play_track(_next_track(_playlist), 0.0)


## 所有按钮点下去都“嗒”一声，不用每个界面自己接。
func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta("no_click_sound"):
		node.pressed.connect(func(): ui("ui_click"))

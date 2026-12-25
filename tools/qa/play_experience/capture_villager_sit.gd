extends SceneTree
## 村民坐下、起身、下水、出水的过程录像（2026-11-16，用户：“你放一段真正的录像给我看看，他们是怎么坐上去的，怎么下来的”）。
## 全按游戏真实日程，游戏时钟照常走（每 15 秒 10 分钟），主角站在旁边不动、镜头用游戏自带的放大（放到最大）：
## ① 第一天（周一）樱坂小学：学生 8:00 前走进教室坐到座位上；14:00 放学起身走开
## ② 第一天花井餐馆：久野早久 18:30 前走进来坐到座位上；19:30 起身走开
## ③ 汤屋（2026-11-16 第四版：大堂 → 更衣室 → 浴场，浴巾走路图已到）：睡到后面几天，按日程等去男汤泡汤的村民
##    （周二 19:00、周三 15:00，坏天气不去就看下一天）。主角先自己走一遍：大堂进更衣室（还是衣服）、看村民进来站在更衣处，
##    再过门到浴场（屏幕黑一下，裹浴巾），看村民从门口出来裹着浴巾走到池里泡；泡完看他起身走回门口，
##    主角跟着回更衣室（换回衣服），看他穿好衣服走出去。只录汤屋：加 only=bath。
## ④ 只录 only=seat2（2026-11-16 第五轮）：餐馆里主角贴着坐着的久野早久站（走近能搭话的描边要跟着坐姿、旁边不能多出浅色人形；
##    他坐好后放一个表情气泡看位置），再回自己家摆两把椅子（朝上、朝下各一把），按互动键坐下、按方向键起身。
## ⑤ 只录 only=seat3（2026-11-16 第六轮，用户：人没坐在凳子上）：教室学生坐带靠背的课桌椅（背对镜头时整把椅子挡在人前面），
##    餐馆久野早久坐没靠背的木凳（人在凳子前面、屁股落在凳面上、只露出凳腿），主角走到能搭话的距离，亮边跟着坐姿。
## ⑥ 只录 only=bed（2026-11-16 第六轮，用户：坐卧照星露谷）：夜里朝仓家二楼直央、千夏 22:00 走到床尾躺进被子里、冒睡觉气泡；
##    主角回家对着床按互动键，躺进被子里再问要不要睡；第二天早上千夏 6:30 在床上起身、下床走开。
## ⑦ 只录 only=chair4（2026-11-16 用户：看人物坐在椅子上前、后、左、右四个方向分别是怎么做的；坐椅子新姿势 chair.png 第一批 3 人）：
##    主角家里四个朝向各摆一把浅木弯背椅（furn_f03_01），男主角、久野早久、松原洋太依次走过去、拉椅子、坐下、停两秒、起身、推回；
##    再到花井餐馆各坐一次木凳。两位村民是录像里摆的演示人物（demo.<编号>，不走日程，坐下起身、椅子拉出推回、前后遮挡照常）。
## 等人来的那些帧也录进去了：每段的起止写在 steps.srt 里、每段要放大的框写在 crops.txt 里（以那位村民为中心 800×450），
## 剪片：python -X utf8 tools/qa/play_experience/cut_video.py <play.avi> <steps.srt> <输出.mp4> $(cat crops.txt)
## 用法：Godot_console --path . --position -6000,-6000 --fixed-fps 30 --write-movie <输出.avi> --script res://tools/qa/play_experience/capture_villager_sit.gd -- out=<目录> [bath=0]
const TileMaps := preload("res://runtime/tile_maps.gd")
const Map := preload("res://runtime/clear_farm_map.gd")
var farm
var args := {"out": "res://.test_runs/villager_sit/"}
var frames := 0
var cues := []
var crops := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: args[a.substr(0, i)] = a.substr(i + 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	call_deferred("_start")


func _tick() -> void:
	if farm != null and is_instance_valid(farm): farm.focused = true  # 窗口在屏幕外没焦点会被当成暂停，时钟不走
	frames += 1
	await process_frame


func _wait(sec: float) -> void:
	for i in int(sec * 30.0): await _tick()


func _now() -> float:
	return frames / 30.0


## 每个地方剪片时放大哪一块（800×450，镜头放到最大、主角站在固定位置时那几位村民所在的那一块；看画面量的）。
const CROPS := {"room_onsen_men_change": "1024:576:128:30", "room_school": "800:450:0:25", "room_restaurant": "800:450:320:25", "room_onsen_men": "1024:576:120:60", "room_onsen_women": "800:450:110:75", "room_onsen_bath": "960:540:0:40"}
func _crop_at(_who: String) -> String:
	return str(CROPS.get(str(farm.session._area), "800:450:240:135"))


func _cue(text: String, start: float, crop: String) -> void:
	if not cues.is_empty(): start = maxf(start, float(cues[-1][1]))  # 各段不重叠
	cues.append([maxf(0.0, start), _now(), text])
	crops.append(crop)


func _minute() -> int:
	return int(farm.session.view().get("minute", 0))


func _jump_to(minute: int) -> void:
	var now := _minute()
	if minute > now: farm.session.advance_time(float(minute - now), false)
	await _wait(0.2)


func _who(id: String) -> Dictionary:
	for c in farm.session.live_characters():
		if str(c.id) == id: return c
	return {}


func _goto(area: String, pos: Vector2, facing := Vector2.UP) -> void:
	if farm.session._area != area:
		farm.session._area = area
		farm._apply_area()
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.player.facing = facing
	farm._set_zoom(farm.MAX_ZOOM)
	farm._update_camera()


## 等到 cond 成立（最多 limit 秒），返回成立时的时刻。
func _until(cond: Callable, limit: float) -> float:
	for i in int(limit * 30.0):
		if cond.call(): break
		await _tick()
	return _now()


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://capture_villager_sit/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://capture_villager_sit/"))
	root.add_child(farm)
	await process_frame
	print("SIT 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.guide.enabled = false
	farm.focused = true
	if str(args.get("only", "")) == "chair4":
		await _chair4()
		_write_out()
		quit()
		return
	if str(args.get("only", "")) == "bed":
		await _beds()
		_write_out()
		quit()
		return
	if str(args.get("only", "")) == "seat3":
		await _classroom_close()
		await _restaurant_talk()
		_write_out()
		quit()
		return
	if str(args.get("only", "")) == "seat2":
		await _restaurant_near()
		await _home_chairs()
		_write_out()
		quit()
		return
	if str(args.get("only", "")) == "bath":
		await _bath()
		_write_out()
		quit()
		return
	# ① 教室：学生进来坐下
	await _jump_to(7 * 60 + 40)
	_goto("room_school", Vector2(168, 270))  # 离学生远一点，免得最近的那位身上亮起“能说话”的提示
	var t: float = await _until(func(): return str(_who("npc.hanai_yu").get("area", "")) == "room_school", 40.0)
	var seated: float = await _until(func(): return str(_who("npc.hanai_yu").get("stance", "")) == "sit" and str(_who("npc.matsubara_yota").get("stance", "")) == "sit", 30.0)
	await _wait(9.0)
	var school_crop := _crop_at("npc.hanai_yu")
	_cue("教室 8:00 前：椅子拉出来、坐上去、带人收进去（真实日程）", maxf(t, seated - 7.0), school_crop)
	# 14:00 放学：起身走开
	await _jump_to(13 * 60 + 50)
	_goto("room_school", Vector2(168, 270))  # 离学生远一点，免得最近的那位身上亮起“能说话”的提示
	t = await _until(func(): return str(_who("npc.hanai_yu").get("stance", "")) == "", 40.0)
	await _wait(6.0)
	_cue("14:00 放学：起身、椅子推回桌下、走出教室", t - 3.0, school_crop)
	# ② 餐馆：久野早久坐下、起身
	await _jump_to(18 * 60 + 10)
	_goto("room_restaurant", Vector2(232, 244))
	t = await _until(func(): return str(_who("npc.kuno_saku").get("area", "")) == "room_restaurant", 50.0)
	seated = await _until(func(): return str(_who("npc.kuno_saku").get("stance", "")) == "sit", 30.0)
	await _wait(10.0)
	var rest_crop := _crop_at("npc.kuno_saku")
	_cue("餐馆傍晚：久野早久拉出凳子坐下（真实日程）", maxf(t, seated - 7.0), rest_crop)
	await _jump_to(19 * 60 + 20)
	_goto("room_restaurant", Vector2(232, 244))
	t = await _until(func(): return str(_who("npc.kuno_saku").get("stance", "")) == "", 40.0)
	await _wait(6.0)
	_cue("19:30：起身、凳子推回去、走出餐馆", t - 3.0, rest_crop)
	# ③ 汤屋室内浴池（bath=0 不录这一段：只看教室、餐馆的椅凳时用）
	if str(args.get("bath", "1")) != "0": await _bath()
	_write_out()
	quit()


const Seats := preload("res://runtime/seats.gd")
const NpcSprite := preload("res://ui/clear_farm/npc_sprite.gd")
const DIR_NAMES := {"down": "朝下（正面）", "up": "朝上（背面）", "left": "朝左（侧面）", "right": "朝右（侧面）"}


## 主角走到 to（每帧挪一点，走路动画照常）
func _walk_player(to: Vector2, facing: Vector2) -> void:
	for i in 90:
		var at: Vector2 = farm.player.position
		if at.distance_to(to) < 0.6: break
		var nxt := at.move_toward(to, 1.3)
		farm.player.facing = (to - at).normalized()
		farm.player.moving = true
		farm.player.walk_dist += at.distance_to(nxt)
		farm.player.position = nxt
		farm.session.set_player_position(nxt)
		await _tick()
	farm.player.position = to
	farm.session.set_player_position(to)
	farm.player.moving = false
	farm.player.facing = facing
	await _wait(0.3)


## 演示人物走到 to（照日程那样每 0.25 秒挪一步，画面自己补走路）
func _walk_demo(demo, to: Vector2) -> void:
	for i in 40:
		if demo.position.distance_to(to) < 0.5: break
		demo.position = demo.position.move_toward(to, 8.0)
		await _wait(0.25)
	await _wait(0.6)


## 演示人物坐到座位上、停两秒、起身（椅子拉出推回、靠背遮挡由 farm 照常处理）
func _demo_sit(who: String, demo, seat: Dictionary) -> void:
	farm.session.take_seat(who, str(seat.id))
	demo.seat_id = str(seat.id)
	demo.seat_bound = true
	demo.seat_pose = str(seat.pose)
	demo.seat_shift = (seat.pos as Vector2) - demo.position
	demo.chair_pull = Seats.pull_dir(str(seat.face)) if Seats.movable(seat) else Vector2.ZERO
	demo.face = str(seat.face)
	demo.stance = "sit"
	await _wait(3.0)
	farm.session.leave_seat(who)
	demo.stance = ""
	await _wait(1.6)
	demo.seat_id = ""
	demo.seat_bound = false
	demo.seat_shift = Vector2.ZERO
	demo.chair_pull = Vector2.ZERO
	demo.face = ""
	await _wait(0.4)


func _make_demo(who: String, area_id: String, at: Vector2):
	var demo = NpcSprite.new()
	demo.setup("npc." + who, Color.WHITE, "", null)
	demo.name = "Demo_" + who
	farm.layer.add_child(demo)
	farm._hold(demo, area_id)  # 挂到这张图下面（村民节点都按所在的图挂）
	farm.npc_nodes["demo." + who] = demo
	demo.area_id = area_id
	demo.water_probe = farm._npc_in_water
	demo.position = at
	demo.visible = true
	return demo


func _chair4() -> void:
	_give([["furn_f03_01", 4]])
	await _jump_to(10 * 60)
	farm.session._area = "farm"
	farm._apply_area()
	farm.session.set_player_position(Map.SPAWN)
	farm.player.position = Map.SPAWN
	farm._enter_home()
	farm._set_zoom(farm.MAX_ZOOM)
	farm.mouse_target = false
	var plan := [[4, "down"], [7, "up"], [10, "left"], [13, "right"]]
	for c in plan:
		var stand := (Vector2(int(c[0]), 7) + Vector2(0.5, 0.9)) * 16.0
		farm.session.set_player_position(stand)
		farm.player.position = stand
		farm.player.facing = Vector2.DOWN
		var r: Dictionary = farm._command("decor_place", {"item_id": "furn_f03_01", "x": int(c[0]), "y": 8, "dir": str(c[1])})
		print("SIT 摆椅子 ", c, " ", r.get("ok", false), " ", r.get("error", ""))
	farm._sync_view()
	await _wait(0.5)
	var seats := {}
	for seat in farm.session.seats("home"):
		for c in plan:
			if str(seat.get("key", "")) == "%d,8" % int(c[0]): seats[str(c[1])] = seat
	var start := (Vector2(8, 11) + Vector2(0.5, 0.9)) * 16.0
	farm.session.set_player_position(start)
	farm.player.position = start
	farm._update_camera()
	await _wait(1.0)
	var quick := str(args.get("quick", "")) == "1"  # 只录久野早久坐四把椅子（看坐下过渡）
	# 男主角
	for c in (plan if not quick else []):
		var seat: Dictionary = seats[str(c[1])]
		var t := _now()
		await _walk_player((Vector2(int(c[0]), 9) + Vector2(0.5, 0.3)) * 16.0, Vector2.UP)  # 紧挨着椅子那格下面（离椅子那格 14 以内才够得着）
		farm._sit_on(seat)  # 按互动键对着椅子时走的就是这个：拉椅子、坐下（录像里鼠标指着别处，按键会被当成点空地）
		await _wait(2.6)
		print("SIT 主角坐 ", c[1], " ", farm.player.seat_pose, " 新图 ", farm.player.chair_sit())
		farm._stand_up()  # 同按方向键：起身、推回
		await _wait(1.2)
		_cue("男主角：%s的椅子——走过去、拉椅子、坐下、起身、推回" % DIR_NAMES[str(c[1])], t, "800:450:240:135")
	# 两位村民（演示人物）：主角退回椅子下方中间站着，镜头不动
	await _walk_player(Vector2(8.5, 10.4) * 16.0, Vector2.UP)  # 站在四把椅子中间下方，镜头把四把椅子都框进来
	for who in (["kuno_saku", "matsubara_yota"] if not quick else ["kuno_saku"]):
		var demo = _make_demo(who, "home", Vector2(2.5, 10.4) * 16.0)
		await _wait(0.8)
		for c in plan:
			var seat: Dictionary = seats[str(c[1])]
			var t := _now()
			await _walk_demo(demo, Vector2((seat.pos as Vector2).x, (seat.foot as Vector2).y + 6.0))
			await _demo_sit("demo." + who, demo, seat)
			print("SIT ", who, " 坐 ", c[1], " 新图 ", demo._sit_sheet != null)
			_cue("%s：%s的椅子——走过去、拉椅子、坐下、起身、推回" % [{"kuno_saku": "久野早久", "matsubara_yota": "松原洋太"}[who], DIR_NAMES[str(c[1])]], t, "800:450:240:135")
		demo.queue_free()
		farm.npc_nodes.erase("demo." + who)
		await _wait(0.3)
	if quick: return
	# 餐馆木凳：同一张桌子南边的空凳子
	_goto("room_restaurant", Vector2(232, 244))
	await _wait(0.6)
	var stools: Array = farm.session.seats("room_restaurant").filter(func(x): return str(x.art).get_file().begins_with("restaurant_stool") and farm.session.who_sits(str(x.id)) == "")
	stools.sort_custom(func(a, b): return (a.pos as Vector2).distance_to(Vector2(232, 244)) < (b.pos as Vector2).distance_to(Vector2(232, 244)))
	var stool: Dictionary = stools[0]
	var near := Vector2((stool.pos as Vector2).x, (stool.foot as Vector2).y + 10.0)
	var t := _now()
	await _walk_player(near, Vector2.UP)
	farm._sit_on(stool)
	await _wait(2.6)
	print("SIT 主角坐木凳 ", farm.player.seat_pose, " 新图 ", farm.player.chair_sit())
	farm._stand_up()
	await _wait(1.2)
	_cue("男主角：餐馆木凳（没有靠背，人整个坐在凳子上）", t, "800:450:240:135")
	await _walk_player(near + Vector2(40, 0), Vector2.LEFT)
	for who in ["kuno_saku", "matsubara_yota"]:
		var demo = _make_demo(who, "room_restaurant", near + Vector2(-40, 0))
		t = _now()
		await _wait(0.6)
		await _walk_demo(demo, Vector2((stool.pos as Vector2).x, (stool.foot as Vector2).y + 6.0))
		await _demo_sit("demo." + who, demo, stool)
		_cue("%s：餐馆木凳" % {"kuno_saku": "久野早久", "matsubara_yota": "松原洋太"}[who], t, "800:450:240:135")
		demo.queue_free()
		farm.npc_nodes.erase("demo." + who)
		await _wait(0.3)


## 床在卧室右上角，镜头放到最大时被右上角的时钟面板挡住（睡觉气泡看不见）：这几段缩小一档，房间整个露出来。
func _zoom_out() -> void:
	farm._set_zoom(5.0 / 3.0)
	farm._update_camera()


## 村民夜里上床、主角上床、早上起床。
func _beds() -> void:
	const ROOM := "room_asakura_2f"
	const STAND := Vector2(232, 104)  # 千夏那张双人床前面，镜头把床放在中间
	await _jump_to(21 * 60 + 45)
	_goto(ROOM, STAND)
	_zoom_out()
	var t: float = await _until(func(): return str(_who("npc.asakura_chinatsu").get("area", "")) == ROOM or str(_who("npc.asakura_nao").get("area", "")) == ROOM, 60.0)
	await _until(func(): return str(_who("npc.asakura_chinatsu").get("stance", "")) == "lie" and str(_who("npc.asakura_nao").get("stance", "")) == "lie", 60.0)
	await _wait(3.0)
	farm.emotes.trigger("npc.asakura_nao", "sleep", 9, 4.0)  # 日常的睡觉气泡隔 6～10 秒才冒一次，这里放一个看位置
	await _wait(6.0)
	print("SIT 上床 ", _who("npc.asakura_chinatsu").get("stance", ""), " ", _who("npc.asakura_nao").get("stance", ""))
	_cue("夜里 22:00：朝仓直央、千夏走到床尾，躺进被子里（真实日程）", t - 1.0, "1280:720:0:0")
	# 主角回家上床
	farm.session._area = "farm"
	farm._apply_area()
	farm.session.set_player_position(Map.SPAWN)
	farm.player.position = Map.SPAWN
	farm._enter_home()
	farm._set_zoom(farm.MAX_ZOOM)
	var home: Dictionary = farm.state.get("decor", {}).get("home", {})
	var bed := ""
	for k in home:
		if str(home[k]) == "decor_bed": bed = str(k)
	var b := Vector2i(int(bed.get_slice(",", 0)), int(bed.get_slice(",", 1)))
	var pos := (Vector2(b.x + 2, b.y + 1) + Vector2(0.5, 0.9)) * 16.0
	farm.session.set_player_position(pos)
	farm.player.position = farm.session.player_position
	farm.player.facing = Vector2.LEFT
	farm._update_camera()
	await _wait(1.5)
	t = _now()
	await _wait(0.5)
	farm.context_action()  # 同按互动键
	await _wait(3.0)
	print("SIT 主角上床 ", farm.player.seat_pose, " 问睡不睡 ", is_instance_valid(farm.modal))
	_cue("主角对着床按互动键：躺进被子里，再问要不要睡", t, "960:540:160:90")
	farm.cancel_action.call()
	await _wait(0.5)
	await _sleep()
	# 早上：千夏 6:30 起床
	await _jump_to(6 * 60 + 15)
	_goto(ROOM, STAND)
	_zoom_out()
	t = await _until(func(): return str(_who("npc.asakura_chinatsu").get("stance", "")) == "", 60.0)
	await _wait(7.0)
	_cue("早上 6:30：朝仓千夏在床上起身、下床走开（真实日程）", t - 3.0, "1280:720:0:0")


## 教室：学生走进来、拉椅子、坐上带靠背的课桌椅（只录坐下这一段）。
func _classroom_close() -> void:
	await _jump_to(7 * 60 + 40)
	_goto("room_school", Vector2(168, 270))
	var t: float = await _until(func(): return str(_who("npc.hanai_yu").get("area", "")) == "room_school", 40.0)
	var seated: float = await _until(func(): return str(_who("npc.hanai_yu").get("stance", "")) == "sit" and str(_who("npc.matsubara_yota").get("stance", "")) == "sit", 30.0)
	await _wait(8.0)
	_cue("教室：学生背对镜头坐靠背椅，整把椅子挡在人前面（真实日程）", maxf(t, seated - 7.0), "640:360:0:60")


## 餐馆：久野早久坐没靠背的木凳；主角走到他身后能搭话的距离、面朝他，亮边出现。
func _restaurant_talk() -> void:
	await _jump_to(18 * 60 + 10)
	_goto("room_restaurant", Vector2(232, 244))
	var t: float = await _until(func(): return str(_who("npc.kuno_saku").get("area", "")) == "room_restaurant", 50.0)
	var seated: float = await _until(func(): return str(_who("npc.kuno_saku").get("stance", "")) == "sit", 30.0)
	await _wait(6.0)
	_cue("餐馆：久野早久坐没靠背的木凳，人在凳子前面、只露出凳腿（真实日程）", maxf(t, seated - 6.0), "800:450:320:160")
	# 主角走到他身后、面朝他（能搭话的距离）
	var node = farm.npc_nodes["npc.kuno_saku"]
	var stand: Vector2 = node.position + Vector2(10, 18)
	t = _now()
	farm.mouse_target = false
	farm.session.set_player_position(stand)
	farm.player.position = farm.session.player_position
	farm.player.facing = Vector2(-0.5, -1).normalized()
	farm._update_camera()
	await _wait(1.0)
	print("SIT 亮边 ", farm._outlined == node, " 能搭话 ", farm._nearby_npc())
	await _wait(5.0)
	_cue("主角走近到能搭话：亮边贴着坐姿，身下没有白色人形", t, "800:450:320:160")


## 餐馆：主角贴着久野早久的座位站，看他坐下时的描边、坐着时的气泡。
func _restaurant_near() -> void:
	await _jump_to(18 * 60 + 10)
	_goto("room_restaurant", Vector2(232, 244))
	var t: float = await _until(func(): return str(_who("npc.kuno_saku").get("area", "")) == "room_restaurant", 50.0)
	var seated: float = await _until(func(): return str(_who("npc.kuno_saku").get("stance", "")) == "sit", 30.0)
	await _wait(4.0)
	farm.emotes.trigger("npc.kuno_saku", "happy", 9, 4.0)  # 气泡是这里放的（看坐着时气泡的位置），不是日程里的
	await _wait(5.0)
	_cue("餐馆：主角贴着站，久野早久坐下；描边跟着坐姿，气泡在头顶", maxf(t, seated - 6.0), "800:450:320:25")
	await _jump_to(19 * 60 + 20)
	_goto("room_restaurant", Vector2(232, 244))
	t = await _until(func(): return str(_who("npc.kuno_saku").get("stance", "")) == "", 40.0)
	await _wait(5.0)
	_cue("19:30：起身、凳子推回去、走出餐馆", t - 3.0, "800:450:320:25")


## 给主角几件东西（直接写进账本，只在录像里用）。
func _give(items: Array) -> void:
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	doc.state.domains[farm.session.NS]["backpack"] = 3
	for pair in items: doc.state.slots.append({"id": pair[0], "quantity": pair[1], "quality": 0})
	var ledger = farm.session._ledger()
	print("SIT 给东西 ", ledger.load_json(JSON.stringify(doc)).ok)
	farm.session.ledger = ledger
	farm._sync_view()


## 自己家：摆两把椅子（朝上、朝下），对着按互动键坐下，按方向键起身。
func _home_chairs() -> void:
	_give([["furn_f01_02", 2]])
	farm.session._area = "farm"
	farm._apply_area()
	farm.session.set_player_position(Map.SPAWN)
	farm.player.position = Map.SPAWN
	farm._enter_home()
	farm._set_zoom(farm.MAX_ZOOM)
	for chair in [[10, "up", "朝上的椅子：椅子拉出来、坐上去、带人收进去，椅背在人前面"], [12, "down", "朝下的椅子：一样拉出来坐上去，人在椅子前面"]]:
		var cell := Vector2(int(chair[0]), 7)
		var pos := (cell + Vector2(0.5, 0.9)) * 16.0
		farm.session.set_player_position(pos)
		farm.player.position = farm.session.player_position
		farm.player.facing = Vector2.DOWN
		farm._update_camera()
		var placed: Dictionary = farm._command("decor_place", {"item_id": "furn_f01_02", "x": int(chair[0]), "y": 8, "dir": str(chair[1])})
		print("SIT 摆椅子 ", chair[0], " ", chair[1], " ", placed.get("ok", false), " ", placed.get("error", ""))
		farm._sync_view()
		await _wait(1.5)
		var t := _now()
		await _wait(0.8)
		farm.context_action()  # 同按互动键
		await _wait(3.5)
		print("SIT 自家坐下 ", farm.player.seat_pose, " ", farm.player.seat_face)
		_cue("自己家，" + str(chair[2]), t, "640:360:320:290")
		t = _now()
		await _wait(0.6)
		farm._stand_up()  # 同按方向键
		await _wait(2.0)
		_cue("按方向键起身：人站回原处，椅子推回去", t, "640:360:320:290")


## 睡一觉到第二天早上。
func _sleep() -> void:
	farm.session._area = "farm"
	farm._apply_area()  # 界面也要跟着换到农场，不然从室内（汤屋）睡会报 home_out_of_reach，只能干等到凌晨自动过夜
	farm.session.set_player_position(Map.SPAWN)
	farm.player.position = Map.SPAWN
	var r: Dictionary = farm._command("sleep", {"expected_day": int(farm.state.get("day", 1))})
	farm._sync_view()
	for i in 4:
		farm._close_modal()
		await _wait(0.2)
	print("SIT 睡到第 %s 天 %s %s 天气 %s" % [farm.session.view().get("day", 0), r.get("ok", false), r.get("error", ""), farm.session.view().get("weather", "")])


## 现在在这张图里的村民里，日程是来男汤泡汤的那位；没有返回 ""。
func _bather(area: String) -> String:
	for c in farm.session.live_characters():
		if str(c.get("area", "")) == area and str(c.get("location_id", "")).begins_with("room_onsen_men"): return str(c.id)
	return ""


## 主角过门：站到门口、走过去（屏幕黑一下），到了以后挪到 stand。
func _through(pos: Vector2, exit_name: String, stand: Vector2) -> void:
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm._travel_tile(exit_name)
	farm.session.set_player_position(stand)
	farm.player.position = stand
	farm.player.facing = Vector2.UP
	farm._set_zoom(farm.MAX_ZOOM)
	farm._update_camera()


func _bath() -> void:
	const LOBBY := "room_onsen_bath"
	const CHANGE := "room_onsen_men_change"
	const BATH := "room_onsen_men"
	const LOBBY_STAND := Vector2(152, 84)
	const CHANGE_STAND := Vector2(152, 88)
	const BATH_STAND := Vector2(216, 216)
	# [第几天, 几点到更衣处, 几点离开]
	for plan in [[2, 19 * 60, 20 * 60 + 30], [3, 15 * 60, 16 * 60 + 30], [9, 19 * 60, 20 * 60 + 30], [10, 15 * 60, 16 * 60 + 30]]:
		while int(farm.session.view().get("day", 1)) < int(plan[0]): await _sleep()
		await _jump_to(int(plan[1]) - 20)
		_goto(LOBBY, LOBBY_STAND)
		await _wait(1.0)
		# 主角从大堂进更衣室
		var t := _now()
		await _wait(0.8)
		_through(Vector2(48, 52), "出口_2_2", CHANGE_STAND)
		await _wait(2.5)
		var mine := [t, _now()]
		# 等村民进更衣室、站到更衣处（最多等游戏里 45 分钟）
		t = await _until(func(): return _bather(CHANGE) != "", 70.0)
		var who := _bather(CHANGE)
		if who == "":
			print("SIT 第 %d 天没人来泡汤（天气 %s，现在 %d 分），看下一天" % [plan[0], farm.session.view().get("weather", ""), _minute()])
			continue
		print("SIT 泡汤 ", who, " 第 ", plan[0], " 天 ", _who(who).get("location_id", ""))
		cues.append([mine[0], mine[1], "主角从大堂进更衣室：屏幕黑一下，还穿着衣服"])
		crops.append("1280:720:0:0")
		# 村民在更衣室里停多久看他来得早晚（来晚了只停几秒）：看他两秒，主角马上先过门到浴场等他出来
		await _wait(2.0)
		_cue("村民进更衣室，还穿着衣服（真实日程）", t - 1.0, _crop_at(who))
		t = _now()
		_through(Vector2(96, 50), "出口_5_2", BATH_STAND)
		farm.player.facing = Vector2.LEFT
		await _wait(4.5)
		_cue("主角过更衣室通浴场的门：屏幕黑一下，已经裹好浴巾", t, "1280:720:0:0")
		# 村民过门出来：裹着浴巾走到池里、下水、泡着
		t = await _until(func(): return str(_who(who).get("area", "")) == BATH, 40.0)
		var soaking: float = await _until(func(): return str(_who(who).get("stance", "")) == "soak", 40.0)
		await _wait(9.0)
		_cue("村民出来已裹好浴巾，走进池里、下水、泡着（真实日程）", t - 0.5, _crop_at(who))
		# 泡完：起身、裹着浴巾走回门口
		await _jump_to(int(plan[2]) - 25)
		_goto(BATH, BATH_STAND)
		farm.player.facing = Vector2.LEFT
		t = await _until(func(): return str(_who(who).get("stance", "")) == "", 40.0)
		await _until(func(): return str(_who(who).get("area", "")) != BATH, 30.0)
		await _wait(0.5)
		_cue("泡完：出水，裹着浴巾走回门口，进更衣室（真实日程）", t - 2.0, _crop_at(who))
		# 主角跟着回更衣室：换回衣服；村民在更衣处换好，到点走出去
		t = _now()
		await _wait(0.6)
		_through(Vector2(152, 236), "出口_9_15", CHANGE_STAND)
		await _wait(2.5)
		_cue("主角回更衣室：屏幕黑一下，换回衣服；村民也换好了", t, "1280:720:0:0")
		t = await _until(func(): return str(_who(who).get("area", "")) != CHANGE, 40.0)
		await _wait(0.5)
		_cue("村民穿好衣服，走出更衣室回大堂（真实日程）", t - 5.0, _crop_at(who))
		return


func _write_out() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("steps.srt")), FileAccess.WRITE)
	var stamp := func(t: float) -> String: return "%02d:%02d:%02d,%03d" % [int(t / 3600), int(t / 60) % 60, int(t) % 60, int(fmod(t, 1.0) * 1000)]
	for i in cues.size():
		f.store_string("%d\n%s --> %s\n%s\n\n" % [i + 1, stamp.call(cues[i][0]), stamp.call(cues[i][1]), cues[i][2]])
	f.close()
	var g := FileAccess.open(ProjectSettings.globalize_path(str(args.out).path_join("crops.txt")), FileAccess.WRITE)
	g.store_string(" ".join(crops))
	g.close()

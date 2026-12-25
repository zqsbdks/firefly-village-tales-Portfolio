extends SceneTree
## 村民坐下、起身、下水、出水有过程（2026-11-16，用户：要看到怎么坐上去、怎么下来；ui/clear_farm/npc_sprite.gd）：
## 走到点上站定才开始坐，先转到该朝的方向，慢慢坐下（不是一帧换图）；坐好后有呼吸和转头；要走了先起身、起身完才走；
## 泡汤从站在水里的深度往下蹲；没有姿势图的人照旧（不演过程）。
const NpcSprite = preload("res://ui/clear_farm/npc_sprite.gd")
const Villagers = preload("res://runtime/villagers.gd")
var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	call_deferred("_run")


func _run() -> void:
	var n = NpcSprite.new()
	n.setup("npc.hanai_shogo", Color.WHITE, "", null)
	root.add_child(n)
	n.position = Vector2(100, 100)
	n._process(0.016)
	check(n._pose_ok(), "花井庄吾有姿势图和对位点")
	# 走到座位：还在走时不坐
	n.position = Vector2(100, 90)
	n.face = "down"
	n.stance = "sit"
	n._process(0.016)
	check(n._held == "" and n._lag != Vector2.ZERO, "还没走到（画的位置还在路上）不开始坐")
	for i in 60: n._process(0.016)
	check(n._lag == Vector2.ZERO and n._held == "sit" and n._pose_row == 0, "走到了转成朝前、开始坐（朝向 %d）" % n._pose_row)
	check(n._pose_amt > 0.0 and n._pose_amt < 1.0, "坐下是个过程，不是一帧坐好（%.2f）" % n._pose_amt)
	for i in 80: n._process(0.016)
	check(n._pose_amt == 1.0 and n._idle > 0.0, "不到两秒坐好，开始算坐着的小动作")
	# 描边（走近能搭话时那圈亮边）跟着坐姿图，不留在原来站的那一格（2026-11-16 餐馆里坐着的人旁边多出一块浅色人形）
	check(n.outline_parts().size() == 1 and n.outline_parts()[0][0] == n._pose_sheet, "坐好后描边描的是坐姿图那一格")
	n.seat_shift = Vector2(-14, -9)
	var part: Array = n.outline_parts()[0]
	var centre: Vector2 = (part[1] as Transform2D) * (part[2] as Rect2).get_center()
	check(absf(centre.x - (-14.0)) < 3.0, "人坐到旁边的座位上，描边跟着挪过去（中心 x=%.1f）" % centre.x)
	n.seat_shift = Vector2.ZERO
	# 用正式坐姿表验证按座位选图，再用已知对位点检查几何。
	check(n._sit_sheet != null and n._sit_sheet.get_size() == Vector2(288, 128) and not n._sit_anchors.is_empty(), "花井庄吾读到三格坐姿和对位点")
	n._sit_anchors = {"chair_down": {"seat": [48, 80], "feet": 126}, "chair_up": {"seat": [48, 84], "feet": 126}, "chair_side": {"seat": [52, 82], "feet": 126, "faces": "left"}, "scale": 1.0}
	check(n._sheet() == n._pose_sheet, "没坐到座位物件上：照旧用 pose.png")
	n.seat_bound = true
	n.seat_pose = "floor"
	var cushion: Dictionary = n.Seats.make("t","t","tatami_cushion","down",Vector2.ZERO,Rect2i(0,0,1,1),"0,0")[0]
	n.layer_seat = n.layer_for(cushion)
	check(n.layer_part()[0] == n._sit_sheet, "坐垫使用本人的独立坐姿")
	n.layer_seat = {}
	n.seat_pose = "chair"
	n.seat_shift = Vector2(0, -6)
	check(n._chair_sit() and n._sheet() == n._sit_sheet, "坐到椅子类座位上：换成坐椅子的图")
	var geom: Array = n._pose_slot_geom(n.seat_shift, 0.0, false)
	var hip: Vector2 = (geom[0] as Transform2D) * ((geom[1] as Rect2).position + Vector2(48, 80) * n.PIXEL)
	check(hip.distance_to(n.seat_shift) < 0.01, "屁股所在行对到坐点（差 %.3f）" % hip.distance_to(n.seat_shift))
	check(is_equal_approx(n.feet_drop(), (126.0 - 80.0) * n.PIXEL), "脚底比屁股低多少按 feet 算（%.2f）" % n.feet_drop())
	check(n.outline_parts()[0][0] == n._sit_sheet, "描边也描坐椅子的图")
	n._sit_sheet = null
	check(n._sheet() == n._pose_sheet, "图不在就退回 pose.png")
	n._sit_anchors = {}
	n.seat_bound = false
	n.seat_pose = ""
	n.seat_shift = Vector2.ZERO
	# 首批已有的对位点和未知编号的回退。
	var kuno := NpcSprite.chair_anchors_of("kuno_saku")
	check(Vector2(kuno.chair_down.seat[0], kuno.chair_down.seat[1]) == Vector2(48, 108) and int(kuno.chair_up.feet) == 126 and str(kuno.chair_side.faces) == "left" and float(kuno.scale) == 1.0, "久野早久的坐椅子对位点（屁股底边 108、脚底 126、侧面朝左）")
	check(str(NpcSprite.chair_anchors_of("matsubara_yota").chair_side.faces) == "right" and NpcSprite.chair_anchors_of("missing_villager").is_empty(), "松原洋太侧面朝右；未知村民的对位点为空")
	var k = NpcSprite.new()
	k.setup("npc.kuno_saku", Color.WHITE, "", null)
	root.add_child(k)
	check(k._sit_sheet != null and not k._sit_anchors.is_empty(), "久野早久读到 chair.png")
	k.queue_free()
	# 要走了：先起身，起身完才走
	n.stance = ""
	n.position = Vector2(100, 96)
	n._process(0.016)
	var lag_before: Vector2 = n._lag
	n._process(0.1)
	check(n._held == "sit" and n._pose_amt < 1.0 and n._lag == lag_before, "要走了先起身，起身时人还在座位上")
	for i in 80: n._process(0.016)
	check(n._held == "" and n._pose_amt == 0.0 and n._lag == Vector2.ZERO, "起身完走到下一处")
	check(n.outline_parts().is_empty(), "站着时描边照走路图画（不用姿势图）")
	# 泡汤：在水里走时腿没在水里，泡汤从这个深度往下蹲
	n.water_probe = func(_area: String, _pos: Vector2) -> bool: return true
	n.position = Vector2(100, 90)
	for i in 80: n._process(0.016)
	check(n._wade == 1.0, "走在水里腿没进水里")
	n.stance = "soak"
	for i in 20: n._process(0.016)
	check(n._held == "soak" and n._pose_amt > 0.0 and n._pose_amt < 1.0 and int(n._pose_slot("soak")[0]) == 6, "下水是个过程，用泡汤那一格")
	for i in 120: n._process(0.016)
	check(n._pose_amt == 1.0, "泡好了")
	n.stance = ""
	for i in 120: n._process(0.016)
	check(n._held == "" and n._wade == 1.0, "出水后还站在水里（腿没在水里）")
	# 换场景、剧情摆位（一下挪很远）：不演过程
	n.stance = "sit"
	for i in 120: n._process(0.016)
	n.position = Vector2(400, 400)
	n._process(0.016)
	check(n._held == "sit" and n._pose_amt == 1.0, "一下挪很远（换场景、摆位）还该坐着的直接坐好，不再演一遍")
	n.stance = ""
	n.position = Vector2(100, 100)
	n._process(0.016)
	check(n._held == "" and n._pose_amt == 0.0, "一下挪很远、不该坐了就直接站着")
	# 2026-11-16 第二轮：坐姿图按走路图的头身缩小；头顶高度（表情气泡用）跟着姿势；坐下时往凳子、椅子上挪；水花只在下水、出水那一刻放
	check(n._pose_scale() > 0.7 and n._pose_scale() < 1.0, "花井庄吾的坐姿图比走路图大，缩放 %.3f" % n._pose_scale())
	var anchors = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/pose_anchors.json"))
	var scaled := 0
	var people: Dictionary = Villagers.config().get("people", {})
	var pose_ok_count := 0
	for pid in people:
		var short_id := str(pid).trim_prefix("npc.")
		var chair := load("res://assets/characters/%s/chair.png" % short_id) as Texture2D
		check(chair != null and chair.get_size() == Vector2(288, 128) and not NpcSprite.chair_anchors_of(short_id).is_empty(), "%s 三格坐姿和对位点齐全" % short_id)
		if ResourceLoader.exists("res://assets/characters/%s/pose.png" % short_id) and anchors.has(short_id):
			pose_ok_count += 1
	check(pose_ok_count == 56, "56 位村民全部拥有 pose.png 与 pose_anchors.json 条目（%d/56）" % pose_ok_count)
	for who in anchors:
		if anchors[who] is Dictionary and anchors[who].has("scale") and float(anchors[who].scale) >= 0.6 and float(anchors[who].scale) <= 1.0: scaled += 1
	check(scaled >= 56, "56 位村民都量了坐姿图的缩放（%d）" % scaled)
	n.stance = ""
	n.position = Vector2(100, 100)
	for i in 120: n._process(0.016)
	check(is_equal_approx(n.head_y(), n.STAND_TOP * n.body_k), "站着时头顶在走路图格子顶（乘人物整体缩放 body_k，2026-11-19 身高分档）")
	n.seat_shift = Vector2(0, -9)  # 坐到椅凳上：坐点在人站的点北边 9
	n.face = "up"
	n.stance = "sit"
	for i in 120: n._process(0.016)
	check(n.head_y() > n.STAND_TOP + n.seat_shift.y and n.head_y() < -10.0, "坐着时头顶比站着低（%.1f，站着 %.1f，座位挪 %.1f）" % [n.head_y(), n.STAND_TOP, n.seat_shift.y])
	n.seat_shift = Vector2.ZERO
	n.stance = ""
	for i in 120: n._process(0.016)
	n.water_probe = func(_area: String, _pos: Vector2) -> bool: return true
	n.position = Vector2(100, 94)
	for i in 80: n._process(0.016)
	check(n._splash >= n.SPLASH_FRAME * 4.0, "趟水、站着时不放水花")
	n.stance = "soak"
	for i in 30: n._process(0.016)
	check(n._splash < n.SPLASH_FRAME * 4.0 and n.in_bath(), "下水那一刻放水花，人算在水里（画在池子上一层）")
	for i in 120: n._process(0.016)
	check(n._splash >= n.SPLASH_FRAME * 4.0, "水花一次放完")
	n.stance = ""
	n._process(0.016)
	check(n._splash < n.SPLASH_FRAME * 4.0 and n.in_bath(), "出水那一刻再放一次水花，起身时还算在水里")
	for name in ["ripple", "steam", "splash"]: check(ResourceLoader.exists(n.BATH_FX % name), "泡汤特效图 bath_%s 在" % name)
	# 座位、泡汤点一人一个，不往旁边错开（久野早久原来被错到过道上坐）
	var village = Villagers.new()
	var seat: Dictionary = village.place("room_restaurant/座位9")
	check(seat.has("at") and village._target("npc.kuno_saku", "room_restaurant/座位9").pos == Vector2(seat.at[0], seat.at[1]), "久野早久坐在座位 9 自己的点上，不错到过道")
	# 未成年没有泡汤格：泡汤照坐椅子画（坐池边泡脚）
	var kid = NpcSprite.new()
	kid.setup("npc.kashiwagi_suzu", Color.WHITE, "", null)
	check(kid._pose_ok() and int(kid._pose_slot("soak")[0]) != 6, "柏木铃没有泡汤格，照坐椅子画")
	kid.free()
	n.queue_free()
	print("Clear farm villager pose: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

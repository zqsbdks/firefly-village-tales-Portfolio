extends Node2D
## 钓鱼在地图上的画面（2026-11-11 钓鱼打磨，从 farm.gd 拆出来；farm 只在钓鱼函数里调这里，不改玩法和结算）：
## - 抛竿：主角甩竿（prop.gd 的钓鱼姿势），“嗖”一声，浮漂沿弧线飞出去，落水溅一朵小水花、一圈涟漪、“扑通”一声；
## - 等鱼：竿尖轻晃，浮漂随水轻浮、鱼线微微下垂；鱼试探时浮漂点一下、一圈小涟漪、轻轻点水声；
## - 咬钩：一大朵水花、浮漂沉下去、鱼线绷直，头顶“！”跳一下，一声急响；
## - 拉进小游戏后主角摆搏鱼姿势，竿随张力弯；
## - 钓上来：鱼从水里蹦出来一片水花（“哗啦”），沿弧线飞到主角手上举过头顶（鱼按图鉴大图缩到约头的 1.5 倍），一圈闪光，头顶写鱼名和尺寸；
##   三星以上的稀有鱼闪光更大，乐句按稀有度换；
## - 跑掉：空钩带一串水珠甩回竿尖，失落的乐句。
## 序列帧见 ui/components/fishing_fx.gd（正式图到之前水花借斗虫的蓝色水滴，涟漪、闪光程序画）。
## 节点放在主角那一层（和主角同一个父节点）、z 比主角高一层，坐标是这一层的世界坐标。
## 贴在水面上的涟漪圈、试探小涟漪画在水面层 surface（图块版地图根节点下“玩家地砖”层前面），桥、码头、崖压在上面
## （2026-11-14 用户看录像：桥面上冒波纹）；水花、浮漂、鱼线照旧画在这一层。
## 2026-11-14 钓鱼手感第三轮（docs/gameplay/钓鱼手感方案.md 4.2）水花换新图：落水 plop、真咬 bite、出水 burst 各 10～12 帧按原大画
## （4 源像素一个世界单位），按这处水的种类染色（farm 给 water_kind，fishing_fx.gd 的 TINTS）；水花柱画在这一层，后几帧（只剩水圈）
## 挪到水面层（surface_from），桥、码头压在上面；每朵水花再程序发射一把水珠（带重力、随机方向，图是 drop_6/9/12），大的落回水面冒个小圈；
## 落点留一圈余波（ripple、ripple_2 涟漪加 foam 泡沫，1 秒多淡掉，画在水面层）。鱼试探改成一圈小涟漪（新 ripple 图缩小）。头顶“！”换画好的 fm_exclaim。

const Catalog = preload("res://runtime/item_catalog.gd")
const Fx = preload("res://ui/components/fishing_fx.gd")
const PX := 4.0            ## 地图特效：4 源像素一个世界单位（按原大画）
const DROP_G := 220.0      ## 水珠的重力（世界单位每秒²）
const EXCLAIM := "res://assets/minigames/fishing/ui/fm_exclaim.png"
const EXCLAIM_SIZE := 14.0 ## 头顶“！”画多宽（世界单位；图 64×64，原大是 16）
const TINTED := ["plop", "bite", "burst", "ripple", "ripple_2", "foam"]  ## 新图（中性水白），按水的种类染色
const FLIGHT := 0.38       ## 浮漂从竿尖飞到落点几秒
const CATCH_FLIGHT := 0.6  ## 鱼从水里飞到手上几秒
const HOLD_TIME := 2.6     ## 举鱼几秒
const LOST_TIME := 0.45    ## 空钩甩回几秒
const FISH_SIZE := 24.0    ## 举起的鱼按长边缩到多大（世界单位；主角头宽约 16）
const RARE_STARS := 3      ## 几星起算稀有（闪光更大）
const LINE := Color(0.96, 0.95, 0.88, 0.6)
const SPARK := Color("fff1a8")
const SPARK_RARE := Color("ffe27a")
const SPARK_PINK := Color("ffc4da")

signal hold_finished
## 收鱼时鱼飞进格子落地的那一刻（farm 弹格子、弹获得卡片）。
signal stashed
signal finished  ## 钓完那段演完（举鱼放下、空钩收回）；随后自己释放

var player: Node2D
var audio: Node
var phase := ""            ## cast 抛竿、float 浮漂在水上、fight 小游戏、catch 鱼飞出水、hold 举鱼、lost 空钩甩回、done 演完
var t := 0.0
var clock := 0.0
var target := Vector2.ZERO
var released := false
var landed := false
var _cast_from := Vector2.ZERO
var snapped := false
var bite := false
var bite_age := 9.0
var nibble_age := 9.0
var fx: Array = []         ## {name, at, age, dur, w, flip, squash}
var rings: Array = []      ## {at, age, dur, r0, r1}
var fish_tex: Texture2D
## 收鱼（2026-11-12 用户定）：举过头顶以后播收鱼四帧，鱼缩小沿弧线飞进它进的那一格；stash_to 是那一格在世界里的位置（farm 给，没给就不播）。
var stash_to := Vector2.INF
var _stash_landed := false
const STASH_FLY := [0.26, 0.9]  ## 鱼从第几秒飞到第几秒（第 2 帧捧到胸前起飞，第 3 帧往身侧一收时落进格子）
## 地图上看得出装了什么（2026-11-12）：装着浮漂类钓具（玉浮漂、羽根浮漂、竹节浮子、桐木浮子）画它自己的浮漂，别的用默认浮漂；
## 竿饰挂在竿梢跟着晃。图是 assets/minigames/fishing/gear/<编号>_map.png（art_work/fishing_minigame_20261112/cut_icons.py --export）。
const GEAR_DIR := "res://assets/minigames/fishing/gear/"
var float_tex: Texture2D
var charm_tex: Texture2D
var back: Node2D  ## 挂在主角节点下、画在主角身后的一层（举鱼的闪光圈），坐标以主角脚底为原点
## 水面层：不是图块版地图（找不到“玩家地砖”层）时为空，涟漪照旧画在这一层。
var surface: Node2D
const SURFACE_FX := ["ripple", "ripple_2", "foam", "nibble"]  ## 贴着水面的序列帧（整段画在水面层）
var fish_label := ""
var stars := 1
var water_kind := ""       ## 这处水的种类（farm 给，World.fishing_scene_near：pond、river、sea……），水花按它染色
var drops: Array = []      ## 程序发射的水珠（fishing_fx.gd 的 emit_drops）
var _rng := RandomNumberGenerator.new()
static var _fish_cache := {}
static var _exclaim_tex: Texture2D = null


func setup(hero: Node2D, sound: Node) -> void:
	player = hero
	audio = sound
	z_index = hero.z_index + 1
	top_level = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # 序列帧按显示大小缩着画，线性取色不起锯齿
	back = Node2D.new()
	back.show_behind_parent = true  # 在主角身后、地面之上（z 调低会被地面盖住）
	back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	back.draw.connect(_draw_back)
	hero.add_child(back)
	var holder: Node = hero.get_parent()
	var map: Node = holder.get_parent() if holder != null else null
	var before: Node = map.get_node_or_null("玩家地砖") if map != null else null
	if before != null and holder is Node2D:
		surface = Node2D.new()
		surface.name = "钓鱼_水面"
		surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		surface.transform = (holder as Node2D).transform  # 和主角那一层同一套坐标
		surface.draw.connect(_draw_surface)
		map.add_child(surface)
		map.move_child(surface, before.get_index())


func _sfx(id: String, db: float = 0.0) -> void:
	if audio != null and is_instance_valid(audio): audio.sfx(id, db)


func _tip() -> Vector2:
	return player.position + player.rod_tip()


## 抛竿：at 是浮漂要落的水面位置。
func cast(at: Vector2) -> void:
	target = at
	phase = "cast"
	t = 0.0
	released = false
	landed = false
	bite = false
	player.set_fish_pose("cast")
	_sfx("fish_cast")


func is_floating() -> bool:
	return phase == "float"


func holding() -> bool:
	return phase in ["catch", "hold"]


## 鱼试探浮漂一下。
func nibble() -> void:
	if not landed: return
	nibble_age = 0.0
	if Fx.own("ripple"): _spawn("ripple", target + Vector2(0, 1), Fx.native_width("ripple", PX) * 0.4, 0.7)  # 一圈小涟漪（新图缩小）
	elif Fx.has("nibble"): _spawn("nibble", target + Vector2(0, 1), 15.0, 0.7)
	else: rings.append({"at": target + Vector2(0, 1), "age": 0.0, "dur": 0.6, "r0": 2.0, "r1": 7.0})
	_sfx("fish_nibble", -2.0)


## 咬钩了。
func set_bite(on: bool) -> void:
	if on == bite: return
	bite = on
	if not on: return
	bite_age = 0.0
	var at := target + Vector2(0, 1.5)
	_spawn("bite", at, _w("bite", 26.0), 0.9, false, 0.85, 0.0, 0.67)
	_splash_drops(at, 6, [6, 9], [5.0, 11.0], 14.0)
	_aftermath(at, 0.6, "ripple_2", 0.9)
	_sfx("fish_bite")
	_sfx("fish_thud")  # 2026-11-14 钓鱼手感：真咬叠一声低沉的“咚”，和试探的轻点水分得开


## 拉竿进小游戏。
func hook() -> void:
	phase = "fight"
	t = 0.0
	bite = false
	player.set_fish_pose("hook")


## 小游戏里每帧：张力 0～1 决定竿子弯多少。
func fight(tension: float) -> void:
	if phase != "fight": return
	if player.fish_pose == "hook" and player.fish_time < 0.2: return
	player.set_fish_pose("fight", tension)


## 钓上来了：species 是鱼的编号（不是鱼时为杂物编号），icon 是背包图标（没有图鉴大图时用），name、size_cm 写在头顶。
func caught(species: String, name: String, size_cm: int, icon: Texture2D) -> void:
	var item := Catalog.item(species)
	stars = int(item.get("fish", {}).get("stars", 1)) if item.get("cls", "") == "fish" else 0
	fish_tex = _big_fish(species, item)
	if fish_tex == null: fish_tex = icon
	fish_label = preload("res://runtime/localization.gd").t("ui.fishing.size_label", {"name": name, "size": size_cm}) if size_cm > 0 else name
	phase = "catch"
	t = 0.0
	player.set_fish_pose("lift")
	var at := target + Vector2(0, 2)
	_spawn("burst", at, _w("burst", 32.0), 0.95, false, 0.9, 0.0, 0.75)
	_splash_drops(at, 10, [6, 9, 12], [8.0, 18.0], 20.0)
	_aftermath(at, 0.7, "ripple_2", 1.0)
	_sfx("fish_out")
	if audio != null and is_instance_valid(audio):
		audio.jingle("catch_junk" if stars == 0 else ("catch_epic" if stars >= 4 else ("catch_rare" if stars >= RARE_STARS else "catch_ok")))


## 鱼跑了、或者还没咬钩就收竿（early 为真时不放失落乐句）；broken 是鱼线断了（“嘣”一声，断线头弹回来）。
func escaped(early: bool = false, broken: bool = false) -> void:
	phase = "lost"
	t = 0.0
	bite = false
	snapped = broken
	player.set_fish_pose("hook")
	_splash_drops(target + Vector2(0, 1), 4, [6], [3.0, 7.0], 9.0)
	_ripple(target + Vector2(0, 1), _w("ripple", 20.0) * 0.6, 0.8)
	_sfx("fish_snap" if broken else "fish_whip")
	if not early and audio != null and is_instance_valid(audio): audio.jingle("catch_fail")


## 鱼的图鉴大图（正侧面）先缩成 128 宽的清楚小图；不是鱼、没有大图时为空。
static func _big_fish(species: String, item: Dictionary) -> Texture2D:
	if _fish_cache.has(species): return _fish_cache[species]
	var tex: Texture2D = null
	var path := "res://" + str(item.get("codex", "")) if str(item.get("codex", "")) != "" else ""
	if path != "" and ResourceLoader.exists(path):
		var src: Texture2D = load(path)
		var img := src.get_image() if src != null else null
		if img != null and not img.is_empty():
			if img.is_compressed(): img.decompress()
			var used := img.get_used_rect()
			if used.has_area(): img = img.get_region(used)
			var w := 128
			img.resize(w, maxi(1, roundi(float(img.get_height()) * w / img.get_width())), Image.INTERPOLATE_LANCZOS)
			tex = ImageTexture.create_from_image(img)
	_fish_cache[species] = tex
	return tex


## 放一段序列帧：w 是画多宽（世界单位）；squash 只给借来的斗虫水滴用（那套是从正上方看的，压扁一点贴水面），正式图不压。
## surface_from：放到这一段的几成以后挪到水面层画（水花柱落下去只剩水圈的那几帧，桥、码头压在上面）；贴水面的（SURFACE_FX）整段都在水面层。
func _spawn(name: String, at: Vector2, w: float, dur: float, flip: bool = false, squash: float = 1.0, delay: float = 0.0, surface_from: float = 2.0) -> void:
	if not Fx.has(name): return
	fx.append({"name": name, "at": at, "age": -delay, "dur": dur, "w": w, "flip": flip, "squash": 1.0 if Fx.own(name) else squash,
		"surface": 0.0 if name in SURFACE_FX else surface_from})


## 画多宽：有新图按原大（4 源像素一个世界单位），借来的水滴照原来的宽。
func _w(name: String, fallback: float) -> float:
	return Fx.native_width(name, PX) if Fx.own(name) else fallback


## 一圈水面涟漪：有正式图放序列帧（w 是最大时多宽），没有用程序画的扁椭圆。
func _ripple(at: Vector2, w: float, dur: float, delay: float = 0.0, name: String = "ripple") -> void:
	if Fx.own(name): _spawn(name, at, w, dur, false, 1.0, delay)
	elif Fx.own("ripple"): _spawn("ripple", at, w, dur, false, 1.0, delay)
	else: rings.append({"at": at, "age": -delay, "dur": dur, "r0": w * 0.12, "r1": w * 0.48})


## 落点的余波（方案 4.2）：水花落下去以后留一圈涟漪慢慢张开、一小片泡沫，1 秒多淡掉；都画在水面层（桥、码头压在上面）。
func _aftermath(at: Vector2, delay: float, ring: String, scale_by: float) -> void:
	_ripple(at, _w(ring, 34.0) * scale_by, 1.2, delay, ring)
	if Fx.own("foam"): _spawn("foam", at, Fx.native_width("foam", PX) * scale_by, 1.1, false, 1.0, delay)


## 一把水珠（世界单位）：n 颗，sizes 挑哪几种（drop_6/9/12），up 往上蹦多高，side 往旁边飞多快。
func _splash_drops(at: Vector2, n: int, sizes: Array, up: Array, side: float) -> void:
	if not Fx.own("drop_%d" % int(sizes[0])): return
	Fx.emit_drops(drops, _rng, at, {"n": n, "sizes": sizes, "up": up, "side": side, "depth": 0.4, "gravity": DROP_G, "spread": 2.0})


## 浮漂此刻在哪：飞行中沿弧线，落水后随水轻浮、试探时点一下、咬钩时沉下去。
func bobber_at() -> Vector2:
	if phase == "cast":
		if not released: return _tip()
		var u := clampf((t - player.CAST_RELEASE) / FLIGHT, 0.0, 1.0)
		var from := _cast_from
		return from.lerp(target, u) + Vector2(0, -sin(u * PI) * 16.0)
	var p := target + Vector2(0, sin(clock * 2.6) * 0.5)
	if nibble_age < 0.35: p.y += sin(nibble_age / 0.35 * PI) * 1.6
	if bite: p.y += 2.5 + sin(clock * 20.0) * 0.6
	return p


func _process(delta: float) -> void:
	clock += delta
	t += delta
	nibble_age += delta
	bite_age += delta
	if player == null or not is_instance_valid(player): return
	if player.fish_pose != "":
		player.fish_time += delta
		player.queue_redraw()
	match phase:
		"cast":
			if not released and player.fish_time >= player.CAST_RELEASE:
				released = true
				_cast_from = _tip()
			if released and not landed and t - player.CAST_RELEASE >= FLIGHT:
				landed = true
				var at := target + Vector2(0, 1)
				_spawn("plop", at, _w("plop", 17.0), 0.75, false, 0.8, 0.0, 0.7)
				_splash_drops(at, 4, [6], [4.0, 8.0], 10.0)
				_aftermath(at, 0.45, "ripple", 0.75)
				_sfx("fish_plop")
			if landed and player.fish_time >= player.CAST_TIME:
				phase = "float"
				player.set_fish_pose("wait")
		"catch":
			if t >= CATCH_FLIGHT:
				phase = "hold"
				t = 0.0
				player.set_fish_pose("")
				player.overhead = fish_tex
				player.overhead_size = FISH_SIZE
				player.hold_low = true  # 捧在手里看，不举过头顶（2026-11-13 用户）
		"hold":
			player.update_hold_low_frame(t)
			if t >= HOLD_TIME:
				if stash_to != Vector2.INF and player.hero.has("stash"): _begin_stash()
				else: _end_hold()
		"stash":
			if not _stash_landed and t >= STASH_FLY[1]:
				_stash_landed = true
				stashed.emit()
			if t >= player.STASH_FRAME * 4.0 + 0.15:
				player.set_fish_pose("")
				_end_hold()
		"lost":
			if t >= LOST_TIME:
				player.set_fish_pose("")
				_done()
	for f in fx: f.age += delta
	fx = fx.filter(func(f): return f.age < f.dur)
	# 水珠落回水面：大的冒一个小圈（同屏最多十来个特效，多了不冒）
	for d in Fx.step_drops(drops, delta):
		if int(d.size) >= 9 and fx.size() < 14: _spawn("ripple", d.p, Fx.native_width("ripple", PX) * 0.18, 0.5)
	for r in rings: r.age += delta
	rings = rings.filter(func(r): return r.age < r.dur)
	queue_redraw()
	if is_instance_valid(back): back.queue_redraw()
	if is_instance_valid(surface): surface.queue_redraw()


## 举完鱼开始收鱼：头顶的鱼交给这一层画（从胸前飞出去），主角播收鱼四帧。
func _begin_stash() -> void:
	phase = "stash"
	t = 0.0
	_stash_landed = false
	player.overhead = null
	player.overhead_size = player.OVERHEAD_SIZE; player.hold_low = false
	player.set_fish_pose("stash")


## 举鱼结束：主角放下，交还头顶的东西给 farm。
func _end_hold() -> void:
	player.overhead = null
	player.overhead_size = player.OVERHEAD_SIZE; player.hold_low = false
	player.queue_redraw()
	hold_finished.emit()
	_done()


func _exit_tree() -> void:
	if is_instance_valid(back): back.queue_free()
	if is_instance_valid(surface): surface.queue_free()


func _done() -> void:
	if phase == "done": return
	phase = "done"
	finished.emit()
	queue_free()


## 收起来（关掉钓鱼、换图、开新档）：举着的鱼也放下。
func stop() -> void:
	if phase in ["catch", "hold"]: _end_hold()
	if player != null and is_instance_valid(player): player.set_fish_pose("")


## 水面层：涟漪圈和贴水面的序列帧。
func _draw_surface() -> void:
	if player == null or not is_instance_valid(player): return
	_draw_on_water(surface)


func _draw_on_water(ci: CanvasItem) -> void:
	var tint := Fx.tint(water_kind)
	for r in rings:
		if r.age < 0.0: continue
		var u: float = r.age / r.dur
		Fx.ring(ci, r.at, lerpf(r.r0, r.r1, u), 0.7 * (1.0 - u))
	for f in fx:
		if f.age < 0.0 or f.age / f.dur < f.surface: continue
		_fx_frame(ci, f, tint)


## 一段序列帧的这一刻：后两成淡掉；新图按水的种类染色。
func _fx_frame(ci: CanvasItem, f: Dictionary, tint: Color) -> void:
	var u: float = f.age / f.dur
	Fx.draw(ci, f.name, f.at, f.w, u, f.flip, 1.0 - maxf(0.0, u - 0.8) / 0.2, f.squash, tint if f.name in TINTED else Color.WHITE)


func _draw() -> void:
	if player == null or not is_instance_valid(player): return
	if not is_instance_valid(surface): _draw_on_water(self)
	var tint := Fx.tint(water_kind)
	for f in fx:
		if f.age < 0.0 or f.age / f.dur >= f.surface: continue  # 贴水面的那几帧归水面层（没有水面层时上面 _draw_on_water 已画）
		_fx_frame(self, f, tint)
	Fx.draw_drops(self, drops, PX, tint)
	match phase:
		"cast", "float", "fight":
			if phase == "fight": return
			var tip := _tip()
			_charm(tip)
			var b := bobber_at()
			if phase == "cast" and not released: return
			var sag := 0.0 if bite or phase == "cast" else 5.0 + sin(clock * 1.7) * 1.0
			_line(tip, b, sag)
			_bobber(b)
			if bite: _exclaim()
		"lost":
			var u := clampf(t / LOST_TIME, 0.0, 1.0)
			var tip := _tip()
			if snapped:
				# 断线：竿尖剩一小段线软软地垂下来、晃两下
				var pts := PackedVector2Array()
				for i in 7:
					var k := i / 6.0
					pts.append(tip + Vector2(sin(k * 4.0 + clock * 9.0) * 1.5 * k * (1.0 - u * 0.5), k * 9.0 * minf(1.0, u * 3.0 + 0.3)))
				draw_polyline(pts, Color(0.97, 0.96, 0.9, 0.85), 0.55, true)
				return
			var hook := target.lerp(tip, u * u) + Vector2(0, -sin(u * PI) * 14.0)
			_line(tip, hook, 0.0)
			draw_arc(hook + Vector2(0, -1), 1.3, 0.2, PI + 0.6, 8, Color("c9ced4"), 0.6, true)
		"catch":
			var u := clampf(t / CATCH_FLIGHT, 0.0, 1.0)
			var head := player.position + Vector2(0, -36)
			var at := target.lerp(head, u) + Vector2(0, -sin(u * PI) * 22.0)
			_line(_tip(), at, 0.0)
			_fish(at, lerpf(0.55, 1.0, u), (1.0 - u) * 2.2 * (1.0 if target.x < player.position.x else -1.0))
		"hold":
			_hold_fx()
		"stash":
			# 第 1 帧鱼还在头顶，第 2 帧捧到胸前就飞出去：缩小、沿弧线落进格子
			var head: Vector2 = player.position + player.overhead_center()
			if t < STASH_FLY[0]: _fish(head + Vector2(0, (t / STASH_FLY[0]) * 10.0), 1.0, 0.0)
			elif t < STASH_FLY[1]:
				var u := (t - STASH_FLY[0]) / (STASH_FLY[1] - STASH_FLY[0])
				var from: Vector2 = head + Vector2(0, 10.0)
				var at: Vector2 = from.lerp(stash_to, u * u) + Vector2(0, -sin(u * PI) * 12.0)
				_fish(at, lerpf(0.8, 0.35, u), u * 1.4)


func _line(a: Vector2, b: Vector2, sag: float) -> void:
	var pts := PackedVector2Array()
	var mid := (a + b) * 0.5 + Vector2(0, sag)
	for i in 13:
		var u := i / 12.0
		pts.append((1 - u) * (1 - u) * a + 2 * (1 - u) * u * mid + u * u * b)
	# 2026-11-12 用户：鱼线不要程序画——贴画好的鱼线图（和全屏画面同一张），约 1.5 屏幕像素宽
	Fx.draw_line(self, pts, "slack", 0.8, 0.95)


## 这一竿装着什么（farm.gd 抛竿时给）：tackle、charm 是物品编号，没装为 ""。
func set_gear(tackle: String, charm: String) -> void:
	var own := GEAR_DIR + "%s_map.png" % tackle
	var plain := GEAR_DIR + "default_float_map.png"
	float_tex = load(own) if tackle != "" and ResourceLoader.exists(own) else (load(plain) if ResourceLoader.exists(plain) else null)
	var hang := GEAR_DIR + "%s_map.png" % charm  # 竿饰地图样子（11-12 第三批按地图大小 16×24 直接画，粗线大色块；原来 8×12 放大会糊）
	charm_tex = load(hang) if charm != "" and ResourceLoader.exists(hang) else null
	queue_redraw()


## 竿饰挂在竿梢：挂点在图的顶边正中，等鱼时轻轻晃，抛竿时甩一下，咬钩时抖。
func _charm(tip: Vector2) -> void:
	if charm_tex == null: return
	var size := charm_tex.get_size() * (7.5 / 24.0)  # 16×24 的图画成约 5×7.5 世界单位（放大 2 倍的镜头下约 16×24 屏幕像素以上）
	var swing := 0.0  # 等鱼时竿饰不晃（用户 2026-11-12：等鱼时人和竿不动，只有浮漂动）；抛竿甩一下、咬钩抖照旧
	if phase == "cast": swing += sin(t * 18.0) * 0.7 * maxf(0.0, 1.0 - t / 0.8)
	if bite: swing += sin(clock * 14.0) * 0.35
	draw_set_transform(tip, swing, Vector2.ONE)
	draw_texture_rect(charm_tex, Rect2(Vector2(-size.x * 0.5, 0.0), size), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _bobber(p: Vector2) -> void:
	if float_tex != null:
		# 浮漂图下面一截在水里：平时露出六成五，咬钩沉下去只露三成
		var size := float_tex.get_size() / 4.0
		var show := 0.3 if bite else 0.65
		draw_circle(p + Vector2(0, 0.6), 2.1, Color(0.1, 0.25, 0.3, 0.25))
		draw_texture_rect_region(float_tex, Rect2(p - Vector2(size.x * 0.5, size.y * show), Vector2(size.x, size.y * show)), Rect2(Vector2.ZERO, Vector2(float_tex.get_width(), float_tex.get_height() * show)))
		return
	if bite:
		# 沉下去：只露一点红顶，周围水翻着
		draw_circle(p + Vector2(0, -0.6), 1.1, Color("d0412f"))
		return
	draw_circle(p + Vector2(0, 0.6), 2.1, Color(0.1, 0.25, 0.3, 0.25))
	draw_circle(p, 2.0, Color("efe8d6"))
	draw_circle(p + Vector2(0, -0.9), 1.5, Color("d0412f"))
	draw_line(p + Vector2(0, -2.2), p + Vector2(0, -4.0), Color("3a2a1e"), 0.5)


## 头顶的“！”：咬钩那一下跳起来、放大再落回。2026-11-14 换画好的 fm_exclaim（画面里不写字），没有图时照旧用字。
func _exclaim() -> void:
	var a := bite_age
	var jump := -absf(sin(a * 11.0)) * 5.0 * exp(-a * 2.5)
	var s := 1.0 + 0.7 * exp(-a * 7.0)
	var at := player.position + Vector2(0, -40 + jump)
	var tex := exclaim_texture()
	if tex != null:
		var size := Vector2(EXCLAIM_SIZE, EXCLAIM_SIZE * tex.get_height() / maxf(1.0, tex.get_width())) * s
		draw_texture_rect(tex, Rect2(at - size * 0.5, size), false)
		return
	_text_at(at, "！", 44.0 * s, Color("ffde3a"), Color("6b3a10"), true)


static func exclaim_texture() -> Texture2D:
	if _exclaim_tex == null and ResourceLoader.exists(EXCLAIM): _exclaim_tex = load(EXCLAIM)
	return _exclaim_tex


## 写字：先按 4 倍大小排字再缩回来，镜头放大时字也清楚。
func _text_at(center: Vector2, text: String, size: float, color: Color, outline: Color, bold: bool = false) -> void:
	var font := ThemeDB.fallback_font
	var fs := int(size)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_set_transform(center, 0.0, Vector2(0.25, 0.25))
	var at := Vector2(-w * 0.5, fs * 0.35)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10 if bold else 8, outline)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	draw_set_transform(Vector2.ZERO)


func _fish(at: Vector2, scale_by: float, rot: float) -> void:
	if fish_tex == null: return
	var native := fish_tex.get_size()
	var size := native * (FISH_SIZE * scale_by / maxf(1.0, maxf(native.x, native.y)))
	draw_set_transform(at, rot, Vector2.ONE)
	draw_texture_rect(fish_tex, Rect2(-size * 0.5, size), false)
	draw_set_transform(Vector2.ZERO)


## 举起的鱼中心（这一层的世界坐标）：闪光圈围着它，鱼名写在它上面。
func _held_center() -> Vector2:
	return player.position + player.overhead_center()


## 举鱼的闪光圈：画在主角身后那一层（back，z 比主角低），下半圈被头挡住，不压在脸上；稀有鱼更大、带光芒和粉色星。
func _draw_back() -> void:
	if phase != "hold" or player == null or not is_instance_valid(player): return
	var center: Vector2 = player.overhead_center()
	var rare := stars >= RARE_STARS
	var grow := minf(1.0, t / 0.25)
	var fade := 1.0 - maxf(0.0, (t - HOLD_TIME + 0.4) / 0.4)
	var name := "sparkle_rare" if rare else "sparkle"
	if Fx.own(name):
		# 正式图 6 帧：前 0.3 秒放出来（第 1～3 帧），中间第 3、4 帧来回闪，最后 0.45 秒收掉（第 4～6 帧）
		var f := 2 if fmod(t - 0.3, 0.36) < 0.18 else 3
		if t < 0.3: f = int(t / 0.3 * 3.0)
		elif t > HOLD_TIME - 0.45: f = 3 + mini(2, int((t - HOLD_TIME + 0.45) / 0.45 * 3.0))
		Fx.draw(back, name, center, (58.0 if rare else 48.0), (f + 0.5) / 6.0, false, 1.0, 0.85)
		return
	var radius := (19.0 if rare else 15.0) * grow
	if rare:
		for i in 8:
			var a := clock * 0.6 + TAU * i / 8.0
			var len := 7.0 + sin(clock * 5.0 + i) * 2.0
			var p := center + Vector2(cos(a), sin(a)) * (radius - 2.0)
			back.draw_line(p, p + Vector2(cos(a), sin(a)) * len * grow, Color(SPARK_RARE, 0.85 * fade), 1.2, true)
	var count := 10 if rare else 8
	for i in count:
		var a := -clock * (0.9 if rare else 0.7) + TAU * i / count
		var r := radius + sin(clock * 6.0 + i * 1.7) * 1.5
		var twinkle := 0.6 + 0.4 * sin(clock * 9.0 + i * 2.3)
		var col := SPARK_PINK if rare and i % 3 == 1 else (SPARK_RARE if rare else SPARK)
		Fx.star(back, center + Vector2(cos(a), sin(a)) * r, (2.6 if rare else 2.0) * twinkle * grow, Color(col, fade), clock * 2.0 + i)
		Fx.star(back, center + Vector2(cos(a), sin(a)) * r, (1.1 if rare else 0.8) * twinkle * grow, Color(1, 1, 1, fade), clock * 2.0 + i)


## 举鱼时头顶写鱼名、尺寸和星级（画在最上面）。
func _hold_fx() -> void:
	if fish_label == "": return
	var center := _held_center()
	var rare := stars >= RARE_STARS
	var fade := 1.0 - maxf(0.0, (t - HOLD_TIME + 0.4) / 0.4)
	var stars_text := "★".repeat(clampi(stars, 0, 5)) if stars > 0 else ""
	var ring := (58.0 if rare else 48.0) * 0.85 * 0.5  # 闪光圈竖向半径（同 _draw_back），字写在圈顶上面
	_text_at(center + Vector2(0, -ring - 6.5), fish_label, 30.0, Color("fff6dc", fade), Color(Color("3b2a1a"), fade))
	if stars_text != "": _text_at(center + Vector2(0, -ring - 0.5), stars_text, 22.0, Color(SPARK_RARE if rare else Color("f7e9b8"), fade), Color(Color("6b3a10"), fade))

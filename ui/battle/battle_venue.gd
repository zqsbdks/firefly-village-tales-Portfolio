extends Node2D
## 斗虫场地（2026-11-09《斗虫场景与特效》第一节）：开打切到全屏近景，从上往下看进斗盆。规则都一样，只换画面。
## 画面用整张擂台图（见下面 ARENA_*）；连 arena.png 都没有时画下面的色块背景和斗盆（不是正式素材）。
## 2026-11-11 换成擂台图后，旧的 <场地>_bg.png、<场地>_bowl.png、trial_runes.png 和观众图都删了（主管定）。
##   hall 斗虫馆：木斗盆台，观众席坐着村民，墙上挂段位榜
##   spar 村民切磋：竹斗盆就地摆在当时所在的地方，背景是那里的地面（ground：plaza 广场、river 河边、field 田埂、grass 草地、forest 林地、sand 沙地）
##   festival 斗虫大会：节日赛台，挂彩旗，满场观众
##   trial 试炼之窟：古斗虫台，石刻纹路会发光，四周是洞穴
##   practice 练习赛：自己家里的斗盆

const KINDS := ["hall", "spar", "festival", "trial", "practice", "tower_lacquer", "tower_stone", "tower_master"]
const UiSkin = preload("res://ui/components/ui_skin.gd")
## 斗虫塔的楼层（用户 2026-11-13）：2～4 层木板间用斗虫馆原来的擂台（hall），5～7 层漆间、8～9 层石庭间、10 层名人战各有擂台图
## （tower_<种>_arena.png，出图提示词 art_work/battle_tower_20261113）；图没到时照用 hall 的擂台图。
static func tower_kind(floor: int) -> String:
	if floor >= 10: return "tower_master"
	if floor >= 8: return "tower_stone"
	if floor >= 5: return "tower_lacquer"
	return "hall"
const GROUNDS := ["plaza", "river", "field", "grass", "forest", "sand"]
const ART_DIR := "res://assets/minigames/battle/venues/"
## 各场合的斗虫曲（声音管理器的编号）。2026-11-11 用户嫌斗虫 BGM “太平淡了，没有那种对决的紧张感”，要按情况换曲，重写成
## tools/audio/synth/songs_battle.mjs 的 bt_*：斗虫馆 bt_hall，大会 bt_fest（决赛 bt_final），试炼之窟 bt_cave，
## 村民切磋按地面分田园（广场、田埂、草地）bt_field、水边（河边、沙滩）bt_water、林地 bt_forest；远古虫和强敌 bt_boss；
## 练习赛照旧 battle_prac。曲子不随血量变；体力低于三成响红血警报 al_<场地>（alarm_profile）。
const MUSIC := {"hall": "bt_hall", "spar": "bt_field", "festival": "bt_fest", "trial": "bt_cave", "practice": "battle_prac",
	"tower_lacquer": "bt_hall", "tower_stone": "bt_hall", "tower_master": "bt_final"}
const SPAR_MUSIC := {"plaza": "bt_field", "field": "bt_field", "grass": "bt_field", "river": "bt_water", "sand": "bt_water", "forest": "bt_forest"}
## 观众：哪些场地有、有多少。用户 2026-11-11 定所有斗虫场地都不要观众（“为什么会有观众啊？把观众不要了吧”），表空着；
## 观众图已删，画观众的色块代码先留着。
const CROWD := {}

## 整张擂台图（用户 2026-11-11 定）：照 11-09 上午那版，大树桩加麻绳圈的擂台图铺满画面，绳圈以内是打斗区，没有斗盆、没有观众。
## 每种场地有自己的擂台图 <场地>_arena.png（村民切磋是 spar_<地面>_arena.png，2026-11-11 十张都接上了），
## 绳圈内沿写在 arenas.json（art_work/battle_art_20261110/process.py 量的）；没有图或没量的场地用 arena.png。
const ARENA_DEFAULT := "res://assets/minigames/battle/arena.png"
## 擂台图上绳圈内沿：中心、横向半径、竖向半径（源像素）。arena.png 的中心和竖向半径沿用 activity_canvas.gd，横向半径按图量。
const ARENA_RING_DEFAULT := {"center": [835, 425], "rx": 436.0, "ry": 365.0}
const ARENA_FLOOR := 0.96 ## 打斗区边界在绳圈内沿往里一点（留出麻绳的粗细）
## 取景照 11-09 上午那版（用户 2026-11-11：“场地太小了……还是之前的比例比较好”）：擂台图放大裁切，绳圈内沿的竖向直径约占画面高度的 0.98，
## 上下的麻绳可以稍微出画；绳圈中心放在画面正中，四角只露一点地面和旗子。整张缩进画面那版圈只有约 610 像素宽，太小。
const ARENA_FILL := 0.49

var kind := "hall"
var ground := "plaza"
var floor_k := 0.83 ## 打斗区半径占 radius 的几成：斗盆是盆底平面（0.83），擂台图是绳圈内沿往里一点
var aspect := 1.0 ## 打斗区横向比竖向宽多少（擂台图的绳圈是椭圆）
var _arena: Texture2D
var _arena_rect := Rect2()
var view := Vector2(1280, 720)
var center := Vector2(640, 360)
var radius := 300.0 ## 斗盆内沿（虫子能走到的地方）在屏幕上的半径
var _clock := 0.0
var _cheer := 0.0 ## 观众欢呼（站起来跳）剩余时间
var _sigh := 0.0 ## 观众叹气（低头）剩余时间
var _crowd: Array = [] ## {p, hair, shirt, phase}
var _font: Font


func setup(venue_kind: String, ground_kind: String = "", view_size: Vector2 = Vector2.ZERO, bowl_center: Vector2 = Vector2.ZERO, bowl_radius: float = 0.0) -> void:
	kind = venue_kind if venue_kind in KINDS else "hall"
	ground = ground_kind if ground_kind in GROUNDS else "plaza"
	if view_size != Vector2.ZERO: view = view_size
	center = bowl_center if bowl_center != Vector2.ZERO else view * 0.5
	if bowl_radius > 0.0: radius = bowl_radius
	var tag := kind if kind != "spar" else "spar_" + ground
	_font = UiSkin.packed_font()
	_setup_arena(tag + "_arena")
	_make_crowd()
	queue_redraw()


## 有擂台图就铺满画面（保持比例、盖满），斗盆中心和半径改成绳圈的。
func _setup_arena(tag: String) -> void:
	var ring: Dictionary = ARENA_RING_DEFAULT
	_arena = _load(ART_DIR + tag + ".png")
	if _arena == null and kind.begins_with("tower_"): _arena = _load(ART_DIR + "hall_arena.png") # 塔的擂台图没到：照用斗虫馆的
	if _arena != null:
		var rings = JSON.parse_string(FileAccess.get_file_as_string(ART_DIR + "arenas.json")) if FileAccess.file_exists(ART_DIR + "arenas.json") else null
		if rings is Dictionary and rings.has(tag): ring = rings[tag]
		else: _arena = null
	if _arena == null: _arena = _load(ARENA_DEFAULT)
	if _arena == null:
		floor_k = 0.83; aspect = 1.0
		return
	var img := _arena.get_size()
	var ring_c := Vector2(float(ring.center[0]), float(ring.center[1]))
	var s := maxf(maxf(view.x / img.x, view.y / img.y), ARENA_FILL * view.y / float(ring.ry))
	# 绳圈中心对准画面中心，图要盖满画面（边上露出来就往回挪）。
	var at := (view * 0.5 - ring_c * s).clamp(view - img * s, Vector2.ZERO)
	_arena_rect = Rect2(at, img * s)
	center = at + ring_c * s
	radius = float(ring.ry) * s
	aspect = float(ring.rx) / float(ring.ry)
	floor_k = ARENA_FLOOR


func has_arena() -> bool: return _arena != null


## tier：final 大会决赛、boss 远古虫或强敌（接入方按对局给），其余按场地和地面。
func music(tier: String = "") -> String:
	if tier == "boss": return "bt_boss"
	if tier == "final" and kind == "festival": return "bt_final"
	if kind == "spar": return SPAR_MUSIC.get(ground, "bt_field")
	return MUSIC.get(kind, "bt_hall")
## 警报音色名：塔的三个专属编排（漆、石、师）用自己的，其余跟曲子走。
func alarm_profile(tier: String = "") -> String:
	if kind.begins_with("tower_") and tier != "boss": return kind.trim_prefix("tower_")
	var m := music(tier)
	return "prac" if m == "battle_prac" else m.trim_prefix("bt_")
func has_crowd() -> bool: return CROWD.has(kind)
func cheer() -> void: _cheer = 1.4; _sigh = 0.0
func sigh() -> void: _sigh = 1.2; _cheer = 0.0


func advance(dt: float) -> void:
	_clock += dt
	_cheer = maxf(0.0, _cheer - dt)
	_sigh = maxf(0.0, _sigh - dt)
	if kind in ["trial", "hall", "festival"] or _cheer > 0.0 or _sigh > 0.0: queue_redraw()


static func _load(path: String) -> Texture2D:
	if ResourceLoader.exists(path): return load(path)
	# 刚放进来还没导入的图（录像、截图工具里）直接读文件；导出的游戏里图都导入过，走上面那条。
	if FileAccess.file_exists(path): return ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path)))
	return null


func _make_crowd() -> void:
	_crowd.clear()
	var n: int = CROWD.get(kind, 0)
	var rng := RandomNumberGenerator.new(); rng.seed = hash(kind)
	var hairs := [Color("2b2420"), Color("4a3426"), Color("6b4a2a"), Color("8a8a8a"), Color("c9c2b0"), Color("3a2c4a")]
	var shirts := [Color("b8524a"), Color("4a6fa5"), Color("6f9a5a"), Color("d8b25a"), Color("8a5aa5"), Color("e8e0d0"), Color("5a8a8a")]
	for k in n:
		var p := Vector2.ZERO
		if kind == "hall":
			# 两侧长凳各两排。
			var left := k % 2 == 0
			var row := (k >> 1) % 2
			var col := k >> 2
			# 坐在背景图里那两条长凳上（凳子中心约在画面宽的 16.5%、82.5% 处，2026-11-10 按出图调）。
			p = Vector2((0.14 + row * 0.05) if left else (0.86 - row * 0.05), 0.2 + col * 0.13) * view
		else:
			# 大会：围着赛台一圈，上下两排。
			var a := TAU * k / n + rng.randf_range(-0.04, 0.04)
			var ring := 1.0 if k % 2 == 0 else 1.18
			p = center + Vector2(cos(a) * view.x * 0.46 * ring, sin(a) * view.y * 0.47 * ring)
		_crowd.append({"p": p, "hair": hairs[rng.randi() % hairs.size()], "shirt": shirts[rng.randi() % shirts.size()], "phase": rng.randf() * TAU, "look": 1 + rng.randi() % 8})


func _draw() -> void:
	if _arena != null:
		draw_texture_rect(_arena, _arena_rect, false)
		return
	match kind:
		"hall": _hall_bg()
		"spar": _spar_bg()
		"festival": _festival_bg()
		"trial": _trial_bg()
		_: _practice_bg()
	if not _crowd.is_empty(): _draw_crowd()
	_draw_bowl()


# ---------- 背景（色块占位） ----------

func _hall_bg() -> void:
	draw_rect(Rect2(Vector2(-60, -60), view + Vector2(120, 120)), Color("8a6440"))
	var plank := view.y / 14.0
	for k in 15:
		var y := k * plank
		draw_line(Vector2(0, y), Vector2(view.x, y), Color("6e4e30"), 2.0)
		for j in 4: draw_line(Vector2(fmod(k * 173.0 + j * 331.0, view.x), y), Vector2(fmod(k * 173.0 + j * 331.0, view.x), y + plank), Color("6e4e30"), 1.5)
	# 墙和段位榜（上方）。
	draw_rect(Rect2(0, 0, view.x, view.y * 0.13), Color("d8c8a4"))
	draw_rect(Rect2(0, view.y * 0.13 - 6, view.x, 6), Color("5a3e26"))
	var board := Rect2(view.x * 0.36, view.y * 0.012, view.x * 0.28, view.y * 0.1)
	draw_rect(board, Color("3c2a1c")); draw_rect(board.grow(-4), Color("f1e6c8"))
	for k in 10:
		var tag := Rect2(board.position + Vector2(10 + k * (board.size.x - 20) / 10.0, 22), Vector2((board.size.x - 20) / 10.0 - 6, board.size.y - 30))
		draw_rect(tag, Color("fffaf0") if k != 4 else Color("f6d36a"))
		draw_line(tag.position + Vector2(tag.size.x * 0.5, 6), tag.position + Vector2(tag.size.x * 0.5, tag.size.y - 6), Color("3c2a1c"), 2.0)
	_label(preload("res://runtime/localization.gd").t("battle.venue.floor_board"), board.position + Vector2(board.size.x * 0.5, 12), 14, Color("3c2a1c"))
	# 斗盆台：方桌。
	var table := Rect2(center - Vector2(radius * 1.32, radius * 1.32), Vector2(radius * 2.64, radius * 2.64))
	draw_rect(table.grow(8), Color(0, 0, 0, 0.25))
	draw_rect(table, Color("5c3a22")); draw_rect(table.grow(-10), Color("6e4628"))
	# 两侧长凳。
	for x in [0.035, 0.885]:
		draw_rect(Rect2(view.x * x, view.y * 0.17, view.x * 0.08, view.y * 0.8), Color("4e3420"))


func _spar_bg() -> void:
	match ground:
		"plaza":
			draw_rect(Rect2(Vector2(-60, -60), view + Vector2(120, 120)), Color("b7ad98"))
			var tile := 96.0
			for y in int(view.y / tile) + 1:
				for x in int(view.x / tile) + 2:
					var off := (tile * 0.5) if y % 2 == 1 else 0.0
					draw_rect(Rect2(Vector2(x * tile - off, y * tile), Vector2(tile - 4, tile - 4)), Color("c4bba6") if (x + y) % 3 else Color("aea48e"))
		"river":
			draw_rect(Rect2(Vector2(-60, -60), view + Vector2(120, 120)), Color("7fa45a"))
			draw_rect(Rect2(view.x * 0.78, 0, view.x * 0.22, view.y), Color("5b93b8"))
			draw_rect(Rect2(view.x * 0.74, 0, view.x * 0.05, view.y), Color("b8ab88"))
			for k in 9:
				var y2 := fmod(k * 97.0 + _clock * 30.0, view.y)
				draw_line(Vector2(view.x * 0.82, y2), Vector2(view.x * 0.9, y2), Color(1, 1, 1, 0.4), 2.0)
			for k in 14: draw_circle(Vector2(view.x * (0.745 + fmod(k * 0.013, 0.04)), fmod(k * 131.0, view.y)), 6.0 + k % 4, Color("9a9080"))
		"field":
			draw_rect(Rect2(Vector2(-60, -60), view + Vector2(120, 120)), Color("6a4a2e"))
			for k in 12:
				var y3 := k * view.y / 11.0
				draw_rect(Rect2(0, y3 - 10, view.x, 20), Color("553a22"))
			draw_rect(Rect2(0, view.y * 0.42, view.x, view.y * 0.16), Color("8a6a3e"))
			for k in 40: draw_line(Vector2(fmod(k * 61.0, view.x), view.y * 0.42), Vector2(fmod(k * 61.0, view.x) + 6, view.y * 0.42 - 12), Color("7fa04a"), 3.0)
		"forest":
			draw_rect(Rect2(Vector2(-60, -60), view + Vector2(120, 120)), Color("5a5034"))
			for k in 120:
				var p := Vector2(fmod(k * 197.0, view.x), fmod(k * 113.0, view.y))
				draw_circle(p, 7.0, [Color("8a6a2a"), Color("a0742e"), Color("6a7a3a")][k % 3])
		"sand":
			draw_rect(Rect2(Vector2(-60, -60), view + Vector2(120, 120)), Color("dcc896"))
			for k in 60: draw_circle(Vector2(fmod(k * 157.0, view.x), fmod(k * 89.0, view.y)), 2.0, Color("c8b07c"))
		_:
			draw_rect(Rect2(Vector2(-60, -60), view + Vector2(120, 120)), Color("7fa45a"))
			for k in 90: draw_line(Vector2(fmod(k * 157.0, view.x), fmod(k * 89.0, view.y)), Vector2(fmod(k * 157.0, view.x) + 4, fmod(k * 89.0, view.y) - 10), Color("6a9048"), 3.0)


func _festival_bg() -> void:
	draw_rect(Rect2(Vector2(-60, -60), view + Vector2(120, 120)), Color("6a3a2a"))
	# 红白幕布铺的赛台。
	var stage := Rect2(center - Vector2(radius * 1.5, radius * 1.4), Vector2(radius * 3.0, radius * 2.8))
	var stripes := 16
	for k in stripes:
		var w := stage.size.x / stripes
		draw_rect(Rect2(stage.position + Vector2(k * w, 0), Vector2(w, stage.size.y)), Color("c8382e") if k % 2 == 0 else Color("f4ece0"))
	draw_rect(stage.grow(6), Color("3a2418"), false, 6.0)
	# 上方两串彩旗。
	for row in 2:
		var y := view.y * (0.05 + row * 0.07)
		var flags := 18
		for k in flags:
			var x := view.x * k / flags
			var sag := sin(float(k) / flags * PI) * 26.0 + sin(_clock * 2.0 + k) * 2.0
			var col: Color = [Color("e85a5a"), Color("f2c94c"), Color("6fcf97"), Color("56ccf2"), Color("bb6bd9")][(k + row) % 5]
			draw_colored_polygon(PackedVector2Array([Vector2(x, y + sag), Vector2(x + view.x / flags, y + sag), Vector2(x + view.x / flags * 0.5, y + sag + 28)]), col)
		draw_line(Vector2(0, y), Vector2(view.x, y), Color("2a1a10"), 2.0)
	# 四角灯笼。
	for p in [Vector2(0.06, 0.2), Vector2(0.94, 0.2), Vector2(0.06, 0.88), Vector2(0.94, 0.88)]:
		var at: Vector2 = p * view
		draw_circle(at, 26.0, Color("ffb84a", 0.35)); draw_circle(at, 18.0, Color("e8562e")); draw_circle(at, 9.0, Color("ffd27a"))


func _trial_bg() -> void:
	draw_rect(Rect2(Vector2(-60, -60), view + Vector2(120, 120)), Color("1c2028"))
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for k in 70:
		var p := Vector2(rng.randf() * view.x, rng.randf() * view.y)
		if p.distance_to(center) < radius * 1.6: continue
		draw_circle(p, rng.randf_range(14, 44), Color("2a303a").lerp(Color("343a46"), rng.randf()))
	# 洞壁边缘的石笋。
	for k in 18:
		var a := TAU * k / 18.0
		var p2 := center + Vector2(cos(a) * view.x * 0.55, sin(a) * view.y * 0.62)
		draw_circle(p2, 50.0, Color("15181e"))
	# 古斗虫台：八角石台。
	var oct := PackedVector2Array()
	for k in 8: oct.append(center + Vector2.from_angle(TAU * k / 8.0 + PI / 8.0) * radius * 1.45)
	draw_colored_polygon(oct, Color("4a4c50"))
	oct.append(oct[0]); draw_polyline(oct, Color("2e3034"), 8.0)


func _practice_bg() -> void:
	# 自己家：榻榻米。
	draw_rect(Rect2(Vector2(-60, -60), view + Vector2(120, 120)), Color("c8c088"))
	var mat := Vector2(view.y * 0.5, view.y * 0.25)
	for y in int(view.y / mat.y) + 1:
		for x in int(view.x / mat.x) + 2:
			var r := Rect2(Vector2(x * mat.x - (mat.x * 0.5 if y % 2 else 0.0), y * mat.y), mat)
			draw_rect(r, Color("c2ba80") if (x + y) % 2 else Color("cdc690"))
			draw_rect(r, Color("5a5a3a"), false, 3.0)
	draw_rect(Rect2(center - Vector2(radius * 1.25, radius * 1.25) + Vector2(radius * 1.6, radius * 0.7), Vector2(radius * 0.7, radius * 0.7)), Color("a04a3a")) # 坐垫


func _draw_crowd() -> void:
	for c in _crowd:
		var hop := 0.0
		if _cheer > 0.0: hop = absf(sin(_clock * 9.0 + c.phase)) * 10.0 * minf(1.0, _cheer)
		var bow := 4.0 * minf(1.0, _sigh) if _sigh > 0.0 else 0.0
		var p: Vector2 = c.p + Vector2(0, -hop + bow)
		draw_circle(p + Vector2(0, 8), 15.0, Color(0, 0, 0, 0.25))
		draw_circle(p + Vector2(0, 6), 14.0, c.shirt) # 肩膀
		draw_circle(p, 10.0 - bow * 0.3, c.hair) # 头顶
		if _cheer > 0.0:
			for sg in [-1.0, 1.0]: draw_line(p + Vector2(sg * 10, 4), p + Vector2(sg * 16, -14 - hop * 0.5), c.shirt, 4.0)


# ---------- 斗盆（色块占位） ----------

func _draw_bowl() -> void:
	draw_circle(center + Vector2(6, 10), radius * 1.16, Color(0, 0, 0, 0.3)) # 影子
	match kind:
		"hall":
			_bowl_rings(Color("9a6a3a"), Color("7a5030"), Color("c8a46a"))
			for k in 6: draw_arc(center, radius * (0.25 + k * 0.13), 0.3 + k, 1.5 + k, 24, Color("b8925a"), 2.0) # 木纹
		"spar":
			_bowl_rings(Color("b8b05a"), Color("8a8a3a"), Color("d8cc90"))
			for k in 24: # 竹篾编的盆边
				var a := TAU * k / 24.0
				draw_line(center + Vector2.from_angle(a) * radius * 1.0, center + Vector2.from_angle(a) * radius * 1.14, Color("6a6a2a"), 3.0)
			for k in 8: draw_line(center + Vector2(-radius, -radius + k * radius * 0.28), center + Vector2(radius, -radius + k * radius * 0.28), Color(0.6, 0.55, 0.3, 0.25), 2.0)
		"festival":
			_bowl_rings(Color("b83a2e"), Color("8a2a20"), Color("e8d8b8"))
			for k in 12: # 金色描边
				var a2 := TAU * k / 12.0
				draw_circle(center + Vector2.from_angle(a2) * radius * 1.07, 6.0, Color("f2c94c"))
		"trial":
			_bowl_rings(Color("5a5c62"), Color("3e4046"), Color("6a6c70"))
			_runes()
		_:
			_bowl_rings(Color("e8e4dc"), Color("b8c0cc"), Color("f2efe8"))
			draw_arc(center, radius * 1.07, 0, TAU, 64, Color("4a6fa5"), 4.0)


## 斗盆三层：外沿 rim、内壁 wall（往里渐暗，看得出是凹下去的盆）、盆底 floor。
func _bowl_rings(rim: Color, wall: Color, bottom: Color) -> void:
	draw_circle(center, radius * 1.14, rim)
	draw_arc(center, radius * 1.14, 0, TAU, 72, rim.darkened(0.35), 4.0)
	draw_circle(center, radius * 1.03, wall)
	for k in 6: draw_circle(center, radius * (1.03 - k * 0.012), wall.lerp(bottom, k / 6.0))
	draw_circle(center, radius * 0.96, bottom)
	draw_arc(center + Vector2(-radius * 0.02, -radius * 0.03), radius * 0.99, PI * 1.05, PI * 1.6, 24, Color(1, 1, 1, 0.25), 3.0) # 左上受光的盆沿高光


## 古斗虫台的石刻纹路：一圈符纹，慢慢明暗呼吸着发光。
func _runes() -> void:
	var glow := 0.55 + 0.45 * sin(_clock * 2.2)
	var col := Color(0.45, 0.95, 1.0, 0.35 + 0.5 * glow)
	draw_arc(center, radius * 0.9, 0, TAU, 72, Color(col, col.a * 0.6), 3.0)
	draw_arc(center, radius * 0.55, 0, TAU, 72, Color(col, col.a * 0.5), 2.0)
	for k in 16:
		var a := TAU * k / 16.0 + _clock * 0.05
		var p := center + Vector2.from_angle(a) * radius * 0.73
		var s := radius * 0.06
		draw_set_transform(p, a, Vector2.ONE)
		draw_polyline(PackedVector2Array([Vector2(-s, -s), Vector2(0, s), Vector2(s, -s), Vector2(0, -s * 0.3)]), col, 2.5)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_circle(center, radius * 0.95, Color(0.3, 0.8, 1.0, 0.05 * glow))


func _label(text: String, at: Vector2, size: int, col: Color) -> void:
	if _font == null: return
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(_font, at + Vector2(-w * 0.5, size * 0.4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

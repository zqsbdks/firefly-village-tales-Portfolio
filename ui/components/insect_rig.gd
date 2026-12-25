extends Node2D
## 虫子部件拼装（用户 2026-11-01，测试版，色块占位，不是正式素材）。
## 部件槽：躯干、足（左右各 3 条，每条单独一块）、头、腹、翅、角钳，外加主色与副色。每个部件是
## 挂在躯干接点上的子节点，所以同一套程序动作（待机、爬行、攻击、受击、飞行、翻倒、断肢）能驱动
## 任意拼合。翻倒时换腹面（躯干、头、腹单独画；足、翅、角钳沿用背面图压暗）。
## 幼虫整只画：frames 模式按 4 张固定帧切换，segments 模式由程序让一节节身体做波浪。
## pose(action, t) 只由时间决定姿态，方便逐帧截图。坐标是源像素，头朝上。
## 图片模式：look.rig 指向部件布局 JSON（部件图、接点、缩放、腹面图），每个部件节点下挂一张切好的图。

const RigMoves = preload("res://ui/battle/rig_moves.gd") ## 每类招的动作、闪躲、冲刺、疲劳等（2026-11-09）
const Motion = preload("res://ui/components/insect_motion.gd") ## 按体形的动作库：待机、行走、转身、威吓、受击等（2026-11-10 重新设计）
const Alive = preload("res://ui/components/insect_alive.gd") ## 物理活力层：二阶弹簧 + 2-Bone 接地 IK + 2.5D 网格变形

class Part extends Node2D:
	var paint: Callable
	func _draw() -> void:
		if paint.is_valid(): paint.call(self)

const LEG_BASE = [-50.0, 5.0, 45.0]
const LEG_BEND = [-30.0, 10.0, 30.0]
const FLUID = Color("9bd14a")
const FLUID_DARK = Color("5f8f2a")
const LOSE_AT = 0.35

var look := {}
var mode := "segments"
var flash := 0.0
var ventral := false
var lost := {}
var lose_time := -1.0
var shade := 1.0 ## 翻滚时侧面朝上的那一下压暗，显得有厚度
var severed := {} ## 斗虫里真被打断的部位："legs:L1"、"wings:R"、"jaws:L"，之后一直不显示
var time := 0.0
var body: Node2D
var shadow: Part
var effects: Part
var thorax: Part
var head: Part
var abdomen: Part
var legs := {}
var wings := {}
var hind := {}
var horns := {}
var larva: Part
var _segments := []
var sprites := {}
# 演示会话拥有临时布局，同一标识供台上、头像、残影与开场动画使用。
static var memory_layouts: Dictionary = {}
var layout := {}
var fx := 1.0
var spread := false ## 布局里 wings_spread：蜻蜓这类翅膀平时就向两侧平展，后翅一直露着
var blend_enabled := false
var blend_duration := 0.12
var curves_enabled := true
var alive_enabled := false
var _alive = null
var _alive_bypass := false
var _curve_25d := Vector3.ZERO
var _last_action := ""
var _last_ventral := false
var _blend_from: Dictionary = {}
var _blend_elapsed := 0.0
var _blend_len := 0.0
var _smooth_look := 0.0
var _has_smooth_look := false

func setup(value: Dictionary, larva_mode: String = "segments") -> void:
	_alive = null
	alive_enabled = false
	reset_blend()
	look = value.duplicate(true); mode = larva_mode
	for child in get_children(): child.queue_free()
	legs.clear(); wings.clear(); hind.clear(); horns.clear()
	shadow = _part(self, Vector2.ZERO, _paint_shadow)
	effects = _part(self, Vector2.ZERO, _paint_effects)
	body = Node2D.new(); add_child(body)
	effects.z_index = -1; shadow.z_index = -2
	if look.get("kind") == "larva":
		larva = _part(body, Vector2.ZERO, _paint_larva)
		return
	if look.has("rig"):
		_setup_sprites()
		return
	var t = look.thorax
	thorax = _part(body, Vector2.ZERO, _paint_thorax); thorax.z_index = 2
	abdomen = _part(thorax, Vector2(0, t.h * 0.45), _paint_abdomen); abdomen.z_index = -1
	head = _part(thorax, Vector2(0, -t.h * 0.45), _paint_head)
	for s in [-1, 1]:
		for i in 3:
			var leg = _part(thorax, Vector2(s * t.w * 0.38, (i - 1) * t.h * 0.3), _paint_leg)
			leg.scale.x = s; leg.set_meta("i", i); leg.set_meta("s", s); leg.z_index = -2
			leg.set_meta("base", LEG_BASE[i]); leg.set_meta("last", i == 2)
			legs["%s%d" % ["L" if s < 0 else "R", i]] = leg
		var kind = look.wings.get("kind", "none")
		if kind != "none":
			var at = Vector2(s * 0.5, t.h * 0.3) if kind == "elytra" else Vector2(s * t.w * 0.2, -t.h * 0.1)
			var wing = _part(thorax, at, _paint_wing); wing.scale.x = s; wing.z_index = -1 if kind == "membrane" else 0
			wings[s] = wing
			if kind == "elytra":
				var under = _part(thorax, Vector2(s * 0.5, t.h * 0.2), _paint_hind); under.scale.x = s; under.z_index = -2
				hind[s] = under
		var horn = look.horn.get("kind", "none")
		if horn in ["mandible", "claw"]:
			var parent = head if horn == "mandible" else thorax
			var at = Vector2(s * look.head.w * 0.28, -look.head.h) if horn == "mandible" else Vector2(s * t.w * 0.42, -t.h * 0.35)
			var piece = _part(parent, at, _paint_horn); piece.scale.x = s
			horns[s] = piece
	if look.horn.get("kind") == "horn":
		horns[0] = _part(head, Vector2(0, -look.head.h), _paint_horn)
	_remember()

func _remember() -> void:
	for node in [thorax, head, abdomen]: node.set_meta("rest", node.position)
	for group in [legs, wings, hind, horns]:
		for node in group.values(): node.set_meta("rest", node.position)

## 图片模式：按布局 JSON 把切好的部件挂到同一套节点上。右侧部件由左侧镜像。
func _setup_sprites() -> void:
	var file = str(look.rig)
	layout = memory_layouts[file] if memory_layouts.has(file) else JSON.parse_string(FileAccess.get_file_as_string(file))
	if file.begins_with("res://assets/items/insect_parts_v3/insect_v3_") and file.ends_with("_rig.json") and not memory_layouts.has(file):
		_apply_native_dorsal(file.get_file().trim_suffix("_rig.json").right(3))
	var dir = _dir()
	fx = float(layout.get("fx_scale", 1.0))
	spread = bool(layout.get("wings_spread", false))
	var pb := float(layout.get("pose_blend", 0.0))
	blend_enabled = pb > 0.0
	blend_duration = pb if pb > 0.0 else 0.12
	var p = layout.parts
	# 体型由布局决定：腿几对、每条腿的静止角、有没有鞘翅/后翅/大颚（或镰刀前足）/触角（或触肢）、有没有腹面图。
	look.wings = {"kind": "elytra" if p.has("elytron") else ("membrane" if p.has("hindwing") else "none")}
	look.horn = {"kind": str(layout.get("horn", "mandible")) if p.has("mandible") else "none"}
	var single_horn: bool = str(layout.get("horn", "")) == "single"
	var leg_keys: Array = layout.get("legs", ["leg_front", "leg_mid", "leg_hind"])
	var bases: Array = layout.get("leg_base", LEG_BASE)
	thorax = _part(body, _v(p.thorax.at), Callable()); thorax.z_index = 2
	_skin(thorax, "thorax", dir)
	abdomen = _part(thorax, _v(p.abdomen.at) - thorax.position, Callable()); abdomen.z_index = -2; _skin(abdomen, "abdomen", dir)
	head = _part(thorax, _v(p.head.at) - thorax.position, Callable()); head.z_index = -1
	if p.head.has("file"): _skin(head, "head", dir)
	for s in [-1, 1]:
		if p.has("foreclaw"):
			var arm := _part(thorax, Vector2(s, 1) * _v(p.foreclaw.at) - thorax.position, Callable())
			arm.scale.x = s
			_skin(arm, "foreclaw", dir)
			_chain(arm, "foreclaw", dir)
			horns[s] = arm
			arm.set_meta("open_sign", 1.0)
		for i in leg_keys.size():
			var key: String = leg_keys[i]
			var leg = _part(thorax, Vector2(s, 1) * _v(p[key].at) - thorax.position, Callable())
			leg.scale.x = s; leg.set_meta("i", i); leg.set_meta("s", s); leg.z_index = -3
			leg.set_meta("base", float(bases[i])); leg.set_meta("last", i == leg_keys.size() - 1)
			_skin(leg, key, dir)
			_joint(leg, key, dir)
			if p.has(key + "_2"): _chain(leg, key, dir)
			legs["%s%d" % ["L" if s < 0 else "R", i]] = leg
		if p.has("elytron"):
			var wing = _part(thorax, Vector2(s, 1) * _v(p.elytron.at) - thorax.position, Callable()); wing.scale.x = s; wing.z_index = -1
			_skin(wing, "elytron", dir); wings[s] = wing
		if p.has("hindwing"):
			# 未登记图层的历史骨架沿用旧姿势；现役骨架在装配末尾统一排序。
			var under = _part(thorax, Vector2(s, 1) * _v(p.hindwing.at) - thorax.position, Callable()); under.scale.x = s; under.z_index = -3 if layout.get("hind_under", false) else -2
			_skin(under, "hindwing", dir); hind[s] = under
		if p.has("mandible") and single_horn:
			if s == 1:
				# 头正中的一根角（独角仙这类，布局写 "horn": "single"）：只建一件、不镜像，大颚开合不动它。
				var horn = _part(head, _v(p.mandible.at), Callable()); horn.z_index = 0 # 盖在头上、压在胸角下面
				_skin(horn, "mandible", dir); horns[0] = horn
		elif p.has("mandible"):
			# 镰刀前足挂在胸前，大颚、螯肢挂在头上。
			var claw: bool = look.horn.kind == "claw"
			var jaw = _part(thorax if claw else head, Vector2(s, 1) * _v(p.mandible.at) - (thorax.position if claw else Vector2.ZERO), Callable())
			jaw.scale.x = s; jaw.z_index = 1 if claw else -1
			_skin(jaw, "mandible", dir)
			if not p.has("foreclaw"): horns[s] = jaw
			_chain(jaw, "mandible", dir)
			# 张开 = 颚尖往外转。颚尖在接点前方的（绝大多数）要顺着这一侧的方向转，和色块骨架相反，按图上的几何定。
			var jaw_spec: Dictionary = p.mandible
			var jaw_tip: Vector2 = _local(jaw_spec, _v(jaw_spec.tip) if jaw_spec.has("tip") else Vector2(jaw.get_node("skin").texture.get_size()) * 0.5)
			jaw.set_meta("open_sign", 1.0 if jaw_tip.y <= 0.0 else -1.0)
			if jaw_spec.has("open"): jaw.set_meta("open_max", float(jaw_spec.open) + 12.0)
		if p.has("antenna"):
			var feeler = _part(head, Vector2(s, 1) * _v(p.antenna.at), Callable()); feeler.scale.x = s; feeler.z_index = -1
			_skin(feeler, "antenna", dir); feeler.set_meta("antenna", true)
			head.set_meta("feeler_l" if s < 0 else "feeler_r", feeler)
	for extra in layout.get("extras", []):
		var parent: Node2D = {"head": head, "thorax": thorax, "abdomen": abdomen}[extra.parent]
		var parent_at := thorax.position if parent == thorax else thorax.position + parent.position
		for side in ([1, -1] if extra.paired else [1]):
			var joint = _part(parent, _v(p[extra.key].at) * Vector2(side, 1) - parent_at, Callable())
			joint.scale.x = side
			joint.z_index = int(extra.z)
			_skin(joint, extra.key, dir)
	_chain(abdomen, "abdomen", dir)
	# 口器（可选）：蝶蛾卷着的喙这类，单独一件挂在头上，待机时会伸一下。
	if p.has("mouth"):
		var mouth = _part(head, _v(p.mouth.at), Callable()); mouth.z_index = -1
		_skin(mouth, "mouth", dir); head.set_meta("mouth", mouth)
	for side in ["thorax_belly", "abdomen_belly", "head_belly"]:
		if p.has(side): _texture(side, dir)
	if layout.has("dorsal_order"):
		_order_dorsal_skins()
	_remember()
	_measured_body = _measure_body()
	alive_enabled = bool(layout.get("alive_rig", false))
	if alive_enabled:
		_alive = Alive.new()
		_alive.setup(self)
		if layout.has("alive_preset"):
			_alive.apply_preset(str(layout.alive_preset))

static var native_geometry: ZIPReader
static var native_skins: ZIPReader

func _apply_native_dorsal(number: String) -> void:
	if native_geometry == null:
		native_geometry = ZIPReader.new()
		native_skins = ZIPReader.new()
		native_geometry.open("res://config/insect_fusion_lookup.zip")
		native_skins.open("res://config/insect_fusion_skins.zip")
	var dorsal: Dictionary = JSON.parse_string(native_geometry.read_file("native%s.json" % number).get_string_from_utf8())
	var patches: Dictionary
	for spec in dorsal.parts.values():
		if spec.has("skin_patch"):
			if patches.is_empty():
				patches = JSON.parse_string(native_skins.read_file("skin%s.json" % number).get_string_from_utf8())
			spec.png = patches[spec.skin_patch].png
			spec.erase("region")
	layout.merge(dorsal, true)


## 布局没写 body 时，按头、胸、腹（含腹部后半截）几张部件图在静止姿势下的上下范围量出体长（头前缘到腹末，布局单位）。
## 2026-11-11：手工拼骨架会话的布局多数没写 body，原来按 front ÷ 0.6 估，七星瓢虫估小了三倍，画出来比独角仙还大。
var _measured_body := 0.0
func _measure_body() -> float:
	var top := INF
	var bottom := -INF
	for part in [head, thorax, abdomen]:
		for sp in part.find_children("skin", "Sprite2D", true, false):
			if sp.texture == null: continue
			# 只量本体和腹部后半截（腹部链上的 seg2、seg3），不量腿、翅、颚、触角。
			if sp.get_parent() != part and not (part == abdomen and str(sp.get_parent().name).begins_with("seg")): continue
			var t: Transform2D = sp.transform
			var n: Node = sp.get_parent()
			while n != null and n != self:
				t = (n as Node2D).transform * t
				n = n.get_parent()
			var rect: Rect2 = sp.get_rect()
			for corner in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
				var y: float = (t * corner).y
				top = minf(top, y); bottom = maxf(bottom, y)
	return bottom - top if bottom > top else 0.0

func _base(leg: Node2D) -> float: return float(leg.get_meta("base"))

static func _v(value: Array) -> Vector2: return Vector2(float(value[0]), float(value[1]))

## 部件图所在的目录：默认和布局文件在一起；look.dir 可以另指（预览放在别处的布局时用），布局里写 parts_dir 也行（录像取别的分支的布局时用）。
func _dir() -> String:
	return str(look.get("dir", layout.get("parts_dir", str(look.rig).get_base_dir())))

## half：0 整张；1、2 是沿膝切开的近端（接身体）和远端（到脚尖）。布局里的 region = [x, y, 宽, 高] 是取图框，接点等都相对它的左上角。
func _texture(key: String, dir: String, half: int = 0) -> Texture2D:
	var id := key if half == 0 else "%s:%d" % [key, half]
	if not sprites.has(id):
		# 部件图在 assets/ 里是导入过的资源，按资源载入（导出后也能用）；art_work/ 里没导入的照旧直接读文件。
		var spec: Dictionary = layout.parts[key]
		if half and spec.has("halves"):
			var baked := Image.new()
			baked.load_png_from_buffer(Marshalls.base64_to_raw(spec.halves[half-1]))
			baked.generate_mipmaps()
			sprites[id] = ImageTexture.create_from_image(baked)
			return sprites[id]
		var path: String = dir.path_join(str(spec.file))
		var image: Image
		var res = load(path) if not spec.has("png") and ResourceLoader.exists(path) else null
		if spec.has("png"):
			image = Image.new()
			image.load_png_from_buffer(Marshalls.base64_to_raw(spec.png))
		elif res is Texture2D:
			image = res.get_image()
			if image.is_compressed(): image.decompress()
		else:
			# 还没导入的图（刚取来的素材、art_work 里的）直接读文件。
			image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if spec.has("region"):
			var r: Array = spec.region
			image = image.get_region(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
		if half != 0: image = _cut(image, _v(spec.pivot), _v(spec.knee), _v(spec.tip), half == 2)
		image.generate_mipmaps() # 斗虫里缩得很小，配合平滑采样避免发糊和锯齿
		sprites[id] = ImageTexture.create_from_image(image)
	return sprites[id]

## 沿膝把一条腿的图切成两节：切线过膝、垂直于两节的角平分方向；两节在切线上各多留 2 像素，弯起来不露缝。
static func _cut(image: Image, root: Vector2, knee: Vector2, tip: Vector2, far: bool) -> Image:
	var out := image.duplicate() as Image
	out.convert(Image.FORMAT_RGBA8)
	var n := ((knee - root).normalized() + (tip - knee).normalized()).normalized()
	if n == Vector2.ZERO: n = (tip - root).normalized()
	var w := out.get_width(); var h := out.get_height()
	var data := out.get_data()
	for y in h:
		var row := y * w
		for x in w:
			var d := (Vector2(x + 0.5, y + 0.5) - knee).dot(n)
			if (d < -2.0) if far else (d > 2.0): data[(row + x) * 4 + 3] = 0
	out.set_data(w, h, false, Image.FORMAT_RGBA8, data)
	return out

## A Sprite2D child carries the picture, so animation can scale and mirror the part node freely.
func _skin(node: Node2D, key: String, dir: String) -> void:
	var sprite = Sprite2D.new(); sprite.name = "skin"; sprite.centered = false
	sprite.use_parent_material = true # 异色时整只换色（材质挂在骨架根节点上）
	node.add_child(sprite)
	_dress(sprite, key, dir)
	if layout.parts[key].has("dorsal_z"):
		var mirror := false
		var joint := node
		while joint != body:
			if joint.transform.determinant() < 0: mirror = not mirror
			joint = joint.get_parent() as Node2D
		sprite.set_meta("dorsal_z", int(layout.parts[key].dorsal_z) + int(mirror))

## 图件按烘表顺序绘制。先排同级节点，再只在骨架树必须折返时加一个 Z，
## 避免把烘表编号当全场 Z、让翅膀越过竞技场前景。保留活动关节的父子关系。
func _order_dorsal_branch(node: Node2D) -> int:
	node.z_index = 0
	var minimum := int(node.get_meta("dorsal_z", 1000000))
	var children := node.get_children()
	var orders := {}
	for child in children:
		orders[child] = _order_dorsal_branch(child)
		minimum = mini(minimum, orders[child])
	children.sort_custom(func(a,b): return orders[a] < orders[b] if orders[a] != orders[b] else a.get_index() < b.get_index())
	for i in children.size():
		node.move_child(children[i],i)
	return minimum

func _order_dorsal_skins() -> void:
	_order_dorsal_branch(body)
	var skins := body.find_children("*", "Sprite2D", true, false)
	var traversal := {}
	for i in skins.size(): traversal[skins[i]] = i
	skins.sort_custom(func(a,b):
		var az := int(a.get_meta("dorsal_z",0))
		var bz := int(b.get_meta("dorsal_z",0))
		return az < bz if az != bz else traversal[a] < traversal[b])
	var previous := -1
	var depth := 0
	for sprite in skins:
		if traversal[sprite] < previous: depth += 1
		sprite.z_index = depth
		previous = traversal[sprite]

## 部件图上的一个像素点（接点、膝、脚尖）在这个部件节点里的位置。
func _local(spec: Dictionary, pixel: Vector2) -> Vector2:
	var k = float(spec.get("scale", 1.0))
	var sc = Vector2(-k if spec.get("flip", false) else k, -k if spec.get("flip_y", false) else k)
	return ((pixel - _v(spec.pivot)) * sc).rotated(deg_to_rad(float(spec.get("rot", 0.0))))

## 布局里标了 knee、tip 的腿：近端留在腿节点上，远端挂到膝上的子节点，膝可以弯。
func _joint(leg: Node2D, key: String, dir: String) -> void:
	var spec: Dictionary = layout.parts[key]
	if spec.has("tip"): leg.set_meta("foot", _local(spec, _v(spec.tip)))
	if not (spec.has("knee") and spec.has("tip")): return
	var skin: Sprite2D = leg.get_node("skin")
	skin.texture = _texture(key, dir, 1)
	var knee = Node2D.new(); knee.name = "knee"
	knee.position = _local(spec, _v(spec.knee))
	leg.add_child(knee)
	var low = Sprite2D.new(); low.name = "skin"; low.centered = false; low.use_parent_material = true
	low.texture = _texture(key, dir, 2)
	if skin.has_meta("dorsal_z"): low.set_meta("dorsal_z",skin.get_meta("dorsal_z"))
	low.scale = skin.scale; low.rotation = skin.rotation
	low.position = (-_v(spec.knee) * low.scale).rotated(low.rotation)
	knee.add_child(low)
	var thigh: Vector2 = knee.position
	var shin: Vector2 = _local(spec, _v(spec.tip)) - thigh
	leg.set_meta("flex", 1.0 if thigh.cross(shin) >= 0.0 else -1.0) # 往已经弯的那一侧再弯

## 接在前一件末端的后续几节（捕捉足 mandible_2、mandible_3，腹的后半截 abdomen_2）：每一节挂在前一节的 tip 上，
## 节点名是 seg2、seg3。各节的 rot 都按整只虫静止时的朝向写（不是相对上一节）。
func _chain(parent: Node2D, key: String, dir: String) -> void:
	var node := parent
	var prev: Dictionary = layout.parts[key]
	for n in [2, 3]:
		var next := "%s_%d" % [key, n]
		if not layout.parts.has(next) or not prev.has("tip"): return
		var seg = Node2D.new(); seg.name = "seg%d" % n
		seg.position = _local(prev, _v(prev.tip))
		node.add_child(seg)
		_skin(seg, next, dir)
		var spec: Dictionary = layout.parts[next]
		var along: Vector2 = _local(spec, _v(spec.tip) if spec.has("tip") else Vector2(seg.get_node("skin").texture.get_size()) * 0.5)
		seg.set_meta("flex", 1.0 if (seg.position as Vector2).cross(along) >= 0.0 else -1.0) # 往已经弯的那一侧再弯算“折”
		node = seg; prev = spec

## 斗虫等画面按体长定大小：布局写了 body（头前缘到腹末，骨架单位）就用它；旧骨架没写的按 front 估（front 约是体长的六成），大小和以前一样。
func body_length() -> float:
	if layout.has("body"): return float(layout.body)
	if _measured_body > 0.0: return _measured_body
	return float(layout.get("front", 190.0)) / 0.6

func _dress(sprite: Sprite2D, key: String, dir: String = "") -> void:
	var spec = layout.parts[key]
	sprite.texture = _texture(key, dir if dir != "" else _dir())
	var k = float(spec.get("scale", 1.0))
	sprite.scale = Vector2(-k if spec.get("flip", false) else k, -k if spec.get("flip_y", false) else k)
	# rot：部件图是横着画的，挂上去要转到朝前（度）。
	sprite.rotation = deg_to_rad(float(spec.get("rot", 0.0)))
	sprite.position = (-_v(spec.pivot) * sprite.scale).rotated(sprite.rotation)
	sprite.offset = Vector2.ZERO

## 翻倒时躯干、头、腹换腹面图，足挪到腹面的足根，翅、角钳、触角压暗。
## 翻倒时躯干、头、腹换腹面图（有的话），足挪到腹面的足根，翅、角钳、触角压暗。
func _sprite_side() -> void:
	var p = layout.parts
	var flipped: bool = ventral and p.has("thorax_belly")
	var tail_seg = abdomen.get_node_or_null("seg2")
	for pair in [[thorax, "thorax"], [head, "head"], [abdomen, "abdomen"], [tail_seg, "abdomen_2"]]:
		if pair[0] == null or not pair[0].has_node("skin"): continue
		var key: String = pair[1] + "_belly" if flipped and p.has(pair[1] + "_belly") else pair[1]
		_dress(pair[0].get_node("skin"), key)
	if flipped:
		thorax.get_node("skin").position += _v(p.thorax_belly.get("at", [0, 0])) - thorax.position
		if p.has("abdomen_belly") and p.abdomen_belly.has("at"): abdomen.position = _v(p.abdomen_belly.at) - thorax.position
	else: abdomen.position = abdomen.get_meta("rest")
	if not layout.has("dorsal_order"): abdomen.z_index = 0 if ventral else -2
	var dim = Color(0.55, 0.55, 0.5) if ventral else Color.WHITE
	# 没有腹面图的虫翻倒时整只压暗一些。
	if ventral and not flipped:
		for node in [thorax, head, abdomen]: node.modulate = Color(0.7, 0.66, 0.6)
	else:
		for node in [thorax, head, abdomen]: node.modulate = Color.WHITE
	for leg in legs.values():
		if flipped and layout.has("belly_joints"):
			var j = layout.belly_joints[leg.get_meta("i")]
			leg.position = Vector2(leg.get_meta("s") * float(j[0]), float(j[1])) - thorax.position
		if not layout.has("dorsal_order"): leg.z_index = 3 if ventral else -3
	for group in [wings, hind, horns]:
		for node in group.values(): node.modulate = dim
	if not layout.has("dorsal_order"):
		for s in wings: wings[s].z_index = -4 if ventral else -1
	if head.has_meta("feeler_l"):
		for s in [-1, 1]: head.get_meta("feeler_l" if s < 0 else "feeler_r").modulate = dim
	var light = (1.0 + 1.6 * flash) * shade
	body.modulate = Color(light, light, light)

func _part(parent: Node, at: Vector2, painter: Callable) -> Part:
	var p = Part.new(); p.position = at; p.paint = painter; parent.add_child(p)
	return p

## Plays meta "action" on its own; captures leave it unset and call pose() per frame.
func _process(delta: float) -> void:
	if not has_meta("action"): return
	time += delta
	pose(str(get_meta("action", "idle")), time)

## 重置姿态过渡与头部跟随平滑状态（开打前、回放切段、重置骨架时调用）。
func reset_blend() -> void:
	_last_action = ""
	_last_ventral = false
	_blend_from.clear()
	_blend_elapsed = 0.0
	_blend_len = 0.0
	_smooth_look = 0.0
	_has_smooth_look = false
	_curve_25d = Vector3.ZERO
	if _alive != null: _alive.reset(self)

func is_blending() -> bool:
	return not _blend_from.is_empty() and _blend_len > 0.0 and _blend_elapsed < _blend_len

func _transition_duration(from_act: String, to_act: String) -> float:
	if from_act == "" or from_act == to_act: return 0.0
	if to_act in ["hit", "dodge", "struggle"]: return 0.05
	if to_act in ["toss", "on_back", "right", "dead", "flip"]: return 0.06
	if RigMoves.LENGTHS.has(to_act): return 0.09
	return blend_duration

func _blend_targets() -> Dictionary:
	var out := {}
	if body != null: out["body"] = body
	if shadow != null: out["shadow"] = shadow
	if head != null:
		out["head"] = head
		if head.has_meta("mouth") and head.get_meta("mouth") is Node2D:
			out["mouth"] = head.get_meta("mouth")
		if head.has_meta("feeler_l") and head.get_meta("feeler_l") is Node2D:
			out["feeler_l"] = head.get_meta("feeler_l")
		if head.has_meta("feeler_r") and head.get_meta("feeler_r") is Node2D:
			out["feeler_r"] = head.get_meta("feeler_r")
	if abdomen != null:
		out["abdomen"] = abdomen
		var seg2 := abdomen.get_node_or_null("seg2")
		if seg2 is Node2D: out["abdomen_seg2"] = seg2
	for k in legs:
		var leg: Node2D = legs[k]
		out["leg:" + str(k)] = leg
		var knee := leg.get_node_or_null("knee")
		if knee is Node2D: out["knee:" + str(k)] = knee
	for s in horns:
		var horn: Node2D = horns[s]
		out["horn:" + str(s)] = horn
		var h2 := horn.get_node_or_null("seg2")
		if h2 is Node2D:
			out["horn2:" + str(s)] = h2
			var h3 := h2.get_node_or_null("seg3")
			if h3 is Node2D: out["horn3:" + str(s)] = h3
	for s in wings: out["wing:" + str(s)] = wings[s]
	for s in hind: out["hind:" + str(s)] = hind[s]
	return out

func _snapshot_pose() -> Dictionary:
	var snap := {}
	var targets := _blend_targets()
	for key in targets:
		var n: Node2D = targets[key]
		var entry := {"p": n.position, "r": n.rotation, "s": n.scale}
		if key == "shadow": entry["a"] = n.modulate.a
		snap[key] = entry
	return snap

func _apply_blend(weight: float) -> void:
	var targets := _blend_targets()
	for key in targets:
		if not _blend_from.has(key): continue
		var n: Node2D = targets[key]
		var from: Dictionary = _blend_from[key]
		n.position = (from.p as Vector2).lerp(n.position, weight)
		n.rotation = lerp_angle(float(from.r), n.rotation, weight)
		n.scale = (from.s as Vector2).lerp(n.scale, weight)
		if key == "shadow" and from.has("a"):
			n.modulate.a = lerpf(float(from.a), n.modulate.a, weight)

## 带动作切换平滑与头部跟随阻尼的摆姿入口；不修改无状态 pose() 的行为。
func pose_blended(action: String, t: float, dt: float) -> void:
	if alive_enabled and _alive != null and dt > 0.0 and larva == null:
		_alive.apply(self, action, t, dt)
		return
	if not blend_enabled or dt <= 0.0 or larva != null:
		pose(action, t)
		_last_action = action
		_last_ventral = ventral
		_blend_from.clear()
		_blend_elapsed = 0.0
		_blend_len = 0.0
		return
	var had_look := has_meta("look")
	var raw_look := float(get_meta("look", 0.0)) if had_look else 0.0
	if had_look:
		if not _has_smooth_look or _last_ventral:
			_smooth_look = raw_look
			_has_smooth_look = true
		else:
			var alpha: float = 1.0 - exp(-14.0 * dt)
			_smooth_look = rad_to_deg(lerp_angle(deg_to_rad(_smooth_look), deg_to_rad(raw_look), alpha))
		set_meta("look", _smooth_look)
	else:
		_has_smooth_look = false
	if _last_action != "" and action != _last_action:
		var dur := _transition_duration(_last_action, action)
		if dur > 0.0:
			_blend_from = _snapshot_pose()
			_blend_len = dur
			_blend_elapsed = 0.0
		else:
			_blend_from.clear()
			_blend_len = 0.0
			_blend_elapsed = 0.0
	pose(action, t)
	if had_look:
		set_meta("look", raw_look)
	if not _blend_from.is_empty() and _blend_len > 0.0:
		if ventral != _last_ventral:
			_blend_from.clear()
			_blend_len = 0.0
			_blend_elapsed = 0.0
		else:
			_blend_elapsed += dt
			var u := clampf(_blend_elapsed / _blend_len, 0.0, 1.0)
			var w: float = 1.0 - pow(1.0 - u, 3.0)
			_apply_blend(w)
			if u >= 1.0:
				_blend_from.clear()
				_blend_len = 0.0
				_blend_elapsed = 0.0
	_last_action = action
	_last_ventral = ventral

## Sets every part for `action` at `t` seconds.
func pose(action: String, t: float) -> void:
	flash = 0.0; ventral = false; shade = 1.0
	_curve_25d = Vector3.ZERO
	body.position = Vector2.ZERO; body.rotation = 0.0; body.scale = Vector2.ONE
	shadow.position = Vector2.ZERO; shadow.scale = Vector2.ONE; shadow.modulate.a = 1.0
	lost.clear(); lose_time = -1.0
	if larva != null:
		_pose_larva(t)
		_redraw()
		return
	head.position = head.get_meta("rest"); abdomen.scale = Vector2.ONE; head.set_meta("ant", 0.0)
	head.rotation = 0.0; head.scale = Vector2.ONE; abdomen.rotation = 0.0; abdomen.position = abdomen.get_meta("rest")
	head.set_meta("ant_l", 0.0); head.set_meta("ant_r", 0.0)
	if abdomen.has_node("seg2"):
		abdomen.get_node("seg2").rotation = 0.0
		if abdomen.get_node("seg2").has_meta("rest_scale"): tail_fold(0.0)
	if head.has_meta("mouth"): head.get_meta("mouth").scale = Vector2.ONE; head.get_meta("mouth").rotation = 0.0
	for leg in legs.values():
		leg.position = leg.get_meta("rest"); leg.rotation = leg.get_meta("s") * deg_to_rad(_base(leg)); leg.scale = Vector2(leg.get_meta("s"), 1)
		if leg.has_node("knee"): leg.get_node("knee").rotation = 0.0
	for s in horns:
		claw(s, 0.0, 0.0)
		if s == 0: horns[s].rotation = 0.0
	for s in wings: wings[s].rotation = 0.0; wings[s].scale = Vector2(s, 1)
	for s in hind: hind[s].visible = spread; hind[s].scale = Vector2(s, 1); hind[s].rotation = 0.0
	for s in horns:
		horns[s].rotation = 0.0; horns[s].position = horns[s].get_meta("rest")
		if horns[s].has_meta("rest_scale"): horns[s].scale = horns[s].get_meta("rest_scale")
	for group in [wings, hind]:
		for s in group:
			if group[s].has_node("skin"): group[s].get_node("skin").modulate.a = 1.0
	for sp in _alts:
		sp.visible = false
		sp.get_parent().get_node("skin").visible = true
	match action:
		"idle": Motion.idle(self, t)
		"crawl": Motion.walk(self, t)
		"attack": _attack(fmod(t, 0.8) / 0.8)
		"bite": _attack(clampf(t / 0.45, 0.0, 1.0))
		"charge": _charge(clampf(t / 0.7, 0.0, 1.0))
		"spit": _spit(clampf(t / 0.6, 0.0, 1.0))
		"cast": _spread(clampf(t / 0.75, 0.0, 1.0), 0.6)
		"threat": Motion.threat(self, t)
		"about": Motion.about(self, clampf(t / ABOUT, 0.0, 1.0))
		"takeoff": Motion.takeoff(self, clampf(t / TAKEOFF, 0.0, 1.0))
		"land": Motion.land(self, clampf(t / LAND, 0.0, 1.0))
		"crouch": _crouch(t)
		"leap": _leap(t)
		"struggle": _struggle(t)
		"clamp": _clamp(t)
		"flurry": _flurry(clampf(t / 0.55, 0.0, 1.0))
		"harden": _harden(clampf(t / 0.8, 0.0, 1.0))
		"rest": _rest(t)
		"push": _push(t)
		"power": _spread(clampf(t / 0.85, 0.0, 1.0), 1.0)
		"hit": Motion.hit(self, fmod(t, 0.6) / 0.6)
		"fly": _fly(t)
		"flip": _flip(t)
		"toss": _toss(t)
		"on_back": _on_back(t)
		"right": _right(t)
		"dead": _dead(t)
		"lose": _lose(t)
		# 虫子动作四点（2026-11-17）：败退倒退转身、捉虫察觉、虫箱里吃喝、钻朽木、爬枝。
		"retreat": Motion.retreat(self, clampf(t / Motion.RETREAT, 0.0, 1.0))
		"notice": Motion.notice(self, t)
		"eat": Motion.eat(self, t)
		"drink": Motion.eat(self, t, true)
		"burrow": Motion.burrow(self, clampf(t, 0.0, 1.0))
		"climb": Motion.climb(self, t)
		_: RigMoves.pose(self, action, t)
	for key in legs: legs[key].visible = not lost.has(key) and not severed.has("legs:" + key)
	for s in wings: wings[s].visible = not severed.has("wings:" + ("L" if s < 0 else "R"))
	for s in hind: hind[s].visible = hind[s].visible and not severed.has("wings:" + ("L" if s < 0 else "R"))
	for s in horns: horns[s].visible = not severed.has("jaws:" + ("L" if s < 0 else "R")) and not (s == 0 and severed.has("jaws:L")) # 头上一根的角（s 为 0）断哪边都算
	if not layout.is_empty():
		for s in [-1, 1]:
			if head.has_meta("feeler_l"): head.get_meta("feeler_l" if s < 0 else "feeler_r").rotation = s * deg_to_rad((float(head.get_meta("ant", 0.0)) + float(head.get_meta("ant_l" if s < 0 else "ant_r", 0.0))) * 0.6)
		# 头盯着对手（画面每帧把夹角写进 look）：翻倒、死了不转。
		if has_meta("look") and not ventral: head.rotation += deg_to_rad(clampf(float(get_meta("look")), -Motion.head_turn(self), Motion.head_turn(self)))
		_sprite_side()
		if _alive != null and not _alive_bypass: _alive.apply_stateless_25d(self)
		_redraw()
		return
	var under = -1 if ventral else 0
	for s in wings: wings[s].z_index = (-3 if ventral else (-1 if look.wings.kind == "membrane" else 0))
	for leg in legs.values(): leg.z_index = 3 if ventral else -2
	abdomen.z_index = -1 + under * 0
	_redraw()

## 斗虫里被打断（2026-11-10 接回新骨架）：记下这个部位从此不显示，并把它照现在的姿势复制一份放进 into，当飞出去的断块。
## 足连膝下那节一起、颚（螳螂是捕捉足）连后面几节一起、翅连同侧后翅一起。只有部件图骨架复制（色块骨架只隐藏）。
## 返回断块节点（在 into 里，原点是断口）；没有这个部位返回 null。
func cut_off(part: String, key: String, into: Node2D) -> Node2D:
	severed[part + ":" + key] = true
	var nodes: Array = []
	var s := -1 if key == "L" else 1
	match part:
		"legs": if legs.has(key): nodes.append(legs[key])
		"wings":
			if wings.has(s): nodes.append(wings[s])
			if hind.has(s): nodes.append(hind[s])
		"jaws":
			if horns.has(s): nodes.append(horns[s])
			elif horns.has(0): nodes.append(horns[0])
	nodes = nodes.filter(func(n): return n.visible and n.is_visible_in_tree())
	if nodes.is_empty() or layout.is_empty() or into == null: return null
	var piece := Node2D.new()
	into.add_child(piece)
	var to_into: Transform2D = into.get_global_transform().affine_inverse()
	piece.position = to_into * (nodes[0] as Node2D).get_global_transform().origin
	var to_piece: Transform2D = Transform2D(0.0, piece.position).affine_inverse() * to_into
	for n in nodes:
		var copy: Node2D = n.duplicate(0)
		copy.visible = true
		copy.z_index = 0
		for sk in copy.find_children("skin", "Sprite2D", true, false):
			(sk as CanvasItem).self_modulate = Color.WHITE
		for ms in copy.find_children("mesh_skin", "Polygon2D", true, false):
			(ms as CanvasItem).visible = false
		piece.add_child(copy)
		copy.transform = to_piece * (n as Node2D).get_global_transform()
	return piece


## 部位节点：part 为 legs/wings/jaws，key 为 "L1" 或 "L"/"R"。
func part_node(part: String, key: String) -> Node2D:
	match part:
		"legs": return legs.get(key)
		"wings": return wings.get(-1 if key == "L" else 1)
		"jaws": return horns.get(-1 if key == "L" else 1)
	return null

func _redraw() -> void:
	for node in [shadow, effects, thorax, head, abdomen, larva]:
		if node != null: node.queue_redraw()
	for group in [legs, wings, hind, horns]:
		for node in group.values(): node.queue_redraw()

## 站着时的底层小动作（呼吸、触角各自探动、头小转、颚微动）；完整的待机（带小节目）是 Motion.idle。
func _idle(t: float) -> void:
	Motion.alive(self, t)

## 大颚张合：负值张开，正值夹紧（度）。
func _jaws(degrees: float) -> void:
	for s in horns:
		if s != 0: jaw(s, degrees)

## 单侧大颚（side −1 左、1 右）：真虫两片颚不是齐步动的。负值张开、正值夹紧；张开不超过布局里的 open。
func jaw(side: int, degrees: float) -> void:
	if not horns.has(side): return
	var node: Node2D = horns[side]
	var d := maxf(degrees, -float(node.get_meta("open_max", 60.0)))
	node.rotation = side * deg_to_rad(d) * -float(node.get_meta("open_sign", -1.0))

## 多节的肢（捕捉足）各节再折多少度：正值往已经弯的那一侧折紧，负值伸开。fold2 是第二节，fold3 是第三节。
func claw(side: int, fold2: float, fold3: float = 0.0) -> void:
	if not horns.has(side): return
	var seg2 = horns[side].get_node_or_null("seg2")
	if seg2 == null: return
	seg2.rotation = float(seg2.get_meta("flex", 1.0)) * deg_to_rad(fold2)
	var seg3 = seg2.get_node_or_null("seg3")
	if seg3 != null: seg3.rotation = float(seg3.get_meta("flex", 1.0)) * deg_to_rad(fold3)

## 腹的后半截（abdomen_2）往一侧勾多少度。
func tail(degrees: float) -> void:
	if abdomen.has_node("seg2"): abdomen.get_node("seg2").rotation = deg_to_rad(degrees)

## 备用部件图（布局 parts 里另写的一件，如蝎尾翻起 abdomen_2_up、蜂腹前勾 abdomen_tucked）：挂在 node 上、和 node 自己的图同一个接点，
## show 时换上它、藏起原图；布局里没有这件返回 null（照旧用原图变形）。每次 pose 开头都换回原图。
var _alts: Array = []
func alt_part(node: Node2D, key: String, show: bool) -> Sprite2D:
	if layout.is_empty() or not layout.parts.has(key): return null
	var sp: Sprite2D = node.get_node_or_null("alt_" + key)
	if sp == null:
		sp = Sprite2D.new(); sp.name = "alt_" + key; sp.centered = false; sp.use_parent_material = true
		node.add_child(sp)
		_dress(sp, key)
		if layout.has("dorsal_order") and node.has_node("skin"):
			sp.z_index = node.get_node("skin").z_index
		_alts.append(sp)
	sp.visible = show
	if node.has_node("skin"): node.get_node("skin").visible = not show
	return sp

## 腹的后半截（abdomen_2，蝎尾）往上卷起翻过背：k 0 是平放在身后，1 是整截翻到背上、尾尖朝前（俯视里用纵向翻转表示），
## 超过 1 是再往前探（下扎）。翻过一半以后画在胸、头上面。degrees 是同时左右偏多少。
func tail_fold(k: float, degrees: float = 0.0) -> void:
	if not abdomen.has_node("seg2"): return
	var seg: Node2D = abdomen.get_node("seg2")
	if not seg.has_meta("rest_scale"): seg.set_meta("rest_scale", seg.scale); seg.set_meta("rest_pos", seg.position)
	var rest: Vector2 = seg.get_meta("rest_scale")
	var at: Vector2 = seg.get_meta("rest_pos")
	# 有“尾巴翻起”专用图（abdomen_2_up）：翻过一半后换上它，从短（刚竖起）长到整条盖过背，下扎时再往前探。
	if alt_part(seg, "abdomen_2_up", k > 0.5) != null and k > 0.5:
		var grow := clampf((k - 0.5) / 0.5, 0.0, 1.0)
		seg.scale = Vector2(rest.x, rest.y * (0.4 + 0.6 * grow + 0.35 * maxf(0.0, k - 1.0)))
		seg.position = at
		seg.rotation = deg_to_rad(degrees)
		if not layout.has("dorsal_order"): seg.z_index = 8
		seg.modulate = Color(1.15, 1.12, 1.15)
		return
	seg.scale = Vector2(rest.x * (1.0 + 0.12 * minf(k, 1.0)), rest.y * (1.0 - 2.0 * minf(k, 1.0)))
	# 翻过背以后整截往前送：根部从腹末挪到腹中，下扎（k 超过 1）再往前探，尾刺伸到头胸上方。
	seg.position = at - Vector2(0.0, at.y * (0.45 * clampf(k * 2.0 - 1.0, 0.0, 1.0) + 0.6 * maxf(0.0, k - 1.0)))
	seg.rotation = deg_to_rad(degrees)
	if not layout.has("dorsal_order"): seg.z_index = 8 if k > 0.5 else 0
	seg.modulate = Color(1.3, 1.25, 1.3) if k > 0.5 else Color.WHITE # 举在背上离镜头近：提亮，和底下同色的腹部分开

## 一条腿的姿势：swing 绕基节摆（负往前、正往后，度）、bend 膝再弯多少度、lift 抬离地面 0～1（腿变短、膝收起）。
## 没标膝的腿只摆不弯，抬腿用缩短表示。
func leg_set(leg: Node2D, swing: float, bend: float = 0.0, lift: float = 0.0) -> void:
	var s = leg.get_meta("s")
	leg.rotation = s * deg_to_rad(_base(leg) + swing)
	if leg.has_node("knee"):
		leg.get_node("knee").rotation = float(leg.get_meta("flex", 1.0)) * deg_to_rad(bend + 24.0 * lift)
		leg.scale = Vector2(s * (1.0 - 0.05 * lift), 1.0)
	else: leg.scale = Vector2(s * (1.0 - 0.12 * lift), 1.0)

## 单侧触角在共同角度（head 的 ant）之外再偏多少度。
func feeler(side: int, degrees: float) -> void:
	head.set_meta("ant_l" if side < 0 else "ant_r", degrees)

## 翅膀张开 k（0 合着、1 全开）；flap −1～1 是扇动的相位。鞘翅往外转，膜翅和摊开的翅用横向缩放表示扇。
func wings_open(k: float, flap: float = 0.0) -> void:
	var membrane: bool = spread or look.get("wings", {}).get("kind", "") == "membrane"
	var open_deg := float(layout.get("parts", {}).get("elytron", {}).get("open", 55.0 if not membrane else 0.0))
	for s in wings:
		if membrane: wings[s].scale.x = s * (1.0 - 0.45 * k * (0.5 + 0.5 * flap))
		else: wings[s].rotation = s * deg_to_rad(-open_deg * k)
	for s in hind:
		hind[s].visible = spread or k > 0.15
		hind[s].scale.x = s * (0.45 + 0.55 * k * (0.5 + 0.5 * flap)) if not spread else s * (1.0 - 0.45 * k * (0.5 + 0.5 * flap))
		if not layout.is_empty() and not spread: hind[s].rotation = s * deg_to_rad(-55.0 * minf(1.0, k * 1.5))

## 行走：三足步态（摆动相抬腿屈膝、支撑相往后划），身体随步子摆，见 Motion.walk。
func _crawl(t: float) -> void:
	Motion.walk(self, t)

func _attack(u: float) -> void:
	var forward = 0.0
	if u < 0.3: forward = -1.5 * (u / 0.3)
	elif u < 0.45: forward = lerpf(-1.5, 4.0, (u - 0.3) / 0.15)
	else: forward = lerpf(4.0, 0.0, (u - 0.45) / 0.55)
	body.position.y = -forward
	head.position.y -= maxf(0.0, forward) * 0.3
	if look.horn.kind == "claw": _jaws(-35.0 if u < 0.3 else (20.0 if u < 0.6 else 0.0))
	# 先张大，扑出时猛地夹紧，再慢慢松开。
	elif u < 0.3: _jaws(-40.0 * u / 0.3)
	elif u < 0.45: _jaws(lerpf(-40.0, 18.0, (u - 0.3) / 0.15))
	else: _jaws(lerpf(18.0, -8.0, (u - 0.45) / 0.55))
	head.set_meta("ant", -10.0 if u > 0.3 and u < 0.6 else 0.0)

## 物理技能：低头冲撞，大颚张到最大，撞上后夹住甩头。
func _charge(u: float) -> void:
	_crawl(u * 1.4)
	if u < 0.35:
		_jaws(-48.0 * u / 0.35)
		head.position.y += 6.0 * u / 0.35
	elif u < 0.45: _jaws(lerpf(-48.0, 22.0, (u - 0.35) / 0.1))
	else:
		_jaws(22.0 - 6.0 * absf(sin(30.0 * u)))
		body.rotation = 0.16 * sin(28.0 * u) * (1.0 - u)
	head.set_meta("ant", -14.0)

## 毒：头往后缩，再猛地前探张颚喷出，腹部一缩。
func _spit(u: float) -> void:
	_idle(u)
	if u < 0.35: head.position.y += 10.0 * u / 0.35
	else:
		var k = sin(clampf((u - 0.35) / 0.4, 0.0, 1.0) * PI)
		head.position.y -= 12.0 * k
		_jaws(-35.0 * k)
	abdomen.scale.y = 1.0 - 0.1 * sin(u * PI)

## 法术与增益：鞘翅掀开、后翅抖动，蓄力后收回。strength 1 为增益/治疗（张得更开）。
func _spread(u: float, strength: float) -> void:
	_idle(u)
	var k = sin(u * PI)
	for s in wings: wings[s].rotation = s * deg_to_rad(-34.0 * k * strength)
	for s in hind:
		hind[s].visible = k > 0.25
		hind[s].scale.x = s * (0.45 + 0.35 * k * (0.5 + 0.5 * sin(TAU * u * 7.0)))
		if not layout.is_empty() and not spread: hind[s].rotation = s * deg_to_rad(-55.0)
	body.position.y = 2.0 * k
	head.set_meta("ant", 25.0 * k)

## 伏低蓄势：身子压低、腿向外撑开，大颚张到最大，触角前伸不动，腹部微微起伏。
func _crouch(t: float) -> void:
	for leg in legs.values():
		var s = leg.get_meta("s"); var i = leg.get_meta("i")
		leg.rotation = s * deg_to_rad(_base(leg) + (-12.0 if i == 0 else 10.0))
		leg.scale.x = s * 1.08
	body.scale = Vector2(1.04, 0.96)
	head.position.y += 3.0
	_jaws(-34.0 - 4.0 * sin(TAU * t * 3.0))
	head.set_meta("ant", -18.0)
	abdomen.scale.y = 1.0 + 0.03 * sin(TAU * t * 2.5)

## 腾跃：腿收拢，影子留在地上（由画面放大身体表现离地）。
func _leap(t: float) -> void:
	for leg in legs.values():
		var s = leg.get_meta("s"); var i = leg.get_meta("i")
		leg.rotation = s * deg_to_rad(_base(leg) * 0.4 + (35.0 if leg.get_meta("last") else -10.0))
		leg.scale.x = s * 0.85
	_jaws(-44.0)
	shadow.scale = Vector2(0.75, 0.75); shadow.modulate.a = 0.55
	head.set_meta("ant", -20.0)

## 被夹住或被丝缠住：见 Motion.struggle。
func _struggle(t: float) -> void:
	Motion.struggle(self, t)

## 夹住对方：大颚咬死，左右甩头，腿往后蹬着发力。
func _clamp(t: float) -> void:
	_crawl(t * 0.6)
	_jaws(24.0)
	body.rotation = 0.14 * sin(TAU * 1.8 * t)
	head.set_meta("ant", -16.0)

## 连刺：三下快速前探。
func _flurry(u: float) -> void:
	_idle(u)
	var k = absf(sin(u * PI * 3.0))
	body.position.y = -3.0 * k
	_jaws(-30.0 * k)
	head.set_meta("ant", -12.0)

## 缩壳硬化：腿和触角收到身下，身子缩一圈，鞘翅合紧。
func _harden(u: float) -> void:
	var k = sin(minf(u * 2.0, 1.0) * PI * 0.5)
	for leg in legs.values():
		var s = leg.get_meta("s"); var i = leg.get_meta("i")
		leg.rotation = s * deg_to_rad(lerpf(_base(leg), _base(leg) * 0.3 - 20.0, k))
		leg.scale.x = s * lerpf(1.0, 0.7, k)
	body.scale = Vector2.ONE * lerpf(1.0, 0.93, k)
	_jaws(lerpf(-8.0, 18.0, k))
	head.set_meta("ant", -30.0 * k)

## 蜷身休息：腿收拢，呼吸放慢。
func _rest(t: float) -> void:
	_harden(1.0)
	body.scale = Vector2.ONE * 0.95
	abdomen.scale.y = 1.0 + 0.07 * sin(TAU * t / 1.4)

## 角力推挤：颚夹紧顶住，腿快速向后蹬。
func _push(t: float) -> void:
	_crawl(t * 1.8)
	_jaws(16.0)
	body.position.y = -1.5 * sin(TAU * t * 3.0)

func _hit(u: float) -> void:
	Motion.hit(self, u)

func _fly(t: float) -> void:
	Motion.fly(self, t)

## Turned over, legs flailing, then rights itself.
func _flip(t: float) -> void:
	var c = 1.0
	if t < 0.3: c = cos(PI * t / 0.3)
	elif t < 1.9: c = -1.0
	elif t < 2.2: c = -cos(PI * (t - 1.9) / 0.3)
	body.scale.x = c if absf(c) > 0.08 else 0.08 * signf(c + 0.0001)
	ventral = c < 0.0
	if ventral:
		body.rotation = 0.12 * sin(TAU * 1.5 * t)
		for leg in legs.values():
			var s = leg.get_meta("s"); var i = leg.get_meta("i")
			leg.rotation = s * deg_to_rad(_base(leg) + 30.0 * sin(TAU * 5.0 * t + i * 1.3 + s))
		head.set_meta("ant", 20.0 * sin(TAU * 4.0 * t))
	elif t >= 2.2: _idle(t)

## 被掀飞（0.55 秒）：身体离地放大、影子缩小，绕身长方向翻过去，同时在平面上打半个转；侧面朝上时压暗。
const ABOUT := 0.75 ## 原地掉头（180 度）多长
const TAKEOFF := 0.45 ## 起飞多长
const LAND := 0.4 ## 落地多长
const TOSS := 0.55
func _toss(t: float) -> void:
	var u := clampf(t / TOSS, 0.0, 1.0)
	var lift := sin(u * PI)
	var c := cos(PI * u)
	body.scale = Vector2((c if absf(c) > 0.08 else 0.08 * signf(c + 0.0001)) * (1.0 + 0.3 * lift), 1.0 + 0.3 * lift)
	body.rotation = 1.6 * u
	shade = 1.0 - 0.35 * (1.0 - absf(c))
	shadow.scale = Vector2.ONE * (1.0 - 0.45 * lift); shadow.modulate.a = 1.0 - 0.5 * lift
	ventral = c < 0.0
	_flail(t, 1.4)

## 四脚朝天：身子左右晃，腿在空中乱蹬，触角乱摆。
func _on_back(t: float) -> void:
	body.scale.x = -1.0; ventral = true
	body.rotation = 1.6 + 0.12 * sin(TAU * 1.3 * t) + 0.05 * sin(TAU * 3.7 * t)
	_flail(t, 1.0)

## 翻回来（0.7 秒）：先越晃越厉害，再借一边的腿撑着侧滚过来，落地小跳一下。
const RIGHT := 0.7
func _right(t: float) -> void:
	var u := clampf(t / RIGHT, 0.0, 1.0)
	if u < 0.5:
		body.scale.x = -1.0; ventral = true
		body.rotation = 1.6 + 0.3 * sin(TAU * 2.5 * u) * u * 2.0
		_flail(t, 1.6)
		return
	var v := (u - 0.5) / 0.5
	var c := -cos(PI * v)
	var hop := sin(v * PI)
	body.scale = Vector2((c if absf(c) > 0.08 else 0.08 * signf(c + 0.0001)) * (1.0 + 0.12 * hop), 1.0 + 0.12 * hop)
	body.rotation = 1.6 * (1.0 - v)
	body.position.x = 10.0 * sin(v * PI)
	shade = 1.0 - 0.35 * (1.0 - absf(c))
	ventral = c < 0.0
	if ventral: _flail(t, 1.2)
	wings_open(0.55 * hop, sin(TAU * t * 14.0)) # 有翅的弹开翅膀借力

## 落败：翻在地上蹬几下就不动了，腿慢慢缩起来。
func _dead(t: float) -> void:
	body.scale.x = -1.0; ventral = true
	body.rotation = 1.6
	Motion.curl(self, t)

func _flail(t: float, strength: float) -> void:
	Motion.flail(self, t, strength)

## A blow tears off the right middle leg: it spins away, green fluid spatters and pools.
func _lose(t: float) -> void:
	lose_time = t - LOSE_AT
	if t < LOSE_AT: _idle(t)
	elif t < LOSE_AT + 0.6: _hit((t - LOSE_AT) / 0.6)
	else: _crawl(t - LOSE_AT - 0.6)
	if t >= LOSE_AT: lost["R1"] = true

func _pose_larva(t: float) -> void:
	var cycle = 0.8
	var phase = t / cycle
	if mode == "frames": phase = floor(fmod(t, cycle) / (cycle / 4.0)) / 4.0
	var n = int(look.get("segments", 8)); var r = float(look.get("radius", 3.0))
	_segments.clear()
	var y = 0.0
	for i in n:
		var wave = sin(TAU * phase - i * 0.9)
		if i > 0: y += 2.0 * r * 0.8 * (1.0 + 0.3 * wave)
		_segments.append({"at": Vector2(0.6 * sin(TAU * phase - i * 0.9 + 1.0), y), "r": r * (1.0 + 0.12 * cos(TAU * phase - i * 0.9))})
	var mid = y * 0.5
	for seg in _segments: seg.at.y -= mid

# ---- painting (placeholder blocks) ----

func _col(key: String, dim: bool = false) -> Color:
	var c = Color(str(look.get("palette", {}).get(key, "#888888")))
	if dim: c = c.darkened(0.45)
	return c.lerp(Color.WHITE, flash)

static func _ellipse(center: Vector2, rx: float, ry: float, steps: int = 18) -> PackedVector2Array:
	var out = PackedVector2Array()
	for k in steps: out.append(center + Vector2(cos(TAU * k / steps) * rx, sin(TAU * k / steps) * ry))
	return out

func _blob(node: CanvasItem, center: Vector2, rx: float, ry: float, fill: Color) -> void:
	var pts = _ellipse(center, rx, ry)
	node.draw_colored_polygon(pts, fill)
	pts.append(pts[0]); node.draw_polyline(pts, fill.darkened(0.4), 1.0)

func _paint_shadow(node: CanvasItem) -> void:
	var size = 10.0 if larva == null else float(look.get("radius", 3.0)) * 2.0
	node.draw_colored_polygon(_ellipse(Vector2(0, 3), size, size * 0.45), Color(0.13, 0.16, 0.1, 0.28))

func _paint_thorax(node: CanvasItem) -> void:
	var t = look.thorax
	_blob(node, Vector2.ZERO, t.w * 0.5, t.h * 0.5, _col("belly" if ventral else "main"))
	if ventral:
		node.draw_line(Vector2(0, -t.h * 0.4), Vector2(0, t.h * 0.4), _col("main"), 1.0)
		for k in [-1, 1]: node.draw_line(Vector2(-t.w * 0.3, k * t.h * 0.2), Vector2(t.w * 0.3, k * t.h * 0.2), _col("main"), 1.0)
	if lost.has("R1"):
		node.draw_circle(legs.R1.position, 1.2, FLUID_DARK)

func _paint_abdomen(node: CanvasItem) -> void:
	var a = look.abdomen
	_blob(node, Vector2(0, a.h * 0.5), a.w * 0.5, a.h * 0.5, _col("belly" if ventral else "main"))
	if ventral:
		for k in range(1, 5): node.draw_line(Vector2(-a.w * 0.38, a.h * k / 5.0), Vector2(a.w * 0.38, a.h * k / 5.0), _col("main"), 1.0)

func _paint_head(node: CanvasItem) -> void:
	var h = look.head
	_blob(node, Vector2(0, -h.h * 0.5), h.w * 0.5, h.h * 0.5, _col("belly" if ventral else "main"))
	if ventral:
		node.draw_rect(Rect2(-1.5, -h.h - 0.5, 3, 2), _col("sub"))
	else:
		for s in [-1, 1]: node.draw_circle(Vector2(s * h.w * 0.32, -h.h * 0.55), 1.0, Color("f4f0dc").lerp(Color.WHITE, flash))
	var ant = float(node.get_meta("ant", 0.0))
	for s in [-1, 1]:
		var base = Vector2(s * h.w * 0.22, -h.h)
		var dir = Vector2.UP.rotated(deg_to_rad(s * (25.0 + ant)))
		node.draw_line(base, base + dir * float(h.get("antenna", 5)), _col("main").darkened(0.3), 1.0)

func _paint_leg(node: CanvasItem) -> void:
	var length = float(look.legs.len); var i = int(node.get_meta("i"))
	var knee = Vector2(length * 0.5, 0)
	var foot = knee + Vector2.RIGHT.rotated(deg_to_rad(LEG_BEND[i])) * length * 0.5
	var c = _col("main", ventral).darkened(0.2)
	node.draw_line(Vector2.ZERO, knee, c, 1.5); node.draw_line(knee, foot, c, 1.0)

func _paint_wing(node: CanvasItem) -> void:
	var w = look.wings
	var fill = _col("sub", ventral)
	if w.kind == "elytra":
		_blob(node, Vector2(w.w * 0.5, w.h * 0.5), w.w * 0.5, w.h * 0.5, fill)
		if w.get("spots", false) and not ventral:
			for p in [Vector2(w.w * 0.5, w.h * 0.35), Vector2(w.w * 0.45, w.h * 0.72)]: node.draw_circle(p, 1.4, Color("1d1712"))
	else:
		_blob(node, Vector2(w.w * 0.5, -w.h * 0.1), w.w * 0.5, w.h * 0.33, fill)
		_blob(node, Vector2(w.w * 0.4, w.h * 0.3), w.w * 0.36, w.h * 0.26, fill.darkened(0.15))

func _paint_hind(node: CanvasItem) -> void:
	var w = look.wings
	node.draw_colored_polygon(_ellipse(Vector2(w.w * 0.9, w.h * 0.35), w.w * 0.85, w.h * 0.3), Color(0.85, 0.88, 0.9, 0.7))

func _paint_horn(node: CanvasItem) -> void:
	var length = float(look.horn.len); var c = _col("main", ventral).lightened(0.15)
	match look.horn.kind:
		"horn": node.draw_colored_polygon(PackedVector2Array([Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(1.2, -length * 0.7), Vector2(2.5, -length), Vector2(0.6, -length * 0.92), Vector2(-0.6, -length * 0.6)]), c)
		"mandible": node.draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(1.6, -length * 0.5), Vector2(0.2, -length)]), c, 2.0)
		"claw": node.draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(1.0, -length * 0.6), Vector2(1.5, -length), Vector2(0.3, -length * 0.5)]), c, 1.5)

func _paint_larva(node: CanvasItem) -> void:
	for k in range(_segments.size() - 1, -1, -1):
		var seg = _segments[k]
		var fill = _col("main") if k > 0 else _col("main").darkened(0.35)
		_blob(node, seg.at, seg.r, seg.r * 0.95, fill)
		if k > 0: node.draw_line(seg.at + Vector2(-seg.r * 0.5, 0), seg.at + Vector2(seg.r * 0.5, 0), _col("sub"), 1.0)

func _paint_effects(node: CanvasItem) -> void:
	if lose_time < 0.0 or legs.is_empty(): return
	var k = fx
	var joint = legs.R1.get_meta("rest") + thorax.position
	var dir = Vector2(1, 0.35).normalized()
	var puddle = 3.5 * k * minf(1.0, lose_time / 1.0)
	node.draw_colored_polygon(_ellipse(joint + Vector2(1, 1) * k, puddle + 0.01, (puddle + 0.01) * 0.6), Color(FLUID, 0.85))
	var u = minf(1.0, lose_time / 0.45)
	for j in 8:
		var a = dir.rotated(deg_to_rad(-60.0 + j * 17.0))
		var dist = (7.0 + (j % 3) * 3.0) * k * (1.0 - pow(1.0 - u, 2.0))
		node.draw_circle(joint + a * dist, k * (1.0 if u < 1.0 else 0.7), FLUID if j % 2 == 0 else FLUID_DARK)
	var fly = minf(1.0, lose_time / 0.6)
	var at = joint + dir * 13.0 * k * (1.0 - pow(1.0 - fly, 2.0)) - Vector2(0, 5.0 * k * sin(PI * fly))
	node.draw_set_transform(at, 6.0 * fly)
	if layout.is_empty(): _paint_leg_shape(node, 1)
	else:
		var skin: Sprite2D = legs.R1.get_node("skin")
		node.draw_set_transform(at, 6.0 * fly, skin.scale)
		node.draw_texture(skin.texture, skin.position / skin.scale)
		node.draw_set_transform(at, 0.0)
		node.draw_circle(Vector2.ZERO, 1.2 * k, FLUID_DARK)
	node.draw_set_transform(Vector2.ZERO, 0.0)

func _paint_leg_shape(node: CanvasItem, i: int) -> void:
	var length = float(look.legs.len)
	var knee = Vector2(length * 0.5, 0)
	var foot = knee + Vector2.RIGHT.rotated(deg_to_rad(LEG_BEND[i])) * length * 0.5
	var c = _col("main").darkened(0.2)
	node.draw_line(Vector2.ZERO, knee, c, 1.5); node.draw_line(knee, foot, c, 1.0)
	node.draw_circle(Vector2.ZERO, 0.8, FLUID_DARK)

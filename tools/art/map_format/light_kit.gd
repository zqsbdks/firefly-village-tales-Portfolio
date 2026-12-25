extends RefCounted
## 光照共用件（2026-11-17 光照整改，用户：路灯光一圈一圈、灯笼光被裁成长方形、晚上太亮、火把篝火的火苗不动光也不动）。
## 地图上的灯（house_fx.gd、house_motion.gd、map_ambience.gd）、农场和屋里的家具灯火（farm.gd、area_view.gd）都用这里：
## - 光斑：一张 256 像素平滑衰减、带抖动的白色光斑（soft_glow.png），按半径缩放、按颜色和强度染色，加亮混合画；
## - 光色三类：火光暖橙偏红、电灯暖黄偏白、萤火月光偏冷；
## - 火：亮度、半径按几种不同快慢的起伏叠加、偶尔猛窜一下地跳（不整齐的呼吸）；火苗用程序画的几层火舌加火星在原图火苗上跳；
## - 电灯（路灯、窗光、开着的灯）稳定不闪。
## “减少动态效果”打开时火不跳、火星不飞。

const Env := preload("res://tools/art/map_format/map_env.gd")
## 脚本加载时就载入（不在第一次用的那一帧现读，免得那帧卡一下）
const SOFT := preload("res://assets/map_world/ambience/soft_glow.png")

const FIRE := Color(1.0, 0.56, 0.26)      ## 火光：篝火、火把、炉火、灶、石灯笼里的火
const CANDLE := Color(1.0, 0.66, 0.34)    ## 烛火：纸灯笼、蜡烛（比火黄一点）
const LAMP := Color(1.0, 0.9, 0.7)        ## 电灯：路灯、窗光、台灯
const COOL := Color(0.78, 1.0, 0.62)      ## 萤火（偏青绿）

static func soft_glow() -> Texture2D:
	return SOFT


## 点光源（PointLight2D）用的小一号光斑：点光源第一次用到一张图要拷进引擎的光照图集，256 的那张拷起来那一帧会卡（家里升级时新建灯就卡一下），
## 点光源本来就是一大团柔光，128 像素够了。
const SOFT_SMALL := preload("res://assets/map_world/ambience/soft_glow_128.png")
static func light_texture() -> Texture2D:
	return SOFT_SMALL


## 火的亮度系数（约 0.62～1.12）：三种快慢的起伏叠加，再偶尔被风箱一样猛地一窜；seed 让每团火各跳各的。
static func flicker(t: float, seed_: float) -> float:
	if Env.reduced: return 0.9
	var k := 0.84 + 0.08 * sin(t * 7.3 + seed_) + 0.06 * sin(t * 12.7 + seed_ * 1.7) + 0.04 * sin(t * 23.1 + seed_ * 0.6)
	var gust := maxf(sin(t * 1.3 + seed_ * 2.1) * sin(t * 3.7 + seed_), 0.0)
	return k + gust * gust * 0.28 - maxf(sin(t * 0.7 + seed_ * 3.3), 0.0) * 0.08


## 画一团光：at 中心，r 半径，c 颜色（已乘好夜色倒数），a 强度。flat < 1 画成压扁的地上光圈。
static func glow(node: CanvasItem, at: Vector2, r: float, c: Color, a: float, flat := 1.0) -> void:
	if a <= 0.0 or r <= 0.0: return
	node.draw_texture_rect(soft_glow(), Rect2(at - Vector2(r, r * flat), Vector2(r * 2.0, r * 2.0 * flat)), false, Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0)))


## 跳动的火苗：在原图火苗的位置（at 是火苗底部中点）叠几层火舌——外层红、中层橙、芯黄白，各自左右摆、上下窜；
## 再加几颗往上飘的火星。size 是火苗高（同 node 的坐标），boost 是夜色倒数（夜里压暗后火还是亮的）。
static func flame(node: CanvasItem, at: Vector2, size: float, t: float, seed_: float, boost: Color, a := 1.0) -> void:
	var f := flicker(t, seed_)
	var still := Env.reduced
	var layers := [[1.0, Color(1.0, 0.3, 0.08), 0.5], [0.72, Color(1.0, 0.6, 0.18), 0.65], [0.42, Color(1.0, 0.92, 0.6), 0.85]]
	for i in layers.size():
		var L: Array = layers[i]
		var h: float = size * float(L[0]) * (0.85 + 0.25 * f)
		var w: float = h * 0.62
		var sway := 0.0 if still else (sin(t * (5.1 + i * 2.3) + seed_ * (1.0 + i)) * 0.12 + sin(t * (11.7 + i) + seed_) * 0.06) * size
		var c: Color = L[1]
		node.draw_texture_rect(soft_glow(), Rect2(at + Vector2(sway - w * 0.5, -h * 1.05), Vector2(w, h * 1.3)), false,
			Color(c.r * boost.r, c.g * boost.g, c.b * boost.b, float(L[2]) * a * clampf(f, 0.0, 1.0)))
	if still: return
	for i in 3:   # 火星：各自按时间循环往上飘、左右飘、渐暗
		var ph := fposmod(t * 0.8 + float(i) / 3.0 + seed_ * 0.37, 1.0)
		var p := at + Vector2(sin(seed_ * 7.0 + float(i) * 2.4 + t * 1.9) * size * 0.35, -size * (0.6 + ph * 1.8))
		var s := maxf(size * 0.06, 1.0)
		node.draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), Color(1.0 * boost.r, (0.75 - ph * 0.4) * boost.g, 0.25 * boost.b, (1.0 - ph) * 0.9 * a))


## 夜色倒数：自己发光的东西乘上它，压暗以后还是原来的亮度（上限 1/lo 倍）。
static func boost_of(tree: SceneTree, lo := 0.2) -> Color:
	var t := tree.get_first_node_in_group("day_tint") as CanvasModulate if tree != null else null
	if t == null: return Color.WHITE
	return Color(1.0 / maxf(t.color.r, lo), 1.0 / maxf(t.color.g, lo), 1.0 / maxf(t.color.b, lo))


## 窗光投在地上的梯形光（2026-11-17 用户：窗光是从窗户往外地面投出一块梯形暖光，不是一圈圆）：上窄贴墙脚、下宽，往外淡出。
const WINDOW_SPILL := preload("res://assets/map_world/ambience/window_spill.png")


## 照地面的灯（2026-11-17 用户：灯只照亮灯泡周围一圈，不像灯更像光球）：用 2D 点光源，照的是物件本身的颜色
## （路、草、墙脚、人走到灯下脸也亮），不是在上面盖一层白雾。at 是 parent 坐标里的地面位置，radius 是世界单位半径。
## 所有地图在同一张画布上，点光源会照到别的图同位置的东西：加进 map_light 组，farm.gd 切地图时只开当前图的。
static func ground_light(parent: Node2D, at: Vector2, radius: float, color: Color, tex: Texture2D = null) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = tex if tex != null else light_texture()
	var gs := parent.global_scale.x if parent.is_inside_tree() else 1.0
	l.texture_scale = radius * 2.0 / float(l.texture.get_width()) / maxf(gs, 0.001)
	l.color = color
	l.energy = 0.0
	l.visible = false
	l.enabled = parent.can_process()   # 当前地图（或单独摆的地图）里新建的开着；别的图里的关着，farm.gd 切到那张图时再开（_enable_map_lights）
	l.position = at
	l.add_to_group("map_light")
	parent.add_child(l)
	return l

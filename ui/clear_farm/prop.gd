extends Node2D

var texture: Texture2D
var height := 64.0
var kind := "oak"
var phase := 0.0
var moving := false
var facing := Vector2.DOWN
var wind_material: ShaderMaterial
var foliage: Sprite2D
var anchor := Vector2.ZERO
## 主角分层行走图（2026-11-08，assets/characters/protagonist/<walk|run>_<层>.png，tools/art/characters/slice_characters.gd 切出）：
## 4×4 格、每格 96×128 源像素（世界里 24×32），行依次朝下、朝上、朝左、朝右；身体层原色，衣服层是灰度明暗，乘上 tints 的颜色。
## 以后换装改 tints（或换同排法的衣服层）；帽子、饰品按 anchors.json 的每帧头顶位置叠。没有这些图时照旧画单张 texture。
const Layers = preload("res://ui/clear_farm/seat_layers.gd")
const HERO_DIR := "res://assets/characters/protagonist/"
const UiMotionRef = preload("res://ui/components/ui_motion.gd")
const CharacterHeights = preload("res://runtime/character_heights.gd")
const HERO_FEMALE_DIR := "res://assets/characters/protagonist_female/"  # 女主角（2026-11-09），排法、分层和男主角一样
## 换装分层（2026-11-16，docs/art/主角部件分层_20261116.md）：从下到上 身体、下装、上衣、鞋、头发（帽子算发型）、脸部配饰（眼镜等）。
## hair 2026-11-16 从 body 拆出（tools/art/characters/split_hair.py，原色图，默认不染）；face 可缺（没戴配饰）。
const HERO_LAYERS := ["body", "bottom", "top", "shoes", "hairskin", "hair", "face"]
const OPTIONAL_LAYERS := ["hairskin", "face"]  # hairskin：新发型露出的额头皮肤（不染）
const HERO_CELL := Vector2(96, 128)
var running := false
const HERO_TINTS := {"body": Color.WHITE, "hairskin": Color.WHITE, "hair": Color.WHITE, "face": Color.WHITE, "top": Color("eee5cf"), "bottom": Color("3e4f78"), "shoes": Color("6a4a2f")}
var tints := HERO_TINTS.duplicate()
## 换装（2026-11-16，docs/art/主角部件分层_20261116.md）：每个部位选哪一件、什么颜色 {"hair": {"id": "02", "color": ""}, "top": …, "bottom": …, "shoes": …, "face": …}；
## 件号 "01"（或空）用角色目录根下的图，其余在 parts/<部位>_<件号>/；face 空＝没戴。颜色空＝这件的默认色（parts.json）。
var look := {}
const LAYER_SLOT := {"hair": "hair", "hairskin": "hair", "top": "top", "bottom": "bottom", "shoes": "shoes", "face": "face"}
const LOOK_SLOTS := ["hair", "top", "bottom", "shoes", "face"]
var hero := {}  # {"walk": {层: Texture2D}, "run": {...}, "work_<工具>": {...}, "carry": {...}, "anchors": anchors.json}

## 干活动作（2026-11-10 主管派工）：work_<工具>_<层>.png，4×4 格、每格 224×224 源像素（世界里 56×56），脚底线离格子底 WORK_FOOT 像素；
## 行和走路图一样（下、上、左、右），每行 4 帧、每帧 0.1 秒，第 3 帧工具着地（男主角依次是准备、举起、落下、收回，女主角第 1 帧就举起），地面和东西在“落下”那一帧（第 3 帧）才变。
## 衣服层照走路图乘 tints；工具的金属部分单独一层 metal（tools/art/characters/split_tool_metal.gd 从身体层拆出），按工具等级乘 TIER_TINTS，
## 木柄和人不变。镰刀（scythe）2026-11-12 起用上（开局有镰刀）。钓竿、捕虫网各级是不同材料，不按等级换色。
const WORK_TOOLS := ["hoe", "pickaxe", "axe", "watering_can", "rod", "net", "scythe"]
## 不是工具、但也按干活动作那套播的动作（2026-11-13 吃东西）：排法同 work_<工具>（4 行都是朝下那一行），有图才有。
const EXTRA_ACTIONS := ["eat", "drink"]
var charge_tool := ""  ## 正在蓄力的工具（举着停在最高点）；空是没在蓄力（farm.gd 的工具手感）
const WORK_LAYERS := ["body", "bottom", "top", "shoes", "hairskin", "hair", "face", "metal"]
const WORK_CELL := Vector2(224, 224)
const WORK_FOOT := 28.0
const WORK_FRAMES := 4  ## 旧图的帧数（帧表里没有这个帧数时平均分）
const WORK_FRAME_TIME := 0.1
const WORK_HIT_FRAME := 2
## 帧表（2026-11-12 用户嫌主角动作僵、帧少）：每把工具按图的帧数（图宽 / 格宽，4 帧或 8 帧）取一行——每帧停多久（秒）、哪一帧打中，
## 和打中时出什么特效。挥下快、举起慢、最高点停一下、打中那帧顿一下（停得比别的帧长）。美术出新图时可在图的目录放
## actions.json 覆盖（格式同这里：{"hoe": {"8": {"time": [...], "hit": 4}}}），不改代码。开发定·暂定。
## 8 帧照美术会话说明（art_work/hero_motion_20261112/README.md“帧的用法”）：蓄力、举起、最高点、挥下、打中、余势、收回、站稳，
## 第 4 帧（从 0 数）一开始结算、出特效；浇水、捕虫网、镰刀、钓竿也是第 4 帧。
## 2026-11-16 主管定四把工具统一节奏（打中瞬间都在 0.22 秒）：起手 0.1、挥 0.12、打中停 0.05、收 0.1；镰刀身体只有 3 帧，打中停和收并成最后一帧
const SWING_4 := [0.1, 0.12, 0.05, 0.1]
const SWING_3 := [0.1, 0.12, 0.15]
const ACTION_TABLE := {
	"hoe": {"fx": "dirt", "4": {"time": SWING_4, "hit": 2}, "8": {"time": [0.06, 0.08, 0.11, 0.04, 0.10, 0.05, 0.06, 0.05], "hit": 4}},
	"axe": {"fx": "wood", "3": {"time": SWING_3, "hit": 2}, "4": {"time": SWING_4, "hit": 2}, "8": {"time": [0.06, 0.08, 0.11, 0.04, 0.10, 0.05, 0.06, 0.05], "hit": 4}},
	"pickaxe": {"fx": "spark", "4": {"time": SWING_4, "hit": 2}, "8": {"time": [0.06, 0.08, 0.11, 0.04, 0.10, 0.05, 0.06, 0.05], "hit": 4}},
	# 镰刀 2026-11-14 用户：像星露谷那样快速往前一划（图换成站直快速横挥一刀，art_work/hero_scythe_20261114）：整套约 0.3 秒，划中那帧顿一下
	"scythe": {"fx": "grass", "4": {"time": [0.07, 0.1, 0.1, 0.09], "hit": 2}, "8": {"time": [0.03, 0.04, 0.03, 0.03, 0.07, 0.04, 0.04, 0.04], "hit": 4},
		# 2026-11-16 用户定新挥法（单手，朝下画面左→右横扫、朝上右→左、朝右上→下、朝左下→上）：蓄、挥起、挥中、挥到底、收、站，整套约 0.27 秒；
		# 挥中那帧割到；挥起那帧发 swish（farm 放破风声 net_swing），挥的几帧画一道渐隐的弧形残影（_draw_swing_trail）
		"6": {"time": [0.06, 0.035, 0.03, 0.04, 0.05, 0.05], "hit": 2, "events": {"1": "swish"}},
		# 2026-11-16 用户定（参考别的农场游戏的做法）：身体每个方向 3 帧（起手、挥中、收），镰刀是一张单图由程序绕手转（tool_swing.json），
		# 刀光沿刀尖轨迹画；开播就发 swish 放破风声，整套约 0.25 秒
		"3": {"time": SWING_3, "hit": 2, "events": {"0": "swish"}}},
	"watering_can": {"fx": "splash", "4": {"time": [0.1, 0.14, 0.2, 0.12], "hit": 2}, "8": {"time": [0.06, 0.08, 0.11, 0.04, 0.10, 0.05, 0.06, 0.05], "hit": 4}},
	"net": {"fx": "", "4": {"time": SWING_4, "hit": 2}, "8": {"time": [0.06, 0.08, 0.11, 0.04, 0.10, 0.05, 0.06, 0.05], "hit": 4}},
	"rod": {"fx": "", "4": {"time": [0.1, 0.16, 0.1, 0.12], "hit": 2}, "8": {"time": [0.06, 0.08, 0.11, 0.04, 0.10, 0.05, 0.06, 0.05], "hit": 4}},
	# 吃东西（2026-11-13，时长对声音会话的音效：嚼三下在 0、0.23、0.47 秒，0.95 秒吞下，1.4 秒吃完提示，都从第 3 帧开头算）：
	# 拿起、举到嘴边、嚼第一下、嚼第二下、嚼第三下、手放下、吞下、拍肚子；“打中”在第 8 帧开头（吃完才结算体力，同时放吃完提示），
	# events 是哪一帧开头发 action_event（bite：开始嚼，一次调 eat_bite 放完三下；swallow：吞下）
	"eat": {"fx": "", "8": {"time": [0.15, 0.2, 0.23, 0.24, 0.23, 0.25, 0.45, 0.3], "hit": 7, "events": {"2": "bite", "6": "swallow"}}},
	# 喝（汤以外的茶、果汁、牛奶等，和 audio_manager.is_drink 一样认；三口咕咚在 0、0.3、0.62 秒，1.05 秒喝完提示，不另放吞下）：
	# 端起、举到嘴边、喝第一口、第二口、第三口、放下、呼一口气、满足；“打中”在第 7 帧开头
	"drink": {"fx": "", "8": {"time": [0.15, 0.2, 0.3, 0.32, 0.23, 0.2, 0.2, 0.25], "hit": 6, "events": {"2": "bite"}}},
}
## 走一整圈（走路图一行从头到尾）走多远（世界单位）：按走过的路换帧，跑得快帧换得快，撞墙原地不动就不迈腿。
## 走路 2026-11-14 用户嫌像在跑：图换成放松的走路（hero_walk4），步频定在每秒约 2.6 步（原来 4 步，倒腾得像小跑）。
## 2026-11-16 走速从 78 改成 30 单位/秒（用户定：速度按格对齐星露谷），一圈跟着从 60 收到 24：30÷24=1.25 圈/秒，每秒 2.5 步，步频不变；
## 跑 75 单位/秒、一圈 42：每秒约 3.6 步（原来 115 时 5.5 步），不用动。
const WALK_STRIDE := 24.0
const RUN_STRIDE := 42.0
var walk_dist := 0.0  ## 累计走过的路（farm 每帧加上真正挪动的距离）
var _table_override := {}
signal action_hit(tool_id: String)  ## 打中那一帧（farm 出特效、震一下）
signal action_event(tool_id: String, event: String)  ## 帧表 events 里的时刻（吃东西的 bite 咬一口、swallow 吞下）
## 各级金属颜色（普通、铜、铁、银、金、钨、钛）：从各级工具图标逐点量出（split_tool_metal.gd 打印），开发定·暂定
const TIER_TINTS := [Color(1, 1, 1), Color(1.46, 0.92, 0.54), Color(0.86, 1.02, 1.14), Color(1.54, 1.25, 0.45), Color(1.12, 1.34, 1.48)]  ## 五级：普通、铜、铁、金、铂（2026-11-17 由七级的第 1、2、3、5、7 项留下）
const TIERED := ["hoe", "pickaxe", "axe", "watering_can"]
var action := ""          # 正在播的工具动作（工具 id），空是没在干活
var action_time := 0.0
var action_tint := Color.WHITE
var action_level := 0  ## 手上工具的等级（0 是 1 级），程序转的工具按它取这一级的图（2026-11-16）
var recoil := Vector2.ZERO  ## 工具打中后的回弹（2026-11-15 打击感，hit_feel.gd 每帧给），干活图整体偏这么多世界单位
## 举着的东西（快捷栏选中的不是工具时是它的背包图标；钓到鱼时一会儿是鱼）：用“双手举起走路”图 carry_<层>.png（2026-11-10 画好，
## tools/art/characters/slice_hero_carry.gd 切，排法、分层和走路图一样）走和站，东西画在 anchors.json 的 "carry" 每帧最高点（手或头顶）上方。
## 没有这套图时照常走路、东西浮在头顶。
var overhead: Texture2D
const OVERHEAD_SIZE := 12.0
## 捧在胸前看（2026-11-13，主管转用户：钓到鱼举过头顶和星露谷一样，换成捧在手里低头看）：
## 取得物品时用朝前的抬物、低头两帧；用原有计时驱动画面。
var hold_low := false:
	set(value):
		if hold_low == value: return
		hold_low = value
		hold_low_frame = 0
		queue_redraw()
var hold_low_frame := 0
var overhead_size := OVERHEAD_SIZE  ## 举着的东西按长边缩到多大；钓到鱼时放大到约头的 1.5 倍（ui/clear_farm/fishing_view.gd）

## 钓鱼动作（2026-11-11 钓鱼打磨）：fish_pose 是 "cast"（抛竿，fish_time 从 0 走到 CAST_TIME）、"wait"（等鱼，竿尖轻晃）、"hook"（咬钩提竿）、
## "fight"（搏鱼，fish_bend 0～1 是竿子弯多少）、"lift"（把鱼拉出水），空是不在钓鱼。
## 有 fishcast_<层>.png、fishwait_<层>.png（art_work/fishing_20261111 出图，排法同 work_<工具>：4 行 × 4 列、每格 224×224）就用，
## 竿尖位置读 anchors.json 的 fishcast_tip、fishwait_tip；没有图时占位：走路图站姿加程序画的竿，按朝向伸出、等鱼时轻晃、搏鱼时弯。
var fish_pose := ""
## 手里这根竿的颜色（2026-11-12，地图上看得出拿的哪根竿）：钓鱼动作图里的竿子按 <图>_rod.png 遮罩叠一层这个颜色；透明是不换色。
var rod_color := Color(0, 0, 0, 0)
## 手里是哪根竿（2026-11-16 钓竿改成人和竿分开）：bamboo 竹竿、wa 和竿、glass 玻璃钢竿、carbon 碳素竿；farm 按竿的名字设
var rod_kind := "bamboo"
static var ROD_KINDS: Dictionary = preload("res://runtime/rule_tables.gd").fishing_gear().world_rod_art
var fish_time := 0.0
var fish_bend := 0.0
const CAST_TIME := 0.5
## 收鱼（2026-11-12）：stash_<层>.png 四帧（举过头顶、捧到胸前、往身侧一收、拍手），每帧这么久。
const STASH_FRAME := 0.24
const CAST_RELEASE := 0.3  ## 抛竿到这一刻浮漂离开竿尖
const ROD_LENGTH := 27.0
const ROD_HANDS := [Vector2(2, -10), Vector2(-2, -14), Vector2(-5, -11), Vector2(5, -11)]  ## 下、上、左、右：握竿的手（脚底为原点，世界单位）
const ROD_DARK := Color("4a2f1c")
const ROD_LIGHT := Color("b8875a")
const ROD_SKIN := Color("f1c9a2")
## 2026-11-12 用户：地图上的竿不许程序变形（有断开感）——有正式图时只按状态挑整根画好的帧（等鱼直、咬钩提起、微弯、大弯），不再切网格晃。

## 坐姿（2026-11-12 座位，家园会话；方案 docs/gameplay/座位与坐下.md）：seat_pose 是 chair 坐椅子、floor 坐地上（跪坐）、lie 躺、bath 泡汤，空是没坐；
## seat_face 是朝向（躺是床的朝向）；seat_point 是坐点（腰；躺是头正中；泡汤是水面）相对节点原点的位置——节点放在家具脚底稍后，
## 好排在家具前面、前挡后面（前挡由界面另画）。姿势只有一套，所有家具套用（主管定）。
## 正式图：pose_<层>.png（美术会话切好，见下面 _pose_slot）；
## 没有时占位：走路图这个朝向的站姿，坐、跪裁到腰下一点，躺只画头和肩（横着的床转 90 度），泡汤裁到胸口。
const SEAT_ROWS := {"down": 0, "up": 1, "left": 2, "right": 3}
const SEAT_POINT := {"chair": Vector2(48, 76), "floor": Vector2(48, 76), "lie": Vector2(48, 30), "bath": Vector2(48, 64)}  ## 占位：走路图里坐点在哪（源像素）
const SEAT_CROP := {"chair": 86.0, "floor": 86.0, "lie": 58.0, "bath": 66.0}  ## 占位：走路图裁到第几行
var seat_pose := ""
var seat_face := "down"
var seat_point := Vector2.ZERO


## 正式坐姿图 pose_<层>.png：768×128，8 格每格 96×128，依次 0 坐椅子朝下、1 坐椅子朝上、2 坐椅子侧面、3 躺着、4 跪坐朝下、5 跪坐朝上、6 泡汤、7 空；
## 衣服层灰度乘 tints；对位点读 pose_anchors.json（格内像素，画的时候除以 4）：坐椅子 seat 是屁股底边（对椅面）、跪坐 ground 是着地线（对坐垫面）、
## 躺着 head 是头中心（对枕头）、泡汤 water 是水面；侧坐 faces 记画的方向，另一边左右翻转。呼吸起伏由程序上下挪一点。
func _pose_slot() -> Array:
	match seat_pose:
		"chair", "floor": return [0 if seat_face == "down" else 1 if seat_face == "up" else 2, "chair_" + ("down" if seat_face == "down" else "up" if seat_face == "up" else "side")]
		"lie": return [3, "lie"]
		"bath": return [6, "bath"]
	return [7, "empty"]



## 坐到椅子类座位（seat_pose 是 chair）上、有坐椅子的姿势图时用它（屁股对凳面）；坐垫共用四向坐姿。
func chair_sit() -> bool:
	return seat_pose in ["chair","floor"] and hero.has("chair") and hero.has("chair_anchors") and not (hero.chair_anchors.get(_pose_slot()[1], {}) as Dictionary).is_empty()


const LIE_ANCHORS := "res://assets/characters/lie_anchors.json"
## 躺在朝下的床上、有躺床的新图时用它（头对枕头；被子是床的前挡，露在被子外的那格由 farm 画在被子上面）
func lie_art() -> bool:
	return seat_pose == "lie" and seat_face == "down" and hero.has("lie") and hero.has("lie_anchors") and (hero.lie_anchors.get("lie", {}) as Dictionary).has("head")


## 这一格画在哪：[变换, 画在哪]；cell_i 第几格
func _lie_geom() -> Array:
	var a: Dictionary = hero.lie_anchors.lie
	var at := Vector2(float(a.head[0]), float(a.head[1]))
	return [Transform2D(0.0, Vector2.ONE * body_scale(), 0.0, seat_point + Vector2(0, sin(phase * 1.6) * 0.4)), Rect2(-at / 4.0, HERO_CELL / 4.0)]


func _draw_lie_cell(i: int) -> void:
	var g := _lie_geom()
	draw_set_transform_matrix(g[0])
	var src := Rect2(Vector2(i * HERO_CELL.x, 0), HERO_CELL)
	if hero.lie.has("flat"): draw_texture_rect_region(hero.lie.body, g[1], src)
	else:
		for layer in HERO_LAYERS:
			if hero.lie.has(layer): draw_texture_rect_region(hero.lie[layer], g[1], src, _tint_of(hero.lie, layer))
	draw_set_transform(Vector2.ZERO)


## 露在被子外面的头、肩、手臂（第 1 格）：[[图, 变换, 画在哪, 取图里哪块]]，farm 画在被子上面（整张的 lie.png 才有；分层的按层各一件）
func over_parts() -> Array:
	if not layer_seat.is_empty() or not lie_art(): return []
	var tex: Texture2D = hero.lie.get("body")
	if tex == null or tex.get_width() < int(HERO_CELL.x) * 2: return []
	var g := _lie_geom()
	var src := Rect2(Vector2(HERO_CELL.x, 0), HERO_CELL)
	if hero.lie.has("flat"): return [[tex, g[0], g[1], src, 1.0]]
	var out := []
	for layer in HERO_LAYERS:
		if hero.lie.has(layer): out.append([hero.lie[layer], g[0], g[1], src, 1.0])
	return out


## ---------- 主角按类别的分层坐卧姿势（2026-11-16 主管：主角要换装——发型含帽子、上衣、下装、鞋、眼镜——坐卧不按家具一张张画，
## 改成“方向×类别”共用、按部件分层，家具用家具自己的图和前挡；接口见 docs/art/坐卧分层_20261121.md）----------
## 文件在 hero_dir：坐 sit_<类别>_<层>.png（类别 low/mid/high）、正在坐下 sit_<类别>_in_<层>.png；躺 lie_<层>.png、lie_edge_<层>.png、lie_in_<层>.png。
## 每张 4 格横排：0 朝下、1 朝上、2 朝左、3 朝右，每格大小 cat_anchors.json 的 cell。对位 cat_anchors.json：
## {"layers": [层名…（从下往上画）], "cell": [宽, 高], "low": {"down": {"seat": [列, 屁股底边行], "feet": 脚底行}, …}, "mid": …, "high": …,
##  "bed": {"down": {"head": [列, 行]}, …}}。层按玩家选的颜色染（tints 里有这层就乘，没有照原色）。
var layer_seat := {}
var layer_origin := Vector2.ZERO  ## 占座表原点，用来跟随拉椅的位移
var seat_cat := ""              ## farm 给：这个座位的类别（Seats.category）
var seated_t := 0.0             ## 坐下、躺下以后过了几秒（换过渡帧、回弹用）
var hero_dir := HERO_DIR
var _cat_cache := {}
const CAT_ANCHORS := "cat_anchors.json"
const CAT_FACES := ["down", "up", "left", "right"]


func _cat_anchors() -> Dictionary:
	var key := hero_dir + CAT_ANCHORS
	if not _cat_cache.has(key):
		var d = JSON.parse_string(FileAccess.get_file_as_string(key)) if FileAccess.file_exists(key) else null
		_cat_cache[key] = d if d is Dictionary else {}
	return _cat_cache[key]


## 睡衣（2026-11-19，docs/gameplay/主角换睡衣.md）：farm 给——在自家床上（坐床沿、躺下、躺平、起床）为 true。
## 躺床三张表的上衣、下装换成 parts/top_pajama、parts/bottom_pajama（整色图，不按玩家选的颜色染），鞋不画（光脚）；发型、眼镜照旧。
const PAJAMA_ID := "pajama"
var sleepwear := false:
	set(value):
		if sleepwear != value:
			sleepwear = value
			queue_redraw()
## farm 给：早上起床，躺床那几张倒着放（躺平 → 正在起身 → 坐床沿），seated_t 从 0 重新算
var rising := false


func _pajama_on(name: String) -> bool:
	return sleepwear and seat_cat == "bed" and ResourceLoader.exists(hero_dir + "parts/top_%s/%s_top.png" % [PAJAMA_ID, name])


## 一张分层图（sit_mid、sit_mid_in、lie_edge…）的各层：{层: 图}；层不齐返回 {}
func _cat_sheet(name: String) -> Dictionary:
	var pj := _pajama_on(name)
	var wear := look
	if pj:
		wear = look.duplicate()
		wear["top"] = {"id": PAJAMA_ID}
		wear["bottom"] = {"id": PAJAMA_ID}
	var key := hero_dir + name + JSON.stringify(wear)
	if not _cat_cache.has(key):
		var layers := {}
		var optional: Array = _cat_anchors().get("optional", OPTIONAL_LAYERS)
		for layer in _cat_anchors().get("layers", []):
			if pj and str(layer) == "shoes": continue  # 穿睡衣光脚
			var path := layer_path(hero_dir, name, str(layer), wear)
			if path == "" or not ResourceLoader.exists(path):
				if str(layer) in optional: continue
				layers = {}
				break
			layers[str(layer)] = load(path)
			_mark_fallback(layers, str(layer), path, hero_dir, wear)
			if pj and path.contains("/parts/%s_%s/" % [str(layer), PAJAMA_ID]):
				if not layers.has("plain"): layers["plain"] = []
				layers["plain"].append(str(layer))
		_cat_cache[key] = layers
	return _cat_cache[key]


## 现在坐卧用不用按类别的分层姿势（有这一类、这个朝向的对位和最终那张）
func cat_ready() -> bool:
	if seat_cat == "" or seat_pose == "": return false
	var a: Dictionary = _cat_anchors().get(seat_cat, {}).get(seat_face, {})
	return not a.is_empty() and not _cat_sheet(_cat_base()).is_empty()


func _cat_base() -> String:
	return "lie" if seat_cat == "bed" else "sit_" + seat_cat


## 这一刻画哪张：坐 0.15 秒 _in；躺 0.25 秒 _edge、0.25 秒 _in；然后最终那张（缺过渡帧直接最终那张）
func cat_frame() -> String:
	var base := _cat_base()
	if seat_cat == "bed" and rising:  # 起床：倒着放，0.25 秒正在起身、再 0.25 秒坐床沿
		if seated_t < 0.25 and not _cat_sheet(base + "_in").is_empty(): return base + "_in"
		if not _cat_sheet(base + "_edge").is_empty(): return base + "_edge"
		return base
	if seat_cat == "bed":
		if seated_t < 0.25 and not _cat_sheet(base + "_edge").is_empty(): return base + "_edge"
		if seated_t < 0.5 and not _cat_sheet(base + "_in").is_empty(): return base + "_in"
		return base
	if seated_t < 0.15 and not _cat_sheet(base + "_in").is_empty(): return base + "_in"
	return base


## 画在哪：[变换, 画在哪, 取图里哪块]（节点自己的坐标）
func _cat_geom() -> Array:
	var anchors := _cat_anchors()
	var a: Dictionary = anchors.get(seat_cat, {}).get(seat_face, {})
	var cell := Vector2(anchors.get("cell", [96, 128])[0], anchors.get("cell", [96, 128])[1])
	var at := Vector2(a.head[0], a.head[1]) if seat_cat == "bed" else Vector2(a.seat[0], a.seat[1])
	var settle := seated_t - (0.5 if seat_cat == "bed" else 0.15)
	var bounce := 0.4 * sin(clampf(settle / 0.22, 0.0, 1.0) * PI) if settle > 0.0 and not rising and not UiMotionRef.reduced else 0.0
	var i := maxi(0, CAT_FACES.find(seat_face))
	return [Transform2D(0.0, Vector2.ONE * body_scale(), 0.0, seat_point + Vector2(0, bounce)), Rect2(-at / 4.0, cell / 4.0), Rect2(Vector2(i * cell.x, 0), cell)]


## 换装件有自己的一套按椅高绘制的四向图；有换件时整套取同一张表，防止袖口或鞋错位。
func layer_for(seat: Dictionary) -> Dictionary:
	return Layers.bind(seat, "protagonist_female" if hero_dir == HERO_FEMALE_DIR else "protagonist")


func layer_parts() -> Array:
	if layer_seat.is_empty() or seat_pose == "": return []
	var sheet: Dictionary
	var g := []
	var slot := _pose_slot()
	var id := "protagonist_female" if hero_dir == HERO_FEMALE_DIR else "protagonist"
	var chair := seat_pose in ["chair","floor"]
	if seat_pose == "lie":
		if not hero.has("pose") or (cat_ready() and cat_frame() != "lie"): return []
		sheet = hero.pose
		g = Layers.sleeping(layer_seat, _layer_textures(sheet), body_scale())
	else:
		var custom := str(look.get("face", {}).get("id", "")) != ""
		for part in LOOK_SLOTS:
			if str(look.get(part, {}).get("id", "")) not in ["", "01"]: custom = true
		var use_cat := chair and cat_ready() and (custom or not chair_sit() or cat_frame().ends_with("_in"))
		var cell := Vector2i(HERO_CELL)
		var px := 0.25 * body_scale()
		var mirrored := false
		var anchor: Dictionary
		var i: int = slot[0]
		if use_cat:
			sheet = _cat_sheet(cat_frame())
			var a := _cat_anchors()
			cell = Vector2i(a.cell[0], a.cell[1])
			anchor = a[seat_cat][seat_face]
			i = CAT_FACES.find(seat_face)
		elif chair_sit():
			sheet = hero.chair
			anchor = hero.chair_anchors[slot[1]]
			var raw: Dictionary = preload("res://ui/clear_farm/npc_sprite.gd")._anchors_of(id, "res://assets/characters/chair_anchors.json")
			px = float(raw.scale) * body_scale()
			mirrored = i == 2 and seat_face != str(anchor.get("faces", "right"))
		else: return []
		var xy: Array = anchor.get("seat", [48, anchor.get("ground", 126)])
		g = Layers.seated(layer_seat, seat_face, _layer_textures(sheet), Rect2i(Vector2i(i*cell.x,0),cell), Vector2(xy[0],xy[1]), px, mirrored, chair)
	if g.is_empty(): return []
	g[0] = (g[0] as Transform2D).translated(seat_point - layer_origin)
	var parts := []
	for l in HERO_LAYERS:
		if sheet.has(l): parts.append([sheet[l], g[0], g[1], g[2], _tint_of(sheet,l)])
	return parts


func _layer_textures(sheet: Dictionary) -> Array:
	var textures := []
	for l in HERO_LAYERS:
		if sheet.has(l): textures.append(sheet[l])
	return textures


func _draw_seated() -> void:
	var parts := layer_parts()
	if not parts.is_empty():
		draw_set_transform_matrix(parts[0][1])
		for p in parts: draw_texture_rect_region(p[0], p[2], p[3], p[4])
		draw_set_transform(Vector2.ZERO)
		return
	var cell := HERO_CELL / 4.0
	if cat_ready():
		var g := _cat_geom()
		var sheet := _cat_sheet(cat_frame())
		draw_set_transform_matrix(g[0])
		for layer in _cat_anchors().get("layers", []):
			if sheet.has(str(layer)): draw_texture_rect_region(sheet[str(layer)], g[1], g[2], _tint_of(sheet, str(layer)))
		draw_set_transform(Vector2.ZERO)
		return
	if lie_art():
		_draw_lie_cell(0)
		return
	if chair_sit():
		var slot := _pose_slot()
		var a: Dictionary = hero.chair_anchors.get(slot[1], {})
		var at := Vector2(float(a.seat[0]), float(a.seat[1])) if a.has("seat") else Vector2(48, 105)
		var flip := seat_face in ["left", "right"] and seat_face != str(a.get("faces", "right"))
		draw_set_transform(seat_point + Vector2(0, sin(phase * 1.6) * 0.4), 0.0, (Vector2(-1, 1) if flip else Vector2.ONE) * body_scale())
		var src := Rect2(Vector2(int(slot[0]) * HERO_CELL.x, 0), HERO_CELL)
		if hero.chair.has("flat"): draw_texture_rect_region(hero.chair.body, Rect2(-at / 4.0, cell), src)
		else:
			for layer in HERO_LAYERS:
				if hero.chair.has(layer): draw_texture_rect_region(hero.chair[layer], Rect2(-at / 4.0, cell), src, _tint_of(hero.chair, layer))
		draw_set_transform(Vector2.ZERO)
		return
	if hero.has("pose") and hero.has("pose_anchors"):
		var slot := _pose_slot()
		var a: Dictionary = hero.pose_anchors.get(slot[1], {})
		var at := Vector2(48, 105)
		if a.has("seat"): at = Vector2(float(a.seat[0]), float(a.seat[1]))
		elif a.has("head"): at = Vector2(float(a.head[0]), float(a.head[1]))
		elif a.has("ground"): at = Vector2(48, float(a.ground))
		elif a.has("water"): at = Vector2(48, float(a.water))
		var flip := seat_pose == "chair" and seat_face in ["left", "right"] and seat_face != str(a.get("faces", "right"))
		var breath := sin(phase * 1.6) * 0.4
		var rot := 0.0
		if seat_pose == "lie" and seat_face in ["left", "right"]: rot = PI / 2.0 if seat_face == "left" else -PI / 2.0
		draw_set_transform(seat_point + Vector2(0, breath), rot, (Vector2(-1, 1) if flip else Vector2.ONE) * body_scale())
		for layer in HERO_LAYERS:
			if hero.pose.has(layer): draw_texture_rect_region(hero.pose[layer], Rect2(-at / 4.0, cell), Rect2(Vector2(int(slot[0]) * HERO_CELL.x, 0), HERO_CELL), _tint_of(hero.pose, layer))
		draw_set_transform(Vector2.ZERO)
		return
	# 没有正式图（女主角、别的人物等）：走路图这个朝向的站姿占位
	var row: int = SEAT_ROWS.get(seat_face, 0)
	var point: Vector2 = SEAT_POINT.get(seat_pose, Vector2(48, 76))
	var crop: float = SEAT_CROP.get(seat_pose, 86.0)
	var src_row := row
	if seat_pose == "floor" and row >= 2: src_row = 0
	if seat_pose == "lie": src_row = 1 if seat_face == "up" else 0
	var src := Rect2(Vector2(0, src_row * HERO_CELL.y), Vector2(HERO_CELL.x, crop))
	var dest := Rect2(-point / 4.0, src.size / 4.0)
	if seat_pose == "lie" and seat_face in ["left", "right"]:
		draw_set_transform(seat_point, PI / 2.0 if seat_face == "left" else -PI / 2.0, (Vector2.ONE) * body_scale())
	else:
		draw_set_transform(seat_point, 0.0, (Vector2.ONE) * body_scale())
	for layer in HERO_LAYERS:
		if hero["walk"].has(layer): draw_texture_rect_region(hero["walk"][layer], dest, src, _tint_of(hero["walk"], layer))
	draw_set_transform(Vector2.ZERO)


## 男主角或女主角的分层图：{"walk": {层: 图}, "run": {...}, "work_<工具>": {...}, "carry": {...}, "anchors": {...}}；缺哪张就少那一套。
## 一层图的路径：换装部位按 look 取 parts/<部位>_<件号>/，没有这张就退回默认（根目录）；face 没戴返回 ""。
static func layer_path(dir: String, sheet: String, layer: String, look_value: Dictionary) -> String:
	var root := dir + "%s_%s.png" % [sheet, layer]
	var slot: String = LAYER_SLOT.get(layer, "")
	if slot == "": return root
	var pick = look_value.get(slot, {})
	var id := str(pick.get("id", "")) if pick is Dictionary else ""
	if slot == "face" and id == "": return ""
	if slot != "face" and (id == "" or id == "01"): return root  # 脸部配饰没有默认件，件号都在 parts/face_<件号>/
	var part := dir + "parts/%s_%s/%s_%s.png" % [slot, id, sheet, layer]
	if ResourceLoader.exists(part): return part
	return "" if slot == "face" or layer == "hairskin" else root


## 选了别的件、这张表却没有那件的图、退回默认图的层（裹浴巾时新上衣没有浴巾图）：记在 layers["fallback"]，画的时候用默认色，
## 免得默认的浴巾被染成新上衣的颜色。
static func _mark_fallback(layers: Dictionary, layer: String, path: String, dir: String, look_value: Dictionary) -> void:
	var slot: String = LAYER_SLOT.get(layer, "")
	if slot == "" or slot == "face" or path.contains("/parts/"): return
	var pick = look_value.get(slot, {})
	var id := str(pick.get("id", "")) if pick is Dictionary else ""
	if id != "" and id != "01":
		if not layers.has("fallback"): layers["fallback"] = []
		layers["fallback"].append(layer)


## 这张表这一层画什么颜色：退回默认图的层用默认色，其余按玩家的外观
func _tint_of(layers: Dictionary, layer: String) -> Color:
	if layer in layers.get("plain", []): return Color.WHITE  # 睡衣是整色图
	if layer in layers.get("fallback", []): return HERO_TINTS.get(layer, Color.WHITE)
	return tints.get(layer, Color.WHITE)


## 部件清单（parts.json）：{"hair": [{"id": "01", "color": "", "icon": "…"}, …], …}；没有这个文件只有默认一件
static func parts_of(gender: String) -> Dictionary:
	var path := (HERO_FEMALE_DIR if gender == "female" else HERO_DIR) + "parts.json"
	var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return d if d is Dictionary else {}


## 按外观算各层颜色：选了颜色用选的，没选用这件在 parts.json 里的默认色，再没有用 HERO_TINTS
static func look_tints(gender: String, look_value: Dictionary) -> Dictionary:
	var out := HERO_TINTS.duplicate()
	var parts := parts_of(gender)
	for slot in LOOK_SLOTS:
		var pick = look_value.get(slot, {})
		var id := str(pick.get("id", "01")) if pick is Dictionary else "01"
		var color := str(pick.get("color", "")) if pick is Dictionary else ""
		if color == "":
			for item in parts.get(slot, []):
				if item is Dictionary and str(item.get("id", "")) == id: color = str(item.get("color", ""))
		if color != "" and Color.html_is_valid(color): out[slot] = Color(color)
	return out


static func load_hero(gender: String, look_value := {}) -> Dictionary:
	var out := {}
	var dir := HERO_FEMALE_DIR if gender == "female" else HERO_DIR
	for sheet in ["walk", "run", "carry", "hold_low", "fishcast", "fishwait", "stash", "pose", "walk_towel", "chair", "lie", "pickup"]:
		var layers := {}
		for layer in HERO_LAYERS:
			var path := layer_path(dir, sheet, layer, look_value)
			if path != "" and ResourceLoader.exists(path):
				layers[layer] = load(path)
				_mark_fallback(layers, layer, path, dir, look_value)
		if HERO_LAYERS.all(func(l): return l in OPTIONAL_LAYERS or layers.has(l)): out[sheet] = layers
		if ResourceLoader.exists(dir + "%s_rod.png" % sheet): out[sheet + "_rod"] = load(dir + "%s_rod.png" % sheet)  # 竿子遮罩（tools/art/fishing/rod_masks.py）
	# 裹浴巾的走路图：美术给的是整张不分层的 walk_towel.png（排法、格子同 walk_<层>.png，2026-11-16）；分层的齐了优先用分层的
	if not out.has("walk_towel") and ResourceLoader.exists(dir + "walk_towel.png"): out["walk_towel"] = {"body": load(dir + "walk_towel.png"), "flat": true}
	for tool_id in WORK_TOOLS + EXTRA_ACTIONS:
		var layers := {}
		for layer in WORK_LAYERS:
			var path := layer_path(dir, "work_" + tool_id, layer, look_value)
			if path != "" and ResourceLoader.exists(path):
				layers[layer] = load(path)
				_mark_fallback(layers, layer, path, dir, look_value)
		if HERO_LAYERS.all(func(l): return l in OPTIONAL_LAYERS or layers.has(l)): out["work_" + tool_id] = layers
	if FileAccess.file_exists(dir + "anchors.json"):
		var anchors = JSON.parse_string(FileAccess.get_file_as_string(dir + "anchors.json"))
		if anchors is Dictionary: out["anchors"] = anchors
	# 程序转的工具（2026-11-16 镰刀）：tool_swing.json 每把工具一份——工具单图、握点、每个方向每帧手的位置、从哪个角度扫到哪个角度
	if FileAccess.file_exists(dir + "tool_swing.json"):
		var swing = JSON.parse_string(FileAccess.get_file_as_string(dir + "tool_swing.json"))
		if swing is Dictionary:
			for tool_id in swing:
				var sw: Dictionary = swing[tool_id]
				if ResourceLoader.exists(str(sw.get("sprite", ""))): sw["texture"] = load(str(sw.sprite))
				sw["tiers"] = _tier_textures(str(sw.get("sprite", "")))
				# 几个角度的图（2026-11-16 用户：挥到不同角度工具要有透视变化）：views.<名> 各自 sprite、grip、tip_angle、scale
				for vname in sw.get("views", {}):
					var v: Dictionary = sw.views[vname]
					if ResourceLoader.exists(str(v.get("sprite", ""))): v["texture"] = load(str(v.sprite))
					v["tiers"] = _tier_textures(str(v.get("sprite", "")))
			out["tool_swing"] = swing
	# 坐姿对位点（美术会话 2026-11-12，assets/characters/pose_anchors.json）：每个人物一份，主角、女主角各自的键
	var poses: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/pose_anchors.json")) if FileAccess.file_exists("res://assets/characters/pose_anchors.json") else null
	if poses is Dictionary and poses.get("protagonist_female" if gender == "female" else "protagonist") is Dictionary: out["pose_anchors"] = poses["protagonist_female" if gender == "female" else "protagonist"]
	# 坐椅子的姿势图（2026-11-16 美术交的，同村民 npc_sprite.gd 的 chair.png）：分层 chair_<层>.png 或整张 chair.png，对位点 chair_anchors.json（转成三格各一份）
	if not out.has("chair") and ResourceLoader.exists(dir + "chair.png"): out["chair"] = {"body": load(dir + "chair.png"), "flat": true}
	# 躺床的新图（同村民 lie.png：第 0 格整个人、第 1 格露在被子外的头肩手臂），对位点 lie_anchors.json
	if not out.has("lie") and ResourceLoader.exists(dir + "lie.png"): out["lie"] = {"body": load(dir + "lie.png"), "flat": true}
	var lies: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIE_ANCHORS)) if FileAccess.file_exists(LIE_ANCHORS) else null
	if lies is Dictionary and lies.get("protagonist_female" if gender == "female" else "protagonist") is Dictionary: out["lie_anchors"] = lies["protagonist_female" if gender == "female" else "protagonist"]
	var chair_a: Dictionary = load("res://ui/clear_farm/npc_sprite.gd").chair_anchors_of("protagonist_female" if gender == "female" else "protagonist")
	if not chair_a.is_empty(): out["chair_anchors"] = chair_a
	return out


## 播工具动作（level 是工具等级，锄头、镐子、斧头、水壶的金属按它换色）；没有这套图返回 false。
func play_action(tool_id: String, level: int = 0) -> bool:
	if not hero.has("work_" + tool_id): return false
	action = tool_id
	action_time = 0.0
	action_level = clampi(level, 0, TIER_TINTS.size() - 1)  # 五级 0～4；旧档降级后的等级也落在这里
	action_tint = TIER_TINTS[clampi(level, 0, TIER_TINTS.size() - 1)] if tool_id in TIERED else Color.WHITE
	queue_redraw()
	return true


## 往前播 delta 秒；刚到打中那一帧的开头时返回 true（farm 这时才真正结算）并发 action_hit，播完自己停。
func advance_action(delta: float) -> bool:
	if action == "": return false
	var table := action_timing(action)
	var times: Array = table.time
	var hit_at := 0.0
	for i in int(table.hit): hit_at += float(times[i])
	var total: float = times.reduce(func(a, t): return a + float(t), 0.0)
	var hit := action_time < hit_at and action_time + delta >= hit_at
	var tool_id := action
	# 帧表 events：走到那一帧开头时发 action_event（第 0 帧在开播那一刻发）
	var events: Dictionary = table.get("events", {})
	var at := 0.0
	for i in times.size():
		if events.has(str(i)) and ((i == 0 and action_time == 0.0) or (action_time < at and action_time + delta >= at)):
			action_event.emit(tool_id, str(events[str(i)]))
		at += float(times[i])
	action_time += delta
	if action_time >= total: action = ""
	if hit: action_hit.emit(tool_id)
	queue_redraw()
	return hit


## 这把工具这套图有几帧（图宽 / 格宽）。
func work_frames(tool_id: String) -> int:
	var work: Dictionary = hero.get("work_" + tool_id, {})
	var body: Texture2D = work.get("body")
	return maxi(1, int(round(body.get_width() / WORK_CELL.x))) if body != null else WORK_FRAMES


## 这把工具的帧表 {"time": [每帧秒数], "hit": 打中第几帧, "fx": 特效}：按图的帧数取；帧表里没有这个帧数就平均分、打中在 5/8 处。
func action_timing(tool_id: String) -> Dictionary:
	var n := work_frames(tool_id)
	var row: Dictionary = _table_override.get(tool_id, ACTION_TABLE.get(tool_id, {}))
	var pick: Dictionary = row.get(str(n), {})
	var times: Array = pick.get("time", [])
	if times.size() != n:
		times = []
		for i in n: times.append(0.4 / n)
		pick = {"hit": int(n * 5 / 8)}
	return {"time": times, "hit": clampi(int(pick.get("hit", n / 2)), 0, n - 1), "fx": str(row.get("fx", ACTION_TABLE.get(tool_id, {}).get("fx", ""))), "events": pick.get("events", {})}


## 打中点（脚底为原点，世界单位）：anchors.json 的 work_<工具>_hit（每个朝向一个点，格子里的源像素）；没有返回 Vector2.INF。
func hit_point(tool_id: String) -> Vector2:
	var points: Array = hero.get("anchors", {}).get("work_%s_hit" % tool_id, [])
	var row := _row()
	if row >= points.size() or not points[row] is Array or (points[row] as Array).size() < 2: return Vector2.INF
	var wcell := WORK_CELL / 4.0
	return _feet_scaled(Vector2(-wcell.x * 0.5, 0.5 - wcell.y + WORK_FOOT / 4.0) + Vector2(float(points[row][0]), float(points[row][1])) / 4.0, sheet_scale("work_" + tool_id))


## 浇水水流（2026-11-15 换成美术画的序列帧 assets/characters/fx/water_stream_<方向>.png + water_stream.json，原来程序画一串浅蓝圆点）：
## 每个方向 3 帧（刚出水、水最多、收水）：打中前一帧用第 1 帧，打中那帧和后一帧用第 2 帧，再后一帧用第 3 帧。
## 图里的出水口 anchor_px 对到壶嘴：打中点往人这边、往上挪一点（主角图上没有单独标壶嘴，暂定）。没有图时不画。
const WATER_STREAM_DIR := "res://assets/characters/fx/"
static var _water_stream := {}
func _draw_water_stream(frame: int) -> void:
	var hit := int(action_timing("watering_can").hit)
	if frame < hit - 1 or frame > hit + 2: return
	var tip := hit_point("watering_can")
	if tip == Vector2.INF: return
	var dir: String = ["down", "up", "left", "right"][_row()]
	if _water_stream.is_empty():
		var meta = JSON.parse_string(FileAccess.get_file_as_string(WATER_STREAM_DIR + "water_stream.json")) if FileAccess.file_exists(WATER_STREAM_DIR + "water_stream.json") else null
		_water_stream["meta"] = meta if meta is Dictionary else {}
	var path := WATER_STREAM_DIR + "water_stream_%s.png" % dir
	if not _water_stream.has(path): _water_stream[path] = load(path) if ResourceLoader.exists(path) else null
	var tex: Texture2D = _water_stream[path]
	var m: Dictionary = _water_stream.meta.get(dir, {})
	if tex == null or m.is_empty(): return
	var cell := Vector2(m.frame_px[0], m.frame_px[1])
	var f := 0 if frame < hit else (1 if frame <= hit + 1 else 2)
	f = mini(f, int(m.get("frames", 3)) - 1)
	var spout := tip.lerp(Vector2(0, -12), 0.35) + Vector2(0, -6)
	var sp := tool_spout("watering_can")
	if sp != Vector2.INF:
		# 程序挂在手上的水壶（2026-11-16）：水流图的出水口对到壶嘴，图里水流的末端对到面前那一格的落点（转、缩放）
		var land: Vector2 = {"down": Vector2(0, 11), "up": Vector2(0, -15), "left": Vector2(-14, -0.5), "right": Vector2(14, -0.5)}[dir]
		var a_px := Vector2(m.anchor_px[0], m.anchor_px[1])
		var e_px: Vector2 = {"down": Vector2(cell.x * 0.5, cell.y - 4), "up": Vector2(cell.x - 4, 4), "left": Vector2(4, cell.y - 4), "right": Vector2(cell.x - 4, cell.y - 4)}[dir]
		var vt := (e_px - a_px) / 4.0
		var vg := land - sp
		var rot := vg.angle() - vt.angle()
		var sc := clampf(vg.length() / maxf(vt.length(), 0.1), 0.4, 1.8)
		draw_set_transform(sp, rot, Vector2(sc, sc))
		draw_texture_rect_region(tex, Rect2(-a_px / 4.0, cell / 4.0), Rect2(Vector2(f * cell.x, 0), cell))
		draw_set_transform(Vector2.ZERO)
		return
	draw_texture_rect_region(tex, Rect2(spout - Vector2(m.anchor_px[0], m.anchor_px[1]) / 4.0, cell / 4.0), Rect2(Vector2(f * cell.x, 0), cell))


## 现在播到第几帧（按帧表累加）。
func action_frame() -> int:
	var times: Array = action_timing(action).time
	var t := 0.0
	for i in times.size():
		t += float(times[i])
		if action_time < t: return i
	return times.size() - 1


## 吃东西时手上的那件食物（2026-11-13）：farm 开吃时把物品地图小图放进 eat_icon；画在 anchors.json 的 work_eat_hand（每帧手指间那一点，
## 格子里的源像素，美术切图时从青色记号量出）上，长边缩到 EAT_ICON_SIZE；这一帧没有点（吞下以后手空了）就不画。
var eat_icon: Texture2D
const EAT_ICON_SIZE := 6.0  # 2026-11-13 9 太大挡住整张脸，改 6

func eat_hand_point(frame: int) -> Vector2:
	var points: Array = hero.get("anchors", {}).get("work_%s_hand" % (action if action != "" else "eat"), [])
	if frame >= points.size() or not points[frame] is Array or (points[frame] as Array).size() < 2: return Vector2.INF
	var wcell := WORK_CELL / 4.0
	return _feet_scaled(Vector2(-wcell.x * 0.5, 0.5 - wcell.y + WORK_FOOT / 4.0) + Vector2(float(points[frame][0]), float(points[frame][1])) / 4.0, sheet_scale("work_" + (action if action != "" else "eat")))


## 动作表里的人画得和走路图不一样大（2026-11-19 回退排查：吃、喝、钓竿时大一圈，举东西小两成多），按 anchors.json 的 sheet_scale
## （tools/art/characters/measure_sheet_scale.py 只量人体、不量手里东西，键是表名 work_eat、carry……）以脚底（0, 0.5）为基准缩回
## 走路图大小，再乘人物整体缩放 body_scale（config/character_heights.json：主角和成年村民一样高）。
## 2026-11-22 用户试玩：四个方向站着、跑着大小都不一样——四行的表各方向画的大小不同，sheet_scale 改成每张表 4 个数
## （朝下、朝上、朝左、朝右；单行的表仍是一个数），row 不给就按现在的朝向。
func sheet_scale(sheet: String, row: int = -1) -> float:
	var v = hero.get("anchors", {}).get("sheet_scale", {}).get(sheet, 1.0)
	if v is Array:
		var r := _row() if row < 0 else row
		v = v[clampi(r, 0, v.size() - 1)] if not v.is_empty() else 1.0
	return clampf(float(v), 0.7, 1.45) * body_scale()


## 脚底线（2026-11-22）：走路类的表按格子底缩放后脚底高低不一（跑步图的脚画得比走路图低、女主角朝上站立帧脚画得高），
## anchors.json 的 sheet_foot 记每张表每个方向要往上抬多少源像素（负数是往下放）；这里换成节点坐标里往上抬多少（世界单位，已乘人物整体缩放）。
func sheet_lift(sheet: String, row: int = -1) -> float:
	var v = hero.get("anchors", {}).get("sheet_foot", {}).get(sheet, 0.0)
	if v is Array:
		var r := _row() if row < 0 else row
		v = v[clampi(r, 0, v.size() - 1)] if not v.is_empty() else 0.0
	return clampf(float(v), -6.0, 6.0) / 4.0 * body_scale()


## 主角整体缩放（runtime/character_heights.gd）；不是主角（树、作物等）返回 1
func body_scale() -> float:
	if not hero.has("walk"): return 1.0
	return CharacterHeights.body_scale(hero_dir.trim_suffix("/").get_file())


const FEET := Vector2(0, 0.5)
static func _feet_scaled(p: Vector2, k: float) -> Vector2:
	return FEET + (p - FEET) * k


static func _feet_rect(r: Rect2, k: float) -> Rect2:
	return Rect2(_feet_scaled(r.position, k), r.size * k)


## 干活格（wdest，可能按 sheet_scale 缩过）里一个源像素点在节点坐标里的位置；_cell_k 是这一格缩了多少
static func _cell_k(wdest: Rect2) -> float:
	return wdest.size.x / (WORK_CELL.x / 4.0)


static func _in_cell(wdest: Rect2, px: Vector2) -> Vector2:
	return wdest.position + px / 4.0 * _cell_k(wdest)


## 程序转的工具（tool_swing.json）：这把工具这个朝向的挥动数据；没有就是空（照旧画在图里）
const SWING_FACES := ["down", "up", "left", "right"]
func _swing_of(tool_id: String, row: int) -> Dictionary:
	var sw = hero.get("tool_swing", {}).get(tool_id)
	if not sw is Dictionary or not sw.has("texture") or (action != tool_id and charge_tool != tool_id): return {}
	var r = sw.get("rows", {}).get(SWING_FACES[clampi(row, 0, 3)])
	return r if r is Dictionary else {}


## 挥到哪了：0～1（按整套时长，前后各留一点不动），先快后慢
func _swing_progress(swing: Dictionary) -> float:
	var total: float = action_timing(action).time.reduce(func(a, t): return a + float(t), 0.0)
	var w: Array = swing.get("window", [0.06, 0.78])
	var t := clampf((action_time / maxf(total, 0.001) - float(w[0])) / maxf(float(w[1]) - float(w[0]), 0.001), 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 1.5)


## 工具各等级的图（2026-11-16 主管：升级后挥动时的样子要和背包七级图标一致）：角度图 <名>_t<级>.png（2～7 级，
## tools/art/characters/tier_views.py 按各级图标的金属配色换色）；直接用物品图标的（镰刀 tool_05_1_icon）取 tool_05_<级>_icon。
## 返回 5 个（没有的级用 1 级的图）。
## 五级图（tier5.py 出的 <名>_l<级>.png）：数值会话把工具改成五级以前先不用，演示和对照时置 true
static var five_tiers := true  ## 2026-11-17 数值会话五级已进 main，打开
const PLATINUM_LEVEL := 4  ## 五级里的铂（0 起）：挥动时程序叠光晕和闪光拖尾


static func _tier_textures(sprite: String) -> Array:
	var out := []
	var base: Texture2D = load(sprite) if ResourceLoader.exists(sprite) else null
	for t in range(1, TIER_TINTS.size() + 1):
		var path := sprite
		if t > 1:
			if five_tiers: path = sprite.replace(".png", "_l%d.png" % t)
			elif sprite.ends_with("_1_icon.png"): path = sprite.replace("_1_icon.png", "_%d_icon.png" % t)
			else: path = sprite.replace(".png", "_t%d.png" % t)
		out.append(load(path) if t > 1 and ResourceLoader.exists(path) else base)
	return out


## 这张图这一级的贴图
func _tier_tex(v: Dictionary, fallback: Texture2D) -> Texture2D:
	var tiers: Array = v.get("tiers", [])
	var t: Texture2D = tiers[action_level] if action_level < tiers.size() else null
	return t if t != null else fallback


## 逐帧关键角度的挥法（2026-11-16 锄头、斧头、镐子）：rows.<方向>.keys 每帧一组 [起角, 起伸出, 止角, 止伸出]，
## 这一帧里从起到止（先快后慢）；伸出 1 是整把工具，0 是正对镜头看不见，负数是朝反方向伸（朝下、朝上劈时工具从头顶翻到身前，
## 角度不变、伸出从正到负，看起来就是朝镜头砸下来）。hand 每帧一个手的位置（源像素）。
## 第 5、6 项（可省）是这一帧前半、后半用哪张角度图（views 里的名字，省了用 side）。返回 [角度, 伸出, 手, 角度图名]。
func _swing_key_pose(swing: Dictionary, t: float) -> Array:
	var times: Array = action_timing(str(swing.get("_tool", action))).time
	var keys: Array = swing.keys
	var hands: Array = swing.get("hand", [])
	var start := 0.0
	var f := times.size() - 1
	for i in times.size():
		if t < start + float(times[i]):
			f = i
			break
		start += float(times[i])
	var u := clampf((t - start) / maxf(float(times[f]), 0.001), 0.0, 1.0) if f < times.size() else 1.0
	u = 1.0 - (1.0 - u) * (1.0 - u)
	var k: Array = keys[mini(f, keys.size() - 1)]
	var h: Array = hands[mini(f, hands.size() - 1)] if hands.size() > 0 else [112, 120]
	var raw_u := clampf((t - start) / maxf(float(times[f]), 0.001), 0.0, 1.0)
	var view := str(k[4]) if k.size() > 4 else "side"
	var ext := lerpf(float(k[1]), float(k[3]), u)
	if k.size() > 5:
		# 伸出从正到负（工具从头顶翻到朝镜头砸下）时一过零就换第二张，不然有一段用举起的图倒着画（刃朝上碰地）；同号时到这一帧一半再换
		if float(k[1]) * float(k[3]) < 0.0: view = str(k[5]) if signf(ext) == signf(float(k[3])) else view
		elif raw_u >= 0.5: view = str(k[5])
	return [lerpf(float(k[0]), float(k[2]), u), lerpf(float(k[1]), float(k[3]), u), Vector2(float(h[0]), float(h[1])), view]


## 现在这一刻的时间（蓄力时停在打中前一帧的末尾：工具举在最高处）
func _swing_time(tool_id: String) -> float:
	if action == tool_id: return action_time
	var table := action_timing(tool_id)
	var t := 0.0
	for i in int(table.hit): t += float(table.time[i])
	return maxf(t - 0.001, 0.0)


## 工具头现在在哪（节点坐标；打中特效出在这）。没有程序转的工具返回 Vector2.INF。
func swing_tip() -> Vector2:
	var tool_id := action if action != "" else charge_tool
	var swing := _swing_of(tool_id, _row())
	if swing.is_empty() or not swing.has("keys"): return Vector2.INF
	var sw: Dictionary = hero.tool_swing[tool_id]
	swing["_tool"] = tool_id
	var pose := _swing_key_pose(swing, _swing_time(tool_id))
	var wcell := WORK_CELL / 4.0
	var origin: Vector2 = Vector2(-wcell.x * 0.5, 0.5 - wcell.y + WORK_FOOT / 4.0) + recoil + pose[2] / 4.0
	return origin + Vector2.from_angle(deg_to_rad(pose[0])) * float(pose[1]) * float(sw.get("length", 60.0)) * float(sw.get("scale", 0.25)) * 0.9


## 工具图怎么摆（画图和握点检查共用）：这一刻用哪张角度图、变换矩阵、图里的握点。{"view", "m", "grip"}
func _tool_xform(sw: Dictionary, swing: Dictionary, pose: Array, origin: Vector2) -> Dictionary:
	var scale_v := float(sw.get("scale", 0.25))
	var v: Dictionary = sw.get("views", {}).get(pose[3], sw)
	var vscale := scale_v * (float(v.get("scale", 1.0)) if v != sw else 1.0)
	var flip := bool(swing.get("flip", false)) != bool(v.get("flip", false))
	# squash：横向压窄（现未用）
	var m := Transform2D(deg_to_rad(float(pose[0])), origin) * Transform2D(0.0, Vector2(float(pose[1]) * vscale, (-vscale if flip else vscale) * float(v.get("squash", 1.0))), 0.0, Vector2.ZERO) * Transform2D(-deg_to_rad(float(v.get("tip_angle", sw.get("tip_angle", -135.0)))), Vector2.ZERO)
	var grip: Array = v.get("grip", sw.grip)
	return {"view": v, "m": m, "grip": Vector2(float(grip[0]), float(grip[1]))}


## 握点检查（2026-11-16 用户：镰刀挥的时候手和柄没对上、会换手）：这把工具在 t 秒、row 方向时
## {"frame": 身体第几帧, "hand": 手心（格子源像素）, "grip": 工具握点落在哪（格子源像素）}；没有程序转的工具返回空。
func swing_probe(tool_id: String, row: int, t: float) -> Dictionary:
	var sw = hero.get("tool_swing", {}).get(tool_id)
	if not sw is Dictionary: return {}
	var swing = sw.get("rows", {}).get(SWING_FACES[clampi(row, 0, 3)])
	if not swing is Dictionary or not swing.has("keys"): return {}
	swing["_tool"] = tool_id
	var times: Array = action_timing(tool_id).time
	var frame := times.size() - 1
	var acc := 0.0
	for i in times.size():
		acc += float(times[i])
		if t < acc:
			frame = i
			break
	var pose := _swing_key_pose(swing, t)
	var origin: Vector2 = pose[2] / 4.0
	var x := _tool_xform(sw, swing, pose, origin)
	var grip_at: Vector2 = x.m * (x.grip - x.grip)
	return {"frame": frame, "hand": pose[2], "grip": grip_at * 4.0, "view": pose[3]}


## 铂级工具（2026-11-16 用户：工具头周围一圈淡淡的光晕，挥动时跟着走、带一点闪光拖尾；只画在程序里，不进角度图）
func _draw_platinum_glow(swing: Dictionary, origin: Vector2, length: float, t: float) -> void:
	var pose := _swing_key_pose(swing, t)
	var head: Vector2 = origin + Vector2.from_angle(deg_to_rad(pose[0])) * float(pose[1]) * length * 0.78
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.008)
	for i in 6:
		var r := (1.2 + i * 0.9) * pulse
		draw_circle(head, r, Color(0.55, 0.95, 1.0, 0.16 - i * 0.022))
	if action == "" : return
	# 闪光拖尾：最近 0.12 秒工具头走过的位置撒几颗小十字星，越旧越淡越小
	for k in 6:
		var tk := t - 0.02 * (k + 1)
		if tk < 0.0: break
		var pk := _swing_key_pose(swing, tk)
		var q: Vector2 = origin + Vector2.from_angle(deg_to_rad(pk[0])) * float(pk[1]) * length * 0.78
		var a := 0.75 * (1.0 - k / 6.0)
		var sz := 1.4 * (1.0 - k / 7.0)
		var c := Color(0.8, 1.0, 1.0, a)
		draw_line(q - Vector2(sz, 0), q + Vector2(sz, 0), c, 0.35, true)
		draw_line(q - Vector2(0, sz), q + Vector2(0, sz), c, 0.35, true)


## 程序转的工具图上某个点（角度图里写的 spout 壶嘴）这一刻在节点坐标的哪；没有返回 Vector2.INF。
func tool_spout(tool_id: String) -> Vector2:
	var sw = hero.get("tool_swing", {}).get(tool_id)
	var swing := _swing_of(tool_id, _row())
	if not sw is Dictionary or swing.is_empty() or not swing.has("keys"): return Vector2.INF
	swing["_tool"] = tool_id
	var pose := _swing_key_pose(swing, _swing_time(tool_id))
	var wcell := WORK_CELL / 4.0
	var origin: Vector2 = Vector2(-wcell.x * 0.5, 0.5 - wcell.y + WORK_FOOT / 4.0) + recoil + pose[2] / 4.0
	var x := _tool_xform(sw, swing, pose, origin)
	if not x.view.has("spout"): return Vector2.INF
	var sp := Vector2(float(x.view.spout[0]), float(x.view.spout[1]))
	return x.m * (sp - x.grip)


func _draw_tool_keyed(tool_id: String, swing: Dictionary, wdest: Rect2) -> void:
	var sw: Dictionary = hero.tool_swing[tool_id]
	var tex: Texture2D = sw.texture
	swing["_tool"] = tool_id
	var t := _swing_time(tool_id)
	var pose := _swing_key_pose(swing, t)
	var origin: Vector2 = _in_cell(wdest, pose[2])
	var scale_v := float(sw.get("scale", 0.25))
	var length := float(sw.get("length", 60.0)) * scale_v
	# 挥过的光：最近 0.08 秒工具头走过的路（转得快才看得出），越新越亮
	if action == tool_id:
		var n := 10
		var prev := Vector2.INF
		for k in n + 1:
			var tk := t - 0.08 * (1.0 - float(k) / n)
			if tk < 0.0: continue
			var pk := _swing_key_pose(swing, tk)
			var q: Vector2 = origin + Vector2.from_angle(deg_to_rad(pk[0])) * float(pk[1]) * length * 0.9
			if prev != Vector2.INF and prev.distance_to(q) > 0.15:
				var kk := float(k) / n
				draw_line(prev, q, Color(1, 1, 1, 0.8 * kk), 0.6 + 2.4 * kk, true)
			prev = q
	var x := _tool_xform(sw, swing, pose, origin)
	tex = _tier_tex(x.view, x.view.get("texture", tex))
	if five_tiers and action_level == PLATINUM_LEVEL: _draw_platinum_glow(swing, origin, length, t)
	draw_set_transform_matrix(x.m)
	draw_texture(tex, -x.grip)
	draw_set_transform(Vector2.ZERO)
	_draw_hand_over(tool_id, swing, wdest, pose[2])


## 手握住柄：手那一小块身体（各层）再画一遍盖在柄上（hand_box 源像素边长，0 不盖；工具在身后的方向不盖）
func _draw_hand_over(tool_id: String, swing: Dictionary, wdest: Rect2, hand: Vector2) -> void:
	var box := float(swing.get("hand_box", 22.0))
	if box <= 0.0 or swing.get("behind", false): return
	var work: Dictionary = hero.get("work_" + tool_id, {})
	var frame := action_frame() if action == tool_id else maxi(0, int(action_timing(tool_id).hit) - 1)
	var src_pos: Vector2 = Vector2(frame, _row()) * WORK_CELL + hand - Vector2(box, box) * 0.5
	var dest := Rect2(_in_cell(wdest, hand - Vector2(box, box) * 0.5), Vector2(box, box) / 4.0 * _cell_k(wdest))
	for layer in WORK_LAYERS:
		if layer != "metal" and work.has(layer):
			draw_texture_rect_region(work[layer], dest, Rect2(src_pos, Vector2(box, box)), _tint_of(work, layer))


## 画转着的工具和刀光。wdest 是这一格画在哪（节点坐标），手的位置、握点都是源像素（÷4 成世界单位）。
func _draw_tool_swing(tool_id: String, swing: Dictionary, wdest: Rect2) -> void:
	if swing.has("keys"):
		_draw_tool_keyed(tool_id, swing, wdest)
		return
	var sw: Dictionary = hero.tool_swing[tool_id]
	var tex: Texture2D = sw.texture
	var p := _swing_progress(swing)
	var hands: Array = swing.get("hand", [])
	var hand := Vector2(112, 120)
	if hands.size() > 0:
		var f := p * (hands.size() - 1)
		var i := mini(int(f), hands.size() - 2) if hands.size() > 1 else 0
		var h0 := Vector2(float(hands[i][0]), float(hands[i][1]))
		var h1 := Vector2(float(hands[mini(i + 1, hands.size() - 1)][0]), float(hands[mini(i + 1, hands.size() - 1)][1]))
		hand = h0.lerp(h1, f - i)
	var origin := _in_cell(wdest, hand)
	var a0 := float(swing.get("from", 180.0))
	var a1 := float(swing.get("to", 0.0))
	var ang := lerpf(a0, a1, p)
	var scale_v := float(sw.get("scale", 0.25))
	var length := float(sw.get("length", 60.0)) * scale_v
	# 刀光：刀尖扫过的那一段，越新越亮越粗，扫完很快淡掉
	var fade := clampf(1.0 - (p - 0.85) / 0.15, 0.0, 1.0) if p > 0.85 else 1.0
	var tail := maxf(p - 0.6, 0.0)
	var n := 12
	for k in n:
		var t0 := lerpf(tail, p, float(k) / n)
		var t1 := lerpf(tail, p, float(k + 1) / n)
		var q0 := origin + Vector2.from_angle(deg_to_rad(lerpf(a0, a1, t0))) * length * 0.92
		var q1 := origin + Vector2.from_angle(deg_to_rad(lerpf(a0, a1, t1))) * length * 0.92
		var kk := float(k + 1) / n
		draw_line(q0, q1, Color(1, 1, 1, 0.95 * kk * fade), 0.8 + 3.2 * kk, true)
	# 工具：握点对到手上，按角度转（图里刀尖朝 tip_angle 方向），flip 时左右翻（刃口朝扫的方向）
	var flip := bool(swing.get("flip", false))
	var rot := deg_to_rad(ang - float(sw.get("tip_angle", -135.0)) * (-1.0 if flip else 1.0) - (180.0 if flip else 0.0))
	draw_set_transform(origin, rot, Vector2(-scale_v if flip else scale_v, scale_v))
	var grip := Vector2(float(sw.grip[0]), float(sw.grip[1]))
	draw_texture(tex, -grip)
	draw_set_transform(Vector2.ZERO)
	# 单手握的镰刀：手照样盖在柄上（2026-11-16 主管：手要握住柄）；这里的手按这一帧取，不在帧间插值
	var hs: Array = swing.get("hand", [])
	if hs.size() > 0:
		var fi := mini(action_frame() if action == tool_id else 0, hs.size() - 1)
		_draw_hand_over(tool_id, swing, wdest, Vector2(float(hs[fi][0]), float(hs[fi][1])))


## 镰刀挥过的弧形残影（2026-11-16 用户：每次挥都要有一道快速的弧形残影）：淡白色，越靠刀头越亮越粗，几帧内消失。
## 每个朝向一道弧（节点坐标，脚底是原点）：[圆心, 横半径, 竖半径, 起始角, 结束角]；角度 0 朝右、90 朝下。
const SWING_ARCS := [
	[Vector2(0, -9), 14.0, 7.0, 200.0, -20.0],    # 朝下：画面左边扫到右边，在身前（下半圈）
	[Vector2(0, -14), 14.0, 7.0, 20.0, -200.0],   # 朝上：画面右边扫到左边，在身前（上半圈）
	[Vector2(-3, -14), 12.0, 14.0, 120.0, 290.0], # 朝左：左前下方挥到头顶
	[Vector2(3, -14), 12.0, 14.0, -110.0, 60.0],  # 朝右：头顶挥到右前下方
]
## 第几帧画到弧的哪一段 [从, 到, 亮度]
const SWING_TRAIL := {1: [0.0, 0.35, 0.8], 2: [0.0, 0.7, 1.0], 3: [0.15, 1.0, 0.9], 4: [0.55, 1.0, 0.45]}
func _draw_swing_trail(row: int, frame: int) -> void:
	if not SWING_TRAIL.has(frame) or row < 0 or row > 3: return
	var arc: Array = SWING_ARCS[row]
	var seg: Array = SWING_TRAIL[frame]
	var n := 14
	for i in n:
		var t0 := lerpf(seg[0], seg[1], float(i) / n)
		var t1 := lerpf(seg[0], seg[1], float(i + 1) / n)
		var a0 := deg_to_rad(lerpf(arc[3], arc[4], t0))
		var a1 := deg_to_rad(lerpf(arc[3], arc[4], t1))
		var p0: Vector2 = arc[0] + Vector2(cos(a0) * arc[1], sin(a0) * arc[2])
		var p1: Vector2 = arc[0] + Vector2(cos(a1) * arc[1], sin(a1) * arc[2])
		var k := float(i + 1) / n
		draw_line(p0, p1, Color(1, 1, 1, 0.75 * k * float(seg[2])), 0.4 + 1.6 * k, true)


func _draw_eat_food(frame: int) -> void:
	var at := eat_hand_point(frame)
	if eat_icon == null or at == Vector2.INF: return
	var s := eat_icon.get_size()
	var k := EAT_ICON_SIZE / maxf(s.x, s.y)
	if action == "eat" and frame >= 3: k *= 0.8  # 咬过一口以后小一点
	draw_texture_rect(eat_icon, Rect2(at - s * k * 0.5, s * k), false)


const STAND_SIDE_FRAME := 2
## 走路图这一刻第几帧：按走过的路算，一行几帧按图宽。
func walk_frame(sheet_name: String) -> int:
	var sheet: Dictionary = hero.get(sheet_name, {})
	var body: Texture2D = sheet.get("body")
	var n := maxi(1, int(round(body.get_width() / HERO_CELL.x))) if body != null else 4
	# 站着（2026-11-13 用户：停下来要换站姿，不能停在走路的某一帧）：朝下、朝上第 0 帧就是站姿；
	# 朝左、朝右第 0 帧是跨步，用第 2 帧（两腿并拢的那格）。
	# 2026-11-19 用户：站定的姿势不对——主角走路图是 8 列（0、4 跨左脚，2、6 跨右脚，3、7 两脚并拢），第 3 帧才是站姿，原来取的第 0、2 帧是迈步
	if not moving:
		if n >= 8: return n / 2 - 1
		# 2026-11-23 用户：举东西站着腿一前一后——举东西图 6 帧取自走路图第 0、1、3、4、5、7 帧（rebuild_carry_rows.py），
		# 第 0 帧是迈步，第 2 帧（走路第 3 帧）才是两腿并拢；四个方向都取第 2 帧。
		if sheet_name == "carry" and n == 6: return 2
		return mini(STAND_SIDE_FRAME, n - 1) if _row() >= 2 else 0
	var stride := RUN_STRIDE if running else WALK_STRIDE
	return int(fposmod(walk_dist, stride) / stride * n) % n


## 脚着地的帧（2026-11-12 声音会话）：每套走路图一行 n 帧里，哪几帧脚刚落到地上，脚步声就在这一帧响。
## 现在的 8 帧图是量过的：走路、跑步都是第 0、4 帧（两脚都踩在地上、腿分得最开；跑步的第 3、7 帧在空中）。
## 以后换图只改帧表：actions.json 里写 {"foot": {"walk": {"8": [0, 4]}, "run": {"8": [0, 4]}}} 盖过这里，声音不用改。
const FOOT_TABLE := {"walk": {"4": [0, 2], "8": [0, 4]}, "run": {"4": [0, 2], "8": [0, 4]}, "carry": {"4": [0, 2], "6": [0, 3], "8": [0, 4]}}
func foot_frames(sheet_name: String) -> Array:
	var sheet: Dictionary = hero.get(sheet_name, {})
	var body: Texture2D = sheet.get("body")
	var n := maxi(1, int(round(body.get_width() / HERO_CELL.x))) if body != null else 4
	var over: Variant = _table_override.get("foot", {}).get(sheet_name, {}).get(str(n)) if _table_override.get("foot") is Dictionary else null
	if over is Array: return over
	return FOOT_TABLE.get(sheet_name, FOOT_TABLE.walk).get(str(n), [0, n / 2])


## 走路距离从 from 走到 to（walk_dist 的值）之间，脚着地了几次；run 是这一刻在不在跑。
func foot_steps(from: float, to: float, run: bool) -> int:
	var sheet_name := "carry" if overhead != null and not hold_low and hero.has("carry") else "run" if run and hero.has("run") else "walk"
	var sheet: Dictionary = hero.get(sheet_name, {})
	var body: Texture2D = sheet.get("body")
	var n := maxi(1, int(round(body.get_width() / HERO_CELL.x))) if body != null else 4
	var stride := RUN_STRIDE if run else WALK_STRIDE
	var count := 0
	for c in foot_frames(sheet_name):
		var at: float = float(c) * stride / n
		count += int(floorf((to - at) / stride) - floorf((from - at) / stride))
	return count


## 弯腰捡东西（2026-11-17 用户：捡地上的东西要有一个捡的动作；照星露谷只有手动拾取、采集时弯腰，靠近自动吸过来的不弯）：
## pickup_<层>.png（tools/art/characters/make_pickup_sheet.py 从站姿生成，排法同走路图，4 帧：预备、弯下、最低点伸手、起身），
## 每帧多久见 PICKUP_FRAMES，合计约 0.3 秒；弯腰时人不走（farm 判 picking()）。
const PICKUP_FRAMES := [0.05, 0.07, 0.11, 0.07]
var pick_time := -1.0


func play_pickup() -> void:
	pick_time = 0.0
	queue_redraw()


func picking() -> bool:
	return pick_time >= 0.0


func pickup_seconds() -> float:
	return PICKUP_FRAMES.reduce(func(a, b): return a + b, 0.0)


func pickup_frame() -> int:
	var t := pick_time
	for i in PICKUP_FRAMES.size():
		t -= float(PICKUP_FRAMES[i])
		if t < 0.0: return i
	return PICKUP_FRAMES.size() - 1


func tick_pickup(delta: float) -> void:
	if pick_time < 0.0: return
	pick_time += delta
	if pick_time >= pickup_seconds(): pick_time = -1.0
	queue_redraw()


func stop_action() -> void:
	action = ""
	queue_redraw()


## 摆钓鱼姿势（见 fish_pose）；pose 为空收回。换姿势时从头计时。
func set_fish_pose(pose: String, bend: float = 0.0) -> void:
	if pose != fish_pose: fish_time = 0.0
	fish_pose = pose
	fish_bend = clampf(bend, 0.0, 1.0)
	queue_redraw()


## 用新出的钓鱼动作图时：这一刻画哪张图、第几帧（[图名, 帧]）；没有图为空。
func _fish_sheet_frame() -> Array:
	if fish_pose == "stash":
		return ["stash", mini(int(fish_time / STASH_FRAME), 3)] if hero.has("stash") else []
	var cast := fish_pose == "cast"
	var sheet := "fishcast" if cast or fish_pose == "" else "fishwait"
	if not hero.has(sheet): return []
	if cast: return [sheet, mini(int(fish_time / CAST_TIME * 4.0), 3)]
	match fish_pose:
		"wait": return [sheet, 0]  # 等鱼时人和竿不动（用户 2026-11-12 定：只有浮漂在水面上动）
		"hook", "lift": return [sheet, 1]
		"fight": return [sheet, 3 if fish_bend > 0.6 or fmod(fish_time, 0.5) < 0.12 else 2]
	return [sheet, 0]


## 程序画的竿（tool_swing.json 的 rod：rows["<表>/<方向>"] 每帧手的位置和竿的角度、用直竿还是弯竿）：
## 这一帧的 {sw, swing, pose, hand}；没有数据返回空。竿图按 rod_kind 取 <直/弯>_<竿>。
func _rod_pose(sheet: String, frame: int, row: int) -> Dictionary:
	var sw = hero.get("tool_swing", {}).get("rod")
	if not sw is Dictionary: return {}
	var swing = sw.get("rows", {}).get("%s/%s" % [sheet, SWING_FACES[clampi(row, 0, 3)]])
	if not swing is Dictionary: return {}
	var keys: Array = swing.keys
	var k: Array = keys[mini(frame, keys.size() - 1)]
	var hands: Array = swing.hand
	var h: Array = hands[mini(frame, hands.size() - 1)]
	var view := "%s_%s" % [str(k[4]) if k.size() > 4 else "straight", rod_kind]
	if not sw.get("views", {}).has(view): view = "%s_bamboo" % (str(k[4]) if k.size() > 4 else "straight")
	var hand := Vector2(float(h[0]), float(h[1]))
	return {"sw": sw, "swing": swing, "pose": [float(k[0]), float(k[1]), hand, view], "hand": hand}


func _draw_rod_sprite(rp: Dictionary, wdest: Rect2) -> void:
	var origin: Vector2 = _in_cell(wdest, rp.hand)
	var x := _tool_xform(rp.sw, rp.swing, rp.pose, origin)
	var tex: Texture2D = x.view.get("texture")
	if tex == null: return
	draw_set_transform_matrix(x.m)
	draw_texture(tex, -x.grip)
	draw_set_transform(Vector2.ZERO)
	var box := float(rp.swing.get("hand_box", 16.0))
	if box <= 0.0 or rp.swing.get("behind", false): return
	# 手握住竿把：手那一小块身体再画一遍盖在竿上（同工具）
	var sf := _fish_sheet_frame()
	var layers: Dictionary = hero.get(str(sf[0]), {})
	var src_pos: Vector2 = Vector2(int(sf[1]), _row()) * WORK_CELL + rp.hand - Vector2(box, box) * 0.5
	var dest := Rect2(_in_cell(wdest, rp.hand - Vector2(box, box) * 0.5), Vector2(box, box) / 4.0 * _cell_k(wdest))
	for layer in HERO_LAYERS:
		if layers.has(layer): draw_texture_rect_region(layers[layer], dest, Rect2(src_pos, Vector2(box, box)), _tint_of(layers, layer))


## 竿子抬起的角度（度，0 是平伸向前，90 竖直）和弯多少：占位竿和量竿尖都用。
func _rod_angle() -> Vector2:
	match fish_pose:
		"cast":
			# 准备（竿斜竖在身前）→ 举到肩后 → 往前甩 → 停在斜前方
			var k := [[0.0, 60.0], [0.18, 150.0], [0.32, 35.0], [CAST_TIME, 20.0]]
			for i in k.size() - 1:
				if fish_time <= k[i + 1][0]:
					var u: float = (fish_time - float(k[i][0])) / maxf(0.001, float(k[i + 1][0]) - float(k[i][0]))
					return Vector2(lerpf(k[i][1], k[i + 1][1], u * u * (3.0 - 2.0 * u)), 0.0)
			return Vector2(20.0, 0.0)
		"wait": return Vector2(20.0, 0.0)  # 等鱼时竿不动（用户 2026-11-12）
		"hook": return Vector2(lerpf(25.0, 78.0, minf(1.0, fish_time / 0.12)), 0.12)
		"fight": return Vector2(38.0 - fish_bend * 22.0 + sin(fish_time * 23.0) * fish_bend * 2.5, 0.25 + fish_bend * 0.75)
		"lift": return Vector2(lerpf(60.0, 112.0, minf(1.0, fish_time / 0.25)), 0.35)
	return Vector2(20.0, 0.0)


## 竿上一点：s 从竿根（0）到竿尖（1），row 是朝向那一行；弯的竿往前下方垂。
func _rod_point(row: int, s: float) -> Vector2:
	var a := _rod_angle()
	var th := deg_to_rad(a.x)
	var hand: Vector2 = ROD_HANDS[row]
	var reach := s * ROD_LENGTH - 5.0  # 竿根在手后面一截
	var f := cos(th) * reach
	var u := sin(th) * reach
	var sag := a.y * s * s * ROD_LENGTH * 0.45
	match row:
		0: return hand + Vector2(0.5, 1.0) * f * 0.8 + Vector2(0, -u) + Vector2(sag * 0.3, sag * 0.6)
		1: return hand + Vector2(-0.25, -1.0) * f * 0.5 + Vector2(0, -u) + Vector2(0, -sag * 0.3)
		2: return hand + Vector2(-f, -u) + Vector2(-sag * 0.25, sag)
	return hand + Vector2(f, -u) + Vector2(sag * 0.25, sag)


## 竿尖在哪（脚底为原点，世界单位）：鱼线从这里连到浮漂。有新图读 anchors.json 的竿尖，没有按占位竿算。
func rod_tip() -> Vector2:
	var row := _row()
	var sf := _fish_sheet_frame()
	if not sf.is_empty() and str(sf[0]) != "stash":
		var rp := _rod_pose(str(sf[0]), int(sf[1]), row)
		if not rp.is_empty():
			var wcell := WORK_CELL / 4.0
			var origin: Vector2 = Vector2(-wcell.x * 0.5, 0.5 - wcell.y + WORK_FOOT / 4.0) + rp.hand / 4.0
			var x := _tool_xform(rp.sw, rp.swing, rp.pose, origin)
			if x.view.has("tip"): return x.m * (Vector2(float(x.view.tip[0]), float(x.view.tip[1])) - x.grip)
	if not sf.is_empty():
		var tips: Array = hero.get("anchors", {}).get(str(sf[0]) + "_tip", [])
		var i: int = row * 4 + int(sf[1])
		if i < tips.size(): return _sheet_tip(tips[i])
	return _rod_point(row, 1.0)


func _sheet_tip(tip: Array) -> Vector2:
	var wcell := WORK_CELL / 4.0
	return Vector2(-wcell.x * 0.5, 0.5 - wcell.y + WORK_FOOT / 4.0) + Vector2(float(tip[0]), float(tip[1])) / 4.0


func _src_rect(dest: Rect2, src: Rect2, r: Rect2) -> Rect2:
	var k := src.size / dest.size
	return Rect2(src.position + (r.position - dest.position) * k, r.size * k)


func _draw_rod(row: int) -> void:
	var pts := PackedVector2Array()
	for i in 13: pts.append(_rod_point(row, i / 12.0))
	draw_polyline(pts, ROD_DARK, 1.1, true)
	draw_polyline(pts.slice(0, 8), ROD_LIGHT, 0.45, true)
	draw_line(pts[0], pts[2], ROD_DARK, 1.7, true)  # 握把
	var hand: Vector2 = ROD_HANDS[row]
	draw_circle(hand + Vector2(0, 0.4), 1.6, ROD_DARK)
	draw_circle(hand + Vector2(0, 0.4), 1.15, ROD_SKIN)


## 钓鱼姿势：有新图画新图（同 work_<工具> 的格子和分层），没有画站姿加程序竿（朝上时竿在身后，先画竿）。
func _draw_fishing_pose(row: int) -> void:
	var sf := _fish_sheet_frame()
	if not sf.is_empty():
		var layers: Dictionary = hero[str(sf[0])]
		var wcell := WORK_CELL / 4.0
		var wdest := _feet_rect(Rect2(Vector2(-wcell.x * 0.5, 0.5 - wcell.y + WORK_FOOT / 4.0), wcell), sheet_scale(str(sf[0]), row))
		var src := Rect2(Vector2(int(sf[1]), row) * WORK_CELL, WORK_CELL)
		var rp := _rod_pose(str(sf[0]), int(sf[1]), row)
		if not rp.is_empty() and rp.swing.get("behind", false): _draw_rod_sprite(rp, wdest)
		for layer in HERO_LAYERS:
			if layers.has(layer): draw_texture_rect_region(layers[layer], wdest, src, _tint_of(layers, layer))
			# 竿子按这根竿换色：叠在身体层上（旧的竿画在图里的那套；人和竿分开后没有 _rod 遮罩）
			if layer == "body" and rod_color.a > 0.0 and hero.has(str(sf[0]) + "_rod"):
				draw_texture_rect_region(hero[str(sf[0]) + "_rod"], wdest, src, rod_color)
		if not rp.is_empty() and not rp.swing.get("behind", false): _draw_rod_sprite(rp, wdest)
		return
	var behind := row == 1 or (row == 0 and _rod_angle().x > 95.0)  # 朝上、或朝下把竿举到肩后时竿在身后
	if behind: _draw_rod(row)
	var cell := HERO_CELL / 4.0
	var dest := _feet_rect(Rect2(Vector2(-cell.x * 0.5, 0.5 - cell.y), cell), sheet_scale("walk", row))
	dest.position.y -= sheet_lift("walk", row)
	var lean := Vector2.ZERO
	if fish_pose == "fight": lean = Vector2([0.0, 0.0, 1.0, -1.0][row] * fish_bend, 0)  # 搏鱼时身子往后仰一点
	for layer in HERO_LAYERS:
		if hero["walk"].has(layer): draw_texture_rect_region(hero["walk"][layer], Rect2(dest.position + lean, dest.size), Rect2(Vector2(0, row) * HERO_CELL, HERO_CELL), _tint_of(hero["walk"], layer))
	if not behind: _draw_rod(row)


## 举着的东西中心在哪（脚底为原点，世界单位；同 _draw 里头顶那件的画法）：钓到鱼时闪光圈围着它（fishing_view.gd）。
func overhead_center() -> Vector2:
	var sheet_name := sheet_now()
	if sheet_name == "hold_low":
		var hands: Array = hero.anchors.hold_low_hands[hold_low_frame]
		var left := Vector2(float(hands[0][0]), float(hands[0][1]))
		var right := Vector2(float(hands[1][0]), float(hands[1][1]))
		return (left.lerp(right, 0.5) - Vector2(HERO_CELL.x * 0.5, HERO_CELL.y)) / 4.0 + Vector2(0, -0.75)
	var row := _row()
	var frame := walk_frame(sheet_name)
	var cell := HERO_CELL / 4.0
	var k: float = sheet_scale(sheet_name)  # 和 _draw 一样按 sheet_scale、sheet_lift
	var dest := Rect2(Vector2(-cell.x * k * 0.5, 0.5 - cell.y * k - sheet_lift(sheet_name)), cell * k)
	var heads: Array = hero.get("anchors", {}).get(sheet_name, [])
	var per_row := maxi(1, heads.size() / 4)
	var head := Vector2(HERO_CELL.x * 0.5, 11.0)
	if row * per_row + frame < heads.size(): head = Vector2(float(heads[row * per_row + frame][0]), float(heads[row * per_row + frame][1]))
	var top := dest.position + head / 4.0 * k
	var size := Vector2(overhead_size, overhead_size * 0.5)
	if overhead != null:
		var native := overhead.get_size()
		size = native * (overhead_size / maxf(1.0, maxf(native.x, native.y)))
	if hold_low: return top + Vector2(0, HOLD_LOW_DROP)
	return top - Vector2(0, size.y * 0.5 + 1.0)


## 捧在胸前时东西中心比头顶低多少（世界单位）、缩到原来多大。
const HOLD_LOW_DROP := 17.0
const HOLD_LOW_SCALE := 0.7


func update_hold_low_frame(elapsed: float) -> void:
	var frame := int(UiMotionRef.reduced or elapsed >= 0.22)
	if hold_low_frame != frame:
		hold_low_frame = frame
		queue_redraw()


## 现在画哪套图：捧着用 hold_low，举着用 carry，跑用 run，否则 walk。
## farm 给：现在穿哪套（"" 平时，"towel" 在汤屋浴池一侧裹浴巾，2026-11-16）；有 walk_<这套>.png（整张）或 walk_<这套>_<层>.png 才换，走、跑都用它。
var outfit := "":
	set(value):
		if outfit != value:
			outfit = value
			queue_redraw()


func sheet_now() -> String:
	if overhead != null and hold_low and hero.has("hold_low") and hero.get("anchors", {}).has("hold_low_hands"): return "hold_low"
	if outfit != "" and hero.has("walk_" + outfit) and overhead == null: return "walk_" + outfit
	return "carry" if overhead != null and not hold_low and hero.has("carry") else "run" if running and moving and hero.has("run") else "walk"


func _row() -> int:
	return (0 if facing.y >= 0 else 1) if absf(facing.y) >= absf(facing.x) else (2 if facing.x < 0 else 3)


static func has_hero(gender: String) -> bool:
	var dir := HERO_FEMALE_DIR if gender == "female" else HERO_DIR
	return HERO_LAYERS.all(func(layer): return layer in OPTIONAL_LAYERS or ResourceLoader.exists(dir + "walk_%s.png" % layer))


## 换成男主角或女主角（新建人物、读档时调）；女主角的图没有就还用男主角。
func set_hero_gender(gender: String, look_value := {}) -> void:
	var h := load_hero(gender, look_value)
	hero_dir = HERO_FEMALE_DIR if gender == "female" and h.has("walk") else HERO_DIR
	hero = h if h.has("walk") else load_hero("male", look_value)
	look = look_value.duplicate(true)
	tints = look_tints(gender if h.has("walk") else "male", look)
	_cat_cache.clear()
	_load_table(gender if h.has("walk") else "male")
	_sync_carry_lamp()
	queue_redraw()


## 随身灯：look 里带了灯就挂一盏在腰间（ui/clear_farm/carry_lamp.gd），没带就摘掉。2026-11-22 删换装后 look 只剩 lamp 一项，
## 由 farm 按背包自动定（最亮的那盏，session.carry_lamp），换了调 set_carry_lamp。
var carry_lamp: Node2D


func set_carry_lamp(id: String) -> void:
	if str(look.get("lamp", {}).get("id", "")) == id: return
	if id == "": look.erase("lamp")
	else: look["lamp"] = {"id": id}
	_sync_carry_lamp()
	queue_redraw()


func _sync_carry_lamp() -> void:
	var id := str(look.get("lamp", {}).get("id", ""))
	var spec: Dictionary = load("res://core/carry_lamps.gd").lamp(id) if id != "" else {}
	if spec.is_empty():
		if carry_lamp != null: carry_lamp.setup({})
		return
	if carry_lamp == null:
		carry_lamp = load("res://ui/clear_farm/carry_lamp.gd").new()
		carry_lamp.name = "随身灯"
		add_child(carry_lamp)
	carry_lamp.setup(spec)


## 夜色深浅（0 白天～1 深夜、洞里），farm 按地图色调算好设进来
func set_lamp_dark(value: float) -> void:
	if carry_lamp != null: carry_lamp.dark = value


## 美术随新图给的帧表（actions.json，和图放一起）盖在 ACTION_TABLE 上。
func _load_table(gender: String) -> void:
	_table_override = {}
	var path := (HERO_FEMALE_DIR if gender == "female" else HERO_DIR) + "actions.json"
	if not FileAccess.file_exists(path): return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary: _table_override = parsed


func _ready() -> void:
	if kind == "farmer":
		hero = load_hero("male")
		_load_table("male")
	if wind_material==null or texture==null: return
	foliage = Sprite2D.new()
	foliage.texture = texture
	foliage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	foliage.material = wind_material
	foliage.scale = Vector2.ONE/4.0
	foliage.position = texture.get_size()/8.0-anchor
	add_child(foliage)

func _draw() -> void:
	if texture == null:
		return
	var size := texture.get_size()/4.0
	var bob := -absf(sin(phase * 10.0)) if moving else 0.0
	if seat_pose != "" and hero.has("walk"):
		_draw_seated()
		return
	if kind in ["oak", "maple", "pine", "cedar", "pink", "farmer"]:
		draw_set_transform(Vector2(1, -1), 0, Vector2(1, 0.32))
		draw_circle(Vector2.ZERO, 7 if kind == "farmer" else 13, Color(0.19, 0.23, 0.10, 0.27))
		draw_set_transform(Vector2.ZERO)
	if foliage!=null: return
	if hero.has("walk"):
		var row := _row()
		if fish_pose != "" and action == "":
			_draw_fishing_pose(row)
			return
		var shown_tool := action if action != "" else charge_tool
		if shown_tool != "" and hero.has("work_" + shown_tool):
			var work: Dictionary = hero["work_" + shown_tool]
			# 蓄力时停在举起的最高点那一帧（打中前一帧），人轻轻抖（2026-11-12 工具手感）
			var wframe := action_frame() if action != "" else maxi(0, int(action_timing(shown_tool).hit) - 1)
			var wcell := WORK_CELL / 4.0
			var shake := Vector2(sin(Time.get_ticks_msec() * 0.06) * 0.35, 0.0) if action == "" else Vector2.ZERO
			var wdest := _feet_rect(Rect2(Vector2(-wcell.x * 0.5, 0.5 - wcell.y + WORK_FOOT / 4.0) + shake + recoil, wcell), sheet_scale("work_" + shown_tool))
			# 朝上浇水人背对镜头，水流在人前面（画面里被身体挡住）：先画水流再画人（2026-11-15）
			if action != "" and shown_tool == "watering_can" and row == 1: _draw_water_stream(wframe)
			var swing: Dictionary = _swing_of(shown_tool, row)
			if not swing.is_empty() and swing.get("behind", false): _draw_tool_swing(shown_tool, swing, wdest)
			for layer in WORK_LAYERS:
				if work.has(layer):
					draw_texture_rect_region(work[layer], wdest, Rect2(Vector2(wframe, row) * WORK_CELL, WORK_CELL), action_tint if layer == "metal" else _tint_of(work, layer))
			if not swing.is_empty() and not swing.get("behind", false): _draw_tool_swing(shown_tool, swing, wdest)
			if action == "": queue_redraw()
			elif shown_tool == "watering_can" and row != 1: _draw_water_stream(wframe)
			elif shown_tool in ["eat", "drink"]: _draw_eat_food(wframe)
			if action == "scythe" and work_frames("scythe") == 6: _draw_swing_trail(row, wframe)
			return
		var sheet_name := sheet_now()
		var frame := hold_low_frame if sheet_name == "hold_low" else walk_frame(sheet_name)
		if sheet_name == "hold_low": row = 0
		if picking() and hero.has("pickup") and overhead == null and outfit == "":
			sheet_name = "pickup"
			frame = pickup_frame()
		var sheet: Dictionary = hero[sheet_name]
		var cell := HERO_CELL / 4.0
		# 各张表（走路、跑步、举东西……）按 sheet_scale 以格子底边中点为基准缩放：和站着一样大，再乘人物整体缩放（2026-11-19）
		var k: float = sheet_scale(sheet_name, row)
		var dest := Rect2(Vector2(-cell.x * k * 0.5, 0.5 - cell.y * k - sheet_lift(sheet_name, row)), cell * k)
		if sheet.has("flat"):  # 整张不分层的（裹浴巾的走路图）：不按层换色
			draw_texture_rect_region(sheet["body"], dest, Rect2(Vector2(frame, row) * HERO_CELL, HERO_CELL))
		else:
			for layer in HERO_LAYERS:
				if sheet.has(layer): draw_texture_rect_region(sheet[layer], dest, Rect2(Vector2(frame, row) * HERO_CELL, HERO_CELL), _tint_of(sheet, layer))
		if overhead != null:
			var native := overhead.get_size()
			var icon := native * (overhead_size / maxf(1.0, maxf(native.x, native.y)))
			if hold_low: icon *= HOLD_LOW_SCALE
			draw_texture_rect(overhead, Rect2(overhead_center() - icon * 0.5, icon), false)
		return
	var target := Rect2(-anchor+Vector2(0,bob), size)
	draw_texture_rect(texture, target, false)

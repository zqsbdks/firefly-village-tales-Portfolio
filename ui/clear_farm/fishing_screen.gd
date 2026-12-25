extends "res://ui/components/activity_canvas.gd"
## 全屏钓鱼小游戏（2026-11-12 用户定，钓鱼重做第 3 步；照用户认可的全屏样张第四版 art_work/fishing_minigame_20261112/approved/）：
## 咬钩后切到整屏的水面，没有框。鱼竿在屏幕下方，鱼从上方远处被拉近，远近只看位置（上远下近，近大远小，远处蒙一层水色）；
## 张力条立在右侧，宝箱在左下角（出现时弹出，外面一圈进度，满了闪一下盖到手标记），右上角齿轮和门由 farm 加 GameFrame.corner_buttons。
## 钓到过的鱼（鱼谱里有）画图鉴大图，没钓到过的画画好的模糊鱼影（shadow/，地下河这类暗水用浅色那套）；鱼会摆尾、转身、挣扎。
## 2026-11-12 用户：看得见的画面一律用画好的图，程序只负责动和摆放——张力条、鱼线、鱼影、竿弯度、水花和技能特效都是第四批出的图
## （art_work/fishing_minigame_20261112/cut_fm4.py 切），不再用程序画形状、色块、渐变。
## 五种技能和三种性格的提示图标、特效用 assets/minigames/fishing/ui/、fx/（art_work/fishing_minigame_20261112/cut_minigame.py 切）。
## 拉错方向超过 1 秒竿边闪一下鼠标图标，亮该按的那边。画面里不写字。
## 规则、鱼在哪、技能阶段都照 activity_canvas.gd（同一个引擎快照）；这里只换画法。

const ItemCatalog = preload("res://runtime/item_catalog.gd")
const UI_DIR := "res://assets/minigames/fishing/ui/"
const GEAR_DIR := "res://assets/minigames/fishing/gear/"
const NEAR_LEN := 150.0     ## 鱼在最近处的身长（界面像素）
const FAR_SCALE := 0.5      ## 最远处缩到几成
const WRONG_HINT := 1.0     ## 拉错方向多久以后闪鼠标提示（秒）
const SHADOW_DIR := "res://assets/minigames/fishing/shadow/"
const ROD_H := 0.62         ## 直的那帧竿在画面里占画面高的几成（画面坐标按半分辨率，按比例算）
const ROD_BENDS := ["straight", "slight", "mid", "big"]
const GAUGE_H := 0.66        ## 张力条整根占画面高的几成

var species := ""       ## 这条鱼（或杂物）的物品编号
var known := false      ## 钓到过：画真鱼；没钓到过：画鱼影
var style := ""         ## 性格：endurance 耐力型一直冒泡
var rod_kind := "bamboo"  ## bamboo、wazao、glass、carbon
var charm_id := ""      ## 竿梢挂的竿饰
var wrong_time := 0.0
var _ui := {}
var _ui_meta := {}
var _fish_art: Texture2D
var _charm_tex: Texture2D
var _cue_icon := ""
var _cue_icon_age := 9.0
var _fx_live: Array = []   ## {name, at, age, dur, w, flip}
var _seen_phase := ""
var _seen_state := ""
var _seen_dir := 1
var _turn_age := 9.0
var _fx_clock := 0.0
var _chest_age := -1.0     ## 宝箱出现了多久（-1 是还没出现）
var _chest_full_age := -1.0
var _chest_lost_age := -1.0
var _shadow_meta := {}
var _shadow_tex := {}
## 竿往哪边摆（2026-11-15 用户看第四轮录像：“鱼往右冲，竿不应该偏向左边吗？反方向的拉”）：按着方向键时跟拉的方向（往左拉整根往左压，
## 往右拉往右压），没按时竿梢指向鱼那边（鱼在竿根哪边，带 ±60 像素回差）。_rod_side 从 -1（往左，图水平翻转）到 1（往右）连续变，
## 换边时绕竿根从这边摆过竖直到那边（ROD_SWING 秒），过竖直那一下弯度收直再换翻转的图，不跳；竿根就是手，屏幕上不挪。
var _rod_side := 1.0
var _rod_aim := 1.0
var _rod_side_ready := false
const ROD_SWING := 0.4      ## 竿从一边摆到另一边要几秒（暂定）
## 背着鱼拉（2026-11-15 第六轮）：竿压的那边和鱼不在一边时（鱼在右往左拉、鱼在左往右拉）画 rod_<竿>_counter（竿身往左上斜、竿梢朝右弯，
## 往右压时整张水平翻转），竿梢弯回鱼那边；竿压在鱼那边照旧画 rod_<竿>_bend。两套第 1 帧几乎一样（都接近直、竿梢同一处），
## 只在画到第 1 帧时换套：换边摆过竖直时本来就收直了，原地换（拉着时鱼游过竿根）先在 ROD_MORPH 秒里收直再换、再弯回去，竿根不动。
var _rod_counter := false   ## 现在画的是不是 counter 那套
var _rod_morph := 1.0       ## 换套时弯度乘这个（收直再换）
const ROD_MORPH := 0.12     ## 原地换套收直、弯回各要几秒（暂定）
const ROD_FLAT := 0.3       ## 换边摆到离竖直多近（按 _rod_ease）弯度收到全直
## 竿的动作（2026-11-12 用户：钓鱼时竿不会动）：只用画好的弯度帧切换，加整根绕竿根转一点、挪一点，不拉伸变形。
## 往下压（_rod_lean）按竿摆的那边算：张力越大越压、按着拉再压一点；鱼拽一下、上钩一压往鱼那边拽（拉的方向和鱼相反时竿被往回拽，看得出较劲）；
## 松手收线时竿往上弹一下；快断时抖；上钩那一下猛地一弯（换大弯帧）；钓上来时竿往上一扬（换直的帧）。
var _rod_lean := 0.0        ## 平滑后的往下压的角度（按竿摆的那边）
var _rod_kick := 0.0        ## 弹簧：屏幕上的转角（顺时针为正），鱼拽、上钩往鱼那边，松手往上弹
var _rod_kick_v := 0.0
var _bite_age := 9.0        ## 上钩过了多久
var _lift_age := -1.0       ## 钓上来过了多久（-1 是还没）
var _was_pulling := false

## 背景水动起来（2026-11-14，docs/gameplay/钓鱼手感方案.md 4.1）：背景图交给子节点 Water 用着色器 fishing_water.gdshader 画
## （show_behind_parent，压在这个画布自己画的鱼、线、竿下面），遮罩 mask/water_<地点>_mask.png 里的石头水草不动
## （tools/art/fishing/make_water_masks.py 生成）。没有遮罩整张都晃；没有着色器节点（没跑过帧）照旧直接贴图。
const WaterShader = preload("res://ui/clear_farm/fishing_water.gdshader")
const MASK_DIR := "res://assets/minigames/fishing/mask/"
## 各处的水怎么动（暂定）：flow 整片波纹往哪漂（每秒几个画面高；河、溪顺着画好的水纹方向），amp 晃几像素，period 晃一下几秒，
## sheen 白水纹亮度起伏多大，surge 海浪一阵阵涌。
const WATER_MOTION := {
	"pond": {"flow": Vector2(0.006, 0.003), "amp": 2.8, "period": 4.5, "sheen": 0.18, "surge": 0.0},  # 池塘、湖画面平、白水纹少，晃得大一点才看得出
	"lake": {"flow": Vector2(0.005, 0.0), "amp": 2.6, "period": 5.0, "sheen": 0.16, "surge": 0.0},
	"river": {"flow": Vector2(0.05, -0.035), "amp": 2.6, "period": 3.6, "sheen": 0.14, "surge": 0.0},
	"stream": {"flow": Vector2(0.07, -0.02), "amp": 2.8, "period": 3.2, "sheen": 0.16, "surge": 0.0},
	"sea": {"flow": Vector2(0.0, 0.012), "amp": 2.6, "period": 4.2, "sheen": 0.12, "surge": 1.0},
	"onsen": {"flow": Vector2(0.003, -0.004), "amp": 2.2, "period": 5.5, "sheen": 0.12, "surge": 0.0},
	"cave": {"flow": Vector2(0.004, 0.0), "amp": 1.8, "period": 6.5, "sheen": 0.08, "surge": 0.0},
}
var _water: TextureRect = null
var _water_scene := "-"
## 背景小动静（方案 4.1 第 3 条）：只在画面边上（上面一条、左边一条），中间玩法区不放，同屏有上限。
## 偶尔冒一圈涟漪（2026-11-15 换美术画的 fx/ripple_ring.png，6 帧等宽，原来借标题画面的 ripple.png）；
## 水上漂的东西（2026-11-15 换美术画的 floaters/float_<套>.png，每套一行 4 片方格，floaters.json；原来借标题画面的 petals.png）：
## 池塘、湖、河、溪按季节（春花瓣、夏绿叶、秋红黄叶、冬碎冰片），海边漂海藻碎片，温泉只偶尔漂几片夏叶，地下河头顶是岩顶不漂。
## 顺着水流慢慢漂、转、上下浮。
const FLOAT_DIR := "res://assets/minigames/fishing/floaters/"
const RIPPLE_ART := "res://assets/minigames/fishing/fx/ripple_ring"
const NO_LEAF_SCENES := ["cave"]  ## 不漂东西的钓鱼场景（地下河头顶是岩顶）
const FLOAT_SPARSE := {"onsen": 0.35}  ## 这几处漂得少：到点时只有这个几率真漂一片
const AMB_RING_GAP := [1.4, 3.0]   ## 涟漪隔几秒冒一圈（暂定）
const AMB_RING_CAP := 3
const AMB_LEAF_GAP := [2.5, 5.5]   ## 叶子隔几秒漂来一片（暂定）
const AMB_LEAF_CAP := 3
## 拉扯的反馈（2026-11-14 钓鱼手感方案 3.3，ui/clear_farm/fishing_feel.gd）：farm 给 feel；这里每帧走它的时钟，
## 停帧时画面不动（时钟不走），世界（水、鱼、线、竿、水花）按它算的偏移晃，张力条、宝箱、按钮不晃；竿被拽一下一顿；四边泛红。
var feel = null
var _world_off := Vector2.ZERO
const SHAKE_MARGIN := 14.0   ## 背景水比画面大一圈，晃的时候边上不露底
## 竿的弯度帧（方案 3.4）：ui.json 有 rod_<竿>_bend（横排 frames 帧、每帧同一块画布、butt 竿根、tips 每帧竿梢）就用它，张力每涨 0.12 换一帧；
## 没有就用现有 4 帧（直、微弯、中弯、大弯 = 8 帧里的第 1、3、5、8 帧）取最近的一帧。图换了不用改代码。
const ROD_OLD_AT := [0, 2, 4, 7]
const ROD_STEP := 0.12
var season := "spring"     ## farm 给：这一刻的季节（漂什么叶子）
var calm := false          ## farm 给：设置里“减少动态效果”打开时水只晃一半
var _amb_rings: Array = []   ## {at, age, dur, w}
var _amb_leaves: Array = []  ## {p, v, rot, spin, row, col, age, life, h}
var _amb_ring_clock := 0.8
var _amb_leaf_clock := 0.6
## 背景小动静第二批（2026-11-15 钓鱼手感第四轮，方案 4.1 第 3 条，不出新图）：池塘、湖偶尔在边上冒一串气泡（新水珠图 drop_16/24 里圆的那颗，
## 按水染色、半透明，一颗颗冒出来、轻轻晃、破掉留一小圈水面圈 s_ring）；温泉边上飘热气（房子炊烟那套图 assets/map_format/fx/smoke_*.png，
## 提白、很淡，边升边胀边散）；地下河从上面滴水（水滴落下来，落点冒一圈细涟漪、溅两三颗小水珠）。和涟漪、漂叶一样只在上面一条、左边一条，
## 落点挑遮罩里是水的地方（不落在石头、水草上），同屏有上限。数值暂定。
const AMB_BUBBLE_WATERS := ["pond", "lake"]
const AMB_BUBBLE_GAP := [3.0, 6.5]   ## 隔几秒冒一串
const AMB_BUBBLE_CAP := 6
const AMB_STEAM_GAP := [0.7, 1.4]    ## 温泉隔几秒冒一团热气
const AMB_STEAM_CAP := 5
const AMB_DRIP_GAP := [1.2, 3.2]     ## 地下河隔几秒滴一滴
const AMB_DRIP_CAP := 3
const SMOKE_DIR := "res://assets/map_format/fx/"
var _amb_bubbles: Array = []        ## {at, age, life, size, seed}
var _amb_bubble_queue: Array = []   ## 这一串还没冒出来的：{at, wait, size}
var _amb_bubble_clock := 1.5
var _amb_steam: Array = []          ## {p, v, age, life, k, w, rot, spin}
var _amb_steam_clock := 0.2
var _amb_falls: Array = []          ## 地下河滴下来的水滴和溅起的小水珠（fishing_fx.gd 的水珠格式，h 是离水面多高）
var _amb_drip_clock := 0.8
static var _amb_masks := {}         ## 地点 -> 遮罩 Image（白是水）
var _amb_rng := RandomNumberGenerator.new()
static var _amb_tex := {}
static var _float_meta := {}
## 水花换新图（2026-11-14 钓鱼手感第三轮，方案 4.2，art_work/fishing_feel_20261114/）：上钩 s_bite、跃出水面 s_breach、冲刺拖尾 s_dash、
## 急转半圈水纹 s_turn、鱼尾迹 s_wake（循环）、鱼线入水 V 纹 s_line_cut（循环）、线绷紧甩水珠 s_spray、水面圈 s_ring：按原大的一半画
## （全屏那套按显示大小的 2 倍出图），远处的鱼按远近缩小，按这处水的种类染色（fishing_fx.gd 的 TINTS）。每朵水花再程序发射一把水珠
## （drop_16/24/32，带重力、随机方向），大的落回水面冒一个小水面圈；上钩、钓起的水花落下去留一圈水面圈（余波）。
## 尾迹只在鱼游得快、冲刺、下潜时出来（2026-11-12 用户嫌平时一直拖尾迹、冒气泡违和）；V 纹贴着鱼线入水的地方，很小。
## 鱼在水里（方案 3.3）：鱼交给子节点 Fish 画（压在背景水上、水面圈和鱼线下面），着色器 fishing_fish.gdshader 读身后的水面，
## 按远近叠一层水色、把白水纹提亮到鱼身上；前面一个 BackBufferCopy 先拷一份屏幕。没有子节点（没跑过帧）时照旧画在这一层。
const FishShader = preload("res://ui/clear_farm/fishing_fish.gdshader")
const FX_PX := 2.0          ## 全屏特效 2 源像素画 1 界面像素
const DROP_G := 1500.0      ## 水珠的重力（界面像素每秒²，近处；远处按远近缩小）
const WAKE_ALPHA := 0.6     ## 尾迹最浓多少（暂定）
const NEW_FX := ["s_bite", "s_breach", "s_dash", "s_turn", "s_wake", "s_line_cut", "s_spray", "s_ring",
	"s_warn", "s_dive", "s_feint", "s_escape"]  ## 新图（中性水白），染色；后四个是 11-15 照新水花画法重画的警示、下潜、装死、脱钩
const SURFACE_FX := ["s_ring", "s_turn", "s_open_ring"]  ## 贴着水面的圈：画在鱼线、水花柱下面
const TURN_GAP := 0.6       ## 鱼转身冒急转水纹，最快隔几秒一次
const LINE_CUT_TILT := 0.24 ## V 纹图上从尖头往右上斜着张开（约 14 度），转的时候扣掉
## 挣扎溅水（activity_canvas.gd 的 _thrash，张力过半或放技能时隔一会儿一下）：旧图 s_thrash 是深蓝粗描边，和新水花放在一起像贴纸，
## 有新图时改画缩小的甩水珠 s_spray（往鱼游的反方向甩）加几颗程序水珠。
const THRASH_SPRAY := 0.55
## 鱼身叠的水色（fishing_fish.gdshader 的 water_tint）：各处背景水面的颜色，最亮的分量拉到 1。
const FISH_WATER := {"pond": Color(0.14, 0.95, 1.0), "lake": Color(0.10, 0.85, 1.0), "river": Color(0.17, 0.88, 1.0), "stream": Color(0.27, 0.93, 1.0),
	"sea": Color(0.07, 0.85, 1.0), "onsen": Color(0.61, 1.0, 0.94), "cave": Color(0.05, 0.53, 1.0)}
var _fish_layer: Control = null
var _water_drops: Array = []     ## 程序发射的水珠（父类的 _drops 是斗虫的）
var _drop_rng := RandomNumberGenerator.new()
var _fish_vel := Vector2.ZERO    ## 鱼在屏幕上游多快（不算屏幕晃，平滑过）
var _fish_prev := Vector2.INF
var _wake := 0.0                 ## 尾迹浓淡 0～1（跟游速走）
var _cut_dir := Vector2.UP       ## 鱼线入水点往哪走（V 纹尖头朝它）
var _seen_precision := 0
var _turn_fx_clock := 0.0
## 危险边框（2026-11-14 第三轮主管看第二轮截图：红边太厚、太不透明，盖住了画面边上一大块）：读图时透明度取 EDGE_GAMMA 次方
## （往里淡得快，边变薄），整张再往外推出去一截（张力刚过八成五推 EDGE_PUSH[0]、顶满推 EDGE_PUSH[1]，张力越高边越宽）；
## 浓淡交给 fishing_feel.gd 的 danger_alpha（最浓 0.6，快断线时一下一下地闪），最浓时底下的水也看得清。
const EDGE_GAMMA := 1.8
const EDGE_PUSH := [Vector2(34, 20), Vector2(22, 12)]
static var _edge_tex: Texture2D = null
## 钓起那一段（2026-11-15 钓鱼手感第四轮，用户：钓起后全屏画面马上淡出，鱼跃只看得到停帧那一下）：鱼跃出水（CATCH_RISE 秒升到最高，
## 近处跃 CATCH_HIGH 个画面高，越升越慢，头先往上翘），在最高点停一下（fishing_feel 的 catch_apex：停帧 0.15 秒、往前冲、手柄震），
## 再被鱼线提起、挂到竿梢外侧下面（CATCH_LIFT 秒，竿往上扬，头朝上挂着晃）。出了水不再叠水色，没钓到过的鱼影换成真图（杂物是图标，不摆尾），
## 身上往下滴水。farm 结算照旧马上做，等这一段演完（或按键跳过）才关全屏画面淡出回地图，连淡出一共不超过 1.5 秒。
const CATCH_RISE := 0.36
const CATCH_LIFT := 0.4
const CATCH_HIGH := 0.3
var _catch_age := -1.0           ## 钓起那一段演了多久（-1 是没在演；停帧时不走）
var _catch_from := Vector2.ZERO  ## 出水那一点（不算屏幕晃）
var _catch_apex := false         ## 最高点那一下做过了
var _catch_drip_clock := 0.0
## 钓鱼玩法深化第一版（2026-11-15，docs/gameplay/钓鱼玩法深化方案.md 第八节；引擎 bite 5 的快照 signature）：
## 招牌动作的预兆和身姿、破绽“现在！”、水草缠线、天气和时间、钓起庆祝和破纪录。2026-11-15 看得见的都换成画好的图
## （art_work/fishing_v1_art_20261115/README.md：预兆图标、两键鼠标、水草叶子、金章量尺、雨雪萤火虫、破绽金圈、光芒金星、长跑尾迹），
## 程序只管动和摆放；图没读到时才退回原来的程序画。
## 鱼身弯交给 fishing_fish.gdshader（摆尾、卷起、拉直、翻白、一闪），这里每帧算好参数（_body_pose）。
const Weeds = preload("res://ui/clear_farm/fishing_weeds.gd")
const Scenery = preload("res://ui/clear_farm/fishing_scenery.gd")
const LEAP_H := 70.0        ## 跃出水最高离水面几像素（近处，远处按远近缩）
## 预兆图标（2026-11-15 新图，art_work/fishing_v1_art_20261115/README.md）；装死醒来那一下也是预兆。图没读到时借 SIG_CUES_OLD 的旧三种。
const SIG_CUES := {"leap": "cue_leap", "run": "cue_run", "spin": "cue_spin", "burrow": "cue_burrow", "feint": "cue_feint"}
const SIG_CUES_OLD := {"cue_leap": "cue_surge", "cue_run": "cue_surge", "cue_spin": "cue_turn", "cue_burrow": "cue_dive", "cue_feint": "cue_surge"}
const CELEBRATE_HOLD := 0.9 ## 大鱼、第一次钓到：挂好后再庆祝几秒
const RECORD_HOLD := 1.5    ## 破了尺寸纪录：量尺、盖章再留几秒
const ZOOM_TO := 1.28       ## 庆祝时镜头拉近到几倍
var weather := "sun"        ## farm 给：今天的天气、几点、是不是有岩顶（set_scene_light）
var minute := 600
var sheltered := false
var catch_stars := 0        ## farm 给：这条鱼几星、这一竿多大、鱼谱里原来的最大（set_catch_info）
var catch_size := 0
var catch_best := 0
var _weeds = Weeds.new()
var _weeds_ready := false
var _scenery = Scenery.new()
var _scenery_ready := false
var _tint_layer: Control = null   ## 天色：调色着色器 fishing_grade.gdshader 读前面 TintCopy 拷的画面
var _tint_copy: BackBufferCopy = null
var _glow_layer: Control = null
const GradeShader = preload("res://ui/clear_farm/fishing_grade.gdshader")
var _light := Color.WHITE
var _sig_phase := ""        ## 这一刻招牌动作的阶段（omen、leap、run、spin、burrow、feint、surge、opening，空是平时）
var _sig_age := 0.0         ## 这个阶段过了多久
var _sig_seen_event := 0
var _bp := {"wave": 0.0, "curl": 0.0, "belly": 1.0, "pale": 0.0, "flash": 0.0, "spin": 0.0, "stretch": 1.0, "lift": 0.0}
var _rub_clock := 0.0
# 缠水草的代价看得见（2026-11-15 用户：“被水草给缠住之后，是有什么惩罚吗？我也没看出来”，方案第十一节）：
# 线被磨的那一点冒碎屑（2026-11-15 换美术画的各水域碎叶 weeds/bits_<套>.png，原来从叶子图上切一小块）、
# 线起毛刺（2026-11-15 换美术画的 fx/line_burr.png 4 帧，按磨了几成取帧，原来拿线图切几截支棱出来），越磨越多；
# 磨到 FRAY_HOT 以上线发红、抖，张力条一闪一闪；真断了：线“啪”地弹回竿梢、鱼拖着断线头游走、断线提示图标弹出来（不写字）。
const FRAY_HOT := 0.62        ## 磨到几成开始发红、抖、张力条闪
const FRAY_BIT_GAP := [0.32, 0.06]   ## 冒碎屑的间隔（刚缠住 → 快断）
const BURR_ART := "res://assets/minigames/fishing/fx/line_burr"
const BURR_SIZE := 56.0       ## 毛刺一帧画多大（屏幕像素，帧 64 见方）
const WEED_DIR := "res://assets/minigames/fishing/weeds/"
## 各处水草碎叶用哪一套（bits.json：lake 池塘湖、river 河溪、onsen 温泉、cave 地下河；海边借河的）
const BITS_SETS := {"pond": "lake", "lake": "lake", "river": "river", "stream": "river", "sea": "river", "onsen": "onsen", "cave": "cave"}
static var _fray_art := {}
const BREAK_SHOW := 1.7       ## 断线那一段演多久（farm 等它演完再关全屏画面）
const BREAK_RECOIL := 0.4     ## 断线头弹回竿梢用几秒
const BREAK_HINT_AT := 0.45   ## 断线提示图标几秒后弹出来
var _fray_bits: Array = []    ## {p, v, rot, spin, age, life, tex, src, w}（屏幕坐标，不算屏幕晃）
var _fray_clock := 0.0
var _break_age := -1.0        ## 断线那一段演了几秒（-1 没在演）
var _break_at := Vector2.ZERO ## 线从哪断的（不算屏幕晃）
var _break_dir := 1
var _run_trail := 0.0       ## 长跑尾迹浓几成（进长跑淡入、跑完淡出）
var _celebrate := false
var _record := false
var _sparks: Array = []     ## 庆祝的金色小星：{p, v, age, life, s, rot}
var _zoom := 1.0
var _zoom_at := Vector2.ZERO
var _hud: Control = null    ## 最上面一层：张力条、宝箱、提示图标、纪录量尺（不被天色压暗，_cv 指向它）
var _cv: CanvasItem = self
var _hold_age := -1.0       ## 鱼挂好以后又过了多久（庆祝、破纪录的计时）


func _ready() -> void:
	super._ready()
	_background_style = null
	custom_minimum_size = Vector2.ZERO
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(UI_DIR + "ui.json")) if FileAccess.file_exists(UI_DIR + "ui.json") else null
	_ui_meta = parsed if parsed is Dictionary else {}
	var sp = JSON.parse_string(FileAccess.get_file_as_string(SHADOW_DIR + "shadow.json")) if FileAccess.file_exists(SHADOW_DIR + "shadow.json") else null
	_shadow_meta = sp if sp is Dictionary else {}


## farm 拉竿进小游戏时给：这条鱼、认不认得、性格、手里的竿、竿梢的竿饰。
func setup_fish(species_id: String, is_known: bool, fish_style: String, rod: String, charm: String) -> void:
	species = species_id
	known = is_known
	style = fish_style
	rod_kind = rod
	charm_id = charm
	_fish_art = _load_fish(species_id)
	var path := GEAR_DIR + charm + "_mini.png"
	_charm_tex = load(path) if charm != "" and ResourceLoader.exists(path) else null
	_danger_edge(_ui_pic("fm_danger_edge"))  # 变薄的危险边框只做一次（静态缓存），放在上钩停帧这一下做，拉扯中不卡


## farm 拉竿进小游戏时给：今天的天气、几点（分钟）、在不在有岩顶的地方（地下河不下雨、不跟时间变）。
func set_scene_light(w: String, m: int, roofed: bool) -> void:
	weather = w
	minute = m
	sheltered = roofed
	_scenery_ready = false


## farm 拉竿进小游戏时给：几星、这一竿的尺寸、鱼谱里这种鱼原来的最大尺寸（0 是没钓到过）。钓起时据此定要不要庆祝、破没破纪录。
func set_catch_info(stars: int, size_cm: int, best_cm: int) -> void:
	catch_stars = stars
	catch_size = size_cm
	catch_best = best_cm


## 设置开关（每次现读，改了马上生效）：减少动态效果、减少闪烁。
func _opt(key: String) -> bool:
	if feel != null and feel.settings != null: return bool(feel.settings.get_value(key))
	return calm if key == "reduce_motion" else false


## 鱼的图鉴大图去掉四周空白、缩成 256 宽（没有图鉴图用物品图标）。
static func _load_fish(id: String) -> Texture2D:
	var item: Dictionary = ItemCatalog.item(id)
	for key in ["codex", "icon"]:
		var path := "res://" + str(item.get(key, ""))
		if str(item.get(key, "")) == "" or not ResourceLoader.exists(path): continue
		var src: Texture2D = load(path)
		var img := src.get_image() if src != null else null
		if img == null or img.is_empty(): continue
		if img.is_compressed(): img.decompress()
		var used := img.get_used_rect()
		if used.has_area(): img = img.get_region(used)
		img.resize(256, maxi(1, roundi(float(img.get_height()) * 256.0 / img.get_width())), Image.INTERPOLATE_LANCZOS)
		return ImageTexture.create_from_image(img)
	return null


func _ui_pic(name: String) -> Texture2D:
	if not _ui.has(name):
		var path := UI_DIR + name + ".png"
		_ui[name] = load(path) if ResourceLoader.exists(path) else null
	return _ui[name]


# ---------------------------------------------------------------- 布局（覆盖 activity_canvas 的面板布局）
func water_rect() -> Rect2:
	return Rect2(Vector2.ZERO, size)


## 张力条整根（外框图）在屏幕上的位置：右边，竖着居中。
func _gauge_box() -> Rect2:
	var fs: Array = _ui_meta.get("gauge", {}).get("size", [199, 933])
	var h := size.y * GAUGE_H
	var w := float(fs[0]) * h / float(fs[1])
	return Rect2(size.x - w - 8.0, (size.y - h) * 0.5 + 6.0, w, h)


## rect 是张力条里槽的位置（屏幕坐标）。
func fishing_line_status() -> Dictionary:
	var box := _gauge_box()
	var g: Dictionary = _ui_meta.get("gauge", {})
	var slot: Array = g.get("slot", [49, 127, 107, 668])
	var k := box.size.y / float(g.get("size", [199, 933])[1])
	return {"rect": Rect2(box.position + Vector2(float(slot[0]), float(slot[1])) * k, Vector2(float(slot[2]), float(slot[3])) * k),
		"color": fishing_line_color(float(state.get("tension", 0)))}


func _depth_scale(depth: float) -> float:
	return lerpf(1.0, FAR_SCALE, clampf(depth, 0.0, 1.0))


## 鱼在屏幕上的位置：左右照引擎的 x，远近照 depth（远在上、近在下）。
func fishing_fish_position() -> Vector2:
	if _catch_age >= 0.0: return _catch_now().at + _world_off
	var x := clampf(float(state.get("x", 0)), -1.0, 1.0) if _break_age < 0.0 else clampf(float(state.get("x", 0)), -1.6, 1.6)  # 断线后鱼游出画面
	var depth := clampf(float(state.get("depth", 0.8)), 0.0, 1.0)
	return Vector2(lerpf(110.0, size.x - 130.0, (x + 1.0) * 0.5), lerpf(size.y - 118.0, 72.0, depth) - float(_bp.lift)) + _world_off


## 鱼在水面上那一点（跃出时是它下面的水面；水花、尾迹、涟漪按这里放）。
func _fish_water_pos() -> Vector2:
	return fishing_fish_position() + Vector2(0.0, float(_bp.lift))


func fishing_geometry() -> Dictionary:
	var g := super.fishing_geometry()
	g.rod_base = Vector2(size.x * 0.40, size.y + 9.0) + _world_off
	var meta: Dictionary = _ui_meta.get("rod_%s_straight" % rod_kind, {})
	var reach := Vector2(size.x * 0.14, -size.y * ROD_H)
	if not meta.is_empty(): reach = (Vector2(float(meta.tip[0]), float(meta.tip[1])) - Vector2(float(meta.butt[0]), float(meta.butt[1]))) * _rod_scale()
	g.rod_tip = g.rod_base + reach
	return g


# ---------------------------------------------------------------- 每帧：提示图标、特效、鼠标提示
func _process(delta: float) -> void:
	# 停帧：这几帧小游戏的时钟不走（水、鱼、水花、竿都停住），feel 自己的时钟照走（不然停不完）
	var still: bool = feel != null and feel.frozen()
	if feel != null:
		feel.tick(delta)
		_world_off = feel.shake_offset() * shake_scale
	time_scale = 0.0 if still else 1.0
	super._process(delta)
	if kind == "fish":
		_water_tick()
		_fish_layer_tick()
		_overlay_tick()
	if paused or kind != "fish": return
	var step := _step
	_ambient_tick(step)
	_sig_tick(step)
	_scenery.step(step, size, fishing_fish_position() - _world_off if str(state.get("state", "")) == "FIGHT" else Vector2.INF)
	_sparks_tick(step)
	if _catch_age >= 0.0: _catch_tick(step)
	if _break_age >= 0.0: _break_tick(step)
	_cue_icon_age += step
	_turn_age += step
	_fx_clock -= step
	_turn_fx_clock -= step
	for f in _fx_live: f.age += step
	_fx_live = _fx_live.filter(func(f): return f.age < f.dur)
	# 水珠落回水面：大的冒一个小水面圈（同屏特效多了不冒）
	for d in FishFx.step_drops(_water_drops, step):
		if int(d.size) >= 24 and _fx_live.size() < 16:
			var dp: Vector2 = d.p
			_spawn_fx("s_ring", dp + _world_off, FishFx.native_width("s_ring", FX_PX) * 0.16 * float(d.get("scale", 1.0)), 0.45)
	if _chest_age >= 0.0: _chest_age += step
	if _chest_full_age >= 0.0: _chest_full_age += step
	if _chest_lost_age >= 0.0: _chest_lost_age += step
	var now := str(state.get("state", ""))
	var phase := str(state.get("phase", "steady"))
	var skill := str(fishing_precision().get("skill", ""))
	var fish := fishing_fish_position()
	var dir := int(state.get("swim_direction", 0))
	var depth := clampf(float(state.get("depth", 0.8)), 0.0, 1.0)
	var k := _depth_scale(depth)  # 远处的鱼、水花按远近缩小
	var fl := NEAR_LEN * k  # 这一刻鱼多长（旧特效按鱼长放大）
	var butt_x := size.x * 0.40 + _world_off.x
	if fish.x < butt_x - 60.0: _rod_aim = -1.0
	elif fish.x > butt_x + 60.0: _rod_aim = 1.0
	_track_fish(fish, step, now, phase)
	for f in _thrash:  # 挣扎溅水新冒出来的那一下，甩几颗水珠
		if not f.has("splashed"):
			f.splashed = true
			if FishFx.own("s_spray"): _splash_drops(f.at, k, 3, [16, 24], [25.0, 60.0], 90.0)
	if dir != 0 and dir != _seen_dir:
		# 鱼转身：转过去的那一边冒半圈急转水纹，最快 0.6 秒一次；急转技能（引擎在进 quick_turn 那一步同时调头）一定冒、大一点
		if now == "FIGHT" and _seen_state == "FIGHT" and (_turn_fx_clock <= 0.0 or phase == "quick_turn"):
			_turn_fx_clock = TURN_GAP
			_spawn_fx("s_turn", fish - Vector2(dir * fl * 0.3, 0.0), _fxw("s_turn", k, fl * 1.6) * (1.0 if phase == "quick_turn" else 0.75), 0.7, dir < 0)
		_seen_dir = dir
		_turn_age = 0.0
	_rod_motion(step, now)
	if now == "FIGHT":
		if _seen_state != "FIGHT":
			_spawn_fx("s_bite", fish, _fxw("s_bite", k, fl * 1.6), 0.85)
			_splash_drops(fish, k, 10, [16, 24, 32], [50.0, 140.0], 180.0)
			_spawn_fx("s_ring", fish, _fxw("s_ring", k, fl * 1.6) * 0.9, 1.0, false, 0.0, 0.55)  # 余波：水花落下去留一圈
			var first_event = fishing_precision().get("event", {})
			_seen_precision = int(first_event.get("id", 0)) if first_event is Dictionary else 0
			_bite_age = 0.0
			_rod_kick_v += 2.6 * _rod_aim  # 上钩那一下往鱼那边猛地一压
		# 提示图标：要冲了、要下潜、要转身；招牌动作的预兆按它是哪一招（bite 5）
		var cue := ""
		var sig_kind := str(state.get("signature", {}).get("kind", ""))
		if phase == "warning" and bool(state.get("signature", {}).get("omen", false)) and SIG_CUES.has(sig_kind): cue = SIG_CUES[sig_kind]
		elif phase == "warning": cue = "cue_dive" if skill == "dive" else "cue_surge"
		elif phase == "turning": cue = "cue_turn"
		if cue != _cue_icon:
			_cue_icon = cue
			_cue_icon_age = 0.0
		if phase != _seen_phase:
			if phase == "warning" and skill != "dive": _spawn_fx("s_warn", fish, fl * 1.5, 0.55)
			elif phase == "quick_turn" and not FishFx.own("s_turn"): _spawn_fx("s_tail", fish, fl * 1.5, 0.5, dir < 0)  # 有新图时急转水纹在上面转身那里放
			elif phase == "dive": _spawn_fx("s_dive", fish + Vector2(0, 6), fl * 1.5, 0.6)
			elif phase == "surge":
				if depth < 0.35:  # 离得近时猛冲先跃出水面
					_spawn_fx("s_breach", fish, _fxw("s_breach", k, fl * 1.8), 0.9)
					_splash_drops(fish, k, 8, [16, 24, 32], [70.0, 170.0], 200.0)
				_spray(fish, k)  # 线一下绷直，甩出一串水珠
			if _seen_phase == "feint" and phase in ["warning", "surge"]: _spawn_fx("s_feint", fish, fl * 1.5, 0.55, dir < 0)
		if phase == "surge" and _fx_clock <= 0.0:
			_fx_clock = 0.22
			# 新图的拖尾：浪头在左、往右拖（往左冲不翻），锚点是浪头，放在鱼尾那一截
			var dash_flip := dir > 0 if FishFx.own("s_dash") else dir < 0
			_spawn_fx("s_dash", fish - Vector2(dir * fl * (0.35 if FishFx.own("s_dash") else 0.55), 0), _fxw("s_dash", k, fl * 2.0), 0.55, dash_flip)
		# 精准收线成功：鱼被拽近一截，溅起水花
		var pev = fishing_precision().get("event", {})
		if pev is Dictionary and int(pev.get("id", 0)) != _seen_precision:
			_seen_precision = int(pev.get("id", 0))
			if str(pev.get("kind", "")) == "success":
				_spawn_fx("s_ring", fish, _fxw("s_ring", k, fl * 1.6) * 0.75, 0.8)
				_splash_drops(fish, k, 6, [16, 24], [40.0, 100.0], 150.0)
		# 2026-11-12 用户：鱼一直冒气泡很违和——平时不冒气泡、不拖尾迹，只在放技能（冲刺、下潜、急转、装死甩头）那一下出对应的水花。
		# 宝箱：出现、满了
		if bool(state.get("treasure_visible", false)):
			if _chest_age < 0.0: _chest_age = 0.0
			if _chest_ratio() >= 0.999 and _chest_full_age < 0.0: _chest_full_age = 0.0
		# 拉错方向的时间
		var correct := input_left != input_right and (dir == 0 or (input_left and dir > 0) or (input_right and dir < 0))
		wrong_time = wrong_time + step if input_known and input_left != input_right and not correct else 0.0
	elif now == "TERMINAL" and _seen_state == "FIGHT":
		var result: Dictionary = state.get("result", {})
		match str(result.get("reason", "")):
			"line_broken":
				_spawn_fx("snap", _break_at + _world_off if _break_age >= 0.0 else fish.lerp(_tip_now(), 0.4), 110.0, 0.55)  # 从断开那一点崩开
				_spawn_fx("s_ring", fish, _fxw("s_ring", k, fl * 1.6), 0.9)
				_splash_drops(fish, k, 5, [16, 24], [30.0, 80.0], 120.0)
			"escaped":
				_spawn_fx("s_escape", fish, fl * 2.0, 0.8, dir < 0)
				_spawn_fx("s_ring", fish, _fxw("s_ring", k, fl * 1.6) * 0.8, 0.9)
		if bool(result.get("caught", false)) and _catch_age >= 0.0:
			# 钓起那一段（farm 已经开演）：鱼正从这里跃出去，水花从头放，余波圈等水花落下去再冒；竿上扬、完美章到最高点停过再来（_catch_tick）
			var out := _catch_from + _world_off
			_spawn_fx("s_breach", out, _fxw("s_breach", k, fl * 1.8), 0.9)
			_splash_drops(out, k, 14, [16, 24, 32], [90.0, 220.0], 220.0)
			_spawn_fx("s_ring", out, _fxw("s_ring", k, fl * 1.8), 1.1, false, 0.0, 0.45)
		elif bool(result.get("caught", false)):
			# 没演钓起那一段（画面太小等）：照旧直接从跃得最高那几帧放
			_spawn_fx("s_breach", fish, _fxw("s_breach", k, fl * 1.8), 0.9, false, 0.0, -0.33)
			_splash_drops(fish, k, 14, [16, 24, 32], [90.0, 220.0], 220.0)
			_spawn_fx("s_ring", fish, _fxw("s_ring", k, fl * 1.8), 1.1, false, 0.0, 0.6)  # 余波
			_lift_age = 0.0  # 竿往上一扬
		if bool(result.get("perfect", false)) and _catch_age < 0.0: _spawn_fx("perfect", Vector2(size.x * 0.5, size.y * 0.42), 200.0, 0.8)
		if _chest_age >= 0.0 and not bool(result.get("treasure", false)): _chest_lost_age = 0.0
		_cue_icon = ""
		wrong_time = 0.0
	_seen_state = now
	_seen_phase = phase


## 竿的弹簧和偏转：每帧走一步。
func _rod_motion(step: float, now: String) -> void:
	_bite_age += step
	if _lift_age >= 0.0: _lift_age += step
	var pulling := now == "FIGHT" and input_left != input_right
	# 竿往哪边摆：按着拉跟拉的方向，没按指向鱼；第一帧直接到位，之后匀速摆过去（画的时候再缓进缓出）；
	# 钓起那一段不再换边，正摆到一半的摆完到现在这边（不停在竖直那儿）
	var want := _rod_sign() if _catch_age >= 0.0 else ((-1.0 if input_left else 1.0) if pulling else _rod_aim)
	_rod_side = move_toward(_rod_side, want, step * 2.0 / ROD_SWING) if _rod_side_ready else want
	# 竿压的那边和鱼不在一边就换 counter 那套；只在画到第 1 帧时换（两套第 1 帧接得上），不然先收直
	var want_counter := _rod_sign() != _rod_aim and not _rod_strip("counter").is_empty()
	if want_counter != _rod_counter:
		if not _rod_side_ready or _rod_morph <= 0.0 or _rod_strip_frame(8) == 0: _rod_counter = want_counter
		elif absf(_rod_side) >= 1.0: _rod_morph = move_toward(_rod_morph, 0.0, step / ROD_MORPH)  # 正在换边时等它摆过竖直再换
	else:
		_rod_morph = move_toward(_rod_morph, 1.0, step / ROD_MORPH)
	_rod_side_ready = true
	if _was_pulling and not pulling and now == "FIGHT": _rod_kick_v -= 1.4 * _rod_sign()  # 松手收线：竿往上弹一下
	_was_pulling = pulling
	if feel != null: _rod_kick_v += feel.take_rod_kick() * _rod_aim  # 鱼拽一下竿一顿，冲刺、急转、甩头猛拽一下（fishing_feel.gd）：往鱼那边拽
	var tension := clampf(float(state.get("tension", 0)), 0.0, 1.0) if now == "FIGHT" else 0.0
	# 往下压（按竿摆的那边）：张力越大越压；按着拉时再压一点
	var target := tension * 0.16 + (0.04 if pulling else 0.0)
	_rod_lean = lerpf(_rod_lean, target, minf(1.0, step * 6.0))
	_rod_kick_v += (-_rod_kick * 140.0 - _rod_kick_v * 12.0) * step
	_rod_kick += _rod_kick_v * step


## 这一刻竿整根绕竿根转多少（屏幕上的弧度，顺时针为正）：往右压的竿照画好的图（竿梢在右上），往左压的把图水平翻转；
## 换边途中整根转到竖直再转到另一边（_rod_swing_angle），往下压按竿摆的那边，鱼拽的弹簧已经是屏幕上的方向。
func _rod_angle() -> float:
	var t := clampf(float(state.get("tension", 0)), 0.0, 1.0)
	var e := _rod_ease()
	var forward := _rod_lean
	forward += sin(animation_time * 37.0) * 0.018 * maxf(0.0, t - 0.6) / 0.4  # 快断时抖
	forward += sin(animation_time * 61.0) * 0.035 * float(state.get("tug", {}).get("overload", 0.0))  # 顶在满格：竿梢抖得厉害
	var kick := _rod_kick
	if _lift_age >= 0.0:  # 钓上来往上扬
		var u := minf(1.0, _lift_age / 0.25)
		forward = lerpf(forward, -0.38, u)
		kick *= 1.0 - u
	# 鱼往哪边游，竿梢往哪边偏一点
	var dir := float(int(state.get("swim_direction", 0)))
	return _rod_swing_angle(e) + forward * e + kick + dir * 0.05 * t


## 竿摆到哪了（缓进缓出）：-1 整根往左、1 往右、0 竖直。
func _rod_ease() -> float:
	return smoothstep(0.0, 1.0, (_rod_side + 1.0) * 0.5) * 2.0 - 1.0


## 竿往哪边压：-1 往左（图水平翻转）、1 往右。
func _rod_sign() -> float:
	return -1.0 if _rod_side < 0.0 else 1.0


## 竿图横着要不要翻（1 照原图、-1 水平翻转）：bend 往左压时翻；counter 原图就往左上斜，往右压时翻。
func _rod_flip() -> float:
	return -_rod_sign() if _rod_counter else _rod_sign()


## 竿直的那帧往右斜多少（竿根到竿梢和竖直的夹角，竹竿约 34°）。按 bend 量（counter 第 1 帧和翻转的 bend 第 1 帧一样斜）。
func _rod_rest_angle() -> float:
	var strip := _rod_strip("bend")
	var meta: Dictionary = strip.get("meta", _ui_meta.get("rod_%s_straight" % rod_kind, {}))
	if meta.is_empty(): return 0.5
	var tip: Array = meta.tips[0] if not strip.is_empty() else meta.tip
	return atan2(float(tip[0]) - float(meta.butt[0]), float(meta.butt[1]) - float(tip[1]))


## 换边途中整根绕竿根转多少：摆到竖直（e = 0）时直的那帧正好竖着，过了竖直换翻转的图，两边接得上。
func _rod_swing_angle(e: float) -> float:
	return (1.0 - absf(e)) * _rod_rest_angle() * (1.0 if e < 0.0 else -1.0)


## 上钩那一下（2026-11-14 钓鱼手感）：甩竿“嗖”接线绷紧“嘣”（fish_hookset），代替通用画面的收线“咔”。
func _cue(value: String) -> void:
	if value != "hook":
		super._cue(value)
		return
	if is_instance_valid(audio_cues): audio_cues.play_cue(value)
	var a = get_node_or_null("/root/Audio") if sound_enabled and is_inside_tree() else null
	if a != null: a.sfx("fish_hookset")


## 放一段特效：at 是屏幕上的位置（含这一刻的屏幕晃，存的时候去掉，画的时候再加当时的晃），rot 绕锚点转，delay 晚几秒出来。
func _spawn_fx(name: String, at: Vector2, w: float, dur: float, flip: bool = false, rot: float = 0.0, delay: float = 0.0, alpha: float = 1.0) -> void:
	if not FishFx.has(name): return
	_fx_live.append({"name": name, "at": at - _world_off, "age": -delay, "dur": dur, "w": w, "flip": flip, "rot": rot, "alpha": alpha})


## 新图按原大的一半画（全屏那套按显示大小的 2 倍出图），乘远近缩放 k；没有新图照原来按鱼长算的宽。
func _fxw(name: String, k: float, fallback: float) -> float:
	return FishFx.native_width(name, FX_PX) * k if FishFx.own(name) else fallback


## 一把水珠（界面像素）：n 颗，sizes 挑 drop_16/24/32，up 往上蹦多高，side 往旁边飞多快，bias 整把往哪边甩；k 远近缩放。
func _splash_drops(at: Vector2, k: float, n: int, sizes: Array, up: Array, side: float, bias: Vector2 = Vector2.ZERO) -> void:
	if not FishFx.own("drop_%d" % int(sizes[0])): return
	FishFx.emit_drops(_water_drops, _drop_rng, at - _world_off, {"n": n, "sizes": sizes, "up": [float(up[0]) * k, float(up[1]) * k], "side": side * k,
		"depth": 0.5, "gravity": DROP_G * k, "spread": 10.0 * k, "bias": bias * k, "scale": k})


## 线一下绷直（冲刺）：入水点往竿那边一点甩出一串水珠（s_spray 顺着鱼线，再加程序水珠往竿那边甩）。
func _spray(fish: Vector2, k: float) -> void:
	var tip := _tip_now()
	var mouth := _mouth(fish)
	var along := (tip - mouth).normalized()
	var at := mouth.lerp(tip, 0.15)
	_spawn_fx("s_spray", at, _fxw("s_spray", k, 128.0 * k), 0.6, false, along.angle())
	_splash_drops(at, k, 7, [16, 24], [30.0, 80.0], 90.0, along * 160.0)


## 每帧记鱼游多快（不算屏幕晃）：尾迹跟游速走，V 纹尖头朝入水点走的方向（鱼游的方向加上往竿那边收）。
func _track_fish(fish: Vector2, step: float, now: String, phase: String) -> void:
	var raw := fish - _world_off
	var fighting := now == "FIGHT"
	if fighting and _fish_prev != Vector2.INF and step > 0.0:
		_fish_vel = _fish_vel.lerp((raw - _fish_prev) / step, minf(1.0, step * 8.0))
	elif not fighting:
		_fish_vel = _fish_vel.lerp(Vector2.ZERO, minf(1.0, step * 4.0))
	if step > 0.0: _fish_prev = raw if fighting else Vector2.INF
	var wake_to := clampf((_fish_vel.length() - 40.0) / 140.0, 0.0, 1.0) if fighting else 0.0
	if fighting and phase in ["surge", "dive", "run", "burrow"]: wake_to = maxf(wake_to, 0.9)
	if float(_bp.lift) > 4.0: wake_to = 0.0  # 跃出水时没有尾迹
	_wake = move_toward(_wake, wake_to, step * 3.0)
	if fighting and is_inside_tree():
		var want := _fish_vel + (_tip_now() - _mouth(fish)).normalized() * 40.0
		var turned := _cut_dir.lerp(want.normalized(), minf(1.0, step * 6.0))
		if want.length() > 1.0 and turned.length() > 0.05: _cut_dir = turned.normalized()


func _chest_ratio() -> float:
	if state.has("treasure_ratio"): return clampf(float(state.treasure_ratio), 0.0, 1.0)
	return clampf(float(state.get("treasure_progress", 0.0)) / 2.0, 0.0, 1.0)


# ---------------------------------------------------------------- 背景水、边上的小动静（2026-11-14）
func _water_tick() -> void:
	if fishing_scene != _water_scene:
		_water_scene = fishing_scene
		var place := fishing_scene if WATER_MOTION.has(fishing_scene) else "pond"
		var bg := _fish_pic("water_" + fishing_scene) if fishing_scene != "" else null
		if bg == null: bg = _fish_pic("water_pond")
		if _water == null:
			_water = TextureRect.new()
			_water.name = "Water"
			_water.show_behind_parent = true
			_water.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_water.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_water.stretch_mode = TextureRect.STRETCH_SCALE
			_water.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			var mat := ShaderMaterial.new()
			mat.shader = WaterShader
			_water.material = mat
			add_child(_water)
		_water.texture = bg
		var m: ShaderMaterial = _water.material
		var mask_path := MASK_DIR + "water_%s_mask.png" % place
		m.set_shader_parameter("mask_tex", load(mask_path) if ResourceLoader.exists(mask_path) else null)
		var motion: Dictionary = WATER_MOTION[place]
		for key in ["flow", "sheen", "surge", "period"]: m.set_shader_parameter(key, motion[key])
		m.set_shader_parameter("amp_px", float(motion.amp) * (0.5 if calm else 1.0))
	if _water == null: return
	var margin := SHAKE_MARGIN if feel != null else 0.0
	_water.position = _world_off - Vector2(margin, margin)
	_water.size = size + Vector2(margin, margin) * 2.0
	var mat: ShaderMaterial = _water.material
	mat.set_shader_parameter("time_s", animation_time)
	mat.set_shader_parameter("screen_px", size)


## 鱼那一层（2026-11-14 第三轮）：背景水 Water 之后先拷一份屏幕（FishCopy），再画鱼（Fish，着色器读拷下来的水面）；都压在这个画布自己画的东西下面。
func _fish_layer_tick() -> void:
	if _fish_layer == null:
		var copy := BackBufferCopy.new()
		copy.name = "FishCopy"
		copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		copy.show_behind_parent = true
		add_child(copy)
		_fish_layer = Control.new()
		_fish_layer.name = "Fish"
		_fish_layer.show_behind_parent = true
		_fish_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = FishShader
		_fish_layer.material = mat
		_fish_layer.draw.connect(_draw_fish_layer)
		add_child(_fish_layer)
	_fish_layer.size = size
	var m: ShaderMaterial = _fish_layer.material
	var c: Color = FISH_WATER.get(fishing_scene, FISH_WATER.pond)
	m.set_shader_parameter("water_tint", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("depth", clampf(float(state.get("depth", 0.8)), 0.0, 1.0))
	# 钓起跃出水面后、招牌动作跃出水时不再叠水色
	m.set_shader_parameter("wet", float(_catch_now().wet) if _catch_age >= 0.0 else 1.0 - clampf(float(_bp.lift) / 18.0, 0.0, 1.0))
	_body_uniforms(m)
	_fish_layer.modulate.a = 1.0 if _break_age < 0.0 else 1.0 - clampf((_break_age - 1.0) / 0.6, 0.0, 1.0)  # 断线后鱼游远淡掉
	_fish_layer.queue_redraw()


## farm 钓起时调：开始演钓起那一段（见 CATCH_RISE 那里），画不了（不是钓鱼、画面太小、已经在演）返回 false，farm 照旧马上关。
func start_catch_show() -> bool:
	if kind != "fish" or size.x < 400.0 or size.y < 300.0 or _catch_age >= 0.0: return false
	_catch_from = _fish_water_pos() - _world_off
	_bp.lift = 0.0
	_catch_age = 0.0
	_catch_apex = false
	_catch_drip_clock = 0.05
	_hold_age = -1.0
	# 大鱼（四星以上）、第一次钓到：镜头拉近、庆祝；破了这种鱼的尺寸纪录（鱼谱里原来有、这一条更大）：量尺、盖章（2026-11-15）
	var fish_ok := style != ""  # 杂物没有性格
	_celebrate = fish_ok and (catch_stars >= 4 or not known)
	_record = fish_ok and known and catch_best > 0 and catch_size > catch_best
	_zoom_at = _catch_from + Vector2(0.0, -CATCH_HIGH * size.y * _depth_scale(clampf(float(state.get("depth", 0.0)), 0.0, 1.0)) * 0.6)
	return true


## 钓起那一段演完了没有（挂到竿梢外侧下面；庆祝、破纪录再多留一会儿）。
func catch_show_done() -> bool:
	if _break_age >= 0.0: return _break_age >= BREAK_SHOW  # 断线那一段（2026-11-15）
	return _catch_age >= _show_length()


## 钓起那一段这一刻：鱼在哪（不算屏幕晃）、斜多少、放大几成、还叠几成水色（出水前 1、出了水 0）。
func _catch_now() -> Dictionary:
	var rise := clampf(_catch_age / CATCH_RISE, 0.0, 1.0)
	var lift := clampf((_catch_age - CATCH_RISE) / CATCH_LIFT, 0.0, 1.0)
	var k := _depth_scale(clampf(float(state.get("depth", 0.0)), 0.0, 1.0))
	var tip := _tip_now() - _world_off if is_inside_tree() else _catch_from + Vector2(0.0, -size.y * 0.4)
	var drift := (tip.x - _catch_from.x) * 0.15
	var high := CATCH_HIGH * size.y * k
	var apex := _catch_from + Vector2(drift, -high)
	var at := _catch_from + Vector2(drift * rise, -high * sin(rise * PI * 0.5))
	# 头先往上翘（升到一半最翘），到最高点放平一点；被提起时转成头朝上挂着，轻轻晃
	var lean := 0.75 * sin(rise * PI) + 0.25 * rise
	var length := NEAR_LEN * k
	if lift > 0.0:
		at = apex.lerp(_catch_hang(tip, length), smoothstep(0.0, 1.0, lift))
		lean = lerpf(0.25, PI * 0.5, smoothstep(0.0, 1.0, lift)) + sin(animation_time * 9.0) * 0.12 * lift
	var wiggle := sin(animation_time * 26.0) * 0.07 * (1.0 - lift)
	return {"at": at, "lean": lean + wiggle, "grow": 1.0 + 0.12 * sin(rise * PI * 0.5) * (1.0 - lift), "wet": 1.0 - clampf(rise / 0.35, 0.0, 1.0), "k": k}


## 被提起后鱼吊在哪（不算屏幕晃）：竿梢外侧、往下一截，鱼线从竿梢斜着垂到嘴（竿上扬后竿身接近竖直，吊在正下方会和竿身叠在一起）。
func _catch_hang(tip: Vector2, length: float) -> Vector2:
	return tip + Vector2(_rod_sign() * length * 0.25, length * 0.9)


## 钓起那一段每步：到最高点停一下、竿往上扬、盖完美章；身上往下滴水。
func _catch_tick(step: float) -> void:
	_catch_age += step
	if not _catch_apex and _catch_age >= CATCH_RISE:
		_catch_age = CATCH_RISE
		_catch_apex = true
		if feel != null: feel.catch_apex()
		_lift_age = 0.0  # 竿往上扬（停帧过后才走）
		# 完美：彩纸放在上面一截（鱼被提到竿梢那一带不盖住鱼）
		if bool(state.get("result", {}).get("perfect", false)): _spawn_fx("perfect", Vector2(size.x * 0.5, size.y * 0.16), 200.0, 0.8)
		# 庆祝：最高点一把金星、叮一声（大鱼、第一次钓到）
		if _celebrate:
			_burst_sparks(_catch_now().at + _world_off, 26)
			_play_pitch("rare_ding", 1.0)
	_catch_drip_clock -= step
	if _catch_drip_clock <= 0.0 and _catch_age < CATCH_RISE + CATCH_LIFT and FishFx.own("drop_16"):
		_catch_drip_clock = 0.07
		var c := _catch_now()
		var k: float = c.k
		var fall := 46.0 * k
		var n0 := _water_drops.size()
		FishFx.emit_drops(_water_drops, _drop_rng, c.at + Vector2(0.0, fall), {"n": 1, "sizes": [16, 24], "up": [0.0, 6.0 * k], "side": 24.0 * k,
			"depth": 0.5, "gravity": DROP_G * k, "spread": NEAR_LEN * k * 0.25, "scale": k})
		for i in range(n0, _water_drops.size()): _water_drops[i].h = fall


# ---------------------------------------------------------------- 钓鱼玩法深化第一版（2026-11-15）：叠层、招牌动作、水草、庆祝
## 三个叠层（第一次跑帧时建，挪到子节点最前面，压在 farm 加的角上按钮下面）：Tint 乘上天色（水、鱼、水草、线、竿、水花、雨都在它下面），
## Glow 加色发光（夕阳亮片、萤火虫、庆祝的光和金星），Hud 画张力条、宝箱、提示图标、纪录量尺（不被天色压暗）。
func _overlay_tick() -> void:
	if not _scenery_ready and size.x > 10.0:
		_scenery_ready = true
		_scenery.setup(weather, minute, season, fishing_scene, sheltered, size)
	_scenery.calm = _opt("reduce_motion")
	_scenery.soft_flash = _opt("reduce_flash")
	_light = _scenery.light()
	if _hud == null:
		_hud = _layer("Hud", null, _draw_hud)
		_glow_layer = _layer("Glow", CanvasItemMaterial.BLEND_MODE_ADD, _draw_glow)
		_tint_layer = _layer("Tint", null, _draw_tint)
		var gm := ShaderMaterial.new()
		gm.shader = GradeShader
		_tint_layer.material = gm
		_tint_copy = BackBufferCopy.new()
		_tint_copy.name = "TintCopy"
		_tint_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		add_child(_tint_copy)
		move_child(_tint_copy, 0)
	for n in [_tint_layer, _glow_layer, _hud]: n.size = size
	var gr: Dictionary = _scenery.grade()
	_tint_layer.visible = _light != Color.WHITE or float(gr.amount) > 0.0
	_tint_copy.visible = _tint_layer.visible
	var tm: ShaderMaterial = _tint_layer.material
	tm.set_shader_parameter("tone", Vector3(gr.tone.r, gr.tone.g, gr.tone.b))
	tm.set_shader_parameter("amount", float(gr.amount))
	tm.set_shader_parameter("mul", Vector3(_light.r, _light.g, _light.b))
	_tint_layer.queue_redraw()
	_glow_layer.queue_redraw()
	_hud.queue_redraw()
	# 庆祝时镜头拉近（整个画面绕鱼放大；“减少动态效果”时不拉）
	var want := 1.0
	if _catch_age >= 0.0 and (_celebrate or _record) and not _opt("reduce_motion"): want = lerpf(1.0, ZOOM_TO, smoothstep(0.0, CATCH_RISE, _catch_age))
	_zoom = move_toward(_zoom, want, _step * 2.0) if want < _zoom else want
	pivot_offset = _zoom_at
	scale = Vector2(_zoom, _zoom)


func _layer(n: String, blend: Variant, painter: Callable) -> Control:
	var c := Control.new()
	c.name = n
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if blend != null:
		var m := CanvasItemMaterial.new()
		m.blend_mode = blend
		c.material = m
	c.draw.connect(painter)
	add_child(c)
	move_child(c, 0)
	return c


func _draw_tint() -> void:
	_tint_layer.draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)  # 颜色交给调色着色器（读身后的画面）


func _draw_glow() -> void:
	if kind != "fish": return
	_scenery.draw_glow(_glow_layer, size)
	_draw_rays(_glow_layer)
	if FishFx.own("s_catch_star"): return  # 画好的金星普通混合画在 Hud 上（_draw_stars），加色会把金色冲白
	for s in _sparks:
		var a := clampf(1.0 - float(s.age) / float(s.life), 0.0, 1.0)
		FishFx.star(_glow_layer, s.p + _world_off, float(s.s), Color(1.0, 0.86, 0.45, a), float(s.rot))


## 庆祝、盖章的金星（2026-11-15 新图 s_catch_star，8 颗挑一颗）：按 s.s 缩放（原来程序星的半径，半径 7 时画原大的一半）、跟 s.rot 转，最后三成淡掉。
func _draw_stars(on: CanvasItem) -> void:
	if _sparks.is_empty() or not FishFx.own("s_catch_star"): return
	var n := maxi(1, FishFx.frames("s_catch_star"))
	var w := FishFx.native_width("s_catch_star", FX_PX)
	for s in _sparks:
		var u := float(s.age) / float(s.life)
		var a := clampf((1.0 - u) / 0.3, 0.0, 1.0)
		FishFx.draw(on, "s_catch_star", s.p + _world_off, w * float(s.s) / 7.0, (float(s.get("f", 0)) + 0.5) / float(n), false, a, 1.0, _light.lerp(Color.WHITE, 0.6), float(s.rot))


func _draw_hud() -> void:
	if kind != "fish" or size.x < 20.0: return
	_cv = _hud
	_scenery.draw_bugs(_hud)  # 萤火虫身子压在 Glow 层的柔光上面
	if _fish_showing() and str(state.get("state", "")) == "FIGHT":
		var fish := fishing_fish_position()
		_draw_cue(fish)
		_draw_now_hint(fish)
	if _break_age >= 0.0: _draw_break_hint()
	_draw_record()
	_draw_stars(_hud)
	_draw_danger()
	_draw_gauge()
	_draw_chest()
	_draw_mouse_hint(_tip_now())
	_cv = self


## 每步：招牌动作这一刻是哪个阶段、换阶段时冒对应的水花，身姿往目标走，水草跟着晃，缠住时线擦着水草甩水珠。
func _sig_tick(step: float) -> void:
	var sg: Dictionary = state.get("signature", {})
	if sg.is_empty(): return
	if not _weeds_ready and size.x > 400.0:
		_weeds_ready = true
		_weeds.setup(sg.get("weeds", [false, false]), size, hash(species + fishing_scene), fishing_scene)
	var fighting := str(state.get("state", "")) == "FIGHT"
	var now := ""
	if fighting:
		if bool(sg.get("opening", false)): now = "opening"
		elif bool(sg.get("omen", false)): now = "omen"
		else: now = str(sg.get("action", ""))
	var fish := _fish_water_pos()
	var k := _depth_scale(clampf(float(state.get("depth", 0.8)), 0.0, 1.0))
	var fl := NEAR_LEN * k
	var dir := int(state.get("swim_direction", 0))
	var kind_now := str(sg.get("kind", ""))
	if now != _sig_phase:
		var was := _sig_phase
		_sig_phase = now
		_sig_age = 0.0
		match now:
			"omen":
				if kind_now == "leap":  # 水面鼓起一个包：两圈小水面圈、几颗往上蹦的水珠
					_spawn_fx("s_ring", fish, _fxw("s_ring", k, fl * 1.6) * 0.5, 0.55)
					_spawn_fx("s_ring", fish, _fxw("s_ring", k, fl * 1.6) * 0.7, 0.55, false, 0.0, 0.2)
					_splash_drops(fish, k, 4, [16], [20.0, 45.0], 30.0)
				elif kind_now == "spin": _spawn_fx("s_turn", fish, _fxw("s_turn", k, fl * 1.6) * 0.8, 0.6)
				elif kind_now == "burrow": _spawn_fx("s_dive", fish, fl * 1.5, 0.6)
			"leap":
				_spawn_fx("s_breach", fish, _fxw("s_breach", k, fl * 1.8), 0.8)
				_splash_drops(fish, k, 9, [16, 24, 32], [70.0, 170.0], 160.0)
			"burrow":
				_spawn_fx("s_dash", fish - Vector2(dir * fl * 0.35, 0), _fxw("s_dash", k, fl * 2.0), 0.55, dir > 0 if FishFx.own("s_dash") else dir < 0)
			"opening":
				# 破绽：鱼身一闪、一圈金色水面圈；跃出的是落水那一下，再溅一朵
				if was == "leap":
					_spawn_fx("s_bite", fish, _fxw("s_bite", k, fl * 1.6), 0.7)
					_splash_drops(fish, k, 8, [16, 24, 32], [50.0, 130.0], 150.0)
				if FishFx.own("s_open_ring"):  # 2026-11-15 画好的金色水圈，本身是金色、不再染
					_spawn_fx("s_open_ring", fish, _fxw("s_open_ring", k, fl * 1.6) * 1.1, 0.6)
					_fx_live[-1].tint = Color.WHITE
				elif FishFx.has("s_ring"):
					_spawn_fx("s_ring", fish, _fxw("s_ring", k, fl * 1.6) * 1.1, 0.6)
					_fx_live[-1].tint = Color(1.0, 0.86, 0.42)
				_bp.flash = 1.0
	else:
		_sig_age += step
	# 长跑一路拖浪（有画好的 s_run_trail 时整段一直画一条，_draw_run_trail；没有才隔 0.22 秒撒一个 s_dash）、打转一圈圈甩水（_fx_clock 在 _process 里走）
	_run_trail = move_toward(_run_trail, 1.0 if now == "run" else 0.0, step * (6.0 if now == "run" else 2.5))
	if now == "run" and _fx_clock <= 0.0 and not FishFx.own("s_run_trail"):
		_fx_clock = 0.22
		_spawn_fx("s_dash", fish - Vector2(dir * fl * 0.35, 0), _fxw("s_dash", k, fl * 2.0), 0.55, dir > 0 if FishFx.own("s_dash") else dir < 0)
	elif now == "spin" and _fx_clock <= 0.0:
		_fx_clock = 0.3
		_spawn_fx("s_turn", fish, _fxw("s_turn", k, fl * 1.4) * 0.8, 0.5, int(_sig_age * 3.0) % 2 == 0)
		_splash_drops(fish, k, 3, [16], [20.0, 50.0], 80.0)
	# 缠住、解开（引擎的 signature.event）
	var ev: Dictionary = sg.get("event", {})
	if int(ev.get("id", 0)) != _sig_seen_event:
		_sig_seen_event = int(ev.get("id", 0))
		var snag_side := int(sg.get("snag", 0))
		match str(ev.get("kind", "")):
			"snag":
				var c := _snag_contact(snag_side, fishing_fish_position())
				_spawn_fx("s_spray", c, _fxw("s_spray", k, 100.0) * 0.6, 0.5)
				_splash_drops(c, k, 5, [16, 24], [30.0, 70.0], 90.0)
			"unsnag":
				_spawn_fx("s_ring", fish, _fxw("s_ring", k, fl * 1.6) * 0.8, 0.6)
				_splash_drops(fish, k, 6, [16, 24], [40.0, 100.0], 140.0)
	var snag := int(sg.get("snag", 0))
	if snag != 0 and fighting:
		_rub_clock -= step
		if _rub_clock <= 0.0:
			_rub_clock = 0.35
			_splash_drops(_snag_contact(snag, fishing_fish_position()), k, 2, [16], [15.0, 40.0], 60.0)
		# 磨线的碎屑：越磨越密
		var wear := clampf(float(sg.get("snag_wear", 0.0)), 0.0, 1.0)
		_fray_clock -= step
		if _fray_clock <= 0.0:
			_fray_clock = lerpf(FRAY_BIT_GAP[0], FRAY_BIT_GAP[1], wear)
			for i in (1 if wear < 0.5 else 2): _spawn_fray_bit(_snag_contact(snag, fishing_fish_position()) - _world_off, snag, wear)
	for b in _fray_bits:
		b.age = float(b.age) + step
		b.v = Vector2(b.v) * pow(0.25, step) + Vector2(0.0, 26.0) * step  # 水里很快慢下来，慢慢往下沉
		b.p = Vector2(b.p) + Vector2(b.v) * step
		b.rot = float(b.rot) + float(b.spin) * step
	_fray_bits = _fray_bits.filter(func(b): return float(b.age) < float(b.life))
	_weeds.step(step, (1 if dir > 0 else -1) if now in ["omen", "burrow"] and kind_now == "burrow" else 0, snag if fighting else 0, fishing_fish_position().y - _world_off.y, _opt("reduce_motion"),
		fishing_fish_position() - _world_off if fighting else Vector2.INF)  # 叶子给鱼让路
	_body_step(step, now, kind_now, k)


## 身姿往目标走：摆尾多大（倍数）、卷多少、翻没翻、白几成、一闪、转圈、拉长、跃多高。
func _body_step(step: float, now: String, kind_now: String, k: float) -> void:
	var t := clampf(float(state.get("tension", 0)), 0.0, 1.0)
	var dir := float(int(state.get("swim_direction", 0)))
	var wave := 1.0
	var curl := 0.1 * t * (dir if dir != 0.0 else 1.0)  # 被拽着时身子往一边弯
	var belly := 1.0
	var pale := 0.0
	var stretch := 1.0
	var lift := 0.0
	var mine := bool(state.get("signature", {}).get("active", false))
	match now:
		"omen":
			match kind_now:
				"leap": wave = 0.5; stretch = 1.04
				"run": wave = 0.25; stretch = 1.08
				"spin": curl = 0.32 * signf(curl + 0.001); wave = 0.4
				"burrow": wave = 1.6
		"leap":
			wave = 0.0; curl = 0.0; stretch = 1.04
			var left := float(state.get("signature", {}).get("left", 0.0))
			lift = sin(PI * clampf(_sig_age / maxf(0.05, _sig_age + left), 0.0, 1.0)) * LEAP_H * k
		"run": wave = 0.55; stretch = 1.1; curl = 0.0
		"spin": wave = 0.4; curl = 0.5 * sin(_sig_age * 13.0)
		"burrow": wave = 1.7
		"feint":
			if mine: wave = 0.05; belly = -1.0; pale = 0.55; curl = 0.0
		"opening": wave = 0.35; pale = 0.15
	if int(state.get("signature", {}).get("snag", 0)) != 0: wave = 1.9
	var r := minf(1.0, step * 8.0)
	_bp.wave = lerpf(float(_bp.wave), wave, r)
	_bp.curl = lerpf(float(_bp.curl), curl, minf(1.0, step * (14.0 if now == "spin" else 6.0)))
	_bp.belly = move_toward(float(_bp.belly), belly, step * (8.0 if belly > 0.0 else 5.0))  # 翻过去 0.4 秒，醒来翻回来 0.25 秒
	_bp.pale = move_toward(float(_bp.pale), pale, step * 3.0)
	_bp.stretch = lerpf(float(_bp.stretch), stretch, r)
	_bp.lift = lift if now == "leap" else move_toward(float(_bp.lift), 0.0, step * 600.0)
	if now == "spin": _bp.spin = float(_bp.spin) + step * 9.0
	else: _bp.spin = lerp_angle(float(_bp.spin), 0.0, minf(1.0, step * 10.0))
	# 破绽一闪：进破绽那一下最亮再落到轻轻一跳一跳（“减少闪烁”时不跳，只留淡淡一层）
	if now == "opening" and not bool(fishing_precision().get("window_used", false)):
		var pulse := 0.22 if _opt("reduce_flash") else 0.16 + 0.2 * (0.5 + 0.5 * cos(_sig_age * TAU * 3.0))
		_bp.flash = maxf(pulse, float(_bp.flash) - step * 5.0)
		if _opt("reduce_flash"): _bp.flash = minf(float(_bp.flash), 0.35)
	else:
		_bp.flash = move_toward(float(_bp.flash), 0.0, step * 5.0)


## 鱼那一层的着色器参数（鱼身弯、翻白、一闪）。钓起那一段不弯，照原样取。
## 2026-11-15 用户问没钓到过的鱼是不是该显示鱼影：是，鱼影照旧；但鱼影原来不弯不摆，第一次钓这种鱼时看不到招牌动作的身姿，改成鱼影也弯。
func _body_uniforms(m: ShaderMaterial) -> void:
	var bend := _catch_age < 0.0 and _fish_art != null and state.has("signature")
	m.set_shader_parameter("bend_on", bend)
	if not bend:
		m.set_shader_parameter("pad", 1.0)
		m.set_shader_parameter("belly", 1.0)
		m.set_shader_parameter("pale", 0.0)
		m.set_shader_parameter("flash", 0.0)
		return
	m.set_shader_parameter("pad", 2.2)
	m.set_shader_parameter("belly", float(_bp.belly))
	m.set_shader_parameter("pale", float(_bp.pale))
	m.set_shader_parameter("flash", float(_bp.flash))


## 鱼画成一整张（框比鱼图高 2.2 倍，上下留出弯的地方），怎么弯交给着色器：摆尾按现有的尾巴快慢和幅度（像素换成鱼图高的比例），
## 乘招牌动作的倍数；卷起、尾巴偏都按鱼图高的比例。
func _fish_bent(at: Vector2, length: float, height: float, p: Dictionary, tint: Color, on: CanvasItem) -> void:
	var pose: Dictionary = p.pose
	var m: ShaderMaterial = _fish_layer.material if is_instance_valid(_fish_layer) else null
	if m == null or not bool(m.get_shader_parameter("bend_on")):
		_fish_strip(at, length, height, p, tint, on)
		return
	var h := maxf(4.0, height)
	m.set_shader_parameter("wave_amp", float(pose.tail_amplitude) * 0.8 / h * float(_bp.wave))
	m.set_shader_parameter("wave_phase", animation_time * float(pose.tail_speed))
	m.set_shader_parameter("curl", float(_bp.curl))
	m.set_shader_parameter("bias", float(pose.tail_bias) / h)
	var pad := 2.2
	_xform(on, at, float(p.tilt), Vector2(float(p.sx), 1.0))
	on.draw_texture_rect(_fish_art, Rect2(-length * 0.5, -h * pad * 0.5, length, h * pad), false, tint)
	_xform(on, Vector2.ZERO)


## 缠线那一点：水草边上、鱼那一高（屏幕坐标，含屏幕晃）。
func _snag_contact(side: int, fish: Vector2) -> Vector2:
	var edge := float(state.get("signature", {}).get("weed_edge", 0.78))
	return Vector2(Weeds.edge_x(side, edge - 0.04, size) + _world_off.x, fish.y - 8.0)


## 磨线、毛刺的图：bits_<套>.png 和 bits.json、line_burr.png 和 line_burr.json。
static func _fray_pic(name: String) -> Dictionary:
	if not _fray_art.has(name):
		var out := {}
		var path := (BURR_ART + ".png") if name == "burr" else (WEED_DIR + "bits_%s.png" % name)
		if ResourceLoader.exists(path):
			out.tex = load(path)
			var jpath := (BURR_ART + ".json") if name == "burr" else (WEED_DIR + "bits.json")
			var m = JSON.parse_string(FileAccess.get_file_as_string(jpath)) if FileAccess.file_exists(jpath) else null
			if m is Dictionary and name != "burr": m = m.get(name, {})
			var n := int((m if m is Dictionary else {}).get("cells", (m if m is Dictionary else {}).get("frames", 1)))
			out.n = maxi(1, n)
			out.cell = Vector2(out.tex.get_width() / float(out.n), out.tex.get_height())
		_fray_art[name] = out
	return _fray_art[name]


## 磨线冒一片碎叶（这一处水草那一套 bits 里随便一片），往水草外面、上下散开，慢慢沉、转着淡掉。没有图就不冒，只甩水珠。
func _spawn_fray_bit(at: Vector2, side: int, wear: float) -> void:
	if _fray_bits.size() >= 24 or _weeds.set_name == "": return
	var pic := _fray_pic(str(BITS_SETS.get(fishing_scene, "lake")))
	if pic.is_empty(): return
	var src := Rect2(Vector2((randi() % int(pic.n)) * pic.cell.x, 0.0), pic.cell)
	_fray_bits.append({"p": at + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0)), "v": Vector2(-side * randf_range(30.0, 90.0) * (0.6 + wear), randf_range(-70.0, 40.0)),
		"rot": randf() * TAU, "spin": randf_range(-5.0, 5.0), "age": 0.0, "life": randf_range(0.7, 1.3), "tex": pic.tex, "src": src, "w": randf_range(9.0, 14.0) * (0.8 + 0.4 * wear)})


## 缠住时线被磨的那一点：毛刺（line_burr 按磨了几成取帧：起毛 → 炸开 → 更多 → 快断，顺着往鱼那段线摆，一抖一抖）和碎叶。
func _draw_fray(contact: Vector2, side: int, wear: float, tint: Color, toward: Vector2 = Vector2.INF) -> void:
	var burr := _fray_pic("burr")
	if not burr.is_empty():
		var f := mini(int(burr.n) - 1, int(wear * burr.n))
		var ang := (toward - contact).angle() if toward != Vector2.INF else 0.0
		var jit := Vector2(sin(animation_time * 31.0), cos(animation_time * 27.0)) * (0.5 + wear)
		_set_draw_transform(contact + jit, ang, Vector2.ONE)
		draw_texture_rect_region(burr.tex, Rect2(-BURR_SIZE * 0.5, -BURR_SIZE * 0.5, BURR_SIZE, BURR_SIZE), Rect2(Vector2(f * burr.cell.x, 0.0), burr.cell), Color(1.0, lerpf(1.0, 0.75, wear), lerpf(1.0, 0.65, wear)))
		_set_draw_transform(Vector2.ZERO)
	for b in _fray_bits:
		var u := float(b.age) / float(b.life)
		var a := 1.0 - maxf(0.0, u - 0.6) / 0.4
		var src: Rect2 = b.src
		var w := float(b.w)
		var h := w * src.size.y / maxf(1.0, src.size.x)
		_set_draw_transform(Vector2(b.p) + _world_off, float(b.rot), Vector2.ONE)
		draw_texture_rect_region(b.tex, Rect2(-w * 0.5, -h * 0.5, w, h), src, Color(_light.r * tint.r, _light.g * tint.g, _light.b * tint.b, a * 0.95))
	_set_draw_transform(Vector2.ZERO)


## farm 断线时调（2026-11-15）：开始演断线那一段——线“啪”地从断开那一点弹回竿梢、鱼拖着断线头往外游走淡掉、断线提示图标弹出来。
## 画不了（不是钓鱼、画面太小、已经在演）返回 false，farm 照旧马上关。
func start_break_show() -> bool:
	if kind != "fish" or size.x < 400.0 or size.y < 300.0 or _break_age >= 0.0 or _catch_age >= 0.0: return false
	var fish := fishing_fish_position()
	var snag := int(state.get("signature", {}).get("snag", 0))
	_break_at = (_snag_contact(snag, fish) if snag != 0 else _mouth(fish).lerp(_tip_now(), 0.45)) - _world_off
	var d := int(state.get("swim_direction", 0))
	_break_dir = snag if snag != 0 else (d if d != 0 else (1 if float(state.get("x", 0.0)) >= 0.0 else -1))
	_break_age = 0.0
	return true


func break_show_length() -> float:
	return BREAK_SHOW


## 断线那一段每步：鱼（farm 不再推引擎，画面自己挪快照里的 x、远近）往外、往远处游走。
func _break_tick(step: float) -> void:
	_break_age += step
	var u := clampf(_break_age / BREAK_SHOW, 0.0, 1.0)
	# 往远处（画面上方）游为主、往它那一边慢慢偏，鱼在边上时也看得到它拖着线走
	state.x = float(state.get("x", 0.0)) + float(_break_dir) * lerpf(0.12, 0.3, u) * step
	state.depth = minf(1.0, float(state.get("depth", 0.8)) + 0.35 * step)
	state.swim_direction = _break_dir
	state.tension = maxf(0.0, float(state.get("tension", 0.0)) - step * 2.0)  # 线断了，张力条落下去


## 断线那一段的线：竿梢那头弹回去（一甩一甩，最后耷拉在竿梢），鱼嘴那头拖着一截断线跟鱼走。
func _draw_break(tip: Vector2, tint: Color) -> void:
	var u := clampf(_break_age / BREAK_RECOIL, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - u, 3.0)
	var from_b := _break_at + _world_off
	var rest := tip + Vector2(-float(_break_dir) * 18.0, 70.0 + sin(_break_age * 5.0) * 6.0)  # 最后耷拉在竿梢下面
	var end := from_b.lerp(rest, e)
	var pts := PackedVector2Array()
	for i in 13:
		var s := i / 12.0
		var p := tip.lerp(end, s)
		var whip := sin(s * PI * 2.0 + _break_age * 26.0) * (1.0 - e) * 22.0 * s
		p += Vector2(-(end - tip).normalized().y, (end - tip).normalized().x) * whip + Vector2(0.0, sin(s * PI) * 18.0 * e)
		pts.append(p)
	FishFx.draw_line(self, pts, "slack", 2.6)
	if not _fish_showing(): return
	# 鱼嘴拖着的断线头：往游的反方向拖开、一摆一摆
	var mouth := _mouth(fishing_fish_position())
	var k := _depth_scale(clampf(float(state.get("depth", 0.8)), 0.0, 1.0))
	var tail := PackedVector2Array()
	for i in 9:
		var s := i / 8.0
		tail.append(mouth + Vector2(-float(_break_dir) * s * 70.0 * k, s * 10.0 * k + sin(s * 5.0 - _break_age * 12.0) * 6.0 * k * s))
	FishFx.draw_line(self, tail, "slack", 2.2, 0.9)


## 断线提示（不写字）：断开那一点上方弹出“断线”图标（hint_line_broken，2026-11-15 美术画好），一跳一跳，最后淡掉。
func _draw_break_hint() -> void:
	if _break_age < BREAK_HINT_AT: return
	var age := _break_age - BREAK_HINT_AT
	var pop := minf(1.0, age / 0.14)
	var sc := lerpf(0.3, 1.15, pop) if age < 0.14 else lerpf(1.15, 1.0, minf(1.0, (age - 0.14) / 0.12))
	var fade := 1.0 - clampf((_break_age - (BREAK_SHOW - 0.3)) / 0.3, 0.0, 1.0)
	var at := _break_at + Vector2(0.0, -64.0 - (0.0 if _opt("reduce_flash") else absf(sin(age * 5.0)) * 5.0))
	at.x = clampf(at.x, 60.0, size.x - 120.0)
	at.y = maxf(at.y, 60.0)
	var tex := _ui_pic("hint_line_broken")  # 2026-11-15 断线图到了，删掉兜底的“感叹号＋两截线”
	if tex == null: return
	var w := 72.0 * sc
	var h := w * tex.get_height() / tex.get_width()
	_cv.draw_texture_rect(tex, Rect2(at - Vector2(w, h) * 0.5, Vector2(w, h)), false, Color(1, 1, 1, fade))


## 破绽“现在！”：鱼头上弹出两个键都亮的鼠标（两键一起按），一跳一跳；用过或过了就收起。不写字。
func _draw_now_hint(fish: Vector2) -> void:
	if _sig_phase != "opening" or bool(fishing_precision().get("window_used", false)): return
	var pop := minf(1.0, _sig_age / 0.1)
	var beat := 1.0 if _opt("reduce_flash") else 1.0 + 0.08 * sin(_sig_age * TAU * 3.0)
	var s := lerpf(0.4, 1.0, pop) * beat
	var p := _fish_pose()
	var c := fish + Vector2(0, -float(p.height) * 0.5 - 30.0)
	# 2026-11-15 新图 hint_mouse_both（两键都亮、带放射短线，112 见方按一半 56 画）；没有图才拿左键图拼镜像
	var both := _ui_pic("hint_mouse_both")
	if both != null:
		var bsz := Vector2(both.get_size()) / FX_PX * s
		_cv.draw_texture_rect(both, Rect2(c - bsz * 0.5, bsz), false)
		return
	var tex := _ui_pic("hint_mouse_left")
	if tex == null: return
	var sz := Vector2(40.0, 40.0 * tex.get_height() / tex.get_width()) * s
	_cv.draw_circle(c, sz.y * 0.62, Color(1.0, 0.9, 0.55, 0.35 * pop))
	_cv.draw_texture_rect(tex, Rect2(c - sz * 0.5, sz), false)
	# 右半边贴原图左半边的镜像（右键也亮）：目标框宽度取负数就是左右翻
	var fw := float(tex.get_width())
	_cv.draw_texture_rect_region(tex, Rect2(c.x + sz.x * 0.5, c.y - sz.y * 0.5, -sz.x * 0.5, sz.y), Rect2(0, 0, fw * 0.5, tex.get_height()))


## 庆祝的光：鱼挂好后身后一圈慢慢转的光芒（加色，淡）。
func _draw_rays(on: CanvasItem) -> void:
	if not _celebrate or _catch_age < CATCH_RISE: return
	var u := clampf((_catch_age - CATCH_RISE) / 0.25, 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, _catch_age / maxf(0.1, _show_length())))
	if u <= 0.01: return
	var c := _catch_now()
	var at: Vector2 = c.at + _world_off
	var turn := 0.0 if _opt("reduce_motion") else _catch_age * 0.35
	var length := 230.0 * float(c.k) + 60.0
	# 2026-11-15 画好的光芒 s_catch_rays（中间自带柔光）：加色、绕中心慢慢转，半径照原来程序光芒的长度
	if FishFx.own("s_catch_rays"):
		FishFx.draw(on, "s_catch_rays", at, length * 2.0, 0.0, false, 0.34 * u, 1.0, Color.WHITE, turn)
		return
	for i in 12:
		var a := turn + TAU * i / 12.0
		var w := 0.11
		var pts := PackedVector2Array([at, at + Vector2(cos(a - w), sin(a - w)) * length, at + Vector2(cos(a + w), sin(a + w)) * length])
		on.draw_polygon(pts, PackedColorArray([Color(1.0, 0.92, 0.62, 0.24 * u), Color(1.0, 0.85, 0.5, 0.0), Color(1.0, 0.85, 0.5, 0.0)]))
	on.draw_texture_rect(Scenery.glow_tex(), Rect2(at - Vector2(90, 90), Vector2(180, 180)), false, Color(1.0, 0.9, 0.6, 0.5 * u))


## 金色小星往外蹦、往下落、淡掉。
func _burst_sparks(at: Vector2, n: int) -> void:
	for i in n:
		var a := _drop_rng.randf_range(-PI, 0.0)
		var sp := _drop_rng.randf_range(120.0, 330.0)
		_sparks.append({"p": at - _world_off, "v": Vector2(cos(a), sin(a)) * sp, "age": 0.0, "life": _drop_rng.randf_range(0.7, 1.3), "s": _drop_rng.randf_range(4.0, 8.0), "rot": _drop_rng.randf() * TAU,
			"f": _drop_rng.randi_range(0, 7)})  # 画好的金星挑哪一颗（0～3 四角星、4～7 五角星，大到小）


func _sparks_tick(step: float) -> void:
	for s in _sparks:
		s.age += step
		s.v += Vector2(0.0, 420.0) * step
		s.v *= 1.0 - minf(0.9, step * 1.5)
		s.p += s.v * step
		s.rot += step * 3.0
	_sparks = _sparks.filter(func(s): return s.age < s.life)
	if _catch_age >= CATCH_RISE + CATCH_LIFT:
		var was := _hold_age
		_hold_age = (_hold_age if _hold_age >= 0.0 else 0.0) + step
		if _record and was < 0.45 and _hold_age >= 0.45:
			# 纪录章盖下去：叮一声、盖章声、一把金星
			var c := _catch_now()
			_burst_sparks(_record_seal_at(c), 18)
			_play("rubber_stamp", 0.0)
			_play_pitch("rare_ding", 1.19)


func _play(id: String, db: float) -> void:
	var a = get_node_or_null("/root/Audio") if sound_enabled and is_inside_tree() else null
	if a != null: a.sfx(id, db)


func _play_pitch(id: String, pitch: float) -> void:
	var a = get_node_or_null("/root/Audio") if sound_enabled and is_inside_tree() else null
	if a != null: a.sfx_pitch(id, pitch)


## 钓起那一段一共演多久：挂好以后庆祝、破纪录各再留一会儿。
func _show_length() -> float:
	var base := CATCH_RISE + CATCH_LIFT
	if _record: return base + RECORD_HOLD
	if _celebrate: return base + CELEBRATE_HOLD
	return base


## farm 用：这一竿钓起那一段比平常多演几秒（庆祝、破纪录），等全屏关掉的上限跟着加。
func catch_show_extra() -> float:
	return _show_length() - (CATCH_RISE + CATCH_LIFT)


## 纪录量尺竖着贴在挂着的鱼旁边（鱼头朝上挂着），放在竿的外侧；出了画面（镜头拉近后看得到的那块）就换另一边。章盖在量尺上头。
func _record_ruler(c: Dictionary) -> Rect2:
	var length := NEAR_LEN * float(c.k) * float(c.get("grow", 1.0)) * 1.05
	var at: Vector2 = c.at + _world_off
	var gap := length * 0.28 + 22.0
	var seen := Rect2(_zoom_at - _zoom_at / _zoom, size / _zoom).grow(-24.0)
	var x := at.x + _rod_sign() * gap
	if x < seen.position.x or x > seen.end.x: x = at.x - _rod_sign() * gap
	var top := clampf(at.y - length * 0.5, seen.position.y + 30.0, seen.end.y - length)
	var ruler := _ui_pic("record_ruler")
	var w := length * float(ruler.get_width()) / float(ruler.get_height()) if ruler != null else 18.0  # 画好的量尺等比缩到鱼长，不拉伸
	return Rect2(x - w * 0.5, top, w, length)


func _record_seal_at(c: Dictionary) -> Vector2:
	var r := _record_ruler(c)
	return Vector2(r.get_center().x, r.position.y)


## 破了这种鱼的尺寸纪录：鱼挂好后下面滑出一把量尺（米黄底、棕描边、刻度），量尺右头盖一枚金色圆章（里面一颗星）。不写字。
func _draw_record() -> void:
	if not _record or _hold_age < 0.0: return
	var c := _catch_now()
	var fade := 1.0 - smoothstep(RECORD_HOLD - 0.3, RECORD_HOLD, _hold_age)
	var r := _record_ruler(c)
	# 量尺从下往上伸出来（竖着，刻度在靠鱼那一边）
	var grow := smoothstep(0.0, 0.3, _hold_age)
	var shown := Rect2(Vector2(r.position.x, r.end.y - r.size.y * grow), Vector2(r.size.x, r.size.y * grow))
	# 2026-11-15 新图：量尺 record_ruler（从下往上露出来：只取图的下面那一截，不拉伸）、金章 stamp_record（96 见方按一半画）
	var ruler := _ui_pic("record_ruler")
	var stamp := _ui_pic("stamp_record")
	if ruler != null and stamp != null:
		if grow > 0.0:
			var rs := Vector2(ruler.get_size())
			_cv.draw_texture_rect_region(ruler, shown, Rect2(0.0, rs.y * (1.0 - grow), rs.x, rs.y * grow), Color(1, 1, 1, fade))
		if _hold_age >= 0.45:
			var su := clampf((_hold_age - 0.45) / 0.15, 0.0, 1.0)
			var ssz := Vector2(stamp.get_size()) / FX_PX * lerpf(1.9, 1.0, su)
			_cv.draw_texture_rect(stamp, Rect2(_record_seal_at(c) - ssz * 0.5, ssz), false, Color(1, 1, 1, fade * minf(1.0, su * 4.0)))
		return
	var line := Color(0.42, 0.27, 0.15, fade)
	_cv.draw_rect(shown, Color(0.98, 0.93, 0.76, 0.95 * fade))
	var toward_fish := 1.0 if _catch_now().at.x + _world_off.x > r.get_center().x else -1.0
	var edge_x := r.end.x if toward_fish > 0.0 else r.position.x
	for i in 21:
		var y := r.end.y - r.size.y * i / 20.0
		if y < shown.position.y: break
		var h := 9.0 if i % 5 == 0 else 5.0
		_cv.draw_line(Vector2(edge_x, y), Vector2(edge_x - toward_fish * h, y), line, 1.5)
	_cv.draw_rect(shown, line, false, 2.0)
	# 量尺上一道光扫过去（从下往上）
	if grow >= 1.0 and _hold_age < 0.9:
		var sy := r.end.y - r.size.y * clampf((_hold_age - 0.3) / 0.5, 0.0, 1.0)
		_cv.draw_rect(Rect2(r.position.x + 1.0, sy - 6.0, r.size.x - 2.0, 12.0), Color(1.0, 1.0, 0.9, 0.55 * fade))
	if _hold_age >= 0.45:
		var u := clampf((_hold_age - 0.45) / 0.15, 0.0, 1.0)
		var s := lerpf(1.9, 1.0, u)
		var at := _record_seal_at(c)
		var rad := 21.0 * s
		_cv.draw_circle(at, rad + 3.0, Color(0.42, 0.27, 0.15, fade))
		_cv.draw_circle(at, rad, Color(0.96, 0.74, 0.25, fade))
		_cv.draw_circle(at, rad * 0.78, Color(1.0, 0.86, 0.42, fade))
		FishFx.star(_cv, at, rad * 0.55, Color(1.0, 0.98, 0.9, fade), 0.0)


## 这一刻画不画鱼：拉扯中、钓上来那一下画；跑了、断线不画。
func _fish_showing() -> bool:
	var now := str(state.get("state", "WAIT"))
	if _break_age >= 0.0: return _break_age < BREAK_SHOW  # 断线那一段：鱼拖着断线游走
	return now in ["FIGHT", "TERMINAL"] and not (now == "TERMINAL" and str(state.get("result", {}).get("reason", "")) in ["escaped", "line_broken"])


func _draw_fish_layer() -> void:
	if size.x < 20 or size.y < 100 or kind != "fish" or not _fish_showing(): return
	_draw_fish(fishing_fish_position(), _fish_layer)


## 水面层的图（第一次用时读）。
## 漂浮物、涟漪的图和格子（floaters.json、ripple_ring.json）。
static func _amb_pic(name: String) -> Texture2D:
	if not _amb_tex.has(name):
		var path := (RIPPLE_ART + ".png") if name == "ripple" else (FLOAT_DIR + "float_%s.png" % name)
		_amb_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _amb_tex[name]


static func _amb_meta(name: String) -> Dictionary:
	if _float_meta.is_empty():
		var f = JSON.parse_string(FileAccess.get_file_as_string(FLOAT_DIR + "floaters.json")) if FileAccess.file_exists(FLOAT_DIR + "floaters.json") else null
		_float_meta = f if f is Dictionary else {}
		var r = JSON.parse_string(FileAccess.get_file_as_string(RIPPLE_ART + ".json")) if FileAccess.file_exists(RIPPLE_ART + ".json") else null
		_float_meta["ripple"] = r if r is Dictionary else {}
	return _float_meta.get(name, {})


## 这一处这一季漂哪一套（floaters.json 的键），不漂为 ""。
func _float_set() -> String:
	if fishing_scene in NO_LEAF_SCENES: return ""
	if fishing_scene == "sea": return "sea"
	if fishing_scene == "onsen": return "summer"
	return season


## 边上随便挑一处冒涟漪：上面一条（远处的水）或左边一条；张力条、宝箱、竿那一带不放。
func _edge_spot() -> Vector2:
	if size.x < 400.0 or size.y < 300.0: return Vector2.INF
	if _amb_rng.randf() < 0.6: return Vector2(_amb_rng.randf_range(60.0, size.x - 260.0), _amb_rng.randf_range(26.0, 70.0))
	return Vector2(_amb_rng.randf_range(26.0, 96.0), _amb_rng.randf_range(110.0, size.y - 220.0))


## 边上挑一处水面：遮罩里是水（白）的地方，试几次都落在石头、水草上就这次不冒。
func _amb_water_spot() -> Vector2:
	var mask := _amb_mask()
	for i in 8:
		var at := _edge_spot()
		if at == Vector2.INF or mask == null: return at
		var m := SHAKE_MARGIN if feel != null else 0.0
		var u := (at + Vector2(m, m)) / (size + Vector2(m, m) * 2.0)
		var px := Vector2i(clampi(int(u.x * mask.get_width()), 0, mask.get_width() - 1), clampi(int(u.y * mask.get_height()), 0, mask.get_height() - 1))
		if mask.get_pixelv(px).r > 0.5: return at
	return Vector2.INF


func _amb_mask() -> Image:
	var place := fishing_scene if WATER_MOTION.has(fishing_scene) else "pond"
	if not _amb_masks.has(place):
		var path := MASK_DIR + "water_%s_mask.png" % place
		var img: Image = null
		if ResourceLoader.exists(path):
			var tex: Texture2D = load(path)
			img = tex.get_image() if tex != null else null
			if img != null and img.is_compressed(): img.decompress()
		_amb_masks[place] = img
	return _amb_masks[place]


func _ambient_tick(step: float) -> void:
	_amb_bubble_tick(step)
	_amb_steam_tick(step)
	_amb_drip_tick(step)
	for r in _amb_rings: r.age += step
	_amb_rings = _amb_rings.filter(func(r): return r.age < r.dur)
	_amb_ring_clock -= step
	if _amb_ring_clock <= 0.0:
		_amb_ring_clock = _amb_rng.randf_range(AMB_RING_GAP[0], AMB_RING_GAP[1])
		var at := _amb_water_spot()
		if _amb_rings.size() < AMB_RING_CAP and at != Vector2.INF:
			_amb_rings.append({"at": at, "age": 0.0, "dur": _amb_rng.randf_range(1.3, 1.8), "w": _amb_rng.randf_range(80.0, 140.0)})
	# 叶子顺着水流漂（波纹往哪漂、多快，叶子跟着走；静水也慢慢挪），慢慢转，上下浮
	var flow: Vector2 = WATER_MOTION.get(fishing_scene, WATER_MOTION.pond).flow
	for l in _amb_leaves:
		l.age += step
		l.p += l.v * step
		l.rot += l.spin * step
	_amb_leaves = _amb_leaves.filter(func(l): return l.age < l.life)
	_amb_leaf_clock -= step
	# 2026-11-15 用户：山洞里也飘樱花不对。地下河头顶是岩顶、海面离岸远，都不漂叶子；池塘、湖、河、溪、温泉旁边有树，照季节漂。
	var kind := _float_set()
	if _amb_leaf_clock <= 0.0:
		_amb_leaf_clock = _amb_rng.randf_range(AMB_LEAF_GAP[0], AMB_LEAF_GAP[1])
		var sparse: float = FLOAT_SPARSE.get(fishing_scene, 1.0)
		if kind != "" and _amb_leaves.size() < AMB_LEAF_CAP and _amb_pic(kind) != null and size.x > 400.0 and _amb_rng.randf() < sparse:
			var drift := flow * size.y * 0.8
			if drift.length() < 9.0: drift = Vector2(9.0 if _amb_rng.randf() < 0.5 else -9.0, 0.0)
			drift.y = clampf(drift.y, -1.5, 1.5)  # 只在上面一条里漂，不往中间走
			_amb_leaves.append({"p": Vector2(_amb_rng.randf_range(80.0, size.x - 320.0), _amb_rng.randf_range(24.0, 60.0)), "v": drift * _amb_rng.randf_range(0.8, 1.2),
				"rot": _amb_rng.randf() * TAU, "spin": _amb_rng.randf_range(-0.5, 0.5), "set": kind, "col": _amb_rng.randi() % maxi(1, int(_amb_meta(kind).get("cells", 4))),
				"age": 0.0, "life": _amb_rng.randf_range(8.0, 13.0), "h": _amb_rng.randf_range(18.0, 25.0)})


## 池塘、湖：隔一会儿在边上冒一串气泡（3～5 颗，一颗接一颗），每颗冒出来、轻轻晃、破掉时留一小圈水面圈。
func _amb_bubble_tick(step: float) -> void:
	for b in _amb_bubbles:
		b.age += step
		if b.age >= b.life and _fx_live.size() < 16 and FishFx.own("s_ring"):
			_spawn_fx("s_ring", b.at + _world_off, FishFx.native_width("s_ring", FX_PX) * 0.09, 0.5)
	_amb_bubbles = _amb_bubbles.filter(func(b): return b.age < b.life)
	for q in _amb_bubble_queue: q.wait -= step
	while not _amb_bubble_queue.is_empty() and float(_amb_bubble_queue[0].wait) <= 0.0:
		var q: Dictionary = _amb_bubble_queue.pop_front()
		if _amb_bubbles.size() < AMB_BUBBLE_CAP:
			_amb_bubbles.append({"at": q.at, "base": q.base, "age": 0.0, "life": _amb_rng.randf_range(0.45, 0.8), "size": q.size, "seed": _amb_rng.randf() * TAU})
	if not fishing_scene in AMB_BUBBLE_WATERS or not FishFx.own("drop_16"): return
	_amb_bubble_clock -= step
	if _amb_bubble_clock > 0.0: return
	_amb_bubble_clock = _amb_rng.randf_range(AMB_BUBBLE_GAP[0], AMB_BUBBLE_GAP[1])
	if not _amb_bubble_queue.is_empty(): return
	var at := _amb_water_spot()
	if at == Vector2.INF: return
	var wait := 0.0
	for i in _amb_rng.randi_range(3, 5):
		_amb_bubble_queue.append({"at": at + Vector2(_amb_rng.randf_range(-12.0, 12.0), _amb_rng.randf_range(-5.0, 5.0)), "base": at, "wait": wait, "size": 24 if _amb_rng.randf() < 0.3 else 16})
		wait += _amb_rng.randf_range(0.12, 0.32)


## 温泉：边上隔一会儿冒一团热气，慢慢往上飘、胀大、散掉（顺着水流方向偏一点）。
func _amb_steam_tick(step: float) -> void:
	for p in _amb_steam:
		p.age += step
		p.p += p.v * step
	_amb_steam = _amb_steam.filter(func(p): return p.age < p.life)
	if fishing_scene != "onsen": return
	_amb_steam_clock -= step
	if _amb_steam_clock > 0.0: return
	_amb_steam_clock = _amb_rng.randf_range(AMB_STEAM_GAP[0], AMB_STEAM_GAP[1])
	if _amb_steam.size() >= AMB_STEAM_CAP or _amb_smoke(0) == null: return
	var at := _amb_water_spot()
	if at == Vector2.INF: return
	var flow: Vector2 = WATER_MOTION.onsen.flow
	_amb_steam.append({"p": at, "v": Vector2(_amb_rng.randf_range(-5.0, 5.0) + flow.x * 400.0, _amb_rng.randf_range(-17.0, -9.0)), "age": 0.0,
		"life": _amb_rng.randf_range(2.6, 3.8), "k": _amb_rng.randi() % 3, "w": _amb_rng.randf_range(70.0, 120.0), "rot": _amb_rng.randf_range(-0.25, 0.25), "spin": _amb_rng.randf_range(-0.12, 0.12)})


static func _amb_smoke(k: int) -> Texture2D:
	var name := "smoke_%d" % k
	if not _amb_tex.has(name):
		var path := SMOKE_DIR + name + ".png"
		_amb_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _amb_tex[name]


## 地下河：隔一会儿从上面滴下一滴水，落进水里冒一圈细涟漪、溅两三颗小水珠。
func _amb_drip_tick(step: float) -> void:
	for d in FishFx.step_drops(_amb_falls, step):
		if bool(d.get("drip", false)):
			_amb_rings.append({"at": d.p, "age": 0.0, "dur": _amb_rng.randf_range(1.0, 1.3), "w": _amb_rng.randf_range(46.0, 70.0)})
			FishFx.emit_drops(_amb_falls, _amb_rng, d.p, {"n": 3, "sizes": [16], "up": [10.0, 24.0], "side": 34.0, "depth": 0.5, "gravity": DROP_G * 0.7, "spread": 3.0, "scale": 0.8})
	if fishing_scene != "cave" or not FishFx.own("drop_16"): return
	_amb_drip_clock -= step
	if _amb_drip_clock > 0.0: return
	_amb_drip_clock = _amb_rng.randf_range(AMB_DRIP_GAP[0], AMB_DRIP_GAP[1])
	var falling := 0
	for d in _amb_falls:
		if bool(d.get("drip", false)): falling += 1
	if falling >= AMB_DRIP_CAP: return
	var at := _amb_water_spot()
	if at == Vector2.INF: return
	var n0 := _amb_falls.size()
	FishFx.emit_drops(_amb_falls, _amb_rng, at, {"n": 1, "sizes": [16], "up": [0.0, 0.0], "side": 0.0, "gravity": DROP_G * 0.8, "spread": 0.0, "scale": 1.6})
	for i in range(n0, _amb_falls.size()):
		var d: Dictionary = _amb_falls[i]
		d.h = _amb_rng.randf_range(150.0, 230.0)  # 从画面上面掉下来
		d.vh = 0.0
		d.v = Vector2.ZERO
		d.shape = 1  # 拖尾巴的那颗，尾巴朝上
		d.rot = -0.75
		d.spin = 0.0
		d.drip = true


## 涟漪和漂叶压在水上、鱼和线下面。涟漪一圈圈张开（帧换细节，大小连续变，不一顿一顿），后段淡掉。
## 气泡、地下河的水滴、温泉热气也在这里画（热气最后画，盖在涟漪、叶子上面）。
func _draw_ambient() -> void:
	var tint := FishFx.tint(fishing_scene)
	var bead: Dictionary = FishFx._load("drop_24") if not _amb_bubbles.is_empty() else {}
	for b in _amb_bubbles:
		var dd: Dictionary = bead if int(b.size) == 24 else FishFx._load("drop_16")
		if dd.is_empty(): break
		var m: Dictionary = dd.meta
		var fw := float(m.size[0])
		var fh := float(m.size[1])
		var u: float = b.age / b.life
		var s := 0.9 * (0.5 + 0.5 * clampf(b.age / 0.15, 0.0, 1.0)) * (1.0 + 0.15 * u)  # 冒出来时从小到大，快破时再胀一点（屏幕上约 14、22 像素）
		var a := 0.75 * clampf(b.age / 0.08, 0.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, u))
		draw_set_transform(b.at + _world_off + Vector2(sin(b.age * 9.0 + b.seed) * 1.2, 0.0), 0.0, Vector2(s, s))
		draw_texture_rect_region(dd.tex, Rect2(-Vector2(fw, fh) * 0.5, Vector2(fw, fh)), Rect2(0, 0, fw, fh), Color(tint.r, tint.g, tint.b, a))
	draw_set_transform(Vector2.ZERO)
	if not _amb_falls.is_empty(): FishFx.draw_drops(self, _amb_falls, FX_PX, Color(0.82, 0.96, 1.0), _world_off)  # 地下河的水暗，水滴按水色染就看不见，用浅青白
	var ring := _amb_pic("ripple")
	if ring != null:
		for r in _amb_rings:
			var k: float = r.age / r.dur
			var rm := _amb_meta("ripple")
			var n := int(rm.get("frames", 6))
			var cell := Vector2(ring.get_width() / float(n), ring.get_height())
			var src := Rect2(Vector2(mini(n - 1, int(k * n)) * cell.x, 0.0), cell)
			var width: float = r.w * (0.4 + 0.6 * pow(k, 0.7))  # 每帧画布同大，圈自己从小变大；整体再长一点
			var sz := Vector2(width, width * cell.y / cell.x)
			var a := 0.75 * (1.0 - maxf(0.0, k - 0.6) / 0.4)
			draw_texture_rect_region(ring, Rect2(r.at + _world_off - sz * 0.5, sz), src, Color(1, 1, 1, a))
	for l in _amb_leaves:
		var leaf := _amb_pic(str(l.set))
		var fm := _amb_meta(str(l.set))
		if leaf != null and not fm.is_empty():
			var cell := Vector2(fm.cell_px[0], fm.cell_px[1])
			var src := Rect2(Vector2(int(l.col) * cell.x, 0.0), cell)
			var sz := Vector2(src.size.x * l.h / src.size.y, l.h)
			var a := clampf(l.age / 0.8, 0.0, 1.0) * clampf((l.life - l.age) / 1.5, 0.0, 1.0)
			draw_set_transform(l.p + _world_off + Vector2(0.0, sin(l.age * 1.7) * 1.5), l.rot, Vector2(1.0, 0.8))
			draw_texture_rect_region(leaf, Rect2(-sz * 0.5, sz), src, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)
	for p in _amb_steam:
		var tex := _amb_smoke(int(p.k))
		if tex == null: continue
		var u: float = p.age / p.life
		var w: float = p.w * (0.6 + 0.9 * u)
		var sz := Vector2(w, w * float(tex.get_height()) / float(tex.get_width()))
		var a := 0.18 * clampf(u / 0.25, 0.0, 1.0) * (1.0 - smoothstep(0.45, 1.0, u))
		draw_set_transform(p.p + _world_off, p.rot + p.spin * p.age, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, Color(1.15, 1.15, 1.2, a))  # 炊烟图偏米灰，提白当热气
	draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- 画
## 鱼线（2026-11-12 用户：鱼线不要程序画）：沿弧线贴画好的鱼线图，平常、绷紧、快断三种；快断时线抖。
## wear：缠水草磨了几成（2026-11-15：磨到 FRAY_HOT 以上线发红、抖得更厉害）；猛拽那一顿（feel.jolt）线也猛抖一下。
func _line_to_fish(from: Vector2, to: Vector2, tension: float, wear: float = 0.0) -> void:
	var points := PackedVector2Array()
	var bend := (1.0 - tension) * 16.0
	var pull_offset := (-10 if input_left else 10) if input_left != input_right else 0
	var middle := (from + to) * 0.5 + Vector2(bend + pull_offset, 0)
	var danger := clampf((tension - 0.7) / 0.3, 0.0, 1.0)
	var quiver := 0.0 if tension < 0.8 else (tension - 0.8) / 0.2 * 2.6
	quiver += _jolt() * 5.0 + _hot(wear) * 2.0
	for i in 25:
		var u := i / 24.0
		var pt := (1 - u) * (1 - u) * from + 2 * (1 - u) * u * middle + u * u * to
		if quiver > 0: pt += Vector2(sin(animation_time * 83.0 + i * 1.9), cos(animation_time * 67.0 + i * 2.3)) * quiver * sin(u * PI)
		points.append(pt)
	var kind := "slack" if tension < 0.55 else ("taut" if danger <= 0.0 else "danger")
	FishFx.draw_line(self, points, kind, 3.0 + danger * 1.0, 1.0, _hot_tint(wear))


## 磨线快断了几成（0 没到 FRAY_HOT，1 磨满）。
func _hot(wear: float) -> float:
	return clampf((wear - FRAY_HOT) / (1.0 - FRAY_HOT), 0.0, 1.0)


## 快断时线染红，一跳一跳（“减少闪烁”时不跳）。
func _hot_tint(wear: float) -> Color:
	var h := _hot(wear)
	if h <= 0.0: return Color.WHITE
	var beat := 1.0 if _opt("reduce_flash") else 0.75 + 0.25 * sin(animation_time * lerpf(8.0, 20.0, h))
	return Color.WHITE.lerp(Color(1.0, 0.32, 0.26), h * beat)


## 张力条这一刻闪红几成：缠在水草里磨过 FRAY_HOT 以后（0～1）。
func gauge_hot() -> float:
	var sg: Dictionary = state.get("signature", {})
	if int(sg.get("snag", 0)) == 0 or str(state.get("state", "")) != "FIGHT": return 0.0
	return _hot(float(sg.get("snag_wear", 0.0)))


## 猛拽那一顿（fishing_feel.gd 的 jolt，0～1）。
func _jolt() -> float:
	return clampf(float(feel.jolt), 0.0, 1.0) if feel != null else 0.0


func _draw_fishing() -> void:
	var water := water_rect()
	if _water == null or _water.texture == null:
		var bg := _fish_pic("water_" + fishing_scene) if fishing_scene != "" else null
		if bg == null: bg = _fish_pic("water_pond")
		if bg != null: draw_texture_rect(bg, water, false)
		else: draw_rect(water, Color("2f7f8f"))
	_draw_ambient()
	_scenery.draw_surface(self, _world_off, FishFx.tint(fishing_scene))  # 雨点落在水面的小圈
	var g := fishing_geometry()
	var tip := _tip_now()
	var tint := FishFx.tint(fishing_scene)
	var showing := _fish_showing()
	var fish := fishing_fish_position()
	if showing and not is_instance_valid(_fish_layer): _draw_fish(fish)  # 没有鱼那一层（没跑过帧）时照旧画在这里
	# 水面上：尾迹、水面圈、急转水纹在鱼线下面；水花柱、水珠在鱼线上面
	if showing: _draw_wake(_fish_water_pos(), tint)
	if showing: _draw_run_trail(_fish_water_pos(), tint)
	for f in _fx_live:
		if str(f.name) in SURFACE_FX: _fx_draw(f, tint)
	# 水草盖在鱼上面（鱼钻进去被叶子挡住一截）、鱼线下面
	var sg: Dictionary = state.get("signature", {})
	if _weeds_ready: _weeds.draw(self, size, float(sg.get("weed_edge", 0.78)), _world_off, Color.WHITE, tint)
	if _break_age >= 0.0:
		_draw_break(tip, tint)  # 断线那一段：线弹回竿梢、鱼拖着断线头走
	elif showing:
		var mouth := _mouth(fish)
		_draw_line_cut(tip, mouth, tint)
		var snag := int(sg.get("snag", 0))
		if snag != 0 and str(state.get("state", "")) == "FIGHT":
			# 缠在水草里：线从竿梢先到水草边上，贴着水草再拐到鱼嘴；磨的那一点起毛刺、冒碎屑，快断时线发红、抖
			var contact := _snag_contact(snag, fish)
			var wear := clampf(float(sg.get("snag_wear", 0.0)), 0.0, 1.0)
			_line_to_fish(tip, contact, maxf(0.8, float(state.get("tension", 0))), wear)
			var shake := Vector2(sin(animation_time * 71.0), cos(animation_time * 59.0)) * _hot(wear) * 2.5
			FishFx.draw_line(self, PackedVector2Array([contact + shake, mouth]), "danger", 3.0, 1.0, _hot_tint(wear))
			_draw_fray(contact, snag, wear, tint, mouth)
		else:
			_line_to_fish(tip, mouth, float(state.get("tension", 0)))
		if not is_instance_valid(_hud): _draw_cue(fish)
	var k_now := _depth_scale(clampf(float(state.get("depth", 0.8)), 0.0, 1.0))
	for f in _thrash:
		var u := float(f.age) / float(f.dur)
		var fade := 1.0 - maxf(0.0, u - 0.7) / 0.3
		if FishFx.own("s_spray"): FishFx.draw(self, "s_spray", f.at + _world_off, FishFx.native_width("s_spray", FX_PX) * THRASH_SPRAY * k_now * float(f.w) / 48.0, u, bool(f.flip), fade * 0.9, 1.0, tint)
		else: FishFx.draw(self, "s_thrash" if FishFx.has("s_thrash") else "thrash", f.at + _world_off, f.w, u, f.flip, fade, 1.0)
	for f in _fx_live:
		if not str(f.name) in SURFACE_FX: _fx_draw(f, tint)
	FishFx.draw_drops(self, _water_drops, FX_PX, tint, _world_off)
	_draw_rod(g)
	_draw_charm(tip)
	_scenery.draw_air(self, _world_off, size)  # 落下来的雨、雪、闪电
	if is_instance_valid(_hud): return  # 张力条、宝箱、提示画在最上面的 Hud 层（不被天色压暗）
	_draw_danger()
	_draw_gauge()
	_draw_chest()
	_draw_mouse_hint(tip)


## 一段特效的这一刻：后两成淡掉；新图按水的种类染色，旧的技能特效不染。
func _fx_draw(f: Dictionary, tint: Color) -> void:
	if float(f.age) < 0.0: return
	var u := float(f.age) / float(f.dur)
	FishFx.draw(self, str(f.name), f.at + _world_off, float(f.w), u, bool(f.flip), (1.0 - maxf(0.0, u - 0.8) / 0.2) * float(f.get("alpha", 1.0)), 1.0,
		f.get("tint", tint if str(f.name) in NEW_FX else Color.WHITE), float(f.get("rot", 0.0)))


## 尖头朝 heading、往反方向张开的循环序列帧（图上尖头在左、往右张开：往左走不翻，往右走左右翻）；
## tilt 是图上张开的方向往上斜了多少弧度（V 纹画成往右上张开），转的时候扣掉。
func _draw_trail(name: String, at: Vector2, heading: Vector2, w: float, fps: float, alpha: float, tint: Color, tilt: float = 0.0) -> void:
	var n := maxi(1, FishFx.frames(name))
	var flip := heading.x > 0.0
	var rot := heading.angle() - tilt if flip else (-heading).angle() + tilt
	FishFx.draw(self, name, at, w, (fmod(animation_time * fps, float(n)) + 0.5) / float(n), flip, alpha, 1.0, tint, rot)


## 鱼尾迹（s_wake 循环 8 帧）：尖头在鱼身前段，往鱼游的反方向张开；只在游得快、冲刺、下潜时出来（_wake 跟游速走）。
func _draw_wake(fish: Vector2, tint: Color) -> void:
	if _wake <= 0.02 or not FishFx.own("s_wake"): return
	var p := _fish_pose()
	var heading := _fish_vel.normalized() if _fish_vel.length() > 8.0 else Vector2(1.0 if int(p.dir) > 0 else -1.0, 0.0)
	_draw_trail("s_wake", fish + heading * float(p.length) * 0.3, heading, FishFx.native_width("s_wake", FX_PX) * _depth_scale(float(p.depth)), 10.0, _wake * WAKE_ALPHA, tint)


## 长跑尾迹（s_run_trail 循环 4 帧，2026-11-15 新图）：图上尖头在右、往左拉开，尖头贴鱼尾，往鱼游的反方向拉开（往右游不翻、往左游翻）；
## 按原大的一半乘远近，鱼比近处标准鱼长的横向拉长（最多 1.3 倍，竖向不变）；按水色染。
func _draw_run_trail(fish: Vector2, tint: Color) -> void:
	if _run_trail <= 0.02 or not FishFx.own("s_run_trail"): return
	var p := _fish_pose()
	var k := _depth_scale(float(p.depth))
	var right := int(p.dir) > 0
	var heading := Vector2(1.0 if right else -1.0, 0.0)
	var stretch := clampf(float(p.length) / maxf(1.0, NEAR_LEN * k), 1.0, 1.3)
	var n := maxi(1, FishFx.frames("s_run_trail"))
	var fps := 5.0 if _opt("reduce_motion") else 10.0
	FishFx.draw(self, "s_run_trail", fish - heading * float(p.length) * 0.42, FishFx.native_width("s_run_trail", FX_PX) * k * stretch,
		(fmod(animation_time * fps, float(n)) + 0.5) / float(n), not right, 0.9 * _run_trail, 1.0 / stretch, tint)


## 鱼线入水的小 V 纹（s_line_cut 循环 6 帧）：尖头在入水点（鱼在水下，线从嘴往竿那边两成处出水，不压在鱼身上），
## 朝入水点走的方向；线松着不出来，游得快更浓。
func _draw_line_cut(tip: Vector2, mouth: Vector2, tint: Color) -> void:
	if not FishFx.own("s_line_cut") or str(state.get("state", "")) != "FIGHT": return
	var tension := clampf(float(state.get("tension", 0)), 0.0, 1.0)
	var alpha := clampf(0.35 + _fish_vel.length() / 220.0, 0.0, 0.75) * clampf(tension * 5.0, 0.0, 1.0)
	if alpha <= 0.02: return
	var k := _depth_scale(clampf(float(state.get("depth", 0.8)), 0.0, 1.0))
	_draw_trail("s_line_cut", mouth.lerp(tip, 0.2), _cut_dir, FishFx.native_width("s_line_cut", FX_PX) * k, 10.0, alpha, tint, LINE_CUT_TILT)


## 这一刻竿弯到哪一级（0 直～1 最弯）：张力每涨 0.12 换一级；上钩那一下、被猛拽时最弯，钓上来弹直往上扬。
func _rod_level() -> float:
	var u := clampf(_rod_bend() / (ROD_STEP * 8.0), 0.0, 1.0)
	if _bite_age < 0.22: u = 1.0  # 上钩那一下猛地一弯
	elif _bite_age < 0.4: u = maxf(u, 0.7)
	if feel != null and feel.rod_hold > 0.0: u = 1.0  # 冲刺、甩头猛拽：最弯那帧
	if _catch_age >= 0.0 and _lift_age < 0.0: u = 0.55  # 钓起那一段鱼还在往上跃：线绷着，竿弯着
	if _lift_age >= 0.0: u = 0.0 if _lift_age > 0.12 else 0.3  # 钓上来：竿弹直往上扬
	# 换边摆到竖直附近（|e| < ROD_FLAT）弯度收到第 1 帧（翻转的图弯向另一边、bend 换 counter，直着换才不跳；30 帧每秒一步也跨不过这一段）；原地换套也先收直
	return u * clampf((absf(_rod_ease()) - ROD_FLAT) / (1.0 - ROD_FLAT), 0.0, 1.0) * _rod_morph


## 竿的弯度帧那一条（ui.json 的 rod_<竿>_bend / rod_<竿>_counter 和图都在才有）：{tex, meta, key}。
## which 不给时按现在画的那套（_rod_counter）；bend 那条没有时整个退回旧的 4 张图。
func _rod_strip(which := "") -> Dictionary:
	if which == "": which = "counter" if _rod_counter else "bend"
	var key := "rod_%s_%s" % [rod_kind, which]
	var meta: Dictionary = _ui_meta.get(key, {})
	var tex := _ui_pic(key) if not meta.is_empty() else null
	if tex == null or int(meta.get("frames", 0)) < 2 or (meta.get("tips", []) as Array).size() < int(meta.frames): return {}
	if which == "counter" and _rod_strip("bend").is_empty(): return {}
	return {"tex": tex, "meta": meta, "key": key}


func _rod_strip_frame(n: int) -> int:
	return clampi(int(_rod_level() * float(n)), 0, n - 1)


## 没有弯度帧那一条时画哪一张旧图：8 级里离这一级最近的那张（直、微弯、中弯、大弯在第 1、3、5、8 级）。
func _rod_frame() -> String:
	var lv := clampi(int(_rod_level() * 8.0), 0, 7)
	var best := 0
	for k in ROD_OLD_AT.size():
		if absi(int(ROD_OLD_AT[k]) - lv) < absi(int(ROD_OLD_AT[best]) - lv): best = k
	return "rod_%s_%s" % [rod_kind, ROD_BENDS[best]]


## 竿图缩放：直的那帧（竿根到竿梢的高）占画面高 ROD_H。
func _rod_scale() -> float:
	var meta: Dictionary = _ui_meta.get("rod_%s_straight" % rod_kind, {})
	var tall := 437.0 if meta.is_empty() else absf(float(meta.butt[1]) - float(meta.tip[1]))
	return size.y * ROD_H / maxf(1.0, tall)


## 竿根在屏幕上的位置（屏幕下边外一点）；快断时整根抖。
func _rod_butt() -> Vector2:
	return fishing_geometry().rod_base + Vector2(sin(animation_time * 41.0), cos(animation_time * 37.0)) * maxf(0.0, _rod_bend() - 0.75) * 8.0


## 竿梢在屏幕上的位置（鱼线从这里出去，竿饰挂在这里）。
func _tip_now() -> Vector2:
	var strip := _rod_strip()
	var meta: Dictionary = strip.get("meta", _ui_meta.get(_rod_frame(), {}))
	if meta.is_empty():
		var g := fishing_geometry()
		var reach: Vector2 = g.rod_tip - g.rod_base
		return g.rod_base + Vector2(reach.x * _rod_sign(), reach.y)
	var tip: Array = meta.tips[_rod_strip_frame(int(meta.frames))] if not strip.is_empty() else meta.tip
	var d := (Vector2(float(tip[0]), float(tip[1])) - Vector2(float(meta.butt[0]), float(meta.butt[1]))) * _rod_scale()
	d.x *= _rod_flip()  # 图水平翻转时竿梢跟着翻（bend 往左压、counter 往右压）
	return _rod_butt() + d.rotated(_rod_angle())


## 鱼的样子：头朝哪边、身长、扁不扁、斜多少。图鉴图的鱼头朝左。
func _fish_pose() -> Dictionary:
	var depth := clampf(float(state.get("depth", 0.8)), 0.0, 1.0)
	var pose := fishing_behavior_presentation()
	var dir := int(state.get("swim_direction", 0))
	if dir == 0: dir = _seen_dir
	var length := NEAR_LEN * _depth_scale(depth) * float(pose.body_scale.x)
	var aspect := 0.35 if _fish_art == null else float(_fish_art.get_height()) / float(_fish_art.get_width())
	var turn := clampf(_turn_age / 0.15, 0.0, 1.0)
	if _catch_age >= 0.0:
		# 钓起那一段：出了水放大一点、头往上翘（图上头朝左：sx 为正时顺时针转是抬头），甩尾更急；杂物不摆尾
		var c := _catch_now()
		var sx := -1.0 if dir > 0 else 1.0
		pose = pose.duplicate()
		pose.tail_speed = 0.0 if style == "" else 22.0
		pose.tail_amplitude = 0.0 if style == "" else 6.0
		pose.tail_bias = 0.0
		var grown := length / float(pose.body_scale.x) * float(c.grow)
		return {"pose": pose, "dir": dir, "length": grown, "height": grown * aspect, "depth": depth, "sx": sx, "tilt": float(c.lean) * sx}
	# 招牌动作的身姿（bite 5）：长跑拉长一点；跃出时先抬头后低头（图上头朝左，sx 为正时顺时针转是抬头）；打转整条转圈
	var sx := (-1.0 if dir > 0 else 1.0) * lerpf(0.25, 1.0, turn)
	var tilt := float(pose.tilt) + float(_bp.spin)
	var lift := float(_bp.lift)
	if lift > 0.5 and _sig_phase == "leap":
		var u := clampf(_sig_age / maxf(0.05, _sig_age + float(state.get("signature", {}).get("left", 0.0))), 0.0, 1.0)
		tilt += 0.55 * cos(PI * u) * signf(sx)
	length *= float(_bp.stretch)
	return {"pose": pose, "dir": dir, "length": length, "height": length * aspect * float(pose.body_scale.y) / float(_bp.stretch), "depth": depth,
		"sx": sx, "tilt": tilt}


func _mouth(at: Vector2) -> Vector2:
	var p := _fish_pose()
	return at + Vector2(-p.length * 0.5 * p.sx, 0).rotated(p.tilt)


## on 是画在哪个节点上：鱼那一层（Fish，水色交给它的着色器）或这个画布自己（没有那一层时，照旧蒙一层浅水色）。
func _draw_fish(at: Vector2, on: CanvasItem = null) -> void:
	if on == null: on = self
	var p := _fish_pose()
	var pose: Dictionary = p.pose
	var length: float = p.length
	var height: float = p.height
	# 钓起那一段出了水：没钓到过的鱼（和杂物）不再是鱼影，露出真样子
	var revealed := _catch_age >= 0.0 and float(_catch_now().wet) < 0.5
	if (not known and not revealed) or _fish_art == null:
		_draw_blob(at, length, p, on)
		return
	var tint := Color.WHITE if on != self else Color.WHITE.lerp(Color(0.72, 0.86, 0.9), float(p.depth) * 0.4)
	if pose.get("feint", false) and not state.has("signature"): tint.a *= 0.6  # bite 5 起装死交给着色器翻白
	if on != self and _catch_age < 0.0: _fish_bent(at, length, height, p, tint, on)
	else: _fish_strip(at, length, height, p, tint, on)


func _xform(on: CanvasItem, at: Vector2, rot: float = 0.0, scale_by: Vector2 = Vector2.ONE) -> void:
	if on == self: _set_draw_transform(at, rot, scale_by)
	else: on.draw_set_transform(at, rot, scale_by)


## 没钓到过的鱼（2026-11-12 用户：要画好的模糊鱼影，不要程序椭圆）：按这条鱼图鉴图的胖瘦挑一种体形（细长、普通、粗胖、巨大），
## 3 帧摆尾（直、往上、往下）跟着尾巴摆；地下河这类暗水用浅色那套。程序只缩放、翻转、调透明度。
func _draw_blob(at: Vector2, length: float, p: Dictionary, on: CanvasItem) -> void:
	var tone := "cave" if fishing_scene == "cave" else "dark"
	var aspect := 0.3 if _fish_art == null else float(_fish_art.get_height()) / float(_fish_art.get_width())
	var shape := "slim" if aspect < 0.22 else ("normal" if aspect < 0.38 else ("fat" if aspect < 0.55 else "huge"))
	var key := tone + "_" + shape
	var meta: Dictionary = _shadow_meta.get(key, {})
	if not _shadow_tex.has(key): _shadow_tex[key] = load(SHADOW_DIR + key + ".png") if ResourceLoader.exists(SHADOW_DIR + key + ".png") else null
	var tex: Texture2D = _shadow_tex[key]
	if tex == null or meta.is_empty(): return
	var pose: Dictionary = p.pose
	var wag := sin(animation_time * float(pose.tail_speed))
	var f := 0 if absf(wag) < 0.35 else (1 if wag > 0.0 else 2)
	var fw := float(meta.size[0])
	var fh := float(meta.size[1])
	var body: Array = meta.body
	var k := length / maxf(1.0, float(body[1]) - float(body[0]))
	var alpha := lerpf(0.8, 0.5, float(p.depth))
	if pose.get("feint", false): alpha *= 0.6
	_xform(on, at, float(p.tilt), Vector2(float(p.sx), 1.0) * k)
	on.draw_texture_rect_region(tex, Rect2(-Vector2(float(meta.anchor[0]), float(meta.anchor[1])), Vector2(fw, fh)), Rect2(f * fw, 0, fw, fh), Color(1, 1, 1, alpha))
	_xform(on, Vector2.ZERO)


## 把鱼图沿身长切成 10 条贴上去，越靠尾巴摆得越大（图上尾巴在右）。
func _fish_strip(at: Vector2, length: float, height: float, p: Dictionary, tint: Color, on: CanvasItem) -> void:
	var pose: Dictionary = p.pose
	var n := 10
	var swing := animation_time * float(pose.tail_speed)
	_xform(on, at, float(p.tilt), Vector2(float(p.sx), 1.0))
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var o0 := sin(swing - u0 * 3.0) * float(pose.tail_amplitude) * 0.8 * u0 * u0 + float(pose.tail_bias) * u0 * u0
		var o1 := sin(swing - u1 * 3.0) * float(pose.tail_amplitude) * 0.8 * u1 * u1 + float(pose.tail_bias) * u1 * u1
		var x0 := (u0 - 0.5) * length
		var x1 := (u1 - 0.5) * length
		var pts := PackedVector2Array([Vector2(x0, -height * 0.5 + o0), Vector2(x1, -height * 0.5 + o1), Vector2(x1, height * 0.5 + o1), Vector2(x0, height * 0.5 + o0)])
		var uvs := PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)])
		on.draw_polygon(pts, PackedColorArray([tint]), uvs, _fish_art)
	_xform(on, Vector2.ZERO)


## 提示图标在鱼头上方弹出来（要冲了、要下潜、要转身）。
func _draw_cue(at: Vector2) -> void:
	if _cue_icon == "": return
	var tex := _ui_pic(_cue_icon)
	if tex == null and SIG_CUES_OLD.has(_cue_icon): tex = _ui_pic(SIG_CUES_OLD[_cue_icon])
	if tex == null: return
	var pop := minf(1.0, _cue_icon_age / 0.12)
	var s := (lerpf(0.3, 1.15, pop) if _cue_icon_age < 0.12 else lerpf(1.15, 1.0, minf(1.0, (_cue_icon_age - 0.12) / 0.12))) * 34.0
	# bite 8 起预兆至少 0.6 秒（2026-11-15）：弹出后整段一下下跳，越到动作前跳得越快，像在数“要来了”
	if _cue_icon_age >= 0.24: s *= 1.0 + 0.1 * maxf(0.0, sin(_cue_icon_age * (9.0 + 16.0 * _cue_icon_age)))
	var p := _fish_pose()
	var c := at + Vector2(0, -float(p.height) * 0.5 - 24.0)
	_cv.draw_texture_rect(tex, Rect2(c - Vector2(s, s * tex.get_height() / tex.get_width()) * 0.5, Vector2(s, s * tex.get_height() / tex.get_width())), false)


## 竿（手里那根，2026-11-12 用户：不要把竿图切条变形）：按拉力挑一帧画好的弯度，竿根贴在屏幕下边；要翻的时候（_rod_flip）整根水平翻转
## （绕竿根翻，竿根还在手里，竿梢、鱼线起点跟着 _tip_now 走）。背着鱼拉时画 counter 那套（_rod_strip），各按自己登记的竿根对位。
func _draw_rod(_g: Dictionary) -> void:
	var sc := _rod_scale()
	var strip := _rod_strip()
	if not strip.is_empty():
		var m: Dictionary = strip.meta
		var fs := Vector2(float(m.size[0]), float(m.size[1]))
		var f := _rod_strip_frame(int(m.frames))
		_set_draw_transform(_rod_butt(), _rod_angle(), Vector2(sc * _rod_flip(), sc))
		draw_texture_rect_region(strip.tex, Rect2(-Vector2(float(m.butt[0]), float(m.butt[1])), fs), Rect2(Vector2(f * fs.x, 0.0), fs))
		_set_draw_transform(Vector2.ZERO)
		return
	var name := _rod_frame()
	var tex := _ui_pic(name)
	var meta: Dictionary = _ui_meta.get(name, {})
	if tex == null or meta.is_empty(): return
	_set_draw_transform(_rod_butt(), _rod_angle(), Vector2(sc * _rod_flip(), sc))
	draw_texture_rect(tex, Rect2(-Vector2(float(meta.butt[0]), float(meta.butt[1])), tex.get_size()), false)
	_set_draw_transform(Vector2.ZERO)


## 张力高时屏幕四边泛一圈红橙（方案 3.3）：画好的边框图 ui/fm_danger_edge.png（中间透明），用变薄的那张（_danger_edge），
## 往外推出去一截再铺满（张力越高推得越少、边越宽）；没有图时程序画四条从边上往里淡掉的细软边。浓淡、闪不闪由 fishing_feel.gd 的 danger_alpha 定。
func _draw_danger() -> void:
	var a: float = feel.danger_alpha() if feel != null else 0.0
	if a <= 0.01: return
	var edge := _danger_edge(_ui_pic("fm_danger_edge"))
	var d := clampf(float(feel.danger), 0.0, 1.0)
	if edge != null:
		var push: Vector2 = (EDGE_PUSH[0] as Vector2).lerp(EDGE_PUSH[1], d)
		_cv.draw_texture_rect(edge, Rect2(-push, size + push * 2.0), false, Color(1, 1, 1, a))
		return
	var c := Color(0.95, 0.33, 0.12, a)
	var z := Color(c, 0.0)
	var w := minf(size.x, size.y) * lerpf(0.04, 0.07, d)
	var s := size
	for quad in [[Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x - w, w), Vector2(w, w)], [Vector2(0, s.y), Vector2(w, s.y - w), Vector2(s.x - w, s.y - w), s],
			[Vector2.ZERO, Vector2(w, w), Vector2(w, s.y - w), Vector2(0, s.y)], [Vector2(s.x, 0), s, Vector2(s.x - w, s.y - w), Vector2(s.x - w, w)]]:
		var pts := PackedVector2Array(quad)
		var cols := PackedColorArray()
		for p in pts: cols.append(c if (p.x <= 0.5 or p.y <= 0.5 or p.x >= s.x - 0.5 or p.y >= s.y - 0.5) else z)
		_cv.draw_polygon(pts, cols)


## 变薄的危险边框（只做一次，静态缓存）：缩到一半（边是软的，画时再放大），透明度取 EDGE_GAMMA 次方——边上浓的地方还浓，
## 往里那一大片半透明的淡得快，红边就细了。读不到图的像素（无界面运行等）就用原图。
static func _danger_edge(src: Texture2D) -> Texture2D:
	if _edge_tex != null or src == null: return _edge_tex if _edge_tex != null else src
	var img := src.get_image()
	if img == null or img.is_empty(): return src
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := maxi(1, img.get_width() / 2)
	var h := maxi(1, img.get_height() / 2)
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var lut := PackedByteArray()
	lut.resize(256)
	for i in 256: lut[i] = int(round(pow(i / 255.0, EDGE_GAMMA) * 255.0))
	var data := img.get_data()
	for i in range(3, data.size(), 4): data[i] = lut[data[i]]
	_edge_tex = ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data))
	return _edge_tex


## 竿梢挂的竿饰：挂点在图顶边正中，跟着竿子晃，张力高时甩得厉害。
func _draw_charm(tip: Vector2) -> void:
	if _charm_tex == null: return
	var sz := _charm_tex.get_size() * 0.5
	var tension := clampf(float(state.get("tension", 0)), 0.0, 1.0)
	var swing := sin(animation_time * 3.0) * 0.18 + sin(animation_time * 13.0) * 0.3 * tension
	_set_draw_transform(tip, swing, Vector2.ONE)
	draw_texture_rect(_charm_tex, Rect2(Vector2(-sz.x * 0.5, 0.0), sz), false)
	_set_draw_transform(Vector2.ZERO)


## 张力条（2026-11-12 用户：要画好的一整件，不要程序渐变）：外框是画好的空的那根；槽里接上同一张图里的填充——
## 底段（圆角）、中段（一两行竖着拉长）、顶段（液面）三截，拉力低是绿、中是黄橙、高是红；快满时整根抖。
func _draw_gauge() -> void:
	var frame := _ui_pic("gauge_frame")
	var g: Dictionary = _ui_meta.get("gauge", {})
	if frame == null or g.is_empty(): return
	var t := clampf(float(state.get("tension", 0)), 0.0, 1.0)
	var box := _gauge_box()
	if t > 0.85: box.position.x += sin(animation_time * 60.0) * 1.5
	# 猛拽那一顿（2026-11-15）：拽得越狠整根往旁边甩得越大（最多约 9 像素）、上下一颠；“减少动态效果”时减半
	var j := _jolt() * (0.5 if _opt("reduce_motion") else 1.0)
	if j > 0.01: box.position += Vector2(sin(animation_time * 48.0) * 9.0, cos(animation_time * 37.0) * 3.0) * j
	# 缠水草磨到快断：整根一闪一闪发红（“减少闪烁”时只是稳稳地偏红）
	var hot := gauge_hot()
	var mod := Color.WHITE
	if hot > 0.0:
		var beat := 0.6 if _opt("reduce_flash") else 0.5 + 0.5 * sin(animation_time * lerpf(9.0, 22.0, hot))
		mod = Color.WHITE.lerp(Color(1.0, 0.35, 0.3), hot * beat)
		box.position.x += sin(animation_time * 70.0) * 2.0 * hot
	var k := box.size.y / float(frame.get_height())
	_cv.draw_texture_rect(frame, box, false, mod)
	if t <= 0.005: return
	var level := "low" if t < 0.45 else ("mid" if t < 0.75 else "full")
	var fill := _ui_pic("gauge_fill_" + level)
	var fm: Dictionary = g.get("fill_" + level, {})
	if fill == null or fm.is_empty(): return
	var slot: Array = g.slot
	var fw := float(fill.get_width())
	var fh := float(fill.get_height())
	var want := t * float(slot[3])  # 填充要多高（图上像素）
	var squash := minf(1.0, want / (float(fm.cap) + float(fm.base)))
	var cap := float(fm.cap) * squash
	var base := float(fm.base) * squash
	var mid := maxf(0.0, want - cap - base)
	var bottom := box.position.y + (float(slot[1]) + float(slot[3])) * k
	var left := box.position.x + float(slot[0]) * k
	var w := fw * k
	_cv.draw_texture_rect_region(fill, Rect2(left, bottom - base * k, w, base * k), Rect2(0, fh - float(fm.base), fw, float(fm.base)))
	if mid > 0.0: _cv.draw_texture_rect_region(fill, Rect2(left, bottom - (base + mid) * k, w, mid * k + 0.6), Rect2(0, float(fm.cap) + 2.0, fw, 2.0))
	_cv.draw_texture_rect_region(fill, Rect2(left, bottom - (base + mid + cap) * k, w, cap * k + 0.6), Rect2(0, 0, fw, float(fm.cap)))


## 宝箱：左下角，出现时弹出来，外面一圈进度从顶上顺时针涂金；满了闪一下、盖到手标记；鱼跑了变灰淡掉。
func _draw_chest() -> void:
	if _chest_age < 0.0: return
	var center := Vector2(58, size.y - 58)
	var pop := minf(1.0, _chest_age / 0.25)
	var scale_by := lerpf(0.4, 1.0, pop) + sin(minf(1.0, pop) * PI) * 0.12
	var fade := 1.0
	if _chest_lost_age >= 0.0: fade = maxf(0.0, 1.0 - _chest_lost_age / 0.6)
	if fade <= 0.0: return
	var tint := Color(1, 1, 1, fade) if _chest_lost_age < 0.0 else Color(0.6, 0.6, 0.6, fade)
	var ring := _ui_pic("chest_ring")
	var rs := 70.0 * scale_by
	if ring != null: _cv.draw_texture_rect(ring, Rect2(center - Vector2(rs, rs) * 0.5, Vector2(rs, rs)), false, tint)
	var ratio := 1.0 if _chest_full_age >= 0.0 else _chest_ratio()
	if ratio > 0.0: _cv.draw_arc(center, rs * 0.43, -PI * 0.5, -PI * 0.5 + TAU * ratio, 48, Color(0.95, 0.76, 0.3, fade), 4.0 * scale_by, true)
	var chest := _ui_pic("chest_closed")
	if chest != null:
		var cs := Vector2(46, 46 * chest.get_height() / chest.get_width()) * scale_by
		_cv.draw_texture_rect(chest, Rect2(center - cs * 0.5, cs), false, tint)
	if _chest_full_age >= 0.0:
		if _chest_full_age < 0.3: _cv.draw_circle(center, rs * 0.5, Color(1, 0.97, 0.8, 0.6 * (1.0 - _chest_full_age / 0.3) * fade))
		var stamp := _ui_pic("stamp_chest")
		if stamp != null:
			var ss := 30.0 * lerpf(1.8, 1.0, minf(1.0, _chest_full_age / 0.18))
			_cv.draw_texture_rect(stamp, Rect2(center + Vector2(14, 10) - Vector2(ss, ss) * 0.5, Vector2(ss, ss)), false, Color(1, 1, 1, fade))


## 拉错方向超过 1 秒：竿边闪一下鼠标图标，亮该按的那边（鱼往右游按左键、往左游按右键）。
func _draw_mouse_hint(tip: Vector2) -> void:
	if wrong_time < WRONG_HINT: return
	var tex := _ui_pic("hint_mouse_left")
	if tex == null: return
	var dir := int(state.get("swim_direction", 0))
	var flip := dir < 0
	var sz := Vector2(38, 38 * tex.get_height() / tex.get_width())
	var at := tip + Vector2(44, -54)
	var alpha := 0.8 + 0.2 * sin(animation_time * 10.0)
	_cv.draw_set_transform(at, 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
	_cv.draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, Color(1, 1, 1, alpha))
	_cv.draw_set_transform(Vector2.ZERO)

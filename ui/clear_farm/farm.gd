extends Node2D
## Visual host only. Map owns coordinates; GameSession owns all farming and saves.
const BattleVenue = preload("res://ui/battle/battle_venue.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const Config = preload("res://runtime/game_config.gd")
const Session = preload("res://runtime/game_session.gd")
const AudioManager = preload("res://ui/audio/audio_manager.gd")  # 脚下地面的判断（step_surface）用它的静态函数
const Prop = preload("res://ui/clear_farm/prop.gd")
const NpcSprite = preload("res://ui/clear_farm/npc_sprite.gd")
const VillagerRoutes = preload("res://runtime/villager_routes.gd")  # 汤屋池子里的格（村民泡汤画在池子上面）
const CharacterArt = preload("res://ui/clear_farm/character_art.gd")
const TVPrograms = preload("res://runtime/tv_programs.gd")  ## 家里电视：天气预报和每周七档节目（2026-11-13）  ## 村民按季节、节日换装的取图规则（2026-11-09）
const EmoteBubbles = preload("res://ui/components/emote_bubbles.gd")
const WorkPoses = preload("res://ui/clear_farm/work_poses.gd")  # 日程活动配补画动作（config/villager_work_poses.json）
const NpcEmotes = preload("res://ui/clear_farm/npc_emotes.gd")  # 村民日常气泡什么时候冒（规则 config/villager_emotes.json）
const VillagerIdle = preload("res://runtime/villager_idle.gd")  # 村民小动作和让路的规则表（主角被村民挡住用 traffic 一节）
const UiSkin = preload("res://ui/components/ui_skin.gd")
const UiMotion = preload("res://ui/components/ui_motion.gd")
const InsectLook = preload("res://ui/components/insect_look.gd")  ## 虫子画风：写实 / 可爱（2026-11-12）  ## 界面动画（2026-11-11 界面重设计）
const ArtCatalog = preload("res://ui/clear_farm/asset_catalog.gd")
const World = preload("res://runtime/clear_world.gd")
const HomeLayout = preload("res://runtime/home_layout.gd")
const TileMaps = preload("res://runtime/tile_maps.gd")
const MapObject = preload("res://tools/art/map_format/map_object.gd")
const ArtShadows = preload("res://tools/art/map_grid/art_shadows.gd")
const MapRules = preload("res://runtime/map_rules.gd")
const FurnitureSwitch = preload("res://runtime/furniture_switch.gd")  # 家具开关（2026-11-16）
const GlowTex = preload("res://ui/clear_farm/glow_tex.gd")
const LightKit = preload("res://tools/art/map_format/light_kit.gd")  # 光照共用件（2026-11-17 光照整改）
const FlickerLight = preload("res://tools/art/map_format/flicker_light.gd")
const RoomLights = preload("res://tools/art/map_format/room_lights.gd")  # 村民屋里夜里的灯（2026-11-17）
const RoomMask = preload("res://tools/art/map_format/room_mask.gd")  # 室内按房间遮黑（2026-11-22）
const MapEnv = preload("res://tools/art/map_format/map_env.gd")  # 地图上会动的东西读的时间、天气、风（2026-11-13）
const MapAmbience = preload("res://tools/art/map_format/map_ambience.gd")  # 户外地图上的小动静（涟漪、麻雀、萤火虫、花瓣……）
const MapDefs = preload("res://tools/art/map_format/map_defs.gd")
const MapDayNight = preload("res://tools/art/map_format/map_daynight.gd")  # 户外一天的色调（2026-11-17）
const AreaView = preload("res://ui/clear_farm/area_view.gd")
const HomeOverlay = preload("res://ui/clear_farm/home_overlay.gd")
const ActivityCanvas = preload("res://ui/components/activity_canvas.gd")
const FishingScreen = preload("res://ui/clear_farm/fishing_screen.gd")  ## 全屏钓鱼小游戏（2026-11-12）
const FishingFeel = preload("res://ui/clear_farm/fishing_feel.gd")  ## 钓鱼手感：搏鱼的声音、屏幕晃、停帧、手柄震动（2026-11-14）
const GameFrame = preload("res://ui/components/game_frame.gd")
const FishingView = preload("res://ui/clear_farm/fishing_view.gd") ## 钓鱼在地图上的画面（2026-11-11 拆出）
const BattleIcons = preload("res://ui/battle/battle_icons.gd")  ## 斗虫图标（对话框右上角的邀请斗虫按钮用 btn_fight）
const BattleShow = preload("res://ui/battle/battle_show.gd") ## 斗虫全屏近景（2026-11-10 接入）
const GameConfig = preload("res://runtime/game_config.gd")
const DuelPanel = preload("res://ui/clear_farm/duel_panel.gd")  ## 村民切磋面板（2026-11-16 图形化）
const Insight = preload("res://core/battle_insight.gd")
const ArtVariants = preload("res://runtime/art_variants.gd")
const Ruler = preload("res://ui/components/outdoor_scale.gd")
const CreatureArt = preload("res://ui/clear_farm/farm_creature_art.gd")  ## 果树、牲畜、宠物的图（2026-11-11）
const ContentSprite = preload("res://ui/components/content_sprite.gd")
const TitleChoice = preload("res://ui/clear_farm/title_choice.gd")
const HitFx = preload("res://ui/components/hit_fx.gd")
const ImpactFx = preload("res://ui/components/impact_fx.gd")
const HitFeel = preload("res://ui/clear_farm/hit_feel.gd")  # 砍、敲、割的打击感（2026-11-15，config/hit_feel.json）
const JournalNotes = preload("res://ui/clear_farm/journal_notes.gd")  # 手记的随手记、想做的事（2026-11-13）  # 被砍、被敲的东西晃、掉叶、倒下、裂开（2026-11-13）
const InsectDetail = preload("res://ui/clear_farm/insect_detail.gd")
const InsectNames = preload("res://runtime/insect_names.gd") ## 给虫取的名字：规则
const InvestigateView = preload("res://ui/clear_farm/investigate_view.gd")
const StoryView = preload("res://ui/clear_farm/story_view.gd")
const FestivalGameView = preload("res://ui/clear_farm/festival_game_view.gd")
const FestivalYears = preload("res://runtime/festival_years.gd")
const FestivalGames = preload("res://runtime/festival_games.gd")
const FestivalDecor = preload("res://runtime/festival_decor.gd")  # 节日会场布置（2026-11-11）
const MainStory = preload("res://runtime/main_story.gd")
const Grandparents = preload("res://runtime/grandparents.gd")
## 地图上浅黄色标签的深色描边（2026-11-07 走查：灰盒的浅色地面上原来几乎看不清）。
const TAG_OUTLINE = Color("3a2a1a")
const MineView = preload("res://ui/clear_farm/mine_view.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")
const BoardView = preload("res://ui/clear_farm/board_view.gd")
const StorageView = preload("res://ui/clear_farm/storage_view.gd")
const CookingView = preload("res://ui/clear_farm/cooking_view.gd")
const ChoresView = preload("res://ui/clear_farm/chores_view.gd")
const RepairView = preload("res://ui/clear_farm/repair_view.gd")
const PopupView = preload("res://ui/clear_farm/popup_view.gd")
const CompanionView = preload("res://ui/clear_farm/companion_view.gd")
const PaperTip = preload("res://ui/clear_farm/paper_tip.gd")
var paper_tip = null  # 全游戏统一的手账纸片提示（2026-11-16）
const StartBook = preload("res://ui/clear_farm/start_book.gd")  # 读档、选人物、创建人物三页（2026-11-12）
const RodCard = preload("res://ui/clear_farm/rod_card.gd")
const WeatherFx = preload("res://ui/clear_farm/weather_fx.gd")
const InputBindings = preload("res://ui/clear_farm/input_bindings.gd")
const BoxLayout = preload("res://runtime/insect_box_layout.gd")  # 虫箱摆放（2026-11-12）
const SeatLayers = preload("res://ui/clear_farm/seat_layers.gd")
const Seats = preload("res://runtime/seats.gd")  # 座位（2026-11-12）
const BedroomDoors = preload("res://runtime/bedroom_doors.gd")  # 村民卧室的门（2026-11-16）
const BedroomDoorView = preload("res://ui/clear_farm/bedroom_door.gd")
const HomeDecor = preload("res://ui/clear_farm/home_decor.gd")  # 家园界面：提示文字、摆家具（2026-11-11）
const BoatTraderView = preload("res://ui/clear_farm/boat_trader_view.gd")
const CharacterHeights = preload("res://runtime/character_heights.gd")
const Loc = preload("res://runtime/localization.gd")
const HeartEvents = preload("res://runtime/heart_events.gd")
const FocusNav = preload("res://ui/components/focus_nav.gd")
const ScreenKeyboard = preload("res://ui/components/screen_keyboard.gd")  # 手柄起名字用的屏幕键盘（M3-01）
const GrandmaPage = preload("res://ui/clear_farm/grandma_page.gd")  # 奶奶持家手记一页的样子（2026-11-16）
const Guide = preload("res://ui/clear_farm/guide.gd")  # 首周引导（M1-10）：手账便签式小提示  # 手柄在窗口里移动焦点（M0-03）  # 文本表（M0-03）：按文本键取当前语言的文字
const GameSettings = preload("res://ui/clear_farm/game_settings.gd")
## 统一动作表和设置（2026-11-09）：键位、手柄映射、画面、无障碍都在这两个对象里，存 settings.cfg。
var binds = InputBindings.new()
var guide = Guide.new()     # 首周引导：看过哪些便签、开没开（存 settings.cfg 的 guide 一节）
var guide_note = ""         # 设置页“提示与帮助”里刚做完的操作说明
## 第一次斗虫出不出短教程（battle_coach.gd）。无界面跑的测试一律不出（教程开着时对局停住，测试里没人去点）；测教程本身的测试把它打开。
var battle_coach_on := DisplayServer.get_name() != "headless"
var tip_panel: PanelContainer
var tip_label: RichTextLabel  # 奶奶手记页的字（2026-11-16 起手写斜体，按键和关键词红笔）
var tip_head: Label   # 奶奶手记页的页眉（2026-11-16）
var tip_row: HBoxContainer  # 小插图一列 + 字
var tip_deco: Control  # 旧纸装饰（胶带、折角、水渍）
var tip_foot: Label  # 页脚一句“菜单里能再翻到这页”，只在第一次弹页时出（2026-11-16）
var tip_close: Control  # 右上角关闭图标（2026-11-16 用户：原来没有关闭方式）
var _tip_revision := -1
var settings = GameSettings.new()
var screen_keyboard = null  # 正开着的屏幕键盘（手柄起名字）
var pad_held = {}           # 手柄正按着的“按住型”动作（移动、走路）
var rebinding = {}          # 设置页正在等新键：{device, action, slot}
var bind_conflict = {}      # 改键撞上别的动作：{device, action, slot, code, other}
var walk_latched = false    # 走路改成“按一下切换”时，现在是不是在走
var weather_fx
var _wind_strength = -1.0
const WORLD = Map.WORLD
const TILE = Map.TILE
# 镜头（用户 2026-11-04 纠正）：100% 时一屏约 30×17 格（1080p），和星露谷在常见的 1080p 屏幕上一样，素材一个像素对一个屏幕像素；
# 2026-11-22 起其他分辨率也按整数倍（见 pixel_multiple）。按钮上的百分比以默认为 100%：最小 75%，最大 200%，每档 25%。
## 操作手感表（走跑速度、擦角滑入、工具输入缓冲，config/control_feel.json，2026-11-15 玩家体验）
const FeelRules = preload("res://runtime/rule_tables.gd")
# 2026-11-22 用户定（照星露谷）：100% 改成按窗口算的整数倍——一格 64 源像素正好占 64×倍数 个屏幕像素（倍数见 _pixel_multiple），
# 不再固定 4/3；下面四个是镜头 zoom（640×360 基准画面里的倍数），由 _refresh_zoom_base() 按窗口实际放大倍数换算。百分比档位不变：75%～200%，每档 25%。
var DEFAULT_ZOOM := 4.0 / 3.0
var MIN_ZOOM := 1.0
var MAX_ZOOM := 8.0 / 3.0
var ZOOM_STEP := 1.0 / 3.0
var _zoom_basis := Vector3.ZERO  # 上次换算时的 (窗口宽, 窗口高, 基准画面放大倍数)
## 存档目录跟存档版本走（2026-11-08 补：存档版本 17 时这里还是 v15 的目录，没有这个文件夹的电脑上睡觉存不进去）。
const SAVE_ROOT = "user://clear_farm_v18/"
const HEIGHTS = {"oak":68,"maple":70,"pine":78,"pink":80,"stump":20,"log":14,"rock":14,"weeds":14,"grass":24,"sapling":28,"twig":8,"fence":19,"farmer":29}
const TOOLS = ["斧头", "镐子", "锄头", "水壶", "种子", "肥料"]
const SEASONS = {"spring":"春", "summer":"夏", "autumn":"秋", "winter":"冬"}
const WEATHER = {"sun":"晴","rain":"雨","storm":"雷雨","snow":"雪","hail":"冰雹","wind":"大风","fog":"雾"}
const STAGES = {"seed":"种子", "seedling":"幼苗", "half_mature":"生长中", "harvest":"可收获", "withered":"枯萎", "empty":"空耕地"}
var session = Session.new()
var camera: Camera2D
var player: Node2D
var layer: Node2D
var hud: Control
var hud_values: Control
var hud_hint: Control
var canvas: CanvasLayer
var tint: CanvasModulate
## 农场图块版地图里画作物、目标格的画布（在贴地层和墙身层之间，盖在耕地上、在人和树下面）。
var crop_canvas: Node2D
## 温室室内的作物画布（2026-11-09：温室修好后进屋耕种，屋里的格子坐标和农场一样）；牧棚室内画动物的节点。
var greenhouse_canvas: Node2D
const HOME_UPSTAIRS := "home_2f"
var barn_nodes := {}
var crop_target: Node2D
var _crop_bounds := Rect2i()
var _crops_dirty := true
var _crop_art_revision := []
var _crop_rows := {}
var _crop_target_key := []
var _crop_target_allowed := false
## 温室里耕种时的目标格高亮（2026-11-09）：和农场一样，苗床上够得着的绿框，别处红框。
var greenhouse_target: Node2D
var _gh_target_key := []
var _gh_target_allowed := false
var _hud_dirty := true
var _hud_key := []
var _hud_static_key := []
var _hud_values_key := []
var _hud_hint_dirty := true
var font: Font
var textures = {}
var catalog = ArtCatalog.new()
## Per-usage art (config/art_variants.json); objects without a variant keep their current pictures.
var art = ArtVariants.new()
var _art_loaded := false
var objects = {}
var obstacle_props = {}
# Current area; the farm's static scene and each other area live in their own containers.
var area = "farm"
var farm_root: Node2D
var area_roots = {}
## 图块版地图（2026-11-05 起商店街）：区域编号 -> 地图场景根节点；area_roots 里放的是它的“摆设”层（人、村民、标记都放进去，和树、房子按脚底排前后）。
var tile_maps = {}
var tile_seasons = {}
## 图块版地图里人走到后面会变半透明的东西：区域 -> [[节点, 范围]]（map_object.gd 的 fade_rect）。
var tile_occluders = {}
var build_parent: Node2D
var fade: ColorRect
var npc_nodes = {}
## 村民卧室的门（2026-11-16）：图 → [[门的画面节点, 门的资料], …]（bedroom_door.gd、runtime/bedroom_doors.gd）
var bedroom_door_views = {}
var bedroom_door_near := ""
## 头顶表情泡泡（ui/components/emote_bubbles.gd，纯表现，不进存档）：聊天、送礼成功后村民头上冒泡泡，画在地图最上层。
var emotes = EmoteBubbles.new()
## 日常气泡（2026-11-16）：按在做的事、闲聊、天气、对着主角的反应冒；chat_facing 是闲聊的两人各自该朝哪边。
var npc_emotes = NpcEmotes.new()
var chat_facing := {}
var _emote_seen := 0.0
var _emote_festival := [-1, false]   # [哪天, 那天过不过节]
var emote_layer: Node2D
var orchard_nodes = {}
var pen_node: Node2D
var capture_nodes = {}
var forage_nodes = {}
var stone_nodes = {}
var puddle_nodes = {}
var bush_nodes = {}
var investigate_view = null
const InsectBoxView = preload("res://ui/clear_farm/insect_box_view.gd")
const MuseumView = preload("res://ui/clear_farm/museum_view.gd")  # 流萤村博物馆（2026-11-13）
var insect_box_view = null  ## 打开着的虫箱内部（2026-11-12）
## 好感剧情演出（story_view.gd）：演出时出场的人站到 story_actors 的位置；换图、进屋、早上醒来后 story_check 置位，没有弹窗时问一次。
var story_view = null
var festival_view = null
var story_actors := {}
var story_check := false
var wedding_pending := ""
var honey_nodes = {}
var lamp_nodes = {}
var leaf_nodes = {}
var spot_nodes = {}
var singer_nodes = {}
var trap_nodes = {}
var errand_nodes = {}
var burnt_nodes = {}
var wind_nodes = {}
var machine_nodes = {}
var _machine_bases := {}
var _gh_machine_bases := {}
var _fruit_bases := {}
var _decor_art_tex = {} ## 院子里直接画的摆设图（路径 → 贴图）：留着引用，画完不被释放
var battle_overlay: Control
var battle_canvas
var battle_id = ""
var battle_finishing = false
var battle_speed = 1
## 斗虫播放快慢（用户 2026-11-01）：1 倍速放慢到原来的六成，可切 2、3 倍速；只改播放快慢，不改结果。
## 2026-11-12 用户定档位：×1 按 0.6 倍播放、×2 按 1.2 倍、×3 按 2.4 倍（对局拉长到一分钟左右后，嫌长的玩家加速）。
const BATTLE_PACE = 0.6
const BATTLE_SPEED_RATES = {1:0.6,2:1.2,3:2.4}
func battle_rate() -> float: return float(BATTLE_SPEED_RATES.get(battle_speed,BATTLE_PACE))
var battle_speed_buttons: Array = []
var show_gore = true
var battle_skip = false
var battle_end_timer = 0.0
var characters_by_id := {}
var local_characters := []
var characters = []:
	set(value):
		characters = value
		_index_characters()
var npc_refresh = 0.0
var fishing_overlay: Control
var fishing_canvas
var fishing_id = ""
var fishing_scene_kind = ""  # 这处水在钓鱼小游戏画面里用哪一版（World.fishing_scene_near）
var bobber: Node2D = null  # 抛竿后钓鱼在地图上的画面（fishing_view.gd：浮漂、鱼线、水花、主角钓鱼姿势）
var fishing_show: Node2D = null  # 钓完以后还在演的那段（鱼飞出水举过头顶、空钩甩回），演完自己释放
var fishing_finishing = false
## 钓起那一段（2026-11-15 钓鱼手感第四轮）：fish_finish 结算照旧马上做，全屏画面里演鱼跃出水、最高点停一下、被提起（fishing_screen.gd 的 start_catch_show），
## 演完、按键跳过（移动键以外的键、鼠标左键）或最多 CATCH_WAIT 秒后才关全屏画面淡出回地图（0.25 秒），再在地图上举鱼、弹结算卡。
const CATCH_WAIT := 1.25
var _catch_wait := {}
var _fish_teases := 0
var fishing_feel = null  # 这一竿的手感反馈（fishing_feel.gd），拉进小游戏时建、收竿时停
var _fish_ambient := false
var cleared = {}
var plots = {}
var state = {}
var started = false
var focused = true
var held_keys = {}
var stick_keys = {}
var mouse_target = false
var mouse_screen_position = Vector2.ZERO
var tool = 2
# 档案 §1 快捷栏: one row of 12 bag slots; Tab shows the next row. The held slot decides the tool.
var hotbar_row = 0
var hotbar_index = 2
var held_id = ""
## 快捷栏手上那件同步过没有（2026-11-16 用户试玩：开局选中的是空格时 held_id 也是空，原来直接返回，tool 停在默认的锄头，空手也画目标格框）
var _held_synced := false
var bag_pick = -1
var selected_crop = "turnip"
var selected_fertilizer = ""
var overview = false
var view_zoom = DEFAULT_ZOOM
var elapsed = 0.0
var message = Loc.t("ui.title.start_hint")
var message_time = 6.0
var message_box: VBoxContainer = null
var zoom_out_button: Button
var zoom_reset_button: Button
var zoom_in_button: Button
var grid_button: Button
var grid_enabled = false
var grid_overlay: Node2D
var grid_target: Node2D
var last_grid_cell_count = 0
var _grid_bounds = Rect2i()
var _grid_target_tile = Vector2i(-1,-1)
var modal: Control
var modal_body: VBoxContainer
var modal_scroll: ScrollContainer  ## 弹窗正文的滚动框；同一种窗口重画时保住滚到哪了
var modal_panel: Control  ## 弹窗的面板（_fit_modal_panel 每帧把它收回设计大小）
## 弹窗的说明文字（2026-11-08：和村民聊天时逐字出字用）。
var modal_text: Label
var modal_kind = ""
var insect_detail: Control  ## 虫子详情面板那一层（insect_detail.gd），盖在虫箱场景上，不占 modal
var cancel_action: Callable
var last_visible_plot_count = 0
var save_root = SAVE_ROOT
var pending_profile := {}  # 新建人物页填好的名字、性别、农场名，开场动画放完开局时用（2026-11-09）
var create_gender := "male"
var create_name_edit: LineEdit
var create_farm_edit: LineEdit
var create_preview: Control
var create_hint: Label
## 存档（用户 2026-11-08）：只在睡觉、累倒、昏倒结算时自动存；每局一个文件 farm_N.json，开新游戏不选存档位。
var current_save = ""
## 现实 1.5 秒走游戏 1 分钟（用户 2026-11-08 只留这一档，慢、快删了；会话时钟按 1 秒 1 分钟算，这里乘倍率）。
const TIME_RATE = 10.0/15.0
## 手账（用户 2026-11-08）：翻到哪一页、页里选中了哪一项，合上再打开还在原处。
var book_page = "bag"
var book_pick = ""
var book_left: VBoxContainer
var codex_kind = "fish"
# 档案 §1 wind: every 3 seconds outdoor walking speed is re-rolled to 65%-135% (presentation only).
var wind_factor = 1.0
var wind_timer = 0.0
var _old_display = {}
var _view_revision = -1
var _resume_guard = false

func _enter_tree() -> void:
	var window = get_window()
	_old_display = {"size":window.content_scale_size,"mode":window.content_scale_mode,"aspect":window.content_scale_aspect,"stretch":window.content_scale_stretch,"snap":get_viewport().snap_2d_transforms_to_pixel,"title":window.title}
	window.title = Loc.t("ui.title.name")  # 窗口标题用游戏名（2026-11-16 用户：“清透农场”已经不是了；“清透”只是代码里这套玩法的内部代号）
	window.content_scale_size = Vector2i(640,360)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	# 非 16:9 窗口（16:10、21:9）照星露谷多显示世界、不加黑边（2026-11-22 主管）：基准 640×360，按比例往宽或往高扩展；
	# 本子、窗口这些按 640×360 排的界面由 game_settings.fit_window 居中，顶栏、快捷栏这些贴边的照旧贴边。
	# 无界面跑测试时窗口是 64×64 的正方形，扩展会把视口撑成 640×640，测试都按 640×360 写：无界面照旧固定比例
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP if DisplayServer.get_name()=="headless" else Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
	get_viewport().snap_2d_transforms_to_pixel = true

func _exit_tree() -> void:
	for key in _fusion_handles: InsectDetail.InsectRig.memory_layouts.erase(key)
	_ui_warm_wait_all()
	if _old_display.is_empty(): return
	var window = get_window()
	window.title = _old_display.title
	window.content_scale_size = _old_display.size
	window.content_scale_mode = _old_display.mode
	window.content_scale_aspect = _old_display.aspect
	window.content_scale_stretch = _old_display.stretch
	get_viewport().snap_2d_transforms_to_pixel = _old_display.snap

func _ready() -> void:
	InsectLook.listen(_on_insect_look)  # 换画风时马上重画（2026-11-12 虫子可爱版）
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var art_result = art.load_default()
	_art_loaded = art_result.get("ok",false)
	if not _art_loaded: push_warning("art variants unavailable: "+str(art_result.get("errors",[])))
	font = UiSkin.body_font()
	# 悬停提示统一换成手账小纸片（2026-11-16 主管）：引擎自带的黑条藏起来，纸片层每帧看鼠标指着谁
	PaperTip.hide_default(get_tree().root)
	paper_tip = PaperTip.new()
	add_child(paper_tip)
	paper_tip.setup(self)
	var configured = session.configure_map("clear_farm")
	if not configured.get("ok",false): push_error(str(configured))
	session.autosave_path = _new_save_path()
	_load_settings()
	_load_atlas()
	layer = Node2D.new()
	layer.y_sort_enabled = true
	add_child(layer)
	emote_layer = Node2D.new()
	emote_layer.name = "EmoteLayer"
	emote_layer.z_index = 100
	emote_layer.draw.connect(_draw_emotes)
	add_child(emote_layer)
	for id in World.AREAS:
		if World.AREAS[id].get("tile",false):
			_build_tile_map(id)
			continue
		var view: Node2D = HomeOverlay.new() if id in ["home", HOME_UPSTAIRS] else AreaView.new()
		view.name = "Area_"+id
		layer.add_child(view)
		view.build(id,font)
		view.visible = false
		area_roots[id] = view
		if id in ["home", HOME_UPSTAIRS]:
			bedroom_door_views[id] = view.door_views()
	# 2026-11-05 起农场是图块版地图（tools/art/farm_tilemap/farm_map.tscn）：farm_root 是它的摆设层，作物画在作物画布上。
	farm_root = area_roots[World.FARM]
	build_parent = farm_root
	crop_canvas = Node2D.new()
	crop_canvas.name = "Crops"
	var crop_mat = ShaderMaterial.new()
	crop_mat.shader = preload("res://tools/art/map_format/crop_sway.gdshader")
	crop_canvas.material = crop_mat  # 作物随风轻摆、人走过让开（2026-11-13）
	crop_canvas.draw.connect(_draw_crops)
	var farm_map: Node = tile_maps[World.FARM]
	farm_map.add_child(crop_canvas)
	farm_map.move_child(crop_canvas,farm_map.get_node("墙身").get_index())
	crop_target = Node2D.new()
	crop_target.name = "CropTarget"
	crop_target.draw.connect(_draw_crop_target)
	farm_map.add_child(crop_target)
	farm_map.move_child(crop_target,farm_map.get_node("墙身").get_index())
	if tile_maps.has("greenhouse"):
		var gh: Node = tile_maps["greenhouse"]
		greenhouse_canvas = Node2D.new()
		greenhouse_canvas.name = "Crops"
		greenhouse_canvas.draw.connect(_draw_greenhouse_crops)
		gh.add_child(greenhouse_canvas)
		if gh.has_node("墙身"): gh.move_child(greenhouse_canvas,gh.get_node("墙身").get_index())
		greenhouse_target = Node2D.new()
		greenhouse_target.name = "CropTarget"
		greenhouse_target.draw.connect(_draw_greenhouse_target)
		gh.add_child(greenhouse_target)
		gh.move_child(greenhouse_target,greenhouse_canvas.get_index()+1)
	for id in World.BARNS:
		if not tile_maps.has(id): continue
		var node = Node2D.new()
		node.name = "BarnAnimals"
		node.z_index = 1
		node.draw.connect(_draw_barn.bind(id))
		area_roots[id].add_child(node)
		barn_nodes[id] = node
	_build_exit_signs()
	# 新农场开局的杂物（2026-11-12 用户确认）：杂草、草丛、树枝、小石头、树苗、树桩、倒木、几棵小树（runtime/clear_farm_map.gd 的 use_farm_debris）
	if Map.objects().is_empty(): Map.use_farm_debris(true)  # 测试先放回旧障碍物时不换
	objects = Map.objects()
	for tile in objects:
		if objects[tile].has("main"): continue  # 占好几格的（大树桩 2×2）只在左下角那格画一张
		var obj_art := str(objects[tile].get("art", ""))
		# 开局的树枝原来用的是一小块木头的临时图（twig.png，像倒木），2026-11-14 换成和每天补的树枝同一套小树杈图；按格子挑，不动生成农场的随机数
		# 没记图的按总表的图（约定的新图到了就用新图，例如大树桩 big_stump），按格子挑；树另按野树的图
		if obj_art == "" and not Map.TREE_KINDS.has(str(objects[tile].kind)):
			var arts: Array = WorldObjects.art(str(objects[tile].kind), catalog.assets)
			if not arts.is_empty(): obj_art = str(arts[posmod(tile.x + tile.y, arts.size())])
		# 开局的大倒木一律画橡木倒木图（standard_v1/log_sawtooth_oak[_季节]）。2026-11-15 曾按格子挑橡、枫、杉三种，
		# 2026-11-16 用户试玩看到一截灰褐带叶、一截橙色带松针，问“有什么区别”——规则完全一样，统一成一种，免得以为是两样东西
		if str(objects[tile].kind) == "log" and catalog.assets.has("log_sawtooth_oak"): obj_art = "log_sawtooth_oak"
		# 占 2×2 的画在四格中间（图的锚点在底边正中）：左下角那格的右下角
		var size: Array = WorldObjects.row(str(objects[tile].kind)).get("size", [1, 1])
		var foot: Vector2 = Map.tile_center(tile) + (Vector2(8, 8) if int(size[0]) > 1 else Vector2.ZERO)
		obstacle_props[tile] = _make_prop(objects[tile].kind, foot, obj_art)
		if str(objects[tile].kind) == "sapling":  # 树苗按格子挑一种野树，画它当季的小苗图（2026-11-15）
			obstacle_props[tile].set_meta("sapling_species", _farm_sapling_species(tile))
			_apply_farm_sapling_art(obstacle_props[tile])
		elif str(objects[tile].kind) == "tree_stump":  # 开局的树桩按格子挑橡、枫、杉的树桩图（2026-11-15）
			obstacle_props[tile].set_meta("stump_species", _farm_stump_species(tile))
			_apply_farm_stump_art(obstacle_props[tile])
		elif not Map.TREE_KINDS.has(str(objects[tile].kind)):
			_apply_farm_weed_art(obstacle_props[tile])  # 倒木、石头、树枝……按季节换（冬天版、倒木四季）
	_build_sites()
	_build_farmstead()
	for id in Map.CAPTURE_SPOTS:
		if Map.capture_retired(id): continue
		var marker = Node2D.new()
		marker.name = "Capture_"+id
		marker.position = Map.capture_spot(id)
		marker.draw.connect(_draw_capture.bind(marker,id))
		area_roots[Map.capture_area(id)].add_child(marker)
		capture_nodes[id] = marker
	var greenhouse = Node2D.new()
	greenhouse.name = "Greenhouse"
	greenhouse.position = Map.tile_center(Map.GREENHOUSE_RECT.position + Vector2i(Map.GREENHOUSE_RECT.size.x / 2, 0)) - Vector2(0, Map.TILE)
	# 温室本身画在农场图块版地图里（tools/art/farm_tilemap/），这个节点只留给交互和测试定位。
	area_roots[World.FARM].add_child(greenhouse)
	var board = Node2D.new()
	board.name = "OrderBoard"
	board.position = Vector2(Map.ORDER_BOARD.position[0],Map.ORDER_BOARD.position[1])
	# 图块版地图上告示板本来就画在地图里，不再画占位。
	if not tile_maps.has(Map.ORDER_BOARD.area): board.draw.connect(_draw_order_board.bind(board))
	area_roots[Map.ORDER_BOARD.area].add_child(board)
	for id in Map.FORAGE_SPOTS:
		var marker = Node2D.new()
		marker.name = "Forage_"+id
		marker.position = Map.forage_spot(id)
		marker.draw.connect(_draw_forage.bind(marker,id))
		area_roots[Map.forage_area(id)].add_child(marker)
		forage_nodes[id] = marker
	for id in Map.STONE_SPOTS:
		var stone = Node2D.new()
		stone.name = "Stone_"+id
		stone.position = Map.stone_spot(id)
		stone.draw.connect(_draw_stone.bind(stone,id))
		area_roots[Map.stone_area(id)].add_child(stone)
		stone_nodes[id] = stone
	for id in Map.BUSH_SPOTS:
		var clump = Node2D.new()
		clump.name = "Bush_"+id
		clump.position = Map.bush_spot(id)
		clump.draw.connect(_draw_bush.bind(clump,id))
		area_roots[Map.bush_area(id)].add_child(clump)
		bush_nodes[id] = clump
	for id in Map.PUDDLE_SPOTS:
		if not area_roots.has(Map.puddle_area(id)): continue
		var puddle = Node2D.new()
		puddle.name = "Puddle_"+id.replace("|","_")
		puddle.position = Map.puddle_spot(id)
		puddle.draw.connect(_draw_puddle.bind(puddle,id))
		area_roots[Map.puddle_area(id)].add_child(puddle)
		puddle_nodes[id] = puddle
	build_parent = layer
	player = _make_prop("farmer",Map.SPAWN)
	player.action_hit.connect(_on_hero_hit)
	player.action_event.connect(_on_hero_event)
	pet_node = Node2D.new()
	pet_node.name = "PetFollower"
	pet_node.visible = false
	pet_node.draw.connect(_draw_pet_follower)
	layer.add_child(pet_node)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	tint = CanvasModulate.new()
	tint.add_to_group("day_tint")  # 地图上的灯（house_fx.gd）看它判断是不是夜里
	add_child(tint)
	# Planning overlay stays above scenery and outside the day/night tint.
	var planning_canvas = CanvasLayer.new()
	planning_canvas.layer = 1
	add_child(planning_canvas)
	grid_overlay = Node2D.new()
	grid_overlay.draw.connect(_draw_grid)
	planning_canvas.add_child(grid_overlay)
	grid_target = Node2D.new()
	grid_target.draw.connect(_draw_grid_target)
	planning_canvas.add_child(grid_target)
	canvas = CanvasLayer.new()
	canvas.layer = 2
	add_child(canvas)
	# 天气画面在地图上面、界面下面（2026-11-08）。
	weather_fx = WeatherFx.new()
	weather_fx.flash_scale = 0.12 if settings.get_value("reduce_flash") else 1.0
	canvas.add_child(weather_fx)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	canvas.add_child(hud)
	# 固定边框、变化数值、临时/附近提示分别缓存绘制命令；按钮仍在最上层。
	hud_values = Control.new()
	hud_hint = Control.new()
	for surface in [hud_values,hud_hint]:
		surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(surface)
	hud_values.draw.connect(_draw_hud_values)
	hud_hint.draw.connect(_draw_hud_hint)
	_build_controls()
	_update_camera()
	show_start_menu()

func _load_atlas() -> void:
	for kind in HEIGHTS:
		if catalog.assets.has(kind): textures[kind] = catalog.texture(kind)

var _grass_mat: ShaderMaterial
func _grass_sway_mat() -> ShaderMaterial:
	if _grass_mat==null:
		_grass_mat = ShaderMaterial.new()
		_grass_mat.shader = preload("res://tools/art/map_format/grass_sway.gdshader")
	return _grass_mat

func _make_prop(kind: String, pos: Vector2, variant: String="") -> Node2D:
	var prop = Prop.new()
	var visual_id = variant if not variant.is_empty() else kind
	prop.kind = kind
	prop.texture = catalog.texture(visual_id)
	if kind in ["weeds","grass","tallgrass"]: prop.material = _grass_sway_mat()  # 杂草、高草随风轻摆、人走过让开（2026-11-13）
	prop.height = 0.0 if prop.texture==null else prop.texture.get_height()/4.0
	prop.anchor = catalog.anchor(visual_id)
	prop.set_meta("asset_id",visual_id)
	_scale_small_prop(prop)
	if FARM_TREE_ART.has(kind) and variant.is_empty(): _apply_farm_tree_art(prop)
	prop.position = pos.round()
	build_parent.add_child(prop)
	return prop

## 图块版地图（tools/art/map_format/，地图格式见 docs/systems/地图格式.md）：实例化场景，挂到总层下；人、村民、标记放进它的摆设层。
## 整张图人能站的格（1 = 玩家能走或村民专用格），给地图合批用（map_root.batch_reach）。
func _reach_grid(id: String) -> PackedByteArray:
	var f: Dictionary = TileMaps.facts(id)
	var size: Vector2i = f.size
	var out := PackedByteArray()
	out.resize(size.x * size.y)
	var blocked: PackedByteArray = f.blocked
	for i in out.size(): out[i] = 1 if blocked[i] == 0 else 0
	for c in VillagerRoutes.villager_only(id):
		if c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y: out[c.y * size.x + c.x] = 1
	return out

func _build_tile_map(id: String) -> void:
	var map = load(TileMaps.MAPS[id].scene).instantiate()
	Seats.prime(id, map)
	map.name = "Tile_"+id
	# 2026-11-13 卡顿修复：开机时就让每张图“显示但全透明”，加载时把绘制块一次拼好（约多 1 秒），之后第一次进哪张图都不用现拼（见 _apply_area）。
	map.visible = true
	map.modulate.a = 0.0
	map.process_mode = Node.PROCESS_MODE_DISABLED
	# 走不到的林子、灌木、小草加载时合批（2026-11-22，节点数预算；docs/systems/地图格式.md）：玩家和村民能站的格旁边的不合
	if not map.indoor: map.batch_reach = func() -> PackedByteArray: return _reach_grid(id)
	layer.add_child(map)
	tile_maps[id] = map
	area_roots[id] = map.get_node("摆设")
	if id==TOWER_BOARD.area: _place_tower_board(map)
	if id==Map.ORDER_BOARD.area: _hook_order_board(map)
	if id=="bus_stop": _hook_village_sign(map)
	if not map.indoor:
		var amb = MapAmbience.new()
		amb.name = "动静"
		amb.tags = World.map_tags(id)  # 按地图标签放鸟（2026-11-15：麻雀只在村子、农场、田野、牧场，洞里、海边不放）
		amb.window_lights.characters = func(): return characters_by_id
		map.add_child(amb)
	elif _villager_room(id):   # 村民屋里夜里的灯（2026-11-17）：天黑亮灯、按住户作息熄灯、店打烊关店里的灯，门口楼梯留小夜灯
		var rl = RoomLights.new()
		rl.name = "屋里的灯"
		rl.room_id = id
		map.add_child(rl)
	if id==MainStory.RUIN_AREA: _build_ruin_art(map)  # 惊蛰宫修好后的建筑图（2026-11-11）
	if map.indoor:  # 室内按房间遮黑（2026-11-22 用户定，照星露谷）：主角所在房间以外、地图外都画纯黑，镜头框住当前房间
		var mask = RoomMask.new()
		mask.name = "房间遮黑"
		mask.z_index = 4000
		if mask.setup(map, TileMaps.facts(id).size):
			map.add_child(mask)
			room_masks[id] = mask
		else:
			mask.free()
	_split_seat_combos(id,map)
	_build_bedroom_doors(id,map)
	tile_occluders[id] = []
	decor_tree_cells[id] = _decor_tree_cells(map)
	for o in map.get_node("摆设").get_children():
		# 能砍的树按图里的树根摆（2026-11-15 打击感返工：场景里的偏移没跟着换过的新图改，树根比树桩低 15～30 单位）
		if o.get_script()==MapObject and o.fade_rect.size!=Vector2.ZERO:
			var fade := [o,Rect2(o.position+o.fade_rect.position,o.fade_rect.size)]
			tile_occluders[id].append(fade)
			if str(o.item_id).begins_with("wild_tree_"): o.set_meta("wild_fade_entry",fade)

## 装饰树（背景规则表里类别是“装饰树”“林子”的，不能砍）树干挡住的格：拿斧头砍到这些格冒一句“不能砍”、不扣体力（2026-11-23 用户：
## 能砍的树和装饰树要一眼分得出；星露谷镇上的树砍了也没反应）。只看摆设层直接挂的东西，挡路格照规则表算（同 map_root 的挡路）。
var decor_tree_cells := {}
func _decor_tree_cells(map: Node) -> Dictionary:
	var out := {}
	for o in map.get_node("摆设").get_children():
		if not (o is Sprite2D) or o.texture == null: continue
		var kind := MapRules.kind_for(o.texture.resource_path, String(o.name))
		if kind == "" or not str(MapRules.kind(kind).get("node", "")) in ["装饰树", "林子"]: continue
		var cells: Array = o.block_cells() if o.get_script() == MapObject and o.has_method("block_cells") and not o.block_cells().is_empty() 			else MapRules.cells(kind, o.position, o.scale, o.flip_h, Vector2(o.texture.get_width(), o.texture.get_height()))
		for c in cells: out[c] = true
	return out

## 人、宠物、村民在图块版地图和主角家新场景上放进当前地图的摆设层，在别的地图放回总层。
func _area_holder(id: String) -> Node2D:
	if id in ["home", HOME_UPSTAIRS] and area_roots.has(id) and area_roots[id].get("active_objects") != null:
		return area_roots[id].active_objects
	return area_roots[id] if tile_maps.has(id) else layer

func _hold(node: Node2D, id: String) -> void:
	var holder = _area_holder(id)
	if node.get_parent()!=holder: node.reparent(holder,false)

## 村民卧室的门（2026-11-16）：按门表在室内图的摆设层里放门（front 站在门洞最下面那条后墙线上，side 站在竖墙那格的下沿）。
func _build_bedroom_doors(id: String, map: Node) -> void:
	var list = []
	for door in BedroomDoors.doors(id) + BedroomDoors.free_doors(id):   # 卧室以外的房门同一套画面，谁都能进（2026-11-19）
		var node = BedroomDoorView.new()
		node.name = "卧室门_%s_%d_%d" % [str(door.key),int(door.cells[0][0]),int(door.cells[0][1])]
		node.face = str(door.face)
		node.display_size = map.get_meta("door_" + node.face, Vector2.ZERO)
		node.style = str(door.get("style","shoji"))
		node.wall = str(door.get("wall",""))
		var decor: Dictionary = BedroomDoors.door_decor(id, door) if door.has("owners") else {}
		node.decor_path = str(decor.get("texture", ""))
		node.decor_mount = str(decor.get("mount", "panel"))
		var r = BedroomDoors.door_rect(door)
		node.position = Vector2(r.get_center().x,r.end.y)
		map.get_node("摆设").add_child(node)
		list.append([node,door])
	if not list.is_empty(): bedroom_door_views[id] = list

## 门口有人要过就开（主角进得去才开；村民不论谁都开，别家的村民日程本来不进别人卧室）；人走了停一下再关，开关有声音。
func _update_bedroom_doors(delta: float) -> void:
	var list = bedroom_door_views.get(area,[])
	if list.is_empty(): return
	var holder = _area_holder(area)
	var audio = _audio()
	for pair in list:
		var node = pair[0]
		var near: Rect2 = BedroomDoors.door_rect(pair[1]).grow(10.0)
		var cell0 = Vector2i(int(pair[1].cells[0][0]),int(pair[1].cells[0][1]))
		var want = near.has_point(player.position) and session.bedroom_door_locked(area,Map.tile_center(cell0),player.position).is_empty()
		if not want and holder!=null:
			for id in npc_nodes:
				var n = npc_nodes[id]
				if n.get_parent()==holder and n.visible and near.has_point(n.position): want = true; break
		var change = node.step(delta,want)
		if change!="" and audio!=null and player.position.distance_to(node.position)<96.0:
			audio.sfx("door_open" if change=="opened" else "door_close",-12.0)

## 往进不去的卧室门那边走：门晃一下，说一句“××的房间，不太方便进去。”（离开再回来才再说）。
func _bedroom_door_hint() -> void:
	if not bedroom_door_views.has(area): return
	var door = session.bedroom_door_locked(area,player.position+player.facing.normalized()*10.0,player.position)
	if door.is_empty():
		bedroom_door_near = ""
		return
	var key = "%s|%s|%s" % [area,str(door.key),str(door.cells[0])]
	if key==bedroom_door_near: return
	bedroom_door_near = key
	for pair in bedroom_door_views[area]:
		if pair[1]==door: pair[0].push_locked()
	tell(_bedroom_locked_text(door))
	var audio = _audio()
	if audio!=null: audio.sfx("door_knock",-14.0)

func _bedroom_locked_text(door: Dictionary) -> String:
	return Loc.t("world.bedroom.locked",{"who":BedroomDoors.owner_text(door,func(id): return session.Village.name_of(id))})

## 图块版地图上人走到树、会挡人的摆设后面时，它淡到 0.55（同 map_play.gd）。
func _update_tile_occlusion(delta: float) -> void:
	var body = Rect2(player.position-Vector2(6,28),Vector2(12,28))
	for o in tile_occluders.get(area,[]):
		var target = 0.55 if (o[1] as Rect2).intersects(body) and player.position.y<o[0].position.y else 1.0
		o[0].modulate.a = move_toward(o[0].modulate.a,target,delta*3.0)

func _build_sites() -> void:
	# Pixel-block placeholders until the site art is drawn to the art standard.
	# The shipping site already uses the landscape's shipping_box art.
	for id in Map.SITES:
		if id=="shipping_bin": continue
		if not World.AREAS.has(str(Map.SITES[id].area)) or not area_roots.has(Map.SITES[id].area): continue # 区域还没建（斗虫塔的室内图没合进来时）
		var marker = Node2D.new()
		marker.name = "Site_"+id
		marker.position = _site_position(id)
		# 正式地图上的店铺就是建筑本身，不再画摊位色块（节点保留给交互与测试定位）；图块版地图同样。
		if not World.AREAS[Map.SITES[id].area].has("layout") and not tile_maps.has(Map.SITES[id].area) and not str(id).begins_with("tower_"): marker.draw.connect(_draw_site.bind(marker,id))
		area_roots[Map.SITES[id].area].add_child(marker)

func _build_farmstead() -> void:
	# Orchard sites and animal pen: pixel-block placeholders driven by session state.
	for plot in Map.ORCHARD_TILES: _add_orchard_node(plot)
	_build_farmstead_rest()

## 一个果树位的画面节点（树脚在格子中心往下 6）。六个默认果树位开局就有；2026-11-15 起种在别的格的果树由 _sync_fruit_nodes 随种随加。
func _add_orchard_node(plot: String) -> void:
	var node = Node2D.new()
	node.name = "Orchard_"+plot.replace(":","_")
	node.position = Map.orchard_center(plot)+Vector2(0,6)
	node.draw.connect(_draw_orchard.bind(node,plot))
	farm_root.add_child(node)
	orchard_nodes[plot] = node

## 种在别的格的果树（2026-11-15 照星露谷：农场空地都能种）：有树的格加节点，树砍掉了就去掉（六个默认果树位一直留着）。
func _sync_fruit_nodes() -> void:
	if farm_root==null: return
	var planted := {}
	_fruit_bases.clear()
	for tree in state.get("trees",[]):
		var plot := str(tree.plot)
		planted[plot] = true
		var grown := float(tree.growth)/maxf(1.0,float(tree.growth_days))
		var tex := CreatureArt.tree_texture(str(tree.species),grown,_art_season())
		if tex == null: continue
		var size := Vector2(Ruler.bounds(tex).size) * CreatureArt.tree_pixel_scale(tex,grown)
		var trunk := Vector2(minf(16,size.x*0.32), minf(10,size.y*0.22))
		var foot: Vector2 = Map.orchard_center(plot)+Vector2(0,6)
		_fruit_bases[Map.fruit_tile(plot)] = Rect2(foot-Vector2(trunk.x*0.5,trunk.y),trunk)
	for plot in state.get("fruit_stumps",{}):
		var stump: Texture2D = CreatureArt.stump_texture(str(state.fruit_stumps[plot].species))
		if stump == null: continue
		var size := Vector2(Ruler.bounds(stump).size)*Ruler.texture_scale(stump,"fruit_stump")
		var foot: Vector2 = Map.orchard_center(str(plot))+Vector2(0,6)
		_fruit_bases[Map.fruit_tile(str(plot))] = Rect2(foot-Vector2(size.x*0.5,size.y*0.6),Vector2(size.x,size.y*0.6))
	for plot in planted:
		if not orchard_nodes.has(plot) and Map.valid_fruit_plot(plot): _add_orchard_node(plot)
	for plot in orchard_nodes.keys():
		if Map.ORCHARD_TILES.has(plot) or planted.has(plot): continue
		if is_instance_valid(orchard_nodes[plot]): orchard_nodes[plot].queue_free()
		orchard_nodes.erase(plot)

## 农场上这一格的果树（视图里的那一项），没有为空。
func _fruit_tree_at(tile: Vector2i) -> Dictionary:
	return _tree_on(Map.fruit_plot_at(tile))

## 拿着的是不是果树苗：是就返回果树编号（Config.orchard 的键，如 peach），不是为 ""。
func _fruit_species(item_id: String) -> String:
	if not item_id.ends_with("_sapling"): return ""
	var species := item_id.trim_suffix("_sapling")
	return species if GameConfig.orchard().has(species) else ""

## 拿着果树苗或野树种子对着农场空地按使用键：种在面前那一格（2026-11-15 照星露谷，能不能种由会话判：
## 果树要这一格空着、四周两格内没有别的树、周围一圈八格都空；野树种子只要这一格空着）。
func _plant_tree_here(tile: Vector2i, kind: String) -> Dictionary:
	if not _within_reach(tile):
		tell(Loc.t("ui.use.too_far"))
		return {"ok":false,"error":"out_of_reach"}
	# 名字先取好：种下最后一颗以后手里就空了（held_id 跟着清掉）
	var seed_id = str(held_id); var seed_name = _item_name(seed_id)
	if kind=="fruit":
		var species := _fruit_species(seed_id)
		var done = _command("tree_plant",{"plot_id":Map.fruit_plot_at(tile),"species":species})
		if done.get("ok",false): tell(Loc.t("ui.tree.plant_orchard", {"seed": seed_name, "days": int(GameConfig.orchard().get(species,{}).get("growth_days",28))}))
		return done
	var tree_name = str(Map.WILD_SPECIES.get(Map.seed_species(seed_id),{}).get("name",""))
	var planted = _command("wild_plant",{"tree_key":"%s|%s" % [World.FARM,Map.plot_id(tile)],"item_id":seed_id})
	if planted.get("ok",false): tell(Loc.t("ui.tree.plant_wild", {"seed": seed_name, "tree": tree_name}))
	return planted

func _build_farmstead_rest() -> void:
	var temple = Node2D.new()
	temple.name = "TempleRuins"
	temple.position = Vector2(Map.TEMPLE_SITE.position[0],Map.TEMPLE_SITE.position[1])
	# 正式地图上遗址入口就是手绘的祭坛，不再画占位石门，只写“惊蛰宫遗址 n/11”（节点保留给交互与测试定位）。
	temple.draw.connect(_draw_temple.bind(temple))
	area_roots[Map.TEMPLE_SITE.area].add_child(temple)
	pen_node = Node2D.new()
	pen_node.name = "AnimalPen"
	var rect = Map.pen_rect()
	pen_node.position = Vector2(rect.position.x,rect.end.y)
	pen_node.draw.connect(_draw_pen)
	farm_root.add_child(pen_node)

func _draw_temple(node: Node2D) -> void:
	# Placeholder stone gateway; it turns warm once the mountain gate is restored.
	var restored = state.get("progression",{}).get("regions",[]).filter(func(r): return r.restored).size()
	# 2026-11-11：图块版正式地图（御岳）上祭坛是手绘的，原来条件判断漏了图块地图，灰色占位石门一直压在祭坛画上。
	if not World.AREAS[Map.TEMPLE_SITE.area].get("tile",false):
		var stone = Color("8d8a80") if restored==0 else Color("c9a46a")
		node.draw_rect(Rect2(-16,-26,5,26),stone)
		node.draw_rect(Rect2(11,-26,5,26),stone)
		node.draw_rect(Rect2(-20,-31,40,6),stone.darkened(0.2))
	var title = Loc.t("ui.temple.sign_title", {"n": restored})
	var width = font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,7).x
	node.draw_string_outline(font,Vector2(-width/2,-35),title,HORIZONTAL_ALIGNMENT_LEFT,-1,7,3,TAG_OUTLINE)
	node.draw_string(font,Vector2(-width/2,-35),title,HORIZONTAL_ALIGNMENT_LEFT,-1,7,Color("fff2cc"))

func show_temple() -> void:
	_new_modal(Loc.t("ui.temple.title"),Loc.t("ui.temple.desc"),"temple",_close_modal,null,true)
	var main = session.main_story_status()
	var mine = session.mine_status()
	PopupView.temple(self,main,mine,session.unlock_status())
	if mine.get("open",false):
		for altar in state.get("altars",[]):
			modal_body.add_child(PopupView.altar(self,altar))
	# 爷爷的笔记、奶奶的日记、线索、石刻旧记都收在图鉴·文书·旧记（主管 2026-11-12 拍板），这里只留一个入口。
	var all_lore: Array = main.get("lore",[]) if not main.is_empty() else []
	if not all_lore.is_empty(): modal_body.add_child(PopupView.action(self,UiSkin.tex("icon_codex"),Loc.t("ui.journal.lore_open",{"n":all_lore.size()}),_open_lore_book,true,str(all_lore.size())))

func show_festival() -> void:
	var fest = session.festival_status()
	if fest.is_empty() or not fest.has("name"): return  # 不是节日（2026-11-15 界面检查 UI-05：原来报脚本错误）
	if str(fest.get("festival_id",""))==MainStory.JOINT:
		PopupView.open(self,str(fest.name),Loc.t("ui.festival.joint_desc"),"festival",_close_modal)
		modal_body.add_child(PopupView.badge(self,"icon_social",modal_text.text,"",44.0))
		var guest = _nearby_npc()
		if guest!="":
			_festival_person(guest)
		return
	var cutoff = int(fest.get("cutoff",-1))
	var cutoff_text = Loc.t("ui.festival.cutoff", {"time": "%d:%02d" % [cutoff/60,cutoff%60]}) if cutoff>=0 else ""
	PopupView.open(self,str(fest.name),Loc.t("ui.festival.desc", {"reward": fest.reward, "from": "%d:%02d" % [int(fest.from)/60,int(fest.from)%60], "to": "%d:%02d" % [int(fest.to)/60,int(fest.to)%60], "cutoff": cutoff_text}),"festival",_close_modal)
	var hours = "%d:%02d – %d:%02d" % [int(fest.from)/60,int(fest.from)%60,int(fest.to)/60,int(fest.to)%60]
	modal_body.add_child(PopupView.badge(self,PopupView.ClockArt,modal_text.text,hours))
	if cutoff>=0: modal_body.add_child(PopupView.badge(self,"ur_slot_locked",cutoff_text,"%d:%02d" % [cutoff/60,cutoff%60]))
	var host = _nearby_npc()
	if host!="":
		_festival_person(host)
	_festival_year_rows(fest)
	var game = FestivalGames.game_of(str(fest.get("festival_id","")))
	# 丰收祭、冬展只看了展台的（2026-11-11）算参加过，但还没交展品，截止前照样能参展。
	var exhibit = "harvest" if str(fest.get("id",""))=="harvest" else game
	var looked_only = fest.joined and exhibit in FestivalGames.EXHIBIT_GAMES and not fest.get("record",{}).has("item_id")
	if fest.joined and game not in ["stamps","prayer","fireworks"] and not looked_only:
		modal_body.add_child(PopupView.badge(self,"ur_stamp_done",Loc.t("ui.festival.already_joined", {"summary": _festival_summary(fest)})))
		# 撤回展品（2026-11-10 照原件）：报名截止前能撤回换一次；交了到散场这一份锁定。
		if fest.get("withdraw",false) and fest.open: modal_body.add_child(PopupView.button(self,"ur_ic_back",Loc.t("ui.festival.withdraw_exhibit"),_withdraw_exhibit))
		elif fest.open and fest.get("record",{}).has("item_id"): modal_body.add_child(PopupView.badge(self,"ur_slot_locked",Loc.t("ui.festival.exhibit_locked")))
		return
	if not fest.open:
		modal_body.add_child(PopupView.badge(self,"ur_slot_locked",Loc.t("ui.festival.cannot_join_now")))
		return
	if exhibit in FestivalGames.EXHIBIT_GAMES: _festival_look_row(fest,exhibit)
	if game!="stamps" and not fest.get("registration_open",true) and fest.id!="bug_cup":  # 盖章赛报名单独走；斗虫大会截止后仍可观赛（11-18 两边合并）
		modal_body.add_child(PopupView.badge(self,"ur_slot_locked",Loc.t("ui.festival.registration_closed")))
		return
	if game!="":
		_festival_game_menu(fest,game)
		return
	if fest.id=="bug_cup":
		# 赛制照原件（用户 2026-11-09 确认）：8 人签、三轮单败、每人 3 只；赛前不显示对手。
		# 2026-11-11 修：原来读旧训练师表，写成“对手共 7 只，连赢到底得 2500 G”；打完名次出来后不再给上场按钮。
		var cup_info: Dictionary = fest.get("cup",{})
		var prize = func(place: int) -> int: return int(DojoRules.CUP_PRIZES.get(place,{}).get("money",0))
		modal_body.add_child(PopupView.badge(self,PopupView.DuelArt,Loc.t("ui.festival.cup_rules", {"team": DojoRules.CUP_TEAM, "p1": prize.call(1), "p2": prize.call(2), "p3": prize.call(3)}),str(DojoRules.CUP_TEAM),35.0))
		var prizes = PopupView.flow()
		for place in [1,2,3]: prizes.add_child(PopupView.badge(self,"icon_coin",modal_body.get_child(-1).tooltip_text,"%d · %d" % [place,prize.call(place)]))
		modal_body.add_child(prizes)
		if not cup_info.get("done",false) and int(cup_info.get("placing",0))==0:
			if fest.get("registration_open",true):
				modal_body.add_child(PopupView.button(self,PopupView.DuelArt,Loc.t("ui.festival.cup_enter"),start_match.bind("cup")))
			else:
				modal_body.add_child(PopupView.badge(self,"ur_slot_locked",Loc.t("ui.festival.registration_closed")))
			if cup_info.get("can_spectate",false):
				modal_body.add_child(PopupView.button(self,"ur_act_watch",Loc.t("ui.festival.cup_spectate"),_confirm_cup_spectate))
		# 今年的名次和观赛（2026-11-10）：看这一轮别人那场的头阵一局，只看不结算；第一次看完记纪念页。
		if int(cup_info.get("placing",0))>0: modal_body.add_child(PopupView.badge(self,STAMP_MEDALS.get(int(cup_info.get("placing",0)),"icon_achievements"),Loc.t("ui.festival.cup_placing", {"place": Loc.t("ui.festival.cup_place." + str(int(cup_info.placing))) if CUP_PLACE_TEXT.has(int(cup_info.placing)) else Loc.t("ui.festival.cup_place.5")}),str(int(cup_info.placing))))
		var bouts: Array = cup_info.get("watch",[])
		if not bouts.is_empty(): modal_body.add_child(PopupView.badge(self,"ur_act_watch",Loc.t("ui.festival.cup_watch_desc", {"host": str(cup_info.get("watch_host",""))})))
		for i in bouts.size(): modal_body.add_child(PopupView.button(self,"ur_act_watch",Loc.t("ui.festival.cup_watch_bout", {"round": int(bouts[i].round), "a": str(bouts[i].a), "b": str(bouts[i].b)}),watch_cup_bout.bind(i),true,str(int(bouts[i].round))))
		return
	if fest.id=="harvest":
		_harvest_exhibit_menu()
		return
	modal_body.add_child(PopupView.badge(self,"icon_social",Loc.t("ui.festival.everyone_here")))

func _confirm_cup_spectate() -> void:
	_confirm(Loc.t("ui.festival.cup_spectate"),Loc.t("ui.festival.cup_spectate_confirm"),_cup_spectate,show_festival)

func _cup_spectate() -> void:
	_command("festival_point",{"point":"cup_spectate","choice":0})
	show_festival()

## 丰收祭参展：背包里每件作物一个按钮；没有作物时说要带什么（2026-11-11 检查：原来按窗口里有没有别的东西判断，
## 主持的话、说话按钮一在，这句就不出，空手来的人看不到任何说明）。
func _harvest_exhibit_menu() -> void:
	var crops = false
	for item in state.get("inventory",[]):
		if not GameConfig.crops().has(str(item.id)): continue
		crops = true
		modal_body.add_child(PopupView.item_button(self,str(item.id),int(item.quality),Loc.t("ui.festival.exhibit_item_q" if int(item.quality)>0 else "ui.festival.exhibit_item", {"name": item.name, "quality": Loc.t("ui.quality." + str(clampi(int(item.quality),0,3)))}),_join_festival.bind(str(item.id),int(item.quality))))
	if not crops: modal_body.add_child(PopupView.badge(self,"ur_ic_sprout",Loc.t("ui.festival.harvest_empty_hint")))

const HARVEST_EMPTY_HINT = "背包里没有作物，参展要带一件作物来（自己种的、这一季收的分高）。没有展品也可以看看展台，一样留一页纪念。"

## 只看展台、不参展（2026-11-11 主管定，照原件）：丰收祭“看看展台”、冬展“看演示”，记纪念页、算参加过，不评分。
func _festival_look_row(fest: Dictionary, exhibit: String) -> void:
	if fest.get("looked",false):
		modal_body.add_child(PopupView.badge(self,"ur_stamp_done",Loc.t("ui.festival.looked_harvest" if exhibit=="harvest" else "ui.festival.looked_craft")))
		return
	modal_body.add_child(PopupView.button(self,"ur_booth",Loc.t("ui.festival.look_harvest" if exhibit=="harvest" else "ui.festival.look_craft"),_festival_look))

func _festival_look() -> void:
	var r = _command("festival_point",{"point":"look","choice":0})
	if not r.get("ok",false): return
	var look: Dictionary = r.result.get("festival_look",{})
	PopupView.open(self,str(session.festival_status().get("name","")),str(look.get("text","")),"festival",show_festival)
	modal_body.add_child(PopupView.badge(self,"ur_booth",modal_text.text,"",64.0))
	modal_body.add_child(PopupView.button(self,"ur_ic_back",Loc.t("ui.festival.back_to_venue"),show_festival))

# ---------------------------------------------------------------- 节日逐年变化（2026-11-09，docs/gameplay/节日逐年变化.md）
## 主持的话（去年成绩、今年变化）、纪念页、今年的小节目入口；数据都来自会话的 festival_status。
func _festival_year_rows(fest: Dictionary) -> void:
	var fid = str(fest.get("festival_id",""))
	var remarks: Array = fest.get("remarks",[])
	if not remarks.is_empty():
		var host_id = str(FestivalYears.dev(fid).get("host",FestivalYears.festival(fid).get("host","")))
		modal_body.add_child(PopupView.badge(self,portrait(host_id),"%s：%s" % [session.Village.name_of(host_id),"
".join(remarks)],"",48.0))
	var album: Dictionary = fest.get("album",{})
	if int(album.get("first",0))>0:
		var marks = album.get("marks",{}).keys().map(FestivalYears.mark_name)
		modal_body.add_child(PopupView.badge(self,"icon_codex",Loc.t("ui.festival.album_marks" if not marks.is_empty() else "ui.festival.album_first", {"year": int(album.first), "marks": "、".join(marks)}),str(marks.size())))
	var annual: Dictionary = fest.get("annual",{})
	if annual.is_empty(): return
	var chosen = str(annual.get("chosen",""))
	if chosen!="":
		modal_body.add_child(PopupView.badge(self,"ur_stamp_done",Loc.t("ui.festival.annual_seen", {"title": str(annual.title)})))
	elif annual.get("open",false) and fest.get("open",false):
		modal_body.add_child(PopupView.button(self,"icon_calendar","%s：《%s》" % [str(annual.label),str(annual.title)],_festival_annual_show.bind(fest)))

func _festival_annual_show(fest: Dictionary) -> void:
	var annual: Dictionary = fest.get("annual",{})
	var host_id = str(FestivalYears.dev(str(fest.festival_id)).get("host",""))
	var lines = ["%s：%s" % [session.Village.name_of(host_id),str(annual.intro)]]
	# 2026-11-11 主管定：steps 是原件的演出说明、prompt（原件 choice_prompt）是规则说明，都不给玩家看；
	# 换成一句提问（原件没有，文本键 ui.festival.annual_prompt，开发定·暂定）。
	lines.append(Loc.t("ui.festival.annual_prompt"))
	_new_modal(Loc.t("ui.festival.annual_title", {"title": str(annual.title)}),"
".join(lines),"festival",show_festival)
	var options: Array = annual.get("options",[])
	# 图样卡（2026-11-10）：画好的选项在按钮上面排一排小图，没画好的照旧只有文字。
	var ids: Array = annual.get("option_ids",[])
	var cards = HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	for id in ids:
		var card_path = FestivalYears.card_texture(str(fest.festival_id),str(fest.get("variant","A")),str(id))
		if card_path=="": continue
		var pic = TextureRect.new()
		pic.texture = load(card_path)
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(96,128)
		cards.add_child(pic)
	if cards.get_child_count()>0:
		modal_body.add_child(cards)
	else:
		cards.queue_free()
	for i in options.size(): modal_body.add_child(_button(str(options[i]),_festival_annual_pick.bind(i)))

func _festival_annual_pick(choice: int) -> void:
	_close_modal()
	var r = _command("festival_point",{"point":"annual","choice":choice})
	if r.get("ok",false):
		var got = r.result.get("festival_annual",{})
		var text = "
".join([str(got.get("response","")),str(got.get("close",""))].filter(func(x): return x!=""))
		_new_modal(Loc.t("ui.festival.annual_short"),text,"festival",show_festival)

# ---------------------------------------------------------------- 八场节日的小游戏（2026-11-07，简单版，runtime/festival_games.gd）
func _festival_summary(fest: Dictionary) -> String:
	var rec: Dictionary = fest.get("record",{})
	if str(fest.get("festival_id",""))==FestivalGames.HARVEST: return Loc.t("ui.festival.summary_score", {"score": int(rec.get("score",0)), "place": int(rec.get("place",0))}) if rec.has("place") else ""
	match FestivalGames.game_of(str(fest.get("festival_id",""))):
		"circus": return Loc.t("ui.festival.summary_circus", {"total": int(rec.get("total",0)), "rating": FestivalGames.circus_rating(int(rec.get("total",0)))}) if rec.has("total") else ""
		"fishing", "craft": return Loc.t("ui.festival.summary_score", {"score": int(rec.get("score",0)), "place": int(rec.get("place",0))}) if rec.has("place") else ""
	return ""

func _festival_game_menu(fest: Dictionary, game: String) -> void:
	var rec: Dictionary = fest.get("record",{})
	match game:
		"circus":
			modal_body.add_child(PopupView.button(self,"ur_ic_play",Loc.t("ui.festival.circus_practice"),_play_festival.bind("circus",false)))
			modal_body.add_child(PopupView.button(self,"icon_achievements",Loc.t("ui.festival.circus_official"),_play_festival.bind("circus",true)))
		"stamps":
			_stamp_menu(fest,rec)
		"fireworks":
			if rec.get("done",false):
				modal_body.add_child(PopupView.badge(self,"ur_stamp_done",Loc.t("ui.festival.fireworks_hung")))
				if int(state.get("minute",0))<1200: modal_body.add_child(PopupView.button(self,PopupView.ClockArt,Loc.t("ui.festival.fireworks_wait"),_wait_fireworks))
				else: modal_body.add_child(PopupView.button(self,"ur_act_look",Loc.t("ui.festival.fireworks_watch"),_play_festival.bind("fireworks",false)))
				return
			for i in FestivalGames.CARD_PATTERNS.size():
				modal_body.add_child(PopupView.button(self,CARD_ICONS[i],Loc.t("ui.popup.festival.pattern."+str(i)),_fireworks_wish.bind(i)))
		"boat":
			modal_body.add_child(PopupView.button(self,"ur_act_boat",Loc.t("ui.festival.boat_solo"),_boat_dish.bind("")))
			for c in characters:
				if str(c.get("area",""))==area and bool(c.get("available",false)) and str(c.id) in FestivalGames.adults():
					modal_body.add_child(PopupView.button(self,portrait(str(c.id)),Loc.t("ui.festival.boat_invite", {"name": str(c.name)}),_boat_dish.bind(str(c.id))))
		"fishing":
			if not rec.has("started"):
				modal_body.add_child(PopupView.button(self,"ur_act_fish",Loc.t("ui.festival.fishing_start_btn", {"seconds": int(FestivalGames.FISHING_SECONDS)}),_festival_point.bind("start",0),true,str(int(FestivalGames.FISHING_SECONDS))))
			else:
				var left = ceili(FestivalGames.FISHING_SECONDS-FestivalGames.fishing_elapsed(rec,int(state.get("minute",0))))
				var tip = Loc.t("ui.festival.fishing_progress" if left>0 else "ui.festival.fishing_time_up", {"count": rec.get("fish",[]).size(), "left": left})
				modal_body.add_child(PopupView.badge(self,"ur_act_fish",tip,str(rec.get("fish",[]).size())))
				modal_body.add_child(PopupView.badge(self,PopupView.ClockArt,tip,str(maxi(0,left))))
				modal_body.add_child(PopupView.button(self,"ur_act_order",Loc.t("ui.festival.fishing_submit"),_festival_submit.bind({})))
		"lanterns":
			var found: Array = rec.get("found",[])
			var lamps = PopupView.flow()
			for id in FestivalGames.LANTERNS:
				var tip = Loc.t("ui.festival.lantern_row", {"id": id, "place": str(session.Village.place(FestivalGames.LANTERNS[id][0]).get("name",""))})
				var lamp = PopupView.badge(self,LANTERN_ICONS[int(FestivalGames.LANTERNS[id][1])],tip,str(id))  # 认出的灯亮着，没认出的变灰
				lamps.add_child(lamp if id in found else PopupView.dim_all(lamp))
			modal_body.add_child(lamps)
			var hand_in = PopupView.button(self,"ur_act_order",Loc.t("ui.festival.lantern_submit"),_festival_submit.bind({}))
			hand_in.disabled = found.size()<FestivalGames.LANTERNS.size()
			modal_body.add_child(hand_in)
		"craft":
			var any = false
			for item in state.get("inventory",[]):
				var cat = str(GameConfig.Economy.item_metadata(str(item.id)).get("category",""))
				if not cat in ["food","processed_good"]: continue
				any = true
				modal_body.add_child(PopupView.item_button(self,str(item.id),int(item.quality),Loc.t("ui.festival.exhibit_item_q" if int(item.quality)>0 else "ui.festival.exhibit_item", {"name": item.name, "quality": Loc.t("ui.quality." + str(clampi(int(item.quality),0,3)))}),_craft_fields.bind(str(item.id),int(item.quality))))
			# 买来的也能交，只是没有自制那 20 分（2026-11-11 检查：原来写“没有自己做的”，不对）。
			if not any: modal_body.add_child(PopupView.badge(self,PopupView.CraftArt,Loc.t("ui.festival.craft_empty_hint")))
		"prayer":
			var prayed: Array = rec.get("prayed",[])
			if rec.has("fortune"): modal_body.add_child(PopupView.badge(self,"ur_fortune",Loc.t("ui.festival.fortune", {"fortune": FestivalGames.FORTUNES[int(rec.fortune)]})))
			if not "spring" in prayed: modal_body.add_child(PopupView.button(self,"ur_ic_spring",Loc.t("ui.festival.pray_spring"),_prayer_wish.bind("spring")))
			if fest.get("restored",false) and not "thunder" in prayed: modal_body.add_child(PopupView.button(self,"ur_act_sign",Loc.t("ui.festival.pray_thunder"),_prayer_wish.bind("thunder")))

func _choices(title: String, group: String, icons: Array, callback: Callable) -> void:
	PopupView.open(self,title,"","festival",show_festival)
	for i in icons.size(): modal_body.add_child(PopupView.button(self,icons[i],Loc.t("ui.popup.festival."+group+"."+str(i)),callback.bind(i)))

## 四种愿望的图（2026-11-19）：平安御守、丰收稻穗、相处勾手指、留白空绘马（FestivalGames.WISHES 同顺序）。
const WISH_ICONS := ["ur_wish_safe","ur_wish_harvest","ur_wish_bond","ur_wish_blank"]
## 花火祈愿卡（樱、流水、萤）和辨灯纸灯（叶、月、波）的图，顺序同 FestivalGames.CARD_PATTERNS、PATTERNS。
const CARD_ICONS := ["ur_card_sakura","ur_card_stream","ur_card_firefly"]
const LANTERN_ICONS := ["ur_lantern_leaf","ur_lantern_moon","ur_lantern_wave"]

func _fireworks_wish(pattern: int) -> void:
	_choices(Loc.t("ui.festival.fireworks_wish_prompt"),"wish",WISH_ICONS,func(wish): _festival_submit({"pattern":pattern,"wish":wish}))

func _boat_dish(companion: String) -> void:
	_choices(Loc.t("ui.festival.boat_dish_prompt"),"dish",[_item_icon("turnip"),"ur_act_cook",_item_icon("jam")],func(dish): _choices(Loc.t("ui.festival.boat_talk_prompt"),"talk",["icon_weather_sun","icon_social"],func(talk): _festival_submit({"companion":companion,"dish":dish,"talk":talk})))

func _craft_fields(item: String, quality: int) -> void:
	_choices(Loc.t("ui.festival.craft_material_prompt"),"material",["ur_ic_sprout","ur_ic_leaf","ur_act_shop"],func(material): _choices(Loc.t("ui.festival.craft_purpose_prompt"),"purpose",["ur_act_cook","ur_sticker_gift","icon_calendar"],func(purpose): _festival_submit({"item_id":item,"quality":quality,"material":material,"purpose":purpose})))

func _prayer_wish(shrine: String) -> void:
	_choices(Loc.t("ui.festival.pray_wish_prompt"),"wish",WISH_ICONS,func(wish): _festival_submit({"shrine":shrine,"wish":wish}))

func _festival_submit(result: Dictionary) -> void:
	_close_modal()
	var done = _command("festival_game",{"result":result})
	if done.get("ok",false):
		var info = done.result.get("festival",{})
		var summary = str(info.get("text","")) + _album_note(done.result)
		var standings := _stamp_standings(info.get("record",{})) if info.get("game","")=="stamps" and not info.get("practice",false) else ""
		if not standings.is_empty(): summary += "\n\n"+standings
		PopupView.open(self,str(info.get("name","")),summary,"festival",_close_modal)
		var score = str(int(info.record.score)) if info.get("record",{}).has("score") else ""
		modal_body.add_child(PopupView.badge(self,"ur_medal_festival",summary,score,46.0))
		if not standings.is_empty(): _stamp_rank_cards(info.get("record",{}))
		_update_festival_marks()

## 这次新记进纪念页的（第一次参加、新印记）；以前得过的不再提示。
func _album_note(result: Dictionary) -> String:
	var a: Dictionary = result.get("album",{})
	var parts = []
	if a.get("page_new",false): parts.append(Loc.t("ui.festival.album_page_new"))
	if not a.get("new_marks",[]).is_empty(): parts.append(Loc.t("ui.festival.album_lit", {"marks": "、".join(a.new_marks)}))
	return "" if parts.is_empty() else "
（%s。）" % "，".join(parts)

## 春山巡游盖章赛的主持台词（2026-11-11，原样板藤野宗平 SPR01～SPR15，数据在 config/festival_dialogues.json 的 extra_host_lines）。
func _stamp_title() -> String:
	return str(session.Village.festival(FestivalGames.STAMP_RALLY).get("name",""))

func _stamp_host(key: String) -> String:
	return "%s：%s" % [session.Village.name_of(FestivalGames.STAMP_HOST),FestivalYears.host_line(FestivalGames.STAMP_RALLY,key)]

func _stamp_menu(fest: Dictionary, record: Dictionary) -> void:
	var practice: Dictionary=record.get("practice",{})
	var attempt := record if practice.is_empty() else practice
	if not FestivalGames.stamp_active(attempt):
		if record.get("done",false):
			modal_body.add_child(PopupView.badge(self,STAMP_MEDALS.get(int(record.get("place",0)),"icon_achievements"),_stamp_standings(record),str(int(record.get("place",0)))))
			_stamp_rank_cards(record)
		elif fest.get("registration_open",true):
			if record.get("registered",false):
				modal_body.add_child(PopupView.badge(self,portrait(FestivalGames.STAMP_HOST),_stamp_host("sign_up"),"",56.0))
				modal_body.add_child(PopupView.button(self,"ur_act_start",Loc.t("ui.festival.stamp_ready"),_festival_point.bind("start",0)))
				modal_body.add_child(PopupView.button(self,"ur_ic_back",Loc.t("ui.festival.stamp_not_ready"),_stamp_host_say.bind("not_ready")))
			else:
				modal_body.add_child(PopupView.button(self,"ur_act_signup",Loc.t("ui.festival.stamp_join"),_festival_point.bind("register",0)))
				modal_body.add_child(PopupView.button(self,"ur_ic_back",Loc.t("ui.festival.stamp_decline"),_stamp_host_say.bind("decline")))
		else:
			modal_body.add_child(PopupView.badge(self,"ur_slot_locked",Loc.t("ui.festival.registration_closed")))
		modal_body.add_child(PopupView.button(self,"ur_ic_play",Loc.t("ui.festival.stamp_practice"),_festival_point.bind("practice",0)))
		return
	if not practice.is_empty(): modal_body.add_child(PopupView.badge(self,"ur_ic_play",Loc.t("ui.festival.stamp_practice_progress")))
	modal_body.add_child(PopupView.badge(self,PopupView.ClockArt,FestivalGames.stamp_result_text(attempt)))
	var got: Array=attempt.get("stamps",[])
	if not got.is_empty() and got.size()<FestivalGames.STAMPS.size(): modal_body.add_child(PopupView.badge(self,portrait(FestivalGames.STAMP_HOST),_stamp_host("incomplete"),"",42.0))
	var stamps = PopupView.flow()
	for id in FestivalGames.STAMPS:
		var place = str(session.Village.place(FestivalGames.STAMPS[id]).get("name",id))
		var seal = PopupView.badge(self,"ur_seal_"+id,place)  # 五处各一枚章印，没盖的变灰
		stamps.add_child(seal if id in got else PopupView.dim_all(seal))
	modal_body.add_child(stamps)
	var hand_in = PopupView.button(self,"ur_act_order",Loc.t("ui.festival.stamp_submit"),_festival_submit.bind({}))
	hand_in.disabled=got.size()<FestivalGames.STAMPS.size()
	modal_body.add_child(hand_in)
	modal_body.add_child(PopupView.button(self,"ur_ic_trash",Loc.t("ui.festival.stamp_abandon"),_stamp_abandon_prompt))

func _festival_person(id: String) -> void:
	var rows = _npc_buttons(id)
	modal_body.add_child(PopupView.button(self,portrait(id),str(rows[0][0]),rows[0][1]))
	if rows.size()>1: modal_body.add_child(PopupView.button(self,"ur_sticker_gift",str(rows[1][0]),rows[1][1]))

## 虫包三档的图（2026-11-19，同款虫包按大小区分）
const INSECT_POUCH_ICONS := {"small": "ur_pouch_s", "medium": "ur_pouch_m", "large": "ur_pouch_l"}
## 集章赛前三名的奖牌（2026-11-19）
const STAMP_MEDALS := {1: "ur_medal_gold", 2: "ur_medal_silver", 3: "ur_medal_bronze"}

func _stamp_rank_cards(record: Dictionary) -> void:
	for row in record.get("standings",[]):
		var who = Loc.t("ui.festival.stamp_player") if row.id=="player" else session.Village.name_of(str(row.id))
		var seconds = "%.2f" % (float(row.centis)/100.0)
		var tip = Loc.t("ui.festival.stamp_ranking_row",{"place":int(row.place),"name":who,"seconds":seconds})
		var face = UiSkin.tex("ur_ic_person") if row.id=="player" else portrait(str(row.id))
		var line = HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		if STAMP_MEDALS.has(int(row.place)): line.add_child(PopupView.badge(self,STAMP_MEDALS[int(row.place)],tip,"",24.0))
		line.add_child(PopupView.badge(self,face,tip,"%d · %s" % [int(row.place),seconds],30.0))
		modal_body.add_child(line)

func _stamp_standings(record: Dictionary) -> String:
	var rows := []
	for row in record.get("standings",[]):
		var who: String = Loc.t("ui.festival.stamp_player") if row.id=="player" else session.Village.name_of(str(row.id))
		rows.append(Loc.t("ui.festival.stamp_ranking_row",{"place":int(row.place),"name":who,"seconds":"%.2f" % (float(row.centis)/100.0)}))
	if rows.is_empty() and record.has("finished"):
		return Loc.t("ui.festival.stamp_legacy")
	return "\n".join(rows)

func _stamp_abandon_prompt() -> void:
	PopupView.open(self,_stamp_title(),Loc.t("ui.festival.stamp_abandon_confirm"),"festival",show_festival)
	modal_body.add_child(PopupView.badge(self,"ur_ic_pin",modal_text.text,"",40.0))
	modal_body.add_child(PopupView.button(self,"ur_ic_trash",Loc.t("ui.festival.stamp_abandon"),_festival_point.bind("abandon",0)))
	modal_body.add_child(PopupView.button(self,"ur_ic_back",Loc.t("ui.festival.back_to_venue"),show_festival))

func _stamp_host_say(key: String) -> void:
	PopupView.open(self,_stamp_title(),_stamp_host(key),"festival",show_festival)
	modal_body.add_child(PopupView.badge(self,portrait(FestivalGames.STAMP_HOST),modal_text.text,"",92.0))

func _festival_point(point: String, choice: int) -> void:
	_close_modal()
	var r = session.command("festival_point",{"point":point,"choice":choice})
	if r.get("ok",false):
		_sync_view(false)
		var got = r.result.get("festival_point",{})
		match str(got.get("game","")):
			"stamps":
				match point:
					"register","abandon": show_festival()
					"start":
						PopupView.open(self,_stamp_title(),_stamp_host("ready"),"festival",_close_modal)
						modal_body.add_child(PopupView.badge(self,portrait(FestivalGames.STAMP_HOST),modal_text.text,"",92.0))
					"practice": tell(Loc.t("ui.festival.stamp_practice_progress"))
					_: tell(Loc.t("ui.festival.stamp_got"))
			"lanterns": tell(Loc.t("ui.festival.lantern_identified", {"pattern": FestivalGames.PATTERNS[choice]}))
			"fishing": tell(Loc.t("ui.festival.fishing_started", {"seconds": int(FestivalGames.FISHING_SECONDS)}))
		_update_festival_marks()
	elif str(r.get("error",""))=="lantern_wrong":
		tell(Loc.t("ui.festival.lantern_wrong", {"hint": str(r.get("hint",""))}))
	else:
		tell(_error_text(str(r.get("error",""))))

func _play_festival(game_mode: String, formal: bool) -> void:
	_close_modal()
	if is_instance_valid(festival_view): return
	festival_view = FestivalGameView.new()
	var festival_layer = CanvasLayer.new()
	festival_layer.layer = 50
	add_child(festival_layer)
	festival_layer.add_child(festival_view)
	festival_view.setup(self,game_mode,formal)
	festival_view.tree_exited.connect(festival_layer.queue_free)

## 小游戏画面结束：马戏团正式挑战交成绩，练习和花火只是看。
func festival_game_done(game_mode: String, formal: bool, scores: Array) -> void:
	if game_mode=="circus" and formal and scores.size()==9:
		_festival_submit({"scores":scores})
	elif game_mode=="circus":
		var total = 0
		for v in scores: total += int(v)
		tell(Loc.t("ui.festival.circus_practice_done", {"total": total}))

## 花火祭：在会场等到 20:00（时间照常走过去，会场里的人也跟着动）。
func _wait_fireworks() -> void:
	_close_modal()
	var guard = 0
	while int(session.view().minute)<1200 and guard<200:
		if not session.advance_time(10.0,false).get("ok",false): break
		guard += 1
	_sync_view()
	_play_festival("fireworks",false)

## 地图上的节日点（盖章点、灯）：没做的标出来，做过的打勾。色块占位。
var festival_marks = []
## 节日会场布置（2026-11-11 主管定，runtime/festival_decor.gd）：节日当天从早上到散场摆在会场上，散场撤下；
## 有图才画、才挡路（玩家走不进挡路的布置，摆出来时人正站在里面的那件不挡），高的布置挡住人时变淡。
var festival_decor_blocks: Array = []   # 挡路的布置占的格（世界单位 Rect2）
var festival_decor_fades: Array = []    # 加进 tile_occluders 的布置，撤下时一起拿掉
var festival_decor_key := ""            # 上次摆布置时的“哪天、哪张图、开没开、散没散”，变了就重摆

## 花井餐馆晚上像居酒屋（村民生活改造 2026-11-12，暂定）：营业日 18:00～23:00 门口两边各立一盏灯笼，
## 图借节日布置的“立灯笼”（没登记图就不画），不挡路；周二休息、节日当天不挂。
const RESTAURANT_LANTERNS := {"area": "shop_street", "from": 1080, "to": 1380, "closed_weekdays": [1],
	"pieces": [["festival_lantern", Vector2(912, 604)], ["festival_lantern", Vector2(992, 604)]]}   # 2026-11-22 商店街重做：餐馆门 (59,36)

func _restaurant_lanterns_on() -> bool:
	if area != str(RESTAURANT_LANTERNS.area): return false
	var day = int(state.get("day",0))
	if day <= 0 or (day-1)%7 in RESTAURANT_LANTERNS.closed_weekdays: return false
	if session.Village.festival_on(str(state.get("season","")),(day-1)%28+1)!="": return false
	var minute = int(state.get("minute",0))
	return minute>=int(RESTAURANT_LANTERNS.from) and minute<int(RESTAURANT_LANTERNS.to)

func _restaurant_lantern_marks() -> void:
	if not area_roots.has(area): return
	for row in RESTAURANT_LANTERNS.pieces:
		var path = FestivalDecor.texture(str(row[0]))
		if path=="": continue
		var tex: Texture2D = load(path)
		var size = Vector2(tex.get_width(),tex.get_height())/4.0
		var node = Node2D.new()
		node.name = "餐馆灯笼"
		node.set_meta("restaurant_lantern",true)
		node.position = row[1]
		node.draw.connect(_draw_decor.bind(node,tex,size))
		# 灯笼里的火：暖黄色柔光，和惊蛰宫石灯笼一样的做法（光晕图、颜色、大小）
		var light := PointLight2D.new()
		light.texture = LightKit.light_texture()
		light.texture_scale = 34.0*2.0/float(light.texture.get_width())  # 光斑图宽（2026-11-17 换成 256 像素的平滑光斑）
		light.color = Color(1.0,0.82,0.5)
		light.energy = 1.2
		light.set_script(FlickerLight)  # 灯笼里是火：照亮的范围跟着火苗跳（2026-11-17 光照整改）
		light.position = Vector2(0,-size.y*0.6)
		node.add_child(light)
		area_roots[area].add_child(node)
		festival_marks.append(node)

func _festival_decor_key() -> String:
	return _festival_scene_key()+("|夜灯" if _restaurant_lanterns_on() else "")

func _festival_scene_key() -> String:
	var day = int(state.get("day",0))
	var fid = session.Village.festival_on(str(state.get("season","")),(day-1)%28+1) if day>0 else ""
	if fid=="": return "%d|%s" % [day,area]
	var phases: Array = session.Village.festival(fid).get("phases",[])
	if phases.is_empty(): return "%d|%s|%s" % [day,area,fid]
	var minute = int(state.get("minute",0))
	return "%d|%s|%s|%s|%s" % [day,area,fid,str(minute>=int(phases[0].from)),str(minute<int(phases[-1].to))]

func _festival_decor_marks(fest: Dictionary) -> void:
	if not area in fest.get("decor_areas",[]) or not area_roots.has(area): return
	var holder: Node = area_roots[area]
	for piece in FestivalDecor.pieces(str(fest.festival_id),area):
		var path = FestivalDecor.texture(str(piece.kind))
		if path=="": continue
		var tex: Texture2D = load(path)
		var model := Ruler.festival_model(str(piece.kind))
		var pixel := Ruler.texture_scale(tex,model)
		var used := Ruler.bounds(tex)
		var size := Vector2(used.size) * pixel
		var at: Vector2 = piece.at
		var base := Rect2(piece.rect)
		var depth := minf(size.y,base.size.y * size.x / maxf(1,base.size.x))
		var feet := Rect2(at-Vector2(size.x*0.5,depth),Vector2(size.x,depth))
		var node = Node2D.new()
		node.name = "节日布置_%s" % str(piece.kind)
		node.set_meta("festival_decor",str(piece.kind)) # 同名的节点引擎会改名，认布置看这个标记
		if piece.ground:
			# 人站在上面的（长凳、席、垫、低台）：节点放在占地上沿，站在占地里的人 y 更大、画在它上面。
			var drop = at.y-feet.position.y
			node.position = Vector2(at.x,feet.position.y)
			node.draw.connect(func(): node.draw_texture_rect_region(tex,Rect2(Vector2(-size.x*0.5,drop-size.y),size),used))
		else:
			node.position = at
			node.draw.connect(_draw_decor.bind(node,tex,size,used))
			if size.y>=28.0:
				var fade = [node,Rect2(at-Vector2(size.x*0.5,size.y),size)]
				tile_occluders[area] = tile_occluders.get(area,[])+[fade]
				festival_decor_fades.append(fade)
		holder.add_child(node)
		festival_marks.append(node)
		if str(piece.kind)=="banquet_table":
			var c_tex: Texture2D=load("res://assets/map_interior/seating/banquet_cushion.png")
			if c_tex!=null:
				var c_sz:=c_tex.get_size()*Ruler.texture_scale(c_tex,Ruler.festival_model("banquet_cushion"))
				const CUSHIONS:=[[9,-8,true],[69,-8,true],[129,-8,true],[189,-8,true],[9,50,false],[69,50,false],[129,50,false],[189,50,false]]
				for c in CUSHIONS:
					var c_foot: Vector2=at+Vector2(float(c[0])+c_tex.get_width()*0.5-used.get_center().x,float(c[1])+c_tex.get_height()-used.end.y)*pixel
					var c_node:=Node2D.new()
					c_node.name="节日布置_banquet_cushion"
					c_node.set_meta("festival_decor","banquet_cushion")
					var top_y: float=feet.position.y-1.0 if bool(c[2]) else c_foot.y-4.5
					var c_drop: float=c_foot.y-top_y
					c_node.position=Vector2(c_foot.x,top_y)
					c_node.draw.connect(func(): c_node.draw_texture_rect(c_tex,Rect2(Vector2(-c_sz.x*0.5,c_drop-c_sz.y),c_sz),false))
					holder.add_child(c_node)
					festival_marks.append(c_node)
		if piece.blocks and not feet.has_point(player.position): festival_decor_blocks.append(feet)

## 布置脚下的影子照美术标准 §12.4（摆设：宽 80%、高 5 单位、0.2），图里不画影子。
func _draw_decor(node: Node2D, tex: Texture2D, size: Vector2, used: Rect2i) -> void:
	var pts = PackedVector2Array()
	for i in 16:
		var a = TAU*i/16.0
		pts.append(Vector2(cos(a)*size.x*0.4,sin(a)*2.5-1.0))
	node.draw_colored_polygon(pts,Color(0.05,0.12,0.08,0.2))
	node.draw_texture_rect_region(tex,Rect2(Vector2(-size.x*0.5,-size.y),size),used)

func _update_festival_marks() -> void:
	for m in festival_marks:
		if is_instance_valid(m): m.queue_free()
	festival_marks = []
	festival_decor_blocks = []
	for fade in festival_decor_fades:
		for id in tile_occluders: tile_occluders[id].erase(fade)
	festival_decor_fades = []
	festival_decor_key = _festival_decor_key()
	audio_festival = false
	audio_festival_area = ""
	audio_festival_areas = []
	audio_festival_id = ""
	if session.ledger==null or not session.current_area()!="": return
	if _restaurant_lanterns_on(): _restaurant_lantern_marks()
	var fest = session.festival_status()
	audio_festival = fest is Dictionary and bool(fest.get("open",false))
	audio_festival_area = str(fest.get("area","")) if fest is Dictionary else ""
	audio_festival_areas = fest.get("areas",[]) if fest is Dictionary and fest.get("areas",[]) is Array else []
	audio_festival_id = str(fest.get("festival_id","")) if fest is Dictionary else ""
	if not fest.is_empty() and fest.get("decor",false) and int(state.get("minute",0))<int(fest.get("to",0)): _festival_decor_marks(fest)
	if fest.is_empty() or not fest.get("open",false): return
	_festival_booth_mark(fest)
	var game = FestivalGames.game_of(str(fest.get("festival_id","")))
	if not game in ["stamps","lanterns"]: return
	var record: Dictionary=fest.get("record",{})
	var attempt: Dictionary=record.get("practice",record) if game=="stamps" else record
	var done_list: Array=attempt.get("stamps" if game=="stamps" else "found",[])
	var pts = FestivalGames.points(game)
	for id in pts:
		if pts[id][0]!=area or not (area_roots.has(area) or tile_maps.has(area)): continue
		var mark = Node2D.new()
		mark.z_index = 1
		mark.position = pts[id][1]
		var title = ("✓ " if id in done_list else "") + (Loc.t("ui.festival.stamp_point") if game=="stamps" else Loc.t("ui.festival.lantern_label", {"id": id}))
		# 盖章台、纸灯笼的图（2026-11-15，原来程序画橙黄圆点）：做过的换盖好章的台子、点亮的灯笼；名字写在图顶上
		var art = ("stamp_table" if game=="stamps" else "lantern_paper") + ("_done" if game=="stamps" and id in done_list else ("_lit" if id in done_list else ""))
		mark.draw.connect(func():
			var top = _draw_map_mark(mark,art)
			mark.draw_string_outline(font,Vector2(-14,top-3),title,HORIZONTAL_ALIGNMENT_LEFT,-1,7,3,TAG_OUTLINE)
			mark.draw_string(font,Vector2(-14,top-3),title,HORIZONTAL_ALIGNMENT_LEFT,-1,7,Color("fff2cc")))
		(area_roots[area] if area_roots.has(area) else tile_maps[area]).add_child(mark)
		festival_marks.append(mark)

## 地图小标记的图（2026-11-15 美术画的 assets/map_world/marks/<名>.png，锚点在 marks_20261115.json，多是脚底居中）：
## 画在 node 的 at 处，按 1/4；返回图顶离 at 多高（负数，名字、提示往上放）。没有图返回 -8、什么都不画。
static var _mark_meta := {}
# CanvasItem 的绘制命令只持有纹理 RID；保留贴图直到场景退出，供品台入口前的木牌才不会变成白块。
var _map_mark_textures := {}
func _draw_map_mark(node: CanvasItem, name: String, at := Vector2.ZERO, tint := Color.WHITE) -> float:
	var path = "res://assets/map_world/marks/%s.png" % name
	if not ResourceLoader.exists(path): return -8.0
	if _mark_meta.is_empty():
		var m = JSON.parse_string(FileAccess.get_file_as_string("res://assets/map_world/marks/marks_20261115.json"))
		_mark_meta = m if m is Dictionary else {"_": {}}
	if not _map_mark_textures.has(name): _map_mark_textures[name] = load(path)
	var tex: Texture2D = _map_mark_textures[name]
	var anchor: Array = _mark_meta.get(name,{}).get("anchor_px",[tex.get_width()/2.0,tex.get_height()-1.0])
	var pixel := 0.25
	if name in ["broken_sign","repaired_sign"]: pixel = Ruler.texture_scale(tex,"sign")
	if name.begins_with("stamp_table"): pixel = Ruler.texture_scale(tex,"festival_stand")
	if name.begins_with("lantern_paper"): pixel = Ruler.texture_scale(tex,"festival_lantern")
	var a := Vector2(float(anchor[0]),float(anchor[1]))*pixel
	node.draw_texture_rect(tex,Rect2(at-a,tex.get_size()*pixel),false,tint)
	return -a.y

## 年度小节目展台（2026-11-10）：第 2、3 年会场里画出来，脚底对齐占地两格的下沿中点；图按源像素 ÷4 画。
## 图还没画好（没登记、没导入）就不画，展台只是摆设，不挡路。
func _festival_booth_mark(fest: Dictionary) -> void:
	var annual: Dictionary = fest.get("annual",{})
	if annual.is_empty() or not area_roots.has(area): return
	var display: Dictionary = annual.get("display",{})
	var fid := str(fest.festival_id)
	var path := ""
	var foot := Vector2.ZERO
	# 变体可能仍在原地图（花火祭、祈福祭），优先采用这一套点位和画面。
	var venue := FestivalYears.venue_booth(fid,area,not fest.get("decor",true) and str(fest.get("area",""))==area)
	if not venue.is_empty():
		path = str(venue.texture)
		foot = Vector2(float(venue.foot_tile[0]),float(venue.foot_tile[1]))*16.0
	elif not display.is_empty() and str(display.area)==area:
		path = FestivalYears.booth_texture(fid,str(fest.get("variant","A")))
		var rect: Array = display.rect
		foot = Vector2(float(rect[0])+float(rect[2])*0.5,float(rect[1])+float(rect[3]))*16.0
	if path=="": return
	var tex: Texture2D = load(path)
	var booth = Node2D.new()
	booth.name = "年度小节目展台"
	booth.position = foot
	var size := tex.get_size()*Ruler.texture_scale(tex,"festival_stand")
	booth.draw.connect(func(): booth.draw_texture_rect(tex,Rect2(Vector2(-size.x*0.5,-size.y),size),false))
	area_roots[area].add_child(booth)
	festival_marks.append(booth)

func _festival_point_near() -> Dictionary:
	var fest = session.festival_status()
	if fest.is_empty() or not fest.get("open",false): return {}
	var game = FestivalGames.game_of(str(fest.get("festival_id","")))
	if not game in ["stamps","lanterns"]: return {}
	var id = FestivalGames.point_near(game,area,player.position)
	return {} if id=="" else {"game":game,"id":id}

func _festival_point_action(game: String, id: String) -> void:
	if game=="stamps":
		_festival_point(id,0)
		return
	PopupView.open(self,Loc.t("ui.festival.lantern_label", {"id": id}),Loc.t("ui.festival.lantern_prompt"),"festival",_close_modal)
	for i in FestivalGames.PATTERNS.size(): modal_body.add_child(PopupView.button(self,LANTERN_ICONS[i],Loc.t("ui.popup.festival.lantern."+str(i))+"\n"+modal_text.text,_festival_point.bind(id,i)))

func _withdraw_exhibit() -> void:
	var r = _command("festival_point",{"point":"withdraw","choice":0})
	if r.get("ok",false):
		tell(Loc.t("ui.festival.withdrawn", {"item": _item_name(str(r.result.get("exhibit_withdrawn",{}).get("item_id","")))}))
		show_festival()

func _join_festival(item_id: String, quality: int) -> void:
	_close_modal()
	var result = _command("festival_join",{"item_id":item_id,"quality":quality})
	if result.get("ok",false):
		# 丰收祭照原件评分（2026-11-10）：把分数、名次和新得的展签摆出来。
		var shown: Dictionary = result.result.get("exhibit",{})
		if shown.has("text"):
			PopupView.open(self,str(result.result.festival.name),str(shown.text) + _album_note(result.result),"festival",_close_modal)
			modal_body.add_child(PopupView.badge(self,_item_icon(item_id),modal_text.text,str(int(shown.score)) if shown.has("score") else "",54.0))
		else: tell(Loc.t("ui.festival.joined", {"name": result.result.festival.name}))


func _repair(id: String) -> void:
	_close_modal()
	var result = _command("temple_repair",{"id":id})
	if result.get("ok",false):
		_update_main_marks()
		# 主线（2026-11-07）：修好一处演一小段，给一段线索。
		play_story("main.repair."+id,session.main_scene("repair."+id))

func _build_exit_signs() -> void:
	# Farm-side exit signs; other areas draw theirs in area_view.gd.
	for id in World.EXITS:
		if World.EXITS[id].area!=World.FARM: continue
		var sign = Node2D.new()
		sign.position = World.exit_rect(id).get_center()
		var title = Loc.t("ui.world.exit_to", {"area": World.area_name(World.EXITS[id].to)})
		sign.draw.connect(func(): sign.draw_string(font,Vector2(-font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x/2,-10),title,HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color("fff2cc")))
		farm_root.add_child(sign)

func _world_size() -> Vector2:
	return World.size(area)

## 农机按脚下可见宽度占地。果树只挡根部，玩家可从树冠后经过。
func _placed_blocks(pos: Vector2) -> bool:
	var mbases := _gh_machine_bases if area == "greenhouse" else _machine_bases
	var check_fruit := area == World.FARM and not _fruit_bases.is_empty()
	if mbases.is_empty() and not check_fruit: return false
	var cell := Vector2i((pos / Ruler.TILE).floor())
	for y in range(cell.y-1,cell.y+2):
		for x in range(cell.x-1,cell.x+2):
			var tile := Vector2i(x,y)
			for bases: Dictionary in ([mbases, _fruit_bases] if check_fruit else [mbases]):
				if not bases.has(tile): continue
				var feet: Rect2 = bases[tile]
				if feet.has_point(pos) and not feet.has_point(player.position): return true
	return false

func _walkable(pos: Vector2) -> bool:
	if area in [World.FARM, "greenhouse"] and _placed_blocks(pos): return false
	if area==World.FARM and not state.get("barn_old",false) and Map.barn_wall_tile(Vector2i(floori(pos.x/float(TILE)),floori(pos.y/float(TILE)))): return false
	if area=="shop_street" and _shop_street_market_blocks(pos): return false
	if area=="shiomi_harbor" and _boat_trader_blocks(pos): return false
	# 村民卧室的门：好感不够进不去（2026-11-16，会话 bedroom_door_locked；人已经在屋里往外走不拦）
	if bedroom_door_views.has(area) and not session.bedroom_door_locked(area,pos,player.position).is_empty(): return false
	# 自己家里落地的家具挡路（2026-11-10）
	if area in ["home",HOME_UPSTAIRS] and HomeLayout.furniture_blocks(GameConfig.decor_pieces(state.get("decor",{}).get(area,{})),pos): return false
	# 配偶房的摆设也挡路（2026-11-11）
	if area=="home" and HomeLayout.spouse_blocks(state.get("spouse_room",[]),pos): return false
	# 节日布置挡路（2026-11-11，有图才挡）
	for r in festival_decor_blocks:
		if (r as Rect2).has_point(pos): return false
	# 农场上种的野树挡树干那一格（2026-11-15，同开局的树的范围：格子中心左右 10、上下 8）
	if area==World.FARM and not farm_tree_blocks.is_empty():
		var at = Vector2i((pos/float(TILE)).floor())
		for dy in range(-1,2):
			for dx in range(-1,2):
				var c = at+Vector2i(dx,dy)
				if farm_tree_blocks.has(c) and absf(pos.x-Map.tile_center(c).x)<10 and absf(pos.y-Map.tile_center(c).y)<8: return false
	return World.walkable(area,pos,cleared,state.get("gates",[]),open_trees,state.get("big_cleared",[]))

## Show the session's current area: only its container is visible and the camera
## is bounded to it.
## 画面色调：地下（洞窟）不分昼夜，用区域的环境色（clear_world.gd 的 ambient）；其余按时钟连续变（2026-11-15 地图检查 地图-08、10）：
## 16:30～18:00 白天渐变成傍晚的暖色，18:00～20:00 渐变成夜里的蓝，05:00～06:00 渐亮。屋里不压暗变蓝，
## 傍晚、夜里只稍微偏暖（颜色照 tools/art/map_format/map_daynight.gd 的 PHASES、INDOOR_TINT；户外夜色沿用原来的蓝）。
## 2026-11-17（用户：晚上太亮了）：户外改走 map_daynight.gd 的 outdoor_tint（深夜降到约 35%、晨曦粉橙、傍晚更浓的橙金）；这两个只留给录像工具这类旧调用。
const TINT_DUSK := Color(1.0,0.74,0.5)
const TINT_NIGHT := Color(0.27,0.32,0.52)
const TINT_INDOOR_DUSK := Color(1.0,0.94,0.86)
const TINT_INDOOR_NIGHT := Color(0.92,0.86,0.8)
func _area_tint(minute: int) -> Color:
	var info: Dictionary = World.AREAS.get(area,{})
	var ambient = str(info.get("ambient",""))
	if ambient!="": return Color(ambient)
	var indoor = bool(info.get("interior",false))
	# 自己家夜里压暗（2026-11-16 家具开关：关了灯屋里就黑，开着的灯照出一圈暖光；颜色在 config/furniture_interact.json）
	if area=="home" or area==HOME_UPSTAIRS:
		var r: Dictionary = FurnitureSwitch.rules()
		var hd: Array = r.get("home_dusk",[1,0.94,0.86]); var hn: Array = r.get("home_night",[0.92,0.86,0.8])
		return day_tint(minute, Color(float(hd[0]),float(hd[1]),float(hd[2])), Color(float(hn[0]),float(hn[1]),float(hn[2])))
	# 村民屋里（2026-11-17）：夜里压暗、靠屋里的灯照亮（tools/art/map_format/room_lights.gd），颜色在 config/room_lights.json
	if indoor and _villager_room(area):
		var rr: Dictionary = _room_light_rules()
		var rd: Array = rr.get("room_dusk",[0.86,0.78,0.7]); var rn: Array = rr.get("room_night",[0.36,0.36,0.48])
		return day_tint(minute, Color(float(rd[0]),float(rd[1]),float(rd[2])), Color(float(rn[0]),float(rn[1]),float(rn[2])))
	if indoor: return day_tint(minute, TINT_INDOOR_DUSK, TINT_INDOOR_NIGHT)
	# 季节错开天黑时刻、下雨偏灰（2026-11-17 照星露谷）
	return MapDayNight.outdoor_tint(minute,_art_season() if started else "spring",started and str(state.get("weather","sun")) in ["rain","storm","snow"])

## 随身灯该多亮（2026-11-17）：地图色调越暗越亮，深夜约为 1；洞里（tags 有 cave）不分昼夜至少 0.85
func _lamp_dark(c: Color) -> float:
	var lum := 0.299*c.r+0.587*c.g+0.114*c.b
	var d := clampf((1.0-lum)/0.45,0.0,1.0)
	if "cave" in World.AREAS.get(area,{}).get("tags",[]): d = maxf(d,0.85)
	return d

## 地图上照地面的点光源（light_kit.gd 的 ground_light，组 map_light，2026-11-17）：所有地图在同一张画布上，
## 点光源会照到别的图同位置的东西，只开当前这张图里的（新建的灯默认关着，由所在地图自己的节点每帧开）。
func _enable_map_lights() -> void:
	var cur: Node = tile_maps.get(area)
	for l in get_tree().get_nodes_in_group("map_light"):
		(l as PointLight2D).enabled = cur != null and cur.is_ancestor_of(l)

## 村民的屋子（villagers.json 的 rooms 里有这间，二楼按一楼算）。
func _villager_room(id: String) -> bool:
	return bool(World.AREAS.get(id,{}).get("interior",false)) and not session.Village.room(id.trim_suffix("_2f").trim_suffix("_3f")).is_empty()
var _room_light_cache := {}
func _room_light_rules() -> Dictionary:
	if _room_light_cache.is_empty(): _room_light_cache = RoomLights.rules()
	return _room_light_cache

static func day_tint(minute: int, dusk: Color, night: Color) -> Color:
	var m := minute % 1440
	if m < 300: return night
	if m < 360: return night.lerp(Color.WHITE, (m-300)/60.0)
	if m < 990: return Color.WHITE
	if m < 1080: return Color.WHITE.lerp(dusk, (m-990)/90.0)
	if m < 1200: return dusk.lerp(night, (m-1080)/120.0)
	return night


func _apply_area() -> void:
	_festival_clock_skip = true # 地图同步加载占用的下一帧间隔不计比赛时间。
	area = session.current_area() if session.ledger!=null else World.FARM
	npc_emotes.reset()  # 换了图：日常气泡的间隔、闲聊的轮次重新算
	_clear_chat_gestures()
	if player!=null: player.outfit = World.outfit_in(area)  # 进了汤屋浴池一侧（过更衣室那道门、屏幕黑一下）换裹浴巾的走路图，出来换回（2026-11-16）
	if tint!=null: tint.color = _area_tint(int(state.get("minute",360)))
	# 2026-11-13 卡顿修复：图块地图一隐藏（visible=false），Godot 就把拼好的绘制块全释放，再显示要整张重拼（大图 15～40 毫秒），
	# 每次进出地图都顿一下。去过的图改成不真隐藏、整张透明度设 0：渲染器遇到透明度为 0 的节点整棵跳过（绘制次数和真隐藏一样），
	# 拼好的绘制块留着，再来只把透明度改回 1。开机时已把每张图设成显示但全透明（_build_tile_map），第一次进也不用现拼。
	if area == "home" and area_roots.has("home") and area_roots["home"].has_method("sync_level") and area_roots["home"].sync_level(World.home_level):
		bedroom_door_views["home"] = area_roots["home"].door_views()
	for id in area_roots:
		if not tile_maps.has(id): area_roots[id].visible = id==area
	for id in tile_maps:
		var active = id==area
		var m = tile_maps[id]
		if active:
			m.visible = true; area_roots[id].visible = true; m.modulate.a = 1.0
		elif m.visible: m.modulate.a = 0.0
		m.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
		if active: m.flush_visual_changes()
	_enable_map_lights()
	_crops_dirty = true
	_hud_dirty = true
	_index_characters()
	_hold(player,area)
	if pet_node!=null: _hold(pet_node,area)
	if area!=World.FARM and grid_enabled: _toggle_grid()
	player.position = session.player_position
	if pet_node!=null:
		pet_node.position = player.position+Vector2(-12,4)
		pet_task = {}
	npc_refresh = 0.0
	if started: _update_npcs()
	_update_gate_marks()
	_update_main_marks()
	_update_festival_marks()
	_sync_boat_trader()
	_update_camera()
	queue_redraw()

var _boat_trader_nodes := {}
var _boat_trader_cache_key := ""
var _boat_trader_docked_cache := false
var _boat_trader_block_rect := Rect2()
var _boat_stall_fade_entry := []

func _boat_trader_docked() -> bool:
	if session == null or session.ledger == null or not started: return false
	return bool(session.boat_trader_status().get("docked", false))

func _boat_trader_blocks(pos: Vector2) -> bool:
	if not _boat_trader_docked_cache: return false
	return _boat_trader_block_rect.has_point(pos)

func _sync_boat_trader() -> void:
	if session == null or session.ledger == null or not started:
		_boat_trader_docked_cache = false
		_boat_trader_block_rect = Rect2()
		return
	var status: Dictionary = session.boat_trader_status()
	if status.is_empty(): return
	var layout: Dictionary = status.get("layout", {})
	var target_area := str(layout.get("area", "shiomi_harbor"))
	var docked := bool(status.get("docked", false))
	var rt := str(status.get("route", "north"))
	_boat_trader_docked_cache = docked
	var stall_arr: Array = layout.get("stall_pos", [696, 788])
	var stall_pos := Vector2(float(stall_arr[0]), float(stall_arr[1]))
	# 留出栈桥左右两侧 14px 通道以便玩家从北端绕到摊位正面，仅挡住货摊正中柜台。
	_boat_trader_block_rect = Rect2(stall_pos - Vector2(10, 14), Vector2(20, 14)) if docked else Rect2()
	var key := "%s|%d|%s|%s" % [target_area, int(status.get("day", 0)), str(docked), rt]
	if key == _boat_trader_cache_key and _boat_trader_nodes.has("boat") and is_instance_valid(_boat_trader_nodes.boat):
		for node_key in ["boat", "stall", "npc", "shade"]:
			var n = _boat_trader_nodes.get(node_key)
			if n != null and is_instance_valid(n): n.visible = docked
		return
	_boat_trader_cache_key = key
	if not area_roots.has(target_area): return
	var holder: Node = area_roots[target_area]
	if not _boat_trader_nodes.has("boat") or not is_instance_valid(_boat_trader_nodes.boat):
		var boat_tex: Texture2D = load(BoatTraderView.Config.art("boat"))
		var boat := Sprite2D.new()
		boat.name = "BoatTrader_Ship"
		boat.texture = boat_tex
		boat.centered = false
		boat.scale = Vector2(0.25, 0.25)
		if boat_tex != null: boat.offset = Vector2(-boat_tex.get_width() * 0.5, -boat_tex.get_height())
		holder.add_child(boat)
		var flag := Sprite2D.new()
		flag.name = "BoatTrader_Flag"
		flag.centered = false
		boat.add_child(flag)
		var stall_tex: Texture2D = load(BoatTraderView.Config.art("stall"))
		var stall := Sprite2D.new()
		stall.name = "BoatTrader_Stall"
		stall.set_script(MapObject)
		stall.texture = stall_tex
		stall.centered = false
		stall.scale = Vector2(0.25, 0.25)
		if stall_tex != null:
			stall.offset = Vector2(-stall_tex.get_width() * 0.5, -stall_tex.get_height())
			var w := stall_tex.get_width() * 0.25
			var h := stall_tex.get_height() * 0.25
			stall.fade_rect = Rect2(-w * 0.45, -h, w * 0.9, h - 6.0)
		holder.add_child(stall)
		_boat_stall_fade_entry = [stall, Rect2()]
		tile_occluders[target_area] = tile_occluders.get(target_area, []) + [_boat_stall_fade_entry]
		var npc_tex: Texture2D = load(BoatTraderView.Config.art("npc_walk"))
		var npc := Sprite2D.new()
		npc.name = "BoatTrader_NPC"
		npc.texture = npc_tex
		npc.centered = false
		npc.region_enabled = true
		npc.region_rect = Rect2(0, 0, 96, 128)
		var bk := CharacterHeights.body_scale(BoatTraderView.Config.npc_id())
		npc.scale = Vector2(0.25 * bk, 0.25 * bk)
		npc.offset = Vector2(-48.0, NpcSprite.FOOT - 128.0)
		holder.add_child(npc)
		var shade := Node2D.new()
		shade.name = "BoatTrader_NPCShadow"
		shade.draw.connect(func():
			shade.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.42))
			shade.draw_circle(Vector2.ZERO, 5.2, Color(0.08, 0.06, 0.04, 0.28)))
		holder.add_child(shade)
		_boat_trader_nodes = {"boat": boat, "flag": flag, "stall": stall, "npc": npc, "shade": shade}
	var boat_arr: Array = layout.get("boat_pos", [696, 926])
	var npc_arr: Array = layout.get("npc_pos", [696, 782])
	var flag_arr: Array = layout.get("flag_offset", [0, -125])
	var boat_pos := Vector2(float(boat_arr[0]), float(boat_arr[1]))
	var npc_pos := Vector2(float(npc_arr[0]), float(npc_arr[1]))
	var flag_offset := Vector2(float(flag_arr[0]), float(flag_arr[1]))
	var boat_sprite: Sprite2D = _boat_trader_nodes.boat
	boat_sprite.position = boat_pos
	boat_sprite.visible = docked
	var flag_sprite: Sprite2D = _boat_trader_nodes.flag
	var flag_path := str(status.get("flag_art", ""))
	if flag_path != "" and ResourceLoader.exists(flag_path):
		var ftex: Texture2D = load(flag_path)
		flag_sprite.texture = ftex
		if ftex != null: flag_sprite.offset = Vector2(-4.0, -30.0)
	flag_sprite.position = flag_offset
	var stall_sprite: Sprite2D = _boat_trader_nodes.stall
	stall_sprite.position = stall_pos
	stall_sprite.visible = docked
	if _boat_stall_fade_entry.size() >= 2:
		_boat_stall_fade_entry[1] = Rect2(stall_sprite.position + stall_sprite.fade_rect.position, stall_sprite.fade_rect.size) if docked and stall_sprite.fade_rect.size != Vector2.ZERO else Rect2()
	var npc_sprite: Sprite2D = _boat_trader_nodes.npc
	npc_sprite.position = npc_pos
	npc_sprite.visible = docked
	var npc_shade: Node2D = _boat_trader_nodes.shade
	npc_shade.position = npc_pos - Vector2(0, 0.5)
	npc_shade.visible = docked

func _travel(exit_id: String) -> void:
	_arrive(session.travel(exit_id))

## 图块版地图上走进出口（如商店街东口回农场）。
func _travel_tile(exit_name: String) -> void:
	var result = session.travel_tile(exit_name)
	if str(result.get("error",""))=="gate_locked":
		tell(Loc.t("ui.world.gate_closed", {"name": World.GATES[str(result.gate)].name}))
		return
	if str(result.get("error",""))=="wrong_bath":
		tell(Loc.t("ui.world.wrong_bath"))
		return
	if str(result.get("error",""))=="bedroom_locked":
		tell(_bedroom_locked_text(result.door))
		return
	_arrive(result)

## 主线（2026-11-07，runtime/main_story.gd）：惊蛰宫 11 处废墟的色块（没修好的保持灰色，修好换成建筑颜色；参道、庭院、石灯笼列没修好盖一层灰）
## 和废墟前的木牌，各图能查看的石刻旧记、笔记。色块占位，美术以后画；不改哪里能走。
var main_marks = []
## 地图上的主线、关卡物件的图（2026-11-11 美术检查补图 art_work/art_audit_20261111/，切图 tools/art/audit/slice_audit_art.py）：
## assets/map_world/spring/<名字>.png，每格 64 源像素（世界尺寸 = 像素 ÷ 4）；图不在照旧画色块。
var _world_art_cache := {}
func _world_art(name: String) -> Texture2D:
	if name == "": return null
	if not _world_art_cache.has(name):
		var path := "res://assets/map_world/spring/%s.png" % name
		_world_art_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _world_art_cache[name]

## 九曲旧矿的矿口：崖下的旧矿洞口（图 old_mine_entrance），脚底在点位往上 6 单位；上面写“九曲旧矿”。
func _draw_old_mine(node: Node2D) -> void:
	var tex := _world_art("old_mine_entrance")
	if tex != null:
		var size := Vector2(tex.get_width(), tex.get_height()) / 4.0
		node.draw_texture_rect(tex, Rect2(Vector2(-size.x / 2.0, -6.0 - size.y), size), false)
		node.draw_string(font,Vector2(-30,-10.0-size.y),Loc.t("ui.mine.old_name"),HORIZONTAL_ALIGNMENT_CENTER,60,8,Color("f0e6c8"))
		return
	node.draw_rect(Rect2(-13,-30,26,22),Color("1c1814"))
	node.draw_rect(Rect2(-17,-34,4,26),Color("6b4a2c"))
	node.draw_rect(Rect2(13,-34,4,26),Color("6b4a2c"))
	node.draw_rect(Rect2(-18,-36,36,4),Color("7a5634"))
	node.draw_string(font,Vector2(-30,-40),Loc.t("ui.mine.old_name"),HORIZONTAL_ALIGNMENT_CENTER,60,8,Color("f0e6c8"))

func _update_main_marks() -> void:
	for node in main_marks:
		if is_instance_valid(node): node.queue_free()
	main_marks = []
	if not area_roots.has(area) and not tile_maps.has(area): return
	var parent = area_roots[area] if area_roots.has(area) else tile_maps[area]
	var status = session.main_story_status()
	var read: Dictionary = status.get("read",{})
	if area==MainStory.RUIN_AREA:
		var restored = {}
		for region in state.get("progression",{}).get("regions",[]):
			if region.restored: restored[str(region.id)] = true
		var mark = Node2D.new()
		mark.z_index = 1
		mark.draw.connect(_draw_ruins.bind(mark,restored))
		parent.add_child(mark)
		main_marks.append(mark)
	if area==str(Map.OLD_MINE_SITE.area):
		var pit = Node2D.new()
		pit.z_index = 1
		pit.position = Vector2(Map.OLD_MINE_SITE.position[0],Map.OLD_MINE_SITE.position[1])
		pit.draw.connect(_draw_old_mine.bind(pit))
		parent.add_child(pit)
		main_marks.append(pit)
	if area==str(World.BOAT.area):
		var fixed: bool = session.boat_status().get("repaired",false)
		for end in ["dock","island"]:
			var boat = Node2D.new()
			boat.z_index = 1
			boat.position = World.boat_at(end)
			boat.draw.connect(_draw_boat.bind(boat,end,fixed))
			parent.add_child(boat)
			main_marks.append(boat)
	# 博物馆展柜上摆出已捐的展品（2026-11-13）。
	MuseumView.add_cases(self,area,parent,main_marks)
	# 宝物殿陈列的点（2026-11-12）：台座前；2026-11-15 画台座图 relic_pedestal（原来按“笔记”画成借来的爷爷铁盒）。
	if area==MainStory.TREASURY_AREA:
		var shelf_dot = Node2D.new()
		shelf_dot.z_index = 1
		shelf_dot.position = session.treasury_spot()
		shelf_dot.draw.connect(_draw_lore.bind(shelf_dot,Loc.t("ui.ruin.treasury_display"),false,"relic"))
		parent.add_child(shelf_dot)
		main_marks.append(shelf_dot)
	# 惊蛰宫社务所左边抽签处的签架（2026-11-15 签架图 omikuji_rack 到了，原来只在房子图上找个点）：贴着房子墙根摆，抽签照旧站在它前面
	if area=="misake" and tile_maps.has("misake"):
		_fortune_near()
		if _fortune_at.x>-9999.0:
			var rack = Node2D.new()
			rack.position = _fortune_at+Vector2(0,-7)
			rack.draw.connect(func(): _draw_map_mark(rack,"omikuji_rack"))
			parent.add_child(rack)
			main_marks.append(rack)
	for id in MainStory.LORE:
		var row: Dictionary = MainStory.LORE[id]
		if str(row.get("area",""))!=area: continue
		var dot = Node2D.new()
		dot.z_index = 1
		dot.position = MainStory.lore_at(id)
		dot.draw.connect(_draw_lore.bind(dot,Loc.content(str(row.title)),read.has(id),str(row.get("kind","note"))))
		parent.add_child(dot)
		main_marks.append(dot)

func _draw_ruins(node: Node2D, restored: Dictionary) -> void:
	for id in MainStory.RUINS:
		var ruin: Dictionary = MainStory.RUINS[id]
		var done = restored.has(id)
		# 修好的建筑换成画好的修好图（_build_ruin_art，2026-11-11 起不再画红方块）；参道、庭院、石灯笼列没修好前盖画好的废墟地面图（2026-11-12 起不再盖灰）。
		var at = MainStory.board_at(id)
		# 木牌（2026-11-15 换成画好的图，原来程序画褐色小方块和竖线）：没修好是旧木牌 broken_sign，修好换挂注连绳纸垂的 repaired_sign；
		# 柱脚落在原来竖线的底端（at 往下 4）
		var top = _draw_map_mark(node,"repaired_sign" if done else "broken_sign",at+Vector2(0,4))+4.0
		if _overlay_open(): continue  # 演剧情时地图上的提示字不画（2026-11-09）
		var title = Loc.t("ui.ruin.sign_done" if done else "ui.ruin.sign_open", {"name": Loc.t("ui.popup.temple."+str(id))})
		var width = font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,7).x
		node.draw_string_outline(font,at+Vector2(-width/2,top-3),title,HORIZONTAL_ALIGNMENT_LEFT,-1,7,3,TAG_OUTLINE)
		node.draw_string(font,at+Vector2(-width/2,top-3),title,HORIZONTAL_ALIGNMENT_LEFT,-1,7,Color("fff2cc"))

func _draw_boat(node: Node2D, end: String, fixed: bool) -> void:
	# 旧船（图 old_boat_broken / old_boat_fixed，2 格长）：码头这头一直有船，修好后湖心岛那头也有
	var boat_tex := _world_art("old_boat_fixed" if fixed else "old_boat_broken") if end=="dock" or fixed else null
	if boat_tex != null:
		var boat_size := Vector2(boat_tex.get_width(), boat_tex.get_height()) / 4.0
		node.draw_texture_rect(boat_tex, Rect2(-boat_size / 2.0, boat_size), false)
	elif end=="dock" or fixed: node.draw_rect(Rect2(-9,-4,18,8),Color("7a5236") if fixed else Color("5a4a3a"))
	var text = (Loc.t("ui.boat.sign_dock" if end=="dock" else "ui.boat.sign_pier")) if fixed else (Loc.t("ui.boat.sign_broken") if end=="dock" else "")
	if text=="" or _overlay_open(): return
	var width = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,7).x
	node.draw_string_outline(font,Vector2(-width/2,-8),text,HORIZONTAL_ALIGNMENT_LEFT,-1,7,3,TAG_OUTLINE)
	node.draw_string(font,Vector2(-width/2,-8),text,HORIZONTAL_ALIGNMENT_LEFT,-1,7,Color("fff2cc"))

func _draw_lore(node: Node2D, title: String, read: bool, kind: String = "note") -> void:
	# 爷爷的笔记是半埋的生锈铁盒（lore_tin_box），看过的压暗一点；石刻、石灯笼底座这些可查看的点画可查看石片 lore_stone_mark，
	# 宝物殿陈列画台座 relic_pedestal（2026-11-15，原来程序画黄圆点）
	var lore_tex := _world_art("lore_tin_box") if kind=="note" else null
	var label_y := -8.0
	if lore_tex != null:
		var lore_size := Vector2(lore_tex.get_width(), lore_tex.get_height()) / 4.0
		node.draw_texture_rect(lore_tex, Rect2(Vector2(-lore_size.x / 2.0, 2.0 - lore_size.y), lore_size), false, Color(0.78,0.78,0.78) if read else Color.WHITE)
		label_y = -2.0 - lore_size.y
	else: label_y = _draw_map_mark(node,"relic_pedestal" if kind=="relic" else "lore_stone_mark",Vector2.ZERO,Color(0.78,0.78,0.78) if read else Color.WHITE)-2.0
	if _overlay_open(): return
	var text = title if read else Loc.t("ui.world.lore_sign", {"title": title})
	var width = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,7).x
	node.draw_string_outline(font,Vector2(-width/2,label_y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,7,3,TAG_OUTLINE)
	node.draw_string(font,Vector2(-width/2,label_y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,7,Color("fff2cc"))

## 遗迹修复前置条件按种类配图（2026-11-19 缺图总表）：古物、献祭（单处/多处）、旧记、人物任务。
const RUIN_NEED_ICONS := {"relic": "ur_need_relic", "altar": "ur_need_offering", "altars": "ur_need_offering", "lore": "ur_need_lore", "task": "ur_need_task"}

## 废墟前的木牌：没修好的写要什么、能修就修；修好的能重看这一处的线索。
func show_ruin(id: String) -> void:
	var region = {}
	for row in state.get("progression",{}).get("regions",[]):
		if str(row.id)==id: region = row
	if region.is_empty(): return
	var ruin: Dictionary = MainStory.RUINS[id]
	PopupView.open(self,Loc.t("ui.popup.temple."+id),Loc.t("ui.ruin.order"),"ruin",_close_modal)
	modal_body.add_child(RepairView.progress(self,id))  # 2026-11-16 界面图形化：11 处修复的进度小章
	modal_body.add_child(RepairView.illustration(self,id,bool(region.restored)))  # 修好前 → 修好后的示意
	if region.restored:
		modal_body.add_child(PopupView.badge(self,"ur_stamp_done",Loc.t("ui.ruin.restored_at", {"date": MainStory.date_text(int(region.restored_day))}),PopupView.date_code(int(region.restored_day))))
		if World.HALLS.has(id): modal_body.add_child(PopupView.button(self,"ur_act_door",Loc.t("ui.ruin.enter_hall"),func(): _enter_room(session.enter_hall(id))))
		var read: Dictionary = session.main_story_status().get("read",{})
		for gift in [str(MainStory.RUIN_GIFTS.get(id,""))] + MainStory.RUIN_GIFTS_MORE.get(id,[]):
			if read.has(gift): modal_body.add_child(PopupView.button(self,"icon_codex",Loc.t("ui.ruin.reread", {"title": str(MainStory.LORE[gift].title)}),_show_lore_text.bind(gift,show_ruin.bind(id))))
		# 2026-11-12（暂定）：东回廊修好后小澄每周换一次虫笼，木牌上能看这周挂的是什么虫。
		if id=="ruin_06": modal_body.add_child(PopupView.badge(self,PopupView.CageArt,Loc.t("ui.ruin.cage_of_week", {"cage": MainStory.cage_of_week(int(state.get("day",1)))})))
		# 2026-11-12（暂定）：宝物殿陈列，进去在台座前按 E 放古物。
		if id=="ruin_08":
			modal_body.add_child(PopupView.badge(self,"icon_collection",Loc.t("ui.ruin.museum_moved")))
		return
	var mine = session.mine_status()
	# 2026-11-16 界面图形化（第三轮）：一排材料卡和铜钱卡（缺的特殊材料去哪找在卡的悬停里，文字在文本表 ui.ruin.where.<物品编号>），
	# 前置做成条件签：小图标加一句短话，完整原话在悬停里
	modal_body.add_child(RepairView.material_cards(self,int(region.cost.money),region.cost.items))
	var deep_enough = int(mine.get("deepest",0))>=int(region.trial_depth)
	if int(region.trial_depth)>0: modal_body.add_child(RepairView.tag(self,_item_icon("pickaxe"),"%d/%d" % [int(mine.get("deepest",0)),int(region.trial_depth)],Loc.t("ui.ruin.depth_tip",{"n":int(region.trial_depth),"now":Loc.t("ui.ruin.depth_tip_now",{"deepest":int(mine.get("deepest",0))}) if not deep_enough else ""}),deep_enough))
	# 试炼之窟修好山门就开（2026-11-12 主管定），要到第几层的几处都在山门之后，不用再提示怎么打开。
	# 2026-11-12（主管定，暂定）：从本殿起每处多一样前置（古代遗物、历史线索、特殊任务、献祭），逐条写清还差什么、去哪办。
	var needs: Array = session.main_story_status().get("needs",{}).get(id,[])
	for need in needs:
		modal_body.add_child(RepairView.tag(self,UiSkin.tex(str(RUIN_NEED_ICONS.get(str(need.get("kind","")),"ur_ic_pin"))),"",Loc.t("ui.ruin.need_done" if need.done else "ui.ruin.need_todo",{"text":str(need.text),"hint":"
"+str(need.hint) if str(need.hint)!="" else ""}),bool(need.done)))
	if not region.unlocked: modal_body.add_child(RepairView.tag(self,UiSkin.tex("ur_slot_locked"),"",Loc.t("ui.ruin.previous_tip"),false))
	var fix = PopupView.button(self,PopupView.RepairArt,Loc.t("ui.temple.repair_btn"),_repair.bind(id))
	fix.disabled = not region.unlocked or not deep_enough or needs.any(func(need): return not need.done)
	modal_body.add_child(fix)

## 宝物殿陈列（2026-11-12，暂定）：在宝物殿的台座前按 E；试炼之窟挖到的古物每种放一件，放进去的有佐伯史郎写的说明牌。
func show_treasury() -> void:
	# 2026-11-13：古物陈列搬到博物馆，宝物殿只留神社剧情；台座前只说一句。
	PopupView.open(self,Loc.t("ui.ruin.treasury_title"),Loc.t("ui.ruin.treasury_desc"),"treasury",_close_modal)
	modal_body.add_child(PopupView.badge(self,PopupView.map_mark("relic_pedestal"),modal_text.text,"",64.0))

## 惊蛰宫修复的特殊任务（2026-11-12）：在村民跟前办成一条，演两句话（台词暂定）。
func _ruin_task(task: String, id: String) -> void:
	var result = _command("ruin_task",{"task":task,"npc_id":id})
	if not result.get("ok",false): return
	var lines: Array = result.get("result",{}).get("ruin_task",{}).get("lines",[])
	PopupView.open(self,session.Village.name_of(id),"\n".join(lines),"lore",_close_modal)
	modal_body.add_child(PopupView.badge(self,portrait(id),modal_text.text,"",82.0))
	modal_body.add_child(PopupView.badge(self,"ur_stamp_done",Loc.t("ui.ruin.task_done")))

## 查看地图上的石刻、旧记、笔记（第一次看记进线索）。
func _read_lore(id: String) -> void:
	var result = _command("lore_read",{"lore_id":id})
	if not result.get("ok",false): return
	var lore = result.get("result",{}).get("lore",{})
	PopupView.open(self,Loc.content(str(lore.get("title",""))),Loc.content(str(lore.get("text",""))),"lore",_close_modal)
	modal_body.add_child(PopupView.badge(self,PopupView.map_mark("lore_stone_mark"),modal_text.text,"",64.0))
	if lore.get("first",false):
		modal_body.add_child(PopupView.badge(self,"ur_stamp_done",Loc.t("ui.journal.pasted")))  # 收进了图鉴·文书·旧记（主管 2026-11-12）
	_update_main_marks()

func _show_lore_text(id: String, back: Callable) -> void:
	for row in session.main_story_status().get("lore",[]):
		if str(row.id)==id:
			PopupView.open(self,Loc.content(str(row.title)),Loc.content(str(row.text)),"lore",back)
			modal_body.add_child(PopupView.badge(self,"icon_codex",modal_text.text,"",64.0))
			return

## 天镜湖的旧船（2026-11-07，World.BOAT）：修好前写要请谁修；修好后在码头、岛上按 E 坐船。
func _boat(end: String) -> void:
	if not session.boat_status().get("repaired",false):
		PopupView.open(self,Loc.t("ui.boat.title"),Loc.t("ui.boat.desc", {"plan": str(World.BOAT.plan)}),"boat",_close_modal)
		var cost = World.boat_cost()
		modal_body.add_child(PopupView.badge(self,"ur_act_boat",modal_text.text+"\n"+Loc.t("ui.boat.repair_hint", {"cost": _cost_text(cost)}),"",64.0))
		modal_body.add_child(RepairView.material_cards(self,int(cost.get("money",0)),cost.get("items",{})))
		return
	var r = session.boat_ride()
	if r.get("ok",false):
		player.position = session.player_position
		_update_camera()
		tell(Loc.t("ui.boat.arrived", {"place": Loc.t("ui.boat.island" if str(r.to)=="island" else "ui.boat.pier")}))

func _repair_boat() -> void:
	_close_modal()
	if _command("boat_repair",{}).get("ok",false): tell(Loc.t("ui.boat.repaired"))

## 主线过场演完：修复的过场只是演给你看（线索修好时已记下），其余交给会话记下。
func _finish_main(scene: String) -> void:
	if scene.begins_with("repair."):
		tell(Loc.t("ui.story.ruin_repaired", {"name": str(MainStory.RUINS.get(scene.trim_prefix("repair."),{}).get("name",""))}))
		return
	var result = _command("main_story_finish",{"scene_id":scene})
	if not result.get("ok",false): return
	var res = result.get("result",{})
	match scene:
		"shrine": tell(Loc.t("ui.story.shrine_hint"))
		"joint": tell(Loc.t("ui.story.joint_done"))
		"evaluation":
			var ev = res.get("evaluation",{})
			tell(Loc.t("ui.eval.summary_stored" if ev.get("stored",false) else "ui.eval.summary", {"total": int(ev.get("total",0)), "tier": int(ev.get("tier",1))}))
		"hidden": tell(Loc.t("ui.story.hidden_done"))
	_update_main_marks()

## 从菜单开新游戏时先演开场（2026-11-07 主线；测试直接调 start_new_game，不演）。
## 开场动画：开新游戏先放开场视频（2026-11-22 起 ui/clear_farm/opening_video.gd，40 秒；原来的插画胶片 opening_view.gd 已删），
## 放完或跳过再开局、演到站以后那段。变量名 opening_view 没改（试玩脚本、输入判断都认它）。
## 无界面运行（自动测试）不放动画，直接开局。
var opening_view = null
func _start_with_opening() -> void:
	# 虫子画风提醒（主线会话 2026-11-12 定死）：开场演完、第一次能走动时问一次，排在“打开种子袋”便签前面
	insect_look_due = true
	# 创建人物页勾了“跳过开场动画”（设置 skip_opening，2026-11-12）：插画动画和到村以后那段演出都不演（2026-11-16 走查：原来勾了还要看 48 秒村子演出，
	# 而动画里随手点一下却整段全跳，两边不一样）；开场该给的笔记、照片、奶奶的信由 _opening_end 照记
	if DisplayServer.get_name()!="headless" and not is_instance_valid(opening_view) and not bool(settings.get_value("skip_opening")):
		_close_modal()
		opening_view = preload("res://ui/clear_farm/opening_video.gd").new()
		opening_view.finished.connect(_after_opening_film)
		canvas.add_child(opening_view)
		opening_view.setup(self)
		return
	_after_opening_film(bool(settings.get_value("skip_opening")))

func _after_opening_film(skipped: bool = false) -> void:
	if is_instance_valid(opening_view): opening_view.queue_free()
	opening_view = null
	_loading_then(_enter_new_game.bind(skipped))

## 开场重做（2026-11-12）：动画放完开局，到流萤村以后在游戏里演（opening_village.gd：终点站、樱坂、农场门口、第一晚），
## 演完接标题卡，再进第 1 天早上家里床边。跳过动画、无界面（测试）就不演村子那段，直接记开场看过、接标题卡。
var opening_village = null
func _enter_new_game(skipped: bool = false) -> void:
	if not start_new_game().get("ok",false):
		show_start_menu()  # 开局失败：回到带按钮的标题菜单
		return
	if skipped or DisplayServer.get_name()=="headless":
		_opening_end()
		return
	opening_village = preload("res://ui/clear_farm/opening_village.gd").new()
	add_child(opening_village)
	opening_village.run(self)

## 开场演完（或跳过）：记下开场看过（奶奶的信、爷爷的观察笔记·一），放标题卡（玩家体验会话的会动标题，配 op_title_end），然后第 1 天早上在家里床边醒来。
func _opening_end() -> void:
	opening_village = null
	# 演出时藏起来的目标格框放回来（2026-11-16 走查：演过开场的那一局农场上的框整局不显示）
	if crop_target != null: crop_target.visible = true
	if greenhouse_target != null: greenhouse_target.visible = true
	# 虫子画风提醒等第 1 天早上醒来、能走动时再问（标题卡放着的时候不弹）
	var ask_look = insect_look_due
	insect_look_due = false
	_finish_opening_story()
	# 2026-11-16 用户：“出标题就不用了，游戏一开始进去不就有标题吗。”第一晚上床、屏幕一黑，直接接第 1 天早上醒来（不放标题卡）。
	_wake_at_home()
	var audio = get_node_or_null("/root/Audio")
	if audio != null and DisplayServer.get_name()!="headless": audio.jingle("morning")
	# 醒来先能走动几秒再问虫子画风（2026-11-13 主管第三轮：一醒来就弹，盖住画面）
	insect_look_due = ask_look
	_insect_look_from = elapsed+6.0

## 记下开场看过（顺带摆上第一晚的旧家具、拿到旧笔记和第一张照片）；村子那段进屋前会先记，这里不重复。
func _finish_opening_story() -> void:
	if session.main_story_status().get("seen",{}).has("opening"): return
	_command("main_story_finish",{"scene_id":"opening"})

var _title_card_on := false
func _wake_at_home() -> void:
	_diary_out = false
	var bed_side = Vector2(4*16+8,3*16+8)
	session._area = "home"
	session.set_player_position(bed_side)
	_apply_area()
	player.position = bed_side
	player.facing = Vector2.DOWN
	player.visible = true
	focused = true
	_title_card_on = false
	key_help_until = elapsed+KEY_HELP_SECONDS  # 开场动画、村子演出那一分多钟里说明条早过期了：从能自己走动时重新算
	_sync_view(true)
	_update_camera()

## 加载画面（2026-11-12，用户报“玩着很卡”）：开新档、读档要花一两秒（读全部地图资料、建会话、第一次取视图），
## 画面冻住像死机。先盖一层“正在进入农场……”，等它画出来（两帧）再做重活，做完撤掉。无头模式（测试）直接做。
func _loading_then(work: Callable) -> void:
	if DisplayServer.get_name()=="headless" or canvas==null:
		work.call()
		return
	var cover = ColorRect.new()
	cover.color = Color(0.06,0.08,0.07,0.96)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var label = Label.new()
	label.text = Loc.t("ui.loading.enter")
	label.add_theme_font_size_override("font_size",22)
	label.add_theme_color_override("font_color",Color("f3ead2"))
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cover.add_child(label)
	canvas.add_child(cover)
	await get_tree().process_frame
	await get_tree().process_frame
	work.call()
	if is_instance_valid(cover): cover.queue_free()

## 三年生活评价的复评、领存放的纪念品（在村务所找村长）。
func _evaluate_again() -> void:
	_close_modal()
	var result = _command("evaluation_request",{})
	if not result.get("ok",false): return
	var ev = result.result.get("evaluation",{})
	var parts = []
	for c in ev.get("categories",[]): parts.append("%s %d/%d" % [str(c.name),int(c.score),int(c.max)])
	var got: Array = ev.get("rewards",[])
	PopupView.open(self,Loc.t("ui.eval.title"),Loc.t("ui.eval.modal_desc", {"parts": "，".join(parts), "total": int(ev.get("total",0)), "tier": int(ev.get("tier",1))}),"evaluation",_close_modal)
	PopupView.evaluation(self,ev,got)

func _claim_evaluation() -> void:
	_close_modal()
	var result = _command("evaluation_claim",{})
	if result.get("ok",false): tell(Loc.t("ui.eval.claimed", {"items": "、".join(result.result.evaluation.get("claimed",[]))}))

## 挡路的关卡（2026-11-07，World.GATES）：没清开的标上要交什么，清开的铺成路面颜色。色块占位，正式美术以后画。
var gate_marks = {}
func _update_gate_marks() -> void:
	for id in gate_marks:
		if is_instance_valid(gate_marks[id]): gate_marks[id].queue_free()
	gate_marks = {}
	if not area_roots.has(area) and not tile_maps.has(area): return
	var opened: Array = state.get("gates",[])
	for id in World.GATES:
		var g: Dictionary = World.GATES[id]
		if g.area!=area: continue
		var mark = Node2D.new()
		mark.z_index = 1
		mark.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # 清开后铺的泥路纹理按世界坐标取，超出一张纹理要重复
		mark.draw.connect(_draw_gate.bind(mark,id,id in opened))
		(area_roots[area] if area_roots.has(area) else tile_maps[area]).add_child(mark)
		gate_marks[id] = mark
		# 断桥的图要盖在两段桥的内侧石墩和中间那条山岩铺面（“贴地”层的 美术_山岩）上、修好后人走在上面：
		# 图另用一个节点挂在地图“贴地”层末尾（画在桥、山岩之后，人之前），上面那个节点只写字（字要压在摆设上面）。
		if GATE_ART.get(id,[]).size()>3 and tile_maps.has(area) and tile_maps[area].has_node("贴地"):
			var under = Node2D.new()
			under.draw.connect(_draw_gate.bind(under,id,id in opened,"art"))
			tile_maps[area].get_node("贴地").add_child(under)
			gate_marks[id+"#art"] = under
			mark.set_meta("label_only",true)

## 关卡的图（2026-11-11 美术检查补图）：[没清开时, 清开后, 清开后铺不铺泥路]，空的不画；脚底贴关卡格子的下沿正中。
## 倒木 2×10 格、落石 6×2 格清开后按每格的地面种类铺草地或泥路纹理（盖住地图上原来画的坎）；石门画关着、开着（门框往上伸进崖面）。
## 断桥（2026-11-12）：地图在那里画了左右两段东西向木桥，中间缺 1.5 格；图画的是缺口连两边的内侧石墩（坏的、修好的），和桥同高，
## 第 4 项是脚底比关卡格下沿再往下多少世界单位（桥的下沿在 634.67，关卡格下沿 624），有第 4 项的图画在人下面（见 _update_gate_marks）。
const GATE_ART := {"cedar_log": ["gate_cedar_log", "", true], "crater_rocks": ["gate_crater_rocks", "", true],
	"stream_door": ["gate_stone_door", "gate_stone_door_open", false],
	"aoba_bridge": ["gate_bridge_broken", "gate_bridge_fixed", false, 10.67]}
func _draw_gate(node: Node2D, id: String, opened: bool, part: String = "") -> void:
	var g: Dictionary = World.GATES[id]
	var label_only: bool = node.get_meta("label_only",false)  # 图由“桥码头”层里的另一个节点画（part 为 art 的那个），这个只写字
	var top = Vector2.INF
	var box := Rect2()
	for r in g.cells:
		var cell_rect = Rect2(Vector2(r[0],r[1])*16.0,Vector2(r[2],r[3])*16.0)
		box = cell_rect if box.size == Vector2.ZERO else box.merge(cell_rect)
	var art: Array = GATE_ART.get(id, [])
	var gate_tex := _world_art(str(art[1] if opened else art[0])) if not art.is_empty() else null
	if gate_tex != null:
		var gate_size := Vector2(gate_tex.get_width(), gate_tex.get_height()) / 4.0
		var drawn := Rect2(Vector2(box.get_center().x - gate_size.x / 2.0, box.end.y + (float(art[3]) if art.size() > 3 else 0.0) - gate_size.y), gate_size)
		if not label_only: node.draw_texture_rect(gate_tex, drawn, false)
		top = Vector2(box.get_center().x, drawn.position.y)
		if part=="art": return
	elif not art.is_empty() and opened and _world_art(str(art[0])) != null:
		top = Vector2(box.get_center().x, box.position.y)
		# 倒木、落石清开了：地图在关卡格上画着一道坎，盖回去——路经过的那几行（列）铺泥路纹理，其余铺草地纹理
		# （村中心 C 的季节地面纹理，512 像素 = 128 世界单位一循环，按世界坐标取）。
		var ground_node = tile_maps[area].ground() if tile_maps.has(area) and tile_maps[area].has_method("ground") else null
		var fills := {}
		for kind in ["dirt", "lawn"]:
			var fill_path := "res://assets/map_village_c/%s/ground_%s.png" % [_art_season(), kind]
			fills[kind] = load(fill_path) if ResourceLoader.exists(fill_path) else null
		for r in (g.cells if bool(art[2]) else []):
			for cy in range(int(r[1]), int(r[1]) + int(r[3])):
				for cx in range(int(r[0]), int(r[0]) + int(r[2])):
					var cell_rect := Rect2(Vector2(cx, cy) * 16.0, Vector2(16, 16))
					# 关卡格自己的地面数据是草；沿通行方向（关卡窄的那个方向）看关卡两侧，有一侧是泥路这一行（列）就接成泥路
					var sides: Array = [Vector2i(int(box.position.x / 16.0) - 1, cy), Vector2i(int(box.end.x / 16.0), cy)] if box.size.x < box.size.y 						else [Vector2i(cx, int(box.position.y / 16.0) - 1), Vector2i(cx, int(box.end.y / 16.0))]
					var ground_id := "dirt" if ground_node == null else "grass"
					for side in ([Vector2i(cx, cy)] + sides if ground_node != null else []):
						if str(ground_node.type_at(side).get("id", "")) == "dirt": ground_id = "dirt"
					var fill: Texture2D = fills["dirt" if ground_id == "dirt" else "lawn"]
					if fill != null: node.draw_texture_rect_region(fill, cell_rect, Rect2(cell_rect.position * 4.0, cell_rect.size * 4.0))
					else: node.draw_rect(cell_rect, Color("b8986a") if ground_id == "dirt" else Color("7fae5a"))
	else:
		for r in g.cells:
			var rect = Rect2(Vector2(r[0],r[1])*16.0,Vector2(r[2],r[3])*16.0)
			if opened and g.get("exit_to","")=="": node.draw_rect(rect,Color("b8986a"))
			elif not opened: node.draw_rect(rect,Color("6b4a2c"),false,2.0)
			top = Vector2(minf(top.x,rect.position.x+rect.size.x/2),minf(top.y,rect.position.y))
	if _overlay_open(): return
	var title = Loc.t("ui.gate.sign_open" if opened else "ui.gate.sign_closed", {"name": g.name})
	var width = font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,7).x
	node.draw_string_outline(font,top+Vector2(-width/2,-4),title,HORIZONTAL_ALIGNMENT_LEFT,-1,7,3,TAG_OUTLINE)
	node.draw_string(font,top+Vector2(-width/2,-4),title,HORIZONTAL_ALIGNMENT_LEFT,-1,7,Color("fff2cc"))

func _needs_text(needs: Dictionary) -> String:
	var parts = []
	for item in needs: parts.append("%s %d/%d" % [_item_name(item),_quantity(str(item)),int(needs[item])])
	return "、".join(parts)

## 钱和东西够不够（cost：{"money", "items": {编号: 数量}}）。
func _cost_ready(cost: Dictionary) -> bool:
	if int(state.get("money",0))<int(cost.get("money",0)): return false
	return not cost.get("items",{}).keys().any(func(item): return _quantity(str(item))<int(cost.items[item]))

func _cost_text(cost: Dictionary) -> String:
	var parts = []
	if int(cost.get("money",0))>0: parts.append("%d G" % int(cost.money))
	if not cost.get("items",{}).is_empty(): parts.append(_needs_text(cost.items))
	return "、".join(parts)

## 关卡（2026-11-09 正式条件，World.GATES）：倒木、落石看斧头、镐子够不够级；断桥交材料和工钱；石门要惊蛰宫宝物殿里的石钥匙。
func show_gate(id: String) -> void:
	var g: Dictionary = World.GATES[id]
	var places = "、".join(g.opens.map(func(a): return World.area_name(a)))
	PopupView.open(self,g.name,Loc.t("ui.gate.desc", {"plan": g.plan, "places": places}),"gate",_close_modal)
	modal_body.add_child(PopupView.badge(self,_world_art(str(GATE_ART[id][0])),modal_text.text,"",65.0))
	if g.has("tool"):
		var tool_id = str(g.tool)
		var tool_name = str(World.TOOL_NAMES.get(tool_id,tool_id))
		var level = int(state.get("tool_levels",{}).get(tool_id,0))
		var ok = level>=int(g.level)
		modal_body.add_child(RepairView.tool_need(self,tool_id,level,int(g.level),range(GameConfig.TOOL_LEVEL_NAMES.size()).map(func(i): return Loc.t("ui.tool.tier."+str(i)))))  # 2026-11-16 界面图形化
		if not ok: modal_body.add_child(PopupView.badge(self,"ur_slot_locked",Loc.t("ui.gate.need_tool_level", {"tool": tool_name, "tier": Loc.t("ui.tool.tier."+str(int(g.level)))})))
		var b = PopupView.button(self,_item_icon(tool_id),Loc.t("ui.gate.chop_open" if tool_id=="axe" else "ui.gate.break_open", {"tool": tool_name}),_open_gate.bind(id))
		b.disabled = not ok
		modal_body.add_child(b)
	elif g.has("region"):
		var has_key = state.get("progression",{}).get("regions",[]).any(func(r): return str(r.id)==str(g.region) and r.restored)
		modal_body.add_child(PopupView.badge(self,"ur_need_key" if has_key else "ur_slot_locked",Loc.t("ui.gate.key_ready" if has_key else "ui.gate.key_missing")))
		var b = PopupView.button(self,"ur_act_door",Loc.t("ui.gate.key_open"),_open_gate.bind(id))
		b.disabled = not has_key
		modal_body.add_child(b)
	else:
		var cost = World.gate_cost(id)
		modal_body.add_child(RepairView.material_cards(self,int(cost.get("money",0)),cost.get("items",{})))  # 2026-11-16 界面图形化
		var b = PopupView.button(self,PopupView.RepairArt,Loc.t("ui.gate.repair_btn"),_open_gate.bind(id))
		b.disabled = not _cost_ready(cost)
		modal_body.add_child(b)

func _open_gate(id: String) -> void:
	_close_modal()
	var result = _command("gate_open",{"gate_id":id})
	if result.get("ok",false):
		tell(Loc.t("ui.gate.opened", {"name": World.GATES[id].name, "places": "、".join(World.GATES[id].opens.map(func(a): return World.area_name(a)))}))
		_update_gate_marks()

## 牧棚、惊蛰宫三殿（2026-11-09）：畜栏旁、修好的木牌前按钮进去，走到门口出来。
func _enter_room(result: Dictionary) -> void:
	_close_modal()
	if not result.get("ok",false):
		tell(_error_text(str(result.get("error",""))))
		return
	player.position = session.player_position
	_arrive(result)
	_sync_view()

func _enter_door(door: String) -> void:
	var result = session.travel_tile(door)
	if not result.get("ok",false) and str(result.get("error",""))=="door_locked":
		tell(Loc.t("ui.world.door_locked_hours", {"hours": str(result.get("hours",""))}))
		return
	if not result.get("ok",false) and str(result.get("error",""))=="museum_closed_hours":
		tell(Loc.t("ui.world.museum_closed", {"hours": str(result.get("hours",""))}))
		return
	_arrive(result)

func _arrive(result: Dictionary) -> void:
	if not result.get("ok",false):
		return
	# 换图后还按着的方向键、走路键接着算，按着就接着走（星露谷同样；原来全清掉，要松开重按，2026-11-15 玩家体验）；别的键清掉
	for k in held_keys.keys():
		if not (binds.action_of_key(k,["world"]) in InputBindings.HELD and Input.is_physical_key_pressed(k)): held_keys.erase(k)
	var was_inside = World.AREAS.get(area,{}).get("interior",false)
	_apply_area()
	story_check = true
	# 进出屋子有开门、关门声（2026-11-09）；室外地图在画面上方出地名横幅，进屋还是底下一行提示（无界面运行时都用提示）。
	var inside = World.AREAS.get(area,{}).get("interior",false)
	if inside or DisplayServer.get_name()=="headless": tell(Loc.t("ui.world.arrived", {"area": Loc.content(World.area_name(area))}))
	else:
		# 节日开着、走进这一时段的会场：横幅写节日名（2026-11-09）
		var fest = session.festival_status()
		if not fest.is_empty() and fest.get("open",false) and str(fest.get("area",""))==area and fest.has("name"):
			_area_banner("%s · %s" % [str(fest.name),World.area_name(area)],Color("ffd9e6"))
		else: _area_banner(Loc.content(World.area_name(area)))
	if inside!=was_inside:
		var a = _audio()
		if a != null: a.sfx("door_open" if inside else "door_close",-4.0)
	if fade==null:
		fade = ColorRect.new()
		fade.color = Color(0,0,0,1)
		fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		canvas.add_child(fade)
	fade.modulate.a = 1.0
	get_tree().create_tween().tween_property(fade,"modulate:a",0.0,0.3)

## 走到另一张室外地图时，画面上方淡入淡出地名（2026-11-09）：停一会儿就消失；自动测试里不显示。
## 成就达成、技能升级也用它，换个字色。
var area_banner: Label = null
func _area_banner(text: String, color: Color = Color("fff6dc")) -> void:
	if DisplayServer.get_name()=="headless" or canvas==null or text=="": return
	if is_instance_valid(area_banner): area_banner.queue_free()
	var label = _label(text,18)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color("2b4a4e"))
	label.add_theme_constant_override("outline_size",6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = Vector2(0,60)
	label.size = Vector2(get_viewport_rect().size.x,28)
	label.modulate.a = 0.0
	canvas.add_child(label)
	area_banner = label
	var tween = label.create_tween()
	tween.tween_property(label,"modulate:a",1.0,0.5)
	tween.tween_interval(1.6)
	tween.tween_property(label,"modulate:a",0.0,0.8)
	tween.tween_callback(label.queue_free)

func _tree_on(plot: String) -> Dictionary:
	for tree in state.get("trees",[]):
		if tree.plot==plot: return tree
	return {}

func _draw_orchard(node: Node2D, plot: String) -> void:
	var tree = _tree_on(plot)
	# 果树位本身是地图上的一小块菜地（tools/art/farm_tilemap/），这里只画种下的树（占位）
	if tree.is_empty(): return
	# 2026-11-11 换成正式图：按长了几成取发芽、树苗、小树、长成（当季）的图，结的果子用水果图标贴在树冠上（美术标准 §24）
	var fruit_icon = _art_visual(_art_id("item",str(tree.species)),{"usage":"icon"}).get("texture")
	if CreatureArt.draw_tree(node,str(tree.species),float(tree.growth)/float(maxi(1,int(tree.growth_days))),_art_season(),int(tree.fruit),fruit_icon): return
	var grown = clampf(float(tree.growth)/float(maxi(1,int(tree.growth_days))),0.15,1.0)
	var height = 8+22*grown
	node.draw_rect(Rect2(-1.5,-height,3,height-2),Color("6b4a2b"))
	node.draw_circle(Vector2(0,-height),4+9*grown,Color("5f9e4f"))
	var colors = {"cherry":Color("d9424f"),"peach":Color("f2a07b"),"apple":Color("c8322d"),"persimmon":Color("e8862a")}
	for index in int(tree.fruit): node.draw_circle(Vector2(-6+index*6,-height+3),2,colors.get(tree.species,Color.RED))

# 脚下占地跟本帧可见宽度走；屋顶猫在建筑上，不占地面。
var _chicken_feet := {}
var _pet_foot := Rect2()

func _draw_pen() -> void:
	_chicken_feet[World.FARM] = []
	if state.get("barn_old",false): return
	var rect = Map.pen_rect()
	# 牧棚有了室内（2026-11-09）：畜栏只画出来吃草的动物，没出来的在牧棚里（_draw_barn）。
	var animals = state.get("livestock",{}).get("animals",[]).filter(func(a): return a.get("outdoors",false))
	# 2026-11-11 换成正式图：一排排往右摆（按各自的格子大小），单数的低头吃草、双数的侧身站着；有产出的头上一个黄点
	var with_art: bool = animals.all(func(a): return not CreatureArt.animal(str(a.species)).is_empty())
	var cursor := Vector2(4,-rect.size.y+2)
	var row_h := 0.0
	for index in (animals.size() if with_art else 0):
		var art: Dictionary = CreatureArt.animal(str(animals[index].species))
		var grazing: bool = index%2==0 and art.has("act")
		var row := 0 if grazing else (3 if index%4==1 else 2)
		var size: Vector2 = CreatureArt.cell_size(art,"act" if grazing else "walk",0,row)
		if cursor.x+size.x>rect.size.x-2 and cursor.x>4:
			cursor = Vector2(4,cursor.y+row_h+1)
			row_h = 0.0
		var foot := cursor+Vector2(size.x/2.0,size.y)
		if animals[index].species == "chicken": _chicken_feet[World.FARM].append(CreatureArt.footprint(pen_node.position+foot,size))
		if grazing: CreatureArt.draw_cell(pen_node,art,"act",0,0,foot)
		else: CreatureArt.draw_cell(pen_node,art,"walk",0,3 if index%4==1 else 2,foot)
		if animals[index].get("ready",false): _draw_ready_bubble(pen_node,foot+Vector2(size.x*0.3,-size.y*0.82),str(animals[index].species))
		cursor.x += size.x+2
		row_h = maxf(row_h,size.y)
	if with_art: animals = []  # 下面是没有图时的色块画法
	for index in animals.size():
		var animal = animals[index]
		var at = Vector2(10+(index%4)*18,-rect.size.y+14+(index/4)*18)
		var cow = animal.species=="cow"
		pen_node.draw_rect(Rect2(at,Vector2(14,9) if cow else Vector2(8,6)),Color("7a5236") if cow else Color("f4f1e6"))
		if animal.get("ready",false): _draw_ready_bubble(pen_node,at+Vector2(4,-4),str(animal.species))
	var title = Loc.t("ui.pen.sign_hay", {"hay": int(state.get("livestock",{}).get("hay",0))})
	pen_node.draw_string(font,Vector2(2,-rect.size.y-3),title,HORIZONTAL_ALIGNMENT_LEFT,-1,6,Color("fff2cc"))

## 动物有产出时头上的提示气泡（2026-11-15 换成美术画的图 assets/map_world/marks/bubble_*.png，原来程序画黄点）：鸡是蛋、牛是奶、羊是毛，
## 别的用装蛋奶的小藤篮。图 32 见方源像素、按 1/4 画，锚点是底边正中的小尖角，对到原来黄点的位置（头顶偏前）。
const READY_BUBBLE := {"chicken": "bubble_egg", "cow": "bubble_milk", "sheep": "bubble_wool"}
func _draw_ready_bubble(node: CanvasItem, at: Vector2, species: String) -> void:
	var path := "res://assets/map_world/marks/%s.png" % str(READY_BUBBLE.get(species,"bubble_basket"))
	if not ResourceLoader.exists(path): return
	var tex: Texture2D = load(path)
	var size := tex.get_size()/4.0
	node.draw_texture_rect(tex,Rect2(at+Vector2(-size.x*0.5,-size.y+0.5),size),false)

const BARN_NEST_ART := "res://assets/map_interior/upgrade/barn_nest.png"
## 牧棚室内：没出去吃草的动物站在自己的栏位（地图点位“栏位n”，按买的先后），色块占位。
func _draw_barn(id: String) -> void:
	_chicken_feet[id] = []
	var node: Node2D = barn_nodes.get(id)
	if node == null: return
	var points: Dictionary = TileMaps.facts(id).get("points", {})
	var animals = state.get("livestock",{}).get("animals",[])
	for index in animals.size():
		var animal = animals[index]
		if animal.get("outdoors",false) or not points.has("栏位%d" % (index + 1)): continue
		var at: Vector2 = points["栏位%d" % (index + 1)]
		var cow = animal.species=="cow"
		var body = Vector2(14,9) if cow else Vector2(8,6)
		# 鸡的栏位里放鸡窝（2026-11-10，图到了才画：assets/map_interior/upgrade/barn_nest.png）
		if str(animal.species)=="chicken" and ResourceLoader.exists(BARN_NEST_ART):  # 只有鸡蹲鸡窝（原来羊也垫了一个）
			var nest: Texture2D = load(BARN_NEST_ART)
			var size = Vector2(nest.get_width(),nest.get_height())/4.0
			node.draw_texture_rect(nest,Rect2(at+Vector2(-size.x/2.0,8.0-size.y),size),false)
		# 2026-11-11 换成正式图：站在自己的栏位里朝外看（鸡蹲在窝上，脚底抬高一点）
		var barn_art: Dictionary = CreatureArt.animal(str(animal.species))
		if not barn_art.is_empty():
			if animal.species == "chicken": _chicken_feet[id].append(CreatureArt.footprint(at+Vector2(0,5),CreatureArt.cell_size(barn_art)))
			CreatureArt.draw_cell(node,barn_art,"walk",0,0,at+Vector2(0,8.0 if cow or str(animal.species)=="sheep" else 5.0))
			if animal.get("ready",false): _draw_ready_bubble(node,at+Vector2(CreatureArt.cell_size(barn_art).x*0.3,8.0-CreatureArt.cell_size(barn_art).y*0.82),str(animal.species))
			continue
		node.draw_rect(Rect2(at - body / 2.0,body),Color("7a5236") if cow else Color("f4f1e6"))
		if animal.get("ready",false): _draw_ready_bubble(node,at+Vector2(4,-8),str(animal.species))

func _capture_point(id: String) -> Dictionary:
	for point in state.get("capture_points",[]):
		if point.id==id: return point
	return {}

## Today's insect at a capture point, visibly roaming near it until caught (net + E).
func _roam_offset(id: String) -> Vector2:
	var phase = float(abs(id.hash()) % 1000) / 159.0
	return Vector2(sin(elapsed*0.7+phase)*14.0, cos(elapsed*0.9+phase*1.7)*8.0)

func _draw_capture(marker: Node2D, id: String) -> void:
	var point = _capture_point(id)
	marker.remove_meta("outline_draw")
	if not point.get("available",false) or str(point.get("species","")).is_empty(): return
	var at = _roam_offset(id)
	var shown = _insect_map_visual(str(point.get("species_name","")))
	if shown[0].is_empty(): return
	marker.set_meta("outline_draw",[shown[0],at,shown[1]])  # 描边描这只虫（OutlineRing）
	ContentSprite.draw_ground_shadow(marker,at+Vector2(0,shown[2]),shown[0],shown[1])
	ContentSprite.draw_variant(marker,at,shown[0],elapsed,shown[1])

## 各种地图来源共用物种体型，按可见单帧长边换算。
func _map_bug_target(insect_name: String) -> Vector2:
	var grade := str(Config._insect_data(insect_name).get("size","medium"))
	return Vector2.ONE * Ruler.TILE * float(Ruler.TABLE.data.map_insect_tiles.get(grade,0.57))

func _insect_map_visual(insect_name: String) -> Array:
	var art_id = _art_id_by_name(insect_name,"insect")
	for usage in ["map","battle","icon"]:
		var visual = _art_visual(art_id,{"usage":usage})
		if not visual.is_empty():
			return [visual,Ruler.variant_scale(visual,_map_bug_target(insect_name),false),5.0 if usage=="icon" else 0.0]
	return [{},1.0,0.0]

func _nearby_capture() -> String:
	for id in Map.CAPTURE_SPOTS:
		if Map.capture_area(id)==area and player.position.distance_to(Map.capture_spot(id))<=Map.CAPTURE_REACH and _capture_ready(id): return id
	return ""

## 这个捕虫点现在右键真能捉（2026-11-12 用户：没拿到捕虫网时捉虫的石头、草丛不该描边、换光标）：今天有虫、没捉过，而且手上有网。
## 描边、光标、底部提示和右键都用这一个判断。
func _capture_ready(id: String) -> bool:
	var point = _capture_point(id)
	# 会话只在人够得着时才报“缺网”（远处报的是够不着），所以直接看背包里有没有网（和会话捕虫命令同一个条件）
	return point.get("available",false) and _quantity("net")>0

## Season order board through the art interface (registered placeholder version until real art).
func _draw_greenhouse(node: Node2D) -> void:
	if not _art_loaded: return
	var visual = art.visual_cached("scenery:greenhouse" if state.get("greenhouse",{}).get("repaired",false) else "scenery:greenhouse_ruined",{"usage":"map","season":_art_season()})
	ContentSprite.draw_ground_shadow(node,Vector2.ZERO,visual)
	ContentSprite.draw_variant(node,Vector2.ZERO,visual,elapsed)

func _draw_order_board(node: Node2D) -> void:
	if not _art_loaded: return
	var visual = art.visual_cached("scenery:order_board",{"usage":"map","season":_art_season()})
	var factor := Ruler.variant_scale(visual,Ruler.frame_tiles("board"))
	ContentSprite.draw_ground_shadow(node,Vector2.ZERO,visual,factor)
	ContentSprite.draw_variant(node,Vector2.ZERO,visual,elapsed,factor)

## A burnt tree the player can chop: the targeted farm tile, or the nearest burnt tree within reach.
func _burnt_target(tile: Vector2i) -> String:
	var burnt = state.get("lightning",{}).get("burnt",{})
	if area==World.FARM and burnt.has("farm|"+Map.plot_id(tile)) and _within_reach(tile): return "farm|"+Map.plot_id(tile)
	var best = ""; var best_distance = Map.REACH
	for key in burnt:
		var at = session.tree_place(str(key))
		if at.area==area and player.position.distance_to(at.position)<=best_distance:
			best = str(key); best_distance = player.position.distance_to(at.position)
	return best

## 面前这一格的野树编号（2026-11-15 照星露谷）：农场上种的（"farm|<格编号>"）不管长到哪一段；野外的只认冒芽、小苗、小树
## （大树、树桩照旧按“够得着的最近一棵”找，见 _wild_target）。没有为 ""。
func _tree_key_at(tile: Vector2i) -> String:
	var wild = state.get("wild",{})
	if area==World.FARM:
		var key = "%s|%s" % [World.FARM,Map.plot_id(tile)]
		return key if str(wild.get(key,{}).get("stage","empty"))!="empty" else ""
	var index = World.tree_index_at(area,Map.tile_center(tile))
	if index<0 or not World.wood(area).has(index) or not World.active_wild_tree(area,index): return ""
	var wild_key = "%s|%d" % [area,index]
	return wild_key if str(wild.get(wild_key,{}).get("stage","tree")) in ["sprout","sapling","young"] else ""

## 除掉面前这一格的野树：照总表各段的规则（冒芽、小苗斧锄镐镰都行，小树、大树、树桩要斧头）。
func _chop_tree_key(key: String, tile: Vector2i) -> Dictionary:
	var stage = str(state.get("wild",{}).get(key,{}).get("stage","tree"))
	var rule: Dictionary = WorldObjects.wild_stage_rule(stage)
	var tool_id = ["axe","pickaxe","hoe"][tool] if tool>=0 and tool<3 else (SICKLE if tool<0 and held_id==SICKLE else "")
	var thing = WorldObjects.name_of(str(rule.get("row","tree")))
	if rule.is_empty() or tool_id=="" or not tool_id in rule.get("tools",[]):
		tell(Loc.t("ui.tree.needs_tool", {"thing": thing, "tools": "、".join(rule.get("tools",["axe"]).map(func(t): return _item_name(str(t))))}))  # 照总表（2026-11-16 小苗斧头、镰刀，别的只能斧头）
		return {"ok":false,"error":"wrong_tool"}
	if not _within_reach(tile):
		tell(Loc.t("ui.use.too_far"))
		return {"ok":false,"error":"out_of_reach"}
	var need_lv := int(rule.get("min_level",0))
	if int(state.get("tool_levels",{}).get(tool_id,0)) < need_lv:
		return {"ok":false,"error":"tool_too_weak","weak_text":Loc.t("ui.use.obstacle_tool_level",{"obstacle":thing,"tool":_item_name(tool_id),"level":Loc.t("ui.tool.tier."+str(need_lv))}),
			"weak_target":_impact_target("wild_chop",{"tree_key":key})}
	var cut = _command("wild_chop",{"tree_key":key,"tool_id":tool_id})
	if cut.get("ok",false) and cut.result.wild.felled:
		if stage=="tree": tell(Loc.t("ui.use.tree_stump"))
		elif stage=="stump": tell(Loc.t("ui.use.stump_cleared"))
		else: tell(Loc.t("ui.tree.cleared", {"thing": thing}))
	return cut

## 斧头够得着的最近一棵野树（大树或树桩），没有为 ""。
func _wild_target() -> String:
	if area==World.FARM: return ""
	var wild = state.get("wild",{}); var burnt = state.get("lightning",{}).get("burnt",{})
	var best = ""; var best_distance = Map.REACH
	for index in World.wood(area):
		if not World.active_wild_tree(area, index): continue
		var key = "%s|%d" % [area,index]
		if burnt.has(key) or not str(wild.get(key,{}).get("stage","tree")) in ["tree","stump"]: continue
		var at = session.tree_place(key)
		if player.position.distance_to(at.position)<=best_distance: best = key; best_distance = player.position.distance_to(at.position)
	return best

## 每天补的杂物（2026-11-13，runtime/wild_debris.gd）：会话视图 debris 里 {"图|x|y": {kind, art}}，按种类画在各图的摆设层；
## 拿斧头、镐子、锄头对着那格打（镰刀走 sickle_swing 一片割）。都不挡路。漂流木借倒木的图缩小、贝壳借樱贝的地上小图（缺图见 docs/gameplay/每天补杂物.md）。
const WildDebris = preload("res://runtime/wild_debris.gd")
const WorldObjects = preload("res://runtime/world_objects.gd")
## 画杂物用的 Prop 种类（决定挨打的特效、草摆不摆）；没列的照种类名。
const DEBRIS_PROP = {"pasture_grass":"grass","tallgrass":"grass","pebble":"rock","shell_sakura":"shell","shell_conch":"shell","shell_scallop":"shell"}
## 2026-11-13 正式图（art_work/debris_20261113/）：杂草、高草秋冬换图；小石头按地方（沙滩卵石、洞里、其余野外）；
## 贝壳、漂流木、树枝各几种按格子挑。存档里的 art 不变，只换画面。
const DEBRIS_SEASON = {"weeds":"weeds_%s","weeds_2":"weeds_2_%s","grass":"grass_%s","grass_2":"grass_2_%s","grass_3":"grass_3_%s"}
## 小石头按地方换图（沙滩卵石、洞里深色石头）；别的照存档记的图（总表里的图名）。
## 2026-11-19 补图（缺图总表 Q25）：海滩第二种、云隐温泉硫磺砾地（gravel 区）两种、野外紧挨水边的河滩卵石两种；冬天有积雪版的自动换（硫磺砾地、洞里没有）。
const DEBRIS_PICK = {"pebble_beach":["pebble_beach","pebble_beach_2"],"pebble_cave":["pebble_cave","pebble_cave_2"],"pebble_sulfur":["pebble_sulfur","pebble_sulfur_2"],"pebble_river":["pebble_river","pebble_river_2"]}
var debris_nodes = {}  # "图|x|y" → 画面
var stubble_nodes = {}  # 割过的高草留下的草茬 "图|x|y" → 画面（只是样子，不能打）
var _debris_look = ""  # 上次画杂物时的季节，换季整批换图
## 固定大障碍（2026-11-16 工具五级，World.big_obstacles）：这张图上还没打开的按总表的图画在摆设层，打开了就拿掉。
var big_nodes = {}  # 编号 → 画面
var nook_nodes = {}  # "编号|wall|序号"、"编号|chest|开没开" → 画面（围角落的墙、旧宝箱，2026-11-17）
func _sync_big() -> void:
	var done: Array = state.get("big_cleared",[])
	var chests: Array = state.get("big_chests",[])
	for id in big_nodes.keys():
		if id in done or not is_instance_valid(big_nodes[id]) or str(id).get_slice("|",0)!=area:
			if is_instance_valid(big_nodes[id]): big_nodes[id].queue_free()
			big_nodes.erase(id)
	for key in nook_nodes.keys():
		var stale = str(key).get_slice("|",0)!=area or not is_instance_valid(nook_nodes[key])
		if str(key).get_slice("|",2)=="chest": stale = stale or (str(key).get_slice("|",3)=="open")!=("%s|%s" % [key.get_slice("|",0),key.get_slice("|",1)] in chests)
		if stale:
			if is_instance_valid(nook_nodes[key]): nook_nodes[key].queue_free()
			nook_nodes.erase(key)
	if not area_roots.has(area): return
	var before = build_parent
	build_parent = area_roots[area]
	for b in World.big_obstacles(area):
		var id = str(b.id)
		for i in b.walls.size():
			var wkey = "%s|wall|%d" % [id,i]
			if nook_nodes.has(wkey) or str(b.walls[i].art)=="": continue
			nook_nodes[wkey] = _make_prop("nook_wall",Vector2(b.walls[i].cell)*16.0+Vector2(8,15)+b.walls[i].offset,_season_art_id(str(b.walls[i].art)))
		if not b.chest.is_empty():
			var is_open = id in chests
			var ckey = "%s|chest|%s" % [id,"open" if is_open else "shut"]
			if not nook_nodes.has(ckey): nook_nodes[ckey] = _make_prop("nook_chest",Vector2(b.chest.cell)*16.0+Vector2(8,14),"old_chest_open" if is_open else "old_chest_closed")
		if id in done or big_nodes.has(id): continue
		var art = str(WorldObjects.row(str(b.kind)).get("art",[b.kind])[0])
		var prop = _make_prop(str(b.kind),World.big_foot(b),_season_art_id(art))
		prop.set_meta("big",id)
		big_nodes[id] = prop
	build_parent = before

## 身边够得着、障碍已打开、还没开过的旧宝箱（2026-11-17），没有返回空。
func _nearby_nook_chest() -> String:
	if area==World.FARM: return ""
	for b in World.big_obstacles(area):
		if b.chest.is_empty() or not str(b.id) in state.get("big_cleared",[]) or str(b.id) in state.get("big_chests",[]): continue
		if player.position.distance_to(Vector2(b.chest.cell)*TILE+Vector2(TILE/2.0,TILE/2.0))<=Map.REACH+8.0: return str(b.id)
	return ""

## 对着一块大障碍用斧头、镐子：工具不对、等级不够先在这里说（等级不够照星露谷弹回），够了交给会话 big_hit。
func _hit_big(id: String, tool_id: String) -> Dictionary:
	var b = World.big_by_id(id)
	var kind = str(b.kind)
	var name = WorldObjects.name_of(kind)
	var need: Array = WorldObjects.tools(kind)
	if not tool_id in need:
		tell(Loc.t("ui.use.obstacle_tool",{"obstacle":name,"tool":Loc.t("ui.tool.axe" if need==["axe"] else "ui.tool.pickaxe")}))
		return {"ok":false,"error":"wrong_tool"}
	var need_lv := WorldObjects.min_level(kind)
	if int(state.get("tool_levels",{}).get(tool_id,0))<need_lv:
		return {"ok":false,"error":"tool_too_weak","weak_text":Loc.t("ui.use.obstacle_tool_level",{"obstacle":name,"tool":Loc.t("ui.tool."+tool_id),"level":Loc.t("ui.tool.tier."+str(need_lv))}),
			"weak_target":_impact_target("big_hit",{"id":id})}
	return _command("big_hit",{"id":id,"tool_id":tool_id})

func _debris_key(tile: Vector2i) -> String:
	var key = WildDebris.key_of(area,tile)
	return key if state.get("debris",{}).has(key) else ""

func _hit_debris(key: String, tool_id: String) -> Dictionary:
	var kind = str(state.get("debris",{}).get(key,{}).get("kind",""))
	if not WildDebris.KINDS.has(kind): return {"ok":false,"error":"no_debris"}
	if WildDebris.KINDS[kind].get("hand",false) and tool_id!="hand":
		tell(Loc.t("ui.debris.hand_pick", {"name": str(WildDebris.KINDS[kind].name), "key": binds.key_only("interact")}))
		return {"ok":false,"error":"wrong_tool"}
	if tool_id!="hand" and not tool_id in WildDebris.KINDS[kind].tools:
		var need = WildDebris.KINDS[kind].tools
		tell(Loc.t("ui.debris.needs_tool", {"name": str(WildDebris.KINDS[kind].name), "tool": Loc.t("ui.tool.pickaxe" if need==["pickaxe"] else ("ui.tool.axe" if need==["axe"] else "ui.tool.scythe"))}))
		return {"ok":false,"error":"wrong_tool"}
	return _command("debris_hit",{"key":key,"tool_id":tool_id})

## 身边能用手捡的杂物（贝壳，2026-11-14）：够得着的里面最近的一个，没有返回空。
func _nearby_hand_debris() -> String:
	var best := ""; var best_d := INF
	for key in state.get("debris",{}):
		var rec = state.debris[key]
		if not WildDebris.KINDS.get(str(rec.get("kind","")),{}).get("hand",false): continue
		var dp = WildDebris.parse_key(str(key))
		if dp.is_empty() or str(dp.area)!=area: continue
		var d = player.position.distance_to(Vector2(dp.cell)*TILE+Vector2(TILE/2.0,TILE/2.0))
		if d<=Map.FORAGE_REACH and d<best_d: best = str(key); best_d = d
	return best

var _debris_seen = null  # 上次同步的杂物表（同一个就不再对一遍，2026-11-13 画面耗时）
var _debris_seen_key := 0
func _sync_debris() -> void:
	var spots: Dictionary = state.get("debris",{})
	var stubble: Dictionary = state.get("debris_stubble",{})
	if _art_season()!=_debris_look:
		_debris_look = _art_season()
		for nodes in [debris_nodes,stubble_nodes]:
			for key in nodes:
				if is_instance_valid(nodes[key]): nodes[key].queue_free()
			nodes.clear()
	# 2026-11-13 卡顿修复：视图每次都是新复制的，按对象比永远不同、每次都整层重对（约 4 毫秒）；改成按内容比。
	var debris_key = [spots, stubble].hash()
	if debris_key==_debris_seen_key and debris_nodes.size()==spots.size() and stubble_nodes.size()==stubble.size(): return
	_debris_seen_key = debris_key
	_debris_seen = spots
	_sync_debris_layer(debris_nodes,spots,true)
	_sync_debris_layer(stubble_nodes,stubble,false)

func _sync_debris_layer(nodes: Dictionary, spots: Dictionary, live: bool) -> void:
	for key in nodes.keys():
		if not spots.has(key) or not is_instance_valid(nodes[key]):
			if is_instance_valid(nodes[key]): nodes[key].queue_free()
			nodes.erase(key)
	for key in spots:
		if nodes.has(key): continue
		var p = WildDebris.parse_key(str(key))
		if p.is_empty() or not area_roots.has(str(p.area)): continue
		var before = build_parent
		build_parent = area_roots[str(p.area)]
		var at = Vector2(p.cell)*16.0+Vector2(8,12)
		var prop
		if live:
			var kind = str(spots[key].get("kind",""))
			prop = _make_prop(str(DEBRIS_PROP.get(kind,kind)),at,_debris_visual(str(key),kind,str(spots[key].get("art",""))))
			prop.set_meta("debris",key)
		else:
			prop = _make_prop("stubble",at,"stubble_winter" if _art_season()=="winter" else "stubble")
		build_parent = before
		nodes[key] = prop

func _debris_visual(key: String, kind: String, art_name: String) -> String:
	var season = _art_season()
	if kind in ["weeds","tallgrass","pasture_grass"]:
		return DEBRIS_SEASON[art_name] % season if season in ["autumn","winter"] and DEBRIS_SEASON.has(art_name) else art_name
	var pick = kind
	if kind=="pebble":
		var p = WildDebris.parse_key(key)
		var zone = "" if p.is_empty() else WildDebris.zone_at(str(p.area),p.cell)
		pick = "pebble_beach" if zone=="beach" else ("pebble_cave" if zone=="cave" else ("pebble_sulfur" if zone=="gravel" else ("pebble_river" if zone=="land" and _debris_by_water(str(p.area),p.cell) else "pebble")))
	if not DEBRIS_PICK.has(pick): return _season_art_id(art_name if catalog.assets.has(art_name) else str(WildDebris.KINDS.get(kind,{}).get("art",[art_name])[0]))
	var list: Array = DEBRIS_PICK[pick]
	return _season_art_id(str(list[absi(hash(key)) % list.size()]))  # 冬天有积雪版的换（沙滩卵石有，洞里的没有）

## 这格旁边（八邻格）有没有水（河、池塘、浅水）：野外水边的小石头画成河滩卵石（只换画面）。
func _debris_by_water(area_id: String, cell: Vector2i) -> bool:
	for dy in [-1,0,1]:
		for dx in [-1,0,1]:
			if dx==0 and dy==0: continue
			var n := WildDebris._cell_name(area_id,cell+Vector2i(dx,dy))
			if n.begins_with("深水") or n.begins_with("浅水"): return true
	return false

## 拿着野树种子（橡子、栗子、白果……）左键：种在够得着的最近一块砍光的空地上（2026-11-12，10 种野树）。
func _wild_plant() -> Dictionary:
	var wild = state.get("wild",{})
	var best = ""; var best_distance = Map.REACH
	for index in World.wood(area):
		if not World.active_wild_tree(area, index): continue
		var key = "%s|%d" % [area,index]
		if str(wild.get(key,{}).get("stage","tree"))!="empty": continue
		var at = session.tree_place(key)
		if player.position.distance_to(at.position)<=best_distance: best = key; best_distance = player.position.distance_to(at.position)
	if best=="":
		tell(Loc.t("ui.tree.wild_spot_required"))
		return {"ok":false,"error":"no_wild_spot"}
	# 名字先取好：种下最后一颗以后手里就空了（2026-11-15 修：原来种完最后一颗报脚本错误）
	var seed_id = str(held_id); var seed_name = _item_name(seed_id); var tree_name = str(Map.WILD_SPECIES.get(Map.seed_species(seed_id),{}).get("name",""))
	var done = _command("wild_plant",{"tree_key":best,"item_id":seed_id})
	if done.get("ok",false): tell(Loc.t("ui.tree.plant_wild_simple", {"seed": seed_name, "tree": tree_name}))
	return done

## 可砍伐的野树：按视图里的状态只显示大树、树桩、小树、小苗或冒芽其中一种（空地都不显示）。
var _wild_key := 0
func _sync_wild() -> void:
	var wild = state.get("wild",{})
	open_trees = []
	for key in wild:
		if str(wild[key].get("stage","")) in World.OPEN_TREE_STAGES: open_trees.append(str(key))
	# 2026-11-13 卡顿修复：野树的样子只取决于 wild 和地图节点，没变就不逐棵逐子节点重设（约 2～3 毫秒）。
	var wild_key = [wild, area_roots.values().map(func(n): return n.get_instance_id()), tile_maps.keys(), _art_season()].hash()
	if wild_key==_wild_key: return
	_wild_key = wild_key
	_sync_farm_trees(wild)
	for id in World.AREAS:
		if not area_roots.has(id): continue
		for index in World.wood(id):
			var node = area_roots[id].get_node_or_null("Tree_%d" % index)
			if node==null: continue
			var stage = str(wild.get("%s|%d" % [id,index],{}).get("stage","tree"))
			for child in node.get_children():
				if child.has_meta("wild_stage"): child.visible = str(child.get_meta("wild_stage"))==stage
		if tile_maps.has(id) and not World.wood(id).is_empty(): _sync_wild_sprites(id,wild)

## 推时钟；换了天（睡着、半夜累倒）就换地图、说一声、出日报（2026-11-11 从 _process 抽出来，矿层面板开着时也走）。
func _tick_clock(delta: float) -> void:
	var previous_day = int(state.get("day",0))
	var advanced = session.advance_time(delta*TIME_RATE,false)
	if not advanced.get("ok",false):
		tell(_error_text(advanced.get("error","time_failed")))
		show_pause_menu()
	# 时钟刻度（每过游戏内 10 分钟）：这一帧只推进时间、把顶栏分钟改过来；换天走完整同步，平常的刻度把取视图和应用到界面
	# 错开到下面两帧（_advance_tick_sync），每帧都不超过预算。
	var clock_now = session.clock_day_minute()
	if int(clock_now[0])==previous_day:
		# 分钟没变就什么都不碰：_hud_dirty 每帧置位会让顶栏、提示气泡、轮廓描边每帧都重算（约 2.5 毫秒）。
		if int(state.get("minute",-1))!=int(clock_now[1]):
			state["minute"] = int(clock_now[1])
			_hud_dirty = true
			if area=="shiomi_harbor": _sync_boat_trader()
		if _tick_sync_stage==0 and session.ledger!=null and session.ledger.get_instance_id()!=_view_revision: _tick_sync_stage = 1
		return
	_sync_view(false)
	if int(state.get("day",0))!=previous_day:
		if is_instance_valid(investigate_view) and investigate_view is MineView: investigate_view.queue_free()
		_apply_area()
		var unread = session.unread_letters()
		tell(Loc.t("ui.day.new_day")+(Loc.t("ui.day.unread_mail", {"n": unread}) if unread>0 else ""))
		show_day_report()
		_audio_day_end(false)
		_reveal_day()

## 图块地图上能砍的野树（2026-11-11 野外）：地图里画的“能砍的树”精灵按脚下那格对到 World.trees 的序号，
## 砍成树桩换树桩图，砍光不画；芽、小苗、小树（2026-11-15 起）画这种树自己的阶段图，地图上那棵大树不画；
## 挡路跟着走（砍光、冒芽能走，见 World.OPEN_TREE_STAGES）。
## 只对得上脚正好落在那一格的树：单棵的都对得上，成片林子边上约六成的格是旁边那棵的树冠盖着，画面不变（等美术按序号画 Tree_<序号>）。
const WILD_STUMP_ART = "res://assets/items/ftree_stages/ftree_01_stages_5_map_stump.png"
## 野树芽、小苗、小树的图（2026-11-15，art_work/wild_sprouts_20261115/，登记 config/art_variants.json 的 scenery:world_wildtree_<树种>_<阶段>）：
## 和大树同目录、同树种，各阶段沿用该树成熟时的缩放。
## 以前芽借果树的芽、小苗小树把大树缩到 0.4、0.7，2026-11-15 起不再这样。当季的图缺了用春天的（同 map_root.gd 换季），都缺就不画。
const WILD_STAGE_ART = "res://assets/map_world/%s/wildtree_%s_%s.png"
const WILD_STAGES = ["sprout","sapling","young"]
## 小苗、小树跟大树一样随风摆（树顶最多挪几个源像素；地图上的大树是 3），芽不摆。
const WILD_STAGE_SWAY = {"sapling":1.0,"young":2.0}
var open_trees: Array = []
var wild_sprites = {}  # 地图 → {序号: 地图里那棵树的精灵}
var wild_marks = {}  # "地图|序号" → 树桩、芽、小苗、小树的画面
var _wild_mark_fades = {}  # "地图|序号" → 这个画面在 tile_occluders 里的那一项 [节点, 范围]（小苗、小树人走到后面变淡）
var _stage_sway_mats = {}  # 摆幅 → 共用的摇摆材质

## 一种野树一个阶段当季的图（树种是 ClearMap.WILD_SPECIES 的编号）；没有为 ""。
func _wild_stage_art(species: String, stage: String) -> String:
	if not Map.WILD_SPECIES.has(species): return ""
	var art_name = str(Map.WILD_SPECIES[species].art)
	for season in [_art_season(),"spring"]:
		var path = WILD_STAGE_ART % [season,art_name,stage]
		if ResourceLoader.exists(path): return path
	return ""

## 一种野树当季的树桩图（2026-11-15 美术画了 10 种 × 四季，assets/map_world/<季节>/wildtree_<树种>_stump.png，画布底边正中是脚底；
## 原来全部借果树 01 樱桃的树桩 WILD_STUMP_ART，现在只在缺图时兜底）。农场开局的橡、枫、杉砍倒、开局的树桩也用它（_apply_farm_stump_art）。
func _wild_stump_art(species: String) -> String:
	var path = _wild_stage_art(species,"stump")
	return path if path!="" else WILD_STUMP_ART

## 树倒下从哪儿断（源像素，从树根往上）：这种树当季树桩图的切口那一排（不透明部分顶上往下约 15%，同树桩顶面椭圆的中线），
## 倒下的那截和原地的树桩接得上。树桩图和大树都按 1/4 画，源像素可以直接比。没有图时用表里的 fell.cut。
var _stump_cuts := {}
func _stump_cut_px(species: String) -> float:
	var path = _wild_stump_art(species)
	if not _stump_cuts.has(path):
		var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
		var cut := -1.0
		if tex!=null:
			var img = tex.get_image()
			if img!=null and not img.is_empty():
				var used: Rect2i = img.get_used_rect()
				cut = MapObject.root_of(tex).y-used.position.y-maxf(4.0,used.size.y*0.15)
		_stump_cuts[path] = cut
	return _stump_cuts[path]

## 这棵树的树种：种下的按种的树种，没种过的按地图上这一格的树种（World.wood）。
func _wild_tree_species(id: String, index: int, wild_entry: Dictionary) -> String:
	var planted = str(wild_entry.get("species",""))
	return planted if planted!="" else str(World.wood(id).get(index,""))

func _stage_sway(amplitude: float) -> ShaderMaterial:
	if not _stage_sway_mats.has(amplitude):
		var m = ShaderMaterial.new()
		m.shader = preload("res://tools/art/map_format/tree_sway.gdshader")
		m.set_shader_parameter("amplitude_px",amplitude)
		_stage_sway_mats[amplitude] = m
	return _stage_sway_mats[amplitude]
func _wild_sprites_of(id: String) -> Dictionary:
	if wild_sprites.has(id): return wild_sprites[id]
	var out = {}
	for o in area_roots[id].get_children():
		if not (o is Sprite2D and String(o.name).begins_with("美术_能砍的树")): continue
		var index = World.tree_index_at(id,Vector2(o.position.x,o.position.y-1.0))
		if index>=0 and not out.has(index): out[index] = o
	wild_sprites[id] = out
	return out

## 农场上种的野树（2026-11-15 照星露谷：野树种子能种在农场空地上）：按视图里每棵的段画——大树画这种树的图（同一季），
## 芽、小苗、小树用这种树自己的四季阶段图（同野外 _wild_stage_art），树桩用野外那张图；树脚对在格子中心往下 6（图里不透明部分的底边）。
## 挡路同野外（World.OPEN_TREE_STAGES）：冒芽能走过去，小苗、小树、大树、树桩挡树干那一格（farm_tree_blocks，_walkable 用）。
var farm_wild_nodes := {}  # "farm|<格编号>" → 画面
var farm_tree_blocks := {}  # 挡路的格 → true
var farm_tree_fades := []  # 加进 tile_occluders 的（人走到树后面变淡），重画时先全拿掉
func _sync_farm_trees(wild: Dictionary) -> void:
	farm_tree_blocks = {}
	for fade in farm_tree_fades:
		for id in tile_occluders: tile_occluders[id].erase(fade)
	farm_tree_fades = []
	if not area_roots.has(World.FARM): return
	var prefix = World.FARM+"|"
	for key in farm_wild_nodes.keys():
		if str(wild.get(key,{}).get("stage","empty"))=="empty":
			if is_instance_valid(farm_wild_nodes[key]): farm_wild_nodes[key].queue_free()
			farm_wild_nodes.erase(key)
	for key in wild:
		var stage = str(wild[key].get("stage","empty"))
		var tile = Map.tile_from_id(str(key).substr(prefix.length())) if str(key).begins_with(prefix) else Vector2i(-1,-1)
		if stage=="empty" or tile.x<0: continue
		if not stage in World.OPEN_TREE_STAGES: farm_tree_blocks[tile] = true
		var species = str(wild[key].get("species","oak"))
		var art_name = str(Map.WILD_SPECIES.get(species,Map.WILD_SPECIES.oak).art)
		# 2026-11-15 合并：芽、小苗、小树用这种树自己的四季阶段图（同野外，_wild_stage_art），不再借果树芽图、不再把大树缩小。
		var path = _wild_stump_art(species) if stage=="stump" else _wild_stage_art(species,stage) if stage in ["sprout","sapling","young"] else "res://assets/map_world/%s/wildtree_%s.png" % [_art_season(),art_name]
		if path=="" or not ResourceLoader.exists(path): path = "res://assets/map_world/spring/wildtree_%s.png" % art_name
		var node: Sprite2D = farm_wild_nodes.get(key)
		if not is_instance_valid(node):
			node = Sprite2D.new()
			node.name = "FarmTree_%d_%d" % [tile.x,tile.y]
			node.centered = false
			area_roots[World.FARM].add_child(node)
			farm_wild_nodes[key] = node
		node.position = Map.tile_center(tile)+Vector2(0,6)
		var k := _wild_scale(art_name)
		node.scale = Vector2(k,k)
		if node.get_meta("art","")!=path:
			node.texture = load(path) if ResourceLoader.exists(path) else null
			node.set_meta("art",path)
			if node.texture!=null:
				var used := Ruler.bounds(node.texture)
				node.offset = -Vector2(used.position.x+used.size.x/2.0,used.end.y-2)
		# 小苗以上人走到后面变淡到 0.55（同地图上的树，_update_tile_occlusion）
		if node.texture!=null and stage in ["sapling","young","tree"]:
			var fade = [node,Rect2(node.position+node.offset*k,Vector2(node.texture.get_size())*k)]
			tile_occluders[World.FARM] = tile_occluders.get(World.FARM,[])+[fade]
			farm_tree_fades.append(fade)

## 种下的树和地图上原来画的不是一种：换成这种树的图（同一季的 wildtree_<art>.png，图按 ClearMap.WILD_SPECIES 的 art，没画的先借相近的），
## 脚底对齐不变；没种过的照地图原图。
func _wild_species_art(tree: Sprite2D, species: String) -> void:
	if not tree.has_meta("map_art"): tree.set_meta("map_art",[tree.texture,tree.offset])
	var orig: Array = tree.get_meta("map_art")
	# 2026-11-12：按现在这张图的季节目录取（地图换季会把贴图换成 autumn/ 之类）；以前拿第一次记下的那张，换季后又被改回第一次的季节
	if species=="" or not Map.WILD_SPECIES.has(species) or tree.texture==null or orig[0]==null: return
	var path = "%s/wildtree_%s.png" % [str(tree.texture.resource_path).get_base_dir(),str(Map.WILD_SPECIES[species].art)]
	if not ResourceLoader.exists(path) or tree.texture.resource_path==path: return
	tree.texture = load(path)
	MapObject.anchor_tree(tree)  # 树根对着原来的脚底（2026-11-15，原来按图大小比例缩偏移，新图画布不同就错位）

func _sync_wild_sprites(id: String, wild: Dictionary) -> void:
	var sprites = _wild_sprites_of(id)
	for index in sprites:
		var key = "%s|%d" % [id,index]
		var entry: Dictionary = wild.get(key,{})
		var stage = str(entry.get("stage","tree"))
		var tree: Sprite2D = sprites[index]
		tree.visible = stage=="tree"
		_wild_species_art(tree,str(entry.get("species","")))
		var art = _wild_stump_art(_wild_tree_species(id,index,entry)) if stage=="stump" else _wild_stage_art(_wild_tree_species(id,index,entry),stage) if stage in WILD_STAGES else ""
		var mark: Sprite2D = wild_marks.get(key)
		if art=="":
			if is_instance_valid(mark): mark.visible = false
			if _wild_mark_fades.has(key): _wild_mark_fades[key][1] = Rect2()
			continue
		if not is_instance_valid(mark):
			mark = Sprite2D.new()
			mark.name = "WildMark_%d" % index
			mark.centered = false
			mark.position = tree.position
			mark.z_index = tree.z_index
			area_roots[id].add_child(mark)
			wild_marks[key] = mark
		# 按节点现在的贴图比（地图换季 map_root.gd 也会换摆设层里 /spring/ 的贴图），不对就换回这一阶段、这一季的图
		if mark.texture==null or mark.texture.resource_path!=art:
			mark.texture = load(art)
			mark.offset = -MapObject.root_of(mark.texture)  # 树桩、芽、小苗、小树的根和大树的根同一点（2026-11-15）
		mark.scale = tree.scale
		mark.set_meta("art",art)
		mark.material = _stage_sway(float(WILD_STAGE_SWAY[stage])) if WILD_STAGE_SWAY.has(stage) else null
		_wild_mark_fade(id,key,mark,stage)
		mark.visible = mark.texture!=null
	_sync_wild_shadows(id,sprites,wild)

## 野树的地面影子跟着阶段走（2026-11-15）：地图的影子是整张图一个节点画的（tools/art/map_grid/art_shadows.gd，林子朝南那排的树才有，
## 中心在树脚上方 2、半高 7），树倒了、长回芽小苗小树时原来那块大树影子还留在地上。现在：大树照原样，砍光不画，树桩和芽按摆设的影子
## （宽 80%、高 5、浓度 0.2），小苗、小树按大树的算法（宽 55%、浓度 0.3），高度随图高（美术标准 §12.4）；原来没影子的树要画时在后面补一项。
var _wild_shadow_slots = {}  # 地图 → {序号: [影子那一项的下标, 原来的 Vector4, 原来的浓度]}
func _sync_wild_shadows(id: String, sprites: Dictionary, wild: Dictionary) -> void:
	var shade = tile_maps[id].get_node_or_null("阴影/美术_影子") if tile_maps.has(id) else null
	if shade==null or not "shapes" in shade: return
	var shapes: PackedVector4Array = shade.shapes
	var alphas: PackedFloat32Array = shade.alphas
	while alphas.size()<shapes.size(): alphas.append(0.3)  # art_shadows.gd 缺的浓度按 0.3 画
	if not _wild_shadow_slots.has(id):
		var by_foot = {}
		for i in shapes.size():
			if absf(shapes[i].w-7.0)<0.01: by_foot[Vector2i(roundi(shapes[i].x),roundi(shapes[i].y+2.0))] = i
		var slots = {}
		for index in sprites:
			var i = int(by_foot.get(Vector2i(sprites[index].position),-1))
			if i>=0: slots[index] = [i,shapes[i],alphas[i]]
		_wild_shadow_slots[id] = slots
	var slots: Dictionary = _wild_shadow_slots[id]
	var changed = false
	for index in sprites:
		var key = "%s|%d" % [id,index]
		var stage = str(wild.get(key,{}).get("stage","tree"))
		var want: Array = [Vector4.ZERO,0.0]
		if stage=="tree":
			if not slots.has(index): continue
			var shadow: Vector4 = slots[index][1]
			if slots[index][2] > 0.0: shadow.z = sprites[index].texture.get_width()*sprites[index].scale.x*0.275
			want = [shadow,slots[index][2]]
		else:
			var mark: Sprite2D = wild_marks.get(key)
			if is_instance_valid(mark) and mark.visible and mark.texture!=null:
				var foot: Vector2 = sprites[index].position
				var w = mark.texture.get_width()*mark.scale.x
				var h = mark.texture.get_height()*mark.scale.y
				want = [Vector4(foot.x,foot.y-2.0,w*0.55/2.0,clampf(h*0.13,2.5,7.0)),0.3] if stage in ["sapling","young"] else [Vector4(foot.x,foot.y-1.0,w*0.4,2.5),0.2]
		if not slots.has(index):
			if float(want[1])<=0.0: continue
			shapes.append(want[0])
			alphas.append(0.0)
			slots[index] = [shapes.size()-1,Vector4.ZERO,0.0]
		var i = int(slots[index][0])
		if shapes[i]!=want[0] or not is_equal_approx(alphas[i],float(want[1])):
			shapes[i] = want[0]
			alphas[i] = float(want[1])
			changed = true
	if changed:
		shade.shapes = shapes
		shade.alphas = alphas
		shade.queue_redraw()

## 小苗、小树（一两格高）人走到后面时变淡，同地图上的树（map_object.gd 的 fade_rect，范围算法同 build_map_art.gd 的 _add）；
## 别的阶段范围清空（不变淡）。
func _wild_mark_fade(id: String, key: String, mark: Sprite2D, stage: String) -> void:
	var fade: Array = _wild_mark_fades.get(key,[])
	if fade.is_empty():
		fade = [mark,Rect2()]
		_wild_mark_fades[key] = fade
		tile_occluders[id] = tile_occluders.get(id,[])+[fade]
	fade[0] = mark
	var rect = Rect2()
	if stage in ["sapling","young"] and mark.texture!=null:
		var w = mark.texture.get_width()*mark.scale.x
		var h = mark.texture.get_height()*mark.scale.y
		rect = Rect2(mark.position+Vector2(-w*0.45,-h),Vector2(w*0.9,h-6.0))
	fade[1] = rect
	if rect.size==Vector2.ZERO: mark.modulate.a = 1.0

## 遗迹的废墟／修复两态画面（森林山门与惊蛰宫庙域）：按存档修复进度切换，只换画面不改挡路。
## 2026-11-11：石灯笼列修好后，夜里（18:00～6:00，和整屏调暗同一段）六盏石灯笼点亮；钟楼修好后人在御岳时 6:00、18:00 各敲一声钟。
## 农场小屋（2026-11-13 主管转用户：开局的房子太新，看不出爷爷奶奶走后荒了好些年）：房子 0 级时画破旧版 house_主角的家_旧.png（四季），
## 第一次升级（1 级）起换回整洁版。只换贴图，碰撞、门、升级规则和存档都不变；旧版图还没有时照旧画整洁版。
## 换季时地图按节点上记的春季原图换季节（tools/art/map_format/map_root.gd 的 _season_swap），所以这里改那条记录再按当季换上。
const FARMHOUSE_ART := "res://assets/map_world/spring/house_主角的家.png"
const FARMHOUSE_OLD_ART := "res://assets/map_world/spring/house_主角的家_旧.png"
var farmhouse_nodes := []
const BARN_ART_LV1 := "res://assets/map_world/spring/later_牧棚_1级.png"
const BARN_ART_LV2 := "res://assets/map_world/spring/later_牧棚_2级.png"
var barn_building_node: Sprite2D
var barn_shadow_node: Node2D
var _barn_fade_entry := []
func _sync_farm_barn() -> void:
	if not tile_maps.has("farm"): return
	var built := not bool(state.get("barn_old", false))
	if not built:
		if barn_building_node != null and is_instance_valid(barn_building_node): barn_building_node.visible = false
		if barn_shadow_node != null and is_instance_valid(barn_shadow_node): barn_shadow_node.visible = false
		if _barn_fade_entry.size() >= 2: _barn_fade_entry[1] = Rect2()
		return
	if barn_building_node == null or not is_instance_valid(barn_building_node):
		var decor = tile_maps["farm"].get_node_or_null("摆设")
		if decor == null: return
		barn_building_node = Sprite2D.new()
		barn_building_node.name = "BarnBuilding"
		barn_building_node.set_script(MapObject)
		barn_building_node.centered = false
		barn_building_node.scale = Vector2(0.25, 0.25)
		barn_building_node.position = Map.BARN_WORLD_POS
		decor.add_child(barn_building_node)
		_barn_fade_entry = [barn_building_node, Rect2()]
		tile_occluders["farm"] = tile_occluders.get("farm", []) + [_barn_fade_entry]
	if barn_shadow_node == null or not is_instance_valid(barn_shadow_node):
		var shadows = tile_maps["farm"].get_node_or_null("阴影")
		if shadows != null:
			barn_shadow_node = ArtShadows.new()
			barn_shadow_node.name = "BarnShadow"
			barn_shadow_node.shapes = PackedVector4Array([Vector4(Map.BARN_WORLD_POS.x, Map.BARN_WORLD_POS.y, 87.4, 9.0)])
			barn_shadow_node.alphas = PackedFloat32Array([0.45])
			shadows.add_child(barn_shadow_node)
	var expanded := int(state.get("livestock", {}).get("capacity", 0)) >= 12
	var want := BARN_ART_LV2 if expanded and ResourceLoader.exists(BARN_ART_LV2) else BARN_ART_LV1
	var season_path := want.replace("/spring/", "/%s/" % _art_season())
	var target_path := season_path if ResourceLoader.exists(season_path) else want
	if barn_building_node.texture == null or barn_building_node.texture.resource_path != target_path:
		var tex: Texture2D = load(target_path)
		barn_building_node.texture = tex
		if tex != null:
			var w := tex.get_width() / 4.0
			var h := tex.get_height() / 4.0
			barn_building_node.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
			barn_building_node.fade_rect = Rect2(-w * 0.45, -h, w * 0.9, h - 6.0)
	if _barn_fade_entry.size() >= 2:
		_barn_fade_entry[1] = Rect2(barn_building_node.position + barn_building_node.fade_rect.position, barn_building_node.fade_rect.size) if barn_building_node.fade_rect.size != Vector2.ZERO else Rect2()
	barn_building_node.visible = true
	if barn_shadow_node != null and is_instance_valid(barn_shadow_node): barn_shadow_node.visible = true
const GREENHOUSE_OLD_ART := "res://assets/map_world/spring/house_旧温室.png"
const GREENHOUSE_FIXED_ART := "res://assets/map_farm/spring/house_tiles_greenhouse.png"
var greenhouse_nodes := []
const SHOP_STREET_MARKET_BLOCKS := [
	Rect2(866, 696, 54, 22),
	Rect2(936, 696, 54, 22),
	Rect2(920, 704, 16, 14),
	Rect2(866, 755, 54, 22),
	Rect2(936, 755, 54, 22),
	Rect2(920, 761, 16, 14),
]

func _shop_street_market_open() -> bool:
	if not started: return false
	var m := _merchant("saturday_market")
	return not m.is_empty() and bool(m.get("open", false)) and str(m.get("locked_reason", "")) == ""

func _shop_street_market_blocks(pos: Vector2) -> bool:
	if not _shop_street_market_open(): return false
	for r in SHOP_STREET_MARKET_BLOCKS:
		if (r as Rect2).has_point(pos) and (player == null or not (r as Rect2).has_point(player.position)):
			return true
	return false

func _sync_shop_street_market() -> void:
	if not tile_maps.has("shop_street"): return
	var market = tile_maps["shop_street"].get_node_or_null("摆设/早市")
	if market != null: market.visible = _shop_street_market_open()

func _sync_farmhouse() -> void:
	if not tile_maps.has("farm"): return
	if farmhouse_nodes.is_empty():
		var stack: Array = [tile_maps["farm"]]
		while not stack.is_empty():
			var n = stack.pop_back()
			stack.append_array(n.get_children())
			if n is Sprite2D and n.texture != null and str(n.get_meta("spring_texture", n.texture.resource_path)) == FARMHOUSE_ART:
				farmhouse_nodes.append(n)
	var want := FARMHOUSE_OLD_ART if World.home_level <= 0 and ResourceLoader.exists(FARMHOUSE_OLD_ART) else FARMHOUSE_ART
	for node in farmhouse_nodes:
		if not is_instance_valid(node) or str(node.get_meta("spring_texture", "")) == want and node.texture != null: continue
		node.set_meta("spring_texture", want)
		var path := want.replace("/spring/", "/%s/" % _art_season())
		node.texture = load(path if ResourceLoader.exists(path) else want)

func _sync_greenhouse_art() -> void:
	if not tile_maps.has("farm"): return
	if greenhouse_nodes.is_empty():
		var stack: Array = [tile_maps["farm"]]
		while not stack.is_empty():
			var n = stack.pop_back()
			stack.append_array(n.get_children())
			if n is Sprite2D and n.texture != null and str(n.get_meta("spring_texture", n.texture.resource_path)) == GREENHOUSE_OLD_ART:
				greenhouse_nodes.append(n)
	var repaired := bool(state.get("greenhouse", {}).get("repaired", false))
	var want := GREENHOUSE_FIXED_ART if repaired and ResourceLoader.exists(GREENHOUSE_FIXED_ART) else GREENHOUSE_OLD_ART
	for node in greenhouse_nodes:
		if not is_instance_valid(node): continue
		var season_path := want.replace("/spring/", "/%s/" % _art_season())
		var target_path := season_path if ResourceLoader.exists(season_path) else want
		if str(node.get_meta("spring_texture", "")) == want and node.texture != null and node.texture.resource_path == target_path: continue
		node.set_meta("spring_texture", want)
		node.texture = load(target_path)
		if want == GREENHOUSE_FIXED_ART:
			node.offset = Vector2(-288, -320)
			node.scale = Vector2(0.25 * 736.0 / 576.0, 0.25 * 736.0 / 576.0)
		else:
			node.offset = Vector2(-368, -470)
			node.scale = Vector2(0.25, 0.25)

func _sync_ruins() -> void:
	if not is_inside_tree(): return
	var done := {}
	for r in state.get("progression",{}).get("regions",[]):
		if r.get("restored",false): done[str(r.id)] = true
	for node in get_tree().get_nodes_in_group("ruin_art"):
		node.visible = (str(node.get_meta("ruin_show"))=="restored") == done.has(str(node.get_meta("ruin")))
	var minute = int(state.get("minute",360))
	for light in ruin_lights:
		if is_instance_valid(light): light.visible = done.has("ruin_10") and (minute>=1080 or minute<360)
	_ruin_bell(done.has("ruin_07"),int(state.get("day",1)),minute)
	_sync_ruin_cage()

## 惊蛰宫修好后的样子（2026-11-11，主管定：把 11-08 画好的修好建筑四季图放进游戏，不再画红方块）。
## 8 座建筑（山门、拜殿、本殿、西回廊、东回廊、钟楼、宝物殿、后山小祠）的图是 assets/map_world/<季节>/later_惊蛰宫<名>.png，
## 照地图房子的放法（tools/art/map_grid/build_map_art.gd 的 _add：脚底在占地下沿正中、像素 ÷ 4、人走到后面变半透明）放进摆设层，
## 换季由地图的 set_season 换（贴图路径带 /spring/）；落地影子照房子画横向椭圆。废墟的遗址地面和断柱、柱础、碎瓦、倒梁按所在的格归到那一处。
## 两边都进 ruin_art 组，_sync_ruins 按修复进度切换，只换画面、不改哪里能走（占地本来就挡路）。
## 参道、庭院、石灯笼列没有修好图（地图上本来画的是完好的路面、庭院、灯笼）：修好前盖灰、修好后去掉灰，木牌挂注连绳（_draw_ruins）。
const RUIN_BUILDING_ART := "res://assets/map_world/spring/later_惊蛰宫%s.png"
const RUIN_DEBRIS := ["prop_断柱", "prop_柱础", "prop_碎瓦", "prop_倒梁"]
const RUIN_LANTERN := "prop_石灯笼"
## 参道、庭院、石灯笼列没修好时盖在地面上的废墟图，和石灯笼列六盏没修好时换上的断石灯笼（2026-11-12 美术会话切的，出图记录 art_work/jingzhe_grounds_20261111/）。
const RUIN_GROUND_ART := "res://assets/map_world/spring/ruin_惊蛰宫%s.png"
const RUIN_LANTERN_BROKEN := "res://assets/map_world/spring/ruin_石灯笼_%d.png"
const RUIN_LANTERN_KINDS := 3
var ruin_lights: Array = []
var ruin_bells := 0
var _bell_clock := [0, 0]

func _build_ruin_art(map: Node2D) -> void:
	var objects: Node2D = map.get_node("摆设")
	var shadows: Node2D = map.get_node_or_null("阴影") if map.get_node_or_null("阴影")!=null else map.get_node("贴地")
	for id in MainStory.RUINS:
		if not _ruin_has_art(id): continue
		var tex: Texture2D = load(RUIN_BUILDING_ART % str(MainStory.RUINS[id].name))
		var box := _ruin_box(id)
		var s := Sprite2D.new()
		s.set_script(MapObject)
		s.name = "修好_"+id
		s.texture = tex
		s.centered = false
		s.scale = Vector2(0.25,0.25)
		s.offset = Vector2(-tex.get_width()/2.0,-tex.get_height())
		s.position = Vector2((box.position.x+box.size.x/2.0)*16.0,box.end.y*16.0)
		var w = tex.get_width()/4.0
		var h = tex.get_height()/4.0
		s.fade_rect = Rect2(-w*0.45,-h,w*0.9,h-6.0)
		_ruin_tag(s,id,"restored")
		objects.add_child(s)
		var shade := Node2D.new()
		shade.name = "修好影子_"+id
		shade.position = s.position
		shade.draw.connect(_draw_ruin_shadow.bind(shade,w*0.5*0.95))
		_ruin_tag(shade,id,"restored")
		shadows.add_child(shade)
	for f in map.get_node("贴地").get_children():
		if String(f.name).begins_with("美术_遗址_") and "cells" in f and f.cells.size()>0:
			var id = _ruin_at(Vector2i(f.cells[0]))
			if _ruin_has_art(id): _ruin_tag(f,id,"ruin")
	_build_ruin_cage(objects)
	# 参道、庭院、石灯笼列（2026-11-12）：没修好时在“贴地”层盖一张废墟地面图，修好后撤掉，露出地图本来的石板和泥地。
	# 画布比占地四周各大 16 像素（放探出去的碎石和草），所以左上角在占地左上角往外 4 个世界单位。只是画面，不改哪里能走。
	for id in MainStory.RUINS:
		var ground_path = RUIN_GROUND_ART % str(MainStory.RUINS[id].name)
		if not MainStory.RUINS[id].get("ground",false) or not ResourceLoader.exists(ground_path): continue
		var ground := Sprite2D.new()
		ground.name = "废墟_"+id
		ground.texture = load(ground_path)
		ground.centered = false
		ground.scale = Vector2(0.25,0.25)
		ground.position = Vector2(_ruin_box(id).position)*16.0-Vector2(4,4)
		_ruin_tag(ground,id,"ruin")
		map.get_node("贴地").add_child(ground)
	var lantern_no := 0
	var glow = load("res://tools/art/map_format/map_daynight.gd")._glow_texture()
	for o in objects.get_children():
		if not o is Sprite2D or o.texture==null: continue
		var file = o.texture.resource_path.get_file().get_basename()
		var id = _ruin_at(Vector2i(floori(o.position.x/16.0),floori((o.position.y-1.0)/16.0)))
		if file in RUIN_DEBRIS and _ruin_has_art(id): _ruin_tag(o,id,"ruin")
		elif file==RUIN_LANTERN and id=="ruin_10":
			# 2026-11-12：没修好时这盏藏起来，同一位置放一盏断的（歪倒、断成两截、只剩半截，六盏轮流用）；修好后换回原来的。断的不点灯。
			var broken_path = RUIN_LANTERN_BROKEN % (lantern_no%RUIN_LANTERN_KINDS+1)
			lantern_no += 1
			if ResourceLoader.exists(broken_path):
				var broken := Sprite2D.new()
				broken.name = "断石灯笼_%d" % lantern_no
				broken.texture = load(broken_path)
				broken.centered = false
				broken.scale = Vector2(0.25,0.25)
				broken.offset = Vector2(-broken.texture.get_width()/2.0,-broken.texture.get_height())
				broken.position = o.position
				_ruin_tag(broken,id,"ruin")
				objects.add_child(broken)
				_ruin_tag(o,id,"restored")
			# 灯笼里的火：暖黄色柔光（地图格式“路灯光”的颜色，小一圈），亮在灯笼火袋的高度。
			var light := PointLight2D.new()
			light.name = "石灯笼光"
			light.texture = LightKit.light_texture()
			light.texture_scale = 34.0*2.0/float(light.texture.get_width())  # 光斑图宽（2026-11-17 换成 256 像素的平滑光斑）
			light.color = Color(1.0,0.82,0.5)
			light.energy = 1.2
			light.set_script(FlickerLight)  # 石灯笼里是火：照亮的范围跟着火苗跳（2026-11-17 光照整改）
			light.position = o.position+Vector2(0,-o.texture.get_height()/4.0*0.6)
			light.visible = false
			map.add_child(light)
			ruin_lights.append(light)

## 东回廊挂虫笼（2026-11-19，缺图总表 Q08，挂点暂定）：修好后西侧檐下挂一只镂空木笼，笼里是这周小澄换上的会叫的虫
## （MainStory.cage_of_week，用这种虫的物品图缩小），虫在笼里轻轻上下动；笼子画在虫前面，木条挡在虫身上。只是画面，不挡路。
const RUIN_CAGE_ART := "res://assets/map_world/spring/later_惊蛰宫东回廊_虫笼.png"
var ruin_cage_bug: Sprite2D = null
var ruin_cage_week := ""

func _build_ruin_cage(objects: Node2D) -> void:
	ruin_cage_bug = null
	ruin_cage_week = ""
	if not _ruin_has_art("ruin_06") or not ResourceLoader.exists(RUIN_CAGE_ART): return
	var box := _ruin_box("ruin_06")
	var cage := Node2D.new()
	cage.name = "修好_ruin_06_虫笼"
	# 回廊图宽 72 世界单位、以占地中线为中；笼挂在西侧檐下、木牌那一格的高度，脚底 y 用来排前后
	cage.position = Vector2((box.position.x+box.size.x/2.0)*16.0-30.0,30.0*16.0+8.0)
	var bug := Sprite2D.new()
	bug.name = "虫"
	bug.position = Vector2(0,-9)
	cage.add_child(bug)
	var front := Sprite2D.new()
	front.name = "笼"
	front.texture = load(RUIN_CAGE_ART)
	front.scale = Vector2(0.25,0.25)
	front.offset = Vector2(0,-front.texture.get_height()/2.0)
	cage.add_child(front)
	var bob := bug.create_tween().set_loops()
	bob.tween_property(bug,"position:y",-10.5,0.9).set_trans(Tween.TRANS_SINE)
	bob.tween_property(bug,"position:y",-9.0,0.9).set_trans(Tween.TRANS_SINE)
	_ruin_tag(cage,"ruin_06","restored")
	objects.add_child(cage)
	ruin_cage_bug = bug

func _sync_ruin_cage() -> void:
	if ruin_cage_bug==null or not is_instance_valid(ruin_cage_bug): return
	var singer := MainStory.cage_of_week(int(state.get("day",1)))
	if singer==ruin_cage_week: return
	ruin_cage_week = singer
	var id := GameConfig.item_id_by_name(singer)
	var tex: Texture2D = _item_icon(id) if id!="" else null
	ruin_cage_bug.texture = tex
	if tex!=null: ruin_cage_bug.scale = Vector2.ONE*Ruler.fit(Vector2(Ruler.bounds(tex).size),_map_bug_target(singer))

func _ruin_tag(node: Node, id: String, show: String) -> void:
	node.add_to_group("ruin_art")
	node.set_meta("ruin",id)
	node.set_meta("ruin_show",show)

func _ruin_has_art(id: String) -> bool:
	return MainStory.RUINS.has(id) and not MainStory.RUINS[id].get("ground",false) and ResourceLoader.exists(RUIN_BUILDING_ART % str(MainStory.RUINS[id].name))

## 这一格属于哪一处废墟（不属于为空）。
func _ruin_at(cell: Vector2i) -> String:
	for id in MainStory.RUINS:
		for r in MainStory.RUINS[id].cells:
			if Rect2i(int(r[0]),int(r[1]),int(r[2]),int(r[3])).has_point(cell): return id
	return ""

## 一处废墟占的整块范围（山门是两块，合起来算）。
func _ruin_box(id: String) -> Rect2i:
	var box := Rect2i()
	for r in MainStory.RUINS[id].cells:
		var rect := Rect2i(int(r[0]),int(r[1]),int(r[2]),int(r[3]))
		box = rect if box.size==Vector2i.ZERO else box.merge(rect)
	return box

## 修好建筑的落地影子：和地图房子一样的横向椭圆（美术标准 §12.4，三圈由外往里叠）。
func _draw_ruin_shadow(node: Node2D, rx: float) -> void:
	for k in 3:
		var f = 1.0-k*0.22
		var pts := PackedVector2Array()
		for i in 20:
			var t = TAU*i/20.0
			pts.append(Vector2(cos(t)*rx*f,sin(t)*9.0*f))
		node.draw_colored_polygon(pts,Color(0.05,0.12,0.08,0.45*0.34))

## 钟楼的早晚钟（修好钟楼的过场“往后早上六点、傍晚六点，我来敲”，守一的日程 2026-11-07 就有）：人在御岳、时间走过 6:00 或 18:00 敲一声。
func _ruin_bell(open: bool, day: int, minute: int) -> void:
	var last: Array = _bell_clock
	_bell_clock = [day,minute]
	if not open or area!=MainStory.RUIN_AREA or int(last[0])!=day: return
	for at in [360,1080]:
		if int(last[1])<at and minute>=at:
			ruin_bells += 1
			var a = _audio()
			if a!=null: a.sfx("temple_bell",-6.0)

## Burnt trees replace their tree picture with the registered burnt-wood version (art interface).
var _burnt_trees_key := 0
func _sync_burnt() -> void:
	var lightning = state.get("lightning",{})
	var burnt = lightning.get("burnt",{})
	for key in burnt_nodes.keys():
		if not burnt.has(key):
			burnt_nodes[key].queue_free(); burnt_nodes.erase(key)
	for key in burnt:
		if burnt_nodes.has(key): continue
		var at = session.tree_place(str(key))
		if at.area=="" or not area_roots.has(at.area): continue
		var node = Node2D.new()
		node.name = "Burnt_"+str(key).replace("|","_").replace(":","_")
		node.position = at.position
		node.draw.connect(_draw_burnt.bind(node))
		area_roots[at.area].add_child(node)
		burnt_nodes[key] = node
	# 2026-11-13 卡顿修复：原来每次同步都把所有地图的每棵树按名字找一遍（约 3 毫秒）；烧掉、移走的树和地图节点都没变时跳过。
	var trees_key = [burnt.keys(), lightning.get("removed",{}).keys(), area_roots.values().map(func(n): return n.get_instance_id())].hash()
	if trees_key==_burnt_trees_key: return
	_burnt_trees_key = trees_key
	for id in World.AREAS:
		if id==World.FARM or not area_roots.has(id): continue
		for index in World.trees(id).size():
			var tree = area_roots[id].get_node_or_null("Tree_%d" % index)
			var key = "%s|%d" % [id,index]
			if tree!=null: tree.visible = not burnt.has(key) and not lightning.get("removed",{}).has(key)

## Wind drops through the art interface: branches use scenery:branch, ground items their own content art.
func _sync_wind() -> void:
	var drops = {}
	for drop in state.get("wind_drops",[]): drops[str(drop.id)] = drop
	for id in wind_nodes.keys():
		if not drops.has(id):
			wind_nodes[id].queue_free(); wind_nodes.erase(id)
	for id in drops:
		if wind_nodes.has(id) or not area_roots.has(str(drops[id].area)): continue
		var node = Node2D.new()
		node.name = "Wind_"+id.replace("|","_")
		node.position = Vector2(drops[id].x,drops[id].y)
		var object_id = "scenery:branch" if drops[id].kind=="branch" else str(drops[id].get("content_id",""))
		node.draw.connect(_draw_wind.bind(node,object_id))
		area_roots[str(drops[id].area)].add_child(node)
		wind_nodes[id] = node

func _draw_wind(node: Node2D, object_id: String) -> void:
	if not _art_loaded: return
	var visual = art.visual_cached(object_id,{"usage":"map","season":_art_season()})
	var factor := Ruler.small_variant(visual)
	ContentSprite.draw_ground_shadow(node,Vector2.ZERO,visual,factor)
	ContentSprite.draw_variant(node,Vector2.ZERO,visual,elapsed,factor)

## 宠物跟随（用户 2026-11-02；先用简单图形占位，等正式美术）：跟在身后；会捡拾的把附近的收集品叼给你，
## 会寻宝的走近埋点会停下刨土、转圈，过去按 E 调查挖出来。
const PET_SNIFF = 120.0
var pet_node: Node2D
var pet_task = {}
var pet_scan = 0.0
func _pet_follows() -> bool:
	return state.get("livestock",{}).get("pet",{}).get("follow",false)
func _update_pet(delta: float) -> void:
	var on = _pet_follows()
	pet_node.visible = on
	if not on:
		pet_task = {}
		# 不跟着时趴在宠物窝（2026-11-11：原来不跟着就看不见，窗口写“在家门口等你”却找不到它）；下雨天在屋里，不画。
		var pet = state.get("livestock",{}).get("pet",{})
		if area==World.FARM and not pet.is_empty() and not pet.get("indoors",false):
			pet_node.visible = true
			pet_node.position = Map.farm_point("宠物窝")
			pet_node.queue_redraw()
		return
	var behind = player.position-player.facing*14.0
	var goal = pet_task.at if not pet_task.is_empty() else behind
	var gap = goal-pet_node.position
	var speed = 150.0 if not pet_task.is_empty() else maxf(60.0,gap.length()*3.0)
	if gap.length()>2.0: pet_node.position += gap.normalized()*minf(gap.length(),speed*minf(delta,0.1))
	if pet_task.is_empty() and pet_node.position.distance_to(player.position)>200.0: pet_node.position = behind
	pet_node.queue_redraw()
	if pet_task.is_empty():
		pet_scan -= delta
		if pet_scan<=0.0:
			pet_scan = 0.5
			_pet_look_around()
	elif pet_task.kind=="pickup" and pet_node.position.distance_to(pet_task.at)<=3.0:
		var task = pet_task
		pet_task = {}
		if player.position.distance_to(task.at)>float(state.get("pet_reach",0.0)): return
		var picked = _command(task.action,task.args)
		if picked.get("ok",false): tell(Loc.t("ui.pet.brought_item", {"name": str(state.livestock.pet.name), "item": _item_name(str(picked.result.items[0].id))}))
	elif pet_task.kind=="treasure":
		if not state.get("pet_treasures",[]).any(func(t): return str(t.id)==pet_task.id) or player.position.distance_to(pet_task.at)>260.0: pet_task = {}
func _pet_look_around() -> void:
	if area=="home": return
	var reach = float(state.get("pet_reach",0.0))
	var best = {}
	var best_gap = reach
	if reach>0.0:
		for id in Map.FORAGE_SPOTS:
			if Map.forage_area(id)==area and _forage_point(id).get("available",false) and player.position.distance_to(Map.forage_spot(id))<=best_gap:
				best_gap = player.position.distance_to(Map.forage_spot(id))
				best = {"kind":"pickup","action":"forage_gather","args":{"spot_id":id},"at":Map.forage_spot(id)}
		for drop in state.get("wind_drops",[]):
			var at = Vector2(drop.x,drop.y)
			if str(drop.area)==area and player.position.distance_to(at)<=best_gap:
				best_gap = player.position.distance_to(at)
				best = {"kind":"pickup","action":"wind_pick","args":{"drop_id":str(drop.id)},"at":at}
	if not best.is_empty():
		pet_task = best
		return
	for spot in state.get("pet_treasures",[]):
		var at = Vector2(spot.x,spot.y)
		if str(spot.area)==area and player.position.distance_to(at)<=PET_SNIFF:
			pet_task = {"kind":"treasure","id":str(spot.id),"at":at}
			tell(Loc.t("ui.pet.dig_hint", {"name": str(state.livestock.pet.name)}))
			return
func _draw_pet_follower() -> void:
	var pet = state.get("livestock",{}).get("pet",{})
	if pet.is_empty(): return
	var fur = Color("a0703c") if str(pet.kind)=="dog" else Color("8f8a86")
	var digging = pet_task.get("kind","")=="treasure" and pet_node.position.distance_to(pet_task.at)<=3.0
	var hop = absf(sin(elapsed*12.0))*2.0 if digging else 0.0
	var side = 1.0
	if digging: side = -1.0 if int(elapsed*3.0)%2==0 else 1.0
	elif not pet_task.is_empty(): side = -1.0 if pet_task.at.x<pet_node.position.x else 1.0
	elif player.position.x<pet_node.position.x: side = -1.0
	# 2026-11-11 换成正式图（猫是三花猫、狗是柴犬，品种还没进存档）：走动时播走路帧（按移动方向取行），停下坐着，刨土时用刨土那格
	var pet_art: Dictionary = CreatureArt.pet(str(pet.kind))
	if not pet_art.is_empty():
		var moved: Vector2 = pet_node.position-pet_node.get_meta("last_pos",pet_node.position)
		pet_node.set_meta("last_pos",pet_node.position)
		if moved.length()>0.02: pet_node.set_meta("moving_until",elapsed+0.12)
		var foot := Vector2(0,-hop)
		var pose := "walk"
		var row := 0
		var col := 0
		if digging and pet_art.has("act"):
			pose = "act"
			row = 1
		elif elapsed<float(pet_node.get_meta("moving_until",0.0)):
			if moved.length()>0.02: pet_node.set_meta("walk_row",(0 if moved.y>0.0 else 1) if absf(moved.y)>absf(moved.x)*1.5 else (2 if moved.x<0.0 else 3))
			row = int(pet_node.get_meta("walk_row",3))
			col = int(elapsed*8.0)%4
		elif pet_art.has("act"): pose = "act"
		CreatureArt.draw_cell(pet_node,pet_art,pose,col,row,foot,pose=="act" and side<0)
		_pet_foot = CreatureArt.footprint(Vector2.ZERO,CreatureArt.cell_size(pet_art,pose,col,row))
		if digging: _draw_pet_dig(pet_node,elapsed,-6-CreatureArt.cell_size(pet_art).y-hop)
		return
	pet_node.draw_rect(Rect2(-6,-1,12,2),Color(0,0,0,0.18))
	pet_node.draw_rect(Rect2(-5,-7-hop,10,6),fur)
	pet_node.draw_circle(Vector2(5*side,-9-hop),3.5,fur)
	if str(pet.kind)=="dog": pet_node.draw_rect(Rect2(5*side-(3 if side>0 else 0),-13-hop,3,3),fur.darkened(0.3))
	else: pet_node.draw_colored_polygon(PackedVector2Array([Vector2(5*side-3,-11-hop),Vector2(5*side-1,-15-hop),Vector2(5*side+1,-11-hop)]),fur.darkened(0.2))
	pet_node.draw_circle(Vector2(6.5*side,-9.5-hop),0.8,Color("2a2018"))
	pet_node.draw_line(Vector2(-5*side,-6-hop),Vector2(-8*side,-10-hop+sin(elapsed*8.0)),fur.darkened(0.2),1.5)
	if digging: _draw_pet_dig(pet_node,elapsed,-18-hop)
## 宠物刨土（2026-11-15 换成画好的图，原来程序画三粒褐点和黄色“!”字）：脚下循环播刨土扬尘 dig_dust.png（4 帧、每帧 96 见方、
## 锚点 [48, 92]、按 1/4 画），头顶是钓鱼那套的感叹号 fm_exclaim（不写字）。top 是头顶的 y。
const PET_DIG_ART := "res://assets/map_format/fx/dig_dust.png"
const PET_DIG_MARK := "res://assets/minigames/fishing/ui/fm_exclaim.png"
func _draw_pet_dig(node: Node2D, elapsed: float, top: float) -> void:
	if ResourceLoader.exists(PET_DIG_ART):
		var dust: Texture2D = load(PET_DIG_ART)
		var f = int(elapsed*10.0)%4
		node.draw_texture_rect_region(dust,Rect2(-Vector2(48,92)/4.0,Vector2(96,96)/4.0),Rect2(f*96,0,96,96))
	if ResourceLoader.exists(PET_DIG_MARK):
		var ex: Texture2D = load(PET_DIG_MARK)
		var h = 9.0+absf(sin(elapsed*5.0))*1.0
		var w = h*ex.get_width()/ex.get_height()
		node.draw_texture_rect(ex,Rect2(Vector2(-w*0.5,top-h-1.0),Vector2(w,h)),false)
func _nearby_wind() -> String:
	for drop in state.get("wind_drops",[]):
		if str(drop.area)==area and player.position.distance_to(Vector2(drop.x,drop.y))<=Map.FORAGE_REACH: return str(drop.id)
	return ""

## 档案 §9 加工设备: devices and a ready product above them, both through the art interface.
func _sync_machines() -> void:
	_machine_bases.clear()
	_gh_machine_bases.clear()
	var placed = {}
	for machine in state.get("machines",[]): placed[str(machine.plot_id)] = machine
	for plot in machine_nodes.keys():
		if not placed.has(plot):
			machine_nodes[plot].queue_free(); machine_nodes.erase(plot)
	for plot in placed:
		var spot := Map.machine_spot(plot)
		var target_area := str(spot.get("area", World.FARM))
		var tile: Vector2i = spot.get("tile", Map.tile_from_id(plot))
		var parent_root: Node = area_roots.get(target_area, area_roots[World.FARM])
		if not machine_nodes.has(plot):
			var node = Node2D.new()
			node.name = "Machine_"+plot.replace(":","_")
			node.position = Map.tile_center(tile)+Vector2(0,Map.TILE/2.0)
			node.draw.connect(_draw_machine.bind(node,plot))
			parent_root.add_child(node)
			machine_nodes[plot] = node
		elif machine_nodes[plot].get_parent() != parent_root:
			machine_nodes[plot].reparent(parent_root, false)
		_refresh_machine(machine_nodes[plot],placed[plot])

func _machine_at(plot: String) -> Dictionary:
	for machine in state.get("machines",[]):
		if machine.plot_id==plot: return machine
	return {}

## 开关灯、院子摆件也转换为地图图的同一套脚底锚点和帧尺寸。
func _device_texture(path: String) -> Dictionary:
	if path=="" or not ResourceLoader.exists(path): return {}
	if not _decor_art_tex.has(path): _decor_art_tex[path] = load(path)
	var tex: Texture2D = _decor_art_tex[path]
	var size := tex.get_size()
	return {"texture":tex,"variant":{"usage":"map"},"canvas_px":size,"display_size":size/4.0,"anchor_px":Vector2(size.x*0.5,size.y)}

func _device_visual(machine: Dictionary, model: String) -> Dictionary:
	var device := str(machine.device)
	if FurnitureSwitch.saved(device):
		var base := _switch_base_art(device)
		if base!="":
			var on := FurnitureSwitch.is_on(state.get("furniture_on",{}),"m:"+str(machine.plot_id),device)
			var lit := FurnitureSwitch.shows_on(device,on,MapEnv.minute)
			var switched := _device_texture(FurnitureSwitch.art_path(device,base,lit))
			if not switched.is_empty(): return switched
	var id := str(machine.content_id) if machine.get("content_id")!=null else "scenery:"+device
	if Config.Catalog.legacy_art(device).has("map"): id = Config.Catalog.legacy_art_id(device)
	var query := {"usage":"map","season":_art_season()}
	if model=="machine" and machine.get("busy",false): query.stage = "done" if machine.ready else "working"
	var visual: Dictionary = art.visual_cached(id,query)
	if visual.get("variant",{}).is_empty():
		var decor := _device_texture(str(Config.DECOR.get(device,{}).get("art","")))
		if not decor.is_empty(): return decor
	return visual

func _refresh_machine(node: Node2D, machine: Dictionary) -> void:
	if not _art_loaded: return
	var device := str(machine.device)
	var model := "bug_box" if Config.DECOR.get(device,{}).get("box",false) else Ruler.device_model(Config.Catalog.key_of(device))
	var visual := _device_visual(machine,model)
	var factor := 1.0
	var top := -22.0
	if model!="" and visual.get("texture")!=null:
		var src := Ruler.bounds(visual.texture,Rect2i(Vector2i.ZERO,Vector2i(visual.canvas_px)))
		factor = Ruler.variant_scale(visual,Ruler.frame_tiles(model))
		var size := Vector2(src.size)*Vector2(visual.display_size)/Vector2(visual.canvas_px)*factor
		var depth := minf(16.0,size.y*0.65)
		var spot := Map.machine_spot(str(machine.plot_id))
		var tile: Vector2i = spot.get("tile", Map.tile_from_id(machine.plot_id))
		var bases := _gh_machine_bases if str(spot.get("area", World.FARM)) == "greenhouse" else _machine_bases
		bases[tile] = Rect2(node.position-Vector2(size.x*0.5,depth),Vector2(size.x,depth))
		top = -size.y
	node.set_meta("device_art",[visual,factor,top])
	node.queue_redraw()

func _draw_machine(node: Node2D, plot: String) -> void:
	if not node.has_meta("device_art"): return
	var shown: Array = node.get_meta("device_art")
	ContentSprite.draw_ground_shadow(node,Vector2.ZERO,shown[0],shown[1])
	ContentSprite.draw_variant(node,Vector2.ZERO,shown[0],elapsed,shown[1])
	var machine = _machine_at(plot)
	if machine.get("ready",false):
		ContentSprite.draw_variant(node,Vector2(0,shown[2]),art.visual_cached(str(machine.output_content_id),{"usage":"icon"}),elapsed,0.35)

## 能开关的东西的原图（装饰表的地图版；火把、篝火这类农用设备用物品表的地图版）。
func _switch_base_art(device: String) -> String:
	var decor_art = str(Config.DECOR.get(device,{}).get("art",""))
	if decor_art!="": return decor_art
	var key = Config.Catalog.key_of(device)
	var row = Config.Catalog.doc().get("items",{}).get(key,{})
	return "res://"+str(row.map) if row is Dictionary and row.has("map") else ""

## 农场上点着的火把、篝火、开着的灯的光晕（加亮混合，2026-11-16）：灯天黑才亮，火点着就亮、一跳一跳。
var farm_glow_node: Node2D
var _farm_glow_t := 0.0
func _sync_farm_glow(delta: float) -> void:
	if not area in [World.FARM, "greenhouse"] or not area_roots.has(area): return
	if farm_glow_node == null:
		farm_glow_node = Node2D.new()
		farm_glow_node.name = "FurnitureGlow"
		farm_glow_node.z_index = 40
		var m = CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		farm_glow_node.material = m
		farm_glow_node.draw.connect(_draw_farm_glow)
		area_roots[area].add_child(farm_glow_node)
	elif farm_glow_node.get_parent() != area_roots[area]:
		farm_glow_node.reparent(area_roots[area], false)
		_farm_glows_dirty = true
	if _farm_glow_area != area:
		_farm_glow_area = area
		_farm_glows_dirty = true
	# 天黑、天亮那一刻灯换亮图、暗图，发光的重算
	var dark = FurnitureSwitch.dark(MapEnv.minute)
	if dark!=_farm_dark:
		_farm_dark = dark
		_sync_machines()
		_farm_glows_dirty = true
	if _farm_glows_dirty:
		_farm_glows_dirty = false
		_farm_glows = _farm_glow_list()
		farm_glow_node.queue_redraw()
	if _farm_glows.is_empty(): return
	_farm_glow_t += delta
	if _farm_glows.any(func(g): return g.fire) and not MapEnv.reduced: farm_glow_node.queue_redraw()
var _farm_dark := false
var _farm_glows := []
var _farm_glows_dirty := true
var _farm_glow_area := ""

## 农场上正在发光的：[{at, r, color, fire}]（开关、摆放、天黑天亮时重算）。
func _farm_glow_list() -> Array:
	var out := []
	var states: Dictionary = state.get("furniture_on",{})
	for machine in state.get("machines",[]):
		var spot := Map.machine_spot(str(machine.plot_id))
		if spot.is_empty() or spot.area != area: continue
		var device = str(machine.device)
		var rule = FurnitureSwitch.rule(device)
		if rule.is_empty() or not rule.get("glow") is Dictionary: continue
		if not FurnitureSwitch.lit(device,FurnitureSwitch.is_on(states,"m:"+str(machine.plot_id),device),MapEnv.minute): continue
		var foot = Map.tile_center(spot.tile)+Vector2(0,Map.TILE/2.0)
		var offset := Vector2(float(rule.glow.at[0]),float(rule.glow.at[1]))
		var model := Ruler.device_model(Config.Catalog.key_of(device))
		if model!="":
			var visual := _device_visual(machine,model)
			if visual.get("texture")!=null: offset *= Ruler.variant_scale(visual,Ruler.frame_tiles(model))
		out.append({"at":foot+offset,"r":float(rule.glow.r),"color":Color(str(rule.glow.color)),"fire":FurnitureSwitch.kind(device)=="fire"})
	return out

func _draw_farm_glow() -> void:
	var t = get_tree().get_first_node_in_group("day_tint")
	var boost = Color(1,1,1)
	if t != null: boost = Color(1.0/maxf(t.color.r,0.3),1.0/maxf(t.color.g,0.3),1.0/maxf(t.color.b,0.3))
	for g in _farm_glows:
		var c: Color = g.color
		var seed_ = g.at.x*0.37+g.at.y
		var f = LightKit.flicker(_farm_glow_t,seed_) if g.fire else 1.0
		# 户外比屋里暗，光晕大一倍；火的光圈亮度、大小跟着火苗不规则地跳（2026-11-17 用户：火把篝火的火苗不动，光也不动）
		# 挨得近的几团光按个数开方摊薄：单独一支够亮，摆一排不叠成一片白
		var near = _farm_glows.filter(func(o): return o.at.distance_to(g.at) < g.r*2.4).size()
		GlowTex.draw(farm_glow_node,g.at,g.r*2.0*(0.9+0.12*f),Color(c.r*boost.r,c.g*boost.g,c.b*boost.b),0.75*f/sqrt(maxf(near,1.0)))
		if g.fire:
			var s = g.r*0.22
			LightKit.flame(farm_glow_node,g.at+Vector2(0,s*0.35),s,_farm_glow_t,seed_,boost)

func show_machine(plot: String) -> void:
	var machine = _machine_at(plot)
	if machine.is_empty(): return
	if not BoxLayout.parse(str(machine.get("device",""))).is_empty():
		show_insect_box(plot)  # 农场上的虫箱（2026-11-12）：走近按互动键打开，箱子编号是地块编号
		return
	var device = str(machine.device)
	PopupView.open(self,_item_name(device),Loc.t("ui.machine.desc"),"machine",_close_modal)
	if machine.ready:
		var collect = _button(Loc.t("ui.machine.collect_btn", {"item": _item_name(str(machine.output)), "n": int(machine.quantity)}),_machine_command.bind("machine_collect",plot,""))
		PopupView.machine_result(self,machine,collect)
		return
	if machine.busy:
		PopupView.machine_result(self,machine)
		return
	if str(machine.device)=="chest":
		_show_chest(plot,machine)
		return
	if str(machine.device)=="breeding_box":
		_show_breeding(plot,machine)
		return
	if str(machine.device)=="fusion_table":
		# 2026-11-02 起融合改在惊蛰宫本殿进行，这张台子只能收回。
		modal_body.add_child(PopupView.badge(self,_item_icon(device),Loc.t("ui.machine.fusion_moved")))
		modal_body.add_child(PopupView.button(self,"ur_act_pickup",Loc.t("ui.machine.take_btn"),_machine_command.bind("machine_take",plot,"")))
		return
	# 农用设备（2026-11-11）：写出作用。
	if Config.EQUIPMENT_EFFECTS.has(str(machine.device)):
		modal_body.add_child(PopupView.badge(self,_item_icon(device),str(Config.EQUIPMENT_EFFECTS[device].note),"",58.0))
		modal_body.add_child(PopupView.button(self,"ur_act_pickup",Loc.t("ui.machine.take_btn"),_machine_command.bind("machine_take",plot,"")))
		return
	if Config.machines().get(str(machine.device),{}).get("decor",false):
		modal_body.add_child(PopupView.badge(self,_item_icon(device),Loc.t("ui.machine.decor_label", {"name": _item_name(device)}),"",58.0))
		modal_body.add_child(PopupView.button(self,"ur_act_pickup",Loc.t("ui.machine.take_short"),_machine_command.bind("machine_take",plot,"")))
		return
	if str(machine.device)=="gu_jar":
		show_gu_jar(plot,machine)
		return
	if str(machine.device)=="incubator":
		# 用户 2026-11-09：凑齐同一种远古虫的整套含虫碎块才能复苏，普通琥珀不行。
		var sets = state.get("amber_pieces",[]).filter(func(row): return row.get("complete",false))
		modal_body.add_child(PopupView.badge(self,_item_icon(device),Loc.t("ui.amber.revive_hint" if not sets.is_empty() else "ui.amber.no_complete_set")))
		for row in sets: modal_body.add_child(PopupView.button(self,PopupView.insect_art(self,str(row.species),str(row.name)),Loc.t("ui.amber.put_set_btn", {"name": Loc.insect(str(row.name))}),_amber_command.bind("amber_revive",{"plot_id":plot,"species":str(row.species)})))
		modal_body.add_child(PopupView.button(self,"ur_act_pickup",Loc.t("ui.machine.take_btn"),_machine_command.bind("machine_take",plot,"")))
		return
	var def: Dictionary = Config.machines().get(str(machine.device), {})
	if def.is_empty(): return
	var inputs = def.get("inputs", {})
	var shown_recipes := {}
	for item in state.get("inventory",[]):
		# 加工品保留原料品质（2026-11-11）：同一样东西不同的星各一个按钮，放哪一档就出哪一档。
		var grade = int(item.get("quality",0))
		var node_name = "Load_%s_%d" % [str(item.id),grade]
		if inputs.has(str(item.id)) and not shown_recipes.has(node_name):
			shown_recipes[node_name] = true
			# 写清要几份主料、另要什么配料、几天做好（2026-11-11 农牧检查：原来只写“放入 X → Y”，缺盐这类配料时报英文代码）。
			var made: Array = inputs[str(item.id)]
			var need = int(made[3]) if made.size()>3 else 1
			var extras: Dictionary = made[2] if made.size()>2 else {}
			var days = int(made[4]) if made.size()>4 else int(def.get("days",0))
			var enough = _quantity_at(str(item.id),grade)>=need
			for extra in extras:
				if _quantity(str(extra))<int(extras[extra]): enough = false
			var star = Loc.t("ui.machine.quality_prefix", {"quality": Loc.t("ui.quality." + str(clampi(grade,0,3)))}) if grade>0 else ""
			# 成品按主料定价（2026-11-11）：写出这种主料做出来的是哪一件、普通品质卖多少。
			var product = Config.machine_product(made,str(item.id))
			var worth = int(Config.Catalog.item(product).get("price",0))
			var load = _button(Loc.t("ui.machine.load_btn", {"star": star, "input": _item_name(str(item.id)), "output": _item_name(product)}),_machine_command.bind("machine_load",plot,str(item.id),grade))
			load.name = node_name
			load.disabled = not enough
			PopupView.processing_recipe(self,load,str(item.id),product,grade,need,extras,days,worth)
	var take = _machine_command.bind("machine_take",plot,"")
	if shown_recipes.is_empty(): PopupView.no_machine_inputs(self,device)
	var take_button := PopupView.button(self,"ur_act_pickup",Loc.t("ui.machine.take_btn"),take)
	take_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	modal_body.add_child(take_button)

func _show_chest(plot: String, machine: Dictionary) -> void:
	modal_body.add_child(PopupView.progress(self,_item_icon("chest"),machine.contents.size(),Config.CHEST_SLOTS,Loc.t("ui.chest.contents", {"used": machine.contents.size(), "cap": Config.CHEST_SLOTS})))
	var stored = PopupView.flow()
	for stack in machine.contents:
		stored.add_child(PopupView.item_button(self,str(stack.id),int(stack.quality),Loc.t("ui.chest.take_btn", {"item": _item_name(str(stack.id)), "n": int(stack.quantity)}),_chest_command.bind("chest_take",plot,str(stack.id),int(stack.quality),int(stack.quantity)),true,str(int(stack.quantity))))
	modal_body.add_child(stored)
	modal_body.add_child(PopupView.badge(self,"ur_box_in",Loc.t("ui.chest.bag_label")))
	var carried = PopupView.flow()
	for item in state.get("inventory",[]):
		if Config.survival_items().get(str(item.id),{}).get("type","goods")=="goods":
			carried.add_child(PopupView.item_button(self,str(item.id),int(item.quality),Loc.t("ui.chest.put_btn", {"item": _item_name(str(item.id)), "n": int(item.quantity)}),_chest_command.bind("chest_put",plot,str(item.id),int(item.quality),int(item.quantity)),true,str(int(item.quantity))))
	modal_body.add_child(carried)
	if machine.contents.is_empty(): modal_body.add_child(PopupView.button(self,"ur_box_pickup",Loc.t("ui.chest.take_box"),_machine_command.bind("machine_take",plot,"")))

func _chest_command(action: String, plot: String, item: String, quality: int, quantity: int) -> void:
	if _command(action,{"plot_id":plot,"item_id":item,"quality":quality,"quantity":quantity}).get("ok",false):
		show_machine(plot)
	else: _close_modal()

func show_machine_place(plot: String) -> void:
	PopupView.open(self,Loc.t("ui.machine.place_title"),Loc.t("ui.machine.place_desc"),"machine_place",_close_modal)
	var gear = PopupView.flow()
	for id in Config.machines():
		if _quantity(id)>0: gear.add_child(PopupView.button(self,_item_icon(id),Loc.t("ui.machine.place_btn", {"item": _item_name(id), "have": _quantity(id)}),_machine_command.bind("machine_place",plot,id),true,str(_quantity(id))))
	modal_body.add_child(gear)

func _show_breeding(plot: String, machine: Dictionary) -> void:
	var pair = machine.get("breeding",{})
	if machine.get("busy",false):
		if machine.get("ready",false): modal_body.add_child(PopupView.button(self,_item_icon("rare_egg"),Loc.t("ui.breed.collect_egg"),_machine_command.bind("machine_collect",plot,"")))
		else: modal_body.add_child(PopupView.badge(self,PopupView.ClockArt,Loc.t("ui.breed.hatching", {"date": _date_text(int(machine.get("ready_day",0)))}),str(maxi(0,int(machine.get("ready_day",0))-int(state.day)))))
		return
	if pair.is_empty() and _quantity("rare_egg")>0: modal_body.add_child(PopupView.button(self,_item_icon("rare_egg"),Loc.t("ui.breed.put_egg"),_machine_command.bind("machine_load",plot,"rare_egg")))
	if not pair.is_empty():
		var parents = PopupView.flow()
		var tip = Loc.t("ui.breed.pair_staying", {"a": _insect_name(str(pair.insects[0])), "b": _insect_name(str(pair.insects[1]))})
		for uid in pair.insects: parents.add_child(PopupView.badge(self,PopupView.insect_by_id(self,str(uid)),tip,"",42.0))
		modal_body.add_child(parents)
		if pair.ready: modal_body.add_child(PopupView.button(self,PopupView.CageArt,Loc.t("ui.breed.collect_newborn"),_breed_command.bind("breed_collect",plot,"","")))
		else: modal_body.add_child(PopupView.badge(self,PopupView.ClockArt,Loc.t("ui.breed.pair_desc")))
		return
	modal_body.add_child(PopupView.badge(self,_item_icon("breeding_box"),Loc.t("ui.breed.rules"),"",48.0))
	var bugs = state.get("insects",[]).filter(func(b): return b.get("adult",false) and int(b.get("affection",0))>=30 and not b.has("parts"))
	var offered = 0
	for i in bugs.size():
		for j in range(i+1,bugs.size()):
			if bugs[i].species==bugs[j].species:
				modal_body.add_child(PopupView.card(self,PopupView.insect_art(self,str(bugs[i].species),str(bugs[i].name)),Loc.t("ui.breed.put_pair", {"a": _bug_shown(bugs[i]), "b": _bug_shown(bugs[j])}),[[Loc.t("ui.breed.put_pair", {"a": _bug_shown(bugs[i]), "b": _bug_shown(bugs[j])}),_breed_command.bind("breed_start",plot,str(bugs[i].id),str(bugs[j].id)),true,PopupView.insect_art(self,str(bugs[j].species),str(bugs[j].name))]],"2"))
				offered += 1
	if offered==0: modal_body.add_child(PopupView.badge(self,"ur_slot_locked",Loc.t("ui.breed.none_available")))
	modal_body.add_child(PopupView.button(self,"ur_act_pickup",Loc.t("ui.breed.take_box"),_machine_command.bind("machine_take",plot,"")))

## 融合 (用户 2026-11-01): pick two insects, keep up to four of their active skills and one passive.
var fusion = {}
## 养蛊瓮（用户 2026-11-02）：选 3～6 只同体型、同类、1 级的成虫封瓮；3 天后开瓮看结果，可逐场回放。
var gu_pick := []
var gu_matches := []
var gu_names := {}
var gu_nicks := {} ## 瓮里取了名字的虫（2026-11-16）：开瓮窗口、回放提示叫名字；gu_names 照旧是虫种名（找骨架用）
## 瓮里这只虫怎么称呼：取了名字用名字，没取用虫种名。
func _gu_called(id: String, otherwise: String = "") -> String:
	return InsectNames.shown(str(gu_nicks.get(id,"")),Loc.insect(str(gu_names.get(id,otherwise))))
var gu_replay_winner := "" ## 正在看的那场开瓮回放，开瓮记下的胜者（双倒时回放核心判平局，提示照这个说）
func show_gu_jar(plot: String, machine: Dictionary) -> void:
	PopupView.open(self,Loc.t("ui.gu.title"),Loc.t("ui.gu.desc"),"gu",_close_modal)
	var jar: Dictionary = machine.get("gu",{})
	if not jar.is_empty():
		modal_body.add_child(PopupView.badge(self,_item_icon("gu_jar"),Loc.t("ui.gu.inside", {"bugs": "、".join(jar.insects.map(Loc.insect))}),str(jar.insects.size()),50.0))
		if jar.ready: modal_body.add_child(PopupView.button(self,"ur_jar_open",Loc.t("ui.gu.open_btn"),_gu_open.bind(plot)))
		else: modal_body.add_child(PopupView.badge(self,PopupView.ClockArt,Loc.t("ui.gu.ready_at", {"date": _date_text(int(jar.ready_day))}),str(maxi(0,int(jar.ready_day)-int(state.day)))))
		return
	gu_pick = gu_pick.filter(func(id): return state.get("insects",[]).any(func(b): return str(b.id)==id))
	var insects = PopupView.flow()
	for bug in state.get("insects",[]):
		if not bug.get("adult",true) or int(bug.level)!=1 or bug.get("legendary",false) or bug.has("gu"): continue
		var picked = str(bug.id) in gu_pick
		insects.add_child(PopupView.insect_button(self,bug,"%s%s Lv1 · %s" % ["✔ " if picked else "",_bug_shown(bug),Loc.t("ui.gu.kind_fused" if bug.has("parts") else ("ui.gu.kind_ancient" if bug.get("origin","")=="revived" else "ui.gu.kind_normal"))],_gu_toggle.bind(plot,str(bug.id)),picked))
	modal_body.add_child(insects)
	var seal = PopupView.button(self,"ur_jar_seal",Loc.t("ui.gu.seal_btn", {"n": gu_pick.size()}),_gu_seal.bind(plot),true,str(gu_pick.size()))
	seal.disabled = gu_pick.size()<3 or gu_pick.size()>6
	modal_body.add_child(seal)
	modal_body.add_child(PopupView.button(self,"ur_act_pickup",Loc.t("ui.machine.take_btn"),_machine_command.bind("machine_take",plot,"")))
func _gu_machine(plot: String) -> Dictionary:
	for m in state.get("machines",[]):
		if str(m.plot_id)==plot: return m
	return {}
func _gu_toggle(plot: String, id: String) -> void:
	if id in gu_pick: gu_pick.erase(id)
	elif gu_pick.size()<6: gu_pick.append(id)
	show_gu_jar(plot,_gu_machine(plot))
func _gu_seal(plot: String) -> void:
	var result = _command("gu_seal",{"plot_id":plot,"insects":gu_pick.duplicate()})
	if result.get("ok",false):
		gu_pick.clear()
		tell(Loc.t("ui.gu.sealed", {"date": _date_text(int(result.result.gu.ready_day))}))
		_close_modal()
func _gu_open(plot: String) -> void:
	var result = _command("gu_open",{"plot_id":plot})
	if not result.get("ok",false): return
	var gu = result.result.gu
	gu_matches = gu.matches; gu_names = gu.names; gu_nicks = gu.get("nicks",{})
	show_gu_result(str(gu.winner),int(gu.eaten),bool(gu.king))
func show_gu_result(winner: String, eaten: int, king: bool) -> void:
	PopupView.open(self,Loc.t("ui.gu.open_btn"),Loc.t("ui.gu.result_desc", {"winner": _gu_called(winner), "eaten": eaten}),"gu",_close_modal,false)
	var species_name = str(gu_names.get(winner,""))
	var species_id = session.InsectLife.Catalog.species_id(species_name)
	modal_body.add_child(PopupView.badge(self,PopupView.insect_art(self,species_id,species_name),modal_text.text,str(eaten),64.0))
	if king: modal_body.add_child(PopupView.badge(self,"icon_achievements",modal_text.text))
	for i in gu_matches.size():
		var m = gu_matches[i]
		modal_body.add_child(PopupView.button(self,"ur_ic_play",Loc.t("ui.gu.replay_btn", {"n": i+1, "a": _gu_called(str(m.a)), "b": _gu_called(str(m.b)), "winner": _gu_called(str(m.winner))}),watch_gu_match.bind(i),true,str(i+1)))
## 回放瓮里的一场：用同样的双方与种子重打一遍（斗虫核心确定，结果与开瓮时相同），不结算。
var replay_arena = null
func watch_gu_match(index: int) -> void:
	watch_names = {}; watch_host = ""; watch_cup = -1 # 观赛中途退出后不留上一场的名字
	var m = gu_matches[index]
	_close_modal()
	replay_arena = session.Arena.new()
	if not replay_arena.configure(m.left,m.right,Config.battle_options(),int(m.seed)).ok:
		replay_arena = null
		return
	battle_id = "replay"
	battle_venue = ["practice",""]; battle_music_tier = ""
	_open_battle_view(str(m.a),str(gu_names.get(m.a,"")),m.left.get("shiny",false),str(m.b),str(gu_names.get(m.b,"")),Loc.t("ui.gu.replay_title"))
	# 双倒（两只同一刻倒下）时开瓮按规则让一只活下来，画面照开瓮记的胜者收尾。
	if battle_canvas is BattleShow: battle_canvas.draw_winner = 0 if str(m.winner)==str(m.a) else 1
	gu_replay_winner = str(m.winner)
## 斗虫馆观赛：会话给双方和种子，照回放的路子重打一遍（不结算），开场和赛后的解说由会话出。
var watch_names = {}
func watch_dojo_bout(bout: int) -> void:
	var w = session.dojo_watch(bout)
	if not w.get("ok",false):
		tell(_error_text(str(w.get("error",""))))
		return
	_close_modal()
	replay_arena = session.Arena.new()
	if not replay_arena.configure(w.left,w.right,Config.battle_options(),int(w.seed)).ok:
		replay_arena = null
		return
	watch_names = w.names
	watch_host = ""; watch_cup = -1
	battle_id = "replay"
	battle_venue = ["hall",""]; battle_music_tier = ""
	_open_battle_view("watch_0",str(w.species[0]),false,"watch_1",str(w.species[1]),Loc.t("ui.battle.spectate_title"))
	for line in w.get("intro",[]): tell(str(line))
## 斗虫大会观赛（2026-11-10）：和斗虫馆观赛一样照种子重打，解说人是主持；看完发 festival_point（point="cup_watch"）记纪念页。
const CUP_PLACE_TEXT = {1:"冠军",2:"亚军",3:"并列第三",5:"参赛"}
const DojoRules = preload("res://runtime/dojo_config.gd")
const InsectBadges = preload("res://ui/components/insect_badges.gd")
const BattleText = preload("res://ui/battle/battle_text.gd")
var watch_host = ""
var watch_cup = -1
var watch_cup_winner = ""
func watch_cup_bout(bout: int) -> void:
	var w = session.cup_watch(bout)
	if not w.get("ok",false):
		tell(_error_text(str(w.get("error",""))))
		return
	_close_modal()
	replay_arena = session.Arena.new()
	if not replay_arena.configure(w.left,w.right,Config.battle_options(),int(w.seed)).ok:
		replay_arena = null
		return
	watch_names = w.names
	watch_host = str(w.host)
	watch_cup = bout
	watch_cup_winner = str(w.get("winner",""))
	battle_id = "replay"
	battle_venue = ["festival",""]
	_open_battle_view("watch_0",str(w.species[0]),false,"watch_1",str(w.species[1]),Loc.t("ui.battle.spectate_title"))
	for line in w.get("intro",[]): tell(str(line))
func show_fusion(plot: String, reset: bool = true) -> void:
	if not session.near_fusion_altar(): return
	if reset: fusion = {"plot":plot,"a":"","b":"","skills":[],"passive":"","preview":{}}
	var back := show_fusion.bind(plot) if fusion.a!="" else _close_modal
	PopupView.open(self,Loc.t("ui.fusion.title"),Loc.t("ui.fusion.instructions"),"fusion",back)
	var roster: Array = session.fusion_roster()
	if fusion.preview.is_empty():
		var side := "a" if str(fusion.a)=="" else "b"
		modal_body.add_child(_label(Loc.t("ui.fusion.first" if side=="a" else "ui.fusion.second"),12))
		var choices := PopupView.flow()
		for bug in roster:
			if bug.fused or bug.id==fusion.a: continue
			var label: String = _bug_shown(bug)
			var btn := PopupView.button(self,PopupView.insect_art(self,bug.species,bug.name),label,_pick_fusion.bind(side,bug.id),true,label)
			choices.add_child(btn)
		modal_body.add_child(choices)
		if choices.get_child_count()==0: modal_body.add_child(_label(Loc.t("ui.fusion.need_two"),10))
		if side=="b":
			modal_body.add_child(_label(Loc.t("ui.fusion.picked_a",{"name":_insect_name(fusion.a)}),10))
			return
		modal_body.add_child(_fusion_button("ui.fusion.book","icon_codex",_show_fusion_book))
		for bug in roster:
			if not bug.fused: continue
			var row := PopupView.flow()
			var name_text: String = _bug_shown(bug)
			row.add_child(PopupView.button(self,"ur_ic_ruler",name_text,_fusion_detail.bind(bug.id),true,name_text))
			row.add_child(_fusion_button("ui.fusion.split","ur_ic_back",_ask_unfuse.bind(bug.id)))
			modal_body.add_child(row)
		return
	var preview: Dictionary = fusion.preview
	modal_body.add_child(_label(Loc.t("ui.fusion.parents",{"a":_insect_name(fusion.a),"b":_insect_name(fusion.b)}),12))
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation",12)
	modal_body.add_child(spread)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 126
	spread.add_child(left)
	var stage := InsectDetail.Stage.new()
	stage.farm = self
	stage.name = "FusionPreview"
	stage.show_bug({"id":str(preview.plan.seed),"fusion_plan":preview.plan})
	left.add_child(stage)
	left.add_child(_label(Loc.t("ui.fusion.score",{"score":preview.score.total}),11))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spread.add_child(right)
	right.add_child(_label(Loc.t("ui.fusion.actives",{"count":fusion.skills.size()}),11))
	var skills := PopupView.flow()
	right.add_child(skills)
	for skill in preview.skills:
		var picked: bool = skill in fusion.skills
		var btn := PopupView.skill_button(self,skill,_toggle_fusion_skill.bind(skill),picked)
		btn.text = BattleText.skill(skill)
		btn.disabled = not picked and not session.InsectLife.valid_fusion_choices(fusion.skills+[skill],preview)
		skills.add_child(btn)
	right.add_child(_label(Loc.t("ui.fusion.passives"),11))
	var passives := PopupView.flow()
	right.add_child(passives)
	for side in preview.passives:
		var source: String = preview.passives[side]
		if side!="default":
			var parent: Dictionary = preview.plan.parents[0 if side=="a" else 1]
			source = session.BattlePassive.resolve(parent.id).passive_name
		var label := Loc.habit(source)
		if side!="default": label=Loc.t("ui.fusion.passive_choice",{"n":1 if side=="a" else 2,"passive":label})
		var btn := PopupView.button(self,"icon_skills",label,_pick_fusion_passive.bind(side),true,label)
		passives.add_child(PopupView.selected(btn,fusion.passive==side))
	var actions := PopupView.flow()
	modal_body.add_child(actions)
	actions.add_child(_fusion_button("ui.fusion.confirm_btn","ur_ic_fuse",_confirm_fusion))

func _fusion_button(key: String, icon: String, callback: Callable) -> Button:
	return PopupView.button(self,icon,Loc.t(key),callback,true,Loc.t(key))

func _show_fusion_book() -> void:
	PopupView.open(self,Loc.t("ui.fusion.book"),"","fusion_book",show_fusion.bind(""))
	if state.fusion_book.is_empty(): modal_body.add_child(_label(Loc.t("ui.fusion.book_empty",{"n":0}),11))
	for combo in state.fusion_book:
		var key := "ui.fusion.record" if int(combo.best)>=0 else "ui.fusion.legacy_record"
		modal_body.add_child(_label(Loc.t(key,{"a":Loc.insect(combo.main_name),"b":Loc.insect(combo.other_name),"day":int(combo.day),"best":int(combo.best)}),12))

func _pick_fusion(side: String, id: String) -> void:
	fusion[side] = id
	if side=="b":
		var prepared: Dictionary = session.fusion_preview(fusion.a,id)
		if not prepared.ok:
			tell(_error_text(prepared.error))
			fusion.b = ""
			return
		fusion.preview = prepared
		fusion.passive = prepared.passives.keys()[0]
	show_fusion(str(fusion.plot),false)

func _toggle_fusion_skill(skill: String) -> void:
	if skill in fusion.skills: fusion.skills.erase(skill)
	elif session.InsectLife.valid_fusion_choices(fusion.skills+[skill],fusion.preview): fusion.skills.append(skill)
	show_fusion(str(fusion.plot),false)

func _pick_fusion_passive(side: String) -> void:
	fusion.passive = side
	show_fusion(str(fusion.plot),false)

func _confirm_fusion() -> void:
	var done = _command("insect_fuse",{"plot_id":fusion.plot,"insect_a":fusion.a,"insect_b":fusion.b,"skills":fusion.skills.duplicate(),"passive":fusion.passive,"seed":fusion.preview.plan.seed})
	if not done.get("ok",false): return
	_close_modal()
	var uid: String = done.result.insect_id
	tell(Loc.t("ui.fusion.done",{"bug":Loc.insect(session.InsectLife.metadata(done.result.fused.species).name)}))
	ask_insect_names([uid],_fusion_detail.bind(uid),{uid:done.result.fused.from_names})

func _fusion_detail(uid: String) -> void:
	_close_modal()
	show_insect_detail(uid,func(_changed): show_fusion(""))

func _ask_unfuse(uid: String) -> void:
	PopupView.open(self,Loc.t("ui.fusion.split"),"","fusion_split",show_fusion.bind(""))
	modal_body.add_child(_label(Loc.t("ui.fusion.split_terms"),11))
	modal_body.add_child(_fusion_button("ui.fusion.split","ur_ic_back",func():
		if _command("insect_unfuse",{"insect_id":uid}).get("ok",false): show_fusion("")))

## 渔具摊送竿（2026-11-12）：第 2 天起第一次来，滨野庄吉送竹竿和 5 个鱼饵。
func _receive_rod_gift() -> void:
	var done = _command("rod_gift",{})
	_close_modal()
	if done.get("ok",false):
		var gift: Dictionary = done.get("result",{}).get("rod_gift",{})
		_tell_gift(done,"%s：「%s」" % [str(gift.get("npc","")),str(gift.get("text",""))],Loc.t("ui.gift.rod_starter"))

func _receive_gift(gift_id: String, shop: String) -> void:
	var done = _command("npc_gift",{"gift_id":gift_id})
	_close_modal()
	if done.get("ok",false):
		var gift = done.get("result",{}).get("gift",{})
		var got = gift.get("items",[]).map(func(it): return _item_name(str(it.id)))
		if gift.has("insect_bag"): got.append(Loc.t("ui.gift.insect_bag", {"slots": int(gift.insect_bag)}))  # 随身虫包当面一并送（2026-11-13）
		var also = "、".join(got)
		var speech := str(gift.get("text",""))
		if gift_id=="ahu_welcome": speech = Loc.t("insect.gift.welcome",{"bug":Loc.insect(GameConfig.NPC_GIFTS[gift_id].species)})
		_tell_gift(done,"%s：「%s」" % [Loc.content(str(gift.get("npc",""))),speech],Loc.t("ui.gift.bug_with_extra" if also!="" else "ui.gift.bug_only", {"extra": also, "bug": _insect_name(str(done.result.get("insect_id","")))}))

## 领礼时店主说的话写进提示栏（长句自动折成两行、多留几秒）。旧记不再弹窗（2026-11-16），不用再挪到旧记窗口里。
func _tell_gift(_done: Dictionary, speech: String, got: String) -> void:
	tell(speech+got)

func _egg_boxes() -> Array:
	var out = []
	for machine in state.get("machines",[]):
		if str(machine.device)=="breeding_box": out.append(str(machine.plot_id))
	return out

func _breed_command(action: String, plot: String, a: String, b: String) -> void:
	var args = {"plot_id":plot}
	if action=="breed_start":
		args["insect_a"] = a; args["insect_b"] = b
	var done = _command(action,args)
	_close_modal()
	if done.get("ok",false):
		var got = done.get("result",{})
		tell(Loc.t("ui.breed.started") if action=="breed_start" else Loc.t("ui.breed.born", {"bug": _insect_name(str(got.get("insect_id","")))}),false)

## 琥珀、化石碎块按部件配图（2026-11-19）：头胸一类、身腹尾一类、翅、足肢一类；没列到的用碎片图。没挖到的部件变灰。
const AMBER_PART_ICONS := {"头": "ur_amber_head", "头甲": "ur_amber_head", "胸甲": "ur_amber_head", "前段": "ur_amber_head",
	"身": "ur_amber_belly", "后段": "ur_amber_belly", "尾": "ur_amber_belly", "尾甲": "ur_amber_belly", "尾剑": "ur_amber_belly", "尾扇": "ur_amber_belly",
	"翅": "ur_amber_wing", "足": "ur_amber_leg", "游泳足": "ur_amber_leg", "附肢": "ur_amber_leg"}

## 含虫碎块（用户 2026-11-09）：对着光看得出是哪种虫的哪一块；重复的能卖（每块留一个），凑齐的能复苏或做成标本。
func _amber_piece_name(piece: Dictionary) -> String:
	if piece.is_empty(): return ""
	return Loc.t("insect.fragment", {"name":Loc.insect(piece.species_name),"part":Loc.amber_part(piece.part),"kind":Loc.t("ui.amber.kind_fossil" if piece.fossil else "ui.amber.kind_amber")})

func show_amber() -> void:
	PopupView.open(self,Loc.t("ui.amber.title"),Loc.t("ui.amber.desc"),"amber",show_insects)
	var rows: Array = state.get("amber_pieces",[])
	if rows.is_empty(): modal_body.add_child(PopupView.badge(self,"ur_amber_shard",Loc.t("ui.amber.empty"),"0"))
	for row in rows:
		var parts: Dictionary = row.get("parts",{})
		var marks = parts.keys().map(func(p): return "%s%s" % [Loc.amber_part(p),"×%d" % int(parts[p]) if int(parts[p])>0 else Loc.t("ui.amber.missing_part")])
		var tip = Loc.t("ui.amber.row_specimens" if int(row.get("specimens",0))>0 else "ui.amber.row", {"name": Loc.insect(str(row.name)), "kind": Loc.t("ui.amber.kind_fossil" if row.get("fossil",false) else "ui.amber.kind_amber"), "marks": "、".join(marks), "n": int(row.specimens)})
		var actions = []
		for part in parts:
			if int(parts[part])>1: actions.append([Loc.t("ui.amber.sell_btn", {"part": Loc.amber_part(part), "price": int(Config.AMBER_PIECE_PRICE)}),_amber_command.bind("amber_sell",{"piece":"%s|%s" % [str(row.species),part],"quantity":1}),true,"icon_coin",str(int(Config.AMBER_PIECE_PRICE))])
		if row.get("complete",false): actions.append([Loc.t("ui.amber.specimen_btn"),_amber_command.bind("amber_specimen",{"species":str(row.species)}),true,"icon_collection"])
		var found = parts.values().filter(func(n): return int(n)>0).size()
		modal_body.add_child(PopupView.card(self,PopupView.insect_art(self,str(row.species),str(row.name)),tip,actions,"%d/%d" % [found,parts.size()]))
		var fragments = PopupView.flow()
		for part in parts:
			var piece = PopupView.badge(self,AMBER_PART_ICONS.get(str(part),"ur_amber_shard"),Loc.amber_part(part),str(int(parts[part])))
			fragments.add_child(piece if int(parts[part])>0 else PopupView.dim_all(piece))
		modal_body.add_child(fragments)
func _amber_command(action: String, args: Dictionary) -> void:
	var done = _command(action,args)
	if done.get("ok",false):
		var got: Dictionary = done.get("result",{})
		if action=="amber_revive": tell(Loc.t("ui.amber.reviving", {"date": _date_text(int(got.get("reviving",{}).get("ready_day",0))), "name": Loc.insect(str(got.get("reviving",{}).get("name","")))}))
		elif action=="amber_sell": tell(Loc.t("ui.amber.sold", {"money": int(got.get("amber_sold",{}).get("money",0))}))
		else: tell(Loc.t("ui.amber.specimen_done", {"name": Loc.insect(str(got.get("specimen",{}).get("name","")))}))
	if action=="amber_revive": _close_modal()
	else: show_amber()

func _machine_command(action: String, plot: String, item: String, quality: int = -1) -> void:
	var args = {"plot_id":plot}
	if action in ["machine_place","machine_load"]: args["item_id"] = item
	if action=="machine_load" and quality>=0: args["quality"] = quality
	var done = _command(action,args)
	_close_modal()
	if done.get("ok",false):
		if done.get("result",{}).has("revived"): tell(Loc.t("ui.breed.hatched_egg" if str(args.get("plot_id","")) in _egg_boxes() else "ui.amber.revived", {"bug": _insect_name(str(done.result.get("insect_id","")))}),false)
		else: tell(Loc.t("ui.machine.done." + action))

func _machine_center(plot: String) -> Vector2:
	var spot := Map.machine_spot(plot)
	return Map.tile_center(spot.tile) if not spot.is_empty() else Vector2.INF

func _machine_place_spot(tile: Vector2i) -> String:
	if not _within_reach(tile): return ""
	var plot := Map.machine_plot_id(area, tile)
	if plot == "" or not _machine_at(plot).is_empty() or plots.has(plot): return ""
	if area == World.FARM:
		return plot if not Map.greenhouse_tile(tile) and Map.obstacle_at(tile, cleared).is_empty() else ""
	if area == "greenhouse":
		return plot if Map.greenhouse_placeable(tile) else ""
	return ""

func _place_held_machine(tile: Vector2i, item_id: String) -> Dictionary:
	if not _within_reach(tile):
		tell(Loc.t("ui.use.too_far"))
		return {"ok":false,"error":"plot_out_of_reach"}
	var plot := Map.machine_plot_id(area, tile)
	var placed := _command("machine_place", {"plot_id": plot, "item_id": item_id})
	if placed.get("ok", false): tell(Loc.t("ui.machine.done.machine_place"))
	return placed

func _machine_target() -> String:
	if not area in [World.FARM, "greenhouse"]: return ""
	var plot = Map.machine_plot_id(area, target_tile())
	if plot!="" and not _machine_at(plot).is_empty() and _within_reach(target_tile()): return plot
	for machine in state.get("machines",[]):
		var spot := Map.machine_spot(str(machine.plot_id))
		if not spot.is_empty() and spot.area==area and player.position.distance_to(Map.tile_center(spot.tile))<=Map.REACH*0.7: return str(machine.plot_id)
	return ""

func _draw_burnt(node: Node2D) -> void:
	if not _art_loaded: return
	var visual = art.visual_cached("scenery:burnt_tree",{"usage":"map","season":_art_season()})
	ContentSprite.draw_ground_shadow(node,Vector2.ZERO,visual)
	ContentSprite.draw_variant(node,Vector2.ZERO,visual,elapsed)

func _near_order_board() -> bool:
	return area==Map.ORDER_BOARD.area and player.position.distance_to(Vector2(Map.ORDER_BOARD.position[0],Map.ORDER_BOARD.position[1]))<=float(Map.ORDER_BOARD.reach)

## 档案 §17 季节大订单: hand in what the backpack holds, up to what is still needed.
## 广场告示板（2026-11-16 界面图形化：便签＋季节大订单长卡，见 board_view.gd）。
func show_season_order() -> void:
	BoardView.show_board(self)

func _finish_errand(shop: String = "") -> void:
	if _command("errand_complete",{}).get("ok",false): tell(Loc.t("ui.errand.done", {"money": int(state.get("errand",{}).get("money",100))}))
	if shop != "": show_shop(shop)

## 以同一个点位判定供键盘和鼠标交付，商店交付仍从店铺窗口进入。
func _errand_hand_in() -> Dictionary:
	var errand: Dictionary = state.get("errand", {})
	if errand.is_empty() or errand.done or errand.site != "": return {}
	if errand.has("find") and not errand.found: return {}
	if not errand.items.keys().all(func(item): return _quantity(str(item)) >= int(errand.items[item])): return {}
	var target: Dictionary = errand.hand_in
	if str(target.area) != area or player.position.distance_to(Vector2(target.x, target.y)) > float(target.reach): return {}
	return target

func _search_errand() -> void:
	var errand: Dictionary = state.get("errand", {})
	if _command("errand_search",{}).get("ok",false):
		tell(Loc.t("ui.errand.found", {"place": str(errand.site_name), "client": str(errand.client)}))

func _take_board(id: String) -> void:
	if _command("quest_accept",{"quest_id":id}).get("ok",false): tell(Loc.t("ui.quest.accepted"))
	show_season_order()

func _deliver_order(item: String, amount: int) -> void:
	var done = _command("order_deliver",{"item_id":item,"quantity":amount})
	if done.get("ok",false): tell(Loc.t("ui.order.completed") if done.result.get("season_order",{}).get("completed",false) else Loc.t("ui.order.delivered", {"n": int(done.result.season_order.quantity), "item": _item_name(item)}))
	show_season_order()

func _forage_point_item(picked: Dictionary) -> String:
	var items = picked.get("result",{}).get("items",[])
	return str(items[0].id) if not items.is_empty() else ""

func _forage_point(id: String) -> Dictionary:
	for point in state.get("forage_points",[]):
		if point.id==id: return point
	return {}

## Wild forage through the art interface: registered map version, else the registry's pixel blocks.
func _draw_forage(marker: Node2D, id: String) -> void:
	var point = _forage_point(id)
	marker.remove_meta("outline_draw")
	if not point.get("available",false) or not _art_loaded: return
	var visual = art.visual_cached(str(point.get("content_id","")),{"usage":"map","season":_art_season()})
	var factor := Ruler.small_variant(visual)
	marker.set_meta("outline_draw",[visual,Vector2.ZERO,factor])
	ContentSprite.draw_ground_shadow(marker,Vector2.ZERO,visual,factor)
	ContentSprite.draw_variant(marker,Vector2.ZERO,visual,elapsed,factor)

func _stone_point(id: String) -> Dictionary:
	for point in state.get("stones",[]):
		if point.id==id: return point
	return {}

func _draw_stone(marker: Node2D, id: String) -> void:
	if not _stone_point(id).get("available",false) or not _art_loaded: return
	if _draw_planned(marker, "flip_slab"): return
	var visual = art.visual_cached("scenery:small_stone",{"usage":"map","season":_art_season()})
	ContentSprite.draw_ground_shadow(marker,Vector2.ZERO,visual)
	ContentSprite.draw_variant(marker,Vector2.ZERO,visual,elapsed)

func _puddle_point(id: String) -> Dictionary:
	for point in state.get("puddles",[]):
		if point.id==id: return point
	return {}

func _draw_puddle(marker: Node2D, id: String) -> void:
	var point = _puddle_point(id)
	if point.is_empty() or not _art_loaded: return
	var visual = art.visual_cached("scenery:puddle",{"usage":"map","season":_art_season()})
	ContentSprite.draw_variant(marker,Vector2.ZERO,visual,elapsed)

func _draw_lamp(marker: Node2D) -> void:
	var lamp: Dictionary = marker.get_meta("display",{})
	if not _art_loaded: return
	var visual = art.visual_cached("scenery:lure_lamp",{"usage":"map","season":_art_season()})
	var factor := Ruler.variant_scale(visual,Ruler.frame_tiles("lure_lamp"))
	ContentSprite.draw_ground_shadow(marker,Vector2.ZERO,visual,factor)
	ContentSprite.draw_variant(marker,Vector2.ZERO,visual,elapsed,factor)
	for bug in lamp.get("insects",[]):
		if str(bug.species).is_empty(): continue
		var shown = _insect_map_visual(str(bug.species_name))
		ContentSprite.draw_variant(marker,Vector2(-14+28*int(bug.slot),-20+sin(elapsed*3.0+int(bug.slot))*3.0),shown[0],elapsed,shown[1])

## 捉虫地图标记的图（2026-11-10，assets/map_world/marks/，由 tools/art/insect_scenes/prepare_insect_scenes.gd 切出来或从调查物母版缩出来）：
## 有图就画并返回 true，没图返回 false、由调用处照旧画色块。图按每格 64 源像素画，缩到四分之一画进世界；at 是图的底边中点落在哪。
const MARKS_ART := "res://assets/map_world/marks/"
var _mark_tex := {}
## 总表里约定的新图（翻石块 flip_slab、灌木丛 bush_clump、朽木 rotten_log、浅滩 shallow_pool）：standard_v1 图册里有了就画、返回 true，
## 没有返回 false 照旧画兜底的图。
func _draw_planned(marker: Node2D, row: String) -> bool:
	var arts: Array = WorldObjects.art(row, catalog.assets)
	if arts.is_empty() or not catalog.assets.has(str(arts[0])): return false
	catalog.draw_native(marker, str(arts[0]), Vector2.ZERO)
	return true
func _draw_mark(marker: Node2D, mark: String, at: Vector2 = Vector2.ZERO) -> bool:
	if not _mark_tex.has(mark):
		var path := MARKS_ART + mark + ".png"
		_mark_tex[mark] = load(path) if ResourceLoader.exists(path) else null
	var picture: Texture2D = _mark_tex[mark]
	if picture == null: return false
	var size := Vector2(picture.get_size()) / 4.0
	marker.draw_texture_rect(picture, Rect2(at - Vector2(size.x * 0.5, size.y), size), false)
	return true

func _draw_leaves(marker: Node2D) -> void:
	# 落叶堆：春夏是褐色旧叶，秋天红黄，冬天带雪（物品批次的调查物母版缩的）
	if _draw_mark(marker, "leaf_pile_" + {"summer": "spring"}.get(_art_season(), _art_season()), Vector2(0, 4)): return
	if not _art_loaded: return
	ContentSprite.draw_variant(marker,Vector2.ZERO,art.visual_cached("scenery:leaf_pile",{"usage":"map","season":_art_season()}),elapsed)

func _nearby_leaves() -> String:
	for pile in state.get("leaf_piles",[]):
		if pile.available and str(pile.area)==area and player.position.distance_to(Vector2(float(pile.x),float(pile.y)))<=Map.STONE_REACH: return str(pile.id)
	return ""

## 听声找虫（用户 2026-11-09）：夜里藏着鸣虫的草丛放这种虫自己的叫声（2026-11-10 起每种一种，跟着人和镜头分左右、越近越响），地图上不画虫。
func _sync_singers() -> void:
	var audio = get_node_or_null("/root/Audio")
	var alive := {}
	for bush in state.get("bushes",[]):
		if not bush.get("singing",false) or str(bush.area)!=area or not area_roots.has(area): continue
		var id = str(bush.id)
		var song = str(bush.get("song",""))
		alive[id] = true
		if is_instance_valid(singer_nodes.get(id)): continue
		if audio == null or not audio.has_sound("ambient",song): continue
		var p := AudioStreamPlayer2D.new()
		p.stream = audio.stream_of("ambient",song)
		p.bus = "Ambient"; p.volume_db = -4.0; p.max_distance = 260.0; p.attenuation = 1.6
		p.position = Vector2(float(bush.x),float(bush.y))
		area_roots[area].add_child(p)
		# 从各自不同的地方开始放，几丛同种虫不会齐声叫
		p.play(fmod(float(abs(id.hash()) % 1000) / 100.0, float(audio.manifest.ambient[song].seconds)))
		singer_nodes[id] = p
	for id in singer_nodes.keys():
		if alive.has(id): continue
		if is_instance_valid(singer_nodes[id]): singer_nodes[id].queue_free()
		singer_nodes.erase(id)

## 没有捕虫网时走近草丛里的虫（2026-11-12 开局与玩法解锁，台词暂定）：提示一句去斗虫用品店；每个点每天只提示一次。
var net_hints := {}
func _no_net_hint() -> void:
	if _quantity("net")>0: return
	for point in state.get("capture_points",[]):
		if str(point.get("blocked_reason",""))!="capture_net_required" or str(point.get("area",""))!=area: continue
		var key = "%d|%s" % [int(state.get("day",0)),str(point.id)]
		if net_hints.has(key) or player.position.distance_to(Vector2(float(point.position[0]),float(point.position[1])))>session.ClearMap.CAPTURE_REACH: continue
		net_hints[key] = true
		tell(Loc.t("ui.capture.no_net", _shop_hours(EconomyRules.SHOPS.ahu_insect_shop).merged({"bug": Loc.insect(str(point.get("species_name",Loc.t("ui.insect.generic"))))})))
		return

## 走近锁着的门（2026-11-14 全物品总览修复）：往门那边走进门前那块就说一句为什么进不去（空屋另有一句，World.LOCKED_DOORS）；
## 离开再回来才再说，沿街横着走过不说。按互动键照旧说（context_action）。
var shut_door_near := ""
func _shut_door_hint() -> void:
	var door := World.tile_shut_door_at(area,player.position)
	if door.is_empty():
		shut_door_near = ""
	elif area+"|"+door!=shut_door_near and player.facing.y<-0.5:
		shut_door_near = area+"|"+door
		tell(Loc.t(World.shut_door_hint(area,door)))

## 捉虫解锁以后才有虫箱、虫包（2026-11-12：拿到第一只虫时送小虫包，虫箱跟着出现）。
func _insects_open() -> bool:
	return not state.get("insects",[]).is_empty() or not state.get("insect_bag",{}).is_empty() or not state.get("insect_storage",[]).is_empty() or not state.get("insect_cage",{}).is_empty()

## 走近要轻（用户 2026-11-09）：跑着靠近停着、地上爬的虫，它就跑了；按住走路键慢慢走过去才捉得到。
func _scare_nearby() -> void:
	for point in state.get("capture_points",[]):
		if not point.get("available",false) or str(point.get("area",""))!=area or str(point.get("species",""))=="": continue
		if session.InsectLife.flies(str(point.species)): continue
		if player.position.distance_to(Vector2(float(point.position[0]),float(point.position[1])))>session.SCARE_RADIUS: continue
		var scared = _command("capture_scare",{"point_id":str(point.id)})
		if scared.get("ok",false): tell(Loc.t("ui.capture.scared", {"bug": Loc.insect(str(point.get("species_name",Loc.t("ui.insect.generic")))), "key": binds.key_only("walk")}))
		return

## 埋着的陷阱杯（用户 2026-11-09）。
func _nearby_trap() -> Dictionary:
	for trap in state.get("traps",[]):
		if str(trap.area)==area and player.position.distance_to(Vector2(float(trap.x),float(trap.y)))<=40.0: return trap
	return {}

func _draw_trap(marker: Node2D) -> void:
	if _draw_mark(marker, "trap_ready" if marker.get_meta("display",{}).get("ready",false) else "trap_set", Vector2(0, 5)): return
	marker.draw_circle(Vector2.ZERO,5.0,Color("8a6a4a"))
	marker.draw_circle(Vector2.ZERO,3.0,Color("2a1d12"))

## 今天的浅滩、朽木、树洞（第 8 步）。
func _nearby_spot() -> Dictionary:
	for spot in state.get("search_spots",[]):
		if spot.available and str(spot.area)==area and player.position.distance_to(Vector2(float(spot.x),float(spot.y)))<=Map.STONE_REACH: return spot
	return {}

## 朽木、树洞有图画图（朽木冬天带雪）；没图先画色块：朽木一段长青苔的倒木、树洞一个黑洞。
## 浅滩 2026-11-15 起画总表的图 shallow_pool（卵石围着的一小片清浅水洼、一丛香蒲），原来程序画的水纹去掉；图册里没有时照旧画水纹。
## 浅滩点挑的是“能走、旁边有水”的格（会话 _shore_spots），桥面、栈道（能走的水格）也算进去了：落在那上面的照旧画水纹，不画一汪水在木板上。
func _shallow_pool_here(spot: Dictionary) -> bool:
	return World.water_kind_at(str(spot.get("area","")),Vector2(float(spot.get("x",0)),float(spot.get("y",0))))==""

func _draw_spot(marker: Node2D) -> void:
	var spot: Dictionary = marker.get_meta("display",{})
	var spot_kind := str(spot.get("kind",""))
	if spot_kind=="shallow" and _shallow_pool_here(spot) and _draw_planned(marker, "shallow"): return
	# 落在桥面、栈道上的浅滩点：画木板缝里透水光的一小块（2026-11-19 补图，assets/map_world/marks/shallow_bridge*.png），没图照旧画水纹。
	if spot_kind=="shallow" and not _shallow_pool_here(spot) and _draw_mark(marker, "shallow_bridge_winter" if _art_season()=="winter" else "shallow_bridge", Vector2(0, 6)): return
	if spot_kind=="log" and _draw_planned(marker, "rotten_log"): return
	if spot_kind=="log" and _draw_mark(marker, "log_snow" if _art_season()=="winter" else "log", Vector2(0, 7)): return
	if spot_kind=="hollow" and _draw_mark(marker, "hollow_mark", Vector2(0, -14)): return
	match spot_kind:
		"shallow":
			marker.draw_arc(Vector2.ZERO,7.0,0,TAU,16,Color(0.85,0.95,1.0,0.8),1.5)
			marker.draw_arc(Vector2.ZERO,11.0+sin(elapsed*2.0),0,TAU,20,Color(0.85,0.95,1.0,0.4),1.0)
		"log":
			marker.draw_rect(Rect2(-14,-4,28,8),Color("6b4a2b"))
			marker.draw_rect(Rect2(-14,-4,28,3),Color("7d8a3a"))
			marker.draw_circle(Vector2(14,0),4.0,Color("4a3220"))
		"hollow":
			marker.draw_set_transform(Vector2(0,-22),0.0,Vector2(1.0,1.3))
			marker.draw_circle(Vector2.ZERO,4.5,Color("2a1d12"))
			marker.draw_set_transform(Vector2.ZERO)

func _nearby_lamp() -> Dictionary:
	for lamp in state.get("lamps",[]):
		if str(lamp.area)==area and player.position.distance_to(Vector2(float(lamp.x),float(lamp.y)))<=40.0: return lamp
	return {}

func _use_lamp(lamp: Dictionary) -> void:
	for bug in lamp.get("insects",[]):
		if str(bug.species).is_empty(): continue
		var got = _command("lamp_catch",{"lamp_id":str(lamp.id),"slot":int(bug.slot)})
		if got.get("ok",false):
			var res = got.get("result",{})
			tell(Loc.t("ui.lamp.caught", {"bug": _insect_name(str(res.get("insect_id","")))}) if res.has("found_insect") else Loc.t("ui.lamp.flew", {"bug": Loc.insect(str(bug.species_name))}),false)
		return
	if _command("lamp_take",{"lamp_id":str(lamp.id)}).get("ok",false): tell(Loc.t("ui.lamp.taken"))

const HONEY_SORT := 15.5  ## 树自己排序的点比树脚低，挪少了会被树干盖住；比树洞口的点（树脚往下 16）高一点，同一棵树上树洞口压在诱饵上面
func _draw_honey(marker: Node2D) -> void:
	# 抹在树干上的诱饵：刚抹的、能去看的两种样子，抹在树干中段；有树洞的树上，下半截被树洞口压住，像淌到洞沿上
	if _draw_mark(marker, "bait_ready" if marker.get_meta("display",{}).get("ready",false) else "bait_fresh", Vector2(0, -5.0 - HONEY_SORT)): return
	if not _art_loaded: return
	ContentSprite.draw_variant(marker,Vector2.ZERO,art.visual_cached("scenery:honey_tree",{"usage":"map","season":_art_season()}),elapsed)

func _nearby_honey_tree() -> Dictionary:
	for tree in state.get("honey_trees",[]):
		if str(tree.area)==area and player.position.distance_to(Vector2(float(tree.x),float(tree.y)))<=40.0: return tree
	return {}

func _nearby_puddle() -> String:
	for id in Map.PUDDLE_SPOTS:
		if Map.puddle_area(id)==area and player.position.distance_to(Map.puddle_spot(id))<=Map.STONE_REACH and _puddle_point(id).get("available",false): return id
	return ""

## 天气画面跟着今天的天气和屋里屋外走；大风天树摇得更厉害（全局着色器参数 wind_strength，tree_sway.gdshader 用）。
func _update_weather_fx() -> void:
	if weather_fx==null: return
	var w = str(state.get("weather","sun")) if started else "sun"
	var out = started and not World.sheltered(area)  # 屋里和伏流洞（有岩顶）不下雨（2026-11-11）
	weather_fx.season = _art_season()  # 大风天落叶按季节（2026-11-15）
	weather_fx.window = started and World.spec(area).get("interior",false)  # 屋里雷雨天只有窗外闪光（2026-11-12）；伏流洞没有窗
	weather_fx.set_weather(w,out)
	var wind = 3.0 if w=="wind" else 1.0
	# 地图上会动的东西（烟、风车、飞虫……）读这里（tools/art/map_format/map_env.gd）；“减少动态效果”开着时树也不摇
	MapEnv.weather = w if out else "sun"
	MapEnv.wind = wind
	MapEnv.reduced = UiMotion.reduced
	MapEnv.minute = int(state.get("minute",420)) if started else 420
	MapEnv.season = _art_season() if started else "spring"
	MapEnv.day = int(state.get("day",1)) if started else 0
	MapEnv.player = player.position if started and player!=null else Vector2.INF
	var ppos = player.global_position if started and player!=null and player.is_inside_tree() else Vector2(-100000,-100000)
	if ppos!=_player_pos_sent:  # 草、作物让人；变了才写（每帧写渲染端参数有开销）
		_player_pos_sent = ppos
		RenderingServer.global_shader_parameter_set("player_pos",ppos)
	_record_touch()
	if UiMotion.reduced: wind = 0.0
	if wind!=_wind_strength:
		_wind_strength = wind
		RenderingServer.global_shader_parameter_set("wind_strength",wind)

## 人踩过的草、作物晃两下再停（2026-11-13，用户：作物所有阶段都要，跑步晃得大一点）：每走过半格记一个落脚点（位置、时刻、力度），
## 最近四个放进全局着色器参数 touch_0～3，grass_sway、crop_sway 两个着色器按它晃；时刻用 amb_now（和这里同一个钟）。
var _touch_cell = Vector2i(-99999,-99999)
var _touch_i = 0
var _touch_last = -100.0
var _player_pos_sent = Vector2.INF
func _record_touch() -> void:
	if elapsed-_touch_last<1.5: RenderingServer.global_shader_parameter_set("amb_now",elapsed)  # 只在还在晃的时候走钟
	if not started or player==null or not player.is_inside_tree(): return  # 换了半格就算踩下一步（不看 moving，被推着走也算）
	var p = player.global_position
	var cell = Vector2i(floori(p.x/8.0),floori(p.y/8.0))
	if cell==_touch_cell: return
	_touch_cell = cell
	_touch_i = (_touch_i+1)%4
	_touch_last = elapsed
	RenderingServer.global_shader_parameter_set("amb_now",elapsed)
	RenderingServer.global_shader_parameter_set("touch_%d" % _touch_i,Vector4(p.x,p.y,elapsed,1.6 if player.running else 1.0))

## 每天随机刷新的点位（2026-11-08）：日子变了（或刚读档）就把捕虫点、野菜、小石块、草丛、积水的标记挪到今天的位置。
var _spots_day = ""
func _place_daily_spots() -> void:
	# 换了存档（种子不同）同一天也要重摆。
	var key = "%d|%d" % [Map.spot_seed,int(state.get("day",1))]
	if key==_spots_day: return
	_spots_day = key
	for pair in [[capture_nodes,"capture"],[forage_nodes,"forage"],[stone_nodes,"stone"],[bush_nodes,"bush"],[puddle_nodes,"puddle"]]:
		for id in pair[0]:
			var node = pair[0][id]
			if not is_instance_valid(node): continue
			node.position = Map.capture_spot(id) if pair[1]=="capture" else Map.forage_spot(id) if pair[1]=="forage" else Map.stone_spot(id) if pair[1]=="stone" else Map.bush_spot(id) if pair[1]=="bush" else Map.puddle_spot(id)
			node.queue_redraw()

## 试炼之窟 floors (see mine_view.gd).
func _enter_mine(floor: int) -> void:
	_close_modal()
	if _command("mine_enter",{"floor":floor}).get("ok",false): open_mine()

## 九曲旧矿的矿口（2026-11-09）：从第 1 层或到过的休息层下去，在矿里就回到那一层。
func show_old_mine() -> void:
	var pit = session.old_mine_status()
	PopupView.open(self,Loc.t("ui.mine.old_name"),Loc.t("ui.mine.old_desc"),"mine",_close_modal)
	modal_body.add_child(PopupView.progress(self,_item_icon("pickaxe"),int(pit.get("deepest",0)),int(pit.get("floors",60)),Loc.t("ui.mine.old_deepest", {"deepest": int(pit.get("deepest",0)), "floors": int(pit.get("floors",60))})))
	if int(pit.get("floor",0))>0: modal_body.add_child(PopupView.button(self,"ur_act_door",Loc.t("ui.temple.mine_return", {"floor": int(pit.floor)}),open_mine.bind("old"),true,str(int(pit.floor))))
	else:
		for depth in pit.get("entries",[1]): modal_body.add_child(PopupView.button(self,"ur_act_door",Loc.t("ui.temple.mine_enter", {"floor": int(depth)}),_enter_old_mine.bind(int(depth)),true,str(int(depth))))

func _enter_old_mine(depth: int) -> void:
	_close_modal()
	if _command("old_mine_enter",{"floor":depth}).get("ok",false): open_mine("old")

func open_mine(cave: String = "trial") -> void:
	_close_modal()
	if is_instance_valid(investigate_view): return
	investigate_view = MineView.new()
	investigate_view.cave = cave
	investigate_view.setup(self)
	var layer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	layer.add_child(investigate_view)
	investigate_view.tree_exited.connect(layer.queue_free)

## Opens the close-up search of a stone or grass clump (see investigate_view.gd).
func investigate(search_kind: String, target_id: String) -> void:
	if is_instance_valid(investigate_view): return
	investigate_view = InvestigateView.new()
	investigate_view.setup(self,search_kind,target_id)
	var layer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	layer.add_child(investigate_view)
	investigate_view.tree_exited.connect(layer.queue_free)

func _bush_point(id: String) -> Dictionary:
	for point in state.get("bushes",[]):
		if point.id==id: return point
	return {}

func _draw_bush(marker: Node2D, id: String) -> void:
	if not _bush_point(id).get("available",false) or not _art_loaded: return
	if _draw_planned(marker, "bush_clump"): return
	var visual = art.visual_cached("scenery:grass_clump",{"usage":"map","season":_art_season()})
	ContentSprite.draw_ground_shadow(marker,Vector2.ZERO,visual)
	ContentSprite.draw_variant(marker,Vector2.ZERO,visual,elapsed)

func _nearby_bush() -> String:
	for id in Map.BUSH_SPOTS:
		if Map.bush_area(id)==area and player.position.distance_to(Map.bush_spot(id))<=Map.STONE_REACH and _bush_point(id).get("available",false): return id
	return ""

func _nearby_stone() -> String:
	for id in Map.STONE_SPOTS:
		if Map.stone_area(id)==area and player.position.distance_to(Map.stone_spot(id))<=Map.STONE_REACH and _stone_point(id).get("available",false): return id
	return ""

func _nearby_forage() -> String:
	for id in Map.FORAGE_SPOTS:
		if Map.forage_area(id)==area and player.position.distance_to(Map.forage_spot(id))<=Map.FORAGE_REACH and _forage_point(id).get("available",false): return id
	return ""

func _nearby_orchard() -> String:
	if area!=World.FARM: return ""
	# 六个默认果树位，加上种在别的格的果树（2026-11-15，节点见 _sync_fruit_nodes）
	for plot in orchard_nodes:
		if player.position.distance_to(Map.orchard_center(plot))<=Map.REACH*0.7: return plot
	return ""

func _site_position(id: String) -> Vector2:
	return Map.site_position(id) # 斗虫塔的点按地图点位放（2026-11-13）

func _draw_site(marker: Node2D, id: String) -> void:
	marker.draw_rect(Rect2(-20,-22,40,22),Color("d8bc8a"))
	marker.draw_rect(Rect2(-14,-14,28,6),Color("8fbf6a"))
	for index in 4: marker.draw_rect(Rect2(-22+index*11,-31,11,9),Color("d9654f") if index%2==0 else Color("f4ecd1"))
	marker.draw_rect(Rect2(-22,-31,44,31),Color("4a3524"),false,1)
	var title = str(Map.SITES[id].name)
	var width = font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,6).x
	marker.draw_string(font,Vector2(-width/2,-2),title,HORIZONTAL_ALIGNMENT_LEFT,-1,6,Color("4a3524"))

## 村民刷新：取会话里的村民（约 0.8 毫秒）和更新 56 个节点、算气泡（约 0.7 毫秒）。平时每 0.25 秒一次、拆在相邻两帧做
## （_process 里先 _fetch_npcs、下一帧 _apply_npcs，2026-11-16 卡顿：同一帧做完约 2 毫秒）；别处直接调这个就一次做完。
func _update_npcs() -> void:
	_fetch_npcs()
	_apply_npcs()

var _npcs_fetched := false   # 取过村民、节点还没按它更新（下一帧更新）
func _fetch_npcs() -> void:
	npc_refresh = 0.25
	characters = session.live_characters()
	_npcs_fetched = true

func _apply_npcs() -> void:
	_npcs_fetched = false
	var outfit = _art_outfit()
	_tell_wedding()
	for c in characters:
		var node = npc_nodes.get(c.id)
		var fresh_node: bool = node==null
		if node==null:
			# 村民地图精灵（npc_sprite.gd，走路、跑步图在 assets/characters/<编号>/）；还没有美术的画色块。
			node = NpcSprite.new()
			node.name = "Npc_"+str(c.id)
			node.setup(str(c.id),Color(str(c.portrait_color)),str(c.name),font)
			node.water_probe = _npc_in_water  # 走进水里（泡汤点在池子里）腿没进水里（2026-11-16）
			layer.add_child(node)
			npc_nodes[c.id] = node
		# 上一帧画面上人在哪；刚建的、上一帧不在这张图上（刚进屋、刚换图）的算 INF：直接摆好，不从旧位置走过来
		var was_at: Vector2 = node.position+node._lag if not fresh_node and node.visible and node.area_id==str(c.get("area","")) else Vector2.INF
		node.position = Vector2(c.position[0],c.position[1]).round()
		var bed_walking := false
		# 先绕到可走的床边站点，再上床。
		if str(c.get("seat",{}).get("pose",""))=="lie" and not story_actors.has(c.id):
			var bed_seat: Dictionary = session._seat_by_id(str(c.seat.id))
			var stand := _bed_stand(str(c.id), bed_seat)
			if stand==Vector2.INF:
				_bed_route.erase(c.id)
				node.position = Vector2(roundf(float(c.seat.pos[0])),maxf(node.position.y,roundf(float(c.seat.get("foot",c.seat.pos)[1])+BED_STEP)))
			else:
				bed_walking = not _bed_walk(str(c.id),node,bed_seat,((bed_seat.foot as Vector2)+stand).round(),was_at)
		elif _bed_route.has(c.id) and not story_actors.has(c.id):
			# 早上下床：起身的过程里人留在床边站点；站直以后绕回床尾那一角（另一侧来的）再走去日程的地方
			_bed_leave(str(c.id),node,was_at)
		node.running = bool(c.get("running",false))
		node.season = str(state.get("season","spring"))  # 夏秋冬换对应季节的走路、跑步图（npc_sprite.gd）
		# 节日当天换浴衣、新年装、百鬼夜行的走路图，没有图退回季节版（character_art.gd）；在汤屋浴池一侧换裹浴巾的（2026-11-16，会话给 outfit）
		var bath_wear = str(c.get("outfit",""))
		node.outfit = bath_wear if bath_wear!="" else outfit
		# 浴巾走路图没到之前：不演“穿着衣服走到池边、往下蹲再变浴巾”，这个人在浴池一侧只在泡着时出现、直接是泡汤的样子
		node.instant_pose = bath_wear!="" and not node.has_outfit_art()
		# 村民过更衣室那道门不黑屏：这边门口消失，隔一小会儿（CHANGE_HIDE）从另一头出来、已经换好。只是画面上藏一下，
		# 穿什么仍只看在门的哪一侧（会话给的 outfit）。头一次见到这个人（开档、读档、进图）不藏。
		if _npc_wear.has(c.id) and World.outfit_in(str(_npc_wear[c.id]))!=bath_wear:
			_npc_changing[c.id] = CHANGE_HIDE
			# 藏完从门口出现：村民的位置按游戏分钟一步步走，过门后第一步已经离门一截，所以按门的位置算
			var door_at = _door_arrival(str(_npc_wear[c.id]),str(c.get("area","")))
			_npc_change_from[c.id] = door_at if door_at!=Vector2.INF else node.position
		_npc_wear[c.id] = str(c.get("area",""))
		node.face = "" if story_actors.has(c.id) else str(c.get("face",""))  # 节日站位的朝向（2026-11-09）
		node.area_id = str(c.get("area",World.FARM))
		# 坐到椅凳物件上（2026-11-16，会话 _seat_villagers 给 seat）：坐点、朝向、椅凳往哪边拉；人完全站起来以后才清掉
		var seat_info: Dictionary = c.get("seat",{}) if not story_actors.has(c.id) and not bed_walking else {}
		var switched_seat: bool = not seat_info.is_empty() and node.seat_id != "" and node.seat_id != seat_info.id
		if not seat_info.is_empty():
			node.seat_id = str(seat_info.id)
			node.seat_bound = true
			node.layer_seat = node.layer_for(session._seat_by_id(node.seat_id))
			node.seat_pose = str(seat_info.get("pose","chair"))
			node.seat_shift = Vector2(float(seat_info.pos[0]),float(seat_info.pos[1]))-node.position
			node.chair_pull = Seats.pull_dir(str(seat_info.face)) if bool(seat_info.get("movable",false)) else Vector2.ZERO
		elif node.seat_id!="" and not node.posing():
			node.seat_id = ""; node.seat_bound = false; node.seat_shift = Vector2.ZERO; node.chair_pull = Vector2.ZERO
			node.layer_seat = {}
		var stance = "" if story_actors.has(c.id) or bed_walking else str(c.get("stance",""))  # 坐、泡温泉、看书（村民生活改造 2026-11-12）
		# 2026-11-16：泡汤的点不在水里（云隐温泉“露天温泉池”的点落在池边石板上）就照旧站着，别坐在石板上“泡汤”
		# 汤屋男汤、女汤的池子是家具不是水面地面，点在池里（2026-11-16 挪进池水）就算在水里
		var bath_pt = str(c.get("location_id","")).get_slice("/",1)
		if stance=="soak" and World.water_kind_at(str(c.get("area","")),node.position)=="" and not (bath_pt.begins_with("男汤·") or bath_pt.begins_with("女汤·")): stance = ""
		node.stance = stance
		if not seat_info.is_empty() and (was_at == Vector2.INF or switched_seat):
			node.arrive_seated()
		node.museum_reading = not story_actors.has(c.id) and not bool(c.get("walking",false)) \
				and str(c.get("location_id",""))==session.Village.MUSEUM_READING_SPOT and str(c.get("activity",""))==session.Village.READING_ACT
		# 日程活动配补画的动作（扫地、写字、站着干活，2026-11-22，规则 config/villager_work_poses.json）：站定、没坐时 npc_sprite 才画
		node.work_pose = -1 if story_actors.has(c.id) or bool(c.get("walking",false)) or stance!="" else WorkPoses.pose_for(str(c.get("activity","")))
		# 闲聊的两人面朝对方（只给站着、没有固定朝向的人）；不在闲聊的，停下时朝日程给的方向（看货架、对着店主、转个身，villager_idle.gd）
		if node.face=="" and stance=="" and not bool(c.get("walking",false)): node.face = str(chat_facing.get(str(c.id),c.get("idle_face","")))
		# 泡汤的人在池子里，按脚底排前后会排到池子图后面整个被盖住：画在上一层（2026-11-16）。下水、出水的过程里姿势还没到位或已经清空，
		# 按画出来的位置看：人还在池子格、池沿格（只有村民能走的格）上就一直画在上一层
		var drawn_cell = Vector2i(((node.position+(node.drawn_offset() if node.has_method("drawn_offset") else Vector2.ZERO))/16.0).floor())
		node.z_index = 1 if stance=="soak" or node.in_bath() or VillagerRoutes.villager_only(str(c.get("area",""))).has(drawn_cell) else 0
		node.visible = bool(c.get("visible",true)) and str(c.get("area",World.FARM))==area
		if _npc_changing.has(c.id):
			node.visible = false
			if bath_wear!="": c["visible"] = false
		elif _npc_change_from.has(c.id):
			# 换好了：从门口出现、走着追上（藏的那一小会儿里人已经往前走了）
			var door: Vector2 = _npc_change_from[c.id]
			_npc_change_from.erase(c.id)
			if node.visible and not node.instant_pose and door.distance_to(node.position)<=80.0: node.appear_from(door)
		if node.instant_pose and stance!="soak":  # 浴巾图没到：在浴池一侧没泡着的（更衣处、走向池子）先不显示，也不能搭话
			node.visible = false
			c["visible"] = false  # 会话给在浴池一侧的人的是副本（_seat_villagers），改它不动会话的数据
		_hold(node,str(c.get("area",World.FARM)))
		if story_actors.has(c.id):
			node.position = story_actors[c.id]; node.visible = true; _hold(node,area)
		# 名字只在走近（3 格内）时显示：56 个人站在一起时名字不叠成一片（2026-11-07）。
		node.near = node.visible and player!=null and player.position.distance_to(node.position)<=48.0
	# 人挤在一起时（节日会场）3 格内只显示最近的两个人的名字，不叠成一片（2026-11-09）。
	var near_list = []
	for id in npc_nodes:
		var nn = npc_nodes[id]
		if is_instance_valid(nn) and nn.near: near_list.append([player.position.distance_squared_to(nn.position),id])
	if near_list.size()>2:
		near_list.sort()
		for i in range(2,near_list.size()): npc_nodes[near_list[i][1]].near = false
	# 泡泡只给眼前这张图上看得见的人，人多时（节日）离主角近的优先（组件最多 32 人）。
	var shown = []
	for c in characters:
		var n = npc_nodes.get(c.id)
		if n!=null and n.visible and player!=null: shown.append([player.position.distance_squared_to(n.position),str(c.id)])
	shown.sort()
	emotes.sync_actors(["player"]+shown.map(func(row): return row[1]))
	_tick_npc_emotes()

## 日常气泡（2026-11-16，规则 config/villager_emotes.json，逻辑 npc_emotes.gd）：弹窗、过场停着时不走。
func _tick_npc_emotes() -> void:
	var dt = clampf(float(elapsed)-_emote_seen,0.0,0.5)
	_emote_seen = float(elapsed)
	if not started or player==null or dt<=0.0 or is_paused(): return
	var day = int(state.get("day",1))
	if int(_emote_festival[0])!=day: _emote_festival = [day, not session.festival_status().is_empty()]
	var social: Dictionary = state.get("social",{})
	var actors = []
	var reach = float(NpcEmotes.rules().get("limits",{}).get("reach",150))+4.0   # 离主角远的人不冒气泡，先筛掉再组数据（2026-11-16 卡顿）
	for c in characters:
		var n = npc_nodes.get(c.id)
		if n==null or not is_instance_valid(n) or not n.visible or story_actors.has(c.id): continue
		var pos = n.position+(n.drawn_offset() if n.has_method("drawn_offset") else Vector2.ZERO)
		if pos.distance_to(player.position)>reach: continue
		actors.append({"id":str(c.id),"pos":pos,"activity":str(c.get("activity","")),
			"stance":str(n.stance),"walking":bool(c.get("walking",false)),"asleep":bool(c.get("asleep",false)),
			"stars":int(social.get(c.id,{}).get("stars",0)),"idle":("traffic:"+str(c.traffic)) if str(c.get("traffic",""))!="" else str(c.get("idle_kind",""))+":"+str(c.get("idle","")),"birthday":int(c.get("birthday",0))==(day-1)%112+1})
	var info: Dictionary = World.AREAS.get(area,{})
	var result = npc_emotes.tick(dt,actors,{"player":player.position,"weather":str(state.get("weather","sun")),"season":str(state.get("season","spring")),"minute":int(state.get("minute",360)),
		"outdoors":not bool(info.get("interior",false)) and not World.sheltered(area),"festival":bool(_emote_festival[1]),"held_tier":_held_gift_tier},emotes)
	for id in chat_facing:
		if result.facing.get(id) != chat_facing[id] and is_instance_valid(npc_nodes.get(id)):
			npc_nodes[id].end_chat_gesture()
	chat_facing = result.facing
	var gestures: Dictionary = NpcEmotes.rules().chat.gestures
	for fired in result.fired:
		if fired[2] == "chat":
			var speaker = npc_nodes[fired[0]]
			speaker.start_chat_gesture(gestures.get(fired[1], gestures.default), gestures.seconds, speaker.face if speaker.face != "" else chat_facing[fired[0]])

func _clear_chat_gestures() -> void:
	for id in chat_facing:
		if is_instance_valid(npc_nodes.get(id)): npc_nodes[id].end_chat_gesture()
	chat_facing = {}

## 主角手里那样东西，这位村民是哪一档（最爱、喜欢、讨厌……）；没送过他这样东西（还不知道喜好）返回空。
func _held_gift_tier(npc_id: String) -> String:
	if str(held_id)=="": return ""
	for g in session.gift_log(npc_id).get("gifts",[]):
		if str(g.item_id)==str(held_id): return str(g.tier)
	return ""

## 村民脚下是不是水：水面地面，或汤屋室内浴池里的泡汤点那一格（池子是家具不是水面地面，点 2026-11-16 挪进了池水里）。
var _bath_cells := {}  # 图 → {格: true}
func _npc_in_water(area_id: String, pos: Vector2) -> bool:
	# 汤屋男汤、女汤的池子是家具不是水面地面，泡汤点所在的格算水里（2026-11-16）
	return World.water_kind_at(area_id,pos)!="" or VillagerRoutes.bath_cells(area_id).has(Vector2i((pos/16.0).floor()))

func _draw_emotes() -> void:
	for bubble in emotes.snapshot():
		var node = player if bubble.actor_id=="player" else npc_nodes.get(bubble.actor_id)
		if node==null or not is_instance_valid(node) or not node.is_visible_in_tree(): continue
		# 头顶气泡按姿势的头顶高度画（2026-11-16：村民坐着、泡汤时头比站着低）
		var head = emote_layer.to_local(node.global_position)+Vector2(0,node.head_y() if node.has_method("head_y") else -31.0)
		if node.has_method("drawn_offset"): head += node.drawn_offset()
		# 弹出、淡出（2026-11-16；“减少动态效果”时不放大，只淡入淡出）
		var mo = EmoteBubbles.motion(bubble,UiMotion.reduced)
		emotes.draw_bubble(emote_layer,head,bubble.emote_id,1.3*float(mo.scale),float(mo.alpha))
	# 信箱里有没看的信：邮筒上方浮一枚信封（2026-11-16 走查：原来邮筒上没有任何标记）
	if started and not overview and area==World.FARM and player!=null and player.get_parent()!=null and session.unread_letters()>0:
		var art = UiSkin.tex("ur_act_mail")
		if art!=null:
			var at = emote_layer.to_local(player.get_parent().to_global(Map.farm_point("邮筒")))+Vector2(0,-44.0+sin(Time.get_ticks_msec()/300.0)*1.5)
			emote_layer.draw_texture_rect(art,Rect2(at-Vector2(6,5),Vector2(12,9.5)),false)

func _index_characters() -> void:
	characters_by_id.clear()
	var local := []
	for c in characters:
		if not characters_by_id.has(str(c.id)): characters_by_id[str(c.id)] = c
		if str(c.get("area",World.FARM))==area and bool(c.get("visible",true)): local.append(c)
	if local != local_characters: _hud_hint_dirty = true
	local_characters = local

func _character(id: String) -> Dictionary:
	return characters_by_id.get(id,{})

func _nearby_npc() -> String:
	# 右键（用户 2026-11-09 照星露谷）：点到人身上就是这个人（人的坐标是脚底，身子在上面一点）；点在别处就不找人，免得抢了收获、开门这些
	if mouse_target:
		var m = get_global_transform_with_canvas().affine_inverse()*mouse_screen_position
		var pick = ""
		var near = 16.0
		for c in local_characters:
			if str(c.get("area",World.FARM))!=area or not bool(c.get("visible",true)): continue
			var at = Vector2(c.position[0],c.position[1])
			if player.position.distance_to(at)>Map.NPC_REACH: continue
			var d = m.distance_to(at+Vector2(0,-12))
			if d<=near:
				pick = str(c.id)
				near = d
		return pick
	var best = ""
	var distance = Map.NPC_REACH
	for c in local_characters:
		if str(c.get("area",World.FARM))!=area or not bool(c.get("visible",true)): continue
		var at = Vector2(c.position[0],c.position[1])
		var d = player.position.distance_to(at)
		# 村民多了以后（2026-11-07）：按 E 先对着面前的人，贴身一格内的也算；背后、侧面路过的不抢翻石头、砍树这些
		if d>16.0 and player.facing!=Vector2.ZERO and (at-player.position).normalized().dot(player.facing.normalized())<0.3: continue
		if d<=distance:
			best = str(c.id)
			distance = d
	return best

## 和村民互动的统一入口（2026-11-16 用户：“就跟星露谷物语一样，你点击村民的话，直接就对话了。然后送礼的话，就是举着物品跟村民对话。”）。
## 原来这里先弹一个村民面板（交谈、送礼、斗虫、心愿……）；现在：
## - 村民睡着、不方便：只在提示栏说一句，不弹窗；
## - 手上拿着竹编手环、星石戒指且条件够：交往、求婚；
## - 手上拿着这位村民交物心愿要的东西且数量够：交心愿；
## - 手上拿着能送的东西、今天这周还能送：送礼（贵重或不可再得的先问一句，规则在 config/control_feel.json 的 gift_confirm）；
## - 别的情况（空手、拿着工具种子、送礼次数用完……）：直接对话。斗虫图标、心愿、修船这些在对话框里（_dialogue_extras）。
## 节日、商店窗口里的“和××说话”按钮也走这里。
func show_npc(id: String, talk_only: bool = false) -> void:
	var c = _character(id)
	if c.is_empty(): return
	_close_modal()
	if not c.available:
		tell(Loc.t("ui.npc.asleep" if c.get("asleep",false) else "ui.npc.unavailable", {"name": c.name}))
		return
	var item = _held()
	var note := ""  # 手上的东西这次给不出去的原因，写在话下面
	if not talk_only and item!=null and tool<0 and not bool(item.get("tool",false)):
		var held = str(item.id)
		# 交往、求婚（游戏档案：10 心送竹编手环交往，14 心送星石戒指求婚）；条件不够就照常对话，东西不会被当礼物送掉（它们本来就不能送）
		if session.Village.romance(id) and held in [session.Village.DATING_ITEM,session.Village.PROPOSAL_ITEM]:
			var st = state.get("social",{}).get(id,{})
			var rel = str(st.get("npc",{}).get("relationship","single"))
			var stars = int(st.get("stars",0))
			if held==session.Village.DATING_ITEM and rel=="single" and stars>=10:
				_romance("dating_start",id)
				return
			if held==session.Village.PROPOSAL_ITEM and rel=="dating" and stars>=14 and not _has_commitment():
				_romance("propose",id)
				return
			if held==session.Village.PROPOSAL_ITEM and rel in ["single","dating"] and _has_commitment(): note = Loc.t("ui.npc.already_committed")
			elif held==session.Village.DATING_ITEM and rel=="single": note = Loc.t("ui.npc.dating_need_hearts", {"name": str(c.name)})
			elif held==session.Village.PROPOSAL_ITEM and rel in ["single","dating"]: note = Loc.t("ui.npc.proposal_need_hearts")
		# 交物心愿排在送礼前面：心愿要的东西多半也能当礼物送，不能被送掉
		var wish = _open_wish(id)
		if not wish.is_empty() and _wish_kind(id,int(wish.star))=="give" and wish.needs.has(held) and wish.needs.keys().all(func(need): return _quantity(str(need))>=int(wish.needs[need])):
			_complete_wish(id,int(wish.star))
			return
		# 送礼：以会话的名单为准（能不能送、今天这周还能不能送、品质要对上）
		if session._gift_allowed(held):
			var candidates = session.gift_candidates(id)
			if candidates.get("ok",false) and candidates.get("available",false):
				for row in candidates.get("items",[]):
					if str(row.item_id)!=held or int(row.quality)!=int(item.get("quality",0)) or not row.can_gift: continue
					var why = _gift_confirm_reason(held)
					if why!="":
						_confirm(Loc.t("ui.npc.gift_confirm_title", {"item": _item_name(held), "name": str(c.name)}),Loc.t("ui.npc.gift_confirm_disliked" if why=="disliked" else "ui.npc.gift_confirm_body"),_gift.bind(id,held,int(row.quality)),_close_modal)
					else: _gift(id,held,int(row.quality))
					return
			elif str(candidates.get("blocked_reason","")) in ["gift_daily_limit","gift_weekly_limit"]:
				note = "（%s）" % _error_text(str(candidates.blocked_reason))  # 每人每天一次、每周两次：送不了就照常说话，说一句为什么没送
	_talk(id,note)

## 现在对着这位村民按互动键，手上的东西会不会当礼物送出去（头顶提示用）：是就返回那件东西的编号，不是返回 ""。
## 条件和 show_npc 的送礼分支一样（手上不是工具、东西能送、今天这周还能送；交心愿、手环戒指排在送礼前面，那些不算）。
## 每帧都会问，结果按（村民、手上的东西、账本这一版）记着，只有做过事（账本换了一版）才重算。
var _hand_gift_key := []
var _hand_gift_item := ""
func _hand_gift(id: String) -> String:
	var item = _held()
	if item==null or tool>=0 or bool(item.get("tool",false)) or session.ledger==null: return ""
	var held = str(item.id)
	var key = [id,held,session.ledger.get_instance_id()]
	if key==_hand_gift_key: return _hand_gift_item
	_hand_gift_key = key
	_hand_gift_item = ""
	if not session._gift_allowed(held) or not session.gift_today(id).get("can",false): return ""
	if session.Village.romance(id) and held in [session.Village.DATING_ITEM,session.Village.PROPOSAL_ITEM]: return ""
	var wish = _open_wish(id)
	if not wish.is_empty() and _wish_kind(id,int(wish.star))=="give" and wish.needs.has(held) and wish.needs.keys().all(func(need): return _quantity(str(need))>=int(wish.needs[need])): return ""
	_hand_gift_item = held
	return held

## 商店、节日窗口里和跟前的人说话的按钮（窗口开着换不了手上的东西）：“和××说话”只说话；
## 手上拿着给得出去的东西（能送的、心愿要的、手环戒指）时另出一颗“把手上的××给××”，走 show_npc。每项 [文字, 回调]。
func _npc_buttons(id: String) -> Array:
	var who = str(_character(id).get("name",""))
	var rows := [[Loc.t("ui.npc.talk_btn", {"name": who}),show_npc.bind(id,true)]]
	var item = _held()
	if item==null or tool>=0 or bool(item.get("tool",false)): return rows
	var held = str(item.id)
	var wish = _open_wish(id)
	var wanted = not wish.is_empty() and _wish_kind(id,int(wish.star))=="give" and wish.needs.has(held)
	var rel = str(state.get("social",{}).get(id,{}).get("npc",{}).get("relationship","single"))
	var token = session.Village.romance(id) and ((held==session.Village.DATING_ITEM and rel=="single") or (held==session.Village.PROPOSAL_ITEM and rel in ["single","dating"]))
	if wanted or session._gift_allowed(held) or token:
		rows.append([Loc.t("ui.npc.give_held_btn", {"item": _item_name(held), "name": who}),show_npc.bind(id)])
	return rows

## 已经和谁订婚或结婚了（好感核心：有婚约就不能再向别人求婚）。
func _has_commitment() -> bool:
	return state.get("social",{}).values().any(func(st): return str(st.get("npc",{}).get("relationship","")) in ["engaged","married"])

## 这位村民这一档心愿是哪一种：give 交物、talk 商量、meet 约定、home 在家陪。
func _wish_kind(id: String, star: int) -> String:
	return str(session.Village.person(id).get("wishes",{}).get(str(star),{}).get("kind","give"))

## 送出去前要不要先问一句：贵重的（单价不低于 min_price）或不可再得的（categories 里的类别，如古物）。别的照星露谷直接送。
func _gift_needs_confirm(item_id: String) -> bool:
	return _gift_confirm_reason(item_id)!=""

## 为什么要先问："valuable" 贵重或不可再得（categories）；"disliked" 村里人多半不爱收、又常拿在手上的基础材料（disliked：木材、石头、纤维、矿石、饲料、钓饵、垃圾）；"" 不问。
func _gift_confirm_reason(item_id: String) -> String:
	var rule: Dictionary = FeelRules.control_feel().get("gift_confirm",{})
	var meta: Dictionary = GameConfig.Economy.item_metadata_readonly(item_id)
	var kinds: Array = rule.get("categories",[])
	if int(meta.get("source_sale_price",0))>=int(rule.get("min_price",500)) or str(meta.get("cls","")) in kinds or str(meta.get("category","")) in kinds: return "valuable"
	var plain: Array = rule.get("disliked",[])
	if item_id in rule.get("disliked_items",[]) or str(meta.get("cls","")) in plain or str(meta.get("category","")) in plain: return "disliked"
	return ""

## 对话说完以后这位村民此刻有的事（原来村民面板上的各项，条件照旧）：每项 ["label", 文字] 或 ["button", 文字, 回调, 能不能点]。
## extra：这次挂哪一条附加提示（"wish" 心愿、"romance" 交往状态；"all" 全挂，测试和工具用；别的值一条都不挂）。
## 修船、复评、惊蛰宫任务、风物志这些能办的事不算附加提示，每次都在。
func _npc_options(id: String, extra: String = "all") -> Array:
	var c = _character(id)
	var rows := []
	if c.is_empty(): return rows
	var wish = _open_wish(id) if extra in ["all","wish"] else {}
	if not wish.is_empty():
		# 对话框下面只有一行小字：写心愿的题目和谢礼，全文在右上角心愿标记的悬停提示里（2026-11-16 对话框改成下方一条）
		var thanks = _wish_reward_text(id,int(wish.star))
		rows.append(["label",Loc.t("ui.npc.wish_row_thanks" if thanks!="" else "ui.npc.wish_row", {"star": int(wish.star), "text": str(wish.text).get_slice("——",0), "thanks": thanks})])
		rows.append_array(_wish_rows(id,c,wish))
	# 天镜湖的旧船（2026-11-07；2026-11-09 起交木板、钉子、生漆和工钱）：请浦田岩男修。
	if id==str(World.BOAT.keeper) and not session.boat_status().get("repaired",true):
		var boat_cost = World.boat_cost()
		rows.append(["button",Loc.t("ui.npc.repair_boat_btn", {"cost": _cost_text(boat_cost)}),_repair_boat,_cost_ready(boat_cost)])
	# 三年生活评价（2026-11-07 主线）：第一次评价以后，在村务所找村长复评、领存放的纪念品。
	if id==MainStory.MAYOR and area=="room_office":
		var main = session.main_story_status()
		if not main.get("evaluation",{}).is_empty():
			rows.append(["button",Loc.t("ui.npc.evaluate_again_btn"),_evaluate_again,true])
			if not main.get("stored",[]).is_empty(): rows.append(["button",Loc.t("ui.npc.claim_eval_btn", {"items": "、".join(main.stored)}),_claim_evaluation,true])
	# 惊蛰宫修复的特殊任务（2026-11-12 主线，暂定）：给小澄看带来的鸣虫；问捐灯人家石灯笼底座上的名字。
	var ruin_main = session.main_story_status()
	var ruin_tasks: Dictionary = ruin_main.get("tasks",{})
	if id==MainStory.MIKO and ruin_main.get("needs",{}).has("ruin_06") and not ruin_tasks.has("cages"):
		var singers: Array = ruin_main.get("singers",[])
		rows.append(["button",Loc.t("ui.npc.show_cages_btn", {"have": mini(singers.size(),MainStory.CAGE_KINDS), "need": MainStory.CAGE_KINDS}),_ruin_task.bind("cages",id),singers.size()>=MainStory.CAGE_KINDS])
	var lamp_family = MainStory.lamp_family(id)
	if lamp_family!="" and ruin_main.get("needs",{}).has("ruin_10") and ruin_main.get("read",{}).has(MainStory.LAMP_CLUE) and not ruin_tasks.has("lamp_"+lamp_family):
		rows.append(["button",Loc.t("ui.npc.ask_lamps_btn"),_ruin_task.bind("lamps",id),true])
	if extra in ["all","romance"]: rows.append_array(_romance_rows(id,c))
	if id==session.Village.MAYOR: rows.append(["button",Loc.t("ui.chronicle.title"),show_chronicle,true])
	return rows

## 交往、求婚改成拿着手环、戒指来找对方（show_npc）；对话下面只留一句现在的关系和还差什么
func _romance_rows(id: String, c: Dictionary) -> Array:
	var rows := []
	if session.Village.romance(id):
		var st = state.get("social",{}).get(id,{})
		var stars = int(st.get("stars",0))
		match str(st.get("npc",{}).get("relationship","single")):
			"single":
				if stars>=10: rows.append(["label",Loc.t("ui.romance.can_date", {"name": str(c.name)})])
				elif stars>=8: rows.append(["label",Loc.t("ui.romance.soon_date", {"name": str(c.name)})])
			"dating": rows.append(["label",Loc.t("ui.romance.dating_status", {"hint": "" if _has_commitment() else Loc.t("ui.romance.can_propose" if stars>=14 else "ui.romance.soon_propose")})])
			"engaged": rows.append(["label",Loc.t("ui.romance.engaged", {"date": _date_text(int(st.npc.proposal_day)+3)})])
	return rows

## 对话下面最多挂一条附加提示（2026-11-16 主管定：第一次见面挂三四种看不过来）：心愿 > 想换虫 > 听说哪里有虫 > 交往状态，
## 按这个先后挑上次没给这个人挂过的那一种，其余下次说（换虫按周给、听说哪里有虫每天随机，下次聊照样会有）。
var _extra_last := {}
func _dialogue_extra_pick(id: String, result: Dictionary) -> String:
	var kinds := []
	if not _open_wish(id).is_empty(): kinds.append("wish")
	if not result.get("trade_offer",{}).is_empty(): kinds.append("trade")
	if str(result.get("insect_hint",""))!="": kinds.append("hint")
	var c = _character(id)
	if not c.is_empty() and not _romance_rows(id,c).is_empty(): kinds.append("romance")
	if kinds.is_empty(): return ""
	var pick = str(kinds[0])
	for k in kinds:
		if str(k)!=str(_extra_last.get(id,"")):
			pick = str(k)
			break
	_extra_last[id] = pick
	return pick

func _romance(action: String, id: String) -> void:
	_close_modal()
	var r = _command(action,{"npc_id":id})
	if not r.get("ok",false): return
	var who = str(_character(id).get("name",""))
	if action=="dating_start": tell(Loc.t("ui.romance.dating_started", {"name": who}))
	else: tell(Loc.t("ui.romance.proposed", {"name": who, "date": _date_text(int(r.result.romance.wedding_day))}))

## 早上提示一句：婚礼那天（过场以后和剧情系统一起做；配偶当天搬进农场）、配偶帮忙浇了地。
var wedding_told = 0
func _tell_wedding() -> void:
	var today = int(state.get("day",0))
	if today<=wedding_told: return
	# 一天只查一次（查配偶帮没帮忙要读整份存档，不能每帧都查）
	wedding_told = today
	if not state.get("social",{}).values().any(func(st): return str(st.get("npc",{}).get("relationship",""))=="married"): return
	for id in state.get("social",{}):
		var npc = state.social[id].get("npc",{})
		if str(npc.get("relationship",""))=="married" and int(npc.get("wedding_day",0))==today:
			# 婚礼过场（2026-11-07）：没有弹窗时演（_process 里接 _check_story）。
			wedding_pending = id
			return
	var helper = session.spouse_help_today()
	if helper!="": tell(Loc.t("ui.romance.spouse_watered", {"name": session.Village.name_of(helper)}))

func show_duel(id: String) -> void:
	var c = _character(id)
	var st = session.duel_status(id)
	if c.is_empty() or st.is_empty(): return
	var duel_unlock: Dictionary = session.unlock_status().get("village_duels",{})
	if not duel_unlock.get("open",true):
		tell(Loc.t("ui.duel.locked", {"need": str(duel_unlock.get("need",Loc.t("ui.temple.short_name")))}))
		return
	# 图形化切磋面板（2026-11-16 用户：原来全是文字太简陋），画法见 duel_panel.gd。
	_new_modal(Loc.t("ui.duel.title",{"name":str(c.name)}),"","duel",_close_modal)
	if is_instance_valid(modal_text): modal_text.visible = false
	DuelPanel.build(self,id,str(c.name),st)

## 四种心愿（2026-11-07，资料见 tools/data/build_villagers.py）：交物交东西；商量答一句；约定先答应、到那天那个时段去约好的地方见；
## 在家等对方在家时陪着待一会儿。会话核对条件（wish_complete、wish_accept）。
func _wish_rows(id: String, c: Dictionary, wish: Dictionary) -> Array:
	var rows := []
	var star = int(wish.star)
	var row: Dictionary = session.Village.person(id).get("wishes",{}).get(str(star),{})
	var who = str(c.get("name",""))
	if row.get("kind","give")!="meet" and not state.get("accepted_wishes",{}).has("%s:%d" % [id,star]):
		rows.append(["button",Loc.t("ui.wish.accept"),_accept_wish.bind(id,star),true])
	match str(row.get("kind","give")):
		"talk":
			for reply in [Loc.t("ui.wish.reply_own"),Loc.t("ui.wish.reply_listen", {"name": who})]:
				rows.append(["button",reply,_complete_wish.bind(id,star),true])
		"meet":
			var ap: Dictionary = state.get("wish_appointments",{}).get(id,{})
			var today = int(state.get("day",0))
			var where = str(session.Village.place(str(row.get("meet",""))).get("name",""))
			if ap.is_empty() or int(ap.get("star",0))!=star or int(ap.get("day",0))<today:
				if not ap.is_empty() and int(ap.get("day",0))<today: rows.append(["label",Loc.t("ui.wish.missed_appt")])
				rows.append(["button",Loc.t("ui.wish.accept_appt", {"place": where}),_accept_wish.bind(id,star),true])
			elif int(ap.day)>today:
				rows.append(["label",Loc.t("ui.wish.appt_scheduled", {"day": _day_text(int(ap.day)), "place": where})])
			else:
				var minute = int(state.get("minute",0))
				rows.append(["button",Loc.t("ui.wish.meet_appt", {"place": where}),_complete_wish.bind(id,star),minute>=int(ap.from) and minute<int(ap.to)])
		"home":
			var room = str(session.Village.person(id).get("room",""))
			var place = str(c.get("location_id",""))
			var home_now = not bool(c.get("walking",false)) and (place.begins_with(room+"/") or place.begins_with("home/"))
			rows.append(["label",Loc.t("ui.wish.visit_home_hint", {"name": who})])
			rows.append(["button",Loc.t("ui.wish.visit_home_btn", {"name": who}),_complete_wish.bind(id,star),home_now])
		_:
			# 交物：把东西拿在手上来找对方就直接交了（show_npc）；背包里够也能在这里点
			rows.append(["label",Loc.t("ui.wish.deliver_hint", {"needs": _needs_text(wish.needs), "name": who})])
			rows.append(["button",Loc.t("ui.wish.complete_btn", {"needs": _needs_text(wish.needs)}),_complete_wish.bind(id,star),wish.needs.keys().all(func(item): return _quantity(str(item))>=int(wish.needs[item]))])
	return rows

## 心愿谢礼写成一句（钱、东西、体力上限、开放的东西）。
func _wish_reward_text(id: String, star: int) -> String:
	var row = Config.WISH_INFO.get(id,{}).get(str(star),[])
	if row.size()<2: return ""
	var prize: Dictionary = row[1]
	var parts = []
	if int(prize.get("money",0))>0: parts.append("%d G" % int(prize.money))
	for item in prize.get("items",{}): parts.append("%s ×%d" % [_item_name(str(item)),int(prize.items[item])])
	if str(prize.get("note",""))!="": parts.append(str(prize.note))
	return "、".join(parts)

func _day_text(day: int) -> String:
	return Loc.t("ui.date.season_day", {"season": Loc.t("ui.season." + ["spring","summer","autumn","winter"][((day-1)/28)%4]), "day": (day-1)%28+1})

## 心愿接下、完成分帧（2026-11-15，见 _split_command）：点的那一帧只提交命令，提示和重开村民窗口等界面数据补完再做；
## 失败照旧当场重开窗口。
func _accept_wish(id: String, star: int) -> void:
	_split_command("wish_accept",{"npc_id":id,"star":star},_accept_wish_after.bind(id))  # 失败时命令自己会在提示栏说原因

func _accept_wish_after(same: bool, r: Dictionary, id: String) -> void:
	_say_first_accept(r, id)
	if not r.result.has("appointment"):
		tell(Loc.t("ui.wish.accepted"))
		return
	var ap = r.result.appointment
	tell(Loc.t("ui.wish.appt_confirmed", {"name": str(ap.name), "day": _day_text(int(ap.day)), "place": str(ap.place_name)}))

## The wish this villager is waiting on now (its star reached, not yet done); empty if none.
func _open_wish(id: String) -> Dictionary:
	var status = state.get("social",{}).get(id,{})
	var info = Config.WISH_INFO.get(id,{})
	for star in [1,3,5,7,9,11,13,15,17,19]:
		if status.get("npc",{}).get("wishes",[]).has(star) or status.get("npc",{}).get("wishes",[]).has(float(star)): continue
		if int(status.get("stars",0))<star or not info.has(str(star)): return {}
		return {"star":star,"text":info[str(star)][0],"needs":Config.social().npcs[id].wishes[str(star)]}
	return {}

func _complete_wish(id: String, star: int) -> void:
	_split_command("wish_complete",{"npc_id":id,"star":star},_complete_wish_after.bind(id,star))  # 失败时命令自己会在提示栏说原因

## 第一次接下这位村民的心愿时本人说的一句（2026-11-22，用现有提示栏，不另做界面）。
func _say_first_accept(r: Dictionary, id: String) -> void:
	var line := str(r.get("result",{}).get("first_accept",""))
	if line!="": tell("%s：%s" % [str(_character(id).get("name","")),line])

func _complete_wish_after(same: bool, done: Dictionary, id: String, star: int) -> void:
	_say_first_accept(done, id)
	var got = done.get("result",{})
	var parts = []
	if int(got.get("wish",{}).get("money",0))>0: parts.append("%d G" % int(got.wish.money))
	for item in got.get("items",[]): parts.append("%s ×%d" % [_item_name(str(item.id)),int(item.quantity)])
	if str(got.get("wish",{}).get("note",""))!="": parts.append(str(got.wish.note))
	var said = Config.WISH_INFO.get(id,{}).get(str(star),[])
	# 完成心愿时对方说的话用对话框说（带立绘），收到的东西写在下面一行；别的窗口正开着就只在提示栏说
	var line = str(said[2]) if said.size()>2 and str(said[2])!="" else Loc.t("ui.wish.completed_default")
	var got_text = Loc.t("ui.wish.received", {"items": "、".join(parts)}) if not parts.is_empty() else ""
	if is_instance_valid(modal):
		tell("%s：%s%s" % [str(_character(id).get("name","")),line,got_text])
		return
	_show_dialogue(id,{"text":line,"gain":0})
	if got_text!="": modal_body.add_child(_label(got_text))

func _offer_altar(altar: String, insect: String) -> void:
	var done = _command("altar_offer",{"altar_id":altar,"insect_id":insect})
	if done.get("ok",false):
		var got = done.get("result",{}).get("altar",{})
		tell(Loc.t("ui.temple.offered_complete" if got.get("complete",false) else "ui.temple.offered", {"species": Loc.insect(str(got.get("species","")))}))
		if done.result.has("gift"): tell(Loc.t("ui.temple.golden_cicada"))
	show_temple()

func show_chronicle() -> void:
	var pages = session.chronicle_status()
	PopupView.open(self,Loc.t("ui.chronicle.title"),Loc.t("ui.chronicle.desc"),"chronicle",_close_modal)
	var walk = pages.footprints
	if int(walk.claimed_day)>0: modal_body.add_child(PopupView.badge(self,"icon_map",Loc.t("ui.chronicle.footprints_done", {"date": _date_text(int(walk.claimed_day)), "money": int(walk.money)}),PopupView.date_code(int(walk.claimed_day))))
	else:
		var missing = []
		for id in walk.missing: missing.append(World.area_name(str(id)))
		var text = Loc.t("ui.chronicle.footprints_prog", {"done": walk.visited.size(), "total": walk.visited.size()+walk.missing.size()})
		if not missing.is_empty(): text += Loc.t("ui.chronicle.missing_places", {"list": "、".join(missing)})
		modal_body.add_child(PopupView.card(self,"icon_map",text,[[Loc.t("ui.chronicle.claim_money", {"money": int(walk.money)}),_claim_chronicle.bind("footprints"),missing.is_empty(),"icon_coin",str(int(walk.money))]],"%d/%d" % [walk.visited.size(),walk.visited.size()+walk.missing.size()]))
	var sky = pages.weather
	if int(sky.claimed_day)>0: modal_body.add_child(PopupView.badge(self,"ur_ic_weather",Loc.t("ui.chronicle.weather_done", {"date": _date_text(int(sky.claimed_day))}),PopupView.date_code(int(sky.claimed_day))))
	else:
		var text = Loc.t("ui.chronicle.weather_prog", {"seen": int(sky.seen)})
		if not sky.missing.is_empty(): text += Loc.t("ui.chronicle.missing_weather", {"list": "、".join(sky.missing)})
		modal_body.add_child(PopupView.card(self,"ur_ic_weather",text,[[Loc.t("ui.chronicle.complete_btn"),_claim_chronicle.bind("weather"),sky.missing.is_empty(),"ur_stamp_done"]],str(int(sky.seen))))
	var kin = pages.get("kinship",{})
	if int(kin.get("claimed_day",0))>0: modal_body.add_child(PopupView.badge(self,"ur_ic_person",Loc.t("ui.chronicle.kinship_done", {"date": _date_text(int(kin.claimed_day))}),PopupView.date_code(int(kin.claimed_day))))
	elif not kin.is_empty():
		var names = []
		for id in kin.missing: names.append(str(_character(str(id)).get("name",id)))
		var text = Loc.t("ui.chronicle.kinship_prog", {"stars": int(kin.stars)})
		if not names.is_empty(): text += Loc.t("ui.chronicle.missing_people", {"list": "、".join(names)})
		modal_body.add_child(PopupView.card(self,"ur_ic_person",text,[[Loc.t("ui.chronicle.complete_btn"),_claim_chronicle.bind("kinship"),names.is_empty(),"ur_stamp_done"]],str(int(kin.stars))))
	# 节令篇、地下篇（2026-11-07 主线补上）。
	var fest = pages.get("festivals",{})
	if int(fest.get("claimed_day",0))>0: modal_body.add_child(PopupView.badge(self,"icon_calendar",Loc.t("ui.chronicle.festivals_done", {"date": _date_text(int(fest.claimed_day)), "money": int(fest.money)}),PopupView.date_code(int(fest.claimed_day))))
	elif not fest.is_empty(): modal_body.add_child(PopupView.card(self,"icon_calendar",Loc.t("ui.chronicle.festivals_prog", {"need": int(fest.need), "attended": int(fest.attended)}),[[Loc.t("ui.chronicle.claim_money", {"money": int(fest.money)}),_claim_chronicle.bind("festivals"),fest.missing.is_empty(),"icon_coin",str(int(fest.money))]],"%d/%d" % [int(fest.attended),int(fest.need)]))
	var deep = pages.get("underground",{})
	if int(deep.get("claimed_day",0))>0: modal_body.add_child(PopupView.badge(self,_item_icon("pickaxe"),Loc.t("ui.chronicle.underground_done", {"date": _date_text(int(deep.claimed_day))}),PopupView.date_code(int(deep.claimed_day))))
	elif not deep.is_empty(): modal_body.add_child(PopupView.card(self,_item_icon("pickaxe"),Loc.t("ui.chronicle.underground_prog", {"depth": int(deep.depth)})+("" if deep.missing.is_empty() else " · " + "、".join(deep.missing)),[[Loc.t("ui.chronicle.claim_money", {"money": int(deep.money)}),_claim_chronicle.bind("underground"),deep.missing.is_empty(),"icon_coin",str(int(deep.money))]],str(int(deep.depth))))

func _claim_chronicle(chapter: String) -> void:
	_close_modal()
	var result = _command("chronicle_claim",{"chapter":chapter})
	if not result.get("ok",false): return
	var page = result.result.chronicle
	if chapter=="footprints": tell(Loc.t("ui.chronicle.claim_footprints", {"money": int(page.money)}))
	elif chapter=="kinship": tell(Loc.t("ui.chronicle.claim_kinship"))
	elif chapter=="festivals": tell(Loc.t("ui.chronicle.claim_festivals", {"money": int(page.money)}))
	elif chapter=="underground": tell(Loc.t("ui.chronicle.claim_underground", {"money": int(page.money)}))
	else: tell(Loc.t("ui.chronicle.claim_weather"))

## 换图、进屋、早上醒来后问一次有没有该演的好感剧情（runtime/heart_events.gd）；婚礼当天先演婚礼。
func _check_story() -> void:
	if not fishing_id.is_empty() or not battle_id.is_empty() or is_instance_valid(investigate_view): return
	if wedding_pending!="":
		var spouse = wedding_pending
		wedding_pending = ""
		play_story("wedding",session.HeartEvents.wedding(spouse,session.Village.name_of(spouse)))
		return
	# 主线过场（2026-11-07）：三年评价、联合祭典、《风物志的最后一页》先于好感剧情。
	var main = session.main_due()
	if not main.is_empty():
		play_story("main."+str(main.scene_id),session.main_scene(str(main.scene_id)))
		return
	var due = session.story_due()
	if not due.is_empty(): play_story(str(due.event_id))

## 演一段剧情：玩家站到剧情地点，出场的人站到身边，时间停住；data 不给就按编号读剧情数据。
func play_story(id: String, data: Dictionary = {}) -> void:
	_close_modal()
	# 剧情开演先收起小提示（2026-11-11：演剧情时游戏暂停，提示的计时也停，原来会一直压在对白和立绘上直到演完）。
	_hide_tip()
	if data.is_empty(): data = session.HeartEvents.event(id)
	if data.is_empty(): return
	_clear_chat_gestures()
	story_actors = {}
	var at = player.position
	var trigger: Dictionary = data.get("trigger",{})
	if str(trigger.get("area",""))==area and trigger.get("at") is Array:
		session.set_player_position(Vector2(float(trigger.at[0]),float(trigger.at[1])))
		player.position = session.player_position
		at = player.position
	if str(trigger.get("area",""))==area:
		var offsets = [Vector2(24,-4),Vector2(-24,-4),Vector2(0,-26),Vector2(26,-26),Vector2(-26,-26),Vector2(48,-4),Vector2(-48,-4),Vector2(0,24)]
		var cast: Array = data.get("cast",[])
		# 站位落在墙里、水里就往后挑下一个能站的位置（2026-11-09；370 段里有 43 个站位原来落在走不了的格子上）。
		var taken = []
		var next = 0
		for i in cast.size():
			var spot = (at+offsets[i%offsets.size()]).round()
			for k in offsets.size():
				var cand = (at+offsets[(next+k)%offsets.size()]).round()
				if cand in taken or not _walkable(cand): continue
				spot = cand
				next += k+1
				break
			taken.append(spot)
			story_actors[str(cast[i])] = spot
		# 出场的人从外面走过来（2026-11-08）：先站在目标位置往外 40 像素，过一会儿再挪到目标位置，
		# 村民精灵一次挪 48 像素以内会自己走过去（npc_sprite.gd）。自动测试里直接到位。
		if DisplayServer.get_name()!="headless" and not story_actors.is_empty():
			var spots = story_actors.duplicate()
			for who in story_actors:
				var away: Vector2 = story_actors[who]-at
				story_actors[who] = (story_actors[who]+(away.normalized() if away.length()>0.5 else Vector2.RIGHT)*40.0).round()
			get_tree().create_timer(0.15).timeout.connect(_story_walk_in.bind(spots))
	# 剧情就在眼前这张图上（2026-11-09）：不压暗背景，看得见人走过来、镜头推近；演的时候收起游戏界面，演完放回来。
	if str(trigger.get("area",""))==area and data.get("backdrop",false):
		data = data.duplicate()
		data["backdrop"] = false
	_update_npcs(); _update_camera()
	story_view = StoryView.new()
	story_view.setup(self,id,data)
	var story_layer = CanvasLayer.new()
	story_layer.layer = 50
	add_child(story_layer)
	story_layer.add_child(story_view)
	story_view.tree_exited.connect(story_layer.queue_free)
	story_view.tree_exited.connect(_story_closed)
	if hud != null: hud.visible = false
	_redraw_marks()
	_story_camera(true)

func _story_closed() -> void:
	if is_instance_valid(hud): hud.visible = started
	_redraw_marks.call_deferred()

## 地图上带“按 E”提示字的标记重画一遍（剧情开演、演完时字要藏起、放回）。
func _redraw_marks() -> void:
	for m in main_marks + gate_marks.values():
		if is_instance_valid(m): m.queue_redraw()

## 剧情镜头（2026-11-08）：开演时镜头慢慢推近到玩家和出场的人中间，演完慢慢拉回；推拉时每帧的镜头跟随先停一下。
var story_cam_tween: Tween
func _story_camera(on: bool) -> void:
	if camera==null or overview or DisplayServer.get_name()=="headless": return
	var zoom = view_zoom
	var center = player.position-Vector2(0,35)
	if on and not story_actors.is_empty():
		var sum = player.position
		for p in story_actors.values(): sum += p
		center = sum/float(story_actors.size()+1)-Vector2(0,30)
		zoom = minf(view_zoom*1.25,_max_zoom())
	var half_view = (get_viewport_rect().size/(2.0*zoom)).ceil()
	var world = _world_size()
	center.x = world.x/2.0 if half_view.x>=world.x/2.0 else clampf(center.x,half_view.x,world.x-half_view.x)
	center.y = world.y/2.0 if half_view.y>=world.y/2.0 else clampf(center.y,half_view.y,world.y-half_view.y)
	if story_cam_tween!=null and story_cam_tween.is_valid(): story_cam_tween.kill()
	story_cam_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	story_cam_tween.tween_property(camera,"position",center.round(),0.9)
	story_cam_tween.tween_property(camera,"zoom",Vector2.ONE*zoom,0.9)

func _story_walk_in(spots: Dictionary) -> void:
	if not is_instance_valid(story_view): return
	story_actors = spots
	_update_npcs()

## 过场里让出场的人摆剧情动作（story_view.gd 按旁白标的动作调；npc_sprite.gd 的 pose、prop，都为 -1 收回站姿）。
## 朝右画的几格（伸手、击掌、前倾）在主角站在左边时翻过来朝着主角。
func story_pose(who: String, pose_index: int, prop_index: int) -> void:
	var node = npc_nodes.get(who)
	if node == null: return
	node.pose = pose_index
	node.prop = prop_index
	node.flip = pose_index in [13,14,15] and player != null and player.position.x < node.position.x

## 演完：好感剧情交给会话记下（看完才记）；婚礼只是过场。成功返回 true。
func finish_story(id: String, choices: Array) -> bool:
	story_actors = {}
	_story_camera(false)
	if id.begins_with("main."): _finish_main(id.trim_prefix("main."))
	elif id.begins_with("opening."): pass  # 开场在游戏里演的几段对白（opening_village.gd），演完由它接着往下
	elif id!="wedding":
		var result = _command("story_finish",{"event_id":id,"choices":choices})
		if result.get("ok",false):
			var story = result.get("result",{}).get("story",{})
			tell(Loc.t("ui.story.heart_done", {"name": str(story.get("name","")), "heart": int(story.get("heart",0)), "title": str(story.get("title",""))}))
	_update_npcs()
	return true

## 村民提示台词（村民会话 runtime/villager_hints.gd，2026-11-13 教程与引导）：功能就绪了，相关的村民见面第一句顺口提；
## 说了就记进手记“想做的事”。那个文件还没合进来时照常聊天。
const VILLAGER_HINTS := "res://runtime/villager_hints.gd"
func _villager_hints():
	return load(VILLAGER_HINTS) if ResourceLoader.exists(VILLAGER_HINTS) else null

## 会话已经自己判断（村民会话 116dfd21e：talk 结果的 text 换成那句、带 hint 编号、存档记说过）时只读 result.hint；
## 会话还没有这一段时界面自己挑（同一句台词）。
func _talk(id: String, note: String = "") -> void:
	_close_modal()
	var hints = _villager_hints()
	var session_hints = session.has_method("_villager_tip")
	var hint = hints.pick(id,notes_book.ready_ids(self),notes_book.todo) if hints!=null and not session_hints else ""
	_records_hold = true  # 这次聊天翻出的旧记等对话关了再弹（原来同一帧就把对话顶掉，这句话等于没看到）
	var result = _command("talk",{"npc_id":id})
	_records_hold = false
	if result.get("ok",false):
		if session_hints: hint = str(result.result.get("hint",""))
		elif hint!="" and hints.line(hint)!="": result.result["text"] = hints.line(hint)
		if hint!="": _notes_write(notes_book.hear(self,hint))
		_show_dialogue(id,result.result,true)
		if note!="" and is_instance_valid(modal_body):
			var line = _label(note,10)
			line.name = "talk_note"
			modal_body.add_child(line)
			modal_body.move_child(line,0)

## 进铁匠铺、杂货店时店主当面提一句（旧矿、施肥，不走聊天）。
func _shop_hint_tick() -> void:
	if not started or is_paused() or is_instance_valid(modal): return
	var hint = notes_book.shop_hint(self)
	if hint=="": return
	var hints = _villager_hints()
	if hints==null or hints.line(hint)=="": return
	var who = str(hints.SPEAKERS.get(hint,""))
	_notes_write(notes_book.hear(self,hint))
	_new_modal(str(_character(who).get("name","")),hints.line(hint),"dialogue",_close_modal,portrait(who,"normal"))
	_type_page()

func _trade_insect(npc: String, uid: String) -> void:
	var done = _command("insect_trade",{"npc_id":npc,"insect_id":uid})
	_close_modal()
	if done.get("ok",false): tell(Loc.t("ui.npc.traded_bug", {"bug": Loc.insect(str(done.result.get("traded",{}).get("name",Loc.t("ui.insect.generic"))))}))

## extras：这是一次聊天（不是送礼的回应）——对话框右上角出斗虫图标和心愿标记，话说完以后出这位村民此刻有的事（心愿、修船、复评……）。
func _show_dialogue(id: String, result: Dictionary, extras: bool = false) -> void:
	var gain = int(result.get("gain",0))
	# 立绘表情按这次好感变化挑：很喜欢的礼物高兴、涨了好感微笑、讨厌的礼物生气。
	var face = "happy" if gain>=80 else ("smile" if gain>0 else ("angry" if gain<0 else "normal"))
	_new_modal(Loc.content(str(result.get("name",_character(id).get("name","")))),Loc.content("%s" % result.get("text","")),"dialogue",_close_modal,portrait(id,face))
	if gain!=0: modal_body.add_child(_label(Loc.t("ui.npc.affection_gain", {"gain": "%+d" % gain}),9))  # 掉了也写（2026-11-16 走查：送了不合意的东西什么都不写）
	var pick = _dialogue_extra_pick(id,result) if extras else "any"  # 聊天时附加提示只挂一条；送礼的回应照旧
	if result.has("insect_hint") and pick in ["any","hint"]: modal_body.add_child(_label(str(result.insect_hint),9))
	# 和村民换虫（用户 2026-11-09）：他想要的那种，列出能交出的几只。
	var offer: Dictionary = result.get("trade_offer",{}) if pick in ["any","trade"] else {}
	if not offer.is_empty():
		var trade_text := Loc.t("ui.npc.trade_offer", {"want": Loc.content(str(offer.want_name)), "give": Loc.content(str(offer.give_name))})
		modal_body.add_child(_label(trade_text+("" if not state.get("insects",[]).filter(func(b): return str(b.species)==str(offer.want) and not b.has("parts")).is_empty() else Loc.t("ui.npc.trade_missing_bug", {"bug": Loc.content(str(offer.want_name))})),9))
		var mine = state.get("insects",[]).filter(func(b): return str(b.species)==str(offer.want) and not b.has("parts"))
		for bug in mine.slice(0,3):
			_dialogue_choice(_button(Loc.t("ui.npc.trade_give_btn", {"bug": _bug_shown(bug), "level": int(bug.level)}),_trade_insect.bind(id,str(bug.id))))
	if extras: _dialogue_extras(id,null,pick)
	_type_page()
	# 关掉窗口后村民头上冒 3 秒泡泡（窗口开着时泡泡的时钟停着）。
	if gain!=0: emotes.trigger(id,"heart" if gain>=80 else ("happy" if gain>0 else "angry"),1)

## 对话框上原来村民面板的东西（2026-11-16 用户定，照星露谷去掉面板）：
## - 右上角斗虫图标（能斗才亮；没解锁、这周斗过是灰的，点了或悬停说原因）；键盘按虫箱键、手柄按背包键，也能用方向键挪到图标上按确认；
## - 有进行中的心愿时图标旁边一枚小标记（悬停看内容和谢礼），内容和谢礼也写在话下面；
## - 话说完以后（逐字出完）才出现的选项：心愿、请浦田修船、村长复评和领纪念品、惊蛰宫的任务、流萤风物志。
func _dialogue_extras(id: String, typing, pick: String = "all") -> void:
	var late := []
	for row in _npc_options(id,pick):
		var node: Control
		if str(row[0])=="label":
			node = _label(str(row[1]),9)
			modal_body.add_child(node)
		else:
			node = _button(str(row[1]),_npc_pick.bind(row[2]))
			node.disabled = not bool(row[3])
			_dialogue_choice(node)
		late.append(node)
	var duel = _duel_state(id)
	if not duel.is_empty() and duel.can:
		var hint = _label(_duel_key_hint(),9)
		hint.name = "duel_hint"
		hint.modulate = Color(1,1,1,0.7)
		modal_body.add_child(hint)
		late.append(hint)
	_dialogue_icons(id,duel)
	_dialogue_late = late
	for n in late: n.visible = false  # 最后一页逐字出完才亮（_type_page）

## 话还在逐字出、后面还有选项没亮出来时，按“继续”（互动键、回车、点按钮、手柄确认、取消键）这一下先把话出完、选项亮出来，
## 不直接关——不然一按就关，修船、复评这些选项看不到。返回 true 表示这一下用掉了。
var _dialogue_typing: Tween = null
var _dialogue_late := []
func _dialogue_finish_typing() -> bool:
	var typing = _dialogue_typing
	_dialogue_typing = null
	if typing==null or not typing.is_valid() or not typing.is_running(): return false
	if not is_instance_valid(modal): return false
	typing.kill()
	if is_instance_valid(modal_text): modal_text.visible_characters = -1
	if _dialogue_page>=_dialogue_pages.size()-1: _reveal(_dialogue_late)
	return true

## 对话框里邀请斗虫按哪个键：键盘是虫箱键，手柄是背包键（_dialogue_key）；手柄没绑背包键就挪到图标上按确认。
func _duel_key_hint() -> String:
	if binds.last_device!="pad": return Loc.t("ui.duel.hint_key", {"key": binds.key_only("insects")})
	if binds.pad.get("inventory",[]).is_empty(): return Loc.t("ui.duel.hint_pad_icon", {"key": binds.pad_label("interact")})
	return Loc.t("ui.duel.hint_key", {"key": binds.pad_label("inventory")})

func _reveal(nodes: Array) -> void:
	for n in nodes:
		if is_instance_valid(n): n.visible = true

## 对话后的选项：先关对话框再做那件事（各自会开自己的窗口或在提示栏说结果）。
func _npc_pick(what: Callable) -> void:
	_close_modal()
	what.call()

## 这位村民现在能不能斗虫：空表示不出图标；can 为假时图标是灰的，tip 是悬停和点下去说的原因。
func _duel_state(id: String) -> Dictionary:
	return _duel_state_of(session.duel_status(id),session.unlock_status().get("village_duels",{}),str(_character(id).get("name","")))

## st 是会话的 duel_status（空表示这人不斗虫），unlock 是 unlock_status().village_duels。
func _duel_state_of(st: Dictionary, unlock: Dictionary, who: String) -> Dictionary:
	if st.is_empty(): return {}
	if not unlock.get("open",true): return {"can":false,"tip":Loc.t("ui.duel.locked", {"need": str(unlock.get("need",Loc.t("ui.temple.short_name")))})}
	if st.get("done",false): return {"can":false,"tip":Loc.t("ui.duel.done_this_week", {"name": who})}
	return {"can":true,"tip":Loc.t("ui.duel.invite_pad" if binds.last_device=="pad" else "ui.duel.invite_key", {"name": who, "key": binds.key_only("insects")})}

func _dialogue_icons(id: String, duel: Dictionary) -> void:
	if not is_instance_valid(modal) or not is_instance_valid(modal_panel): return
	var off = Vector2(24.0-DIALOGUE_BOX.size.x,4.0)  # 相对对话框右上角算：在左上角压着框的上沿（木牌和头像都在右边，不重叠）
	if not duel.is_empty():
		var b = _round_icon("duel_invite",BattleIcons.texture("btn_fight"),str(duel.tip),28.0)
		if not duel.can: b.modulate = Color(0.6,0.6,0.6,0.8)
		b.pressed.connect(_duel_pressed.bind(id))
		modal.add_child(b)
		_dialogue_pins.append([b,off,b.modulate.a])
		off += Vector2(30.0,3.0)
	var wish = _open_wish(id)
	if not wish.is_empty():
		var thanks = _wish_reward_text(id,int(wish.star))
		var mark = _round_icon("wish_mark",UiSkin.tex("emotes_idea"),Loc.t("ui.npc.wish_tip_thanks" if thanks!="" else "ui.npc.wish_tip", {"star": int(wish.star), "text": str(wish.text), "thanks": thanks}))
		mark.disabled = true  # 只是看的（悬停有提示），手柄焦点不落上去
		modal.add_child(mark)
		_dialogue_pins.append([mark,off,mark.modulate.a])
	_place_dialogue_pins()

## 对话框角上的图标挂在遮罩层上、不在面板容器里，每帧（_fit_modal_panel）跟着面板走：开窗时面板从下面滑上来、略放大、淡入，
## 图标跟着面板右上角挪、一起淡入；收回面板时也不脱开。每项 [图标, 相对面板右上角的偏移, 图标自己的透明度]。
var _dialogue_pins := []
func _place_dialogue_pins() -> void:
	if not is_instance_valid(modal_panel): return
	var p = modal_panel
	var corner = p.position+p.pivot_offset+(Vector2(p.size.x,0.0)-p.pivot_offset)*p.scale
	for pin in _dialogue_pins:
		if not is_instance_valid(pin[0]): continue
		pin[0].position = corner+pin[1]
		pin[0].modulate.a = float(pin[2])*p.modulate.a
	# 话后的选项：框上方靠右竖排一小列
	if is_instance_valid(dialogue_choices) and modal!=null and modal.is_ancestor_of(dialogue_choices):
		var want = dialogue_choices.get_combined_minimum_size()
		dialogue_choices.size = want
		dialogue_choices.position = Vector2(p.position.x+p.size.x-want.x-14.0,p.position.y-want.y-4.0)
		dialogue_choices.modulate.a = p.modulate.a

## 小圆木纽扣图标按钮（不写字，悬停有提示）；写法同 game_frame.gd 的角上按钮。
func _round_icon(node_name: String, picture: Texture2D, tip: String, size: float = 22.0) -> TextureButton:
	var b = TextureButton.new()
	b.name = node_name
	b.focus_mode = Control.FOCUS_NONE
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.texture_normal = UiSkin.tex("ur_round")
	b.texture_hover = UiSkin.tex("ur_round_hover")
	b.texture_pressed = UiSkin.tex("ur_round_pressed")
	b.custom_minimum_size = Vector2(size,size)
	b.size = Vector2(size,size)
	b.tooltip_text = tip
	b.focus_entered.connect(func(): b.texture_normal = UiSkin.tex("ur_round_hover"))
	b.focus_exited.connect(func(): b.texture_normal = UiSkin.tex("ur_round"))
	var icon = TextureRect.new()
	icon.texture = picture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(size,size)*0.16
	icon.size = Vector2(size,size)*0.68
	b.add_child(icon)
	UiMotion.lively(b,false)
	return b

## 点了斗虫图标（或按了虫箱键）：能斗就进切磋面板；不能就把原因写在话下面（提示栏被对话框挡着）。
func _duel_pressed(id: String) -> void:
	var duel = _duel_state(id)
	if duel.is_empty(): return
	if duel.can:
		show_duel(id)
		return
	if not is_instance_valid(modal_body): return
	var note = modal_body.get_node_or_null("duel_note")
	if note==null:
		note = _label("",10)
		note.name = "duel_note"
		modal_body.add_child(note)
		modal_body.move_child(note,0)  # 放最前面：下面有心愿选项时加在最后看不到
	if is_instance_valid(modal_scroll): modal_scroll.scroll_vertical = 0
	note.text = str(duel.tip)
	note.visible = true

## 对话框开着时键盘的键：虫箱键（手柄是背包键）邀请斗虫；方向键在选项、图标之间挪；互动键、回车、空格按下选中的那一项，没选就是“继续”。
## 返回 true 表示这一下用掉了。
func _dialogue_key(action: String, key: int, from_pad: bool) -> bool:
	var duel = modal.find_child("duel_invite",true,false)
	if duel!=null and (action=="insects" or (from_pad and action=="inventory")):
		duel.pressed.emit()
		return true
	if from_pad: return false
	var side = -1
	if key==KEY_UP or binds.has_key("move_up",key): side = SIDE_TOP
	elif key==KEY_DOWN or binds.has_key("move_down",key): side = SIDE_BOTTOM
	elif key==KEY_LEFT or binds.has_key("move_left",key): side = SIDE_LEFT
	elif key==KEY_RIGHT or binds.has_key("move_right",key): side = SIDE_RIGHT
	if side>=0:
		kb_nav = true
		FocusNav.move(modal,side)
		return true
	if action=="interact" or key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		if Time.get_ticks_msec()-_modal_opened_ms<300: return true  # 开对话那一下的连按不算
		if FocusNav.current(modal)!=null: FocusNav.activate(modal)
		else: _cancel_modal()
		return true
	return false

## 屏幕下方的对话框（2026-11-16 用户：原来的窗口太大、快占满屏幕）：宽约屏幕八成、居中、高三分之一；
## 用我们自己的对白框素材，左右翻过来用（2026-11-16 用户：头像大多脸朝左画，放左边像背对着正文）：右上角木牌写名字、
## 左上叶子、右下青海波；框里右边头像（按表情换，朝右画的也不镜像），左边正文三行一页，
## 下面一行小字是附加提示（好感、今天送过礼、心愿、听说哪有虫……），右下角闪动的小箭头是“继续”；话后的选项在框上方竖排一小列。
## 节点名照旧：modal_panel 是框，modal_text 是正文，modal_body 是小字那一行，ModalLeave 是“继续”。
const DIALOGUE_BOX := Rect2(64,236,512,120)
const DIALOGUE_LINES := 3
var _dialogue_pages: Array = []
var _dialogue_page := 0
var dialogue_choices: VBoxContainer = null

func _dialogue_box(title: String, description: String, face: Texture2D) -> void:
	_dialogue_typing = null
	_dialogue_late = []
	_dialogue_page = 0
	var panel = PanelContainer.new()
	panel.name = "DialogueBox"
	panel.position = DIALOGUE_BOX.position
	panel.size = DIALOGUE_BOX.size
	var style = UiSkin.hi_flipped("ur_dialogue_narration" if title=="" else "ur_dialogue")
	if style==null: style = UiSkin.hi_flipped("ur_dialogue")
	if style==null:
		style = StyleBoxFlat.new()
		style.bg_color = Color("f4ecd1")
		style.border_color = Color("34585a")
		style.set_border_width_all(2)
		style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel",style)
	panel.set_meta("design_size",panel.size)
	panel.gui_input.connect(_dialogue_click)
	modal.add_child(panel)
	modal_panel = panel
	var box = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_theme_constant_override("separation",0)
	panel.add_child(box)
	var name_label = _label(title,13)
	name_label.name = "DialogueName"
	name_label.visible = title!=""
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.add_theme_font_override("font",Notebook.title_font())
	name_label.add_theme_color_override("font_color",Color("3b2a1a"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT  # 写在右上角的木牌上
	box.add_child(name_label)
	var row = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation",10)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(row)
	var text_width = DIALOGUE_BOX.size.x-46.0-30.0  # 框的左右内边距 16+30，左边再让开框里的叶子装饰
	var leaf_gap = Control.new()  # 左上角的叶子画在框里，正文让开它
	leaf_gap.custom_minimum_size = Vector2(20,0)
	leaf_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(leaf_gap)
	var pic: TextureRect = null
	if face!=null:
		pic = TextureRect.new()
		pic.name = "DialoguePortrait"
		pic.texture = face
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(64,64)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_width -= 74.0
	var col = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",1)
	row.add_child(col)
	if pic!=null: row.add_child(pic)  # 头像在右边，脸朝着正文
	var size = settings.dialog_size(11)
	var text = _label("",11)
	text.name = "DialogueText"
	text.add_theme_font_size_override("font_size",size)
	text.autowrap_mode = TextServer.AUTOWRAP_OFF  # 折行由 _dialogue_split 按宽度切好（一页三行）
	col.add_child(text)
	modal_text = text
	_dialogue_pages = _dialogue_split(binds.fill(description),text_width-4.0,size)
	text.text = str(_dialogue_pages[0])
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0,14)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(scroll)
	modal_scroll = scroll
	modal_body = VBoxContainer.new()
	modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_body.add_theme_constant_override("separation",0)
	modal_body.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(modal_body)
	# 右下角闪动的“继续”小箭头（点它、点框、按互动键、手柄确认都是继续）
	var leave = Button.new()
	leave.name = "ModalLeave"
	leave.text = "▼"
	leave.flat = true
	leave.focus_mode = Control.FOCUS_NONE
	leave.tooltip_text = "%s（%s）" % [Loc.t("ui.modal.continue"),binds.key_only("interact")]
	leave.add_theme_font_override("font",font)
	leave.add_theme_font_size_override("font_size",10)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: leave.add_theme_color_override(key,Color("8a5a2b"))
	leave.size = Vector2(20,18)
	leave.pressed.connect(_cancel_modal)
	modal.add_child(leave)
	_dialogue_pins.append([leave,Vector2(-36.0-(74.0 if face!=null else 0.0),DIALOGUE_BOX.size.y-30.0),1.0])  # 正文右下角、头像左边
	if not UiMotion.reduced:
		var blink = leave.create_tween().set_loops()
		blink.tween_property(leave,"self_modulate:a",0.35,0.5)
		blink.tween_property(leave,"self_modulate:a",1.0,0.5)
	dialogue_choices = VBoxContainer.new()
	dialogue_choices.name = "DialogueChoices"
	dialogue_choices.add_theme_constant_override("separation",3)
	dialogue_choices.mouse_filter = Control.MOUSE_FILTER_PASS
	modal.add_child(dialogue_choices)
	_place_dialogue_pins()

## 话后的一个选项按钮：放进框上方那一列。
func _dialogue_choice(node: Control) -> void:
	if is_instance_valid(dialogue_choices) and modal!=null and modal.is_ancestor_of(dialogue_choices):
		if node is Button: node.add_theme_font_size_override("font_size",settings.ui_size(10))
		dialogue_choices.add_child(node)
	else: modal_body.add_child(node)

## 对话里的按钮（框上方那一列和小字那一行里的），测试和工具找按钮用。
func dialogue_buttons() -> Array:
	var out := []
	for root in [dialogue_choices,modal_body]:
		if is_instance_valid(root): out.append_array(root.find_children("*","Button",true,false))
	return out

## 按宽度把正文切成行、三行一页（中文按字切；句读不放行首）。原文里的换行照旧。
func _dialogue_split(text: String, width: float, size: int) -> Array:
	var rows := []
	for para in text.split("\n"):
		var line := ""
		for ch in para:
			if line!="" and font.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width:
				if ch in "，。、；：！？）」』”’…,.!?;:)" and line.length()>1:
					rows.append(line.substr(0,line.length()-1))
					line = line.right(1)+ch
				else:
					rows.append(line)
					line = ch
			else: line += ch
		rows.append(line)
	var pages := []
	for i in range(0,rows.size(),DIALOGUE_LINES): pages.append("\n".join(rows.slice(i,i+DIALOGUE_LINES)))
	return pages if not pages.is_empty() else [""]

## 逐字出当前这一页；最后一页出完把话后的选项、提示亮出来。
func _type_page() -> void:
	if not is_instance_valid(modal_text) or _dialogue_pages.is_empty(): return
	_dialogue_page = clampi(_dialogue_page,0,_dialogue_pages.size()-1)
	modal_text.text = str(_dialogue_pages[_dialogue_page])
	var tw = _type_out(modal_text)
	_dialogue_typing = tw
	if _dialogue_page>=_dialogue_pages.size()-1:
		if tw==null: _reveal(_dialogue_late)
		else: tw.tween_callback(_reveal.bind(_dialogue_late))

## 翻到下一页（有的话）；返回 true 表示翻了。
func _dialogue_next_page() -> bool:
	if _dialogue_page>=_dialogue_pages.size()-1: return false
	_dialogue_page += 1
	var audio = _audio()
	if audio != null: audio.ui("dialog_next")
	_type_page()
	return true

## 鼠标点对话框（不是点在按钮上）：等于“继续”。
func _dialogue_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_cancel_modal()

## 聊天逐字出字（2026-11-08，和剧情一样一秒约 32 个字，边出边响）。自动测试里整句直接出。
func _type_out(label: Label) -> Tween:
	if label==null or DisplayServer.get_name()=="headless" or text_speed<=0.0 or UiMotion.reduced: return null  # 减少动态效果：整句直接出
	var total = label.get_total_character_count()
	if total<=0: return null
	label.visible_characters = 0
	var tween = create_tween()
	tween.tween_method(_type_step.bind(label),0,total,total/text_speed)
	return tween

func _type_step(shown, label: Label) -> void:
	if not is_instance_valid(label): return
	var n = int(shown)
	if n>label.visible_characters and n%3==0:
		var audio = _audio()
		if audio != null: audio.ui("dialog_blip")
	label.visible_characters = -1 if n>=label.get_total_character_count() else n

## 村民立绘（assets/characters/<编号>/portrait_<表情>.png，表情 normal/smile/happy/angry/shy/surprised）；没有就返回 null。
## 2026-11-09 起按今天穿的版本取 portrait_<版本>_<表情>.png（季节、节日），没有就退回季节版、春装（character_art.gd）。
func portrait(id: String, face: String = "normal") -> Texture2D:
	var path = CharacterArt.pick_portrait("res://assets/characters/%s/" % id.trim_prefix("npc."),_art_outfit(),_art_season(),face,ResourceLoader.exists)
	return load(path) if path!="" else null

## 今天村民穿哪一版（季节常服或节日装，character_art.gd 的 version()）；同一分钟内只算一次，不每帧查节日。
var _outfit_cache_key := ""
var _outfit_cache := "spring"
func _art_outfit() -> String:
	var key = "%s:%s:%s" % [state.get("day",0),state.get("minute",0),_art_season()]
	if key!=_outfit_cache_key:
		_outfit_cache_key = key
		_outfit_cache = CharacterArt.version(_art_season(),session.festival_status() if session!=null else {},int(state.get("minute",600)))
	return _outfit_cache

## 送礼（2026-11-16 起没有送礼列表了：把东西拿在手上对着村民互动就是送，见 show_npc）。
func _gift(id: String, item: String, quality: int) -> void:
	_close_modal()
	_records_hold = true
	var result = _command("gift",{"npc_id":id,"item_id":item,"quality":quality})
	_records_hold = false
	if result.get("ok",false): _show_dialogue(id,result.result)

func _nearby_site() -> String:
	for id in Map.SITES:
		if Map.SITES[id].area==area and player.position.distance_to(_site_position(id))<=float(Map.SITES[id].reach):
			if id=="boat_trader" and not _boat_trader_docked(): continue
			return id
	return ""

## 右上角那排按钮（缩放、网格、选种、菜单）平时收起（2026-11-12 主管定，界面重设计第九节第 2 条）：鼠标移到右上角
## （状态卡和按钮那一块）就展开，移开 0.6 秒后收起；点状态卡右下角的小齿轮钉住，再点放开。快捷键照旧。
## 鼠标事件在 _input 里先看（比按钮收到点击早），所以直接点到按钮的位置也点得中。
## 非 16:9 窗口（2026-11-22）：界面按 640×360 排，右上这组（状态卡、工具按钮）右移 _hud_dx 贴右边，快捷栏这组左右居中、贴底，
## 右下的体力条贴右下角；视口变了 _layout_hud() 重算。16:9 时偏移都是 0，和原来一样。
var _hud_dx := 0.0
var _hud_dy := 0.0
var hud_right: Control
func _tools_zone() -> Rect2: return Rect2(430+_hud_dx,4,206,142)
func _layout_hud() -> void:
	var view := get_viewport_rect().size
	var dx := maxf(0.0,view.x-640.0)
	var dy := maxf(0.0,view.y-360.0)
	if dx==_hud_dx and dy==_hud_dy: return
	_hud_dx = dx
	_hud_dy = dy
	if hud_right!=null: hud_right.position = Vector2(dx,0)
	if is_instance_valid(message_box): message_box.position.y = 224.0+dy  # 左下的提示条贴着快捷栏
	if hud_values!=null: hud_values.queue_redraw()
var hud_tools: Array = []
var tools_pinned := false
var tools_toggle: TextureButton
var _tools_hover_until := -1.0
func _tools_mouse(pos: Vector2) -> void:
	if not _tools_zone().has_point(pos): return
	_tools_hover_until = elapsed+0.6
	_show_tools(true)

func _tools_shown() -> bool:
	return tools_pinned or elapsed<_tools_hover_until

## 收起不是藏起来（藏起来的横排不排版，按钮全挤在一处，直接点按钮位置会点错），只是变透明；按钮照样接鼠标——
## 真鼠标点之前总会先移过去，一移进右上角按钮就显出来了（点在哪个控件上是在 _input 之前就定的，临时改接不接鼠标来不及）。
var _tools_on = null
func _show_tools(on: bool) -> void:
	if _tools_on==on: return
	_tools_on = on
	for node in hud_tools:
		if not is_instance_valid(node): continue
		if UiMotion.reduced or not node.is_inside_tree(): node.modulate.a = 1.0 if on else 0.0
		else: node.create_tween().tween_property(node,"modulate:a",1.0 if on else 0.0,0.12)

func _button(label: String, callback: Callable, width: float = 0) -> Button:
	var button = Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(width,25)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font",font)
	button.add_theme_font_size_override("font_size",settings.ui_size(11))
	for key in ["normal","hover","pressed","disabled"]:
		# 2026-11-11 界面重设计：新手账按钮（高清九宫格，四种状态各一张图）；没有新图退回旧图。
		var style = UiSkin.hi({"hover":"ur_button_hover","pressed":"ur_button_pressed","disabled":"ur_button_disabled"}.get(key,"ur_button"))
		if style != null:
			button.add_theme_stylebox_override(key,style)
			button.add_theme_color_override("font_color" if key=="normal" else "font_"+key+"_color",Color("7d735f") if key=="disabled" else Color("3b3326"))
			continue
		style = UiSkin.box({"hover": "ui_button_hover", "pressed": "ui_button_pressed"}.get(key, "ui_button"), 7, Color(1,1,1,0.55) if key=="disabled" else Color.WHITE)
		if style != null:
			# 样式是 UiSkin 缓存、所有按钮共用的：每设一次边距都会通知已用它的全部按钮重算，按钮一多（新物品表商店、装饰品上百行）
			# 开一次商店要几十秒（2026-11-09 卡顿修复），所以只在第一次（边距还不是 2）时设。
			if style.content_margin_top != 2: style.content_margin_top = 2
			if style.content_margin_bottom != 2: style.content_margin_bottom = 2
		else:
			style = StyleBoxFlat.new()
			style.bg_color = Color("f4ecd1") if key=="normal" else Color("dbe8c8") if key=="hover" else Color("98b8a4")
			style.border_color = Color("34585a")
			style.set_border_width_all(1)
			style.content_margin_left = 7
			style.content_margin_right = 7
		button.add_theme_stylebox_override(key,style)
		button.add_theme_color_override("font_color" if key=="normal" else "font_"+key+"_color",Color("294d52"))
	button.pressed.connect(callback)
	UiMotion.lively(button)  # 悬停放大加扫光、按下回弹（设置“减少动态效果”可关）
	return button

func _build_controls() -> void:
	hud_right = Control.new()
	hud_right.name = "HudRight"
	hud_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_right.size = Vector2(640,360)
	hud.add_child(hud_right)
	var zoom = HBoxContainer.new()
	zoom.position = Vector2(508,88)
	zoom.add_theme_constant_override("separation",3)
	hud_right.add_child(zoom)
	zoom_out_button = _button("−",_change_zoom.bind(-1),28)
	zoom_reset_button = _button("100%",func(): _set_zoom(_base_zoom()),62)
	zoom_in_button = _button("+",_change_zoom.bind(1),28)
	for button in [zoom_out_button,zoom_reset_button,zoom_in_button]: zoom.add_child(button)
	hud_tools = [zoom]
	# 平时的笔尖光标（2026-11-12）；窗口大小变了按新大小重做
	if DisplayServer.get_name()!="headless":
		_apply_cursor("")
		get_window().size_changed.connect(func(): _apply_cursor(_cursor_kind))
	var menu_button = _button(Loc.t("ui.hud.menu_btn"),show_pause_menu,48)
	menu_button.set_meta("text_key","ui.hud.menu_btn")
	menu_button.position = Vector2(578,118)
	hud_right.add_child(menu_button)
	hud_tools.append(menu_button)
	var seed_button = _button(Loc.t("ui.hud.seeds_btn"),show_seeds,48)
	seed_button.set_meta("text_key","ui.hud.seeds_btn")
	seed_button.position = Vector2(523,118)
	hud_right.add_child(seed_button)
	hud_tools.append(seed_button)
	grid_button = _button(Loc.t("ui.hud.grid_btn_key", {"key": binds.key_only("grid")}),_toggle_grid,80)
	grid_button.position = Vector2(436,118)
	hud_right.add_child(grid_button)
	hud_tools.append(grid_button)
	# 状态卡右下角的小齿轮：点一下把这排按钮钉住，再点放开（2026-11-12）
	tools_toggle = TextureButton.new()
	tools_toggle.name = "ToolsToggle"
	tools_toggle.focus_mode = Control.FOCUS_NONE
	tools_toggle.ignore_texture_size = true
	tools_toggle.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	tools_toggle.texture_normal = UiSkin.tex("ur_round")
	tools_toggle.texture_hover = UiSkin.tex("ur_round_hover")
	tools_toggle.texture_pressed = UiSkin.tex("ur_round_pressed")
	tools_toggle.position = Vector2(617,67)
	tools_toggle.size = Vector2(16,16)
	tools_toggle.tooltip_text = Loc.t("ui.hud.tools")
	var gear = Notebook._pic(UiSkin.tex("icon_settings"),Vector2(10,10))
	gear.position = Vector2(3,3)
	gear.size = Vector2(10,10)
	tools_toggle.add_child(gear)
	tools_toggle.pressed.connect(func(): tools_pinned = not tools_pinned)
	UiMotion.lively(tools_toggle,false)
	hud_right.add_child(tools_toggle)
	_show_tools(false)

func _notification(what: int) -> void:
	# 换过的小图标光标在退出前还回去（不然退出时报贴图没释放，2026-11-12）
	if what==NOTIFICATION_EXIT_TREE and _cursor_set:
		_hover = {}
		_cursor_set = false
		Input.set_custom_mouse_cursor(null)
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused = false
		held_keys.clear()
		mouse_target = false
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = not _title_card_on  # 标题卡还在放：切回窗口也不恢复（不然便签贴在标题卡上）
		held_keys.clear()
		_resume_guard = true
		_festival_clock_skip = true

func is_paused() -> bool:
	return not started or not focused or is_instance_valid(modal) or overview or _overlay_open() or (is_instance_valid(day_curtain) and not day_curtain.is_queued_for_deletion())

## 剧情演出、节日小游戏这类全屏画面开着时，时间停住、地图上不接按键。
func _overlay_open() -> bool:
	# 演完、已经排队释放的剧情和节日界面不算开着（同一帧里接着开新游戏、走路时不被它挡住）。
	return (is_instance_valid(story_view) and not story_view.is_queued_for_deletion()) or (is_instance_valid(festival_view) and not festival_view.is_queued_for_deletion())

var _festival_clock_skip := false
var _slow_stage := 0  # 每 1.5 秒那批事分帧做到第几步（见 _process）
## 时钟刻度后的第二、三帧：先取视图，再应用到界面（见 _sync_view）。
func _advance_tick_sync() -> void:
	# 1 前半取视图 → 2 后半取视图 → 3 应用前半 → 4 应用后半，每帧做一小块。
	match _tick_sync_stage:
		11:
			_tick_sync_stage = 10  # 买卖按钮点的那一帧（见 _command）：下一帧再重建
		10:
			# 锄地、浇水之后：按新账本重建界面数据（随时间、位置变的段下面两步再算），不行就整份同步。
			_tick_sync_stage = 1
			if not session.view_split_begin():
				_sync_view()
				return
		1:
			_tick_sync_stage = 2
			session.view_tick_begin()
		2:
			_tick_sync_stage = 3
			if not _sync_view_fetch(false): _tick_sync_stage = 0
		3:
			_tick_sync_stage = 4
			_sync_view_apply_a()
		4:
			_tick_sync_stage = 0
			_sync_view_apply_b()
			_run_split_after()
			session.prepare_idle()
			if not _split_then.is_empty(): _tick_sync_stage = 5
		5:
			# 买卖之后重开窗口这类后续单独一帧（2026-11-15，见 _split_command）：新窗口在树外搭好，第 6 步再换上。
			_tick_sync_stage = 0
			_run_split_then(true)
		6:
			_tick_sync_stage = 0
			# 就地改的窗口：换上第 5 步算好的行（2026-11-15，见 _rows_commit）；整窗新建的照旧换上新窗口。
			if not _rows_pending.is_empty(): _rows_apply_pending()
			else: _attach_next(false)
		7:
			# 行多的新窗口分几帧挂（2026-11-15，见 _attach_next）。
			_tick_sync_stage = 0
			_attach_next(false)

func _process(delta: float) -> void:
	_update_hover(delta)
	if paper_tip != null: paper_tip.tick(delta)
	_fit_modal_panel()
	_records_step()  # 旧记窗口延后弹出（2026-11-15，见 _records_later）
	if _tick_sync_stage>0: _advance_tick_sync()
	# 行多的窗口第一次打开时没挂完的行，每帧按时间挂一批（2026-11-15，见 _rows_fill_step）。
	elif not _rows_open.is_empty(): _rows_open_step()
	elif not _rows_fill.is_empty(): _rows_fill_step()
	# 会话的空闲活（2026-11-15，每帧不超过约 4 毫秒、没活时几乎不花时间）：读档、睡觉后先把存档规整好，今天新补的杂物先规整好，
	# 第一条命令就不用当场做（见 GameSession.prepare_idle）。
	elif started and session!=null:
		# 会话空闲后再预读商店资源，避开取村民和应用村民投影的两帧。
		if not session.prepare_idle() and not _npcs_fetched and npc_refresh > delta:
			_ui_warm_step()
	_poll_textures()
	_tick_grass_pop(delta)
	_order_board_tick()
	elapsed += delta
	_pad_nav_repeat(delta)
	_update_tip(delta)
	_insect_path_tick()
	if started:
		# 活动秒使用未缩放的实际帧间隔；加载、菜单和失焦单独暂停，低帧率不会延长赛时。
		var activity = session.advance_festival_activity(delta,is_paused() or _festival_clock_skip or fishing_finishing or is_instance_valid(investigate_view) or not battle_id.is_empty())
		if not activity.get("ok",false): tell(_error_text(str(activity.get("error","time_failed"))))
	_festival_clock_skip = false
	_update_weather_fx()
	audio_tick -= delta
	# 2026-11-13 性能：这批原来挤在同一帧（合计 10～16 毫秒，60 帧屏幕上跳一帧），现在分到连续几帧各做一件。
	if audio_tick<=0.0:
		audio_tick = 1.5
		_slow_stage = 1
	match _slow_stage:
		1: _update_audio(); _slow_stage = 2
		2: _late_hints(); _maybe_ask_insect_look(); _slow_stage = 3
		3: _guide_tick(); _slow_stage = 4
		4:
			_slow_stage = 0
			if _festival_decor_key()!=festival_decor_key: _update_festival_marks()  # 节日开场、散场、换天时重摆布置和标记
	message_time = maxf(0,message_time-delta)
	_tick_message_box(delta)
	# 打击感（2026-11-15）：顿帧期间主角动作不往前播；震屏给地图镜头、回弹给主角工具
	var hit_frozen = hit_feel!=null and hit_feel.tick(delta)
	if not is_paused():
		if not hit_frozen: _advance_hero(delta)
		player.tick_pickup(delta)
		_tick_swing(delta)
	_tick_pick_fx()
	if hit_feel!=null: _apply_hit_feel()
	_tick_chairs(delta)
	_update_overhead(delta)
	if not fishing_id.is_empty():
		_advance_fishing(delta)
		# 等鱼咬钩时时间照走（2026-11-12 用户定），只有拉扯小游戏时停；会话那边同样判断，半夜 2 点会先作废这一竿再睡。
		if not fishing_id.is_empty() and not is_paused() and focused and not is_instance_valid(modal) and not is_instance_valid(fishing_canvas) \
				and session.fishing_session!=null and str(session.fishing_session._state) in ["WAIT","TEASE","BITE"]: _tick_clock(delta)
		_refresh_hud()
		return
	# 矿里时间照常走（2026-11-11 主管定）：矿层面板开着也推时钟（人物不走），半夜累倒时会话把人送出矿洞、面板关上。
	if is_instance_valid(investigate_view) and investigate_view is MineView and not _overlay_open():
		if not is_paused(): _tick_clock(delta)
		if is_instance_valid(investigate_view): investigate_view.queue_redraw()
		_refresh_hud()
		return
	if is_instance_valid(investigate_view) or _overlay_open(): return
	if not battle_id.is_empty():
		_advance_battle(delta)
		return
	if (story_check or wedding_pending!="") and started and focused and not is_instance_valid(modal):
		story_check = false
		_check_story()
		if is_instance_valid(story_view): return
	npc_refresh -= delta
	if started and _npcs_fetched: _apply_npcs()
	elif started and npc_refresh<=0: _fetch_npcs()
	# 人走到树冠、屋顶后面时把它们调成半透明（area_view.gd）。
	var area_view = area_roots.get(area)
	if area_view != null and area_view.has_method("fade_behind"): area_view.fade_behind(player.position, delta)
	_sync_farm_glow(delta)
	_update_decor_hold()
	_update_ground_drops(delta)
	# Roaming insects move every frame; only the current area's markers are redrawn.
	for id in capture_nodes:
		if Map.capture_area(id)==area: capture_nodes[id].queue_redraw()
	var motion = Vector2.ZERO
	if _resume_guard:
		_resume_guard = false
	elif not is_paused():
		# 大风只在室外让主角走路忽快忽慢（用户 2026-11-08：只在室外、只对主角，村民不受影响）。
		if state.get("weather","")=="wind" and not World.sheltered(area):
			wind_timer -= delta
			if wind_timer<=0.0:
				wind_timer = 3.0
				wind_factor = randf_range(0.65,1.35)
		else:
			wind_factor = 1.0
			wind_timer = 0.0
		# 翻石头、矿洞近景开着时移动键在挪近景里的手或选矿点，人物不走（2026-11-10 M3-01）；干活动作播放时也不走
		if not is_instance_valid(investigate_view) and player.action=="" and not _charging and not player.picking():
			motion.x = float(_action_held("move_right"))-float(_action_held("move_left"))
			motion.y = float(_action_held("move_down"))-float(_action_held("move_up"))
			if motion!=Vector2.ZERO and player.seat_pose!="": _stand_up()  # 坐着时一动方向键就站起来（2026-11-12）
		if motion!=Vector2.ZERO:
			player.facing = motion.normalized()
			mouse_target = false
			# 照星露谷默认自动跑步，按住走路键（默认 Shift）走路（用户 2026-11-09）；无障碍可改成按一下切换
			var speed = _move_speed(_walking())*float(state.get("movement_multiplier",1.0))*(1.0+float(state.get("buff",{}).get("value",0.0)) if state.get("buff",{}).get("effect","")=="move_speed" else 1.0)*wind_factor
			var step = motion.normalized()*minf(delta,0.1)*speed
			var was = player.position
			_move_hero(step)
			var moved = player.position.distance_to(was)
			var dist_from = player.walk_dist
			if moved>0.0 and not _foot_moving:
				player.walk_dist = 0.0  # 起步从站姿帧（第 0 帧，脚着地）起，第一步马上响（2026-11-12 声音会话）
				dist_from = -0.001
			player.walk_dist += moved  # 走路按真正走过的路换帧（2026-11-12）
			_foot_moving = moved>0.0
			session.set_player_position(player.position)
			var audio = _audio()
			# 脚步声挂在动画帧上：帧表（prop.gd 的 FOOT_TABLE、actions.json 的 foot）里脚着地的那一帧才响，停下不多响
			if audio != null and moved>0.0:
				for i in player.foot_steps(dist_from,player.walk_dist,_running()): audio.foot_step(_step_surface(),_running())
			var exit_id = World.exit_at(area,player.position)
			if not exit_id.is_empty(): _travel(exit_id)
			elif not World.tile_exit_at(area,player.position).is_empty(): _travel_tile(World.tile_exit_at(area,player.position))
		else: _foot_moving = false
		_update_pet(delta)
		_update_tile_occlusion(delta)
		_update_bedroom_doors(delta)
		_tick_clock(delta)
	# 开场在游戏里演的时候（opening_village.gd）主角走不走、跑不跑由演出自己管，这里不按键盘输入改回去（2026-11-13：原来演出里一边滑一边停在站姿帧）
	if opening_village == null:
		player.moving = motion!=Vector2.ZERO
		player.running = player.moving and _running()
	if player.running: _scare_nearby()
	if player.moving:
		_no_net_hint()
		_shut_door_hint()
		_bedroom_door_hint()
	else: bedroom_door_near = ""
	player.phase = elapsed
	player.queue_redraw()
	emotes.set_paused(is_paused())
	emotes.advance(delta)
	emote_layer.queue_redraw()
	_update_camera()
	queue_redraw()
	_refresh_hud()

## 跑、走速度（单位/秒，config/control_feel.json；2026-11-16 用户定：统一一套，不跟镜头变）。
func _move_speed(walking: bool) -> float:
	var feel = FeelRules.control_feel()
	return float(feel.get("walk_speed",30.0) if walking else feel.get("run_speed",75.0))

## 地图缩放（2026-11-16 用户：“镜头远近可以做出星露谷物语一样可以缩放的”）：100% 是 DEFAULT_ZOOM（一屏约 30 格宽），
## 75%～200%；设置页“缩放”滑块（每档 5%）和 Ctrl+滚轮、+/- 键（每档 25%）共用设置项 view_scale，调了就存。界面不跟着缩放。
func _base_zoom() -> float: return DEFAULT_ZOOM

## 100% 时一格占几个 64 屏幕像素（2026-11-22，分辨率检查）：按窗口高度选，目标是一屏看到的格数和原来 1080p（约 30×17 格）差不多，
## 又保证源像素整数倍：高度不到 1620 一倍（720p 一屏 20×11 格、1080p 30×17、1440p 40×22），1620～2699 两倍（4K 30×17），再高三倍。
static func pixel_multiple(window_height: int) -> int:
	return 1 if window_height < 1620 else (2 if window_height < 2700 else 3)

## 窗口大小或基准画面放大倍数变了就重算 100% 对应的镜头 zoom，玩家调的百分比不变。
func _refresh_zoom_base() -> void:
	var win := get_window()
	if win == null: return
	var canvas := win.get_final_transform().get_scale().y
	var height := win.size.y
	if DisplayServer.get_name() == "headless":  # 无界面跑测试时窗口只有 64×64，按 1080p 算（和改前的 100% 一样）
		canvas = 3.0
		height = 1080
	if canvas <= 0.0: return
	var basis := Vector3(win.size.x, height, canvas)
	if basis == _zoom_basis: return
	var percent: float = view_zoom / DEFAULT_ZOOM
	_zoom_basis = basis
	DEFAULT_ZOOM = 4.0 * pixel_multiple(height) / canvas
	MIN_ZOOM = DEFAULT_ZOOM * 0.75
	MAX_ZOOM = DEFAULT_ZOOM * 2.0
	ZOOM_STEP = DEFAULT_ZOOM * 0.25
	view_zoom = clampf(DEFAULT_ZOOM * percent, MIN_ZOOM, MAX_ZOOM)
func _min_zoom() -> float: return MIN_ZOOM
func _max_zoom() -> float: return MAX_ZOOM
## 玩家设的缩放（开新档、开场演完回到它）。
func _user_zoom() -> float:
	_refresh_zoom_base()
	return clampf(DEFAULT_ZOOM*float(settings.get_value("view_scale")) if settings!=null else DEFAULT_ZOOM,MIN_ZOOM,MAX_ZOOM)

## 主角走一步（2026-11-15 玩家体验，数值在 config/control_feel.json）：横竖分开走，斜着顶墙顺着墙滑；
## 被挡时二分逼近到墙边（停的位置离墙不超过 wall_contact），不再整步不走、每次停得离墙远近不一。
## 只按横或竖一个方向被挡时“擦角滑入”：往旁边挪不超过 corner_nudge 单位就能往前走的，自动往那边滑（速度是这一步的 corner_nudge_speed 倍），
## 一格宽的路口、门口、篱笆缺口差几个单位没对准也能进去（星露谷同类做法）。
func _move_hero(step: Vector2) -> void:
	var feel = FeelRules.control_feel()
	var x_ok = _move_axis(Vector2(step.x,0),feel)
	var y_ok = _move_axis(Vector2(0,step.y),feel)
	if step.y==0.0 and step.x!=0.0 and not x_ok: _corner_nudge(Vector2(signf(step.x),0),absf(step.x),feel)
	elif step.x==0.0 and step.y!=0.0 and not y_ok: _corner_nudge(Vector2(0,signf(step.y)),absf(step.y),feel)

## 主角脚底框里都能走（2026-11-15 第三批，照星露谷约 0.75 格宽，尺寸见 config/control_feel.json 的 foot_box）：
## 框的四角、四边中点和脚底点都查（框宽 12、高 5，比最窄的挡路东西还窄，查这几个点就不会漏）。只管主角走路，别处照旧按脚底一点。
func _walkable_body(pos: Vector2) -> bool:
	var box: Dictionary = FeelRules.control_feel().get("foot_box",{})
	var hw = float(box.get("half_width",0.0))
	var up = float(box.get("up",0.0))
	var down = float(box.get("down",0.0))
	if hw<=0.0 and up<=0.0 and down<=0.0: return _walkable(pos)
	for p in [Vector2.ZERO,Vector2(-hw,0),Vector2(hw,0),Vector2(0,-up),Vector2(0,down),Vector2(-hw,-up),Vector2(hw,-up),Vector2(-hw,down),Vector2(hw,down)]:
		if not _walkable(pos+p): return false
	return true

## 走这一步时按什么算能站：平时按脚底框；本来就有一部分卡在挡路的地方（贴墙的落脚点、旧存档、演出摆的位置）时按脚底一点，免得出不来。
var _body_check := true
func _can_stand(pos: Vector2) -> bool:
	return _walkable_body(pos) if _body_check else _walkable(pos)

## 村民挡路（2026-11-16，用户：“NPC 是没有碰撞体积的吗？……直接从他身上穿过去了”）：往村民身上走的那一步不走
## （脚底离村民 player_body 以内、而且越走越近；本来就挨着往外走不挡），对话、送礼的距离不变。顶着同一个人走够 push_after 秒
## 就让主角挤过去（门口、窄桥上村民站着不动时不会被堵死）。数值在 config/villager_idle.json 的 traffic 一节。
var _push_npc := ""
var _push_since := 0
var _push_last := 0
func _npc_in_way(from: Vector2, to: Vector2) -> String:
	var feet: Array = _chicken_feet.get(area,[])
	for i in feet.size():
		var rect: Rect2 = feet[i]
		if rect.has_point(to) and to.distance_squared_to(rect.get_center()) < from.distance_squared_to(rect.get_center()): return "chicken_%d" % i
	if is_instance_valid(pet_node) and pet_node.visible and pet_node.get_parent()==_area_holder(area):
		var rect := Rect2(pet_node.position + _pet_foot.position,_pet_foot.size)
		if rect.has_point(to) and to.distance_squared_to(rect.get_center()) < from.distance_squared_to(rect.get_center()): return "pet"
	var t: Dictionary = VillagerIdle.rules().get("traffic",{})
	var r = float(t.get("player_body",11.0))
	for id in npc_nodes:
		var n = npc_nodes[id]
		if not is_instance_valid(n) or not n.visible or story_actors.has(id) or n.posing(): continue
		var at = n.position+n.drawn_offset()
		var d = to.distance_to(at)
		if d<r and d<from.distance_to(at)-0.001: return str(id)
	return ""

## 往村民身上走被挡住了没有（顶够 push_after 秒算没挡，挤过去）。
func _npc_blocks(d: Vector2) -> bool:
	var who = _npc_in_way(player.position,player.position+d)
	if who=="": return false
	var now = Time.get_ticks_msec()
	if who!=_push_npc or now-_push_last>300: _push_since = now
	_push_npc = who
	_push_last = now
	return now-_push_since<int(float(VillagerIdle.rules().get("traffic",{}).get("push_after",1.5))*1000.0)

## 沿一个轴走 d；走满返回 true，被挡时走到墙边返回 false。
func _move_axis(d: Vector2, feel: Dictionary) -> bool:
	if d==Vector2.ZERO: return true
	if _npc_blocks(d): return false
	_body_check = _walkable_body(player.position)
	if _can_stand(player.position+d):
		player.position += d
		return true
	if not _can_stand(player.position): return false  # 本来就站在挡路的地方：照旧不动
	var lo = 0.0
	var hi = 1.0
	var gap = maxf(float(feel.get("wall_contact",0.25)),0.01)
	while (hi-lo)*d.length()>gap:
		var mid = (lo+hi)/2.0
		if _can_stand(player.position+d*mid): lo = mid
		else: hi = mid
	if lo>0.0: player.position += d*lo
	return false

## 擦角滑入：dir 方向被挡，旁边 1～corner_nudge 单位内找最近的、挪过去以后能往前走的位置，往那边滑一点。
## 顶着整面墙不动时，同一位置、同一方向找过没有就不再找（每帧省下约 30 次可走判定）。
var _nudge_miss := []
func _corner_nudge(dir: Vector2, dist: float, feel: Dictionary) -> void:
	var miss = [player.position,dir,area]
	if miss==_nudge_miss: return
	var reach = int(feel.get("corner_nudge",7.0))
	var side = Vector2(absf(dir.y),absf(dir.x))
	var ahead = dir*maxf(dist,1.0)
	for o in range(1,reach+1):
		for s in [-1.0,1.0]:
			var off = side*s*float(o)
			if _can_stand(player.position+off) and _can_stand(player.position+off+ahead):
				player.position += side*s*minf(float(o),dist*float(feel.get("corner_nudge_speed",0.8)))
				return
	_nudge_miss = miss

## 手柄（2026-11-09 改走统一动作表 input_bindings.gd）：手柄键按动作表找动作。移动、走路记在 pad_held；
## 别的动作有键盘键就转成那个键（设备号 PAD_SYNTH_DEVICE，不算改用键盘），窗口、剧情、小游戏照样认；没有键盘键的直接执行。
## 默认照星露谷（用户 2026-11-09）：A 查看互动、X 用工具、B/Start 手账、Y 背包、Back 委托、按右摇杆换行、LB/RB 换格、十字键/左摇杆移动、按住 RT 走路。
func _pad_key(keycode: int, pressed: bool) -> void:
	var key = InputEventKey.new()
	key.physical_keycode = keycode; key.keycode = keycode; key.pressed = pressed
	key.device = InputBindings.PAD_SYNTH_DEVICE
	Input.parse_input_event(key)

## 现在按键在哪儿生效：手账开着是手账里，别的时候是地图上（“手账 / 返回”哪里都生效）。
func _input_contexts() -> Array:
	return ["book"] if modal_kind=="book" and is_instance_valid(modal) else ["world"]

## 手柄的动作在哪些范围里找：窗口开着时地图上的移动、查看互动也要拿来移动焦点、确认。
func _pad_contexts() -> Array:
	return ["book","world"] if modal_kind=="book" and is_instance_valid(modal) else ["world"]

func _pad_event(event: InputEvent) -> bool:
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion): return false
	# 手柄事件由动作表统一处理，不再交给引擎自带的界面导航（不然确认会按两次）。
	get_viewport().set_input_as_handled()
	var codes = binds.pad_codes(event)
	if codes.is_empty(): return true
	binds.set_device("pad")
	_cursor_mouse_active = false
	_clear_hover()
	binds.note_pad(Input.get_joy_name(event.device))
	for pair in codes:
		if not rebinding.is_empty():
			if pair[1]: _capture_binding("pad",pair[0])
			continue
		# 松开时不管现在在哪儿都松开，免得开着窗口松手后人还一直走
		for action in binds.actions_of_pad(pair[0],_pad_contexts() if pair[1] else ["world","book"]):
			_pad_action(action,pair[1])
	return true

func _pad_action(action: String, pressed: bool) -> void:
	if not pressed and str(pad_nav.get("action",""))==action: pad_nav = {}
	if pressed and is_instance_valid(screen_keyboard) and _keyboard_pad(action): return
	if pressed and is_instance_valid(insect_detail) and _pad_focus_overlay(insect_detail,action,func(): InsectDetail.close(self)): return
	if pressed and is_instance_valid(modal) and _pad_ui(action): return
	if pressed and is_instance_valid(insect_box_view):
		if action in ["page_prev","page_next"] and insect_box_view.group.size()>1:
			var step := -1 if action=="page_prev" else 1
			var idx := posmod(insect_box_view.group.find(insect_box_view.box_id)+step,insect_box_view.group.size())
			insect_box_view._jump(idx)
			return
		if _pad_focus_overlay(insect_box_view,action,func(): insect_box_view._close()): return
	# 翻石头、矿洞、剧情、节日小游戏开着时，手柄动作先交给它（M3-01）；它不要的照常处理（移动照样记成按住，给近景的光标用）。
	var overlay = _pad_overlay()
	if overlay != null and overlay.input_action(action,pressed): return
	if pressed and _battle_nav(action): return # 斗虫的抽签、派虫、开打前：手柄的方向和确认
	if action in InputBindings.HELD:
		if pressed:
			pad_held[action] = true
			if action=="walk" and settings.get_value("walk_toggle") and started and not is_instance_valid(modal): walk_latched = not walk_latched
		else: pad_held.erase(action)
		return
	var keys = binds.keys.get(action,[])
	if not keys.is_empty(): _pad_key(int(keys[0]),pressed)
	elif pressed: _run_action(action)

## 窗口开着时手柄的移动键挪焦点、查看互动键按下焦点上的按钮（2026-11-10 M0-03 焦点接口）；
## 窗口重画（手账翻页、点了列表）后焦点落回原来的位置。返回 true 表示这一下已经用掉。
const PAD_SIDES = {"move_up":SIDE_TOP,"move_down":SIDE_BOTTOM,"move_left":SIDE_LEFT,"move_right":SIDE_RIGHT}
## 按住十字键或摇杆：先等一会儿，然后连续挪（主管 2026-11-10）。
const PAD_REPEAT_DELAY = 0.4
const PAD_REPEAT_EVERY = 0.12
var pad_nav = {}
func _pad_ui(action: String) -> bool:
	# 储物箱开着时，手柄用工具键（默认 X）是一键堆叠（2026-11-16）
	if modal_kind=="home_storage" and action==StorageView.STACK_PAD:
		StorageView.stack_all(self)
		return true
	# 对话框里手柄的背包键（或虫箱键）邀请斗虫：直接按图标，不靠转成键盘键（键盘那个键可能被清掉了）
	if modal_kind=="dialogue" and action in ["inventory","insects"]:
		var duel = modal.find_child("duel_invite",true,false)
		if duel!=null:
			duel.pressed.emit()
			return true
	if action in ["move_left","move_right"] and FocusNav.current(modal) is Range:
		var r: Range = FocusNav.current(modal)
		r.value += r.step*(1 if action=="move_right" else -1)
		pad_nav = {"action":action,"wait":PAD_REPEAT_DELAY,"range":r}
		return true
	if PAD_SIDES.has(action):
		FocusNav.move(modal,PAD_SIDES[action])
		pad_nav = {"action":action,"wait":PAD_REPEAT_DELAY}
		return true
	if action=="interact":
		# 输入框上按确认：打开屏幕键盘（手柄起名字，M3-01）
		if FocusNav.current(modal) is LineEdit:
			open_screen_keyboard(FocusNav.current(modal))
			return true
		var at = FocusNav.index_of(modal,FocusNav.current(modal))
		if at<0:
			# 对话框：第一下落到“继续”上，连按确认只是把话看完，不会按到话下面的选项（交心愿、修船）
			var leave = modal.find_child("ModalLeave",true,false) if modal_kind=="dialogue" else null
			if leave!=null:
				FocusNav.enable(modal)
				FocusNav.focus(leave)
			else: FocusNav.move(modal,SIDE_TOP)
			return true
		var before = modal.get_instance_id()
		if not FocusNav.activate(modal): return true
		if is_instance_valid(modal) and FocusNav.current(modal)==null:
			# 按下去换成了对话框（商店里“和店主说话”）：焦点落在“继续”上，不按旧序号落到斗虫图标上
			var leave = modal.find_child("ModalLeave",true,false) if modal_kind=="dialogue" and modal.get_instance_id()!=before else null
			if leave!=null:
				FocusNav.enable(modal)
				FocusNav.focus(leave)
			else: FocusNav.focus_index(modal,at)
		return true
	return false

## 每帧（_process）调：按住的方向到时间就再挪一格；窗口关了就停。
func _pad_nav_repeat(delta: float) -> void:
	if pad_nav.is_empty(): return
	var root = _pad_root()
	if root==null:
		pad_nav = {}
		return
	pad_nav.wait = float(pad_nav.wait)-delta
	while float(pad_nav.wait)<=0.0:
		pad_nav.wait = float(pad_nav.wait)+PAD_REPEAT_EVERY
		# 在滑块上按下并按住左右：连续调值（原来 0.4 秒后焦点会从滑块上跳走，2026-11-16 审查）；别的情况照旧挪焦点
		var now = FocusNav.current(root)
		if now is Range and pad_nav.get("range")==now: now.value += now.step*(1 if pad_nav.action=="move_right" else -1)
		else: FocusNav.move(root,PAD_SIDES[pad_nav.action])

## 手柄焦点现在在哪个窗口里挪：屏幕键盘开着就在键盘里，否则在虫详情/当前弹窗/虫箱内部。
func _pad_root():
	if is_instance_valid(screen_keyboard): return screen_keyboard
	if is_instance_valid(insect_detail): return insect_detail
	if is_instance_valid(modal): return modal
	return insect_box_view if is_instance_valid(insect_box_view) else null

func _pad_focus_overlay(root_node: Control, action: String, on_menu: Callable) -> bool:
	if action=="menu":
		on_menu.call()
		return true
	if PAD_SIDES.has(action):
		FocusNav.move(root_node,PAD_SIDES[action])
		pad_nav = {"action":action,"wait":PAD_REPEAT_DELAY}
		return true
	if action=="interact":
		if FocusNav.current(root_node) is LineEdit:
			open_screen_keyboard(FocusNav.current(root_node))
		elif FocusNav.current(root_node)==null:
			FocusNav.focus_index(root_node,0)
		else:
			FocusNav.activate(root_node)
		return true
	return true

## 屏幕键盘开着时手柄只管键盘：十字键挪、A 打字、X 退格、B 关上（M3-01）。
func _keyboard_pad(action: String) -> bool:
	if PAD_SIDES.has(action):
		FocusNav.move(screen_keyboard,PAD_SIDES[action])
		pad_nav = {"action":action,"wait":PAD_REPEAT_DELAY}
	elif action=="interact":
		if FocusNav.current(screen_keyboard)==null: FocusNav.focus_index(screen_keyboard,0)
		else: FocusNav.activate(screen_keyboard)
	elif action=="use_tool": screen_keyboard.backspace()
	elif action=="menu": close_screen_keyboard()
	return true

func open_screen_keyboard(edit: LineEdit) -> void:
	if is_instance_valid(screen_keyboard): screen_keyboard.queue_free()
	screen_keyboard = ScreenKeyboard.new()
	canvas.add_child(screen_keyboard)
	screen_keyboard.setup(self,edit)
	FocusNav.focus_index(screen_keyboard,0)

func close_screen_keyboard() -> void:
	if not is_instance_valid(screen_keyboard): return
	var edit = screen_keyboard.target
	screen_keyboard.queue_free()
	screen_keyboard = null
	if is_instance_valid(edit) and binds.last_device=="pad": FocusNav.focus(edit)

## 全屏画面里谁接手柄动作（有 input_action 的：翻石头和矿洞、剧情、节日小游戏）。
func _pad_overlay():
	for v in [investigate_view,story_view,festival_view]:
		if is_instance_valid(v) and not v.is_queued_for_deletion() and v.has_method("input_action"): return v
	return null

## 动作是不是正按着：手柄、键盘记下的，再加上全屏画面开着时地图不记的键盘键（直接问 Input）。
func _action_down(action: String) -> bool:
	if _action_held(action): return true
	for k in binds.keys.get(action,[]):
		if Input.is_physical_key_pressed(int(k)): return true
	return false

## 动作正按着没有（键盘的 held_keys 或手柄的 pad_held）。
func _action_held(action: String) -> bool:
	return binds.held(action,held_keys,pad_held)

## 用跑步图、跑步脚步声：没按走路键，而且没累倒（累倒时移动倍率 0.3，跑 75 只剩 22 单位/秒，用跑步图像慢放，改用走路图，2026-11-16）。
func _running() -> bool:
	return not _walking() and float(state.get("movement_multiplier",1.0))>=0.99

## 走路：默认按住走路键走、松开跑；无障碍选“按一下切换”时按一下走、再按一下跑。
func _walking() -> bool:
	return walk_latched if settings.get_value("walk_toggle") else _action_held("walk")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed):
		_cursor_mouse_active = true
		mouse_screen_position = event.position
		if event is InputEventMouseMotion: binds.set_device("keyboard")
	elif event is InputEventKey and event.pressed:
		_cursor_mouse_active = false
		_clear_hover()
	if _pad_event(event):
		kb_nav = false
		return
	if event is InputEventMouseButton and event.pressed: kb_nav = false
	if event is InputEventMouse and hud!=null: _tools_mouse(hud.get_global_transform_with_canvas().affine_inverse()*event.position)
	if (event is InputEventKey and event.pressed and event.device!=InputBindings.PAD_SYNTH_DEVICE) or (event is InputEventMouseButton and event.pressed):
		# 从手柄换回键鼠：按钮上的手柄焦点放掉（输入框留着，好接着打字）
		if binds.last_device=="pad" and get_viewport().gui_get_focus_owner() is BaseButton: get_viewport().gui_release_focus()
		binds.set_device("keyboard")
	# 设置页正在等新键：这一下只用来改键（Esc 取消，退格或 Delete 清掉这一格）。
	if not rebinding.is_empty() and event is InputEventKey and event.pressed and not event.echo:
		_capture_binding("keys",event.physical_keycode)
		get_viewport().set_input_as_handled()
		return
	# Releases always clear state, including while dialogs own the pressed event.
	if event is InputEventKey and not event.pressed:
		held_keys.erase(event.physical_keycode)
	if _tip_input(event): return
	if not focused or is_instance_valid(modal) or not started or is_instance_valid(investigate_view) or _overlay_open(): return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if event.ctrl_pressed: _change_zoom(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		else: _select_slot(hotbar_index+(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1))
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not focused or is_instance_valid(investigate_view) or _overlay_open(): return
	if event is InputEventKey and event.pressed and not event.echo:
		var key = event.physical_keycode
		var action = binds.action_of_key(key,_input_contexts())
		if not battle_id.is_empty() and not is_instance_valid(modal):
			if battle_pair_done and (action in ["menu","interact"] or key in [KEY_ENTER,KEY_SPACE]):
				_battle_continue() # 看完战报：菜单键、互动键、回车、空格都是“继续”
				get_viewport().set_input_as_handled()
				return
			if _battle_nav(action,key): # 抽签、派虫、开打前：方向和确认交给斗虫画面
				get_viewport().set_input_as_handled()
				return
			if action=="menu":
				if match_active: _confirm(Loc.t("ui.battle.concede_title"),Loc.t("ui.battle.concede_desc"),_concede_match,_close_modal)
				else: _confirm(Loc.t("ui.battle.abandon_title"),Loc.t("ui.battle.abandon_desc"),_abandon_battle,_close_modal)
			elif action=="pause": show_activity_pause()
			elif action=="use_tool": set_battle_speed({1:2,2:3}.get(battle_speed,1))
			elif action=="hotbar_row": battle_skip = true
			get_viewport().set_input_as_handled()
			return
		if not fishing_id.is_empty() and not is_instance_valid(modal):
			if not _catch_wait.is_empty():
				if not action in ["move_left","move_right","move_up","move_down"]: skip_catch_show()  # 钓起那一段：按别的键跳过
			elif action=="menu": request_fishing_abandon()
			elif action=="pause": show_activity_pause()
			elif action in ["use_tool","interact"]: _pull_hook()
			elif action in ["move_left","move_right"]: held_keys[key]=true
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(modal) and modal_kind=="dialogue" and _dialogue_key(action,key,event.device==InputBindings.PAD_SYNTH_DEVICE):
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(modal) and modal_kind in READ_ONLY_MODALS and modal_kind!="dialogue" and (action=="interact" or key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]) and Time.get_ticks_msec()-_modal_opened_ms>=300:
			_cancel_modal()
			get_viewport().set_input_as_handled()
			return
		# 储物箱开着时，恢复空地键（默认 R）是一键堆叠（2026-11-16）
		if modal_kind=="home_storage" and is_instance_valid(modal) and action==StorageView.STACK_KEY:
			StorageView.stack_all(self)
			get_viewport().set_input_as_handled()
			return
		# 键位照星露谷（用户 2026-11-09）：手账键（默认 E、Esc）打开菜单（手账），窗口开着时关掉
		if action=="menu":
			if is_instance_valid(modal): _cancel_modal()
			elif overview: overview=false
			elif not decor_hold.is_empty(): _decor_cancel() # 手上拿着家具：放回（2026-11-11）
			else: show_pause_menu()
			get_viewport().set_input_as_handled()
			return
		# 手账开着时，翻页键（默认 [ ] 或 PageUp / PageDown，手柄 LB / RB）翻到上一页、下一页。
		if modal_kind=="book" and action in ["page_prev","page_next"]:
			Notebook.turn(self,-1 if action=="page_prev" else 1)
			get_viewport().set_input_as_handled()
			return
		# 设置页（含标题画面里的设置）：键盘用上下左右、Tab 挪焦点，回车、空格按下；翻页改用翻页键（默认 [ ] 或 PageUp / PageDown）。
		if modal_kind=="book" and book_page=="settings" and event.device!=InputBindings.PAD_SYNTH_DEVICE and rebinding.is_empty() and _settings_key_nav(event):
			get_viewport().set_input_as_handled()
			return
		# 2026-11-11 界面重设计：键盘左右键也切页签，上下键翻名册、图鉴的面（正在输入名字、改键时不抢；手柄的十字键照旧挪焦点）。
		if modal_kind=="book" and event.device!=InputBindings.PAD_SYNTH_DEVICE and rebinding.is_empty() and not get_viewport().gui_get_focus_owner() is LineEdit:
			# 手账开着时移动键不算“地图上的动作”，这里直接按键位认
			if binds.has_key("move_left",key) or binds.has_key("move_right",key):
				Notebook.turn(self,-1 if binds.has_key("move_left",key) else 1)
				get_viewport().set_input_as_handled()
				return
			if (binds.has_key("move_up",key) or binds.has_key("move_down",key)) and Notebook.paged(self):
				_book_spread_turn(-1 if binds.has_key("move_up",key) else 1)
				get_viewport().set_input_as_handled()
				return
		if is_instance_valid(modal) or not started: return
		if action in InputBindings.HELD:
			if not overview:
				held_keys[key]=true
				if action=="walk" and settings.get_value("walk_toggle"): walk_latched = not walk_latched
		elif action!="":
			if action=="use_tool": held_keys[key]=true  # 按住连挥、蓄力要知道还按着（2026-11-12 工具手感）
			_run_action(action)
		get_viewport().set_input_as_handled()
	if not fishing_id.is_empty():
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not is_instance_valid(modal):
			if not _catch_wait.is_empty(): skip_catch_show()
			else: _pull_hook()
			get_viewport().set_input_as_handled()
		return
	if is_paused(): return
	if event is InputEventMouseMotion:
		mouse_target = true
		mouse_screen_position = event.position
	# 照星露谷（用户 2026-11-09）：左键用手上的工具或东西，右键互动（说话、收获、捡、开门、开店……），都对准鼠标指的格子；
	# 点的时候主角转向那边。键盘的用工具、查看互动键和手柄照旧当备用。
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		mouse_target = true
		mouse_screen_position = event.position
		if overview or is_instance_valid(modal): return
		if player.action!="":
			# 挥的过程中点左键：记一下，这一下播完补挥（输入缓冲，2026-11-15 玩家体验）
			if event.button_index==MOUSE_BUTTON_LEFT and decor_hold.is_empty():
				_use_pressed()
				get_viewport().set_input_as_handled()
			return
		_face_toward(target_tile())
		if not decor_hold.is_empty():
			_decor_drop() # 手上拿着家具：转向点的那边，放下（2026-11-11）
			get_viewport().set_input_as_handled()
			return
		cue_by_key = false  # 鼠标点的：头顶气泡画鼠标（用户 2026-11-12）
		if event.button_index==MOUSE_BUTTON_LEFT: _use_pressed()
		else: context_action()
		get_viewport().set_input_as_handled()

## 地图上执行一个动作（键盘键和没有键盘键的手柄动作都走这里）。
func _run_action(action: String) -> void:
	if not started or is_instance_valid(modal): return
	if action=="interact" and _catch_grass_pop(): return
	# 手上拿着家具（2026-11-11）：互动键、用工具键放下，R、Tab 转向
	if not decor_hold.is_empty() and action in ["interact","use_tool","restore","hotbar_row"]:
		if action in ["interact","use_tool"]: _decor_drop()
		else: _decor_rotate()
		return
	match action:
		"map":
			overview = not overview
			held_keys.clear()
			pad_held.clear()
		"zoom_in": _change_zoom(1)
		"zoom_out": _change_zoom(-1)
		"zoom_reset": _set_zoom(_base_zoom())
		"hotbar_row": _next_row()
		"hide_hud": hud.visible = not hud.visible
		"journal": show_journal()
		"grid": _toggle_grid()
		"inventory": show_inventory()
		"seeds": show_seeds()
		"insects":
			if not state.get("insect_cage",{}).is_empty(): show_insect_overview()
			elif _insects_open(): show_insects()
			else: tell(Loc.t("ui.capture.no_bugs_yet"))
		_:
			if overview: return
			if action.begins_with("slot_") and action.substr(5).is_valid_int(): _select_slot(int(action.substr(5))-1)
			elif action=="slot_prev": _select_slot(hotbar_index-1)
			elif action=="slot_next": _select_slot(hotbar_index+1)
			elif action=="use_tool":
				mouse_target = false
				cue_by_key = binds.last_device!="pad"
				_use_pressed()
			elif action=="interact":
				mouse_target = false
				cue_by_key = binds.last_device!="pad"
				context_action()
			elif action=="restore": request_restore(target_tile())

## 钓鱼、斗虫时按暂停键（默认 P）：停住，点“继续”或按手账键接着来（2026-11-09 无障碍）。
func show_activity_pause() -> void:
	var what = Loc.t("ui.activity.fishing_name" if not fishing_id.is_empty() else "ui.activity.battle_name")
	PopupView.open(self,Loc.t("ui.pause.title"),Loc.t("ui.pause.desc", {"what": what, "key": binds.key_only("menu")}),"pause",_close_modal)
	var icon = UiSkin.tex("ur_ic_pause")  # 2026-11-19：暂停用双竖条图（原借斗虫徽、钓鱼图）
	modal_body.add_child(PopupView.badge(self,icon,modal_text.text,"",56.0))

## 主角转向一个格子（取横竖里差得多的那个方向）。
func _face_toward(tile: Vector2i) -> void:
	var d = Map.tile_center(tile)-player.position
	if d.length()<2.0: return
	player.facing = Vector2(signf(d.x),0) if absf(d.x)>absf(d.y) else Vector2(0,signf(d.y))

func _set_zoom(value: float) -> void:
	if is_instance_valid(modal): return
	view_zoom = clampf(value,_min_zoom(),_max_zoom())
	overview = false
	_update_camera()
	_tools_hover_until = maxf(_tools_hover_until,elapsed+1.5)  # 右上角“− 100% +”一排亮一会儿，当缩放读数
	_show_tools(true)
	# 存进设置（和设置页滑块联动）
	if settings!=null and absf(float(settings.get_value("view_scale"))-view_zoom/DEFAULT_ZOOM)>0.001:
		settings.set_value("view_scale",view_zoom/DEFAULT_ZOOM)
		save_settings()
		_refresh_settings_page()

func _change_zoom(direction: int) -> void:
	if is_instance_valid(modal): return
	if overview:
		# 全图里按放大：退出全图，回到原来的缩放（原来是跳到 75%；现在缩放会记进设置，不能顺手把玩家调好的改掉，2026-11-16）
		if direction>0:
			overview = false
			_update_camera()
		return
	_set_zoom(view_zoom+direction*ZOOM_STEP)

const HUD_BOTTOM = 42.0  # 底部快捷栏那一条的高度（界面坐标）
func _update_camera() -> void:
	if camera==null: return
	_refresh_zoom_base()
	if story_cam_tween!=null and story_cam_tween.is_valid() and story_cam_tween.is_running(): return
	if overview:
		# 全图：整张图装进画面（最大 0.32；2026-11-06 正式农场 96×80 比旧农场高，按大小缩）
		var fit = get_viewport_rect().size/_world_size()
		camera.zoom = Vector2.ONE*minf(0.32,minf(fit.x,fit.y))
		camera.position = _world_size()/2
	else:
		camera.zoom = Vector2.ONE*view_zoom
		# 人物在画面里比正中略低：100% 时让出 35 世界单位（1080p 的取景）；别的分辨率 100% 的 zoom 不同，按它换算，屏幕上的位置一样（2026-11-22）
		var look_up := 35.0 * (4.0 / 3.0) / DEFAULT_ZOOM
		# 开场对白在屏幕下方。放大时保持默认取景的屏幕距离，免得人物脚下被对白框挡住。
		if opening_village != null: look_up *= minf(1.0, DEFAULT_ZOOM / view_zoom)
		# 室内换房间（2026-11-22）：遮黑跟着换，镜头从原来的位置 0.3 秒滑到新房间里
		var mask = room_masks.get(area)
		var had_room: int = mask.current if mask != null else -1
		if mask != null and mask.follow(player.position) and had_room >= 0 and _room_glide_area == area:
			_room_glide = {"area": area, "from": camera.position, "start": Time.get_ticks_msec()}
		var target = _camera_clamped(player.position-Vector2(0,look_up))
		if not _room_glide.is_empty():
			var t := (Time.get_ticks_msec() - int(_room_glide.start)) / ROOM_GLIDE_MS
			if _room_glide.area != area or t >= 1.0 or DisplayServer.get_name() == "headless": _room_glide = {}
			else: target = (_room_glide.from as Vector2).lerp(target, smoothstep(0.0, 1.0, t)).round()
		_room_glide_area = area
		camera.position = target
	camera.force_update_scroll()
	if zoom_reset_button!=null:
		zoom_reset_button.text = Loc.t("ui.hud.zoom_overview") if overview else "%d%%" % roundi(view_zoom/_base_zoom()*100)
		zoom_out_button.disabled = overview or view_zoom<=_min_zoom()+0.001
		zoom_in_button.disabled = not overview and view_zoom>=_max_zoom()-0.001
	_update_grid_overlay()
	_refresh_crop_canvas()

## 镜头框住的范围（2026-11-11 家园走查）：温室为了和农场格子对得上，地图比屋子大一圈（屋子在右下 14×10），
## 镜头按整张图居中时屋子偏到一边、另一边一大片黑。室内图按能走的格子外扩（上 3 格墙、左右下各 1 格）框住；
## 比整张图小 4 格以上才用（村民屋子本来就和地图一样大，不变），户外照旧整张图。
var _camera_rects := {}
var room_masks := {}  # 室内图 -> RoomMask（2026-11-22）
var _room_glide := {}  # 换房间时镜头平滑移过去：{"area", "from", "start"}
const ROOM_GLIDE_MS := 300.0
var _room_glide_area := ""  # 上一次镜头更新时在哪张图（刚进图不滑）
## 镜头中心放到 center，但不露出 _camera_rect() 以外（画面比它大就居中）。
func _camera_clamped(center: Vector2) -> Vector2:
	var half_view = (get_viewport_rect().size/(2.0*view_zoom)).ceil()
	var view = _camera_rect()
	center.x = view.get_center().x if half_view.x>=view.size.x/2.0 else clampf(center.x,view.position.x+half_view.x,view.end.x-half_view.x)
	# 画面最下面一条是快捷栏：走到地图最下面（进屋就站在最下面的门口）时镜头多往下让出这一条，人不被快捷栏挡住（2026-11-11 玩家体验）
	var top = view.position.y+half_view.y
	var bottom = view.end.y-half_view.y+HUD_BOTTOM/view_zoom
	center.y = (view.position.y+view.end.y+HUD_BOTTOM/view_zoom)/2.0 if top>=bottom else clampf(center.y,top,bottom)
	# 取整到屏幕像素（原来取整到世界单位，默认镜头 1 单位 = 1.33 屏幕像素，走动时背景每帧挪 1、3 像素交替显得一顿一顿，2026-11-15 玩家体验）
	return (center*view_zoom).round()/view_zoom

func _camera_rect() -> Rect2:
	var world = _world_size()
	if not tile_maps.has(area) or not World.AREAS.get(area,{}).get("interior",false): return Rect2(Vector2.ZERO,world)
	if room_masks.has(area) and room_masks[area].current >= 0: return room_masks[area].current_rect()  # 按房间遮黑的图框住当前房间
	if not _camera_rects.has(area):
		var f: Dictionary = TileMaps.facts(area)
		var size: Vector2i = f.size
		var lo = size
		var hi = Vector2i(-1,-1)
		for y in size.y:
			for x in size.x:
				if f.blocked[y*size.x+x]==1: continue
				lo = lo.min(Vector2i(x,y)); hi = hi.max(Vector2i(x,y))
		var r = Rect2i(Vector2i.ZERO,size)
		if hi.x>=0:
			var room = Rect2i(lo-Vector2i(1,3),hi-lo+Vector2i(3,5)).intersection(r)
			if size.x-room.size.x>=4 or size.y-room.size.y>=4: r = room
		_camera_rects[area] = Rect2(Vector2(r.position)*TILE,Vector2(r.size)*TILE)
	return _camera_rects[area]

func _toggle_grid() -> void:
	if area!=World.FARM and not grid_enabled:
		tell(Loc.t("ui.hud.grid_farm_only"))
		return
	if not started or not focused or is_instance_valid(modal): return
	grid_enabled = not grid_enabled
	_update_grid_overlay()
	_refresh_hud()

func _visible_tiles() -> Rect2i:
	var visible_world = _visible_world_rect()
	var first = Vector2i((visible_world.position/TILE).floor()).clamp(Vector2i.ZERO,Vector2i(Map.WIDTH,Map.HEIGHT))
	var last = (Vector2i((visible_world.end/TILE).ceil())+Vector2i.ONE).clamp(Vector2i.ZERO,Vector2i(Map.WIDTH,Map.HEIGHT))
	return Rect2i(first,last-first)

func _update_grid_overlay() -> void:
	if grid_overlay==null: return
	var show_grid = started and grid_enabled
	grid_button.text = Loc.t("ui.hud.grid_on" if grid_enabled else "ui.hud.grid_off")  # 顶栏按钮都不写键名（UI-36）
	grid_button.disabled = not started or not focused or is_instance_valid(modal)
	grid_overlay.visible = show_grid
	grid_target.visible = show_grid and not overview and focused and not is_instance_valid(modal)
	if not show_grid:
		last_grid_cell_count = 0
		_grid_bounds = Rect2i()
		return
	# Move the recorded canvas commands with the camera; rebuild only on cell-boundary changes.
	grid_overlay.transform = get_global_transform_with_canvas()
	grid_target.transform = grid_overlay.transform
	var bounds = _visible_tiles()
	if bounds!=_grid_bounds:
		_grid_bounds = bounds
		grid_overlay.queue_redraw()
	var tile = target_tile()
	if tile!=_grid_target_tile:
		_grid_target_tile = tile
		grid_target.queue_redraw()

func _draw_grid() -> void:
	last_grid_cell_count = 0
	if not started or not grid_enabled: return
	var green_lines = PackedVector2Array()
	var red_lines = PackedVector2Array()
	var cross_lines = PackedVector2Array()  # 色弱模式：不能耕的格子画叉，不只靠颜色分（2026-11-09）
	var good = settings.good_color()
	var bad = settings.bad_color()
	for y in range(_grid_bounds.position.y,_grid_bounds.end.y):
		for x in range(_grid_bounds.position.x,_grid_bounds.end.x):
			var tile = Vector2i(x,y)
			var allowed = Map.cultivable(tile,cleared)
			var rect = Rect2(Vector2(tile)*TILE,Vector2(TILE,TILE))
			grid_overlay.draw_rect(rect,Color(good,0.13) if allowed else Color(bad,0.13))
			# Inset half a pixel so adjacent colors meet without one hiding the other.
			var edge = rect.grow(-0.5)
			var a = edge.position
			var b = edge.position+Vector2(edge.size.x,0)
			var c = edge.end
			var d = edge.position+Vector2(0,edge.size.y)
			var edges = PackedVector2Array([a,b,b,c,c,d,d,a])
			if allowed: green_lines.append_array(edges)
			else:
				red_lines.append_array(edges)
				if settings.marks_bad(): cross_lines.append_array(PackedVector2Array([a+Vector2(3,3),c-Vector2(3,3),b+Vector2(-3,3),d+Vector2(3,-3)]))
			last_grid_cell_count += 1
	if not green_lines.is_empty(): grid_overlay.draw_multiline(green_lines,Color(good.darkened(0.08),0.66),1.0)
	if not red_lines.is_empty(): grid_overlay.draw_multiline(red_lines,Color(bad.darkened(0.08),0.62),1.0)
	if not cross_lines.is_empty(): grid_overlay.draw_multiline(cross_lines,Color(bad.darkened(0.08),0.5),1.0)

func _draw_grid_target() -> void:
	if Map.plot_id(_grid_target_tile).is_empty(): return
	var rect = Rect2(Vector2(_grid_target_tile)*TILE,Vector2(TILE,TILE)).grow(-0.5)
	grid_target.draw_rect(rect,Color("294d52"),false,3)
	grid_target.draw_rect(rect,Color("fff2cc"),false,1)

func target_tile() -> Vector2i:
	if mouse_target: return Vector2i(((get_global_transform_with_canvas().affine_inverse()*mouse_screen_position)/TILE).floor())
	return _front_tile()

## 面前那格：脚下那格往正四向（同人物图的朝向取法）挪一格，照星露谷（2026-11-15 玩家体验）。
## 原来是“脚底 + 朝向 × 19 单位”：斜着走过来停下会打到斜对角那格，站在格子靠前的位置会越过紧挨的一格。
func _front_tile() -> Vector2i:
	return Vector2i((player.position/TILE).floor())+_facing_step()

## 这一下挥工具打哪格（地上的框和挥共用）：鼠标指着够得着的格子打那格，够不着打面前那格。
func _swing_tile() -> Vector2i:
	var tile = target_tile()
	return _front_tile() if mouse_target and not _within_reach(tile) else tile

## 地上的框画在哪格：拿工具时画这一下真正打的那格，拿树苗、设备时画鼠标或面前那格。
func _frame_tile() -> Vector2i:
	return _swing_tile()  # 拿树苗、设备也一样只限身边一圈（2026-11-16 用户）

func _owned_fertilizer() -> String:
	for entry in state.get("fertilizers",[]):
		if int(entry.quantity)>0 and (selected_fertilizer.is_empty() or entry.id==selected_fertilizer): return str(entry.id)
	return ""

## 够得着的格：脚下那格和身边一圈 8 格（2026-11-16 用户照星露谷：原来按 45 单位的距离算，鼠标指到两格外也框、也能用）。
## 鼠标指到更远时框和这一下都退回面前那格（_swing_tile）。
func _within_reach(tile: Vector2i) -> bool:
	var d = tile-Vector2i((player.position/TILE).floor())
	return absi(d.x)<=1 and absi(d.y)<=1

## 主角干活动作（2026-11-10 主管派工，做法见 docs/systems/主角动作.md）：鼠标左键、用工具键时手上是锄头、镐子、斧头、水壶，
## 或拿钓竿对着水，就按朝向播 4 帧（约 0.4 秒），真正的 act 留到“落下”那一帧才做，地面、东西这时才变；捉虫挥网同理。
## 播放时人不能走、不接新的用工具和互动；不改体力、时间和结算（act 照旧立刻结算，测试和自动玩家可以直接调 act）。
var _hero_hit := Callable()
var _foot_moving := false  # 上一帧在不在迈步（脚步声起步第一步就响用）

## 座位（2026-11-12 用户要求能坐；家园会话，方案 docs/gameplay/座位与坐下.md，会话接口在 game_session.gd 的 seats、sit、stand）：
## 右键指着、或面前那格是没人坐的座位就坐上去，人朝座位规定的方向；一动方向键就站起来。床是躺；自家的床躺下后问睡不睡，不睡就起来。
## 坐着时 player 画在坐点上（节点在家具脚底稍后，排在家具前面），前挡（扶手、椅背、被子）另画在人前面。
var seat_fronts: Array = []
## 指着（或面前）那格的座位：家具占着那格、离家具边够得着；同一件家具上几个座位挑离点的地方最近的空座。
func _seat_target() -> Dictionary:
	if not started: return {}
	var tile = target_tile() if mouse_target else _decor_front()  # 鼠标点哪格是哪格；键盘是面前紧挨着的那格
	var aim = (Vector2(tile)+Vector2(0.5,0.5))*TILE
	var best = {}
	var best_d = INF
	for seat in session.seats(area):
		if not (seat.cells as Rect2i).has_point(tile) or Seats.distance(seat,player.position if player.seat_pose=="" else session.player_position)>Seats.REACH: continue
		var d = (seat.pos as Vector2).distance_to(aim)+(1000.0 if session.who_sits(str(seat.id))!="" else 0.0)
		if d<best_d:
			best = seat; best_d = d
	return best

func _facing_name() -> String:
	return ["down","up","left","right"][player._row()]

func _sit_on(seat: Dictionary) -> bool:
	var result = session.sit(str(seat.id),_facing_name())
	if not result.get("ok",false):
		tell(_error_text(str(result.get("error",""))))
		return false
	# 椅凳是单独的物件（2026-11-16）：先把椅凳拉出来，再坐上去、带着人往里收一点。会话里已经算坐下了，
	# 画面晚 CHAIR_PULL_TIME 秒才换成坐姿（_tick_chairs）；画面不在跑（测试）时直接坐好。
	if Seats.movable(seat) and is_processing() and not UiMotion.reduced:
		_player_chair = {"seat":result.seat,"t":0.0,"phase":"pull"}
		_chair_sound()
		_seat_tip(seat)
		return true
	if Seats.movable(seat): _player_chair = {"seat":result.seat,"t":0.0,"phase":"hold"}
	_apply_seat()
	_seat_tip(seat)
	return true

## 坐下的头两次说一句怎么起身（躺到床上不说：自己家的床马上问睡不睡）。
var _seat_tips := 0
func _seat_tip(seat: Dictionary) -> void:
	if str(seat.get("pose",""))=="lie" or _seat_tips>=2: return
	_seat_tips += 1
	tell(Loc.t("ui.world.sat_down"))

## 躺下（2026-11-19 用户定顺序）：自家的床先问“要睡觉吗？”，选“是”才黑一下换睡衣、坐床沿、钻被子、躺好，盖好就睡；
## 选“否”什么都不做。早上掀被子、坐床沿、站起来，再黑一下换回衣服（_tick_player_seat、_after_sleep_in_bed）。别人家的床只是躺一下。
func _lie_down(seat: Dictionary) -> void:
	if area in ["home",HOME_UPSTAIRS]:
		_bed_ask_day = int(state.day)
		_confirm(Loc.t("ui.sleep.title"),Loc.t("ui.sleep.desc"),_go_to_bed.bind(seat),_close_modal)
		return
	_lie_down_now(seat)

## 选了“是”：换睡衣上床
func _go_to_bed(seat: Dictionary) -> void:
	_close_modal()
	if _blink_ok():
		_blink(_lie_down_in_dark.bind(seat))
		return
	_lie_down_now(seat)

## 黑透那一刻坐上床。直接从 0 算的话，坐床沿、钻被子两段（seated_t 0～0.5 秒）会在还没亮回来的 0.33 秒里演完，
## 亮回来已经躺平（2026-11-19 回退：换睡衣加黑一下后，11-18 修好的“上床有过程”看不见了）。
## 从完全亮回那一刻起算：先坐床沿、再钻被子、盖好后才睡（tests/clear_farm/test_clear_farm_regress_body.gd）。
func _lie_down_in_dark(seat: Dictionary) -> void:
	_lie_down_now(seat)
	if player!=null and player.seat_pose=="lie": player.seated_t = -BLINK_LIGHT

func _lie_down_now(seat: Dictionary) -> void:
	player.sleepwear = area in ["home",HOME_UPSTAIRS]
	if not _sit_on(seat):
		player.sleepwear = false
		return
	if area in ["home",HOME_UPSTAIRS]:
		if is_processing() and not UiMotion.reduced and player.cat_ready():
			_bed_ask_pending = true  # 被子盖好（_tick_player_seat）再睡
		else:
			_sleep_in_bed()

## 上床躺好了：睡（问过了）
func _sleep_in_bed() -> void:
	_bed_ask_pending = false
	_sleep(_bed_ask_day)

## 穿着睡衣起来（不睡、早上起床、按方向键）：黑一下再站起来，站起来已换回衣服。
var _rise_blink := false
var _wake_rise_pending := false  ## 睡完觉人留在床上，结算窗关了再倒着演起床
func _stand_up() -> void:
	if player!=null and player.sleepwear and player.seat_pose!="" and _blink_ok():
		if _rise_blink: return
		_rise_blink = true
		_blink(func(): _rise_blink = false; _stand_up_now())
		return
	_stand_up_now()

func _stand_up_now() -> void:
	_wake_rise_pending = false
	if player!=null:
		player.sleepwear = false
		player.rising = false
	_bed_ask_pending = false
	if player.seat_pose=="" and str(_player_chair.get("phase",""))!="pull": return
	session.stand()
	if not _player_chair.is_empty(): _player_chair = {"seat":_player_chair.seat,"t":0.0,"phase":"push","from":_chair_off.get(str(_player_chair.seat.id),Vector2.ZERO)}
	_apply_seat()

## 按会话的占座表摆主角的坐姿（没坐就站回会话里的位置），再重摆这张图上所有坐着的人的前挡。
func _apply_seat() -> void:
	if not started or player==null: return
	var mine: Dictionary = session.seated_in(area).get("player",{})
	if mine.is_empty():
		player.sleepwear = false
		player.rising = false
		_wake_rise_pending = false
		if player.seat_pose!="":
			player.seat_pose = ""
			player.layer_seat = {}
			player.position = session.player_position
	else:
		if str(_player_chair.get("phase",""))=="pull" and str(_player_chair.seat.id)==str(mine.id): return  # 椅凳还在往外拉，人先站着
		var chair_off: Vector2 = _chair_off.get(str(mine.id),Vector2.ZERO)
		if player.seat_pose=="": player.seated_t = 0.0  # 刚坐下，从过渡帧开始
		player.seat_pose = str(mine.pose)
		player.seat_face = str(mine.face)
		player.position = Vector2((mine.pos as Vector2).x+chair_off.x,float(mine.sort)+chair_off.y)
		player.seat_point = (mine.pos as Vector2)+chair_off-player.position
		player.facing = {"down":Vector2.DOWN,"up":Vector2.UP,"left":Vector2.LEFT,"right":Vector2.RIGHT}.get(str(mine.face),Vector2.DOWN)
		# 主角按类别的分层坐卧姿势（2026-11-16）：矮凳、普通椅、高凳、床；家具照旧用自己的图和前挡
		player.seat_cat = Seats.category(mine)
		player.layer_seat = player.layer_for(mine)
		player.layer_origin = mine.pos
	player.queue_redraw()
	_sync_seat_fronts()

## 前挡：这张图上有人坐的座位，把家具图里画在人前面的那几块切出来，排在人后面一点（家里放进 Props，图块地图放进摆设层）。
## 村民坐下、起身后村民会话也调这个。
func _sync_seat_fronts() -> void:
	for node in seat_fronts:
		if is_instance_valid(node): node.queue_free()
	seat_fronts.clear()
	var holder = _area_holder(area) if area in ["home", HOME_UPSTAIRS] else area_roots.get(area)
	if holder!=null and not tile_maps.has(area) and not area in ["home", HOME_UPSTAIRS]:
		if holder.get("props_root")==null:
			if not session.seated_in(area).is_empty(): call_deferred("_sync_seat_fronts")  # 家里的 Props 层还没建好，下一帧再摆
			return
		holder = holder.props_root
	if holder==null: return
	var sitters: Dictionary = session.seated_in(area)
	# 村民起身的那一小会儿会话里已经空出座位了，前挡留到人完全站起来（_seat_leaving）
	for who in _seat_leaving:
		if not sitters.has(who) and str(_seat_leaving[who].area)==area: sitters[who] = _seat_leaving[who]
	var shared := {}
	for who in sitters:
		var seat: Dictionary = sitters[who]
		var sitter = player if who == "player" else npc_nodes.get(who)
		var visual: Dictionary = sitter.layer_for(seat) if is_instance_valid(sitter) else {}
		if visual.is_empty():
			if (seat.front as Array).is_empty(): continue
		elif not visual.view.has("front"): continue
		if not ResourceLoader.exists(str(seat.art)): continue
		var group := str(seat.id).get_slice("#",0)
		if not visual.is_empty() and shared.has(group):
			shared[group].get_meta("sitters").append(who)
			_place_seat_front(shared[group])
			continue
		var node := Node2D.new()
		node.name = "SeatFront"
		node.set_meta("seat",seat)
		node.set_meta("who",who)
		node.set_meta("sitters",[who])
		node.set_meta("visual",visual)
		if not visual.is_empty(): shared[group] = node
		node.draw.connect(_draw_seat_front.bind(node,seat,load(str(seat.art))))
		var parent = sitter.get_parent() if is_instance_valid(sitter) and sitter.get_parent()!=null else holder
		parent.add_child(node)
		seat_fronts.append(node)
		_place_seat_front(node)

## 前挡跟着椅凳挪（椅凳拉出来、收进去时），并且排在坐的人后面一点：村民的节点在日程的点上（座位南边），前挡要比他还靠前。
func _place_seat_front(node: Node2D) -> void:
	var seat: Dictionary = node.get_meta("seat")
	var off: Vector2 = _chair_off.get(str(seat.id),Vector2.ZERO)
	var y = (seat.foot as Vector2).y+off.y+Seats.SORT_FRONT
	for who in node.get_meta("sitters"):
		var sitter = player if who == "player" else npc_nodes.get(who)
		if is_instance_valid(sitter): y = maxf(y, sitter.position.y+0.2)
	var at = Vector2((seat.foot as Vector2).x+off.x,y)
	if node.position!=at or node.get_meta("off",Vector2.INF)!=off:
		node.position = at
		node.set_meta("off",off)
		node.queue_redraw()

func _draw_seat_front(node: Node2D, seat: Dictionary, tex: Texture2D) -> void:
	if _player_bed_moving() and node.get_meta("sitters") == ["player"]: return
	var size: Vector2 = seat.size
	var chair_off: Vector2 = _chair_off.get(str(seat.id),Vector2.ZERO)
	var scale_art: Vector2 = seat.get("art_scale", Vector2.ONE)
	node.draw_set_transform((seat.foot as Vector2)+chair_off-node.position,0.0,scale_art * (Vector2(-1,1) if seat.flip else Vector2.ONE))
	var visual: Dictionary = node.get_meta("visual")
	if not visual.is_empty():
		var front := SeatLayers.foreground(visual)
		if front != null: node.draw_texture_rect(front, Rect2(Vector2(-size.x/2,-size.y)/4.0,size/4.0), false)
		node.draw_set_transform(Vector2.ZERO)
		return
	for r in seat.front:
		var src: Rect2 = r
		if seat.flip: src.position.x = size.x-src.position.x-src.size.x
		node.draw_texture_rect_region(tex,Rect2(Vector2(-size.x/2.0,-size.y)/4.0+src.position/4.0,src.size/4.0),src)
	node.draw_set_transform(Vector2.ZERO)

## ---------- 椅凳是单独的物件（2026-11-16 用户：椅子凳子得单独画，可以拉出来坐上去）----------
## 每个能拉出来的座位（Seats.movable）对应地图上一件椅凳：单独摆的椅子凳子就是摆设层里那张图（自家是 Props 里那一件）；
## 桌椅画在一张图里的（config/seat_combos.json 临时拆分表，等美术拆开重画）建图时拆成一张桌子和几件椅凳。
## 有人要坐：椅凳往外拉 Seats.CHAIR_PULL，人坐上去后带着人往里收到 CHAIR_TUCK；人走了推回原位。挪的时候响一声。
## 村民的进度跟着他坐下、起身的过程（npc_sprite.chair_offset），主角的由 _player_chair 计时。
const BED_STEP := 6.0  ## 村民上床前站在床尾外面多远（世界单位）
const BED_REACH := 0.6  ## 画面上离路点这么近算走到了
const BED_WALK := 40.0  ## 走去床边、离开床边的速度（世界单位每秒，和平时走路差不多）；每次刷新（NpcSprite.TICK）挪一步

## 村民上床的走法（2026-11-19）：编号 → {"seat": 床位, "goal": 床边站点, "foot": 床底边中心, "wp": 还要走的路点, "leave": 早上往外走的路点}
var _bed_route := {}

## 首选站点受阻时，依次试另一侧登记点、首选点的镜像；均不可走则从床尾上床。
func _bed_stand(who: String, bed: Dictionary) -> Vector2:
	var points := SeatLayers.bed_stands(who, bed)
	if not points.has("preferred"): return Vector2.INF
	var first: Array = points.preferred
	var candidates := [first]
	if points.has("alternate"): candidates.append(points.alternate)
	candidates.append([-first[0], first[1]])
	for xy in candidates:
		var offset := Vector2(xy[0], xy[1]) * Vector2(bed.get("art_scale", Vector2.ONE))
		if VillagerRoutes.walkable(bed.area, (bed.foot + offset).round()): return offset
	return Vector2.INF


## 让村民走到床边站点，返回到了没有（到了才坐上床）。was_at：这一帧之前画面上人在哪（新建的节点是 INF，直接摆到站点）。
## 人在床的另一侧（床位以上、床底边以下 BED_STEP 以内）时，先走到床尾外面同一列、再横走到站点那一列的床尾外面、再往上到站点。
func _bed_walk(who: String, node, bed: Dictionary, goal: Vector2, was_at: Vector2) -> bool:
	var foot: Vector2 = bed.foot
	var r: Dictionary = _bed_route.get(who,{})
	if r.get("seat","")!=str(bed.id) or r.get("goal",Vector2.INF)!=goal:
		r = {"seat":str(bed.id),"goal":goal,"foot":foot,"wp":[goal]}
		var side := signf(goal.x-foot.x)
		if was_at==Vector2.INF or was_at.distance_to(goal)>16.0*12.0:
			r.wp = []  # 刚进这张图、刚建的节点：直接在床边（下面马上就坐上床）
		elif signf(was_at.x-foot.x)!=side and was_at.y<foot.y+BED_STEP:
			var below := foot.y+BED_STEP
			r.wp = [Vector2(was_at.x,below).round(),Vector2(goal.x,below).round(),goal]
		_bed_route[who] = r
		r.erase("leave")
	if r.wp.is_empty():
		node.position = goal
		return true
	if not r.has("pos"): r["pos"] = was_at
	var at: Vector2 = r.wp[0]
	if r.pos==at and was_at!=Vector2.INF and was_at.distance_to(at)<BED_REACH:  # 画面上已经走到这个路点
		r.wp.pop_front()
		if r.wp.is_empty():
			node.position = goal
			node.face = "right" if goal.x<foot.x else "left"  # 站定转向床
			return true
		at = r.wp[0]
	r.pos = (r.pos as Vector2).move_toward(at,BED_WALK*NpcSprite.TICK)
	node.position = (r.pos as Vector2).round() if r.pos!=at else at
	return false

## 早上下床（倒着演完起身）以后：从床边站点往外走，要走到床另一侧的先绕床尾。
func _bed_leave(who: String, node, was_at: Vector2) -> void:
	var r: Dictionary = _bed_route[who]
	if node.posing() or node.seat_bound:
		node.position = r.goal  # 还在起身：人留在床边
		return
	var dest: Vector2 = node.position
	if not r.has("leave"):
		var foot: Vector2 = r.foot
		var below := foot.y+BED_STEP
		r["leave"] = [Vector2(r.goal.x,below).round(),Vector2(dest.x,below).round()] if signf(dest.x-foot.x)!=signf(r.goal.x-foot.x) and dest.y<below else []
	if not r.has("lpos"): r["lpos"] = r.goal
	while not r.leave.is_empty():
		var at: Vector2 = r.leave[0]
		if r.lpos==at and was_at!=Vector2.INF and was_at.distance_to(at)<BED_REACH:
			r.leave.pop_front()
			continue
		r.lpos = (r.lpos as Vector2).move_toward(at,BED_WALK*NpcSprite.TICK)
		node.position = (r.lpos as Vector2).round() if r.lpos!=at else at
		return
	_bed_route.erase(who)
const CHANGE_HIDE := 0.4  ## 村民穿过更衣室那道门，画面上藏多久（秒）
var _npc_wear := {}      ## 村民编号 → 上次看到时在哪张图（穿什么按图算）
## 从 from_area 过门到 to_area，人到的位置（门口）；找不到返回 Vector2.INF。
func _door_arrival(from_area: String, to_area: String) -> Vector2:
	if not TileMaps.has(from_area): return Vector2.INF
	for e in TileMaps.facts(from_area).exits:
		var target = World.tile_target(e)
		if str(target.get("area",""))==to_area: return target.position
	return Vector2.INF
var _chair_lift := {}    ## 座位编号 → [椅凳节点, 原位置, 原 offset]：排序位置提到坐着的村民后面的那些
var _npc_changing := {}  ## 村民编号 → 还要藏几秒
var _npc_change_from := {}  ## 村民编号 → 过门那一刻的位置
const CHAIR_PULL_TIME := 0.18   ## 主角：椅凳拉出来用几秒
const CHAIR_SETTLE_TIME := 0.16 ## 主角：坐上去后往里收用几秒
const CHAIR_PUSH_TIME := 0.2    ## 主角起身后椅凳推回去用几秒
const CHAIR_SOUND := "item_place"  ## 挪椅子的声音（暂借放东西的声音，等音效会话配木头椅脚的声音）
var _chair_off := {}     # 座位编号 → 椅凳现在离收好的位置多远
var _chair_seats := {}   # 座位编号 → 座位（找椅凳那件东西用）
var _chair_nodes := {}   # 座位编号 → [节点, 收好的位置, 原来的 offset]
var _player_chair := {}  # 主角坐的椅凳：{seat, t, phase: pull 拉出来 / settle 往里收 / hold 坐着 / push 推回去, from}
var _bed_ask_pending := false  # 自家的床：问过要睡，上床、被子盖好再睡
var _bed_ask_day := 0
var _seat_leaving := {}  # 正在起身的村民 → 他的座位（前挡留到站起来）
var _seat_sitters_key := 0

## 桌椅画在一张图里的：拆成桌子（不动）和椅凳（能挪）。原图藏起来；桌子照表里的几块画，椅凳各是一张只取那一块的图。
func _split_seat_combos(id: String, map: Node) -> void:
	var layer = map.get_node_or_null("摆设")
	if layer==null: return
	for o in layer.get_children():
		if not (o is Sprite2D) or o.texture==null: continue
		var combo: Dictionary = Seats.combo_of(o.texture.resource_path)
		if combo.is_empty(): continue
		var w = float(combo.size[0]); var h = float(combo.size[1])
		var table = Node2D.new()
		table.name = String(o.name)+"_桌"
		table.position = o.position
		var rects: Array = combo.table
		var tex: Texture2D = o.texture
		var flip: bool = o.flip_h
		table.draw.connect(func():
			table.draw_set_transform(Vector2.ZERO,0.0,Vector2(-0.25 if flip else 0.25,0.25))
			for r in rects: table.draw_texture_rect_region(tex,Rect2(float(r[0])-w/2.0,float(r[1])-h,float(r[2]),float(r[3])),Rect2(r[0],r[1],r[2],r[3])))
		layer.add_child(table)
		var cell = Vector2i(floori(o.position.x/16.0),floori((o.position.y-1.0)/16.0))
		var chairs: Array = combo.chairs
		for i in chairs.size():
			var r = Rect2(float(chairs[i].rect[0]),float(chairs[i].rect[1]),float(chairs[i].rect[2]),float(chairs[i].rect[3]))
			var chair = Sprite2D.new()
			chair.name = String(o.name)+"_椅%d" % i
			chair.texture = tex
			chair.centered = false
			chair.region_enabled = true
			chair.region_rect = r
			chair.flip_h = flip
			chair.scale = Vector2(0.25,0.25)
			chair.offset = Vector2((w-r.position.x-r.size.x if flip else r.position.x)-w/2.0,r.position.y-h)
			chair.position = o.position+Vector2(0,0.01)
			layer.add_child(chair)
			_chair_nodes["%s:%d,%d#%d" % [id,cell.x,cell.y,i]] = [chair,chair.position,chair.offset]
		o.visible = false

## 这个座位的椅凳是哪件东西：[节点, 收好的位置, 原来的 offset]；找不到返回 []。
func _chair_node(seat: Dictionary) -> Array:
	var id = str(seat.id)
	var found: Array = _chair_nodes.get(id,[])
	if not found.is_empty() and is_instance_valid(found[0]): return found
	_chair_nodes.erase(id)
	var lifted: Array = _chair_lift.get(str(id).get_slice("#",0) + "#0", [])
	if not lifted.is_empty() and is_instance_valid(lifted[0]): return lifted
	var a = str(seat.area)
	var holder = area_roots.get(a)
	if holder==null: return []
	if not tile_maps.has(a): holder = holder.get("props_root")
	if holder==null: return []
	for o in holder.get_children():
		if not (o is Node2D) or o.position!=(seat.foot as Vector2): continue
		if o is Sprite2D and (o.texture==null or o.texture.resource_path!=str(seat.art)): continue
		if not (o is Sprite2D) and o.has_meta("arts") and not (str(seat.art) in o.get_meta("arts")): continue  # 自家：同一格的地毯不是椅子
		_chair_nodes[id] = [o,o.position,o.offset if o is Sprite2D else Vector2.ZERO]
		return _chair_nodes[id]
	return []

func _chair_sound() -> void:
	var a = _audio()
	if a!=null and a.has_sfx(CHAIR_SOUND): a.sfx(CHAIR_SOUND,-9.0)

## 主角正在上床、起床（坐床沿 lie_edge、钻被子 lie_in 这两张过渡帧）：人坐在被子上面，床的被子前挡不能盖在人前面，
## 不然整个人被被子挡住、床上看着是空的（2026-11-19 回退排查：上床只看见空床、然后突然躺好）。躺好（lie）再盖上。
func _player_bed_moving() -> bool:
	return player!=null and player.seat_pose=="lie" and player.cat_ready() and player.cat_frame()!="lie"

## 每帧：算每件椅凳该在哪、挪过去；主角的拉出来、收进去、推回去按时间走。
func _tick_player_seat(delta: float) -> void:
	if player!=null and player.seat_pose!="":
		var was_moving := _player_bed_moving()
		player.seated_t += delta
		if player.cat_ready(): player.queue_redraw()
		if _bed_ask_pending and player.seat_pose=="lie" and player.seated_t>=0.55:
			_sleep_in_bed()
		# 早上起床（睡衣）：黑幕亮完、结算窗关了，倒着演 0.5 秒起身，再黑一下站起来换回衣服
		if _wake_rise_pending and not is_instance_valid(modal) and not is_instance_valid(day_curtain) and not _overlay_open():
			_wake_rise_pending = false
			player.rising = true
			player.seated_t = 0.0
		elif player.rising and player.seated_t>=0.5:
			_stand_up()
		# 上床、起床过渡帧开始或结束：主角床的被子前挡重画（过渡时不盖人）
		if was_moving!=_player_bed_moving():
			for node in seat_fronts:
				if is_instance_valid(node) and str(node.get_meta("who",""))=="player": node.queue_redraw()
	elif _bed_ask_pending:
		_bed_ask_pending = false

func _tick_chairs(delta: float) -> void:
	if not started: return
	_tick_player_seat(delta)
	for who in _npc_changing.keys():  # 村民在更衣室里换衣服的那一小会儿
		_npc_changing[who] = float(_npc_changing[who])-delta
		if float(_npc_changing[who])<=0.0: _npc_changing.erase(who)
	var want := {}
	var behind := {}  # 座位编号 → [座位, 坐着的村民节点的 y]：朝下、朝左右坐的、没靠背的凳子，椅凳要排到人后面
	# 村民：跟着坐下、起身的进度；起身的那一小会儿把前挡留住
	var leaving_changed = false
	for who in npc_nodes:
		var n = npc_nodes[who]
		if not is_instance_valid(n) or n.seat_id=="": continue
		if not _chair_seats.has(n.seat_id):
			var seat: Dictionary = session._seat_by_id(n.seat_id)
			if seat.is_empty(): continue
			_chair_seats[n.seat_id] = seat
		var off: Vector2 = n.chair_offset()
		if off!=Vector2.ZERO: want[n.seat_id] = off
		var seated_on: Dictionary = _chair_seats[n.seat_id]
		var under = str(seated_on.get("face","up"))!="up" or (seated_on.get("front",[]) as Array).is_empty()  # 朝下、朝左右坐的，还有没靠背的凳子：人在前面
		if n.posing() and n.layer_seat.is_empty() and under and str(seated_on.get("area",""))==area:
			var base_id := str(n.seat_id).get_slice("#",0) + "#0"
			if not behind.has(base_id) or n.position.y < behind[base_id][1]:
				behind[base_id] = [seated_on, n.position.y]
		var still = n.posing() and session.who_sits(n.seat_id)!=who
		if still and not _seat_leaving.has(who):
			_seat_leaving[who] = _chair_seats[n.seat_id]; leaving_changed = true
	for who in _seat_leaving.keys():
		var n = npc_nodes.get(who)
		if n==null or not is_instance_valid(n) or not n.posing() or session.who_sits(str(_seat_leaving[who].id))==who:
			_seat_leaving.erase(who); leaving_changed = true
	# 主角
	var mine_id = str(_player_chair.get("seat",{}).get("id",""))  # 主角这件的声音在坐下、起身时自己响
	if not _player_chair.is_empty():
		var seat: Dictionary = _player_chair.seat
		var id = str(seat.id)
		var dir: Vector2 = Seats.pull_dir(str(seat.face))
		_chair_seats[id] = seat
		_player_chair.t = float(_player_chair.t)+delta
		match str(_player_chair.phase):
			"pull":
				var k = clampf(float(_player_chair.t)/CHAIR_PULL_TIME,0.0,1.0)
				want[id] = dir*Seats.CHAIR_PULL*k
				if k>=1.0:
					_player_chair.phase = "settle"; _player_chair.t = 0.0
					_chair_off[id] = want[id]
					var pulled: Array = _chair_node(seat)  # 这一帧就挪到拉到头的位置（下面只挪偏移变了的，这里已经先记上了）
					if not pulled.is_empty(): (pulled[0] as Node2D).position = (pulled[1] as Vector2)+want[id]
					_apply_seat()
			"settle":
				var k = clampf(float(_player_chair.t)/CHAIR_SETTLE_TIME,0.0,1.0)
				want[id] = dir*lerpf(Seats.CHAIR_PULL,Seats.CHAIR_TUCK,k)
				if k>=1.0: _player_chair.phase = "hold"
			"hold":
				want[id] = dir*Seats.CHAIR_TUCK
				if session.seat_of("player")!=id: _player_chair = {"seat":seat,"t":0.0,"phase":"push","from":want[id]}  # 被别的事弄站起来了（换图、睡觉）
			"push":
				var k = clampf(float(_player_chair.t)/CHAIR_PUSH_TIME,0.0,1.0)
				if float(_player_chair.t)<=delta+0.0001: _chair_sound()
				var from: Vector2 = _player_chair.get("from",Vector2.ZERO)
				if k>=1.0: _player_chair = {}
				else: want[id] = from*(1.0-k)
	# 挪椅凳
	var moved = false
	for id in want.keys()+_chair_off.keys():
		var off: Vector2 = want.get(id,Vector2.ZERO)
		var was: Vector2 = _chair_off.get(id,Vector2.ZERO)
		# 自家的摆设每次重画都重建节点：椅凳那一件换了新的，要重新挪到现在的位置
		var kept: Array = _chair_nodes.get(id,[])
		var rebuilt = _chair_seats.has(id) and (kept.is_empty() or not is_instance_valid(kept[0]))
		if off==was and not rebuilt: continue
		if was==Vector2.ZERO and mine_id!=id and str(_chair_seats.get(id,{}).get("area",""))==area: _chair_sound()  # 村民拉椅子
		if off==Vector2.ZERO:
			_chair_off.erase(id)
			if mine_id!=id and str(_chair_seats.get(id,{}).get("area",""))==area: _chair_sound()  # 推回去
		else: _chair_off[id] = off
		moved = true
		var found: Array = _chair_node(_chair_seats.get(id,{})) if _chair_seats.has(id) else []
		if not found.is_empty(): (found[0] as Node2D).position = (found[1] as Vector2)+off
		if not _chair_off.has(id) and str(_player_chair.get("seat",{}).get("id",""))!=id: _chair_seats.erase(id)
	# 朝下、朝左右坐的村民要画在椅凳前面（人坐在上面；朝上坐的相反，椅凳那块作前挡画在人前面）：村民的节点留在座位旁边
	# 能走的那一格，那一格在椅凳后面（北边）时椅凳会把人盖住——把椅凳的排序位置提到人后面一点，图用 offset 补回原位。
	for id in _chair_lift.keys():
		if behind.has(id): continue
		var held: Array = _chair_lift[id]
		_chair_lift.erase(id)
		if is_instance_valid(held[0]):
			(held[0] as Sprite2D).position = (held[1] as Vector2)+_chair_off.get(id,Vector2.ZERO)
			(held[0] as Sprite2D).offset = held[2]
	for id in behind:
		var found: Array = _chair_lift[id] if _chair_lift.has(id) else _chair_node(behind[id][0])
		if found.is_empty() or not (found[0] is Sprite2D): continue
		var sp: Sprite2D = found[0]
		var at: Vector2 = (found[1] as Vector2)+_chair_off.get(id,Vector2.ZERO)
		var up = maxf(0.0,at.y-(float(behind[id][1])-0.2))
		sp.position = at-Vector2(0,up)
		sp.offset = (found[2] as Vector2)+Vector2(0,up/maxf(0.001,absf(sp.scale.y)))
		_chair_lift[id] = found
	# 主角坐着时跟着椅凳挪
	if moved and player.seat_pose!="": _apply_seat_position()
	# 前挡：坐着的人变了就重摆，椅凳挪了就跟着挪
	var occupied := []
	var sitting := session.seated_in(area)
	for who in sitting: occupied.append([who, sitting[who].id, sitting[who].face])
	var key = [occupied,_seat_leaving.keys(),area].hash()
	if key!=_seat_sitters_key or leaving_changed:
		_seat_sitters_key = key
		_sync_seat_fronts()
	else:
		for node in seat_fronts:
			if is_instance_valid(node): _place_seat_front(node)

## 主角坐着时按椅凳现在的位置摆（不重摆前挡）。
func _apply_seat_position() -> void:
	var mine: Dictionary = session.seated_in(area).get("player",{})
	if mine.is_empty(): return
	var chair_off: Vector2 = _chair_off.get(str(mine.id),Vector2.ZERO)
	player.position = Vector2((mine.pos as Vector2).x+chair_off.x,float(mine.sort)+chair_off.y)
	player.seat_point = (mine.pos as Vector2)+chair_off-player.position
	player.queue_redraw()

## 工具手感（2026-11-12 用户：参考星露谷）：所有工具按下就挥，前面没东西也空挥（锄、斧、镐空挥照样扣体力，镰刀、捕虫网、水壶不扣）；
## 动作播完前不能连按打断，按住就一下接一下地挥。升级过的锄头、水壶按住蓄力：人举着工具停住、地上亮出这一档会打到的格子、
## 脚下一圈随蓄力走满，松手按这一档挥（范围见 Config.charge_tiles，暂定）。作用格：鼠标指着的、够得着的那格优先，否则面前那格；
## 镰刀割面前一片（Config.sickle_tiles，约 3×2）。规则都在会话（tool_swing、swing_area、sickle_swing），这里只管输入和表现。
var _charging := false
var _charge_time := 0.0
var _swing_hold := false
## 拿着种子、肥料按住不放：走到哪播到哪（2026-11-16 走查：原来每格都要再按一次；星露谷按住就连续播）。记上一次试过的格子，同一格不重复发命令。
var _hold_place_tile := Vector2i(-9999,-9999)
## 输入缓冲（2026-11-15 玩家体验）：挥的过程中按下用工具键（或鼠标左键）记一下，这一下播完补挥（最多攒 control_feel 的 tool_buffer 下）；
## 原来松得快的轻点会被吞掉。挥的过程中换格（数字键、滚轮、LB/RB）也记下，播完马上换。
var _swing_queued := 0
var _slot_pending := -1

func _use_pressed() -> void:
	if player.action!="" or player.seat_pose!="" or _charging:
		_swing_hold = true
		# 只攒挥工具的（吃喝、钓竿这些不攒，免得多吃一份）
		if player.action in ["hoe","axe","pickaxe","watering_can","scythe","net"] and not _charging: _swing_queued = mini(_swing_queued+1,int(FeelRules.control_feel().get("tool_buffer",1)))
		return
	_swing_hold = true
	var tool_id = _swing_tool()
	if tool_id in Config.CHARGE_TOOLS and Config.max_charge(tool_id,int(state.get("tool_levels",{}).get(tool_id,0)))>0:
		_charging = true
		_charge_time = 0.0
		player.charge_tool = tool_id
		player.queue_redraw()
		return
	if tool in [4,5]: _hold_place_tile = _swing_tile()
	swing(target_tile())

## 用工具键（或鼠标左键）还按着没有。
func _use_down() -> bool:
	return _action_held("use_tool") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

## 现在蓄到第几档（按住每 CHARGE_TIME 秒升一档，最多到工具等级）。
func _charge_tier() -> int:
	var tool_id = player.charge_tool
	return mini(int(_charge_time/Config.CHARGE_TIME),Config.max_charge(tool_id,int(state.get("tool_levels",{}).get(tool_id,0))))

func _tick_swing(delta: float) -> void:
	var down = _use_down() and not is_instance_valid(modal)
	if is_instance_valid(modal) or not started: _swing_queued = 0
	var idle = player.action=="" and not _hero_hit.is_valid()
	if idle and _slot_pending>=0:
		var pick = _slot_pending
		_slot_pending = -1
		_select_slot(pick)
	if idle and _swing_queued>0 and not _charging:
		_swing_queued -= 1
		if down: _use_pressed()  # 还按着：同按下一样（蓄力工具从这里开始蓄力）
		else: swing(target_tile())
		return
	if _charging:
		if down and player.action=="":
			_charge_time += delta
			crop_target.queue_redraw()
			return
		var tier = _charge_tier()
		_charging = false
		player.charge_tool = ""
		player.queue_redraw()
		swing(target_tile(),tier)
		return
	if not down:
		_swing_hold = false
		_hold_place_tile = Vector2i(-9999,-9999)
		return
	# 按住连续挥：上一下播完就接着挥（蓄力工具按住是蓄力，不连挥）
	if _swing_hold and player.action=="" and not _hero_hit.is_valid():
		var tool_id = _swing_tool()
		var chargeable = tool_id in Config.CHARGE_TOOLS and Config.max_charge(tool_id,int(state.get("tool_levels",{}).get(tool_id,0)))>0
		if tool_id!="" and not chargeable: swing(target_tile())
		elif tool in [4,5]:
			# 种子、肥料：面前换了一格、而且那格合适（空耕地 / 没施过肥）才播，不合适的跳过、不发命令也不出报错
			var tile = _swing_tile()
			if tile!=_hold_place_tile:
				_hold_place_tile = tile
				var p = plots.get(Map.plot_id(tile),{})
				var fits = bool(p.get("cultivated",false)) and _within_reach(tile) and (str(p.get("crop",""))=="" if tool==4 else (str(p.get("fertilizer","none"))=="none" and not bool(p.get("withered",false))))
				if fits: swing(tile)

## 面朝方向取正四向（镰刀扇形、蓄力范围按它排）。
func _facing_step() -> Vector2i:
	var f = player.facing
	if f==Vector2.ZERO: return Vector2i.DOWN
	return Vector2i(int(signf(f.x)),0) if absf(f.x)>absf(f.y) else Vector2i(0,int(signf(f.y)))

func swing(tile: Vector2i, charge: int = 0) -> void:
	if player.action!="" or player.seat_pose!="": return
	var tool_id = _swing_tool()
	# 鼠标指着够得着的格子就转过去打那格；够不着就打面前那格（2026-11-12）
	if mouse_target:  # 种子、肥料、树苗也一样（2026-11-16 用户：只限身边一圈）
		if _within_reach(tile): _face_toward(tile)
		else: tile = _front_tile()
	_hero_play(tool_id,func(): _guide_after_act(_swing_hit(tool_id,tile,charge)))

## 挥到那一帧真正做事：镰刀割一片、网捉面前的虫、别的工具对作用格 act；空挥扣体力；蓄力的再打一片。
func _swing_hit(tool_id: String, tile: Vector2i, charge: int) -> Dictionary:
	match tool_id:
		"scythe":
			_impact_hit = {}
			var cut = session.sickle_swing(_facing_step(),_command)
			# 割到的草、杂草已经由打击感飞草屑（_impact_fx），不再叠一张镰刀草叶图（2026-11-15 只留一套碎屑）；别的照旧
			var chipped = not _impact_hit.is_empty()
			_impact_hit = {}
			for c in cut.get("cut",[]):
				if player.get_parent()!=null and not chipped: HitFx.spawn(player.get_parent(),Map.tile_center(c.tile)+Vector2(0,4),"grass","scythe",player)
			_sync_view()
			return cut
		"net":
			var spot = _nearby_capture()
			if spot!="": _capture_bug(spot)
			return {"ok":spot!=""}
	_impact_hit = {}
	_split_next = tool_id in ["hoe","watering_can"]
	var result = act(tile)
	_split_next = false
	if not tool_id in ["hoe","axe","pickaxe","watering_can"]: return result
	if tool_id=="axe" and not result.get("ok",false) and decor_tree_cells.get(area,{}).has(tile):
		tell(Loc.t("ui.tree.decor_no_chop"))   # 装饰树：不晃、不出木屑、不扣体力
		return result
	if result.get("ok",false): _hit_feedback(tool_id,tile)  # 真打中了才出土块、木屑、火星、水花
	elif str(result.get("error",""))=="tool_too_weak": _tool_bounce(tool_id,result)
	var refilled = result.get("result",{}).has("refill_quantity")
	if charge>0 and tool_id in Config.CHARGE_TOOLS and not refilled:
		_charge_area(tool_id,tile,charge,not result.get("ok",false))
	elif not result.get("ok",false) and str(result.get("error",""))!="paused":
		_swing_cost(tool_id,0,true)
	return result

## 工具等级不够（2026-11-16 用户照星露谷，数值表 hit_feel.json 的 bounce）：照常挥下去，打中那一刻工具弹回、人抖两下、
## 被打的东西轻晃（不掉血、不出碎屑）、一声闷的反震；头顶冒“工具＋向上箭头”的小气泡；这次开游戏第一次还在提示栏说要几级的工具。
## 体力照星露谷照扣（_swing_hit 后面按空挥扣）。
var _weak_icon := {}  # {tool, until}
var _weak_said := false
func _tool_bounce(tool_id: String, result: Dictionary) -> void:
	if hit_feel==null: hit_feel = HitFeel.new(_audio(),settings)
	hit_feel.audio = _audio()
	var target: Dictionary = result.get("weak_target",{})
	var kind = HitFeel.target_of(str(target.get("stage","")))
	hit_feel.bounce(kind if kind!="" else "stump",Vector2(_facing_step()))
	var node = target.get("node")
	var wob = float(HitFeel.cfg().get("bounce",{}).get("wobble",0.35))
	if node!=null and is_instance_valid(node) and node is Node2D: ImpactFx.wobble(node,"tree" if kind in ["tree","young"] else "stone",wob)
	_weak_icon = {"tool":tool_id,"until":elapsed+float(HitFeel.cfg().get("bounce",{}).get("icon_time",1.4))}
	if not _weak_said and str(result.get("weak_text",""))!="":
		_weak_said = true
		tell(str(result.weak_text))

## 蓄力打的那一片（起点那格 act 已经做过）：能耕的耕、耕过的浇，各格走会话 swing_area（免够得着、不另扣体力），体力按档扣一次。
func _charge_area(tool_id: String, tile: Vector2i, charge: int, origin_empty: bool) -> void:
	var action = "till" if tool_id=="hoe" else "water"
	var targets = Config.charge_tiles(tile,_facing_step(),charge).slice(1).filter(func(t): return Map.cultivable(t,cleared) and not Map.reserved(t) and Map.obstacle_at(t,cleared).is_empty() and (action=="till")!=bool(plots.get(Map.plot_id(t),{}).get("cultivated",false)))
	var done = session.swing_area(action,targets,{},_command)
	_swing_cost(tool_id,charge,origin_empty and not done.any(func(r): return r.get("ok",false)))
	for i in targets.size():
		if done[i].get("ok",false) and player.get_parent()!=null: HitFx.spawn(player.get_parent(),Map.tile_center(targets[i])+Vector2(0,4),"dirt" if action=="till" else "splash",tool_id,player)
	_sync_view()

## 挥一下扣的体力（空挥、蓄力档）：悄悄走会话命令，不出“完成”这类提示，免得盖掉“已经开垦”之类真正的提示。
func _swing_cost(tool_id: String, charge: int, empty: bool) -> void:
	if not empty and charge<=0: return
	if session.command("tool_swing",{"tool_id":tool_id,"charge":charge,"empty":empty}).get("ok",false): _sync_view()

## 这一下要播哪套动作；空是不播（种子、肥料、吃的、空手……）。拿钓竿时先转向有水的那边。
func _swing_tool() -> String:
	if is_paused(): return ""
	if tool>=0 and tool<4: return ["axe","pickaxe","hoe","watering_can"][tool]
	if tool<0 and held_id==SICKLE: return "scythe"
	if tool<0 and held_id=="net": return "net"
	if tool<0 and _is_rod(held_id) and fishing_id.is_empty():
		# 钓竿不播 work_rod 那套（旧图朝左朝下也甩向右边），转向有水的那边后直接抛竿，甩竿动作由钓鱼画面（fishing_view.gd）演（2026-11-11）
		pass  # 2026-11-12 用户定：抛竿只往正前方，不再自动转向有水的那边（见 cast_rod）
	return ""

## 播 tool_id 那套动作，hit 在落下那一帧才调；没有这套图或 tool_id 为空就立刻调。
func _hero_play(tool_id: String, hit: Callable) -> void:
	if tool_id.is_empty() or not player.play_action(tool_id,int(state.get("tool_levels",{}).get(tool_id,0))):
		hit.call()
		return
	_hero_hit = hit
	_swing_whoosh(tool_id)

## 挥斧、镐、锄、镰刀的风声（镰刀 2026-11-12 工具手感起有挥动动作）：响在“挥下”那一帧（打中的前一帧）的开头，时刻从帧表算（player.action_timing），换图不用改；打空时不再补一声。
func _swing_whoosh(tool_id: String) -> void:
	if not tool_id in ["axe","pickaxe","hoe","scythe"]: return
	var a = _audio()
	if a == null: return
	var table = player.action_timing(tool_id)
	var at := 0.0
	for i in maxi(int(table.hit)-1,0): at += float((table.time as Array)[i])
	# 镰刀用专门的破风声 scythe_swish（2026-11-14 用户：快速往前一划、有破风声），其余照旧通用风声
	var whoosh := func(): a.sfx("scythe_swish", 0.0, 0.04) if tool_id=="scythe" else a.swing()
	if at<=0.0:
		whoosh.call()
		return
	get_tree().create_timer(at).timeout.connect(func(): if player.action==tool_id: whoosh.call())

func _advance_hero(delta: float) -> void:
	if player.action=="" and not _hero_hit.is_valid(): return
	if player.advance_action(delta) or player.action=="":
		var hit = _hero_hit
		_hero_hit = Callable()
		if hit.is_valid(): hit.call()

## 工具打中那一帧（prop.gd 发 action_hit，2026-11-12 主角动作加帧）：在面前那一格出这把工具的特效（土块、木屑、火星、水花、草屑），
## 镜头很轻地顿一下（开了震屏、没开减少动态效果才震）。音效照旧由打中时结算的命令放（Audio.on_command）。
func _on_hero_hit(tool_id: String) -> void:
	# 2026-11-12 用户：空挥不出打中特效——特效、轻顿改到结算后真的打中了才出（_swing_hit 调 _hit_feedback）；空挥只播动作和风声。
	if tool_id=="watering_can":
		# 浇水的水声从出水这一帧起、收壶时停：把“出水到收壶还有几秒”（帧表算）交给声音（2026-11-12 声音会话）
		var table = player.action_timing(tool_id)
		var rest := 0.0
		for i in range(int(table.hit),(table.time as Array).size()): rest += float((table.time as Array)[i])
		var a = _audio()
		if a!=null: a.pour_hold = rest

func _hit_feedback(tool_id: String, tile: Vector2i = Vector2i(-1,-1)) -> void:
	var fx := str(player.action_timing(tool_id).get("fx",""))
	# 出在 anchors.json 的打中点（美术切新图时加 work_<工具>_hit）；没有就出在面前那一格
	var at: Vector2 = player.hit_point(tool_id)
	at = Map.tile_center(_swing_tile())+Vector2(0,4) if at==Vector2.INF else player.position+at
	# 锄地的土块、浇水的水花落在真正变了的那一格（2026-11-16 走查：原来出在脚边，变成耕地的却是隔开将近一格的地方）
	if tool_id in ["hoe","watering_can"]: at = Map.tile_center(tile if tile.x>=0 else _swing_tile())+Vector2(0,4)
	# 2026-11-15 打击感返工（用户：斧头带一套木屑、树自己又带一套）：这一下打中了树、树桩、石头、杂物（_impact_fx 出了碎屑），
	# 工具特效换成只有冲击闪光的 hit_flash，出在被打的东西身上的打中点（树干下半截、石头半腰）；草、苗不出闪光。别的（开垦、浇水）照旧。
	var hit = _impact_hit
	_impact_hit = {}
	if not hit.is_empty() and int(hit.get("frame",-1))==Engine.get_process_frames():
		if not str(hit.kind) in ["grass","sapling"] and player.get_parent()!=null:
			var flash = HitFx.spawn(player.get_parent(),hit.at,"flash","",player)
			if flash!=null: flash.modulate = HitFx.FLASH_TINT.get(str(hit.kind),Color.WHITE)
		fx = ""
	if fx!="" and player.get_parent()!=null: HitFx.spawn(player.get_parent(),at,fx,tool_id,player)
	# 斧头、镐子打中东西的镜头震动归打击感（hit_feel.gd，按打的是什么、是不是最后一下）；
	# 锄头开垦 2026-11-15 起也走打击感（表的 soil 行：轻顿、轻震、回弹、手柄震动）。这一下要是锄到杂草这类东西，打击感已经按那样东西出过了，不再叠
	if tool_id!="hoe": return
	if hit_feel==null: hit_feel = HitFeel.new(_audio(),settings)
	if Time.get_ticks_msec()-int(hit_feel.last_ms)<80: return
	hit_feel.audio = _audio()
	hit_feel.hit("soil",false,Vector2(_facing_step()))

## 把正在播的动作直接播完（落下那一帧还没到就先结算）；测试、换图、开新游戏用。
func finish_hero_action() -> void:
	player.stop_action()
	_advance_hero(0.0)

func _capture_bug(bug_point: String) -> void:
	var caught = _command("capture",{"point_id":bug_point})
	if caught.get("ok",false):
		var info = caught.result.get("capture",{})
		tell((Loc.t("ui.capture.caught_cage" if not state.get("insect_cage",{}).is_empty() else "ui.capture.caught_box", {"bug": _insect_name(str(caught.get("result",{}).get("insect_id",caught.get("insect_id","")))), "key": binds.key_only("insects")})) if info.get("caught",false) else Loc.t("ui.capture.escaped"),false)

func act(tile: Vector2i) -> Dictionary:
	if is_paused(): return {"ok":false,"error":"paused"}
	if (tool==0 or tool==1) and area!=World.FARM:
		var big_id = World.big_at(area,Vector2(tile)*TILE+Vector2(TILE/2.0,TILE/2.0),state.get("big_cleared",[]))
		if big_id!="": return _hit_big(big_id,["axe","pickaxe"][tool])
	if tool>=0 and tool<3 and _debris_key(tile)!="": return _hit_debris(_debris_key(tile),["axe","pickaxe","hoe"][tool])
	# 摆在地上的设备用斧头、镐子敲一下就收回背包（2026-11-14 交互照星露谷，用户定）；正在加工、里面有东西的照旧不让收（会话报原因）。走近按互动键的面板照旧。
	var mplot := Map.machine_plot_id(area,tile)
	if (tool==0 or tool==1) and mplot!="" and not _machine_at(mplot).is_empty() and _within_reach(tile):
		var took = _command("machine_take",{"plot_id":mplot})
		if took.get("ok",false): tell(Loc.t("ui.use.machine_taken"))
		return took
	if tool<0 and held_id==SICKLE: return _sickle(tile)
	if tool<0 and area!=World.FARM and Map.seed_species(held_id)!="": return _wild_plant()
	# 农场空地上种树（2026-11-15 照星露谷）：拿着野树种子或果树苗对着面前那一格
	if tool<0 and area==World.FARM and Map.seed_species(held_id)!="": return _plant_tree_here(tile,"wild")
	if tool<0 and area==World.FARM and _fruit_species(str(held_id))!="": return _plant_tree_here(tile,"fruit")
	if tool<0 and area==World.FARM and MapDefs.is_path_item(str(held_id)): return _pave_here(tile,str(held_id))
	if tool<0 and area in [World.FARM, "greenhouse"] and Config.machines().has(str(held_id)): return _place_held_machine(tile,str(held_id))
	if tool<0: return _use_held()
	# 拿水壶对着水（池塘、河、湖）左键补满（照星露谷，用户 2026-11-09；原来在池塘窗口点）；家门口的水井、雨水桶也行（2026-11-11）
	var barrel = area in [World.FARM, "greenhouse"] and mplot!="" and Config.EQUIPMENT_EFFECTS.get(str(_machine_at(mplot).get("device","")),{}).get("refill",false)
	if tool==3 and (barrel or World.water_kind_at(area,Map.tile_center(tile))!="" or (area==World.FARM and Map.well_tile(tile) and Map.near_well(player.position))):
		if _quantity("water")>=int(state.get("water_capacity",20)):
			tell(Loc.t("ui.use.water_full"))
			return {"ok":false,"error":"water_full"}
		# _command 的 Audio.on_command 只在成功时播放补水音效。
		return _command("refill")
	var burnt = _burnt_target(tile)
	if not burnt.is_empty():
		if tool!=0:
			tell(Loc.t("ui.use.burnt_needs_axe"))
			return {"ok":false,"error":"wrong_tool"}
		var chopped = _command("burnt_chop",{"tree_key":burnt})
		if chopped.get("ok",false) and chopped.result.burnt.cleared: tell(Loc.t("ui.use.burnt_cleared"))
		return chopped
	# 面前那一格的野树（农场上种的不管长到哪段；野外的冒芽、小苗、小树）：照总表各段的规则除掉（2026-11-15 照星露谷）
	var young_tree = _tree_key_at(tile)
	if young_tree!="": return _chop_tree_key(young_tree,tile)
	var wild = _wild_target()
	if not wild.is_empty():
		if tool!=0:
			tell(Loc.t("ui.use.tree_needs_axe"))
			return {"ok":false,"error":"wrong_tool"}
		var cut = _command("wild_chop",{"tree_key":wild})
		if cut.get("ok",false) and cut.result.wild.felled: tell(Loc.t("ui.use.tree_stump" if cut.result.wild.state=="stump" else "ui.use.stump_cleared"))
		return cut
	if area=="greenhouse" and not Map.greenhouse_tile(tile):
		tell(Loc.t("ui.use.not_seedbed"))
		return {"ok":false,"error":"wrong_area"}
	if area!=World.FARM and area!="greenhouse":
		tell(Loc.t("ui.use.wrong_area"))
		return {"ok":false,"error":"wrong_area"}
	if area==World.FARM and Map.greenhouse_tile(tile):
		tell(Loc.t("ui.use.greenhouse_inside"))
		return {"ok":false,"error":"greenhouse_inside_required"}
	if not _within_reach(tile):
		tell(Loc.t("ui.use.too_far"))
		return {"ok":false,"error":"out_of_reach"}
	# 果树（六个默认果树位和种在别的格的，2026-11-15）：斧头砍；刚种下的树苗斧头、锄头一下挖起、还回树苗（照星露谷，总表 fruit_tree.dig_up）
	var fruit = _fruit_tree_at(tile)
	if not fruit.is_empty():
		var young = float(fruit.get("growth",0)) < ceil(float(WorldObjects.fruit_tree().dig_before)*float(fruit.get("growth_days",28)))
		if tool==0 or (tool==2 and young):
			var chopped = _command("tree_chop",{"tree_id":str(fruit.id)} if tool==0 else {"tree_id":str(fruit.id),"tool_id":"hoe"})
			if chopped.get("ok",false) and chopped.get("result",{}).get("tree_chop",{}).get("dug_up",false): tell(Loc.t("ui.use.fruit_tree_dug_up",{"tree":str(fruit.get("name",Loc.t("ui.use.fruit_tree_name")))}))
			elif chopped.get("ok",false) and chopped.get("result",{}).get("tree_chop",{}).get("removed",false): tell(Loc.t("ui.use.fruit_tree_chopped",{"tree":str(fruit.get("name",Loc.t("ui.use.fruit_tree_name")))}))
			return chopped
		tell(Loc.t("ui.use.orchard_hint"))
		return {"ok":false,"error":"wrong_tool"}
	# 果树砍倒留的树桩（2026-11-15）：斧头再砍掉
	if state.get("fruit_stumps",{}).has(Map.fruit_plot_at(tile)):
		if tool==0: return _command("clear_obstacle",{"plot_id":Map.plot_id(tile),"tool_id":"axe"})
		tell(Loc.t("ui.use.obstacle_tool",{"obstacle":WorldObjects.name_of("tree_stump"),"tool":Loc.t("ui.tool.axe")}))
		return {"ok":false,"error":"wrong_tool"}
	var obstacle = Map.obstacle_at(tile,cleared)
	if not obstacle.is_empty():
		var tool_id = ["axe","pickaxe","hoe"][tool] if tool>=0 and tool<3 else ""
		if tool_id.is_empty() or not Map.tool_fits(obstacle,tool_id):
			var need = Map.OBSTACLES[obstacle].tool
			# 要的那把工具现在的等级也砍不动：直接说要升到几级（2026-11-16 走查：原来说“要用斧头”，可开局的斧头也砍不动大树桩）
			var hard := int(Map.OBSTACLES[obstacle].get("min_level",0))
			if need in ["axe","pickaxe"] and int(state.get("tool_levels",{}).get(need,0))<hard:
				var weak_text = Loc.t("ui.use.obstacle_tool_level",{"obstacle":Map.OBSTACLES[obstacle].name,"tool":Loc.t("ui.tool."+need),"level":Loc.t("ui.tool.tier."+str(hard))})
				if tool_id==need: return {"ok":false,"error":"tool_too_weak","weak_text":weak_text,"weak_target":_impact_target("clear_obstacle",{"plot_id":Map.plot_id(tile)})}
				tell(weak_text)
				return {"ok":false,"error":"wrong_tool"}
			tell(Loc.t("ui.use.obstacle_tool",{"obstacle":Map.OBSTACLES[obstacle].name,"tool":Loc.t("ui.tool.axe" if need=="axe" else "ui.tool.pickaxe" if need=="pickaxe" else "ui.tool.scythe" if need=="tool_05_1" else "ui.tool.any")}))
			return {"ok":false,"error":"wrong_tool"}
		# 大树桩、大倒木要升过级的斧头（2026-11-14 照星露谷）
		var need_lv := int(Map.OBSTACLES[obstacle].get("min_level",0))
		if int(state.get("tool_levels",{}).get(tool_id,0)) < need_lv:
			return {"ok":false,"error":"tool_too_weak","weak_text":Loc.t("ui.use.obstacle_tool_level",{"obstacle":Map.OBSTACLES[obstacle].name,"tool":Loc.t("ui.tool."+tool_id),"level":Loc.t("ui.tool.tier."+str(need_lv))}),
				"weak_target":_impact_target("clear_obstacle",{"plot_id":Map.plot_id(tile)})}
		return _command("clear_obstacle",{"plot_id":Map.plot_id(tile),"tool_id":tool_id})
	if tool in [0,1]:
		if tool==1 and plots.has(Map.plot_id(tile)):
			return _command("restore_soil",{"plot_id":Map.plot_id(tile)})
		if tool==1 and area==World.FARM and _has_paved_floor(tile):
			var unpaved = _command("unpave",{"plot_id":Map.plot_id(tile)})
			if unpaved.get("ok",false): _snd("item_pickup")
			return unpaved
		tell(Loc.t("ui.use.nothing_to_clear"))
		return {"ok":false,"error":"no_obstacle"}
	if not Map.cultivable(tile,cleared) or (Map.reserved(tile) and not plots.has(Map.plot_id(tile))):
		tell(Loc.t("ui.use.not_farmable"))
		return {"ok":false,"error":"not_cultivable"}
	var args = {"plot_id":Map.plot_id(tile)}
	if tool==5:
		var fertilizer = _owned_fertilizer()
		if fertilizer.is_empty():
			tell(Loc.t("ui.use.fertilizer_used_up" if not selected_fertilizer.is_empty() else "ui.use.no_fertilizer"))
			return {"ok":false,"error":"no_fertilizer"}
		args.fertilizer_id = fertilizer
		return _command("fertilize",args)
	var action = "till" if tool==2 else "water" if tool==3 else "sow"
	if action=="sow": args.crop_id=selected_crop
	var result = _command(action,args)
	# 档案 §11 升级后打一片：2026-11-12 起改成按住蓄力（用户要星露谷手感），范围由蓄力档定（_charge_area / Config.charge_tiles），
	# 不按住就只打一格。
	return result

func context_action() -> void:
	if is_paused() or player.action!="": return
	if mouse_target:
		if not decor_hold.is_empty():
			_decor_drop()
			return
		# 点击重新查，不能执行上一次悬停留下的旧目标；远处沿用面前格回退。
		var point = _mouse_world() if _within_reach(target_tile()) else Map.tile_center(_front_tile())
		var choice = CursorHint.pick(self,point)
		if not choice.is_empty(): choice.run.call()
		_clear_hover()
		return
	if not _errand_hand_in().is_empty():
		_finish_errand()
		return
	var errand: Dictionary = state.get("errand", {})
	if errand.has("find") and not errand.found and not errand.done and str(errand.find.area)==area and player.position.distance_to(Vector2(float(errand.find.x),float(errand.find.y)))<=30.0:
		_search_errand()
		return
	if area=="temple_honden" and session.near_fusion_altar():
		show_fusion("")
		return
	if area=="home" or area==HOME_UPSTAIRS:
		if not decor_hold.is_empty():
			_decor_drop()
			return
		# 对着没人坐的座位：坐下；对着床：躺下（2026-11-12 座位）
		var home_seat = _seat_target()
		if not home_seat.is_empty() and session.who_sits(str(home_seat.id))=="":
			if str(home_seat.pose)=="lie": _lie_down(home_seat)
			else: _sit_on(home_seat)
			return
		# 站在墙上的电视下面按 E 看天气预报（2026-11-08）；灶台旁做料理、床边睡觉（2026-11-09，不再走家门口菜单）；别处布置家里。
		match _home_spot():
			"tv": _tv_use("tv")
			"switch": _switch_use(home_switch_key)
			"stove": show_cooking()
			"bed": request_sleep()
			"shelf": show_naturalist()  # 书架上是博物笔记（档案 §17，2026-11-11 从家门口菜单挪来）
			"storage": show_home_storage()
			"workbench": show_menu("craft")
			"insect_box": show_insect_box(home_box_id)
			"seed_bag": _command("seed_bag_open")
			"drawer": _open_drawer()
			"altar": tell(Loc.t("ui.home.altar_look"))
			_: show_decor()
		return
	var tile = target_tile()
	var plot = plots.get(Map.plot_id(tile),{}) if area==World.FARM or (area=="greenhouse" and Map.greenhouse_tile(tile)) else {}
	if _within_reach(tile) and not plot.is_empty():
		if plot.get("stage")=="harvest":
			if session.is_grain_crop(str(plot.get("crop",""))) and held_id!=SICKLE:
				tell(Loc.t("ui.harvest.scythe_hint"))
				return
			# 手收作物也分帧（2026-11-15，同锄地、浇水）：这一帧只换田块，其余界面数据、提示、飘字后面几帧补上。
			_split_next = true
			_command("harvest",{"plot_id":plot.id})
			_split_next = false
			return
		if plot.get("withered",false):
			_command("clear_withered",{"plot_id":plot.id})
			return
	# 对着没人坐的座位（村民家、店里的椅子，长椅）：坐下；有人坐着照常往下（和那个人说话）（2026-11-12 座位）
	var seat = _seat_target()
	if not seat.is_empty() and session.who_sits(str(seat.id))=="":
		if str(seat.pose)=="lie": _lie_down(seat)
		else: _sit_on(seat)
		return
	# 店的柜台、摊前（2026-11-07）：站在柜台前、摊前按 E 先开店（店主在柜台、摊子后面，和店主说话在店的窗口里）。
	var counter = _nearby_site()
	if counter!="" and counter!="shipping_bin":
		show_shop(counter)
		return
	# 节日会场正中（主持人站的地方，2026-11-07）：按 E 先开节日窗口；全村的人都围在会场，离开正中一点就是和人说话。
	var fest_now = session.festival_status()
	if not fest_now.is_empty() and area==str(fest_now.get("area","")) and player.position.distance_to(Vector2(float(fest_now.center[0]),float(fest_now.center[1])))<=40.0:
		show_festival()
		return
	var npc = _nearby_npc()
	if not npc.is_empty():
		show_npc(npc)
		return
	# 节日小游戏的点（2026-11-07）：盖章点、百鬼夜行的灯。
	var fest_point = _festival_point_near()
	if not fest_point.is_empty():
		_festival_point_action(str(fest_point.game),str(fest_point.id))
		return
	# 超自然虫（2026-11-13）：在它的地方条件都对上时按互动键，它现身，用网罩住（只有一只，捉到后不再出现）。
	if not session.spirit_ready().is_empty():
		var called = _command("spirit_call",{})
		if called.get("ok",false): tell(Loc.t("ui.capture.spirit_caught", {"name": str(called.get("result",{}).get("spirit",{}).get("name",""))}))
		return
	# 博物馆（2026-11-13）：服务台前找佐伯史郎，展柜前打开这个厅的捐赠窗口。
	var museum_spot = MuseumView.spot_near(self,area,player.position)
	if museum_spot=="desk":
		MuseumView.show_desk(self)
		return
	if museum_spot!="":
		MuseumView.show_hall(self,museum_spot)
		return
	# 宝物殿陈列（2026-11-12）：在宝物殿的台座前按 E。
	if area==MainStory.TREASURY_AREA and player.position.distance_to(session.treasury_spot())<=MainStory.REACH:
		show_treasury()
		return
	if _fortune_near():
		show_fortune()
		return
	if _tower_board_near():
		show_tower_board()
		return
	# 主线（2026-11-07）：惊蛰宫废墟前的木牌、各图能查看的石刻旧记和笔记。
	var board = MainStory.board_near(area,player.position)
	if board!="":
		show_ruin(board)
		return
	var lore = MainStory.lore_near(area,player.position)
	if lore!="":
		_read_lore(lore)
		return
	var dig = _grandpa_dig_near()
	if dig!="":
		_command("grandpa_dig",{"page_id":dig})
		return
	var dock = World.boat_end(area,player.position)
	if dock!="":
		_boat(dock)
		return
	# 挡路的关卡（2026-11-07）：没清开时在跟前按 E 看要交什么。
	var gate = World.gate_near(area,player.position)
	if gate!="" and not gate in state.get("gates",[]):
		show_gate(gate)
		return
	# 村民的屋子（2026-11-07）：在门口按 E 进屋；锁门时间各家不同，锁着就进不去。
	var door = World.tile_door_at(area,player.position)
	if not door.is_empty():
		_enter_door(door)
		return
	# 门后还没有屋子的门（空屋、果仓、畜舍、干草棚；2026-11-11 主管定：先提示锁着，不做室内）。
	# 2026-11-14 提示走文本表；三栋空屋是原件写的迁入者预留空屋，另有一句（World.LOCKED_DOORS）
	var shut_door = World.tile_shut_door_at(area,player.position)
	if not shut_door.is_empty():
		tell(Loc.t(World.shut_door_hint(area,shut_door)))
		return
	var bug_point = _nearby_capture()
	if not bug_point.is_empty():
		# 朝虫挥网，网落下那一帧才捉（2026-11-10 主角干活动作）
		var d = Map.capture_spot(bug_point)+_roam_offset(bug_point)-player.position
		if d.length()>=2.0: player.facing = Vector2(signf(d.x),0) if absf(d.x)>absf(d.y) else Vector2(0,signf(d.y))
		_hero_play("net",_capture_bug.bind(bug_point))
		return
	if _near_order_board():
		show_season_order()
		return
	var machine = _machine_target()
	if not machine.is_empty():
		# 农场上摆的灯、火把、篝火（2026-11-16）：按互动键直接开关；收回照旧用斧头、镐子敲
		if FurnitureSwitch.saved(str(_machine_at(machine).get("device",""))): _switch_use("m:"+machine)
		else: show_machine(machine)
		return
	# 落叶堆、朽木、树洞进近景慢慢翻（用户 2026-11-09）；浅滩直接摸。
	var leaves = _nearby_leaves()
	if not leaves.is_empty():
		investigate("leaves",leaves)
		return
	var spot = _nearby_spot()
	if not spot.is_empty():
		if str(spot.kind)=="shallow":
			var felt = _command("shallow_search",{"spot_id":str(spot.id)})
			if felt.get("ok",false):
				var sres = felt.get("result",{})
				if sres.has("found_insect"): tell(Loc.t("ui.capture.water_insect", {"bug": _insect_name(str(sres.get("insect_id","")))}),false)
				elif not sres.get("items",[]).is_empty(): tell(Loc.t("ui.capture.water_item", {"item": _item_name(str(sres.items[0].id))}))
				else: tell(Loc.t("ui.capture.water_empty"))
		else:
			investigate(str(spot.kind),str(spot.id))
		return
	var lamp = _nearby_lamp()
	if not lamp.is_empty():
		_use_lamp(lamp)
		return
	var honeyed = _nearby_honey_tree()
	if not honeyed.is_empty() and honeyed.get("ready",false):
		var visited = _command("honey_collect",{"tree_key":str(honeyed.key)})
		if visited.get("ok",false):
			var hres = visited.get("result",{})
			tell(Loc.t("ui.honey.caught", {"bug": _insect_name(str(hres.get("insect_id","")))}) if hres.has("found_insect") else Loc.t("ui.honey.empty"),false)
		return
	# 诱捕（用户 2026-11-09）：发酵水果诱饵抹在树上，夜里去看。
	if honeyed.is_empty() and _quantity(session._lure_bait())>0:
		var tree_key = session.honey_tree_near(area,player.position)
		if tree_key!="":
			if _command("honey_apply",{"tree_key":tree_key}).get("ok",false): tell(Loc.t("ui.honey.applied"))
			return
	var trap = _nearby_trap()
	if not trap.is_empty():
		if not trap.get("ready",false):
			tell(Loc.t("ui.trap.not_ready"))
		else:
			var dug = _command("trap_collect",{"trap_id":str(trap.id)})
			if dug.get("ok",false):
				var tres = dug.get("result",{})
				tell(Loc.t("ui.trap.caught", {"bug": _insect_name(str(tres.get("insect_id","")))}) if tres.has("found_insect") else Loc.t("ui.trap.empty"),false)
		return
	var puddle = _nearby_puddle()
	if not puddle.is_empty():
		var scooped = _command("puddle_scoop",{"puddle_id":puddle})
		if scooped.get("ok",false):
			var pres = scooped.get("result",{})
			tell(Loc.t("ui.puddle.caught", {"bug": _insect_name(str(pres.get("insect_id","")))}) if pres.has("found_insect") else Loc.t("ui.puddle.empty"),false)
		return
	var stone = _nearby_stone()
	if not stone.is_empty():
		investigate("stone",stone)
		return
	var bush = _nearby_bush()
	if not bush.is_empty():
		investigate("bush",bush)
		return
	if pet_task.get("kind","")=="treasure" and player.position.distance_to(pet_task.at)<=Map.FORAGE_REACH:
		var dug = _command("pet_dig",{"treasure_id":str(pet_task.id)})
		if dug.get("ok",false):
			pet_task = {}
			tell(Loc.t("ui.dig.found", {"item": _item_name(str(dug.result.items[0].id))}))
		return
	var forage = _nearby_forage()
	if not forage.is_empty():
		var picked = _command("forage_gather",{"spot_id":forage})
		if picked.get("ok",false): tell(Loc.t("ui.forage.picked", {"item": _item_name(str(_forage_point_item(picked)))}))
		return
	var nook = _nearby_nook_chest()
	if nook!="":
		var opened = _command("nook_chest",{"id":nook})
		if opened.get("ok",false):
			var names = []
			for it in opened.get("result",{}).get("items",[]): names.append("%s ×%d" % [_item_name(str(it.id)),int(it.quantity)])
			tell(Loc.t("ui.nook_chest.opened", {"items": "、".join(names)}))
		return
	var shell = _nearby_hand_debris()
	if shell!="":
		var got = _hit_debris(shell,"hand")
		if got.get("ok",false) and not got.get("result",{}).get("items",[]).is_empty(): tell(Loc.t("ui.pickup.item", {"item": _item_name(str(got.result.items[0].id))}))
		return
	var wind = _nearby_wind()
	if not wind.is_empty():
		var blown = _command("wind_pick",{"drop_id":wind})
		if blown.get("ok",false): tell(Loc.t("ui.pickup.item", {"item": Loc.t("ui.pickup.branch_wood") if wind.contains("|branch|") else _item_name(str(blown.result.items[0].id))}))
		return
	var orchard = _nearby_orchard()
	if not orchard.is_empty():
		tap_orchard(orchard)
		return
	if (area==World.FARM and Map.near_pen(player.position)) or area in World.BARNS:
		show_pen()
		return
	if area==Map.TEMPLE_SITE.area and Map.near_temple(player.position):
		show_temple()
		return
	if area==Map.OLD_MINE_SITE.area and Map.near_old_mine(player.position):
		show_old_mine()
		return
	var site = _nearby_site()
	if site=="shipping_bin":
		show_shipping()
		return
	if site.begins_with("tower_"):
		show_tower(site)
		return
	if site!="":
		show_shop(site)
		return
	# 2026-11-11 主管定：去掉家门口的“家”菜单。信箱在邮筒旁看，宠物在宠物窝旁（或跟着的宠物面前）照料，门口按互动键直接进屋。
	if area==World.FARM and Map.near_mailbox(player.position):
		show_mailbox()
		return
	# 水井旁按互动键直接打满水壶，不用先换到水壶（2026-11-11）
	if area==World.FARM and Map.near_well(player.position) and _quantity("watering_can")>0:
		if _quantity("water")>=int(state.get("water_capacity",20)): tell(Loc.t("ui.use.water_full"))
		else: _command("refill")
		return
	if area==World.FARM and (Map.near_pet_bed(player.position) or _facing_pet()):
		show_pet()
		return
	if area==World.FARM and Map.near_home(player.position,cleared):
		_go_home()
	elif _machine_place_spot(target_tile())!="" and Config.machines().keys().any(func(id): return _quantity(id)>0):
		show_machine_place(_machine_place_spot(target_tile()))
	elif session.honey_tree_near(area,player.position)!="": _shake_tree(session.honey_tree_near(area,player.position))
	elif area in session.LAMP_AREAS and _quantity("lure_lamp")>0:
		if _command("lamp_place",{}).get("ok",false): tell(Loc.t("ui.lamp.placed"))
	elif area!=World.FARM and _quantity(session._trap_cup())>0 and session._trap_bait()!="":
		if _command("trap_place",{}).get("ok",false): tell(Loc.t("ui.trap.placed"))
	elif _pet_follows() and int(state.livestock.pet.affection)>=600: show_pet_pack()
	# 什么都没对着：不弹提示、不做事（2026-11-16 用户：“对着空气按右键是没有反应的，除非面对的是一个可以互动的东西”）

func _shake_tree(key: String) -> void:
	var shaken = _command("tree_shake",{"tree_key":key})
	if not shaken.get("ok",false): return
	var res = shaken.get("result",{})
	if res.has("found_insect"): tell(Loc.t("ui.tree.shake_caught", {"bug": _insect_name(str(res.get("insect_id","")))}),false)
	elif res.has("escaped"): tell(Loc.t("ui.tree.shake_escaped"))
	else: tell(Loc.t("ui.tree.shake_empty"))

func request_restore(tile: Vector2i) -> void:
	if is_paused() or not _within_reach(tile): return
	var plot = plots.get(Map.plot_id(tile),{})
	if plot.is_empty() or not plot.get("cultivated",false) or not str(plot.get("crop","")).is_empty():
		tell(Loc.t("ui.plot.restore_empty_only"))
		return
	var id = str(plot.id)
	_confirm(Loc.t("ui.plot.restore_title"),Loc.t("ui.plot.restore_desc"),func(): _close_modal(); _command("restore_soil",{"plot_id":id}),_close_modal)

## 声音（2026-11-08，ui/audio/audio_manager.gd，自动加载在 /root/Audio；单跑测试脚本时可能没有，那就不响）。
var audio_tick := 0.0
var audio_festival := false
var audio_festival_area := ""  # 这一时段的节日会场（festival_status 的 area），在会场里才换节日曲
var audio_festival_areas: Array = []  # 这一时段有村民的所有图（节日专用地图，2026-11-09），这些图也放节日曲
var audio_festival_id := ""  # 按节日挑专属曲子
func _audio() -> Node: return get_node_or_null("/root/Audio")

func _snd(id: String, db: float = 0.0) -> void:
	var a = _audio()
	if a != null: a.sfx(id,db)

## 用手捡、采的这些动作成功后弯腰捡一下（2026-11-17，照星露谷：地上掉落物走近自动吸过来不弯腰，只有手动拾取、采集、收作物时弯）。
const PICKUP_BEND := ["forage_gather", "wind_pick", "harvest", "animal_collect", "honey_collect"]
func _audio_command(action: String, result: Dictionary, args: Dictionary = {}) -> void:
	if result.get("ok",false) and player!=null and (action in PICKUP_BEND or (action=="debris_hit" and str(args.get("tool_id",""))=="hand")):
		player.play_pickup()
		var got = result.get("result",{}).get("items",[]) if result.get("result",{}) is Dictionary else []
		if got is Array and not got.is_empty() and got[0] is Dictionary:
			get_tree().create_timer(0.12).timeout.connect(_pick_flash.bind(str(got[0].get("id",""))))  # 弯到最低点那一下东西进包
	var a = _audio()
	if a == null: return
	a.on_command(action,result,args)
	if action=="sleep" and result.get("ok",false): get_tree().create_timer(2.8).timeout.connect(_play_morning)

func _care_animal(id: String, species: String) -> void:
	_close_modal()
	if _command("animal_care",{"animal_id":id}).get("ok",false):
		_animal_voice(species)
		_reopen_pen()

## 照料、收集一只后畜栏窗口接着开着（2026-11-11 农牧检查：原来每点一只就关窗，8 只动物一天要开关 16 次）；
## 命令弹出了别的窗口（剧情、信件等）就不抢。
func _pen_collect(id: String) -> void:
	_close_modal()
	if _command("animal_collect",{"animal_id":id}).get("ok",false): _reopen_pen()

func _reopen_pen() -> void:
	if not is_instance_valid(modal): show_pen()

## 照料、领养宠物时猫喵一声、狗汪一声（2026-11-09）。
func _pet_voice() -> void:
	var a = _audio()
	var kind = str(state.get("livestock",{}).get("pet",{}).get("kind",""))
	if a == null or not kind in ["cat","dog"]: return
	get_tree().create_timer(0.3).timeout.connect(func(): if is_instance_valid(a): a.sfx("cat_meow" if kind=="cat" else "dog_bark",-3.0))

## 照料牲畜时按种类叫一声（2026-11-09；没有的种类只响“开心”那声）。
func _animal_voice(species: String) -> void:
	var a = _audio()
	if a == null: return
	if a.has_sfx(species): get_tree().create_timer(0.35).timeout.connect(func(): if is_instance_valid(a): a.sfx(species,-3.0))

## 大东西倒下、碎开时镜头轻轻一震（2026-11-09）：树倒、大石头和树桩碎开、矿洞里敲碎矿点。
## 砍、敲、割时被打的东西（2026-11-13，用户：砍树树晃掉叶、最后一下朝背离人的方向慢慢倒下扬尘，再变树桩；
## 敲石头抖、飞石屑火星、碎了裂成几块散开；割草飞草屑）。命令前记下目标节点（结算后可能被同步删掉），命令后按结果放特效。
func _impact_target(action: String, args: Dictionary) -> Dictionary:
	if action=="tree_chop":  # 果树（2026-11-15）：砍倒后记录就没了，命令前记下这棵树
		for tree in state.get("trees",[]):
			if str(tree.get("id",""))==str(args.get("tree_id","")): return {"fruit":tree.duplicate(),"stage":"tree"}
		return {}
	if action=="wild_chop":
		var key = str(args.get("tree_key",""))
		var stage = str(state.get("wild",{}).get(key,{}).get("stage","tree"))
		var node = wild_marks.get(key) if stage=="stump" else _wild_sprites_of(key.get_slice("|",0)).get(int(key.get_slice("|",1)))
		return {"node":node,"stage":stage}
	if action=="clear_obstacle":
		var tile = Map.tile_from_id(str(args.get("plot_id","")))
		if farm_stump_props.has(tile): return {"node":farm_stump_props[tile],"stage":"tree_stump"}
		if fruit_stump_props.has(tile): return {"node":fruit_stump_props[tile],"stage":"tree_stump"}
		return {"node":obstacle_props.get(Map.obstacle_main(tile)),"stage":str(Map.obstacle_at(tile,cleared))}
	# 每天补的杂物（2026-11-15 打击感补上：原来打掉没有特效也没有声音）；用手捡的贝壳、漂流木不算
	if action=="big_hit":
		var bid = str(args.get("id",""))
		return {"node":big_nodes.get(bid),"stage":str(World.big_by_id(bid).get("kind",""))}
	if action=="debris_hit" and str(args.get("tool_id",""))!="hand":
		var key = str(args.get("key",""))
		return {"node":debris_nodes.get(key),"stage":str(state.get("debris",{}).get(key,{}).get("kind",""))}
	return {}

## 打中以后的反馈（2026-11-15 打击感，数值表 config/hit_feel.json 的 targets）：先按打的是什么、是不是最后一下交给 hit_feel
## （顿帧、震屏、回弹、材料层声音），再在被打的东西上出表里那一行的晃、闪白、碎屑、火星、落叶，最后一下倒下、裂开或被割开倒下。
func _impact_fx(action: String, result: Dictionary, target: Dictionary) -> void:
	if target.is_empty() or not result.get("ok",false) or action=="tree_chop": return  # 果树另由 _fruit_tree_feel 管
	var r = result.get("result",{})
	var stage = str(target.stage)
	var species = stage
	var done = false
	match action:
		"wild_chop":
			species = str(r.get("wild",{}).get("species",""))
			done = r.get("wild",{}).get("felled",false)
		"debris_hit": done = true
		"big_hit": done = r.get("big",{}).get("cleared",false)
		_: done = r.get("clearing",{}).get("cleared",false) or r.get("clearing",{}).get("stump",false)
	var kind = HitFeel.target_of(stage)
	if kind=="": return
	var facing = Vector2(_facing_step())
	if hit_feel==null: hit_feel = HitFeel.new(_audio(),settings)
	hit_feel.audio = _audio()
	hit_feel.hit(kind,done,facing)
	var node = target.get("node")
	if node==null or not is_instance_valid(node) or node.get_parent()==null: return
	var parent = node.get_parent()
	# 贴图、缩放、偏移：地图上的树是 Sprite2D（脚底是原点）；农场的杂物按 anchor 从脚底往上画、图缩成四分之一
	var tex: Texture2D = node.texture
	if tex==null: return
	# 地图里的树是居中显示的 Sprite2D（可能只取图的一块）：偏移换成图左上角相对脚底的位置（2026-11-15 修：原来倒下的树、落叶偏了半张图）
	var region = node.region_rect if node is Sprite2D and node.region_enabled else Rect2()
	var src_size = region.size if region.size!=Vector2.ZERO else tex.get_size()
	var sc = node.scale if node is Sprite2D else node.scale * 0.25
	var off = (node.offset-(src_size*0.5 if node.centered else Vector2.ZERO)) if node is Sprite2D else -node.anchor*4.0
	var size = src_size*sc
	# 脚底按图里看得见的底边算（有的树图换过画布，图底不在节点原点上）；倒下、裂开、割开仍按节点原点和偏移画
	var origin = node.position
	var foot = origin+off*sc+ImpactFx.base_of(tex,region)*sc
	var row = hit_feel.row(kind)
	var i = 1 if done else 0
	# 往哪边倒、碎屑往哪边多飞：背离主角
	var away = signf(foot.x-player.position.x) if absf(foot.x-player.position.x)>2.0 else (facing.x if facing.x!=0.0 else 1.0)
	ImpactFx.season=_art_season()
	var look = ImpactFx.leaf_look(species,_art_season())
	if not done:
		if float(row.get("flash",0.0))>0.0 and hit_feel.flash_on(): ImpactFx.flash(node,float(row.flash))
		var wob: Array = row.get("wobble",["none",0.0])
		ImpactFx.wobble(node,str(wob[0]),float(wob[1]))
	# 打中点（2026-11-15 返工，用户：敲的地方在树冠上）：离树根往上 hit_y 个单位（表里每类一个：树干下半截约 10、树桩 5、石头半腰、草贴地），
	# 不超过这张图高的 45%；树类往主角那边偏 2（斧头砍在朝人的那一面）。工具的冲击闪光也出在这里（_hit_feedback）。
	var lift = minf(size.y*0.45,float(row.get("hit_y",3.0)))
	var hit_at = foot+Vector2(-away*2.0 if kind in ["tree","stump","young"] else 0.0,-lift)
	_impact_hit = {"kind":kind,"at":hit_at,"frame":Engine.get_process_frames()}
	var chip: Array = row.get("chips",["wood",0,0])
	ImpactFx.chips(parent,hit_at,str(chip[0]),int(chip[1+i]),1.0,foot.y-hit_at.y,away)
	if row.has("sparks"): ImpactFx.chips(parent,hit_at,"spark",int(row.sparks[i]),1.0,0.0,away)
	if row.has("leaves") and not done:
		var canopy = Rect2(origin.x+off.x*sc.x+size.x*0.15,origin.y+off.y*sc.y+size.y*0.05,size.x*0.7,size.y*0.45)
		ImpactFx.leaves(parent,canopy,foot.y,look,int(row.leaves[0]))
	if not done: return
	if row.get("fell",false):
		# 断口按这种树当季树桩图的切口高度（2026-11-15 各树种树桩图到了，橡树桩高、枫树桩矮），倒下那截正好接在原地的树桩上
		var stump_species = species if Map.WILD_SPECIES.has(species) else (str(node.kind) if "kind" in node and FARM_TREE_ART.has(str(node.kind)) else "")
		ImpactFx.fell(parent,tex,origin,sc,off,away,look,region,hit_feel.landed,_stump_cut_px(stump_species) if stump_species!="" else -1.0)
	elif row.get("shatter",false): ImpactFx.shatter(parent,tex,foot,size,region,str(chip[0]),0)
	elif row.get("topple",false):
		ImpactFx.topple(parent,tex,origin,sc,off,away,region)
		if row.has("leaves"): ImpactFx.leaves(parent,Rect2(foot+Vector2(-size.x*0.3,-size.y*0.8),Vector2(size.x*0.6,size.y*0.5)),foot.y,look,int(row.leaves[1]))
	if row.has("dust"): ImpactFx.chips(parent,foot,"dust",int(row.dust[1]),size.x/20.0)

## 每帧把打击感的震屏、回弹交给镜头和主角（2026-11-15）：只在震着的时候写镜头偏移，不和别处的镜头动画（钓起冲一下）抢。
var hit_feel = null  # HitFeel，第一次打中东西时建
var _impact_hit := {}  # 刚才这一下打中的东西：{kind, at 打中点, frame}，_hit_feedback 拿来放闪光（2026-11-15）
var _hit_shaking := false
func _apply_hit_feel() -> void:
	if camera!=null and (hit_feel.impact>0.0 or _hit_shaking):
		camera.offset = hit_feel.shake_offset()
		_hit_shaking = hit_feel.impact>0.0
	var rc = hit_feel.recoil_offset()+hit_feel.bounce_offset()
	if rc!=player.recoil:
		player.recoil = rc
		player.queue_redraw()

## 矿洞里敲矿点（2026-11-15 打击感尾巴，mine_view.gd 敲成功后调）：走 hit_feel 表的 mine 行。
## 矿洞里镐子等级不够（2026-11-16）：走 hit_feel 表的 bounce（矿算硬的）。
func mine_bounce_feel() -> void:
	if hit_feel==null: hit_feel = HitFeel.new(_audio(),settings)
	hit_feel.audio = _audio()
	hit_feel.bounce("mine",Vector2.DOWN)

func mine_hit_feel(broken: bool) -> void:
	if hit_feel==null: hit_feel = HitFeel.new(_audio(),settings)
	hit_feel.audio = _audio()
	hit_feel.hit("mine",broken,Vector2.DOWN)

## 砍果树（2026-11-15 打击感尾巴）：走 hit_feel 表的 tree 行（顿帧、震屏、回弹、木头材料层声音、手柄震动），果树晃一下、
## 木屑从树干下半截飞出（同野树，表的 hit_y），工具只出冲击闪光；砍倒那一下和野树一样从树桩断口倒下（断口按这种果树树桩图的切口高度），
## 原地留这种果树的树桩（会话 fruit_stumps，_sync_fruit_stumps 画），要再用斧头砍掉。果树按图里的树根画（farm_creature_art.gd 的 draw_tree）。
func _fruit_tree_feel(action: String, result: Dictionary, target: Dictionary = {}) -> void:
	if action!="tree_chop" or not result.get("ok",false): return
	var r = result.get("result",{}).get("tree_chop",{})
	if hit_feel==null: hit_feel = HitFeel.new(_audio(),settings)
	hit_feel.audio = _audio()
	var removed = r.get("removed",false)
	var dug = r.get("dug_up",false)
	hit_feel.hit("tree",removed or dug,Vector2(_facing_step()))
	var fruit: Dictionary = target.get("fruit",{})
	var plot = str(fruit.get("plot",""))
	var foot = Map.orchard_center(plot)+Vector2(0,6) if plot!="" else Map.tile_center(_swing_tile())+Vector2(0,6)
	var away = signf(foot.x-player.position.x) if absf(foot.x-player.position.x)>2.0 else 1.0
	var parent = farm_root if farm_root!=null else player.get_parent()
	if parent==null: return
	var grown = float(fruit.get("growth",0))/float(maxi(1,int(fruit.get("growth_days",1)))) if not fruit.is_empty() else 1.0
	var tex: Texture2D = CreatureArt.tree_texture(str(fruit.get("species","")),grown,_art_season()) if not fruit.is_empty() else null
	var row = hit_feel.row("tree")
	var ratio := CreatureArt.tree_pixel_scale(tex,grown) if tex!=null else 0.25
	var lift = minf((tex.get_height()*ratio*0.45) if tex!=null else 10.0,float(row.get("hit_y",10.0)))
	var hit_at = foot+Vector2(-away*2.0,-lift)
	_impact_hit = {"kind":"tree","at":hit_at,"frame":Engine.get_process_frames()}
	ImpactFx.chips(parent,hit_at,"wood",8 if removed else 5,1.0,lift,away)
	var node = orchard_nodes.get(plot)
	if not removed:
		if node!=null and is_instance_valid(node): ImpactFx.wobble(node,"tree",1.0)
		return
	if tex==null or dug: return
	var root = MapObject.root_of(tex)
	var stump: Texture2D = CreatureArt.stump_texture(str(fruit.get("species","")))
	var cut := -1.0
	if stump!=null:
		var img = stump.get_image()
		if img!=null and not img.is_empty():
			var used: Rect2i = img.get_used_rect()
			cut = (MapObject.root_of(stump).y-used.position.y-maxf(4.0,used.size.y*0.15)) * Ruler.texture_scale(stump,"fruit_stump") / ratio
	ImpactFx.fell(parent,tex,foot,Vector2.ONE*ratio,-root,away,ImpactFx.leaf_look("tree",_art_season()),Rect2(),hit_feel.landed,cut)

## 别的大动静的镜头震动（打击感以外）：钓起。砍、敲、割野外和农场上的东西、砍果树、矿洞敲矿点 2026-11-15 起归 hit_feel。
func _impact_shake(action: String, result: Dictionary) -> void:
	if camera==null or not result.get("ok",false) or not settings.get_value("screen_shake"): return
	var r = result.get("result",{})
	var strength = 0.0
	if action=="fish_finish" and r.get("caught",false): strength = 2.0  # 钓起那一下（2026-11-14 钓鱼手感）
	if strength<=0.0: return
	var tween = create_tween()
	for i in 4:
		tween.tween_property(camera,"offset",Vector2(randf_range(-1,1),randf_range(-1,1))*strength*(1.0-i*0.22),0.04)
	tween.tween_property(camera,"offset",Vector2.ZERO,0.05)

## 换天的声音（2026-11-11）：昏倒、累倒“咚”一声，昨天有出货就在结算窗口亮出来时响金币（ui/audio/audio_manager.gd 的 on_day_end）。
func _audio_day_end(slept: bool) -> void:
	var a = _audio()
	if a != null: a.on_day_end(state.get("last_day_end",{}),slept)

## 好感升心（2026-11-11）：命令前后比一比各村民的心数，升了就放一段短乐句。
func _heart_counts() -> Dictionary:
	var out = {}
	for id in state.get("social",{}): out[id] = int(state.social[id].get("stars",0))
	return out

func _heart_sound(before: Dictionary) -> void:
	var a = _audio()
	if a == null or before.is_empty(): return
	for id in state.get("social",{}):
		if int(state.social[id].get("stars",0))>int(before.get(id,0)):
			a.jingle("heart_up")
			return

func _play_morning() -> void:
	var a = _audio()
	if a == null: return
	a.jingle("morning")
	# 信箱里有没拆的信：乐句后面再“咚”一声（2026-11-09）。
	if started and session.unread_letters()>0:
		get_tree().create_timer(2.2).timeout.connect(func(): if is_instance_valid(a): a.sfx("mail_arrive",-3.0))

## 拿到东西时头上飘一行“+数量 名字”（2026-11-09）：命令前后比一比背包，多出来的最多飘三行，一秒内升起淡出；只是表现。
func _bag_totals() -> Dictionary:
	var out = {}
	for slot in state.get("bag",{}).get("slots",[]):
		if slot is Dictionary and slot.has("id"): out[str(slot.id)] = int(out.get(str(slot.id),0))+int(slot.get("quantity",1))
	return out

func _float_gains(before: Dictionary) -> void:
	if player==null or emote_layer==null: return
	var shown = 0
	var after = _bag_totals()
	for id in after:
		var gain = int(after[id])-int(before.get(id,0))
		if gain<=0 or shown>=3: continue
		_float_text("+%d %s" % [gain,_item_name(id)],player.position+Vector2(0,-36-shown*11))
		shown += 1

func _float_text(text: String, at: Vector2) -> void:
	var node = Node2D.new()
	node.z_index = 5
	node.position = at
	node.draw.connect(func():
		var w = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x
		node.draw_string_outline(font,Vector2(-w/2,0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,8,3,TAG_OUTLINE)
		node.draw_string(font,Vector2(-w/2,0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color("fff2cc")))
	emote_layer.add_child(node)
	var tween = node.create_tween()
	tween.tween_property(node,"position:y",at.y-14.0,1.0).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node,"modulate:a",0.0,0.5).set_delay(0.5)
	tween.tween_callback(node.queue_free)

## 技能升级（2026-11-09）：每个命令做完比一比各技能等级，升了就放升级乐句、提示一句；到 5、10 级提醒去手账选天赋。
func _skill_levels() -> Dictionary:
	var out = {}
	for s in state.get("progression",{}).get("skills",[]): out[str(s.id)] = int(s.level)
	return out

## 体力上限涨了（用户 2026-11-13 定的体力成长：技能升级、修好惊蛰宫一处、第一次吃到滋补料理）弹一句，文字在文本表 ui.stamina.cap_up。
func _announce_stamina_cap(res: Dictionary) -> void:
	var cap: Dictionary = res.get("stamina_cap",{})
	if cap.is_empty(): return
	tell(Loc.t("ui.stamina.cap_up",{"gain":int(cap.gain),"max":int(cap.max)}))

func _announce_level_ups(before: Dictionary) -> void:
	if before.is_empty(): return
	for s in state.get("progression",{}).get("skills",[]):
		var level = int(s.level)
		if level<=int(before.get(str(s.id),level)): continue
		tell(Loc.t("ui.skill.level_up_talent" if level in [5,10] else "ui.skill.level_up", {"name": Loc.content(str(s.name)), "level": level}))
		_notes_write(notes_book.on_level_up(self,str(s.id),level))  # 学会的配方记进随手记
		_area_banner(Loc.t("ui.skill.level_up_banner", {"name": Loc.content(str(s.name)), "level": level}),Color("d8f0b0"))
		var a = _audio()
		if a != null: a.jingle("level_up")

## 深夜和体力提醒（2026-11-09）：过了半夜十二点、快两点各提醒一次；体力掉到两成以下提醒一次；每天重新算。
var _hint_day := -1
var _hint_flags := {}
func _late_hints() -> void:
	if not started or session.ledger==null or is_paused(): return
	var day = int(state.get("day",0))
	if day!=_hint_day:
		_hint_day = day
		_hint_flags = {}
	var minute = int(state.get("minute",360))
	var stamina = int(state.get("stamina",0))
	var most = maxi(1,int(state.get("max_stamina",100)))
	var say = ""
	if minute>=1500 and not _hint_flags.has("late"):
		_hint_flags["late"] = true
		_hint_flags["midnight"] = true
		say = Loc.t("ui.hint.late_2am")
	elif minute>=1440 and not _hint_flags.has("midnight"):
		_hint_flags["midnight"] = true
		say = Loc.t("ui.hint.late_midnight")
	elif stamina>0 and stamina*5<most and not _hint_flags.has("tired"):
		_hint_flags["tired"] = true
		say = Loc.t("ui.hint.low_stamina")
	if say=="": return
	tell(say)
	var a = _audio()
	if a != null: a.ui("ui_notify",-4.0)

## 首周引导（2026-11-10，路线图 M1-10，做法见 docs/gameplay/首周引导.md）：手账便签式小提示，屏幕下方偏上、不挡操作、不停时间，
## 约 10 秒后收起；看过的记在 settings.cfg，设置“提示与帮助”里能回看、关掉、重新显示。
## 手记里新记了几笔：记进存档；听说了想做的事提一句（随手记、做完的事不提，免得盖掉操作本身的提示）。
func _notes_write(marks: Array) -> void:
	var todos := []
	for m in marks:
		_guide_mark(str(m[0]),str(m[1]))
		if str(m[0])=="todo": todos.append(JournalNotes.todo_text(str(m[1])))
	# 直接写记下了什么（2026-11-16 走查）；同一刻记下几条就都念出来（原来只念第一条，鱼竿那条没出字）
	if not todos.is_empty(): tell(Loc.t("notes.ui.written_todo",{"what":"".join(todos)}))

func _guide_tick() -> void:
	if started and not is_paused(): _notes_write(notes_book.tick(self))
	_diary_tick()
	_shop_hint_tick()
	if not started or is_paused() or overview or _tips_held(): return
	# 虫子画风提醒还没答：便签先不出（提醒排在第一条便签前面，2026-11-12）
	if InsectLook.enabled and insect_look_due and not insect_look_asked and str(settings.get_value("insect_look"))=="" and DisplayServer.get_name()!="headless": return
	if modal_kind=="insect_look" and is_instance_valid(modal): return
	var before = guide.seen.keys()
	var id = guide.tick(self,elapsed)
	if id!="": _show_tip(id)
	for known in guide.seen:
		if not known in before and known!=id: _guide_mark("tip",known)  # 已经会了的也记进存档，下次读档不再判断

## 第一次碰到某个问题（背包满、工具不对、店主不在……）时在报错之外多说一句怎么办。
func _guide_problem(code: String) -> void:
	if not started or code=="": return
	var id = guide.problem_tip(self,code)
	if id=="": return
	if _tips_held():
		if not _tip_queue.has(id): _tip_queue.append(id)
	else: _show_tip(id)

## 钓鱼（抛竿到收竿）、斗虫、翻石头和矿洞近景、剧情和节日画面、开场动画、换天黑幕时便签不出：新的排队，
## 正在显示的先收起来、倒计时停住，结束后接着显示（2026-11-11 玩家体验：原来会压在小游戏上、挡住浮漂）。
var _tip_queue: Array = []
func _tips_held() -> bool:
	# 钓鱼便签（week_fishing）在抛竿、等咬钩时留着（这时正要看），进了拉鱼画面才收；别的便签钓鱼时都收
	# 钓鱼便签还没看过时也不收：人一到水边多半马上抛竿，便签来不及在抛竿前贴出（2026-11-16 改后重录：第一竿还是没赶上）
	var fishing_hold = (not fishing_id.is_empty() or is_instance_valid(bobber)) and (is_instance_valid(fishing_canvas) or (guide.current!="week_fishing" and (guide.seen.has("week_fishing") or not guide.enabled)))
	return fishing_hold or not battle_id.is_empty() or match_active or is_instance_valid(insect_box_view) or is_instance_valid(insect_detail) or is_instance_valid(investigate_view) \
		or _overlay_open() or is_instance_valid(opening_view) or (is_instance_valid(day_curtain) and not day_curtain.is_queued_for_deletion()) 		or (is_instance_valid(modal) and not modal.is_queued_for_deletion())  # 窗口开着：便签收起、倒计时停住，关了接着显示（2026-11-16 走查：原来在窗口后面照样倒计时，没看就过期）

func _guide_after_act(result) -> void:
	if result is Dictionary and not result.get("ok",true): _guide_problem(str(result.get("error","")))

## 记进这个存档（便签、随手记、想做的事各记一次；开新档重新教，2026-11-13 主管定）。
## 先攒着，等玩家下一次真做事（_command）时一起写进存档：界面自己不动账本（没做事时存档不变，测试也这么查）。
## 不走 _command 的刷新和音效。没来得及写就退出的，下次读档会再出一次，不要紧。
var _guide_pending: Array = []
func _guide_mark(kind: String, id: String) -> void:
	if not started or session==null: return
	if id=="*": _guide_pending = _guide_pending.filter(func(m): return m[0]!=kind)
	if not [kind,id] in _guide_pending: _guide_pending.append([kind,id])

func _guide_flush() -> void:
	if _guide_pending.is_empty() or not started or session==null: return
	var marks = _guide_pending
	_guide_pending = []
	for m in marks: session.command("guide_mark",{"kind":m[0],"id":m[1]})

## 惊蛰宫的签（2026-11-13 教程与引导，用户：别照搬星露谷的电视节目）：御岳惊蛰宫社务所左边摆护身符的窗口前，每天能抽一签（签架图 omikuji_rack 2026-11-15 摆上，见 _build 主线标记那段）。
## 一句吉凶、一句签诗（文本表 fortune.verse_*，村民会话润色），再加一句不直说的明天天气（fortune.weather.<天气>）。
## 同一天同一个存档抽到的都一样（按存档编号和天数算），不记存档；第一次抽记一笔随手记。
const FORTUNE_HOUSE := "house_社务所"
const FORTUNE_LUCK := ["great", "good", "middle", "small", "late"]
const FORTUNE_VERSES := 30
var _fortune_at := Vector2.INF
func _fortune_near() -> bool:
	if area!="misake" or not tile_maps.has("misake"): return false
	if _fortune_at==Vector2.INF:
		_fortune_at = Vector2(-99999,-99999)
		for o in tile_maps["misake"].get_node("摆设").get_children():
			if o is Sprite2D and o.texture!=null and str(o.texture.resource_path).get_file().get_basename()==FORTUNE_HOUSE:
				_fortune_at = o.position+Vector2(-o.texture.get_width()*o.scale.x*0.28,8)  # 左边摆护身符的窗口前（门口是进屋）
				break
	return player.position.distance_to(_fortune_at)<=30.0

func show_fortune() -> void:
	var day = int(state.get("day",1))
	var seed_text = "%s|%d" % [str(current_save),day]
	var h = seed_text.hash()
	var luck = FORTUNE_LUCK[posmod(h,FORTUNE_LUCK.size())]
	var verse = posmod(h/7,FORTUNE_VERSES)+1
	_new_modal(Loc.t("fortune.ui.title"),"","fortune",_close_modal)
	if is_instance_valid(modal_text): modal_text.visible = false
	# 2026-11-16 界面图形化：一张签纸，朱红圆章里写吉凶，中间签诗，下面明天的天气小图标
	CompanionView.fortune(self,Loc.t("fortune.luck."+luck),Loc.t("fortune.verse_"+str(verse)),Loc.t("fortune.weather."+str(state.get("forecast","sun"))),str(state.get("forecast","sun")))
	_notes_write(notes_book.mark_note(self,"fortune"))

## 奶奶的日记（2026-11-13 教程与引导）：每季第一天在家里，桌上翻开奶奶日记这一季的一页（这季种什么、哪些虫出来、山里能采什么、有什么节日）。
## 文字先是文本表占位 diary.draft.<季>（主线会话按祖父母线写好的文书 diary.<季> 优先，见 _diary_text）；每个存档每年每季一次，记成随手记 diary_<季>_<年>。
## 第 1 年春第 1 天（开档那天）早上不抢着弹：要开过种子袋、出过门，再回家时才翻开（2026-11-16 走查：原来一睁眼先弹日记，
## 出门前要过三个窗口加一张便签）；标题卡还放着时也不弹。别的季节、年份照旧。
var _diary_out := false
func _diary_tick() -> void:
	if not started: return
	var at_home = area in ["home",HOME_UPSTAIRS]
	if not at_home: _diary_out = true
	if is_paused() or is_instance_valid(modal) or is_instance_valid(title_card) or not at_home: return
	var cal: Dictionary = state.get("calendar",{})
	if int(cal.get("day",0))!=1: return
	if int(cal.get("year",1))==1 and str(cal.get("season","spring"))=="spring" and (not _diary_out or state.get("seed_bag",false)): return
	var id = "diary_%s_%d" % [str(cal.get("season","spring")),int(cal.get("year",1))]
	if notes_book.notes.has(id): return
	_notes_write(notes_book.mark_note(self,id))
	PopupView.open(self,Loc.t("diary.ui.title",{"season":Loc.t("diary.season."+str(cal.get("season","spring")))}),_diary_text(str(cal.get("season","spring"))),"diary",_close_modal)
	var calendar = PopupView.flow()
	calendar.add_child(PopupView.badge(self,"ur_ic_"+str(cal.get("season","spring")),modal_text.text,PopupView.date_code(int(state.day)),44.0))
	calendar.add_child(PopupView.badge(self,"icon_notes",modal_text.text,"",60.0))
	modal_body.add_child(calendar)

## 斗虫塔门口的告示木牌（2026-11-13 教程与引导“公告”：擂台赛这类定期活动走过去读到，不弹窗）。
## 图借商店街现成的告示板 notice_board_h118（画面不写字，内容走文本表 board.tower.*，时间按 dojo_config.gd 的常量拼）；
## 位置在塔的西侧（2026-11-22 返工：原来在塔门右前方，挡住了塔），只是摆设、不挡路。
const TOWER_BOARD := {"area": "shop_street", "cell": Vector2i(18, 46), "art": "res://assets/map_village_c/spring/notice_board_h118.png"}
func _place_tower_board(map: Node) -> void:
	if not ResourceLoader.exists(TOWER_BOARD.art): return
	var tex: Texture2D = load(TOWER_BOARD.art)
	var board = Sprite2D.new()
	board.name = "动静_斗虫塔告示"
	board.texture = tex
	board.centered = false
	board.scale = Vector2.ONE * Ruler.texture_scale(tex,"board")
	board.offset = Vector2(-tex.get_width()/2.0,-tex.get_height())
	board.position = _tower_board_foot()
	map.get_node("摆设").add_child(board)

## 广场委托告示板（2026-11-16 用户试玩：原来的小牌子像路边装饰）：板子画在商店街地图的摆设层里（build_map_art.gd 的“告示板”），
## 有没接的委托、手上委托还没满 3 张时换成钉满新便签的那张图，板子头顶浮一个便签小图标（不写字），都接完就换回平常的样子。
const ORDER_BOARD_ART := "res://assets/map_village_c/spring/notice_board_big_h248.png"
const ORDER_BOARD_NEW_ART := "res://assets/map_village_c/spring/notice_board_big_new_h248.png"
const ORDER_BOARD_ICON_ART := "res://assets/map_village_c/spring/notice_board_note_icon_h48.png"
var order_board_sprite: Sprite2D
var order_board_icon: Sprite2D
func _hook_order_board(map: Node) -> void:
	for n in map.get_node("摆设").get_children():
		if n is Sprite2D and n.texture != null and n.texture.resource_path == ORDER_BOARD_ART: order_board_sprite = n
	if order_board_sprite == null or not ResourceLoader.exists(ORDER_BOARD_ICON_ART): return
	order_board_sprite.set_meta("base_texture", order_board_sprite.texture)
	if ResourceLoader.exists(ORDER_BOARD_NEW_ART): order_board_sprite.set_meta("new_texture", load(ORDER_BOARD_NEW_ART))
	order_board_icon = Sprite2D.new()
	order_board_icon.name = "新委托"
	order_board_icon.texture = load(ORDER_BOARD_ICON_ART)
	order_board_icon.visible = false
	# 挂在板子底下（板子缩 0.25，图标按源像素画，世界大小同样是像素÷4）：板顶再往上半格。
	order_board_icon.position = Vector2(order_board_sprite.offset.x + order_board_sprite.texture.get_width() / 2.0, order_board_sprite.offset.y - 40)
	order_board_sprite.add_child(order_board_icon)

const VILLAGE_SIGN_ART := "res://assets/map_village_c/spring/village_gate_sign_h247.png"

## 终点站村口大牌坊（2026-11-19）：牌面图是空白的。中文版把毛笔书法的“流萤村”图（village_sign_name_zh.png，透明底，只放在牌面正中、四边留白）贴在牌面上；
## 别的语言按文本键 world.village_sign 用标题字体叠字（小一号，同样居中留边），文字走文本表，换语言换字。
## 牌面在图里约 x 52~332、y 103~187（图 384×247，节点缩 0.25，子节点按源像素算），牌面中心 (192, 145)。
const VILLAGE_SIGN_NAME_ART := "res://assets/map_village_c/spring/village_sign_name_zh.png"

func _hook_village_sign(map: Node) -> void:
	for n in map.get_node("摆设").get_children():
		if not (n is Sprite2D and n.texture != null and n.texture.resource_path == VILLAGE_SIGN_ART): continue
		var centre: Vector2 = n.offset + Vector2(192, 145)
		if Loc.language == "zh" and ResourceLoader.exists(VILLAGE_SIGN_NAME_ART):
			var sp := Sprite2D.new()
			sp.name = "村名"
			sp.texture = load(VILLAGE_SIGN_NAME_ART)
			sp.scale = Vector2(0.5, 0.5)  # 图是两倍分辨率：336 宽画成 168，约占牌面五成多，四边留白
			sp.position = centre
			n.add_child(sp)
			return
		var l := Label.new()
		l.name = "村名"
		l.text = Loc.t("world.village_sign")
		l.add_theme_font_override("font", UiSkin.title_font())
		l.add_theme_font_size_override("font_size", 40)
		l.add_theme_color_override("font_color", Color("3a2210"))
		l.add_theme_color_override("font_outline_color", Color("f2d79a"))
		l.add_theme_constant_override("outline_size", 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size = Vector2(200, 56)
		l.position = centre - l.size / 2.0
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.add_child(l)
		return

func order_board_has_new() -> bool:
	if not started or BoardView._active_commissions(self).size() >= 3: return false
	for request in state.get("board", []):
		if not request.get("taken", false): return true
	return false

func _order_board_tick() -> void:
	if not is_instance_valid(order_board_sprite) or area != Map.ORDER_BOARD.area: return
	var fresh := order_board_has_new()
	var tex = order_board_sprite.get_meta("new_texture" if fresh and order_board_sprite.has_meta("new_texture") else "base_texture")
	if order_board_sprite.texture != tex:
		order_board_sprite.texture = tex
		order_board_sprite.fit_fixture()
	order_board_icon.visible = fresh
	if fresh: order_board_icon.position.y = order_board_sprite.offset.y - 40 + sin(elapsed * 3.0) * 6.0

func _tower_board_foot() -> Vector2:
	return (Vector2(TOWER_BOARD.cell)+Vector2(0.5,1.0))*16.0-Vector2(0,1)

func _tower_board_near() -> bool:
	return area==TOWER_BOARD.area and player.position.distance_to(_tower_board_foot()+Vector2(0,6))<=22.0

func show_tower_board() -> void:
	var DojoCfg = load("res://runtime/dojo_config.gd")
	var hm = func(m: int) -> String: return "%d:%02d" % [m/60,m%60]
	var text = Loc.t("board.tower.text",{"open":hm.call(DojoCfg.OPEN_MINUTE),"close":hm.call(DojoCfg.CLOSE_MINUTE),
		"closed":str(Config.WEEKDAY_NAMES[DojoCfg.CLOSED_WEEKDAY]),
		"arena_day":str(Config.WEEKDAY_NAMES[DojoCfg.ARENA_WEEKDAY]),
		"arena_open":hm.call(DojoCfg.ARENA_OPEN),"arena_close":hm.call(DojoCfg.ARENA_CLOSE),"tier":DojoCfg.ARENA_MIN_TIER})
	PopupView.open(self,Loc.t("board.tower.title"),"","board",_close_modal)
	modal_body.add_child(PopupView.badge(self,load(str(TOWER_BOARD.art)),text,"",64.0))
	modal_body.add_child(PopupView.badge(self,PopupView.ClockArt,text,"%s – %s" % [hm.call(DojoCfg.OPEN_MINUTE),hm.call(DojoCfg.CLOSE_MINUTE)]))
	modal_body.add_child(PopupView.badge(self,PopupView.DuelArt,text,"%s – %s" % [hm.call(DojoCfg.ARENA_OPEN),hm.call(DojoCfg.ARENA_CLOSE)]))
	_notes_write(notes_book.mark_note(self,"tower_board"))

## 奶奶日记那一页的字：主线会话写好的文书（MainStory.LORE 的 diary.<季>）优先，没有就用文本表占位 diary.draft.<季>。
func _diary_text(season: String) -> String:
	if session!=null and session.has_method("main_story_status"):
		for row in session.main_story_status().get("lore",[]):
			if str(row.get("id",""))=="diary."+season and str(row.get("text",""))!="": return str(row.text)
	return Loc.t("diary.draft."+season)

## 读档、开新档后按存档里记的恢复便签看过哪些、手记里的随手记和想做的事。
var notes_book = JournalNotes.new()
func _guide_load_record() -> void:
	_guide_pending = []
	var record: Dictionary = session.guide_record() if session!=null and session.has_method("guide_record") else {}
	guide.load_record(record)
	notes_book.load_record(record)
	_tip_queue.clear()
	_hide_tip()

func _show_tip(id: String) -> void:
	var first_page = Guide.ids().all(func(k): return k==id or not guide.seen.has(k))  # 第一次弹页才写页脚那句
	guide.shown(id,elapsed)
	_guide_mark("tip",id)
	if canvas==null: return
	if not is_instance_valid(tip_panel):
		tip_panel = PanelContainer.new()
		tip_panel.name = "GuideTip"
		tip_panel.mouse_filter = Control.MOUSE_FILTER_STOP  # 点在纸上不算点地（不挥工具）；点纸外面关掉，见 _tip_input
		# 2026-11-16 用户定：教程是翻开奶奶的持家手记的一页——手写页纸（handbook/handbook_paper，左边是红竖线装订区），页眉“奶奶的持家手记·页名”，
		# 左边一个小插图框，正文用手写体；刚翻开时淡入上移。
		var style: StyleBox = UiSkin.hi("handbook/handbook_paper")  # 不能 duplicate：九宫格边距、缩放是脚本变量，复制会丢，纸就不画了
		if style==null: style = UiSkin.hi("ur_book_page")
		if style==null:
			style = StyleBoxFlat.new()
			style.bg_color = Color("f3ead2")
			style.border_color = Color("9c8460")
			style.set_border_width_all(1)
			style.set_content_margin_all(6)
		tip_panel.add_theme_stylebox_override("panel",style)
		# 2026-11-16 用户（主管转）：不要一页纯文字——旧纸装饰（胶带、折角、水渍）、左边一列小插图、手写斜体墨字、关键词红笔划出（grandma_page.gd）
		tip_deco = GrandmaPage.Deco.new("")
		tip_panel.add_child(tip_deco)
		var box = VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation",2)
		tip_panel.add_child(box)
		tip_head = _label("",11)  # 只写页名，当标题用（2026-11-16 用户）
		tip_head.name = "TipHead"
		tip_head.autowrap_mode = TextServer.AUTOWRAP_OFF
		tip_head.add_theme_font_override("font",GrandmaPage.hand_font(Notebook.title_font()))
		tip_head.add_theme_color_override("font_color",Color("5e4630"))
		tip_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tip_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# 标题一行：左边页名，右边关闭图标（画的叉，不写字；2026-11-16 用户）
		var head_row = HBoxContainer.new()
		head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head_row.add_child(tip_head)
		tip_close = GrandmaPage.CloseMark.new(_hide_tip)
		tip_close.name = "TipClose"
		head_row.add_child(tip_close)
		box.add_child(head_row)
		tip_row = HBoxContainer.new()
		tip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tip_row.add_theme_constant_override("separation",8)
		box.add_child(tip_row)
		tip_label = GrandmaPage.ink_label(self,"day1_farm",10,120.0)
		tip_label.name = "TipText"
		tip_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tip_row.add_child(tip_label)
		tip_foot = _label(Loc.t("guide.ui.footer"),8)
		tip_foot.name = "TipFooter"
		# 不自动换行：自动换行的标签第一次排版时宽度是 0，会一个字一行，把便签撑到半屏高（2026-11-11 开局便签过大）
		tip_foot.autowrap_mode = TextServer.AUTOWRAP_OFF
		tip_foot.add_theme_color_override("font_color",Color("8a7a5c"))
		tip_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT  # 右下角是折角
		tip_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(tip_foot)
		canvas.add_child(tip_panel)
	canvas.move_child(tip_panel,-1)
	tip_foot.text = Loc.t("guide.ui.footer")
	tip_foot.visible = first_page
	tip_panel.visible = not _tips_held()
	_refresh_tip()
	if tip_panel.visible: _flip_open(tip_panel)

## 翻到这一页：像一页纸从左边装订线翻过来（2026-11-16）；减少动态效果时只淡入。
func _flip_open(page: Control) -> void:
	if UiMotion.reduced:
		UiMotion.rise(page)
		return
	page.pivot_offset = Vector2(0,page.size.y/2.0)
	page.scale = Vector2(0.05,1.0)
	page.modulate.a = 0.4
	var tw = page.create_tween().set_parallel(true)
	tw.tween_property(page,"scale",Vector2.ONE,0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(page,"modulate:a",1.0,0.2)
	var a = _audio()
	if a!=null and a.has_sfx("paper_rustle"): a.sfx("paper_rustle",-10.0)

## 村民当面教完一样东西（演出以后由各会话接，2026-11-16 用户定）：主角在奶奶手记后面接着写一页，翻开给玩家看（只记一次）。
## 谁教哪样见 Guide.TEACHER；现在这些页仍按原来首次教程的时机翻开，接上当面教的演出后改调这里。
func handbook_learn(id: String) -> void:
	if not id in Guide.ids() or guide.seen.has(id): return
	if _tips_held():
		guide.seen[id] = true
		_guide_mark("tip",id)
		return
	_show_tip(id)

## 捉虫到练习赛一路的引导（2026-11-16 主管定，照“每个功能要有解锁引导和首次短教程、只出一次”）：
## 第一次捉到虫起，一步一句：回家走到虫箱前打开 → 点“笼里的放进来” → 点一只虫看详情（能取名） → 放进虫包 → 打一场练习赛。
## 走到了那一步就消失、记进存档（便签的 tip 记录，设置里能回看），不弹窗口。虫箱、虫子详情画在比界面高的层上，
## 普通便签会被盖住，所以这几句单独一条，贴在画面最上沿（第 70 层）。窗口（取名、确认）开着时先收着。
const INSECT_PATH := ["path_cage","path_detail","path_bag","path_practice"]
var path_layer: CanvasLayer = null
var path_panel: PanelContainer = null
var path_label: Label = null
var _path_shown := ""
var _path_revision := -1

func _insect_path_tick() -> void:
	var step = _insect_path_step() if started and guide.enabled else ""
	if step=="":
		if is_instance_valid(path_panel) and path_panel.visible: path_panel.visible = false
		_path_shown = ""
		return
	if step==_path_shown and _path_revision==binds.revision and is_instance_valid(path_panel) and path_panel.visible: return
	_path_shown = step
	_path_revision = binds.revision
	if not is_instance_valid(path_panel): _make_path_panel()
	path_label.text = Loc.t("guide.ui.title")+"　"+binds.fill(Loc.t("guide."+step))
	path_panel.find_child("PutIcon",true,false).visible = step=="path_cage_box"
	path_panel.size = Vector2.ZERO
	path_panel.reset_size()
	var size = path_panel.get_combined_minimum_size()
	path_panel.position = Vector2(round((get_viewport_rect().size.x-size.x)/2.0),1.0)
	path_panel.visible = true
	if not UiMotion.reduced: UiMotion.rise(path_panel)

func _make_path_panel() -> void:
	path_layer = CanvasLayer.new()
	path_layer.name = "InsectPathLayer"
	path_layer.layer = 70
	add_child(path_layer)
	path_panel = PanelContainer.new()
	path_panel.name = "InsectPathTip"
	path_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style = StyleBoxFlat.new()
	style.bg_color = Color("f8eccb")
	style.border_color = Color("9c8460")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 8; style.content_margin_right = 8; style.content_margin_top = 2; style.content_margin_bottom = 3
	path_panel.add_theme_stylebox_override("panel",style)
	path_label = _label("",9)
	path_label.add_theme_color_override("font_color",Color("3b3326"))
	path_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	path_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	var icon := TextureRect.new()
	icon.name = "PutIcon"
	icon.texture = UiSkin.tex("ur_cage_to_box")
	icon.custom_minimum_size = Vector2(18,18)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	row.add_child(path_label)
	path_panel.add_child(row)
	path_layer.add_child(path_panel)

## 现在该出哪一步（文字表 guide.<步骤>；空就是不出）。顺手把已经做到的步骤记成看过。
func _insect_path_step() -> String:
	var cage: Dictionary = state.get("insect_cage",{})
	if cage.is_empty(): return ""  # 老存档、还没领捉虫套件：没有捕虫笼这一套
	var boxes: Array = state.get("insect_boxes",[])
	var boxed = boxes.any(func(b): return not b.get("insect_ids",[]).is_empty())
	var bagged = not state.get("insect_bag",{}).get("ids",[]).is_empty()
	var box_open = is_instance_valid(insect_box_view)
	var detail_open = is_instance_valid(insect_detail)
	if boxed: _path_done("path_cage")
	if detail_open: _path_done("path_detail")
	if bagged: _path_done("path_bag")
	if match_active: _path_done("path_practice")
	if (is_instance_valid(modal) and not modal.is_queued_for_deletion()) or overview or not battle_id.is_empty() or match_active: return ""
	if not guide.seen.has("path_cage"):
		if int(cage.get("count",0))+int(cage.get("porch",0))<=0: return ""
		if box_open: return "path_cage_box"
		return "path_cage" if boxes.any(func(b): return str(b.get("area",""))==area) else ""  # 走进放着虫箱的屋子才说
	if not guide.seen.has("path_detail"): return "path_detail" if box_open and not detail_open else ""
	if not guide.seen.has("path_bag"): return "path_bag" if detail_open else ""
	if not guide.seen.has("path_practice"): return "path_practice" if detail_open else ""
	return ""

func _path_done(id: String) -> void:
	if guide.seen.has(id): return
	guide.seen[id] = true
	_guide_mark("tip",id)

## 便签文字按当前键位和设备写；换了设备、改了键就重写一遍。
## 框按字数收（2026-11-11）：一行放得下就只有一行宽，放不下在 TIP_WIDTH 处折行；放在左上角地名下面，主角走到那儿时挪到下方。
const TIP_WIDTH = 250.0  # 正文宽（左边还有插图框和装订线，整页约 320）

## 奶奶手记这一页的头一张小插图（手账目录页眉用；整排见 GrandmaPage.strip）。
func grandma_picture(id: String) -> Texture2D:
	for entry in GrandmaPage.PICTURES.get(id,[]):
		var tex = GrandmaPage.icon(self,str(entry))
		if tex!=null: return tex
	var icon = UiSkin.tex("handbook/icon_handbook")
	return icon if icon!=null else UiSkin.tex("ur_heart_flower")

## 别处自己讲完的教程（斗虫画面的第一次斗虫教程）讲完调这个：记成看过，收进手账“奶奶的手记”（2026-11-16）。
func grandma_page_seen(id: String) -> void:
	if not id in Guide.ids(): return
	guide.seen[id] = true
	_guide_mark("tip",id)
func _refresh_tip() -> void:
	if not is_instance_valid(tip_panel) or guide.current=="": return
	var text = binds.fill(Guide.text(guide.current))
	tip_label.text = GrandmaPage.ink(self,guide.current)
	tip_label.add_theme_font_override("normal_font",GrandmaPage.page_font(self,guide.current))  # 奶奶写的和主角接着写的字迹不同
	tip_label.add_theme_color_override("default_color",GrandmaPage.page_ink(guide.current))
	tip_head.text = GrandmaPage.head(guide.current)
	tip_deco.set_page(guide.current)
	# 左边一张和这页内容对应的小插图（按这一页换；2026-11-16 用户：只放一张）
	for old in tip_row.get_children():
		if old!=tip_label: old.free()
	var pics = GrandmaPage.strip(self,guide.current,34.0,true)
	pics.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tip_row.add_child(pics)
	tip_row.move_child(pics,0)
	_tip_revision = binds.revision
	var line = Notebook.title_font().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,settings.ui_size(10)).x
	var foot = font.get_string_size(Loc.t("guide.ui.footer"),HORIZONTAL_ALIGNMENT_LEFT,-1,settings.ui_size(8)).x-36.0 if tip_foot.visible else 0.0
	var width = ceilf(clampf(maxf(line+8.0,foot),120.0,TIP_WIDTH))
	# 先给字定宽：新建的时候宽是 0，按 0 宽折行会一个字一行，框被撑到半屏高（开局第一条便签过大的原因）
	tip_label.custom_minimum_size.x = width
	tip_label.size = Vector2(width,tip_label.size.y)
	tip_panel.size = Vector2.ZERO
	tip_panel.reset_size()
	_place_tip()

## 默认在左上角地名（和按键说明条）下面；跟主角在画面上的位置撞了就放到底部提示栏上面。
## 每帧顺手把框缩到正好包住文字（容器只会自己变大、不会变小）。
func _place_tip() -> void:
	if not is_instance_valid(tip_panel): return
	var size = tip_panel.get_combined_minimum_size()
	if tip_panel.size!=size: tip_panel.size = size
	var at = Vector2(8.0,58.0 if _key_help_shown() else 38.0)
	var hero = Rect2(player.get_global_transform_with_canvas().origin-Vector2(14,40),Vector2(28,44)) if player!=null else Rect2()
	if Rect2(at,size).intersects(hero): at = Vector2(round((get_viewport_rect().size.x-size.x)/2.0),round(get_viewport_rect().size.y-78.0-size.y))
	tip_panel.position = at

func _update_tip(delta: float) -> void:
	if guide.remaining<=0.0:
		if not _tip_queue.is_empty() and started and not is_paused() and not _tips_held(): _show_tip(str(_tip_queue.pop_front()))
		return
	var held = _tips_held()
	if is_instance_valid(tip_panel): tip_panel.visible = not held
	if held: return  # 小游戏、剧情时停住倒计时，完了接着显示
	guide.remaining -= delta
	if guide.remaining<=0.0: _hide_tip()
	elif binds.revision!=_tip_revision: _refresh_tip()
	else: _place_tip()

## 奶奶手记弹页怎么关（2026-11-16 用户：原来没有关闭方式）：右上角叉（GrandmaPage.CloseMark）、点纸外面、按返回键（手记 / 返回）或回车。
## 点纸外面和按互动键照常做原来的事（关页顺带，不吞掉）；返回键、回车吞掉（不然顺手打开了菜单）。页已经收进手记，关了也能翻。
func _tip_input(event: InputEvent) -> bool:
	if not is_instance_valid(tip_panel) or not tip_panel.visible or guide.current=="" or is_instance_valid(modal): return false
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var local = tip_panel.get_global_transform_with_canvas().affine_inverse()*event.position
		if not Rect2(Vector2.ZERO,tip_panel.size).has_point(local): _hide_tip()
		return false
	if not (event is InputEventKey) or not event.pressed or event.echo: return false
	var action = binds.action_of_key(event.physical_keycode,_input_contexts())
	if action=="menu" or event.physical_keycode in [KEY_ENTER,KEY_KP_ENTER]:
		_hide_tip()
		get_viewport().set_input_as_handled()
		return true
	if action=="interact": _hide_tip()
	return false

func _hide_tip() -> void:
	guide.remaining = 0.0
	guide.current = ""
	if is_instance_valid(tip_panel): tip_panel.visible = false

## 设置“提示与帮助”：开关（关掉就全部跳过）、重新显示。
func toggle_guide() -> void:
	guide.enabled = not guide.enabled
	if not guide.enabled:
		_hide_tip()
		_tip_queue.clear()
	guide_note = ""
	save_settings()
	_refresh_settings_page()

func reset_guide() -> void:
	guide.reset()
	guide.read.clear()
	_guide_mark("tip","*")
	_guide_mark("read","*")
	_hide_tip()
	_tip_queue.clear()
	guide_note = Loc.t("guide.ui.reset_done")
	save_settings()
	_refresh_settings_page()

## 每一两秒把地图、季节、时段、天气交给声音那边挑音乐和环境声。
func _update_audio() -> void:
	var a = _audio()
	if a == null or not started: return
	var regions: Array = state.get("progression",{}).get("regions",[])
	var bell := false
	var east_corridor := false
	for r in regions:
		if bool(r.get("restored",false)):
			if str(r.get("id",""))=="ruin_07": bell = true
			elif str(r.get("id",""))=="ruin_06": east_corridor = true
	a.update_world({"area":area,"interior":bool(World.AREAS.get(area,{}).get("interior",false)),"season":str(state.get("season","spring")),
		"minute":int(state.get("minute",600)),"weather":str(state.get("weather","sun")),"festival":audio_festival and ((area==audio_festival_area or area in audio_festival_areas) if audio_festival_area!="" else area in ["shop_street","misake","sakurazaka","furinkoji"]),"festival_id":audio_festival_id,
		"bell":bell,"east_corridor":east_corridor}) # 钟楼修好了没有（6 点、18 点的钟声）；东回廊修好了没有（夏秋傍晚御岳回廊虫鸣）

## 脚下是什么：屋里木地板，冬天雪地，海边沙子，村里石板路，其余草地和泥地。
func _step_surface() -> String:
	var interior = bool(World.AREAS.get(area,{}).get("interior",false))
	var season = str(state.get("season",""))
	if tile_maps.has(area):
		# 图块版地图：问地图脚下这一格是什么（2026-11-12，规则在 audio_manager.gd 的 step_surface）。
		# 2026-11-15 改用 surface_info：原来的 cell_info 每次把整张图的摆设逐件算一遍挡路，森林里一步约 9 毫秒（用户：走着卡一下）。
		var map = tile_maps[area]
		var info: Dictionary = map.surface_info(Vector2i(floori(player.position.x/16.0),floori(player.position.y/16.0)))
		var floor_style = ""
		var room = str(info.get("地板区",""))
		if room!="": floor_style = map.room_style(room.replace("地板区 ","floor_"))
		return AudioManager.step_surface(info,floor_style,interior,area=="underground_stream",season)
	# 没有图块地图的老地图：按地图猜
	if interior: return "wood"
	if season=="winter": return "snow"
	if area in ["shionone_beach","sea_slope","shiomi_harbor"]: return "sand"
	if area in ["shop_street","sakurazaka","furinkoji","misake"]: return "concrete"
	return "grass" if (int(player.position.x/16.0)+int(player.position.y/16.0))%3!=0 else "mud"

func _command(action: String, args: Dictionary = {}) -> Dictionary:
	if not started: return {"ok":false,"error":"no_game"}
	_flush_split()
	if player.seat_pose=="": session.set_player_position(player.position)
	var levels_before = _skill_levels()
	var hearts_before = _heart_counts()
	var bag_before = _bag_totals()
	# 攒着的引导标记并进这次命令一起提交（2026-11-13 卡顿修复，原来先单独提交一遍）；成功就清掉，失败留着等下一次。
	var guide_sent: Array = _guide_pending.duplicate() if action!="guide_mark" else []
	session.guide_marks_next = guide_sent
	var impact_target = _impact_target(action,args)
	var result = session.command(action,args)
	session.guide_marks_next = []
	if result.get("ok",false) and not guide_sent.is_empty(): _guide_pending = _guide_pending.filter(func(m): return not m in guide_sent)
	_audio_command(action,result,args)
	_impact_shake(action,result)
	_impact_fx(action,result,impact_target)
	_fruit_tree_feel(action,result,impact_target)
	if result.get("ok",false):
		# 挥锄头、浇水打中（2026-11-14 卡顿第一档）：这一帧只把田块换成新的，其余界面数据分到后面几帧（_advance_tick_sync 10→1→4），
		# 提示、升级、飘字这些要比命令前后界面数据的收尾等界面数据更新完再做（_run_split_after）。
		# 买卖、出货、畜栏按钮（2026-11-15）：这一帧界面什么都不换，界面数据、收尾、重开窗口都在后面几帧（见 _split_command）。
		if _split_next and ((action in ["till","water","harvest"] and _split_plots()) or (action=="drops_pick" and _split_drops(args.get("ids",[]))) or action in SPLIT_TRADES):
			_split_after = [action,args,result,bag_before,levels_before,hearts_before]
			# 按钮是在这一帧 _process 之前点的：买卖这几样从下一帧再开始重建（11→10），这一帧只有命令本身。
			_tick_sync_stage = 11 if action in SPLIT_TRADES else 10
		else:
			_sync_view()
			_command_done(action,args,result,bag_before,levels_before,hearts_before)
	else:
		if action!="drops_pick" or str(result.get("error",""))=="inventory_full": tell(_error_text_for(str(result.get("error","failed")),action,args))
		_guide_problem(str(result.get("error","")))
	return result

## 命令成功后的收尾（提示、引导、随手记、飘字、升级、心数音效等），界面数据已经是这条命令之后的了。
## 随身灯（2026-11-22 用户定删换装）：自动带着背包里最亮的那盏，没有就不带；主角画法只用默认那身
func _carry_look() -> Dictionary:
	var id: String = session.carry_lamp() if session != null else ""
	return {"lamp": {"id": id}} if id != "" else {}

func _command_done(action: String, args: Dictionary, result: Dictionary, bag_before: Dictionary, levels_before: Dictionary, hearts_before: Dictionary) -> void:
	guide.note(action)
	if player != null and player.has_method("set_carry_lamp"): player.set_carry_lamp(session.carry_lamp())  # 买到、卖掉灯笼时跟着换
	_notes_write(notes_book.on_action(self,action,str(args.get("npc_id",""))))
	_notes_write(notes_book.on_result(self,result.get("result",{}),action))
	_float_gains(bag_before)
	# 割草蹦出虫（2026-11-12）：镰刀割草露出的虫在脚边蹦，5 秒内按互动键用网捉。
	if action in ["clear_obstacle","gather_hit"] and result.get("result",{}).has("revealed"): _start_grass_pop(result.result.revealed)
	# 捕虫笼满了又来一只（2026-11-12）：当场选放走一只（笼里的或新来的），不能硬塞。
	if result.get("result",{}).has("cage_full"): call_deferred("show_cage_full")
	_insect_arrivals(result.get("result",{}))
	if action in ["pet_care","pet_adopt"]: _pet_voice()
	player.position = session.player_position
	var words = {"harvest":Loc.t("ui.cmd.harvest"),"clear_withered":Loc.t("ui.cmd.clear_withered"),"restore_soil":Loc.t("ui.cmd.restore_soil"),"refill":Loc.t("ui.cmd.refill"),"sleep":Loc.t("ui.day.new_day"),"fertilize":Loc.t("ui.cmd.fertilize"),"upgrade_tool":Loc.t("ui.cmd.upgrade_tool"),"learn_recipe":Loc.t("ui.cmd.learn_recipe"),"install_cookware":Loc.t("ui.cmd.install_cookware"),"upgrade_house":Loc.t("ui.cmd.upgrade_house"),"expand_barn":Loc.t("ui.cmd.expand_barn"),"repair_barn":Loc.t("ui.cmd.repair_barn"),"repair_greenhouse":Loc.t("ui.cmd.repair_greenhouse"),"temple_repair":Loc.t("ui.cmd.temple_repair"),"tree_plant":Loc.t("ui.cmd.tree_plant"),"tree_harvest":Loc.t("ui.cmd.tree_harvest"),"animal_buy":Loc.t("ui.cmd.animal_buy"),"animal_feed":Loc.t("ui.cmd.animal_feed"),"animal_grazing":Loc.t("ui.cmd.animal_grazing"),"animal_care":Loc.t("ui.cmd.animal_care"),"animal_collect":Loc.t("ui.cmd.animal_collect"),"quest_accept":Loc.t("ui.cmd.quest_accept"),"quest_deliver":Loc.t("ui.cmd.quest_deliver"),"quest_claim":Loc.t("ui.cmd.quest_claim"),"craft":Loc.t("ui.cmd.craft"),"cook":Loc.t("ui.cmd.cook"),"eat":Loc.t("ui.cmd.eat")}
	words["pet_adopt"]=Loc.t("ui.cmd.pet_adopt")
	words["pet_care"]=Loc.t("ui.cmd.pet_care")
	words["pet_rename"]=Loc.t("ui.cmd.pet_rename")
	# 纸条的话是暂定，等村民会话润色（2026-11-12）。
	var old_records: Array = result.get("result",{}).get("grandparents",[])
	# 开场演完记下的旧笔记和第一张照片不弹窗（开场第一晚已经演过在抽屉里找到它们）。
	if not old_records.is_empty() and not action in ["main_story_finish","home_drawer_open"]: _records_later(old_records,result.result.get("dig",{}),result.result.get("grandpa_page",{}))
	words["seed_bag_open"]=Loc.t("ui.cmd.seed_bag_open")
	words["insect_bag"]=Loc.t("ui.cmd.insect_bag_put" if args.get("put",false) else "ui.cmd.insect_bag_take")
	words["insect_bag_buy"]=Loc.t("ui.cmd.insect_bag_buy", {"slots": int(result.get("result",{}).get("insect_bag",0))})
	if action=="tree_chop":
		var chopped=result.result.tree_chop
		words["tree_chop"]=Loc.t("ui.cmd.tree_chop_done", {"n": int(result.result.items[0].quantity)}) if chopped.removed else (Loc.t("ui.cmd.tree_chop_hit") % WorldObjects.hit_progress(WorldObjects.fruit_tree().hits,int(WorldObjects.fruit_tree().durability)-int(chopped.hp),int(state.get("tool_levels",{}).get("axe",0))))
	if action=="cook": words.cook=Loc.t("ui.cmd.cook_item", {"item": _item_name(str(result.result.cooking.reward.items.keys()[0]))})
	var found = result.get("result",{}).get("found_insect",{})
	if found is Dictionary and not found.is_empty():
		words[action] = Loc.t("ui.cmd.found_insect_hoe" if found.method=="hoe" else "ui.cmd.found_insect_grass", {"bug": _insect_name(str(result.result.get("insect_id","")))})
	if action=="craft":
		var product=result.result.crafting.reward.items[0]
		words.craft=Loc.t("ui.cmd.craft_item", {"item": _item_name(product.id), "n": int(product.quantity)})
	# 变异作物（2026-11-11 照原件恢复）：收到变异的单独说一句。
	var reaped: Dictionary = result.get("result",{}).get("harvest",{}) if action=="harvest" else {}
	if bool(reaped.get("mutated",false)): tell(Loc.t("ui.cmd.mutated", {"item": _item_name(str(reaped.get("product","")))}))
	else:
		var said: String = _clearing_text(result.get("result",{}).get("clearing",{})) if action=="clear_obstacle" else words.get(action,"")
		var hay_in = int(result.get("result",{}).get("hay_stored",0))
		if hay_in > 0: said += Loc.t("ui.cmd.hay_in", {"n": hay_in})
		var swept_n = result.get("result",{}).get("swept",[]).size() if action=="harvest" else 0
		if swept_n > 0: said += Loc.t("ui.cmd.scythe_swept", {"n": swept_n})
		# 2026-11-16 走查：成功的锄地、播种、浇水、买卖、出货不再每做一下出一句（画面和物品条已经看得出来）；没配文字的命令不再出“完成。”
		said = said.strip_edges()
		if action!="drops_pick" and said!="": tell(said)  # 捡地上的掉落物只飘“+数量 名字”，不出提示
	var unlocked = result.get("result",{}).get("achievements",[])
	if not unlocked.is_empty():
		var names = []
		for row in session.achievements_status():
			if row.id in unlocked: names.append(row.name)
		tell(Loc.t("ui.cmd.ach_unlocked", {"names": "、".join(names)}))
		_area_banner(Loc.t("ui.cmd.ach_banner", {"names": "、".join(names)}),Color("ffe9a8"))
	# 斗虫虫包（用户 2026-11-01）：第一次得到虫子时送小虫包。
	# 虫箱满了，新来的虫直接进了仓库（2026-11-11）。
	if result.get("result",{}).has("insect_stored"): tell(Loc.t("ui.cmd.insect_stored"))
	if result.get("result",{}).has("insect_bag_gift"):
		tell(Loc.t("ui.cmd.insect_bag_gift", {"slots": int(result.result.insect_bag_gift), "key": binds.key_only("insects")}))
	_announce_level_ups(levels_before)
	_announce_stamina_cap(result.get("result",{}))
	_heart_sound(hearts_before)
	if action=="sleep":
		_apply_area()
		show_day_report()
		_audio_day_end(true)
		story_check = true

## 锄地、浇水分帧同步（2026-11-14 卡顿第一档）：_split_next 由 _swing_hit 在打中那一下置上；_split_after 是等界面数据更新完再做的收尾。
var _split_next := false
var _split_after := []
func _split_drops(ids: Array) -> bool:
	state = state.duplicate(false)
	state["ground_drops"] = state.get("ground_drops",[]).filter(func(r): return not str(r.get("id","")) in ids)
	return true

func _split_plots() -> bool:
	var rows: Array = session.plots_view()
	if rows.is_empty() and not state.get("plots",[]).is_empty(): return false
	state = state.duplicate(false)
	state["plots"] = rows
	plots.clear()
	for plot in rows: plots[str(plot.id)] = plot
	_sync_soil()
	_crops_dirty = true
	_refresh_crop_canvas()
	return true

func _run_split_after() -> void:
	if _split_after.is_empty(): return
	var a: Array = _split_after
	_split_after = []
	_command_done(a[0],a[1],a[2],a[3],a[4],a[5])

## 买卖、出货、畜栏按钮分帧（2026-11-15 买卖卡顿修复）：点的那一帧只提交命令（原来同一帧里还整份重建界面数据、收尾、重开窗口
## 并逐件报价，一共 40～60 毫秒），界面数据照锄地那套分帧补上（_advance_tick_sync 10→1→2→3→4，第 4 步做收尾），
## 重开窗口这类后续（_split_then）在第 5 步单独一帧做；点的时候开着的窗口这期间被关掉或换了，就不再重开（后续照样做）。
## 又来命令或别处要整份同步时先整份同步，收尾和后续一起做掉（_flush_split、_sync_view）。
## 2026-11-15 起别的店里的动作也分帧（装饰、宠物玩具和领养、虫包、捕虫笼、工具升级、修牧棚、扩建、修温室、房子升级、鱼谱领奖、
## 背包升级、心愿接下和完成），写法同买卖：后续（提示、重开窗口）放进 then，等界面数据补完再做。
## 旧记窗口里学奶奶的菜（grandma_recipe_learn，房子升级后弹出那一下）也分帧（2026-11-15 剩下的卡顿）。
const SPLIT_TRADES = ["buy","sell","ship","animal_buy","animal_feed","animal_grazing","decor_buy","pet_toy_buy","pet_adopt","insect_bag_buy","insect_cage_buy","upgrade_tool","repair_barn","expand_barn","repair_greenhouse","upgrade_house","fish_book_claim","backpack_upgrade","wish_accept","wish_complete","grandma_recipe_learn"]
var _split_then := {}
## 后续正在做：界面数据刚同步过、窗口开着时间停着，重开商店不必再整份同步一次（show_shop）。
var _view_fresh := false
## then(same, result)：same 是点的时候开着的窗口还开着，result 是命令的结果。
func _split_command(action: String, args: Dictionary, then: Callable = Callable()) -> Dictionary:
	_split_next = true
	var result = _command(action,args)
	_split_next = false
	if result.get("ok",false) and then.is_valid():
		if _split_after.is_empty(): then.call(true,result)
		else: _split_then = {"call":then,"result":result,"modal":modal}
	return result

## later：第 5 步里做（重开的窗口第 6 步再换上，见 _attach_modal）；整份同步时顺手做掉的当场换上。
func _run_split_then(later: bool = false) -> void:
	if _split_then.is_empty(): return
	var t: Dictionary = _split_then
	_split_then = {}
	var same: bool = t.modal==null or (is_instance_valid(t.modal) and t.modal==modal and not t.modal.is_queued_for_deletion())
	_view_fresh = true
	_attach_later = later
	t.call.call(same,t.result)
	_view_fresh = false
	_attach_later = false

## 分帧同步还没做完时又来一条命令（或别处要整份同步）：先整份同步、把收尾和后续做掉，搭好的新窗口换上。
func _flush_split() -> void:
	if not _split_after.is_empty() or _tick_sync_stage in [10,11]: _sync_view()
	elif not _split_then.is_empty() or not _modal_next.is_empty() or not _attach_rest.is_empty() or not _rows_pending.is_empty():
		if _tick_sync_stage in [5,6,7]: _tick_sync_stage = 0
		_run_split_then()
		_rows_apply_pending()
		_attach_next()

func _clearing_text(info: Dictionary) -> String:
	# 2026-11-16 走查（照星露谷，不出字）：没清掉时原来每下一句“树  3 / 8”，树自己会晃、掉木屑（打击感）；
	# 清掉了东西掉在地上、左边“获得物品”小卡片会说，不在提示栏再说一遍。
	return ""

func _item_name(id: String) -> String:
	return Loc.wrap("ui.item.name."+id,Loc.content(str(GameConfig.item_name(id, id))))

func _held_slot() -> int:
	return hotbar_row*12+hotbar_index
func _held() -> Variant:
	var slots = state.get("bag",{}).get("slots",[])
	return slots[_held_slot()] if _held_slot()<slots.size() else null
func _select_slot(index: int) -> void:
	if player.action!="":  # 干活动作播完再换（落下那一帧还要用这件）：记下来，播完马上换（_tick_swing）
		_slot_pending = index
		return
	if posmod(index,12)!=hotbar_index: _slot_tick()
	hotbar_index = posmod(index,12)
	_sync_held(true)
func _next_row() -> void:
	if player.action!="": return
	hotbar_row = posmod(hotbar_row+1,maxi(1,int(state.get("bag",{}).get("rows",1))))
	_slot_tick()
	_sync_held(true)
## 换快捷栏格子轻轻“嗒”一下（2026-11-09）。
func _slot_tick() -> void:
	var a = _audio()
	if a != null: a.ui("ui_hover",-8.0)
## Equips whatever the held slot holds; only reruns when that item changes, so a tool
## chosen another way (seed or fertilizer pickers) stays until the slot does.
func _sync_held(force: bool = false) -> void:
	if not state.has("bag"): return
	hotbar_row = mini(hotbar_row,maxi(0,int(state.bag.get("rows",1))-1))
	var item = _held()
	var id = "" if item==null else str(item.id)
	if not force and _held_synced and id==held_id: return
	_held_synced = true
	held_id = id
	var fertilizers = GameConfig.fertilizer_items()
	tool = {"axe":0,"pickaxe":1,"hoe":2,"watering_can":3}.get(id,-1)
	if id.ends_with("_seed") and _crop_known(id.trim_suffix("_seed")):
		tool = 4; selected_crop = id.trim_suffix("_seed")
	elif id in fertilizers.values():
		tool = 5; selected_fertilizer = str(fertilizers.find_key(id))
## 头顶举着的东西（2026-11-10）：快捷栏选中的不是工具时用它的背包图标（prop 缩小后跟着每帧头顶位置上下动），选中工具、空手不举；
## 钓到鱼时把钓上来的东西举 HOLD_UP_TIME 秒。
const HOLD_UP_TIME := 2.0
var _overhead_id := ""
var _hold_up_id := ""
var _hold_up_time := 0.0

func _update_overhead(delta: float) -> void:
	_hold_up_time = maxf(0.0,_hold_up_time-delta)
	if is_instance_valid(fishing_show) and fishing_show.holding(): return  # 钓到的鱼由 fishing_view.gd 举着
	# 开场在游戏里演的时候不举快捷栏里的东西（2026-11-16 主管验收：接信、接本子时主角把东西举过头顶，像“获得物品”）
	if opening_village != null:
		if player.overhead != null:
			player.overhead = null
			player.hold_low = false
			_overhead_id = ""
			player.queue_redraw()
		return
	var id = _hold_up_id if _hold_up_time>0.0 else _overhead_item()
	player.hold_low = _hold_up_time>0.0  # 刚捉到、捡到的东西捧在胸前看（2026-11-13 用户：别举过头顶）
	if player.hold_low: player.update_hold_low_frame(HOLD_UP_TIME-_hold_up_time)
	if id==_overhead_id: return
	_overhead_id = id
	var visual = _art_visual(_art_id("item",id),{"usage":"icon"}) if id!="" else {}
	player.overhead = ContentSprite.icon_texture(visual) if not visual.is_empty() else null
	player.queue_redraw()

func _overhead_item() -> String:
	var item = _held()
	if item==null or bool(item.get("tool",false)): return ""
	return str(item.id)

func _hold_up(id: String) -> void:
	_hold_up_id = id
	_hold_up_time = HOLD_UP_TIME

func _crop_known(crop: String) -> bool:
	for choice in state.get("crop_choices",[]):
		if str(choice.crop_id)==crop: return true
	return false
## Moves `id` into the held hotbar slot unless it is already in the shown row.
func _hold_item(id: String) -> void:
	var slots = state.get("bag",{}).get("slots",[])
	for i in slots.size():
		if slots[i]!=null and str(slots[i].id)==id:
			if i/12==hotbar_row: hotbar_index = i%12
			else: _command("slot_move",{"from":i,"to":_held_slot()})
			held_id = id
			return

## 同步视图分两段（2026-11-12 卡顿排查）：取视图（_sync_view_fetch）和把视图应用到界面（_sync_view_apply）。
## 平时（命令之后）连着做；时钟刻度每过游戏内 10 分钟那次，推进、取视图、应用到界面错开到三帧里做（_advance_tick_sync），
## 每帧不超过一帧的预算，不再整个游戏顿一下。
var _tick_sync_stage := 0
var _sync_prev_season = ""
func _sync_view(force: bool = true) -> void:
	_tick_sync_stage = 0
	if _sync_view_fetch(force): _sync_view_apply()
	_run_split_after()
	_run_split_then()
	_rows_apply_pending()
	_attach_next()

## 取视图。返回 false 表示这次不用同步（账本没变）。
func _sync_view_fetch(force: bool) -> bool:
	# Full projections are needed only when the authoritative ledger changes.
	if session.ledger==null: return false
	var revision = session.ledger.get_instance_id()
	if not force and revision==_view_revision: return false
	_view_revision = revision
	_sync_prev_season = _art_season()
	# 2026-11-07 卡顿修复：视图只取一次（原来连取两次，第二次也要重算不少东西）。
	state = session.view()
	return true

func _sync_view_apply() -> void:
	_sync_view_apply_a()
	_sync_view_apply_b()

## 应用视图分两半（时钟刻度后分两帧做）：前半是节点、地块、背包这些，后半是重画和野树、废墟、风等。
func _sync_view_apply_a() -> void:
	_tower_rope()
	if player!=null: player.outfit = str(state.get("outfit",""))  # 读档、睡觉、被传送后也按所在的图：在汤屋浴池一侧裹浴巾，别处穿衣服
	var previous_season = _sync_prev_season
	_note_gains()
	_place_daily_spots()
	for home_id in ["home",HOME_UPSTAIRS]:
		if area_roots.has(home_id):
			if home_id == "home" and area_roots[home_id].has_method("sync_level") and area_roots[home_id].sync_level(World.home_level):
				bedroom_door_views["home"] = area_roots["home"].door_views()
				if area == "home":
					_hold(player, "home")
					if pet_node != null: _hold(pet_node, "home")
			area_roots[home_id].set_decor(state.get("decor",{}))
			area_roots[home_id].set_spouse_room(state.get("spouse_room",[]))
			area_roots[home_id].set_kitchen(state.get("kitchen",{}).get("cookware",[]))
			if area_roots[home_id].has_method("set_season"):
				area_roots[home_id].set_season(_art_season())
	_push_switches()
	_sync_seed_bag()
	for id in tile_maps:
		var map_season = "spring" if bool(World.AREAS.get(id,{}).get("seasonless",false)) else _art_season()  # 洞里不换季（伏流洞，地图-02）
		if tile_seasons.get(id,"")!=map_season:
			tile_seasons[id] = map_season
			tile_maps[id].set_season(map_season)
	if _art_season()!=previous_season:
		for prop in obstacle_props.values():
			if is_instance_valid(prop) and FARM_TREE_ART.has(prop.kind): _apply_farm_tree_art(prop)
			elif is_instance_valid(prop) and prop.kind=="sapling": _apply_farm_sapling_art(prop)
			elif is_instance_valid(prop) and prop.has_meta("stump_species"): _apply_farm_stump_art(prop)
			elif is_instance_valid(prop): _apply_farm_weed_art(prop)
		for prop in farm_stump_props.values():
			if is_instance_valid(prop): _apply_farm_stump_art(prop)
	var plots_changed = plots.values() != state.get("plots",[])
	_apply_plots_changed = plots_changed
	if plots_changed:
		plots.clear()
		for plot in state.get("plots",[]): plots[str(plot.id)]=plot
	_hud_dirty = true
	_sync_held()
	cleared = state.get("cleared",{})
	npc_refresh = 0.0
	# 2026-11-14 卡顿修复：这几组标记画的时候只读视图里对应的那一项和季节（动的捕虫点在当前图每帧另外重画），
	# 内容没变就不再全部重画（各图加起来几百个节点，原来每次同步都重画，下一帧多约 4 毫秒）。
	var season_now = _art_season()
	_sync_fruit_nodes()  # 种在别的格的果树（2026-11-15）
	for group in [[orchard_nodes,"trees"],[capture_nodes,"capture_points"],[forage_nodes,"forage_points"],[stone_nodes,"stones"],[bush_nodes,"bushes"],[puddle_nodes,"puddles"]]:
		var shown = [state.get(group[1],[]),season_now,_art_loaded,group[0].size()]
		if _marker_shown.get(group[1])==shown: continue
		_marker_shown[group[1]] = shown
		for node in group[0].values(): node.queue_redraw()

var _apply_plots_changed := false
## 每组标记上次重画时用的数据（见 _sync_view_apply_a）。
var _marker_shown := {}
var _obstacle_key := 0
## 开局的树砍倒后留的树桩（2026-11-14 总表：开局的树改用野树规则）：格 → 画面。
var farm_stump_props := {}
func _sync_farm_stumps(stumps_now: Dictionary) -> void:
	for tile in farm_stump_props.keys():
		if not stumps_now.has(Map.plot_id(tile)) or cleared.has(Map.plot_id(tile)):
			if is_instance_valid(farm_stump_props[tile]): farm_stump_props[tile].queue_free()
			farm_stump_props.erase(tile)
	for plot in stumps_now:
		var tile = Map.tile_from_id(str(plot))
		if tile.x < 0 or farm_stump_props.has(tile) or cleared.has(str(plot)) or not area_roots.has(World.FARM): continue
		var before = build_parent
		build_parent = area_roots[World.FARM]
		farm_stump_props[tile] = _make_prop("tree_stump", Map.tile_center(tile), str(WorldObjects.art("tree_stump", catalog.assets)[0]))
		# 砍倒的是哪种树就画哪种树的树桩，树根和原来那棵树同一点（2026-11-15）
		farm_stump_props[tile].set_meta("stump_species", str(Map.objects().get(tile,{}).get("kind","oak")))
		_apply_farm_stump_art(farm_stump_props[tile])
		build_parent = before
## 果树砍倒留的树桩（2026-11-15 照星露谷，会话 fruit_stumps）：画这种果树自己的树桩图（ftree_stages 的 map_stump），树根落在原来那棵果树的树根上；
## 斧头再砍掉（clear_obstacle）就空出来。
var fruit_stump_props := {}  # 果树位所在的格 → 画面
func _sync_fruit_stumps(now: Dictionary) -> void:
	for tile in fruit_stump_props.keys():
		if not now.has(Map.fruit_plot_at(tile)):
			if is_instance_valid(fruit_stump_props[tile]): fruit_stump_props[tile].queue_free()
			fruit_stump_props.erase(tile)
	if farm_root==null: return
	for plot in now:
		var tile = Map.fruit_tile(str(plot))
		if tile.x<0 or fruit_stump_props.has(tile): continue
		var tex: Texture2D = CreatureArt.stump_texture(str(now[plot].get("species","")))
		if tex==null: continue
		var before = build_parent
		build_parent = farm_root
		var prop = _make_prop("tree_stump", Map.orchard_center(str(plot))+Vector2(0,6), str(WorldObjects.art("tree_stump", catalog.assets)[0]))
		build_parent = before
		prop.texture = tex
		prop.anchor = MapObject.root_of(tex)/4.0
		prop.height = tex.get_height()/4.0
		prop.scale = Vector2.ONE * Ruler.texture_scale(tex,"fruit_stump") * 4.0
		prop.queue_redraw()
		fruit_stump_props[tile] = prop

func _sync_view_apply_b() -> void:
	var previous_season = _sync_prev_season
	_sync_ground_drops()
	var plots_changed = _apply_plots_changed
	_sync_dynamic_markers()
	if pen_node!=null: pen_node.queue_redraw()
	for node in barn_nodes.values(): node.queue_redraw()
	var temple_node = area_roots[Map.TEMPLE_SITE.area].get_node_or_null("TempleRuins")
	if temple_node!=null: temple_node.queue_redraw()
	var burnt_now = state.get("lightning",{}).get("burnt",{})
	var stumps_now: Dictionary = state.get("farm_stumps",{})
	# 2026-11-13 卡顿修复：清掉的、烧掉的都没变时不再逐个重设农场障碍物（约 3 毫秒）。
	var obstacle_key = [cleared, burnt_now.keys(), stumps_now.keys(), state.get("fruit_stumps",{}).keys(), obstacle_props.values().map(func(n): return n.get_instance_id())].hash()
	if obstacle_key!=_obstacle_key:
		_obstacle_key = obstacle_key
		for tile in obstacle_props: obstacle_props[tile].visible = not cleared.has(Map.plot_id(tile)) and not burnt_now.has("farm|"+Map.plot_id(tile)) and not stumps_now.has(Map.plot_id(tile))
		_sync_farm_stumps(stumps_now)
		_sync_fruit_stumps(state.get("fruit_stumps",{}))
	_sync_burnt()
	_sync_wild()
	_sync_debris()
	_sync_big()
	_sync_ruins()
	_sync_farmhouse()
	_sync_greenhouse_art()
	_sync_farm_barn()
	_sync_shop_street_market()
	_sync_boat_trader()
	_sync_wind()
	_sync_machines()
	if grid_overlay!=null: grid_overlay.queue_redraw()
	if plots_changed: _sync_soil()
	_sync_floors()
	if _art_season()!=previous_season: _crops_dirty = true
	_refresh_crop_canvas()
	var minute = int(state.get("minute",360))
	tint.color = _area_tint(minute)
	if player!=null and player.has_method("set_lamp_dark"): player.set_lamp_dark(_lamp_dark(tint.color))
	_apply_seat()

## 有稳定编号的临时标记沿用节点；灯的绘制总从最新投影取虫子，不闭包绑定旧字典。
func _sync_marker_group(nodes: Dictionary, entries: Array, prefix: String, draw_callback: Callable, key_field: String = "id") -> void:
	var alive := {}
	for entry in entries:
		if not area_roots.has(str(entry.area)): continue
		var id = str(entry[key_field])
		alive[id] = true
		var marker = nodes.get(id)
		if not is_instance_valid(marker):
			marker = Node2D.new()
			marker.name = prefix+id.replace("|","_").replace(":","_")
			area_roots[str(entry.area)].add_child(marker)
			marker.draw.connect(draw_callback.bind(marker))
			nodes[id] = marker
		elif marker.get_parent()!=area_roots[str(entry.area)]:
			marker.reparent(area_roots[str(entry.area)],false)
		marker.position = Vector2(float(entry.x),float(entry.y))
		marker.set_meta("display",entry)
		# 原实现每次视图同步都会重画（灯虫位置使用 elapsed），保留这个节拍。
		marker.queue_redraw()
	for id in nodes.keys():
		if alive.has(id): continue
		if is_instance_valid(nodes[id]): nodes[id].queue_free()
		nodes.erase(id)

func _draw_errand(marker: Node2D) -> void:
	if _art_loaded: ContentSprite.draw_variant(marker,Vector2.ZERO,art.visual_cached("scenery:errand_spot",{"usage":"map","season":_art_season()}),elapsed)

func _sync_dynamic_markers() -> void:
	var errand = state.get("errand",{})
	var errands := []
	if errand.has("find") and not errand.found and not errand.done:
		var entry: Dictionary = errand.find.duplicate()
		entry.id = "spot"
		errands.append(entry)
	_sync_marker_group(errand_nodes,errands,"Errand_",_draw_errand)
	_sync_marker_group(leaf_nodes,state.get("leaf_piles",[]).filter(func(pile): return pile.available),"Leaves_",_draw_leaves)
	_sync_marker_group(spot_nodes,state.get("search_spots",[]).filter(func(spot): return spot.available),"Spot_",_draw_spot)
	_sync_singers()
	_sync_marker_group(trap_nodes,state.get("traps",[]),"Trap_",_draw_trap)
	_sync_marker_group(lamp_nodes,state.get("lamps",[]),"Lamp_",_draw_lamp)
	_sync_marker_group(honey_nodes,state.get("honey_trees",[]),"Honey_",_draw_honey,"key")
	# 诱饵的点和树脚重合，一起排前后时会被树干盖住：排序点往下挪一点（画的位置在 _draw_honey 里挪回来）
	for bait in honey_nodes.values(): bait.position.y += HONEY_SORT

## 背包里有多少个；按主料分的成品（腌菜、果酒、果酱、刨冰、熏鱼、鱼干）问原成品时任何主料的都算（2026-11-11，同会话的 _quantity）。
func _quantity(id: String) -> int:
	var amount = 0
	var family: Array = Config.Catalog.made_family(id)
	for item in state.get("inventory",[]):
		if item.id==id or (family.size()>1 and str(item.id) in family): amount+=int(item.quantity)
	return amount

## 背包里某一档品质的数量（加工设备按品质放原料用）。
func _quantity_at(id: String, quality: int) -> int:
	var amount = 0
	for item in state.get("inventory",[]):
		if item.id==id and int(item.get("quality",0))==quality: amount+=int(item.quantity)
	return amount

func _crop_name() -> String:
	for choice in state.get("crop_choices",[]):
		if choice.crop_id==selected_crop: return str(choice.name)
	return Loc.t("ui.crop.default_radish")

## 获得物品弹出（2026-11-12 界面重设计）：背包里哪样东西变多了，左下角弹一张小卡片（图标、名字、+几个），最多叠三张，两秒多后淡出。
## 只比同一局、同一天里前后两次视图：开局、读档、过夜（结算会一下子变很多）不弹；水壶里的水不算东西。
const GAIN_SKIP = ["water"]
## 别处自己做“收进背包”的动画时（钓鱼：鱼飞进背包，野外会话 2026-11-12）：在会让东西进背包的那条命令之前 hold_gain 压住自动弹，
## 动画落地再 pop_gain 弹小卡片，不会弹两次。压住的数量用完就不再压。
var _gain_hold := {}
func hold_gain(id: String, count: int) -> void:
	_gain_hold[id] = int(_gain_hold.get(id,0))+maxi(0,count)

func pop_gain(id: String, count: int) -> void:
	_pop_gain(id,count)

var _gain_seen := {}
var _gain_key := ""
var gain_box: VBoxContainer
func _note_gains() -> void:
	var now := {}
	for item in state.get("inventory",[]): now[str(item.id)] = int(now.get(str(item.id),0))+int(item.quantity)
	var key = "%s|%d" % [started,int(state.get("day",0))]
	if started and key==_gain_key:
		var shown = 0
		for id in now:
			var more = int(now[id])-int(_gain_seen.get(id,0))
			if more>0 and _gain_hold.has(id):
				var held = mini(more,int(_gain_hold[id]))
				more -= held
				_gain_hold[id] = int(_gain_hold[id])-held
				if int(_gain_hold[id])<=0: _gain_hold.erase(id)
			if more<=0 or id in GAIN_SKIP or shown>=3: continue
			_pop_gain(str(id),more)
			shown += 1
	_gain_key = key
	_gain_seen = now

func _pop_gain(id: String, count: int) -> void:
	if hud==null: return
	if not is_instance_valid(gain_box):
		gain_box = VBoxContainer.new()
		gain_box.name = "GainBox"
		gain_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gain_box.alignment = BoxContainer.ALIGNMENT_END  # 新的在最下面，旧的往上推
		gain_box.position = Vector2(8,124)
		gain_box.size = Vector2(170,96)
		gain_box.add_theme_constant_override("separation",2)
		hud.add_child(gain_box)
	while gain_box.get_child_count()>=3:
		var old = gain_box.get_child(0)
		gain_box.remove_child(old)
		old.queue_free()
	var chip = PanelContainer.new()
	chip.name = "gain_"+id
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style = UiSkin.hi("ur_bar",7)
	if style!=null: chip.add_theme_stylebox_override("panel",style)
	var row = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",4)
	var icon = Notebook.item_icon(self,id)
	if icon!=null:
		var pic = Notebook._pic(icon,Vector2(16,16))
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pic)
	var words = _label("%s +%d" % [_item_name(id),count],10)
	words.autowrap_mode = TextServer.AUTOWRAP_OFF
	words.add_theme_color_override("font_color",HUD_INK)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	chip.add_child(row)
	gain_box.add_child(chip)
	UiMotion.pop.call_deferred(chip)
	var fade = chip.create_tween()
	fade.tween_interval(2.4)
	fade.tween_property(chip,"modulate:a",0.0,0.4)
	fade.tween_callback(chip.queue_free)

func tell(text: String, expand_inputs := true) -> void:
	message = binds.fill(text) if expand_inputs else text  # 文字里的 {动作} 换成当前键位（2026-11-09）
	message_time = clampf(2.0+message.length()*0.08,5.0,10.0)  # 长句多留几秒（2026-11-16：原来一律 5 秒）
	_push_message_toast(message,message_time)

## 底部消息栏（2026-11-18）：从屏幕左下角滑出的小纸条，最多堆叠 3 条，旧的往上推并变淡。
func _push_message_toast(text: String, ttl: float) -> void:
	if hud==null or text.is_empty(): return
	if not is_instance_valid(message_box):
		message_box = VBoxContainer.new()
		message_box.name = "MessageBox"
		message_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		message_box.alignment = BoxContainer.ALIGNMENT_END
		message_box.position = Vector2(8,224+_hud_dy)
		message_box.size = Vector2(280,92)
		message_box.add_theme_constant_override("separation",3)
		hud.add_child(message_box)
	while message_box.get_child_count()>=3:
		var old = message_box.get_child(0)
		message_box.remove_child(old)
		old.queue_free()
	var slot = Control.new()
	slot.name = "MessageToast"
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var chip = PanelContainer.new()
	chip.name = "MessageChip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style = UiSkin.hi("ur_bar",7)
	if style!=null: chip.add_theme_stylebox_override("panel",style)
	else:
		var flat = StyleBoxFlat.new()
		flat.bg_color = Color("f8eccb")
		flat.border_color = Color("9c8460")
		flat.set_border_width_all(1)
		flat.set_corner_radius_all(3)
		flat.content_margin_left = 7; flat.content_margin_right = 8; flat.content_margin_top = 3; flat.content_margin_bottom = 3
		chip.add_theme_stylebox_override("panel",flat)
	var label = _label(text,10)
	label.name = "MessageToastText"
	label.add_theme_color_override("font_color",HUD_INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font!=null and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x>260.0:
		label.custom_minimum_size = Vector2(260,0)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
	chip.add_child(label)
	slot.add_child(chip)
	chip.reset_size()
	slot.custom_minimum_size = chip.get_combined_minimum_size()
	slot.set_meta("ttl",ttl)
	slot.set_meta("fade",false)
	message_box.add_child(slot)
	_refresh_message_stack_alpha()
	if not UiMotion.reduced and chip.is_inside_tree():
		chip.position.x = -24.0
		chip.modulate.a = 0.0
		var tw = chip.create_tween()
		tw.tween_property(chip,"position:x",0.0,0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(chip,"modulate:a",1.0,0.2)

func _refresh_message_stack_alpha() -> void:
	if not is_instance_valid(message_box): return
	var n = message_box.get_child_count()
	for i in n:
		var slot = message_box.get_child(i)
		if is_instance_valid(slot):
			slot.modulate.a = clampf(1.0 - float(n - 1 - i) * 0.22, 0.56, 1.0)

func _tick_message_box(delta: float) -> void:
	if not is_instance_valid(message_box): return
	if message_time<=0.0:
		for child in message_box.get_children():
			message_box.remove_child(child)
			child.queue_free()
		return
	var changed = false
	for slot in message_box.get_children():
		if not is_instance_valid(slot): continue
		var ttl = float(slot.get_meta("ttl",0.0)) - delta
		slot.set_meta("ttl",ttl)
		if ttl<=0.0 and not bool(slot.get_meta("fade",false)):
			slot.set_meta("fade",true)
			var chip = slot.get_child(0) if slot.get_child_count()>0 else null
			if UiMotion.reduced or chip==null or not chip.is_inside_tree():
				message_box.remove_child(slot)
				slot.queue_free()
				changed = true
			else:
				var tw = chip.create_tween()
				tw.tween_property(chip,"position:x",-24.0,0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.parallel().tween_property(chip,"modulate:a",0.0,0.25)
				tw.tween_callback(slot.queue_free)
	if changed: _refresh_message_stack_alpha()

## 失败提示带上下文（2026-11-13 主管派，28 天试玩：失败常常只有一句通用话，分不清是走近谁、哪家店没开、缺什么工具）。
## 先按错误码和这一步的动作、参数补上人名、店名、营业时间、工具从哪来；再查文本表里“错误码.动作”的专用句；都没有才用 _error_text。
## 文字都在 config/localization/errors.json（err.<错误码>.<动作或场合>）。
const EconomyRules = preload("res://runtime/economy_rules.gd")
## 不带 npc_id 参数、却要走近某人的动作：找谁。
const ERROR_NPC_OF := {"chronicle_claim": "npc.fujino_sohei", "evaluation_request": "npc.fujino_sohei", "evaluation_claim": "npc.fujino_sohei"}
## 没有的工具去哪家店拿（捕虫网找榊怜司，钓竿找滨野庄吉）。
const ERROR_TOOL_SHOP := {"net": "ahu_insect_shop", "rod": "laozhou_fishing"}
var last_shop_id := ""   # 最近打开的商店：买卖失败时说是哪家店


func _error_text_for(code: String, action: String, args: Dictionary) -> String:
	if code == "npc_out_of_reach":
		var npc_id := str(args.get("npc_id", ERROR_NPC_OF.get(action, str(World.BOAT.keeper) if action == "boat_repair" else "")))
		var who: Dictionary = _character(npc_id)
		if not who.is_empty():
			var at := str(who.get("area", area))
			if at != area: return Loc.t("err.npc_out_of_reach.away", {"name": str(who.name), "place": World.area_name(at)})
			var near_key := "err.npc_out_of_reach." + action
			return Loc.t(near_key if Loc.has(near_key) else "err.npc_out_of_reach.near", {"name": str(who.name)})
	if code in ["shop_closed", "shop_location_required", "shop_keeper_away"]:
		var shop_id := "laozhou_fishing" if action == "rod_gift" else str(session.SHOP_ACTIONS.get(action, last_shop_id if action in ["buy", "sell"] else ""))
		var shop: Dictionary = EconomyRules.SHOPS.get(shop_id, {})
		if _merchant(shop_id).get("weather_closed", false):
			var hours := _shop_hours(shop)
			return Loc.t("ui.shop.fishing_weather", {"hours":str(hours.open)+"–"+str(hours.close)})
		var shop_key := "err." + code + ".shop"
		if not shop.is_empty(): return Loc.t(shop_key, _shop_hours(shop))
	if code in ["capture_net_required", "insect_locked", "tool_not_owned", "tool_required"]:
		var tool := "net" if code in ["capture_net_required", "insect_locked"] else str(args.get("tool_id", args.get("tool", "")))
		if action == "fish_start" and tool == "": tool = "rod"
		if ERROR_TOOL_SHOP.has(tool): return Loc.t("err.tool_not_owned." + tool, _shop_hours(EconomyRules.SHOPS[ERROR_TOOL_SHOP[tool]]))
	var key := "err.%s.%s" % [code, action]
	if Loc.has(key): return Loc.t(key)
	return _error_text(code)


## 店名和营业时间（几点到几点）。
func _shop_hours(shop: Dictionary) -> Dictionary:
	return {"shop": str(shop.get("name", "")), "open": "%d:%02d" % [int(shop.open) / 60, int(shop.open) % 60], "close": "%d:%02d" % [int(shop.close) / 60, int(shop.close) % 60]}


## 错误提示（2026-11-10 M0-03）：早先写的中文还在下面 _error_text_zh 的几张字典里，别的语言按文本键 err.<错误码> 查表、缺译用中文。
## 2026-11-12 起新补的不再写进字典，简中和译文都只放文本表 config/localization/errors.json（键 err.<错误码>）。
## 两边都没有的错误码：玩家只看到一句中性的话，错误码写进日志，不给玩家看。
func _error_text(code: String) -> String:
	var zh := _error_text_zh(code)
	if zh != "": return Loc.wrap("err."+code,zh)
	if Loc.has("err."+code): return Loc.t("err."+code)
	print("错误码没有配文字：",code)
	return Loc.t("errors.fallback")

func _error_text_zh(code: String) -> String:
	if HomeDecor.ERRORS.has(code): return HomeDecor.ERRORS[code]
	var villager_errors={"greenhouse_locked":"温室还没修好，门用木条钉着。","hall_unrepaired":"这里还没修好，进不去。","greenhouse_inside_required":"温室的苗床在屋里，修好温室后从温室门进去种。","pen_out_of_reach":"要站在畜栏旁边。","shop_keeper_away":"店主不在柜台，等店主回来再买。","door_locked":"门锁着。","festival_no_game":"这场节日没有小游戏。","npc_unavailable":"对方现在不方便说话。",
		"gate_locked":"关卡还没打通。","nothing_pending":"这封信没有待领的东西。","rebuy_unavailable":"现在不能补买（配方已学会，或者配方纸还在）。","boat_broken":"旧船还没修好。","boat_out_of_reach":"要走到码头。","boat_repaired":"船已经修好了。","boat_lake_locked":"天镜湖还去不了，先打通千年杉林的倒木。","scene_not_due":"现在不是演这段的时候。","scene_seen":"这段已经看过了。","unknown_scene":"没有这段剧情。","lore_out_of_reach":"要走到跟前。","unknown_lore":"这里没什么可看的。","evaluation_not_started":"三年生活评价还没开始（第 4 年春 1 日）。","office_required":"要在村务所里找村长。","nothing_stored":"村务所里没有存放的东西。","invalid_main_story":"主线记录不对。","gate_out_of_reach":"要走到跟前。","gate_already_open":"已经打通了。","story_not_due":"这段剧情现在不演。",
		"festival_joined":"今年已经参加过了。","festival_closed":"现在不在节日的时间里。","festival_out_of_reach":"要在会场正中交。","no_festival_today":"今天不过节。",
		"festival_registration_closed":"报名已经截止了。","festival_looked":"今年已经看过了。","exhibit_locked":"这一份正在节日上展着，散场后才能用。","exhibit_missing":"今年还没有交展品。","exhibit_withdrawn":"展品已经撤回换过一次了。",
		"annual_unavailable":"今年没有小节目。","annual_closed":"小节目已经收了，正式活动开始了。","annual_chosen":"今年的小节目已经选过了。",
		"stamps_missing":"五个章还没盖齐。","stamp_already":"这个章盖过了。","point_out_of_reach":"要走到跟前。","lantern_already":"这盏灯认过了。","lanterns_missing":"三盏灯还没认齐。",
		"contest_not_started":"比赛还没开始。","contest_started":"比赛已经开始了。","companion_unavailable":"对方现在不能同船。","craft_not_eligible":"只能拿自己做的料理或加工品参展。",
		"shrine_unavailable":"惊蛰宫还没修好。","already_prayed":"这里已经许过愿了。","invalid_festival_result":"填的不对，再选一次。",
		"appointment_missing":"还没约好。","appointment_not_now":"不是约好的时候。","appointment_not_here":"人还没到约好的地方。","appointment_already":"已经约好了。",
		"not_at_home":"要等对方在家的时候。","not_an_appointment":"这个心愿不用约。","wish_locked":"心级还没到。"}
	if villager_errors.has(code): return villager_errors[code]
	var pet_errors={"cannot_adopt":"第 2 天起可领养一只猫或狗，已有宠物不能再领养。","invalid_pet_or_tool":"还没有宠物，请先到田所牧场领养。","invalid_pet_care":"没有这种照料方式。","invalid_name_or_pet":"名字需要 1～32 个字，且不能全为空格。"}
	if pet_errors.has(code):return pet_errors[code]
	if code=="barn_expanded":return "牧棚已扩建，可容纳 12 只动物。"
	if code=="requires_empty_tilled_plot":return "镐子只能恢复没有作物的空耕地。"
	if code=="animal_tool_required":return "收集牛奶需要挤奶桶、羊毛需要剪刀，可在田所牧场购买。"
	var fish_errors={"fish_reward_claimed":"这份鱼谱奖励已经领取。","fish_species_required":"鱼谱登记种类还不够。","unknown_fish_milestone":"这项鱼谱奖励尚未开放。","invalid_fish_rewards":"存档中的鱼谱领奖记录无效。"}
	if fish_errors.has(code): return fish_errors[code]
	var cooking_errors={"recipe_not_learned":"请先学会这道料理。","recipe_item_required":"背包里没有这张配方。","cannot_learn":"已经学会，或这张配方尚未开放。","cannot_buy_kitchen":"这件厨具已经装好了。","kitchen_not_owned":"请先把所需厨具装进厨房。","kitchen_level":"料理台等级不足，请找森田哲夫升级房屋。","house_max":"房屋已经是最高等级。","no_benefit":"体力和生命都已满，这份食物没有增益。"}
	if cooking_errors.has(code): return cooking_errors[code]
	# 野外（2026-11-11）：扔东西、砍野树
	var outdoor_errors={"rod_cannot_bait":"竹竿挂不了饵，去滨野渔具摊买和竿。","rod_cannot_tackle":"这根竿装不了浮漂钓具，玻璃钢竿、碳素竿才能装。","rod_cannot_charm":"只有碳素竿有竿饰格。","not_rod_bait":"这不是饵。","not_rod_tackle":"这不是浮漂钓具。","not_rod_charm":"这不是竿饰。","rod_slot_taken":"这一格装着别的，先取下来再换。","rod_slot_empty":"这一格是空的。","charm_required":"身上没有这件竿饰了。","tackle_required":"身上没有这种浮漂钓具了。","rod_sold_at_stall":"钓竿不在这里升级，去滨野渔具摊买更好的竿。","tool_not_discardable":"工具不能扔。","no_wild_tree":"这里没有能砍的树。蝉时雨森林、月影竹林、千年杉林里能砍的树最多，带上斧头去那边找找。","burnt_tree":"这棵树被雷劈焦了，先把焦木砍掉。","no_burnt_tree":"这里没有焦木。"}
	if outdoor_errors.has(code): return outdoor_errors[code]
	if code=="machine_ingredient_required": return "配料不够（比如腌菜要盐），备齐再放。"
	if code=="ranch_wish_done": return "这个心愿已经完成了。"
	if code=="barn_not_repaired": return "农场还没建牧棚，先去森田木工坊建一个。"
	if code=="barn_repaired": return "牧棚已经建好了。"
	if code=="barn_site_blocked": return "农场东北角那块空地还占着东西（作物、机器、果树或铺路），先清出来才能动工。"
	if code=="sickle_required": return "谷物要用镰刀收，背包里没有镰刀。"
	if code=="kitchen_locked": return "灶台还没收拾出来，等松原莉央来信教你做菜吧。"
	if code=="not_a_charm": return "这不是护身符。"
	var words = {"cannot_pave":"这里铺不了地砖。","already_paved":"这格已经铺过地砖了。","not_paved":"这里没有铺地砖。","insect_name_too_long":Loc.t("ui.insect_name.too_long"),"invalid_insect_name":Loc.t("ui.insect_name.invalid"),"relics_moved_to_museum":"古物陈列已经搬到村里的博物馆了。","not_museum_item":"博物馆不收这件东西。","museum_closed_hours":"博物馆 10:00～17:00 开馆，周一和节日闭馆。","museum_closed":"博物馆还没开馆。","museum_donated":"这一种已经捐过了。","museum_out_of_reach":"要在博物馆服务台或这个厅的展柜前才行。","insect_locked":"要先在斗虫用品店拿到捕虫网才行。","insect_not_in_box":"这只还在捕虫笼里，先放进虫箱。","insect_box_out_of_reach":"要走到虫箱跟前才行。","cage_full":"捕虫笼满了，先放走一只或者回家放进虫箱。","insect_box_not_empty":"箱子里还有虫，先搬走再收起来。","unknown_insect_box":"找不到这个虫箱。","insect_already_there":"它已经住在这个箱子里了。","insect_box_other_group":"只能搬到同一个地方的箱子里。","insect_in_bag":"它在虫包里，先从虫包拿出来。","use_insect_move":"要打开虫箱把笼里的虫放进去。","invalid_cage_size":"这个笼子不比现在的大。","cage_locked":"大捕虫笼要房子升到 2 级后才卖。","larva_cannot_battle":"幼虫还不能斗虫，等它蜕变吧。","larva_cannot_fuse":"幼虫不能融合。","fusion_needs_max_level":"两只虫都要到 10 级才能融合。","not_a_fusion_table":"这不是融合台。","invalid_fusion_skills":"要挑满技能（双方技能合起来最多留 4 个）。","invalid_passive":"选一只虫的被动技能。","insect_busy":"这只虫正在挑战训练师。","pet_not_ready":"宠物的好感还不够。","pet_errand_limit":"今天跑腿的次数用完了。","home_inside_required":"要在家里布置。","decor_out_of_room":"放不下，靠墙或门口了。","decor_occupied":"这里已经有东西了。","nothing_here":"面前没有家具。","unknown_decor":"这不是装饰品。","feature_locked":"这个玩法还没开放，修复惊蛰宫后解锁。","gu_rule_unmet":"养蛊瓮只收同体型、同类（普通、远古、融合）、都是 1 级的成虫，传说虫不行。","gu_count":"要放 3～6 只。","gu_once":"每只虫一生只能进一次养蛊瓮。","gu_jar_sealed":"瓮已经封上了。","gu_jar_empty":"瓮是空的。","gu_jar_not_ready":"还没到开瓮的日子。","not_a_gu_jar":"这不是养蛊瓮。","duel_rule_unmet":"这只虫不合对方的出场条件。","duel_once_a_week":"这周已经斗过了，下周再来。","duel_config":"对方今天没带虫。","not_in_insect_bag":"只有虫包里的虫能去挑战，先在虫箱里把它放进虫包。","insect_bag_full":"虫包满了，去斗虫用品店换个大的。","no_insect_bag":"还没有斗虫虫包。","bag_not_larger":"已经有一样大或更大的虫包了。","already_in_bag":"已经在虫包里了。","not_in_bag":"这只虫不在虫包里。","unknown_insect_bag":"没有这种虫包。","backpack_max":"背包已经是最大的了。","empty_slot":"那一格是空的。","invalid_slot":"没有这一格。","no_errand":"今天没有街坊小事。","errand_done":"今天的小事已经办完了。","nothing_to_search":"这件小事不用寻找。","errand_out_of_reach":"不在这里，再找找线索说的地方。","errand_site_out_of_reach":"去当事人的店里交还。","errand_not_found":"东西还没找到。","altar_locked":"修好山门后祭坛才能用。","unknown_altar":"没有这座祭坛。","not_wanted_at_altar":"这座祭坛不需要这只虫，或已经供奉过同种。","no_pet_fetch":"今天宠物没叼东西回来。","not_on_board":"今天的告示板上没有这个委托。","board_taken":"这个委托今天已经接过了。","commission_limit":"最多同时接 3 个委托。","teaching_locked":"打赢榊怜司之后才能传艺。","invalid_teacher_pair":"这对师徒不合条件。","teaching_requirements":"这对师徒不合条件。","no_skill_or_inheritance_conflict":"徒弟已经有★技能，或师傅没有技能可教。","unknown_wish":"没有这个心愿。","requirements_unmet":"心愿要的东西还没备齐。","wish_locked":"好感还不够，心愿还没出现。","invalid_or_completed_wish":"这个心愿已经完成了。","no_leaves":"这里没有落叶堆。","leaves_searched":"这堆落叶已经翻过了。","leaves_out_of_reach":"走近落叶堆再翻。","no_lamp":"这里没有诱虫灯。","lamp_out_of_reach":"走近灯再说。","lamp_place_wild":"诱虫灯要摆在野外空地上。","too_many_lamps":"灯已经摆得够多了。","lamp_not_night":"19 点以后才会有虫被引来。","lamp_insect_gone":"那只虫已经不在了。","no_lamp_insect":"灯旁没有这只虫。","recipe_locked":"还没学会这个配方。","insect_box_full":"虫箱满了，先把一只放进仓库。","mine_locked":"试炼之窟还没打开：先在惊蛰宫供齐草虫之坛。","mine_floor_locked":"还没到过那一层。","not_in_mine":"不在试炼之窟里。","unknown_mine_node":"这里没有矿点。","mine_node_broken":"已经敲碎了。","pickaxe_too_weak":"镐子等级不够，先去黑川源藏那里升级。","ladder_not_found":"还没找到往下的梯子。","mine_bottom":"这里已经是最深处。","trial_not_passed":"要先打赢这一层的考验者。","trial_floor_required":"考验者在试炼之窟里等你。","gift_received":"已经收过这份礼物了。","unknown_gift":"没有这份礼物。","no_bush_today":"今天这里没有可以翻找的灌木丛。","bush_searched":"这丛灌木今天已经翻过了。","bush_out_of_reach":"走近灌木丛再翻。","nothing_revealed":"没有露出来的虫子。","insect_escaped":"虫子已经跑掉了。","tree_shaken":"这棵树今天已经摇过了。","tree_honeyed":"这棵树已经抹过诱饵了。","tree_not_honeyed":"这棵树没有抹蜜。","honey_not_ready":"刚抹上的诱饵，夜里再来看。","tree_out_of_reach":"走近树再说。","unknown_tree":"这里没有能抹蜜的树。","wager_not_allowed":"这只虫子不能押（传说虫不能押，手上至少要有 2 只虫）。","wager_only_at_start":"只能在第一场开始前押虫。","wager_once_a_day":"今天已经赢过这位训练师了，明天再来赌吧。","unknown_trainer":"没有这位训练师。","breeding_requirements":"要两只同种成虫，好感都到 30。","already_owned_by_box":"这只虫子已经在别的饲养箱里了。","breeding_box_empty":"饲养箱是空的。","not_a_breeding_box":"这不是饲养箱。","no_puddle":"这里没有积水。","puddle_scooped":"这滩积水今天已经捞过了。","puddle_out_of_reach":"走近积水再捞。","no_stone_today":"今天这里没有小石块。","stone_flipped":"这块石头已经翻过了。","stone_out_of_reach":"走近石块再翻。","greenhouse_locked":"旧温室还没修好，先去森田哲夫的工坊修复。","greenhouse_key_required":"需要温室钥匙：补完家里书架上博物笔记的山野之章就能拿到。","greenhouse_repaired":"旧温室已经修好了。","talent_locked":"技能等级还不够，或这个天赋不能选。","talent_already_chosen":"这一级的天赋已经选过了，不能更改。","not_a_chest":"这不是箱子。","chest_full":"箱子满了。","chest_item_missing":"箱子里没有这件东西。","chest_refuses_tools":"工具留在身上，不放进箱子。","chest_not_empty":"先把箱子清空再收回。","invalid_chest_item":"这件东西不能放。","machine_here":"这里已经摆了设备。","no_machine":"这里没有设备。","not_a_machine":"这不是加工设备。","machine_busy":"设备正在加工。","machine_input_unsupported":"这台设备不能加工这件东西。","machine_empty":"设备里是空的。","machine_not_ready":"还没做好，过几天再来。","no_wind_drop":"这里已经没有东西了。","order_board_out_of_reach":"走到订单板前再交货。","order_completed":"这季的大订单已经交齐了。","not_ordered":"这张订单不要这件东西。","order_item_full":"这件已经交够了。","not_a_specimen":"博物笔记不收这件东西。","specimen_donated":"这件标本已经交过了。","specimens_required":"这一章的标本还没交齐。","forage_out_of_reach":"离采集点太远了。","already_claimed":"今天已经采过了。","already_tilled":"这里已经开垦；空耕地用镐子或按 {key:restore} 可恢复。","not_cultivable":"这里不能开垦。","plot_unavailable":"需要没有作物的耕地。","wrong_season":"这种作物不适合当前季节。","out_of_season":"这种作物不适合当前季节。","already_watered":"今天已经浇过水了。","not_tilled":"先用锄头开垦。","water_full":"水壶已经装满。","insufficient_items":"背包里的东西不够：看看种子、材料或水壶里的水还有没有。","insufficient_item":"材料不足，请检查种子或水量。","insufficient_stamina":"体力不够了：拿着食物按 {use_tool} 就能吃，能补回体力，回家睡一觉会全满。","not_ready":"作物还未成熟。","inventory_full":"背包已满，请先腾出空间再试。","save_write_failed":"保存失败，当前进度仍然保留。","no_game":"请先新建或读取游戏。","out_of_reach":"请走近后再操作。","plot_out_of_reach":"请走近这块土地。","water_out_of_reach":"请走到池塘岸边补水。","home_out_of_reach":"请回到家门口操作。","season_mismatch":"这种作物不适合当前季节。","insufficient_money":"钱不够。","shop_closed":"商店现在没有营业。","shop_location_required":"请走到商店前。","shipping_location_required":"请走到出货箱旁。","category_not_accepted":"这家店不收这类物品。","locked":"这件商品还没有解锁。","shipping_quantity_limit":"出货箱已装不下这么多。","unresolved_sale_price":"这件物品不能出售。","unknown_item":"这件物品不能出售。","wrong_tool":"工具不对。","no_obstacle":"这里没有需要清理的东西。","site_out_of_reach":"请走到池塘岸边。","bait_required":"没有鱼饵了。","no_eligible_fish":"这个时间池塘里没有鱼。","session_active":"正在钓鱼。","fish_recovery_unavailable":"无法放弃这条鱼。","npc_out_of_reach":"走到对方跟前再说。","npc_unavailable":"对方现在不方便。","gift_weekly_limit":"这周已经给他送过两次礼物了。","gift_daily_limit":"今天已经送过礼了。","invalid_gift":"这件东西不能送。","placement_denied":"这里不能种：树要种在农场能耕的空地上（温室、畜栏、摊位前不行）。","pen_out_of_reach":"请走到畜栏边。","species_or_capacity":"畜栏满了。","sheep_locked":"羊暂未开放。","animal_not_ready":"还没有产物。","already_cared":"今天已经照料过了。","not_season":"现在不是这种果树结果的季节。","no_fruit":"树上还没有果子。","insufficient_hay":"干草不够。","invalid_feed_quantity":"干草槽放不下。","capture_net_required":"还没有捕虫网。去斗虫用品店找榊怜司领一把。","capture_out_of_reach":"请走近草丛。","daily_limit":"这里今天已经捉过了。","capture_hours":"这个时间没有虫子。","capture_no_species":"这种天气这里的虫子都躲起来了。","pool_unconfigured_or_unavailable":"这种天气这里的虫子都躲起来了。","invalid_insect_food":"这不是虫粮。","temple_out_of_reach":"请走到遗址前。","chapter_incomplete":"这一篇还没有完成。","mailbox_out_of_reach":"信箱在家门口。","unknown_letter":"没有这封信。","letter_read":"这封信已经拆过了。","invalid_letters":"存档中的信件记录无效。","market_gate_required":"周六早市只在完成天时篇后的周六开放。","no_festival_today":"今天没有节日。","festival_closed":"节日活动在 9:00–22:00。","festival_out_of_reach":"请到商店街广场参加。","festival_joined":"今年已经参加过了。","festival_crop_required":"请选背包里的作物参展。","festival_unavailable":"这个节日暂时不能参加。","invalid_festivals":"存档中的节日记录无效。","chapter_claimed":"这一篇已经完成了。","unknown_chapter":"这一篇还没有开放。","invalid_visited":"存档中的足迹记录无效。","invalid_chronicle":"存档中的风物志记录无效。","tool_max_or_unknown":"这件工具已经是最高级。","region_dependency":"请先修复前一处。","trial_gate":"需要先在试炼之窟到达指定层数。","gold_wish_required":"金级升级要先完成黑川源藏的 3 心心愿。","house_lv2_locked":"房子 2 级要先完成森田哲夫的 3 心心愿。","house_lv3_locked":"房子 3 级要先完成森田哲夫的 7 心心愿。","gate_tool_required":"工具还不够硬，先去黑川铁匠铺升到铜级。","gate_key_required":"打不开，得先找到能开这扇门的钥匙。","item_required":"东西还没备齐。","unknown_or_restored_region":"这一处已经修好了。","cannot_fertilize":"这块地不能施肥（已施过或已枯萎）。","invalid_fertilizer":"没有这种肥料。","unknown_fertilizer":"没有这种肥料。","old_mine_out_of_reach":"要站在九曲旧矿的矿口。","dojo_closed":"斗虫塔周二到周日 13:00～21:00 开门，周一和节日休息。","dojo_need_insect":"先去捉一只虫、放进虫包再来。","challenge_locked":"限定挑战要打到第 3 段才开。","no_withdraw_here":"这座斗虫台不能收虫。","arena_closed":"擂台赛周六 18:00～21:00 在斗虫塔。","arena_done":"这周的擂台赛你已经打完了。","cup_done":"今年的斗虫大会你已经打完了。","nothing_to_win_back":"没有能赢回来的虫（超过 7 天就要不回来了）。","win_back_first":"先把押掉的虫赢回来。","dojo_location_required":"要到商店街的斗虫塔里。","tower_wrong_floor":"要上到这一层，找这一层的守关人。","tower_floor_locked":"要先打过下面一层，才能上这一层。","tower_floor_gated":"这一层要等惊蛰宫修到那一处才开。","dojo_once_a_day":"这位守关人今天已经接过你的挑战了。","dojo_series_in_progress":"今天还有一层三局两胜没打完，先把那一层打完。","prize_needs_bag_space":"背包放不下这场的奖品，先腾出空间再来。","dojo_rank_locked":"要先打过下面一层。","dojo_gate_locked":"这一层要等惊蛰宫修到那一处才开。","match_in_progress":"比赛还没打完。","no_insect_can_fight":"没有能上场的虫（只有虫包里的成虫能上）。","trained_today":"这只虫今天已经练过了。","training_gear_missing":"家里没有这种锻炼器材。","playstyle_untrained":"这只虫还没练过这种打法。","unknown_playstyle":"没有这种打法。","decor_needs_wall":"挂件要摆在贴着后墙的地方。","decor_locked":"这件还没上架。","no_trade_offer":"他这周不想换虫。","trade_done":"这周已经和他换过了。","not_wanted_in_trade":"他想要的不是这只。","rare_condition":"这里现在没有虫。","trap_needs_cup_and_bait":"要一只陷阱杯，再带一份熟香蕉饵、蚕蛹饵或鲣节碎。","too_many_traps":"最多同时埋 3 个陷阱杯。","trap_place_wild":"这里埋不了。","no_trap":"这里没有陷阱杯。","trap_not_ready":"陷阱杯明天再来收。","trap_out_of_reach":"离陷阱杯太远了。","insect_fled":"这只虫被惊跑了，明天再来。","nothing_to_scare":"这里没有虫。","flying_insect":"飞着的虫追着网就行。","too_far_to_scare":"离得还远。","no_search_spot":"这里没什么可翻的。","search_out_of_reach":"离得太远了。","spot_searched":"今天已经翻过这里了。","old_tree_protected":"这是有树洞的老树，不能砍。","fused_cannot_fuse":"融合虫不能再融合。","amber_needs_full_set":"普通琥珀不能复苏了，要凑齐同一种远古虫的整套含虫碎块。","amber_set_incomplete":"这一套碎块还没凑齐。","amber_keep_one":"每块碎块至少留一个。","no_skill_to_learn":"现在没有能学的招。","invalid_skill_choice":"这招学不了。","skill_slots_full":"招式格满了，先选忘掉哪一招。","unknown_bout":"今天没有这一场。","watch_config":"这一场今天看不了。","decor_needs_table":"小件要摆在桌子、柜子上。","decor_blocks_path":"这样摆会挡住去床、灶台、电视或楼梯的路。","decor_on_player":"人站着的地方摆不了，面朝空地再摆。","decor_has_items":"先把上面摆的小件收起来。","decor_bad_dir":"这件不能转方向。"}
	# 这里查不到的返回空，由 _error_text 去文本表里找。
	return str(words.get(code,""))

## 只是看的窗口（结算、聊天、看信、旧记、日记、签、告示……）：底下按钮写“继续”，互动键、回车、空格也能关（2026-11-16 走查：
## 原来日记、旧记、签、告示写“取消 / 返回”，按 X、回车都关不掉）。打开后 0.3 秒内不认这几个键，免得连按翻对白时把刚弹出的窗口一下按掉。
const READ_ONLY_MODALS = ["day_report","dialogue","lore","weather","chronicle","evaluation","pause","diary","grandparents","fortune","board"]
var _modal_opened_ms := 0
func _new_modal(title: String, description: String, kind: String, on_cancel: Callable, face: Texture2D = null, paper_title := false, expand_inputs := true) -> void:
	if kind == "dialogue": _clear_chat_gestures()
	var fresh = not (is_instance_valid(modal) and modal_kind==kind)  # 同一种窗口重画（买一件、点一项）不重播打开动画
	# 重画时记下滚到哪了，画好再滚回去（2026-11-12：原来买一件东西长货单就跳回最上面）
	var keep_scroll = modal_scroll.scroll_vertical if not fresh and is_instance_valid(modal_scroll) else 0
	# 先在树外搭好再挂上（2026-11-15 买卖卡顿修复）：_modal_detached 置上时只管这一个窗口，由调用方搭完再 _attach_modal()。
	# 买卖之后分帧重开（_attach_later）时旧窗口先留着照旧显示，新窗口下一帧再换上去（见 _attach_modal）。
	var detached = _modal_detached
	_modal_detached = false
	if detached and _attach_later and is_instance_valid(modal) and modal.is_inside_tree():
		_free_modal_next()
		_modal_keep = {"modal":modal,"body":modal_body,"scroll":modal_scroll,"text":modal_text,"kind":modal_kind,"cancel":cancel_action}
	else: _close_modal()
	held_keys.clear()
	mouse_target = false
	if fresh: _modal_opened_ms = Time.get_ticks_msec()
	modal_kind = kind
	var audio = _audio()
	if audio != null and kind!="start": audio.ui("dialog_next" if kind=="dialogue" else "ui_open")
	cancel_action = on_cancel
	modal = Control.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not detached: canvas.add_child(modal)
	var shade = ColorRect.new()
	shade.color = Color(0.05,0.12,0.13,0.48)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(shade)
	_dialogue_pins = []
	if kind=="dialogue":
		# 和村民说话（2026-11-16 用户：窗口太大、快占满屏幕，“不是应该在屏幕下方有一个对话的这个框吗”）：屏幕下方一条，地图、说话的人都看得见
		shade.color = Color(0.05,0.12,0.13,0.10)
		_dialogue_box(title,description,face)
		settings.fit_window(modal)
		_modal_motion = [modal_panel,shade] if fresh else []
		if not detached:
			if not _modal_motion.is_empty(): UiMotion.open_panel(modal_panel,shade)
			_modal_motion = []
		return
	var panel = PanelContainer.new()
	# 商店窗口大一圈（2026-11-12 界面重设计）：货架三排加物品卡要一屏看全，不用滚
	var roomy = kind in ["shop","duel","season_order","journal","home_storage","cooking","ruin","naturalist","fusion"]  # 切磋面板一排虫卡、告示板委托页三张便签一排……也要大一圈（2026-11-16）
	var small = kind=="confirm"  # 确认窗口是一张小卡片（2026-11-12）
	var tall = kind=="day_report"  # 每日结算高一些（2026-11-16 走查：卖三样东西最后一行就被“继续”切掉）
	panel.position = Vector2(84,10) if roomy else Vector2(160,92) if small else Vector2(100,12) if tall else Vector2(100,37)
	panel.size = Vector2(472,340) if roomy else Vector2(320,176) if small else Vector2(440,336) if tall else Vector2(440,286)
	# 按内容收高（2026-11-16 主管：东西少的窗口不要下面空一大片）：设计高度压小，每帧按内容定滚动区高度、窗口竖着居中（_fit_modal_panel）
	var fit_content = paper_title or kind in FIT_KINDS
	if fit_content:
		panel.size.y = 100
		panel.set_meta("fit_content",true)
	# 储物箱更宽（2026-11-16 主管：下半截空，两边格子放大）：箱子、背包各 6 列大格子并排
	if kind=="home_storage":
		panel.position = Vector2(46,36)
		panel.size = Vector2(548,288)  # 背包格子多（升级后 6 排）时由 _fit_modal_panel 按内容撑高
	# 和村民说话用对话框底（左上角木牌写名字，2026-11-12）；别的窗口是大面板
	var style = UiSkin.hi("ur_dialogue") if kind=="dialogue" else null
	if style == null: style = UiSkin.hi("ur_panel")
	if style == null: style = UiSkin.box("ui_panel", 16)
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = Color("f4ecd1")
		style.border_color = Color("34585a")
		style.set_border_width_all(3)
		for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: style.set_content_margin(side,12)
	panel.add_theme_stylebox_override("panel",style)
	panel.set_meta("design_size",panel.size)
	modal.add_child(panel)
	modal_panel = panel
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation",7)
	panel.add_child(box)
	if paper_title:
		var title_label = _popup_heading(title,16)
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var title_tag = _popup_card(title_label,"ur_label")
		title_tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var title_width = title_label.get_theme_font("font").get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_label.get_theme_font_size("font_size")).x
		title_tag.custom_minimum_size.x = clampf(ceilf(title_width)+60.0,168.0,380.0)
		box.add_child(title_tag)
	else:
		box.add_child(_label(title,17))
	var text = _label(binds.fill(description) if expand_inputs else description,11)  # {动作} 换成当前键位
	if paper_title: text.add_theme_color_override("font_color",Notebook.INK)
	modal_text = text
	if kind=="grandparents" and description=="": text.visible = false  # 没有说明就不空着一行（2026-11-16 走查：标题下空一大块、最后一行要滚才看到）
	if face==null: box.add_child(text)
	else:
		# 和村民说话时左边放立绘，文字在右。
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		var pic = TextureRect.new()
		pic.texture = face
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(110,110)
		row.add_child(pic)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(text)
		box.add_child(row)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(442 if roomy else 410,20) if fit_content else Vector2(518,196) if kind=="home_storage" else Vector2(442,222) if roomy else Vector2(290,46) if small else Vector2(410,164 if face==null else 50)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED  # 不出横向滚动条（2026-11-12 用户：开场界面有滚动条）：太长的字折行
	box.add_child(scroll)
	modal_scroll = scroll
	if keep_scroll>0:
		# 正文是这个函数返回之后才加进来的：等滚动条量好长度（changed）再滚回去
		var bar = scroll.get_v_scroll_bar()
		bar.changed.connect(func(): scroll.scroll_vertical = keep_scroll,CONNECT_ONE_SHOT)
	modal_body = VBoxContainer.new()
	modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_body.add_theme_constant_override("separation",5)
	scroll.add_child(modal_body)
	# 结算、聊天、看信这类只是看的窗口，底下写“继续”（2026-11-09）；要做选择的窗口还是“取消 / 返回”。
	var leave = _button(Loc.t("ui.modal.continue" if kind in READ_ONLY_MODALS else "ui.modal.cancel")+"  ·  "+binds.key_only("interact" if kind in READ_ONLY_MODALS else "menu"),_cancel_modal)
	leave.name = "ModalLeave"
	box.add_child(leave)
	settings.fit_window(modal)
	_modal_motion = [panel,shade] if fresh and kind!="start" else []
	if not detached:
		if not _modal_motion.is_empty(): UiMotion.open_panel(panel,shade)
		_modal_motion = []

func _popup_card(content: Control, skin := "ur_card") -> PanelContainer:
	var card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var style = UiSkin.hi(skin)
	if style != null: card.add_theme_stylebox_override("panel",style)
	if skin=="ur_card":
		# 留出左上角胶带的位置，避免压住标题和内容。
		var inset = MarginContainer.new()
		inset.mouse_filter = Control.MOUSE_FILTER_PASS
		inset.add_theme_constant_override("margin_left",29)
		inset.add_theme_constant_override("margin_top",5)
		inset.add_theme_constant_override("margin_bottom",3)
		card.add_child(inset)
		inset.add_child(content)
	else:
		card.add_child(content)
	return card

func _popup_heading(text: String, size := 12) -> Label:
	var title = Notebook._ink(self,text,size)
	title.add_theme_font_override("font",Notebook.title_font())
	return title

## 长正文放进滚动区（2026-11-15 界面检查 UI-02：占卜签、斗虫塔告示的正文分好几段，放在说明里会把窗口撑出屏幕、按钮被挤出去）。
## 说明那一行藏起来，段落照旧用空行分开。
func _modal_long_text(text: String) -> void:
	if is_instance_valid(modal_text): modal_text.visible = false
	var label = _label(binds.fill(text),11)
	label.name = "LongText"
	modal_body.add_child(label)

## 窗口面板收回设计大小（2026-11-15 界面检查 UI-01）：出货箱、商店改成树外搭、分帧挂行以后，面板被撑到 900 多高
## （最小只要 276～334），下面的行和“取消 / 返回”在屏幕外、也滚不动。每帧看一眼：比“设计大小和内容最小大小里大的那个”高，就收回去，
## 多出来的行在滚动区里滚。内容本身比屏幕还高时（正文太长），面板顶到屏幕上边、高度压到屏幕内。
const FIT_KINDS := ["seeds","fertilizers","pen","pond","gate","fortune","pet"]
const FIT_MAX_BODY := 236.0
func _fit_modal_panel() -> void:
	if not is_instance_valid(modal_panel) or not modal_panel.is_inside_tree(): return
	if modal_panel.has_meta("fit_content") and is_instance_valid(modal_scroll) and is_instance_valid(modal_body):
		var want_body: float = clampf(modal_body.get_combined_minimum_size().y,20.0,FIT_MAX_BODY)
		if absf(modal_scroll.custom_minimum_size.y-want_body)>0.5: modal_scroll.custom_minimum_size.y = want_body
		modal_panel.size.y = 0.0  # 收回到内容最小高度
		modal_panel.position.y = roundf((360.0-modal_panel.get_combined_minimum_size().y)/2.0)
		if not _dialogue_pins.is_empty(): _place_dialogue_pins()
		return
	var design: Vector2 = modal_panel.get_meta("design_size",modal_panel.size)
	var want = design.max(modal_panel.get_combined_minimum_size())
	if modal_panel.size.y>want.y+0.5 or modal_panel.size.x>want.x+0.5: modal_panel.size = want
	if modal_panel.position.y+modal_panel.size.y>360.0 and modal_panel.position.y>4.0:
		modal_panel.position.y = maxf(4.0,360.0-modal_panel.size.y)
	if not _dialogue_pins.is_empty(): _place_dialogue_pins()

## 树外搭窗口（见 _new_modal）：置上 _modal_detached 再 _new_modal、往 modal_body 里加东西，最后调这个挂上去（新开的窗口这时才播打开动画）。
## 商店、出货箱这种大窗口一行行往已在树里的窗口上挂，每挂一个都要通知整串父节点；整个挂上去这一下约 5～8 毫秒（2026-11-15）。
var _modal_detached := false
var _modal_motion := []
## 买卖之后分帧重开（2026-11-15）：后续在第 5 步搭好新窗口，这一帧旧窗口照旧显示、照旧能点（_modal_keep 是它），
## 新窗口（_modal_next）第 6 步再挂上、旧的撤掉。挂上去要 5～8 毫秒，和搭窗口放在同一帧会超一帧的时间。
var _attach_later := false
var _modal_keep := {}
var _modal_next := {}
func _attach_modal() -> void:
	_modal_detached = false
	if not is_instance_valid(modal) or modal.is_inside_tree() or modal.is_queued_for_deletion(): return
	if not _modal_keep.is_empty():
		_modal_next = {"modal":modal,"body":modal_body,"scroll":modal_scroll,"text":modal_text,"kind":modal_kind,"cancel":cancel_action,"motion":_modal_motion}
		modal = _modal_keep.modal; modal_body = _modal_keep.body; modal_scroll = _modal_keep.scroll; modal_text = _modal_keep.text; modal_kind = _modal_keep.kind; cancel_action = _modal_keep.cancel
		_modal_keep = {}
		_modal_motion = []
		_tick_sync_stage = 6
		return
	canvas.add_child(modal)
	if not _modal_motion.is_empty(): UiMotion.open_panel(_modal_motion[0],_modal_motion[1])
	_modal_motion = []

## 第 6 步：撤掉旧窗口、挂上搭好的新窗口。旧窗口这期间被关掉或换了（_close_modal 会顺手扔掉没挂的新窗口）就什么都不做。
## 2026-11-15 存档越大越慢：行多的新窗口（出货箱、商店）一次挂上要十几毫秒（第 277 天的存档背包 34 格，出货箱约 15 毫秒）。
## all=false（第 6 步）：行数超过 ATTACH_ROWS 时，新窗口先不带行、隐藏着挂上，之后每帧（第 7 步）按时间挂一批行（约 6 毫秒），
## 挂完才撤掉旧窗口、显示新窗口（和原来一样一下换上，画面不空帧；这期间旧窗口照旧显示、能点）。
## all=true（整份同步、又来命令时）：剩下的一次挂完换上。
const ATTACH_ROWS := 12
const ATTACH_BUDGET_USEC := 6000
var _attach_rest := {}
func _attach_next(all: bool = true) -> void:
	if not _attach_rest.is_empty():
		_attach_more(all)
		return
	if _modal_next.is_empty(): return
	var next: Dictionary = _modal_next
	_modal_next = {}
	if not is_instance_valid(next.modal): return
	var rows: Array = next.body.get_children() if is_instance_valid(next.body) else []
	if all or rows.size() <= ATTACH_ROWS:
		_swap_in(next,false)
		return
	var rest: Array = rows
	for row in rest: next.body.remove_child(row)
	next.modal.visible = false
	canvas.add_child(next.modal)
	_attach_rest = {"next":next,"rest":rest}
	_tick_sync_stage = 7

func _attach_more(all: bool) -> void:
	var a: Dictionary = _attach_rest
	var next: Dictionary = a.next
	if not is_instance_valid(next.modal) or next.modal.is_queued_for_deletion() or not is_instance_valid(next.body):
		_drop_attach_rest()
		return
	var rest: Array = a.rest
	# 按时间挂：每帧挂到约 ATTACH_BUDGET_USEC（至少一行），行多的木工坊窗口（一百多行）也不会一帧挂太多。
	var started := Time.get_ticks_usec()
	var n := 0
	while n < rest.size() and (all or n == 0 or Time.get_ticks_usec() - started < ATTACH_BUDGET_USEC):
		next.body.add_child(rest[n])
		n += 1
	a.rest = rest.slice(n)
	if not a.rest.is_empty():
		_tick_sync_stage = 7
		return
	_attach_rest = {}
	_swap_in(next,true)

## 撤掉旧窗口、换上新窗口（attached：新窗口已经隐藏着挂在树上了）。
func _swap_in(next: Dictionary, attached: bool) -> void:
	_close_modal()
	modal = next.modal; modal_body = next.body; modal_scroll = next.scroll; modal_text = next.text; modal_kind = next.kind; cancel_action = next.cancel
	if attached: modal.visible = true
	else: canvas.add_child(modal)
	if not next.motion.is_empty(): UiMotion.open_panel(next.motion[0],next.motion[1])

func _drop_attach_rest() -> void:
	if _attach_rest.is_empty(): return
	var a: Dictionary = _attach_rest
	_attach_rest = {}
	for row in a.rest:
		if is_instance_valid(row): row.queue_free()
	if is_instance_valid(a.next.modal): a.next.modal.queue_free()

func _free_modal_next() -> void:
	_drop_attach_rest()
	if _modal_next.is_empty(): return
	if is_instance_valid(_modal_next.modal): _modal_next.modal.queue_free()
	_modal_next = {}

func _label(text: String, size: int = 11) -> Label:
	var label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",settings.ui_size(size))  # 无障碍“界面字号”（2026-11-09）
	label.add_theme_color_override("font_color",Color("294d52"))
	return label

func _close_modal() -> void:
	_free_modal_next()  # 买卖之后搭好还没换上的新窗口一起扔掉（见 _attach_next）
	_rows_fill = {}  # 第一次打开还没挂完的行不挂了
	_rows_pending = {}
	_rows_open = {}
	if modal_kind=="book" and book_page=="flyleaf": _journal_intro_finish()  # 扉页被合上也算看完
	# 虫子详情面板盖在虫箱场景上：场景关了面板跟着关（不再回调）
	if is_instance_valid(insect_detail): InsectDetail._drop(self,false)
	if not started and is_instance_valid(title_view) and modal_kind!="start": _back_to_title.call_deferred()
	if is_instance_valid(screen_keyboard):
		screen_keyboard.queue_free()
		screen_keyboard = null
	if is_instance_valid(modal):
		modal.hide()
		modal.queue_free()
	modal = null
	modal_kind = ""
	held_keys.clear()
	mouse_target = false
	_resume_guard = true

func _cancel_modal() -> void:
	# 开着虫子详情面板时取消键只关面板，回到虫箱场景
	if is_instance_valid(insect_detail):
		InsectDetail.close(self)
		return
	if modal_kind=="dialogue" and (_dialogue_finish_typing() or _dialogue_next_page()): return  # 先补全这一页，再翻页，最后一页才关
	var callback = cancel_action
	var audio = _audio()
	if audio != null: audio.ui("ui_close")
	_close_modal()
	if callback.is_valid(): callback.call()

func _confirm(title: String, body: String, on_confirm: Callable, on_cancel: Callable) -> void:
	_new_modal(title,body,"confirm",on_cancel)
	# 2026-11-12 界面重设计：确认窗口是一张小卡片，确认按钮朱红（这些确认都是做了就改不回来的：融合、赌虫、认输、新游戏……）
	var yes = _button(Loc.t("ui.confirm.yes"),on_confirm)
	yes.name = "ConfirmYes"
	for key in ["normal","hover","pressed"]:
		var red = UiSkin.hi({"hover":"ur_button_hover","pressed":"ur_button_pressed"}.get(key,"ur_button"),-1,Color(1.0,0.62,0.55))
		if red!=null: yes.add_theme_stylebox_override(key,red)
	yes.add_theme_color_override("font_color",Color("6e1d14"))
	yes.add_theme_color_override("font_hover_color",Color("6e1d14"))
	# 两颗按钮并排、确认在右（2026-11-15 界面检查 UI-38；原来确认一整行在正文里、取消一整行在底下）
	var box = modal_scroll.get_parent()
	var cancel = box.get_child(box.get_child_count()-1)
	var pair = HBoxContainer.new()
	pair.name = "ConfirmPair"
	pair.add_theme_constant_override("separation",10)
	box.remove_child(cancel)
	for b in [cancel,yes]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(b)
	box.add_child(pair)
	modal_scroll.custom_minimum_size.y = 8 if modal_body.get_child_count()==0 else modal_scroll.custom_minimum_size.y

## 标题画面（用户 2026-11-08；2026-11-09 改成照星露谷：先选存档，再新建人物）：继续最近玩的那局、开始游戏（进存档页）、退出游戏；存档只在睡觉时自动存。
## 标题画面的菜单（2026-11-12 用户看标题画面后定，主管拍板）：去掉按钮后面的底板和“自动存档”那句提示，按钮直接浮在风景上——
## 三个浮字按钮（ui/clear_farm/title_choice.gd，2026-11-13 用户选定，纸灯笼、书签两套删掉），在画面中下部横排，不挡两座神社；
## 文字走文本表：续写物语（有存档才有，排第一，进选存档页）、新的物语（建人物）、合上手账（退出）。
## 右上角两个小圆按钮：齿轮（系统设置，打开手记的设置页，只有这一页）、文字图标（语言选择小卡，真能切换，没有的语言标待定）。
## 菜单本身就是 modal（modal_kind "start"）；书签、角落按钮按名字找（title_load / title_new / title_quit / title_settings / title_language）。
func show_start_menu() -> void:
	_close_modal()
	_title_backdrop(true)
	title_ambient()
	var menu = Control.new()
	menu.name = "TitleMenu"
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(menu)
	modal = menu
	modal_kind = "start"
	cancel_action = Callable()
	modal_body = VBoxContainer.new()  # 按钮不放这里（自己摆位置）；留一个空的，别处读 modal_body 不出错
	modal_body.visible = false
	menu.add_child(modal_body)
	var saves = _save_list()
	var marks = []
	if not saves.is_empty(): marks.append(["title_load",Loc.t("ui.title.load"),Color("e9efdd"),Color("bfd3a6"),show_load_menu,str(saves[0].summary)])
	marks.append(["title_new",Loc.t("ui.title.new"),Color("f5ead9"),Color("e7c9a6"),request_new_game,""])
	marks.append(["title_quit",Loc.t("ui.title.quit"),Color("efe6ee"),Color("d8c2d6"),request_quit,""])
	var view = get_viewport_rect().size
	var title_season = str(title_view.season) if is_instance_valid(title_view) else "summer"
	var made = []
	var gap = 132.0
	var x0 = view.x/2.0-gap*(marks.size()-1)/2.0
	for i in marks.size():
		var m = marks[i]
		var mark = TitleChoice.new()
		mark.setup(str(m[1]),font,title_season,i)
		mark.name = m[0]
		mark.tooltip_text = str(m[5])
		mark.pressed.connect(_title_mark_pressed.bind(m[4]))
		menu.add_child(mark)
		mark.size = mark.custom_minimum_size
		var y = view.y*0.72
		mark.position = Vector2(round(x0+gap*i-mark.size.x/2.0),round(y))
		made.append(mark)
	for i in made.size():  # 键盘、手柄左右移动焦点
		made[i].focus_neighbor_left = made[(i-1+made.size())%made.size()].get_path()
		made[i].focus_neighbor_right = made[(i+1)%made.size()].get_path()
	# 右上角：系统设置、语言选择
	var corner = HBoxContainer.new()
	corner.name = "TitleCorner"
	corner.add_theme_constant_override("separation",6)
	menu.add_child(corner)
	# 语言按钮先藏起来（2026-11-15 界面检查 UI-03：英日只翻了一小半；《文本与输入接口》第六节第 1 条：全量翻译完再开）
	if LANGUAGE_PICKER: corner.add_child(_title_round_button("title_language","",Loc.t("ui.title.language"),show_title_languages,"文"))
	corner.add_child(_title_round_button("title_settings","icon_settings",Loc.t("ui.title.settings"),show_title_settings,""))
	corner.position = Vector2(view.x-corner.get_combined_minimum_size().x-10,8)
	if binds.last_device=="pad" and not made.is_empty(): made[0].grab_focus.call_deferred()

## 标题画面的环境声（2026-11-12 用户：鸟叫换成虫鸣，游戏以虫为主）：按标题当前的季节和时刻配，用声音会话做好的四季虫鸣。
## 春傍晚蛙声加零星蝼蛄；夏夜纺织娘、蟋蟀加远处蛙声；秋铃虫（金钟儿）、松虫；冬几乎安静（雪夜底噪）。
const TITLE_AMBIENT := {"spring": ["amb_frogs","sing_okera"], "summer": ["sing_kutsuwa","sing_emma","amb_frogs"], "autumn": ["sing_suzu","sing_matsu"], "winter": ["amb_snow"]}
func title_ambient() -> void:
	var audio = _audio()
	if audio == null: return
	audio.music("title")
	var ids: Array = TITLE_AMBIENT.get(str(title_view.season) if is_instance_valid(title_view) else "summer",["amb_night"]).duplicate()
	# 夏夜的蛙声换成远处的（声音会话 091fe18a 做的 amb_frogs_far，隔着一片田；没合进来时照旧用 amb_frogs）
	if "amb_frogs" in ids and audio.has_sound("ambient","amb_frogs_far") and str(title_view.season if is_instance_valid(title_view) else "") == "summer":
		ids[ids.find("amb_frogs")] = "amb_frogs_far"
	audio.ambient(ids)

## 冬夜标题偶尔一声虫鸣（声音会话做的 winter_chirp，很轻、两个变体轮着放）：每隔 20～40 秒一声，title_view 每帧调。
var _title_chirp_wait := 25.0
func title_chirp_tick(delta: float) -> void:
	_title_chirp_wait -= delta
	if _title_chirp_wait > 0.0: return
	_title_chirp_wait = randf_range(20.0,40.0)
	var audio = _audio()
	if audio != null and audio.has_sfx("winter_chirp"): audio.sfx("winter_chirp")

## 角落的小圆按钮（木纽扣样子，悬停放大扫光）：图标贴图或一个字形图标。
func _title_round_button(id: String, icon_name: String, tip: String, callback: Callable, glyph: String) -> Button:
	var b = Button.new()
	b.name = id
	b.custom_minimum_size = Vector2(24,24)
	b.focus_mode = Control.FOCUS_ALL
	b.tooltip_text = tip
	if icon_name!="" and UiSkin.tex(icon_name)!=null:
		b.icon = UiSkin.tex(icon_name)
		b.expand_icon = true
	else:
		b.text = glyph
		b.add_theme_font_override("font",font)
		b.add_theme_font_size_override("font_size",12)
		b.add_theme_color_override("font_color",Color("3b3326"))
	for key in ["normal","hover","pressed","focus"]:
		var round_style = UiSkin.hi({"hover":"ur_round_hover","pressed":"ur_round_pressed"}.get(key,"ur_round"))
		if round_style==null:  # 没有木纽扣贴图时：淡色圆纸片
			var flat = StyleBoxFlat.new()
			flat.bg_color = Color("f3ead2") if key!="hover" else Color("fff6dc")
			flat.border_color = Color("8a6a45")
			flat.set_border_width_all(1)
			flat.set_corner_radius_all(12)
			flat.set_content_margin_all(3)
			round_style = flat
		b.add_theme_stylebox_override(key,round_style)
	b.pressed.connect(callback)
	UiMotion.lively(b)
	return b

## 点书签：翻纸声，过一点点再做事（让抽出、缩一下的动作看得到）。
func _title_mark_pressed(callback: Callable) -> void:
	var a = _audio()
	if a!=null: a.ui("ui_page")
	if UiMotion.reduced: callback.call()
	else: get_tree().create_timer(0.12).timeout.connect(callback)

## 标题画面的系统设置：打开手记的设置页（开局前只有这一页、不出别的页签），合上回到标题。
func show_title_settings() -> void:
	var a = _audio()
	if a!=null: a.ui("ui_page")
	Notebook.open(self,"settings")
	cancel_action = show_start_menu

## 语言选择小卡（右上角）：列出文本表里有的语言（每种用它自己的文字写），当前那个打勾；点一下立刻切换、记住、标题重画。
## 还没有的语言（繁體中文、한국어）灰着标“待定”。
const PENDING_LANGUAGES := [["zh_hant","繁體中文"],["ko","한국어"]]
## 标题画面放不放语言按钮：英文、日文全量翻完（M3-08）再改成 true；show_title_languages、set_language 留给测试和开发用。
const LANGUAGE_PICKER := false
func show_title_languages() -> void:
	if modal_kind!="start" or not is_instance_valid(modal): return
	var old = modal.get_node_or_null("LanguageCard")
	if old!=null:
		old.queue_free()
		return
	var card = PanelContainer.new()
	card.name = "LanguageCard"
	var style = UiSkin.hi("ur_card")
	if style!=null: card.add_theme_stylebox_override("panel",style)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation",3)
	card.add_child(col)
	for lang in Loc.languages():
		var id = str(lang.id)
		var b = _button(("✓ " if id==Loc.language else "　")+str(lang.name),_title_pick_language.bind(id))
		b.name = "lang_"+id
		col.add_child(b)
	for lang in PENDING_LANGUAGES:
		var b = _button("　%s（%s）" % [lang[1],Loc.t("ui.title.pending")],func(): pass)
		b.name = "lang_"+str(lang[0])
		b.disabled = true
		col.add_child(b)
	modal.add_child(card)
	card.reset_size()
	var view = get_viewport_rect().size
	card.position = Vector2(view.x-card.size.x-10,38)
	UiMotion.pop(card)

func _title_pick_language(id: String) -> void:
	set_language(id)
	if is_instance_valid(title_view) and title_view.title_label!=null: title_view.refresh_title()  # 换语言：标题字图或字跟着换
	show_start_menu()

## 开局前关掉别的窗口（设置页、存档页、建人物页被关掉）而没有新窗口时，回到标题菜单。
func _back_to_title() -> void:
	# 开场动画正在放时不重搭标题菜单（2026-11-16 走查：原来“新的物语 / 合上手记”和齿轮整段浮在开场动画上，标题曲还把开场配乐顶掉）
	if started or is_instance_valid(modal) or is_instance_valid(opening_view) or not is_instance_valid(title_view): return
	show_start_menu()

## 标题画面的背景和界面：没开局时收起游戏界面、垫上背景；开局或读档后撤掉。
var title_view = null
func _title_backdrop(on: bool) -> void:
	if hud != null: hud.visible = not on
	if on and not is_instance_valid(title_view) and canvas != null:
		title_view = preload("res://ui/clear_farm/title_view.gd").new()
		canvas.add_child(title_view)
		canvas.move_child(title_view,0)
		title_view.setup(self)
	elif not on and is_instance_valid(title_view):
		title_view.queue_free()
		title_view = null

## 开场动画的片尾标题卡（2026-11-12 和主线会话对好：开场演完“第一晚屋里灯暗”或被跳过后调）：把会动的分层标题画面当片尾标题，
## 黑里淡入、标题字《流萤村物语》亮起，停 seconds 秒（配 op_title 结尾那段，音乐由开场那边放），不出菜单按钮；点一下或按任意键提前结束。
## 结束时淡到黑、收掉，再调 on_done（主线会话接着淡入游戏，之后照旧是虫子画风提醒和种子袋便签）。放的时候游戏界面收起来，结束恢复。
var title_card = null
func play_title_card(on_done: Callable, seconds: float = 7.0) -> void:
	if is_instance_valid(title_card): title_card.queue_free()
	if hud != null: hud.visible = false
	var card = preload("res://ui/clear_farm/title_view.gd").new()
	card.name = "TitleCard"
	canvas.add_child(card)
	title_card = card
	card.setup(self,true)
	card.play_card(seconds,_title_card_done.bind(card,on_done))

func _title_card_done(card, on_done: Callable) -> void:
	if is_instance_valid(card): card.queue_free()
	title_card = null
	if hud != null: hud.visible = started
	if on_done.is_valid(): on_done.call()

## 暂停就是打开手账（用户 2026-11-08 把暂停菜单并进手账）；还没开局时是标题画面。
func show_pause_menu() -> void:
	if not started:
		show_start_menu()
		return
	show_menu()

func _settings_path() -> String: return save_root+"settings.cfg"

## 设置文件（存档旁边的 settings.cfg，不进存档）：键位、手柄、画面、声音、无障碍、文字速度、斗虫断肢。没有文件时全是默认。
func _load_settings() -> void:
	var config = ConfigFile.new()
	var found = config.load(_settings_path())==OK
	binds.load_from(config)
	settings.load_from(config)
	UiMotion.reduced = bool(settings.get_value("reduce_motion"))
	InsectLook.set_look(str(settings.get_value("insect_look")))
	guide.load_from(config)
	# 语言（2026-11-10 M0-03）：存在 settings.cfg 的 ui/language；不认识的退回简中。
	# 语言选项藏着时一律用简中（以前切过英文、日文的设置文件不至于卡在没翻完的语言里出不来）
	if not LANGUAGE_PICKER or not Loc.set_language(str(config.get_value("ui","language",Loc.SOURCE))): Loc.set_language(Loc.SOURCE)
	if found:
		show_gore = bool(config.get_value("battle","gore",true))
		var audio = _audio()
		if audio != null:
			for bus in VOLUME_BUSES: audio.set_volume(bus,float(config.get_value("audio",bus,audio.volumes.get(bus,0.8))))
		if bool(config.get_value("display","fullscreen",false)): _apply_fullscreen(true)
		text_speed = float(config.get_value("ui","text_speed",text_speed))
		battle_speed = clampi(int(config.get_value("battle","speed",battle_speed)),1,3)
	settings.apply_display(self)
	view_zoom = _user_zoom()  # 上次的缩放（旧设置里的 view_preset 不认，读到也不管）

## 文字速度（2026-11-09）：剧情和聊天逐字出字一秒几个字，0 是一下全出；设置页点一下换一档。
const TEXT_SPEEDS = [[20.0,"慢"],[32.0,"中"],[60.0,"快"],[0.0,"一下全出"]]
const TEXT_SPEED_KEYS = [[20.0,"ui.settings.speed.slow"],[32.0,"ui.settings.speed.medium"],[60.0,"ui.settings.speed.fast"],[0.0,"ui.settings.speed.instant"]]
var text_speed := 32.0
func text_speed_name() -> String:
	for row in TEXT_SPEED_KEYS:
		if absf(float(row[0])-text_speed)<0.5: return Loc.t(str(row[1]))
	return Loc.t("ui.settings.speed.medium")

func _cycle_text_speed() -> void:
	step_text_speed(1,true)

## 文字速度往前、往后一档；wrap 为 true 时到头转回第一档（旧的“点一下换一档”）。
func step_text_speed(direction: int, wrap := false) -> void:
	var at = 1
	for i in TEXT_SPEEDS.size():
		if absf(float(TEXT_SPEEDS[i][0])-text_speed)<0.5: at = i
	var next = posmod(at+direction,TEXT_SPEEDS.size()) if wrap else clampi(at+direction,0,TEXT_SPEEDS.size()-1)
	text_speed = float(TEXT_SPEEDS[next][0])
	_save_setting("ui","text_speed",text_speed)
	_refresh_settings_page()

func _save_setting(section: String, key: String, value) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_root))
	var config = ConfigFile.new()
	config.load(_settings_path())
	config.set_value(section,key,value)
	config.save(_settings_path())

## 键位、画面、无障碍整组写回设置文件（别的节保留）。
func save_settings() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_root))
	var config = ConfigFile.new()
	config.load(_settings_path())
	binds.save_to(config)
	settings.save_to(config)
	guide.save_to(config)
	if config.has_section_key("display","view_preset"): config.erase_section_key("display","view_preset")  # 2026-11-15 试过的镜头三版开关，已去掉
	config.save(_settings_path())

## 设置页开着就重画（滚动位置留着）。
func _refresh_settings_page() -> void:
	if modal_kind=="book" and book_page=="settings" and is_instance_valid(modal):
		var at: int = FocusNav.index_of(modal,FocusNav.current(modal)) if kb_nav or binds.last_device=="pad" else -1
		_book_show("settings")
		if at>=0 and is_instance_valid(modal): FocusNav.focus_index(modal,at)

## 手账重画一页：开局后走 show_menu；标题画面（开局前 show_menu 直接返回）里只有设置页，直接重画并保住“合上回标题”的动作。
func _book_show(page: String) -> void:
	if started:
		show_menu(page)
		return
	if page!="settings": return
	var back = cancel_action
	Notebook.open(self,page)
	cancel_action = back

## 换语言（M0-03）：立刻生效并存进设置文件；界面上只有接进文本表的文字会变，其余还是简中（全量翻译归 M3-08）。
func set_language(id: String) -> bool:
	if not Loc.set_language(id): return false
	_save_setting("ui","language",id)
	_hud_static_key = []
	_hud_dirty = true
	for control in hud_tools:
		if control.has_meta("text_key"): control.text = Loc.t(control.get_meta("text_key"))
	match modal_kind:
		"start": show_start_menu()
		"fusion": show_fusion(fusion.plot,false)
		"fusion_book": _show_fusion_book()
		"insects": show_insects()
		"insect_overview": show_insect_overview()
		"amber": show_amber()
	if is_instance_valid(insect_detail): InsectDetail._fill(self)
	if is_instance_valid(title_view) and title_view.title_label!=null: title_view.refresh_title()
	_refresh_settings_page()
	return true

## 设置：斗虫里断肢飞出、体液飞溅的画面可以关掉（用户 2026-11-01）；只改画面，断肢规则照常。
func _toggle_gore() -> void:
	show_gore = not show_gore
	_save_setting("battle","gore",show_gore)
	_refresh_settings_page()

## 设置：音量（2026-11-09 改成能加能减，每次 10%，另加总音量），存进 settings.cfg 的 audio 一节。
const VOLUME_BUSES = ["Master","Music","Ambient","SFX","UI"]
func step_volume(bus: String, direction: int) -> void:
	var audio = _audio()
	if audio == null: return
	var next = clampf(snappedf(float(audio.volumes.get(bus,0.8))+0.1*direction,0.1),0.0,1.0)
	audio.set_volume(bus,next)
	_save_setting("audio",bus,next)
	_refresh_settings_page()

## 旧入口（点一下降一档，到 0 转回 100%），留给旧测试和手柄快捷用。
func _cycle_volume(bus: String) -> void:
	var audio = _audio()
	if audio == null: return
	var now = float(audio.volumes.get(bus,0.8))
	if now<=0.05: step_volume(bus,10)
	else: step_volume(bus,-2)

## 设置：全屏或窗口（2026-11-08 手账的设置页）。
var fullscreen = false
func _toggle_fullscreen() -> void:
	_apply_fullscreen(not fullscreen)
	_save_setting("display","fullscreen",fullscreen)
	_refresh_settings_page()

func _apply_fullscreen(on: bool) -> void:
	fullscreen = on
	if DisplayServer.get_name()=="headless": return
	get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED
	if not on: settings.apply_display(self)

## 设置页改一项：存值、立刻生效、存文件、重画设置页（2026-11-09）。
func set_option(key: String, value) -> void:
	settings.set_value(key,value)
	_apply_option(key)
	save_settings()
	_refresh_settings_page()

## 改设置但不重画设置页（滑块拖动时用：重画会把正在拖的滑块换掉）。
func set_option_quiet(key: String, value) -> void:
	settings.set_value(key,value)
	_apply_option(key)
	save_settings()

func step_option(key: String, choices: Array, direction: int) -> void:
	set_option(key,GameSettings.step_in(choices,settings.get_value(key),direction))

## 虫子画风（用户 2026-11-12 定：所有虫做写实、可爱两版）：设置页、第一次进游戏的提醒窗都走这里，存起来下次不再问，立刻生效。
var _insect_look_then := Callable()  # 提醒窗选完以后接着做的事（开新游戏：演开场）
func set_insect_look(value: String) -> void:
	set_option("insect_look","cute" if value=="cute" else "real")
	if modal_kind=="insect_look": _close_modal()
	if _insect_look_then.is_valid():
		var next = _insect_look_then
		_insect_look_then = Callable()
		next.call_deferred()

## 第一次进游戏时问一次：游戏里虫很多，怕虫可以换成可爱版。玩家选过（设置里有值）就不再问。
## 从菜单开新游戏、读档进游戏时记下 insect_look_due；开场演完、第一次能走动时弹（_maybe_ask_insect_look），排在第一条便签前面，答完才出便签。
## 测试、工具直接调 start_new_game 不问（insect_look_due 只在菜单开新游戏、读档时记）。
var insect_look_asked := false
var insect_look_due := false
var _insect_look_from := 0.0
func _maybe_ask_insect_look() -> void:
	if not InsectLook.enabled: return  # 可爱版暂停（2026-11-22）：不问
	if not insect_look_due or insect_look_asked or not started or str(settings.get_value("insect_look"))!="": return
	if DisplayServer.get_name()=="headless": return  # 无界面运行（自动测试）不弹，和开场动画一样
	if is_instance_valid(modal) or is_paused() or _tips_held() or overview: return
	if elapsed<_insect_look_from: return  # 醒来 6 秒后才问（这 6 秒里 insect_look_due 已经是真，便签会等它问完再出）
	# 正按着方向键、工具键时不弹，等松手站住再问（2026-11-16 走查：原来走到一半弹出来把人停住，还得松手重按）
	if player.moving or not held_keys.is_empty() or not pad_held.is_empty(): return
	ask_insect_look()

func ask_insect_look() -> void:
	insect_look_asked = true
	_new_modal(Loc.t("ui.insect_look.title"),Loc.t("ui.insect_look.body"),"insect_look",set_insect_look.bind("real"))
	# 底下那颗“取消 / 返回”不要：两张卡片就是两个选择；按 Esc 当“保持写实”
	var bottom = modal_body.get_parent().get_parent().get_child(-1)
	if bottom is Button: bottom.visible = false
	var row = HBoxContainer.new()
	row.name = "insect_look_choices"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",14)
	for pick in [["real","res://assets/items/insect_v3/insect_v3_001_icon.png","ui.insect_look.keep"],["cute","res://assets/ui/ur_look_cute.png","ui.insect_look.switch"]]:
		var card = Button.new()
		card.name = "insect_look_"+str(pick[0])
		card.custom_minimum_size = Vector2(150,124)
		card.focus_mode = Control.FOCUS_ALL
		for key in ["normal","hover","pressed","focus"]:
			var style = UiSkin.hi("ur_item_card",-1,Color(1.0,0.95,0.78) if key in ["hover","focus"] else Color.WHITE)
			if style!=null: card.add_theme_stylebox_override(key,style)
		var column = VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		column.offset_top = 24
		column.offset_bottom = -8
		card.add_child(column)
		var pic = Notebook._pic(load(str(pick[1])) if ResourceLoader.exists(str(pick[1])) else null,Vector2(64,64))
		column.add_child(pic)
		var words = _label(Loc.t(str(pick[2])),12)
		words.autowrap_mode = TextServer.AUTOWRAP_OFF
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_theme_color_override("font_color",HUD_INK)
		column.add_child(words)
		card.pressed.connect(set_insect_look.bind(str(pick[0])))
		UiMotion.lively(card,false)
		row.add_child(card)
	modal_body.add_child(row)
	modal_body.add_child(_label(Loc.t("ui.insect_look.later"),9))

func toggle_option(key: String) -> void:
	set_option(key,not bool(settings.get_value(key)))

func _apply_option(key: String) -> void:
	match key:
		"window_size","pixel_snap","vsync","fps_cap": settings.apply_display(self)
		"ui_scale": settings.apply_ui_scale(self)
		"reduce_motion": UiMotion.reduced = bool(settings.get_value("reduce_motion"))
		"view_scale":
			view_zoom = _user_zoom()
			_update_camera()
		"insect_look": InsectLook.set_look(str(settings.get_value("insect_look")))
		"reduce_flash":
			if weather_fx != null: weather_fx.flash_scale = 0.12 if settings.get_value("reduce_flash") else 1.0
			if is_instance_valid(battle_canvas) and battle_canvas is BattleShow: battle_canvas.flash_scale = 0.15 if settings.get_value("reduce_flash") else 1.0
		"screen_shake":
			for c in [battle_canvas,fishing_canvas]:
				if is_instance_valid(c): c.shake_scale = 1.0 if settings.get_value("screen_shake") else 0.0
			if camera != null and not settings.get_value("screen_shake"): camera.offset = Vector2.ZERO
		"color_mode":
			if grid_overlay != null: grid_overlay.queue_redraw()
			_hud_static_key = []
		"walk_toggle": walk_latched = false

## 设置页的键盘操作：返回 true 表示这个键用掉了。按钮平时不抢焦点，第一次按方向键、Tab、回车、空格才落到第一个控件；
## 之后上下左右按位置挪、Tab 往后（Shift+Tab 往前）、回车或空格按下（按钮自己处理）。窗口重画后焦点接回原位置（_refresh_settings_page）。
var kb_nav := false
func _settings_key_nav(event: InputEventKey) -> bool:
	if not is_instance_valid(modal) or modal_kind!="book": return false
	var key: int = event.physical_keycode
	var side := -1
	if key==KEY_TAB: side = SIDE_TOP if event.shift_pressed else SIDE_BOTTOM
	elif key==KEY_UP or binds.has_key("move_up",key): side = SIDE_TOP
	elif key==KEY_DOWN or binds.has_key("move_down",key): side = SIDE_BOTTOM
	elif (key==KEY_LEFT or binds.has_key("move_left",key) or key==KEY_RIGHT or binds.has_key("move_right",key)) and FocusNav.current(modal) is Range:
		# 焦点在滑块上：左右键调值（2026-11-16 缩放滑块）
		var r: Range = FocusNav.current(modal)
		r.value += r.step*(1 if (key==KEY_RIGHT or binds.has_key("move_right",key)) else -1)
		kb_nav = true
		return true
	elif key==KEY_LEFT or binds.has_key("move_left",key): side = SIDE_LEFT
	elif key==KEY_RIGHT or binds.has_key("move_right",key): side = SIDE_RIGHT
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and FocusNav.current(modal)==null: side = SIDE_BOTTOM  # 还没有焦点：先落到第一个
	if side<0: return false
	kb_nav = true
	if key==KEY_TAB and FocusNav.current(modal)!=null:
		var list := FocusNav.focusables(modal)
		var at := list.find(FocusNav.current(modal))
		FocusNav.focus(list[posmod(at+(-1 if event.shift_pressed else 1),list.size())])
	else: FocusNav.move(modal,side)
	return true

## 设置页改键：开始等新键、改成功、处理冲突、恢复默认（2026-11-09）。
var settings_note = ""
func begin_rebind(device: String, action: String, slot: int) -> void:
	rebinding = {"device":device,"action":action,"slot":slot}
	bind_conflict = {}
	settings_note = ""
	held_keys.clear()
	pad_held.clear()
	_refresh_settings_page()

func cancel_rebind() -> void:
	rebinding = {}
	bind_conflict = {}
	_refresh_settings_page()

func _capture_binding(device: String, code) -> void:
	var r = rebinding
	if r.is_empty(): return
	if device=="keys" and code==KEY_ESCAPE:
		cancel_rebind()
		return
	if device!=str(r.device): return
	rebinding = {}
	settings_note = ""
	if device=="keys" and code in [KEY_BACKSPACE,KEY_DELETE]:
		if binds.clear(device,r.action,r.slot): save_settings()
		else: settings_note = Loc.t("ui.settings.need_menu_key")
	else:
		var res = binds.bind(device,r.action,r.slot,code)
		if str(res.get("conflict",""))!="":
			bind_conflict = {"device":device,"action":r.action,"slot":r.slot,"code":code,"other":res.conflict}
		elif res.get("ok",false):
			save_settings()
	_refresh_settings_page()

## 冲突时选“互换”：两个动作交换这个键。
func resolve_conflict(swap: bool) -> void:
	var c = bind_conflict
	bind_conflict = {}
	if swap and not c.is_empty():
		var res = binds.bind(c.device,c.action,int(c.slot),c.code,true)
		if res.get("ok",false):
			settings_note = Loc.t("ui.settings.swapped_binding", {"action": InputBindings.action_name(str(c.other))})
			save_settings()
	_refresh_settings_page()

func reset_bindings(device: String) -> void:
	if device=="pad": binds.reset_pad()
	else: binds.reset_keys()
	rebinding = {}
	bind_conflict = {}
	settings_note = Loc.t("ui.settings.reset_pad_done" if device=="pad" else "ui.settings.reset_key")
	held_keys.clear()
	pad_held.clear()
	save_settings()
	_refresh_settings_page()

func reset_display_access(group: String) -> void:
	if group=="display" and fullscreen:  # 画面恢复默认也回到窗口模式（默认是窗口）
		_apply_fullscreen(false)
		_save_setting("display","fullscreen",false)
	for k in GameSettings.DEFAULTS:
		if GameSettings.DEFAULTS[k][0]==group:
			settings.set_value(k,GameSettings.DEFAULTS[k][1])
			_apply_option(k)
	save_settings()
	_refresh_settings_page()

## 声音页“恢复默认”：五条音量回到出厂值。
func reset_sound() -> void:
	var audio = _audio()
	if audio == null: return
	for bus in VOLUME_BUSES:
		var v := float(audio.DEFAULT_VOLUME.get(bus,0.8))
		audio.set_volume(bus,v)
		_save_setting("audio",bus,v)
	_refresh_settings_page()

## 其他页“恢复默认”：文字速度回到中、斗虫断肢体液回到显示。
func reset_other() -> void:
	text_speed = 32.0
	show_gore = true
	_save_setting("ui","text_speed",text_speed)
	_save_setting("battle","gore",show_gore)
	_refresh_settings_page()

func step_deadzone(direction: int) -> void:
	binds.deadzone = clampf(snappedf(binds.deadzone+0.1*direction,0.1),0.2,0.8)
	save_settings()
	_refresh_settings_page()

## 新游戏不选存档位（用户 2026-11-08）：标题画面直接开一局，存进一个新文件；玩到一半开新局先确认。
## 2026-11-12 用户通过第二版样张：先选人物（左男右女），再创建人物（起名、农场名、跳过开场动画），见 start_book.gd。
func request_new_game() -> void:
	StartBook.hero_back = show_load_menu if modal_kind=="load" else show_start_menu if not started else show_menu.bind("exit")
	if started: _confirm(Loc.t("ui.game.new_title"),Loc.t("ui.game.new_desc"),show_choose_hero,show_menu.bind("exit"))
	else: show_choose_hero()

## 选人物页（左男右女，选中的原地走、草地亮一圈）。
func show_choose_hero() -> void:
	StartBook.hero(self)

## 创建人物页（2026-11-09 起名字必填最多 8 个字、农场名选填最多 10 个字，不填叫“流萤农场”（2026-11-16 改，原“清透农场”是内部代号）；2026-11-12 改成本子样式，男女在前一页选）。
func show_create_character() -> void:
	StartBook.create(self)

func _pick_gender(g: String) -> void:
	create_gender = g
	if is_instance_valid(create_preview): create_preview.show_gender(g)
	var audio = _audio()
	if audio != null and modal_kind=="hero": audio.ui("ui_page")
	StartBook.refresh_hero(self)

func _confirm_create() -> void:
	var nm = create_name_edit.text.strip_edges() if is_instance_valid(create_name_edit) else ""
	if nm == "":
		if is_instance_valid(create_hint): create_hint.text = Loc.t("ui.create.need_name")
		return
	var farm_name = create_farm_edit.text.strip_edges() if is_instance_valid(create_farm_edit) else ""
	pending_profile = {"name":nm,"gender":create_gender,"farm":farm_name}  # 不填存空字符串＝默认名，显示时按当前语言翻（主管 2026-11-10）
	_start_with_opening()

## 档案 §1: food in hand is eaten and a recipe learned; other items only explain themselves.
## 镰刀（2026-11-12 开局与玩法解锁，暂定）：拿着镰刀左键割面前的杂草、草丛、树苗，1 点体力、出纤维 0～1；
## 割草蹦虫由会话按“割草”捉法算（蹦出来的虫在脚边蹦 5 秒，按互动键捉）。新农场开局摆了杂草草丛（地图会话 7cf206638）；野外的草丛走翻草丛那套。
const SICKLE := "tool_05_1"
func _sickle(tile: Vector2i) -> Dictionary:
	# 拿镰刀对着熟了的谷物：割一下收一片（3×3）（2026-11-12）。
	var grain: Dictionary = plots.get(Map.plot_id(tile),{}) if area==World.FARM else {}
	if not grain.is_empty() and session.is_grain_crop(str(grain.get("crop",""))) and grain.get("stage")=="harvest":
		if not _within_reach(tile):
			tell(Loc.t("ui.use.too_far"))
			return {"ok":false,"error":"out_of_reach"}
		return _command("harvest",{"plot_id":grain.id})
	# 种下的野树还是冒芽、小苗的时候镰刀也能除掉（2026-11-15 照星露谷，总表 wild_growth.stage_rows）
	var sprout = _tree_key_at(tile)
	if sprout!="" and SICKLE in WorldObjects.wild_stage_rule(str(state.get("wild",{}).get(sprout,{}).get("stage",""))).get("tools",[]): return _chop_tree_key(sprout,tile)
	var obstacle = Map.obstacle_at(tile,cleared) if area==World.FARM else ""
	if obstacle=="" or not Map.tool_fits(obstacle,"tool_05_1"):
		tell(Loc.t("ui.tool.sickle_only"))
		return {"ok":false,"error":"wrong_tool" if obstacle!="" else "no_obstacle"}
	if not _within_reach(tile):
		tell(Loc.t("ui.use.too_far"))
		return {"ok":false,"error":"out_of_reach"}
	return _command("clear_obstacle",{"plot_id":Map.plot_id(tile),"tool_id":SICKLE})

## 吃东西的动作（2026-11-13 主管转用户：拿着食物按使用键要有吃的动作）：转向镜头，拿起、举到嘴边、咬两口、嚼、吞下、拍肚子，约 1.5 秒，
## 走 prop.gd 干活动作那一套（播的时候不能走、不能做别的），食物小图画在手上（prop.eat_icon），咬一口时嘴边冒碎屑；
## 最后一帧开头才发 eat 命令结算体力，飘“体力 +N”。没有吃东西的图、或者吃了没好处（体力生命都满又不是加成料理，会话会拒绝）就照旧直接吃。
## 音效（声音会话 2026-11-13 接口）：播动作时把 audio.eat_cues_external 设成 true，在“咬一口”“吞下”（prop.gd 帧表 eat 的 events）和“吃完”那一刻
## 调 eat_bite(物品)、eat_swallow()、eat_done(体力加生命的回复量，大于 0 才响)；不播动作时设成 false，由 audio_manager 自己排。
func _start_eat(item) -> Dictionary:
	var id = str(item.id)
	var quality = int(item.quality)
	var a = _audio()
	# 喝的（茶、果汁、牛奶等，和音效同一个认法）用喝的那套动作；没有喝的图就用吃的那套
	var act = "drink" if a!=null and a.food_kind(id)=="drink" and player.hero.has("work_drink") else "eat"
	if not player.hero.has("work_" + act) or _eat_no_benefit(id):
		# 不播动作：吃东西的音效由 audio_manager 照它自己排的时间放
		if a!=null: a.eat_cues_external = false
		return _command("eat",{"item_id":id,"quality":quality})
	# 播动作：咬一口、吞下、吃完的音效由动作的时间点来调（声音会话 2026-11-13 接口）
	if a!=null: a.eat_cues_external = true
	eating_id = id
	var visual = _art_visual(_art_id("item",id),{"usage":"map"})
	if visual.is_empty(): visual = _art_visual(_art_id("item",id),{"usage":"icon"})
	player.eat_icon = ContentSprite.icon_texture(visual) if not visual.is_empty() else null
	player.facing = Vector2.DOWN
	_hero_play(act,func(): _finish_eat(id,quality))
	return {"ok":true,"pending":true}

var eating_id := ""

func _eat_no_benefit(id: String) -> bool:
	if Config.dish_foods().has(id) and not Config.dish_foods()[id].buff.is_empty(): return false
	return int(state.get("stamina",0))>=int(state.get("max_stamina",100)) and float(state.get("hp",100))>=float(state.get("max_hp",100))

func _finish_eat(id: String, quality: int) -> void:
	player.eat_icon = null
	var done = _command("eat",{"item_id":id,"quality":quality})
	if not done.get("ok",false): return
	var gain = int(done.get("result",{}).get("stamina_gain",0))
	if gain>0: _float_text(Loc.t("ui.stamina.gain_float", {"n": gain}),player.position+Vector2(0,-40))
	var a = _audio()
	if a!=null: a.eat_done(float(gain)+maxf(0.0,float(done.get("result",{}).get("health_gain",0.0))))

func _on_hero_event(tool_id: String, event: String) -> void:
	if tool_id=="scythe" and event=="swish":  # 镰刀挥起那一下的破风声（2026-11-16 用户：配一声“唰”）
		var sa = _audio()
		if sa!=null: sa.sfx("net_swing")
		return
	if not tool_id in ["eat","drink"]: return
	var a = _audio()
	if event=="bite":
		var at: Vector2 = player.eat_hand_point(player.action_frame())
		if tool_id=="eat" and at!=Vector2.INF and player.get_parent()!=null: HitFx.spawn(player.get_parent(),player.position+at,"crumb")
		if a!=null: a.eat_bite(eating_id)
	elif event=="swallow" and tool_id=="eat":
		if a!=null: a.eat_swallow()

func _use_held() -> Dictionary:
	var item = _held()
	if item==null:
		tell(Loc.t("ui.use.empty_hand",{"slot_keys":"%s–%s" % [binds.key_label("slot_1"),binds.key_label("slot_12")]}))
		return {"ok":false,"error":"empty_hand"}
	for food in state.get("foods",[]):
		if str(food.id)==str(item.id): return _start_eat(item)
	if str(item.id).begins_with("recipe_"): return _command("learn_recipe",{"recipe_id":str(item.id).trim_prefix("recipe_")})
	# 护身符（2026-11-11）：用掉一个，当天有效。
	if Config.CHARMS.has(str(item.id)):
		var worn = _command("charm_use",{"item_id":str(item.id)})
		if worn.get("ok",false): tell(Loc.t("ui.use.charm_worn",{"item":str(item.name),"effect":str(Config.CHARMS[str(item.id)].note)}))
		return worn
	# 拿着钓竿左键抛竿（照星露谷，用户 2026-11-09；原来是弹池塘窗口直接进小游戏）。
	if _is_rod(str(item.id)): return cast_rod()
	tell(Loc.t("ui.use.cannot_use",{"item":str(item.name)}))
	return {"ok":false,"error":"not_usable"}

## path 留空时存进一个新文件（farm_N.json，见 _new_save_path）。
func start_new_game(path: String = "", person: Dictionary = {}) -> Dictionary:
	var result = session.new_game(person if not person.is_empty() else pending_profile)
	if result.get("ok",false):
		_records_after = []
		_close_fishing()
		pending_profile = {}
		player.set_hero_gender(str(session.profile().get("gender","male")), _carry_look())
		current_save = path if path!="" else _new_save_path()
		session.autosave_path = current_save
		started = true
		key_help_until = elapsed+KEY_HELP_SECONDS
		_gain_key = ""
		_tip_queue.clear()
		_title_backdrop(false)
		_close_modal()
		selected_crop = "turnip"
		selected_fertilizer = ""
		tool = 2
		hotbar_row = 0; hotbar_index = 1; held_id = ""; _held_synced = false # 开局拿锄头：2026-11-12 起快捷栏是镰刀、锄头、镐子、斧头、水壶，锄头在第 2 格
		player.stop_action(); _hero_hit = Callable(); _hold_up_time = 0.0
		player.position = session.player_position
		view_zoom = _user_zoom()
		overview = false
		_sync_view()
		_apply_area()
		_guide_load_record()
		tell(Loc.t("ui.game.spring_start"))
	else: tell(_error_text(result.get("error","new_game_failed")))
	return result

## 背包在手账的第一页（ui/clear_farm/notebook.gd）。
func show_inventory() -> void: show_menu("bag")

## 钓竿、饵、浮漂钓具（2026-11-11 主管定：照新物品总表接进钓鱼）：拿着哪根竿都能抛，钓鱼用身上最好的那根。
## 钓竿（2026-11-12 用户定）：饵、浮漂钓具、竿饰装在竿上，背包里点竿打开钓竿卡片（ui/clear_farm/rod_card.gd）装上、取下；
## 钓鱼用手里拿的那根竿和它装着的东西。
func _is_rod(id: String) -> bool:
	return id!="" and (id=="rod" or state.get("fishing_gear",{}).get("rods",{}).has(id))

## 这一竿发给会话的参数：手里拿的那根竿（饵、钓具由会话按竿上装着的定）。
func _cast_args(site: String) -> Dictionary:
	var args = {"site_id":site,"bait":false}
	if _is_rod(str(held_id)): args["rod"] = str(held_id)
	return args

## 地图上看得出装了什么（2026-11-12）：手里这根竿按种类换色（和钓鱼小游戏里四根竿上半截一致），浮漂换成装着的那种、竿饰挂竿梢（fishing_view.gd）。
const ROD_COLORS := {"竹竿": Color("d9b25a"), "和竿": Color("9b2a22"), "玻璃钢竿": Color("e9f1f4"), "碳素竿": Color("3c4046")}
func _dress_fishing_gear() -> void:
	var row: Dictionary = state.get("fishing_gear",{}).get("rods",{}).get(str(held_id),{})
	if player != null and "rod_color" in player: player.rod_color = ROD_COLORS.get(str(row.get("name","")), Color(0, 0, 0, 0))
	if player != null and "rod_kind" in player: player.rod_kind = str(player.ROD_KINDS.get(str(row.get("name","")), "bamboo"))
	if is_instance_valid(bobber): bobber.set_gear(str(row.get("tackle",{}).get("id","")), str(row.get("charm",{}).get("id","")))

## 钓竿卡片：pick 是正在挑东西的空格子（bait、tackle、charm）。
func show_rod_card(rod: String, pick: String = "") -> void:
	RodCard.open(self, rod, pick)

func _rod_equip(rod: String, slot: String, item: String) -> void:
	var r = _command("rod_equip",{"rod":rod,"slot":slot,"item_id":item})
	tell(Loc.t("ui.rod.equipped", {"item": _item_name(item)}) if r.get("ok",false) else _error_text(str(r.get("error",""))))
	show_rod_card(rod)

func _rod_unequip(rod: String, slot: String) -> void:
	var r = _command("rod_unequip",{"rod":rod,"slot":slot})
	tell(Loc.t("ui.rod.unequipped") if r.get("ok",false) else _error_text(str(r.get("error",""))))
	show_rod_card(rod)

## 背包满了没有（每一格都有东西）；矿洞面板的“背包”按钮、背包页的提示用（2026-11-13，28 天试玩：矿石塞满背包找不到清理办法）。
func bag_is_full() -> bool:
	var bag = state.get("bag",{})
	var slots: Array = bag.get("slots",[])
	var capacity = int(bag.get("capacity",slots.size()))
	return capacity>0 and slots.size()-slots.count(null)>=capacity

## 站在出货箱旁边没有（背包页在这时直接给“放进出货箱”）。
func near_shipping_bin() -> bool:
	return started and area==World.FARM and session._site_near("shipping_bin")

## 背包页里把选中的这一格整个放进出货箱（和出货箱界面的“全部”同一条命令）。
func _ship_from_bag(id: String, quality: int, quantity: int) -> void:
	var done = _command("ship",{"item_id":id,"quality":quality,"quantity":quantity})
	if done.get("ok",false):
		tell(Loc.t("ui.shipping.put_bag", {"item": _item_name(id), "n": quantity}))
		var slots = state.get("bag",{}).get("slots",[])
		if bag_pick>=slots.size() or slots[bag_pick]==null: bag_pick = -1
	show_inventory()

## 背包里扔东西（2026-11-11 主管定：背包满时在矿层面板、砍树时都能打开背包扔掉，不自动丢）：选中一格，先问一句再扔，工具不能扔。
var discard_ask := -1  # 正在问“扔不扔”的那一格（0 起），-1 没在问
var discard_count := 0
func _ask_discard(index: int, count: int) -> void:
	discard_ask = index
	discard_count = count
	show_inventory()

func _discard_slot(confirm: bool) -> void:
	var index := discard_ask
	discard_ask = -1
	if confirm and index>=0:
		var done = _command("item_discard",{"slot":index,"quantity":discard_count})
		if done.get("ok",false):
			var gone: Dictionary = done.get("result",{}).get("discarded",{})
			tell(Loc.t("ui.bag.discarded", {"item": _item_name(str(gone.get("id",""))), "n": int(gone.get("quantity",0))}))
			var slots = state.get("bag",{}).get("slots",[])
			if bag_pick>=slots.size() or slots[bag_pick]==null: bag_pick = -1
	show_inventory()

func _pick_bag_slot(index: int) -> void:
	discard_ask = -1
	var slots = state.get("bag",{}).get("slots",[])
	if bag_pick<0:
		if index<slots.size() and slots[index]!=null: bag_pick = index
	elif bag_pick==index: bag_pick = -1
	else:
		_command("slot_move",{"from":bag_pick,"to":index})
		bag_pick = -1
		_sync_held(true)
	show_inventory()

func show_fertilizers() -> void:
	if not started:return
	_new_modal(Loc.t("ui.fertilizer.title"),Loc.t("ui.fertilizer.desc"),"fertilizers",_close_modal)
	ChoresView.fertilizers(self)  # 2026-11-16 界面图形化：一格一种肥料

func _select_fertilizer(id: String) -> void:
	_hold_item(str(GameConfig.fertilizer_items()[id]))
	selected_fertilizer=id;tool=5
	_close_modal()
	tell(Loc.t("ui.fertilizer.selected", {"name": _item_name(GameConfig.fertilizer_items()[id])}))

func _learn_from_backpack(dish: String) -> void:
	if _command("learn_recipe",{"recipe_id":dish}).get("ok",false): tell(Loc.t("ui.cmd.learn_recipe"))
	show_inventory()

func show_seeds() -> void:
	if not started: return
	_new_modal(Loc.t("ui.seeds.title"),Loc.t("ui.seeds.desc"),"seeds",_close_modal)
	ChoresView.seeds(self)  # 2026-11-16 界面图形化：一格一种种子

func _select_seed(crop: String) -> void:
	_hold_item(crop+"_seed")
	selected_crop = crop
	tool = 4
	_close_modal()
	tell(Loc.t("ui.seeds.selected", {"crop": _crop_name()}))

func _merchant(id: String) -> Dictionary:
	for merchant in state.get("merchants",[]):
		if merchant.id==id: return merchant
	return {}

func _trade_row(text: String, actions: Array, icon: Texture2D = null, in_card := false) -> HBoxContainer:
	# actions: [[label, callable, enabled], ...]
	# 2026-11-12 界面重设计：每一行垫一张浅色纸条（垫在后面的内部节点，不算行的孩子：测试、手柄按孩子顺序找字和按钮照旧），
	# 有物品时字前面一个图标（挂在字的标签里，字往右让开）。
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	if not in_card:
		var back = Panel.new()
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_theme_stylebox_override("panel",_row_style())
		row.add_child(back,false,Node.INTERNAL_MODE_FRONT)
		back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var label = Notebook._ink(self,text) if in_card else _label(text)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var pad = StyleBoxEmpty.new()
	pad.content_margin_left = 24.0 if icon!=null else 0.0 if in_card else 6.0
	pad.content_margin_top = 3.0
	pad.content_margin_bottom = 3.0
	label.add_theme_stylebox_override("normal",pad)
	if icon!=null:
		var pic = Notebook._pic(icon,Vector2(16,16))
		pic.name = "RowIcon"
		label.add_child(pic)
		pic.anchor_top = 0.5
		pic.anchor_bottom = 0.5
		pic.offset_left = 4.0
		pic.offset_right = 20.0
		pic.offset_top = -8.0
		pic.offset_bottom = 8.0
	row.add_child(label)
	for entry in actions:
		var button = _button(entry[0],entry[1],52)
		button.disabled = not entry[2]
		if button.disabled: button.modulate.a = 0.45
		row.add_child(button)
	return row

## 纸条行的底（所有行共用一个样式：样式一改，用到它的控件全要重算，所以只建一次）
var _row_box: StyleBoxFlat
func _row_style() -> StyleBoxFlat:
	if _row_box==null:
		_row_box = StyleBoxFlat.new()
		_row_box.bg_color = Color("faf3e1")
		_row_box.border_color = Color("dccaa2")
		_row_box.set_border_width_all(1)
		_row_box.set_corner_radius_all(4)
		_row_box.shadow_color = Color(0.35,0.25,0.12,0.16)
		_row_box.shadow_size = 1
		_row_box.shadow_offset = Vector2(0,1)
	return _row_box

## 物品图标（行前面、卡片上用；没有图返回 null）
func _item_icon(id: String) -> Texture2D:
	return Notebook.item_icon(self,id)

## ── 行多的窗口只更新变了的行、第一次打开分几帧挂（2026-11-15 剩下的卡顿）────────────────────────────
## 森田木工坊一百多行（装饰品全列）：原来买一件、点一格货、加减数量、翻面、换页签都整窗重建，搭窗口那一帧约 40 毫秒，
## 撤旧窗口、挂新窗口、排版又几十毫秒；第一次打开也一样。现在商店、出货箱窗口的每一行先算出“样子”（字、按钮和能不能点、
## 按钮绑的动作和参数、图标），由 _sadd 交上来：
## ① 同一个窗口还开着时再画一遍（买卖后重开、点货、加减数量、翻面、换页签、出货后重开）就地改（_rows_apply）：样子没变的行
##    原样留着，变了的换新、没了的撤掉、新出现的插在该在的位置，说明那行（现有多少钱、待结算多少）直接改字。界面和整窗重建逐行一样。
## ② 第一次打开：先搭、挂前 ATTACH_ROWS 行（一屏看得见的那些），剩下的之后每帧按时间（ATTACH_BUDGET_USEC）搭一批挂上（_rows_fill）。
const ROW_SIG := &"row_sig"
const ROWS_KEY := &"rows_key"
var _rows_patch := false
var _rows_list := []
var _rows_build := {}
var _rows_fill := {}
var _rows_serial := 0

## ── 开游戏后第一次打开商店窗口（2026-11-15 卡顿剩下的两处之一，量法见 docs/systems/越玩越慢排查.md 第十节）────────────
## 原来每次开游戏第一次打开商店，算行、建行那一帧 50～60 毫秒（之后再开约 15）：约 14 毫秒是货架、出售那几行的物品图标第一次
## 从盘上读，约 6 毫秒是窗口框、按钮、页签、物品卡的皮肤图和打开窗口的音效第一次读。会话的空闲活做完以后，每帧按时间
## （UI_WARM_BUDGET_USEC）先读好：界面皮肤、界面音效、背包和各店当前一页货架的图标。图鉴物品母版只在打开详情时读。
## 读过的留在缓存里（皮肤 UiSkin._tex、图 art.visual_cached、声音 audio.streams），之后第一次开店不用再读。只读图和声音，不改界面数据。
const UI_WARM_BUDGET_USEC := 2000
var _ui_warm: Array = []
var _ui_warm_done := false
var _ui_warm_io := -1
func _ui_warm_step() -> void:
	if _ui_warm_done or not _art_loaded: return
	if _ui_warm_io >= 0 and WorkerThreadPool.is_group_task_completed(_ui_warm_io):
		WorkerThreadPool.wait_for_group_task_completion(_ui_warm_io)
		_ui_warm_io = -1
	var started_at := Time.get_ticks_usec()
	if _ui_warm.is_empty():
		var seen := {}
		for name in UiSkin.HI: _ui_warm.append(["skin", str(name)])
		var audio = _audio()
		if audio != null:
			for id in audio.manifest.get("sfx", {}):
				if str(id).begins_with("ui_"): _ui_warm.append(["sfx", str(id)])
		for item in state.get("inventory", []):
			if not seen.has(str(item.id)): seen[str(item.id)] = true; _ui_warm.append(["icon", str(item.id)])
		for merchant in state.get("merchants", []):
			_ui_warm.append(["shop_icons", merchant, seen])
		if _ui_warm.is_empty(): _ui_warm_done = true; return
	_ui_warm_prefetch(started_at)
	while not _ui_warm.is_empty() and Time.get_ticks_usec() - started_at < UI_WARM_BUDGET_USEC:
		var job: Array = _ui_warm.back()
		if job[0] == "free" and Engine.get_process_frames() < int(job[2]): return
		var loaded: Array[Resource] = []
		if job[0] in ["skin", "icon", "sfx"]:
			if job.size() < 3: return  # 本帧派发预算用完，下帧继续。
			if _ui_warm_io >= 0 and job.size() > 3 and job[3] == _ui_warm_io: return  # 等当前文件批次，前一批可继续。
			for path in job[2]:
				if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
			# 保持资源引用，直到原来的界面缓存接手。加载完成才取结果。
			for path in job[2]:
				loaded.append(ResourceLoader.load_threaded_get(path))
		_ui_warm.pop_back()
		match job[0]:
			"skin": UiSkin.tex(str(job[1]))
			"sfx":
				var audio = _audio()
				if audio != null: audio.stream_of("sfx", str(job[1]))
			"icon": _item_icon(str(job[1]))
			"shop_icons":
				var shelf := _shop_catalog_page(job[1])
				if shelf.is_empty(): continue
				# 队列从后往前做，最后用已选中的一件商品搭一次隐藏货架。
				if _ui_warm.is_empty() or _ui_warm.front()[0] != "shelf":
					_ui_warm.push_front(["shelf", job[1], shelf.shown[0]])
				var seen: Dictionary = job[2]
				for offer in shelf.shown:
					var id := str(offer.item_id)
					if not seen.has(id):
						seen[id] = true
						_ui_warm.append(["icon", id])
			"shelf":
				# 2026-11-15：货架和一行买卖分两帧搭（原来同一帧约 10 毫秒）
				var layer := _ui_warm_shelf(job[1], job[2])
				_ui_warm.append(["shelf_row", layer, job[2]])
				return  # 这一帧只搭货架，下一帧搭一行买卖。
			"shelf_row":
				if is_instance_valid(job[1]): _ui_warm_row(job[1], job[2])
				_ui_warm.append(["free", job[1], Engine.get_process_frames() + 2])
				return
			"free": if is_instance_valid(job[1]): job[1].queue_free()
	if _ui_warm.is_empty(): _ui_warm_done = true

## 看队尾接下来要做的几项，在后台读取并解码资源。Godot 的无头渲染器不能并发创建纹理，
## 所以该模式只在后台分批读文件，仍在主线程分帧创建资源。
const UI_WARM_AHEAD := 12
const UI_WARM_IO_AHEAD := 32
func _ui_warm_prefetch(started_at: int) -> void:
	if _ui_warm_io >= 0: return
	var n := _ui_warm.size()
	var headless := DisplayServer.get_name() == "headless"
	var ahead := UI_WARM_IO_AHEAD if headless else UI_WARM_AHEAD
	var disk_paths: Array[String] = []
	var disk_jobs: Array = []
	for i in range(n - 1, maxi(-1, n - 1 - ahead), -1):
		if Time.get_ticks_usec() - started_at >= UI_WARM_BUDGET_USEC: break
		var job: Array = _ui_warm[i]
		if job.size() > 2: continue
		var paths: Array = []
		match job[0]:
			"skin": paths.append(UiSkin.DIR + str(job[1]) + ".png")
			"icon":
				paths = art.texture_paths(_art_id("item", str(job[1])), "icon")
				if InsectLook.cute():
					for path in paths.duplicate():
						if "/insect_v3/" in path: paths.append(path.replace("/insect_v3/", "/insect_v3_cute/"))
			"sfx":
				var audio = _audio()
				if audio != null: paths.append(str(audio.manifest.get("sfx", {}).get(job[1], {}).get("path", "")))
			_: continue
		var requested: Array[String] = []
		var disk_before := disk_paths.size()
		for path in paths:
			if ResourceLoader.has_cached(path): continue
			if headless:
				disk_paths.append(path)
			elif ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
				requested.append(path)
		job.append(requested)
		if disk_paths.size() > disk_before: disk_jobs.append(job)
	if not disk_paths.is_empty():
		_ui_warm_io = WorkerThreadPool.add_group_task(_ui_warm_read.bind(disk_paths), disk_paths.size(), 4, true)
		for job in disk_jobs: job.append(_ui_warm_io)

static func _ui_warm_read(index: int, paths: Array[String]) -> void:
	var path := paths[index]
	var cfg := ConfigFile.new()
	var target := path
	if cfg.load(path + ".import") == OK: target = str(cfg.get_value("remap", "path", target))
	if FileAccess.file_exists(target): FileAccess.get_file_as_bytes(target)

func _ui_warm_wait_all() -> void:
	if _ui_warm_io >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_ui_warm_io)
		_ui_warm_io = -1
	for job in _ui_warm:
		if job[0] in ["skin", "icon", "sfx"] and job.size() > 2:
			for path in job[2]:
				ResourceLoader.load_threaded_get(path)
			job[2].clear()

## 看不见的一层（几乎全透明，照样画）里搭一次这家店的货架和一行买卖。不改界面数据、不进窗口、不放声音。
func _ui_warm_shelf(merchant: Dictionary, offer: Dictionary) -> CanvasLayer:
	# 头一回要做的是按种类的（这种节点、这种皮肤），一格就够（2026-11-15 从 4 格减到 1 格：4 格这一帧约 10～14 毫秒）
	var layer := CanvasLayer.new()
	layer.layer = -100
	add_child(layer)
	var keep_count := shop_count  # 物品卡会把数量收到钱够的范围，搭完还原
	var shelf = _shelf_node(str(merchant.id), merchant, [offer], offer, 0, 1)
	shop_count = keep_count
	_ui_warm_hang(layer, shelf)
	return layer

## 同一层里再搭一行买卖（下一帧做，见 _ui_warm_step 的 shelf_row）。
func _ui_warm_row(layer: CanvasLayer, offer: Dictionary) -> void:
	_ui_warm_hang(layer, _trade_row(Loc.content(str(offer.name)), [[Loc.t("ui.shop.buy_btn"), _close_modal, true]], _item_icon(str(offer.item_id))))

## 挂进看不见的那一层：几乎全透明，只画、不接鼠标。
func _ui_warm_hang(layer: CanvasLayer, node: Node) -> void:
	node.modulate = Color(1, 1, 1, 0.01)
	layer.add_child(node)
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control: n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.append_array(n.get_children())

## 窗口里加一行：sig 是这一行的样子，make 建出这一行（只用绑定的参数，不看别的界面数据）。
func _sadd(sig: Array, make: Callable) -> void:
	if _rows_patch:
		_rows_list.append([sig,make])
		return
	if _rows_build.get("defer",false) and (not _rows_build.rest.is_empty() or int(_rows_build.count)>=ATTACH_ROWS):
		_rows_build.rest.append([sig,make])
		return
	if not _rows_build.is_empty(): _rows_build.count = int(_rows_build.count)+1
	modal_body.add_child(_row_made(sig,make))

func _row_made(sig: Array, make: Callable) -> Node:
	var node: Node = make.call()
	node.set_meta(ROW_SIG,sig)
	return node

func _slabel(text: String, size: int = 11) -> void:
	_sadd(["label",text,size],_label.bind(text,size))

func _sbutton(text: String, callback: Callable, disabled: bool = false) -> void:
	_sadd(["button",text,_call_sig(callback),disabled],_sbutton_made.bind(text,callback,disabled))

func _sbutton_made(text: String, callback: Callable, disabled: bool) -> Button:
	var made = _button(text,callback)
	made.disabled = disabled
	return made

## icon 可以是图（Texture2D）或物品编号（String）：给编号时到建这一行时才取图（第一次打开时一百多件的图不在同一帧里读）。
func _popup_cost_items(items: Array) -> Dictionary:
	var costs := {}
	for item in items: costs[str(item.id)] = int(item.quantity)
	return costs

func _sgraphic(icon: Variant, tip: String, number := "", actions: Array = [], cost := 0, materials: Dictionary = {}) -> void:
	var signatures := []
	for entry in actions: signatures.append([entry[0],_call_sig(entry[1]),entry.slice(2)])
	var stock := {}
	for item in materials: stock[item] = _quantity(str(item))
	var wallet = int(state.get("money",0)) if cost>0 else 0
	var key = icon.get_instance_id() if icon is Texture2D else icon
	_sadd(["graphic",key,tip,number,signatures,cost,materials,stock,wallet],PopupView.shop_card.bind(self,icon,tip,number,actions,cost,materials))

func _srow(text: String, actions: Array, icon: Variant = null) -> void:
	var acts := []
	for entry in actions: acts.append([str(entry[0]),_call_sig(entry[1]),not (not entry[2])])
	if icon is String: _sadd(["row",text,acts,"item:"+icon],_trade_row_item.bind(text,actions,icon))
	else: _sadd(["row",text,acts,icon.get_instance_id() if icon!=null else 0],_trade_row.bind(text,actions,icon))

func _trade_row_item(text: String, actions: Array, item: String) -> HBoxContainer:
	return _trade_row(text,actions,_item_icon(item))

## 按钮绑的动作写进样子：对象、方法、绑定的参数（参数里的动作同样展开）。匿名函数看不出绑了什么，每次都算新的（那一行每次重建）。
func _call_sig(c: Callable) -> Variant:
	if not c.is_valid(): return null
	var method := str(c.get_method())
	if method=="" or method.begins_with("<"):
		_rows_serial += 1
		return ["fresh",_rows_serial]
	var args := []
	for a in c.get_bound_arguments(): args.append(_call_sig(a) if a is Callable else a)
	return [c.get_object_id(),method,args]

## 同一个窗口（kind、key 都对上）开着、挂好了、没在分帧换窗口：可以就地改。第一次打开还没挂完的行先挂完。
func _rows_can_patch(kind: String, key: String) -> bool:
	if not (is_instance_valid(modal) and modal.is_inside_tree() and not modal.is_queued_for_deletion() and modal_kind==kind and is_instance_valid(modal_body)): return false
	if str(modal.get_meta(ROWS_KEY,""))!=key or not _modal_next.is_empty() or not _attach_rest.is_empty() or not _modal_keep.is_empty(): return false
	_rows_apply_pending()
	_rows_open = {}  # 第一次打开还没算的行：这次就地改一起算
	# 第一次打开还没挂完的行不用先挂：就地改会重算整张单子，排在最后的新行照样留到之后几帧（见 _rows_apply）。
	_rows_fill = {}
	return true

## 开始画：patch 就地改（行先收着，最后 _rows_apply）；否则整窗新建，defer 为真时第一屏以后的行留到之后几帧再搭。
func _rows_begin(patch: bool, defer: bool) -> void:
	_rows_patch = patch
	_rows_list = []
	_rows_build = {} if patch else {"defer":defer,"count":0,"rest":[]}

## 整窗新建画完（_attach_modal 之后）：没挂完的行交给之后的帧（_rows_fill_step）。
func _rows_end_new() -> void:
	var rest: Array = _rows_build.get("rest",[])
	_rows_build = {}
	_rows_fill = {"body":modal_body,"rest":rest} if not rest.is_empty() and is_instance_valid(modal_body) else {}

## 就地改画完：买卖后分帧重开（第 5 步，_attach_later）时这一帧只算好每行的样子（背包 30 件的出售报价、一百多件装饰品要十几毫秒），
## 换行和改说明留到下一帧（第 6 步）；别的时候（点货、加减数量等）当场换。
var _rows_pending := {}
func _rows_commit(description: String) -> void:
	_rows_patch = false
	var list: Array = _rows_list
	_rows_list = []
	if _attach_later:
		_rows_pending = {"list":list,"modal":modal,"text":description}
		_tick_sync_stage = 6
		return
	_patch_modal_text(description)
	_rows_apply(list)

## 第一次打开（2026-11-15）：这一帧只挂上窗口框（标题、说明、取消），下一帧（_rows_open_step）再按就地改的办法算各行
## （出售报价、装饰品单子等，第 278 天的存档约 12 毫秒），排在后面的行之后几帧按时间挂（_rows_fill_step）。
var _rows_open := {}
var _rows_quiet := false
func _rows_open_later(call: Callable) -> void:
	_attach_modal()
	_rows_build = {}
	_rows_open = {"modal":modal,"call":call}

func _rows_open_step() -> void:
	if _rows_open.is_empty(): return
	var o: Dictionary = _rows_open
	_rows_open = {}
	if not is_instance_valid(o.modal) or o.modal!=modal or o.modal.is_queued_for_deletion(): return
	_rows_quiet = true  # 打开窗口的音效第一帧放过了
	o.call.call()
	_rows_quiet = false

## 第 6 步（或又来命令、整份同步、窗口里又点了什么时先做掉）：换上第 5 步算好的行。窗口关了、换了就不换。
func _rows_apply_pending() -> void:
	if _rows_pending.is_empty(): return
	var p: Dictionary = _rows_pending
	_rows_pending = {}
	if not is_instance_valid(p.modal) or p.modal!=modal or p.modal.is_queued_for_deletion(): return
	_patch_modal_text(p.text)
	_rows_apply(p.list)

## 就地改窗口的说明那行，和整窗重画时一样放一声打开窗口的音效。
func _patch_modal_text(description: String) -> void:
	var audio = _audio() if not _rows_quiet else null
	if audio != null: audio.ui("ui_open")
	held_keys.clear()
	mouse_target = false
	var text = binds.fill(description)
	if is_instance_valid(modal_text) and modal_text.text!=text: modal_text.text = text

## 就地改：按样子对上原来的行，没变的留着，变了的、新的现建，多出来的撤掉，再按新的顺序排好。
func _rows_apply(list: Array) -> void:
	var body: Node = modal_body
	var pool := {}
	var drop := []
	for node in body.get_children():
		var sig = node.get_meta(ROW_SIG,null)
		if not sig is Array or node.is_queued_for_deletion():
			drop.append(node)
			continue
		if not pool.has(sig): pool[sig] = []
		pool[sig].append(node)
	# 先对上留着的行；要新建的先记着单子上的那一项。
	var final := []
	var last_kept := -1
	for entry in list:
		var same: Array = pool.get(entry[0],[])
		if same.is_empty(): final.append(entry)
		else:
			final.append(same.pop_front())
			last_kept = final.size()-1
	for rest in pool.values(): drop.append_array(rest)
	for node in drop:
		body.remove_child(node)
		node.queue_free()
	# 最后一行留着的行后面要新建的行很多（第一次打开还没挂完就又点了）：照第一次打开那样留到之后几帧挂。
	var tail: Array = final.slice(last_kept+1)
	var later := tail.size()>ATTACH_ROWS
	if later: final = final.slice(0,last_kept+1)
	for i in final.size():
		var node = final[i]
		if node is Array: node = _row_made(node[0],node[1])
		if node.get_parent()==null: body.add_child(node)
		if node.get_index()!=i: body.move_child(node,i)
	if later: _rows_fill = {"body":body,"rest":tail}

## 第一次打开没挂完的行：每帧按时间挂一批（all 为真时一次挂完）。窗口关了、换了就不挂了。
func _rows_fill_step(all: bool = false) -> void:
	if _rows_fill.is_empty(): return
	var f: Dictionary = _rows_fill
	if not is_instance_valid(f.body) or f.body!=modal_body or not is_instance_valid(modal) or modal.is_queued_for_deletion():
		_rows_fill = {}
		return
	var rest: Array = f.rest
	var started_at := Time.get_ticks_usec()
	var n := 0
	while n<rest.size() and (all or n==0 or Time.get_ticks_usec()-started_at<ATTACH_BUDGET_USEC):
		f.body.add_child(_row_made(rest[n][0],rest[n][1]))
		n += 1
	f.rest = rest.slice(n)
	if f.rest.is_empty(): _rows_fill = {}

## 测试、自动试玩用：把第一次打开还没算、还没挂完的行一次做完。
func finish_rows() -> void:
	_rows_open_step()
	_rows_fill_step(true)

func _trade(action: String, args: Dictionary, reopen: Callable) -> void:
	# 买卖、出货、买动物分帧（2026-11-15）：后续（装厨具、重开窗口、附送提示）等界面数据补完再做，见 _split_command。
	if action in SPLIT_TRADES:
		_split_command(action,args,_trade_after.bind(action,reopen))
		return
	var result = _command(action,args)
	if not result.get("ok",false): return
	_trade_after(true,result,action,reopen)

## 交易成功后的后续；same：点的时候开着的窗口还开着（没开着就不重开窗口，别的照做）。
func _trade_after(same: bool, result: Dictionary, action: String, reopen: Callable) -> void:
	if action=="buy": _install_bought_cookware()
	if same: reopen.call()
	# 第一次买能挂饵的竿，渔具摊附送蚯蚓（2026-11-12）：说一声，顺便教一句怎么挑饵。
	var gift: Dictionary = result.get("result",{}).get("gift",{})
	if action=="buy" and not gift.is_empty(): tell(Loc.t("ui.shop.rod_bait_gift", {"item": _item_name(str(gift.get("id",""))), "n": int(gift.get("quantity",0))}))
	if action=="upgrade_house": _house_upgraded(int(result.get("result",{}).get("house",0)))

## 背包升级之后（分帧，见 _split_command）。
func _backpack_after(same: bool, _result: Dictionary, id: String) -> void:
	tell(Loc.t("ui.shop.backpack_upgraded", {"key": binds.key_only("hotbar_row")}))
	if same: show_shop(id)

## 房子升级的提示和升级后第一次回家的镜头（2026-11-11 主管定）。
var home_tour_level := 0
func _house_upgraded(level: int) -> void:
	tell(str(HomeDecor.UPGRADE_TEXT.get(level,Loc.t("ui.cmd.upgrade_house"))))
	home_tour_level = level

## 镜头依次停在新房间，再回到人身上（剧情镜头那样，放着时 _update_camera 不抢）；无界面运行（自动测试）不放。
func _home_tour() -> void:
	var tour: Dictionary = HomeDecor.TOUR.get(home_tour_level,{})
	home_tour_level = 0
	if tour.is_empty(): return
	tell(str(tour.text))
	if camera==null or DisplayServer.get_name()=="headless": return
	var back = camera.position
	var tw = create_tween()
	for stop in tour.stops:
		tw.tween_property(camera,"position",_camera_clamped(stop),0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_interval(0.9)
	tw.tween_property(camera,"position",back,0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	story_cam_tween = tw

func _install_bought_cookware() -> void:
	for item in state.get("inventory",[]):
		if GameConfig.COOKWARE.has(str(item.id)) and _command("install_cookware",{"cookware_id":str(item.id)}).get("ok",false):
			tell(Loc.t("ui.shop.cookware_installed", {"name": item.name}))

func show_shipping() -> void:
	if not started: return
	var shipping = state.get("shipping",{})
	var description = Loc.t("ui.shipping.desc", {"pending": int(shipping.get("pending",0))})
	# 窗口开着时（出货后重开）就地改，只换变了的行（2026-11-15 剩下的卡顿，见 _rows_apply）。
	var patch: bool = _rows_can_patch("shipping","shipping")
	if patch: _rows_begin(true,false)
	else:
		_modal_detached = true  # 树外搭好、最后挂上（见 _new_modal、_attach_modal）
		_new_modal(Loc.t("ui.shipping.title"),description,"shipping",_close_modal)
		modal.set_meta(ROWS_KEY,"shipping")
		if not _attach_later:
			_rows_open_later(show_shipping)
			return
		_rows_begin(false,false)
	# 2026-11-16 界面图形化：顶上待结算卡（今天放进去的小图标），下面背包里能出货的一格一件；两块各是一行，样子里放全部内容，没变不重建
	var lines: Array = shipping.get("lines",[])
	var put_sig := lines.map(func(l): return [str(l.get("item_id",l.get("id",""))),int(l.get("quality",0)),int(l.quantity)])
	_sadd(["ship_head",int(shipping.get("pending",0)),put_sig],ChoresView.shipping_head.bind(self,int(shipping.get("pending",0)),lines))
	var rows := []
	for item in state.get("inventory",[]):
		var args = {"item_id":str(item.id),"quality":int(item.quality),"quantity":1}
		var quote = session.quote_trade("ship",args)
		if not quote.get("ok",false): continue
		rows.append([str(item.id),int(item.quality),int(item.quantity),int(quote.unit_price),bool(quote.can_commit),str(item.name)])
	if rows.is_empty(): _slabel(Loc.t("ui.shipping.empty"))
	else: _sadd(["ship_grid",rows],ChoresView.shipping_grid.bind(self,rows))
	if patch: _rows_commit(description)
	else:
		_attach_modal()
		_rows_end_new()

## 商店货单的页签（2026-11-11）：按物品类别分，没列到的进“其他”；每家店记住上次看的页签。
const SHOP_GROUPS = [["种子",["seed","sapling"]],["食物",["processed_good","animal_product","food","crop","fruit","forage","fish"]],["菜谱",["recipe"]],
	["用品",["fertilizer","supply","tool","pet_item","insect_food","bait"]],["材料",["material","cookware","ore","ingot","mineral"]],["家具",["decor"]]]
const SHOP_GROUP_KEYS = {"种子":"seed","食物":"food","菜谱":"recipe","用品":"supply","材料":"material","家具":"decor","其他":"other"}
var shop_tabs := {}
func _offer_group(item: String) -> String:
	var category = str(GameConfig.Economy.item_metadata_readonly(item).get("category",""))  # 只读，不逐件深拷贝（2026-11-15）
	for group in SHOP_GROUPS:
		if category in group[1]: return str(group[0])
	return "其他"

func _shop_tab(id: String, group: String) -> void:
	shop_tabs[id] = group
	shop_page.erase(id)
	shop_pick.erase(id)
	shop_count = 1
	show_shop(id)

## 作物表（名字、四段天数、再生天数、季节、种子）只取一次：Economy.crops() 每次都整份复制，附近提示每走一步都要用。
var _crop_table := {}
var _seed_crop_cache := {}
func _crop_info(crop: String) -> Dictionary:
	if _crop_table.is_empty():
		var crops = GameConfig.Economy.crops()
		for id in crops:
			var row: Dictionary = crops[id].duplicate()
			row.name = str(GameConfig.Economy.crop_metadata(id).get("name",id))
			_crop_table[id] = row
			_seed_crop_cache[str(row.get("seed_item",""))] = id
	return _crop_table.get(crop,{})

## 货单一行；种子写哪季种、几天熟、熟了能不能再收（2026-11-11 农牧报告：种子不写季节、天数）。
func _offer_text(offer: Dictionary) -> String:
	var note = _offer_note(offer)
	return "%s%s · %d G" % [Loc.content(str(offer.name))," · "+note if note!="" else "",int(offer.price)]

## 种子的货品说明：哪季能种、几天熟、能不能再收；不是种子返回空。
func _offer_note(offer: Dictionary) -> String:
	_crop_info("")
	var crop = str(_seed_crop_cache.get(str(offer.get("item_id","")),""))
	if crop=="": return ""
	var info = _crop_info(crop)
	var seasons = "".join(info.get("seasons",[]).map(func(x): return Loc.t("ui.season." + str(x)) if SEASONS.has(x) else ""))
	var days = info.get("stage_days",[0,0,0]).reduce(func(a, x): return a+int(x),0)
	var grow = Loc.t("ui.shop.grow_days", {"days": days})
	if int(info.get("regrow_days",0))>0: grow += Loc.t("ui.shop.regrow_days", {"days": int(info.regrow_days)})
	return "%s · %s" % [seasons,grow]

## 商店货架（2026-11-12 界面重设计）：左边一格一件货（图标 + 价钱），一面 3 排 7 格、多了分面翻；右边是选中那件的物品卡，
## 定好数量再买，按钮上写总价、下面写买完还剩多少钱。买不了的货照样能点开看，卡片上写为什么买不了。
const SHELF_COLUMNS = 7
const SHELF_ROWS = 3
var shop_pick := {}   # 店 id → 选中的货（offer_id）
var shop_page := {}   # 店 id → 货架翻到第几面
var shop_count := 1   # 要买几个
var shop_sell_pick := {}   # 店 id → 选中的出售格（item_id:quality）
var shop_sell_count := 1   # 要卖几个
## 开店和空闲预读共用同一页货单，只读页签和页码；过季、未解锁和其他页的商品不在这一页。
func _shop_catalog_page(merchant: Dictionary) -> Dictionary:
	var groups := {}
	for offer in merchant.get("offers", []):
		if not str(offer.get("locked_reason", "")) in ["", "shop_closed"]: continue
		groups.get_or_add(_offer_group(str(offer.item_id)), []).append(offer)
	var order = (SHOP_GROUPS.map(func(g): return g[0]) + ["其他"]).filter(func(g): return groups.has(g))
	if order.is_empty(): return {}
	var id := str(merchant.id)
	var tab := str(shop_tabs.get(id, ""))
	if not tab in order: tab = order[0]
	var categories: Array = []
	for group in SHOP_GROUPS:
		if group[0] == tab: categories = group[1]
	# 先按小类，同类价低的在前，同价沿用原来货单的顺序。
	var ranked := []
	for i in groups[tab].size():
		var offer = groups[tab][i]
		var category = GameConfig.Economy.item_metadata_readonly(str(offer.item_id)).get("category", "")
		ranked.append([categories.find(str(category)), int(offer.price), i, offer])
	ranked.sort_custom(func(a,b): return a[0]<b[0] if a[0]!=b[0] else (a[1]<b[1] if a[1]!=b[1] else a[2]<b[2]))
	var per_page := SHELF_COLUMNS * SHELF_ROWS
	var pages := ceili(ranked.size() / float(per_page))
	var page := clampi(int(shop_page.get(id, 0)), 0, pages - 1)
	return {"order": order, "sizes": order.map(func(g): return groups[g].size()), "tab": tab, "page": page, "pages": pages,
		"shown": ranked.slice(page * per_page, (page + 1) * per_page).map(func(row): return row[3])}

func _shop_shelf(id: String, merchant: Dictionary, shown: Array, page: int, pages: int) -> void:
	var picked = {}
	for offer in shown:
		if str(offer.offer_id)==str(shop_pick.get(id,"")): picked = offer
	if picked.is_empty():
		picked = shown[0]
		shop_pick[id] = str(picked.offer_id)
		shop_count = 1
	# 数量先在这里收到钱够的范围（和物品卡 _shop_card 里收的一样），货架的“样子”记的就是物品卡要显示的数（2026-11-15，见 _sadd）。
	var money = int(state.get("money",0))
	shop_count = clampi(shop_count,1,clampi(money/maxi(1,int(picked.price)),1,99))
	var sig = ["shelf",id,page,pages,shown,str(picked.offer_id),shop_count,money,bool(merchant.open),bool(merchant.get("keeper_away",false)),_quantity(str(picked.item_id))]
	_sadd(sig,_shelf_node.bind(id,merchant,shown,picked,page,pages))

func _shelf_tip(offer: Dictionary) -> String:
	var note = _offer_note(offer)
	return Loc.content(str(offer.get("name",""))) if note=="" else "%s · %s" % [Loc.content(str(offer.get("name",""))),note]

func _shelf_tip_set(tip: Label, offer: Dictionary) -> void:
	if is_instance_valid(tip): tip.text = _shelf_tip(offer)

func _shelf_node(id: String, merchant: Dictionary, shown: Array, picked: Dictionary, page: int, pages: int) -> HBoxContainer:
	var shelf = HBoxContainer.new()
	shelf.name = "ShopShelf"
	shelf.add_theme_constant_override("separation",8)
	var left = VBoxContainer.new()
	left.add_theme_constant_override("separation",3)
	shelf.add_child(left)
	var grid = GridContainer.new()
	grid.name = "shop_grid"
	grid.columns = SHELF_COLUMNS
	grid.add_theme_constant_override("h_separation",2)
	grid.add_theme_constant_override("v_separation",2)
	# 货架下面一行名字：鼠标扫过哪格写哪格（名字 · 季节 · 几天熟），移开写选中的那件（2026-11-16 走查：格子里只有几乎一样的种子袋小图，不点开不知道是什么）
	var tip = _label(_shelf_tip(picked),9)
	tip.name = "shop_hover_name"
	tip.autowrap_mode = TextServer.AUTOWRAP_OFF
	tip.clip_text = true
	tip.custom_minimum_size.x = SHELF_COLUMNS*34+(SHELF_COLUMNS-1)*2
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for offer in shown:
		var cell = _shelf_cell(id,offer,str(offer.offer_id)==str(picked.offer_id),bool(merchant.open) and bool(offer.can_buy))
		cell.mouse_entered.connect(_shelf_tip_set.bind(tip,offer))
		cell.mouse_exited.connect(_shelf_tip_set.bind(tip,picked))
		grid.add_child(cell)
	left.add_child(grid)
	left.add_child(tip)
	if pages>1:
		var pager = HBoxContainer.new()
		pager.name = "shop_pager"
		pager.alignment = BoxContainer.ALIGNMENT_CENTER
		pager.add_theme_constant_override("separation",6)
		for step in [-1,1]:
			var turn = _button("‹" if step<0 else "›",_shop_page_turn.bind(id,step),24)
			turn.name = "shop_prev" if step<0 else "shop_next"
			turn.disabled = page+step<0 or page+step>=pages
			if turn.disabled: turn.modulate.a = 0.45
			pager.add_child(turn)
			if step<0:
				var number = _label("%d / %d" % [page+1,pages],10)
				number.autowrap_mode = TextServer.AUTOWRAP_OFF
				number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				pager.add_child(number)
		left.add_child(pager)
	shelf.add_child(_shop_card(id,merchant,picked))
	return shelf

## 货单页签那一排（按钮上写类别和件数，当前页签按下）。
func _shop_tabs_node(id: String, order: Array, sizes: Array, tab: String) -> HFlowContainer:
	var bar = HFlowContainer.new()
	bar.name = "ShopTabs"
	bar.add_theme_constant_override("h_separation",3)
	bar.add_theme_constant_override("v_separation",3)
	for i in order.size():
		var group = order[i]
		var tab_button = _button("%s %d" % [Loc.t("ui.shop.group." + SHOP_GROUP_KEYS.get(group, "other")),sizes[i]],_shop_tab.bind(id,group))
		tab_button.name = "shop_tab_%d" % i
		tab_button.toggle_mode = true
		tab_button.set_pressed_no_signal(group==tab)
		bar.add_child(tab_button)
	return bar

## 货架上的一格：物品图标，下面一行价钱（买不起、买不了的价钱是红的，整格变淡）。
func _shelf_cell(id: String, offer: Dictionary, picked: bool, can: bool) -> Button:
	var cell = Button.new()
	cell.name = "offer_"+str(offer.item_id)
	cell.focus_mode = Control.FOCUS_NONE
	cell.custom_minimum_size = Vector2(34,40)
	cell.tooltip_text = _offer_text(offer)
	var style = UiSkin.hi("ur_slot",-1,Color("ffe9a0") if picked else Color.WHITE)
	if style!=null:
		for key in ["normal","hover","pressed","disabled"]: cell.add_theme_stylebox_override(key,style)
	var icon = Notebook.item_icon(self,str(offer.item_id))
	if icon!=null:
		var pic = Notebook._pic(icon,Vector2(22,22))
		pic.position = Vector2(6,3)
		pic.size = Vector2(22,22)
		cell.add_child(pic)
	else:
		var short = _label(Loc.content(str(offer.name)).left(2),8)
		short.autowrap_mode = TextServer.AUTOWRAP_OFF
		short.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		short.mouse_filter = Control.MOUSE_FILTER_IGNORE
		short.position = Vector2(1,7)
		short.size = Vector2(32,12)
		cell.add_child(short)
	var price = _label(str(int(offer.price)),8)
	price.autowrap_mode = TextServer.AUTOWRAP_OFF
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price.position = Vector2(1,26)
	price.size = Vector2(32,11)
	price.add_theme_color_override("font_color",HUD_INK if can else Color("a0442c"))
	cell.add_child(price)
	if not can: cell.modulate = Color(1,1,1,0.62)
	cell.pressed.connect(_shop_pick.bind(id,str(offer.offer_id)))
	UiMotion.lively(cell,false)
	return cell

## 选中那件货的物品卡：大图标、名字、单价、种子的季节和几天熟、身上已有几个、数量加减、买。
func _shop_card(id: String, merchant: Dictionary, offer: Dictionary) -> PanelContainer:
	var card = PanelContainer.new()
	card.name = "shop_card"
	card.custom_minimum_size = Vector2(150,0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var style = UiSkin.hi("ur_item_card")
	if style!=null: card.add_theme_stylebox_override("panel",style)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation",3)
	card.add_child(box)
	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation",6)
	var icon = Notebook.item_icon(self,str(offer.item_id))
	if icon!=null: head.add_child(Notebook._pic(icon,Vector2(30,30)))
	var words = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation",0)
	var title = _label(Loc.content(str(offer.name)),13)
	title.name = "shop_item_name"
	title.add_theme_font_override("font",Notebook.title_font())
	title.add_theme_color_override("font_color",HUD_INK)
	words.add_child(title)
	var price = int(offer.price)
	var money = int(state.get("money",0))
	var price_row = HBoxContainer.new()
	price_row.add_theme_constant_override("separation",3)
	var coin = UiSkin.tex("icon_coin")
	if coin!=null: price_row.add_child(Notebook._pic(coin,Vector2(10,10)))
	var price_label = _label(str(price) if coin!=null else "%d G" % price,11)
	price_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	price_row.add_child(price_label)
	# “身上有 N 个”写在价钱那一排右边，说明行始终占一行：买过以后下面的数量、买按钮不再整体下移被切掉（2026-11-16 走查）
	var owned = _quantity(str(offer.item_id))
	if owned>0:
		var have = _label(Loc.t("ui.shop.owned",{"count":owned}),9)
		have.autowrap_mode = TextServer.AUTOWRAP_OFF
		have.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		have.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		have.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		price_row.add_child(have)
	words.add_child(price_row)
	head.add_child(words)
	box.add_child(head)
	var note = _offer_note(offer)
	var note_label = _label(note if note!="" else " ",9)
	note_label.name = "shop_meta"
	box.add_child(note_label)
	# 数量：最多买到钱够为止（上限 99）
	var most = clampi(money/maxi(1,price),1,99)
	shop_count = clampi(shop_count,1,most)
	var count_row = HBoxContainer.new()
	count_row.alignment = BoxContainer.ALIGNMENT_CENTER
	count_row.add_theme_constant_override("separation",3)
	var less = _button("−",_shop_count_step.bind(id,-1),24)
	less.name = "shop_less"
	less.disabled = shop_count<=1
	var number = _label(str(shop_count),12)
	number.name = "shop_count"
	number.autowrap_mode = TextServer.AUTOWRAP_OFF
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.custom_minimum_size = Vector2(24,0)
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var more = _button("+",_shop_count_step.bind(id,1),24)
	more.name = "shop_more"
	more.disabled = shop_count>=most
	var more_five = _button("+5",_shop_count_step.bind(id,5),30)
	more_five.name = "shop_more_five"
	more_five.disabled = shop_count>=most
	for part in [less,number,more,more_five]:
		if part is Button and part.disabled: part.modulate.a = 0.45
		count_row.add_child(part)
	box.add_child(count_row)
	var total = price*shop_count
	var can = bool(merchant.open) and bool(offer.can_buy) and money>=total
	var buy = _button(Loc.t("ui.shop.buy_n",{"count":shop_count,"total":total}),_shop_buy.bind(id,str(offer.offer_id)))
	buy.name = "shop_buy"
	buy.disabled = not can
	if buy.disabled: buy.modulate.a = 0.45
	box.add_child(buy)
	# 买得了：写买完还剩多少钱；买不了：写为什么
	var why = "closed" if not merchant.get("open",true) else "away" if merchant.get("keeper_away",false) else "money" if money<total else "other"
	var foot = _label(Loc.t("ui.shop.left_after",{"money":money-total}) if can else Loc.t("ui.shop.cant."+why),9)
	foot.name = "shop_note"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_color_override("font_color",Color("8a7a5c") if can else Color("a0442c"))
	box.add_child(foot)
	return card

func _shop_pick(id: String, offer_id: String) -> void:
	if str(shop_pick.get(id,""))!=offer_id: shop_count = 1
	shop_pick[id] = offer_id
	show_shop(id)

func _shop_count_step(id: String, step: int) -> void:
	# “+5”跳到下一个 5 的倍数：1→5→10（2026-11-16 走查：原来 1→6，凑不出整 5、整 10）
	if step==5: shop_count = (shop_count/5+1)*5
	else: shop_count = maxi(1,shop_count+step)
	show_shop(id)

func _shop_page_turn(id: String, step: int) -> void:
	shop_page[id] = maxi(0,int(shop_page.get(id,0))+step)
	shop_pick.erase(id)
	show_shop(id)

func _shop_buy(id: String, offer_id: String) -> void:
	# 分帧（2026-11-15，见 _split_command）：装厨具、重开窗口等界面数据补完再做；数量马上回到 1。
	var result = _split_command("buy",{"offer_id":offer_id,"quantity":shop_count},_shop_buy_after.bind(id))
	if result.get("ok",false): shop_count = 1

func _shop_buy_after(same: bool, _result: Dictionary, id: String) -> void:
	_install_bought_cookware()
	if same: show_shop(id)

## 商店出售货架（2026-11-18 补齐）：左边格子选要卖的物品，右边物品卡定数量与总价。
func _shop_sell_key(entry: Dictionary) -> String:
	return "%s:%d" % [str(entry.item_id),int(entry.quality)]

func _shop_sell_shelf(id: String, merchant: Dictionary, items: Array) -> void:
	var picked := {}
	var want := str(shop_sell_pick.get(id,""))
	for entry in items:
		if _shop_sell_key(entry)==want:
			picked = entry
			break
	if picked.is_empty():
		picked = items[0]
		shop_sell_pick[id] = _shop_sell_key(picked)
		shop_sell_count = 1
	var most = maxi(1,int(picked.quantity))
	shop_sell_count = clampi(shop_sell_count,1,most)
	var money = int(state.get("money",0))
	var sig = ["sell_shelf",id,items,_shop_sell_key(picked),shop_sell_count,money,bool(merchant.open),bool(merchant.get("keeper_away",false))]
	_sadd(sig,_shop_sell_node.bind(id,merchant,items,picked,shop_sell_count,money))

func _shop_sell_node(id: String, merchant: Dictionary, items: Array, picked: Dictionary, count: int, money: int) -> HBoxContainer:
	var shelf = HBoxContainer.new()
	shelf.name = "ShopSellShelf"
	shelf.add_theme_constant_override("separation",8)
	var left = VBoxContainer.new()
	left.add_theme_constant_override("separation",3)
	shelf.add_child(left)
	var grid = GridContainer.new()
	grid.name = "shop_sell_grid"
	grid.columns = SHELF_COLUMNS
	grid.add_theme_constant_override("h_separation",2)
	grid.add_theme_constant_override("v_separation",2)
	var tip_text := "%s ×%d · %d G" % [str(picked.name),int(picked.quantity),int(picked.unit_price)]
	var tip = _label(tip_text,9)
	tip.name = "shop_sell_hover_name"
	tip.autowrap_mode = TextServer.AUTOWRAP_OFF
	tip.clip_text = true
	tip.custom_minimum_size.x = SHELF_COLUMNS*34+(SHELF_COLUMNS-1)*2
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picked_key = _shop_sell_key(picked)
	for entry in items:
		var cell = _shop_sell_cell(id,entry,_shop_sell_key(entry)==picked_key)
		var hover_text = "%s ×%d · %d G" % [str(entry.name),int(entry.quantity),int(entry.unit_price)]
		cell.mouse_entered.connect(_shop_sell_tip_set.bind(tip,hover_text))
		cell.mouse_exited.connect(_shop_sell_tip_set.bind(tip,tip_text))
		grid.add_child(cell)
	left.add_child(grid)
	left.add_child(tip)
	shelf.add_child(_shop_sell_card(id,merchant,picked,count,money))
	return shelf

func _shop_sell_tip_set(tip: Label, text: String) -> void:
	if is_instance_valid(tip): tip.text = text

func _shop_sell_cell(id: String, entry: Dictionary, picked: bool) -> Button:
	var cell = Button.new()
	cell.name = "sell_"+str(entry.item_id)+"_"+str(int(entry.quality))
	cell.focus_mode = Control.FOCUS_NONE
	cell.custom_minimum_size = Vector2(34,40)
	cell.tooltip_text = "%s ×%d · %d G" % [str(entry.name),int(entry.quantity),int(entry.unit_price)]
	var style = UiSkin.hi("ur_slot",-1,Color("ffe9a0") if picked else Color.WHITE)
	if style!=null:
		for key in ["normal","hover","pressed","disabled"]: cell.add_theme_stylebox_override(key,style)
	var icon = Notebook.item_icon(self,str(entry.item_id))
	if icon!=null:
		var pic = Notebook._pic(icon,Vector2(22,22))
		pic.position = Vector2(6,3)
		pic.size = Vector2(22,22)
		cell.add_child(pic)
	else:
		var short = _label(str(entry.name).left(2),8)
		short.autowrap_mode = TextServer.AUTOWRAP_OFF
		short.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		short.mouse_filter = Control.MOUSE_FILTER_IGNORE
		short.position = Vector2(1,7)
		short.size = Vector2(32,12)
		cell.add_child(short)
	if int(entry.quality)>0:
		var star = UiSkin.quality_node(int(entry.quality),settings.marks_bad(),font,9.0)
		if star!=null:
			star.position = Vector2(2,2)
			cell.add_child(star)
	if int(entry.quantity)>1:
		var qty = _label(str(int(entry.quantity)),7)
		qty.autowrap_mode = TextServer.AUTOWRAP_OFF
		qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		qty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qty.position = Vector2(2,16)
		qty.size = Vector2(29,9)
		qty.add_theme_color_override("font_color",HUD_INK)
		cell.add_child(qty)
	var price = _label(str(int(entry.unit_price)),8)
	price.autowrap_mode = TextServer.AUTOWRAP_OFF
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price.position = Vector2(1,26)
	price.size = Vector2(32,11)
	price.add_theme_color_override("font_color",HUD_INK if bool(entry.can_commit) else Color("a0442c"))
	cell.add_child(price)
	if not bool(entry.can_commit): cell.modulate = Color(1,1,1,0.62)
	cell.pressed.connect(_shop_sell_pick.bind(id,_shop_sell_key(entry)))
	UiMotion.lively(cell,false)
	return cell

func _shop_sell_card(id: String, merchant: Dictionary, picked: Dictionary, count: int, money: int) -> PanelContainer:
	var card = PanelContainer.new()
	card.name = "shop_sell_card"
	card.custom_minimum_size = Vector2(150,0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var style = UiSkin.hi("ur_item_card")
	if style!=null: card.add_theme_stylebox_override("panel",style)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation",3)
	card.add_child(box)
	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation",6)
	var icon = Notebook.item_icon(self,str(picked.item_id))
	if icon!=null: head.add_child(Notebook._pic(icon,Vector2(30,30)))
	var words = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation",0)
	var title = _label(str(picked.name),13)
	title.name = "shop_sell_item_name"
	title.add_theme_font_override("font",Notebook.title_font())
	title.add_theme_color_override("font_color",HUD_INK)
	words.add_child(title)
	var unit = int(picked.unit_price)
	var price_row = HBoxContainer.new()
	price_row.add_theme_constant_override("separation",3)
	var coin = UiSkin.tex("icon_coin")
	if coin!=null: price_row.add_child(Notebook._pic(coin,Vector2(10,10)))
	var price_label = _label(str(unit) if coin!=null else "%d G" % unit,11)
	price_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	price_row.add_child(price_label)
	var have = _label(Loc.t("ui.shop.owned",{"count":int(picked.quantity)}),9)
	have.autowrap_mode = TextServer.AUTOWRAP_OFF
	have.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	have.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	have.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price_row.add_child(have)
	words.add_child(price_row)
	head.add_child(words)
	box.add_child(head)
	var most = maxi(1,int(picked.quantity))
	var count_row = HBoxContainer.new()
	count_row.alignment = BoxContainer.ALIGNMENT_CENTER
	count_row.add_theme_constant_override("separation",3)
	var less = _button("−",_shop_sell_step.bind(id,-1,most),24)
	less.name = "shop_sell_less"
	less.disabled = count<=1
	var number = _label(str(count),12)
	number.name = "shop_sell_count"
	number.autowrap_mode = TextServer.AUTOWRAP_OFF
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.custom_minimum_size = Vector2(24,0)
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var more = _button("+",_shop_sell_step.bind(id,1,most),24)
	more.name = "shop_sell_more"
	more.disabled = count>=most
	var all_btn = _button(Loc.t("ui.shop.sell_all"),_shop_sell_step.bind(id,most,most),30)
	all_btn.name = "shop_sell_all"
	all_btn.disabled = count>=most
	for part in [less,number,more,all_btn]:
		if part is Button and part.disabled: part.modulate.a = 0.45
		count_row.add_child(part)
	box.add_child(count_row)
	var total = unit*count
	var can = bool(picked.can_commit) and bool(merchant.open)
	var sell_btn = _button(Loc.t("ui.shop.sell_n",{"count":count,"total":total}),_shop_sell_commit.bind(id,str(picked.item_id),int(picked.quality),count))
	sell_btn.name = "shop_sell_btn"
	sell_btn.disabled = not can
	if sell_btn.disabled: sell_btn.modulate.a = 0.45
	box.add_child(sell_btn)
	var why = "closed" if not merchant.get("open",true) else "away" if merchant.get("keeper_away",false) else "other"
	var foot = _label(Loc.t("ui.shop.sell_after",{"money":money+total}) if can else Loc.t("ui.shop.cant."+why),9)
	foot.name = "shop_sell_note"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_color_override("font_color",Color("8a7a5c") if can else Color("a0442c"))
	box.add_child(foot)
	return card

func _shop_sell_pick(id: String, key: String) -> void:
	if str(shop_sell_pick.get(id,""))!=key: shop_sell_count = 1
	shop_sell_pick[id] = key
	show_shop(id)

func _shop_sell_step(id: String, step: int, most: int) -> void:
	if step>=most: shop_sell_count = most
	else: shop_sell_count = clampi(shop_sell_count+step,1,most)
	show_shop(id)

func _shop_sell_commit(id: String, item_id: String, quality: int, count: int) -> void:
	_trade("sell",{"shop_id":id,"item_id":item_id,"quality":quality,"quantity":count},show_shop.bind(id))
	shop_sell_count = 1

## 对着耕地的提示（2026-11-11 农牧报告：原来只写“生长中 · 已湿润”）：作物名、还要几天熟（每天都浇水算）、今天浇没浇。
func _plot_hint(plot: Dictionary) -> String:
	var covered = plot.get("watering_coverage",{}).get("covered_today",false)
	var water = Loc.t("ui.plot.water_sprinkler" if plot.get("watering_coverage",{}).get("source","")=="sprinkler" else "ui.plot.water_wet") if covered else Loc.t("ui.plot.water_dry")
	var crop = str(plot.get("crop",""))
	if crop=="": return Loc.t("ui.plot.empty_soil", {"water": water})
	var info = _crop_info(crop)
	var crop_name = str(info.get("name",crop))
	match str(plot.get("stage","")):
		"withered": return Loc.t("ui.plot.withered", {"crop": crop_name})
		"harvest": return Loc.t("ui.plot.ready", {"crop": crop_name})
	var left = 0
	if plot.get("regrowing",false): left = int(info.get("regrow_days",0))-int(plot.get("regrow_progress",0))
	else: left = info.get("stage_days",[0,0,0]).reduce(func(a, x): return a+int(x),0)-int(plot.get("growth",0))
	return Loc.t("ui.plot.growing", {"crop": crop_name, "days": maxi(left,1), "water": water})

func show_shop(id: String) -> void:
	if not started: return
	last_shop_id = id
	if id == "boat_trader":
		BoatTraderView.show_shop(self)
		return
	# 同一家店的窗口开着时就地改，只换变了的行（2026-11-15 剩下的卡顿，见 _rows_apply）。斗虫塔没建好时虫店窗口里那几行
	# （_tower_rows）直接往窗口里加，照旧整窗重建。
	var tower_rows: bool = id=="ahu_insect_shop" and _insects_open() and not session.tower_ready()
	var patch: bool = not tower_rows and _rows_can_patch("shop","shop:"+id)
	# 先按此刻的位置、时间重算一遍：平时视图只在账本变了才刷新，从门口走到柜台不刷新，
	# 窗口会沿用进门时“不在柜台旁”的数据，买的按钮全是灰的（2026-11-11 玩家体验试玩发现）。
	# 买卖之后分帧重开窗口时界面数据刚按此刻同步过（窗口开着时间停着、人不动），不再整份同步一次（2026-11-15，约 10 毫秒）。
	# 窗口开着时点货、加减数量、翻面、换页签也不再整份同步（时间停着、人不动，账本只有命令会改，命令成功后已同步过）。
	# 账本没换、没有分帧同步在做时，只有“人在不在柜台旁”会变：只重取商店那一项（2026-11-15，整份同步第 278 天约 16 毫秒）。
	if not _view_fresh and not patch:
		if session.ledger!=null and session.ledger.get_instance_id()==_view_revision and _tick_sync_stage==0 and _split_after.is_empty() and _split_then.is_empty() and _modal_next.is_empty() and _attach_rest.is_empty():
			state.merchants = session.merchants_view()
		else: _sync_view()
	var merchant = _merchant(id)
	if merchant.is_empty(): return
	var hours = "%02d:%02d–%02d:%02d" % [int(merchant.open_minute)/60,int(merchant.open_minute)%60,int(merchant.close_minute)/60,int(merchant.close_minute)%60]
	var description = Loc.t("ui.shop.desc", {"hours": hours, "status": Loc.t("ui.shop.status_rest" if merchant.get("rest_day",false) else ("ui.shop.status_away" if merchant.get("keeper_away",false) else ("ui.shop.status_open" if merchant.open else "ui.shop.status_closed"))), "money": int(state.get("money",0))})
	if merchant.get("weather_closed",false):
		description = Loc.t("ui.shop.fishing_weather", {"hours":hours})
	if patch:
		modal_text.text = description
		_rows_begin(true,false)
	else:
		_modal_detached = true  # 树外搭好、最后挂上（见 _new_modal、_attach_modal）
		_new_modal(Loc.content(str(merchant.name)),description,"shop",_close_modal)
		modal.set_meta(ROWS_KEY,"shop:"+id)
		if not _attach_later and not tower_rows:
			_rows_open_later(show_shop.bind(id))
			return
		_rows_begin(false,false)
	if not merchant.get("weather_closed",false):
		if merchant.get("keeper_away",false): _guide_problem("shop_keeper_away")
		elif not merchant.get("open",true): _guide_problem("shop_closed")
	var errand = state.get("errand",{})
	if not errand.is_empty() and str(errand.site)==id and not errand.done:
		var ready = errand.found if errand.has("find") else errand.items.keys().all(func(item): return _quantity(str(item))>=int(errand.items[item]))
		_sbutton(Loc.t("ui.shop.errand_btn", {"title": errand.title, "kind": Loc.t("ui.shop.errand_return" if errand.has("find") else "ui.shop.errand_deliver"), "money": int(errand.money)}),_finish_errand.bind(id),not ready)
	# 见面礼、领鱼竿的“打招呼”放在窗口最上面（2026-11-16 走查：原来埋在货架和出售下面，进店第一屏看不到）
	for gift in session.npc_gifts_status(id):
		_sbutton(Loc.t("ui.shop.greet_npc", {"npc": Loc.content(str(gift.npc))}),_receive_gift.bind(str(gift.id),id))
	if id=="laozhou_fishing" and session.rod_gift_ready():
		_sbutton(Loc.t("ui.shop.greet_npc", {"npc": Loc.content(str(session.ROD_GIFT.npc))}),_receive_rod_gift)
	# 店主就在柜台、摊子后面，对着他按互动键开的是店：和店主说话放在窗口第一屏（2026-11-16 走查：原来排在货架、出售下面，要滚到最底）
	var keeper = _nearby_npc()
	if keeper!="":
		for row in _npc_buttons(keeper): _sbutton(str(row[0]),row[1])
	_slabel(Loc.t("ui.shop.section_buy"),12)
	# 货单按种类分页签（2026-11-11 主管定，玩家体验报告第 6 条、农牧报告：春天杂货店 111 行、木工坊 198 行，种子夹在菜谱中间）。
	var money = int(state.get("money",0))
	var catalog_page := _shop_catalog_page(merchant)
	if catalog_page.is_empty(): _slabel(Loc.t("ui.shop.no_season_offers"))
	else:
		_sadd(["tabs",id,catalog_page.order,catalog_page.sizes,catalog_page.tab],_shop_tabs_node.bind(id,catalog_page.order,catalog_page.sizes,catalog_page.tab))
		_shop_shelf(id,merchant,catalog_page.shown,catalog_page.page,catalog_page.pages)
	# 背包升级、鱼谱放在货架下面（2026-11-12）：进店先看到货架
	if id=="mira_grocery":
		var upgrade = state.get("bag",{}).get("upgrade",{})
		if upgrade.is_empty(): _sgraphic("icon_bag",Loc.t("ui.shop.bag_max", {"slots": int(state.get("bag",{}).get("capacity",0))}),str(int(state.get("bag",{}).get("capacity",0))))
		else:
			# 按钮绑的是方法（不是匿名函数），没变时这一行能留着不重建
			var tip = Loc.t("ui.shop.bag_upgrade_btn", {"slots": int(upgrade.slots), "price": int(upgrade.price)})
			_sgraphic("icon_bag",tip,str(int(upgrade.slots)),[[tip,_split_command.bind("backpack_upgrade",{},_backpack_after.bind(id)),merchant.open and money>=int(upgrade.price),"icon_coin",str(int(upgrade.price))]])
	if id=="laozhou_fishing":
		var book=session.fish_book_status()
		var hint: Dictionary = session.daily_fish_hint()
		if not hint.is_empty():
			_slabel(Loc.t("tv.fish_hint.pond", {"fish": _item_name(str(hint.species_id))}))
		_sgraphic("ur_act_fish",Loc.t("ui.shop.fish_book_section", {"count": book.count, "total": book.total}),"%d/%d" % [int(book.count),int(book.total)])
		var prizes={"3":Loc.t("ui.shop.fish_prize.3"),"6":Loc.t("ui.shop.fish_prize.6"),"9":Loc.t("ui.shop.fish_prize.9"),"all":Loc.t("ui.shop.fish_prize.all"),"jingzhe":Loc.t("ui.shop.fish_prize.jingzhe")}
		for row in book.rows:
			var text=Loc.t("ui.shop.fish_row_jingzhe", {"prize": prizes.jingzhe}) if row.id=="jingzhe" else Loc.t("ui.shop.fish_row_all" if row.id=="all" else "ui.shop.fish_row_n", {"n": row.species, "prize": prizes.get(row.id,"")})
			if row.id=="9" and book.rod_max and not row.claimed: text+=Loc.t("ui.shop.fish_rod_max_note")
			_sgraphic("icon_codex",text,str(int(row.species)) if row.id not in ["jingzhe","all"] else "",[[Loc.t("ui.shop.claimed_btn" if row.claimed else "ui.shop.claim_btn"),_trade.bind("fish_book_claim",{"milestone":row.id},show_shop.bind(id)),row.ready and merchant.open and merchant.nearby,"ur_stamp_done" if row.claimed else "ur_sticker_gift"]])
	_slabel(Loc.t("ui.shop.section_sell"),12)
	var sell_items = []
	for item in state.get("inventory",[]):
		var args = {"shop_id":id,"item_id":str(item.id),"quality":int(item.quality),"quantity":1}
		var quote = session.quote_trade("sell",args)
		if not quote.get("ok",false): continue
		sell_items.append({"item_id":str(item.id),"name":str(item.name),"quality":int(item.quality),"quantity":int(item.quantity),"unit_price":int(quote.unit_price),"can_commit":bool(quote.can_commit)})
	if sell_items.is_empty(): _slabel(Loc.t("ui.shop.no_sell_items" if merchant.open else "ui.shop.sell_closed"))
	else: _shop_sell_shelf(id,merchant,sell_items)
	if id=="laotie_blacksmith":
		# 钓竿不在铁匠铺升（2026-11-11 主管定：照新物品总表在滨野渔具摊按钓鱼等级买）。
		var names = {"hoe":Loc.t("ui.tool.hoe"),"watering_can":Loc.t("ui.tool.watering_can"),"axe":Loc.t("ui.tool.axe"),"pickaxe":Loc.t("ui.tool.pickaxe"),"net":Loc.t("ui.tool.net")}
		# 档案 §11（2026-11-09 接上）：金级要先完成黑川源藏 3 心心愿，铂级要到过试炼之窟 60 层；完成他的 1 心心愿后升级打八折。
		var levels = range(GameConfig.TOOL_LEVEL_NAMES.size()).map(func(i): return Loc.t("ui.tool.tier."+str(i)))
		var unlocks: Dictionary = state.get("wish_unlocks",{})
		var discount = bool(unlocks.get("tool_discount",false))
		var deepest = int(session.mine_status().get("deepest",0))
		_sgraphic(PopupView.CraftArt,Loc.t("ui.tool.upgrade_requirements",{"floor":GameConfig.PLATINUM_TOOL_FLOOR,"discount":Loc.t("ui.shop.tool_discount") if discount else ""}),str(GameConfig.PLATINUM_TOOL_FLOOR))
		for tool_id in names:
			var level = int(state.get("tool_levels",{}).get(tool_id,0))
			if level>=GameConfig.TOOL_UPGRADES.size():
				_sgraphic(_item_icon(tool_id),Loc.t("ui.shop.tool_max", {"tool": names[tool_id], "tier": levels[level]}),str(level+1))
				continue
			var cost = GameConfig.TOOL_UPGRADES[level]
			var price = int(round(int(cost[0])*GameConfig.TOOL_DISCOUNT)) if discount else int(cost[0])
			var text = Loc.t("ui.shop.tool_upgrade_row", {"tool": names[tool_id], "cur": levels[level], "next": levels[level+1], "price": price, "item": _item_name(str(cost[1])), "need": int(cost[2]), "have": _quantity(str(cost[1]))})
			var locked = ""
			if level==GameConfig.GOLD_TOOL_LEVEL-1 and not bool(unlocks.get("gold_tools",false)): locked = Loc.t("ui.shop.tool_gold_lock")
			if level==GameConfig.TOOL_UPGRADES.size()-1 and deepest<GameConfig.PLATINUM_TOOL_FLOOR: locked = Loc.t("ui.shop.tool_platinum_lock", {"floor": GameConfig.PLATINUM_TOOL_FLOOR})
			var can = locked=="" and bool(merchant.open) and int(state.get("money",0))>=price and _quantity(str(cost[1]))>=int(cost[2])
			_sgraphic(_item_icon(tool_id),text+locked,"%d → %d" % [level+1,level+2],[[Loc.t("ui.shop.upgrade_btn"),_trade.bind("upgrade_tool",{"tool_id":tool_id},show_shop.bind(id)),can,PopupView.CraftArt]],price,{str(cost[1]):int(cost[2])})
	# 捕虫笼（2026-11-12）：换更大的，笼里的虫跟着过去。
	if id=="ahu_insect_shop" and not state.get("insect_cage",{}).is_empty():
		var have_cage = int(state.insect_cage.get("capacity",0))
		_sgraphic(PopupView.CageArt,Loc.t("ui.shop.cage_section"),str(have_cage))
		for size in session.InsectBoxes.CAGES:
			var spec = session.InsectBoxes.CAGES[size]
			if int(spec.capacity)<=have_cage: continue
			var can_cage = bool(merchant.open) and int(state.get("money",0))>=int(spec.price)
			var cage_icon_path = "res://assets/items/insect_boxes/insect_cage_%s_icon.png" % size
			var cage_icon: Texture2D = load(cage_icon_path) if ResourceLoader.exists(cage_icon_path) else null
			_sgraphic(cage_icon,Loc.t("ui.shop.cage_row", {"name": str(spec.name), "cap": int(spec.capacity), "price": int(spec.price)}),str(int(spec.capacity)),[[Loc.t("ui.shop.equip_btn"),_trade.bind("insect_cage_buy",{"size":size},show_shop.bind(id)),can_cage,"icon_coin",str(int(spec.price))]])
	if id=="ahu_insect_shop" and _insects_open():
		# 斗虫虫包（用户 2026-11-01，格数与价格开发定（用户 2026-11-09 授权））：换更大的，已放的虫留着。
		var have = int(state.get("insect_bag",{}).get("slots",0))
		_sgraphic("ur_pouch_m",Loc.t("ui.shop.bag_section"),str(have))
		for kind in GameConfig.INSECT_BAGS:
			var spec = GameConfig.INSECT_BAGS[kind]
			if int(spec.slots)<=have: continue
			var can_buy = bool(merchant.open) and int(state.get("money",0))>=int(spec.price)
			_sgraphic(INSECT_POUCH_ICONS.get(kind,"ur_pouch_m"),Loc.t("ui.shop.insect_bag_row", {"name": str(spec.name), "slots": int(spec.slots), "price": int(spec.price)}),str(int(spec.slots)),[[Loc.t("ui.shop.buy_btn"),_trade.bind("insect_bag_buy",{"size":kind},show_shop.bind(id)),can_buy,"icon_coin",str(int(spec.price))]])
		# 斗虫馆 2026-11-13 改成商店街的斗虫塔（用户确认）；塔还没建好时照旧在这里全列。
		if not session.tower_ready(): _tower_rows(session.dojo_status(), 0)
	if id=="azhu_workshop":
		# 装饰品（用户 2026-11-02，色块占位；清单已保留的价格为开发定（用户 2026-11-09 授权），不含木桌/木椅/盆栽/落地灯原件项）。
		_sgraphic("ur_act_decor",Loc.t("ui.shop.decor_section"))
		# 新家具装饰（2026-11-10）：按上架批次只列已上架的，没上架的报个数；在别的店卖的不列。
		var shelf = session.decor_shelf()
		var waiting = 0
		for item in GameConfig.DECOR:
			var info = GameConfig.DECOR[item]
			if info.get("reward",false) or info.has("shop"): continue
			if info.has("unlock") and not shelf.get(item,false):
				waiting += 1
				continue
			var where = Loc.t("ui.shop.decor_place." + str(info.place))
			if str(info.get("set","")) != "": where = "%s · %s" % [str(info.set),where]
			_sgraphic("item:"+str(item),"%s · %s · %d" % [str(info.name),where,int(info.price)],"",[[Loc.t("ui.shop.buy_btn"),_trade.bind("decor_buy",{"item_id":item},show_shop.bind(id)),bool(merchant.open) and money>=int(info.price),"icon_coin",str(int(info.price))]])
		if waiting > 0: _sgraphic("ur_slot_locked",Loc.t("ui.shop.decor_waiting", {"n": waiting}),str(waiting))
		# 旧牧棚（2026-11-12 开局与玩法解锁）：修好后田所牧场才卖动物。
		var old_barn=session.barn_repair_status()
		if old_barn.get("available",false) and not old_barn.repaired:
			_sgraphic("ur_act_pen",Loc.t("ui.shop.barn_section"))
			var bparts=["%d G" % int(old_barn.cost.money)]
			for item in old_barn.cost.items:
				bparts.append("%s %d/%d" % [_item_name(item.id),_quantity(item.id),int(item.quantity)])
			_sgraphic("ur_act_pen",Loc.t("ui.shop.repair_barn_row", {"cost": "、".join(bparts)}),"",[[Loc.t("ui.shop.repair_barn_btn"),_trade.bind("repair_barn",{},show_shop.bind(id)),old_barn.can_commit,PopupView.RepairArt]],int(old_barn.cost.money),_popup_cost_items(old_barn.cost.items))
		var barn=session.barn_upgrade_status()
		if barn.get("available",false):
			_sgraphic("ur_act_pen",Loc.t("ui.shop.barn_expand_section"),str(int(barn.capacity)))
			if int(barn.capacity)>=12:
				_sgraphic("ur_stamp_done",Loc.t("ui.shop.barn_expanded"))
			else:
				var parts=["%d G" % int(barn.cost.money)]
				for item in barn.cost.items:
					parts.append("%s %d/%d" % [_item_name(item.id),_quantity(item.id),int(item.quantity)])
				_sgraphic("ur_act_pen",Loc.t("ui.shop.expand_barn_row", {"cost": "、".join(parts)}),"",[[Loc.t("ui.shop.expand_barn_btn"),_trade.bind("expand_barn",{},show_shop.bind(id)),barn.can_commit,PopupView.RepairArt]],int(barn.cost.money),_popup_cost_items(barn.cost.items))
		var greenhouse=session.greenhouse_status()
		if greenhouse.get("available",false):
			_sgraphic("ur_ic_sprout",Loc.t("ui.shop.greenhouse_section"))
			if greenhouse.repaired:
				_sgraphic("ur_stamp_done",Loc.t("ui.shop.greenhouse_done"))
			elif greenhouse.blocked_reason=="greenhouse_key_required":
				_sgraphic("ur_slot_locked",Loc.t("ui.shop.greenhouse_key"))
			else:
				var gparts=["%d G" % int(greenhouse.cost.money)]
				for item in greenhouse.cost.items:
					gparts.append("%s %d/%d" % [_item_name(item.id),_quantity(item.id),int(item.quantity)])
				_sgraphic("ur_ic_sprout",Loc.t("ui.shop.repair_greenhouse_row", {"cost": "、".join(gparts)}),"",[[Loc.t("ui.temple.repair_btn"),_trade.bind("repair_greenhouse",{},show_shop.bind(id)),greenhouse.can_commit,PopupView.RepairArt]],int(greenhouse.cost.money),_popup_cost_items(greenhouse.cost.items))
		var level=int(state.get("kitchen",{}).get("house",0))
		# 2、3 级（档案 house_lv2、house_lv3；2026-11-09 开发定）：先完成森田哲夫的 3 心、7 心心愿。
		var house_lock = {1:["house_lv2",Loc.t("ui.shop.house_wish_lv2")],2:["house_lv3",Loc.t("ui.shop.house_wish_lv3")]}.get(level,[])
		var house_open = house_lock.is_empty() or bool(state.get("wish_unlocks",{}).get(house_lock[0],false))
		_sgraphic("ur_act_door",Loc.t("ui.shop.house_section")+"\n"+Loc.t("ui.shop.house_desc"),str(level+1))
		if level>=3:
			_sgraphic("ur_stamp_done",Loc.t("ui.shop.house_max"))
		else:
			if not house_open: _sgraphic("ur_slot_locked",Loc.t("ui.shop.house_locked", {"wish": house_lock[1]}))
			var cost=GameConfig.HOUSE_UPGRADES[level]
			var parts=["%d G" % int(cost.money)]
			var can=house_open and bool(merchant.open) and bool(merchant.nearby) and money>=int(cost.money)
			for item in cost.items:
				parts.append("%s %d/%d" % [_item_name(item),_quantity(item),int(cost.items[item])])
				can=can and _quantity(item)>=int(cost.items[item])
			_sgraphic("ur_act_door",Loc.t("ui.shop.house_upgrade_row", {"cur": level, "next": level+1, "preview": str(HomeDecor.UPGRADE_PREVIEW.get(level+1,"")), "cost": "、".join(parts)}),"%d → %d" % [level,level+1],[[Loc.t("ui.shop.upgrade_house_btn"),_trade.bind("upgrade_house",{},show_shop.bind(id)),can,PopupView.RepairArt]],int(cost.money),cost.items)
	if id=="suhe_ranch":
		_slabel(Loc.t("ui.shop.pet_section"),12)
		var pet=state.get("livestock",{}).get("pet",{})
		if pet.is_empty():
			var can=bool(merchant.open) and bool(merchant.nearby) and int(state.day)>=2
			_srow(Loc.t("ui.shop.pet_adopt_desc"),[[Loc.t("ui.shop.adopt_cat"),_trade.bind("pet_adopt",{"kind":"cat"},show_shop.bind(id)),can],[Loc.t("ui.shop.adopt_dog"),_trade.bind("pet_adopt",{"kind":"dog"},show_shop.bind(id)),can]])
		else:_slabel(Loc.t("ui.shop.pet_owned", {"name": str(pet.name)}))
		_slabel(Loc.t("ui.shop.pet_toy_section"),12)
		for toy in GameConfig.PET_TOYS:
			_srow("%s · %d G"%[Loc.content(str(GameConfig.PET_TOYS[toy][0])),int(GameConfig.PET_TOYS[toy][1])],[[Loc.t("ui.shop.buy_btn"),_trade.bind("pet_toy_buy",{"item_id":toy},show_shop.bind(id)),bool(merchant.open) and int(state.get("money",0))>=int(GameConfig.PET_TOYS[toy][1])]])
		_slabel(Loc.t("ui.shop.animal_section"),12)
		var sheep = state.get("livestock",{}).get("sheep",false)
		for species in (["chicken","cow","sheep"] if sheep else ["chicken","cow"]):
			var quote = session.quote_trade("animal_buy",{"species":species})
			var title = "%s · %s" % [Loc.t("ui.shop.animal." + species),"%d G" % int(quote.unit_price) if quote.get("ok",false) else _error_text(str(quote.get("error","")))]
			_srow(title,[[Loc.t("ui.shop.buy_one_btn"),_trade.bind("animal_buy",{"species":species},show_shop.bind(id)),quote.get("can_commit",false)]])

		# 田所澄江的心愿（暂定在牧场直接交）：交 5 瓶牛奶后牧场开始卖羊。
		if not sheep:
			_srow(Loc.t("ui.shop.sheep_quest", {"have": _quantity("milk")}),[[Loc.t("ui.shop.sheep_quest_btn"),_trade.bind("sheep_unlock",{},show_shop.bind(id)),_quantity("milk")>=5]])
		# 田所澄江的另两个心愿（2026-11-11 补上原件苏禾心愿）：她 6 心时交 3 份羊毛换自动喂食器；8 心时交大鸡蛋、大牛奶换一头小牛和好感翻倍。
		var sumie = int(state.get("social",{}).get("npc.tadokoro_sumie",{}).get("stars",0))
		var herd_flags: Dictionary = state.get("livestock",{})
		if sheep and not herd_flags.get("feeder",false):
			var wait_feeder = "" if sumie>=6 else Loc.t("ui.shop.ranch_wish_6h")
			_srow(Loc.t("ui.shop.feeder_quest", {"have": _quantity("wool"), "wait": wait_feeder}),[[Loc.t("ui.shop.feeder_quest_btn"),_trade.bind("ranch_wish",{"wish":"feeder"},show_shop.bind(id)),sumie>=6 and _quantity("wool")>=3]])
		if not herd_flags.get("love",false):
			var wait_love = "" if sumie>=8 else Loc.t("ui.shop.ranch_wish_8h")
			_srow(Loc.t("ui.shop.love_quest", {"eggs": _quantity("large_egg"), "milks": _quantity("large_milk"), "wait": wait_love}),[[Loc.t("ui.shop.love_quest_btn"),_trade.bind("ranch_wish",{"wish":"love"},show_shop.bind(id)),sumie>=8 and _quantity("large_egg")>=1 and _quantity("large_milk")>=1]])
	if patch: _rows_commit(description)
	else:
		_attach_modal()
		_rows_end_new()

func show_pond() -> void:
	if not started: return
	var bait = _quantity("bait")
	var on_farm = area==World.FARM
	_new_modal(Loc.t("ui.pond.title_farm" if on_farm else "ui.pond.title_wild"),Loc.t("ui.pond.desc_keys", {"tool": binds.prompt("use_tool"), "left": binds.key_only("move_left"), "right": binds.key_only("move_right"), "cancel": binds.key_only("menu")}),"pond",_close_modal)
	ChoresView.pond(self)  # 2026-11-16 界面图形化：补水、用饵钓、不用饵钓三张动作卡

## 钓鱼照星露谷（用户 2026-11-09）：拿着钓竿左键（或 C）抛竿，不蓄力、每次抛一样远；
## 浮漂漂在地图水面上，鱼试探时浮漂点几下，咬钩时浮漂沉下去、头上冒“！”，这时再点一下才拉进钓鱼小游戏画面；
## 还没咬钩就点是收竿，错过咬钩鱼就跑了。有鱼饵自动挂上。Esc 收竿。
## 抛竿方向（用户 2026-11-12，照星露谷）：只往主角正前方（面朝的上下左右）抛，落点就在这条线上，
## 不跟着鼠标斜着走（用鼠标时点哪边主角先转向那边，见 _input 里的 _face_toward）。没有水就甩一下空竿，不弹字。
## 抛多远、隔着什么能抛（2026-11-15 主管定，照星露谷）：正前方最远 3 格（World.CAST_TILES），中间隔着岸边石壳、钙华、灌木岩石、
## 矮栏这类矮的挡路格也能抛过去，隔着墙、房子、树、林子、崖不行；浮漂落在找到的那片水上，不落在桥面、码头上。规则在 World.cast_target，会话核对用同一套。
func _facing4() -> Vector2:
	return World.facing4(player.facing)

## 抛竿隔着的高格此刻矮了、通了没有（交给 World.cast_target，同会话的 _cast_opened）：农场开局的树砍倒成树桩或清掉了；
## 野树是树桩、小苗、冒芽、空地（视图 wild 里没有的是大树）；关卡的坎清开了。
func _cast_opened(p: Vector2) -> bool:
	var tile = Vector2i((p/16.0).floor())
	if area==World.FARM:
		if not Map.TREE_KINDS.has(Map.obstacle_at(tile)): return false
		var plot = Map.plot_id(tile)
		return cleared.has(plot) or state.get("farm_stumps",{}).has(plot)
	var i = World.tree_index_at(area,p)
	if i>=0 and World.active_wild_tree(area,i): return str(state.get("wild",{}).get("%s|%d" % [area,i],{}).get("stage","tree")) in World.CAST_LOW_TREE_STAGES
	return World.gate_at(area,p,state.get("gates",[]))!=""

## 正前方 dir 这条线上抛得到的水面落点；没有为 Vector2.INF。桥面、码头（水上能走的格）不算水面，浮漂不落在上面（2026-11-14）。
func _cast_spot(dir: Vector2) -> Vector2:
	return World.cast_target(area,player.position,dir,_cast_opened).get("at",Vector2.INF)

## 面前没水：甩一下空竿（抛竿动作播一遍再收回），不弹字。
func _cast_miss() -> void:
	if player==null or player.fish_pose!="": return
	player.set_fish_pose("cast")
	var swing = create_tween()
	swing.tween_method(func(v): player.fish_time = v; player.queue_redraw(),0.0,float(player.CAST_TIME),float(player.CAST_TIME))
	swing.tween_callback(func(): if fishing_id.is_empty() and player.fish_pose=="cast": player.set_fish_pose(""))
	var audio = _audio()
	if audio != null: audio.sfx("rod_cast",-10.0)

func cast_rod() -> Dictionary:
	if not fishing_id.is_empty(): return {"ok":false,"error":"already_fishing"}
	var dir = _facing4()
	var at = _cast_spot(dir)
	if at==Vector2.INF:
		_cast_miss()
		return {"ok":false,"error":"no_water_ahead"}
	player.facing = dir
	var site = World.fishing_site_near(area,player.position,dir,_cast_opened)
	if site.is_empty():
		tell(Loc.t("ui.fishing.cannot_cast"))
		return {"ok":false,"error":"no_fishing_site"}
	var result = _command("fish_start",_cast_args(site))
	if not result.get("ok",false): return result
	fishing_id = str(result.session_id)
	fishing_finishing = false
	fishing_scene_kind = World.fishing_scene_near(area,player.position,dir,_cast_opened)
	fishing_rod = str(held_id) if _is_rod(str(held_id)) else str(state.get("fishing_gear",{}).get("best",""))
	held_keys.clear()
	_end_fishing_show()
	_fish_teases = 0
	var audio = _audio()
	bobber = FishingView.new()
	player.get_parent().add_child(bobber)
	bobber.setup(player,audio)
	bobber.water_kind = fishing_scene_kind  # 水花按这处水的种类染色（2026-11-14 钓鱼手感第三轮）
	_dress_fishing_gear()
	bobber.cast(at)
	# 钓鱼时听得见这处水：池塘、河、海各一种环境声（2026-11-11），收竿后换回地图的环境声。
	if audio != null and not _fish_ambient:
		var water = {"sea":"amb_sea","river":"amb_river","stream":"amb_river"}.get(fishing_scene_kind,"amb_pond")
		var ids = audio.world_ambient.filter(func(a): return a!=water)
		ids.append(water)
		audio.push_ambient(ids)
		_fish_ambient = true
	tell(Loc.t("ui.fishing.casted"))
	return result

## 抛得到水的方向（先看朝向，再看上下左右；规则同抛竿，见 _cast_spot）；没有为零向量。只给试玩、截图工具用。
func _water_direction() -> Vector2:
	var dirs = [Vector2.DOWN,Vector2.UP,Vector2.LEFT,Vector2.RIGHT]
	if player.facing.length()>0.1: dirs.push_front(_facing4())
	for dir in dirs:
		if _cast_spot(dir)!=Vector2.INF: return dir
	return Vector2.ZERO

## 全屏钓鱼小游戏（用户 2026-11-12 定，ui/clear_farm/fishing_screen.gd）：咬钩后切到整屏的水面，没有框；镜头先往浮漂推近，画面再淡进来。
## 右上角齿轮（暂停）和门（放弃这条鱼）用共用组件 GameFrame.corner_buttons；按键说明交给首周便签（guide.gd 的 week_fishing）和拉错时的鼠标提示。
static var ROD_KINDS: Dictionary = preload("res://runtime/rule_tables.gd").fishing_gear().activity_rod_art
var fishing_rod := ""  # 这一竿用的哪根竿（抛竿时手里那根）
var _fish_cam_tween: Tween  # 拉竿时镜头往浮漂推近的补间（收竿时停掉、镜头还原）
func _open_fishing_overlay() -> void:
	if is_instance_valid(fishing_overlay): return
	var scene = fishing_scene_kind
	fishing_overlay = Control.new()
	fishing_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fishing_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(fishing_overlay)
	fishing_canvas = FishingScreen.new()
	fishing_feel = FishingFeel.new(_audio(),settings)
	fishing_canvas.feel = fishing_feel
	fishing_feel.hookset()  # 提竿那一下：画面停一下再推进去、往前冲、手柄强震
	fishing_canvas.shake_scale = 1.0 if settings.get_value("screen_shake") else 0.0
	if settings.marks_bad():
		fishing_canvas.safe_color = settings.good_color()
		fishing_canvas.danger_color = settings.bad_color()
	fishing_canvas.fishing_scene = scene
	fishing_canvas.season = str(state.get("season","spring"))  # 背景水上漂什么叶子
	fishing_canvas.calm = bool(settings.get_value("reduce_motion"))  # 减少动态效果：水只晃一半
	fishing_canvas.position = Vector2.ZERO
	fishing_canvas.size = get_viewport_rect().size
	fishing_overlay.add_child(fishing_canvas)
	var enc = session.fishing_encounter_view()
	var row: Dictionary = state.get("fishing_gear",{}).get("rods",{}).get(fishing_rod,{})
	fishing_canvas.setup_fish(str(enc.get("species","")),bool(enc.get("known",false)),str(enc.get("style","")),str(ROD_KINDS.get(str(row.get("name","")),"bamboo")),str(row.get("charm",{}).get("id","")))
	# 钓鱼玩法深化第一版（2026-11-15）：画面跟天气和时间变（地下河这类有岩顶的不下雨）；大鱼、第一次钓到庆祝，破了尺寸纪录有演出
	fishing_canvas.set_scene_light(str(state.get("weather","sun")),int(state.get("minute",600)),World.sheltered(area))
	fishing_canvas.set_catch_info(int(enc.get("stars",0)),int(enc.get("size_cm",0)),int(enc.get("best_cm",0)))
	GameFrame.corner_buttons(fishing_canvas,show_activity_pause,request_fishing_abandon,22.0)
	# 进场：镜头往浮漂推近，画面淡进来（借剧情镜头的补间，推近时 _update_camera 不抢镜头）
	fishing_overlay.modulate.a = 0.0
	var tw = create_tween().set_parallel(true)
	if camera != null and is_instance_valid(bobber):
		story_cam_tween = tw
		_fish_cam_tween = tw
		tw.tween_property(camera,"zoom",camera.zoom*1.8,0.35).set_trans(Tween.TRANS_SINE)
		tw.tween_property(camera,"position",bobber.bobber_at(),0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(fishing_overlay,"modulate:a",1.0,0.22).set_delay(0.16)

## 钓鱼结算卡（2026-11-12，共用组件 GameFrame.result_card，和每日结算同一张收据纸）：钓到的东西和尺寸，宝箱里的东西；完美盖章。
## 回到地图举鱼、收鱼的同时在上面停一会儿再淡掉。字从文本表取。
func _show_fish_card(result: Dictionary) -> void:
	var r: Dictionary = result.get("result",{})
	if not r.get("caught",false): return
	var ctx: Dictionary = r.get("catch_context",{})
	var junk = str(ctx.get("junk",""))
	var held = junk if junk!="" else str(ctx.get("encounter",{}).get("species_id",""))
	var size = int(ctx.get("size_cm",0)) if junk=="" else 0
	var rows = [{"icon":Notebook.item_icon(self,held),"text":_item_name(held),"amount":Loc.t("ui.fishing.size_cm",{"n":size}) if size>0 else ""}]
	var chest: Dictionary = r.get("treasure_item",{})
	if not chest.is_empty(): rows.append({"icon":Notebook.item_icon(self,str(chest.id)),"text":_item_name(str(chest.id)),"amount":"×%d" % int(chest.get("quantity",1))})
	var card = GameFrame.result_card(font,Loc.t("ui.fishing.result_title"),rows,0,"","ur_stamp_done" if r.get("perfect",false) else "")
	card.position = Vector2(get_viewport_rect().size.x*0.5-80.0,30.0)
	canvas.add_child(card)
	var fade = card.create_tween()
	fade.tween_interval(2.8)
	fade.tween_property(card,"modulate:a",0.0,0.4)
	fade.tween_callback(card.queue_free)

## 测试和旧入口用：照抛竿开钓（bait 现在由有没有鱼饵决定，参数留着兼容）。
func start_fishing(_bait: bool = false) -> Dictionary:
	_close_modal()
	# 旧入口（测试、录像和试玩工具）：正前方没水就先转向上下左右里正前方有水的那一面（玩家抛竿只往正前方，见 cast_rod）。
	var fishable = func(d): return _cast_spot(d)!=Vector2.INF and World.fishing_site_near(area,player.position,d,_cast_opened)!=""
	if not fishable.call(_facing4()):
		for d in [Vector2.DOWN,Vector2.UP,Vector2.LEFT,Vector2.RIGHT]:
			if fishable.call(d):
				player.facing = d
				break
	return cast_rod()

func _fishing_input(left: bool) -> bool:
	return _action_held("move_left" if left else "move_right")

func _advance_fishing(delta: float) -> void:
	if not _catch_wait.is_empty():
		# 钓起那一段演着：开着窗口（暂停）时不计时
		if not is_instance_valid(modal): _catch_wait.left = float(_catch_wait.left)-delta
		if float(_catch_wait.left)<=0.0 or not is_instance_valid(fishing_canvas) or fishing_canvas.catch_show_done():
			var w: Dictionary = _catch_wait
			_catch_wait = {}
			_land_fishing(w.result,str(w.reason),bool(w.early),str(w.stash_id),int(w.stash_count))
		return
	if session.fishing_session==null:
		_close_fishing()
		return
	if not focused or is_instance_valid(modal) or fishing_finishing: return
	var fighting = is_instance_valid(fishing_canvas)
	var left = _fishing_input(true) if fighting else false
	var right = _fishing_input(false) if fighting else false
	# 无障碍“小游戏放慢”：钓鱼的时钟走慢（GameSettings.SLOW_SCALE），反应时间相应放宽，鱼的数值不变。
	# 停帧（2026-11-14 钓鱼手感：提竿、断线、钓起那一下）：这几帧引擎不推进
	var frozen = fishing_feel != null and fishing_feel.frozen()
	if not frozen: session.fishing_session.advance(minf(delta,0.1)*settings.minigame_scale(),left,right)
	var snap = session.fishing_session.snapshot()
	if fighting:
		fishing_canvas.set_fishing_input(left,right)
		fishing_canvas.present("fish",snap,false)
		var tension = float(snap.get("tension",0))
		if is_instance_valid(bobber): bobber.fight(tension)
		if fishing_feel != null and not frozen: fishing_feel.fight(delta,snap,left,right)
	elif is_instance_valid(bobber):
		# 等鱼：鱼每试探一下浮漂点一下、一圈小涟漪；咬钩时一大朵水花、浮漂沉下去、头顶“！”（fishing_view.gd）
		var state_name = str(snap.get("state",""))
		var teases = int(snap.get("teases",0))
		if state_name=="TEASE" and teases!=_fish_teases: bobber.nibble()
		_fish_teases = teases
		bobber.set_bite(state_name=="BITE")
	if not snap.get("result",{}).is_empty(): _finish_fishing()

func _pull_hook() -> void:
	if session.fishing_session==null or fishing_finishing: return
	if session.fishing_session.pull_hook():
		if is_instance_valid(bobber): bobber.hook()
		_open_fishing_overlay()

func _finish_fishing() -> void:
	var reason = str(session.fishing_session.snapshot().get("result",{}).get("reason","")) if session.fishing_session!=null else ""
	var early = reason=="early_pull"
	fishing_finishing = true
	var result = session.command("fish_finish",{"session_id":fishing_id})
	if result.get("ok",false):
		var caught_now = result.get("result",{}).get("caught",false)
		var stash_id = ""
		var stash_count = 0
		if caught_now and is_instance_valid(bobber):
			# 收鱼（2026-11-12）：鱼飞进格子落地才弹获得卡片，这里先压住自动弹。
			var ctx = result.get("result",{}).get("catch_context",{})
			stash_id = str(ctx.get("junk","")) if str(ctx.get("junk",""))!="" else str(ctx.get("encounter",{}).get("species_id",""))
			stash_count = _inventory_count(session.view(),stash_id)-_inventory_count(state,stash_id)
			if stash_count>0: hold_gain(stash_id,stash_count)
		if caught_now and is_instance_valid(fishing_canvas) and fishing_canvas.start_catch_show():
			_catch_wait = {"result":result,"reason":reason,"early":early,"stash_id":stash_id,"stash_count":stash_count,"left":CATCH_WAIT+fishing_canvas.catch_show_extra()}
			return
		# 断线（2026-11-15 用户：缠水草断线要看得出来）：全屏画面里先演线弹回、鱼拖着断线游走、断线图标，演完（或按键跳过）再关
		if reason=="line_broken" and is_instance_valid(fishing_canvas) and fishing_canvas.has_method("start_break_show") and fishing_canvas.start_break_show():
			_catch_wait = {"result":result,"reason":reason,"early":early,"stash_id":stash_id,"stash_count":stash_count,"left":fishing_canvas.break_show_length()+0.1}
			return
		_land_fishing(result,reason,early,stash_id,stash_count)
	elif result.get("error","")=="inventory_full":
		PopupView.open(self,Loc.t("ui.fishing.bag_full_title"),Loc.t("ui.fishing.bag_full_desc"),"fish_full",_close_modal)
		modal_body.add_child(PopupView.badge(self,"ur_bag_full",modal_text.text,"",52.0))
		modal_body.add_child(PopupView.button(self,"ur_ic_trash",Loc.t("ui.fishing.abandon_btn"),_abandon_fishing))
		fishing_finishing = false
	else:
		tell(_error_text(result.get("error","failed")))
		_abandon_fishing()

## 钓完回到地图（钓起的等全屏画面里那一段演完）：地图镜头冲一下，钓完的那段画面（鱼飞出水举过头顶、空钩甩回）交给 fishing_show 演完，
## 浮漂和小游戏照常关掉，再说钓到了什么、弹结算卡。
func _land_fishing(result: Dictionary, reason: String, early: bool, stash_id: String, stash_count: int) -> void:
	if not UiMotion.reduced: _impact_shake("fish_finish",result)  # 钓起：地图镜头冲一下
	var show = bobber
	bobber = null
	if is_instance_valid(show):
		fishing_show = show
		show.hold_finished.connect(_fishing_hold_done)
		show.finished.connect(_fishing_show_done)
	_close_fishing()
	_sync_view()
	var caught = result.get("result",{}).get("caught",false)
	var species = str(result.get("result",{}).get("catch_context",{}).get("encounter",{}).get("species_id",""))
	var size = int(result.get("result",{}).get("catch_context",{}).get("size_cm",0))
	var line = (Loc.t("ui.fishing.caught_size", {"fish": _item_name(species), "size": size}) if size>0 else Loc.t("ui.fishing.caught", {"fish": _item_name(species)})) if caught else (Loc.t("ui.fishing.early") if early else Loc.t("ui.fishing.escaped"))
	var junk = str(result.get("result",{}).get("catch_context",{}).get("junk",""))
	if caught and junk != "":
		line = Loc.t("ui.fishing.junk", {"item": _item_name(junk)})
	var chest = result.get("result",{}).get("treasure_item",{})
	if caught and not chest.is_empty():
		line += Loc.t("ui.fishing.chest", {"item": _item_name(str(chest.id)), "n": int(chest.quantity)})
	tell(line)
	_show_fish_card(result)
	if is_instance_valid(show):
		if caught:
			var held = junk if junk!="" else species
			var visual = _art_visual(_art_id("item",held),{"usage":"icon"})
			show.caught(held,_item_name(held),size if junk=="" else 0,ContentSprite.icon_texture(visual) if not visual.is_empty() else null)
			if stash_count>0:
				var slot = _stash_slot(held)
				show.stash_to = _stash_world(show,slot)
				show.stashed.connect(_fishing_stashed.bind(held,stash_count,slot))
		else:
			show.escaped(early or reason=="cancelled",reason=="line_broken")
	elif caught: _hold_up(junk if junk!="" else species)

## 钓起那一段演着时按了键（移动键以外）、点了鼠标或右上角的门：跳过，马上回地图。
func skip_catch_show() -> void:
	if not _catch_wait.is_empty(): _catch_wait.left = 0.0

func request_fishing_abandon() -> void:
	if not _catch_wait.is_empty():
		skip_catch_show()  # 鱼已经钓上来了：门只是跳过钓起那一段
		return
	if not is_instance_valid(fishing_canvas):
		_abandon_fishing()  # 还没拉进小游戏：直接收竿
		return
	_confirm(Loc.t("ui.fishing.abandon_title"),Loc.t("ui.fishing.abandon_desc"),_abandon_fishing,_close_modal)

func _abandon_fishing() -> void:
	_close_modal()
	var result = session.command("activity_discard",{"session_id":fishing_id})
	_close_fishing()
	_sync_view()
	tell(Loc.t("ui.fishing.abandoned") if result.get("ok",false) else _error_text(result.get("error","failed")))

func _close_fishing() -> void:
	_catch_wait = {}
	fishing_id = ""
	fishing_scene_kind = ""
	fishing_finishing = false
	held_keys.clear()
	if fishing_feel != null: fishing_feel.stop()
	fishing_feel = null
	if is_instance_valid(bobber):
		bobber.stop()
		bobber.queue_free()
	bobber = null
	if _fish_cam_tween != null and _fish_cam_tween.is_valid():
		_fish_cam_tween.kill()
		if story_cam_tween == _fish_cam_tween: story_cam_tween = null
	_fish_cam_tween = null
	_update_camera()
	if is_instance_valid(fishing_canvas): fishing_canvas.feel = null  # 淡出时不再停帧、晃、震（钓起那一段被跳过时鱼还在往上跃）
	if is_instance_valid(fishing_overlay):
		# 退场：全屏画面淡掉，回到地图
		var leaving = fishing_overlay
		var fade = leaving.create_tween()
		fade.tween_property(leaving,"modulate:a",0.0,0.25)
		fade.tween_callback(leaving.queue_free)
	fishing_overlay = null
	fishing_canvas = null
	if not is_instance_valid(fishing_show): _fishing_ambient_off()

## 收起钓完那段画面（又抛竿、换图、开新档时）。
func _end_fishing_show() -> void:
	var show = fishing_show
	fishing_show = null
	if is_instance_valid(show):
		show.stop()
		show.queue_free()

## 举鱼演完：头顶换回快捷栏里举着的东西；整段演完放掉节点、换回地图的环境声。
## 收鱼：鱼进的是快捷栏这一行的第几格（-1 是不在这一行，飞到快捷栏中间）。
func _stash_slot(id: String) -> int:
	var slots: Array = state.get("bag",{}).get("slots",[])
	for i in slots.size():
		var item = slots[i]
		if item is Dictionary and str(item.get("id",""))==id and i/12==hotbar_row: return i%12
	return -1

## 快捷栏那一格（或快捷栏中间）在世界里的位置：HUD 坐标换到屏幕，再换到这一层（地图）的坐标。
func _stash_world(show: Node2D, slot: int) -> Vector2:
	var rect: Rect2 = _hotbar_slot(slot) if slot>=0 else _hotbar_band()
	var screen: Vector2 = hud_values.get_global_transform_with_canvas() * rect.get_center()
	return show.get_global_transform_with_canvas().affine_inverse() * screen  # 地图那一层的父节点自己带变换，换到这个节点自己的坐标

func _inventory_count(view: Dictionary, id: String) -> int:
	var n = 0
	for item in view.get("inventory",[]):
		if str(item.get("id",""))==id: n += int(item.get("quantity",0))
	return n

## 鱼落进格子：格子弹一下、数量跳一下，左下角弹获得卡片。
var _slot_pop := {}
func _fishing_stashed(id: String, count: int, slot: int) -> void:
	if slot>=0: _slot_pop[slot] = Time.get_ticks_msec()
	pop_gain(id,count)
	var audio = _audio()
	if audio != null: audio.ui("item_pickup")

func _fishing_hold_done() -> void:
	_overhead_id = "\n"

func _fishing_show_done() -> void:
	fishing_show = null
	if fishing_id.is_empty(): _fishing_ambient_off()

func _fishing_ambient_off() -> void:
	if not _fish_ambient: return
	_fish_ambient = false
	var audio = _audio()
	if audio != null: audio.pop_ambient()

## 手账（用户 2026-11-08）：主角随身的本子，左页列表、右页详情，右边缘一排索引贴；页面在 ui/clear_farm/notebook.gd。
## 不照搬星露谷的界面（用户：做得一样一看就是抄袭）。page 留空时翻到上次那页。
func show_menu(page: String = "") -> void:
	if not started: return
	guide.note("notebook")
	# 扉页只在开场翻一次；之后按键开手记回背包页（2026-11-16 走查：原来第一次按 E 又是扉页，点“开始记”只会合上，下次还是扉页）
	if page=="": page = "bag" if book_page=="flyleaf" else book_page
	Notebook.open(self,page)

## 手账里点了列表的一项：记下来，重画这一页。
## 手账的二级页面（2026-11-11 界面重设计）：book_detail 是点进去看的那一项（村民、鱼虫的编号），空着是列表；
## book_spread 是列表翻到第几面（村民名册、图鉴一面放不下，分几面翻）。
var book_detail = ""
var book_spread = 0
## 第一晚开场里翻开手记到扉页（2026-11-12 和主线会话对好）：主线会话在开场“爷爷书桌抽屉里找到新笔记本”那一刻调；
## 扉页左边爷爷的字、右边一句引导和“开始记”按钮。按按钮、合上手记（Esc、点书外）或翻到别的页都算看完，调 on_done 一次。
var _journal_intro_done := Callable()
func open_journal_intro(on_done: Callable = Callable()) -> void:
	_journal_intro_done = on_done
	show_menu("flyleaf")

func _journal_intro_close() -> void:
	_close_modal()
	_journal_intro_finish()

func _journal_intro_finish() -> void:
	if not _journal_intro_done.is_valid(): return
	var done := _journal_intro_done
	_journal_intro_done = Callable()
	done.call_deferred()

func _book_open_detail(id: String) -> void:
	book_detail = id
	Notebook.open(self,book_page)

func _book_back() -> void:
	book_detail = ""
	Notebook.reopen(self)

func _book_spread_turn(step: int) -> void:
	book_spread = maxi(0,book_spread+step)
	Notebook.open(self,book_page)

func _book_pick(page: String, id: String) -> void:
	if id!=book_pick and is_instance_valid(modal_body) and modal_body.get_parent() is ScrollContainer: modal_body.get_parent().scroll_vertical = 0
	book_pick = id
	var at: int = FocusNav.index_of(modal,FocusNav.current(modal)) if (kb_nav or binds.last_device=="pad") and is_instance_valid(modal) else -1
	_book_show(page)
	if at>=0 and is_instance_valid(modal): FocusNav.focus_index(modal,at)

func _book_codex_kind(kind: String) -> void:
	codex_kind = kind
	book_pick = ""
	book_detail = ""
	book_spread = 0
	show_menu("codex")

## 图鉴·文书（2026-11-12）：信件、旧记两块；点一条在右页重读。
var codex_docs = "letters"
func _book_codex_docs(part: String) -> void:
	codex_docs = part
	book_pick = ""
	show_menu("codex")
## 旧记的小组（爷爷的笔记、奶奶的日记、老照片、听来的往事、遗物、奶奶的菜谱、石刻与线索）。
var codex_lore = "grandpa"
func _book_codex_lore(group: String) -> void:
	codex_lore = group
	book_pick = ""
	show_menu("codex")
func _book_paper_pick(id: String) -> void:
	book_pick = id
	Notebook.open(self,book_page)
## 收集页点一类，翻到图鉴的那一类。
func _book_codex_jump(kind: String) -> void:
	_book_codex_kind(kind)
## 惊蛰宫修复牌上的“线索与笔记”并进图鉴·文书·旧记（2026-11-12）。
func _open_lore_book() -> void:
	_close_modal()
	codex_kind = "letters"
	codex_docs = "lore"
	book_pick = ""
	book_detail = ""
	show_menu("codex")

## 手账制作页的“制作”（命令照旧检查要站在家门口、材料够）。
func _craft_from_book(id: String) -> void:
	if _command("craft",{"recipe_id":id}).get("ok",false): tell(Loc.t("ui.craft.done_machine" if Config.machines().has(id) else "ui.craft.done_item", {"item": _item_name(id)}))
	show_menu("craft")

func _season_of(day: int) -> String: return ["spring","summer","autumn","winter"][int((day-1)/28)%4]
## 最近玩的存档在哪一季（标题画面的季节，用户 2026-11-12 定）；没有存档或读不出来返回 ""（标题画面就按电脑日期）。只读文件，不动当前这局。
func _parse_json_dict(text: String):
	if text == "": return null
	var parser := JSON.new()
	return parser.data if parser.parse(text) == OK and parser.data is Dictionary else null

func latest_save_season() -> String:
	var saves = _save_list()
	if saves.is_empty(): return ""
	var info := _save_info(str(saves[0].path))
	return str(info.season) if info.ok else ""

func _weekday_text(day: int) -> String:
	return Loc.t("ui.weekday."+str(EconomyRules.WEEKDAYS[posmod(day-1,7)]))

func _calendar_date(day: int) -> String:
	return Loc.t("ui.date.season_day", {"season": Loc.t("ui.season." + _season_of(day)), "day": (day-1)%28+1})
## 界面上的日期一律写“春 3 日”（2026-11-11 农牧报告：原来写开局以来的总天数“夏 · 第 30 天”，看不出这季还剩几天）；
## 不是今年的前面加“第 N 年”，always 为真时总加年份（换天黑幕）。一年 4 季 × 28 天。
func _date_text(day: int, always_year := false) -> String:
	var year = int((maxi(day,1)-1)/112)+1
	var now_year = int((maxi(int(state.get("day",1)),1)-1)/112)+1
	return (Loc.t("ui.date.year_prefix", {"year": year}) if always_year or year!=now_year else "")+_calendar_date(maxi(day,1))

func show_achievements() -> void: show_menu("achievements")

func show_mailbox(read_page: int = 0) -> void:
	var mail = session.letters_status()
	PopupView.open(self,Loc.t("ui.mail.title"),Loc.t("ui.mail.desc"),"mailbox",_close_modal)  # 原来写着“（原件没写正文）”这种开发备注（2026-11-11 玩家体验）
	var letters = mail.get("letters",[]).duplicate()
	letters.reverse()
	# 每页十封旧信，已领和待领的历史信都能翻回去。
	var unread = letters.filter(func(l): return not l.read)
	var archive = letters.filter(func(l): return l.read)
	var read = archive.slice(read_page*10,(read_page+1)*10)
	modal_body.add_child(PopupView.badge(self,"ur_act_mail",modal_text.text,str(unread.size())))
	for letter in unread+read:
		var parts = []
		for item in letter.attachments: parts.append("%s×%d" % [_item_name(str(item)),int(letter.attachments[item])])
		var text = "%s · %s ·《%s》%s" % [_date_text(int(letter.day)),Loc.content(str(letter.sender)),_letter_text(letter,"title"),"" if parts.is_empty() else Loc.t("ui.mail.attached", {"items": "、".join(parts)})]
		# 2026-11-12 界面重设计：没拆的信前面盖一枚“新”章，带东西的贴礼盒贴纸；拆过的字淡一点
		var mark = UiSkin.tex("ur_mail_sealed" if not letter.read else "ur_mail_gift" if not parts.is_empty() else "ur_act_mail")
		var actions = [[Loc.t("ui.mail.read_again"),_show_letter.bind(letter),str(letter.get("body",""))!="","icon_notes"]] if letter.read else [[Loc.t("ui.mail.open_btn"),_read_letter.bind(str(letter.id)),true,"ur_act_mail"]]
		var row = PopupView.card(self,mark,text,actions,PopupView.date_code(int(letter.day)),_letter_text(letter,"title"))
		row.name = "letter_"+str(letter.id).replace(":","_").replace(".","_")
		modal_body.add_child(row)
		# 2026-11-07 走查修：上面这对“已读 / 拆开”原来被下面两行插在中间，已读的信会多出一行“拆开”。
		# 邮件回执、配方补买（2026-11-07）：背包满时附件待领；配方纸误出货后可以从原信补买。
		if letter.read and letter.get("pending",false): modal_body.add_child(PopupView.card(self,"ur_mail_gift",Loc.t("ui.mail.pending_attach"),[[Loc.t("ui.shop.claim_btn"),_claim_letter.bind(str(letter.id)),true,"ur_act_pickup"]]))
		if letter.read and int(letter.get("rebuy",0))>0: modal_body.add_child(PopupView.card(self,"icon_notes",Loc.t("ui.mail.recipe_lost"),[[Loc.t("ui.mail.rebuy_btn", {"price": int(letter.rebuy)}),_rebuy_letter.bind(str(letter.id)),true,"icon_coin",str(int(letter.rebuy))]]))

	if read_page>0: modal_body.add_child(PopupView.card(self,"icon_notes",Loc.t("ui.mail.newer"),[[Loc.t("ui.mail.newer"),show_mailbox.bind(read_page-1),true,"icon_notes"]]))
	if archive.size()>(read_page+1)*10: modal_body.add_child(PopupView.card(self,"icon_notes",Loc.t("ui.mail.older"),[[Loc.t("ui.mail.older"),show_mailbox.bind(read_page+1),true,"icon_notes"]]))

func _read_letter(id: String) -> void:
	var result = _command("letter_read",{"letter_id":id})
	if not result.get("ok",false):
		show_mailbox()
		return
	if not result.result.letter.attachments.is_empty(): tell(Loc.t("ui.mail.got_attach"))
	elif result.result.letter.has("pending"): tell(Loc.t("ui.mail.bag_full"))
	if str(result.result.letter.get("body",""))!="": _show_letter(result.result.letter)
	else: show_mailbox()

## 一封信的正文（2026-11-07 村民来信有正文和署名）。
func _claim_letter(id: String) -> void:
	if _command("letter_claim",{"letter_id":id}).get("ok",false): tell(Loc.t("ui.mail.claimed_attach"))
	show_mailbox()

func _rebuy_letter(id: String) -> void:
	var result = _command("letter_rebuy",{"letter_id":id})
	if result.get("ok",false): tell(Loc.t("ui.mail.rebought", {"item": _item_name(str(result.result.rebuy.item)), "price": int(result.result.rebuy.price)}))
	show_mailbox()

func _letter_text(letter: Dictionary, field: String) -> String:
	if letter.has("edition"): return Loc.content(str(letter.get(field,"")))
	var key := "mail.%s.%s" % [letter.get("id",""),"subject" if field=="title" else field]
	return Loc.t(key) if Loc.has(key) else Loc.content(str(letter.get(field,"")))

func _show_letter(letter: Dictionary) -> void:
	PopupView.open(self,"《%s》" % _letter_text(letter,"title"),Loc.t("ui.mail.letter_sub", {"sender": Loc.content(str(letter.get("sender",""))), "date": _date_text(int(letter.get("day",0)))}),"mailbox",show_mailbox)
	var sender = str(letter.get("sender",""))
	var face = portrait(session.Village.id_by_name(sender))
	modal_body.add_child(PopupView.badge(self,face if face!=null else UiSkin.tex("ur_act_mail"),modal_text.text,PopupView.date_code(int(letter.get("day",0))),36.0))
	var gifts = PopupView.flow()
	for id in letter.get("attachments",{}):
		gifts.add_child(PopupView.badge(self,_item_icon(str(id)),_item_name(str(id)),str(int(letter.attachments[id]))))
	if gifts.get_child_count()>0: modal_body.add_child(gifts)
	else: gifts.free()
	# 2026-11-12 界面重设计：正文写在一张信纸上，署名靠右
	var paper = PanelContainer.new()
	paper.name = "letter_paper"
	var sheet = UiSkin.hi("ur_receipt")
	if sheet!=null: paper.add_theme_stylebox_override("panel",sheet)
	var lines = VBoxContainer.new()
	lines.add_theme_constant_override("separation",6)
	paper.add_child(lines)
	var body = _label(_letter_text(letter,"body"),11)
	body.add_theme_color_override("font_color",HUD_INK)
	lines.add_child(body)
	if str(letter.get("signoff",""))!="":
		var sign = _label(Loc.content(str(letter.signoff)),11)
		sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sign.add_theme_font_override("font",Notebook.title_font())
		sign.add_theme_color_override("font_color",HUD_INK)
		lines.add_child(sign)
	modal_body.add_child(paper)
	# 只渐显，正文的位置由容器排版，避免盖住上方的发件人卡。
	paper.modulate.a = 0.0
	paper.create_tween().tween_property(paper,"modulate:a",1.0,0.12 if UiMotion.reduced else 0.2)

var home_tip_shown := 0
func _enter_home() -> void:
	_close_modal()
	var r = session.enter_home()
	if not r.get("ok",false):
		tell(_error_text(str(r.get("error",""))))
		return
	area = "home"; player.position = session.player_position
	_apply_area(); _sync_view()
	# 只在这次启动头两次进屋时说，并且提到床（2026-11-16 走查：原来每次进屋都出、只说布置家里）
	if home_tip_shown<2:
		home_tip_shown += 1
		tell(Loc.t("ui.home.entered"))
	story_check = true
	if home_tour_level>0 and home_tour_level==World.home_level: _home_tour()
## 布置家里（用户 2026-11-02，色块占位）：换墙纸地板、把室内装饰放在脚下、收起脚下的。
## 家里按互动键对着什么（2026-11-09）：离电视、灶台、床、书架哪个最近又够得着就是哪个（"tv"、"stove"、"bed"、"shelf"），都不在旁边为 ""。
func _home_spot() -> String:
	var best = ""
	var best_d = INF
	if area=="home":
		var tv_d = player.position.distance_to(World.home_tv().get_center()+Vector2(0,World.home_tv().size.y))
		if tv_d<=World.HOME_TV_REACH:
			best = "tv"; best_d = tv_d
		var stove_d = HomeLayout.stove_distance(World.home_level,area,player.position)
		if stove_d<best_d:
			best = "stove"; best_d = stove_d
		var altar_d = HomeLayout.altar_distance(World.home_level,area,player.position)
		if altar_d<best_d:
			best = "altar"; best_d = altar_d
	var home: Dictionary = state.get("decor",{}).get(area,{})
	for key in home:
		# 床旁边睡觉；书架旁边翻博物笔记（2026-11-11）。
		var kind = "bed" if GameConfig.is_bed(str(home[key])) else "shelf" if GameConfig.decor_item(str(home[key]))=="decor_shelf" else ""
		if kind=="": continue
		var size = GameConfig.decor_size(home[key])
		var r = Rect2(int(key.get_slice(",",0))*16,int(key.get_slice(",",1))*16,size.x*16,size.y*16)
		var spot_d = (player.position-player.position.clamp(r.position,r.end)).length()
		if spot_d<=HomeLayout.BED_REACH and spot_d<best_d:
			best = kind; best_d = spot_d
	# 储物箱存东西、制作台制作（2026-11-11 主管定）
	for key in home:
		var item = GameConfig.decor_item(str(home[key]))
		if not item in ["decor_storage","decor_workbench"]: continue
		var size = GameConfig.decor_size(home[key])
		var d = HomeLayout.piece_distance(Rect2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)),size.x,size.y),player.position)
		if d<=HomeLayout.PIECE_REACH and d<best_d:
			best = "storage" if item=="decor_storage" else "workbench"; best_d = d
	# 虫箱：走近按互动键打开（2026-11-12，箱子编号是“区域:格子键”，会话里同一个）
	for key in home:
		if BoxLayout.parse(GameConfig.decor_item(str(home[key]))).is_empty(): continue
		var bsize = GameConfig.decor_size(home[key])
		var bd = HomeLayout.piece_distance(Rect2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)),bsize.x,bsize.y),player.position)
		if bd<=HomeLayout.PIECE_REACH and bd<best_d:
			best = "insect_box"; best_d = bd; home_box_id = "%s:%s" % [area,key]
	# 床边的种子袋（2026-11-12）：开局家里唯一的种子，打开一次就收起来。
	if area=="home" and state.get("seed_bag",false):
		var bag_d = HomeLayout.piece_distance(Rect2i(session.seed_bag_spot(),Vector2i.ONE),player.position)
		if bag_d<=HomeLayout.PIECE_REACH and bag_d<best_d:
			best = "seed_bag"; best_d = bag_d
	# 爷爷木桌的抽屉（2026-11-16）：开场演过以后、还没拉开时，走到木桌旁按互动键拉开，拿到爷爷的观察笔记和奶奶的手记。
	if area=="home" and state.get("drawer",false) and session.main_story_status().get("seen",{}).has("opening"):
		var drawer_d = HomeLayout.piece_distance(session.drawer_spot(),player.position)
		if drawer_d<=HomeLayout.PIECE_REACH and drawer_d<best_d+4.0:
			best = "drawer"; best_d = drawer_d
	# 能开关的家具（2026-11-16）：灯、火盆、电视、收音机、留声机、风扇、竹帘、障子，离得最近的那件
	home_switch_key = ""
	for key in home:
		var sitem = GameConfig.decor_item(str(home[key]))
		if FurnitureSwitch.kind(sitem)=="": continue
		var ssize = GameConfig.decor_size(home[key])
		var sd = HomeLayout.piece_distance(Rect2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)),ssize.x,ssize.y),player.position)
		if sd<=float(FurnitureSwitch.rules().get("reach",22)) and sd<best_d:
			best = "switch"; best_d = sd; home_switch_key = area+":"+str(key)
	return best
var home_box_id := ""
var home_switch_key := ""

## 祖父母线（2026-11-12，runtime/grandparents.gd，暂定）：身边有没有拿到了、还没挖的谜题页挖掘点。
func _grandpa_dig_near() -> String:
	if not started: return ""
	for dig in session.grandpa_digs(area):
		if player.position.distance_to(Vector2(dig.at))<=Grandparents.DIG_REACH: return str(dig.page)
	return ""

## 拿到爷爷的散页、照片、遗物、奶奶的菜谱、村民的回忆时（2026-11-16 用户：捡种子袋弹出的“旧记”大窗口没必要）：
## 不再弹窗打断，悄悄收进图鉴·文书·旧记，屏幕右边出一张小纸条“旧记多了一页”；菜谱照旧学会（纸条上顺带一句），
## 遗物照旧放家里储物箱（文书里写着“还在家里储物箱”）。所有拿到旧记的地方都走这里。
func _records_quiet(rows: Array, _dig: Dictionary = {}, _page: Dictionary = {}) -> void:
	var learned := []
	for row in rows:
		if row.has("dish"):
			# 学菜谱的命令不在这一帧做（2026-11-16 帧耗时检查：一条约 17 毫秒，和房屋升级后的收尾挤在同一帧超标）：
			# 排进 _records_learn，之后每帧做一条（_records_step）；纸条当场写上学会的菜名。
			_records_learn.append(str(row.id))
			learned.append(str(row.dish_name))
	var text = Loc.t("ui.journal.one_new") if rows.size()<=1 else Loc.t("ui.journal.many_new", {"n": rows.size()})
	if not learned.is_empty(): text += Loc.t("ui.journal.learned_recipes", {"recipes": "」「".join(learned)})
	_records_toast(text)

## 屏幕右边的小纸条：滑进来，停几秒自己淡掉，不挡点击、不占按键。
var records_toast: PanelContainer = null
func _records_toast(text: String) -> void:
	if canvas==null: return
	if is_instance_valid(records_toast): records_toast.queue_free()
	records_toast = PanelContainer.new()
	records_toast.name = "RecordsToast"
	records_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style = StyleBoxFlat.new()
	style.bg_color = Color("f8eccb")
	style.border_color = Color("9c8460")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0.2,0.12,0.05,0.25)
	style.shadow_size = 2
	style.content_margin_left = 6; style.content_margin_right = 8; style.content_margin_top = 3; style.content_margin_bottom = 3
	records_toast.add_theme_stylebox_override("panel",style)
	var row = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",4)
	records_toast.add_child(row)
	var icon = TextureRect.new()
	icon.texture = UiSkin.tex("ur_note")
	icon.custom_minimum_size = Vector2(14,14)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label = _label(text,9)
	label.name = "RecordsToastText"
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_color_override("font_color",Color("3b3326"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	canvas.add_child(records_toast)
	records_toast.reset_size()
	var size = records_toast.get_combined_minimum_size()
	var at = Vector2(get_viewport_rect().size.x-size.x-6.0,86.0)  # 状态卡和设置齿轮下面
	records_toast.position = at+Vector2(0 if UiMotion.reduced else 24,0)
	records_toast.modulate.a = 0.0 if not UiMotion.reduced else 1.0
	var tw = records_toast.create_tween()
	tw.tween_property(records_toast,"position",at,0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(records_toast,"modulate:a",1.0,0.2)
	tw.tween_interval(3.5)
	tw.tween_property(records_toast,"modulate:a",0.0,0.6)
	tw.tween_callback(records_toast.queue_free)
	var a = _audio()
	if a!=null and a.has_sfx("paper_rustle"): a.sfx("paper_rustle",-14.0)

## 聊天、送礼时翻出的旧记先攒着（_records_hold），等对话框关了再出小纸条（_records_step 每帧看），免得抢在心愿回应前面。
var _records_hold := false
var _records_after := []
func _records_later(rows: Array, dig: Dictionary, page: Dictionary) -> void:
	if _records_hold:
		_records_after = [rows,dig,page]
		return
	call_deferred("_records_quiet",rows,dig,page)

var _records_learn := []
func _records_step() -> void:
	if not _records_learn.is_empty() and _split_after.is_empty() and _split_then.is_empty() and _tick_sync_stage==0:
		_split_command("grandma_recipe_learn",{"lore_id":str(_records_learn.pop_front())})
		return
	if not _records_after.is_empty() and not is_instance_valid(modal) and _split_after.is_empty() and _split_then.is_empty() and str(battle_id)=="" and not match_active and not _overlay_open():
		var later: Array = _records_after
		_records_after = []
		_records_quiet(later[0],later[1],later[2])

## 图在后台线程读、读好那一帧贴上（2026-11-15 剩下的卡顿：房子升级后弹出的旧记窗口原来当场读旧照片，搭窗口那一下约 24 毫秒，
## 就是原来记的“房屋升级后引擎侧约 35 毫秒”那一帧）。已在缓存里的当场贴；后台读不了的照旧当场读。图框大小先按原样占好，排版不变。
var _textures_waiting := {}
func _texture_later(pic: TextureRect, path: String) -> void:
	if ResourceLoader.has_cached(path):
		pic.texture = load(path)
		return
	if _textures_waiting.has(path):
		_textures_waiting[path].append(pic)
		return
	if ResourceLoader.load_threaded_request(path)!=OK:
		pic.texture = load(path)
		return
	_textures_waiting[path] = [pic]

func _poll_textures() -> void:
	if _textures_waiting.is_empty(): return
	for path in _textures_waiting.keys():
		var status = ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		var tex = ResourceLoader.load_threaded_get(path) if status==ResourceLoader.THREAD_LOAD_LOADED else load(path)
		for pic in _textures_waiting[path]:
			if is_instance_valid(pic): pic.texture = tex
		_textures_waiting.erase(path)

## 一段对白按顺序放进屏幕下方的对话框（2026-11-16 开场到村以后、第 1 天拉抽屉用）：每条 {"name", "text", "face"（立绘或 null）}，
## 名字空的是旁白或主角心里话；按继续一句接一句，最后一句关掉后调 on_done。
func say_lines(lines: Array, on_done: Callable = Callable()) -> void:
	if lines.is_empty():
		if on_done.is_valid(): on_done.call()
		return
	var line: Dictionary = lines[0]
	var rest := lines.slice(1)
	var face = line.get("face")
	_new_modal(str(line.get("name","")),str(line.get("text","")),"dialogue",func(): say_lines(rest,on_done),face if face is Texture2D else null)
	_type_page()

## 拉开爷爷木桌的抽屉（2026-11-16 用户定，从开场第一晚挪到第 1 天）：面朝木桌、抽屉声，两句心里话，拿到爷爷的观察笔记·一（夹着第一张照片）
## （奶奶的持家手记一开始就在手账里，这里只是在抽屉里看到它）。
func _open_drawer() -> void:
	var result = _command("home_drawer_open")
	if not result.get("ok",false): return
	var desk: Rect2i = session.drawer_spot()
	var to = Vector2(desk.get_center())*16.0-player.position
	if to.length()>0.1: player.facing = (Vector2(signf(to.x),0) if absf(to.x)>absf(to.y) else Vector2(0,signf(to.y)))
	player.queue_redraw()
	var audio = _audio()
	if audio != null: audio.sfx("drawer_open",-3.0)
	say_lines([
		{"name":"","text":Loc.wrap("ui.opening.drawer_found","哎，抽屉底竟然收着两册旧本。薄旧缺页的写满虫子观察，是爷爷的；厚实满满当当那册，全记着奶奶的持家手记。")},
		{"name":"","text":Loc.wrap("ui.opening.home_now","打今儿起这儿便是我正经的家。且拿爷爷备好的本子，把村里的日子一笔笔抄留下来。")},
	],func(): tell(Loc.t("ui.home.got_grandpa_note")))

## 家里床边的种子袋（2026-11-12）：没打开时画在 session.seed_bag_spot() 那一格，打开后撤掉。
## 图是美术会话 11-12 切的旧粗麻布袋摆件（42×45，出图记录 art_work/opening_20261112/），脚底对齐格子下沿正中。
const SEED_BAG_ART := "res://assets/map_interior/upgrade/home_seed_bag.png"
func _sync_seed_bag() -> void:
	if not area_roots.has("home"): return
	var root: Node = _area_holder("home")
	var bag = root.get_node_or_null("种子袋")
	var want: bool = state.get("seed_bag",false)
	if want and bag==null and ResourceLoader.exists(SEED_BAG_ART):
		bag = Sprite2D.new()
		bag.name = "种子袋"
		bag.texture = load(SEED_BAG_ART)
		bag.centered = false
		bag.scale = Vector2(0.25,0.25)
		bag.offset = Vector2(-bag.texture.get_width()/2.0,-bag.texture.get_height())
		bag.position = Vector2(session.seed_bag_spot())*16.0+Vector2(8,16)
		root.add_child(bag)
	elif not want and bag!=null:
		root.remove_child(bag)
		bag.queue_free()

## 家里的储物箱（2026-11-11 主管定）：站在储物箱旁按互动键存取，和农场上的箱子一样（工具留在身上）。
## 把翻出来的遗物收进背包（祖父母线，2026-11-12）。
func _take_keepsake(id: String) -> void:
	_command("keepsake_take",{"lore_id":id})
	if modal_kind=="home_storage": show_home_storage()

## 储物箱（2026-11-16 界面图形化：箱子和背包两边格子，点、右键、拖都能搬，见 storage_view.gd）。
func show_home_storage() -> void:
	StorageView.show_storage(self)

func _home_storage_command(action: String, item: String, quality: int, quantity: int) -> void:
	if _command(action,{"plot_id":HomeLayout.STORAGE,"item_id":item,"quality":quality,"quantity":quantity}).get("ok",false): show_home_storage()
	else: _close_modal()

## 这里能不能制作（2026-11-11）：家门口，或者家里的制作台旁边。手账制作页用。
func craft_here() -> bool:
	return (area==World.FARM and Map.near_home(player.position,cleared)) or _home_spot()=="workbench"

## 家里（含二楼）摆着床没有：没床时家门口菜单留着“睡觉”。
func _has_bed() -> bool:
	for floor in ["home",HOME_UPSTAIRS]:
		if state.get("decor",{}).get(floor,{}).values().any(func(i): return GameConfig.is_bed(str(i))): return true
	return false

## 布置家里（2026-11-11 主管定，原来是“把××摆在面前”的按钮）：菜单按落地、地毯、挂墙、桌上小件、墙纸、地板分类；
## 选一件拿在手上，菜单收起，面前地上出现占地框（能摆绿、不能摆红），互动键或用工具键放下，R 或 Tab 转向，手账键放回；
## 面前那件能“拿起来挪”（放回就回原处）或收进背包；能“撤销上一步”。界面样子等界面重设计，这里先用现有风格。
var decor_category := "floor"
var decor_hold := {}       # 拿在手上的：{item, dir, from: {x, y, value, area}（挪的时候）, at, error}
var decor_undo: Array = [] # 撤销记录（只在这一趟游戏里，不进存档），格式见 home_decor.gd
var _decor_ghost_key := ""
func show_decor() -> void:
	PopupView.open(self,Loc.t("ui.decor.title"),Loc.t("ui.decor.desc", {"place_key": binds.prompt("interact"), "rot_a": binds.key_only("restore"), "rot_b": binds.key_only("hotbar_row"), "cancel": binds.key_only("menu")}),"decor",_close_modal)
	var home: Dictionary = state.get("decor",{}).get(area,{})
	var key = session.decor_take_key(home,_decor_front(),"")
	if key!="":
		var item = GameConfig.decor_item(home[key])
		var name = _item_name(item)
		modal_body.add_child(PopupView.card(self,_item_icon(item),Loc.t("ui.decor.facing", {"name": name}),[[Loc.t("ui.decor.move_btn"),_decor_pick_up,true,"ur_act_place"],[Loc.t("ui.decor.store_btn"),_decor_store,true,"icon_bag"]]))
	if not decor_undo.is_empty(): modal_body.add_child(PopupView.button(self,"ur_ic_back",HomeDecor.undo_text(decor_undo.back()),_decor_undo_last))
	var quantities = {}
	for id in GameConfig.DECOR: quantities[id] = _quantity(id)
	var tabs = PopupView.flow()
	var icons = {"floor":"ur_decor_floor","rug":"ur_decor_rug","wall":"ur_decor_wall","top":"ur_decor_top","wallpaper":"ur_decor_wallpaper","flooring":"ur_decor_flooring"}
	for c in HomeDecor.CATEGORIES:
		var count = HomeDecor.items_in(c[0],quantities).size()
		var tab = PopupView.button(self,icons[c[0]],Loc.t("ui.popup.decor.category."+str(HomeDecor.CATEGORIES.find(c))),_decor_tab.bind(c[0]),true,str(count))
		PopupView.selected(tab,c[0]==decor_category)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tab)
	modal_body.add_child(tabs)
	var list = HomeDecor.items_in(decor_category,quantities)
	if list.is_empty(): modal_body.add_child(PopupView.badge(self,"ur_ic_box",Loc.t("ui.decor.empty_cat", {"key": binds.prompt("interact")})))
	var pieces = PopupView.flow()
	for id in list:
		var info = GameConfig.DECOR[id]
		if decor_category in ["wallpaper","flooring"]: pieces.add_child(PopupView.button(self,_item_icon(id),Loc.t("ui.decor.apply_style", {"name": str(info.name), "have": int(quantities[id])}),_decor_style.bind(id),true,str(int(quantities[id]))))
		else: pieces.add_child(PopupView.button(self,_item_icon(id),HomeDecor.item_label(id,int(quantities[id])),_decor_hold_start.bind(id),true,str(int(quantities[id]))))
	modal_body.add_child(pieces)
	var slot = {"wallpaper":"wall","flooring":"floor"}.get(decor_category,"")
	if slot!="" and state.get("decor",{}).has(slot): modal_body.add_child(PopupView.button(self,"ur_ic_back",Loc.t("ui.decor.reset_wall" if slot=="wall" else "ui.decor.reset_floor"),_decor_style.bind("",slot)))
func _decor_tab(category: String) -> void:
	decor_category = category
	show_decor()

## 拿起一件（从背包，或者 from 给了就是从地上拿起来挪）。
func _decor_hold_start(item: String, dir: String = "down", from: Dictionary = {}) -> void:
	_close_modal()
	decor_hold = {"item":item,"dir":dir if dir in GameConfig.decor_dirs(item) else "down","from":from}
	_decor_ghost_key = ""
	tell(Loc.t("ui.decor.holding_hint", {"name": str(GameConfig.DECOR[item].name), "place_key": binds.prompt("interact"), "rot_a": binds.key_only("restore"), "rot_b": binds.key_only("hotbar_row"), "cancel": binds.key_only("menu")}))
## 每帧：手上家具要摆的位置跟着人走，变了才重算能不能摆、重画占地框。
func _update_decor_hold() -> void:
	if decor_hold.is_empty(): return
	if not area in ["home",HOME_UPSTAIRS]:
		_decor_cancel()
		return
	var value = HomeDecor.value_of(decor_hold.item,decor_hold.dir)
	var at = _decor_anchor(value,_decor_front())
	var me = Vector2i((player.position/16.0).floor())
	var key = "%s|%s|%d,%d|%d,%d|%d" % [area,value,at.x,at.y,me.x,me.y,_view_revision]
	if key==_decor_ghost_key: return
	_decor_ghost_key = key
	decor_hold.at = at
	decor_hold.error = session.decor_place_error(World.home_level,area,state.get("decor",{}).get(area,{}),decor_hold.item,at.x,at.y,decor_hold.dir,me,state.get("spouse_room",[]) if area=="home" else [])
	area_roots[area].set_ghost({"rect":Rect2i(at,GameConfig.decor_size(value)),"ok":decor_hold.error=="","value":value})
func _decor_hold_end() -> void:
	decor_hold = {}
	_decor_ghost_key = ""
	for id in ["home",HOME_UPSTAIRS]:
		if area_roots.has(id): area_roots[id].set_ghost({})
## 放下：成功就记一步撤销；从背包拿的同一件还有就接着拿着。
func _decor_drop() -> void:
	_decor_ghost_key = ""
	_update_decor_hold()
	if decor_hold.is_empty(): return
	var h = decor_hold
	if str(h.get("error",""))!="":
		tell(_error_text(str(h.error)))
		return
	var value = HomeDecor.value_of(h.item,h.dir)
	if not _command("decor_place",HomeDecor.place_args(value,h.at.x,h.at.y)).get("ok",false): return
	var to = {"x":h.at.x,"y":h.at.y,"value":value,"area":area}
	_decor_remember({"type":"place","to":to} if h.from.is_empty() else {"type":"move","from":h.from,"to":to})
	if h.from.is_empty() and _quantity(h.item)>0:
		_decor_ghost_key = ""
		return
	_decor_hold_end()
## 转向：椅子、床、卡座按 下→左→上→右 转。
func _decor_rotate() -> void:
	var dirs = ["down","left","up","right"].filter(func(d): return d in GameConfig.decor_dirs(decor_hold.item))
	if dirs.size()<2:
		tell(Loc.t("ui.decor.cannot_rotate"))
		return
	decor_hold.dir = dirs[(dirs.find(decor_hold.dir)+1)%dirs.size()]
	_decor_ghost_key = ""
## 放回：从背包拿的就是不摆了；拿起来挪的摆回原处（换了一层摆不回去就留在背包）。
func _decor_cancel() -> void:
	var h = decor_hold
	_decor_hold_end()
	var from: Dictionary = h.get("from",{})
	if from.is_empty(): return
	if str(from.area)==area and _command("decor_place",HomeDecor.place_args(str(from.value),int(from.x),int(from.y))).get("ok",false):
		tell(Loc.t("ui.decor.returned"))
	else: tell(Loc.t("ui.decor.stored", {"name": str(GameConfig.DECOR[h.item].name)}))
## 面前那件：拿起来挪（拿在手上）或收进背包。
func _decor_front_piece() -> Dictionary:
	var home: Dictionary = state.get("decor",{}).get(area,{})
	var key = session.decor_take_key(home,_decor_front(),"")
	if key=="": return {}
	return {"x":int(key.get_slice(",",0)),"y":int(key.get_slice(",",1)),"value":str(home[key]),"area":area}
func _decor_pick_up() -> void:
	var piece = _decor_front_piece()
	var front = _decor_front()
	if piece.is_empty() or not _command("decor_take",{"x":front.x,"y":front.y}).get("ok",false): return
	_decor_hold_start(GameConfig.decor_item(piece.value),GameConfig.decor_dir(piece.value),piece)
func _decor_store() -> void:
	var piece = _decor_front_piece()
	var front = _decor_front()
	if piece.is_empty() or not _command("decor_take",{"x":front.x,"y":front.y}).get("ok",false): return
	_decor_remember({"type":"take","from":piece})
	show_decor()
## 换墙纸、地板（id 为空就是换回原来的）。
func _decor_style(id: String, slot: String = "") -> void:
	var at = slot if id=="" else str(GameConfig.DECOR[id].place)
	var old = str(state.get("decor",{}).get(at,""))
	if _command("decor_style",{"item_id":id,"slot":at} if id=="" else {"item_id":id}).get("ok",false):
		_decor_remember({"type":"style","slot":at,"old":old,"new":id})
	show_decor()
func _decor_remember(entry: Dictionary) -> void:
	decor_undo.append(entry)
	while decor_undo.size()>HomeDecor.UNDO_LIMIT: decor_undo.pop_front()
## 撤销上一步：按记录反着做一遍（都走正式命令）；要在那一层才能撤销。
func _decor_undo_last() -> void:
	if decor_undo.is_empty(): return
	var entry: Dictionary = decor_undo.back()
	var where = HomeDecor.undo_area(entry)
	if where!="" and where!=area:
		tell(Loc.t("ui.decor.undo_wrong_area", {"area": World.area_name(where)}))
		return
	decor_undo.pop_back()
	for step in HomeDecor.undo_commands(entry):
		if not _command(step[0],step[1]).get("ok",false): break
	show_decor()
## 面前那一格（朝向取横竖里大的那个；没朝向算朝下）。
func _decor_front() -> Vector2i:
	var f = player.facing if player.facing!=Vector2.ZERO else Vector2.DOWN
	var step = Vector2i(int(signf(f.x)),0) if absf(f.x)>absf(f.y) else Vector2i(0,int(signf(f.y)))
	return Vector2i((player.position/16.0).floor())+step
## 摆在面前时家具的左上角：朝下、朝上的横着居中、紧挨着人；朝左、朝右的竖着居中。
func _decor_anchor(value: String, front: Vector2i) -> Vector2i:
	var size = GameConfig.decor_size(value)
	var me = Vector2i((player.position/16.0).floor())
	var step = front-me
	if step.y>0: return Vector2i(front.x-(size.x-1)/2,front.y)
	if step.y<0: return Vector2i(front.x-(size.x-1)/2,front.y-size.y+1)
	if step.x<0: return Vector2i(front.x-size.x+1,front.y-(size.y-1)/2)
	return Vector2i(front.x,front.y-(size.y-1)/2)
## 家门口按互动键直接进屋（2026-11-11 主管定：去掉“家”菜单，信箱、宠物、博物笔记各自在邮筒、宠物窝、屋里书架旁）。
## 家里一张床都没摆时（床收进背包了）先问一句：进屋摆床，还是在门口睡到明早。
func _go_home() -> void:
	if _has_bed():
		_enter_home()
		return
	PopupView.open(self,Loc.t("ui.home.title"),Loc.t("ui.home.no_bed"),"home",_close_modal)
	modal_body.add_child(RepairView.tag(self,UiSkin.tex("ur_act_bed"),"",modal_text.text,false))
	modal_body.add_child(PopupView.button(self,"ur_act_door",Loc.t("ui.home.enter_btn"),_enter_home))
	modal_body.add_child(PopupView.button(self,"ur_act_bed",Loc.t("ui.home.sleep_door_btn"),request_sleep))

## 跟着的宠物就在面前（一格内、面朝它）：按互动键照顾它。
func _facing_pet() -> bool:
	if not is_instance_valid(pet_node) or not pet_node.visible or player==null: return false
	var gap = pet_node.position-player.position
	return gap.length()<=20.0 and (gap.length()<2.0 or gap.normalized().dot(player.facing)>0.3)

## 档案 §17 博物笔记: one specimen of each listed item per chapter, then claim the chapter reward.
func show_naturalist() -> void:
	# 2026-11-13 主管定：博物馆开馆后博物笔记改在馆里佐伯史郎的服务台交、领；家里书架上只能翻看。
	var at_desk = not bool(state.get("museum",{}).get("built",false)) or MuseumView.spot_near(self,area,player.position)=="desk"
	_new_modal(Loc.t("ui.naturalist.title"),Loc.t("ui.naturalist.desc_desk" if at_desk else "ui.naturalist.desc_view"),"naturalist",_close_modal)
	CompanionView.naturalist(self,at_desk)  # 2026-11-16 界面图形化：一章一张卡，标本一格一样

func _donate_specimen(item: String) -> void:
	if _command("naturalist_donate",{"item_id":item}).get("ok",false): tell(Loc.t("ui.naturalist.donated_msg", {"item": _item_name(item)}))
	show_naturalist()

func _claim_naturalist(chapter: String) -> void:
	if _command("naturalist_claim",{"chapter":chapter}).get("ok",false): tell(Loc.t("ui.naturalist.claimed"))
	show_naturalist()

func show_pet() -> void:
	var pet=state.get("livestock",{}).get("pet",{})
	_new_modal(Loc.t("ui.pet.title"),Loc.t("ui.pet.desc"),"pet",_close_modal)
	if pet.is_empty():
		modal_body.add_child(_label(Loc.t("ui.pet.adopt_hint")))
		return
	# 2026-11-16 界面图形化：上面宠物名片（头像、好感条带七个能力刻度），中间今天照料三张卡、训练一排（练过盖章），下面其余按钮
	var drills = pet.get("drills",{})
	if is_instance_valid(modal_text): modal_text.visible = false
	modal_body.add_child(CompanionView.pet_card(self,pet))
	modal_body.add_child(CompanionView.section(self,Loc.wrap("ui.pet.today","今日份照看（每项一天只管做一次）")))
	var care_row = HFlowContainer.new()
	care_row.add_theme_constant_override("h_separation",4)
	care_row.add_theme_constant_override("v_separation",4)
	for row in [["touch",UiSkin.tex("ur_heart_full"),Loc.wrap("ui.pet.touch","摸摸 +15"),true],["food",_item_icon("pet_food"),Loc.wrap("ui.pet.food","喂宠物粮 +20（{n}）",{"n":_quantity("pet_food")}),_quantity("pet_food")>0],["water",_item_icon("watering_can"),Loc.wrap("ui.pet.water","喂水 +10"),_quantity("water")>0 and _quantity("watering_can")>0]]:
		care_row.add_child(CompanionView.care_button(self,"pet_"+str(row[0]),row[1],row[2],_trade.bind("pet_care",{"care":row[0]},show_pet),bool(row[3]),bool(pet.care[row[0]])))
	modal_body.add_child(care_row)
	# 训练（用户 2026-11-02）：五种玩具各练一项，每种每天一次，体力 -5；当天第一次训练好感 +5。
	var drilled = pet.get("drilled",[])
	var train_row = HFlowContainer.new()
	train_row.add_theme_constant_override("h_separation",4)
	train_row.add_theme_constant_override("v_separation",4)
	for toy in [["pet_toy",Loc.t("ui.pet.toy.ball"),int(pet.training)],["pet_whistle",Loc.t("ui.pet.toy.whistle"),int(drills.get("herd",0))],["pet_harness",Loc.t("ui.pet.toy.harness"),int(drills.get("pack",0))],["pet_envelope",Loc.t("ui.pet.toy.envelope"),int(drills.get("errand",0))],["pet_sniff_bag",Loc.t("ui.pet.toy.sniff_bag"),int(drills.get("treasure",0))]]:
		if _quantity(toy[0])<1: continue
		var trained = toy[0] in drilled or (toy[0]=="pet_toy" and bool(pet.care.train) and drilled.is_empty())
		var train = CompanionView.care_button(self,"train_"+str(toy[0]),_item_icon(toy[0]),Loc.wrap("ui.pet.train","用{toy}（{n}）",{"toy":toy[1],"n":toy[2]}),_trade.bind("pet_care",{"care":toy[0]},show_pet),int(state.stamina)>=5,trained)
		train.tooltip_text = Loc.wrap("ui.pet.train_tip","操练涨 10，耗体力 5；括弧里写着如今练出的劲头")
		train_row.add_child(train)
	if train_row.get_child_count()>0:
		modal_body.add_child(CompanionView.section(self,Loc.wrap("ui.pet.training","训练")))
		modal_body.add_child(train_row)
	else:
		train_row.queue_free()
	var love = int(pet.affection)
	var follow = pet.get("follow",false)
	var more = HFlowContainer.new()
	more.add_theme_constant_override("h_separation",4)
	more.add_theme_constant_override("v_separation",4)
	var lead=_button(Loc.t("ui.pet.unfollow_btn" if follow else "ui.pet.follow_btn"),_trade.bind("pet_follow",{"on":not follow},show_pet))
	lead.disabled = love<200 and not follow
	more.add_child(lead)
	if love>=600: more.add_child(_button(Loc.t("ui.pet.open_pack_btn", {"slots": int(state.get("pet_pack",{}).get("slots",0))}),show_pet_pack))
	if love>=800: more.add_child(_button(Loc.t("ui.pet.errand_gift_btn"),show_pet_gift))
	more.add_child(_button(Loc.t("ui.pet.rename_btn"),show_pet_rename))
	var fetched = state.get("pet_fetch",{})
	if not fetched.is_empty(): more.add_child(_button(Loc.t("ui.pet.take_fetched_btn", {"name": str(pet.name), "item": _item_name(str(fetched.item))}),_trade.bind("pet_fetch",{},show_pet)))
	modal_body.add_child(more)

## 宠物小背包（好感 600）：跟着时随时存取，不跟着时在家门口存取。
func show_pet_pack() -> void:
	var pack = state.get("pet_pack",{})
	var at_home = area==World.FARM and Map.near_home(player.position,cleared)
	PopupView.open(self,Loc.t("ui.pet.pack_title"),Loc.t("ui.pet.pack_desc", {"slots": int(pack.get("slots",0))}),"pet_pack",show_pet if at_home else Callable())
	var stacks = pack.get("stacks",[])
	modal_body.add_child(PopupView.progress(self,"icon_bag",stacks.size(),int(pack.get("slots",0)),modal_text.text))
	var stored = PopupView.flow()
	for st in stacks:
		stored.add_child(PopupView.item_button(self,str(st.id),int(st.quality),Loc.t("ui.pet.pack_take_btn", {"item": _item_name(str(st.id)), "n": int(st.quantity)}),_trade.bind("pet_pack_take",{"item_id":str(st.id),"quality":int(st.quality),"quantity":int(st.quantity)},show_pet_pack),true,str(int(st.quantity))))
	modal_body.add_child(stored)
	modal_body.add_child(PopupView.badge(self,"ur_bag_in",Loc.t("ui.chest.bag_label")))
	var carried = PopupView.flow()
	for slot in state.get("inventory",[]):
		if str(slot.id) in ["water"] or GameConfig.survival_items().get(str(slot.id),{}).get("type","goods")!="goods": continue
		carried.add_child(PopupView.item_button(self,str(slot.id),int(slot.quality),Loc.t("ui.pet.pack_put_btn", {"item": _item_name(str(slot.id)), "n": int(slot.quantity)}),_trade.bind("pet_pack_put",{"item_id":str(slot.id),"quality":int(slot.quality),"quantity":int(slot.quantity)},show_pet_pack),true,str(int(slot.quantity))))
	modal_body.add_child(carried)
## 跑腿送礼（好感 800）：选村民和礼物，宠物替你送去。
var pet_gift_npc = "npc.fujino_sohei"
func show_pet_gift() -> void:
	PopupView.open(self,Loc.t("ui.pet.errand_gift_btn"),Loc.t("ui.pet.gift_desc", {"name": str(_character(pet_gift_npc).get("name",pet_gift_npc))}),"pet_gift",show_pet)
	var people = PopupView.flow()
	for c in state.get("characters",[]):
		var pick = PopupView.button(self,portrait(str(c.id)),Loc.t("ui.pet.gift_to_btn", {"name": str(c.name)}),func(): pet_gift_npc=str(c.id); show_pet_gift())
		people.add_child(PopupView.selected(pick,str(c.id)==pet_gift_npc))
	modal_body.add_child(people)
	modal_body.add_child(PopupView.badge(self,"ur_sticker_gift",modal_text.text))
	var items = PopupView.flow()
	for slot in state.get("inventory",[]):
		if GameConfig.survival_items().get(str(slot.id),{}).get("type","goods")!="goods" or str(slot.id)=="water": continue
		items.add_child(PopupView.item_button(self,str(slot.id),int(slot.quality),Loc.t("ui.pet.gift_send_btn", {"item": _item_name(str(slot.id))}),_trade.bind("pet_gift",{"npc_id":pet_gift_npc,"item_id":str(slot.id),"quality":int(slot.quality)},show_pet)))
	modal_body.add_child(items)
func show_pet_rename() -> void:
	var pet=state.get("livestock",{}).get("pet",{})
	if pet.is_empty():return
	PopupView.open(self,Loc.t("ui.pet.rename_title"),Loc.t("ui.pet.rename_desc"),"pet_rename",show_pet)
	var pet_kind = str(pet.get("kind","cat"))
	modal_body.add_child(PopupView.badge(self,CompanionView.pet_face(pet_kind),modal_text.text,"",56.0))
	var input=LineEdit.new()
	input.name = "PetRenameInput"
	input.text=str(pet.name);input.max_length=32
	input.add_theme_font_override("font",font);input.add_theme_font_size_override("font_size",13)
	modal_body.add_child(input)
	var save_name = PopupView.button(self,"ur_stamp_done",Loc.t("ui.pet.rename_save_btn"),func():_trade("pet_rename",{"name":input.text},show_pet))
	save_name.name = "PetRenameSave"
	modal_body.add_child(save_name)
	input.grab_focus()

func show_cooking() -> void:
	var kitchen = state.get("kitchen",{})
	# 灶台要等松原莉央的料理信寄到才能用（2026-11-12 开局与玩法解锁）。
	if not bool(kitchen.get("open",true)):
		tell(Loc.t("ui.cooking.locked_hint"))
		return
	# 2026-11-16 界面图形化：菜谱卡格子＋右边详情便签，见 cooking_view.gd
	CookingView.show_cooking(self)

func request_sleep() -> void:
	_confirm(Loc.t("ui.sleep.title"),Loc.t("ui.sleep.desc"),_sleep.bind(int(state.day)),_close_modal)

func _sleep(day: int) -> void:
	_close_modal()
	# 睡觉过场（2026-11-09）：画面慢慢黑下去再换天，黑幕上写新的一天，再亮起来出结算。自动测试里直接睡。
	if DisplayServer.get_name()=="headless" or canvas==null:
		_command("sleep",{"expected_day":day})
		_stand_up()
		return
	_day_curtain_make(0.0)
	var tween = create_tween()
	tween.tween_property(day_curtain,"modulate:a",1.0,0.7)
	tween.tween_callback(func(): _command("sleep",{"expected_day":day}); _after_sleep_in_bed(); _reveal_day())

## 睡完觉：穿着睡衣躺在自家床上的留在床上，早上能动了再起床（_tick_player_seat）；别处睡的照旧黑幕里站起来。
func _after_sleep_in_bed() -> void:
	if player!=null and player.sleepwear and player.seat_pose!="" and not session.seated_in(area).get("player",{}).is_empty():
		_wake_rise_pending = true
		player.seated_t = 10.0
		# 换天时会话把主角位置挪到了床边起床点，人却还躺着：按座位重摆，不然早上掀被子、坐床沿画在床外面（2026-11-19）
		_apply_seat()
		return
	_stand_up_now()

## 很快黑一下（上床换睡衣、起床换回衣服，同汤屋过更衣室那道门的意思）：0.15 秒变黑，黑透时做 at_dark，0.25 秒亮回。
## 无头测试、减少动态、画面不在跑时直接做。
var _blink_rect: ColorRect = null
const BLINK_DARK := 0.15   ## 变黑
const BLINK_HOLD := 0.08   ## 黑透停一下
const BLINK_LIGHT_FADE := 0.25  ## 亮回
const BLINK_LIGHT := BLINK_HOLD + BLINK_LIGHT_FADE  ## 黑透做事以后还要多久才完全亮回
func _blink_ok() -> bool:
	return DisplayServer.get_name()!="headless" and canvas!=null and is_processing() and not UiMotion.reduced

func _blink(at_dark: Callable) -> void:
	if not _blink_ok():
		at_dark.call()
		return
	if is_instance_valid(_blink_rect): _blink_rect.queue_free()
	var cover = ColorRect.new()
	cover.color = Color(0.02,0.03,0.05,1)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.modulate.a = 0.0
	canvas.add_child(cover)
	_blink_rect = cover
	var tw = create_tween()
	tw.tween_property(cover,"modulate:a",1.0,BLINK_DARK)
	tw.tween_callback(at_dark)
	tw.tween_interval(BLINK_HOLD)
	tw.tween_property(cover,"modulate:a",0.0,BLINK_LIGHT_FADE)
	tw.tween_callback(cover.queue_free)

## 换天的黑幕（睡觉、累倒、昏倒）：写上新的日期，停一下再慢慢亮起来；盖在结算窗口上面，亮完撤掉。黑着的时候时间停住、不接按键。
var day_curtain: ColorRect = null
func _day_curtain_make(alpha: float) -> void:
	if not is_instance_valid(day_curtain):
		day_curtain = ColorRect.new()
		day_curtain.color = Color(0.02,0.03,0.05,1)
		day_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
		day_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var label = _label("",16)
		label.add_theme_color_override("font_color",Color("fff2cc"))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		day_curtain.add_child(label)
		canvas.add_child(day_curtain)
	day_curtain.modulate.a = alpha

func _reveal_day() -> void:
	if DisplayServer.get_name()=="headless" or canvas==null: return
	_day_curtain_make(day_curtain.modulate.a if is_instance_valid(day_curtain) else 1.0)
	canvas.move_child(day_curtain,-1)
	var fest = session.festival_status()
	var weather_name = Loc.t("ui.weather." + str(state.get("weather","sun"))) if WEATHER.has(str(state.get("weather","sun"))) else ""
	day_curtain.get_child(0).text = "%s %s" % [_date_text(int(state.get("day",1)),true),_weekday_text(int(state.get("day",1)))]+(" · %s" % weather_name if weather_name!="" else "")+("
%s" % str(fest.name) if not fest.is_empty() and fest.has("name") else "")
	var curtain = day_curtain
	var tween = create_tween()
	tween.tween_property(curtain,"modulate:a",1.0,0.2)
	tween.tween_interval(0.9)
	tween.tween_property(curtain,"modulate:a",0.0,0.9)
	tween.tween_callback(curtain.queue_free)

## 点果树（2026-11-23 用户照星露谷：“点一下这果树，这果树上面的果子要掉下来”）：结了果、能摘时直接摇——树晃一下，
## 果子从树冠落到树脚（会话记成地上的掉落物，走近吸进背包）；没结果、还在长时照旧开果树窗口看生长和砍树进度。
func tap_orchard(plot: String) -> void:
	var tree = _tree_on(plot)
	if tree.is_empty() or not tree.get("harvestable",false) or int(tree.get("fruit",0))<=0:
		show_orchard(plot)
		return
	var done = _command("tree_harvest",{"tree_id":str(tree.id)})
	var node = orchard_nodes.get(plot)
	if done.get("ok",false) and is_instance_valid(node): ImpactFx.wobble(node,"tree",0.35)

func show_orchard(plot: String) -> void:
	var tree = _tree_on(plot)
	if tree.is_empty():
		# 2026-11-15 照星露谷：果树也能拿着树苗对着农场任何空地种，这里是默认的果树位
		PopupView.open(self,Loc.t("ui.orchard.title"),Loc.t("ui.orchard.desc"),"orchard",_close_modal)
		var listed = 0
		var seedlings = PopupView.flow()
		for item in state.get("inventory",[]):
			if str(item.id).ends_with("_sapling"):
				listed += 1
				var species = str(item.id).trim_suffix("_sapling")
				seedlings.add_child(PopupView.button(self,_item_icon(str(item.id)),Loc.t("ui.orchard.plant_btn", {"name": item.name}),func(): _close_modal(); _command("tree_plant",{"plot_id":plot,"species":species}),true,str(int(item.quantity))))
		modal_body.add_child(seedlings)
		if listed==0: modal_body.add_child(PopupView.badge(self,"ur_ic_sprout",Loc.t("ui.orchard.no_saplings"),"0",44.0))
		return
	PopupView.open(self,str(tree.name),Loc.t("ui.orchard.tree_status", {"growth": mini(int(tree.growth),int(tree.growth_days)), "days": int(tree.growth_days), "fruit": int(tree.fruit)}),"orchard",_close_modal)
	var fruit_icon = _item_icon(str(tree.get("species","")))
	modal_body.add_child(PopupView.progress(self,"ur_ic_sprout",mini(int(tree.growth),int(tree.growth_days)),int(tree.growth_days),modal_text.text))
	var shake = PopupView.button(self,fruit_icon,Loc.t("ui.orchard.harvest_btn"),func(): _close_modal(); _command("tree_harvest",{"tree_id":str(tree.id)}),true,str(int(tree.fruit)))
	shake.disabled = not tree.get("harvestable",false)
	modal_body.add_child(shake)
	var fstrikes = WorldObjects.hit_progress(WorldObjects.fruit_tree().hits,int(WorldObjects.fruit_tree().durability)-int(tree.hp),int(state.get("tool_levels",{}).get("axe",0)))
	modal_body.add_child(PopupView.badge(self,_item_icon("axe"),Loc.t("ui.orchard.chop_hint", {"need": int(fstrikes[1]), "done": int(fstrikes[0])}),"%d/%d" % [int(fstrikes[0]),int(fstrikes[1])]))
	# 2026-11-15 照星露谷：还没长成时周围一圈八格要一直空着，有东西挡着那一夜不长；刚种下的树苗斧头、锄头一下挖起
	if int(tree.growth)<int(tree.growth_days): modal_body.add_child(PopupView.badge(self,"ur_ic_sprout",Loc.t("ui.orchard.growing_hint")))

func show_pen() -> void:
	if state.get("barn_old",false): _guide_mark("todo","barn")
	var livestock = state.get("livestock",{})
	_new_modal(Loc.t("ui.pen.title"),Loc.t("ui.pen.desc"),"pen",_close_modal)  # 2026-11-16 几只、草槽、放牧改成图标
	ChoresView.pen(self)  # 2026-11-16 界面图形化：上面动作卡和容量，下面一只动物一张卡

func show_day_report() -> void:
	# 睡前结算（用户 2026-11-02 取消绘日记，参考星露谷）：出货按类别分组列出，再算当天其他收入、花费和合计。
	var report = state.get("last_day_end",{})
	if report.is_empty(): return
	_new_modal(Loc.t("ui.report.modal_title", {"date": _date_text(int(report.get("day",0)))}),Loc.t("ui.report.new_day_weather", {"weather": Loc.t("ui.weather." + str(state.get("weather","sun"))) if WEATHER.has(str(state.get("weather","sun"))) else ""}),"day_report",_close_modal)
	# 今天过节就提一句（2026-11-09）：几点到几点、在哪张图。
	var fest = session.festival_status()
	if not fest.is_empty() and fest.has("name"):
		modal_body.add_child(_label(Loc.t("ui.report.festival_today", {"name": str(fest.name), "from": "%d:%02d" % [int(fest.get("from",0))/60,int(fest.get("from",0))%60], "to": "%d:%02d" % [int(fest.get("to",0))/60,int(fest.get("to",0))%60], "area": World.area_name(str(fest.get("area","")))}),12))
	var unread_mail = session.unread_letters()
	if unread_mail>0: modal_body.add_child(_label(Loc.t("ui.report.unread_mail", {"n": unread_mail})))
	if report.get("reason","")=="timeout": modal_body.add_child(_label(Loc.t("ui.report.timeout")))
	elif report.get("reason","")=="faint": modal_body.add_child(_label(Loc.t("ui.report.faint")))
	# 2026-11-15 照星露谷：还没长成的果树周围一圈有东西挡着，昨晚没长
	var stuck: Array = report.get("orchard_blocked_names",[])
	if not stuck.is_empty(): modal_body.add_child(_label(Loc.t("ui.report.orchard_stuck", {"trees": "、".join(stuck)})))
	var shipped = int(report.get("shipping_income",0))
	var earned = int(report.get("earned",0))
	var spent = int(report.get("spent",0))
	var fee = int(report.get("medical_fee",0))
	var net = shipped+earned-spent-fee
	# 2026-11-12 界面重设计：结算是一张收据。最上面合计（数字滚到位、盖“已结算”章），下面一行行进场：各项收支、出货明细（带物品图标）。
	var receipt = PanelContainer.new()
	receipt.name = "receipt"
	var paper = UiSkin.hi("ur_receipt")
	if paper!=null: receipt.add_theme_stylebox_override("panel",paper)
	var lines = VBoxContainer.new()
	lines.name = "receipt_lines"
	lines.add_theme_constant_override("separation",2)
	receipt.add_child(lines)
	modal_body.add_child(receipt)
	var total_row = _receipt_row(Loc.t("ui.report.total"),"",14)
	var total = _label("",14)
	total.name = "receipt_total"
	total.autowrap_mode = TextServer.AUTOWRAP_OFF
	total.add_theme_color_override("font_color",HUD_INK if net>=0 else Color("a0442c"))
	total_row.add_child(total)
	var seal = UiSkin.tex("ur_stamp_paid")
	if seal!=null:
		var mark = Notebook._pic(seal,Vector2(33,22))
		mark.name = "receipt_stamp"
		mark.modulate.a = 0.0
		total_row.add_child(mark)
		# 数字滚完再盖章；补间挂在章自己身上，收据提前关掉时跟着一起没了（不用计时器加闭包：章先被释放会报错）
		var later = mark.create_tween()
		later.tween_interval(0.55)
		later.tween_property(mark,"modulate:a",1.0,0.0)
		later.tween_callback(UiMotion.stamp.bind(mark))
	lines.add_child(total_row)
	lines.add_child(_receipt_row(Loc.t("ui.report.shipping"),"+%d G" % shipped) if shipped>0 else _receipt_row(Loc.t("ui.report.none_shipped"),""))
	if earned>0: lines.add_child(_receipt_row(Loc.t("ui.report.other_income"),"+%d G" % earned))
	if spent>0: lines.add_child(_receipt_row(Loc.t("ui.report.spent"),"-%d G" % spent))
	if fee>0: lines.add_child(_receipt_row(Loc.t("ui.report.medical"),"-%d G" % fee))
	for loss in report.get("losses",[]): lines.add_child(_receipt_row(Loc.t("ui.report.lost",{"name":str(loss.name),"count":int(loss.quantity)}),"",11,Notebook.item_icon(self,str(loss.get("item_id",loss.get("id",loss.get("item","")))))))
	var groups = {}
	for line in report.get("shipped",[]):
		var grp := str(line.get("group", "其他"))
		if not groups.has(grp): groups[grp] = []
		groups[grp].append(line)
	const SHIP_REPORT_GROUPS = {"种田":"farming","采集":"foraging","钓鱼":"fishing","矿物":"mining","畜牧":"livestock","其他":"other"}
	for group in ["种田","采集","钓鱼","矿物","畜牧","其他"]:
		if not groups.has(group): continue
		var sum = 0
		for line in groups[group]: sum += int(line.value)
		lines.add_child(HSeparator.new())
		lines.add_child(_receipt_row(Loc.t("ui.report.group." + SHIP_REPORT_GROUPS.get(group, "other")),"%d G" % sum,12))
		for line in groups[group]:
			var star = "" if int(line.quality)==0 else "（%s）" % Loc.t("ui.quality." + str(clampi(int(line.quality),0,3)))
			lines.add_child(_receipt_row("%s%s ×%d" % [str(line.name),star,int(line.quantity)],"%d G" % int(line.value),10,Notebook.item_icon(self,str(line.get("item_id",line.get("id",line.get("item","")))))))
	UiMotion.stagger(lines)
	UiMotion.roll(total,0,net,"%+d G")

## 收据上的一行：左边字（前面可带物品图标），右边金额靠右。
func _receipt_row(text: String, amount: String, size: int = 11, icon: Texture2D = null) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	if icon!=null: row.add_child(Notebook._pic(icon,Vector2(14,14)))
	var left = _label(text,size)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_color_override("font_color",HUD_INK)
	row.add_child(left)
	if amount!="":
		var right = _label(amount,size)
		right.autowrap_mode = TextServer.AUTOWRAP_OFF
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_theme_color_override("font_color",HUD_INK)
		row.add_child(right)
	return row

## 家里电视的天气预报（档案 §1“电视预报明天天气和影响”，用户 2026-11-08 从按 T 改成看电视）：今天和明天的天气，各自有什么影响。
var WEATHER_NOTES: Dictionary:
	get:
		return {
			"sun": Loc.t("ui.weather.note.sun"),
			"rain": Loc.t("ui.weather.note.rain"),
			"storm": Loc.t("ui.weather.note.storm"),
			"snow": Loc.t("ui.weather.note.snow"),
			"hail": Loc.t("ui.weather.note.hail"),
			"wind": Loc.t("ui.weather.note.wind"),
			"fog": Loc.t("ui.weather.note.fog"),
		}
func show_weather() -> void:
	if not started: return
	var today = str(state.get("weather","sun"))
	var tomorrow = str(state.get("forecast","sun"))
	PopupView.open(self,Loc.t("ui.weather.tv_title" if area in ["home",HOME_UPSTAIRS] else "ui.weather.title"),Loc.t("ui.weather.today_tomorrow", {"today": Loc.t("ui.weather." + today) if WEATHER.has(today) else today, "tomorrow": Loc.t("ui.weather." + tomorrow) if WEATHER.has(tomorrow) else tomorrow}),"weather",_close_modal)
	ChoresView.weather(self)  # 2026-11-16 界面图形化：今天、明天两张天气卡

## 家里的电视（用户 2026-11-13 定，runtime/tv_programs.gd）：当天第一次看是天气预报（今天、明天，口吻轻松），
## 同一天再看播当天那档节目（周一料理、周二虫、周三鱼、周四农事、周五山野与矿洞、周六村里一周、周日斗虫），每周换内容。
## 画面上放节目说到的那样东西的小图标，不写字；文字在文本表 tv.json。声音：开关机、天气垫乐、各档片头由声音会话做（Audio.tv_*）。
var tv_weather_day := 0
func show_tv(quiet: bool = false) -> void:
	if not started: return
	var day = int(state.get("day",1))
	var a = _audio()
	if not quiet and a != null and a.has_method("tv_on"): a.tv_on()
	var shown: Dictionary
	var kind := "tv_show"
	if tv_weather_day!=day:
		tv_weather_day = day
		kind = "tv_weather"
		shown = TVPrograms.forecast(str(state.get("weather","sun")),str(state.get("forecast","sun")))
		if a != null and a.has_method("tv_weather"): a.tv_weather()
	else:
		shown = TVPrograms.program(day,session.tv_context() if session != null and session.has_method("tv_context") else {})  # 修好后山小祠后周二隔周讲超自然虫传说
		if a != null and a.has_method("tv_show"): a.tv_show(str(shown.show))
	PopupView.open(self,str(shown.title),"",kind,_close_tv)
	ChoresView.tv(self,shown,kind)  # 2026-11-16 界面图形化：屏幕里放天气卡或节目图标，播报像字幕

func _close_tv() -> void:
	_close_modal()  # 看完电视照旧开着（2026-11-16，用户：电视能开能关），再按互动键选关

## ---- 家具开关（2026-11-16，用户：灯要可开关、火把能点亮能熄灭、电视能打开能关闭；交互照星露谷）----
## 规则表 config/furniture_interact.json（runtime/furniture_switch.gd）。存档的（灯、火、被炉、留声机、风扇、帘子）走会话 furniture_toggle；
## 电视、收音机开着没有只在界面里（tv_power、radio_key），出门、睡觉自动关。
var tv_power := {}
var radio_key := ""

func _switch_item(key: String) -> String:
	if key.begins_with("m:"): return str(_machine_at(key.substr(2)).get("device",""))
	var at = key.get_slice(":",0)
	var home: Dictionary = state.get("decor",{}).get(at,{})
	return GameConfig.decor_item(str(home[key.get_slice(":",1)])) if home.has(key.get_slice(":",1)) else ""

func _switch_states() -> Dictionary:
	var out: Dictionary = state.get("furniture_on",{}).duplicate()
	for k in tv_power: out[k] = true
	if radio_key!="": out[radio_key] = true
	return out

func _push_switches() -> void:
	var states = _switch_states()
	for home_id in ["home",HOME_UPSTAIRS]:
		if area_roots.has(home_id) and area_roots[home_id].has_method("set_switches"): area_roots[home_id].set_switches(states)
	_sync_machines()
	_farm_glows_dirty = true
	_switch_loops()

## 提示用的词：开灯／关灯、点火／熄火……（文字在文本表 ui.furn.*）
func _switch_word(key: String, item: String) -> String:
	var kind = FurnitureSwitch.kind(item)
	var on = bool(_switch_states().get(key,false)) if kind in ["tv","radio"] else FurnitureSwitch.is_on(state.get("furniture_on",{}),key,item)
	match kind:
		"tv": return Loc.t("ui.furn.tv_watch") if on else Loc.t("ui.furn.tv_on")
		"phonograph": return Loc.t("ui.furn.phono")
		"clock": return Loc.t("ui.furn.clock")
	return Loc.t("ui.furn.%s_%s" % [kind,"off" if on else "on"])

static func _clock_text(minute: int) -> String:
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minute / 60 % 24, minute % 60]

func _switch_use(key: String) -> void:
	var item = _switch_item(key)
	match FurnitureSwitch.kind(item):
		"": return
		"tv": _tv_use(key)
		"radio": _radio_use(key)
		"phonograph": _phono_menu(key)
		"clock":
			var minute := int(state.get("minute",0))
			tell(Loc.t("ui.furn.clock_time", {"time": _clock_text(minute)}))
		_:
			var r = _command("furniture_toggle",{"key":key})
			if not r.get("ok",false): return
			var rule = FurnitureSwitch.rule(item)
			var a = _audio()
			if a != null: a.sfx(str(rule.get("sfx_on" if bool(r.get("result",{}).get("on",false)) else "sfx_off","switch_on")))
			_push_switches()

## 电视：关着按互动键开机直接看（第一次天气、再看节目）；开着按互动键问“再看一会儿／关电视”。
func _tv_use(key: String) -> void:
	if not tv_power.has(key):
		tv_power[key] = true
		_push_switches()
		show_tv()
		return
	PopupView.open(self,Loc.t("ui.furn.tv_title"),"","tv_menu",_close_modal)
	var tv_art = _item_icon(_switch_item(key))
	modal_body.add_child(PopupView.badge(self,tv_art if tv_art!=null else UiSkin.tex("ur_act_tv"),Loc.t("ui.furn.tv_title"),"",58.0))
	modal_body.add_child(PopupView.button(self,"ur_tv_on",Loc.t("ui.furn.tv_again"),_tv_again))
	modal_body.add_child(PopupView.button(self,"ur_tv_off",Loc.t("ui.furn.tv_off"),_tv_off.bind(key)))

func _tv_again() -> void:
	_close_modal()
	show_tv(true)

func _tv_off(key: String) -> void:
	_close_modal()
	tv_power.erase(key)
	var a = _audio()
	if a != null and a.has_method("tv_off"): a.tv_off()
	_push_switches()

## 收音机：开着屋里放收音机里的曲子（表 radio_tracks 按日子、钟点轮一首），关了回到屋里原来的音乐。
func _radio_use(key: String) -> void:
	var a = _audio()
	var tracks: Array = FurnitureSwitch.radio_tracks()
	var was = radio_key
	_radio_stop()
	if was==key:
		if a != null: a.sfx("switch_off")
	else:
		radio_key = key
		if a != null:
			a.sfx("radio_on")
			if not tracks.is_empty() and a.has_method("push_music"):
				_radio_track = str(tracks[(int(state.get("day",1))+int(state.get("minute",0))/60) % tracks.size()])
				a.push_music(_radio_track)
	_push_switches()

var _radio_track := ""
func _radio_stop() -> void:
	if radio_key=="": return
	radio_key = ""
	var a = _audio()
	if a != null and _radio_track!="" and a.has_method("pop_music"): a.pop_music(_radio_track)
	_radio_track = ""

## 留声机：挑一张唱片放（存档记着，下次进屋接着放），“停”就关掉。曲目表 phonograph_tracks（暂定）。
func _phono_menu(key: String) -> void:
	PopupView.open(self,Loc.t("ui.furn.phono_title"),Loc.t("ui.furn.phono_hint"),"phonograph",_close_modal)
	var now = str(state.get("furniture_on",{}).get(key,""))
	modal_body.add_child(PopupView.badge(self,_item_icon("furn_04_5"),modal_text.text,"",58.0))
	var tracks = FurnitureSwitch.phonograph_tracks()
	var choices = PopupView.flow()
	for i in tracks.size():
		var track = str(tracks[i])
		var play = PopupView.button(self,"ur_ic_record",Loc.t("ui.furn.track."+track),_phono_play.bind(key,track),true,str(i+1))
		choices.add_child(PopupView.selected(play,track==now))
	modal_body.add_child(choices)
	if now!="": modal_body.add_child(PopupView.button(self,"ur_ic_pause",Loc.t("ui.furn.phono_stop"),_phono_play.bind(key,"")))

func _phono_play(key: String, track: String) -> void:
	_close_modal()
	if not _command("furniture_toggle",{"key":key,"value":track}).get("ok",false): return
	var a = _audio()
	if a != null: a.sfx("needle_drop" if track!="" else "switch_off")
	_push_switches()

## 屋里在放什么、火和风扇的声音（2026-11-16）：留声机放着就换成那首；火点着、风扇开着加环境声（叠在屋里原来的环境声上）。
## 离开家里时都停，电视、收音机也关。
var _switch_music := ""
var _switch_amb := []
var _switch_day := -1
func _switch_loops() -> void:
	var a = _audio()
	var at_home = area=="home" or area==HOME_UPSTAIRS
	if int(state.get("day",1))!=_switch_day:
		_switch_day = int(state.get("day",1))
		tv_power.clear()
		_radio_stop()
	if not at_home:
		if not tv_power.is_empty(): tv_power.clear()
		_radio_stop()
	var want_music := ""
	var amb := []
	if at_home:
		var states: Dictionary = state.get("furniture_on",{})
		var home: Dictionary = state.get("decor",{}).get(area,{})
		for key in home:
			var item = GameConfig.decor_item(str(home[key]))
			var skey = area+":"+str(key)
			if FurnitureSwitch.kind(item)=="phonograph" and str(states.get(skey,""))!="": want_music = str(states[skey])
			var loop = str(FurnitureSwitch.rule(item).get("loop",""))
			if loop!="" and FurnitureSwitch.is_on(states,skey,item) and not loop in amb: amb.append(loop)
	if a == null: return
	if want_music!=_switch_music and radio_key=="":
		if _switch_music!="" and a.has_method("pop_music"): a.pop_music(_switch_music)
		_switch_music = want_music
		if want_music!="" and a.has_method("push_music"): a.push_music(want_music)
	if amb!=_switch_amb and a.has_method("push_ambient"):
		if not _switch_amb.is_empty(): a.pop_ambient()
		_switch_amb = amb
		if not amb.is_empty():
			var base: Array = a.ambient_stack.back() if not a.ambient_stack.is_empty() else a.world_ambient
			a.push_ambient(base+amb)

## 技能和天赋在手账的技能页（2026-11-08）。
func show_records() -> void: show_menu("skills")

func _choose_talent(skill: String, tier: String, choice: String) -> void:
	if _command("choose_talent",{"skill":skill,"tier":tier,"choice":choice}).get("ok",false): tell(Loc.t("ui.skill.talent_chosen", {"talent": Config.TALENT_NAMES[choice][0]}))
	show_menu("skills")

## 委托页（2026-11-16 界面图形化：和告示板同一套便签，见 board_view.gd）。
func show_journal() -> void:
	if not started: return
	BoardView.show_board_journal(self)

## 虫子详情面板（2026-11-12，给虫子会话的箱子内部场景调）：点箱子里的一只虫时打开；关掉后 call_deferred 调 on_close(changed)。
func show_insect_detail(insect_id: String, on_close: Callable = Callable()) -> void:
	InsectDetail.open(self,insect_id,on_close)

func _insect_name(id: String) -> String:
	var bug = _name_entry(id) # 还在捕虫笼里的也认（融合、孵出、赢来的新虫先进笼子，提示里要叫得出虫种名）
	return _bug_shown(bug) if not bug.is_empty() else Loc.t("ui.insect.generic")

## 取名、提示里找这只虫：虫箱里的，或者还在捕虫笼里的。
func _name_entry(uid: String) -> Dictionary:
	var bug = _insect_entry(uid)
	if not bug.is_empty(): return bug
	for row in state.get("insect_storage",[]):
		if str(row.get("id",""))==uid: return row
	return {}

## 一只虫显示的名字（2026-11-16 能取名字）：取了名字用名字，没取用虫种名。
func _bug_shown(bug: Dictionary) -> String:
	return InsectNames.shown(str(bug.get("nickname","")),Loc.insect(str(bug.get("name",""))))

## 列表里的写法：取了名字的后面带上虫种名。
func _bug_title(bug: Dictionary) -> String:
	var nick = str(bug.get("nickname",""))
	var species := Loc.insect(str(bug.get("name","")))
	return Loc.t("insect.named", {"nick":nick,"species":species}) if nick!="" else species

## 给虫取名字（用户 2026-11-16）。入口在虫子详情里名字旁边的笔（随时能改、能清空）；
## 第一次从捕虫笼放进虫箱、融合出新虫时顺带问一次（ask_insect_names），能直接跳过，捉虫当场不问。
## 一次来好几只不连着弹：合成一张列表，每只一行（小图、虫种名和等级、输入框），都能留空。
## 窗口用普通弹窗加输入框：键盘直接打字、回车确认（列表里回车是跳到下一行，最后一行才是确认）；
## 手柄焦点在输入框上按确认出屏幕键盘（和宠物改名一样）。
var name_back := {} ## 从虫子详情里点的改名：弹窗一开详情面板会跟着关，这里记下是哪只、关掉时回调谁，改完再把详情打开
var name_then: Callable = Callable()
func insect_names_pending(ids: Array) -> Array:
	return ids.map(func(uid): return str(uid)).filter(func(uid): return not _name_entry(uid).is_empty() and not _name_entry(uid).get("name_asked",false))

## hints：{虫编号: [能点一下沿用的名字]}，融合出来的新虫带上原来两只取过的名字。
func ask_insect_names(ids: Array, then: Callable = Callable(), hints: Dictionary = {}) -> void:
	var asked = insect_names_pending(ids)
	if asked.is_empty():
		if then.is_valid(): then.call()
		return
	name_then = then
	var many = asked.size()>1
	_box_aside_for_modal()
	PopupView.open(self,Loc.t("ui.insect_name.ask_title_many" if many else "ui.insect_name.ask_title"),Loc.t("ui.insect_name.ask_text_many" if many else "ui.insect_name.ask_text",{"n":asked.size()}),"insect_rename",_skip_insect_names.bind(asked))
	modal_scroll.follow_focus = true # 行多了往下走时跟着滚
	modal_scroll.custom_minimum_size.y = 136 # 让出一行给底下的“好了”
	var inputs: Array = []
	for k in asked.size():
		var uid = str(asked[k])
		var bug = _name_entry(uid) # 融合出来的新虫先进捕虫笼，当场也问（这时还知道原来两只叫什么）
		var row = HBoxContainer.new()
		row.name = "insect_name_row_%d" % k
		row.add_theme_constant_override("separation",6)
		var pic = TextureRect.new()
		pic.texture = Notebook.species_icon(self,"insect",str(bug.get("species","")),str(bug.name),"icon")
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(22,22)
		row.add_child(pic)
		var kind = _popup_heading(Loc.insect(str(bug.name)),11)
		kind.tooltip_text = Loc.t("ui.insect_name.row",{"species":Loc.insect(str(bug.name)),"level":int(bug.get("level",1))})
		kind.mouse_filter = Control.MOUSE_FILTER_PASS
		kind.autowrap_mode = TextServer.AUTOWRAP_OFF
		kind.clip_text = true
		kind.custom_minimum_size.x = 118
		row.add_child(kind)
		var input = _name_input(bug)
		input.name = "insect_name_input_%d" % k
		input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(input)
		inputs.append(input)
		var nth = 0
		for old in hints.get(uid,[]):
			if str(old)=="": continue
			var reuse = _button(str(old),func():
				input.text = str(old)
				input.grab_focus()
				input.caret_column = input.text.length())
			reuse.tooltip_text = Loc.t("ui.insect_name.reuse",{"name":str(old)})
			reuse.icon = PopupView.art("ur_ic_back")
			reuse.add_theme_constant_override("icon_max_width",16)
			reuse.name = "insect_name_reuse_%d_%d" % [k,nth]
			nth += 1
			row.add_child(reuse)
		modal_body.add_child(row)
	for k in inputs.size():
		inputs[k].text_submitted.connect(func(_typed: String):
			if k+1<inputs.size(): inputs[k+1].grab_focus()
			else: _save_insect_names(asked,inputs))
	# “好了”放在滚动区下面（行再多也不用滚到底找）；最底下原来的“取消”就是先不取。
	var column = modal_scroll.get_parent()
	var none: Button = column.get_child(column.get_child_count()-1)
	none.name = "insect_name_none"
	none.text = Loc.t("ui.insect_name.skip_all" if many else "ui.insect_name.skip",{"n":asked.size()})+"  ·  "+binds.key_only("menu")
	PopupView.icon_button(none,"ur_ic_back")
	var save = PopupView.button(self,"ur_stamp_done",Loc.t("ui.insect_name.save_many" if many else "ui.insect_name.save"),func(): _save_insect_names(asked,inputs))
	save.name = "insect_name_save"
	column.add_child(save)
	column.move_child(save,none.get_index())
	inputs[0].grab_focus()

func _save_insect_names(ids: Array, inputs: Array) -> void:
	var names = {}
	for k in ids.size(): names[str(ids[k])] = str(inputs[k].text)
	var done = _command("insect_name_many",{"names":names})
	if not done.get("ok",false): return
	var given: Array = done.get("result",{}).get("insect_names",{}).values().filter(func(n): return str(n)!="")
	if given.size()==1: tell(Loc.t("ui.insect_name.named",{"name":str(given[0])}),false)
	elif given.size()>1: tell(Loc.t("ui.insect_name.named_many",{"n":given.size()}))
	_end_insect_names()

## 都先不取：照样记一笔“问过了”，以后不再问。
func _skip_insect_names(ids: Array) -> void:
	var names = {}
	for uid in ids: names[str(uid)] = ""
	_command("insect_name_many",{"names":names})
	_end_insect_names()

func _end_insect_names() -> void:
	var then = name_then
	name_then = Callable()
	if modal_kind=="insect_rename": _close_modal()
	if then.is_valid(): then.call()

## 取名窗口在箱子下面那一层：箱子先让开，窗口关掉它自己回来。
func _box_aside_for_modal() -> void:
	if is_instance_valid(insect_box_view) and insect_box_view.visible:
		insect_box_view._hidden_for_modal = true
		insect_box_view.visible = false

## 取名的输入框：照手账的样子（浅纸底、一道下划线，聚焦时下划线变橙加粗），空着时底纹是虫种名，边打边截到合规。
func _name_input(bug: Dictionary) -> LineEdit:
	var input = LineEdit.new()
	input.text = str(bug.get("nickname",""))
	input.placeholder_text = Loc.insect(str(bug.get("name","")))
	input.add_theme_font_override("font",font)
	input.add_theme_font_size_override("font_size",13)
	for tint in ["font_color","caret_color"]: input.add_theme_color_override(tint,Color("3c2a1c"))
	input.add_theme_color_override("font_placeholder_color",Color(0.54,0.48,0.36,0.55))
	for key in ["normal","focus"]:
		var line = StyleBoxFlat.new()
		line.bg_color = Color(1,1,1,0.4)
		line.border_color = Color("d08a2e") if key=="focus" else Color(0.54,0.48,0.36,0.7)
		line.border_width_bottom = 2 if key=="focus" else 1
		line.content_margin_left = 5; line.content_margin_right = 5; line.content_margin_top = 3; line.content_margin_bottom = 3
		input.add_theme_stylebox_override(key,line)
	input.text_changed.connect(func(typed: String):
		var cut = InsectNames.clipped(typed)
		if cut!=typed:
			input.text = cut
			input.caret_column = cut.length())
	return input

## 虫箱里改名（详情里的笔、老虫箱窗口的“改名字”）：随时能改，点“不要名字”或清空就恢复显示虫种名。
func show_insect_rename(uid: String) -> void:
	var bug = _insect_entry(uid)
	if bug.is_empty(): return
	if is_instance_valid(insect_detail): name_back = {"id":str(insect_detail.get_meta("insect_id")),"on_close":insect_detail.get_meta("on_close")}
	elif modal_kind=="insects": name_back = {"list":true} # 老虫箱窗口里点的改名：改完回到这个窗口
	_box_aside_for_modal()
	PopupView.open(self,Loc.t("ui.insect_name.title"),Loc.t("ui.insect_name.text",{"species":Loc.insect(str(bug.name)),"level":int(bug.get("level",1))}),"insect_rename",_close_insect_rename)
	var input = _name_input(bug)
	input.name = "insect_name_input"
	input.text_submitted.connect(func(typed: String): _save_insect_name(uid,typed))
	modal_body.add_child(input)
	modal_body.add_child(PopupView.badge(self,PopupView.insect_by_id(self,uid),modal_text.text+"\n"+Loc.t("ui.insect_name.rule"),str(int(bug.get("level",1))),44.0))
	var save = PopupView.button(self,"ur_stamp_done",Loc.t("ui.insect_name.save"),func(): _save_insect_name(uid,input.text))
	save.name = "insect_name_save"
	modal_body.add_child(save)
	var none = PopupView.button(self,"ur_ic_trash",Loc.t("ui.insect_name.clear"),_save_insect_name.bind(uid,""))
	none.name = "insect_name_none"
	modal_body.add_child(none)
	input.grab_focus()
	input.select_all() # 改名时原来的名字整个选中：直接打字就是换掉，按方向键再改个别字

func _save_insect_name(uid: String, typed: String) -> void:
	var done = _command("insect_name",{"insect_id":uid,"name":typed})
	if not done.get("ok",false): return
	var given = str(done.get("result",{}).get("insect_name",{}).get("name",""))
	if given!="": tell(Loc.t("ui.insect_name.named",{"name":given}),false)
	_close_insect_rename()

func _close_insect_rename() -> void:
	_close_modal()
	if name_back.is_empty(): return
	var back = name_back
	name_back = {}
	if back.get("list",false):
		show_insects()
		return
	InsectDetail.open(self,str(back.id),back.on_close)
	if is_instance_valid(insect_detail): insect_detail.set_meta("changed",true) # 关详情时让虫箱场景知道有改动

func show_insects() -> void:
	if not started: return
	var bugs = state.get("insects",[])
	PopupView.open(self,Loc.t("ui.insects.title"),Loc.t("ui.insects.desc"),"insects",_close_modal)
	var foods = state.get("insect_foods",[])
	if not state.get("amber_pieces",[]).is_empty(): modal_body.add_child(_button(Loc.t("ui.insects.amber_btn", {"n": state.amber_pieces.size()}),show_amber))
	# 斗虫虫包（用户 2026-11-01）：只有虫包里的虫能去挑战；虫包在斗虫用品店买更大的。
	var insect_bag: Dictionary = state.get("insect_bag",{})
	if not insect_bag.is_empty():
		modal_body.add_child(PopupView.progress(self,"ur_pouch_m",insect_bag.get("ids",[]).size(),int(insect_bag.get("slots",0)),Loc.t("ui.insects.bag_status", {"used": insect_bag.get("ids",[]).size(), "cap": int(insect_bag.get("slots",0))})))
	# 虫箱仓库（2026-11-11 主管定）：虫箱有上限，多的新虫自动进仓库；仓库里的虫不参与每天的计算，在这里和虫箱互换。
	var box_info: Dictionary = state.get("insect_box",{})
	var stored_bugs: Array = state.get("insect_storage",[])
	if not box_info.is_empty():
		modal_body.add_child(PopupView.progress(self,PopupView.CageArt,int(box_info.get("count",0)),int(box_info.get("capacity",0)),Loc.t("ui.insects.box_status", {"count": int(box_info.get("count",0)), "cap": int(box_info.get("capacity",0)), "stored": int(box_info.get("stored",0))})))
	var first_bug = true
	for bug in bugs:
		# 每只虫之间隔一条线，名字那一行在最上面（2026-11-11 虫子检查：原来喂养、被动、打法三行排在名字上面，看着像上一只虫的）。
		if not first_bug: modal_body.add_child(HSeparator.new())
		first_bug = false
		var values = bug.get("stats",{})
		var numbers = " ".join([["血量","hp"],["攻击","atk"],["防御","def"],["耐久","sta"],["速度","spd"],["敏捷","agi"]].map(func(pair): return "%s%d" % [Loc.t("ui.insects.stat_short." + pair[1]),int(values.get(pair[0],0))]))
		# 体型和标记（2026-11-11，共用组件 insect_badges.gd，和斗虫名牌同一套）：体型写在等级后面；传说、远古、融合、异色、蛊王、精养用印章，
		# 不再写“✦异色”“【蛊王】”“（融合）”这些字。「名门」只是血统名号、没有印章，照旧写字。
		var tags: Array = _insect_tags(bug)
		# 有印章的标记（蛊王、精养、名门）不再写字；按标记编号排除，名字和会话生成 mark_names 用同一张 INSECT_MARKS。
		var stamped: Array = bug.get("marks",[]).filter(func(m): return InsectBadges.BADGES.has(str(m))).map(func(m): return str(GameConfig.INSECT_MARKS.get(m,[m])[0]))
		if "pedigree" in tags: stamped.append("名门")  # 名门 2026-11-12 起也是印章（斗虫会话补）
		var plain_marks: Array = bug.get("mark_names",[]).filter(func(m): return not stamped.has(str(m)))
		var size_text = InsectBadges.size_name(GameConfig.insect_size(str(bug.name)))
		var summary = Loc.t("ui.insects.bug_line", {"title": _bug_title(bug), "marks": "".join(plain_marks.map(func(m): return "【%s】" % m)), "level": int(bug.level), "size": Loc.t("ui.insects.size_part", {"size": size_text}) if size_text!="" else "", "length": Loc.t("ui.insects.length_part", {"len": "%.1f" % (int(bug.length) / 10.0)}) if bug.has("length") else "", "gen": Loc.t("ui.insects.gen_part", {"gen": int(bug.generation)}) if bug.has("generation") else "", "aff": int(bug.affection), "fed": Loc.t("ui.insects.fed_today") if bug.fed_today else "", "stats": numbers, "skills": _insect_skill_text(bug)})
		var bug_line = _popup_heading(_bug_title(bug),12)
		bug_line.tooltip_text = summary
		bug_line.mouse_filter = Control.MOUSE_FILTER_PASS
		var bug_art = _art_id_by_name(str(bug.name),"insect")
		var pose = _art_visual(bug_art,{"usage":"raise","action":"eat" if bug.fed_today else "idle"})
		var bug_row = HBoxContainer.new()
		bug_row.name = "BugRow_"+str(bug.id).substr(4,8)
		if not pose.is_empty():
			var bug_icon = _art_visual(bug_art,{"usage":"icon"})
			if not bug_icon.is_empty():
				var icon_rect = _icon_rect(bug_icon)
				if bug.get("shiny",false): icon_rect.material = ActivityCanvas.shiny_material(_shiny_turn(str(bug.name)))
				bug_row.add_child(icon_rect)
			# A fused insect's looks come from two species; until part art exists both icons stand side by side.
			if bug.has("parts"):
				var other = _art_visual(_art_id_by_name(str(session.InsectLife.metadata(str(bug.parts[1])).get("name","")),"insect"),{"usage":"icon"})
				if not other.is_empty(): bug_row.add_child(_icon_rect(other))
			bug_row.add_child(_icon_rect(pose))
		bug_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bug_row.add_child(bug_line)
		if not tags.is_empty():
			var stamps = InsectBadges.chips(tags,font,settings.ui_size(16))
			stamps.name = "Badges"
			stamps.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			bug_row.add_child(stamps)
		modal_body.add_child(bug_row)
		PopupView.insect_stats(self,bug,summary)
		# 喂养进度（用户 2026-11-01）：一生 30 次，每项最多 NOURISH_CAP 点（主管 2026-11-10 改为 7 点）。
		var fed: Dictionary = bug.get("nourish",{})
		var cap = int(session.InsectLife.Insects.NOURISH_CAP)
		var fed_text = "、".join(GameConfig.FEED_ATTRS.filter(func(a): return int(fed.get(a,0))>0).map(func(a): return "%s %d/%d%s" % [a,mini(cap,int(fed.get(a,0))),cap,Loc.t("ui.insects.feed_full") if int(fed.get(a,0))>=cap else ""]))
		modal_body.add_child(PopupView.badge(self,"ur_act_cook",Loc.t("ui.insects.feed_line", {"feeds": int(bug.get("feeds",0)), "detail": ("（"+fed_text+"）") if fed_text!="" else ""}),str(int(bug.get("feeds",0)))))
		# 被动和打法（用户 2026-11-09 改定）：被动照习性，打法靠锻炼。
		if str(bug.get("passive_name",""))!="": modal_body.add_child(PopupView.badge(self,"icon_skills",Loc.t("ui.insects.passive_line", {"name": Loc.habit(str(bug.passive_name)), "text": BattleText.habit_text(bug)}),""))
		# 专属特性（2026-11-12 主管定；按虫种，融合虫按主体，和斗虫里一样）：名字和说明读文本表。
		var trait_id := str(session.InsectLife.own_kit(str(bug.get("species",""))).get("trait","")) if session != null else ""
		if trait_id != "":
			var trait_line = PopupView.badge(self,PopupView.DuelArt,Loc.t("ui.insects.trait_line", {"name": Loc.t("battle.trait." + trait_id + ".name"), "text": Loc.t("battle.trait." + trait_id + ".text")}),"")
			trait_line.name = "Trait_"+str(bug.id).substr(4,8)
			modal_body.add_child(trait_line)
		var trained: Dictionary = bug.get("training",{})
		modal_body.add_child(PopupView.badge(self,"icon_skills",Loc.t("ui.insects.style_line", {"styles": ("、".join(trained.keys().map(func(k): return "%s %d" % [BattleText.playstyle(k),int(trained[k])])) if not trained.is_empty() else Loc.t("ui.insects.style_none")), "today": Loc.t("ui.insects.trained_today") if bug.get("trained_today",false) else ""}),""))
		var actions = []
		actions.append([Loc.t("ui.insects.feed_btn"),show_feed.bind(str(bug.id)),not bug.fed_today,"ur_act_cook"])
		actions.append([Loc.t("ui.insect_detail.rename"),show_insect_rename.bind(str(bug.id)),true,"ur_act_decor"]) # 取名字（2026-11-16）：老虫箱窗口没有详情面板，改名的入口放这里
		actions.append([Loc.t("ui.insects.practice_btn"),start_match.bind("practice"),bug.get("adult",true),PopupView.DuelArt])
		# 锻炼：家里摆了哪种器材就能练哪种打法（要在家里）。
		for style in state.get("train_gear",[]):
			actions.append([Loc.t("ui.insects.train_btn", {"style": BattleText.playstyle(style)}),_insect_command.bind("insect_train",{"insect_id":str(bug.id),"style":str(style)}),bug.get("adult",true) and not bug.get("trained_today",false),"icon_skills"])
		# 升级学招（用户 2026-11-09）：每升一级能学一次，二选一。
		if int(bug.get("learn",0))>0: actions.append([Loc.t("ui.insects.learn_btn", {"n": int(bug.learn)}),show_learn.bind(str(bug.id),""),true,"icon_notes"])
		if not insect_bag.is_empty():
			if bug.get("in_bag",false): actions.append([Loc.t("ui.insects.bag_take_btn"),_insect_command.bind("insect_bag",{"insect_id":str(bug.id),"put":false}),true,"ur_bag_out"])
			else: actions.append([Loc.t("ui.insects.bag_put_btn"),_insect_command.bind("insect_bag",{"insect_id":str(bug.id),"put":true}),bug.get("adult",true) and insect_bag.get("ids",[]).size()<int(insect_bag.get("slots",0)),"ur_bag_in"])
		# 带伤（用户 2026-11-01）：写出断了哪里，有再生液就能一次治好；每晚自己也会长回一处。
		var hurt: Dictionary = bug.get("injuries",{})
		if not hurt.is_empty():
			var speed_note = Loc.t("ui.insects.regen_active", {"nights": int(bug.regen)}) if bug.has("regen") else Loc.t("ui.insects.regen_normal")
			modal_body.add_child(PopupView.badge(self,_item_icon("regen_fluid"),Loc.t("ui.insects.injury_line", {"injury": _injury_text(hurt), "speed": speed_note}),""))
			actions.append([Loc.t("ui.insects.regen_btn"),_insect_command.bind("insect_regen",{"insect_id":str(bug.id)}),_quantity("regen_fluid")>0,_item_icon("regen_fluid")])
		actions.append([Loc.t("ui.insects.store_btn"),_insect_command.bind("insect_store",{"insect_id":str(bug.id),"put":true}),true,"ur_box_in"])
		modal_body.add_child(PopupView.card(self,"icon_skills",Loc.habit(str(bug.get("passive_source_name",""))),actions))
	if bugs.is_empty(): modal_body.add_child(PopupView.badge(self,"ur_ic_box",Loc.t("ui.insects.box_empty")))
	if not stored_bugs.is_empty():
		if not bugs.is_empty(): modal_body.add_child(HSeparator.new())
		modal_body.add_child(PopupView.badge(self,"ur_act_storage",Loc.t("ui.insects.storage_title", {"n": stored_bugs.size()}),str(stored_bugs.size())))
		var room = int(box_info.get("count",0))<int(box_info.get("capacity",0))
		for kept in stored_bugs:
			var kept_row = PopupView.card(self,PopupView.insect_art(self,str(kept.species),str(kept.name)),Loc.insect(str(kept.name)),[[Loc.t("ui.insects.retrieve_btn"),_insect_command.bind("insect_store",{"insect_id":str(kept.id),"put":false}),room,"ur_box_out"]],str(int(kept.get("level",1))),_bug_title(kept))
			# 标记用印章，和虫箱里的一样（仓库的条目只带异色；远古、传说按虫种）。
			var kept_tags: Array = _insect_tags(kept)
			if not kept_tags.is_empty():
				var kept_stamps = InsectBadges.chips(kept_tags,font,settings.ui_size(16))
				kept_stamps.name = "Badges"
				kept_stamps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				var card_row = kept_row.get_child(0)
				card_row.add_child(kept_stamps)
				card_row.move_child(kept_stamps,1)
			modal_body.add_child(kept_row)

## 虫箱里的“技能：”那一段（2026-11-12 主管定）：专属招后面标“（专属）”（融合虫两只的专属招都算）；
## 还没学会自己这种的专属招，就在后面写几级学会。招名走斗虫的文本表。
func _insect_skill_text(bug: Dictionary) -> String:
	var known: Array = bug.get("skill_names",[])
	var kinds: Array = bug.get("parts",[bug.get("species","")])
	var uniques: Array = kinds.map(func(s): return str(session.InsectLife.own_kit(str(s)).unique) if session != null else "")
	var sp_name := str(bug.get("species_name",bug.get("name","")))
	var text := "、".join(known.map(func(s): return BattleText.skill_as(str(s),sp_name) + (Loc.t("ui.insects.unique_tag") if str(s) in uniques else ""))) if not known.is_empty() else Loc.t("ui.insects.no_skills")
	var kit: Dictionary = session.InsectLife.own_kit(str(bug.get("species",""))) if session != null else {}
	if not bug.has("parts") and str(kit.get("unique","")) != "" and not str(kit.unique) in known.map(func(s): return str(s)):
		text += Loc.t("ui.insects.unique_unlock", {"skill": BattleText.skill(str(kit.unique)), "level": int(kit.unique_level)})
	return text

## 割草蹦出来的虫（2026-11-12，会话 _grass_pop / 清障时镰刀割草）：在玩家脚边蹦 5 秒，按互动键捉；时间到了蹦走。
var grass_pop := {}
var grass_pop_node: Sprite2D
func _start_grass_pop(revealed: Dictionary) -> void:
	grass_pop = {"name":str(revealed.get("name",Loc.t("ui.insect.generic"))),"t":0.0,"at":player.position+Vector2(14,-4)}
	if is_instance_valid(grass_pop_node): grass_pop_node.queue_free()
	var shown = _insect_map_visual(str(grass_pop.name))
	if not shown[0].is_empty() and ResourceLoader.exists(str(shown[0].variant.path)):
		grass_pop_node = Sprite2D.new()
		grass_pop_node.texture = ContentSprite.icon_texture(shown[0])
		grass_pop_node.scale = Vector2(shown[0].display_size) / Vector2(shown[0].canvas_px) * float(shown[1])
		grass_pop_node.position = grass_pop.at
		player.get_parent().add_child(grass_pop_node)
	tell(Loc.t("ui.capture.grass_pop", {"bug": Loc.insect(str(grass_pop.name)), "key": binds.key_only("interact")}))
func _tick_grass_pop(delta: float) -> void:
	if grass_pop.is_empty(): return
	grass_pop.t = float(grass_pop.t)+delta
	var timer: Dictionary = session.investigation_advance(delta) if session!=null else {"escaped":true}
	if is_instance_valid(grass_pop_node):
		grass_pop_node.position = grass_pop.at+Vector2(sin(float(grass_pop.t)*5.0)*10.0,-absf(sin(float(grass_pop.t)*7.0))*8.0)
	if timer.get("escaped",false):
		tell(Loc.t("ui.capture.grass_vanished", {"bug": Loc.insect(str(grass_pop.name))}))
		_end_grass_pop()
func _catch_grass_pop() -> bool:
	if grass_pop.is_empty(): return false
	var done = _command("investigate_catch",{})
	if done.get("ok",false) and done.get("result",{}).has("insect_id"): tell(Loc.t("ui.capture.grass_caught", {"bug": Loc.insect(str(grass_pop.name))}))
	elif not done.get("ok",false): tell(Loc.t("ui.capture.grass_fled", {"bug": Loc.insect(str(grass_pop.name))}))
	_end_grass_pop()
	return true
func _end_grass_pop() -> void:
	grass_pop = {}
	if is_instance_valid(grass_pop_node): grass_pop_node.queue_free()

## 打开一个虫箱（2026-11-12，家园会话的家具、农场设备走近按互动键时调）：新虫箱（发过捉虫套件的存档）打开内部场景，
## 老存档照旧打开虫箱窗口。
func show_insect_box(box_id: String) -> void:
	if is_instance_valid(insect_box_view): return
	if not state.get("insect_boxes",[]).any(func(b): return str(b.id)==box_id):
		show_insects(); return
	insect_box_view = InsectBoxView.new()
	insect_box_view.setup(self,box_id)
	var layer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	layer.add_child(insect_box_view)
	insect_box_view.tree_exited.connect(layer.queue_free)

## 笼子满了时新来的虫去哪儿（2026-11-13 主管定）：野外碰到的放走了、给你的送进家里的虫箱或家门口的临时虫笼，各说一句（文字走文本表）。
func _insect_arrivals(r: Dictionary) -> void:
	for name in r.get("insect_freed",[]): tell(Loc.t("ui.insect.cage_full_freed",{"name":Loc.insect(str(name))}))
	for row in r.get("insect_homed",[]): tell(Loc.t("ui.insect.sent_home_box",{"name":Loc.insect(str(row.get("name",""))),"box":str(row.get("box",""))}))
	for row in r.get("insect_porched",[]): tell(Loc.t("ui.insect.sent_porch",{"name":Loc.insect(str(row.get("name","")))}))

## 捕虫笼满了（2026-11-12，方案第五节）：列出笼里的虫（新来的在最后），选一只放走；放走之前捉不了新虫。
func show_cage_full() -> void:
	var cage: Dictionary = state.get("insect_cage",{})
	if not cage.get("over",false): return
	PopupView.open(self,Loc.t("ui.cage.full_title"),Loc.t("ui.cage.full_desc", {"name": str(cage.get("name",Loc.t("ui.cage.default_name"))), "cap": int(cage.get("capacity",0))}),"cage_full",_close_modal)
	modal_body.add_child(PopupView.badge(self,PopupView.CageArt,modal_text.text,str(int(cage.get("capacity",0))),44.0))
	for kept in state.get("insect_storage",[]):
		modal_body.add_child(PopupView.card(self,PopupView.insect_art(self,str(kept.species),str(kept.name)),Loc.insect(str(kept.name)),[[Loc.t("ui.cage.release_btn"),_release_from_cage.bind(str(kept.id)),true,"ur_ic_release"]],str(int(kept.get("level",1))),_bug_title(kept)))
func _release_from_cage(insect_id: String) -> void:
	var done = _command("insect_release",{"insect_id":insect_id})
	_close_modal()
	if done.get("ok",false): tell(Loc.t("ui.cage.released"))

## 虫子总览（2026-11-12，方案第一节第 6 条）：只看不操作——每只虫住哪个箱子、住得对不对、今天喂没喂、有没有伤、在不在虫包；笼里的也列出来。
## 新虫箱的存档按虫箱键打开它（要操作得走到箱子跟前）。
func show_insect_overview() -> void:
	PopupView.open(self,Loc.t("ui.insects.overview_title"),Loc.t("ui.insects.overview_desc"),"insect_overview",_close_modal)
	var by_box := {}
	for bug in state.get("insects",[]): by_box.get_or_add(str(bug.get("box_id","")),[]).append(bug)
	for box in state.get("insect_boxes",[]):
		modal_body.add_child(PopupView.progress(self,PopupView.CageArt,box.insect_ids.size(),int(box.capacity),Loc.t("ui.insects.overview_box", {"area": session.World.area_name(str(box.area)), "name": str(box.get("name", box.get("id", ""))), "count": box.insect_ids.size(), "cap": int(box.capacity)})))
		for bug in by_box.get(str(box.id),[]):
			var tip = Loc.t("ui.insects.overview_bug", {"title": _bug_title(bug), "level": int(bug.level), "fit": Loc.t("ui.insects.fit_good" if bug.get("box_fit",false) else "ui.insects.fit_bad"), "fed": Loc.t("ui.insects.fed_yes" if bug.get("fed_today",false) else "ui.insects.fed_no"), "hurt": Loc.t("ui.insects.hurt_tag") if bug.get("injured",false) else "", "bag": Loc.t("ui.insects.in_bag_tag") if bug.get("in_bag",false) else ""})
			var strip = PopupView.insect_overview(self,bug,tip)
			if bug.get("legacy_spirit",false): strip.add_child(PopupView.badge(self,"ur_ic_summer",Loc.t("ui.insects.legacy_spirit")))
			modal_body.add_child(strip)
	var cage: Dictionary = state.get("insect_cage",{})
	if not cage.is_empty():
		modal_body.add_child(PopupView.progress(self,PopupView.CageArt,int(cage.get("count",0)),int(cage.get("capacity",0)),Loc.t("ui.insects.overview_cage", {"name": str(cage.get("name",Loc.t("ui.cage.default_name"))), "count": int(cage.get("count",0)), "cap": int(cage.get("capacity",0)), "over": Loc.t("ui.insects.cage_over") if cage.get("over",false) else ""})))
		if int(cage.get("porch",0))>0: modal_body.add_child(PopupView.badge(self,PopupView.CageArt,Loc.t("ui.insects.porch_cage", {"n": int(cage.porch)}),str(int(cage.porch))))
		for kept in state.get("insect_storage",[]):
			modal_body.add_child(PopupView.card(self,PopupView.insect_art(self,str(kept.species),str(kept.name)),Loc.insect(str(kept.name)),[],str(int(kept.get("level",1))),_bug_title(kept)))
	# 空状态（2026-11-15 界面检查 UI-26）
	if state.get("insects",[]).is_empty() and cage.is_empty() and state.get("insect_storage",[]).is_empty():
		modal_body.add_child(PopupView.badge(self,PopupView.CageArt,Loc.t("ui.insects.overview_empty"),"0",48.0))

## 一只虫带哪些标记（虫箱、派虫这些界面共用）：个体的融合、异色、蛊王、精养读虫箱条目，远古、传说读虫种资料；顺序由 InsectBadges 定。
func _insect_tags(bug: Dictionary) -> Array:
	var info: Dictionary = bug.duplicate()
	var kind: Dictionary = session.InsectLife.metadata(str(bug.get("species",""))) if session != null else {}
	info["ancient"] = kind.get("ancient",false)
	info["legendary"] = kind.get("legendary",false) or bug.get("legendary",false)
	return InsectBadges.of(info)

## 升级学招（用户 2026-11-09）：两个选项里学一个，或这次不学；招式格满了再选忘掉哪一招。
func show_learn(insect_id: String, picked: String) -> void:
	var bug = {}
	for row in state.get("insects",[]):
		if str(row.id)==insect_id: bug = row
	if bug.is_empty(): return
	var known: Array = bug.get("skill_names",[])
	if picked=="":
		PopupView.open(self,Loc.t("ui.learn.title", {"name": _bug_shown(bug)}),Loc.t("ui.learn.desc", {"left": int(bug.get("learn",0)), "known": "、".join(known.map(BattleText.skill)) if not known.is_empty() else Loc.t("ui.insects.no_skills")}),"learn",show_insects)
		modal_body.add_child(PopupView.badge(self,PopupView.insect_by_id(self,insect_id),modal_text.text,str(int(bug.get("learn",0))),48.0))
		for skill in bug.get("learn_options",[]):
			modal_body.add_child(PopupView.skill_button(self,str(skill),show_learn.bind(insect_id,str(skill)) if known.size()>=4 else _learn.bind(insect_id,str(skill),"")))
		if bug.get("learn_options",[]).is_empty(): modal_body.add_child(PopupView.badge(self,"ur_stamp_done",Loc.t("ui.learn.all_known")))
		modal_body.add_child(PopupView.button(self,"ur_ic_back",Loc.t("ui.learn.skip_btn"),_learn.bind(insect_id,"","")))
		return
	PopupView.open(self,Loc.t("ui.learn.replace_title", {"skill": BattleText.skill(picked)}),Loc.t("ui.learn.replace_desc"),"learn",show_learn.bind(insect_id,""))
	for skill in known: modal_body.add_child(PopupView.skill_button(self,str(skill),_learn.bind(insect_id,picked,str(skill)),false,Loc.t("ui.learn.forget_btn", {"skill": BattleText.skill(str(skill))})))
func _learn(insect_id: String, skill: String, forget: String) -> void:
	var done = _command("insect_learn",{"insect_id":insect_id,"skill":skill,"forget":forget})
	if done.get("ok",false): tell((Loc.t("ui.learn.learned_forgot" if forget!="" else "ui.learn.learned", {"skill": BattleText.skill(skill), "forget": BattleText.skill(forget)})) if skill!="" else Loc.t("ui.learn.skipped"))
	show_insects()

const QUALITY_NAMES = ["普通","银星","金星","紫星"]
func _points_text(points: Dictionary) -> String:
	return "、".join(points.keys().map(func(a): return "%s+%d" % [a,int(points[a])]))
## 喂前预览的加点：到上限的项写明（主管 2026-11-10 每项喂养加成上限）。
func _preview_points_text(preview: Dictionary) -> String:
	var points: Dictionary = preview.get("points",{}); var gain: Dictionary = preview.get("gain",points)
	return "、".join(points.keys().map(func(a): return Loc.t("ui.feed.stat_full", {"attr": a}) if a in preview.get("full",[]) else Loc.t("ui.feed.stat_cap", {"attr": a, "n": int(gain[a])}) if int(gain.get(a,0))<int(points[a]) else "%s+%d" % [a,int(points[a])]))
## 喂虫（用户 2026-11-02）：列出背包里能喂的蔬菜、水果、鱼，写明加哪几项、各几点。
func show_feed(insect_id: String) -> void:
	var bug = {}
	for row in state.get("insects",[]):
		if str(row.id)==insect_id: bug = row
	if bug.is_empty(): return
	var left = 30-int(bug.get("feeds",0))
	PopupView.open(self,Loc.t("ui.feed.title", {"name": _bug_shown(bug), "diet": Loc.content(str(bug.get("diet",Loc.t("ui.feed.diet_omni"))))}),Loc.t("ui.feed.desc", {"left": maxi(0,left), "cap": int(session.InsectLife.Insects.NOURISH_CAP)}) if left>0 else Loc.t("ui.feed.desc_done"),"feed",show_insects)
	modal_body.add_child(PopupView.progress(self,PopupView.insect_by_id(self,insect_id),maxi(0,left),30,modal_text.text))
	var foods = state.get("insect_foods",[])
	var choices = PopupView.flow()
	for food in foods:
		# 喂之前就看到加哪几项、几点、爱不爱吃（用户 2026-11-09），和结算用同一个预览。
		var preview: Dictionary = session.InsectLife.feed_preview(bug,food)
		var title = Loc.t("ui.feed.food_row", {"name": str(food.name), "quality": "" if food.get("variant",false) else "（%s）" % Loc.t("ui.quality." + str(clampi(int(food.quality),0,3))), "n": int(food.quantity), "cls": str(food.get("class","")), "pts": _preview_points_text(preview), "aff": int(preview.get("affection",0)), "like": Loc.t("ui.feed.likes" if preview.get("likes",false) else "ui.feed.dislikes")})
		var choice := PopupView.item_button(self,str(food.item_id),int(food.quality),title,_insect_command.bind("feed",{"insect_id":insect_id,"item_id":str(food.item_id),"quality":int(food.quality)}),true,str(int(food.quantity)))
		choices.add_child(choice)
	modal_body.add_child(choices)
	if foods.is_empty(): modal_body.add_child(PopupView.badge(self,"ur_ic_box",Loc.t("ui.feed.no_food"),"0"))
func _insect_command(action: String, args: Dictionary) -> void:
	var result = _command(action,args)
	if result.get("ok",false):
		if action=="insect_store": tell(Loc.t("ui.insects.stored_msg" if args.get("put",false) else "ui.insects.retrieved_msg"))
		if action=="feed":
			var food = result.result.get("food",{})
			var gained: Dictionary = food.get("gained",{})
			if int(food.get("feeds",0))>=30 and gained.is_empty(): tell(Loc.t("ui.feed.done_aff_only"))
			else: tell(Loc.t("ui.feed.done_msg", {"pts": _points_text(gained) if not gained.is_empty() else Loc.t("ui.feed.all_full"), "feeds": int(food.get("feeds",0))}))
			if food.get("well_fed",false): tell(Loc.t("ui.feed.well_fed"))
		show_insects()

## 异色转多少色相：按虫种定，同一种虫的异色都一样。
func _shiny_turn(species_name: String) -> float:
	return 0.3+float(absi(species_name.hash())%40)/100.0
func start_battle(insect_id: String, trainer_id: String = "", wager: bool = false, npc_id: String = "") -> Dictionary:
	_close_modal()
	var battle_args = {"insect_id":insect_id}
	if trainer_id!="": battle_args["trainer_id"] = trainer_id
	if npc_id!="": battle_args["npc_id"] = npc_id
	if wager: battle_args["wager_id"] = insect_id
	# 打法（用户 2026-11-09 改定）：先用这只虫练得最熟的一种（对战流程里会改成派虫时自己挑）。
	for bug in state.get("insects",[]):
		if str(bug.id)!=insect_id: continue
		var best = ""; var top = 0
		for style in bug.get("training",{}):
			if int(bug.training[style])>top: top = int(bug.training[style]); best = str(style)
		if best!="": battle_args["tactic"] = best
	var result = _command("battle_start",battle_args)
	if not result.get("ok",false): return result
	battle_id = str(result.session_id)
	# 场地：试炼之窟的考验者在古斗虫台，村民在当时所在地点，其余是自家练习。
	battle_venue = (["hall",""] if Config.TRAINERS.has(trainer_id) else ["trial",""]) if trainer_id!="" else (["spar",_spar_ground()] if npc_id!="" else ["practice",""])
	var mine = ""; var shiny = false
	for bug in state.get("insects",[]):
		if str(bug.id)==insect_id: mine = str(bug.name); shiny = bug.get("shiny",false)
	var info = result.get("result",{})
	var rival_species = str(info.get("practice",{}).get("species",info.get("trainer",{}).get("species",info.get("duel",{}).get("species",""))))
	var rival = str(session.InsectLife.metadata(rival_species).get("name","")) if rival_species!="" else mine
	_open_battle_view(insect_id,mine,shiny,"practice_rival",rival,Loc.t("ui.battle.title.tower" if trainer_id!="" else ("ui.battle.title.npc" if npc_id!="" else "ui.battle.title.practice")))
	tell(Loc.t("ui.battle.rival_ready" if trainer_id!="" or npc_id!="" else "ui.battle.practice_start"))
	return result

## 斗虫用哪套部件骨架（assets/minigames/battle/rigs/，2026-11-01 按画风画的五种体型）：虫种是测试内容，只按名字里的字分体型。
## 每种虫自己的骨架（2026-11-11 起是第三版名单的手工骨架 assets/items/insect_parts_v3/，路径登记在物品表的 rig 字段）。
func _own_rig(insect_name: String) -> String:
	# 2026-11-11 第三版名单：骨架路径按物品表登记的（assets/items/insect_parts_v3/insect_v3_<编号>_rig.json），不再从编号拼。
	var rid = str(load("res://runtime/insect_ecology_catalog.gd").species_id(insect_name))
	if rid == "": return ""
	var rig = str(Config.Catalog.doc().get("items", {}).get(rid, {}).get("rig", ""))
	if rig == "": return ""
	var path = "res://" + rig
	# 可爱版（2026-11-12）：画了可爱版骨架的用它（assets/items/insect_parts_v3_cute/ 里同名的骨架），没画的照旧写实版。
	if InsectLook.cute():
		var cute = path.replace("/insect_parts_v3/","/insect_parts_v3_cute/")
		if FileAccess.file_exists(cute): return cute
	return path if FileAccess.file_exists(path) else ""

func _individual_rig(bug: Dictionary) -> String:
	if not bug.has("fusion_plan"): return _own_rig(str(bug.get("name","")))
	var plan: Dictionary = bug.fusion_plan
	var key := "fusion://game/" + JSON.stringify(plan).sha256_text()
	var rig_type = InsectDetail.InsectRig
	if not rig_type.memory_layouts.has(key):
		var restored: Dictionary = session.InsectLife.fusion_engine(plan).restore(plan,true)
		if not restored.has("layout"): return ""
		rig_type.memory_layouts[key] = restored.layout
		_fusion_handles.append(key)
		if _fusion_handles.size()>32: rig_type.memory_layouts.erase(_fusion_handles.pop_front())
	return key

var _fusion_handles := []

func _battle_rig(insect_name: String, uid: String = "") -> String:
	if uid!="":
		var bug := _insect_entry(uid)
		if bug.has("fusion_plan"): return _individual_rig(bug)
	var own = _own_rig(insect_name.replace("（异色）", ""))
	if own != "": return own
	# 还没有自己骨架的（部件图在重画的几种、新远古虫）先借旧的 7 只：
	# 暂按最接近的现有体型（2026-11-10 按新虫表 98 种补了关键字）：蚂蚁、蜂类用蚂蚁，蜘蛛、蝎、鲎用跳蛛，蟋蟀、螽斯、蝗虫一类用蟋蟀，
	# 螳螂、竹节虫、红娘华用螳螂，蝶蛾用凤蝶，蜻蜓、豆娘、蜉蝣、草蛉用蜻蜓，其余（甲虫、蝉、蝽、萤等）用锹形虫。
	var kind = "stag_beetle"
	var has = func(keys: Array) -> bool: return keys.any(func(k): return k in insect_name)
	if has.call(["蚁","蜂"]): kind = "ant"
	elif has.call(["蛛","蝎","蝇虎","络新妇","鲎"]): kind = "jumping_spider"
	elif has.call(["蟋","蚱","蜢","灶马","纺织娘","金钟","蝼蛄","铃虫","邯郸","油葫芦","螽斯","蝗","松虫"]): kind = "cricket"
	elif has.call(["螳","竹节","红娘华"]): kind = "mantis"
	elif has.call(["蝶","蛾"]): kind = "swallowtail"
	elif has.call(["蜓","蜻","豆娘","蟌","蜉蝣","草蛉"]): kind = "giant_dragonfly"
	var path = "res://assets/minigames/battle/rigs/%s_rig.json" % kind
	return path if FileAccess.file_exists(path) else ""

func _open_battle_view(left_id: String, mine: String, shiny: bool, right_id: String, rival: String, _title: String, prefight: bool = false, styles: Array = [], levels: Dictionary = {}) -> void:
	battle_finishing = false; battle_pair_done = false; battle_finish_result = {}
	battle_skip = false; battle_end_timer = 0.0
	_ensure_battle_show()
	# 双方各用自己虫种的部件骨架（按虫名对到最接近的体型），名字栏写虫名（练习赛对手是随机野虫）。
	var visuals = {"names":{left_id:mine,right_id:rival},"rigs":{}} # 异色不写在名字后面了：名牌上有异色图标（2026-11-11）
	for pair in [[left_id,mine],[right_id,rival]]:
		var rig = _battle_rig(str(pair[1]),str(pair[0]))
		if rig!="": visuals.rigs[pair[0]] = rig
	# 开场名牌写等级（2026-11-11 修：原来没传，名牌只有名字和系）；0 级的（练习赛、陪练的对手）不写。
	if not levels.is_empty(): visuals["levels"] = levels
	# 名牌上的体型和标记（2026-11-11 用户要：特小～特大，远古、融合、异色、蛊王、精养、传说；共用组件 insect_badges.gd）：
	# 体型、远古、传说读虫种资料；我方的融合、异色、蛊王、精养读虫箱里这只虫。
	visuals["sizes"] = {}; visuals["badges"] = {}
	visuals["nicks"] = {left_id:str(_insect_entry(left_id).get("nickname",""))} # 取的名字（2026-11-16）：状态栏、对决、胜利画面、解说都写它，虫种名小字带在后面
	if _title==Loc.t("ui.gu.replay_title"): visuals["nicks"] = {left_id:str(gu_nicks.get(left_id,"")),right_id:str(gu_nicks.get(right_id,""))} # 瓮里两边都是自己的虫，死掉的那只名字已经清了，用开瓮时带出来的
	for pair in [[left_id,mine,true],[right_id,rival,false]]:
		var kind_id = str(load("res://runtime/insect_ecology_catalog.gd").species_id(str(pair[1])))
		var meta: Dictionary = session.InsectLife.metadata(kind_id) if session != null and kind_id != "" else {}
		if meta.is_empty(): continue
		var info: Dictionary = _insect_entry(str(pair[0])).duplicate() if pair[2] else {}
		info["ancient"] = meta.get("ancient",false); info["legendary"] = meta.get("legendary",false)
		if pair[2] and shiny: info["shiny"] = true
		visuals.sizes[pair[0]] = GameConfig.insect_size(str(pair[1]))
		visuals.badges[pair[0]] = InsectBadges.of(info)
	# 斗虫曲（2026-11-11）：对手是远古虫按强敌放，否则用开局定的（大会决赛、试炼深处）。
	battle_canvas.music_tier = "boss" if session != null and session.InsectLife.NEW_ANCIENTS.has(rival) else battle_music_tier
	battle_canvas.begin_pair(visuals,prefight,styles)
	set_battle_speed(battle_speed)

## 新斗虫画面（ui/battle/battle_show.gd，2026-11-10 接入）：按 1280×720 画、缩到 640×360 的界面层；钓鱼仍用 activity_canvas。
## 画面上的按钮只发信号，这里转成斗虫流程的命令（引草、换打法、收虫、派虫、认输）。
var battle_pair_done := false
var battle_finish_result: Dictionary = {}
var battle_venue := ["practice",""]
var battle_music := ""
var battle_music_tier := "" ## 斗虫曲的场次：final 大会决赛、boss 试炼之窟 80 层以上（暂定）；对手是远古虫时按 boss
func _ensure_battle_show() -> void:
	if is_instance_valid(battle_overlay) and battle_canvas is BattleShow: return
	battle_overlay = Control.new()
	battle_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(battle_overlay)
	var bshow = BattleShow.new()
	bshow.size = Vector2(1280,720); bshow.scale = Vector2(0.5,0.5)
	bshow.arena_radius = float(Config.arena().radius); bshow.melee_range = float(Config.arena().melee_range)
	bshow.probe_seconds = float(Config.BATTLE_PACE.get("pace_open_for",25.0)) # 试探期多长：这段时间画面上让闲着的虫多周旋（只是表现）
	bshow.gore = show_gore
	# 设置里的“震屏”“减少闪烁”（2026-11-11 接上：原来斗虫画面不听这两个开关）。
	bshow.shake_scale = 1.0 if settings.get_value("screen_shake") else 0.0
	bshow.flash_scale = 0.15 if settings.get_value("reduce_flash") else 1.0
	bshow.ui_font_scale = float(settings.get_value("ui_font"))
	bshow.color_mode = str(settings.get_value("color_mode"))
	bshow.match_mode = match_active
	bshow.set_venue(str(battle_venue[0]),str(battle_venue[1]))
	battle_overlay.add_child(bshow)
	bshow.grass_pressed.connect(_match_grass)
	bshow.switch_pressed.connect(_match_switch)
	bshow.recall_pressed.connect(_match_withdraw)
	bshow.speed_pressed.connect(func(): set_battle_speed({1:2,2:3}.get(battle_speed,1)))
	bshow.skip_pressed.connect(func(): battle_skip = true)
	bshow.dispatch_pressed.connect(_dispatch)
	bshow.concede_pressed.connect(_confirm_concede)
	bshow.continue_pressed.connect(_battle_continue)
	# 第一次斗虫的短教程（2026-11-16）：这个存档没看过、提示没关就出；开始时记进存档，只出一次。设置里“重新显示提示”会再出。
	bshow.coach_pending = match_active and battle_coach_on and guide.enabled and not guide.seen.has("battle_first")
	bshow.coach_started.connect(func():
		guide.seen["battle_first"] = true
		_guide_mark("tip","battle_first"))
	battle_canvas = bshow

## 村民切磋的场地是当时所在地点的地面（斗虫场景与特效，用户 2026-11-09 确认）。
func _spar_ground() -> String:
	var where = str(area)
	for pair in [["town","plaza"],["village","plaza"],["river","river"],["spring","river"],["lake","river"],["coast","sand"],["sea","sand"],["beach","sand"],["forest","forest"],["bamboo","forest"],["farm","field"]]:
		if str(pair[0]) in where: return str(pair[1])
	return "grass"

func _arena():
	return replay_arena if battle_id=="replay" else session.battle_arena
func _advance_battle(delta: float) -> void:
	if not focused or is_instance_valid(modal) or battle_finishing: return
	var bshow = battle_canvas
	if bshow == null: return
	var audio = _audio()
	var tune = bshow.music_track() if bshow is BattleShow else "bt_hall"
	if audio != null and tune!="" and (audio.music_stack.is_empty() or audio.music_stack.back()!=tune): # 空的是还没上台（派虫时听地图的曲子）
		if battle_music!="" and battle_music!=tune: audio.pop_music(battle_music)
		audio.push_music(tune); battle_music = tune
	if audio != null and bshow is BattleShow: audio.set_battle_alarm(bshow.alarm_id(), bshow.alarm_on() and not (bshow.paused or bshow.coach.active()))
	if battle_id=="match" or battle_pair_done: return # 派虫、看最后一击和战报时对局不动，画面自己播
	var arena = _arena()
	if arena==null: return
	# 跳过保留原来的0.1秒批次与随机数顺序，只把剩余演算分到多帧。
	var update = {}
	if battle_skip:
		if bshow is BattleShow and not bshow.skipping: bshow.set_skipping(true)
		if match_active and not match_auto_set: session.match_auto(true); match_auto_set = true # 跳过时按一般时机自动引草
		var deadline = Time.get_ticks_usec()+2000
		for chunk in 20:
			update = arena.advance(0.1)
			if not update.get("ok",false) or not update.get("result",{}).is_empty(): break
			if Time.get_ticks_usec()>=deadline: break
	else:
		# 画面在派虫、开打前、定格、回放时让对局停住，慢放时放慢。
		var k = bshow.sim_scale() if bshow is BattleShow else 1.0
		update = arena.advance(minf(delta,0.1)*battle_rate()*k)
	var snap = arena.snapshot()
	bshow.present("battle",snap,false,update.get("events",[]))
	if not snap.get("result",{}).is_empty(): _settle_battle()

## 对局出结果：马上结算（会话这时就收走斗盆），画面接着放最后一击、回放和战报，点“继续”再往下；跳过时直接往下。
func _settle_battle() -> void:
	battle_pair_done = true
	if battle_id=="replay":
		battle_finish_result = {"ok":true,"winner":str(replay_arena.snapshot().result.get("winner",""))}
		if not watch_names.is_empty(): battle_finish_result["result"] = session.watch_commentary(replay_arena.snapshot(),watch_names,watch_host) if watch_host!="" else session.watch_commentary(replay_arena.snapshot(),watch_names)
	else:
		battle_finish_result = session.command("battle_finish",{"session_id":battle_id})
		_sync_view()
	var bshow = battle_canvas
	if battle_skip or not (bshow is BattleShow) or not battle_finish_result.get("ok",false):
		_battle_continue()
		return
	var info: Dictionary = battle_finish_result.get("result",{})
	var more = match_active and not info.has("match_result")
	bshow.set_pair_report(info.get("report",{}),info.get("lines",_pair_lines(info)),Loc.t("battle.ui.btn_next") if more else (Loc.t("battle.ui.btn_end") if match_active else Loc.t("battle.ui.btn_continue")))

## 战报最上面的一句：这一对谁留台（赢的留台不回血）、整场结果。
func _pair_lines(info: Dictionary) -> Array:
	if not match_active: return []
	if info.has("match_result"):
		var lines := [Loc.t("ui.battle.match_won" if info.match_result.get("won",false) else "ui.battle.match_lost")]
		var dojo_comment := str(info.get("dojo",{}).get("comment",""))
		if dojo_comment != "": lines.append("%s：%s" % [str(info.dojo.get("keeper","")),dojo_comment])
		return lines
	var won_pair = int(info.get("match",{}).get("pairs",[{}]).back().get("winner",-1))==0
	if won_pair: return [Loc.t("ui.battle.pair_won")]
	return [Loc.t("ui.battle.pair_withdrawn" if str(info.get("reason",""))=="withdrawn" else "ui.battle.pair_lost")]

## 战报看完（或跳过）后：比赛没打完回到派虫，打完了关掉斗虫画面、说结果。
func _battle_continue() -> void:
	if not battle_pair_done: return
	var result = battle_finish_result
	var skipped = battle_skip
	battle_pair_done = false; battle_finish_result = {}
	if battle_id=="replay":
		var won = str(result.get("winner",""))
		_close_battle()
		replay_arena = null
		if not watch_names.is_empty():
			tell(Loc.t("ui.battle.watch_win", {"winner": str(watch_names.get(won,""))}) if watch_names.has(won) else Loc.t("ui.battle.watch_draw"),false)
			watch_names = {}
			if watch_cup>=0:
				# 大会上每人 3 只，这一局只是头阵；看完一局记纪念页（第一次才有）。
				tell(Loc.t("ui.battle.watch_cup_winner", {"winner": watch_cup_winner}) if watch_cup_winner!="" else Loc.t("ui.battle.watch_cup_pending"),false)
				var seen = _command("festival_point",{"point":"cup_watch","choice":watch_cup})
				if seen.get("ok",false) and seen.result.get("album",{}).get("page_new",false): tell(Loc.t("ui.battle.cup_album_page"))
			watch_host = ""; watch_cup = -1
			return
		# 双倒时核心判平局，开瓮照规则让一只活下来：提示照开瓮记的说。
		if won=="draw" and gu_replay_winner!="": tell(Loc.t("ui.gu.replay_draw_winner", {"winner": _gu_called(gu_replay_winner)}),false)
		else: tell(Loc.t("ui.gu.replay_end", {"winner": _gu_called(str(won),Loc.t("ui.battle.draw_label"))}),false)
		gu_replay_winner = ""
		return
	if result.get("ok",false) and match_active and not result.result.has("match_result"):
		# 对战流程：这一对打完，赢的留在台上，输的一方后派。
		var lines = _pair_lines(result.result)
		var report: Dictionary = result.result.get("report",{})
		last_pair_text = Loc.t("ui.battle.last_pair", {"line": str(lines[0])}) + ((" " + str(report.get("headline",""))) if skipped and not report.is_empty() else "")
		_show_dispatch()
		return
	_close_battle()
	if result.get("ok",false) and match_active: match_active = false
	if result.get("ok",false):
		_tell_match_result(result.result)
		var grown = result.result.get("insect_xp",{})
		if int(grown.get("gained_levels",0))>0: tell(Loc.t("ui.battle.bug_leveled", {"bug": _insect_name(str(grown.id)), "level": int(grown.level)}),false)
		if skipped: _show_battle_report(result.result.get("report",{})) # 没跳过的已经在斗虫画面的战报里看过
	else: tell(_error_text(result.get("error","failed")))

## 整场打完的结果提示：试炼斗虫台、擂台赛和斗虫大会、限定挑战、赌虫、斗虫馆段位赛、训练师、村民切磋、练习赛（提示语由斗虫规则会话 2026-11-10 写定）。
func _tell_match_result(info: Dictionary) -> void:
	var winner = str(info.get("winner",""))
	var trainer = info.get("trainer",{})
	var hall: Dictionary = info.get("dojo",{})
	var challenge: Dictionary = info.get("challenge",{})
	var bet: Dictionary = info.get("wager",{})
	var platform: Dictionary = info.get("trial",{})
	var ring: Dictionary = info.get("arena",info.get("cup",{}))
	if not platform.is_empty():
		if platform.get("cleared",false):
			var piece_note = ""
			if str(platform.get("amber_piece",""))!="":
				var piece_name = _amber_piece_name(session.InsectLife.amber_piece(str(platform.amber_piece)))
				if piece_name!="": piece_note = Loc.t("ui.battle.platform_piece", {"piece": piece_name})
			tell(Loc.t("ui.battle.platform_cleared") + (Loc.t("ui.battle.platform_relic", {"relic": str(platform.relic)}) if str(platform.get("relic",""))!="" else "") + piece_note)
		elif platform.has("wins"): tell(Loc.t("ui.battle.platform_bo3", {"wins": int(platform.wins), "losses": int(platform.losses)}))
		else: tell(Loc.t("ui.battle.platform_lost"))
	elif not ring.is_empty():
		var cup_name = Loc.t("ui.battle.ring.cup" if info.has("cup") else "ui.battle.ring.arena")
		var line = Loc.t("ui.battle.ring.won" if ring.won else "ui.battle.ring.lost", {"name": cup_name})
		if int(ring.get("placing",0))>0: line += Loc.t("ui.battle.ring.placing_champ" if int(ring.placing)==1 else "ui.battle.ring.placing", {"place": int(ring.placing)})
		elif ring.won: line += Loc.t("ui.battle.ring.next_round")
		if ring.has("money"): line += Loc.t("ui.battle.ring.prize", {"money": int(ring.money)})
		if ring.has("title"): line += Loc.t("ui.battle.ring.title", {"title": str(ring.title)})
		if ring.has("album"):
			if ring.album.get("page_new",false): line += Loc.t("ui.battle.cup_album_page")
			if not ring.album.get("new_marks",[]).is_empty(): line += Loc.t("ui.battle.ring.marks", {"marks": "、".join(ring.album.new_marks)})
		if ring.has("season_money"): line += Loc.t("ui.battle.ring.season_prize", {"place": int(ring.season_place), "money": int(ring.season_money)})
		tell(line)
	elif not challenge.is_empty():
		var line = Loc.t("ui.battle.challenge.won" if challenge.won else "ui.battle.challenge.lost", {"name": str(challenge.name), "rank": int(challenge.rank)})
		if challenge.has("title"): line += Loc.t("ui.battle.challenge.cleared_gift" if challenge.has("gift") else "ui.battle.challenge.cleared", {"title": str(challenge.title)})
		if challenge.get("hall",false): line += Loc.t("ui.battle.challenge.hall")
		tell(line)
	elif not bet.is_empty():
		if bet.has("won_insect"): tell(Loc.t("ui.battle.bet.won", {"keeper": str(bet.keeper)}))
		elif bet.has("lost_insect"): tell(Loc.t("ui.battle.bet.lost", {"keeper": str(bet.keeper)}))
		elif bet.has("won_back"): tell(Loc.t("ui.battle.bet.won_back", {"keeper": str(bet.keeper)}))
		else: tell(Loc.t("ui.battle.bet.no_win"))
	elif not hall.is_empty():
		# 斗虫馆段位赛：三局两胜。
		var line = Loc.t("ui.battle.hall.won_round" if info.match_result.won else "ui.battle.hall.lost_round", {"rank": int(hall.rank), "keeper": str(hall.keeper), "wins": int(hall.wins), "losses": int(hall.losses)})
		if hall.get("promoted",false):
			var prize: Dictionary = hall.get("reward",{})
			line += (Loc.t("ui.battle.hall.ascended", {"title": str(prize.title), "money": int(prize.money)})) if not prize.is_empty() else Loc.t("ui.battle.hall.rematch_won")
		elif hall.get("failed",false): line += Loc.t("ui.battle.hall.failed")
		else: line += Loc.t("ui.battle.hall.next_round")
		tell(line)
		if str(hall.get("comment",""))!="": tell("%s：%s" % [str(hall.keeper),str(hall.comment)])
	elif not trainer.is_empty():
		var stake = (Loc.t("ui.battle.stake.won", {"bug": _insect_name(str(trainer.won_insect.id))})) if trainer.has("won_insect") else (Loc.t("ui.battle.stake.lost") if trainer.has("lost_insect") else "")
		if trainer.get("beaten",false): tell(Loc.t("ui.battle.trainer.beaten", {"prize": Loc.t("ui.battle.trainer.prize", {"money": int(trainer.prize)}) if trainer.has("prize") else Loc.t("ui.battle.trainer.prize_claimed"), "stake": stake}))
		elif trainer.get("won_round",false): tell(Loc.t("ui.battle.trainer.won_round"))
		elif trainer.get("lost_round",false): tell(Loc.t("ui.battle.trainer.lost_round", {"n": int(trainer.remaining)}))
		else: tell(Loc.t("ui.battle.trainer.failed") + stake)
	elif not info.get("duel",{}).is_empty():
		var duel = info.duel
		if duel.get("beaten",false): tell(Loc.t("ui.battle.duel.beaten", {"money": int(duel.get("prize",0))}))
		elif duel.get("won_round",false): tell(Loc.t("ui.battle.duel.won_round"))
		elif duel.get("lost_round",false): tell(Loc.t("ui.battle.duel.lost_round", {"n": int(duel.remaining)}))
		else: tell(Loc.t("ui.battle.duel.failed"))
	else:
		# 练习赛：整场结算带 match_result 时按它算；没有时看赢的是不是自己的虫（对手编号不止 practice_rival 一种，2026-11-16 修：输了也写“练习胜利”）
		var mine_won = bool(info.match_result.won) if info.has("match_result") else (winner!="draw" and not _name_entry(winner).is_empty())
		tell(Loc.t("ui.battle.practice.draw" if winner=="draw" and not mine_won else ("ui.battle.practice.won" if mine_won else "ui.battle.practice.lost")))

## 战后小结（2026-11-09）：为什么赢/输、关键时刻、下次怎么打（会话按斗虫核心的统计给出，跳过和正常看完一样）。
func _show_battle_report(report: Dictionary) -> void:
	if report.is_empty(): return
	var title = Loc.t("ui.battle.report.win" if report.get("won",false) else ("ui.battle.report.draw" if report.get("draw",false) else "ui.battle.report.lose"))
	PopupView.open(self,Loc.t("ui.battle.report.title", {"result": title}),str(report.get("headline","")),"battle_report",_close_modal)
	var medal = "ur_medal_gold" if report.get("won",false) else "ur_stamp_done" if report.get("draw",false) else "ur_close_mark_hot"
	modal_body.add_child(PopupView.badge(self,medal,modal_text.text,"",58.0))
	if str(report.get("why",""))!="": modal_body.add_child(PopupView.badge(self,PopupView.DuelArt,str(report.why)))
	for reason in report.get("reasons",[]): modal_body.add_child(PopupView.badge(self,"icon_skills",str(reason)))
	if str(report.get("tip",""))!="": modal_body.add_child(PopupView.badge(self,"icon_notes",Loc.t("ui.battle.report.tip", {"tip": str(report.tip)})))
	if not report.get("moments",[]).is_empty():
		modal_body.add_child(PopupView.badge(self,PopupView.ClockArt,Loc.t("ui.battle.report.key_moments"),str(report.moments.size())))
		for i in report.moments.size(): modal_body.add_child(PopupView.badge(self,"ur_ic_play",str(report.moments[i]),str(i+1)))
	modal_body.add_child(PopupView.button(self,"ur_stamp_done",Loc.t("ui.battle.report.ok_btn"),_close_modal))

func _injury_text(hurt: Dictionary) -> String:
	var parts = []
	var legs = {"0":Loc.t("ui.injury.leg.front"),"1":Loc.t("ui.injury.leg.mid"),"2":Loc.t("ui.injury.leg.hind"),"3":Loc.t("ui.injury.leg.hind")}
	for key in hurt.get("legs",[]): parts.append(Loc.t("ui.injury.side." + ("left" if str(key)[0]=="L" else "right"))+str(legs.get(str(key)[1],Loc.t("ui.injury.leg.any"))))
	for key in hurt.get("wings",[]): parts.append(Loc.t("ui.injury.side." + ("left" if str(key)=="L" else "right"))+Loc.t("ui.injury.wing"))
	for key in hurt.get("jaws",[]): parts.append(Loc.t("ui.injury.side." + ("left" if str(key)=="L" else "right"))+Loc.t("ui.injury.jaw"))
	return Loc.t("ui.injury.broken", {"parts": "、".join(parts)})

func set_battle_speed(speed: int) -> void:
	var before = battle_speed
	battle_speed = clampi(speed,1,3)
	if battle_speed!=before: _save_setting("battle","speed",battle_speed) # 记住玩家上次选的倍速（2026-11-12 用户：斗虫拉长了，嫌长的自己加速）
	if battle_canvas != null: battle_canvas.time_scale = battle_rate()
	if battle_canvas is BattleShow: battle_canvas.speed_level = battle_speed
	for i in battle_speed_buttons.size():
		if is_instance_valid(battle_speed_buttons[i]): battle_speed_buttons[i].modulate = Color(1,1,1) if i+1==battle_speed else Color(.6,.6,.6)

## 对战流程（用户 2026-11-09 确认）：开一场比赛→开局抽签定先后手→派虫（一次派一只、后派的看得到先派的、暗中选打法）
## →开打前（引草提斗志）→斗盆（引草翻身回气、换一次打法、收虫）→一对打完赢的留台不回血、输的后派，直到一方派完或输光。
## 全程在新斗虫画面里操作（2026-11-10 接入），这里只把按钮转成会话命令。
var match_active := false
var match_auto_set := false
var last_pair_text := ""
func start_match(mode: String, target: String = "", wager_id: String = "") -> void:
	_close_modal()
	var args = {"mode":mode}
	if mode=="trainer": args["trainer_id"] = target
	if mode=="duel": args["npc_id"] = target
	if mode in ["dojo","dojo_wager","dojo_winback"]: args["rank"] = int(target)
	if mode=="trial": args["trainer_id"] = target
	if mode=="dojo_wager": args["wager_id"] = wager_id
	if mode=="challenge":
		args["challenge"] = target.get_slice(":",0); args["rank"] = int(target.get_slice(":",1))
	if mode=="spar": args["archetype"] = target
	if wager_id!="" and mode=="trainer": args["wager_id"] = wager_id
	var result = _command("match_start",args)
	if not result.get("ok",false): return
	match_active = true; last_pair_text = ""
	# 场地：练习赛在家里；训练师、斗虫馆段位赛、赌虫、赢回、限定挑战、陪练、擂台赛在斗虫馆；
	# 斗虫大会在节日赛台；试炼斗虫台在试炼之窟；村民切磋在当时所在地点的地面。
	if mode=="trainer": battle_venue = ["festival",""] if Config.TRAINERS.get(target,{}).get("festival",false) else ["hall",""]
	elif mode=="duel": battle_venue = ["spar",_spar_ground()]
	elif mode=="cup": battle_venue = ["festival",""]
	elif mode=="trial": battle_venue = ["trial",""]
	elif mode in ["dojo","dojo_wager","dojo_winback"]: battle_venue = [BattleVenue.tower_kind(int(target)),""] # 斗虫塔按层换场地
	elif mode in ["challenge","spar","arena"]: battle_venue = ["hall",""]
	else: battle_venue = ["practice",""]
	var view = session.match_view()
	var platform: Dictionary = result.get("result",{}).get("trial",{})
	battle_music_tier = "final" if mode=="cup" and int(result.get("result",{}).get("cup",{}).get("round",0))>=2 else ("boss" if int(platform.get("floor",0))>=80 else "")
	if not platform.is_empty(): tell(Loc.t("ui.battle.platform_start", {"floor": int(platform.floor), "name": str(platform.name), "rule": str(platform.rule)}))
	elif view.get("blind",false): tell(Loc.t("ui.battle.blind_start"))
	_show_dispatch()
	if battle_canvas is BattleShow: battle_canvas.announce_first(int(view.get("first",0)),view.get("blind",false))

func _insect_entry(uid: String) -> Dictionary:
	for bug in state.get("insects",[]):
		if str(bug.id)==uid: return bug
	return {}

func _trained_styles(bug: Dictionary) -> Array:
	var out = []
	var trained: Dictionary = bug.get("training",{})
	for style in trained: out.append({"id":str(style),"name":BattleText.playstyle(style),"level":int(trained[style])})
	return out

func _show_dispatch() -> void:
	var view = session.match_view()
	if view.is_empty():
		match_active = false
		if is_instance_valid(battle_overlay): _close_battle()
		return
	if view.phase=="ready":
		_dispatch("","") # 赢的留在台上、对方已经派上来：直接进开打前
		return
	_ensure_battle_show()
	battle_id = "match"; battle_skip = false; battle_pair_done = false
	battle_canvas.match_mode = true
	battle_canvas.show_dispatch(_dispatch_info(view))

## 派虫画面的内容：台上的虫（对方没派只说还剩几只）、能派的虫和它们练过的打法。
func _dispatch_info(view: Dictionary) -> Dictionary:
	var stage = []
	for s in 2:
		var e: Dictionary = view.stage[s]
		if e.is_empty(): stage.append({}); continue
		var nm = str(_insect_entry(str(e.id)).get("name","")) if s==0 else str(session.InsectLife.metadata(str(e.species)).get("name",""))
		var lv = int(_insect_entry(str(e.id)).get("level",0)) if s==0 else int(session.match_info.get("levels",{}).get(str(e.id),0))
		stage.append({"id":str(e.id),"name":nm,"nick":str(_insect_entry(str(e.id)).get("nickname","")) if s==0 else "","rig":_battle_rig(nm,str(e.id)),"family":_bug_family(nm),"level":lv,"badges":_bug_badges(nm,_insect_entry(str(e.id)) if s==0 else {}),"hp":float(e.hp_ratio),"element":str(e.element),"size":float(e.size),"label":Loc.t("ui.battle.stage_label", {"size": InsectBadges.size_name(float(e.size)), "elem": Loc.insect_element(e.element)})})
	var cards = []
	for uid in view.available:
		var bug = _insect_entry(str(uid))
		cards.append({"id":str(uid),"name":str(bug.get("name","")),"nick":str(bug.get("nickname","")),"level":int(bug.get("level",1)),"hp":float(view.get("hp",{}).get(str(uid),1.0)),"injured":not bug.get("injuries",{}).is_empty(),"styles":_trained_styles(bug),
			"rig":_battle_rig(str(bug.get("name","")),str(uid)),"family":_bug_family(str(bug.get("name",""))),"element":str(bug.get("element","")),
			"size":GameConfig.insect_size(str(bug.get("name",""))),"badges":_bug_badges(str(bug.get("name","")),bug)})
	var caption = Loc.t("ui.battle.dispatch.blind" if view.get("blind",false) else ("ui.battle.dispatch.counter" if not view.stage[1].is_empty() else "ui.battle.dispatch.first"))
	return {"caption":caption,"left":view.left,"stage":stage,"cards":cards,"last":last_pair_text}

## 状态栏、虫卡上的类别小章：按虫名查 16 类（和会话给对局里的虫定类别是同一张表）。
func _bug_family(insect_name: String) -> String:
	return str(load("res://runtime/battle_families.gd").of(insect_name.replace("（异色）","")))

## 状态栏、虫卡上的标记：远古、传说读虫种资料；融合、异色、蛊王、精养读虫箱里这只虫（对方的虫只有虫种那两样）。
func _bug_badges(insect_name: String, bug: Dictionary = {}) -> Array:
	var kind_id = str(load("res://runtime/insect_ecology_catalog.gd").species_id(insect_name))
	var meta: Dictionary = session.InsectLife.metadata(kind_id) if session != null and kind_id != "" else {}
	if meta.is_empty(): return []
	var info: Dictionary = bug.duplicate()
	info["ancient"] = meta.get("ancient",false); info["legendary"] = meta.get("legendary",false)
	return InsectBadges.of(info)

## 斗虫画面里键盘、手柄的选择（2026-11-16）：抽签和过场按一下跳过；派虫时左右选虫、下到打法、确认派上台；开打前确认开打。
## 互动键、用工具键、回车、空格都算确认；方向键和移动键都算方向。用掉了返回 true，没用掉的照原来的处理（倍速、跳过、认输）。
func _battle_nav(action: String, key: int = 0) -> bool:
	if battle_id.is_empty() or is_instance_valid(modal) or not (battle_canvas is BattleShow): return false
	var act = action
	if action in ["interact","use_tool"] or key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: act = "confirm"
	elif key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]: act = {KEY_LEFT:"move_left",KEY_RIGHT:"move_right",KEY_UP:"move_up",KEY_DOWN:"move_down"}[key]
	return battle_canvas.nav(act)

## 赌虫保护（用户 2026-11-09）：带标记或异色的虫押上前要再确认一次。
func _confirm_wager(rank: int, bug: Dictionary) -> void:
	var start = start_match.bind("dojo_wager",str(rank),str(bug.id))
	if bug.get("shiny",false) or not bug.get("mark_names",[]).is_empty():
		_confirm(Loc.t("ui.battle.wager.title", {"bug": _bug_shown(bug)}),Loc.t("ui.battle.wager.desc", {"kind": Loc.t("ui.battle.wager.shiny" if bug.get("shiny",false) else "ui.battle.wager.marked")}),start,show_shop.bind("ahu_insect_shop"))
	else: start.call()

func _confirm_concede() -> void:
	_confirm(Loc.t("ui.battle.concede_title"),Loc.t("ui.battle.concede_desc"),_concede_match,_close_modal)

func _dispatch(uid: String, style: String) -> void:
	var args = {}
	if uid!="": args["insect_id"] = uid
	if style!="": args["tactic"] = style
	var result = _command("match_dispatch",args)
	if not result.get("ok",false): return
	if str(result.get("session_id",""))=="":
		_show_dispatch()
		return
	battle_id = str(result.session_id); match_auto_set = false; last_pair_text = ""
	var view = session.match_view()
	var mine = _insect_entry(str(view.stage[0].id))
	var rival_name = str(session.InsectLife.metadata(str(view.stage[1].species)).get("name",""))
	var levels = {str(view.stage[0].id):int(mine.get("level",0)),str(view.stage[1].id):int(session.match_info.get("levels",{}).get(str(view.stage[1].id),0))}
	_open_battle_view(str(view.stage[0].id),str(mine.get("name","")),mine.get("shiny",false),str(view.stage[1].id),rival_name,Loc.t("ui.activity.battle_name"),true,_trained_styles(mine),levels)

## 斗盆里的操作（画面上的按钮发来）：引草（开打前提斗志、翻倒时翻身、累了回气，每一对 2 次）、换打法（开打后一次）、收虫。
func _match_grass(kind: String) -> void:
	var r = session.match_grass(kind)
	if r.get("ok",false):
		if kind=="rally" and battle_canvas is BattleShow: battle_canvas.grass_shown(0,"rally") # 提斗志要到开打第一步才报事件，先放画面
	else: tell(Loc.t("ui.battle.grass." + str(r.get("error",""))) if str(r.get("error","")) in ["rally_before_start","not_flipped","not_tired","no_grass_left"] else Loc.t("ui.battle.grass.default"))

func _match_switch(style: String) -> void:
	var r = session.match_switch(style)
	if r.get("ok",false): tell(Loc.t("ui.battle.switch_ok", {"style": BattleText.playstyle(style)}))
	else: tell(Loc.t("ui.battle.switch_already" if str(r.get("error",""))=="already_switched" else "ui.battle.switch_err"))

func _match_withdraw() -> void:
	if session.match_withdraw().get("ok",false): tell(Loc.t("ui.battle.withdrew"))

func _concede_match() -> void:
	_close_modal()
	var had_battle = not battle_id.is_empty()
	var result = session.command("match_concede",{})
	if had_battle: _close_battle()
	match_active = false
	_sync_view()
	if result.get("ok",false):
		var lost = result.result.get("trainer",{}).get("lost_insect","")
		tell(Loc.t("ui.battle.conceded_stake" if str(lost)!="" else "ui.battle.conceded"))

func _abandon_battle() -> void:
	_close_modal()
	if battle_id=="replay":
		_close_battle(); replay_arena = null; watch_names = {}; watch_host = ""; watch_cup = -1
		return
	session.command("activity_discard",{"session_id":battle_id})
	_close_battle()
	_sync_view()
	tell(Loc.t("ui.battle.practice_ended"))

func _close_battle() -> void:
	battle_id = ""
	battle_finishing = false; battle_pair_done = false; battle_finish_result = {}
	var audio = _audio()
	if audio != null and battle_music!="": audio.pop_music(battle_music)
	battle_music = ""
	if is_instance_valid(battle_overlay): battle_overlay.queue_free()
	battle_overlay = null
	battle_canvas = null
## 以前三个存档位和旧自动存档的文件（2026-11-08 起不再新写，照样能读）。
func _slot_path(index: int) -> String:
	return save_root+("autosave.json" if index==0 else "manual_%d.json" % index)

## 新开一局用的存档文件：farm_1.json、farm_2.json……取第一个还没有的号（第一次睡觉才真正写出来）。
func _new_save_path() -> String:
	var guard = preload("res://runtime/save_guard.gd")
	var n = 1
	var path: String = save_root+"farm_1.json"
	while FileAccess.file_exists(path) or guard.has_recovery_files(path):
		n += 1
		path = save_root+"farm_%d.json" % n
	return path

## 存档目录里的全部存档（新的 farm_N 和旧的存档位），最近存过的在前；每个带一句摘要。
func _save_list() -> Array:
	var guard = preload("res://runtime/save_guard.gd")
	var out = []
	var dir = DirAccess.open(save_root) if DirAccess.dir_exists_absolute(save_root) else null
	var files: Array[String] = []
	if dir!=null: files.assign(dir.get_files())
	var backup_root: String = save_root.path_join("backups")
	var backup_dir := DirAccess.open(backup_root) if DirAccess.dir_exists_absolute(backup_root) else null
	if backup_dir!=null:
		for stem in backup_dir.get_directories():
			var name := stem+".json"
			if name not in files and guard.has_recovery_files(save_root+name): files.append(name)
	if dir==null or (backup_dir==null and DirAccess.dir_exists_absolute(backup_root)):
		# 目录打不开（不存在，或 Windows 上全路径超过 260 字，DirAccess 列不出来但文件照样能读写）：按存档的文件名逐个查。
		var misses = 0
		var n = 1
		while misses<20:
			var name := "farm_%d.json" % n
			if name in files or FileAccess.file_exists(save_root+name) or guard.has_recovery_files(save_root+name):
				if name not in files: files.append(name)
				misses = 0
			else: misses += 1
			n += 1
		for name in ["manual_1.json","manual_2.json","manual_3.json","autosave.json"]:
			if name not in files and (FileAccess.file_exists(save_root+name) or guard.has_recovery_files(save_root+name)): files.append(name)
	for file in files:
		if not file.ends_with(".json") or not (file.begins_with("farm_") or file.begins_with("manual_") or file=="autosave.json"): continue
		var path = save_root+file
		var stamp := 0
		if FileAccess.file_exists(path): stamp = FileAccess.get_modified_time(path)
		else:
			for backup in session.save_recovery(path).backups: stamp = maxi(stamp,int(backup.saved_at))
		out.append({"path":path,"time":stamp,"summary":_save_summary(path)})
	out.sort_custom(func(a,b): return int(a.time)>int(b.time) if int(a.time)!=int(b.time) else str(a.path)<str(b.path))
	return out

## 一份存档的信息（只读文件，不动当前这局）：ok 读不读得出、人物名字男女农场名、第几年季节日子、钱、什么时候存的。
## 读档页的卡片和右页详情用（2026-11-12）。
func _save_info(path: String) -> Dictionary:
	var exists := FileAccess.file_exists(path)
	var stamp := FileAccess.get_modified_time(path) if exists else 0
	var t = Time.get_datetime_dict_from_unix_time(stamp+int(Time.get_time_zone_from_system().get("bias",0))*60)
	var info = {"path":path,"ok":false,"when":_save_time_text(stamp),"short_when":Loc.t("ui.save.short_date", {"month": int(t.month), "day": int(t.day)}),
		"name":"","gender":"male","farm":"","day":1,"year":1,"season":"spring","date":"","money":0}
	if not exists: return info
	var envelope = _parse_json_dict(FileAccess.get_file_as_string(path))
	var doc = _parse_json_dict(str(envelope.payload)) if envelope is Dictionary and envelope.get("payload") is String else null
	var saved_state = doc.get("state") if doc is Dictionary else null
	var domains = saved_state.get("domains") if saved_state is Dictionary else null
	var game = domains.get("game") if domains is Dictionary else null
	var clock = _parse_json_dict(game.clock) if game is Dictionary and game.get("clock") is String else null
	if not clock is Dictionary or not clock.get("state") is Dictionary: return info
	var day = int(clock.state.get("day",1))
	# 人物（2026-11-09）：名字、男女、农场名；旧存档没起名
	var person = session.clean_profile(game.get("profile",{}))
	info.merge({"ok":true,"name":str(person.name),"gender":str(person.gender),"farm":str(person.farm),"day":day,"year":int((day-1)/112)+1,
		"season":_season_of(day),"date":_calendar_date(day),"money":int(saved_state.get("money",0))},true)
	return info

## 一句摘要：第几年、季节和日子、身上的钱、什么时候存的。
func _save_summary(path: String) -> String:
	var info = _save_info(path)
	if not info.ok: return Loc.t("ui.save.corrupt", {"when": info.when})
	var who = Loc.t("ui.save.who", {"name": info.name, "gender": Loc.t("ui.save.gender." + ("female" if info.gender == "female" else "male"))}) if info.name != "" else Loc.t("ui.save.unnamed")
	if info.farm != "" or info.name != "": who += HeartEvents.farm_display(info.farm) + " · "
	return who + Loc.t("ui.save.summary_line", {"year": info.year, "date": info.date, "money": info.money, "when": info.when})

func _save_time_text(unix: int) -> String:
	var t = Time.get_datetime_dict_from_unix_time(unix+int(Time.get_time_zone_from_system().get("bias",0))*60)
	return Loc.t("ui.save.time_text", {"month": int(t.month), "day": int(t.day), "hour": "%02d" % int(t.hour), "min": "%02d" % int(t.minute)})

## 读取存档页（2026-11-12 用户通过第二版样张，见 start_book.gd）：左页一页四张存档卡、最后一张“＋”新的物语，多了翻页；右页选中那份的详情、继续、删除。
var _save_page := 0
func show_load_menu() -> void:
	StartBook.saves(self)

func request_load(path: String) -> void:
	if started: _confirm(Loc.t("ui.save.load_title"),Loc.t("ui.save.load_desc"),_loading_then.bind(_load_save.bind(path)),show_load_menu)
	else: _loading_then(_load_save.bind(path))

## 读出来以后，之后睡觉照旧存回这个文件。
func _enter_loaded_game(path: String) -> void:
	_records_after = []
	_close_fishing()
	started = true
	key_help_until = elapsed+KEY_HELP_SECONDS
	_gain_key = ""
	player.set_hero_gender(str(session.profile().get("gender","male")), _carry_look())
	_title_backdrop(false)
	current_save = path
	session.autosave_path = path
	insect_look_due = true  # 读档进游戏也算“进游戏”：没选过虫子画风就问一次（2026-11-12）
	selected_fertilizer = ""
	player.stop_action(); _hero_hit = Callable(); _hold_up_time = 0.0
	_close_modal()
	player.position = session.player_position
	overview = false
	_sync_view()
	_apply_area()
	_guide_load_record()

func _record_save_diagnostic(path: String, event: String, result: Dictionary, backup_path := "") -> void:
	var guard = preload("res://runtime/save_guard.gd")
	var rec: Dictionary = session.save_recovery(path)
	var entry := {
		"event": event,
		"status": str(rec.get("status", "")),
		"error": str(result.get("error", rec.get("error", ""))),
		"message": str(result.get("message", rec.get("message", ""))),
		"backups_found": rec.get("backups", []).size(),
	}
	if rec.has("version"): entry["file_version"] = rec.get("version")
	if backup_path != "": entry["backup_file"] = backup_path.get_file()
	if result.has("kept_damaged"): entry["kept_damaged"] = str(result.get("kept_damaged", "")).get_file()
	if result.has("replaced"): entry["replaced"] = bool(result.get("replaced", false))
	guard.record_diagnostic(path, entry)

func show_save_recovery(path: String, load_result: Dictionary = {}, record_diag := true) -> void:
	if record_diag: _record_save_diagnostic(path, "recovery_opened", load_result)
	StartBook.recovery(self, path, load_result)

func request_save_recovery(path: String, backup_path: String) -> void:
	var b_info := _save_info(backup_path)
	_confirm(Loc.t("ui.recovery.confirm_title"),
		Loc.t("ui.recovery.confirm_body", {"year": b_info.year, "date": b_info.date, "time": b_info.when}),
		_loading_then.bind(_perform_save_recovery.bind(path, backup_path)),
		show_save_recovery.bind(path, {}, false))

func _perform_save_recovery(path: String, backup_path: String) -> Dictionary:
	var b_info := _save_info(backup_path)
	var result: Dictionary = session.recover_save(path, backup_path)
	if result.get("ok", false):
		_record_save_diagnostic(path, "recovery_succeeded", result, backup_path)
		_enter_loaded_game(path)
		tell(Loc.t("ui.recovery.success", {"year": b_info.year, "date": b_info.date}))
		var reset_bugs: int = session.outdated_skill_count()
		if reset_bugs > 0: tell(Loc.t("battle.ui.skills_reset", {"n": reset_bugs}))
		# 床按比例尺加长（2026-11-21）：旧档里摆不下或挡路的床读档时收回背包，说一声（存档后就不再有）。
		var beds_back: int = session.returned_bed_count()
		if beds_back > 0: tell(Loc.t("ui.save.beds_returned", {"n": beds_back}))
	else:
		_record_save_diagnostic(path, "recovery_failed", result, backup_path)
		tell(Loc.t("ui.recovery.failed"))
		show_save_recovery(path, result, false)
	return result

func _load_save(path: String) -> Dictionary:
	var result = session.load_game(path)
	if result.get("ok",false):
		_enter_loaded_game(path)
		tell(Loc.t("ui.save.loaded"))
		# 招表重配后读旧存档：有虫的招按新招表换过，说一声（过夜存档后就不再提）。
		var reset_bugs: int = session.outdated_skill_count()
		if reset_bugs > 0: tell(Loc.t("battle.ui.skills_reset", {"n": reset_bugs}))
		# 床按比例尺加长（2026-11-21）：旧档里摆不下或挡路的床读档时收回背包，说一声（存档后就不再有）。
		var beds_back: int = session.returned_bed_count()
		if beds_back > 0: tell(Loc.t("ui.save.beds_returned", {"n": beds_back}))
	else:
		_record_save_diagnostic(path, "load_failed", result)
		var rec: Dictionary = session.save_recovery(path)
		if rec.get("status", "") == "unsupported":
			tell(str(rec.message))
			show_load_menu()
		else:
			tell(_error_text(result.get("error","load_failed")))
			show_save_recovery(path, result, false)
	return result

func _load_slot(index: int) -> Dictionary: return _load_save(_slot_path(index))

func request_delete_save(path: String) -> void:
	_confirm(Loc.t("ui.save.delete_title"),Loc.t("ui.save.delete_desc", {"summary": _save_summary(path)}),_delete_save.bind(path),show_load_menu)

func _delete_save(path: String) -> void:
	for file in [path,path+".tmp"]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	# 存档保护（M0-02）：这份存档的日结、迁移前备份一起删。
	preload("res://runtime/save_guard.gd").remove_backups(path)
	show_load_menu()
	tell(Loc.t("ui.save.deleted"))

## 回到标题画面：这局停在今天早上的存档，今天还没结算的进度不要了。
func request_title() -> void:
	_confirm(Loc.t("ui.game.title_confirm"),Loc.t("ui.game.unsaved_confirm_desc"),_return_to_title,show_menu.bind("exit"))

func _return_to_title() -> void:
	_records_after = []  # 上一个存档里还没弹出来的旧记不带走
	if not fishing_id.is_empty() and session.fishing_session!=null:
		var discarded = session.command("activity_discard",{"session_id":fishing_id})
		if not discarded.get("ok",false):
			tell(_error_text(discarded.get("error","failed")))
			return
	_close_fishing()
	_close_modal()
	for view in [story_view,festival_view]:
		if is_instance_valid(view): view.queue_free()
	started = false
	overview = false
	held_keys.clear()
	show_start_menu()

func request_quit() -> void:
	if started: _confirm(Loc.t("ui.game.quit_confirm"),Loc.t("ui.game.unsaved_confirm_desc"),_quit_game,show_menu.bind("exit"))
	else: _quit_game()

func _quit_game() -> void: get_tree().quit()

func _visible_world_rect() -> Rect2:
	var half_view = get_viewport_rect().size/(2.0*camera.zoom)
	return Rect2(camera.position-half_view,half_view*2.0).grow(20)

## Registered variant for this usage, or {} so the caller keeps its current picture.
func _art_visual(object_id: String, query: Dictionary) -> Dictionary:
	if not _art_loaded or object_id.is_empty(): return {}
	var visual = art.visual_cached(object_id,query)
	if visual.get("variant",{}).is_empty(): return {}
	return _cute_visual(visual) if InsectLook.cute() else visual

## 虫子可爱版（2026-11-12，docs/gameplay/虫子可爱版.md）：第三版虫子的图标、图鉴图、地图小图，画了可爱版的换成可爱版
## （assets/items/insect_v3_cute/ 里同名的文件，尺寸一样），还没画的照旧用写实版。按写实版的路径记住换成什么（没有就记空）。
var _cute_paths := {}
func _cute_visual(visual: Dictionary) -> Dictionary:
	var path := str(visual.variant.get("path",""))
	if not "/insect_v3/" in path: return visual
	if not _cute_paths.has(path):
		var cute := path.replace("/insect_v3/","/insect_v3_cute/")
		_cute_paths[path] = cute if ResourceLoader.exists(cute) else ""
	if str(_cute_paths[path])=="": return visual
	var out: Dictionary = visual.duplicate(true)
	out.variant.path = _cute_paths[path]
	# 贴图也要换（2026-11-12 修：原来只换了路径，图标、图鉴里拿 texture 的地方还是写实版）
	if out.get("texture") is Texture2D: out.texture = load(str(_cute_paths[path]))
	return out

## 换画风时（InsectLook.listen）：地图上的虫、打开着的虫箱和手账马上重画。
func _on_insect_look(_look: String) -> void:
	if not is_inside_tree(): return
	_sync_view()
	queue_redraw()
	if is_instance_valid(modal) and str(modal_kind)=="insects": show_insects()

func _art_id(kind: String, runtime_id: String) -> String:
	if not _art_loaded: return ""
	# 2026-11-09 新物品：物品表里有新图的（item:<key>）优先用新图，作物按收获物找阶段图。
	if kind in ["item","crop"] and session!=null:
		var fresh = str(session.item_content_id(runtime_id))
		if fresh.begins_with("item:"): return fresh
		# 2026-11-10 不在新物品表里的保留旧物品、斗虫器材和奖杯：补画了图的用补画的（item:~<编号>）。
		var legacy = Config.Catalog.legacy_art_id(runtime_id)
		if legacy != "": return legacy
	var id = str(art.registry.id_for_runtime(kind,runtime_id))
	# Items registered after the content registry was generated carry their identity in the economy metadata.
	if id.is_empty() and kind=="item" and session!=null: id = str(session.item_content_id(runtime_id))
	return id

func _art_id_by_name(name: String, category: String) -> String:
	# 2026-11-09 新虫：先按新物品表里的虫名找新图。
	if _art_loaded and category=="insect":
		var fresh = str(load("res://runtime/insect_ecology_catalog.gd").canonical_id(name))
		if fresh.begins_with("item:"): return fresh
	return art.registry.unique_id_by_name(name,category) if _art_loaded else ""

func _art_season() -> String:
	return str(state.get("season","spring"))

## Choppable oaks follow the season when a seasonal picture is registered; size and root point stay the same.
## 开局农场上的三种树换成野外能砍的树那套四季图（2026-11-14 用户：枫树跟橡树长得太像，分不清；原来是 10-29 的旧图、不分季节）：
## 橡树用麻栎、枫树用枫、松树用杉（新图里的“松”画得像阔叶树）。大小和野外同种树一样（按成熟可见高度定标）。
const FARM_TREE_ART = {"oak": "sawtooth_oak", "maple": "maple", "cedar": "cedar"}
func _wild_scale(art_name: String) -> float:
	var path := "res://assets/map_world/%s/wildtree_%s.png" % [_art_season(),art_name]
	if not ResourceLoader.exists(path): path = "res://assets/map_world/spring/wildtree_%s.png" % art_name
	return Ruler.tree_scale(load(path))

func _apply_farm_tree_art(prop) -> void:
	var path := "res://assets/map_world/%s/wildtree_%s.png" % [_art_season(), FARM_TREE_ART[prop.kind]]
	if not ResourceLoader.exists(path):
		if prop.kind == "oak": _apply_oak_art(prop)
		return
	var tex: Texture2D = load(path)
	var used := Ruler.bounds(tex)
	prop.scale = Vector2.ONE * Ruler.tree_scale(tex) * 4.0
	prop.texture = tex
	prop.anchor = Vector2(used.position.x + used.size.x / 2.0, used.end.y - 2) / 4.0
	prop.height = tex.get_height() / 4.0
	if prop.foliage != null:
		prop.foliage.texture = tex
		prop.foliage.position = tex.get_size() / 8.0 - prop.anchor
	prop.queue_redraw()

## 开局农场的树苗（总表 sapling：任何工具一下除掉，规则不变）就是野树的小苗（2026-11-15，原来是 10-29 的旧图 standard_v1/sapling）：
## 按格子挑一种野树（ClearMap.WILD_SPECIES 的顺序，不动生成农场的随机数），画它当季的 wildtree_<树种>_sapling.png，换季跟着换；
## 锚点底边正中往上一行（同图册和 art_variants 的登记），脚底在格子中心，随风轻摆同野外的小苗。找不到图时照旧画 sapling。
func _farm_sapling_species(tile: Vector2i) -> String:
	var kinds = Map.WILD_SPECIES.keys()
	return str(kinds[posmod(tile.x*7+tile.y*13,kinds.size())]) if not kinds.is_empty() else ""

## 杂物当季的图（素材表里的名字）：杂草、草丛秋冬换 DEBRIS_SEASON 那套；别的有“名字_季节”的就用（2026-11-15 美术画了小石头、树枝、
## 漂流木、贝壳、大树桩、焦木的冬天版 <名>_winter，倒木三种的夏秋冬版），没有就用原图。洞里不换季的图另外不传季节进来。
func _season_art_id(base: String, season := "") -> String:
	if season=="": season = _art_season()
	if season in ["autumn","winter"] and DEBRIS_SEASON.has(base) and catalog.assets.has(DEBRIS_SEASON[base] % season): return DEBRIS_SEASON[base] % season
	if season!="spring" and catalog.assets.has(base+"_"+season): return base+"_"+season
	return base

func _scale_small_prop(prop) -> void:
	var model := str(Ruler.TABLE.data.obstacle_models.get(str(prop.kind),""))
	match str(prop.kind):
		"rock","pebble","weeds","grass","tallgrass","pasture_grass","twig","driftwood": model = "small"
		"nook_chest": model = "nook_chest"
	if model != "" and prop.texture != null:
		var used := Ruler.bounds(prop.texture)
		prop.anchor = Vector2(used.position.x + used.size.x * 0.5,used.end.y - 1) / 4.0
		var extent := Vector2(used.size) / 4.0
		var target := Ruler.frame_tiles(model)
		var legacy: bool = prop.kind in ["rock","pebble","weeds","grass"]
		prop.scale = Vector2.ONE * (Ruler.fit(extent,target) if legacy else Ruler.fit_model(extent,target))

## 开局农场的杂物按季节换图，并重新量取该图的有效区域。
func _apply_farm_weed_art(prop) -> void:
	var base := str(prop.get_meta("base_art", prop.get_meta("asset_id", "")))
	prop.set_meta("base_art", base)
	var id := _season_art_id(base)
	if id == str(prop.get_meta("asset_id", "")) or not catalog.assets.has(id): return
	prop.texture = catalog.texture(id)
	prop.height = 0.0 if prop.texture==null else prop.texture.get_height()/4.0
	prop.anchor = catalog.anchor(id)
	prop.set_meta("asset_id", id)
	_scale_small_prop(prop)
	prop.queue_redraw()

## 开局农场的树桩、开局的树砍倒留的树桩：画这种树（橡、枫、杉）当季的树桩图，树根落在格子中心（同那棵树，_apply_farm_tree_art）。
func _farm_stump_species(tile: Vector2i) -> String:
	var kinds = FARM_TREE_ART.keys()
	return str(kinds[posmod(tile.x*5+tile.y*11,kinds.size())])

func _apply_farm_stump_art(prop) -> void:
	var species := str(prop.get_meta("stump_species","oak"))
	var path = _wild_stump_art(species)
	if path=="" or not ResourceLoader.exists(path) or prop.get_meta("stump_art","")==path: return
	var tex: Texture2D = load(path)
	prop.texture = tex
	prop.anchor = MapObject.root_of(tex)/4.0
	prop.height = tex.get_height()/4.0
	prop.scale = Vector2.ONE * _wild_scale(str(Map.WILD_SPECIES[species].art)) * 4.0
	prop.set_meta("stump_art",path)
	prop.queue_redraw()

func _apply_farm_sapling_art(prop) -> void:
	var species := str(prop.get_meta("sapling_species",""))
	var path = _wild_stage_art(species,"sapling")
	if path=="": return
	var tex: Texture2D = load(path)
	prop.texture = tex
	prop.anchor = Vector2(tex.get_width()/2.0,tex.get_height()-1.0)/4.0
	prop.height = tex.get_height()/4.0
	prop.scale = Vector2.ONE * _wild_scale(str(Map.WILD_SPECIES[species].art)) * 4.0
	prop.material = _stage_sway(float(WILD_STAGE_SWAY.sapling))
	prop.queue_redraw()

func _apply_oak_art(prop) -> void:
	var visual = _art_visual("scenery:oak",{"usage":"map","season":_art_season()})
	if visual.is_empty(): return
	prop.texture = visual.texture
	prop.anchor = visual.anchor_px/4.0
	prop.height = visual.texture.get_height()/4.0
	if prop.foliage!=null:
		prop.foliage.texture = visual.texture
		prop.foliage.position = visual.texture.get_size()/8.0-prop.anchor
	prop.queue_redraw()

func _icon_rect(visual: Dictionary) -> TextureRect:
	var icon = TextureRect.new()
	icon.texture = ContentSprite.icon_texture(visual)
	icon.custom_minimum_size = visual.display_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return icon

## tint：农场作物画布用颜色红通道告诉 crop_sway.gdshader 根在哪一行（那张画布不按颜色上色）；温室画布不摇，照常白色。
func _draw_crop(canvas: CanvasItem, pos: Vector2, crop: String, stage: String, tint: Color = Color.WHITE) -> void:
	var visual = _art_visual(_art_id("crop",crop),{"usage":"map","stage":stage,"season":_art_season()})
	if not visual.is_empty():
		# 美术标准 §24：根部立在耕地格正中（种子、小苗也在格子中间），长高了往上伸
		ContentSprite.draw_variant(canvas,pos+Vector2(8,10),visual,0.0,1.0,tint)
		return
	var id = catalog.crop_id(crop,stage)
	catalog.draw_native(canvas,id,pos+Vector2(8,10))

func _soil_neighbors(tile: Vector2i) -> int:
	var mask = 0
	var offsets = [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i(-1,-1),Vector2i(1,-1),Vector2i(1,1),Vector2i(-1,1)]
	for index in offsets.size():
		if plots.get(Map.plot_id(tile+offsets[index]),{}).get("cultivated",false): mask |= 1<<index
	return mask

func _draw() -> void:
	pass

## 作物按行索引；跳过空格，仍按原来先行后列的顺序叠画。
func _index_crops() -> void:
	_crop_rows.clear()
	for id in plots:
		var plot: Dictionary = plots[id]
		if not plot.get("cultivated",false): continue
		var tile = Map.tile_from_id(str(id))
		if tile.x<0: continue
		if not _crop_rows.has(tile.y): _crop_rows[tile.y] = []
		_crop_rows[tile.y].append([tile,plot])
	for row in _crop_rows.values(): row.sort_custom(func(a,b): return a[0].x<b[0].x)
	_crops_dirty = true

## 农场、温室以外的图上也画目标格的框（2026-11-15 操作手感清单第 15 条：原来森林砍树、野外敲石头没有框）。
## 一个框节点跟着换图挂进当前图块地图（墙身前面，压在地面上、树和房子下面），拿工具时画这一下真正打的那格，够不着画淡红。
var aim_target: Node2D
var _aim_key := []
func _update_aim_target() -> void:
	var map = tile_maps.get(area) if area!=World.FARM and area!="greenhouse" else null
	if map==null or not map.has_node("墙身"):
		if aim_target!=null: aim_target.visible = false
		return
	if aim_target==null:
		aim_target = Node2D.new()
		aim_target.name = "AimTarget"
		aim_target.draw.connect(_draw_aim_target)
	if aim_target.get_parent()!=map:
		if aim_target.get_parent()!=null: aim_target.get_parent().remove_child(aim_target)
		map.add_child(aim_target)
		map.move_child(aim_target,map.get_node("墙身").get_index())
	var shown = started and not overview and not is_instance_valid(modal) and _tile_frame_shown() and opening_village==null and (player==null or player.seat_pose=="")
	aim_target.visible = shown
	var key = [shown,_frame_tile(),_aim_ok(_frame_tile()),area]
	if key!=_aim_key:
		_aim_key = key
		aim_target.queue_redraw()

func _draw_aim_target() -> void:
	var t = _frame_tile()
	_draw_tile_frame(aim_target,t,_aim_ok(t))

## 农场、温室以外的图上这格能不能做：够不着不能；种子、肥料只能用在农场和温室的地里，野外一律淡红（2026-11-16 用户试玩）。
func _aim_ok(t: Vector2i) -> bool:
	return _within_reach(t) and not tool in [4,5]

## 目标格的框（2026-11-16 走查：原来 1 宽的青绿细线在草地上几乎看不见）：外圈深色 2 宽、内圈米白 1 宽，不能用时内圈淡红。
func _draw_tile_frame(canvas: Node2D, tile: Vector2i, ok: bool) -> void:
	var rect = Rect2(Vector2(tile)*TILE,Vector2(TILE,TILE)).grow(-1)
	canvas.draw_rect(rect,Color("294d52"),false,2)
	canvas.draw_rect(rect,Color("fff2cc") if ok else Color("ff9c8a"),false,1)

func _refresh_crop_canvas() -> void:
	if crop_canvas==null or camera==null: return
	var art_revision = [art.get_instance_id(),art.revision,art.registry.get_instance_id(),art.registry.revision]
	if art_revision!=_crop_art_revision:
		_crop_art_revision = art_revision
		_crops_dirty = true
	if area=="greenhouse" and greenhouse_canvas!=null:
		greenhouse_canvas.queue_redraw()
		var gtile = target_tile()
		var hold_machine = tool<0 and Config.machines().has(str(held_id))
		var gkey = [started,overview,is_instance_valid(modal),grid_enabled,gtile,player.position,_view_revision,_tile_frame_shown(),tool,held_id]
		if gkey!=_gh_target_key:
			_gh_target_key = gkey
			if hold_machine:
				var gplot = Map.machine_plot_id("greenhouse",gtile)
				_gh_target_allowed = gplot!="" and Map.greenhouse_placeable(gtile) and not plots.has(gplot) and _machine_at(gplot).is_empty() and _within_reach(gtile)
			else:
				_gh_target_allowed = Map.greenhouse_tile(gtile) and _within_reach(gtile)
			greenhouse_target.queue_redraw()
	_update_aim_target()
	if area!=World.FARM: return
	var bounds = _visible_tiles()
	if _crops_dirty or bounds!=_crop_bounds:
		_crop_bounds = bounds
		_crops_dirty = false
		crop_canvas.queue_redraw()
		if greenhouse_canvas!=null: greenhouse_canvas.queue_redraw()
	var tile = _frame_tile()
	var key = [started,overview,is_instance_valid(modal),grid_enabled,tile,player.position,_view_revision,area,_tile_frame_shown(),held_id]
	if key!=_crop_target_key:
		_crop_target_key = key
		if tool<0 and area==World.FARM and MapDefs.is_path_item(str(held_id)):
			_crop_target_allowed = _can_pave_tile(tile) and _within_reach(tile)
		else:
			_crop_target_allowed = (Map.cultivable(tile,cleared) or not Map.obstacle_at(tile,cleared).is_empty()) and _within_reach(tile)
		crop_target.queue_redraw()

func _draw_crops() -> void:
	if camera==null or area!=World.FARM: return
	last_visible_plot_count = 0
	var bounds = _visible_tiles()
	for y in range(bounds.position.y,bounds.end.y):
		for entry in _crop_rows.get(y,[]):
			var tile: Vector2i = entry[0]
			if tile.x<bounds.position.x: continue
			if tile.x>=bounds.end.x: break
			var plot: Dictionary = entry[1]
			if Map.greenhouse_tile(tile): continue
			last_visible_plot_count += 1
			if str(plot.get("crop","")).is_empty(): continue
			_draw_crop(crop_canvas,Vector2(tile)*TILE,str(plot.crop),"withered" if plot.get("withered",false) else str(plot.stage),Color(posmod(tile.y,8)/8.0,1,1,1))

func _draw_greenhouse_crops() -> void:
	if greenhouse_canvas==null or area!="greenhouse": return
	for y in range(Map.GREENHOUSE_TILES.position.y,Map.GREENHOUSE_TILES.end.y):
		for entry in _crop_rows.get(y,[]):
			var tile: Vector2i = entry[0]
			var plot: Dictionary = entry[1]
			if not Map.greenhouse_tile(tile) or str(plot.get("crop","")).is_empty(): continue
			_draw_crop(greenhouse_canvas,Vector2(tile)*TILE,str(plot.crop),"withered" if plot.get("withered",false) else str(plot.stage))

## 地上的目标格子框（用户 2026-11-12 照星露谷）：只有手里拿着要对着格子用的工具或东西（斧、镐、锄、水壶、种子、肥料、树苗、要摆的设备）
## 时才出；空手、拿着别的东西、鼠标停在物件或村民上时都不出。
func _tile_frame_shown() -> bool:
	if mouse_target and not _hover.is_empty(): return false
	if held_id==SICKLE: return false  # 镰刀照星露谷不画框、也不画割到的那一片，挥就是了（2026-11-16 用户）
	if tool>=0: return true
	var held = _held()
	if held==null: return false
	var id = str(held.get("id",""))
	return id.ends_with("_sapling") or Config.machines().has(id) or MapDefs.is_path_item(id)

func _draw_greenhouse_target() -> void:
	if area!="greenhouse" or not started or overview or is_instance_valid(modal) or grid_enabled or not _tile_frame_shown(): return
	_draw_tile_frame(greenhouse_target,target_tile(),_gh_target_allowed)

func _draw_crop_target() -> void:
	if area!=World.FARM or not started or overview or is_instance_valid(modal) or grid_enabled or not _tile_frame_shown(): return
	# 蓄力中：这一档会打到的格子淡淡铺一层，脚下一圈随蓄力走满（满一档换一次颜色）
	if _charging:
		var tier = _charge_tier()
		for t in Config.charge_tiles(target_tile(),_facing_step(),tier):
			crop_target.draw_rect(Rect2(Vector2(t)*TILE,Vector2(TILE,TILE)).grow(-1),Color(0.98,0.92,0.55,0.32))
			crop_target.draw_rect(Rect2(Vector2(t)*TILE,Vector2(TILE,TILE)),Color("e0b64a"),false,1)
		var top = Config.max_charge(player.charge_tool,int(state.get("tool_levels",{}).get(player.charge_tool,0)))
		var part = 1.0 if tier>=top else fposmod(_charge_time,Config.CHARGE_TIME)/Config.CHARGE_TIME
		var feet = player.position+Vector2(0,1)
		crop_target.draw_arc(feet,9.0,-PI*0.5,-PI*0.5+TAU*part,32,[Color("f6e7a1"),Color("f2c45a"),Color("ef9a3c"),Color("e8673a"),Color("c94f8a"),Color("7a63d0")][mini(tier,5)],1.5)
		return
	_draw_tile_frame(crop_target,_frame_tile(),_crop_target_allowed)

## 耕地写进农场图块版地图的耕地层（干、湿两种，显示由地图按格子拼），耕过的格上的草叶藏起来。
## 温室苗床（2026-11-09）写进温室室内的耕地层（格子坐标一样），农场上那几格不显示。
func _sync_soil() -> void:
	if tile_maps.has("greenhouse"): _sync_soil_in("greenhouse",true)
	if not tile_maps.has(World.FARM): return
	_sync_soil_in(World.FARM,false)
	_index_crops()

func _sync_soil_in(map_id: String, greenhouse_only: bool) -> void:
	var map: Node = tile_maps[map_id]
	var soil: TileMapLayer = map.get_node("耕地/耕地数据")
	var want = {}
	var changed = false
	for id in plots:
		var plot = plots[id]
		if not plot.get("cultivated",false): continue
		var tile = Map.tile_from_id(str(id))
		if tile.x>=0 and Map.greenhouse_tile(tile)==greenhouse_only: want[tile] = 1 if plot.get("watering_coverage",{}).get("covered_today",false) else 0
	for c in soil.get_used_cells():
		if not want.has(c):
			soil.erase_cell(c)
			changed = true
			map._cover_decals(c,false)
	for c in want:
		var coords = MapDefs.atlas_coords(want[c])
		if soil.get_cell_source_id(c)<0 or soil.get_cell_atlas_coords(c)!=coords:
			if soil.get_cell_source_id(c)<0: map._cover_decals(c,true)
			soil.set_cell(c,0,coords)
			changed = true
	if changed: map.mark_visual_dirty(["耕地"])

var _last_farm_floors := []
func _pave_here(tile: Vector2i, item_id: String) -> Dictionary:
	var res = _command("pave", {"plot_id": Map.plot_id(tile), "item_id": item_id})
	if res.get("ok", false):
		_snd("item_place")
	return res

func _has_paved_floor(tile: Vector2i) -> bool:
	if not tile_maps.has(World.FARM): return false
	var fl: TileMapLayer = tile_maps[World.FARM].get_node_or_null("玩家地砖/地砖数据")
	return fl != null and fl.get_cell_source_id(tile) >= 0

func _can_pave_tile(tile: Vector2i) -> bool:
	return session != null and session.can_pave_at(tile)

func _sync_floors() -> void:
	if not tile_maps.has(World.FARM) or session == null or session.ledger == null: return
	var res: Dictionary = session.tile_map_changes(World.FARM)
	var floors: Array = res.get("changes", {}).get("floors", []) if res.get("ok", false) else []
	if floors == _last_farm_floors: return
	_last_farm_floors = floors.duplicate(true)
	var map: Node = tile_maps[World.FARM]
	var fl: TileMapLayer = map.get_node("玩家地砖/地砖数据")
	var want := {}
	for e in floors:
		if e is Array and e.size() >= 3:
			var idx := MapDefs.find(MapDefs.FLOOR, str(e[2]))
			if idx >= 0: want[Vector2i(int(e[0]), int(e[1]))] = idx
	var changed := false
	for c in fl.get_used_cells():
		if not want.has(c):
			fl.erase_cell(c)
			map._cover_decals(c, false)
			changed = true
	for c in want:
		var coords := MapDefs.atlas_coords(want[c])
		if fl.get_cell_source_id(c) < 0 or fl.get_cell_atlas_coords(c) != coords:
			if fl.get_cell_source_id(c) < 0: map._cover_decals(c, true)
			fl.set_cell(c, 0, coords)
			changed = true
	if changed: map.mark_visual_dirty(["玩家地砖"])

func _panel(surface: CanvasItem, rect: Rect2) -> void:
	# 2026-11-12 界面重设计：状态栏里的小面板用新的小卡片（高清九宫格）；没有新图退回旧图。
	var card = UiSkin.hi("ur_card")
	if card!=null:
		surface.draw_style_box(card,rect.grow_individual(4,5,3,3))
		return
	if UiSkin.draw_panel(surface, rect.grow(2)): return
	surface.draw_rect(rect.grow(2),Color("34585a"))
	surface.draw_rect(rect,Color("98b8a4"))
	surface.draw_rect(rect.grow(-2),Color("f4ecd1"))

func _text(surface: CanvasItem, pos: Vector2, text: String, size: int = 10, color: Color = Color("294d52")) -> void:
	surface.draw_string(font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _buff_text() -> String:
	var buff=state.get("buff",{})
	if buff.is_empty(): return ""
	return Loc.t("ui.buff.remaining", {"name": _buff_name(str(buff.effect),float(buff.value)), "min": int(buff.remaining)})

## 增益的说法（顶栏的增益条、料理窗口共用）。
func _buff_name(effect: String, value: float) -> String:
	var names={"tool_stamina":Loc.t("ui.buff.tool_stamina",{"n":int(value)}),"pickaxe_power":Loc.t("ui.buff.pickaxe_power",{"n":int(value)}),"move_speed":Loc.t("ui.buff.move_speed",{"n":roundi(value*100)}),"fishing_tension":Loc.t("ui.buff.fishing_tension",{"n":roundi(value*100)}),"capture_rate":Loc.t("ui.buff.capture_rate",{"n":roundi(value*100)})}
	return str(names.get(effect,effect))

## 料理的效果（2026-11-11 农牧报告：料理窗口不写体力、增益、售价）：体力、增益几小时、出货价。row 是 GameConfig.DISHES 的一行。
func _dish_effect(row: Array) -> String:
	var parts = [Loc.t("ui.dish.stamina", {"n": int(row[3])})]
	if row[4] is Array and row[4].size()>=3: parts.append(Loc.t("ui.dish.buff_hours", {"name": _buff_name(str(row[4][0]),float(row[4][1])), "hours": int(row[4][2])/60}))
	var price = GameConfig.Economy.quote_price(str(row[0]),0,1)
	if price.get("ok",false): parts.append(Loc.t("ui.dish.sell_price", {"price": int(price.shipping_unit)}))
	return " · ".join(parts)

## 抛竿后到拉进小游戏前，画面上浮漂、鱼线到主角头顶“！”这一块（界面 640×360 坐标，四周留 12）；没在等咬钩是空矩形。
func _fishing_zone() -> Rect2:
	if not is_instance_valid(bobber) or not bobber.visible or player==null: return Rect2()
	var at = bobber.get_global_transform_with_canvas().origin
	var hero = player.get_global_transform_with_canvas().origin
	var zoom = get_global_transform_with_canvas().get_scale().y
	var zone = Rect2(at,Vector2.ZERO).expand(hero).expand(hero+Vector2(0,-44.0*zoom))
	return Rect2(zone.position.round(),zone.size.round()).grow(12)

## 底部提示栏放在哪：跟主角（进屋时人在最下面门口）或抛竿后浮漂、咬钩的“！”撞了就挪到上面（2026-11-11 玩家体验）。
func _message_bar() -> Rect2:
	var bar = Rect2(98,286,444,24)
	if bar.intersects(_fishing_zone()) or bar.intersects(_hero_zone()): bar = Rect2(98,62 if not _key_help_shown() else 86,400,24)
	return bar

## 主角在画面上占的一块（界面坐标，脚底往上一人高）；没开局是空矩形。
func _hero_zone() -> Rect2:
	if not started or player==null: return Rect2()
	var zoom = get_global_transform_with_canvas().get_scale().y
	var feet = player.get_global_transform_with_canvas().origin.round()
	return Rect2(feet-Vector2(10.0*zoom,32.0*zoom),Vector2(20.0*zoom,34.0*zoom))

## 顶上的按键说明条显示到 key_help_until（elapsed 秒）；开局、读档时设成 KEY_HELP_SECONDS 秒后，换键鼠/手柄再亮一半时间。
const KEY_HELP_SECONDS = 40.0
var key_help_until := 0.0
var _key_help_device := ""
func _key_help_shown() -> bool:
	return started and (bool(settings.get_value("key_help")) or elapsed<key_help_until)

## 三层独立比较依赖：移动只刷新附近提示，时间/背包提交不重画固定边框。
func _refresh_hud() -> void:
	if hud==null or player==null: return
	_show_tools(_tools_shown())
	var size = get_viewport_rect().size
	if binds.last_device!=_key_help_device:
		if _key_help_device!="": key_help_until = maxf(key_help_until,elapsed+KEY_HELP_SECONDS/2.0)
		_key_help_device = binds.last_device
	var static_key = [started,area,state.get("weather",""),grid_enabled,size,binds.revision,settings.get_value("color_mode"),_key_help_shown(),_key_help_shown() and _tools_shown()]  # 右上角那排按钮只在按键说明条显示时连带一行缩放说明，别的时候不用重画这一层
	if static_key!=_hud_static_key:
		_hud_static_key = static_key
		hud.queue_redraw()
	var values_key = [started,hotbar_row,hotbar_index,tool,selected_crop,selected_fertilizer,size,binds.revision,_key_help_shown(),
		art.get_instance_id(),art.revision,art.registry.get_instance_id(),art.registry.revision,_meter_pulse()]
	if _hud_dirty or values_key!=_hud_values_key:
		_hud_values_key = values_key
		hud_values.queue_redraw()
	# 鼠标命中以世界坐标为准；缩放、镜头移动也会改变同一屏幕像素指向的物体。
	var mouse_world = get_global_transform_with_canvas().affine_inverse()*mouse_screen_position if mouse_target else Vector2.ZERO
	var key = [message if message_time>0 else "",_message_bar() if message_time>0 else Rect2(),started,area,player.position,player.facing,fishing_id,
		mouse_target,mouse_world,overview,focused,is_instance_valid(modal),size,binds.revision,binds.last_device,cue_by_key,settings.get_value("show_cues")]
	if _hud_dirty or _hud_hint_dirty or key!=_hud_key:
		_hud_key = key
		hud_hint.queue_redraw()
		_sync_outline()  # 键盘、手柄时沿面前目标的轮廓描边（2026-11-12）
	_hud_dirty = false
	_hud_hint_dirty = false

## 附近能做什么（2026-11-12 主管定，界面重设计第九节第 3 条）：画面上不再在底部写一行字，改成目标头顶的小气泡——按键图标加动作图标，
## 对着耕地、障碍时另有一个小气泡写作物、还要几天、浇没浇（图标加数字）。_world_hint() 照旧拼出整句（测试、读屏用）。
func _world_hint() -> String:
	return str(_world_cue().text)

## {text 整句, act 动作编号, key 用哪个键, at 气泡指着哪（世界坐标，INF 是主角头顶）, plot 对着的耕地, obstacle 对着的障碍}
func _world_cue() -> Dictionary:
	var cue = {"text":"","act":"","key":"interact","at":Vector2.INF,"plot":{},"obstacle":{},"box":Rect2()}
	# 耕地、障碍只在农场（温室）上有：别的图同坐标的格子不算（2026-11-16 走查：杂货店里的提示句前面带着农场的“高草 0/1”）
	var on_farm = area==World.FARM or (area=="greenhouse" and Map.greenhouse_tile(target_tile()))
	var plot = plots.get(Map.plot_id(target_tile()),{}) if on_farm else {}
	if not plot.is_empty() and plot.get("cultivated",false):
		cue.text = _plot_hint(plot)
		cue.plot = plot
	var act = _world_act()
	if not act.is_empty():
		cue.text += str(act.text)
		cue.act = act.id
		cue.key = act.key
		cue.at = act.at
		cue.box = _act_box(str(act.id),act.at)
		if act.has("icon_item"): cue["icon_item"] = act.icon_item
	var obstacle = Map.obstacle_at(target_tile(),cleared) if area==World.FARM else ""
	if not obstacle.is_empty():
		var damage = int(state.get("obstacle_damage",{}).get(Map.plot_id(Map.obstacle_main(target_tile())),0))
		var durability = int(Map.OBSTACLES[obstacle].durability)
		var tools = _obstacle_tools(obstacle)
		var strikes = _obstacle_strikes(obstacle,damage)  # 2026-11-16 五级：按现在的工具等级写已敲几下 / 一共几下
		cue.text = "%s%s · %s" % [Map.OBSTACLES[obstacle].name," %d/%d" % strikes if int(strikes[1])>1 else "","、".join(tools.map(func(t): return _item_name(t)))]+cue.text
		cue.obstacle = {"id":obstacle,"damage":damage,"durability":durability,"tool":str(Map.OBSTACLES[obstacle].tool),"tools":tools}
	return cue

## 障碍按现在的工具等级 [已敲几下, 一共几下]（用户 2026-11-16 定五级，表里每级要敲几下；打不动的写 [0, 0]）。
func _obstacle_strikes(obstacle: String, damage: int) -> Array:
	var tool = str(Map.OBSTACLES[obstacle].tool)
	var level = int(state.get("tool_levels",{}).get(tool,0)) if tool in ["axe","pickaxe"] else 0
	return WorldObjects.hit_progress(Map.OBSTACLES[obstacle].get("hits",[1]),damage,level)

func _act(id: String, text: String, at: Vector2 = Vector2.INF, key: String = "interact") -> Dictionary:
	return {"id":id,"text":text,"at":at,"key":key}

## 村民头顶（脚底往上一人高）
func _npc_at(id: String) -> Vector2:
	for c in local_characters:
		if str(c.id)==id: return Vector2(c.position[0],c.position[1])+Vector2(0,-36)
	return Vector2.INF

func _world_act() -> Dictionary:
	if area=="temple_honden" and session.near_fusion_altar(): return _act("repair",Loc.t("ui.fusion.altar_prompt",{"key":binds.prompt("interact")}),Vector2(176,152))
	var site = _nearby_site()
	var npc = _nearby_npc()
	# 面前是没人坐的椅凳、长椅（互动键先判座位，context_action）：坐下。自己家里的床另有“睡觉”提示，不算。
	if player!=null and player.seat_pose=="" and not area in ["home",HOME_UPSTAIRS]:
		var seat = _seat_target()
		if not seat.is_empty() and str(seat.get("pose",""))!="lie" and session.who_sits(str(seat.id))=="":
			return _act("sit",Loc.t("ui.act.sit", {"key": binds.prompt("interact")}),(seat.pos as Vector2)+Vector2(0,-16),"interact")
	if not npc.is_empty():
		var give = _hand_gift(npc)
		var npc_act = _act("talk",Loc.t("ui.act.give_npc" if give!="" else "ui.act.talk_npc", {"key": binds.prompt("interact"), "item": _item_name(give), "name": str(_character(npc).get("name",""))}),_npc_at(npc),"interact")
		if give!="": npc_act["icon_item"] = give  # 气泡里画手上这件东西，一眼看出这一下是送出去
		return npc_act
	if not World.tile_door_at(area,player.position).is_empty(): return _act("enter",Loc.t("ui.act.enter", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	# 锁着的门（2026-11-14）：走近就出气泡，按互动键说为什么进不去
	if not World.tile_shut_door_at(area,player.position).is_empty(): return _act("door_locked","  %s %s" % [binds.prompt("interact"),Loc.t("world.door.locked_prompt")],Vector2.INF,"interact")
	if site=="shipping_bin": return _act("ship",Loc.t("ui.act.ship", {"key": binds.prompt("interact")}),_site_position(site)+Vector2(0,-14),"interact")
	if site.begins_with("tower_"): return _act("shop",Loc.t("ui.act.talk", {"key": binds.prompt("interact")}),_site_position(site)+Vector2(0,-14),"interact")
	if site!="": return _act("shop",Loc.t("ui.act.shop", {"key": binds.prompt("interact")}),_site_position(site)+Vector2(0,-14),"interact")
	if not _nearby_capture().is_empty(): return _act("capture",Loc.t("ui.act.capture", {"key": binds.prompt("interact")}),Map.capture_spot(_nearby_capture())+Vector2(0,-10),"interact")
	if not _nearby_forage().is_empty(): return _act("forage",Loc.t("ui.act.forage", {"key": binds.prompt("interact")}),Map.forage_spot(_nearby_forage())+Vector2(0,-10),"interact")
	if _nearby_nook_chest()!="": return _act("pickup",Loc.t("ui.act.open_chest", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	if _nearby_hand_debris()!="": return _act("pickup",Loc.t("ui.act.pickup", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	if not _nearby_wind().is_empty(): return _act("pickup",Loc.t("ui.act.pickup", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	if _near_order_board(): return _act("order",Loc.t("ui.act.order_board", {"key": binds.prompt("interact")}),Vector2(Map.ORDER_BOARD.position[0],Map.ORDER_BOARD.position[1])+Vector2(0,-62),"interact")
	if not _machine_target().is_empty() and FurnitureSwitch.saved(str(_machine_at(_machine_target()).get("device",""))): return _act("switch","  %s %s" % [binds.prompt("interact"),_switch_word("m:"+_machine_target(),str(_machine_at(_machine_target()).device))],_machine_center(_machine_target())+Vector2(0,-14),"interact")
	if not _machine_target().is_empty(): return _act("machine",Loc.t("ui.act.machine", {"key": binds.prompt("interact")}),_machine_center(_machine_target())+Vector2(0,-14),"interact")
	if not _nearby_orchard().is_empty(): return _act("orchard",Loc.t("ui.act.orchard", {"key": binds.prompt("interact")}),Map.orchard_center(_nearby_orchard())+Vector2(0,-24),"interact")
	if (area==World.FARM and not state.get("barn_old",false) and Map.near_pen(player.position)) or area in World.BARNS: return _act("pen",Loc.t("ui.act.pen", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	if area==Map.TEMPLE_SITE.area and Map.near_temple(player.position): return _act("repair",Loc.t("ui.act.repair_temple", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	if area==Map.OLD_MINE_SITE.area and Map.near_old_mine(player.position): return _act("mine",Loc.t("ui.act.enter_mine", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	if _tower_board_near(): return _act("read","  %s %s" % [binds.prompt("interact"),Loc.t("board.tower.prompt")],Vector2.INF,"interact")
	if _fortune_near(): return _act("fortune","  %s %s" % [binds.prompt("interact"),Loc.t("fortune.ui.prompt")],Vector2.INF,"interact")
	if MainStory.board_near(area,player.position)!="": return _act("read",Loc.t("ui.act.read_sign", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	if MainStory.lore_near(area,player.position)!="": return _act("look",Loc.t("ui.act.look", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	if _grandpa_dig_near()!="": return _act("dig",Loc.t("ui.act.dig_sketch", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	if World.boat_end(area,player.position)!="": return _act("boat",Loc.t("ui.act.boat", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	if area==World.FARM and Map.near_mailbox(player.position): return _act("mail",Loc.t("ui.act.mail", {"key": binds.prompt("interact")})+(Loc.t("ui.act.mail_unread", {"n": session.unread_letters()}) if session.unread_letters()>0 else ""),Map.farm_point("邮筒")+Vector2(0,-16),"interact")
	if area==World.FARM and (Map.near_pet_bed(player.position) or _facing_pet()): return _act("pet",Loc.t("ui.act.pet_care" if not state.get("livestock",{}).get("pet",{}).is_empty() else "ui.act.pet_bed", {"key": binds.prompt("interact")}),pet_node.position+Vector2(0,-16) if is_instance_valid(pet_node) and pet_node.visible else Map.farm_point("宠物窝")+Vector2(0,-12))
	if area==World.FARM and Map.near_home(player.position,cleared): return _act("home",Loc.t("ui.act.enter", {"key": binds.prompt("interact")}),Vector2.INF,"interact")
	if area==World.FARM and Map.near_well(player.position): return _act("well",Loc.t("ui.act.well", {"key": binds.prompt("interact"), "cur": _quantity("water"), "cap": int(state.get("water_capacity",20))}),Map.farm_point("水井")+Vector2(0,-20),"interact")
	if (area=="home" or area==HOME_UPSTAIRS) and not decor_hold.is_empty(): return _act("place",Loc.t("ui.act.decor_place", {"place_key": binds.prompt("interact"), "rot_a": binds.key_only("restore"), "rot_b": binds.key_only("hotbar_row"), "cancel": binds.key_only("menu")}),Vector2.INF,"interact")
	if area=="home" or area==HOME_UPSTAIRS: return _act("home_"+(_home_spot() if _home_spot()!="" else "decor"),"  %s " % binds.prompt("interact")+({"tv":Loc.t("ui.act.home.tv"),"stove":Loc.t("ui.act.home.stove"),"bed":Loc.t("ui.act.home.bed"),"shelf":Loc.t("ui.act.home.shelf"),"storage":Loc.t("ui.act.home.storage"),"workbench":Loc.t("ui.act.home.workbench"),"seed_bag":Loc.t("ui.act.home.seed_bag"),"drawer":Loc.t("ui.act.home.drawer"),"insect_box":Loc.t("ui.act.home.insect_box"),"altar":Loc.t("ui.act.home.altar")}.get(_home_spot(),_switch_word(home_switch_key,_switch_item(home_switch_key)) if _home_spot()=="switch" else Loc.t("ui.act.home.decor"))),Vector2.INF)
	if (area==World.FARM and Map.near_water(player.position,cleared)) or not World.fishing_site_near(area,player.position,player.facing,_cast_opened).is_empty(): return _act("fish",Loc.t("ui.act.fish_water", {"key": binds.prompt("use_tool")}),Vector2.INF,"use_tool")
	return {}

## 气泡里的动作图标（2026-11-12；ur_act_* 是主管照提示词 _d 组出的动作小图标，别的沿用现成图标）。
const CUE_ICONS = {"sit":"ur_act_sit","talk":"ur_stamp_talked","enter":"ur_act_door","door_locked":"ur_act_door","home":"ur_act_door","mine":"ur_act_door","ship":"ur_act_ship","shop":"ur_act_shop",
	"capture":"ur_ic_net","forage":"ur_ic_leaf","pickup":"ur_act_pickup","orchard":"ur_ic_leaf","order":"ur_act_order","machine":"ur_act_craft",
	"repair":"ur_act_craft","pen":"ur_act_pen","read":"ur_act_sign","fortune":"ur_act_sign","look":"ur_act_look","dig":"ur_act_look","boat":"ur_act_boat","mail":"ur_act_mail","pet":"ur_heart_full",
	"well":"ur_act_well","fish":"ur_act_fish","place":"ur_act_place","home_tv":"ur_act_tv","home_stove":"ur_act_cook","home_bed":"ur_act_bed",
	"home_shelf":"ur_act_shelf","home_storage":"ur_act_storage","home_workbench":"ur_act_craft","home_decor":"ur_act_decor","home_seed_bag":"ur_act_pickup","home_drawer":"ur_act_pickup","home_switch":"ur_switch_on","switch":"ur_switch_on"}

## 画气泡：目标头顶（没有目标就是主角头顶）一个按键图标加动作图标；对着耕地、障碍时那一格上面另一个。
func _draw_cues(cue: Dictionary) -> void:
	if cue.act!="":
		var parts = [{"key":str(cue.key)},{"tex":UiSkin.tex(str(CUE_ICONS.get(cue.act,"icon_settings")))}]
		# 对着村民、手上的东西这一下会送出去：气泡里画那件东西加一颗心（不写字）
		if cue.has("icon_item"): parts = [{"key":str(cue.key)},{"tex":Notebook.item_icon(self,str(cue.icon_item))},{"tex":UiSkin.tex("ur_heart_full")}]
		_draw_bubble(parts,cue.at if cue.at!=Vector2.INF else player.position+Vector2(0,-36))
	_draw_tile_info(target_tile())

## 这种障碍能用哪几样工具打（总表的 tools，同 ClearMap.tool_fits），最合适的排第一（2026-11-16 用户试玩：树苗原来只画一把锄头加“0/1”，
## 其实斧、镐、锄、镰都行）：杂草、高草镰刀先，别的斧、镐、锄、镰。
func _obstacle_tools(obstacle: String) -> Array:
	var tools: Array = Map.OBSTACLES.get(obstacle,{}).get("tools",[])
	var order = [SICKLE,"axe","pickaxe","hoe"] if obstacle in ["weeds","tallgrass"] else ["axe","pickaxe","hoe",SICKLE]
	return order.filter(func(t): return t in tools)

## 一格的信息小气泡：对着障碍写要哪件工具、打了几下；对着种了东西的田写作物、还要几天、浇没浇（图标加数字，不写字）。
func _draw_tile_info(tile: Vector2i) -> void:
	var spot = Map.tile_center(tile)+Vector2(0,-8)
	var obstacle = Map.obstacle_at(tile,cleared) if area==World.FARM else ""
	if not obstacle.is_empty():
		var damage = int(state.get("obstacle_damage",{}).get(Map.plot_id(Map.obstacle_main(tile)),0))
		var parts = []
		for t in _obstacle_tools(obstacle): parts.append({"tex":Notebook.item_icon(self,t)})
		var strikes = _obstacle_strikes(obstacle,damage)
		if int(strikes[1])>1: parts.append({"text":"%d/%d" % strikes})  # 一下就清掉的不写“0/1”
		_draw_bubble(parts,spot)
		return
	var plot: Dictionary = plots.get(Map.plot_id(tile),{}) if area==World.FARM or (area=="greenhouse" and Map.greenhouse_tile(tile)) else {}
	if plot.is_empty() or not plot.get("cultivated",false): return
	var crop = str(plot.get("crop",""))
	var watered = plot.get("watering_coverage",{}).get("covered_today",false)
	var parts = []
	if crop!="":
		parts.append({"tex":Notebook.item_icon(self,crop)})
		match str(plot.get("stage","")):
			"withered": parts.append({"tex":UiSkin.tex("ur_ic_leaf"),"dim":true})
			"harvest": parts.append({"tex":UiSkin.tex("ur_stamp_done")})
			_:
				parts.append({"tex":UiSkin.tex("ur_ic_time")})
				parts.append({"text":str(_plot_days_left(plot))})
	if crop=="" or not str(plot.get("stage","")) in ["withered","harvest"]: parts.append({"tex":UiSkin.tex("icon_water"),"dim":not watered})
	_draw_bubble(parts,spot)

## 目标的框（世界坐标，描亮边用）：按动作和气泡位置推回目标本身；不知道在哪的用主角面前那一格。
func _act_box(id: String, at: Vector2) -> Rect2:
	var front = Rect2(Vector2(target_tile())*TILE,Vector2(TILE,TILE))
	if at==Vector2.INF:
		match id:
			"home": return Rect2(Map.HOME_DOOR-Vector2(10,24),Vector2(20,28))
			"enter","door_locked":
				var under = Vector2i((player.position/TILE).floor())
				return Rect2(Vector2(under.x,under.y-1)*TILE,Vector2(TILE,TILE*2))
		return front
	match id:
		"talk": return Rect2(at+Vector2(-10,2),Vector2(20,36))
		"ship": return Rect2(at+Vector2(-14,-6),Vector2(28,26))
		"shop": return _counter_box(at+Vector2(0,14))
		"capture","forage": return Rect2(at+Vector2(-9,1),Vector2(18,18))
		"machine": return Rect2(at+Vector2(-8,2),Vector2(16,20))
		"orchard": return Rect2(at+Vector2(-16,-8),Vector2(32,40))
		"mail": return Rect2(at+Vector2(-9,-14),Vector2(18,34))
		"well": return Rect2(at+Vector2(-17,-20),Vector2(34,46))
		"pet": return Rect2(at+Vector2(-10,4),Vector2(20,18))
	return front

## 店的柜台：站的位置往上一块（柜台和后面的店主）
func _counter_box(stand: Vector2) -> Rect2:
	return Rect2(stand+Vector2(-26,-36),Vector2(52,30))

## 鼠标指着的世界坐标
func _mouse_world() -> Vector2:
	return get_global_transform_with_canvas().affine_inverse()*mouse_screen_position

## 悬停与右键共用 CursorHint.pick；固定 0.15 秒检查，不随鼠标事件频率重复计算。
const CursorHint = preload("res://ui/clear_farm/cursor_hint.gd")
const CURSOR_CHECK_SECONDS := 0.15
var _hover := {}
var _cursor_mouse_active := false
var _cursor_wait := 0.0
var _cursor_checks := 0
func _clear_hover() -> void:
	_hover = {}
	_cursor_wait = 0.0
	if _cursor_kind != "": _apply_cursor("")

func _update_hover(delta: float = 0.0) -> void:
	if not _cursor_mouse_active or binds.last_device=="pad" or not mouse_target or player==null or is_paused() or not fishing_id.is_empty() or not battle_id.is_empty() or player.action!="" or not decor_hold.is_empty() or is_instance_valid(investigate_view) or (is_instance_valid(tip_panel) and tip_panel.visible):
		_clear_hover()
		return
	if get_viewport().gui_get_hovered_control()!=null:
		_clear_hover()
		return
	_cursor_wait -= delta
	if _cursor_wait>0.0: return
	_cursor_wait = CURSOR_CHECK_SECONDS
	_cursor_checks += 1
	var found = _hover_at(_mouse_world())
	var kind = str(found.get("kind",""))
	if kind!=_cursor_kind: _apply_cursor(kind)
	_hover = found

func _hover_at(world: Vector2) -> Dictionary:
	return CursorHint.pick(self,world)

## 光标图：用 11-12 定的手账风钢笔笔尖（assets/ui/ur_cursor*.png），平时是笔尖，指到能互动的东西换带小图标的那张
## （2026-11-17 用户发现光标提示 11-12 就做过；Codex 重做时另画了占位，改回原来这套）。判断规则在 cursor_hint.gd。
## 提示图尺寸跟窗口高度走，720 高时笔尖 32 像素；尖端是点的位置。
## axe：指到能砍的野树（2026-11-23 用户：能砍的树和装饰树要一眼分得出）；ur_cursor_axe.png 还没画好时照旧用笔尖（UiSkin 没这张图返回空）。
const CURSOR_PIECES = {"":"ur_cursor","hand":"ur_cursor_pickup","talk":"ur_cursor_talk","gift":"ur_cursor_gift","inspect":"ur_cursor_object","axe":"ur_cursor_axe"}
var _cursors := {}
var _cursor_kind := ""
var _cursor_set := false
func _apply_cursor(kind: String) -> void:
	_cursor_kind = kind
	if DisplayServer.get_name()=="headless": return
	var high = float(get_window().size.y) if is_inside_tree() else 720.0
	var px = clampi(roundi(32.0*high/720.0),24,96)
	var key = "%s|%d" % [kind,px]
	if not _cursors.has(key): _cursors[key] = _cursor_image(kind,px)
	var made: Array = _cursors[key]
	if made.is_empty():
		if _cursor_set: Input.set_custom_mouse_cursor(null)
		_cursor_set = false
		return
	Input.set_custom_mouse_cursor(made[0],Input.CURSOR_ARROW,made[1])
	_cursor_set = true

## [贴图, 点的位置]；没有图返回空数组
func _cursor_image(kind: String, px: int) -> Array:
	var plain = UiSkin.tex("ur_cursor")
	var piece = UiSkin.tex(str(CURSOR_PIECES.get(kind,"ur_cursor")))
	if piece==null: piece = plain   # 这种提示图还没画（斧头）：用平时的笔尖
	if piece==null: piece = plain
	if piece==null or plain==null: return []
	var image: Image = piece.get_image()
	if image.is_compressed(): image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	# 笔尖尖端：左上那一块里不透明像素中 x+y 最小的那个
	var tip = Vector2i.ZERO
	var best = 1<<30
	var w = image.get_width()
	var h = image.get_height()
	for y in range(0,h/2,2):
		for x in range(0,w/2,2):
			if image.get_pixel(x,y).a>0.5 and x+y<best:
				best = x+y
				tip = Vector2i(x,y)
	var k = float(px)/float(plain.get_height())
	image.resize(maxi(1,roundi(w*k)),maxi(1,roundi(h*k)),Image.INTERPOLATE_LANCZOS)
	return [ImageTexture.create_from_image(image),(Vector2(tip)*k).round()]

## 沿目标自己的轮廓描细亮边（用户 2026-11-12：不能是长方形框）：地图摆设、宠物、村民都在它后面错开画几份同形状的浅色剪影
## （outline_ring.gd），露出来的一圈就是描边；村民的名字不描。找不到目标自己的图就不描。
const OutlineRing = preload("res://ui/components/outline_ring.gd")
var _outlined: CanvasItem = null
## 在刷新界面时跑（不在画的时候改别的节点）：只在附近提示要重画时（主角走动、转向、鼠标动、开关窗口）重算一次
func _sync_outline() -> void:
	var want = started and player!=null and not overview and fishing_id.is_empty() and not is_instance_valid(modal) and not settings.get_value("show_cues") and not (mouse_target and binds.last_device!="pad")
	if want:
		var cue = _world_cue()
		if cue.act!="" and _refresh_outline(cue): return
	_clear_outline()

func _refresh_outline(cue: Dictionary) -> bool:
	var node = _outline_node(cue)
	if node==null:
		_clear_outline()
		return false
	var pixel = 1.0/maxf(0.01,node.get_global_transform_with_canvas().get_scale().x)  # 一个屏幕像素合几个本地单位
	if node!=_outlined: _clear_outline()
	_outlined = node
	OutlineRing.attach(node,pixel*0.9)
	# 举着能送的东西对着村民：描边换成粉色（这一下是送出去），别的照旧米白
	OutlineRing.tint(node,Color(1.0,0.66,0.76,0.98) if cue.has("icon_item") else Color(1.0,0.97,0.82,0.95))
	return true

func _clear_outline() -> void:
	if _outlined==null: return
	if is_instance_valid(_outlined): OutlineRing.detach(_outlined)
	_outlined = null

## 面前那个能互动的东西自己的图：村民、宠物、捕虫点上的虫、采集点的野菜描它自己；设备、果树、水井、邮筒、店柜台、家门在地图摆设层里按它自己的位置找。
## 2026-11-12 用户：不能互动的花丛、石头被描了白边——原来不管右键是什么，都描“面前那一格”上的摆设（站在捕虫点、水边时把旁边的石头、绣球花描了）。
## 现在只描右键真正作用的那件：钓鱼、进屋、畜栏、木牌这些没有单独一件摆设的动作不描。
func _outline_node(cue: Dictionary) -> CanvasItem:
	match str(cue.act):
		"talk":
			var npc = npc_nodes.get(_nearby_npc())
			return npc if is_instance_valid(npc) else null
		"pet":
			if is_instance_valid(pet_node) and pet_node.visible and pet_node is Sprite2D: return pet_node
		"order":  # 广场委托告示板（2026-11-16）：描板子本身
			return order_board_sprite if is_instance_valid(order_board_sprite) else null
		"capture","forage":
			var marker = capture_nodes.get(_nearby_capture()) if str(cue.act)=="capture" else forage_nodes.get(_nearby_forage())
			return marker if is_instance_valid(marker) and marker.has_meta("outline_draw") else null
	var act := str(cue.act)
	var point := Vector2.INF
	if act.begins_with("home_") and act!="home_decor": point = Map.tile_center(target_tile())
	match act:
		"machine": point = _machine_center(_machine_target()) if not _machine_target().is_empty() else Vector2.INF
		"orchard": point = Map.orchard_center(_nearby_orchard()) if _nearby_orchard()!="" else Vector2.INF
		"well": point = Map.farm_point("水井")+Vector2(0,-8)
		"mail": point = Map.farm_point("邮筒")+Vector2(0,-8)
		"pet": point = Map.farm_point("宠物窝")
		"home": point = Map.HOME_DOOR+Vector2(0,-10)
		"ship","shop":
			var site = _nearby_site()
			if site!="": point = _site_position(site)+Vector2(0,-16 if site!="shipping_bin" else -6)
	return null if point==Vector2.INF else _map_object_at(point)

## 地图摆设层里盖住这一点的那件（盖住的有好几件时挑最小的，免得描了整栋房子）
## 按“图|点”记住找到的那件（2026-11-17 卡顿：键盘走路时每帧都要描边，原来每帧把整张图的摆设全扫一遍，农场上约 1.3 毫秒）。
## 地图摆设不挪；记住的那件没了、藏了、换了图就重找。（盖住的里面挑最小的：之后才显出来的更小一件要等记住的那件藏了才换过去，描边差别看不出来。）
var _map_object_memo := {}
func _map_object_at(point: Vector2) -> Sprite2D:
	var root = area_roots.get(area)
	if root==null or not is_instance_valid(root): return null
	var memo_key := "%s|%s|%d" % [area, point, root.get_instance_id()]
	var hit = _map_object_memo.get(memo_key)
	if hit!=null and is_instance_valid(hit) and hit.visible and hit.texture!=null and hit.get_parent()==root: return hit
	var best: Sprite2D = _map_object_scan(root, point)
	if _map_object_memo.size()>512: _map_object_memo.clear()
	if best!=null: _map_object_memo[memo_key] = best  # 没找到的不记（季节、装饰会让新的一件显出来）
	return best

func _map_object_scan(root: Node, point: Vector2) -> Sprite2D:
	var best: Sprite2D = null
	var best_area = INF
	for o in root.get_children():
		if not o is Sprite2D or not o.visible or o.texture==null or o.get_script()!=MapObject: continue
		var r = o.get_rect()
		var a = o.to_global(r.position)
		var b = o.to_global(r.end)
		var box = Rect2(Vector2(minf(a.x,b.x),minf(a.y,b.y)),(b-a).abs())
		if box.grow(2.0).has_point(point) and box.get_area()<best_area and box.get_area()<64.0*64.0:
			best = o
			best_area = box.get_area()
	return best

## 作物还要几天熟（每天都浇水算；再生作物按再生天数）
func _plot_days_left(plot: Dictionary) -> int:
	var info = _crop_info(str(plot.get("crop","")))
	var left = 0
	if plot.get("regrowing",false): left = int(info.get("regrow_days",0))-int(plot.get("regrow_progress",0))
	else: left = info.get("stage_days",[0,0,0]).reduce(func(a, x): return a+int(x),0)-int(plot.get("growth",0))
	return maxi(left,1)

## 操作以鼠标为主（用户 2026-11-12 定，照星露谷：查看互动右键、用工具左键）：气泡里的按键默认画鼠标，
## 用手柄时画手柄键；只有最近一次是用键盘的互动键、用工具键（X、C 这些）按的，才画键盘键帽。
var cue_by_key := false
## 气泡键帽上写的字：手柄只写键名（A、B……，不带“手柄”两个字，圆按钮放得下），键盘写键名。
func _cue_key(action: String) -> String:
	var on_pad: Array = binds.pad.get(action,[])
	if binds.last_device=="pad" and not on_pad.is_empty(): return binds.pad_name(str(on_pad[0]),binds.pad_family)
	return binds.key_only(action)
func _cue_mouse(action: String) -> bool:
	return action in ["interact","use_tool"] and binds.last_device!="pad" and not cue_by_key

## 鼠标左右键图（2026-11-15 换成钓鱼那套 hint_mouse_left / hint_mouse_right，原来程序画白圆角框 + 红色按下半边）：按图的宽高比放进 rect 正中。
func _draw_mouse(surface: CanvasItem, rect: Rect2, right: bool) -> void:
	var path = "res://assets/minigames/fishing/ui/hint_mouse_%s.png" % ("right" if right else "left")
	if not ResourceLoader.exists(path): return
	var tex: Texture2D = load(path)
	var k = minf(rect.size.x/tex.get_width(),rect.size.y/tex.get_height())
	var size = tex.get_size()*k
	surface.draw_texture_rect(tex,Rect2(rect.get_center()-size*0.5,size),false)

## 一个小气泡：parts 每项是 {key 键位} / {tex 图标, dim 变淡} / {text 数字}，横着排，尖角指着 at（世界坐标）。
func _draw_bubble(parts: Array, at: Vector2) -> void:
	var tip = get_global_transform_with_canvas()*at
	var widths = []
	var total = 0.0
	for part in parts:
		var w = 13.0
		if part.has("key"): w = 11.0 if _cue_mouse(str(part.key)) else maxf(13.0,font.get_string_size(_cue_key(str(part.key)),HORIZONTAL_ALIGNMENT_LEFT,-1,8).x+7.0)
		elif part.has("text"): w = font.get_string_size(str(part.text),HORIZONTAL_ALIGNMENT_LEFT,-1,9).x+1.0
		widths.append(w)
		total += w
	total += 2.0*maxi(0,parts.size()-1)
	var box = Rect2(tip.x-(total+14.0)/2.0,tip.y-28.0,total+14.0,28.0)
	box.position.x = clampf(box.position.x,2.0,638.0-box.size.x)
	box.position.y = clampf(box.position.y,2.0,330.0)
	var style = UiSkin.hi("ur_bubble")
	if style!=null: hud_hint.draw_style_box(style,box)
	else: _panel(hud_hint,box.grow(-3))
	var x = box.position.x+7.0
	var y = box.position.y+4.0
	for i in parts.size():
		var part: Dictionary = parts[i]
		var w: float = widths[i]
		if part.has("key") and _cue_mouse(str(part.key)):
			_draw_mouse(hud_hint,Rect2(x,y-0.5,w,14.0),str(part.key)=="interact")
		elif part.has("key"):
			var cap = UiSkin.tex("ur_pad_button" if binds.last_device=="pad" else "ur_key" if w<=14.0 else "ur_key_wide")
			if cap!=null: hud_hint.draw_texture_rect(cap,Rect2(x,y,w,13.0),false)
			var label = _cue_key(str(part.key))
			hud_hint.draw_string(font,Vector2(x+(w-font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x)/2.0,y+9.5),label,HORIZONTAL_ALIGNMENT_LEFT,-1,8,HUD_INK)
		elif part.has("text"):
			_text(hud_hint,Vector2(x,y+10.5),str(part.text),9,HUD_INK)
		elif part.get("arrow_up",false):  # 要更好的工具：向上的小箭头（不写字）
			hud_hint.draw_colored_polygon(PackedVector2Array([Vector2(x+6.5,y+1.5),Vector2(x+12.0,y+7.0),Vector2(x+8.5,y+7.0),Vector2(x+8.5,y+12.0),Vector2(x+4.5,y+12.0),Vector2(x+4.5,y+7.0),Vector2(x+1.0,y+7.0)]),Color("d9822b"))
		elif part.get("tex")!=null:
			hud_hint.draw_texture_rect(part.tex,Rect2(x,y,13.0,13.0),false,Color(1,1,1,0.35) if part.get("dim",false) else Color.WHITE)
		x += w+2.0

func _draw_hud() -> void:
	_layout_hud()
	if started and state.get("weather","")=="fog" and not World.sheltered(area):  # 屋里、伏流洞不起雾（2026-11-11）
		# 档案 §1 fog hides the edges of the view; layered bands thicken towards the border.
		var shade = Color(0.88,0.90,0.88,0.075)
		for band in 16:
			var width = 6.0*(band+1)
			var vw = get_viewport_rect().size
			hud.draw_rect(Rect2(0,0,vw.x,width),shade)
			hud.draw_rect(Rect2(0,vw.y-width,vw.x,width),shade)
			hud.draw_rect(Rect2(0,width,width,vw.y-width*2),shade)
			hud.draw_rect(Rect2(vw.x-width,width,width,vw.y-width*2),shade)
	var area_title=Loc.content(World.area_name(area))
	# 2026-11-12 界面重设计：地名是一条小标签（两头小叶子），按字数收宽；右上角是状态卡。
	var title_text = area_title if started else Loc.t("ui.hud.no_game")
	_skin(hud,"ur_label",Rect2(5,6,clampf(font.get_string_size(title_text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+48.0,96.0,236.0),26))
	_text(hud,Vector2(29,24),title_text,12,HUD_INK)
	_draw_status_card()
	# 按键说明条和缩放说明（2026-11-11 玩家体验）：原来一直挂在顶上占地方，改成开局、读档、换键鼠/手柄后显示一会儿，
	# 设置“提示与帮助”里能改成常驻；完整键位在设置页左边“当前按键”。
	if _key_help_shown():
		if _tools_shown():
			hud.draw_rect(Rect2(436+_hud_dx,147,198,16),Color(0.10,0.24,0.26,0.8))
			_text(hud,Vector2(440+_hud_dx,159),Loc.t("ui.hud.zoom_help",{"reset_key":binds.key_only("zoom_reset")}),10,Color("fff2cc"))
		_skin(hud,"ur_label",Rect2(4,33,431,23))  # 2026-11-12 界面重设计：纸条，不再是深色底
		_text(hud,Vector2(25,48),Loc.t("ui.hud.controls",{"move_keys":binds.prompt("move_up"),"look_keys":binds.prompt("interact"),"menu_key":binds.key_only("menu"),"journal_key":binds.key_only("journal"),"map_key":binds.key_only("map"),"walk_key":binds.key_only("walk")}),10,HUD_INK)
	if grid_enabled:
		hud.draw_rect(Rect2(6,56,427,19),Color(0.10,0.24,0.26,0.9))
		# 网格颜色跟着色弱设置换（2026-11-09），“不行”的格子另画叉
		_text(hud,Vector2(10,69),Loc.t("ui.hud.grid_good",{"color":settings.good_word()}),10,settings.good_color().lightened(0.45))
		_text(hud,Vector2(93,69),Loc.t("ui.hud.grid_bad",{"color":settings.bad_word(),"mark":Loc.t("ui.hud.grid_mark") if settings.marks_bad() else ""}),10,settings.bad_color().lightened(0.45))
		_text(hud,Vector2(212 if settings.marks_bad() else 176,69),Loc.t("ui.hud.grid_note",{"grid_key":binds.key_only("grid")}),10,Color("fff2cc"))
	# 快捷栏的皮带（2026-11-12 界面重设计）：不再垫一整条深色底；“怎么用”只在开局、换键鼠 / 手柄时写一会儿（同顶部按键说明）。
	_skin(hud,"ur_hotbar",_hotbar_band())
	if _key_help_shown(): _text_backed(hud,Vector2(10,334+_hud_dy),Loc.t("ui.hud.use",{"use_keys":binds.prompt("use_tool")}),10)

const STATUS_CARD = Rect2(450,6,184,62)    # 右上角状态卡（界面坐标；2026-11-16 加宽，条旁要写数值）；画的时候用 _status_card() 加上右移
const HOTBAR_BAND = Rect2(112,319,416,38)  # 底部快捷栏的皮带；画的时候用 _hotbar_band() 加上居中、贴底
func _status_card() -> Rect2: return Rect2(STATUS_CARD.position+Vector2(_hud_dx,0),STATUS_CARD.size)
func _hotbar_band() -> Rect2: return Rect2(HOTBAR_BAND.position+Vector2(_hud_dx*0.5,_hud_dy),HOTBAR_BAND.size)
const HUD_INK = Color("3b3326")
var _status_style: StyleBox

## 状态卡的底（2026-11-12 界面重设计）：左边留着圆洞放日晷，右边写日期、时间、钱。贴图按卡片的高缩，只横着拉右半边，圆洞不变形。
func _draw_status_card() -> void:
	var sheet = UiSkin.tex("ur_status")
	if sheet==null:
		_panel(hud,_status_card().grow(-3))
		return
	if _status_style==null:
		_status_style = UiSkin.HiStyle.new()
		_status_style.texture = sheet
		_status_style.margins = [300,60,60,60]
		_status_style.texels = sheet.get_height()/STATUS_CARD.size.y
	hud.draw_style_box(_status_style,_status_card())

## 水壶格子底边的一条细蓝条：剩多少水（2026-11-16 用户定：水量不放右上面板，挂在快捷栏水壶上；水壶在哪格跟哪格，没水壶就没有）。
## 画在图标下面、格子内沿上（不挡图标）；不到两成五变红橙。
func _water_strip(rect: Rect2) -> void:
	var full = float(state.get("water_capacity",20))
	var part = clampf(float(_quantity("water"))/maxf(1.0,full),0.0,1.0)
	var groove = Rect2(rect.position+Vector2(4,25.5),Vector2(rect.size.x-8.0,3))
	hud_values.draw_rect(groove.grow(0.5),Color(0.24,0.18,0.12,0.75))
	hud_values.draw_rect(groove,Color("d8c7a0"))
	if part>0.0: hud_values.draw_rect(Rect2(groove.position,Vector2(maxf(1.0,groove.size.x*part),groove.size.y)),Color("e0603c") if part<METER_LOW else Color("4fa3d9"))

## 快捷栏第 index 格的位置；选中的那格抬高 3 像素。
## 竿上装着东西（2026-11-12）：右下角画挂着的饵的小图标和剩几个，装了浮漂钓具、竿饰在左下角各一个小点。
func _draw_rod_badge(rect: Rect2, id: String) -> void:
	var on: Dictionary = state.get("fishing_gear",{}).get("rods",{}).get(id,{})
	if on.has("bait"):
		var visual = _art_visual(_art_id("item",str(on.bait.id)),{"usage":"icon"})
		var texture = ContentSprite.icon_texture(visual) if not visual.is_empty() else null
		if texture!=null: hud_values.draw_texture_rect(texture,Rect2(rect.end-Vector2(14,15),Vector2(11,11)),false)
		var left = str(int(on.bait.count))
		_text_lit(hud_values,rect.end-Vector2(font.get_string_size(left,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x+2.0,2.0),left,8)
	var dots = 0
	for slot in ["tackle","charm"]:
		if on.has(slot):
			hud_values.draw_circle(rect.position+Vector2(5.0+dots*5.0,rect.size.y-4.0),1.8,Color("3f6f8a") if slot=="tackle" else Color("c8453a"))
			dots += 1

func _hotbar_slot(index: int) -> Rect2:
	return Rect2(125.5+_hud_dx*0.5+index*32.6,323.0+_hud_dy-(3.0 if index==hotbar_index else 0.0),30,30)

## 带深色描边的浅色字：直接写在游戏画面上（没有底板）也看得清。
## 地图上直接写的小字底下垫一条半透明深色底（2026-11-15 界面检查 UI-37：亮草地上看不清）。
func _text_backed(surface: CanvasItem, pos: Vector2, text: String, size: int = 10) -> void:
	var w = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	surface.draw_rect(Rect2(pos+Vector2(-4,-size-1),Vector2(w+8,size+6)),Color(0.12,0.09,0.06,0.42))
	_text_lit(surface,pos,text,size)

func _text_lit(surface: CanvasItem, pos: Vector2, text: String, size: int = 10, color: Color = Color("fff8e6")) -> void:
	surface.draw_string_outline(font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,3,Color(0.17,0.13,0.09,0.9))
	surface.draw_string(font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

## 用新皮肤的高清九宫格画一块底板；没有图退回旧纸面板。
func _skin(surface: CanvasItem, skin_name: String, rect: Rect2) -> void:
	var style = UiSkin.hi(skin_name)
	if style!=null: surface.draw_style_box(style,rect)
	else: _panel(surface,rect.grow(-3))

## 状态卡下沿的体力条（2026-11-16 用户看样张定：面板上只留体力，水量挪到快捷栏水壶格子上）：左边饭团图标，手账风的描边底槽（ur_meter_frame，缺图时画），
## 条占满右边可用宽度，“现在/上限”照斗虫血条写在条里面（浅色字加深描边，条短时也看得清）。不到两成五条变红橙、轻轻一明一暗（设置“减少动态效果”时不闪，只变色）。
const METER_LOW := 0.25
func _meter(surface: CanvasItem, at: Vector2, width: float, height: float, words: String, value: float, full: float, color: Color, icon_name: String) -> void:
	var icon = UiSkin.tex(icon_name)
	if icon!=null: surface.draw_texture_rect(icon,Rect2(at+Vector2(0,(height-11.0)/2.0),Vector2(11,11)),false)
	var part = clampf(value/maxf(1.0,full),0.0,1.0)
	var low = part<METER_LOW
	var frame = Rect2(at+Vector2(13,0),Vector2(maxf(20.0,width-13.0),height))
	var groove = frame.grow(-2)
	var style = UiSkin.hi("ur_meter_frame")
	if style!=null: surface.draw_style_box(style,frame)
	else:
		surface.draw_rect(Rect2(frame.position+Vector2(1,0),frame.size-Vector2(2,0)),Color("5e4630"))
		surface.draw_rect(Rect2(frame.position+Vector2(0,1),frame.size-Vector2(0,2)),Color("5e4630"))
		surface.draw_rect(frame.grow(-1),Color("f6ecd2"))
		surface.draw_rect(groove,Color("d8c7a0"))
		surface.draw_rect(Rect2(groove.position,Vector2(groove.size.x,1)),Color("b9a47c"))  # 槽上沿一道暗边，看着是凹下去的
	if part>0.0:
		var fill = Color("e0603c") if low else color
		if low and not UiMotion.reduced: fill.a = 0.6+0.4*(0.5+0.5*sin(elapsed*5.0))
		var bar = Rect2(groove.position,Vector2(maxf(1.0,groove.size.x*part),groove.size.y))
		surface.draw_rect(bar,fill)
		surface.draw_rect(Rect2(bar.position,Vector2(bar.size.x,1)),fill.lightened(0.35))  # 顶上一道亮边
	var words_w = font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x
	_text_lit(surface,Vector2(frame.get_center().x-words_w/2.0,frame.get_center().y+3.0),words,8,Color("ffd9cf") if low else Color("fff8e6"))

## 体力不到两成五：体力条要闪，值层每帧重画（减少动态效果时不闪，就不用）。
func _meter_pulse() -> int:
	if not started or UiMotion.reduced: return 0
	var low = float(state.get("stamina",0))<float(state.get("max_stamina",300))*METER_LOW
	return int(elapsed*20.0) if low else 0

func _draw_hud_values() -> void:
	var card = _status_card()
	var unit = card.size.y/308.0  # 状态卡贴图上一个像素合多少界面像素
	var text_x = card.position.x+300.0*unit+3.0
	if started:
		var minute = int(state.get("minute",360))
		var weather = str(state.get("weather","sun"))
		var weather_icon = UiSkin.tex("icon_weather_"+weather)
		var today = int(state.get("day",1))
		var day_line = (Loc.t("ui.hud.year_short", {"year": int((today-1)/112)+1}) if today>112 else "")+"%s %s" % [_calendar_date(today),_weekday_text(today)]
		if weather_icon==null: day_line += " "+(Loc.t("ui.weather." + weather) if WEATHER.has(weather) else "")
		# 日晷：表盘嵌在卡片左边的圆洞里。2026-11-16 主管转用户：原来外圈是四季色块，玩家以为指的是季节——
		# 改成一天一圈的天色盘（ur_day_dial：正上中午、左边清晨、右边傍晚、正下半夜），指针指着现在一天走到哪；季节只在日期那行用小图标。
		var hub = card.position+Vector2(138,167)*unit
		var dial = UiSkin.tex("ur_day_dial")
		var hand = UiSkin.tex("ur_dial_hand")
		if dial!=null:
			var r = 90.0*unit
			hud_values.draw_texture_rect(dial,Rect2(hub-Vector2(r,r),Vector2(r,r)*2.0),false)
			if hand!=null:
				var k = r*0.8/207.0  # 指针从圆钮到针尖 207 个贴图像素
				hud_values.draw_set_transform(hub,TAU*float(minute-720)/1440.0,Vector2(k,k))
				hud_values.draw_texture_rect(hand,Rect2(Vector2(-27.5,-208.0),hand.get_size()),false)
				hud_values.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
		# 排版（2026-11-16 用户看样张：第一行樱花、日期、太阳原来顶出了卡片的内框）：内容都收在内框里（内框上沿约 card.y+10、右沿约 card.end.x-5），
		# 日期一行放不下（别的语言、长日期）就逐级缩小字号，最小 7。
		var inner_right = card.end.x-9.0
		var season_icon = UiSkin.tex("ur_ic_"+_season_of(today))
		var top = card.position.y+12.0
		var line_x = text_x
		if season_icon!=null:
			hud_values.draw_texture_rect(season_icon,Rect2(text_x,top,11,11),false)
			line_x += 13
		var day_size = 10
		var day_room = inner_right-line_x-(15.0 if weather_icon!=null else 0.0)
		while day_size>7 and font.get_string_size(day_line,HORIZONTAL_ALIGNMENT_LEFT,-1,day_size).x>day_room: day_size -= 1
		_text(hud_values,Vector2(line_x,top+10.0),day_line,day_size,HUD_INK)
		if weather_icon!=null: hud_values.draw_texture_rect(weather_icon,Rect2(line_x+3+font.get_string_size(day_line,HORIZONTAL_ALIGNMENT_LEFT,-1,day_size).x,top-0.5,12,12),false)
		# 界面图标（assets/ui/icon_*.png）：金币、体力；图缺了照旧写字。
		var clock_text = _clock_text(minute)
		_text(hud_values,Vector2(text_x,card.position.y+35),clock_text,11,HUD_INK)
		var coin = UiSkin.tex("icon_coin")
		var coin_x = text_x+font.get_string_size(clock_text,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x+8.0
		if coin!=null: hud_values.draw_texture_rect(coin,Rect2(coin_x,card.position.y+25,11,11),false)
		_text(hud_values,Vector2(coin_x+(13 if coin!=null else 0),card.position.y+35),str(int(state.get("money",0)))+("" if coin!=null else " G"),11,HUD_INK)
		# 体力条一条，占满右边到内框（水量在快捷栏水壶格子上，见 _water_strip）。
		var stamina_most = float(state.get("max_stamina",300))
		_meter(hud_values,Vector2(text_x,card.position.y+39),inner_right-text_x,11.0,"%d/%d" % [int(state.get("stamina",0)),int(stamina_most)],float(state.get("stamina",0)),stamina_most,Color("e8a33c"),"icon_stamina")
	else: _text(hud_values,Vector2(text_x,card.position.y+34),Loc.t("ui.hud.waiting_start"),12,HUD_INK)
	var buff_text = _buff_text() if started else ""
	if not buff_text.is_empty():
		_panel(hud_values,Rect2(410,146,222,20))
		_text(hud_values,Vector2(419,160),buff_text,10,HUD_INK)
	# 快捷栏（2026-11-12 界面重设计）：12 格卡纸格子嵌在皮带上，选中的抬高并套朱红印章圈，数量写右下角。
	var row_slots = state.get("bag",{}).get("slots",[])
	var slot_style = UiSkin.hi("ur_slot")
	var ring = UiSkin.tex("ur_slot_selected")
	for index in 12:
		var rect = _hotbar_slot(index)
		var picked = index==hotbar_index
		# 收鱼落进这一格（2026-11-12）：格子鼓一下再回去，约 0.35 秒
		var bounce = 0.0
		if _slot_pop.has(index):
			var age = (Time.get_ticks_msec()-int(_slot_pop[index]))/1000.0
			if age>=0.35: _slot_pop.erase(index)
			else: bounce = sin(age/0.35*PI)
		if bounce>0.0: rect = rect.grow(bounce*2.5)
		if slot_style!=null: hud_values.draw_style_box(slot_style,rect)
		else: hud_values.draw_rect(rect,Color("ffe9a8") if picked else Color("f4ecd1"))
		if picked and ring!=null: hud_values.draw_texture_rect(ring,rect.grow_individual(2,2.5,2,3),false)
		var item = row_slots[hotbar_row*12+index] if hotbar_row*12+index<row_slots.size() else null
		if item!=null:
			var visual = _art_visual(_art_id("item",str(item.id)),{"usage":"icon"})
			var texture = ContentSprite.icon_texture(visual) if not visual.is_empty() else null
			if texture!=null: hud_values.draw_texture_rect(texture,Rect2(rect.position+Vector2(4,3),Vector2(22,22)),false)
			else: _text(hud_values,rect.position+Vector2(4,19),str(item.name).left(2),10,HUD_INK)
			_draw_rod_badge(rect,str(item.id))
			if str(item.id)=="watering_can": _water_strip(rect)
			if not item.tool and int(item.get("quality",0))>0:
				UiSkin.draw_quality(hud_values,Rect2(rect.position+Vector2(2,17),Vector2(10,10)),int(item.quality),settings.marks_bad(),font)
			if not item.tool and int(item.quantity)>1:
				var count = str(int(item.quantity))
				_text_lit(hud_values,rect.end-Vector2(font.get_string_size(count,HORIZONTAL_ALIGNMENT_LEFT,-1,8).x+3.0,3.0),count,8)
		_text(hud_values,rect.position+Vector2(3,9),(binds.key_only("slot_%d" % (index+1)) if not binds.keys.get("slot_%d" % (index+1),[]).is_empty() else "").left(2),7,Color("a39473"))
	# 背包只有一行时“换行”没用，只在按键说明那一会儿写；有两行以上一直写第几行。
	var rows = maxi(1,int(state.get("bag",{}).get("rows",1)))
	if rows>1 or _key_help_shown(): _text_backed(hud_values,Vector2(10,348+_hud_dy),Loc.t("ui.hud.row",{"row_key":binds.key_only("hotbar_row"),"row":hotbar_row+1,"rows":rows}),10)
	var held = _held()
	var held_at = Vector2(_hotbar_band().end.x+5.0,342+_hud_dy)
	if tool<0:
		_text_lit(hud_values,held_at,Loc.t("ui.hud.empty_hand") if held==null else (str(held.name) if bool(held.get("tool",false)) else "%s ×%d" % [held.name,int(held.quantity)]),10)  # 工具只写名字（镰刀、竹竿原来带“×1”，锄头不带）
	elif tool==5:
		var fertilizer=selected_fertilizer if not selected_fertilizer.is_empty() else _owned_fertilizer()
		var item=GameConfig.fertilizer_items().get(fertilizer,"")
		_text_lit(hud_values,held_at,"%s ×%d" % [_item_name(item) if item!="" else Loc.t("ui.tool.fertilizer"),_quantity(item)],10)
	elif tool==4:
		_text_lit(hud_values,held_at,Loc.t("ui.hud.seeds",{"crop":_crop_name(),"count":_quantity(selected_crop+"_seed")}),10)
	else:
		_text_lit(hud_values,held_at,Loc.t("ui.tool."+["axe","pickaxe","hoe","watering_can"][tool]),10)
	if started:
		# 档案 §1: red health bar at the bottom right, current / maximum.
		# 2026-11-12 界面重设计：平时不占地方，受了伤或累倒了才显示。
		var max_hp = maxf(1.0,float(state.get("max_hp",100)))
		var hp = clampf(float(state.get("hp",max_hp)),0.0,max_hp)
		if hp<max_hp or state.get("exhausted",false):
			# 一条小槽：心形图标、红条、剩多少（数字一直写，受伤时要看准数）
			var br = Vector2(_hud_dx,_hud_dy)  # 贴右下角
			_skin(hud_values,"ur_bar",Rect2(Vector2(544,293)+br,Vector2(90,17)))
			var heart = UiSkin.tex("icon_health")
			if heart!=null: hud_values.draw_texture_rect(heart,Rect2(Vector2(549,295)+br,Vector2(12,12)),false)
			var bar = Rect2(Vector2(564,299)+br,Vector2(44,5))
			hud_values.draw_rect(bar.grow(1),Color("8a7a5c"))
			hud_values.draw_rect(bar,Color("5a2a2a"))
			hud_values.draw_rect(Rect2(bar.position,Vector2(bar.size.x*hp/max_hp,bar.size.y)),Color("d9483b"))
			_text(hud_values,Vector2(bar.end.x+3,bar.end.y+2),str(int(hp)),8,HUD_INK)
			if state.get("exhausted",false): _text_lit(hud_values,Vector2(548,290)+br,Loc.t("ui.hud.exhausted"),9,Color("ffd9a0"))

func _draw_hud_hint() -> void:
	# 附近能做什么（用户 2026-11-12 定，照星露谷：不提示按什么键、不画长方形亮框）：用鼠标时只换光标（_update_hover）；
	# 用键盘、手柄时（没有光标）面前能互动的东西沿自己的轮廓描一圈细亮边（_refresh_outline）。田里作物、障碍的信息鼠标停在那一格才出。
	# 设置“显示操作提示”打开时照旧画头顶气泡（鼠标为主）。钓鱼、全图、窗口开着时都不出。
	if started and not overview and fishing_id.is_empty() and not is_instance_valid(modal):
		var cue = _world_cue()
		if not _weak_icon.is_empty() and elapsed<float(_weak_icon.until): _draw_bubble([{"tex":Notebook.item_icon(self,str(_weak_icon.tool))},{"arrow_up":true}],player.position+Vector2(0,-36))
		if settings.get_value("show_cues"): _draw_cues(cue)
		else:
			var hovering = mouse_target and binds.last_device!="pad"
			if hovering: _draw_tile_info(Vector2i((_mouse_world()/TILE).floor()))
			elif binds.last_device=="pad": _draw_tile_info(target_tile())




## 斗虫塔上楼口的拦绳（地图会话 2026-11-13：图上不摆，按上一层开没开由这里画）：第 n 层的上一层还没开
## （这一层还没打过、或要等惊蛰宫修到那一处）时，在上楼口那两格 (5,1)(6,1) 前拦一道绳；真正挡楼梯的是会话里的楼层锁。
const TOWER_ROPE_AT := Vector2(96, 24)
const TOWER_ROPE_ART := "res://assets/minigames/battle/tower/rope_gate.png"
func _tower_rope() -> void:
	if session == null or not session.has_method("tower_floor_open"): return
	for id in area_roots:
		var old = area_roots[id].get_node_or_null("TowerRope")
		if old != null and id != area: old.visible = false
	var n = session.tower_floor(str(area))
	if n <= 0 or n >= 10 or not area_roots.has(area): return
	var rope = area_roots[area].get_node_or_null("TowerRope")
	if rope == null:
		var tex: Texture2D = load(TOWER_ROPE_ART) if ResourceLoader.exists(TOWER_ROPE_ART) else null
		if tex == null and FileAccess.file_exists(TOWER_ROPE_ART): # 还没导入时直接读图（开发时用；导入后走上面那条）
			var img := Image.load_from_file(ProjectSettings.globalize_path(TOWER_ROPE_ART))
			if img != null and not img.is_empty(): tex = ImageTexture.create_from_image(img)
		if tex == null: return
		rope = Sprite2D.new(); rope.name = "TowerRope"; rope.texture = tex
		rope.scale = Vector2.ONE * 0.25 # 64 源像素一格、16 世界单位一格
		rope.position = TOWER_ROPE_AT
		area_roots[area].add_child(rope)
	rope.visible = not session.tower_floor_open(n + 1)


## 斗虫塔面板（2026-11-13 用户确认：斗虫馆搬出用品店后屋，改成商店街一座十层的斗虫塔，打赢这一层才能上下一层；规则不变）。
## mode：0 塔还没建好、在用品店里照旧全列；-1 一楼大厅柜台（楼层榜、练习赛、观赛、擂台、限定挑战、赢回押着的虫）；
## 1～10 第 n 层守关人（只有这一层的挑战和赌虫）。
func show_tower(site: String) -> void:
	if not started: return
	_sync_view()
	var hall = session.dojo_status()
	if hall.is_empty(): return
	var floor = int(site.trim_prefix("tower_keeper_")) if site.begins_with("tower_keeper_") else -1
	var keeper = ""
	if floor > 0:
		for row in hall.ranks:
			if int(row.rank) == floor: keeper = str(row.keeper)
	_new_modal(Loc.t("ui.tower.title_floor", {"floor": floor}) if floor > 0 else Loc.t("ui.tower.title_lobby"), Loc.t("ui.tower.sub_floor", {"keeper": keeper}) if floor > 0 else Loc.t("ui.tower.sub_lobby", {"hours": str(hall.hours)}), "shop", _close_modal, null, true)
	PopupView.compact(self)
	_tower_rows(hall, floor)


var tower_ladder: Control = null  # 大厅楼层榜那一排（_tower_rows 里临时用）
func _tower_rows(hall: Dictionary, mode: int) -> void:
	if hall.is_empty(): return
	tower_ladder = null
	var lobby = mode <= 0
	# 虫包里没有能上场的虫：报名的按钮都灰掉，给一句提示（开局与玩法解锁，2026-11-12；观赛照常）。
	var need: bool = bool(hall.get("need_insect", false))
	var ready: bool = bool(hall.open) and not need
	var rules = Loc.t("ui.tower.rules", {"title": str(hall.title) if int(hall.rank)>0 else Loc.t("ui.tower.no_floor_one"), "hint": Loc.t("ui.tower.stairs_hint") if mode == -1 else ""})
	if mode == -1:
		# 2026-11-16 界面图形化（第三轮，主管）：大厅顶上开门时钟签、已登上签、要先捉虫签，规则收进“？”悬停；楼层是十层塔格；练习赛、观赛是卡片
		ChoresView.tower_lobby_head(self,hall,need,rules)
	elif mode == 0:
		modal_body.add_child(PopupView.badge(self,PopupView.ClockArt,Loc.t("ui.tower.section", {"hours": str(hall.hours), "closed": "" if hall.open else Loc.t("ui.tower.closed_tag")}),str(hall.hours)))
		if need: modal_body.add_child(PopupView.badge(self,PopupView.CageArt,Loc.t("ui.tower.need_bug")))
		if lobby: modal_body.add_child(PopupView.badge(self,"icon_notes",rules))
	# 今天打了一半的那一层（2026-11-11：没打完不能开别的层）。
	var busy = 0
	for row in hall.ranks:
		if not row.series.is_empty() and int(row.series.get("game",0))>0: busy = int(row.rank)
	for row in hall.ranks:
		if mode > 0 and int(row.rank) != mode: continue
		if not row.available and mode == 0: break  # 大厅楼层榜（-1）十层都排出来，没开的画锁
		var label = Loc.t("ui.tower.floor_row", {"rank": int(row.rank), "keeper": str(row.keeper), "note": str(row.note)})
		var series: Dictionary = row.series
		var text = Loc.t("ui.tower.rematch_btn" if row.beaten else "ui.tower.challenge_btn")
		if not series.is_empty(): text = Loc.t("ui.tower.continue_series", {"game": int(series.game)+1, "wins": int(series.wins), "losses": int(series.losses)})
		var why = ""
		if str(row.gate)!="": why = Loc.t("ui.tower.lock_gate", {"gate": str(row.gate)})
		elif not row.available: why = Loc.t("ui.tower.lock_prev")
		elif row.tried_today: why = Loc.t("ui.tower.lock_today")
		elif busy>0 and int(row.rank)!=busy: why = Loc.t("ui.tower.lock_busy", {"floor": busy})
		if why!="": label += " · " + why
		if mode == -1: # 大厅的楼层榜：只看，不在这里开赛（2026-11-16 界面图形化：一层一格守关人头像，见 ChoresView.tower_floor）
			if tower_ladder == null or not is_instance_valid(tower_ladder):
				tower_ladder = HFlowContainer.new()
				tower_ladder.name = "tower_ladder"
				tower_ladder.add_theme_constant_override("h_separation",3)
				tower_ladder.add_theme_constant_override("v_separation",3)
				modal_body.add_child(tower_ladder)
			tower_ladder.add_child(ChoresView.tower_floor(self,row,label,int(row.rank)==ChoresView.tower_current(hall)))
		elif mode > 0:
			PopupView.tower_floor(self,hall,row,why,text,ready and why=="")
		else:
			_tower_action(label,[[text,start_match.bind("dojo",str(int(row.rank))),ready and why=="",PopupView.DuelArt]],portrait(session.Village.id_by_name(str(row.keeper))),str(int(row.rank)))
	if mode == -1: ChoresView.tower_lobby_cards(self,hall,ready)
	elif lobby:
		var spar_row = []
		for kind in hall.spar: spar_row.append([str(hall.spar[kind]),start_match.bind("spar",str(kind)),ready,PopupView.DuelArt])
		modal_body.add_child(PopupView.card(self,PopupView.DuelArt,Loc.t("ui.tower.spar_row"),spar_row))
		# 观赛：看村民之间对打，片山文解说（只看不结算）。
		var watch_row = []
		for i in hall.get("watch",[]).size(): watch_row.append([Loc.t("ui.tower.watch_pair", {"a": str(hall.watch[i].a), "b": str(hall.watch[i].b)}),watch_dojo_bout.bind(i),hall.open,"ur_act_watch",str(i+1)])
		if not watch_row.is_empty(): modal_body.add_child(PopupView.card(self,"ur_act_watch",Loc.t("ui.tower.watch_row", {"host": str(hall.get("watch_host",""))}),watch_row))
	if lobby:
		# 周六擂台赛（8 人小淘汰赛，每周一条条件，按名次积分，季末前三有奖）。
		var arena: Dictionary = hall.get("arena",{})
		if not arena.is_empty():
			var line = Loc.t("ui.tower.arena_title", {"hours": str(arena.hours)})
			if arena.has("rule"): line += Loc.t("ui.tower.arena_rule", {"rule": str(arena.rule), "round": int(arena.round)+1})
			if str(arena.get("foe",""))!="": line += Loc.t("ui.tower.arena_foe", {"foe": str(arena.foe)})
			var finished = arena.get("done",false)
			if finished: line += Loc.t("ui.tower.arena_done") + (Loc.t("ui.tower.arena_placing", {"place": int(arena.placing)}) if int(arena.get("placing",0))>0 else "")
			_tower_action(line,[[Loc.t("ui.tower.arena_enter"),start_match.bind("arena"),arena.open and not finished and not need,PopupView.DuelArt]],"icon_calendar",str(arena.hours))
			for rank in arena.standing:
				var face = portrait(session.Village.id_by_name(str(rank.name)))
				modal_body.add_child(PopupView.badge(self,face if face!=null else UiSkin.tex("icon_achievements"),str(rank.name),str(int(rank.points))))
		# 限定挑战（第 3 层后开放；双方同样受限，每层一局）。
		if hall.challenge_open:
			modal_body.add_child(PopupView.badge(self,"icon_achievements",Loc.t("ui.tower.challenge_section", {"hall": Loc.t("ui.tower.hall_of_fame") if hall.hall else ""})))
			for ch in hall.challenges:
				_tower_action(Loc.t("ui.tower.challenge_row", {"name": str(ch.name), "rank": int(ch.rank)}),[[Loc.t("ui.tower.challenge_next_btn", {"floor": int(ch.next)}),start_match.bind("challenge",str(ch.id)+":"+str(int(ch.next))),ready and ch.open,PopupView.DuelArt,str(int(ch.next))]],"icon_achievements",str(int(ch.rank)))
	# 赌虫：对打过的守关人押一只；输掉的虫 7 天内能赢回来。
	for h in hall.held:
		if mode > 0 and int(h.rank) != mode: continue
		var detail = Loc.t("ui.tower.winback_row", {"keeper": str(h.keeper), "bug": Loc.insect(str(h.name)), "days": int(h.days_left)})
		var winback = start_match.bind("dojo_winback",str(int(h.rank)))
		var can_winback = ready and int(h.days_left)>=0
		if mode > 0:
			modal_body.add_child(PopupView.action(self,UiSkin.tex("ur_ic_back"),Loc.t("ui.tower.winback_btn")+"\n"+detail,winback,can_winback,str(int(h.days_left))))
		else: _tower_action(detail,[[Loc.t("ui.tower.winback_btn"),winback,can_winback,"ur_ic_back"]],PopupView.CageArt,str(int(h.days_left)))
	if mode == -1: return
	var bugs = state.get("insects",[])
	for row in hall.ranks:
		if mode > 0 and int(row.rank) != mode: continue
		if not row.beaten or hall.wagered.has(str(int(row.rank))): continue
		var stake_row = []
		var stake_icons = HFlowContainer.new() if mode > 0 else null
		for bug in bugs:
			if not bug.get("adult",true) or bug.get("legendary",false) or bugs.size()<2: continue
			if not state.get("insect_bag",{}).is_empty() and not bug.get("in_bag",false): continue
			var tip = Loc.t("ui.tower.wager_btn", {"bug": _bug_shown(bug)})
			var wager = _confirm_wager.bind(int(row.rank),bug)
			if mode > 0:
				var icon = Notebook.species_icon(self,"insect",str(bug.species),str(bug.name),"icon")
				stake_icons.add_child(PopupView.action(self,icon if icon!=null else PopupView.CageArt,tip,wager,ready))
			else: stake_row.append([tip,wager,ready,PopupView.insect_by_id(self,str(bug.id))])
		if stake_icons!=null:
			if stake_icons.get_child_count()>0: modal_body.add_child(stake_icons)
			else: stake_icons.free()
		if not stake_row.is_empty(): _tower_action(Loc.t("ui.tower.wager_row", {"rank": int(row.rank), "keeper": str(row.keeper)}),stake_row,PopupView.CageArt,str(int(row.rank)))

func _tower_action(text: String, actions: Array, icon: Variant, number: String) -> void:
	modal_body.add_child(PopupView.card(self,icon,text,actions,number))

## ── 地上的掉落物（2026-11-14 照星露谷：工具打掉的东西先落地，人走近吸到身上）──────────────
## 会话把掉落记在视图的 ground_drops 里；这里每条一个节点，挂在那张图下面。新出现的从打掉的地方弹出、落地弹一两下；
## 人走到 2 格内飞向人，到身上发 drops_pick（走分帧同步，不卡顿）；背包装不下就落回原处，等背包变了再吸。
const DROP_MAGNET := 2.0 * 16.0      # 开始吸的距离（2 格）
const DROP_BOUNCE := 0.55            # 弹出落地用时（秒）
const FRUIT_FALL := 30.0             # 摇下来的果子从多高（树冠，世界单位）落下
const PICK_FLASH_ICON := 9.0         # 拾取后头顶闪光的图标
const DROP_HOP := 5.0                # 飞向人时先往上蹦多高（世界单位）
const DROP_HOP_TIME := 0.22          # 蹦这一下用多久（秒）

## 东西进包（2026-11-17 用户：物品飞向主角、进背包时要有小弹跳和一点闪光）：头顶一圈小亮光、物品图标往上弹一下再淡掉（约 0.35 秒），
## 快捷栏里放着这件的那一格鼓一下（同收鱼，_slot_pop）。画在主角那一层的 _pick_fx 节点上。
const PICK_FX_TIME := 0.35
var _pick_fx: Node2D = null
var _pick_fx_list := []  # [{item, t0, at}]
func _pick_flash(item: String) -> void:
	if player == null: return
	if _pick_fx == null or not is_instance_valid(_pick_fx):
		_pick_fx = Node2D.new()
		_pick_fx.name = "PickFx"
		_pick_fx.z_index = 30
		player.get_parent().add_child(_pick_fx)
		_pick_fx.draw.connect(_draw_pick_fx)
	_pick_fx_list.append({"item":item,"t0":elapsed})
	var slot := _hotbar_index_of(item)
	if slot >= 0: _slot_pop[slot] = Time.get_ticks_msec()
	_hud_dirty = true

func _hotbar_index_of(item: String) -> int:
	var slots: Array = state.get("bag",{}).get("slots",[])
	for i in 12:
		var k: int = hotbar_row*12+i
		if k < slots.size() and slots[k] is Dictionary and str(slots[k].get("id",""))==item: return i
	return -1

func _tick_pick_fx() -> void:
	if _pick_fx_list.is_empty(): return
	_pick_fx_list = _pick_fx_list.filter(func(f): return elapsed-float(f.t0) < PICK_FX_TIME)
	if not _slot_pop.is_empty(): _hud_dirty = true
	if is_instance_valid(_pick_fx):
		_pick_fx.position = player.position
		_pick_fx.queue_redraw()

func _draw_pick_fx() -> void:
	for f in _pick_fx_list:
		var t := clampf((elapsed-float(f.t0))/PICK_FX_TIME,0.0,1.0)
		var head := Vector2(0,-27)
		# 一圈亮光：从小到大、越来越淡
		var ring := 3.0+t*7.0
		_pick_fx.draw_arc(head,ring,0,TAU,20,Color(1.0,0.96,0.7,(1.0-t)*0.8),1.2)
		for k in 4:
			var d := Vector2.from_angle(PI*0.25+k*PI*0.5)
			_pick_fx.draw_line(head+d*(ring+1.0),head+d*(ring+3.0+t*2.0),Color(1,1,0.85,(1.0-t)*0.9),1.0)
		# 物品图标往上弹一下（先冲上去再回落一点），后半段淡掉
		var tex = _art_visual(_art_id("item",str(f.item)),{"usage":"icon"}).get("texture") if _art_loaded else null
		if tex is Texture2D:
			var up := sin(minf(t/0.6,1.0)*PI*0.5)*8.0 - maxf(0.0,t-0.6)*4.0
			var size := PICK_FLASH_ICON*(1.0+0.25*sin(minf(t/0.35,1.0)*PI))
			_pick_fx.draw_texture_rect(tex,Rect2(head-Vector2(size*0.5,size*0.5+up),Vector2(size,size)),false,Color(1,1,1,1.0-maxf(0.0,(t-0.5)/0.5)))
var drop_nodes := {}
var _drops_ready := false            # 第一次同步（读档、开局）时已有的掉落物不弹
var _drops_blocked_key := ""         # 背包装不下时记下当时背包的样子，变了才再吸
var _drop_pick_queue := []

func _sync_ground_drops() -> void:
	var alive := {}
	for rec in state.get("ground_drops",[]):
		var id := str(rec.get("id",""))
		if id=="" or not area_roots.has(str(rec.area)): continue
		alive[id] = true
		var node: Node2D = drop_nodes.get(id)
		if is_instance_valid(node): continue
		node = Node2D.new()
		node.name = "Drop_"+id
		node.z_index = 2
		node.position = Vector2(float(rec.x),float(rec.y))
		node.set_meta("rec",rec)
		node.set_meta("home",node.position)
		node.set_meta("born",elapsed if _drops_ready else -10.0)
		node.set_meta("fly",0.0)
		area_roots[str(rec.area)].add_child(node)
		node.draw.connect(_draw_drop.bind(node))
		drop_nodes[id] = node
	for id in drop_nodes.keys():
		if alive.has(id): continue
		if is_instance_valid(drop_nodes[id]): drop_nodes[id].queue_free()
		drop_nodes.erase(id)
	_drops_ready = true

## 第 i 块落在离中心多远（按编号固定，读档后还在原处）。
func _drop_offset(id: String, i: int) -> Vector2:
	var h := float(abs(("%s|%d" % [id,i]).hash()) % 1000) / 1000.0
	var h2 := float(abs(("%s|%d|r" % [id,i]).hash()) % 1000) / 1000.0
	return Vector2.from_angle(h*TAU) * (4.0+h2*9.0)

func _drop_size(tex: Texture2D) -> Vector2:
	var target := Ruler.frame_tiles("small")
	if tex == null: return target
	var extent := Vector2(Ruler.bounds(tex).size)
	return extent * Ruler.fit(extent,target)

func _draw_drop(node: Node2D) -> void:
	var rec: Dictionary = node.get_meta("rec")
	var tex = _art_visual(_art_id("item",str(rec.item)),{"usage":"icon"}).get("texture") if _art_loaded else null
	var pieces := mini(int(rec.quantity),4)
	var age: float = elapsed-float(node.get_meta("born"))
	var fly: float = float(node.get_meta("fly"))
	var size := _drop_size(tex)
	var src := Ruler.bounds(tex)
	for i in pieces:
		var fruit_fall := str(rec.id).begins_with("f")   # 摇下来的果子：会话已散好落点，从树冠直落再小弹一下
		var off := Vector2.ZERO if fruit_fall else _drop_offset(str(rec.id),i)
		var lift := 0.0
		if age < DROP_BOUNCE and fruit_fall:
			var tf := clampf(age/DROP_BOUNCE,0.0,1.0)
			lift = pow(1.0-tf/0.7,2.0)*FRUIT_FALL if tf<0.7 else sin((tf-0.7)/0.3*PI)*3.0
		elif age < DROP_BOUNCE:
			# 弹出：从中心飞到落点，先高跳一下再小弹一下
			var t := clampf(age/DROP_BOUNCE,0.0,1.0)
			off *= minf(1.0,t*1.4)
			lift = sin(minf(t/0.7,1.0)*PI)*14.0 if t<0.7 else sin((t-0.7)/0.3*PI)*3.0
		if fly > 0.0:
			off *= maxf(0.0,1.0-fly*2.0)  # 飞向人时几块收拢
			lift += sin(clampf(fly/DROP_HOP_TIME,0.0,1.0)*PI)*DROP_HOP  # 先往上蹦一下再落进人怀里（2026-11-17）
		node.draw_circle(off+Vector2(0,2),2.6,Color(0,0,0,0.22))
		var foot := off - Vector2(0,lift)
		var rect := Rect2(foot - Vector2(size.x * 0.5, size.y), size)
		if src.has_area(): node.draw_texture_rect_region(tex,rect,src)
		else: node.draw_rect(rect,Color("c9a86a"))

func _update_ground_drops(delta: float) -> void:
	if drop_nodes.is_empty() or not started: return
	var bag_key := str(_bag_totals())
	if _drops_blocked_key!="" and bag_key!=_drops_blocked_key: _drops_blocked_key = ""
	var arrived := []
	for id in drop_nodes:
		var node: Node2D = drop_nodes[id]
		if not is_instance_valid(node) or not node.is_visible_in_tree(): continue
		var rec: Dictionary = node.get_meta("rec")
		if str(rec.area)!=area: continue
		var age: float = elapsed-float(node.get_meta("born"))
		if age < DROP_BOUNCE+0.1:
			node.queue_redraw()
			continue
		var fly: float = float(node.get_meta("fly"))
		var target: Vector2 = player.position+Vector2(0,-6)
		if fly <= 0.0:
			if _drops_blocked_key=="" and node.position.distance_to(player.position) <= DROP_MAGNET:
				node.set_meta("fly",0.01)
				node.queue_redraw()
			continue
		# 飞向人：越飞越快
		fly += delta
		node.set_meta("fly",fly)
		var speed := 70.0+fly*520.0
		node.position = node.position.move_toward(target,speed*delta)
		node.queue_redraw()
		if node.position.distance_to(target) < 5.0: arrived.append(id)
	if arrived.is_empty(): return
	# 分帧同步还没做完就先在身上停一下，做完再捡（免得一次整份同步卡一下）
	if _tick_sync_stage!=0 or not _split_after.is_empty(): return
	var first_item: String = str((drop_nodes[arrived[0]].get_meta("rec") as Dictionary).get("item","")) if is_instance_valid(drop_nodes.get(arrived[0])) else ""
	var a = _audio()
	if a != null: a.pickup_hint = first_item
	_split_next = true
	var r: Dictionary = _command("drops_pick",{"ids":arrived})
	_split_next = false
	if a != null: a.pickup_hint = ""
	if r.get("ok",false):
		for id in arrived:
			if is_instance_valid(drop_nodes.get(id)):
				_pick_flash(str((drop_nodes[id].get_meta("rec") as Dictionary).get("item","")))
				drop_nodes[id].queue_free()
			drop_nodes.erase(id)
		return
	# 一次捡不下：多块时下一帧只捡第一块；只剩一块还装不下（背包满）就落回原处，等背包变了再吸
	if str(r.get("error",""))=="inventory_full" and arrived.size()==1: _drops_blocked_key = bag_key
	for i in arrived.size():
		var node: Node2D = drop_nodes[arrived[i]]
		if i==0 and arrived.size()>1: continue
		node.position = node.get_meta("home")
		node.set_meta("fly",0.0)
		node.queue_redraw()

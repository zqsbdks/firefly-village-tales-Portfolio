extends SceneTree
## 录“虫身上的状态效果”（2026-11-16 用户：中毒、减速这些，虫身上有没有效果，还是只有一个图标）。
## 这是摆出来的演示，不是真实流程：两只虫不打（打起来招式特效会把身上的状态效果盖住），左边那只绕着小圈慢慢走，
## 每隔几秒给它挂上一种状态（只改交给画面的那份快照），底下字幕写这一段是什么状态。右边那只站着不动、不挂状态，当对照。
## 用法（真实窗口放在屏幕外）：
##   Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --resolution 1280x720
##     --write-movie <目录>/status.avi --fixed-fps 30 --script res://tools/art/insect_motion/record_body_status.gd
const Show = preload("res://ui/battle/battle_show.gd")
const Arena = preload("res://core/battle_arena.gd")
const FPS := 30
const HOLD := 4.0 ## 每种状态演几秒

## [字幕, 挂在虫身上的效果, 往 ai 里加的, 别的字段]
const STAGES := [
	["没有状态（对照）", {}, {}, {}],
	["中毒：身子染紫、一直冒毒泡，每秒毒发时抖一下、迸开一个大泡", {"poison": {"remaining": 9.0, "multiplier": 1.0}}, {}, {}],
	["减速：身子染蓝灰，脚下拖着水滴，步子放慢", {"速度": {"remaining": 9.0, "multiplier": 0.6}}, {}, {}],
	["减益（降攻击）：一串往下的小箭头，橙色", {"攻击": {"remaining": 9.0, "multiplier": 0.8}}, {}, {}],
	["减益（降防御）：小箭头换成黄色", {"防御": {"remaining": 9.0, "multiplier": 0.8}}, {}, {}],
	["粘在网里：脚下一张网，照减速染蓝灰", {"速度": {"remaining": 9.0, "multiplier": 0.5}}, {}, {"webbed": true}],
	["定身（被丝缠住）：一圈丝一松一紧绕在身上，挣扎着抖", {}, {"held": 3.0, "held_by": 1, "held_move": "silk"}, {}],
	["定身（被夹住）：合拢的颚一直夹着", {}, {"held": 3.0, "held_by": 1, "held_move": "clamp"}, {}],
	["强化（加攻击）：往上飘的光点、光泽扫过、一圈光", {"攻击": {"remaining": 9.0, "multiplier": 1.3}}, {}, {}],
	["护壳：身上罩一层壳纹、一圈青白的光", {"护壳": {"remaining": 9.0, "multiplier": 0.6}}, {}, {}],
	["闪躲：身后带着残影", {"闪避": {"remaining": 9.0, "multiplier": 0.5}}, {}, {}],
	["累了：身子缩低、发暗，步子放慢", {}, {}, {"tired": true}],
	["几种同时有（缠住、中毒、强化）：染色取定身，标记各放各的位置", {"poison": {"remaining": 9.0, "multiplier": 1.0}, "攻击": {"remaining": 9.0, "multiplier": 1.3}}, {"held": 3.0, "held_by": 1, "held_move": "bind"}, {}],
]


func _initialize() -> void: call_deferred("run")


func rig_of(insect: String) -> String:
	var rid := str(preload("res://runtime/insect_ecology_catalog.gd").species_id(insect))
	var rel := str(preload("res://runtime/game_config.gd").Catalog.doc().get("items", {}).get(rid, {}).get("rig", ""))
	return "res://" + rel if rel != "" else Show.DEFAULT_RIG


func run() -> void:
	root.size = Vector2i(1280, 720)
	var stats := {"血量": 900, "攻击": 12, "防御": 12, "速度": 18, "敏捷": 22, "耐久": 30}
	var left := {"id": "mine", "element": "甲", "family": "horned", "stats": stats, "affection": 300, "passive": "none", "skills": []}
	var right := {"id": "theirs", "element": "刃", "family": "hunter", "stats": stats.duplicate(), "affection": 0, "passive": "none", "skills": []}
	var arena = Arena.new()
	arena.configure(left, right, preload("res://runtime/game_config.gd").battle_options(true), 41)
	var show = Show.new(); show.size = Vector2(1280, 720)
	root.add_child(show)
	show.set_venue("hall")
	show.set_content_visuals({"names": {"mine": "独角仙", "theirs": "螳螂"}, "rigs": {"mine": rig_of("独角仙"), "theirs": rig_of("螳螂")},
		"levels": {"mine": 10, "theirs": 10}, "sizes": {"mine": 1.25, "theirs": 1.0}})
	show.probe_seconds = 0.0 # 演示里不做试探期的周旋，免得和状态的动作混在一起
	show.present("battle", arena.snapshot(), false, [])
	show.skip_intro()
	var base: Dictionary = arena.snapshot()
	var clock := 0.0
	var layer := CanvasLayer.new(); layer.layer = 100; root.add_child(layer)
	var caption := Label.new()
	caption.add_theme_font_override("font", load("res://assets/ChineseFont.ttc"))
	caption.add_theme_font_size_override("font_size", 26)
	caption.add_theme_color_override("font_color", Color("fff6dc"))
	caption.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.05))
	caption.add_theme_constant_override("outline_size", 8)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(0, 660); caption.size = Vector2(1280, 40)
	layer.add_child(caption)
	for stage in STAGES:
		caption.text = str(stage[0])
		for k in int(HOLD * FPS):
			# 核心的对局不往前走：两只虫的位置自己摆。左边那只绕小圈走，右边那只站着面朝它。
			clock += 1.0 / FPS
			var snap: Dictionary = base.duplicate(true)
			snap.ticks = int(base.ticks) + int(clock * 100.0)
			var angle := clock * 0.7
			var mine: Dictionary = snap.actors[0]
			mine.position = [-2.2 + cos(angle) * 2.4, sin(angle) * 2.4]
			mine.heading = angle + PI * 0.5
			snap.actors[1].position = [4.6, 0.0]
			snap.actors[1].heading = PI
			var effects: Dictionary = mine.get("effects", {}).duplicate(true)
			for key in stage[1]: effects[key] = stage[1][key]
			mine.effects = effects
			for key in stage[2]: mine.ai[key] = stage[2][key]
			for key in stage[3]: mine[key] = stage[3][key]
			show.present("battle", snap, false, [])
			await process_frame
	quit(0)

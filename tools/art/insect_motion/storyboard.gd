extends SceneTree
## 虫子动作分镜图（2026-11-10 重新设计虫子动作的验收工具）：一只虫每个动作排一行、每行 8 帧，存成一张图，逐帧对照真虫的样子看。
## 只截图，不改任何数据。窗口别抢焦点：工作目录放不提交的 override.cfg（no_focus、初始位置在屏幕外），命令里带 --position。
## Godot_console --path . --rendering-method gl_compatibility --position -6000,-6000 --script res://tools/art/insect_motion/storyboard.gd -- <名字> <骨架.json> [体形] [组] [大小] [部件图目录]
##   大小：写 game 按游戏里斗虫的实际大小出（1080p 下整只约 120 像素长），核对小动作缩小后还看不看得出来；不写是放大的。
##   部件图目录：布局文件不和部件图放一起时（比如从别的分支取来的手工骨架）指到 res://assets/items/insect_parts。
##   名字是输出文件名（reports/insect_motion_20261110/<名字>_<组>_<第几张>.png，每张 6 行）；体形不写就用骨架里的 motion 或按结构猜；
##   组：basic（待机、行走、转身、威吓、受击、翻倒、飞）、attack（斗虫招式三拍）、all（两张都出，默认）；
##   也可以直接写几个动作名，逗号隔开（如 toss_up,lift_slam），只画这几行，输出文件名的组写 pick。
const Rig = preload("res://ui/components/insect_rig.gd")
const RigMoves = preload("res://ui/battle/rig_moves.gd")
const OUT := "res://reports/insect_motion_20261110/"
const CELL := 190
const FRAMES := 8
const LABEL := 150
const PER_SHEET := 6 ## 每张图放几行（太高了看不清）
## [说明, 动作, 起始秒, 结束秒, 是否循环, 额外量（turn：转弯）]
const BASIC := [
	["待机·底层小动作", "idle", 0.0, 1.6, true, {}],
	["待机·小节目一\n（2.0～3.4 秒）", "idle", 2.0, 3.4, false, {}],
	["待机·理触角\n（5.0～5.9 秒）", "idle", 5.0, 5.9, false, {}],
	["待机·蹭足\n（7.0～7.8 秒）", "idle", 7.0, 7.8, false, {}],
	["行走\n（一个步态循环）", "crawl", 0.0, 0.5, true, {}],
	["往右转弯", "crawl", 0.0, 0.5, true, {"turn": 0.6}],
	["原地急转", "crawl", 0.0, 0.5, true, {"turn": 1.0}],
	["原地掉头\n（180 度，三步）", "about", 0.0, 0.75, false, {}],
	["冲刺", "dash", 0.0, 0.3125, true, {}],
	["威吓、对峙", "threat", 0.0, 0.9, false, {}],
	["受击", "hit", 0.0, 0.45, false, {}],
	["被掀翻", "toss", 0.0, 0.55, false, {}],
	["仰面蹬腿", "on_back", 0.6, 1.2, true, {}],
	["翻身", "right", 0.0, 0.7, false, {}],
	["死亡", "dead", 0.0, 2.8, false, {}],
	["飞行", "fly", 0.0, 0.25, true, {}],
	["疲劳", "tired", 0.0, 1.1, true, {}],
	["赢了", "pose", 0.0, 0.85, true, {}],
]
const ATTACK := ["pinch", "grip", "butt", "uplift", "throw", "shove", "sprint", "stab", "slash", "kick", "dive", "fan", "spray", "silk", "glow", "chirp", "dig", "tuck", "eyespot", "dodge"]
## 招式动作的中文名（分镜图给用户看，不写英文）。
const NAMES := {"pinch": "夹击", "grip": "钳住不放", "butt": "顶撞", "uplift": "上挑", "throw": "甩抛", "shove": "推挤", "sprint": "疾冲咬", "stab": "刺",
	"slash": "斩、挥镰", "kick": "后腿蹬", "dive": "俯冲", "fan": "扇翅", "spray": "喷液", "silk": "吐丝", "glow": "发光", "chirp": "鸣叫", "dig": "刨土",
	"tuck": "缩成团", "eyespot": "亮假眼", "dodge": "闪躲",
	# 三层方案的新动作（2026-11-12）。
	"toss_up": "上挑甩飞", "lift_slam": "钳举砸下", "shell_ram": "缩壳弹撞", "push_ball": "推粪球", "sweep": "长臂横扫", "skim_bite": "疾跑掠咬",
	"tail_spray": "翘腹喷射", "blink": "腹部明灭", "clasp_suck": "合抱扎吸", "submerge": "潜下冒头", "powder": "飘飞撒粉", "fold": "合翅落地",
	"hover": "盘旋", "swoop": "收翅俯冲拉起", "drum": "鼓腹鸣叫", "hop_kick": "蹲伏起跳蹬腿", "burrow": "钻进土里", "emerge": "从土里拱出",
	"snatch": "举镰静伏突抓", "multi_sting": "弯腹连螫", "weave": "吐丝布网", "tail_strike": "钳住尾刺下扎", "roll": "卷起滚动展开"}


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("用法：-- <名字> <骨架.json> [体形] [basic|attack|all]")
		quit(1)
		return
	var kind := str(args[2]) if args.size() > 2 else ""
	var group := str(args[3]) if args.size() > 3 else "all"
	var game_size := args.size() > 4 and str(args[4]) == "game"
	var parts_dir := str(args[5]) if args.size() > 5 else ""
	root.size = Vector2i(LABEL + FRAMES * CELL, CELL)
	var bg := ColorRect.new(); bg.color = Color("efe6cf"); bg.size = Vector2(root.size); root.add_child(bg)
	var label := Label.new(); label.position = Vector2(8, 60); label.size = Vector2(LABEL - 12, CELL - 60)
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.add_theme_color_override("font_color", Color("3a2f25")); label.add_theme_font_size_override("font_size", 15)
	root.add_child(label)
	var rigs := []
	for k in FRAMES:
		var rig = Rig.new(); root.add_child(rig)
		var look := {"rig": str(args[1])}
		if kind != "" and kind != "-": look["motion"] = kind
		if parts_dir != "": look["dir"] = parts_dir
		rig.setup(look)
		rig.position = Vector2(LABEL + (k + 0.5) * CELL, CELL * 0.56); rig.z_index = 10 # 腿的层级是负的，别被背景盖住
		# 游戏里 1080p 下体长约 100 像素（连大颚约 120）；不写 game 时也差不多是这个大小。
		rig.scale = Vector2.ONE * (100.0 if game_size else CELL * 0.5) / rig.body_length()
		if rig.spread and not game_size: rig.scale *= 0.5 # 翅膀平摊的（蝶、蜻蜓）翼展大，缩小一半才排得下
		rigs.append(rig)
		var mark := Label.new(); mark.name = "mark"; mark.position = Vector2(LABEL + k * CELL + 6, 4)
		mark.add_theme_color_override("font_color", Color("8a7a66")); mark.add_theme_font_size_override("font_size", 12)
		root.add_child(mark); rig.set_meta("mark", mark)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var sets := []
	if group in ["basic", "all"]: sets.append(["basic", BASIC])
	if group in ["attack", "all"]:
		var rows := []
		for a in ATTACK:
			var text := str(NAMES.get(a, a))
			if RigMoves.STRIKE_AT.has(a): text += "\n（前摇到 %.2f 秒，\n之后发力、收招）" % (RigMoves.length(a) * float(RigMoves.STRIKE_AT[a]))
			rows.append([text, a, 0.0, RigMoves.length(a), false, {}])
		sets.append(["attack", rows])
	if "," in group or RigMoves.LENGTHS.has(group) or group == "hover":
		var picked := []
		for a in group.split(","):
			var text := str(NAMES.get(a, a))
			if RigMoves.STRIKE_AT.has(a): text += "
（前摇到 %.2f 秒）" % (RigMoves.length(a) * float(RigMoves.STRIKE_AT[a]))
			picked.append([text, a, 0.0, 1.0 if a == "hover" else RigMoves.length(a), a == "hover", {}])
		sets.append(["pick", picked])
	for entry in sets:
		var all_rows: Array = entry[1]
		for part in range(0, all_rows.size(), PER_SHEET):
			var rows: Array = all_rows.slice(part, part + PER_SHEET)
			var sheet := Image.create(root.size.x, rows.size() * CELL, false, Image.FORMAT_RGBA8)
			for r in rows.size():
				var row: Array = rows[r]
				label.text = str(row[0])
				for k in FRAMES:
					var rig = rigs[k]
					for key in ["turn"]:
						if row[5].has(key): rig.set_meta(key, row[5][key])
						elif rig.has_meta(key): rig.remove_meta(key)
					var u := float(k) / float(FRAMES if row[4] else FRAMES - 1)
					var t := lerpf(float(row[2]), float(row[3]), u)
					rig.pose(str(row[1]), t)
					rig.get_meta("mark").text = "%.2f 秒" % t
				for wait in 3: await process_frame
				var shot := root.get_texture().get_image()
				shot.convert(Image.FORMAT_RGBA8)
				sheet.blit_rect(shot, Rect2i(0, 0, root.size.x, CELL), Vector2i(0, r * CELL))
			var path := OUT + "%s_%s%s_%d.png" % [str(args[0]), str(entry[0]), "_game" if game_size else "", part / PER_SHEET + 1]
			sheet.save_png(path)
			print("分镜图：", path)
	quit(0)

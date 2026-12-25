extends SceneTree
## 虫子部件拼装测试截图（用户 2026-11-01）：色块占位，逐帧截下每个动作，供合成动图看效果。
## 五只成虫并排：瓢虫、独角仙、蓝闪蝶、螳螂、融合（独角仙为主体，腹与翅取蓝闪蝶，蓝闪蝶没有角钳所以
## 沿用独角仙的角，主色取独角仙、副色取蓝闪蝶）；另有毛毛虫的 4 帧与分节两种蠕动。只截图，不改存档。
const Rig = preload("res://ui/components/insect_rig.gd")
const OUT = "res://reports/insect_rig_20261101/frames/"
const CELL = 72
const FPS = 12
const ACTIONS = {"idle": 1.6, "crawl": 1.0, "attack": 1.6, "hit": 1.2, "fly": 1.0, "flip": 2.6, "lose": 2.6}

const LADYBUG = {"palette": {"main": "#2a2320", "sub": "#d8402c", "belly": "#4a3a30"}, "head": {"w": 8, "h": 5, "antenna": 4}, "thorax": {"w": 10, "h": 6}, "abdomen": {"w": 14, "h": 14}, "wings": {"kind": "elytra", "w": 8, "h": 15, "spots": true}, "horn": {"kind": "none", "len": 0}, "legs": {"len": 7}}
const BEETLE = {"palette": {"main": "#4a2e1c", "sub": "#6b3f22", "belly": "#7a5a3c"}, "head": {"w": 8, "h": 6, "antenna": 3}, "thorax": {"w": 13, "h": 9}, "abdomen": {"w": 15, "h": 17}, "wings": {"kind": "elytra", "w": 8, "h": 18}, "horn": {"kind": "horn", "len": 11}, "legs": {"len": 9}}
const MORPHO = {"palette": {"main": "#2b2a33", "sub": "#3a7fe0", "belly": "#4a4858"}, "head": {"w": 5, "h": 4, "antenna": 8}, "thorax": {"w": 6, "h": 7}, "abdomen": {"w": 4, "h": 13}, "wings": {"kind": "membrane", "w": 17, "h": 26}, "horn": {"kind": "none", "len": 0}, "legs": {"len": 6}}
const MANTIS = {"palette": {"main": "#5f9a3a", "sub": "#7fb85a", "belly": "#9ccc78"}, "head": {"w": 7, "h": 5, "antenna": 7}, "thorax": {"w": 5, "h": 12}, "abdomen": {"w": 8, "h": 17}, "wings": {"kind": "elytra", "w": 4, "h": 17}, "horn": {"kind": "claw", "len": 9}, "legs": {"len": 10}}
const CATERPILLAR = {"kind": "larva", "palette": {"main": "#7cc04a", "sub": "#e8d24a"}, "segments": 8, "radius": 3.0}

var view: SubViewport
var rigs := []

func _initialize() -> void:
	call_deferred("run")

func fused() -> Dictionary:
	var out = BEETLE.duplicate(true)
	for slot in ["abdomen", "wings"]: out[slot] = MORPHO[slot].duplicate(true)
	out.palette = {"main": BEETLE.palette.main, "sub": MORPHO.palette.sub, "belly": BEETLE.palette.belly}
	return out

func stage(looks: Array, larva_modes: Array = []) -> void:
	if view != null: view.queue_free()
	view = SubViewport.new(); view.size = Vector2i(CELL * looks.size(), 80)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var bg = ColorRect.new(); bg.color = Color("e9e4cf"); bg.size = Vector2(view.size); bg.z_index = -20; view.add_child(bg)
	rigs.clear()
	for k in looks.size():
		var rig = Rig.new(); view.add_child(rig)
		rig.position = Vector2(CELL * k + CELL * 0.5, 42)
		rig.setup(looks[k], larva_modes[k] if k < larva_modes.size() else "segments")
		rigs.append(rig)

func capture(name: String, action: String, seconds: float) -> void:
	for f in int(seconds * FPS):
		for rig in rigs: rig.pose(action, float(f) / FPS)
		await process_frame; await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(OUT + "%s_%03d.png" % [name, f])
	print("CAPTURE ", name)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# 图片模式：ChatGPT 按画风参考生成的锹形虫部件（art_work/insect_parts_20261101），只有这一只。
	var rig_file = "res://art_work/insect_parts_20261101/stag_beetle_rig.json"
	var scale = float(JSON.parse_string(FileAccess.get_file_as_string(rig_file)).render_scale)
	stage_one({"rig": rig_file}, scale)
	for action in ACTIONS: await capture("stag_" + action, action, ACTIONS[action])
	quit()

func stage_one(look: Dictionary, scale: float) -> void:
	if view != null: view.queue_free()
	view = SubViewport.new(); view.size = Vector2i(220, 240)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var bg = ColorRect.new(); bg.color = Color("dfe8c4"); bg.size = Vector2(view.size); bg.z_index = -20; view.add_child(bg)
	var rig = Rig.new(); view.add_child(rig)
	rig.position = Vector2(110, 150); rig.scale = Vector2(scale, scale)
	rig.setup(look)
	rigs = [rig]

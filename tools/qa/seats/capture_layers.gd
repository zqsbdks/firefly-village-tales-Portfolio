extends SceneTree
## 在统一机位的 SubViewport 使用游戏的家具、NPC/主角节点及 farm 前挡绘制函数。
## 参数：输出目录，加 village 拍全村抽样矩阵，加 batch1 拍第一批室内新椅的实装尺寸与四向。
const Seats = preload("res://runtime/seats.gd")
var output: String
const SCRIPTS := "res://ui/clear_farm/"
var farm
var view: SubViewport
var group: Node2D


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	call_deferred("_capture")


func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty(): quit(2); return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	farm = load(SCRIPTS.path_join("farm.gd")).new()
	view = SubViewport.new()
	view.size = Vector2i(400, 448)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	group = Node2D.new()
	group.scale = Vector2.ONE * 7
	view.add_child(group)
	if args.size() > 1 and args[1] == "batch1":
		group.scale = Vector2.ONE * 5
		var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/interior_sample_scale.json"))
		for who in ["kuno_saku", "matsubara_yota"]:
			for family in ["chair_ladder", "chair_cushion", "armchair_new", "sofa3_new"]:
				for direction in Seats.DIRS:
					var art: String = Seats.table()[family].dirs[direction].art
					var key := art.trim_prefix("res://assets/map_interior/").trim_suffix(".png")
					for category in profile.by_art:
						if key in profile.by_art[category]:
							var tex: Texture2D = load(art)
							var size: Array = profile.targets[category]
							var ratio := Vector2(size[0],size[1])*64 / Vector2(tex.get_image().get_used_rect().size)
							await _shot(who,family,direction,ratio)
							break
		farm.free()
		quit()
		return
	if args.size() > 1 and args[1] in ["batch2", "batch3", "batch4"]:
		group.scale = Vector2.ONE * 5
		# 用正式地图的可见框。侧转时床的宽深对调；只有正面图的儿童床按实有方向拍。
		var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/interior_sample_scale.json"))
		var samples := [
			["tachibana_yuma","chair_ladder","chair"], ["nomura_momo","chair_cushion","chair"],
			["takahashi_osamu","armchair_new","armchair"], ["kashiwagi_miki","sofa3_new","sofa"],
			["asakura_chinatsu","f04_04","double_bed"], ["takahashi_osamu","f09_04","double_bed"],
			["tachibana_yuma","f03_04","single_bed"], ["asakura_nao","f01_04","single_bed"],
			["nanjo_ritsu","f05_04","single_bed"], ["kashiwagi_nobuhiko","f_bed","single_bed"],
			["kashiwagi_suzu","ni_f07_kashiwagi_1_5","child_bed"], ["nomura_momo","ni_f20_nomura_1_2","child_bed"]]
		if args[1] == "batch3":
			samples = [
				["sakaki_reiji","sofa3_new","sofa"], ["mizusawa_toru","chair_ladder","chair"],
				["morita_maho","armchair_new","armchair"], ["oribe_anzu","chair_cushion","chair"],
				["oribe_saya","f01_04","single_bed"], ["oribe_anzu","f06_04","single_bed"],
				["tadokoro_jin","f_bed","single_bed"], ["hanai_kano","f04_04","double_bed"],
				["hanai_yui","f03_04","single_bed"], ["hanai_yu","f08_04","single_bed"],
				["katagiri_gaku","f05_04","single_bed"], ["kurokawa_genzo","ni_g_bedroom_1_4","futon"],
				["hanai_yu","restaurant_stool","stool"], ["hanai_kano","restaurant_bar_stool","stool"]]
		elif args[1] == "batch4":
			samples = [
				["tachibana_yuma","chair_ladder","chair"], ["kashiwagi_suzu","school_chair","chair"],
				["fujino_sohei","office_chair","chair"], ["asakura_nao","chair_cushion","chair"],
				["mizusawa_nao","sofa3_new","sofa"], ["mizusawa_shugo","f09_04","double_bed"],
				["mizusawa_toru","f05_04","single_bed"], ["mizusawa_nao","f_bed","single_bed"],
				["mizusawa_shugo","ni_x_shop_1_7","side_bed"], ["hayase_azusa","onsen_lobby_bench","bench_side"],
				["kashiwagi_nobuhiko","f03_01","chair"], ["mizusawa_nao","f09_05","chair"],
				["asakura_masaomi","f_cushion","cushion"], ["kuze_moriichi","lab_stool","stool"],
				["mizusawa_toru","armchair_new","armchair"]]
		for row in samples:
			for direction in Seats.table()[row[1]].dirs:
				var tex: Texture2D = load(Seats.table()[row[1]].dirs[direction].art)
				var target: Array = profile.targets[row[2]]
				if direction in ["left","right"]:
					if row[2] == "sofa": target = profile.targets.sofa_side
					elif row[2].ends_with("_bed"): target = [target[1],target[0]]
				var ratio := Vector2(target[0],target[1])*64 / Vector2(tex.get_image().get_used_rect().size)
				var facing: String = "up" if args[1] == "batch3" and row[1] in ["restaurant_stool", "restaurant_bar_stool"] else direction
				await _shot(row[0],row[1],facing,ratio)
		farm.free()
		quit()
		return
	if args.size() > 1 and args[1] == "village":
		for who in ["hamano_konagi", "hanai_yu", "kurokawa_genzo", "fujino_harue", "asakura_chinatsu", "mizusawa_shugo", "oribe_anzu", "matsubara_yota", "protagonist"]:
			for family in ["f03_01", "armchair_chair", "restaurant_stool", "tatami_cushion"]:
				for face in Seats.DIRS: await _shot(who, family, face)
		farm.free()
		quit()
		return
	for who in ["kuno_saku", "matsubara_yota", "protagonist"]:
		for fam in ["f03_01", "armchair_chair", "furn_19_1"]:
			for face in Seats.DIRS: await _shot(who, fam, face)
		for fam in ["f05_04", "ni_f04_grocery_1_2"]: await _shot(who, fam, "down")
	for row in [["hanai_yu","f08_04"], ["asakura_chinatsu","f04_04"], ["mizusawa_nao","f09_04"], ["kashiwagi_suzu","ni_f07_kashiwagi_1_5"]]:
		await _shot(row[0], row[1], "down")
		await _shot(row[0], "ni_g_bedroom_1_1", "down")
	for who in ["kuno_saku", "matsubara_yota", "protagonist"]:
		await _shot(who, "tatami_cushion", "down")
		await _shot(who, "f07_05", "left")
		await _shot(who, "f03_01", "up", Vector2(1.25,1.36))
	await _shot("matsubara_yota", "school_chair", "up")
	await _shot("kuno_saku", "restaurant_stool", "up")
	await _shot("protagonist_female", "armchair_chair", "left")
	await _shot("protagonist", "armchair_chair", "right", Vector2.ONE, true)
	farm.free()
	quit()


func _shot(who: String, family: String, face: String, ratio := Vector2.ONE, change := false) -> void:
	var dir := face if Seats.table()[family].dirs.has(face) else "down"
	var foot := Vector2(view.size.x / (2.0 * group.scale.x), 80 if group.scale.x == 5 else 60)
	var seat: Dictionary = Seats.make("preview","preview",family,dir,foot,Rect2i(0,0,1,1),"0,0")[0]
	if ratio != Vector2.ONE:
		seat.art_scale = ratio
		seat.pos = foot + (seat.pos-foot)*ratio
	var tex: Texture2D = load(seat.art)
	var base := Sprite2D.new()
	base.texture = tex
	base.position = foot
	base.centered = false
	base.offset = -tex.get_size() * Vector2(0.5,1)
	base.scale = ratio / 4.0
	group.add_child(base)
	var player := who.begins_with("protagonist")
	var node = load(SCRIPTS.path_join("prop.gd" if player else "npc_sprite.gd")).new()
	group.add_child(node)
	node.set_process(false)
	var key := "player" if player else who
	var visual: Dictionary = node.Layers.bind(seat, who)
	node.layer_seat = visual
	if player:
		farm.player = node
		var gender := "female" if who.ends_with("female") else "male"
		node.hero_dir = node.HERO_FEMALE_DIR if gender == "female" else node.HERO_DIR
		if change: node.look = {"top":{"id":"02","color":"4776aa"},"bottom":{"id":"02","color":"513e70"},"face":{"id":"01"}}
		node.hero = node.load_hero(gender, node.look)
		node.tints = node.look_tints(gender,node.look)
		node.texture = node.hero.walk.body
		node.seat_cat = Seats.category(seat)
		node.seat_face = face
		node.seat_pose = seat.pose
		node.seated_t = 2.0
		node.position = foot
		node.seat_point = seat.pos - foot
		node.layer_origin = seat.pos
	else:
		farm.npc_nodes[key] = node
		node.setup(who, Color.WHITE, "", null)
		node.seat_bound = true
		node.seat_id = seat.id
		node.seat_pose = seat.pose
		node.face = face
		node.stance = {"lie":"lie","chair":"sit","floor":"kneel"}[seat.pose]
		node.position = foot
		node.seat_shift = seat.pos - foot
		node._pose_now()
	var front := Node2D.new()
	front.set_meta("who",key)
	front.set_meta("sitters",[key])
	front.set_meta("visual",visual)
	front.position = foot
	group.add_child(front)
	if visual.view.has("front"):
		front.draw.connect(farm._draw_seat_front.bind(front,seat,tex))
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var name := "%s_%s_%s%s%s.png" % [who,family,face,"_scaled" if ratio!=Vector2.ONE else "", "_look" if change else ""]
	var err := view.get_texture().get_image().save_png(output.path_join(name))
	if err != OK: push_error(name); quit(1); return
	farm.player = null
	farm.npc_nodes.clear()
	front.free()
	node.free()
	base.free()

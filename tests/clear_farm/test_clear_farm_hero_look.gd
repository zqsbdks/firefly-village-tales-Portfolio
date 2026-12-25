extends SceneTree
## 主角形象（2026-11-16 起分层，docs/art/主角部件分层_20261116.md；2026-11-22 用户定删换装）：
## 头发单独一层、叠放顺序照旧；男女主角各只有默认那一身（parts.json 每个部位只剩默认一件），坐卧、睡衣照常；
## 旧存档人物资料里的 look（换装记录）读进来直接丢掉、照样有效；创建人物页、手账都没有换装入口，衣柜是普通家具；
## 随身灯不再手选：背包里有灯就自动带着最亮的那盏（config/carry_lamp_rules.json），没有就不带。
const Prop = preload("res://ui/clear_farm/prop.gd")
const Session = preload("res://runtime/game_session.gd")
const CarryLamps = preload("res://core/carry_lamps.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")

var checks := 0
var failures := 0
var farm


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	test_layers()
	test_default_only()
	test_profile()
	test_lamp_rules()
	await test_no_dressup_entry()
	print("Clear farm hero look: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_layers() -> void:
	check(Prop.HERO_LAYERS == ["body", "bottom", "top", "shoes", "hairskin", "hair", "face"], "叠放顺序：身体、下装、上衣、鞋、额头皮肤、头发、脸部配饰")
	check(Prop.WORK_LAYERS.back() == "metal", "工具金属在最上面")
	for gender in ["male", "female"]:
		var hero := Prop.load_hero(gender)
		for sheet in ["walk", "run", "carry", "hold_low", "pose", "walk_towel", "fishcast", "fishwait", "stash", "work_hoe", "work_eat"]:
			check(hero.get(sheet, {}).has("hair"), "%s 的 %s 有头发层" % [gender, sheet])
			check(not hero.get(sheet, {}).has("face"), "%s 不戴眼镜（%s 没有脸部配饰层）" % [gender, sheet])


func test_default_only() -> void:
	for gender in ["male", "female"]:
		var parts := Prop.parts_of(gender)
		for slot in ["hair", "top", "bottom", "shoes", "face"]:
			check(parts.get(slot, []).size() <= 1, "%s %s 只有默认一件，没有别的款式可换" % [gender, slot])
		var dir := Prop.HERO_FEMALE_DIR if gender == "female" else Prop.HERO_DIR
		check(Prop.layer_path(dir, "walk", "hair", {}) == dir + "walk_hair.png", "%s 发型用根目录的默认图" % gender)
		check(Prop.layer_path(dir, "walk", "face", {}) == "", "%s 没有脸部配饰层" % gender)
	var p = Prop.new()
	p.kind = "farmer"
	p.texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	for gender in ["male", "female"]:
		p.set_hero_gender(gender)
		for cat in ["low", "mid", "high", "bed"]:
			p.seat_cat = cat
			p.seat_pose = "lie" if cat == "bed" else "chair"
			for face in ["down", "up", "left", "right"]:
				p.seat_face = face
				check(p.cat_ready(), "%s %s 朝%s 有分层坐卧图" % [gender, cat, face])
		_check_pajama(p, gender)
	p.free()


## 睡衣（2026-11-19）：自家床上躺床三张换睡衣上衣、下装，光脚，整色不染；坐椅子不换；发型照旧
func _check_pajama(p, who: String) -> void:
	p.seat_pose = "lie"
	p.seat_cat = "bed"
	p.sleepwear = true
	for name in ["lie_edge", "lie_in", "lie"]:
		for face in ["down", "up", "left", "right"]:
			p.seat_face = face
			check(p.cat_ready(), "%s 穿睡衣 %s 朝%s 有图" % [who, name, face])
		var sheet: Dictionary = p._cat_sheet(name)
		check(str(sheet.get("top").resource_path).contains("top_pajama") and str(sheet.get("bottom").resource_path).contains("bottom_pajama"), "%s %s 穿睡衣上衣、睡裤" % [who, name])
		check(not sheet.has("shoes"), "%s %s 穿睡衣光脚" % [who, name])
		check(p._tint_of(sheet, "top") == Color.WHITE and p._tint_of(sheet, "bottom") == Color.WHITE, "%s %s 睡衣整色不染" % [who, name])
		check(sheet.has("hair") and not str(sheet.get("hair").resource_path).contains("pajama"), "%s %s 发型照旧" % [who, name])
	p.seat_cat = "mid"
	p.seat_pose = "chair"
	check(not str(p._cat_sheet("sit_mid").get("top").resource_path).contains("pajama"), "%s 坐椅子不换睡衣" % who)
	p.seat_cat = "bed"
	p.seat_pose = "lie"
	p.sleepwear = false
	check(not str(p._cat_sheet("lie").get("top").resource_path).contains("pajama"), "%s 不在睡觉照常穿衣服" % who)
	p.rising = true
	p.seated_t = 0.1
	check(p.cat_frame() == "lie_in", "%s 起床先正在起身" % who)
	p.seated_t = 0.3
	check(p.cat_frame() == "lie_edge", "%s 再坐床沿" % who)
	p.rising = false


func test_profile() -> void:
	var old := {"name": "小林", "gender": "male", "farm": "", "look": {"hair": {"id": "02", "color": "#ABCDEF"}, "lamp": {"id": "lantern_01", "color": ""}}}
	check(Session._valid_profile(old), "旧存档带 look 的人物资料照样有效，读档不报错")
	check(not Session.clean_profile(old).has("look"), "旧存档的 look 直接丢掉，只用默认那身")
	check(Session.clean_profile(old) == {"name": "小林", "gender": "male", "farm": ""}, "人物资料只剩名字、性别、农场名")
	check(Session._valid_profile({"name": "a", "gender": "male", "farm": ""}), "没有 look 的人物资料有效")


func test_lamp_rules() -> void:
	check(not ResourceLoader.exists("res://core/wardrobe.gd") and not FileAccess.file_exists("res://config/wardrobe_rules.json"), "换装规则已删")
	check(CarryLamps.lamps().size() >= 1 and CarryLamps.lamp("lantern_01").get("item", "") == "lamp_01_1", "随身灯规则还在：纸灯笼对应物品 lamp_01_1")
	check(CarryLamps.brightest(func(_i): return false) == "", "一盏灯都没有就不带")
	check(CarryLamps.brightest(func(i): return i == "lamp_01_1") == "lantern_01", "有纸灯笼就带纸灯笼")
	check(CarryLamps.brightest(func(_i): return true) == "lantern_01", "还没出现的（hidden）手电筒不算")


func test_no_dressup_entry() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://clear_farm_v18/hero_look_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.guide.enabled = false
	check(not "dressup" in Notebook.ids(), "手账没有装扮页")
	check(not "week_dressup" in farm.Guide.ids(), "引导手记没有讲装扮的那页")
	check(not farm.session.has_method("wardrobe"), "会话不再给换装清单")
	farm.create_gender = "male"
	farm.show_create_character()
	await process_frame
	check(farm.modal.find_child("create_looks", true, false) == null and farm.modal.find_child("look_row_hair", true, false) == null, "创建人物页没有换装选项")
	check(farm.modal.find_child("create_figure", true, false) != null and farm.modal.find_child("create_start", true, false) != null, "创建人物页留着小人和开始按钮")
	var book: Control = farm.modal.find_child("StartBook", true, false)
	check(book != null and book.get_global_rect().end.y <= 360.0, "创建人物页本子装得下画面")
	farm.create_name_edit.text = "小林"
	farm.pending_profile = {}
	farm._confirm_create()
	check(not farm.pending_profile.has("look"), "开局的人物资料不带换装")
	farm._close_modal()
	check(farm.start_new_game().get("ok", false), "开新档")
	farm._close_modal()
	check(not farm._command("wardrobe_wear", {"slot": "hair", "id": "02"}).get("ok", false), "会话没有换装命令")
	check(farm.session.carry_lamp() == "" and (farm.player.carry_lamp == null or not farm.player.carry_lamp.visible or farm.player.look.is_empty()), "开局没有灯笼就不带")
	var doc = JSON.parse_string(farm.session.ledger.to_json())
	doc.state.slots.append({"id": "lamp_01_1", "quantity": 1, "quality": 0})
	var ledger = farm.session._ledger()
	check(ledger.load_json(JSON.stringify(doc)).ok, "背包放进一盏纸灯笼")
	farm.session.ledger = ledger
	check(farm.session.carry_lamp() == "lantern_01", "背包里有纸灯笼：自动带上")
	farm._command_done("noop", {}, {"ok": true, "result": {}}, {}, {}, {})  # 每条命令做完都会按背包重定随身灯
	check(str(farm.player.look.get("lamp", {}).get("id", "")) == "lantern_01" and farm.player.carry_lamp != null, "主角腰间挂上纸灯笼")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(farm.save_root + "settings.cfg"))
	farm.queue_free()
	await process_frame

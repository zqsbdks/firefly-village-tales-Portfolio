extends SceneTree
## 成品贴图、正式绘制矩形和家具前景像素共同验收。座位数据只作为读入夹具。
const Layers = preload("res://ui/clear_farm/seat_layers.gd")
const Seats = preload("res://runtime/seats.gd")
const Npc = preload("res://ui/clear_farm/npc_sprite.gd")
const Hero = preload("res://ui/clear_farm/prop.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	for family in Seats.table():
		for dir in Seats.table()[family].dirs:
			var seats := Seats.make("test","test",family,dir,Vector2(35,93),Rect2i(0,0,1,1),"0,0")
			for seat in seats:
				var info := Layers.bind(seat,"protagonist")
				check(not info.is_empty() and (info.rect as Rect2).has_point(info.point), "%s/%s 每个座位都有图内对位" % [family,dir])
				if seat.pose == "lie": _bed_pixels(info, family + "/" + dir)
	var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/npc_roster.json"))
	check(roster.people.size() == 56, "正式名册包含全部 56 人")
	for person in roster.people: _test_sitter(str(person.id).trim_prefix("npc."))
	_test_sitter("protagonist")
	_test_outfit()
	_test_sleepers()
	print("Seat layers: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _bed_pixels(info: Dictionary, label: String) -> void:
	var original: Image = load(str(info.art)).get_image()
	var mask := Layers.cut_foreground(original,info.view)
	var r: Rect2 = info.rect
	var size := Vector2(mask.get_size())
	var cut := Vector2i(((info.cut-r.position)/r.size*size).round())
	var axis := Vector2i(info.axis)
	var covered := cut+axis*2
	var open := cut-axis*2
	check(mask.get_pixelv(open).a < 0.05 and mask.get_pixelv(covered).a > 0.60 and mask.get_pixelv(covered) == original.get_pixelv(covered), label + " 被沿两侧：枕头留空、被面是原图实像素")


func _test_sitter(who: String) -> void:
	var npc = Npc.new() if who != "protagonist" else null
	var hero = Hero.new() if npc == null else null
	if npc != null: npc.setup(who,Color.WHITE,"",null)
	else: hero.hero = Hero.load_hero("male")
	var raw: Dictionary = Npc._anchors_of(who, Npc.CHAIR_ANCHORS)
	var hip := Vector2(raw.seat[0],raw.seat[1])
	for fam in ["f03_01","armchair_chair","f07_05","park_bench_h100","restaurant_stool","tatami_cushion"]:
		for face in Seats.DIRS:
			var dir: String = face if Seats.table()[fam].dirs.has(face) else "down"
			for mirrored in [false, true]:
				var seat: Dictionary = Seats.make("t","t",fam,dir,Vector2(30,60),Rect2i(0,0,1,1),"0,0",mirrored)[0]
				seat.art_scale = Vector2(1.31,0.87) if mirrored else Vector2.ONE
				var actual := str({"left":"right","right":"left"}.get(face,face)) if mirrored else str(face)
				var info: Dictionary = npc.layer_for(seat) if npc != null else hero.layer_for(seat)
				if info.is_empty():
					check(false, who + " 缺少家具分层 " + fam)
					continue
				var part: Array
				if npc != null:
					npc.layer_seat = info
					npc.seat_bound = true
					npc.seat_pose = seat.pose
					npc.stance = "kneel" if seat.pose == "floor" else "sit"
					npc.face = actual
					npc._pose_now()
					part = npc.layer_part()
				else:
					hero.layer_seat = info
					hero.seat_pose = seat.pose
					hero.seat_cat = Seats.category(seat)
					hero.seat_face = actual
					hero.seated_t = 1.0
					part = hero.layer_parts()[0]
				var label := "%s %s %s flip=%s " % [who,fam,actual,mirrored]
				if part.is_empty():
					check(false, label + "缺少人物层")
					continue
				if npc != null:
					check(part[0].resource_path == "res://assets/characters/%s/chair.png" % who and part[3].position.x == mini(Seats.DIRS.find(actual),2)*96, label + "本人坐姿和朝向格")
				var xf: Transform2D = part[1]
				var dest: Rect2 = part[2]
				var src: Rect2i = Rect2i(part[3])
				var at := xf*(dest.position+hip)
				check(absf(at.y-info.point.y) < 0.02,label+"屁股落在座面行")
				if actual == "down": check(is_equal_approx(at.x,info.point.x), label+"正面居中")
				if actual == "up":
					check(is_equal_approx(src.size.y, hip.y) and is_equal_approx((xf*dest.end).y,at.y),label+"背坐截在座面")
					if fam == "f03_01":
						var img: Image = load(seat.art).get_image()
						var mask := Layers.cut_foreground(img,info.view)
						check(mask.get_pixel(28,32).a == 0 and mask.get_pixel(28,13).a > 0.8 and mask.get_pixel(13,49).a > 0.1,label+"座垫留底，椅背和腿在前片")
				elif info.has("inner"):
					# 实际读取人体那行的边，不用定位函数算出的 pivot 作预期值。
					var row := clampi(roundi(hip.y-3.5/absf(xf.y.y)),0,src.size.y-1)
					var back := -INF if actual == "left" else INF
					var textures: Array = [part[0]] if npc != null else hero._layer_textures(hero.hero.chair)
					for tex: Texture2D in textures:
						var im := tex.get_image()
						if im.is_compressed(): im.decompress()
						for x in src.size.x:
							if im.get_pixel(src.position.x+x,row).a8 <= 60: continue
							var x1 := (xf*(dest.position+Vector2(x,row))).x
							var x2 := (xf*(dest.position+Vector2(x+1,row))).x
							back = maxf(back,maxf(x1,x2)) if actual=="left" else minf(back,minf(x1,x2))
					var gap := (float(info.inner)-back) * (1 if actual=="left" else -1)
					check(gap >= 0 and gap <= 0.51,label+"实际后背贴椅背内边、无穿入")
	if npc != null: npc.free()
	else: hero.free()


func _test_outfit() -> void:
	var player := Hero.new()
	var look := {"hair":{"id":"02"},"face":{"id":"01"},"top":{"id":"02","color":"4776aa"},"bottom":{"id":"02"},"shoes":{"color":"7a4535"}}
	var seat: Dictionary = Seats.make("t","t","armchair_chair","left",Vector2(26,49),Rect2i(0,0,1,1),"0,0")[0]
	for gender in ["male","female"]:
		player.set_hero_gender(gender,look if gender=="male" else {})
		player.seat_pose = "chair"
		player.seat_face = "left"
		player.seat_cat = Seats.category(seat)
		player.seated_t = 1.0
		player.layer_seat = player.layer_for(seat)
		var parts := player.layer_parts()
		check(parts.size() >= 5,gender+" 拆开绘制身体、头发、上衣、下装和鞋")
		var styles := {}
		for part in parts:
			var path: String = part[0].resource_path
			styles[path.get_file().get_basename().get_slice("_",2)] = [path, part[4]]
			check(part[1] == parts[0][1] and part[2] == parts[0][2] and part[3] == parts[0][3],gender+" 所有换装部件同帧对位")
		if gender=="male":
			check(styles.top[0].contains("parts/top_02/") and styles.top[1].is_equal_approx(Color("4776aa")), "换上蓝色的第二件上衣")
			check(styles.bottom[0].contains("parts/bottom_02/") and styles.hair[0].contains("parts/hair_02/") and styles.has("face") and styles.shoes[1].is_equal_approx(Color("7a4535")), "裤子、发型、眼镜和鞋色均随坐姿保留")
	player.free()


func _test_sleepers() -> void:
	var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/npc_roster.json"))
	for person in roster.people:
		var who := str(person.id)
		var npc := Npc.new()
		npc.setup(who,Color.WHITE,"",null)
		for family in ["f05_04","ni_g_bedroom_1_1"]:
			var beds := Seats.make("t","t",family,"down",Vector2(42,75),Rect2i(0,0,1,1),"0,0")
			var bed: Dictionary = beds.back()
			npc.layer_seat = npc.layer_for(bed)
			npc.seat_bound = true
			npc.seat_pose = "lie"
			npc.stance = "lie"
			npc._pose_now()
			var part := npc.layer_part()
			if part.is_empty(): check(false,who+" 没有睡头"); continue
			var bounds: Rect2 = (part[1] as Transform2D)*(part[2] as Rect2)
			var pos: Vector2 = npc.layer_seat.point
			var cut: Vector2 = npc.layer_seat.cut
			check(bounds.has_point(pos) and absf(bounds.get_center().x-pos.x) < 0.1 and is_equal_approx(bounds.size.x,Layers.HEAD_WIDTH*npc.body_k),who+" 睡头宽度与角色等比，枕位在头内")
			check(part[0] == npc._pose_sheet and part[3].position.x >= 288 and bounds.position.y < cut.y and bounds.end.y > cut.y,who+" 睡头下缘进入自己床的被子")
		npc.free()

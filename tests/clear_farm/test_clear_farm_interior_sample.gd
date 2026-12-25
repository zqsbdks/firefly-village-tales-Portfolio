extends SceneTree
## 春季普通工作日，逐段核对本批住户的行程和出口。另按 1/4 游戏分钟取真实活动位置。
const Village = preload("res://runtime/villagers.gd")
const Routes = preload("res://runtime/villager_routes.gd")
const Maps = preload("res://runtime/tile_maps.gd")
const Seats = preload("res://runtime/seats.gd")
const SeatLayers = preload("res://ui/clear_farm/seat_layers.gd")
const Session = preload("res://runtime/game_session.gd")
const FIRST_AND_SINGLE_SHOPS := ["room_kuno", "room_kuze", "room_saegusa", "room_boat", "room_forester", "room_hamano", "room_mayor", "room_katayama", "room_grocery", "room_grocery_2f", "room_bug_shop", "room_carpenter"]
const TWO_FLOOR := ["room_shared", "room_takahashi", "room_nomura", "room_asakura", "room_kashiwagi", "room_research", "room_repair", "room_dyework", "room_ranch", "room_restaurant", "room_smithy"]
const UPPER_FLOORS := ["room_shared_2f", "room_takahashi_2f", "room_nomura_2f", "room_asakura_2f", "room_kashiwagi_2f", "room_research_2f", "room_repair_2f", "room_dyework_2f", "room_ranch_2f", "room_restaurant_2f", "room_smithy_2f"]
const AREAS := FIRST_AND_SINGLE_SHOPS + TWO_FLOOR + UPPER_FLOORS
const PUBLIC_AREAS := ["room_post", "room_hall", "room_shrine_office", "room_office", "room_office_2f", "room_clinic", "room_clinic_2f", "room_school", "room_school_2f", "room_onsen_bath", "room_onsen_men_change", "room_onsen_men", "room_onsen_women_change", "room_onsen_women"]
const PUBLIC_STAIRS := ["room_office", "room_clinic", "room_school"]
## 第四批开工前在 64ae819f3 同一晴天逐人采样。
const BASELINE_JUMPS := {
	"npc.asakura_masaomi": 2,   # 2026-11-22 朝仓家加密样板：客间闲逛落点变了，收尾两次回到路线起点（同千夏的既有跳变）
	"npc.asakura_nao": 0,
	"npc.asakura_chinatsu": 8,
	"npc.kuze_moriichi": 0,
	"npc.kuze_kozumi": 1,
	"npc.fujino_sohei": 0,
	"npc.fujino_harue": 2,
	"npc.matsubara_kosuke": 1,
	"npc.matsubara_noriko": 4,
	"npc.matsubara_haruto": 5,
	"npc.matsubara_rio": 4,
	"npc.matsubara_yota": 9,   # 2026-11-22 室内推广第一批：房间加密后闲逛落点变化，多一次回路线起点
	"npc.hanai_shogo": 1,
	"npc.hanai_kano": 0,
	"npc.hanai_yui": 0,
	"npc.hanai_yu": 0,
	"npc.mizusawa_shugo": 3,
	"npc.mizusawa_nao": 5,
	"npc.mizusawa_toru": 0,
	"npc.kashiwagi_nobuhiko": 0,
	"npc.kashiwagi_miki": 0,
	"npc.kashiwagi_saho": 0,
	"npc.kashiwagi_suzu": 3,
	"npc.kurokawa_genzo": 0,
	"npc.kurokawa_suzune": 0,
	"npc.katagiri_gaku": 1,
	"npc.morita_tetsuo": 3,
	"npc.morita_fumie": 0,
	"npc.morita_maho": 0,
	"npc.hamano_shokichi": 0,
	"npc.hamano_minato": 0,
	"npc.hamano_konagi": 0,
	"npc.hayase_seiichi": 2,   # 2026-11-22 室内推广第二批：房间加密后闲逛落点变化，多一次回路线起点
	"npc.hayase_azusa": 1,
	"npc.hayase_itsuki": 0,
	"npc.tadokoro_jin": 0,
	"npc.tadokoro_sumie": 0,
	"npc.tadokoro_hiyori": 0,
	"npc.oribe_saya": 1,
	"npc.oribe_anzu": 1,
	"npc.tachibana_yuma": 0,
	"npc.sakaki_reiji": 2,
	"npc.katayama_tatsuo": 1,
	"npc.katayama_fumi": 2,
	"npc.saeki_shiro": 0,
	"npc.nanjo_ritsu": 0,
	"npc.urata_iwao": 0,
	"npc.urata_minoru": 1,
	"npc.takahashi_yuki": 0,
	"npc.takahashi_osamu": 0,
	"npc.saegusa_toshi": 1,
	"npc.saegusa_wataru": 2,
	"npc.nomura_keisuke": 10,
	"npc.nomura_miho": 2,
	"npc.nomura_momo": 2,
	"npc.kuno_saku": 1,
}
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	create_timer(300).timeout.connect(func(): OS.kill(OS.get_process_id()))
	call_deferred("_run")

func _run() -> void:
	var village := Village.new()
	check(village.configure().ok, "日程初始化")
	var context: Dictionary = village._ctx({"day": 1, "season": "spring", "weather": "sun", "minute": 360})
	var residents := 0
	for id: String in Village.ids():
		residents += 1
		var prev := {}
		var legs := 0
		var portals := 0
		for leg in village._plan(id, context):
			if leg.place == "offmap/海上" or prev.get("place", "") == "offmap/海上":
				check(id == "npc.hamano_minato", "凑按日程出海与返港")
			elif not prev.is_empty() and (leg.area != prev.area or leg.pos.distance_to(prev.pos) > 0.5):
				check(not leg.route.is_empty() and leg.arr > leg.dep, "%s 去 %s 有连续路线" % [id, leg.place])
				if not leg.route.is_empty():
					legs += 1
					var pieces: Array = leg.route.legs
					check(pieces[0].points[0].distance_to(prev.pos) < 0.1 and pieces.back().points[-1].distance_to(leg.pos) < 0.1, "%s 路线起终点 %s" % [id,leg.place])
					for j in range(1, pieces.size()):
						var a: Dictionary = pieces[j-1]
						var b: Dictionary = pieces[j]
						var crossed := false
						for door in Routes.portals(a.area):
							if door.to == b.area and door.at.distance_to(a.points[-1]) < 0.1 and door.arrive.distance_to(b.points[0]) < 0.1: crossed = true
						check(crossed, "%s 经过真实出入口 %s→%s" % [id,a.area,b.area])
						portals += 1
			prev = leg
		var bad := ""
		var jumps := []
		var last := {}
		for tick in range(360 * 4, 1560 * 4):
			var at: Dictionary = village._locate(id, context, tick * 0.25)
			var at_sea: bool = id == "npc.hamano_minato" and at.place == "offmap/海上" and at.area == ""
			if not at_sea and not Routes.walkable(at.area, at.pos) and bad == "": bad = "%s @ %.2f %s" % [at.area,tick * 0.25,at.pos]
			if not last.is_empty() and at.area == last.area and at.pos.distance_to(last.pos) > (float(Village.config().run) * 0.25 + 0.1) * 16:
				jumps.append("%.2f %s %s→%s" % [tick * 0.25, at.area,last.pos,at.pos])
			last = at
		check(jumps.size() <= BASELINE_JUMPS.get(id, -1), "%s 全天跳位不多于主线 %d 次" % [id, BASELINE_JUMPS.get(id, -1)])
		check(bad == "", "%s 全天位置可走 %s" % [id,bad])
		# 底层日程和停留期闲逛分别投影。记录交界处的实际跳变，供验收逐项确认。
		print("DAY ", id, " routes=",legs," portals=",portals," samples=4800 jumps=",JSON.stringify(jumps))
		check(legs > 0 and prev.place.begins_with(str(Village.person(id).room)) and str(prev.place).contains("床边"), "%s 日程结束在自己床边" % id)
	check(residents == BASELINE_JUMPS.size(), "四批覆盖全村 56 人")
	for area in AREAS + PUBLIC_AREAS:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % area))
		var mismatch := []
		for y in int(data.size[1]):
			for x in int(data.size[0]):
				if Maps.walkable(area, Vector2(x+0.5,y+0.5)*16) != bool(data.codes[data.rows[y][x]].walk): mismatch.append([x,y])
		check(mismatch.is_empty(), "%s 图面占地和正式碰撞逐格一致 %s" % [area,mismatch])
		for seat in Seats.map_seats(area):
			check(seat.has("art_scale"), "%s 坐卧点使用当前家具的缩放" % seat.id)
	var plans: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/interior_sample_plans.json"))
	for house in plans.values():
		for floor_plan in house.floors:
			for room in floor_plan.rooms:
				var hangings: Array = room.furniture.filter(func(piece): return piece[0] == "w" and not str(piece[1]).contains("window"))
				check(hangings.size() >= 2 and hangings.size() <= 4, "%s %s 主墙有二至四件挂设" % [floor_plan.id,room.name])
	_check_shop_counters()
	_check_rugs(plans)
	_check_stairs(plans)
	_check_sizes()
	_check_player_interactions()
	_check_previous_save()
	print("住家室内：%d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


## 七家的柜台沿用 70e3d258f 坐标。顾客能从门口到柜台，店员能绕到柜后。
func _check_shop_counters() -> void:
	var counters := {
		"room_post": [Vector2(5.5, 12.5), Vector2(5.5, 10.5)],
		"room_shrine_office": [Vector2(5.5, 12.5), Vector2(5.5, 10.5)],
		"room_clinic": [Vector2(3.5, 13.5), Vector2(3.5, 11.5)],
		"room_office": [Vector2(7.5, 13.5), Vector2(7.5, 11.5)],
		"room_onsen_bath": [Vector2(8.5, 4.5), Vector2(8.5, 2.5)],
		"room_bug_shop": [Vector2(5.5, 12.5), Vector2(5.5, 10.5)],
		"room_repair": [Vector2(5.5, 12.5), Vector2(5.5, 10.5)],
		"room_dyework": [Vector2(3.5, 14.5), Vector2(2.5, 12.5)],
		"room_ranch": [Vector2(3.5, 13.5), Vector2(3.5, 11.5)],
		"room_restaurant": [Vector2(8.5, 11.5), Vector2(8.5, 9.5)],
		"room_smithy": [Vector2(3.5, 13.5), Vector2(2.5, 11.5)],
		"room_carpenter": [Vector2(3.5, 24.5), Vector2(2.5, 22.5)],
	}
	for area in counters:
		var points: Dictionary = Maps.facts(area).points
		check(points["柜台前"] == counters[area][0] * 16 and points["柜台后"] == counters[area][1] * 16, area + " 买卖双方原位")
		for mark in ["柜台前", "柜台后"]:
			check(Routes.route(area, points["进门"], area, points[mark]).get("ok", false), area + " 门口可达" + mark)

	var idle: Dictionary = preload("res://runtime/villager_idle.gd").rules()
	for area in ["room_bug_shop", "room_repair", "room_smithy", "room_post"]:
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % area))
		for stand in idle.shops[area].browse:
			var facing := Vector2i(int(stand[0]), int(stand[1])) + Vector2i.UP
			check(stand[2] == "up" and layout.rows[facing.y][facing.x] == "L", area + " 看货站正对陈列家具")


## 凹角地毯即使中心在房内，也可能有一端伸进黑边。逐格检查可见外框。
func _check_rugs(plans: Dictionary) -> void:
	var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/interior_sample_scale.json"))
	var sizes := {}
	for family in profile.by_art:
		if family == "runner" or family.begins_with("rug_"):
			for art in profile.by_art[family]:
				sizes[art] = Vector2(profile.targets[family][0], profile.targets[family][1])
	for area in TWO_FLOOR:
		for fl in plans[area.trim_prefix("room_")].floors:
			for room in fl.rooms:
				var floor_rects := []
				for r in room.rects: floor_rects.append(Rect2i(r[0], r[1], r[2], r[3]))
				for item in room.furniture:
					if item[0] != "r": continue
					check(sizes.has(item[1]), "%s %s 地毯有型号" % [fl.id, room.name])
					if not sizes.has(item[1]): continue
					var size: Vector2 = sizes[item[1]]
					var bounds := Rect2(Vector2(item[2],item[3]) - size / 2, size).grow(-0.001)
					var fits := true
					for y in range(floori(bounds.position.y), ceili(bounds.end.y)):
						for x in range(floori(bounds.position.x), ceili(bounds.end.x)):
							if not floor_rects.any(func(r): return r.has_point(Vector2i(x,y))): fits = false
					check(fits, "%s %s 地毯留在房内" % [fl.id, room.name])


## 比较每排最外侧的墙边。内部隔间按各层用途独立划分。
func _outline(layout: Dictionary) -> Dictionary:
	var outline := {}
	for part in layout.rooms:
		var r: Array = part.rect
		for y in range(int(part.beam), int(r[1] + r[3])):
			var span := Vector2i(int(r[0]), int(r[0] + r[2]))
			if outline.has(y):
				span = Vector2i(mini(span.x, outline[y].x), maxi(span.y, outline[y].y))
			outline[y] = span
	return outline


func _check_stairs(plans: Dictionary) -> void:
	for area in TWO_FLOOR + PUBLIC_STAIRS:
		var floors: Array = plans[area.trim_prefix("room_")].floors
		var lower: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % area))
		var upper: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s_2f.json" % area))
		check(lower.size == upper.size and _outline(lower) == _outline(upper), area + " 两层外围墙边逐排对齐")
		var up: Array = floors[0].stairs[0]
		var down: Array = floors[1].stairs[0]
		check(up.slice(0, 3) == down.slice(0, 3) and up[3] == "上楼" and down[3] == "下楼", area + " 梯宽及方向对位")
		check(Maps.facts(area).points["楼梯下"] == Maps.facts(area + "_2f").points["楼梯上"], area + " 梯前落脚点同格")


func _check_player_interactions() -> void:
	var s := Session.new()
	s.configure_map("clear_farm")
	s.new_game()
	check(s.advance_time(360, false).ok, "推进到营业时间")
	for area in TWO_FLOOR + UPPER_FLOORS + ["room_carpenter", "room_clinic_2f"]:
		var assigned: Dictionary = s.bed_plan(area)
		for place in assigned:
			var point_name := str(place).get_slice("/",1)
			var who: String = Village.id_by_name(point_name.trim_prefix("床边·"))
			var seat: Dictionary = s._seat_by_id(assigned[place])
			var offsets: Dictionary = SeatLayers.bed_stands(who, seat)
			var xy: Array = offsets.get("preferred", [])
			check(xy.size() == 2, place + " 登记床边站点")
			if xy.size() == 2:
				var stand: Vector2 = (seat.foot + Vector2(xy[0],xy[1]) * seat.art_scale).round()
				check(stand == Maps.facts(area).points[point_name] and Maps.walkable(area, stand), place + " 按实际床款缩放到达本人站点")
	var trips := [["shop_street", "room_grocery", "room_grocery_2f", "room_grocery", "shop_street"]]
	for area in AREAS + PUBLIC_STAIRS + ["room_post", "room_hall", "room_shrine_office", "room_onsen_bath"]:
		if area.begins_with("room_grocery") or area in UPPER_FLOORS: continue
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/layouts/%s.json" % area))
		var outdoors: String = layout.exits[0].to
		if area in TWO_FLOOR + PUBLIC_STAIRS:
			trips.append([outdoors, area, area + "_2f", area, outdoors])
		else:
			trips.append([outdoors,area,outdoors])
	for trip in trips:
		var visit := s
		if trip[1] == "room_bug_shop":
			visit = Session.new()
			visit.configure_map("clear_farm")
			visit.new_game()
			visit.advance_time(360, false)
			visit._area = trip[0]
			for door in Maps.facts(trip[0]).exits:
				if Session.World.tile_target(door).get("area", "") == trip[1]:
					visit.set_player_position(Maps.exit_rect(door).get_center() + Vector2.DOWN * 16)
					check(visit.travel_tile(door.name).get("error", "") == "door_locked", "斗虫店周一休息时店门上锁")
			visit._area = "farm"
			visit.set_player_position(Session.ClearMap.SPAWN)
			check(visit.command("sleep").ok and visit.advance_time(360, false).ok, "推进到斗虫店周二营业时间")
		visit._area = trip[0]
		for dest in trip.slice(1):
			var traveled := false
			for door in Maps.facts(visit.current_area()).exits:
				var target: Dictionary = Session.World.tile_target(door)
				if target.get("area", "") != dest: continue
				var rect := Maps.exit_rect(door)
				var approach := rect.get_center()
				if door.kind == "门": approach += Vector2.DOWN * 16
				visit.set_player_position(approach)
				var result: Dictionary = visit.travel_tile(door.name)
				traveled = result.ok and visit.current_area() == dest and Maps.walkable(dest, visit.player_position)
				break
			check(traveled, "玩家从实际触发区进出或换层到 " + dest)
	for area in AREAS + PUBLIC_AREAS:
		s._area = area
		var has_beds: bool = Maps.facts(area).points.keys().any(func(n): return str(n).begins_with("床边·"))
		var poses := ["chair", "lie"] if has_beds or area == "room_clinic" else ["chair"]
		for pose in poses:
			var used := false
			for seat in Seats.map_seats(area):
				if seat.pose != pose: continue
				var rect: Rect2i = seat.cells
				for y in range(rect.position.y - 1, rect.end.y + 1):
					for x in range(rect.position.x - 1, rect.end.x + 1):
						var near := (Vector2(x,y) + Vector2(0.5,0.5)) * 16
						if not Maps.walkable(area,near) or Seats.distance(seat,near) > Seats.REACH: continue
						s.set_player_position(near)
						if s.player_position != near or not s.sit(seat.id).ok: continue
						used = s.seat_of("player") == seat.id and s.seated_in(area).player.pose == pose and s.stand().ok and s.player_position == near
						break
					if used: break
				if used: break
			check(used, "%s 从可走格使用 %s 并起身" % [area,pose])


func _check_previous_save() -> void:
	var path := "user://interior_sample_%s.json" % OS.get_process_id()
	var s := Session.new()
	s.configure_map("clear_farm")
	s.new_game()
	for area in ["room_katayama", "room_mayor", "room_asakura", "room_shared_2f", "room_carpenter", "room_clinic_2f"]:
		var pos := Vector2(72,72) if area == "room_clinic_2f" else Vector2(552,392) if area == "room_katayama" else Vector2(40,72) if area == "room_shared_2f" else Vector2(Maps.facts(area).points["家里"])
		s._area = area
		s.player_position = pos
		check(s.save_game(path).ok, "写入玩家落脚点 " + area)
		var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		doc.config_hash = Session.INTERIOR_BATCH_THREE_HASH if area == "room_clinic_2f" else Session.INTERIOR_BATCH_TWO_HASH if area == "room_carpenter" else Session.BEFORE_INTERIOR_SAMPLE if area == "room_katayama" else Session.INTERIOR_BATCH_ONE_HASH if area in UPPER_FLOORS else Session.INTERIOR_SAMPLE_HASH
		var handle := FileAccess.open(path, FileAccess.WRITE)
		handle.store_string(JSON.stringify(doc))
		handle.close()
		var again := Session.new()
		again.configure_map("clear_farm")
		var got: Dictionary = again.load_game(path)
		check(got.ok and again.current_area() == area, "11-21 之前的本户档能读 %s %s" % [area,got])
		check(Maps.walkable(area,again.player_position) and (not Maps.walkable(area,pos) or again.player_position == pos), "旧落脚点修正及其他室内原地读档 " + area)

## 从正式场景的贴图可见框量尺寸，覆盖新椅子与床，以及墙面、地面和桌架上的各个型号。
func _check_sizes() -> void:
	var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/map_grid/interior_sample_scale.json"))
	var sizes := {}
	for family in profile.by_art:
		for art in profile.by_art[family]:
			var file := str(art)
			if file.begins_with("sv:"):
				var key := file.trim_prefix("sv:")
				file = "style_variety/" + (key if key.count("_") == 2 else key + "_down") + "_map"
			sizes["res://assets/map_interior/" + file + ".png"] = Vector2(profile.targets[family][0], profile.targets[family][1])
	var pixels := {}
	for area in AREAS + PUBLIC_AREAS:
		var scene: Node = load(Maps.MAPS[area].scene).instantiate()
		for layer in ["贴地", "摆设"]:
			for sprite in scene.get_node(layer).get_children():
				if not sprite is Sprite2D or sprite.texture == null: continue
				var path: String = sprite.texture.resource_path
				if not sizes.has(path): continue
				if not pixels.has(path): pixels[path] = Vector2(sprite.texture.get_image().get_used_rect().size)
				var ratio: Vector2 = pixels[path] * sprite.scale / (sizes[path] * 16.0)
				check(absf(1-ratio.x) <= 0.08 and absf(1-ratio.y) <= 0.08, "%s %s 可见尺寸符合型号" % [area, path])
		scene.free()

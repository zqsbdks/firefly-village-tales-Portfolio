extends SceneTree
## 描边误判扫描（2026-11-12，用户问不能互动的花丛、石头被描白边）：全图每个捕虫点、采集点按描边同一套找法（_map_object_at）看会描哪件摆设，
## 打印摆设的图名和大小，人工看有没有把装饰的花丛、灌木、大石头当成要描的东西。
## 用法：Godot --headless --path . --script res://tools/qa/play_experience/scan_outline.gd
const Map = preload("res://runtime/clear_farm_map.gd")

var farm


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://scan_outline/"
	root.add_child(farm)
	for i in 10: await process_frame
	farm.start_new_game("", {"name": "扫描", "gender": "male", "farm": ""})
	farm._close_modal()
	for i in 10: await process_frame
	var spots := []
	for id in Map.CAPTURE_SPOTS: spots.append(["捕虫", str(id), Map.capture_area(id), Map.capture_spot(id)])
	for id in Map.FORAGE_SPOTS: spots.append(["采集", str(id), Map.forage_area(id), Map.forage_spot(id)])
	var areas := {}
	for s in spots: areas[s[2]] = true
	var hits := {}
	for a in areas:
		farm.session._area = a
		farm._apply_area()
		farm._sync_view(true)
		for i in 4: await process_frame
		if farm.area != a: print("进不去 ", a); continue
		for s in spots:
			if s[2] != a: continue
			var o = farm._map_object_at(s[3])
			var tex := "" if o == null else str(o.texture.resource_path).get_file()
			var key := "%s|%s" % [s[0], tex]
			hits[key] = hits.get(key, 0) + 1
			if o != null: print("描 %s %s %s %s 大小 %s" % [s[0], s[1], a, tex, o.get_rect().size])
	print("合计：", hits)
	quit()

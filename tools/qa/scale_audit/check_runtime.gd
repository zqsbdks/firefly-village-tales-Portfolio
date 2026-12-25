extends SceneTree
## 可选独立核对。在已经导入的同基线副本运行；只写调用者指定的审计 JSON。
const Maps = preload("res://runtime/tile_maps.gd")
const Config = preload("res://runtime/game_config.gd")
const Farm = preload("res://ui/clear_farm/farm.gd")
const Museum = preload("res://runtime/museum.gd")
const View = preload("res://ui/clear_farm/museum_view.gd")
const Tanks = preload("res://ui/museum/exhibit_view.gd")
const Exhibit = preload("res://core/museum_exhibit.gd")

func museum_data() -> Array:
	var farm = Farm.new()
	farm._art_loaded = farm.art.load_default().get("ok",false)
	var insects := View.insect_ids(farm)
	var fish := View.fish_ids(farm)
	var out := []
	for hall in Museum.HALLS:
		var ids := Museum.entries(hall[0],fish,insects)
		for j in mini(ids.size(),int(hall[4])*int(hall[5])):
			var number := int(j / int(hall[5]))
			var point := Museum.case_point(hall[0],number+1)
			var points: Dictionary = Maps.facts(hall[2]).points
			if not points.has(point): continue
			var tex := View.entry_icon(farm,ids[j],"map")
			if tex == null: continue
			var p: Vector2 = points[point]+Vector2(0,-7.5)
			out.append([hall[1],hall[2],point,[p.x/16,p.y/16],ids[j],View.entry_name(farm,ids[j]),tex.resource_path,mini(int(hall[5]),ids.size()-number*int(hall[5]))])
	for hall in Exhibit.halls():
		for c in hall.cases:
			var p: Vector2 = Maps.facts(hall.area).points[Exhibit.point_name(c.id)]
			var rect := Exhibit.world_rect(c,p)
			var at := [rect.position.x/16,rect.position.y/16]
			out.append(["鱼缸",hall.area,c.id,at,c.id,c.theme,Exhibit.theme(c).map,[rect.size.x,rect.size.y]])
			for entry in c.items:
				var info := Tanks.item_info(farm,entry[0])
				if info.icon != null:
					out.append(["缸中鱼",hall.area,c.id,at,entry[0],info.name,info.icon.resource_path,Exhibit.map_length(info.size_cm)])
	farm.free()
	return out


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("需要一个输出 JSON 路径")
		quit(2)
		return
	var results := {}
	for area in Maps.MAPS:
		if area == "interior_demo":
			continue
		var scene = load(Maps.MAPS[area].scene).instantiate()
		var grid: PackedByteArray = Maps.facts(area).blocked
		var counts := {}
		for obj in scene.objects():
			if obj.texture == null:
				continue
			var total := 0
			for cell in scene.object_cells(obj):
				if scene.in_map(cell) and grid[cell.y * scene.size.x + cell.x]:
					total += 1
			counts[str(obj.name)] = total
		results[area] = counts
		scene.free()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		printerr("不能写入 " + args[0])
		quit(2)
		return
	file.store_string(JSON.stringify({"objects": results, "decor": Config.DECOR,"museum":museum_data()}, "\t"))
	file.close()
	print("已核对 %d 张地图，读取 %d 种摆放定义" % [results.size(), Config.DECOR.size()])
	quit()

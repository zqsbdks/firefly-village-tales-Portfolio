extends SceneTree
## 在正式游戏界面里把人放到指定位置截图（2026-11-11，“地图与世界”会话）：看房子、树、摆设和人的前后遮挡，各种天气、季节的画面。
## 用法（要出画面）：Godot_console --path . --position -6000,-6000 --resolution 1280x720 --script res://tools/qa/world_audit/capture_spots.gd -- [out=<目录>] [only=<名字前缀>]
## SPOTS 每项 [名字, 地图, 格 x, 格 y, 天气, 季节, 分钟]；天气、季节、分钟留空照当前。人站在格子下沿（和走路时一样按脚底排序）。

## 默认是 2026-11-11 全面检查用的那一组（reports/world_audit_20261111/截图/）；别的位置写成同样格式的 JSON，用 spots=<文件> 传进来。
const SPOTS := [
	["01_商店街_杂货店屋顶后", "shop_street", 28, 23, "", "", 0],
	["02_商店街_樱花树冠下", "shop_street", 36, 37, "", "", 0],
	["03_商店街_广场_雨", "shop_street", 45, 43, "rain", "", 0],
	["04_商店街_广场_雷雨", "shop_street", 45, 43, "storm", "", 0],
	["05_商店街_广场_雪_冬", "shop_street", 45, 43, "snow", "winter", 0],
	["06_商店街_广场_冰雹", "shop_street", 45, 43, "hail", "", 0],
	["07_商店街_广场_大风", "shop_street", 45, 43, "wind", "", 0],
	["08_商店街_广场_雾", "shop_street", 45, 43, "fog", "", 0],
	["09_商店街_广场_夜里", "shop_street", 45, 43, "sun", "", 1290],
	["10_农场_家门口_冬", "farm", 46, 18, "", "winter", 0],
	["11_伏流洞_下雨", "underground_stream", 9, 75, "rain", "", 0],
	["12_杂货店里_雾", "room_grocery", 5, 12, "fog", "", 0],
	["13_风铃巷_南边两栋", "furinkoji", 40, 54, "", "", 0],
	["14_千年杉林_斜河上的桥", "cedar_forest", 21, 41, "", "", 0],
	["15_伏流洞_河边", "underground_stream", 36, 63, "", "", 0],
]

var farm
var queue := []
var waiting := 0
var current: Array = []
var out_dir := "res://.test_runs/world_audit_shots/"
var only := ""
var spots: Array = SPOTS


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		if a.begins_with("only="): only = a.substr(5)
		if a.begins_with("spots="):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(a.substr(6)))
			if d is Array: spots = d
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	call_deferred("_start")


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://world_audit_spots/"
	root.add_child(farm)
	await process_frame
	print("SPOTS 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	for s in spots:
		if only == "" or str(s[0]).begins_with(only): queue.append(s)
	process_frame.connect(_step)
	_next()


func _next() -> void:
	if queue.is_empty():
		print("SPOTS 完")
		quit()
		return
	current = queue.pop_front()
	var map: String = current[1]
	var pos := Vector2((float(current[2]) + 0.5) * 16.0, (float(current[3]) + 0.9) * 16.0)
	farm.session._area = map
	farm.session.player_position = pos
	# 进图后马上关掉剧情检查（2026-11-15 地图修复：原来进图时先演了首次到访的过场，出场人物按主角身边摆位、主角被挪走，
	# 地图-11“断桥上站着村民”就是这样拍出来的）
	farm._arrive({"ok": true, "area": map, "position": pos})
	farm.story_check = false
	farm._close_modal()
	if str(current[5]) != "" and farm.tile_maps.has(map): farm.tile_maps[map].set_season(str(current[5]))
	waiting = 10


func _step() -> void:
	if waiting <= 0: return
	if int(current[6]) > 0 and farm.tint != null: farm.tint.color = farm._area_tint(int(current[6]))
	if str(current[4]) != "" and farm.weather_fx != null:
		farm.state["weather"] = str(current[4])  # 雾是界面自己画的（farm.gd 看 state.weather），其余六种在天气层
		farm.weather_fx.set_weather(str(current[4]), not _interior(str(current[1])))
	waiting -= 1
	if waiting == 1: farm._close_modal()
	if is_instance_valid(farm.tip_panel): farm.tip_panel.visible = false  # 首周引导的便签提示会挡住画面
	# 到了地方会自动演剧情（开场、好感剧情），画面变暗：截图时都跳过（2026-11-12）
	farm.story_check = false
	if is_instance_valid(farm.story_view): farm.story_view.skip_all()
	if waiting == 0:
		var path := ProjectSettings.globalize_path(out_dir.path_join(str(current[0]) + ".png"))
		root.get_texture().get_image().save_png(path)
		print("SPOTS 截图 ", current[0], " ", farm.session.current_area(), " ", farm.player.position)
		_next()


func _interior(map: String) -> bool:
	return preload("res://runtime/clear_world.gd").AREAS.get(map, {}).get("interior", false)

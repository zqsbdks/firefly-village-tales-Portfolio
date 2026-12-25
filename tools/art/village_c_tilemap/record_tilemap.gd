extends SceneTree
## 商店街 C 图块版的走动录像（照 record_village_c.gd，路线相同）：打开 play_village_c_tilemap.tscn，沿 ROUTE 逛一圈。每段按挡路格子寻路（AStarGrid2D，斜走只在两边都不挡时），
## 每帧按跑步速度朝下一个路点走，镜头跟随和遮挡渐隐都是场景自己的。用 Godot 的录像模式运行（要窗口）：
## Godot_console --path . --resolution 1920x1080 --write-movie <输出.avi> --fixed-fps 30 --script res://tools/art/village_c_tilemap/record_tilemap.gd
## 再用 ffmpeg 转 MP4（-c:v libx264 -pix_fmt yuv420p -crf 30）。AVI 原片很大，放在 .test_runs/，不进仓库。
## 途中换季、换时间（SEASON_AT）：第 10 段起夏天，第 20 段起秋天傍晚，第 29 段起冬天夜里，一段录像看完四季和昼夜。
const SPEED := 7.0 * 16.0  # 跑步，每秒 7 格
# 终点站 → 下层主街 → 石阶上中层 → 广场 → 村务所门前 → 北路石阶上上层 → 上层西边住家 → 上层东边 → 回石阶下中层 → 餐馆 →
# 斗虫用品店 → 池塘公园 → 东石阶下下层 → 诊所 → 果园门口 → 操场 → 海边路 → 木桥 → 河边码头 → 野村家 → 回终点站。
const ROUTE := [[4, 67], [26, 67], [44, 66], [46, 56], [46, 49], [50, 45], [50, 38], [62, 37], [63, 30], [63, 22], [58, 17], [40, 17],
	[18, 15], [40, 17], [62, 16], [82, 17], [92, 16], [63, 20], [63, 30], [70, 41], [83, 41], [93, 40], [88, 44], [88, 56], [88, 66],
	[75, 65], [74, 69], [56, 68], [56, 72], [56, 68], [30, 68], [30, 80], [30, 84], [30, 79], [39, 80], [20, 78], [14, 67], [4, 67]]
const SEASON_AT := {10: ["summer", 0], 20: ["autumn", 1], 29: ["winter", 2]}
var game
var astar := AStarGrid2D.new()
var path := PackedVector2Array()
var leg := 0
var frames := 0


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	game = load("res://tools/art/village_c_tilemap/play_village_c_tilemap.tscn").instantiate()
	game.input_enabled = false
	root.add_child(game)
	astar.region = Rect2i(0, 0, game.W, game.H)
	astar.cell_size = Vector2(16, 16)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in game.H:
		for x in game.W:
			astar.set_point_solid(Vector2i(x, y), game.blocked[y * game.W + x] == 1)
	game.player.position = (Vector2(ROUTE[0][0], ROUTE[0][1]) + Vector2(0.5, 0.9)) * 16.0
	game.camera.reset_smoothing()
	game.hud.visible = false
	_next_leg()
	process_frame.connect(_step)


func _next_leg() -> void:
	leg += 1
	if leg >= ROUTE.size():
		print("RECORD done, frames ", frames)
		quit()
		return
	if SEASON_AT.has(leg):
		game.map.set_season(SEASON_AT[leg][0])
		game.daynight.set_phase(SEASON_AT[leg][1])
	var from := Vector2i(int(game.player.position.x / 16.0), int(game.player.position.y / 16.0))
	var to := Vector2i(ROUTE[leg][0], ROUTE[leg][1])
	var cells := astar.get_id_path(from, to)
	if cells.is_empty():
		print("RECORD 走不到：", from, " → ", to)
		_next_leg()
		return
	path = PackedVector2Array()
	for c in cells:
		path.append((Vector2(c) + Vector2(0.5, 0.9)) * 16.0)


func _step() -> void:
	frames += 1
	var budget := SPEED / 30.0
	while budget > 0.0 and not path.is_empty():
		var d: Vector2 = path[0] - game.player.position
		if d.length() <= budget:
			game.player.position = path[0]
			budget -= d.length()
			path.remove_at(0)
		else:
			game.player.position += d.normalized() * budget
			budget = 0.0
	if path.is_empty():
		_next_leg()

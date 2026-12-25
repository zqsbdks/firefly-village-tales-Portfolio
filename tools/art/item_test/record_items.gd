extends SceneTree
## 物品试验的截图和录像：在商店街 C 图块版的试验区按固定路线走一圈——开图鉴（没钓到是剪影）、砍杉树、捡木头、收胡萝卜、
## 种地浇水过两天、捡香菇、拿起再放下储物箱、钓鲫鱼、再开图鉴、换季看枯萎——关键时刻截图存进 reports/item_test_20261105/。
## 要真画出来，带窗口跑：
## Godot_console --path . --resolution 1920x1080 [--write-movie <输出.avi> --fixed-fps 30] --script res://tools/art/item_test/record_items.gd -- --items

const ItemTest := preload("res://tools/art/item_test/item_test.gd")
const OUT := "res://reports/item_test_20261105/"
const SPEED := 4.7 * 16.0
## 每步 [动作, 参数]：go 跳到试验区；walk 走过一串格子；face 朝向（0 下 1 上 2 左 3 右）；do 调物品试验的方法；
## codex 开关图鉴；key 按试玩外壳的键（6 浇水、7 过一天、8 换季）；shot 截图；wait 等几秒。
const STEPS := [
	["go"], ["wait", 1.2], ["shot", "overview"],
	["codex"], ["wait", 0.5], ["shot", "codex_unknown"], ["codex"],
	["walk", [Vector2(88, 34), Vector2(79, 34)]], ["face", 2],
	["do", "interact"], ["wait", 0.45], ["do", "interact"], ["wait", 0.45], ["do", "interact"], ["wait", 1.5], ["shot", "chopped"],
	["walk", [Vector2(79, 35), Vector2(76, 35)]], ["wait", 0.6],
	["walk", [Vector2(79, 35), Vector2(79, 39), Vector2(93, 39), Vector2(93, 41), Vector2(91, 41)]], ["face", 1], ["wait", 0.3], ["shot", "stages"],
	["do", "interact"], ["wait", 0.3], ["shot", "harvest"], ["wait", 0.9],
	["walk", [Vector2(89, 41)]], ["face", 0], ["do", "sow"], ["wait", 0.3], ["key", 6], ["wait", 0.4],
	["walk", [Vector2(90, 41)]], ["face", 0], ["do", "sow"], ["wait", 0.3], ["key", 6], ["wait", 0.4],
	["key", 7], ["wait", 0.8], ["key", 6], ["wait", 0.3], ["key", 7], ["wait", 0.8], ["shot", "grown"],
	["walk", [Vector2(93, 41), Vector2(93, 40), Vector2(98, 40)]], ["face", 1], ["do", "interact"], ["wait", 0.3], ["shot", "pickup"], ["wait", 0.9],
	["walk", [Vector2(99, 40)]], ["face", 3], ["do", "interact"], ["wait", 1.2],
	["walk", [Vector2(99, 41)]], ["face", 0], ["do", "interact"], ["wait", 1.2],
	["walk", [Vector2(98, 41)]], ["face", 2], ["do", "interact"], ["wait", 1.2], ["face", 0], ["do", "put_chest"], ["wait", 0.6],
	["walk", [Vector2(98, 39), Vector2(94, 39), Vector2(94, 36)]], ["face", 1], ["wait", 0.5],
	["do", "interact"], ["wait", 1.1], ["shot", "fish"], ["wait", 1.0],
	["codex"], ["wait", 0.5], ["shot", "codex_caught"], ["wait", 1.5], ["codex"],
	["key", 8], ["wait", 0.5], ["walk", [Vector2(94, 39), Vector2(91, 39)]], ["face", 0], ["wait", 0.8], ["shot", "withered"], ["wait", 1.0],
]

var game: Node2D
var items: Node2D
var step := 0
var wait := 0.0
var path: Array = []
var shots: Array = []


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	game = load("res://tools/art/village_c_tilemap/play_village_c_tilemap.tscn").instantiate()
	root.add_child(game)


func _process(delta: float) -> bool:
	if items == null:
		for n in game.get_children():
			if n.get_script() == ItemTest:
				items = n
		if items == null:
			print("RECORD 没有物品试验（要带 -- --items）")
			quit(1)
		return false
	if wait > 0.0:
		wait -= delta
		return false
	if not path.is_empty():
		_walk(delta)
		return false
	if step >= STEPS.size():
		print("RECORD done shots=", shots)
		quit()
		return true
	var s: Array = STEPS[step]
	step += 1
	match s[0]:
		"go":
			items.go()
		"wait":
			wait = s[1]
		"walk":
			for c in s[1]:
				path.append((c + Vector2(0.5, 0.9)) * 16.0)
		"face":
			game._walk_row = s[1]
			game._set_walk_frame()
		"do":
			print("RECORD %s %s" % [s[1], items.call(s[1])])
		"codex":
			items.codex.visible = not items.codex.visible
		"key":
			match s[1]:
				6:
					game.edit_ground(6)
				7:
					items.new_day()
					game.map.dry_all_soil()
				8:
					game.map.set_season("summer")
					game._update_hud()
		"shot":
			var img := root.get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path(OUT + s[1] + ".png"))
			shots.append(s[1])
	return false


## 按走路速度沿路线走；朝向跟着走的方向（走路帧由试玩外壳按挪动的距离换）。
func _walk(delta: float) -> void:
	var budget := SPEED * delta
	while budget > 0.0 and not path.is_empty():
		var d: Vector2 = path[0] - game.player.position
		if absf(d.x) > absf(d.y):
			game._walk_row = 3 if d.x > 0.0 else 2
		elif d.length() > 0.01:
			game._walk_row = 0 if d.y > 0.0 else 1
		if d.length() <= budget:
			game.player.position = path[0]
			budget -= d.length()
			path.pop_front()
		else:
			game.player.position += d.normalized() * budget
			budget = 0.0

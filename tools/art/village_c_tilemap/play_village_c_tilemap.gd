extends "res://tools/art/map_format/map_play.gd"
## 商店街 C 图块版的试玩。外壳（主角、镜头、落叶、烟、查看模式、改地面、换季、昼夜）见 tools/art/map_format/map_play.gd；
## 这里只指定地图，再读一份灰盒数据给检查、录像脚本用（开场位置、门口、出口）。
## 双击启动（或带 --items）时再加上能互动物品的试验（tools/art/item_test/item_test.gd，T 跳到试验区）；检查、录像脚本里不加，画面和挡路不变。

const MAP_SCENE := "res://tools/art/village_c_tilemap/village_c_map.tscn"
const ItemTest := preload("res://tools/art/item_test/item_test.gd")

var data: Dictionary


func _init() -> void:
	map_scene = MAP_SCENE
	start_cell = Vector2(50.5, 46.9)
	title = "商店街 C · 图块版"


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/graybox/graybox_c.json"))
	super()
	if get_tree().current_scene == self or OS.get_cmdline_user_args().has("--items"):
		var items := ItemTest.new()
		add_child(items)
		items.setup(self)

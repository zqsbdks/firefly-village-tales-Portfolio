extends SceneTree
## 钓鱼竖版水面（用户 2026-11-08：钓鱼画面改竖版、每种水一版）：把 ChatGPT 原图
## art_work/minigames_20261108/raw/6x_钓鱼竖版_<水>.png（第二轮：整张开阔水面、不画岸边、石头只在边上） 缩到宽 600（保持比例）存成 assets/minigames/fishing/water_<版>.png。
## 版名和 runtime/clear_world.gd 的 FISHING_SCENES 一致。用法：godot --headless --path . -s tools/art/minigames/prepare_fishing_water.gd
const SRC := "res://art_work/minigames_20261108/raw/"
const OUT := "res://assets/minigames/fishing/"
const SCENES := {
	"60_钓鱼竖版_池塘": "pond", "61_钓鱼竖版_河": "river", "62_钓鱼竖版_湖": "lake", "63_钓鱼竖版_海": "sea",
	"64_钓鱼竖版_溪流": "stream", "65_钓鱼竖版_温泉": "onsen", "66_钓鱼竖版_地下河": "cave",
}
const WIDTH := 600


func _initialize() -> void:
	for raw in SCENES:
		var path := ProjectSettings.globalize_path(SRC + raw + ".png")
		if not FileAccess.file_exists(path):
			print("缺原图 ", raw)
			continue
		var img := Image.load_from_file(path)
		img.convert(Image.FORMAT_RGB8)
		img.resize(WIDTH, roundi(WIDTH * float(img.get_height()) / img.get_width()), Image.INTERPOLATE_LANCZOS)
		img.save_png(ProjectSettings.globalize_path(OUT + "water_%s.png" % SCENES[raw]))
		print("存好 water_%s.png %dx%d" % [SCENES[raw], img.get_width(), img.get_height()])
	quit()

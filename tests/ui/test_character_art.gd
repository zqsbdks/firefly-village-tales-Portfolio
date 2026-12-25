extends SceneTree
## 村民按季节、节日换装的取图规则（ui/clear_farm/character_art.gd，2026-11-09）：版本判定、地图走路跑步图和对话半身像的取图与退回。
const Art = preload("res://ui/clear_farm/character_art.gd")
const NpcSprite = preload("res://ui/clear_farm/npc_sprite.gd")
var checks = 0
var failures = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func fake(files: Array) -> Callable:
	return func(p): return p in files

func test_version() -> void:
	check(Art.version("summer", {}, 600) == "summer", "ordinary day wears the season")
	check(Art.version("", {}, 600) == "spring" and Art.version("rainy", {}, 600) == "spring", "unknown season falls back to spring")
	check(Art.version("spring", {"festival_id": "festival.spring_water_fireworks", "from": 1080}, 540) == "yukata", "fireworks: yukata all day")
	check(Art.version("summer", {"festival_id": "festival.sea_boat_banquet", "from": 600}, 300) == "yukata", "boat banquet: yukata")
	check(Art.version("winter", {"festival_id": "festival.year_end_prayer", "from": 540}, 420) == "newyear", "year end prayer: new year clothes")
	var parade := {"festival_id": "festival.autumn_night_parade", "from": 1080}
	check(Art.version("autumn", parade, 1079) == "autumn", "night parade: daytime still autumn clothes")
	check(Art.version("autumn", parade, 1080) == "hyakki" and Art.version("autumn", parade, 1300) == "hyakki", "night parade: costume from opening")
	check(Art.version("autumn", {"festival_id": "festival.autumn_harvest", "from": 540}, 700) == "autumn", "other festivals keep the season")

func test_sprites() -> void:
	var d := "res://x/"
	check(Art.sprite_paths(d, "spring", "spring", fake([])) == [d + "walk.png", d + "run.png"], "spring uses walk/run")
	check(Art.sprite_paths(d, "summer", "summer", fake([d + "walk_summer.png"])) == [d + "walk.png", d + "run.png"], "half a season set stays spring")
	check(Art.sprite_paths(d, "summer", "summer", fake([d + "walk_summer.png", d + "run_summer.png"])) == [d + "walk_summer.png", d + "run_summer.png"], "full season set used")
	check(Art.sprite_paths(d, "yukata", "summer", fake([d + "walk_yukata.png"])) == [d + "walk_yukata.png", d + "walk_yukata.png"], "festival walk sheet also used for running")
	check(Art.sprite_paths(d, "yukata", "summer", fake([d + "walk_summer.png", d + "run_summer.png"])) == [d + "walk_summer.png", d + "run_summer.png"], "missing festival sheet falls back to season")
	check(Art.sprite_paths(d, "hyakki", "autumn", fake([])) == [d + "walk.png", d + "run.png"], "missing festival and season falls back to spring")
	check(Art.sprite_paths(d, "newyear", "winter", fake([d + "run_newyear.png"])) == [d + "walk.png", d + "run.png"], "a festival run sheet alone is not enough")

func test_portraits() -> void:
	var d := "res://x/"
	check(Art.portrait_paths(d, "spring", "spring", "normal") == [d + "portrait_normal.png"], "spring normal")
	check(Art.portrait_paths(d, "summer", "summer", "happy") == [d + "portrait_summer_happy.png", d + "portrait_summer_normal.png", d + "portrait_happy.png", d + "portrait_normal.png"], "season order")
	check(Art.portrait_paths(d, "hyakki", "autumn", "shy") == [d + "portrait_hyakki_shy.png", d + "portrait_hyakki_normal.png", d + "portrait_autumn_shy.png", d + "portrait_autumn_normal.png", d + "portrait_shy.png", d + "portrait_normal.png"], "festival → season → spring")
	check(Art.portrait_paths(d, "yukata", "spring", "smile") == [d + "portrait_yukata_smile.png", d + "portrait_yukata_normal.png", d + "portrait_smile.png", d + "portrait_normal.png"], "spring festival skips straight to spring files")
	check(Art.pick_portrait(d, "hyakki", "autumn", "shy", fake([d + "portrait_autumn_shy.png", d + "portrait_shy.png"])) == d + "portrait_autumn_shy.png", "picks the season version when festival art is missing")
	check(Art.pick_portrait(d, "winter", "winter", "angry", fake([d + "portrait_normal.png"])) == d + "portrait_normal.png", "falls back to existing spring normal")
	check(Art.pick_portrait(d, "winter", "winter", "angry", fake([])) == "", "nothing at all gives empty")

## 用现有的图（黑川铃音有夏装走路跑步图、春装半身像，还没有节日图）验证退回真的落到现有文件上。
func test_real_files() -> void:
	var d := "res://assets/characters/kurokawa_suzune/"
	var ok := ResourceLoader.exists(d + "walk.png") and ResourceLoader.exists(d + "walk_summer.png") and ResourceLoader.exists(d + "run_summer.png")
	check(ok, "fixture art present")
	if not ok:
		return
	check(Art.sprite_paths(d, "yukata", "summer", ResourceLoader.exists) == [d + "walk_summer.png", d + "run_summer.png"], "real: missing yukata walks in summer clothes")
	check(Art.pick_portrait(d, "hyakki", "autumn", "happy", ResourceLoader.exists) == d + "portrait_happy.png", "real: portrait falls back to the spring file")
	var npc = NpcSprite.new()
	npc.setup("npc.kurokawa_suzune", Color.WHITE, "黑川铃音", null)
	var spring_walk = npc._walk
	npc.season = "summer"
	check(npc._walk == load(d + "walk_summer.png") and npc._run == load(d + "run_summer.png"), "sprite: summer set")
	npc.outfit = "yukata"
	check(npc._walk == load(d + "walk_summer.png"), "sprite: yukata missing stays in summer clothes")
	npc.season = "spring"
	npc.outfit = "spring"
	check(npc._walk == spring_walk and npc._walk != null, "sprite: back to spring")
	npc.free()

func _initialize() -> void:
	test_version()
	test_sprites()
	test_portraits()
	test_real_files()
	print("Character art: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

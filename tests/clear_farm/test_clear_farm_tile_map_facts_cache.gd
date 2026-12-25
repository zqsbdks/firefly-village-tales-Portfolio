extends SceneTree
## 地图资料预先算好的缓存（2026-11-12，找 bug 会话，用户报“玩着很卡”）：
## 开局、读档后第一次取视图要等 7～8 秒，是在把 76 张图逐张实例化来算挡路、水、地面、点位和出口（TileMaps.facts，每张 22～400 毫秒）。
## 这些资料只随地图场景和地图格式脚本变，预先算好存成 config/tile_map_facts.bin，运行时按场景文件的 sha256 核对，对得上就直接读。
## 这里查：①缓存存在、全局键对得上、每张图的场景 sha 对得上（地图或地图格式脚本改了没重建就在这里失败）；
## ②缓存里每张图的资料和现算的逐字段一样；③从缓存取全部 76 张图的资料有时间上限。
## 重建：Godot_console --headless --path . --script res://tools/art/map_format/build_facts_cache.gd
const TileMaps = preload("res://runtime/tile_maps.gd")
var checks := 0
var failures := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func _initialize() -> void:
	# ③ 先量时间（这个进程里还没人算过任何一张图）。改前约 6600 毫秒（忙机器）。
	var t := Time.get_ticks_usec()
	for id in TileMaps.MAPS: TileMaps.facts(id)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	print("FACTS_CACHE 取全部 %d 张图的资料 %.0f ms" % [TileMaps.MAPS.size(), ms])
	check(ms < 1500.0, "all map facts come from the cache in under 1500 ms (was ~6600 ms): %.0f" % ms)
	# ① 缓存没过期
	check(TileMaps.cache_ready(), "the facts cache loads and matches the map format scripts (rebuild: build_facts_cache.gd)")
	var stale := []
	for id in TileMaps.MAPS:
		if not TileMaps.cache_hit(id): stale.append(id)
	check(stale.is_empty(), "every map's scene matches the cache: stale %s" % str(stale))
	# ② 缓存里的和现算的逐字段一样（慢，要实例化每张图）
	for id in TileMaps.MAPS:
		var cached: Dictionary = TileMaps.facts(id)
		var fresh: Dictionary = TileMaps.compute_facts(id)
		check(var_to_bytes(cached) == var_to_bytes(fresh), "%s: cached facts equal freshly computed ones" % id)
		for key in ["size", "fingerprint", "blocked", "till", "water", "ground", "points", "exits"]:
			if str(cached.get(key)) != str(fresh.get(key)): check(false, "%s: field %s differs" % [id, key])
	check(TileMaps.compute_facts("no_such_map").is_empty(), "an unknown map has no facts")
	print("Clear farm tile map facts cache: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

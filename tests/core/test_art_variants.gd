extends SceneTree
const ArtVariants = preload("../../runtime/art_variants.gd")
const ContentSprite = preload("../../ui/components/content_sprite.gd")
const TURNIP = "content:crop:74f762873688a6ee86df"
var checks := 0
var failures := 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		print("FAIL: ", label)

func base(objects: Dictionary) -> Dictionary:
	return {"schema_version": 1, "purpose": "art_variants_presentation_only", "pixels_per_unit": 4, "objects": objects}

func turnip_record() -> Dictionary:
	return {"map_traits": {"interactive": true, "blocking": false, "occluding": false, "movable": false}, "variants": [
		{"id": "map_default", "usage": "map", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [43, 63], "version": 1, "shadow": {"size": [14, 4]}, "collision": [-4, -4, 8, 4], "sort_offset_px": 0},
		{"id": "map_harvest_winter", "usage": "map", "stage": "harvest", "season": "winter", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [43, 63], "version": 1},
		{"id": "map_walk_down", "usage": "map", "action": "walk", "direction": "down", "catalog_asset": "boulder", "canvas_px": [43, 64], "anchor_px": [21, 63], "version": 1, "animation": {"frames": 2, "fps": 4, "loop": true}},
		{"id": "map_hop_once", "usage": "map", "action": "hop", "catalog_asset": "boulder", "canvas_px": [43, 64], "anchor_px": [21, 63], "version": 1, "animation": {"frames": 2, "fps": 4, "loop": false, "order": [1, 0]}},
		{"id": "icon", "usage": "icon", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [43, 32], "display_px": [32, 24], "version": 1}]}

func _init() -> void:
	var art = ArtVariants.new()
	var loaded = art.load_default()
	# 2026-11-03 删掉了吹落树枝、雷击焦木、抹蜜树三张占位图（地图上不再有树），151 → 148。
	# 2026-11-05 图块版入库：商店街 C 的 97 张图、崖套件、6 种室内墙纸地板登记成 scenery，148 → 252。
	# 2026-11-05 新农场图块版入库：自己家、温室、畜棚的房子图块和接触阴影、出货箱，252 → 259。
	# 2026-11-08 正式地图第二批（assets/map_world/spring/）：各图房子、摆设、地面和崖顶纹理、横条、横桥 58 张，259 → 317。
	# 2026-11-09 室内美术和能砍的野树（tools/art/map_grid/register_room_art.py）：室内摆件和家具地图版 138、隔墙 10、墙纸地板 12、野树 7 种，317 → 484。
	# 2026-11-09 风格多样化新家具、装饰的地图版（村民室内摆设，register_room_art.py）138 个，484 → 622。
	# 2026-11-10 村民室内物件（tools/art/map_grid/npc_interior_art.py）：新登记 114 个，622 → 736。
	# 2026-11-10 村民室内物件（tools/art/map_grid/npc_interior_art.py）：新登记 208 个，736 → 944。
	# 2026-11-11 惊蛰宫八座建筑修好后的四季图（ui/clear_farm/farm.gd 的 _build_ruin_art 接进游戏）：8 个，944 → 952。
	# 2026-11-12 惊蛰宫参道、庭院、石灯笼列的废墟地面图和三种断石灯笼（四季，_build_ruin_art 接进游戏）：6 个，952 → 958。
	# 2026-11-12 删掉 141 个只指向 10-30 样张或程序占位图的条目（游戏已改用新物品表、补画、矿点和标记图，取不到它们）；还在用的诱虫灯、跑腿点留着，958 → 817；饲养箱换上补画的新图后删掉占位条目，817 → 816。
	# 2026-11-12 松树补画四季后做成能砍的野树，登记 scenery:world_wildtree_pine，816 → 817。
	# 2026-11-14 缺图补登记：雷击焦木 scenery:burnt_tree 补画新图，8 种矿点 scenery:mine_carved/amber/stone/bigstone/coal/gem/geode/fossil 指向矿洞现有图，817 → 826。
	# 2026-11-15 野树幼苗：10 种野树各登记芽、小苗、小树 scenery:world_wildtree_<树种>_<sprout|sapling|young>（四季各一条），826 → 856（出图入库那次漏改这里，接入时补上）。
	# 2026-11-15 野树重画（5b2756790）补登记桤木、白桦、柿三种大树 scenery:world_wildtree_<树种>（原来漏登记），856 → 859。
	# 2026-11-15 打击碎屑（art_work/hit_chips_20261115/）：10 种野树飞叶、草屑各一条（四季），木屑、石屑、火星、尘土各一条，859 → 874。
	# 2026-11-15 占位换图（art_work/placeholder_art_20261115/）：10 种野树树桩 scenery:world_wildtree_<树种>_stump（四季各一条）、9 件地图小标记 scenery:mark_*，874 → 893。
	# 2026-11-16 候车亭补登记 scenery:world_house_候车亭（和灯塔一起按真实比例重画），893 → 894。
	# 2026-11-19 会场配件、鱼拓、水面迹象、船商、融合样张 +20，地图接缝农舍、桥头、崖补图、木板路图集 +8，894 → 922。
	# 2026-11-19 终点站村口大牌坊 scenery:village_gate_sign_h247，922 → 923；村名书法图 scenery:village_sign_name_zh 923 → 924。
	check(loaded.ok and loaded.count == 924,"shipped art variant registry loads the first sample batch and forage placeholders: " + str(loaded))
	# Every shipped variant must resolve to its own picture: real size equals the record, nothing rejected.
	var shipped = JSON.parse_string(FileAccess.get_file_as_string(ArtVariants.DEFAULT_PATH))
	for object_id in shipped.objects:
		for v in shipped.objects[object_id].variants:
			var q = {"usage": v.usage, "stage": v.get("stage", "default"), "season": v.get("season", "any"), "direction": v.get("direction", "any"), "action": v.get("action", "idle")}
			var got = art.visual(object_id, q)
			check(got.get("variant", {}).get("id", "") == v.id and got.texture is Texture2D and got.rejected.is_empty(), "shipped variant resolves " + object_id + "#" + v.id)
	var blank = art.visual("content:crop:a494813a9f9e7cd0851d", {"usage": "map", "stage": "harvest"})
	check(blank.found and blank.use_placeholder and blank.texture == null and blank.variant.is_empty(), "no variant keeps registry pixel blocks")
	var withered = art.visual(TURNIP, {"usage": "map", "stage": "withered"})
	check(withered.variant.is_empty(), "unregistered withered stage is left to the existing farm art")
	var result = art.load_data(base({TURNIP: turnip_record(), "scenery:boulder": {"variants": [{"id": "map", "usage": "map", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [43, 63], "version": 1}]}}))
	check(result.ok, "valid variants load: " + str(result))

	var exact = art.visual(TURNIP, {"usage": "map", "stage": "harvest", "season": "winter"})
	check(exact.variant.id == "map_harvest_winter" and exact.relaxed.is_empty() and not exact.use_placeholder, "exact usage/stage/season match")
	check(exact.display_size == Vector2(21.5, 16) and exact.anchor_px == Vector2(43, 63), "world size is pixels / 4 with registered anchor")
	var spring = art.visual(TURNIP, {"usage": "map", "stage": "harvest", "season": "spring"})
	check(spring.variant.id == "map_default" and spring.relaxed.has("stage") and spring.relaxed.has("season"), "a winter picture is never shown in spring; falls back to default")
	var alias = art.visual(TURNIP, {"usage": "map", "stage": "harvestable", "season": "winter"})
	check(alias.variant.id == "map_harvest_winter", "registry stage alias reaches the canonical stage variant")

	var walk = art.visual(TURNIP, {"usage": "map", "action": "walk", "direction": "down"})
	check(walk.variant.id == "map_walk_down" and walk.frame_count == 2, "animation variant selected")
	check(ArtVariants.frame_rect(walk, 0.0) == Rect2(0, 0, 43, 64) and ArtVariants.frame_rect(walk, 0.3) == Rect2(43, 0, 43, 64) and ArtVariants.frame_rect(walk, 0.5) == Rect2(0, 0, 43, 64), "looping strip frames advance at fps")
	var hop = art.visual(TURNIP, {"usage": "map", "action": "hop"})
	check(ArtVariants.frame_rect(hop, 0.0).position.x == 43 and ArtVariants.frame_rect(hop, 9.0).position.x == 0, "explicit frame order; non-looping holds last frame")
	var left = art.visual(TURNIP, {"usage": "map", "action": "walk", "direction": "left"})
	check(left.variant.id == "map_default" and left.relaxed.has("action") and left.relaxed.has("direction"), "missing direction falls back to the idle picture, not another direction")

	var icon = art.visual(TURNIP, {"usage": "icon"})
	check(icon.variant.id == "icon" and icon.display_size == Vector2(32, 24) and not icon.usage_fallback, "icon uses its own display size")
	var codex = art.visual(TURNIP, {"usage": "codex"})
	check(codex.usage == "map" and codex.usage_fallback, "codex temporarily falls back to the map picture")
	var showcase = art.visual(TURNIP, {"usage": "showcase"})
	check(showcase.usage == "icon" and showcase.usage_fallback, "held-up showcase reuses the item icon")
	var battle = art.visual(TURNIP, {"usage": "battle"})
	check(battle.use_placeholder and battle.texture == null and battle.found, "battle never borrows the oblique map picture")
	check(art.map_traits(TURNIP).interactive and not art.map_traits(TURNIP).blocking, "map traits are explicit data")
	var scenery = art.visual("scenery:boulder", {"usage": "map"})
	check(scenery.found and scenery.variant.id == "map" and scenery.texture is Texture2D, "map-only scenery uses a stable scenery id")

	var strip_icon = ContentSprite.icon_texture(walk)
	check(strip_icon is AtlasTexture and strip_icon.region.size == Vector2(43, 64), "animated icon uses its first frame only")
	check(ContentSprite.icon_texture(exact) == exact.texture, "still icon reuses the texture")

	var mismatch = ArtVariants.new()
	mismatch.load_default()
	check(mismatch.load_data(base({TURNIP: {"variants": [{"id": "wrong", "usage": "map", "catalog_asset": "boulder", "canvas_px": [80, 64], "anchor_px": [40, 63], "version": 1}]}})).ok, "size mismatch is a runtime rejection, not a schema error")
	var rejected = mismatch.visual(TURNIP, {"usage": "map"})
	check(rejected.use_placeholder and rejected.rejected.size() == 1, "picture with the wrong real size is rejected, never stretched")

	var bad_cases = {
		"unknown_content_id": {"content:crop:missing": {"variants": []}},
		"invalid_object_id": {"tree_01": {"variants": []}},
		"invalid_usage": {TURNIP: {"variants": [{"id": "a", "usage": "poster", "path": "res://a.png", "canvas_px": [1, 1], "anchor_px": [0, 0], "version": 1}]}},
		"variant_needs_one_source": {TURNIP: {"variants": [{"id": "a", "usage": "map", "path": "res://a.png", "catalog_asset": "boulder", "canvas_px": [1, 1], "anchor_px": [0, 0], "version": 1}]}},
		"unsafe_variant_path": {TURNIP: {"variants": [{"id": "a", "usage": "map", "path": "user://a.png", "canvas_px": [1, 1], "anchor_px": [0, 0], "version": 1}]}},
		"screen_usage_needs_display_px": {TURNIP: {"variants": [{"id": "a", "usage": "icon", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [0, 0], "version": 1}]}},
		"world_usage_derives_size": {TURNIP: {"variants": [{"id": "a", "usage": "map", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [0, 0], "display_px": [10, 10], "version": 1}]}},
		"duplicate_variant_combination": {TURNIP: {"variants": [{"id": "a", "usage": "map", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [0, 0], "version": 1}, {"id": "b", "usage": "map", "season": "any", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [0, 0], "version": 1}]}},
		"map_only_field": {TURNIP: {"variants": [{"id": "a", "usage": "icon", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [0, 0], "display_px": [32, 24], "collision": [0, 0, 1, 1], "version": 1}]}},
		"invalid_animation_order": {TURNIP: {"variants": [{"id": "a", "usage": "map", "catalog_asset": "boulder", "canvas_px": [43, 64], "anchor_px": [0, 0], "version": 1, "animation": {"frames": 2, "fps": 4, "loop": true, "order": [0, 2]}}]}},
		"invalid_season": {TURNIP: {"variants": [{"id": "a", "usage": "map", "season": "rainy", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [0, 0], "version": 1}]}},
		"missing_version": {TURNIP: {"variants": [{"id": "a", "usage": "map", "catalog_asset": "boulder", "canvas_px": [86, 64], "anchor_px": [0, 0]}]}},
		"invalid_map_traits": {TURNIP: {"map_traits": {"interactive": true}, "variants": []}},
		"unknown_catalog_asset": {TURNIP: {"variants": [{"id": "a", "usage": "map", "catalog_asset": "nope", "canvas_px": [86, 64], "anchor_px": [0, 0], "version": 1}]}}}
	for expected in bad_cases:
		var outcome = art.load_data(base(bad_cases[expected]))
		check(not outcome.ok and str(outcome.errors).contains(expected), "rejects " + expected + ": " + str(outcome.errors))
	check(art.visual(TURNIP, {"usage": "map", "stage": "harvest", "season": "winter"}).variant.id == "map_harvest_winter", "failed reload keeps the last valid registry")
	print("art variant checks: ", checks, " failures: ", failures)
	quit(1 if failures > 0 else 0)

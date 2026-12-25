extends "res://tests/clear_farm/test_clear_farm_main_story.gd"
## 惊蛰宫三殿的室内（2026-11-09，用户确认格局：art_work/upgrade_interiors_20261109/README.md）：拜殿、本殿、宝物殿修好前进不去，
## 修好后在各自修复木牌前进去，走到门口回到御岳木牌下面；本殿内阵不能进。其余八处是户外的，没有室内。

func test_halls() -> void:
	var s = new_session()
	materials(s)
	deep(s, 50)
	needs_done(s)
	goto(s, "misake", MainStory.board_at("ruin_02"))
	run(s, "main_story_finish", {"scene_id": "shrine"})
	for region in World.HALLS:
		var back: Array = World.EXTRA_POINTS.misake[World.TileMaps.facts(World.HALLS[region]).exits[0].point]
		var at := Vector2(back[0], back[1]) * 16.0
		check(walkable("misake", at) and MainStory.board_near("misake", at) == region, "%s: the way out lands by its board" % region)
	goto(s, "misake", MainStory.board_at("ruin_03"))
	check(s.enter_hall("ruin_03").get("error", "") == "hall_unrepaired", "a fallen hall cannot be entered")
	for id in ["ruin_01", "ruin_02", "ruin_03"]:
		goto(s, "misake", MainStory.board_at(id))
		run(s, "temple_repair", {"id": id})
	goto(s, "misake", MainStory.board_at("ruin_04"))
	check(s.enter_hall("ruin_04").get("error", "") == "hall_unrepaired", "the main hall waits for its own repair")
	goto(s, "misake", MainStory.board_at("ruin_01"))
	check(s.enter_hall("ruin_03").get("error", "") == "temple_out_of_reach", "enter from the hall's own board")
	goto(s, "misake", MainStory.board_at("ruin_03"))
	check(s.enter_hall("ruin_03").get("ok", false) and s._area == "temple_haiden" and walkable("temple_haiden", s.player_position), "the repaired worship hall opens")
	var out: Dictionary = World.TileMaps.facts("temple_haiden").exits[0]
	goto(s, "temple_haiden", (Vector2(out.cells[0]) + Vector2(0.5, 0.5)) * 16)
	check(s.travel_tile(out.name).get("ok", false) and s._area == "misake" and MainStory.board_near("misake", s.player_position) == "ruin_03", "walk out back to the board")
	for id in ["ruin_04", "ruin_05", "ruin_06", "ruin_07", "ruin_08"]:
		goto(s, "misake", MainStory.board_at(id))
		run(s, "temple_repair", {"id": id})
	for region in ["ruin_04", "ruin_08"]:
		goto(s, "misake", MainStory.board_at(region))
		check(s.enter_hall(region).get("ok", false) and s._area == World.HALLS[region], "%s opens after its repair" % region)
	var inner := false
	for y in range(2, 7):
		for x in range(5, 17):
			if walkable("temple_honden", Vector2(x + 0.5, y + 0.5) * 16): inner = true
	check(not inner, "the inner sanctum of the main hall stays closed")
	check(not World.HALLS.has("ruin_05") and not World.HALLS.has("ruin_07") and World.HALLS.size() == 3, "only three halls have rooms")


func _run_all() -> void:
	test_halls()
	print("Clear farm halls: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

extends SceneTree
const Emotes = preload("res://ui/components/emote_bubbles.gd")
var checks := 0
var failures := 0

class BubbleCanvas extends Node2D:
	var presenter = preload("res://ui/components/emote_bubbles.gd").new()
	var draws := 0
	func _draw() -> void:
		var index := 0
		for row in presenter.catalog():
			presenter.draw_bubble(self, Vector2(50 + index * 75, 120), row.emote_id, 2.0)
			index += 1
		presenter.draw_bubble(self, Vector2(80, 190), "happy", 0.5, 0.5)
		presenter.draw_bubble(self, Vector2(180, 220), "heart", 4.0, 1.0)
		presenter.draw_bubble(self, Vector2.ZERO, "unknown")
		draws += 1

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + label)

func active(presenter, id: String = "player") -> Dictionary:
	for row in presenter.snapshot():
		if row.actor_id == id: return row
	return {}

func fresh():
	var presenter = Emotes.new()
	presenter.register_actor("player")
	return presenter

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	call_deferred("run")

func run() -> void:
	_test_catalog()
	_test_lifetime()
	_test_queue_and_priority()
	_test_pause_and_cleanup()
	_test_boundaries()
	_test_geometry()
	var canvas := BubbleCanvas.new()
	root.add_child(canvas)
	await process_frame
	await process_frame
	check(canvas.draws > 0, "all bubble icons and scale variants run in real CanvasItem drawing")
	check(canvas.transform == Transform2D.IDENTITY, "drawing preserves caller world transform")
	canvas.queue_free()
	await process_frame
	print("EMOTE_BUBBLES ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func _test_catalog() -> void:
	var presenter = fresh()
	var catalog: Array = presenter.catalog()
	check(catalog.size() == 46 and catalog.any(func(row): return row.emote_id == "excuse") and catalog.any(func(row): return row.emote_id == "walk"), "16 sample bubbles, 21 activity bubbles, the excuse bubble and 8 hobby bubbles")
	check(catalog.map(func(row): return row.emote_id) == Emotes.EMOTE_ORDER, "stable picker order")
	var names: Array = []
	var assets: Array = []
	for row in catalog:
		check(row.name_zh.length() > 0, "Chinese label " + row.emote_id)
		check(not assets.has(row.asset_key) and row.asset_key == "emotes/" + row.emote_id, "unique stable replacement key " + row.emote_id)
		check(not names.has(row.name_zh), "distinct names " + row.emote_id)
		names.append(row.name_zh); assets.append(row.asset_key)
		# 每种都有正式图，只有最初的六种另有像素占位。
		check(ResourceLoader.exists("res://assets/ui/emotes_%s.png" % row.emote_id) and presenter.has_art(row.emote_id), "bubble art exists " + row.emote_id)
		if not row.has("pixel_rows"):
			check(Emotes.EMOTE_ORDER.find(row.emote_id) >= 6, "the original six bubbles keep their pixel placeholders " + row.emote_id)
			continue
		check(row.pixel_rows.size() == 9, "square pixel icon height " + row.emote_id)
		var filled := 0
		for line in row.pixel_rows:
			check(line.length() == 9 and line.replace("0", "").replace("1", "").is_empty(), "valid pixel row " + row.emote_id)
			filled += line.count("1")
		check(filled > 0, "visible placeholder " + row.emote_id)
	catalog[0].name_zh = "changed"
	catalog[0].pixel_rows[0] = "bad"
	check(presenter.catalog()[0].name_zh == "开心" and presenter.catalog()[0].pixel_rows[0].length() == 9, "catalog deep copy")

func _test_lifetime() -> void:
	var presenter = fresh()
	check(presenter.snapshot().is_empty(), "registered actor has no invented bubble")
	check(presenter.trigger("player", "happy"), "valid initial trigger")
	check(active(presenter).remaining == 3.0 and active(presenter).duration == 3.0, "fixed three-second lifetime")
	presenter.advance(1.0)
	var before: Dictionary = active(presenter)
	check(presenter.trigger("player", "happy"), "duplicate accepted as coalesced")
	check(active(presenter).remaining == before.remaining and active(presenter).queued_count == 0, "repeat does not refresh or queue")
	for i in 500: presenter.trigger("player", "happy")
	check(active(presenter).remaining == 2.0 and active(presenter).queued_count == 0, "repeat spam stays bounded")
	var copy: Array = presenter.snapshot()
	copy[0].remaining = 1000.0
	copy[0].pixel_rows[0] = "mutated"
	check(active(presenter).remaining == 2.0 and active(presenter).pixel_rows[0].length() == 9, "snapshot is detached from internal state")
	presenter.advance(1.5)
	check(is_equal_approx(active(presenter).remaining, 0.5), "remaining time advances deterministically")
	presenter.advance(0.5)
	check(presenter.snapshot().is_empty(), "expires at exactly three seconds")
	check(presenter.trigger("player", "happy") and active(presenter).remaining == 3.0, "retrigger after expiry starts fresh")
	check(presenter.trigger("player", "happy", 2), "same active priority can increase")
	check(active(presenter).priority == 2 and active(presenter).queued_count == 0, "same active upgrade does not duplicate")
	presenter.advance(1.0)
	presenter.trigger("player", "happy", 3)
	check(active(presenter).remaining == 2.0 and active(presenter).priority == 3, "priority upgrade cannot refresh active lifetime")

func _test_queue_and_priority() -> void:
	var presenter = fresh()
	presenter.trigger("player", "happy")
	check(presenter.trigger("player", "sad") and presenter.trigger("player", "question"), "two pending emotes accepted")
	check(not presenter.trigger("player", "heart"), "full equal-priority queue rejects extra")
	for i in 500: presenter.trigger("player", "sad")
	check(active(presenter).queued_count == 2, "queued duplicate spam bounded")
	presenter.advance(3.0)
	check(active(presenter).emote_id == "sad" and active(presenter).remaining == 3.0, "FIFO on tied priority at exact expiry")
	presenter.advance(4.0)
	check(active(presenter).emote_id == "question" and active(presenter).remaining == 2.0, "large delta carries elapsed time into next bubble")
	presenter.advance(2.0)
	check(presenter.snapshot().is_empty(), "complete queue drains without lingering state")

	presenter.trigger("player", "happy", 3)
	presenter.trigger("player", "sad", 0)
	presenter.trigger("player", "question", 1)
	check(presenter.trigger("player", "heart", 2), "higher priority replaces lowest waiting item")
	check(not presenter.trigger("player", "angry", 0), "low priority cannot displace stronger pending item")
	presenter.advance(3.0)
	check(active(presenter).emote_id == "heart" and active(presenter).priority == 2, "queued priority ordered before arrival")
	presenter.advance(3.0)
	check(active(presenter).emote_id == "question", "unreplaced queue member retained")
	presenter.advance(3.0)
	check(presenter.snapshot().is_empty(), "displaced emote does not reappear")

	presenter.trigger("player", "happy", 0)
	presenter.trigger("player", "sad", 0)
	presenter.trigger("player", "question", 0)
	presenter.advance(1.0)
	check(presenter.trigger("player", "sad", 2), "queued duplicate can interrupt after priority upgrade")
	check(active(presenter).emote_id == "sad" and active(presenter).remaining == 3.0 and active(presenter).queued_count == 1, "interrupt replaces current and removes duplicate queue entry")
	presenter.advance(3.0)
	check(active(presenter).emote_id == "question", "interrupted happy is discarded, not replayed")
	presenter.advance(3.0)
	check(presenter.snapshot().is_empty(), "interrupted flow reaches clean terminal state")

	presenter.trigger("player", "happy", 3)
	presenter.trigger("player", "sad", 0)
	presenter.trigger("player", "question", 0)
	presenter.trigger("player", "heart", 1)
	presenter.advance(6.0)
	check(active(presenter).emote_id == "sad", "replacement evicts newer of equal lowest requests")
	presenter.advance(3.0)
	presenter.trigger("player", "happy", 3)
	presenter.trigger("player", "sad", 0)
	presenter.trigger("player", "question", 1)
	presenter.trigger("player", "sad", 2)
	check(active(presenter).queued_count == 2, "queued priority promotion preserves queue bound")
	presenter.advance(3.0)
	check(active(presenter).emote_id == "sad" and active(presenter).priority == 2, "queued duplicate priority upgrades in place")

func _test_pause_and_cleanup() -> void:
	var presenter = fresh()
	presenter.register_actor("npc_01")
	presenter.trigger("player", "happy")
	presenter.trigger("npc_01", "heart")
	presenter.advance(1.0)
	var before: Array = presenter.snapshot()
	check(presenter.set_paused(true), "pause supported")
	presenter.advance(120.0)
	check(presenter.snapshot() == before, "pause freezes all timers with no debt")
	check(not presenter.set_paused("false"), "invalid pause input rejected")
	presenter.set_paused(false)
	presenter.advance(0.5)
	check(active(presenter).remaining == 1.5 and active(presenter, "npc_01").remaining == 1.5, "resume advances only fresh elapsed time")
	presenter.trigger("npc_01", "sad")
	check(presenter.sync_actors(["player"]), "replace actor roster")
	check(active(presenter, "npc_01").is_empty() and not presenter.trigger("npc_01", "happy"), "removed NPC loses bubble, queue and registration")
	presenter.register_actor("npc_01")
	check(active(presenter, "npc_01").is_empty(), "NPC returns without stale bubble")
	presenter.trigger("npc_01", "question")
	presenter.clear_actor("npc_01")
	check(active(presenter, "npc_01").is_empty() and not presenter.trigger("npc_01", "sad"), "clear_actor is a full despawn")
	presenter.set_paused(true)
	presenter.clear_all()
	check(presenter.actor_count() == 0 and presenter.snapshot().is_empty(), "new-game/load reset drops all transient data")
	check(not presenter.trigger("player", "happy"), "reset requires current roster, preventing stale actor writes")
	presenter.sync_actors(["player"])
	presenter.trigger("player", "happy")
	presenter.advance(1.0)
	check(active(presenter).remaining == 2.0, "reset clears old pause state")
	presenter.sync_actors([])
	check(presenter.actor_count() == 0 and presenter.snapshot().is_empty(), "empty current map has no bubbles")

func _test_boundaries() -> void:
	var presenter = fresh()
	for value in [null, true, false, 1, 1.0, [], {}, "", " player", "player ", "bad\nactor", "x".repeat(65)]:
		check(not presenter.register_actor(value), "invalid actor registration rejected " + str(value))
		check(not presenter.trigger(value, "happy"), "invalid actor trigger rejected " + str(value))
		presenter.clear_actor(value)
	for value in [null, true, 1, 1.0, [], {}, "", "unknown", " happy"]:
		check(not presenter.trigger("player", value), "invalid emote rejected " + str(value))
	for value in [null, true, 1.0, [], {}, "1"]:
		check(not presenter.trigger("player", "happy", value), "invalid priority type rejected " + str(value))
	check(not presenter.trigger("ghost", "happy"), "unregistered well-formed actor rejected")
	check(presenter.register_actor(&"npc_string_name") and presenter.trigger(&"npc_string_name", &"happy"), "StringName identifiers supported")
	presenter.trigger("player", "happy", -9)
	check(active(presenter).priority == 0, "negative priority clamped")
	presenter.trigger("player", "sad", 999999)
	check(active(presenter).priority == 3, "huge priority clamped")
	var before: Array = presenter.snapshot()
	for value in [null, true, "1", [], {}, -1, 0, NAN, INF, -INF]:
		presenter.advance(value)
		check(presenter.snapshot() == before, "invalid or nonpositive delta is no-op " + str(value))
	check(not presenter.sync_actors("player") and presenter.snapshot() == before, "invalid roster container cannot destroy visible data")
	check(presenter.sync_actors(["player", null, "player", 4, ""]), "mixed roster safely filters bad entries")
	check(presenter.actor_count() == 1 and active(presenter, "npc_string_name").is_empty(), "mixed roster unique and authoritative")
	presenter.clear_all()
	for i in Emotes.MAX_ACTORS: check(presenter.register_actor("actor_%02d" % i), "actor cap accepts " + str(i))
	check(not presenter.register_actor("overflow") and presenter.actor_count() == 32, "registration cap enforced")
	check(presenter.register_actor("actor_00"), "duplicate registration succeeds at cap")
	var ids: Array = []
	for i in 100: ids.append("actor_%02d" % i)
	presenter.sync_actors(ids)
	check(presenter.actor_count() == 32 and not presenter.trigger("actor_32", "happy"), "sync cap matches register cap")
	for i in Emotes.MAX_ACTORS:
		presenter.trigger(ids[i], "happy", 3)
		presenter.trigger(ids[i], "sad", 1)
		presenter.trigger(ids[i], "question", 0)
	var snapshot: Array = presenter.snapshot()
	check(snapshot.size() == 32 and snapshot[0].actor_id == "actor_00" and snapshot[-1].actor_id == "actor_31", "bounded sorted snapshot")
	presenter.advance(1e100)
	check(presenter.snapshot().is_empty() and presenter.actor_count() == 32, "huge finite delta fully drains bounded queues, keeps valid roster")

func _test_geometry() -> void:
	var presenter = fresh()
	for scale in [0.5, 1.0, 2.0, 4.0]:
		var head := Vector2(321, 457)
		var shape: Dictionary = presenter.bubble_geometry(head, scale)
		check(shape.frame.size.x == shape.frame.size.y and shape.icon.size == Vector2(9, 9) * scale, "uniform icon geometry " + str(scale))
		check(is_equal_approx(shape.frame.get_center().x, head.x) and shape.tail.end.y < head.y, "bubble centered above head " + str(scale))
		var shifted: Dictionary = presenter.bubble_geometry(head + Vector2(70, -90), scale)
		check(shifted.frame.position - shape.frame.position == Vector2(70, -90), "world anchor follows actor movement " + str(scale))
	check(presenter.bubble_geometry(Vector2.ZERO, 0.1).pixel_scale == 0.5, "tiny scale clamped")
	check(presenter.bubble_geometry(Vector2.ZERO, 100.0).pixel_scale == 4.0, "large scale clamped")
	for scale in [null, true, "2", 0, -1, NAN, INF]:
		check(presenter.bubble_geometry(Vector2.ZERO, scale).is_empty(), "invalid scale rejected " + str(scale))
	for head in [null, [], Vector2i(2, 3), Vector2(INF, 0), Vector2(0, NAN)]:
		check(presenter.bubble_geometry(head).is_empty(), "invalid position rejected " + str(head))

extends "res://tests/clear_farm/test_clear_farm_decor.gd"
## 虫箱摆放（2026-11-12，家园会话接虫子会话的 runtime/insect_boxes.gd）：25 种虫箱物品（8 种×小中大＋旧虫箱）是家具，屋里按占地摆、农场按设备摆；
## 摆下登记箱子、收起注销，箱里有虫收不了；升级、读档挪了家具，箱子记录（和里面的虫）跟着家具走；旧虫箱是真家具、摆在储物箱旁边。
const BoxLayout = preload("res://runtime/insect_box_layout.gd")
const Boxes = preload("res://runtime/insect_boxes.gd")
const OLD_BOX := Vector2(184, 200)


func strip_net(s) -> void:
	var doc = JSON.parse_string(s.ledger.to_json())
	fixture_slots(s, doc.state.slots.filter(func(slot): return str(slot.id) != "net"))


func caged(s) -> Dictionary:
	return s._snapshot().get("insect_storage", {})


func kit_session():
	var s = new_session()
	strip_net(s)
	home(s); run(s, "sleep")
	at_site(s, "ahu_insect_shop")
	s.advance_time(300.0, false)
	var gift = run(s, "npc_gift", {"gift_id": "ahu_welcome"})
	check(gift.get("result", {}).get("gift", {}).get("insect_kit", false), "the welcome gift hands over the catching kit")
	return s


func test_items() -> void:
	var all: Array = BoxLayout.all_items()
	check(all.size() == 8 * 3 + 1, "8 kinds in three sizes plus the old box")
	for box in all:
		var info: Dictionary = Session.Config.DECOR.get(box.id, {})
		check(not info.is_empty() and info.place == "indoor" and info.box and info.size == Boxes.TIERS[box.tier].size, "%s is furniture sized for its tier" % box.id)
		check(Session.Config.items().has(box.id) and str(Session.Config.items()[box.id].name) == Boxes.box_name(box.kind, box.tier), "%s is an item with its name" % box.id)
		check(Session.Config.machines().has(box.id), "%s can also be put down on the farm" % box.id)
	check(Session.Config.DECOR.insect_box_old_s.get("reward", false) and not Session.Config.DECOR.insect_box_old_s.has("shop") and Session.Config.DECOR.insect_box_sand_l.shop == "ahu_insect_shop", "the old box is a gift; the rest are sold at the bug shop")
	check(Session.Config.DECOR.insect_box_sand_l.price == Boxes.price("sand", "l") and BoxLayout.parse("insect_box_old_s") == ["old", "s"] and BoxLayout.parse("decor_plant").is_empty(), "prices and names read back")


func test_reconcile() -> void:
	var box: Callable = func(kind: String, tier: String, area: String, x: float, ids: Array) -> Dictionary: return {"kind": kind, "tier": tier, "area": area, "pos": [x, 184.0], "ids": ids}
	var furn: Callable = func(kind: String, tier: String, area: String, x: float) -> Dictionary: return {"kind": kind, "tier": tier, "area": area, "pos": [x, 184.0]}
	var farm_box = box.call("sand", "s", "farm", 40.0, ["b9"])
	var out: Dictionary = BoxLayout.reconcile({"home:1,1": box.call("old", "s", "home", 24.0, ["b1"]), "p:farm": farm_box}, {"home:1,1": furn.call("old", "s", "home", 24.0), "home:4,4": furn.call("sand", "m", "home", 80.0)})
	check(out.size() == 3 and out["home:1,1"].ids == ["b1"] and out["home:4,4"].tier == "m" and out["home:4,4"].ids.is_empty() and out["p:farm"] == farm_box, "same box stays, new furniture gets a new box, the farm is left alone")
	out = BoxLayout.reconcile({"home:1,1": box.call("old", "s", "home", 24.0, ["b1"]), "home:2,1": box.call("old", "s", "home", 40.0, ["b2"])}, {"home:9,9": furn.call("old", "s", "home", 152.0), "home:3,9": furn.call("old", "s", "home", 56.0)})
	check(out["home:3,9"].ids == ["b2"] and out["home:9,9"].ids == ["b1"] or out["home:3,9"].ids == ["b1"], "two boxes that moved find their furniture nearest first")
	out = BoxLayout.reconcile({"home:1,1": box.call("old", "s", "home", 24.0, ["b1"]), "home:2,1": box.call("sand", "s", "home", 40.0, [])}, {})
	check(out.size() == 1 and out["home:1,1"].ids == ["b1"], "furniture gone: the empty record is dropped, the one with insects is kept")
	out = BoxLayout.reconcile({"home:1,1": box.call("old", "s", "home", 24.0, ["b1"])}, {"home:1,1": furn.call("sand", "s", "home", 24.0)})
	check(out.size() == 2 and out.has("home:1,1") and out["home:1,1"].kind == "sand" and out.values().any(func(b): return b.ids == ["b1"]), "a different box on the same spot does not steal the insects")


func test_home_boxes() -> void:
	var s = kit_session()
	var snap: Dictionary = s._snapshot()
	# 坐标按写盘的规整比（整数值的小数当整数）：2026-11-15 起摆箱子的命令也走轻量记账，内存里存的是整数，Array == 判 184 ≠ 184.0。
	check(snap.decor.home.get("11,11") == "insect_box_old_s" and Inventory._canonical(snap.insect_boxes["home:11,11"].pos) == [184, 184], "the old box is a real piece of furniture next to the storage chest, registered where it stands")
	var bug := ""
	for id in caged(s): bug = str(id)
	goto(s, "home", OLD_BOX)
	run(s, "insect_move", {"insect_id": bug, "box_id": "home:11,11"})
	reject(s, "decor_take", {"x": 11, "y": 11}, "a box with an insect in it cannot be picked up")
	check(s.command("decor_take", {"x": 11, "y": 11}).get("error", "") == "insect_box_not_empty", "and says why")
	check(s._snapshot().decor.home.get("11,11") == "insect_box_old_s", "it stays where it is")
	# 买来的中箱摆下登记，收起注销
	ingredients(s, {"insect_box_kuchiki_m": 1}, 0)
	goto(s, "home", Vector2(8.5 * 16, 12.5 * 16))
	run(s, "decor_place", {"item_id": "insect_box_kuchiki_m", "x": 8, "y": 11})
	var reg: Dictionary = s._snapshot().insect_boxes.get("home:8,11", {})
	check(reg.get("kind", "") == "kuchiki" and reg.tier == "m" and reg.area == "home" and Inventory._canonical(reg.pos) == [144, 184] and reg.ids == [], "putting a medium box down registers it at its centre")
	check(s.view().insect_boxes.size() == 2, "the view lists both boxes")
	run(s, "decor_take", {"x": 8, "y": 11})
	check(not s._snapshot().insect_boxes.has("home:8,11") and s._quantity("insect_box_kuchiki_m") == 1, "picking it up unregisters it and it returns to the bag")
	# 家具挪了位置（升级、迁移）：读档对账，虫跟着箱子走
	patch_game(s, func(g): g.decor.home.erase("11,11"); g.decor.home["3,6"] = "insect_box_old_s")
	var file := temp_root + "/box_move.json"
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok, "save and load after the furniture moved")
	var boxes: Dictionary = loaded._snapshot().insect_boxes
	check(boxes.size() == 1 and boxes.has("home:3,6") and boxes["home:3,6"].ids == [bug] and int(boxes["home:3,6"].pos[0]) == 56 and int(boxes["home:3,6"].pos[1]) == 104, "the record and its insect followed the box to its new spot")
	# 旧存档只有“home:old”的箱子记录：补一件旧虫箱家具
	patch_game(s, func(g): g.decor.home.erase("11,11"); g.decor.home.erase("3,6"); g.insect_boxes = {"home:old": {"kind": "old", "tier": "s", "area": "home", "pos": [184.0, 184.0], "ids": [bug]}})
	var again = Session.new(); again.configure_map("clear_farm")
	check(s.save_game(file).ok and again.load_game(file).ok, "load the first-draft save")
	check(again._snapshot().decor.home.get("11,11") == "insect_box_old_s" and again._snapshot().insect_boxes.get("home:11,11", {}).get("ids", []) == [bug], "it gets a real old box furniture and keeps its insect")


func test_farm_box() -> void:
	var s = kit_session()
	ingredients(s, {"insect_box_sand_s": 1}, 0)
	var tile = free_tile(s)
	var plot = Map.plot_id(tile)
	goto(s, "home", Vector2(8.5 * 16, 12.5 * 16))
	reject(s, "machine_place", {"plot_id": plot, "item_id": "insect_box_sand_s"}, "a box goes on the farm, not into the house")
	goto(s, "farm", Map.tile_center(tile))
	run(s, "machine_place", {"plot_id": plot, "item_id": "insect_box_sand_s"})
	var reg: Dictionary = s._snapshot().insect_boxes.get(plot, {})
	check(reg.get("area", "") == "farm" and reg.kind == "sand" and Inventory._canonical(reg.pos) == Inventory._canonical([Map.tile_center(tile).x, Map.tile_center(tile).y]), "a box on the farm is registered with the plot as its id")
	var bug := ""
	for id in caged(s): bug = str(id)
	run(s, "insect_move", {"insect_id": bug, "box_id": plot})
	check(s.command("machine_take", {"plot_id": plot}).get("error", "") == "insect_box_not_empty", "a farm box with an insect in it cannot be picked up either")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_items()
	test_reconcile()
	test_home_boxes()
	test_farm_box()
	print("Clear farm insect box place: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

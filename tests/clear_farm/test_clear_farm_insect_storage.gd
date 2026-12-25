extends "res://tests/clear_farm/test_clear_farm_session.gd"
## 虫箱容量上限和仓库（2026-11-11 主管定，越玩越慢）：虫箱最多 60 只（开发定·暂定），多出来的新虫自动进仓库；
## 仓库里的虫定格——不在虫箱里，不参与每天结算，不能喂养、进虫包、繁殖、斗虫；能和虫箱互换；
## 取出时“到手天数”按日历补上；读档时仓库里的虫和虫箱里的一起核对来历，改过的读不进。
## 为了跑得快，这里把会话的上限调成 4（默认值另查是 60）；虫都是用捕虫命令真捉的。
const StorageConfig = preload("res://runtime/game_config.gd")
const CAP := 4

func box_ids(s) -> Array:
	return s._snapshot().insects.bugs.keys()

func stored(s) -> Dictionary:
	return s._snapshot().get("insect_storage", {})

## 捉到虫箱加仓库一共 want 只为止（每天把开着的捕虫点捉一遍，不够就睡到第二天）。返回每次捉到时的命令结果。
func catch_until(s, want: int) -> Array:
	var results := []
	for day in 30:
		for point in s.view().capture_points:
			if box_ids(s).size() + stored(s).size() >= want: return results
			if not point.available: continue
			goto(s, point.area, Map.capture_spot(point.id))
			var got = s.command("capture", {"point_id": point.id})
			if got.get("ok", false) and got.get("result", {}).has("insect_id"): results.append(got.result)
		home(s); run(s, "sleep")
	return results

func rewrite(path: String, out: String, change: Callable) -> void:
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	var root = JSON.parse_string(envelope.payload)
	change.call(root.state.domains.game)
	envelope.payload = JSON.stringify(root); envelope.checksum = envelope.payload.sha256_text()
	var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify(envelope)); f.close()

func loads(path: String) -> Dictionary:
	var t = Session.new(); t.configure_map("clear_farm")
	return t.load_game(path)

func test_storage() -> void:
	check(StorageConfig.INSECT_BOX_CAP == 60, "the insect box holds 60 by default")
	var s = new_session()
	check(s.insect_box_cap == 60, "a session starts with the default cap")
	s.insect_box_cap = CAP
	var caught := catch_until(s, CAP + 3)
	check(caught.size() == CAP + 3, "caught %d insects with the net" % caught.size())
	if caught.size() < CAP + 3: return
	# 满了以后新捉的自动进仓库，命令结果里说明。
	check(box_ids(s).size() == CAP and stored(s).size() == 3, "the box stays at its cap and the rest go to storage: box %d, storage %d" % [box_ids(s).size(), stored(s).size()])
	for i in caught.size():
		var id := str(caught[i].insect_id)
		check((i < CAP) == box_ids(s).has(id) and (i >= CAP) == stored(s).has(id), "insect %d is in the %s" % [i + 1, "box" if i < CAP else "storage"])
		check((i >= CAP) == (id in caught[i].get("insect_stored", [])), "the catch result says whether insect %d went to storage" % (i + 1))
	var kept := str(caught[CAP].insect_id)
	var entry: Dictionary = stored(s)[kept].duplicate(true)
	check(entry.keys().size() == 3 and entry.bug.id == kept and entry.origin.kind == "capture" and not s._snapshot().insect_ecology.origins.has(kept), "a stored insect keeps its record and origin, outside the box")
	# 视图：虫箱只列箱里的，仓库另列（只有名字等几样），带容量。
	var v: Dictionary = s.view()
	check(v.insects.size() == CAP and v.insect_storage.size() == 3 and v.insect_box == {"count": CAP, "capacity": CAP, "stored": 3}, "the view lists the box, the storage and the capacity: " + str(v.get("insect_box")))
	check(v.insect_storage.any(func(row): return row.id == kept and str(row.name) != "" and int(row.stored_day) == int(entry.day)), "a storage row shows the insect's name and the day it was stored")
	# 仓库里的虫不能喂养、不能进虫包。
	check(not s.command("feed", {"insect_id": kept}).get("ok", true), "a stored insect cannot be fed")
	check(not s.command("insect_bag", {"insect_id": kept, "put": true}).get("ok", true), "a stored insect cannot go into the battle bag")
	# 存档往返；过两天仓库里的虫不变。
	var path := temp_root + "/insect_storage.json"
	check(s.save_game(path).get("ok", false), "save with stored insects")
	var loaded = Session.new(); loaded.configure_map("clear_farm")
	check(loaded.load_game(path).get("ok", false) and loaded.ledger.to_json() == s.ledger.to_json(), "stored insects reload unchanged")
	var box_reared := int(s._snapshot().insects.bugs[str(caught[0].insect_id)].reared)
	home(s); run(s, "sleep"); home(s); run(s, "sleep")
	# 按写盘的规整比：存进仓库那条命令走轻量记账（内存里是整数），睡觉日结整份转文本读回（小数），Dictionary == 判不等，存档文本一样。
	check(Inventory._canonical(stored(s)[kept]) == Inventory._canonical(entry), "two nights do not touch a stored insect")
	check(int(s._snapshot().insects.bugs[str(caught[0].insect_id)].reared) == box_reared + 2, "while insects in the box grow two days older")
	# 互换：箱满时取不出；放一只进去再取。
	check(s.command("insect_store", {"insect_id": kept, "put": false}).get("error", "") == "insect_box_full", "nothing comes out while the box is full")
	var first := str(caught[0].insect_id)
	run(s, "insect_store", {"insect_id": first, "put": true})
	check(not box_ids(s).has(first) and stored(s).has(first) and box_ids(s).size() == CAP - 1 and not first in s._snapshot().insects.get("bag", {}).get("ids", []), "an insect from the box goes to storage and leaves the battle bag")
	reject(s, "insect_store", {"insect_id": first, "put": true}, "an insect already in storage cannot be stored again")
	run(s, "insect_store", {"insect_id": kept, "put": false})
	var today := int(s.view().day)
	check(box_ids(s).has(kept) and not stored(s).has(kept) and s._snapshot().insect_ecology.origins.has(kept), "the stored insect comes back with its origin")
	check(int(s._snapshot().insects.bugs[kept].reared) == int(entry.bug.reared) + today - int(entry.day), "its days kept catch up with the calendar: %d" % int(s._snapshot().insects.bugs[kept].reared))
	reject(s, "insect_store", {"insect_id": "bug:nope", "put": false}, "an unknown insect is refused")
	reject(s, "insect_store", {"insect_id": kept, "put": "yes"}, "the put flag must be a boolean")
	# 取出来以后照常能喂；存档往返（读档把仓库和虫箱一起核对来历）。
	check(s.save_game(path).get("ok", false), "save after swapping")
	check(loads(path).get("ok", false), "the swapped box and storage re-validate on load")
	# 读档核对：仓库里的虫被改过（到手天数、种类）、和虫箱里的重号、入库日在未来，都读不进；对照：原样重写的能读。
	var other := str(stored(s).keys()[0])
	var bad := temp_root + "/insect_storage_bad.json"
	rewrite(path, bad, func(game): pass)
	check(loads(bad).get("ok", false), "control: a rewritten but untouched save loads")
	rewrite(path, bad, func(game): game.insect_storage[other].bug.reared = int(game.insect_storage[other].bug.reared) + 1)
	check(loads(bad).get("error", "") == "invalid_insect_storage", "a stored insect with changed days kept is refused: " + str(loads(bad)))
	rewrite(path, bad, func(game): game.insect_storage[other].origin.species = str(game.insects.bugs[kept].species) if str(game.insects.bugs[kept].species) != str(game.insect_storage[other].origin.species) else "insect_missing")
	check(loads(bad).get("error", "") == "invalid_insect_storage", "a stored insect with a forged origin is refused")
	rewrite(path, bad, func(game): game.insect_storage[kept] = {"bug": game.insects.bugs[kept], "origin": game.insect_ecology.origins[kept], "day": today})
	check(loads(bad).get("error", "") == "invalid_insect_storage", "an insect cannot be in the box and in storage at once")
	rewrite(path, bad, func(game): game.insect_storage[other].day = today + 1)
	check(loads(bad).get("error", "") == "invalid_insect_storage", "a storage day in the future is refused")
	rewrite(path, bad, func(game): game.insect_storage = {})
	check(loads(bad).get("error", "") == "invalid_insect_storage", "an empty storage record is not kept in a save")

func buttons(node: Node, text: String) -> Array:
	var out := []
	if node is Button and node.icon != null and node.tooltip_text == text: out.append(node)
	for child in node.get_children(): out.append_array(buttons(child, text))
	return out

## 虫箱窗口：写着“虫箱几只 / 上限、仓库几只”，每只虫有“入库”，仓库里的有“取出”（箱满时点不了）；点了以后窗口跟着变。
func test_storage_ui() -> void:
	var farm = preload("res://ui/clear_farm/farm.gd").new()
	farm.session = FixedSession.new()
	farm.session.fixture_seed = "insect_storage_ui"
	farm.session.quiet = true
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.save_root = temp_root + "/ui/"
	check(farm.start_new_game().get("ok", false), "new game on the screen")
	StartKit.give_old(farm.session); farm._sync_view(true)
	farm.story_check = false
	farm.session.insect_box_cap = 2
	check(catch_until(farm.session, 3).size() == 3, "three insects caught for the screen")
	home(farm.session)
	farm._sync_view()
	farm.show_insects()
	check(farm.state.insect_box == {"count": 2, "capacity": 2, "stored": 1}, "the screen state carries the box and storage counts")
	check(buttons(farm.modal, "入库").size() == 2 and buttons(farm.modal, "取出").size() == 1 and buttons(farm.modal, "取出")[0].disabled, "two store buttons, one take-out button that is disabled while the box is full")
	buttons(farm.modal, "入库")[0].pressed.emit()
	check(farm.state.insect_box == {"count": 1, "capacity": 2, "stored": 2} and "仓库" in str(farm.message), "pressing store moves an insect and says so: " + str(farm.message))
	check(is_instance_valid(farm.modal) and buttons(farm.modal, "入库").size() == 1 and buttons(farm.modal, "取出").size() == 2 and not buttons(farm.modal, "取出")[0].disabled, "the window redraws with the new counts")
	buttons(farm.modal, "取出")[0].pressed.emit()
	check(farm.state.insect_box == {"count": 2, "capacity": 2, "stored": 1}, "pressing take out brings one back")
	farm.queue_free()
	await process_frame

func _initialize() -> void: call_deferred("run_all")

func run_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_storage()
	await test_storage_ui()
	print("Clear farm insect storage: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

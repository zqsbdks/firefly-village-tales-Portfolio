extends SceneTree

const Fusion = preload("res://runtime/insect_fusion.gd")
const Rig = preload("res://ui/components/insect_rig.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	create_timer(300.0,true,false,true).timeout.connect(func(): quit(124))
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ", label)

func check_catalog(row: Dictionary, table: Dictionary, rules: Dictionary) -> void:
	var seen := {}
	var used := {}
	var ranks := []
	for group in rules.dorsal_layers: ranks.append_array(group)
	for i in table.slots.size():
		var slot: String = table.slots[i]
		if not row.plugs.has(slot): continue
		var plug: Dictionary = row.plugs[slot]
		var kind: String = row.slots[slot].type
		for j in plug.pieces.size():
			var key: String = plug.pieces[j]
			var spec: Dictionary = row.pieces[key]
			var mapping = rules.dorsal_socket_roles[kind]
			var role: String
			if kind.begins_with("wing_"):
				role = mapping[plug.pose]
				if plug.hidden_rest or plug.type in rules.folded_wing_types:
					check(plug.pose == "folded", row.name+" 覆背翼连接方式")
			elif mapping is Dictionary:
				role = mapping[key]
			else:
				role = mapping
			var group_index := int(spec.get("layer", 0)) - 1
			var order := int(spec.get("layer_order", -1))
			var typed: bool = group_index >= 0 and group_index < rules.dorsal_layers.size() and role in rules.dorsal_layers[group_index]
			check(typed and role == spec.get("layer_role") and plug.type in rules.socket_accepts[kind],
					row.name+" "+key+" 图层归属")
			check(order == ranks.find(role)*512 + i*12 + j*2 and not used.has(order) and not seen.has(key),
					row.name+" "+key+" 同层有唯一顺序")
			seen[key] = true
			used[order] = true
	check(seen.size() == row.pieces.size(), row.name+" 逐件齐全")

func check_sprites(engine: Fusion, plan: Dictionary, python_orders: Array = []) -> void:
	var layout: Dictionary = engine.restore(plan, true).layout
	var key := "fusion://layer-test"
	Rig.memory_layouts[key] = layout
	var rig := Rig.new()
	root.add_child(rig)
	rig.setup({"rig": key})
	var expected := {}
	var reference := PackedInt32Array(python_orders)
	for part in layout.parts.values():
		if part.has("dorsal_z"): expected[int(part.dorsal_z)] = true
	# 0.6 秒在蝶蛾的合翅动作中，3.2 秒在蜂的抖翅动作中。
	for sample in [["idle", 0.6], ["idle", 3.2], ["cast", 0.6]]:
		var action: String = sample[0]
		rig.pose(action, sample[1])
		var orders := []
		var present := {}
		for sprite in rig.body.find_children("*", "Sprite2D", true, false):
			if not sprite.has_meta("dorsal_z"): continue # Transparent absent abdomen.
			var z := 0
			var node: Node2D = sprite
			while node != rig.body:
				z += node.z_index
				node = node.get_parent()
			var rank := int(sprite.get_meta("dorsal_z"))
			present[rank] = true
			orders.append([z, orders.size(), rank, sprite.is_visible_in_tree()])
		# Godot draws equal effective Z in scene traversal order.
		orders.sort_custom(func(a,b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
		var previous := -1
		var ordered := true
		var visible := []
		for item in orders:
			if item[2] < previous: ordered = false
			previous = item[2]
			if item[3] and not visible.has(item[2]): visible.append(item[2])
		check(ordered and present.has_all(expected.keys()), str(plan.parents[0].id)+" "+action+" 实际绘制顺序")
		if action == "idle" and not python_orders.is_empty():
			check(PackedInt32Array(visible) == reference, "%s/%s 秒 可见图件逐层与 Python 静姿相同" % [plan.seed,sample[1]])
		for sides in [rig.wings, rig.hind, rig.horns]:
			if sides.has(1) and sides.has(-1):
				var right := int(sides[1].get_node("skin").get_meta("dorsal_z"))
				var left := int(sides[-1].get_node("skin").get_meta("dorsal_z"))
				check(left == right+1, "镜像与右件顺序 "+str(plan.parents[0].id))
	rig.free()
	Rig.memory_layouts.erase(key)

func run() -> void:
	var engine := Fusion.new()
	check(engine.atlas.size() == 100 and engine.rules.dorsal_layers.size() == 9, "100 种与九层")
	var top_view := [["leg","foreclaw"],["tail"],["abdomen"],
			["neck","thorax","chest_horn","ornament"],["head","head_horn"],["mouth"],["antenna"],
			["spread_hind","folded_hind","borrowed_hind","spread_fore","folded_fore","borrowed_fore"],["wing_base"]]
	check(engine.rules.dorsal_layers == top_view, "俯视从足底至借用翅基，后翅先于前翅")
	for id in engine.atlas:
		var parent := engine.parent(id)
		var parents := [parent, parent]
		var geo := engine._geometry(parents, int(parent.grade), 0)
		check_catalog(engine.atlas[id], geo.table, engine.rules)
		var native := Rig.new()
		root.add_child(native)
		native.setup({"rig":"res://" + str(engine.atlas[id].rig)})
		check(native.layout.get("dorsal_order", false), str(id)+" 原生入口读取九层配置")
		native.pose("idle", 1.8)
		for sides in [native.hind, native.wings]:
			for bone in sides.values():
				var skin: Sprite2D = bone.get_node("skin")
				check(int(skin.get_meta("dorsal_z",-1)) > int(native.thorax.get_node("skin").get_meta("dorsal_z",0)),
						str(id)+" 原生前后翅都高于胸部")
		native.pose("on_back", 1.0)
		native.pose("idle", 1.8)
		native.free()
		check_sprites(engine, engine.draw(parents, 27).plan)
	for receipt in JSON.parse_string(FileAccess.get_file_as_string("res://reports/insect_fusion38_20261120/核对图收据.json")):
		var plan: Dictionary = receipt.plan
		for slot in ["A","H","C"]:
			var owner: int = int(plan.body) if slot == "C" else int(plan.parts.head.donor)
			var plug: Dictionary = plan.parts[slot]
			var row: Dictionary = engine.atlas[plan.parents[owner].id]
			check(int(plug.donor) == owner and (plug.source != null) == row.plugs.has(slot),
					"%s #%d %s 供体及缺失状态" % [receipt.plate, receipt.cell, slot])
			check(not plug.get("collar", false), slot+" 附属根直接接触")
		check_sprites(engine, plan, receipt.visible_orders)
	print("insect_fusion_layers checks=", checks, " failures=", failures)
	quit(1 if failures else 0)

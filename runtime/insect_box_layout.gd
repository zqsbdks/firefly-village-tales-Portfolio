extends RefCounted
## 虫箱的摆放（2026-11-12，家园会话接虫子会话的 runtime/insect_boxes.gd）：虫箱是家具（屋里按家具摆）也是设备（农场按设备摆）。
## 物品编号 insect_box_<种类>_<档>（旧虫箱 insect_box_old_s）；屋里的箱子编号是“区域:格子键”（如 home:11,11），农场的是地块编号。
## 屋里的家具会因为升级、旧档迁移、收回背包挪位置或换键，所以每次家具变了都调 reconcile，让存档里的箱子记录（箱里的虫）跟着家具走。
## 纯函数，不碰存档；会话把结果写回 insect_boxes。

const InsectBoxes = preload("res://runtime/insect_boxes.gd")
const PREFIX := "insect_box_"
const AREAS := ["home", "home_2f"]
## 各种箱子的色块颜色（没有图时画色块；图是主管出，切好后放 assets/items/insect_boxes/）。
const COLORS := {"sand": "c9b27a", "kuchiki": "7a5a3c", "leaf": "6e9a5a", "water": "6a9ac0", "garden": "c98ab0", "cave": "7a7a82", "bamboo": "a8b868", "amber": "d9a43c", "old": "9a8060"}


static func item_id(kind: String, tier: String) -> String:
	return "%s%s_%s" % [PREFIX, kind, tier]


## 物品编号拆成 [种类, 档]；不是虫箱返回 []。
static func parse(item: String) -> Array:
	if not item.begins_with(PREFIX): return []
	var rest := item.substr(PREFIX.length())
	var cut := rest.rfind("_")
	if cut <= 0: return []
	var kind := rest.substr(0, cut)
	var tier := rest.substr(cut + 1)
	return [kind, tier] if InsectBoxes.KINDS.has(kind) and InsectBoxes.TIERS.has(tier) else []


## 全部虫箱物品：[{id, kind, tier}]（旧虫箱只有小的）。
static func all_items() -> Array:
	var out: Array = []
	for kind in InsectBoxes.KINDS:
		for tier in (["s"] if kind == "old" else InsectBoxes.TIERS.keys()):
			out.append({"id": item_id(kind, tier), "kind": kind, "tier": tier})
	return out


## 屋里的虫箱家具对上存档里的箱子记录。boxes：存档 insect_boxes；furniture：{"区域:格子键": {kind, tier, area, pos: [x, y]}}（屋里现在摆着的虫箱）。
## 先按编号认（种类、档都对）；认不出的按同种同档就近认（家具挪了位置、换了键）；多出来的家具登记新箱子；
## 家具没了的记录：空的丢掉，有虫的留着（不丢虫，下次摆同种箱子时认回去）。农场（和别的区域）的记录不动。
static func reconcile(boxes: Dictionary, furniture: Dictionary) -> Dictionary:
	var out := {}
	var loose: Array = []
	for id in boxes:
		if str(boxes[id].area) in AREAS: loose.append(str(id))
		else: out[id] = boxes[id]
	loose.sort()
	var free := furniture.duplicate()
	var next: Array = []
	for id in loose:
		var f: Variant = free.get(id)
		var b: Dictionary = boxes[id]
		if f is Dictionary and f.kind == b.kind and f.tier == b.tier:
			out[id] = _moved(b, f)
			free.erase(id)
		else:
			next.append(id)
	var orphans: Array = []
	for id in next:
		var b: Dictionary = boxes[id]
		var best := ""
		var best_d := INF
		for fid in free:
			var f: Dictionary = free[fid]
			if f.kind != b.kind or f.tier != b.tier: continue
			var d: float = Vector2(float(b.pos[0]), float(b.pos[1])).distance_to(Vector2(float(f.pos[0]), float(f.pos[1]))) + (0.0 if f.area == b.area else 100000.0)
			if d < best_d or (d == best_d and str(fid) < best):
				best = str(fid)
				best_d = d
		if best != "":
			out[best] = _moved(b, free[best])
			free.erase(best)
		elif not b.ids.is_empty(): orphans.append(id)
	var keys: Array = free.keys()
	keys.sort()
	for fid in keys:
		var f: Dictionary = free[fid]
		out[fid] = {"kind": f.kind, "tier": f.tier, "area": f.area, "pos": [float(f.pos[0]), float(f.pos[1])], "ids": []}
	for id in orphans:
		var key: String = id
		while out.has(key): key += "~"
		out[key] = boxes[id]
	return out


static func _moved(box: Dictionary, furniture: Dictionary) -> Dictionary:
	var out: Dictionary = box.duplicate(true)
	out.area = furniture.area
	out.pos = [float(furniture.pos[0]), float(furniture.pos[1])]
	return out

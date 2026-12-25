extends RefCounted
## 按中文名找运行时物品编号（2026-11-09，开发定，用户 2026-11-09 授权）。
## 心愿、关卡、旧船、委托、成就、采集与矿物的资料写名字，统一按当前物品表换成编号。
## 字典要求可以写几组候选，取第一组名字全找得到的；没有完整组时保留最后一组里找得到的项。
## “wish_” 开头的条件不是物品，原样保留；行式资料允许指定旧编号兜底，未登记的项跳过。
const Economy = preload("game_economy.gd")

static var _ids := {}
static var _items: Dictionary = {}

## 名称索引和物品详情来自同一张表；测试切换物品表后清空 _ids 即可一起重建。
static func _table() -> Dictionary:
	if _items.is_empty() or _ids.is_empty():
		_items = Economy.items()
		_ids.clear()
		for item_id in _items:
			var item_name := str(_items[item_id].get("name", ""))
			if item_name != "" and not _ids.has(item_name): _ids[item_name] = str(item_id)
	return _items

## 名字 → 编号；兜底编号与名字一致时优先使用，避免同名旧物品换号；查不到且无已登记兜底时为 ""。
static func id(name: String, fallback: String = "") -> String:
	var items = _table()
	var key := name.strip_edges()
	if fallback != "" and items.has(fallback) and str(items[fallback].get("name", "")) == key: return fallback
	if _ids.has(key): return str(_ids[key])
	return fallback if fallback != "" and items.has(fallback) else ""

## 编号对应的中文名（没登记为 ""）。
static func name_of(item_id: String) -> String:
	return str(_table().get(item_id, {}).get("name", ""))

## 这个编号现在登记了没有。
static func known(item_id: String) -> bool:
	return _table().has(item_id)

## 把 [[中文名, 兜底编号, 其余字段…], …] 换成 [[编号, 其余字段…], …]，查不到的行去掉。
static func resolve_rows(rows: Array) -> Array:
	var out = []
	for row in rows:
		var item = id(str(row[0]), str(row[1]))
		if item == "": continue
		var resolved = [item]
		resolved.append_array(row.slice(2))
		out.append(resolved)
	return out

## 一组 {名字: 数量} 全都找得到时换成 {编号: 数量}，找不全为 null。
static func _resolve(group: Dictionary) -> Variant:
	var out := {}
	for k in group:
		var key := str(k)
		var item := key if key.begins_with("wish_") or _table().has(key) else id(key)
		if item == "": return null
		out[item] = int(out.get(item, 0)) + int(group[k])
	return out

## 几组候选（数组）或一组（字典）→ {编号: 数量}。键写物品编号的原样认（2026-11-15 规则表统一第二轮：表里的谢礼、附件写编号）。
static func pick(spec: Variant) -> Dictionary:
	var groups: Array = spec if spec is Array else [spec] if spec is Dictionary else []
	for g in groups:
		if not g is Dictionary: continue
		var got: Variant = _resolve(g)
		if got != null: return got
	var out := {}
	if groups.is_empty() or not groups[-1] is Dictionary: return out
	for k in groups[-1]:
		var key := str(k)
		var item := key if key.begins_with("wish_") or _table().has(key) else id(key)
		if item != "": out[item] = int(out.get(item, 0)) + int(groups[-1][k])
	return out

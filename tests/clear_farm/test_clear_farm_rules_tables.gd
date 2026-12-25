extends SceneTree
## 规则表统一的自动检查（2026-11-15，主管定）：表目录 config/rules_index.json 里登记的每张表都过一遍——
## 文件在、读得出；表目录里写的检查路径下：图在不在、物品编号对不对、地图编号存不存在、文本键有没有、节日编号对不对；
## config/ 下每个文件都登记了；核心模块不读文件、自己抄了一份的数（体力起点、封顶）和表里一样。
## 检查路径的写法见表目录的 path_syntax。新加一张规则表：登记进表目录、写上 check，这里不用改。
const INDEX := "res://config/rules_index.json"
const ItemNames = preload("res://runtime/item_names.gd")
const World = preload("res://runtime/clear_world.gd")
const Loc = preload("res://runtime/localization.gd")
const Clock = preload("res://core/world_clock.gd")
const RuleTables = preload("res://runtime/rule_tables.gd")
const CATALOG := "res://assets/clear_farm/standard_v1/catalog.json"
## 程序画的、按树种换图的（不在图册里），同地上物件表的测试。
const CODE_ART := ["wildtree", "item", "ripple", "fruittree"]
var checks := 0
var failures := 0
var _catalog := {}
var _variants = null
var _items_v2 := {}
var _item_names := {}
var _festivals := {}


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var index: Dictionary = _json(INDEX)
	check(not index.is_empty() and index.get("tables", []) is Array, "表目录读得出")
	_catalog = _json(CATALOG).get("assets", {})
	_variants = load("res://runtime/art_variants.gd").new()
	check(_variants.load_default().get("ok", false), "登记图读得出")
	_items_v2 = _json("res://config/items_v2.json").get("items", {})
	for k in _items_v2: _item_names[str(_items_v2[k].get("name", ""))] = true
	_festivals = _json("res://config/villagers.json").get("festivals", {})
	Loc.load_tables()
	test_index(index)
	for t in index.get("tables", []): test_table(t, index)
	test_core_mirrors()
	print("Clear farm rules tables: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


## 表目录本身：每行字段齐、编号不重复；config/ 下每个文件（目录）都登记了。
func test_index(index: Dictionary) -> void:
	var ids := {}
	var files := {}
	for t in index.get("tables", []):
		for field in ["id", "kind", "file", "title", "manages", "reader", "overview"]:
			check(t.has(field), "表目录 %s 少 %s" % [t.get("id", "?"), field])
		check(not ids.has(t.get("id")), "表目录编号重复：%s" % t.get("id"))
		ids[t.get("id")] = true
		files[str(t.get("file"))] = true
		check(str(t.get("kind")) in ["rules", "content", "cache", "index"], "%s 的 kind 只能是 rules、content、cache、index" % t.get("id"))
		if str(t.get("kind")) == "rules": check(t.get("overview", []).size() > 0, "规则表 %s 要写对应总览哪一页" % t.get("id"))
		for test in t.get("tests", []): check(FileAccess.file_exists("res://" + str(test)), "%s 写的测试 %s 在" % [t.id, test])
	var dir := DirAccess.open("res://config")
	for name in dir.get_files():
		if name.ends_with(".import") or name.ends_with(".uid"): continue
		check(files.has("config/" + name), "config/%s 登记进表目录 config/rules_index.json" % name)
	for name in dir.get_directories():
		check(files.has("config/" + name), "config/%s/ 登记进表目录 config/rules_index.json" % name)


func test_table(t: Dictionary, index: Dictionary) -> void:
	var id := str(t.get("id", "?"))
	var path := "res://" + str(t.get("file", ""))
	check(FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path), "%s 的文件 %s 在" % [id, t.get("file")])
	var spec: Dictionary = t.get("check", {})
	if str(t.get("format", "json")) == "gdscript":
		var consts: Dictionary = load(path).get_script_constant_map() if ResourceLoader.exists(path) else {}
		for name in spec.get("gd_consts", []): check(consts.has(name) and (consts[name] is Dictionary or consts[name] is Array) and not consts[name].is_empty(), "%s 的 %s 在" % [id, name])
		return
	if not path.ends_with(".json"): return
	var doc := _json(path)
	check(not doc.is_empty(), "%s 读得出（%s）" % [id, t.get("file")])
	var extra_areas: Array = t.get("area_extra", [])
	for kind in spec:
		for p in spec[kind]:
			var found := _collect(doc, str(p).split("."), 0)
			check(not found.is_empty(), "%s 的检查路径 %s 找得到东西" % [id, p])
			for v in found: _check_value(id, str(kind), str(p), v, extra_areas)


## 按路径一层层往下找，返回找到的值（数组在调用处逐项查）。
func _collect(node: Variant, parts: PackedStringArray, at: int) -> Array:
	if at >= parts.size(): return [node]
	var part := parts[at]
	var out := []
	if part == "*":
		var kids: Array = node.values() if node is Dictionary else (node if node is Array else [])
		for kid in kids: out.append_array(_collect(kid, parts, at + 1))
	elif node is Dictionary and node.has(part):
		out.append_array(_collect(node[part], parts, at + 1))
	elif node is Array and part.is_valid_int() and int(part) < node.size():
		out.append_array(_collect(node[int(part)], parts, at + 1))
	return out


func _check_value(id: String, kind: String, p: String, v: Variant, extra_areas: Array) -> void:
	if kind.ends_with("_keys"):
		check(v is Dictionary, "%s 的 %s 是字典" % [id, p])
		if v is Dictionary:
			for k in v: _check_one(id, kind.trim_suffix("_keys"), p + " 的键", k, extra_areas)
		return
	if v is Array:
		for x in v: _check_one(id, kind, p, x, extra_areas)
	else:
		_check_one(id, kind, p, v, extra_areas)


func _check_one(id: String, kind: String, p: String, v: Variant, extra_areas: Array) -> void:
	var s := str(v)
	match kind:
		"item":
			check(ItemNames.known(s), "%s 的 %s：物品编号 %s 物品表里没有" % [id, p, s])
		"item_or_name":
			check(ItemNames.known(s) or ItemNames.id(s) != "", "%s 的 %s：%s 既不是物品编号也不是物品名" % [id, p, s])
		"item_name":
			check(_item_names.has(s), "%s 的 %s：物品表里没有叫 %s 的东西" % [id, p, s])
		"item_key":
			check(s.begins_with("@") or _items_v2.has(s), "%s 的 %s：物品表里没有键 %s" % [id, p, s])
		"image":
			var res := s if s.begins_with("res://") else "res://" + s
			check(FileAccess.file_exists(res), "%s 的 %s：图 %s 不在" % [id, p, s])
		"art":
			check(_art_ok(s), "%s 的 %s：图名 %s 解析不出图" % [id, p, s])
		"area":
			check(World.AREAS.has(s) or s in extra_areas, "%s 的 %s：地图编号 %s 不存在" % [id, p, s])
		"text":
			check(Loc.has(s), "%s 的 %s：文本表里没有 %s" % [id, p, s])
		"festival":
			check(_festivals.has(s), "%s 的 %s：没有节日 %s" % [id, p, s])
		_:
			check(false, "%s：不认识的检查种类 %s" % [id, kind])


func _art_ok(name: String) -> bool:
	if name in CODE_ART or _catalog.has(name): return true
	if name.begins_with("marks:"): return ResourceLoader.exists("res://assets/map_world/marks/%s.png" % name.trim_prefix("marks:")) or ResourceLoader.exists("res://assets/map_world/marks/%s_spring.png" % name.trim_prefix("marks:"))
	var sid := name if name.begins_with("scenery:") else "scenery:" + name
	return not _variants.visual(sid, {"usage": "map"}).is_empty()


## 核心模块（core/）不读文件，自己留着的几个数要和表里一样：改表时这里会提醒一起改。
func test_core_mirrors() -> void:
	var st: Dictionary = RuleTables.balance().get("STAMINA", {})
	# 2026-11-15 第二轮起核心模块直接按表取，这里查取到的就是表里的数（不再是两份）。
	check(Clock.defaults_max_stamina() == float(st.get("start", -1)), "体力起点：core/world_clock.gd 取的是 balance.json 的 STAMINA.start")
	check(Clock.LEGACY_START_STAMINA == float(st.get("legacy_start", -1)), "旧档体力起点：core/world_clock.gd 取的是 STAMINA.legacy_start")
	check(Clock.MAX_STAMINA_CAP == float(st.get("cap", -1)), "体力封顶：core/world_clock.gd 取的是 STAMINA.cap")
	check(Clock.LIGHTNING_PER_TREE == float(RuleTables.weather().get("lightning", {}).get("per_tree_per_hour", -1)) and Clock.LIGHTNING_PER_TREE > 0.0, "雷击几率：core/world_clock.gd 取的是 weather.json 的 lightning")

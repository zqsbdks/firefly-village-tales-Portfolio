extends RefCounted
## 新物品总表（开发定，用户 2026-11-09 授权）：config/items_v2.json（2026-11-15 起是唯一的一份，直接改表；原来的生成脚本已删，自查见 tests/tools/test_items_table.py），
## 游戏里的物品、价格、作物、果树、鱼、虫、料理、机器、合成、商店、牲畜、建筑、工具升级都从这里取。
## 每件物品运行时的编号是 rid（和旧物品对应的沿用旧编号，去向见表里 legacy 一节），表里的键 key 是出图编号；
## 美术对象编号是 item:<key>，图在 assets/items/（尺寸从 assets/items/index.json 取）。
## 旧物品里系统还要用的 19 件（legacy.kept：斗虫和宠物设备、厨具、恋爱手环戒指、稀有虫卵、水、纪念摆设）照旧保留，见 KEPT。
const BoxLayout = preload("res://runtime/insect_box_layout.gd")
const InsectBoxes = preload("res://runtime/insect_boxes.gd")
const PATH = "res://config/items_v2.json"
const INDEX_PATH = "res://assets/items/index.json"
const ITEMS_DIR = "res://assets/items/"
## 新类别 → 运行时类别（出货分组、店里收什么、喂虫、送礼都按运行时类别）。
const CATEGORY = {
	"veg": "crop", "fruitveg": "crop", "grain": "crop", "flower": "crop", "fruit": "fruit",
	"seed": "seed", "tree_seed": "seed", "sapling": "sapling", "forage": "forage", "food": "food",
	"artisan": "processed_good", "processed": "material", "seasoning": "processed_good", "product": "animal_product",
	"fish": "fish", "mineral": "mineral", "gem": "mineral", "relic": "fossil", "ore": "ore", "ingot": "ingot",
	"material": "material", "tool": "tool", "equipment": "device", "machine": "device", "chest": "device",
	"fertilizer": "fertilizer", "insect_food": "insect_food", "bait": "bait", "feed": "supply", "consumable": "supply",
	"pet_item": "pet_item", "furniture": "decor", "decor": "decor", "wallpaper": "decor", "floor": "decor", "path": "decor",
	"top": "clothing", "bottom": "clothing", "outfit": "clothing", "hat": "clothing", "shoes": "clothing", "accessory": "accessory", "junk": "junk"}
## 不算背包物品的类别：虫是活物（进虫箱，见 insect_ecology_catalog.gd），ui_icon 只是界面上的空袋子、树苗底图。
const NOT_ITEMS = ["insect", "ui_icon"]
## 能放进出货箱的类别（家具、衣服、工具、机器不能出货，只能在店里按半价卖回去）。
const SHIPPABLE = ["crop", "crop_variant", "fruit", "seed", "sapling", "forage", "food", "processed_good", "animal_product", "fish", "mineral", "fossil",
	"ore", "ingot", "material", "fertilizer", "insect_food", "bait", "supply", "insect_egg"]
## 保留的旧物品（开发定，用户 2026-11-09 授权）：出货价、哪家店卖、买价；旧的内容编号沿用（老图照用）。
const KEPT = {
	"breeding_box": {"price": 0}, "fusion_table": {"price": 0}, "gu_jar": {"price": 0}, "water": {"price": 0}, "star_ring": {"price": 0},
	"rare_egg": {"price": 500},
	"pet_harness": {"price": 300, "shop": "suhe_ranch", "buy": 600}, "pet_whistle": {"price": 200, "shop": "suhe_ranch", "buy": 400},
	"frying_pan": {"price": 400, "shop": "azhu_workshop", "buy": 800}, "steamer": {"price": 600, "shop": "azhu_workshop", "buy": 1200},
	"clay_pot": {"price": 1000, "shop": "azhu_workshop", "buy": 2000}, "oven": {"price": 1500, "shop": "azhu_workshop", "buy": 3000},
	"dessert_table": {"price": 2500, "shop": "azhu_workshop", "buy": 5000},
	"bamboo_bracelet": {"price": 500, "shop": "azhu_workshop", "buy": 1000}, "regen_fluid": {"price": 150, "shop": "ahu_insect_shop", "buy": 300},
	"decor_bug_frame": {"price": 200, "shop": "ahu_insect_shop", "buy": 400},
	"decor_village_painting": {"price": 0}, "decor_village_bench": {"price": 0}, "decor_memorial_clock": {"price": 0}, "decor_harvest_monument": {"price": 0}}
const KEPT_CONTENT = {"bamboo_bracelet": "content:supply:da9e960f8f676e47af30", "breeding_box": "content:device:0a56fb4e19525a0e8d78",
	"clay_pot": "content:cookware:f96627cb2c9a7fd6ac12", "dessert_table": "content:cookware:d12344c8fdbdd41718bb", "frying_pan": "content:cookware:a3ca8b5522bcd1d6486c",
	"oven": "content:cookware:79d68a8ca321e39492bd", "rare_egg": "content:insect_egg:85110e0a81aa82d55eea", "star_ring": "content:supply:b74079fb4c8b80c97c4e",
	"steamer": "content:cookware:7f5c032f3d78271d5d5b"}
## 变异作物的编号前缀（变异作物 = mutant_<作物编号>）和大号畜产品（编号: [名字, 原产物编号, 售价]）。
const MUTANT_PREFIX = "mutant_"
const LARGE_PRODUCTS = {"large_egg": ["大鸡蛋", "egg", 95], "large_milk": ["大牛奶", "milk", 200]}
## 技能名：合成表里写 insects 的是捕虫（catching）。
const SKILL_NAMES = {"farming": "farming", "foraging": "foraging", "fishing": "fishing", "insects": "catching", "mining": "mining", "ranching": "ranching", "raising": "raising"}
## 作物五张阶段图（美术标准 §24：种下、发芽、半熟、可收获、枯萎）对应种田的阶段名。
const CROP_STAGES = ["seed", "seedling", "half_mature", "harvest", "withered"]
const SEASONS = ["spring", "summer", "autumn", "winter"]

static var _doc: Dictionary = {}
static var _errors: Array = []
static var _items: Dictionary = {}
static var _rid_of: Dictionary = {}
static var _key_of: Dictionary = {}
static var _by_name: Dictionary = {}
static var _sizes: Dictionary = {}
static var _index_by_item: Dictionary = {}
static var _masters_by_key: Dictionary = {}
static var _art: Dictionary = {}

static func _ensure() -> bool:
	if not _doc.is_empty(): return _errors.is_empty()
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if not parsed is Dictionary:
		_doc = {"items": {}}; _errors = ["items_v2_missing_or_invalid"]
		return false
	_doc = parsed
	_errors = validate(parsed)
	for key in parsed.items:
		var e: Dictionary = parsed.items[key]
		_rid_of[key] = str(e.rid)
		_key_of[str(e.rid)] = key
		if e.cls in NOT_ITEMS: continue
		var item = e.duplicate(true)
		item.erase("rid"); item.erase("aliases")
		item["key"] = key
		item["category"] = CATEGORY.get(e.cls, "misc")
		item["price"] = int(e.get("price", 0))
		_items[str(e.rid)] = item
		_by_name[e.name] = str(e.rid)
	# 变异作物（主管 2026-11-11 定照原件恢复，游戏档案 §3）：每种作物一种“变异××”，只从 1% 的变异收获来（奇异肥料 10%），默认紫星，
	# 售价是原作物的 3 倍；运行时生成（不在总表里），图先借原作物的（icon_of，美术占位）。类别 crop_variant：出货算种田，杂货店收。
	for key in parsed.items:
		var crop: Dictionary = parsed.items[key]
		if not crop.has("crop") or crop.cls in NOT_ITEMS: continue
		var mutant = MUTANT_PREFIX + str(crop.rid)
		var mutant_name = "变异" + str(crop.name)
		_items[mutant] = {"key": "", "name": mutant_name, "cls": crop.cls, "category": "crop_variant", "price": int(crop.get("price", 0)) * 3, "icon_of": key, "mutant_of": str(crop.rid)}
		_by_name[mutant_name] = mutant
	# 大号畜产品（主管 2026-11-11 定照原件恢复，游戏档案 §5、§23）：好感 600 以上一半机会出，大鸡蛋 95G、大牛奶 200G；图先借鸡蛋、牛奶的。
	for large in LARGE_PRODUCTS:
		var row: Array = LARGE_PRODUCTS[large]
		var base_key = str(_key_of.get(str(row[1]), ""))
		if base_key == "": continue
		_items[large] = {"key": "", "name": str(row[0]), "cls": "product", "category": "animal_product", "price": int(row[2]), "icon_of": base_key, "large_of": str(row[1])}
		_by_name[str(row[0])] = large
	# 菜谱纸、图纸（运行时生成，不在总表里）：要在店里买才会的料理（杂货店卖菜谱）和合成（木工坊卖图纸），
	# 编号 recipe_<料理或东西的编号>；背包里用它学会（learn_recipe）。村民来信也会附菜谱。
	for key in parsed.get("recipes", {}):
		var r: Dictionary = parsed.recipes[key]
		if str(r.get("learn", "start")) != "shop": continue
		var dish = str(parsed.items[key].rid)
		var price = int(r.get("recipe_price", 200))
		_items["recipe_" + dish] = {"key": "", "name": str(parsed.items[key].name) + "菜谱", "cls": "recipe", "category": "recipe", "price": price / 4, "buy": price, "shop": "mira_grocery", "recipe_of": dish, "icon_of": key}
		_by_name[_items["recipe_" + dish].name] = "recipe_" + dish
	for key in parsed.get("craft", {}):
		var c: Dictionary = parsed.craft[key]
		if str(c.get("learn", "")) != "shop:carpenter": continue
		var id = str(parsed.items[key].rid)
		var value = 0
		for k in c.get("in", {}): value += int(parsed.items.get(k, {}).get("price", 0)) * int(c["in"][k])
		var price = maxi(1000, int(round(value * 10.0 / 100.0)) * 100)
		_items["recipe_" + id] = {"key": "", "name": str(parsed.items[key].name) + "图纸", "cls": "recipe", "category": "recipe", "price": price / 4, "buy": price, "shop": "azhu_workshop", "recipe_of": id, "icon_of": key}
		_by_name[_items["recipe_" + id].name] = "recipe_" + id
	for rid in parsed.get("legacy", {}).get("kept", {}):
		var old: Dictionary = parsed.legacy.kept[rid]
		var kept: Dictionary = KEPT.get(rid, {"price": 0})
		var item = {"key": "", "name": old.name, "cls": "legacy", "category": old.category, "price": int(kept.price), "legacy": true}
		if kept.has("buy"): item["buy"] = int(kept.buy); item["shop"] = kept.shop
		_items[rid] = item
		_by_name[old.name] = rid
	for rid in BATTLE_DECOR:
		_items[rid] = {"key": "", "name": BATTLE_DECOR[rid], "cls": "legacy", "category": "decor", "price": 0, "legacy": true}
		_by_name[BATTLE_DECOR[rid]] = rid
	# 祖父母线的遗物摆件（2026-11-12）：不卖，翻出来以后收进背包、摆在家里；图在 assets/items/keepsake/。
	for rid in KEEPSAKE_DECOR:
		_items[rid] = {"key": "", "name": KEEPSAKE_DECOR[rid], "cls": "legacy", "category": "decor", "price": 0, "legacy": true}
		_by_name[KEEPSAKE_DECOR[rid]] = rid
	# 虫箱（2026-11-12，runtime/insect_boxes.gd 的 8 种＋旧虫箱，每种小中大三档）：斗虫用品店卖（旧虫箱捉虫套件送的、不卖）；
	# 上架条件（捉虫解锁、第一次捉到某类虫、古虫复苏箱）由虫子会话在店里接，这里先登记物品和价钱。
	for box in BoxLayout.all_items():
		var price: int = InsectBoxes.price(str(box.kind), str(box.tier))
		var item := {"key": "", "name": InsectBoxes.box_name(str(box.kind), str(box.tier)), "cls": "legacy", "category": "decor", "price": price / 2, "legacy": true}
		if price > 0:
			item["buy"] = price
			item["shop"] = "ahu_insect_shop"
		_items[box.id] = item
		_by_name[item.name] = box.id
	_build_made(parsed)
	return _errors.is_empty()

## 加工成品按主料定价（数值会话 2026-11-11 定、主管交农牧实现，规则见 docs/systems/加工成品按原料定价.md）：
## 机器配方里写类别的（@veg、@fruit、@fish）而且带定价公式的那几条——腌菜、果酒、果酱、刨冰、熏鱼、鱼干——每种主料出一件自己的成品，
## 编号 <成品编号>__<主料编号>，名字“腌菜（芜菁）”，运行时生成（不在总表里），类别同原成品、图借原成品的；
## 成品价 = 主料售价 × mul ＋ add，四舍五入到 5G（mul、add 是总表 machines 那条配方的 price）；熏鱼、鱼干的主料是 4 星以上的鱼时成品价 = 鱼价。
## 原成品（固定价）留着：心愿谢礼、旧档里的照旧；要“腌菜”的地方任何主料的都算（会话 _family_costs）。
const MADE_SEP = "__"
const PLAIN_FISH_STARS = 4
static var _made: Dictionary = {}  # 原成品编号 → {主料编号: 成品编号}
static var _made_family: Dictionary = {}  # 原成品编号 → [原成品, 各主料的成品…]
static func _build_made(parsed: Dictionary) -> void:
	var sources: Array = _items.keys()
	sources.sort()
	for mkey in parsed.get("machines", {}):
		# 和 game_config.gd 的 _build_machines 一样：一台机器里前面的配方占了的主料，后面写类别的配方不再收。
		var claimed := {}
		for row in parsed.machines[mkey]:
			var ins: Dictionary = row.get("in", {})
			var token := ""
			for k in ins:
				if str(k).begins_with("@"): token = str(k)
			if token == "":
				for k in ins:
					var fixed = str(_rid_of.get(str(k), ""))
					if not claimed.has(fixed):
						claimed[fixed] = true
						break
				continue
			var out_key = str(row.get("out", ""))
			var base_rid = str(_rid_of.get(out_key, ""))
			var rule = row.get("price")
			for src in sources:
				if claimed.has(src) or not matches(token, src): continue
				claimed[src] = true
				if not rule is Dictionary or not _items.has(base_rid): continue
				var base: Dictionary = _items[base_rid]
				var id: String = base_rid + MADE_SEP + str(src)
				if _items.has(id): continue
				var made_name = "%s（%s）" % [str(base.name), str(_items[src].name)]
				var item = {"key": "", "name": made_name, "cls": base.cls, "category": base.category, "price": made_price(rule, _items[src], token), "icon_of": out_key, "made_of": str(src), "product_of": base_rid}
				if base.has("energy"): item["energy"] = base.energy
				_items[id] = item
				_by_name[made_name] = id
				if not _made.has(base_rid):
					_made[base_rid] = {}
					_made_family[base_rid] = [base_rid]
				_made[base_rid][str(src)] = id
				_made_family[base_rid].append(id)
## 一条定价公式（{mul, add}）用在一件主料上的成品价。
static func made_price(rule: Dictionary, source: Dictionary, token: String) -> int:
	var price := int(source.get("price", 0))
	if token == "@fish" and int(source.get("fish", {}).get("stars", 0)) >= PLAIN_FISH_STARS: return price
	return int(round((price * float(rule.get("mul", 1.0)) + float(rule.get("add", 0.0))) / 5.0)) * 5
## 这种主料做出来的那件成品（没有按主料分的返回原成品）。
static func made_variant(base_rid: String, source_rid: String) -> String:
	_ensure()
	return str(_made.get(base_rid, {}).get(source_rid, base_rid))
## 按主料分的成品是哪一类的（“腌菜（芜菁）”→ 腌菜的编号）；别的东西返回自己。
static func product_of(rid_value: String) -> String:
	_ensure()
	return str(_items.get(rid_value, {}).get("product_of", rid_value))
## 一类成品的全部编号（原成品在最前）；不是这种成品返回只有自己的一项。
static func made_family(base_rid: String) -> Array:
	_ensure()
	return _made_family.get(base_rid, [base_rid])
static func has_made_family(base_rid: String) -> bool:
	_ensure()
	return _made_family.has(base_rid)

## 祖父母线的遗物摆件（2026-11-12，runtime/grandparents.gd 的 KEEPSAKE_ITEMS）。旧放大镜是成就“爷爷的笔记”的谢礼，空相框跟着最后一张照片。
const KEEPSAKE_DECOR = {"keepsake_kagura_bell": "神乐铃", "keepsake_miko_robe": "叠好的巫女服", "keepsake_letter": "给爷爷的信",
	"keepsake_sewing_box": "针线盒", "keepsake_tea_bowls": "一对茶碗", "keepsake_net_frame": "爷爷的捕虫网铁框",
	"keepsake_magnifier": "旧放大镜", "keepsake_photo_frame": "空相框"}

## 斗虫的锻炼器材和奖杯摆件（用户 2026-11-09 确认；不在新物品表里，摆放资料见 game_config.gd 的 BATTLE_DECOR，色块占位）。
const BATTLE_DECOR = {"train_post": "对练木桩", "train_weight": "负重台", "train_wheel": "跑轮", "train_rope": "角力绳",
	"trophy_master": "名人奖杯", "trophy_cup_gold": "斗虫大会金杯", "trophy_cup_silver": "斗虫大会银杯", "trophy_cup_bronze": "斗虫大会铜杯",
	"trophy_ch_tiny": "小虫赛奖杯", "trophy_ch_shell": "甲系赛奖杯", "trophy_ch_blade": "刃系赛奖杯", "trophy_ch_wing": "翅系赛奖杯",
	"trophy_ch_venom": "毒系赛奖杯", "trophy_ch_native": "土生土长奖杯", "trophy_ch_solo": "独虫赛奖杯", "trophy_ch_kin": "一族赛奖杯",
	"trophy_ch_fused": "融合赛奖杯", "trophy_golden_tub": "金斗盆"}

## 结构校验：编号、名字唯一，价格是非负整数，配方、加工、合成、商店、建筑、牲畜、工具升级里引用的物品都存在，作物和果树资料齐全。
static func validate(doc: Dictionary) -> Array:
	var errors: Array = []
	if doc.get("schema") != "items_v2" or not doc.get("items") is Dictionary: return ["unsupported_items_schema"]
	var rids := {}; var names := {}
	for key in doc.items:
		var e = doc.items[key]
		if not e is Dictionary or not e.get("name") is String or not e.get("cls") is String or not e.get("rid") is String:
			errors.append("invalid_item:" + str(key)); continue
		if rids.has(e.rid): errors.append("duplicate_rid:" + e.rid)
		if names.has(e.name): errors.append("duplicate_name:" + e.name)
		rids[e.rid] = key; names[e.name] = key
		for alias in e.get("aliases", []):
			if rids.has(alias): errors.append("duplicate_alias:" + str(alias))
		if not _nonneg(e.get("price", 0)) or not _nonneg(e.get("buy", 0)): errors.append("invalid_price:" + key)
		if e.has("crop"):
			var c = e.crop
			if not c is Dictionary or not c.get("stage_days") is Array or c.stage_days.size() != 3 or not _seasons(c.get("seasons")): errors.append("invalid_crop:" + key)
			else:
				for d in c.stage_days:
					if not _nonneg(d) or int(d) < 1: errors.append("invalid_crop_days:" + key)
				if not _nonneg(c.get("regrow", 0)): errors.append("invalid_regrow:" + key)
		if e.has("tree") and (not e.tree is Dictionary or not _seasons(e.tree.get("seasons")) or not _nonneg(e.tree.get("grow_days"))): errors.append("invalid_tree:" + key)
		if e.has("grows") and not doc.items.has(e.grows): errors.append("unknown_grows:" + key)
		if e.cls == "fish" and not e.get("fish") is Dictionary: errors.append("missing_fish_data:" + key)
		if e.cls == "insect" and not e.get("insect") is Dictionary: errors.append("missing_insect_data:" + key)
	var refs: Array = []
	for key in doc.get("recipes", {}): refs.append([key, doc.recipes[key].get("in", {}).keys()])
	for key in doc.get("machines", {}):
		for row in doc.machines[key]: refs.append([key, row.get("in", {}).keys() + [row.get("out", "")]])
	for key in doc.get("craft", {}): refs.append([key, doc.craft[key].get("in", {}).keys()])
	for sid in doc.get("shops", {}): refs.append([sid, doc.shops[sid].get("offers", {}).keys()])
	for nm in doc.get("buildings", {}):
		var b = doc.buildings[nm]
		refs.append([nm, b.get("in", {}).keys()])
		for up in b.get("upgrades", []): refs.append([nm, up.get("in", {}).keys()])
	for nm in doc.get("livestock", {}):
		var a = doc.livestock[nm]
		refs.append([nm, [a.get("product", "")] + ([a.tool] if str(a.get("tool", "")) != "" else [])])
	for lv in doc.get("tool_upgrades", {}): refs.append([lv, [doc.tool_upgrades[lv].get("material", "")]])
	for row in refs:
		for ref in row[1]:
			var r = str(ref)
			if r.begins_with("@"): continue
			if not doc.items.has(r): errors.append("unknown_reference:" + str(row[0]) + ":" + r)
	return errors

static func _nonneg(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floor(float(v)) and float(v) >= 0.0 and float(v) <= 1000000000.0

static func _seasons(v: Variant) -> bool:
	if not v is Array or v.is_empty(): return false
	for s in v:
		if not s in SEASONS: return false
	return true

static func ok() -> bool: return _ensure()
static func errors() -> Array:
	_ensure()
	return _errors.duplicate()
static func doc() -> Dictionary:
	_ensure()
	return _doc
## rid → 物品（key、name、cls、category、price，有的带 buy、shop、crop、tree、energy、icon……）。只读，别改。
static func items() -> Dictionary:
	_ensure()
	return _items
static func item(rid: String) -> Dictionary:
	_ensure()
	return _items.get(rid, {})
static func has(rid: String) -> bool:
	_ensure()
	return _items.has(rid)
static func rid(key: String) -> String:
	_ensure()
	return str(_rid_of.get(key, ""))
static func key_of(rid_value: String) -> String:
	_ensure()
	return str(_key_of.get(rid_value, ""))
static func by_name(name: String) -> String:
	_ensure()
	return str(_by_name.get(name, ""))
static func name_of(rid_value: String) -> String:
	_ensure()
	return str(_items.get(rid_value, {}).get("name", ""))
## 美术对象编号：新物品 item:<key>，保留的旧物品沿用旧内容编号（没有的返回空）。
static func content_id(rid_value: String) -> String:
	_ensure()
	if KEPT_CONTENT.has(rid_value): return KEPT_CONTENT[rid_value]
	var key = str(_key_of.get(rid_value, ""))
	if key.is_empty() and _items.get(rid_value, {}).has("icon_of"): key = str(_items[rid_value].icon_of)
	return "" if key.is_empty() else "item:" + key
## 把表里的 key（或类别写法 @veg 这类）换成运行编号。
static func ref(key: String) -> String:
	if key.begins_with("@"): return key
	return rid(key)
static func refs(bundle: Dictionary) -> Dictionary:
	var out := {}
	for k in bundle: out[ref(str(k))] = int(bundle[k])
	return out
static func of_cls(cls_names: Array) -> Array:
	_ensure()
	var out: Array = []
	for r in _items:
		if _items[r].cls in cls_names: out.append(r)
	out.sort()
	return out
## 一种类别写法（@veg 蔬菜、@fruit 水果和果蔬、@fish 鱼、@ore 矿石、@junk 钓到的杂物）包含哪些物品。
static func matches(token: String, rid_value: String) -> bool:
	var e: Dictionary = item(rid_value)
	if e.is_empty(): return false
	match token:
		"@veg": return e.cls == "veg"
		"@fruit": return e.cls in ["fruit", "fruitveg"]
		"@fish": return e.cls == "fish"
		"@ore": return e.cls == "ore"
		"@junk": return e.cls == "junk"  # 钓到的杂物（2026-11-10，堆肥箱收）
	return token == rid_value

# ---- 美术：item:<key> 的图 ----

## 不在新物品表里的东西（保留的旧物品、斗虫锻炼器材和奖杯）补画的图（2026-11-10，art_work/items_20261110，原图名 ii_ 开头）：
## 按名字在物品图索引里找，{"icon": 文件, "map": 文件}（相对 assets/items/）；新物品表里的东西和没补画的返回空。
## 美术对象编号是 item:~<运行编号>（legacy_art_id；只给界面取图用，不进 content_id——内容编号进存档指纹，不能跟着有没有图变）。
const LEGACY_ART_ID = "item:~"
static func legacy_art_id(rid_value: String) -> String:
	return "" if legacy_art(rid_value).is_empty() else LEGACY_ART_ID + rid_value
static func legacy_art(rid_value: String) -> Dictionary:
	_ensure()
	if _key_of.has(rid_value) or not _items.has(rid_value) or not bool(_items[rid_value].get("legacy", false)): return {}
	_ensure_index()
	var out := {}
	for f in _index_by_item.get(str(_items[rid_value].name), []):
		if str(f.get("sheet", "")).begins_with("ii_") and str(f.get("kind", "")) in ["icon", "placed"] and str(f.use) in ["icon", "map"]:
			out[str(f.use)] = str(f.file)
	return out

static func _ensure_index() -> void:
	if not _sizes.is_empty(): return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(INDEX_PATH)) if FileAccess.file_exists(INDEX_PATH) else null
	if not parsed is Dictionary: _sizes = {"": [0, 0]}; return
	for f in parsed.get("files", []):
		var file := str(f.file)
		_sizes[file] = f.get("size", [0, 0])
		_index_by_item.get_or_add(str(f.get("item", "")), []).append(f)
		if f.get("use") == "master" and file.ends_with("_master.png"):
			_masters_by_key[file.get_file().trim_suffix("_master.png")] = file

static func _variant(id: String, usage: String, file: String, extra: Dictionary = {}) -> Dictionary:
	var res_path := file if file.begins_with("res://") else ("res://" + file if file.begins_with("assets/") else ITEMS_DIR + file)
	var size = _sizes.get(file, [0, 0])
	# 索引（assets/items/index.json）里没登记的图（后来补的物品、家具、摆设，2026-11-17 纸灯笼在快捷栏显示成文字）：直接读 PNG 文件头的宽高
	if int(size[0]) <= 0: size = _png_size(res_path)
	var w := int(size[0]); var h := int(size[1])
	var v = {"id": id, "usage": usage, "path": res_path, "canvas_px": [w, h], "version": 1}
	if usage == "map": v["anchor_px"] = [w / 2, h - 1]
	else: v["anchor_px"] = [w / 2, h / 2]
	if usage == "icon": v["display_px"] = [32, 32]
	elif usage == "codex": v["display_px"] = [128, 128]
	elif usage == "master": v["display_px"] = [w, h]
	v.merge(extra, true)
	return v

## PNG 文件头里的宽高（第 16～23 字节，大端），读不到返回 [0, 0]
static func _png_size(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 24: return [0, 0]
	f.seek(16)
	f.big_endian = true
	return [int(f.get_32()), int(f.get_32())]

## 美术登记格式（同 config/art_variants.json 的 objects 里的一条）；不是 item: 编号或找不到返回空。
static func art_record(object_id: String) -> Dictionary:
	if not object_id.begins_with("item:"): return {}
	if _art.has(object_id): return _art[object_id]
	_ensure(); _ensure_index()
	if object_id.begins_with(LEGACY_ART_ID):
		var files := legacy_art(object_id.substr(LEGACY_ART_ID.length()))
		if files.is_empty(): return {}
		var legacy_variants: Array = []
		for usage in ["icon", "map"]:
			if files.has(usage): legacy_variants.append(_variant(usage, usage, str(files[usage])))
		_art[object_id] = {"note": name_of(object_id.substr(LEGACY_ART_ID.length())) + " 物品缺图批次 items_20261110", "variants": legacy_variants}
		return _art[object_id]
	var key = object_id.substr(5)
	var e: Dictionary = _doc.get("items", {}).get(key, {})
	if e.is_empty(): return {}
	var variants: Array = []
	for usage in ["icon", "map", "codex"]:
		var path = str(e.get(usage, ""))
		# 表里没写图的（树种、材料等后来补的），按 icon/<编号>_<用途>.png 找一次
		if path == "" and usage != "codex" and FileAccess.file_exists(ITEMS_DIR + "icon/%s_%s.png" % [key, usage]): path = "assets/items/icon/%s_%s.png" % [key, usage]
		if path.begins_with("assets/items/"): variants.append(_variant(usage, usage, path.substr(13)))
		elif path != "" and FileAccess.file_exists("res://" + path): variants.append(_variant(usage, usage, path))
	# 物品按稳定出图编号匹配，避免同名条目借错母版。
	var master := str(_masters_by_key.get(key, ""))
	if not master.is_empty():
		variants.append(_variant("master", "master", master))
	if e.has("crop"):
		var stages = _index_by_item.get(str(e.name), []).filter(func(f): return f.kind == "crop_stages")
		stages.sort_custom(func(a, b): return int(a.n) < int(b.n))
		for i in mini(stages.size(), CROP_STAGES.size()):
			variants.append(_variant("map_" + CROP_STAGES[i], "map", str(stages[i].file), {"stage": CROP_STAGES[i]}))
	if e.cls in ["machine", "equipment", "chest"]:
		for f in _index_by_item.get(str(e.name), []):
			if f.kind == "machine" and str(f.use).begins_with("map_"):
				var state = str(f.use).substr(4)
				var extra = {} if state == "empty" else {"stage": state}
				variants.append(_variant("map_" + state, "map", str(f.file), extra))
			elif f.kind == "placed" and f.use == "map" and not variants.any(func(v): return v.usage == "map"):
				variants.append(_variant("map", "map", str(f.file)))
	var record = {"note": str(e.name) + " 新物品总表 items_v2", "variants": variants}
	_art[object_id] = record
	return record

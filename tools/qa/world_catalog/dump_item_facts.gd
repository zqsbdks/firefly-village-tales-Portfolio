extends SceneTree
## 全物品总览“物品”页要的、游戏运行时才算得出的物品资料（2026-11-15，用户要求总览把每样东西的全部信息都写上）。
## 不在总览脚本里另抄一遍规则，直接调游戏的读表模块算，写成一张表给 tools/qa/world_catalog/build_overview.py 读：
##   offers   商店货架：哪家店、价钱、哪几季卖、要先解锁什么（runtime/economy_rules.gd 的 _offer_seasons、_offer_unlocks）
##   shops    各店收哪些类别的东西（直接卖给店是出货价的一半）
##   made     按主料分的成品（果酱（草莓）这类）：主料、原成品、出货价（runtime/item_catalog.gd 的 _build_made）
##   meta     每样物品的运行时类别、出货价模式（standard 按品质 ×1/×1.25/×1.5/×2，fixed 不分品质）
##   foods    能吃的：回多少体力、生命（runtime/game_config.gd 的 foods）
##   dishes   料理：用什么厨具、吃了的增益（game_config.gd 的 DISHES）
##   insect_foods 能喂虫的：练哪项、几点经验、加几点亲密（game_config.gd 的 insect_foods）
##   gifts    送礼：每个村民自己的档位表、全村通用的档位表、哪些东西能送（runtime/villagers.gd）
##   museum   博物馆：每样东西进哪个展厅（runtime/museum.gd）
##   wishes   每个村民每个心愿实际要的、实际给的东西（几组候选取第一组全找得到的，runtime/item_names.gd 的 pick）
## 在项目根目录运行（规则表、物品表、上面几个脚本改过以后重跑；总览按 inputs 的 sha256 判断过期没有）：
##   Godot_console --headless --path . -s res://tools/qa/world_catalog/dump_item_facts.gd
const Config = preload("res://runtime/game_config.gd")
const Economy = preload("res://runtime/game_economy.gd")
const EconomyRules = preload("res://runtime/economy_rules.gd")
const Catalog = preload("res://runtime/item_catalog.gd")
const Villagers = preload("res://runtime/villagers.gd")
const Museum = preload("res://runtime/museum.gd")
const ItemNames = preload("res://runtime/item_names.gd")
const OUT := "res://tools/qa/world_catalog/item_facts.json"
const INPUTS := ["res://config/items_v2.json", "res://config/villagers.json", "res://config/game_rules.json", "res://config/balance.json",
	"res://config/story_rules.json", "res://runtime/game_config.gd", "res://runtime/economy_rules.gd", "res://runtime/game_economy.gd",
	"res://runtime/item_catalog.gd", "res://runtime/villagers.gd", "res://runtime/museum.gd", "res://runtime/codex_book.gd",
	"res://tools/qa/world_catalog/dump_item_facts.gd"]


func _initialize() -> void:
	var data := {}
	data["offers"] = Economy.offers()
	data["shops"] = EconomyRules.SHOPS
	var meta := {}
	var items: Dictionary = Economy.items()
	for id in items:
		var m: Dictionary = Economy.item_metadata(str(id))
		meta[id] = {"category": str(m.get("category", "")), "quality_price_mode": str(m.get("quality_price_mode", "standard")), "base_price": m.get("base_price", 0)}
	data["meta"] = meta
	# 按主料分的成品（“果酱（草莓）”这类，物品表里没有，读表时现算）：成品编号 → 主料、原成品、名字、出货价
	var made := {}
	var all_items: Dictionary = Catalog.items()
	for id in all_items:
		var e: Dictionary = all_items[id]
		if e.has("made_of"): made[id] = {"made_of": str(e.made_of), "product_of": str(e.product_of), "name": str(e.name), "price": int(e.get("price", 0))}
	data["made"] = made
	data["foods"] = Config.foods()
	var dishes := {}
	for row in Config.DISHES:
		dishes[str(row[0])] = {"cookware": str(row[2]), "energy": int(row[3]), "buff": row[4], "basic": bool(row[5])}
	data["dishes"] = dishes
	data["insect_foods"] = Config.insect_foods()
	var people := {}
	for id in Villagers.ids():
		people[str(id)] = {"name": Villagers.name_of(str(id)), "map": Villagers.gift_map(str(id))}
	var giftable := []
	for id in items:
		if Villagers.giftable(str(id)): giftable.append(str(id))
	data["gifts"] = {"people": people, "universal": Villagers.universal_gifts(), "giftable": giftable}
	# 心愿实际要什么、给什么：表里写几组候选，游戏取第一组全找得到的（runtime/item_names.gd 的 pick）
	var wishes := {}
	for id in Villagers.ids():
		var ws: Dictionary = Villagers.person(str(id)).get("wishes", {})
		var rows := {}
		for star in ws:
			rows[str(star)] = {"needs": ItemNames.pick(ws[star].get("needs", [])), "reward": ItemNames.pick(ws[star].get("reward", {}).get("items", []))}
		wishes[str(id)] = rows
	data["wishes"] = wishes
	var fish := []
	var insects := []
	for k in Catalog.doc().items:
		var e: Dictionary = Catalog.doc().items[k]
		if e.get("cls") == "fish": fish.append(Catalog.rid(str(k)))
		if e.get("cls") == "insect": insects.append(Catalog.rid(str(k)))
	var halls := {}
	for h in Museum.HALLS: halls[str(h[0])] = str(h[1])
	data["museum"] = {"halls": halls, "index": Museum.index(fish, insects)}
	data["generated"] = Time.get_datetime_string_from_system(false, true)
	var sums := {}
	for p in INPUTS: sums[p.trim_prefix("res://")] = FileAccess.get_sha256(p)
	data["inputs"] = sums
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t", true))
	f.close()
	print("物品运行时资料写好：%s（商品 %d 条，能吃 %d 样，料理 %d 道，能喂虫 %d 样，村民 %d 人，能送礼 %d 样，博物馆收 %d 样）" % [
		OUT, data.offers.size(), data.foods.size(), dishes.size(), data.insect_foods.size(), people.size(), giftable.size(), data.museum.index.size()])
	quit(0)

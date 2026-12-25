extends SceneTree
## 物品来源静态分析（整年自动试玩的配套）：推导在 item_reach.gd（2026-11-13 挪出去给测试共用），这里只跑一遍写结果。
## 用法：godot --headless --path . --script res://tools/qa/year_bot/source_check.gd -- --out <目录>
## 输出 <目录>/物品来源.json：{rid: {name, cls, level: "常规"|"难"|"无"|"不算", via, blocked:[推不出来的路]}}，和玩家看的来源表 <目录>/物品来源.md。
const ItemReach = preload("res://tools/qa/year_bot/item_reach.gd")
const Catalog = preload("res://runtime/item_catalog.gd")


func _initialize() -> void:
	var out_dir := ""
	var md_path := ""
	var argv := OS.get_cmdline_user_args()
	for i in argv.size():
		if argv[i] == "--out" and i + 1 < argv.size(): out_dir = argv[i + 1]
		if argv[i] == "--md" and i + 1 < argv.size(): md_path = argv[i + 1]
	var r = ItemReach.new()
	r.run(false)
	var normal: Dictionary = r.reach.duplicate()
	r.run(true)
	var reach: Dictionary = r.reach
	var producers: Dictionary = r.producers
	var NOT_ITEMS: Dictionary = ItemReach.NOT_ITEMS
	var result := {}
	var counts := {"常规": 0, "难": 0, "无": 0, "不算": 0}
	for id in Catalog.items():
		var e: Dictionary = Catalog.item(id)
		var level := "不算" if NOT_ITEMS.has(id) else "常规" if normal.has(id) else "难" if reach.has(id) else "无"
		counts[level] += 1
		var via := str(NOT_ITEMS.get(id, normal.get(id, reach.get(id, ""))))
		result[id] = {"name": str(e.get("name", "")), "cls": str(e.get("cls", "")), "level": level, "via": via,
			"blocked": producers.get(id, []).filter(func(h): return h != via)}
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var f := FileAccess.open(out_dir.path_join("物品来源.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(result, " ", false))
		f.close()
	if md_path != "": write_md(md_path, result)
	print("物品 %d 件：常规来源 %d 件，只有难来源 %d 件，推不出来源 %d 件，不算物品 %d 件" % [result.size(), counts["常规"], counts["难"], counts["无"], counts["不算"]])
	quit(0)


## 玩家看得懂的来源表（2026-11-13 主管要，交玩家体验会话做引导参考）：按类别分组，物品名 → 从哪来；
## 按主料分的加工品（腌菜（芜菁）这类）每种成品合成一行，变异作物合成一行；“难”的写明要什么。
const CLS_NAMES := {"seed": "种子", "sapling": "果树苗", "tree_seed": "树种子", "veg": "蔬菜", "fruitveg": "瓜果", "grain": "谷物", "flower": "花",
	"fruit": "水果", "forage": "野外采集", "fish": "鱼", "junk": "钓到的杂物", "bait": "鱼饵、浮漂、竿饰", "mineral": "矿物", "gem": "宝石",
	"ore": "矿石", "ingot": "锭", "material": "材料", "relic": "古物、化石", "artisan": "加工品", "processed": "加工材料", "food": "料理",
	"seasoning": "调料", "recipe": "食谱", "consumable": "消耗品", "product": "牲畜产物", "feed": "饲料", "insect_food": "虫食", "fertilizer": "肥料",
	"machine": "机器", "equipment": "设备", "chest": "箱子", "tool": "工具", "furniture": "家具", "decor": "装饰", "wallpaper": "墙纸",
	"floor": "地板", "path": "小路", "accessory": "饰品", "pet_item": "宠物用品", "legacy": "其他"}
func write_md(path: String, result: Dictionary) -> void:
	var groups := {}
	var made := {}  # 原成品 → 按主料分了几种
	var mutants := []
	for id in result:
		var row: Dictionary = result[id]
		if row.level == "不算": continue
		var it: Dictionary = Catalog.item(id)
		if it.has("made_of"):
			var base := str(it.get("product_of", ""))
			made[base] = int(made.get(base, 0)) + 1
			continue
		if str(id).begins_with("mutant_"):
			mutants.append(str(row.name))
			continue
		var g := str(CLS_NAMES.get(str(row.cls), "其他"))
		if not groups.has(g): groups[g] = []
		var how := str(row.via)
		# 再列一条别的能走的路（推不出来的那些带“：缺…”，不列），心愿谢礼这类一次性的后面再给一条常规路
		var alts: Array = row.blocked.filter(func(h): return not str(h).contains("：") and str(h) != how)
		alts.sort_custom(func(a, b): return int(str(a).begins_with("心愿")) * 2 + int(str(a).contains("变异")) < int(str(b).begins_with("心愿")) * 2 + int(str(b).contains("变异")))
		if not alts.is_empty(): how += "；也可以：" + str(alts[0])
		if row.level == "难": how += "（较难：要先达到条件）"
		elif row.level == "无": how = "暂时拿不到"
		groups[g].append([str(row.name), how, str(id)])
	var lines := ["# 物品来源一览", "",
		"由 `tools/qa/year_bot/source_check.gd -- --md <本文件>` 生成（推导在 `tools/qa/year_bot/item_reach.gd`），游戏里每件物品从哪里拿到。改了来源重新生成。",
		"同一件东西有好几条路时只写最先推出来的一条；按主料分的加工品、变异作物各合成一行。", ""]
	var order := []
	for v in CLS_NAMES.values():
		if not order.has(v): order.append(v)
	if not order.has("其他"): order.append("其他")
	for g in order:
		if not groups.has(g): continue
		var rows: Array = groups[g]
		rows.sort_custom(func(a, b): return str(a[0]) < str(b[0]))
		lines += ["## %s（%d 件）" % [g, rows.size()], "", "| 物品 | 从哪来 |", "| --- | --- |"]
		for r in rows:
			var name := str(r[0])
			if made.has(str(r[2])): name += "（另有按主料分的 %d 种，主料换成对应的就行）" % int(made[str(r[2])])
			lines.append("| %s | %s |" % [name, str(r[1]).replace("|", "／")])
		lines.append("")
	mutants.sort()
	lines += ["## 变异作物（%d 种）" % mutants.size(), "", "种对应的作物，收获时有 1% 机会长成变异的（施油渣饼 10%）：" + "、".join(mutants) + "。", ""]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("
".join(lines) + "
")
	f.close()

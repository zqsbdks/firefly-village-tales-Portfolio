extends "res://tests/clear_farm/test_clear_farm_cooking.gd"
## 系统检查探针（2026-11-15 全面检查·系统）：开新档用会话的正常命令实际操作，逐条对照设定和规则表，打印
##   【查】做了什么、看到什么        【问题】和设定不符或明显不合理的地方
## 不改游戏代码和数据；存档写到 user://qa_system_probe_<进程号>/。辅助函数沿用会话测试（摆位置、补材料是测试夹具，单独标明）。
## 运行：Godot_console --headless --path . -s res://tools/qa/system_audit/system_probe.gd -- [段名,段名]
const Clock = preload("res://core/world_clock.gd")
const Economy = preload("res://runtime/game_economy.gd")

var issues := 0
var only: Array = []

func say(t: String) -> void: print("【查】" + t)
func bad(t: String) -> void:
	issues += 1
	print("【问题】" + t)

func short(v) -> String:
	var t := str(v)
	return t.substr(0, 300)

func slots_of(s) -> Array: return s.ledger.resource_snapshot().slots
func nm(id: String) -> String:
	var m: Dictionary = Economy.item_metadata(id)
	return str(m.get("name", id)) if m is Dictionary else id

func t_opening() -> void:
	old_start_kit = false
	roomy_bag = false
	var s = new_session()
	var v: Dictionary = s.view()
	say("view 字段：" + ", ".join(v.keys().slice(0, 200)))
	say("开局：第%s天 %s 分 季节=%s 天气=%s 钱=%s 体力=%s/%s 生命=%s 背包级=%s" % [v.get("day"), v.get("minute"), v.get("season", "?"), v.get("weather", "?"), v.get("money"), v.get("stamina"), v.get("max_stamina", v.get("stamina_max", "?")), v.get("health", "?"), v.get("backpack", "?")])
	var names := []
	for e in slots_of(s): names.append("%s×%d" % [nm(str(e.id)), int(e.quantity)])
	say("开局背包（%d 格有东西）：%s" % [names.size(), "，".join(names)])
	if int(v.get("max_stamina", v.get("stamina_max", 0))) != 300: bad("开局体力上限不是 300（档案 §1）：" + str(v.get("max_stamina", v.get("stamina_max"))))
	if int(v.get("minute", 0)) != 360: bad("开局时间不是 6:00")
	old_start_kit = true
	roomy_bag = true

## 凌晨两点没睡：档案 §1 扣 100G、第二天一半体力、丢 1～3 件随身物品（工具不掉）。
func t_passout() -> void:
	var s = new_session()
	ingredients(s, {"turnip_seed": 10, "wood": 30, "stone": 20}, 1000)
	at(s, legal_tile())
	var money0 := int(s.view().money)
	var count0 := 0
	for e in slots_of(s): count0 += int(e.quantity)
	var guard := 0
	while int(s.view().day) == 1 and guard < 2000:
		s.advance_time(10.0, false)
		guard += 1
	var v: Dictionary = s.view()
	var count1 := 0
	for e in slots_of(s): count1 += int(e.quantity)
	say("凌晨两点在农场没睡：第%d天 钱 %d→%d 体力 %s/%s 物品件数 %d→%d 位置 %s" % [int(v.day), money0, int(v.money), v.stamina, v.max_stamina, count0, count1, str(s.player_position)])
	if money0 - int(v.money) != 100: bad("累倒扣钱 %d，档案 §1 写扣 100G" % (money0 - int(v.money)))
	if absf(float(v.stamina) - float(v.max_stamina) / 2.0) > 1.0: bad("累倒第二天体力 %s/%s，档案 §1 写只有一半" % [v.stamina, v.max_stamina])
	var lost := count0 - count1
	if lost < 1 or lost > 3: bad("累倒丢了 %d 件，档案 §1 写 1～3 件" % lost)

func legal_tile() -> Vector2i:
	for y in range(14, 60):
		for x in range(40, 90):
			var t := Vector2i(x, y)
			if Map.cultivable(t) and Map.obstacle_at(t) == "" : return t
	return Vector2i(60, 20)

## 工具每下耗体力：档案 §1 锄头/斧头/镐子/钓竿 2，水壶/捕虫网 1；总表 tool_stamina。
func t_tool_stamina() -> void:
	var s = new_session()
	var tile := legal_tile()
	var id := at(s, tile)
	var st := func(): return float(s.view().stamina)
	var a: float = st.call(); run(s, "till", {"plot_id": id}); var b: float = st.call()
	say("锄地耗体力 %.1f" % (a - b))
	if absf(a - b - 2.0) > 0.01: bad("锄地耗 %.1f 体力，档案写 2" % (a - b))
	a = st.call(); run(s, "water", {"plot_id": id}); b = st.call()
	say("浇水耗体力 %.1f" % (a - b))
	if absf(a - b - 1.0) > 0.01: bad("浇水耗 %.1f 体力，档案写 1" % (a - b))
	a = st.call(); run(s, "restore_soil", {"plot_id": id}); b = st.call()
	say("镐子敲回耕地耗体力 %.1f" % (a - b))
	# 打地上的东西：每种开局障碍各打一下
	var objs: Dictionary = Map.objects()
	var tried := {}
	for t in objs:
		var kind := str(objs[t].kind)
		if tried.has(kind): continue
		var p := beside(s, t)
		if p.x < 0: continue
		s._area = "farm"; s.set_player_position(p)
		for tool in ["tool_05_1", "axe", "pickaxe", "hoe"]:
			var before := float(s.view().stamina)
			var r: Dictionary = s.command("clear_obstacle", {"plot_id": Map.plot_id(t), "tool_id": tool})
			if r.get("ok", false):
				tried[kind] = "%s 用 %s 打一下耗 %.1f 体力" % [kind, tool, before - float(s.view().stamina)]
				break
			elif not tried.has(kind + "|err"):
				tried[kind + "|err"] = "%s 用 %s：%s" % [kind, tool, str(r.get("error", ""))]
	for k in tried: say(str(tried[k]))

## 吃东西：料理回体力 = 表里 energy ×3（档案 §1 用户 11-13 定）。
func t_eat() -> void:
	var s = new_session()
	var foods: Dictionary = Config.foods()
	var picks := []
	for id in foods:
		if picks.size() >= 6: break
		if float(foods[id].stamina) > 0: picks.append(id)
	var stock := {}
	for id in picks: stock[id] = 1
	ingredients(s, stock, 1000)
	var tile := legal_tile()
	var id_plot := at(s, tile)
	for i in 60:
		s.command("till", {"plot_id": id_plot}); s.command("restore_soil", {"plot_id": id_plot})
	for id in picks:
		var a := float(s.view().stamina)
		var r: Dictionary = s.command("eat", {"item_id": id, "quality": 0})
		var b := float(s.view().stamina)
		var e := float(Economy.item_metadata(id).get("energy", -1)) if Economy.item_metadata(id) is Dictionary else -1.0
		say("吃 %s（%s）：体力 %.0f→%.0f（+%.0f），配置 stamina=%s，物品表 energy=%s，结果 %s" % [nm(id), id, a, b, b - a, foods[id].stamina, e, str(r.get("error", "ok"))])

## 换季：春天种的作物到夏天第一天枯萎（档案 §3）。
func t_season() -> void:
	var s = new_session()
	ingredients(s, {"turnip_seed": 5}, 1000)
	for d in 26:
		home(s); run(s, "sleep")
	var tile := legal_tile()
	var id := at(s, tile)
	run(s, "till", {"plot_id": id}); run(s, "sow", {"plot_id": id, "crop_id": "turnip"}); run(s, "water", {"plot_id": id})
	say("第 %d 天（%s）种下萝卜" % [int(s.view().day), s.view().season])
	for d in 2:
		home(s); run(s, "sleep")
	var p := plot(s, id)
	say("第 %d 天（%s）那格：%s" % [int(s.view().day), s.view().season, short(p)])
	if str(p.get("crop", "")) == "turnip" and not str(p).contains("wither"): bad("春天的萝卜进了夏天没枯萎：" + short(p))

## 店：营业时间里店主不在（keeper_away），玩家白跑一趟；数两周每 30 分钟一次。
func t_keepers() -> void:
	var s = new_session()
	var away := {}
	var open_n := {}
	for d in 14:
		home(s)
		var guard := 0
		while int(s.view().minute) < 1380 and guard < 400:
			var minute := int(s.view().minute)
			for m in s.view().merchants:
				var sid := str(m.id)
				if bool(m.get("keeper_away", false)):
					if not away.has(sid): away[sid] = {}
					var dk := "第%d天%s" % [int(s.view().day), str(s.view().weekday_name)]
					if not away[sid].has(dk): away[sid][dk] = []
					away[sid][dk].append("%02d:%02d" % [minute / 60, minute % 60])
				if bool(m.get("open", false)): open_n[sid] = int(open_n.get(sid, 0)) + 1
			s.advance_time(45.0, false)
			guard += 1
		run(s, "sleep")
	for sid in away:
		var parts := []
		for dk in away[sid]: parts.append("%s %s～%s（%d 次）" % [dk, away[sid][dk][0], away[sid][dk][-1], away[sid][dk].size()])
		bad("营业时间里店主不在：%s：%s" % [sid, "；".join(parts)])
	say("两周里各店“开着”的取样次数：%s" % str(open_n))

## 店里卖半价、出货全价（档案 §10）。
func t_sell_price() -> void:
	var s = new_session()
	ingredients(s, {"turnip": 5, "wood": 5}, 1000)
	for pair in [["mira_grocery", "turnip"], ["azhu_workshop", "wood"]]:
		var q: Dictionary = s.quote_trade("sell", {"shop_id": pair[0], "item_id": pair[1], "quality": 0, "quantity": 1})
		var p: Dictionary = Economy.quote_price(pair[1], 0, 1)
		say("%s 在 %s 卖单价 %s，出货单价 %s" % [nm(pair[1]), pair[0], str(q.get("unit_price", q.get("error"))), str(p.get("shipping_unit"))])

## 存档→读档→对比（第 1 天干了些活之后、睡过一觉之后、跨季之后）。
func t_save_roundtrip() -> void:
	var s = new_session()
	var tile := legal_tile()
	var id := at(s, tile)
	run(s, "till", {"plot_id": id}); run(s, "sow", {"plot_id": id, "crop_id": "turnip"}); run(s, "water", {"plot_id": id})
	for round in 3:
		var path := temp_root + "/rt_%d.json" % round
		var r: Dictionary = s.save_game(path)
		var t = new_session()
		var l: Dictionary = t.load_game(path)
		var same: bool = l.get("ok", false) and Inventory._canonical(JSON.parse_string(t.ledger.to_json())) == Inventory._canonical(JSON.parse_string(s.ledger.to_json()))
		say("第 %d 天存档读档：存 %s 读 %s 账本一致 %s 位置 %s→%s 地图 %s→%s" % [int(s.view().day), r.get("ok"), l.get("ok"), same, s.player_position, t.player_position, s._area, t._area])
		if not same: bad("第 %d 天存读档后账本不一致" % int(s.view().day))
		if s._area != t._area or s.player_position.distance_to(t.player_position) > 1: bad("存读档后位置/地图变了")
		for d in (1 if round == 0 else 28):
			home(s); run(s, "sleep")

## 抛竿耗体力：档案 §1 钓竿 2 点。
func t_rod() -> void:
	var s = new_session()
	s.set_player_position(water_position())
	var a := float(s.view().stamina)
	var r: Dictionary = s.command("fish_start", {"site_id": "pond", "bait": false})
	var b := float(s.view().stamina)
	say("抛竿：%s，体力 %.1f→%.1f" % [str(r.get("error", "ok")), a, b])
	if r.get("ok", false) and absf(a - b - 2.0) > 0.01: bad("抛一竿耗 %.1f 体力，档案 §1 写钓竿 2 点" % (a - b))
	if r.get("ok", false): s.command("activity_discard", {"session_id": r.session_id})

## 截图里铁匠铺周一中午显示“已打烊”：同一时刻看各店的 open / keeper_away / 其余字段。
func t_shop_now() -> void:
	var s = new_session()
	s.advance_time(600.0, false)
	say("现在 第%d天 %s %02d:%02d" % [int(s.view().day), str(s.view().weekday_name), int(s.view().minute) / 60, int(s.view().minute) % 60])
	for m in s.view().merchants:
		var keep := {}
		for k in m:
			if k != "offers": keep[k] = m[k]
		say("%s：%s" % [m.id, short(keep)])

func _init_args() -> void:
	var raw := OS.get_cmdline_user_args()
	if raw.size() > 0: only = str(raw[0]).split(",")

func want(n: String) -> bool: return only.is_empty() or n in only

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	_init_args()
	if want("opening"): t_opening()
	if want("passout"): t_passout()
	if want("stamina"): t_tool_stamina()
	if want("eat"): t_eat()
	if want("season"): t_season()
	if want("keepers"): t_keepers()
	if want("sell"): t_sell_price()
	if want("save"): t_save_roundtrip()
	if want("rod"): t_rod()
	if want("shopnow"): t_shop_now()
	print("系统探针：%d 个检查失败的断言（测试夹具），%d 条问题" % [failures, issues])
	quit(0)

extends SceneTree
## 村民热闹度检查（2026-11-12，村民生活改造）：按 config/villagers.json 的日程，把第一年 112 天（去掉节日）
## 每 20 分钟数一遍 56 人在哪，统计：
##   一、各时段屋外人数（春夏秋／冬 × 晴雾／大风／雨雪 × 工作日／休息日），6:00 到第二天 2:00；
##   二、各地点人次（白天 9:00～17:00、傍晚 17:00～19:00、晚上 19:00～23:00、深夜 23:00～2:00）；
##   三、每人醒着时在家干站着（日程是“在家”、没别的事）的平均小时数，工作日、休息日分开；休息日一整天没出门的天数；
##   四、硬规矩（用户 2026-11-12 定）：最早 6:00 出门、最晚 2:00 到家——一天的行程从 6:00 算起，6:00 时人要在自己家
##       （不能一开始就站在干活的地方），25:30 以后不能在屋外；孩子 20:00 后不在外面；每人睡觉时间前到家（只报告）。
## “屋外”= 不在 room_* 屋里（走在路上也算屋外）。只算单身行程（交往、婚后另有规则）。
## 运行：Godot_console --headless --path . --script res://tools/qa/village_life/village_life_check.gd
##       环境变量 LIFE_DAYS=天数（默认 112）、LIFE_STEP=取样间隔分钟（默认 20）、LIFE_PEOPLE=1 时列每人明细。
## 退出码：硬规矩有违反为 1，否则 0（热闹度目标不达标只报告，不算失败）。
const Village = preload("res://runtime/villagers.gd")
const Clock = preload("res://core/world_clock.gd")

const KIDS := ["npc.matsubara_yota", "npc.kashiwagi_rin", "npc.hamano_nagi", "npc.nomura_momo"]
const BANDS := [[360, 540, "6-9"], [540, 720, "9-12"], [720, 1020, "12-17"], [1020, 1140, "17-19"], [1140, 1260, "19-21"],
	[1260, 1380, "21-23"], [1380, 1440, "23-24"], [1440, 1560, "0-2"]]
const PLACE_BANDS := [[540, 1020, "白天"], [1020, 1140, "傍晚"], [1140, 1380, "晚上"], [1380, 1560, "深夜"]]


func _init() -> void:
	var clock = Clock.new()
	var v = Village.new()
	var r: Dictionary = v.configure()
	if not r.ok:
		print("配置失败 ", r)
		quit(2)
		return
	var days := int(OS.get_environment("LIFE_DAYS")) if OS.get_environment("LIFE_DAYS") != "" else 112
	var step := int(OS.get_environment("LIFE_STEP")) if OS.get_environment("LIFE_STEP") != "" else 20
	var ids: Array = Village.ids()
	var out_sum := {}      # 组|时段 -> 屋外人数和
	var out_n := {}        # 组|时段 -> 取样数
	var place_sum := {}    # 段 -> {地点: 人次}
	var place_days := {}   # 段 -> 天数
	var idle := {}         # id -> [工作日在家闲着分钟, 工作日天数, 休息日分钟, 休息日天数, 休息日没出门天数]
	var hard: Array = []
	var late: Array = []
	for id in ids: idle[id] = [0.0, 0, 0.0, 0, 0]
	for day in range(1, days + 1):
		var season: String = Clock.SEASONS[((day - 1) / 28) % 4]
		var fest := Village.festival_on(season, (day - 1) % 28 + 1)
		if fest != "": continue
		var weather: String = clock._weather_for(day)
		var wd := (day - 1) % 7
		var wk := "晴雾" if weather in ["sun", "fog"] else ("大风" if weather == "wind" else "雨雪")
		var sk := "冬" if season == "winter" else "春夏秋"
		var c: Dictionary = v._ctx({"day": day, "minute": 600, "season": season, "weather": weather, "festival": "", "rel": {}})
		for pb in PLACE_BANDS: place_days[pb[2]] = int(place_days.get(pb[2], 0)) + 1
		for id in ids:
			var p: Dictionary = Village.person(id)
			var rest_day := false
			for x in p.get("rest", []):
				if int(x) == wd: rest_day = true
			var wake := int(p.get("wake", 360))
			var sleep := int(p.get("sleep", 1320))
			var home_idle := 0.0
			var went_out := false
			var last_out := -1
			var legs: Array = v._plan(id, c)
			if not legs.is_empty() and not v._in_own_house(id, str(legs[0].place)):
				hard.append("%s 第%d天 6:00 不在家，一开始就在 %s（%s）" % [Village.name_of(id), day, str(legs[0].place), str(legs[0].act)])
			elif legs.size() > 1 and float(legs[1].dep) < 360.0:
				hard.append("%s 第%d天 %d 分就出门" % [Village.name_of(id), day, int(legs[1].dep)])
			for t in range(360, 1560, step):
				var at: Dictionary = v._locate(id, c, float(t))
				var area := str(at.area)
				var outside := area != "" and area != "home" and not area.begins_with("room_")
				if outside:
					went_out = true
					last_out = t
					if t >= 1530:
						hard.append("%s 第%d天 %02d:%02d 在屋外（%s %s）" % [Village.name_of(id), day, t / 60, t % 60, area, str(at.act)])
					if id in KIDS and t >= 1200:
						hard.append("%s（孩子）第%d天 %02d:%02d 还在外面（%s）" % [Village.name_of(id), day, t / 60, t % 60, str(at.act)])
				if t >= wake and t < sleep and not at.get("walking", false) and str(at.act) == "在家":
					home_idle += step
				if t >= 360:
					for b in BANDS:
						if t >= int(b[0]) and t < int(b[1]):
							var key := "%s|%s|%s|%s" % [sk, wk, "休息日" if rest_day else "工作日", b[2]]
							out_sum[key] = float(out_sum.get(key, 0.0)) + (1.0 if outside else 0.0)
							out_n[key] = int(out_n.get(key, 0)) + 1
					for pb in PLACE_BANDS:
						if t >= int(pb[0]) and t < int(pb[1]) and (outside or str(at.area).begins_with("room_")):
							var label := "（路上）" if at.get("walking", false) else str(at.place)
							if _at_own_home(id, label): continue
							if not place_sum.has(pb[2]): place_sum[pb[2]] = {}
							place_sum[pb[2]][label] = float(place_sum[pb[2]].get(label, 0.0)) + step / 60.0
			if last_out >= sleep:
				late.append("%s 第%d天 %02d:%02d 还在外面，睡觉时间 %02d:%02d" % [Village.name_of(id), day, last_out / 60, last_out % 60, sleep / 60, sleep % 60])
			var row: Array = idle[id]
			if rest_day:
				row[2] += home_idle
				row[3] += 1
				if not went_out and weather in ["sun", "fog"]: row[4] += 1
			else:
				row[0] += home_idle
				row[1] += 1
	_report_outside(out_sum, out_n)
	_report_places(place_sum, place_days)
	_report_idle(ids, idle)
	print("\n== 四、硬规矩")
	print("6:00 不在家、25:30 后在屋外、孩子 20:00 后在外：%d 次" % hard.size())
	for line in _top(hard, 30): print("  " + line)
	print("过了睡觉时间还在外面：%d 次" % late.size())
	for line in _top(late, 30): print("  " + line)
	quit(1 if not hard.is_empty() else 0)


func _at_own_home(id: String, place: String) -> bool:
	var p: Dictionary = Village.person(id)
	var room := str(p.get("home", "")).get_slice("/", 0).trim_suffix("_2f")
	return room != "" and place.get_slice("/", 0).trim_suffix("_2f") == room


func _top(lines: Array, n: int) -> Array:
	# 同一类只列前几条：按“人名 + 内容去掉日子”归并计数
	var seen := {}
	var out := []
	for line in lines:
		var k := str(line).get_slice(" ", 0)
		seen[k] = int(seen.get(k, 0)) + 1
		if int(seen[k]) <= 2 and out.size() < n: out.append(line)
	for k in seen:
		if int(seen[k]) > 2: out.append("%s 共 %d 次" % [k, int(seen[k])])
	return out


func _report_outside(sum: Dictionary, n: Dictionary) -> void:
	print("== 一、各时段屋外平均人数（56 人；去掉节日日）")
	var head := "%-18s" % "分组"
	for b in BANDS: head += "%7s" % b[2]
	print(head)
	var groups := {}
	for key in n: groups[str(key).rsplit("|", true, 1)[0]] = true
	var keys := groups.keys()
	keys.sort()
	for g in keys:
		var line := "%-18s" % g
		for b in BANDS:
			var k := "%s|%s" % [g, b[2]]
			line += "%7.1f" % (float(sum.get(k, 0.0)) / maxf(1.0, float(n.get(k, 1))) * Village.ids().size())
		print(line)


func _report_places(sum: Dictionary, days: Dictionary) -> void:
	print("\n== 二、各地点每天平均人·小时（不算自己家；屋里的店、别人家也算）")
	for pb in PLACE_BANDS:
		var b: String = pb[2]
		var rows: Array = []
		for place in sum.get(b, {}):
			rows.append([float(sum[b][place]) / maxf(1.0, float(days.get(b, 1))), place])
		rows.sort_custom(func(a, c): return a[0] > c[0])
		var line := "%s：" % b
		for i in mini(14, rows.size()):
			line += "%s %.1f；" % [rows[i][1], rows[i][0]]
		print(line)


func _report_idle(ids: Array, idle: Dictionary) -> void:
	print("\n== 三、醒着时在家干站着（日程只是“在家”）的平均小时数")
	var work_total := 0.0
	var rest_total := 0.0
	var rows: Array = []
	for id in ids:
		var row: Array = idle[id]
		var w := float(row[0]) / 60.0 / maxf(1.0, float(row[1]))
		var r := float(row[2]) / 60.0 / maxf(1.0, float(row[3]))
		work_total += w
		rest_total += r
		rows.append([w + r, Village.name_of(id), w, r, int(row[3]), int(row[4])])
	print("全体平均：工作日 %.1f 小时，休息日 %.1f 小时" % [work_total / ids.size(), rest_total / ids.size()])
	rows.sort_custom(func(a, c): return a[0] > c[0])
	if OS.get_environment("LIFE_PEOPLE") == "1":
		for row in rows: print("  %s 工作日 %.1f 休息日 %.1f（休息日 %d 天，其中晴雾天一步没出门 %d 天）" % [row[1], row[2], row[3], row[4], row[5]])
	else:
		var line := "最多的十人："
		for i in mini(10, rows.size()): line += "%s 工作日 %.1f／休息日 %.1f；" % [rows[i][1], rows[i][2], rows[i][3]]
		print(line)
	var stay := 0
	for row in rows:
		if int(row[4]) > 0 and float(row[5]) / float(row[4]) > 0.5: stay += 1
	print("晴雾天的休息日多半一步不出门的人数：%d" % stay)

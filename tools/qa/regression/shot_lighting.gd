extends "res://tools/qa/regression/reg_base.gd"
## 光照（用户 11-20 反映“农场变黄昏”）：新档第 1 天、游戏时钟照常走，6:30 早、12:00 白天、17:30 傍晚、19:00 天黑、22:00 夜，
## 每个时刻拍 农场（下车后的家门口）、商店街、自己家里 三张，同一机位。记地图色调（farm.tint）、画面平均色、开着的全屏遮罩。
## 自动检查：①晴天 6:30、12:00 农场和商店街的色调亮度 ≥0.95、红减蓝 ≤0.05（不偏黄昏）；②白天农场没有盖着全屏半透明遮罩；
## ③农场 12:00 ≥ 17:30 ≥ 19:00 ≥ 22:00 逐步变暗，22:00 亮度 ≤0.6；④17:30 有暖色（红减蓝 ≥0.05）；⑤家里 12:00 亮度 ≥0.9、22:00 比中午暗。
const Map := preload("res://runtime/clear_farm_map.gd")
const TIMES := [[390, "0630早"], [720, "1200白天"], [1050, "1730傍晚"], [1140, "1900天黑"], [1320, "2200夜"]]
var spots := {}
var tints := {}


func _minute() -> int:
	return int(farm.session.view().get("minute", 360))


func _main() -> void:
	print("REG 开新档 ", await new_farm("lighting"))
	clean = true  # 界面层、提示页藏起来，只比地图画面
	spots = {"农场": ["farm", Map.SPAWN], "商店街": ["shop_street", Vector2(50.5, 40.5) * 16.0], "家里": ["home", Vector2(4 * 16 + 8, 3 * 16 + 8)]}
	var weather := str(farm.session.view().get("weather", ""))
	logline("地点,时刻,天气,色调,色调亮度,画面平均色,画面亮度,全屏遮罩")
	for t in TIMES:
		var need: int = t[0] - _minute()
		if need > 0: farm.session.advance_time(float(need), false)
		for name in ["农场", "商店街", "家里"]:
			var s: Array = spots[name]
			goto_area(s[0], s[1])
			farm.view_zoom = farm._user_zoom()
			farm._update_camera()
			await wait(0.6)
			var img := await grab()
			save(img, "光照_%s_%s" % [name, t[1]])
			var c: Color = farm.tint.color if farm.tint != null else Color.WHITE
			var m := mean_color(img)
			var ov := overlays()
			tints["%s_%s" % [name, t[1]]] = c
			logline("%s,%s,%s,%s,%.3f,%s,%.3f,%s" % [name, t[1], weather, c.to_html(false), lum(c), m.to_html(false), lum(m), " | ".join(ov)])
			if name == "农场" and t[0] == 720:
				check("农场变黄昏", ov.is_empty(), "白天农场没有盖全屏半透明遮罩", ov)
	var sunny := weather in ["sun", "sunny", "clear", ""]
	for key in ["农场_0630早", "农场_1200白天", "商店街_0630早", "商店街_1200白天"]:
		var c: Color = tints[key]
		var ok := lum(c) >= 0.95 and c.r - c.b <= 0.05
		if not sunny: ok = lum(c) >= 0.8
		check("农场变黄昏", ok, "%s 色调 %s 亮度 %.2f、红减蓝 %.2f（天气 %s；晴天要 ≥0.95 且 ≤0.05）" % [key, c.to_html(false), lum(c), c.r - c.b, weather], c.to_html(false))
	var seq := ["农场_1200白天", "农场_1730傍晚", "农场_1900天黑", "农场_2200夜"]
	var ls := seq.map(func(k): return snappedf(lum(tints[k]), 0.001))
	var mono := true
	for i in range(1, ls.size()): mono = mono and ls[i] <= ls[i - 1] + 0.01
	check("昼夜", mono and ls[-1] <= 0.6, "农场 12:00→17:30→19:00→22:00 逐步变暗，夜里 ≤0.6", ls)
	var dusk: Color = tints["农场_1730傍晚"]
	check("昼夜", dusk.r - dusk.b >= 0.05, "17:30 傍晚有暖色（红减蓝 %.2f ≥0.05）" % (dusk.r - dusk.b), dusk.to_html(false))
	var hd: Color = tints["家里_1200白天"]
	var hn: Color = tints["家里_2200夜"]
	check("室内光照", lum(hd) >= 0.9 and lum(hn) < lum(hd), "家里中午亮度 %.2f ≥0.9，夜里 %.2f 比中午暗" % [lum(hd), lum(hn)], [snappedf(lum(hd), 0.001), snappedf(lum(hn), 0.001)])

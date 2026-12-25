extends "res://tools/qa/regression/reg_base.gd"
## 开场到站＋第 1 天早上交回操作（用户 11-19、11-20：人物忽大忽小、农场变黄昏、风车）：
## 开新档 → 终点站（小巴、萤火虫、村长）→ 樱坂 → 农场门口（交信、交本子、扉页）→ 第一晚进屋上床 → 第 1 天早上醒来交回操作，再站 6 秒。
## 对白框每页停 3.2 秒按“继续”（同 tools/qa/opening_village/record.gd）。每 3 秒、每换一张图各存一帧；交回后 0.5、2、5 秒各存一帧。
## 每 0.5 秒记：在哪张图、演出色调遮罩、地图色调、镜头倍率、主角在画面上的放大倍数（镜头倍率×主角节点缩放）。
## 自动检查：①先到终点站；②农场门口那段演出色调遮罩不透明度 ≤0.05（不盖傍晚）；③交回后 5 秒里镜头倍率不跳（最大/最小 ≤1.02）、
## 等于玩家设置的倍率；④交回前最后一张亮着的画面（第一晚屋里，黑屏里缩放玩家看不到，不算）和交回后主角在画面上的大小比 0.9～1.1；⑤交回后没有全屏遮罩。
var ov
var shown_at := -1.0
var page_key := ""
var last_area := ""
var last_shot := -99.0
var shot_no := 0


func tick() -> void:
	_drive()
	await super.tick()


## 下方对话框：每一页停 3.2 秒按一次“继续”。
func _drive() -> void:
	if farm == null or not is_instance_valid(farm.modal) or farm.modal_kind != "dialogue":
		page_key = ""
		return
	var key := "%d:%d" % [farm.modal.get_instance_id(), farm._dialogue_page]
	if key != page_key:
		page_key = key
		shown_at = now()
	elif now() - shown_at > 3.2:
		shown_at = now()
		farm._cancel_modal()


func _scale() -> float:
	return farm.camera.zoom.x * farm.player.get_global_transform().get_scale().x


func _tint_a() -> float:
	return ov.tint.color.a if ov != null and is_instance_valid(ov) and ov.tint != null and ov.tint.visible else 0.0


func _snap(tag: String) -> void:
	shot_no += 1
	save(await grab(), "开场_%02d_%s" % [shot_no, tag])
	last_shot = now()


func _main() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://regression_opening/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(farm.save_root))
	root.add_child(farm)
	await process_frame
	farm.pending_profile = {"name": "小满", "gender": "female", "farm": ""}
	print("REG 开新档 ", farm.start_new_game().get("ok", false))
	farm.session.autosave_path = "user://regression_opening/auto.json"
	farm._close_modal()
	ov = load("res://ui/clear_farm/opening_village.gd").new()
	farm.opening_village = ov
	farm.add_child(ov)
	ov.run(farm)
	logline("时间,图,演出遮罩,地图色调,镜头倍率,主角画面倍数,用户倍率")
	var first_area := ""
	var farm_tint_max := 0.0
	var last_scale := 0.0
	var last_log := -1.0
	var prev_zoom := 0.0
	var prev_lit := false
	var worst_jump := 1.0
	var worst_at := ""
	while is_instance_valid(ov):
		if ov.journal_open and farm.book_page == "flyleaf" and is_instance_valid(farm.modal):
			await wait(3.0)
			farm._journal_intro_close()
		await tick()
		var area := str(farm.area)
		if first_area == "" and farm.canvas.visible: first_area = area
		if area == "farm": farm_tint_max = maxf(farm_tint_max, _tint_a())
		# 画面亮着（黑幕不透明度 <0.5）才算玩家看得到：交回前取最后一张亮画面里主角的大小（黑屏里缩放玩家看不到）
		var z: float = farm.camera.zoom.x
		var lit: bool = ov != null and is_instance_valid(ov) and ov.shade != null and ov.shade.color.a < 0.5 and farm.canvas.visible
		if lit and farm.player.visible and farm.opening_village != null: last_scale = _scale()  # 交回后（opening_village 清空）的淡入不算交回前
		# 亮着时相邻两帧镜头倍率的变化：一下跳变就是“人物突然变大变小”
		if lit and prev_zoom > 0.0 and prev_lit:
			var j := maxf(z, prev_zoom) / minf(z, prev_zoom)
			if j > worst_jump:
				worst_jump = j
				worst_at = "%.1f 秒 %s %.3f→%.3f" % [now(), area, prev_zoom, z]
		prev_zoom = z
		prev_lit = lit
		if now() - last_log >= 0.5:
			last_log = now()
			logline("%.1f,%s,%.3f,%s,%.3f,%.3f,%.3f" % [now(), area, _tint_a(), farm.tint.color.to_html(false) if farm.tint != null else "", farm.camera.zoom.x, _scale(), farm._user_zoom()])
		if area != last_area or now() - last_shot >= 3.0:
			last_area = area
			await _snap(area)
		if now() > 900.0: break
	print("REG 开场演完 %.1f 秒" % now())
	var zooms := []
	var scales := []
	var start := now()
	for t in [0.5, 2.0, 5.0]:
		while now() - start < t:
			await tick()
			zooms.append(farm.camera.zoom.x)
			scales.append(_scale())
		await _snap("交回后%.1f秒" % t)
	check("开场到站", first_area == "bus_stop", "开场第一张图是终点站（%s）" % first_area, first_area)
	check("农场变黄昏", farm_tint_max <= 0.05, "开场农场门口那段演出色调遮罩最多 %.2f（≤0.05，不盖傍晚）" % farm_tint_max, snappedf(farm_tint_max, 0.001))
	var zmin: float = zooms.min()
	var zmax: float = zooms.max()
	check("人物大小", zmax / maxf(0.001, zmin) <= 1.02, "交回操作后 5 秒里镜头倍率不跳（%.2f～%.2f）" % [zmin, zmax], [snappedf(zmin, 0.001), snappedf(zmax, 0.001)])
	check("人物大小", absf(farm.view_zoom - farm._user_zoom()) < 0.01, "交回后用玩家设置的倍率（%.2f / 设置 %.2f）" % [farm.view_zoom, farm._user_zoom()], snappedf(farm.view_zoom, 0.001))
	var after: float = scales[-1]
	var ratio := after / maxf(0.001, last_scale)
	check("人物大小", ratio >= 0.9 and ratio <= 1.1, "交回前最后一张亮画面（第一晚屋里）→交回后主角在画面上的大小比 %.2f（0.9～1.1，不忽大忽小）" % ratio, snappedf(ratio, 0.001))
	check("人物大小", worst_jump <= 1.05, "开场里画面亮着时镜头倍率相邻两帧最大变化 %.3f 倍（≤1.05，没有一下跳变；%s）" % [worst_jump, worst_at], snappedf(worst_jump, 0.001))
	var ovs := overlays()
	check("农场变黄昏", ovs.is_empty(), "交回操作后没有盖着全屏遮罩", ovs)

extends SceneTree
## 剧情演出（2026-11-08）：剧情按台词的字认表情（换立绘、冒泡泡）、旁白提到的东西配音效。
## 原来这里还查插画开场动画（opening_view.gd）；2026-11-22 开场改放视频、旧胶片删掉，开场视频的检查在 test_clear_farm_opening.gd 的 test_opening_video。
const Loc = preload("res://runtime/localization.gd")
const StoryView = preload("res://ui/clear_farm/story_view.gd")
const StoryText = preload("res://runtime/story_text.gd")
var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + label)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.size = Vector2i(1280, 720)
	# 剧情按字认表情、配音效
	check(StoryView.face_of("她忍不住笑了") == "smile", "笑 → 微笑立绘")
	check(StoryView.face_of("哈哈，太好了！") == "happy", "哈哈 → 开心立绘")
	check(StoryView.face_of("他吓了一跳") == "surprised", "吓 → 惊讶立绘")
	check(StoryView.face_of("她脸红了，低下头") == "shy", "脸红 → 害羞立绘")
	check(StoryView.face_of("哼，才不是呢") == "angry", "哼 → 生气立绘")
	check(StoryView.face_of("今天天气不错") == "normal", "平常的话 → 普通立绘")
	check(StoryView.sound_of("她推开门走了进来") == "door_open", "推开门 → 开门声")
	check(StoryView.sound_of("远处传来打雷的声音") == "thunder", "打雷 → 雷声")
	check(StoryView.sound_of("河边飞起了萤火虫") == "item_pickup", "萤火虫 → 亮晶晶的声音")
	check(StoryView.sound_of("两个人安静地坐着") == "", "没提到声音的旁白不配音效")
	# 深夜和体力提醒（2026-11-09）
	var farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://story_presentation_%d/" % OS.get_process_id()
	root.add_child(farm)
	await process_frame
	farm.set_process(false)
	farm.focused = true
	check(farm.start_new_game().ok, "开新游戏")
	farm.state.minute = 1450
	farm._late_hints()
	check(farm.message.contains(preload("res://runtime/localization.gd").t("ui.hint.late_midnight")), "过了半夜提醒一次")
	farm.message = ""
	farm._late_hints()
	check(farm.message == "", "同一晚不重复提醒")
	farm.state.minute = 1510
	farm._late_hints()
	check(farm.message.contains(preload("res://runtime/localization.gd").t("ui.hint.late_2am")), "快两点再提醒")
	farm.state.minute = 600
	farm.state.stamina = 10
	farm._late_hints()
	check(farm.message.contains(preload("res://runtime/localization.gd").t("ui.hint.low_stamina")), "体力掉到两成以下提醒")
	# 文字速度：中 → 快 → 一下全出 → 慢 → 中
	check(farm.text_speed_name() == "中", "文字速度默认中")
	farm._cycle_text_speed()
	check(farm.text_speed_name() == "快" and farm.text_speed == 60.0, "点一下换成快")
	farm._cycle_text_speed()
	farm._cycle_text_speed()
	farm._cycle_text_speed()
	check(farm.text_speed_name() == "中", "转一圈回到中")
	farm._close_modal()
	# 拿到东西头上飘字：背包比之前多出来的东西飘出来，最多三行
	var floats: int = farm.emote_layer.get_child_count()
	farm._float_gains({})
	check(farm.emote_layer.get_child_count() - floats == 3, "多出来的东西最多飘三行")
	farm._float_gains(farm._bag_totals())
	check(farm.emote_layer.get_child_count() - floats == 3, "背包没变不飘")
	farm.queue_free()
	await process_frame
	print("STORY_PRESENTATION ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

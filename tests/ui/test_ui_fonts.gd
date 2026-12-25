extends SceneTree
## 全游戏字体统一入口与候选预设校验（Q05）。
const UiSkin = preload("res://ui/components/ui_skin.gd")
const Notebook = preload("res://ui/clear_farm/notebook.gd")

var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + label)


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func():
		printerr("FAIL: test_ui_fonts timeout")
		quit(1)
	)
	call_deferred("run")


func run() -> void:
	check(UiSkin.FONT_PRESET == "candidate_a", "默认字体预设为用户 11-19 选定的 candidate_a")
	for preset in ["default", "candidate_a"]:
		UiSkin.font_preset_override = preset
		UiSkin.clear_font_cache()
		var body := UiSkin.body_font()
		var title := UiSkin.title_font()
		var packed := UiSkin.packed_font()
		check(body != null, "%s 正文字体可加载" % preset)
		check(title != null, "%s 标题字体可加载" % preset)
		check(packed != null, "%s 独立画布字体可加载" % preset)
		check(Notebook.title_font() == title, "%s Notebook.title_font 与 UiSkin.title_font 一致" % preset)
		if preset != "default":
			check(body is FontFile, "%s 正文为打包字体文件" % preset)
			check(title is FontFile, "%s 标题为打包字体文件" % preset)
		for sample in ["流萤农场", "ホタルの里", "Firefly Farm"]:
			var bw := body.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var tw := title.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			check(bw > 0.0, "%s 正文字体覆盖文本 %s (w=%.1f)" % [preset, sample, bw])
			check(tw > 0.0, "%s 标题字体覆盖文本 %s (w=%.1f)" % [preset, sample, tw])
	UiSkin.font_preset_override = ""
	UiSkin.clear_font_cache()
	print("UI FONTS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

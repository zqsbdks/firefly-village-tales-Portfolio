extends SceneTree
## 把合成好的 WAV 存成 Godot 资源（2026-11-09，build.mjs 调用）：音乐、环境声压成 QOA（约为 WAV 的五分之一），
## 音效、短乐句存 16 位原样；循环的写好循环点。build.mjs 在 .test_runs/audio_pack/ 建一个空工程跑本脚本，存好再拷进 assets/audio/。
## 参数：任务清单 JSON 的绝对路径，每项 {wav, out, compress, loop, frames}。


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var jobs = JSON.parse_string(FileAccess.get_file_as_string(args[0])) if args.size() > 0 else null
	if not jobs is Array:
		printerr("没有任务清单")
		quit(1)
		return
	var fails := 0
	for j in jobs:
		var s := AudioStreamWAV.load_from_file(str(j.wav), {"compress/mode": int(j.compress)})
		if s == null:
			fails += 1
			printerr("读不了 ", j.wav)
			continue
		if bool(j.loop):
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = int(j.get("loop_begin", 0))  # 带引子的曲子从引子后面循环
			s.loop_end = int(j.frames)
		var err := ResourceSaver.save(s, str(j.out))
		if err != OK:
			fails += 1
			printerr("存不了 ", j.out, " 错误 ", err)
	print("PACKED ", jobs.size() - fails, " / ", jobs.size())
	quit(1 if fails > 0 else 0)

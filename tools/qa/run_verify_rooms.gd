extends SceneTree
## 运行新室内逐户检查：
## F:/gg_game_cloud/tools/godot/Godot_v4.6.3-stable_win64_console.exe --headless --path . --script res://tools/qa/run_verify_rooms.gd
const VerifyRooms = preload("res://tools/qa/verify_rooms.gd")


func _initialize() -> void:
	var res: Dictionary = VerifyRooms.check_all()
	print("STATS: ", JSON.stringify(res.stats))
	if res.issues.is_empty():
		print("VERIFY_ROOMS OK: 0 issues")
	else:
		print("VERIFY_ROOMS ISSUES: ", res.issues.size())
		for msg in res.issues:
			print("  - ", msg)
	quit(0 if res.ok else 1)

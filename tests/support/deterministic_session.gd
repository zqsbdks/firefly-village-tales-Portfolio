extends "res://runtime/game_session.gd"
## 只供测试：在领域初始化前生成固定身份，种子与存档身份始终一致。
var fixture_seed := "clear_farm_regression_20261109"
var fixture_game := 0
## 不打印身份（农场测试默认的固定身份用，免得每局一行）。
var quiet := false

func _new_save_id() -> String:
	fixture_game += 1
	var identity := "save:" + (fixture_seed + ":" + str(fixture_game)).sha256_text().substr(0, 32)
	if not quiet: print("固定测试身份：", identity, "；场景=", fixture_seed, "；局次=", fixture_game)
	return identity

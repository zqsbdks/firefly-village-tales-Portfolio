extends "res://runtime/game_session.gd"
## 整年自动试玩专用：只把新档的存档身份固定成“路线名 + 种子”算出来的值，同一路线同一种子每次跑出同样的随机结果，方便复现。
## 不改任何规则；正式游戏照旧用随机身份（同 tests/support/deterministic_session.gd 的做法）。
var bot_seed := "year_bot"

func _new_save_id() -> String:
	return "save:" + bot_seed.sha256_text().substr(0, 32)

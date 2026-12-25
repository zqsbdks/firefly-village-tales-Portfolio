extends RefCounted
## 人物站姿身高分档（2026-11-19 用户：小孩明显比大人小、成人之间差别收小、做什么动作人都不能变大变小）。
## 规则和数在 config/character_heights.json（分档、个人修正手定；人生阶段、实测站姿身高由
## tools/art/characters/measure_sheet_scale.py 写）。每人整体缩放 = adult_src × tiers[阶段] × personal ÷ stand_src，
## 画人时以脚底为基准乘在所有动作帧上（ui/clear_farm/npc_sprite.gd、prop.gd）。

const PATH := "res://config/character_heights.json"
static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_data = d if d is Dictionary else {"_empty": true}
	return _data


## 这个人（村民编号不带 npc.，主角是 protagonist / protagonist_female）的整体缩放；表里没有返回 1
static func body_scale(who: String) -> float:
	var d := data()
	who = who.trim_prefix("npc.")
	var stand := float(d.get("stand_src", {}).get(who, 0.0))
	if stand <= 0.0: return 1.0
	var tier := float(d.get("tiers", {}).get(str(d.get("life_stage", {}).get(who, "成年人")), 1.0))
	var k := float(d.get("adult_src", stand)) * tier * float(d.get("personal", {}).get(who, 1.0)) / stand
	return clampf(k, 0.5, 1.3)

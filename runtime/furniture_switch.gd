extends RefCounted
## 能互动的家具（2026-11-16，见 docs/gameplay/家具互动.md）：读 config/furniture_interact.json，会话命令 furniture_toggle 和界面共用。
## 存档 furniture_on {键: 1／0 或唱片曲子编号}：键是“区域:家具格子键”（家里 home、home_2f，和 decor 里同一个键），
## 农场上摆的是“m:地块编号”。只存玩家动过的；没有的按表里的默认值。电视、收音机不存（出门睡觉自动关，界面管）。

const PATH := "res://config/furniture_interact.json"
const SAVED_KINDS := ["light", "fire", "kotatsu", "phonograph", "fan", "blind", "screen"]
static var _doc := {}

static func doc() -> Dictionary:
	if _doc.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary: _doc = parsed
	return _doc

static var _rules := {}
## 这件的规则（种类默认值并进来）；不能互动的为 {}。缓存着，只读，调用方不能改（每帧画光晕会查）。
static func rule(item: String) -> Dictionary:
	if _rules.has(item): return _rules[item]
	var row = doc().get("items", {}).get(item)
	var out: Dictionary = {}
	if row is Dictionary:
		out = doc().get("kind_defaults", {}).get(str(row.kind), {}).duplicate(true)
		for k in row:
			if k == "glow" and out.get("glow") is Dictionary:
				var g: Dictionary = out.glow.duplicate(); g.merge(row.glow, true); out.glow = g
			else: out[k] = row[k]
	_rules[item] = out
	return out

static func kind(item: String) -> String: return str(rule(item).get("kind", ""))
static func saved(item: String) -> bool: return kind(item) in SAVED_KINDS

static func rules() -> Dictionary: return doc().get("rules", {})

static func default_value(item: String) -> Variant:
	var r := rule(item)
	if str(r.get("kind", "")) == "phonograph": return ""
	return int(r.get("default", 0))

## 开着没有：留声机存的是曲子编号，非空就算开着。
static func is_on(states: Dictionary, key: String, item: String) -> bool:
	var v = states.get(key, default_value(item))
	if v is String: return v != ""
	return int(v) != 0

## 天黑没有（开着的灯这时才亮）：和户外路灯同一段。
static func dark(minute: int) -> bool:
	var r := rules()
	return minute >= int(r.get("dark_from", 1080)) or minute < int(r.get("dark_to", 330))

## 这件现在发不发光：灯开着并且天黑（或者 always_dark：洞里这类常暗的地方）、火和被炉开着就亮。
static func lit(item: String, on: bool, minute: int, always_dark: bool = false) -> bool:
	if not on: return false
	match kind(item):
		"light": return always_dark or dark(minute)
		"fire", "kotatsu": return true
	return false

## 按状态取图：base 那张画的是哪个样子，另一个样子在同目录加 _on／_off；没画好的照旧用 base。
static func art_path(item: String, base_art: String, on: bool) -> String:
	var r := rule(item)
	if r.is_empty() or base_art == "": return base_art
	var want := "on" if on else "off"
	if str(r.get("base", "on")) == want: return base_art
	var other := base_art.get_basename() + "_" + want + "." + base_art.get_extension()
	return other if ResourceLoader.exists(other) else base_art

## 灯这类“亮”的样子要天黑才换上（白天开着也画暗图）；火、电视、风扇、帘子开了就换。
static func shows_on(item: String, on: bool, minute: int, always_dark: bool = false) -> bool:
	if kind(item) == "light": return lit(item, on, minute, always_dark)
	return on

static func wall_tv() -> Dictionary: return doc().get("wall_tv", {})
static func radio_tracks() -> Array: return doc().get("radio_tracks", [])
static func phonograph_tracks() -> Array: return doc().get("phonograph_tracks", [])

## 存档里的开关表合不合法：键是字符串，值是 0、1 或留声机的曲子编号。
static func valid_states(value: Variant) -> bool:
	if not value is Dictionary: return false
	for k in value:
		if not k is String or k.length() > 64: return false
		var v = value[k]
		if v is String:
			if v != "" and not v in phonograph_tracks(): return false
		elif not (v is int or v is float) or not int(v) in [0, 1] or float(v) != float(int(v)): return false
	return true

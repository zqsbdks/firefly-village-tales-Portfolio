extends RefCounted
## 统一动作表（2026-11-09，路线图 M0-03 输入接口的一部分）：游戏里每个操作是一个动作，动作绑定键盘键和手柄键，
## 玩家能在手账“设置 → 键盘 / 手柄”里改，存在存档旁边的 settings.cfg（keys、pad 两节），不进存档。
## 键盘每个动作最多两个键（存物理键码）；手柄每个动作最多两个（"b:按钮号" 或 "a:轴号:方向"）。
## 鼠标固定：左键用工具、右键查看互动、滚轮选格、Ctrl+滚轮缩放（不进动作表）。
## 同一个键不能同时给两个会在同一处生效的动作（手账翻页只在手账里生效，可以和地图上的动作共用；“手账/返回”哪里都生效）。
## 游戏里的提示文字都从这里取当前键位（prompt、fill），玩家最后用的是手柄时显示手柄键。

const Loc = preload("res://runtime/localization.gd")
const SLOTS := 2
const PAD_SYNTH_DEVICE := 77  # 手柄转成的键盘事件带这个设备号，不算玩家改用了键盘
const DEFAULT_DEADZONE := 0.5

## [动作, 名字, 分组, 生效范围]；默认键位见 default_keys / default_pad。
## 生效范围：world 地图上（含钓鱼、斗虫），book 手账里，global 哪里都生效。
const ACTIONS := [
	["move_up", "上移", "移动", "world"], ["move_down", "下移", "移动", "world"],
	["move_left", "左移", "移动", "world"], ["move_right", "右移", "移动", "world"],
	["walk", "走路（默认跑）", "移动", "world"],
	["use_tool", "用工具", "操作", "world"], ["interact", "查看互动", "操作", "world"],
	["menu", "手记 / 返回", "操作", "global"], ["pause", "小游戏暂停", "操作", "world"],
	["journal", "委托", "操作", "world"], ["map", "地图", "操作", "world"],
	["inventory", "背包", "操作", "world"], ["seeds", "选种", "操作", "world"],
	["insects", "虫箱", "操作", "world"], ["restore", "恢复空地", "操作", "world"],
	["grid", "网格", "操作", "world"], ["hide_hud", "收起界面", "操作", "world"],
	["hotbar_row", "快捷栏换行", "快捷栏", "world"],
	["slot_prev", "上一格", "快捷栏", "world"], ["slot_next", "下一格", "快捷栏", "world"],
	["slot_1", "第 1 格", "快捷栏", "world"], ["slot_2", "第 2 格", "快捷栏", "world"],
	["slot_3", "第 3 格", "快捷栏", "world"], ["slot_4", "第 4 格", "快捷栏", "world"],
	["slot_5", "第 5 格", "快捷栏", "world"], ["slot_6", "第 6 格", "快捷栏", "world"],
	["slot_7", "第 7 格", "快捷栏", "world"], ["slot_8", "第 8 格", "快捷栏", "world"],
	["slot_9", "第 9 格", "快捷栏", "world"], ["slot_10", "第 10 格", "快捷栏", "world"],
	["slot_11", "第 11 格", "快捷栏", "world"], ["slot_12", "第 12 格", "快捷栏", "world"],
	["zoom_in", "镜头拉近", "镜头", "world"], ["zoom_out", "镜头拉远", "镜头", "world"],
	["zoom_reset", "镜头复位", "镜头", "world"],
	["page_prev", "手记上一页", "手记", "book"], ["page_next", "手记下一页", "手记", "book"]]
## 按住才算的动作（手柄摇杆、扳机也走这几个）。
const HELD := ["move_up", "move_down", "move_left", "move_right", "walk"]

const KEY_NAMES := {KEY_SPACE: "空格", KEY_ESCAPE: "Esc", KEY_SHIFT: "Shift", KEY_CTRL: "Ctrl", KEY_ALT: "Alt", KEY_META: "Win",
	KEY_TAB: "Tab", KEY_ENTER: "回车", KEY_KP_ENTER: "小键盘回车", KEY_BACKSPACE: "退格", KEY_DELETE: "Delete", KEY_INSERT: "Insert",
	KEY_HOME: "Home", KEY_END: "End", KEY_PAGEUP: "PageUp", KEY_PAGEDOWN: "PageDown", KEY_CAPSLOCK: "CapsLock",
	KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]",
	KEY_MINUS: "-", KEY_EQUAL: "=", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_BACKSLASH: "\\",
	KEY_SEMICOLON: ";", KEY_APOSTROPHE: "'", KEY_QUOTELEFT: "`", KEY_KP_ADD: "小键盘+", KEY_KP_SUBTRACT: "小键盘-",
	KEY_KP_MULTIPLY: "小键盘*", KEY_KP_DIVIDE: "小键盘/", KEY_KP_PERIOD: "小键盘.",
	KEY_KP_0: "小键盘0", KEY_KP_1: "小键盘1", KEY_KP_2: "小键盘2", KEY_KP_3: "小键盘3", KEY_KP_4: "小键盘4",
	KEY_KP_5: "小键盘5", KEY_KP_6: "小键盘6", KEY_KP_7: "小键盘7", KEY_KP_8: "小键盘8", KEY_KP_9: "小键盘9"}
## 按 Xbox 手柄的叫法。
const PAD_BUTTON_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_GUIDE: "Home", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "按左摇杆", JOY_BUTTON_RIGHT_STICK: "按右摇杆",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "十字键↑", JOY_BUTTON_DPAD_DOWN: "十字键↓",
	JOY_BUTTON_DPAD_LEFT: "十字键←", JOY_BUTTON_DPAD_RIGHT: "十字键→"}
const PAD_AXIS_NAMES := {"%d:-1" % JOY_AXIS_LEFT_X: "左摇杆←", "%d:1" % JOY_AXIS_LEFT_X: "左摇杆→",
	"%d:-1" % JOY_AXIS_LEFT_Y: "左摇杆↑", "%d:1" % JOY_AXIS_LEFT_Y: "左摇杆↓",
	"%d:-1" % JOY_AXIS_RIGHT_X: "右摇杆←", "%d:1" % JOY_AXIS_RIGHT_X: "右摇杆→",
	"%d:-1" % JOY_AXIS_RIGHT_Y: "右摇杆↑", "%d:1" % JOY_AXIS_RIGHT_Y: "右摇杆↓",
	"%d:1" % JOY_AXIS_TRIGGER_LEFT: "LT", "%d:1" % JOY_AXIS_TRIGGER_RIGHT: "RT"}

var keys := {}   # 动作 -> [物理键码…]
var pad := {}    # 动作 -> ["b:0" / "a:1:-1" …]
var deadzone := DEFAULT_DEADZONE
var last_device := "keyboard"
## 手柄型号（2026-11-10 设备提示）：xbox、playstation、nintendo，按手柄名字认，提示里的面键名跟着换。
var pad_family := "xbox"
## 键位或显示的设备一变就加一，界面拿它判断要不要重画提示。
var revision := 0
var _axis_on := {}  # "a:轴:方向" -> true（正按着的摇杆方向）
var _axis_value := {}  # 轴号 -> 最近一次的推动量（-1～1），给要看“推了多少”的地方用（翻石头，2026-11-10）


func _init() -> void:
	reset_keys()
	reset_pad()


static func ids() -> Array:
	return ACTIONS.map(func(a): return a[0])


static func info(action: String) -> Array:
	for a in ACTIONS:
		if a[0] == action: return a
	return []


static func action_name(action: String) -> String:
	var a := info(action)
	return Loc.wrap("input.action." + action, str(a[1])) if not a.is_empty() else action


static func group_name(group: String) -> String:
	const GROUPS := {"移动": "move", "操作": "act", "快捷栏": "hotbar", "镜头": "camera", "手记": "book"}
	return Loc.t("input.group." + str(GROUPS.get(group, group))) if GROUPS.has(group) else group


static func default_keys() -> Dictionary:
	var out := {"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN], "move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"walk": [KEY_SHIFT], "use_tool": [KEY_C, KEY_SPACE], "interact": [KEY_X], "menu": [KEY_E, KEY_ESCAPE], "pause": [KEY_P],
		"journal": [KEY_F, KEY_J], "map": [KEY_M], "inventory": [KEY_I], "seeds": [KEY_B], "insects": [KEY_K], "restore": [KEY_R],
		"grid": [KEY_G], "hide_hud": [KEY_H], "hotbar_row": [KEY_TAB], "slot_prev": [], "slot_next": [],
		"zoom_in": [KEY_KP_ADD], "zoom_out": [KEY_KP_SUBTRACT], "zoom_reset": [KEY_KP_0],
		"page_prev": [KEY_BRACKETLEFT, KEY_PAGEUP], "page_next": [KEY_BRACKETRIGHT, KEY_PAGEDOWN]}
	var digits := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]
	for i in 12: out["slot_%d" % (i + 1)] = [digits[i]]
	return out


## 照星露谷的手柄习惯（用户 2026-11-09）：A 查看互动、X 用工具、B/Start 手账、Y 背包、Back 委托、按右摇杆换行、LB/RB 换格、
## 十字键或左摇杆移动、按住 RT 走路；手账里 LB/RB 翻页。
static func default_pad() -> Dictionary:
	var out := {}
	for id in ids(): out[id] = []
	out.move_up = [b(JOY_BUTTON_DPAD_UP), ax(JOY_AXIS_LEFT_Y, -1)]
	out.move_down = [b(JOY_BUTTON_DPAD_DOWN), ax(JOY_AXIS_LEFT_Y, 1)]
	out.move_left = [b(JOY_BUTTON_DPAD_LEFT), ax(JOY_AXIS_LEFT_X, -1)]
	out.move_right = [b(JOY_BUTTON_DPAD_RIGHT), ax(JOY_AXIS_LEFT_X, 1)]
	out.walk = [ax(JOY_AXIS_TRIGGER_RIGHT, 1)]
	out.use_tool = [b(JOY_BUTTON_X)]
	out.interact = [b(JOY_BUTTON_A)]
	out.menu = [b(JOY_BUTTON_B), b(JOY_BUTTON_START)]
	out.inventory = [b(JOY_BUTTON_Y)]
	out.journal = [b(JOY_BUTTON_BACK)]
	out.map = [b(JOY_BUTTON_LEFT_STICK)]
	out.hotbar_row = [b(JOY_BUTTON_RIGHT_STICK)]
	out.slot_prev = [b(JOY_BUTTON_LEFT_SHOULDER)]
	out.slot_next = [b(JOY_BUTTON_RIGHT_SHOULDER)]
	out.page_prev = [b(JOY_BUTTON_LEFT_SHOULDER)]
	out.page_next = [b(JOY_BUTTON_RIGHT_SHOULDER)]
	return out


static func b(button: int) -> String: return "b:%d" % button
static func ax(axis: int, direction: int) -> String: return "a:%d:%d" % [axis, direction]


func reset_keys() -> void:
	keys = default_keys()
	revision += 1


func reset_pad() -> void:
	pad = default_pad()
	deadzone = DEFAULT_DEADZONE
	_axis_on.clear()
	revision += 1


# ---------------------------------------------------------------- 存取（settings.cfg）
## 读出来的键位不合法（不认识的动作、坏的值）就跳过，那个动作保持默认；整份没有就全是默认。
func load_from(cfg: ConfigFile) -> void:
	reset_keys()
	reset_pad()
	for id in ids():
		if cfg.has_section_key("keys", id):
			var list = cfg.get_value("keys", id)
			if list is Array and list.size() <= SLOTS and list.all(func(k): return (k is int or k is float) and int(k) > 0):
				keys[id] = list.map(func(k): return int(k))
		if cfg.has_section_key("pad", id):
			var list = cfg.get_value("pad", id)
			if list is Array and list.size() <= SLOTS and list.all(func(p): return p is String and _valid_pad(p)):
				pad[id] = list.duplicate()
	deadzone = clampf(float(cfg.get_value("pad_options", "deadzone", DEFAULT_DEADZONE)), 0.1, 0.9)
	revision += 1


func save_to(cfg: ConfigFile) -> void:
	for id in ids():
		cfg.set_value("keys", id, keys.get(id, []).duplicate())
		cfg.set_value("pad", id, pad.get(id, []).duplicate())
	cfg.set_value("pad_options", "deadzone", deadzone)


static func _valid_pad(code: String) -> bool:
	var parts := code.split(":")
	if parts.size() == 2 and parts[0] == "b": return parts[1].is_valid_int() and int(parts[1]) >= 0 and int(parts[1]) < JOY_BUTTON_SDL_MAX
	if parts.size() == 3 and parts[0] == "a": return parts[1].is_valid_int() and int(parts[1]) >= 0 and int(parts[1]) < JOY_AXIS_SDL_MAX and parts[2] in ["-1", "1"]
	return false


# ---------------------------------------------------------------- 查询
static func _context_ok(action: String, contexts: Array) -> bool:
	var a := info(action)
	return not a.is_empty() and (a[3] == "global" or a[3] in contexts)


## 这个键在给定范围里对应的动作（没有就空）。范围默认地图上。
func action_of_key(keycode: int, contexts: Array = ["world"]) -> String:
	for id in ids():
		if keycode in keys.get(id, []) and _context_ok(id, contexts): return id
	return ""


func actions_of_pad(code: String, contexts: Array = ["world"]) -> Array:
	var out := []
	for id in ids():
		if code in pad.get(id, []) and _context_ok(id, contexts): out.append(id)
	return out


func has_key(action: String, keycode: int) -> bool:
	return keycode in keys.get(action, [])


## 按住的动作：held_keys 是界面记下的正按着的键（物理键码 -> true），pad_held 是手柄正按着的动作。
func held(action: String, held_keys: Dictionary, pad_held: Dictionary = {}) -> bool:
	if pad_held.has(action): return true
	for k in keys.get(action, []):
		if held_keys.has(k): return true
	return false


## 手柄事件变成 [[动作码, 按下?]…]（动作码是 "b:0" 这类；摇杆过了死区才算按下，回到死区里算松开）。
func pad_codes(event: InputEvent) -> Array:
	if event is InputEventJoypadButton:
		return [[b(event.button_index), event.pressed]]
	if event is InputEventJoypadMotion:
		_axis_value[event.axis] = event.axis_value
		var out := []
		var axes := [event.axis]
		if STICK_PAIRS.has(event.axis): axes.append(STICK_PAIRS[event.axis])
		for axis in axes:
			for direction in [-1, 1]:
				var code := ax(axis, direction)
				var on := _axis_pushed(axis, direction)
				if on != _axis_on.has(code):
					if on: _axis_on[code] = true
					else: _axis_on.erase(code)
					out.append([code, on])
		return out
	return []


## 摇杆两个轴配对（2026-11-15 玩家体验）：按推的长度过死区、按 8 个 45° 扇区分方向。
## 原来两个轴各自过死区：轻推一半斜着推不动，推 30° 附近在“正右”和“右下”之间来回跳。扳机照旧单轴。
const STICK_PAIRS := {JOY_AXIS_LEFT_X: JOY_AXIS_LEFT_Y, JOY_AXIS_LEFT_Y: JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X: JOY_AXIS_RIGHT_Y, JOY_AXIS_RIGHT_Y: JOY_AXIS_RIGHT_X}
const STICK_SECTOR := 0.3827  ## sin(22.5°)：这个方向的分量占推的长度多少以上算按着

func _axis_pushed(axis: int, direction: int) -> bool:
	var v := float(_axis_value.get(axis, 0.0)) * direction
	if not STICK_PAIRS.has(axis): return v > deadzone
	var other := float(_axis_value.get(STICK_PAIRS[axis], 0.0))
	var length := Vector2(v, other).length()
	return length > deadzone and v / length > STICK_SECTOR


## 一个动作在摇杆上推了多少（0～1）：看这个动作绑的摇杆方向，没推过死区算 0；绑的是按键、十字键时也是 0。
func analog(action: String) -> float:
	var most := 0.0
	for code in pad.get(action, []):
		var parts := str(code).split(":")
		if parts.size() != 3 or parts[0] != "a": continue
		var v := float(_axis_value.get(int(parts[1]), 0.0)) * float(parts[2])
		if v > deadzone: most = maxf(most, minf(v, 1.0))
	return most


# ---------------------------------------------------------------- 改键
## 两个动作会不会在同一处同时生效（会就不能共用一个键）。
static func overlaps(a: String, b_action: String) -> bool:
	var ia := info(a)
	var ib := info(b_action)
	if ia.is_empty() or ib.is_empty(): return false
	return ia[3] == ib[3] or ia[3] == "global" or ib[3] == "global"


## 把 code 绑到 action 的第 slot 个位置。device 是 "keys" 或 "pad"。
## 已经被别的会同时生效的动作占着：不改，返回 {"ok":false,"conflict":别的动作}；swap=true 时两边互换。
func bind(device: String, action: String, slot: int, code, swap := false) -> Dictionary:
	var table: Dictionary = keys if device == "keys" else pad
	if info(action).is_empty() or slot < 0 or slot >= SLOTS: return {"ok": false, "error": "invalid"}
	var mine: Array = table.get(action, []).duplicate()
	var old = mine[slot] if slot < mine.size() else null
	if old == code: return {"ok": true}
	var other := ""
	for id in ids():
		if id != action and code in table.get(id, []) and overlaps(id, action):
			other = id
			break
	if other != "" and not swap: return {"ok": false, "conflict": other}
	if other != "":
		var theirs: Array = table[other].duplicate()
		var at := theirs.find(code)
		if old == null: theirs.remove_at(at)
		else: theirs[at] = old
		table[other] = theirs
	if mine.has(code): mine.erase(code)
	if slot < mine.size(): mine[slot] = code
	else: mine.append(code)
	table[action] = mine
	revision += 1
	return {"ok": true, "swapped": other}


## 清掉一个位置。“手账 / 返回”至少要留一个键盘键、一个手柄键，不然打不开菜单。
func clear(device: String, action: String, slot: int) -> bool:
	var table: Dictionary = keys if device == "keys" else pad
	var mine: Array = table.get(action, []).duplicate()
	if slot < 0 or slot >= mine.size(): return false
	if action == "menu" and mine.size() <= 1: return false
	mine.remove_at(slot)
	table[action] = mine
	revision += 1
	return true


## 现在还冲突的键（手改设置文件才会出现）：[[动作甲, 动作乙, 设备, 键码]…]。
func conflicts() -> Array:
	var out := []
	var list := ids()
	for device in ["keys", "pad"]:
		var table: Dictionary = keys if device == "keys" else pad
		for i in list.size():
			for j in range(i + 1, list.size()):
				if not overlaps(list[i], list[j]): continue
				for code in table.get(list[i], []):
					if code in table.get(list[j], []): out.append([list[i], list[j], device, code])
	return out


# ---------------------------------------------------------------- 显示
## 键名、手柄键名里要翻译的部分走文本表（runtime/localization.gd，键 input.key.* / input.pad.*）；字母、符号键直接写。
const KEY_TEXT_IDS := {KEY_SPACE: "space", KEY_ENTER: "enter", KEY_KP_ENTER: "kp_enter", KEY_BACKSPACE: "backspace", KEY_KP_ADD: "kp_add",
	KEY_KP_SUBTRACT: "kp_subtract", KEY_KP_MULTIPLY: "kp_multiply", KEY_KP_DIVIDE: "kp_divide", KEY_KP_PERIOD: "kp_period"}
const PAD_TEXT_IDS := {JOY_BUTTON_LEFT_STICK: "l3", JOY_BUTTON_RIGHT_STICK: "r3", JOY_BUTTON_DPAD_UP: "dpad_up", JOY_BUTTON_DPAD_DOWN: "dpad_down",
	JOY_BUTTON_DPAD_LEFT: "dpad_left", JOY_BUTTON_DPAD_RIGHT: "dpad_right"}
const PAD_AXIS_TEXT_IDS := {"0:-1": "ls_left", "0:1": "ls_right", "1:-1": "ls_up", "1:1": "ls_down", "2:-1": "rs_left", "2:1": "rs_right", "3:-1": "rs_up", "3:1": "rs_down"}
## 各家手柄面键、肩键的叫法（Godot 的 A 是下面那颗键：Xbox A、PlayStation ×、Switch B）。没列的照 Xbox。
const PAD_FAMILY_NAMES := {
	"playstation": {JOY_BUTTON_A: "×", JOY_BUTTON_B: "○", JOY_BUTTON_X: "□", JOY_BUTTON_Y: "△", JOY_BUTTON_BACK: "Create", JOY_BUTTON_START: "Options",
		JOY_BUTTON_GUIDE: "PS", JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1"},
	"nintendo": {JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X", JOY_BUTTON_BACK: "−", JOY_BUTTON_START: "+",
		JOY_BUTTON_GUIDE: "Home", JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R"}}
const PAD_FAMILY_AXES := {"playstation": {"4:1": "L2", "5:1": "R2"}, "nintendo": {"4:1": "ZL", "5:1": "ZR"}}


## 按手柄名字认型号（Input.get_joy_name）。
static func family_of(joy_name: String) -> String:
	var n := joy_name.to_lower()
	for word in ["playstation", "dualsense", "dualshock", "ps4", "ps5", "sony"]:
		if word in n: return "playstation"
	for word in ["nintendo", "switch", "joy-con", "pro controller"]:
		if word in n: return "nintendo"
	return "xbox"


## 记下正在用的手柄是哪家的（手柄有输入时由界面调用）；变了就加 revision 让提示重画。
func note_pad(joy_name: String) -> void:
	var family := family_of(joy_name)
	if family == pad_family: return
	pad_family = family
	revision += 1


static func key_name(keycode: int) -> String:
	if keycode >= KEY_KP_0 and keycode <= KEY_KP_9: return Loc.wrap("input.key.kp_digit", "小键盘{digit}", {"digit": keycode - KEY_KP_0})
	if KEY_TEXT_IDS.has(keycode): return Loc.wrap("input.key." + str(KEY_TEXT_IDS[keycode]), str(KEY_NAMES[keycode]))
	if KEY_NAMES.has(keycode): return str(KEY_NAMES[keycode])
	var s := OS.get_keycode_string(keycode)
	return s if s != "" else "#%d" % keycode


static func pad_name(code: String, family := "xbox") -> String:
	var parts := code.split(":")
	if parts.size() == 2 and parts[0] == "b":
		var button := int(parts[1])
		if PAD_TEXT_IDS.has(button): return Loc.wrap("input.pad." + str(PAD_TEXT_IDS[button]), str(PAD_BUTTON_NAMES[button]))
		var named: Dictionary = PAD_FAMILY_NAMES.get(family, {})
		if named.has(button): return str(named[button])
		if PAD_BUTTON_NAMES.has(button): return str(PAD_BUTTON_NAMES[button])
		return Loc.wrap("input.pad.button_n", "按钮{n}", {"n": parts[1]})
	if parts.size() == 3:
		var axis := parts[1] + ":" + parts[2]
		var axes: Dictionary = PAD_FAMILY_AXES.get(family, {})
		if axes.has(axis): return str(axes[axis])
		if PAD_AXIS_TEXT_IDS.has(axis): return Loc.wrap("input.pad." + str(PAD_AXIS_TEXT_IDS[axis]), str(PAD_AXIS_NAMES[axis]))
		if PAD_AXIS_NAMES.has(axis): return str(PAD_AXIS_NAMES[axis])
		return Loc.wrap("input.pad.axis_n", "摇杆{axis}{dir}", {"axis": parts[1], "dir": "+" if parts[2] == "1" else "-"})
	return code


func slot_name(device: String, action: String, slot: int) -> String:
	var list: Array = (keys if device == "keys" else pad).get(action, [])
	if slot >= list.size(): return "—"
	return key_name(int(list[slot])) if device == "keys" else pad_name(str(list[slot]), pad_family)


## 一个动作的键盘键，都写出来（“C / 空格”）；没有键写“未设置”。
func key_label(action: String, all := false) -> String:
	var list: Array = keys.get(action, [])
	if list.is_empty(): return Loc.wrap("input.unbound", "未设置")
	return " / ".join((list if all else list.slice(0, 1)).map(func(k): return key_name(int(k))))


func pad_label(action: String) -> String:
	var list: Array = pad.get(action, [])
	if list.is_empty(): return Loc.wrap("input.unbound", "未设置")
	return Loc.wrap("input.pad.prefix", "手柄 {button}", {"button": pad_name(str(list[0]), pad_family)})


## 提示里写的键：用手柄时写手柄键；用键盘时用工具、查看互动连鼠标一起写（“左键 / C”）。
func prompt(action: String) -> String:
	if last_device == "pad" and not pad.get(action, []).is_empty(): return pad_label(action)
	var k := key_label(action)
	if action == "use_tool":
		var left := Loc.wrap("input.mouse.left", "左键")
		return left if keys.get(action, []).is_empty() else left + " / " + k
	if action == "interact":
		var right := Loc.wrap("input.mouse.right", "右键")
		return right if keys.get(action, []).is_empty() else right + " / " + k
	if action in ["move_up", "move_down", "move_left", "move_right"]:
		return "%s%s%s%s" % [key_label("move_up"), key_label("move_left"), key_label("move_down"), key_label("move_right")]
	return k


## 只写键盘或手柄键、不带鼠标（“按 X 坐船”这类）。
func key_only(action: String) -> String:
	if last_device == "pad" and not pad.get(action, []).is_empty(): return pad_label(action)
	return key_label(action)


## 文字里的 {动作} 换成当前键位：{interact} → “右键 / X”；{key:interact} → 只写键 “X”。
func fill(text: String) -> String:
	if not "{" in text: return text
	var out := text
	for id in ids():
		out = out.replace("{key:%s}" % id, key_only(id)).replace("{%s}" % id, prompt(id))
	return out


func set_device(device: String) -> void:
	if device == last_device: return
	last_device = device
	revision += 1

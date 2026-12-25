extends RefCounted
const Loc = preload("res://runtime/localization.gd")
## 家园界面的小工具（2026-11-11，家园会话）：家园相关的提示文字、布置菜单的分类、撤销记录。
## 规则（能不能摆、收哪件）在会话的 decor_place_error / decor_take_key 和 runtime/home_layout.gd，这里只管界面。
const Config = preload("res://runtime/game_config.gd")
const HomeLayout = preload("res://runtime/home_layout.gd")

## 房子升级（2026-11-11 主管定：升级要有成就感）：木工坊升级那一行写这一级加什么；升级好了的提示；
## 升级后第一次回家，镜头依次停在 stops（世界坐标）再回到人身上，同时出 text。
const UPGRADE_PREVIEW := {1: "东边加一间厨房", 2: "后面加一排房间（主卧、配偶房、脱衣间、浴室）", 3: "加楼梯和一整层二楼"}
const UPGRADE_TEXT := {
	1: "房子升到 1 级：东边加了一间厨房，料理台升到 1 级（能用平底锅、蒸笼）。回家看看吧。",
	2: "房子升到 2 级：后面加了一排房间——主卧、配偶房、脱衣间、浴室，床已经搬进主卧；料理台升到 2 级（能用烤箱、砂锅）。",
	3: "房子升到 3 级：起居室西北角多了楼梯，楼上一整层，还摆好了一套书桌椅；料理台升到 3 级（能用甜品台）。",
}
const TOUR := {
	1: {"stops": [Vector2(392, 112)], "text": "东边是新厨房。"},
	2: {"stops": [Vector2(152, 104), Vector2(392, 216)], "text": "后面是新盖的主卧、配偶房、脱衣间和浴室，床已经搬进主卧了。"},
	3: {"stops": [Vector2(64, 216)], "text": "西北角是新楼梯，上楼看看吧。"},
}

## 家园的错误提示（farm.gd 的 _error_text_zh 先查这里，免得和别的玩法挤在同一行）。
const ERRORS := {
	"decor_behind_wall": "这一排被前面的墙挡住，摆了看不见。",
	"storage_out_of_reach": "走到储物箱旁边再存取。",
	# 座位（2026-11-12）
	"seat_taken": "有人坐着。",
	"seat_out_of_reach": "再走近一点才能坐。",
	"seat_in_use": "有人坐在上面，等人起来再收。",
	"no_seat": "这里没有能坐的地方。",
}

## 布置菜单的分类（2026-11-11 主管定）：[分类, 名字]。落地、地毯、挂墙、桌上小件按摆放层分，墙纸、地板整屋换。
const CATEGORIES := [["floor", "落地家具"], ["rug", "地毯"], ["wall", "挂墙"], ["top", "桌上小件"], ["wallpaper", "墙纸"], ["flooring", "地板"]]
const LAYER_NAMES := {"floor": "落地", "rug": "地毯", "wall": "挂墙", "top": "桌上"}


static func category_of(id: String) -> String:
	match str(Config.DECOR.get(id, {}).get("place", "")):
		"wall": return "wallpaper"
		"floor": return "flooring"
		"indoor": return HomeLayout.layer_of(Config.decor_kind(id))
	return ""


## 背包里这一类有的（quantities：编号 → 件数），按名字排。
static func items_in(category: String, quantities: Dictionary) -> Array:
	var out: Array = []
	for id in quantities:
		if int(quantities[id]) > 0 and category_of(str(id)) == category: out.append(str(id))
	out.sort_custom(func(a, b): return str(Config.DECOR[a].name) < str(Config.DECOR[b].name))
	return out


## 菜单里一件家具的按钮字：名字、摆在哪一层、占地、能不能转、有几件。
static func item_label(id: String, count: int) -> String:
	var size := Config.decor_size(id)
	var turn := Loc.t("ui.home.turnable") if Config.decor_dirs(id).size() > 1 else ""
	var layer := category_of(id)
	var layer_name := Loc.t("ui.home.layer." + layer) if layer in ["floor", "rug", "wall", "top"] else ""
	return Loc.t("ui.home.item_label", {"name": str(Config.DECOR[id].name), "layer": layer_name, "w": size.x, "h": size.y, "turn": turn, "count": count})


static func value_of(item: String, dir: String) -> String:
	return item if dir == "down" else item + "@" + dir


static func place_args(value: String, x: int, y: int) -> Dictionary:
	var args := {"item_id": Config.decor_item(value), "x": x, "y": y}
	if Config.decor_dir(value) != "down": args.dir = Config.decor_dir(value)
	return args


## 撤销记录（2026-11-11 主管定“撤销上一步”）：只在这一趟游戏里记（不进存档），最多 UNDO_LIMIT 条。
## place：{type, to: {x, y, value, area}}；take：{type, from: {…}}；move：{type, from, to}；style：{type, slot, old, new}（old、new 为空是默认的墙、地）。
const UNDO_LIMIT := 20


## 撤销这一步要在哪一层（"" 表示家里哪层都行）。
static func undo_area(entry: Dictionary) -> String:
	match str(entry.get("type", "")):
		"place", "move": return str(entry.to.area)
		"take": return str(entry.from.area)
	return ""


## 撤销这一步要按顺序发的命令：[[命令, 参数], …]。挪到另一层的撤销只把它收回背包（人不能同时在两层）。
static func undo_commands(entry: Dictionary) -> Array:
	match str(entry.get("type", "")):
		"place": return [["decor_take", _take_args(entry.to)]]
		"take": return [["decor_place", place_args(str(entry.from.value), int(entry.from.x), int(entry.from.y))]]
		"move":
			var steps: Array = [["decor_take", _take_args(entry.to)]]
			if str(entry.from.area) == str(entry.to.area): steps.append(["decor_place", place_args(str(entry.from.value), int(entry.from.x), int(entry.from.y))])
			return steps
		"style":
			if str(entry.old) == "": return [["decor_style", {"item_id": "", "slot": str(entry.slot)}]]
			return [["decor_style", {"item_id": str(entry.old)}]]
	return []


static func _take_args(at: Dictionary) -> Dictionary:
	return {"x": int(at.x), "y": int(at.y), "layer": HomeLayout.layer_of(Config.decor_kind(str(at.value)))}


static func undo_text(entry: Dictionary) -> String:
	var piece: Dictionary = entry.get("to", entry.get("from", {}))
	var name := str(Config.DECOR.get(Config.decor_item(str(piece.get("value", ""))), {}).get("name", ""))
	match str(entry.get("type", "")):
		"place": return Loc.t("ui.home.undo_place", {"name": name})
		"take": return Loc.t("ui.home.undo_take", {"name": name})
		"move": return Loc.t("ui.home.undo_move", {"name": name})
		"style": return Loc.t("ui.home.undo_style", {"kind": Loc.t("ui.home.style_wall" if str(entry.slot) == "wall" else "ui.home.style_floor")})
	return Loc.t("ui.home.undo_default")

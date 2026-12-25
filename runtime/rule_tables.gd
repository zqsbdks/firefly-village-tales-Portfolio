extends RefCounted
## 规则表的统一读表入口（2026-11-15 规则表统一，主管定；用户：“以后我只需要看这个总览表，就能知道所有了”）。
## 表目录 config/rules_index.json 列出全部规则表（各管什么、读表模块在哪、对应总览哪一页）；能写成数字或条件的规则都在表里，
## 代码只留计算公式。写法同 runtime/world_objects.gd、runtime/map_rules.gd：第一次用时读进来、记住，拿到的只读别改。
## JSON 里的整数读进来是小数：要按整数用（或进存档指纹、和原来的常量逐字节比）的，取的时候用 whole() 转回整数。
const INDEX := "res://config/rules_index.json"
const WEATHER := "res://config/weather.json"
const BALANCE := "res://config/balance.json"
const MINE := "res://config/mine_rules.json"
const FISHING_FEEL := "res://config/fishing_feel.json"
const BATTLE := "res://config/battle_rules.json"
const REWARDS := "res://config/reward_rules.json"
const INSECTS := "res://config/insect_rules.json"
const GAME := "res://config/game_rules.json"
const FISHING_GEAR := "res://config/fishing_gear.json"
const STORY := "res://config/story_rules.json"
const CONTROL_FEEL := "res://config/control_feel.json"
const VILLAGER_EMOTES := "res://config/villager_emotes.json"
const BOAT_TRADER := "res://config/boat_trader.json"

static var _docs := {}


static func doc(path: String) -> Dictionary:
	if not _docs.has(path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_docs[path] = data if data is Dictionary else {}
	return _docs[path]


static func index() -> Dictionary:
	return doc(INDEX)


static func weather() -> Dictionary:
	return doc(WEATHER)


static func balance() -> Dictionary:
	return doc(BALANCE)


static func mine() -> Dictionary:
	return doc(MINE)


static func fishing_feel() -> Dictionary:
	return doc(FISHING_FEEL)


## 砍、敲、割的打击手感（2026-11-15，ui/clear_farm/hit_feel.gd、ui/components/impact_fx.gd 读）
static func hit_feel() -> Dictionary:
	return doc("res://config/hit_feel.json")


static func presentation() -> Dictionary:
	return doc("res://config/presentation.json")


static func battle() -> Dictionary:
	return doc(BATTLE)


static func rewards() -> Dictionary:
	return doc(REWARDS)


static func insects() -> Dictionary:
	return doc(INSECTS)


static func game() -> Dictionary:
	return doc(GAME)


static func fishing_gear() -> Dictionary:
	return doc(FISHING_GEAR)


static func story() -> Dictionary:
	return doc(STORY)


## 操作手感（走跑速度、擦角滑入、工具输入缓冲），只有界面读。
static func control_feel() -> Dictionary:
	return doc(CONTROL_FEEL)


## 村民头顶气泡什么时候冒（只有界面读，读表模块 ui/clear_farm/npc_emotes.gd）。
static func villager_emotes() -> Dictionary:
	return doc(VILLAGER_EMOTES)


static func boat_trader() -> Dictionary:
	return whole(doc(BOAT_TRADER))


## 表里键名同原来常量的一节：按表的 float_fields[名]（"*" 表示整节都是小数）还原类型，其余整数值换回整数。
static func typed_const(table: Dictionary, name: String) -> Variant:
	var fields: Array = table.get("float_fields", {}).get(name, [])
	return typed(table.get(name), fields, "*" in fields)


## 同 whole()，但 float_fields 里列的字段（和它下面的数组、字典）照小数用：给原来整数、小数混着写的表还原类型
## （JSON 读进来都是小数，分不出 1 和 1.0）。表里写明自己的 float_fields。
static func typed(value: Variant, float_fields: Array, as_float: bool = false) -> Variant:
	if value is float or value is int:
		return float(value) if as_float else whole(value)
	if value is Array:
		var out := []
		for v in value: out.append(typed(v, float_fields, as_float))
		return out
	if value is Dictionary:
		var out := {}
		for k in value: out[k] = typed(value[k], float_fields, as_float or str(k) in float_fields)
		return out
	return value


## 整份深拷贝，并把整数值的小数（55.0）换回整数（55）；带小数的照旧是小数。
## 只用在表里写的本来就是整数的地方（数量、天数、权重……），几率、倍数这些小数照原样取。
static func whole(value: Variant) -> Variant:
	if value is float and is_finite(value) and value == floor(value): return int(value)
	if value is Array:
		var out := []
		for v in value: out.append(whole(v))
		return out
	if value is Dictionary:
		var out := {}
		for k in value: out[k] = whole(value[k])
		return out
	return value

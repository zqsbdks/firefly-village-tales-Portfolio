extends RefCounted
## 文本本地化（2026-11-10，路线图 M0-03 文本接口）：玩家看得到的文字按稳定文本键从 config/localization/ 的表里取，
## 简中是源语言，英文、日文缺译时回退简中；占位符 {名字} 换成参数。键名、占位符规范见 docs/systems/文本与输入接口.md。
## 两种取法：
##   t(键, 参数)            —— 文字只在表里（新接的界面用这个）。
##   wrap(键, 中文, 参数)    —— 中文还写在代码里（逐步迁移用）：当前是简中就直接用代码里的中文，别的语言查表，查不到用中文。
## 输入占位符 {interact}、{key:interact} 不在这里换，由界面层 InputBindings.fill 换成当前键位（参数名不许和动作 ID 重名，检查器会查）。
## 这里只管文字，不碰存档；当前语言由界面从 settings.cfg 读出后 set_language。

const Insight = preload("../core/battle_insight.gd")
const INDEX_PATH := "res://config/localization/index.json"
const SOURCE := "zh"

static var language := SOURCE
static var _content_keys := {} # 旧资料中只有中文名称的展示字段 → 稳定文本键
static var _habit_keys := {} # 物种习性可能和机制通用名不同
static var _entries := {}       # 文本键 -> {"zh": …, "en": …, "ja": …, …}
static var _languages := []     # [{"id": "zh", "name": "简体中文"}, …]
static var _loaded := false
## 运行时查不到的键（只记不报警告：测试运行器把 WARNING 算失败；检查器和测试读这个表）。
static var missing := {}


static func load_tables(force := false) -> void:
	if _loaded and not force: return
	_loaded = true
	_entries.clear()
	_content_keys.clear()
	_habit_keys.clear()
	# 中文编辑可改展示文案；物种资料里的旧称始终按机制原名定位到同一个键。
	for id in Insight.PASSIVES:
		_habit_keys[Insight.PASSIVES[id][0]] = "battle.passive.%s.name" % id
	_languages = [{"id": SOURCE, "name": "简体中文"}]
	var index = _read_json(INDEX_PATH)
	if not index is Dictionary: return
	if index.get("languages") is Array and not index.languages.is_empty(): _languages = index.languages.duplicate(true)
	for name in index.get("tables", []):
		var table = _read_json(INDEX_PATH.get_base_dir().path_join(str(name)))
		if table is Dictionary and table.get("entries") is Dictionary:
			for key in table.entries:
				if table.entries[key] is Dictionary:
					_entries[str(key)] = table.entries[key]
					if str(key).begins_with("content.") or str(key).begins_with("battle.insect."):
						_content_keys[table.entries[key].zh] = str(key)


static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path): return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## 只用于原件的展示字段，保留用中文匹配规则、查图和存档的原值。
static func content(source: String) -> String:
	if language == SOURCE: return source
	load_tables()
	return t(_content_keys[source]) if _content_keys.has(source) else source


## 只接收物种原名。个体昵称在调用前分流，绝不按字面猜测是否需要翻译。
static func insect(species: String) -> String:
	if species.is_empty(): return ""
	if species.ends_with("（异色）"):
		return t("insect.shiny", {"name": insect(species.trim_suffix("（异色）"))})
	var key := "battle.insect.u" + species.to_utf8_buffer().hex_encode()
	return t(key) if has(key) else species


static func habit(source: String) -> String:
	if source.is_empty(): return ""
	load_tables()
	return t(_habit_keys.get(source, "insect.habit.u" + source.to_utf8_buffer().hex_encode()))


static func insect_element(source: String) -> String:
	var key := "insect.element.u" + source.to_utf8_buffer().hex_encode()
	return t(key) if has(key) else source


static func amber_part(part: String) -> String:
	return t("insect.part.u" + part.to_utf8_buffer().hex_encode())


static func languages() -> Array:
	load_tables()
	return _languages.duplicate(true)


static func language_ids() -> Array:
	return languages().map(func(l): return str(l.id))


## 换语言；不认识的语言不换，返回 false。
static func set_language(id: String) -> bool:
	load_tables()
	if not id in language_ids(): return false
	language = id
	return true


static func has(key: String) -> bool:
	load_tables()
	return _entries.has(key)


## 某个键在某种语言下有没有译文（检查、测试用）。
static func translated(key: String, lang: String) -> bool:
	load_tables()
	return str(_entries.get(key, {}).get(lang, "")) != ""


## 按键取当前语言的文字；缺译回退简中；键不存在时写成【键】并记进 missing，方便一眼看出漏了。
static func t(key: String, args: Dictionary = {}) -> String:
	load_tables()
	if not _entries.has(key):
		missing[key] = true
		return format("【%s】" % key, args)
	var entry: Dictionary = _entries[key]
	var text := str(entry.get(language, ""))
	if text == "": text = str(entry.get(SOURCE, ""))
	return format(text, args)


## 代码里还写着中文的地方：简中直接用代码里的中文；其他语言查表，缺译或没这个键都回退代码里的中文。
static func wrap(key: String, zh: String, args: Dictionary = {}) -> String:
	if language == SOURCE: return format(zh, args)
	load_tables()
	var text := str(_entries.get(key, {}).get(language, ""))
	return format(text if text != "" else zh, args)


## 带数量的文字：英文等有单复数的语言，count 为 1 且表里有“键@one”时用它，否则用原键。
static func plural(key: String, count: int, args: Dictionary = {}) -> String:
	var all := args.duplicate()
	all["count"] = count
	if count == 1 and has(key + "@one") and translated(key + "@one", language): return t(key + "@one", all)
	return t(key, all)


## 占位符 {名字} 换成参数（只换给了的参数，别的花括号原样留着给输入层）。
static func format(text: String, args: Dictionary) -> String:
	if args.is_empty() or not "{" in text: return text
	var out := ""
	var start := 0
	while start < text.length():
		var opening := text.find("{", start)
		if opening < 0: break
		var closing := text.find("}", opening + 1)
		if closing < 0: break
		var key := text.substr(opening + 1, closing - opening - 1)
		out += text.substr(start, opening - start) + str(args.get(key, text.substr(opening, closing - opening + 1)))
		start = closing + 1
	return out + text.substr(start)


## 文字里用到的命名占位符（不含 {key:…} 这种输入占位）。
static func placeholders(text: String) -> Array:
	var out := []
	var re := RegEx.new()
	re.compile("\\{([a-z][a-z0-9_]*)\\}")
	for m in re.search_all(text):
		if not m.get_string(1) in out: out.append(m.get_string(1))
	return out

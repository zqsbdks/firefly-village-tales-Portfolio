extends RefCounted
## 给虫子取的名字（2026-11-16 用户：“还要加一个给虫子取名字的功能”）。只管规则，不读文件、不碰存档。
## 存法：存档里一张按虫的编号记的表 insect_names {虫编号: 名字}（和打法熟练度 insect_training 同一种存法）。
##   虫搬箱子、放进虫包、装回笼子、进养蛊瓮，编号都不变，名字跟着走；融合出来的是新编号，名字要另取（能点一下沿用原来两只的）。
##   虫没了（放走、卖掉、送人、融合掉、养蛊输掉、押输），名字跟着从表里清掉（pruned）。
##   表里有这只虫的编号、名字是空的：问过了，玩家没取（或者取了又清空）；表里没有这只虫：还没问过。
##   旧档没有这张表，照常读。
## 规则：最长 6 个汉字或 12 个英文字母（汉字、假名这些宽字算 2，英文字母、数字算 1，合计不超过 12）；
##   去掉首尾空格（全角空格也算）和换行、制表这些控制符；去完是空的就是不取名。
## 名字是玩家输入的字，不进文本表。

const MAX_WIDTH := 12
const MAX_ENTRIES := 8192 ## 表里最多记多少只（读档时拦坏档用）
const MAX_BATCH := 64 ## 一次最多给多少只取名（第一次放进虫箱时合成一张列表）
## 这些命令之后清一遍名字表（虫可能离开：放走、融合、开瓮、供奉、换虫、捐虫、打完押输；过夜兜底）
const PRUNE_AFTER := ["sleep", "insect_release", "insect_fuse", "insect_unfuse", "gu_open", "altar_offer", "insect_trade", "museum_donate_insect", "battle_finish", "match_concede"]


## 整理玩家输入的名字：去掉控制符和首尾空格。
static func clean(text: String) -> String:
	var out := ""
	for k in text.length():
		var code := text.unicode_at(k)
		if code < 32 or code == 127: continue
		out += text[k]
	while out.length() > 0 and (out[0] == " " or out[0] == "　"): out = out.substr(1)
	while out.length() > 0 and (out[out.length() - 1] == " " or out[out.length() - 1] == "　"): out = out.substr(0, out.length() - 1)
	return out


## 名字有多宽：宽字算 2，英文字母、数字、半角符号算 1。
static func width(text: String) -> int:
	var total := 0
	for k in text.length(): total += 1 if text.unicode_at(k) < 128 else 2
	return total


## 整理过的名字合不合规（空的也合规：就是不取名）。
static func fits(text: String) -> bool:
	return width(text) <= MAX_WIDTH


## 把太长的名字从后面截到合规（输入框边打边截用）。
static func trimmed(text: String) -> String:
	var out := clean(text)
	while width(out) > MAX_WIDTH: out = out.substr(0, out.length() - 1)
	return out


## 输入框边打边截：只按宽度从后面截，不动空格（中间要能打空格）。
static func clipped(text: String) -> String:
	var out := text
	while width(out) > MAX_WIDTH: out = out.substr(0, out.length() - 1)
	return out


## 读档时核对整张表。
static func valid_book(value: Variant) -> bool:
	if not value is Dictionary or value.size() > MAX_ENTRIES: return false
	for id in value:
		if not id is String or id.is_empty(): return false
		var given = value[id]
		if not given is String or clean(given) != given or not fits(given): return false
	return true


## 这只虫取的名字，没取是空的。
static func of(book: Variant, id: String) -> String:
	return str(book.get(id, "")) if book is Dictionary else ""


## 只留还在的虫（alive：{虫编号: true}）。没有要清的就原样返回，不另造一张表。
static func pruned(book: Variant, alive: Dictionary) -> Dictionary:
	if not book is Dictionary: return {}
	var gone := []
	for id in book:
		if not alive.has(id): gone.append(id)
	if gone.is_empty(): return book
	var kept: Dictionary = book.duplicate(true)
	for id in gone: kept.erase(id)
	return kept


## 问过这只虫要不要取名没有。
static func asked(book: Variant, id: String) -> bool:
	return book is Dictionary and book.has(id)


## 显示用的名字：取了名字用名字，没取用虫种名。
static func shown(nick: String, species_name: String) -> String:
	return nick if nick != "" else species_name

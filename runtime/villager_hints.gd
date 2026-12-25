extends RefCounted
## 村民提示台词（2026-11-13，和玩家体验会话的手记“想做的事”编号表对齐）。
## 条件在会话的 talk 里判断（runtime/game_session.gd 的 _villager_tip，存档 villager_hints 记说过的）；
## 手记那边（玩家体验会话）看到聊过天、条件成立就记进“想做的事”。
## 文字在文本表 config/localization/hint.json 的 hint.<编号>（村民会话写·暂定）。
const Loc = preload("res://runtime/localization.gd")

## 编号 → 说这句的村民
const SPEAKERS := {
	"rod": "npc.hamano_shokichi",
	"pet": "npc.tadokoro_sumie",
	"furniture": "npc.morita_tetsuo",
	"old_mine": "npc.kurokawa_genzo",  ## 进铁匠铺时界面说（聊天不说）
	"barn": "npc.tadokoro_sumie",
	"bug_tools": "npc.sakaki_reiji",
	"breeding": "npc.sakaki_reiji",
	"fertilize": "npc.matsubara_rio",  ## 收获过后进杂货店时界面说（聊天不说）
}


## 超自然虫的村民传说（2026-11-13，虫子会话 docs/gameplay/超自然虫.md 第三节）：修好惊蛰宫后山小祠（ruin_11）后，
## 和这几位聊天时讲起，只说一半、不直说条件。编号 → [虫名, 说的人]；文字 hint.legend.<编号>。
## 每段第一次聊到必说（记进存档 villager_hints 的 legend.<编号>），之后偶尔再提；那种虫捉到了就不再说。
const LEGENDS := {
	"fox": ["狐火甲", ["npc.katayama_tatsuo"]],  ## 风铃巷的老人，常在地藏小祠
	"kappa": ["河童水虫", ["npc.nomura_momo", "npc.matsubara_yota", "npc.kashiwagi_suzu"]],  ## 孩子们
	"frost": ["霜蝶", ["npc.asakura_chinatsu"]],  ## 神社的人
	"lantern": ["灯笼蛾", ["npc.asakura_masaomi"]],  ## 神社宫司，讲祭典提灯
	"lava": ["熔岩甲", ["npc.hayase_seiichi"]],  ## 常去泡汤的护林员
	"crystal": ["晶石蝎", ["npc.kurokawa_genzo"]],
}


static func line(id: String) -> String:
	if id.begins_with("legend.") and LEGENDS.has(id.substr(7)): return Loc.t("hint." + id)
	return Loc.t("hint." + id) if SPEAKERS.has(id) else ""


## 存档 villager_hints 里认得的编号
static func known(id: String) -> bool:
	return SPEAKERS.has(id) or (id.begins_with("legend.") and LEGENDS.has(id.substr(7)))


## 这位村民能讲的传说：caught 是已捉到的虫名（不再讲），told 是讲过的。返回 [编号（带 legend.）, 是否第一次]，没有就空。
static func legend_for(npc: String, caught: Array, told: Dictionary) -> Array:
	var again := ""
	for id in LEGENDS:
		if not npc in LEGENDS[id][1] or str(LEGENDS[id][0]) in caught: continue
		if not told.has("legend." + id): return ["legend." + id, true]
		if again == "": again = "legend." + id
	return [again, false] if again != "" else []


## 和 npc 聊天时：ready 是条件已成立的编号，told 是已经记过（说过）的编号。返回要说的那句的编号，没有就空。
static func pick(npc: String, ready: Array, told: Dictionary) -> String:
	for id in SPEAKERS:
		if SPEAKERS[id] == npc and id in ready and not told.has(id):
			return id
	return ""

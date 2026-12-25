extends RefCounted
## 主线（2026-11-07，设计见 docs/gameplay/主线设计.md）：开场、惊蛰宫逐处修复的过场和线索、爷爷奶奶的笔记、各图能查看的石刻旧记、
## 两社联合祭典（普通结局）、《风物志的最后一页》（隐藏结局，村长来农场找你）、三年生活评价。
## 原台词照《世界观与主线剧情》V1.1 的方向和知识边界编写；运行时读取 data/dialogue_polish/story_text.json 的逐句润色稿。
## 润色稿为开发定（用户 2026-11-09 授权），本文件保留原句作追溯与缺项回退：
## 线索只给零碎记录和猜想，不说出神明的真相；不写异虫（用户 2026-11-07 改口不做异虫）。
## 这里只放资料和不改存档的计算；存档里的记录在会话 s.main_story：{"seen": {场景: 第几天}, "lore": {线索: 第几天}, "evaluation": {...}}。

## 2026-11-15 规则表统一第二轮：修复的额外前置、会叫的虫、古物说明牌、三年评价纪念品在 config/story_rules.json 的 main_story。
const RuleTables = preload("rule_tables.gd")
const StoryText = preload("res://runtime/story_text.gd")
const Grandparents = preload("res://runtime/grandparents.gd")

const DEADLINE := 336          # 档案 §2：修复期限 336 天（第 3 年冬 28 日），超时也能修
const EVALUATION_DAY := 337    # 世界观 §七.4：第 4 年春 1 日村长来农场做三年生活评价
const REACH := 28.0
const T := 16.0
const MAYOR := "npc.fujino_sohei"
const KEEPER := "npc.kuze_moriichi"
const MIKO := "npc.kuze_kozumi"
const PRIEST := "npc.asakura_masaomi"
const JOINT := "festival.joint_festival"
const SEASONS := ["spring", "summer", "autumn", "winter"]
const SEASON_NAMES := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
const SCENES := ["opening", "joint", "evaluation", "hidden", "shrine"]

## 11 处废墟（档案 §2 的顺序，都在御岳东半边）：board 是废墟前能走的格（立木牌），cells 是色块范围 [x, y, 宽, 高]（格）。
## 修好后换成画好的修好建筑图；ground 的三处本来就是能走的地面（参道、庭院、石灯笼列），没修好时盖一张废墟地面图，修好后撤掉。不改哪里能走。
const RUINS := {
	"ruin_01": {"name": "山门", "board": [105, 58], "cells": [[102, 51, 4, 7], [110, 51, 4, 7]]},
	"ruin_02": {"name": "断阶参道", "board": [104, 49], "cells": [[105, 40, 6, 11]], "ground": true},
	"ruin_03": {"name": "拜殿", "board": [101, 35], "cells": [[100, 27, 15, 8]]},
	"ruin_04": {"name": "本殿", "board": [99, 26], "cells": [[98, 15, 18, 11]]},
	"ruin_05": {"name": "西回廊", "board": [93, 30], "cells": [[88, 16, 5, 19]]},
	"ruin_06": {"name": "东回廊", "board": [121, 30], "cells": [[122, 16, 4, 18]]},
	"ruin_07": {"name": "钟楼", "board": [133, 29], "cells": [[129, 20, 9, 9]]},
	"ruin_08": {"name": "宝物殿", "board": [80, 25], "cells": [[79, 18, 8, 7]]},
	"ruin_09": {"name": "庭院", "board": [124, 48], "cells": [[119, 41, 12, 7]], "ground": true},
	"ruin_10": {"name": "石灯笼列", "board": [98, 38], "cells": [[99, 36, 18, 4]], "ground": true},
	"ruin_11": {"name": "后山小祠", "board": [123, 7], "cells": [[122, 2, 6, 5]]},
}
const RUIN_AREA := "misake"

## 修好每处给的线索（拜殿、钟楼、后山小祠给奶奶的旧笔记）。
const RUIN_GIFTS := {
	"ruin_01": "clue.ruin_01", "ruin_02": "clue.ruin_02", "ruin_03": "note.grandma_1", "ruin_04": "clue.ruin_04",
	"ruin_05": "clue.ruin_05", "ruin_06": "clue.ruin_06", "ruin_07": "note.grandma_2", "ruin_08": "clue.ruin_08",
	"ruin_09": "clue.ruin_09", "ruin_10": "clue.ruin_10", "ruin_11": "note.grandma_3",
}

## 修好时多给的线索（2026-11-12，主管定的修复回报；文字暂定，等文本会话润色）：西回廊补全的壁画下半截、后山小祠对上拓片的碑文。
const RUIN_GIFTS_MORE := {"ruin_05": ["clue.ruin_05_lower"], "ruin_11": ["clue.ruin_11_stele"]}

## 修复的额外前置（2026-11-12 主管定，全部暂定）。档案 §2 的材料、金币、试炼层数一个不动（修复表在存档指纹里）；这里加的在会话层判断，
## 已经修好的处不追加。依据：世界观 V1.1 第三节 3“修复也涉及特殊任务、古代遗物和历史线索”、第八节 1“修复神社、向虫神献祭、通过地下试炼”。
## 方案见 reports/story_audit_20261111/修复阻碍与回报方案.md，定案见 docs/gameplay/主线设计.md 第六节。
## relic 古代遗物：打赢试炼之窟第 trial 层的考验者，由他交给你；altar 献祭：供齐这一座祭坛；altars：五座里供齐 count 座；
## lore 历史线索：看过这几处石刻；task 特殊任务：cages 带三种会叫的虫给小澄看，yard 赢三场村民斗虫，lamps 问过三户捐灯人家。
static var RUIN_NEEDS: Dictionary = RuleTables.whole(RuleTables.story().main_story.RUIN_NEEDS)
static var CAGE_SINGERS: Array = RuleTables.story().main_story.CAGE_SINGERS
const CAGE_KINDS := 3
const YARD_WINS := 3                # 赢几场村民斗虫，孩子们才肯回庭院
const LAMP_CLUE := "clue.ruin_10"   # 石灯笼底座的名字：修复前就能在地图上查看，看过才知道去问谁
const LAMP_FAMILIES := {"matsubara": "松原", "tadokoro": "田所", "katayama": "片山"}
const TASKS := ["cages", "yard", "lamp_matsubara", "lamp_tadokoro", "lamp_katayama"]   # 存档 main_story.tasks 的键

## 宝物殿陈列（2026-11-12 主管定要做，全部暂定）：试炼之窟出的古物（Config.TRIAL_RELICS）每种放一件进宝物殿，
## 佐伯史郎给每件写一张说明牌（下面的字是他的口吻：只写看得到的，猜想就说是猜想；不碰泉的来历。等文本会话润色）。
## 在宝物殿室内的“台座前”按 E；存档 main_story.relics = {物品编号: 放进去的日子}。室内把古物摆出来的画面还缺图。
const TREASURY_AREA := "temple_treasury"
const TREASURY_POINT := "台座前"
const TREASURY_KEEPER := "npc.saeki_shiro"
const TREASURY_THANKS := 10         # 每放一件，佐伯史郎的好感加这么多（暂定）
static var RELIC_NOTES: Dictionary = RuleTables.story().main_story.RELIC_NOTES

## 线索和笔记。有 area、at 的是地图上能查看的点（格坐标，走近按 E）；没有的是剧情里交给你的。
## 全部旧记：下面主线原有的（BASE_LORE）加上祖父母线的散页、照片、回忆、遗物、菜谱（runtime/grandparents.gd，2026-11-12）。
static var LORE := _all_lore()
static func _all_lore() -> Dictionary:
	var out := BASE_LORE.duplicate(true)
	out.merge(Grandparents.LORE)
	return out
const BASE_LORE := {
	"note.grandpa_1": {"title": "爷爷的观察笔记·一", "kind": "note", "text": "流萤村的虫子比别处多，种类也杂。蝉时雨森林里的锹形虫，个头普遍比山外的大一圈。我总觉得这里的虫和地下的水脉有些关系，可惜说不出道理来。"},
	"note.grandpa_2": {"title": "爷爷的观察笔记·二", "kind": "note", "area": "aoba_gorge", "at": [50, 9], "found": "瀑布后的小洞里塞着一个油纸包，里面是一本旧笔记。",
		"text": "青叶峡石门两边的岩壁上，有很细的刮痕，一道压着一道，像是什么东西一点一点刨出来的，不像水冲的。最宽的一道还没有我的小指宽。门打不开，我只能在外面看。"},
	"note.grandpa_3": {"title": "爷爷的观察笔记·三", "kind": "note", "area": "cicada_forest", "at": [52, 44], "found": "古树根下压着一个生锈的铁盒，里面是一本旧笔记。",
		"text": "古树底下的土里有很多细小的虫道，弯弯曲曲往深处去，挖下去两尺还没到头。下雨前一天，虫道口会渗出水来。我把这事讲给她听，她笑着说，那是惊蛰宫的虫子在干活。"},
	"note.grandma_1": {"title": "奶奶的巫女日记·一", "kind": "note", "text": "来惊蛰宫参拜的人一年比一年少了。守一说，清源神社那边香火旺，大家都往那边去。我不难过。我只是觉得，这里供着的，一定不是坏的神。"},
	"note.grandma_2": {"title": "奶奶的巫女日记·二", "kind": "note", "text": "敲完晚钟，后山的虫子会一起叫起来，像在回答。守一说是凑巧。我记下来了：春天叫得最响，冬天也有几声。"},
	"note.grandma_3": {"title": "奶奶的巫女日记·三", "kind": "note", "text": "今天辞了巫女的差事，要嫁到村东的农场去了。临走前去后山小祠拜了拜。老人们说，大旱那年大家在这里求了七天的雨，一滴也没下；后来泉水自己冒了出来。我不知道泉水是谁给的。可我总觉得，有谁在帮我们。"},
	"clue.ruin_01": {"title": "山门柱上的刻字", "kind": "clue", "text": "山门木柱阴面隐约雕有数行旧字，历经风雨剥蚀只勉强辨出半截：“……春雷一响，百虫皆醒，田里的水也就满了……”"},
	"clue.ruin_02": {"title": "参道石缝里的木牌", "kind": "clue", "text": "参道的石阶缝里卡着一块巴掌大的旧木牌，一面画着两只顶角的虫，另一面写着“奉纳 惊蛰宫”。小澄说，从前村里斗虫赢了的人，要上山来献一块这样的牌子。"},
	"clue.ruin_04": {"title": "本殿梁上的木牌", "kind": "clue", "text": "本殿主梁高处悬下一块熏得乌黑的陈木匾，残留墨色仅认得出只字片语：“旱年……祈雨于此……七日……无应……”其余字痕皆被木虫蛀散。"},
	"clue.ruin_05": {"title": "西回廊的壁画", "kind": "clue", "text": "回廊墙上有一幅褪了色的壁画：田里的人抬头望天，天上一片云也没有。画的下半截剥落了，看不出后来怎样。"},
	"clue.ruin_06": {"title": "东回廊的虫笼", "kind": "clue", "text": "柱子上挂着一排竹编的小虫笼，是从前村里人供奉的。最老的一只已经发黑，笼底垫着一片干透的稻叶，写着“愿虫安，愿田丰”。"},
	"clue.ruin_08": {"title": "刻着水纹的石钥匙", "kind": "clue", "text": "宝物殿的台座上放着一把石钥匙，柄上刻着水纹。守一说，老辈人只交代过“好好收着”，没人说得清它是开什么的。钥匙上的水纹，和青叶峡那道石门上的花纹很像。"},
	"clue.ruin_09": {"title": "庭院的斗虫格", "kind": "clue", "text": "庭院一角的老石板上刻着方方正正的格子线，边上磨得发亮。守一说，他小时候，这里一到傍晚就围满了斗虫的人。"},
	"clue.ruin_10": {"title": "石灯笼底座的名字", "kind": "clue", "area": "misake", "at": [108, 38], "text": "每盏石灯笼的底座上都刻着捐灯人家的名字，好几家现在村里还在：松原、田所、片山……最旧的几盏，名字已经认不出了。"},
	"clue.ruin_05_lower": {"title": "西回廊壁画的下半截", "kind": "clue", "text": "补绘复原的下半幅画面显露出来：喷涌泉口周围密密麻麻绘着无数细虫环拱成圈；远处村民俱跪在清泉正前方低头俯首，全幅不着一个字。"},
	"clue.ruin_11_stele": {"title": "后山小祠的碑文", "kind": "clue", "text": "拿取的碑拓恰与后山小祠残碑暗暗吻合，补全了前头半段碑文：“……岁大旱，村人祈雨于此，凡七日……”然而往后竟是一整片素平石面，不似风蚀剥脱，反倒像从初便故意留白未刻。"},
	"stone.gate_stele": {"title": "山门外的旧石碑", "kind": "stone", "area": "misake", "at": [100, 58], "text": "斜倒在深草里的老石碑，表面刻痕依然清楚可辨：“惊蛰宫，奉虫神。春雷动，百虫出，以祈五谷。”碑尾所落年号，村中早已无人识得。"},
	"stone.spring_legend": {"title": "泉眼边的木牌", "kind": "stone", "area": "misake", "at": [58, 31], "text": "泉眼旁立着的木案内牌工整写着：“清源神社·泉之由来：古时大旱，村人跪于泉前祈祷，泉水之神降下清泉，救活一村之人。自此世代奉泉。”"},
	"stone.sacred_tree": {"title": "神木下的石碑", "kind": "stone", "area": "misake", "at": [48, 34], "text": "神木根旁残碑仅仅幸存了寥寥数个残字：“……旱……七日……泉涌……”千夏悄悄讲，神社旧档库卷宗里同样只存下这几个单字。"},
	"stone.warning": {"title": "警示石刻", "kind": "stone", "area": "underground_stream", "at": [59, 22], "text": "石壁刻下一行端严警示：“此水养一村之命。勿入，勿污，勿改其道。”下方隐约尚有数行小字，悉数被地下流水岁月冲平了。"},
	"stone.tunnels": {"title": "洞厅的刮痕", "kind": "stone", "area": "underground_stream", "at": [70, 50], "text": "洞壁上布满细密的刮痕，一层压着一层。越往里，刨挖的纹路越大、越深，看起来不像是水冲出来的。",
		"seen_with": "note.grandpa_2", "extra": "和爷爷笔记里写的、青叶峡石门边的刮痕一模一样。"},
	"stone.source": {"title": "水脉源头", "kind": "stone", "area": "underground_stream", "at": [95, 40], "text": "地下河在这里分成好几股，往西的一股水声最响。按方向看，像是流往清源神社的泉眼。"},
}


static func date_text(day: int) -> String:
	var d := maxi(1, day)
	return "第 %d 年%s %d 日" % [(d - 1) / 112 + 1, SEASON_NAMES[SEASONS[((d - 1) / 28) % 4]], (d - 1) % 28 + 1]


## 离修复期限还剩几天，含今天（2026-11-11：第 336 天当天修完也算如期，原来那天就显示“期限已经过了”）。
static func days_left(day: int) -> int:
	return maxi(0, DEADLINE - day + 1)


static func season_of(day: int) -> String:
	return SEASONS[((maxi(1, day) - 1) / 28) % 4]


## 联合祭典那天：11 处修完的第二天；碰上日历上的节日就往后挪一天（festival_days：{"spring:8": true, ...}）。
static func joint_day(restored_day: int, festival_days: Dictionary) -> int:
	if restored_day < 1: return -1
	var d := restored_day + 1
	while festival_days.has("%s:%d" % [season_of(d), (d - 1) % 28 + 1]): d += 1
	return d


static func board_at(id: String) -> Vector2:
	var b: Array = RUINS[id].board
	return Vector2((float(b[0]) + 0.5) * T, (float(b[1]) + 0.5) * T)


## 站在哪块废墟木牌前（没有为 ""）。
static func board_near(area: String, pos: Vector2) -> String:
	if area != RUIN_AREA: return ""
	var best := ""
	var best_d := REACH
	for id in RUINS:
		var dist := pos.distance_to(board_at(id))
		if dist <= best_d:
			best = id
			best_d = dist
	return best


static func lore_at(id: String) -> Vector2:
	var at: Array = LORE[id].at
	return Vector2((float(at[0]) + 0.5) * T, (float(at[1]) + 0.5) * T)


## 站在哪个能查看的线索点前（没有为 ""）。
static func lore_near(area: String, pos: Vector2) -> String:
	var best := ""
	var best_d := REACH
	for id in LORE:
		var row: Dictionary = LORE[id]
		if str(row.get("area", "")) != area: continue
		var dist := pos.distance_to(lore_at(id))
		if dist <= best_d:
			best = id
			best_d = dist
	return best


## 试炼之窟这一层的考验者第一次打赢时交出的古代遗物（没有为 ""）。
static func relic_of(floor: int) -> String:
	for id in RUIN_NEEDS:
		for need in RUIN_NEEDS[id]:
			if str(need.kind) == "relic" and int(need.trial) == floor: return str(need.name)
	return ""


## 这位村民是哪一户捐灯人家的（不是为 ""）。
static func lamp_family(npc_id: String) -> String:
	for key in LAMP_FAMILIES:
		if npc_id.begins_with("npc.%s_" % key): return str(key)
	return ""


## 特殊任务办成时说的话（暂定，等文本会话润色）。who 是村民的名字，extra：cages 是带来的虫名，lamps 是哪一户。
static func task_lines(task: String, who: String, extra: String = "") -> Array:
	match task:
		"cages":
			return ["%s凑近看了看你带来的虫，一只一只听过去。" % who,
				"%s：%s……都是从前回廊上挂过的。我照着它们的样子把虫笼编回去，等东回廊修好就挂上。" % [who, extra]]
		"lamps":
			return ["你说起石灯笼底座上刻着“%s”。" % extra,
				"%s：那是我们家老辈人捐的灯。等石灯笼列修好，我们家照旧上山添油点灯。" % who]
	return []


## 东回廊修好后这一周小澄挂在回廊的虫（每周一换，暂定按周数轮）。
static func cage_of_week(day: int) -> String:
	return str(CAGE_SINGERS[int((maxi(day, 1) - 1) / 7) % CAGE_SINGERS.size()])


## 线索全文；查看过 seen_with 那条的，多一句。
static func lore_text(id: String, read: Dictionary) -> String:
	var row: Dictionary = LORE.get(id, {})
	if row.is_empty(): return ""
	var text := StoryText.text(str(row.get("found", ""))) + StoryText.text(str(row.text))
	if row.has("seen_with") and read.has(str(row.seen_with)): text += StoryText.text(str(row.extra))
	return text


static func lore_list(read: Dictionary) -> Array:
	var out := []
	for id in LORE:
		if read.has(id): out.append({"id": id, "title": str(LORE[id].title), "kind": str(LORE[id].kind), "day": int(read[id]), "text": lore_text(id, read)})
	out.sort_custom(func(a, b): return int(a.day) < int(b.day) or (int(a.day) == int(b.day) and str(a.id) < str(b.id)))
	return out


# ---------------------------------------------------------------- 过场
static func _say(who: String, name: String, text: String) -> Dictionary:
	return {"t": "say", "who": who, "name": name, "text": StoryText.text(text)}


static func _narr(text: String) -> Dictionary:
	return {"t": "narr", "text": StoryText.text(text)}


static func _scene(title: String, area: String, cast: Array, lines: Array) -> Dictionary:
	return {"npc": "", "heart": 0, "title": title, "backdrop": true, "trigger": {"area": area}, "cast": cast, "lines": lines, "provisional": true}


## 过场数据（和好感剧情同一种格式，story_view 演）。f：会话给的事实，见各段。
static func scene(id: String, f: Dictionary = {}) -> Dictionary:
	if id == "opening": return _opening()
	if id == "shrine": return _shrine()
	if id.begins_with("repair."): return _repair(id.trim_prefix("repair."), f)
	if id == "joint": return _joint(f)
	if id == "hidden": return _hidden(f)
	if id == "evaluation": return _evaluation_scene(f)
	return {}


static func _opening() -> Dictionary:
	return _scene("来到流萤村", "farm", [MAYOR], [
		_narr("第 1 年春 1 日。巴士在樱坂的候车场停下，你拎着行李下了车。"),
		_say(MAYOR, "藤野宗平", "你就是那家的孙子吧？我是流萤村的村长，藤野宗平。一路上辛苦了。"),
		_narr("村长领着你穿过商店街，一路往东走。"),
		_say(MAYOR, "藤野宗平", "你爷爷奶奶走了好些年，农场一直空着。他们留了话，说要把这里交给你。"),
		_narr("农场的草长得比人还高，屋子倒还结实。"),
		_say(MAYOR, "藤野宗平", "先住下来，慢慢收拾。地先用锄头翻一翻，撒上种子，每天记得浇水。收下来的东西放进门口的出货箱，第二天一早就有人来收。"),
		_say(MAYOR, "藤野宗平", "种子和工具在商店街的松原杂货店买。缺什么就到村里来问，大家都很好说话。"),
		_say(MAYOR, "藤野宗平", "还有，山上有座老庙，叫惊蛰宫，荒了好些年了，只剩守庙的久世家爷孙俩。有空可以上去看看。"),
		_say(MAYOR, "藤野宗平", "对了，这封信是他们留给你的。"),
		_narr("信是奶奶的字：“我们没能见你一面。这块地不大，种什么都好，过得自在就好。屋里有你爷爷的笔记，他一辈子都在看虫子。种地、浇水、收拾地这些基础的活儿，我都写在一本手记里了，跟他的笔记收在一块儿，有不懂的就翻翻。”"),
		_narr("桌上果然压着一本旧笔记，封面写着“观察笔记·一”。（线索和笔记可以在惊蛰宫遗址的修复牌里重看）"),
	])


## 初到惊蛰宫（2026-11-09 开发侧加的暂定过场）：第一次走进御岳、一处还没修时，守庙的久世爷孙出来打招呼，说庙的境况和木牌怎么用。
static func _shrine() -> Dictionary:
	return _scene("惊蛰宫", RUIN_AREA, [KEEPER, MIKO], [
		_narr("山路走到头，是一片倒塌的殿宇。石阶裂开了缝，草从缝里长出来。"),
		_say(MIKO, "久世小澄", "啊，有人来了！爷爷，是新搬来的那位吧？村长说过的。"),
		_say(KEEPER, "久世守一", "……我是守这座庙的久世守一，这是我孙女小澄。这里是惊蛰宫，从前供的是虫神。"),
		_say(KEEPER, "久世守一", "如今大半都塌了，来上香的人也少了。村里有人说干脆拆了算了——我们爷孙俩舍不得。"),
		_say(MIKO, "久世小澄", "每处废墟前都立了木牌，写着修好要些什么。你要是愿意帮忙，备齐了在木牌前交上就行！"),
		_say(KEEPER, "久世守一", "不急。这庙等了几十年了，不差这些日子。"),
		_narr("（右键点废墟前的木牌，能看修复要的东西；修好的地方会换回原来的样子）"),
	])


static func _repair(ruin: String, f: Dictionary) -> Dictionary:
	var gift := str(RUIN_GIFTS.get(ruin, ""))
	var lines: Array = []
	match ruin:
		"ruin_01":
			lines = [_say(KEEPER, "久世守一", "山门立起来了。几十年了，总算又像个庙的样子。"),
				_say(MIKO, "久世小澄", "爷爷你看，门楣上的字也露出来了——“惊蛰”。"),
				_say(KEEPER, "久世守一", "山门后头那道往下的石阶也通了，底下就是试炼之窟。老辈人说，那是虫神留下的考验。")]
		"ruin_02":
			lines = [_say(MIKO, "久世小澄", "参道修好了，以后上山不用绕路了！"),
				_say(KEEPER, "久世守一", "从前村里人就在这条参道上斗虫，赢的去拜殿上香。往后村里的人，又能来这儿找你斗虫了。")]
		"ruin_03":
			# 2026-11-16 用户定：奶奶的巫女日记是她持家手记的最后几页，修拜殿时才“翻到”（得到时机、主线线索不变；台词暂定）
			lines = [_say(MIKO, "久世小澄", "清拜殿供桌底下时，摸出一张纸条……“手记最后几页，等拜殿修好了再看”。是你奶奶的字迹吧？"),
				_narr("你翻出奶奶的持家手记，末后粘在一起的那几页轻轻揭开——里面记着她年轻时在惊蛰宫当巫女的日记。"),
				_say(KEEPER, "久世守一", "……没错，是她的字。她盼着这里修好，一定会高兴的。")]
		"ruin_04":
			lines = [_narr("最后一根梁架上去的时候，脚下的地轻轻震了一下。"),
				_narr("庙里的虫子一下子全叫了起来，又一下子全停了。"),
				_say(KEEPER, "久世守一", "……你也听见了吧？活了七十多年，头一回听见这样的虫声。"),
				_say(MIKO, "久世小澄", "爷爷，本殿里面……好像有什么醒了。"),
				_say(KEEPER, "久世守一", "别乱说。……不过本殿的祭台，往后可以用了。")]
		"ruin_05":
			lines = [_say(MIKO, "久世小澄", "西回廊通了，下雨天也能从这边走到本殿了。"),
				_say(KEEPER, "久世守一", "墙上那幅画，我小时候就是这个样子，一直没人看得懂。")]
		"ruin_06":
			lines = [_say(KEEPER, "久世守一", "东回廊也修好了。这些虫笼，都是从前村里人挂上去的。"),
				_say(MIKO, "久世小澄", "我想把它们擦干净，一个个挂回去。")]
		"ruin_07":
			lines = [_narr("守一试着敲了一下钟。钟声传得很远，后山的虫子跟着叫了几声。"),
				_say(KEEPER, "久世守一", "你奶奶年轻的时候，每天早晚都来敲这口钟。……她那本手记最后粘着的几页，再揭开一页看看吧。"),
				_say(KEEPER, "久世守一", "往后早上六点、傍晚六点，我来敲。")]
		"ruin_08":
			lines = [_say(MIKO, "久世小澄", "宝物殿的台座上，放着一把刻着水纹的石钥匙。"),
				_say(KEEPER, "久世守一", "老辈人只说要好好收着。至于开什么，我也说不上来。"),
				_say("npc.saeki_shiro", "佐伯史郎", "（来帮忙搬东西的史郎凑过来看了看）往后我和律每周来两天，看看这里的旧东西。")]
		"ruin_09":
			lines = [_say(MIKO, "久世小澄", "庭院平整了。孩子们说，以后休息日傍晚要来这儿斗虫！"),
				_say(KEEPER, "久世守一", "热闹点好。庙本来就是给人来的。")]
		"ruin_10":
			lines = [_narr("傍晚，小澄把石灯笼一盏一盏点亮。"),
				_say(MIKO, "久世小澄", "从山下看，应该能看见这一排灯吧。")]
		"ruin_11":
			lines = [_say(KEEPER, "久世守一", "后山的小祠，是整个惊蛰宫最老的地方。你奶奶出嫁前，最后来拜的就是这儿。"),
				_narr("你翻到奶奶手记最后一页，粘在一起的纸页终于揭开了。"),
				_say(KEEPER, "久世守一", "……十一处，全修好了。明天，请两边的神社一起办一场祭典吧。"),
				_say(MIKO, "久世小澄", "我这就去告诉朝仓家和村长！")]
	if gift != "":
		var row: Dictionary = LORE[gift]
		lines.append(_narr("得到了“%s”：%s" % [str(row.title), StoryText.text(str(row.text))]))
	var name := str(RUINS.get(ruin, {}).get("name", ""))
	return _scene("修好了%s" % name, RUIN_AREA, [KEEPER, MIKO] + (["npc.saeki_shiro"] if ruin == "ruin_08" else []), lines)


## 普通结局：两社联合祭典（f.on_time：期限内修完；f.missed：祭典那天没来御岳，之后才来）。
static func _joint(f: Dictionary) -> Dictionary:
	if f.get("missed", false): return _joint_missed(f)
	var lines: Array = [
		_narr("御岳一大早就热闹起来。清源神社和惊蛰宫之间的侧院小路上挂满了灯笼，两边的摊子连成了一条街。"),
		_say(PRIEST, "朝仓正臣", "两边的神社一起办祭典，在村里还是头一回。泉水也好，虫子也好，往后都请多关照了。"),
		_say(MIKO, "久世小澄", "爷爷你看——拜殿前排队上香的人，一直排到山门外面去了。"),
		_say(KEEPER, "久世守一", "……守了一辈子庙，能看到今天，够了。"),
		_narr("庭院里，孩子们围着斗虫的格子大喊大叫。"),
		_say(MAYOR, "藤野宗平", "我原来总想着，要让村子变得多么了不起。……现在看看，大家能这样聚在一起，就已经很好了。"),
		_say(MAYOR, "藤野宗平", "谢谢你。往后的日子，就照这样过吧。"),
	]
	if f.get("on_time", false):
		lines.append(_narr("傍晚，守一敲响了钟楼的钟。钟声里，后山的虫子一起叫了起来，像是在回答。"))
		lines.append(_say(MIKO, "久世小澄", "期限之内全都修好了呢。爷爷说，今天这钟是为你敲的。"))
		lines.append(_narr("（达成“如期修复”）"))
	lines.append(_narr("惊蛰宫修复完成。之后照常生活。"))
	return _scene("两社联合祭典", RUIN_AREA, [PRIEST, KEEPER, MIKO, MAYOR], lines)


## 错过了联合祭典那天（2026-11-11，暂定，主管定“按原件，原件没写的标暂定”）：原件只写“两座神社共同举行一次联合祭典”，
## 没写错过了怎样。祭典只办一次、不重办；之后第一次来御岳，守一、小澄把那天的事讲给你听（村民已散、店照开，不再演“正在办”）。
## 依据：NPC 集成规范 V4.1 补充第 5 条“主系统需区别正在筹备和已举办”。台词暂定，等文本会话润色。
static func _joint_missed(f: Dictionary) -> Dictionary:
	var lines: Array = [
		_narr("祭典那天你没能赶来。灯笼已经收起来了，侧院小路上还留着几副摊子的木架。"),
		_say(MIKO, "久世小澄", "你来啦！祭典那天，大家一直在找你呢。"),
		_say(KEEPER, "久世守一", "两边的神社一起办祭典，在村里还是头一回。拜殿前排队上香的人，一直排到了山门外面。"),
		_say(KEEPER, "久世守一", "……守了一辈子庙，能看到那一天，够了。"),
		_say(MIKO, "久世小澄", "村长托我们转告你：谢谢你。往后的日子，就照这样过吧。"),
	]
	if f.get("on_time", false):
		lines.append(_say(MIKO, "久世小澄", "那天傍晚爷爷敲了钟楼的钟，后山的虫子一起叫了起来，像是在回答。期限之内全都修好了，爷爷说，那钟是为你敲的。"))
		lines.append(_narr("（达成“如期修复”）"))
	lines.append(_narr("惊蛰宫修复完成。之后照常生活。"))
	var data := _scene("两社联合祭典", RUIN_AREA, [KEEPER, MIKO], lines)
	data["missed"] = true
	return data


## 隐藏结局《风物志的最后一页》（用户 2026-11-07 的想法：村长找到你，说村子能变得这么好都多亏了你，把你的名字和事迹写进风物志，村民都同意）。
## f：days、harvested、fish_species、insect_species、restored_day、friends、spouse_id、spouse_name、festivals、best_id、best_name、bug_cup。
static func _hidden(f: Dictionary) -> Dictionary:
	var cast: Array = [MAYOR, KEEPER, MIKO, PRIEST]
	var lines: Array = [
		{"t": "scene", "text": "早上，农场"},
		_say(MAYOR, "藤野宗平", "早啊。……有件事想跟你商量，就直接过来了。"),
		_say(MAYOR, "藤野宗平", "风物志快写完了。村子的历史、祭典、田地、虫和鱼、每个人的故事，都记下来了。"),
		_say(MAYOR, "藤野宗平", "可我翻来翻去，总觉得少了一页——少了写下这些的人。"),
		_say(MAYOR, "藤野宗平", "这几年村子热闹起来，惊蛰宫又有人去参拜了。大家都说，多亏了你。"),
		_say(MAYOR, "藤野宗平", "我想把你的名字和你做过的事，写进风物志的最后一页。……不过这事，得先问问大家。"),
		{"t": "scene", "text": "傍晚，商店街广场"},
		_narr("广场上站满了人。村长清了清嗓子，把事情说了一遍。"),
		_say(KEEPER, "久世守一", "惊蛰宫能修好，全靠这孩子。我们久世家第一个同意。"),
		_say(PRIEST, "朝仓正臣", "清源神社也同意。两社能一起办祭典，也是托了你的福。"),
	]
	var best := str(f.get("best_id", ""))
	var spouse := str(f.get("spouse_id", ""))
	if best != "" and best != spouse and not best in cast:
		cast.append(best)
		lines.append(_say(best, str(f.get("best_name", "")), "要我说，早就该写了！"))
	if f.get("bug_cup", false) and not "npc.sakaki_reiji" in cast:
		cast.append("npc.sakaki_reiji")
		lines.append(_say("npc.sakaki_reiji", "榊怜司", "斗虫大会的冠军，当然要写进去！"))
	if spouse != "":
		cast.append(spouse)
		lines.append(_say(spouse, str(f.get("spouse_name", "")), "我……当然同意。这几年，谢谢你。"))
	lines.append(_narr("大家你一言我一语，最后全都举起了手。"))
	lines.append(_say(MAYOR, "藤野宗平", "那就这么定了。"))
	lines.append({"t": "scene", "text": "流萤风物志 · 最后一页"})
	for text in last_page(f): lines.append(_narr(text))
	lines.append(_narr("（隐藏结局《风物志的最后一页》。之后照常生活，存档不会重置。）"))
	return _scene("风物志的最后一页", "farm", cast, lines)


## 最后一页写的事（按存档里的记录）。
static func last_page(f: Dictionary) -> Array:
	var out := ["第 1 年春 1 日，你来到流萤村，接手了爷爷奶奶留下的农场。"]
	out.append(StoryText.text("到今天，你在村里生活了 %d 天，种出了 %d 个作物，钓到过 %d 种鱼，捉到过 %d 种虫。") % [int(f.get("days", 1)), int(f.get("harvested", 0)), int(f.get("fish_species", 0)), int(f.get("insect_species", 0))])
	if int(f.get("restored_day", 0)) > 0:
		out.append(StoryText.text("%s，惊蛰宫十一处全部修好；第二天，清源神社和惊蛰宫第一次一起办了祭典。") % date_text(int(f.restored_day)))
	if int(f.get("friends", 0)) > 0: out.append(StoryText.text("你和 %d 位村民成了挚友。") % int(f.friends))
	if str(f.get("spouse_name", "")) != "": out.append("你和%s结为夫妇。" % str(f.spouse_name))
	if int(f.get("festivals", 0)) > 0: out.append(StoryText.text("你参加过 %d 场节日。") % int(f.festivals))
	out.append("——流萤村全体村民 记")
	return out.map(func(line): return StoryText.text(str(line)))


# ---------------------------------------------------------------- 三年生活评价（世界观 §七.4）
## 21 分里程碑（各类别分数照原件：农场经营 6、村民关系 4、昆虫与斗虫 3、钓鱼与探索 3、惊蛰宫修复 3、动物与宠物 2；每条门槛开发侧暂定）。
## [类别, 说明, 事实名, 门槛]
const MILESTONES := [
	["农场经营", "出货收入累计 10000G", "shipped", 10000],
	["农场经营", "出货收入累计 50000G", "shipped", 50000],
	["农场经营", "出货收入累计 150000G", "shipped", 150000],
	["农场经营", "累计收获 300 个作物", "harvested", 300],
	["农场经营", "累计收获 1500 个作物", "harvested", 1500],
	["农场经营", "修好旧温室", "greenhouse", 1],
	["村民关系", "和 1 位村民到 8 心", "friends", 1],
	["村民关系", "和 5 位村民到 8 心", "friends", 5],
	["村民关系", "完成 10 个心愿", "wishes", 10],
	["村民关系", "看过 10 段好感剧情", "stories", 10],
	["昆虫与斗虫", "图鉴登记 20 种虫子", "insect_species", 20],
	["昆虫与斗虫", "繁殖出一只虫子", "bred", 1],
	["昆虫与斗虫", "斗虫胜利 30 场", "battles_won", 30],
	["钓鱼与探索", "钓到 15 种鱼", "fish_species", 15],
	["钓鱼与探索", "完成风物志足迹篇", "footprints", 1],
	["钓鱼与探索", "试炼之窟到第 30 层", "mine_deepest", 30],
	["惊蛰宫修复", "修好惊蛰宫 3 处", "repairs", 3],
	["惊蛰宫修复", "修好惊蛰宫 7 处", "repairs", 7],
	["惊蛰宫修复", "修好惊蛰宫全部 11 处", "repairs", 11],
	["动物与宠物", "养 4 只家畜", "animals", 4],
	["动物与宠物", "宠物好感到一半以上", "pet_half", 1],
]
const CATEGORIES := ["农场经营", "村民关系", "昆虫与斗虫", "钓鱼与探索", "惊蛰宫修复", "动物与宠物"]
## 四档奖励（原件），达到某档一次给齐这档和以下各档，每档只领一次。
static var TIER_REWARDS: Dictionary = _int_keys(RuleTables.story().main_story.TIER_REWARDS)
static func _int_keys(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d: out[int(k)] = d[k]
	return out


static func tier_of(score: int) -> int:
	return 4 if score >= 12 else (3 if score >= 8 else (2 if score >= 4 else 1))


## 评分：{"total", "tier", "categories": [{"name", "score", "max", "items": [{"text", "done"}]}]}。
static func evaluate(f: Dictionary) -> Dictionary:
	var cats := {}
	for name in CATEGORIES: cats[name] = {"name": name, "score": 0, "max": 0, "items": []}
	var total := 0
	for row in MILESTONES:
		var done := int(f.get(str(row[2]), 0)) >= int(row[3])
		var c: Dictionary = cats[str(row[0])]
		c.max = int(c.max) + 1
		c.items.append({"text": str(row[1]), "done": done})
		if done:
			c.score = int(c.score) + 1
			total += 1
	return {"total": total, "tier": tier_of(total), "categories": CATEGORIES.map(func(n): return cats[n])}


## 评价过场。f：result（evaluate 的结果）、rewards（这次新给的东西名字）、stored（背包满了存在村务所）。
static func _evaluation_scene(f: Dictionary) -> Dictionary:
	var result: Dictionary = f.get("result", {"total": 0, "tier": 1, "categories": []})
	var parts := []
	for c in result.get("categories", []): parts.append("%s %d/%d" % [str(c.name), int(c.score), int(c.max)])
	var tier := int(result.get("tier", 1))
	var words: String = ["刚开始都不容易。想再评一次，随时来村务所找我。", "不错。日子慢慢来，不着急。", "很好。日子就是这样一天天过出来的。", "了不起。你爷爷奶奶要是看到这块地，一定高兴。"][clampi(tier, 1, 4) - 1]
	var lines: Array = [
		_say(MAYOR, "藤野宗平", "早啊。转眼你来村里已经三年了。"),
		_say(MAYOR, "藤野宗平", "这三年你过得怎么样，我替你记了一笔——不是查账，就是想看看。"),
		_narr("%s。合计 %d/21 分，第 %d 档。" % ["，".join(parts), int(result.get("total", 0)), tier]),
		_say(MAYOR, "藤野宗平", words),
	]
	var rewards: Array = f.get("rewards", [])
	if not rewards.is_empty():
		lines.append(_narr("得到了：%s。%s" % ["、".join(rewards), "（背包满了，先存在村务所，去找村长领）" if f.get("stored", false) else ""]))
	lines.append(_say(MAYOR, "藤野宗平", "以后想再评一次，就到村务所来找我。"))
	return _scene("三年生活评价", "farm", [MAYOR], lines)

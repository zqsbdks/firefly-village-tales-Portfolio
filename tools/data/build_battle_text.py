# -*- coding: utf-8 -*-
"""生成斗虫的文本表 config/localization/battle.json（2026-11-11 斗虫会话；规范见 docs/systems/文本与输入接口.md）。
可重跑：python tools/data/build_battle_text.py。已有条目的 en、ja、status 保留，并从 battle_translations.py 补译文。
  界面、提示条、标记、体型：下面 FIXED 里手写的简中。
  招名：config/battle_rules.json 和 config/insect_rules.json 的招表里的名字，键 battle.skill.u<UTF-8 十六进制>。
  按体形/虫名的招名：config/battle_rules.json 的 body_names，键 battle.skill_body.<体形或 u虫名十六进制>.u<招名十六进制>。
  虫名：config/items_v2.json 里登记了第三版骨架的物品名，键 battle.insect.u<UTF-8 十六进制>。"""
import io, json, os, re, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from battle_translations import BODY_SKILLS, BY_KEY, INSECTS, PASSIVES, SKILLS  # noqa: E402

OUT = os.path.join(ROOT, "config/localization/battle.json")
UI = "ui/battle/battle_show.gd"
TXT = "ui/battle/battle_text.gd"
BADGE = "ui/components/insect_badges.gd"
COACH = "ui/battle/battle_coach.gd"
CARD = "ui/battle/battle_show.gd:_draw_tactic_card"
FIXED = {
    # 界面上的字
    "battle.ui.btn_grass": ("引草（剩 {n}）", "斗虫画面的引草按钮，现在引不了时", UI),
    "battle.ui.btn_grass_kind": ("引草·{kind}（剩 {n}）", "斗虫画面的引草按钮，{kind} 是能做的事（斗志、翻身、回气）", UI),
    "battle.ui.grass_rally": ("斗志", "引草：开打前提斗志", UI),
    "battle.ui.grass_flip": ("翻身", "引草：翻倒时翻身", UI),
    "battle.ui.grass_rest": ("回气", "引草：累了回精力", UI),
    "battle.ui.btn_switch": ("换打法", "斗虫画面的换打法按钮", UI),
    "battle.ui.btn_switched": ("已换打法", "这一对已经换过打法", UI),
    "battle.ui.btn_switch_now": ("换打法（现在：{name}）", "斗虫画面的换打法按钮：还没换过，{name} 是现在用的打法（没另选时是“本性”）", UI),
    "battle.ui.btn_switched_to": ("已换成{name}", "斗虫画面的换打法按钮：这一对已经换过，{name} 是换成的打法", UI),
    "battle.ui.btn_recall": ("收虫", "把虫收回来，这一对算输", UI),
    "battle.ui.btn_concede": ("认输", "整场认输", UI),
    "battle.ui.btn_fight": ("开打", "开打前画面的开打按钮", UI),
    "battle.ui.btn_send": ("派上场", "派虫画面的派上场按钮", UI),
    "battle.ui.btn_speed": ("倍速", "倍速按钮的鼠标提示（按钮上是快进图标）", UI),
    "battle.ui.btn_skip": ("跳过", "跳过按钮的鼠标提示（按钮上是跳过图标）", UI),
    "battle.ui.style": ("本性", "对决画面名牌上：虫种的打法倾向", "ui/battle/battle_cutscene.gd"),
    "battle.ui.tactic": ("打法", "对决画面名牌上：练出来、暗中选的打法", "ui/battle/battle_cutscene.gd"),
    "battle.ui.rival_tactic": ("对手的打法：{name}", "开打一秒后提示条说一次对方暗中选的打法", UI),
    "battle.ui.label_webbed": ("粘住了", "飘字：踩进蛛网被粘住", UI),
    "battle.ui.label_last_stand": ("不死！", "飘字：原蜚蠊的不死起作用", UI),
    "battle.ui.label_carry": ("留台接着打 · 体力 {percent}%", "飘字：赢的虫留在台上接着打，{percent} 是剩余体力的百分数", UI),
    "battle.ui.lots_blind": ("盲派", "开局抽签的签上：这场双方同时暗中派虫", UI),
    "battle.ui.lots_blind_tip": ("这场盲派：每一对双方同时暗中派虫，派上去才看到对方。", "开局抽签后的说明（盲派）", UI),
    "battle.ui.dispatch_keys": ("方向键选虫、选打法，确认键派上台", "派虫画面说明卡片最下面一行：键盘、手柄怎么操作", UI),
    "battle.ui.style_untrained": ("这只虫还没练过这种打法", "派虫画面灰着的打法签，鼠标停上去的说明", UI),
    "battle.ui.lots_first": ("先手", "开局摇签，签上写的字：玩家先派虫", "ui/battle/battle_lots.gd"),
    "battle.ui.lots_second": ("后手", "开局摇签，签上写的字：对方先派虫、玩家后派", "ui/battle/battle_lots.gd"),
    "battle.ui.lots_me": ("你先派", "开局抽签的签上：玩家先派", UI),
    "battle.ui.lots_them": ("对方先派", "开局抽签的签上：对方先派", UI),
    "battle.ui.lots_me_tip": ("开局抽签：你先派，对方看着你的虫再挑。", "开局抽签后的说明（玩家先派）", UI),
    "battle.ui.lots_them_tip": ("开局抽签：对方先派，你看着它的虫再挑。", "开局抽签后的说明（对方先派）", UI),
    "battle.ui.btn_continue": ("继续", "战报看完后的按钮（不是整场比赛时）", UI),
    "battle.ui.btn_next": ("派下一只", "战报看完后的按钮（比赛还没打完）", "ui/clear_farm/farm.gd"),
    "battle.ui.btn_end": ("结束", "战报看完后的按钮（整场打完）", "ui/clear_farm/farm.gd"),
    "battle.ui.card": ("{name} Lv{level}\n体力 {percent}%{injured}", "派虫卡片：虫名、等级、体力百分数，{injured} 是带伤的标注或空", UI),
    "battle.ui.card_injured": ("·带伤", "派虫卡片上带伤的标注", UI),
    "battle.ui.coach_title": ("第一次斗虫 · {n}/{all}", "第一次斗虫的短教程：便签左上角的小标题，第几条 / 一共几条", COACH),
    "battle.ui.coach_grass": ("引草：拿草撩一撩自己的虫。开打前用能提起斗志，被掀翻时用能翻身，累了用能回口气；按钮上写着这一对还剩几次。", "第一次斗虫的短教程：引草按钮旁边的便签", COACH),
    "battle.ui.coach_switch": ("换打法：看对方怎么打，换一种练过的打法应对。每一对只能换一次，按钮上写着现在用的是哪种。", "第一次斗虫的短教程：换打法按钮旁边的便签", COACH),
    "battle.ui.coach_recall": ("收虫：把虫收回来，这一对算输，但它不会再受伤。舍不得它打坏的时候用，后面的虫还能接着打。", "第一次斗虫的短教程：收虫按钮旁边的便签", COACH),
    "battle.ui.coach_concede": ("认输：整场比赛到此为止，算输。只想保护这一只的话，用收虫就够了。", "第一次斗虫的短教程：认输按钮旁边的便签", COACH),
    "battle.ui.coach_next": ("点一下或按确认键，看下一条", "第一次斗虫的短教程：便签最下面一行（还有下一条）", COACH),
    "battle.ui.coach_last": ("点一下或按确认键，开始打", "第一次斗虫的短教程：便签最下面一行（最后一条，看完对局接着打）", COACH),
    "battle.ui.coach_skip": ("跳过", "第一次斗虫的短教程：便签右上角的小按钮，后面几条都不看了（取消键也是）", COACH),
    "battle.ui.tactic_desc_assault": ("一直往前压、连着出手，连续打中越打越重；挨一下连击就断。", "换打法那一排的打法卡：猛攻是怎么打的（规则见 core/battle_tactics.gd 的 PLAYSTYLES）", CARD),
    "battle.ui.tactic_desc_guard": ("站定顶住，正面挨打掉得少、马上还手，不容易被掀翻。", "换打法那一排的打法卡：稳守是怎么打的", CARD),
    "battle.ui.tactic_desc_skirmish": ("绕到侧后找背打，冲刺省力；不跟对方贴脸硬拼。", "换打法那一排的打法卡：游击是怎么打的", CARD),
    "battle.ui.tactic_desc_grapple": ("贴身缠住不放，让对方精力回得慢、跑不开。", "换打法那一排的打法卡：缠斗是怎么打的", CARD),
    "battle.ui.tactic_desc_nature": ("没另选打法，照这只虫自己的性子打。", "换打法那一排的打法卡：没另选打法时“本性”那张的说明", CARD),
    "battle.ui.switch_card_level": ("熟练 {level}", "换打法那一排的打法卡：名字下面一行，这种打法练到多少", CARD),
    "battle.ui.switch_card_now": ("当前", "换打法那一排的打法卡：现在用的那张右上角的小牌（这张点不了）", CARD),
    "battle.trait.spiny.name": ("满身刺", "专属特性的名字（刺铁甲）", "runtime/battle_skills.gd"),
    "battle.trait.spiny.text": ("近身打它的对手受两成反伤；被抱住、夹住时，抓着它的对手每 0.5 秒被扎一下", "专属特性的说明（刺铁甲）", "runtime/battle_skills.gd"),
    "battle.trait.hardy.name": ("耐寒", "专属特性的名字（冬尺蛾）", "runtime/battle_skills.gd"),
    "battle.trait.hardy.text": ("开场前 8 秒速度加两成", "专属特性的说明（冬尺蛾）", "runtime/battle_skills.gd"),
    "battle.trait.slender.name": ("细身穿梭", "专属特性的名字（豆娘）", "runtime/battle_skills.gd"),
    "battle.trait.slender.text": ("多一成二的机会闪开攻击", "专属特性的说明（豆娘）", "runtime/battle_skills.gd"),
    "battle.trait.mayfly.name": ("朝生暮死", "专属特性的名字（蜉蝣）", "runtime/battle_skills.gd"),
    "battle.trait.mayfly.text": ("开场 10 秒攻击和速度加三成，之后每秒掉一点体力", "专属特性的说明（蜉蝣）", "runtime/battle_skills.gd"),
    "battle.trait.thorn_mimic.name": ("拟刺", "专属特性的名字（角蝉）", "runtime/battle_skills.gd"),
    "battle.trait.thorn_mimic.text": ("对手第一次近身打它，自己受两成反伤", "专属特性的说明（角蝉）", "runtime/battle_skills.gd"),
    "battle.trait.skater.name": ("点水", "专属特性的名字（水黾）", "runtime/battle_skills.gd"),
    "battle.trait.skater.text": ("冲刺耗的精力减半", "专属特性的说明（水黾）", "runtime/battle_skills.gd"),
    "battle.trait.water_dish.name": ("河童水盘", "专属特性的名字（河童水虫）", "runtime/battle_skills.gd"),
    "battle.trait.water_dish.text": ("体力低于一半时每秒回一点体力", "专属特性的说明（河童水虫）", "runtime/battle_skills.gd"),
    "battle.trait.swarm_flight.name": ("群飞", "专属特性的名字（东亚飞蝗）", "runtime/battle_skills.gd"),
    "battle.trait.swarm_flight.text": ("体力越低跑得越快，最多加三成", "专属特性的说明（东亚飞蝗）", "runtime/battle_skills.gd"),
    "battle.trait.feelers.name": ("长须感应", "专属特性的名字（灶马）", "runtime/battle_skills.gd"),
    "battle.trait.feelers.text": ("背后来的攻击三成闪开", "专属特性的说明（灶马）", "runtime/battle_skills.gd"),
    "battle.trait.glider.name": ("薄翅滑翔", "专属特性的名字（草蛉）", "runtime/battle_skills.gd"),
    "battle.trait.glider.text": ("被击退时顺势飞开，不失衡", "专属特性的说明（草蛉）", "runtime/battle_skills.gd"),
    "battle.trait.leg_drop.name": ("长腿断足", "专属特性的名字（大蚊）", "runtime/battle_skills.gd"),
    "battle.trait.leg_drop.text": ("被抓住时必断一足逃脱，每场三次", "专属特性的说明（大蚊）", "runtime/battle_skills.gd"),
    "battle.trait.slippery.name": ("滑鳞", "专属特性的名字（衣鱼）", "runtime/battle_skills.gd"),
    "battle.trait.slippery.text": ("被夹住、抱住时六成机会滑脱", "专属特性的说明（衣鱼）", "runtime/battle_skills.gd"),
    "battle.trait.ice_relic.name": ("耐寒活化石", "专属特性的名字（蛩蠊）", "runtime/battle_skills.gd"),
    "battle.trait.ice_relic.text": ("冷天里攻击、防御、耐久、速度、敏捷各加一成", "专属特性的说明（蛩蠊）", "runtime/battle_skills.gd"),
    "battle.trait.many_legs.name": ("十五对足", "专属特性的名字（蚰蜒）", "runtime/battle_skills.gd"),
    "battle.trait.many_legs.text": ("急转不减速，多一成半的机会闪开，断三条足以内不掉速", "专属特性的说明（蚰蜒）", "runtime/battle_skills.gd"),
    "battle.ui.evade_cruise": ("飞在空中", "提示条里闪开的原因：飞猎类平时飞着，近身招够不着", "ui/battle/battle_text.gd"),
    "battle.ui.fx_counter": ("反击", "斗虫招式特效 fx_counter 图上叠的字（图本身不带字）", "ui/battle/battle_fx.gd"),
    "battle.ui.skills_reset": ("斗虫的招式重新整理过了：{n} 只虫的招按新招表和等级换好了，到虫箱里看看。", "招表重配后读旧存档时的提示，{n} 是换过招的虫数", "ui/clear_farm/farm.gd"),
    "battle.ui.prefight_tip": ("开打前可以引草提斗志；准备好了点“开打”。", "开打前画面底下的操作提示", UI),
    "battle.ui.report_tip": ("下次试试：{tip}", "战报最后一行的建议", UI),
    "battle.ui.result_won": ("胜利", "战后小结开头：这一对赢了", UI),
    "battle.ui.result_draw": ("平局", "战后小结开头：平局", UI),
    "battle.ui.result_lost": ("落败", "战后小结开头：这一对输了", UI),
    "battle.ui.report_head": ("{result}：{headline}", "战后小结第一行：胜负加一句概括", UI),
    "battle.ui.dispatch_title": ("派虫", "派虫画面的标题", UI),
    "battle.ui.dispatch_left": ("我方还能上 {mine} 只 · 对方还剩 {theirs} 只", "派虫画面标题旁：双方还剩几只", UI),
    "battle.ui.dispatch_wait_mine": ("我方 · 还没派", "派虫画面：我方名牌位置，还没派虫", UI),
    "battle.ui.dispatch_wait_theirs": ("对手 · 还没派", "派虫画面：对方名牌位置，还没派虫", UI),
    "battle.ui.dispatch_hint_theirs": ("派上台前看不到是哪只", "派虫画面：对方还没派时的说明", UI),
    "battle.ui.dispatch_hint_mine": ("从下面挑一只，打法暗中选", "派虫画面：我方还没派时的说明", UI),
    "battle.ui.dispatch_stage": ("{label} · 体力 {percent}%{carry}", "派虫画面：台上那只的体型和系、体力，{carry} 是留台不回血的标注或空", UI),
    "battle.ui.dispatch_carry": ("，留台不回血", "派虫画面：赢了留在台上的虫体力不回满", UI),
    "battle.ui.roster_left": ("对方还剩 {n} 只", "名牌下面：对方还剩几只没上", UI),
    "battle.ui.report_title_by": ("战报 · {who}", "战报卡片的标题，{who} 是写战报的人", UI),
    "battle.ui.report_title": ("对局记录", "战报卡片的标题（没有人写战报时）", UI),
    "battle.ui.report_won": ("胜", "战报卡片统计行开头：赢了", UI),
    "battle.ui.report_lost": ("负", "战报卡片统计行开头：输了", UI),
    "battle.ui.report_stats": ("{result}　伤害 {mine} 对 {theirs}　闪躲 {dodges} 次", "战报卡片的统计行", UI),
    "battle.side.mine": ("我方", "提示条里指玩家这边的虫", TXT),
    "battle.side.theirs": ("对手", "提示条里指对方的虫", TXT),
    # 体型
    "battle.size.1": ("特小", "体型第 1 档（鼠标提示、说明里用，画面上是图标）", BADGE),
    "battle.size.2": ("小", "体型第 2 档", BADGE),
    "battle.size.3": ("中", "体型第 3 档", BADGE),
    "battle.size.4": ("大", "体型第 4 档", BADGE),
    "battle.size.5": ("特大", "体型第 5 档", BADGE),
    # 标记
    "battle.badge.legendary.name": ("传说虫", "标记图标的鼠标提示：名字", BADGE),
    "battle.badge.legendary.text": ("传说里的虫，极少见", "标记图标的鼠标提示：说明", BADGE),
    "battle.badge.ancient.name": ("远古虫", "标记图标的鼠标提示：名字", BADGE),
    "battle.badge.ancient.text": ("从琥珀里复苏的远古虫", "标记图标的鼠标提示：说明", BADGE),
    "battle.badge.fused.name": ("融合虫", "标记图标的鼠标提示：名字", BADGE),
    "battle.badge.fused.text": ("两只虫融合出来的", "标记图标的鼠标提示：说明", BADGE),
    "battle.badge.shiny.name": ("异色", "标记图标的鼠标提示：名字", BADGE),
    "battle.badge.shiny.text": ("颜色和同种不一样的少见个体", "标记图标的鼠标提示：说明", BADGE),
    "battle.badge.gu_king.name": ("蛊王", "标记图标的鼠标提示：名字", BADGE),
    "battle.badge.gu_king.text": ("在养蛊瓮里斗到最后的那只", "标记图标的鼠标提示：说明", BADGE),
    "battle.badge.well_fed.name": ("精养", "标记图标的鼠标提示：名字", BADGE),
    "battle.badge.well_fed.text": ("六项都喂满了", "标记图标的鼠标提示：说明", BADGE),
    "battle.badge.pedigree.name": ("名门", "标记图标的鼠标提示：名字", BADGE),
    "battle.badge.pedigree.text": ("连续繁殖到第五代起的血统", "标记图标的鼠标提示：说明", BADGE),
    # 提示条（{a} 出手的一方、{b} 挨打的一方、{who} 当事的一方，都是“我方”“对手”）
    "battle.callout.passive": ("{who}「{name}」：{what}", "提示条：习性被动起作用，{name} 被动名，{what} 效果", TXT),
    "battle.callout.passive_song": ("{other}攻击降一级", "提示条：鸣唱被动的效果，{other} 是受影响的一方", TXT),
    "battle.callout.passive_flash": ("{other}的出手容易打偏", "提示条：荧光、炫光被动的效果", TXT),
    "battle.callout.passive_play_dead": ("挨了致命一击，装死留住 1 点体力！", "提示条：装死被动的效果", TXT),
    "battle.callout.passive_golden_molt": ("倒下又复活了！", "提示条：金蝉脱壳的效果", TXT),
    "battle.callout.passive_grit": ("体力不到三成，防御提高", "提示条：坚忍被动的效果", TXT),
    "battle.callout.passive_frenzy": ("体力不到一半，出手变快", "提示条：狂暴被动的效果", TXT),
    "battle.callout.tired": ("{who}累了：出手变慢、伤害降低", "提示条：进入疲劳", TXT),
    "battle.callout.rested": ("{who}缓过来了", "提示条：从疲劳里缓过来", TXT),
    "battle.callout.last_stand": ("{who}「不死」：留住 1 点体力！", "提示条：原蜚蠊的不死", TXT),
    "battle.callout.sever_legs": ("{b}被打断一条足（变慢）！", "提示条：断足", TXT),
    "battle.callout.sever_wings": ("{b}被打断一只翅（不灵活）！", "提示条：断翅", TXT),
    "battle.callout.sever_jaws": ("{b}被打断一边颚（没劲）！", "提示条：断颚", TXT),
    "battle.callout.sever_other": ("{b}被打断一处肢体！", "提示条：断了别的部位", TXT),
    "battle.callout.flip": ("{b}被掀翻，挨打加三成", "提示条：掀翻", TXT),
    "battle.callout.flip_overpower": ("体型压制！{b}被掀翻，挨打加三成", "提示条：大一档以上的虫把对手掀翻", TXT),
    "battle.callout.jaw": ("{a}「大颚」夹住了{b}", "提示条：大颚被动夹住对方", TXT),
    "battle.callout.flight": ("{b}「飞行」飞起脱离", "提示条：飞行被动脱离", TXT),
    "battle.callout.ambush": ("{a}「伏击」：第一击从背后打中！", "提示条：伏击被动", TXT),
    "battle.callout.scythe": ("{a}「镰刀」背后一刀暴击！", "提示条：镰刀被动", TXT),
    "battle.callout.counter": ("{b}「弹跳」闪开并反击", "提示条：弹跳被动", TXT),
    "battle.callout.evade": ("{b}「{name}」闪开了这一下", "提示条：靠被动闪开，{name} 被动名", TXT),
    "battle.callout.venom": ("{a}「毒腺」：{b}中毒了", "提示条：毒刺被动让对方中毒", TXT),
    "battle.callout.back": ("{a}绕到背后打中！", "提示条：背击", TXT),
    "battle.callout.critical": ("{a}暴击！", "提示条：暴击", TXT),
}
NAMED = re.compile(r"\{([a-z][a-z0-9_]*)\}")


def read(path):
    with io.open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


def hexkey(text):
    return text.encode("utf-8").hex()


def body_key(body_or_species, skill_id):
    seg = body_or_species if re.match(r"^[a-z][a-z0-9_]*$", body_or_species) else "u" + hexkey(body_or_species)
    return "battle.skill_body.%s.u%s" % (seg, hexkey(skill_id))


def parse_body_names():
    return json.loads(read("config/battle_rules.json"))["body_names"]


def wanted_translation(key, zh):
    if key in BY_KEY:
        return BY_KEY[key]
    if key.startswith("battle.passive.") and key.endswith(".name"):
        got = PASSIVES.get(key.split(".")[2])
        return got[1:] if got else None
    if key.startswith("battle.insect."):
        return INSECTS.get(zh)
    if key.startswith("battle.skill."):
        return SKILLS.get(zh)
    if key.startswith("battle.skill_body."):
        return BODY_SKILLS.get(zh) or SKILLS.get(zh)
    return None


def main():
    old = {}
    if os.path.exists(OUT):
        old = json.load(io.open(OUT, encoding="utf-8")).get("entries", {})
    rows = dict(FIXED)
    battle_rules = json.load(io.open(os.path.join(ROOT, "config/battle_rules.json"), encoding="utf-8"))
    insect_rules = json.load(io.open(os.path.join(ROOT, "config/insect_rules.json"), encoding="utf-8"))
    skills = list(battle_rules.get("skills", {}).get("SKILLS", {}).keys())
    skills += list(insect_rules.get("SKILLS", {}).keys())
    skills += ["长腿断足"]  # 大蚊的专属特性触发时飘的字（不是招，名字和 battle.trait.leg_drop.name 一样）
    for name in dict.fromkeys(skills):
        rows["battle.skill.u" + hexkey(name)] = (name, "招名（斗虫画面的飘字、虫箱的招式栏）", "runtime/battle_skills.gd")
    for body_or_sp, mapping in parse_body_names().items():
        for skill_id, zh_name in mapping.items():
            rows[body_key(body_or_sp, skill_id)] = (
                zh_name,
                "按体形显示的招名：%s的「%s」（斗虫画面的飘字、虫的详情、虫箱技能栏）" % (body_or_sp, skill_id),
                "config/battle_rules.json:body_names",
            )
    for pid, (zh, _, _) in PASSIVES.items():
        rows["battle.passive.%s.name" % pid] = (
            zh,
            "习性被动的名字（斗虫提示条、虫的被动说明）",
            "ui/battle/battle_text.gd:passive_name（简中在 core/battle_insight.gd 的 PASSIVES）",
        )
    # 本性（虫种的打法倾向）和打法（练出来的）：core/battle_tactics.gd 的 STYLES、PLAYSTYLES。
    tactics = read("core/battle_tactics.gd")
    for block, prefix, what in [("STYLES", "battle.style.", "本性的叫法（对决画面名牌）"), ("PLAYSTYLES", "battle.playstyle.", "打法的叫法（对决画面名牌、提示条）")]:
        start = tactics.index("const %s" % block)
        body = tactics[start:tactics.index("const ", start + 6)]  # 到下一个常量为止
        for sid, name in re.findall(r'"([a-z_]+)": \{"name": "([^"]+)"', body):
            rows[prefix + sid] = (name, what, "core/battle_tactics.gd")
    items = json.load(io.open(os.path.join(ROOT, "config/items_v2.json"), encoding="utf-8")).get("items", {})
    for item in items.values():
        if isinstance(item, dict) and "insect_parts_v3" in str(item.get("rig", "")) and item.get("name"):
            rows["battle.insect.u" + hexkey(item["name"])] = (item["name"], "虫名（斗虫画面的名牌、胜利画面）", "config/items_v2.json")
    entries = {}
    for key in sorted(rows):
        zh, context, source = rows[key]
        was = old.get(key, {})
        trans = wanted_translation(key, zh)
        en = trans[0] if trans else was.get("en", "")
        ja = trans[1] if trans else was.get("ja", "")
        status = dict(was.get("status", {"en": "missing", "ja": "missing"}))
        for lang, val in [("en", en), ("ja", ja)]:
            if val and status.get(lang) in (None, "", "missing"):
                status[lang] = "draft"
        entries[key] = {"zh": zh, "en": en, "ja": ja, "context": context, "source": source,
                        "placeholders": sorted(set(NAMED.findall(zh))),
                        "status": status}
    with io.open(OUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"format": 1, "domain": "battle", "entries": entries}, f, ensure_ascii=False, indent=1)
        f.write("\n")
    counts = (
        len(entries),
        len(FIXED),
        sum(k.startswith("battle.skill.") for k in entries),
        sum(k.startswith("battle.skill_body.") for k in entries),
        sum(k.startswith("battle.insect.") for k in entries),
    )
    print("battle.json：%d 条（界面和提示条 %d，招名 %d，按体形招名 %d，虫名 %d）" % counts)


if __name__ == "__main__":
    main()

extends RefCounted
## 祖父母线（2026-11-12 主管定开工；设计 docs/gameplay/祖父母线.md，数量、文字、概率、地点全部暂定）。
## 爷爷旧笔记的散页、夹在里面的老照片、村民对奶奶的回忆、家里翻出的遗物、奶奶的手写菜谱，都进 MainStory.LORE，
## 拿到就记进存档 main_story.lore（编号 → 第几天），图鉴·文书·旧记照 LORE 的 kind 分类显示（虫子会话接）。
## 只写爷爷奶奶看到的、记得的、猜的，不写虫神造泉眼的真相（原件知识边界）；主角和主角的父亲或母亲不写性别。

## 拿到旧笔记（开场第一晚抽屉里，就是观察笔记·一）以后，散页才会掉。
## 2026-11-15 规则表统一第二轮：谜题页挖什么（DIGS）、奶奶的菜谱学会哪道（RECIPES）在 config/story_rules.json 的 grandparents。
const RuleTables = preload("rule_tables.gd")
const OLD_NOTEBOOK := "note.grandpa_1"
## 干活成功时，这一类还有没拿到的页，就有这么大机会掉一页；每天最多一页；同一类连着 PITY 次没掉，下一次必掉。
const PAGE_CHANCE := 0.02
const PAGE_PITY := 40
## 命令 → 掉哪一类的页。
const METHODS := {"till": "dig", "wild_chop": "chop", "tree_chop": "chop", "burnt_chop": "chop", "stone_flip": "stone",
	"capture": "bug", "investigate_catch": "bug", "fish_finish": "fish"}
const METHOD_NAMES := {"dig": "挖地", "chop": "砍树", "stone": "翻石头", "bug": "捉虫", "fish": "钓鱼"}
## 每一类会掉的页，按顺序给（先给前面的）。观察笔记·一～三照旧：一在抽屉里，二、三在野外固定地点捡。
const PAGES := {
	"bug": ["note.grandpa_4", "note.grandpa_5", "note.grandpa_6", "note.grandpa_7", "note.grandpa_8"],
	"fish": ["note.grandpa_9", "note.grandpa_10", "note.grandpa_11", "note.grandpa_12"],
	"chop": ["note.grandpa_13", "note.grandpa_14", "note.grandpa_15"],
	"stone": ["note.grandpa_16", "note.grandpa_17", "note.grandpa_18", "note.grandpa_19"],
	"dig": ["note.grandpa_20", "note.grandpa_21", "note.grandpa_22", "note.grandpa_23", "note.grandpa_24"],
}
const PAGE_TOTAL := 24
## 和这一页一起掉出来的照片。
const PHOTO_WITH := {"note.grandpa_1": "photo.01", "note.grandpa_4": "photo.02", "note.grandpa_5": "photo.03", "note.grandpa_11": "photo.04",
	"note.grandpa_14": "photo.05", "note.grandpa_6": "photo.07", "note.grandpa_16": "photo.08", "note.grandpa_19": "photo.09",
	"note.grandpa_21": "photo.10", "note.grandpa_22": "photo.11"}
## 和这一页一起夹着的奶奶菜谱。
const RECIPE_WITH := {"note.grandpa_21": "grandma_recipe.pumpkin_stew"}
## 谜题页：拿到这页以后，照草图去那里按互动键挖一次（地点 = 地图上的点 + 偏移，世界单位）。
const DIG_REACH := 24.0
static var DIGS: Dictionary = RuleTables.whole(RuleTables.story().grandparents.DIGS)
## 遗物、菜谱什么时候翻出来。
const HOUSE := {1: ["keepsake.letter_to_grandpa", "grandma_recipe.chikuzen"], 2: ["keepsake.miko_robe", "grandma_recipe.chestnut_rice"], 3: ["keepsake.tea_bowls"]}
const REPAIR := {"ruin_07": ["keepsake.kagura_bell"], "ruin_01": ["tip.grandpa.trial"], "ruin_03": ["tip.grandpa.gu"], "ruin_04": ["tip.grandpa.fusion"], "ruin_11": ["tip.grandpa.spirit_fox"]}
## 爷爷的窍门页（2026-11-13 主管定教程与引导第二步，玩家体验会话提；文字暂定）：功能开放时定点给，不随机掉，不算 24 页散页。
## 种子袋里夹一页（SEED_BAG）；领网时榊怜司递一页（npc_gift ahu_welcome）；领竿时滨野庄吉递一页（rod_gift）；
## 认识的虫到 TIP_STONE_KINDS 种的那次捉虫（翻石头）；修好山门（试炼之窟）、拜殿（养蛊瓮）、本殿（融合）时（REPAIR）。
const TIP_NET := "tip.grandpa.bug"
const TIP_ROD := "tip.grandpa.fish"
const TIP_STONE := "tip.grandpa.stone"
const TIP_STONE_KINDS := 3
## 奶奶的日记（季节农事，和奶奶手写菜谱同一本）：每季第一天早上家里桌上翻开那一季的一页（界面玩家体验会话做）；
## 开场看过时给春天那页，之后每次睡觉进到新的一季给那一季的（漏了的也补上）。
const DIARY := ["diary.spring", "diary.summer", "diary.autumn", "diary.winter"]
## 超自然虫出现条件的残页（2026-11-13，设计 docs/gameplay/超自然虫.md 第三节“爷爷残页”那一列，虫子会话做虫本身）：
## 修好后山小祠（超自然虫开始出现）那天在小祠里找到第一页，之后每天睡觉醒来再翻出下一页，一天一页。
## 每页只说一半（地方、时候或要带的东西），别的一半靠电视节目、村民传说凑；只写爷爷看到的，不写虫的名字和来历。金蝉由珍虫之坛给，没有残页。
const SPIRIT_HINTS := ["tip.grandpa.spirit_fox", "tip.grandpa.spirit_kappa", "tip.grandpa.spirit_thunder", "tip.grandpa.spirit_frost",
	"tip.grandpa.spirit_moon", "tip.grandpa.spirit_lantern", "tip.grandpa.spirit_lava", "tip.grandpa.spirit_cave", "tip.grandpa.spirit_crystal"]
const SPIRIT_RUIN := "ruin_11"
const FIRST_STORAGE := ["keepsake.sewing_box"]
const SEED_BAG := ["grandma_recipe.ume_juice", "tip.grandpa.farm"]
## 奶奶的菜谱 → 学会的料理（和菜谱纸学会的一样）。
static var RECIPES: Dictionary = RuleTables.story().grandparents.RECIPES
## 村民的回忆：[村民, 好感到几星, 回忆编号, 顺带给的（菜谱、遗物）, 前置（可空）]。聊天时够了就讲一段，一次聊天最多一段。
## 前置写惊蛰宫修复编号（ruin_07）就要先修好那一处；写好感剧情编号（npc.x.heart_NN）就要先看过那段剧情。
## 2026-11-22 按村民新稿《祖父母往事对照表》改：每段回忆排在讲同一件往事的好感剧情之后，星数取那段剧情的心级；
## 对照表里没有的（春枝说针脚、守一说神乐铃、宗平说钥匙）照旧。
const MEMORIES := [
	["npc.fujino_harue", 2, "memory.fujino_harue_1", ["grandma_recipe.red_bean_rice"], "npc.fujino_harue.heart_02"],
	["npc.kuze_moriichi", 4, "memory.kuze_moriichi_1", [], "npc.kuze_moriichi.heart_04"],
	["npc.saegusa_toshi", 4, "memory.saegusa_toshi_1", ["grandma_recipe.taro_stew"], "npc.saegusa_toshi.heart_04"],
	["npc.hamano_shokichi", 4, "memory.hamano_shokichi_1", [], "npc.hamano_shokichi.heart_04"],
	["npc.katayama_fumi", 4, "memory.katayama_fumi_1", [], "npc.katayama_fumi.heart_04"],
	["npc.hanai_yui", 4, "memory.hanai_yui_1", [], "npc.hanai_yui.heart_04"],
	["npc.kurokawa_genzo", 4, "memory.kurokawa_genzo_1", ["keepsake.net_frame"], "npc.kurokawa_genzo.heart_04"],
	["npc.fujino_sohei", 6, "memory.fujino_sohei_1", [], "npc.fujino_sohei.heart_06"],
	["npc.kuze_kozumi", 6, "memory.kuze_kozumi_1", [], "npc.kuze_kozumi.heart_06"],
	["npc.tadokoro_hiyori", 6, "memory.tadokoro_hiyori_1", [], "npc.tadokoro_hiyori.heart_06"],
	["npc.asakura_masaomi", 6, "memory.asakura_masaomi_1", [], "npc.asakura_masaomi.heart_06"],
	["npc.fujino_sohei", 6, "memory.fujino_sohei_2", ["grandma_recipe.sakura_mochi"], "npc.fujino_sohei.heart_06"],
	["npc.fujino_harue", 6, "memory.fujino_harue_2", [], ""],
	["npc.kashiwagi_miki", 8, "memory.kashiwagi_miki_1", [], "npc.kashiwagi_miki.heart_08"],
	["npc.kuze_moriichi", 8, "memory.kuze_moriichi_2", ["grandma_recipe.zoni"], "npc.kuze_moriichi.heart_08"],
	["npc.kuze_moriichi", 3, "memory.kuze_moriichi_3", [], "ruin_07"],
	["npc.fujino_sohei", 8, "memory.fujino_sohei_3", [], ""],
]
## 遗物（和最后一张照片）对应的家里摆件：翻出来以后按“收进背包”拿（命令 keepsake_take），之后能摆在家里。
const KEEPSAKE_ITEMS := {"keepsake.kagura_bell": "keepsake_kagura_bell", "keepsake.miko_robe": "keepsake_miko_robe", "keepsake.letter_to_grandpa": "keepsake_letter", "keepsake.sewing_box": "keepsake_sewing_box", "keepsake.tea_bowls": "keepsake_tea_bowls", "keepsake.net_frame": "keepsake_net_frame", "photo.12": "keepsake_photo_frame"}
## 照片和遗物在图鉴·文书·旧记里显示的图。
const PHOTO_ART := "res://assets/lore/photos/photo_%s.jpg"
const KEEPSAKE_ART := "res://assets/items/keepsake/%s_icon.png"
static func image_of(id: String) -> String:
	if id.begins_with("photo."): return PHOTO_ART % id.trim_prefix("photo.")
	if KEEPSAKE_ITEMS.has(id) and id.begins_with("keepsake."): return KEEPSAKE_ART % KEEPSAKE_ITEMS[id]
	return ""

## 集齐散页的成就（奖励旧放大镜摆件，等美术出图后加进物品表）。
const ACHIEVEMENT := "grandpa_notes"

## 祖父母线的旧记条目（并进 MainStory.LORE）。kind：note 散页（观察笔记·一～三在 main_story.gd 原有）、photo 照片、memory 回忆、keepsake 遗物、recipe 菜谱。
const LORE := {
	"note.grandpa_4": {"title": "爷爷的观察笔记·四", "kind": "note", "text": "刚到流萤村的头一夏，追一只大锹形虫误闯进惊蛰宫拜殿后院，一时冒失绊翻了靠墙的竹扫帚。拿扫帚的那位姑娘倒一点没恼，只朝老树桠仰头一指：“它在那儿。”"},
	"note.grandpa_5": {"title": "爷爷的观察笔记·五", "kind": "note", "text": "夏夜点灯守候甲虫，最稳妥是在透雨过后的第二夜。头一晚它们尚躲在叶底晾翅，次夜才成群飞扑向灯光。她笑话这规律简直同晾晒冬被一般。"},
	"note.grandpa_6": {"title": "爷爷的观察笔记·六", "kind": "note", "text": "深秋一入夜，田埂枯草根底下便藏满了金钟儿。寻它们莫光凭眼睛盯，合眼静听风里那截颤音，声起在何处虫便伏在何处。檐前挂着那只竹笼，整整清唱完一秋。"},
	"note.grandpa_7": {"title": "爷爷的观察笔记·七", "kind": "note", "text": "透雨停歇后的洼地水潭里常聚着平时难寻的水栖小虫。雨后当天务必要拿细网去捞一遭，多拖两日水坑晒干便再见不着。"},
	"note.grandpa_8": {"title": "爷爷的观察笔记·八", "kind": "note", "text": "有数种蛾甲只挑某一片林子、单季清早露水未退时现身，日光一升高即遁走无踪。当年曾顺手绘过一张出没对照简表，可惜夹杂在旧卷里一时找不到了。"},
	"note.grandpa_9": {"title": "爷爷的观察笔记·九", "kind": "note", "text": "老人们常传惊蛰当口若恰逢春雷轰雨，河湾底下便会游出平日难遇的奇异鲤鱼。说是惊雷唤醒，我原不大轻信，但仍每年那天提竿去岸边守上一整日。"},
	"note.grandpa_10": {"title": "爷爷的观察笔记·十", "kind": "note", "text": "起浓雾的清早河面格外沉静，偏有几类鱼专挑这光景悄悄咬钩。眼睛别死死逼住浮漂晃动，直待它稳稳沉下水面再顺势起竿。"},
	"note.grandpa_11": {"title": "爷爷的观察笔记·十一", "kind": "note", "text": "同滨野庄吉借了条小木舟去外侧海礁寻岩虫。归港靠岸时她在栈桥等着，瞥见我满脸认真提回来一整罐甲虫、桶底一条鱼影子也没见，捂嘴笑了许久：“钓鱼人倒是拎回一罐虫。”"},
	"note.grandpa_12": {"title": "爷爷的观察笔记·十二", "kind": "note", "text": "（页角附着半张炭笔草图）港口木栈道往东偏侧，粗缆桩底下的青石夹缝。顺手将一份小物件藏进去了，留给往后肯低头细找的人。", "dig": true},
	"note.grandpa_13": {"title": "爷爷的观察笔记·十三", "kind": "note", "text": "不少树冠栖虫只要轻晃树干便会受惊掉落，盛夏傍晚那阵掉得最勤。树皮开裂、带松脂疤的老树最合它们藏身，不妨多站树下晃两晃。"},
	"note.grandpa_14": {"title": "爷爷的观察笔记·十四", "kind": "note", "text": "当年辟荒砍了整整半月杂树，掌心磨出一排血泡。藤野宗平总跑来搭把手抡斧，笑嚷等头茬新稻熟了，定要来蹭头一锅大白米饭吃。"},
	"note.grandpa_15": {"title": "爷爷的观察笔记·十五", "kind": "note", "text": "（折页画着林标草图）森林大树根向南踏出几步远。埋藏了一罐收好的饱满谷种，留给往后肯踏实耕种这块农场的人。", "dig": true},
	"note.grandpa_16": {"title": "爷爷的观察笔记·十六", "kind": "note", "text": "掀开半埋地面的石头，虫一窜出就得即刻下网。迟疑一息，它早缩进深草了。"},
	"note.grandpa_17": {"title": "爷爷的观察笔记·十七", "kind": "note", "text": "九曲旧矿底深处偶现中空晶洞，岩缝常嵌出闪亮晶体。我本是为追查穴居盲甲虫顺道下矿，拾几块光滑亮石带回递给她，她全顺手拿去压腌菜石缸盖了。"},
	"note.grandpa_18": {"title": "爷爷的观察笔记·十八", "kind": "note", "text": "惊蛰宫祭坛下那道古老石门的踏阶磨痕实在古怪——凹凸浅坑细密相连，更似成群极小步足日复一日踏磨而出，不大像人足踩踏。暂仅作存疑猜想。"},
	"note.grandpa_19": {"title": "爷爷的观察笔记·十九", "kind": "note", "text": "（页尾绘着山门简图）惊蛰宫山门石阶底下左侧角岩缝。她曾提起儿时偷偷在那石缝藏过心爱玩意，多年后再找不到。我循缝寻回后擦净，仍替她原处放回。", "dig": true},
	"note.grandpa_20": {"title": "爷爷的观察笔记·二十", "kind": "note", "text": "开春挥锄松土翻垄时常掘出越冬的胖白幼虫。春天土层最为密集，落锄翻地尽量慢着些手脚，切忌一锄切坏。"},
	"note.grandpa_21": {"title": "爷爷的观察笔记·二十一", "kind": "note", "text": "孩子去村外后，来信越发稀少。她说只盼着平安自在。我也这么想。"},
	"note.grandpa_22": {"title": "爷爷的观察笔记·二十二", "kind": "note", "text": "村里老辈人都盼着尝她烧的那几碗菜。登门赠礼讲究投其所好，拾别人真欢喜的远胜一味选贵重物件。摸不清喜好之前，不如留意人品尝哪样吃食时眉眼最弯。"},
	"note.grandpa_23": {"title": "爷爷的观察笔记·二十三", "kind": "note", "text": "（空白处画了一道步距图）农舍院门前水井往东量出七步。存下一件旧物，等着交付那位素未谋面的后来人。", "dig": true},
	"note.grandpa_24": {"title": "爷爷的观察笔记·二十四", "kind": "note", "text": "地下错综的虫穴细道似乎全都沿着西侧往山泉源头延伸。实在好奇最初是谁开凿出来的。她却言何必追根到底，只记得曾经有人帮过村子便足够——或许她说得在理。"},
	"photo.01": {"title": "照片·荒地", "kind": "photo", "text": "乱草齐腰的荒坡野地，远景山势尚且未经半点锄耕。照片背角写着：开荒以前。", "image": "res://assets/lore/photos/photo_01.jpg"},
	"photo.02": {"title": "照片·大锹形虫", "kind": "photo", "text": "戴旧竹草帽的年轻爷爷双手谨慎托起一头肥硕大锹形虫，面对镜头笑得双目眯成细缝。", "image": "res://assets/lore/photos/photo_02.jpg"},
	"photo.03": {"title": "照片·拜殿前", "kind": "photo", "text": "年方双十的奶奶穿着整洁祭服站在惊蛰宫拜殿前，彼时高挂檐下的石灯笼尚且一盏不缺、香火犹在。", "image": "res://assets/lore/photos/photo_03.jpg"},
	"photo.04": {"title": "照片·海边的船", "kind": "photo", "text": "一艘渔木小舟拴停海边潮湿黑礁石侧旁，船头船舱上头偏偏并排搁了一只捕虫网与收集铁罐。", "image": "res://assets/lore/photos/photo_04.jpg"},
	"photo.05": {"title": "照片·新开的田", "kind": "photo", "text": "初步辟熟的农场新景：黑亮翻起的头几垄菜土，一间新搭就的杉木小屋，一对并肩扛锄的年轻人。", "image": "res://assets/lore/photos/photo_05.jpg"},
	"photo.06": {"title": "照片·婚礼", "kind": "photo", "text": "白无垢盛装的奶奶身旁，站着穿合身借来旧礼服的爷爷，两人在惊蛰宫庭院合影，侧畔正是一脸板正笑意的年轻守一。", "image": "res://assets/lore/photos/photo_06.jpg"},
	"photo.07": {"title": "照片·屋檐下的虫笼", "kind": "photo", "text": "秋夜檐角下吊着只细竹虫笼，侧旁一盏微温小油灯发着光。", "image": "res://assets/lore/photos/photo_07.jpg"},
	"photo.08": {"title": "照片·村口合影", "kind": "photo", "text": "十数名乡亲一齐站在村口大杉树荫底留下笑影，还能辨出尚是青年壮年的宗平、春枝、源藏和庄吉。", "image": "res://assets/lore/photos/photo_08.jpg"},
	"photo.09": {"title": "照片·灶台前", "kind": "photo", "text": "热汽腾起的灶台边，奶奶笑着揭开砂锅盖，桌上摆着几样家常菜。", "image": "res://assets/lore/photos/photo_09.jpg"},
	"photo.10": {"title": "照片·田埂上", "kind": "photo", "text": "田埂土道边，精力旺实的爷爷把三四岁的孩童稳稳架坐肩头，小手紧紧攒了一把沉甸甸黄熟新稻穗。", "image": "res://assets/lore/photos/photo_10.jpg"},
	"photo.11": {"title": "照片·屋檐下", "kind": "photo", "text": "霜鬓白头的老两口并坐农家檐前：爷爷架着老花眼镜翻查旧观察本，奶奶垂眼不紧不慢剥净青豆。", "image": "res://assets/lore/photos/photo_11.jpg"},
	"photo.12": {"title": "空相框", "kind": "photo", "text": "框中尚素白留空一只精致木框，背板粘着一小条字迹：“留给你。”", "image": "res://assets/lore/photos/photo_12.jpg"},
	"memory.fujino_sohei_1": {"title": "宗平说起开荒", "kind": "memory", "who": "藤野宗平", "text": "当年我刚接手整理《流萤风物志》，想在扉页写满华丽赞辞并按名头罗列大家；你爷爷拿铅笔划掉那些客套虚字，只留下甲虫时令与雨量实录。后来开荒收出头茬新米那锅饭，至今记得米香。"},
	"memory.fujino_sohei_2": {"title": "宗平说起婚礼", "kind": "memory", "who": "藤野宗平", "text": "他们俩办喜礼那天惊蛰宫难得热闹一回。整理风物志时奶奶劝我在书页外侧留一指空白给乡亲补记，还总温声说山泉润田、草虫报时都是护过村子的旧恩，不争高下。那天吃剩下的樱饼方子，她后来抄给了我们家。"},
	"memory.fujino_sohei_3": {"title": "宗平说起钥匙", "kind": "memory", "who": "藤野宗平", "text": "你爷爷临走前把生锈的农场木门钥匙与这封封口旧信一块托给了我，交代日后若有亲孙回到流萤村，就亲手交回。我攥着等了这些年，这回总算交妥差事了。"},
	"memory.kuze_moriichi_1": {"title": "守一说起晚钟", "kind": "memory", "who": "久世守一", "text": "庙里冷清那会儿，她仍清早擦净石灯笼、扫开两社石阶；你爷爷蹲后院测湿记虫道，赶不上饭点时她便掰干柿递过去。"},
	"memory.kuze_moriichi_2": {"title": "守一说起岁末", "kind": "memory", "who": "久世守一", "text": "搬去山下前他常在雨天檐下编花绳，临走留下张「双环结」绳谱草纸。她温声护庙不让人嚼舌根，岁末还总送杂煮方子来。"},
	"memory.kuze_moriichi_3": {"title": "守一说起神乐铃", "kind": "memory", "who": "久世守一", "text": "钟楼重新落定那阵钟声一响，恍惚和当年一模一样。她年轻守殿时早晚敲钟跳神乐摇过的这枚旧铜神乐铃，老头子替她收好存到了今天，现在拿回家摆在屋里，她看见必定舒心。"},
	"memory.fujino_harue_1": {"title": "春枝说起腌梅子", "kind": "memory", "who": "藤野春枝", "text": "当年我和她最爱缩在庙廊下偷吃脆米饼，有回怕人撞见塞急了，憋红脸差点呛着！她给的喜庆红豆饭方子，这会儿拿给你。"},
	"memory.fujino_harue_2": {"title": "春枝说起针脚", "kind": "memory", "who": "藤野春枝", "text": "她做针线一向极细密，唯独老衣柜那套祭服左袖口缝得歪歪斜斜——那哪是她的手艺，分明是你爷爷趁她出门笨手替她补的。"},
	"memory.saegusa_toshi_1": {"title": "登志说起山菜", "kind": "memory", "who": "三枝登志", "text": "上日向坡采草时总见你爷爷用吸水纸夹虫残叶；奶奶教我灰水浆洗旧纸、送了我这片山樱叶，顺带留下焯水芋头炖菜方子。"},
	"memory.kurokawa_genzo_1": {"title": "源藏说起铁框", "kind": "memory", "who": "黑川源藏", "text": "当年他来铺里订造防潮虫箱哑光铜扣，多亏奶奶拎草绳结替小活解围；他那副使了一辈子的捕虫网铁框也是我打的，找旧木箱后头准在。"},
	"memory.hamano_shokichi_1": {"title": "庄吉说起借船", "kind": "memory", "who": "滨野庄吉", "text": "退潮他蹲礁石边记海虫预测气压，奶奶则教我熏松烟护麻绳。后来他还借船出海看礁虫，一尾鱼没钓着，倒拎了整罐虫上岸！"},
	"memory.katayama_fumi_1": {"title": "文说起裁判", "kind": "memory", "who": "片山文", "text": "当年我在石桌前同你爷爷下棋，输了怪桌歪，奶奶笑递辣米果打趣；爷爷拿炭笔夸过我那步反击妙手。"},
	"memory.kuze_kozumi_1": {"title": "小澄说起鸟叫", "kind": "memory", "who": "久世小澄", "text": "社库杉木匣里留着奶奶记候鸟扫阶的手札，还有爷爷画的甲虫翅脉与躲雨树洞。爷爷说奶奶常讲清源与惊蛰各自有本分。"},
	"memory.tadokoro_hiyori_1": {"title": "日和说起迷路", "kind": "memory", "who": "田所日和", "text": "长辈讲当年你爷爷常在平树桩陪娃娃斗虫，不许挂羞辱败虫的木牌，总拿木块垫翻肚的虫爬起身；奶奶则分给大家布头巾跟脆萝卜干。"},
	"memory.asakura_masaomi_1": {"title": "正臣说起糖", "kind": "memory", "who": "朝仓正臣", "text": "少年时见你奶奶常顺手扫通两社荒草小路，临下山总向清源泉眼正经行礼；爷爷就在石阶下静静速写甲虫，还随手送了我一张萤火虫草图。"},
	"memory.hanai_yui_1": {"title": "结衣说起改菜", "kind": "memory", "who": "花井结衣", "text": "店里旧菜谱本夹着奶奶写的土方：山桃野木莓熬酱容易甜腻，掺一撮微焙海盐和紫苏碎正合适！纸背还有爷爷标的招虫花期。"},
	"memory.kashiwagi_miki_1": {"title": "美纪说起故事", "kind": "memory", "who": "柏木美纪", "text": "夏夜纳凉时你奶奶爱把手影故事讲半截留给娃们接尾；你爷爷在旁含着草叶和空细芦管吹出虫鸣声替大家胡编的故事配音效。"},
	"keepsake.kagura_bell": {"title": "神乐铃", "kind": "keepsake", "text": "奶奶当年在惊蛰宫举行祭礼手执的铜神乐铃。守一珍重存放在庙中旧柜，直到钟楼修复妥当方亲手交还给你。", "image": "res://assets/items/keepsake/keepsake_kagura_bell_icon.png"},
	"keepsake.miko_robe": {"title": "叠好的巫女服", "kind": "keepsake", "text": "主卧老木衣柜最底层叠着套白衣绯袴，布料虽已浆洗发白，左袖口偏偏留着几针松紧不一、歪歪斜斜的补线。", "image": "res://assets/items/keepsake/keepsake_miko_robe_icon.png"},
	"letter.grandma": {"title": "奶奶的信", "kind": "letter", "text": "村长带到农庄门前转交的一封旧信，奶奶起笔极缓，字迹落得平正笃定：“我们没能见你一面。这块地不大，种什么都好，过得自在就好。屋里有你爷爷的笔记，他一辈子都在看虫子。种地、浇水、收拾地这些基础的活儿，我都写在一本手记里了，跟他的笔记收在一块儿，有不懂的就翻翻。”", "image": "res://assets/items/keepsake/keepsake_letter_icon.png"},
	"tip.grandpa.farm": {"title": "爷爷的窍门·种地", "kind": "note", "text": "翻开种子布袋夹着一张爷爷手迹：“地得先抡锄刨松，下种后每日浇透一轮水，碰上落雨天恰好歇手省事。萝卜与芜菁熟得快，土豆虽慢些却耐放不坏。起完茬的空垄莫搁荒，接茬补播下一季。袋底这点籽够你先练手了。”"},
	"tip.grandpa.bug": {"title": "爷爷的窍门·捉虫", "kind": "note", "text": "榊怜司指着这页说当年夹在店里：“捕虫千万莫急吼吼死追。先站定脚跟细盯——草叶尖晃动处、粗糙树皮面以及湿石底，等它停定最省事。出手落网要干脆，扑空就耐性候它再次落稳。早间带露，虫子懒散，极易下手。”"},
	"tip.grandpa.fish": {"title": "爷爷的窍门·钓鱼", "kind": "note", "text": "滨野庄吉连带钓竿一并递出这页，说是寄存在竿袋的字条：“等浮漂稳稳没进水面再提竿，轻抖一记可别急着猛扯。挂上活饵上钩快得多。清早跟日落鱼口最好。拽线时看大鱼朝哪边猛窜，先顺力放一小段，硬绷准断线。”"},
	"tip.grandpa.stone": {"title": "爷爷的窍门·翻石头", "kind": "note", "text": "攒满第三种昆虫那天，你在旧笔录夹页里抖出这一条：“屋檐外头或道边半埋土里的平板石块，有空掀开瞅瞅——底下最常躲着避光小家伙。观察完切记原样替它盖回原处，不出几天还会招来新房客。”"},
	"tip.grandpa.trial": {"title": "爷爷的窍门·试炼之窟", "kind": "note", "text": "惊蛰宫山门刚修好，旧木牌背面落出一页字：“山门后背那个幽深岩洞老人唤作试炼之窟，层层深入越往底越凶险，每逢十层还守着专等切磋斗虫的人。虫子定得喂壮些再去试探，实在不敌便原路退回，切莫蛮拼。”"},
	"tip.grandpa.gu": {"title": "爷爷的窍门·养蛊瓮", "kind": "note", "text": "修完拜殿那日供桌桌脚底下压着一张纸：“她听说老辈传过一种养蛊瓮法：将三到六只同阶同类、皆为头一级的虫同封瓮中，三天后再启封，唯余最壮的一头，往后长进极迅猛。我素来爱惜虫儿没舍得试。真要启用，莫再惦念另几只。”"},
	"tip.grandpa.fusion": {"title": "爷爷的窍门·融合", "kind": "note", "text": "本殿合拢落成那天，顶梁飘下一张陈年散页：“此殿内可将两只虫合为一头新虫。虽重回一级起步，却能兼承双亲绝技——招式至多保留四样，天生特长二择其一。合体所得再不可重融，动手前务必拿稳主意。”"},
	"tip.grandpa.spirit_fox": {"title": "爷爷的残页·地藏小祠", "kind": "note", "text": "风铃巷地藏小祠檐前入夜偶尔飘过一点幽微灯火，走近两步即无影踪。她听罢笑我眼花，说是灵狐深夜悄悄前来讨份供果。"},
	"tip.grandpa.spirit_kappa": {"title": "爷爷的残页·洗布处", "kind": "note", "text": "雨天绕道风铃巷河畔洗布处，浑浊水面上总有影子悄然推波游过，既不是游鱼也绝非青蛙。可雨水一歇又全归无形。"},
	"tip.grandpa.spirit_thunder": {"title": "爷爷的残页·焦树", "kind": "note", "text": "遭过天雷劈黑的那株老焦树根底，雷雨交加之夜竟传出闷鼓似的奇特的虫鸣，一声沉过一声，合着天穹惊雷一齐震响。"},
	"tip.grandpa.spirit_frost": {"title": "爷爷的残页·泉眼", "kind": "note", "text": "落雪冬晨踏上御岳，泉眼石栏边惊起一只通体白透的冷蝶，双翅宛如覆着薄霜。紧追数步之后，蝶影转眼便融进了飘雪里。"},
	"tip.grandpa.spirit_moon": {"title": "爷爷的残页·竹林", "kind": "note", "text": "满月清夜走进月影竹林深处，林风忽然送来浓郁野蜜糖香，银白月光下竟有只浅青大飞蛾静静歇在新竹笋尖上。"},
	"tip.grandpa.spirit_lantern": {"title": "爷爷的残页·草坪", "kind": "note", "text": "盛夏夜提着竹灯走过神社旁那片看花火的开阔草坪，忽有一只翼片莹亮剔透的飞蛾绕光飞舞，只等灯笼稳稳挂妥，便也安安静静停靠不再离开。"},
	"tip.grandpa.spirit_lava": {"title": "爷爷的残页·地狱谷", "kind": "note", "text": "云隐温泉深处地狱谷热雾翻涌，竟有通体透红的甲虫伏行其间，滚石炙脚无法落步。当地长辈提点，唯独携一根曾被惊雷劈焦的木料前去才肯现身。"},
	"tip.grandpa.spirit_cave": {"title": "爷爷的残页·洞厅", "kind": "note", "text": "伏流洞内最宽敞的那座天然洞厅，白天持火把照去平平无奇；唯有夜深万籁俱寂之时，岩穹高顶方才星星点点自个泛起微光。"},
	"tip.grandpa.spirit_crystal": {"title": "爷爷的残页·水脉源头", "kind": "note", "text": "伏流洞水脉源头岩缝之中闪过只犹如透明水晶凝成的细蝎，一晃眼又缩进黑缝里。巧的是那日衣兜正好揣了块从山矿里凿出的矿石，伴着步子叮当敲响。"},
	"diary.spring": {"title": "奶奶的日记·春", "kind": "diary", "text": "冻土软开了，该翻松菜畦点下芜菁、土豆和草莓苗。篱笆外冒出几丛嫩野蒜，清晨掐一把回来切碎炒蛋最下饭。菜叶上常停着吃蚜虫的红瓢虫和菜粉蝶，除草时留心别惊散了它们。八号广场有巡回马戏团，十九号是春山巡游盖章赛，记得出门凑份春景热闹。"},
	"diary.summer": {"title": "奶奶的日记·夏", "kind": "diary", "text": "日头毒起来，玉米、番茄和网纹甜瓜正猛长个儿，早晚得各浇透一轮水。山阴树底下的野木莓透着红，摘几颗吃着酸甜解腻。昼夜蝉声一响，夜里锹形虫爱往老树流汁处爬，溪边萤火虫一明一暗的。六号是斗虫大会，十六号泉水花火祭，二十四号港里有海上舟宴。"},
	"diary.autumn": {"title": "奶奶的日记·秋", "kind": "diary", "text": "入秋满地皆实，南瓜、红薯、稻谷和大根接连往屋檐下收。湿润秋雨过后林子里容易冒香菇，得挎篮去林间转两圈。夜风一起，草窝里蟋蟀、金钟儿和纺织娘此起彼伏唱整宿，田埂尽是红蜻蜓。八号秋丰收祭，十六号秋钓鱼大会，二十四号入夜还有百鬼夜行祭。"},
	"diary.winter": {"title": "奶奶的日记·冬", "kind": "diary", "text": "霜降后露地能栽的菜蔬少，索性腾出工夫打磨农具、劈齐柴禾。林间湿滑枯木背阴处常藏野生金针菇。大多虫子都钻进朽树皮缝或扁石底下熬冬，翻动时记得放轻手脚。十四号冬物产与工艺展，二十八号岁末祈福祭转眼便到，又安稳过完这一年。"},
	"keepsake.letter_to_grandpa": {"title": "给爷爷的信", "kind": "keepsake", "text": "旧木橱角抽屉底层压着的一封平信，是当年奶奶捎给远行查勘虫迹的爷爷写的：“地里种的豆子全开出小花了，事情忙完便早日归家。”", "image": "res://assets/items/keepsake/keepsake_letter_icon.png"},
	"keepsake.sewing_box": {"title": "针线盒", "kind": "keepsake", "text": "翻检储物木箱时无意间摸出一只陈旧针线盒，红缎衬里还稳稳塞着一只手工缝给幼童玩耍的小布老虎。", "image": "res://assets/items/keepsake/keepsake_sewing_box_icon.png"},
	"keepsake.tea_bowls": {"title": "一对茶碗", "kind": "keepsake", "text": "一大一小两只粗陶茶碗。小的那只口沿崩了块缺，奶奶一直不舍得扔。", "image": "res://assets/items/keepsake/keepsake_tea_bowls_icon.png"},
	"keepsake.net_frame": {"title": "爷爷的捕虫网铁框", "kind": "keepsake", "text": "老储物箱背后斜倚着一面磨出温润亮光的熟铁捕虫网框。黑川源藏手打成型的家伙，伴着爷爷踏遍山林整整一生。", "image": "res://assets/items/keepsake/keepsake_net_frame_icon.png"},
	"grandma_recipe.chestnut_rice": {"title": "奶奶的菜谱·栗子饭", "kind": "recipe", "text": "山栗剥壳沁水一宿再同米下锅。他剥栗仁总是剥一半偷吃一半。"},
	"grandma_recipe.red_bean_rice": {"title": "奶奶的菜谱·红豆饭", "kind": "recipe", "text": "赤红豆先下锅煮至软韧，留存红褐煮豆原汤来浸泡新米，蒸出的饭粒才油润喜庆。逢家有吉庆必炊这一锅。"},
	"grandma_recipe.chikuzen": {"title": "奶奶的菜谱·筑前煮", "kind": "recipe", "text": "根菜切滚刀块翻炒，浇汤文火炖透。宗平过来搭把手那天得多煮一碗。"},
	"grandma_recipe.taro_stew": {"title": "奶奶的菜谱·芋头炖菜", "kind": "recipe", "text": "芋头得先过滚水焯掉涩汁，不然他嫌扎嘴。慢煨到筷尖一碰便透。"},
	"grandma_recipe.pumpkin_stew": {"title": "奶奶的菜谱·南瓜炖菜", "kind": "recipe", "text": "深绿日本南瓜连硬皮斩大块，白糖仅点极少许提鲜，靠熟南瓜底蕴里本身的甘粉香取胜。夹在笔记这页旁角至今泛了一圈淡淡汤印。"},
	"grandma_recipe.zoni": {"title": "奶奶的菜谱·杂煮", "kind": "recipe", "text": "岁末炖满锅热汤，年糕烤出脆皮再下。盛一大碗送上山，守一过冬怪冷清。"},
	"grandma_recipe.sakura_mochi": {"title": "奶奶的菜谱·樱饼", "kind": "recipe", "text": "熟糯米团包进豆沙馅，外卷一片盐渍樱叶。当年成亲时蒸了满满一盘。"},
	"grandma_recipe.ume_juice": {"title": "奶奶的菜谱·梅子汁", "kind": "recipe", "text": "（手记末夹的种子袋纸条背页）青脆梅洗去灰尘阴晾半干，一层鲜梅叠一层白糖密封置足一个月，盛夏舀浆兑凉井水正消暑。"},
}

## 这一类还有没拿到的页（按顺序第一张），没有为空。
static func next_page(method: String, got: Dictionary) -> String:
	for id in PAGES.get(method, []):
		if not got.has(id): return str(id)
	return ""

## 拿到的散页数（观察笔记·一～二十四）。
static func pages_owned(got: Dictionary) -> int:
	var n := 0
	for i in range(1, PAGE_TOTAL + 1):
		if got.has("note.grandpa_%d" % i): n += 1
	return n

## 拿到这几样以后跟着来的（照片、菜谱）。
static func followers(id: String) -> Array:
	var out := []
	if PHOTO_WITH.has(id): out.append(PHOTO_WITH[id])
	if RECIPE_WITH.has(id): out.append(RECIPE_WITH[id])
	return out

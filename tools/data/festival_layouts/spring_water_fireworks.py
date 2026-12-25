# 泉水花火祭的节日地图（2026-11-09，惊蛰宫没完全修好时：清源神社）。整座清源神社是夜祭现场：一之鸟居进门看节目牌，
# 参道两边摆夜祭摊位，上台阶到社务所前挑花笺、写心愿，八点在神乐殿东边的观赏草坪和泉眼岸边看泉眼上空的花火。
# 每人站哪按原件 docs/design_source/festival_mail_v1_4/festivals/spring_water_fireworks.md 第 5、12 节岗位和第 14 节活动前台词定。
FESTIVAL = "festival.spring_water_fireworks"
STALL = "#e07a5f"
MAPS = {
    "misake": {
        "title": "泉水花火祭 · 清源神社（惊蛰宫修好前）",
        "note": "一之鸟居进门看节目牌 → 参道两边夜祭摊位 → 台阶上社务所前花笺摊、写愿台 → 神乐殿前主持 → 东边观赏草坪、泉眼岸边、桥上看花火。摊位、花笺摊、写愿台、观赏席、节目牌、路线牌是要新画的布置。",
        "view": (8, 12, 78, 96),
        "decor": [
            (53, 17, 10, 2, "花火（泉眼上空）", "#f9c74f"),
            (42, 89, 2, 1, "节目牌", "#6b4f2a"),
            (30, 65, 3, 2, "夜祭摊位", STALL), (30, 70, 3, 2, "夜祭摊位", STALL), (30, 75, 3, 2, "夜祭摊位", STALL),
            (30, 80, 3, 2, "夜祭摊位", STALL), (30, 85, 3, 2, "夜祭摊位", STALL),
            (43, 66, 3, 2, "夜祭摊位", STALL), (43, 71, 3, 2, "夜祭摊位", STALL), (43, 76, 3, 2, "夜祭摊位", STALL),
            (43, 82, 3, 2, "夜祭摊位", STALL),
            (50, 74, 4, 1, "休息长凳", "#a1887f"),
            (41, 50, 1, 1, "路线牌", "#6b4f2a"),
            (27, 44, 6, 2, "花笺摊", "#d4a5c9"),
            (26, 50, 3, 1, "写愿台", "#c8b6e2"), (31, 50, 3, 1, "写愿台", "#c8b6e2"),
            (54, 43, 4, 2, "观赏席", "#f4e1a1"), (59, 45, 3, 3, "观赏席", "#f4e1a1"), (55, 48, 4, 2, "观赏席", "#f4e1a1"),
        ],
    },
}
ZONES = {
    "主持": ("#d62828", "主持"),
    "引导": ("#e76f51", "入场、引导"),
    "花笺": ("#9b5de5", "花笺摊、写愿台"),
    "神社": ("#6d597a", "社务所、拜殿前"),
    "草坪": ("#1d3557", "观赏草坪"),
    "泉边": ("#2a9d8f", "泉眼岸边、桥上、对岸"),
    "摊位": ("#c8553d", "夜祭摊位"),
    "参道": ("#8d6e63", "参道、鸟居、石灯笼"),
}
# (编号, 地图, x, y, 朝向, 区, 在干什么, 走动的点[格]或 None)
PEOPLE = [
    # 进门：一之鸟居、节目牌
    ("takahashi_yuki", "misake", 41, 90, "down", "引导", "在一之鸟居边守着节目牌，告诉进门的人开放时间和观赏安排", None),
    ("fujino_sohei", "misake", 43, 90, "up", "参道", "当了村长也照样站在节目牌前看今夜的节目", None),
    ("saegusa_wataru", "misake", 44, 89, "left", "参道", "先把散场安排看清楚，再进去逛", None),
    # 夜祭摊位
    ("hanai_shogo", "misake", 35, 66, "left", "摊位", "沿着摊位一路闻香气，今天不评论谁家的做法", [(35, 77), (42, 72)]),
    ("hanai_yui", "misake", 33, 71, "left", "摊位", "在摊位前看圆圆的点心，想起花笺上的团花", None),
    ("morita_tetsuo", "misake", 40, 70, "down", "摊位", "看石灯笼和摊位之间留的空，走动方不方便", None),
    ("tadokoro_jin", "misake", 42, 79, "up", "摊位", "和澄江一起慢慢逛摊位，想今晚的愿望", [(42, 66)]),
    ("tadokoro_sumie", "misake", 42, 80, "up", "摊位", "说好了和仁一起多逛一会儿", [(42, 67)]),
    ("nomura_keisuke", "misake", 42, 82, "right", "摊位", "陪家里人在摊位前停一会儿，不赶路", None),
    ("nomura_momo", "misake", 42, 83, "right", "摊位", "看摊位上的小灯，想在花笺上画一盏", None),
    ("nomura_miho", "misake", 40, 82, "right", "摊位", "看这里的夜祭和自己以前习惯的哪里不一样", None),
    ("urata_minoru", "misake", 35, 81, "left", "摊位", "站在平地上看热闹，挺自在", None),
    ("tachibana_yuma", "misake", 37, 85, "up", "摊位", "夜祭探访：从摊位一路逛到上面的神社", [(38, 57), (40, 46)]),
    # 参道、台阶
    ("mizusawa_toru", "misake", 42, 60, "left", "参道", "在二之鸟居下看石灯笼：灯够看清东西就行", None),
    ("saegusa_toshi", "misake", 33, 58, "right", "参道", "在二之鸟居边找地方坐下，看参道的灯", None),
    ("hayase_seiichi", "misake", 42, 51, "up", "参道", "上了台阶照路线牌走，不跟着熟路的人", None),
    # 社务所前：花笺摊、写愿台
    ("oribe_anzu", "misake", 26, 45, "down", "花笺", "在花笺摊后招呼大家挑花纹，好不好看可以认真聊", None),
    ("kuze_kozumi", "misake", 27, 46, "up", "花笺", "看花笺上的小图案，喜欢哪个挑哪个", None),
    ("hanai_yu", "misake", 29, 46, "up", "花笺", "自己挑花纹，挑得慢也没关系", None),
    ("kashiwagi_saho", "misake", 31, 46, "up", "花笺", "听了推荐，最后那一下自己决定", None),
    ("kurokawa_suzune", "misake", 33, 45, "left", "花笺", "在摊子边上挑细一点的花纹", None),
    ("katagiri_gaku", "misake", 30, 47, "up", "花笺", "挑花笺挑得比想的久，总想再看旁边那张", None),
    ("morita_maho", "misake", 32, 47, "up", "花笺", "陪着看花纹，忍着不替人拿", None),
    ("matsubara_noriko", "misake", 26, 51, "up", "花笺", "在写愿台写早就想好的那句，不替家里人选", None),
    ("matsubara_yota", "misake", 27, 49, "down", "花笺", "想给愿望起个名字，可写不下", None),
    ("nanjo_ritsu", "misake", 28, 51, "up", "花笺", "愿望只写一句，想补充的三条放在心里", None),
    ("kashiwagi_suzu", "misake", 32, 49, "down", "花笺", "画花笺时特意留一块空白给风", None),
    ("tadokoro_hiyori", "misake", 31, 51, "up", "花笺", "花笺上不写明年一定要赢，在想别的", None),
    ("hayase_itsuki", "misake", 33, 51, "up", "花笺", "拿着纸还没想好写什么，先看一会儿", None),
    ("kashiwagi_nobuhiko", "misake", 34, 50, "left", "花笺", "在写愿台边看孩子写，不催也不问", None),
    # 社务所、拜殿前
    ("kuze_moriichi", "misake", 20, 46, "up", "神社", "在社务所前抽签，笑问签能不能替他收东西", None),
    ("fujino_harue", "misake", 24, 48, "right", "神社", "在社务所边坐一会儿，看大家挑花笺的颜色", None),
    ("asakura_chinatsu", "misake", 34, 42, "down", "神社", "把自己的花笺藏在身后，不让人猜", None),
    ("matsubara_kosuke", "misake", 40, 44, "right", "神社", "把花笺夹好护住边角，留作纪念", None),
    ("saeki_shiro", "misake", 41, 41, "up", "神社", "在拜殿檐下的灯笼底下看颜色", None),
    ("kashiwagi_miki", "misake", 45, 43, "left", "神社", "看别人的花笺，忍不住在心里编成故事", None),
    # 神乐殿前主持
    ("asakura_masaomi", "misake", 50, 46, "down", "主持", "在神乐殿前主持：愿签和观赏的安排都写在牌上", None),
    # 观赏草坪
    ("asakura_nao", "misake", 54, 46, "left", "引导", "在观赏草坪口指路，在草坪和泉眼岸边之间来回", [(56, 38), (60, 50)]),
    ("oribe_saya", "misake", 58, 42, "up", "草坪", "在草坪最前面等颜色最淡的那一组", None),
    ("katayama_tatsuo", "misake", 55, 42, "up", "草坪", "今晚当观众，掌声要有开头、停顿和收尾", None),
    ("katayama_fumi", "misake", 56, 44, "up", "草坪", "挑好了自己喜欢的花纹，坐在观赏席上", None),
    ("hanai_kano", "misake", 60, 44, "up", "草坪", "一个人看也自在，不替谁安排座位", None),
    ("mizusawa_shugo", "misake", 61, 47, "up", "草坪", "写好一句简单的愿望，坐着等花火", None),
    ("kurokawa_genzo", "misake", 57, 46, "up", "草坪", "端详花笺的线条，空白留得好不好", None),
    ("hayase_azusa", "misake", 54, 49, "up", "草坪", "拿着和平时不一样的花纹找位置", None),
    ("sakaki_reiji", "misake", 58, 50, "up", "草坪", "找了个能坐着看的位置，不来回折腾", None),
    ("matsubara_haruto", "misake", 56, 40, "down", "草坪", "四处问一声愿不愿意一起看，听人家的回答", [(54, 51), (37, 51), (54, 51)]),
    # 泉眼岸边、神木、桥上、对岸
    ("mizusawa_nao", "misake", 53, 33, "up", "泉边", "在泉眼岸边把花笺上的愿望小声读给自己听", None),
    ("morita_fumie", "misake", 57, 31, "up", "泉边", "拿着最亮颜色的花笺在泉眼边等", None),
    ("takahashi_osamu", "misake", 59, 35, "up", "泉边", "花笺上写了一句，在岸边等花火", None),
    ("hamano_shokichi", "misake", 55, 36, "up", "泉边", "在泉眼边先看今年这一晚，不讲过去的故事", None),
    ("hamano_konagi", "misake", 56, 37, "up", "泉边", "在外公旁边把花笺的样子画进给爸妈的信里", None),
    ("matsubara_rio", "misake", 51, 31, "up", "泉边", "选了好看的花笺，在泉眼边找位置", None),
    ("kuno_saku", "misake", 44, 31, "right", "泉边", "在神木边找了个不挡路的位置", None),
    ("urata_iwao", "misake", 63, 40, "up", "泉边", "站在桥上听灯边装饰轻轻碰响", None),
    ("hamano_minato", "misake", 68, 44, "up", "泉边", "过了桥在对岸找个舒服的地方，慢慢看", None),
]

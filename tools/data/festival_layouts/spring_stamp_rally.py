# 春山巡游盖章赛的节日地图（2026-11-09：五张图）。商店街广场是集合区和起终点（原样板：报名桌、路线牌、活动旗帜），
# 另外四个盖章点在风铃巷共用水井、清源神社拜殿前、蝉时雨森林古树下、月影竹林湖边空地（游戏里 runtime/festival_games.gd 的 STAMPS）。
# 原件补充规则：56 人全到集合场地，跑图选手是田所日和、朝仓千夏、早濑树、松原晴人、橘悠真，其余为观众／场务。
# 这里画比赛进行中的样子：五位选手分散在各个盖章点，每个点一位场务守盖章台，几位住在附近的人在路边加油，其余的人在广场等。
# 原件还没写这场的全员台词，“在干什么”按身份暂定。
FESTIVAL = "festival.spring_stamp_rally"
STAMP = "#e63946"
MAPS = {
    "shop_street": {
        "title": "春山巡游盖章赛 · 流萤商店街（集合区、起点终点、①号盖章点）",
        "note": "广场北口是起点终点线，告示板前是①号盖章台，报名桌、路线牌在广场里；大家在终点线边等选手回来，广场南边歇脚聊天，大街、店门口、石桥、小公园、去风铃巷的路边也有人。报名桌、盖章台、路线牌、起点终点线、沿街活动旗帜是要新画的布置。",
        "view": (0, 4, 96, 68),
        "decor": [
            (39, 37, 6, 1, "起点·终点", "#f2c14e"), (45, 37, 4, 1, "起点·终点", "#f2c14e"),
            (52, 38, 3, 1, "报名桌", "#8e6c4a"),   # 2026-11-22 广场改版：挪到起点拱门东边，不挡选手往返的路
            (37, 46, 1, 1, "①", STAMP),   # 2026-11-22 广场改版后告示板在 (55,45)，盖章桩跟到告示板右前方，不挡去盖章和回会场的路
            (38, 41, 3, 1, "路线牌", "#6b4f2a"),   # 广场西侧，不挡选手往返的路
        ],
    },
    "furinkoji": {
        "title": "春山巡游盖章赛 · 风铃巷（②号盖章点：共用水井）",
        "note": "片山文在水井边守②号盖章台，辰夫在旁边给选手大声加油；野村一家在自家门前的路边看。盖章台是要新画的布置。",
        "view": (18, 26, 62, 60),
        "decor": [(36, 43, 1, 1, "②", STAMP)],
    },
    "misake": {
        "title": "春山巡游盖章赛 · 清源神社（③号盖章点：拜殿前）",
        "note": "巫女杏守③号盖章台；千夏跑回自家神社盖章，宫司在旁边看着不放水，禰宜在台阶上给选手指路。",
        "view": (16, 30, 66, 58),
        "decor": [(40, 43, 1, 1, "③", STAMP)],
    },
    "cicada_forest": {
        "title": "春山巡游盖章赛 · 蝉时雨森林（④号盖章点：古树下）",
        "note": "测绘员朔熟悉林间步道，守④号盖章台；登志带着外甥航在古树边采草，顺便看选手。",
        "view": (34, 30, 72, 54),
        "decor": [(54, 44, 1, 1, "④", STAMP)],
    },
    "bamboo_grove": {
        "title": "春山巡游盖章赛 · 月影竹林（⑤号盖章点：湖边空地）",
        "note": "器材整理的怜司在湖边空地守⑤号盖章台；沙耶在湖边看竹子的颜色。",
        "view": (6, 26, 50, 52),
        "decor": [(32, 42, 1, 1, "⑤", STAMP)],
    },
}
ZONES = {
    "主持": ("#d62828", "主持、场务（守盖章台）"),
    "选手": ("#2f6fb5", "跑图选手"),
    "终点": ("#f4a261", "终点线边等选手"),
    "广场": ("#1d3557", "广场里歇脚、看路线"),
    "街上": ("#2a9d8f", "大街、店门口、石桥、小公园"),
    "加油": ("#9b5de5", "盖章点附近加油的人"),
}
SS, FK, MS, CF, BG = "shop_street", "furinkoji", "misake", "cicada_forest", "bamboo_grove"
# (编号, 地图, x, y, 朝向, 区, 在干什么, 走动的点[格]或 None)
PEOPLE = [
    # 商店街：主持、①号盖章台、选手
    ("fujino_sohei", SS, 42, 41, "down", "主持", "在报名桌发盖章卡、讲规则", None),
    ("takahashi_yuki", SS, 48, 41, "left", "主持", "守着告示板前的①号盖章台", None),
    ("tachibana_yuma", SS, 21, 53, "up", "选手", "在①号盖了章，往风铃巷跑", [(28, 40), (40, 9)]),
    # 终点线边
    ("tadokoro_jin", SS, 24, 56, "up", "终点", "在终点线边等日和回来", None),
    ("tadokoro_sumie", SS, 42, 40, "up", "终点", "和仁一起等女儿", None),
    ("matsubara_yota", SS, 48, 38, "up", "终点", "在终点线边跟着喊加油", None),
    ("matsubara_kosuke", SS, 28, 56, "up", "终点", "等晴人回来", None),
    ("matsubara_noriko", SS, 50, 40, "up", "终点", "在终点线边等儿子", None),
    ("matsubara_rio", SS, 30, 56, "up", "终点", "看着终点线，算哥哥大概什么时候回来", None),
    ("hayase_seiichi", SS, 32, 56, "up", "终点", "等树回来，看他是不是照路线牌走的", None),
    ("hayase_azusa", SS, 33, 55, "up", "终点", "在终点线边等弟弟", None),
    # 广场：路线牌、报名桌、南边歇脚
    ("nanjo_ritsu", SS, 50, 44, "up", "广场", "看路线牌，算五个点怎么走最近", None),
    ("saeki_shiro", SS, 52, 44, "up", "广场", "看路线牌，林子里那一段他熟", None),
    ("katagiri_gaku", SS, 42, 43, "up", "广场", "在报名桌前问规则，想报又怕跑不过", None),
    ("morita_maho", SS, 43, 43, "up", "广场", "陪岳看报名表", None),
    ("kuze_moriichi", SS, 40, 46, "right", "广场", "坐在广场边看人跑来跑去", None),
    ("kuze_kozumi", SS, 42, 48, "up", "广场", "在广场等着看谁先回来", None),
    ("fujino_harue", SS, 45, 46, "up", "广场", "在广场等宗平忙完", None),
    ("hamano_shokichi", SS, 48, 48, "left", "广场", "讲自己年轻时跑得多快", None),
    ("hamano_konagi", SS, 47, 48, "up", "广场", "听外公讲，算他又说大了多少", None),
    ("hamano_minato", SS, 50, 48, "left", "广场", "在广场慢慢看，不急", None),
    ("kashiwagi_nobuhiko", SS, 51, 46, "left", "广场", "带孩子看比赛", None),
    ("kashiwagi_miki", SS, 52, 48, "up", "广场", "听回来的人讲路上的事", None),
    ("kashiwagi_saho", SS, 50, 50, "up", "广场", "猜谁会先回来", None),
    ("kashiwagi_suzu", SS, 52, 49, "up", "广场", "画跑过去的人", None),
    # 大街、店门口、石桥、小公园、去风铃巷的路边
    ("hanai_shogo", SS, 57, 38, "down", "街上", "在餐馆门口看比赛", None),
    ("hanai_kano", SS, 59, 39, "down", "街上", "在餐馆门口看比赛", None),
    ("hanai_yui", SS, 61, 40, "left", "街上", "在大街上看选手跑过", None),
    ("hanai_yu", SS, 55, 41, "up", "街上", "在大街上看选手跑过", None),
    ("mizusawa_shugo", SS, 29, 38, "right", "街上", "在大街上看着，有人跑累了好照应", None),
    ("mizusawa_nao", SS, 27, 38, "down", "街上", "在杂货店前看热闹", None),
    ("mizusawa_toru", SS, 25, 38, "right", "街上", "在大街上看", None),
    ("kurokawa_genzo", SS, 19, 60, "right", "街上", "在铁匠铺门口看", None),
    ("kurokawa_suzune", SS, 21, 58, "right", "街上", "在铁匠铺门口看", None),
    ("morita_tetsuo", SS, 78, 42, "down", "街上", "在石桥上看选手从农场那边绕回来", None),
    ("morita_fumie", SS, 80, 41, "down", "街上", "在石桥上看", None),
    ("urata_iwao", SS, 89, 50, "left", "街上", "在河边小公园歇着看", None),
    ("urata_minoru", SS, 88, 50, "up", "街上", "在河边小公园歇着看", None),
    ("takahashi_osamu", SS, 25, 47, "left", "街上", "在去风铃巷的路边给跑过的人加油", None),
    # 风铃巷：②号盖章点
    ("katayama_fumi", FK, 35, 43, "right", "主持", "在共用水井边守②号盖章台，规则照章办", None),
    ("katayama_tatsuo", FK, 39, 45, "left", "加油", "在水井边给选手加油，喊得很有架势", None),
    ("matsubara_haruto", FK, 38, 44, "up", "选手", "在②号盖完章，招呼一声就跑", None),
    ("nomura_keisuke", FK, 33, 50, "up", "加油", "在自家门前的路边看选手跑过", None),
    ("nomura_miho", FK, 34, 51, "up", "加油", "在自家门前的路边看", None),
    ("nomura_momo", FK, 35, 50, "up", "加油", "在路边给选手拍手", None),
    # 清源神社：③号盖章点
    ("oribe_anzu", MS, 41, 43, "left", "主持", "在拜殿前守③号盖章台", None),
    ("asakura_chinatsu", MS, 38, 44, "up", "选手", "跑回自家神社盖③号章", None),
    ("asakura_masaomi", MS, 35, 42, "right", "加油", "看女儿跑来盖章，不放水", None),
    ("asakura_nao", MS, 40, 51, "down", "加油", "在台阶上给上来的选手指路", None),
    # 蝉时雨森林：④号盖章点
    ("kuno_saku", CF, 55, 44, "left", "主持", "熟悉林间步道，守着古树下的④号盖章台", None),
    ("hayase_itsuki", CF, 52, 46, "up", "选手", "跑到古树下盖④号章", None),
    ("saegusa_toshi", CF, 48, 42, "right", "加油", "在古树边采草，顺便看选手", None),
    ("saegusa_wataru", CF, 49, 43, "right", "加油", "陪姨母采草，看选手跑过", None),
    # 月影竹林：⑤号盖章点
    ("sakaki_reiji", BG, 33, 42, "left", "主持", "在湖边空地守⑤号盖章台", None),
    ("tadokoro_hiyori", BG, 30, 44, "up", "选手", "跑到湖边空地盖⑤号章", None),
    ("oribe_saya", BG, 24, 37, "up", "加油", "在湖边看竹子的颜色", None),
]

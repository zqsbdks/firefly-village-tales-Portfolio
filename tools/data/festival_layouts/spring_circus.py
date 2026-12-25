# 春巡回马戏团的节日地图（2026-11-09 用户认可第二版分布图）：整张终点站是节日现场。
# 每人站哪、朝哪、干什么按原件 docs/design_source/festival_mail_v1_4/festivals/spring_circus.md 第 12 节岗位和第 14 节活动前台词定。
# 格式见 tools/data/festival_layouts/README.md。
FESTIVAL = "festival.spring_circus"
MAPS = {
    "bus_stop": {
        "title": "春巡回马戏团 · 终点站（自由活动时；主秀另演过场）",
        "decor": [
            (45, 19, 9, 9, "马戏团大帐篷", "#d9534f"),
            (42, 21, 3, 5, "舞台（低台）", "#b07a45"),
            (32, 20, 9, 7, "观众席（长凳）", "#f3e2b3"),
            (24, 20, 3, 1, "套环", "#5b9bd5"),
            (24, 24, 3, 1, "找纸花", "#c77dba"),
            (57, 20, 3, 1, "接彩球", "#e8a33d"),
            (31, 12, 3, 1, "节目牌", "#6b4f2a"),
            (20, 13, 8, 1, "长椅（候车亭前）", "#a07850"),
            (13, 19, 3, 1, "小吃摊", "#e07a5f"),
            (61, 13, 1, 6, "入口彩门", "#f2c14e"),
            (54, 25, 3, 2, "后台道具", "#8d7b68"),
            (43, 10, 3, 2, "野餐垫", "#f4a6a6"),
            (8, 11, 4, 2, "马戏团大篷车", "#e76f51"),
        ],
    },
}
ZONES = {  # 区 → (颜色, 说明)
    "舞台": ("#d62828", "舞台和后台"),
    "观众": ("#1d3557", "观众席（面朝舞台）"),
    "套环": ("#2f6fb5", "套环摊"),
    "纸花": ("#8e44ad", "找纸花摊"),
    "接球": ("#d68910", "接彩球摊"),
    "节目牌": ("#6b4f2a", "节目牌"),
    "长椅": ("#7b5e3b", "候车亭前长椅"),
    "小吃": ("#c0392b", "小吃摊"),
    "入口": ("#b8860b", "入口"),
    "草地": ("#2e7d32", "草地、大路"),
    "大篷车": ("#e76f51", "大篷车"),
    "后台": ("#6d4c41", "后台道具旁"),
}

# (编号, 地图, x, y, 朝向, 区, 在干什么, 走动的点[格]或 None)
PEOPLE = [
    ("fujino_sohei", "bus_stop", 43, 23, "left", "舞台", "在舞台上主持开场", None),  # 藤野宗平
    ("sakaki_reiji", "bus_stop", 55, 24, "left", "舞台", "帐篷后台搬纸偶和箱子", None),  # 榊怜司
    ("asakura_chinatsu", "bus_stop", 25, 21, "up", "套环", "套环摊的志愿者", None),  # 朝仓千夏
    ("katayama_fumi", "bus_stop", 24, 19, "down", "套环", "来试套环（本场参加者）", None),  # 片山文
    ("morita_maho", "bus_stop", 27, 19, "down", "套环", "在几个摊之间转，先看再挑一样试", [(27, 19), (55, 19), (27, 23)]),  # 森田真帆
    ("hanai_kano", "bus_stop", 23, 23, "down", "纸花", "猜纸花藏在哪个杯子里", None),  # 花井佳乃
    ("kashiwagi_saho", "bus_stop", 24, 23, "down", "纸花", "想先猜纸花", None),  # 柏木纱穗
    ("kashiwagi_suzu", "bus_stop", 25, 23, "down", "纸花", "看纸花还没打开的样子", None),  # 柏木铃
    ("kashiwagi_nobuhiko", "bus_stop", 26, 23, "down", "纸花", "陪孩子一起猜", None),  # 柏木信彦
    ("kurokawa_suzune", "bus_stop", 27, 23, "down", "纸花", "细看纸花展开的边缘", None),  # 黑川铃音
    ("hayase_azusa", "bus_stop", 23, 25, "right", "纸花", "看大家发现纸花时的脸", None),  # 早濑梓
    ("nanjo_ritsu", "bus_stop", 27, 25, "left", "纸花", "看纸花展开的顺序", None),  # 南条律
    ("urata_minoru", "bus_stop", 25, 25, "up", "纸花", "想试找纸花", None),  # 浦田实
    ("hanai_yu", "bus_stop", 57, 19, "down", "接球", "看接球怎么提示", None),  # 花井悠
    ("katagiri_gaku", "bus_stop", 58, 19, "down", "接球", "看着手痒想试", None),  # 片桐岳
    ("tadokoro_jin", "bus_stop", 59, 19, "down", "接球", "想比比准头", None),  # 田所仁
    ("tadokoro_hiyori", "bus_stop", 60, 20, "left", "接球", "在摊边看谁最会逗人笑", None),  # 田所日和
    ("asakura_masaomi", "bus_stop", 31, 13, "up", "节目牌", "先把节目单看完", None),  # 朝仓正臣
    ("mizusawa_shugo", "bus_stop", 32, 13, "up", "节目牌", "带着节目单对照", None),  # 水泽修吾
    ("takahashi_yuki", "bus_stop", 33, 13, "up", "节目牌", "看节目顺序", None),  # 高桥由纪
    ("saegusa_wataru", "bus_stop", 30, 13, "up", "节目牌", "看散场时间", None),  # 三枝航
    ("mizusawa_nao", "bus_stop", 35, 12, "down", "节目牌", "坐在牌子旁画小节目单", None),  # 水泽奈绪
    ("saegusa_toshi", "bus_stop", 21, 13, "down", "长椅", "坐着歇，看得见不用挪", None),  # 三枝登志
    ("kuze_moriichi", "bus_stop", 23, 13, "down", "长椅", "坐着歇，惦记空箱变点心", None),  # 久世守一
    ("hamano_shokichi", "bus_stop", 25, 13, "down", "长椅", "比画以前看过的巡演", None),  # 滨野庄吉
    ("hamano_konagi", "bus_stop", 26, 13, "left", "长椅", "听外公比画", None),  # 滨野小凪
    ("hanai_shogo", "bus_stop", 13, 20, "up", "小吃", "闻着香味排队", None),  # 花井庄吾
    ("hanai_yui", "bus_stop", 15, 20, "up", "小吃", "觉得彩球像一盘点心", None),  # 花井结衣
    ("katayama_tatsuo", "bus_stop", 58, 16, "left", "入口", "在入口暖场，鞠躬表演", [(55, 16), (58, 16)]),  # 片山辰夫
    ("kashiwagi_miki", "bus_stop", 56, 17, "right", "入口", "看暖场怎么开头", None),  # 柏木美纪
    ("hayase_seiichi", "bus_stop", 60, 18, "left", "入口", "守着出入口", None),  # 早濑诚一
    ("hamano_minato", "bus_stop", 44, 12, "down", "草地", "坐在野餐垫上看大家忙活", None),  # 滨野凑
    ("tachibana_yuma", "bus_stop", 38, 16, "right", "草地", "边走边记巡演见闻", [(44, 15), (50, 16), (38, 16)]),  # 橘悠真
    ("hayase_itsuki", "bus_stop", 12, 12, "left", "大篷车", "围着大篷车转，想看箱子", [(12, 12), (12, 14), (16, 13)]),  # 早濑树
    ("kurokawa_genzo", "bus_stop", 39, 21, "right", "观众", "前排看低台平衡", None),  # 黑川源藏
    ("matsubara_yota", "bus_stop", 39, 22, "right", "观众", "前排盯住箱子两边", None),  # 松原叶太
    ("matsubara_noriko", "bus_stop", 39, 23, "right", "观众", "等空箱魔术", None),  # 松原纪子
    ("nomura_momo", "bus_stop", 39, 24, "right", "观众", "前排等纸鸽展开", None),  # 野村桃
    ("asakura_nao", "bus_stop", 37, 22, "right", "观众", "等着看魔术", None),  # 朝仓直央
    ("fujino_harue", "bus_stop", 37, 21, "right", "观众", "挑自己想看的节目", None),  # 藤野春枝
    ("matsubara_kosuke", "bus_stop", 8, 13, "up", "大篷车", "看彩布怎么折回箱子", None),  # 松原恒介
    ("matsubara_haruto", "bus_stop", 37, 23, "right", "观众", "猜最后会变出什么", None),  # 松原晴人
    ("matsubara_rio", "bus_stop", 37, 24, "right", "观众", "从头看清楚", None),  # 松原莉央
    ("kuze_kozumi", "bus_stop", 10, 13, "up", "大篷车", "看大篷车上的纸道具", None),  # 久世小澄
    ("mizusawa_toru", "bus_stop", 54, 24, "down", "后台", "琢磨空箱的结构", None),  # 水泽透
    ("nomura_keisuke", "bus_stop", 55, 9, "right", "草地", "和美穗在树下散步聊天", [(55, 9), (53, 11), (58, 11)]),  # 野村圭介
    ("morita_fumie", "bus_stop", 35, 23, "right", "观众", "挑了看得清颜色的位置", None),  # 森田文枝
    ("oribe_saya", "bus_stop", 13, 11, "left", "大篷车", "看大篷车上的彩带", None),  # 织部沙耶
    ("oribe_anzu", "bus_stop", 35, 22, "right", "观众", "坐下看千夏能憋多久不笑场", None),  # 织部杏
    ("saeki_shiro", "bus_stop", 37, 9, "down", "草地", "树下看人，分清看到的和猜到的", None),  # 佐伯史郎
    ("nomura_miho", "bus_stop", 57, 9, "left", "草地", "和圭介聊第一次看巡演", None),  # 野村美穗
    ("takahashi_osamu", "bus_stop", 33, 23, "right", "观众", "先坐下再决定", None),  # 高桥修
    ("morita_tetsuo", "bus_stop", 57, 26, "left", "后台", "看道具箱做得轻不轻", None),  # 森田哲夫
    ("urata_iwao", "bus_stop", 57, 25, "left", "后台", "看道具结不结实", None),  # 浦田岩男
    ("tadokoro_sumie", "bus_stop", 46, 11, "left", "草地", "野餐垫上吃点心看热闹", None),  # 田所澄江
    ("kuno_saku", "bus_stop", 40, 19, "right", "观众", "角上看得到台上也看得到出口", None),  # 久野朔
]

# 商店街第二版的补充摆设（2026-11-23）：照美术会话出的 8 区摆设效果图（F:/gg_api/验收证据/20261123_商店街摆设效果图/，
# 广场和西边店铺用第二版）逐件摆，用户看过效果图说“都可以，开工”，用户之后自己在编辑器里微调。
# 位置是从效果图量出来的格坐标（x 是图的中线、y 是脚底），shop_street_v2.py 读进来和试验图的摆件一起对齐格子、按规则表挡路。
# 和效果图不一样的地方（游戏里的路、门、石阶优先）：
# - 东边农田：效果图把横路往下挪了，菜园改成三块菜畦排在茶园和横路之间，柴棚（清单外）不摆；
# - 广场南沿：石阶口的花箱、灌木不摆（堵下石阶的路）；
# - 西南：维修铺旁的木箱、木桶挪到路北边草地，手推车不摆；铁匠铺门口那格空着；
# - 木工坊：工具挂架棚、带顶柴棚（清单外）不摆；河边小码头要压水面，先不放；木桶不摆（木料场只有东边 (86, 62) 一条出路）；
# - 神社坡：鸟居两侧的石灯笼是房子图自带的不重复摆；清单外的芒草、灰石头不摆。
SS = "../../../../../assets/map_shop_street/spring/"   # 同 screen_trial/full_layout.py 的 SS（相对试验图素材目录）

LAMP, BENCH, SHRUB_B, SHRUB_S, FLOWER, POT = "new:路灯", "new:长椅", "new:大灌木", "new:小灌木", "new:白花", "new:花盆"
PLANTER, LANTERN, CRATE, SACK, CART, BARREL = SS + "planter_box_wood.png", SS + "lantern_stone.png", SS + "crate_stack.png", SS + "sack_pile.png", SS + "handcart.png", SS + "barrel.png"

ITEMS = [
    # 2026-11-23 第二轮清理（用户：“路灯也给清理清理，不需要的”“草丛之类有些多余”“有些东西重叠在一起了”）：
    # 灌木、花只留长椅、门口旁边的；压在房子、篱笆、别的东西上的去掉（.test_runs/probe_overlap.gd 两两比对不透明像素）。
    # 01 神社坡
    ("参道石灯笼", LANTERN, 22.0, 8.2), ("参道石灯笼", LANTERN, 26.0, 8.2),   # 神社坡按参道中线 24.0 左右对称（2026-11-23 用户：鸟居、神龛、石灯笼要对齐、对称）
    ("参道石边花坛", SS + "flowerbed_stone.png", 18.5, 16.5), ("参道石边花坛", SS + "flowerbed_stone.png", 29.5, 16.5),
    ("高桥家花盆", POT, 16.2, 15.5),
    # 02 北边池塘 → 公园（2026-11-23 第五版：茶垄、稻草人、菜筐、林边木箱木桶去掉，改成游乐区；池塘、柳树、紫藤架、长椅留着）
    ("石灯笼", LANTERN, 38.5, 6.2), ("池塘睡莲", SS + "lily_pads_a.png", 53.6, 12.1),
    ("公园名牌", SS + "park_sign.png", 45.5, 10.0),
    ("秋千", SS + "park_swing_frame.png", 47.5, 6.5), ("滑梯", SS + "park_slide.png", 50.5, 6.5),
    ("跷跷板", SS + "park_seesaw_base.png", 47.5, 9.0), ("沙坑", SS + "park_sandbox.png", 51.0, 9.0),
    ("饮水台", SS + "drinking_fountain.png", 56.5, 9.6), ("垃圾桶", SS + "trash_bin.png", 57.6, 9.6),
    ("凉亭", SS + "park_pavilion.png", 60.5, 8.0), ("公厕", SS + "park_toilet.png", 63.0, 6.0),
    # 游乐区矮栅栏（2026-11-24）：北沿和南沿用横向游乐区矮栅栏，西沿用同色木竖栅栏，南面留 x=47..49 主入口，东面敞开通向公园小路和凉亭
    *[("游乐区矮栅栏", SS + "park_play_fence.png", x + 0.5, 3.85, "fence") for x in range(45, 53)],
    ("游乐区西围栏", SS + "fence_picket_v.png", 44.5, 8.0, "fence"),
    *[("游乐区矮栅栏", SS + "park_play_fence.png", x + 0.5, 10.0, "fence") for x in range(50, 52)],
    # 广场：时钟柱、邮筒、垃圾桶（成对放长椅旁）、自行车架、石边花坛、自动售货机、防火水桶架、导览地图牌
    ("时钟柱", SS + "clock_post.png", 58.0, 41.0), ("邮筒", SS + "mailbox.png", 59.5, 51.3),
    ("垃圾桶", SS + "trash_bin.png", 38.0, 36.4),
    ("广场自行车架", SS + "bike_rack.png", 52.5, 36.4),
    ("广场石边花坛", SS + "flowerbed_stone.png", 42.0, 40.0), ("广场石边花坛", SS + "flowerbed_stone.png", 51.0, 40.0),
    ("自动售货机", SS + "vending_machine.png", 20.5, 34.8),
    ("广场防火水桶架", SS + "fire_bucket_rack.png", 33.5, 39.5),
    ("斗虫店南导览地图牌", SS + "village_map_board.png", 26.0, 51.0),
    ("南口导览地图牌", SS + "village_map_board.png", 34.0, 71.0),
    ("博物馆自行车架", SS + "bike_rack.png", 52.5, 66.5),
    # 东岸：水井＋石水槽成组（茶园北平台）、地藏小祠（中桥东路口西北角）、防火水桶架（中桥东南河边）
    ("茶园水井", SS + "village_well.png", 77.5, 24.5), ("茶园石水槽", SS + "stone_trough.png", 80.5, 24.5),
    ("路口地藏小祠", SS + "jizo_shrine.png", 72.5, 36.2),
    ("河边防火水桶架", SS + "fire_bucket_rack.png", 71.5, 45.0),
    # 修剪绿篱（左端、中段、右端拼，每节 1.0 格对齐）：集会所北、餐馆北、维修铺东路北
    ("修剪绿篱", SS + "hedge_trim_l.png", 41.5, 23.0),
    *[("修剪绿篱", SS + "hedge_trim_m.png", x + 0.5, 23.0) for x in range(42, 46)],
    ("修剪绿篱", SS + "hedge_trim_r.png", 46.5, 23.0),
    ("修剪绿篱", SS + "hedge_trim_l.png", 53.5, 23.0),
    *[("修剪绿篱", SS + "hedge_trim_m.png", x + 0.5, 23.0) for x in range(54, 58)],
    ("修剪绿篱", SS + "hedge_trim_r.png", 58.5, 23.0),
    ("修剪绿篱", SS + "hedge_trim_l.png", 31.5, 62.0),
    *[("修剪绿篱", SS + "hedge_trim_m.png", x + 0.5, 62.0) for x in range(32, 35)],
    ("修剪绿篱", SS + "hedge_trim_r.png", 35.5, 62.0),
    # 每家店门口自己的招牌立架：门下一格那排、门右边隔一格（不挡门口和门前格，不压房子）
    ("集会所招牌", SS + "sign_stand_hall.png", 45.5, 36.0), ("餐馆招牌", SS + "sign_stand_restaurant.png", 59.5, 36.0),
    ("杂货店招牌", SS + "sign_stand_grocery.png", 28.5, 36.0), ("斗虫用品店招牌", SS + "sign_stand_bugshop.png", 28.5, 49.0),
    ("木工坊招牌", SS + "sign_stand_carpenter.png", 85.5, 61.0), ("铁匠铺招牌", SS + "sign_stand_smithy.png", 18.5, 64.5),
    ("博物馆招牌", SS + "sign_stand_museum.png", 54.5, 66.6), ("维修铺招牌", SS + "sign_stand_repair.png", 26.5, 66.0),
    # 行道树（花水木，2026-11-24）：沿南主街（中线 x=40.0）与西主街（中线 y=47.5）成对等距对称，不长在路上
    ("南主街行道树", SS + "street_tree_dogwood.png", 36.5, 68.0, "tree"), ("南主街行道树", SS + "street_tree_dogwood.png", 43.5, 68.0, "tree"),
    ("南主街行道树", SS + "street_tree_dogwood.png", 36.5, 73.0, "tree"), ("南主街行道树", SS + "street_tree_dogwood.png", 43.5, 73.0, "tree"),
    ("西主街行道树", SS + "street_tree_dogwood.png", 5.5, 45.0, "tree"), ("西主街行道树", SS + "street_tree_dogwood.png", 5.5, 50.0, "tree"),
    ("西主街行道树", SS + "street_tree_dogwood.png", 8.5, 45.0, "tree"), ("西主街行道树", SS + "street_tree_dogwood.png", 8.5, 50.0, "tree"),
    # 03 西边店铺（第二版）
    ("店前长椅", BENCH, 23.0, 36.2), ("小灌木", SHRUB_S, 25.1, 36.7), ("白花", FLOWER, 20.3, 35.9),
    ("广场西沿花箱", PLANTER, 33.3, 42.6),
    # 04 广场（第二版）：只沿西边、南边
    ("白花", FLOWER, 34.1, 45.6),
    ("广场南沿花箱", PLANTER, 35.6, 51.3), ("广场南长椅", BENCH, 38.2, 51.3), ("白花", FLOWER, 45.2, 51.1),
    ("小灌木", SHRUB_S, 51.6, 51.1), ("广场南沿花箱", PLANTER, 53.9, 51.3), ("广场南沿垃圾桶", SS + "trash_bin.png", 58.0, 51.3),
    # 05 东边农田：菜畦排在茶园和横路之间（隔 3 格，对齐格子后不叠）
    ("东田菜畦", SS + "bed_leafy.png", 78.0, 37.6, "crop"), ("东田菜畦", SS + "bed_tomato.png", 81.0, 37.6, "crop"),
    ("东田菜畦", SS + "bed_leafy.png", 84.0, 37.6, "crop"), ("东田稻草人", SS + "scarecrow.png", 87.4, 37.0),
    # 06 东南木工坊
    ("木料场工作台", SS + "workbench_out.png", 81.7, 63.0), ("木料场柴堆", SS + "firewood_small.png", 84.7, 65.0),
    ("白花", FLOWER, 79.4, 60.9), ("白花", FLOWER, 85.6, 61.3),
    # 07 西南：铁匠铺门口那排压在房子上，不摆；维修铺旁木箱、木桶
    ("维修铺木箱", CRATE, 29.3, 63.6), ("维修铺木桶", BARREL, 30.6, 63.6),
    # 08 南边博物馆：台阶两边灌木、长椅（原来的花盆和长椅叠在一起，花盆去掉）
    ("博物馆前长椅", BENCH, 48.2, 65.4), ("博物馆前长椅", BENCH, 56.0, 65.4),
    ("白花", FLOWER, 48.9, 57.2), ("白花", FLOWER, 59.3, 57.9), ("白花", FLOWER, 38.8, 58.7),
]

# 村中心要打理得整齐（2026-11-23 用户：“长在路中间的树、位置不太合理的树可以不要了”“路灯要有规范，位置要对称，不要放在路的正中间”）：
# 路灯只放路边、广场边，路口、门口、石阶口成对对称；神社那片只用石灯笼不放铁路灯。下面两张表改试验图布局里原有的东西（按对齐格子后的位置认）。
REMOVE = [("tree_round_b.png", 75.6, 30.0), ("tree_round_a.png", 91.4, 43.0),       # 东边竖路上、东出口路边
          ("tree_round_b.png", 37.0, 66.0), ("tree_round_a.png", 44.8, 66.0),       # 博物馆西边石板路两侧（用户圈的）
          ("tree_round_b.png", 34.5, 62.0),                                         # 维修铺东边路口
          # 路灯只留广场四角、南石阶口一对、南石板路一对；压在集会所、餐馆、博物馆上的和路边零散的去掉
          ("iron_lamp.png", 41.0, 34.0), ("iron_lamp.png", 46.5, 34.0), ("iron_lamp.png", 46.6, 64.6), ("iron_lamp.png", 57.6, 64.6),
          ("iron_lamp.png", 6.0, 46.4), ("iron_lamp.png", 14.0, 46.4), ("iron_lamp.png", 22.6, 50.2),
          ("iron_lamp.png", 76.0, 38.4), ("iron_lamp.png", 86.0, 38.4), ("iron_lamp.png", 76.0, 60.4),
          # 压在房子、篱笆、别的东西上的
          ("cafe_parasol_set.png", 61.8, 32.6), ("planter_box_wood.png", 38.6, 34.6), ("planter_box_wood.png", 49.6, 34.6),
          ("flower_pot.png", 47.8, 64.8), ("flower_pot.png", 56.4, 64.8), ("shrub_big.png", 85.5, 38.0), ("shrub_big.png", 86.5, 38.0),
          ("scarecrow.png", 88.0, 46.8), ("bed_tomato.png", 83.0, 48.0), ("bed_leafy.png", 87.0, 48.0), ("forest_ume_big.png", 18.5, 71.0),
          # 第三轮重叠检查：试验图原有的灌木挤在一起、压房子篱笆路灯菜畦；树压紫藤架、挤鸟居
          ("shrub_big.png", 57.5, 69.0), ("shrub_big.png", 36.5, 57.0), ("shrub_big.png", 35.5, 57.0), ("shrub_big.png", 32.5, 59.0),
          ("shrub_big.png", 33.5, 35.0), ("shrub_big.png", 79.5, 61.0), ("shrub_big.png", 88.5, 61.0), ("shrub_big.png", 21.5, 35.0),
          ("shrub_big.png", 17.5, 17.0), ("shrub_small.png", 16.5, 17.0), ("shrub_small.png", 14.5, 17.0), ("shrub_small.png", 10.5, 17.0),
          ("tree_round_a.png", 47.5, 16.0), ("tree_round_b.png", 29.4, 17.0),
          ("forest_ume_big.png", 32.5, 16.0),   # 神社坡对称：东边多出的一棵樱
          ("tea_row_v.png", 47.5, 10.0), ("tea_row_v.png", 49.5, 10.0), ("tea_row_v.png", 51.5, 10.0)]   # 北台茶垄改公园
MOVE = {("iron_lamp.png", 37.8, 58.6): (40.4, 58.6),   # 南边石板路（41～44 列）两侧那对按路中线对称：另一盏在 45.6
        ("iron_lamp.png", 62.0, 35.4): (61.8, 37.6),   # 广场东北角：原来压在餐馆门口，往南挪；西北角同高
        ("iron_lamp.png", 33.2, 35.4): (33.2, 37.6),
        ("lantern_stone.png", 22.0, 17.6): (20.7, 17.6), ("lantern_stone.png", 27.0, 17.6): (27.3, 17.6),   # 鸟居两侧石灯笼原来压住柱子
        # 神社坡对齐（2026-11-23 用户：鸟居、神龛、石灯笼没对齐、不对称）：参道占 23、24 两列，中线 24.0；神龛、鸟居原来在 24.5 偏半格
        ("prop_稻荷小祠.png", 24.5, 6.2): (24.0, 6.2), ("prop_鸟居.png", 24.5, 17.6): (24.0, 17.6),
        ("lantern_stone.png", 22.0, 11.8): (21.5, 11.8), ("lantern_stone.png", 27.0, 11.8): (26.5, 11.8),
        ("flower_white.png", 20.8, 13.0): (20.5, 13.0), ("flower_white.png", 28.2, 13.0): (27.5, 13.0),
        ("forest_ume_big.png", 31.5, 10.0): (29.5, 9.0),
        ("tree_round_a.png", 35.2, 8.0): (35.5, 8.0),   # 树干挡路格漏到左边一格（空气墙测试），对齐到格子正中
        ("bed_leafy.png", 83.0, 46.0): (83.0, 47.0), ("bed_tomato.png", 87.0, 46.0): (87.0, 47.0),   # 东岸菜园两排挤到篱笆上，改一排
        ("tool_shed.png", 76.8, 66.2): (76.8, 65.2),   # 木料场工具棚下半截被南边篱笆挡住，往上挪一格
        ("flower_pot.png", 41.2, 34.6): (40.0, 34.6), ("flower_pot.png", 46.0, 34.6): (47.2, 34.6)}   # 集会所门口花盆对称外移，给门左幡留出位置


def adjust(items, resolve=lambda f: f):
    """去掉 REMOVE 里的、挪 MOVE 里的（按图名和位置认，差 0.05 格以内算同一件）；resolve 把“new:树A”这类代号换成正式图路径。"""
    def key(it):
        f = resolve(it["file"]).split("/")[-1] if not it["file"].startswith("new:早市") else ""
        for k in REMOVE + list(MOVE):
            if k[0] == f and abs(k[1] - it["x"]) < 0.05 and abs(k[2] - it["y"]) < 0.05: return k
        return None
    out = []
    for it in items:
        k = key(it)
        if k in REMOVE: continue
        if k in MOVE: it = dict(it, x=MOVE[k][0], y=MOVE[k][1])
        out.append(it)
    return out


# 围起来的菜园、篱笆（照 full_layout.YARDS 的写法：(名, (x0, y0, x1, y1), picket/bamboo, (开口那边, 开口起, 开口止))）
# 高桥家东边的菜园：效果图围了竹篱笆，但房子和鸟居之间只有 4 格，篱笆一段 2.73 格摆不齐（半截、竖段穿过菜畦），只摆两块菜畦
YARDS = []
FIELDS = [("高桥东菜畦", "bed_leafy", 17.4, 13.6)]   # 番茄畦压鸟居左腿，不摆（2026-11-23 神社坡对齐）
# 茶园北边、西边的竹篱笆（只两边，不围成院子）
FENCES = []   # 茶园北边、西边的竹篱笆压进林子边，不摆


# 8 家店铺门口的幡（2026-11-24）：统一放在每家门左侧 door_x - 1.5、房子底边下一行 house_y + 1.0，旗布挂在旗杆 [28, 7]（anchors.json）
BANNERS = [
    ("杂货店幡", 24.5, 35.0, "banner_cloth_grocery"),
    ("集会所幡", 41.5, 35.0, "banner_cloth_hall"),
    ("餐馆幡", 55.5, 35.0, "banner_cloth_restaurant"),
    ("斗虫用品店幡", 24.5, 48.0, "banner_cloth_bugshop"),
    ("铁匠铺幡", 9.5, 66.0, "banner_cloth_smithy"),
    ("维修铺幡", 22.5, 66.0, "banner_cloth_repair"),
    ("博物馆幡", 50.5, 65.0, "banner_cloth_museum"),
    ("木工坊幡", 81.5, 61.0, "banner_cloth_carpenter"),
]


def items(yard_fences):
    """[dict(name, file, x, y, kind)]；yard_fences 是 full_layout 里按 YARDS 摆篱笆的函数（这里传自己的 YARDS 进去）。"""
    out = [dict(name=n, file=f, x=x, y=y, kind=(rest[0] if rest else "prop")) for n, f, x, y, *rest in ITEMS]
    out += [dict(name=n, file=SS + "banner_pole.png", x=x, y=y, kind="prop", parts=[[cloth, [28, 7], [0, 0], 0.0]]) for n, x, y, cloth in BANNERS]
    out += yard_fences(YARDS)
    out += [dict(name=n, file=SS + f + ".png", x=x, y=y, kind="crop") for n, f, x, y in FIELDS]
    out += [dict(name=n, file=SS + f + ".png", x=x, y=y, kind="fence") for n, f, x, y in FENCES]
    return out

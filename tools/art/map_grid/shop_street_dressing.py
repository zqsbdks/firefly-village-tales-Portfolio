# 流萤商店街逐件手摆（2026-11-22 改版，素材在 assets/map_shop_street/，tools/art/map_grid/art_shop_street.gd 的 dressing 摆）。
# 每件 [名字, 脚底 x 格, 脚底 y 格]；脚底是图的底边中点（贴地件是中心）。按用途成组摆在房前屋后，不压路、门前和出口；
# 万一压到了，build_map_art.gd 的 _collide 会把底面缩小、挪开让路。

HAND = [
    # 高桥家：菜园两垄、门边花盆、栀子
    ["bed_leafy", 7.5, 15.4], ["bed_tomato", 7.5, 17.7], ["pot_single_a", 10.4, 19.9], ["pot_single_b", 11.4, 19.9], ["pot_single_c", 12.4, 19.9], ["shrub_gardenia", 9.6, 19.9],
    # 樱花小公园：小祠两边石灯笼、野花、卧石
    ["lantern_stone", 19.2, 5.95], ["lantern_stone", 22.8, 5.95], ["meadow_daisy", 24.0, 13.9], ["meadow_cosmos", 35.6, 15.9],
    ["boulder_flat", 27.5, 16.9], ["shrub_hagi", 33.5, 4.9],
    # 北路石阶口两边石灯笼
    ["lantern_stone", 34.5, 20.95], ["lantern_stone", 38.5, 20.95],   # 2026-11-22 主管：挪到台上第 20 行、以石阶（35～37 列）为中心左右对称
    # 茶园三垄
    ["tea_row_v_l8", 46.5, 17.0], ["tea_row_v_l8", 48.5, 17.0], ["tea_row_v_l8", 50.5, 17.0],
    # 北池：睡莲、岸边芦苇菖蒲、池边石
    ["lily_pads_a", 54.6, 15.6], ["lily_pads_c", 56.2, 16.4], ["reed_clump", 53.0, 17.95], ["iris_water", 56.6, 17.95], ["pond_stones_a", 51.3, 16.2],
    # 河边观景台：卧石、芒草、山茶
    ["boulder_flat", 61.0, 8.9], ["shrub_camellia", 57.0, 21.95],
    # 杂货店：西侧货场、门前蔬果台和花盆、板车
    ["produce_stand", 22.6, 38.95], ["pot_single_a", 30.6, 38.95], ["pot_single_b", 31.6, 38.95], ["pot_single_c", 32.6, 38.95],
    # 杂货店后院（返工：原来一件件散在草地上）：靠店西墙一列货（木箱、雨水桶是布局的设施），西半边两只晒架，南头板车
    ["sack_pile", 20.0, 32.4], ["barrel_pair", 20.0, 34.4], ["futon_rack", 16.6, 29.95], ["kaki_rack", 16.6, 32.95], ["handcart", 17.2, 35.6],
    # 斗虫塔和斗虫用品店：插网的木桶、虫笼架
    ["net_stand", 25.2, 47.9], ["cage_rack", 34.8, 44.95],
    # 餐馆：河边露天座两套、门边菜单板、菜箱，后巷木桶柴垛
    ["cafe_parasol_set", 67.6, 33.9], ["cafe_parasol_set", 67.6, 36.95], ["menu_board_pic", 57.3, 37.95], ["veg_crates", 64.4, 38.95],
    # 集会所：门两边石灯笼
    ["lantern_stone", 38.7, 37.95], ["lantern_stone", 53.3, 37.95],   # 石灯笼统一 1×2 后比人高，挪到集会所正面两侧外沿（房子正面宽度内不放高物）
    # 西边空地：街坊的晒场（晒被架、柿饼架、原木长凳），石垣下野花、景观石
    ["shrub_boxwood", 6.4, 30.95],
    ["meadow_susuki", 5.2, 25.95], ["meadow_lily", 16.6, 25.95],
    # 去樱坂的路北边一段绿篱
    ["hedge_h_l6", 9.0, 45.85], ["planter_box_wood", 13.6, 45.9], ["planter_box_wood", 16.0, 45.9],   # 花箱接着绿篱沿路北一排
    # 铁匠铺炉场：铁砧、煤槽、淬火槽、磨刀轮、矿石箱
    ["anvil_stump", 8.6, 70.9], ["coal_bin", 11.8, 70.9], ["quench_tub", 15.4, 70.9], ["grindstone", 17.6, 69.9], ["ore_crates", 14.0, 68.95],
    # 维修铺院子：独轮车、木箱、靠墙工具架
    ["wheelbarrow", 27.6, 67.9], ["crate_stack", 22.2, 67.9], ["tool_rack", 29.3, 66.9],
    # 博物馆：两侧绿篱
    ["shrub_boxwood", 54.6, 69.9],
    # 木工坊木料场（返工：原来几小堆散着、大片空）：南边一排，西半原木堆三垛、东半木板摞三垛；北边西头木工台、东头锯木架；中间对着门口留走道
    ["log_pile", 83.2, 67.9], ["log_pile", 85.2, 67.9], ["log_pile", 87.2, 67.9],
    ["plank_stack", 92.2, 67.9], ["plank_stack", 94.2, 67.9], ["plank_stack", 96.2, 67.9],
    ["workbench_out", 84.6, 65.6], ["sawhorse", 93.6, 65.6], ["sawhorse", 96.0, 65.6],
    # 东岸：船、系船桩、钓竿架、晾网架、野花、东岸小菜园的稻草人和水壶
    ["rowboat_sand", 83.0, 38.9], ["mooring_posts", 81.3, 37.3], ["rod_rack", 84.8, 45.8], ["net_rack", 87.2, 53.9],
    ["meadow_susuki", 75.2, 8.9], ["meadow_cosmos", 79.0, 15.9], ["meadow_susuki", 76.4, 24.9], ["boulder_mid", 78.6, 20.9], ["shrub_hagi", 81.0, 28.9],
    ["watering_set", 89.6, 50.9], ["scarecrow", 95.0, 49.0],
    ["bed_daikon", 90.5, 46.4], ["bed_leafy", 93.5, 46.4], ["bed_eggplant", 90.5, 48.9], ["bed_tomato", 93.5, 48.9],   # 东岸小菜园四垄
    # 广场东边：紫藤棚、波斯菊花丛、路边绿篱、长花坛
    ["wisteria_trellis", 66.0, 50.9], ["meadow_cosmos", 63.0, 47.0], ["meadow_cosmos", 69.2, 47.5], ["meadow_daisy", 71.5, 49.9],
    ["hedge_h_l3", 61.5, 45.95], ["hedge_h_l3", 69.5, 45.95], ["planter_long_brick", 65.5, 45.95],
    # 南路两边
    ["boulder_flat", 48.6, 55.9], ["meadow_lily", 41.2, 55.9], ["shrub_camellia", 55.0, 60.9], ["meadow_susuki", 28.0, 74.9], ["boulder_mid", 31.5, 75.9],
    # 河岸水草
    ["reed_clump", 64.4, 22.95], ["cattail", 63.6, 29.95], ["reed_clump", 72.2, 47.95], ["iris_water", 70.8, 55.95], ["cattail", 66.2, 66.95],
    ["reed_clump", 61.2, 76.95], ["iris_water", 79.0, 69.95],
    # 第四轮自查补空地（2026-11-22）：
    # 西边中段：街坊花圃（三只木花箱一排，两头野花，石凳、木柱灯笼、门边花盆）
    # 泉川东岸北段：河边草甸（芒草、芦苇、景观石、原木凳、踏脚石）
    ["meadow_susuki", 80.2, 9.9], ["meadow_susuki", 84.0, 19.9], ["boulder_big", 82.2, 13.9], ["reed_clump", 69.6, 12.95], ["cattail", 70.4, 18.95],
    ["bench_log", 80.6, 25.9], ["stepping_stones", 77.0, 18.5], ["shrub_hagi", 85.4, 27.9],
    # 广场南边到博物馆：路边野花和石头
    ["meadow_daisy", 40.2, 53.9], ["shrub_hagi", 34.0, 61.9], ["meadow_lily", 30.6, 59.9],
    # 广场东南：花丛、山茶、卧石、原木凳
    ["meadow_cosmos", 60.2, 55.9], ["meadow_cosmos", 63.4, 53.9], ["shrub_camellia", 66.4, 57.9], ["boulder_flat", 70.2, 54.9], ["bench_log", 58.2, 58.9],
    # 沙岸小物
    ["pebbles_a", 82.4, 41.6], ["shell_bits", 82.9, 43.2], ["pebbles_b", 72.6, 60.4], ["sand_pebble_edge", 61.6, 72.5], ["pebbles_a", 63.2, 14.0],
]


def auto_dressing(g):
    """路边、沙岸边自动撒草沿（软化交界），大块草地上撒深色草斑和贴地小花（固定的伪随机，只在四周都是草地的格上）。"""
    out = []
    W, H, G = g.w, g.h, g.g
    soft = set("da")
    for y in range(1, H):
        x = 0
        while x < W:   # 土路、沙岸上沿是草地的横段：每 3 格一条横草沿
            if G[y][x] in soft and G[y - 1][x] == "g":
                x0 = x
                while x < W and G[y][x] in soft and G[y - 1][x] == "g":
                    x += 1
                for k in range(x0, x - 2, 3):
                    pass   # 返工：草沿贴片和地面过渡重复、边上一截截有缝，去掉
            else:
                x += 1
    for x in range(1, W - 1):
        y = 0
        while y < H:   # 左右挨着草地的竖段：每 3 格一条竖草沿
            if G[y][x] in soft and (G[y][x - 1] == "g" or G[y][x + 1] == "g"):
                y0 = y
                while y < H and G[y][x] in soft and (G[y][x - 1] == "g" or G[y][x + 1] == "g"):
                    y += 1
                for k in range(y0, y - 2, 3):
                    side = 0.12 if G[k][x - 1] == "g" else 0.88
                    pass
            else:
                y += 1
    for y in range(2, H - 2):
        for x in range(2, W - 2):
            if G[y][x] != "g" or any(G[y + dy][x + dx] != "g" for dy in (-1, 0, 1) for dx in (-1, 0, 1)):
                continue
            h = (x * 7349 + y * 1931 + x * y * 13) % 97
            if h < 6:   # 深色草斑加密（第四轮自查：草地一片平绿）
                out.append([("grass_dark_a", "grass_dark_b", "grass_dark_c")[h % 3], x + 0.5, y + 0.5])
            elif h in (40, 41):
                out.append([("tuft_flowers_white", "tuft_flowers_yellow")[h - 40], x + 0.5, y + 0.6])
            elif h == 60:
                out.append(["tuft_violet", x + 0.5, y + 0.6])
            elif h == 77:
                out.append(["tuft_clover", x + 0.5, y + 0.6])
    return out


# ---------------- 第五轮（2026-11-22 主管：村里树太少，房前屋后、路的拐角、石垣下面补成丛的树）----------------
# 每丛 [锚点 x, 锚点 y, 树种, 几棵]：大的一棵在锚点，小的在右下、左下；树种只用装饰林那五种（不和能砍的树重复）。
# 每棵的脚底自动挪到附近能种的草地格（这格和上下左右都是草地，不压路、门前、房子、篱笆、水，离别的树和摆设一格半以上）。
CLUMPS = [
    [16.5, 27.6, "shii", 3],     # 杂货店西北角屋后
    [23.0, 23.4, "ume", 2],      # 杂货店后面石垣上
    [31.5, 22.8, "shii", 2],     # 石阶口西边石垣上
    [57.5, 23.6, "enoki", 3],    # 餐馆后面石垣上，遮一点屋角
    [9.0, 22.0, "ume", 2],       # 高桥家南边石垣上
    [34.5, 19.8, "beech", 2],    # 樱花小公园东南、北路边
    [8.5, 56.8, "beech", 2],     # 铁匠铺屋后石垣下
    [15.0, 56.8, "shii", 2],     # 铁匠铺屋后石垣下（东）
    [30.6, 61.0, "ume", 2],      # 维修铺东边
    [31.8, 70.8, "shii", 3],     # 博物馆西边
    [58.6, 64.2, "beech", 3],    # 博物馆东边、小木桥西头
    [81.8, 57.6, "enoki", 2],    # 木工坊西侧
    [79.0, 23.6, "shii", 3],     # 泉川东岸北段
    [80.5, 6.8, "beech", 2],     # 泉川东岸最北
    [72.6, 39.0, "ume", 2],      # 石桥西头路北
    [71.0, 52.8, "beech", 3],    # 广场东边到河（南）
    [62.0, 47.6, "enoki", 2],    # 广场东边到河（中）
    [42.4, 60.6, "ume", 1],      # 南路东边（返工：两棵时被挤到路上）
    [10.0, 47.6, "shii", 2],     # 去樱坂的路南边（让开塔西侧的告示木牌）
]


def tree_clumps(g, taken):
    out = []
    G, W, H = g.g, g.w, g.h
    trees = []

    def ok(x, y):
        if not (2 <= x < W - 2 and 2 <= y < H - 2): return False
        if any(G[y + dy][x + dx] not in "gy" for dy in (-1, 0, 1) for dx in (-1, 0, 1)): return False
        if any(G[y + dy][x + dx] in "dsxoSJPKp" for dy in (-1, 0, 1, 2) for dx in (-1, 0, 1)): return False   # 脚底下面两格、上面一格不是路、门、房子、篱笆
        if any(abs(tx - x) < 2 and abs(ty - y) < 2 for tx, ty in trees): return False
        return not any((px - (x + 0.5)) ** 2 + (py - (y + 0.9)) ** 2 < 1.4 ** 2 for px, py in taken)

    for ax, ay, sp, n in CLUMPS:
        for k, (dx, dy, size) in enumerate([(0, 0, "big"), (1.8, 0.9, "small"), (-1.6, 1.1, "small")][:n]):
            want = (int(ax + dx), int(ay + dy))
            best = None
            for r in range(0, 4):
                for yy in range(want[1] - r, want[1] + r + 1):
                    for xx in range(want[0] - r, want[0] + r + 1):
                        if max(abs(xx - want[0]), abs(yy - want[1])) == r and ok(xx, yy):
                            d = (xx - want[0]) ** 2 + (yy - want[1]) ** 2
                            if best is None or d < best[0]: best = (d, xx, yy)
                if best: break
            if best:
                trees.append((best[1], best[2]))
                out.append([f"forest_{sp}_{size}", best[1] + 0.5, best[2] + 0.95])
    return out


def ledge_shrubs(g):
    """石垣上下错开的接口：接口下方摆一丛灌木，遮住转角件和两段石垣的接缝（星露谷也常用植物遮崖角）。"""
    out = []
    G = g.g
    for y in range(1, g.h - 2):
        for x in range(1, g.w - 2):
            if G[y][x] == "k" and G[y][x + 1] != "k" and (G[y - 1][x + 1] == "k" or G[y + 1][x + 1] == "k"):
                low = y + 1 if G[y + 1][x + 1] == "k" else y
                if G[low + 1][x + 1] in "gy" and G[low + 1][x] in "gy":
                    out.append(["shrub_boxwood" if (x + y) % 2 else "shrub_hagi", x + 1.0, low + 1.95])
    return out

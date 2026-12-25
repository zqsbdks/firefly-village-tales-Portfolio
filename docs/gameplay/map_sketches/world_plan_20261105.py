# 游戏大地图布局示意第二版（2026-11-05）：加潮音滩、云隐温泉、用户画的新河（天镜湖流出，两支在蝉时雨森林汇合，
# 经田所牧场在潮音滩入海）、西边的小湖和池塘；月影竹林、芦花栈道转正。只示意，不是美术。坐标单位是格。
import subprocess
from pathlib import Path

OUT = Path(__file__).with_name("world_plan_20261105")
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
FONT = "Microsoft YaHei, sans-serif"
S = 2.5  # 每格像素
X0, Y0, WW, WH = 52, 0, 632, 556  # 画的世界范围（格）
TOP, LEG = 64, 184

PHASE = {"开局": ("#cfe6b0", "#4f7a46"), "过渡": ("#f2e2b8", "#a07a3a"), "中期": ("#c3dcee", "#3f6f94"),
         "后期": ("#e2d0ec", "#7a4f94"), "地下": ("#5d5866", "#2f2a36")}
WATER, WATER_EDGE, RIVER = "#9fcbe6", "#6aa0c8", "#4f95cf"

# 名字、左上角（格）、宽高（格）、阶段、说明行
MAPS = [
    ("农场（玩家起名）", 412, 362, 80, 65, "开局", ["80×65 · 已做，可改", "住：主角", "种田、畜棚、温室、", "果树、池塘"]),
    ("流萤商店街", 300, 330, 96, 72, "开局", ["96×72 · 商店街和广场", "住：杂货店、餐馆、铁匠、", "木匠，4 户 15 人", "斗虫用品店、集会所、", "节日广场、告示板、早市"]),
    ("樱坂", 204, 334, 80, 64, "开局", ["80×64", "住：村长、诊所、教师、", "研究住处，4 户 11 人", "村务所、学校、邮务站", "公园池塘"]),
    ("风铃巷", 308, 250, 80, 64, "开局", ["80×64", "住：6 户 12 人（野村、", "片山、高桥、合租屋、", "织部、久野）", "另留 3 栋空屋"]),
    ("田所牧场", 508, 360, 80, 64, "开局", ["80×64", "住：田所家 3 人", "买动物、领宠物、", "稻田、水车（新河流过）"]),
    ("御岳（清源神社＋惊蛰宫）", 320, 130, 144, 104, "开局", [
        "144×104", "西南清源神社，东北林子里惊蛰宫（11 处遗址）", "侧院小路相连，两边各有看烟花的草坪",
        "泉眼往南流成泉川，往东流进天镜湖", "住：朝仓家 3 人、久世祖孙 2 人"]),
    ("蝉时雨森林", 408, 250, 120, 96, "开局", ["120×96", "住：护林员早濑家 3 人", "古树、捕虫草地、能砍的野树", "新河从林子里流过"]),
    ("汐见港", 292, 474, 112, 64, "开局", ["112×64 · 码头这一张", "住：滨野家 3 人（开鱼具摊）、", "修船屋浦田 2 人", "码头、渔船、灯塔；舟宴"]),
    ("潮音滩", 428, 470, 120, 64, "开局", ["120×64 · 新加", "沙滩、礁石、潮池、漂流木", "新河在这里入海"]),
    ("云隐温泉", 404, 58, 80, 56, "开局", ["80×56 · 新加", "露天温泉池、汤屋、热气岩缝", "从惊蛰宫后山上来"]),
    ("日向坡", 96, 194, 96, 72, "开局", ["96×72", "住：采药三枝家 2 人", "果林、药草坡、观景台", "两个蓄水池"]),
    ("月影竹林", 232, 256, 64, 56, "开局", ["约 64×56", "林中小湖", "百鬼夜行祭的灯点"]),
    ("终点站", 124, 350, 64, 32, "过渡", ["64×32 · 过渡", "候车亭、马戏团空地"]),
    ("潮风坂", 308, 418, 80, 40, "过渡", ["80×40 · 过渡", "看得到海的坡、防风松林"]),
    ("地藏小路", 140, 280, 80, 40, "过渡", ["80×40 · 过渡", "山脚土路、路边地藏"]),
    ("九曲山道", 96, 130, 72, 48, "过渡", ["72×48 · 过渡", "林间山路、观景点"]),
    ("芦花栈道", 560, 194, 80, 40, "过渡", ["80×40 · 过渡", "湖边木栈道，新河沿着走"]),
    ("千年杉林", 544, 250, 112, 88, "中期", ["112×88 · 中期", "铜斧砍开倒木才能进", "巨杉、林中池，新河流过"]),
    ("天镜湖", 540, 82, 120, 96, "中期", ["120×96 · 中期", "从千年杉林往北走", "泉水流进来，新河从这里流出"]),
    ("落星山·星见湖", 72, 18, 96, 96, "中期", ["96×96 · 中期", "铜镐敲开步道落石才能进", "陨石坑环形山围着圆湖", "山脊步道、看星石、夜里的虫"]),
    ("青叶峡", 184, 102, 112, 80, "后期", ["112×80 · 后期", "收集材料修好断桥才能进", "峡谷溪流、吊桥、灵芝", "北边有石门"]),
    ("伏流洞", 184, 6, 112, 80, "地下", ["112×80 · 后期 · 在地下", "石钥匙打开青叶峡石门进", "地下河、洞厅，通神社泉眼"]),
]

# 出入口：两端（格，从小到大）、样式
ROADS = [
    ((188, 366), (204, 366), "road"), ((284, 366), (300, 366), "road"), ((396, 381), (412, 381), "road"),
    ((492, 392), (508, 392), "road"), ((340, 314), (340, 330), "road"), ((358, 234), (358, 250), "road"),
    ((428, 234), (428, 250), "road"), ((452, 346), (452, 362), "road"), ((340, 402), (340, 418), "road"),
    ((340, 458), (340, 474), "road"), ((212, 320), (212, 334), "road"), ((170, 266), (170, 280), "road"),
    ((132, 178), (132, 194), "road"), ((600, 234), (600, 250), "road"), ((600, 178), (600, 194), "road"),
    ((296, 284), (308, 284), "road"), ((404, 478), (428, 478), "road"), ((516, 424), (516, 470), "road"),
    ((446, 114), (446, 130), "road"),
    ((528, 322), (544, 322), "gate"), ((132, 114), (132, 130), "gate"), ((296, 168), (320, 168), "gate"),
    ((240, 86), (240, 102), "gate"),
]
TAGS = [((536, 315), "铜斧砍倒木", "middle"), ((136, 125), "铜镐敲落石", "start"), ((308, 161), "修断桥", "middle"),
        ((244, 97), "石钥匙开石门", "start")]

# 河：点列（格）、粗细（像素）
RIVERS = [
    # 泉川：两社泉眼 → 风铃巷 → 商店街 → 潮风坂 → 汐见港入海
    ([(380, 182), (382, 204), (384, 226), (384, 250), (382, 290), (380, 314), (380, 330), (386, 366), (384, 402), (378, 418), (372, 458), (368, 474), (366, 500), (364, 532)], 5),
    # 新河主流（用户画的走向）：天镜湖 → 芦花栈道 → 千年杉林 → 往西进蝉时雨森林汇合 → 往东南过田所牧场 → 潮音滩入海
    ([(572, 162), (574, 194), (570, 234), (566, 250), (562, 268), (548, 282), (528, 291), (506, 302), (484, 312), (504, 326),
      (520, 340), (534, 350), (548, 362), (558, 392), (562, 424), (556, 452), (546, 482), (542, 534)], 5),
    # 泉水东流：两社泉眼的水往东，出两社东边流进天镜湖（用户 2026-11-05 改正：这条是泉水连到湖，不是从湖往下进蝉时雨森林）
    ([(380, 182), (392, 190), (424, 191), (464, 190), (490, 184), (520, 170), (556, 152)], 4),
]  # 月影竹林小湖是单独的湖，没有河流进来（用户 2026-11-05）
# 湖和池塘：中心（格）、横竖半径（格）
PONDS = [(426, 410, 6, 4), (264, 300, 17, 6), (226, 390, 9, 3.5), (122, 252, 9, 4), (166, 254, 9, 4), (612, 318, 10, 5)]

ground, blocks, decos, water, roads, labels = [], [], [], [], [], []


def px(x, y):
    return (x - X0) * S, (y - Y0) * S + TOP


def pts(seq):
    return " ".join("%.1f,%.1f" % px(x, y) for x, y in seq)


def t(x, y, s, size=13, color="#1e1e1e", weight="normal", halo="#ffffff", anchor="middle"):
    labels.append(f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" fill="{color}" font-weight="{weight}" text-anchor="{anchor}" '
                  f'stroke="{halo}" stroke-width="4" stroke-linejoin="round" paint-order="stroke" font-family="{FONT}">{s}</text>')


# 底色、北边群山、南边沙滩和海
ground.append(f'<rect x="0" y="{TOP}" width="{WW*S}" height="{WH*S}" fill="#eef1dc"/>')
ground.append(f'<polygon points="{pts([(52, 0), (684, 0), (684, 64), (640, 70), (600, 66), (548, 76), (500, 92), (470, 112), (440, 120), (400, 112), (350, 118), (310, 108), (300, 100), (240, 98), (176, 122), (130, 126), (80, 122), (52, 126)])}" fill="#ddd5c4"/>')
for mx, my, r in [(330, 66, 16), (372, 80, 22), (318, 30, 12), (380, 30, 14), (506, 46, 18), (524, 104, 12), (480, 28, 12)]:
    ground.append(f'<polygon points="{pts([(mx - r, my), (mx, my - r * 1.15), (mx + r, my)])}" fill="#bcb09a"/>')
    ground.append(f'<polygon points="{pts([(mx - r * 0.3, my - r * 0.8), (mx, my - r * 1.15), (mx + r * 0.3, my - r * 0.8)])}" fill="#f6f3ec"/>')
ground.append(f'<polygon points="{pts([(52, 486), (200, 480), (300, 474), (420, 470), (560, 466), (684, 460), (684, 556), (52, 556)])}" fill="#ecdcae"/>')
ground.append(f'<polygon points="{pts([(52, 498), (200, 492), (300, 488), (420, 484), (560, 480), (684, 474), (684, 556), (52, 556)])}" fill="{WATER}"/>')
t(*px(612, 526), "海", 22, "#3f78a6", "bold", WATER)
t(*px(150, 530), "海", 22, "#3f78a6", "bold", WATER)
t(*px(352, 106), "北边群山", 15, "#6b5f4a", "bold", "#ddd5c4")

area = 0
for name, x, y, w, h, phase, lines in MAPS:
    area += w * h
    fill, stroke = PHASE[phase]
    X, Y = px(x, y)
    blocks.append(f'<rect x="{X:.1f}" y="{Y:.1f}" width="{w*S:.1f}" height="{h*S:.1f}" rx="10" fill="{fill}" stroke="{stroke}" stroke-width="2.5"/>')
    col = "#ffffff" if phase == "地下" else "#1e1e1e"
    cx = X + w * S / 2
    t(cx, Y + 25, name, 17, col, "bold", fill)
    for i, s in enumerate(lines):
        t(cx, Y + 47 + i * 18, s, 13, col, "normal", fill)

# 落星山：环形山脊围着圆湖；天镜湖：大湖和湖心岛；两张海边图：南半边是海，潮音滩加礁石；温泉：三个冒热气的池子
X, Y = px(120, 18 + 96 * 0.71)
decos.append(f'<circle cx="{X}" cy="{Y}" r="{21*S}" fill="{WATER}" stroke="#9b8467" stroke-width="12"/>')
X, Y = px(600, 82 + 96 * 0.69)
decos.append(f'<ellipse cx="{X}" cy="{Y}" rx="{44*S}" ry="{19*S}" fill="{WATER}" stroke="{WATER_EDGE}" stroke-width="2"/>')
decos.append(f'<ellipse cx="{X + 34}" cy="{Y + 4}" rx="18" ry="10" fill="#cfe6b0" stroke="#4f7a46" stroke-width="1.5"/>')
for x0, w in [(292, 112), (428, 120)]:
    X, Y = px(x0, 518 if x0 == 292 else 514)
    decos.append(f'<rect x="{X + 2}" y="{Y}" width="{w*S - 4}" height="{20*S - 2}" rx="8" fill="{WATER}"/>')
for rx_, ry_ in [(442, 509), (462, 512), (486, 508), (508, 511), (526, 507)]:
    X, Y = px(rx_, ry_)
    decos.append(f'<ellipse cx="{X}" cy="{Y}" rx="12" ry="7" fill="#8f8a80" stroke="#5f5a52" stroke-width="1.5"/>')
for cx_ in (424, 444, 464):
    X, Y = px(cx_, 104)
    decos.append(f'<ellipse cx="{X}" cy="{Y}" rx="{7*S}" ry="{3*S}" fill="#a8dcd9" stroke="#6fb3ad" stroke-width="2"/>')
    decos.append(f'<path d="M{X-5},{Y-9} q4,-5 0,-10 M{X+5},{Y-9} q4,-5 0,-10" stroke="#ffffff" stroke-width="2.2" fill="none" stroke-linecap="round"/>')
for x, y, a, b in PONDS:
    X, Y = px(x, y)
    decos.append(f'<ellipse cx="{X}" cy="{Y}" rx="{a*S}" ry="{b*S}" fill="{WATER}" stroke="{WATER_EDGE}" stroke-width="2"/>')

for seq, width in RIVERS:
    water.append(f'<polyline points="{pts(seq)}" fill="none" stroke="{RIVER}" stroke-width="{width}" stroke-linejoin="round" stroke-linecap="round" opacity="0.9"/>')
t(*px(398, 325), "泉川", 13, "#2f6fa8", "bold", "#eef1dc")
t(*px(580, 452), "新河（名字待定）", 13, "#2f6fa8", "bold", "#eef1dc", anchor="start")
t(*px(502, 198), "泉水往东流进湖", 12, "#2f6fa8", "bold", "#eef1dc")

for a, b, kind in ROADS:
    (ax, ay), (bx, by) = a, b
    a2, b2 = ((ax, ay - 3), (bx, by + 3)) if ax == bx else ((ax - 3, ay), (bx + 3, by))
    seq = pts([a2, b2])
    if kind == "road":
        roads.append(f'<polyline points="{seq}" fill="none" stroke="#a4793f" stroke-width="10" stroke-linecap="round"/>')
        roads.append(f'<polyline points="{seq}" fill="none" stroke="#ecd09a" stroke-width="6" stroke-linecap="round"/>')
    else:
        roads.append(f'<polyline points="{seq}" fill="none" stroke="#c0392b" stroke-width="7" stroke-dasharray="9,6"/>')
for (x, y), s, anchor in TAGS:
    X, Y = px(x, y)
    w = sum(12 * (0.6 if c.isascii() else 1.0) for c in s) + 12
    left = X - w / 2 if anchor == "middle" else X
    labels.append(f'<rect x="{left:.1f}" y="{Y - 14:.1f}" width="{w:.1f}" height="20" rx="4" fill="#ffffff" stroke="#c0392b" stroke-width="1.2"/>')
    labels.append(f'<text x="{left + w / 2:.1f}" y="{Y + 1:.1f}" font-size="12" fill="#9b2a1f" font-weight="bold" text-anchor="middle" font-family="{FONT}">{s}</text>')

# 终点站往西坐车出村；指北
X1, Y1 = px(124, 366)
X2, _ = px(104, 366)
roads.append(f'<line x1="{X1}" y1="{Y1}" x2="{X2}" y2="{Y1}" stroke="#a4793f" stroke-width="5" marker-end="url(#arr)"/>')
t(X2 - 8, Y1 - 4, "坐车出村", 13, anchor="end", halo="#eef1dc")
t(X2 - 8, Y1 + 14, "（过场）", 12, anchor="end", halo="#eef1dc")
t(WW * S - 34, TOP + 34, "↑", 24, weight="bold", halo="#ddd5c4")
t(WW * S - 34, TOP + 56, "北", 17, weight="bold", halo="#ddd5c4")

# 图例
ly = TOP + WH * S + 22
leg = []
for i, (name, ph) in enumerate([("开局能去", "开局"), ("过渡路段", "过渡"), ("中期开放", "中期"), ("后期开放", "后期"), ("地下", "地下")]):
    fill, stroke = PHASE[ph]
    x = 20 + i * 190
    leg.append(f'<rect x="{x}" y="{ly}" width="28" height="18" rx="4" fill="{fill}" stroke="{stroke}" stroke-width="2"/>')
    leg.append(f'<text x="{x + 36}" y="{ly + 14}" font-size="14" font-family="{FONT}">{name}</text>')
ly2 = ly + 34
samples = [('stroke="#a4793f" stroke-width="10"', 'stroke="#ecd09a" stroke-width="6"', "出入口（直接能走）"),
           ('stroke="#c0392b" stroke-width="7" stroke-dasharray="9,6"', None, "要条件才能过（红牌写条件）"),
           (f'stroke="{RIVER}" stroke-width="5"', None, "河（泉川、新河）")]
for i, (a, b, name) in enumerate(samples):
    x = 20 + i * 300
    leg.append(f'<line x1="{x}" y1="{ly2 + 8}" x2="{x + 46}" y2="{ly2 + 8}" {a}/>')
    if b:
        leg.append(f'<line x1="{x}" y1="{ly2 + 8}" x2="{x + 46}" y2="{ly2 + 8}" {b}/>')
    leg.append(f'<text x="{x + 56}" y="{ly2 + 13}" font-size="14" font-family="{FONT}">{name}</text>')
leg.append(f'<ellipse cx="{940}" cy="{ly2 + 8}" rx="20" ry="8" fill="{WATER}" stroke="{WATER_EDGE}" stroke-width="2"/>')
leg.append(f'<text x="{968}" y="{ly2 + 13}" font-size="14" font-family="{FONT}">湖、池塘</text>')
leg.append(f'<ellipse cx="{1120}" cy="{ly2 + 8}" rx="20" ry="8" fill="#a8dcd9" stroke="#6fb3ad" stroke-width="2"/>')
leg.append(f'<text x="{1148}" y="{ly2 + 13}" font-size="14" font-family="{FONT}">温泉</text>')
notes = ["① 方块按地图格数等比例画（一格 16×16），位置是大致方位；两块之间的线就是两张图的出入口。",
         "② 这版新加：潮音滩、云隐温泉；新河（清源神社的泉水往东流进天镜湖，再往南经千年杉林、蝉时雨森林、田所牧场，在潮音滩入海）；月影竹林小湖、公园池塘、果林蓄水池。",
         "③ 试炼之窟在惊蛰宫祭坛下面，按层随机生成，不算在 22 张里；室内另算。有水的地方都能钓鱼，温泉池除外（暂定）。"]
for i, n in enumerate(notes):
    leg.append(f'<text x="20" y="{ly2 + 50 + i * 24}" font-size="14" font-family="{FONT}">{n}</text>')

W_PX, H_PX = int(WW * S), int(TOP + WH * S + LEG)
title = f"流萤村大地图示意（第二版）· 户外 {len(MAPS)} 张（开局 12、过渡 5、中期 3、后期 2）· 合计约 {area / 10000:.1f} 万格"
svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W_PX}" height="{H_PX}" viewBox="0 0 {W_PX} {H_PX}">'
       f'<defs><marker id="arr" markerWidth="8" markerHeight="8" refX="4" refY="4" orient="auto"><path d="M0,0 L8,4 L0,8 z" fill="#a4793f"/></marker></defs>'
       f'<rect width="100%" height="100%" fill="#ffffff"/>'
       f'<text x="20" y="42" font-size="22" font-weight="bold" font-family="{FONT}">{title}</text>'
       + "".join(ground + blocks + decos + water + roads + labels + leg) + "</svg>")
src = OUT.with_suffix(".svg")
src.write_text(svg, encoding="utf-8")
subprocess.run([CHROME, "--headless", "--disable-gpu", f"--screenshot={OUT.with_suffix('.png')}",
                f"--window-size={W_PX},{H_PX}", src.as_uri()], capture_output=True, timeout=60)
print("ok", len(MAPS), area, OUT.with_suffix(".png"))

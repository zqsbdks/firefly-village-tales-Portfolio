"""世界总图草案 v9（示意图，非美术）：方块=地图（约按格数），实线=出口，虚线框=过渡路段/地下，蓝线=河道，圆圈=节日会场。"""
import sys
out = sys.argv[1]
W, H = 1800, 1240
FONT = "Microsoft YaHei, Noto Sans CJK SC, sans-serif"
AREAS = {
    # id: (x, y, w, h, 名称, 尺寸, 内容行, 填充色)
    "crater": (40, 90, 300, 230, "落星山·星见湖 ★新", "96×96", ["环形山脊围着圆湖（雨水积成）", "湖岸钓点带、检录称量桌", "休憩小屋（有顶）、观景台"], "#d2dfe8"),
    "falls": (610, 380, 210, 190, "白瀑潭 ★新", "64×64", ["参道旁，泉川流下神社台地", "形成的瀑布深潭", "碎石滩、钓大鱼"], "#cfe4e6"),
    "valley": (840, 90, 280, 200, "青叶峡", "128×96", ["山脊北侧 · 修桥后 3 个入口", "青叶溪向北流出山外", "石门（洞窟唯一已知入口）"], "#d6e8d0"),
    "cave": (1140, 105, 150, 130, "伏流洞", "112×80 · 地下", ["穿过山体的虫道水道", "把山北的水引到泉眼"], "#e3ddd2"),
    "lake": (1310, 90, 340, 220, "天镜湖", "144×112", ["山脊北侧 · 雪水与雨水积成", "青叶溪源头，湖水向北流", "环湖岸边、测绘员久野朔"], "#cfe3ea"),
    "orchard": (40, 400, 280, 200, "日向坡", "112×80", ["田所家果园、三枝家（采药）", "早濑家（苗圃）", "山路（春山巡游）"], "#e2e6c4"),
    "bamboo": (360, 400, 210, 180, "月影竹林 ★新", "80×64", ["月影竹林小径、风声", "春笋、竹节虫", "竹料（森田木工房）"], "#c9dfb6"),
    "shrine": (600, 100, 220, 200, "清源神社", "80×80", ["泉眼（泉川源头）、参道", "本殿、拜殿、神社事务所", "朝仓家（宫司一家）"], "#e8dcc8"),
    "temple": (1090, 330, 230, 210, "惊蛰宫（庙域）★独立", "64×48", ["11 处修复点（原地换样）", "山门、参道、拜殿、本殿等", "试炼之窟入口、久世家", "修复后：斗虫、观赏、参拜"], "#e6d8c4"),
    "forest": (1360, 380, 210, 200, "蝉时雨森林", "128×96", ["古树、捕虫地", "林中小路"], "#cde0c0"),
    "deep": (1600, 380, 180, 200, "千年杉林", "128×96", ["无建筑", "深林采集、稀有虫", "护林员巡山"], "#bcd4b0"),
    "public": (180, 690, 220, 170, "樱坂", "80×64", ["村务所（风物志、评价）", "藤野家、诊所·水泽家", "小学校（礼堂）·柏木家", "邮务站、终点站旁空地、合租屋"], "#ead8c8"),
    "village": (480, 690, 220, 170, "商店街·商业街", "80×64", ["广场（遮棚）、告示板、集会所", "松原杂货店、花井餐馆", "黑川铁匠铺、森田木工房", "斗虫用品店、高桥家"], "#f0e2c8"),
    "lane": (780, 700, 220, 160, "住宅巷", "80×64", ["片山家、野村家、久野家", "织部染织坊", "研究工作住处（佐伯、南条）"], "#eadfcf"),
    "farm": (1120, 680, 270, 210, "农场与田野 ★开局", "96×80", ["主角的家（婚后配偶同住）", "牧棚、旧温室、耕地（布局不动）", "池塘、田川流过（可钓鱼）"], "#dfe9c6"),
    "wetland": (40, 960, 230, 160, "河口芦苇湿地 ★新", "80×64", ["泉川入海口", "芦苇、蜻蜓、水生虫", "候鸟、河口钓鱼"], "#d8e6cf"),
    "coast": (310, 960, 470, 160, "海岸与渔港", "128×80", ["滨野家、浦田修船屋、礁石潮池", "登船码头 → 游船甲板（单独场景）", "岸上宴席区（雨天也用）、海钓"], "#d4e4ec"),
    "terrace": (1120, 960, 280, 170, "梯田与水渠 ★新", "96×64", ["田所家稻田、水渠（引田川）", "公共晒谷场、共同仓（有顶）", "青蛙、萤火虫、泥鳅"], "#dcebc4"),
}
TRANS = {
    # 过渡路段：(x, y, w, h, 名称)
    "t_climb": (110, 342, 104, 40, "九曲山道"),
    "t_field": (920, 630, 120, 44, "田间小路"),
    "t_hill": (300, 625, 104, 44, "地藏小路"),
    "t_slope": (240, 895, 104, 44, "潮风坂"),
    "t_pier": (1620, 322, 104, 40, "芦花栈道"),
    "t_road": (880, 400, 170, 48, "两社参拜道 ★新"),
}
LINKS = [  # 出口连接（a, b, 说明）
    ("village", "t_field", ""), ("t_field", "farm", ""), ("farm", "lane", ""), ("village", "public", ""), ("village", "lane", ""),
    ("village", "falls", "参道"), ("falls", "shrine", "参道"), ("shrine", "t_road", "石阶"), ("t_road", "temple", "灯笼路"), ("temple", "forest", ""), ("forest", "deep", ""), ("deep", "t_pier", ""),
    ("t_pier", "lake", ""), ("village", "t_hill", ""), ("t_hill", "orchard", ""), ("public", "t_slope", ""), ("t_slope", "coast", ""),
    ("farm", "forest", "林边小路"), ("orchard", "t_climb", ""), ("t_climb", "crater", ""), ("bamboo", "orchard", ""), ("bamboo", "shrine", ""),
    ("bamboo", "village", ""), ("wetland", "coast", ""), ("wetland", "public", ""), ("farm", "terrace", ""), ("terrace", "coast", "海边田埂"), ("falls", "bamboo", ""),
]
GATED = [("valley", "shrine", "修桥后"), ("valley", "bamboo", "修桥后"), ("valley", "lake", "修桥后"), ("valley", "cave", "石门")]
FEST = [  # (编号, x, y, 名称)
    (1, 540, 555, "春山巡游·月影竹林"), (1, 790, 545, "春山巡游·白瀑潭"), (1, 1440, 555, "春山巡游·古树"), (1, 1130, 478, "春山巡游·惊蛰宫外院"), (1, 280, 575, "春山巡游·果林"),
    (2, 300, 835, "春巡回马戏团"), (3, 525, 835, "夏斗虫大会"), (3, 1180, 478, "夏斗虫大会（修复后）"), (4, 790, 135, "泉水花火祭"),
    (5, 740, 1095, "海上舟宴"), (6, 1370, 1100, "秋丰收祭"), (7, 300, 295, "秋钓鱼大会"), (8, 500, 555, "百鬼夜行祭"), (8, 655, 835, "百鬼夜行祭·集合"),
    (9, 570, 835, "冬物产与工艺展"), (10, 790, 275, "岁末祈福祭"), (10, 1230, 478, "岁末祈福祭"), (4, 1280, 478, "泉水花火祭（修复后惊蛰宫同时办）"),
]
LEGEND = ["①春山巡游：商店街集合，月影竹林、白瀑潭、古树、庙外院、果林盖章",
          "②春巡回马戏团：终点站旁空地（雨天小学校礼堂）", "③夏斗虫大会：商店街广场遮棚（修复后迁庙庭院）", "④泉水花火祭：清源神社（修复后惊蛰宫同时办）",
          "⑤海上舟宴：码头登船→游船甲板；岸宴备选", "⑥秋丰收祭：梯田晒谷场（雨天共同仓）", "⑦秋钓鱼大会：坑湖湖岸（雨天休憩小屋）", "⑧百鬼夜行：商店街集合→步道→月影竹林边缘灯点",
          "⑨冬物产与工艺展：商店街集会所", "⑩岁末祈福祭：两座神社（NPC 分别去两边祈福）", "★普通结局：两座神社联合祭典，参拜道相连", "★隐藏结局（候选）：祭典当晚的两社参拜道", "锁＝开局去不了；其余地方开局就能去"]
RIVERS = [  # (路径, 名称, 名称位置, 虚线)
    ("M 1330 220 C 1250 200, 1180 170, 1120 150 L 980 110 L 960 60", "青叶溪（向北流出山外）", (985, 75), False),
    ("M 1215 235 C 1100 305, 950 305, 822 230", "地下水脉（虫道）", (930, 322), True),
    ("M 715 290 C 715 340, 715 380, 700 430 S 640 600, 560 680 S 440 820, 420 950 S 250 1000, 200 1215", "泉川", (585, 640), False),
    ("M 600 645 C 700 650, 900 690, 1010 690 S 1180 760, 1250 820 S 1250 1000, 1300 1215", "田川", (1270, 930), False),
]
RIDGE = "M 835 40 L 832 250 L 900 300 L 1000 300 L 1300 318 L 1700 330"
NOTE = ["水系与剧情：天镜湖在北部群山另一侧，青叶溪向北流出山外，翻不过山脊，所以大旱时村子这边无水可用；",
        "虫神让虫群在山体里挖出水道（伏流洞），把山北的水引到清源神社的泉眼，成为村里唯一的河“泉川”。村民不知道泉水从何而来。坑湖只积雨水。"]
def center(key):
    x, y, w, h = (AREAS.get(key) or TRANS.get(key))[:4]
    return x + w / 2, y + h / 2

parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" font-family="{FONT}">',
         '<rect width="100%" height="100%" fill="#f7f4ec"/>',
         f'<rect x="0" y="{H-40}" width="{W}" height="40" fill="#b9d3e0"/><text x="{W/2}" y="{H-14}" font-size="18" text-anchor="middle" fill="#3d6478">大 海（南）</text>',
         '<text x="40" y="34" font-size="22" font-weight="bold" fill="#333">流萤村世界总图（草案 v9）</text>',
         '<text x="40" y="58" font-size="13" fill="#666">北在上 · 方块约按地图格数 · 实线＝出口 · 虚线框＝过渡路段／地下 · 蓝线＝河（泉川、田川、山溪）· 蓝虚线＝伏流 · 圆圈＝节日候选会场 · 全部可调</text>',
         '<text x="1310" y="76" font-size="14" fill="#8a7f6a">▲▲ 北部群山（山脊以北：湖、溪谷、洞窟）▲▲</text>']
# 河道
for path, name, (tx, ty), dashed in RIVERS:
    dash = ' stroke-dasharray="10 8"' if dashed else ''
    parts.append(f'<path d="{path}" fill="none" stroke="#5a9ac0" stroke-width="{4 if dashed else 7}" stroke-linecap="round" opacity="0.75"{dash}/>')
    parts.append(f'<text x="{tx}" y="{ty}" font-size="13" fill="#3f7aa0">{name}</text>')
parts.append(f'<path d="{RIDGE}" fill="none" stroke="#8a7f6a" stroke-width="3" stroke-dasharray="2 6"/><text x="1500" y="312" font-size="13" fill="#8a7f6a">▲▲ 山脊（分水岭）▲▲</text>')
for i, line in enumerate(NOTE): parts.append(f'<text x="40" y="{H-58+i*16}" font-size="12" fill="#3f6a88">{line}</text>')
# 连接线
for a, b, label in LINKS:
    (x1, y1), (x2, y2) = center(a), center(b)
    parts.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="#7a6a52" stroke-width="3"/>')
    if label: parts.append(f'<text x="{(x1+x2)/2+6}" y="{(y1+y2)/2-4}" font-size="12" fill="#7a6a52">{label}</text>')
for a, b, label in GATED:
    (x1, y1), (x2, y2) = center(a), center(b)
    parts.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="#a0522d" stroke-width="2.5" stroke-dasharray="8 6"/>')
    parts.append(f'<text x="{(x1+x2)/2+6}" y="{(y1+y2)/2-4}" font-size="12" fill="#a0522d">{label}</text>')
# 巴士
x, y, w, h = AREAS["public"][:4]
parts.append(f'<line x1="{x}" y1="{y+h-30}" x2="20" y2="{y+h-30}" stroke="#7a6a52" stroke-width="3" stroke-dasharray="3 5"/><text x="22" y="{y+h-38}" font-size="12" fill="#7a6a52">← 村外（巴士）</text>')
# 地图方块
for key, (x, y, w, h, name, size, lines, fill) in AREAS.items():
    dash = ' stroke-dasharray="6 5"' if key == "cave" else ""
    parts.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="10" fill="{fill}" stroke="#6b5b45" stroke-width="2"{dash}/>')
    parts.append(f'<text x="{x+12}" y="{y+26}" font-size="17" font-weight="bold" fill="#333">{name}</text>')
    parts.append(f'<text x="{x+12}" y="{y+45}" font-size="12" fill="#777">{size}</text>')
    for i, line in enumerate(lines): parts.append(f'<text x="{x+12}" y="{y+68+i*19}" font-size="13" fill="#444">{line}</text>')
for key, (x, y, w, h, name) in TRANS.items():
    parts.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="8" fill="#fbf8f0" stroke="#8a7a60" stroke-width="2" stroke-dasharray="5 4"/>')
    parts.append(f'<text x="{x+w/2}" y="{y+h/2+5}" font-size="13" text-anchor="middle" fill="#5a4a32">{name}</text>')
# 锁定区域：开局去不了，要修复或解锁（节日会场都必须开局可去，所以不锁）
LOCKS = {
    "valley": ["修桥后开放", "村务所告示捐建（人气 20）"],
    "cave": ["宝物殿（庙第 8 处修复）", "找到石钥匙，开溪谷石门"],
    "deep": ["入口倒着大杉木", "斧头升到铜级才能砍开"],
    "lake": ["修好芦花栈道", "或修桥后从溪谷进"],
    "t_pier": ["栈道损坏：捐建修复"],
    "temple": ["各区随 11 处修复开放", "试炼之窟：修好山门后"],
    "farm": ["旧温室：修复后可进"],
    "coast": ["游船甲板：仅舟宴当天"],
}
for key, lines in LOCKS.items():
    x, y, w, h = (AREAS.get(key) or TRANS.get(key))[:4]
    if key in TRANS:
        bx, by = x - (max(len(t) for t in lines) * 12 + 34) - 6, y + 8
    elif key == "cave":
        bx, by = x, y + h + 6
    else:
        bx, by = x + 8, y + h - 8 - 17 * len(lines)
    parts.append(f'<rect x="{bx}" y="{by}" width="{max(len(t) for t in lines) * 12 + 34}" height="{17 * len(lines) + 6}" rx="5" fill="#5b2c2c" opacity="0.88"/>')
    parts.append(f'<text x="{bx + 8}" y="{by + 16}" font-size="12" font-weight="bold" fill="#ffd27a">锁</text>')
    for i, t in enumerate(lines): parts.append(f'<text x="{bx + 26}" y="{by + 16 + i * 17}" font-size="12" fill="#fff">{t}</text>')
# 节日会场
NUM = "①②③④⑤⑥⑦⑧⑨⑩"
for n, x, y, name in FEST:
    parts.append(f'<circle cx="{x}" cy="{y}" r="13" fill="#d9534f" opacity="0.9"/><text x="{x}" y="{y+5}" font-size="14" text-anchor="middle" fill="#fff" font-weight="bold">{n}</text>')
# 结局（金色星号）
for x, y, label in [(905, 470, "普通结局"), (905, 452, "")]:
    pass
parts.append('<text x="884" y="478" font-size="22" fill="#d4a017">★</text><text x="906" y="476" font-size="12" fill="#9a7410">联合祭典、隐藏结局（候选）</text>')
# 图例
lx, ly = 1405, 930
parts.append(f'<rect x="{lx-14}" y="{ly-28}" width="388" height="{len(LEGEND)*17+40}" rx="8" fill="#fffdf7" stroke="#c9b99a"/>')
parts.append(f'<text x="{lx}" y="{ly-8}" font-size="14" font-weight="bold" fill="#333">年度节日候选会场</text>')
for i, t in enumerate(LEGEND): parts.append(f'<text x="{lx}" y="{ly+12+i*17}" font-size="12" fill="#444">{t}</text>')
parts.append('</svg>')
open(out, "w", encoding="utf-8").write("\n".join(parts))
print("ok")

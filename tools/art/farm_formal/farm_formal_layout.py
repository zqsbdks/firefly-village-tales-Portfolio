# 正式农场的布局（2026-11-05，用户已定的第六版设计图）：画设计图 docs/gameplay/map_sketches/farm_cells_20261105.png，
# 同时导出灰盒用的格子数据 tools/art/farm_formal/farm_formal_layout.json（build_farm_formal_graybox.gd 读它搭地图）。
# 用法：python -X utf8 tools/art/farm_formal/farm_formal_layout.py
# 第七版说明（2026-11-11，地图与世界会话；主管定农场布局可以改，地图规则照用户定的“水面像手绘池塘、不要方方正正”）：
#   开局送的牧棚摆上了（原来只画虚线、地图上没有房子），门前一条路接到北边的路；两个池塘、七块野草地从椭圆改成不规则的轮廓。
#   牧棚那几格不能再耕，池塘边能耕的格有增有减：存档指纹跟着变，旧档里落在不能耕格上的耕地读档时去掉（game_session.gd 的 _upgrade_clear_save）。
# 第六版说明：在第五版上加开局的草：野草地长满高草，开局送的牧棚前面一小片牧草。
# 第三版说明：野草地留着，改成长草地（割草后能锄地、铺地砖、放东西）。
# 第二版说明：按用户意见像星露谷一样，草地、泥路基本都能锄地种菜；
# 去掉农场仓棚、围栏；牧棚改成玩家建筑（开局送一个，默认位置画虚线）。只画地面、水、林子、建筑和固定装饰。
import json
import math
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "docs" / "gameplay" / "map_sketches" / "farm_cells_20261105"
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
FONT = "Microsoft YaHei, sans-serif"
T = 10
W, H = 96, 80
TOP, LEG = 56, 540

COL = {"pgrass": "#4fae4f", "pet": "#f2c6c2", "hollow": "#f1e7bd", "till": "#b9dc8c", "lush": "#86bd5c", "path": "#dcbb7a", "porch": "#f3e4bd", "exit": "#ffffff", "bridge": "#a8763e", "shallow": "#a9d3ef",
       "water": "#5d9fd6", "forest": "#4f7a46", "bush": "#7f9a52", "rock": "#a3a196", "house": "#c4584a", "greenhouse": "#8fc2bb",
       "shrine": "#b8483a", "barn": "#a8573c", "fixed": "#3f6fb0", "prop": "#9c7a55", "decor": "#6f8f5a", "hidden": "#e7c98f", "view": "#f1e7bd"}
grid = [["till"] * W for _ in range(H)]


def inside_poly(px, py, pts):
    hit, j = False, len(pts) - 1
    for i in range(len(pts)):
        (xi, yi), (xj, yj) = pts[i], pts[j]
        if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
            hit = not hit
        j = i
    return hit


def seg_dist(px, py, a, b):
    (ax, ay), (bx, by) = a, b
    dx, dy = bx - ax, by - ay
    t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy))) if dx or dy else 0
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


def paint(kind, test):
    for y in range(H):
        for x in range(W):
            if test(x + 0.5, y + 0.5):
                grid[y][x] = kind


def poly(kind, pts):
    paint(kind, lambda x, y: inside_poly(x, y, pts))


def rect(kind, x0, y0, x1, y1):
    paint(kind, lambda x, y: x0 <= x < x1 and y0 <= y < y1)


def ellipse(kind, cx, cy, rx, ry):
    paint(kind, lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1)


def blob(kind, cx, cy, rx, ry, lobes, only=None):
    """不规则的一团（2026-11-11）：椭圆的半径随方向起伏，lobes 是 [(几瓣, 幅度, 相位)…]；only 给了就只涂这些种类的格。"""
    def test(x, y):
        dx, dy = (x - cx) / rx, (y - cy) / ry
        a = math.atan2(dy, dx)
        f = 1.0 + sum(amp * math.sin(n * a + ph) for n, amp, ph in lobes)
        return dx * dx + dy * dy <= f * f and (only is None or grid[int(y)][int(x)] in only)
    paint(kind, test)


def shore(water="water", shallow="shallow"):
    """水四周一圈（连斜角）不是水的格改成浅水。"""
    ring = [(x, y) for y in range(H) for x in range(W) if grid[y][x] != water and any(
        0 <= y + dy < H and 0 <= x + dx < W and grid[y + dy][x + dx] == water for dy in (-1, 0, 1) for dx in (-1, 0, 1))]
    for x, y in ring:
        grid[y][x] = shallow


def stroke(kind, pts, width):
    paint(kind, lambda x, y: min(seg_dist(x, y, pts[i], pts[i + 1]) for i in range(len(pts) - 1)) <= width / 2)


# 四周成片的林子，留出三个出口和南边的隐藏小路
for pts in [[(0, 0), (57, 0), (57, 4.5), (52, 5), (47, 4), (41, 5.5), (35, 5), (29, 6.5), (23, 6), (17, 7.5), (11, 7), (6, 8.5), (0, 8)],
            [(62, 0), (96, 0), (96, 9), (92, 8.5), (87, 7), (81, 6.5), (75, 5), (69, 6), (65, 5), (62, 4.5)],
            [(0, 8), (4, 8.5), (5, 13), (3, 18), (4, 23), (3, 27.5), (0, 27.5)],
            [(0, 32), (3, 32), (4, 38), (3, 44), (4.5, 50), (3, 54), (2.5, 60), (3.5, 66), (2, 72), (0, 73)],
            [(96, 9), (92, 9), (91, 15), (92.5, 21), (91, 27), (92, 34), (96, 34)],
            [(96, 40), (92, 40), (91.5, 47), (93, 54), (91, 61), (92.5, 67), (91, 71), (96, 71)],
            [(0, 80), (0, 72), (5, 73), (12, 71.5), (20, 73), (28, 71), (36, 72.5), (44, 71), (52, 72), (60, 70.5), (66, 71.5), (69, 72), (69, 80)],
            [(70, 80), (70, 72), (74, 71.5), (80, 72.5), (86, 70.5), (91, 72), (96, 71), (96, 80)]]:
    poly("forest", pts)
# 林边一圈灌木和石头（装饰，挡路，砍不动）
edge = []
for y in range(H):
    for x in range(W):
        if grid[y][x] == "till" and any(0 <= y + dy < H and 0 <= x + dx < W and grid[y + dy][x + dx] == "forest"
                                        for dy in (-1, 0, 1) for dx in (-1, 0, 1)):
            h = (x * 7349 + y * 1931) % 100
            if h < 42:
                edge.append((x, y, "rock" if h < 12 else "bush"))
for x, y, k in edge:
    grid[y][x] = k

# 野草地：长着长草，能走；割掉草才能锄地、铺地砖、放东西
MEADOWS = [(16, 23, 5, 3.5), (84, 14, 6, 4), (88, 58, 3.5, 6), (52, 68.5, 9, 2.5), (80, 68.5, 6, 2.5), (28, 62, 4, 5), (11, 50, 5, 3)]
for i, (cx, cy, rx, ry) in enumerate(MEADOWS):
    # 2026-11-11 第七版：不规则的团块（每块三瓣、五瓣起伏，相位各不相同），不再是椭圆
    blob("lush", cx, cy, rx, ry, [(3, 0.18, 0.9 + i * 1.7), (5, 0.10, 2.1 + i * 0.8)], only={"till"})
# 泥路（也能锄地）
for pts, w in [([(0, 29.5), (20, 29.5), (34, 29.5), (46, 29.5)], 2), ([(46, 17), (46, 29.5)], 2),
               ([(59.5, 0), (59.5, 8), (60, 14), (59.5, 26)], 2), ([(59.5, 26), (60, 33), (62, 37), (70, 37), (80, 37.2), (96, 37)], 2),
               ([(17, 16), (17, 29.5)], 2), ([(46, 29.5), (46, 50), (45.5, 60), (46, 68)], 1.5), ([(25, 29.5), (25.5, 40), (25, 50), (22, 55)], 1.5)]:
    stroke("path", pts, w)
# 水：西南一个单独的池塘（大地图上没有河流进农场，用户 2026-11-05 指出），一圈浅水（2026-11-09 起不能走）
# 2026-11-11 第七版：手绘池塘那样的不规则轮廓（正下方的岸线不变：游戏点位“池塘边”在 (14.5, 69.5)，对着它上面的水钓鱼）
blob("water", 14, 61.5, 9.5, 6.5, [(3, 0.16, math.pi / 2), (5, 0.10, math.pi / 2)])
shore()
# 固定建筑和装饰
rect("house", 42, 10, 51, 17)
rect("barn", 66, 11, 77, 18)      # 开局送的牧棚（2026-11-11 第七版摆上；图是 later_牧棚_1级，扩建后换 2 级由界面按扩建记录换）
rect("greenhouse", 12, 9, 23, 16)
rect("shrine", 55, 6, 57, 8)
rect("prop", 37, 11, 38, 14)      # 柴垛
# 2026-11-13 主管转用户：房子后面晾着衣服不合理（爷爷奶奶走了好些年），晒衣竿去掉，留草地
rect("decor", 36, 24, 38, 26)     # 装饰樟树
grid[18][50] = grid[18][51] = "fixed"   # 出货箱（开局就有）
grid[18][41] = "fixed"                  # 邮筒（开局就有）
DOORS = [(46, 16), (17, 15)]
for x, y in DOORS:
    grid[y + 1][x] = "porch"            # 门前一格不能锄，保证进得了门
EXITS = [(0, 29), (0, 30), (59, 0), (60, 0), (95, 36), (95, 37)]
for x, y in EXITS:
    grid[y][x] = "exit"
stroke("hidden", [(69.5, 70), (69.5, 74.5), (69.8, 77)], 1)
ellipse("view", 69.5, 79, 5.5, 2.6)
BARN = (66, 11, 77, 18)   # 开局送的牧棚
stroke("path", [(59.5, 18.6), (66, 18.6), (77.5, 18.6)], 1.5)   # 牧棚门前的路，接北边那条路

# 自查第四版：房前路接上北边、东边的路；东边加小池塘、房前加水井，浇水不用跑太远；门旁留宠物窝的位置；
# 溪源老树洞加沿溪的隐藏小路；林边走不进去的零碎格改成灌木
stroke("path", [(46, 23), (59.5, 23)], 2)
blob("water", 80, 52, 4.5, 3, [(3, 0.18, 0.4), (4, 0.10, 2.0)])
shore()
for x, y in [(37, 19), (38, 19), (37, 20), (38, 20)]:
    grid[y][x] = "fixed"
for x, y in [(53, 18), (54, 18), (53, 19), (54, 19)]:
    grid[y][x] = "pet"
stroke("hidden", [(9.5, 9.5), (9.5, 3.5)], 1)
ellipse("hollow", 11, 3, 2.2, 1.6)
paint("pgrass", lambda x, y: 68 <= x < 74 and 19 <= y < 23 and grid[int(y)][int(x)] == "till")   # 开局送的一小片牧草
WALK = {"pgrass", "till", "lush", "path", "porch", "exit", "bridge", "hidden", "view", "hollow", "pet"}   # 浅水 2026-11-09 起不能走（用户改）
seen, todo = {(46, 17)}, [(46, 17)]
while todo:
    x, y = todo.pop()
    for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
        if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in seen and grid[ny][nx] in WALK:
            seen.add((nx, ny))
            todo.append((nx, ny))
fixed_pockets = 0
for y in range(H):
    for x in range(W):
        if grid[y][x] in WALK and (x, y) not in seen:
            grid[y][x] = "bush"
            fixed_pockets += 1
water_cells = [(x, y) for y in range(H) for x in range(W) if grid[y][x] in ("water", "shallow")]
far = max((min(abs(x - a) + abs(y - b) for a, b in water_cells), x, y) for y in range(H) for x in range(W) if grid[y][x] == "till")
hollow = sum(r.count("hollow") for r in grid)
print("零碎格改灌木", fixed_pockets, "离水最远的田", far, "树洞空地格数", hollow)

count = {}
for row in grid:
    for k in row:
        count[k] = count.get(k, 0) + 1
tillable = count["till"] + count["path"] + count["lush"] + count.get("pgrass", 0)

# ---------------- 画 ----------------
parts, labels = [], []
for y in range(H):
    for x in range(W):
        parts.append(f'<rect x="{x*T}" y="{y*T+TOP}" width="{T}" height="{T}" fill="{COL[grid[y][x]]}"/>')
for i in range(W + 1):
    parts.append(f'<line x1="{i*T}" y1="{TOP}" x2="{i*T}" y2="{TOP+H*T}" stroke="#000" stroke-opacity="{0.22 if i % 8 == 0 else 0.07}"/>')
for j in range(H + 1):
    parts.append(f'<line x1="0" y1="{j*T+TOP}" x2="{W*T}" y2="{j*T+TOP}" stroke="#000" stroke-opacity="{0.22 if j % 8 == 0 else 0.07}"/>')
for x, y in DOORS:
    parts.append(f'<rect x="{x*T+1}" y="{y*T+TOP+1}" width="{T-2}" height="{T-2}" fill="#2b1d12"/>')
for x, y in EXITS:
    parts.append(f'<rect x="{x*T+1}" y="{y*T+TOP+1}" width="{T-2}" height="{T-2}" fill="#ffffff" stroke="#c0392b" stroke-width="2"/>')
parts.append(f'<rect x="{39*T}" y="{8*T+TOP}" width="{14*T}" height="{9*T}" fill="none" stroke="#7a2f25" stroke-width="2" stroke-dasharray="6,4"/>')
x0, y0, x1, y1 = BARN
parts.append(f'<rect x="{x0*T}" y="{y0*T+TOP}" width="{(x1-x0)*T}" height="{(y1-y0)*T}" fill="#a8573c" fill-opacity="0.18" stroke="#a8573c" stroke-width="2.5" stroke-dasharray="7,4"/>')
parts.append(f'<polyline points="{69.5*T},{70*T+TOP} {69.5*T},{74.5*T+TOP} {69.8*T},{77*T+TOP}" fill="none" stroke="#7a5a2a" stroke-width="2" stroke-dasharray="4,3"/>')


def text(x, y, s, size=12, color="#1e1e1e", weight="normal", bg=True):
    if bg:
        w = sum(size * (0.6 if c.isascii() else 1.0) for c in s) + 8
        labels.append(f'<rect x="{x*T - w/2:.1f}" y="{y*T+TOP-size-1}" width="{w:.1f}" height="{size+7}" rx="3" fill="#ffffffd9"/>')
    labels.append(f'<text x="{x*T}" y="{y*T+TOP+2}" font-size="{size}" fill="{color}" text-anchor="middle" font-weight="{weight}" font-family="{FONT}">{s}</text>')


text(46.5, 13.6, "主角的家", 13, "#ffffff", "bold", bg=False)
text(46, 7.2, "虚线：升到 3 级的最大范围（门朝南）", 10)
text(17.5, 12.8, "旧温室", 12, "#1e1e1e", "bold", bg=False)
text(17.5, 14.4, "（修好后能进）", 10, bg=False)
text(71.5, 14.0, "牧棚（开局送）", 12, "#7a2f25", "bold")
text(71.5, 16.3, "（玩家建筑，默认放这里）", 10, "#7a2f25")
text(56, 4.8, "屋后小祠", 10)
text(36.5, 10.2, "柴垛", 10)
text(37, 27.4, "装饰樟树", 10)
text(51, 20.4, "出货箱", 10)
text(41.5, 20.4, "邮筒", 10)
text(48, 46, "除了水、林子、建筑和装饰，都能锄地种菜（像星露谷）", 15, weight="bold")
for cx, cy, rx, ry in MEADOWS:
    text(cx, cy + 0.4, "野草地", 10)
text(14, 61.8, "池塘", 13, "#ffffff", "bold", bg=False)
text(14, 63.8, "一圈浅水（不能走）", 10, "#ffffff", bg=False)
text(16.5, 3.4, "★ 林中老树洞（隐藏小路）", 11, "#7a2f25", "bold")
text(34.2, 20.4, "水井", 10)
text(57.6, 21.0, "宠物窝位置", 10)
text(80, 52.6, "小池塘", 11, "#ffffff", "bold", bg=False)
text(71, 24.6, "牧草（开局送的一小片）", 10)
text(69.5, 76.4, "★ 隐藏小路", 10, "#7a2f25", "bold")
text(69.5, 79.2, "崖边看海台", 10, "#7a2f25", "bold", bg=False)
text(7.5, 26.6, "← 流萤商店街", 12, weight="bold")
text(59.5, 2.4, "↑ 蝉时雨森林", 12, weight="bold")
text(90, 35.4, "田所牧场 →", 12, weight="bold")

title = f"正式农场设计图（第七版，2026-11-11 摆上牧棚、池塘和野草地改成不规则轮廓）· 96×80 格，每格 16×16 · 能锄地 {tillable} 格（含割草后能锄的 {count['lush'] + count.get('pgrass', 0)} 格）"
ly = TOP + H * T + 16
ROWS = [(["till"], "草地", "能", "能", "能", "能", "—", "种菜、种果树、放设备、建房子"),
        (["path"], "泥路", "能", "能", "能", "能", "—", "也能锄（像星露谷）"),
        (["lush"], "高草（开局长满野草地）", "能", "割草后", "割草后", "割草后", "—", "割了掉纤维 1～2，25% 蹦出一只虫"),
        (["pgrass"], "牧草（开局送一小片）", "能", "割草后", "割草后", "割草后", "—", "动物放牧时吃；割了掉干草 0～1"),
        (["porch", "exit"], "门前格、出口格", "能", "不能", "不能", "不能", "—", "保证进得了门、出得了图"),
        (["shallow"], "浅水", "不能", "不能", "不能", "不能", "能", "池塘边一圈；用户 2026-11-09 改成不能走，站在岸上钓"),
        (["water"], "深水（两个池塘）", "不能", "不能", "不能", "不能", "能", "“农场池塘”的鱼"),
        (["forest"], "林子", "不能", "不能", "不能", "不能", "—", "四周成片"),
        (["bush", "rock"], "灌木、石头", "不能", "不能", "不能", "不能", "—", "装饰，砍不动"),
        (["house", "greenhouse", "shrine", "barn"], "房子、旧温室、小祠、牧棚", "不能", "不能", "不能", "不能", "—", "黑格是门"),
        (["fixed"], "出货箱、邮筒、水井", "不能", "不能", "不能", "不能", "—", "开局就有；水井给水壶加水（暂定）"),
        (["pet"], "宠物窝位置", "能", "不能", "不能", "不能", "—", "第 2 天领养后放宠物窝"),
        (["prop", "decor"], "固定装饰", "不能", "不能", "不能", "不能", "—", "柴垛、装饰樟树"),
        (["hidden", "view", "hollow"], "隐藏小路、看海台、树洞", "能", "不能", "不能", "不能", "—", "外面看着像林子")]
COLS = [(14, "颜色"), (60, "是什么"), (215, "能走"), (265, "能锄地"), (330, "能铺地砖"), (405, "能放东西"), (480, "能钓鱼"), (540, "格数"), (595, "说明")]
leg = [f'<text x="{x}" y="{ly + 14}" font-size="13" font-weight="bold" font-family="{FONT}">{name}</text>' for x, name in COLS]
for r, (keys, name, walk, till_, floor, place, fish, note) in enumerate(ROWS):
    y = ly + 24 + r * 22
    for i, k in enumerate(keys):
        leg.append(f'<rect x="{14 + i*10}" y="{y + 2}" width="9" height="14" fill="{COL[k]}" stroke="#444" stroke-width="0.6"/>')
    cells = sum(count.get(k, 0) for k in keys)
    for x, value in [(60, name), (215, walk), (265, till_), (330, floor), (405, place), (480, fish), (540, str(cells)), (595, note)]:
        color = "#2e7d32" if value == "能" else "#c77700" if value == "割草后" else "#9a9a9a" if value in ("不能", "—") else "#1e1e1e"
        leg.append(f'<text x="{x}" y="{y + 14}" font-size="13" fill="{color}" font-family="{FONT}">{value}</text>')
notes = ["① 草有三种：矮草（挡路，以后在空草地上冒出来，开局没有）、高草（能走，开局长满野草地）、牧草（能走，动物放牧时吃，",
         "    开局在牧棚前送一小片）。都要先除掉才能锄地、铺地砖、放东西；只长在没锄、没铺、没放东西的空地上，最多占空地的三成。",
         "② 像星露谷，基本都能锄地；牧棚是玩家建筑，开局送一个（虚线框）；没有仓棚、围栏，也没有河流进农场。",
         "③ 东边小池塘和房前水井方便打水；门旁留宠物窝的位置；两处隐藏地点：林中老树洞、崖边看海台。",
         "④ 黑格是门，红框格是出口：西边去流萤商店街，北边去蝉时雨森林，东边去田所牧场。",
         "⑤ 会变的东西不画：捕虫点、果树、采集物、石块、作物、加工设备、以后长出来的矮草。"]
for i, n in enumerate(notes):
    leg.append(f'<text x="14" y="{ly + 24 + len(ROWS)*22 + 18 + i*21}" font-size="13" font-family="{FONT}">{n}</text>')
svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W*T}" height="{TOP+H*T+LEG}" viewBox="0 0 {W*T} {TOP+H*T+LEG}">'
       f'<rect width="100%" height="100%" fill="#ffffff"/>'
       f'<text x="14" y="34" font-size="17" font-weight="bold" font-family="{FONT}">{title}</text>'
       + "".join(parts + labels + leg) + "</svg>")
src = OUT.with_suffix(".svg")
src.write_text(svg, encoding="utf-8")
subprocess.run([CHROME, "--headless", "--disable-gpu", f"--screenshot={OUT.with_suffix('.png')}",
                f"--window-size={W*T},{TOP+H*T+LEG}", src.as_uri()], capture_output=True, timeout=60)
print("ok", tillable)
src.unlink()

# ---------------- 灰盒用的格子数据 ----------------
CODE = {"till": "g", "path": "d", "lush": "l", "pgrass": "p", "porch": "o", "exit": "e", "shallow": "s", "water": "w", "forest": "f",
        "bush": "b", "rock": "r", "house": "H", "greenhouse": "G", "barn": "N", "shrine": "S", "fixed": "X", "prop": "P", "decor": "D", "pet": "q",
        "hidden": "h", "view": "v", "hollow": "v"}
layout = {
    "size": [W, H],
    "rows": ["".join(CODE[k] for k in row) for row in grid],
    "palette": {CODE[k]: COL[k].lstrip("#") for k in CODE},
    "doors": [{"at": [46, 16], "to": "home", "point": "进门", "text": "进家"},
              {"at": [17, 15], "to": "greenhouse", "point": "进门", "text": "旧温室（修好后能进）"}],
    "exits": [{"at": [0, 29], "size": [1, 2], "to": "shop_street", "text": "流萤商店街", "arrive": [2.5, 29.9]},
              {"at": [59, 0], "size": [2, 1], "to": "cicada_forest", "text": "蝉时雨森林", "arrive": [59.9, 2.5]},
              {"at": [95, 36], "size": [1, 2], "to": "tadokoro_ranch", "text": "田所牧场", "arrive": [93.5, 36.9]}],
    "spots": {"出门": [46.5, 18.2], "出温室": [17.5, 17.2], "出货箱": [51.0, 19.2], "邮筒": [41.5, 19.2], "水井": [38.0, 21.4],
              "宠物窝": [54.0, 20.4], "开局牧棚": [71.5, 18.6], "牧草": [71.0, 21.0], "林中老树洞": [11.0, 3.6], "崖边看海台": [69.5, 78.6]},
    "dashed": [[[39, 8, 53, 17], "7a2f25"]],
    "labels": [["主角的家", 46.5, 13.8, 9], ["旧温室", 17.5, 12.6, 8], ["（修好后能进）", 17.5, 14.4, 5], ["屋后小祠", 56, 5.4, 5],
               ["出货箱", 51, 20.8, 5], ["邮筒", 41.5, 20.8, 5], ["水井", 38, 22.6, 5], ["宠物窝位置", 54, 21.8, 5], ["柴垛", 37.5, 10.6, 5],
               ["装饰樟树", 37, 27.4, 5], ["牧棚", 71.5, 15.0, 8],
               ["牧草（开局送）", 71, 24.6, 5], ["池塘", 14, 62.2, 8], ["小池塘", 80, 52.8, 6], ["★ 林中老树洞", 11, 1.7, 5],
               ["★ 崖边看海台", 69.5, 77.8, 5], ["← 流萤商店街", 6.5, 27.8, 6], ["↑ 蝉时雨森林", 59.5, 4.0, 6], ["田所牧场 →", 89.5, 35.2, 6]]
              + [["野草地", cx, cy + 0.3, 5] for cx, cy, rx, ry in MEADOWS],
}
(ROOT / "tools" / "art" / "farm_formal" / "farm_formal_layout.json").write_text(json.dumps(layout, ensure_ascii=False, indent=1), encoding="utf-8")
print("layout json ok")

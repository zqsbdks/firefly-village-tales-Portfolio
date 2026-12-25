"""商店街灰盒方案：只用色块摆布局，不用任何美术，方便快速比较和修改。
每个方案按格子坐标写建筑、道路、水、林子、崖线；脚本检查重叠和每户门口能否走到，输出 SVG 和 PNG。
用法：python -X utf8 tools/art/graybox/make_graybox.py   输出到 reports/graybox_20261104/"""
import math, subprocess
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "reports" / "graybox_20261104"
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
T = 10  # 每格像素

# 建筑类别：屋顶颜色
KIND = {"公共": "#c0504d", "店铺": "#d08a3c", "住家": "#4f78b0", "工坊": "#8a62a0", "设施": "#7a7a7a"}


def poly(*pts):
    return list(pts)


CONCEPTS = {
    "A_十字街广场": dict(
        note="平地小镇：东西主街和南北街在中央广场交会，店铺围着广场，住家分在西北、东北两条巷子，西南是小河和公园。",
        size=(110, 80),
        forest=[
            poly((0, 0), (110, 0), (110, 9), (102, 11), (94, 8), (85, 10), (76, 7), (66, 9), (58, 6), (48, 9), (38, 7), (28, 10), (18, 8), (8, 11), (0, 9)),
            poly((0, 9), (5, 12), (3, 22), (6, 30), (2, 38), (0, 38)),
            poly((0, 52), (4, 55), (2, 64), (5, 72), (0, 80)),
            poly((0, 80), (110, 80), (110, 76), (100, 78), (92, 75), (80, 77), (70, 74), (60, 77), (50, 75), (40, 78), (30, 76), (20, 78), (10, 75), (0, 77)),
            poly((110, 9), (106, 14), (108, 24), (105, 34), (110, 40)),
            poly((110, 50), (106, 56), (108, 66), (110, 76)),
        ],
        water_lines=[([(24, 0), (24, 8), (21, 16), (22, 26), (19, 34), (20, 48), (16, 58), (13, 62)], 3), ([(10, 72), (9, 80)], 2)],
        water=[poly((4, 62), (12, 59), (18, 62), (20, 69), (13, 73), (5, 71))],
        roads=[([(0, 45), (110, 45)], 4), ([(55, 53), (55, 80)], 4), ([(66, 34), (66, 0)], 3),
               ([(28, 45), (28, 31), (6, 31)], 2), ([(66, 24), (104, 24)], 2), ([(26, 66), (100, 66)], 2),
               ([(26, 66), (21, 66)], 2), ([(89, 35), (89, 45)], 2)],
        plaza=[poly((46, 34), (64, 34), (64, 53), (46, 53))],
        yards=[poly((40, 68), (52, 68), (52, 74), (40, 74)), poly((60, 68), (74, 68), (74, 75), (60, 75))],
        cliffs=[], stairs=[],
        blocks=[("水井", 54, 42, 3, 3)],
        buildings=[
            ("村务所", 49, 24, 11, 9, "公共"), ("杂货店", 32, 34, 12, 9, "店铺"), ("花井餐馆", 71, 34, 10, 9, "店铺"),
            ("斗虫用品店", 82, 37, 6, 6, "店铺"), ("柏木家", 93, 34, 8, 7, "住家"),
            ("铁匠铺", 32, 56, 7, 7, "工坊"), ("木工房", 41, 55, 9, 8, "工坊"), ("小学校", 60, 55, 12, 9, "公共"),
            ("诊所·水泽家", 78, 56, 13, 8, "公共"), ("邮务站", 94, 57, 6, 6, "设施"), ("终点站", 3, 40, 4, 3, "设施"),
            ("藤野家", 6, 21, 9, 8, "住家"), ("高桥家", 25, 22, 7, 7, "住家"), ("青年合租屋", 34, 22, 8, 7, "住家"),
            ("片山家", 72, 15, 7, 7, "住家"), ("研究工作住处", 82, 14, 8, 8, "住家"), ("野村家", 93, 15, 7, 7, "住家"),
            ("久野家", 57, 11, 6, 6, "住家"), ("织部染织坊", 7, 47, 7, 7, "工坊"),
        ],
        labels=[("广场", 47, 51), ("公园", 6, 75), ("木料场", 41, 73), ("操场", 61, 74)],
        trees=[(10, 58), (22, 72), (24, 60), (16, 76), (46, 20), (62, 20), (101, 30), (103, 52), (30, 52), (76, 47), (36, 28), (90, 28), (45, 52), (64, 52)],
        exits=[("巴士·村外", 0, 45), ("农场", 109, 45), ("海边", 55, 79), ("神社·森林", 66, 0)],
        start=(5, 45), screen=(40, 30),
    ),
    "B_河岸两岸": dict(
        note="一条河从北往南穿过镇子：西岸是村务所、广场和店铺，广场就靠在河边；东岸是学校、诊所和住家；两座桥连通。",
        size=(110, 80),
        forest=[
            poly((0, 0), (110, 0), (110, 8), (100, 10), (90, 7), (80, 9), (72, 6), (62, 6), (50, 8), (40, 6), (30, 9), (20, 7), (10, 10), (0, 8)),
            poly((0, 8), (4, 14), (2, 24), (5, 32), (0, 36)),
            poly((0, 48), (3, 54), (2, 66), (4, 74), (0, 80)),
            poly((0, 80), (110, 80), (110, 77), (98, 79), (86, 76), (74, 78), (64, 77), (48, 79), (36, 77), (24, 79), (12, 76), (0, 78)),
            poly((110, 8), (105, 16), (107, 28), (104, 36), (110, 38)),
            poly((110, 48), (106, 56), (108, 70), (110, 77)),
        ],
        water_lines=[([(60, 0), (58, 10), (55, 20), (55, 30), (53, 40), (51, 50), (52, 60), (56, 70), (56, 80)], 5)],
        water=[],
        roads=[([(0, 42), (110, 42)], 4), ([(30, 42), (30, 18)], 3), ([(30, 24), (6, 24)], 2), ([(51, 18), (30, 18)], 2),
               ([(66, 42), (66, 10), (72, 4), (72, 0)], 3), ([(66, 24), (100, 24)], 2), ([(66, 42), (66, 68), (98, 68)], 2),
               ([(34, 44), (34, 80)], 3), ([(34, 70), (8, 70)], 2), ([(44, 62), (66, 62)], 2), ([(34, 62), (44, 62)], 2)],
        plaza=[poly((34, 29), (49, 29), (50, 36), (48, 40), (34, 40))],
        yards=[poly((8, 60), (18, 60), (18, 68), (8, 68)), poly((83, 28), (96, 28), (96, 37), (83, 37))],
        cliffs=[], stairs=[],
        blocks=[("水井", 40, 33, 3, 3)],
        buildings=[
            ("村务所", 36, 19, 11, 9, "公共"), ("杂货店", 15, 30, 12, 9, "店铺"), ("花井餐馆", 37, 50, 10, 8, "店铺"),
            ("斗虫用品店", 22, 48, 6, 6, "店铺"), ("铁匠铺", 10, 48, 7, 7, "工坊"), ("木工房", 20, 61, 9, 8, "工坊"),
            ("终点站", 3, 37, 4, 3, "设施"), ("藤野家", 6, 14, 9, 8, "住家"), ("高桥家", 18, 15, 7, 7, "住家"),
            ("织部染织坊", 46, 10, 7, 7, "工坊"),
            ("小学校", 70, 28, 12, 9, "公共"), ("诊所·水泽家", 72, 46, 13, 8, "公共"), ("邮务站", 88, 47, 6, 6, "设施"),
            ("片山家", 70, 15, 7, 7, "住家"), ("研究工作住处", 80, 14, 8, 8, "住家"), ("野村家", 91, 15, 7, 7, "住家"),
            ("柏木家", 70, 58, 8, 7, "住家"), ("青年合租屋", 82, 58, 8, 7, "住家"), ("久野家", 94, 59, 6, 6, "住家"),
        ],
        labels=[("河畔广场", 35, 39), ("木料场", 9, 67), ("操场", 84, 36), ("河滨公园", 62, 76)],
        trees=[(62, 72), (70, 74), (80, 73), (90, 74), (58, 50), (60, 34), (48, 46), (26, 22), (14, 42), (100, 44), (63, 55), (50, 25)],
        exits=[("巴士·村外", 0, 42), ("农场", 109, 42), ("海边", 34, 79), ("神社·森林", 72, 0)],
        start=(5, 42), screen=(28, 27),
    ),
    "C_坡地台阶": dict(
        note="三层台地：下层沿河是工坊、学校、诊所和果园，中层是广场、店铺和池塘公园，上层是错落的住家；路和崖线都随地形弯，石阶连通各层。",
        size=(110, 86),
        forest=[
            poly((0, 0), (110, 0), (110, 14), (105, 11), (101, 6), (96, 4), (88, 3), (80, 2.5), (74, 3), (64, 2.5), (52, 3), (44, 2),
                 (36, 3), (28, 2), (20, 3), (12, 2.5), (7, 4), (4, 8), (0, 13)),
            poly((0, 13), (4, 16), (7, 22), (6, 30), (9, 36), (7, 44), (4, 50), (5, 56), (3, 60), (0, 61)),
            poly((0, 71), (5, 72), (9, 76), (8, 80), (4, 82), (0, 82)),
            poly((110, 14), (106, 17), (104, 22), (105, 28), (102, 34), (103, 42), (105, 48), (104, 54), (106, 60), (107, 64), (110, 64)),
            poly((110, 70), (106, 71), (104, 76), (105, 80), (110, 81)),
        ],
        water_lines=[([(110, 82), (98, 83.5), (86, 82.5), (72, 84), (58, 83), (44, 84), (30, 83.5), (20, 84.5), (10, 83.5), (0, 84)], 4)],
        water=[poly((91, 31), (95, 30.5), (98, 33), (96, 36.5), (92, 36))],
        patches=[poly((26, 19), (36, 18.5), (40, 21), (33, 23), (27, 22)), poly((66, 19), (76, 18.5), (80, 21), (72, 23)),
                 poly((87, 29), (100, 28.5), (101, 40), (88, 41)), poly((33, 72), (46, 71), (48, 79), (36, 80)),
                 poly((20, 45), (32, 44.5), (36, 48), (24, 49)), poly((84, 18), (96, 17.5), (99, 22), (88, 23)),
                 poly((88, 59), (101, 58), (103, 65), (90, 65.5)), poly((6, 26), (14, 25.5), (17, 30), (10, 33)), poly((52, 8), (56, 7), (56, 13), (52, 13)),
                 poly((60, 4), (65, 4), (65, 13), (61, 13))],
        gardens=[poly((24, 6), (29, 6), (29, 12), (24, 12)), poly((9, 45), (18, 45), (18, 49), (9, 49)), poly((86, 6), (90, 6), (90, 12), (86, 12)),
                 poly((20, 73), (25, 73), (25, 77), (20, 77)), poly((74, 46), (82, 46), (82, 49), (74, 49))],
        roads=[([(14, 17), (26, 16), (40, 17), (52, 16.5), (58, 16)], 2), ([(58, 16), (68, 16), (80, 17), (94, 16.5)], 2),
               ([(60, 39), (63.5, 34), (63.5, 29), (63.5, 22), (61, 19), (58, 15), (58, 0)], 3),
               ([(22.5, 16.5), (22.5, 28), (21, 33), (20, 42)], 3),
               ([(8, 42), (20, 42), (30, 41.5), (40, 42)], 2), ([(62, 44), (72, 44.5), (84, 44), (96, 43)], 2),
               ([(46.5, 48), (46.5, 57), (44, 63), (44, 67)], 3), ([(88.5, 44), (88.5, 57), (88, 67)], 3),
               ([(0, 67), (12, 66.5), (26, 67.5), (44, 66), (60, 67.5), (76, 66.5), (88, 66), (100, 67.5), (110, 67)], 3),
               ([(26, 67), (28, 74), (30, 80), (30, 86)], 3)],
        plaza=[poly((39, 38), (46, 37), (56, 37), (61, 38), (63, 43), (60, 48), (50, 49), (41, 47))],
        yards=[poly((13, 13), (24, 13), (24, 15), (13, 15)), poly((31, 56), (39, 56), (39, 64), (31, 64)),
               poly((50, 71), (64, 71), (64, 78), (50, 78)), poly((64, 39), (77, 39), (77, 42), (64, 42)),
               poly((79, 39), (88, 39), (88, 42), (79, 42)), poly((8, 64), (20, 64), (20, 66), (8, 66)),
               poly((84, 79), (98, 79), (98, 80), (84, 80))],
        fences=[[(23.5, 5.5), (29.5, 5.5), (29.5, 12.5), (26.5, 12.5)], [(24.5, 12.5), (23.5, 12.5), (23.5, 5.5)],
                [(31.5, 55.5), (39.5, 55.5), (39.5, 64.5), (36.5, 64.5)], [(33.5, 64.5), (31.5, 64.5)],
                [(49.5, 70.5), (54.5, 70.5)], [(58.5, 70.5), (64.5, 70.5), (64.5, 78.5), (49.5, 78.5), (49.5, 70.5)],
                [(8.5, 44.5), (12.5, 44.5)], [(15.5, 44.5), (18.5, 44.5), (18.5, 49.5), (8.5, 49.5), (8.5, 44.5)],
                [(76.5, 70.5), (83.5, 70.5), (83.5, 79.5), (64.5, 79.5)], [(64.5, 70.5), (72.5, 70.5)]],
        hedges=[[(8.5, 22.5), (18.5, 22.5)], [(27.5, 23.5), (36.5, 23.5)], [(41.5, 22.5), (52.5, 22.5)], [(76.5, 22.5), (82.5, 22.5)],
                [(86.5, 22.5), (94.5, 22.5)], [(50.5, 49.5), (54.5, 49.5)], [(66.5, 50.5), (70.5, 50.5)], [(80.5, 49.5), (84.5, 49.5)],
                [(91.5, 49.5), (99.5, 49.5)]],
        cliffs=[[(6, 25), (12, 24), (20.4, 25.5)], [(24.6, 26), (34, 27.5), (44, 26), (54, 25), (61.4, 25.5)],
                [(65.6, 25), (74, 24), (84, 26), (94, 25), (103, 26)],
                [(5, 52), (18, 51), (30, 53), (40, 52), (44.4, 52.5)], [(48.6, 52.5), (58, 51.5), (70, 53), (80, 52), (86.4, 52.5)],
                [(90.6, 52.5), (100, 51.5), (104, 53)]],
        stairs=[(21, 24, 3, 3), (62, 24, 3, 3), (45, 51, 3, 3), (87, 51, 3, 3)],
        blocks=[("水井", 49, 41, 3, 3)],
        props=[("告示板", 57, 38, 2, 1), ("长椅", 41, 44, 2, 1), ("长椅", 57, 46, 2, 1), ("长椅", 92, 38, 2, 1), ("长椅", 30, 21, 2, 1),
               ("长椅", 70, 21, 2, 1), ("路灯", 38, 42, 1, 1), ("路灯", 60, 46, 1, 1), ("邮筒", 18, 39, 1, 1), ("站牌", 6, 64, 1, 1),
               ("铁砧", 18, 62, 1, 1), ("水桶", 18, 60, 1, 1), ("原木堆", 32, 57, 3, 2), ("原木堆", 35, 61, 3, 2), ("木箱", 37, 57, 1, 1),
               ("秋千", 52, 73, 3, 1), ("滑梯", 58, 74, 2, 2), ("斗虫台", 85, 40, 2, 2), ("桌", 67, 40, 1, 1), ("桌", 74, 40, 1, 1),
               ("晾布架", 94, 76, 3, 1), ("码头", 40, 81, 2, 3), ("虫箱", 84, 13, 1, 1),
               ("花坛", 15, 14, 2, 1), ("花坛", 44, 14, 2, 1), ("花坛", 66, 14, 2, 1), ("芦苇", 60, 81, 2, 1), ("芦苇", 76, 81, 2, 1),
               ("芦苇", 16, 81, 2, 1), ("花坛", 38, 45, 2, 1), ("花坛", 62, 41, 1, 2)],
        buildings=[
            ("藤野家", 12, 5, 9, 8, "住家"), ("高桥家", 32, 6, 7, 7, "住家"), ("青年合租屋", 43, 7, 8, 7, "住家"),
            ("片山家", 66, 6, 7, 7, "住家"), ("研究工作住处", 77, 5, 8, 8, "住家"), ("久野家", 91, 8, 6, 6, "住家"),
            ("村务所", 45, 28, 11, 9, "公共"), ("杂货店", 24, 31, 12, 9, "店铺"), ("邮务站", 12, 34, 6, 6, "设施"),
            ("花井餐馆", 66, 30, 10, 9, "店铺"), ("斗虫用品店", 80, 33, 6, 6, "店铺"),
            ("铁匠铺", 10, 57, 7, 7, "工坊"), ("木工房", 22, 56, 9, 8, "工坊"), ("小学校", 51, 55, 12, 9, "公共"),
            ("诊所·水泽家", 69, 56, 13, 8, "公共"), ("柏木家", 92, 57, 8, 7, "住家"), ("终点站", 2, 62, 4, 3, "设施"),
            ("野村家", 12, 72, 7, 6, "住家"), ("织部染织坊", 86, 73, 7, 6, "工坊"),
        ],
        labels=[("广场", 42, 46), ("菜园", 10, 48), ("木料场", 32, 64), ("操场", 51, 77), ("池塘公园", 88, 41), ("果园", 67, 79), ("香草园", 74, 51),
                ("河滩空地", 35, 76), ("上层", 9, 20), ("中层", 10, 30), ("下层", 7, 70)],
        trees=[(28, 20), (38, 21), (50, 21), (53, 20), (74, 21), (84, 21), (96, 20), (99, 22),
               (42, 39), (89, 38), (99, 38), (93, 29), (24, 48), (30, 49), (36, 48), (56, 50), (64, 48), (72, 49), (86, 47), (96, 48), (100, 46),
               (68, 73), (72, 73), (76, 73), (80, 73), (68, 77), (72, 77), (76, 77), (80, 77),
               (36, 79), (42, 78), (47, 80), (10, 69), (102, 72), (65, 58), (84, 60), (40, 58),
               (41, 11), (53, 11), (63, 10), (74, 12), (100, 12), (11, 31), (40, 31), (58, 31), (86, 58), (14, 80), (24, 79)],
        exits=[("巴士·村外", 0, 67), ("农场", 109, 67), ("海边", 30, 85), ("神社·森林", 58, 0)],
        water_to_bottom=True,
        start=(3, 67), screen=(34, 30),
    ),
}


def inside(px, py, pts):
    c = False
    j = len(pts) - 1
    for i in range(len(pts)):
        xi, yi = pts[i]
        xj, yj = pts[j]
        if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
            c = not c
        j = i
    return c


def seg_dist(px, py, a, b):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    L = dx * dx + dy * dy
    t = 0 if L == 0 else max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / L))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


def on_line(px, py, pts, w):
    return any(seg_dist(px, py, pts[i], pts[i + 1]) <= w / 2 for i in range(len(pts) - 1))


def build_grid(c):
    """地面逐格类型。后画的覆盖先画的：草→深草斑→林→水→菜地→院子→路→广场→崖→栅栏→摆设。"""
    W, H = c["size"]
    g = [["grass"] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            cx, cy = x + .5, y + .5
            if any(inside(cx, cy, p) for p in c.get("patches", [])):
                g[y][x] = "dark"
            if any(inside(cx, cy, p) for p in c["forest"]):
                g[y][x] = "forest"
            if any(inside(cx, cy, p) for p in c["water"]) or any(on_line(cx, cy, l, w) for l, w in c["water_lines"]):
                g[y][x] = "water"
            if any(inside(cx, cy, p) for p in c.get("gardens", [])):
                g[y][x] = "garden"
            if any(inside(cx, cy, p) for p in c["yards"]):
                g[y][x] = "yard"
            if any(on_line(cx, cy, l, w) for l, w in c["roads"]):
                g[y][x] = "bridge" if g[y][x] == "water" else "road"
            if any(inside(cx, cy, p) for p in c["plaza"]):
                g[y][x] = "plaza"
            if any(on_line(cx, cy, l, 2) for l in c["cliffs"]):
                g[y][x] = "cliff"
            if any(on_line(cx, cy, l, 1) for l in c.get("fences", [])):
                g[y][x] = "fence"
            if any(on_line(cx, cy, l, 1) for l in c.get("hedges", [])):
                g[y][x] = "hedge"
    # 河流出图外：底边几行里，河道以下直到图边都算水（路过河处算桥）。
    if c.get("water_to_bottom"):
        for x in range(W):
            top = next((y for y in range(H - 8, H) if g[y][x] in ("water", "bridge")), None)
            if top is not None:
                for y in range(top, H):
                    if g[y][x] in ("road", "bridge"):
                        g[y][x] = "bridge"
                    elif g[y][x] not in ("block",):
                        g[y][x] = "water"
    for n, x, y, w, h in c["blocks"] + c.get("props", []):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                # 码头伸进水里，能走上去：水上那几格当桥（下面还是水），搭在岸上的格子保持原样。
                if n == "码头":
                    if g[yy][xx] == "water":
                        g[yy][xx] = "bridge"
                elif n == "芦苇" and g[yy][xx] == "water":
                    pass  # 芦苇立在岸边浅水里，下面还是水（不在河岸上鼓出一块陆地）
                else:
                    g[yy][xx] = "block"
    return g


def add_door_paths(c, g):
    """每户门前格若不挨着路、广场或院子，就沿草地找最短的一条 1 格宽小路接过去。"""
    W, H = c["size"]
    occ = set()
    for _, x, y, w, h, _k in c["buildings"]:
        occ |= {(xx, yy) for yy in range(y, y + h) for xx in range(x, x + w)}
    goal = ("road", "plaza", "yard", "bridge")
    for n, x, y, w, h, _k in c["buildings"]:
        s = (x + w // 2, y + h)
        if not (0 <= s[1] < H) or g[s[1]][s[0]] in goal:
            continue
        prev = {s: None}
        q = deque([s])
        end = None
        while q and end is None:
            cx, cy = q.popleft()
            for dx, dy in ((0, 1), (1, 0), (-1, 0), (0, -1)):
                nx, ny = cx + dx, cy + dy
                if not (0 <= nx < W and 0 <= ny < H) or (nx, ny) in prev or (nx, ny) in occ:
                    continue
                t = g[ny][nx]
                if t in goal:
                    end = (cx, cy); break
                if t in ("grass", "dark"):
                    prev[(nx, ny)] = (cx, cy); q.append((nx, ny))
        p = end
        path = []
        while p is not None and len(prev) < 4000:
            g[p[1]][p[0]] = "road"
            path.append([p[0] + .5, p[1] + .5])
            p = prev[p]
        if path:
            c.setdefault("_door_paths", []).append(path)


def empty_grass(c, g):
    """每个 30×17 屏幕窗口里空草地（纯草地，深草斑算地面变化不计；扣掉房子、摆设、树冠）的占比；只统计林和水不到一半的窗口。"""
    W, H = c["size"]
    cover = set()
    for _, x, y, w, h, _k in c["buildings"]:
        cover |= {(xx, yy) for yy in range(y, y + h) for xx in range(x, x + w)}
    for tx, ty in c["trees"]:
        cover |= {(int(tx) + dx, int(ty) + dy) for dx in (-1, 0, 1) for dy in (-3, -2, -1, 0)}
    res = []
    for wy in range(0, H - 16, 4):
        for wx in range(0, W - 29, 5):
            cells = [(x, y) for y in range(wy, wy + 17) for x in range(wx, wx + 30)]
            wild = sum(1 for x, y in cells if g[y][x] in ("forest", "water"))
            if wild > len(cells) / 2:
                continue
            grass = sum(1 for x, y in cells if g[y][x] == "grass" and (x, y) not in cover)
            res.append((grass / len(cells), wx, wy))
    res.sort(reverse=True)
    return res


def check(name, c, g):
    W, H = c["size"]
    msgs = []
    occ = {}
    for b in c["buildings"]:
        n, x, y, w, h, _ = b
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                if not (0 <= xx < W and 0 <= yy < H):
                    msgs.append(f"{n} 超出地图"); break
                t = g[yy][xx]
                if t in ("road", "water", "bridge", "plaza", "cliff", "block") and (n, t) not in occ:
                    occ[(n, t)] = 1; msgs.append(f"{n} 压在{t}上 ({xx},{yy})")
                if t.startswith("bld:"):
                    msgs.append(f"{n} 和 {t[4:]} 重叠"); break
                g[yy][xx] = "bld:" + n
    for tx, ty in c["trees"]:
        t = g[int(ty)][int(tx)]
        if t not in ("grass", "dark", "plaza"):  # 广场里允许种地标树
            msgs.append(f"树 ({tx},{ty}) 树干压在{t}上")
        g[int(ty)][int(tx)] = "block"
    walk = lambda t: t in ("grass", "dark", "garden", "road", "plaza", "yard", "bridge")
    sx, sy = c["start"]
    seen = {(sx, sy)}
    q = deque([(sx, sy)])
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in seen and walk(g[ny][nx]):
                seen.add((nx, ny)); q.append((nx, ny))
    for n, x, y, w, h, _ in c["buildings"]:
        door = (x + w // 2, y + h)
        if door not in seen:
            msgs.append(f"{n} 门口 {door} 走不到")
    for n, x, y in c["exits"]:
        if (x, y) not in seen:
            msgs.append(f"出口 {n} 走不到")
    walkable = sum(1 for y in range(H) for x in range(W) if walk(g[y][x]))
    return msgs, len(seen), walkable


COL = {"grass": "#93c06c", "forest": "#2f5a33", "water": "#4a8fc6", "road": "#c9a66b", "bridge": "#9a6b3c",
       "plaza": "#b9b5ab", "yard": "#d8c08e", "cliff": "#5e4330", "block": "#6d6d6d",
       "dark": "#80b05c", "garden": "#8a6440", "fence": "#a0703a", "hedge": "#3f6b35"}


def svg(name, c, g):
    W, H = c["size"]
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W*T}" height="{H*T+60}" font-family="Microsoft YaHei">',
         f'<rect width="{W*T}" height="{H*T+60}" fill="#1e1e1e"/>']
    for y in range(H):
        x = 0
        while x < W:
            t = g[y][x] if not g[y][x].startswith("bld:") else "grass"
            x2 = x
            while x2 + 1 < W and (g[y][x2 + 1] if not g[y][x2 + 1].startswith("bld:") else "grass") == t:
                x2 += 1
            o.append(f'<rect x="{x*T}" y="{y*T}" width="{(x2-x+1)*T}" height="{T}" fill="{COL[t]}"/>')
            x = x2 + 1
    for x, y, w, h in c["stairs"]:
        o.append(f'<rect x="{x*T}" y="{y*T}" width="{w*T}" height="{h*T}" fill="#a89a86" stroke="#5e4330"/>')
        for i in range(1, h * 2):
            o.append(f'<line x1="{x*T}" y1="{y*T+i*T/2}" x2="{(x+w)*T}" y2="{y*T+i*T/2}" stroke="#7d6a55" stroke-width="1"/>')
    for x in range(0, W + 1, 10):
        o.append(f'<line x1="{x*T}" y1="0" x2="{x*T}" y2="{H*T}" stroke="#000" stroke-opacity=".08"/>')
    for y in range(0, H + 1, 10):
        o.append(f'<line x1="0" y1="{y*T}" x2="{W*T}" y2="{y*T}" stroke="#000" stroke-opacity=".08"/>')
    for x, y in c["trees"]:
        o.append(f'<circle cx="{x*T}" cy="{y*T}" r="{1.6*T}" fill="#3d7a3c" stroke="#24502a"/>')
    for n, x, y, w, h in c["blocks"] + c.get("props", []):
        o.append(f'<rect x="{x*T+1}" y="{y*T+1}" width="{w*T-2}" height="{h*T-2}" fill="#6d6d6d" stroke="#333"/>')
        o.append(f'<text x="{(x+w/2)*T}" y="{y*T-2}" font-size="8" text-anchor="middle" fill="#fff" stroke="#000" stroke-width="2" paint-order="stroke">{n}</text>')
    for n, x, y, w, h, k in c["buildings"]:
        roof = max(2, round(h * 0.45))
        o.append(f'<rect x="{x*T}" y="{y*T}" width="{w*T}" height="{h*T}" fill="#e8e0cf" stroke="#222" stroke-width="1.5"/>')
        o.append(f'<rect x="{x*T}" y="{y*T}" width="{w*T}" height="{roof*T}" fill="{KIND[k]}" stroke="#222" stroke-width="1.5"/>')
        dx = x + w // 2
        o.append(f'<rect x="{dx*T+1}" y="{(y+h-1)*T+2}" width="{T-2}" height="{T-2}" fill="#3b2a1a"/>')
        fs = 11 if w >= 7 else 9
        o.append(f'<text x="{(x+w/2)*T}" y="{(y+roof+(h-roof)/2)*T+4}" font-size="{fs}" text-anchor="middle" fill="#111">{n}</text>')
    for n, x, y in c["labels"]:
        o.append(f'<text x="{x*T}" y="{y*T}" font-size="12" fill="#fff" stroke="#000" stroke-width="2.5" paint-order="stroke">{n}</text>')
    for n, x, y in c["exits"]:
        anchor = "start" if x < 5 else "end" if x > c["size"][0] - 5 else "middle"
        ty = y * T + (14 if y < 3 else -6 if y > c["size"][1] - 3 else 4)
        o.append(f'<text x="{x*T}" y="{ty}" font-size="12" font-weight="bold" text-anchor="{anchor}" fill="#ffe680" stroke="#000" stroke-width="3" paint-order="stroke">→{n}</text>')
    sx, sy = c["screen"]
    o.append(f'<rect x="{sx*T}" y="{sy*T}" width="{30*T}" height="{17*T}" fill="none" stroke="#fff" stroke-width="2" stroke-dasharray="8 5"/>')
    o.append(f'<text x="{sx*T+4}" y="{sy*T+14}" font-size="11" fill="#fff" stroke="#000" stroke-width="2.5" paint-order="stroke">一屏 30×17 格（1080p）</text>')
    o.append(f'<rect x="{(sx+28)*T}" y="{(sy+14)*T}" width="{T}" height="{2*T}" fill="#ff3b3b"/>')
    o.append(f'<text x="10" y="{H*T+22}" font-size="15" font-weight="bold" fill="#fff">{name.replace("_", " ")}（{W}×{H} 格）</text>')
    o.append(f'<text x="10" y="{H*T+46}" font-size="12" fill="#ddd">{c["note"]}　红块＝人物 1×2 格</text>')
    legend = [("公共", KIND["公共"]), ("店铺", KIND["店铺"]), ("住家", KIND["住家"]), ("工坊", KIND["工坊"]), ("设施", KIND["设施"])]
    lx = W * T - 330
    for i, (n, col) in enumerate(legend):
        o.append(f'<rect x="{lx+i*64}" y="{H*T+10}" width="14" height="14" fill="{col}"/><text x="{lx+i*64+18}" y="{H*T+22}" font-size="12" fill="#fff">{n}</text>')
    o.append("</svg>")
    return "\n".join(o)


CHAR = {"grass": ".", "forest": "F", "water": "~", "road": "r", "bridge": "b", "plaza": "p", "yard": "y", "cliff": "C", "block": "#",
        "dark": "d", "garden": "g", "fence": "f", "hedge": "h"}


def export_json(name, c, g):
    """给游戏内可走灰盒用：逐格地面字符 + 建筑、树、石阶、标注、出口。"""
    import json
    rows = ["".join(CHAR.get(t, ".") for t in row) for row in g]
    data = dict(name=name, note=c["note"], size=list(c["size"]), rows=rows,
                buildings=[dict(name=n, x=x, y=y, w=w, h=h, kind=k, color=KIND[k]) for n, x, y, w, h, k in c["buildings"]],
                trees=[list(p) for p in c["trees"]], stairs=[list(s) for s in c["stairs"]],
                props=[dict(name=n, x=x, y=y, w=w, h=h) for n, x, y, w, h in c["blocks"] + c.get("props", [])],
                labels=[dict(name=n, x=x, y=y) for n, x, y in c["labels"]],
                exits=[dict(name=n, x=x, y=y) for n, x, y in c["exits"]], start=list(c["start"]),
                # 原始几何（格坐标），美术版按曲线画地面，不用逐格字符，免得斜路出锯齿。
                geo=dict(roads=[[l, w] for l, w in c["roads"]], plaza=c["plaza"], yards=c["yards"], gardens=c.get("gardens", []),
                         patches=c.get("patches", []), forest=c["forest"], water=c["water"], water_lines=[[l, w] for l, w in c["water_lines"]],
                         cliffs=c["cliffs"], hedges=c.get("hedges", []), fences=c.get("fences", []), door_paths=c.get("_door_paths", [])))
    key = "graybox_" + name[0].lower() + ".json"
    (Path(__file__).parent / key).write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, c in CONCEPTS.items():
        g = build_grid(c)
        add_door_paths(c, g)
        msgs, reach, walkable = check(name, c, [row[:] for row in g])
        eg = empty_grass(c, g)
        avg = sum(r[0] for r in eg) / max(1, len(eg))
        print(f"== {name}: 可走 {walkable} 格，从终点站能到 {reach} 格；每屏空草地平均 {avg:.0%}，最空 "
              + "、".join(f"{r[0]:.0%}@({r[1]},{r[2]})" for r in eg[:4]))
        for m in msgs:
            print("  ", m)
        export_json(name, c, g)
        src = OUT / f"{name}.svg"
        src.write_text(svg(name, c, g), encoding="utf-8")
        W, H = c["size"]
        subprocess.run([CHROME, "--headless", "--disable-gpu", f"--screenshot={OUT / (name + '.png')}",
                        f"--window-size={W*T},{H*T+60}", src.as_uri()], capture_output=True, timeout=60)


if __name__ == "__main__":
    main()

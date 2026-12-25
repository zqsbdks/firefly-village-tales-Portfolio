# 两社（清源神社与惊蛰宫合成一张图）的布局示意图：格子坐标，每格 8 像素；只示意，不是美术。
import subprocess
from pathlib import Path

OUT = Path(__file__).with_name("two_shrines_20261105")
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
T = 8
W, H = 144, 104
TOP = 56  # 标题栏
LEG = 190  # 图例

C = {"forest": "#4f7a46", "grass": "#a9cf7c", "dirt": "#dcbb7a", "stone": "#cdc6b8", "water": "#6aa8d8",
     "cliff": "#8a6a4a", "shrine": "#c4584a", "ruin": "#9c9a94", "house": "#6a8ab0", "fest": "#efe0b0",
     "torii": "#d23b2a", "line": "#3a3a3a", "deep": "#2f5a36"}

parts = []
labels = []


def rect(x, y, w, h, fill, stroke="none", sw=1, dash=None, op=1.0, rx=0):
    d = f' stroke-dasharray="{dash}"' if dash else ""
    parts.append(f'<rect x="{x*T}" y="{y*T+TOP}" width="{w*T}" height="{h*T}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" opacity="{op}" rx="{rx}"{d}/>')


def poly(pts, fill, stroke="none", sw=1, op=1.0):
    s = " ".join(f"{x*T},{y*T+TOP}" for x, y in pts)
    parts.append(f'<polygon points="{s}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" opacity="{op}"/>')


def line(pts, color, width, dash=None, op=1.0):
    s = " ".join(f"{x*T},{y*T+TOP}" for x, y in pts)
    d = f' stroke-dasharray="{dash}"' if dash else ""
    parts.append(f'<polyline points="{s}" fill="none" stroke="{color}" stroke-width="{width*T}" stroke-linejoin="round" stroke-linecap="round" opacity="{op}"{d}/>')


def text(x, y, s, size=13, color="#1e1e1e", anchor="middle", weight="normal", bg=False):
    if bg:
        w = len(s) * size * 0.98 + 8
        labels.append(f'<rect x="{x*T - (w/2 if anchor=="middle" else 4)}" y="{y*T+TOP-size}" width="{w}" height="{size+6}" fill="#ffffffcc" rx="3"/>')
    labels.append(f'<text x="{x*T}" y="{y*T+TOP}" font-size="{size}" fill="{color}" text-anchor="{anchor}" font-weight="{weight}" font-family="Microsoft YaHei, sans-serif">{s}</text>')


def building(x, y, w, h, name, kind, size=12):
    if kind == "ruin":
        rect(x, y, w, h, C["ruin"], C["line"], 1.2, "4,3")
    else:
        rect(x, y, w, h, C[kind], C["line"], 1.2)
    text(x + w / 2, y + h / 2 + 0.6, name, size, "#ffffff" if kind != "ruin" else "#222222", weight="bold")


# 底：草地
rect(0, 0, W, H, C["grass"])
# 四周林子（有起伏），留出南边两个出口、西边峡谷
poly([(0, 0), (W, 0), (W, 7), (130, 9), (118, 6), (100, 6), (86, 8), (74, 5), (60, 9), (44, 7), (28, 10), (12, 8), (0, 9)], C["forest"])
poly([(W, 0), (W, H), (137, H), (139, 88), (136, 72), (140, 58), (137, 40), (140, 24), (138, 10)], C["forest"])
poly([(0, H), (32, H), (32, 98), (24, 96), (14, 99), (0, 97)], C["forest"])
poly([(44, H), (60, H), (60, 99), (52, 96), (44, 98)], C["forest"])
poly([(70, H), (103, H), (103, 97), (92, 99), (80, 95), (70, 98)], C["forest"])
poly([(114, H), (137, H), (137, 96), (126, 98), (114, 95)], C["forest"])
# 神社和庙之间的林子（侧院小路从中间穿过）
poly([(68, 52), (70, 46), (75, 44), (78, 48), (80, 58), (86, 62), (98, 62), (102, 66), (100, 80), (90, 86), (78, 84), (70, 76), (66, 64)], C["forest"])
poly([(70, 12), (76, 14), (77, 34), (74, 37), (70, 35), (69, 22)], C["forest"])
# 西边峡谷（对面是青叶峡）
poly([(0, 9), (9, 11), (11, 24), (9, 40), (11, 56), (8, 74), (10, 86), (0, 88)], C["cliff"])
poly([(0, 14), (4, 15), (5, 30), (4, 46), (5, 62), (3, 80), (0, 82)], C["water"])
line([(1, 38), (11, 38)], "#7a5230", 2.2, "6,5")
text(5, 66, "峡谷", 13, "#ffffff", weight="bold")
text(12.5, 35.5, "断桥：玩家收集材料修好后", 11, anchor="start", bg=True)
text(12.5, 37.6, "通 ← 青叶峡（后期）", 11, anchor="start", bg=True)

# ---------------- 清源神社（西南低处） ----------------
# 神社台地（崖下来到参道）
rect(12, 12, 56, 40, "#b9da8c")
rect(12, 52, 56, 3, C["cliff"])
rect(35, 52, 6, 3, C["stone"], C["line"], 1)
text(50, 54.4, "崖和石阶", 11)
# 泉眼和泉川
poly([(51, 18), (60, 16), (65, 19), (64, 27), (57, 30), (51, 27)], C["water"], "#3a6f9a", 1.2)
text(58, 23.5, "泉眼", 13, "#ffffff", weight="bold")
text(58, 26, "泉川源头", 11, "#ffffff")
line([(62, 29), (64, 38), (66, 50), (65, 58), (63, 70), (65, 84), (64, H)], C["water"], 2.4)
text(68.5, 92, "泉川流下山 → 村子", 11, anchor="start", bg=True)
# 参道（石板）和鸟居
rect(36, 55, 4, 49, C["stone"])
for y in range(60, 92, 4):
    rect(34, y, 1, 1, "#7b7468")
    rect(41, y, 1, 1, "#7b7468")
rect(33, 91, 10, 1.2, C["torii"])
text(46, 92.5, "一之鸟居", 11, anchor="start", bg=True)
rect(33, 57.5, 10, 1.2, C["torii"])
text(46, 59, "二之鸟居", 11, anchor="start", bg=True)
rect(36, 31, 4, 21, C["stone"])
# 节日摊位地（平时空地）
rect(20, 64, 13, 24, C["fest"], "#b8995a", 1, "5,4")
rect(43, 64, 18, 24, C["fest"], "#b8995a", 1, "5,4")
text(26.5, 74, "节日摊位地", 12, weight="bold")
text(26.5, 76.4, "（平时空地）", 11)
text(52, 74, "节日摊位地", 12, weight="bold")
text(52, 76.4, "（平时空地）", 11)
# 神社建筑
building(31, 19, 12, 10, "本殿", "shrine", 13)
building(30, 33, 15, 8, "拜殿", "shrine", 13)
building(46, 40, 8, 6, "神乐殿", "shrine", 12)
text(50, 47.8, "节日舞台", 10)
building(18, 40, 8, 6, "社务所", "shrine", 12)
building(42, 47, 4, 3, "手水", "shrine", 10)
building(14, 20, 10, 8, "朝仓家", "house", 12)
text(19, 30, "宫司一家 3 人", 10)
parts.append(f'<circle cx="{48*T}" cy="{31*T+TOP}" r="{2.6*T}" fill="{C["deep"]}" stroke="{C["line"]}"/>')
text(48, 31.7, "神木", 11, "#ffffff")
rect(54, 33, 13, 17, "#cfe7a6", "#5a8a3a", 1.2, "5,4")
text(60.5, 40, "花火", 12, weight="bold")
text(60.5, 42.4, "观赏草坪", 12, weight="bold")
text(60.5, 44.8, "（神社这边）", 10)

# ---------------- 侧院小路 ----------------
line([(66, 40), (72, 41), (78, 39), (84, 41)], C["dirt"], 2.6)
text(73, 34.5, "侧院小路：两社连通", 12, weight="bold", bg=True)
text(73, 37, "（节日两边的人来回走）", 11, bg=True)

# ---------------- 惊蛰宫（东北高处，档案 64×48 庙域） ----------------
rect(78, 10, 64, 48, "#c6d6a0", "#5b5b5b", 1.6, "8,5")
text(110, 12.6, "惊蛰宫院落 64×48（档案；开局只有神官住处能用，其余是倒塌的废墟）", 11, bg=True)
building(98, 15, 18, 11, "④本殿", "ruin", 13)
building(100, 27, 15, 8, "③拜殿", "ruin", 13)
building(99, 36, 18, 4, "⑩石灯笼列", "ruin", 11)
building(105, 41, 6, 10, "②参道", "ruin", 11)
text(108, 52.4, "断阶", 10)
building(102, 51, 12, 7, "①山门", "ruin", 13)
building(88, 16, 5, 19, "⑤", "ruin", 12)
text(90.5, 37.3, "西回廊", 10)
building(122, 16, 5, 18, "⑥", "ruin", 12)
text(124.5, 36.3, "东回廊", 10)
building(129, 20, 9, 9, "⑦钟楼", "ruin", 12)
building(79, 18, 8, 7, "⑧宝物殿", "ruin", 11)
text(83, 27, "石钥匙", 10)
building(119, 41, 12, 7, "⑨庭院", "ruin", 12)
text(125, 50, "修好后：斗虫大会", 10)
text(125, 51.8, "主赛场", 10)
building(122, 2, 7, 6, "⑪后山小祠", "ruin", 10)
building(80, 44, 9, 7, "神官住处", "house", 12)
text(84.5, 53, "久世祖孙 2 人", 10)
rect(93, 41, 5, 4, "#5a4636", C["line"], 1)
text(95.5, 47.2, "祭坛", 10)
text(95.5, 49, "试炼之窟入口", 10)
# 山门下山到蝉时雨森林
line([(108, 58), (109, 70), (106, 84), (108, H)], C["dirt"], 3)
# 惊蛰宫这边的看烟花草坪：山门外东坡（用户 2026-11-05：庙修好后两边都有人看烟花）
line([(109, 70), (114, 70)], C["dirt"], 2)
rect(113, 63, 20, 15, "#cfe7a6", "#5a8a3a", 1.2, "5,4")
text(123, 68.4, "花火观赏草坪", 12, weight="bold")
text(123, 70.8, "（惊蛰宫这边）", 10)
text(123, 74.4, "庙修好后，这边也有人看烟花", 10)
# 泉水往东的小溪：从泉川分出来，沿林边、从山门前小桥下流过，出东边流到天镜湖（用户 2026-11-05）
line([(65.5, 56), (70, 60), (78, 62.5), (88, 64), (98, 63), (104, 61), (114, 59.8), (124, 59.6), (134, 60.2), (W, 61)], C["water"], 1.6)
rect(106.2, 59.2, 4.4, 3.4, "#a8763e", "#5a3b1c", 1.2)
text(88, 66.8, "泉水往东流到天镜湖 →", 10, bg=True)

# ---------------- 山脚：两条下山路连通（用户 2026-11-05：中间有河也要能走过去） ----------------
line([(40, 93.5), (52, 94.5), (61, 93.5)], C["dirt"], 2.2)
line([(67, 93.5), (80, 94.5), (96, 93), (107, 91)], C["dirt"], 2.2)
rect(60.5, 92, 7, 3, "#a8763e", "#5a3b1c", 1.2)
for k in range(7):
    rect(60.8 + k, 92.2, 0.25, 2.6, "#5a3b1c")
text(76, 90, "山脚小路和木桥：两条下山路在这里连通", 12, weight="bold", bg=True)

# ---------------- 出口 ----------------
text(38, 101.6, "↓ 风铃巷（村子）", 13, weight="bold", bg=True)
text(108.5, 101.6, "↓ 蝉时雨森林", 13, weight="bold", bg=True)

body = "\n".join(parts + labels)
title = "御岳（清源神社与惊蛰宫合在一张图）布局示意 · 144×104 格（约 1.5 万格，和星露谷鹈鹕镇 130×110 差不多）"
leg_y = TOP + H * T + 14
legend = [("草地", C["grass"]), ("林子（挡路）", C["forest"]), ("石板参道", C["stone"]), ("泥路", C["dirt"]), ("水", C["water"]),
          ("崖", C["cliff"]), ("神社建筑", C["shrine"]), ("惊蛰宫废墟（虚线框，修好一处换一处）", C["ruin"]), ("住家", C["house"]), ("节日用地", C["fest"])]
leg = []
for i, (name, col) in enumerate(legend):
    cx = 16 + (i % 4) * 285
    cy = leg_y + (i // 4) * 26
    leg.append(f'<rect x="{cx}" y="{cy}" width="18" height="14" fill="{col}" stroke="#444"/>'
               f'<text x="{cx+26}" y="{cy+12}" font-size="13" font-family="Microsoft YaHei, sans-serif">{name}</text>')
notes = ["① 西南低处是清源神社，东北高处林子里是惊蛰宫；中间一条侧院小路相连，节日两边一起用，不用换图。",
         "② 南边两个出口：鸟居下山到风铃巷，古庙山门下山到蝉时雨森林；两条下山路在山脚有木桥连通；西边峡谷断桥修好后通青叶峡。",
         "③ 两边各有一块看烟花的草坪：神社这边一直能用；惊蛰宫山门外东坡那块，庙修好后也有人来看。",
         "④ 泉眼的水分两路：往南是泉川，流下山到村子；往东一条小溪沿林边、从山门前小桥下流过，出东边流到天镜湖。"]
for i, n in enumerate(notes):
    leg.append(f'<text x="16" y="{leg_y + 3*26 + 6 + i*20}" font-size="13" font-family="Microsoft YaHei, sans-serif">{n}</text>')
svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W*T}" height="{TOP + H*T + LEG}" viewBox="0 0 {W*T} {TOP + H*T + LEG}">'
       f'<rect width="100%" height="100%" fill="#ffffff"/>'
       f'<text x="16" y="34" font-size="18" font-weight="bold" font-family="Microsoft YaHei, sans-serif">{title}</text>'
       f'{body}{"".join(leg)}</svg>')
src = OUT.with_suffix(".svg")
src.write_text(svg, encoding="utf-8")
subprocess.run([CHROME, "--headless", "--disable-gpu", f"--screenshot={OUT.with_suffix('.png')}",
                f"--window-size={W*T},{TOP + H*T + LEG}", src.as_uri()], capture_output=True, timeout=60)
print("ok", OUT.with_suffix(".png"))

# 春巡回马戏团的节日地图分布图（2026-11-09，第二版草图）：底图是终点站（tools/art/map_grid/layouts/bus_stop.json），
# 上面画节日布置和 56 人各站哪、干什么。每人的位置按原件 docs/design_source/festival_mail_v1_4/festivals/spring_circus.md
# 第 12 节的岗位和第 14 节的活动前台词定。用 Python 写出 SVG，再用 Chrome 无界面模式截成 PNG（同目录同名）。
import json
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = HERE / "festival_spring_circus_20261109"
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
LAYOUT = json.loads((ROOT / "tools/art/map_grid/layouts/bus_stop.json").read_text(encoding="utf-8"))
W, H = LAYOUT["size"]
T = 20
TOP = 56
TERRAIN = {"f": "#3f6b3a", "g": "#9fcf7a", "s": "#c9c3b5", "m": "#e8d7a6", "P": "#8a6a4a", "p": "#7a5a3a", "c": "#2f5a2c",
           "b": "#5f8f45", "o": "#c9c3b5"}

# 节日布置：(x, y, 宽, 高, 名字, 颜色)，单位是格
DECOR = [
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
]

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

# (编号, 名字, x, y, 朝向, 区, 在干什么, 走动)
PEOPLE = [
    ("fujino_sohei", "藤野宗平", 43, 23, "left", "舞台", "在舞台上主持开场", False),
    ("sakaki_reiji", "榊怜司", 55, 24, "left", "舞台", "帐篷后台搬纸偶和箱子", False),
    ("asakura_chinatsu", "朝仓千夏", 25, 21, "up", "套环", "套环摊的志愿者", False),
    ("katayama_fumi", "片山文", 24, 19, "down", "套环", "来试套环（本场参加者）", False),
    ("morita_maho", "森田真帆", 27, 19, "down", "套环", "在几个摊之间转，先看再挑一样试", True),
    ("hanai_kano", "花井佳乃", 23, 23, "down", "纸花", "猜纸花藏在哪个杯子里", False),
    ("kashiwagi_saho", "柏木纱穗", 24, 23, "down", "纸花", "想先猜纸花", False),
    ("kashiwagi_suzu", "柏木铃", 25, 23, "down", "纸花", "看纸花还没打开的样子", False),
    ("kashiwagi_nobuhiko", "柏木信彦", 26, 23, "down", "纸花", "陪孩子一起猜", False),
    ("kurokawa_suzune", "黑川铃音", 27, 23, "down", "纸花", "细看纸花展开的边缘", False),
    ("hayase_azusa", "早濑梓", 23, 25, "right", "纸花", "看大家发现纸花时的脸", False),
    ("nanjo_ritsu", "南条律", 27, 25, "left", "纸花", "看纸花展开的顺序", False),
    ("urata_minoru", "浦田实", 25, 25, "up", "纸花", "想试找纸花", False),
    ("hanai_yu", "花井悠", 57, 19, "down", "接球", "看接球怎么提示", False),
    ("katagiri_gaku", "片桐岳", 58, 19, "down", "接球", "看着手痒想试", False),
    ("tadokoro_jin", "田所仁", 59, 19, "down", "接球", "想比比准头", False),
    ("tadokoro_hiyori", "田所日和", 60, 20, "left", "接球", "在摊边看谁最会逗人笑", False),
    ("asakura_masaomi", "朝仓正臣", 31, 13, "up", "节目牌", "先把节目单看完", False),
    ("mizusawa_shugo", "水泽修吾", 32, 13, "up", "节目牌", "带着节目单对照", False),
    ("takahashi_yuki", "高桥由纪", 33, 13, "up", "节目牌", "看节目顺序", False),
    ("saegusa_wataru", "三枝航", 30, 13, "up", "节目牌", "看散场时间", False),
    ("mizusawa_nao", "水泽奈绪", 35, 12, "down", "节目牌", "坐在牌子旁画小节目单", False),
    ("saegusa_toshi", "三枝登志", 21, 13, "down", "长椅", "坐着歇，看得见不用挪", False),
    ("kuze_moriichi", "久世守一", 23, 13, "down", "长椅", "坐着歇，惦记空箱变点心", False),
    ("hamano_shokichi", "滨野庄吉", 25, 13, "down", "长椅", "比画以前看过的巡演", False),
    ("hamano_konagi", "滨野小凪", 26, 13, "left", "长椅", "听外公比画", False),
    ("hanai_shogo", "花井庄吾", 13, 18, "down", "小吃", "闻着香味排队", False),
    ("hanai_yui", "花井结衣", 15, 18, "down", "小吃", "觉得彩球像一盘点心", False),
    ("katayama_tatsuo", "片山辰夫", 58, 16, "left", "入口", "在入口暖场，鞠躬表演", True),
    ("kashiwagi_miki", "柏木美纪", 56, 17, "right", "入口", "看暖场怎么开头", False),
    ("hayase_seiichi", "早濑诚一", 60, 18, "left", "入口", "守着出入口", False),
    ("hamano_minato", "滨野凑", 44, 12, "down", "草地", "坐在野餐垫上看大家忙活", False),
    ("tachibana_yuma", "橘悠真", 38, 16, "right", "草地", "边走边记巡演见闻", True),
    ("hayase_itsuki", "早濑树", 12, 12, "left", "大篷车", "围着大篷车转，想看箱子", True),
    ("kurokawa_genzo", "黑川源藏", 39, 21, "right", "观众", "前排看低台平衡", False),
    ("matsubara_yota", "松原叶太", 39, 22, "right", "观众", "前排盯住箱子两边", False),
    ("matsubara_noriko", "松原纪子", 39, 23, "right", "观众", "等空箱魔术", False),
    ("nomura_momo", "野村桃", 39, 24, "right", "观众", "前排等纸鸽展开", False),
    ("asakura_nao", "朝仓直央", 37, 22, "right", "观众", "等着看魔术", False),
    ("fujino_harue", "藤野春枝", 37, 21, "right", "观众", "挑自己想看的节目", False),
    ("matsubara_kosuke", "松原恒介", 8, 13, "up", "大篷车", "看彩布怎么折回箱子", False),
    ("matsubara_haruto", "松原晴人", 37, 23, "right", "观众", "猜最后会变出什么", False),
    ("matsubara_rio", "松原莉央", 37, 24, "right", "观众", "从头看清楚", False),
    ("kuze_kozumi", "久世小澄", 10, 13, "up", "大篷车", "看大篷车上的纸道具", False),
    ("mizusawa_toru", "水泽透", 54, 27, "up", "后台", "琢磨空箱的结构", False),
    ("nomura_keisuke", "野村圭介", 55, 9, "right", "草地", "和美穗在树下散步聊天", True),
    ("morita_fumie", "森田文枝", 35, 23, "right", "观众", "挑了看得清颜色的位置", False),
    ("oribe_saya", "织部沙耶", 13, 11, "left", "大篷车", "看大篷车上的彩带", False),
    ("oribe_anzu", "织部杏", 35, 22, "right", "观众", "坐下看千夏能憋多久不笑场", False),
    ("saeki_shiro", "佐伯史郎", 37, 9, "down", "草地", "树下看人，分清看到的和猜到的", False),
    ("nomura_miho", "野村美穗", 57, 9, "left", "草地", "和圭介聊第一次看巡演", False),
    ("takahashi_osamu", "高桥修", 33, 23, "right", "观众", "先坐下再决定", False),
    ("morita_tetsuo", "森田哲夫", 57, 26, "left", "后台", "看道具箱做得轻不轻", False),
    ("urata_iwao", "浦田岩男", 55, 27, "up", "后台", "看道具结不结实", False),
    ("tadokoro_sumie", "田所澄江", 46, 11, "left", "草地", "野餐垫上吃点心看热闹", False),
    ("kuno_saku", "久野朔", 40, 19, "right", "观众", "角上看得到台上也看得到出口", False),
]

assert len(PEOPLE) == 56 and len({p[0] for p in PEOPLE}) == 56
assert len({(p[2], p[3]) for p in PEOPLE}) == 56, "有两人站在同一格"
for p in PEOPLE:
    ch = LAYOUT["rows"][p[3]][p[2]]
    assert ch in "gsmo", (p[1], p[2], p[3], ch)

body = []
for y, row in enumerate(LAYOUT["rows"]):
    for x, ch in enumerate(row):
        body.append(f'<rect x="{x*T}" y="{TOP+y*T}" width="{T}" height="{T}" fill="{TERRAIN.get(ch, "#cccccc")}"/>')
        if ch == "c":
            body.append(f'<circle cx="{x*T+T/2}" cy="{TOP+y*T+T/2}" r="{T*0.45}" fill="#1f4a1c"/>')
for x, y, w, h, name, color in DECOR:
    body.append(f'<rect x="{x*T}" y="{TOP+y*T}" width="{w*T}" height="{h*T}" fill="{color}" fill-opacity="0.55" stroke="{color}" stroke-width="2" rx="3"/>')
    body.append(f'<text x="{(x+w/2)*T}" y="{TOP+(y+h/2)*T+4}" font-size="11" text-anchor="middle" font-family="Microsoft YaHei, sans-serif" fill="#2b2b2b">{name}</text>')
for i in range(8, 60, 3):  # 大路两边的彩旗
    for yy in (13.6, 18.4):
        body.append(f'<polygon points="{i*T},{TOP+yy*T} {i*T+8},{TOP+yy*T} {i*T+4},{TOP+yy*T+7}" fill="#f2c14e"/>')
ARROW = {"up": (0, -1), "down": (0, 1), "left": (-1, 0), "right": (1, 0)}
for n, p in enumerate(PEOPLE, 1):
    pid, name, x, y, face, zone, what, moves = p
    cx, cy = x * T + T / 2, TOP + y * T + T / 2
    color = ZONES[zone][0]
    dx, dy = ARROW[face]
    body.append(f'<line x1="{cx}" y1="{cy}" x2="{cx+dx*10}" y2="{cy+dy*10}" stroke="{color}" stroke-width="3"/>')
    body.append(f'<circle cx="{cx}" cy="{cy}" r="8" fill="{color}" stroke="#ffffff" stroke-width="1.5"' + (' stroke-dasharray="3,2"' if moves else '') + '/>')
    body.append(f'<text x="{cx}" y="{cy+3.5}" font-size="9" text-anchor="middle" font-family="Arial" fill="#ffffff" font-weight="bold">{n}</text>')

legend = []
col_w, line_h = W * T // 4, 17
LY = TOP + H * T + 22
legend.append(f'<text x="12" y="{LY}" font-size="13" font-weight="bold" font-family="Microsoft YaHei, sans-serif">每人站哪、干什么（圆点里的数字；短线是朝向；虚线圈的人会来回走动）</text>')
order = list(enumerate(PEOPLE, 1))
rows_per_col = (len(order) + 3) // 4
for k, (n, p) in enumerate(order):
    col, row = divmod(k, rows_per_col)
    x0, y0 = 12 + col * col_w, LY + 14 + row * line_h
    color = ZONES[p[5]][0]
    legend.append(f'<circle cx="{x0+6}" cy="{y0-4}" r="6" fill="{color}"/>')
    legend.append(f'<text x="{x0+6}" y="{y0-1}" font-size="8" text-anchor="middle" font-family="Arial" fill="#fff" font-weight="bold">{n}</text>')
    legend.append(f'<text x="{x0+16}" y="{y0}" font-size="11" font-family="Microsoft YaHei, sans-serif" fill="#222">{p[1]}：{p[6]}</text>')
LEG = 22 + 14 + rows_per_col * line_h + 12
zone_line = "　".join(f'■ {v[1]}' for v in ZONES.values())
title = "春巡回马戏团 · 节日地图分布图（终点站，第二版草图）"
svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W*T}" height="{TOP + H*T + LEG}" viewBox="0 0 {W*T} {TOP + H*T + LEG}">'
       f'<rect width="100%" height="100%" fill="#ffffff"/>'
       f'<text x="12" y="24" font-size="17" font-weight="bold" font-family="Microsoft YaHei, sans-serif">{title}</text>'
       f'<text x="12" y="44" font-size="11" font-family="Microsoft YaHei, sans-serif" fill="#555">整张终点站都是节日现场（这是自由活动时的样子，主秀另演过场）：帐篷舞台在空地东边，先占座的人面朝舞台；互动摊、节目牌、长椅、小吃摊、大篷车、后台、野餐草地、入口分散在全图。'
       f'大路两边挂彩旗。帐篷、摊位、彩门是要新画的布置。</text>'
       f'{"".join(body)}{"".join(legend)}</svg>')
src = OUT.with_suffix(".svg")
src.write_text(svg, encoding="utf-8")
subprocess.run([CHROME, "--headless", "--disable-gpu", f"--screenshot={OUT.with_suffix('.png')}",
                f"--window-size={W*T},{TOP + H*T + LEG}", src.as_uri()], capture_output=True, timeout=60)
json.dump([{"id": "npc." + p[0], "x": p[2], "y": p[3], "face": p[4], "zone": p[5], "what": p[6], "moves": p[7]} for p in PEOPLE],
          open(OUT.with_suffix(".json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("ok", OUT.with_suffix(".png"))

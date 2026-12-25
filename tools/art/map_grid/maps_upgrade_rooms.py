# 升级与修复建筑的室内（2026-11-09，用户确认第一阶段格局后做第二阶段；格局草图和理由见 art_work/upgrade_interiors_20261109/README.md）。
# 本文件只新增，不改 maps_interiors.py（村民的 28 间归“新家具装饰接入”会话）。出两样东西：
# 1. 图块版室内的布局 tools/art/map_grid/layouts/<编号>.json（再用 build_graybox.gd 出灰盒场景）：
#    温室 greenhouse、牧棚 barn（扩建前）/ barn_big（扩建后）、惊蛰宫 temple_haiden / temple_honden / temple_treasury；
#    三栋空屋 vacant_*（只定格局，门锁着，不生成场景、不登记）。
# 2. 自己家各级的格局 config/home_layouts.json（自己家不是图块版地图，clear_world.gd 读它判断能走、门、楼梯，会话读它判断能不能摆家具）。
# 用法：python -X utf8 tools/art/map_grid/maps_upgrade_rooms.py
#   再 Godot_console --headless --path . --script res://tools/art/map_grid/build_graybox.gd -- layout=res://tools/art/map_grid/layouts/greenhouse.json（barn、barn_big、temple_* 同样）
import json
from pathlib import Path

from grid_layout import Grid, ROOT


def spot(g, name, x, y):
    """点位（格子正中）。原来用 maps_interiors.py 的同名函数，那边 2026-11-09 重写后没有了。"""
    g.spots[name] = [x + 0.5, y + 0.5]

# ---------------------------------------------------------------- 图块版室内


# 室内美术（2026-11-10）：墙面、地板种类和每件家具的名字、素材名写进布局，tools/art/map_grid/build_room_art.gd 照着摆。
# 素材 assets/map_interior/upgrade/<to>.png（tools/art/upgrade_rooms/slice_upgrade_art.gd 切）；还没有图的先是色块占位，
# 名字和 art_work/upgrade_interiors_20261109/sheets.json 的 name 一字不差。图到了重跑本文件就换成图。
ART_DIR = ROOT / "assets" / "map_interior" / "upgrade"
GLASS, BARN_W, JINGZHE, AZEKURA = "wall_greenhouse", "wall_barn", "wall_jingzhe", "wall_azekura"
SLATE, STRAW, DARKWOOD, EARTH_F = "floor_slate", "floor_straw", "floor_wood_dark", "floor_doma"


def area(g, name, x, y, w, h, wall, floor, beam=None):
    """一块墙地（照 maps_interiors.py 的房间）：beam 是后墙墙顶那一排，默认在地面上面第三排；没有墙的（苗床）写成 y。"""
    rooms = g.__dict__.setdefault("rooms", [])
    rooms.append({"key": f"a{len(rooms) + 1}", "name": name, "rect": [x, y, w, h], "wall": wall, "floor": floor,
                  "beam": y - 3 if beam is None else beam})


def room(map_id, title, w, h, wall, floor):
    g = Grid(map_id, title, w, h, area="town")
    g.rect("#", 0, 0, w, h)
    g.rect("_", 1, 2, w - 2, h - 3)
    area(g, title, 1, 2, w - 2, h - 3, wall, floor)
    return g


def on_floor(g, to, x, y):
    """只是画面的小件（不占格、不挡路；脚底在 x、y 格坐标）：有图才摆。"""
    g.__dict__.setdefault("extra", []).append(["p", to, x, y])


def on_wall(g, name, to, cx, rel, w, h):
    """挂在后墙上的（cx 是正中的格坐标，rel 是底边离墙顶几格）：没图时是墙上的色块占位。"""
    g.__dict__.setdefault("extra", []).append(["w", name, to, cx, rel, w, h])


def art_data(g):
    """布局里给 build_room_art.gd 用的三样：rooms（墙地）、gaps（门洞、出口格）、furniture（家具）。"""
    has = lambda to: (ART_DIR / f"{to}.png").exists()
    furniture = []
    for name, to, x, y, w, h, kind in g.__dict__.get("furn", []):
        furniture.append(["f", "upgrade/" + to, x, y, w, h] if has(to) else ["ph", name, x, y, w, h, kind])
    beam = g.rooms[0]["beam"]
    for e in g.__dict__.get("extra", []):
        if e[0] == "p":
            if has(e[1]):
                furniture.append(["p", "upgrade/" + e[1], e[2], e[3]])
        else:
            _, name, to, cx, rel, w, h = e
            furniture.append(["w", "upgrade/" + to, cx, beam + rel] if has(to) else ["wph", name, cx, beam + rel, w, h, "墙饰"])
    gaps = [[e["at"][0] + i, e["at"][1] + j] for e in g.exits for i in range(e["size"][0]) for j in range(e["size"][1])]
    return {"rooms": g.rooms, "gaps": gaps, "furniture": furniture}


def door(g, x, y, w, to, point, arrive_name="进门", text="出门"):
    """出口格（门在最下一排）。arrive：进来的人落在门里面一格。"""
    for i in range(w):
        g.cell("o", x + i, y)
    g.exits.append({"at": [x, y], "size": [w, 1], "to": to, "text": text, "arrive": [x + w / 2, y - 0.5],
                    "point": point, "arrive_name": arrive_name})


def stairs(g, x, y, w, h, to, point, arrive_name, arrive, text):
    """楼梯（空屋两层用）：一块出口格，走上去换到另一层。"""
    g.rect("o", x, y, w, h)
    g.exits.append({"at": [x, y], "size": [w, h], "to": to, "text": text, "arrive": list(arrive), "point": point,
                    "arrive_name": arrive_name})


def furn(g, x, y, w, h, code="L", name=None, to=None, kind="柜"):
    """家具占的格（挡路）。name、to：摆设的名字和素材名（空屋没有，只占格）。kind 定色块占位的颜色高矮。"""
    g.rect(code, x, y, w, h)
    if name:
        g.__dict__.setdefault("furn", []).append([name, to, x, y, w, h, kind])


def greenhouse():
    """温室（修好后能进）。屋里的格子坐标和农场一样：苗床 (14..21, 9..14) 就是农场温室占地里的那 48 格（ClearMap.GREENHOUSE_TILES），
    耕地编号、够不够得着都不用换算；屋子以外的格是墙（空着）。苗床 48 格：开发定（用户 2026-11-09 同意加大）。"""
    g = Grid("greenhouse", "温室", 26, 19, area="town")
    g.rect("#", 0, 0, 26, 19)
    g.rect("_", 11, 8, 14, 10)
    g.rect("n", 14, 9, 8, 6)
    area(g, "温室", 11, 8, 14, 10, GLASS, SLATE)
    area(g, "苗床", 14, 9, 8, 6, GLASS, EARTH_F, beam=9)   # 苗床是土（没有墙），耕过的格由耕地层盖上
    door(g, 17, 18, 2, "farm", "出温室")
    furn(g, 11, 8, 2, 1, name="花架", to="gh_flower_rack", kind="植物")
    furn(g, 23, 8, 2, 1, name="工具挂架", to="gh_tool_rack", kind="杂物")
    furn(g, 11, 16, 2, 1, name="水缸", to="gh_water_jar", kind="杂物")
    furn(g, 22, 16, 3, 1, name="育苗盆台", to="gh_seedling_bench", kind="植物")
    furn(g, 24, 11, 1, 2, name="旧养虫箱", to="gh_old_bug_box", kind="专属")   # 爷爷留下的
    spot(g, "苗床前", 17, 16)
    spot(g, "旧养虫箱", 23, 11)
    return g


BARN_STALLS = 12


def barn(big):
    """牧棚：扩建前 22×12（8 个栏位），扩建后往东加长到 32×12（12 个）；门和原来的栏位坐标不动。
    栏位 n 的点叫“栏位n”（动物站的地方，界面按它画动物）；按 E 喂干草、开关放牧在过道西头的“槽头”。"""
    w = 32 if big else 22
    g = room("barn_big" if big else "barn", "牧棚（扩建后）" if big else "牧棚", w, 12, BARN_W, STRAW)
    door(g, 10, 11, 2, "farm", "开局牧棚")
    north = [1, 6, 11, 16] + ([21, 26] if big else [])
    south = [1, 5, 13, 17] + ([21, 26] if big else [])
    n = 1
    order = [("n", x) for x in north[:4]] + [("s", x) for x in south[:4]] + [("n", x) for x in north[4:]] + [("s", x) for x in south[4:]]
    for side, x in order:
        width = 5 if side == "n" or x >= 21 else 4
        if side == "n":
            furn(g, x, 2, width, 1, name="饲料槽", to=f"barn_trough_{width}", kind="杂物")    # 沿北墙
            spot(g, f"栏位{n}", x + width // 2, 3)
        else:
            furn(g, x, 10, width, 1, name="饲料槽", to=f"barn_trough_{width}", kind="杂物")   # 沿南墙
            spot(g, f"栏位{n}", x + width // 2, 9)
        n += 1
    furn(g, 1, 5, 2, 2, name="槽头", to="barn_feed_bin", kind="专属")
    furn(g, (w - 3), 5, 2, 2, name="干草堆", to="barn_hay", kind="杂物")     # 东头
    furn(g, 9, 8, 1, 2, name="工具架", to="barn_tool_rack", kind="杂物")
    furn(g, 12, 8, 1, 2, name="水桶", to="barn_buckets", kind="杂物")
    # 栏位之间的矮木栏（只是画面，贴在格边）：北边一排从后墙伸到过道，南边一排从过道伸到饲料槽
    for x in north[1:]:
        on_floor(g, "barn_stall_fence", x, 5.0)
    for x in [x for x in south[1:] if x != 13]:
        on_floor(g, "barn_stall_fence", x, 10.0)
    spot(g, "槽头前", 3, 5)
    return g


def temple_haiden():
    g = room("temple_haiden", "惊蛰宫拜殿", 20, 12, JINGZHE, DARKWOOD)
    door(g, 9, 11, 2, "misake", "惊蛰宫拜殿前")
    furn(g, 7, 2, 6, 2, name="神前台", to="haiden_altar", kind="专属")
    furn(g, 2, 2, 2, 2, name="大太鼓", to="haiden_drum", kind="专属")
    furn(g, 15, 2, 3, 2, name="绘马架", to="haiden_ema", kind="专属")
    for x, y in ((4, 5), (15, 5), (4, 8), (15, 8)):
        furn(g, x, y, 1, 1, name="柱子", to="jingzhe_pillar", kind="柜")
    spot(g, "守一", 5, 4)
    spot(g, "小澄", 13, 4)
    spot(g, "参拜", 9, 5)
    return g


def temple_honden():
    """本殿：外阵能进；内阵 (5..16, 2..6) 高一阶、御帘和木栅挡着不能进（这里用“柜台”格占着，不能走）。"""
    g = room("temple_honden", "惊蛰宫本殿", 22, 16, JINGZHE, DARKWOOD)
    door(g, 10, 15, 2, "misake", "惊蛰宫本殿前")
    furn(g, 5, 2, 12, 5, code="=", name="内阵", to="honden_inner", kind="专属")   # 不能进
    furn(g, 5, 7, 12, 1, name="御帘", to="honden_blind", kind="专属")
    furn(g, 4, 2, 1, 6, name="木栅", to="honden_fence", kind="柜")
    furn(g, 17, 2, 1, 6, name="木栅", to="honden_fence", kind="柜")
    furn(g, 8, 9, 6, 1, name="供品台", to="honden_offering", kind="桌")
    for x, y in ((3, 3), (18, 3), (3, 8), (18, 8), (3, 12), (18, 12)):
        furn(g, x, y, 1, 1, name="柱子", to="jingzhe_pillar", kind="柜")
    furn(g, 1, 9, 1, 2, name="铜灯", to="honden_lamp", kind="专属")
    furn(g, 20, 9, 1, 2, name="铜灯", to="honden_lamp", kind="专属")
    on_wall(g, "梁上旧木牌", "honden_plaque", 11.0, 0.9, 2.0, 0.8)
    spot(g, "守一", 6, 11)
    spot(g, "小澄", 15, 11)
    spot(g, "看梁上木牌", 10, 11)
    return g


def temple_treasury():
    g = room("temple_treasury", "惊蛰宫宝物殿", 14, 10, AZEKURA, DARKWOOD)
    door(g, 6, 9, 2, "misake", "惊蛰宫宝物殿前")
    furn(g, 6, 4, 2, 2, name="台座", to="treasury_pedestal", kind="专属")
    furn(g, 1, 2, 3, 1, name="古卷轴架", to="treasury_scrolls", kind="柜")
    furn(g, 9, 2, 3, 1, name="古虫笼展柜", to="treasury_cages", kind="柜")
    furn(g, 1, 5, 1, 2, name="旧铜铃", to="treasury_bell", kind="专属")
    furn(g, 12, 5, 1, 2, name="奉纳木牌", to="treasury_plaques", kind="专属")
    furn(g, 2, 7, 2, 1, name="旧宝物目录", to="treasury_catalog", kind="桌")
    on_wall(g, "小高窗", "treasury_window", 7.0, 1.3, 1.5, 0.8)
    spot(g, "守一", 9, 6)
    spot(g, "台座前", 6, 7)
    return g


def vacant_book():
    a = room("vacant_book_1f", "风铃巷空屋（修书）一楼", 12, 15, "wall_earth", "floor_wood_light")
    door(a, 5, 14, 2, "furinkoji", "空屋门口")
    a.rect("#", 1, 8, 7, 1)
    a.cell("_", 4, 8)
    for r in ((8, 2, 2, 1), (10, 2, 1, 2), (1, 2, 2, 1), (3, 4, 2, 2), (1, 9, 3, 1), (5, 9, 3, 1), (1, 11, 3, 2), (9, 9, 2, 1), (9, 12, 2, 1)):
        furn(a, *r)
    stairs(a, 6, 2, 2, 2, "vacant_book_2f", "从一楼上来", "从二楼下来", (6.5, 4.5), "上二楼")
    spot(a, "修书人干活", 4, 12)
    b = room("vacant_book_2f", "风铃巷空屋（修书）二楼", 12, 10, "wall_earth", "floor_wood_light")
    for r in ((1, 2, 3, 1), (4, 2, 2, 1), (7, 2, 3, 2), (2, 6, 2, 1)):
        furn(b, *r)
    stairs(b, 6, 7, 2, 2, "vacant_book_1f", "从二楼下来", "从一楼上来", (8.5, 7.5), "下一楼")
    return [a, b]


def vacant_tailor():
    a = room("vacant_tailor_1f", "风铃巷空屋（裁缝）一楼", 12, 15, "wall_earth", "floor_wood_light")
    door(a, 5, 14, 2, "furinkoji", "空屋门口")
    a.rect("#", 4, 8, 7, 1)
    a.cell("_", 7, 8)
    for r in ((1, 2, 2, 1), (1, 4, 1, 2), (4, 2, 2, 1), (6, 4, 2, 2), (4, 9, 3, 1), (8, 9, 2, 1), (10, 9, 1, 2), (5, 11, 3, 1), (9, 12, 2, 2)):
        furn(a, *r)
    stairs(a, 9, 2, 2, 2, "vacant_tailor_2f", "从一楼上来", "从二楼下来", (9.5, 4.5), "上中二楼")
    spot(a, "裁缝干活", 6, 10)
    b = room("vacant_tailor_2f", "风铃巷空屋（裁缝）中二楼", 12, 8, "wall_earth", "floor_wood_light")
    for r in ((1, 2, 3, 1), (5, 2, 3, 1), (2, 5, 2, 1)):
        furn(b, *r)
    stairs(b, 9, 5, 2, 2, "vacant_tailor_1f", "从二楼下来", "从一楼上来", (8.5, 5.5), "下一楼")
    return [a, b]


def vacant_puppet():
    g = room("vacant_puppet", "汐见港空屋（木偶艺人）", 14, 12, "wall_earth", "floor_wood_light")
    door(g, 6, 11, 2, "shiomi_harbor", "空屋门口")
    g.rect("#", 1, 6, 12, 1)
    g.rect("_", 6, 6, 2, 1)
    for r in ((1, 2, 3, 1), (5, 3, 2, 1), (9, 2, 2, 1), (11, 2, 2, 1), (1, 7, 3, 2), (1, 10, 3, 1), (5, 7, 1, 1), (9, 7, 4, 2)):
        furn(g, *r)
    spot(g, "木偶艺人干活", 4, 8)
    return [g]


TILE_ROOMS = [greenhouse(), barn(False), barn(True), temple_haiden(), temple_honden(), temple_treasury()]
VACANT = vacant_book() + vacant_tailor() + vacant_puppet()


# ---------------------------------------------------------------- 自己家各级
# rows 每格一个字：# 墙；. 地面（能摆家具）；, 地面（不能摆：门洞、门前、楼梯前，留着走路）；K 灶台（固定，挡路）；F 固定装修件（水槽、浴缸、洗手台等，固定，挡路）；S 楼梯；D 门。
# floors 每格一个字（画地面用）：o 老木地板 n 新木地板 t 榻榻米 e 土间 b 浴室 y 阳台；墙为空格。
# 坐标从 0 数、一格 16 世界单位；2 级起前屋整体往下挪 10 格（shift）。
# 2026-11-23：同步导出 5 份正式地图布局 tools/art/map_grid/layouts/home_lv0..3.json、home_2f.json，
# 用 build_graybox.gd + build_room_art.gd 生成与村民屋子同水准的正式室内场景。


class Home:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rows = [["#"] * w for _ in range(h)]
        self.floors = [[" "] * w for _ in range(h)]
        self.stoves, self.labels, self.fixtures = [], [], []

    def floor(self, x, y, w, h, kind):
        for j in range(y, y + h):
            for i in range(x, x + w):
                self.rows[j][i] = "."
                self.floors[j][i] = kind

    def wall(self, x, y, w, h):
        for j in range(y, y + h):
            for i in range(x, x + w):
                self.rows[j][i] = "#"
                self.floors[j][i] = " "

    def gap(self, x, y, w, h, kind):
        self.floor(x, y, w, h, kind)
        self.keep(x, y, w, h)

    def keep(self, x, y, w, h):
        for j in range(y, y + h):
            for i in range(x, x + w):
                if self.rows[j][i] == ".":
                    self.rows[j][i] = ","

    def stove(self, x, y, w, h, name):
        for j in range(y, y + h):
            for i in range(x, x + w):
                self.rows[j][i] = "K"
        self.stoves.append({"rect": [x, y, w, h], "name": name})

    def fixture(self, x, y, w, h, art, name):
        """固定装修件（水槽、浴桶、木制洗手台等）：挡路、不可摆玩家家具，画面由正式场景摆设层生成。"""
        for j in range(y, y + h):
            for i in range(x, x + w):
                self.rows[j][i] = "F"
        self.fixtures.append({"rect": [x, y, w, h], "art": art, "name": name})

    def mark(self, x, y, w, h, ch):
        for j in range(y, y + h):
            for i in range(x, x + w):
                self.rows[j][i] = ch


def front(H, dy, level):
    """起居室和厨房（0 级那间老屋在 cols 1-18，1 级起东边加厨房）。"""
    H.floor(1, 2 + dy, 18, 11, "o")
    H.floor(8, 11 + dy, 4, 2, "e")
    if level >= 1:
        H.wall(19, 2 + dy, 1, 11)
        H.gap(19, 6 + dy, 1, 2, "n")
        H.keep(18, 6 + dy, 1, 2)
        H.floor(20, 2 + dy, 9, 11, "n")
        H.floor(20, 2 + dy, 6, 3, "e")
        H.keep(20, 6 + dy, 1, 2)
    H.keep(9, 12 + dy, 2, 1)                       # 门前
    # 爷爷奶奶的祭坛（2026-11-24）：0～3 级固定摆在起居室北墙正中（x=9..10），正面朝下，不能挪、不能卖
    H.fixture(9, 2 + dy, 2, 1, "iv/butsudan_grandparents", "爷爷奶奶的祭坛")
    if level == 0:
        H.stove(16, 2, 2, 2, "灶台")
    elif level == 1:
        H.stove(21, 2, 3, 2, "灶台")
        H.fixture(27, 11, 2, 1, "iv/sink_stone", "石水槽")
    else:
        H.stove(22, 2 + dy, 3, 2, "灶台")
        H.stove(26, 2 + dy, 3, 2, "烤箱")
        H.fixture(27, 11 + dy, 2, 1, "iv/sink_stone", "石水槽")
    if level == 3:
        H.stove(20, 10 + dy, 2, 2, "甜品台")
    H.mark(9, H.h - 1, 2, 1, "D")


def back(H):
    """2 级起的后屋（rows 2-10）：主卧室、配偶房、脱衣间、浴室；横隔墙在 row 11。"""
    H.floor(1, 2, 10, 9, "t")
    H.floor(12, 2, 8, 9, "t")
    H.floor(21, 2, 3, 9, "n")
    H.gap(24, 6, 1, 1, "n")
    H.keep(23, 6, 1, 1)
    H.floor(25, 2, 4, 9, "b")
    H.keep(25, 6, 1, 1)
    # 昭和乡村风固定洁具：脱衣间木制带镜洗手台、毛巾篮、竹置物架；浴室桧木浴桶、木水桶、木矮凳
    H.fixture(21, 2, 2, 1, "iv/washstand_wood_mirror", "木制洗手台")
    H.fixture(23, 2, 1, 1, "iv/towel_basket", "毛巾篮")
    H.fixture(23, 8, 1, 2, "iv/bamboo_shelf_bath", "竹置物架")
    H.fixture(26, 2, 3, 2, "iv/bathtub_wood_home", "桧木浴桶")
    H.fixture(25, 2, 1, 1, "bath_bucket_wood", "木水桶")
    H.fixture(27, 8, 1, 1, "bath_stool_wood", "木矮凳")
    for x in (5, 15, 21):
        H.gap(x, 11, 1, 1, "t" if x < 20 else "n")
        H.keep(x, 10, 1, 1)
        H.keep(x, 12, 1, 1)


def home_levels():
    out = {}
    tv = [216, 8, 32, 20]
    lv0_defaults = [["decor_bed", 1, 2], ["decor_shelf", 6, 2], ["decor_storage", 13, 11], ["decor_workbench", 1, 10]]
    lv2_defaults = [["decor_bed", 1, 2], ["decor_shelf", 6, 12], ["decor_storage", 13, 21], ["decor_workbench", 1, 20]]
    for level in range(4):
        w, h = (20, 14) if level == 0 else (30, 14) if level == 1 else (30, 24)
        dy = 10 if level >= 2 else 0
        H = Home(w, h)
        if level >= 2:
            back(H)
        front(H, dy, level)
        d = {"size": [w, h], "door": [9, h - 1, 2, 1], "arrive": [160, 190 + dy * 16], "tv": [tv[0], tv[1] + dy * 16, tv[2], tv[3]],
             "shift": [0, 10] if level == 2 else [0, 0], "defaults": lv2_defaults if level >= 2 else lv0_defaults}
        if level == 3:
            H.mark(1, 12, 2, 2, "S")
            H.keep(3, 12, 1, 2)
            H.keep(1, 14, 2, 1)
            d["stairs"] = [1, 12, 2, 2]
            d["stairs_arrive"] = [56, 216]
        d["rows"] = ["".join(r) for r in H.rows]
        d["floors"] = ["".join(r) for r in H.floors]
        d["stoves"] = H.stoves
        d["fixtures"] = H.fixtures
        d["doors"] = _home_doors(level)
        out[str(level)] = d
    # 3 级的二楼：书房、展示室、走廊、阳台（最下一排是栏杆）。
    U = Home(28, 14)
    U.floor(1, 2, 12, 7, "n")
    U.wall(13, 2, 1, 7)
    U.gap(13, 5, 1, 1, "n")
    U.keep(12, 5, 1, 1)
    U.keep(14, 5, 1, 1)
    U.floor(14, 2, 13, 7, "n")
    U.floor(1, 9, 26, 2, "n")
    U.floor(1, 11, 26, 2, "y")
    U.mark(1, 9, 2, 2, "S")
    U.keep(3, 9, 1, 2)
    U.keep(1, 11, 2, 1)
    out["2f"] = {"size": [28, 14], "stairs": [1, 9, 2, 2], "stairs_arrive": [56, 168], "defaults": [],
                 "rows": ["".join(r) for r in U.rows], "floors": ["".join(r) for r in U.floors],
                 "stoves": [], "fixtures": [], "doors": _home_doors("2f")}
    # 爷爷奶奶的祭坛分件对位配置（2026-11-24，坐标为 128x115 底座源像素，锚点在各分件底边正中）
    out["altar_parts"] = {
        "base_art": "res://assets/map_interior/iv/butsudan_grandparents.png",
        "base_size_px": [128, 115],
        "flame_art": "res://assets/map_interior/iv/butsudan_flame_frames.png",
        "flame_grid": [4, 3],
        "flame_fps": 9.0,
        "flame_left_px": [45.0, 60.5],
        "flame_right_px": [82.6, 60.5],
        "flame_right_offset_frames": 5,
        "smoke_art": "res://assets/map_interior/iv/butsudan_smoke_frames.png",
        "smoke_grid": [4, 3],
        "smoke_fps": 7.0,
        "smoke_px": [64.0, 56.5],
        "vase_art": "res://assets/map_interior/iv/spring/butsudan_vase.png",
        "vase_left_px": [31.5, 60.5],
        "vase_right_px": [96.5, 60.5],
        "vase_right_flip_h": True,
    }
    return out


def _home_doors(level):
    """主角家房间之间的自动开关门（全部为 free 门，不拦人，复用村民家同款 BedroomDoorView）。"""
    if level in (0, 1):
        return []
    if level in (2, 3):
        return [
            {"key": "master", "cells": [[5, 11]], "face": "front", "style": "fusuma", "wall": "wall_earth", "gap_height": 32.0},
            {"key": "spouse", "cells": [[15, 11]], "face": "front", "style": "fusuma", "wall": "wall_earth", "gap_height": 32.0},
            {"key": "change", "cells": [[21, 11]], "face": "front", "style": "plank", "wall": "wall_kitchen", "gap_height": 32.0},
            {"key": "bath", "cells": [[24, 6]], "face": "side", "style": "bath", "wall": ""},
        ]
    if level == "2f":
        return [
            {"key": "study", "cells": [[13, 5]], "face": "side", "style": "panel", "wall": ""},
        ]
    return []


def build_home_scene_layouts(levels):
    """按 config/home_layouts.json 同步生成 5 份正式地图布局 JSON（home_lv0..3、home_2f），供 build_graybox.gd 与 build_room_art.gd 建图。"""
    titles = {"0": "主角家（0级）", "1": "主角家（1级）", "2": "主角家（2级）", "3": "主角家（3级一楼）", "2f": "主角家（二楼）"}
    ids = {"0": "home_lv0", "1": "home_lv1", "2": "home_lv2", "3": "home_lv3", "2f": "home_2f"}
    out_ids = []
    for key, d in levels.items():
        if key not in ids:
            continue
        mid = ids[key]
        w, h = d["size"]
        g = Grid(mid, titles[key], w, h, area="town")
        g.rect("#", 0, 0, w, h)
        for y in range(h):
            row = d["rows"][y]
            for x in range(w):
                ch = row[x]
                if ch in ".,":
                    g.cell("_", x, y)
                elif ch in "DS":
                    g.cell("o", x, y)
                elif ch == "F":
                    g.cell("L", x, y)
                elif ch == "K":
                    # 灶台画面由运行时 home_overlay 按厨具装卸动态绘制，场景层保持可走/不报缺件检查，实际挡路由 HomeLayout 判
                    g.cell("_", x, y)
        if "door" in d:
            dx, dy_d, dw, _ = d["door"]
            g.exits.append({"at": [dx, dy_d], "size": [dw, 1], "to": "farm", "text": "出门",
                            "arrive": [d["arrive"][0] / 16.0, d["arrive"][1] / 16.0], "point": "自己家门口", "arrive_name": "进门"})
        if "stairs" in d:
            sx, sy, sw, sh = d["stairs"]
            to = "home_2f" if key != "2f" else "home"
            text = "上二楼" if key != "2f" else "下一楼"
            g.exits.append({"at": [sx, sy], "size": [sw, sh], "to": to, "text": text,
                            "arrive": [d["stairs_arrive"][0] / 16.0, d["stairs_arrive"][1] / 16.0],
                            "point": text, "arrive_name": text})
        start = (d["door"][0], d["door"][1] - 1) if "door" in d else (d["stairs"][0] + 2, d["stairs"][1])
        g.export(start, [], png=False)

        rooms, gaps, furniture = _home_art_spec(key, d)
        path = ROOT / "tools" / "art" / "map_grid" / "layouts" / f"{mid}.json"
        data = json.loads(path.read_text(encoding="utf-8"))
        data.update({"rooms": rooms, "gaps": gaps, "furniture": furniture})
        path.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
        out_ids.append(mid)
    return out_ids


def _home_art_spec(key, d):
    """每级主角家的分房墙地、门洞、窗户、墙挂、固定装修件、楼梯。墙地编号全部来自 map_defs.gd 已有素材。"""
    rooms = []
    gaps = []
    furn_list = []

    def add_room(rk, name, x, y, w, h, wall, fl, beam=None):
        rooms.append({"key": rk, "name": name, "rect": [x, y, w, h], "wall": wall, "floor": fl,
                      "beam": y - 3 if beam is None else beam})

    # 固定装修件（F 格）
    for fx in d.get("fixtures", []):
        rx, ry, rw, rh = fx["rect"]
        furn_list.append(["f", fx["art"], rx, ry, rw, rh])

    if key == "0":
        # 0 级：爷爷留下的老农家，土墙 + 浅木地 + 土间玄关；2 扇障子窗 + 日历/挂画
        add_room("living", "起居室", 1, 2, 18, 11, "wall_earth", "floor_wood_light", beam=-1)
        add_room("genkan", "玄关", 8, 11, 4, 2, "wall_earth", "floor_doma", beam=11)
        gaps.extend([[9, 13], [10, 13]])
        furn_list.extend([
            ["w", "window_shoji", 4.5, 1.4],
            ["w", "window_shoji", 12.25, 1.4],
            ["w", "f_calendar", 8.5, 1.3],
            ["w", "f_wallclock", 17.5, 1.3],
        ])
    elif key == "1":
        # 1 级：老屋 + 昭和木柜厨房（起居室与厨房保持 2 格开放过道）
        add_room("living", "起居室", 1, 2, 18, 11, "wall_earth", "floor_wood_light", beam=-1)
        add_room("genkan", "玄关", 8, 11, 4, 2, "wall_earth", "floor_doma", beam=11)
        add_room("kitchen", "厨房", 20, 2, 9, 11, "wall_kitchen", "floor_pine", beam=-1)
        add_room("kitchen_doma", "灶台土间", 20, 2, 6, 3, "wall_kitchen", "floor_doma", beam=2)
        gaps.extend([[9, 13], [10, 13], [19, 6], [19, 7]])
        furn_list.extend([
            ["w", "window_shoji", 4.5, 1.4],
            ["w", "window_shoji", 12.25, 1.4],
            ["w", "f_calendar", 8.5, 1.3],
            ["w", "iv/kitchen_wallcab_bamboo", 22.5, 1.5],
            ["w", "window_glass", 26.5, 1.4],
        ])
    elif key in ("2", "3"):
        # 2/3 级：后屋（主卧、配偶房、脱衣间、浴室）+ 前屋（起居室、厨房）
        # 注意：前屋北边是第 11 排单格横隔墙，其 2 格高正面墙面由 home_overlay 在摆设层按 y-sort 绘制，
        # 所以前屋 beam 设为 12（不覆盖后屋地板），但 wall_1 保留为 wall_earth 供玩家换墙纸。
        add_room("living", "起居室", 1, 12, 18, 11, "wall_earth", "floor_wood_light", beam=12)
        add_room("genkan", "玄关", 8, 21, 4, 2, "wall_earth", "floor_doma", beam=21)
        add_room("kitchen", "厨房", 20, 12, 9, 11, "wall_kitchen", "floor_pine", beam=12)
        add_room("kitchen_doma", "灶台土间", 20, 12, 6, 3, "wall_kitchen", "floor_doma", beam=12)
        add_room("master", "主卧室", 1, 2, 10, 9, "wall_washi", "floor_tatami_mat", beam=-1)
        add_room("spouse", "配偶房", 12, 2, 8, 9, "wall_tsuchi_light", "floor_tatami_mat", beam=-1)
        add_room("change", "脱衣间", 21, 2, 3, 9, "wall_boards", "floor_wood_light", beam=-1)
        add_room("bath", "浴室", 25, 2, 4, 9, "wall_mosaic_tile", "floor_tile_white", beam=-1)
        gaps.extend([[9, 23], [10, 23], [19, 16], [19, 17], [5, 11], [15, 11], [21, 11], [24, 6]])
        furn_list.extend([
            # 后屋北墙窗户与挂饰
            ["w", "window_shoji", 4.8, 1.4],
            ["w", "window_shoji", 9.0, 1.4],
            ["w", "f_painting", 6.9, 1.3],
            ["w", "window_shoji", 15.5, 1.4],
            ["w", "f_painting", 18.2, 1.3],
            ["w", "window_narrow", 27.0, 1.3],
            # 脱衣间浴室门口条纹脚垫、配偶房编织地毯（贴地层，不挡路）
            ["r", "iv/bath_mat_stripe", 23.5, 6.5],
            ["r", "iv/rug_round_braided", 15.5, 6.5],
        ])
        if key == "3":
            furn_list.append(["stair", "上楼", 1, 12, 2, 2])
    elif key == "2f":
        # 3 级二楼：西书房、东展示室、南走廊、阳台
        add_room("study", "书房", 1, 2, 12, 7, "wall_wood_panel", "floor_wood_dark", beam=-1)
        add_room("gallery", "展示室", 14, 2, 13, 7, "wall_plaster", "floor_wood_light", beam=-1)
        add_room("hall", "二楼走廊", 1, 9, 26, 2, "wall_plaster", "floor_wood_light", beam=9)
        add_room("balcony", "阳台", 1, 11, 26, 2, "wall_plaster", "floor_wood_dark", beam=11)
        gaps.extend([[13, 5]])
        furn_list.extend([
            ["w", "window_tall", 4.0, 1.5],
            ["w", "window_tall", 9.5, 1.5],
            ["w", "iv/painting_lake_big", 6.8, 1.4],
            ["w", "window_tall", 15.5, 1.5],
            ["w", "window_tall", 23.5, 1.5],
            ["w", "iv/painting_still_life", 21.0, 1.4],
            ["r", "iv/rug_runner_redbrown", 7.0, 6.0],
            ["stair", "下楼", 1, 9, 2, 2],
        ])
    return rooms, gaps, furn_list


def home_check(levels):
    """每级从门口（二楼从楼梯口）走得到每格地面，灶台、楼梯旁边有能站的格，默认家具都摆得下。"""
    for key, d in levels.items():
        if key not in ("0", "1", "2", "3", "2f"):
            continue
        rows = d["rows"]
        w, h = d["size"]
        walk = {(x, y) for y in range(h) for x in range(w) if rows[y][x] in ".,DS"}
        if "door" in d:
            x, y, _, _ = d["door"]
            start = (x, y - 1)
        else:
            x, y, _, _ = d["stairs"]
            start = (x + 2, y)
        seen, todo = {start}, [start]
        while todo:
            cx, cy = todo.pop()
            for n in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                if n in walk and n not in seen:
                    seen.add(n)
                    todo.append(n)
        assert walk <= seen, f"自己家 {key} 有走不到的地面 {sorted(walk - seen)[:3]}"
        sizes = {"decor_bed": (2, 2), "decor_shelf": (2, 1), "decor_storage": (2, 1), "decor_workbench": (2, 1)}
        for item, x, y in d["defaults"]:
            sw, sh = sizes[item]
            assert all(rows[y + j][x + i] == "." for j in range(sh) for i in range(sw)), f"自己家 {key} 的默认 {item} 摆不下"
        for s in d["stoves"]:
            x, y, sw, sh = s["rect"]
            ring = {(x + i, y - 1) for i in range(sw)} | {(x + i, y + sh) for i in range(sw)} | {(x - 1, y + j) for j in range(sh)} | {(x + sw, y + j) for j in range(sh)}
            assert ring & seen, f"自己家 {key} 的{s['name']}旁边没有能站的地方"


if __name__ == "__main__":
    for g in TILE_ROOMS + VACANT:
        if g.exits[0]["at"][1] == g.h - 1:
            x = g.exits[0]["at"][0]
            ex, ey = x, g.h - 2
            seen, todo = {(ex, ey)}, [(ex, ey)]
            walkable = lambda c: g.g[c[1]][c[0]] in "_no"
            while todo:
                cx, cy = todo.pop()
                for n in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= n[0] < g.w and 0 <= n[1] < g.h and n not in seen and walkable(n):
                        seen.add(n)
                        todo.append(n)
            floor = {(i, j) for j in range(g.h) for i in range(g.w) if walkable((i, j))}
            assert floor <= seen, f"{g.id} 有走不到的地面 {sorted(floor - seen)[:3]}"
            for name, (sx, sy) in g.spots.items():
                assert (int(sx), int(sy)) in seen, f"{g.id} 的点“{name}”走不到"
        g.export(tuple(g.exits[0]["at"]), [], png=False)
        if g in TILE_ROOMS:
            path = ROOT / "tools" / "art" / "map_grid" / "layouts" / f"{g.id}.json"
            data = json.loads(path.read_text(encoding="utf-8"))
            data.update(art_data(g))
            path.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
        print("ok", g.id, g.title, "点位", "、".join(g.spots))
    levels = home_levels()
    home_check(levels)
    path = ROOT / "config" / "home_layouts.json"
    path.write_text(json.dumps(levels, ensure_ascii=False, indent=1), encoding="utf-8")
    home_ids = build_home_scene_layouts(levels)
    print("ok 自己家", "、".join(levels), "场景布局", "、".join(home_ids))

# 村民住家、店铺、学校、村务所等的室内（2026-11-07 色块单间；2026-11-09 用户要求按住户重做格局，开发定，用户 2026-11-09 授权）。
# 格局设计见 art_work/npc_interiors_20261109/格局设计.md：进门是客厅（开店的是店面），厨房兼餐厅、每人卧室、夫妻合住、孩子小房间、
# 工作间和住处分开；两层外观的做二楼（单独一张图 room_<户>_2f，楼梯口用出口换图上下楼，上下落点都在楼梯口正下方）。
# 画法同星露谷：房间后墙是“墙顶 1 格 + 墙面 2 格”，两排房间之间的横墙占 3 排（最上面那排是墙顶），左右相邻的房间之间竖墙 1 格；
# 门洞 1 格宽。屋里的家具写在这里一起导出（布局 JSON 的 furniture）：有图的直接用（assets/map_interior/ 的旧家具、店面件，
# 和风格多样化新家具 sv:<编号>），还没画的用色块占位（同样的占地、碰撞和位置，以后换图不用挪）；挡路的家具格记成 “L”。
# 村民家里的东西都只能看（build_room_art.gd 摆成没有物品编号的摆设），不能拾取、破坏、移动。
# 屋里的点位给村民日程、好感剧情用：沿用原来的名字（家里、灶台前、柜台后、柜台前……），每人加“床边·<名字>”（两层的在二楼）。
# 用法：python -X utf8 tools/art/map_grid/maps_interiors.py → tools/art/map_grid/layouts/room_*.json，
# 再 Godot_console --headless --path . --script res://tools/art/map_grid/build_graybox.gd -- layout=…（不给就全部），然后 build_room_art.gd。
import json
from pathlib import Path
import struct
from grid_layout import Grid, CATS, ROOT

WALK = {k for k, v in CATS.items() if v[3]}
OUT = ROOT / "tools" / "art" / "map_grid" / "layouts"

# 墙面、地板种类（map_defs.gd 的 WALLPAPERS、INDOOR_FLOORS；带 * 的还没画，先是色块占位图，见 prepare_room_art.gd placeholders）
EARTH, PLASTER, BOARDS, WASHI, KITCHEN, WHITE = "wall_earth", "wall_plaster", "wall_boards", "wall_washi", "wall_kitchen", "wall_white"
BRICK, CONCRETE, STRIPE, FLORAL, PINE_W, LOG_W = "wall_brick", "wall_concrete", "wall_stripe", "wall_floral", "wall_pine", "wall_log"   # *
RETRO, COASTAL, SHRINE, CAFE, GREY, KIDS, TIMBER = "wall_retro", "wall_coastal", "wall_shrine", "wall_cafe", "wall_grey", "wall_kids", "wall_timber"   # *
TATAMI, WOOD, DARK, DOMA, TILE = "floor_tatami_mat", "floor_wood_light", "floor_wood_dark", "floor_doma", "floor_tile_white"
CONC_F, BRICK_F, HERRING, PINE_F, CHECKER = "floor_concrete", "floor_brick", "floor_herringbone", "floor_pine", "floor_checker"   # *
LINO, OLDPLANK, CORK, LOG_F, CARPET = "floor_lino", "floor_oldplank", "floor_cork", "floor_log", "floor_carpet"   # *


def _png_size(art):
    """assets/map_interior/ 下一张图的宽高（源像素；只读 PNG 文件头）。"""
    with open(ROOT / "assets" / "map_interior" / f"{art}.png", "rb") as f:
        head = f.read(24)
    return struct.unpack(">II", head[16:24])


def _half(v):
    """同 build_room_art.gd 的 roundi(宽 / 2)：图的锚点是底边正中。"""
    return int(v / 2.0 + 0.5)


class Room:
    def __init__(self, key, name, x, y, w, h, wall, floor):
        self.key, self.name, self.x, self.y, self.w, self.h, self.wall, self.floor = key, name, x, y, w, h, wall, floor
        self.beam = y - 3   # 后墙墙顶那一排（最上一排房间是地图外的 -1）

    def has(self, x, y):
        return self.x <= x < self.x + self.w and self.y <= y < self.y + self.h


class House:
    """一张室内图。rows：从上到下每排房间 [(高, [(代号, 名字, 宽, 墙面, 地板), …]), …]，每排总宽要一样。
    out=(外面那扇门的名字, 外面的图)：大门在最下面一排正中（一楼才有）。"""

    def __init__(self, map_id, title, rows, out=None):
        widths = [sum(r[2] for r in rooms) + len(rooms) - 1 for _, rooms in rows]
        assert len(set(widths)) == 1, (map_id, widths)
        self.W = widths[0] + 2
        self.r, y = {}, 2
        for i, (h, rooms) in enumerate(rows):
            x = 1
            for key, name, w, wall, floor in rooms:
                self.r[key] = Room(key, name, x, y, w, h, wall, floor)
                x += w + 1
            y += h + 3
        self.H = y - 3 + 1
        self.id, self.title = map_id, title
        g = self.g = Grid(map_id, title, self.W, self.H, area="town")
        g.rect("#", 0, 0, self.W, self.H)
        for R in self.r.values():
            g.rect("_", R.x, R.y, R.w, R.h)
        self.furn, self.gaps, self.keep, self.stair_cells = [], [], set(), set()
        self.start = None
        walls = {R.wall for R in self.r.values()}
        floors = {R.floor for R in self.r.values()}
        assert len(walls) <= 4 and len(floors) <= 4, (map_id, walls, floors)   # 房间层最多 4 种墙、4 种地（map_defs.gd ROOMS）
        if out:
            door_text, area = out
            ex = self.W // 2
            assert any(R.has(ex, self.H - 2) for R in self.r.values()), (map_id, "大门进来没有房间")
            g.cell("o", ex, self.H - 1)
            g.exits.append({"at": [ex, self.H - 1], "size": [1, 1], "to": area, "text": "出门", "arrive": [ex + 0.5, self.H - 1.5],
                            "point": door_text + "门口", "arrive_name": "进门"})
            self.keep.add((ex, self.H - 2))
            self.start = (ex, self.H - 2)

    # ---------- 格局 ----------
    def door(self, a, b, at=None):
        """两间房之间开门洞：左右相邻的在竖墙上（默认最前一排），上下两排的在横墙上（at 是格 x，默认重叠部分正中）。"""
        A, B = self.r[a], self.r[b]
        if A.y == B.y:
            if A.x > B.x:
                A, B = B, A
            wx = A.x + A.w
            assert B.x == wx + 1, (self.id, a, b)
            yy = at if at is not None else A.y + min(A.h, B.h) - 1
            cells, inside = [(wx, yy)], [(wx - 1, yy), (wx + 1, yy)]
        else:
            if A.y > B.y:
                A, B = B, A
            assert B.y - 3 == A.y + A.h, (self.id, a, b, "不是上下相邻的两排")
            lo, hi = max(A.x, B.x), min(A.x + A.w, B.x + B.w) - 1
            xx = at if at is not None else (lo + hi) // 2
            assert lo <= xx <= hi, (self.id, a, b, xx, lo, hi)
            cells, inside = [(xx, B.y - 3 + i) for i in range(3)], [(xx, A.y + A.h - 1), (xx, B.y)]
        for c in cells:
            self.g.cell("_", *c)
            self.gaps.append(list(c))
        for c in inside:
            assert c not in self.stair_cells, (self.id, a, b, "门洞正对楼梯口")
            self.keep.add(c)

    def stairs(self, key, dx, to, up):
        """楼梯（2 格宽，靠后墙）：走上去就换到另一层，落在那边楼梯口正下方。"""
        R = self.r[key]
        x, y = R.x + dx, R.y
        for c in [(x, y), (x + 1, y)]:
            assert self.g.g[c[1]][c[0]] == "_" and c not in self.keep, (self.id, "楼梯", c)
            self.g.cell("o", *c)
            self.stair_cells.add(c)
        here, there = ("楼梯下", "楼梯上") if up else ("楼梯上", "楼梯下")
        self.g.exits.append({"at": [x, y], "size": [2, 1], "to": to, "text": "上楼" if up else "下楼", "arrive": [x + 1.0, y + 1.5],
                             "point": there, "arrive_name": here})
        self.keep.update({(x, y + 1), (x + 1, y + 1)})
        self.furn.append(["stair", "上楼" if up else "下楼", x, y, 2, 1])
        if self.start is None:
            self.start = (x + 1, y + 1)

    def spot(self, key, name, dx, dy):
        R = self.r[key]
        x, y = R.x + dx, R.y + dy
        assert R.has(x, y), (self.id, name)
        self.g.spots[name] = [x + 0.5, y + 0.5]
        self.keep.add((x, y))

    # ---------- 家具 ----------
    def _cells(self, key, dx, dy, w, h, what):
        R = self.r[key]
        x, y = R.x + dx, R.y + dy
        assert dx >= 0 and dy >= 0 and dx + w <= R.w and dy + h <= R.h, (self.id, key, what, "出了房间")
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                assert self.g.g[yy][xx] == "_", (self.id, key, what, (xx, yy), "这格已经有东西")
                assert (xx, yy) not in self.keep, (self.id, key, what, (xx, yy), "压到门洞、楼梯口、到达点或点位")
                self.g.cell("L", xx, yy)
        return x, y

    def f(self, key, art, dx, dy, w=1, h=1):
        """有图的家具（脚在占的格下沿正中）。"""
        x, y = self._cells(key, dx, dy, w, h, art)
        self.furn.append(["f", art, x, y, w, h])

    def ph(self, key, label, dx, dy, w=1, h=1, kind="柜"):
        """还没画的家具：色块占位（kind 定颜色和高矮：床、柜、桌、椅、专属、厨、家电、植物、杂物）。"""
        x, y = self._cells(key, dx, dy, w, h, label)
        self.furn.append(["ph", label, x, y, w, h, kind])

    def w(self, key, art, dcx, rel):
        """挂在这间后墙上的（底边离墙顶 rel 格；窗 2.35、钟 1.6）。"""
        R = self.r[key]
        self.furn.append(["w", art, R.x + dcx, R.beam + rel])

    def wph(self, key, label, dcx, rel, w=1.0, h=1.0, kind="墙饰"):
        R = self.r[key]
        self.furn.append(["wph", label, R.x + dcx, R.beam + rel, w, h, kind])

    def r_(self, key, art, dcx, dcy):
        """平铺在地上的（地毯），不挡路。"""
        R = self.r[key]
        self.furn.append(["r", art, R.x + dcx, R.y + dcy])

    def on(self, key, art, base, dcx, dfy, lift=None):
        """摆在下面那件家具顶上的小东西。"""
        R = self.r[key]
        self.furn.append(["on", art, base, R.x + dcx, R.y + dfy] + ([lift] if lift is not None else []))

    def p(self, key, art, dcx, dfy):
        """地上的小件（坐垫），不挡路。"""
        R = self.r[key]
        self.furn.append(["p", art, R.x + dcx, R.y + dfy])

    def chair(self, key, art, table, dx, dy, w, h, xy, over=True):
        """摆在桌边的椅凳（2026-11-16 桌椅拆开单画，清单 docs/art/座位家具拆分_20261116.md）：单独一件、不占格、不挡路
        （收在桌子占的格里），座位系统按图认（config/seats.json）、能拉出来。table 是那张桌子的图，占 (dx, dy, w, h)；
        xy 是椅凳图左上角在桌子画布里的位置（源像素，assets/map_interior/seating/seating.json 的收进位置）；
        over：画在桌子前面（脚底排在桌子脚底之后），不是就画在桌子后面。"""
        R = self.r[key]
        tw, th = _png_size(table)
        cw, ch = _png_size(art)
        tx, ty = (R.x + dx + w / 2.0) * 16.0, (R.y + dy + h) * 16.0 - 0.5   # 桌子脚底（build_room_art.gd 的摆法）
        fx = tx + (xy[0] + _half(cw) - _half(tw)) / 4.0
        fy = ty + (xy[1] + ch - th) / 4.0
        fy = min(max(fy, ty + 0.02), ty + 1.0) if over else min(fy, ty - 0.02)   # 脚底留在桌子那一排格里（座位按脚底认格）
        self.furn.append(["p", art, round(fx / 16.0, 5), round(fy / 16.0, 5)])

    def group(self, key, what, dx, dy, canvas, items):
        """一格里摆几件拆开的小件（椅凳、边几、收音机；原来合画成一张图的）：这一格照常挡路，每件单独一张图、不另占格。
        canvas 是原来那张合画图的宽高（底边正中在这格下沿正中），items: [(图, (x, y) 左上角在原图里的位置, 排法)]：
        排法 None 按自己的脚底和别的东西排前后；"top" 是摆在椅面上的小东西（靠垫、收音机）：排在这一格各件的前面，有人坐下时被人盖住。"""
        x, y = self._cells(key, dx, dy, 1, 1, what)
        self.furn.append(["cell", what, x, y, 1, 1])
        bx, by = (x + 0.5) * 16.0, (y + 1) * 16.0 - 0.5
        placed = []
        for art, xy, order in items:
            w, h = _png_size(art)
            fx = bx + (xy[0] + _half(w) - _half(canvas[0])) / 4.0
            fy = min(by + (xy[1] + h - canvas[1]) / 4.0, by + 0.5)
            placed.append([art, fx, fy, order])
        front = max(fy for _, _, fy, order in placed if order != "top") + 0.02
        for art, fx, fy, order in placed:
            self.furn.append(["p", art, round(fx / 16.0, 5), round(fy / 16.0, 5)] + ([round(front / 16.0, 5)] if order == "top" else []))

    # ---------- 常用的一组 ----------
    def kitchen(self, key, back, table, chairs=("sv:f01_02_right", "sv:f01_02_left"), table_art="sv:f01_01", stove=None):
        """厨房兼餐厅：back 是靠后墙的 [(dx, 图), …]（灶台前的点位在 stove 那格前面），table=(dx, dy) 是两格饭桌，左右各一把椅子。"""
        for dx, art in back:
            if art.startswith("ph:"):
                self.ph(key, art[3:], dx, 0, kind="专属" if "*" in art else "厨")
            else:
                self.f(key, art, dx, 0)
        if stove is not None:
            self.spot(key, "灶台前", stove, 1)
        tx, ty = table
        self.f(key, table_art, tx, ty, 2, 1)
        self.f(key, chairs[0], tx - 1, ty)
        self.f(key, chairs[1], tx + 2, ty)

    def rooms_out(self):
        return [{"key": R.key, "name": R.name, "rect": [R.x, R.y, R.w, R.h], "wall": R.wall, "floor": R.floor, "beam": R.beam}
                for R in self.r.values()]

    def done(self):
        g = self.g
        sx, sy = self.start
        seen, todo = {(sx, sy)}, [(sx, sy)]
        while todo:
            x, y = todo.pop()
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < g.w and 0 <= ny < g.h and (nx, ny) not in seen and g.g[ny][nx] in WALK:
                    seen.add((nx, ny))
                    todo.append((nx, ny))
        for name, (px, py) in g.spots.items():
            assert (int(px), int(py)) in seen and g.g[int(py)][int(px)] in WALK, f"{g.id} 的点“{name}”走不到"
        bad = [(x, y) for y in range(g.h) for x in range(g.w) if g.g[y][x] in WALK and (x, y) not in seen]
        assert not bad, f"{g.id} 有走不到的地面 {bad[:6]}"
        g.export(self.start, [], png=False)
        path = OUT / f"{self.id}.json"
        data = json.loads(path.read_text(encoding="utf-8"))
        if hasattr(self, "scale_profile"):
            data["scale_profile"] = self.scale_profile
        data["rooms"] = self.rooms_out()
        data["gaps"] = self.gaps
        data["furniture"] = self.furn
        path.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
        print("ok", self.id, self.title, f"{self.W}×{self.H}", "点位", "、".join(g.spots))


def two_floor(map_id, title, door, area, rows1, rows2, stair1, stair2):
    """两层：一楼、二楼各一张图；stair1/stair2 = (房间代号, dx)，两边楼梯口 x 对齐。"""
    a = House(map_id, title, rows1, (door, area))
    b = House(map_id + "_2f", title + "·二楼", rows2)
    a.stairs(stair1[0], stair1[1], map_id + "_2f", True)
    b.stairs(stair2[0], stair2[1], map_id, False)
    assert a.r[stair1[0]].x + stair1[1] == b.r[stair2[0]].x + stair2[1], (map_id, "上下楼梯口没对齐")
    return a, b


# ---------- 2026-11-17 室内重设计：按平面图的绝对坐标摆（任意矩形、L 形、竖长房间） ----------
# 用户：“现在室内长得都一样，都是正正方方的……走进去得有客厅、有家具、还有厨房之类的”，“每个人的房子都不一样”。
# 平面图 art_work/interior_redo_20261117/plans.json（主管审过的草图）：房间可以是几个矩形拼成（L 形客厅）、竖长厨房，
# 门洞按图给（横墙 3 格竖着，竖墙 1 格）。房间上方 3 排是墙（墙顶 1 + 墙面 2）；同一间房上下拼着的那几列不画墙。
# 门的样子（主管 11-17）：客厅和厨房之间是没门的开口或吧台，卧室是拉门（卧室门系统），浴室、洗手间是小门（同一套门，谁都能进），
# 玄关、店面这些土间地面比屋里低一级，门洞前摆台阶；杂货店茶之间和店面之间挂暖帘（贴在门洞上，人走过去）。
PLANS_20261117 = ROOT / "art_work" / "interior_redo_20261117" / "plans.json"


class FRoom(Room):
    def __init__(self, key, name, rects, wall, floor):
        x, y, w, h = rects[0]
        super().__init__(key, name, x, y, w, h, wall, floor)
        self.rects = [tuple(r) for r in rects]

    def has(self, x, y):
        return any(X <= x < X + W and Y <= y < Y + H for X, Y, W, H in self.rects)


class FreeHouse(House):
    """一张室内图，房间、门洞、楼梯、点位照平面图（绝对格坐标）；styles：{房间代号: (墙面, 地板)}。
    家具、挂件、点位的坐标都是整张图的格坐标（House 的 dx、dy 在这里就是 x、y）。"""

    def __init__(self, fl, title, styles, out=None):
        self.W, self.H = fl["size"]
        self.id, self.title = fl["id"], title
        self.r = {r["key"]: FRoom(r["key"], r["name"], r["rects"], *styles[r["key"]]) for r in fl["rooms"]}
        g = self.g = Grid(self.id, title, self.W, self.H, area="town")
        g.rect("#", 0, 0, self.W, self.H)
        for R in self.r.values():
            for rect in R.rects:
                g.rect("_", *rect)
        self.furn, self.gaps, self.keep, self.stair_cells = [], [], set(), set()
        self.start = None
        assert max(len({r.wall for r in self.r.values()}), len({r.floor for r in self.r.values()})) <= 8, (self.id, "墙地超过 8 种")
        for x, y in fl.get("doors", []):
            g.cell("_", x, y)
            self.gaps.append([x, y])
        for x, y in fl.get("doors", []):
            for c in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if self.room_at(*c):
                    self.keep.add(c)
        if out:
            door_text, area = out
            ex, ey = fl["exit"]
            assert self.room_at(ex, ey - 1), (self.id, "大门进来没有房间")
            g.cell("o", ex, ey)
            g.exits.append({"at": [ex, ey], "size": [1, 1], "to": area, "text": "出门", "arrive": [ex + 0.5, ey - 0.5],
                            "point": door_text + "门口", "arrive_name": "进门"})
            self.keep.add((ex, ey - 1))
            self.start = (ex, ey - 1)
        for name, (x, y) in fl.get("spots", {}).items():
            assert self.room_at(x, y), (self.id, name)
            g.spots[name] = [x + 0.5, y + 0.5]
            self.keep.add((x, y))

    def room_at(self, x, y):
        return next((R for R in self.r.values() if R.has(x, y)), None)

    def _top(self, key, x):
        """这间房在第 x 列最上面那格的 y（挂墙上的东西按这一列的墙算）。"""
        R = self.r[key]
        return min(y for y in range(self.H) if R.has(int(x), y))

    def stairs_at(self, key, x, y, to, up):
        for c in [(x, y), (x + 1, y)]:
            assert self.r[key].has(*c) and self.g.g[c[1]][c[0]] == "_" and c not in self.keep, (self.id, "楼梯", c)
            self.g.cell("o", *c)
            self.stair_cells.add(c)
        here, there = ("楼梯下", "楼梯上") if up else ("楼梯上", "楼梯下")
        self.g.exits.append({"at": [x, y], "size": [2, 1], "to": to, "text": "上楼" if up else "下楼", "arrive": [x + 1.0, y + 1.5],
                             "point": there, "arrive_name": here})
        self.keep.update({(x, y + 1), (x + 1, y + 1)})
        self.furn.append(["stair", "上楼" if up else "下楼", x, y, 2, 1])
        if self.start is None:
            self.start = (x + 1, y + 1)

    def _cells(self, key, x, y, w, h, what):
        R = self.r[key]
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                assert R.has(xx, yy), (self.id, key, what, (xx, yy), "出了房间")
                assert self.g.g[yy][xx] == "_", (self.id, key, what, (xx, yy), "这格已经有东西")
                assert (xx, yy) not in self.keep, (self.id, key, what, (xx, yy), "压到门洞、楼梯口、到达点或点位")
                self.g.cell("L", xx, yy)
        return x, y

    def w(self, key, art, cx, rel):
        self.furn.append(["w", art, cx, self._top(key, cx) - 3 + rel])

    def wph(self, key, label, cx, rel, w=1.0, h=1.0, kind="墙饰"):
        self.furn.append(["wph", label, cx, self._top(key, cx) - 3 + rel, w, h, kind])

    def r_(self, key, art, cx, cy):
        self.furn.append(["r", art, cx, cy])

    def on(self, key, art, base, cx, fy, lift=None):
        self.furn.append(["on", art, base, cx, fy] + ([lift] if lift is not None else []))

    def p(self, key, art, fx, fy):
        self.furn.append(["p", art, fx, fy])

    def chair(self, key, art, table, x, y, w, h, xy, over=True):
        R = self.r[key]
        super().chair(key, art, table, x - R.x, y - R.y, w, h, xy, over)

    def rooms_out(self):
        """每个矩形按列分段：上面一格还是同一间房的那几列不画墙（beam = 房间顶），其余上方 3 排是墙。"""
        out = []
        for R in self.r.values():
            for X, Y, W, H in R.rects:
                x = X
                while x < X + W:
                    joined = R.has(x, Y - 1)
                    x2 = x
                    while x2 < X + W and R.has(x2, Y - 1) == joined:
                        x2 += 1
                    out.append({"key": R.key, "name": R.name, "rect": [x, Y, x2 - x, H], "wall": R.wall, "floor": R.floor,
                                "beam": Y if joined else Y - 3})
                    x = x2
        return out


def free_house(plan_key, floor_id, title, styles, out=None):
    plan = json.loads(PLANS_20261117.read_text(encoding="utf-8"))[plan_key]
    fl = next(f for f in plan["floors"] if f["id"] == floor_id)
    h = FreeHouse(fl, title, styles, out)
    for x, y, _w, word in fl.get("stairs", []):
        up = word == "上楼"
        other = floor_id + "_2f" if up else floor_id[:-3]
        h.stairs_at(next(R.key for R in h.r.values() if R.has(x, y)), x, y, other, up)
    return h


BUILD = []


def building(fn):
    BUILD.append(fn)
    return fn


# ====================================================================== 住家
@building
def asakura():
    a, b = two_floor("room_asakura", "朝仓家", "朝仓家", "misake",
                     [(5, [("A", "客间", 10, SHRINE, TATAMI), ("B", "正臣卧室", 6, WASHI, TATAMI)]),
                      (5, [("C", "厨房兼餐厅", 7, EARTH, WOOD), ("H", "玄关", 9, EARTH, DOMA)])],
                     [(5, [("D", "直央房间", 8, WASHI, TATAMI), ("E", "千夏房间", 8, WASHI, TATAMI)]),
                      (2, [("H", "走廊", 17, WASHI, DARK)])], ("H", 5), ("H", 13))
    a.door("A", "B"); a.door("A", "H", 10); a.door("B", "H", 16); a.door("C", "H"); a.door("A", "C", 3)
    a.spot("A", "家里", 5, 4); a.spot("C", "饭桌", 2, 4)
    a.f("A", "f_teacab", 0, 0); a.f("A", "sv:f01_03", 7, 0, 2, 1); a.f("A", "f_shrine", 9, 0)
    a.f("A", "sv:f01_01", 3, 2, 2, 1); a.f("A", "sv:f01_01", 5, 2, 2, 1)
    for cx in (3.6, 5.0, 6.4):
        a.p("A", "f_cushion", cx, 3.95)
    a.w("A", "f_scroll", 2.5, 1.6); a.w("A", "window_shoji", 5.0, 2.35); a.wph("A", "笑脸团扇", 8.5, 2.1, 0.8, 0.8, "专属")
    a.f("B", "sv:f01_04", 0, 0, 2, 2); a.f("B", "f_wardrobe", 5, 0); a.ph("B", "榧木棋盘桌", 3, 2, kind="专属")
    a.spot("B", "床边·朝仓正臣", 2, 2); a.w("B", "f_calendar", 3.5, 1.95)
    a.kitchen("C", [(0, "f_cupboard"), (1, "f_fridge"), (3, "ph:七轮小炭炉*"), (4, "f_kamado"), (5, "f_sink"), (6, "f_ricejar")], (2, 3), stove=4)
    a.wph("C", "旧围裙挂钩", 6.0, 1.9, 0.7, 0.8, "专属")
    a.f("H", "f_coatrack", 3, 0); a.f("H", "f_basket", 4, 0); a.f("H", "f_rubberplant", 8, 0); a.ph("H", "鞋柜", 1, 4, 2, 1)
    a.wph("H", "浴室门", 2.5, 2.35, 0.9, 1.6, "门")
    b.door("D", "H", 4); b.door("E", "H", 12)
    b.f("D", "sv:f01_04", 0, 0, 2, 2); b.ph("D", "禰宜装束衣架", 3, 0, kind="专属"); b.ph("D", "修棋盘工作台", 5, 0, 2, 1, "专属")
    b.ph("D", "棋谱书柜", 7, 0, kind="专属"); b.spot("D", "床边·朝仓直央", 2, 2); b.w("D", "window_shoji", 4.5, 2.35)
    b.f("E", "sv:f04_04", 6, 0, 2, 2); b.ph("E", "纸玩具展示架", 0, 0, kind="专属"); b.ph("E", "巫女服衣架", 1, 0, kind="专属")
    b.ph("E", "恶作剧道具箱", 3, 3, kind="专属"); b.spot("E", "床边·朝仓千夏", 5, 1); b.w("E", "window_shoji", 3.5, 2.35)
    b.f("H", "f_rubberplant", 12, 0)
    return a, b


@building
def kuze():
    a = House("room_kuze", "神官住处",
              [(5, [("A", "守一卧室", 5, EARTH, TATAMI), ("B", "围炉间", 9, EARTH, TATAMI), ("C", "小澄卧室", 5, EARTH, TATAMI)]),
               (4, [("D", "储物间", 5, EARTH, DOMA), ("E", "土间", 9, EARTH, DOMA), ("F", "厨房", 5, EARTH, DOMA)])], ("神官住处", "misake"))
    a.door("A", "B"); a.door("B", "C"); a.door("E", "B", 11); a.door("D", "E"); a.door("E", "F")
    a.spot("B", "家里", 2, 4); a.spot("A", "床边·久世守一", 1, 2); a.spot("C", "床边·久世小澄", 1, 2)
    a.f("A", "npc/ni_g_bedroom_1_4", 0, 1, 1, 2)   # 单人被褥（2026-11-16 补床：原来卧室里没床）
    a.f("A", "closet", 0, 0, 2, 1); a.w("A", "prop_knots", 3.5, 2.1); a.ph("A", "解绳结小桌", 3, 2, kind="专属")
    a.f("B", "f_irori", 3, 1, 3, 2); a.ph("B", "干果晾架", 0, 0, 2, 1, "专属"); a.f("B", "f_shrine", 4, 0)
    a.group("B", "观棋小凳和旧棋盘", 7, 3, (61, 35), [("seating/kuze_board_table", (27, 1), None), ("seating/kuze_board_stool", (-1, 4), None)]); a.w("B", "window_shoji", 6.5, 2.35); a.wph("B", "折纸鸟吊饰", 2.5, 1.9, 1.2, 0.7, "专属")
    a.f("C", "sv:f01_04", 3, 0, 2, 2); a.ph("C", "鸟叫图鉴书柜", 0, 0, kind="专属"); a.ph("C", "折纸机关桌", 1, 0, 2, 1, "专属")
    a.group("C", "窗边望鸟椅", 4, 3, (61, 78), [("seating/armchair_chair_down", (5, 23), None), ("seating/armchair_binocular_table", (41, 37), None)]); a.w("C", "window_shoji", 2.0, 2.35)
    a.ph("D", "怪名字收纳柜", 0, 0, 2, 1, "专属"); a.f("D", "f_basket", 2, 0); a.ph("D", "旧物木箱", 3, 0, 2, 1, "杂物")
    a.f("E", "f_coatrack", 0, 0); a.ph("E", "采集篮", 1, 0, kind="杂物"); a.f("E", "f_basket", 7, 0)
    a.f("F", "f_kamado", 1, 0); a.f("F", "f_ricejar", 2, 0); a.f("F", "f_cupboard", 3, 0); a.f("F", "f_sink", 4, 0)
    a.spot("F", "灶台前", 1, 1); a.w("F", "prop_persimmons", 0.6, 2.2)
    return (a,)


@building
def mayor():
    a, b = two_floor("room_mayor", "村长家", "村长家", "sakurazaka",
                     [(5, [("A", "洋式客厅", 9, STRIPE, HERRING), ("B", "书房", 6, STRIPE, DARK)]),
                      (5, [("C", "厨房兼餐厅", 7, KITCHEN, TILE), ("H", "门厅", 8, STRIPE, HERRING)])],
                     [(5, [("D", "夫妻卧室", 9, FLORAL, HERRING), ("E", "手工间", 6, FLORAL, WOOD)]),
                      (2, [("H", "走廊", 16, STRIPE, HERRING)])], ("H", 5), ("H", 13))
    a.door("A", "B"); a.door("A", "H", 9); a.door("B", "H", 13); a.door("C", "H")
    a.spot("A", "家里", 4, 4)
    a.f("A", "f_tv_color", 0, 0); a.f("A", "sv:D17", 1, 0); a.f("A", "f_grandclock", 7, 0); a.ph("A", "沙发", 2, 3, 3, 1, "椅")
    a.group("A", "球赛收音机座椅", 6, 2, (61, 74), [("seating/mayor_chair_down", (0, 0), None), ("seating/mayor_cushion", (10, 20), "top"), ("seating/mayor_radio", (31, 24), "top")]); a.r_("A", "f_rug_rect", 4.0, 3.4)
    a.w("A", "prop_pennant", 3.5, 1.8); a.w("A", "window_glass", 5.5, 2.35)
    a.f("B", "sv:f02_02", 0, 0, 2, 1); a.f("B", "sv:f02_01_up", 0, 1); a.on("B", "sv:f02_06", "sv:f02_02", 1.6, 1.0)
    a.ph("B", "铁皮玩具玻璃柜", 2, 0, 2, 1, "专属"); a.f("B", "sv:f02_03", 4, 0, 2, 1); a.wph("B", "修庙计划图板", 3.0, 2.0, 1.4, 0.8, "专属")
    a.kitchen("C", [(0, "f_fridge"), (1, "f_cupboard"), (3, "f_kamado"), (4, "f_sink"), (6, "f_teacab")], (2, 3),
              ("sv:f02_01_right", "sv:f02_01_left"), "sv:f03_02", stove=3)
    a.spot("C", "饭桌", 3, 4)
    a.f("H", "f_coatrack", 7, 0); a.ph("H", "鞋柜", 1, 4, 2, 1); a.wph("H", "浴室门", 2.5, 2.35, 0.9, 1.6, "门")
    b.door("D", "H", 7); b.door("E", "H", 12)
    b.f("D", "f_bed", 0, 0, 2, 2); b.f("D", "sv:f02_05", 2, 0, 2, 2); b.f("D", "seating/dresser", 6, 0); b.chair("D", "seating/dresser_stool", "seating/dresser", 6, 0, 1, 1, (14, 72)); b.f("D", "f_wardrobe", 7, 0)
    b.f("D", "sv:D17", 8, 0); b.spot("D", "床边·藤野宗平", 0, 2); b.spot("D", "床边·藤野春枝", 4, 2); b.w("D", "window_glass", 5.5, 2.35)
    b.ph("E", "脚踏缝纫机", 0, 0, 2, 1, "专属"); b.ph("E", "布头小收纳架", 2, 0, kind="专属"); b.f("E", "f_basket", 5, 0)
    b.ph("E", "拼布靠垫堆", 3, 0, kind="专属"); b.w("E", "window_glass", 3.5, 2.35)
    b.f("H", "f_rubberplant", 0, 0)
    _extras_20261117("mayor", a, b)
    return a, b


# 2026-11-17 村民室内特色物（用户 11-16：性格和个人的爱好放在房间里；方案 docs/art/村民室内特色物_20261117.md）。
# 每户在原来的专属物件之外，往空处加桌面小物（on，摆在家具顶上）、墙上挂件（wph）、地上物件（ph，占 1 格靠墙）、地上平放的小件（p，不挡路）。
# 图在 assets/map_interior/npc/ni_x17_<编号>.png；ph、wph 按名字查图（index.json），p、on 直接写图名。不动原来的家具、床、站位。
EXTRAS_20261117 = {
    "smithy": [
        ("b", "wph", "D", "做坏的旧锤子", 2.5, 2.0, 0.9, 0.8), ("b", "ph", "D", "整齐的工具箱", 2, 0),
        ("b", "on", "E", "npc/ni_x17_s03", "npc/ni_f08_smithy_1_1", 0.6, 1.0), ("b", "on", "E", "npc/ni_x17_s04", "npc/ni_f08_smithy_1_1", 1.5, 1.0),
        ("b", "wph", "E", "自己的订单", 2.6, 2.0, 0.7, 0.8),
        ("b", "on", "F", "npc/ni_x17_s06", "npc/ni_f08_smithy_2_1", 0.5, 1.0), ("b", "ph", "F", "螺丝齿轮铁皮箱", 3, 2), ("b", "wph", "F", "试做的挂钩", 2.9, 2.0, 1.0, 0.8),
        ("b", "on", "G", "npc/ni_x17_s09", "sv:f01_01", 2.0, 3.0),
    ],
    "clinic": [
        ("a", "on", "B", "npc/ni_x17_c01", "clinic_exam", 5.45, 3.0, 9.0), ("a", "wph", "B", "诊察室风铃", 4.8, 1.9, 0.5, 0.8),
        ("b", "p", "E", "npc/ni_x17_c03", 1.0, 1.9), ("b", "on", "E", "npc/ni_x17_c04", "npc/ni_f06_clinic_2_1", 2.5, 1.0),
        ("b", "on", "F", "npc/ni_x17_c05", "npc/ni_f06_clinic_1_4", 5.5, 1.0),
        ("b", "on", "G", "npc/ni_x17_c06", "npc/ni_f06_clinic_1_3", 1.0, 1.0), ("b", "ph", "G", "没装好的发声玩具", 4, 3),
        ("b", "wph", "G", "旧广播节目表", 3.9, 2.0, 0.9, 0.8),
    ],
    "mayor": [
        ("a", "on", "B", "npc/ni_x17_m01", "sv:f02_02", 0.5, 1.0), ("a", "on", "B", "npc/ni_x17_m02", "sv:f02_02", 1.1, 1.0),
        ("a", "on", "B", "npc/ni_x17_m03", "sv:f02_03", 4.7, 1.0),
        ("b", "on", "D", "npc/ni_x17_m05", "seating/dresser", 6.5, 1.0),
        ("b", "p", "E", "npc/ni_x17_m06", 1.0, 1.9), ("b", "wph", "E", "做好的布头收纳袋", 1.0, 2.0, 1.2, 0.8),
    ],
}


def _extras_20261117(key, a, b):
    for floor, kind, room, *args in EXTRAS_20261117.get(key, []):
        m = a if floor == "a" else b
        if kind == "ph":
            m.ph(room, args[0], args[1], args[2], kind="专属")
        elif kind == "wph":
            m.wph(room, args[0], args[1], args[2], args[3], args[4], "专属")
        elif kind == "p":
            m.p(room, args[0], args[1], args[2])
        elif kind == "on":   # 第 5 项（可选）手给的高度：高的家具（诊察床连帘子）自动算会浮到顶上
            m.on(room, args[0], args[1], args[2], args[3], args[4] if len(args) > 4 else None)

@building
def grocery():
    # 2026-11-17 重设计：一楼前店后家（店面土间、茶之间挂暖帘、厨房餐区、洗手间、楼梯间），二楼四间卧室按人分大小（叶太最小）、走廊尽头晾衣角。
    a = free_house("grocery", "room_grocery", "松原杂货店",
                   {"C": (BOARDS, DOMA), "L": (EARTH, TATAMI), "K": (KITCHEN, WOOD), "W": (KITCHEN, TILE), "A": (BOARDS, DOMA),
                    "H": (EARTH, WOOD)}, ("杂货店", "shop_street"))
    b = free_house("grocery", "room_grocery_2f", "松原杂货店·二楼",
                   {"D": (EARTH, TATAMI), "E": (EARTH, TATAMI), "F": (FLORAL, WOOD), "G": (KIDS, WOOD), "H": (EARTH, DARK)})
    # 店面
    a.f("A", "grocery_counter", 2, 12, 5, 1); a.on("A", "npc/ni_x17_g14", "grocery_counter", 5.6, 13.0)
    for x in (11, 14):
        for j in range(3):
            a.f("A", "grocery_shelf_a" if (x + j) % 2 == 1 else "grocery_shelf_b", x, 11 + j)
    a.f("A", "f_fridge", 1, 14); a.ph("A", "明信片转架", 8, 11, kind="杂物"); a.f("A", "sv:f06_05", 15, 14); a.on("A", "sv:D02", "sv:f06_05", 15.5, 15.0)
    a.wph("A", "配色包装样本墙", 6.0, 2.0, 2.0, 0.9, "专属")
    a.w("A", "f_noren", 9.5, 2.6)                 # 茶之间门口的暖帘（贴在门洞上，人从下面走过）
    a.r_("A", "genkan_step_stone", 9.5, 10.55)    # 店面土间上茶之间的踏脚石
    # 仓库
    a.ph("C", "旧盒子拼墙", 1, 2, 2, 1, "专属"); a.ph("C", "废料再利用箱", 4, 2, kind="专属"); a.ph("C", "米袋堆", 1, 5, kind="杂物")
    a.wph("C", "进货清单夹板", 3.5, 2.0, 1.2, 0.8, "专属")
    # 茶之间（一家人吃完饭坐的地方：暖桌、电视、神龛）
    a.f("L", "f_tv_bw", 6, 2); a.f("L", "f_shrine", 11, 2); a.f("L", "f_teacab", 12, 2); a.on("L", "f_radio", "f_teacab", 12.5, 3.0)
    a.f("L", "f_kotatsu", 8, 4, 3, 2)
    a.wph("L", "家务分工表", 7.5, 2.0, 1.0, 0.8, "专属"); a.wph("L", "脑筋题小黑板", 10.0, 2.0, 1.2, 0.8, "专属")
    # 厨房餐区（和茶之间是没门的开口）
    a.f("K", "f_kamado", 14, 2); a.f("K", "f_sink", 15, 2); a.f("K", "f_cupboard", 16, 2); a.f("K", "f_ricejar", 17, 2); a.f("K", "f_fridge", 18, 2)
    a.f("K", "sv:f01_01", 16, 4, 2, 1); a.f("K", "sv:f01_02_right", 15, 4); a.f("K", "sv:f01_02_left", 18, 4)
    # 洗手间
    a.f("W", "bath_toilet", 20, 2); a.f("W", "bath_washbasin", 22, 2); a.f("W", "towel_rack", 21, 2)
    # 楼梯间（后门：鞋柜、伞架）
    a.f("H", "shoe_shelf", 22, 14); a.f("H", "f_coatrack", 17, 15); a.f("H", "f_rubberplant", 22, 10)
    # 二楼（2026-11-17 主管：二楼太小，按一楼占地放大）：夫妻卧室最大，三个孩子各一间放得下床、桌、地毯，下面是带楼梯的起居走廊和晾衣角
    b.f("D", "closet", 1, 2, 2, 1); b.f("D", "seating/dresser", 4, 2); b.chair("D", "seating/dresser_stool", "seating/dresser", 4, 2, 1, 1, (14, 72)); b.f("D", "f_wardrobe", 5, 2); b.f("D", "sv:f01_03", 6, 2, 2, 1)
    b.group("D", "广播收音机和编织凳", 8, 2, (61, 54), [("seating/grocery_stool", (27, 24), None), ("seating/grocery_radio", (3, 3), "top")])
    b.ph("D", "双人被褥", 1, 5, 2, 2, "床"); b.f("D", "sv:f01_05", 9, 2)
    b.on("D", "npc/ni_x17_g01", "seating/dresser", 4.5, 3.0); b.wph("D", "全家合照", 3.5, 2.0, 0.8, 0.7, "专属"); b.p("D", "npc/ni_x17_g03", 8.5, 7.9)
    # 晴人
    b.ph("E", "搭配试吃小桌", 11, 2, kind="专属"); b.f("E", "sv:f08_03", 12, 2, 2, 1); b.f("E", "sv:f08_04", 15, 2, 2, 2)
    b.ph("E", "懒人大坐垫", 11, 6, kind="椅"); b.ph("E", "小包装袋收集盒", 16, 6, kind="专属"); b.wph("E", "点心广告画", 14.0, 2.0, 1.0, 0.8, "专属")
    b.on("E", "npc/ni_x17_g06", "npc/ni_f04_grocery_1_5", 11.5, 3.0)
    # 莉央
    b.ph("F", "明信片册架", 18, 2, kind="专属"); b.ph("F", "好看不实用小物架", 19, 2, kind="专属"); b.f("F", "sv:f03_04", 21, 2, 2, 2)
    b.ph("F", "算筹题小桌", 18, 6, kind="专属"); b.on("F", "npc/ni_x17_g09", "npc/ni_f04_grocery_2_2", 18.5, 7.0)
    b.wph("F", "发夹软木板", 18.4, 2.0, 0.8, 0.7, "专属"); b.wph("F", "旅行明信片墙", 19.6, 2.0, 1.4, 0.8, "专属")
    # 叶太
    b.ph("G", "小虫观察箱架", 1, 11, kind="专属"); b.f("G", "f_toybox", 2, 11); b.ph("G", "虫图案小床", 4, 11, 2, 2, "专属")
    b.f("G", "seating/desk_ledger", 1, 13, 2, 1); b.chair("G", "seating/wood_chair_up", "seating/desk_ledger", 1, 13, 2, 1, (23, 68))
    b.ph("G", "装不下的大纸盒", 1, 15, kind="专属"); b.on("G", "npc/ni_x17_g11", "f_toybox", 2.5, 12.0)
    b.wph("G", "大虫画", 2.4, 2.0, 1.0, 0.8, "专属"); b.wph("G", "角色扮演挂钩", 6.0, 2.0, 0.9, 0.8, "专属"); b.p("G", "npc/ni_x17_g13", 4.5, 14.9)
    # 起居走廊（楼梯口和一楼对齐）、晾衣角
    b.f("H", "f_rubberplant", 8, 11); b.f("H", "f_bookshelf", 10, 11); b.f("H", "f_sewing", 12, 11); b.f("H", "f_plantstand", 16, 11)
    b.r_("H", "f_rug_rect", 13.0, 13.8); b.f("H", "f_basket", 22, 15)
    return a, b


@building
def restaurant():
    a, b = two_floor("room_restaurant", "花井餐馆", "餐馆", "shop_street",
                     [(4, [("K", "后厨", 9, KITCHEN, CHECKER), ("H", "楼梯间", 4, CAFE, WOOD), ("Z", "储藏", 5, CAFE, WOOD)]),
                      (7, [("A", "餐厅", 20, CAFE, WOOD)])],
                     [(5, [("C", "家用客厅", 6, RETRO, WOOD), ("D", "夫妻卧室", 5, EARTH, TATAMI), ("E", "结衣房间", 4, EARTH, TATAMI),
                           ("F", "悠的房间", 4, RETRO, WOOD)]),
                      (2, [("H", "走廊", 22, EARTH, DARK)])], ("H", 1), ("H", 11))
    a.door("K", "A", 1); a.door("H", "A", 14); a.door("Z", "A", 18); a.door("K", "H")
    a.f("A", "restaurant_counter", 1, 1, 8, 1); a.spot("A", "灶台后", 2, 0); a.spot("A", "柜台后", 7, 0); a.spot("A", "柜台前", 7, 2)
    for dx, dy in ((11, 2), (14, 2), (17, 2), (11, 4), (14, 4), (17, 4)):
        a.f("A", "seating/restaurant_table", dx, dy, 2, 1)
        for sx in (19, 68):   # 每张桌子南边两只木凳，朝桌子坐，往南拉出来
            a.chair("A", "seating/restaurant_stool", "seating/restaurant_table", dx, dy, 2, 1, (sx, 74))
    a.spot("A", "餐桌", 12, 3)
    for dx in (4, 5, 6, 8):   # 柜台南边 4 只吧台凳（2026-11-16 美术补图）：各占一格，都在木柜台前（柜台右端在第 9 列）；第 8 列是玩家买东西的“柜台前”，空着
        a.f("A", "seating/restaurant_bar_stool", dx, 2)
    a.f("A", "sv:f07_01_right", 2, 5); a.f("A", "sv:f07_02", 3, 5); a.f("A", "sv:f07_01_left", 4, 5)
    a.ph("A", "闲聊小茶几", 0, 3, kind="专属")
    a.w("A", "menu_board", 11.0, 1.9); a.w("A", "sv:D22", 15.5, 1.8); a.w("A", "window_shoji", 6.0, 2.35)
    a.wph("A", "手绘小菜单画板", 3.5, 2.0, 1.2, 0.8, "专属"); a.wph("A", "熟客常点菜单板", 8.5, 2.0, 1.2, 0.8, "专属")
    a.f("K", "f_kamado", 1, 0); a.ph("K", "汤锅灶", 2, 0, 2, 1, "厨"); a.f("K", "f_sink", 4, 0); a.f("K", "f_cupboard", 5, 0)
    a.f("K", "f_fridge", 6, 0); a.ph("K", "刀架和厚砧板", 7, 0, 2, 1, "专属"); a.spot("K", "灶台前", 1, 1)
    a.wph("H", "浴室门", 3.5, 2.35, 0.9, 1.6, "门")
    a.ph("Z", "米袋堆", 0, 0, kind="杂物"); a.f("Z", "f_basket", 1, 0); a.ph("Z", "酒箱", 3, 0, 2, 1, "杂物"); a.ph("Z", "账本柜", 4, 2, kind="专属")
    b.door("C", "H", 5); b.door("D", "H", 10); b.door("E", "H", 15); b.door("F", "H", 20)
    b.f("C", "f_cornercab", 0, 0); b.on("C", "f_radio", "f_cornercab", 0.5, 1.0); b.f("C", "sv:f04_03", 2, 0, 2, 1)
    b.ph("C", "纸牌桌", 2, 2, 2, 1, "专属"); b.f("C", "sv:f04_01_right", 1, 2); b.ph("C", "自制桌游棋盘", 0, 3, kind="专属")
    b.spot("C", "家里", 3, 4); b.wph("C", "球赛记分本", 4.5, 2.0, 0.9, 0.7, "专属")
    b.f("D", "f_bed", 0, 0, 2, 2); b.f("D", "sv:f04_04", 2, 0, 2, 2); b.f("D", "f_wardrobe", 4, 0)
    b.spot("D", "床边·花井庄吾", 0, 2); b.spot("D", "床边·花井佳乃", 3, 2)
    b.f("E", "sv:f03_04", 2, 0, 2, 2); b.ph("E", "试菜笔记架", 0, 0, kind="专属"); b.wph("E", "调味瓶收藏架", 1.0, 2.0, 0.9, 0.7, "专属")
    b.spot("E", "床边·花井结衣", 1, 2)
    b.f("F", "sv:f08_04", 2, 0, 2, 2); b.ph("F", "桌游柜", 0, 0, kind="专属"); b.ph("F", "菜单小图画桌", 0, 3, kind="专属")
    b.spot("F", "床边·花井悠", 1, 2)
    return a, b


@building
def clinic():
    a, b = two_floor("room_clinic", "诊所", "诊所", "sakurazaka",
                     [(4, [("B", "诊察室", 6, PLASTER, LINO), ("C", "处置室", 5, PLASTER, LINO), ("D", "侧屋厨房", 7, EARTH, WOOD)]),
                      (5, [("A", "候诊室", 20, PLASTER, WOOD)])],
                     [(5, [("E", "家用客厅", 7, GREY, WOOD), ("F", "夫妻卧室", 6, GREY, WOOD), ("G", "透的房间", 5, GREY, WOOD)]),
                      (2, [("H", "走廊", 20, GREY, WOOD)])], ("A", 18), ("H", 18))
    a.door("A", "B", 4); a.door("A", "C", 9); a.door("A", "D", 15)
    a.f("A", "clinic_counter", 1, 1, 4, 1); a.spot("A", "柜台后", 2, 0); a.spot("A", "柜台前", 2, 2)
    a.ph("A", "挂号文书柜", 0, 0, kind="专属"); a.f("A", "sv:f09_01", 9, 0); a.f("A", "sv:f09_01", 10, 0); a.f("A", "sv:f09_01", 11, 0)
    a.f("A", "sv:D16", 0, 4); a.f("A", "sv:D16", 13, 0); a.w("A", "eye_chart", 7.5, 2.0); a.w("A", "f_wallclock", 12.5, 1.6)
    a.f("B", "clinic_exam", 3, 1, 3, 2); a.spot("B", "诊室", 2, 3); a.ph("B", "医学书柜", 0, 0, 2, 1, "专属")
    a.ph("C", "药品柜", 0, 0, 2, 1, "柜"); a.ph("C", "处置床", 3, 0, 2, 1, "床")
    a.kitchen("D", [(0, "f_fridge"), (1, "f_sink"), (2, "ph:煤气灶"), (3, "f_cupboard")], (3, 2),
              ("sv:f09_05_right", "sv:f09_05_left"), "sv:f03_02", stove=2)
    b.door("E", "H", 6); b.door("F", "H", 13); b.door("G", "H", 17)
    b.ph("E", "拼布绷架", 0, 0, 2, 1, "专属"); b.ph("E", "节拍小乐器架", 2, 0, kind="专属"); b.group("E", "听风窗边椅", 6, 0, (61, 84), [("seating/rattan_window", (3, 0), None), ("seating/rattan_chair_down", (7, 27), None)])
    b.ph("E", "沙发", 1, 3, 3, 1, "椅"); b.spot("E", "家里", 4, 4); b.w("E", "window_glass", 4.5, 2.35)
    b.f("F", "sv:f09_04", 0, 0, 2, 2); b.f("F", "f_bed", 2, 0, 2, 2); b.ph("F", "石子收藏柜", 5, 0, kind="专属")
    b.spot("F", "床边·水泽修吾", 0, 2); b.spot("F", "床边·水泽奈绪", 2, 2)
    b.f("G", "sv:f05_04", 3, 0, 2, 2); b.ph("G", "电器维修台", 0, 0, 2, 1, "专属"); b.ph("G", "旧收音机收藏架", 2, 0, kind="专属")
    b.ph("G", "修不好箱", 0, 3, kind="专属"); b.wph("G", "零件分格墙", 1.0, 2.0, 1.4, 0.7, "专属"); b.spot("G", "床边·水泽透", 2, 2)
    _extras_20261117("clinic", a, b)
    return a, b


@building
def kashiwagi():
    a, b = two_floor("room_kashiwagi", "柏木家", "柏木家", "sakurazaka",
                     [(5, [("A", "客厅", 9, PINE_W, PINE_F), ("B", "书房", 6, PINE_W, PINE_F)]),
                      (5, [("C", "厨房兼餐厅", 7, KITCHEN, PINE_F), ("H", "门厅", 8, PINE_W, PINE_F)])],
                     [(5, [("D", "夫妻卧室", 6, PINE_W, PINE_F), ("E", "纱穗房间", 5, PINE_W, PINE_F), ("F", "铃的房间", 4, KIDS, PINE_F)]),
                      (2, [("H", "走廊", 17, PINE_W, PINE_F)])], ("H", 2), ("H", 10))
    a.door("A", "B"); a.door("A", "H", 9); a.door("B", "H", 15); a.door("C", "H"); a.door("A", "C", 4)
    a.spot("A", "家里", 4, 4)
    a.f("A", "seating/piano", 0, 0, 2, 1); a.chair("A", "seating/piano_stool", "seating/piano", 0, 0, 2, 1, (33, 82)); a.ph("A", "民间故事绘本架", 2, 0, kind="专属"); a.ph("A", "节奏乐器篮", 3, 0, kind="专属")
    a.ph("A", "即兴表演小屏风", 7, 0, 2, 1, "专属"); a.f("A", "f_lowtable", 3, 2, 3, 2); a.r_("A", "sv:f03_06", 4.5, 3.0)
    a.w("A", "window_glass", 5.5, 2.35)
    a.ph("B", "结构模型展示桌", 0, 0, 2, 1, "专属"); a.f("B", "sv:f03_01_up", 0, 1); a.f("B", "f_bookshelf", 2, 0)
    a.f("B", "f_bookshelf", 3, 0); a.f("B", "f_cornercab", 5, 0); a.on("B", "f_globe", "f_cornercab", 5.5, 1.0)
    a.wph("B", "天气观测记录板", 4.0, 2.0, 1.2, 0.8, "专属")
    a.kitchen("C", [(0, "f_cupboard"), (1, "f_fridge"), (2, "f_kamado"), (4, "f_sink"), (5, "f_teacab")], (2, 3),
              ("sv:f03_01_right", "sv:f03_01_left"), "sv:f03_02", stove=2)
    a.spot("C", "饭桌", 3, 4)
    a.f("H", "f_coatrack", 7, 0); a.f("H", "sv:D16", 5, 0); a.ph("H", "鞋柜", 1, 4, 2, 1); a.wph("H", "浴室门", 4.5, 2.35, 0.9, 1.6, "门")
    b.door("D", "H", 5); b.door("E", "H", 9); b.door("F", "H", 16)
    b.f("D", "f_bed", 0, 0, 2, 2); b.f("D", "sv:f03_04", 2, 0, 2, 2); b.f("D", "f_wardrobe", 5, 0)
    b.spot("D", "床边·柏木信彦", 0, 2); b.spot("D", "床边·柏木美纪", 3, 2)
    b.f("E", "sv:f09_04", 3, 0, 2, 2); b.f("E", "seating/desk_puzzle", 0, 0, 2, 1); b.chair("E", "seating/wood_chair_up", "seating/desk_puzzle", 0, 0, 2, 1, (23, 59)); b.wph("E", "推理墙", 1.5, 2.0, 2.0, 1.0, "专属")
    b.spot("E", "床边·柏木纱穗", 2, 2)
    b.ph("F", "儿童小床", 2, 0, 2, 2, "床"); b.f("F", "f_toybox", 0, 0); b.ph("F", "纸片小世界台", 0, 3, 2, 1, "专属")
    b.wph("F", "涂鸦墙角", 1.0, 2.2, 1.0, 0.6, "专属"); b.spot("F", "床边·柏木铃", 1, 2)
    return a, b


@building
def smithy():
    a, b = two_floor("room_smithy", "黑川铁匠铺", "铁匠铺", "shop_street",
                     [(4, [("C", "厨房兼餐厅", 6, EARTH, WOOD), ("B", "锻造间", 9, BRICK, BRICK_F), ("H", "楼梯间", 3, EARTH, WOOD)]),
                      (6, [("A", "店面", 20, BOARDS, DOMA)])],
                     [(5, [("D", "源藏卧室", 5, EARTH, TATAMI), ("E", "铃音房间", 5, EARTH, WOOD), ("F", "岳的房间", 4, EARTH, TATAMI),
                           ("G", "小起居间", 4, EARTH, TATAMI)]),
                      (2, [("H", "走廊", 21, EARTH, DARK)])], ("H", 1), ("H", 18))
    a.door("A", "C", 3); a.door("A", "B", 12); a.door("A", "H", 18)
    a.f("A", "smith_counter", 1, 1, 4, 1); a.spot("A", "柜台后", 1, 0); a.spot("A", "柜台前", 2, 2)
    a.ph("A", "饰品陈列玻璃柜", 6, 1, kind="专属"); a.f("A", "sv:f05_03", 15, 0, 2, 1); a.f("A", "sv:f05_02_right", 0, 4)
    a.w("A", "smith_tools", 8.5, 1.9); a.w("A", "sv:D24", 14.0, 1.8)
    a.f("B", "forge", 3, 0, 3, 2); a.spot("B", "炉子前", 4, 2); a.ph("B", "示范小铁砧", 6, 2, kind="专属"); a.ph("B", "淬火水桶", 7, 1, kind="杂物")
    a.ph("B", "铁料堆", 0, 0, kind="杂物"); a.wph("B", "老锤子挂架", 1.5, 2.0, 1.6, 0.8, "专属")
    a.kitchen("C", [(0, "f_kamado"), (1, "f_sink"), (2, "f_cupboard"), (3, "f_fridge")], (2, 2), stove=0)
    a.spot("C", "饭桌", 4, 3)
    a.wph("H", "浴室门", 0.5, 2.35, 0.9, 1.6, "门")
    b.door("D", "H", 3); b.door("E", "H", 8); b.door("F", "H", 13); b.door("G", "H", 21)
    b.f("D", "closet", 0, 0, 2, 1); b.ph("D", "茶碗矮桌", 3, 0, kind="专属"); b.f("D", "f_wardrobe", 4, 0); b.spot("D", "床边·黑川源藏", 1, 2)
    b.f("D", "npc/ni_g_bedroom_1_4", 0, 1, 1, 2)   # 单人被褥（2026-11-16 补床）
    b.f("E", "sv:f06_04", 3, 0, 2, 2); b.ph("E", "首饰工作台", 0, 0, 2, 1, "专属"); b.ph("E", "推理小说书架", 2, 0, kind="专属")
    b.wph("E", "设计草图板", 1.0, 2.0, 1.2, 0.8, "专属"); b.spot("E", "床边·黑川铃音", 2, 2)
    b.f("F", "sv:f05_04", 2, 0, 2, 2); b.ph("F", "机械小玩具架", 0, 0, kind="专属"); b.ph("F", "学徒工作服挂架", 1, 0, kind="专属")
    b.wph("F", "谐音笑话便签墙", 1.0, 2.0, 1.0, 0.6, "专属"); b.spot("F", "床边·片桐岳", 1, 2)
    b.f("G", "f_tv_bw", 0, 0); b.f("G", "sv:f01_01", 1, 2, 2, 1); b.spot("G", "家里", 0, 3)
    _extras_20261117("smithy", a, b)
    return a, b


@building
def carpenter():
    a, b = two_floor("room_carpenter", "森田木工坊", "木工坊", "shop_street",
                     [(4, [("D", "厨房兼餐厅", 6, EARTH, WOOD), ("B", "木工间", 8, BOARDS, DOMA), ("C", "涂装配色间", 6, BOARDS, DOMA),
                           ("H", "楼梯间", 3, EARTH, WOOD)]),
                      (6, [("A", "店面", 26, BOARDS, WOOD)])],
                     [(5, [("E", "客厅", 10, EARTH, TATAMI), ("F", "夫妻卧室", 6, EARTH, TATAMI), ("G", "真帆房间", 8, EARTH, WOOD)]),
                      (2, [("H", "走廊", 26, EARTH, DARK)])], ("H", 1), ("H", 24))
    a.door("A", "D", 3); a.door("A", "B", 11); a.door("A", "C", 19); a.door("A", "H", 24); a.door("B", "C")
    a.f("A", "carpenter_counter", 1, 1, 4, 1); a.spot("A", "柜台后", 1, 0); a.spot("A", "柜台前", 2, 2)
    a.ph("A", "不卖的木玩具架", 6, 1, kind="专属"); a.f("A", "sv:f03_03", 8, 1, 2, 1); a.on("A", "sv:D01", "sv:f03_03", 9.4, 2.0)
    a.f("A", "sv:f02_01", 11, 1); a.f("A", "sv:f04_01", 13, 1); a.f("A", "sv:f06_02", 16, 1, 2, 2); a.f("A", "sv:f07_05", 20, 1, 2, 1)
    a.f("A", "sv:f09_03", 23, 4, 2, 1)
    a.f("B", "carpenter_bench", 2, 0, 3, 2); a.spot("B", "工作台前", 3, 2); a.ph("B", "刨台和木料架", 0, 0, 2, 1, "专属")
    a.ph("B", "修到一半的木椅", 6, 2, kind="专属"); a.w("B", "tool_board", 6.5, 2.0)
    a.ph("C", "涂装台", 0, 0, 2, 1, "专属"); a.ph("C", "漆罐架", 4, 0, kind="杂物"); a.wph("C", "配色样板墙", 3.0, 2.0, 1.6, 0.9, "专属")
    a.kitchen("D", [(0, "f_kamado"), (1, "f_sink"), (2, "f_cupboard"), (3, "f_fridge")], (2, 2), stove=0)
    a.spot("D", "家里", 4, 3)
    a.wph("H", "浴室门", 0.5, 2.35, 0.9, 1.6, "门")
    b.door("E", "H", 8); b.door("F", "H", 16); b.door("G", "H", 22)
    b.ph("E", "旧曲唱片机", 0, 0, kind="专属"); b.ph("E", "包装纸收藏册架", 1, 0, kind="专属"); b.f("E", "f_tv_color", 4, 0)
    b.f("E", "f_lowtable", 4, 2, 3, 2); b.f("E", "sv:f06_01_left", 8, 2); b.w("E", "window_shoji", 2.5, 2.35)
    b.f("F", "f_bed", 0, 0, 2, 2); b.f("F", "sv:f06_04", 2, 0, 2, 2); b.f("F", "f_wardrobe", 5, 0)
    b.spot("F", "床边·森田哲夫", 0, 2); b.spot("F", "床边·森田文枝", 3, 2)
    b.f("G", "sv:f03_04", 6, 0, 2, 2); b.ph("G", "拼装小物工作桌", 0, 0, 2, 1, "专属"); b.ph("G", "猫垫子和小碗", 2, 3, kind="专属")
    b.w("G", "window_glass", 3.5, 2.35); b.spot("G", "床边·森田真帆", 5, 2)
    return a, b


@building
def hamano():
    # 2026-11-17 重设计：外观是平房，去掉二楼（三人的卧室都在一楼）。进门是渔具土间，上一级到起居间；厨房餐区竖长，浴室在角上。
    a = free_house("hamano", "room_hamano", "滨野家",
                   {"D": (BOARDS, TATAMI), "E": (COASTAL, OLDPLANK), "F": (KIDS, OLDPLANK), "K": (KITCHEN, TILE), "A": (BOARDS, DOMA),
                    "B": (BOARDS, TATAMI), "W": (KITCHEN, TILE)}, ("滨野家", "shiomi_harbor"))
    # 庄吉
    a.f("D", "closet", 1, 2, 2, 1); a.ph("D", "绳结竹篓", 3, 2, kind="专属"); a.f("D", "f_shrine", 4, 2)
    a.f("D", "npc/ni_g_bedroom_1_4", 2, 4, 1, 2)
    a.wph("D", "收工吃饭的旧合照", 3.6, 2.0, 0.9, 0.8, "专属"); a.w("D", "prop_knots", 5.2, 2.1); a.p("D", "npc/ni_x17_h02", 1.5, 6.9)
    # 凑
    a.f("E", "sv:f08_04", 7, 2, 2, 2); a.ph("E", "折叠矮椅", 11, 2, kind="专属"); a.ph("E", "冷点心小冰箱", 12, 2, kind="专属")
    a.f("E", "sv:f08_02", 11, 4); a.f("E", "sv:f08_01", 11, 3); a.on("E", "npc/ni_x17_h07", "sv:f08_02", 11.5, 5.0)
    a.wph("E", "纸上旅行图墙", 10.0, 2.0, 2.6, 1.0, "专属"); a.p("E", "npc/ni_x17_h06", 10.0, 5.9); a.p("E", "npc/ni_x17_h09", 8.0, 5.9)
    # 小凪
    a.ph("F", "贝壳画架", 14, 2, kind="专属"); a.ph("F", "写信小桌", 15, 2, kind="专属"); a.f("F", "f_bed", 16, 2, 2, 2)
    a.ph("F", "主持游戏道具箱", 14, 5, kind="专属"); a.ph("F", "贝壳玻璃罐架", 17, 5, kind="专属")
    a.on("F", "npc/ni_x17_h11", "npc/ni_f10_hamano_2_1", 15.5, 3.0); a.on("F", "npc/ni_x17_h13", "npc/ni_f10_hamano_2_2", 14.5, 6.0)
    a.wph("F", "爸妈的明信片框", 14.6, 2.0, 0.9, 0.7, "专属"); a.wph("F", "爸妈的信和照片", 15.9, 2.0, 1.0, 0.8, "专属")
    # 厨房餐区（竖长，和起居间之间是没门的开口）
    a.f("K", "f_kamado", 19, 2); a.f("K", "f_sink", 20, 2); a.f("K", "f_ricejar", 21, 2); a.f("K", "f_fridge", 22, 2); a.f("K", "f_cupboard", 23, 2)
    a.w("K", "window_glass", 21.0, 2.35)
    a.f("K", "sv:f03_02", 21, 5, 2, 1); a.f("K", "sv:f08_01_right", 20, 5); a.f("K", "sv:f08_01_left", 23, 5)
    a.on("K", "npc/ni_x17_h04", "sv:f03_02", 22.0, 6.0); a.f("K", "sv:f08_03", 22, 9, 2, 1)
    # 土间·渔具间（进门这一间，地面比起居间低一级）
    a.ph("A", "修浮子工作台", 1, 10, 2, 1, "专属"); a.ph("A", "渔网架", 4, 10, kind="杂物"); a.w("A", "prop_fishnet", 5.4, 2.2)
    a.f("A", "f_basket", 1, 14); a.f("A", "shoe_shelf", 6, 14)
    a.r_("A", "genkan_step_stone", 6.5, 12.55)    # 上起居间的踏脚石
    # 起居间
    a.f("B", "f_tv_bw", 8, 10); a.ph("B", "桌面小游戏柜", 15, 10, kind="专属"); a.ph("B", "抛准游戏桩", 16, 14, kind="专属")
    a.f("B", "f_lowtable", 11, 12, 3, 2); a.on("B", "sv:D05", "f_lowtable", 12.5, 14.0)
    a.p("B", "f_cushion", 10.5, 13.6); a.p("B", "f_cushion", 14.5, 13.6); a.f("B", "f_rubberplant", 8, 15)
    a.w("B", "f_gyotaku", 12.5, 1.7); a.w("B", "window_shoji", 14.2, 2.35); a.p("B", "npc/ni_x17_h05", 15.5, 15.9)
    # 浴室
    a.f("W", "bath_washbasin", 19, 14); a.f("W", "bath_tub_wood", 22, 14, 2, 2); a.f("W", "towel_rack", 20, 14)
    return (a,)


@building
def forester():
    a, b = two_floor("room_forester", "护林员小屋", "护林员小屋", "cicada_forest",
                     [(5, [("B", "大开间", 12, LOG_W, LOG_F), ("C", "夫妻卧室", 5, LOG_W, LOG_F)]),
                      (4, [("A", "玄关工作间", 18, LOG_W, LOG_F)])],
                     [(4, [("D", "树的阁楼", 12, LOG_W, LOG_F)])], ("B", 10), ("D", 10))
    b.title = "护林员小屋·阁楼"
    b.g.title = b.title
    a.door("A", "B", 6); a.door("B", "C")
    a.f("A", "forester_desk", 9, 0, 3, 2); a.spot("A", "记录桌前", 10, 2); a.f("A", "sv:D20", 0, 0, 2, 1)
    a.ph("A", "种源记录柜", 3, 0, kind="专属"); a.ph("A", "辨叶标本册架", 4, 0, kind="专属"); a.f("A", "f_coatrack", 17, 0)
    a.w("A", "leaf_board", 7.5, 2.0)
    a.f("B", "f_kamado", 0, 0); a.f("B", "f_sink", 1, 0); a.f("B", "f_cupboard", 2, 0); a.spot("B", "灶台前", 1, 1)
    a.f("B", "sv:f03_02", 4, 2, 2, 1); a.f("B", "sv:f03_01_right", 3, 2); a.f("B", "sv:f03_01_left", 6, 2)
    a.r_("B", "f_rug_rect", 5.0, 3.3); a.f("B", "sv:f06_01_left", 9, 3); a.spot("B", "家里", 8, 4); a.spot("B", "饭桌", 5, 3)
    a.wph("B", "木笛挂架", 6.5, 1.9, 1.2, 0.8, "专属")
    a.f("C", "f_bed", 0, 0, 2, 2); a.f("C", "sv:f06_04", 2, 0, 2, 2); a.f("C", "f_wardrobe", 4, 0); a.ph("C", "怪配色材料试验桌", 4, 3, kind="专属")
    a.spot("C", "床边·早濑诚一", 0, 2); a.spot("C", "床边·早濑梓", 3, 2)
    b.ph("D", "阁楼矮床", 0, 0, 2, 2, "床"); b.ph("D", "无用小地图桌", 4, 0, 2, 1, "专属"); b.w("D", "weather_board", 8.0, 2.0)
    b.ph("D", "书箱", 7, 0, kind="杂物"); b.spot("D", "床边·早濑树", 2, 2)
    return a, b


@building
def ranch():
    a, b = two_floor("room_ranch", "牧场主屋", "牧场主屋", "tadokoro_ranch",
                     [(4, [("C", "厨房兼餐厅", 8, TIMBER, WOOD), ("D", "客厅", 7, TIMBER, WOOD), ("H", "楼梯间", 3, TIMBER, WOOD)]),
                      (5, [("A", "直售间", 11, TIMBER, DOMA), ("B", "分拣间", 8, TIMBER, DOMA)])],
                     [(5, [("E", "夫妻卧室", 9, FLORAL, WOOD), ("F", "日和房间", 10, FLORAL, WOOD)]),
                      (2, [("H", "走廊", 20, TIMBER, WOOD)])], ("H", 1), ("H", 18))
    a.door("A", "B"); a.door("A", "C", 4); a.door("A", "D", 10); a.door("B", "H", 18)
    a.f("A", "ranch_counter", 1, 1, 4, 1); a.spot("A", "柜台后", 2, 0); a.spot("A", "柜台前", 2, 2)
    a.ph("A", "牛奶冷藏柜", 6, 0, kind="家电"); a.f("A", "f_basket", 7, 0)
    a.f("B", "ranch_sorting", 2, 0, 3, 2); a.spot("B", "分拣台前", 3, 2); a.ph("B", "家畜照料用品架", 0, 0, kind="专属")
    a.f("B", "sv:f06_05", 6, 0); a.f("B", "f_basket", 7, 0)
    a.f("C", "f_kamado", 0, 0); a.f("C", "f_sink", 1, 0); a.f("C", "f_cupboard", 2, 0); a.f("C", "f_fridge", 4, 0)
    a.ph("C", "计量工具柜", 5, 0, kind="专属"); a.f("C", "f_teacab", 6, 0); a.spot("C", "灶台前", 0, 1)
    a.f("C", "seating/ranch_table", 5, 2, 2, 1)
    for sx in (22, 67):
        a.chair("C", "seating/ranch_stool", "seating/ranch_table", 5, 2, 2, 1, (sx, 59))
    a.f("C", "sv:f06_01_right", 4, 2); a.f("C", "sv:f06_01_left", 7, 2); a.spot("C", "饭桌", 5, 3)
    a.f("D", "f_tv_color", 0, 0); a.group("D", "广播摇椅", 2, 1, (61, 54), [("seating/rocking_chair_down", (24, 0), None), ("seating/ranch_sidetable", (0, 10), None)]); a.ph("D", "农事笔记柜", 6, 0, kind="专属")
    a.f("D", "sv:f01_01", 3, 2, 2, 1); a.spot("D", "家里", 2, 3)
    a.wph("H", "浴室门", 0.5, 2.35, 0.9, 1.6, "门")
    b.door("E", "H", 6); b.door("F", "H", 15)
    b.f("E", "f_bed", 0, 0, 2, 2); b.f("E", "sv:f06_04", 2, 0, 2, 2); b.f("E", "f_wardrobe", 7, 0); b.f("E", "seating/dresser", 8, 0); b.chair("E", "seating/dresser_stool", "seating/dresser", 8, 0, 1, 1, (14, 72))
    b.spot("E", "床边·田所仁", 0, 2); b.spot("E", "床边·田所澄江", 3, 2)
    b.f("F", "sv:f06_04", 8, 0, 2, 2); b.ph("F", "斗虫奖杯柜", 0, 0, 2, 1, "专属"); b.ph("F", "斗虫虫箱架", 2, 0, kind="专属")
    b.wph("F", "斗虫战术板", 4.5, 2.0, 1.2, 0.8, "专属"); b.wph("F", "伙伴合照墙", 6.5, 2.0, 1.2, 0.7, "专属")
    b.spot("F", "床边·田所日和", 7, 2)
    return a, b


@building
def dyework():
    a, b = two_floor("room_dyework", "织部染织工坊", "织部染织工坊", "furinkoji",
                     [(4, [("C", "厨房兼餐厅", 6, EARTH, WOOD), ("B", "染场", 9, BOARDS, DOMA), ("H", "楼梯间", 3, EARTH, WOOD)]),
                      (5, [("A", "店面", 20, BOARDS, DOMA)])],
                     [(5, [("D", "沙耶房间", 7, WASHI, TATAMI), ("E", "杏的房间", 6, WASHI, TATAMI), ("F", "小起居间", 5, WASHI, TATAMI)]),
                      (2, [("H", "走廊", 20, WASHI, DARK)])], ("H", 1), ("H", 18))
    a.door("A", "C", 3); a.door("A", "B", 11); a.door("A", "H", 18)
    a.f("A", "dye_counter", 1, 1, 4, 1); a.spot("A", "柜台后", 1, 0); a.spot("A", "柜台前", 2, 2)
    a.f("A", "sv:f01_03", 14, 0, 2, 1); a.ph("A", "布样架", 7, 1, kind="杂物"); a.w("A", "sv:D23", 12.5, 1.8)
    a.f("B", "dye_vats", 2, 0, 3, 2); a.spot("B", "染缸前", 3, 2); a.ph("B", "晾布竹架", 6, 0, 2, 1, "专属"); a.ph("B", "洗布槽", 0, 0, kind="厨")
    a.kitchen("C", [(0, "f_kamado"), (1, "f_sink"), (2, "f_cupboard"), (3, "ph:酸果罐架*")], (2, 2), stove=0)
    a.wph("H", "浴室门", 0.5, 2.35, 0.9, 1.6, "门")
    b.door("D", "H", 4); b.door("E", "H", 11); b.door("F", "H", 16)
    b.f("D", "sv:f01_04", 0, 0, 2, 2); b.f("D", "seating/dresser", 5, 0); b.chair("D", "seating/dresser_stool", "seating/dresser", 5, 0, 1, 1, (14, 72)); b.ph("D", "用旧的染布箱", 6, 0, kind="专属")
    b.wph("D", "染布配色样本墙", 3.5, 2.0, 1.6, 0.9, "专属"); b.spot("D", "床边·织部沙耶", 2, 2)
    b.f("E", "sv:f06_04", 4, 0, 2, 2); b.ph("E", "巫女服衣架", 0, 0, kind="专属"); b.f("E", "f_wardrobe", 1, 0)
    b.wph("E", "包装措辞剪贴板", 2.5, 2.0, 1.2, 0.8, "专属"); b.spot("E", "床边·织部杏", 3, 2)
    b.f("F", "f_teacab", 0, 0); b.f("F", "sv:f01_01", 1, 2, 2, 1); b.ph("F", "小游戏盒堆", 4, 0, kind="专属"); b.spot("F", "家里", 3, 3)
    return a, b


@building
def shared():
    # 2026-11-17 重设计：玄关水泥地上一级到客厅（L 形，楼梯在里面），厨房餐区用吧台吃饭，洗手间带洗衣机；二楼两人各一间、走廊。
    a = free_house("shared", "room_shared", "青年合租屋",
                   {"B": (COASTAL, LINO), "W": (KITCHEN, TILE), "A": (RETRO, OLDPLANK), "C": (COASTAL, CONC_F)}, ("青年合租屋", "furinkoji"))
    b = free_house("shared", "room_shared_2f", "青年合租屋·二楼",
                   {"D": (FLORAL, WOOD), "E": (GREY, CARPET), "H": (COASTAL, OLDPLANK)})
    # 厨房餐区（吧台）
    a.f("B", "f_charcoal", 1, 2); a.f("B", "f_sink", 2, 2); a.f("B", "f_cupboard", 3, 2); a.f("B", "f_fridge", 4, 2)
    a.f("B", "sv:f07_04", 2, 4, 3, 1); a.p("B", "seating/restaurant_bar_stool", 2.6, 5.6); a.p("B", "seating/restaurant_bar_stool", 4.4, 5.6)
    a.wph("B", "家务分担表", 5.6, 2.0, 0.9, 0.8, "专属")
    # 洗手间（带洗衣机）
    a.f("W", "bath_toilet", 8, 2); a.f("W", "bath_washbasin", 9, 2); a.f("W", "f_washer", 10, 2)
    # 公共客厅
    a.ph("A", "广播剧磁带架", 6, 10, kind="专属"); a.ph("A", "沙发", 7, 10, 3, 1, "椅"); a.f("A", "f_tv_color", 10, 10); a.f("A", "sv:f04_05", 11, 10)
    a.r_("A", "sv:f04_06", 8.5, 12.6); a.f("A", "sv:f04_02", 7, 12, 2, 1); a.on("A", "prop_candy_jar", "sv:f04_02", 7.6, 13.0)
    a.ph("A", "懒人大坐垫", 15, 12, kind="椅"); a.f("A", "f_bookshelf", 15, 5); a.w("A", "sv:D07", 15.0, 1.7); a.f("A", "f_rubberplant", 12, 9)
    # 玄关
    a.ph("C", "送件自行车", 1, 12, 2, 1, "专属"); a.f("C", "shoe_shelf", 4, 10)
    a.r_("C", "genkan_step_stone", 4.5, 12.55)
    # 二楼：悠真
    b.f("D", "sv:f03_04", 1, 2, 2, 2); b.w("D", "prop_postcard_board", 3.4, 2.2)
    b.f("D", "seating/desk_route", 4, 2, 2, 1); b.chair("D", "seating/wood_chair_up", "seating/desk_route", 4, 2, 2, 1, (30, 65))
    b.f("D", "f_wardrobe", 7, 2)
    # 怜司
    b.ph("E", "游戏机小电视角", 9, 2, 2, 1, "专属"); b.f("E", "f_bookshelf", 11, 2); b.on("E", "prop_paper_dolls", "f_bookshelf", 11.5, 3.0)
    b.f("E", "seating/desk_ledger", 12, 2, 2, 1); b.chair("E", "seating/wood_chair_up", "seating/desk_ledger", 12, 2, 2, 1, (23, 68))
    b.f("E", "sv:f04_04", 14, 2, 2, 2); b.ph("E", "漫画堆", 9, 5, kind="专属"); b.ph("E", "懒人沙发", 12, 5, 2, 1, "专属")
    b.f("H", "f_rubberplant", 1, 12)
    return a, b


@building
def katayama():
    a, b = two_floor("room_katayama", "片山家", "片山家", "furinkoji",
                     [(5, [("A", "起居间", 7, EARTH, TATAMI), ("B", "牌棋室", 5, EARTH, DARK), ("D", "道具间", 5, EARTH, TATAMI)]),
                      (4, [("C", "厨房兼餐厅", 8, EARTH, WOOD), ("H", "玄关", 10, EARTH, DOMA)])],
                     [(5, [("E", "夫妻卧室", 9, EARTH, TATAMI), ("F", "储物间", 8, EARTH, DARK)]),
                      (2, [("H", "走廊", 18, EARTH, DARK)])], ("H", 7), ("H", 16))
    a.door("A", "B"); a.door("B", "D"); a.door("A", "C", 3); a.door("B", "H", 11); a.door("D", "H", 16); a.door("C", "H")
    a.f("A", "f_tv_color", 0, 0); a.f("A", "f_kotatsu", 3, 2, 3, 2); a.on("A", "prop_shogi", "f_kotatsu", 4.5, 4.0, 17)
    a.spot("A", "家里", 1, 4); a.wph("A", "小戏海报", 3.5, 2.0, 0.9, 1.0, "专属"); a.f("A", "f_cupboard", 6, 0)
    a.ph("B", "绿呢牌桌", 1, 2, 2, 1, "专属"); a.f("B", "sv:f04_01_right", 0, 2); a.f("B", "sv:f04_01_left", 3, 2); a.f("B", "sv:f04_01_down", 1, 1); a.f("B", "sv:f04_01_up", 2, 3)
    a.ph("B", "棋盘柜", 4, 0, kind="专属"); a.wph("B", "朋友邀约日历", 2.0, 2.0, 0.8, 0.8, "专属"); a.spot("B", "牌桌", 1, 3)
    a.f("D", "prop_kamishibai", 0, 0); a.ph("D", "道具箱", 1, 0, kind="专属"); a.ph("D", "练模仿的穿衣镜", 4, 0, kind="专属")
    a.kitchen("C", [(0, "f_kamado"), (1, "f_sink"), (3, "f_cupboard"), (4, "f_fridge"), (5, "f_teacab")], (3, 2), stove=0)
    a.spot("C", "饭桌", 3, 3)
    a.ph("H", "鞋柜", 2, 3, 2, 1); a.f("H", "f_coatrack", 3, 0); a.wph("H", "浴室门", 4.5, 2.35, 0.9, 1.6, "门")
    b.door("E", "H", 7); b.door("F", "H", 13)
    b.f("E", "closet", 0, 0, 2, 1); b.ph("E", "双人被褥", 3, 1, 2, 2, "床"); b.f("E", "f_wardrobe", 7, 0); b.f("E", "seating/dresser", 8, 0); b.chair("E", "seating/dresser_stool", "seating/dresser", 8, 0, 1, 1, (14, 72))
    b.spot("E", "床边·片山辰夫", 2, 2); b.spot("E", "床边·片山文", 5, 2)
    b.ph("F", "道具仓", 0, 0, 2, 1, "杂物"); b.f("F", "f_basket", 3, 0); b.ph("F", "纸箱堆", 4, 0, kind="杂物"); b.ph("F", "旧行李箱", 5, 0, 2, 1, "杂物")
    return a, b


@building
def research():
    a = House("room_research", "研究住处",
              [(5, [("A", "研究室", 10, BOARDS, CORK), ("D", "佐伯卧室", 4, EARTH, TATAMI), ("E", "律的卧室", 4, EARTH, TATAMI)]),
               (4, [("R", "资料室", 9, BOARDS, DARK), ("K", "厨房兼起居", 10, BOARDS, WOOD)])], ("研究住处", "sakurazaka"))
    a.door("A", "D"); a.door("A", "R", 5); a.door("D", "K", 13); a.door("E", "K", 18); a.door("R", "K")
    a.f("A", "seating/lab_desk", 4, 1, 3, 2); a.chair("A", "seating/lab_stool", "seating/lab_desk", 4, 1, 3, 2, (64, 93))
    a.spot("A", "研究桌前", 5, 3); a.f("A", "specimen_cabinet", 0, 0); a.ph("A", "显微镜台", 1, 0, kind="专属")
    a.wph("A", "昆虫标本墙", 5.0, 2.0, 2.6, 1.0, "专属"); a.ph("A", "材料小样试验架", 9, 0, kind="专属")
    a.f("D", "f_bed", 2, 0, 2, 2); a.f("D", "seating/desk_research", 0, 0, 2, 1); a.chair("D", "seating/wood_chair_up", "seating/desk_research", 0, 0, 2, 1, (30, 62)); a.spot("D", "床边·佐伯史郎", 1, 2)
    a.f("E", "sv:f05_04", 2, 0, 2, 2); a.ph("E", "标签整理柜", 0, 0, kind="专属"); a.spot("E", "床边·南条律", 1, 2)
    a.ph("R", "旧资料档案柜", 0, 0, 2, 1, "专属"); a.ph("R", "访谈笔记架", 2, 0, kind="专属"); a.f("R", "f_bookshelf", 5, 0)
    a.f("R", "f_bookshelf", 6, 0); a.f("R", "sv:f02_03", 7, 0, 2, 1); a.f("R", "sv:f05_01", 3, 2, 2, 1)
    a.f("K", "f_fridge", 0, 0); a.f("K", "f_sink", 1, 0); a.f("K", "f_charcoal", 3, 0); a.f("K", "f_cupboard", 4, 0); a.f("K", "f_teacab", 5, 0)
    a.f("K", "f_tv_bw", 8, 0); a.spot("K", "灶台前", 3, 1)
    a.f("K", "f_dtable", 4, 2, 2, 1); a.f("K", "sv:f05_02_right", 3, 2); a.f("K", "sv:f05_02_left", 6, 2); a.spot("K", "家里", 8, 2)
    return (a,)


@building
def boat():
    a = House("room_boat", "修船屋",
              [(5, [("A", "船坞工作间", 12, CONCRETE, CONC_F), ("C", "岩男卧室", 4, BOARDS, OLDPLANK), ("D", "实的卧室", 4, BOARDS, OLDPLANK)]),
               (4, [("T", "工具间", 7, CONCRETE, CONC_F), ("E", "起居兼厨房", 14, BOARDS, OLDPLANK)])], ("修船屋", "shiomi_harbor"))
    a.door("A", "T", 3); a.door("A", "E", 10); a.door("C", "E", 14); a.door("D", "E", 19); a.door("T", "E")
    a.f("A", "boat", 4, 1, 3, 2); a.spot("A", "船架前", 5, 3); a.ph("A", "木料堆", 0, 0, kind="杂物"); a.ph("A", "船桨架", 11, 0, kind="杂物")
    a.w("A", "tool_board", 8.5, 2.0)
    a.f("C", "closet", 0, 0, 2, 1); a.f("C", "f_wardrobe", 3, 0); a.spot("C", "床边·浦田岩男", 1, 2)
    a.f("C", "npc/ni_g_bedroom_1_4", 0, 1, 1, 2)   # 单人被褥（2026-11-16 补床）
    a.f("D", "sv:f08_04", 2, 0, 2, 2); a.ph("D", "盆栽蔬菜窗台架", 0, 0, 2, 1, "专属"); a.spot("D", "床边·浦田实", 1, 2)
    a.f("T", "f_basket", 0, 0); a.ph("T", "工具柜", 3, 0, 2, 1, "柜"); a.ph("T", "绳缆卷", 6, 0, kind="杂物"); a.w("T", "tool_board", 3.0, 2.0)
    a.f("E", "f_kamado", 0, 0); a.f("E", "f_sink", 2, 0); a.f("E", "f_cupboard", 3, 0); a.f("E", "f_tv_bw", 6, 0)
    a.ph("E", "陆地生活小书架", 7, 0, kind="专属"); a.f("E", "f_teacab", 11, 0); a.spot("E", "灶台前", 0, 1)
    a.f("E", "sv:f01_01", 6, 2, 2, 1); a.f("E", "sv:f08_01_right", 5, 2); a.f("E", "sv:f08_01_left", 8, 2); a.spot("E", "家里", 9, 3)
    a.w("E", "sawdust_fish", 9.5, 2.0)
    return (a,)


@building
def takahashi():
    a, b = two_floor("room_takahashi", "高桥家", "高桥家", "shop_street",
                     [(5, [("A", "客厅", 12, EARTH, TATAMI)]),
                      (4, [("B", "厨房兼餐厅", 5, EARTH, WOOD), ("H", "玄关", 6, EARTH, DOMA)])],
                     [(5, [("C", "由纪房间", 6, WASHI, TATAMI), ("D", "修的房间", 5, WASHI, TATAMI)]),
                      (2, [("H", "走廊", 12, WASHI, DARK)])], ("H", 3), ("H", 9))
    a.door("A", "B", 3); a.door("A", "H", 9); a.door("B", "H")
    a.f("A", "f_tv_bw", 0, 0); a.f("A", "f_teacab", 1, 0); a.f("A", "sv:f01_03", 3, 0, 2, 1); a.f("A", "f_lowtable", 4, 2, 3, 2)
    a.ph("A", "纸模型展示架", 10, 0, kind="专属"); a.f("A", "f_rubberplant", 11, 0); a.spot("A", "家里", 8, 3)
    a.w("A", "window_shoji", 7.5, 2.35); a.w("A", "f_wallclock", 3.0, 1.6)
    a.kitchen("B", [(0, "f_kamado"), (1, "f_sink"), (3, "f_cupboard"), (4, "f_fridge")], (1, 2), stove=0)
    a.ph("H", "鞋柜", 1, 3, 2, 1); a.f("H", "f_coatrack", 5, 0); a.wph("H", "浴室门", 0.5, 2.35, 0.9, 1.6, "门")
    b.door("C", "H", 4); b.door("D", "H", 8)
    b.f("C", "sv:f01_04", 0, 0, 2, 2); b.ph("C", "纸模型工作桌", 3, 0, 2, 1, "专属"); b.f("C", "f_wardrobe", 5, 0)
    b.wph("C", "名单夹板墙", 4.0, 2.0, 1.2, 0.7, "专属"); b.spot("C", "床边·高桥由纪", 2, 2)
    b.ph("D", "模型架", 0, 0, kind="专属"); b.ph("D", "懒人沙发", 0, 3, 2, 1, "专属"); b.f("D", "sv:f09_04", 3, 0, 2, 2)
    b.wph("D", "偷懒拉绳装置", 1.5, 2.0, 0.6, 1.0, "专属"); b.spot("D", "床边·高桥修", 2, 2)
    return a, b


@building
def saegusa():
    a = House("room_saegusa", "三枝家",
              [(5, [("C", "登志卧室", 5, EARTH, TATAMI), ("B", "围炉间", 8, EARTH, TATAMI), ("D", "航的房间", 5, EARTH, TATAMI)]),
               (4, [("E", "厨房", 5, EARTH, DOMA), ("A", "土间", 14, EARTH, DOMA)])], ("三枝家", "hinata_slope"))
    a.door("C", "B"); a.door("B", "D"); a.door("A", "B", 10); a.door("E", "A")
    a.f("B", "f_irori", 3, 1, 3, 2); a.ph("B", "点心罐柜", 0, 0, kind="专属"); a.f("B", "f_teacab", 7, 0); a.ph("B", "棋盘小桌", 6, 3, kind="专属")
    a.spot("B", "家里", 1, 4); a.w("B", "window_shoji", 2.5, 2.35); a.w("B", "f_scroll", 5.0, 1.6)
    a.f("C", "closet", 0, 0, 2, 1); a.ph("C", "草木气味瓶架", 4, 0, kind="专属"); a.spot("C", "床边·三枝登志", 1, 2)
    a.f("C", "npc/ni_g_bedroom_1_4", 0, 1, 1, 2)   # 单人被褥（2026-11-16 补床）
    a.f("D", "seating/desk_ledger", 0, 0, 2, 1); a.chair("D", "seating/wood_chair_up", "seating/desk_ledger", 0, 0, 2, 1, (23, 68)); a.ph("D", "精细纸盒塔", 2, 0, kind="专属"); a.f("D", "sv:f01_04", 3, 0, 2, 2)
    a.spot("D", "床边·三枝航", 2, 2)
    a.f("E", "f_kamado", 0, 0); a.f("E", "f_ricejar", 1, 0); a.f("E", "f_cupboard", 2, 0); a.f("E", "f_sink", 3, 0); a.spot("E", "灶台前", 0, 1)
    a.w("A", "prop_herbs", 2.5, 2.0); a.wph("A", "干花样本挂架", 6.0, 2.0, 1.4, 0.8, "专属"); a.ph("A", "采集篮", 0, 0, kind="杂物")
    a.f("A", "f_basket", 1, 0); a.ph("A", "晾晒竹架", 5, 0, 2, 1, "杂物"); a.f("A", "f_coatrack", 13, 0)
    return (a,)


@building
def nomura():
    a, b = two_floor("room_nomura", "野村家", "野村家", "furinkoji",
                     [(5, [("A", "客厅", 9, PLASTER, WOOD), ("B", "厨房兼餐厅", 5, KITCHEN, WOOD)]),
                      (3, [("C", "玄关", 15, PLASTER, WOOD)])],
                     [(5, [("D", "夫妻卧室", 8, GREY, WOOD), ("E", "桃的房间", 6, KIDS, WOOD)]),
                      (2, [("H", "走廊", 15, GREY, WOOD)])], ("C", 12), ("H", 12))
    a.door("A", "B"); a.door("A", "C", 4); a.door("B", "C", 11)
    a.f("A", "f_tv_bw", 0, 0); a.ph("A", "沙发", 2, 3, 3, 1, "椅"); a.w("A", "prop_photo_frames", 5.0, 1.9)
    a.ph("A", "歌本和小音响", 7, 0, kind="专属"); a.f("A", "sv:D16", 8, 0); a.r_("A", "sv:f03_06", 3.5, 3.0); a.spot("A", "家里", 6, 3)
    a.kitchen("B", [(0, "f_fridge"), (1, "f_sink"), (2, "f_kamado"), (3, "f_cupboard")], (2, 2),
              ("sv:f03_01_right", "sv:f03_01_left"), "sv:f03_02", stove=2)
    a.wph("B", "家乡口味调料架", 4.5, 2.0, 0.9, 0.7, "专属")
    a.ph("C", "小风车工作角", 0, 0, kind="专属"); a.wph("C", "道路维护工具挂架", 2.0, 2.0, 1.0, 0.8, "专属"); a.ph("C", "鞋柜", 5, 0, 2, 1)
    a.wph("C", "浴室门", 9.5, 2.35, 0.9, 1.6, "门")
    b.door("D", "H", 6); b.door("E", "H", 11)
    b.f("D", "sv:f09_04", 0, 0, 2, 2); b.f("D", "f_bed", 2, 0, 2, 2); b.f("D", "f_wardrobe", 6, 0); b.f("D", "seating/dresser", 7, 0); b.chair("D", "seating/dresser_stool", "seating/dresser", 7, 0, 1, 1, (14, 72))
    b.spot("D", "床边·野村圭介", 0, 2); b.spot("D", "床边·野村美穗", 3, 2)
    b.ph("E", "儿童小床", 4, 0, 2, 2, "床"); b.ph("E", "蜡笔小桌", 0, 0, kind="专属"); b.f("E", "f_toybox", 1, 0)
    b.ph("E", "想象伙伴的纸屋村", 0, 3, 2, 1, "专属"); b.w("E", "prop_drawings", 2.5, 2.1); b.spot("E", "床边·野村桃", 3, 2)
    return a, b


@building
def kuno():
    a = House("room_kuno", "久野家",
              [(5, [("A", "工作间", 6, GREY, DARK), ("B", "起居兼卧室", 5, GREY, DARK)]),
               (3, [("C", "小厨房", 12, GREY, DARK)])], ("久野家", "furinkoji"))
    a.door("A", "B"); a.door("A", "C", 3); a.door("B", "C", 10)
    a.f("A", "prop_map_table", 1, 1, 3, 2); a.f("A", "prop_tripod", 5, 0); a.f("A", "f_bookshelf", 0, 0); a.on("A", "sv:D11", "prop_map_table", 1.6, 3.0)
    a.f("B", "sv:f05_04", 3, 0, 2, 2); a.ph("B", "天窗下躺椅", 0, 3, kind="专属"); a.f("B", "f_wardrobe", 0, 0)
    a.wph("B", "石头收藏窗台", 1.8, 2.3, 1.0, 0.5, "专属"); a.spot("B", "家里", 1, 2); a.spot("B", "床边·久野朔", 2, 2)
    a.f("C", "f_charcoal", 0, 0); a.f("C", "f_sink", 1, 0); a.f("C", "f_cupboard", 3, 0); a.f("C", "f_basket", 11, 0); a.spot("C", "灶台前", 0, 1)
    a.wph("C", "浴室门", 8.5, 2.35, 0.9, 1.6, "门")
    return (a,)


# ====================================================================== 店铺、公共
@building
def bug_shop():
    a = House("room_bug_shop", "斗虫用品店", [(3, [("K", "饲养间", 14, BOARDS, WOOD)]), (6, [("A", "店面", 14, BOARDS, WOOD)])],
              ("斗虫用品店", "shop_street"))
    a.door("A", "K", 12)
    a.f("A", "bug_counter", 2, 1, 5, 1); a.spot("A", "柜台后", 4, 0); a.spot("A", "柜台前", 4, 2); a.spot("A", "店里", 8, 3)
    for j in range(3):
        a.f("A", "bug_shelf", 10, 1 + j)
    a.ph("A", "试斗小台", 0, 4, 2, 1, "专属"); a.f("A", "sv:f05_03", 12, 4, 2, 1); a.f("A", "sv:f04_01", 0, 0)
    a.w("A", "beetle_poster", 2.5, 2.3); a.w("A", "f_bugframe", 4.5, 2.0); a.w("A", "sv:D09", 8.5, 2.1)
    a.f("K", "bug_rack", 9, 0, 2, 1); a.spot("K", "工作台前", 10, 1); a.ph("K", "饲养箱架", 0, 0, kind="杂物")
    a.ph("K", "虫粮储藏柜", 2, 0, 2, 1, "柜"); a.f("K", "f_basket", 5, 0)
    return (a,)


@building
def repair():
    a = House("room_repair", "维修铺", [(3, [("K", "修理间", 14, CONCRETE, CONC_F)]), (6, [("A", "店面", 14, BOARDS, DOMA)])],
              ("维修铺", "shop_street"))
    a.door("A", "K", 12)
    a.f("A", "repair_counter", 2, 1, 5, 1); a.spot("A", "柜台后", 4, 0); a.spot("A", "柜台前", 4, 2)
    for j in range(3):
        a.f("A", "repair_shelf", 10, 1 + j)
    a.f("A", "sv:f05_03", 0, 4, 2, 1); a.w("A", "f_wallclock", 2.5, 1.6); a.w("A", "window_glass", 7.0, 2.35)
    a.f("K", "repair_bench", 9, 0, 2, 1); a.spot("K", "工作台前", 10, 1); a.f("K", "sv:f05_02_up", 9, 1)
    a.ph("K", "零件架", 0, 0, 2, 1, "柜"); a.ph("K", "待修品堆", 3, 0, kind="杂物"); a.wph("K", "电路图", 6.0, 2.0, 1.2, 0.8, "墙饰")
    return (a,)


@building
def school():
    a = House("room_school", "樱坂小学校",
              [(3, [("T", "教员室", 10, PLASTER, WOOD), ("S", "储藏室", 11, PLASTER, WOOD)]), (8, [("C", "教室", 22, PLASTER, WOOD)])],
              ("小学校", "sakurazaka"))
    a.door("C", "T", 5); a.door("C", "S", 17)
    a.f("C", "lectern", 9, 1, 4, 1); a.spot("C", "讲台", 10, 0); a.spot("C", "讲台旁", 13, 0)
    seat = 0
    for dy in (3, 5):
        for dx in (3, 6, 15, 18):
            desk = "seating/school_desk_a" if (dx + dy) % 2 else "seating/school_desk_b"
            a.f("C", desk, dx, dy)
            a.chair("C", "seating/school_chair_up", desk, dx, dy, 1, 1, (18, 26))   # 学生椅收在课桌下，朝黑板坐，往南拉出来
            seat += 1
            a.spot("C", f"座位{seat}", dx, dy + 1)
    a.spot("C", "课桌", 10, 3); a.spot("C", "教室后面", 10, 6)
    a.f("C", "sv:f03_03", 0, 0, 2, 1); a.f("C", "sv:f02_03", 20, 0, 2, 1); a.f("C", "sv:f03_01", 14, 1); a.f("C", "sv:D25", 0, 6, 2, 1)
    a.f("C", "sv:D17", 21, 7)
    a.w("C", "blackboard", 11.0, 2.55); a.w("C", "window_glass", 2.5, 2.35); a.w("C", "f_wallclock", 7.0, 1.8); a.w("C", "kids_drawings", 15.5, 2.15)
    a.w("C", "window_glass", 19.5, 2.35)
    a.f("T", "f_bookshelf", 0, 0)
    for dx in (1, 6):
        a.f("T", "seating/teacher_desk", dx, 0, 2, 1)
        a.chair("T", "seating/office_chair_down", "seating/teacher_desk", dx, 0, 2, 1, (33, 5), over=False)
    a.f("T", "f_teacab", 9, 0)
    a.ph("S", "体育器材筐", 0, 0, kind="杂物"); a.ph("S", "教具柜", 2, 0, 2, 1, "柜"); a.f("S", "f_basket", 7, 0); a.ph("S", "旧课桌堆", 9, 0, 2, 1, "杂物")
    return (a,)


@building
def office():
    a = House("room_office", "村务所",
              [(4, [("M", "村长办公室", 8, PLASTER, HERRING), ("R", "小会议室", 9, PLASTER, DARK)]), (5, [("A", "办事大厅", 18, PLASTER, HERRING)])],
              ("村务所", "sakurazaka"))
    a.door("A", "M", 5); a.door("A", "R", 14)
    a.f("A", "office_counter", 4, 1, 6, 1); a.spot("A", "柜台后", 6, 0); a.spot("A", "柜台前", 6, 2)
    a.f("A", "sv:f02_04", 14, 3, 2, 1); a.f("A", "sv:D17", 17, 0)
    a.w("A", "village_map", 2.5, 2.35); a.w("A", "prop_pennant", 11.5, 1.8); a.w("A", "f_wallclock", 16.0, 1.6)
    a.f("M", "seating/office_desk", 3, 0, 2, 1); a.chair("M", "seating/office_chair_down", "seating/office_desk", 3, 0, 2, 1, (43, 0), over=False)
    a.spot("M", "办公桌", 3, 1); a.f("M", "sv:f02_01_up", 4, 1); a.f("M", "sv:f02_03", 0, 0, 2, 1)
    a.ph("M", "奖杯柜", 7, 0, kind="柜"); a.w("M", "window_glass", 6.0, 2.35)
    a.f("R", "seating/meeting_table", 3, 1, 3, 1)
    for dx in (3, 4, 5):
        a.f("R", "seating/office_chair_down", dx, 0)
    for dx in (3, 4, 5):
        a.f("R", "sv:f03_01_up", dx, 2)
    return (a,)


@building
def post():
    a = House("room_post", "邮务站", [(3, [("S", "分拣室", 14, PLASTER, WOOD)]), (5, [("A", "柜台大厅", 14, PLASTER, WOOD)])],
              ("邮务站", "sakurazaka"))
    a.door("A", "S", 12)
    a.f("A", "post_counter", 2, 1, 6, 1); a.spot("A", "柜台后", 4, 0); a.spot("A", "柜台前", 4, 2)
    a.f("A", "sv:f03_01_right", 0, 3); a.f("A", "sv:f03_05", 0, 4); a.f("A", "sv:D16", 13, 0)
    a.w("A", "prop_postcard_board", 10.5, 2.2); a.w("A", "window_glass", 2.0, 2.35); a.w("A", "f_wallclock", 6.5, 1.6)
    a.f("S", "sorting_shelf", 9, 0, 2, 1); a.spot("S", "办公桌", 9, 1); a.f("S", "sv:f09_03", 0, 0, 2, 1)
    a.ph("S", "包裹堆", 3, 0, kind="杂物"); a.ph("S", "邮袋筐", 5, 0, kind="杂物")
    return (a,)


@building
def shrine_office():
    a = House("room_shrine_office", "社务所",
              [(3, [("R", "休息间", 6, WASHI, TATAMI), ("O", "事务室", 7, WASHI, TATAMI)]), (5, [("A", "授与所", 14, SHRINE, TATAMI)])],
              ("社务所", "misake"))
    a.door("A", "R", 3); a.door("A", "O", 11)
    a.f("A", "shrine_counter", 2, 1, 6, 1); a.spot("A", "柜台后", 4, 0); a.spot("A", "柜台前", 4, 2)
    a.f("A", "sv:f01_05", 13, 0); a.f("A", "sv:f01_03", 0, 3, 2, 1); a.on("A", "sv:D12", "sv:f01_03", 0.6, 4.0)
    a.w("A", "ema_rack", 11.0, 2.2); a.w("A", "f_scroll", 6.5, 1.7)
    a.f("O", "shrine_desk", 1, 0, 2, 1); a.spot("O", "办公桌", 1, 1); a.f("O", "sv:f01_02_up", 2, 1); a.f("O", "f_shrine", 6, 0)
    a.ph("O", "文书柜", 4, 0, kind="柜"); a.w("O", "window_shoji", 5.5, 2.35)
    a.f("R", "sv:f01_01", 2, 1, 2, 1); a.f("R", "f_teacab", 0, 0); a.ph("R", "千夏的纸狐狸", 5, 0, kind="专属")
    return (a,)


@building
def hall():
    # 大厅的格子和原来一样（冬季工艺展的站位按格写在 tools/data/festival_layouts/winter_craft_exhibition.py），右边加器材室兼茶水间
    a = House("room_hall", "集会所", [(11, [("A", "大厅", 18, BOARDS, WOOD), ("E", "器材室", 5, BOARDS, WOOD)])], ("集会所", "shop_street"))
    a.door("A", "E", 6)
    a.f("A", "hall_stage", 7, 0, 4, 1); a.spot("A", "展台前", 8, 1)
    for dx, dy in ((2, 3), (13, 3), (2, 7), (13, 7)):
        a.f("A", "hall_table", dx, dy, 3, 1)
    a.spot("A", "大厅", 8, 5)
    a.f("A", "sv:D25", 16, 0, 2, 1); a.f("A", "sv:D17", 0, 10); a.f("A", "sv:D17", 17, 10)
    for dx in (5, 6, 11, 12):
        a.f("A", "sv:f05_02", dx, 0)
    a.w("A", "notice_board", 3.0, 2.4); a.w("A", "lantern_string", 9.0, 1.45); a.w("A", "window_shoji", 14.0, 2.35)
    a.ph("E", "折叠椅堆", 0, 0, kind="杂物"); a.ph("E", "器材柜", 2, 0, 2, 1, "柜"); a.ph("E", "音响设备", 4, 0, kind="家电")
    a.ph("E", "茶水台", 3, 8, 2, 1, "厨"); a.ph("E", "灯笼箱", 0, 9, kind="杂物")
    return (a,)


# ====================================================================== 云隐温泉汤屋（2026-11-12 重做，地图与世界会话）
# 五张图：大堂（门口进来，柜台、牛奶冰柜、长凳），后墙左边蓝门帘进男更衣室、右边红门帘进女更衣室（2026-11-16 加，各一张图：两排衣柜、长凳），
# 更衣室后墙的门帘再进男汤、女汤（各一张图：浴场里室内浴池、冲洗位；北边隔一道墙是露天岩汤）。玩家按自己选的性别进对应一边（runtime/game_session.gd 的 _room_locked）。
# 村民泡汤的点“男汤·N”“女汤·N”在池子的前沿格（家具格，挡路），只有村民能站（runtime/villager_routes.gd 的 villager_only），
# 所以不走 spot（spot 要能走），导出后补进布局 JSON。
ONSEN_SOAK = {}


def _bath_side(map_id, title, side):
    # 2026-11-16 用户定（照星露谷）：大堂 → 更衣室 → 浴场，更衣室是必经的一段；衣柜、更衣点挪到更衣室那张图（_change_room），
    # 浴场南口回的是更衣室，浴场少了衣柜那两排（高 9 → 7）。
    h = House(map_id, title, [(3, [("O", "露天岩汤", 16, WASHI, DOMA)]), (7, [("B", "浴场", 16, WASHI, TILE)])])
    h.door("B", "O")
    ex = h.W // 2
    h.g.cell("o", ex, h.H - 1)
    h.g.exits.append({"at": [ex, h.H - 1], "size": [1, 1], "to": map_id + "_change", "text": "更衣室", "arrive": [ex + 0.5, h.H - 1.5],
                      "point": "浴场口", "arrive_name": "进门"})
    h.keep.add((ex, h.H - 2))
    h.start = (ex, h.H - 2)
    h.f("B", "onsen_indoor_bath", 4, 1, 7, 4)
    h.f("B", "onsen_wash_station", 0 if side == "男" else 15, 0, 1, 5)
    h.f("O", "onsen_rock_bath", 4, 0, 6, 2)
    h.w("O", "onsen_bamboo_wall", 2.0, 2.6)
    h.w("O", "onsen_bamboo_wall", 13.5, 2.6)
    B, O = h.r["B"], h.r["O"]
    # 2026-11-16 主管：点挪进池水里（原来在池子最前一排石沿上，村民泡汤姿势只在水里才用），往上一格；前沿那格村民照走（villager_routes.gd）
    ONSEN_SOAK[map_id] = {f"{side}汤·{i + 1}": [B.x + dx + 0.5, B.y + 3.5] for i, dx in enumerate((5, 6, 8, 9))}
    # 露天岩汤池子浅（水面约第 2.3～3.3 行）：点放在水面靠前（0.5 会把人头画到池后的竹篱上），仍在第 3 行那格里
    ONSEN_SOAK[map_id].update({f"{side}汤·5": [O.x + 5.5, O.y + 1.15], f"{side}汤·6": [O.x + 8.5, O.y + 1.15]})
    return h


def _change_room(bath_id, title, side):
    """更衣室（2026-11-16）：南口回大堂（落在大堂的男汤、女汤门帘下），后墙正中两格门帘进浴场（落在浴场的“进门”）。
    两头的出口：南口 → room_onsen_bath（到达点名“进门”），北口 → 浴场（到达点名“浴场口”）。换衣服的画面由换图时的黑一下带过。"""
    h = House(bath_id + "_change", title, [(5, [("C", side + "更衣室", 10, WASHI, WOOD)])])
    R = h.r["C"]
    ex = h.W // 2
    h.g.cell("o", ex, h.H - 1)
    h.g.exits.append({"at": [ex, h.H - 1], "size": [1, 1], "to": "room_onsen_bath", "text": "回大堂", "arrive": [ex + 0.5, h.H - 1.5],
                      "point": side + "汤门帘", "arrive_name": "进门"})
    h.keep.add((ex, h.H - 2))
    h.start = (ex, h.H - 2)
    x, y = R.x + 4, R.y
    for c in [(x, y), (x + 1, y)]:
        h.g.cell("o", *c)
        h.keep.add((c[0], c[1] + 1))
    h.g.exits.append({"at": [x, y], "size": [2, 1], "to": bath_id, "text": "浴场", "arrive": [x + 1.0, y + 1.5], "point": "进门",
                      "arrive_name": "浴场口"})
    h.w("C", "onsen_noren_blue" if side == "男" else "onsen_noren_red", 5.0, 2.6)
    h.f("C", "onsen_locker_row", 0, 0, 4, 1)
    h.f("C", "onsen_locker_row", 6, 0, 4, 1)
    h.f("C", "onsen_lobby_bench", 0, 2, 1, 2)
    h.f("C", "onsen_lobby_bench", 9, 2, 1, 2)
    h.spot("C", side + "更衣处", 2, 1)
    return h


@building
def onsen_bath():
    a = House("room_onsen_bath", "汤屋", [(6, [("A", "大堂", 16, BOARDS, WOOD)])], ("汤屋", "cloud_onsen"))
    for side, dx, to in (("男", 1, "room_onsen_men"), ("女", 13, "room_onsen_women")):
        R = a.r["A"]
        x, y = R.x + dx, R.y
        for c in [(x, y), (x + 1, y)]:
            a.g.cell("o", *c)
            a.keep.add((c[0], c[1] + 1))
        # 2026-11-16：门帘后面先是更衣室（to + "_change"），穿过更衣室才到浴场
        a.g.exits.append({"at": [x, y], "size": [2, 1], "to": to + "_change", "text": side + "汤", "arrive": [x + 1.0, y + 1.5], "point": "进门",
                          "arrive_name": side + "汤门帘"})
        a.w("A", "onsen_noren_blue" if side == "男" else "onsen_noren_red", dx + 1.0, 2.6)
    a.f("A", "onsen_bath_counter", 5, 1, 6, 1); a.spot("A", "柜台后", 7, 0); a.spot("A", "柜台前", 7, 2); a.spot("A", "大堂", 12, 4)
    a.f("A", "onsen_milk_fridge", 11, 0, 2, 1)
    a.f("A", "onsen_lobby_bench", 0, 3, 1, 2); a.f("A", "onsen_lobby_bench", 15, 3, 1, 2)
    a.w("A", "window_shoji", 8.0, 2.35)
    return (a, _bath_side("room_onsen_men", "汤屋·男汤", "男"), _bath_side("room_onsen_women", "汤屋·女汤", "女"),
            _change_room("room_onsen_men", "汤屋·男更衣室", "男"), _change_room("room_onsen_women", "汤屋·女更衣室", "女"))


# ====================================================================== 流萤村博物馆（2026-11-13，主管派、虫子会话做系统）
# 两层：museum_1f、museum_2f（名字“流萤村博物馆 一楼／二楼”），楼梯互通。外观在流萤商店街广场西南（x29～41、y58～65），门朝南。
# 2026-11-13 主管：照真实小博物馆重排——展柜靠墙一排加中间一组“岛”，留出参观动线；每厅有自己的地面、绿植、长凳、立牌、墙上挂画或标本、
# 灯下光斑、窗；门厅放大，服务台在右后、正中一件镇馆展品、门洞旁立牌；楼梯用整段的楼梯图。缺的图（厅牌图标、镇馆展品、壁灯、各厅墙挂等）
# 列在 art_work/museum_20261113/README.md 末节；第二批图（mu_05～mu_11）已切进 assets/map_interior/museum/ 换上。
# 每个展柜一格，点“<厅>_<两位序号>”在展柜正前方那一格（能走），玩家站在点上对着展柜按 E；展品画在点上方一格（museum_view.gd）。
MUSEUM_CASES = {"F": ("fish", "tank"), "I": ("insect", "specimen"), "C": ("crop", "shelf"), "G": ("forage", "bamboo"),
                "M": ("mineral", "glass"), "R": ("relic", "plinth"), "D": ("food", "table")}  # 展柜图 assets/map_interior/museum/museum_case_<名>.png
MUSEUM_COUNTS = {"F": 0, "I": 10, "C": 14, "G": 4, "M": 10, "R": 10, "D": 20}   # 和 runtime/museum.gd 的展柜数一致
LIGHT = "museum/museum_light_pool"   # 灯下的暖色光斑（平铺在地上，不挡路）


def _museum_cases(h, key, cells):
    """一间展厅的展柜：cells 是 [(dx, dy), …]（按序号顺序），点在每个展柜正前方一格。"""
    prefix, art = MUSEUM_CASES[key]
    R = h.r[key]
    for n, (dx, dy) in enumerate(cells, 1):
        front = (R.x + dx, R.y + dy + 1)
        assert R.has(*front) and h.g.g[front[1]][front[0]] == "_", (h.id, key, dx, dy, "展柜前面站不了人")
        h.f(key, "museum/museum_case_" + art, dx, dy)
        h.g.spots["%s_%02d" % (prefix, n)] = [front[0] + 0.5, front[1] + 0.5]
        h.keep.add(front)
    assert len(cells) == MUSEUM_COUNTS[key], (h.id, key, len(cells))


def _row(x0, x1, dy):
    return [(dx, dy) for dx in range(x0, x1 + 1)]


def _arch(h, key, dx, to, point, arrive_name, art):
    """通另一张室内图的拱门（2 格宽，靠后墙，和楼梯一样是出口格）：point 是那边的落点名，arrive_name 是这边落点名。"""
    R = h.r[key]
    x, y = R.x + dx, R.y
    for c in [(x, y), (x + 1, y)]:
        assert h.g.g[c[1]][c[0]] == "_" and c not in h.keep, (h.id, "拱门", c)
        h.g.cell("o", *c)
        h.stair_cells.add(c)
    h.g.exits.append({"at": [x, y], "size": [2, 1], "to": to, "text": "进去", "arrive": [x + 1.0, y + 1.5],
                      "point": point, "arrive_name": arrive_name})
    h.keep.update({(x, y + 1), (x + 1, y + 1)})
    h.furn.append(["stair", "拱门", x, y, 2, 1, art])


def _exhibits(h, area):
    """参观式展区的展柜（2026-11-16，config/museum_exhibits.json）：每个展柜占的格子挡路，画面由游戏里的展柜节点画
    （ui/museum/exhibit_case.gd，缸、鱼都是动的），这里只记 "cell"；展柜正前方一排中间放点位 exhibit_<编号>。"""
    data = json.loads((ROOT / "config" / "museum_exhibits.json").read_text(encoding="utf-8"))
    for hall in data["halls"]:
        if hall["area"] != area:
            continue
        key = hall["room"]
        for case in hall["cases"]:
            dx, dy, w, hh = case["cell"]
            x, y = h._cells(key, dx, dy, w, hh, "展柜:" + case["id"])
            h.furn.append(["cell", "展柜:" + case["id"], x, y, w, hh])
            h.spot(key, "exhibit_" + case["id"], dx + w // 2, dy + hh)


def _lights(h, key, spots):
    for dcx, dcy in spots:
        h.r_(key, LIGHT, dcx, dcy)


@building
def museum():
    a = House("museum_1f", "流萤村博物馆 一楼",
              [(7, [("F", "鱼厅", 13, PLASTER, TILE), ("L", "楼梯厅", 12, BOARDS, CHECKER), ("C", "农作物与花厅", 13, PLASTER, WOOD)]),
               (8, [("I", "虫厅", 13, PLASTER, HERRING), ("H", "门厅", 12, BOARDS, CHECKER), ("G", "山野采集厅", 13, PLASTER, WOOD)])],
              ("博物馆", "shop_street"))
    b = House("museum_2f", "流萤村博物馆 二楼",
              [(7, [("M", "矿石宝石厅", 13, PLASTER, HERRING), ("S", "楼梯厅", 12, BOARDS, CHECKER), ("R", "化石古物厅", 13, PLASTER, WOOD)]),
               (8, [("D", "料理与加工品厅", 40, PLASTER, TILE)])])
    a.stairs("L", 5, "museum_2f", True)
    a.furn[-1].append("museum/museum_stairs_up")
    b.stairs("S", 5, "museum_1f", False)
    b.furn[-1].append("museum/museum_stairs_down")
    for x, y in (("F", "L"), ("L", "C"), ("I", "H"), ("H", "G"), ("F", "I"), ("C", "G"), ("L", "H")):
        a.door(x, y)
    for x, y in (("M", "S"), ("S", "R"), ("M", "D"), ("S", "D"), ("R", "D")):
        b.door(x, y)

    # ---------- 一楼 ----------
    # 门厅：大门在下沿正中（dx6），上面通楼梯厅（dx5），左右门洞通虫厅、山野采集厅（最下一排）。
    # 服务台在右后，佐伯站台后、玩家站台前；正中一件镇馆展品（先用宝物殿的台座顶上）；门洞旁各一块指路立牌。
    a.f("H", "museum/museum_desk", 8, 1, 3, 1)
    a.spot("H", "服务台", 9, 0)
    a.spot("H", "服务台前", 9, 2)
    a.spot("H", "大门", 6, 6)
    a.r_("H", "museum/museum_entry_mat", 6.5, 6.4)
    a.f("H", "museum/museum_centerpiece", 5, 3, 3, 1)
    a.f("H", "f_grandclock", 0, 0)
    a.f("H", "museum/museum_floor_lamp", 11, 0)
    a.f("H", "f_plantstand", 3, 0)
    a.f("H", "museum/museum_bench", 1, 3, 2, 1)
    a.f("H", "museum/museum_signstand", 0, 6)
    a.f("H", "museum/museum_signstand", 11, 6)
    a.f("H", "f_plantstand", 2, 7)
    a.f("H", "f_rubberplant", 10, 7)
    a.w("H", "window_glass", 2.0, 2.35)
    a.w("H", "f_painting_wide", 9.5, 1.5)
    a.w("H", "museum/museum_sconce", 4.0, 1.95)
    a.w("H", "museum/museum_sconce", 7.2, 1.95)
    _lights(a, "H", [(6.5, 3.6), (9.5, 1.8), (2.0, 4.0)])
    # 楼梯厅：正中一段整楼梯，两边绿植、长凳，圆地毯，墙上挂画、开窗。
    a.f("L", "f_plantstand", 3, 0)
    a.f("L", "f_plantstand", 8, 0)
    a.f("L", "f_rubberplant", 0, 0)
    a.f("L", "museum/museum_floor_lamp", 11, 0)
    a.f("L", "museum/museum_bench", 1, 3, 2, 1)
    a.f("L", "museum/museum_bench", 9, 3, 2, 1)
    a.r_("L", "museum/museum_runner", 6.0, 4.0)
    a.w("L", "window_glass", 2.5, 2.35)
    a.w("L", "window_glass", 9.5, 2.35)
    a.w("L", "museum/museum_sconce", 4.2, 1.95)
    a.w("L", "museum/museum_sconce", 7.8, 1.95)
    _lights(a, "L", [(6.0, 2.2), (2.0, 4.2), (10.0, 4.2)])
    # 鱼厅（2026-11-16 改成水族馆前厅，docs/gameplay/博物馆展区.md）：小水槽撤掉，后墙正中拱门通水族馆 museum_aquarium；
    # 墙上鱼拓、木雕鱼、一扇窗，两边绿植、长凳。
    _arch(a, "F", 5, "museum_aquarium", "进门", "水族馆门口", "museum/museum_aquarium_arch")
    a.f("F", "f_rubberplant", 0, 0)
    a.f("F", "f_rubberplant", 12, 0)
    a.f("F", "f_plantstand", 3, 0)
    a.f("F", "f_plantstand", 8, 0)
    a.f("F", "museum/museum_signstand", 3, 4)
    a.f("F", "museum/museum_bench", 1, 6, 2, 1)
    a.f("F", "museum/museum_bench", 9, 6, 2, 1)
    a.w("F", "window_glass", 2.0, 2.35)
    a.w("F", "f_gyotaku", 10.2, 1.75)
    a.w("F", "sawdust_fish", 0.5, 1.8)
    a.w("F", "museum/museum_plaque_fish", 12.0, 1.6)
    a.w("F", "museum/museum_sconce", 4.2, 1.95)
    a.w("F", "museum/museum_sconce", 7.8, 1.95)
    _lights(a, "F", [(6.0, 4.4), (6.0, 1.4)])
    # 虫厅：后墙两组标本箱（正中是通鱼厅的门洞），中间一组四个；两角高标本柜，墙上虫框。
    _museum_cases(a, "I", _row(1, 3, 0) + _row(9, 11, 0) + _row(4, 7, 4))
    a.f("I", "specimen_cabinet", 0, 0)
    a.f("I", "specimen_cabinet", 12, 0)
    a.f("I", "f_plantstand", 4, 0)
    a.f("I", "f_plantstand", 8, 0)
    a.f("I", "museum/museum_signstand", 3, 4)
    a.f("I", "museum/museum_bench", 2, 7, 2, 1)
    a.f("I", "museum/museum_bench", 8, 7, 2, 1)
    a.f("I", "f_rubberplant", 0, 7)
    a.w("I", "f_bugframe", 2.0, 1.75)
    a.w("I", "f_bugframe", 11.0, 1.75)
    a.w("I", "window_glass", 4.5, 2.35)
    a.w("I", "window_glass", 8.5, 2.35)
    a.w("I", "museum/museum_plaque_insect", 12.2, 1.6)
    a.w("I", "museum/museum_sconce", 3.0, 1.95)
    a.w("I", "museum/museum_sconce", 9.9, 1.95)
    _lights(a, "I", [(6.0, 4.4), (2.5, 1.4), (10.5, 1.4)])
    # 农作物与花厅：靠墙一排层架，中间三个；盆花、窗。
    _museum_cases(a, "C", _row(1, 11, 0) + _row(5, 7, 4))
    a.f("C", "f_plantstand", 0, 0)
    a.f("C", "f_rubberplant", 12, 0)
    a.f("C", "f_plantstand", 9, 4)
    a.f("C", "museum/museum_signstand", 4, 4)
    a.f("C", "museum/museum_bench", 2, 6, 2, 1)
    a.f("C", "museum/museum_bench", 9, 6, 2, 1)
    a.r_("C", "museum/museum_runner", 6.5, 2.6)
    a.w("C", "window_glass", 3.5, 2.35)
    a.w("C", "museum/museum_frame_pressed", 6.5, 1.75)
    a.w("C", "window_glass", 9.5, 2.35)
    a.w("C", "museum/museum_plaque_crop", 1.0, 1.6)
    a.w("C", "museum/museum_sconce", 5.1, 1.95)
    a.w("C", "museum/museum_sconce", 7.9, 1.95)
    _lights(a, "C", [(6.5, 4.4), (3.5, 1.4), (9.5, 1.4)])
    # 山野采集厅：四个竹编台围成一组在中间，后墙一排绿植、一幅山景，像走进林子。
    _museum_cases(a, "G", _row(4, 7, 3))
    for dx, art in ((1, "f_rubberplant"), (3, "f_plantstand"), (9, "f_plantstand"), (11, "f_rubberplant"), (12, "f_bonsai")):
        a.f("G", art, dx, 0)
    a.f("G", "museum/museum_signstand", 3, 3)
    a.f("G", "museum/museum_bench", 5, 7, 2, 1)
    a.f("G", "f_rubberplant", 12, 7)
    a.r_("G", "f_rug_round", 6.0, 5.8)
    a.w("G", "window_glass", 2.5, 2.35)
    a.w("G", "f_painting_wide", 9.5, 1.5)   # 后墙正中 dx6 是通农作物厅的门洞
    a.w("G", "museum/museum_plaque_forage", 0.9, 1.6)
    a.w("G", "museum/museum_sconce", 4.5, 1.95)
    a.w("G", "museum/museum_sconce", 11.5, 1.95)
    _lights(a, "G", [(6.0, 3.6), (2.0, 1.4), (10.0, 1.4)])

    # ---------- 二楼 ----------
    # 楼梯厅：楼梯口两边栏杆、绿植，长凳，墙上挂画、窗。
    b.f("S", "f_plantstand", 3, 0)
    b.f("S", "f_plantstand", 8, 0)
    b.f("S", "f_rubberplant", 0, 0)
    b.f("S", "museum/museum_floor_lamp", 11, 0)
    b.f("S", "museum/museum_bench", 1, 3, 2, 1)
    b.f("S", "museum/museum_bench", 9, 3, 2, 1)
    b.r_("S", "museum/museum_runner", 6.0, 4.0)
    b.w("S", "window_glass", 2.5, 2.35)
    b.w("S", "window_glass", 9.5, 2.35)
    b.w("S", "museum/museum_sconce", 4.2, 1.95)
    b.w("S", "museum/museum_sconce", 7.8, 1.95)
    _lights(b, "S", [(6.0, 2.2), (2.0, 4.2), (10.0, 4.2)])
    # 矿石宝石厅：靠墙两组玻璃柜，中间一组两个；两角高柜、窗。
    _museum_cases(b, "M", _row(1, 4, 0) + _row(8, 11, 0) + _row(5, 6, 4))
    b.f("M", "specimen_cabinet", 0, 0)
    b.f("M", "specimen_cabinet", 12, 0)
    b.f("M", "f_plantstand", 6, 0)
    b.f("M", "museum/museum_signstand", 4, 4)
    b.f("M", "museum/museum_bench", 1, 6, 2, 1)
    b.f("M", "museum/museum_bench", 9, 6, 2, 1)
    b.w("M", "window_glass", 3.0, 2.35)
    b.w("M", "museum/museum_frame_rock", 6.5, 1.75)
    b.w("M", "window_glass", 10.0, 2.35)
    b.w("M", "museum/museum_plaque_mineral", 12.0, 1.6)
    b.w("M", "museum/museum_sconce", 4.75, 1.95)
    b.w("M", "museum/museum_sconce", 8.25, 1.95)
    _lights(b, "M", [(6.0, 4.4), (2.5, 1.4), (10.0, 1.4)])
    # 化石古物厅：同上，台座柜；墙上挂画。
    _museum_cases(b, "R", _row(1, 4, 0) + _row(8, 11, 0) + _row(5, 6, 4))
    b.f("R", "f_grandclock", 0, 0)
    b.f("R", "f_rubberplant", 12, 0)
    b.f("R", "f_plantstand", 6, 0)
    b.f("R", "museum/museum_signstand", 4, 4)
    b.f("R", "museum/museum_bench", 1, 6, 2, 1)
    b.f("R", "museum/museum_bench", 9, 6, 2, 1)
    b.w("R", "window_glass", 3.0, 2.35)
    b.w("R", "museum/museum_frame_fossil", 6.5, 1.75)
    b.w("R", "window_glass", 10.0, 2.35)
    b.w("R", "museum/museum_plaque_relic", 0.9, 1.6)
    b.w("R", "museum/museum_sconce", 4.75, 1.95)
    b.w("R", "museum/museum_sconce", 8.25, 1.95)
    _lights(b, "R", [(6.0, 4.4), (2.5, 1.4), (10.0, 1.4)])
    # 料理与加工品厅（最大）：后墙四组模型长桌（避开三个门洞），中间两组岛；长凳、绿植、挂画、窗。
    _museum_cases(b, "D", _row(2, 4, 0) + _row(9, 11, 0) + _row(23, 25, 0) + _row(35, 37, 0) + _row(12, 15, 4) + _row(24, 27, 4))
    for dx, art in ((0, "f_rubberplant"), (13, "f_plantstand"), (17, "f_plantstand"), (21, "f_plantstand"), (39, "museum/museum_floor_lamp")):
        b.f("D", art, dx, 0)
    b.f("D", "museum/museum_signstand", 11, 4)
    b.f("D", "museum/museum_signstand", 28, 4)
    for dx in (3, 19, 33):
        b.f("D", "museum/museum_bench", dx, 7, 2, 1)
    b.f("D", "f_bonsai", 0, 7)
    b.f("D", "f_bonsai", 39, 7)
    b.r_("D", "museum/museum_runner", 13.5, 6.4)
    b.r_("D", "museum/museum_runner", 25.5, 6.4)
    b.f("D", "museum/museum_food_display", 18, 4, 3, 1)   # 正对楼梯厅门洞的料理大展台（只是摆设）
    for dcx in (3.5, 15.0, 27.5, 36.5):
        b.w("D", "window_glass", dcx, 2.35)
    for dcx in (10.0, 30.5):
        b.w("D", "museum/museum_frame_food", dcx, 1.75)
    b.w("D", "museum/museum_plaque_food", 17.5, 1.6)
    b.w("D", "museum/museum_sconce", 12.5, 1.95)
    b.w("D", "museum/museum_sconce", 23.0, 1.95)
    _lights(b, "D", [(13.5, 4.4), (25.5, 4.4), (3.5, 1.4), (10.0, 1.4), (24.0, 1.4), (36.5, 1.4), (19.5, 4.0)])
    # ---------- 水族馆（2026-11-16，docs/gameplay/博物馆展区.md）----------
    # 一间 30×16 的暗厅，从鱼厅北墙拱门进；北墙整面是外洋墙缸，中间两排岛式缸，都正面朝南；缸和鱼由展区表画。
    c = House("museum_aquarium", "流萤村博物馆 水族馆", [(16, [("A", "水族馆", 30, COASTAL, "floor_slate")])], ("水族馆", "museum_1f"))
    _exhibits(c, "museum_aquarium")
    c.f("A", "museum/museum_bench", 5, 13, 2, 1)
    c.f("A", "museum/museum_bench", 21, 13, 2, 1)
    c.f("A", "f_rubberplant", 0, 15)
    c.f("A", "f_rubberplant", 29, 15)
    return (a, b, c)


# ====================================================================== 斗虫塔（2026-11-13，主管定位置、斗虫会话定规格）
# 外观在流萤商店街杂货店东边（x35～39、y23～30），门 (36,30) 进一楼大厅。区域 bug_tower_1f～bug_tower_10f，一层一份图（同一段的几层格局、墙地一样）：
# 1 层大厅；2～4 层“木板间”；5～7 层“漆间”；8～9 层“石庭间”；10 层“名人战”。每层 12×10：上楼楼梯在上方（去上一层的“下楼口”），
# 下楼口在下方（去下一层的“上楼口”；1 层下方是大门，回商店街）；10 层没有上楼。楼层锁斗虫会话在 game_session._room_locked 拦，图上不做。
# 点位：守关人（斗盆台后）、斗盆台（台子正前方，玩家站这里；台子 3×2 挡路、四周能走）、观众_1～4（两侧）；
# 1 层另有柜台后（榊怜司）、柜台前（楼层榜、练习赛、观赛都从这里开）、楼层榜前、战绩簿前。摆设先用色块占位（图在斗虫会话 art_work/battle_tower_20261113）。
TOWER_STYLE = {1: ("大厅", BOARDS, WOOD), 2: ("木板间", BOARDS, WOOD), 5: ("漆间", SHRINE, DARK), 8: ("石庭间", EARTH, DOMA), 10: ("名人战", WASHI, TATAMI)}


def _tower_style(n):
    return TOWER_STYLE[max(k for k in TOWER_STYLE if k <= n)]


def _tower_up(h, n):
    R = h.r["A"]
    x, y = R.x + 5, R.y
    for c in [(x, y), (x + 1, y)]:
        h.g.cell("o", *c)
        h.stair_cells.add(c)
    h.g.exits.append({"at": [x, y], "size": [2, 1], "to": "bug_tower_%df" % (n + 1), "text": "上楼", "arrive": [x + 1.0, y + 1.5],
                      "point": "下楼口", "arrive_name": "上楼口"})
    h.keep.update({(x, y + 1), (x + 1, y + 1)})
    h.furn.append(["stair", "上楼", x, y, 2, 1, "tower/stairs_up"])


def _tower_down(h, n):
    ex = h.W // 2
    h.g.cell("o", ex, h.H - 1)
    h.g.exits.append({"at": [ex, h.H - 1], "size": [1, 1], "to": "bug_tower_%df" % (n - 1), "text": "下楼", "arrive": [ex + 0.5, h.H - 1.5],
                      "point": "上楼口", "arrive_name": "下楼口"})
    h.keep.add((ex, h.H - 2))
    h.start = (ex, h.H - 2)
    h.furn.append(["p", "tower/stairs_down", ex + 0.5, h.H])  # 下楼口的图（不挡路）


@building
def bug_tower():
    out = []
    for n in range(1, 11):
        name, wall, floor = _tower_style(n)
        title = "斗虫塔·一楼大厅" if n == 1 else "斗虫塔·%d 层%s" % (n, name)
        h = House("bug_tower_%df" % n, title, [(10, [("A", name, 12, wall, floor)])], ("斗虫塔", "shop_street") if n == 1 else None)
        if n > 1:
            _tower_down(h, n)
        if n < 10:
            _tower_up(h, n)
        bowl = {"大厅": "wood", "木板间": "wood", "漆间": "lacquer", "石庭间": "stone", "名人战": "master"}[name]
        h.f("A", "tower/bowl_" + bowl, 4, 4, 3, 2)
        h.spot("A", "斗盆台", 5, 6)
        h.spot("A", "守关人", 5, 3)
        if n == 1:
            h.f("A", "tower/counter", 0, 2, 3, 1)
            h.spot("A", "柜台后", 1, 1)
            h.spot("A", "柜台前", 1, 3)
            h.f("A", "tower/floor_board", 8, 0, 3, 1)  # 楼层榜（十格）立在后墙前
            h.spot("A", "楼层榜前", 9, 1)
            h.f("A", "tower/record_desk", 10, 6)
            h.spot("A", "战绩簿前", 10, 7)
        else:
            for i, (dx, dy) in enumerate([(1, 4), (1, 7), (10, 4), (10, 7)]):
                h.spot("A", "观众_%d" % (i + 1), dx, dy)
            seat = "tower/cushions" if name in ("漆间", "名人战") else "tower/bench"
            h.f("A", seat, 0, 5, 3, 1)  # 两侧观众席，观众站在席后和席前
            h.f("A", seat, 9, 5, 3, 1)
            if name == "漆间":
                h.w("A", "tower/lantern_red", 2.0, 1.9)
                h.w("A", "tower/lantern_red", 10.0, 1.9)
            elif name == "石庭间":
                h.f("A", "tower/bronze_lantern", 0, 0)
                h.f("A", "tower/bronze_lantern", 11, 0)
            elif name == "名人战":
                h.f("A", "tower/gold_screen", 8, 0, 3, 1)
                h.w("A", "tower/shimenawa", 5.5, 1.3)
        out.append(h)
    return tuple(out)


def _onsen_soak_points():
    for map_id, pts in ONSEN_SOAK.items():
        path = OUT / f"{map_id}.json"
        data = json.loads(path.read_text(encoding="utf-8"))
        data["spots"].update(pts)
        path.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")



# ---------- 2026-11-17 其余各户室内特色物和卧室地毯：自动找位置 ----------
# 物件清单 art_work/house_redo_20261116/interior/items2.json（每件给类型和摆法依据），这里按房间格子自动找位置：
# 墙上（后墙空处，避开窗、门洞、已有挂件）、地上占格（靠后墙或侧墙的空格，放下后整张图仍然处处走得到，否则换一格）、
# 桌面（摆在指名那件家具顶上）、旁边地上（指名那件家具旁边的空地，不挡路）。地毯铺在卧室下半间正中（不挡路）。
_ITEMS2 = Path(__file__).resolve().parents[3] / "art_work/house_redo_20261116/interior/items2.json"
_NPC_INDEX = Path(__file__).resolve().parents[3] / "assets/map_interior/npc/index.json"
RUGS_20261117 = {
    "room_grocery_2f": {"D": "rug07", "E": "rug10", "F": "rug03", "G": "rug05"}, "room_smithy_2f": {"D": "rug04", "E": "rug11", "F": "rug14"},
    "room_hamano": {"D": "rug16", "E": "rug09", "F": "rug15"}, "room_clinic_2f": {"F": "rug06", "G": "rug12"},
    "room_mayor_2f": {"D": "rug02"}, "room_asakura": {"B": "rug04"}, "room_asakura_2f": {"D": "rug14", "E": "rug11"},
    "room_kuze": {"A": "rug16", "C": "rug06"}, "room_saegusa": {"C": "rug06", "D": "rug12"}, "room_kuno": {"B": "rug08"},
    "room_takahashi_2f": {"C": "rug10", "D": "rug12"}, "room_shared_2f": {"D": "rug09", "E": "rug08"},
    "room_kashiwagi_2f": {"D": "rug02", "E": "rug14", "F": "rug15"}, "room_nomura_2f": {"D": "rug07", "E": "rug03"},
    "room_katayama_2f": {"E": "rug02"}, "room_restaurant_2f": {"D": "rug13", "E": "rug11", "F": "rug10"},
    "room_carpenter_2f": {"F": "rug13", "G": "rug16"}, "room_dyework_2f": {"D": "rug01", "E": "rug13"},
    "room_forester": {"C": "rug06"}, "room_forester_2f": {"D": "rug15"}, "room_ranch_2f": {"E": "rug07", "F": "rug05"},
    "room_research": {"D": "rug12", "E": "rug14"}, "room_boat": {"C": "rug09", "D": "rug06"},
}


def _reach_ok(h):
    g = h.g
    sx, sy = h.start
    seen, todo = {(sx, sy)}, [(sx, sy)]
    while todo:
        x, y = todo.pop()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < g.w and 0 <= ny < g.h and (nx, ny) not in seen and g.g[ny][nx] in WALK:
                seen.add((nx, ny))
                todo.append((nx, ny))
    if any((int(px), int(py)) not in seen for px, py in g.spots.values()):
        return False
    return all((x, y) in seen for y in range(g.h) for x in range(g.w) if g.g[y][x] in WALK)


def _base(h, R, hint):
    for it in h.furn:
        if it[0] in ("f", "ph") and (it[1] == hint) and R.x <= it[2] < R.x + R.w and R.y <= it[3] < R.y + R.h:
            return it
    return None


def _base_art(h, it):
    if it[0] == "f":
        return it[1]
    index = json.loads(_NPC_INDEX.read_text(encoding="utf-8"))
    room = h.id.replace("room_", "")
    hits = [k for k, v in index.items() if v.get("name") == it[1] and room in str(v.get("use", ""))] or \
           [k for k, v in index.items() if v.get("name") == it[1]]
    return "npc/" + hits[0] if hits else None


def _wall_x(h, R, w=1.0):
    taken = []
    for it in h.furn:
        if it[0] in ("w", "wph") and R.x - 0.5 <= it[2] <= R.x + R.w + 0.5 and R.beam <= it[3] <= R.beam + 3:
            half = (float(it[4]) if it[0] == "wph" else 1.3) / 2
            taken.append((it[2] - half, it[2] + half))
    for gx, gy in h.gaps:
        if R.beam <= gy <= R.beam + 2 and R.x <= gx < R.x + R.w:
            taken.append((gx - 0.2, gx + 1.2))
    best, score = None, -1
    c = R.x + w / 2 + 0.15
    while c <= R.x + R.w - w / 2 - 0.15:
        lo, hi = c - w / 2 - 0.1, c + w / 2 + 0.1
        if not any(a < hi and lo < b for a, b in taken):
            d = min([abs(c - (a + b) / 2) for a, b in taken] + [9])
            free_below = h.g.g[R.y][int(c)] == "_"
            sc = d + (2 if free_below else 0)
            if sc > score:
                best, score = c, sc
        c += 0.25
    return best


def _auto_extras(h):
    if not _ITEMS2.exists():
        return
    data = json.loads(_ITEMS2.read_text(encoding="utf-8"))
    on_count = {}
    for house in data["items"].values():
        for iid, name, _desc, kind, map_id, key, hint in house:
            if map_id != h.id:
                continue
            R = h.r[key]
            art = f"npc/ni_x17_{iid}"
            if kind == "wall":
                x = _wall_x(h, R)
                if x is not None:
                    h.furn.append(["wph", name, x, R.beam + 2.0, 1.0, 0.8, "专属"])
                continue
            if kind == "floor":
                cands = [(dx, 0) for dx in range(R.w)] + [(0, dy) for dy in range(1, R.h)] + [(R.w - 1, dy) for dy in range(1, R.h)]
                cands.sort(key=lambda c: -sum(h.g.g[R.y + c[1] + oy][R.x + c[0] + ox] == "L" for ox, oy in ((1, 0), (-1, 0))))
                for dx, dy in cands:
                    x, y = R.x + dx, R.y + dy
                    if h.g.g[y][x] != "_" or (x, y) in h.keep or (x, y) in h.stair_cells:
                        continue
                    h.g.cell("L", x, y)
                    if _reach_ok(h):
                        h.furn.append(["ph", name, x, y, 1, 1, "专属"])
                        break
                    h.g.cell("_", x, y)
                continue
            base = _base(h, R, hint)
            if kind == "top" and base is not None and _base_art(h, base):
                n = on_count.get(id(base), 0)
                on_count[id(base)] = n + 1
                cx = base[2] + base[4] / 2 + (n - 0.0) * 0.35 - 0.15 * (base[4] > 1)
                h.furn.append(["on", art, _base_art(h, base), cx, base[3] + base[5]])
                continue
            # 旁边地上（top 找不到底座时也走这里）
            spots = []
            if base is not None:
                by = base[3] + base[5] - 1
                spots = [(base[2] + base[4], by), (base[2] - 1, by), (base[2], by + 1)]
            spots += [(R.x + dx, R.y + 1) for dx in range(R.w)]
            for x, y in spots:
                if R.x <= x < R.x + R.w and R.y <= y < R.y + R.h and h.g.g[y][x] == "_":
                    h.furn.append(["p", art, x + 0.5, y + 0.95])
                    break
    for key, rug in RUGS_20261117.get(h.id, {}).items():
        R = h.r[key]
        if any(it[0] == "r" and R.x <= it[2] < R.x + R.w and R.y <= it[3] < R.y + R.h for it in h.furn):
            continue
        h.furn.insert(0, ["r", f"npc/ni_x17_{rug}", R.x + R.w / 2, R.y + R.h - 1.6])

def _fill_interiors_20261119(h):
    """2026-11-19 补充染坊、片山家、朝仓家二楼成组家具与摆件，保持走廊合理宽度。"""
    hid = h.id
    if hid == "room_dyework":
        # 染场 0_B [1,2,11,7]
        h.f("0_B", "f_basket", 9, 2, 1, 1)
        h.f("0_B", "f_cupboard", 10, 2, 1, 1)
        h.f("0_B", "npc/ni_g_kitchen_1_5", 11, 2, 1, 1)
        h.f("0_B", "f_dtable", 10, 4, 2, 1)
        h.on("0_B", "prop_cloth_pouches", "f_dtable", 10.6, 5.0)
        h.f("0_B", "npc/ni_g_books_2_1", 9, 4, 1, 1)
        h.f("0_B", "f_coatrack", 1, 6, 1, 1)
        h.f("0_B", "seating/ranch_stool", 1, 7, 1, 1)
        h.f("0_B", "f_rubberplant", 6, 7, 1, 1)
        h.w("0_B", "npc/ni_g_walls_1_2", 6.5, 1.0)
        h.w("0_B", "window_shoji", 10.5, 2.35)
        # 厨房兼餐厅 0_C [13,2,7,7]
        h.f("0_C", "f_fridge", 18, 2, 1, 1)
        h.f("0_C", "f_ricejar", 19, 2, 1, 1)
        h.f("0_C", "f_teacab", 19, 4, 1, 1)
        h.on("0_C", "npc/ni_g_kitchen_2_6", "sv:f01_01", 16.0, 5.0)
        h.w("0_C", "npc/ni_g_kitchen_2_1", 14.5, 1.0)
        h.w("0_C", "f_wallclock", 18.5, 1.0)
        # 洗手间 W [21,2,4,7]
        h.f("W", "f_washer", 21, 5, 1, 1)
        h.f("W", "npc/ni_g_bedroom_1_8", 21, 6, 1, 1)
        h.f("W", "npc/ni_g_plants_1_1", 24, 6, 1, 1)
        h.w("W", "npc/ni_g_walls_2_4", 23.5, 1.0)
        # 店面 0_A [1,12,20,7]（门口 10,18；门洞 x=8,17 顶部，20,17 右侧）
        h.f("0_A", "f_rubberplant", 1, 15, 1, 1)
        h.f("0_A", "f_coatrack", 1, 18, 1, 1)
        h.f("0_A", "f_basket", 9, 13, 1, 1)
        h.f("0_A", "f_shelf_wide", 11, 12, 2, 1)
        h.f("0_A", "f_teacab", 18, 12, 1, 1)
        h.f("0_A", "npc/ni_g_lamps_1_1", 20, 12, 1, 1)
        h.r_("0_A", "f_rug_rect", 17.0, 16.0)
        h.f("0_A", "f_lowtable", 16, 15, 2, 1)
        h.on("0_A", "npc/ni_g_kitchen_2_6", "f_lowtable", 17.0, 16.0)
        h.f("0_A", "seating/rattan_chair_right", 15, 15, 1, 1)
        h.f("0_A", "seating/rattan_chair_left", 18, 15, 1, 1)
        h.p("0_A", "f_cushion", 17.0, 16.75)
        h.f("0_A", "npc/ni_g_entry_1_2", 12, 18, 1, 1)
        h.f("0_A", "f_bonsai", 8, 18, 1, 1)
        h.w("0_A", "npc/ni_g_walls_1_2", 6.5, 1.0)
        h.w("0_A", "f_wallclock", 10.5, 1.0)
        h.w("0_A", "npc/ni_g_walls_1_1", 18.5, 1.0)
        # 楼梯间 0_H [22,12,3,7]
        h.f("0_H", "npc/ni_g_plants_1_1", 24, 14, 1, 1)
        h.f("0_H", "f_basket", 24, 18, 1, 1)
        h.w("0_H", "npc/ni_g_lamps_1_2", 23.5, 1.0)
    elif hid == "room_dyework_2f":
        # 沙耶房间 1_D [1,2,10,7]
        h.f("1_D", "f_wardrobe", 8, 2, 1, 1)
        h.f("1_D", "npc/ni_g_bedroom_1_2", 9, 2, 2, 1)
        h.f("1_D", "f_sewing", 1, 5, 1, 1)
        h.f("1_D", "seating/wood_chair_up", 1, 6, 1, 1)
        h.f("1_D", "npc/ni_g_plants_1_1", 10, 7, 1, 1)
        h.w("1_D", "window_shoji", 2.0, 2.35)
        h.w("1_D", "npc/ni_g_walls_1_2", 9.0, 1.0)
        # 杏的房间 1_E [12,2,8,7]
        h.f("1_E", "npc/ni_g_bedroom_1_5", 18, 2, 1, 1)
        h.on("1_E", "npc/ni_g_lamps_1_6", "npc/ni_g_bedroom_1_5", 18.5, 3.0)
        h.f("1_E", "f_bookshelf", 18, 6, 1, 1)
        h.f("1_E", "npc/ni_g_books_1_3", 19, 6, 1, 1)
        h.f("1_E", "seating/rattan_chair_right", 12, 7, 1, 1)
        h.f("1_E", "npc/ni_g_books_2_1", 13, 7, 1, 1)
        h.w("1_E", "window_shoji", 17.5, 2.35)
        # 小起居间 1_F [1,12,12,7]（家里 spot=4,15；x=6 门洞；x=12,y=13 门洞）
        h.r_("1_F", "f_rug_round", 10.0, 16.5)
        h.f("1_F", "f_tv_color", 7, 12, 1, 1)
        h.f("1_F", "npc/ni_x_home_1_1", 9, 12, 3, 1)
        h.f("1_F", "f_lowtable", 9, 15, 2, 1)
        h.on("1_F", "npc/ni_g_kitchen_2_6", "f_lowtable", 10.0, 16.0)
        h.p("1_F", "f_cushion", 8.5, 15.8)
        h.f("1_F", "f_bookshelf", 1, 17, 1, 1)
        h.f("1_F", "f_lamp", 11, 17, 1, 1)
        h.f("1_F", "f_rubberplant", 12, 17, 1, 1)
        h.w("1_F", "window_shoji", 3.5, 2.35)
        h.w("1_F", "npc/ni_g_walls_1_1", 10.5, 1.0)
        # 走廊 1_H [14,12,11,3]（门洞 x=13,y=13 和 x=17,y=11；楼梯 22,12..23,12）
        h.r_("1_H", "npc/ni_g_entry_1_5", 19.0, 14.0)
        h.f("1_H", "f_plantstand", 14, 12, 1, 1)
        h.f("1_H", "npc/ni_g_lamps_1_1", 20, 12, 1, 1)
        h.f("1_H", "npc/ni_g_plants_1_1", 24, 12, 1, 1)
        h.w("1_H", "npc/ni_g_walls_1_2", 18.5, 1.0)
        h.w("1_H", "f_wallclock", 20.5, 1.0)
    elif hid == "room_katayama":
        # 夫妻卧室 1_E [1,2,11,7]
        h.f("1_E", "npc/ni_g_bedroom_1_5", 6, 3, 1, 1)
        h.on("1_E", "npc/ni_g_elder_1_4", "npc/ni_g_bedroom_1_5", 6.5, 4.0)
        h.f("1_E", "npc/ni_g_elder_1_2", 10, 2, 1, 1)
        h.f("1_E", "seating/rocking_chair_right", 1, 6, 1, 1)
        h.f("1_E", "npc/ni_g_elder_1_3", 2, 6, 1, 1)
        h.f("1_E", "seating/rattan_chair_up", 3, 7, 1, 1)
        h.f("1_E", "f_lamp", 11, 7, 1, 1)
        h.w("1_E", "window_shoji", 5.0, 2.35)
        h.w("1_E", "npc/ni_g_walls_1_3", 7.5, 1.0)
        # 储物间 1_F [13,2,9,7]
        h.r_("1_F", "f_rug_rect", 17.5, 6.4)
        h.f("1_F", "f_shelf_wide", 20, 2, 2, 1)
        h.f("1_F", "npc/ni_g_bedroom_1_8", 13, 6, 1, 1)
        h.f("1_F", "npc/ni_g_books_2_1", 14, 6, 1, 1)
        h.f("1_F", "seating/ranch_stool", 21, 7, 1, 1)
        # 道具间 0_D [23,2,6,7]
        h.r_("0_D", "f_rug_round", 25.5, 6.5)
        h.f("0_D", "npc/ni_g_bedroom_1_2", 25, 2, 2, 1)
        h.f("0_D", "f_coatrack", 23, 5, 1, 1)
        h.f("0_D", "f_lamp", 28, 5, 1, 1)
        h.f("0_D", "seating/wood_chair_up", 24, 7, 1, 1)
        h.w("0_D", "npc/ni_g_walls_2_5", 25.5, 1.0)
        # 走廊 1_H [1,12,37,3]
        h.r_("1_H", "npc/ni_g_entry_1_5", 8.5, 14.0)
        h.r_("1_H", "npc/ni_g_entry_1_5", 19.5, 14.0)
        h.r_("1_H", "npc/ni_g_entry_1_5", 30.5, 14.0)
        h.f("1_H", "f_rubberplant", 2, 12, 1, 1)
        h.f("1_H", "f_grandclock", 12, 12, 1, 1)
        h.f("1_H", "f_plantstand", 22, 12, 1, 1)
        h.f("1_H", "npc/ni_g_plants_1_1", 36, 12, 1, 1)
        h.w("1_H", "npc/ni_g_walls_1_1", 10.5, 1.0)
        h.w("1_H", "npc/ni_g_walls_1_2", 20.5, 1.0)
        h.w("1_H", "npc/ni_g_walls_1_6", 33.5, 1.0)
        # 起居间 0_A [1,18,8,7]（家里 spot=2,22）
        h.f("0_A", "f_teacab", 8, 18, 1, 1)
        h.on("0_A", "npc/ni_f15_katayama_1_7", "f_teacab", 8.5, 19.0)
        h.p("0_A", "f_cushion", 5.5, 19.9)
        h.p("0_A", "f_cushion", 5.5, 22.85)
        h.p("0_A", "f_cushion", 7.45, 21.3)
        h.f("0_A", "f_bonsai", 1, 24, 1, 1)
        h.f("0_A", "f_lamp", 8, 24, 1, 1)
        h.w("0_A", "window_shoji", 2.5, 2.35)
        # 牌棋室 0_B [10,18,6,7]
        h.r_("0_B", "f_rug_round", 12.0, 21.3)
        h.f("0_B", "f_teacab", 15, 18, 1, 1)
        h.f("0_B", "npc/ni_g_books_1_3", 15, 23, 1, 1)
        h.f("0_B", "npc/ni_g_plants_1_1", 10, 24, 1, 1)
        h.w("0_B", "f_wallclock", 13.5, 1.0)
        # 厨房兼餐厅 0_C [17,18,9,7]
        h.f("0_C", "f_ricejar", 24, 18, 1, 1)
        h.f("0_C", "npc/ni_g_kitchen_1_5", 25, 18, 1, 1)
        h.on("0_C", "npc/ni_g_kitchen_2_6", "sv:f01_01", 21.0, 21.0)
        h.f("0_C", "sv:f01_02_down", 20, 19, 1, 1)
        h.f("0_C", "sv:f01_02_up", 21, 21, 1, 1)
        h.f("0_C", "f_rubberplant", 17, 23, 1, 1)
        h.w("0_C", "npc/ni_g_kitchen_2_1", 19.5, 1.0)
        # 洗手间 W [27,18,4,7]
        h.f("W", "f_washer", 27, 21, 1, 1)
        h.f("W", "npc/ni_g_bedroom_1_8", 27, 22, 1, 1)
        h.f("W", "f_bonsai", 30, 23, 1, 1)
        # 玄关 0_H [32,18,6,7]
        h.f("0_H", "npc/ni_g_entry_1_2", 32, 18, 1, 1)
        h.f("0_H", "npc/ni_g_entry_1_4", 33, 18, 1, 1)
        h.f("0_H", "f_rubberplant", 37, 18, 1, 1)
        h.f("0_H", "seating/ranch_stool", 37, 21, 1, 1)
    elif hid == "room_asakura_2f":
        # 直央房间 1_D [1,2,12,7]
        h.f("1_D", "seating/wood_chair_up", 6, 3, 1, 1)
        h.f("1_D", "f_wardrobe", 9, 2, 1, 1)
        h.f("1_D", "seating/desk_research", 10, 2, 2, 1)
        h.on("1_D", "npc/ni_f01_asakura_2_5", "seating/desk_research", 11.0, 3.0)
        h.f("1_D", "seating/wood_chair_up", 10, 3, 1, 1)
        h.f("1_D", "npc/ni_g_bedroom_1_5", 3, 2, 1, 1)
        h.on("1_D", "npc/ni_g_lamps_1_5", "npc/ni_g_bedroom_1_5", 3.5, 3.0)
        h.f("1_D", "npc/ni_g_bedroom_1_2", 1, 6, 2, 1)
        h.f("1_D", "f_bonsai", 12, 7, 1, 1)
        h.w("1_D", "window_shoji", 10.5, 2.35)
        # 千夏房间 1_E [14,2,12,7]
        h.f("1_E", "npc/ni_g_bedroom_1_5", 22, 2, 1, 1)
        h.on("1_E", "npc/ni_g_lamps_1_6", "npc/ni_g_bedroom_1_5", 22.5, 3.0)
        h.f("1_E", "f_wardrobe", 23, 2, 1, 1)
        h.f("1_E", "seating/dresser", 24, 2, 1, 1)
        h.f("1_E", "seating/dresser_stool", 24, 3, 1, 1)
        h.f("1_E", "seating/desk_route", 17, 2, 2, 1)
        h.on("1_E", "npc/ni_f01_asakura_2_6", "seating/desk_route", 18.0, 3.0)
        h.f("1_E", "seating/rattan_chair_up", 17, 3, 1, 1)
        h.f("1_E", "npc/ni_g_kids_1_3", 14, 6, 1, 1)
        h.f("1_E", "npc/ni_g_kids_1_2", 15, 6, 1, 1)
        h.f("1_E", "npc/ni_g_plants_1_1", 25, 7, 1, 1)
        h.w("1_E", "npc/ni_g_walls_2_6", 23.5, 1.0)
        # 兄妹茶棋角 1_F [1,12,11,6]
        h.r_("1_F", "f_rug_round", 6.0, 15.2)
        h.f("1_F", "f_bookshelf", 1, 12, 1, 1)
        h.f("1_F", "f_teacab", 2, 12, 1, 1)
        h.f("1_F", "npc/ni_g_bedroom_1_2", 9, 12, 2, 1)
        h.f("1_F", "seating/tatami_table", 5, 14, 2, 1)
        h.on("1_F", "npc/ni_g_kitchen_2_6", "seating/tatami_table", 6.0, 15.0)
        h.p("1_F", "f_cushion", 4.5, 14.85)
        h.p("1_F", "f_cushion", 7.5, 14.85)
        h.p("1_F", "seating/tatami_cushion", 6.0, 15.85)
        h.f("1_F", "f_lamp", 1, 16, 1, 1)
        h.f("1_F", "f_rubberplant", 10, 16, 1, 1)
        h.w("1_F", "window_shoji", 3.5, 2.35)
        h.w("1_F", "npc/ni_g_walls_1_1", 9.5, 1.0)
        # 走廊 1_H [13,12,13,3]
        h.r_("1_H", "npc/ni_g_entry_1_5", 19.0, 14.0)
        h.f("1_H", "npc/ni_g_lamps_1_1", 17, 12, 1, 1)
        h.w("1_H", "npc/ni_g_walls_1_2", 15.5, 1.0)
        h.w("1_H", "f_wallclock", 21.5, 1.0)


def _drop(h, kind, art, x=None, y=None):
    """去掉布局里一件东西（按种类、图名、位置找）；占地家具顺带把挡路格放开。"""
    hit = [e for e in h.furn if e[0] == kind and e[1] == art and (x is None or (e[2] == x and e[3] == y))]
    assert len(hit) == 1, (h.id, kind, art, x, y, len(hit))
    e = hit[0]
    h.furn.remove(e)
    if kind == "f":
        for yy in range(e[3], e[3] + e[5]):
            for xx in range(e[2], e[2] + e[4]):
                h.g.cell("_", xx, yy)


def _new_art_20261119(h):
    """2026-11-19 补图（art_work/furniture_doors_20261119/）：把 reports/interior_fill_20261119/缺图.md 里借用的占位换成新画的家具。"""
    hid = h.id
    if hid == "room_dyework":
        # 店面：布样架＋竹篮 → 成品染布悬挂展示架（2 格）；店面中间加一张布匹展示长桌（3 格）
        _drop(h, "f", "npc/ni_x_work_1_6", 8, 13)
        _drop(h, "f", "f_basket", 9, 13)
        h.f("0_A", "dye_cloth_rack", 8, 13, 2, 1)
        h.f("0_A", "dye_display_table", 3, 16, 3, 1)
        # 染场：木桌上摆布袋 → 植物染料瓶罐架（同占地）
        _drop(h, "on", "prop_cloth_pouches")
        _drop(h, "f", "f_dtable", 10, 4)
        h.f("0_B", "dye_jar_shelf", 10, 4, 2, 1)
    elif hid == "room_dyework_2f":
        # 小起居间矮桌上的茶具托盘 → 酸甜果物与茶点小托盘
        _drop(h, "on", "npc/ni_g_kitchen_2_6")
        h.on("1_F", "prop_fruit_tray", "f_lowtable", 10.0, 16.0)
    elif hid == "room_katayama":
        # 道具间：衣帽架 → 纸芝居演出道具架（2 格）
        _drop(h, "f", "f_coatrack", 23, 5)
        h.f("0_D", "kamishibai_costume_rack", 23, 5, 2, 1)
        # 牌棋室：杂志架 → 桌面游戏收藏矮柜
        _drop(h, "f", "npc/ni_g_books_1_3", 15, 23)
        h.f("0_B", "game_box_shelf", 15, 23, 1, 1)
    elif hid == "room_asakura_2f":
        # 兄妹茶棋角：榻榻米矮桌＋茶具 → 未下完的围棋矮桌（同占地，坐垫座位不动）
        _drop(h, "on", "npc/ni_g_kitchen_2_6")
        _drop(h, "f", "seating/tatami_table", 5, 14)
        h.f("1_F", "go_table_unfinished", 5, 14, 2, 1)
        # 千夏房间：书桌上录音机旁加纸花与小把戏道具盘
        _drop(h, "on", "npc/ni_f01_asakura_2_6")
        h.on("1_E", "npc/ni_f01_asakura_2_6", "seating/desk_route", 17.6, 3.0)
        h.on("1_E", "prop_trick_tray", "seating/desk_route", 18.5, 3.0)


@building
def vacant_tailor():
    return []


@building
def vacant_book():
    return []


@building
def vacant_puppet():
    return []


@building
def fruit_store():
    return []


@building
def ranch_barn():
    return []


@building
def hay_shed():
    return []


if __name__ == "__main__":
    import argparse
    import sys
    from interior_relayout import transplant
    parser = argparse.ArgumentParser(description="按户生成室内，未选中的布局不改动")
    parser.add_argument("--house", action="append", choices=[fn.__name__ for fn in BUILD])
    selected = parser.parse_args().house
    plans = json.loads(PLANS_20261117.read_text(encoding="utf-8"))
    samples = json.loads((OUT.parent / "interior_sample_plans.json").read_text(encoding="utf-8"))
    for fn in BUILD:
        if selected and fn.__name__ not in selected:
            continue
        if fn.__name__ in samples:
            for fl in samples[fn.__name__]["floors"]:
                styles = {r["key"]: (r["wall"], r["floor"]) for r in fl["rooms"]}
                h = FreeHouse(fl, fl["title"], styles, fl["out"])
                h.scale_profile = "interior_sample_scale"
                # 汤屋在同一层由门帘换图；保留每道门的来向落点和男女分区。
                for portal in fl.get("portals", []):
                    x, y = portal["at"]
                    for dx in range(portal["size"][0]):
                        h.g.cell("o", x + dx, y)
                    arrival = tuple(map(int, portal["arrive"]))
                    h.keep.add(arrival)
                    h.g.exits.append(portal)
                    if h.start is None:
                        h.start = arrival
                for x, y, width, direction in fl["stairs"]:
                    up = direction == "上楼"
                    h.stairs_at(h.room_at(x, y).key, x, y, h.id + "_2f" if up else h.id[:-3], up)
                for room in fl["rooms"]:
                    for item in room["furniture"]:
                        if item[0] == "f":
                            art, x, y, width, height = item[1:6]
                            h.f(room["key"], art, x, y, width, height)
                            h.furn[-1].extend(item[6:])
                        else:
                            h.furn.append(item)
                h.done()
                if fl.get("pool_spots"):
                    ONSEN_SOAK[h.id] = fl["pool_spots"]
            continue
        houses = fn()
        for h in houses:
            _auto_extras(h)
        plan = plans.get(fn.__name__, {})
        if any("source" in r for fl in plan.get("floors", []) for r in fl["rooms"]):
            houses = transplant(sys.modules[__name__], houses, plan)
        for h in houses:
            _fill_interiors_20261119(h)
            _new_art_20261119(h)
            h.done()
    if not selected or "onsen_bath" in selected:
        _onsen_soak_points()

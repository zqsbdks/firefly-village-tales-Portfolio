"""主角捡东西的弯腰图（2026-11-17 用户：捡地上的东西要有一个捡的动作）。

从走路图的站姿帧（朝下、朝上第 0 帧，朝左、朝右第 2 帧）按同一套变形生成 pickup_<层>.png：
腿按膝弯压短（脚底不动），上身整体下沉；侧面上身往前倾（越往上倾得越多，手跟着往前下伸），
正面、背面上身往前俯（上身按髋部为轴压短，头往下沉）。四帧：预备、弯下、最低点伸手、起身。

每一层（身体、上衣、下装、鞋、头发、额头皮肤、眼镜）用完全一样的变换，所以各层天然对齐；
换装部件（parts/<部位>_<件号>/walk_<层>.png）也照样生成，新造型自动跟着。
以后画师出了正式的捡东西图，按同名、同排法（96×128 格，4 列 4 行：下、上、左、右）替换即可。

用法：uv run --offline --with pillow python tools/art/characters/make_pickup_sheet.py
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
DIRS = [ROOT / "assets/characters/protagonist", ROOT / "assets/characters/protagonist_female"]
CELL_W, CELL_H = 96, 128
STAND_COL = [0, 0, 2, 2]          # 每行（下、上、左、右）的站姿帧
HIP, FOOT = 93, 124               # 髋部、脚底（源像素，男女主角站姿量的）
NECK = 69                         # 脖子（上衣上沿）：正背面只压短这段躯干，头大小不变
# 每帧：(髋部下沉 px, 侧面上身前倾角（弧度）, 正背面躯干压短比例, 正背面头再往下沉 px, 侧面髋部往后挪 px)
FRAMES = [(2, 0.08, 0.06, 1, 0), (6, 0.28, 0.22, 4, 1), (9, 0.44, 0.34, 7, 3), (4, 0.14, 0.12, 2, 1)]


def _hip_x(src, row: int) -> float:
    xs = [x for x in range(CELL_W) if src[x, HIP][3] > 40]
    return (min(xs) + max(xs)) / 2.0 if xs else CELL_W / 2.0


def bend(cell: Image.Image, row: int, drop: int, angle: float, fold: float, nod: int, back: int) -> Image.Image:
    src = cell.load()
    out = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    dst = out.load()
    leg_h = FOOT - HIP
    new_hip = HIP + drop
    side = {2: -1, 3: 1}.get(row, 0)
    # 腿：新髋部到脚底，按比例从原腿取行（最近邻，像素不糊）——膝盖弯下去
    for y in range(new_hip, CELL_H):
        sy = HIP + round((y - new_hip) * leg_h / max(1, FOOT - new_hip)) if y <= FOOT else y
        for x in range(CELL_W):
            p = src[x, min(CELL_H - 1, sy)]
            if p[3]: dst[x, y] = p
    if side:
        # 侧面：上身绕髋部往前转（反向映射，最近邻）
        import math
        px = _hip_x(src, row)
        qx = px - side * back             # 弯腰时屁股往后坐一点，头才不出格子
        s = side * angle
        c, n = math.cos(s), math.sin(s)
        for y in range(0, new_hip + 4):
            for x in range(CELL_W):
                dx, dy = x - qx, y - new_hip
                sx = round(px + dx * c + dy * n)
                sy = round(HIP - dx * n + dy * c)
                if 0 <= sx < CELL_W and 0 <= sy < HIP + 3:
                    p = src[sx, sy]
                    if p[3] and dst[x, y][3] == 0: dst[x, y] = p
    else:
        # 正面、背面：躯干（脖子到髋部）压短，头整段往下沉、大小不变
        torso = HIP - NECK
        new_torso = round(torso * (1.0 - fold))
        for y in range(new_hip - 1, -1, -1):
            up = new_hip - y
            if up <= new_torso:
                sy = HIP - round(up * torso / max(1, new_torso))
            else:
                sy = NECK - (up - new_torso) - nod
            if sy < 0 or sy >= HIP: continue
            for x in range(CELL_W):
                p = src[x, sy]
                if p[3] and dst[x, y][3] == 0: dst[x, y] = p
    return out


def _span(im: Image.Image):
    box = im.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox()
    return box or (CELL_W // 2, 0, CELL_W // 2, 0)


def _out_of_cell(bent: Image.Image, stand: Image.Image) -> bool:
    """弯下去的人比站着的更贴边、碰到格子边（站着本来就贴边的那边不算）。"""
    b, s = _span(bent), _span(stand)
    return (b[0] <= 0 and b[0] < s[0]) or (b[2] >= CELL_W and b[2] > s[2]) or (b[1] <= 0 and b[1] < s[1])


def plan(walks: list) -> dict:
    """每行每帧的参数按这个主角所有层（含换装件）叠起来的人定：侧面弯太深头出了格子（女主角头发大）就一点点减角度、
    屁股多往后坐，直到不出格。各层用同一组参数，所以不会错位。"""
    out = {}
    for row in range(4):
        col = STAND_COL[row]
        whole = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
        for walk in walks:
            sheet = Image.open(walk).convert("RGBA")
            whole.alpha_composite(sheet.crop((col * CELL_W, row * CELL_H, (col + 1) * CELL_W, (row + 1) * CELL_H)))
        for i, (drop, angle, fold, nod, back) in enumerate(FRAMES):
            tries = 0
            while row >= 2 and tries < 8 and _out_of_cell(bend(whole, row, drop, angle, fold, nod, back), whole):
                angle *= 0.9
                back += 1
                tries += 1
            out[(row, i)] = (drop, angle, fold, nod, back)
    return out


def make(walk: Path, params: dict) -> Path:
    sheet = Image.open(walk).convert("RGBA")
    out = Image.new("RGBA", (CELL_W * len(FRAMES), CELL_H * 4), (0, 0, 0, 0))
    for row in range(4):
        col = STAND_COL[row]
        cell = sheet.crop((col * CELL_W, row * CELL_H, (col + 1) * CELL_W, (row + 1) * CELL_H))
        for i in range(len(FRAMES)):
            out.paste(bend(cell, row, *params[(row, i)]), (i * CELL_W, row * CELL_H))
    target = walk.with_name(walk.name.replace("walk_", "pickup_", 1))
    out.save(target)
    return target


def main() -> None:
    made = 0
    for d in DIRS:
        walks = [w for w in sorted(list(d.glob("walk_*.png")) + list(d.glob("parts/*/walk_*.png"))) if not w.name.startswith("walk_towel")]
        params = plan(walks)
        for walk in walks:
            make(walk, params)
            made += 1
    print("生成拾取图 %d 张" % made)


if __name__ == "__main__":
    main()

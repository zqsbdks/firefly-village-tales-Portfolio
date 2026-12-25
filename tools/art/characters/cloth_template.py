"""换装衣裤＝模板形状 × 颜色 × 特征贴片（2026-11-17 主管定，以后换装的通用做法）。
形状直接用默认上衣、裤子这一张表的灰度模板（和游戏身体帧天生对齐，不会错位），颜色由 parts.json 的默认色决定，
款式特征用程序按朝向贴在模板上（只改灰度明暗和描边，不出模板轮廓）：
  hoodie（连帽卫衣）：背面——领口下一块帽子（颜色压暗一档、下沿一道描边）；正面——领口一道深色领圈，下面两根浅色抽绳；
                    侧面——后颈处一小块帽子鼓包（压暗、描边）。
  cargo（工装裤）：正、背面——左右大腿外侧各一个口袋（方框描边、袋盖一道横线）；侧面——大腿中间一个口袋。
朝向按行：0 朝下（正面）、1 朝上（背面）、2 朝左、3 朝右。

用法：uv run --offline --with pillow python tools/art/characters/cloth_template.py <角色目录> <表名> top=<件号>:hoodie bottom=<件号>:cargo
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from parts_clean import seal  # noqa: E402

CELL = 224
OUT = 0.32  # 描边亮度（灰度模板里乘 255）
DARK = 0.66  # 压暗一档（11-17 主管：贴片偏淡，加深一档）


def cell_box(px, cx, cy):
    xs, ys = [], []
    for y in range(cy, cy + CELL):
        for x in range(cx, cx + CELL):
            if px[x, y][3] > 128:
                xs.append(x)
                ys.append(y)
    return (min(xs), min(ys), max(xs), max(ys)) if xs else None


def inside(px, x, y):
    return px[x, y][3] > 128


def shade(px, x, y, k):
    p = px[x, y]
    v = round(p[0] * k)
    px[x, y] = (v, v, v, p[3])


def line(px, x, y, v=OUT):
    if inside(px, x, y):
        g = round(255 * v)
        px[x, y] = (g, g, g, px[x, y][3])


def row_span(px, y, x0, x1):
    xs = [x for x in range(x0, x1 + 1) if inside(px, x, y)]
    return (min(xs), max(xs)) if xs else None


def hoodie(px, box, row):
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    if h < 8:
        return
    if row == 1:  # 背面：领口下的帽子
        hy = y0 + max(2, round(h * 0.28))
        for y in range(y0, hy + 1):
            sp = row_span(px, y, x0, x1)
            if not sp:
                continue
            m = (sp[0] + sp[1]) / 2
            half = max(2, round((sp[1] - sp[0]) * 0.32 * (1 - (y - y0) / max(1, hy - y0) * 0.35)))
            for x in range(round(m - half), round(m + half) + 1):
                if inside(px, x, y):
                    shade(px, x, y, DARK)
            if y == hy:
                for x in range(round(m - half), round(m + half) + 1):
                    line(px, x, y)
    elif row == 0:  # 正面：领圈和两根抽绳
        sp = row_span(px, y0 + 1, x0, x1)
        if not sp:
            return
        m = (sp[0] + sp[1]) / 2
        for y in (y0 + 1, y0 + 2):
            for x in range(round(m - w * 0.18), round(m + w * 0.18) + 1):
                line(px, x, y, OUT)
        for dx in (-max(2, round(w * 0.08)), max(2, round(w * 0.08))):
            for y in range(y0 + 3, y0 + 3 + max(3, round(h * 0.22))):
                line(px, round(m + dx), y, 0.5)  # 抽绳：模板最亮就是衣服本色，浅色画不出来，改成深一档的线
    else:  # 侧面：后颈帽子鼓包
        back = x1 if row == 2 else x0  # 朝左时背在画面右边
        sgn = -1 if row == 2 else 1
        for y in range(y0, y0 + max(3, round(h * 0.25))):
            for k in range(max(2, round(w * 0.3))):
                x = back + sgn * k
                if inside(px, x, y):
                    shade(px, x, y, DARK)
            x = back + sgn * max(2, round(w * 0.3))
            line(px, x, y)


def cargo(px, box, row):
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    if h < 10:
        return
    pw, ph = max(3, round(w * 0.16)), max(4, round(h * 0.22))
    py = y0 + round(h * 0.28)
    if row in (0, 1):
        spots = [x0 + 1, x1 - pw - 1]
    else:
        spots = [round((x0 + x1) / 2 - pw / 2)]
    for px0 in spots:
        for y in range(py, py + ph + 1):
            for x in range(px0, px0 + pw + 1):
                if not inside(px, x, y):
                    continue
                if y in (py, py + ph) or x in (px0, px0 + pw) or y == py + max(2, ph // 3):
                    line(px, x, y)
                else:
                    shade(px, x, y, 0.92)


def head_floor(hero, sheet, size):
    """每格头部下沿（默认头发外框底，只看衣服以上）：补洞、吸收白衬衫都只在这以下做，
    免得举到脸前的手、脸被补成衣服（11-17 等鱼图脸变绿）。返回函数 (x, y) -> 是否在头部区域。
    2026-11-22 女主角新造型：格子按表的排法取（动作表 224、坐卧 128×128、走路类 96×128，原来一律按 224 切）；
    头部下沿最低到默认上衣层这一格的上沿（领口）往下 2 像素——马尾垂到肩背上，按头发算会把整件上衣当成头部清掉。"""
    hair = Image.open(hero / f"{sheet}_hair.png").convert("RGBA")
    top_p = hero / f"{sheet}_top.png"
    top = Image.open(top_p).convert("RGBA") if top_p.exists() else None
    hp = hair.load()
    cw, ch = (CELL, CELL) if size[0] % CELL == 0 and size[1] % CELL == 0 else (128, 128) if sheet.startswith(("sit_", "lie")) else (96, 128)
    floor = {}
    for r in range(size[1] // ch):
        for f in range(size[0] // cw):
            # 头发从最上一行往下连续（中间空行不超过 5 行）到哪就是头部下沿；再往下隔开的是拆错进头发层的鞋
            rows = [y for y in range(r * ch, (r + 1) * ch) if any(hp[x, y][3] > 100 for x in range(f * cw, (f + 1) * cw))]
            bottom = rows[0] if rows else r * ch
            for y in rows:
                if y - bottom > 6:
                    break
                bottom = y
            if top is not None:
                tb = top.crop((f * cw, r * ch, (f + 1) * cw, (r + 1) * ch)).getchannel("A").point(lambda v: 255 if v > 100 else 0).getbbox()
                if tb:
                    bottom = min(bottom, r * ch + tb[1] + 2)
            floor[(f, r)] = bottom
    return lambda x, y: y < floor.get((x // cw, y // ch), 0)


def absorb_body(im, body, r=4, in_head=lambda x, y: False):
    """默认形象身体层里还画着一些白衬衫像素（拆层时没分进上衣），默认浅色衣服看不出，换色就露白斑：
    身体层里低饱和、偏亮、离本层 r 像素以内、本层这里透明的像素，按亮度并进本层灰度模板。"""
    import colorsys
    px, bp = im.load(), body.load()
    W, H = im.size
    on = {(x, y) for y in range(H) for x in range(W) if px[x, y][3] > 120}
    near = set(on)
    for _ in range(r):
        near |= {(x + dx, y + dy) for (x, y) in near for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                 if 0 <= x + dx < W and 0 <= y + dy < H}
    n = 0
    for (x, y) in near - on:
        if in_head(x, y):
            continue
        q = bp[x, y]
        if q[3] < 120:
            continue
        h, sat, v = colorsys.rgb_to_hsv(q[0] / 255, q[1] / 255, q[2] / 255)
        if (sat < 0.13 and v > 0.55) or 0.105 <= h < 0.2:  # 白衬衫及其偏黄的阴影、描边（皮肤色相在 0.11 以下）
            g = round(0.299 * q[0] + 0.587 * q[1] + 0.114 * q[2])
            px[x, y] = (g, g, g, 255)
            n += 1
    return n


def fill_pockets(im, body, reach=6, max_size=70, in_head=lambda x, y: False):
    """上衣模板里被上衣四面围住（上下左右有三面 reach 像素内碰到上衣、身体层这里有像素）的小块空位（连通块不超过 max_size 像素）补成上衣：
    默认浅色上衣下面身体层画的是皮肤，换色就露出肉色斑；挡在胸前的手臂是大块，不补。"""
    px, body_px = im.load(), body.load()
    W, H = im.size
    on = lambda x, y: 0 <= x < W and 0 <= y < H and px[x, y][3] > 120

    def hit(x, y, dx, dy):
        return any(on(x + dx * k, y + dy * k) for k in range(1, reach + 1))

    cand = set()
    for y in range(H):
        for x in range(W):
            if not on(x, y) and not in_head(x, y) and sum(hit(x, y, dx, dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) >= 3 and body_px[x, y][3] > 120:
                cand.add((x, y))
    seen, n = set(), 0
    for q0 in list(cand):
        if q0 in seen:
            continue
        comp, todo = [q0], [q0]
        seen.add(q0)
        while todo:
            x, y = todo.pop()
            for r in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if r in cand and r not in seen:
                    seen.add(r)
                    comp.append(r)
                    todo.append(r)
        if len(comp) > max_size:
            continue
        cs = set(comp)
        for (x, y) in comp:
            best = None
            for d in range(1, reach + 1):
                for dx, dy in ((d, 0), (-d, 0), (0, d), (0, -d)):
                    if on(x + dx, y + dy) and (x + dx, y + dy) not in cs:
                        best = px[x + dx, y + dy]
                        break
                if best:
                    break
            if best:
                px[x, y] = best[:3] + (255,)
                n += 1
    return n


def main():
    hero, sheet = Path(sys.argv[1]), sys.argv[2]
    # skip=行.列,…：这几格不贴特征（等鱼胸前交叉的手，领圈抽绳画在手臂上很乱）
    skip = set()
    for a in sys.argv[3:]:
        if a.startswith("skip="): skip = {tuple(int(c) for c in t.split(".")) for t in a[5:].split(",")}
    for spec in [a for a in sys.argv[3:] if not a.startswith("skip=")]:
        slot, rest = spec.split("=")
        pid, style = rest.split(":")
        im = Image.open(hero / f"{sheet}_{slot}.png").convert("RGBA")
        # 默认衣服模板有缝（浅色衣服盖着皮肤看不出，换深色就露肤色斑）：先封口补洞
        if slot == "top":
            in_head = head_floor(hero, sheet, im.size)
            # 默认拆层把脸上一些像素分进了上衣（等鱼图），默认浅色看不出、换色成绿脸：头部区域里底下身体层有画的上衣像素去掉
            import colorsys
            body_im = Image.open(hero / f"{sheet}_body.png").convert("RGBA")
            tp, bpx = im.load(), body_im.load()
            # 补皮层：新造型头发用默认形状，补皮也从默认那张开始
            hs_src = hero / f"{sheet}_hairskin.png"
            skin_im = Image.open(hs_src).convert("RGBA") if hs_src.exists() else Image.new("RGBA", im.size)
            skin_out = skin_im.load()
            removed = set()
            # 手举到下巴的表才清领口下 12 像素（2026-11-22：女主角衣服底下身体层画的是皮肤，别的表照清会把胸口整片上衣删掉）
            hands_up = sheet in ("fishwait", "work_eat", "work_drink")

            def scrub(first=True):
                tp = im.load()
                if not first:  # 封口、补洞又补回来的：只清第一遍去掉的那些位置
                    for q in removed:
                        tp[q] = (0, 0, 0, 0)
                    return
                for y in range(im.size[1]):
                    for x in range(im.size[0]):
                        if tp[x, y][3] > 0 and in_head(x, y + 4) and bpx[x, y][3] > 200:
                            tp[x, y] = (0, 0, 0, 0)  # 底下身体层有画（脸、眼白、手），露出来就是默认样子
                            removed.add((x, y))
                        elif first and hands_up and tp[x, y][3] > 0 and in_head(x, y - 12) and bpx[x, y][3] <= 200:
                            # 只画在上衣层里的手（等鱼图举到下巴的手，底下没有身体像素）：挪到不着色的补皮层，按灰度上皮肤色
                            g = tp[x, y][0] / 255
                            skin_out[x, y] = (round(253 * g), round(219 * g), round(184 * g), tp[x, y][3])
                            tp[x, y] = (0, 0, 0, 0)
                            removed.add((x, y))
                        elif first and hands_up and tp[x, y][3] > 0 and in_head(x, y - 12) and bpx[x, y][3] > 200:
                            # 头部下沿往下 12 像素内（举到下巴的手）：底下是皮肤色才去掉，领口、肩不动
                            h, sat, v = colorsys.rgb_to_hsv(*(c / 255 for c in bpx[x, y][:3]))
                            if 0.02 <= h <= 0.12 and 0.15 <= sat <= 0.6 and v > 0.6:
                                tp[x, y] = (0, 0, 0, 0)
                                removed.add((x, y))
            scrub()
            # 保护拆层时误进上衣、已由 fix_skin_split.py 挪回身体层的皮肤（胸前交叉的手等）：封口补洞后清回透明
            mpath = Path(__file__).resolve().parents[3] / "art_work" / "hero_parts_20261117" / "skinfix" / f"{hero.name}_{sheet}_mask.png"
            protect = set()
            if mpath.exists():
                mk = Image.open(mpath).convert("L").load()
                protect = {(x, y) for y in range(im.size[1]) for x in range(im.size[0]) if mk[x, y] > 0}
            absorb_body(im, Image.open(hero / f"{sheet}_body.png").convert("RGBA"), in_head=in_head)
        seal(im, rad=3)
        if slot == "top":
            print("补小洞", fill_pockets(im, Image.open(hero / f"{sheet}_body.png").convert("RGBA"), in_head=in_head))
            tp1 = im.load()
            for q in protect:
                tp1[q] = (0, 0, 0, 0)
            scrub(first=False)  # 封口、补洞会把脸边、手边又补成上衣，最后再清一遍
        px = im.load()
        W, H = im.size
        for r in range(H // CELL):
            for f in range(W // CELL):
                box = cell_box(px, f * CELL, r * CELL)
                if box and (r, f) not in skip:
                    (hoodie if style == "hoodie" else cargo)(px, box, r)
        if slot == "top":
            hs = hero / "parts" / "hair_02" / f"{sheet}_hairskin.png"
            hs.parent.mkdir(parents=True, exist_ok=True)
            skin_im.save(hs)
        out = hero / "parts" / f"{slot}_{pid}" / f"{sheet}_{slot}.png"
        out.parent.mkdir(parents=True, exist_ok=True)
        im.save(out)
        print(out)


if __name__ == "__main__":
    main()

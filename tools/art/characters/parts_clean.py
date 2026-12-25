"""换装部件清理（2026-11-17 主管：新造型动作图里黑发有橙棕斑块、脸旁红条、边缘杂点、卫衣黑点）。
对一套表的新造型部件逐层按色板限定、清杂点：

  头发 hair：①皮肤补层 hairskin 里落在头顶（周围 5×5 有 ≥9 个头发像素）的像素改成头发（取最近头发色），从 hairskin 删掉；
            ②头发层里偏橙、偏红、偏亮的像素（不在黑发色板里）换成最近的黑发色；③补被头发包围的小洞。
  眼镜 face：只留红棕色镜框色（色相 0～0.08、饱和 ≥0.35）和深色描边，其余透明；去掉不到 3 像素的碎块。
  上衣 top、下装 bottom（灰度模板）：去掉不到 3 像素的孤立碎块；上衣里被浅色包围的单个很暗的像素用周围中位色补。
  所有层：去掉不到 3 像素的孤立碎块。
另出一张逐帧 4 倍放大检查图（按游戏默认色叠好、不插值）。

用法：uv run --offline --with pillow python tools/art/characters/parts_clean.py <角色目录> <表名…> [--check-dir 目录]
"""
import colorsys
import sys
from pathlib import Path

from PIL import Image

CELL = 224
IDS = {"hair": "hair_02", "top": "top_02", "bottom": "bottom_02", "face": "face_01"}
TINT = {"top": (0x93, 0xa3, 0x4d), "bottom": (0x57, 0x58, 0x5e)}


def hsv(p):
    return colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)


def nb4(x, y):
    return ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))


def drop_specks(im, min_size=3):
    W, H = im.size
    px = im.load()
    seen = set()
    n = 0
    for y in range(H):
        for x in range(W):
            if px[x, y][3] < 40 or (x, y) in seen:
                continue
            comp, todo = [(x, y)], [(x, y)]
            seen.add((x, y))
            while todo:
                q = todo.pop()
                for r in ((q[0] + 1, q[1]), (q[0] - 1, q[1]), (q[0], q[1] + 1), (q[0], q[1] - 1),
                          (q[0] + 1, q[1] + 1), (q[0] - 1, q[1] - 1), (q[0] + 1, q[1] - 1), (q[0] - 1, q[1] + 1)):
                    if 0 <= r[0] < W and 0 <= r[1] < H and r not in seen and px[r][3] >= 40:
                        seen.add(r)
                        comp.append(r)
                        todo.append(r)
            if len(comp) < min_size:
                for q in comp:
                    px[q] = (0, 0, 0, 0)
                n += len(comp)
    return n


def seal(im, ok=lambda p: True, rad=2):
    """封口补洞：闭运算（膨胀 rad 再腐蚀 rad）新增的像素、以及被这层围住（从格子边走不到）的空位，用最近的本层颜色填上，
    底下身体层的皮肤、旧衣服线条就透不出来。按 224 格逐格做。"""
    W, H = im.size
    px = im.load()
    filled = 0
    for cy in range(0, H, CELL):
        for cx in range(0, W, CELL):
            box = [(x, y) for y in range(cy, min(cy + CELL, H)) for x in range(cx, min(cx + CELL, W))]
            on = {q for q in box if px[q][3] > 120}
            if not on:
                continue
            dil = set(on)
            for _ in range(rad):
                dil |= {r for q in dil for r in nb4(*q) if cx <= r[0] < cx + CELL and cy <= r[1] < cy + CELL}
            ero = set(dil)
            for _ in range(rad):
                ero = {q for q in ero if all(r in ero for r in nb4(*q))}
            # 从格子边界外走不到的空位（被围住的洞）
            outside, todo = set(), [q for q in box if q[0] in (cx, cx + CELL - 1) or q[1] in (cy, cy + CELL - 1)]
            todo = [q for q in todo if q not in ero]
            outside |= set(todo)
            while todo:
                q = todo.pop()
                for r in nb4(*q):
                    if cx <= r[0] < cx + CELL and cy <= r[1] < cy + CELL and r not in ero and r not in outside:
                        outside.add(r)
                        todo.append(r)
            need = [q for q in box if q not in on and (q in ero or q not in outside)]
            for (x, y) in need:
                c = nearest(px, x, y, ok, W, H, r=4)
                if c:
                    px[x, y] = c[:3] + (255,)
                    filled += 1
    return filled


def hair_ok(p):
    h, s, v = hsv(p)
    return not ((h <= 0.11 or h >= 0.9) and s > 0.22 and v > 0.25) and v < 0.75


def nearest(px, x, y, ok, W, H, r=6):
    best = None
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            q = (x + dx, y + dy)
            if 0 <= q[0] < W and 0 <= q[1] < H and px[q][3] > 160 and ok(px[q]):
                d = dx * dx + dy * dy
                if d and (best is None or d < best[0]):
                    best = (d, px[q])
    return best[1] if best else None


def clean_hair(d, sheet):
    hp = d / "parts" / IDS["hair"] / f"{sheet}_hair.png"
    sp = d / "parts" / IDS["hair"] / f"{sheet}_hairskin.png"
    hair = Image.open(hp).convert("RGBA")
    skin = Image.open(sp).convert("RGBA") if sp.exists() else None
    W, H = hair.size
    hx = hair.load()
    moved = 0
    if skin is not None:
        sx = skin.load()
        for _ in range(3):
            for y in range(H):
                for x in range(W):
                    if sx[x, y][3] < 40:
                        continue
                    cnt = sum(1 for dy in range(-2, 3) for dx in range(-2, 3)
                              if 0 <= x + dx < W and 0 <= y + dy < H and hx[x + dx, y + dy][3] > 160)
                    if cnt >= 9:
                        c = nearest(hx, x, y, hair_ok, W, H)
                        if c:
                            hx[x, y] = c[:3] + (255,)
                            sx[x, y] = (0, 0, 0, 0)
                            moved += 1
        skin.save(sp)
    fixed = 0
    for y in range(H):
        for x in range(W):
            if hx[x, y][3] > 40 and not hair_ok(hx[x, y]):
                c = nearest(hx, x, y, hair_ok, W, H)
                hx[x, y] = (c[:3] + (hx[x, y][3],)) if c else (0, 0, 0, 0)
                fixed += 1
    # 小洞
    holes = 0
    for _ in range(2):
        alpha = {(x, y) for y in range(H) for x in range(W) if hx[x, y][3] > 160}
        for y in range(H):
            for x in range(W):
                if (x, y) in alpha:
                    continue
                hits = [q for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)) if q in alpha]
                if len(hits) >= 3:
                    hx[x, y] = hx[hits[0]][:3] + (255,)
                    holes += 1
    sp_n = drop_specks(hair)
    sealed = seal(hair, hair_ok)
    hair.save(hp)
    if skin is not None:  # 被头发盖住的皮肤补层没用了，删掉免得边上露出来
        sx = skin.load()
        for y in range(H):
            for x in range(W):
                if hx[x, y][3] > 120 and sx[x, y][3] > 0:
                    sx[x, y] = (0, 0, 0, 0)
        skin.save(sp)
    return f"头顶皮肤改头发 {moved}，杂色头发 {fixed}，补洞 {holes}，封口 {sealed}，碎块 {sp_n}"


def clean_face(d, sheet):
    fp = d / "parts" / IDS["face"] / f"{sheet}_face.png"
    if not fp.exists():
        return "无"
    face = Image.open(fp).convert("RGBA")
    px = face.load()
    W, H = face.size
    n = 0
    for y in range(H):
        for x in range(W):
            p = px[x, y]
            if p[3] < 40:
                continue
            h, s, v = hsv(p)
            frame = (h <= 0.08 or h >= 0.95) and s >= 0.35 and 0.25 < v < 0.85
            dark = v < 0.3
            if not (frame or dark):
                px[x, y] = (0, 0, 0, 0)
                n += 1
    k = drop_specks(face, 3)
    face.save(fp)
    return f"非镜框色 {n}，碎块 {k}"


def clean_gray(d, sheet, slot):
    p = d / "parts" / IDS[slot] / f"{sheet}_{slot}.png"
    if not p.exists():
        return "无"
    im = Image.open(p).convert("RGBA")
    px = im.load()
    W, H = im.size
    n = 0
    if slot == "top":
        for y in range(1, H - 1):
            for x in range(1, W - 1):
                if px[x, y][3] < 160 or px[x, y][0] > 60:
                    continue
                ring = [px[q] for q in nb4(x, y)]
                if all(r[3] > 160 and r[0] > 110 for r in ring):
                    m = sorted(r[0] for r in ring)[2]
                    px[x, y] = (m, m, m, px[x, y][3])
                    n += 1
    k = drop_specks(im, 3)
    sealed = seal(im)
    im.save(p)
    return f"暗点 {n}，封口 {sealed}，碎块 {k}"


def check_sheet(d, sheet, out):
    layers = []
    root = {"body": d / f"{sheet}_body.png", "shoes": d / f"{sheet}_shoes.png"}
    for name, path, tint in (("body", root["body"], None), ("bottom", d / "parts" / IDS["bottom"] / f"{sheet}_bottom.png", TINT["bottom"]),
                             ("top", d / "parts" / IDS["top"] / f"{sheet}_top.png", TINT["top"]), ("shoes", root["shoes"], (0x6a, 0x4a, 0x2f)),
                             ("hairskin", d / "parts" / IDS["hair"] / f"{sheet}_hairskin.png", None),
                             ("hair", d / "parts" / IDS["hair"] / f"{sheet}_hair.png", None), ("face", d / "parts" / IDS["face"] / f"{sheet}_face.png", None)):
        if not path.exists() and name in ("hairskin", "top", "bottom", "hair", "face"):
            path = d / f"{sheet}_{name}.png"  # 没有新造型部件时游戏退回默认那张
        if not path.exists():
            continue
        im = Image.open(path).convert("RGBA")
        if tint:
            im = Image.merge("RGBA", [b.point(lambda v, k=k: v * k // 255) for b, k in zip(im.split()[:3], tint)] + [im.getchannel("A")])
        layers.append(im)
    comp = Image.new("RGBA", layers[0].size, (183, 201, 138, 255))
    for im in layers:
        comp.alpha_composite(im)
    if comp.width % CELL or comp.height % CELL:  # 走路类 96×128 格：不裁，整张放大
        out.mkdir(parents=True, exist_ok=True)
        comp.resize((comp.width * 4, comp.height * 4), Image.NEAREST).save(out / f"{sheet}_x4.png")
        return
    n = comp.width // CELL
    # 每格只裁人：上 60～下 205
    rows = []
    for r in range(4):
        row = Image.new("RGBA", (n * 120, 170), (183, 201, 138, 255))
        for f in range(n):
            row.alpha_composite(comp.crop((f * CELL + 52, r * CELL + 54, f * CELL + 172, r * CELL + 224)), (f * 120, 0))
        rows.append(row)
    sheet_im = Image.new("RGBA", (n * 120, 680))
    for r, row in enumerate(rows):
        sheet_im.alpha_composite(row, (0, r * 170))
    sheet_im = sheet_im.resize((sheet_im.width * 4, sheet_im.height * 4), Image.NEAREST)
    out.mkdir(parents=True, exist_ok=True)
    sheet_im.save(out / f"{sheet}_x4.png")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check_dir = None
    if "--check-dir" in sys.argv:
        check_dir = Path(sys.argv[sys.argv.index("--check-dir") + 1])
        args.remove(str(sys.argv[sys.argv.index("--check-dir") + 1]))
    d = Path(args[0])
    for sheet in args[1:]:
        print(sheet, "头发：", clean_hair(d, sheet), "；眼镜：", clean_face(d, sheet), "；上衣：", clean_gray(d, sheet, "top"), "；下装：", clean_gray(d, sheet, "bottom"))
        if check_dir:
            check_sheet(d, sheet, check_dir)


if __name__ == "__main__":
    main()

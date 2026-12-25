# 室内家具补方向、新家具（2026-11-19，批次 art_work/furniture_doors_20261119/）：
# ChatGPT 网页版出的原图（纯品红底、几件左右一排）→ 去底 → 按列切件 → 缩到正式画布 → assets/map_interior/。
# 补方向：一张原图左边是背面、右边是朝左的侧面；按已采用的朝下图高度定缩放（两件同一缩放），
#   存 <名>_up.png、<名>_left.png，<名>_right.png 由 left 左右翻转（左右对称的家具，美术标准 §28）。
# 新家具：一张原图几件，按 NEW 给每件的目标宽度（源像素）缩放，存成各自的名字。
# 用法：uv run --offline --with pillow python tools/art/prepare_furniture_dirs.py
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "art"))
from prepare_bedroom_doors import key_out, columns  # noqa: E402

RAW = ROOT / "art_work" / "furniture_doors_20261119" / "raw"
OUT = ROOT / "assets" / "map_interior"

# 补方向：原图 → 已采用的朝下图（相对 assets/map_interior/）
DIRS = {
    "a01_bookshelf": "f_bookshelf",
    "a02_wardrobe": "f_wardrobe",
    "a03_sofa": ("npc/ni_x_home_1_1", "w"),   # 宽家具按宽度对齐（背面靠背矮、按高度会变宽）
    "a04_elder_chair_v2": "npc/ni_g_elder_1_1",   # 第一版腿太高（原图是贴地矮座椅），重画
    "a05_kitchen_chair_v2": "npc/ni_g_kitchen_1_3",   # 第一版背面画成了正面，重画
}
# 长家具转 90 度后在画面里是竖长一条（三人沙发占 1×3 格），侧面单独出一张：原图 → (家具, 目标高度源像素)，覆盖上面的 left/right
SIDES = {"a03_sofa_side_v2": ("npc/ni_x_home_1_1", 196)}
# 新家具：原图 → [(输出名, 目标宽度源像素)]，从左到右；宽度按占地格数（每格 64）定
NEW = {
    "b01_dyework": [("dye_display_table", 184), ("dye_cloth_rack", 120), ("dye_jar_shelf", 104), ("prop_fruit_tray", 46)],
    "b02_katayama_asakura": [("kamishibai_costume_rack", 104), ("game_box_shelf", 60), ("go_table_unfinished", 120), ("prop_trick_tray", 40)],
}


def parts(im):
    out = []
    for x0, x1 in columns(im):
        piece = im.crop((x0, 0, x1, im.height))
        bb = piece.getbbox()
        out.append(piece.crop(bb))
    return out


def scaled(im, k):
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


def main():
    for raw, base in DIRS.items():
        p = RAW / f"{raw}.png"
        if not p.exists():
            continue
        ps = parts(key_out(Image.open(p)))
        assert len(ps) == 2, (raw, len(ps))
        back, side = ps
        base, mode = base if isinstance(base, tuple) else (base, "h")
        front = Image.open(OUT / f"{base}.png")
        k = front.width / back.width if mode == "w" else front.height / back.height
        up, left = scaled(back, k), scaled(side, k)
        up.save(OUT / f"{base}_up.png")
        left.save(OUT / f"{base}_left.png")
        left.transpose(Image.Transpose.FLIP_LEFT_RIGHT).save(OUT / f"{base}_right.png")
        print(base, "up", up.size, "left/right", left.size)
    for raw, (base, h) in SIDES.items():
        p = RAW / f"{raw}.png"
        if not p.exists():
            continue
        ps = parts(key_out(Image.open(p)))
        assert len(ps) == 1, (raw, len(ps))
        left = scaled(ps[0], h / ps[0].height)
        left.save(OUT / f"{base}_left.png")
        left.transpose(Image.Transpose.FLIP_LEFT_RIGHT).save(OUT / f"{base}_right.png")
        print(base, "left/right（竖长）", left.size)
    for raw, items in NEW.items():
        p = RAW / f"{raw}.png"
        if not p.exists():
            continue
        ps = parts(key_out(Image.open(p)))
        assert len(ps) == len(items), (raw, len(ps), len(items))
        for piece, (name, w) in zip(ps, items):
            im = scaled(piece, w / piece.width)
            im.save(OUT / f"{name}.png")
            print(name, im.size)


if __name__ == "__main__":
    main()

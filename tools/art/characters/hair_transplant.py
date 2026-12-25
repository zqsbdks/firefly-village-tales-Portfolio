"""新发型、眼镜从走路图搬到动作图（2026-11-17：生成图头发比例和游戏不同，侧面帧刘海盖眼、眼镜乱）。
走路图（96×128 格）和动作图（224 格）在游戏里同为 1/4 显示，比例一致，可以 1:1 搬：
每一格取走路图同朝向第 0 帧的新头发、头发补皮、眼镜，按“默认头发在这一格和在走路那一格的位置差”平移过去
（头顶对齐、左右按默认头发外框中心对齐）。头发跟着弯腰前倾的格子按默认头发外框的高宽比微调不了，只平移。
默认头发层里拆错进去的鞋（衣服下半截以下的默认头发像素）原样留在新头发层，免得换发型把鞋一起换掉。

用法：uv run --offline --with pillow python tools/art/characters/hair_transplant.py <角色目录> <表名…> [--hair 02] [--face 01] [--check-dir 目录]
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from parts_clean import check_sheet  # noqa: E402

CELL = 224
WC = (96, 128)


def bbox(im, box):
    return im.crop(box).getchannel("A").point(lambda v: 255 if v > 100 else 0).getbbox()


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opt = {}
    for k in ("--hair", "--face", "--check-dir"):
        if k in sys.argv:
            v = sys.argv[sys.argv.index(k) + 1]
            opt[k] = v
            args.remove(v)
    hair_id, face_id = opt.get("--hair", "02"), opt.get("--face", "01")
    d = Path(args[0])
    walk_def = Image.open(d / "walk_hair.png").convert("RGBA")
    src = {
        "hair": Image.open(d / "parts" / f"hair_{hair_id}" / "walk_hair.png").convert("RGBA"),
        "hairskin": Image.open(d / "parts" / f"hair_{hair_id}" / "walk_hairskin.png").convert("RGBA"),
        "face": Image.open(d / "parts" / f"face_{face_id}" / "walk_face.png").convert("RGBA"),
    }
    for sheet in args[1:]:
        dh = Image.open(d / f"{sheet}_hair.png").convert("RGBA")
        cloth = Image.open(d / f"{sheet}_top.png").convert("RGBA")
        cloth.alpha_composite(Image.open(d / f"{sheet}_bottom.png").convert("RGBA"))
        W, H = dh.size
        out = {k: Image.new("RGBA", (W, H)) for k in src}
        for r in range(H // CELL):
            wb = bbox(walk_def, (0, r * WC[1], WC[0], (r + 1) * WC[1]))
            for f in range(W // CELL):
                cb = (f * CELL, r * CELL, (f + 1) * CELL, (r + 1) * CELL)
                ab = bbox(dh, cb)
                cl = bbox(cloth, cb)
                # 头部外框只看衣服以上的默认头发（侧面帧默认头发层里还有鞋）
                if ab and cl:
                    ab = bbox(dh, (cb[0], cb[1], cb[2], cb[1] + cl[1] + 4)) or ab
                if not (wb and ab):
                    continue
                dx = round((ab[0] + ab[2]) / 2 - (wb[0] + wb[2]) / 2)
                dy = ab[1] - wb[1]
                for k, im in src.items():
                    piece = im.crop((0, r * WC[1], WC[0], (r + 1) * WC[1]))
                    out[k].alpha_composite(piece, (cb[0] + dx, cb[1] + dy)) if dx >= 0 and dy >= 0 else \
                        out[k].alpha_composite(piece.crop((max(0, -dx), max(0, -dy), WC[0], WC[1])), (cb[0] + max(0, dx), cb[1] + max(0, dy)))
                # 拆错进默认头发层的鞋
                if cl:
                    px, hp = dh.load(), out["hair"].load()
                    for y in range(cb[1] + (cl[1] + cl[3]) // 2, cb[3]):
                        for x in range(cb[0], cb[2]):
                            if px[x, y][3] > 0:
                                hp[x, y] = px[x, y]
        # 身体层在默认头发位置挖了洞（默认头发盖着），新头发没盖到的洞用最近的身体颜色补进头发补皮层
        body = Image.open(d / f"{sheet}_body.png").convert("RGBA")
        bp, hp, sp, dp = body.load(), out["hair"].load(), out["hairskin"].load(), dh.load()

        def solid(x, y):
            return 0 <= x < W and 0 <= y < H and bp[x, y][3] > 200

        for _ in range(3):
            fill = []
            for y in range(H):
                for x in range(W):
                    if bp[x, y][3] > 200 or hp[x, y][3] > 160 or sp[x, y][3] > 160 or dp[x, y][3] < 60:
                        continue
                    sides = sum(any(solid(x + a * k, y + b * k) or sp[min(W - 1, max(0, x + a * k)), min(H - 1, max(0, y + b * k))][3] > 160
                                    for k in range(1, 9)) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                    if sides >= 3:
                        best = None
                        for rr in range(1, 9):
                            for a in range(-rr, rr + 1):
                                for b in (-rr, rr):
                                    for q in ((x + a, y + b), (x + b, y + a)):
                                        if solid(*q) and max(bp[q][:3]) > 150:
                                            best = bp[q]
                                            break
                                    if best:
                                        break
                                if best:
                                    break
                            if best:
                                break
                        if best:
                            fill.append((x, y, best))
            for x, y, c in fill:
                sp[x, y] = c[:3] + (255,)
        for k, im in out.items():
            slot = f"face_{face_id}" if k == "face" else f"hair_{hair_id}"
            p = d / "parts" / slot / f"{sheet}_{k}.png"
            p.parent.mkdir(parents=True, exist_ok=True)
            im.save(p)
        print(sheet, "完成")
        if "--check-dir" in opt:
            check_sheet(d, sheet, Path(opt["--check-dir"]))


if __name__ == "__main__":
    main()

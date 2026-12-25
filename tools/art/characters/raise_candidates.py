"""工具举过头顶的角度候选审核图（2026-11-16 用户挑斧头、镐子举起的画法）：把 2 行 3 列的候选工具图（品红底）
逐个挂到主角锄头动作“举过头顶”那一帧的手上，朝下、朝上各一张人，每种下面标序号（审核图，可以有数字）。

用法：uv run --offline --with pillow python tools/art/characters/raise_candidates.py <候选图> <输出.png>
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit_outfit import unmagenta  # noqa: E402

HERO = Path("assets/characters/protagonist")
C = 224
LAYERS = ["body", "bottom", "top", "shoes", "hair"]
TINT = {"top": (0xee, 0xe5, 0xcf), "bottom": (0x3e, 0x4f, 0x78), "shoes": (0x6a, 0x4a, 0x2f)}  # prop.gd HERO_TINTS
HAND = {0: (101, 121), 1: (150, 116)}  # 锄头第 0 帧举过头顶时两拳中心（tool_swing.json）
TOOL_H = 63  # 工具全长上限（源像素），锄头在身体帧上的长度
HEAD_W = 30  # 铁头宽上限，锄头头部在身体帧上的宽度


def metal_width(im):
    import colorsys
    xs = [x for y in range(im.height) for x in range(im.width)
          if (lambda p: p[3] > 160 and colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)[1] < 0.2 and sum(p[:3]) > 250)(im.getpixel((x, y)))]
    return (max(xs) - min(xs) + 1) if xs else im.width


def hero_cell(row):
    out = None
    for l in LAYERS:
        im = Image.open(HERO / f"work_hoe_{l}.png").convert("RGBA").crop((0, row * C, C, (row + 1) * C))
        if l in TINT:  # 灰度模板按游戏里的默认色相乘
            t = TINT[l]
            im = Image.merge("RGBA", [b.point(lambda v, k=k: v * k // 255) for b, k in zip(im.split()[:3], t)] + [im.getchannel("A")])
        out = im if out is None else Image.alpha_composite(out, im)
    return out


def main():
    src, dst = sys.argv[1], sys.argv[2]
    rows_n, cols_n = (int(v) for v in (sys.argv[3] if len(sys.argv) > 3 else "2x3").split("x"))
    names = sys.argv[4].split(",") if len(sys.argv) > 4 else ["斧头"] * 3 + ["镐子"] * 3
    raw = unmagenta(Image.open(src).convert("RGB"))
    cw, ch = raw.width // cols_n, raw.height // rows_n
    tools = []
    for r in range(rows_n):
        for c in range(cols_n):
            cell = raw.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            bb = cell.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox()
            cell = cell.crop(bb)
            # 大小以锄头为准（2026-11-16 用户：工具头太大）：铁头宽不超过锄头头部（身体帧上约 30 源像素），全长不超过锄头（约 63）
            hw = metal_width(cell)
            k = min(TOOL_H / cell.height, HEAD_W / max(1, hw))
            tools.append(cell.resize((max(1, round(cell.width * k)), max(1, round(cell.height * k))), Image.LANCZOS))
    S = int(sys.argv[5]) if len(sys.argv) > 5 else 2
    pad = 40
    W = 6 * 2 * C * S // 2
    n = len(tools)
    out = Image.new("RGBA", (n * C * S, 2 * C * S + 2 * pad + 60), (183, 201, 138, 255))
    dr = ImageDraw.Draw(out)
    try:
        font = ImageFont.truetype("assets/ChineseFont.ttc", 40)
    except OSError:
        font = ImageFont.load_default()
    for i, tool in enumerate(tools):
        for row_i, row in enumerate([0, 1]):
            cell = Image.new("RGBA", (C, C))
            body = hero_cell(row)
            hx, hy = HAND[row]
            # 柄尾往上 14% 处握在手里
            a = tool.getchannel("A")
            gy = tool.height - 3 - round(tool.height * 0.14)
            xs = [x for x in range(tool.width) if a.getpixel((x, gy)) > 128] or [tool.width // 2]
            gx = sum(xs) / len(xs)
            pos = (round(hx - gx), round(hy - gy))
            if row == 1:  # 背对：工具在头前面（远处），先画工具再画人
                cell.alpha_composite(tool, pos) if pos[0] >= 0 and pos[1] >= 0 else cell.paste(tool, pos, tool)
                cell.alpha_composite(body)
                hand = body.crop((hx - 11, hy - 11, hx + 11, hy + 11))
            else:
                cell.alpha_composite(body)
                cell.paste(tool, pos, tool)
                hand = body.crop((hx - 11, hy - 11, hx + 11, hy + 11))
                cell.alpha_composite(hand, (hx - 11, hy - 11))
            big = cell.resize((C * S, C * S), Image.NEAREST)
            out.alpha_composite(big, (i * C * S, pad + row_i * C * S))
        label = names[i] + " " + str(sum(1 for j in range(i + 1) if names[j] == names[i]))
        dr.text((i * C * S + C * S // 2 - 70, 2 * C * S + pad + 6), label, fill=(40, 50, 30, 255), font=font)
    dr.text((10, 2), "上：面对镜头举过头顶　下：背对镜头举过头顶", fill=(40, 50, 30, 255), font=font)
    out.convert("RGB").save(dst)
    print(out.size)


if __name__ == "__main__":
    main()

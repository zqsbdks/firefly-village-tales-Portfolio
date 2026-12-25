"""动作表头发、皮肤颜色按走路图统一（2026-11-17 主管：一挥工具头发就变色）。
头发层整层、身体层里的皮肤像素，按亮度排名对到走路图同一层的颜色（直方图匹配），明暗关系不变、色相饱和度跟走路图一致。
衣服、裤子、鞋是灰度模板，游戏里统一上色，不用改；只报一下它们的平均灰度差。

用法：uv run --offline --with pillow python tools/art/characters/palette_match.py <角色目录> <表名…> [--check]
  --check 只打印平均色，不改文件。
"""
import colorsys
import sys
from pathlib import Path

from PIL import Image


def lum(p):
    return 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]


def skin(p):
    if p[3] < 150:
        return False
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    return 0.02 <= h <= 0.12 and 0.12 <= s <= 0.6 and v > 0.55


def mean(px):
    return tuple(round(sum(p[k] for p in px) / max(1, len(px))) for k in range(3))


def ramp_from(px):
    r = sorted((p[:3] for p in px), key=lum)
    w = max(1, len(r) // 32)
    return [tuple(round(sum(c[k] for c in r[max(0, j - w):j + w + 1]) / len(r[max(0, j - w):j + w + 1])) for k in range(3)) for j in range(len(r))]


def remap(im, sel, ramp):
    px = list(im.getdata())
    idx = [i for i, p in enumerate(px) if sel(p)]
    order = sorted(idx, key=lambda i: lum(px[i]))
    n = max(1, len(order) - 1)
    for k, i in enumerate(order):
        c = ramp[min(len(ramp) - 1, int(k / n * (len(ramp) - 1)))]
        px[i] = c + (px[i][3],)
    out = Image.new("RGBA", im.size)
    out.putdata(px)
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check = "--check" in sys.argv
    d = Path(args[0])
    walk = {l: Image.open(d / f"walk_{l}.png").convert("RGBA") for l in ("hair", "body")}
    hair_px = [p for p in walk["hair"].getdata() if p[3] > 200]
    skin_px = [p for p in walk["body"].getdata() if skin(p)]
    hair_ramp, skin_ramp = ramp_from(hair_px), ramp_from(skin_px)
    print("走路图", "头发", mean(hair_px), "皮肤", mean(skin_px))
    for sheet in args[1:]:
        hp = d / f"{sheet}_hair.png"
        bp = d / f"{sheet}_body.png"
        if not hp.exists():
            continue
        hair = Image.open(hp).convert("RGBA")
        body = Image.open(bp).convert("RGBA")
        h0 = mean([p for p in hair.getdata() if p[3] > 200])
        s0 = mean([p for p in body.getdata() if skin(p)])
        print(sheet, "头发", h0, "皮肤", s0)
        if check:
            continue
        remap(hair, lambda p: p[3] > 0, hair_ramp).save(hp)
        remap(body, skin, skin_ramp).save(bp)


if __name__ == "__main__":
    main()

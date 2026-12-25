"""Codex 重画的等鱼图衬衫偏暖（饱和度 0.18，原图 0.12），拆层分不清衬衫和皮肤：饱和度 < 0.24、偏亮的米白像素饱和度减半，
前臂（0.31）、脸（0.38）不动；只动每格头发下沿以下（2026-11-17）。用法：python desat_shirt.py <输入> <输出>"""
import colorsys
import sys

from PIL import Image

im = Image.open(sys.argv[1]).convert("RGB")
px = im.load()
n = 0
# 只动头发下沿以下（脸在头发下沿以上；脸颊、牙齿的高光饱和度也低，动了会被拆进衣服层），4×4 格
cw = im.width // 4
floors = {}
for r in range(4):
    for f in range(4):
        body = [y for y in range(r * cw, (r + 1) * cw) for x in range(f * cw, (f + 1) * cw, 3)
                if not (px[x, y][0] > 200 and px[x, y][2] > 200 and px[x, y][1] < 90)]
        if not body:
            floors[(f, r)] = r * cw
            continue
        top, bot = min(body), max(body)
        lim = top + (bot - top) * 0.45  # 头发只在人物上 45% 里找（鞋也是棕色）
        ys = [y for y in range(top, int(lim)) for x in range(f * cw, (f + 1) * cw, 2)
              if (lambda h, s, v: h * 360 < 30 and s > 0.4 and 0.25 < v < 0.8)(*colorsys.rgb_to_hsv(*(c / 255 for c in px[x, y])))]
        floors[(f, r)] = max(ys) if ys else r * cw
for y in range(im.height):
    for x in range(im.width):
        if y <= floors[(min(3, x // cw), min(3, y // cw))]:
            continue
        r, g, b = px[x, y]
        if r > 200 and b > 200 and g < 90:
            continue
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        if s < 0.24 and v > 0.6:
            px[x, y] = tuple(round(c * 255) for c in colorsys.hsv_to_rgb(h, s * 0.5, v))
            n += 1
im.save(sys.argv[2])
print("减饱和", n)

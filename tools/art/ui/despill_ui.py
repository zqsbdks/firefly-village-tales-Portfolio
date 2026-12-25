"""界面素材去品红残边（2026-11-11 界面重设计）。

网页出的图是品红底，去底以后半透明的阴影、边缘里还混着品红，贴到游戏里是一圈紫边。
只处理离透明像素 4 格以内、明显偏品红（红蓝都比绿高 60 以上）的像素：把多出来的红蓝减掉，再按偏多少降一点不透明度。
粉色、淡紫这些本来的颜色（偏得不多）不动。
用法：uv run --offline --with pillow python -X utf8 tools/art/ui/despill_ui.py assets/ui/ur_*.png
"""
import glob
import sys

from PIL import Image, ImageFilter


def clean(path: str) -> int:
    im = Image.open(path).convert("RGBA")
    px = im.load()
    w, h = im.size
    near = im.getchannel("A").point(lambda a: 255 if a < 250 else 0).filter(ImageFilter.MaxFilter(9)).load()
    changed = 0
    for y in range(h):
        for x in range(w):
            if not near[x, y]:
                continue
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            spill = min(r, b) - g
            if spill > 60:
                px[x, y] = (r - spill, g, b - spill, int(a * (1.0 - min(1.0, spill / 255.0) * 0.6)))
                changed += 1
    if changed:
        im.save(path)
    return changed


if __name__ == "__main__":
    for pattern in sys.argv[1:]:
        for f in sorted(glob.glob(pattern)):
            n = clean(f)
            if n: print(f, n)

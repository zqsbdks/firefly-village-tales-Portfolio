"""等鱼图前臂改肤色：以原图为底，只从 Codex 重画图里搬“原图是米白、新图是肤色”的像素（交叉的前臂和手），
外加紧挨着它们、新图里新画的深色描边（袖口那一圈）。其余（衣服、头发、位置）一律保持原图，免得重画图整体偏色、错位。
（2026-11-17：Codex 整张重画后衬衫饱和度从 0.12 升到 0.19，拆层分不清衬衫，背上出现肤色斑。）

用法：uv run --offline --with pillow python tools/art/characters/merge_arm_fix.py <原图> <重画图> <输出>
"""
import colorsys
import sys

from PIL import Image


def hsv(p):
    return colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)


def cream(p):
    h, s, v = hsv(p)
    return s < 0.22 and v > 0.6 and not (p[0] > 200 and p[2] > 200 and p[1] < 90)


def skin(p):
    h, s, v = hsv(p)
    return h * 360 < 32 and 0.18 <= s <= 0.65 and v > 0.55


def main():
    old = Image.open(sys.argv[1]).convert("RGB")
    new = Image.open(sys.argv[2]).convert("RGB").resize(old.size, Image.LANCZOS)
    op, np_ = old.load(), new.load()
    W, H = old.size
    out = old.copy()
    xp = out.load()
    moved = set()
    for y in range(H):
        for x in range(W):
            if cream(op[x, y]) and skin(np_[x, y]):
                moved.add((x, y))
    # 去掉零星的点（重画图衣服阴影偶尔偏暖）：周围 5×5 里至少 8 个也是搬过来的才算
    keep = {q for q in moved if sum((q[0] + a, q[1] + b) in moved for a in range(-2, 3) for b in range(-2, 3)) >= 8}
    for (x, y) in keep:
        xp[x, y] = np_[x, y]
    # 袖口、手臂描边：紧挨搬过来的像素（2 像素内）、原图是米白、新图是深色的
    n_line = 0
    for (x, y) in list(keep):
        for a in range(-2, 3):
            for b in range(-2, 3):
                q = (x + a, y + b)
                if 0 <= q[0] < W and 0 <= q[1] < H and q not in keep and cream(op[q]) and max(np_[q]) < 110:
                    xp[q] = np_[q]
                    n_line += 1
    out.save(sys.argv[3])
    print("搬过来肤色", len(keep), "描边", n_line)


if __name__ == "__main__":
    main()

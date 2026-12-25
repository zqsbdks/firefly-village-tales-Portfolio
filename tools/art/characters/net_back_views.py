"""捕虫网朝上（背对镜头）用的两张角度图（2026-11-17 用户：背对着用时网口朝着人，方向反了）。
从现有 net_side.png（网圈正面、看得到网里面）、net_cover.png（罩地）改出：
  net_back.png    ：从网兜背面看——网圈照旧，圈里是鼓向镜头的网兜（中间亮、近圈暗，几道缝线从中间放射），
                    网兜往下垂、盖住网圈下沿；原来挂在右边的网兜去掉。看不到网口，开口朝前（画面上方）。
  net_cover_up.png：罩地——网兜照 net_cover 原样开口朝下扣在地上，柄改成从网圈近侧（下沿中间）往下伸向人。
用法：uv run --offline --with pillow python tools/art/characters/net_back_views.py
"""
import math
from pathlib import Path

from PIL import Image

V = Path(__file__).resolve().parents[3] / "assets" / "items" / "tool" / "views"
CX, CY, R_IN, R_OUT = 57, 57, 45, 56
OUTLINE = (92, 58, 66, 255)


def back():
    side = Image.open(V / "net_side.png").convert("RGBA")
    W, H = side.size
    sp = side.load()
    out = Image.new("RGBA", (W, H))
    op = out.load()
    # 柄（网圈下面那一截）和网圈
    for y in range(H):
        for x in range(W):
            p = sp[x, y]
            if p[3] < 30:
                continue
            d = math.hypot(x - CX, y - CY)
            if (R_IN - 1 <= d <= R_OUT + 1) or (y > CY + R_IN and 45 <= x <= 68 and d > R_IN):
                op[x, y] = p
    # 网兜：圈内整片＋往下垂的一块（盖住网圈下沿），中间亮、边上暗
    def in_bag(x, y):
        if math.hypot(x - CX, y - CY) < R_IN + 1.5:
            return True
        ex, ey = (x - CX) / 41.0, (y - (CY + 14)) / 52.0
        return ex * ex + ey * ey <= 1.0 and y > CY
    hx, hy = CX - 8, CY + 2  # 高光中心
    for y in range(H):
        for x in range(W):
            if not in_bag(x, y):
                continue
            t = min(1.0, math.hypot(x - hx, y - hy) / 62.0)
            base = (250, 244, 250)
            edge = (206, 180, 214)
            c = tuple(round(base[i] * (1 - t) + edge[i] * t) for i in range(3))
            # 缝线：从网兜鼓起的尖（高光中心）往外放射 6 道
            ang = math.degrees(math.atan2(y - hy, x - hx)) % 60
            if math.hypot(x - hx, y - hy) > 9 and min(ang, 60 - ang) < 1.6:
                c = tuple(round(v * 0.9) for v in c)
            op[x, y] = c + (255,)
    # 网兜描边
    bag = {(x, y) for y in range(H) for x in range(W) if in_bag(x, y)}
    for (x, y) in bag:
        if any((x + a, y + b) not in bag for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            # 上半圈被网圈压着（网兜在圈后面），只描下垂那段
            if y > CY + R_IN - 8 or math.hypot(x - CX, y - CY) > R_IN + 1:
                op[x, y] = OUTLINE
    out.save(V / "net_back.png")
    return out


def cover_up():
    cov = Image.open(V / "net_cover.png").convert("RGBA")
    cp = cov.load()
    # 网兜和网圈：左下那块（去掉往右上伸的柄）
    dome = Image.new("RGBA", (150, 126))
    dp = dome.load()
    for y in range(140, 266):
        for x in range(0, 150):
            p = cp[x, y]
            if p[3] < 30:
                continue
            gold = p[0] > 150 and p[1] > 100 and p[2] < 110
            dp[x, y - 140] = p
    # 残留的旧柄：网圈以上（原图 y<192）的金色像素，以及 2 像素内没有网兜（浅色）的深色描边
    for y in range(0, 52):
        for x in range(150):
            p = dp[x, y]
            if p[3] < 30:
                continue
            if p[0] - p[2] > 55 and p[1] > 60:  # 金色（含亮黄高光）；网兜是粉白，红蓝差小
                dp[x, y] = (0, 0, 0, 0)
    for y in range(0, 52):
        for x in range(150):
            p = dp[x, y]
            if p[3] < 30 or max(p[:3]) > 140:
                continue
            near = any(0 <= x + a < 150 and 0 <= y + b < 126 and dp[x + a, y + b][3] > 30 and min(dp[x + a, y + b][:3]) > 170
                       for a in range(-2, 3) for b in range(-2, 3))
            if not near:
                dp[x, y] = (0, 0, 0, 0)
    bb = dome.getbbox()
    dome = dome.crop(bb)
    side = Image.open(V / "net_side.png").convert("RGBA")
    # 柄要够长：朝上罩前方一格时网兜得落在头顶上方看得见（11-17 录像里短柄网兜全被人挡住）
    seg = side.crop((45, 120, 69, 287))  # 柄的下段（带圆头）
    handle = Image.new("RGBA", (24, seg.height + 60))
    handle.alpha_composite(side.crop((45, 120, 69, 180)), (0, 0))
    handle.alpha_composite(seg, (0, 60))
    W, Hd = dome.width, dome.height
    H = Hd - 14 + handle.height
    out = Image.new("RGBA", (W, H))
    cx = W // 2
    rim_y = Hd - 14  # 网圈近侧（下沿）
    out.alpha_composite(dome, (0, 0))
    out.alpha_composite(handle.crop((0, handle.height - (H - rim_y), 24, handle.height)), (cx - 12, rim_y))
    out.save(V / "net_cover_up.png")
    print("net_cover_up", out.size, "握点", (cx, H - 10))
    return out


if __name__ == "__main__":
    b = back()
    c = cover_up()
    prev = Image.new("RGBA", (b.width + c.width + 20, max(b.height, c.height)), (183, 201, 138, 255))
    prev.alpha_composite(b, (0, 0))
    prev.alpha_composite(c, (b.width + 20, 0))
    out = Path(__file__).resolve().parents[3] / ".test_runs" / "net_back_preview.png"
    prev.resize((prev.width * 2, prev.height * 2), Image.NEAREST).save(out)
    print(out)

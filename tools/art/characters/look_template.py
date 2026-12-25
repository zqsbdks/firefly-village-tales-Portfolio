"""新造型头发、眼镜按模板做（2026-11-17 主管定，不再让 AI 逐套出头发）：
头发：发型模板 × 换色——直接用默认头发这一张表的形状，逐帧按亮度排名映射到新发色色板（取新发型走路图头发的颜色），
      明暗层次照原样，所以每帧必然和身体对齐。默认头发层里拆错进去的鞋（衣服下半截以下）不换色、原样保留。
      发型轮廓不同的（长发、马尾、帽子）以后另做发型模板，每种按游戏身体帧逐帧画一次。
眼镜：镜框贴片 × 脸部锚点——贴片由程序画（正面、左、右三种；背面不显示），
      锚点是每帧的眼睛中心（身体层头部里不挨透明的深色像素），从默认走路图和每个动作帧各自标出；
      贴片中心贴到每帧眼睛上，跟头部一起上下动。走路图本身也用这套贴片重出一张，保证走路和动作同款。
      某帧找不到眼睛（手挡脸等）时按默认头发外框位移代替。

用法：uv run --offline --with pillow python tools/art/characters/look_template.py <角色目录> <表名…> [--hair 02] [--face 01] [--check-dir 目录]
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from palette_match import ramp_from, lum  # noqa: E402
from parts_clean import check_sheet, seal, hair_ok  # noqa: E402

CELL = 224
WC = (96, 128)


def bbox(im, box):
    return im.crop(box).getchannel("A").point(lambda v: 255 if v > 100 else 0).getbbox()


def eye_anchor(body, hair, cloth, box, expect=None):
    """box 内的眼睛中心：默认头发外框（衣服以上）左右范围内、衣服以上，身体层里不挨透明、默认头发没盖住（看得见）的深色像素；
    只取深色像素最多的那一横带上下 4 像素（眼睛最大，排除嘴、鼻、手）。expect＝预计眼睛离头顶的高度，给了就只在它上下 7 像素里找。"""
    hb, cb = head_box(hair, cloth, box), bbox(cloth, box)
    if not hb:
        return None
    y1 = box[1] + (cb[1] if cb else (hb[3] + 10))
    bp, hp = body.load(), hair.load()
    W, H = body.size
    pts = []
    for y in range(box[1] + hb[1], min(y1, H - 1)):
        for x in range(box[0] + hb[0], box[0] + hb[2]):
            p = bp[x, y]
            if p[3] > 200 and max(p[:3]) < 95 and hp[x, y][3] < 60 and all(
                    bp[x + a, y + b][3] > 200 for a in (-1, 0, 1) for b in (-1, 0, 1) if 0 <= x + a < W and 0 <= y + b < H):
                pts.append((x, y))
    if expect is not None:
        pts = [q for q in pts if abs(q[1] - (box[1] + hb[1] + expect)) <= 7]
    if len(pts) < 3:
        return None
    rows = {}
    for q in pts:
        rows[q[1]] = rows.get(q[1], 0) + 1
    peak = max(rows, key=lambda y: sum(rows.get(y + k, 0) for k in range(-2, 3)))
    pts = [q for q in pts if abs(q[1] - peak) <= 4]
    # 连通块：最大的两块、高度相近、间距 9～20 就当两只眼（正面用），否则左右眼都记成中心
    ps, comps = set(pts), []
    while ps:
        q0 = ps.pop()
        comp, todo = [q0], [q0]
        while todo:
            x, y = todo.pop()
            for a in (-1, 0, 1):
                for b in (-1, 0, 1):
                    q = (x + a, y + b)
                    if q in ps:
                        ps.remove(q)
                        comp.append(q)
                        todo.append(q)
        comps.append(comp)
    comps.sort(key=len, reverse=True)
    cen = [(sum(q[0] for q in c) / len(c), sum(q[1] for q in c) / len(c)) for c in comps[:2]]
    cx, cy = sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts)
    if len(cen) == 2 and abs(cen[0][1] - cen[1][1]) <= 4 and 9 <= abs(cen[0][0] - cen[1][0]) <= 20:
        lx, rx = sorted((cen[0][0], cen[1][0]))
        return ((lx + rx) / 2, (cen[0][1] + cen[1][1]) / 2, lx, rx)
    return (cx, cy, None, None)  # 中心、左眼 x、右眼 x（没认出两只眼时为空）


FRAME = (150, 38, 40, 255)  # 红棕镜框
FRAME_D = (104, 26, 30, 255)  # 下沿、镜腿暗一档
FRAME_L = (214, 96, 86, 255)  # 左上一点高光


def draw_glasses(row, gap=15.0):
    """程序画的镜框贴片（11-17 主管：眼镜不从图里拆，按朝向画几种小贴片）。返回 (图, 锚点)，锚点贴到眼睛中心。
    正面：两个直径 9 的圆框＋鼻梁，两镜片中心距＝这一帧两眼中心距（gap）；朝左：脸前一片窄镜片（宽 4 高 9）＋往后的镜腿；朝右是朝左的镜像。背面不画。"""
    import math
    if row == 0:
        gap = max(11.0, min(19.0, gap))
        w = int(gap + 11)
        im = Image.new("RGBA", (w, 11))
        px = im.load()
        c0 = 5.0
        for cx in (c0, c0 + gap):
            for k in range(72):
                a = k / 72 * 2 * math.pi
                x, y = round(cx + 4.4 * math.cos(a)), round(5 + 4.4 * math.sin(a))
                if 0 <= x < w and 0 <= y < 11:
                    px[x, y] = FRAME_D if math.sin(a) > 0.55 else FRAME_L if (math.cos(a) < -0.5 and math.sin(a) < -0.3) else FRAME
        for x in range(round(c0 + 4.4), round(c0 + gap - 4.4) + 1):
            px[x, 4] = FRAME
        return im, (c0 + gap / 2, 2)  # 锚点抓到的是上眼睫粗线，镜片中心要再往下 3
    if row in (2, 3):
        im = Image.new("RGBA", (16, 11))
        px = im.load()
        for k in range(48):
            a = k / 48 * 2 * math.pi
            x, y = round(3 + 1.8 * math.cos(a)), round(5 + 4.2 * math.sin(a))
            px[x, y] = FRAME_D if math.sin(a) > 0.55 else FRAME
        for x in range(5, 16):
            px[x, 3 + (x > 12)] = FRAME_D
        if row == 3:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
            return im, (12, 2)
        return im, (3, 2)
    return None, None


def head_box(hair, cloth, box):
    """衣服以上的默认头发外框（侧面帧默认头发层里还有鞋，要排除）。"""
    cb = bbox(cloth, box)
    hb = bbox(hair, (box[0], box[1], box[2], box[1] + cb[1] + 4)) if cb else None
    return hb or bbox(hair, box)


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
    # 新发色色板：取新发型第一版走路图头发的颜色（留底在 art_work，走路图自己也会被本脚本重出）
    pal = Path(__file__).resolve().parents[3] / "art_work" / "hero_parts_20261117" / "palette" / f"hair{hair_id}_walk_palette.png"
    ramp = ramp_from([p for p in Image.open(pal).convert("RGBA").get_flattened_data() if p[3] > 200])
    # 走路图：眼镜贴片和它相对眼睛（找不到眼睛时相对头发外框）的位置
    wbody = Image.open(d / "walk_body.png").convert("RGBA")
    whair = Image.open(d / "walk_hair.png").convert("RGBA")
    wcloth = Image.open(d / "walk_top.png").convert("RGBA")
    wcloth.alpha_composite(Image.open(d / "walk_bottom.png").convert("RGBA"))
    wface = Image.open(d / "parts" / f"face_{face_id}" / "walk_face.png").convert("RGBA")
    patch = {}
    for r in (0, 2, 3):
        box = (0, r * WC[1], WC[0], (r + 1) * WC[1])
        piece, anchor = draw_glasses(r)
        eye = eye_anchor(wbody, whair, wcloth, box)
        hb = head_box(whair, wcloth, box)
        if not eye:
            continue
        patch[r] = {"im": piece, "pos": (eye[0] - anchor[0], eye[1] - anchor[1]),
                    "eye": eye, "head": (box[0] + (hb[0] + hb[2]) / 2, box[1] + hb[1]),
                    "expect": (eye[1] - box[1] - hb[1]) if eye else None,
                    "gap": (eye[3] - eye[2]) if eye[2] is not None else 15.0,
                    "mid_dx": eye[0] - box[0] - (hb[0] + hb[2]) / 2}
    for sheet in args[1:]:
        dh = Image.open(d / f"{sheet}_hair.png").convert("RGBA")
        body = Image.open(d / f"{sheet}_body.png").convert("RGBA")
        cloth = Image.open(d / f"{sheet}_top.png").convert("RGBA")
        cloth.alpha_composite(Image.open(d / f"{sheet}_bottom.png").convert("RGBA"))
        W, H = dh.size
        cw, ch = (CELL, CELL) if W % CELL == 0 and H % CELL == 0 else (128, 128) if sheet.startswith(("sit_", "lie")) else WC  # 动作表 224 格，坐卧 128 格，走路类 96×128 格
        lying = sheet in ("lie", "lie_in")  # lie_edge 是坐在床边，按坐处理
        hair = dh.copy()
        face = Image.new("RGBA", (W, H))
        hp = hair.load()
        log = []
        for r in range(H // ch):
            for f in range(W // cw):
                box = (f * cw, r * ch, (f + 1) * cw, (r + 1) * ch)
                cb = bbox(cloth, box)
                feet_y = box[1] + (cb[1] + cb[3]) // 2 if cb and not lying else box[3]  # 躺着的图头可能在下方，不按“下半截是鞋”处理
                # 头发换色：这一格衣服下半截以上的头发像素，按亮度排名映射到新发色色板
                idx = [(x, y) for y in range(box[1], feet_y) for x in range(box[0], box[2]) if hp[x, y][3] > 0]
                idx.sort(key=lambda q: lum(hp[q]))
                n = max(1, len(idx) - 1)
                for k, q in enumerate(idx):
                    c = ramp[min(len(ramp) - 1, int(k / n * (len(ramp) - 1)))]
                    hp[q] = c + (hp[q][3],)
                # 眼镜贴片
                # 朝向：四行的表按行（下、上、左、右）；坐、卧一行四格按列；其余（姿势表）自动判断
                if H // ch == 4:
                    dr = r
                elif lying:
                    dr = (0 if f == 0 else (f if sheet == "lie_in" and f in (2, 3) else None))  # 仰面那格正脸；半躺的侧面两格是侧脸；全躺侧躺两格头是横的，下面转正另贴
                elif sheet.startswith(("sit_", "lie_edge")):
                    dr = (0, 1, 2, 3)[f] if f < 4 else None
                elif sheet == "pose":
                    dr = (0, 1, 3, 0, 0, 1, 0, None)[f] if f < 8 else None  # 姿势表：正、背、朝右、闭眼特写、跪坐正、跪坐背、泡汤
                else:
                    e0 = eye_anchor(body, dh, cloth, box)
                    hb0 = head_box(dh, cloth, box)
                    if not e0 or not hb0:
                        dr = 1
                    elif e0[2] is not None:
                        dr = 0
                    else:
                        dr = 2 if e0[0] < box[0] + (hb0[0] + hb0[2]) / 2 else 3
                if dr not in patch or not head_box(dh, cloth, box):
                    continue
                r_save, r = r, dr
                pt = patch[r]
                eye = eye_anchor(body, dh, cloth, box, None if sheet.startswith("lie") else pt["expect"])
                if eye is None and sheet.startswith("lie"):  # 躺着的图找不到眼睛就不贴（按站姿推算会落到领口）
                    r = r_save
                    continue
                if eye and pt["eye"]:
                    dx, dy = eye[0] - pt["eye"][0], eye[1] - pt["eye"][1]
                    how = "眼"
                else:
                    hb = head_box(dh, cloth, box)
                    dx, dy = box[0] + (hb[0] + hb[2]) / 2 - pt["head"][0], box[1] + hb[1] - pt["head"][1]
                    how = "头"
                if r == 0:
                    # 正面：认出两只眼就按两眼中点和眼距画；否则眼睛高度用找到的（或按走路图推算），左右按头发外框中心，眼距用走路图的
                    hb = head_box(dh, cloth, box)
                    if eye and eye[2] is not None:
                        gx, gy, gap = eye[0], eye[1], eye[3] - eye[2]
                    else:
                        gx = box[0] + (hb[0] + hb[2]) / 2 + pt["mid_dx"]
                        gy = eye[1] if eye else box[1] + hb[1] + pt["expect"]
                        gap = pt["gap"]
                    g_im, g_at = draw_glasses(0, gap)
                    face.alpha_composite(g_im, (round(gx - g_at[0]), round(gy - g_at[1])))
                else:
                    face.alpha_composite(pt["im"], (round(pt["pos"][0] + dx), round(pt["pos"][1] + dy)))
                log.append(f"{r}{f}{how}")
                r = r_save
        # 侧躺的两格（第 2 格头在右、第 3 格头在左，脸转了 90°）：把这一格转正，找两只眼、画正面镜框，再转回去贴上（2026-11-17 待补做掉）
        if sheet == "lie":
            for f, rot in ((2, 90), (3, -90)):
                if f >= W // cw:
                    continue
                box = (f * cw, 0, (f + 1) * cw, ch)
                ub, uh, uc = (im.crop(box).rotate(rot, expand=True) for im in (body, dh, cloth))
                e = eye_anchor(ub, uh, uc, (0, 0, ub.width, ub.height))
                if not e:
                    continue
                gap = e[3] - e[2] if e[2] is not None else patch.get(0, {}).get("gap", 15.0)
                g_im, g_at = draw_glasses(0, gap)
                layer = Image.new("RGBA", ub.size)
                layer.alpha_composite(g_im, (round(e[0] - g_at[0]), round(e[1] - g_at[1])))
                face.alpha_composite(layer.rotate(-rot, expand=True), (box[0], box[1]))
                log.append(f"侧躺{f}")
        # 头顶露出的旧发梢：身体层里头部上 40%、新头发没盖、紧挨新头发（3 像素内）的像素，补成最近的新头发色
        bp = body.load()
        for r in range(H // ch):
            for f in range(W // cw):
                box = (f * cw, r * ch, (f + 1) * cw, (r + 1) * ch)
                hb = head_box(dh, cloth, box)
                if not hb:
                    continue
                ylim = box[1] + hb[1] + round((hb[3] - hb[1]) * 0.4)
                for y in range(max(0, box[1] + hb[1] - 6), ylim):
                    for x in range(max(0, box[0] + hb[0] - 6), min(W, box[0] + hb[2] + 6)):
                        if bp[x, y][3] < 60 or hp[x, y][3] > 120:
                            continue
                        c = bp[x, y]
                        mx, mn = max(c[:3]), min(c[:3])
                        if mx > 180 and (mx - mn) / mx < 0.42:  # 皮肤（举到头边的手、额头）不动，只补偏橙偏深的旧发
                            continue
                        near = [(x + a, y + b) for a in range(-3, 4) for b in range(-3, 4)
                                if 0 <= x + a < W and 0 <= y + b < H and hp[x + a, y + b][3] > 200]
                        if near:
                            q = min(near, key=lambda q: (q[0] - x) ** 2 + (q[1] - y) ** 2)
                            hp[x, y] = hp[q][:3] + (255,)
        # 默认头发层的高光、发丝间有小洞（默认形象底下身体层是同色旧头发看不出），换黑发就露亮块：封口补洞
        seal(hair, hair_ok, rad=2)
        # 外圈去毛边（11-17 主管：黑发边缘锯齿）：贴着透明的一圈和半透明像素，原来是棕发的浅色抗锯齿边，
        # 按亮度排名会分到偏亮的蓝灰，看着发毛——一律换成色板最深的描边色、不透明
        dark = ramp[0]
        hp = hair.load()
        # 眼睛那一片不动（默认头发层把刘海下的眼睛也画进去了，眼白挨着透明处会被当成毛边涂黑）
        eye_boxes = []
        for r in range(H // ch):
            for f in range(W // cw):
                e = eye_anchor(body, dh, cloth, (f * cw, r * ch, (f + 1) * cw, (r + 1) * ch))
                if e:
                    half = (abs(e[3] - e[2]) / 2 + 7) if e[2] is not None else 9
                    eye_boxes.append((e[0] - half, e[1] - 7, e[0] + half, e[1] + 6))
        def in_eyes(x, y):
            return any(b[0] <= x <= b[2] and b[1] <= y <= b[3] for b in eye_boxes)
        edge = []
        for y in range(H):
            for x in range(W):
                p = hp[x, y]
                if p[3] == 0 or in_eyes(x, y):
                    continue
                touch = any(not (0 <= x + a < W and 0 <= y + b < H) or hp[x + a, y + b][3] == 0 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                if p[3] < 200 or (touch and lum(p) > lum(dark) + 40):
                    edge.append((x, y))
        for (x, y) in edge:
            hp[x, y] = dark + (255,)
        # 紧贴头发的红棕身体像素（耳边、刘海旁的旧发边，hair_bleed 认成皮肤没盖）：盖上描边色
        import colorsys
        bp2 = body.load()
        add = []
        floors = {}
        for r in range(H // ch):
            for f in range(W // cw):
                hb = head_box(dh, cloth, (f * cw, r * ch, (f + 1) * cw, (r + 1) * ch))
                floors[(f, r)] = r * ch + hb[3] if hb else r * ch
        for y in range(H):
            for x in range(W):
                if hp[x, y][3] > 0 or bp2[x, y][3] < 120 or y > floors.get((x // cw, y // ch), 0):
                    continue
                q = bp2[x, y]
                h, sat, v = colorsys.rgb_to_hsv(q[0] / 255, q[1] / 255, q[2] / 255)
                if not ((h < 0.08 or h > 0.95) and sat > 0.35 and v < 0.62):
                    continue
                if any(0 <= x + a < W and 0 <= y + b < H and hp[x + a, y + b][3] > 200 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    add.append((x, y))
        for (x, y) in add:
            hp[x, y] = dark + (255,)
        for k, im in (("hair", hair), ("face", face)):
            slot = f"face_{face_id}" if k == "face" else f"hair_{hair_id}"
            p = d / "parts" / slot / f"{sheet}_{k}.png"
            p.parent.mkdir(parents=True, exist_ok=True)
            im.save(p)
        # 头发补皮由 cloth_template.py 写（默认补皮＋只画在上衣层里的手），这里不动
        print(sheet, "眼镜锚点：", " ".join(log))
        if "--check-dir" in opt:
            check_sheet(d, sheet, Path(opt["--check-dir"]))


if __name__ == "__main__":
    main()

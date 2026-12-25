# -*- coding: utf-8 -*-
"""2026-11-12 到的三批图切图（美术会话）：惊蛰宫三处地面废墟和断石灯笼、御岳断桥中段、栈道横向端头、睡觉表情。
去底、切件沿用 slice_audit_art.py（去品红只还原边缘一圈）。
用法：uv run --offline --with pillow --with numpy python -X utf8 tools/art/audit/slice_batch_1112.py [jingzhe lantern bridge deck emote corridor items]

惊蛰宫地面废墟（art_work/jingzhe_grounds_20261111/raw/）→ assets/map_world/<季节>/ruin_惊蛰宫<断阶参道|庭院|石灯笼列>.png：
  盖在地图现有的石板、泥地上，修好后撤掉。按“路身、院身”对到占地（参道 6×11 格、庭院 12×7 格、石灯笼列 18×4 格，每格 64 像素），
  四周各多留 MARGIN 像素放探出去的碎石和草：**画布 = 占地 + 四周各 16 像素；摆的时候图的左上角 = 占地左上角 −(4, 4) 世界单位，按像素 ÷ 4 画**。
  参道原图比占地长（6 格宽时约 13 格高），去掉顶上接石灯笼列的喇叭口后从上往下取 11 格；石灯笼列原图下面接参道的那块凸出只留 16 像素。
断石灯笼 → assets/map_world/<季节>/ruin_石灯笼_1～3.png（歪倒的、断成两截的、只剩半截长青苔的）：
  和现用 prop_石灯笼.png 同一比例（按基座宽对齐）；同一种四季同画布，基座在画布左右正中、脚底贴画布底，照别的摆设“脚底对齐底边正中”放就在原位。
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import slice_audit_art as A  # noqa: E402

ROOT = Path(A.ROOT)
T = 64
MARGIN = 16
SEASONS = [("1_spring_summer", ("spring", "summer")), ("2_autumn_winter", ("autumn", "winter"))]
JG = ROOT / "art_work/jingzhe_grounds_20261111/raw"


def mask(im):
    return np.asarray(im)[..., 3] > 40


def span(counts, frac):
    """计数够多（≥ 最大值的 frac）的那一段的头尾：细草叶、探出去的碎石不算。"""
    idx = np.nonzero(counts >= frac * counts.max())[0]
    return int(idx[0]), int(idx[-1]) + 1


def fit(piece, box, cells):
    """把 piece 里 box（路身、院身，源像素）对到 cells 格，四周各多取 MARGIN 像素；返回 (图, 横竖缩放比的差)。"""
    x0, y0, x1, y1 = box
    kx, ky = cells[0] * T / (x1 - x0), cells[1] * T / (y1 - y0)
    src = (round(x0 - MARGIN / kx), round(y0 - MARGIN / ky), round(x1 + MARGIN / kx), round(y1 + MARGIN / ky))
    out = piece.crop(src).resize((cells[0] * T + 2 * MARGIN, cells[1] * T + 2 * MARGIN), Image.LANCZOS)
    return out, abs(kx / ky - 1.0)


def path_box(piece):
    m = mask(piece)
    rows, cols = m.sum(1), m.sum(0)
    x0, x1 = span(cols, 0.5)
    top, bottom = span(rows, 0.5)
    med = float(np.median(rows[top:bottom]))
    y = top
    while y < bottom and rows[y] > 1.05 * med:  # 顶上接石灯笼列的喇叭口
        y += 1
    k = 6 * T / (x1 - x0)
    return (x0, y, x1, y + round(11 * T / k))


def lamp_box(piece):
    m = mask(piece)
    rows, cols = m.sum(1), m.sum(0)
    x0, x1 = span(cols, 0.3)
    y0, y1 = span(rows, 0.6)  # 下面接参道的凸出只有三分之一宽，不算
    return (x0, y0, x1, y1)


def yard_box(piece):
    m = mask(piece)
    x0, x1 = span(m.sum(0), 0.5)
    y0, y1 = span(m.sum(1), 0.5)
    return (x0, y0, x1, y1)


def jingzhe():
    for key, name, cells, box_of in (("path", "断阶参道", (6, 11), path_box), ("lamp", "石灯笼列", (18, 4), lamp_box), ("yard", "庭院", (12, 7), yard_box)):
        for suffix, seasons in SEASONS:
            ps = A.pieces(A.keyed(JG / ("jg_%s_ruin_%s.png" % (key, suffix))))
            assert len(ps) == 2, (key, suffix, len(ps))
            for piece, season in zip(ps, seasons):
                out, skew = fit(piece, box_of(piece), cells)
                A.save(out, "assets/map_world/%s/ruin_惊蛰宫%s.png" % (season, name))
                print("   横竖缩放差 %.1f%%" % (skew * 100))


def stone_mask(im):
    """石头（低饱和的灰、米、白），不算草、叶子、青苔。"""
    a = np.asarray(im).astype(np.float64)
    mx, mn = a[..., :3].max(-1), a[..., :3].min(-1)
    return (a[..., 3] > 40) & ((mx - mn) / np.maximum(mx, 1.0) < 0.32) & (mx > 90)


# 三种断石灯笼的基座中心在“石头左右范围”里的位置（看图量的：歪倒的和断成两截的基座都在左边）
LANTERN_BASE = [0.22, 0.27, 0.5]


def lantern():
    ps = A.pieces(A.keyed(JG / "jg_lantern_ruin.png"), min_area=600)
    assert len(ps) == 12, len(ps)
    ref = np.asarray(Image.open(ROOT / "assets/map_world/spring/prop_石灯笼.png").convert("RGBA"))[..., 3] > 40
    ref_base = int(ref[-12:].sum(1).max())  # 现用石灯笼的基座宽
    # 第三种（只剩基座和半截灯柱）的基座宽定比例：四季取中位
    widths = []
    for r in range(4):
        sm = stone_mask(ps[r * 3 + 2])
        h = sm.shape[0]
        widths.append(int(sm[int(h * 0.8):].sum(1).max()))
    k = ref_base / float(np.median(widths))
    print("断石灯笼比例 %.3f（现用石灯笼基座宽 %d，画的基座宽 %s）" % (k, ref_base, widths))
    for c in range(3):
        cut = []
        for r in range(4):
            p = ps[r * 3 + c]
            sm = stone_mask(p)
            cols = np.nonzero(sm.sum(0) >= 6)[0]
            base_x = cols[0] + LANTERN_BASE[c] * (cols[-1] - cols[0])
            q = A.scale(p, k)
            cut.append((q, base_x * k))
        half = max(max(bx, q.width - bx) for q, bx in cut)
        w, h = int(np.ceil(half)) * 2, max(q.height for q, _ in cut)
        for (q, bx), season in zip(cut, ("spring", "summer", "autumn", "winter")):
            canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            canvas.alpha_composite(q, (round(w / 2 - bx), h - q.height))
            A.save(canvas, "assets/map_world/%s/ruin_石灯笼_%d.png" % (season, c + 1))


def bridge():
    """御岳断桥中段（坏的、修好的）：画的是缺口连两边的石墩，和地图上两段桥同高（470 源像素 × 0.4539 = 213 像素）。"""
    ps = A.pieces(A.keyed(ROOT / "art_work/art_audit_20261111/raw/aa_gate_r1_bridge_gap.png"))
    assert len(ps) == 2, len(ps)
    k = 213.0 / ps[1].height
    w = max(round(p.width * k) for p in ps)
    for p, name in zip(ps, ("gate_bridge_broken", "gate_bridge_fixed")):
        q = A.scale(p, k)
        canvas = Image.new("RGBA", (w, 213), (0, 0, 0, 0))
        canvas.alpha_composite(q, ((w - q.width) // 2, 213 - q.height))
        A.save(canvas, "assets/map_world/spring/%s.png" % name)


def deck():
    """栈道横向左右端头：和已切的横直段 deck_h.png 同高。"""
    ps = A.pieces(A.keyed(ROOT / "art_work/art_audit_20261111/raw/aa_deck_r1_ends.png"))
    assert len(ps) == 2, len(ps)
    h = Image.open(ROOT / "assets/map_world/spring/deck_h.png").height
    for p, name in zip(ps, ("deck_h_left", "deck_h_right")):
        A.save(A.scale(p, h / p.height), "assets/map_world/spring/%s.png" % name)


def emote():
    ps = A.pieces(A.keyed(ROOT / "art_work/no_text_20261111/raw/nt_emote_sleep.png"))
    assert len(ps) == 1, len(ps)
    old = Image.open(ROOT / "assets/ui/emotes_sleep.png")
    q = A.scale(ps[0], min(old.width / ps[0].width, old.height / ps[0].height))
    canvas = Image.new("RGBA", old.size, (0, 0, 0, 0))
    canvas.alpha_composite(q, ((old.width - q.width) // 2, old.height - q.height))
    A.save(canvas, "assets/ui/emotes_sleep.png")


def edge_lines(piece):
    """屋檐左右两条边各拟合一条直线：只看屋顶那一段，探出去的零碎（檐角、花草）和缺口不算。"""
    m = mask(piece)
    h, w = m.shape
    ys = np.arange(h)
    left = m.argmax(1).astype(np.float64)
    right = (w - 1 - m[:, ::-1].argmax(1)).astype(np.float64)
    body = m.any(1) & (ys > h * 0.08) & (ys < h * 0.78)
    lines = []
    for xs in (left, right):
        keep = body.copy()
        for _ in range(4):
            f = np.polyfit(ys[keep], xs[keep], 1)
            res = xs - np.polyval(f, ys)
            keep = body & (np.abs(res) < 3.0 * (np.median(np.abs(res[keep])) + 0.5))
        lines.append(f)
    return lines


def straighten(piece, pad=24):
    """上窄下宽的长条按行横向拉成等宽：每一行以两条边线的中点为中心，把这一行边线间距缩放到整条的平均宽。
    用拟合出来的直线而不是每行实际的边，檐角、栏杆这些探出去的东西才不会被一行一行拉歪。
    返回 (图, 屋檐宽)；屋檐中线在图的左右正中。"""
    fl, fr = edge_lines(piece)
    a = np.asarray(piece).astype(np.float64)
    h, w = a.shape[:2]
    ys = np.arange(h)
    gap = np.polyval(fr, ys) - np.polyval(fl, ys)
    mid = (np.polyval(fr, ys) + np.polyval(fl, ys)) / 2.0
    body_w = float(gap[int(h * 0.08):int(h * 0.78)].mean())
    ow = int(np.ceil(body_w)) + 2 * pad
    sx = mid[:, None] + (np.arange(ow) - (ow - 1) / 2.0)[None, :] * (gap / body_w)[:, None]
    pm = a.copy()
    pm[..., :3] *= pm[..., 3:4] / 255.0  # 先乘透明度再插值，边上不带出品红或黑边
    x0 = np.floor(sx).astype(int)
    t = (sx - x0)[..., None]

    def take(ix):
        v = pm[ys[:, None], np.clip(ix, 0, w - 1)]
        v[(ix < 0) | (ix >= w)] = 0.0
        return v

    o = take(x0) * (1.0 - t) + take(x0 + 1) * t
    al = o[..., 3:4]
    rgb = np.where(al > 0.5, o[..., :3] * 255.0 / np.maximum(al, 0.5), 0.0)
    out = Image.fromarray(np.concatenate([rgb, al], -1).round().clip(0, 255).astype(np.uint8), "RGBA")
    return out, body_w


def corridor():
    """惊蛰宫西回廊、东回廊修好图第三版（11-12）：原图上窄下宽，先拉直再缩到占地宽（西 5 格、东 4 格）加两边各 16 像素屋檐。
    画的长宽比和占地差一点（原图是按画幅排的），高度不够盖住占地时竖向补足。
    换掉 assets/map_world/<季节>/later_惊蛰宫<西|东>回廊.png；脚底在画布底边、屋檐中线在画布左右正中，游戏里的摆法不用改。"""
    for key, name, cells, rows in (("w", "西回廊", 5, 19), ("e", "东回廊", 4, 18)):
        cut = []
        for suffix, seasons in SEASONS:
            ps = A.pieces(A.keyed(JG / ("jg_corridor_%s_%s.png" % (key, suffix))))
            assert len(ps) == 2, (key, suffix, len(ps))
            for piece, season in zip(ps, seasons):
                before = edge_lines(piece)
                img, body_w = straighten(piece)
                after = edge_lines(img)
                m = mask(img)
                rr, cc = np.nonzero(m.any(1))[0], np.nonzero(m.any(0))[0]
                img = img.crop((0, int(rr[0]), img.width, int(rr[-1]) + 1))
                half = max(img.width / 2.0 - cc[0], cc[-1] + 1 - img.width / 2.0)
                cut.append((season, img, half, body_w))
                print("   %s %s 拉直前两边斜率 %+.4f %+.4f，拉直后 %+.4f %+.4f" % (name, season, before[0][0], before[1][0], after[0][0], after[1][0]))
        canvas_w = cells * T + 2 * MARGIN
        body_to = canvas_w / max(2.0 * half / bw for _, _, half, bw in cut)  # 屋檐宽统一缩到这么多，最宽的那一季正好放进画布
        height = int(round(float(np.median([im.height * body_to / bw for _, im, _, bw in cut]))))
        height = max(height, rows * T + 48)  # 至少盖住占地再高出四分之三格（屋顶比占地后沿高）；东回廊原图偏短，竖向多拉一成
        for season, im, _, bw in cut:
            k = body_to / bw
            q = im.resize((int(round(im.width * k)), height), Image.LANCZOS)
            x = int(round((canvas_w - q.width) / 2.0))
            if x < 0:
                q = q.crop((-x, 0, -x + canvas_w, height))
                x = 0
            canvas = Image.new("RGBA", (canvas_w, height), (0, 0, 0, 0))
            canvas.alpha_composite(q, (x, 0))
            A.save(canvas, "assets/map_world/%s/later_惊蛰宫%s.png" % (season, name))
            print("   屋檐宽 %.0f 像素，横竖缩放差 %.1f%%" % (body_to, abs(height / (im.height * k) - 1.0) * 100))


def fit_into(piece, size, bottom=False):
    """等比缩进 size 画布（不放大以外不变形），左右居中；bottom 为真时脚底贴底（摆在地上的东西），否则上下居中。"""
    k = min(size[0] / piece.width, size[1] / piece.height)
    q = A.scale(piece, k)
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    y = size[1] - q.height if bottom else (size[1] - q.height) // 2
    canvas.alpha_composite(q, ((size[0] - q.width) // 2, y))
    return canvas


def items():
    """不写字的物品三件（11-12 主管出图）：宽永通宝（字换成四个浮雕云纹）、碑文拓片（拓的是甲虫和水波纹）、达摩不倒翁（肚子上换成金色圆点）。
    照 process_items.gd 的规格：背包图标 128×128、主体 112 见方居中；地图版、家具母版、村民室内摆件都按原画布尺寸出（登记表不用动），
    达摩是摆在地上的，脚底贴底。"""
    ps = A.pieces(A.keyed(ROOT / "art_work/no_text_20261111/raw/nt_items.png"))
    assert len(ps) == 3, len(ps)
    coin, rubbing, daruma = ps
    for piece, icon, others in (
            (coin, "assets/items/icon/relic_02_2_icon.png", ["assets/items/icon/relic_02_2_map.png"]),
            (rubbing, "assets/items/icon/relic_04_4_icon.png", ["assets/items/icon/relic_04_4_map.png"]),
            (daruma, "assets/items/furniture/furn_10_2_icon.png", ["assets/items/furniture/furn_10_2_map.png", "assets/items/furniture/furn_10_2_master.png", "assets/map_interior/f_daruma.png"])):
        canvas = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        canvas.alpha_composite(fit_into(piece, (112, 112)), (8, 8))
        A.save(canvas, icon)
        for path in others:
            size = Image.open(ROOT / path).size
            A.save(fit_into(piece, size, bottom=piece is daruma), path)


def kitchen():
    """烤箱、甜品台的物品图（2026-11-12）：不另画，直接从家里厨房装上的那两张新图缩，背包里和厨房里是同一件东西。
    照补画的 icon 类：背包图标 128×128（主体 112）、地图掉落物 44 宽；登记进 assets/items/index.json（sheet 记 ii_kitchen.png，按物品名找图）。"""
    import json
    index_path = ROOT / "assets/items/index.json"
    index = json.loads(index_path.read_text(encoding="utf-8"))
    index["files"] = [f for f in index["files"] if f.get("sheet") != "ii_kitchen.png"]
    for n, (name, src) in enumerate((("烤箱", "home_oven"), ("甜品台", "home_dessert")), 1):
        im = Image.open(ROOT / ("assets/map_interior/upgrade/%s.png" % src)).convert("RGBA")
        piece = im.crop(im.getchannel("A").getbbox())
        canvas = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        canvas.alpha_composite(fit_into(piece, (112, 112)), (8, 8))
        k = 44 / piece.width
        small = A.scale(piece, k)
        for use, out in (("icon", canvas), ("map", small)):
            rel = "icon/ii_kitchen_%d_%s.png" % (n, use)
            A.save(out, "assets/items/" + rel)
            index["files"].append({"category": "物品缺图批次", "file": rel, "item": name, "kind": "icon", "n": n,
                                   "sheet": "ii_kitchen.png", "size": list(out.size), "use": use})
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


def opening():
    """开局新图（2026-11-12，art_work/opening_20261112/）：
    种子袋 → assets/map_interior/upgrade/home_seed_bag.png（42 宽，脚底在下沿正中）；
    封口木板 → 缩到盖住矿口两根立柱之间（x 96～164、y 61～122），合成进现在的矿口图，出 old_mine_entrance_sealed.png（256×152）；
    旧牧棚 → 外框对齐现在的牧棚图（704×448，不透明外框 59,28～642,448），出 house_tiles_animal_shed_old.png。"""
    raw = ROOT / "art_work/opening_20261112/raw"
    bag = A.pieces(A.keyed(raw / "op_bag.png"))
    assert len(bag) == 1, len(bag)
    A.save(A.scale(bag[0], 42 / bag[0].width), "assets/map_interior/upgrade/home_seed_bag.png")

    planks = A.pieces(A.keyed(raw / "op_planks.png"))
    assert len(planks) == 1, len(planks)
    board = planks[0].resize((68, 61), Image.LANCZOS)
    mine = Image.open(ROOT / "assets/map_world/spring/old_mine_entrance.png").convert("RGBA")
    mine.alpha_composite(board, (96, 61))
    A.save(mine, "assets/map_world/spring/old_mine_entrance_sealed.png")

    shed = A.pieces(A.keyed(raw / "op_shed_old.png"), gap=30)
    assert len(shed) == 1, len(shed)
    now = Image.open(ROOT / "assets/map_farm/spring/house_tiles_animal_shed.png").convert("RGBA")
    x0, y0, x1, y1 = now.getchannel("A").getbbox()
    old = shed[0]
    print("旧牧棚 横向缩放 %.3f 竖向缩放 %.3f" % ((x1 - x0) / old.width, (y1 - y0) / old.height))
    canvas = Image.new("RGBA", now.size, (0, 0, 0, 0))
    canvas.alpha_composite(old.resize((x1 - x0, y1 - y0), Image.LANCZOS), (x0, y0))
    A.save(canvas, "assets/map_farm/spring/house_tiles_animal_shed_old.png")


GROUPS = {"jingzhe": jingzhe, "lantern": lantern, "bridge": bridge, "deck": deck, "emote": emote, "corridor": corridor, "items": items,
          "kitchen": kitchen, "opening": opening}

if __name__ == "__main__":
    for name in (sys.argv[1:] or list(GROUPS)):
        GROUPS[name]()

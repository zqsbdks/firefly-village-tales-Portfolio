# -*- coding: utf-8 -*-
"""美术检查补图批次（art_work/art_audit_20261111/raw/）切图（2026-11-11，美术会话）。
去品红底：离纯品红近的算背景；只在背景旁边一圈（EDGE 像素）按品红含量还原本色和透明度（不动内部，晶洞的紫水晶不受影响）。
切件：按不透明像素连成的块，小碎块并进最近的大块，按“先行后列”排序，顺序和 sheets.json 一致。
缩放：每件按游戏里的格子大小缩（每格 64 源像素），同一张图里配对的件（坏/修好、关/开）用同一个比例。
用法：uv run --offline --with pillow --with numpy python -X utf8 tools/art/audit/slice_audit_art.py [组名…]
组名：gate mine cave grassless fence deck bamboo wmap lawn（不写就全做）；草丛三季用 prepare_season_art.gd 的 row（见 README）。
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
RAW = ROOT / "art_work/art_audit_20261111/raw"
T = 64  # 每格源像素
EDGE = 3


def keyed(path):
    a = np.asarray(Image.open(path).convert("RGBA")).astype(np.float64)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = (r > 190) & (b > 190) & (g < 90) & (np.abs(r - b) < 60)
    # 背景旁边一圈
    near = bg.copy()
    for _ in range(EDGE):
        p = np.pad(near, 1)
        near = near | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    band = near & ~bg
    t = np.clip((np.minimum(r, b) - g - 8.0) / 255.0, 0.0, 0.95)
    t = np.where(band & (np.abs(r - b) < 80), t, 0.0)
    keep = 1.0 - t
    out = a.copy()
    out[..., 0] = np.clip((r - 255.0 * t) / keep, 0, 255)
    out[..., 1] = np.clip(g / keep, 0, 255)
    out[..., 2] = np.clip((b - 255.0 * t) / keep, 0, 255)
    out[..., 3] = np.where(bg, 0.0, a[..., 3] * keep)
    out[..., 3] = np.where(out[..., 3] < 12, 0.0, out[..., 3])
    return Image.fromarray(out.round().astype(np.uint8), "RGBA")


def pieces(im, min_area=1500, gap=6):
    """不透明块（先把相隔 gap 像素以内的连起来），小块并进最近的大块；按行（上到下）再按列（左到右）排。
    找块在缩小 4 倍的格子上做（快），每块再回原图取精确边框。"""
    al = np.asarray(im)[..., 3] > 20
    q = 4
    h, w = al.shape
    hh, ww = (h + q - 1) // q, (w + q - 1) // q
    pad = np.zeros((hh * q, ww * q), bool)
    pad[:h, :w] = al
    small = pad.reshape(hh, q, ww, q).any(axis=(1, 3))
    for _ in range(max(1, gap // q)):
        p = np.pad(small, 1)
        small = small | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    lab = np.zeros(small.shape, np.int32)
    n = 0
    for y0, x0 in zip(*np.nonzero(small)):
        if lab[y0, x0]:
            continue
        n += 1
        stack = [(y0, x0)]
        lab[y0, x0] = n
        while stack:
            y, x = stack.pop()
            for yy, xx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if 0 <= yy < hh and 0 <= xx < ww and small[yy, xx] and not lab[yy, xx]:
                    lab[yy, xx] = n
                    stack.append((yy, xx))
    full = np.repeat(np.repeat(lab, q, axis=0), q, axis=1)[:h, :w]
    boxes = []
    for k in range(1, n + 1):
        ys, xs = np.nonzero((full == k) & al)
        if len(xs) == 0:
            continue
        boxes.append([xs.min(), ys.min(), xs.max() + 1, ys.max() + 1, len(xs)])
    big = [b for b in boxes if b[4] >= min_area]
    for b in boxes:
        if b[4] >= min_area:
            continue
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
        tgt = min(big, key=lambda q2: abs((q2[0] + q2[2]) / 2 - cx) + abs((q2[1] + q2[3]) / 2 - cy))
        tgt[0], tgt[1], tgt[2], tgt[3] = min(tgt[0], b[0]), min(tgt[1], b[1]), max(tgt[2], b[2]), max(tgt[3], b[3])
    big.sort(key=lambda q2: q2[1])
    rows, cur = [], []
    for b in big:
        if cur and b[1] > max(q2[3] for q2 in cur) - 0.3 * (b[3] - b[1]):
            rows.append(cur)
            cur = []
        cur.append(b)
    if cur:
        rows.append(cur)
    out = []
    for r in rows:
        out += sorted(r, key=lambda q2: q2[0])
    return [im.crop(tuple(int(v) for v in b[:4])) for b in out]


def scale(im, k):
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


def save(im, rel):
    p = ROOT / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    im.save(p)
    print(rel, im.size)


def gate():
    log = pieces(keyed(RAW / "aa_gate_01_log.png"))
    assert len(log) == 1, len(log)
    save(scale(log[0], 10 * T / log[0].height), "assets/map_world/spring/gate_cedar_log.png")  # 倒木 10 格长
    rb = pieces(keyed(RAW / "aa_gate_02_rocks_bridge.png"))
    assert len(rb) == 3, len(rb)
    save(scale(rb[0], 6 * T / rb[0].width), "assets/map_world/spring/gate_crater_rocks.png")  # 落石 6 格宽
    # 断桥两张（rb[1]、rb[2]）画成了南北向的小桥，和地图上那座东西向木桥对不上，不入库；重画见 compose.py 的 aa_gate_r1
    door = pieces(keyed(RAW / "aa_gate_03_stone_door.png"))
    assert len(door) == 2, len(door)
    k = 3 * T / door[0].width  # 石门 3 格宽
    save(scale(door[0], k), "assets/map_world/spring/gate_stone_door.png")
    save(scale(door[1], k), "assets/map_world/spring/gate_stone_door_open.png")


def mine():
    ent = pieces(keyed(RAW / "aa_mine_01_entrance.png"))
    assert len(ent) == 1, len(ent)
    save(scale(ent[0], 4 * T / ent[0].width), "assets/map_world/spring/old_mine_entrance.png")  # 连两边石头约 4 格宽
    bl = pieces(keyed(RAW / "aa_mine_02_boat_lore.png"))
    assert len(bl) == 4, len(bl)
    k = 2 * T / bl[1].width  # 船 2 格长，坏的和修好的同一比例
    save(scale(bl[0], k), "assets/map_world/spring/old_boat_broken.png")
    save(scale(bl[1], k), "assets/map_world/spring/old_boat_fixed.png")
    save(scale(bl[2], 0.75 * T / bl[2].width), "assets/map_world/spring/lore_tin_box.png")   # 约 0.75 格宽
    save(scale(bl[3], 0.9 * T / bl[3].height), "assets/map_world/spring/lore_sign.png")      # 约 0.9 格高


def cave():
    for src, dst in (("aa_cave_01_trial_floor.png", "bg_trial.png"), ("aa_cave_02_old_mine_floor.png", "bg_old.png")):
        im = Image.open(RAW / src).convert("RGB")
        k = max(1280 / im.width, 720 / im.height)
        im = scale(im, k)
        x, y = (im.width - 1280) // 2, (im.height - 720) // 2
        save(im.crop((x, y, x + 1280, y + 720)), "assets/minigames/mine/" + dst)
    nodes = pieces(keyed(RAW / "aa_cave_03_nodes.png"))
    assert len(nodes) == 5, len(nodes)
    # 画面里每格 56×48（mine_view.gd 的 CELL），矿点按画出来的大小预先缩好（约 44 像素宽），游戏里一比一画
    for im, name, size in zip(nodes, ["carved", "stone", "bigstone", "geode", "ladder"], [1.0, 0.85, 1.15, 1.0, 1.0]):
        save(scale(im, 44 * size / im.width), "assets/minigames/mine/node_%s.png" % name)
    # 现成的矿点母版：煤石、化石石、琥珀石、宝石点（紫水晶），九曲旧矿的 6 种矿脉 ore1～6（铜、铁、银、金、钨、钛，同 Config.tool_ore 的顺序）
    for src, name in (("map_28_1", "coal"), ("map_28_2", "fossil"), ("map_28_3", "amber"), ("map_26_1", "gem"),
                      ("map_25_1", "ore1"), ("map_25_2", "ore2"), ("map_25_3", "ore3"), ("map_25_4", "ore4"), ("map_25_5", "ore5"), ("map_25_6", "ore6")):
        im = Image.open(ROOT / ("assets/items/node/%s_master.png" % src)).convert("RGBA")
        im = im.crop(im.getbbox())
        save(scale(im, 44 / im.width), "assets/minigames/mine/node_%s.png" % name)


def fence():
    f = pieces(keyed(RAW / "aa_fence_01_honden.png"))
    assert len(f) == 2, len(f)
    old = Image.open(ROOT / "assets/map_interior/upgrade/honden_fence.png")
    w, h = old.size  # 89×416，场景按这个画布摆，画布不变
    im = scale(f[0], (h - 2) / f[0].height)
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    canvas.alpha_composite(im, ((w - im.width) // 2, h - im.height))
    save(canvas, "assets/map_interior/upgrade/honden_fence.png")


def deck():
    kit = pieces(keyed(RAW / "aa_deck_01_kit.png"))
    assert len(kit) == 6, len(kit)
    k = 2 * T / kit[0].width  # 横直段 2 格宽
    names = ["deck_h", "deck_h_left_REDO", "deck_h_right_REDO", "deck_v", "deck_v_top", "deck_v_bottom"]
    for im, n in zip(kit, names):
        if n.endswith("_REDO"):
            continue  # 横向两个端头台阶画在了下边，要重画（aa_deck_r1）
        save(scale(im, k), "assets/map_world/spring/%s.png" % n)
    bp = pieces(keyed(RAW / "aa_deck_02_bridge_pier.png"))
    assert len(bp) == 2, len(bp)
    save(scale(bp[0], 3 * T / bp[0].width), "assets/map_world/spring/bridge_v.png")
    save(scale(bp[1], 4 * T / bp[1].width), "assets/map_world/spring/pier.png")


def bamboo():
    for src, season in (("aa_bamboo_01_spring.png", "spring"), ("aa_bamboo_02_winter.png", "winter")):
        ps = pieces(keyed(RAW / src))
        assert len(ps) == 4, (src, len(ps))
        k = 4 * T / ps[0].height  # 最高那丛 4 格高，四件同一比例
        for i, im in enumerate(ps):
            save(scale(im, k), "assets/map_world/%s/bamboo_%d.png" % (season, i + 1))


def wmap():
    im = Image.open(RAW / "aa_wmap_01_world.png").convert("RGB")
    save(scale(im, 1024 / im.width), "assets/ui/notebook/world_map.png")


def lawn():
    """冬天草地纹理：缩到 512+64，左右、上下各把多出的 64 像素交叉过渡到开头，再裁成 512（能无缝平铺）。"""
    im = Image.open(RAW / "aa_grass_0_winter_lawn.png").convert("RGB")
    n, b = 512, 64
    s = min(im.size)
    im = im.crop(((im.width - s) // 2, (im.height - s) // 2, (im.width + s) // 2, (im.height + s) // 2)).resize((n + b, n + b), Image.LANCZOS)
    a = np.asarray(im).astype(np.float64)
    ramp = np.linspace(0.0, 1.0, b)[None, :, None]
    a[:, :b] = a[:, :b] * ramp + a[:, n:n + b] * (1 - ramp)
    a = a[:, :n]
    ramp = np.linspace(0.0, 1.0, b)[:, None, None]
    a[:b] = a[:b] * ramp + a[n:n + b] * (1 - ramp)
    a = a[:n]
    save(Image.fromarray(a.round().astype(np.uint8), "RGB"), "assets/map_village_c/winter/ground_lawn.png")


GROUPS = {"gate": gate, "mine": mine, "cave": cave, "fence": fence, "deck": deck, "bamboo": bamboo, "wmap": wmap, "lawn": lawn}

if __name__ == "__main__":
    for name in (sys.argv[1:] or list(GROUPS)):
        GROUPS[name]()

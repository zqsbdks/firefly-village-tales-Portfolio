# 商店街全图（候选 A）· 拼地面。做法同 compose.py（大贴图按世界位置取 + 上层交界块），另加：
#   土路（tex_dirt）、林子下面的草压暗一档；分块（每次 8 行格）拼，免得整张 96×76 格一次占太多内存；
#   路口“草、土、石板挤一块”的格块按“草—石板”挑交界块（土当草），底层那一块土的部分也画成草。
# 出：assets/full/base.png、water_mask.png、overlay_map.png。
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/screen_trial/compose_full.py
import json, sys, hashlib
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
import tilelogic as TL  # noqa: E402
import compose as CP  # noqa: E402
import full_layout as FL  # noqa: E402

ASSETS = HERE / "assets"
OUT = ASSETS / "full"
T = 64
BAND = 8


def h32(*a):
    return int(hashlib.md5("|".join(map(str, a)).encode()).hexdigest()[:8], 16)


def tile_info(cls):
    """分两层（照星露谷：先铺草，再盖土路，最后盖石板），三种地形碰在一块也接得上（11-23 用户指出石阶顶上土路、参道、草挤在一起冒方块）：
    第一层 = 草（或水）对“路面”（土路和石板都算），第二层 = 石板对其余；第二层的交界块按这块里非石板的格多数是草还是土，挑“草—石板”或“土路—石板”。"""
    road = np.where(np.isin(cls, ["R", "P"]), "R", cls)
    info1, bad1 = TL.tile_grid(road, [("W", "G"), ("G", "R")])
    pmask = np.where(cls == "P", "P", "G")
    info2, bad2 = TL.tile_grid(pmask, [("G", "P")])
    if bad1 or bad2: print("分层后还有问题块", bad1[:5], bad2[:5])
    for (i, j), d in info2.items():
        if "pair" in d:
            other = [c for c in cls[j:j + 2, i:i + 2].ravel() if c != "P"]
            d["pair"] = ("R", "P") if other.count("R") > other.count("G") else ("G", "P")
    return info1, info2


def main():
    cls = FL.build_cls()
    H, W = cls.shape
    info1, info2 = tile_info(cls)
    grass = CP.load_tex("tex_grass.png", "G")
    plaza = CP.load_tex("tex_plaza.png", "P")
    dirt = np.asarray(Image.open(CP.RAW / "tex_dirt.png").convert("RGB"), np.float32)
    forest = ndimage.gaussian_filter(np.repeat(np.repeat(FL.forest_mask(FL.raw()).astype(np.float32), 4, 0), 4, 1), 6)   # 每格 4 份，模糊后放大
    OUT.mkdir(parents=True, exist_ok=True)
    # 每像素地形：第一层（草/水/路面）按显示块标准形状，再把第二层（石板）盖上去
    road = np.where(np.isin(cls, ["R", "P"]), "R", cls)
    lab = np.repeat(np.repeat(road, T, 0), T, 1)
    rng = np.random.default_rng(0)
    masks = {}

    def mask_of(d):
        key = (d["state"], d["family"])
        if key not in masks: masks[key] = TL.tile_mask(d["state"], d["family"], rng, T, amp_scale=0.0)[0]
        return masks[key]

    for (i, j), d in info1.items():
        y0, x0 = int((j + 0.5) * T), int((i + 0.5) * T)
        if "fill" in d:
            lab[y0:y0 + T, x0:x0 + T] = d["fill"]
            continue
        a, b = d["pair"]
        lab[y0:y0 + T, x0:x0 + T] = np.where(mask_of(d), b, a)
    pl = np.repeat(np.repeat(cls == "P", T, 0), T, 1)
    for (i, j), d in info2.items():
        y0, x0 = int((j + 0.5) * T), int((i + 0.5) * T)
        if "fill" in d:
            pl[y0:y0 + T, x0:x0 + T] = d["fill"] == "P"
            continue
        pl[y0:y0 + T, x0:x0 + T] = mask_of(d)
    lab = np.where(pl, "P", lab)
    del pl
    base = Image.new("RGBA", (W * T, H * T))
    for by in range(0, H, BAND):
        y0, y1 = by * T, min(H, by + BAND) * T
        YY, XX = np.mgrid[y0:y1, 0:W * T]
        L = lab[y0:y1]
        g = CP.sample_mirror(grass, XX, YY)
        fz = forest[(YY // 16).clip(0, forest.shape[0] - 1), (XX // 16).clip(0, forest.shape[1] - 1)][..., None]
        g = g * (1 - 0.45 * fz)                                     # 林子下面压暗
        px = np.where((L == "P")[..., None], CP.sample_mirror(plaza, XX, YY), np.where((L == "R")[..., None], CP.sample_mirror(dirt, XX, YY), g))
        al = np.where(L == "W", 0, 255)
        base.paste(Image.fromarray(np.dstack([px, al]).clip(0, 255).astype(np.uint8), "RGBA"), (0, y0))
    base.save(OUT / "base.png")
    Image.fromarray(np.where(lab == "W", 255, 0).astype(np.uint8)).save(OUT / "water_mask.png")
    del lab
    cat = json.load(open(ASSETS / "overlay.json", encoding="utf-8"))
    meta = json.load(open(ASSETS / "overlay_meta.json", encoding="utf-8"))
    sheet_of = {e["index"]: e["sheet"] for e in meta}
    atlas = np.asarray(Image.open(ASSETS / cat["atlas"]).convert("RGBA"))
    cols = cat["columns"]
    ov = Image.new("RGBA", (W * T, H * T))
    chosen, missing = {}, []
    nlayer = 0
    for layer, info in ((1, info1), (2, info2)):
        for (i, j), d in sorted(info.items(), key=lambda e: (e[0][1], e[0][0])):
            if "fill" in d: continue
            if layer == 1 and d["pair"] == ("G", "R") and "R" not in cls[j:j + 2, i:i + 2]: continue   # 只有石板没有土路的块，交界交给第二层
            pk = "".join(d["pair"])
            fam = cat["pairs"].get(pk, {}).get(str(d["state"]), {})
            lst = fam.get(d["pattern"]) or fam.get(d["family"]) or fam.get("pp") or fam.get("straight")
            if lst and any(sheet_of[k] not in ("gw1", "gw2") for k in lst):
                lst = [k for k in lst if sheet_of[k] not in ("gw1", "gw2")]
            if not lst:
                missing.append((i, j, pk, d["state"], d["pattern"]))
                continue
            avoid = {chosen.get((layer, i - 1, j)), chosen.get((layer, i, j - 1))}
            opts = [k for k in lst if k not in avoid] or lst
            k = opts[h32(layer, i, j) % len(opts)]
            chosen[(layer, i, j)] = k
            r, c = divmod(k, cols)
            ov.alpha_composite(Image.fromarray(atlas[r * T:(r + 1) * T, c * T:(c + 1) * T], "RGBA"), (int((i + 0.5) * T), int((j + 0.5) * T)))
            nlayer += 1
    ov.save(OUT / "overlay_map.png")
    print("全图", W, "×", H, "格；交界块", nlayer, "（两层）；缺块", missing[:12] or "无")


if __name__ == "__main__":
    main()

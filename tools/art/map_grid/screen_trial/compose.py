# 一屏试做（2026-11-23）· 拼地面：
#   底层：每个数据格的地形按“标准形状”（tilelogic，不带弯）分区，草地取大张草地贴图、石板取大张石板贴图（按世界位置取，超出就镜像），水透明；
#   上层：草—石板、草—水的交界块从网页画的样板切出（tiles.py 出的 overlay.png），按四个角的地形和拐角种类挑，同种的几块里按位置挑、不和左边上边重复。
#   两张大贴图先按样张里草地、石板的颜色校色（均值和明暗幅度对齐）。
# 出：assets/base.png（底层，水处透明）、assets/water_mask.png、assets/overlay_map.png（上层）。
# 用法：uv run --offline --with pillow --with numpy --with scipy python tools/art/map_grid/screen_trial/compose.py
import json, sys, hashlib
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
import tilelogic as TL  # noqa: E402
import layout as LY  # noqa: E402

ROOT = HERE.parents[3]
RAW = ROOT / "art_work/screen_trial_20261123/raw"
ASSETS = HERE / "assets"
SAMPLE = Path("F:/gg_api/验收证据/20261123_村中心效果图/一屏样张_01_广场.png")
T = 64
# 样张里纯草地、纯石板的取色框（像素）
SAMPLE_BOX = {"G": [(560, 990, 1000, 1024), (0, 600, 40, 760)],
              "P": [(880, 560, 1150, 740), (60, 450, 230, 700)]}


def h32(*a):
    return int(hashlib.md5("|".join(map(str, a)).encode()).hexdigest()[:8], 16)


def match_tex(tex, key):
    """只按中位数整体挪颜色（各通道同挪），不拉伸各通道的幅度，免得出色斑。"""
    s = np.asarray(Image.open(SAMPLE).convert("RGB"), np.float32)
    px = np.concatenate([s[y0:y1, x0:x1].reshape(-1, 3) for x0, y0, x1, y1 in SAMPLE_BOX[key]], 0)
    return np.clip(tex + (np.median(px, 0) - np.median(tex.reshape(-1, 3), 0)), 0, 255)


def load_tex(name, key):
    t = np.asarray(Image.open(RAW / name).convert("RGB"), np.float32)
    return match_tex(t, key)


def sample_mirror(tex, X, Y):
    h, w = tex.shape[:2]
    x = X % (2 * w)
    x = np.where(x >= w, 2 * w - 1 - x, x)
    y = Y % (2 * h)
    y = np.where(y >= h, 2 * h - 1 - y, y)
    return tex[y, x]


def main():
    v2 = "v2" in sys.argv[1:]                 # 第二块：同一套件拼另一块形状（layout.build_cls2）
    sfx = "2" if v2 else ""
    cls = LY.build_cls2() if v2 else LY.build_cls()
    H, W = cls.shape
    info, bad = TL.tile_grid(cls, LY.PAIRS)
    assert not bad, bad
    grass = load_tex("tex_grass.png", "G")
    plaza = load_tex("tex_plaza.png", "P")
    ASSETS.mkdir(parents=True, exist_ok=True)
    Image.fromarray(grass.astype(np.uint8)).save(ASSETS / "tex_grass_matched.png")
    Image.fromarray(plaza.astype(np.uint8)).save(ASSETS / "tex_plaza_matched.png")
    # 每个像素的地形：显示块 (i, j) 覆盖世界像素 [(i+0.5)T, (i+1.5)T)；最外半格按最近的数据格
    lab = np.repeat(np.repeat(cls, T, 0), T, 1)
    rng = np.random.default_rng(0)
    for (i, j), d in info.items():
        if "fill" in d: continue
        m, _ = TL.tile_mask(d["state"], d["family"], rng, T, amp_scale=0.0)
        a, b = d["pair"]
        y0, x0 = int((j + 0.5) * T), int((i + 0.5) * T)
        lab[y0:y0 + T, x0:x0 + T] = np.where(m, b, a)
    YY, XX = np.mgrid[0:H * T, 0:W * T]
    base = np.zeros((H * T, W * T, 4), np.float32)
    g = sample_mirror(grass, XX, YY)
    p = sample_mirror(plaza, XX, YY)
    base[..., :3] = np.where((lab == "P")[..., None], p, g)
    base[..., 3] = np.where(lab == "W", 0, 255)
    Image.fromarray(base.astype(np.uint8), "RGBA").save(ASSETS / f"base{sfx}.png")
    Image.fromarray(np.where(lab == "W", 255, 0).astype(np.uint8)).save(ASSETS / f"water_mask{sfx}.png")
    # 上层交界块
    cat = json.load(open(ASSETS / "overlay.json", encoding="utf-8"))
    atlas = np.asarray(Image.open(ASSETS / cat["atlas"]).convert("RGBA"))
    cols = cat["columns"]
    meta = json.load(open(ASSETS / "overlay_meta.json", encoding="utf-8"))
    sheet_of = {e["index"]: e["sheet"] for e in meta}
    THIN = {"gw1", "gw2"}                     # 细护岸只补加粗那两张缺的块
    ov = np.zeros((H * T, W * T, 4), np.uint8)
    chosen, missing = {}, []
    for (i, j), d in sorted(info.items(), key=lambda e: (e[0][1], e[0][0])):
        if "fill" in d: continue
        pk = "".join(d["pair"])
        fam = cat["pairs"].get(pk, {}).get(str(d["state"]), {})
        lst = fam.get(d["pattern"]) or fam.get(d["family"]) or fam.get("pp") or fam.get("straight")
        if lst and any(sheet_of[k] not in THIN for k in lst):
            lst = [k for k in lst if sheet_of[k] not in THIN]
        if not lst:
            missing.append((i, j, pk, d["state"], d["pattern"]))
            continue
        avoid = {chosen.get((i - 1, j)), chosen.get((i, j - 1))}
        opts = [k for k in lst if k not in avoid] or lst
        k = opts[h32(i, j) % len(opts)]
        chosen[(i, j)] = k
        r, c = divmod(k, cols)
        y0, x0 = int((j + 0.5) * T), int((i + 0.5) * T)
        ov[y0:y0 + T, x0:x0 + T] = atlas[r * T:(r + 1) * T, c * T:(c + 1) * T]
    Image.fromarray(ov, "RGBA").save(ASSETS / f"overlay_map{sfx}.png")
    print("地图", W, "×", H, "格；上层交界块", len(chosen), "块；缺块", missing or "无")


if __name__ == "__main__":
    main()

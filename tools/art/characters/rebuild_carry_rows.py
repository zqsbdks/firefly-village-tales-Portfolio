"""主角“双手举起走路”图（carry）朝下、朝上两行重画（2026-11-23，用户：站着和举东西时样子不一样）。

原 carry 朝下、朝上两行身体和走路图一样大，头却小了约三成，游戏里只好乘 sheet_scale 1.3 把头放回去，身体跟着变粗变大。
这里改成：头、脸、头发、腿逐帧用走路图（walk_*.png）同一行的原像素，6 帧取走路 8 帧里的第 0、1、3、4、5、7 帧（落脚帧仍是第 0、3 帧）；
躯干和举过头顶的双臂用一张 ChatGPT 照走路图第一帧画的“双手举过头顶”整身图（品红底，原图在仓库外），
缩到和走路图第一帧对齐后按颜色拆层：皮肤、描边进 body 层，上衣进 top 层（除以游戏里的上衣颜色还原成灰度）；
手臂只取走路图头轮廓外面的部分（压到头发的地方照旧被头发盖住）。躯干跟着每帧头的上下起伏一起动。
左、右两行不动。每帧最高点（手或头顶）重写进 anchors.json 的 "carry" 前 12 个。
改完跑 tools/art/characters/measure_sheet_scale.py 重算 sheet_scale、sheet_foot。

用法：uv run --offline --with pillow --with numpy --with scipy python -X utf8 tools/art/characters/rebuild_carry_rows.py \
  <主角目录名> <朝下整身图> <朝上整身图> [预览输出目录]
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[3]
CW, CH = 96, 128
LAYERS = ["body", "hair", "bottom", "top", "shoes"]  # 叠放顺序同 compose_hero.py / prop.gd
TINT = {"body": (255, 255, 255), "hair": (255, 255, 255), "top": (0xee, 0xe5, 0xcf), "bottom": (0x3e, 0x4f, 0x78), "shoes": (0x6a, 0x4a, 0x2f)}
WALK_OF = [0, 1, 3, 4, 5, 7]  # carry 第 f 帧用走路第几帧


def load(d: Path, sheet: str) -> dict:
    return {l: np.asarray(Image.open(d / f"{sheet}_{l}.png").convert("RGBA")).astype(np.float32) for l in LAYERS}


def cell(arr, col, row):
    return arr[row * CH:(row + 1) * CH, col * CW:(col + 1) * CW].copy()


def composite(layers: dict) -> np.ndarray:
    out = np.zeros((CH, CW, 4), np.float32)
    for l in LAYERS:
        im = layers[l]
        rgb = im[..., :3] * np.array(TINT[l], np.float32) / 255.0
        a = im[..., 3:4] / 255.0
        out[..., :3] = rgb * a + out[..., :3] * (1 - a)
        out[..., 3:4] = a + out[..., 3:4] * (1 - a)
    out[..., 3] *= 255
    return out


def bbox(mask):
    ys, xs = np.nonzero(mask)
    return (xs.min(), ys.min(), xs.max(), ys.max()) if len(xs) else None


def skin_of(arr):
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    return (r - b > 45) & (0.3 * r + 0.59 * g + 0.11 * b > 120) & (r > g)


def key_magenta(path: Path) -> Image.Image:
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mag = np.clip((np.minimum(r, b) - g) / 120.0, 0, 1)
    alpha = 1.0 - np.clip((mag - 0.35) / 0.4, 0, 1)
    spill = np.maximum(np.minimum(r, b) - g, 0) * mag
    rgb = np.dstack([r - spill, g, b - spill])
    im = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), alpha * 255]).astype(np.uint8), "RGBA")
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 60 else 0).getbbox())


def place(big: Image.Image, s: float, dx: int, dy: int) -> np.ndarray:
    """big 缩小 s 倍后左上角放在 (dx, dy)，返回 96×128 的 RGBA 数组。"""
    w, h = max(1, round(big.width * s)), max(1, round(big.height * s))
    sm = big.resize((w, h), Image.LANCZOS)
    canvas = Image.new("RGBA", (CW, CH))
    canvas.paste(sm, (dx, dy))
    return np.asarray(canvas).astype(np.float32)


def align(big: Image.Image, ref: np.ndarray, region: np.ndarray, feet_y: int, cx: float):
    """找缩放和位置：参考区（头和躯干，不含手臂）里两边不透明像素重合最多。"""
    ra = ref[..., 3] > 128
    bh = big.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox()
    best = None
    s0 = (feet_y - bbox(ra)[1] + 1) / (bh[3] - bh[1])  # 先按身高粗估（举起的手会让粗估偏小，下面放宽搜）
    for s in np.arange(s0 * 0.75, s0 * 1.3, s0 * 0.005):
        w, h = round(big.width * s), round(big.height * s)
        for ddy in range(-2, 3):
            dy0 = feet_y + 1 - round(bh[3] * s) + ddy
            for ddx in range(-3, 4):
                dx0 = round(cx - w / 2) + ddx
                p = place(big, s, dx0, dy0)[..., 3] > 128
                inter = np.sum(p & ra & region)
                uni = np.sum((p | ra) & region)
                iou = inter / max(uni, 1)
                if best is None or iou > best[0]:
                    best = (iou, s, dx0, dy0)
    return best


def main():
    hero = sys.argv[1]
    d = ROOT / "assets/characters" / hero
    shots = {0: Path(sys.argv[2]), 1: Path(sys.argv[3])}
    prev = Path(sys.argv[4]) if len(sys.argv) > 4 else None
    walk = load(d, "walk")
    carry = load(d, "carry")
    anchors_path = d / "anchors.json"
    anchors = json.loads(anchors_path.read_text(encoding="utf-8"))
    for row in (0, 1):
        wl = {w: {l: cell(walk[l], w, row) for l in LAYERS} for w in range(8)}
        r0 = wl[0]
        ref = composite(r0)
        top0 = bbox(r0["top"][..., 3] > 128)
        neck0, hem0 = top0[1], top0[3]
        hair0 = bbox(r0["hair"][..., 3] > 128)
        head_sil = (r0["hair"][..., 3] > 40) | ((r0["body"][..., 3] > 40) & (np.arange(CH)[:, None] < neck0 + 2))
        legs = (r0["bottom"][..., 3] > 128) | (r0["shoes"][..., 3] > 128)
        feet_y = bbox(legs | (r0["body"][..., 3] > 128))[3]
        # 对齐区：整格去掉手臂会在的地方（衣摆以上、头轮廓外扩 3 像素以外、上衣主体列以外），两边多出来的都扣分
        yy0 = np.arange(CH)[:, None] * np.ones((1, CW), int)
        xx0 = np.ones((CH, 1), int) * np.arange(CW)[None, :]
        torso_cols = (yy0 >= neck0) & (xx0 >= top0[0] + 3) & (xx0 <= top0[2] - 3)
        arm_zone = (yy0 <= hem0) & ~ndimage.binary_dilation(head_sil, iterations=3) & ~torso_cols
        region = ~arm_zone
        big = key_magenta(shots[row])
        iou, s, dx, dy = align(big, ref, region, feet_y, (top0[0] + top0[2]) / 2)
        P = place(big, s, dx, dy)
        print(f"{hero} 第{row}行 对齐 重合度 {iou:.3f} 缩放 {s:.4f} 位置 ({dx},{dy})")
        # 按颜色分：皮肤（红明显多于蓝、够亮）和深色描边进 body，其余（上衣的米色和阴影）进 top
        pa = P[..., 3] > 90
        r, g_, b = P[..., 0], P[..., 1], P[..., 2]
        lum = 0.3 * r + 0.59 * g_ + 0.11 * b
        skin = (r - b > 45) & (lum > 120) & (r > g_)
        dark = lum < 85
        cls = np.full((CH, CW), "", object)
        cls[pa] = "top"
        cls[pa & (skin | dark)] = "body"
        yy = np.arange(CH)[:, None] * np.ones((1, CW), int)
        # 手臂（2026-11-23 返工：原来只取头轮廓外面的部分，手臂贴着头往上那一段被头发层盖住，看着手和肩断开）：
        # 领口以上的皮肤连通块里、有一截伸到头轮廓外面（外扩 2 像素还有 8 个以上像素）的就是手臂，整块都要（包括压在头发上的那段），
        # 再带上贴着它的深色描边；画的时候把头发层这些地方挖掉，手臂就画在头发前面。脸那块整块在头轮廓里面，不会被认成手臂。
        above = pa & (yy < neck0 + 1)
        lab, n = ndimage.label(above & skin, structure=np.ones((3, 3)))
        out2 = ~ndimage.binary_dilation(head_sil, iterations=2)
        armskin = np.zeros((CH, CW), bool)
        for i in range(1, n + 1):
            comp_m = lab == i
            if np.sum(comp_m & out2) >= 8:
                armskin |= comp_m
        arm = armskin | (above & dark & ndimage.binary_dilation(armskin, iterations=2))
        # 袖子：领口以上、头轮廓外面的上衣色，凡是和躯干上衣连成一块的都要（返工前只取手臂旁 4 像素，肩上露了洞）
        labt, nt_ = ndimage.label(pa & (cls == "top"), structure=np.ones((3, 3)))
        bandtop = pa & (cls == "top") & (yy >= neck0) & (yy <= hem0)
        keep = np.isin(labt, np.unique(labt[bandtop]))
        sleeve = above & ~head_sil & keep & (labt > 0)
        band = pa & (yy >= neck0) & (yy <= hem0)
        new_body = np.zeros((CH, CW, 4), np.float32)
        new_top = np.zeros((CH, CW, 4), np.float32)
        bm = (band & (cls == "body")) | arm
        new_body[bm] = P[bm]
        tm = (band & (cls == "top")) | sleeve
        g = np.clip(np.mean(P[..., :3] * 255.0 / np.array(TINT["top"], np.float32), axis=2), 0, 255)
        new_top[tm, 0] = new_top[tm, 1] = new_top[tm, 2] = g[tm]
        new_top[tm, 3] = P[tm, 3]
        # 躯干里生成图画成头发色的地方（女主角朝上的马尾）：上衣留洞，露出走路图的头发层
        if prev:
            dbg = np.zeros((CH, CW, 4), np.uint8)
            colors = {"body": (230, 160, 120), "top": (240, 240, 200)}
            for k, c in colors.items():
                dbg[pa & (cls == k)] = c + (255,)
            dbg[arm] = (255, 0, 0, 255)  # 手臂（整块，含压在头发上的一段）
            dbg[sleeve] = (0, 0, 255, 255)
            Image.fromarray(dbg).resize((CW * 4, CH * 4), Image.NEAREST).save(prev / f"{hero}_第{row}行_分类.png")
        sb = bbox(wl[3]["hair"][..., 3] > 128)
        stand_cx = (sb[0] + sb[2]) / 2  # 走路站姿（第 3 帧）头的中线
        def torso_cx(mask):  # 衣摆往上 12 行里上衣的中线（不含举起的袖子）
            rows = mask[hem0 - 12:hem0 - 1]
            xs = np.nonzero(rows.any(axis=0))[0]
            return (xs.min() + xs.max()) / 2
        stand_tx = torso_cx(wl[3]["top"][..., 3] > 128)
        p_tx = torso_cx(new_top[..., 3] > 128)
        for f, w in enumerate(WALK_OF):
            L = {l: wl[w][l].copy() for l in LAYERS}
            hb = bbox(L["hair"][..., 3] > 128)
            ddy = hb[1] - hair0[1]
            topw = bbox(L["top"][..., 3] > 128)
            # 中线（2026-11-23 返工：头和身体歪）：每帧的头（头发层和身体层领口以上）、躯干、手臂都挪到走路站姿第 3 帧头的中线上，腿不动
            dxh = int(round(stand_cx - (hb[0] + hb[2]) / 2))
            if dxh:
                headpart = yy < topw[1]
                L["hair"] = np.roll(L["hair"], dxh, axis=1)
                moved = np.roll(np.where(headpart[..., None], L["body"], 0), dxh, axis=1)
                L["body"] = np.where(headpart[..., None], 0, L["body"]) + moved
            ddx = int(round(stand_tx - p_tx))  # 躯干（连手臂）按衣服中线对齐站姿的衣服中线；头另外对齐站姿的头
            legs_w = ndimage.binary_dilation((L["bottom"][..., 3] > 60) | (L["shoes"][..., 3] > 60), iterations=2)
            body_a = L["body"][..., 3] > 0
            br, bg_, bb_ = L["body"][..., 0], L["body"][..., 1], L["body"][..., 2]
            skin_w = (br - bb_ > 45) & (br > bg_) & (0.3 * br + 0.59 * bg_ + 0.11 * bb_ > 70)  # 衣摆以下的皮肤色只会是垂着的手
            clear = body_a & (yy >= topw[1]) & ((yy <= topw[3]) | ~legs_w | skin_w)  # 躯干带整段换掉；躯干以下只留腿
            L["body"][clear] = 0
            # 清完剩下的手的描边碎块（衣摆以下、不连着腿的小块）
            low = (L["body"][..., 3] > 0) & (yy > topw[3])
            pants = ndimage.binary_closing((L["bottom"][..., 3] > 60) | (L["shoes"][..., 3] > 60), iterations=3)
            lab2, n2 = ndimage.label(low, structure=np.ones((3, 3)))
            for i in range(1, n2 + 1):
                if np.sum(lab2 == i) < 15 and not np.any((lab2 == i) & pants):  # 裤缝描边在裤子里面，留着
                    L["body"][lab2 == i] = 0
            L["top"][:] = 0
            shift = lambda a: np.roll(np.roll(a, ddy, axis=0), ddx, axis=1)
            nb, nt = shift(new_body), shift(new_top)
            # 走路图这一帧有头发的地方（下巴边、马尾）让给头发：衣服、手臂和描边都不画（上衣层在头发层上面）
            am = np.roll(np.roll(arm, ddy, axis=0), ddx, axis=1)
            hm = (L["hair"][..., 3] > 128) & ~am
            nb[hm] = 0
            nt[hm] = 0
            L["hair"][am & (nb[..., 3] > 60)] = 0  # 手臂画在头发前面
            ma = nb[..., 3:4] / 255.0
            L["body"] = nb * (nb[..., 3:4] > 0) + L["body"] * (1 - ma) * (nb[..., 3:4] > 0) + L["body"] * (nb[..., 3:4] == 0)
            L["body"][..., 3] = np.maximum(L["body"][..., 3], nb[..., 3])
            L["top"] = nt
            # 衣摆接裤腰处的透明小洞（生成图衣摆和走路图裤腰差一两像素）：用正上方最近的上衣像素补，补不到用正下方的裤子像素
            union = np.zeros((CH, CW), bool)
            for l in LAYERS:
                union |= L[l][..., 3] > 100
            holes = ndimage.binary_closing(union, iterations=2) & ~union & (yy >= topw[1]) & (yy <= topw[3] + 4)
            for y, x in zip(*np.nonzero(holes)):
                for k in range(1, 7):
                    if y - k >= 0 and L["top"][y - k, x, 3] > 100:
                        L["top"][y, x] = L["top"][y - k, x]
                        break
                    if y + k < CH and L["bottom"][y + k, x, 3] > 100:
                        L["bottom"][y, x] = L["bottom"][y + k, x]
                        break
            for l in LAYERS:
                carry[l][row * CH:(row + 1) * CH, f * CW:(f + 1) * CW] = L[l]
            # 锚点（东西的底边，prop.gd overhead_center）：见下
            hs = am & (nb[..., 3] > 60) & skin_of(nb)
            ys, xs = np.nonzero(hs)
            cx = (bbox(L["hair"][..., 3] > 128)[0] + bbox(L["hair"][..., 3] > 128)[2]) / 2
            lt, rt = ys[xs < cx], ys[xs >= cx]
            lx, rx = xs[xs < cx], xs[xs >= cx]
            hand_y = (lt.min() + rt.min()) / 2
            # 2026-11-23 主管定：锚点（东西底边）在头发顶上方 6 源像素（放手尖时袋子压住脸），左右跟头的中线
            anchors["carry"][row * 6 + f] = [float(round(stand_cx)), float(bbox(L["hair"][..., 3] > 128)[1] - 6)]
    for l in LAYERS:
        Image.fromarray(np.clip(carry[l], 0, 255).astype(np.uint8), "RGBA").save(d / f"carry_{l}.png")
    anchors_path.write_text(json.dumps(anchors, ensure_ascii=False, indent=1), encoding="utf-8")
    print(hero, "carry 朝下、朝上两行已重画，锚点已更新")


main()

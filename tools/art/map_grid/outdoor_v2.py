# 通用户外地图第二版（v2）布局、摆件与规则登记辅助模块（2026-11-24 从商店街第二版抽离）。
# 每张户外图只需写自己的 <图编号>_v2.py（定义地形网格、摆件清单、出口与点位），调用本模块导出：
#   1. tools/art/map_grid/layouts/<图编号>.json      —— 地面、挡路、门、出口、地点、能砍树、补杂物区（供 build_graybox.gd）
#   2. tools/art/map_grid/<图编号>_v2_art.json       —— 逐件摆设、高台高低、屋顶放开格、地面配置（供 build_outdoor_v2.gd）
# 规则表登记脚本也可复用 register_decor_rules()，只需提供本图新增/删减的种类清单。
import copy
import json
import math
from collections import Counter
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
LAYOUTS = HERE / "layouts"
V2_ASSETS = "res://assets/map_shop_street/v2/"
SS_ASSETS = "res://assets/map_shop_street/spring/"
WORLD_ASSETS = "res://assets/map_world/spring/"
DECOR_RULES_PATH = ROOT / "config/decor_rules.json"


def load_rules():
    """读取背景规则表，返回 (kinds 字典, 按 art 路径索引的 {art: (kid, rule)})。"""
    doc = json.load(open(DECOR_RULES_PATH, encoding="utf-8"))
    kinds = doc["kinds"]
    by_art = {r.get("art"): (kid, r) for kid, r in kinds.items()}
    return kinds, by_art


def size_cells(rp):
    """按 64 源像素 = 1 格，返回贴图的 (宽格数, 高格数)。"""
    p = ROOT / rp.replace("res://", "")
    w, h = Image.open(p).size
    return w / 64.0, h / 64.0


def snapped(it, rp, by_art):
    """通用格子对齐（防止挡路按规则表算时，脚底没盖满整格导致空气墙）：
    - 长椅 x 对齐整数格线；
    - 菜畦、灌木的 x 按挡路宽（中间 76%）奇偶对齐格心或格线；
    - 树、林子树、菜畦、灌木的脚底 y 对齐整数格线（可用 snap=False 跳过特例）。
    """
    it = dict(it)
    if it.get("snap") is False:
        return it
    k = it.get("kind", "prop")
    node = by_art.get(rp, (None, {}))[1].get("node", "")
    if "长椅" in it.get("name", ""):
        it["x"] = float(round(it["x"]))
    if k == "crop" or node == "灌木":
        n = max(1, round(size_cells(rp)[0] * 0.76))
        it["x"] = float(math.floor(it["x"])) + 0.5 if n % 2 else float(round(it["x"]))
    if (k in ("tree", "forest", "crop") or node == "灌木") and it.get("name") != "神木":
        it["y"] = float(round(it["y"]))
    return it


def forest_cover(H, W, tree_items, res_path_fn, threshold=0.5):
    """按树图实际不透明像素计算每格遮盖率 >= threshold 的布尔掩码（同 tools/qa/air_walls.gd）。"""
    import numpy as np
    alpha = np.zeros((H * 64, W * 64), np.uint8)
    cache = {}
    for it in tree_items:
        rp = res_path_fn(it["file"])
        sc_ratio = float(it.get("scale", 0.25)) / 0.25
        ck = (rp, round(sc_ratio, 4))
        if ck not in cache:
            im = Image.open(ROOT / rp.replace("res://", "")).convert("RGBA")
            if abs(sc_ratio - 1.0) > 1e-3:
                im = im.resize((max(1, int(round(im.width * sc_ratio))), max(1, int(round(im.height * sc_ratio)))), Image.NEAREST)
            cache[ck] = np.asarray(im)[..., 3] > 128
        m = cache[ck]
        if it.get("flip_h"):
            m = m[:, ::-1]
        h, w = m.shape
        if "anchor" in it:
            ax, ay = float(it["anchor"][0]) * sc_ratio, float(it["anchor"][1]) * sc_ratio
            if it.get("flip_h"):
                ax = w - ax
            px, py = int(round(it["x"] * 64 - ax)), int(round(it["y"] * 64 - ay))
        else:
            px, py = int(round(it["x"] * 64 - w / 2)), int(round(it["y"] * 64 - h))
        xa, ya, xb, yb = max(0, px), max(0, py), min(W * 64, px + w), min(H * 64, py + h)
        if xb > xa and yb > ya:
            alpha[ya:yb, xa:xb] |= m[ya - py:yb - py, xa - px:xb - px]
    return alpha.reshape(H, 64, W, 64).mean((1, 3)) >= threshold


def house_bare_cells(g, rp, x, y, left, top, fw, fh, threshold=0.3):
    """房子占地里贴图实际盖不到 threshold 的格（如屋角斜出去），导出进 roof_open 放开能走。"""
    import numpy as np
    hm = np.asarray(Image.open(ROOT / rp.replace("res://", "")).convert("RGBA"))[..., 3] > 128
    ih, iw = hm.shape
    ox, oy = x * 64 - iw / 2, y * 64 - ih
    bare = []
    for cy in range(top, top + fh):
        for cx in range(left, left + fw):
            if g.g[cy][cx] in "xo":
                continue
            sub = hm[
                max(0, int(cy * 64 - oy)):max(0, int((cy + 1) * 64 - oy)),
                max(0, int(cx * 64 - ox)):max(0, int((cx + 1) * 64 - ox)),
            ]
            if sub.size == 0 or sub.mean() < threshold:
                bare.append([cx, cy])
    return bare


def compute_roof_open(g, roofs, bare=()):
    """合并房子露空角（bare）与每列房子格最上面两成（屋顶后面，放开可走）。"""
    roof_open = list(bare)
    seen = {(c[0], c[1]) for c in roof_open}
    for left, top, fw, fh in roofs:
        for cx in range(left, left + fw):
            col = [cy for cy in range(top, top + fh) if g.g[cy][cx] in "SPJK"]
            if len(col) >= 5:
                for cy in col[:max(1, int(len(col) * 0.2))]:
                    if (cx, cy) not in seen:
                        seen.add((cx, cy))
                        roof_open.append([cx, cy])
    return roof_open


def make_art_entry(it, rp, by_art):
    """把单件摆设转成 *_v2_art.json 里的一条记录。"""
    k = it.get("kind", "prop")
    kid, rule = by_art.get(rp, (None, {}))
    default_layer = "桥码头" if k == "flat" and "桥" in it.get("name", "") else rule.get("layer", "贴地" if k == "flat" else "摆设")
    layer = it.get("layer", default_layer)
    entry = dict(
        name=it["name"],
        file=rp,
        x=round(float(it["x"]), 3),
        y=round(float(it["y"]), 3),
        kind=k,
        layer=layer,
        node=it.get("node", rule.get("node", it["name"])),
        fade=it.get("fade", rule.get("occlude", "") == "前后·变淡"),
    )
    for opt in ("span", "vertical", "cap", "strip", "length_px", "start_px", "flip_h", "scale", "anchor", "item_id", "sway", "sea_rock", "shadow", "parts", "node_scale", "pos", "fill", "edge_dark", "edge_px", "lip", "tint", "block"):
        if opt in it:
            entry[opt] = it[opt]
    if kid is None and layer != "桥码头" and not it.get("item_id") and not it.get("strip") and "fill" not in it:
        print("规则表里没有", rp)
    return entry


def export_v2(
    g,
    GL,
    start,
    art_items,
    *,
    heights=None,
    houses=(),
    roof_open=(),
    market=None,
    groups=None,
    ground=None,
    fills=None,
    version="v2_20261124",
    default_area="field",
):
    """导出正式布局 JSON（layouts/<id>.json）和 v2 美术清单（<id>_v2_art.json）。"""
    codes = {}
    for c in {c for row in g.g for c in row}:
        name, color, ground_id, walk, place, fish, area, _ = GL.CATS[c]
        codes[c] = {
            "name": name,
            "color": color.lstrip("#"),
            "ground": ground_id,
            "walk": walk,
            "place": place,
            "fish": fish,
            "area": area or default_area,
            "till": False,
        }
    layout_data = {
        "id": g.id,
        "title": g.title,
        "size": [g.w, g.h],
        "farm": False,
        "start": list(start),
        "rows": ["".join(r) for r in g.g],
        "codes": codes,
        "doors": g.doors,
        "exits": g.exits,
        "spots": g.spots,
        "labels": g.labels,
        "dashed": [],
        "version": version,
    }
    if getattr(g, "wood", None):
        layout_data["wood"] = g.wood
    if getattr(g, "debris_zones", None):
        layout_data["debris_zones"] = g.debris_zones
    LAYOUTS.mkdir(parents=True, exist_ok=True)
    (LAYOUTS / f"{g.id}.json").write_text(json.dumps(layout_data, ensure_ascii=False, indent=1), encoding="utf-8")

    if heights is None:
        hrows = []
    elif hasattr(heights, "ndim"):
        hrows = ["".join(str(int(v)) for v in r) for r in heights]
    else:
        hrows = list(heights)

    art_doc = {
        "map_id": g.id,
        "items": art_items,
        "heights": hrows,
        "houses": list(houses),
        "roof_open": list(roof_open),
    }
    if market is not None:
        art_doc["market"] = market
    if groups:
        art_doc["groups"] = groups
    if ground:
        art_doc["ground"] = ground
    if fills:
        art_doc["fills"] = list(fills)
    (HERE / f"{g.id}_v2_art.json").write_text(
        json.dumps(art_doc, ensure_ascii=False, indent=0),
        encoding="utf-8",
    )

    print(f"[{g.id}] 格子", dict(Counter(c for r in g.g for c in r).most_common()))
    if g.doors:
        print(f"[{g.id}] 门", [(d["text"], d["at"]) for d in g.doors])
    print(f"[{g.id}] 出口", [(e["text"], e["at"], e["size"]) for e in g.exits])
    print(f"[{g.id}] 地点", g.spots)
    print(f"[{g.id}] 摆件", len(art_items), "高台行", len(hrows), "早市/分组", len(market or []) + sum(len(v.get("items", [])) for v in (groups or {}).values()))


def register_decor_rules(new_entries, unused_ids=(), cells_override=None, note_prefix="户外第二版", interact_migrator=None):
    """通用背景规则表登记：按模板种类复制条目、重算尺寸与四季、应用改动并清理没人用的旧种类。"""
    cells_override = cells_override or {}
    doc = json.load(open(DECOR_RULES_PATH, encoding="utf-8"))
    kinds = doc["kinds"]
    added = 0
    for nid, (tid, art, name, ch) in new_entries.items():
        if tid not in kinds:
            print("没有模板", tid)
            continue
        r = copy.deepcopy(kinds[tid])
        r["name"], r["art"] = name, art
        old = r.get("size") or [1, 1]
        w, h = Image.open(ROOT / art.replace("res://", "")).size
        r["size"] = [round(w / 64, 2), round(h / 64, 2)]
        b = r.get("block", {})
        if b.get("rule") == "trunk" and "block" not in ch:
            k = r["size"][0] / max(old[0], 0.1)
            b["left"], b["right"] = round(b["left"] * k, 1), round(b["right"] * k, 1)
        r["note"] = "%s（照 %s 那一行）" % (note_prefix, tid)
        r.update(ch)
        if "/spring/" not in art:
            r["seasons"] = []
        else:
            r["seasons"] = [
                s for s in ("spring", "summer", "autumn", "winter")
                if (ROOT / art.replace("res://", "").replace("/spring/", "/%s/" % s)).exists()
            ]
        if nid in cells_override:
            r["cells"] = cells_override[nid]
        kinds[nid] = r
        added += 1
    if interact_migrator is not None:
        interact_migrator(kinds)
    removed = 0
    for k in unused_ids:
        if kinds.pop(k, None) is not None:
            removed += 1
    DECOR_RULES_PATH.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"规则表更新：登记 {added} 种；删掉 {removed} 种；共 {len(kinds)} 种")

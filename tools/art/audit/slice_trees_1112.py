# -*- coding: utf-8 -*-
"""杉树、松树补画的切图（2026-11-12，美术会话；原图 art_work/trees_20261112/raw/tr_cedar.png、tr_pine.png，樟树主管定不画）。
- 杉树：一排 4 棵（春夏秋冬），同一个比例缩到最高那棵高 230（照用户看过的杉树 148×231）。
- 松树：第 1 行小苗、小树，第 2 行大树春夏秋冬，同一个比例缩到大树最宽 148（和别的物品树一样宽）。
- 存成和落叶树一样的四季文件 assets/items/tree_seasons/tree_<01|02>_seasons_<1～4>_map_<季节>.png；
  原来常绿树的 map_normal（= 夏）、map_snow（= 冬）照旧名覆盖，用旧名的地方不用改；松树另换 tree_stages 的 sapling、young。
- 写出 .test_runs/items_index_1110/part_trees_1112.json，用 tools/art/items_20261108/merge_index.py --patch 合进 assets/items/index.json。
之后跑 tools/art/map_grid/prepare_wild_trees.gd 出地图用的 wildtree_cedar、wildtree_pine 四季。
用法：uv run --offline --with pillow --with numpy python -X utf8 tools/art/audit/slice_trees_1112.py
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import slice_audit_art as A  # noqa: E402

ROOT = Path(A.ROOT)
RAW = ROOT / "art_work/trees_20261112/raw"
SEASONS = ["spring", "summer", "autumn", "winter"]


def runs(v, gap):
    idx = np.nonzero(v)[0]
    out = []
    for i in idx:
        if out and i - out[-1][1] <= gap:
            out[-1][1] = i
        else:
            out.append([i, i])
    return out


def row_pieces(im, n):
    a = np.asarray(im)[..., 3] > 30
    cs = [c for c in runs(a.any(0), 8) if a[:, c[0]:c[1] + 1].sum() > 400]
    while len(cs) > n:
        gaps = [cs[i + 1][0] - cs[i][1] for i in range(len(cs) - 1)]
        i = int(np.argmin(gaps)); cs[i:i + 2] = [[cs[i][0], cs[i + 1][1]]]
    assert len(cs) == n, (len(cs), n)
    out = []
    for x0, x1 in cs:
        p = im.crop((x0, 0, x1 + 1, im.height))
        out.append(p.crop(p.getchannel("A").getbbox()))
    return out


def rows_of(im, n):
    a = np.asarray(im)[..., 3] > 30
    rs = [r for r in runs(a.any(1), 12) if r[1] - r[0] > 20]
    assert len(rs) == n, rs
    return [im.crop((0, y0, im.width, y1 + 1)) for y0, y1 in rs]


def main():
    index = json.loads((ROOT / "assets/items/index.json").read_text(encoding="utf-8"))
    tmpl = {r["file"]: r for r in index["files"]}
    part = []

    def save(img, rel, item, kind, use, sheet):
        A.save(img, "assets/items/" + rel)
        base = dict(tmpl.get(rel) or next(r for r in index["files"] if r.get("kind") == kind and r.get("item") == item))
        base.update({"file": rel, "item": item, "kind": kind, "use": use, "sheet": sheet, "size": list(img.size)})
        part.append(base)

    cedar = row_pieces(A.keyed(RAW / "tr_cedar.png"), 4)
    k = 230 / max(p.height for p in cedar)
    cedar = [A.scale(p, k) for p in cedar]
    for i, (s, p) in enumerate(zip(SEASONS, cedar)):
        save(p, "tree_seasons/tree_01_seasons_%d_map_%s.png" % (i + 1, s), "杉树", "tree_seasons", "map_" + s, "tr_cedar.png")
    save(cedar[1], "tree_seasons/tree_01_seasons_1_map_normal.png", "杉树", "tree_seasons", "map_normal", "tr_cedar.png")
    save(cedar[3], "tree_seasons/tree_01_seasons_2_map_snow.png", "杉树", "tree_seasons", "map_snow", "tr_cedar.png")

    top, bottom = rows_of(A.keyed(RAW / "tr_pine.png"), 2)
    small = row_pieces(top, 2)
    big = row_pieces(bottom, 4)
    k = 148 / max(p.width for p in big)
    big = [A.scale(p, k) for p in big]
    small = [A.scale(p, k) for p in small]
    for i, (s, p) in enumerate(zip(SEASONS, big)):
        save(p, "tree_seasons/tree_02_seasons_%d_map_%s.png" % (i + 1, s), "松树", "tree_seasons", "map_" + s, "tr_pine.png")
    save(big[1], "tree_seasons/tree_02_seasons_1_map_normal.png", "松树", "tree_seasons", "map_normal", "tr_pine.png")
    save(big[3], "tree_seasons/tree_02_seasons_2_map_snow.png", "松树", "tree_seasons", "map_snow", "tr_pine.png")
    save(small[0], "tree_stages/tree_02_stages_2_map_sapling.png", "松树", "tree_stages", "map_sapling", "tr_pine.png")
    save(small[1], "tree_stages/tree_02_stages_3_map_young.png", "松树", "tree_stages", "map_young", "tr_pine.png")

    out = ROOT / ".test_runs/items_index_1110/part_trees_1112.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(part, ensure_ascii=False, indent=1), encoding="utf-8")
    for r in part:
        print(r["file"], r["size"])


if __name__ == "__main__":
    main()

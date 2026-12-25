# 房子动态细节切图（2026-11-16，用户：房子上的灯笼、布帘、猫、炉火都是静止的，要动起来；可动的物体要考虑日夜和四季，晚上要有灯光）。
# 通用组件：给房子图配“去掉可动部件的底图”和部件登记，跑这个脚本就能动，不用改代码。说明、格式、接新图步骤见 docs/art/房子动态细节_20261116.md。
#
# 输入：
#   assets/map_world/<季节>/house_<名>.png       整张房子图（四季对齐春天图）
#   assets/map_world/<季节>/parts_base/house_<名>.png（或 house_<名>_底.png）  去掉可动部件、露出墙面的底图（同尺寸同位置；可以没有）
#   assets/map_world/<季节>/closed/house_<名>.png（或 house_<名>_打烊.png）  打烊时的样子（门板、雨户、拉门合上；同尺寸同位置；某季没有就用春天的），打烊部件从它和整图的差异切
#   art_work/house_redo_20261116/anim_parts.json 房子重新设计那边的部件登记：{房子: [{part, kind, box [左,上,右,下], 覆盖的键……}]}，box 四季通用
#   tools/art/house_motion/anim_parts.json       这边补的：同房子同 part 名的条目把键合并进去（比如打烊部件的 slide、segments），新 part 名追加
#   tools/art/house_motion/motion_rules.json     每种部件的默认动法、四季、日夜
# 切法：有底图时，部件 = box 里整图和底图不一样的像素（各季从当季那两张切）；没底图时整个 box 切下来，叠在整张图上只小幅摆（幅度三成、不能收起）。
# 输出 assets/map_world/<季节>/motion/：
#   <房子>__<种类><序号>.png   切出来的层（四周留了透明边）
#   motion.json               {房子: {"base": 底图路径或空, "parts": [{name, part, type, kind, pos, pivot, ...}]}}；那一季不挂的部件不写
#
# 用法（项目根目录）：uv run --with opencv-python-headless --with numpy --with pillow python tools/art/house_motion/cut_parts.py [检查图目录]
# 检查图目录里每栋每季一张 <季节>_<房子>_框.png（部件涂绿、挂点红点、烟口蓝点）。
import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ART = HERE.parents[2] / "assets" / "map_world"
SEASONS = ["spring", "summer", "autumn", "winter"]
RULES = {k: v for k, v in json.loads((HERE / "motion_rules.json").read_text(encoding="utf-8")).items() if not k.startswith("_")}
# 原样交给运行时的键
PASS_KEYS = ("rain", "light", "speed", "foot", "range", "room", "open", "slide", "from", "segments", "door", "time", "gap", "gap_until", "doors")
REGISTRIES = [HERE.parents[2] / "art_work" / "house_redo_20261116" / "anim_parts.json", HERE / "anim_parts.json"]


def first(*paths):
    for q in paths:
        if q.exists():
            return q
    return None
# 没底图时幅度打几折（部件叠在原图上，摆大了会露出原图上那一件）
NO_BASE_AMP = 0.3


def merged(p: dict, season: str) -> dict:
    """规则表默认 ← 规则表 by_season 当季 ← 部件自己的键 ← 部件 by_season 当季。"""
    r = {**RULES[p["kind"]], **RULES[p["kind"]].get("by_season", {}).get(season, {})}
    r.update({k: v for k, v in p.items() if k != "by_season"})
    r.update(p.get("by_season", {}).get(season, {}))
    return r


def hidden_in(r: dict, season: str) -> bool:
    ss = r.get("seasons", {})
    if isinstance(ss, list):
        return season not in ss
    return str(ss.get(season, "")) == "hide"


def cut(season: str, house: str, parts: list, check_dir: Path | None) -> dict:
    full = np.array(Image.open(ART / season / (house + ".png")).convert("RGBA"))
    base_path = first(ART / season / "parts_base" / (house + ".png"), ART / season / (house + "_底.png"))
    base = np.array(Image.open(base_path).convert("RGBA")) if base_path is not None else None
    if base is not None and base.shape != full.shape:
        raise SystemExit("%s：底图尺寸 %s 和整图 %s 不一样" % (base_path, base.shape[:2], full.shape[:2]))
    h, w = full.shape[:2]
    out_dir = ART / season / "motion"
    out_dir.mkdir(parents=True, exist_ok=True)
    stale = {f.name for f in out_dir.glob(house + "__*.png")}   # 这次没再切出来的旧层最后删掉（连 .import）
    meta = []
    overlay = full.copy()
    count = {}
    for p in parts:
        kind = p["kind"]
        count[kind] = count.get(kind, 0) + 1
        name = "%s%d" % (kind, count[kind])
        r = merged(p, season)
        mode = r["mode"]
        if hidden_in(r, season):
            continue
        dn = r.get("daynight")
        shop_hours = False
        if not isinstance(dn, dict):   # 那边写成说明文字的，按意思转成配置
            r.pop("daynight", None)
            t = "" if dn is None else str(dn)
            if mode == "fire" and "不切图" in t:
                continue   # “只做发光范围，不切图”
            if "不摇" in t or "只亮" in t:
                r["amp_deg"], r["amp_px"], r["lift"] = 0.0, 0.0, 0.0
            if "不收" in t or "日夜都挂" in t:
                r.pop("rain", None)   # 规则表默认的时段已随 daynight 去掉
            if "打烊收" in t:
                shop_hours = True   # 跟这家店的营业时间收放（运行时按店铺屋子的开门规则）
        entry = {"name": name, "part": p.get("part", name), "type": kind, "kind": mode, **{k: r[k] for k in PASS_KEYS if k in r}}
        if shop_hours:
            entry["shop_hours"] = True
        if isinstance(entry.get("open"), (int, float)):   # 那边写的是分钟 open/close；有 room 就按店铺规则（带休息日、节日），没有才用这两个数
            o, c = entry.pop("open"), r.get("close")
            if "room" not in entry and isinstance(c, (int, float)):
                entry["open"] = [o / 60.0, c / 60.0]
        if "daynight" in r and "show" in r["daynight"]:
            entry["hours"] = r["daynight"]["show"]
        if "light" in r:
            ls = r["light"].get("seasons")
            if ls and season not in ls:
                del entry["light"]
        if mode == "smoke":
            entry["point"] = p["point"]
            meta.append(entry)
            cv2.circle(overlay, tuple(int(v) for v in p["point"]), 5, (0, 0, 255, 255), -1)
            continue
        x0, y0, x1, y1 = [int(v) for v in p["box"]]
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, w), min(y1, h)
        if mode == "fire":
            cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
            rad = max(x1 - x0, y1 - y0) / 2.0
            entry.update(center=[cx, cy], radius=round(rad, 1), mouth=[cx, int(cy - rad * 0.5)], box=[x0, y0, x1, y1])
            meta.append(entry)
            overlay[y0:y1, x0:x1] = (overlay[y0:y1, x0:x1] * 0.5 + np.array([255, 160, 0, 255]) * 0.5).astype(np.uint8)
            continue
        if mode == "cat":
            if base is None:
                continue   # 图上画死的猫抹不掉，就不放会动的猫
            entry["foot"] = r.get("foot", [(x0 + x1) // 2, y1 - 1])
            entry["range"] = r.get("range", [entry["foot"][0] - 32, entry["foot"][0] + 32])
            meta.append(entry)
            continue
        if mode == "closed":
            cp = first(*[ART / ss / sub for ss in (season, "spring") for sub in ("closed/%s.png" % house, "%s_打烊.png" % house)])
            if cp is None:
                continue
            shut = np.array(Image.open(cp).convert("RGBA"))
            if shut.shape != full.shape:
                raise SystemExit("%s：打烊图尺寸和整图不一样" % cp)
            m = np.zeros((h, w), np.uint8)
            m[y0:y1, x0:x1] = (np.abs(full.astype(int) - shut.astype(int)).max(-1) > 10)[y0:y1, x0:x1]
            m[shut[..., 3] == 0] = 0
            ys, xs = np.nonzero(m)
            if len(xs) == 0:
                continue
            bx0, by0, bx1, by1 = int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1
            layer = shut[by0:by1, bx0:bx1].copy()
            layer[m[by0:by1, bx0:bx1] == 0] = 0
            if "doors" in r:   # 整块替换的打烊图：只有门这一块分扇滑，框里其余部分关门开始时淡入（存成两张）
                dx0, dy0, dx1, dy1 = [int(v) for v in r["doors"]]
                dx0, dy0, dx1, dy1 = max(dx0, bx0), max(dy0, by0), min(dx1, bx1), min(dy1, by1)
                Image.fromarray(layer[dy0 - by0:dy1 - by0, dx0 - bx0:dx1 - bx0].copy()).save(out_dir / ("%s__%s门.png" % (house, name)))
                layer[dy0 - by0:dy1 - by0, dx0 - bx0:dx1 - bx0] = 0
                entry["doors_pos"] = [dx0 - bx0, dy0 - by0]
            elif (out_dir / ("%s__%s门.png" % (house, name))).exists():
                (out_dir / ("%s__%s门.png" % (house, name))).unlink()
            Image.fromarray(layer).save(out_dir / ("%s__%s.png" % (house, name)))
            entry.update(pos=[bx0, by0], pivot=[0, 0], box=[x0, y0, x1, y1])
            meta.append(entry)
            overlay[m > 0] = (overlay[m > 0] * 0.4 + np.array([0, 120, 255, 255]) * 0.6).astype(np.uint8)
            continue
        # 摆、布、水：切层
        m = np.zeros((h, w), np.uint8)
        if base is not None:
            d = np.abs(full.astype(int) - base.astype(int)).max(-1) > 10
            m[y0:y1, x0:x1] = d[y0:y1, x0:x1]
            m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
            m[:y0], m[y1:], m[:, :x0], m[:, x1:] = 0, 0, 0, 0
        else:
            m[y0:y1, x0:x1] = 1
        m[full[..., 3] == 0] = 0
        ys, xs = np.nonzero(m)
        if len(xs) == 0:
            continue   # 这一季这里和底图一样（没画这件）
        bx0, by0, bx1, by1 = int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1
        pad = int(r.get("pad", 20))
        layer = np.zeros((by1 - by0 + 2 * pad, bx1 - bx0 + 2 * pad, 4), np.uint8)
        sub = full[by0:by1, bx0:bx1].copy()
        sub[m[by0:by1, bx0:bx1] == 0] = 0
        layer[pad:pad + by1 - by0, pad:pad + bx1 - bx0] = sub
        Image.fromarray(layer).save(out_dir / ("%s__%s.png" % (house, name)))
        if mode == "water":
            pivot = [(bx0 + bx1) / 2.0, (by0 + by1) / 2.0]
        else:   # 摆：挂点在最上面一行的中点；布：最上面一行钉住
            top = np.nonzero(m[by0])[0]
            pivot = [float(top.mean()), float(by0)]
        pivot = r.get("pivot", pivot)
        k = 1.0 if base is not None else NO_BASE_AMP
        amp_deg = 0.0 if (mode == "swing" and "窗" in str(p.get("part", ""))) else float(r.get("amp_deg", 10.0))
        entry.update(pos=[bx0 - pad, by0 - pad], pivot=[round(pivot[0] - bx0 + pad, 1), round(pivot[1] - by0 + pad, 1)], pad=pad,
                     box=[x0, y0, x1, y1], fixed=base is None)
        if mode == "swing":
            entry["amp"] = round(float(np.radians(amp_deg)) * k, 4)
        else:
            entry.update(amp=float(r.get("amp_px", 12.0)) * k, lift=float(r.get("lift", 0.0)) * k)
        meta.append(entry)
        overlay[m > 0] = (overlay[m > 0] * 0.4 + np.array([0, 255, 0, 255]) * 0.6).astype(np.uint8)
        cv2.circle(overlay, (int(pivot[0]), int(pivot[1])), 3, (255, 0, 0, 255), -1)
    for name in stale - {"%s__%s.png" % (house, e["name"]) for e in meta} - {"%s__%s门.png" % (house, e["name"]) for e in meta if "doors_pos" in e}:
        for f in (out_dir / name, out_dir / (name + ".import")):
            if f.exists():
                f.unlink()
    if check_dir is not None:
        Image.fromarray(overlay).save(check_dir / ("%s_%s_框.png" % (season, house)))
    rel = "res://" + base_path.relative_to(ART.parents[1]).as_posix() if base_path is not None else ""
    return {"base": rel, "parts": meta}


def main() -> None:
    check_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    if check_dir is not None:
        check_dir.mkdir(parents=True, exist_ok=True)
    reg = {}
    for path in REGISTRIES:
        if not path.exists():
            continue
        for k, v in json.loads(path.read_text(encoding="utf-8")).items():
            if not isinstance(v, list):
                continue
            parts = reg.setdefault(k if k.startswith("house_") else "house_" + k, [])
            for q in v:
                same = [x for x in parts if x.get("part") == q.get("part")]
                if same:
                    same[0].update(q)
                elif "kind" in q:
                    parts.append(dict(q))
    for season in SEASONS:
        meta = {}
        for house, parts in sorted(reg.items()):
            if (ART / season / (house + ".png")).exists():
                meta[house] = cut(season, house, parts, check_dir)
        (ART / season / "motion").mkdir(parents=True, exist_ok=True)
        (ART / season / "motion" / "motion.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
        print(season, {h: len(v["parts"]) for h, v in meta.items()})


if __name__ == "__main__":
    main()

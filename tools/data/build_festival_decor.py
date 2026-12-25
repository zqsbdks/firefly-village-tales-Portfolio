"""节日会场布置导出（2026-11-11 主管定排进出图）：读各场分布 tools/data/festival_layouts/<节日>.py 的 decor
和图种表 tools/data/festival_decor_kinds.py，算出每件布置用哪种图、画在哪、占哪几格，写 config/festival_decor.json。
游戏（runtime/festival_decor.gd）节日当天按这份在会场画布置；图在 config/festival_decor_art.json 登记（切图脚本写），没图的不画。

用法：python -X utf8 tools/data/build_festival_decor.py [--check]
  --check 只核对现有文件是不是最新的，不是就退出码 1。分布里有没对上图种的布置名字也退出码 1。
坐标单位是格（16 世界单位）：at 是这件的脚底正中（图的下沿中点），rect 是它占的格 [x, y, 宽, 深]。
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LAYOUT_DIR = ROOT / "tools" / "data" / "festival_layouts"
OUT = ROOT / "config" / "festival_decor.json"
sys.path.insert(0, str(ROOT / "tools" / "data"))
import festival_decor_kinds as K  # noqa: E402


def layout_maps(path):
    ns = {}
    exec(path.read_text(encoding="utf-8"), ns)
    groups = [ns["MAPS"]] if "MAPS" in ns else [ph["maps"] for ph in ns.get("PHASES", [])]
    return ns["FESTIVAL"], groups


def place_of(short, name, area):
    return K.PLACE.get((short, name, area), K.PLACE.get((short, name)))


def pieces(kind, mode, x, y, w, h):
    """这件布置摆成几件图：[(图种, 脚底正中 x, y, 占地 x, y, 宽, 深)]。"""
    kw, kd = K.KINDS[kind]["size"]
    out = []
    if mode == "tile":
        gap = K.KINDS[kind].get("gap", kd)
        cols = max(1, w // kw) if w >= h or kw <= w else 1
        x0 = x + (w - cols * kw) / 2.0
        r = 0
        while r + kd <= max(h, kd):
            for c in range(cols):
                left = x0 + c * kw
                out.append((kind, left + kw / 2.0, y + r + kd, left, y + r, kw, kd))
            r += gap
        return out
    if mode == "ends":
        if w >= h:
            for left in (x, x + w - kw):
                out.append((kind, left + kw / 2.0, y + h, left, y + h - kd, kw, kd))
        else:
            for top in (y, y + h - kd):
                out.append((kind, x + w / 2.0, top + kd, x + (w - kw) / 2.0, top, kw, kd))
        return out
    left = x + (w - kw) / 2.0
    return [(kind, x + w / 2.0, y + h, left, y + h - kd, kw, kd)]


def build():
    festivals, missing = {}, []
    for path in sorted(LAYOUT_DIR.glob("*.py")):
        if path.name == "render_sketches.py":
            continue
        fid, groups = layout_maps(path)
        short = path.stem
        seen = {}
        rows = []
        for maps in groups:
            for area, info in maps.items():
                if area in K.SKIP_MAPS:
                    continue
                for x, y, w, h, name, _color in info.get("decor", []):
                    spec = place_of(short, name, area)
                    if spec is None:
                        missing.append("%s / %s / %s" % (short, area, name))
                        continue
                    kind, mode = spec
                    if kind is None:
                        continue
                    if mode == "cycle":
                        k = seen.get((short, name), 0)
                        seen[(short, name)] = k + 1
                        kind = K.CYCLE[kind][k % len(K.CYCLE[kind])]
                        mode = "one"
                    for kd, ax, ay, rx, ry, rw, rh in pieces(kind, mode, x, y, w, h):
                        rows.append({"map": area, "name": name, "kind": kd, "at": [ax, ay], "rect": [rx, ry, rw, rh]})
        if rows:
            festivals[fid] = rows
    kinds = {k: {"name": v["name"], "size": list(v["size"]), "tall": v["tall"], "ground": v["ground"], "blocks": v["blocks"]}
             for k, v in K.KINDS.items()}
    used = {r["kind"] for rows in festivals.values() for r in rows}
    unused = sorted(set(K.KINDS) - used)
    doc = {"version": 1, "status": "开发定·暂定（2026-11-11 主管定排进出图，样子原件没定）",
           "source": "tools/data/festival_decor_kinds.py + tools/data/festival_layouts/*.py（build_festival_decor.py 生成，别手改）",
           "skip_maps": sorted(K.SKIP_MAPS), "kinds": kinds, "festivals": festivals}
    return doc, missing, unused


def main():
    doc, missing, unused = build()
    if missing:
        print("分布里这些布置没对上图种（在 festival_decor_kinds.py 的 PLACE 补上）：")
        for m in missing:
            print("  " + m)
    if unused:
        print("这些图种没有布置用到：" + "、".join(unused))
    text = json.dumps(doc, ensure_ascii=False, indent=1) + "\n"
    if "--check" in sys.argv:
        current = OUT.read_text(encoding="utf-8") if OUT.exists() else ""
        if current != text or missing:
            print("config/festival_decor.json 不是最新的（重跑 python -X utf8 tools/data/build_festival_decor.py）" if current != text else "")
            sys.exit(1)
        print("config/festival_decor.json 是最新的")
        return
    if missing:
        sys.exit(1)
    OUT.write_text(text, encoding="utf-8", newline="\n")
    total = sum(len(r) for r in doc["festivals"].values())
    print("写了 %s：%d 场节日、%d 件（%d 种图）" % (OUT.relative_to(ROOT), len(doc["festivals"]), total, len(doc["kinds"])))


if __name__ == "__main__":
    main()

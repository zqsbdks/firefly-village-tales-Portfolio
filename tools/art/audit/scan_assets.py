# 美术素材技术扫描（2026-11-11 美术会话全面检查用）。
# 用法：uv run --offline --with pillow --with numpy python -X utf8 tools/art/audit/scan_assets.py [输出目录]
# 扫 assets/ 下全部 PNG，查：品红残留、边缘紫边、全不透明的独立物件（可能是假透明或没去底）、
# 内容贴到画布边（切图切掉了）、整张透明、两倍放大凑数、只有全透明/全不透明两档（锯齿边）。
# 只读不改；结果写 <输出目录>/scan.json 和 scan_summary.md。
import json, os, sys, collections
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "reports", "art_audit_20261111")
# 本来就铺满、不透明的：地面纹理、墙纸地板、背景、立绘底、界面底图、开场插画。
OPAQUE_OK = ("ground_", "/interior/", "/opening/", "/venues/", "/fishing/", "/investigate/", "/ui/", "texture", "_tile", "floor_", "wall_",
             "/backdrop", "/weather/", "/samples/", "lawn", "dirt", "paving", "water", "/festival/", "title", "bg_", "_bg", "/scenes/")


def classify(rel: str) -> str:
    return "/".join(rel.split("/")[:3])


def scan(path: str, rel: str) -> dict:
    im = Image.open(path)
    w, h = im.size
    info = {"file": rel, "size": [w, h], "mode": im.mode, "flags": []}
    im = im.convert("RGBA")
    a = np.asarray(im, dtype=np.int16)
    rgb, al = a[..., :3], a[..., 3]
    vis = al > 16
    nvis = int(vis.sum())
    info["visible"] = round(nvis / (w * h), 4)
    if nvis == 0:
        info["flags"].append("全透明")
        return info
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    # 纯品红及接近品红：去底没去干净
    magenta = vis & (r > 170) & (b > 170) & (g < 110) & (np.abs(r - b) < 70)
    nm = int(magenta.sum())
    info["magenta_px"] = nm
    if nm >= 20 and nm / nvis > 0.002:
        info["flags"].append("品红残留")
    # 边缘：可见像素且四邻有透明
    tr = ~vis
    pad = np.pad(tr, 1, constant_values=True)
    near_tr = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]
    edge = vis & near_tr
    ne = int(edge.sum())
    if ne > 0:
        purple = edge & (r - g > 35) & (b - g > 35)
        pf = float(purple.sum()) / ne
        info["edge_purple"] = round(pf, 3)
        # 本体很少紫色、边上却一圈紫：典型紫边
        inner = vis & ~near_tr
        ni = max(1, int(inner.sum()))
        inner_purple = float((inner & (r - g > 35) & (b - g > 35)).sum()) / ni
        info["inner_purple"] = round(inner_purple, 3)
        if pf > 0.12 and pf > inner_purple * 3 + 0.05:
            info["flags"].append("紫边")
        semi = vis & (al < 240)
        info["semi_ratio"] = round(float(semi.sum()) / ne, 3)
        if ne > 200 and float(((al > 0) & (al < 255)).sum()) == 0:
            info["flags"].append("无抗锯齿边")
    opaque_all = bool((al == 255).all())
    if opaque_all and not any(k in rel for k in OPAQUE_OK):
        corners = [rgb[0, 0], rgb[0, -1], rgb[-1, 0], rgb[-1, -1]]
        cs = [tuple(int(v) for v in c) for c in corners]
        info["corners"] = cs
        if any(c[0] > 200 and c[2] > 200 and c[1] < 90 for c in cs):
            info["flags"].append("品红底没去")
        elif all(abs(c[0] - c[1]) < 12 and abs(c[1] - c[2]) < 12 and c[0] > 170 for c in cs):
            info["flags"].append("疑似假透明或浅底")
        else:
            info["flags"].append("全不透明")
    # 内容贴边（切图切掉一截）：四边有较多可见像素，且不是铺满的图
    if not opaque_all and info["visible"] < 0.9:
        border = {"上": vis[0, :], "下": vis[-1, :], "左": vis[:, 0], "右": vis[:, -1]}
        touch = [k for k, v in border.items() if v.sum() >= max(3, 0.06 * v.size)]
        if touch:
            info["touch"] = touch
            info["flags"].append("贴边")
    # 两倍放大：偶数宽高，2×2 块内像素几乎全相同
    if w >= 64 and h >= 64 and w % 2 == 0 and h % 2 == 0:
        q = a[: h // 2 * 2, : w // 2 * 2]
        same = (q[0::2, 0::2] == q[1::2, 0::2]).all(-1) & (q[0::2, 0::2] == q[0::2, 1::2]).all(-1) & (q[0::2, 0::2] == q[1::2, 1::2]).all(-1)
        vv = vis[0::2, 0::2][: same.shape[0], : same.shape[1]]
        if vv.sum() > 200 and float(same[vv].mean()) > 0.9:
            info["flags"].append("两倍放大")
    return info


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    rows = []
    base = os.path.join(ROOT, "assets")
    for d, _, files in os.walk(base):
        for f in files:
            if not f.lower().endswith(".png"):
                continue
            p = os.path.join(d, f)
            rel = os.path.relpath(p, ROOT).replace("\\", "/")
            try:
                rows.append(scan(p, rel))
            except Exception as e:  # noqa: BLE001
                rows.append({"file": rel, "flags": ["读不出"], "error": str(e)})
    with open(os.path.join(OUT, "scan.json"), "w", encoding="utf8") as fp:
        json.dump(rows, fp, ensure_ascii=False, indent=0)
    by_flag = collections.defaultdict(list)
    for r in rows:
        for fl in r["flags"]:
            by_flag[fl].append(r)
    sizes = collections.defaultdict(collections.Counter)
    for r in rows:
        if "size" in r:
            sizes[classify(r["file"])][tuple(r["size"])] += 1
    lines = ["# 素材技术扫描结果", "", f"共 {len(rows)} 张 PNG（`assets/` 下全部）。脚本 `tools/art/audit/scan_assets.py`。", ""]
    for fl, rs in sorted(by_flag.items(), key=lambda kv: -len(kv[1])):
        lines.append(f"## {fl}：{len(rs)} 张")
        groups = collections.Counter(classify(r["file"]) for r in rs)
        for gname, n in groups.most_common(30):
            lines.append(f"- `{gname}`：{n}")
        lines.append("")
    lines.append("## 各目录尺寸种类（前 3 种）")
    for gname in sorted(sizes):
        top = ", ".join(f"{s[0]}×{s[1]}（{n}）" for s, n in sizes[gname].most_common(3))
        lines.append(f"- `{gname}`：{len(sizes[gname])} 种；{top}")
    with open(os.path.join(OUT, "scan_summary.md"), "w", encoding="utf8") as fp:
        fp.write("\n".join(lines) + "\n")
    print("scanned", len(rows), {k: len(v) for k, v in by_flag.items()})


if __name__ == "__main__":
    main()

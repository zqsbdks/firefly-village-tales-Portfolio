"""地图结构草图渲染：读 docs/gameplay/map_sketches/<名>.json（格子坐标），画成带网格的 SVG。

用法：python tools/data/render_map_sketch.py docs/gameplay/map_sketches/village.json
加 --design 出给人看布局的设计图（不画逐格挡路着色，图例换成区域种类，右侧是设计说明），存成 <名>_design.svg。
同一份布局数据以后直接用于生成灰盒地图，所以坐标一律按格（每格 16 世界单位）。
"""
import json
import sys
from pathlib import Path

T = 10  # 每格画成 10 像素
DESIGN = False  # --design：设计图模式
FONT = "Microsoft YaHei, Noto Sans CJK SC, sans-serif"
AREA_FILL = {"plaza": "#efe2c6", "yard": "#e8dcc0", "grass": "#e2e5cc", "field": "#dfe8c0", "standing": "url(#hatch)", "shelter": "#d9c6a0", "trees": "#b9d1a0", "bamboo": "#a9cf8a", "wall": "#9a8f7e", "strip": "#b08a5a", "paddy": "#9cc9a4", "void": "#2b2626", "forest": "#2f5d34"}
POINT = {"fish": ("#2f7fb5", "鱼"), "bug": ("#4f8a2f", "虫"), "forage": ("#8a6a2f", "采"), "board": ("#7a4a2a", "告"), "npc": ("#6a4fa0", "人"), "event": ("#c0507a", "事"), "seat": ("#7a6a52", "座"),
         "bush": ("#3f7d2a", "丛"), "rock": ("#6f6f6f", "石"), "hole": ("#6b4a2a", "洞"), "tree": ("#2f6b2f", "树"), "honey": ("#c98a1a", "蜜"), "lamp": ("#c79a12", "灯"),
         "leaves": ("#b5651d", "叶"), "puddle": ("#4a90c0", "水"), "errand": ("#a05a8a", "寻")}
POINT_NAMES = {"fish": "钓点", "bug": "游走虫出没", "forage": "采集点（按季节）", "board": "告示板", "npc": "NPC 站位", "event": "户外事件场景", "seat": "长椅",
               "bush": "草丛（翻找捉虫）", "rock": "石块（翻开捉虫）", "hole": "树洞（掏虫）", "tree": "可摇的树", "honey": "可抹蜜的树", "lamp": "路灯（夜里趋光虫）",
               "leaves": "落叶堆（仅秋季）", "puddle": "积水坑（仅雨后）", "errand": "小事寻找点"}
FIXED = ("bush", "rock", "hole", "tree", "honey", "lamp", "board", "seat", "wood")  # 固定摆在地图上的互动物：占一格，能互动不能放东西


BLOCK_AREAS = ("trees", "bamboo", "yard_block", "background", "cliff", "wall", "paddy", "void", "forest")
WALK_AREAS = ("plaza", "shelter", "standing")


def _seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    if dx == 0 and dy == 0: return ((px - ax) ** 2 + (py - ay) ** 2) ** 0.5
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return ((px - ax - t * dx) ** 2 + (py - ay - t * dy) ** 2) ** 0.5


def _on_line(px, py, line):
    pts = line["points"]
    return any(_seg_dist(px, py, *pts[i], *pts[i + 1]) <= line["width"] / 2 for i in range(len(pts) - 1))


def _in_poly(px, py, pts):
    """射线法：点是否在多边形（格坐标）里。"""
    inside = False
    for i in range(len(pts)):
        (x1, y1), (x2, y2) = pts[i], pts[(i + 1) % len(pts)]
        if (y1 > py) != (y2 > py) and px < x1 + (py - y1) * (x2 - x1) / (y2 - y1): inside = not inside
    return inside


def _inside(px, py, rect):
    x, y, w, h = rect
    return x <= px < x + w and y <= py < y + h


def classify(d, x, y):
    """每一格：green 可改动（放置、种植、锄地，只在允许的地图或区域），red 不可通行（建筑、深水、树丛、背景），object 固定互动物，walk 能走但不能改动。"""
    px, py = x + 0.5, y + 0.5
    for p in d.get("points", []):
        if p["kind"] in FIXED and int(p["pos"][0]) == x and int(p["pos"][1]) == y: return "object"
    for c in d.get("cells", []):
        if _inside(px, py, c["rect"]): return c["kind"]
    if any(_inside(px, py, b["rect"]) for b in d.get("bridges", [])): return "walk"
    # 建筑可给 block（只挡墙身，屋顶后面能走进去，被屋顶盖住）；没有就整块挡。
    if any(_inside(px, py, b.get("block", b["rect"])) for b in d.get("buildings", [])): return "red"
    # 区域可以给轮廓（poly，例如梯田的弯曲田块），有轮廓就按轮廓判断。
    if any(a["kind"] in BLOCK_AREAS and (_in_poly(px, py, a["poly"]) if "poly" in a else _inside(px, py, a["rect"])) for a in d.get("areas", [])): return "red"
    if any(_on_line(px, py, w) for w in d.get("water", [])): return "red"
    if any(_in_poly(px, py, s["points"]) for s in d.get("sea", [])): return "red"
    if any(_on_line(px, py, r) for r in d.get("roads", [])): return "walk"
    if any(a["kind"] in WALK_AREAS and _inside(px, py, a["rect"]) for a in d.get("areas", [])): return "walk"
    if any(a["kind"] == "editable" and _inside(px, py, a["rect"]) for a in d.get("areas", [])): return "green"
    # 地面能不能改动（放置、种植、锄地）由每张地图决定：村落等公共地图一律不能改，只有农场等允许的地图或划定区域是绿色。
    return "green" if d.get("editable_ground", False) else "walk"


def render(path: Path, clean: bool = False) -> Path:
    d = json.loads(path.read_text(encoding="utf-8"))
    w, h = d["size"]
    mw, mh = w * T, h * T
    left, top = 40, 70
    legend_x = left + mw + 30
    width = legend_x + 420
    if clean: width, legend_x = left + mw + 40, 10 ** 6
    height = top + mh + 40 if clean else max(top + mh + 60, top + 12 + 9 * 20 + len(POINT) * 20 + 8 + 170 + 22 + 20 * sum(-(-len(n.strip()) // 31) for n in d.get("notes", [])) + (120 if DESIGN else 0) + 40)
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}" font-family="{FONT}">',
           '<defs><pattern id="hatch" width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="8" height="8" fill="#f6e7c8"/><line x1="0" y1="0" x2="0" y2="8" stroke="#d9534f" stroke-width="2" opacity="0.35"/></pattern></defs>',
           '<rect width="100%" height="100%" fill="#f7f4ec"/>',
           f'<text x="{left}" y="32" font-size="22" font-weight="bold" fill="#333">{d["name"]}（结构草图）</text>',
           f'<text x="{left}" y="54" font-size="13" fill="#666">{w}×{h} 格 · 每格 16 世界单位 · 网格每 8 格一条 · {d.get("subtitle", "全部为候选，可调")}</text>',
           f'<g transform="translate({left},{top})">',
           f'<rect x="0" y="0" width="{mw}" height="{mh}" fill="{d.get("ground", "#e6dcc4")}" stroke="#6b5b45" stroke-width="2"/>']
    for a in d.get("areas", []):
        x, y, aw, ah = a["rect"]
        if a.get("poly"):
            pts = " ".join(f'{px*T},{py*T}' for px, py in a["poly"])
            out.append(f'<polygon points="{pts}" fill="{AREA_FILL.get(a["kind"], "#eee")}" stroke="#a89474" stroke-width="1"/>')
        else:
            out.append(f'<rect x="{x*T}" y="{y*T}" width="{aw*T}" height="{ah*T}" fill="{AREA_FILL.get(a["kind"], "#eee")}" stroke="#a89474" stroke-width="1" rx="4"/>')
        if a.get("name"): out.append(f'<text x="{x*T+4}" y="{y*T+14}" font-size="11" fill="#6b5b45">{a["name"]}</text>')
    for s in d.get("sea", []):
        pts = " ".join(f'{px*T},{py*T}' for px, py in s["points"])
        out.append(f'<polygon points="{pts}" fill="#a9d3ee" stroke="#7fb3d5" stroke-width="2"/>')
    for r in d.get("water", []):
        pts = " ".join(f'{px*T},{py*T}' for px, py in r["points"])
        out.append(f'<polyline points="{pts}" fill="none" stroke="#7fb3d5" stroke-width="{r["width"]*T}" stroke-linecap="round" stroke-linejoin="round"/>')
        lx, ly = r.get("label_at", r["points"][len(r["points"]) // 2])
        out.append(f'<text x="{lx*T}" y="{ly*T}" font-size="12" fill="#1f5f8a">{r["name"]}</text>')
    for r in d.get("roads", []):
        pts = " ".join(f'{px*T},{py*T}' for px, py in r["points"])
        out.append(f'<polyline points="{pts}" fill="none" stroke="#cdbb98" stroke-width="{r["width"]*T}" stroke-linecap="butt" stroke-linejoin="round"/>')
        if r.get("label_at"):
            lx, ly = r["label_at"]
            out.append(f'<text x="{lx*T}" y="{ly*T}" font-size="11" fill="#6b5b45">{r["name"]}</text>')
    for b in d.get("bridges", []):
        x, y, bw, bh = b["rect"]
        out.append(f'<rect x="{x*T}" y="{y*T}" width="{bw*T}" height="{bh*T}" fill="#a0784f" stroke="#6b4a2f" stroke-width="1"/>')
    for b in d.get("buildings", []):
        x, y, bw, bh = b["rect"]
        out.append(f'<rect x="{x*T}" y="{y*T}" width="{bw*T}" height="{bh*T}" fill="{b.get("color", "#c9b28a")}" stroke="#4a3a28" stroke-width="2" rx="3"/>')
    # 逐格着色：绿＝可改动，红＝不可通行，橙＝固定互动物，无色＝能走不能改动（精简版不画）
    for gy in (range(0) if clean or DESIGN else range(h)):
        for gx in range(w):
            kind = classify(d, gx, gy)
            if kind == "walk": continue
            fill = {"green": "#2e9e4f", "red": "#d9342b", "object": "#f08c00"}[kind]
            out.append(f'<rect x="{gx*T}" y="{gy*T}" width="{T}" height="{T}" fill="{fill}" fill-opacity="{0.45 if kind == "object" else 0.16}" stroke="{fill}" stroke-opacity="0.35" stroke-width="0.5"/>')
    for b in d.get("buildings", []):
        x, y, bw, bh = b["rect"]
        out.append(f'<text x="{(x+bw/2)*T}" y="{(y+bh/2)*T}" font-size="12" font-weight="bold" text-anchor="middle" fill="#2b2b2b">{b["name"]}</text>')
        if b.get("note"): out.append(f'<text x="{(x+bw/2)*T}" y="{(y+bh/2)*T+15}" font-size="10" text-anchor="middle" fill="#3b3b3b">{b["note"]}</text>')
        dx, dy = b["door"]
        out.append(f'<rect x="{dx*T-6}" y="{dy*T-4}" width="12" height="8" fill="#3a2a1a"/>')
    # 隐藏内容：小路（点线）、区域（虚线框）、物品（紫星）
    for hp in ([] if clean else d.get("hidden_paths", [])):
        pts = " ".join(f'{px*T},{py*T}' for px, py in hp["points"])
        out.append(f'<polyline points="{pts}" fill="none" stroke="#6c3483" stroke-width="3" stroke-dasharray="2 5" stroke-linecap="round"/>')
        lx, ly = hp.get("label_at", hp["points"][0])
        out.append(f'<text x="{lx*T}" y="{ly*T}" font-size="10" fill="#6c3483">{hp["name"]}</text>')
    for ha in ([] if clean else d.get("hidden_areas", [])):
        x, y, aw, ah = ha["rect"]
        out.append(f'<rect x="{x*T}" y="{y*T}" width="{aw*T}" height="{ah*T}" fill="none" stroke="#6c3483" stroke-width="2" stroke-dasharray="6 4" rx="4"/>')
        out.append(f'<text x="{x*T+3}" y="{(y+ah)*T+12}" font-size="10" fill="#6c3483">{ha["name"]}</text>')
    for hi in ([] if clean else d.get("hidden_items", [])):
        hx, hy = hi["pos"]
        out.append(f'<text x="{hx*T}" y="{hy*T+6}" font-size="18" text-anchor="middle" fill="#8e44ad">★</text>')
        if hi.get("label"): out.append(f'<text x="{hx*T+10}" y="{hy*T+4}" font-size="10" fill="#6c3483">{hi["label"]}</text>')
    for r in ([] if clean else d.get("routes", [])):
        pts = " ".join(f'{px*T},{py*T}' for px, py in r["points"])
        out.append(f'<polyline points="{pts}" fill="none" stroke="{r.get("color", "#8e44ad")}" stroke-width="3" stroke-dasharray="8 6"/>')
    for e in d.get("exits", []):
        ex, ey = e["pos"]
        out.append(f'<rect x="{ex*T-14}" y="{ey*T-9}" width="28" height="18" rx="4" fill="#5a4a32"/><text x="{ex*T}" y="{ey*T+4}" font-size="11" text-anchor="middle" fill="#fff">出口</text>')
        out.append(f'<text x="{(ex*T + e.get("label_dx", 0))}" y="{(ey*T + e.get("label_dy", 22))}" font-size="12" text-anchor="middle" fill="#5a4a32">→ {e["to"]}</text>')
    for r in ([] if clean else d.get("npc_routes", [])):
        pts = " ".join(f'{px*T},{py*T}' for px, py in r["points"])
        out.append(f'<polyline points="{pts}" fill="none" stroke="#6a4fa0" stroke-width="2" stroke-opacity="0.7" stroke-dasharray="10 4 2 4"/>')
        lx, ly = r.get("label_at", r["points"][0])
        out.append(f'<text x="{lx*T}" y="{ly*T}" font-size="10" fill="#6a4fa0">{r["name"]}</text>')
    for e in d.get("exits", []):
        if e.get("arrive"):
            ax, ay = e["arrive"]
            out.append(f'<polygon points="{ax*T},{ay*T-6} {ax*T-6},{ay*T+5} {ax*T+6},{ay*T+5}" fill="#5a4a32" opacity="0.85"/>')
    for p in [p for p in d.get("points", []) if not clean or p["kind"] in ("tree", "honey", "hole", "lamp", "seat", "board")]:
        color, glyph = POINT[p["kind"]]
        px, py = p["pos"]
        cx, cy = (int(px) + 0.5, int(py) + 0.5) if p["kind"] in FIXED else (px, py)
        out.append(f'<circle cx="{cx*T}" cy="{cy*T}" r="7" fill="{color}"/><text x="{cx*T}" y="{cy*T+3.5}" font-size="9" text-anchor="middle" fill="#fff">{glyph}</text>')
        if p.get("label"): out.append(f'<text x="{cx*T+9}" y="{cy*T+4}" font-size="10" fill="{color}">{p["label"]}</text>')
    for f in ([] if clean else d.get("festival", [])):
        fx, fy = f["pos"]
        out.append(f'<circle cx="{fx*T}" cy="{fy*T}" r="11" fill="#d9534f"/><text x="{fx*T}" y="{fy*T+4}" font-size="12" text-anchor="middle" fill="#fff" font-weight="bold">{f["n"]}</text>')
        if f.get("label"): out.append(f'<text x="{fx*T+14}" y="{fy*T+4}" font-size="11" fill="#b03a36">{f["label"]}</text>')
    for gx in (range(0) if clean else range(0, w + 1, 8)):
        out.append(f'<line x1="{gx*T}" y1="0" x2="{gx*T}" y2="{mh}" stroke="#000" stroke-opacity="0.08"/><text x="{gx*T}" y="-4" font-size="9" text-anchor="middle" fill="#999">{gx}</text>')
    for gy in (range(0) if clean else range(0, h + 1, 8)):
        out.append(f'<line x1="0" y1="{gy*T}" x2="{mw}" y2="{gy*T}" stroke="#000" stroke-opacity="0.08"/><text x="-6" y="{gy*T+3}" font-size="9" text-anchor="end" fill="#999">{gy}</text>')
    out.append('</g>')
    # 图例与核对表（精简版不画）
    if clean:
        out.append('</svg>')
        target = path.with_name(path.stem + "_layout.svg")
        target.write_text(chr(10).join(out), encoding="utf-8")
        return target
    ly = top
    out.append(f'<text x="{legend_x}" y="{ly}" font-size="15" font-weight="bold" fill="#333">图例</text>')
    items = [("#9fd3ae", "每格绿：可改动（放置、种植、锄地，只在允许的地图）"), ("#f0a9a4", "每格红：不可通行（建筑、深水、树丛、背景）"), ("#f6b866", "每格橙：固定互动物（占格，能互动不能放）"), ("#e6dcc4", "无色：能走，但不能改动（不能放置、种植、锄地）"),
             ("#7fb3d5", "河"), ("#a0784f", "桥"), ("url(#hatch)", "56 人节日站位区"), ("#d9c6a0", "遮棚（雨天备选）"), ("#3a2a1a", "门")]
    if DESIGN:
        items = [(AREA_FILL["plaza"], "广场、铺石地面"), (AREA_FILL["yard"], "门前院子、早市摊位、木料场、游乐场"), (AREA_FILL["grass"], "公园草坪"),
                 (AREA_FILL["field"], "梯田菜地"), (AREA_FILL["paddy"], "稻田"), (AREA_FILL["trees"], "林子（一片一种树）"),
                 (AREA_FILL["forest"], "地图边缘成片的林子"), (AREA_FILL["bamboo"], "月影竹林"), (AREA_FILL["wall"], "石垣（高低交界，石阶处留口）"),
                 ("#7fb3d5", "河、水塘"), ("#a0784f", "桥"), ("url(#hatch)", "56 人节日站位区"), ("#d9c6a0", "遮棚、凉亭"), ("#b08a5a", "鸟居"), ("#3a2a1a", "门")]
    for i, (c, t) in enumerate(items):
        out.append(f'<rect x="{legend_x}" y="{ly+12+i*20}" width="22" height="14" fill="{c}" stroke="#888"/><text x="{legend_x+30}" y="{ly+24+i*20}" font-size="12" fill="#444">{t}</text>')
    base = ly + 12 + len(items) * 20
    for i, (k, (c, g)) in enumerate(POINT.items()):
        name = POINT_NAMES[k]
        out.append(f'<circle cx="{legend_x+11}" cy="{base+12+i*20}" r="8" fill="{c}"/><text x="{legend_x+11}" y="{base+16+i*20}" font-size="9" text-anchor="middle" fill="#fff">{g}</text><text x="{legend_x+30}" y="{base+16+i*20}" font-size="12" fill="#444">{name}</text>')
    base += len(POINT) * 20 + 8
    out.append(f'<circle cx="{legend_x+11}" cy="{base+10}" r="9" fill="#d9534f"/><text x="{legend_x+30}" y="{base+14}" font-size="12" fill="#444">节日锚点（编号同总图）</text>')
    out.append(f'<line x1="{legend_x}" y1="{base+32}" x2="{legend_x+22}" y2="{base+32}" stroke="#8e44ad" stroke-width="3" stroke-dasharray="6 4"/><text x="{legend_x+30}" y="{base+36}" font-size="12" fill="#444">节日路线</text>')
    out.append(f'<line x1="{legend_x}" y1="{base+54}" x2="{legend_x+22}" y2="{base+54}" stroke="#6c3483" stroke-width="3" stroke-dasharray="2 5"/><text x="{legend_x+30}" y="{base+58}" font-size="12" fill="#444">隐藏小路</text>')
    out.append(f'<rect x="{legend_x}" y="{base+68}" width="22" height="14" fill="none" stroke="#6c3483" stroke-dasharray="4 3"/><text x="{legend_x+30}" y="{base+80}" font-size="12" fill="#444">隐藏区域</text>')
    out.append(f'<text x="{legend_x+11}" y="{base+104}" font-size="16" text-anchor="middle" fill="#8e44ad">★</text><text x="{legend_x+30}" y="{base+102}" font-size="12" fill="#444">隐藏物品</text>')
    out.append(f'<line x1="{legend_x}" y1="{base+122}" x2="{legend_x+22}" y2="{base+122}" stroke="#6a4fa0" stroke-width="2" stroke-dasharray="10 4 2 4"/><text x="{legend_x+30}" y="{base+126}" font-size="12" fill="#444">NPC 日常路线</text>')
    out.append(f'<polygon points="{legend_x+11},{base+136} {legend_x+5},{base+147} {legend_x+17},{base+147}" fill="#5a4a32"/><text x="{legend_x+30}" y="{base+146}" font-size="12" fill="#444">出入口落脚点</text>')
    base += 170
    out.append(f'<text x="{legend_x}" y="{base}" font-size="15" font-weight="bold" fill="#333">{"设计说明" if DESIGN else "核对表"}</text>')
    wrapped = []
    for line in d.get("notes", []):
        indent = "    " if line.startswith(" ") else ""
        line = line.strip()
        while len(line) > 31:
            wrapped.append(indent + line[:31]); line = line[31:]; indent = "    "
        wrapped.append(indent + line)
    for i, line in enumerate(wrapped):
        out.append(f'<text x="{legend_x}" y="{base+22+i*20}" font-size="12" fill="#444" xml:space="preserve">{line}</text>')
    out.append('</svg>')
    target = path.with_name(path.stem + ("_layout" if clean else "_design" if DESIGN else "") + ".svg")
    target.write_text("\n".join(out), encoding="utf-8")
    return target


if __name__ == "__main__":
    clean = "--clean" in sys.argv
    DESIGN = "--design" in sys.argv
    for arg in [a for a in sys.argv[1:] if a not in ("--clean", "--design")]:
        print("已生成", render(Path(arg), clean))

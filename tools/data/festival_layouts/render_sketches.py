# 画节日地图分布图（2026-11-09）：读这个目录里每场节日的站位数据，按地图画底图、节日布置、每人位置和朝向、走动路线，
# 图下列出这张图上每人在干什么。出 docs/gameplay/map_sketches/festival_<节日>_<地图>.svg/.png（Chrome 无界面模式截图）。
# 用法：python tools/data/festival_layouts/render_sketches.py [节日名 ...]
import importlib.util
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT_DIR = ROOT / "docs" / "gameplay" / "map_sketches"
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
T = 20
TOP = 56
WALK = "gsmo"
TERRAIN = {"f": "#3f6b3a", "g": "#9fcf7a", "s": "#c9c3b5", "S": "#bdb6a6", "m": "#e8d7a6", "P": "#8a6a4a", "p": "#7a5a3a",
           "c": "#2f5a2c", "b": "#5f8f45", "o": "#c9c3b5", "w": "#5aa0c8", "d": "#c7a77a", "n": "#7aa6c2", "h": "#b9a27e",
           "K": "#8f7f6a", "J": "#a7c4d6", "T": "#6e8c5a", "B": "#9a7b55", "x": "#555555", "v": "#7f9f6a",
           "a": "#eadcb0", "W": "#4f8fc0", "R": "#8c8577", "k": "#7d6b55", "t": "#b5a58a", "E": "#9e9e9e", "r": "#8fb07a",
           "y": "#7fbf5a", "O": "#8ecfd6", "#": "#6d5d4b", "=": "#a07850", "L": "#b08a62", "_": "#e9dcc3"}
ARROW = {"up": (0, -1), "down": (0, 1), "left": (-1, 0), "right": (1, 0)}
STANDABLE = ("席", "长凳", "长椅", "垫", "舞台", "区", "钓点", "起点", "草坪", "花火")  # 平的、坐人的、站人的布置；别的布置以后做成补丁会挡路


def load(path):
    spec = importlib.util.spec_from_file_location(path.stem, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def phases_of(mod):
    if hasattr(mod, "PHASES"):
        return mod.PHASES
    return [{"maps": mod.MAPS, "people": mod.PEOPLE}]


def layout(map_id):
    return json.loads((ROOT / "tools/art/map_grid/layouts" / (map_id + ".json")).read_text(encoding="utf-8"))


def walkable(lay, x, y):
    w, h = lay["size"]
    return 0 <= x < w and 0 <= y < h and lay["codes"].get(lay["rows"][y][x], {}).get("walk", False)


def check(mod):
    """每个时段 56 人、站的格能走、同图不重格、走动的点能走。返回问题列表。"""
    probs = []
    for pi, ph in enumerate(phases_of(mod)):
        people = ph["people"]
        if len(people) != 56 or len({p[0] for p in people}) != 56:
            probs.append("时段%d 人数 %d（不重名 %d）" % (pi, len(people), len({p[0] for p in people})))
        seen = set()
        lays = {}
        for p in people:
            pid, area, x, y = p[0], p[1], p[2], p[3]
            lay = lays.setdefault(area, layout(area))
            if not walkable(lay, x, y):
                probs.append("时段%d %s 站在走不了的格 %s (%d,%d) %s" % (pi, pid, area, x, y, lay["rows"][y][x] if 0 <= y < len(lay["rows"]) and 0 <= x < len(lay["rows"][0]) else "?"))
            if (area, x, y) in seen:
                probs.append("时段%d %s 和别人重格 %s (%d,%d)" % (pi, pid, area, x, y))
            seen.add((area, x, y))
            for wx, wy in (p[7] or []):
                if not walkable(lay, wx, wy):
                    probs.append("时段%d %s 走动的点走不了 (%d,%d)" % (pi, pid, wx, wy))
        for map_id, spec in ph["maps"].items():
            solid = {(a, b) for x, y, w, h, name, _ in spec.get("decor", []) if not any(k in name for k in STANDABLE)
                     for a in range(x, x + w) for b in range(y, y + h)}
            for p in people:
                if p[1] == map_id and (p[2], p[3]) in solid:
                    probs.append("时段%d %s 站在布置上 %s (%d,%d)" % (pi, p[0], map_id, p[2], p[3]))
    return probs


def render(mod, short):
    names = {p["id"].replace("npc.", ""): p["name"] for p in json.loads((ROOT / "config/npc_roster.json").read_text(encoding="utf-8"))["people"]}
    outs = []
    for pi, ph in enumerate(phases_of(mod)):
        for map_id, spec in ph["maps"].items():
            lay = layout(map_id)
            # 大地图只画有人的那一块：spec["view"] = (x0, y0, x1, y1)，格坐标，含头不含尾
            vx0, vy0, vx1, vy1 = spec.get("view", (0, 0) + tuple(lay["size"]))
            W, H = vx1 - vx0, vy1 - vy0
            PW = max(W * T, 900)  # 室内小图也留够写字的宽度
            here = [p for p in ph["people"] if p[1] == map_id]
            body = [f'<g transform="translate({-vx0*T},{-vy0*T})">']
            for y, row in enumerate(lay["rows"]):
                if not vy0 <= y < vy1:
                    continue
                for x, ch in enumerate(row):
                    if not vx0 <= x < vx1:
                        continue
                    body.append(f'<rect x="{x*T}" y="{TOP+y*T}" width="{T}" height="{T}" fill="{TERRAIN.get(ch, "#cccccc")}"/>')
                    if ch == "c":
                        body.append(f'<circle cx="{x*T+T/2}" cy="{TOP+y*T+T/2}" r="{T*0.45}" fill="#1f4a1c"/>')
            for lab in lay.get("labels", []):
                if not (vx0 <= lab[1] < vx1 and vy0 <= lab[2] < vy1):
                    continue
                body.append(f'<text x="{lab[1]*T}" y="{TOP+lab[2]*T}" font-size="10" text-anchor="middle" font-family="Microsoft YaHei, sans-serif" fill="#33333399">{lab[0]}</text>')
            for x, y, w, h, name, color in spec.get("decor", []):
                body.append(f'<rect x="{x*T}" y="{TOP+y*T}" width="{w*T}" height="{h*T}" fill="{color}" fill-opacity="0.6" stroke="{color}" stroke-width="2" rx="3"/>')
                body.append(f'<text x="{(x+w/2)*T}" y="{TOP+(y+h/2)*T+4}" font-size="11" text-anchor="middle" font-family="Microsoft YaHei, sans-serif" fill="#1f1f1f">{name}</text>')
            for n, p in enumerate(here, 1):
                pid, _, x, y, face, zone, what, wps = p
                cx, cy = x * T + T / 2, TOP + y * T + T / 2
                color = mod.ZONES[zone][0]
                if wps:
                    pts = [(x, y)] + list(wps) + [(x, y)]
                    body.append('<polyline points="%s" fill="none" stroke="%s" stroke-width="2" stroke-dasharray="4,3" opacity="0.8"/>'
                                % (" ".join(f"{a*T+T/2},{TOP+b*T+T/2}" for a, b in pts), color))
                dx, dy = ARROW[face]
                body.append(f'<line x1="{cx}" y1="{cy}" x2="{cx+dx*10}" y2="{cy+dy*10}" stroke="{color}" stroke-width="3"/>')
                body.append(f'<circle cx="{cx}" cy="{cy}" r="8" fill="{color}" stroke="#ffffff" stroke-width="1.5"' + (' stroke-dasharray="3,2"' if wps else '') + '/>')
                body.append(f'<text x="{cx}" y="{cy+3.5}" font-size="9" text-anchor="middle" font-family="Arial" fill="#ffffff" font-weight="bold">{n}</text>')
            body.append('</g>')
            legend = []
            cols = max(1, min(4, (PW - 24) // 470))  # 一行字最长约 30 个字，一列留 470 像素
            col_w, line_h = PW // cols, 17
            LY = TOP + H * T + 22
            others = 56 - len(here)
            legend.append(f'<text x="12" y="{LY}" font-size="13" font-weight="bold" font-family="Microsoft YaHei, sans-serif">这张图上 {len(here)} 人'
                          + (f'（另外 {others} 人在别的图）' if others else '') + '：圆点里的数字对下表；短线是朝向；虚线是来回走动的路线</text>')
            rows_per_col = max(1, (len(here) + cols - 1) // cols)
            for k, p in enumerate(here):
                col, row = divmod(k, rows_per_col)
                x0, y0 = 12 + col * col_w, LY + 14 + row * line_h
                color = mod.ZONES[p[5]][0]
                legend.append(f'<circle cx="{x0+6}" cy="{y0-4}" r="6" fill="{color}"/>')
                legend.append(f'<text x="{x0+6}" y="{y0-1}" font-size="8" text-anchor="middle" font-family="Arial" fill="#fff" font-weight="bold">{k+1}</text>')
                legend.append(f'<text x="{x0+16}" y="{y0}" font-size="11" font-family="Microsoft YaHei, sans-serif" fill="#222">{names.get(p[0], p[0])}：{p[6]}</text>')
            LEG = 22 + 14 + rows_per_col * line_h + 12
            note = spec.get("note", "")
            svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{PW}" height="{TOP + H*T + LEG}" viewBox="0 0 {PW} {TOP + H*T + LEG}">'
                   f'<rect width="100%" height="100%" fill="#ffffff"/>'
                   f'<text x="12" y="24" font-size="17" font-weight="bold" font-family="Microsoft YaHei, sans-serif">{spec["title"]}</text>'
                   f'<text x="12" y="44" font-size="11" font-family="Microsoft YaHei, sans-serif" fill="#555">{note}</text>'
                   f'{"".join(body)}{"".join(legend)}</svg>')
            tag = f"festival_{short}" + (f"_p{pi+1}" if len(phases_of(mod)) > 1 else "") + f"_{map_id}"
            src = OUT_DIR / (tag + ".svg")
            src.write_text(svg, encoding="utf-8")
            subprocess.run([CHROME, "--headless", "--disable-gpu", f"--screenshot={OUT_DIR / (tag + '.png')}",
                            f"--window-size={PW},{TOP + H*T + LEG}", src.as_uri()], capture_output=True, timeout=90)
            outs.append(OUT_DIR / (tag + ".png"))
    return outs


if __name__ == "__main__":
    want = set(sys.argv[1:])
    bad = False
    for path in sorted(HERE.glob("*.py")):
        if path.name == Path(__file__).name or (want and path.stem not in want):
            continue
        mod = load(path)
        probs = check(mod)
        if probs:
            bad = True
            print("××", path.stem)
            for q in probs:
                print("   ", q)
            continue
        for out in render(mod, path.stem):
            print("ok", out.name)
    sys.exit(1 if bad else 0)

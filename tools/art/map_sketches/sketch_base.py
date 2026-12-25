# 地图布局示意图的公共画法（2026-11-06）：按格子坐标画色块、路、水、房子和字，用 Chrome 无界面模式出 PNG。
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parents[3] / "docs" / "gameplay" / "map_sketches"
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
FONT = "Microsoft YaHei, sans-serif"
T, TOP, LEG = 10, 56, 150
C = {"grass": "#a9cf7c", "forest": "#4f7a46", "stone": "#cdc6b8", "dirt": "#dcbb7a", "water": "#6aa8d8", "shop": "#d08a3c",
     "house": "#6a8ab0", "public": "#c0504d", "work": "#8a62a0", "empty": "#b9b9b9", "cliff": "#8a6a4a", "garden": "#c9e6a0",
     "market": "#efe0b0", "line": "#3a3a3a", "sakura": "#f2b8c6", "tree": "#2f5a36",
     "sand": "#ecdcae", "sea": "#7fb6e0", "rock": "#9a978c", "paddy": "#a8d3a0", "wood": "#a8763e", "pasture": "#cfe9b2"}
LEGEND = [("草地", "grass"), ("林子（挡路）", "forest"), ("石板路、广场", "stone"), ("土路", "dirt"), ("水", "water"),
          ("店铺（前店后住）", "shop"), ("住家", "house"), ("公共建筑", "public"), ("工坊", "work"), ("空屋（预留）", "empty"),
          ("坎、石垣", "cliff"), ("菜园、花圃", "garden"), ("节日、早市用地", "market")]


class Sketch:
    def __init__(self, w, h):
        self.w, self.h, self.parts, self.labels = w, h, [], []
        self.rect(0, 0, w, h, C["grass"])

    def rect(self, x, y, w, h, fill, stroke="none", sw=1, dash=None, op=1.0):
        d = f' stroke-dasharray="{dash}"' if dash else ""
        self.parts.append(f'<rect x="{x*T}" y="{y*T+TOP}" width="{w*T}" height="{h*T}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" opacity="{op}"{d}/>')

    def poly(self, pts, fill):
        s = " ".join(f"{x*T},{y*T+TOP}" for x, y in pts)
        self.parts.append(f'<polygon points="{s}" fill="{fill}"/>')

    def line(self, pts, color, width, dash=None):
        s = " ".join(f"{x*T},{y*T+TOP}" for x, y in pts)
        d = f' stroke-dasharray="{dash}"' if dash else ""
        self.parts.append(f'<polyline points="{s}" fill="none" stroke="{color}" stroke-width="{width*T}" stroke-linejoin="round" stroke-linecap="round"{d}/>')

    def circle(self, x, y, r, fill):
        self.parts.append(f'<circle cx="{x*T}" cy="{y*T+TOP}" r="{r*T}" fill="{fill}" stroke="{C["line"]}" stroke-width="0.6"/>')

    def ellipse(self, x, y, rx, ry, fill):
        self.parts.append(f'<ellipse cx="{x*T}" cy="{y*T+TOP}" rx="{rx*T}" ry="{ry*T}" fill="{fill}" stroke="#3a6f9a" stroke-width="1.2"/>')

    def text(self, x, y, s, size=12, color="#1e1e1e", weight="normal", bg=True):
        if bg:
            w = sum(size * (0.6 if c.isascii() else 1.0) for c in s) + 8
            self.labels.append(f'<rect x="{x*T - w/2:.1f}" y="{y*T+TOP-size}" width="{w:.1f}" height="{size+6}" fill="#ffffffd0" rx="3"/>')
        self.labels.append(f'<text x="{x*T}" y="{y*T+TOP}" font-size="{size}" fill="{color}" text-anchor="middle" font-weight="{weight}" font-family="{FONT}">{s}</text>')

    def building(self, x, y, w, h, name, kind, note=None, door=None):
        dash = "5,3" if kind == "empty" else None
        self.rect(x, y, w, h, C[kind], C["line"], 1.2, dash)
        dark = kind in ("shop", "house", "public", "work")
        self.text(x + w / 2, y + h / 2 + (0 if note else 0.5), name, 12, "#ffffff" if dark else "#222", "bold", bg=False)
        if note:
            self.text(x + w / 2, y + h / 2 + 2.0, note, 10, "#ffffff" if dark else "#222", bg=False)
        if door:  # 门：一小格深色
            self.rect(door[0], door[1], 1, 0.6, "#2b1d12")

    def trees(self, pts, r=1.2, fill=None):
        for x, y in pts:
            self.circle(x, y, r, fill or C["tree"])

    def save(self, name, title, notes, legend=None):
        ly = TOP + self.h * T + 12
        leg = []
        for i, (n, k) in enumerate(legend or LEGEND):
            cx, cy = 12 + (i % 5) * (self.w * T // 5), ly + (i // 5) * 22
            dash = ' stroke-dasharray="4,2"' if k == "empty" else ""
            leg.append(f'<rect x="{cx}" y="{cy}" width="16" height="13" fill="{C[k]}" stroke="#444"{dash}/>'
                       f'<text x="{cx+22}" y="{cy+11}" font-size="12" font-family="{FONT}">{n}</text>')
        for i, n in enumerate(notes):
            leg.append(f'<text x="12" y="{ly + 3*22 + 12 + i*19}" font-size="12.5" font-family="{FONT}">{n}</text>')
        H = TOP + self.h * T + LEG + max(0, len(notes) - 3) * 19
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w*T}" height="{H}" viewBox="0 0 {self.w*T} {H}">'
               f'<rect width="100%" height="100%" fill="#fff"/><text x="12" y="34" font-size="16" font-weight="bold" font-family="{FONT}">{title}</text>'
               + "".join(self.parts + self.labels + leg) + "</svg>")
        src = HERE / f"{name}.svg"
        src.write_text(svg, encoding="utf-8")
        subprocess.run([CHROME, "--headless", "--disable-gpu", f"--screenshot={HERE / (name + '.png')}", f"--window-size={self.w*T},{H}", src.as_uri()],
                       capture_output=True, timeout=60)
        src.unlink()
        print("ok", name)

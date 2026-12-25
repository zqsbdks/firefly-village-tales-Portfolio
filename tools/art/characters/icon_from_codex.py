"""Codex 出的物品图（1024 品红底）做成游戏物品图（2026-11-17 纸灯笼、树种）：
去品红底（连品红的抗锯齿边一起去）、裁到主体、缩成背包图标 128×128（主体最长边 112，居中）和地上图（宽 44），
写进 assets/items/icon/<编号>_icon.png、<编号>_map.png，并登记进 assets/items/index.json（同一套格式，sheet 记来源）。

用法：uv run --offline --with pillow python tools/art/characters/icon_from_codex.py <生成图> <物品编号> <物品名> <类别说明> <来源说明>
"""
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
ICON_DIR = ROOT / "assets" / "items" / "icon"
INDEX = ROOT / "assets" / "items" / "index.json"


def unmagenta(im):
    im = im.convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            m = min(r, b) - g  # 品红程度
            if m > 90 and r > 150 and b > 150:
                px[x, y] = (0, 0, 0, 0)
            elif m > 40 and r > 120 and b > 120:  # 抗锯齿边：去掉品红分量、按程度变透明
                k = min(1.0, (m - 40) / 50)
                px[x, y] = (int(r - (r - g) * k * 0.8), g, int(b - (b - g) * k * 0.8), int(a * (1 - k)))
    return im


def fit(im, box, subject):
    bb = im.getbbox()
    im = im.crop(bb)
    k = subject / max(im.width, im.height)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    out = Image.new("RGBA", box)
    out.alpha_composite(im, ((box[0] - im.width) // 2, (box[1] - im.height) // 2))
    return out


def main():
    src, key, name, cat, sheet = sys.argv[1:6]
    im = unmagenta(Image.open(src))
    icon = fit(im, (128, 128), 112)
    icon.save(ICON_DIR / f"{key}_icon.png")
    bb = im.getbbox()
    sub = im.crop(bb)
    w = 44
    h = max(1, round(sub.height * w / sub.width))
    mp = sub.resize((w, h), Image.LANCZOS)
    mp.save(ICON_DIR / f"{key}_map.png")
    doc = json.loads(INDEX.read_text(encoding="utf-8"))
    files = doc["files"]
    for use, size in (("icon", [128, 128]), ("map", [w, h])):
        f = f"icon/{key}_{use}.png"
        files[:] = [e for e in files if e.get("file") != f]
        files.append({"category": cat, "file": f, "item": name, "kind": "icon", "n": 1, "sheet": sheet, "size": size, "use": use})
    INDEX.write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(key, "图标 128，地上图", w, "×", h)


if __name__ == "__main__":
    main()

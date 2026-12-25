# 透明翅膀去品红（2026-11-11 美术检查发现）：网页 GPT 在品红底上画透明翅膀，翅膀透出品红，去底后成了粉紫色。
# 把每个像素看成“翅膀本色 F 和品红 M 按 t 混合”：R=(1-t)F_r+255t、G=(1-t)F_g、B=(1-t)F_b+255t，
# 取 t=(min(R,B)-G-余量)/255（只算偏品红的像素），还原 F，透明度乘 (1-t)，翅膀就变成半透明的本色。
# 只给名单里的虫用（本身是紫色的虫不能用）。用法：
#   uv run --offline --with pillow --with numpy python -X utf8 tools/art/audit/unmix_wings.py 输入.png 输出.png [余量=20]
import sys
import numpy as np
from PIL import Image


def unmix(path_in: str, path_out: str, slack: float = 20.0) -> None:
    a = np.asarray(Image.open(path_in).convert("RGBA")).astype(np.float64)
    rgb, al = a[..., :3], a[..., 3]
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hue_ok = np.abs(r - b) < 70  # 只动偏品红（红蓝接近、绿低）的像素
    t = np.clip((np.minimum(r, b) - g - slack) / 255.0, 0.0, 0.95)
    t = np.where(hue_ok & (al > 0), t, 0.0)
    keep = 1.0 - t
    f = np.empty_like(rgb)
    f[..., 0] = (r - 255.0 * t) / keep
    f[..., 1] = g / keep
    f[..., 2] = (b - 255.0 * t) / keep
    f = np.clip(f, 0, 255)
    out = np.dstack([f, al * keep]).round().astype(np.uint8)
    Image.fromarray(out, "RGBA").save(path_out)


if __name__ == "__main__":
    unmix(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 20.0)

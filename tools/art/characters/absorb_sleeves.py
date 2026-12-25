"""白袖子并进新上衣（2026-11-19）：cloth_template.py 跑完后再跑。
默认身体层里有些白衬衫（袖子、肩）离默认上衣层超过 4 像素，cloth_template 的一轮吸收够不着，换绿卫衣就露白斑。
多轮吸收会把交叉前臂的浅色皮肤也吞掉，所以这里只认 scan_layer_leaks.leaks 找出的块：
身体层露出来、饱和度 < 0.15（皮肤高光在 0.2 以上）、亮度 > 0.6、离新上衣 3 像素内、至少 6 像素一块、在头发下沿以下。
这些像素按亮度写进 parts/top_<件号>/<表>_top.png（灰度模板，游戏里按上衣颜色染）。

自动规则会把正面张嘴帧的牙也算进来，所以要用 --cells 只处理人工看过的格子（行.列），
--loose 的格子袖子挨着手、四周多是皮肤也照样并（先跑 scan_layer_leaks.py、标红核对再填）。

用法：uv run --offline --with pillow python tools/art/characters/absorb_sleeves.py <角色目录> <表名…> --cells 3.1,1.1 [--loose 0.1] [--top 02]
--pockets：再把被新上衣围住的小块（scan_layer_leaks.pockets，任何颜色，衣服上的米色斑）一起并进去。
例（2026-11-19）：… protagonist fishwait --cells 0.1,0.2,1.1,3.1,3.3 --loose 0.1
                  … protagonist work_hoe work_axe work_net work_pickaxe --cells 2.2,3.1,3.2 --pockets
                  … protagonist work_scythe --cells 3.0；… protagonist lie --cells 0.1
"""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from scan_layer_leaks import leaks, pockets  # noqa: E402


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opt = {}
    for k in ("--top", "--cells", "--loose"):
        if k in sys.argv:
            opt[k] = sys.argv[sys.argv.index(k) + 1]
            args.remove(opt[k])
    top_id = opt.get("--top", "02")
    cell_set = lambda s: {tuple(int(c) for c in t.split(".")) for t in s.split(",") if t}
    if "--cells" not in opt:
        sys.exit("要用 --cells 指定人工核对过的格子")
    cells, loose = cell_set(opt["--cells"]), cell_set(opt.get("--loose", ""))
    d = Path(args[0])
    for sheet in args[1:]:
        found = leaks(d, sheet, top_id, cells=cells, loose=loose)
        if not found:
            print(sheet, "没有新上衣")
            continue
        _, picks = found
        if "--pockets" in sys.argv:  # 再加上衣里的缝（被上衣围住的小块，任何颜色）
            picks = picks + pockets(d, sheet, top_id, cells=cells)[1]
        tp_path = d / "parts" / f"top_{top_id}" / f"{sheet}_top.png"
        top = Image.open(tp_path).convert("RGBA")
        body = Image.open(d / f"{sheet}_body.png").convert("RGBA").load()
        tp = top.load()
        for (x, y) in picks:
            q = body[x, y]
            g = round(0.299 * q[0] + 0.587 * q[1] + 0.114 * q[2])
            tp[x, y] = (g, g, g, 255)
        top.save(tp_path)
        print(sheet, "并进上衣", len(picks))


if __name__ == "__main__":
    main()

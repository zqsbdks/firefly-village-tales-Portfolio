"""Generate the 100-species socket atlas and the parent/three-seed comparison plates."""

import hashlib
import os
import platform
from functools import lru_cache
from importlib.metadata import version
from pathlib import Path

from assemble import Fusion
from fusion_data import ATLAS, PARTS, REPORT, ROOT, RULES, limit_batch, save
from PIL import Image, ImageDraw, ImageFont
from render import render

PAPER = "#f4f1e7"
INK = "#223730"
SECOND = "#526961"
ACCENT = "#176353"
SLOTS = {
    "body": "身体",
    "head": "头颈",
    "H": "头角",
    "C": "胸角",
    "A": "触须",
    "T": "尾端",
    "D": "饰件",
    "W1": "中胸翅根",
    "W2": "后胸翅根",
}
GROUPS = [
    ("01", "锹形虫", "独角仙", None),
    ("02", "螳螂", "兰花螳螂", None),
    ("03", "蚂蚁", "凤蝶", None),
    ("04", "彩虹吉丁虫", "凤蝶", None),
    ("05", "红蜻蜓", "螳螂", None),
    ("06", "东亚飞蝗", "锹形虫", None),
    ("07", "蚰蜒", "独角仙", 0),
    ("08", "蚰蜒", "独角仙", 1),
    ("09", "水黾", "龙虱", None),
]
SEEDS = (19, 42, 73)
TRIAL_SEEDS = {"04": (19, 42, 6), "05": (19, 42, 26), "06": (19, 42, 1)}


@lru_cache(maxsize=16)
def font(size, bold=False):
    return ImageFont.truetype(
        str(Path(os.environ.get("WINDIR", "C:/Windows")) / "Fonts" / ("msyhbd.ttc" if bold else "msyh.ttc")),
        size,
    )


def label(draw, x, y, text, size=18, color=INK, bold=False):
    draw.text((x, y), str(text), font=font(size, bold), fill=color)


def padded(img, limit):
    scale = min(limit[0] / img.width, limit[1] / img.height)
    return img.resize(
        (max(1, round(img.width * scale)), max(1, round(img.height * scale))), Image.Resampling.LANCZOS
    ), scale


def native(engine, key):
    p = engine.parent(key)
    return engine.assemble([p, p], 0, body=0, locks={s: 0 for s in engine.catalog[p["id"]]["slots"]})


def atlas(engine):
    dest = REPORT / "标注总览"
    dest.mkdir(parents=True, exist_ok=True)
    keys = list(engine.catalog)
    log = []
    for page in range(0, len(keys), 4):
        sheet = Image.new("RGB", (1760, 1150), PAPER)
        d = ImageDraw.Draw(sheet)
        label(d, 28, 13, "融合插槽图谱", 30, bold=True)
        label(
            d, 290, 27, "右侧标注 · 左侧镜像   /   Ø 为骨架单位的接口宽度   /   空位宽度为估计值", 18, SECOND
        )
        label(d, 1550, 24, f"{page + 1:03} — {page + 4:03}", 23, ACCENT, True)
        for cell, key in enumerate(keys[page : page + 4]):
            row = engine.catalog[key]
            ox = 16 + (cell % 2) * 872
            oy = 73 + (cell // 2) * 530
            d.rounded_rectangle((ox, oy, ox + 852, oy + 511), radius=12, fill="#fffcf4", outline="#ccd4c6")
            plan = native(engine, key)
            img, metrics = render(plan, engine.catalog, engine.rules)
            label(d, ox + 14, oy + 9, key[-3:] + "   " + row["name"], 22, bold=True)
            fly = "可飞" if plan["can_fly"] else "不能飞"
            label(
                d, ox + 240, oy + 14, f"{row['leg_pairs']} 对足   /   {fly}   /   {row['motion']}", 16, SECOND
            )
            plate, scale = padded(img, (408, 426))
            x = ox + 16 + (408 - plate.width) // 2
            y = oy + 63 + (426 - plate.height) // 2
            sheet.paste(plate, (x, y), plate)
            base = plan["body_px"] / row["body"]
            markers = []
            for slot, socket in row["slots"].items():
                if slot == "body":
                    continue
                # Socket coordinates, not nearest coloured pixels in the donor image.
                u, v = socket["at"]
                pin = (
                    x + scale * (metrics["origin"][0] + u * base),
                    y + scale * (metrics["origin"][1] + v * base),
                )
                markers.append((pin[1], slot, pin, socket))
            markers.sort(key=lambda m: m[0])
            for i, (_, slot, (px, py), socket) in enumerate(markers):
                ty = oy + 60 + i * min(28, round(419 / max(1, len(markers) - 1)))
                color = ACCENT if socket["native"] else "#926238"
                d.line((px, py, ox + 433, ty + 9, ox + 450, ty + 9), fill="#87a49a", width=1)
                d.ellipse((px - 3, py - 3, px + 3, py + 3), fill=color, outline="white")
                plug = row["plugs"].get(slot)
                name = plug["type"] if plug else "空"
                label(d, ox + 456, ty - 4, slot + "  " + SLOTS.get(slot, "足根"), 15, color, True)
                label(d, ox + 585, ty - 4, name, 15)
                label(d, ox + 727, ty - 4, f"Ø {socket['width']:.1f}", 15, SECOND)
            log.extend({"id": key, "name": row["name"], "change": r} for r in row["reviews"])
        sheet.save(dest / f"{page + 1:03}-{page + 4:03}.png")
    save(REPORT / "修正记录.json", log)


def make_trials(engine, dest=REPORT / "试验", groups=GROUPS, boards_only=False):
    dest.mkdir(parents=True, exist_ok=True)
    lines = [
        "# 第二轮三组对照" if boards_only else "# 九组静姿试验",
        "",
        "每组左起为亲本 A、亲本 B 和三个种子。同组按相同比例显示，身体平均体型的差异保留。两张蚰蜒对照只锁身体，其余插槽仍抽签。",
        "",
        "选招使用两只默认十级个体当时装备的招。排除栏只列器官条件失败的招，合格但没选的招和完整插槽收据见同目录 JSON。",
        "",
    ]
    records = []
    for no, a, b, lock in groups:
        parents = [engine.parent(a), engine.parent(b)]
        title = f"{no}_{a}×{b}" + ("" if lock is None else "_" + parents[lock]["id"][-3:] + "身体")
        imgs = [render(native(engine, p["id"]), engine.catalog, engine.rules)[0] for p in parents]
        plans = []
        seeds = TRIAL_SEEDS.get(no, SEEDS)
        for seed in seeds:
            plan = engine.assemble(parents, seed, body=lock)
            img, metrics = render(plan, engine.catalog, engine.rules)
            plans.append(plan)
            imgs.append(img)
            name = f"{title}_{seed}.png"
            if not boards_only:
                img.save(dest / name)
            records.append(
                {
                    "group": no,
                    "file": name,
                    "plan": plan,
                    "quality": metrics,
                    "sha256": hashlib.sha256(img.tobytes()).hexdigest() if boards_only else file_hash(dest / name),
                }
            )
        board = Image.new("RGB", (1720, 590), PAPER)
        d = ImageDraw.Draw(board)
        label(d, 30, 18, a + " × " + b, 35, bold=True)
        label(d, 30, 69, "静止姿势   /   原色部件   /   同尺度", 17, SECOND)
        label(d, 1430, 35, "融合试验   /   " + no, 23, ACCENT, True)
        common = min(min(310 / im.width, 364 / im.height) for im in imgs)
        for i, img in enumerate(imgs):
            x = 22 + i * 337
            d.rounded_rectangle((x, 107, x + 327, 570), radius=13, fill="#fffdf7", outline="#ced9cb")
            d.rectangle((x + 12, 122, x + 20, 142), fill=SECOND if i < 2 else ACCENT)
            label(
                d,
                x + 32,
                116,
                ("亲本 A    " + a, "亲本 B    " + b)[i] if i < 2 else f"种子   {seeds[i - 2]}",
                21,
                bold=True,
            )
            display = img.resize(
                (max(1, round(img.width * common)), max(1, round(img.height * common))),
                Image.Resampling.LANCZOS,
            )
            board.paste(display, (x + (327 - display.width) // 2, 154 + (356 - display.height) // 2), display)
            if i >= 2:
                plan = plans[i - 2]
                label(d, x + 14, 514, ("身体  " + (a, b)[plan["body"]]) + f"   ·   {plan['grade']} 档", 17)
                label(
                    d,
                    x + 14,
                    541,
                    " / ".join(plan["elements"]) + ("     可飞" if plan["can_fly"] else "     不能飞"),
                    16,
                    ACCENT,
                )
        board.save(dest / (title + ".png"))
        lines.extend(
            [
                f"## {no}　{a} × {b}" + ("" if lock is None else "（" + (a, b)[lock] + "身体）"),
                "",
                f"[亲本与三个结果]({title}.png)",
                "",
                "| 种子 | 身体 · 档 | 系 | 已装备（★专属） | 部件排除（缺少其一用 /） | 补招 | 被动 | 飞 |",
                "|---|---|---|---|---|---|---|---|",
            ]
        )
        for plan in plans:
            moves = "、".join(("★" if s in engine.unique else "") + s for s in plan["skills"])
            rejected = "；".join(
                s + "（" + "＋".join("/".join(clause) for clause in groups) + "）"
                for s, groups in plan["excluded"].items()
            )
            lines.append(
                f"| {plan['seed']} | {(a, b)[plan['body']]} · {plan['grade']} | {'＋'.join(plan['elements'])} | {moves} | {rejected or '无'} | {'、'.join(plan['fillers']) or '无'} | {plan['passive']}"
                + ("（体形补）" if plan["passive_fallback"] else "")
                + f" | {'是' if plan['can_fly'] else '否'} |"
            )
        lines.append("")
    (dest / "试验记录.md").write_text("\n".join(lines).rstrip() + "\n", encoding="utf8")
    save(dest / "组装记录.json", records)


def file_hash(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def provenance(engine):
    files = [
        ATLAS,
        RULES,
        ROOT / "config/items_v2.json",
        ROOT / "config/insect_rules.json",
        ROOT / "config/battle_rules.json",
    ]
    files += [ROOT / "ui/components/insect_motion.gd", ROOT / "art_work/insect_rigs_v3/097/make_horn.py"]
    files += sorted(Path(__file__).resolve().parent.glob("*.py"))
    files += sorted(PARTS.glob("*rig.json"))
    files += sorted({PARTS / p["file"] for s in engine.catalog.values() for p in s["pieces"].values()})
    files += sorted((ROOT / "docs/art/references").glob("0[1-3]*.png"))
    files += [ROOT / "assets/minigames/battle/fusion_samples/stag_rhino_head_joint.png"]
    save(
        REPORT / "生成记录.json",
        {
            "method": "使用现役 v3 原色透明切件做确定性仿射拼装；虚拟切图不修改原图。封面与图谱文字仅在报告。",
            "units": "rig pixels",
            "python": platform.python_version(),
            "pillow": version("Pillow"),
            "seed_set": {g[0]: TRIAL_SEEDS.get(g[0], SEEDS) for g in GROUPS},
            "groups": GROUPS,
            "source_sha256": {p.relative_to(ROOT).as_posix(): file_hash(p) for p in files},
        },
    )


if __name__ == "__main__":
    limit_batch()
    import argparse

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--only", choices=["atlas", "trials"])
    parser.add_argument("--round2", action="store_true", help="重出 01、07、08 的部件对照板")
    opt = parser.parse_args()
    if opt.round2:
        dest = ROOT / "reports/insect_fusion2_20261119/对比"
        make_trials(Fusion(), dest, [g for g in GROUPS if g[0] in ("01", "07", "08")], True)
        raise SystemExit
    engine = Fusion()
    if opt.only != "trials":
        atlas(engine)
    if opt.only != "atlas":
        make_trials(engine)
    provenance(engine)

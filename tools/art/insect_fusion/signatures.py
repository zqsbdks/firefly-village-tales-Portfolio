"""从 v3 名单与当期融合部件表重建特征标注；--check 只读，--report 绘制核对图。"""
import argparse
import json
import os
import re
import sys
from pathlib import Path
from threading import Timer

ROOT = Path(__file__).resolve().parents[3]
ROSTER = ROOT / "docs/gameplay/虫子名单_v3.json"
ATLAS = ROOT / "config/insect_fusion_parts.json"
OUTPUT = ROOT / "config/insect_fusion_signatures.json"
REPORT = ROOT / "reports/insect_signature_20261119"

# 每条规则匹配完整主描述（括号里的补充保留在输出中）。
# L*/W* 枚举该虫有原生件的同类槽；# 要求插头类型或标签相符。
RULES = (
    (r"头角", "H#头角"),
    (r"(?:超长)?胸角", "C#胸角"),
    (r".*(?:大颚|长颚|镰刀颚|钳状颚)", "head#大颚"),
    (r"毒颚", "head#毒牙"),
    (r"螯肢", "head#螯肢"),
    (r".*(?:晶石钳|捕捉钳|带刺弯钳)", "*#螯钳"),
    (r".*触角", "A#触须"),
    (r".*(?:镰刀前足|折刀前足|钩状前足|捕捉足)", "L1#捕捉足"),
    (r"铲状前足", "L1#挖掘足"),
    (r"超长前腿|带蹼前足", "L1"),
    (r"桨状后腿|桨腿|桨状游泳足", "L*#游泳足"),
    (r"极长后腿", "L*#跳跃足"),
    (r".*对(?:极长的腿|短足|足)|(?:高跷)?长腿|极长细腿|叶片腿", "L*"),
    (r".*鞘翅", "W1#鞘翅"),
    (r"后翅尾突", "W2"),
    (r"退化成刺的翅", "W*#退化翅"),
    (r"透明翅|乌黑宽翅|蕾丝网翅|透明网翅|网状翅脉|金丝翅脉|短翅", "W*"),
    (r".*(?:尾须一对|尾丝|尾针|尾钳|尾叉|剑尾|蝎尾状尾节|产卵器|毒针)", "T#尾件"),
    (r".*(?:口吻|口器|长喙|鸟喙状口|口针|前眼|复眼|金眼|状头|尖头|橙褐头)", "head"),
    (r"长脖子", "head#长颈"),
    (r".*前伸头突", "head#头突"),
    (r"长眼柄|柄眼", "head#柄眼"),
    (r"头顶的碟子", "head#头碟"),
    (r".*(?:腹部|肚子|状身体|前胸|细腰|前胸假眼斑|前胸大盾|分节背甲|宽板背甲)", "body"),
    (r"头盾长刺", "head"),
)

# 看过相应骨架与切件后记录；空槽的理由必须明确写出“不参与”。
# 以原文作键，避免名单调整顺序后把旧判断套给别的描述。
MANUAL = {
    "005": {
        "岩块背壳": ("body W1", "胸背板和鞘翅都画成棱角分明的岩块，合起来覆盖背面。"),
        "发光裂纹": ("body head W1 L1 L2 L3", "胸背、头壳、鞘翅和三对足的腿节均可见橙亮裂隙。"),
    },
    "006": {
        "鞘翅边缘的蓝色狐火": ("W1", "蓝焰直接画在鞘翅外缘，膜质后翅没有火纹。"),
        "尾端狐尾状光焰": ("T", "腹端原图经尾部掩膜切出数束蓝焰，融合表将其登记为尾件。"),
    },
    "009": {"透明盾边": ("body W1", "前胸侧缘和左右鞘翅的外缘都有浅色透明宽边。")},
    "010": {"满身长刺": ("body W1 L1 L2 L3", "胸背板和鞘翅上立着长棘，三对足也各有一排尖刺。")},
    "014": {"推着的粪球": ("", "不参与。粪球有单独的 prop 切图，骨架未挂接，融合表也没有原生道具插头。")},
    "018": {
        "提琴形扁平翅边": ("W1", "外扩的提琴腰线在鞘翅轮廓上，后翅是薄膜。"),
        "细长头胸": ("head body", "长头在 head，带侧瘤的窄前胸在 body；两件共同组成头胸轮廓。"),
    },
    "020": {"白色圆背": ("body W1", "白色前胸背板与圆弧鞘翅衔接，共同形成浅色圆背。")},
    "023": {"发光的尾节": ("body", "黄绿色发光带画在腹片末端；该虫没有独立尾件。")},
    "024": {
        "蓝光脉络": ("body head W1", "胸、腹、额面和鞘翅都画有分叉的蓝色光纹。"),
        "垂下的光珠丝": ("", "不参与。光珠串有独立 prop 切图，骨架备注为未挂接，融合表无对应插头。"),
    },
    "027": {"细长腿和触角": ("L1 L2 L3 A", "原文并列两种器官；三对细长步足和一对分节触角分别挂接。")},
    "029": {"枯叶形合翅": ("W1 W2", "叶脉和斑点在前后翅反面；只有合翅露出枯叶面才可计入，当前背面静姿看不到。")},
    "030": {
        "冰花翅缘": ("W1 W2", "前翅和后翅的外缘都画有白色冰晶与蓝白雪花。"),
        "飘落的霜粉": ("", "不参与。翅上有固定雪花纹，空中飘落的粉粒没有独立骨架部件。"),
    },
    "031": {"雌蛾的退化小翅": ("", "不参与。骨架注明画的是雄蛾，前后翅均为完整宽翅，未提供雌蛾的小翅。")},
    "032": {"尾端毛刷": ("body", "扇形毛刷连在腹片底端，没有分出尾部插头。")},
    "034": {
        "弯月斑": ("W1", "黄色弯月画在前翅中部，后翅为细长的飘带形。"),
        "飘带长尾": ("W2", "长尾是后翅外缘延伸出的飘带，腹部末端没有丝带。"),
    },
    "035": {"帐篷形毛翅": ("W1", "骨架将左右毛质前翅斜搭在背上形成屋脊，后翅收在下方。")},
    "039": {"竖立的翅": ("", "不参与。骨架注明整图将两对翅平摊，现有部件的静姿无法表现竖立这个特征。")},
    "040": {"不透明褐翅": ("W1", "深褐色斑块铺满前翅；后翅浅黄透光。")},
    "041": {"背后的金色蜕壳光环": ("D", "环形金壳有独立 prop 图，融合部件表已将它登记在饰件 D。")},
    "042": {"头顶带小球的突起": ("C", "小球与分枝柄原从前胸背板拆出，融合表将此件挂在胸角 C。")},
    "044": {"盾形背": ("body W1", "前胸盾片构成前宽的盾肩，左右半鞘翅闭合成尖尾轮廓。")},
    "045": {"齿轮状背冠": ("body", "齿轮轮廓直接画在胸背板前端，和胸部共用切图。")},
    "047": {"长呼吸管": ("T", "细长管按骨架的腹末接点挂接，融合表将腹末延伸件登记在 T。")},
    "048": {"极长的划水腿": ("L2 L3", "中、后足都是细长的水面支腿；前足短而粗，未列入。")},
    "049": {"船形白背": ("body W1", "乳白色胸腹甲和闭合前翅一起形成船形脊背。")},
    "050": {"龟甲纹背": ("body W1", "胸背板和半鞘翅均有金边分隔的绿色龟甲格纹。")},
    "052": {"西瓜子形宽翅": ("W1", "覆在背上的卵形前翅外缘像瓜子；后翅是浅色扇形膜片。")},
    "053": {
        "闪电纹翅": ("W1", "亮黄折线画在深色前翅上，后翅只有细脉。"),
        "颈部毛鬃": ("body", "环绕颈后的尖束毛鬃画在胸背板上，头片不带毛束。"),
    },
    "054": {"叶状宽翅": ("W1", "褐色前翅有叶形尖缘与叶脉，后翅为扇形膜片。")},
    "059": {"驼背": ("body", "弓起的前胸背板与隆起的分节腹片同属身体插头。")},
    "061": {"花瓣状腿": ("L2 L3", "中、后足有向两侧展开的粉白花瓣叶突；前足切件是粉色折刀。")},
    "072": {"花粉篮": ("L3", "黄色花粉团和篮状毛边画在后足胫节上，前、中足没有粉团。")},
    "073": {"厚绒毛": ("body head L1 L2 L3", "胸腹和脸覆盖黑黄绒毛，三对足的腿节也画有厚毛束。")},
    "079": {"银色鳞片": ("body head", "银灰叠鳞画在胸腹背板及头壳上；尾丝是光滑的独立件。")},
    "082": {"触肢": ("A", "骨架把脸下毛茸茸的短触肢挂在 antenna，融合槽为 A；螯牙随头。")},
    "083": {"触肢": ("A", "黑黄相间的细触肢是 antenna 图件，独立于头部的钩形螯肢。")},
    "085": {"鞭状长腿": ("L1", "只有第一对足细长如鞭，后三对步足均粗壮分节。")},
    "086": {"触肢": ("A", "头前细长、微弯的触肢使用 antenna 图件；粗大的钳状颚随头。")},
    "090": {"卷成盘": ("", "不参与。骨架由多节躯干与步足组成，卷盘是全身动作，没有单独可换的卷盘件。")},
    "091": {"卷球背甲": ("body", "前后两组覆瓦状背甲都属身体；此项指名背甲，可见甲片是核对对象。")},
    "092": {"马蹄形背甲": ("head body", "原头胸甲沿面甲掩膜分给头与身体，两块互补后才有完整马蹄形。")},
    "099": {"倒刺": ("body L1 L2 L3", "胸腹片边缘有成列向后的尖刺，三对足外侧也有倒向枝刺。")},
    "100": {"两侧游泳叶": ("body", "两侧游泳叶与前后躯干画成一片，末端扇形尾件另属 T。")},
}


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def available(row):
    """以插槽的 native 指向为准，包括后续表版本里的改名或空槽。"""
    result = {}
    for slot, socket in row["slots"].items():
        plug = row["plugs"].get(socket["native"])
        if plug and plug["pieces"] and all(k in row["pieces"] for k in plug["pieces"]):
            result[slot] = plug
    return result


def match_slots(description, plugs):
    subject = re.sub(r"（[^（）]*）", "", description)
    matches = []
    for pattern, selector in RULES:
        if not re.fullmatch(pattern, subject):
            continue
        name, _, tag = selector.partition("#")
        slots = [slot for slot, plug in plugs.items()
                 if (slot == name or (name.endswith("*") and slot.startswith(name[:-1])))
                 and (not tag or tag == plug["type"] or tag in plug["tags"])]
        if slots:
            matches.append(slots)
    if len(matches) != 1:
        raise ValueError(f"需看图判断：{description}，候选 {matches}")
    return matches[0]


def build(roster, catalog):
    species = {}
    for insect in roster:
        no = insect["no"]
        key = "insect_v3_" + no
        row = catalog[key]
        if row["name"] != insect["name"]:
            raise ValueError(f"{key} 名单与部件表虫名不同")
        plugs = available(row)
        entries = []
        for desc in insect["parts"]:
            if desc in MANUAL.get(no, {}):
                slots, note = MANUAL[no][desc]
                entries.append({"说明": desc, "slots": slots.split(), "how": "manual", "note": note})
            else:
                entries.append({"说明": desc, "slots": match_slots(desc, plugs), "how": "auto"})
        species[key] = entries
    return {"version": 1, "species": species}


def validate(data, roster, catalog):
    species = data["species"]
    ids = {"insect_v3_" + insect["no"] for insect in roster}
    if len(roster) != 100 or len(ids) != 100 or set(species) != ids or set(catalog) != ids:
        raise ValueError("名单、部件表、特征表必须覆盖相同的 100 个不同编号")
    for insect in roster:
        key = "insect_v3_" + insect["no"]
        row = catalog[key]
        plugs = available(row)
        entries = species[key]
        if [e["说明"] for e in entries] != insect["parts"]:
            raise ValueError(f"{key} 遗漏、调序或改写了原文")
        for entry in entries:
            slots, how, note = entry["slots"], entry["how"], entry.get("note", "")
            if how not in ("auto", "manual") or (how == "manual" and not note.strip()):
                raise ValueError(f"{key} 标注来源或手工理由无效：{entry}")
            if not isinstance(slots, list) or len(set(slots)) != len(slots) or set(slots) - plugs.keys():
                raise ValueError(f"{key} 插槽重复、缺失或没有原生部件：{entry}")
            if not slots and (how != "manual" or "不参与" not in note):
                raise ValueError(f"{key} 空特征须注明不参与评分：{entry}")
            for slot in slots:
                for piece in plugs[slot]["pieces"]:
                    path = ROOT / Path(row["rig"]).parent / row["pieces"][piece]["file"]
                    if not path.is_file():
                        raise ValueError(f"{key} {slot} 缺少切图 {path}")
    if data != build(roster, catalog):
        raise ValueError("已存标注与当前规则或手工审阅记录不一致，请复核并重建")


def native_layers(row):
    """按登记的骨架变换拼原生背面，保留每层所属槽，供逐项上色。"""
    from fusion_data import render_part
    from PIL import Image

    layers = []
    for slot, plug in available(row).items():
        if plug["hidden_rest"]:
            continue
        for key in plug["pieces"]:
            spec = row["pieces"][key]
            z = spec["layer_order"]
            pair = plug["paired"] or key.startswith("foreclaw") or (slot == "head" and key.startswith("mandible"))
            for side in (1, -1) if pair else (1,):
                x, y = spec["at"]
                tile, (left, top) = render_part(spec, (side * x, y), 1, side)
                box = tile.getbbox()
                if box:
                    layers.append((z, slot, tile.crop(box), (left + box[0], top + box[1])))
    left = min(at[0] for _, _, _, at in layers)
    top = min(at[1] for _, _, _, at in layers)
    width = max(at[0] + tile.width for _, _, tile, at in layers) - left
    height = max(at[1] + tile.height for _, _, tile, at in layers) - top
    base = Image.new("RGBA", (width, height))
    ordered = []
    for _, slot, tile, (x, y) in sorted(layers, key=lambda layer: layer[0]):
        at = (x - left, y - top)
        base.alpha_composite(tile, at)
        ordered.append((slot, tile.getchannel("A"), at))
    return base, ordered


def marked(base, layers, slots):
    from PIL import Image, ImageChops, ImageFilter
    mask = Image.new("L", base.size)
    for slot, alpha, at in layers:
        mask.paste(255 if slot in slots else 0, at, alpha)
    # 二色描边保住细触角、足尖；遮在上层下面的部分不染色。
    tinted = Image.composite(Image.new("RGBA", base.size, "#ff4271"), base,
                             mask.point(lambda a: round(a * 0.43)))
    tinted.putalpha(base.getchannel("A"))
    edge = ImageChops.subtract(mask, mask.filter(ImageFilter.MinFilter(5)))
    return Image.composite(Image.new("RGBA", base.size, "#c90047"), tinted, edge)


def draw_fit(canvas, img, x, y, w, h):
    from PIL import Image
    scale = min(w / img.width, h / img.height)
    img = img.resize((max(1, round(img.width * scale)), max(1, round(img.height * scale))),
                     Image.Resampling.LANCZOS)
    canvas.paste(img, (x + (w - img.width) // 2, y + (h - img.height) // 2), img)


def slot_text(slots):
    legs = [int(s[1:]) for s in slots if s.startswith("L")]
    if len(legs) > 3 and legs == list(range(legs[0], legs[-1] + 1)):
        return " · ".join([s for s in slots if not s.startswith("L")] + [f"L{legs[0]}–L{legs[-1]}"])
    return " · ".join(slots)


def report(species, catalog):
    from PIL import Image, ImageDraw
    from study import font
    from fusion_data import texture

    dest = REPORT / "总览"
    dest.mkdir(parents=True, exist_ok=True)
    ink, muted, accent = "#182d30", "#506669", "#ae1d48"

    def title(draw, xy, value, size, color=ink, bold=False):
        draw.text(xy, value, font=font(size, bold), fill=color)

    keys = sorted(species)
    for start in range(0, len(keys), 4):
        page = Image.new("RGB", (1720, 1260), "#eef1ed")
        d = ImageDraw.Draw(page)
        title(d, (28, 16), "虫子特征部位", 36, bold=True)
        title(d, (292, 29), "原图对照   /   每幅骨架仅标一项，玫红色为对应的可见部件", 21, muted)
        title(d, (1525, 25), f"{start // 4 + 1:02d}  /  25", 24, muted)
        for i, key in enumerate(keys[start:start + 4]):
            y = 80 + 293 * i
            row, entries = catalog[key], species[key]
            d.rounded_rectangle((20, y, 1700, y + 279), 12, fill="#fffdf7")
            title(d, (38, y + 8), key[-3:] + "   " + row["name"], 26, bold=True)
            with Image.open((ROOT / row["rig"]).with_name(key + "_rig_whole.png")) as src:
                img = src.convert("RGBA")
                draw_fit(page, img.crop(img.getbbox()), 35, y + 49, 225, 216)
            d.line((280, y + 15, 280, y + 264), fill="#c5cdca", width=2)
            if not entries:
                title(d, (318, y + 115), "名单中没有特征描述", 23, muted)
                continue
            base, layers = native_layers(row)
            cw = min(680, 1404 // len(entries))
            for j, entry in enumerate(entries):
                x = 300 + cw * j
                slots = entry["slots"]
                w = min(270, cw // 2 - 10)
                draw_fit(page, marked(base, layers, slots), x, y + 18, w, 244)
                tx = x + w + 12
                title(d, (tx, y + 49), "手工判断" if entry["how"] == "manual" else "自动对应", 17, muted)
                desc = entry["说明"]
                line = ""
                ty = y + 83
                for char in desc:
                    if d.textlength(line + char, font=font(22, True)) > cw - w - 25:
                        title(d, (tx, ty), line, 22, bold=True)
                        line = ""
                        ty += 29
                    line += char
                title(d, (tx, ty), line, 22, bold=True)
                title(d, (tx, ty + 39), slot_text(slots) or "不参与评分", 18, accent)
                if key.endswith("029") and entry["说明"] == "枯叶形合翅":
                    title(d, (tx, ty + 70), "叶纹在翅反面", 16, muted)
                plugs = available(row)
                for slot in slots:
                    if plugs[slot]["hidden_rest"]:
                        img = texture(row["pieces"][plugs[slot]["pieces"][0]])
                        draw_fit(page, img.crop(img.getbbox()), tx, ty + 69, 54, 42)
                        title(d, (tx + 60, ty + 74), slot + " 静姿隐藏", 15, muted)
        page.save(dest / f"{start+1:03d}-{start+4:03d}.png")

    rows = [(k, e) for k in keys for e in species[k] if e["how"] == "manual"]
    sheet = Image.new("RGB", (1810, 128 + 54 * len(rows)), "#fffdf7")
    d = ImageDraw.Draw(sheet)
    title(d, (26, 16), f"手工判断清单   /   {len(rows)} 项", 34, bold=True)
    for x, label in zip((26, 228, 530, 845), ("虫种", "名单原文", "判定插槽", "看图依据")):
        title(d, (x, 79), label, 20, muted, True)
    for i, (key, e) in enumerate(rows):
        y = 120 + 54 * i
        if i % 2 == 0:
            d.rectangle((0, y - 4, sheet.width, y + 49), fill="#eef1ed")
        for x, s, color in [(26, key[-3:] + "  " + catalog[key]["name"], ink),
                            (228, e["说明"], ink), (530, slot_text(e["slots"]) or "不参与评分", accent),
                            (845, e["note"], ink)]:
            title(d, (x, y + 7), s, 21, color)
    sheet.save(REPORT / "手工判断清单.png")



def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--check", action="store_true")
    group.add_argument("--report", action="store_true")
    args = parser.parse_args()
    roster = read(ROSTER)["insects"]
    catalog = read(ATLAS)["species"]
    data = read(OUTPUT) if args.check or args.report else build(roster, catalog)
    validate(data, roster, catalog)
    if args.report:
        report(data["species"], catalog)
    elif not args.check:
        OUTPUT.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    species = data["species"]
    manual = [catalog[k]["name"] for k, es in species.items() if any(e["how"] == "manual" for e in es)]
    auto = sum(bool(es) and all(e["how"] == "auto" for e in es) for es in species.values())
    entries = [e for es in species.values() for e in es]
    print(f"{len(species)} 种，纯自动 {auto}，含手工 {len(manual)}，空名单 {sum(not es for es in species.values())}。")
    print(f"{len(entries)} 项，自动 {sum(e['how'] == 'auto' for e in entries)}，"
          f"手工 {sum(e['how'] == 'manual' for e in entries)}，不参与 {sum(not e['slots'] for e in entries)}。")
    print("手工审阅：" + "、".join(manual))


if __name__ == "__main__":
    timer = Timer(300, lambda: os._exit(124))
    timer.daemon = True
    timer.start()
    try:
        main()
    except (KeyError, TypeError, ValueError, OSError) as exc:
        sys.exit(f"特征标注失败：{exc}")

"""Illustrate the human-reviewed orientation ledger and measure the next drawing canvases."""
from PIL import Image, ImageDraw
from assemble import Fusion
from fusion_data import PARTS, REPORT37, read, texture
from study import font, padded

PASS = "合格（俯视）"
LEDGER = REPORT37 / "头部朝向清单.md"


def anatomy(row, key):
    piece = row["pieces"]["head"]
    source = PARTS/(key+"_rig_head.png")
    return source if source.exists() else PARTS/piece["file"], PARTS/piece["file"], PARTS/(key+"_rig_whole.png")


def link(path):
    return f"[{path.name}](../../assets/items/insect_parts_v3/{path.name})"


def illustrate():
    engine = Fusion()
    rows = [s.strip("|").strip().split(" | ") for s in LEDGER.read_text("utf8").splitlines() if s.startswith("| 0") or s.startswith("| 100 ")]
    assert [int(r[0]) for r in rows] == list(range(1, 101))
    sheet = Image.new("RGB", (5*390, 20*147+54), "#f4f3ed")
    d = ImageDraw.Draw(sheet)
    d.text((12,10), "头部朝向普查     每格从左到右为原始头图（或共图）、实际头部取区、整只原图。红框标出待重画项。", font=font(24,True), fill="#233d35")
    specs = ["# 网页版 ChatGPT 头部重画规格", "",
             "画面上方是前方，下方接颈。相机垂直看头顶，复眼朝两侧，口面朝地面；仅保留本虫可从前缘看见的口器。保留写实版原色、纹理和侧眼特征。逐项上传该行整只参考及三张固定美术参考；整只也有问题时只参考颜色、比例及身体。", "",
             "尺寸和坐标均为源 PNG 像素，原点在左上。新画布与当前有效图框同尺寸；新图只画独立头件，原有独立触角、颚、角继续由各自插槽挂接。颈口中心是交稿定位点；颈口宽是希望在该点留下的实色截宽。头宽按现用头的实色包围盒保留，重画后再实测。带长眼柄的头按原插头宽限制颈口。", "",
             "| 编号 · 名字 | 画布 | 新颈口中心 / 目标宽 | 目标头宽 | 原插头实色点 / 宽（源图框内） | 接收身体颈口（骨架单位） | 朝向与纠错 | 整只参考 | 新 PNG 文件名 |",
             "|---|---|---|---:|---|---:|---|---|---|"]
    for i, (number, name, verdict, whole_verdict, reason, *_links) in enumerate(rows):
        key = f"insect_v3_{number}"
        row = engine.catalog[key]
        assert row["name"] == name
        src, active, whole = anatomy(row, key)
        piece = row["pieces"]["head"]
        face = texture(piece)
        x, y = i%5*390, 52+i//5*147
        bad = verdict != PASS
        d.rounded_rectangle((x+2,y+2,x+388,y+145),5,fill="white",outline="#b32634" if bad else "#c8d2cb",width=3 if bad else 1)
        d.text((x+7,y+4),f"{number}  {name}    {verdict}",font=font(16,True),fill="#8a2330" if bad else "#26483a")
        with Image.open(src) as raw, Image.open(whole) as reference:
            for j,img in enumerate((raw,face,reference)):
                img = img.convert("RGBA")
                thumb,_ = padded(img.crop(img.getbbox()), (119,111))
                sheet.paste(thumb,(x+5+j*128+(122-thumb.width)//2,y+27+(112-thumb.height)//2),thumb)
        if whole_verdict != PASS:
            d.rectangle((x+260,y+25,x+384,y+141),outline="#b32634",width=2)
        if bad:
            w,h = face.size
            box = face.getchannel("A").point(lambda a: 255 if a >= 48 else 0).getbbox()
            width = box[2]-box[0]
            plug = round(piece["width"]/piece["scale"],1)
            target = max(2,round(min(width*engine.rules["neck_fit"]["neck_to_face"],plug)))
            guidance = "口器从前缘向上伸，后缘收为颈口。" if verdict == "口器朝向身体" else "显露头顶，两眼朝侧方，口唇收向腹面。"
            if not (PARTS/(key+"_rig_head.png")).exists() or active.name != key+"_rig_head.png":
                guidance += " 单独交头件，保留原共图或修边件作来源。"
            specs.append(f"| {number} · {name} | {w}×{h} | ({w//2}, {round((h-1)*.9)}) / {target} | {width} | "
                         f"{tuple(piece['contact'])} / {plug} | {row['slots']['head']['width']:.2f} | {guidance}{reason} | "
                         f"{link(whole)}（{whole_verdict}） | `{key}_rig_head_dorsal.png` |")
    sheet.save(REPORT37/"头部朝向总览.png")
    (REPORT37/"头部重画规格.md").write_text("\n".join(specs)+"\n",encoding="utf8")


if __name__ == "__main__":
    illustrate()

"""Publish the native layer catalogue, including the wings concealed at rest."""
from PIL import Image, ImageDraw

from assemble import Fusion
from dorsal import catalog_layers
from fusion_data import REPORT37, render_part, slot_order
from render import render
from study import font, padded


TITLES = ["步足与前螯", "尾部附属", "腹部", "胸与颈片", "头与头角",
          "口器与大颚", "触角", "所有翅（后翅先画）", "翅基片"]


def paste_fit(page, tile, rect):
    x, y, w, h = rect
    thumb, _ = padded(tile, (w, h))
    page.paste(thumb, (x + (w-thumb.width)//2, y + (h-thumb.height)//2), thumb)


def overview(engine):
    width, height = 382, 149
    sheet = Image.new("RGB", (width*10+16, height*10+124), "#e6eae5")
    d = ImageDraw.Draw(sheet)
    d.text((18, 5), "100 种虫的背面图层", font=font(32, True), fill="#203b34")
    d.text((18, 52), "每格左侧为原生静姿，右侧九格按层单独放大。灰格为空层，虚线标出静姿下被前翅收起的后翅。", font=font(21), fill="#385b50")
    d.text((18, 87), "     ".join(f"{i+1}  {name}" for i, name in enumerate(TITLES)), font=font(19, True), fill="#385b50")
    table = ["# 100 种虫部件图层总表", "",
             "逐行列出原生切件。顺序为原生右件的绘制编号，镜像左件紧随其后。借用栏显示可飞翅装在非昆虫背部时的实际层。空受口没有图件。", "",
             "| 编号 · 虫名 | 插槽 | 插头类型 | 图件 | 原生层 | 层内角色 | 原生顺序 | 借用层 |",
             "|---|---|---|---|---:|---|---:|---:|"]
    for index, (key, row) in enumerate(engine.catalog.items()):
        catalog_layers(row, engine.rules)
        parent = engine.parent(key)
        plan = engine.assemble([parent, parent], 0, locks=dict.fromkeys(row["slots"], 0), version=3, profile=1.0)
        stack, joints = [], []
        whole, audit = render(plan, engine.catalog, engine.rules, joints, layer_stack=stack)
        x, y = 8 + (index%10)*width, 118 + (index//10)*height
        d.rounded_rectangle((x,y,x+width-3,y+height-3), 7, fill="white")
        d.text((x+6, y+2), f"{key[-3:]}  {row['name']}", font=font(14, True), fill="#203b34")
        paste_fit(sheet, whole, (x+4,y+28,86,110))
        by_role = {}
        hidden_levels = set()
        for role, order, tile, pos in stack:
            by_role.setdefault(role, []).append((order, tile, pos))
        # Hidden hindwings have real recipes but no pixels in the complete resting image.
        left = min(at[0]+tile.getbbox()[0] for _,_,tile,at in stack)
        top = min(at[1]+tile.getbbox()[1] for _,_,tile,at in stack)
        ox, oy = left+audit["origin"][0], top+audit["origin"][1]
        for slot, name, spec, at, factor, paired in joints:
            if name == "collar" or not row["plugs"][slot]["hidden_rest"]:
                continue
            hidden_levels.add(spec["layer"])
            for side in ((1,-1) if paired else (1,)):
                tile, pos = render_part(spec, (ox+side*at[0],oy+at[1]), factor, side)
                by_role.setdefault(spec["layer_role"], []).append((spec["dorsal_z"]+int(side<0), tile, pos))
        for i, group in enumerate(engine.rules["dorsal_layers"]):
            cells = sorted((item for r in group for item in by_role.get(r, [])), key=lambda item:item[0])
            u, v = x+94+(i%5)*57, y+23+(i//5)*61
            d.rectangle((u,v,u+54,v+58), fill="#f6f8f5" if cells else "#e8ebe8")
            d.text((u+2,v),str(i+1),font=font(10),fill="#496557")
            if cells:
                bounds = [(a[0]+b[0],a[1]+b[1],a[0]+b[2],a[1]+b[3])
                          for _,tile,a in cells if (b := tile.getbbox())]
                left, top = min(b[0] for b in bounds), min(b[1] for b in bounds)
                layer = Image.new("RGBA", (max(b[2] for b in bounds)-left,max(b[3] for b in bounds)-top))
                for _,tile,(tx,ty) in cells:
                    layer.alpha_composite(tile,(tx-left,ty-top))
                paste_fit(sheet,layer,(u+3,v+10,49,46))
            if i+1 in hidden_levels:
                for dash in range(2,52,6):
                    d.line((u+dash,v+58,u+dash+3,v+58),fill="#7f623c")
        for slot in sorted(row["plugs"], key=slot_order):
            plug = row["plugs"][slot]
            for name in plug["pieces"]:
                p = row["pieces"][name]
                borrowed = "8" if slot in ("W1","W2") and plug["can_fly"] else "—"
                table.append(f"| {key[-3:]} · {row['name']} | {slot} | {plug['type']} | {name} | "
                             f"{p['layer']} | {p['layer_role']} | {p['layer_order']} | {borrowed} |")
    REPORT37.mkdir(parents=True,exist_ok=True)
    sheet.save(REPORT37/"百种虫逐种拆层.png")
    (REPORT37/"100种虫部件图层总表.md").write_text("\n".join(table)+"\n",encoding="utf8")


if __name__ == "__main__":
    overview(Fusion())

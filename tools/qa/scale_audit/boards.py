"""按一个共同标尺排版。只有整图压缩副本可以整体缩小。"""
import math
from copy import copy
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

from measure import ROOT, OUT, fmt, sprite, table

INK="#263a37"
GREEN="#315749"
MUTED="#596a63"
PAPER="#faf7ef"
GRID="#dddccf"
BASE="#899c89"


@lru_cache(None)
def font(size):
    return ImageFont.truetype(str(ROOT/"assets/ChineseFont.ttc"),size)


def wrap(draw,text,width,size):
    lines=[]
    line=""
    for c in text:
        if line and draw.textlength(line+c,font=font(size))>width:
            lines.append(line)
            line=""
        line+=c
    return lines+[line]


def figure(im,title,path,external):
    (OUT/"图").mkdir(exist_ok=True)
    external.mkdir(parents=True,exist_ok=True)
    im.save(external/(path+".png"),optimize=False)
    # 按整张缩放，不会改变同排角色、家具与格线之间的比例。
    preview=im
    dest=OUT/"图"/(path+".jpg")
    while True:
        for quality in (89,79,68):
            preview.save(dest,quality=quality,optimize=True,subsampling=1)
            if dest.stat().st_size<1_000_000:
                return
        preview=preview.resize((round(preview.width*.86),round(preview.height*.86)),Image.Resampling.LANCZOS)


def art(i,w,h):
    im=sprite(i.path,i.box,False,i.angle,i.recipe).crop(i.bbox)
    return im.resize((max(1,round(w)),max(1,round(h))),Image.Resampling.LANCZOS)


def paste(im,i,x,y,tiles,size=None):
    w,h=size or i.tiles
    pic=art(i,w*tiles,h*tiles)
    im.paste(pic,(round(x-pic.width/2),round(y-pic.height)),pic)


def ref_people(inv):
    return [next(i for i in inv.items.values() if i.group=="人物" and x in i.path)
            for x in ("/asakura_masaomi/","/hamano_konagi/")]


def board(title,items,refs,external,slug):
    # 逐行装箱，不为塞进固定槽位把房子、树或人缩小。
    tile=42
    width=1500
    margin=30
    refwidth=155
    name_size=16
    metric_size=15
    scratch=ImageDraw.Draw(Image.new("RGB",(1,1)))
    rows=[]
    row=[]
    used=0
    for i in items:
        w,h=i.tiles
        cell=max(120,math.ceil(w*tile+22))
        if cell>width-2*margin-refwidth:
            width=cell+2*margin+refwidth
        if row and used+cell>width-2*margin-refwidth:
            rows.append(row)
            row=[]
            used=0
        lines=wrap(scratch,i.name,cell-10,name_size)
        row.append((i,cell,lines))
        used+=cell
    if row:
        rows.append(row)
    heights=[int(max([i.tiles[1] for i in refs]+[i.tiles[1] for i,_,_ in row])*tile)+34 for row in rows]
    labels=[max(2,max(len(lines) for _,_,lines in row))*21+32 for row in rows]
    h=125+sum(a+b+14 for a,b in zip(heights,labels))+25
    im=Image.new("RGB",(width,h),PAPER)
    dr=ImageDraw.Draw(im)
    dr.rectangle((0,0,width,96),fill=GREEN)
    dr.text((margin,13),title,font=font(31),fill="white")
    dr.text((margin,59),"每格 16 世界单位　｜　每行左起为成人、小孩　｜　标签为可见宽 × 高（格）",font=font(18),fill="#e4eee2")
    y=108
    for row,height,lab in zip(rows,heights,labels):
        foot=y+height
        for xx in range(margin,width-margin+1,tile):
            dr.line((xx,y,xx,foot+8),fill=GRID)
        for yy in range(foot,y-1,-tile):
            dr.line((margin,yy,width-margin,yy),fill=GRID)
        dr.line((margin,foot,width-margin,foot),fill=BASE,width=2)
        x=margin
        for j,r in enumerate(refs):
            cx=x+34+j*65
            paste(im,r,cx,foot,tile)
            dr.text((cx,foot+8),["成人","小孩"][j],anchor="mt",font=font(name_size),fill=GREEN)
            dr.text((cx,foot+30),f"{r.tiles[1]:.2f} 高",anchor="mt",font=font(14),fill=MUTED)
        x+=refwidth
        for item,cell,lines in row:
            cx=x+cell/2
            paste(im,item,cx,foot,tile)
            for j,line in enumerate(lines):
                dr.text((cx,foot+7+j*21),line,anchor="mt",font=font(name_size),fill=INK)
            w,h=item.tiles
            dr.text((cx,foot+9+len(lines)*21),f"{w:.2f} × {h:.2f}",anchor="mt",font=font(metric_size),fill=MUTED)
            x+=cell
        y=foot+lab+14
    figure(im,title,slug,external)


def bedroom(inv,external):
    # 同一套家具、同一间 12×7 格卧室，人物不缩放。房间来自直央房间的尺寸与墙地材质。
    all_items=list(inv.items.values())
    def pick(group, names):
        return next(i for name in names for i in all_items if i.group==group and i.name==name)
    adult=ref_people(inv)[0]
    x=0
    furniture=[
        ("木床",pick("床",["木床"]),(2.25,4.75),(1.05,2.15),(1.45,2.65)),
        ("衣柜",pick("柜",["衣柜"]),(5.0,2.4),(1.25,1.95),(1.55,2.35)),
        ("书架",pick("书架",["书架"]),(7.35,2.4),(1.00,1.88),(1.35,2.25)),
        ("写字桌",pick("桌",["书桌","圆矮桌","矮桌"]),(9.4,4.15),(1.32,.92),(1.62,1.12)),
        ("椅子",pick("椅凳",["学生椅","木椅"]),(9.25,5.05),(.53,1.00),(.73,1.22)),
        ("房门",pick("门",["障子·正面·关"]),(2.10,1.30),(.95,2.12),(1.16,2.42)),
        ("窗",pick("窗",["障子窗","玻璃格子窗"]),(9.85,.88),(1.32,.93),(1.62,1.10)),
        ("成年人",adult,(5.75,5.19),adult.tiles,adult.tiles),
    ]
    table("卧室对比参数",("物件","明细编号","锚点格","现实宽格","现实高格","放大宽格","放大高格","宽倍率","高倍率"),
          ((n,i.uid,str(at),*map(fmt,a),*map(fmt,b),fmt(b[0]/a[0]),fmt(b[1]/a[1])) for n,i,at,a,b in furniture))
    tile=59
    pad=38
    panel=12*tile
    width=panel*2+pad*3
    im=Image.new("RGB",(width,740),PAPER)
    dr=ImageDraw.Draw(im)
    dr.text((pad,19),"同一间卧室，两套比例",font=font(34),fill=INK)
    dr.text((pad,68),"朝仓家二楼 · 直央房间的 12 × 7 格平面　｜　人、镜头、锚点与素材相同",font=font(19),fill=MUTED)
    for j,caption in enumerate(("现实比例草案","星露谷式放大草案")):
        left=pad+j*(panel+pad)
        dr.text((left,108),caption,font=font(25),fill=GREEN)
        y=226
        ground=Image.open(ROOT/"assets/map_format/interior/floor_tatami_mat.png").convert("RGB").resize((tile*4,tile*4))
        room=Image.new("RGB",(panel,tile*7))
        for gx in range(0,panel,ground.width):
            for gy in range(0,room.height,ground.height):
                room.paste(ground,(gx,gy))
        im.paste(room,(left,y))
        wall=Image.open(ROOT/"assets/map_format/interior/wall_washi.png").convert("RGB").resize((tile,round(tile*2.4)))
        for gx in range(12):
            im.paste(wall,(left+gx*tile,y-tile))
        for k in range(13):
            xx=left+k*tile
            dr.line((xx,y+round(1.4*tile),xx,y+7*tile),fill="#ac9e75")
        for k in range(2,8):
            dr.line((left,y+k*tile,left+panel,y+k*tile),fill="#ac9e75")
        for n,i,at,a,b in sorted(furniture,key=lambda row:row[2][1]):
            paste(im,i,left+at[0]*tile,y+at[1]*tile,tile,(a,b)[j])
        dr.rectangle((left,y+7*tile+12,left+panel,y+7*tile+60),fill="#ebe9db")
        line=("床 1.05 × 2.15 格　｜　门 0.95 × 2.12 格" if j==0 else "床 1.45 × 2.65 格　｜　门 1.16 × 2.42 格")
        dr.text((left+12,y+7*tile+22),line,font=font(18),fill=INK)
    dr.text((pad,712),"成人按 1.70 米作现实换算。格线用于读宽和投影长度；各物件的两轴倍率见《卧室对比参数》。",font=font(17),fill=MUTED)
    figure(im,"卧室对比","卧室两种比例",external)


def elevations(inv,external):
    buildings={i.path:i for i in inv.items.values() if i.group=="建筑"}
    crops={p:set() for p in buildings}
    for i in inv.items.values():
        if i.path in buildings and i.group in ("门","窗") and i.box:
            crops[i.path].add((i.group,i.box))
    cellw,cellh,cols=310,235,4
    canvas=Image.new("RGB",(cellw*cols,100+cellh*math.ceil(len(buildings)/cols)),PAPER)
    draw=ImageDraw.Draw(canvas)
    draw.rectangle((0,0,canvas.width,84),fill=GREEN)
    draw.text((20,8),"建筑立面门窗定位",font=font(31),fill="white")
    draw.text((20,51),"红框为门，蓝框为窗或透光区。每栋按幅面缩放，实际比例见建筑全家福。",font=font(17),fill="white")
    for j,(p,i) in enumerate(sorted(buildings.items(),key=lambda row:row[1].name)):
        with Image.open(ROOT/p) as src:
            thumb=src.convert("RGBA")
        original=thumb.size
        thumb.thumbnail((cellw-20,cellh-42),Image.Resampling.LANCZOS)
        left=j%cols*cellw+(cellw-thumb.width)//2
        top=92+j//cols*cellh+cellh-38-thumb.height
        canvas.paste(thumb,(left,top),thumb)
        for group,(l,t,r,b) in sorted(crops[p]):
            sx,sy=thumb.width/original[0],thumb.height/original[1]
            draw.rectangle((left+l*sx,top+t*sy,left+r*sx,top+b*sy),outline="#cd392c" if group=="门" else "#0867ac",width=2)
        draw.text((j%cols*cellw+cellw//2,top+thumb.height+3),i.name,anchor="mt",font=font(16),fill=INK)
    figure(canvas,"建筑立面","建筑门窗定位",external)


def render(inv,external):
    groups={}
    for i in inv.items.values():
        groups.setdefault(i.group,[]).append(i)
    refs=ref_people(inv)
    titles={}
    for group,items in sorted(groups.items()):
        items.sort(key=lambda i:(i.sub,i.name,i.path,i.box))
        titles[group]="全家福_"+group
        board(group+"　｜　比例全家福",items,refs,external,titles[group])
    picks={"人物":"女主角","门":"障子·正面·关","窗":"障子窗","床":"木床","柜":"衣柜","书架":"书架",
           "可砍树":"杉树","建筑":"主角的家","灯具":"落地灯","动物":"奶牛·走路","装饰树":"樟树","冰箱":"电冰箱",
           "设备":"小竹笼","被褥":"单人被褥","椅凳":"学生椅","水族馆鱼":"灯盲鱼"}
    representatives=[]
    for g in dict.fromkeys([*picks,*groups]):
        arr=groups[g]
        arr=sorted(arr,key=lambda i:i.tiles[1])
        chosen=copy(next((i for i in arr if i.name==picks.get(g)),arr[len(arr)//2]))
        chosen.name=g+" · "+chosen.name
        representatives.append(chosen)
    board("各类代表并排　｜　统一世界比例",representatives,refs,external,"各类代表并排")
    bedroom(inv,external)
    elevations(inv,external)
    files=["各类代表并排","卧室两种比例","建筑门窗定位",*titles.values()]
    (external/"图册索引.md").write_text("# 高清比例图册\n\n"+"\n".join(f"- [{k}]({k}.png)" for k in files)+"\n",encoding="utf-8")
    return titles

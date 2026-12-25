"""可切换版本与依附建筑的动态层。目录枚举只用于核对明确的加载约定。"""
from collections import Counter, defaultdict
from pathlib import Path

import math
from measure import ROOT, config, data, facts, fmt, gd_const, image_size, pair, read, re, table, visible


def details(inv):
    parts=data("assets/map_world/spring/motion/motion.json")
    pin=data("assets/map_world/ambience/house_pinwheels.json")["houses"]
    for house in list(inv.items.values()):
        if house.group!="建筑":
            continue
        stem=Path(house.path).stem
        for p in parts.get(stem,{}).get("parts",[]):
            kind=p["kind"]
            if kind in ("smoke","fire"):
                continue
            cat="建筑附件"
            path=p.get("tex",f"assets/map_world/spring/motion/{stem}__{p['name']}.png").replace("{季节}","spring").removeprefix("res://")
            sub= p.get("type",kind)
            if kind=="cat":
                cat,sub,path="动物","屋顶猫","assets/map_world/ambience/cat_01.png"
            if kind=="closed":
                cat,sub="门","打烊整面"+{"drop":"卷帘","split":"对开门板","slide_left":"拉门"}.get(p.get("slide"),"门板")
            if not (ROOT/path).is_file():
                continue
            for area,n in house.physical.items():
                inv.add(cat,sub,house.name+"·"+p["part"],path,source="house_motion.gd／motion.json",scale=house.scale,
                        area=area,count=n,block="随母建筑",pos="母图像素 "+str(p.get("box",p.get("foot"))),tag=house.uid,
                        condition="按营业、天气及时段切换" if kind=="closed" else "建筑附件")
        for k,wheel in enumerate(pin.get(stem,[]),1):
            for season in ("spring","summer","autumn","winter"):
                rule=wheel[season]
                path=f"assets/map_world/ambience/pinwheel_blades_{wheel['blade']}.png"
                # 房子底图源坐标中的宽度，再乘房子自己的缩放。
                s=house.scale[0]*rule["width"]/image_size(path)[0]
                for area,n in house.physical.items():
                    inv.add("建筑附件","纸风车",house.name+f"·风车{k}·"+season,path,source="house_pinwheels.json",
                            area=area,count=n,block="随母建筑",scale=(s,s),pos="母图轴心 "+str(rule["hub"]),condition="互斥季节："+season)
                    stick="assets/map_world/ambience/pinwheel_stick.png"
                    dx,dy=[a-b for a,b in zip(rule["hub"],rule["foot"])]
                    factor=math.hypot(dx,dy)/image_size(stick)[1]
                    inv.add("建筑附件","纸风车杆",house.name+f"·风车杆{k}·"+season,stick,source="house_pinwheel.gd",
                            area=area,count=n,block="随母建筑",scale=tuple(v*factor for v in house.scale),angle=round(math.degrees(math.atan2(dx,-dy)),2),
                            pos="母图脚底 "+str(rule["foot"]),condition="互斥季节："+season)
    ambience(inv)
    arts=config("festival_booths")
    festivals=config("villagers")["festivals"]
    for fid,rotations in arts["booths"].items():
        for year,v in rotations.items():
            d=festivals[fid]["annual_display"][year]
            inv.add("节日道具","年度节目展台",v["name"],v["texture"],source="festival_booths.json／farm.gd._festival_booth_mark",
                    area=d["area"],count=1,pos=str(d["rect"]),node=fid,block="依会场布局",condition="年度变体"+year)
    for fid,v in arts["venue_booths"].items():
        inv.add("节日道具","分会场展台",festivals[fid]["name"]+"·展台",v["texture"],source="festival_booths.json.venue_booths",
                area=v["area"],count=1,pos=str(v["foot_tile"]),node=fid,block="依会场布局",condition="启用替代会场")
    marks={"bait_fresh":"新诱饵","bait_ready":"成熟诱饵","trap_set":"陷阱杯","trap_ready":"有虫陷阱杯","hollow_mark":"树洞",
           "log":"朽木","log_snow":"积雪朽木","leaf_pile_spring":"春夏落叶堆","leaf_pile_autumn":"秋季落叶堆","leaf_pile_winter":"冬季落叶堆"}
    for k,name in marks.items():
        inv.add("地面互动对象","捕虫痕迹",name,f"assets/map_world/marks/{k}.png",source="farm.gd._draw_mark",
                area="户外调查点／玩家布设处",block="依附点位",condition="调查、诱饵或陷阱状态")


def ambience(inv):
    src=read("tools/art/map_format/map_ambience.gd")
    wheels=gd_const(src,"PINWHEEL_HOUSES")
    shrines=gd_const(src,"JIZO")
    flags=gd_const(src,"NOBORI")
    carps=gd_const(src,"KOINOBORI_HOUSES")
    placements=defaultdict(list)
    for row in inv.places:
        if row[8]=="地图场景": placements[row[0]].append(row)
    collision=facts()
    base="assets/map_world/ambience/"
    for obj in list(inv.items.values()):
        stem=Path(obj.path).stem
        if stem not in {*wheels,*shrines,*flags,*carps,"prop_水车"}: continue
        width=image_size(obj.path)[0]*obj.scale[0]
        extras=[]
        for k in range(2 if stem in wheels else 3 if stem in shrines else 0):
            dx,dy=(width*.42+k*7,5+k*3) if stem in wheels else ((k-1)*7,4+k%2*2)
            extras.extend([(dx,dy,"pinwheel_stick","路边风车杆",.25),(dx,dy,f"pinwheel_blades_{k%3+1}","路边风车叶",.25)])
        if stem in carps:
            for k,n in (("pole","杆"),("black","黑鲤"),("red","红鲤"),("blue","蓝鲤")):
                extras.append((-width*.5-35,3,"koinobori_"+k,"鲤鱼旗·"+n,.25))
        for j,k in enumerate(flags.get(stem,[])):
            dx=width*.5+7 if j else -width*.5-7
            cloth="nobori_cloth_"+str(k)
            extras.extend([(dx,4,"nobori_pole","店头竖旗杆",.25),(dx,4,cloth,"店头竖旗布",.25*54/image_size(base+cloth+".png")[0])])
        for row in placements[obj.uid]:
            area=row[1]
            x,y=[float(v)*16 for v in row[3].split(",")]
            f=collision[area]["facts"]
            w,h=f["size"]
            for dx,dy,k,name,s in extras:
                px,py=(x+dx)/16,(y+dy)/16
                if not (0<=px<w and 0<=py<h) or f["blocked"][math.floor(py)*w+math.floor(px)]: continue
                inv.add("建筑附件","门前装饰",name,base+k+".png",scale=(s,s),source="map_ambience.gd._place_props／_free",area=area,
                        count=1,pos=pair((px,py)),node=row[2],block="0格",condition="春季" if "koinobori" in k else "固定")
            if stem=="prop_水车":
                for k,n in (("frame","支架"),("wheel","轮子"),("front","前柱")):
                    inv.add("户外景物","水车", "水车·"+n,base+"waterwheel_"+k+".png",scale=obj.scale,source="map_ambience.gd._waterwheel",
                            area=area,count=1,pos=row[3],node=row[2],block="随母件",condition="动态水车替换件")

def appendix(inv):
    """把替换贴图和登记覆盖单列，避免四季虚增实例。"""
    rows=[]
    for i in inv.items.values():
        if "/spring/" not in i.path:
            continue
        for season in ("summer","autumn","winter"):
            p=i.path.replace("/spring/","/"+season+"/")
            if not (ROOT/p).is_file():
                continue
            w,h=image_size(p)
            if i.box and (i.box[2]>w or i.box[3]>h):
                raise ValueError(f"换季裁框越界 {p} {i.box}")
            l,t,r,b=visible(p,i.box,False,i.angle,i.recipe)
            rows.append((i.uid,season,p,pair((w,h)),pair(((r-l)*i.scale[0]/16,(b-t)*i.scale[1]/16)),
                         "沿用母件点位",str(i.box)))
    table("四季替换",("明细编号","季节","图","源像素","有效宽高格","实例","图内裁框"),rows)
    cute=[]
    for i in inv.items.values():
        if "/insect_v3/" not in i.path: continue
        p=i.path.replace("/insect_v3/","/insect_v3_cute/")
        if not (ROOT/p).is_file(): continue
        l,t,r,b=visible(p,i.box,False,i.angle,i.recipe)
        w,h=(r-l)*i.scale[0]/16,(b-t)*i.scale[1]/16
        cute.append((i.uid,i.name,i.sub,p,pair(image_size(p)),pair(i.scale),fmt(w),fmt(h),fmt(h/(114/64)),"沿用同一入口和点位"))
    table("虫子可爱版替换",("编号","名称","用途","文件","源像素","世界缩放","宽格","高格","高比成人","位置关系"),cute)
    used=defaultdict(list)
    for i in inv.items.values():
        used[i.path].append(i.uid)
    registered=[]
    for key,row in config("art_variants")["objects"].items():
        for v in row["variants"]:
            p=v.get("path","").removeprefix("res://")
            if not p or not (ROOT/p).is_file():
                continue
            registered.append((key,v["usage"],v.get("stage",""),v.get("season","any"),p,pair(image_size(p)),pair(v["canvas_px"]),
                               str(v.get("display_px","")),",".join(used.get(p,[]))))
    table("美术登记交叉索引",("登记对象","用途","阶段","季节","文件","全图像素","帧画布像素","显式显示框","陈列明细编号"),registered)
    bugs=data("tools/qa/catch_audit/catch_table.json")["insects"]
    shown=defaultdict(set)
    for i in inv.items.values():
        if i.group=="地图虫子": shown[i.name].add(i.sub)
        if i.group=="展柜展品" and i.sub=="虫厅": shown[i.name].add("博物馆·捐赠")
    table("虫种与地图表现",("编号","虫种","世界绘制入口","实际获取途径及地图"),(
        (b["id"],b["name"],"、".join(sorted(shown[b["name"]])),
         "；".join(w["label"]+" "+"、".join(w["maps"]) for w in b["ways"])) for b in bugs))
    return len(rows),len(registered)

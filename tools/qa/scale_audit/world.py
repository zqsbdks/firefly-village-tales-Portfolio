"""农场升级、遗迹修复、四季采集与室内铺装的入口。"""
from collections import Counter
from pathlib import Path

from maps import facade
from measure import ROOT, config, data, gd_const, image_size, pair, read


def more(inv):
    variants=[
        ("主角的家","主角的家·旧","assets/map_world/spring/house_主角的家_旧.png",.25,(-0.,0.),"住宅0级"),
        ("旧温室","修复温室","assets/map_farm/spring/house_tiles_greenhouse.png",.25*736/576,(-288,-320),"修复后"),
    ]
    # 保留实际场景上的脚底与 offset，不把画布对齐差记到门窗尺寸里。
    from measure import parse_scene,scene_res,vec
    sc=parse_scene("tools/art/farm_formal/farm_formal_graybox.tscn")
    for old,name,path,s,offset,state in variants:
        base=next(i for i in inv.items.values() if i.group=="建筑" and i.name==old and i.source=="地图场景")
        node=next(n for n in sc["nodes"] if scene_res(sc,n["props"].get("texture"),"Texture2D")==base.path)
        xy=vec(node["props"].get("position"),(0,0))
        fields=dict(node["props"])
        if old=="旧温室":
            fields["offset"]=f"Vector2({offset[0]}, {offset[1]})"
        item=inv.add("建筑","建筑外观",name,path,scale=(s,s),source="farm.gd._sync_farmhouse／_sync_greenhouse_art",
                     area="farm",count=1,node=node["name"],pos=str([v/16 for v in xy]),block="沿用"+base.uid,condition=state)
        facade(inv,item,fields,"farm",node["name"],xy,{})
    for rid,e in gd_const(read("runtime/main_story.gd"),"RUINS").items():
        name=e["name"]
        ground=e.get("ground",False)
        stem=("ruin_" if ground else "later_")+"惊蛰宫"+name
        p="assets/map_world/spring/"+stem+".png"
        if not (ROOT/p).is_file():
            continue
        cells=e["cells"]
        left=min(r[0] for r in cells)
        right=max(r[0]+r[2] for r in cells)
        foot=((left+right)*8,max(r[1]+r[3] for r in cells)*16)
        i=inv.add("户外景物" if ground else "建筑","遗迹地表" if ground else "殿宇","惊蛰宫"+name,p,
                  source="main_story.gd.RUINS／farm.gd._build_ruin_art",area="misake",count=1,
                  block="沿用原地图；区域 "+str(cells),pos=str(cells),node=rid,condition="修复前" if ground else "修复后")
        if not ground:
            w,h=image_size(p)
            facade(inv,i,{"offset":f"Vector2({-w/2}, {-h})","centered":"false"},"misake",rid,foot,{})
    points=gd_const(read("runtime/clear_farm_map.gd"),"NEW_FORAGE_SPOTS")
    for e in config("items_v2")["items"].values():
        if e.get("cls")=="forage" and "forage" in e and e.get("map"):
            areas={v[0] for v in points.values()} & set(e["forage"]["areas"])
            if areas:
                inv.add("野外采集物","季节采集",e["name"],e["map"],source="game_config.gd.forage_today／farm.gd._draw_forage",
                        area="、".join(sorted(areas)),block="0格",condition="按日、点位与季节刷新")
    defs=read("tools/art/map_format/map_defs.gd")
    labels={e["id"]:e["name"] for k in ("WALLPAPERS","INDOOR_FLOORS") for e in gd_const(defs,k)}
    for mid in inv.map_names:
        p=ROOT/f"tools/art/map_grid/layouts/{mid}.json"
        if not p.is_file():
            continue
        for room in data(p).get("rooms",[]):
            for key,sub in (("wall","墙纸"),("floor","地板")):
                stem=room.get(key,"")
                path=f"assets/map_format/interior/{stem}.png"
                if not stem or not (ROOT/path).is_file():
                    continue
                w,h=image_size(path)
                box=(0,0,min(w,64),min(h,192 if key=="wall" else 64))
                inv.add("地面与墙面",sub,labels.get(stem,stem),path,box=box,source="室内布局.rooms／map_defs.gd",
                        area=mid,count=1,pos=str(room["rect"]),node=room["name"],block="随墙体／地表",
                        condition="房间采用一次，图示一个铺装单元")

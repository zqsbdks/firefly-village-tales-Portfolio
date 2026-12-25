"""由游戏状态创建的家具、门、节日布置、障碍和掉落。"""
from collections import defaultdict
from pathlib import Path

from measure import ROOT, classify, config, data, gd_const, image_size, pair, read


def homes(inv,items):
    rules=config("game_rules")
    switches=config("furniture_interact")
    layouts=config("home_layouts")
    art=gd_const(read("ui/clear_farm/area_view.gd"),"HOME_DECOR_ART")
    catalog={v["rid"]:v for v in items["items"].values() if v["cls"] in ("furniture","decor")}
    catalog.update(rules["EXTRA_DECOR"])
    catalog_source=read("runtime/item_catalog.gd")
    for rid,name in gd_const(catalog_source,"KEEPSAKE_DECOR").items():
        catalog[rid]={"name":name,"map":f"assets/items/keepsake/{rid}_map.png"}
    battle=gd_const(read("runtime/game_config.gd"),"BATTLE_DECOR")
    for rid,name in gd_const(catalog_source,"BATTLE_DECOR").items():
        catalog[rid]={**battle[rid],"name":name}
    index=data("assets/items/index.json")["files"]
    for rid,e in catalog.items():
        path=e.get("map","")
        if rid in art:
            path="assets/map_interior/"+art[rid]+".png"
        if not path:
            path=next(("assets/items/"+f["file"] for f in index if f.get("item")==e["name"] and
                       f.get("sheet","").startswith("ii_") and f["kind"]=="placed" and f["use"]=="map"),"")
        if not path:
            continue
        name=e["name"]
        group,sub=classify(name,path,indoor=True)
        layer=e.get("layer","")
        size=e.get("size",[1,1])
        if "size" not in e and e.get("cls")=="furniture":
            size=next((s for words,s in rules["DECOR_SIZE_WORDS"] if any(w in name for w in words)),[1,1])
        no_block=(rid in rules["DECOR_RUG_IDS"] or rid in rules["DECOR_WALL_IDS"] or
                  layer in ("贴地","墙面","吊挂","门面","桌面摆设","家具表面") or (not layer and "毯" in name))
        outside=e.get("outdoor",False) or e.get("place")=="outdoor" or e.get("cls")=="decor" and "style" not in e
        area="farm" if outside else "home、home_2f"
        for direction in (("down","up","left","right") if e.get("dirs",1)>=4 else ("down",)):
            p=path.replace("_down_map","_"+direction+"_map")
            size_dir=size[::-1] if direction in ("left","right") else size
            block="占"+pair(size_dir)+("格，挡0格" if no_block else "格并挡路")
            label=name+{"down":"","up":"·背向","left":"·左向","right":"·右向"}[direction]
            item=inv.add(group,sub,label,p,source="game_config.gd／area_view.gd",area=area,block=block,
                         condition="玩家摆放",note=rid)
            if direction=="down":
                for level,layout in layouts.items():
                    for default in layout["defaults"]:
                        if default[0]==rid:
                            inv.add(group,sub,label,p,source=item.source,area="home·"+level,count=1,block=block,
                                    pos=",".join(map(str,default[1:3])),node=rid,condition="住宅等级方案（互斥）",note=rid)
            sw=switches["items"].get(rid)
            if sw:
                state="off" if sw.get("base","on")=="on" else "on"
                alt=p[:-4]+"_"+state+".png"
                if (ROOT/alt).is_file():
                    inv.add(group,sub,label+("·关" if state=="off" else "·开"),alt,source="furniture_switch.gd",
                            area=area,block=block,condition="开关状态",note=rid)
    for level,layout in layouts.items():
        for stove in layout["stoves"]:
            kind=stove["name"]
            stem={"灶台":"home_stove_"+str(min(int(level),2)),"烤箱":"home_oven","甜品台":"home_dessert"}[kind]
            rect=stove["rect"]
            for s in [stem]+(["home_counter_"+str(min(3,max(2,rect[2])))] if kind!="灶台" else []):
                inv.add("设备","厨房",kind if s==stem else "空台面","assets/map_interior/upgrade/"+s+".png",
                        source="area_view.gd.home_props",area="home·"+level,count=1,pos=str(rect[:2]),block="占"+pair(rect[2:])+"格",
                        condition="住宅等级方案（互斥），按厨具安装状态")
        if "tv" in layout:
            for s in ("","_on"):
                inv.add("电视","壁挂","壁挂电视"+("·开" if s else "·关"),"assets/map_interior/f_tv_home"+s+".png",
                        source="area_view.gd._wall_tv_art",area="home·"+level,count=1,pos="互动框世界单位 "+str(layout["tv"]),
                        block="墙面，挡0格",condition="住宅等级及开关方案（互斥）")
    spouses=config("spouse_rooms")
    for who,things in spouses["people"].items():
        for i,(e,rect) in enumerate(zip(things,spouses["slots"]),1):
            p=f"assets/map_interior/upgrade/sp_{who[4:]}_{i}.png"
            if (ROOT/p).is_file():
                name=e["name"]
                inv.add(*classify(name,p,indoor=True),name,p,source="spouse_rooms.json／area_view.gd",
                        area="home",count=1,pos=str(rect[:2]),block="占"+pair(rect[2:])+"格并挡路",
                        condition="配偶房："+who+"，槽位空闲")
    boxes=read("runtime/insect_boxes.gd")
    kinds,tiers=gd_const(boxes,"KINDS"),gd_const(boxes,"TIERS")
    for p in sorted((ROOT/"assets/items/insect_boxes").glob("*_map.png")):
        kind=p.stem.split("_")[2]
        tier=tiers["s" if kind=="old" else p.stem.split("_")[3]]
        name=("" if kind=="old" else tier["name"])+kinds[kind]["name"]
        inv.add("设备","虫箱",name,p.relative_to(ROOT).as_posix(),
                source="game_config.gd._decor／insect_boxes.gd",area="home、home_2f、farm",
                block="占"+pair(tier["size"])+"格并挡路",
                condition="放置虫箱")


def doors_and_fests(inv):
    door_cfg=config("bedroom_doors")
    deco=config("bedroom_door_decor")["doors"]
    styles={"shoji":"障子","fusuma":"隔扇","plank":"木板门","panel":"洋式木门","bath":"浴室门","onsenglass":"汤屋玻璃门"}
    for section in ("doors","free"):
        for area,doors in door_cfg[section].items():
            for d in doors:
                kind=styles.get(d["style"],d["style"])+("·正面" if d["face"]=="front" else "·侧面")
                cells=d["cells"]
                pos=str(cells)
                block="门禁"+str(len(cells))+"格" if section=="doors" else "通行"+str(len(cells))+"格"
                for i,state in enumerate(("关","半开","开")):
                    p=f"assets/map_interior/doors/{d['style']}_{d['face']}_{i}.png"
                    inv.add("门",kind,kind+"·"+state,p,source="bedroom_doors.json／bedroom_door.gd",area=area,
                            count=1,node=d["room"],pos=pos,block=block,condition="室内门·"+state)
                if section=="doors" and (g:=deco.get(area+"|"+d["key"])):
                    inv.add("门饰",g["mount"],g["name"],g["texture"],source="bedroom_door_decor.json",area=area,
                            count=1,node=d["room"],pos=pos,block="随门",condition="闭合挂载，随门运动")
    decor=config("festival_decor")
    art=config("festival_decor_art")["art"]
    for fest,pieces in decor["festivals"].items():
        for p in pieces:
            k=p["kind"]
            if k not in art or p["map"] in decor["skip_maps"]:
                continue
            kind=decor["kinds"][k]
            inv.add("节日道具",kind["name"],kind["name"],art[k],source="festival_decor.json／farm.gd",
                    area=p["map"],count=1,node=p["name"],pos=str(p["at"]),block="占"+pair(p["rect"][2:])+("格并挡路" if kind.get("blocks") else "格，挡0格"),
                    tag=str(p["rect"]),condition=fest)
            if k=="banquet_table":
                inv.add("节日道具","宴席坐垫","宴席坐垫","assets/map_interior/seating/banquet_cushion.png",
                        source="farm.gd.CUSHIONS",area=p["map"],count=8,node=p["name"],pos="随宴桌 "+str(p["at"]),
                        block="挡0格",condition=fest)
    p="assets/opening/layers/bus_bus_right.png"
    inv.add("公交车","客车","到站小巴",p,source="opening_village.gd._bus_stop",area="bus_stop",
            count=1,block="过场，无独立静态挡格",condition="开场到站一次")
    inv.add("门","车门","小巴车门",p,source="opening_village.gd.BUS_DOOR",box=(280,112,372,290),
            area="bus_stop",count=1,block="随车",pos="车身内",condition="开场到站一次")
    panes={"侧窗":[(55,122,122,183),(132,122,200,183),(209,122,277,183),(381,121,461,183)],
           "车门玻璃":[(293,133,320,198),(332,133,360,198)],
           "风挡":[(456,68,497,171),(24,84,42,171)]}
    for kind,boxes in panes.items():
        for n,box in enumerate(boxes,1):
            inv.add("窗","公交"+kind,"小巴"+kind+str(n),p,box=box,source="开场小巴原图·人工玻璃外接框",
                    area="bus_stop",count=1,block="随车",pos="车身像素 "+str(box),condition="开场到站一次")


def wild(inv,items):
    wo=config("world_objects")
    loc=data("config/localization/world.json")["entries"]
    catalog=data("assets/clear_farm/standard_v1/catalog.json")["assets"]
    variants=config("art_variants")["objects"]
    layouts={p.stem:data(p) for p in sorted((ROOT/"tools/art/map_grid/layouts").glob("*.json")) if p.stem in inv.map_names}
    by_zone=defaultdict(set)
    for mid,layout in layouts.items():
        for z in layout.get("debris_zones",[]):
            by_zone[z["kind"]].add(mid)
    by_zone.update(farm_start={"farm"},farm={"farm"},pasture={"farm"},planted={"farm"},wild={m for m,l in layouts.items() if l.get("wood")},
                   old_mine={"九曲旧矿·按矿层生成"},trial={"试炼矿洞"})
    def where(zones):
        return "、".join(sorted(set().union(*(by_zone.get(z,{z}) for z in zones))))
    def path_for(art):
        if art in catalog:
            return catalog[art]["path"]
        return next((v["path"] for v in variants.get("scenery:"+art.removeprefix("scenery:"),{}).get("variants",[]) if v["usage"]=="map"),"")
    for specie,v in wo["wild_species"].items():
        for state,label in (("sprout","芽"),("sapling","树苗"),("young","幼树"),("stump","树桩")):
            path=f"assets/map_world/spring/wildtree_{v['art']}_{state}.png"
            inv.add("可砍树",label,loc[v["name"]]["zh"]+"·"+label,path,source="world_objects.json／farm.gd._wild_stage_art",
                    area=where(["farm","wild"]),block="0格" if state=="sprout" else "树脚1格",condition="按存档生长或砍伐")
    fixed=set()
    for mid,layout in layouts.items():
        for obs in layout.get("big_obstacles",[]):
            k=obs["kind"]
            v=wo["objects"][k]
            path=path_for(v["art"][0])
            fixed.add(k)
            inv.add("大型障碍",k,loc[v["name"]]["zh"],path,source="布局.big_obstacles／world_objects.json",area=mid,
                    count=1,node=str(obs["n"]),pos=str(obs["cell"]),block=pair(v["size"])+"格",condition="清除前")
            for x,y,a,*offset in obs.get("walls",[]):
                p=path_for(a)
                if p:
                    inv.add("大型障碍","围墙",{"hedge":"密灌木","wall_rock":"岩墙"}.get(a,a),p,source="布局.big_obstacles.walls",
                            area=mid,count=1,pos=f"{x},{y}",block="1格",tag=str(offset),condition="固定")
            if "chest" in obs:
                for state,word in (("closed","关"),("open","开")):
                    p=path_for("old_chest_"+state)
                    if p:
                        inv.add("大型障碍","旧宝箱","旧宝箱·"+word,p,source="布局.big_obstacles.chest",area=mid,
                                count=1,pos=str(obs["chest"]["cell"]),block="宝箱格",condition="互斥·"+word)
    drops=defaultdict(set)
    for k,v in wo["objects"].items():
        if v.get("how")=="tool":
            for it,*_ in v.get("drops",[]):
                drops[it].update(v["where"])
        if v.get("how")=="mine" or k in fixed or k in ("tree_stump","sapling","tree","tree_sprout","tree_young","fruit_tree","tree_shake"):
            continue
        for a in v["art"]:
            path=path_for(a)
            if path:
                name=loc.get(v["name"],{}).get("zh",k)
                inv.add("石头" if "mine" in k or k in ("pebble","flip_slab") else "地面互动对象",
                        k,name,path,source="world_objects.json／场景图册",area=where(v["where"]),
                        block="脚下1格" if v.get("blocks") else "0格",condition="开局／按点位或日刷新")
    for v in wo["wild_species"].values():
        drops[v["seed"]].update(["wild","farm"])
    by_id={v["rid"]:(k,v) for k,v in items["items"].items()}
    for rid,zones in drops.items():
        key,e=by_id.get(rid,(rid,items["items"].get(rid,{})))
        p=e.get("icon",f"assets/items/icon/{key}_icon.png")
        if (ROOT/p).is_file():
            w,h=image_size(p)
            inv.add("地上掉落物","工具掉落",e["name"],p,scale=(9/w,9/h),source="game_session.gd._tool_drop／farm.gd.DROP_ICON",
                    area=where(zones),block="0格",condition="掉落前为0；每堆最多画4件")

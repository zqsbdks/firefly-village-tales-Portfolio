"""角色站姿、可见动物、虫子和作物，从绘制入口与物品索引取图。"""
from collections import defaultdict

from measure import ROOT, config, data, gd_const, image_size, read


def people(inv):
    cfg=config("character_heights")
    village=config("villagers")
    for who,stand in cfg["stand_src"].items():
        person=village["people"].get("npc."+who,{})
        hero=who.startswith("protagonist")
        if not hero and not person:
            continue
        stage=cfg["life_stage"].get(who,"成年人")
        factor=max(.5,min(1.3,cfg["adult_src"]*cfg["tiers"].get(stage,1)*cfg["personal"].get(who,1)/stand))
        name=person.get("name","女主角" if "female" in who else "男主角")
        folder="assets/characters/"+who+"/"
        maps={village["places"][r["place"]]["area"] for r in person.get("rules",[])
              if r["place"] in village["places"]} - {""}
        area="全玩家可达区域" if hero else "、".join(sorted(maps))
        path=folder+("walk_body.png" if hero else "walk.png")
        # 主角 idle 是第一行第 4 格；村民静止帧见 npc_sprite._walk_frame。
        col=3 if hero else 0
        inv.add("人物","主角" if hero else stage,name,path,box=(col*96,0,(col+1)*96,128),
                scale=(factor/4,)*2,recipe="主角分层" if hero else "",source="character_heights.json／npc_sprite.gd／prop.gd",
                block="移动角色",area=area,condition="每人一个角色，按日程移动" if not hero else "二选一",
                note=f"身高基准实测 {stand:g} 源像素，目标 {stand*factor:.2f}；全轮廓含帽发")


def creatures(inv, items):
    for section,names in (("livestock",("鸡","奶牛","绵羊")),("pets",("三花猫","柴犬"))):
        for name in names:
            art=items[section][name]["art"]
            for kind,pose in (("walk","走路"),("act","动作")):
                w,h=art[kind+"_cell"]
                inv.add("动物",name,name+"·"+pose,art[kind],box=(0,0,w,h),source="farm_creature_art.gd",
                        block="活动实体",area="farm、barn、barn_big" if section=="livestock" else "farm",
                        condition="领养或购入／按存档")
    sparrows=data("assets/ui/title/sprites/sprites.json")["sparrow"]
    areas=gd_const(read("runtime/clear_world.gd"),"AREAS")
    bird_src=read("tools/art/map_format/map_ambience.gd")
    allowed=set(gd_const(bird_src,"SPARROW_TAGS"))
    sparrow_maps=sorted(a for a,v in areas.items() if a in inv.map_names and allowed.intersection(v.get("tags",[]))
                        and not v.get("interior") and not v.get("roof") and "coast" not in v.get("tags",[]))
    gull_maps=sorted(a for a,v in areas.items() if a in inv.map_names and "coast" in v.get("tags",[]))
    for row,h,label in ((0,7,"落地"),(1,8,"飞行")):
        x,y,w,b=sparrows[row][0]
        inv.add("动物","野鸟","麻雀·"+label,"assets/ui/title/sprites/sparrow.png",box=(x,y,x+w,y+b),
                scale=(h/b,)*2,source="map_ambience.gd._sprite",block="0格",area="、".join(sparrow_maps),condition="动态，麻雀上限4")
    path="assets/map_world/ambience/gull.png"
    w,h=image_size(path)
    for col,label in ((0,"飞行"),(4,"落地")):
        inv.add("动物","野鸟","海鸥·"+label,path,box=(col*w//6,0,(col+1)*w//6,h),source="map_ambience.gd",
                block="0格",area="、".join(gull_maps),condition="有海岸线时动态，飞行上限3、停栖上限4")
    catch=data("tools/qa/catch_audit/catch_table.json")
    for bug in catch["insects"]:
        e=items["items"][bug["id"]]
        for way in bug["ways"]:
            mode=way["key"]
            if mode not in ("net","lamp","grass"):
                continue
            s=.8 if mode=="lamp" else 1
            inv.add("地图虫子",{"net":"捕虫点","lamp":"诱虫灯","grass":"割草惊飞"}[mode],e["name"],e["map"],
                    scale=(s/4,)*2,source="farm.gd._insect_map_visual",area="、".join(way["maps"]),block="0格",
                    condition="符合地点、季节和时段后随机出现")
    idx=defaultdict(list)
    for f in data("assets/items/index.json")["files"]:
        idx[f.get("item")].append(f)
    stages=gd_const(read("runtime/item_catalog.gd"),"CROP_STAGES")
    names=dict(zip(stages,("种子","幼苗","半熟","成熟","枯萎")))
    for key,e in items["items"].items():
        if "crop" in e:
            growth=sorted((f for f in idx[e["name"]] if f["kind"]=="crop_stages"),key=lambda f:f["n"])
            for i,stage in enumerate(stages):
                path="assets/items/"+growth[i]["file"] if i<len(growth) else e["map"]
                inv.add("作物",names[stage],e["name"]+"·"+names[stage],path,source="item_catalog.gd.CROP_STAGES／farm.gd._draw_crop",
                        block="种植1格",area="farm、greenhouse",condition="播种后按阶段切换")
        if e.get("tree_art"):
            prefix=e["tree_art"].removesuffix("_stages")
            for family in ("ftree_stages","ftree_seasons"):
                for path in sorted((ROOT/"assets/items"/family).glob(prefix+"_*_map_*.png")):
                    stage=path.stem.split("_map_")[-1]
                    labels={"sprout":"芽","sapling":"树苗","young":"幼树","young_winter":"冬季幼树","stump":"树桩",
                            "spring":"春成树","summer":"夏成树","autumn":"秋成树","winter":"冬成树","normal":"常绿成树","snow":"积雪成树"}
                    inv.add("果树",labels.get(stage,stage),e["name"].removesuffix("树苗")+"·"+labels.get(stage,stage),path.relative_to(ROOT).as_posix(),
                            source="farm_creature_art.gd.tree_texture",area="farm",block="种植中心1格",condition="玩家种植／阶段、季节互斥")
        if e["cls"] in ("machine","equipment","chest"):
            for f in idx[e["name"]]:
                if f["kind"]=="machine" and f["use"].startswith("map_") or f["kind"]=="placed" and f["use"]=="map":
                    state={"map":"","map_empty":"·空闲","map_working":"·运转","map_done":"·完成"}.get(f["use"],"·"+f["use"])
                    inv.add("设备",e["name"],e["name"]+state,"assets/items/"+f["file"],source="item_catalog.gd.art_record",
                            area="farm",block="设备放置格",condition="玩家摆放／空闲或运转")

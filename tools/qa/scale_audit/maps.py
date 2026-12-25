"""正式场景的摆放、相机前世界尺寸、逐格碰撞及立面部件。"""
import hashlib
import math
from collections import Counter
from pathlib import Path

from facades import annotations
from measure import (ROOT, MapRules, classify, config, data, facts, fmt, image_size,
                     nums, pair, parse_scene, read, re, scene_res, tile_cells, vec)

FACADE_DOORS, FACADE_WINDOWS = annotations()


def rectangle(x, y, w, h):
    return {(i, j) for j in range(y,y+h) for i in range(x,x+w)}


def blocked(rule, fields, foot, size, scale, flip):
    """与 runtime/map_rules.gd.cells 对齐。返回格坐标而非贴图矩形。"""
    x,y = foot
    fx,fy = math.floor(x/16),math.floor((y-1)/16)
    if "block" in fields:
        l,t,w,h = map(int,nums(fields["block"]))
        if w or h:
            return rectangle(fx+l,fy+t,w,h)
    if fields.get("item_id", '""') != '""':
        return set()
    r = rule.get("block", {})
    k = r.get("rule")
    if k=="foot":
        return {(fx,fy)}
    if k in ("rect","cells"):
        cells = rectangle(*rule["cells"]) if k=="rect" else r["list"]
        return {(fx+(-dx if flip else dx),fy+dy) for dx,dy in cells}
    if k in ("row","base"):
        x,y = math.floor(x+.5),math.floor(y+.5)
        half = size[0]*scale[0]*r.get("w",.76)/2
        depth = 16 if k=="row" else size[1]*scale[1]*r.get("h",.8)
        return {(i,j) for i in range(math.ceil((x-half-8)/16),math.floor((x+half-8)/16)+1)
                for j in range(math.ceil((y-depth-8)/16),math.floor((y-8)/16)+1)}
    if k in ("trunk","pillars"):
        spans = r.get("spans", [[-r.get("right" if flip else "left",6),r.get("left" if flip else "right",6)]])
        cells = {(i,j) for a,b in spans for i in range(math.floor((x+a)/16),math.floor((x+b)/16)+1)
                 if min((i+1)*16,x+b)-max(i*16,x+a)>=6 for j in range(fy-r.get("rows",1)+1,fy+1)}
        if k=="trunk":
            cells.add((fx,fy))
            if x%16==0:
                cells.add((fx-1,fy))
        return cells
    return set()


def facade(inv, item, fields, floor, node, xy, panes):
    stem = Path(item.path).stem
    name = stem.removeprefix("house_")
    w,h = image_size(item.path)
    sx,sy = item.scale
    offset = vec(fields.get("offset"),(0,0))
    centered = fields.get("centered","true")=="true"
    left = xy[0] + sx*(offset[0]-(w/2 if centered else 0))
    top = xy[1] + sy*(offset[1]-(h/2 if centered else 0))
    doors = []
    regions = []
    for group, marks in (("门",FACADE_DOORS),("窗",FACADE_WINDOWS)):
        for kind, (l,t,r,b) in marks.get(name, []):
            box = round(l*w/180),round(t*h/130),round(r*w/180),round(b*h/130)
            if group=="门":
                doors.append(box)
            regions.append((group,kind,box,"人工量框·春季立面"))
    for use, rects in panes.get(stem,{}).items():
        for l,t,r,b in rects:
            box = (l,t,r+1,b+1)
            # 门上透光玻璃不再作为一扇独立外墙窗。保留叠套位置供复核。
            on_door = any(x<(l+r)/2<X and y<(t+b)/2<Y for x,y,X,Y in doors)
            kind = "门扇玻璃" if on_door else {"home":"民宅窗玻璃","service":"店面窗玻璃"}.get(use,"建筑窗玻璃")
            regions.append(("窗",kind,box,"window_panes.json·玻璃区"))
    for n,(group,kind,box,basis) in enumerate(regions,1):
        l,t,r,b = box
        visible_x = w-r if fields.get("flip_h")=="true" else l
        pos = f"左上 {fmt((left+visible_x*sx)/16)},{fmt((top+t*sy)/16)}"
        inv.add(group,kind,name+"·"+kind+str(n),item.path,box=box,scale=(sx,sy),
                source=basis,area=floor,count=1,block="随母建筑",pos=pos,node=node,
                tag=item.uid,condition="立面部件")


def scan(inv):
    rules = MapRules(ROOT)
    cached = facts()
    panes = data("tools/art/house_motion/window_panes.json")
    maps = re.findall(r'"([a-z0-9_]+)": \{"scene": "res://([^"]+)"', read("runtime/tile_maps.gd"))
    if set(dict(maps)) != set(cached):
        raise ValueError("登记与缓存地图集合不符")
    ground = rules.ground_kinds()
    words = data("config/localization/world.json")["entries"]
    tree_names = {"wildtree_"+v["art"]:words[v["name"]]["zh"] for v in config("world_objects")["wild_species"].values()}
    for mid,path in maps:
        if mid == "interior_demo":
            continue
        sc = parse_scene(path)
        rp = sc["root"]["props"]
        actual_hash = hashlib.sha256((ROOT/path).read_bytes()).hexdigest()
        if actual_hash != cached[mid]["scene"]:
            raise ValueError(f"缓存和地图文件不符 {mid}")
        fact = cached[mid]["facts"]
        width,height = fact["size"]
        inv.map_names[mid] = rp.get("map_name",mid).strip('"').replace("（灰盒）","")
        for row in fact["exits"]:
            inv.exits.append((mid,row["name"],row["kind"],row["to"],row["point"],str(row["cells"])))
        for idx,n in sorted(Counter(fact["ground"]).items()):
            inv.ground.append((mid,"地面逻辑格",ground[idx]["name"] if idx<len(ground) else str(idx),n,"", ""))
        indoor = rp.get("indoor")=="true" or mid.startswith("room_")
        for node in sc["nodes"]:
            f = node["props"]
            name,parent = node["name"],node["parent"]
            if parent=='.':
                for slot in ("grass_tex","dirt_tex","stone_tex","water_tex","water_edge","stone_water_edge","soil_dry_tex","soil_wet_tex"):
                    art=scene_res(sc,f.get(slot),"Texture2D")
                    if art:
                        inv.ground.append((mid,slot,art,"绑定",pair(image_size(art)),"按地形邻接裁切或平铺"))
            tex = scene_res(sc,f.get("texture"),"Texture2D")
            if not tex or f.get("visible")=="false":
                continue
            size = image_size(tex)
            scale = tuple(abs(v) for v in vec(f.get("scale"),(1,1)))
            xy = vec(f.get("position"),(0,0))
            pos = ",".join(fmt(v/16) for v in xy)
            kid = rules.kind_for(tex,name)
            rule = rules.kind(kid)
            stem = Path(tex).stem
            label = rule.get("name",stem)
            label = tree_names.get(stem,label)
            label={"onsen_locker_row":"汤屋成排衣柜","bridge_bank_inside":"桥岸内角","bridge_bank_straight":"桥岸直段","bridge_bank_end":"桥岸端头",
                   "bridge_bank_outside":"桥岸外角","farmhouse_dirt_join":"农舍前泥路接缝"}.get(stem,label)
            cat = rules.node_category(name)
            group,sub = classify(label,tex,cat,indoor)
            if group=="窗":
                sub=label
            script = Path(scene_res(sc,f.get("script"),"Script")).stem
            cells = set()
            if parent in ("摆设","摆设/玩家放置") and script=="map_object":
                active = rule if rp.get("decor_rules","true")=="true" else {}
                cells = blocked(active,f,xy,size,scale,f.get("flip_h")=="true")
                if "block" not in f:
                    cells -= rules._exc.get((mid,kid),set())
            cells = sorted((x,y) for x,y in cells if 0<=x<width and 0<=y<height and fact["blocked"][y*width+x])
            if parent in ("摆设","摆设/玩家放置") and script=="map_object":
                inv.engine_counts.append((mid,name,len(cells)))
            tag = " ".join(f"{x},{y}" for x,y in cells)
            block = f"{len(cells)}格"
            if script in ("art_fill","art_strip","art_bridge"):
                # 记录铺满后的实际范围；一格纹理样块另存，长桥等的长轴不能用单张纹理宽度代替。
                if script=="art_fill":
                    coords = nums(f["cells"])
                    xs,ys = coords[::2],coords[1::2]
                    ext = (max(xs)-min(xs)+1,max(ys)-min(ys)+1+float(f.get("lip",0))/16)
                    use = f"{len(xs)}格"
                else:
                    length = float(f.get("length_px",256))
                    vertical = script=="art_bridge" and f.get("vertical","true")=="true"
                    ext = ((size[0] if vertical else length)*scale[0]/64,(length if vertical else size[1])*scale[1]/64)
                    use = "分段平铺"
                inv.ground.append((mid,name,tex,use,pair(size),pair(ext)))
                continue
            angle = round(math.degrees(float(f.get("rotation",0))),2)
            region = tuple(map(int,nums(f["region_rect"]))) if f.get("region_enabled")=="true" else ()
            if region:
                x,y,w,h = region
                region = (x,y,x+w,y+h)
            item = inv.add(group,sub,label,tex,source="地图场景",area=mid,count=1,block=block,
                           pos=pos,node=name,tag=tag,scale=scale,box=region,angle=angle,condition="固定摆设")
            if group=="建筑":
                facade(inv,item,f,mid,name,xy,panes)
    return maps

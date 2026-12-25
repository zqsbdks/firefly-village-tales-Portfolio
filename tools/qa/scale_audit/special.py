"""在地图上绘制的剧情标记、展品和专用矿洞标尺。"""
import csv
import hashlib
import json
import math
import subprocess

from measure import OUT, ROOT, config, data, fmt, gd_const, image_size, pair, read, table, visible


def exhibits(inv, native=None):
    path=OUT/"原生展品登记.csv"
    if native:
        rows=json.loads(native.read_text(encoding="utf-8"))["museum"]
        table("原生展品登记",("展厅","地图","展柜","左上或展柜锚点格","物品编号","中文名或主题","Godot实际纹理","展柜容量或实际绘制参数"),
              ((hall,area,case,json.dumps(at),rid,name,p,json.dumps(arg)) for hall,area,case,at,rid,name,p,arg in rows))
    elif not path.exists():
        # 清空输出后重跑也能恢复基线的引擎导出；当前基线和内容校验随后分别执行。
        saved=subprocess.run(["git","show","HEAD:"+path.relative_to(ROOT).as_posix()],cwd=ROOT,capture_output=True)
        if saved.returncode:
            raise ValueError("原生展品登记未保存在当前提交；可用 --native-export 读取 Godot 复核导出")
        path.write_bytes(saved.stdout)
    # 使用原生查询导出的键、图鉴排序和贴图绑定。常规离线重跑无需安装编辑器或导入全项目。
    spans=[]
    with path.open(encoding="utf-8-sig",newline="") as stream:
        rows=list(csv.reader(stream))
        checksum=hashlib.sha256(json.dumps(rows,ensure_ascii=False,separators=(",",":")).encode()).hexdigest()
        if checksum!="d96903ef3c7f618df0ea15b073a0c39385db78724dcc50fb49b3e48d9ea049fd":
            raise ValueError("原生展品绑定与基线不符")
        for hall,area,case,at,rid,name,p,how in rows[1:]:
            p=p.removeprefix("res://")
            w,h=image_size(p)
            param=json.loads(how)
            if hall=="鱼缸":
                name={"ocean":"远洋","reef":"珊瑚礁","seabed":"海底","river":"河流","stream":"溪流","lake":"湖泊","shore":"海岸","cave":"地下","pond":"池塘"}.get(name,name)+"水族缸"
                scale=(param[0]/w,param[1]/h)
                group,sub="设备","水族缸"
                cond="固定展缸"
            elif hall=="缸中鱼":
                scale=(param/w,)*2
                group,sub="水族馆鱼","游鱼"
                cond="捐赠后，游动正投影；摆头和转身时缩窄"
            else:
                # 展柜不能挪动，已捐件数决定绘制边长；图册展示该柜全捐时，另表覆盖所有装载数。
                group,sub="展柜展品",hall
                cond="捐赠后，全柜均已捐赠时"
                for n in range(1,param+1):
                    cols=n if n<=2 else math.ceil(n/2)
                    side=min(7,14/cols)
                    l,t,r,b=visible(p,(),False,0,"")
                    spans.append((rid,name,area,case,n,fmt(side),fmt((r-l)*side/w/16),fmt((b-t)*side/h/16)))
                scale=(side/w,side/h)
            inv.add(group,sub,name,p,scale=scale,source="museum_view.gd／exhibit_view.gd 原生登记",
                    area=area,count=1,pos=at,node=case,condition=cond,block="展品随展柜；本身不另挡格" if hall!="鱼缸" else "沿用房间缸位 "+pair([v/16 for v in param])+"格",
                    note=rid)
    table("展柜装载量与尺寸",("物品编号","名称","地图","柜位","该柜已捐件数","目标边世界单位","可见宽格","可见高格"),spans)


def story(inv):
    farm=read("ui/clear_farm/farm.gd")
    story_src=read("runtime/main_story.gd")
    marks="assets/map_world/marks/"
    spring="assets/map_world/spring/"
    gates=gd_const(read("runtime/clear_world.gd"),"GATE_DEFS")
    for rid,(closed,opened,*_) in gd_const(farm,"GATE_ART").items():
        gate=gates[rid]
        for i,art in enumerate((closed,opened)):
            if art:
                g,sub=("门","遗迹石门") if rid=="stream_door" else ("大型障碍","野外关卡")
                inv.add(g,sub,gate["name"]+("·清开" if i else "·关闭"),spring+art+".png",source="World.GATE_DEFS／farm.gd._draw_gate",
                        area=gate["area"],count=1,node=rid,pos=str(gate["cells"]),block="0格" if i else str(sum(w*h for x,y,w,h in gate["cells"]))+"格",
                        condition="关卡已清开" if i else "关卡关闭")
    for fixed,end,at in [(False,"岸边",(75.5,66.5)),(True,"岸边",(75.5,66.5)),(True,"湖心岛",(66.5,44.5))]:
        art="old_boat_fixed" if fixed else "old_boat_broken"
        inv.add("户外景物","船","湖上旧船·"+("已修好" if fixed else "破损"),spring+art+".png",source="clear_world.gd.BOAT／farm.gd",
                area="mirror_lake",count=1,pos=str(at),node=end,block="随码头",condition="修复后" if fixed else "修复前")
    ruins=gd_const(story_src,"RUINS")
    for rid,ruin in ruins.items():
        x,y=ruin["board"]
        for k,n in (("broken_sign","旧木牌"),("repaired_sign","修复木牌")):
            inv.add("标牌","修复进度牌",n,marks+k+".png",source="main_story.gd.board_at／farm.gd._draw_ruins",
                    area="misake",count=1,node=rid,pos=str((x+.5,y+.75)),block="0格",condition="修复前" if k=="broken_sign" else "修复后")
    for name,rid,area,pos in (("九曲旧矿矿口","old_mine_entrance","kyokyoku_trail","20.5,24.125"),
                              ("东回廊虫笼","later_惊蛰宫东回廊_虫笼","misake","122.125,30.5")):
        inv.add("户外景物","矿口" if rid=="old_mine_entrance" else "虫笼",name,spring+rid+".png",source="farm.gd._draw_old_mine／_build_ruin_cage",
                area=area,count=1,pos=pos,block="0格，沿用地图",condition="修复后" if area=="misake" else "固定")
    loc={e["name"]:e for e in config("items_v2")["items"].values()}
    for singer in config("story_rules")["main_story"]["CAGE_SINGERS"]:
        p=loc[singer]["icon"]
        s=10/max(image_size(p))
        inv.add("地图虫子","回廊虫笼",singer,p,scale=(s,s),source="farm.gd._sync_ruin_cage",
                area="misake",count=1,pos="122.125,29.9375",block="0格",condition="修复后、六周轮换，笼中一只")
    village=config("villagers")["places"]
    src=read("runtime/festival_games.gd")
    for key,states in (("STAMPS",[("stamp_table","盖章台"),("stamp_table_done","已盖章台")]),
                       ("LANTERNS",[("lantern_paper","未点亮纸灯"),("lantern_paper_lit","点亮纸灯")])):
        for rid,site in gd_const(src,key).items():
            v=village[site if isinstance(site,str) else site[0]]
            for k,n in states:
                inv.add("节日道具","盖章台" if key=="STAMPS" else "游行纸灯",n,marks+k+".png",source="festival_games.gd／farm.gd",
                        area=v["area"],count=1,node=rid,pos=str([a/16 for a in v["at"]]),block="0格",condition="盖章巡游或百鬼夜行，对应进度")
    for k,n in (("bubble_egg","鸡蛋"),("bubble_milk","牛奶"),("bubble_wool","羊毛")):
        inv.add("户外景物","产物提示",n+"气泡",marks+k+".png",source="farm.gd.READY_BUBBLE",area="farm、barn、barn_big",block="0格",condition="动物有产出时")
    for kind,n in (("shallow_bridge","桥缝水纹"),("shallow_bridge_winter","桥缝积雪水纹")):
        inv.add("地面互动对象","浅滩调查点",n,marks+kind+".png",source="farm.gd._draw_mark",area="桥面浅滩调查点",block="0格",condition="按季节互斥")
    for rid,entry in {**gd_const(story_src,"BASE_LORE"),**gd_const(read("runtime/grandparents.gd"),"LORE")}.items():
        if not entry.get("area") or "at" not in entry: continue
        path=spring+"lore_tin_box.png" if entry.get("kind","note")=="note" else marks+("relic_pedestal.png" if entry["kind"]=="relic" else "lore_stone_mark.png")
        inv.add("地面互动对象","剧情线索",entry["title"],path,source="main_story.gd.lore_at／farm.gd._draw_lore",area=entry["area"],count=1,
                pos=str([v+.5 for v in entry["at"]]),node=rid,block="0格",condition="固定线索点")
    for k,n,ar,at in (("omikuji_rack","抽签架","misake","社务所脚底左侧0.28倍楼宽，纵向+1世界单位"),("relic_pedestal","陈列台座","temple_treasury","台座前")):
        inv.add("室内陈设" if ar!="misake" else "户外景物","剧情陈设",n,marks+k+".png",source="farm.gd._update_main_marks",area=ar,count=1,pos=at,block="0格",condition="固定")


def alternate_rulers(inv):
    tiles=read("ui/clear_farm/area_view.gd")
    for e in config("items_v2")["items"].values():
        kind=e["cls"]
        if kind not in ("wallpaper","floor","path"): continue
        rid=e["rid"]
        if kind=="path":
            inv.add("地面与墙面","玩家地砖",e["name"],e["texture"],source="map_defs.gd.FLOOR／玩家地砖",
                    scale=(16/image_size(e["texture"])[0],16/image_size(e["texture"])[1]),area="farm",block="铺设1格，不挡路",
                    condition="玩家按格铺设，图案为一个样块",note=rid)
            continue
        wall=kind=="wallpaper"
        choices=gd_const(tiles,"HOME_WALLS" if wall else "HOME_FLOORS")
        name=choices.get(rid,"home_"+rid)
        p="assets/map_format/interior/"+name+".png"
        if not (ROOT/p).is_file():
            p="assets/map_format/interior/"+choices[""]+".png"
        w,h=image_size(p)
        for sub,scale,box in ([("后墙墙纸",(16/w,48/h),()),("隔墙墙纸",(16/w,32/h),())] if wall else [("地板",(.25,.25),(0,0,min(64,w),min(64,h)))]):
            inv.add("地面与墙面",sub,e["name"]+"·"+sub,p,scale=scale,box=box,source="area_view.gd.style_art／_draw_home",
                    area="home、home_2f",block="随墙体／地表",condition="购入后选择铺装，隔墙按等级",note=rid)
    names={v:k for k,v in gd_const(read("ui/clear_farm/mine_view.gd"),"NODE_ART").items()}
    rows=[]
    for p in sorted((ROOT/"assets/minigames/mine").glob("node_*.png")):
        k=p.stem.removeprefix("node_")
        rel=p.relative_to(ROOT).as_posix()
        l,t,r,b=visible(rel,(),False,0,"")
        rows.append((names.get(k,"下层梯子" if k=="ladder" else "矿脉"+k[-1]),rel,pair(image_size(rel)),pair([r-l,b-t]),
                     fmt((r-l)/56),fmt((b-t)/48),"点击格1格，按生成矿层与进度","1:1屏幕像素；每格56×48；无同屏世界成人"))
    table("矿洞独立标尺",("名称","图","源像素","可见屏幕像素","矿洞格宽","矿洞格高","占格和使用条件","绘制说明"),rows)

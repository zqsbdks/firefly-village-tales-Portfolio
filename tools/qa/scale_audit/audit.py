"""全游戏世界美术比例盘点。运行 uv run --with pillow python -X utf8 tools/qa/scale_audit/audit.py"""
import argparse
import hashlib
import json
import math
import statistics
import subprocess
from collections import Counter, defaultdict
from functools import lru_cache
from pathlib import Path
from urllib.parse import quote

from boards import render
from living import creatures, people
from maps import scan
from measure import Inventory, OUT, ROOT, config, data, fmt, image_size, pair, table
from placements import doors_and_fests, homes, wild
from proposals import TIERS
from variants import appendix, details
from world import more
from special import alternate_rulers, exhibits, story

BASE="b8f338bf748b5f7c8c604b49482d8810860b37ec"
ADULT=114/64
EVIDENCE=Path("F:/gg_api/验收证据/20261120_scale_audit")


@lru_cache(None)
def digest(p):
    return hashlib.sha256((ROOT/p).read_bytes()).digest()


def form(i):
    # 同一图被地图/家具有两个入口只投一票；保留不同倍率、贴图裁区和朝向。
    return digest(i.path),i.box,i.scale,i.angle,i.recipe


def cohort(i):
    if i.group=="门" and any("室内门·" in c for c in i.conditions) and not i.name.endswith("·关"):
        return None
    if i.group=="展柜展品":
        return None
    if i.source=="furniture_switch.gd":
        return None
    if i.group in ("椅凳","沙发","柜","书架","桌"):
        if any(x in i.name or x in i.path for x in ("·左向","·右向","_left_map","_right_map")):
            return i.sub+"（侧向）"
    if i.group=="动物" and i.sub=="野鸟":
        return i.name.split("·")[0]
    if i.group=="地图虫子":
        return i.sub
    if i.group in ("室内陈设","户外景物","节日道具","建筑","地面与墙面","挂饰与软装","盆栽","建筑附件","水族馆鱼"):
        return i.name.split("·")[0]
    return i.sub


def compare(inv):
    cohorts=defaultdict(dict)
    for i in inv.items.values():
        key=cohort(i)
        if key:
            cohorts[(i.group,key)].setdefault(form(i),i)
    issues=[]
    for (g,key),members in cohorts.items():
        examples=list(members.values())
        if len(examples)<3:
            continue
        for i in examples:
            dims=sorted if g in ("床","被褥") else tuple
            axes=("短边","长边") if g in ("床","被褥") else ("宽","高")
            for idx,axis_name in enumerate(axes):
                peers=[dims(j.tiles)[idx] for j in examples if j is not i]
                median=statistics.median(peers)
                close=sum(.75*median<=v<=1.25*median for v in peers)
                if close<=len(peers)/2 or median<.1:
                    continue
                current=dims(i.tiles)[idx]
                ratio=current/median
                if ratio>1.45 or ratio<1/1.45:
                    issues.append((g,key,i.uid,i.name,pair(i.tiles),fmt(current),fmt(median),fmt(ratio),
                                   f"{close}/{len(peers)}","同类待复核，先查用途与朝向",axis_name))
    for i in inv.items.values():
        if i.group=="被褥" and max(i.tiles)<ADULT:
            issues.append(("被褥",i.sub,i.uid,i.name,pair(i.tiles),fmt(max(i.tiles)),"","", "样本不足",
                           f"长边为成人高的 {max(i.tiles)/ADULT:.2f} 倍；单独铺床建议可见长边 2.25 格；折叠陈列另分档","长边"))
        elif i.group=="被褥" and i.sub=="双人被褥" and i.tiles[1]<ADULT:
            issues.append((i.group,i.sub,i.uid,i.name,pair(i.tiles),fmt(i.tiles[1]),"","","样本不足",
                           f"两只枕头并排在上沿，铺卧方向为纵向，仅为成人高的 {i.tiles[1]/ADULT:.2f} 倍；双人铺面草案长 2.35 格","枕到脚方向"))
    return sorted(issues,key=lambda r:(r[0],r[1],r[3]))


def size_table(inv):
    rows=[]
    for i in inv.items.values():
        l,t,r,b=i.bbox
        w,h=i.tiles
        count=sum(i.physical.values()) if i.physical else "随存档／条件"
        rows.append((i.uid,i.group,i.sub,i.name,i.path,pair(image_size(i.path)),str(i.box),pair(i.frame),
                     f"{l},{t},{r},{b}",fmt(i.scale[0]),fmt(i.scale[1]),fmt(i.angle),fmt(w*16),fmt(h*16),
                     fmt(w),fmt(h),fmt(w/ADULT),fmt(h/ADULT),"；".join(sorted(i.blocks)),
                     "；".join(sorted(i.areas)),count,"；".join(f"{k}={v}" for k,v in sorted(i.physical.items())),
                     "；".join(sorted(i.conditions)),i.source,i.note))
    table("尺寸明细",("编号","类别","分组","名称","PNG路径","源画布像素","取样框源像素LTRB","单帧或部件像素",
                    "帧内可见框LTRB","横向世界单位每像素","纵向世界单位每像素","顺时针角度","可见宽世界单位","可见高世界单位",
                    "可见宽格","可见高格","宽比成人高","高比成人高","占地或阻挡","地图或房间","已列点位次数",
                    "各图次数","出现条件","依据","说明"),rows)
    table("逐次摆放",("编号","地图或住宅方案","节点或房间","坐标（默认格）","本条次数","占地或阻挡","阻挡格坐标或母件","出现条件","依据"),inv.places)
    table("地图出口",("地图","触发节点","类型","目的地","到达点","触发格坐标"),inv.exits)
    table("地表铺装",("地图","地层／节点","类型／资源","格数或平铺方式","源纹理像素","覆盖宽高格或绘制方式"),inv.ground)
    table("地图名",("地图编号","场景标题"),sorted(inv.map_names.items()))


def openings(inv):
    groups=defaultdict(list)
    for i in inv.items.values():
        if i.group in ("门","窗"):
            if "关卡已清开" in i.conditions or (any(c.startswith("室内门·") for c in i.conditions) and not i.name.endswith("·关")):
                continue
            groups[(i.group,i.sub)].append(i)
    rows=[]
    for (g,k),items in sorted(groups.items()):
        # 用千分之一源等效像素做分组，保留节点实际小数缩放，避免按两位格数假装同一尺寸。
        sizes=Counter()
        for i in items:
            sizes[tuple(round(v*64,3) for v in i.tiles)] += sum(i.physical.values())
        rows.append((g,k,len(items),sum(sizes.values()),len(sizes),
                     "；".join(f"{pair(s)} px × {n}处" for s,n in sorted(sizes.items())),
                     "、".join(i.uid for i in items)))
    table("门窗分型",("类别","用途／朝向","明细数","点位或状态布置数","不同有效尺寸数","等效源像素尺寸及次数","编号"),rows)
    return rows


def markdown(inv,titles,issues,doors,ext,extra):
    by_group=defaultdict(list)
    for i in inv.items.values():
        by_group[i.group].append(i)
    s=["# 世界美术比例盘点", "",
       "基线 `b8f338bf7` · 2026-11-20 · 供制作规格评审。成人作固定标尺，身高 **1.78125 格**；标准儿童为 **1.318 格**。先看卧室对比，再看门、被褥和床的分类图。","",
       "[同一间卧室的两种比例](图/卧室两种比例.jpg) · [各类代表并排](图/各类代表并排.jpg) · [建筑门窗定位图](图/建筑门窗定位.jpg) · [逐件尺寸](尺寸明细.csv) · [逐次摆放与坐标](逐次摆放.csv)","",
       "## 与家具制作直接相关的发现","",
       "- 单人被褥可见约 **0.95 × 1.39 格**，长边只有标准成人身高的 **78%**。双人被褥约 **1.92 × 1.52 格**，纵向铺时依然短。日式被褥要分别量铺开长度、枕区和被面。若该件表现折叠收纳，应单列为收纳物。建议用一段 2.25 格的有效铺面先试配躺姿。",
       "- 正面障子门的闭合轮廓约 **1.00 × 1.86 格**，比标准成人高约 4%。汤屋正面玻璃门的可见高度约 **1.78 格**。建议普通单扇先按 **1.15 × 2.4 格**出样；侧面门保留薄投影，畜舍大门和横向店门另档。",
       "- 地图里的软包床、木床、细框床都宽 **2 格**，投影高度分别为 **2.17、2.41、2.73 格**。同名的衣柜则有实质用途差异：民宅单柜 **1.00 × 1.53 格**，摆了 **19 处**；汤屋成排更衣柜 **4.00 × 2.33 格**，摆了 **4 处**。住宅可购买柜和公共成排柜应分别定宽。",
       "- 现有木床可见 **2.00 × 2.41 格**。家用电冰箱约 **0.94 × 1.61 格**，冷点心小冰箱约 **0.95 × 1.30 格**，汤屋的牛奶冰柜约 **2.00 × 2.56 格**。家用竖柜和商用宽柜各设一档，比把全部冷柜统一为一个高度更贴近其用途。","",
       "## 数据范围与读数","",
       f"读取 {len(inv.map_names)} 张正式图块地图（另有登记的测试室 interior_demo 已排除）、玩家住宅的五种楼层／升级方案，以及动态角色、物产、设备与节日入口。共 **{len(inv.items):,} 条展示规格**，{len(titles)} 张分类总览。每项按对象、素材、绘制用途、缩放与裁框区分。各张 PNG 里的帧数不能当作摆放次数。","",
       "- 每格 64 源像素、16 世界单位。实际宽高取透明度 ≥16/255 的包围框，再乘绘制倍率。整张 PNG、单帧、有效范围、旋转、两轴缩放、实际世界单位、格数和成人倍数分别列出。裁框采用左上含、右下不含的像素坐标。人物表记录含帽发的轮廓，身高系统的中线人体量法可见备注。男女主角约 1.10 倍是对原稿的校正，目标身高仍由 114 源像素起算。",
       "- 固定节点逐处登记。阻挡先读实例 block，再算背景规则和地图特例，用 tile_map_facts.bin 的最终挡格过滤。逐次表中没有专属阻挡的物件仍可能位于不能走的墙或水上。动态物件使用自身规则。住宅等级、门的三态、节日、婚配和修复是互斥方案；同一扇门的三帧只在门窗分型中计一扇。",
       "- 场景尺寸不含镜头放大、呼吸与运动抖动。每人按站姿列一次。苗株、虫、掉落、购入家具的实际数量依存档变化，标注出现条件。野外虫种另有 100 种全量途径表，捕虫点、诱虫灯、割草有世界小图的逐入口计；近景调查、图鉴、虫箱特写另有自己的标尺。",
       "- 静态图以春季为代表，其他三季同路径替换的有效尺寸另表。房屋窗优先取现行亮窗登记，按闭区间换算玻璃面积；落在门上的玻璃独列。没有机器框的可见门窗从春季立面人工量框，原画映射到 180×130 后取边界，约有 1～3 个标注像素的读边误差。母图裁框、地图左上位置、室内门禁格、地图切换触发格都可以回查。打烊整幅店面与人通过的门扇分别统计。",
       "- 地面重复材质按格、贴图槽和铺装区域记录，影子、天气、灯光等无固定实体边界的特效不纳入人高异常判断。美术登记交叉索引保留屏幕用途和仅有登记的资源，不把登记数当成地图实例数。","",
       "## 分类实测与图册","",
       "|类别|展示项|固定场景节点¹|可见高度范围（格）|高度中位（格）|图册|","|---|---:|---:|---:|---:|---|"]
    stats=[]
    for g,items in sorted(by_group.items()):
        unique={form(i):i for i in items}.values()
        heights=[i.tiles[1] for i in unique]
        fixed=sum(sum(i.physical.values()) for i in items if i.source=="地图场景")
        stats.append((g,len(items),len(heights),fixed,min(heights),statistics.median(heights),max(heights)))
        s.append(f"|{g}|{len(items)}|{fixed}|{min(heights):.2f}–{max(heights):.2f}|{statistics.median(heights):.2f}|[查看](图/{titles[g]}.jpg)|")
    table("分类统计",("类别","展示项","去重图形规格","固定场景节点","最矮格","中位高格","最高格"),stats)
    s+=["","¹ 只统计直接绘入 .tscn 的物件。节日、房门、内嵌窗和家庭方案的确切布置数在逐次表按条件列出。高度中位按独立图形规格，像素相同且尺寸相同的文件只投一票。","",
        "## 门窗各有几种尺寸","",
        "每种尺寸的宽高与使用次数见[门窗分型](门窗分型.csv)。门板采用闭合帧；室内门洞通常是正面 1×3 或侧向一个通行格。建筑门洞和窗的裁框还可从[地图出口](地图出口.csv)与逐次表回到原图。宽高均指画面中的投影。","",
        "|类别|分型|点位／状态布置|不同有效尺寸|","|---|---|---:|---:|"]
    s.extend(f"|{g}|{k}|{n}|{sizes}|" for g,k,_,n,sizes,_,_ in doors)
    s+=["","## 同类离群与人身适配","",
        "同类按用途和朝向比较。床与被褥分别比长边、短边，可横放或竖放。其他类别分别比可见宽度和高度。相同图形与倍率只投一票，至少三件才比较。过半同伴集中在其中位数的 ±25% 内，且该件超过同伴中位的 1.45 倍或低于其倒数，列为复核候选。一个物件可能在两轴同时入选。按柜内数量自动缩放的展品单列。共 "+str(len(issues))+" 条候选读数，包含相对成人偏短的铺盖。[完整不一致清单](不一致清单.csv)","",
        "|类别|物件|现在宽×高格|比较轴|同伴中位格|现值÷中位|","|---|---|---:|---|---:|---:|"]
    priority=("被褥","床","门","窗","椅凳","冰箱","书架","柜","沙发","动物","地图虫子","作物","树","栅栏","灯具")
    for g in priority:
        subset=sorted((r for r in issues if r[0]==g),key=lambda r:abs(float(r[7] or 1)-1),reverse=True)
        for r in subset[:2]:
            s.append(f"|{r[0]}|{r[3]}（{r[2]}）|{r[4]}|{r[10]}|{r[6] or '样本不足，成人参照 1.78'}|{r[7] or '—'}|")
    s+=["","## 制作分档草案","",
        "建议表的尺寸是有效轮廓（宽×投影高），源画布向上取整格，保留锚点和必要透明边。采购目录另锁定占地：单床画布可试 2×3 或 2×4、占地 2×3；双床 3×4／3×3；书柜 2×3／2×1；椅 1×2／1×1；家用冰箱 1×3／1×1、宽冰柜 2×3／2×1。床的有效长边要单独验躺姿；门按净开口验头顶余量；各朝向都沿用同一件的逻辑占地，转向时交换宽深。","",
        "以 1.70 米成人与 1.78125 格作设计换算，正立面 1 格约 0.954 米。表中 × 是每档相对所选现实投影原型的**线性**设计倍率，反推原型格数＝目标格数÷倍率。它们是评审参数；游戏没有给每张素材登记现实厘米数。示例：单扇门以约 0.95×1.99 米的投影原型为基准，目标约 1.15×2.40 格。小虫、种子和掉落按辨识需要另列，成年树和建筑为容纳地图而压缩。地表和人体保持原标尺。","",
        "|类别|拟定各档（有效宽×高格；相对现实投影倍率）|","|---|---|"]
    for g in sorted(by_group):
        tiers=TIERS[g]
        s.append("|"+g+"|"+"；".join(f"{n} {w:g}×{h:g}（×{k:g}）" for n,w,h,k in tiers)+"|")
    tier_rows=[]
    checks=[]
    for g,items in sorted(by_group.items()):
        unique={form(i):i for i in items}
        observed=defaultdict(list)
        for i in unique.values():
            a,b=i.tiles
            if g in ("床","被褥"): a,b=sorted((a,b))
            tier=min(TIERS[g],key=lambda t:math.log(a/t[1])**2+math.log(b/t[2])**2)
            observed[tier[0]].append((a,b))
        for n,w,h,k in TIERS[g]:
            values=observed[n]
            middle=pair(tuple(statistics.median(d) for d in zip(*values))) if values else ""
            tier_rows.append((g,n,w,h,k,round((k-1)*100,2),fmt(w*1.7/ADULT/k),fmt(h*1.7/ADULT/k),len(values),middle))
        candidates=[r for r in issues if r[0]==g]
        checks.append((g,len(items),len(unique),len({r[2] for r in candidates}),len(candidates),
                       "详见不一致清单" if candidates else "当前同类证据未达到离群阈值；小样本保留实测"))
    table("各类一致性复核",("类别","展示项","去重实物规格","候选件数","候选读数","结果"),checks)
    table("分档建议",("类别","档位","目标有效宽格","目标有效高格","现实投影线性倍率","相对现实改变量%","假设原型投影宽米","假设原型投影高米",
                  "按两轴比例最近的现有规格数","这些规格的实测中位宽高格"),tier_rows)
    s+=["","当前跨度和中位数见上表，可用下方对比图先确定普通家用品的放大幅度，再定小型、商用及地标件。星露谷家具参照采用用户提供的本地 Furniture.json，仅核对尺寸规律。单床明写 2×4／2×3，书柜存在 2×2、2×3、3×3 等变体；-1 是沿用类型默认值。没有使用其贴图。","",
        "## 卧室对比","",
        "取朝仓家二楼直央房间的 12×7 格平面和和纸墙、榻榻米，重新布置同一套游戏原件以同时容纳七类物件和人。两版共用脚底锚点与摄像机标尺。左为现实投影示例，右为便于辨认和摆放的草案，床宽约 +38%、长约 +23%，门宽约 +22%、高约 +14%，成人尺寸相同。两版都是比例示意图。[打开对比](图/卧室两种比例.jpg) · [查看逐件倍率和锚点](卧室对比参数.csv)","",
        "## 复核与重跑","",
        "Godot 4.6.3 独立实例化 89 张图，对照 15,838 个物件的最终挡格数，逐节点相符。原生捕虫审计重算的 100 种虫获取途径与本报告所读表一致。展品的编号顺序、画图用贴图、柜位和鱼体绘制长度由 Godot 导出至[原生展品登记](原生展品登记.csv)。[展柜装载量与尺寸](展柜装载量与尺寸.csv)列出每个柜中捐入不同件数时的实际大小。[矿洞独立标尺](矿洞独立标尺.csv)记录 15 种矿点与梯子在矿洞界面中的尺寸。","",
        "在项目根目录运行。需要 Python 和 Pillow，uv 会准备 Pillow。脚本检查基线输入、实际图片、缓存中的每张场景哈希、原生挡格结果和展品绑定，并控制入库图小于 1,000,000 字节。","",
        "```powershell","uv run --with pillow python -X utf8 tools/qa/scale_audit/audit.py","```","",
        f"高清 PNG 与图册索引保存在 `{ext.as_posix()}`，可用 `--evidence <目录>` 更换。入库 JPG 是同图的压缩预览。需要更新原生展品绑定时，在已导入的同基线副本运行 Godot 的 `--headless --path <项目> --script <check_runtime.gd绝对路径> -- <导出JSON绝对路径>`，再给盘点命令加 `--native-export <导出JSON>`。","",
        "[各类一致性复核](各类一致性复核.csv)列出每类有多少件进入异常清单。[分档建议](分档建议.csv)列出每档的目标、现实投影假设、最近的现有规格数及其中位宽高。按两轴相对差距归入最近档仅用于核对现有分布。屋顶、植物、游鱼和贴图边角的画面投影受视角影响。","",
        f"[四季替换](四季替换.csv)有 {extra[0]:,} 条，[美术登记交叉索引](美术登记交叉索引.csv)有 {extra[1]:,} 条。[虫子可爱版](虫子可爱版替换.csv) · [地表铺装](地表铺装.csv) · [地图中文名](地图名.csv) · [虫种与地图表现](虫种与地图表现.csv) · [分档与现实倍率](分档建议.csv) · [分类统计](分类统计.csv)。","",
        "本次验收为基线数据和绘制路径的离线量图。固定实例能逐处重查；随机数、进度、婚配与玩家摆放由存档决定。未取某一个玩家存档作为全游戏频次样本。下一步由用户从卧室图选定尺寸，再决定是否试改一个房间。"]
    (OUT/"README.md").write_text("\n".join(s)+"\n",encoding="utf-8")


def main():
    ap=argparse.ArgumentParser(description="按游戏世界标尺制作比例盘点图")
    ap.add_argument("--evidence",type=Path,default=EVIDENCE)
    ap.add_argument("--native-export",type=Path,help="从 check_runtime.gd 导出的 JSON 刷新原生展品登记")
    args=ap.parse_args()
    changed=subprocess.run(["git","diff","--name-only",BASE,"--","assets","config","core","runtime","ui","data","tools/art","tools/qa/world_catalog","tools/qa/catch_audit"],cwd=ROOT,check=True,capture_output=True)
    if changed.stdout.strip():
        raise SystemExit("输入与 b8f338bf7 不同；请使用该基线或仅含报告的提交。")
    OUT.mkdir(parents=True,exist_ok=True)
    inv=Inventory()
    scan(inv)
    native_hash=hashlib.sha256(json.dumps(sorted(inv.engine_counts),ensure_ascii=False,separators=(",",":")).encode()).hexdigest()
    if native_hash!="c9e692b9e956465de053f16489953945a3e2951afe3f7bc32329559f548ad393":
        raise ValueError("场景与 Godot 原生逐节点挡格结果不同")
    doc=config("items_v2")
    people(inv)
    creatures(inv,doc)
    homes(inv,doc)
    doors_and_fests(inv)
    wild(inv,doc)
    more(inv)
    story(inv)
    alternate_rulers(inv)
    exhibits(inv,args.native_export)
    details(inv)
    size_table(inv)
    doors=openings(inv)
    issues=compare(inv)
    table("不一致清单",("类别","分组","编号","物件","现宽高格","比较轴当前格","其他同类中位格","相除倍率","集中同伴数/同伴数","复核理由","比较方向"),issues)
    extra=appendix(inv)
    titles=render(inv,args.evidence)
    markdown(inv,titles,issues,doors,args.evidence,extra)
    for path in (OUT/"图").glob("*.jpg"):
        assert 0<path.stat().st_size<1_000_000,path
    print(f"已核验 {len(inv.map_names)} 张地图，{len(inv.items)} 项尺寸，{len(titles)} 张分类全家福。")


if __name__=="__main__":
    main()

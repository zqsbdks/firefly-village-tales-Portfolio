"""保存逐户完整出图请求；仅写本批文档，不调用出图 API。"""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
BATCH = ROOT / "art_work/style_variety_formal_20261109/houses"
refs = [f"docs/art/references/{n}.png" for n in ["01_基础画风", "02_自然与物产", "03_器具与用品"]]
designs = json.loads((BATCH / "house_designs.json").read_text(encoding="utf-8"))["records"]
geometries = {h["id"]: h for h in json.loads((BATCH / "geometry.json").read_text(encoding="utf-8"))["houses"]}
records = []
for d in designs:
    g = geometries[d["id"]]
    w, h = g["formal_canvas_px"]
    x, y = g["formal_door_base_px"]
    prompt = f'''用途：stylized-concept，清透农场正式春季地图房屋素材，编号{d["id"]}，{d["name"]}。一张只画这一栋完整房子。
输入图1为首要画风基准；图2、图3为同套分类参考；图4为本户现有正式建筑，仅用于现有体量、门和人的尺度参考。沿用前三图的简洁清新田园手绘风，不继承图4密集碎纹理。不是九宫格，不是建筑照片，不是3D渲染，不是像素画，不是水彩纸纹。
画法五条：以门和人为尺度，细节少而大；不要碎纹理，不画苔藓斑点、碎裂纹、密集木纹、零碎花点；深棕、深蓝灰、深绿本色细描边，植物也描边，不用粗黑线；左上受光，先分亮中暗三档大色块，少量柔和过渡；按实际游戏显示大小仍能看清来画，不添加放大才看得清的细节。
住户与设计：{d["design_prompt"]}
准确构图：四分之三俯视，同时看到宽阔屋顶顶面与正面墙门，屋脊横向，正面横平竖直，所有竖线竖直，不是等距斜角，不显示大片侧墙。完整独栋占画布约85%，四周留干净背景，不裁任何屋檐。
尺寸目标：现有占地{g["rect_tiles"][2]}×{g["rect_tiles"][3]}格，每格64源像素；后续成品画布{w}×{h}，主体宽高比约{w/h:.3f}。门扇高约占整栋高度{128/h*100:.1f}%，门宽占整栋宽度{80/w*100:.1f}%（门高2格、门宽1至1.5格，人物高1.6格）；不要把门画得巨大，不靠整栋拉大制造高楼。主入口只一处，朝南正对画面，门中心在主体总宽从左起{x/w*100:.1f}%处。门前低门槛最外沿与整栋最低接地线同高，不画高台、架空立柱底座或悬空木地板。门边地基完整贴地，台阶最多矮一级，门口无遮挡。
建筑主体和门窗比例为硬约束，装饰可少不能堆满；无人物、无动物、无随机宠物。春季白天，普通玻璃窗不发光，烟囱若有只露口不画烟；不画飘动物、粒子、四季或动画。
输出：高分辨率独栋，真实可裁出的主体宽至少1000像素。背景必须纯品红#FF00FF平涂，建筑和背景颜色界线清楚；不要透明棋盘、地面、草地小岛、树木背景、地面投影、底座、标注、尺寸线、网格、文字、水印。招牌只画少量明确图案，按本户说明执行。'''
    inputs = [{"path": p, "sha256": hashlib.sha256((ROOT / p).read_bytes()).hexdigest()} for p in refs + [g["existing_asset"]]]
    records.append({"id": d["id"], "name": d["name"], "prompt": prompt, "inputs": inputs, "raw_file": f"art_work/style_variety_formal_20261109/houses/raw/{d['id']}_v1.png", "transparent_background": False})
(BATCH / "raw").mkdir(exist_ok=True)
(BATCH / "prompts.json").write_text(json.dumps({"records": records}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(json.dumps(records, ensure_ascii=False))

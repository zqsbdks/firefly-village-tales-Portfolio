# 风格多样化正式素材（衣服、家具、房子、装饰）网页版 ChatGPT 批量出图的提示词和分组。
# 读四类的续做清单，写出 art_work/style_variety_formal_20261109/web_batch/ 下的
#   prompts_web.json（每组一串图，cc_items.js 的格式）、queue_web.json（领组顺序）、uploads.json（上传名 → 项目内原图）。
# 用法：python -X utf8 tools/art/style_variety_web/build_web_prompts.py
import json, hashlib, os, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
B = 'art_work/style_variety_formal_20261109'
OUT = os.path.join(ROOT, B, 'web_batch')

VIEW = ('视角（必须）：和星露谷一样的四分之三俯视：正面正对画面、看得到顶面和正面、横平竖直，'
        '不要等距斜视、不要斜 45 度、不要露出侧面。')
STYLE5 = ('画法：清新田园手绘、带细本色描边的精细卡通插画；①以门和人为尺度，细节少而大，一件只画少数几个大特征；'
          '②不要碎纹理、密集木纹、锈点、斑点和碎花点，材质靠几块大色面和少量结构线；'
          '③深棕、深蓝灰、深绿等本色细描边，不用接近黑色的粗线，不加白边、发光边；'
          '④左上受光，先分亮、中、暗三档大块，再补少量过渡；⑤按缩进游戏后还能看清的程度画，不为放大展示加细节。'
          '不是照片、3D 渲染、像素颗粒或水彩纸纹，不发光，不画塑料镜面碎亮点。')
BG = '纯品红 #FF00FF 平涂背景，无渐变；不要地面、落地投影、光晕、文字、标签、尺寸线、格线、棋盘格。'

uploads = {}  # 上传名 -> 项目内路径


def up(name, path):
    p = path.replace('\\', '/')
    if not os.path.exists(os.path.join(ROOT, p)):
        sys.exit('缺文件 ' + p)
    if name in uploads and uploads[name] != p:
        sys.exit('上传名冲突 ' + name)
    uploads[name] = p
    return name


FIX = [up('sv_r1.jpg', 'docs/art/references/01_基础画风.png'),
       up('sv_r2.jpg', 'docs/art/references/02_自然与物产.png'),
       up('sv_r3.jpg', 'docs/art/references/03_器具与用品.png')]


def tag(cat, fname):
    return 'CC|to:%s/%s/raw|%s' % (B, cat, fname)


def load(p):
    return json.load(open(os.path.join(ROOT, B, p), encoding='utf-8'))


lanes, queue = {}, []

# ---------------- 房子：一户一个对话 ----------------
houses = load('houses/prompts.json')['records']
H06_FIX = ('\n重画要求（本户第 2 版）：上一版过度沿用旧式蓝瓦双层山墙，现代感不足。这次改成现代简洁的诊所住宅：'
           '浅暖灰泥抹灰的方正体块，低缓单坡或平直屋顶（不要蓝瓦、不要多层山墙），一排水平宽窗、简洁门廊雨棚；'
           '仍按本户设计说明的门面与招牌要求。')
for h in houses:
    hid = h['id']
    if hid in ('H01', 'H02', 'H03', 'H04', 'H05'):
        continue
    ver = 'v2' if hid == 'H06' else 'v1'
    ref = h['inputs'][3]['path']
    refname = up('sv_hb_%s.jpg' % hid.lower(), ref)
    text = h['prompt'].replace('输入图1为首要画风基准', '请直接画图。输入图1为首要画风基准')
    if hid == 'H06':
        text += H06_FIX
    text += '\n' + VIEW
    lane = 'sv_h' + hid[1:]
    lanes[lane] = [{'tag': tag('houses', '%s_%s.png' % (hid, ver)), 'full': text, 'prompt': text,
                    'files': FIX + [refname], 'attach': [refname],
                    'meta': {'cat': 'houses', 'id': hid, 'ver': ver, 'inputs': [uploads[n] for n in FIX + [refname]]}}]
    queue.append(lane)

# 第 2 版：处理后门高偏离约 2 格（128 成品像素）的房子，附布局框图重画（原因写进生成记录）
REDO_H = {'H07': '门偏小（104）', 'H10': '门偏大（168）', 'H13': '门偏大（175）', 'H15': '门偏小（102）',
          'H16': '门偏小（107）', 'H17': '门偏小（93）', 'H18': '门偏小（99）', 'H20': '门偏小（99）'}
GUIDE = ('\n重画要求（本户第 2 版）：上一版整栋的宽高比和门的位置没照占地画，缩进地图后%s，门要约为主角身高的 1.25 倍。'
         '这次严格按图5 的布局框画：浅灰大框是整栋房子（含屋顶、烟囱、门前台阶）应占满的范围，整栋外形的宽高比照它；'
         '蓝色小框是唯一大门的位置和大小，门扇的高、宽和左右位置与蓝框一致，门前台阶落在大框底边。'
         '需要时减少楼层、压低屋顶或加宽墙面来配合，不要把门画大或画小。房子的设计、配色、门面特色照上一版和本户说明。'
         '布局框只用来定比例，不要把框、线、灰底画进图里。')
for h in houses:
    hid = h['id']
    if hid not in REDO_H:
        continue
    ref = h['inputs'][3]['path']
    refname = up('sv_hb_%s.jpg' % hid.lower(), ref)
    gname = up('sv_hg_%s.jpg' % hid.lower(), B + '/houses/guides/%s_guide.png' % hid)
    text = h['prompt'].replace('输入图1为首要画风基准', '请直接画图。输入图1为首要画风基准') + GUIDE % REDO_H[hid] + '\n' + VIEW
    lane = 'sv_h' + hid[1:] + 'r'
    lanes[lane] = [{'tag': tag('houses', '%s_v2.png' % hid), 'full': text, 'prompt': text,
                    'files': FIX + [refname, gname], 'attach': [refname, gname],
                    'meta': {'cat': 'houses', 'id': hid, 'ver': 'v2', 'inputs': [uploads[n] for n in FIX + [refname, gname]]}}]
    queue.append(lane)

# ---------------- 家具：一套一个对话 ----------------
specs = load('furniture/specs.json')
FOUR = {'f01_02', 'f02_01', 'f03_01', 'f05_02', 'f06_01', 'f08_01', 'f09_01', 'f09_05',
        'f01_04', 'f02_05', 'f03_04', 'f04_04', 'f05_04', 'f06_04', 'f08_04', 'f09_04', 'f07_05'}
DONE_F = {'f01_01': 'raw/f01_01_v1.png', 'f04_01': 'raw/f04_01_v1.png', 'f07_01': 'raw/f07_01_v1.png'}
BED_DIR = ('左上朝下（床头在上、床尾朝画面下方）；右上朝上（床尾在上、床头靠近观者）；'
           '左下朝左（床头在右、床尾朝画面左方）；右下朝右（床头在左、床尾朝画面右方）')
SEAT_DIR = ('左上正面朝下（靠背在上、座位开口朝画面下方）；右上背面朝上（靠背朝观者、座位开口在远侧）；'
            '左下正面朝左（座位开口朝画面左方）；右下正面朝右（座位开口朝画面右方）')


def furn_prompt(st, it, n, prev_raw, follow):
    ref_no = it['format_reference'].split('/')[-1].split('_')[1]
    head = ('请直接画图。任务：为清透农场画正式可摆放家具，%s「%s」第%d件：%s。用途：地图摆设母版（之后从同一张缩出地图图和背包图标）。\n'
            % (st['id'], st['name'], n, it['name']))
    if follow:
        head += ('继续本对话这一套家具，画法、配色、描边粗细、细节量和前面几张完全相同。图1～图3 仍是对话开头那三张固定画风参考（图1 为主）；'
                 '本条附图是新的图4：上一批家具原图，只参照视角、物件分离和简洁材质的格式，不照抄它的设计。\n')
    else:
        head += ('图1 是首要画风基准；图2、图3 是同一套分类参考；图4 是上一批家具原图，只参照视角、物件分离和简洁材质的格式，不照抄它的设计'
                 + ('；图5 是本套已画好的第1件，本套配套的材质、配色与画法以它为准' if prev_raw else '') + '。\n')
    body = '本套风格：%s\n本件结构：%s\n' % (st['style'], it['design'])
    layer = it['layer']
    if layer == '贴地':
        body += '这是平铺在地上的地毯，毯面是横平竖直的长方形（或规则形状），正对画面，四边都看得到，不要透视变形。\n'
    elif layer == '墙面':
        body += '这是挂在墙上的东西：正面正对画面，横平竖直，只画它本身和挂点，不画墙。\n'
    elif layer == '吊挂':
        body += '这是从天花板吊下的灯：画出顶部一小段吊绳或吊杆，灯是熄灭状态，不画发光和光晕。\n'
    if '灯' in it['name'] and layer != '吊挂':
        body += '灯是熄灭状态，不画发光、光晕和亮灯的灯罩。\n'
    body += STYLE5 + '\n' + VIEW + '\n'
    size = ('尺寸：地图版主体宽约 %d 源像素（一格 64 源像素，主角高 104 源像素），占地约 %d×%d 格；原稿用更高分辨率画，之后只缩不放。\n'
            % (it['width_px'], it['footprint_tiles'][0], it['footprint_tiles'][1]))
    if it['id'] in FOUR:
        dirs = BED_DIR if '床' in it['name'] else SEAT_DIR
        out = ('输出：严格 2 行 2 列，共四个完整方向的同一件%s，等大、同尺度、相同构造：%s。'
               '四个方向的光都从画面左上来，不能直接左右镜像亮暗。每格居中、留足边距、相互分开不接触，不切掉腿。画面正方形。'
               % (it['name'], dirs))
    else:
        out = '输出：只画这一件（朝下的主视图），居中占画布约 80% 宽，四周留干净空隙，完整不裁切；不要画人物和别的家具，不要多视图。'
    return head + body + size + out + BG


for st in specs['sets']:
    lane = 'sv_' + st['id'].lower()
    lst = []
    prev_raw = None
    for n, it in enumerate(st['items'], 1):
        if it['id'] in DONE_F:
            prev_raw = up('sv_fprev_%s.jpg' % st['id'].lower(), B + '/furniture/' + DONE_F[it['id']])
            continue
        ref_no = it['format_reference'].split('/')[-1].split('_')[1]
        refname = up('sv_furn_%s.jpg' % ref_no, B + '/furniture/raw/references/furn_%s.png' % ref_no)
        first = not lst
        files = FIX + [refname] + ([prev_raw] if prev_raw else [])
        lst.append({'tag': tag('furniture', '%s_v1.png' % it['id']),
                    'full': furn_prompt(st, it, n, prev_raw, False),
                    'prompt': furn_prompt(st, it, n, None, True),
                    'files': files, 'attach': [refname],
                    'meta': {'cat': 'furniture', 'id': it['id'], 'ver': 'v1', 'four_dir': it['id'] in FOUR,
                             'inputs_first': [uploads[x] for x in files], 'inputs_follow': [uploads[refname]]}})
    lanes[lane] = lst
    queue.append(lane)

# ---------------- 装饰：按小类分对话 ----------------
decor = {d['id']: d for d in load('decor/制作清单.json')}
DESC = {
    'D02': ('室内小物·复古工业', '宽口搪瓷收纳罐：圆筒罐身、宽口沿，奶白搪瓷配一圈深蓝口沿，罐身一个简单大图形（一片叶子），罐里空着'),
    'D03': ('室内小物·现代', '玻璃书挡：一整块弧面厚玻璃立在小底座上，淡青透明感靠一块淡冷阴影表现，不做镜面碎光，不画书'),
    'D04': ('室内布艺·北欧', '叶纹方抱枕：奶油色布面方抱枕，正面一片大叶纹，暖绿色包边，四角圆鼓'),
    'D05': ('室内布艺·海岸', '宽条桌旗：一条长布平铺，少量蓝白宽条，两端平整下垂的一小段，端头短穗只画成一条整齐边'),
    'D06': ('室内布艺·复古流行', '拼色盖毯：折叠成方块的厚盖毯，两三块橙、奶油、芥末黄大色面，不画流苏细线'),
    'D07': ('墙面陈设·复古', '扇形木框挂钟：蜜棕木框扇形外轮廓，奶白表盘，只有四个大刻度和两根指针'),
    'D08': ('墙面陈设·现代西洋', '薄拱挂镜：一段连续的细拱形框（浅金或浅木），镜面是淡灰蓝大色面加一道斜的淡亮面，不画倒影'),
    'D09': ('墙面陈设·研究日常', '木框标本画：方木框，奶白衬纸上一只常见甲虫的简洁观察图（不是神明或真相图示），无文字'),
    'D10': ('室内灯·北欧', '圆锥罩矮台灯：麦黄圆锥灯罩、浅木细灯杆、灰绿圆底座'),
    'D11': ('室内灯·工业', '折臂工作台灯：两段粗灯臂与两个大关节，深蓝灰搪瓷灯罩，厚圆底座'),
    'D12': ('室内灯·和式', '方纸罩桌灯：细木方框、四面整片奶白纸罩、少量横梁，方木底'),
    'D13': ('户外灯·工业现代', '金属方框路灯：一根蓝灰方柱，顶上一个蓝灰方框灯箱、奶油色玻璃面，方底座'),
    'D14': ('户外灯·现代', '乳白庭院柱灯：短矮的乳白圆角柱身，顶部圆角灯罩，深灰底座，现代住宅门前用'),
    'D15': ('户外灯·田园', '藤罩吊灯：圆鼓形宽织藤灯罩，顶上一段吊绳，挂在门廊下用'),
    'D16': ('观叶植物·现代北欧', '白陶盆橡皮树：奶白圆柱陶盆，一根直茎上三四片大而厚的深绿叶，不画果实'),
    'D17': ('观叶植物·西洋', '高脚陶盆与蕨叶：简单的赤陶高脚盆，盆里一团蕨叶向四周垂下，叶团先分大块明暗'),
    'D18': ('观叶植物·田园', '藤篮吊盆：顶上三根吊绳汇成一点，宽织藤篮，篮里垂下几串大叶藤蔓'),
    'D19': ('户外摆设·海岸', '海岸鸟巢箱：白木箱体、蓝灰小坡屋顶、正面一个圆形入口，立在一根短木柱上'),
    'D20': ('户外摆设·工业', '阶梯金属花架：深蓝灰细金属框，两层前后错开的宽木平台，平台上空着或只放一两个空盆'),
    'D21': ('户外摆设·田园西洋', '庭院鸟浴盆：浅石盘、粗立柱、宽底座的固定石造摆设，盘里一层浅水色面'),
    'D22': ('招牌·咖啡店', '杯形店招：一块挂在短铁支架上的木招牌，牌上只有一只清楚的咖啡杯剪影，无字'),
    'D23': ('招牌·复古手作', '线轴形店招：从短横杆上挂下的一块大线轴形木牌，牌身缠一圈莓红线，无字'),
    'D24': ('招牌·工业', '双锤形店招：薄铁支架上挂一块牌子，牌上两把交叉的简洁锤头图形，无字'),
    'D25': ('节日装饰·日常庆典', '宽条纸旗挂架：蜜棕木立架两根立柱一根横梁，横梁下挂三面大三角纸旗，浅蓝浅黄宽条'),
    'D26': ('节日装饰·复古', '彩色玻璃风铃：一只浅蓝彩色玻璃铃体，下面挂一条宽纸条，顶部一小段吊绳，不画细碎珠串'),
    'D27': ('节日装饰·田园', '织带门环：一个宽布条缠成的圆环，底部一个大蝴蝶结，点缀少量观赏绿叶，不带宗教含义'),
}
SURF = {
    '桌面': '这是放在桌面上的小物件，底部平稳着地。',
    '家具表面': '这是放在沙发、床或桌面上的布艺，形状自然平整。',
    '墙面': '这是挂在墙上的东西：正面正对画面，横平竖直，只画它本身和挂点，不画墙。',
    '吊挂': '这是吊挂的东西：画出顶部吊绳到挂点，下面悬空，不画天花板。',
    '地面': '这是立在地面上的摆设，底座平稳。',
    '门面': '这是挂在门上的装饰：正面正对画面，只画它本身和顶部挂绳，不画门。',
}
DGROUPS = [('sv_da', ['D02', 'D03', 'D04', 'D05', 'D06']), ('sv_db', ['D07', 'D08', 'D09']),
           ('sv_dc', ['D10', 'D11', 'D12', 'D15']), ('sv_dd', ['D13', 'D14', 'D19', 'D21']),
           ('sv_de', ['D16', 'D17', 'D18', 'D20']), ('sv_df', ['D22', 'D23', 'D24']),
           ('sv_dg', ['D25', 'D26', 'D27'])]


def decor_prompt(d, follow):
    cls, shape = DESC[d['id']]
    w, h = d['map_box_px']
    head = '请直接画图。任务：为清透农场画一件正式装饰母稿：%s %s（%s）。用途：地图摆设（之后从同一张缩出地图图和背包图标）。\n' % (d['id'], d['name'], cls)
    if follow:
        head += ('继续本对话这一批装饰，画法、描边粗细、细节量和前面几张完全相同。图1～图3 仍是对话开头那三张固定画风参考（图1 为主）；'
                 '本条附图是新的图4：上一批同类原图，只参考摆好的视角、物件分离格式和细节量，不照抄它的设计。\n')
    else:
        head += '图1 是首要画风基准；图2、图3 是同一套分类参考；图4 是上一批同类原图，只参考摆好的视角、物件分离格式和细节量，不照抄它的设计。\n'
    body = '造型：%s。%s' % (shape, SURF[d['placement_surface']])
    if '灯' in d['name']:
        body += '灯是熄灭状态，不画发光、光晕和亮灯。'
    if d['id'] in ('D16', 'D17', 'D18'):
        body += '植物有明显的盆器，不画花果、不画可采摘的东西。'
    body += '\n' + STYLE5 + '\n' + VIEW + '\n'
    size = ('尺寸：地图版有效主体约 %d×%d 源像素（一格 64×64 源像素，主角高 104 源像素），按缩小后仍清楚来设计；'
            '现在画分辨率充足的独立母稿，主体最长边至少 650 像素，居中完整，留少量空白。\n' % (w, h))
    out = '输出：只画这一件，不画多视图。' + BG
    return head + body + size + out


for lane, ids in DGROUPS:
    lst = []
    for i in ids:
        d = decor[i]
        ref = d['reference']
        refname = up('sv_dref_%s' % ref.replace('.png', '.jpg'), B + '/decor/references/' + ref)
        lst.append({'tag': tag('decor', '%s_v1.png' % i), 'full': decor_prompt(d, False), 'prompt': decor_prompt(d, True),
                    'files': FIX + [refname], 'attach': [refname],
                    'meta': {'cat': 'decor', 'id': i, 'ver': 'v1', 'inputs_first': [uploads[x] for x in FIX + [refname]],
                             'inputs_follow': [uploads[refname]]}})
    lanes[lane] = lst
    queue.append(lane)

# 家具第 2 版：f07_04 窄吧台第 1 版画成矮长柜
for st in specs['sets']:
    for n, it in enumerate(st['items'], 1):
        if it['id'] != 'f07_04':
            continue
        ref_no = it['format_reference'].split('/')[-1].split('_')[1]
        refname = up('sv_furn_%s.jpg' % ref_no, B + '/furniture/raw/references/furn_%s.png' % ref_no)
        prev = up('sv_fprev_f07.jpg', B + '/furniture/raw/f07_01_v1.png')
        text = furn_prompt(st, it, n, prev, False) + ('\n重画要求（第 2 版）：上一版画成了矮长柜。吧台是站着用的高台：台面高度约到主角胸口（约 1.2 格高），'
                                                    '正面一整块立板、窄长的厚木台面、台面下沿一道细金属边，下方一根金属踏脚杆；宽约 3 格。')
        lanes['sv_f07_04r'] = [{'tag': tag('furniture', 'f07_04_v2.png'), 'full': text, 'prompt': text, 'files': FIX + [refname, prev],
                                'attach': [refname], 'meta': {'cat': 'furniture', 'id': 'f07_04', 'ver': 'v2', 'four_dir': False,
                                                              'inputs_first': [uploads[x] for x in FIX + [refname, prev]]}}]
        queue.append('sv_f07_04r')

# 装饰第 2 版：D03 的玻璃透出了品红底，去底后残留品红
d = decor['D03']
refname = up('sv_dref_furn_11.jpg', B + '/decor/references/furn_11.png')
text = decor_prompt(d, False) + '\n重画要求（第 2 版）：玻璃部分用不透明的淡青色大色面画，不要画成透明、不要透出背景的品红色；玻璃边缘用深一点的青灰描边。'
lanes['sv_d03r'] = [{'tag': tag('decor', 'D03_v2.png'), 'full': text, 'prompt': text, 'files': FIX + [refname], 'attach': [refname],
                     'meta': {'cat': 'decor', 'id': 'D03', 'ver': 'v2', 'inputs_first': [uploads[x] for x in FIX + [refname]]}}]
queue.append('sv_d03r')

# ---------------- 衣服：一款一个对话（男走、男跑、女走、女跑；帽子男、女） ----------------
jobs = load('clothes/jobs.json')['jobs']
PROT = {'art_work/characters_20261108/raw/protagonist_walk.png': 'sv_pwalk.jpg',
        'art_work/characters_20261108/raw/protagonist_run.png': 'sv_prun.jpg',
        'art_work/characters_20261108/raw/protagonist_female_walk.png': 'sv_fwalk.jpg',
        'art_work/characters_20261108/raw/protagonist_female_run.png': 'sv_frun.jpg'}
for p, n in PROT.items():
    up(n, p)
done_c = {'c04_m_walk_v1'}
c04_prev = up('sv_cprev_c04.jpg', B + '/clothes/raw/c04_m_walk_v1.png')
order = {('male', 'walk'): 0, ('male', 'run'): 1, ('female', 'walk'): 2, ('female', 'run'): 3, ('male', 'idle'): 0, ('female', 'idle'): 1}
by_item = {}
for j in jobs:
    by_item.setdefault(j['item_id'], []).append(j)
FOLLOW = ('继续画同一款「%s」的下一张：衣服（或帽子、鞋、配饰）的设计、配色、结构和画法必须和本对话前面那张完全一致。'
          '图1～图3 仍是对话开头那三张固定画风参考（图1 为主）。本条附了两张图：第一张是新的图4（上一批同类原图，只作排版格式参考），'
          '第二张是新的图5（这次%s）。以下要求照旧：\n')
for item, js in sorted(by_item.items()):
    js = sorted(js, key=lambda j: order[(j['hero'], j['motion'])])
    lst = []
    for j in js:
        if j['id'] in done_c:
            continue
        fmt = j['inputs'][3]
        fmtname = up('sv_cref_%s' % os.path.basename(fmt).replace('.png', '.jpg'), fmt)
        prot = PROT[j['inputs'][4]]
        files = FIX + [fmtname, prot]
        full = j['prompt']
        if item == 'C04':
            files = files + [c04_prev]
            full += '\n图6 是本款已经完成的男主角走路版，衣服的设计、配色和结构以它为准，这次照它画在图5 上。'
        what = '要适配的主角原图，帽子按它的头型和大小适配' if j['slot'] == 'hat' else '要逐格改画的主角原图'
        lst.append({'tag': tag('clothes', j['id'] + '.png'), 'full': full,
                    'prompt': (FOLLOW % (j['name'], what)) + j['prompt'],
                    'files': files, 'attach': [fmtname, prot],
                    'meta': {'cat': 'clothes', 'id': j['id'], 'ver': 'v1', 'inputs_first': [uploads[x] for x in files],
                             'inputs_follow': [uploads[fmtname], uploads[prot]]}})
    lane = 'sv_' + item.lower()
    lanes[lane] = lst
    queue.append(lane)

# 衣服第 2 版：处理或自动筛查发现姿势和原主角帧对不上（脸漏进衣服层、裙子出现碎片）的跑步版
REDO_C = {'c01_f_run': '第 13 帧起姿势和原帧对不上，脸和头发漏进衣服层', 'c02_m_run': '头部对齐后整帧移出格子 31 像素，姿势偏离原帧',
          'c06_f_run': '头部对齐后整帧移出格子 33 像素，姿势偏离原帧', 'c05_f_run': '裙子在跑步帧出现碎片，约两成像素落在原身体轮廓外',
          'c07_f_run': '裙子在跑步帧出现碎片，约两成像素落在原身体轮廓外', 'c08_f_run': '短裤在跑步帧出现碎片，约 18% 像素落在原身体轮廓外'}
POSE = ('\n重画要求（本件第 2 版）：上一版%s。这次每一格都要照图5 对应格子的姿势逐格改画：哪条腿在前、膝盖弯曲、手臂前后、身体前倾和头的位置都与图5 完全相同，'
        '只把衣服换掉；不要自己重新设计跑步动作、不要调换帧的顺序。图6 是本款已采用的同一主角走路版，衣服的设计、配色和结构以它为准。')
for j in jobs:
    base = j['id'][:-3]
    if base not in REDO_C:
        continue
    fmt = j['inputs'][3]
    fmtname = up('sv_cref_%s' % os.path.basename(fmt).replace('.png', '.jpg'), fmt)
    prot = PROT[j['inputs'][4]]
    walk = base.replace('_run', '_walk')
    dref = up('sv_cdes_%s.jpg' % walk, B + '/clothes/raw/%s_v1.png' % walk)
    text = j['prompt'] + POSE % REDO_C[base]
    lane = 'sv_' + base + 'r'
    lanes[lane] = [{'tag': tag('clothes', base + '_v2.png'), 'full': text, 'prompt': text, 'files': FIX + [fmtname, prot, dref],
                    'attach': [fmtname, prot, dref], 'meta': {'cat': 'clothes', 'id': j['item_id'], 'ver': 'v2',
                                                             'inputs_first': [uploads[x] for x in FIX + [fmtname, prot, dref]]}}]
    queue.append(lane)

os.makedirs(OUT, exist_ok=True)
json.dump(lanes, open(os.path.join(OUT, 'prompts_web.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
json.dump(queue, open(os.path.join(OUT, 'queue_web.json'), 'w', encoding='utf-8'), ensure_ascii=False)
ups = {n: {'path': p, 'sha256': hashlib.sha256(open(os.path.join(ROOT, p), 'rb').read()).hexdigest()} for n, p in uploads.items()}
json.dump(ups, open(os.path.join(OUT, 'uploads.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('组', len(lanes), '张', sum(len(v) for v in lanes.values()), '上传', len(uploads))

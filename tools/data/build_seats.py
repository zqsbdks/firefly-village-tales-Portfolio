# 座位表（2026-11-12 用户要求能坐，家园会话；做法见 docs/gameplay/座位与坐下.md）：生成 config/seats.json。
# 量法：在家具地图图上（源像素，左上角是 0,0）量每个座位的“坐点”和“前挡”。
#   坐点：坐姿是腰（坐椅子、坐地上）、泡汤是水面、躺是头的正中；“h”是坐点离图底边多高（世界单位，图底边就是家具脚底）。
#   前挡：家具里画在人前面、挡住腿脚的部分（扶手、椅背朝外时的椅背、桌沿、被子、池边），从家具图里按矩形切出来，叠在人上面。
# 朝左量好，朝右按图宽镜像出来（图都是左右对称画的）。没有四向图的只有 down。
# pose：chair 坐椅子、floor 坐地上（跪坐，只有朝下、朝上）、lie 躺、bath 泡汤。
# face：dir 跟家具朝向；down/up/left/right 固定；any 跟人坐下时的朝向（凳子、坐垫，主管 2026-11-12 定）。
# 躺的 face 是床的朝向（down：床头在上、人脚朝外）；双层床这种横着躺的在座位上单独写。
# 用法：uv run --offline --with pillow python -X utf8 tools/data/build_seats.py
import json, os, struct
try:
	from PIL import Image
	def _png_size(path):
		return Image.open(path).size
except ImportError:
	def _png_size(path):
		with open(path, 'rb') as f:
			data = f.read(24)
		return struct.unpack('>II', data[16:24])

SV = 'assets/map_interior/style_variety/%s_%s_map.png'
OLD = 'assets/items/furniture/%s_map.png'
DECOR = 'assets/items/decor/%s_map.png'
# 拆开单画的椅凳（2026-11-16，清单 docs/art/座位家具拆分_20261116.md，图和收进位置在 assets/map_interior/seating/）
SEAT4 = 'assets/map_interior/seating/%s_%%s.png'   # 四向椅子：<名>_down/up/left/right
SEAT1 = 'assets/map_interior/seating/%s.png'       # 四面通用的凳子、坐垫：只有一张

# 有没有靠背（back，2026-11-16 用户：人没坐在凳子上）：凳子、长凳写 back: False，坐的人画在凳子前面、屁股落在凳面上、只露出凳腿，
#   不切前挡（表里写的 front 不用）。有靠背的椅子朝上坐（人背对镜头）整把椅子盖在人身上（主管 11-16 解开星露谷的前景图核对过：
#   它画的就是背对镜头那一面的整把椅子），照表里写的整张。
# 家族：{pose, face, path（只有一张图的）或 path4（四向各一张，%s 填方向；都不写就是 style_variety 的四向图）, fixed（靠墙放、不拉出来）, back（有没有靠背，默认有）,
#   dirs: {方向: {seats: [[x, y] 或 [x, y, face]], front: [[x, y, 宽, 高]]}}}
CHAIR = 'chair'
FAMILIES = {
	# 四向椅子（style_variety，1×1）
	'f01_02': {'pose': CHAIR, 'face': 'dir', 'dirs': {
		'down': {'seats': [[30, 24]], 'front': []},
		'up': {'seats': [[30, 10]], 'front': [[0, 10, 61, 32]]},
		'left': {'seats': [[26, 26]], 'front': []}}},
	'f02_01': {'pose': CHAIR, 'face': 'dir', 'dirs': {
		'down': {'seats': [[36, 60]], 'front': [[2, 40, 18, 28], [52, 40, 18, 28]]},
		'up': {'seats': [[36, 50]], 'front': [[0, 0, 71, 99]]},
		'left': {'seats': [[30, 56]], 'front': [[2, 44, 50, 20]]}}},
	'f03_01': {'pose': CHAIR, 'face': 'dir', 'dirs': {
		'down': {'seats': [[28, 42]], 'front': []},
		'up': {'seats': [[28, 32]], 'front': [[4, 0, 48, 22], [6, 22, 10, 26], [40, 22, 10, 26], [0, 46, 56, 29]]},
		'left': {'seats': [[26, 42]], 'front': []}}},
	'f04_01': {'pose': CHAIR, 'face': 'dir', 'dirs': {
		'down': {'seats': [[36, 44]], 'front': [[2, 26, 16, 36], [54, 26, 18, 36]]},
		'up': {'seats': [[37, 30]], 'front': [[0, 0, 74, 66]]},
		'left': {'seats': [[22, 44]], 'front': [[24, 28, 45, 34]]}}},
	'f05_02': {'pose': CHAIR, 'face': 'dir', 'dirs': {
		'down': {'seats': [[28, 46]], 'front': []},
		'up': {'seats': [[28, 40]], 'front': [[0, 0, 57, 68]]},
		'left': {'seats': [[22, 42]], 'front': []}}},
	'f06_01': {'pose': CHAIR, 'face': 'dir', 'dirs': {
		'down': {'seats': [[36, 52]], 'front': [[2, 24, 16, 68], [54, 24, 18, 68]]},
		'up': {'seats': [[37, 40]], 'front': [[0, 0, 75, 77]]},
		'left': {'seats': [[24, 50]], 'front': [[4, 34, 34, 12], [22, 56, 42, 37]]}}},
	'f07_01': {'pose': CHAIR, 'face': 'dir', 'dirs': {
		'down': {'seats': [[28, 42]], 'front': []},
		'up': {'seats': [[30, 38]], 'front': [[4, 0, 52, 26], [6, 26, 10, 24], [44, 26, 10, 24], [0, 50, 60, 25]]},
		'left': {'seats': [[24, 44]], 'front': []}}},
	'f08_01': {'pose': CHAIR, 'face': 'dir', 'dirs': {
		'down': {'seats': [[36, 56]], 'front': [[2, 30, 16, 46], [54, 30, 18, 46]]},
		'up': {'seats': [[35, 40]], 'front': [[0, 0, 71, 69]]},
		'left': {'seats': [[30, 58]], 'front': [[2, 48, 58, 14]]}}},
	'f09_01': {'pose': CHAIR, 'face': 'dir', 'dirs': {
		'down': {'seats': [[36, 40]], 'front': [[2, 14, 16, 50], [54, 14, 18, 50]]},
		'up': {'seats': [[35, 30]], 'front': [[0, 0, 70, 62]]},
		'left': {'seats': [[20, 32]], 'front': [[2, 34, 50, 34]]}}},
	'f09_05': {'pose': CHAIR, 'face': 'dir', 'dirs': {
		'down': {'seats': [[30, 40]], 'front': []},
		'up': {'seats': [[30, 32]], 'front': [[0, 0, 60, 72]]},
		'left': {'seats': [[24, 40]], 'front': []}}},
	# 双人卡座：2×1，转左右时 1×2（两人一前一后）
	'f07_05': {'pose': CHAIR, 'face': 'dir', 'dirs': {
		'down': {'seats': [[44, 62], [92, 62]], 'front': [[2, 12, 18, 86], [116, 12, 20, 86]]},
		'up': {'seats': [[44, 40], [91, 40]], 'front': [[0, 0, 135, 100]]},
		'left': {'seats': [[24, 52], [26, 76]], 'front': [[0, 86, 87, 40]]}}},
	# 只朝下的
	'f02_04': {'pose': CHAIR, 'face': 'down', 'back': False, 'path': SV % ('f02_04', 'down'), 'dirs': {'down': {'seats': [[32, 18], [88, 18]], 'front': []}}},
	'furn_02_3': {'pose': CHAIR, 'face': 'down', 'path': OLD % 'furn_02_3', 'dirs': {'down': {'seats': [[22, 36]], 'front': []}}},
	'furn_01_4': {'pose': CHAIR, 'face': 'down', 'path': OLD % 'furn_01_4', 'dirs': {'down': {'seats': [[24, 38]], 'front': [[0, 18, 10, 44], [40, 18, 12, 44]]}}},
	'furn_01_5': {'pose': CHAIR, 'face': 'down', 'path': OLD % 'furn_01_5', 'dirs': {'down': {'seats': [[40, 30]], 'front': []}}},
	'furn_02_1': {'pose': CHAIR, 'face': 'down', 'path': OLD % 'furn_02_1', 'dirs': {'down': {'seats': [[36, 50], [84, 50]], 'front': [[0, 20, 20, 50], [100, 20, 20, 50]]}}},
	'furn_19_1': {'pose': CHAIR, 'face': 'any', 'back': False, 'path': OLD % 'furn_19_1', 'dirs': {'down': {'seats': [[18, 10]], 'front': []}}},
	'furn_01_3': {'pose': 'floor', 'face': 'any', 'path': OLD % 'furn_01_3', 'dirs': {'down': {'seats': [[20, 14]], 'front': []}}},
	# 户外（在农场按设备摆）；石桌石凳坐在右下的石凳上、面朝石桌（暂定）
	'decor_03_4': {'pose': CHAIR, 'face': 'down', 'path': DECOR % 'decor_03_4', 'dirs': {'down': {'seats': [[40, 32]], 'front': [[0, 16, 14, 22], [66, 16, 14, 22]]}}},
	# 村民手工长椅（主线奖励，户外）
	'ii_keep_01_4': {'pose': CHAIR, 'face': 'down', 'path': 'assets/items/placed/ii_keep_01_4_map.png', 'dirs': {'down': {'seats': [[30, 32]], 'front': []}}},
	'decor_07_5': {'pose': CHAIR, 'face': 'left', 'back': False, 'path': DECOR % 'decor_07_5', 'dirs': {'down': {'seats': [[62, 30]], 'front': []}}},
	# 地图专用图：商店街、看海坡的长椅（2 个座位，暂定，待地图会话核对）
	'park_bench': {'pose': CHAIR, 'face': 'down', 'path': 'assets/map_shop_street/spring/park_bench.png', 'dirs': {'down': {'seats': [[57, 56], [103, 56]], 'front': [[0, 31, 24, 52], [136, 31, 24, 52]]}}},   # 2026-11-22 比例尺重画 2.5×1.3 格
	# 田所牧场主屋门前的原木条凳（2026-11-24，没靠背，两个座位）
	'bench_log': {'pose': CHAIR, 'face': 'down', 'back': False, 'path': 'assets/map_shop_street/spring/bench_log.png', 'dirs': {'down': {'seats': [[46, 24], [114, 24]], 'front': []}}},
	'park_bench_h100': {'pose': CHAIR, 'face': 'down', 'path': 'assets/map_village_c/spring/park_bench_h100.png', 'dirs': {'down': {'seats': [[50, 64], [92, 64]], 'front': [[2, 38, 22, 62], [116, 38, 24, 62]]}}},
	# 床（躺）：坐点是头的正中，前挡是被子和床尾；双人床两个位置。床尾朝外看不到头的（朝上的高床尾）整张都挡住。
	'f01_04': {'pose': 'lie', 'face': 'dir', 'dirs': {
		'down': {'seats': [[68, 32]], 'front': [[0, 42, 0, 0]]},
		'up': {'seats': [[68, 56]], 'front': [[0, 0, 0, 48], [0, 62, 0, 0]]},
		'left': {'seats': [[128, 38]], 'front': [[0, 14, 118, 85]]}}},
	'f02_05': {'pose': 'lie', 'face': 'dir', 'dirs': {
		'down': {'seats': [[68, 52]], 'front': [[0, 72, 0, 0]]},
		'up': {'seats': [[68, 92]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[146, 56]], 'front': [[0, 26, 130, 108]]}}},
	'f03_04': {'pose': 'lie', 'face': 'dir', 'dirs': {
		'down': {'seats': [[68, 46]], 'front': [[0, 68, 0, 0]]},
		'up': {'seats': [[69, 80]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[150, 60]], 'front': [[0, 30, 134, 112]]}}},
	'f04_04': {'pose': 'lie', 'face': 'dir', 'dirs': {
		'down': {'seats': [[44, 42], [92, 42]], 'front': [[0, 56, 0, 0]]},
		'up': {'seats': [[48, 50], [92, 50]], 'front': [[0, 0, 0, 40], [0, 58, 0, 0]]},
		'left': {'seats': [[126, 36], [126, 56]], 'front': [[0, 20, 114, 97]]}}},
	'f05_04': {'pose': 'lie', 'face': 'dir', 'dirs': {
		'down': {'seats': [[68, 48]], 'front': [[0, 70, 0, 0]]},
		'up': {'seats': [[68, 100]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[158, 60]], 'front': [[0, 30, 140, 110]]}}},
	'f06_04': {'pose': 'lie', 'face': 'dir', 'dirs': {
		'down': {'seats': [[68, 60]], 'front': [[0, 78, 0, 0]]},
		'up': {'seats': [[67, 64]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[148, 58]], 'front': [[0, 30, 128, 108]]}}},
	'f08_04': {'pose': 'lie', 'face': 'dir', 'dirs': {
		'down': {'seats': [[68, 46]], 'front': [[0, 64, 0, 0]]},
		'up': {'seats': [[69, 50]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[148, 52]], 'front': [[0, 30, 128, 103]]}}},
	'f09_04': {'pose': 'lie', 'face': 'dir', 'dirs': {
		'down': {'seats': [[44, 36], [96, 36]], 'front': [[0, 50, 0, 0]]},
		'up': {'seats': [[44, 56], [96, 56]], 'front': [[0, 0, 0, 46], [0, 62, 0, 0]]},
		'left': {'seats': [[124, 38], [124, 66]], 'front': [[0, 16, 112, 92]]}}},
	'furn_08_1': {'pose': 'lie', 'face': 'down', 'path': OLD % 'furn_08_1', 'dirs': {'down': {'seats': [[66, 46]], 'front': [[0, 64, 0, 0]]}}},
	# 双层床：上下铺各一个，头在左边、横着躺（按“床头在左”的 right 画）
	'furn_08_2': {'pose': 'lie', 'face': 'down', 'path': OLD % 'furn_08_2', 'dirs': {'down': {'seats': [[63, 22], [60, 132]], 'front': [[0, 42, 128, 58], [0, 150, 0, 0]]}}},  # 2026-11-21 换正面双层床（128×243）：上铺、下铺枕头，前挡是两层被子
	# 村民卧室里原来没登记的床（2026-11-16 卧室门会话，主管派：19 人卧室里没床、夜里站着睡）。只朝下；躺点暂定，美术按人画躺床整图时再对。
	# 旧单人木床（和 furn_08_1 同一张图，村民家夫妻房里和风格床并排的那张）
	'bed_iron_white': {'pose': 'lie', 'face': 'down', 'path': 'assets/map_interior/iv/bed_iron_white.png', 'dirs': {'down': {'seats': [[64, 57]], 'front': [[0, 80, 0, 0]]}}},  # 2026-11-23 白漆铁床（128×218，头在枕上，被子上沿起挡）
	'bed_wood_headshelf': {'pose': 'lie', 'face': 'down', 'path': 'assets/map_interior/iv/bed_wood_headshelf.png', 'dirs': {'down': {'seats': [[64, 85]], 'front': [[0, 103, 0, 0]]}}},  # 2026-11-23 木格床（床头书格占上半，枕头低一截）
	'f_bed': {'pose': 'lie', 'face': 'down', 'path': 'assets/map_interior/f_bed.png', 'dirs': {'down': {'seats': [[62, 47]], 'front': [[0, 73, 0, 0]]}}},  # 2026-11-21 换正面木床（128×218）
	# 和室的双人被褥（松原、片山夫妻）、单人被褥（老人：久世守一、黑川源藏、滨野庄吉、浦田岩男、三枝登志）
	'ni_g_bedroom_1_1': {'pose': 'lie', 'face': 'down', 'path': 'assets/map_interior/npc/ni_g_bedroom_1_1.png', 'dirs': {'down': {'seats': [[40, 14], [82, 14]], 'front': [[0, 26, 0, 0]]}}},
	'ni_g_bedroom_1_4': {'pose': 'lie', 'face': 'down', 'path': 'assets/map_interior/npc/ni_g_bedroom_1_4.png', 'dirs': {'down': {'seats': [[30, 12]], 'front': [[0, 24, 0, 0]]}}},
	# 孩子的小床：松原叶太（虫图案）、柏木铃（星星）、野村桃（小熊）
	'ni_f04_grocery_1_2': {'pose': 'lie', 'face': 'down', 'path': 'assets/map_interior/npc/ni_f04_grocery_1_2.png', 'dirs': {'down': {'seats': [[62, 24]], 'front': [[0, 40, 0, 0]]}}},
	'ni_f07_kashiwagi_1_5': {'pose': 'lie', 'face': 'down', 'path': 'assets/map_interior/npc/ni_f07_kashiwagi_1_5.png', 'dirs': {'down': {'seats': [[62, 26]], 'front': [[0, 40, 0, 0]]}}},
	'ni_f20_nomura_1_2': {'pose': 'lie', 'face': 'down', 'path': 'assets/map_interior/npc/ni_f20_nomura_1_2.png', 'dirs': {'down': {'seats': [[62, 31]], 'front': [[0, 46, 0, 0]]}}},
	# 早濑树的阁楼矮床：枕头在左、横着躺（同双层床，按“床头在左”的 right）
	# 横置处置床，左侧枕头，覆布从枕头右缘向床尾遮住身体。
	'ni_x_shop_1_7': {'pose': 'lie', 'face': 'down', 'path': 'assets/map_interior/npc/ni_x_shop_1_7.png',
		'dirs': {'down': {'seats': [[26, 16, 'right']], 'front': [[39, 4, 0, 0]]}}},
	'ni_f11_forester_1_3': {'pose': 'lie', 'face': 'down', 'path': 'assets/map_interior/npc/ni_f11_forester_1_3.png', 'dirs': {'down': {'seats': [[37, 64, 'right']], 'front': [[50, 58, 0, 0]]}}},
	# ---------- 拆开单画的椅凳（2026-11-16）：和桌子分开摆，单独一件、占一格、坐一个人的自动算“能拉出来”；fixed 的靠墙放、不拉 ----------
	# 朝上坐（人背对镜头）整把椅子、整只凳子画在人前面（同临时拆分表原来的做法）；坐点在椅面后沿正中。
	'school_chair': {'pose': CHAIR, 'face': 'dir', 'path4': SEAT4 % 'school_chair', 'dirs': {
		'down': {'seats': [[17, 28]], 'front': []},
		'up': {'seats': [[16, 26]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[13, 28]], 'front': []}}},
	'office_chair': {'pose': CHAIR, 'face': 'dir', 'path4': SEAT4 % 'office_chair', 'dirs': {
		'down': {'seats': [[25, 42]], 'front': []},
		'up': {'seats': [[25, 35]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[20, 40]], 'front': []}}},
	'wood_chair': {'pose': CHAIR, 'face': 'dir', 'path4': SEAT4 % 'wood_chair', 'dirs': {
		'down': {'seats': [[19, 35]], 'front': []},
		'up': {'seats': [[18, 29]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[14, 36]], 'front': []}}},
	# 靠窗、靠墙放的椅子：不拉出来，直接坐
	'rattan_chair': {'pose': CHAIR, 'face': 'dir', 'fixed': True, 'path4': SEAT4 % 'rattan_chair', 'dirs': {
		'down': {'seats': [[23, 33]], 'front': [[0, 22, 9, 20], [37, 22, 9, 20]]},
		'up': {'seats': [[21, 27]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[18, 33]], 'front': []}}},
	'armchair_chair': {'pose': CHAIR, 'face': 'dir', 'fixed': True, 'path4': SEAT4 % 'armchair_chair', 'dirs': {
		'down': {'seats': [[24, 36]], 'front': [[0, 20, 9, 22], [39, 20, 9, 22]]},
		'up': {'seats': [[23, 25]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[18, 36]], 'front': []}}},
	'rocking_chair': {'pose': CHAIR, 'face': 'dir', 'fixed': True, 'path4': SEAT4 % 'rocking_chair', 'dirs': {
		'down': {'seats': [[18, 35]], 'front': [[0, 24, 7, 14], [29, 24, 7, 14]]},
		'up': {'seats': [[18, 25]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[15, 35]], 'front': []}}},
	'mayor_chair': {'pose': CHAIR, 'face': 'dir', 'fixed': True, 'path4': SEAT4 % 'mayor_chair', 'dirs': {
		'down': {'seats': [[30, 48]], 'front': [[0, 28, 12, 30], [48, 28, 12, 30]]},
		'up': {'seats': [[30, 35]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[22, 48]], 'front': []}}},
	# 凳子（四面通用，只有一张图）：摆在桌子南边、朝桌子坐的写 up；没有靠背，人画在凳子前面（屁股落在凳面上，只露出凳腿）
	'restaurant_stool': {'pose': CHAIR, 'face': 'up', 'back': False, 'path': SEAT1 % 'restaurant_stool', 'dirs': {'down': {'seats': [[20, 16]], 'front': [[0, 0, 0, 0]]}}},
	# 餐馆吧台的高脚凳：面朝柜台坐（背对镜头），往南拉；没有靠背
	'restaurant_bar_stool': {'pose': CHAIR, 'face': 'up', 'back': False, 'path': SEAT1 % 'restaurant_bar_stool', 'dirs': {'down': {'seats': [[16, 9]], 'front': [[0, 0, 0, 0]]}}},
	'lab_stool': {'pose': CHAIR, 'face': 'up', 'back': False, 'path': SEAT1 % 'lab_stool', 'dirs': {'down': {'seats': [[23, 10]], 'front': [[0, 0, 0, 0]]}}},
	'ranch_stool': {'pose': CHAIR, 'face': 'up', 'back': False, 'path': SEAT1 % 'ranch_stool', 'dirs': {'down': {'seats': [[17, 8]], 'front': [[0, 0, 0, 0]]}}},
	# 久世家观棋小凳：在棋盘小几左边，朝右对着棋盘，往左拉
	'kuze_board_stool': {'pose': CHAIR, 'face': 'right', 'back': False, 'path': SEAT1 % 'kuze_board_stool', 'dirs': {'down': {'seats': [[15, 10]], 'front': []}}},
	# 杂货店听收音机的编织凳：不拉
	'grocery_stool': {'pose': CHAIR, 'face': 'down', 'fixed': True, 'back': False, 'path': SEAT1 % 'grocery_stool', 'dirs': {'down': {'seats': [[16, 10]], 'front': []}}},
	# 和室矮桌两边的坐垫：跪坐
	'tatami_cushion': {'pose': 'floor', 'face': 'any', 'path': SEAT1 % 'tatami_cushion', 'dirs': {'down': {'seats': [[25, 14]], 'front': []}}},
	# 室内散落坐垫（朝仓家、滨野家）：跪坐
	'f_cushion': {'pose': 'floor', 'face': 'any', 'path': 'assets/map_interior/f_cushion.png', 'dirs': {'down': {'seats': [[20, 14]], 'front': []}}},
	# 斗虫塔观众席（2~4、8~9 层长椅；5~7、10 层坐垫，每排 3 座）
	'tower_bench': {'pose': CHAIR, 'face': 'down', 'back': False, 'path': 'assets/map_interior/tower/bench.png', 'dirs': {'down': {'seats': [[32, 28], [96, 28], [160, 28]], 'front': []}}},
	'tower_cushions': {'pose': 'floor', 'face': 'down', 'path': 'assets/map_interior/tower/cushions.png', 'dirs': {'down': {'seats': [[32, 26], [96, 26], [160, 26]], 'front': []}}},
	# 博物馆、汤屋、云隐温泉长椅（每张 2 座）
	'museum_bench': {'pose': CHAIR, 'face': 'down', 'back': False, 'path': 'assets/map_interior/museum/museum_bench.png', 'dirs': {'down': {'seats': [[36, 28], [92, 28]], 'front': []}}},
	'onsen_lobby_bench': {'pose': CHAIR, 'face': 'down', 'back': False, 'path': 'assets/map_interior/onsen_lobby_bench.png', 'dirs': {'down': {'seats': [[32, 48], [32, 76]], 'front': []}}},
	'onsen_bench': {'pose': CHAIR, 'face': 'down', 'back': False, 'path': 'assets/map_world/spring/onsen/onsen_bench.png', 'dirs': {'down': {'seats': [[36, 52], [92, 52]], 'front': []}}},
	# 节日布置：长凳（2 座）、岸上宴席长桌（两排 8 块坐垫，北排朝下、南排朝上跪坐）及拆分宴席坐垫
	'festival_bench': {'pose': CHAIR, 'face': 'down', 'back': False, 'path': 'assets/minigames/festival/decor/bench.png', 'dirs': {'down': {'seats': [[44, 10], [116, 10]], 'front': []}}},
	'festival_banquet_table': {'pose': 'floor', 'face': 'down', 'path': 'assets/minigames/festival/decor/banquet_table.png', 'dirs': {'down': {'seats': [
		[40, 24, 'down'], [88, 24, 'down'], [168, 24, 'down'], [216, 24, 'down'],
		[40, 72, 'up'], [88, 72, 'up'], [168, 72, 'up'], [216, 72, 'up']], 'front': []}}},
	'banquet_cushion': {'pose': 'floor', 'face': 'any', 'path': SEAT1 % 'banquet_cushion', 'dirs': {'down': {'seats': [[29, 18]], 'front': []}}},
	'dresser_stool': {'pose': CHAIR, 'face': 'up', 'back': False, 'path': SEAT1 % 'dresser_stool', 'dirs': {'down': {'seats': [[18, 9]], 'front': []}}},
	'piano_stool': {'pose': CHAIR, 'face': 'up', 'back': False, 'path': SEAT1 % 'piano_stool', 'dirs': {'down': {'seats': [[31, 10]], 'front': []}}},
	# 客厅三人布艺沙发（3×1，2 座）
	# 2026-11-19 补了朝上、朝左右图（art_work/furniture_doors_20261119/）：朝左右是竖长一条（占 1×3 格），两座上下排
	'ni_x_home_1_1': {'pose': CHAIR, 'face': 'dir', 'pathd': 'assets/map_interior/npc/ni_x_home_1_1%s.png', 'dirs': {
		'down': {'seats': [[52, 58], [132, 58]], 'front': [[0, 34, 24, 70], [160, 34, 24, 70]]},
		'up': {'seats': [[52, 43], [132, 43]], 'front': [[0, 0, 0, 0]]},
		'left': {'seats': [[30, 84], [30, 140]], 'front': []}}},
}


def mirror(entry, w):
	return {'seats': [[w - s[0]] + s[1:] if len(s) < 3 else [w - s[0], s[1], {'left': 'right', 'right': 'left'}.get(s[2], s[2])] for s in entry['seats']],
		'front': [[w - f[0] - f[2], f[1], f[2], f[3]] for f in entry['front']]}


def finish(entry, w, h):
	# 宽、高写 0 的前挡是“到图边为止”
	out = {'size': [w, h], 'seats': [], 'front': []}
	for s in entry['seats']:
		assert 0 <= s[0] <= w and 0 <= s[1] <= h, (s, w, h)
		seat = {'at': [s[0], s[1]], 'h': round((h - s[1]) / 4.0, 2)}
		if len(s) > 2: seat['face'] = s[2]
		out['seats'].append(seat)
	for f in entry['front']:
		x, y, fw, fh = f
		fw = fw or (w - x)
		fh = fh or (h - y)
		fw = min(fw, w - x); fh = min(fh, h - y)
		assert fw > 0 and fh > 0, (f, w, h)
		out['front'].append([x, y, fw, fh])
	return out


def path_of(fam, spec, d):
	if 'path4' in spec: return spec['path4'] % d
	if 'pathd' in spec: return spec['pathd'] % ('' if d == 'down' else '_' + d)   # 朝下图不带后缀，其余 _up/_left/_right
	if 'path' in spec: return spec['path'] if d == 'down' else None
	return SV % (fam, d)


def register_interior_chairs():
	# 新款的坐点与前景统一取自按原画测量的分层表。每个方向单独换算。
	with open('config/seat_layers.json', encoding='utf-8') as source:
		layers = json.load(source)['furniture']
	for name in ('chair_ladder', 'chair_cushion', 'armchair_new', 'sofa3_new'):
		path = 'assets/map_interior/extra/furniture/' + name + '_%s.png'
		dirs = {}
		for face, layer in layers[name].items():
			w, h = _png_size(path % face)
			points = [[round(x * w), round(y * h)] for x, y in layer['points']]
			rects = [[round(x * w), round(y * h), round((r - x) * w), round((b - y) * h)]
					for x, y, r, b in layer.get('front', [])]
			dirs[face] = {'seats': points, 'front': rects}
		FAMILIES[name] = {'pose': CHAIR, 'face': 'dir', 'path4': path, 'dirs': dirs,
				'fixed': name in ('armchair_new', 'sofa3_new')}
	# 2026-11-22 室内变体：藤椅、圆凳靠背椅照梯背椅的分层比例换算坐点和前挡；三色坐垫照散落坐垫取图中心。
	for name in ('chair_rattan', 'chair_roundback'):
		path = 'assets/map_interior/extra/furniture/' + name + '_%s.png'
		dirs = {}
		for face, layer in layers['chair_ladder'].items():
			w, h = _png_size(path % face)
			points = [[round(x * w), round(y * h)] for x, y in layer['points']]
			rects = [[round(x * w), round(y * h), round((r - x) * w), round((b - y) * h)]
					for x, y, r, b in layer.get('front', [])]
			dirs[face] = {'seats': points, 'front': rects}
		FAMILIES[name] = {'pose': CHAIR, 'face': 'dir', 'path4': path, 'dirs': dirs, 'fixed': False}
	for name in ('f_cushion_vermilion', 'f_cushion_brown', 'f_cushion_check'):
		path = 'assets/map_interior/' + name + '.png'
		w, h = _png_size(path)
		FAMILIES[name] = {'pose': 'floor', 'face': 'any', 'path': path, 'dirs': {'down': {'seats': [[w // 2, h // 2]], 'front': []}}}


def main():
	register_interior_chairs()
	out = {'_说明': '由 tools/data/build_seats.py 生成，别手改。家具地图图上的座位：at 是坐点（源像素，图左上角为 0,0），h 是坐点离图底边多高（世界单位），'
		'front 是画在人前面的那几块（源像素矩形）；back 是有没有靠背（没有的人画在凳子前面、没有前挡）。pose：chair 坐椅子、floor 坐地上、lie 躺、bath 泡汤；face：dir 跟家具朝向、any 跟人、其余固定；fixed 是靠墙放、不拉出来的椅凳。',
		'families': {}}
	for fam, spec in FAMILIES.items():
		dirs = {}
		for d in ['down', 'up', 'left', 'right']:
			path = path_of(fam, spec, d)
			if path is None or not os.path.exists(path): continue
			w, h = _png_size(path)
			src = spec['dirs'].get(d)
			if src is None and d == 'right' and 'left' in spec['dirs']:
				lw = _png_size(path_of(fam, spec, 'left'))[0]
				assert abs(lw - w) <= 1, (fam, lw, w)
				src = mirror(spec['dirs']['left'], lw)
			if src is None: continue
			if spec.get('back', True) is False:
				src = dict(src, front=[])  # 没靠背：人画在凳子前面，不切前挡
			dirs[d] = finish(src, w, h)
			dirs[d]['art'] = 'res://' + path
		assert dirs, fam
		out['families'][fam] = {'pose': spec['pose'], 'face': spec['face'], 'dirs': dirs}
		if spec['pose'] == CHAIR: out['families'][fam]['back'] = spec.get('back', True)
		if spec.get('fixed'): out['families'][fam]['fixed'] = True
	with open('config/seats.json', 'w', encoding='utf-8', newline='\n') as f:
		json.dump(out, f, ensure_ascii=False, indent=1)
		f.write('\n')
	print('座位表：%d 个家族，%d 张图' % (len(out['families']), sum(len(v['dirs']) for v in out['families'].values())))


main()

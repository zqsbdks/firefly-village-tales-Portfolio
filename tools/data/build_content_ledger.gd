extends SceneTree
## 内容与依赖总账（路线图 M0-01，2026-11-10）：每件物品一行——新物品总表、运行时生成的菜谱纸和图纸、保留的旧物品、斗虫器材和奖杯，
## 以及换表时去掉的旧编号——写稳定编号、定义来源、旧编号对照、获取、配方和加工、奖励、用途、任务、素材，和“已生成、已接入、可达、
## 已验收”四种状态；再列无来源项、循环依赖、第一年必需内容集合。来源推导用 tools/data/content_sources.gd（和来源可达测试同一份）。
## 只整理和检查，不改任何定值。
## 用法（项目根目录）：
##   godot --headless --path . -s res://tools/data/build_content_ledger.gd                  重新生成
##   godot --headless --path . -s res://tools/data/build_content_ledger.gd -- --check       只检查（总账是不是最新、稳定编号有没有丢），不写文件
##   godot --headless --path . -s res://tools/data/build_content_ledger.gd -- --year-bot <整年试玩运行目录>
##       先把这一轮试玩各路线实际拿到过的物品存成“已验收”证据（reports/content_ledger/整年试玩拿到过.json），再生成
## 写：docs/systems/内容与解锁依赖.md 里两个标记之间的部分（标记外是手写说明，不动）、docs/systems/内容与解锁依赖_物品总账.csv。

const Sources = preload("res://tools/data/content_sources.gd")
const Config = preload("res://runtime/game_config.gd")
const Catalog = preload("res://runtime/item_catalog.gd")
const World = preload("res://runtime/clear_world.gd")
const DOC_PATH = "res://docs/systems/内容与解锁依赖.md"
const CSV_PATH = "res://docs/systems/内容与解锁依赖_物品总账.csv"
const ACCEPTED_PATH = "res://reports/content_ledger/整年试玩拿到过.json"
const SHEETS_PATH = "res://art_work/items_20261108/sheets.json"
const REGISTRY_PATH = "res://config/content_registry.json"
const V1_PATH = "res://config/items_v1_ids.json"
const BEGIN = "<!-- 下面到“生成部分结束”由 tools/data/build_content_ledger.gd 生成，别手改 -->"
const END = "<!-- 生成部分结束 -->"
const HEADER = ["稳定编号", "总表键", "名称", "类别", "定义来源", "游戏档案里有", "旧编号", "获取", "配方和加工", "奖励", "难来源",
	"用途", "任务要它", "素材", "已生成", "已接入", "可达", "第一年可达", "已验收", "第一年必需"]
## 去掉或改名的稳定编号：编号 → 去向（新编号或原因）。总账里有过的编号不能悄悄消失（存档里存的就是它），要在这里写明再重新生成。
## 退役的编号（进过总账、后来从物品表去掉的）：编号 → [名称, 类别, 去向]。去掉或改名一件物品时在这里写明，再重新生成总账；
## 要存档迁移的另做（M0-02）。
const RETIRED = {
	# 用户 2026-11-16 定工具七级改五级（照星露谷）：去掉银、钨两级，旧档里这两级的工具读档时银→铁、钨→金。
	"tool_01_4": ["银锄头", "工具", "工具改五级去掉银级，旧档降成铁锄头"],
	"tool_01_6": ["钨锄头", "工具", "工具改五级去掉钨级，旧档降成金锄头"],
	"tool_02_4": ["银镐子", "工具", "工具改五级去掉银级，旧档降成铁镐子"],
	"tool_02_6": ["钨镐子", "工具", "工具改五级去掉钨级，旧档降成金镐子"],
	"tool_03_4": ["银斧头", "工具", "工具改五级去掉银级，旧档降成铁斧头"],
	"tool_03_6": ["钨斧头", "工具", "工具改五级去掉钨级，旧档降成金斧头"],
	"tool_04_4": ["银水壶", "工具", "工具改五级去掉银级，旧档降成铁水壶"],
	"tool_04_6": ["钨水壶", "工具", "工具改五级去掉钨级，旧档降成金水壶"],
	# 2026-11-12 主管定：能砍的樱、柳、樟和装饰树撞品种，换成柿树、桤木、白桦；旧种子种出来就是装饰树同品种，删掉（早市也不卖了）。
	"product_07_5": ["樱树种子", "树种", "能砍的樱换成柿树，种子改为涩柿"],
	"product_08_3": ["柳枝", "树种", "能砍的柳换成桤木，种子改为桤木果"],
	"product_08_5": ["樟树籽", "树种", "能砍的樟换成白桦，种子改为桦树皮"],
	# 2026-11-10 主管定：原件没有镰刀这件工具，镰刀 7 级从物品表拿掉；从来拿不到，不用存档迁移。
	"tool_05_2": ["铜镰刀", "工具", "游戏没有镰刀工具，从物品表拿掉"],
	"tool_05_3": ["铁镰刀", "工具", "游戏没有镰刀工具，从物品表拿掉"],
	"tool_05_4": ["银镰刀", "工具", "游戏没有镰刀工具，从物品表拿掉"],
	"tool_05_5": ["金镰刀", "工具", "游戏没有镰刀工具，从物品表拿掉"],
	"tool_05_6": ["钨镰刀", "工具", "游戏没有镰刀工具，从物品表拿掉"],
	"tool_05_7": ["铂镰刀", "工具", "游戏没有镰刀工具，从物品表拿掉"],
	# 2026-11-11 虫子换成第三版名单 100 种（用户定；主管定旧档作废，存档 17 → 18，不做存档迁移）：旧名单 98 种的编号全部退役。
	# 同一种虫的写新编号；名单里去掉的写长相最近的那种（对照表 reports/insect_audit_20261111/旧虫到第三版对照.csv）。
	"insect_001_six_1": ["日本独角仙", "虫", "第三版名单里改叫独角仙，编号换成 insect_v3_001"],
	"insect_003_six_1": ["锯锹形虫", "虫", "第三版名单里改叫锹形虫，编号换成 insect_v3_003"],
	"insect_004_six_1": ["深山锹形虫", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_004 鹿角锹甲）"],
	"insect_005_six_1": ["大锹形虫", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_003 锹形虫）"],
	"insect_006_six_1": ["小锹形虫", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_003 锹形虫）"],
	"insect_007_six_1": ["扁锹形虫", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_003 锹形虫）"],
	"insect_008_six_1": ["日本吉丁虫", "虫", "第三版名单里改叫彩虹吉丁虫，编号换成 insect_v3_007"],
	"insect_009_six_1": ["七星瓢虫", "虫", "第三版名单里改叫瓢虫，编号换成 insect_v3_008"],
	"insect_010_six_1": ["异色瓢虫", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_008 瓢虫）"],
	"insect_011_six_1": ["星天牛", "虫", "第三版名单里改叫天牛，编号换成 insect_v3_011"],
	"insect_012_six_1": ["琉璃星天牛", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_011 天牛）"],
	"insect_013_six_1": ["日本丽金龟", "虫", "第三版名单里改叫金龟子，编号换成 insect_v3_013"],
	"insect_014_six_1": ["花潜金龟", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_013 金龟子）"],
	"insect_015_six_1": ["源氏萤", "虫", "第三版名单里改叫萤火虫，编号换成 insect_v3_023"],
	"insect_016_six_1": ["平家萤", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_023 萤火虫）"],
	"insect_017_six_1": ["龙虱", "虫", "第三版名单里还是它，编号换成 insect_v3_025"],
	"insect_018_six_1": ["豉甲", "虫", "第三版名单里还是它，编号换成 insect_v3_026"],
	"insect_019_six_1": ["栗实象", "虫", "第三版名单里改叫象鼻虫，编号换成 insect_v3_015"],
	"insect_020_six_1": ["食蜗步行虫", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_018 提琴甲）"],
	"insect_021_six_1": ["虎甲", "虫", "第三版名单里还是它，编号换成 insect_v3_017"],
	"insect_022_six_1": ["粪金龟", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_014 圣甲虫）"],
	"insect_023_six_1": ["大紫蛱蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_029 枯叶蝶）"],
	"insect_024_six_1": ["柑橘凤蝶", "虫", "第三版名单里改叫凤蝶，编号换成 insect_v3_028"],
	"insect_025_six_1": ["乌鸦凤蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_028 凤蝶）"],
	"insect_026_six_1": ["麝凤蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_028 凤蝶）"],
	"insect_027_six_1": ["青凤蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_028 凤蝶）"],
	"insect_028_six_1": ["菜粉蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_028 凤蝶）"],
	"insect_029_six_1": ["红蛱蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_029 枯叶蝶）"],
	"insect_030_six_1": ["琉璃蛱蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_029 枯叶蝶）"],
	"insect_031_six_1": ["大绢斑蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_028 凤蝶）"],
	"insect_032_six_1": ["酢浆灰蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_028 凤蝶）"],
	"insect_033_six_1": ["黄蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_028 凤蝶）"],
	"insect_034_six_1": ["绿灰蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_028 凤蝶）"],
	"insect_035_six_1": ["大水青蛾", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_034 月光天蚕蛾）"],
	"insect_036_six_1": ["天蚕蛾", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_034 月光天蚕蛾）"],
	"insect_037_six_1": ["透翅天蛾", "虫", "第三版名单里还是它，编号换成 insect_v3_032"],
	"insect_038_six_1": ["无霸勾蜓", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_036 红蜻蜓）"],
	"insect_039_six_1": ["碧伟蜓", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_036 红蜻蜓）"],
	"insect_040_six_1": ["秋赤蜻", "虫", "第三版名单里改叫红蜻蜓，编号换成 insect_v3_036"],
	"insect_041_six_1": ["薄翅蜻蜓", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_036 红蜻蜓）"],
	"insect_042_six_1": ["白尾灰蜻", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_036 红蜻蜓）"],
	"insect_043_six_1": ["黑丽翅蜻", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_036 红蜻蜓）"],
	"insect_044_six_1": ["日本色蟌", "虫", "第三版名单里还是它，编号换成 insect_v3_038"],
	"insect_045_six_1": ["豆娘", "虫", "第三版名单里还是它，编号换成 insect_v3_037"],
	"insect_046_six_1": ["油蝉", "虫", "第三版名单里改叫蝉，编号换成 insect_v3_040"],
	"insect_047_six_1": ["熊蝉", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_040 蝉）"],
	"insect_048_six_1": ["鸣鸣蝉", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_040 蝉）"],
	"insect_049_six_1": ["暮蝉", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_040 蝉）"],
	"insect_050_six_1": ["蟪蛄", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_040 蝉）"],
	"insect_051_six_1": ["法师蝉", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_040 蝉）"],
	"insect_052_six_1": ["铃虫", "虫", "第三版名单里改叫金钟儿，编号换成 insect_v3_052"],
	"insect_053_six_1": ["邯郸", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_052 金钟儿）"],
	"insect_054_six_1": ["黄脸油葫芦", "虫", "第三版名单里改叫蟋蟀，编号换成 insect_v3_051"],
	"insect_055_six_1": ["纺织娘", "虫", "第三版名单里还是它，编号换成 insect_v3_054"],
	"insect_056_six_1": ["螽斯", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_055 蝈蝈）"],
	"insect_057_six_1": ["东亚飞蝗", "虫", "第三版名单里还是它，编号换成 insect_v3_057"],
	"insect_058_six_1": ["中华剑角蝗", "虫", "第三版名单里改叫蚱蜢，编号换成 insect_v3_056"],
	"insect_059_six_1": ["稻蝗", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_056 蚱蜢）"],
	"insect_060_six_1": ["蝼蛄", "虫", "第三版名单里还是它，编号换成 insect_v3_058"],
	"insect_061_six_1": ["灶马", "虫", "第三版名单里还是它，编号换成 insect_v3_059"],
	"insect_062_six_1": ["松虫", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_052 金钟儿）"],
	"insect_063_six_1": ["大刀螳螂", "虫", "第三版名单里改叫螳螂，编号换成 insect_v3_060"],
	"insect_064_six_1": ["宽腹螳螂", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_060 螳螂）"],
	"insect_065_six_1": ["竹节虫", "虫", "第三版名单里还是它，编号换成 insect_v3_062"],
	"insect_066_six_1": ["日本蜜蜂", "虫", "第三版名单里改叫蜜蜂，编号换成 insect_v3_072"],
	"insect_067_six_1": ["大胡蜂", "虫", "第三版名单里改叫胡蜂，编号换成 insect_v3_074"],
	"insect_068_six_1": ["熊蜂", "虫", "第三版名单里还是它，编号换成 insect_v3_073"],
	"insect_069_six_1": ["日本弓背蚁", "虫", "第三版名单里改叫蚂蚁，编号换成 insect_v3_076"],
	"insect_070_six_1": ["长脚蜂", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_074 胡蜂）"],
	"insect_071_six_1": ["田鳖", "虫", "第三版名单里还是它，编号换成 insect_v3_046"],
	"insect_072_six_1": ["水黾", "虫", "第三版名单里还是它，编号换成 insect_v3_048"],
	"insect_073_six_1": ["红娘华", "虫", "第三版名单里还是它，编号换成 insect_v3_047"],
	"insect_074_six_1": ["仰泳蝽", "虫", "第三版名单里还是它，编号换成 insect_v3_049"],
	"insect_075_six_1": ["赤条蝽", "虫", "第三版名单里改叫椿象，编号换成 insect_v3_044"],
	"insect_076_six_1": ["蜉蝣", "虫", "第三版名单里还是它，编号换成 insect_v3_039"],
	"insect_078_six_1": ["草蛉", "虫", "第三版名单里还是它，编号换成 insect_v3_064"],
	"insect_079_six_1": ["蠼螋", "虫", "第三版名单里还是它，编号换成 insect_v3_078"],
	"insect_080_six_1": ["鼠妇", "虫", "第三版名单里还是它，编号换成 insect_v3_091"],
	"insect_081_six_1": ["络新妇", "虫", "第三版名单里还是它，编号换成 insect_v3_083"],
	"insect_082_six_1": ["悦目金蛛", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_083 络新妇）"],
	"insect_083_six_1": ["蝇虎", "虫", "第三版名单里改叫跳蛛，编号换成 insect_v3_082"],
	"insect_084_six_1": ["盲蛛", "虫", "第三版名单里还是它，编号换成 insect_v3_084"],
	"insect_085_six_1": ["巨脉蜻蜓", "虫", "第三版名单里还是它，编号换成 insect_v3_093"],
	"insect_086_six_1": ["三叶虫", "虫", "第三版名单里还是它，编号换成 insect_v3_094"],
	"insect_087_six_1": ["板足鲎", "虫", "第三版名单里还是它，编号换成 insect_v3_095"],
	"insect_088_six_1": ["原蜚蠊", "虫", "第三版名单里还是它，编号换成 insect_v3_096"],
	"insect_089_six_1": ["琥珀蚁", "虫", "第三版名单里还是它，编号换成 insect_v3_097"],
	"insect_090_six_1": ["古蝉", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_096 原蜚蠊）"],
	"insect_091_six_1": ["熔岩甲", "虫", "第三版名单里还是它，编号换成 insect_v3_005"],
	"insect_092_six_1": ["水晶蝶", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_030 霜蝶）"],
	"insect_093_six_1": ["晶石蝎", "虫", "第三版名单里还是它，编号换成 insect_v3_087"],
	"insect_094_six_1": ["金蝉", "虫", "第三版名单里还是它，编号换成 insect_v3_041"],
	"insect_095_six_1": ["洞穴萤", "虫", "第三版名单里还是它，编号换成 insect_v3_024"],
	"insect_096_six_1": ["盲眼甲虫", "虫", "第三版名单里还是它，编号换成 insect_v3_027"],
	"insect_097_six_1": ["彩虹吉丁虫", "虫", "第三版名单里还是它，编号换成 insect_v3_007"],
	"insect_098_six_1": ["星萤", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_006 狐火甲）"],
	"insect_099_six_1": ["月光蛾", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_034 月光天蚕蛾）"],
	"insect_100_six_1": ["惊雷蝉", "虫", "第三版名单去掉了这种虫（长相最近的是 insect_v3_053 雷兽蟋）"],
}
const LIST_MAX = 8
## 旧物品表（config/items_v1_ids.json）的类别。
const OLD_CATEGORY_NAMES = {"animal_product": "畜产品", "animal_tool": "牲畜用具", "cookware": "厨具", "crop": "作物", "crop_variant": "变异作物",
	"device": "设备", "fertilizer": "肥料", "fish": "鱼", "food": "料理", "forage": "野外采集", "fossil": "化石", "fruit": "水果",
	"insect_egg": "虫卵", "insect_food": "虫食", "insect_lure": "诱虫", "material": "材料", "mineral": "矿物", "processed_good": "加工品",
	"provisional": "暂定物品", "recipe": "菜谱", "sapling": "树苗", "seed": "种子", "supply": "补给", "tool": "工具", "decor": "装饰"}
const CLS_NAMES = {"veg": "蔬菜", "fruitveg": "果蔬", "grain": "谷物", "flower": "花", "fruit": "水果", "seed": "种子", "tree_seed": "树种",
	"sapling": "树苗", "forage": "野外采集", "food": "料理", "artisan": "加工品", "processed": "半成品", "seasoning": "调料", "product": "畜产品",
	"fish": "鱼", "mineral": "矿物", "gem": "宝石", "relic": "古物", "ore": "矿石", "ingot": "锭", "material": "材料", "tool": "工具",
	"equipment": "设备", "machine": "机器", "chest": "箱子", "fertilizer": "肥料", "insect_food": "虫食", "bait": "鱼饵", "feed": "饲料",
	"consumable": "补给", "pet_item": "宠物用品", "furniture": "家具", "decor": "装饰", "wallpaper": "墙纸", "floor": "地板", "path": "小路",
	"accessory": "配饰", "junk": "杂物", "insect": "虫", "ui_icon": "界面图", "recipe": "菜谱纸和图纸", "legacy": "保留旧物品"}

var g: Sources
var rows := []
var full := {}  # 常规来源、全年推得到的 → 路
var first := {}  # 常规来源、第一年推得到的 → 路
var first_cans := {}
var any := {}  # 算上奖励和难来源、全年
var any_cans := {}
var open_any := []  # 每条路在“全算上”时开不开
var direct_goals := {}  # 第一年目标直接要的 → [目标]
var first_need := {}  # 编号 → 直接要 / 上游要
var first_abilities := []
var accepted := {}  # 编号 → 最早第几天拿到
var accepted_note := "还没有试玩数据"
var made := {}  # 编号 → {获取, 配方和加工, 奖励, 难来源: [说明]}
var uses := {}
var tasks := {}
var cycles_dead := []
var cycles_ok := []
var alias_count := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--year-bot")
	if i >= 0 and i + 1 < args.size() and not _save_accepted(args[i + 1]):
		quit(1)
		return
	g = Sources.new()
	_solve()
	_load_accepted()
	_index()
	_rows()
	_cycles()
	var csv := _csv_text()
	var section := _section()
	var errors := _id_errors()
	for e in errors: printerr(e)
	if "--check" in args:
		var stale := []
		if _read(CSV_PATH) != csv: stale.append(CSV_PATH)
		if _current_section() != section.strip_edges(): stale.append(DOC_PATH)
		for p in stale: printerr("总账不是最新：%s（运行 tools/data/build_content_ledger.gd 重新生成）" % p)
		print("总账检查：%d 行，编号问题 %d 处，过期文件 %d 个" % [rows.size(), errors.size(), stale.size()])
		quit(1 if not (errors.is_empty() and stale.is_empty()) else 0)
		return
	if not errors.is_empty():
		quit(1)
		return
	_write(CSV_PATH, "﻿" + csv)
	_write_doc(section)
	var count := func(col: String) -> int: return rows.filter(func(r): return str(r[col]).begins_with("是")).size()
	print("总账已生成：%d 行；可达 %d，第一年可达 %d，已验收 %d" % [rows.size(), count.call("可达"), count.call("第一年可达"), count.call("已验收")])
	quit(0)

# —— 推导 ——
func _solve() -> void:
	g.solve(false, true, true)
	any = g.have.duplicate()
	any_cans = g.can.duplicate()
	for r in g.routes: open_any.append(g.is_open(r))
	g.solve(true)
	first = g.have.duplicate()
	first_cans = g.can.duplicate()
	g.solve()
	full = g.have.duplicate()
	_first_needs()

## 第一年必需：第一年目标（惊蛰宫修复、委托、1～4 心心愿、工具升到铁级）直接要的，加上第一年推导时拿到它们那条路的上游。
func _first_needs() -> void:
	for goal in g.early_goals():
		for id in goal[1]: _push(direct_goals, str(id), str(goal[0]))
	for lv in range(1, Sources.FIRST_YEAR_TOOL + 1):
		_push(direct_goals, str(Config.TOOL_UPGRADES[lv - 1][1]), "工具升级·" + str(Config.TOOL_LEVEL_NAMES[lv]))
	var queue := []
	for id in direct_goals:
		if str(id).begins_with("@"): continue
		first_need[id] = "直接要"
		queue.append(id)
	var seen := {}
	while not queue.is_empty():
		var id: String = queue.pop_back()
		var r = first.get(id)
		if r == null: continue
		var more: Array = r.items.keys()
		var cans: Array = r.can.duplicate()
		while not cans.is_empty():
			var c := str(cans.pop_back())
			if seen.has(c): continue
			seen[c] = true
			var req = first_cans.get(c)
			if req == null: continue
			more += req.items.keys()
			cans += req.can
		for y in more:
			if str(y).begins_with("@") or first_need.has(str(y)): continue
			first_need[str(y)] = "上游要"
			queue.append(str(y))
	first_abilities = seen.keys()
	first_abilities.sort()

func _index() -> void:
	# 同一说明的几条路（比如一档心愿的几种交法）有一条走得通就不标“推不到”。
	var label_open := {}
	for i in g.routes.size(): label_open[str(g.routes[i].label)] = label_open.get(str(g.routes[i].label), false) or open_any[i]
	for i in g.routes.size():
		var r: Dictionary = g.routes[i]
		var col := "奖励" if r.reward else "难来源" if r.hard else "配方和加工" if r.kind in ["机器", "合成", "料理"] else "获取"
		var label := str(r.label) + ("" if label_open[str(r.label)] else "（推不到）")
		for id in r.out:
			if not made.has(id): made[id] = {"获取": [], "配方和加工": [], "奖励": [], "难来源": []}
			if not label in made[id][col]: made[id][col].append(label)
		if r.reward or r.hard: continue
		for id in r.items: _push(uses, str(id), ("工具·" if str(id) in r.keep else "") + str(r.label))
	for key in g.steps:
		if not str(key).begins_with("machine:"): continue
		for req in g.steps[key]:
			for id in req.items: _push(uses, str(id), str(req.label))
	for goal in g.goals():
		if goal[2] in ["配方", "机器"]: continue
		for id in goal[1]: _push(tasks, str(id), str(goal[0]))

# —— 每件一行 ——
func _rows() -> void:
	var doc: Dictionary = Catalog.doc()
	var sheets := _sheet_keys()
	var registry := _registry_names()
	var seen := {}
	for key in doc.items:
		var e: Dictionary = doc.items[key]
		var rid := str(e.rid)
		seen[rid] = true
		var old := []
		if rid != str(key): old.append(rid)
		old += Array(e.get("aliases", []))
		if not e.get("aliases", []).is_empty(): alias_count += 1
		# 第三版虫子（2026-11-11）不在出图名单里，来自 docs/gameplay/虫子名单_v3.json。
		var origin := "新家具装饰" if e.has("style") else "原图名单" if sheets.has(key) else "虫子名单第三版" if str(key).begins_with("insect_v3_") else "开发加"
		for suf in ["_seed", "_sapling"]:
			if str(key).ends_with(suf) and sheets.has(str(key).trim_suffix(suf)): origin = "原图名单（由作物派生）"
		rows.append(_row(rid, str(key), str(e.name), str(CLS_NAMES.get(e.cls, e.cls)), origin, registry.has(str(e.name)), old, _art(e), str(e.cls) == "ui_icon"))
	var items: Dictionary = Catalog.items()
	for rid in items:
		if seen.has(rid): continue
		var e: Dictionary = items[rid]
		var origin := "保留旧物品"
		var art := "色块占位"
		if str(e.get("cls", "")) == "recipe":
			origin = "运行时生成（菜谱纸、图纸）"
			art = "用%s的图标" % g.name_of(Catalog.rid(str(e.get("icon_of", ""))))
		elif Catalog.BATTLE_DECOR.has(rid):
			origin = "斗虫器材和奖杯"
			art = "色块占位（等出图）"
		elif Catalog.KEPT_CONTENT.has(rid):
			art = "旧图"
		# 2026-11-10 物品缺图批次（art_work/items_20261110）补画了的：有背包图标（摆设另有地图版）。
		if Catalog.legacy_art(str(rid)).has("icon"): art = "有图标"
		var cls := str(CLS_NAMES.get(e.cls, e.cls)) + ("·" + str(OLD_CATEGORY_NAMES.get(str(e.category), e.category)) if str(e.cls) == "legacy" else "")
		rows.append(_row(str(rid), "", str(e.name), cls, origin, registry.has(str(e.name)), [], art, false))
	# 换表时去掉的旧编号（2026-11-09，旧存档已作废）：留一行记去向。
	var v1 = JSON.parse_string(_read(V1_PATH))
	for old in doc.get("legacy", {}).get("dropped", []):
		var info: Dictionary = v1.get(old, {}) if v1 is Dictionary else {}
		var row := {}
		for h in HEADER: row[h] = ""
		row["稳定编号"] = str(old)
		row["名称"] = str(info.get("name", ""))
		row["类别"] = str(OLD_CATEGORY_NAMES.get(str(info.get("category", "")), info.get("category", "")))
		row["定义来源"] = "旧物品（2026-11-09 换新物品表时去掉）"
		row["已生成"] = "否（已去掉）"
		rows.append(row)
	# 退役的编号（RETIRED）：也留一行记去向。
	for old in RETIRED:
		if seen.has(old): continue
		var row := {}
		for h in HEADER: row[h] = ""
		row["稳定编号"] = str(old)
		row["名称"] = str(RETIRED[old][0])
		row["类别"] = str(RETIRED[old][1])
		row["定义来源"] = "退役：" + str(RETIRED[old][2])
		row["已生成"] = "否（退役）"
		rows.append(row)

func _row(rid: String, key: String, name: String, cls: String, origin: String, in_doc: bool, old: Array, art: String, not_item: bool) -> Dictionary:
	var m: Dictionary = made.get(rid, {"获取": [], "配方和加工": [], "奖励": [], "难来源": []})
	var linked := made.has(rid) or uses.has(rid) or tasks.has(rid)
	var reach := "是" if full.has(rid) else "只靠奖励或难来源" if any.has(rid) else "推不到" if made.has(rid) else "无来源"
	return {"稳定编号": rid, "总表键": key, "名称": name, "类别": cls, "定义来源": origin, "游戏档案里有": "是" if in_doc else "",
		"旧编号": "、".join(old), "获取": _list(m["获取"]), "配方和加工": _list(m["配方和加工"]), "奖励": _list(m["奖励"]), "难来源": _list(m["难来源"]),
		"用途": _list(uses.get(rid, [])), "任务要它": _list(tasks.get(rid, [])), "素材": art,
		"已生成": "是（界面图，不是物品）" if not_item else "是", "已接入": "是" if linked else "否", "可达": "" if not_item else reach,
		"第一年可达": "是" if first.has(rid) else "", "已验收": "是（第 %d 天）" % int(accepted[rid]) if accepted.has(rid) else "",
		"第一年必需": str(first_need.get(rid, ""))}

func _art(e: Dictionary) -> String:
	var icon := str(e.get("icon", ""))
	if icon != "": return "有图标" if FileAccess.file_exists("res://" + icon) else "图标文件不在：" + icon
	var other := []
	for k in ["map", "texture", "rig", "tree_art"]:
		if e.has(k): other.append({"map": "地图图", "texture": "贴图", "rig": "动画部件", "tree_art": "树图"}[k])
	return "缺背包图标" + ("（有%s）" % "、".join(other) if not other.is_empty() else "")

# —— 循环依赖：两件以上互相要（或自己要自己）。所有成员算上奖励和难来源也拿不到的是卡死的循环。 ——
var _edges := {}
var _idx := 0
var _stack := []
var _on := {}
var _num := {}
var _low := {}

func _cycles() -> void:
	# 只看常规来源和难来源的路：奖励（交和纸、谢礼又给和纸这类）不算生产上的循环依赖。
	for r in g.routes:
		if r.reward: continue
		var need: Array = r.items.keys()
		for c in r.can: need += _can_items(str(c), {})
		for x in r.out:
			if not _edges.has(x): _edges[x] = {}
			for y in need:
				if not str(y).begins_with("@"): _edges[x][str(y)] = true
	for v in _edges.keys():
		if not _num.has(v): _strong(str(v))

func _can_items(key: String, seen: Dictionary) -> Array:
	if seen.has(key): return []
	seen[key] = true
	var out := []
	for req in g.steps.get(key, []):
		out += req.items.keys()
		for c in req.can: out += _can_items(str(c), seen)
	return out

func _strong(v: String) -> void:
	_num[v] = _idx
	_low[v] = _idx
	_idx += 1
	_stack.append(v)
	_on[v] = true
	for w in _edges.get(v, {}):
		if not _num.has(w):
			_strong(str(w))
			_low[v] = mini(_low[v], _low[w])
		elif _on.has(w):
			_low[v] = mini(_low[v], _num[w])
	if _low[v] != _num[v]: return
	var comp := []
	while true:
		var w = _stack.pop_back()
		_on.erase(w)
		comp.append(str(w))
		if w == v: break
	if comp.size() < 2 and not _edges.get(v, {}).has(v): return
	var alive := false
	for w in comp:
		if any.has(w): alive = true
	if alive: cycles_ok.append(comp)
	else: cycles_dead.append(comp)

# —— 编号检查：总账里有过的稳定编号不能悄悄消失 ——
func _id_errors() -> Array:
	var now := {}
	for row in rows: now[row["稳定编号"]] = true
	var errors := []
	for id in committed_ids():
		if not now.has(id) and not RETIRED.has(id):
			errors.append("稳定编号丢了：%s（总账里有、现在的物品表里没有；去掉或改名要在 build_content_ledger.gd 的 RETIRED 写明去向）" % id)
	return errors

## 上次提交的总账里的稳定编号（不含已去掉的旧编号）。来源可达测试也用它查编号有没有丢。
static func committed_ids() -> Array:
	var out := []
	var f := FileAccess.open(CSV_PATH, FileAccess.READ)
	if f == null: return out
	var head := f.get_csv_line()
	var col_id := 0
	var col_made := head.find("已生成")
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() <= col_made or line[col_id] == "": continue
		if line[col_made].begins_with("是"): out.append(line[col_id])
	return out

# —— 输出 ——
func _csv_text() -> String:
	var lines := [_csv_line(HEADER)]
	for row in rows:
		var cells := []
		for h in HEADER: cells.append(str(row[h]))
		lines.append(_csv_line(cells))
	return "\n".join(lines) + "\n"

func _csv_line(cells: Array) -> String:
	var out := []
	for c in cells:
		var s := str(c)
		if s.contains(",") or s.contains("\"") or s.contains("\n"): s = "\"" + s.replace("\"", "\"\"") + "\""
		out.append(s)
	return ",".join(out)

func _section() -> String:
	var md := []
	var live := rows.filter(func(r): return str(r["已生成"]).begins_with("是") and not str(r["已生成"]).contains("界面图"))
	var by_origin := {}
	var by_cls := {}
	# 退役的编号去向各不相同（2026-11-11 旧虫 98 个），统计表里合成一行，逐个的去向在第八节列。
	for r in rows:
		var origin_key := "退役（各自的去向见第八节）" if str(r["定义来源"]).begins_with("退役：") else str(r["定义来源"])
		by_origin[origin_key] = int(by_origin.get(origin_key, 0)) + 1
	var totals := {"已接入": 0, "可达": 0, "只靠奖励或难来源": 0, "推不到": 0, "无来源": 0, "第一年可达": 0, "已验收": 0, "缺背包图标": 0}
	for r in live:
		var c := str(r["类别"]).get_slice("·", 0)
		if not by_cls.has(c): by_cls[c] = {"件数": 0, "已接入": 0, "可达": 0, "第一年可达": 0, "已验收": 0, "缺背包图标": 0}
		var b: Dictionary = by_cls[c]
		var marks := {"件数": true, "已接入": r["已接入"] == "是", "可达": r["可达"] == "是", "第一年可达": r["第一年可达"] == "是",
			"已验收": r["已验收"] != "", "缺背包图标": str(r["素材"]).begins_with("缺") or str(r["素材"]).begins_with("色块")}
		for k in marks:
			if not marks[k]: continue
			b[k] += 1
			if totals.has(k): totals[k] += 1
		if totals.has(str(r["可达"])): totals[str(r["可达"])] += 1
	md.append("## 一、概况（生成）")
	md.append("")
	md.append("共 %d 行：在用的物品和虫 %d 件（另有界面图 %d 件、换表时去掉的旧编号 %d 个、退役的编号 %d 个）。" % [rows.size(), live.size(),
		rows.filter(func(r): return str(r["已生成"]).contains("界面图")).size(), rows.filter(func(r): return str(r["已生成"]) == "否（已去掉）").size(),
		rows.filter(func(r): return str(r["已生成"]) == "否（退役）").size()])
	md.append("")
	md.append("| 定义来源 | 件数 |")
	md.append("| --- | --- |")
	for k in by_origin: md.append("| %s | %d |" % [k, by_origin[k]])
	md.append("")
	md.append("| 状态（在用的 %d 件） | 件数 |" % live.size())
	md.append("| --- | --- |")
	for k in ["已接入", "可达", "第一年可达", "已验收", "只靠奖励或难来源", "推不到", "无来源", "缺背包图标"]:
		md.append("| %s | %d |" % ["缺背包图标（含色块占位）" if k == "缺背包图标" else k, int(totals[k])])
	md.append("")
	md.append("已验收的数据：%s。" % accepted_note)
	md.append("")
	md.append("## 二、各类别状态（生成）")
	md.append("")
	md.append("| 类别 | 件数 | 已接入 | 可达 | 第一年可达 | 已验收 | 缺背包图标 |")
	md.append("| --- | --- | --- | --- | --- | --- | --- |")
	for c in by_cls:
		var b: Dictionary = by_cls[c]
		md.append("| %s | %d | %d | %d | %d | %d | %d |" % [c, b["件数"], b["已接入"], b["可达"], b["第一年可达"], b["已验收"], b["缺背包图标"]])
	md.append("")
	md.append("## 三、无来源项（生成）")
	md.append("")
	md.append("游戏里没有任何拿到它的路（商店、掉落、配方、奖励都没有）。按类别：")
	md.append("")
	_group(md, live.filter(func(r): return r["可达"] == "无来源"))
	md.append("## 四、只靠奖励或难来源（生成）")
	md.append("")
	md.append("常规来源推不到，只有奖励（心愿谢礼、风物志、季节大订单、委托、成就、来信、节日纪念品、斗虫馆和斗虫大会、三年评价）或难来源（宠物挖宝、钓鱼宝箱）给：")
	md.append("")
	for r in live.filter(func(r): return r["可达"] == "只靠奖励或难来源"):
		md.append("- %s（%s）：%s" % [r["名称"], r["稳定编号"], _short([r["奖励"], r["难来源"]])])
	md.append("")
	md.append("## 五、有路但推不出来（生成）")
	md.append("")
	var stuck := live.filter(func(r): return r["可达"] == "推不到")
	if stuck.is_empty(): md.append("没有。")
	for r in stuck: md.append("- %s（%s）：%s" % [r["名称"], r["稳定编号"], _short([r["获取"], r["配方和加工"], r["奖励"]])])
	md.append("")
	md.append("## 六、循环依赖（生成）")
	md.append("")
	md.append("卡死的循环（几样东西互相要，算上奖励和难来源也一样都拿不到）：%s" % ("没有。" if cycles_dead.is_empty() else ""))
	for comp in cycles_dead: md.append("- " + "、".join(comp.map(func(id): return g.name_of(id))))
	md.append("")
	var sizes := cycles_ok.map(func(comp): return comp.size())
	sizes.sort()
	md.append("有入口的循环（能从别的路先拿到其中一样，不卡）：%d 组，大小 %s。" % [cycles_ok.size(), "、".join(sizes.map(func(n): return str(n)))])
	for comp in cycles_ok:
		var names: Array = comp.map(func(id): return g.name_of(id))
		md.append("- " + "、".join(names.slice(0, 12)) + ("……共 %d 件" % names.size() if names.size() > 12 else ""))
	md.append("")
	md.append("## 七、第一年必需内容集合（生成）")
	md.append("")
	var goals := g.early_goals()
	var kinds := {}
	for goal in goals: kinds[goal[2]] = int(kinds.get(goal[2], 0)) + 1
	md.append("第一年目标：%s，外加工具升到%s级（暂定口径，见上面说明）。" % ["、".join(kinds.keys().map(func(k): return "%s %d 个" % [k, kinds[k]])), Config.TOOL_LEVEL_NAMES[Sources.FIRST_YEAR_TOOL]])
	md.append("")
	var direct := live.filter(func(r): return r["第一年必需"] == "直接要")
	var upstream := live.filter(func(r): return r["第一年必需"] == "上游要")
	md.append("目标直接要的 %d 件：" % direct.size())
	md.append("")
	_group(md, direct)
	md.append("为了拿到上面这些，第一年推导时走的路还要用到的 %d 件：" % upstream.size())
	md.append("")
	_group(md, upstream)
	md.append("还要做得到的事：%s。" % "、".join(first_abilities.map(func(k): return _ability(str(k))).filter(func(s): return s != "")))
	md.append("")
	var lost := []
	for id in direct_goals:
		if not str(id).begins_with("@") and not first.has(id): lost.append("%s（%s）" % [g.name_of(str(id)), _list(direct_goals[id])])
	md.append("第一年目标要、但第一年常规来源拿不到的：%s" % ("没有。" if lost.is_empty() else "；".join(lost)))
	md.append("")
	md.append("## 八、迁移对照（生成）")
	md.append("")
	var reuse := live.filter(func(r): return r["总表键"] != "" and r["稳定编号"] != r["总表键"])
	var dropped := rows.filter(func(r): return str(r["已生成"]) == "否（已去掉）")
	md.append("- 稳定编号：总表物品用 rid（运行和存档里用的编号）；和旧物品同一样东西的沿用旧编号（%d 件），其余用总表键（原图名_第几件）。" % reuse.size())
	md.append("- 还带别的旧编号别名的：%d 件（读旧数据时认作同一件）。" % alias_count)
	md.append("- 保留的旧物品 %d 件、斗虫器材和奖杯 %d 件、运行时生成的菜谱纸和图纸 %d 件，编号不变。" % [by_origin.get("保留旧物品", 0), by_origin.get("斗虫器材和奖杯", 0), by_origin.get("运行时生成（菜谱纸、图纸）", 0)])
	md.append("- 换表时去掉的旧编号 %d 个（2026-11-05 起旧存档已作废，不做迁移）：%s。" % [dropped.size(), "、".join(dropped.map(func(r): return "%s %s" % [r["稳定编号"], r["名称"]]))])
	md.append("- 已经退役、写明去向的编号（RETIRED）：%s" % ("没有。" if RETIRED.is_empty() else "；".join(RETIRED.keys().map(func(k): return "%s %s → %s" % [k, RETIRED[k][0], RETIRED[k][2]]))))
	md.append("")
	return "\n".join(md)

func _group(md: Array, list: Array) -> void:
	if list.is_empty():
		md.append("没有。")
		md.append("")
		return
	var by := {}
	for r in list:
		var c := str(r["类别"]).get_slice("·", 0)
		if not by.has(c): by[c] = []
		by[c].append(str(r["名称"]))
	for c in by: md.append("- %s（%d）：%s" % [c, by[c].size(), "、".join(by[c])])
	md.append("")

func _ability(key: String) -> String:
	var p := key.split(":")
	match p[0]:
		"tool": return "%s%s级" % [g.name_of(p[1]) if g.name_of(p[1]) != p[1] else p[1], Config.TOOL_LEVEL_NAMES[int(p[2])]] if int(p[2]) > 0 else ""
		"house": return "房子 %s 级" % p[1] if int(p[1]) > 0 else ""
		"region": return "惊蛰宫修复·" + Config.temple_name(p[1])
		"gate": return "关卡·" + str(World.GATES.get(p[1], {}).get("name", p[1]))
		"machine": return "机器·" + g.name_of(p[1])
	return key

func _short(cells: Array) -> String:
	var out := []
	for c in cells:
		if str(c) != "": out.append(str(c))
	return "；".join(out)

func _list(arr: Array) -> String:
	if arr.size() <= LIST_MAX: return "；".join(arr)
	return "；".join(arr.slice(0, LIST_MAX)) + "……共 %d 处" % arr.size()

func _push(d: Dictionary, key: String, label: String) -> void:
	if not d.has(key): d[key] = []
	if not label in d[key]: d[key].append(label)

# —— 已验收证据（整年自动试玩真实命令拿到过） ——
func _save_accepted(dir: String) -> bool:
	var out := {"run": dir.trim_suffix("/").get_file(), "routes": {}}
	for route in ["balanced", "explore_social", "farming"]:
		var p := dir.path_join(route).path_join("result.json")
		if not FileAccess.file_exists(p): continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		if d is Dictionary and d.has("obtained"): out.routes[route] = d.obtained
	if out.routes.is_empty():
		printerr("没找到试玩结果：" + dir)
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ACCEPTED_PATH.get_base_dir()))
	_write(ACCEPTED_PATH, JSON.stringify(out, "\t", true) + "\n")
	return true

func _load_accepted() -> void:
	if not FileAccess.file_exists(ACCEPTED_PATH): return
	var d = JSON.parse_string(_read(ACCEPTED_PATH))
	if not d is Dictionary: return
	for route in d.get("routes", {}):
		for id in d.routes[route]:
			var day := int(d.routes[route][id])
			if not accepted.has(id) or day < int(accepted[id]): accepted[id] = day
	accepted_note = "整年自动试玩 %s 轮（%s 三条路线里任一条拿到过就算，存在 %s）" % [str(d.get("run", "")), "、".join(d.get("routes", {}).keys()), ACCEPTED_PATH.trim_prefix("res://")]

# —— 文件 ——
func _sheet_keys() -> Dictionary:
	var out := {}
	var d = JSON.parse_string(_read(SHEETS_PATH))
	if d is Dictionary:
		for f in d:
			var stem := str(f).get_basename()
			for i in d[f].get("items", []).size(): out["%s_%d" % [stem, i + 1]] = true
	return out

func _registry_names() -> Dictionary:
	var out := {}
	var d = JSON.parse_string(_read(REGISTRY_PATH))
	if d is Dictionary:
		for e in d.get("entries", []):
			out[str(e.get("name", ""))] = true
			out[str(e.get("original_name", ""))] = true
	return out

func _read(path: String) -> String:
	if not FileAccess.file_exists(path): return ""
	return FileAccess.get_file_as_string(path).trim_prefix("﻿").replace("\r\n", "\n")

func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _current_section() -> String:
	var text := _read(DOC_PATH)
	var a := text.find(BEGIN)
	var b := text.find(END)
	if a < 0 or b < a: return ""
	return text.substr(a + BEGIN.length(), b - a - BEGIN.length()).strip_edges()

func _write_doc(section: String) -> void:
	var text := _read(DOC_PATH)
	var a := text.find(BEGIN)
	var b := text.find(END)
	if a < 0 or b < a:
		text = text.strip_edges() + "\n\n" + BEGIN + "\n\n" + END + "\n"
		a = text.find(BEGIN)
		b = text.find(END)
	_write(DOC_PATH, text.substr(0, a + BEGIN.length()) + "\n\n" + section.strip_edges() + "\n\n" + text.substr(b))

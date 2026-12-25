# 美术总入口

美术文档和已确认参考图统一放在本目录。正式素材、生成原稿、验收报告和代码保留原位置，通过下方入口查找。游戏设定仍以 [游戏档案](../design_source/游戏档案.md) 和 [世界观与主线剧情](../design_source/世界观与主线剧情.md) 为准；当前功能完成情况以 [项目进度](../PROGRESS.md) 为准。

## 阅读顺序

1. **当前规范**：[游戏美术标准](GAME_ART_STANDARD.md)。开始美术工作前读完，并实际查看 [基础画风](references/01_基础画风.png)、[自然与物产](references/02_自然与物产.png)、[器具与用品](references/03_器具与用品.png)。第一张是首要基准，来源与图片哈希见 [参考图登记](references/reference_manifest.json)。写实、可爱两版并存；可爱版制作暂缓（用户决定，最新对照表未列具体日）。恢复制作时另看 [可爱版虫俯视](references/04_可爱版虫_俯视.png)、[姿态](references/05_可爱版虫_姿态.png)、[斗虫](references/06_可爱版虫_斗虫.png)（标准 §2.4）。2026-11-04 起是简洁画法（标准 §3.1）；旧版三张在 `references/v1_20261029/`，只作历史记录。2026-11-05 起标准是 3.0：用户把图块版（村中心 C）定为正式标准，旧 2.0 全文删除；地图怎么存、怎么改见 [地图格式](../systems/地图格式.md)。
   **尺寸和比例**：[比例尺](比例尺.md)（2026-11-21 用户定，照星露谷：家具门窗分型号、户外物件大小、室内布局要求）。人物、家具、门窗、户外物件多大一律以它为准，其他文档里的旧尺寸说法作废。
2. **按任务阅读**：[素材身份与替换方法](CONTENT_REPLACEMENT.md)、[人物表情表现说明](EMOTES.md)。接口说明中的像素占位不作为画风参考；正式农场世界素材沿用每格 64×64 源像素、16×16 世界单位。
3. **历史实现记录**：[清透农场美术迁移](CLEAR_FARM_ART_MIGRATION.md)。记录当次替换、技术处理与验证，文中的功能状态、入口和资源数量均是当时情况。
4. **本轮之后的工作**：查看下方“尚未完成的素材目标”和 [当前进行中与下一步](../PROGRESS.md#当前进行中与下一步)。标准中的素材目标不等于已制作清单，历史验收也不等于后续全部素材已完成。

## 素材、原稿与验收

**[素材现行版本表](素材现行版本.md)**：每类素材游戏现在用的是哪个目录、谁加载、待确认的重复（2026-11-20 起换素材必须同步改这张表）。

| 用途 | 位置 | 说明 |
|---|---|---|
| 正式游戏素材 | [standard_v1](../../assets/clear_farm/standard_v1/)、[资源登记表](../../assets/clear_farm/standard_v1/catalog.json) | 游戏实际加载的 PNG、资源 ID、尺寸、锚点与来源 |
| 生成原稿与记录 | [原稿目录](../../art_work/farm_standard_20261029/)、[完整生成记录](../../art_work/farm_standard_20261029/generation_records.json)、[生成来源清单](../../art_work/farm_standard_20261029/generation_manifest.json) | 原始提示词、输入来源、输出与采用记录；历史来源路径按生成当时保留 |
| 美术验收证据 | [素材总览、场景截图与审计报告](../../reports/clear_farm_art_20261029/) | 对应该次迁移的同尺度总览、不同分辨率截图与资源审计，不代表当前所有玩法 |
| 物品重新设计素材（已完成接入：2026-11-09，`280d25329`） | [assets/items](../../assets/items/)、[处理索引](../../assets/items/index.json) | 967 张原图第一步、第二步处理的成品（背包图标、地图版、图鉴、作物和树的阶段、母版；虫子六个方向和斗虫部件、猫狗牲畜走路图和动作表、帽子、衣服分层；男女主角干活动作分层 2026-11-10 已挪进 `assets/characters/protagonist*/` 接进游戏，见 [主角动作](../systems/主角动作.md)）；现由 `runtime/item_catalog.gd` 读取 `config/items_v2.json`，正式图已导入并被界面引用；`test_clear_farm_item_sources.gd` 和 `test_clear_farm_art.gd` 检查来源与资源，不再按“整批未接”派工；做法见 [出图说明](../../art_work/items_20261108/README.md) |
| 素材身份绑定 | [内容登记表](../../config/content_registry.json)、[登记接口](../../runtime/content_registry.gd) | 稳定 ID 与运行时绑定；登记条目不等于已可玩或已有正式图片 |
| 按用途的素材版本 | [素材版本登记表](../../config/art_variants.json)、[版本接口](../../runtime/art_variants.gd)、[绘制组件](../../ui/components/content_sprite.gd) | 地图、图标、图鉴、养成、斗虫、展示，及阶段、季节、方向、动画、定位点、地图属性；规格见 [标准 §21](GAME_ART_STANDARD.md#21-入库与登记) |
| 图块版地图素材（正式标准） | [村中心 C](../../assets/map_village_c/)（`spring/` 与 `summer/`、`autumn/`、`winter/`）、[地图格式通用素材](../../assets/map_format/)（崖套件、室内墙纸地板、特效、主角）、[正式地图第二批](../../assets/map_world/)（各图房子、摆设、纹理，2026-11-08，原稿与[生成记录](../../art_work/map_world_20261108/generation_records.json)在 `art_work/map_world_20261108/`） | 原稿与 [生成记录](../../art_work/village_c_tilemap_20261105/generation_records.json) 在 `art_work/village_c_tilemap_20261105/`；做法记录在 [图块版文件夹](../history/illustrated_village_c_tilemap/README.md) |
| 场景美术接入 | [素材加载](../../ui/clear_farm/asset_catalog.gd)、[图块版地图](../systems/地图格式.md)（农场：[生成脚本](../../tools/art/farm_tilemap/build_farm_map.gd)；村中心：[地图场景](../../tools/art/village_c_tilemap/village_c_map.tscn)） | 地表、独立物件与图层在游戏中的使用位置（2026-11-05 起农场、村中心都是图块版；旧农场的地形、景物画法删了） |
| 可互动物品美术清单（2026-11-08） | [可互动物品美术清单](可互动物品美术清单.md) | 按互动方式分六类：地图上能调查的、能捡的、种的、只在背包的、能摆的、活的；每类种数和名单，待用户定的几件事 |
| 小游戏和天气美术（2026-11-08） | 素材 [assets/minigames/](../../assets/minigames/)、原图和生成记录 [minigames_20261108](../../art_work/minigames_20261108/README.md)；界面风格五版效果图 [ui_versions_20261108](../../art_work/ui_versions_20261108/README.md)（同一布局换花纹，用户说不够）；界面布局五版 [ui_layouts_20261108](../../art_work/ui_layouts_20261108/README.md)（历史候选；现行界面采用手账，不再作为待挑任务） | 翻石头草丛近景、斗虫擂台和通用特效、斗虫部件骨架（`assets/minigames/battle/rigs/`，含凤蝶、蟋蟀）、钓鱼水面和浮漂鱼影、天气贴图、节日小游戏（马戏团、花火，`assets/minigames/festival/`） |
| 捉虫近景和地图标记（2026-11-11） | 原图、提示词、生成记录和切图接入做法 [insect_scenes_20261110](../../art_work/insect_scenes_20261110/README.md)；近景 [assets/minigames/investigate/](../../assets/minigames/investigate/)；切图 [prepare_insect_scenes.gd](../../tools/art/insect_scenes/prepare_insect_scenes.gd)；地图标记 [assets/map_world/marks/](../../assets/map_world/marks/) | 落叶堆、朽木、树洞三种近景（`ui/clear_farm/investigate_view.gd` 的 `SCENE` 表）和陷阱杯、诱饵、树洞口标记（`farm.gd` 的 `_draw_mark`）；落叶堆、朽木的地图图用调查物母版缩出 |
| 室内美术（2026-11-09） | 设计 [室内设计说明](../history/室内设计说明.md)；素材 [assets/map_interior/](../../assets/map_interior/)、墙纸地板 [assets/map_format/interior/](../../assets/map_format/interior/)；原图和生成记录 [interiors_20261109](../../art_work/interiors_20261109/README.md) | 28 间村民室内（构建 `tools/art/map_grid/build_room_art.gd`）和自己家（`ui/clear_farm/area_view.gd`）；能砍的野树四季图 `assets/map_world/<季节>/wildtree_*.png`（`prepare_wild_trees.gd`，摆树在 `build_map_art.gd` 的 `_wild_trees`） |
| 人物美术（2026-11-08） | 素材 [assets/characters/](../../assets/characters/)、原图和生成记录 [characters_20261108](../../art_work/characters_20261108/README.md)、[人物设计说明](人物设计说明.md)、[特殊动作清单](人物特殊动作清单.md) | 56 位村民的立绘表情、四季节日服装、走路跑步图、剧情动作表；主角分层行走图。游戏里：[村民精灵](../../ui/clear_farm/npc_sprite.gd)、[主角分层绘制](../../ui/clear_farm/prop.gd)、聊天和剧情对话框的立绘 |
| 缺图总表（2026-11-19） | [缺图总表_20261119](缺图总表_20261119.md) | 汇总各任务散落的缺图、缺图标、缺特效与占位清单（六类共 90 项：缺图 65、暂缓 1、已有 24），去重并逐项核对 `assets/` 现状 |
| 占位与程序画面清查（2026-11-15） | [占位与程序画面清查](占位与程序画面清查_20261115.md)、截图 [reports/placeholder_audit_20261115](../../reports/placeholder_audit_20261115/) | 全游戏还在程序画、借别的东西的图、缺图兜底的地方，39 处按优先级排，写了要画什么、规格和是否已派 |
| 座位家具拆分清单（2026-11-16） | [座位家具拆分](座位家具拆分_20261116.md)、盘点截图 [reports/placeholder_art_20261115/21_座位家具盘点_*.png](../../reports/placeholder_art_20261115/) | 桌椅凳画在同一张图里的 15 处（学校课桌椅、餐馆桌凳等）要拆成桌子、椅子、凳子各一张，椅凳能拉出来再坐；写了拆法、尺寸、锚点、收进位置和拉出距离 |
| 汤屋毛巾走路图（2026-11-16） | [汤屋毛巾与更衣道具](汤屋毛巾与更衣道具_20261116.md)、样张 [24_毛巾走路图](../../reports/placeholder_art_20261115/24_毛巾走路图.png) | 去汤屋的 6 位村民和男女主角共 8 套毛巾走路图（规格同各人 walk）；脱衣篮和更衣帘经主管更正不做 |
| 新增表情气泡 21 个（2026-11-16） | [新增表情气泡](新增表情气泡_20261116.md)、样张 [28_新旧表情气泡](../../reports/placeholder_art_20261115/28_新旧表情气泡.png) | 吃饭、喝茶、喝酒、做饭、哼歌、看书、学习、画画、干活、打扫、买东西、钓鱼、虫子、赏花、泡汤、参拜、下雨、冷、热、聊天、饿了；外框和现有 16 个一致 |
| 斗虫状态专用图 7 张（2026-11-16） | [斗虫状态专用图](斗虫状态专用图_20261116.md)、样张 [29_斗虫状态专用图贴虫.png](../../reports/placeholder_art_20261115/29_斗虫状态专用图贴虫.png) |
| 斗虫界面缺图补齐（2026-11-16；条框、虫卡、圆章底和光环、倒下章、小圆点、打法和状态图标共 24 张） | [斗虫界面补图](斗虫界面补图_20261116.md)、样张 [32_斗虫界面补图.png](../../reports/placeholder_art_20261115/32_斗虫界面补图.png) |
| 界面补图（2026-11-16；礼物光标、坐下图标、旁白对白框、银金铱品质角标共 6 张） | [界面补图](界面补图_20261116.md)、样张 [34_光标坐下旁白框品质星.png](../../reports/placeholder_art_20261115/34_光标坐下旁白框品质星.png) |
| 坐椅子姿势（2026-11-16；久野早久、松原洋太、男主角三人样张：正面、背面、侧面；同批追加躺在床上：人只画被子以上，被子用床自己的、只挪翻折边） | [坐椅子姿势](坐椅子姿势_20261116.md)、样张 [37_坐椅子和躺床样张.png](../../reports/placeholder_art_20261115/37_坐椅子和躺床样张.png) |
| 正式游戏的家具、人物与坐卧前景分层（2026-11-21） | [全村坐卧分层](坐卧分层_20261121.md) |
| 吧台凳、咖啡座夏秋冬三季（2026-11-16） | [座位家具拆分 第八节](座位家具拆分_20261116.md)、样张 [31_咖啡座四季.png](../../reports/placeholder_art_20261115/31_咖啡座四季.png)、[33_吧台凳.png](../../reports/placeholder_art_20261115/33_吧台凳.png) |
| 主角浴巾走路图分层（2026-11-16） | [汤屋毛巾与更衣道具 第五节](汤屋毛巾与更衣道具_20261116.md)、样张 [30_主角浴巾分层对比.png](../../reports/placeholder_art_20261115/30_主角浴巾分层对比.png) |
| 斗虫补图制作与接入记录 | [斗虫界面补图](斗虫界面补图_20261116.md)、[斗虫状态专用图](斗虫状态专用图_20261116.md) | 已交齐并接入；规格与现行总状态只在下行总清单维护 |
| 斗虫缺图清单（2026-11-16，已全部交齐接上） | [斗虫缺图清单](斗虫缺图清单_20261116.md) | 状态栏和虫卡的框、打法和状态图标、虫身上的状态效果：图名、尺寸、帧数、用在哪、现在拿什么顶着 |
| 旧批次美术清查（2026-11-14） | [旧美术清查](旧美术清查_20261114.md)、逐张明细和前后截图 [reports/old_art_audit_20261114](../../reports/old_art_audit_20261114/) | 游戏里还在显示的旧目录图、已换的、重画清单、两轮删除（11-14 删 407 张；11-15 第二轮删已被取代的旧工具和只有它们用的 230 张） |

三张参考图只用于定画风，不作为运行时图集。参考目录保留 `.gdignore`，不参与 Godot 资源导入。

正式素材一张放几件由逐件有效像素决定，放不下就减少数量或单独生成，见 [标准 §4.3](GAME_ART_STANDARD.md#43-一张生成图放几件)。独立物件需真透明（出图一律纯品红底再去底），平铺底纹可不透明，见 [标准 §5](GAME_ART_STANDARD.md#5-文件透明与锚点)。

## 制作工具与相关测试

| 入口 | 用途 |
|---|---|
| `prepare_clear_farm_art.gd`、`clear_farm_art_board.gd`（2026-11-15 已删） | 10-29 旧农场素材的原稿整理和同尺度校对图；重跑会整份重写 `standard_v1/catalog.json`，已被后来的杂物、重画流程取代，见 [旧美术清查](旧美术清查_20261114.md) 第五节 |
| [slice_rows.gd](../../tools/art/minigames/slice_rows.gd)、[despill.gd](../../tools/art/minigames/despill.gd) | 按行切动画帧、粒子素材表（同一行同样大小的格子居中）；去掉品红底留下的紫边 |
| [slice_characters.gd](../../tools/art/characters/slice_characters.gd) | 人物原图切成立绘、服装、走路跑步图、动作表，主角按标记色拆层；`-- --qa <种类> <编号…>` 拼验收图 |
| [package_clear_farm_art.gd](../../tools/build/package_clear_farm_art.gd) | 制作美术试玩 PCK；打包流程见迁移记录 |
| [test_clear_farm_art.gd](../../tests/clear_farm/test_clear_farm_art.gd) | 正式资源、透明边缘、尺寸、登记与运行时引用检查 |
| [test_clear_farm_land.gd](../../tests/clear_farm/test_clear_farm_land.gd)、[test_clear_farm_ui.gd](../../tests/clear_farm/test_clear_farm_ui.gd) | 地形连片、土地网格、界面与场景显示回归；支持截图检查 |
| [test_content_registry.gd](../../tests/core/test_content_registry.gd)、[test_emote_bubbles.gd](../../tests/ui/test_emote_bubbles.gd) | 素材身份、替换回退及表情表现接口检查 |
| [prepare_season_art.gd](../../tools/art/village_c_tilemap/prepare_season_art.gd)、[cliff_kit.gd](../../tools/art/map_format/cliff_kit.gd)、[prepare_stone_water.gd](../../tools/art/village_c_tilemap/prepare_stone_water.gd) | 图块版：季节图、房子冬天版、室内墙纸地板、崖套件、石岸的去底切图对齐 |
| [capture_tilemap.gd](../../tools/art/village_c_tilemap/capture_tilemap.gd)、[test_clear_farm_tile_maps.gd](../../tests/clear_farm/test_clear_farm_tile_maps.gd)、[test_art_variants.gd](../../tests/core/test_art_variants.gd) | 图块版地图检查（挡路、铺面规则、补丁、换季、存档读回）、接入正式会话与崖套件、素材登记 |

在项目根目录运行已有美术资源检查：

```powershell
python tools/test/run_windows_tests.py --jobs 3 --suite clear_farm_art
```

此命令在冻结副本中运行所选测试以及启动、目录迁移检查，避免覆盖主目录的历史审计报告。运行期间不要修改项目文件。其他测试与截图方法见 [交接手册](../HANDOFF.md#运行与测试windows)；自动检查不能代替画风与实际拼接验收。

## 综合玩法文档

- [试玩说明：连片耕地与土地网格](../gameplay/CLEAR_FARM_PLAYTEST.md#连片耕地与土地网格)、[地表细节与风动](../gameplay/CLEAR_FARM_PLAYTEST.md#高清土壤地表细节与风动)：游戏操作与画面表现。
- [村民说明](../history/VILLAGE_CHARACTERS.md)：历史文档，旧三人村民示例的人物来源、占位和运行接口（模块 2026-11-12 已删）。
- [项目进度：美术占位清单](../PROGRESS.md#美术占位清单)：现有色块与后续替换范围；不会因归档而变成已完成素材。

## 尚未完成的素材目标

- **地图组合素材库**：图块版已有地面交界、泥岸石岸、崖带与崖套件、方块耕地地砖和四季图。2026-11-19 补入四季崖套件构件与木板路手画收边，见 [地图补缝验收](../../reports/art_map_gaps_20261119/验收.md)。节日使用专用地图。
- **颜色变体（现行做法；未定项标暂定）**：
  - **四季目录与版本回退**：地图景物（地面纹理、树、灌木、绿篱、草叶、崖带/石阶/端头、崖套件、房子）按 `spring`、`summer`、`autumn`、`winter` 目录存放同名同尺寸同锚点贴图（[标准 §15](GAME_ART_STANDARD.md#15-四季)），由 `map_root.gd` 的 `set_season()` 切换；`runtime/art_variants.gd` 支持 `any/spring/summer/autumn/winter`，同用途缺季节时只退到 `any`，不跨具体季节借用。56 名村民按四季与节日配对应服装立绘与行走图（`assets/characters/<人物编号>/`）。
  - **染色模板与程序乘色**：主角行走与干活动作（`ui/clear_farm/prop.gd`）中，`top`、`bottom`、`shoes` 为灰度明暗模板，运行时乘 `tints`（默认 `HERO_TINTS`：`top` `#eee5cf`、`bottom` `#3e4f78`、`shoes` `#6a4a2f`），`body`、`hairskin`、`hair`、`face` 为原色图不乘色（创角与手账调色界面、按明暗换发色及服饰颜色来源：**暂定，待用户定**）；干活动作拆出的 `metal` 层按五级工具乘 `TIER_TINTS`（普通/铜/铁/金/铂，开发定·**暂定，待用户定**），钓竿与捕虫网按材质分图不乘级色，钓鱼动作里的竿子按 `_rod` 遮罩叠 `rod_color`。深草、深水、林子纵深按 [标准 §7、§9、§12.2](GAME_ART_STANDARD.md#7-地面) 乘色压暗，昼夜按 `map_daynight.gd` 随季节与分钟连续调色。
  - **界面品质色与色弱区分**：物品品质角标（`ui/components/ui_skin.gd`）普通不画，1/2/3 级使用独立星标 `ur_quality_silver`（银）、`ur_quality_gold`（金）、`ur_quality_iridium`（紫），色弱模式叠加数字 `1`/`2`/`3`；斗虫血条支持 `normal`、`red_green`、`blue_yellow` 三套配色（低血量另加 `!`）。
  - **边界**：现有共用材质色系继续有效，本节只记录现行做法，不新定色号；其余类别（如变异作物等，目前借用 `icon_of`）是否另出独立色变版本，**暂定，待用户定**。
- **具体组合规则（现行做法；未定项标暂定）**：
  - **地图图层与数据驱动拼接**：地图从下到上按 `地面` → `玩家地砖` / `耕地` → `高台` → `桥码头` → `阴影` → `贴地` → `墙身` → `摆设`（含 `摆设/玩家放置`，按脚底 Y 排序，人到树或高摆设后淡至 0.55）→ `屋顶` → `最前` 叠加（[标准 §6.2](GAME_ART_STANDARD.md#62-图层从下到上)）。地面、通用玩家地砖与干湿耕地走对偶网格和无缝纹理。木板路用四向相邻格选择手画收边，水岸用 16 块，台地由 `map_cliff.gd` 自动拼崖。室内墙纸（64×192 三段竖条）与地板（128×128 无缝纹理）按“房间”层区名与 `room_styles` 组合。
  - **摆设、房子与影子组合**：摆设层挡路、遮挡与交互由 `config/decor_rules.json` 与 `runtime/map_rules.gd` 统一管；房子按 64×64 切格，墙身行数 `ceil(占地高 × 0.55)`（至少 2 行）进墙身层、上方进屋顶层；所有地面影子不画进素材，由程序按 [标准 §12.4](GAME_ART_STANDARD.md#124-影子) 统一绘制。
  - **人物与物品多用途组合**：主角按 `body` → `bottom` → `top` → `shoes` → `hairskin` → `hair` → `face`（干活另含 `metal`）从下到上逐层叠加同网格帧，并按 `anchors.json` 挂接随身物与钓竿尖端；物品先画母版再按 `map`（源像素 ÷ 4）、`icon`（128×128）、`codex`（512×512）等 `usage` 出图（[标准 §24](GAME_ART_STANDARD.md#24-能互动的东西)），由 `runtime/art_variants.gd` 按 `USAGE_FALLBACK` 与季节/方向/动作逐级回退。其余服饰轮廓模板、跨物种融合虫部件对齐及后续新增素材交付配额：**暂定，待用户定**。
- **正式素材覆盖**：按当前清单逐件核对；新物品与人物四向动作已接入，不能从 10-29 迁移记录恢复整类待办。仍缺的图与无法核清的验收见 [本次核对报告](../../reports/cleanup_20261118/文档核对_docs_misc.md)。

三张参考图和像素密度不变。后续素材制作仍按用户授权范围执行，并在同次提交中更新项目进度。

网页批量出图的提示词格式（分组、参考图、存盘标签）见 [网页出图提示词格式](网页出图提示词格式.md)，准备提示词的会话照它写。
- [虫子部件表画法注意](虫子部件表画法注意.md)：重画虫子部件表时提示词要补的要求（2026-11-10）

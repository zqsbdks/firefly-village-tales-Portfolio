# 物品缺图批次的处理（2026-11-10）

批次说明、名单和提示词在 [art_work/items_20261110/](../../../art_work/items_20261110/README.md)。这里是合成和切图：`process_batch.gd`（接着上一批 `tools/art/items_20261108/` 的去底、切件函数）和包了超时的 `run.ps1`。只出图片和索引，不改物品表、不接进游戏。

## 用法

从项目根目录跑（独立进程，默认 600 秒超时；脚本解析出错时 Godot 不会自己退出，超时会结束它）：

```powershell
powershell -File tools/art/items_20261110/run.ps1 seeds     # 85 包种子：空白种子袋印作物图标
powershell -File tools/art/items_20261110/run.ps1 tiles     # 墙纸、地板、小路 52 件图标
powershell -File tools/art/items_20261110/run.ps1 sheets    # raw/ 里已有的原图按 sheets.json 切（可在后面写原图名只切几张）
powershell -File tools/art/items_20261110/run.ps1 oldmaps   # 上一批家具 100 件、装饰 40 件：母版缩成地图版
powershell -File tools/art/items_20261110/run.ps1 qa        # 验收图 → reports/items_20261110/qa_<类>.png
```

每次把这次做的记进 `.test_runs/items_index_1110/part_<做什么>.json`，再并进正式索引：

```powershell
python tools/art/items_20261108/merge_index.py --patch .test_runs/items_index_1110/part_sheets.json
```

## 各种图怎么处理

| 种类（sheets.json 的 `kind`） | 做法 | 成品 |
| --- | --- | --- |
| 种子（不用原图） | 空白种子袋 `assets/items/icon/product_09_1_icon.png` 下半截最亮的那块标签上，印作物图标（缩到标签的九成）；地图掉落物从图标缩到 44 宽 | `assets/items/seed/<种子编号>_icon.png`、`_map.png` |
| 墙纸、地板、小路（不用原图） | 整张贴图缩进样板的面：墙纸一卷、地板带前沿的方板、小路嵌在泥土边里的圆角方块，描边用贴图平均色压暗；`templates/` 里有手绘底板（备选组 `ii_tpl` 画了才有）就改成把贴图印到底板的绿色面上 | `assets/items/tile/<编号>_icon.png` |
| `icon` | 去品红底、从左到右切件；背包图标 128×128（主体 112）、地图掉落物 44 宽 | `assets/items/icon/<原图名>_<第几件>_icon.png`、`_map.png` |
| `placed` | 同上切件；图标 128×128；地图版同一张用同一个比例，每件不超出自己占的格数（每格 64 源像素、留 4） | `assets/items/placed/<原图名>_<第几件>_icon.png`、`_map.png` |
| `hold_walk` | 逐格按裤子、鞋子的标记色和主角走路图的同一格对齐（比例取腿高比的中位数，腿的中线和鞋底对齐），每格 96×144（比走路格高 16，下边对齐）；照走路图拆身体、上衣、裤子、鞋子四层，每帧最高点（举起的手）记进 `anchors.json` 的 `hold` | `assets/characters/protagonist{,_female}/hold_<层>.png` |
| 上一批家具、装饰（不用原图） | 母版 `assets/items/{furniture,decor}/<编号>_master.png` 去透明边后缩到 `old_map_widths.json` 里的宽（只缩不放）；室内美术那批给村民屋里缩过的 55 件照用同一个宽，同一件东西只有一个大小 | `assets/items/furniture/<编号>_map.png`、`assets/items/decor/<编号>_map.png` |
| `template` | 切出三件底板存进 `art_work/items_20261110/templates/<类别>.png`，再跑一次 `tiles` | 52 件图标重做 |

处理会打印要人工看的情况（`NOTE`）：件数和名单对不上、几件挨在一起只能硬切、举物走路有帧超出格子、原图太小要放大。出现了就看图，不行的重画。

## 现在做到哪（2026-11-10）

- 种子 85、墙纸地板小路 52 已合成（墙纸地板小路用的是手绘底板 `ii_tpl_01.png`）。
- 默认队列的 9 张原图已切完：虫食和陷阱杯等小物 8 件、斗虫锻炼器材 4 件、奖杯 13 件和金斗盆、保留旧物品摆件 9 件，共 35 件，每件一张图标、一张地图版。
- 举物走路两张（`ii_hold_m.png`、`ii_hold_f.png`）主管定由设置菜单会话切和接，这里没处理；`sheets` 里的 `hold_walk` 切法留着可用。
- 旧画风 9 件的两张已画，看图后只采用了 4 件（竹编手环、稀有虫卵、平底锅、蒸笼，都在 `ii_old_01.png`），已切图并接上：
  - `ii_old_02.png`（砂锅、烤箱、甜品台、饲养箱）整张画成了像素画风，和已确认的画风不一致，不采用；重画的提示词是 `ii_old2b` 组（`ii_old_03.png`，把“不是像素画”写死了）。
  - `ii_old_01.png` 里的星石戒指不采用：设定原件（游戏档案）写它是“红宝石×1、金矿石×5”合成的，上次的提示词写成了银戒指配淡蓝石和六芒星，和设定不符；按设定重画成金戒指镶红宝石，提示词是 `ii_old1b` 组（`ii_old_04.png`）。
  - 不采用的在 `sheets.json` 里标了 `rejected`（整张）或 `skip`（单件）和原因，`sheets` 会跳过；这 5 件现在照旧用旧图，重画的两张画好后跑 `sheets`、并索引就接上。
- 都并进了 `assets/items/index.json`，验收图在 `reports/items_20261110/`。

同一张摆设图里占格数相同的件共用一个比例；高度上限在 `sheets.json` 的 `max_h`（奖杯另定：名人奖杯约 92、其余约 72 源像素，主角 104），没写按一格半 96。

## 接进游戏（已接，主管 2026-11-10 定）

- **新物品表里的 141 件**（种子、墙纸地板小路、耐力果冻、灵巧果冻、虫肉、陷阱杯）：`tools/data/build_items_v2.py` 从图索引给还没有图的补 `icon`、`map`（合成的按物品表键对，补画的按名字对），重新生成了 `config/items_v2.json`；只多了这两个字段。
- **不在新物品表里的**（保留旧物品、斗虫锻炼器材和奖杯）：`runtime/item_catalog.gd` 的 `legacy_art()` 按名字在图索引里找补画的图（原图名 `ii_` 开头），界面取图标时用它（`ui/clear_farm/farm.gd` 的 `_art_id`），摆在院子里的设备和摆件画地图版（`_draw_machine`）。
- **摆设资料**：`runtime/game_config.gd` 的 `_decor()` 给还没有图的摆设补 `art`（地图版），家里摆出来就是图，不再是色块；占地、摆放层、价格没动。虫子标本框、村庄纪念画、乡村纪念座钟三件摆在家里时原来就有室内美术那批的图（`area_view.gd` 的 `HOME_DECOR_ART`），照旧用那批的，只有背包图标换成新图。
- 存档指纹没变：进指纹的物品字段不含图标路径，旧物品的图只挂在界面取图那一层，没有改内容编号。
- 新图的 `.import` 文件随图一起提交。

## 上一批家具、装饰摆出来的图（2026-11-10，主管定）

上一批（items_20261108）的家具 100 件、装饰 40 件原来只有母版和背包图标，摆在家里、院子里是色块。现在：

- `old_map_widths.json`：每件的地图版宽度（源像素，一格 64、主角高 104）。室内美术那批已经缩过的 55 件用它的宽；其余 85 件开发定（暂定）。宽度超过“占地格数 × 64 + 16”的压到这个数（15 件，如被炉、立式钢琴、地炉、秋千、水车），免得图比占地宽出太多；占地本身没改。
- `oldmaps` 把母版缩成地图版并记进图索引（用途 `map`），`build_items_v2.py` 重新生成后物品表里这 140 件多了 `map`；`game_config.gd` 的摆设资料看到 `map` 就写进 `art`，家里按原来的画法画图。院子里的装饰本来就按物品表的地图版画，有了 `map` 就不再是色块。
- 旗杆（`decor_08_3`）的母版右边带进了隔壁竹篓的半截：缩图时只留最大的一块，背包图标也照清过的重出了。
- 新装饰里摆在户外的 4 件（金属方框路灯、乳白庭院柱灯、海岸鸟巢箱、庭院鸟浴盆）图在 `assets/map_interior/style_variety/`，院子里原来取不到、画成色块：`farm.gd` 的 `_draw_machine` 取不到登记的地图版时直接画摆设资料里的图。
- 占地、摆放层、价格、碰撞都没动，存档指纹没变。
- 截图自查：`capture_decor.gd`（要开窗口渲染，不加 `--headless`）开真实场景，只换显示用的摆设表，把有图的家具、摆件排进自己家和院子截图 → `reports/items_20261110/shots/`；和主角的 1:1 比例对照图在 `reports/items_20261110/qa_old_*_scale.png`。

没动的：上一批里挂在墙上的东西（挂钟、挂轴、挂历、风景挂画、鱼拓、暖帘、竹帘、墙上搁板、吊灯、风铃、吊兰等）在摆设规则里一直按落地的算，现在画出来是立在地上的样子；改成挂墙要动摆放规则，不在这次范围内。

该挂墙的那十来件的编号、名字、图的宽高和现在的占地列在 [wall_items.json](wall_items.json)（主管定：改成挂墙交给新家具装饰会话做）。

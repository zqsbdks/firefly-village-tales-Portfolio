# 节日地图站位数据

2026-11-09 用户定：每场节日一张（或几张）节日专用地图，像星露谷那样整张图都是节日现场，56 人分布在整张图上各做各的事。
这里每场节日一个文件，同一份数据既画分布图，又生成游戏里的节日站位。

## 文件格式（`<节日编号去掉 festival. 前缀>.py`）

- `FESTIVAL`：节日编号。
- `MAPS`：`{地图编号: {"title": 图标题, "note": 图下说明, "view": (x0, y0, x1, y1), "decor": [(x, y, 宽, 高, 名字, 颜色), ...]}}`，`view` 可选，大地图只画有人的那一块（格坐标，含头不含尾）；单位是格（16 世界单位）。`decor` 是节日布置（帐篷、摊位、彩门……），现在只画在分布图上，美术画好后做成地图补丁（`tools/art/map_format/map_patch.gd`）。
- `ZONES`：`{区: (颜色, 说明)}`，分布图上按区上色。
- `PEOPLE`：`[(村民编号去掉 npc., 地图, x, y, 朝向, 区, 在干什么, 走动的点或 None), ...]`，56 人一人一行。朝向 `up`、`down`、`left`、`right`；走动的点是格坐标列表，村民每 20 分钟换一个点走过去（`runtime/villagers.gd`）。
- `DIALOGUES`（可选）：`{村民编号去掉 npc.: [第一句, 第二句]}`，与 `PEOPLE` 使用同一组编号；每人的列表是一段连续对白，不是随机候选。目前仅 `joint_festival.py` 使用，内容为“开发定（用户 2026-11-09 授权）”。只供该场祭典进行中、本人在场时交谈，不预设好感、恋爱、个人剧情、季节或年份；不写入每日普通聊天池。
- 分几个时段的节日（百鬼夜行祭先在商店街集合、再去月影竹林）写 `PHASES = [{"maps": ..., "people": ...}, ...]`，和 `tools/data/build_villagers.py` 里这场节日的 `phases` 一一对应；只有一个时段时直接写 `MAPS`、`PEOPLE`。

- `ANNUAL`（可选，2026-11-09 节日逐年变化）：`{"map": 地图, "near": (x, y), "phase": 第几个时段}`，都可省略。B、C 年 `build_villagers.py` 在 `near`（默认会场点）最近、不压任何布置的 2×1 空地放“年度小节目展台”（`annual_display`，`art: 待画`），小节目主持站到旁边，同图两位没有岗位的孩子来看；生成 `{"if": {"annual": "B"}, "positions": {时段: {村民: 位置}}}` 变体，只记挪动的人。见 [节日逐年变化](../../../docs/gameplay/节日逐年变化.md)。

## 用法

- 画分布图：`python tools/data/festival_layouts/render_sketches.py`（可带节日名只画一场），图出在 `docs/gameplay/map_sketches/festival_<节日>_<地图>.png`。
- 进游戏：`python tools/data/build_villagers.py`，有数据文件的节日用这里的站位，没有的还用自动分区（`fest_layout`）。
- 台词接入：`build_villagers.py` 导出站位和 `DIALOGUES`，校验全员 56 人、每人两句非空文字；`runtime/villagers.gd` 在节日会场交谈时读取，初识优先，整段每天一次且不占日常段数。活动描述仍只由 `render_sketches.py` 展示，台词不画进分布图。修改台词后须重跑 `python -X utf8 tools/data/build_villagers.py`；仅改活动描述时只重画本场：`python -X utf8 tools/data/festival_layouts/render_sketches.py joint_festival`。
- 检查：每个时段 56 人都有位置、站的格能走、同一张图上不重格、不站在会挡路的布置上（名字带席、长凳、长椅、垫、舞台、区、钓点、起点、草坪、花火的布置能站），画图和生成时都会查。
- 布置有了正式图以后（2026-11-12，`config/festival_decor.json` 按图种的占地算挡路）：带顶的整棚摊子图比占地高，**正后面不站人**（只露头顶），出摊的站两侧或前面；矮桌、镂空的架子后面可以站。站位不能落在挡路布置的占地里，也不能被布置围在走不到的小块里，`tests/clear_farm/test_clear_farm_festival_closeout.gd` 的 `test_decor_art_and_blocks` 会查；改完站位或布置跑 `build_villagers.py`、`build_festival_decor.py` 再跑这组测试。

## 已做的节日（2026-11-09）

春巡回马戏团（终点站）、春山巡游盖章赛（商店街集合加四个盖章点共五张图）、夏斗虫大会（商店街）、泉水花火祭（清源神社）、海上舟宴（潮见港）、秋丰收祭（商店街）、秋钓鱼大会（潮见港）、百鬼夜行祭（18 点商店街，19 点后风铃巷和月影竹林）、冬物产与工艺展（集会所大厅加门外广场）、岁末祈福祭（清源神社）、两社联合祭典（整张御岳两边）。

- 一场节日的人可以分在几张图（盖章赛五张、冬物产与工艺展两张、百鬼夜行祭第二段两张）；游戏里节日的“会场”还是 `build_villagers.py` 里第一个会场点，别处的人照样过节。
- 惊蛰宫修好后的变体还没有数据文件，生成时仍用自动分区。

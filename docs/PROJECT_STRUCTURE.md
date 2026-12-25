# 项目结构与文件归属

本文件规定模块职责、目录位置和新增文件的归属。当前功能状态先核对 [PROGRESS.md](PROGRESS.md)、代码与测试；用户变更以 [最新设定对照表](最新设定对照表.md) 为准，未覆盖的设定以 [游戏档案](design_source/游戏档案.md)、[世界观与主线剧情](design_source/世界观与主线剧情.md) 为准，缺失资料标“暂定／待补”。

## AI 接手顺序

1. 阅读根目录 [AGENTS.md](../AGENTS.md)、[HANDOFF.md](HANDOFF.md) 和进度的“当前进行中与下一步”。
2. 检查 `git status`、当前分支和已有修改，再按本文件定位负责该功能的模块。
3. 查设定对应章节、相关代码和已有测试。历史文档中的版本、数量、入口和完成状态不能当作当前事实。
4. 大改动先提供方案；已确认的方案继续执行。每完成一项功能，运行相关检查，在同一次中文本地提交中更新进度条目、当前状态和更新记录。

## 目录职责

| 位置 | 放什么 | 使用边界 |
|---|---|---|
| 根目录 | `project.godot`、`clear_farm.tscn`、`启动游戏.cmd`、README、AI 约定 | 保持启动与导航入口简短；不堆临时脚本、截图或阶段报告 |
| [core/](../core/) | 可复用领域规则、事务账本、时间与日结模型 | 不依赖场景、UI、`runtime/` 或美术；支持独立测试及迁移目录检查 |
| [runtime/](../runtime/) | 游戏会话、配置适配、地图、内容目录、跨系统协调 | 接入领域模块，决定玩家命令、位置门控、存读档和权威状态 |
| [runtime/save_profiles/](../runtime/save_profiles/)、[save_validators/](../runtime/save_validators/) | 保留的历史存档配置及验证代码 | 保留历史语义；不得因文件名旧或没有直接调用就擅删 |
| [ui/clear_farm/](../ui/clear_farm/) | 当前农场场景、非农场地图视图、地形与景物绘制；手账（菜单）在 [notebook.gd](../ui/clear_farm/notebook.gd)，设置页在 [settings_page.gd](../ui/clear_farm/settings_page.gd)，统一动作表（改键）在 [input_bindings.gd](../ui/clear_farm/input_bindings.gd)，画面和无障碍设置在 [game_settings.gd](../ui/clear_farm/game_settings.gd)，天气画面在 [weather_fx.gd](../ui/clear_farm/weather_fx.gd) | 处理输入与显示，通过会话发命令；不另建一份玩家库存或结算状态 |
| [ui/components/](../ui/components/) | 可复用界面、活动表现、表情、存档槽和反馈组件 | 有些只有独立测试或示例接入；存在组件不等于当前农场已使用 |
| [config/](../config/) | JSON 配置、来源资料表、内容身份及村民资料 | 数值改动需核对来源和存档指纹；来源目录不等于可玩清单 |
| [examples/](../examples/) | 独立领域宿主与事务接入示例 | 仍被测试使用；不作为玩家启动入口，不供正式会话反向依赖 |
| [tests/](../tests/README.md) | 分类用例、共用测试辅助、旧档夹具和开发工具测试 | 保持用例名称唯一；测试准备不能绕过真实玩法门控伪造通过 |
| [tools/](../tools/README.md) | 测试、启动、打包、资料提取、美术准备工具 | 工具从自身路径确定项目根目录，不能假定调用者的工作目录 |
| [docs/](README.md) | 交接、结构规范、进度、玩法、系统说明、历史记录 | 当前状态、规则依据、历史证据分别标明；新阶段记录不堆在根目录 |
| [assets/](../assets/)、[art_work/](../art_work/) | 正式资源；生成原稿与完整来源记录 | 美术入口见 [docs/art/](art/README.md)，两者用途不互换 |
| [reports/](../reports/) | 已整理的验收证据，按任务或日期建目录 | 保存截图、结果与必要清单；冻结报告中的历史路径和哈希不随搬迁重写 |
| `.test_runs/` | 测试运行副本、临时探针、自动日志和待筛选截图 | 忽略入库；可重建副本可清理，有价值的验收结论先整理到 `reports/` |
| `build/`、`.godot/`、`tools/godot/` | 导出程序；Godot 缓存；本地引擎 | 忽略入库，不进入源码交付包；引擎不随目录整理移动 |

`CLAUDE.md` 只转引 `AGENTS.md`，避免维护两套 AI 规则。

## 模块定位

下表中的“入口”是查找修改位置的起点。玩法完成与否仍查看进度，不能由模块存在推断。

| 模块 | 规则／配置入口 | 会话或表现入口 | 对应测试位置 |
|---|---|---|---|
| 玩家命令与存档 | [inventory_ledger.gd](../core/inventory_ledger.gd)、[session_ledger.gd](../runtime/session_ledger.gd) | [game_session.gd](../runtime/game_session.gd)、[game_save_migration.gd](../runtime/game_save_migration.gd)、[save_guard.gd](../runtime/save_guard.gd)（备份与恢复） | `tests/session/test_game_session.gd`、`tests/clear_farm/test_clear_farm_session.gd`、`tests/clear_farm/test_clear_farm_save_guard.gd` |
| 地图与行走 | [clear_world.gd](../runtime/clear_world.gd)、[clear_farm_map.gd](../runtime/clear_farm_map.gd) | [farm.gd](../ui/clear_farm/farm.gd)、[area_view.gd](../ui/clear_farm/area_view.gd) | `tests/clear_farm/test_clear_farm_tile_maps.gd`、`test_clear_farm_ui.gd` |
| 图块版地图（正式地图格式） | [tile_maps.gd](../runtime/tile_maps.gd)（登记表、存档、换图）；背景装饰规则表 [decor_rules.json](../config/decor_rules.json)、背景和地面规则的读表入口 [map_rules.gd](../runtime/map_rules.gd)（2026-11-15，地面规则照旧在 `map_defs.gd`） | [tools/art/map_format/](../tools/art/map_format/)（地图场景脚本、试玩外壳；说明 [地图格式](systems/地图格式.md)） | `tests/clear_farm/test_clear_farm_tile_maps.gd`、`tests/clear_farm/test_clear_farm_decor_rules.gd`、`tools/art/village_c_tilemap/capture_tilemap.gd` |
| 正式地图美术 | — | [tools/art/map_grid/](../tools/art/map_grid/)（`build_map_art.gd` 按布局给 21 张户外图和正式农场摆美术，`prepare_world_art.gd` 处理新图，`art_*.gd` 是场景里用的影子、桥、横条、按格铺纹理；图在 `assets/map_world/spring/`，原图和生成记录在 `art_work/map_world_20261108/`） |
| 能互动物品美术试验 | — | [tools/art/item_test/](../tools/art/item_test/)（母版处理、试玩里的试验区、截图录像；图在 `assets/item_test/`，规则见[美术标准 §24](art/GAME_ART_STANDARD.md)） | `tools/art/item_test/record_items.gd` |
| 时间、天气与体力 | [world_clock.gd](../core/world_clock.gd)、[game_survival.gd](../runtime/game_survival.gd) | 会话的时间推进、睡觉和累倒处理 | `tests/core/test_world_clock.gd`、`tests/session/test_game_time_recovery.gd` |
| 种植与肥料 | [farming_domain.gd](../core/farming_domain.gd)、[seasonal_crop_catalog.gd](../runtime/seasonal_crop_catalog.gd) | 会话种植命令、农场图块版地图的耕地层（[farm.gd](../ui/clear_farm/farm.gd) 的 `_sync_soil`） | `tests/core/test_farming_domain.gd`、`tests/clear_farm/test_clear_farm_land.gd` |
| 商店、出货与报价 | [commerce_domain.gd](../core/commerce_domain.gd)、[economy_rules.gd](../runtime/economy_rules.gd)、[game_economy.gd](../runtime/game_economy.gd) | 会话交易与日结、农场菜单 | `tests/core/test_economy_rules.gd`、`tests/session/test_game_trade_quote.gd` |
| 清障、采集与工具 | 地上的东西总表 [world_objects.json](../config/world_objects.json)、读表 [world_objects.gd](../runtime/world_objects.gd)、原件采集目录 [gathering_catalog.gd](../runtime/gathering_catalog.gd) | 会话清障与工具命令、农场输入 | `tests/clear_farm/test_clear_farm_world_objects.gd`、`tests/clear_farm/test_clear_farm_session.gd` |
| 钓鱼与搏鱼 | [fishing_session.gd](../core/fishing_session.gd)、[game_fishing.gd](../runtime/game_fishing.gd)、[fishing_ecology_catalog.gd](../runtime/fishing_ecology_catalog.gd) | [activity_canvas.gd](../ui/components/activity_canvas.gd) 与会话钓鱼入口 | `tests/core/test_fishing_*.gd`、`tests/session/test_game_fishing_*.gd`、`tests/ui/test_fishing_*_presentation.gd` |
| 虫子、捕捉与蜕变 | [insect_domain.gd](../core/insect_domain.gd)、[capture_sources.gd](../core/capture_sources.gd)、[game_insect_life.gd](../runtime/game_insect_life.gd) | 会话捕虫、喂养、蜕变和农场虫箱 | `tests/core/test_insect_*.gd`、`tests/session/test_game_insect_*.gd` |
| 斗虫与被动 | [battle_arena.gd](../core/battle_arena.gd)、[battle_passive_adapter.gd](../runtime/battle_passive_adapter.gd)、[battle_skills.gd](../runtime/battle_skills.gd)（招表） | 活动画布、[battle_feedback.gd](../ui/components/battle_feedback.gd) | `tests/core/test_battle_*.gd`、`tests/session/test_game_battle_passive.gd` |
| 果树与动物 | [orchard_domain.gd](../core/orchard_domain.gd)、[livestock_domain.gd](../core/livestock_domain.gd) | 会话果树、畜牧命令及农场菜单 | `tests/core/test_orchard_domain.gd`、`tests/core/test_livestock_domain.gd`、`tests/session/test_game_farm_life.gd` |
| 制作、料理与工具升级 | [production_domain.gd](../core/production_domain.gd)、[game_config.gd](../runtime/game_config.gd) | 会话制作、厨具、料理增益与升级命令 | `tests/core/test_production_domain.gd`、`tests/clear_farm/test_clear_farm_cooking.gd` |
| 村民、日程与社交 | 2026-11-07 起：[villager_schedule.gd](../core/villager_schedule.gd)（日程规则）、[villagers.gd](../runtime/villagers.gd)（56 人在哪、屋子开门、店主在柜台、节日站位、交谈记录）、[villager_routes.gd](../runtime/villager_routes.gd)（走路路线）、[social_progression.gd](../core/social_progression.gd)（好感、交往、求婚、结婚）、[heart_events.gd](../runtime/heart_events.gd)（好感剧情触发、婚礼过场，资料 [heart_events.json](../config/heart_events.json) 由 [build_heart_events.py](../tools/data/build_heart_events.py) 从剧本生成）、[story_view.gd](../ui/clear_farm/story_view.gd)（剧情演出画面）、[festival_games.gd](../runtime/festival_games.gd)（八场节日小游戏的规则）、[festival_years.gd](../runtime/festival_years.gd)（节日逐年变化：三年循环、小节目、节日台词、纪念页；资料 [festival_dialogues.json](../config/festival_dialogues.json) 由 [build_festival_dialogues.py](../tools/data/build_festival_dialogues.py) 生成；展台和图样卡的图登记在 `config/festival_booths.json`，由 [cut_booths.py](../tools/art/festival_booths/cut_booths.py) 切图时写）、[festival_game_view.gd](../ui/clear_farm/festival_game_view.gd)（马戏团三项、花火画面）、[npc_mail.gd](../runtime/npc_mail.gd)（村民来信寄送，资料 [npc_mail.json](../config/npc_mail.json) 由 [build_npc_mail.py](../tools/data/build_npc_mail.py) 生成）、[村民日程资料](../config/villagers.json)（[build_villagers.py](../tools/data/build_villagers.py) 生成）；[npc_schedule.gd](../core/npc_schedule.gd)（日程底层，`villager_schedule.gd` 在用）；旧三人示例 `village_characters.gd` 2026-11-12 已删 | 会话谈话／赠礼／交往求婚、各图和屋里的村民、店主柜台、节日站位 | `tests/clear_farm/test_clear_farm_villagers.gd`、`tests/clear_farm/test_clear_farm_heart_events.gd`、`test_clear_farm_gates.gd`、`test_clear_farm_festival_games.gd`、`test_clear_farm_wishes.gd`、`test_clear_farm_npc_mail.gd`、`tests/session/test_game_village_session.gd` |
| 委托、日记与主线 | [progression_domain.gd](../core/progression_domain.gd)、[game_progression.gd](../runtime/game_progression.gd)、[main_story.gd](../runtime/main_story.gd)（2026-11-07 主线的资料、台词和计算） | 会话委托与惊蛰宫命令、农场手册 | `tests/core/test_progression_domain.gd`、`tests/session/test_game_progression_session.gd` |
| 信件 | [game_letters.gd](../runtime/game_letters.gd) | 会话 `letter_read`、`letters_status()` 与家门口信箱 | `tests/clear_farm/test_clear_farm_letters.gd` |
| 成就 | [game_achievements.gd](../runtime/game_achievements.gd) | 会话 `_track_achievements`、`achievements_status()` 与手账的成就页 | `tests/clear_farm/test_clear_farm_achievements.gd` |
| 内容身份与获取表现 | [content_registry.gd](../runtime/content_registry.gd)、[art_variants.gd](../runtime/art_variants.gd)、[game_acquisition.gd](../runtime/game_acquisition.gd) | `ui/components/acquisition_*.gd`、[content_sprite.gd](../ui/components/content_sprite.gd) | `tests/core/test_content_registry.gd`、`tests/core/test_art_variants.gd`、`tests/session/test_game_acquisition*.gd`、`tests/ui/test_acquisition*.gd` |
| 文本与输入接口（M0-03） | [localization.gd](../runtime/localization.gd)（按文本键取文字、缺译回退简中）、文本表 [config/localization/](../config/localization/)、检查器 [check_localization.py](../tools/data/check_localization.py) | [input_bindings.gd](../ui/clear_farm/input_bindings.gd)（动作 ID、设备提示）、[focus_nav.gd](../ui/components/focus_nav.gd)（窗口焦点）；规范见 [文本与输入接口](systems/文本与输入接口.md) | `tests/clear_farm/test_clear_farm_text_input.gd`、`tests/tools/test_check_localization.py` |

## 依赖与修改边界

- `core/` 提供规则；`runtime/` 使用规则组织事务；`ui/` 读取会话投影、提交玩家命令并显示结果。领域规则不调用界面，界面不直接扣钱、掉落或保存领域状态。
- `GameSession` 是玩家状态权威。新增命令通常依次检查守卫白名单与位置 → 参数 schema → 命令处理 → 视图与错误提示 → 会话／界面测试。
- `examples/` 与测试可组合领域模块验证独立接入；正式会话不依赖示例宿主。已有临时数值、未完成玩法、历史适配代码不能在“整理目录”时顺带改写。
- 正式资源 ID、稳定内容身份、配置哈希和存档指纹有兼容要求。改路径时更新 `res://`、相对 `preload/load`、工具、文档和测试，并将 `.gd.uid`／shader UID 与源文件一同移动。
- 来源 JSON、生成原始提示词、参考图哈希及冻结验收清单保留原始证据。当前导航可以指向新位置，历史证据里的路径只说明当时结构。

## 新文件放哪里

| 新内容 | 归属与命名 |
|---|---|
| 可独立复用的玩法规则 | `core/<功能>_domain.gd`，纯算法或账本沿用明确用途名称 |
| 主体接入、来源适配、地图 | `runtime/`；优先扩展已有责任模块，避免同一功能出现第二份状态权威 |
| 农场专属输入或绘制 | `ui/clear_farm/`；跨场景复用的表现组件放 `ui/components/` |
| 当前玩家操作说明 | `docs/gameplay/`；设定原件放 `docs/design_source/`，不要在原件里写实现笔记 |
| 模块接口、配置与边界说明 | `docs/systems/`；阶段方案、旧版本记录和性能实验结论放 `docs/history/` 并注明时间和状态 |
| 美术文档与参考图 | `docs/art/`；实际素材、母稿的位置遵循美术总入口 |
| Godot 回归用例 | `tests/core/`、`session/`、`ui/`、`clear_farm/` 中合适一类，文件名 `test_<用途>.gd` 全局唯一 |
| 共用测试准备与旧档 | `tests/support/`；固定输入与旧档放 `tests/fixtures/`，注明生成版本，不能默默重生成替换 |
| 开发工具及其测试 | `tools/test/`、`data/`、`build/`、`art/`；Python 工具测试放 `tests/tools/test_*.py` |
| 临时检查与正式验收 | 临时文件放 `.test_runs/<任务>/`；筛选后的结论和证据放 `reports/<任务或日期>/` |

不为每个单文件新建一层目录。新增类别确有需要时，在本表和根导航中同步登记，避免出现 `misc`、`new`、`backup` 等含义不清的长期目录。

## 清理与验证

删除候选先检查路径引用、资源 UID、动态加载、测试和历史用途。被回归测试使用的组件、示例、旧档夹具与历史来源不能仅凭“主场景没引用”删除。确认废弃的代码及配套 UID 一起删除，版本恢复依靠 Git，不在活动目录再留一份副本。

搬迁完成后至少检查资源与文档路径、冷导入、测试发现数量、启动和相关回归。涉及工具／全项目目录时运行完整 Godot 回归及 Python 工具测试，保留实际验证范围；新增或调整画面还需图形验收。具体命令见 [测试说明](../tests/README.md) 和 [交接手册](HANDOFF.md)。

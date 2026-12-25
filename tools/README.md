# 开发工具入口

脚本按用途分类，以下命令以项目根目录为当前目录。工具内部从脚本路径定位项目，支持从其他目录调用。

只排除项目根目录的 `build/` 构建输出；`tools/build/` 是正式工具源码，必须进入 Git、冻结验证副本和源码交付包。

| 目录／工具 | 作用 |
|---|---|
| [test/run_windows_tests.py](test/run_windows_tests.py) | Windows 冻结副本回归；本轮统一 `--jobs 4`，同源文件锁拒绝重叠运行；空闲 worker 按成功耗时记录领组，天赋采矿慢组随后串行；默认 600 秒超时、脚本报错后 15 秒无输出提前结束，停止原因单独记录；每阶段原子写结果，保留历史日志、汇总、源码清单与补丁，只清理已结束的工程副本 |
| [test/run-tests.ps1](test/run-tests.ps1)、[test/run-tests.sh](test/run-tests.sh) | PowerShell 入口／Bash 回归入口 |
| [test/check-relocation.sh](test/check-relocation.sh) | 独立目录中的领域模块加载检查 |
| [test/benchmark_clear_farm.gd](test/benchmark_clear_farm.gd) | 农场性能测量 |
| [qa/light_finish/](qa/light_finish/audit_windows.gd) | 光源验收。用 Windows 运行器选跑 `clear_farm_window_lights` 导出逐栋窗灯矩阵。用 [render_lighting.gd](qa/light_finish/render_lighting.gd) 采集四季夜景和真实渲染帧。 |
| [test/battle_balance.gd](test/battle_balance.gd) | 斗虫平衡模拟：虫种两两对打统计胜率、背击、行动占比；加 `styles` 做打法对照、加 `sizes` 做纯体型对照 |
| [test/battle_depth_sim.gd](test/battle_depth_sim.gd) | 斗虫策略深化的平衡模拟（2026-11-09）：同资源五种打法互打胜率表、喂养模板对比、难度档标定与系数扫描、加速跳过一致性；结果见 `reports/battle_depth_20261109/` |
| [test/battle_tier_calib.gd](test/battle_tier_calib.gd) | 斗虫难度档逐档标定（2026-11-10）：给一档和几个系数，测刚抓野虫、中等培养、满培养对该档的胜率，用来定 `DUEL_TIER_FACTORS`；结果见 `reports/battle_depth_20261109/20_难度档重新标定.md` |
| [test/feed_cap_sim.gd](test/feed_cap_sim.gd) | 每项喂养加成上限的扫描（2026-11-10）：沿用上面的喂养模板对比，给定上限点数，看 7 种代表虫的最好喂法；结果见 `reports/feed_cap_20261110/` |
| [art/insect_scenes/](art/insect_scenes/prepare_insect_scenes.gd) | 捉虫近景切图接入（2026-11-10）：`prepare_insect_scenes.gd` 把 `art_work/insect_scenes_20261110/raw/` 里到了的原图去底、按排法切成单件存进 `assets/minigames/investigate/`（近景）和 `assets/map_world/marks/`（地图标记），并从调查物母版缩出落叶堆、朽木的地图版（加 `-- --selftest` 用假图自测）；`capture_insect_scenes.gd` 不进游戏直接截落叶堆、朽木、树洞三种近景。做法见 [批次说明](../art_work/insect_scenes_20261110/README.md) |
| [qa/map_audit/](qa/map_audit/walk_check.gd) | 2026-11-15 全面检查·地图：`walk_check.gd`（无界面）用游戏的 `World.walkable` 查落脚点、死角、来回对不上、走到地图边上、斜角、关卡没开时的走法、新档农场、自己家各级；`render_maps.gd`（要画面）把 87 张图块地图四季整图、“东西”层、灰盒层和每格挡路原因画出来，`analyze_render.py` 查空气墙、灰盒、紫块、空白、换季；`capture_times.gd` 游戏里每张图四季 × 白天傍晚夜里截图，`sheet_times.py` 拼图比对；`crop_sheet.py` 按格子裁图拼图；`scale_check.gd` 量树、房子画面高度。结果见 [地图全面检查](../docs/qa/全面检查_地图_20261115.md) |
| [qa/home_audit/](qa/home_audit/capture_home.gd) | 2026-11-11 家园走查截图：正式界面里开新档，0～3 级家、布置菜单、摆各种家具、人站在家具后面、存读档、配偶房、温室种地、牧棚和扩建、惊蛰宫三殿逐张截图；`-- mode=rooms` 每间村民室内一张（图存 `.test_runs/home_audit/`，用法见脚本开头） |
| [qa/settings_walk/](qa/settings_walk/record_settings.gd) | 2026-11-13 设置页操作录像：标题画面和游戏中各开一次，每页用真实鼠标、键盘、手柄改一两项并点“恢复默认”，屏幕上画红点标点击位置；设置存临时目录。录像命令写在脚本开头 |
| [qa/year_bot/](qa/year_bot/run_year_bot.py) | 2026-11-09 整年自动试玩检查器：无界面自动玩家从新档按三条年度路线（均衡生活、农业偏重、探索社交偏重）各玩一年，只用正常命令；输出问题清单、每季数据曲线、每日记录，见下面“整年自动试玩” |
| [qa/battle_pace/](qa/battle_pace/summary.py) | 2026-11-16 斗虫对局节奏试跑：`run_scan.sh` 把 `tools/test/battle_species_sim.gd` 分成几个进程同时跑（全量 4950 局 12 个进程约二十五分钟，也能抽样、临时改场地参数），`summary.py` 出改前改后对比表（时长的平均、中位、最短、最长和分档，星级、体型、四系、16 类的胜率，点名的虫）。结果 `reports/battle_pace_20261116/` |
| [qa/fishing_sim/](qa/fishing_sim/run_sim.py) | 2026-11-15 钓鱼难度模拟：用真引擎让五档自动玩家（新手、一般、熟练、求完美、整年试玩器）各星级各钓 N 竿，配对比 bite 3 和 bite 4 的钓上率、断线率、用时、完美率、见红、松手和被拽次数，出 Markdown 表；`python tools/qa/fishing_sim/run_sim.py --godot <Godot 控制台程序> --n 300 [--tug 键=值,…]`（约 5 分钟），结果见 [钓鱼手感方案](../docs/gameplay/钓鱼手感方案.md) 第十节 |
| [qa/play_experience/](qa/play_experience/play_first_week.gd) | 2026-11-11 玩家体验试玩：有窗口地从标题画面开新档，按真实键位玩第 1 年春天前 7 天（种田、进村买东西、钓鱼、捉虫、出货、手账、睡觉），每步截图、记字幕，可录有声视频；`mode=compare` 录约 1 分钟的界面对比片段。`make_video.py` 把录像转成带字幕条的 MP4。用法写在脚本开头 |
| [qa/ui_audit/](qa/ui_audit/ui_audit.gd) | 2026-11-15 界面全面检查：开新档把 90 多个界面（标题、建人物、顶栏快捷栏、手记各页、图鉴各类、设置各页、九家店、出货箱、对话、来信、矿洞、钓鱼、斗虫、睡觉结算……）逐个打开截图，扫看得见的文字控件（截断、出屏、被裁、字小、对比度、按钮太小、没悬停反馈、空图、漏出占位符或编号、外语未翻译）并试手柄焦点；`size=`、`lang=`、`ui_font=`、`ui_scale=`、`only=` 换分辨率、语言、字号、缩放、只跑部分界面。`text_stats.py` 数代码里写死的中文、文本表缺译和同一东西的几种叫法，`text_lint.py` 粗查标点，`pick_shots.py` 挑截图进 reports。结果见 `docs/qa/全面检查_界面_20261115.md` |
| [qa/village_life/village_life_check.gd](qa/village_life/village_life_check.gd) | 2026-11-12 村民热闹度检查（村民生活改造）：按日程数第一年各时段屋外人数、各地点人次、每人在家干站着的时间，查“6:00 从家出门、2:00 前到家、孩子 20:00 前到家”，有违反退出码 1 |
| [qa/air_walls.gd](qa/air_walls.gd) | 2026-11-15 空气墙检查：逐格比“走不过去”和“画面上有没有不透明的东西”，列出挡路、碰得到、却看不见东西的格并按来源分类（地图边界、地面、墙身、崖、手涂、能互动的、背景规则表、改写·走路，附布局格名）；运行 `Godot_console --headless --path . -s res://tools/qa/run_air_walls.gd -- [地图…] [--out=<目录>] [--all]`，测试 `clear_farm_air_walls`。出图脚本补树、放开空格也用它的遮盖算法 |
| [qa/walls_hitch/](qa/walls_hitch/forest_walk_probe.gd) | 2026-11-15 空气墙与森林卡顿：`forest_walk_probe.gd` 森林走一圈逐帧计时（要窗口）；`fit_house_cells.gd` + `apply_house_cells.py` 按图去掉房子默认挡路里透明的格；`patch_farm_walk.gd` 只改农场个别挡路格；`compare_shots.py` 改前改后对比截图。记录见 `docs/systems/越玩越慢排查.md` 第十一节、`docs/gameplay/地上的东西总表.md` 4.5 节 |
| [qa/world_audit/](qa/world_audit/world_audit.gd) | 2026-11-11 地图与世界检查（只读）：`world_audit.gd` 按挡路表查全世界能不能走通（门、出口、落脚点、围死的空地、互动点、每天随机点、钓鱼水面）和 56 人一年的日程路线、店主在不在柜台；`season_audit.gd` 查换季贴图和天气；`capture_overview.gd` 整张图截图（`blocked` 叠挡路格）；`capture_spots.gd` 进游戏站到指定位置截图（天气、季节、夜里）。`record_walk.gd` 在正式游戏里按路线走一圈录像（默认路线是改版后的农场和商店街）。用法在各文件开头，第一次的报告 `reports/world_audit_20261111/` |
| [qa/world_catalog/](qa/world_catalog/build_overview.py) | 2026-11-14 全物品总览：从物品表、地上物件表、全部地图场景（背景装饰、地面、桥、室内墙纸地板）读出所有东西，生成带小图的单文件网页 `reports/全物品总览/全物品总览.html`（能搜索、按能不能互动和工具筛选，点小图看大图；超过 16 MB 自动把大图改小）。2026-11-15 加“鱼的出没”“虫的出没”两页（每种的每一种抓法一行，按季节、天气、时段、地点、水域或捉法、星级筛），读下面核对工具写的 `qa/catch_audit/catch_table.json`。改表、换图、改地图后重跑：`uv run --offline --with pillow python tools/qa/world_catalog/build_overview.py`（鱼虫规则或地图的水、点位改过先跑核对工具）；加 `--sample 20 --seed N` 打印随机抽查行，`--dump-rows 路径` 只出数据不压图 |
| [qa/world_catalog/rules_pages.py](qa/world_catalog/rules_pages.py) | 2026-11-15 规则表统一：全物品总览里天气节日、基础数值（含钓鱼手感）、矿洞、奖励、斗虫（含习性被动）、虫子养成、汇总规则、渔具、主线与收集几页的行（2026-11-15 第二轮加后四页；表按节出行的通用写法 `section_rows`），和数据指纹（表目录 `config/rules_index.json` 里带总览页的表内容合起来的哈希）；总览脚本调用它，测试 `tests/tools/test_rules_overview.py` 用它查总览是不是最新（表改了没重跑就报）。规则表的统一读表入口在游戏里是 `runtime/rule_tables.gd`，全部表的自动检查是 `tests/clear_farm/test_clear_farm_rules_tables.gd`，“规则别写回代码”检查是 `tests/tools/test_rules_not_in_code.py`（搬走一些后 `python -X utf8 tests/tools/test_rules_not_in_code.py --write` 调低白名单）。物品表 `config/items_v2.json` 2026-11-15 起直接改（原来的 `tools/data/build_items_v2.py` 和 `items_v2_*.py` 已删），自查 `tests/tools/test_items_table.py`。 |
| [qa/catch_audit/](qa/catch_audit/run_catch_audit.gd) | 2026-11-15 鱼和虫抓不抓得到：`catch_rules.gd` 照游戏实际的读法查 60 种鱼、100 种虫（出没的图和 spot 在不在、那张图有没有这种水和捉法点位、季节天气时段凑不凑得到一起、关卡和道具），`run_catch_audit.gd` 写核对结果表（默认 `reports/catch_audit_20261115/`，`-- out=` 改）和总览用的 `catch_table.json`；`-- --check` 只检查，有抓不到的退出码 1。`godot --headless --path . -s res://tools/qa/catch_audit/run_catch_audit.gd`。测试 `clear_farm_catch_audit` 拦抓不到的和写错的地名 |
| [qa/tree_size/](qa/tree_size/capture_tree_size.gd) | 2026-11-15 树的大小对照截图（用户问树的大小是不是照星露谷）：农场房子前、农场南边开局的三棵树、蝉时雨森林左下角各拍两张——现在的大小和把长成的野树、果树放大到约 5 格高（幼苗乘同一个倍数），主角站在树旁边；只在运行时改缩放、加替身，不改游戏。要出画面：`Godot_console --path . --position -6000,-6000 --resolution 1920x1080 --script res://tools/qa/tree_size/capture_tree_size.gd [-- out=<目录> target=<世界单位> hud]`，图和对比说明在 `reports/tree_size_20261115/` |
| [art/record_insect_battle.gd](art/record_insect_battle.gd)、[art/capture_insect_rig.gd](art/capture_insect_rig.gd) | 斗虫实录逐帧截图（配合 `--fixed-fps 30`；加 `showcase` 指定虫种对局、加 `sizes` 五种体型并排与大小对局）／虫子部件骨架动作截图 |
| [art/insect_motion/preview_rig.gd](art/insect_motion/preview_rig.gd) | 手工骨架预览：整只参考、拼好的骨架、两者叠在一起，加走、威吓、飞、仰面、夹几个姿势（只显示，不推算接点） |
| [art/insect_motion/record_trial.gd](art/insect_motion/record_trial.gd) | 试画虫子的动作录像：绿锹形虫和试画的独角仙、菜粉蝶、碧伟蜓逐只演动作，最后真打十几秒（`--write-movie` 录成 AVI 再转 mp4） |
| [art/insect_motion/storyboard.gd](art/insect_motion/storyboard.gd) | 虫子动作分镜图：一只虫每个动作排一行、每行 8 帧，存到 `reports/insect_motion_20261110/`（验收虫子动作用） |
| [art/battle_icons/cut_battle_art.py](art/battle_icons/cut_battle_art.py) | 斗虫图标和 16 类特效切图（2026-11-12）：照 `art_work/battle_icons_20261111/`、`art_work/battle_class_fx_20261111/` 的 `sheets.json` 去品红底，图标按排和列的空隙切开缩进写好的尺寸，特效每条切成一横排 6 帧（同一条同一比例和锚点），查残留品红和切线，另出一张预览图 |
| [art/battle_art/check_rigs.gd](art/battle_art/check_rigs.gd) | 斗虫骨架布局检查：把 `*_rig.json` 交给游戏里的骨架组件摆一遍全部动作（配合 `art_work/battle_art_20261110/process.py`） |
| [art/record_battle_show.gd](art/record_battle_show.gd)、[art/battle_show_video.py](art/battle_show_video.py) | 2026-11-09 新斗虫画面展示录像：五种场地、逐个特效（带音效）、五场真实对局；`--write-movie <输出.avi> --fixed-fps 30 --resolution 1280x720` 录带声音的 AVI（加 `-- gallery` 只录特效一览），再用 py 脚本转 MP4 或抽帧拼总览图（要 PyAV，用 ComfyUI 自带的 Python） |
| [art/capture_larva.gd](art/capture_larva.gd) | 幼虫蠕动四格对比截图（毛虫四帧、分节波浪、蛴螬蜷动、若虫骨架） |
| [art/characters/split_tool_metal.gd](art/characters/split_tool_metal.gd)、[slice_hero_carry.gd](art/characters/slice_hero_carry.gd)、[capture_hero_actions.gd](art/characters/capture_hero_actions.gd) | 2026-11-10 主角动作：把干活图里工具的金属部分拆成单独一层并量各级颜色／切男女主角“双手举起走路”图（原图路径用参数给）／用游戏的画法渲染干活动作、举东西、各级颜色的检查截图到 `reports/hero_actions_20261110/`；做法见 [主角动作](../docs/systems/主角动作.md) |
| [art/characters/build_hero_hd.py](art/characters/build_hero_hd.py)、[measure_sheet_scale.py](art/characters/measure_sheet_scale.py)、[capture_hero_sizes.gd](art/characters/capture_hero_sizes.gd)、[capture_create_page.gd](art/characters/capture_create_page.gd) | 主角预览小人和大小统一（2026-11-22）。`build_hero_hd.py` 从走路图原图切创建页、读档页、选人物页用的高清预览图 `preview_hd.png`；`measure_sheet_scale.py` 量各动作表每个方向的缩放和脚底抬高量写进 `anchors.json`；`capture_hero_sizes.gd` 截四向站立、跑步对比图（带头顶线、脚底线）；`capture_create_page.gd` 截四种窗口大小下创建页的像素版、高清版。 |
| [qa/seats/capture_seats.gd](qa/seats/capture_seats.gd) | 2026-11-12 座位走查截图：摆椅子、沙发、卡座、床，主角依次坐、躺，每个座位一张（`.test_runs/seats/shots/`） |
| [qa/wild_stages/capture_wild_stages.gd](qa/wild_stages/capture_wild_stages.gd) | 2026-11-15 野树幼苗接入截图：正式界面开新档，野外砍出一块空地、两排各三棵长到芽、小苗、小树（春、冬各一张）；开局农场的树苗（春、冬）；岸边的浅滩点和落在桥面上的浅滩点。季节只换画面不动存档。图存 `reports/sapling_wire_20261115/`，要窗口渲染（不加 `--headless`），用法见脚本开头 |
| [data/build_seats.py](data/build_seats.py) | 2026-11-12 生成座位表 `config/seats.json`：按家具地图图量的坐点、坐点高度和前挡（`uv run --offline --with pillow python -X utf8 tools/data/build_seats.py`） |
| [data/build_reference_catalog.py](data/build_reference_catalog.py) | 从原始档案提取来源资料表，`--check` 只读复核 |
| [data/build_content_registry.py](data/build_content_registry.py) | 从来源资料生成内容身份登记，保留已登记素材路径 |
| [data/content_sources.gd](data/content_sources.gd) | 2026-11-10 物品来源图（路线图 M0-01）：从开局按商店、种地、采集、掉落、钓鱼、捉虫、旧矿、机器、合成、料理等推哪些物品拿得到，奖励和难来源单列，分全年和第一年口径；总账脚本和来源可达测试共用 |
| [data/build_content_ledger.gd](data/build_content_ledger.gd) | 2026-11-10 生成内容与依赖总账（`docs/systems/内容与解锁依赖.md` 的生成部分和 `内容与解锁依赖_物品总账.csv`）；Godot 无界面运行 `-s res://tools/data/build_content_ledger.gd`，加 `-- --check` 只检查，加 `-- --year-bot <试玩运行目录>` 更新“已验收” |
| [data/check_social_loop.gd](data/check_social_loop.gd)、[data/social_loop_audit.gd](data/social_loop_audit.gd) | 2026-11-10 56 人社交闭环检查（路线图 M1-06）：逐人对原件（生日、喜好、心愿、剧情），查 370 个心愿要交的东西和 370 段剧情的地图、条件、最早哪天能演，1601 封来信，交往求婚的东西和每天找不找得到人；Godot 无界面运行 `-s res://tools/data/check_social_loop.gd` 写报告 `reports/social_loop_m1_06/社交闭环检查.md`，加 `-- --check` 只检查（有硬问题退出码 1）；测试 `test_clear_farm_social_loop` 共用同一份检查 |
| [data/build_npc_roster.py](data/build_npc_roster.py) | 从 NPC V4.1 身份锁定资料生成 `config/npc_roster.json`（56 人、家庭、可婚、事件与心愿 ID、退役旧角色），`--check` 只读复核 |
| [data/build_npc_places.gd](data/build_npc_places.gd) | 生成 `config/npc_places.json`：56 名 NPC 的候选住处、工作地点与晴雨日程（建筑门口找可走点，全部标 candidate）；Godot 无界面运行 `-s res://tools/data/build_npc_places.gd`；2026-11-07 起游戏改用 `build_villagers.py` 生成的 `config/villagers.json`，这份候选表不再用，留作记录 |
| [data/build_npc_mail.py](data/build_npc_mail.py) | 2026-11-07 生成 `config/npc_mail.json`：照原件 V1.4 `mail_runtime_index.json` 列的两份目录收村民来信（不收会面邀约、剧情邀请），寄送条件简化成心级、季节、年份、心愿心级、关系天数等字段；`--check` 只核对是不是最新 |
| [data/build_heart_events.py](data/build_heart_events.py) | 2026-11-07 生成 `config/heart_events.json`：把 `docs/gameplay/好感剧情剧本/` 的 370 段剧本（触发、出场、台词、选项、换场）和修订稿里的事后对白、节日反应转成剧情数据；触发地点、季节天气、日期时段按关键词对到游戏，对不上的写进每段 notes；2026-11-09 起另叠加 `data/dialogue_polish/heart_events.json` 的逐句润色覆盖（严格核对原句）；2026-11-19 起另读取用户确认的整段修订与明确迁场的地点；改了剧本或覆盖稿要重跑，`--check` 只核对是不是最新 |
| [data/build_villagers.py](data/build_villagers.py) | 2026-11-07 生成 `config/villagers.json`：56 名村民的关系、地点、28 间屋子的开门时间、每天的日程规则、店铺柜台、10 场节日站位、交往和婚后去处、斗虫档位（做法见 `docs/gameplay/村民日程设计.md`）；2026-11-09 起同时导出两社联合祭典 `DIALOGUES` 的 56 人专句；地点从各图布局读并检查能走；`--check` 只核对是不是最新 |
| [data/festival_layouts/](data/festival_layouts/README.md) | 2026-11-09 节日专用地图：每场节日一个站位数据文件（每人一格、朝向、在干什么、走动的点），`render_sketches.py` 画分布图到 `docs/gameplay/map_sketches/`，`build_villagers.py` 用同一份数据生成游戏站位 |
| [data/build_festival_dialogues.py](data/build_festival_dialogues.py) | 2026-11-09 生成 `config/festival_dialogues.json`：节日原件九场的节前节后、B/C 年度、交往婚后、修复前后台词和 18 个年度小节目（一字不改），加开发定的主持句 `DEV_LINES`；要在 `build_villagers.py` 之前跑（站位脚本读小节目标题）；`--check` 只核对是不是最新。设计见 [节日逐年变化](../docs/gameplay/节日逐年变化.md) |
| [art/fishing/](art/fishing/) | 2026-11-11 钓鱼：`record_fishing.gd` 钓鱼有声录像（池塘、商店街的河、潮音海滩的海各两竿，`--write-movie` 录 AVI；加 `-- female` 录女主角、`-- short` 只钓前两竿）；`slice_fishing.gd` 切主角钓鱼动作图（`art_work/fishing_20261111/raw/` 的 fi_cast、fi_wait，照干活动作图的切法拆四层，存 `fishcast_<层>.png`、`fishwait_<层>.png`）；`rod_tips.py` 按形状量每帧竿尖写进 `anchors.json`、出切图预览；`process_fx.py` 切水花、涟漪、闪光序列帧到 `assets/minigames/fishing/fx/`（`fx.json` 记帧大小和锚点）。`make_water_masks.py`（2026-11-14）出拉鱼画面背景水的遮罩 `assets/minigames/fishing/mask/water_<地点>_mask.png`（白是水、黑是石头水草；每张图手写框、框里按颜色认，`--check <图>` 出预览，跑完 `--import`）。两个 py 用 `uv run --offline --no-project --with pillow --with numpy --with scipy python -X utf8` 跑，切完补一次导入；`slice_stash.gd`（11-12）同样切法切收鱼动作到 `stash_<层>.png`，头顶位置并进 `anchors.json` 的 `stash` |
| [art/festival_booths/cut_booths.py](art/festival_booths/cut_booths.py) | 2026-11-10 节日年度小节目展台切图接入：批次 `art_work/festival_booths_20261110/` 的原图去品红底、按连通块从左到右切 4 件（展台、三张图样卡）、核对件数，存进 `assets/minigames/festival/annual/` 并写登记 `config/festival_booths.json`；用 `uv run --offline --with pillow --with numpy --with scipy python` 跑，`--check` 只检查不写文件；存完要补一次导入。2026-11-11 已跑完 18 张 |
| [data/build_npc_dialogues.py](data/build_npc_dialogues.py) | 2026-11-09 起从开发定新版 `data/dialogue_polish/daily_dialogues.json` 生成运行时 `config/npc_dialogues.json`，原件与旧补充仅保留为依据；`--check` 只读复核。数量与改前后重复见 `reports/codex_dialogue_20261109/重复统计.md` |
| [data/audit_dialogues.py](data/audit_dialogues.py) | 统计改前/改后每人各情境数量、撞句/近似/旧模板及固定情境一天/一季重复，输出到 `reports/codex_dialogue_20261109/`；只读配置 |
| [data/gift_reaction_lines.py](data/gift_reaction_lines.py)、[data/add_gift_reaction_lines.py](data/add_gift_reaction_lines.py) | 2026-11-11 送礼反应补词（开发定·暂定）：前一个是 56 人每档 2 句的原稿（`{item}` 是礼物名），后一个把它们按 `GR01～GR10` 并进 `data/dialogue_polish/daily_dialogues.json`（可重复运行，`--check` 只核对）；之后再跑 `build_npc_dialogues.py` |
| [data/battle_translations.py](data/battle_translations.py)、[data/fill_battle_translations.py](data/fill_battle_translations.py) | 2026-11-12 斗虫文本表（`config/localization/battle.json`）的英日初译：前一个是译文（招名、虫名按简中对照，其余按文本键，另有习性被动名），后一个写回文本表（只填 en、ja、status，被动名条目没有就补上）；`--check` 看有没有没对上的条目。斗虫改了招名、虫名或被动名后先改译文再运行 |
| [data/build_codex_text.py](data/build_codex_text.py) | 2026-11-12 图鉴右页解说：把 `data/codex_text/<类>.json`（键是物品总表的出图编号）写进文本表 `config/localization/codex.json`（键 `codex.note.<出图编号>`），核对编号和类别、列出每类还没写的；`--check` 看文本表是否最新 |
| [text/capture_codex_notes.gd](text/capture_codex_notes.gd) | 2026-11-12 图鉴解说放不放得下：开新档把图鉴每一条的详情页画一遍，查解说是否超出右页和屏幕，写 `codex_overflow.json`；再给鱼、虫、矿石、料理各拍一张（第二个参数 `shots` 只拍图） |
| [data/audit_text.py](data/audit_text.py) | 2026-11-11 文本自查（只读）：扫玩家可见资料和 `ui/ runtime/ core/` 里的中文字符串，列旧名、占位与待办字样、程序变量和占位符、英文残留、半角和叠用标点、繁体日文字形、常见错别字、引号括号不成对、人名写法；`--json` 存命中清单。命中要人工判断 |
| [text/capture_text_ui.gd](text/capture_text_ui.gd) | 2026-11-11 文字放不放得下：开新档依次打开建人物、手账各页、最长对白、最长信、最长剧情句和选项、商店、信箱、风物志、惊蛰宫、节日小节目，逐屏截图并查超出屏幕、比控件宽、行数超限的文字控件，写 `overflow.json`；用法见文件头 |
| [data/audit_story_polish.py](data/audit_story_polish.py) | 核对 370 段好感剧情只有允许的文本字段改变，并复核主线覆盖与原件/邮件未改；输出剧情文本复核 JSON |
| [data/make_world_map_draft.py](data/make_world_map_draft.py) | 生成世界总图草案示意图 SVG（`python tools/data/make_world_map_draft.py docs/gameplay/world_map_draft_v2.svg`），区域、连接、河道、节日会场都在脚本开头的表里改 |
| [data/render_map_sketch.py](data/render_map_sketch.py) | 把 `docs/gameplay/map_sketches/<图>.json`（按格子坐标的布局：出入口、河、路、桥、建筑与门、区域、玩法点、节日锚点与路线、核对表）画成结构草图 SVG；同一份布局数据以后用于生成灰盒地图 |
| [build/launch-game.ps1](build/launch-game.ps1) | 根目录 `启动游戏.cmd` 的实现；必要时先导入资源 |
| [build/package_game.py](build/package_game.py) | 带 SHA256 清单的源码 ZIP；排除缓存、测试副本、构建、用户数据和本地引擎 |
| [build/package_clear_farm_art.gd](build/package_clear_farm_art.gd) | 当前农场的本地试玩 PCK，包含主体和共用界面依赖 |
| [build/smoke_clear_farm_build.gd](build/smoke_clear_farm_build.gd) | PCK 中使用独立测试存档验证开垦、种植、存读档和渲染 |
| 已删的旧美术工具（2026-11-15） | `art/prepare_clear_farm_art.gd`（10-29 旧农场原稿整理，重跑会整份重写 `standard_v1/catalog.json`）、`art/clear_farm_art_board.gd`（10-29 旧素材同尺度校对图）、`art/build_placeholder_variants.gd`（10-31 色块占位图，登记表早已全换正式图）、`art/bake_ground_v2.gd` 和 `art/screen_sample/make_screen_sample.gd`、`make_town_sample.gd`（11-04 地面贴图第二版和一屏、商店街样张，地图早已换成图块版）、`art/village_c_tilemap/build_village_c_map.gd` 和布局源 `source/`（村中心 C 转换器，村中心已是图块版，11-13 删原图后已跑不起来）：做的事已被取代、没人调用，连同只有它们用的 230 张旧图一起删了，逐个依据见 [旧美术清查](../docs/art/旧美术清查_20261114.md) 第五节；原来的做法翻 git 历史 |
| [art/characters/slice_characters.gd](art/characters/slice_characters.gd)、[art/characters/npc_redesign.py](art/characters/npc_redesign.py) | 人物原图切图。前者是 2026-11-08 全体人物的切图（直接写 `assets/characters/`）；后者是 2026-11-10 村民形象重设计新图用的（带 PIL 的 Python）：`process` 去品红底（照美术标准第 5 节，不留紫边）、切表情 2×3、走路跑步 4×4 到暂存目录 `art_work/npc_portraits_v6_20261109/sliced/` 并自动检查，只处理新增或改过的原图；`report` 写检查结果和重画清单；`review` 拼有问题原图的复核图；`compare` 拼新旧形象对比图到 `reports/npc_redesign_compare_20261110/`；`install` 换进游戏（不加 `--apply` 只预览，会写入正式资源） |
| [art/screen_sample/prepare_house.gd](art/screen_sample/prepare_house.gd) | 2026-11-04 房子原图去底裁切（`-- <原图> <输出> left\|right` 按两栋之间的空隙切一图两栋）；当初配套的一屏样张、商店街样图 11-15 已删 |
| [art/screen_sample/village_plan_sketch.ps1](art/screen_sample/village_plan_sketch.ps1) | 2026-11-04 商店街规划图（地图设计计划第二版第四节，现为第二稿 120×84 格）：PowerShell 画台地、泉川、路网、建筑与设施、出入口、隐藏地点和一屏范围，`-dst <输出.png>`；位置都写在脚本里（第一稿 80×64 格见 git 历史） |
| [art/screen_sample/prepare_props.gd](art/screen_sample/prepare_props.gd) | 2026-11-04 物件素材表切件：`-- <原图> <输出目录> <列>x<行> <名字,…> [合并距离]`，按透明间隙分件、按行列命名、裁到着色范围；白底或半透明白底自动去底去白边 |
| [art/map_format/](art/map_format/) | 图块版地图格式（地图场景脚本、试玩外壳、样例）；`check_sway.gd` 量树摇（树冠动、树干不动），`check_judder.gd` 在 `--fixed-fps 144` 下量走路抖动，默认测商店街 C 图块版 |
| [art/farm_tilemap/build_farm_map.gd](art/farm_tilemap/build_farm_map.gd)、[art/farm_tilemap/prepare_farm_art.gd](art/farm_tilemap/prepare_farm_art.gd) | 2026-11-05 新农场（村子东边，正式游戏的农场）：按脚本里的布局生成图块版场景 `farm_map.tscn`（地面、林子、池塘、房子图块、篱笆、点位、触发点、属性改写，重跑会覆盖编辑器里的改动）／把 `art_work/farm_20261105/raw/` 的品红底原图去底、按门高缩到正式尺寸；跑完再导入一次。[art/farm_tilemap/record_farm_walk.gd](art/farm_tilemap/record_farm_walk.gd)：正式游戏里从自己家逛农场一圈再走进商店街的录像（`--write-movie`，要窗口） |
| [art/farm_formal/](art/farm_formal/) | 2026-11-05 正式农场（96×80，用户定的第六版设计）：`farm_formal_layout.py` 出设计图和格子数据，`build_farm_formal_graybox.gd` 生成灰盒场景（正式地图格式，房子等先用色块），`play_farm_formal_graybox.tscn` 试玩（在 `tools/art/map_grid/play_world.tscn` 的灰盒世界里从农场出发），`capture_farm_formal_graybox.gd` 截图；测试农场 `art/farm_tilemap/` 不动 |
| [art/map_grid/](art/map_grid/) | 2026-11-06 各图每格属性图和灰盒的通用工具：`grid_layout.py`（格子种类表和画法，出每格属性图、格子数据），`maps_village.py`、`maps_batch2.py`、`maps_batch3.py`、`maps_batch4.py` 布局脚本（22 张），`build_graybox.gd` 生成灰盒场景到 `scenes/`，`play_world.tscn` 从农场出发按出口跨图试玩（用 Godot 命令打开；根目录启动文件 11-06 删了），`record_world_walk.gd` 在正式游戏里从农场绕十张图走一圈、截图或录像；2026-11-07 加 `maps_interiors.py`（28 间村民住家、店铺、学校等的色块室内布局 `layouts/room_*.json`，再用 `build_graybox.gd -- layout=…` 生成场景）；2026-11-09 加 `maps_upgrade_rooms.py`（升级与修复建筑的室内：温室、牧棚扩建前后、惊蛰宫三殿的布局和场景，三栋空屋只出布局，自己家各级格局写 `config/home_layouts.json`；只新增，不动村民室内） |
| [art/upgrade_rooms/](art/upgrade_rooms/) | 2026-11-10 升级与修复建筑室内的美术接入：`make_refs.gd` 拼出图用的参考图；`slice_upgrade_art.gd` 照 `art_work/upgrade_interiors_20261109/sheets.json` 切图（`-- placeholders` 出新墙地的色块占位）；`apply_upgrade_art.py` 一条命令切图、导入、重出布局、摆进场景并核对指纹 |
| [art/village_c_tilemap/](art/village_c_tilemap/) | 商店街 C 图块版（`village_c_map.tscn`，直接在编辑器里改）：`play_village_c_tilemap.tscn` 试玩外壳（`map_format/check_judder.gd`、`check_sway.gd` 和能互动物品试验都借它）、`capture_tilemap.gd` 检查截图、`prepare_season_art.gd` 季节图（`map_grid/prepare_room_art.gd`、`prepare_wild_trees.gd` 等继承它）；转换工具 `build_village_c_map.gd` 和布局源 `source/` 2026-11-15 已删（11-13 删了它们读的原图后已跑不起来） |
| `godot/` | 本地官方 Godot 4.6.3 Windows 引擎，忽略入库 |

## 整年自动试玩（`qa/year_bot/`）

路线图 M1 的年度验收工具：每次大改后跑一遍，看新档自然玩一年有没有卡死、死路和存档问题。

```powershell
python tools/qa/year_bot/run_year_bot.py                     # 三条路线并行各玩 112 天，报告写到 reports/year_bot_<今天>/
python tools/qa/year_bot/run_year_bot.py --days 28 --routes farming --out .test_runs/year_bot/试一季
python tools/qa/year_bot/run_year_bot.py --days 560 --save-check 7 --timeout 108000 --out reports/year_bot_<日期>_5y   # 连玩五年（到第 3 年末结局、第 4 年春三年评价，再玩两年）
python tools/qa/year_bot/run_year_bot.py --report-only .test_runs/year_bot/<运行目录>   # 只重出报告
python tools/qa/year_bot/run_year_bot.py --resume .test_runs/year_bot/<运行目录>        # 被打断后续跑：参数照原来的，各路线从最近的季末断点接着跑
```

- 文件：`year_bot.gd`（入口：开新档、按天循环、每天记状态、存档读档对照、年底汇总写 `result.json`）、`bot_player.gd`（自动玩家：寻路走路、各种活动、三条路线的日程）、`bot_checks.gd`（命令记录、问题、目标进度、存档读档对照）、`bot_session.gd`（只把存档身份固定成“路线＋种子”，同样的代码和种子每次结果一样）、`run_year_bot.py`（并行、超时连子进程结束、从日志抓脚本报错）、`make_report.py`（报告）。
- 只用玩家能做的命令：走路用村民寻路（`runtime/villager_routes.gd`）找路，过门、出口调用会话的 `travel_tile`／`travel`，按跑步速度 75 单位（config/control_feel.json 的 run_speed，2026-11-16 从 115 改）/秒过时间；锄地、浇水、对话这类动作每次另算 0.8 秒（攒够 15 秒推进一次）。不改档、不给物品、不调规则；看的都是界面也能看到的 `view()`、各 `*_status()`。钓鱼、斗虫按真实的钓鱼会话、对战场推进；节日小游戏照界面交的结果交（马戏团分数取中等）。
- 自动存档写在 `user://year_bot/<路线>_<种子>/`，入口会检查路径，不会碰玩家的 `user://clear_farm_v17/autosave.json`。季末存档（第 28、56、84、112 天）也在那里，报告里写了完整路径。
- `--save-check N` 每 N 天早上存一次档、用新会话读回、对照摘要（钱、背包、田、好感、技能、修复、关卡、信件、足迹等），默认每天。
- 输出：`问题清单.md`（七类问题＋“走不到”：哪条路线、哪一天、什么情况、怎么复现）、`季度数据.md`（每季末表格和钱、体力上限、技能、好感、解锁进度五张曲线 `图/*.svg`）、`每日记录_<路线>.csv`、`汇总.json`。原始 `result.json` 和日志留在 `.test_runs/year_bot/<时间>/`。
- 物品来源分析 `source_check.gd`（运行器出报告前自动跑，几秒）：只读配置，从商店、作物、四季采集点、清障砍树、旧矿第 1 段、钓鱼、捉虫、鸡牛羊、果树、4 心以内心愿谢礼出发，按机器、合成、料理配方反复推，给每件物品定“常规／难（宠物挖宝、5 心以上谢礼、试炼之窟）／无”。报告据此把“拿不到”分成游戏里没有来源和自动玩家没去做，另出 `物品来源.md`（根源、连带、只有难来源）和 `物品来源.json`。单独跑：`godot --headless --path . --script res://tools/qa/year_bot/source_check.gd -- --out <目录>`。
  2026-11-13 补准（开局和见面礼、工具升级、钓鱼宝箱、鱼谱奖励、试炼之窟古物、牲畜大号产物、按主料分的加工品、变异作物、节日奖品、斗虫奖品、主线遗物、成就和风物志奖励都算），推导挪到 `item_reach.gd`（测试 `clear_farm_item_sources` 共用，查物品表里每件都有来源）；加 `-- --md <文件>` 生成玩家看的来源表 `docs/gameplay/物品来源一览.md`。
- 连玩多年（`--days` 超过 112，2026-11-10）：每年最后一天睡下后记一次主线、结局、三年评价、来信、商店货品、累计命令统计；每年第 1 天中午（那天中午前就睡了顺延一天）记 56 名村民在不在图上；节日记录带第几年和本年版本（A/B/C）。报告多出 `每年检查.md`（每年一行：主线与结局、节日参加和版本、当年心愿委托、来信、商店变化、村民中午、新问题和报错、平均每天和每命令耗时、命令失败率，末尾列要点），曲线按年分隔，季度表加每年末。
- 断点续跑（2026-11-10）：每季末睡下后，各路线在 `<运行目录>/<路线>/checkpoint/day_NNNN/` 存一次断点（游戏存档 `game.json`＋自动玩家和检查器的全部记录 `state.bin`，`latest.txt` 指最新，只留两个），同时写一份阶段 `result.json`（`partial: true`）；三条路线都过了新的一年，运行器在 `<运行目录>/阶段报告/` 出一份阶段报告。运行参数记在 `run_args.json`，`--resume` 照它续跑，日志接着往下写。断点续跑和不打断直跑结果一致（3 天对照过）。长跑建议用独立进程启动（PowerShell 的 `Invoke-CimMethod Win32_Process Create`，输出重定向到日志），会话或程序重启不会把它关掉。
- 性能探针 `perf_probe.gd`（2026-11-10 越玩越慢排查用）：读一份自动试玩的存档，量会话各环节耗时和各块数据大小；`--bot-day 1` 再让自动玩家玩一天，列各类命令平均耗时并打印“状态指纹”。新旧代码同一份存档各跑一遍，指纹一致说明行为没变，耗时直接对比。用法和结论见 `docs/systems/越玩越慢排查.md`。
- 两轮对照 `compare_reports.py <旧报告目录> <新报告目录>`：按标题（去掉数字）配对两轮问题清单，列出还在、消失、新出现；每条算哪一类要人看原因后写进报告。
- 出口连通检查 `probe_doors.gd`（报告里出现“走不到”时用）：每张图块地图从各出口的门前格做连通，列出落不到主体能走区域的出口；倒木、落石、断桥三个关卡本来就挡着，其余列出来的都是门口被围死。`godot --headless --path . --script res://tools/qa/year_bot/probe_doors.gd`。
- 一条路线一年约需几十分钟到三小时（看机器负载），连玩五年按比例算；`--jobs` 控制同时跑几条。脚本出错时 Godot 不会自己退出，运行器按 `--timeout`（默认 6 小时）连子进程一起结束。
- 会做的：种田、出货、买种子和目标要的材料、砍树、下旧矿、采集、钓鱼、捉虫喂虫蜕变、说话送礼、委托板、季节大订单、四种心愿、十场节日、惊蛰宫修复、关卡、工具/背包/房子升级、做箱子存材料、风物志捐赠（山野之章给温室钥匙）、领风物志奖励。
- 局限：自动玩家按固定规则玩，不供坛、不进试炼之窟、不融合、不装修、不谈恋爱、不做料理、不养宠物、不开放卖羊，种子按价钱挑（不专门种委托要的作物）。某项没做成先看原因是规则走不通还是自动玩家没去做；报告最后的“参考”一类就是有来源但自动玩家没去拿的。“走不到”一类可能是寻路局限，需要人进游戏确认。新增玩法后在 `bot_player.gd` 的对应活动里补上，路线参数在 `PROFILES`。

常用检查见 [测试说明](../tests/README.md)。源码交付示例：

```powershell
python tools/build/package_game.py --output F:/deliveries/gg_game_cloud.zip
```

ZIP 输出必须在项目目录之外；游戏构建输出则位于忽略入库的 `build/`。源码包是资料与源码归档，不能当作可直接双击的游戏程序。

资料生成器的 `--source`／`--source-dir` 应显式指向原始资料，生成后先审查差异；来源中的原路径和行号是追溯证据，不因本轮目录整理而重写。未验证生成结果之前，不覆盖已审定配置。美术工具的使用边界见 [美术总入口](../docs/art/README.md)。

已知资料限制：`reference_catalog` 可用现有《游戏档案》通过只读 `--check`。`content_registry` 的原审核清单还包含旧《完善进度》《待确认》《整合成品方案》三份文件，目前未入库；用 `docs/design_source/` 的两份原件运行完整 `--check` 会因审核清单不一致而拒绝。搬迁前后生成器结果一致，条目和其他字段一致；不要通过删除原清单或放宽检查伪造完整复现。需补齐原始文件后再校验再生成。

### 大模型试玩（`qa/year_bot/llm_bot.gd`，2026-11-13）

自动玩家只当“手”，每天早上由大模型看一段中文状态说明、从动作清单里挑当天计划（JSON），晚上写 3～5 句试玩日记，用来发现玩家卡在哪、哪里无聊、哪里看不懂。一天最多问两次。

```
Godot --headless --path . --script res://tools/qa/year_bot/year_bot.gd -- --route balanced --days 28 --out <目录> --llm 1 --brain stub|codex|claude [--codex <codex.exe 或 claude.exe 路径>] [--model sonnet]
```

- `--brain stub`：不问模型，用现成的每日安排，接线测试用；`--brain codex`：走 `codex.exe exec --skip-git-repo-check -s read-only -o <文件> "<提示>"`（只读，一问一答）。
- 输出在 `--out` 目录：`试玩日记.md`（每天的计划、过程、日记），`llm/dayNNN_*.txt`（每次问的提示和回答原文）。
- 状态说明只写玩家在界面上能看到的（钱、背包、虫、祭坛、下一处修复和前置、委托、心愿、能去的地图、节日），不给隐藏数值和答案。节日当天不问计划，照原来的节日流程走。

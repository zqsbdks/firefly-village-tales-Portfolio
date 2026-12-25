# 生成反重力“照效果图重做一张户外地图”的任务说明。用法：
#   python -X utf8 make_map_task.py <英文id> <中文名> <起点提交> [特别说明...]
# 写到 F:/gg_agy/map_<英文id>/任务说明.md
import sys, pathlib

mid, cn, base = sys.argv[1], sys.argv[2], sys.argv[3]
extra = sys.argv[4:]
eff = pathlib.Path("F:/gg_api/验收证据/20261124_效果图重出") / cn / "效果图.png"
eff_dir = f"F:/gg_api/验收证据/20261124_效果图重出/{cn}/" if eff.exists() else f"F:/gg_api/验收证据/20261123_户外地图效果图/{cn}/"
other = " ".join(f"`F:/gg_agy/{p.name}`" for p in sorted(pathlib.Path("F:/gg_agy").glob("map_*")) if p.is_dir() and p.name != f"map_{mid}")
special = "\n".join(f"- {x}" for x in extra) if extra else "（无）"

text = f"""# 任务：照效果图重做「{cn}」（{mid}）

工作目录：`F:/gg_agy/map_{mid}/repo`（分支 `agy/map_{mid}`，从 `{base}` 切出，里面已经有通用户外脚本，`.godot` 已拷好）。只在这个目录里改。
不要动 `F:/gg_game_cloud`（主目录）、`F:/gg_game_cloud_shop_v2`，也不要动别的反重力目录：{other}。
不要合并进 main，不要 push，主管验收后合并。所有说明、提交信息、报告一律用简体中文。

## 一、用户原话

- 11-23：“村中心做完之后，你再把其他的所有地图都给重新做一下，按照这张村中心地图的思路。每个地图的主题不一样……不要套用这些模板，你得好好考虑设计。”
- 11-24（看过效果图后）：“其他地图的也可以开始做了。”

## 二、要做的

1. **照效果图重做{cn}**。
   - 效果图：`{eff_dir}效果图.png`；
   - 设计说明：`F:/gg_api/验收证据/20261123_户外地图效果图/{cn}/设计说明.md`；
   - 现在的全图：`F:/gg_api/验收证据/20261123_户外地图效果图/{cn}/改前全图.png`。
   - 房子、出口路口、主路走向、河海池塘的位置不动：村民日程、节日、钓鱼捕虫点都挂在上面。
   - 非动不可时，挂在上面的点一起挪，并在报告里写清楚。
2. **用通用做法做**：`docs/gameplay/户外改版做法.md` 第十七节（潮风坂是第一张照它做的，可以参考 `tools/art/map_grid/sea_slope_v2.*`）。如果要给通用脚本加功能，加在通用脚本里，别在这张图的脚本里另写一套；改了通用脚本，要重拍商店街和潮风坂，确认没变。
3. **素材**（先找现成的，没有的再画）：
   - 这张图的专用件：`art_work/world_maps_parts_20261124/素材清单.md` 里「{cn}」一节；节末写了“不画、用现成的”和用法，对位点在同目录 `anchors.json`。
   - 户外共用件：`art_work/world_shared_20261123/素材清单.md`。
   - 商店街素材：`assets/map_shop_street/`。
   - 还缺的，用 ChatGPT 网页按项目画风出：带 `docs/art/references/` 三张固定参考图，纯品红底，不写字，会动的部分分开出图，大小按比例尺。新图登记进规则表，报告里列出来。
4. **接进系统**：照潮风坂那样做。
   - 规则表：用到的登记，没人用的不登记。
   - 格子：树、灌木对齐格子。
   - 挪点：捕虫采集点、钓鱼点、节日站位、村民路线落在挡路格上的，挪到最近能走的格。
   - 场景：交界块、土崖结果存进场景。
   - 存档：旧存档的改动指纹按 `docs/HANDOFF.md` 处理，`PRIOR_CLEAR_FINGERPRINTS` 的常量名和字符串都要留。
   - 生成文件：重建地图资料缓存，然后重导物品资料和总览：`dump_item_facts.gd` → `run_catch_audit.gd` → `uv run --offline --with pillow python -X utf8 tools/qa/world_catalog/build_overview.py`。
   - 换行：改完跑 `python -X utf8 tools/test/find_crlf.py --fix`。
   - 规则登记脚本只删这张图自己旧版用过、别的图都没用的条目；删之前 grep `tools/art/map_grid/scenes/` 确认没人用。
   - 能砍树微调表：`config/wild_tree_positions.json` 里如果有这张图的条目（旧版能砍树的像素微调），重做后那些树不在原位了就把这一段删掉，按原格式删（坐标写一行），别整份重排。

## 三、前两张图验收时定下的规矩（必须做到）

1. **先列清单再动手**：把效果图里每样东西（地形、路、每一片林子、每件摆设）列成清单，一样样落实。做完和效果图并排，逐项打勾，写进报告。
2. **高低差**：优先用草坡加石阶表现。不要用一整排光秃秃的棕色土崖，把地切成梯田一样的平台。必须分层时，用灰色石块砌的矮石垣，或者崖面长草、上沿有灌木。
3. **树林**：
   - 成片种，树冠互相叠一半左右，疏密不一，林子边缘弯弯曲曲；
   - 一片只种一种树，不要一排排、等间距地种；
   - 同一张树图不要整齐重复，用镜像、不同形状穿插；
   - 地图四边的林子要有厚度（至少 3～4 格深），不能只有一排树干像篱笆；
   - 北边（上边）的林子尤其注意：树要往图里种，让树冠落在图内，不能只露出一排树干（前几张图都犯了，树冠被地图上边切掉）；
   - 装饰树和能砍的树不能是同一个品种。
4. **路**：
   - 宽度按用途：巷子、山路 2 格左右，主街 3～4 格；
   - 弯路要顺，不要全是直角大弯；
   - 石阶段和平段交替；
   - 石板路边缘整齐、宽度一致，不要锯齿、忽宽忽窄。
5. **摆设**：
   - 路灯沿路成对、等距，不立在草地中间；
   - 长椅成对，朝着景；
   - 空草地上的灌木、花丛成组点缀，不要零星乱撒，也不要大片空着：1080p 的任何一屏里，除了院子、菜园、路，不要有超过约 6×6 格的空草地；
   - 有人住、有人管的地方对齐、对称、按用途成组。
   - 菜园：整块深色翻土地，菜一行行种在土垄上（商店街 `garden_furrow`），篱笆用 `garden_fence_h/v/post/gate` 四角封严、朝路留门；不要在草地上摆木箱菜畦（用户 11-24 嫌风铃巷这样“做得不太行”）。
   - 池塘、水田：岸边、田埂是自然的石块、泥土、草，不要八角形或灰色石边围成的规整框。
   - 房子类的东西（凉亭、水车房、小屋）按房子的大小放，不能缩成摆件；素材太小就报主管重画。
6. **形状别方**：路、岩壁、台地边、水边都要跟着地形弯，不要横平竖直的长条和直角拐弯；岩壁、台地边要有厚度（1.5～2 格），岩块大小不一（11-24 青叶峡、落星山、九曲山道第一版都犯了）。
7. **画面**：交界处本身要画对，不拿草和叶子去遮接缝；不挡门口、路口、桥头、石阶上下口；画面里不写字。

## 四、这张图的特别说明

{special}

## 五、开工前必读

- `AGENTS.md`、`docs/HANDOFF.md`；
- `docs/art/README.md`、`docs/art/GAME_ART_STANDARD.md`，并实际看 `docs/art/references/` 三张参考图；
- `docs/art/比例尺.md`；
- `docs/gameplay/世界地图规划.md` 里{cn}那几行；
- `docs/gameplay/户外改版做法.md` 第十二～十七节；
- 住户的人设：`docs/design_source/npc_v4_1/人设修订_V4.2.md`，有住户的图才需要看。

## 六、验收和交付

- **拍图**：用 `tools/art/map_grid/outdoor_v2_shots.gd` 拍，存到 `F:/gg_api/验收证据/20261124_{cn}/`。
  - 做一张“效果图与实景”并排的对比图。
  - 自己逐屏近看：接缝、重叠、压门、浮空、大小不一，有问题改完再交。
- **测试**：跑的时候不要改文件，前台跑，等命令结束再继续。必须用 `run_windows_tests.py` 跑，不要绕开它直接开 Godot；报错先查原因（比如缺 `.uid` 就补交）。
  - 命令：`python tools/test/run_windows_tests.py --godot F:/gg_game_cloud/tools/godot/Godot_v4.6.3-stable_win64_console.exe --jobs 4 --suite <组>`
  - 至少跑：clear_farm_tile_maps、clear_farm_tile_map_facts_cache、clear_farm_decor_rules、clear_farm_decor、clear_farm_air_walls、clear_farm_world_routes、clear_farm_villager_traffic、clear_farm_villagers、clear_farm_festival、clear_farm_capture_maps、clear_farm_seat_objects、clear_farm_outdoor_view、clear_farm_art。
  - 另外跑 `python -m unittest discover -s tests/tools`，再跑 `tools/qa/map_overlap_check.gd`。
- **提交**：每做完一步就提交一次，提交信息用中文、带路径。
- **报告**：写在 `F:/gg_agy/map_{mid}/报告.md`，内容包括：
  - 效果图清单逐项打勾；
  - 截图的完整路径；
  - 新画了哪些图；
  - 挪了哪些点；
  - 测试结果；
  - 要主管定的事。
  全部做完、测试全过，再写“完成”。
"""
out = pathlib.Path(f"F:/gg_agy/map_{mid}/任务说明.md")
out.write_text(text, encoding="utf-8", newline="\n")
print("写好", out)

# 名称登记与像素块美术替换

本文说明素材身份与替换接口；文中的版本、条目数量和玩法状态保留为相应接入阶段的记录，当前完成度见 [项目进度](../PROGRESS.md)。正式图片的画风、尺寸与验收以 [美术标准](GAME_ART_STANDARD.md) 为准；资料导航见 [美术总入口](README.md)。

## 原始来源注册表（保留来源数量，不是现行玩法目录）

`config/content_registry.json` 是**显示内容注册表，不是玩法或平衡配置**。原始来源登记有 446 个带来源的实体/物品条目：原档案总表的 360 个物品，加 63 个虫子条目、4 个果树实体、3 个动物及16个采集物件。它们不等于446种已能游玩的内容。

- 作物34种、果树4种、鱼32条、虫子63条，名字与 `reference_catalog.json` 一一对应。不改名、不用翻译后的猜测名代替原名；例如源表的“小龙虾”仍在鱼类表，原表的幼虫/成虫名字分别保留。
- 樱桃树、桃树、苹果树、柿子树，与樱桃、桃子、苹果、柿子及树苗是不同实体。不能用果实名称替代树种。
- 原文仅明确写通用物件“树”，没有完整野生树种表。登记为 `wild_tree` 的通用物件，不声称是已知物种；不因为“松果”“橡子”“深杉森林”而补造松树、橡树、杉树。
- 没有独立花种表。`flower` 是浏览标签：指向现有作物“向日葵”和野生物产“蒲公英”，**不复制新物种**。这只是展示分类，不新增花卉玩法；“狐铃草”保留野生物产身份，花的属性未知。“兰花螳螂”“蔷薇墙纸”不拆出兰花或蔷薇物种。
- 同名“石头”分别有 `material` 背包材料和 `world_object` 可采集物件；按类别或ID查找，不假定名字全局唯一。
- 每个条目保留原名、引用ID（如已有）、相对来源文件、行号、原始表格行/文本、原始字段和来源数值。源价格与季节不会写入游戏经济；不同商店/季节的报价作为多个来源记录，不能变成重复物品。

## 稳定身份与边界

`id` 为 `content:<category>:<canonical-name-hash>`，`asset_key` 为其斜线形式。生成不依赖行号、表格排序或美术文件名；这是新主体的稳定登记ID，**不是找回的旧工程内部ID**。美术替换时两者都不要改。

原名同时保存在 `name` / `original_name`。改美术不需要改名。未来若需要本地化/展示别名，应增加独立展示字段，而不是改掉原名或重新生成身份。

`runtime_bindings` 是显式适配关系，命名空间为 `item / crop / tree / fish / insect / animal`。历史 `runtime_bindings` 子集只映射当时主体 ID；现行玩法目录由 `runtime/item_catalog.gd` 读 `config/items_v2.json`；`runtime_bound` 只代表已适配，**不绕过季节、购买、故事锁，也不保证已在地图摆放**。例如羊依然遵守现有解锁限制。`list_entries(..., playable_only=true)` 使用这个“已适配”定义，不能拿注册表数量当玩法完成度。

v6新增绑定只复用既有条目：`mutant_turnip / mutant_potato` → `crop_variant` 的“变异萝卜/变异土豆”；`fertilizer_normal / fertilizer_advanced / fertilizer_harvest / fertilizer_strange` →“普通/高级/丰收/奇异肥料”。仍然是446条，不复制变异作物或肥料实体。四种肥料都是可识别的运行时物品，但当时**只有普通肥料有30G商店入口**，其他三种当时无材料齐备的获得路径；这不是现行获得清单，现行来源看 `item_catalog.gd` 与物品总表；登记绑定不解锁它们。

来源中的变异萝卜105G、变异土豆240G是原文价格记录，不可直接当作所有品质、所有售卖渠道的运算基数。v6玩法适配器按紫色品质和即时出售折半计算最终105/240G；注册表不重算、覆盖或再次乘倍。肥料的商店售价与原文总表出售价格也保留在各自来源记录里，不混用。

原主体测试物品 `leaf_feed / meal / water` 没有可靠的一一对应原档案物品名，保留在遗漏说明中，调用方使用现有名称/通用块回退，不强行映射成虫果冻或正式料理。旧界面“鱼竿”的 `rod` 明确指向来源原名“钓竿”。

## 换美术只改路径

1. 把自己的图片放入工程，例如 `assets/content/turnip/harvest.png`，让Godot完成导入。
2. 按条目的稳定 `id` 或 `asset_key` 找到条目。把 `asset_path` 从空字符串改为 `res://assets/content/turnip/default.png`。
3. 如分阶段绘制，在 `placeholder.stages` 对应阶段的 `asset_path` 填图片路径；留空时使用条目级路径。
4. 保持 `id / asset_key / runtime_bindings / source_records` 不变。不需要改种植、掉落、价格、存档或活动规则。
5. 运行注册表测试和全套测试，检查实际图形界面。

仅接受项目内 `res://` 的 PNG/WebP/JPG/JPEG/SVG/AVIF图片路径；不接受网络URL、`user://`、绝对路径、路径穿越或脚本。路径为空、资源尚未导入或不存在时继续画像素块，不导致物品消失。阶段路径优先；阶段路径存在但图片缺失时回退到该阶段像素块。删除美术路径可立即恢复像素占位。

生成器重跑会保留当前条目和阶段的 `asset_path`；不要把美术路径改动写进原始设计文档。

## 渲染接口

```gdscript
const ContentRegistry = preload("res://runtime/content_registry.gd")
var registry = ContentRegistry.new()
var result = registry.load_default() # {ok, errors, count}; 失败时不替换已有效的内存登记表
var row = registry.for_runtime("crop", "turnip")
var visual = registry.visual_for(row.id, "harvest")
# 或 registry.visual_for_runtime("crop", "turnip", "harvest")
```

- `entry(id)` / `get_entry(id)`、`find_by_name(name, category="")`、`list_entries(category="", tag="", playable_only=false)` 返回防御性深拷贝。
- `visual_for` 返回 `{found, id, name, category, asset_key, asset_path, texture, use_placeholder, placeholder, stage, stage_record, requested_stage, stage_fallback}`。
- 真图片是 `Texture2D`；为空时使用 `placeholder.blocks`。矩形格式 `{rect:[x,y,w,h], color:"#rrggbb"}`，`canvas_size` / `pixel_size` 均为16×16逻辑像素，`anchor` 为 `bottom_center`。调用方按画面大小缩放；不是地图大图。
- `visual_for` 已选择当前阶段的块，不需要界面自行猜测阶段。色彩是按稳定ID生成的临时识别色，不是最终美术承诺。
- 未登记ID返回安全通用块和 `found=false`，不会暗示一个编造的物种。未支持阶段回到默认阶段，并显式标记 `stage_fallback=true`。

### 阶段是显示数据，不是成长参数

| 类别 | 显式显示阶段 |
|---|---|
| 作物 | `default / empty / seed / seedling / half_mature / harvest / withered` |
| 果树 | `default / seedling / mature / fruiting` |
| 动物 | `default / ready` |
| 其他 | `default` |

作物 `empty` 不画块；种子、幼苗、半成熟、收获、枯萎的轮廓各不相同。树结果和动物可收集产物有额外方块标记。显示别名是显式映射：作物 `growing→half_mature`、`harvestable→harvest`；树 `sapling/growing→seedling`。

原档案的作物流程写的是“种子、幼苗、两段生长、成熟”（5阶段），当前主体要求4阶段。注册表把两者分开记录，**不从成熟总天数猜分段时长**。所有占位阶段 `duration_days=null`，null表示未知，不是0天；果树源阶段数也保持null。真正成长由现有领域配置决定，换图片不会改规则。

## 按用途登记素材版本

上面的 `asset_path` 每个对象每个阶段只能放一张图。需要区分地图、背包、图鉴、养成、斗虫，或区分季节、方向、动画时，改用 `config/art_variants.json`（规格见 [美术标准 §21](GAME_ART_STANDARD.md#21-入库与登记)）。该文件由人工维护，不受内容登记表生成器影响，也不计入存档指纹。

```gdscript
const ArtVariants = preload("res://runtime/art_variants.gd")
const ContentSprite = preload("res://ui/components/content_sprite.gd")
var art = ArtVariants.new()
art.load_default() # 先加载内容登记表，再加载版本表；失败时保留上一份有效数据
var v = art.visual("content:crop:74f762873688a6ee86df", {"usage": "map", "stage": "harvest", "season": "winter"})
# 在 _draw 中：先画程序阴影，再画图（动画按时间取帧）
ContentSprite.draw_ground_shadow(self, feet, v)
ContentSprite.draw_variant(self, feet, v, elapsed_seconds)
```

- `visual` 在 `visual_for` 的返回值上增加：`usage / requested_usage / usage_fallback / variant / relaxed / rejected / canvas_px / anchor_px / display_size / frame_count`。没有可用版本时 `variant` 为空、`use_placeholder=true`，`draw_variant` 自动改画像素色块。
- `relaxed` 列出为找到图片而放宽的维度（`stage / season / direction / action`）；`rejected` 列出因缺图或实际尺寸不符而跳过的版本。
- `map_traits(id)` 返回 `interactive / blocking / occluding / movable`；`frame_rect(visual, 秒)` 返回当前帧在帧条中的范围；`ContentSprite.icon_texture` 对动画只取第一帧。
- 地图与物品已接入正式资源（2026-11-05 `8282da1c3`、2026-11-09 `280d25329`；`test_art_variants.gd`、`test_clear_farm_art.gd`、`test_clear_farm_tile_maps.gd` 覆盖）。现行地图用 `TileMaps`，物品用 `ItemCatalog`，获得展示按各自接口取图；旧 `standard_v1` 农场已退出主体，不再执行旧 §12.7 的整批接图待办。

`tests/core/test_art_variants.gd` 覆盖空表回退、精确匹配、阶段别名、季节与方向不串用、动画帧序与循环、用途回退、地图属性、景物编号、尺寸不符拒用、各类非法登记和重载失败保留旧数据。

## 重新提取与验证

```bash
python3 tools/data/build_content_registry.py --source-dir /path/to/farm_game/docs
python3 tools/data/build_content_registry.py --source-dir /path/to/farm_game/docs --check
# 项目完整无头验证（隔离 HOME / XDG）
bash tools/test/run-tests.sh
```

提取工具只读本机已有设计文件；核对主档案SHA256与资料表一致，再对每条来源行、每种源表名字、ID/asset_key唯一性、汇总数量和运行时绑定做验证。未接入源数值不会自动变成玩法。

`tests/core/test_content_registry.gd` 覆盖源名字/原文一致、登记与可玩子集区别、花与作物去重、树果区别、不补造野树、阶段轮廓、未知阶段/未知ID、缺图回退、路径限制、重复ID/asset_key、悬空绑定、源阶段未知值与防御性拷贝。图形界面整合和真实美术导入仍需单独的视觉验收。

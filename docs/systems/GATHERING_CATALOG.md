# 采集／工具目录：来源准备与纯交互契约

**旧来源适配契约，仅用于追溯与兼容测试，不是现行玩法总表。** 现行新物品接入已完成（2026-11-09，`280d25329`）；目录与来源闭环见 [内容接入对照表](内容接入对照表.md)、[内容与解锁依赖](内容与解锁依赖.md) 及 `runtime/item_catalog.gd`。本页的旧物种数、旧地图门槛、旧工具等级、旧个体值/性格和 v7/v8 接入建议均不应直接派工；现行设定先查 [最新决定](../最新设定对照表.md)。接口用例仍有价值，不能因不是现行玩法表而删除。

> 系统说明：本文保留模块接口与来源约定，其中版本号、接入范围和“当前”状态是原记录时的情况。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

> 2026-10-27 23:21 UTC。仅新增 `runtime/gathering_catalog.gd`、`tests/core/test_gathering_catalog.gd` 与本文。**没有接入游戏采集、发放工具／材料、生成资源点或改动存档。** 当前 v8 会话／配置由集成负责人负责，本目录不依赖其正在变动的实现细节。

> 后续 v10 通过独立宿主适配层接入16个持久杂草点与纤维/普通肥料链，合同见 [GATHERING_SESSION.md](../history/GATHERING_SESSION.md)。本目录的纯准备性质和全部未决来源边界不变；不把其他15行物件一并开放。

## 1. 已准备的内容，不等于已开放的玩法

- §6 的 **16 行物件**均保留中文原名、原行、耐久、最低工具级别及掉落区间。旁支矿石、树桩、果树、焦木只作来源清单；**普通树、石头、杂草**三种可调用纯条件评估。
- **6 类工具、7 级顺序**照录 §11：普通→铜→锡→铁→银→金→铂。编号 `0…6` 与 `tree/rock/weeds` 是本目录适配器键，不声称找回旧程序内部 ID。
- 每条内容复用 `config/content_registry.json` 的稳定 `content_id`、`asset_key` 和像素块 `placeholder`，不另建一套美术 ID。名称允许后续展示更改时，仍应保留原身份。
- 来源数值全部为 `source_provisional_unbalanced`。已知区间不转换成均匀分布；未知值用 `null`，不是零、无限制或自动满足。
- 所有评估的 `eligible_to_execute` 恒为 `false`；不返回可交给 ledger 的 `cost/reward/candidate`，不采样 RNG，不改状态，不授予资源、工具、解锁或工具等级。

## 2. 来源与校验

权威原件：`/workspace/shared/game_design_source_20261027/originals/farm_game/docs/游戏档案.md`。

- SHA-256：`1d439ce10a53ffdf10470a42d25485090237016002374035c9418f362b3aee61`。
- 33 条精确行：5（未平衡声明）、39（工具体力）、190–205（全部16行物件）、542（工具和顺序／心愿折扣）、546–554（七级表及力量增量）、684/685/687（翻石、摇树、割草虫事件）、1172/1178（工具／材料清单）。
- 16 物件原行用 LF 连接、末尾无换行的独立摘要存于 `OBJECT_ROWS_SHA256`；不是只信 registry 自报的整文件 hash。
- `prepare_configuration` 对相关 registry 项验证原名／类别／身份、双向 runtime binding、精确原行／清单与来源 hash。实际规则从固定原行解析，不从可篡改的展示说明推导。
- `validate_source_document(text)` 用实际原件文本验证完整 hash 和33行。运行时不读取绝对原件路径；发行工程不需要带该路径。
- `validate_configuration(value, registry)` 完整重建并比较，拒绝擅改掉落、位置、生成、费用和可执行字段。

这只是相关来源／身份切片的严格校验，**不替代整个 ContentRegistry 的通用验证器**。

## 3. 三种最小资源合同

| 适配器键 | 原名 | 工具／最低级 | 耐久 | 来源掉落区间 | 行 |
|---|---|---|---:|---|---:|
| `tree` | 树 | 斧头／普通 | 8 | 木材4–7，纤维0–2 | 190 |
| `rock` | 石头 | 镐子／普通 | 3 | 石头1–3，化石0–1 | 191 |
| `weeds` | 杂草 | 任意／普通 | 1 | 纤维0–1 | 194 |

斧头、镐子每次2体力、每升一级力量+1；**普通工具基础伤害没有从现有来源恢复**。高级力量增量可显示，最终 `damage` 仍为 `null`，不偷偷采用 `1+level`。

“任意”保留原词。当前评估只接受六种已登记工具及其真实拥有事实；使用何种工具就展示该工具的来源体力成本（锄／斧／镐／竿2，壶／网1）。**这不是确认空手、剪刀、任意背包物品都能破坏杂草**：空手资格／其他物件伤害仍未决，不创造空手零体力路径。

“化石”“宝石”“矿物”是未解析的掉落类别，`content_id=null`、`pool_members=null`。不得用琥珀、古鱼骨或某块宝石代替，也不能悄悄删除化石后宣称完整石头掉落。

所有物件的 `source_locations/runtime_point_bindings/spawn_counts/respawn_policy/drop_distribution/drop_quality_policy` 仍为 `null`。§6 的野生物产季节刷新不是树、石头、杂草每天重生的依据。本目录没有把别处天气生成描述套到普通资源点上。

## 4. 稳定身份与真实经济缺口

审阅时实际 registry／`EconomyRules.CURRENT_BINDINGS` 关系：

| 对象／物品 | 已有稳定 content ID | 活跃 item ID |
|---|---|---|
| 树（世界物件） | `content:wild_tree:5a632ca8161e325cccef` | 无 |
| 石头（世界物件） | `content:world_object:d5f50327361b7a770fa7` | 无 |
| 杂草（世界物件） | `content:world_object:3e2e5e9d10947dcf35f5` | 无 |
| 斧头 | `content:tool:afa9e167db1c86b721a5` | 无 |
| 镐子 | `content:tool:437eff3081e469527545` | 无 |
| 木材 | `content:material:e40b7e435fdde0d549ae` | `wood` |
| 石头（掉落材料） | `content:material:a794be2dd5c509e1d876` | 无 |
| 纤维 | `content:material:5362905226149b37940f` | 无 |

`asset_key` 直接把上述 `:` 换成 `/`，例如 `content/tool/afa9e167db1c86b721a5`。对象“石头”与背包材料“石头”必须分开；`tree` 资源键也不是已有果树物种 `cherry/peach/apple/persimmon`。

目录从输入 registry 读取既有 item binding，保留 `wood/hoe/watering_can/net/rod`，**不自动添加** `axe/pickaxe/stone/fiber`。后续集成可审核并新增正式绑定，再重建目录；不能把 `existing_item_ids` 当作本目录授予物品的清单。

普通斧镐取得方式未在本任务恢复；不虚构商店价格、开局礼包或免费合成。工具升级表的普通行 `—` 保留为 `upgrade_money=null`，并不是“可免费买普通工具”。

## 5. API 与含义

```gdscript
const GatheringCatalog = preload("res://runtime/gathering_catalog.gd")
var catalog = GatheringCatalog.new()
var loaded = catalog.load_default() # 或 configure(registry_dictionary)
if loaded.ok:
    var result = catalog.assess_interaction("tree",
        {"kind":"axe", "level":0, "owned":true},
        {"in_range":true, "activity_free":true,
         "remaining_durability":8, "stamina":100})
    # result.ok: 参数合法。不是动作完成。
    # result.known_constraints_match: 来源已知条件与所给事实未冲突。
    # result.eligible_to_execute: 仍恒 false。
    # result.unresolved: 最终伤害、掉落规则、点位与宿主事务等缺口。
```

这些布尔值应由未来可信 host 从实际装备、位置、资源域和活动状态投影；**UI 不得直接提交它们作为授权**。本 API 无法证明客户端输入为真，也不承诺给定 `remaining_durability` 来自合法存档。

- 装备恰好三个字段，host facts 恰好四个字段；未知字段拒绝。伪造 `damage/drop_result/cost/grant_automatically` 不会生效。
- 等级接受有限、整值的0–6（允许 JSON 还原的整值浮点数）；拒绝 bool、负值、非整值、NaN、Inf、陌生工具和未知资源。
- 耐久须0至该类型来源上限；0是耗尽阻塞。体力须非负有限整数。体力、范围、活动、拥有、工具种类逐项给出 blocker。
- `configure` 成功时复制数据；失败时保留旧目录。`snapshot/resource/tool/interaction_contract/source_evidence` 及评估的嵌套结果均与内部／输入隔离。
- `resource` 和 `tool` 的未知查询返回空字典；普通交互以外的13条只读行返回 `interaction_outside_prepared_scope`。

## 6. 现有模块 crosswalk 与接入要求

| 实际模块／函数 | 可复用部分 | 不能直接复用／缺口 |
|---|---|---|
| `core/orchard_domain.gd::plan_chop` | 工具类型／等级／可信伤害校验，candidate耐久，木材和2体力同计划 | 仅果树、单木材奖励；已有均匀取样是工程策略，不是§6概率证据。不能把普通树多物品、石头、杂草塞成果树 |
| `OrchardDomain::plan_gather/plan_day` | 采集点去重、纯计划／已采记账模式 | 这是配置野生物产的每日去重，不授权普通树石草每天重置；当前会话种植／摇果树也不等于普通采集 |
| `core/production_domain.gd::configure/plan` | 工具0级起、逐级费用数组、operation幂等、bundle／候选合并 | `upgrade_tool` 只检查已配置工具与顶级；未包含老铁心愿折扣、金级4星心愿／铂级到达60层条件。不能把目录直接转费用数组而漏门槛；当前 `GameConfig.production()` 的工具表为空 |
| `core/life_systems.gd::record/preview_next_day/claim_quest`（2026-11-12 已删，要看翻提交记录） | 历史计数／一天结算／一次领奖的测试思路 | 绑定旧 `GameState`，直接改 coins/inventory，QUESTS 为原型。不得实例化为当前采集经济、主线或风物志的第二套权威 |
| `core/capture_sources.gd` 与 `runtime/insect_ecology_catalog.gd` | 割草15%虫逃出规则、捕捉事件与时效可另接 | 虫逃出不是普通资源掉落；翻石块（1体力、50%）不是镐子采矿，摇树（2体力、35%/夏晚60%）不是斧头砍树。本目录不创建虫／石头副奖励 |
| `runtime/game_session.gd`／`session_ledger.gd` | 同父事务、顺序收据、背包容量、候选域一起发布；可信范围与活动校验 | 尚无普通资源点域和真实命中命令；目录不修改 host。需把体力、点耐久、耗尽、掉落、观察事件与receipt原子合并 |
| `core/world_clock.gd` | 实际体力消耗与疲劳、日历 | 不能只改ledger体力而漏钟域；刷新未定，睡觉不自动重置资源 |
| `runtime/economy_rules.gd`／`game_economy.gd` | 已登记物品及展示与真实经济分离 | 表中名称或 content identity 不等于实际可拥有、可购买或可掉落 |

工具来源明确的升级价格：2000/3500/5000/8000/12000/20000G，各等级对应矿石×5。所有价格均未平衡。金级需老铁4星心愿；铂级需“到过”试炼60层，不等于必须战胜60层。老铁心愿后八折是原文已知信息，保存在542行来源；本目录没有给该心愿发明事件ID，也没有计算可执行折扣报价。

未来正常玩家路径需要：

1. 审核正式物品绑定、普通斧镐获取政策，以及带版本标识的基础伤害／掉落分布。来源没有的参数必须明确标为工程暂定。
2. 资源点持久域：唯一点ID、类型、地图／位置、剩余耐久／耗尽、生成策略版本、固定掉落结果或随机种子、父收据。未知刷新不擅自每日复活；固定树洞老树等特殊点另行禁止砍伐。
3. host验证真实装备／等级／伤害、位置距离、活动占用与体力。不要从意图参数接收伤害、奖励或“in_range=true”。
4. 终击满包／支付／存档失败时所有副作用一起回滚；同点同状态重试不重掷，成功后不能重复领奖。采集事件可用于后续真实进度，不反向从日记伪造采集。
5. 把未解析化石、虫副事件、天气焦木和未定刷新作为清楚的子集边界；不能只实现木石纤维就称§6完整实现。

## 7. 验证与完成边界

`tests/core/test_gathering_catalog.gd` **955 checks / 0 failures**（Godot 4.6.3）。另有 `orchard_domain` 236、`production_domain` 599、`capture_sources` 1251 checks，均0失败。覆盖：

- 实际原件整文件SHA-256、33条精确行、全部16物件逐字段／7等级／6工具。
- 现有 content、asset、item 身份，世界石头与材料石头不混用，化石／宝石／矿物池不假绑定。
- 3资源×6工具×7等级矩阵，错误工具／缺拥有／体力不足／远距／忙碌／耗尽；全部输出不可执行。
- 字典／数组／数字／字符串／bool／NaN／Inf／对象向量／循环容器的非法边界；额外授权、damage和奖励字段拒绝。
- 重复查询确定；返回值、参数和加载后来源无别名；失败重新配置原子不改旧数据；篡改来源行／hash／绑定／费用／生成状态拒绝。

测试使用隔离 HOME **及全部 XDG 目录**。仅设置 HOME 的首次语法检查曾因继承 XDG 指向不可写的默认用户目录而导致 Godot 初始化失败；已改为项目测试规范的完整临时 XDG 隔离，未请求权限或绕过拒绝，后续解析与测试成功。

原件校验的可移植模式：若默认原件路径不在发行环境，仍跑嵌入行摘要与逐字段测试，明确输出“外部原件未核对”；可设 `GATHERING_SOURCE_DOCUMENT` 指定可读原件，显式指定后找不到即失败。当前云环境确已核对实际原件，不是跳过。

**本批仅完成来源目录／纯接口准备。没有图形交互验收、正式采集掉落、资源耗尽存读档或山门材料玩家获取闭环。** 并发集成阶段不宣称整个工程全套通过；完整 `tools/test/run-tests.sh` 待集成负责人冻结全部文件后运行。

额外回归发现：当前 `tests/core/test_content_registry.gd:73` 仍访问旧 `Config.commerce().shops.village.offers`，v8已无 `village` 键，产生脚本错误并未自然退出；已停止该挂起检查、通知集成负责人。没有修改这份非本任务所有的测试，也不把它计作通过。最终目标测试另用超时保护复跑；本任务三个交付文件已做前后SHA-256一致检查。

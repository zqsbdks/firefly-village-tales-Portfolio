# 34 种作物：来源适配准备层

**旧来源适配契约，仅用于追溯与兼容测试，不是现行玩法总表。** 现行新物品接入已完成（2026-11-09，`280d25329`）；目录与来源闭环见 [内容接入对照表](内容接入对照表.md)、[内容与解锁依赖](内容与解锁依赖.md) 及 `runtime/item_catalog.gd`。本页的旧物种数、旧地图门槛、旧工具等级、旧个体值/性格和 v7/v8 接入建议均不应直接派工；现行设定先查 [最新决定](../最新设定对照表.md)。接口用例仍有价值，不能因不是现行玩法表而删除。

> 系统说明：本文保留模块接口与来源约定，其中版本号、接入范围和“当前”状态是原记录时的情况。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

## 状态与边界

`runtime/seasonal_crop_catalog.gd` 将已核对的资料表转换为**准备好的配置**，不是一键解锁或世界生成器。它不改动 `GameConfig`、`GameSession`、存档、商店、图鉴或展示注册表；没有新美术，也没有鱼、树的猜测映射。

包含 34 个可交给 `FarmingDomain.configure()` 的作物定义、34 个种子、34 个正常产物、11 个资料明确命名的变异产物，以及对现有展示注册表的显式内容 ID 对照。未接入主体的 ID 不因此被宣称已可玩。

权威来源为 `farm_game/docs/游戏档案.md`，SHA-256：

`1d439ce10a53ffdf10470a42d25485090237016002374035c9418f362b3aee61`

运行时读取项目内 `config/reference_catalog.json` 和 `config/content_registry.json`，不依赖外部资料文件。适配器固定当前来源版本；换版本时应重新核对，而不是默默接受别的资料。

## API

```gdscript
const SeasonalCrops = preload("res://runtime/seasonal_crop_catalog.gd")
var prepared = SeasonalCrops.load_default()
if not prepared.ok:
    # 拒绝整个准备结果，不使用半份配置。
    return prepared
var config = prepared.configuration
# config.crops 可提供给 FarmingDomain；此处不自动安装。
```

- `prepare_configuration(reference, registry)`：纯函数；返回 `{ok, errors, configuration}`，失败时不返回半份 configuration。输入不会被改动，返回值彼此独立。
- `validate_sources(reference, registry)`：核对来源版本、记录形状、原始行、数值、重复、34 种完整性、内容身份、销售价格证据以及现有萝卜/土豆绑定。
- `validate_configuration(config, reference, registry)`：重新生成规范结果并精确比较；删掉门槛、改价格或时间等都会失败。
- `allocate_stage_days(total_days)`：确定性的三个正整数区间；不足三天或超过上限时返回空数组。
- `planting_eligibility(config, crop_id, season, verified_greenhouse=false)`：**仅**回答种植季节是否适合。温室参数只能由可信宿主根据已修复的实际地点提供；不能接受玩家声称的 `true`，也不表示种子已购得或商店已解锁。
- `canonical_id(category, original_name)`：与展示注册表相同的稳定内容 ID 计算；不是恢复出的旧工程内部 ID。

### configuration 的主要字段

| 字段 | 用途 |
|---|---|
| `crops` | 农业核心兼容：`seed_item/product/mutant/seasons/stage_days/regrow_days/yield` |
| `items` | 精确中文名称及 `content_id`；不是背包实例、奖励或物价表 |
| `bindings.crop / bindings.item` | 准备好的运行时 ID → 已有规范内容 ID；不写回展示注册表 |
| `metadata` | 每种作物的原始行、来源引用、成熟/再生/价格及未知字段 |
| `source_offers` | 42 条独立证据：35 条杂货店行、7 条早市行；不合并不同来源的售价或门槛 |
| `gates` | 冬季种子、温室、早市的明确宿主条件；全部禁止自动授予 |
| `policies` | 四阶段覆盖、细分时间/基础产量（开发定（用户 2026-11-09 授权））、变异、价格与美术边界 |

来源表格行在 `metadata.source` / `source_offers[].source` 原样保留。补充段落条件使用带文件、行号、SHA-256 的 `note`，并明确标记为摘要而不是伪造的原文。种子出售价格保留其独立物品总表来源（`seed_sale_sources`）。

## 四阶段与数值不确定性

最新用户决定为**种子 → 幼苗 → 半成熟 → 可收获**。旧资料的五阶段描述不再作为运行时阶段数。

资料只确认成熟总天数，没有确认每阶段天数。本准备层按总天数三等分（开发定（用户 2026-11-09 授权）），余数从最后一个区间向前分配：

- 4 天 → `[1, 1, 2]`；6 天 → `[2, 2, 2]`，保持原先萝卜、土豆配置。
- 5 天 → `[1, 2, 2]`；8 天 → `[2, 3, 3]`。
- 所有区间严格为正，合计严格等于资料成熟天数；`stage_intervals_provisional=true`、`stage_durations_source=null` 等历史元数据保留兼容，当前定稿状态以上述授权为准，不冒充原件值。

再次收获的间隔严格使用表格：例如草莓 4 天、茄子 5 天、苦瓜 3 天。表格“—”在元数据中仍是 `null + source_dash`，提供给农业核心时才转换为不再生的 `regrow_days=0`。

资料明确默认有 20% 多收一个、变异只收一个，但没有逐作物基础产量列。因此核心的基础 `yield=1` 为开发定（用户 2026-11-09 授权），`source_yield=null`。不伪称蔓越莓等具有资料未确认的多产数量。

## 变异：11 个已知，23 个未确认

资料第 108–118 行明确给出前 11 种作物的变异名与价格。第 119–141 行其余 23 种的变异栏是“—”。总述“每种作物都有”与这部分明细存在歧义；历史《完善进度》第 83 行只列出 11 种变异。

本层不发明“变异苦瓜”等不存在于规范内容注册表的产物：

- 已知 11 种绑定 `mutant_<crop_id>`，使用明确的 `crop_variant` 内容实体。
- 其余核心 `mutant=""`，元数据的变异名、价格、内容 ID 均为 `null`，状态 `source_dash_unresolved`。
- 这表示“没有足够资料启用”，**不表示确认永远不能变异**。
- 奇异肥料把变异率提高到 10%，不是种某种幻想作物的必要条件。合成的纤维×5、石英×1、蘑菇×1 → 5 个要求保留；不增设商店售卖或免费发放。

## 商店、季节与解锁不可混淆

作物生长季节和种子出售季节分开保留，例如：

- 白萝卜可在秋、冬生长，但杂货店只在秋季出售。
- 生姜可在春、秋生长，但杂货店只在春季出售。
- 紫苏可在春、夏生长，但杂货店只在春季出售。
- 稻米、小麦可在夏、秋生长，但杂货店只在夏季出售。
- 玉米在杂货店有夏季、秋季两行来源，不把两条证据覆盖成一条。

### 冬季种子

杂货店白菜、菠菜种子要求冬季及 `winter_seeds`。该解锁来自博物笔记「秋之章」，需南瓜、茄子、蔓越莓（第 90、357–358、1068 行）。不会因把 34 种配置交给农业核心而获得此解锁。

### 周六早市

早市表格的种子单品解锁栏虽然是“—”，第 538 行仍明确要求风物志「天时篇」完成，且只能每周六 08:00–14:00，在告示板。第 1086 行的章节条件是经历七种天气。**未找到明确旧内部解锁 ID，保留 null，不造一个已解锁的 token。**

早市白菜是单独的全年 80G 商品，不能混入杂货店的冬季 60G 商品，也不能借此跳过早市章节/星期/时段/地点条件。`required_host_gates=["saturday_market"]` 里的值是本适配器门槛元数据键，不是声称恢复出的旧游戏解锁 ID。

### 温室与全局商店条件

温室必须是宿主核实的已修复地点；保留「山野之章」/`greenhouse_key`、8000G 和木材×100、石头×100、铁矿石×10 的修复要求（第 519、1070 行）。温室只绕过生长季节，不绕过种子获取和商店条件。

杂货店营业 09:00–17:00；所有商店节日休息（第 339、341 行）。每个种子报价均保留营业时间、节日休息和宿主地点检查要求；`automatic_runtime_offer=false`。幻想作物名字本身不构成额外的推测门槛。

## 价格：本层不偷偷选择经济兼容策略

保留三个不同来源字段：

1. `seed_purchase_price`：作物表/杂货店买入价。
2. `seed_source_sale_price`：物品总表列出的种子售价；不能总是按买价除二推测，例如草莓种子买 100G、物品总表售价 40G。
3. `product_source_sale_price` / `mutant_source_sale_price`：作物表的明确售价。

第 339 行还规定店内直接出售为出货箱价格的一半。当前两作物垂直切片用双倍普通 `Commerce.base_price` 补偿即时出售折半，变异又使用紫星倍率抵消折半；这不是统一的来源经济映射。因此本适配器**不输出 commerce 配置**。接入者必须明确处理旧切片经济、出货箱和紫星变异的价格语义，不能再把变异的三倍售价乘出意外六倍，也不能声称旧切片补偿就是原始资料。

## 稳定运行时 ID

现有 `turnip`、`potato` 及其种子、变异 ID 保持不变。所有种子为 `<id>_seed`，有明确变异的前 11 种为 `mutant_<id>`。

| 来源中文名 | 作物 / 正常产物 ID |
|---|---|
| 萝卜 | turnip |
| 土豆 | potato |
| 草莓 | strawberry |
| 番茄 | tomato |
| 玉米 | corn |
| 甜瓜 | melon |
| 南瓜 | pumpkin |
| 茄子 | eggplant |
| 蔓越莓 | cranberry |
| 白菜 | cabbage |
| 菠菜 | spinach |
| 苦瓜 | bitter_melon |
| 胡萝卜 | carrot |
| 黄瓜 | cucumber |
| 白萝卜 | daikon |
| 毛豆 | edamame |
| 狐火椒 | foxfire_pepper |
| 生姜 | ginger |
| 萤光葫芦 | luminous_gourd |
| 四季豆 | green_bean |
| 青椒 | green_pepper |
| 河童瓜 | kappa_cucumber |
| 秋葵 | okra |
| 洋葱 | onion |
| 凤凰豆 | phoenix_bean |
| 雷兽黍 | thunderbeast_millet |
| 稻米 | rice |
| 紫苏 | perilla |
| 星莓 | starberry |
| 向日葵 | sunflower |
| 红薯 | sweet_potato |
| 芋头 | taro |
| 西瓜 | watermelon |
| 小麦 | wheat |

这些是本项目显式适配 ID，不是旧工程内部 ID。后续显示名或美术替换不得随意重建 ID；真正接入存档时应纳入配置指纹/版本与明确的兼容策略。

## 验证

专用测试：`tests/core/test_seasonal_crop_catalog.gd`。Godot 4.6.3，隔离 HOME/XDG，无需图形或用户原电脑。

覆盖 34 种的精确中文名、完整性、种子买卖价/产品价、成熟总天数、再生间隔、四阶段、内容 ID 对齐、全部季节适用性、温室边界、42 条商店来源与门槛、未知值不捏造、核心实际播种/未浇水/成熟/再生/变异、玉米跨季/冬枯萎，以及不变性和篡改拒绝。首次通过 2,672 项检查（后续新增测试以实际报告为准）。

专用测试通过不等于主体已安装 34 种作物，也不等于完整项目或图形交互已经验收。主体接入、商店执行这些条件、存档兼容和 UI 操作仍由各自集成测试负责。

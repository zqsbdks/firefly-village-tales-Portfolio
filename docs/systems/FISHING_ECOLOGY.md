# 旧 32 种鱼来源适配契约（兼容与来源记录）

**旧来源适配契约，仅用于追溯与兼容测试，不是现行玩法总表。** 现行新物品接入已完成（2026-11-09，`280d25329`）；目录与来源闭环见 [内容接入对照表](内容接入对照表.md)、[内容与解锁依赖](内容与解锁依赖.md) 及 `runtime/item_catalog.gd`。本页的旧物种数、旧地图门槛、旧工具等级、旧个体值/性格和 v7/v8 接入建议均不应直接派工；现行设定先查 [最新决定](../最新设定对照表.md)。接口用例仍有价值，不能因不是现行玩法表而删除。

> 2026-11-12：钓鱼手感（咬钩等待随机、等咬钩时时间照走、收鱼动作）和小游戏画面重做的方案见 [钓鱼手感与画面重做](../gameplay/钓鱼手感与画面重做.md)。

> 系统说明：本文保留模块接口与来源约定，其中版本号、接入范围和“当前”状态是原记录时的情况。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

## 已交付与边界

- `runtime/fishing_ecology_catalog.gd`：只读来源表适配、主机显式门控的纯候选池、完整引擎参数校验与配置准备。
- `tests/core/test_fishing_ecology_catalog.gd`：32 行逐项对照、条件组合、跨午夜边界、地图/剧情门槛、未知字段、替换配置和真实 `FishingSession` 验证。
- 不修改 `game_session.gd`、`game_config.gd`、`core/`、UI 或两份目录 JSON；不产生随机数、不修改存档、不创建商店商品、不开启鱼种、不发奖。
- **目录登记 ≠ 生态条件匹配 ≠ 主机开放 ≠ 已发生捕获。** 当前主机仍只使用既有鲤鱼配置；本模块不独立切换实际鱼种。

## 来源核对

来源：`farm_game/docs/游戏档案.md`，SHA-256：

`1d439ce10a53ffdf10470a42d25485090237016002374035c9418f362b3aee61`

钓鱼表第 637–668 行与 `config/reference_catalog.json` 的全部 32 条鱼、`config/content_registry.json` 中的对应来源记录逐行相同。32 行以 `\n` 连接（末尾无换行）后的 SHA-256：

`cefa144ca3d8a824c90859ad6ea8a746def73a64e0b1b4a1bbd415572c0c4914`

运行时代码检查：完整来源标识、行号、表头、正式名称、稳定 reference ID、原始行与原始字段、解析值、登记表证据及整张鱼表指纹。不接受只改数字但继续声称旧来源的配置。若原始设计修订，需要重新审阅并更新对应指纹，而不是忽略校验。

### 已确认 / 尚未确认

| 内容 | 状态与处理 |
|---|---|
| 正式名称、地点、季节、时间、天气、难度、性格、尺寸范围、基础售价 | 32 行均明确，原始字段和原始行完整保留 |
| 尺寸范围 | **32 种都有来源范围**，不是实测个体长度；不更正看起来奇特的源数据 |
| 实际捕获尺寸、最大尺寸纪录 | 未测量，`measured_size_cm: null`；不取范围中点，不随机生成纪录 |
| 个体尺寸分布 / 抽取权重 / 鱼种出现概率 | 未提供，均为 `null`，不假设均匀分布或等权 |
| 稀有度 | 鱼表写的是“难度”，不是“稀有度”；`difficulty_stars` 保留 1–5，`rarity: null` |
| 每种鱼额外解锁条件 | 鱼表未列，`species_specific_unlock: null`，状态是“未说明，不证明已开放” |
| 具体速度、张力、阶段秒数、钓竿/鱼饵数值修正 | 本适配未从原文推导，`numeric_behavior: null`；必须另传有标记的完整测试调校包 |
| 原工程内部 ID | 不可得；`original_internal_id: null`，当前 ID 是显式适配 ID |
| 最终美术 | 仍使用可替换的登记表像素块；美术路径与稳定 `asset_key` 分离 |

原文第 626–632 行还明确试探/真咬钩、狡猾型额外试探、猛冲前预警、全程危险度不超过 70% 为完美、尺寸前 30% 为银星、宝箱 15% 等规则。本模块不重写既有规则，也不把这些规则当作各鱼速度/抽样概率的证据。品质文字中的“完美再 +1”及“又大又完美是紫星”仍需主机在未来正式品质实现中明确解释，不能在此默默新增结算算法。

## 身份、像素块和行为映射

- 鲤鱼保留当前云端运行时 ID **`fish`**。
- 其他 31 种的适配 ID 复用已冻结的 `content:fish:<hash>`；所有鱼另带 `content_id`、`reference_id`、`asset_key`、`asset_path` 和像素块 `placeholder`。
- `species_id(原始正式名称)` 仅用于建表/查询已知鱼；展示改名不能让旧存档重新派生 ID。
- `bindings.fish` / `bindings.item` 是**准备结果**，不自动注册物品或修改注册表。

| 来源性格 | 既有引擎 style | 既有体验，不新增规则 |
|---|---|---|
| 耐力型 | `endurance` | 持续 steady，不进入突然冲刺阶段 |
| 猛冲型 | `rush` | warning 后进入 surge；“冲刺型”只是说明，正式来源仍称“猛冲型” |
| 狡猾型 | `cunning` | 额外两次试探，pause 装作没劲后 warning / surge |

“耐力型时间长”等描述不能直接推出数值。各鱼难度差异必须在独立调校包中实测，不按星级、尺寸或售价自行生成速度公式。`prepare_session_config` 不允许调校覆盖来源性格，也不会修改 `FishingSession`。

## 当前农场可表达哪些来源条件

目前农场已有日期/季节、天气、游戏分钟与池塘交互点；这些可作为将来主机绑定“农场与田野”的输入。源地点名称不等于已确认的 runtime map ID，本模块仍保留 `runtime_map_bindings: null`。

仅以下 **9 种**有来源农场栖息地（不是 9 种同时出现，更不是自动开放）：

| 鱼 | 农场季节 | 时间 | 天气 | 难度 / 性格 | 源尺寸 cm | 基础售价 G |
|---|---|---|---|---|---|---|
| 鲤鱼 | 春、夏、秋 | 全天 | 任意 | 1 / 耐力型 | 25–60 | 40 |
| 鲫鱼 | 春、秋、冬 | 全天 | 任意 | 1 / 耐力型 | 12–30 | 50 |
| 泥鳅 | 夏、秋 | 全天 | 雨 | 2 / 狡猾型 | 8–20 | 60 |
| 金鱼 | 春、夏、秋 | 9–17 点 | 任意 | 3 / 狡猾型 | 6–18 | 150 |
| 锦鲤 | 夏 | 全天 | 任意 | 5 / 狡猾型 | 30–75 | 350 |
| 鳑鲏 | 春、夏 | 全天 | 任意 | 1 / 狡猾型 | 18–48 | 30 |
| 小龙虾 | 夏、秋 | 全天 | 任意 | 1 / 耐力型 | 18–48 | 35 |
| 青鳉 | 春、夏 | 全天 | 任意 | 1 / 狡猾型 | 18–48 | 20 |
| 乌鳢 | 夏 | 全天 | 任意 | 3 / 猛冲型 | 34–84 | 120 |

另外 **23 种**必须等相应源地图及钓点接入，不能借“池塘”泛称塞入农场：

| 鱼 | 来源地点 |
|---|---|
| 鲈鱼、鳟鱼、鲶鱼、鳗鱼 | 虫鸣森林、深杉森林、泉水神社 |
| 溪石斑、金鳞鱼 | 青叶溪谷、山中湖泊、地下水脉洞窟 |
| 盲鱼、穴鳗 | 试炼之窟 |
| 香鱼 | 青叶溪谷、泉水神社 |
| 水晶鱼、萤光泥鳅 | 地下水脉洞窟 |
| 雅罗鱼 | 虫鸣森林、青叶溪谷 |
| 狐火鱥 | 深杉森林 |
| 雀鳝、月鲤、公鱼、鲟鱼 | 山中湖泊 |
| 虾虎鱼、河鲀、龙神带鱼 | 海岸与鱼塘 |
| 岩鱼 | 深杉森林、山中湖泊 |
| 鲑鱼 | 青叶溪谷、山中湖泊 |
| 山女鳟 | 青叶溪谷、深杉森林 |

`current_farm_support(configuration)` 返回这两个集合、可提供的条件输入，以及空的 `enabled_species`。每个条目的 `support_reason` 明确是“农场栖息地匹配但仍需主机接入”或“需要其他源地图”。

### 来源地图 / 剧情门槛

游戏档案第 66、558 行额外核对了地图进度：

| 地点 | 主机必须明确确认的适配 gate | 来源事实 |
|---|---|---|
| 青叶溪谷 | `bridge_repaired` | 三个入口均等修桥 |
| 地下水脉洞窟 | `waterway_stone_gate_open` | 用宝物殿石钥匙打开石门 |
| 试炼之窟 | `temple_first_altar_complete` | 完成第一层祭坛，门才打开 |

（2026-11-05 青叶溪谷地图和修桥都删了，会话一律传 `bridge_repaired=false`；此句原指当时的适配阶段；正式世界现有河、海、湖、地下和温泉钓场，不再作为未开放结论。）上述 gate 名是**本适配的主机契约**，不是伪称恢复的原工程 unlock ID；`original_unlock_id` 保持 `null`。山中湖泊可经深杉森林进入，不能把“溪谷路线修桥”错误升级为整个湖泊的强制修桥门槛。`available_locations` 还要由主机校验实际地图/钓点存在、可达；这里的 gate 不是完整地图实现。

## API：只准备，不实施

```gdscript
const Ecology = preload("res://runtime/fishing_ecology_catalog.gd")
var loaded = Ecology.load_default()
if not loaded.ok:
    # Fail closed; do not fall back to all species.
    return
var catalog = loaded.configuration

# All values below MUST be derived by the authoritative host, never copied from UI.
var pool = Ecology.candidate_pool(catalog, {
    "location": "农场与田野", "season": "summer", "weather": "rain", "minute": 600,
    "available_locations": ["农场与田野"],
    "enabled_species": ["fish"],  # Deliberate opt-in, not catalog.ordered_ids by default.
    "verified_gates": {}
})
# pool.habitat_candidate_ids: environmentally matching source fish, NOT unlocked.
# pool.candidate_ids: also pass explicit host map/species/gate checks; here ["fish"].
# pool.blocked: matching habitats withheld by a missing host confirmation.
# pool.weights: null. A later host policy must explicitly choose how selection is weighted.
```

- `load_default()` 读取现有两份 JSON；`prepare_configuration(reference, registry)` 接受替换输入并严格校验来源；两者返回 `{ok, errors, configuration}`，失败无部分结果。
- `validate_configuration(configuration)` 拒绝被扩宽的条件、被移除的门槛、伪造尺寸/权重/稀有度或错误身份。
- `candidate_pool(configuration, context)` 返回按原文顺序排列的无权重 ID；不会访问状态、扣体力、消耗鱼饵或选择鱼。
- 四个必要条件为 `location`、`season`、`weather`、`minute`。缺少或未知值直接失败，不把未知当“任意”。
- 地点 OR、季节 OR、天气 OR、时间窗口 OR；**四个维度之间必须 AND**。不会把“夏天”理解成“任何地方都能钓”。
- `雨` 仅映射 `rain`，**不**擅自包含 `storm`。任意天气明确包括当前 7 种合法天气。雾的稀有鱼加成没有来源数值，不在此造权重。
- `minute` 为整数 `0..1559`，兼容主机 24:00–25:59 延长日，以 `% 1440` 匹配。18–2 点拆成 `[1080,1440)` OR `[0,120)`；26:00 已是昏倒边界，拒绝。
- 开始分钟包含、结束分钟不包含是**明确的适配边界约定**，原表没有给秒级包含关系；不将约定包装为原作者的精确实现。
- `available_locations`、`enabled_species` 缺省为空，`verified_gates` 缺省为空。即便生态匹配，没有主机确认也不会成为实际候选。gate 值必须为布尔值，数值 `1` 不当作 `true`。

### 搏鱼参数准备

```gdscript
# host_tuning comes from an explicit replaceable settings asset / Dictionary.
# Required wrapper:
# {"id": "...", "status": "provisional_test_tuning", "notes": "...",
#  "engine_config": {ALL FishingSession.NUMBERS fields plus tease_count}}
var prepared = Ecology.prepare_session_config(catalog, authoritative_selected_id, host_tuning)
# On success: prepared.config is accepted by FishingSession.validate_config().
# It is NOT an eligibility check, fish selection, receipt, item or reward.
```

所有数值必须由调用方完整供应；没有隐藏默认预设。`style` 可省略，由来源映射添加；提供时必须与来源一致。缺失参数、NaN、负值、非法阶段周期、未知字段、奖励 payload、错误性格均拒绝。调校包必须带非空 ID/说明和 `provisional_test_tuning` 状态；正式来源原始字段从不被数值调校改写。测试文件的人工参数只用于引擎合法性与三种既有行为验证，不宣称最终平衡或正式宝箱概率。

## 未来接入前必须保留的主机契约

1. 主机从实际地图、季节、时钟、天气、剧情状态构造上下文；验证钓点可用和工具/资源要求。
2. 主机明确开启允许鱼种，并提供明确的抽样权重/随机政策。`null` 权重不是 0 或 1，更不是自动等权。
3. 主机独占随机选择，将鱼种 ID、调校包版本及后续捕获身份冻结到本次 session。UI 只能提供拉竿/按键输入，不能上报鱼种、奖励、品质或已捕长度。
4. 真实 `FishingSession` 单次产生结果，主机持有其 `claim_result()` 并做一次性入包事务；满包重试必须保持同一鱼种与同一结果，不重抽。放弃不能领奖。
5. 当前主机没有实测长度，现有 `size: 0` 是未测量哨兵；本适配 `null` 也是未测量。以后如果主机正式设计并生成个体长度，应标明“生成个体尺寸”，验证范围，并只在成功领取后形成纪录；不要把参考范围或测试值登记成实测最大值。
6. 美术/名称只能由主机确认的物种绑定选择；保持已有鱼谱、存档、终局 UI、满包重试的一致身份。此目录本身不承诺这些功能已经接通。

## 验证方式

```bash
sandbox=$(mktemp -d /tmp/fishing-ecology-tests.XXXXXX)
HOME="$sandbox" XDG_CONFIG_HOME="$sandbox/config" \
XDG_DATA_HOME="$sandbox/data" XDG_CACHE_HOME="$sandbox/cache" \
/usr/local/bin/godot --headless --path . \
  --script res://tests/core/test_fishing_ecology_catalog.gd
rm -rf "$sandbox"
```

`tools/test/run-tests.sh` 会自动发现新增 `test_*.gd`；这里没有修改测试运行器。专项测试不等于全工程套件通过，也不是图形体验验收。本任务不调用用户本地电脑或 CUA；后续接线由主机/UI 所有者协调。

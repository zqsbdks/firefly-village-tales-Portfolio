# 农场九鱼：纯准备阶段冻结报告

> 历史记录：本文保留原阶段的接口、决策与验证结论，其中“当前”“尚未”等状态指当时版本。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

> 以下保留纯模块交付时的范围与证据，非当前运行时状态。v13 已在独立分支接入真实资源/会话/迁移；当前合同见 [FISHING_SESSION_V13.md](FISHING_SESSION_V13.md)。原模块自身仍不发奖，权限继续由主机独占。

## 范围与状态

新增 `runtime/game_fishing.gd` 与 `tests/session/test_game_fishing.gd`。基底是冻结的
`v11_r1_20261028_0359`，复制后 `CHECKPOINT_SOURCE.json` 的 428 个文件逐字节 SHA-256 全部匹配。
没有更改现有来源目录、core、session、UI、配置、存档或迁移文件；没有开放运行时鱼种。
本模块不发奖、不扣资源、不写文件、不发送首次获得动画、不保存随机状态；只使用局部 RNG。

正式源表/名称/价格/范围/性格继续由 `fishing_ecology_catalog.gd` 校验。
九个允许 ID 固定为鲤鱼 `fish` 及鲫鱼、泥鳅、金鱼、锦鲤、鳑鲏、小龙虾、青鳉、乌鳢既有 `content:fish:*` ID。
其他 23 个物种即使存在于来源目录，也不会进入准备结果的候选池。

## API

```gdscript
const FarmFishing = preload("res://runtime/game_fishing.gd")
const Ecology = preload("res://runtime/fishing_ecology_catalog.gd")
var loaded = Ecology.load_default()
# 检查 loaded.ok；不允许失败时退回任意鱼池。
var config = FarmFishing.configuration()
var errors = FarmFishing.validate_configuration(config, loaded.configuration)
var prepared = FarmFishing.prepare_cast(config, loaded.configuration, {
    "runtime_map_id": "functional_farm", "site_id": "farm_pond",
    "day": 1, "season": "summer", "minute": 600, "weather": "rain",
    "player_position": [1080, 550]
}, 42, "fish:example")
# prepared.ok 后：prepared.encounter + prepared.engine_config 交给主机私有 session。
```

- `configuration() -> Dictionary`：每次返回独立配置，含显式九 ID、站点、权重、三种完整调校和政策。
- `sites() -> Dictionary`：仅 `farm_pond`，工作地图 ID `functional_farm` 对应源地点“农场与田野”；坐标 `[1080,550]` 沿用现有池塘，104 像素半径是明确的临时实现值。
- `validate_configuration(config: Variant, ecology: Variant) -> Array`：严格校验；空数组为成功。
- `prepare_cast(config, ecology, context, random_seed, session_id) -> Dictionary`：失败只返回 `{ok:false,errors:[...]}`；成功包含 `encounter`、`engine_config`、`candidate_ids`、`resources_checked:false`、`runtime_changes_applied:false`。

`context` 必须恰好包含示例七项，不接受 species/quality/price/size/reward 等字段；day 为 1..1e9 的真正整数，minute 为 0..1559 的真正整数，seed 也必须是真正整数（不接受 float/bool）。坐标必须是两个有限数字组成的 Array，且在站点半径内。配置、来源和调用参数均不被修改。

### 主机权限边界

这是**内部准备 API，不是客户端命令 API**。`functional_farm` 只是明确的适配 ID；纯模块无法证明实际地图已加载或调用方没有伪造坐标。未来主机必须验证当前功能地图/可达钓点，从自己的状态产生上述 context，另查工具、体力、鱼饵、忙碌、昏倒/日期推进和重复请求门槛。不能把 UI 提交的天气/地图/context 直接传入。

返回的 encounter 是与输入脱离的深拷贝数据，不是语言层面只读对象。主机必须私有保存它且禁止客户端改写；包含 species/content/reference IDs、原名/基础售价、session/site/生态快照、配置/调校/选择政策 ID、来源表指纹与未解决字段。主机只在成功启动事务后安装选中 encounter；领取失败重试应重用同一个 encounter，禁止再次调用准备以重抽。

## 临时政策与未解决字段

- 默认九种权重均为整数 1，这是临时等权设计，不是原作者概率/稀有度。按来源候选顺序累计权重，局部 `RandomNumberGenerator` 按明确 seed 选择一次。可以替换完整权重表（每项整数 1..1e6）和完整三 profile；不能增加物种、站点、奖励字段或改变来源 style。
- 确定性承诺是同一运行时/相同输入。Godot RNG 算法跨版本稳定性不是存档契约；长期重放应存选中 encounter 而非仅 seed。
- 外层 `status=implementation_provisional`；三 profile 按现有 ecology 校验契约标 `provisional_test_tuning`，notes 明确属于实现临时值。
- 全部数值沿用冻结 v11 的 `Config.fishing()`，仅 style 按源数据切换。尚未按难度星数生成速度公式，未作最终手感平衡。继承的 1.5 秒提竿窗口并不声称符合来源普通钓竿“不足 1 秒”的描述；未添加鱼饵或工具数值加成。
- `endurance` 使用现有 steady；`rush` 使用 warning/surge；`cunning` 使用现有多两次试探及 pause/warning/surge。没有扩写 core 行为。
- 宝箱机会严格为 0：源文 15% 是已知规则，但主机奖励链未接通，不能仅打开视觉概率。配置成非零会拒绝。
- `measured_size_cm`、`size_distribution`、`xp_rank` 均为 null；配置的 rarity 也是 null。不生成尺寸，不给 XP rank。
- 仅用 `quality_policy_id=legacy_perfect_only_v1` 记录旧实现 `perfect ? 1 : 0` 的临时政策，**不实际结算品质**。来源“大鱼银星、完美 +1、又大又完美紫星”的歧义仍未解决。
- 更换权重/调校时主机应赋新 selection_policy_id/profile id；这些标签不充当数值内容的密码学认证。

### 边界的来源说明

源表金鱼为 `9~17 点`，adapter 用 `[540,1020)`：09:00 包含、17:00 不包含。分钟级端点是**已有适配约定**，不是原文明确规定。
源表泥鳅天气为 `雨`，adapter 只映射 `rain`，不包含 `storm`。这是**已有保守精确映射**，原文没有明确说暴风雨禁止泥鳅。
1440..1559 分钟用 `%1440` 匹配时间，季节/day 仍由主机上下文提供；1560 拒绝，不自动跨日换季。

## 与未来首次获得、存档、经济接线

只返回稳定身份，不发送 presentation/award 事件。未来在真实 `fish_finish` 原子提交成功且 `applied_now` 时，使用 `species_id/content_id` 构造首次获得事件；不能在模拟器 finished 或本准备调用时触发。满包失败、取消、重放和 load 均不触发。已有鱼必须保留原有 `fish` ID、次数、品质与未知尺寸，不伪造长度。

本模块**尚未**把八种新鱼注册到 Economy/ledger/progression/shop/shipping，未更改 last_fish 七字段格式，未扩充存档 fingerprint 或 migration。主机接入前仍须协调实际发布基底的迁移、独立 encounter 持久元数据、结果重试缓存、图鉴/价格、鲤鱼练习任务（当前按总鱼种数）与 UI 动态绑定。

## 有限验证

只运行新增模块和相关钓鱼回归，不宣称全套/GUI通过。新增测试覆盖四季池、七天气、09:00/17:00、延长日跨午夜、无来源外鱼、严格参数/权重/profile、输出隔离、全局 RNG 不变、确定性、全部九身份，以及真实 FishingSession 三种 style 的成功终局/试探/阶段/一次性 receipt。

干净副本先导入字体资源，再运行需要 legacy UI 的 bridge 测试。任何 `SCRIPT ERROR`、`ERROR`、`WARNING`、泄漏或 FAIL 都判失败，不能因为测试打印零 failure 忽略引擎诊断。自然 GUI、满包实际结算和保存迁移属于未来 host 接线验收，不由纯模块测试代替。

### 本次结果

Godot 4.6.3；最终新增模块 283 checks / 0 failures；来源生态目录 1459 / 0；FishingSession 79 / 0；legacy fishing policy 25 / 0；字体导入后 legacy bridge 38 / 0。所有这些最终日志无引擎 error/warning/泄漏。第一次 bridge 因缺少导入缓存而有 ERROR，未算通过；正常导入后同一专项重跑通过。最终再次校验基底 428 文件哈希全部不变。

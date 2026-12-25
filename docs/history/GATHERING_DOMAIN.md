> 2026-11-14 历史记录：旧杂草那套（`core/gathering_domain.gd`、`runtime/game_gathering.gd`、`gather_hit`）已删，地上东西的规则改由 [地上的东西总表](../gameplay/地上的东西总表.md) 管。本文只留作记录。

# 普通资源点领域模块：纯计划与父事务合同

> 系统说明：本文保留模块接口与来源约定，其中版本号、接入范围和“当前”状态是原记录时的情况。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

以下记录原独立领域模块交付边界。v10 已另行接入最小持久杂草子集，见 [GATHERING_SESSION.md](../history/GATHERING_SESSION.md)；不是把目录全部资源开放。

原模块交付只新增 `core/gathering_domain.gd`、`tests/core/test_gathering_domain.gd`、本文。**未修改运行时、地图、UI、正式配置或存档版本；没有把普通砍树／挖石／割草接入当前游戏。** `GatheringCatalog` 仍是来源准备目录，不能因本模块存在而把 `eligible_to_execute` 改成 true。

## 1. 完成的模块边界

- 稳定配置点 ID，绑定资源类型、内容身份、地图与二维坐标；耗尽仍保留点记录，不删除后复用身份。
- 每点剩余耐久／耗尽／成功命中次数，按配置工具种类、最低级别、明确伤害数组与体力费用生成计划。
- 一次终击可产生多个物品／品质的有限数量；零数量不进入 ledger 奖励。
- 纯 `cost/reward/candidate` 计划，兼容既有 `InventoryLedger` 及当前 `SessionLedger.commit_sequence` 的经济包格式。没有第二套背包、钱包、体力或收据。
- 版本、配置＋种子指纹、严格原子恢复、深复制，以及失败终击重试／存读档不重掷。

**不包含**玩家距离计算、工具获取／真实拥有验证、伤害动画、虫逃出副事件、刷新、生态生成、钟域疲劳处理、正式来源物品绑定及游戏会话接入。

## 2. 来源未知仍然未知

来源边界见 `GATHERING_CATALOG.md`。普通工具基础攻击、掉落数量的概率分布／品质、化石真实物品池、普通资源点位置与刷新仍没有来源答案。本模块不能从区间推断均匀概率，也不把“化石”替换成琥珀或某个骨头。

所有测试资源、地图和材料均以 `fixture:`／`test_` 明确标记，策略为 **`implementation_provisional`**。测试树采用显式 `[1,2,3,4]` 权重，只用来验证算法；测试石头是合成资源，不宣称已实现来源石头完整掉落。它既不是 `GatheringCatalog` 的直接执行适配器，也没有移除来源石头的化石条目。

未来接入必须另行明确并标识工程策略，完成实际工具／物品绑定与普通斧镐获取方式；不能以单独木石纤维子集宣称 §6 完整可玩。配置状态只接受 `implementation_provisional` 或 `host_authored_not_source_verified`，**不提供未经验证的 `source_verified` 标签**。

## 3. 严格配置结构

`configure(config, seed_value = 1)` 仅成功一次，失败不留下半份配置；已有状态时任何重新配置都拒绝。需要替换策略时创建新实例，显式处理存档迁移，不能通过重新配置复活点位。

| 字段 | 合同 |
|---|---|
| `policy_id` | 稳定版本化 ID；更新策略应使用新版本 |
| `policy_status` | 上述两种明确工程／宿主策略状态之一 |
| `drop_roll_policy` | 当前仅 `sha256_u32_weighted_v1` |
| `items` | 本配置奖励允许使用的物品 ID；不等于 ledger 已登记，也不会自动授予物品 |
| `tools[kind]` | 恰好 `damage_by_level`（0级起正整数数组）和 `stamina_per_hit` |
| `resources[id]` | 恰好 `content_id`、`durability`、`tool_kinds`、`minimum_level`、`drops` |
| `drops[]` | 恰好 `item`、`quality`、`minimum`、`maximum`、`weights`；每个候选整数数量一个非负整数权重，总和必须正数 |
| `points[id]` | 恰好 `resource`、`map_id`、`position: [x,y]` |
| `respawn_policy` | 省略或 `null`：**不可刷新**。当前任何非空策略均拒绝，无日历／睡觉重置 API |

没有伤害、分布、质量或空手工具的隐式默认值。`tool_kinds` 直接列出允许种类，避免把来源“任意”偷偷解释为可空手或任意道具。显式零体力配置可供自定义政策使用，但不是来源免费工具的证明。

限制：最多1000点、100资源类型、100工具种类、每工具100级、每资源16条掉落、每条最多101个候选数量；耐久／伤害／单条数量上限10000，权重总和上限1000000，品质0–3。ID采用 ledger 的ASCII稳定ID格式。坐标必须有限、绝对值不超过1000000。有限整值JSON浮点数归一成整数；bool、非整值、NaN／Inf、循环容器、非JSON对象和未知字段拒绝。配置字典使用字符串键（从JSON读入或字面量），不使用新增 `StringName` 键。

同物品同品质不允许重复掉落行；同物品不同品质可以分别配置。空掉落列表是**明确配置的不掉物品资源**，不是自动补齐未知来源掉落。

## 4. API 与权威边界

```gdscript
var domain = preload("res://core/gathering_domain.gd").new()
var configured = domain.configure(host_authored_config, world_seed)

# 必须由可信 host 根据实际背包／装备、等级、位置距离与活动状态投影。
# 不可原样转发 UI 的 owned/in_range/activity_free/level 声明。
var plan = domain.plan_hit(point_id,
    {"kind": actual_kind, "level": actual_level, "owned": actually_owned},
    {"in_range": host_checked_range, "activity_free": host_checked_activity})
```

`plan_hit` 不接收客户端 `damage`、掉落结果、体力数值或耐久声明；额外字段拒绝。伤害从不可变配置中取得并截断到剩余耐久，部分命中只支付体力，终击才生成奖励。体力是否足够、背包容量与真实物品定义由同一父 ledger 最终判定。

成功计划包含：

- `cost`、`reward`：既有 ledger 经济包。
- `candidate`：完整领域候选快照；不改变当前领域。
- `domain_updates: {"gathering": candidate}`：供独立宿主直接提交的便捷命名空间，另作深复制。
- `base_revision`、`base_fingerprint`：计划依据的领域状态，供 host 核对陈旧计划。
- `outcome`：点ID、资源ID、实际扣耐久、是否耗尽。它是计划结果，不是已经发生的观察事件。

`configuration()`、`snapshot()`、`point_definition(id)`、`resource_definition(id)` 均深复制。未知查询返回空字典，不替代命中验证。

本模块是可信本地应用服务，不是防作弊RPC。传入 `owned:true` 不会神奇地证明拥有。`load_snapshot` 也不是对玩家提供的存档签名验证；合法结构不证明实际历史发生过。

## 5. 父事务发布顺序

1. 从同一权威父 ledger 快照构造领域／实际装备／空间事实，取得父 revision 和 request sequence。
2. 生成计划；必要时在独立 staged 领域上验证候选可恢复。保留活跃实例不变。
3. 同一父事务合并体力、奖励、领域候选，以及未来真实命中观察／钟域疲劳等候选。
4. 父事务失败时丢弃全部候选；不要先加载候选到活跃领域。满包、体力不足、未登记物品、陈旧 revision 均不消耗点或 RNG。
5. 事务成功后从父 ledger 的已接受快照恢复领域。重复请求由父收据处理，不能从UI重新编造操作ID绕过收据。

独立宿主示意（错误处理由宿主执行）：

```gdscript
var parent_revision = ledger.snapshot().revision # 和领域快照同时取得
var plan = domain.plan_hit(point_id, host_equipment, host_facts)
if plan.ok:
    var committed = ledger.commit(parent_revision, operation_id,
        plan.cost, plan.reward, plan.domain_updates)
    if committed.ok:
        domain.load_snapshot(ledger.domain_snapshot("gathering"))
```

当前游戏使用 `SessionLedger.commit_sequence`，并把多个子领域保存在 `domains.game` 内。未来实际接入应把 `plan.candidate` 嵌入同一 `game` 候选，而非另开一份并行经济权威；必须把时钟体力／疲劳、领域状态与经济合并到一次发布。本批对 SessionLedger 的独立 `gathering` 命名空间测试只证明格式／事务可互操作，不代表 GameSession 已接入。

父 revision 保护**取得计划时的父状态**。不得把缓存计划配上新 revision 盲目重试；先从当前权威快照重建计划。`base_revision/base_fingerprint` 不是 ledger 自动执行的CAS验证，也不是安全签名。父发布若还依赖磁盘保存，应像现有会话一样在临时 ledger 上提交／保存成功后再替换活跃实例；本模块不写磁盘。

## 6. 随机、快照与恢复

- 数量键由算法版本、配置＋种子hash、种子、稳定点ID、物品ID、品质构成；不包含操作ID、命中次数、工具等级、时间或其他点收获顺序。
- 取 SHA-256 前32位，将有限桶映射到显式权重累计区间。它是版本化、近似按权重比例的有限整数桶算法，**不是恢复出的来源概率，也不宣称密码学公平抽奖**。
- 未提交计划不会推进任何全局 RNG；同点同配置重复计划、终击满包重试、存读档、不同工具或不同命中次数都不会重掷。其他点的收获顺序不改变结果。
- 快照字段固定为 `version/config_hash/seed/revision/points`，每点恰好 `remaining_durability/exhausted/hits`。恢复校验全部配置点、耐久／耗尽一致性、伤害历史上下界和总命中数＝领域revision。
- 配置hash覆盖地图、坐标、身份、工具、掉落、策略及世界种子，JSON整值归一后计算。配置或种子不匹配时拒绝，不能借载入改变种子重掷。
- 恢复需先用原配置及原世界种子构造实例。策略或点位变化没有隐式存档迁移；老存档恢复可以回到旧状态，这是可信完整父存档恢复，不是运行时免费复活接口。
- hash是兼容性指纹，不是用户不可伪造的存档认证。结构校验不重放完整命中历史；真实交易合法性仍归父账本／可信宿主。

## 7. 验证范围

`tests/core/test_gathering_domain.gd` 覆盖：严格配置和拒绝后重试、不可重新配置、所有配置点／工具／等级组合、范围／活动／拥有阻塞、部分命中与超额伤害截断、多物品及零数量、100种固定种子的界内结果、重复计划与采集顺序独立、保存恢复、快照别名隔离、非法／循环输入与原子拒绝。

实际执行既有 InventoryLedger 和 SessionLedger：终击两条奖励中第一条本来可放入、第二条满包时整体回滚；体力不足／未登记物品不伤资源；成功只扣一次体力并保留耗尽；父收据重放不重复收益；父存档恢复后重新采用领域快照。

测试使用隔离 HOME／全部XDG目录与超时，检查引擎错误。精确最终计数见本次交付报告。**这不是全项目冻结回归、磁盘故障注入、图形验收或普通资源点玩家闭环完成证明。**

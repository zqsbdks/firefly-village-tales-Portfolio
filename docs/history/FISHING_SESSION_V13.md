# v13：农场九鱼的原子接线

> 历史记录：本文保留原阶段的接口、决策与验证结论，其中“当前”“尚未”等状态指当时版本。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

> 历史检查点合同。当前 v14 的真实鱼饵收益、物理鼠标与用户已确认的精准收线五技能见 [FISHING_CONTROLS_V14.md](FISHING_CONTROLS_V14.md)；本文旧无收益饵/双键规则仅解释旧存档，不是当前玩法。

本片从冻结 `v12_20261028_0457` 的 470 个清单文件建立独立副本。保留已验证的首次获取/收纳记录、旧经济、昆虫、杂草、社交和战斗规则。只接农场来源九鱼，不把全 32 鱼放进农场；不增加剧情、地图解锁、宝箱物品或新技能奖励。UI/独立专项与最终整体验收分别记录，不能用纯目录检查代替真实主机或图形测试。

## 来源与明确临时政策

`fishing_ecology_catalog.gd` 验证原始 32 行来源表；只启用其中农场九行，保留鲤鱼运行时 ID `fish`，其余使用已有 `content:fish:*` 稳定身份。

|鱼|来源基础出货价 G|
|---|---:|
|鲤鱼|40|
|鲫鱼|50|
|泥鳅|60|
|金鱼|150|
|锦鲤|350|
|鳑鲏|30|
|小龙虾|35|
|青鳉|20|
|乌鳢|120|

价格接既有 Economy 的品质/出货/商店半价规则；主机报价是权威，不在 UI 再写公式。原 111 个物品定义不变，新增 8 个实物鱼身份，总计 119。没有新增鱼的购买商品。来源季节、地点、天气、时间、性格沿用已验证目录。

以下不是原作已确认数值：
- 候选等权 1；三种 style 的手感数值继承旧实现，不是最终难度平衡。
- 九种观察 XP 的 rank 均临时设 1，不称作来源星级/稀有度。沿用已有捕获/完美观察奖励，没有额外新奖励。
- 品质沿用 `perfect ? 1 : 0`。没有生成个体尺寸；图鉴 `size=0` 和界面 `size_known=false, measured_size_cm=null` 明确未测量。
- 宝箱概率仍为 0。已知来源有宝箱规则，但真实奖励链未接，不能仅打开视觉。
- `9~17` 使用既有适配 `[09:00,17:00)`；泥鳅“雨”只匹配 `rain`，不是宣称原文明确排除雷雨。
- 功能地图 `farm_pond` 的 `[1080,550]`/104 距离是当前测试农场入口，不是最终地图。
- UI 默认无鱼饵；鱼饵加成未实现，因此不提供消耗无收益的按钮。低层显式 `bait:true` 保留旧的一份消耗语义，投影始终说明 `bait_effect_implemented=false`，不伪称已有加成。

## 主机与界面合同

`fish_start {site_id:"farm_pond", bait:false}`：主机读取实际位置、Clock 季节/天气/精确分钟，验证工具 rod、2 体力、忙碌/日期推进门槛。拒绝客户端 species、seed、quality、size、reward、context。选鱼由档案身份与开始序列派生局部 seed，只在启动事务成功后安装实时 FishingSession 与私有 encounter。

`fish_finish {session_id}`：读取同一内部终局及已锁定 encounter。没有抢先 `claim_result()`；满包失败不消耗终局、重抽、记图鉴、标首次或发动画。成功才把实际选中鱼的 1 份实物、品质、图鉴/旧观察奖励、首次记录和回执一次提交。

- `view.fishing_sites[]`：id/name/position/reach/can_cast/blocked_reason/has_rod/bait_quantity/stamina_cost/bait_effect_implemented/provisional_policy。
- `view.fishing_context`、`view.last_fish_context`：`origin, session_id?, reveal_identity, species_id, name, content_id, style?, measured_size_cm:null, size_known:false` 等展示政策字段。
- 未实际 caught 前，名字为“未辨认的鱼”、species 为空、content 为 null。UI 不得沿用上一条鱼的图片。失败/取消的公开 finish 与重复回执也移除私有 `catch_context`；存档仍保留用于验证的私有记录。
- caught 终态可以揭示身份，但“已钓起”和“已入包”分开。只有成功 `applied_now` 的实际 acquisition 才播放首次展示/收纳。
- `catch_context` 是开始时的固定上下文，不包含最终数量/品质；这些取真实成功的 acquisition/终局，不由 UI 推算。
- 放弃清除当前会话，无退款/奖励/发现。读取合法存档清除实时活动；坏档不得替换当前活跃对象。活跃钓鱼仍不能保存，不引入实时会话保存协议。

隐藏身份只是展示设计，不是本地数据防作弊机制。

## 满包后明确确认丢弃一整格

只有同一 caught-terminal 的真实入包预览返回 `inventory_full` 后，才有：

```
view.fishing_recovery = {
  available, session_id, blocked_reason,
  candidates: [{slot_index,item_id,name,content_id,quality,quantity}]
}
command("fish_free_slot", {session_id,slot_index,item_id,quality,quantity})
```

UI 显示**整格完整数量都会丢弃**并要求明确确认；取消不发命令。工具、动物工具以及已有保护元数据中的任务/重要类别不能选择。不按“48 格”猜满包：如果当前鱼能叠入已有同品质堆栈，就不允许丢弃。腾出一格后同一鱼已经能入包，继续丢弃也拒绝。

`SessionLedger.commit_fishing_discard` 只接受主机已核验的精确当前整格，与普通序列回执绑定；在独立候选上移除对应索引，再经相同完整配置/状态验证与 SequencedLedger 提交，不是另一个资源账本。不会从前一个同 ID/品质堆栈错扣，不产生物品、钱、XP 或首次事件。旧序列回放不再次删除；新旧堆栈/会话/数量/品质不一致均拒绝。

失败的 finish 尚未占序列，丢弃会占用下一序列，因此 UI 再次领取必须为**同一个 session 新建下一请求序列**，不能重用已经冲突的失败身份。活跃时保存仍被拒绝；普通命令是内存事务，不声称丢弃时自动写盘。领取完成后才可正常保存/读取。

## v13 保存与旧档迁移

引擎 `last_fish` **严格保持七字段**：session_id/reason/caught/perfect/treasure/peak_danger/fight_seconds。新增单独 `fishing_state`：

- `version=1`、`policy_start_seq`：新档为2；旧档为经过固定 v12 完整验证后的 committed_seq+1。
- `active`、`last`：源 encounter 的私有固定上下文。实际在活动中不能存盘。旧结果仅标 `legacy_carp`，不补造旧天气/地点/尺寸。
- `legacy_boundary`：新档空；真实转换记录固定12配置指纹、原中间 payload 摘要、save_id 和 committed_seq，和切换序列严格相符。
- `last_binding`：仅新源结果含 finish_seq 和规范化摘要，绑定同档身份、固定上下文及七字段终局。保留在64条命令回执退休后；旧结果为空，不捏造旧结算序列。

保留窗口中的 start/finish/last 相互精确核对；当前来源结果永远不能声称宝箱，caught 物种必须有真实目录/known 事实。切换前必须是原 `fish:<整数>` 身份和原 start/finish 形状；切换后必须是 `fish:<档案摘要>:<开始序列>` 与当前完整上下文。不能通过抬高切换序列、剥掉 header/context，把原生新鱼伪装成旧鲤鱼。

v6..v11 先经项目内固定 reader 到**固定 v12**，再完整验证；v12 直接完整验证。只允许以下转换：
1. 增加八个来源鱼物品定义；原定义/容量48/钱/品质/库存/协议计数不变。
2. 更新 Production、Commerce、Progression wrapper、Progression inner 四个正规配置指纹。
3. 添加上述单独 fishing_state。

原 receipts、RNG、图鉴/日记、首次序列、known/uncertain、历史价格、最后鱼/斗虫结果全部保留。八个真正新 ID 不被虚构为旧已得或旧不确定；旧鱼仍是原 `fish`，再次取得不冒充首次。旧原文件不写，另存新档。原鲤鱼练习任务的历史核心条件和已领记录不重写；未来主机/投影额外要求实际 catalog 中的 `fish`，其他鱼种不能冒充鲤鱼。

摘要/校验和是检测不一致和损坏的机制，**不是签名**。本合同不声称能抵抗攻击者协调重写整个离线存档及全部关联数据；也不把迁移标签当作外部身份认证。

## 永久专项

- `test_game_fishing.gd`：纯目录准备、九身份/三行为与严格输入。
- `test_game_fishing_context.gd`：冻结选择、身份/序列/上下文、旧边界与展示脱敏。
- `test_game_fishing_session.gd`：真实所有九鱼（实际睡眠跨季与输入），门槛/满包恢复/退休/坏档保持活动。只读预测下一 seed 选择所需覆盖并执行真实无奖励管理命令，不注入鱼、资源或终局；不称为无辅助自然游玩。
- `test_game_fishing_repeats.gd`：真实拉杆危险值改变品质，同种不同品质非首次，旧档新鱼首次、旧鲤鱼重复，鲤鱼任务准确门槛。
- `test_game_fishing_migration.gd`：完整合法差分、旧回放/原文件、未知新鱼、强制日终恢复、坏 provenance。包括冻结原生 v6/v10 真实钓鱼生成的黄金档，不只测试 v12。
- 固定 v12 reader 自有专项和 frozen12 差分单独保留；主机专项不替代全部 UI/全工程 gate。

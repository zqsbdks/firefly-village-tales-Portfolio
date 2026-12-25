# v14：鼠标搏鱼、真实鱼饵与精准收线

> 历史记录：本文保留原阶段的接口、决策与验证结论，其中“当前”“尚未”等状态指当时版本。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

本片在冻结 `v13_20261028_0625` 的 **524 个清单文件**之上独立开发，未覆盖 main 或旧检查点。下面是本片的主机/core 合同；UI、独立审计和全项目 gate 分开记，不以单元测试代替图形验收。

## 已确认设计与暂定数值分开

**2026-10-28 16:05 JST 用户确认的设计方向**：精准收线、可辨认的转向/蓄力/疲惫动作；鱼越难，技能种类越多、发动越频繁。随后用户明确确定五种技能：**猛冲、急转、下潜、连续变向、假疲惫**。这些不再是未批准提案。双键在真疲惫窗口的新按下触发短促收线，错时有张力代价；长按不能连续获利。

用户另明确：**首次举起按同一种鱼的稳定物品 ID 判断，与品质无关**。本片不改 v12/v13 的首次记录、`applied_now`、批次合并和每次成功收纳规则。

原件 `game_design_source_20261027/originals/farm_game/docs/游戏档案.md`：
- 第 626 行仅确定“鱼饵让咬钩更快”；第 627 行较长钩窗属于更好钓竿/秘方鱼饵，并非普通饵的额外效果。
- 第 628 行确定实际鼠标左/右按住、按鱼**游动方向而非屏幕位置**拉线，竿在底部、鱼从远到近、右侧整条同色张力绿→红、危险过高断线。
- 第 637–668 行是来源鱼的难度星/性格表。**来源难度星、物品品质和临时观察 XP rank 是三件事**。
- 原稿第 628 行的旧“双按放线”已被上述最新用户设计取代。无 `precision` 配置的旧 core 行为只保留做兼容回归，**不是当前玩家玩法**。

所有等待倍率、阶段秒数、技能强度、精准 burst、收线速度均是**当前可调暂定数值**，不是声称从原稿恢复的最终平衡。普通鱼饵没有稀有度/尺寸/品质/宝箱加成；未增加地图、32 鱼全开放、钓竿升级、料理加成、宝箱或奖励。

## 鱼饵：有成本就有实际等待收益

命令仍是 `fish_start {site_id:"farm_pond",bait:bool}`。低层缺省 false 保留调用兼容，UI 显式展示“用鱼饵抛竿 −1”和“不用鱼饵”；没饵不能悄悄替换选择。

- 成功启动一次才原子扣 2 体力、若选择用饵再扣实际鱼饵 1。
- 不足饵、距离、工具、体力、忙碌或参数失败均不扣；弃钓/失败不退款。
- 用饵仅将 core **WAIT 段 `wait_seconds ×0.6`**；当前 1.0 秒变 0.6 秒。试探 TEASE、提竿窗口、搏鱼、物种选取和奖励不受鱼饵影响；不是整场时长六折。
- 同档案/开始序列的有饵与无饵分支选中同一鱼，局部 RNG 身份不变。
- 终态满包失败仍保留同一鱼；确认整格丢弃/重试不再扣鱼饵，成功入包才记录首次/图鉴/收纳。

`view.fishing_sites[]` 保留旧字段，新增/更新：
```
bait_effect_implemented: true
bait_wait_multiplier: 0.6
bait_policy_status: "provisional_tuning"
can_cast_with_bait: bool
bait_blocked_reason: "" | "bait_required" | 其他真实门槛
```
`can_cast` 仍表示不用饵也能启动；UI 不自行复制门槛或扣物品。

## 五技能串行状态机

技能按配置确定轮转，不在 UI 抽样、不重抽已选鱼。一次只有一个技能，每次结束都有真疲惫和下一轮完整喘息。

|技能|阶段顺序|可辨认信息|
|---|---|---|
|急转 `quick_turn`|turning → quick_turn → fatigue|至少 0.3 秒摆尾预告；动作开始才实际换向|
|猛冲 `surge`|warning → surge → fatigue|至少 0.3 秒明确蓄力后加速|
|下潜 `dive`|warning → dive → fatigue|至少 0.3 秒预告后短时向远处增加 depth；不叠加猛冲|
|连续变向 `zigzag`|turning → quick_turn → turning → quick_turn → fatigue|两次换向各有至少 0.3 秒提示|
|假疲惫 `feint`|feint → warning → surge → fatigue|慢游但尾巴仍动；假阶段窗口关闭；再明确蓄力后猛冲，最后才真疲惫|

每轮前有 `steady` 休息。性格决定技能顺序：猛冲型优先猛冲，最高难狡猾型优先假疲惫；**难度来源独立于性格**，不是所有狡猾鱼都高难。农场九鱼：鲤/鲫/鳑鲏/小龙虾/青鳉 1★，泥鳅 2★，金鱼/乌鳢 3★，锦鲤 5★；4★只提供可验证配置，未凭空新增农场鱼。

|来源难度|技能数|轮前喘息秒|真疲惫秒|收线速度 depth/s|精准 burst depth|
|---|---:|---:|---:|---:|---:|
|1|1|3.0|1.0|0.12|0.10|
|2|2|2.5|0.8|0.07|0.09|
|3|3|2.0|0.6|0.05|0.08|
|4|4|1.7|0.55|0.037|0.075|
|5|5|1.4|0.5|0.035|0.07|

共有暂定值：转向/蓄力提示各 0.3 秒，动作 0.35 秒，假疲惫 0.7 秒；真疲惫游速 ×0.35；成功精准张力冲量 +0.03，错时 +0.14。难鱼仍可用普通单键策略钓到，精准是有风险的效率收益，不直接改变星级/奖励。

## 双键边沿与生命周期

- 真实 FIGHT tick 看到两键都松开才 `armed=true`。
- 从非双按进入双按且 armed 时判一次；真 fatigue 且本窗口未成功使用才 burst，否则只增加张力冲量。
- 每次判定后 disarm；必须两键全松才重新武装。每真疲惫窗口至多成功一次；跨窗口长按没有补发。
- `reset_input()` 只 disarm/清边沿，不推进时间、不重武装、不生成事件。UI 失焦/暂停/关闭/切换会话清 held 并调用它。
- 两键全松仍为松线；双按判定以外的持续 held 沿释放张力/逃远路径处理，不是每帧收线。
- 固定 0.01 秒步进；大 delta 与相同 held 输入拆步等价。失败优先：同 tick burst 到岸且张力到 1，结果仍断线；peak 限于 [0,1]。

UI 使用真实物理左右鼠标和保留的 A/D；新左按提竿不同时作为拉线。具体 hitbox、焦点/边界 release、像素动作由独立 UI 测试验证。

## 只读实时字段，不是存档奖励

旧 `snapshot.phase/swim_direction/depth/tension/result` 保留。新 opt-in `snapshot.precision`：
```
{enabled, difficulty_stars, skill, armed, window_id, window_open,
 window_used, window_remaining, window_duration, next_direction,
 event: {} | {id,kind:"success"|"miss",window_id,depth_gain,tension_cost}}
```
- `phase` 可以是 steady/turning/warning/quick_turn/surge/dive/feint/fatigue。
- turning 时 `next_direction` 是预告；当前该按哪边仍看 `swim_direction`。
- feint 的 `window_open=false`；UI 不猜阶段时长或把低游速当真疲惫。
- event 是最后一次真实冲量，按 session ID + event ID 去重；`depth_gain/tension_cost` 是本次冲量，不是全 tick 松线/游动后的总差值。
- `last_fish` 仍严格原七字段；precision 是实时表现，不能驱动物品/XP/首次。

新公开 fishing_context 另含 `bait_used,bait_wait_multiplier,bait_effect_implemented,difficulty_stars,precision_policy`。捕获前仍隐藏真实名字/物种；实际 caught 后可显示身份，但只有成功提交才“已入包”。

## v13 完整固定验证 → v14

`legacy_v13_validator.gd` 使用哈希固定 profile、私有旧 fishing/ecology/core helper。v6–12 先经过固定 v13 转换，绝不走 live Config 链；坏档全验，不因暖缓存或换 header 放行。

v13→14 只把 `fishing_state.version` 从 1 变 2，并添加：
```
bait_policy_start_seq = old.committed_seq + 1
bait_boundary = {validator_version:13, save_id, committed_seq,
                 source_config_hash, source_payload_hash}
```
旧物品、RNG、技能XP、首次known/uncertain/provenance、命令回执、v1 cast context、last7、last_binding 全部保持原字节规范值；旧付过饵但无收益的历史不追认为 0.6，也不追补/退款。

新 context v2 增 `bait:{used,policy_id,wait_multiplier,provisional}`，实际 engine hash 覆盖真实用饵等待与完整新技能 profile。版本与 cutover 必须对应；旧v1只在旧序列范围合法。新档边界为空且从序列2开始；迁移不发动画。原输入文件不写，另存新档才生成14。

检查和摘要不是数字签名，目的在于拒绝单字段矛盾/错误版本/错档身份，不宣称能防止完整协调的离线改档。

## 可复验范围与调校证据

- `test_fishing_precision.gd`：严格类型、阶段/预告、真假疲惫、每窗一次、全松重武装、reset、大delta、失败优先、未启用时与私有旧core逐步等价。
- `test_fishing_profiles.gd`：九鱼×4固定seed×单键/精准/200ms延迟策略，加三种风险策略，111 场真实引擎搏鱼。是自动控制器，不是人类易用性测试。
- `test_game_fishing_bait.gd`：实物扣饵/WAIT收益、同seed同鱼、回放、取消、无饵、满包恢复与坏档保活动。
- `test_game_fishing_bait_migration.gd`：真实旧13无饵/有饵/未捕获/退休/付费48格恢复档，精确历史和公开回放、切换后新profile、坏边界保活动。
- 固定13 reader 自带25旧链字节黄金对照及原冻结引擎差分。原13 `public_result` 是即时浮点值，回放期望使用原 authoritative stored receipt 的精确公开投影，不混同未持久化双精度。

调校最初所有鱼都4.17秒/只见1技，已保留失败目标证据而非宣称“配置多就能体验”。最终安全单键脚本：1★4.17秒/1技，2★7.69秒/2技，3★13.39秒/3技，5★22.25秒/5技；精准5★10.41秒/4技。150–250ms延迟参考组在最高难出现实际错按成本，250ms约17.11秒/5技。它们不模拟人的理解/视觉辨认，不能替代真实GUI验收。错误方向、不松线、持续放线仍能失败。

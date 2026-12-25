# 日常邮件主程序接入指南 V1.3

## 1. 资料与实现边界

载入`data/daily_mail_catalog.json`，用`data/daily_mail.schema.json`校验结构，用`validate_daily_mail.py`校验本批引用/覆盖/资源合同。`daily_mail_identity_lock.json`固定56个ID；`daily_mail_resource_lock.json`固定本批附件和委托目标。原`data/dialogues.json`仍是3261条节日对白，日常信不混入其数量或选择池。

所有新数据的`runtime_enabled`为false。Schema校验的是这份未接入交接数据，不能仅把false改成true就上线：生产项目须写适配、配置版本与对应部署schema，并逐项通过游戏验收。文件内条件是声明式合同，不是让运行时eval一段表达式。

目前工程的`session.command(action,args)`已有拆信、学配方、委托等事务入口；静态审计见`sources/日常邮件审计/recipe_and_engine_audit.json`。该工程正有并行改动，行号是2026-11-02审计快照，接入前比对代码锚点和SHA256。原工程旧NPC显示名和旧地图不作为本包人物及地图映射。

## 2. 必须提供的宿主能力

下面是新增逻辑合同名，不表示工程已有同名API。

| 能力键 | 输入与权威结果 | 未就绪处理 |
|---|---|---|
| `mail.full_body_and_receipts` | 56人稳定ID、全文/署名、快照收件记录、归档、阅读状态与持久化队列 | 全部新信暂缓 |
| `mail.item_attachment` | 真实物品ID、普通品质整份附件、背包容量、原子发物/回执 | 礼物和配方暂缓 |
| `mail.recipe_copy_repurchase` | 全部储物/待领/待出货查找、已知配方、实时出货价、补买事务 | 配方暂缓，避免丢失后无恢复路 |
| `mail.social_visit` | 地图功能位、路径可达、双方日程、实际预约锁、会面脚本与结束回调 | 邀请暂缓 |
| `mail.ordinary_commission` | 无期限普通委托、共同容量、精确物品交付、一次结算、取消再接 | 请求信暂缓 |

NPC、友情、现行关系、剧情、心愿、背包、经济、日历分别由现有权威服务提供事实。邮件只存通信及对应新普通会面回执；不能自行拥有第二份友情/配偶/剧情账本。

## 3. 条件操作表

`conditions.all`全部为真才合格；null/未知/接口缺失均不放行。排队时与投递时检查；动作执行另验。每条操作只接受已定义字段。

| op | 主要字段 | 实际检查 |
|---|---|---|
| `adapter_ready` | capability | 宿主对应能力确实部署并通过入口检查 |
| `npc_met` | npc_id | 真实初见记录，不靠信件自建 |
| `hearts_at_least` | npc_id,value | 当前心级；不是恋爱/剧情推断 |
| `mail_not_delivered` | mail_id | 新目录稳定键未投递，跨年不重置 |
| `location_ready` | binding_id | 实际地图、显示名、双方站位、路径与公共性齐备 |
| `npc_available_window` | npc_id | 经排期查到可约窗口，避开节日和其他剧情锁 |
| `open_invites_below` | value | 全存档未解决普通邀请数小于3 |
| `recipe_not_known` | recipe_id | 料理权威表尚未学习 |
| `recipe_page_not_owned_or_pending` | recipe_id | 所有自有储物、待领物、待出货中无该纸 |
| `commission_offerable` | commission_id | 新委托eligible、未完成、来源可达和交付绑定可用；不要求现在已持物 |
| `commission_reward_settled` | commission_id | 扣物和报酬事务已经成功提交 |
| `service_trigger` | trigger | 匹配`service_triggers`全部事实；首次发生后持久化 |
| `normal_item_has_reachable_source` | item_id | 当前存在正常品质可达来源，不只是在物品表里登记 |
| `commission_not_completed` | commission_id | 对应一次性普通委托未成功结算 |

已排生活信/礼物临时低于心级继续等待；配方已知、委托已完成等永久解决的候选标suppressed并记原因。说明触发有时效性质，首次事实满足即保存pending事实，不因为玩家晚读而丢失；新档欢迎仅新档，不能在旧档触发。

## 4. 统一存档合同

建议一个`daily_mail`命名空间，字段如下；引擎保存版本号由主程序分配，不能复用源工程已有版本号：

```json
{
  "module_version": 1,
  "activated_game_day": 42,
  "queue": {},
  "instances": {},
  "delivery_budget_by_day": {},
  "last_sender_delivery_day": {},
  "visit_receipts": {},
  "commission_receipts": {},
  "purchase_receipts": {},
  "migration_receipt": null
}
```

`42`只是存档字段示例，不是发送日配置。单封实例至少保存：mail_id、definition_version、instance_id、queued_at、delivered_at、正文/标题/署名/解析后的显示参数快照、渠道、read_at、archived、各附件claim_state和事务号、action目标引用。历史信文只显示旧日期，不因新关系或新版文案被重写；行动则查询当前权威状态。

`recipe_recovery`的每次补买用新的持久化动作nonce，有成功回执就返回同一结果。不能复用免费领取键，也不能清除原claimed。购买价若低于当前出货价则暂停该报价并记录配置问题；满包/扣款失败不产生半份交易。

## 5. 状态机与事务

完整声明见JSON的`state_transitions`。队列→送达、未读→已读、归档、附件领取、邀约、委托彼此独立。

- 阅读只写read_at。读完退出仍保有未领附件。
- 发附件须一次提交库存增量和领取回执；校验失败不写claimed。
- 邀约接受时预约日程。实际到场后，玩家选“聊一会儿”，播放并确认finish才写completed；退出、中断或失约可另约。
- 普通委托接受/取消独立于邮件阅读；active交物只有扣物、金币和completed一起提交才成功。随后排感谢信，失败时没有感谢候选。
- 重放已成功动作返回旧回执，不能重复扣物、发物或加钱。存档崩溃恢复必须由宿主事务层覆盖，离线内容检查无法替代这项游戏测试。

## 6. 可替换地图与排期

本包56个`location_bindings`全为未绑定候选。程序通过另一个项目映射表将它们绑定到正式地图；禁止从人物职业猜某个现有地名、把旧坐标复制成最终地图，或把null改成(0,0)偷偷运行。

投递普通邀请时先提供一个真实可用的候选窗口与场地显示名；未接受不占演员。确认接受时再原子预约，若被其他场景抢先占用，则展示“重新约定”，不声称玩家爽约。重约只更新行动安排，原信历史文本保留并附新预约卡。

儿童和青少年必须白天公共区域；不是新增监护人审批小游戏。天气使候选不可用时另约，不随意转为夜晚/私人住所。当前配偶是否在农场、节日全员出席、NPC本职作息全部交给主排期协调。

## 7. 接入顺序

1. 保留原NPC V4.1、节日V1.2和现有邮件，建立显式身份与旧档映射。
2. 先实现全文、收件快照、归档和节流，启用无行动生活信与适用说明。
3. 实现独立附件事务、跨来源配方去重和补买恢复，再启用礼物/配方。
4. 绑定公共功能位、日程预约和会面回调，再启用邀请。
5. 接入独立无期限普通委托及共享3单容量，验证交付事务，再启用请求/感谢。
6. 执行所有游戏验收用例，完成经济与体验调参，生产配置和schema单独升级。

不得把本包的逻辑动作直接作为旧session.command的action字符串调用。逐一写适配表，对原有学习/经济/存档事务复用时核对参数；现有委托期限逻辑需要明确分型，不用极大天数假装无期限。

## 8. 校验与保留说明

`python validate.py`运行原节日校验；`python validate_daily_mail.py`运行日常内容静态校验。`DAILY_MAIL_VALIDATION.json`仅证明内容/结构/引用符合合同。`data/mail_acceptance_cases.json`和第15号清单中的游戏测试仍待执行。

`PACKAGE_MANIFEST.json`列出包内文件SHA256（清单本身不自列）。原V1.2清单移存`sources/历史交接清单/PACKAGE_MANIFEST_V1.2.json`。源NPC文件和旧3261条节日对白保持原字节内容；本次变更只新增日常模块与入口说明。

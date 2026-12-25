# NPC邮件主程序接入指南 V1.4

## 1. 唯一加载入口与数据边界

以`data/mail_runtime_index.json`为入口，只加载其`load_files`列出的基础目录141封和扩展目录1888封，跨目录邮件ID必须唯一，共2029封。两份目录是当前权威定义；第20号总册为可读副本。

用`daily_mail.schema.json`及`mail_expansion.schema.json`校验，再运行`validate_mail_v14.py`做原ZIP比对、覆盖和引用校验。`mail_source_links.json`包含原56人索引、370心愿与370事件原始对象、原口吻样例；它是来源锁，不是已实现任务表。

`sources/历史邮件方案_V1.3/`只供追溯，禁止自动加载。`mail_retirement_map.json`列明退役的12新委托ID及25旧邮件ID；其中24封被撤回，1封说明以新的`mail.daily.notice.wish_tip`替换。

所有新数据`runtime_enabled=false`，schema也校验未启用状态。部署时主程序应建立已映射生产配置、版本与相应生产schema，不能只替换false就称为实现完成。

## 2. 基础模块

基础目录继续保留完整正文与收件回执、独立领附件、配方补买、普通闲聊邀约；`commissions`必须为空。需要：

| 能力 | 必须具备 |
|---|---|
| `mail.full_body_and_receipts` | 56稳定NPC身份、正文/署名/快照、归档、读状态、持久化队列 |
| `mail.item_attachment` | 物品与品质有效性、容量预检、库存和领取回执原子提交 |
| `mail.recipe_copy_repurchase` | 全储物/待领/待出货查重、真实已知配方、经济报价、购买事务 |
| `mail.social_visit` | 56中性会面、公共候选功能位、排期预约、实际到场和完成回调 |

上述是逻辑能力名，工程并不已存在同名函数。源工程使用`session.command(action,args)`的情况见日常邮件审计快照；接入时重查所属代码，不把JSON声明动作原样当现有command调用。

## 3. 新增原心愿通知适配

`mail.original_wish_notifications`应读取原心愿权威对象，不创建`mailquest`或复制一份任务。

最小返回值需要：wish_id、owner_npc_id、state（locked/available/active/completed等原状态的明确映射）、原目标是否可执行、实际关系分支、接受日或unknown、真实完成回执与完成日。`required_heart`和`unlock_to_heart`仍由原心愿/好感系统处理。

原`unpartnered`解释为与该NPC的关系，而非NPC本人婚姻或玩家在全村无配偶；`must_match_npc`是匹配当前发信人配偶身份的语义占位，不是真实ID。原条件原样保存。婚后补做早期心愿仅接受原系统显式授权的分支，邮件不得自动把unpartnered改成any。

扩展条件：

| op | 判定 |
|---|---|
| `original_wish_runtime_mapped` | 真实目标、进度、合法交付/互动均已映射，原大纲本身不够 |
| `source_wish_state` | 同一原wish_id的当前状态符合请求/提醒/感谢阶段 |
| `source_wish_mail_context_valid` | 当前发信语境和原关系分支合法；完成感谢不倒退任务状态 |
| `original_wish_active_days_at_least` | 原接受日起满7日；接受日未知按启用后观察基线，不编日期 |
| `wish_reminders_enabled` | 玩家愿意收到这一类提醒 |
| `known_completion_after_activation` | 启用后确实观察到完成回执，不从心级或事件已看推断 |

`open_original_wish`只打开原心愿详情/对应现有入口。接取、选择、交付、奖励全部仍由原心愿接口负责，邮件没有新增“接受小委托”按钮。请求晚到时如已接/已完成，取消未投递实例；已送出的信保留原文，按钮显示当前状态。

## 4. 原剧情邀请适配

`mail.original_story_invitation`须向原事件系统取得一个一致的ready快照：原事件ID、owner、未看状态、前置顺序、实际关系、真实共享事实和晚看分支、原开场动机是否成立、演员可用、脚本资源存在、合法场景/时间/可达路径。

原事件邀请条件为`source_event_ready`、`source_event_unseen`、`source_event_context_valid`、`event_location_bound`。这些不同检查可以由一个权威快照提供，但不能分别读取互相矛盾的帧后直接发送。

370个`mail_event_location.*`只指向原场景的绑定入口，地图ID、坐标、角色站位、路径、窗口均为null候选。不能凭职业猜地名，不能把null变成(0,0)，不能用信件重写事件场景。儿童相关场景须核验原场景的适龄公共/家庭日常语境，不变成成人私密约会；源演员和关系不擅自增删。

投递前将`{event_place}`、`{event_window}`解析为已核验的场景显示名和游戏日历窗口，快照保存原文。未接受提议不强锁NPC；点击`open_original_event_arrangement`进入原服务，确认时再原子预约。演员被节日/其他事件占用或窗口失效，提供更新安排卡，不再寄一封，也不标记原事件seen。`defer_original_event_invitation`只是稍后查看，不是永久放弃剧情。

原触发入口独立存在。邮件可被全程忽略，玩家仍可按原规则看到剧情；不能用“已收到邀请”新增一个原事件前置。

## 5. 关系与日期条件

| op | 来源与含义 |
|---|---|
| `actual_sender_relationship` | 与发信NPC的真实当前dating或married关系；不用心数代替 |
| `current_spouse_is` | 当前配偶ID确实等于发信人 |
| `farm_cohabitation_active` | 婚后农场同住已实际生效，不是原家探访状态 |
| `relationship_age_days_at_least` | 可靠关系建立日，或旧档启用后的观察基线 |
| `previous_mail_delivered_days_at_least` | 同关系组第一封已投递至少7日，不要求已读 |
| `current_season_is` | 游戏当前季节；不使用现实月份 |
| `not_delivered_in_game_year` | 同季节定义今年未送，按实例键跨读档去重 |
| `farm_residency_year_is` | 当前农场居住年2/3；由主日历核验，不能把全世界纪年直接代入 |
| `hearts_at_least` | 生活类友情资格2心，与恋爱身份无关 |
| `definition_not_delivered` | 一次性定义跨年不重置 |

所有未知操作或未知事实拒绝放行并记录可定位诊断。机器数据两种条件容器均为AND：基础`conditions.all`、扩展`qualification.all`；接口统一时做显式映射，不把未知条件丢掉。

## 6. 邮件状态与持久化

保留原V1.3读、归档、附件、普通会面状态。V1.4新增的是来源引用、可重复季节实例和退役映射，不新增原剧情/心愿的平行进度账本。

最小实例：稳定mail_id、definition_version、instance_key、first_eligible_day、queued_at、delivered_at、文本/标题/署名/解析参数快照、channel、read_at、archived、逐附件回执、source_ref、投递时source_revision/branch_id。

季节实例键=`mail_id/{game_year}`；其他新信为mail_id。全局队列预算、同人冷却、送达回执与存档提交一致，重复刷新同一天不会多发。跨季未送的季节实例移出当前队列，下次同季再构造对应年实例；年度第2/3年信错过本年不补发错误年份内容。

关系变更后旧信不重写，待投递内容重筛，过时行动重验。离婚不能让历史信消失，也不能凭一封旧婚后信触发新的共同生活剧情。阅读只记read_at，不写好感、心愿门槛、亲密选项、共享事实或event_seen。

## 7. 旧档与退役方案

升级保存模块版本、启用日、已有邮件回执和来源事实基线。不要把当前高心数反推为370心愿/事件都完成，未知奖励历史不补发。新目录合格内容分日排队，不能一次塞给玩家数百封。

旧V1.3自拟委托已被用户撤回。当前可用目录没有12个任务定义和24封相关信。若主程序从未实现过，不需要改任何游戏存档；本会话即未实施。若其他地方曾试导入，应显式处理旧ID，停止后续投递，并由主程序保留历史结算记录；不得反扣已结算金币、重置真实心愿或把两个任务并成一个。

## 8. 实施与验收顺序

1. 加载身份/来源锁与退役列表，合并两个可用目录，校验2029个唯一ID和370×3/370目标覆盖。
2. 先做好统一正文、快照、归档、节流和存档，保留原基础附件和邀约事务合同。
3. 接当前关系、同住、季节与居住年份，开放生活及关系信；不依赖370剧情实现。
4. 原心愿每完成一个玩法映射，开放其3封通知；不为凑覆盖虚构可执行目标。
5. 原事件每完成一个可播放脚本和真实ready分支，再开放对应邀请。
6. 在实际引擎执行`mail_v14_acceptance_cases.json`，验证满包、读档、跨年、关系变化、演员锁、改约、来源进度与无重复奖励；再进行频率和体验调参。

离线schema/引用/覆盖通过，只证明交接内容一致。当前引擎、正式地图、存档迁移和30项运行用例均未执行，不应把文本数量当作游戏功能数量。

# 秋丰收祭

`festival.autumn_harvest`｜设计提案 V1.1，尚未接入引擎。

把一季劳动摆到桌上；评比有明确标准，共享餐桌不分高低。奖项不等于对玩家农业能力的永久评级。

## 1. 基本排期与全员出席

候选日期：autumn / 8；候选开放 09:00，报名截止 12:00，散场 17:00。日期时间均可改。主持：藤野宗平（`npc.fujino_sohei`）。

**56人全部到场，参加核心活动的只是子集。** 普通日程在节日开放期间由出席配置覆盖；恋爱、好感和职业不影响到场。未参与核心活动的NPC在观众区、休息区或自由交流区，不能只在名单中出现而实际缺席。

## 2. 可执行流程

| 步骤 | 玩家／NPC行为 | 完成与推进 |
|---|---|---|
| 入场看展 | 浏览NPC样品，阅读评比标准；可只看不交物。 | explicit_player_continue_or_subsystem_completion |
| 送展 | 从现有背包选择1份自种可展示作物；预览分数与奖项，确认后锁定这一份。 | explicit_player_continue_or_subsystem_completion |
| 截止封榜 | 锁定提交条目和NPC成绩；取消提交需在截止前，返还原物。 | explicit_player_continue_or_subsystem_completion |
| 评审 | 逐项展示分值来源，玩家可跳过演出但不能重掷品质。 | explicit_player_continue_or_subsystem_completion |
| 共享饭桌 | 选择最想听的种植经历；不上交作物也能入席，食物仅画面。 | explicit_player_continue_or_subsystem_completion |
| 结果归还 | 释放并返还展品，授予档位收藏与年度名次记录，允许继续聊天。 | explicit_player_continue_or_subsystem_completion |

## 3. 玩法、判定与操作

1. 只使用现有作物类别和品质映射；自种来源无法验证的旧物标可展示不参评，不能凭名称猜来源。
2. 评分Q(0..3品质档)×20 + S(本季收获且可验证=1，否则0)×20 + P(自种来源可验证=1，否则0)×20，总分0..100。这是待平衡的新节日提案，不改作物价格。
3. 提交界面列出每项分数与缺失信息；价格、稀有度和成本不计入，避免最贵物品必胜。
4. 一份占用不是消费：保存instance_id、原数量与品质快照。提交截止前可撤回换一次；截止后不能出售、烹饪或重复提交锁定份额。
5. NPC候选仁、澄江、实、梓的展品从合法作物列表固定seed生成；同分并列名次，显示名次=1+严格高于自己的NPC数量。
6. 奖励档按分数：80以上金穗，50—79银穗，其余参与；缺来源只展示不给竞技档。全民餐桌和纪念页始终可得。

所有数值为本轮可测试提案；缺适配时不能把说明文字当成已有功能。操作以移动、互动、确认、取消为抽象动作，键位交给现有输入系统。

## 4. 观赏演出

| 片段 | 建议秒数 | 动作与镜头内容 |
|---|---|---|
| 展台巡看 | 35 | 镜头看不同形状作物，仁先夸筐又自己笑；无永久优劣标签。 |
| 公开评审 | 40 | 展示可验证字段，评审只谈这一份展品。 |
| 分席开餐 | 30 | 家人朋友自由落座，用动作回应；玩家主动交谈才开文字。 |

演出可逐段跳过；所有镜头、动画、音频资源未绑定，实际画面仍待制作。正式事件内允许必要文字对白，普通村民间闲聊只用动作与表情。

## 5. 重点角色与关系

| NPC | 本场职责 |
|---|---|
| 田所仁 | 参评农户 |
| 田所澄江 | 参评与分拣展示 |
| 松原恒介 | 展签物资 |
| 松原纪子 | 展台陈列 |
| 松原晴人 | 介绍员 |
| 松原莉央 | 登记协作 |
| 花井庄吾 | 餐桌演出 |
| 三枝航 | 结果复核 |
| 藤野宗平 | 主持人 |

其余角色全员在场，详见本章末56人出席表。儿童／青少年不进入恋爱或单独约会候选。已婚对象只对当前配偶说婚后句；不是按高心数判断。五组既定暧昧遵循原资料，进入玩家确认关系后转友情，不新增嫉妒系统。

## 6. 全部本场已写对白

| 稳定文本ID | 说话者 | 触发 | 硬条件 | 文本 |
|---|---|---|---|---|
| festival.autumn_harvest.text.001 | 藤野宗平 | welcome | {} | 摆到桌上的都是这一季的心意。没有展品，也有你的座位。 |
| festival.autumn_harvest.text.002 | 藤野宗平 | rules | {} | 评分先给你看清，展后原样归还。愿意送展再确认。 |
| festival.autumn_harvest.text.003 | 藤野宗平 | start | {} | 展签封好了。现在按写好的标准，一份份看。 |
| festival.autumn_harvest.text.004 | 藤野宗平 | result | {} | 你的展品得了{score}分，名次是{rank_label}。来，听听每项怎么算的。 |
| festival.autumn_harvest.text.005 | 藤野宗平 | close | {} | 饭桌还开着。今天的热闹不止在奖牌上。 |
| festival.autumn_harvest.text.006 | 藤野宗平 | decline | {} | 不参加也没关系，随意看看。 |
| festival.autumn_harvest.text.007 | 藤野宗平 | late | {} | 正式报名已经结束了。你还可以留下看后面的活动。 |
| festival.autumn_harvest.text.008 | 藤野宗平 | repeat_year | {} | 今年也来了。规则在这里，先看一看再决定。 |
| festival.autumn_harvest.text.009 | 系统 | leave_confirm | {} | 要结束这次节日活动吗？未完成的正式项目将按退出处理；已取得的结果和待领物会保留。 |
| festival.autumn_harvest.text.010 | 系统 | skip_show_confirm | {} | 跳过这一段演出？不会替你选择亲密回应，也不会自动赢得比赛。 |
| festival.autumn_harvest.text.012 | 田所仁 | pre | {} | 今年这一筐我挺得意。也得承认，天气帮了不少忙。 |
| festival.autumn_harvest.text.013 | 田所仁 | post | {} | 分数是这份作物的，不是整个人的。走，吃饭去。 |
| festival.autumn_harvest.text.014 | 田所澄江 | pre | {} | 我也送了一份，别只写他名字。分拣可是我自己挑的。 |
| festival.autumn_harvest.text.015 | 田所澄江 | post | {} | 好看归好看，我现在更想尝尝桌上那盘。 |
| festival.autumn_harvest.text.016 | 松原恒介 | pre | {} | 展签还可以明年再用。名字那一小条换掉就行。 |
| festival.autumn_harvest.text.017 | 松原纪子 | post | {} | 这次先听你说喜欢哪一份。我不替你把话接完。 |
| festival.autumn_harvest.text.018 | 松原晴人 | pre | {} | 这边每份都有自己的故事。我先挑最短的讲，免得你看不完。 |
| festival.autumn_harvest.text.019 | 松原晴人 | post | {} | 你的那份挺有意思。不是见谁都说，理由我能讲。 |
| festival.autumn_harvest.text.020 | 松原莉央 | pre | {} | 分数先看清。对哪一项有疑问，现在问。 |
| festival.autumn_harvest.text.021 | 松原莉央 | post | {} | 登记完了。你还想再看一圈的话，我也有空。 |
| festival.autumn_harvest.text.022 | 花井庄吾 | post | {} | 没参展也坐下。饭桌不按分数排座。 |
| festival.autumn_harvest.text.023 | 三枝航 | post | {} | 我只核对加分项，不替别人决定该喜欢哪份。 |
| festival.autumn_harvest.text.024 | 松原晴人 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.matsubara_haruto", "required_context_tags": ["companion_present", "not_on_duty"]} | 留了两把椅子，愿意的话一起吃。 |
| festival.autumn_harvest.text.025 | 松原晴人 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.matsubara_haruto", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.matsubara_haruto", "marriage_candidate": true, "adult": true} | 这次不帮你介绍作物了。我想听你今天过得怎么样。 |
| festival.autumn_harvest.text.026 | 松原晴人 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.matsubara_haruto", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.matsubara_haruto", "adult": true} | 回农场前再逛一圈？今天我有话想一路讲给你听。 |
| festival.autumn_harvest.text.027 | 松原晴人 | decline_contact | {"companion_npc_id": "npc.matsubara_haruto", "contact_response": "declined"} | 好，那就这样待着。 |
| festival.autumn_harvest.text.028 | 松原莉央 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.matsubara_rio", "required_context_tags": ["companion_present", "not_on_duty"]} | 还想看哪一桌？我登记完了。 |
| festival.autumn_harvest.text.029 | 松原莉央 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.matsubara_rio", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.matsubara_rio", "marriage_candidate": true, "adult": true} | 这份点心留给你。不是展品，不用写价格。 |
| festival.autumn_harvest.text.030 | 松原莉央 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.matsubara_rio", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.matsubara_rio", "adult": true} | 回家先别急着收拾。我想和你把这盘吃完。 |
| festival.autumn_harvest.text.031 | 松原莉央 | decline_contact | {"companion_npc_id": "npc.matsubara_rio", "contact_response": "declined"} | 好，那就这样待着。 |

同行分支优先级：当前配偶→真实交往对象→普通／好友。基础同行分支已覆盖全部18名成年可婚者，见第14节；不能拿别人的恋人台词替换。牵手等邀请提供“接受／保持这样”两项；跳过或拒绝均不扣好感，只有接受分支写真实接触标记。

## 7. 奖励与年度重复

入席或看展登记首次丰收纪念页；评分档位解锁金/银穗展签收藏，物品展后原样返还。数值奖金默认0，不沿用旧仓库售价×5方案。

本轮默认金币、好感、战斗和生产加成均为0；奖励是纪念收藏提案。收藏登记ID不等于现有物品ID。未映射实体物品时不生成物品。首次与每年奖励账本分开，重复点击不重复发放；未领权益跨年保留。

## 8. 邮件预告

发件人：藤野宗平；前一游戏日早晨发送，同年只发一次。

> **秋丰收祭预告**
>
> {date_label}举办丰收祭。{open_time}开放，{cutoff_time}截止送展。可以带一份自家作物来，评分会先给你看清；没有展品也欢迎来{venue_label}吃饭、听故事。

日期、时间、场地由配置替换，未绑定时不可把占位符直接展示给玩家。修复状态在发送后变化时更新公告，最多追加一次迁场通知。

## 9. 神庙两态与候选地图

| 状态 | 场地规则 |
|---|---|
| ruined | 原候选场地，无惊蛰宫附加活动。 |
| fully_restored | 与荒废状态使用相同活动场地、路线、奖励；不强行加入惊蛰宫。 |

部分修复完全走荒废版本，不新增布置、站位或对白中间态。入口实例锁定场地版本。

| 候选功能空间 | 正式地图ID | 坐标 |
|---|---|---|
| 公共展台候选区 | null | null |
| 评审桌 | null | null |
| 共享餐桌与休息区 | null | null |

候选路线键：`festival.autumn_harvest.route.main`；锚点顺序：festival.autumn_harvest.anchor.venue_1 → festival.autumn_harvest.anchor.stage → festival.autumn_harvest.anchor.result → festival.autumn_harvest.anchor.exit。只表达功能连接需求，不能当作地图已经完成。所有NPC另有独立候选站位键；空间不足就调整配置和分区，不删减出席者。

## 10. 状态机与存档

本场使用 `common_rules.json` 的完整转移表：`SCHEDULED → OPEN → PREPARED → ACTIVE → RESULT → SOCIAL → CLOSED`；只观赏走 `OPEN → SOCIAL`，整场不来为 `SKIPPED`，不可恢复技术错误为 `CANCELLED`。

本场核心控制器：`produce_exhibition`；步骤指针从 `festival.autumn_harvest.step.01` 开始，按上表推进。正式结果只由玩法完成／主动弃权／计时结束回调提交，不能由播放一句对白产生。

保存年度实例、场地快照、56人分工、阶段、正式次数、随机状态、玩法输入、同行与真实接触、展示进度、奖励和退还账本。具体字段与异常恢复见接入指南；保存时机服从主程序，不擅自加即时磁盘存档。

## 11. 本场特殊边界

- 背包满时原物与奖励分别入可靠待领账本，不能落地消失；原物与奖励不同事务键。
- 作物映射或来源字段缺失时禁止正式参评并说明，可走免费展览；不得补写采收时间。
- 无作物、第一年新手、歉收均可完整入席；节日不授予作物成熟、天气改变或未来丰收。

另适用总规则中迟到、背包满、存读档、失焦、跨年、关系变化、离场再入及全员到场边界。

## 12. 完整56人出席与对白覆盖

| 稳定NPC ID | 姓名 | 岗位／活动 | 基础节日对白 |
|---|---|---|---|
| npc.asakura_masaomi | 朝仓正臣 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.asakura_nao | 朝仓直央 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.asakura_chinatsu | 朝仓千夏 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kuze_moriichi | 久世守一 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kuze_kozumi | 久世小澄 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.fujino_sohei | 藤野宗平 | 主持人 | 活动前、活动后均已写 |
| npc.fujino_harue | 藤野春枝 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_kosuke | 松原恒介 | 展签物资 | 活动前、活动后均已写 |
| npc.matsubara_noriko | 松原纪子 | 展台陈列 | 活动前、活动后均已写 |
| npc.matsubara_haruto | 松原晴人 | 介绍员 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_rio | 松原莉央 | 登记协作 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_yota | 松原叶太 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_shogo | 花井庄吾 | 餐桌演出 | 活动前、活动后均已写 |
| npc.hanai_kano | 花井佳乃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_yui | 花井结衣 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hanai_yu | 花井悠 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_shugo | 水泽修吾 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_nao | 水泽奈绪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_toru | 水泽透 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kashiwagi_nobuhiko | 柏木信彦 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kashiwagi_miki | 柏木美纪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kashiwagi_saho | 柏木纱穗 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kashiwagi_suzu | 柏木铃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kurokawa_genzo | 黑川源藏 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kurokawa_suzune | 黑川铃音 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.katagiri_gaku | 片桐岳 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.morita_tetsuo | 森田哲夫 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.morita_fumie | 森田文枝 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.morita_maho | 森田真帆 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hamano_shokichi | 滨野庄吉 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hamano_minato | 滨野凑 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hamano_konagi | 滨野小凪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_seiichi | 早濑诚一 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_azusa | 早濑梓 | 核心活动候选参加者（原职业不变） | 活动前、活动后均已写 |
| npc.hayase_itsuki | 早濑树 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_jin | 田所仁 | 参评农户 | 活动前、活动后均已写 |
| npc.tadokoro_sumie | 田所澄江 | 参评与分拣展示 | 活动前、活动后均已写 |
| npc.tadokoro_hiyori | 田所日和 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_saya | 织部沙耶 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_anzu | 织部杏 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tachibana_yuma | 橘悠真 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.sakaki_reiji | 榊怜司 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.katayama_tatsuo | 片山辰夫 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.katayama_fumi | 片山文 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saeki_shiro | 佐伯史郎 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nanjo_ritsu | 南条律 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.urata_iwao | 浦田岩男 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.urata_minoru | 浦田实 | 核心活动候选参加者（原职业不变） | 活动前、活动后均已写 |
| npc.takahashi_yuki | 高桥由纪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_osamu | 高桥修 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saegusa_toshi | 三枝登志 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saegusa_wataru | 三枝航 | 结果复核 | 活动前、活动后均已写 |
| npc.nomura_keisuke | 野村圭介 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_miho | 野村美穗 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_momo | 野村桃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kuno_saku | 久野朔 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |

出席56/56；活动前56/56、活动后56/56。18名成年可婚者每人均有普通同行、交往、婚后三分支。原主持和特殊节点文本保留。

## 13. 明确的指令、守卫与效果

以下为控制器实现合同，不是已有API；不得执行其中的描述文本。

|步骤|输入事件|通过条件|效果|
|---|---|---|---|
|入场看展|view_exhibit|player_confirms_viewing|mark_participation|
|送展|submit_item|source_quality_category_valid|reserve_one_item_unit|
|截止封榜|lock_entry|cutoff_reached_or_player_confirms|freeze_entry_and_npc_scores|
|评审|judge|score_formula_computed|commit_rank_and_entitlements|
|共享饭桌|join_table|player_accepts_or_skips|record_table_choice_no_inventory_change|
|结果归还|return_entry|result_committed|enqueue_original_item_return_once|

候选结果时刻：16:00；候选散场：17:00。预留一小时自由交流，保障玩家能找到未参赛NPC；实际时间仍可配置。

天气备选：雨天使用候选有顶展区/餐桌区，56人站位整体替换，展品评分不变。

## 14. V1.1新增：全员节日对白与完整同行关系

所有句子按原人物性格逐人编写，不套用同一人的口气。活动后句要求NPC实际经历本场主节目或对应天气替代版本；不要求玩家参赛，不默认玩家获胜。同行句需真实同处、已选择该对象且非值班，普通同行不是告白。

### 朝仓正臣｜`npc.asakura_masaomi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.asakura_masaomi.pre | 展台的每一份都有人照看过。先听制作者怎么介绍，比急着替它取个好名字妥当。 |
| 活动后 | festival.autumn_harvest.text.asakura_masaomi.post | 人们说起收获时，不只有得意的事。愿意把不顺的一段也讲出来，很难得。 |

### 朝仓直央｜`npc.asakura_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.asakura_nao.pre | 若把最好看的放在眼前，我也会先看它。不过那是吸引目光，未必就是评审标准。 |
| 活动后 | festival.autumn_harvest.text.asakura_nao.post | 有人的介绍比展签有趣。我听得很认真，暂时没有打算把他们的话变成棋局。 |
| 普通／好友同行 | festival.autumn_harvest.text.asakura_nao.friend | 你先说喜欢哪份，我再说。否则我把理由讲得太周全，容易抢了你的答案。 |
| 真实交往同行 | festival.autumn_harvest.text.asakura_nao.dating | 这次想陪你慢慢看，不替你安排最值得看的顺序。你选，我也会说自己的想法。 |
| 当前配偶同行 | festival.autumn_harvest.text.asakura_nao.married | 今天不把我们的安排列成两种选项了。你想看哪一桌就说，我也会直接说自己想看什么。 |

### 朝仓千夏｜`npc.asakura_chinatsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.asakura_chinatsu.pre | 我差点想给作物都画上表情。放心，真展品不乱动，在脑袋里画就够了。 |
| 活动后 | festival.autumn_harvest.text.asakura_chinatsu.post | 你猜我最想给哪份配台词？别急，我这次不把你的答案当成笑话。 |
| 普通／好友同行 | festival.autumn_harvest.text.asakura_chinatsu.friend | 要不要给展品想个有趣的外号？只在我们聊天时说，不去改人家的牌子。 |
| 真实交往同行 | festival.autumn_harvest.text.asakura_chinatsu.dating | 你看展品时这么认真，我倒想安静一点陪着。放心，这句没有预备好的包袱。 |
| 当前配偶同行 | festival.autumn_harvest.text.asakura_chinatsu.married | 要不要各挑一份最喜欢的？先说好，我不会趁你转头偷换答案。难得这么老实，得记着。 |

### 久世守一｜`npc.kuze_moriichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.kuze_moriichi.pre | 有收成拿来展，我就来看。若只剩故事能讲，老头子也有耳朵，不挑的。 |
| 活动后 | festival.autumn_harvest.text.kuze_moriichi.post | 听了一圈种地的经验，我最记得的却是大家什么时候歇下来吃饭。这个也重要。 |

### 久世小澄｜`npc.kuze_kozumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.kuze_kozumi.pre | 别人珍惜的东西，不一定要长成最漂亮的样子。看展时先别替人说可惜。 |
| 活动后 | festival.autumn_harvest.text.kuze_kozumi.post | 愿意讲自己怎么照看的，比只报个分数好听。我今天想记住的是这些细节。 |
| 普通／好友同行 | festival.autumn_harvest.text.kuze_kozumi.friend | 你要问我的看法，就先别替我猜。我会说喜欢哪份，也会说不喜欢哪种摆法。 |
| 真实交往同行 | festival.autumn_harvest.text.kuze_kozumi.dating | 今天不用一直替我找想做的事。和你一起看一圈，本来就是我想选的。 |
| 当前配偶同行 | festival.autumn_harvest.text.kuze_kozumi.married | 今天听人讲收获，我也有些想讲的小事。不用先问我是不是有烦恼，就是想告诉你。 |

### 藤野宗平｜`npc.fujino_sohei`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.fujino_sohei.pre | 今年的标题本来还想再写大一点。看看展台，我觉得把每个人的名字写清更要紧。 |
| 活动后 | festival.autumn_harvest.text.fujino_sohei.post | 今天有参展的，也有只来吃饭的，都把这里坐热闹了。这份热闹，名单上得一起算。 |

### 藤野春枝｜`npc.fujino_harue`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.fujino_harue.pre | 我想听听不同人怎么过这一季。若他们不愿讲辛苦，也不必非问出一段苦故事。 |
| 活动后 | festival.autumn_harvest.text.fujino_harue.post | 听得开心就多坐一会儿。没必要每次参加节日，都带着一句有用的话回家。 |

### 松原恒介｜`npc.matsubara_kosuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.matsubara_kosuke.pre | 展签的纸够用了。只换写名字的部分，明年还能接着摆，整张扔掉可惜。 |
| 活动后 | festival.autumn_harvest.text.matsubara_kosuke.post | 这些东西看着让人想买，不过今天的展品不是我店里的货，我可不能替人开价。 |

### 松原纪子｜`npc.matsubara_noriko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.matsubara_noriko.pre | 我在排展台。哪份放得高一点好看，还得问问站在前面的人看不看得见。 |
| 活动后 | festival.autumn_harvest.text.matsubara_noriko.post | 总想替人把说明说得更顺，后来忍住了。自己种出来的东西，还是本人讲最有劲。 |

### 松原晴人｜`npc.matsubara_haruto`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.matsubara_haruto.pre | 你想先听短介绍还是慢慢看？我可以讲得热闹一点，但不会替作物编身世。 |
| 活动后 | festival.autumn_harvest.text.matsubara_haruto.post | 今天嘴没闲着，却有几段故事是我只顾听，忘了接话。这样也挺新鲜。 |
| 普通／好友同行 | festival.autumn_harvest.text.matsubara_haruto.friend | 我的介绍听一半也行，另一半留给展品主人。他们比我知道得仔细。 |
| 真实交往同行 | festival.autumn_harvest.text.matsubara_haruto.dating | 今天夸展品的话说得太多了，见到你反而想说得简单一点：想陪你逛。 |
| 当前配偶同行 | festival.autumn_harvest.text.matsubara_haruto.married | 平常说话总想着把场面接住，跟你逛的时候倒想少管一点。咱们自己的话慢慢说就够了。 |

### 松原莉央｜`npc.matsubara_rio`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.matsubara_rio.pre | 登记前把来源和品质核对好，后面就省得争。看不懂哪一栏，直接问。 |
| 活动后 | festival.autumn_harvest.text.matsubara_rio.post | 名字和分项都记清了。你若只是想说哪份好看，那就不用来找评分理由。 |
| 普通／好友同行 | festival.autumn_harvest.text.matsubara_rio.friend | 喜欢就说喜欢，不用先想这理由够不够专业。我也不打算给你的眼光打分。 |
| 真实交往同行 | festival.autumn_harvest.text.matsubara_rio.dating | 今天我想和你慢慢看。先把登记的口气收起来，免得你还以为我在办公。 |
| 当前配偶同行 | festival.autumn_harvest.text.matsubara_rio.married | 我知道自己又在看展签的账目了。现在先收住，你挑下一桌，我也想跟着你的兴趣看一次。 |

### 松原叶太｜`npc.matsubara_yota`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.matsubara_yota.pre | 我想给每个筐起个队名！不过先问主人，不能一张嘴就把人家的名字改了。 |
| 活动后 | festival.autumn_harvest.text.matsubara_yota.post | 作物队伍没有一起出发，大家却说了好多田里的事。我这个队长也得先听听。 |

### 花井庄吾｜`npc.hanai_shogo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.hanai_shogo.pre | 看完展再来饭桌边。作物摆得好不好看是一回事，大家坐下想吃什么是另一回事。 |
| 活动后 | festival.autumn_harvest.text.hanai_shogo.post | 一顿饭能引出好多种做法。我不一定全照着做，但听到新点子，总想记一下。 |

### 花井佳乃｜`npc.hanai_kano`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.hanai_kano.pre | 今天谁和谁同桌我都不替他们下结论。先吃饭，要聊天的人自己会开口。 |
| 活动后 | festival.autumn_harvest.text.hanai_kano.post | 餐桌边的热闹比我预想的还多。好，这次不说是谁跟谁聊得特别久。 |

### 花井结衣｜`npc.hanai_yui`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.hanai_yui.pre | 我看到作物就开始想菜名。可今天先听人说怎么种，不然又要把两种介绍混一块了。 |
| 活动后 | festival.autumn_harvest.text.hanai_yui.post | 听完这些故事，再吃平常的饭菜也有点不一样。脑子里的新菜名已经排起队了。 |
| 普通／好友同行 | festival.autumn_harvest.text.hanai_yui.friend | 一起看看吧。你说想看外形，我就先不把话题绕回怎么吃，尽量。 |
| 真实交往同行 | festival.autumn_harvest.text.hanai_yui.dating | 和你看同一桌东西，总会多想出一点别的。这种绕来绕去的聊天，我很喜欢。 |
| 当前配偶同行 | festival.autumn_harvest.text.hanai_yui.married | 我又想出一个菜名，先只讲给你听。笑也行，今天我们不是来给菜单开会的。 |

### 花井悠｜`npc.hanai_yu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.hanai_yu.pre | 我今天先看展，帮忙的事等叫到我再做。总在数自己端了几个盘子，也会漏看。 |
| 活动后 | festival.autumn_harvest.text.hanai_yu.post | 我记住了一种自己以前不爱听的种植小事。原来不谈吃法，也能说得挺有趣。 |

### 水泽修吾｜`npc.mizusawa_shugo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.mizusawa_shugo.pre | 展台讲的是种植和收获，不必把每样东西都问成吃了能有什么好处。先看它原来的样子。 |
| 活动后 | festival.autumn_harvest.text.mizusawa_shugo.post | 今天听人说一季的忙碌，我没急着给建议。大概只是想有人听完，也很合理。 |

### 水泽奈绪｜`npc.mizusawa_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.mizusawa_nao.pre | 我想记几种展签的写法。只是自己喜欢，不是打算明天就学会种所有作物。 |
| 活动后 | festival.autumn_harvest.text.mizusawa_nao.post | 看展时总觉得别人都会好多事。现在想想，我今天认清了几样，也已经有所得。 |

### 水泽透｜`npc.mizusawa_toru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.mizusawa_toru.pre | 标签写得清楚，比绕着讲半天强。没有的记录就留空，别拿漂亮字补数据。 |
| 活动后 | festival.autumn_harvest.text.mizusawa_toru.post | 分数算出来，喜欢哪一份还是各人的事。机器能加数，不能替你挑口味。 |
| 普通／好友同行 | festival.autumn_harvest.text.mizusawa_toru.friend | 你讲看法，我可以不同意。别因此觉得要重选一个答案，我也不是评审。 |
| 真实交往同行 | festival.autumn_harvest.text.mizusawa_toru.dating | 今天不想一直挑毛病。我想听你喜欢什么，理由说不清也可以。 |
| 当前配偶同行 | festival.autumn_harvest.text.mizusawa_toru.married | 咱们不用把别人的得分拿来评自己家过得怎么样。你有在意的事，就直接跟我说。 |

### 柏木信彦｜`npc.kashiwagi_nobuhiko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.kashiwagi_nobuhiko.pre | 评分标准先摆出来挺好。也得留一句：没有参评的人，同样可以提出自己的看法。 |
| 活动后 | festival.autumn_harvest.text.kashiwagi_nobuhiko.post | 解释分数容易，听懂别人为什么喜欢某件东西难些。今天后者倒更让我想听。 |

### 柏木美纪｜`npc.kashiwagi_miki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.kashiwagi_miki.pre | 一筐作物能讲成一季的故事。不过先让种它的人开头，我不能只挑最戏剧的部分。 |
| 活动后 | festival.autumn_harvest.text.kashiwagi_miki.post | 有些故事没有漂亮的转折，只是每天照看。我想把这种平常也讲得让人听见。 |

### 柏木纱穗｜`npc.kashiwagi_saho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.kashiwagi_saho.pre | 你第一眼会看颜色，还是先读名字？我喜欢观察这些小选择，不代表有正确答案。 |
| 活动后 | festival.autumn_harvest.text.kashiwagi_saho.post | 大家记住的展品很不一样。我本来猜了几份，看来今天也不是每回都猜得准。 |
| 普通／好友同行 | festival.autumn_harvest.text.kashiwagi_saho.friend | 你看展品的顺序和我不一样。我想听为什么，也接受你说只是随便走走。 |
| 真实交往同行 | festival.autumn_harvest.text.kashiwagi_saho.dating | 我想知道你今天最开心的那一点。不是想检查有没有我，只是忍不住会在意。 |
| 当前配偶同行 | festival.autumn_harvest.text.kashiwagi_saho.married | 我想听听你最喜欢的那一份，也想知道理由。不是要让答案和我一致，是想多懂你一点。 |

### 柏木铃｜`npc.kashiwagi_suzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.kashiwagi_suzu.pre | 我想画叶子和果实之间那一点空白。那里也算这份作物的样子吧。 |
| 活动后 | festival.autumn_harvest.text.kashiwagi_suzu.post | 展台上摆得很满，纸上我想留空一点。这样画，不代表我没看仔细。 |

### 黑川源藏｜`npc.kurokawa_genzo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.kurokawa_genzo.pre | 做出一件东西要费工，种出这些也一样。没问过经过，就别先说容易。 |
| 活动后 | festival.autumn_harvest.text.kurokawa_genzo.post | 听完照看的过程，再看展品，眼光会变。至于比谁更辛苦，我不想排这个名。 |

### 黑川铃音｜`npc.kurokawa_suzune`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.kurokawa_suzune.pre | 展签写得很小，我想凑近看看名字。大家做出的东西，知道是谁做的会更亲切。 |
| 活动后 | festival.autumn_harvest.text.kurokawa_suzune.post | 今天看到了不少细小的区别。我想把喜欢的那一处记下来，不一定要马上做成饰品。 |
| 普通／好友同行 | festival.autumn_harvest.text.kurokawa_suzune.friend | 你想先听展签，还是先看颜色？我都有兴趣，可以挑你觉得自在的方式。 |
| 真实交往同行 | festival.autumn_harvest.text.kurokawa_suzune.dating | 和你一起看展，我会想多说些自己的喜好。你不同意也没关系，我想听真实的。 |
| 当前配偶同行 | festival.autumn_harvest.text.kurokawa_suzune.married | 今天有些喜欢的细节，我想先告诉你。就算最后没做成东西，也算我们一起聊过的一点心思。 |

### 片桐岳｜`npc.katagiri_gaku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.katagiri_gaku.pre | 我不种这几样，就不装行家了。可真要听人讲怎么做成的，我能听得挺认真。 |
| 活动后 | festival.autumn_harvest.text.katagiri_gaku.post | 看着别人拿出成果，我也想回去把手里的活做好。先不保证，下次拿成品说话。 |
| 普通／好友同行 | festival.autumn_harvest.text.katagiri_gaku.friend | 我不懂的地方就问，不装作都知道。你若也想问，咱们可以一起听明白。 |
| 真实交往同行 | festival.autumn_harvest.text.katagiri_gaku.dating | 和你并排看这些成果，我也想把自己的事做得更好。不是要你等着夸，只是想告诉你。 |
| 当前配偶同行 | festival.autumn_harvest.text.katagiri_gaku.married | 我发现自己还挺想听你夸一句。不过你若有不同看法也说，我不能只挑好听的留着。 |

### 森田哲夫｜`npc.morita_tetsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.morita_tetsuo.pre | 筐放得稳，拿来看的人也得伸手方便。展台好不好用，摆满东西才看得出来。 |
| 活动后 | festival.autumn_harvest.text.morita_tetsuo.post | 人来人往的时候，空出来的一条路最有用。做展台，不能只想装下多少。 |

### 森田文枝｜`npc.morita_fumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.morita_fumie.pre | 我先看颜色，再听介绍。喜欢漂亮不是不懂辛苦，非得把这两样分开才奇怪。 |
| 活动后 | festival.autumn_harvest.text.morita_fumie.post | 同一份展品，有人爱它齐整，有人爱它自然。我今天没打算说服谁跟我一样。 |

### 森田真帆｜`npc.morita_maho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.morita_maho.pre | 想一起看哪张桌？你先挑，我跟着看一回，不急着替所有展架找修补的地方。 |
| 活动后 | festival.autumn_harvest.text.morita_maho.post | 今天看别人挑选东西，倒提醒我，结实之外还有好拿、顺眼和舍不得换。 |
| 普通／好友同行 | festival.autumn_harvest.text.morita_maho.friend | 走哪一桌你挑。我有想看的会直接说，咱们不用互相猜半天。 |
| 真实交往同行 | festival.autumn_harvest.text.morita_maho.dating | 我想和你把这段时间过得轻松些。今天不急着修东西，也不急着替谁拿主意。 |
| 当前配偶同行 | festival.autumn_harvest.text.morita_maho.married | 今天先别把每个发现都变成咱们的新活。我想和你轻轻松松看完，想做什么以后再商量。 |

### 滨野庄吉｜`npc.hamano_shokichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.hamano_shokichi.pre | 我讲鱼爱夸大，听人讲收成也得留神。可别听着热闹，就替人把筐说成山。 |
| 活动后 | festival.autumn_harvest.text.hamano_shokichi.post | 这一季的故事讲得挺满。我没拿海上的事抢话，偶尔当听众也不错。 |

### 滨野凑｜`npc.hamano_minato`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.hamano_minato.pre | 先看展还是先吃饭，都来得及。我今天不赶着把每张桌子看完，慢点挺好。 |
| 活动后 | festival.autumn_harvest.text.hamano_minato.post | 听人说种植的事，才发现有些等待和看水差不多。急也不会快，就慢慢照看。 |
| 普通／好友同行 | festival.autumn_harvest.text.hamano_minato.friend | 一起看展不用抢最前面的位置。你慢慢看，我也能多听一会儿故事。 |
| 真实交往同行 | festival.autumn_harvest.text.hamano_minato.dating | 今天和你在一块儿，慢一点也不怕落下什么。想停在哪桌，你告诉我。 |
| 当前配偶同行 | festival.autumn_harvest.text.hamano_minato.married | 这一季不管忙成什么样，现在总算能坐下来聊聊。你愿意讲多少，我就慢慢听多少。 |

### 滨野小凪｜`npc.hamano_konagi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.hamano_konagi.pre | 名字我能读，分数还要看说明。要是不懂，我会问，不先装作看出哪份最好。 |
| 活动后 | festival.autumn_harvest.text.hamano_konagi.post | 我记住了谁种了什么。回头讲给别人听，就不会把别人的功劳都装进一个名字里。 |

### 早濑诚一｜`npc.hayase_seiichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.hayase_seiichi.pre | 看展留出通道，别围着一张桌就堵住后面。说起来我自己也容易站着听忘了。 |
| 活动后 | festival.autumn_harvest.text.hayase_seiichi.post | 今天想纠正的说法不少，也听到几件我不熟的事。不是在林子里，就别都照我的经验讲。 |

### 早濑梓｜`npc.hayase_azusa`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.hayase_azusa.pre | 这次想送展的那份，我自己看着就挺有意思。先把来历写清，结果等评审好了。 |
| 活动后 | festival.autumn_harvest.text.hayase_azusa.post | 和别人聊起照看的办法，又多了几个想试的念头。先记住一件，不用一下改完。 |

### 早濑树｜`npc.hayase_itsuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.hayase_itsuki.pre | 我想听那些不太顺利的记录。不是想看笑话，只是想知道没做好时人家怎么办。 |
| 活动后 | festival.autumn_harvest.text.hayase_itsuki.post | 原来有经验的人也会弄错。我记着这句话，但不拿它当自己随便做的理由。 |

### 田所仁｜`npc.tadokoro_jin`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.tadokoro_jin.pre | 我挑展品时总想拿最有把握的。可这一季也不是只靠那一份作物过下来的。 |
| 活动后 | festival.autumn_harvest.text.tadokoro_jin.post | 分数有它的算法，我还有想讲的种地小事。你愿意听，我就再说一段短的。 |

### 田所澄江｜`npc.tadokoro_sumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.tadokoro_sumie.pre | 送展的这一份我自己选，也自己写名字。说起挑选的理由，我可不只有“看着不错”。 |
| 活动后 | festival.autumn_harvest.text.tadokoro_sumie.post | 评完了，我也能安心去看别人。自家的这一份熟悉，别家的照看法才更想问。 |

### 田所日和｜`npc.tadokoro_hiyori`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.tadokoro_hiyori.pre | 今天我不替家里抢着答。是谁挑的、怎么种的，让他们自己说，更有分量。 |
| 活动后 | festival.autumn_harvest.text.tadokoro_hiyori.post | 听别人讲明白，再发表意见，确实比我先喊一句厉害有用。下回我还得记得。 |
| 普通／好友同行 | festival.autumn_harvest.text.tadokoro_hiyori.friend | 你选喜欢的，我选我喜欢的。咱们可以说得热闹点，不一定非争出谁对。 |
| 真实交往同行 | festival.autumn_harvest.text.tadokoro_hiyori.dating | 今天不把约会变成比赛。我想认真听你的看法，也想把自己的告诉你。 |
| 当前配偶同行 | festival.autumn_harvest.text.tadokoro_hiyori.married | 我想说说自己这一季哪件事做得好，哪件没做好。你也说，咱们不用一开口就互相鼓劲。 |

### 织部沙耶｜`npc.oribe_saya`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.oribe_saya.pre | 这些自然长成的颜色，摆在一起很舒服。若要我挑最喜欢的，我会按眼睛，不按分数。 |
| 活动后 | festival.autumn_harvest.text.oribe_saya.post | 展台散去之后，颜色还会留一阵在脑子里。我喜欢这种不用立刻变成作品的印象。 |
| 普通／好友同行 | festival.autumn_harvest.text.oribe_saya.friend | 你喜欢的那一点不必和我一样。说出来吧，我很乐意听不同的眼光。 |
| 真实交往同行 | festival.autumn_harvest.text.oribe_saya.dating | 我想和你一起享受看东西的乐趣。漂亮也好，好吃也好，不必全变成有用的计划。 |
| 当前配偶同行 | festival.autumn_harvest.text.oribe_saya.married | 我们有自己的日子，不必和哪张展台摆得一样。你喜欢的我听，我喜欢的也会照样讲。 |

### 织部杏｜`npc.oribe_anzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.oribe_anzu.pre | 平安丰收的愿望人人都会说，真正照看的日子却各不相同。我今天想多听后者。 |
| 活动后 | festival.autumn_harvest.text.oribe_anzu.post | 听人讲了一季的小事，才知道一句丰收里面能装这么多内容。可不能替别人概括完。 |

### 橘悠真｜`npc.tachibana_yuma`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.tachibana_yuma.pre | 丰收记录，正式收集！别紧张，我只是想听故事，没给谁派必须完成的任务。 |
| 活动后 | festival.autumn_harvest.text.tachibana_yuma.post | 这回的冒险没有秘密宝物，倒有不少普通成果。写记录时，一样可以写得起劲。 |
| 普通／好友同行 | festival.autumn_harvest.text.tachibana_yuma.friend | 同行记录由我们各写各的，你不用配合我起夸张标题。普通的一句话也收。 |
| 真实交往同行 | festival.autumn_harvest.text.tachibana_yuma.dating | 今天不想做热闹的引路人，想做陪你看展的恋人。这次用普通话说清了吧？ |
| 当前配偶同行 | festival.autumn_harvest.text.tachibana_yuma.married | 今天的家庭小记录，想请你先起个头。我负责把后半段接上，尽量不写成惊天冒险。 |

### 榊怜司｜`npc.sakaki_reiji`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.sakaki_reiji.pre | 展台我会看，感想不保证每桌都交一份。来参加节日，应该不算报名写作业。 |
| 活动后 | festival.autumn_harvest.text.sakaki_reiji.post | 听人讲作物居然没想打瞌睡。别追问哪一段感动了我，我只是觉得有意思。 |
| 普通／好友同行 | festival.autumn_harvest.text.sakaki_reiji.friend | 先说，我逛到想歇就会说。你要再看一会儿也行，不用把两个人绑成同一步子。 |
| 真实交往同行 | festival.autumn_harvest.text.sakaki_reiji.dating | 今天愿意和你一起出来，不代表我忽然爱上热闹。我喜欢的是能和你待着。 |
| 当前配偶同行 | festival.autumn_harvest.text.sakaki_reiji.married | 一起出来逛也不错，但我还是想歇就歇。你不用猜你该不该陪我，想法直接说就行。 |

### 片山辰夫｜`npc.katayama_tatsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.katayama_tatsuo.pre | 今天我要把观众演好。别笑，站在旁边认真听，也需要把出场时机留给别人。 |
| 活动后 | festival.autumn_harvest.text.katayama_tatsuo.post | 大家自己的故事够热闹，我倒不必加戏了。只是鼓掌那一下，我还是很有分量。 |

### 片山文｜`npc.katayama_fumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.katayama_fumi.pre | 分数怎么算，我先看清楚。若写着可以并列，就别临场又找理由硬分一个高低。 |
| 活动后 | festival.autumn_harvest.text.katayama_fumi.post | 规则说得明白，看结果就爽快。至于哪份我喜欢，那是另一本账。 |

### 佐伯史郎｜`npc.saeki_shiro`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.saeki_shiro.pre | 来源记录写到哪里，结论就说到哪里。暂时不知道的部分留白，不影响一份观察有价值。 |
| 活动后 | festival.autumn_harvest.text.saeki_shiro.post | 听了不少经验，有些可以比较，有些条件不同。我想再想想，不忙着给统一答案。 |

### 南条律｜`npc.nanjo_ritsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.nanjo_ritsu.pre | 品质、来源和收获时段要分开看。若我解释得太细，你可以先去看实物，回来再问。 |
| 活动后 | festival.autumn_harvest.text.nanjo_ritsu.post | 我记了几处不同的观察方法。至于哪一种适合自己，不能只因为今天得分高就照搬。 |
| 普通／好友同行 | festival.autumn_harvest.text.nanjo_ritsu.friend | 你可以打断我问别的。今天不是讲课，我也想听听你挑展品时先看什么。 |
| 真实交往同行 | festival.autumn_harvest.text.nanjo_ritsu.dating | 和你看展时，我想少记几项，多听你说几句。这句话不需要再列理由。 |
| 当前配偶同行 | festival.autumn_harvest.text.nanjo_ritsu.married | 我会忍不住统计这一季做成多少事。不过和你相处的那些小片段，好像不能只用次数来写。 |

### 浦田岩男｜`npc.urata_iwao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.urata_iwao.pre | 展台上摆的是一个人的成果，背后往往有几个人帮过忙。愿意的话，也把名字说出来。 |
| 活动后 | festival.autumn_harvest.text.urata_iwao.post | 做东西和种东西不完全一样，不过听完用途再动手，这一点我总能记住。 |

### 浦田实｜`npc.urata_minoru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.urata_minoru.pre | 我也想送一份自己照看过的。别因为我住海边就以为展品该是鱼，菜苗也长在那里。 |
| 活动后 | festival.autumn_harvest.text.urata_minoru.post | 把种植的小事讲给人听，倒不用拿自己的出海本事开玩笑。我今天有别的话题。 |

### 高桥由纪｜`npc.takahashi_yuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.takahashi_yuki.pre | 每份展签都写着不同的名字，登记时却最容易把熟人的省略。越熟也越该写清。 |
| 活动后 | festival.autumn_harvest.text.takahashi_yuki.post | 听了各人的说明，才知道同一张表也装不完所有经过。表外的话，还得留时间听。 |

### 高桥修｜`npc.takahashi_osamu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.takahashi_osamu.pre | 我喜欢这种能边走边看的活动。站累了就坐，不必为了显得认真，把自己排进忙碌里。 |
| 活动后 | festival.autumn_harvest.text.takahashi_osamu.post | 展台看了，饭也吃了。今天的安排已经够完整，不用回去再补一个有用的成果。 |

### 三枝登志｜`npc.saegusa_toshi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.saegusa_toshi.pre | 我想先逛哪桌，自己会选。有人愿意把展签读清楚，我倒很乐意听。 |
| 活动后 | festival.autumn_harvest.text.saegusa_toshi.post | 有些办法我用过，有些我没见过。年纪大一点，不代表每件事都得抢着教人。 |

### 三枝航｜`npc.saegusa_wataru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.saegusa_wataru.pre | 分数我会逐项核对，核完就放下。今天我还想听听别人怎么照看自己的小收成。 |
| 活动后 | festival.autumn_harvest.text.saegusa_wataru.post | 账目清楚让人安心，但一季过得怎样，不会全在数字里。我想把故事也听一段。 |

### 野村圭介｜`npc.nomura_keisuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.nomura_keisuke.pre | 桃问我哪一份最值得看，我还真答不上来。也好，让她带着我挑一回。 |
| 活动后 | festival.autumn_harvest.text.nomura_keisuke.post | 一起绕展台走了这么久，比想着给家里买点什么更像今天该做的事。 |

### 野村美穗｜`npc.nomura_miho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.nomura_miho.pre | 有些作物的叫法，我以前习惯另一种。你若想听，我可以说，但不急着争哪个更正宗。 |
| 活动后 | festival.autumn_harvest.text.nomura_miho.post | 我喜欢有自己的种法，也喜欢听别人不一样的习惯。住在这里，不用把记忆只留一种。 |

### 野村桃｜`npc.nomura_momo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.nomura_momo.pre | 我想把喜欢的展品都画下来。真带回家可不行，它们还要还给主人呢。 |
| 活动后 | festival.autumn_harvest.text.nomura_momo.post | 看了好多筐，我还是喜欢里面有一点歪的样子。画的时候不用替它改直。 |

### 久野朔｜`npc.kuno_saku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_harvest.text.kuno_saku.pre | 种在不同地方，长出来就不一样。先问脚下的条件，别只盯着最后这张展台。 |
| 活动后 | festival.autumn_harvest.text.kuno_saku.post | 一筐东西，听完来历就没那么简单了。我记得住的，往往是其中一个小细节。 |
| 普通／好友同行 | festival.autumn_harvest.text.kuno_saku.friend | 一起看吧。我不一定会说很多，但看见有意思的，会指给你。 |
| 真实交往同行 | festival.autumn_harvest.text.kuno_saku.dating | 今天不用找新的路线。我想和你走同一段，看看彼此会在哪儿停。 |
| 当前配偶同行 | festival.autumn_harvest.text.kuno_saku.married | 我想听你说这一季。没什么大事也能说，田边的一件小事，我也愿意听。 |

新增166条：56×2条前后对白＋18×3条同行分支。旧主持、规则、胜负、两态和少数人物专属节点仍按各自硬条件调用，不由新基础句代替。


# V1.2 年度扩展

## 秋丰收祭

### B套：收成轮廓册

候选入口：`festival.autumn_harvest.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“今天先看看这三种轮廓。弯的、圆的、长的，各挑各喜欢，评审在另一张台上。”

**本段岗位**：主持藤野宗平；图板/道具协助：田所澄江。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 长、圆、弯三种抽象作物轮廓画卡展开，不绑定新物品。
2. 工作人员把画卡旋转，让同一形状出现不同朝向。
3. 玩家选一种印样；此处没有优劣、品质与作物来源检查。

| 选择 | 确认反馈 |
|---|---|
| 长轮廓 | 长轮廓印进纪念页。 |
| 圆轮廓 | 圆轮廓印进纪念页。 |
| 弯轮廓 | 弯轮廓印进纪念页。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“画卡选好了。接着看展、参评或去餐桌，都按原来的安排。”

**预告邮件附文**：今年增设收成轮廓册，空手来观展也能留一枚图样；正式作物评分照常。
### C套：田间便笺

候选入口：`festival.autumn_harvest.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“这几张便笺画的是田里的普通时候。想留哪一张都行，没有收成也能来选。”

**本段岗位**：主持藤野宗平；图板/道具协助：田所澄江。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 浇水、等待、采收三张公共劳动图卡依次翻开。
2. 工作人员示范把一张图卡贴在公共板上；不配具体NPC成就故事。
3. 玩家选一张或留白；图卡仅表示今日想留下的主题，不验证玩家曾做过该劳动。

| 选择 | 确认反馈 |
|---|---|
| 浇水图 | 浇水图贴上本年纪念板。 |
| 等待图 | 等待图贴上本年纪念板。 |
| 采收图 | 采收图贴上本年纪念板。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“板上多了一份心意。它不是一张成绩单，大家接着过自己的节日吧。”

**预告邮件附文**：今年可在纪念板上选择浇水、等待、采收图卡，也可留白，不要求持有作物。

### 56人年度主题对白

B/C句均用于已公布主题、核心开始前；不要求恋爱，不消耗每日普通交谈次数。

| 人物 | B套 | C套 |
|---|---|---|
| 朝仓正臣 | 三张轮廓都能留下一个纪念，不必先拿出一份漂亮收成。这样来看看的人也有自己的位置。 | 浇水、等待、采收，我想选等待。安排好一件事之后，也该给它一点不被催促的时间。 |
| 朝仓直央 | 只给轮廓，反而容易让人先补上自己的想法。我想选弯的，不过你不用顺着我猜答案。 | 我偏向等待。说出来以后，倒像故意让你多等一句；这回没有后招，只是喜欢这张。 |
| 朝仓千夏 | 我选弯的，看着就不像会老实站好。别急着猜我会不会拿它逗哥哥，纸卡又不会自己弯过去。 | 采收那张！想象忙完后舒一口气，很适合我。不是说我今天真收了什么，你可别去查篮子。 |
| 久世守一 | 圆的吧，省得我的眼睛顺着长轮廓跑太远。只是选图，又不是叫我把它吃下去。 | 等待适合我。别把这话写成老人的智慧，我也可能就是想坐着等点心端出来。 |
| 久世小澄 | 弯的。我喜欢它有自己的样子，不必先把线拉直才配放进册子。也别说这是在替谁打比方。 | 我选浇水。照看一件东西需要具体做些什么，这种图比一长段漂亮话更合我的心意。 |
| 藤野宗平 | 长、圆、弯，纪念页有变化，看着就热闹！当然，不能为了排得齐，替大家挑同一个。 | 采收有气势，我想选这张。不过公共板也可以留白，不能为了满满当当就催每个人贴上去。 |
| 藤野春枝 | 圆的看着亲切，我会选它。选哪张不用说明家里收了多少，这点让我觉得挺轻松。 | 我想选等待。宗平可能更喜欢热闹那张，随他去，纪念板不用做成夫妻作业。 |
| 松原恒介 | 长的轮廓挺好认。三张画卡能反复看，不用堆一大筐东西作装饰，这安排我喜欢。 | 浇水吧，看得见做了哪一步。不过图卡是图卡，别拿它来核算谁家该有多少收成。 |
| 松原纪子 | 弯的有点俏皮。我平时摆东西总想把边缘对齐，今天挑个不那么整齐的，换换心情。 | 等待那张正合适。我也想把不急着替别人做好的一会儿留下，虽然真闲着会手痒。 |
| 松原晴人 | 我先看圆的，名字普通，线条也许很讨喜。夸它之前总得看一眼，不能连图都没见就说绝了。 | 浇水那张吧。能做的事清楚些，我反而不容易顺口答应一大串还没想好的安排。 |
| 松原莉央 | 长的。只要选喜欢的轮廓，就别拉我解释哪种更划算。这次我真的没准备算账。 | 采收吧，动作明白。别因为我选这张就问我收了几筐，说明里写的是选图，不是报产量。 |
| 松原叶太 | 弯的像探险队绕过一块大石头！我知道只是作物图，想象路线不会变成真地图。 | 采收！我想把那张贴上去，像给大任务画个句号。没种过也能选？那我更要好好看。 |
| 花井庄吾 | 圆的吧，我总会先想到切开能怎么做菜。只是轮廓也挺好，肚子可以负责补上想象。 | 采收那张让我想起食材交到手里的时候。图不带香味，我的脑子可已经开始忙了。 |
| 花井佳乃 | 我选弯的，规规矩矩的东西看多了，也想换个样子。别问像谁，我不拿轮廓给人起外号。 | 等待那张我想看，跟等一桌人到齐有点像。不过今天这张图，不需要我负责招呼谁。 |
| 花井结衣 | 长的轮廓最容易让我想到摆盘……好吧，我还没选菜，先只看形状。纸卡当然不能吃。 | 采收吧，从地里到餐桌，中间还有好多事情能聊。不过今天先看这三张，不临时加一道菜。 |
| 花井悠 | 我想选圆的，像菜单上好画表情的那种形状。这次纪念页不用我加表情，我知道。 | 等待那张。我等吃的经常没耐心，倒想看看画里怎样把这个动作画出来。 |
| 水泽修吾 | 三种轮廓不评好坏，我觉得很好。我想看弯的，有时眼睛先注意的正是没排齐的地方。 | 等待也能单独画一张，挺有意思。并不是每段没有忙碌动作的时间，都需要找个解释。 |
| 水泽奈绪 | 弯的看着有趣，我想试着只看形状，不急着猜是什么。今天也可以做个不马上知道的人。 | 我选浇水。图上的动作应该容易看懂吧？不懂我就问，不必假装一看就会。 |
| 水泽透 | 圆的。轮廓简单，喜欢什么就选什么，不用把这件事也包装成性格测验。 | 等待那张最难画，什么都没发生的样子反而容易画过头。我想看看它怎么让人看明白。 |
| 柏木信彦 | 我想选长的，看看去掉细节以后还留下哪些特点。不过这不是认物考试，你不用先报名字。 | 等待是个有趣的题目。没有把手伸进画面，不等于那段时间没做任何事，值得看看怎么表现。 |
| 柏木美纪 | 弯的像个故事刚走到转折，不过我知道这是自己的联想。画卡叫什么，还得照它本来的名字。 | 我想看等待，讲故事时停顿也很重要。这回不必替画里的人补一句努力就会有结果。 |
| 柏木纱穗 | 我偏向圆的。你若选了别的，我会好奇理由，但也可以只说喜欢，不必给我一套答案。 | 等待。我会注意它留了多少空处，不过我知道，公共板不是用来记录谁愿意等谁。 |
| 柏木铃 | 我想选弯的，像月亮把自己种进土里了。这只是我想的，画上的作物不用真的变成月亮。 | 等待那张会画一双站着的脚吗？我想给脚旁边留一点地方，让小虫慢慢走过去。 |
| 黑川源藏 | 长的清楚，弯的也有自己的形。既然是纪念轮廓，就不用拿手艺里量直的那套挑毛病。 | 我选浇水。该做的事做清楚，剩下的不能靠催。这张只是图，我可没在教种地。 |
| 黑川铃音 | 我想看弯的，线条不一样，边缘走过去的感觉也会不同。只挑喜欢的一张，倒不难开口。 | 等待那张让我有点好奇。把一段安静的时间画出来，需要留哪些细节呢？我想慢慢看。 |
| 片桐岳 | 弯的！有点变化才看得出线走得顺不顺。只是我看图的习惯，不是要给大家评个名次。 | 采收吧，看着像一件事终于能拿在手里。不过我只选纪念图，不冒充自己种出了什么。 |
| 森田哲夫 | 长的。轮廓一眼看清，挺好。弯的要是画得顺，也不必为了整齐改成我喜欢的样子。 | 浇水那张我想看动作。手怎么放、东西怎么拿，画得像不像日常，总比装饰多不多更有意思。 |
| 森田文枝 | 我喜欢弯的，看着没那么拘谨。配色再鲜亮一点我也喜欢，不过今天先按现有图卡挑。 | 采收吧，热热闹闹的动作我喜欢。等的那张让别人选，我不用为了显得沉稳改口味。 |
| 森田真帆 | 我选弯的，想看看它弯在哪儿。没准只是普通作物，可我看见形状就容易想它怎么做成东西。 | 等待那张倒让我想停一停。不是要把自己练得慢吞吞，只是有些东西确实不能一伸手就弄好。 |
| 滨野庄吉 | 长的轮廓像条话还没讲完的句子！这只是打个比方，我可不把地里长的说成海里游的。 | 采收吧，忙完一起吃一顿，我一想到这个就想多说。先提醒我，图卡不用配一整段旧故事。 |
| 滨野凑 | 圆的，挑起来不费劲。我没打算靠一张作物图证明自己懂种地，喜欢它的样子就够了。 | 等待这张我有兴趣。慢一点是我的习惯，不过等作物和我想偷会儿闲，还是两码事。 |
| 滨野小凪 | 长、圆、弯，有些东西又长又弯呢。今天只是选最喜欢的图，不用争它必须住在哪一类，对吧？ | 我想选采收。没有种过也能选，我看懂了；写给爸爸妈妈的时候，我会说这是节日图卡。 |
| 早濑诚一 | 长的较好描述，但这只是我的习惯。图上的轮廓不能直接用来认定田里是哪一种东西。 | 浇水那张。示意图不等于完整操作说明，这个区别得记着；我只是来看看它怎样画日常动作。 |
| 早濑梓 | 弯的，像有人给圆形轻轻拧了一下，多好玩。我不求它长得标准，图卡又不是要交差。 | 等待那张最让我想找细节，画里的东西是不是悄悄变了一点？没画也行，我先看再猜。 |
| 早濑树 | 我想选长的，试试看只看外形能想到什么。只是自己观察，不需要别人夸我懂得多。 | 等待吧。做记录时也有没什么变化的一天，我想看看这样的一段会被画成什么样。 |
| 田所仁 | 圆的看着饱满，我一见就喜欢。可只是选轮廓，不能又顺嘴比谁家收得更大，我知道。 | 我想选采收，做这行很难不喜欢那个动作。不过浇水和等待也实在，哪一步都不能拿来夸口。 |
| 田所澄江 | 弯的好玩，挑东西不必每回都往最周正的那堆去。今天就选一个看了想笑的形状。 | 采收那张挺合我意，忙过之后能坐下聊两句。不过图里的活归图里，我今天先好好过节。 |
| 田所日和 | 圆的！不比谁选得快，那我就多看两眼。比赛留给比赛，挑自己喜欢的可不能由别人喊开始。 | 浇水吧，动作干脆。等待那张我也想看，难道急着盯住它，它就会自己跳到采收？ |
| 织部沙耶 | 弯的最吸引我，边线有变化。喜欢形状不等于要把它纠正成漂亮的标准，原样也值得看。 | 等待那张我想细看。画面里的留白如果舒服，就不必为了显得忙碌再塞一双手进去。 |
| 织部杏 | 圆的吧，好认。别问我圆满是不是好兆头，我今天只是挑个纪念纹样，不负责替形状占卜。 | 浇水、等待、采收，名字都清楚。我想挑等待，暂时不用回答谁该先做哪一件事。 |
| 橘悠真 | 弯的，像冒险故事的转折！只是我给它加的开场词，记在年度页上仍然是普通的作物轮廓。 | 采收，任务完成的气势很足。放心，我不会把选一张图说成替全村干完了农活。 |
| 榊怜司 | 圆的。我喜欢简单点的，选完还能去看别的。纪念页不是非得填一段心得才准带走吧？ | 等待。要是这也必须摆个勤奋姿势才能看懂，那我倒想替图里的人找张椅子。 |
| 片山辰夫 | 弯的线条适合一个夸张转身！我只是想想，今天不用把每张图卡都演成我的独角戏。 | 采收有收场的架势，不过等待那张也能演一个停顿。我先看图，别急着给我安排登台。 |
| 片山文 | 圆的。选轮廓没胜负，我就不研究怎么赢；正式评分那边有它自己的规矩，别混着算。 | 浇水吧。不是表彰我做了多少活，只是挑张图，这点我听清了，不用替我客气半天。 |
| 佐伯史郎 | 弯的容易引起观察兴趣，不过只看轮廓，分辨不出所有细节。这回我只选喜欢的，不下判断。 | 等待我想看看。没记录到变化，也值得如实留下；不过这张是演示图，不是某块田的资料。 |
| 南条律 | 我会选长的，先看线条怎样省去细节。喜欢轮廓和确认种类是两件事，我不会在这里混起来。 | 等待那张很有意思，画面怎样表示时间经过？你只是问我选哪张？对，我差点又讲远了。 |
| 浦田岩男 | 长的清楚，我会选它。弯曲也未必是缺点，得看东西怎么用，今天当然只是看图。 | 采收那张吧，做完一段事情，总要有个放下手的时刻。我想看看画里怎样留住这个动作。 |
| 浦田实 | 我选弯的，植物哪有全照尺子长的。用形状留个纪念挺好，也不用证明我来自哪一边。 | 浇水这张让我想看。我喜欢这些日常小动作，不用种出什么惊天动地的东西才聊得起劲。 |
| 高桥由纪 | 圆的，标在纪念页上很好辨认。不过谁选了什么不需要我登记名单，这回我也能慢慢挑。 | 等待那张。我习惯把空档填上事项，今天倒想看看，单独留一段空档会是什么样。 |
| 高桥修 | 弯的吧，走不直也不用扶它一把，纸上的作物自己待着就行。我光看就挺省心。 | 我选等待。这个动作我很熟，不过别拿我当图上那个人，人家是在等收成，我可能只想歇会儿。 |
| 三枝登志 | 弯的有意思，我喜欢就选。别说年长的人该喜欢圆圆满满，我还没开口呢。 | 采收吧，我看着那个动作就高兴。图卡又不要求干完一天活才准挑，今天让我只管喜欢。 |
| 三枝航 | 长的比较清楚，我容易一眼记住。但这次不需要替别人减少选项，各自看各自的也挺好。 | 等待。我会想看那张留了多少空处，清单上没写事项的一格，也不一定就是漏了什么。 |
| 野村圭介 | 圆的吧，简单的形状也能好看。不必做出很复杂的东西才有纪念的意思，我觉得挺好。 | 采收那张。我平时做的活不在这些图里，不过喜欢一个动作，不用先证明自己做过。 |
| 野村美穗 | 弯的让我想到不同地方见过的样子，不过这里只记形状，倒不用争谁家的才算正宗。 | 等待那张我想选。每个人觉得漫长的事不一样，图不用替我们把感受都画成同一个样子。 |
| 野村桃 | 我要弯的！像小动物缩着睡觉。我知道画的是作物，纪念页上不用真的再加一只动物。 | 浇水那张，会不会画出水落下来的小点？我想看看，不会真的拿水往纸上洒。 |
| 久野朔 | 长的。去掉别的细节以后，线怎样转过去就很清楚。我想看这个。 | 等待。图上不一定得有人一直忙。我会挑这张，留在册子里慢慢看。 |


## 个人剧情挂接

每条只在原事件真实完成、当前关系合格且玩家主动选择回顾时调用；细节条件见10号文件与JSON。

| 人物 | 原事件ID | 事件 | 当前关系要求 | 对白 |
|---|---|---|---|---|
| 朝仓正臣 | npc.asakura_masaomi.heart_04 | 名单背面的饭团 | 不限当前关系 | 餐桌一摆开，我就会想起由纪那只放冷的饭团。后来那份名单上加了吃饭和休息，字不多，可不能再挤到背面。 |
| 朝仓正臣 | npc.asakura_masaomi.heart_08 | 那盘不够整齐的糕 | 不限当前关系 | 千夏那盘糕，大小不一，倒让我记了很久。我当时只看切得齐不齐，她却先问人吃多少。餐桌上还有这种整齐法。 |
| 朝仓直央 | npc.asakura_nao.heart_16 | 两只杯子和一张便条 | 该NPC为当前配偶 | 看到餐桌上的杯子，就想起家里那张措辞公正的便条。写得再好看，漏掉的活还是我的；两只杯子放哪里，也得问问你。 |
| 久世守一 | npc.kuze_moriichi.heart_10 | 来讨点心的 | 不限当前关系 | 一张吃饭的桌子，比我编的考题有吸引力。你还记得我假装考人，其实想问剩没剩点心吧？小澄揭得快，我只好认馋。 |
| 藤野宗平 | npc.fujino_sohei.heart_10 | 先吃饭，不写总结 | 不限当前关系 | 餐桌让我想起计划落空的那天。春枝端了饭，我还想给下午写个总结，被笑得没词。那顿饭不用证明什么，也吃得很像样。 |
| 松原纪子 | npc.matsubara_noriko.heart_08 | 被挪到低处的点心 | 不限当前关系 | 食物摆在哪儿，也让我想到儿子把点心挪低的那回。我本想全挪回去，后来只动了挡路的篮子；他想得明白的地方，就留着。 |
| 松原晴人 | npc.matsubara_haruto.heart_02 | 先夸谁都顺口 | 不限当前关系 | 一谈尝味道，我就想到叶太那句“谁都这么夸吗”。我当时确实顺嘴，后来问你的真实口味，才听到比好听话有用的东西。 |
| 松原晴人 | npc.matsubara_haruto.heart_18 | 今天不接待别人 | 该NPC为当前配偶 | 餐桌让我想起母亲带菜到农场那回。我摆出招待客人的架势，她却叫我坐下。说到没卖掉的东西，才知道她也有过难办的时候。 |
| 花井庄吾 | npc.hanai_shogo.heart_06 | 原来我也吃不完 | 不限当前关系 | 一摆餐桌，我就想起自己吃不完那一大份。以前拿碗大当热情，轮到自己也剩；后来和佳乃、你一起量过这份好意有多沉。 |
| 花井庄吾 | npc.hanai_shogo.heart_08 | 不必复刻的味道 | 不限当前关系 | 丰收吃饭，我会想到那道怎么也不像少年时的东西。后来跟你聊，才想起记住的还有饿劲和朋友。今天的好吃，用不着再扮一回过去。 |
| 花井结衣 | npc.hanai_yui.heart_02 | 名字先饿了 | 不限当前关系 | 食物摆上桌，我就想到那个名字比成品还神气的小吃。你问哪里特别，我认真尝了才发现，好像是名字比我先长出了野心。 |
| 花井结衣 | npc.hanai_yui.heart_08 | 新点子别挤掉旧约 | 不限当前关系 | 一见大家等吃的，我就想到答应好的那份小吃。父亲提醒那个人就喜欢原来的，我先做完约定，脑子里的新花样另找愿意尝的人聊。 |
| 花井结衣 | npc.hanai_yui.heart_16 | 晚饭没有评分表 | 该NPC为当前配偶 | 大伙坐着吃，我就想到家里那顿快凉的饭。我只记一个词就坐下，才聊到我们连家常搭配都不一样。灵感会来，饭可不会等我。 |
| 花井结衣 | npc.hanai_yui.heart_18 | 父亲吃到的新习惯 | 该NPC为当前配偶 | 餐桌一热闹，我就记起父亲到农场吃饭那回。他还是爱老做法，我们也找到了配新做法更合适的另一道菜，倒不用全桌人同一口味。 |
| 花井悠 | npc.hanai_yu.heart_02 | 把盘子画得太大 | 不限当前关系 | 食物摆出来，就让我想到画菜单那次。我把盘子里的东西画得太大，你陪我改过；画得让人想吃，也得让人知道端来有多少。 |
| 水泽修吾 | npc.mizusawa_shugo.heart_08 | 石子不需要病例 | 不限当前关系 | 我那份石子记录分得太细，奈绪却只挑了颗好看的。后来和你留了几颗不分类的，我还挺喜欢。今天看展品，也不用每看一件就给它找个格子。 |
| 片桐岳 | npc.katagiri_gaku.heart_18 | 让我得意一下，再听你说 | 该NPC为当前配偶 | 那天我举着练习件讲个不停，后来才把它放稳，让你说。丰收祭人人有自己的成果，我想高兴地讲，也想把别人的高兴听全。 |
| 滨野小凪 | npc.hamano_konagi.heart_02 | 同一只贝壳的名字 | 不限当前关系 | 那张贝壳画，我想了好几个名字，你还记得吗？今天看作物的样子，也可能有不同叫法，先听完理由再挑我喜欢的。 |
| 田所仁 | npc.tadokoro_jin.heart_02 | 先夸了自己的筐 | 不限当前关系 | 我先夸自己那一筐，被你问到地块条件才收住嘴。今天还是高兴看收成，不过那筐可不能拿来给所有人的辛苦定标准。 |
| 田所仁 | npc.tadokoro_jin.heart_04 | 不长在同一块地上 | 不限当前关系 | 同样上心，结果却不一样，那批东西真让我犯过嘀咕。澄江提醒以后，我们逐项回看，不能见得少就先说人家懒。 |
| 田所仁 | npc.tadokoro_jin.heart_06 | 别人选的另一种 | 不限当前关系 | 日和选的那一种，我原先只盯着回报，她想的却是口味。今天桌上各样东西都有意思，不能拿我的算盘把喜欢也算没了。 |
| 田所仁 | npc.tadokoro_jin.heart_10 | 不比也能一起吃 | 不限当前关系 | 咱们换普通食物那回，我没问谁的品质高，光顾着尝不同滋味。今天有评审归评审，坐下吃东西的时候，我还想留住那份高兴。 |
| 浦田岩男 | npc.urata_iwao.heart_06 | 侄子的另一种喜欢 | 不限当前关系 | 看这些作物，就想到实想把闲置地方放盆栽那回。我一开始没转过弯，听他讲摆法以后才各留所需；住一起，不必连喜欢什么都一样。 |
| 浦田实 | npc.urata_minoru.heart_02 | 海边的一盆葱 | 不限当前关系 | 看小作物我总想停一会儿。你那回见我等新叶，还以为是在等海上的人；其实一盆葱长一点，也够我认真看，没藏别的故事。 |
| 浦田实 | npc.urata_minoru.heart_06 | 种歪了也先看看 | 不限当前关系 | 看展出的收成，我想到那盆长得不齐的植物。当时怕仁笑，结果人家只给可选建议；我和你留了一盆慢慢看，爱好没变成考试。 |
| 浦田实 | npc.urata_minoru.heart_10 | 请你看一点小收获 | 不限当前关系 | 你和叔父看我那点小收获时，问得可认真了。今天看大大小小的展品，我还想起那份开心，量少到不值得卖，也没妨碍它值得请人来看。 |
| 三枝航 | npc.saegusa_wataru.heart_04 | 被收走的香味 | 不限当前关系 | 看分拣摆好的东西，我会想起那次干花。姨母还想闻一闻、慢慢分，我们就留出能继续整理的部分；整齐不该把她喜欢的过程也收掉。 |
| 野村美穗 | npc.nomura_miho.heart_04 | 不太像本地的味道 | 不限当前关系 | 丰收餐桌让我想起请你和文枝尝家乡口味那次。你们各说各的感受，我反倒敢继续做；一桌人不必全说同一句好吃才算坐得近。 |
| 野村美穗 | npc.nomura_miho.heart_10 | 我家的叫法 | 不限当前关系 | 公共餐桌有公共的热闹，自家也能留自己的叫法。我邀你吃饭那次，把家乡习惯带进来，圭介也留着他的做法，不必先解释谁比较正宗。 |

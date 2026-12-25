# 秋钓鱼大会

`festival.autumn_fishing`｜设计提案 V1.1，尚未接入引擎。

限时钓鱼、公开称量；比赛只统计本场合法渔获，观赛也能享受湖畔热闹。

## 1. 基本排期与全员出席

候选日期：autumn / 16；候选开放 09:00，报名截止 12:00，散场 17:00。日期时间均可改。主持：滨野庄吉（`npc.hamano_shokichi`）。

**56人全部到场，参加核心活动的只是子集。** 普通日程在节日开放期间由出席配置覆盖；恋爱、好感和职业不影响到场。未参与核心活动的NPC在观众区、休息区或自由交流区，不能只在名单中出现而实际缺席。

## 2. 可执行流程

| 步骤 | 玩家／NPC行为 | 完成与推进 |
|---|---|---|
| 报名 | 说明计时、计分和参赛工具；允许免费借用活动鱼竿作为候选适配。 | explicit_player_continue_or_subsystem_completion |
| 准备 | 查看钓点图示、练习抛竿；正式开始前确定8分钟计时与剩余时间提示。 | explicit_player_continue_or_subsystem_completion |
| 比赛 | 可在白名单钓点换位；成功入网后生成场内渔获记录，不进入普通背包。 | explicit_player_continue_or_subsystem_completion |
| 交回 | 主动结束或时间耗尽统一封存成绩；最后一竿按收鱼成功时间判定。 | explicit_player_continue_or_subsystem_completion |
| 称量颁奖 | 按前三尾的标准化尺寸得分排名；无渔获也有参与纪念。 | explicit_player_continue_or_subsystem_completion |
| 观赏与归还 | 放归活动渔获、归还借竿；玩家选继续观赛或离场。 | explicit_player_continue_or_subsystem_completion |

## 3. 玩法、判定与操作

1. 正式局活动时间480秒；移动、抛竿和搏鱼计时；加载、菜单、剧情、失焦暂停。普通世界钟在正式局冻结，结束推进到配置结算时刻。
2. 同一鱼种按配置的最小/最大尺寸映射：S=round(100×clamp((length-min)/(max-min),0,1))；max必须>min。取最高3尾S相加，缺尾按0。
3. 只认可catch_token包含本场instance_key和成功时间<480秒的渔获；旧鱼、外图鱼、购买鱼不计。480秒恰好入网不计，界面提前提示。
4. 同分先比有效尾数（上限3），再比最高单尾S，再同分并列；不拿手速或入场早晚暗中破同分。
5. 绑定现有鱼种、咬钩、搏鱼规则；节日隔离渔获不出售、不消耗玩家鱼饵、不计普通鱼获收益，是否计图鉴由适配明确，初版不计。
6. 候选参赛凑、诚一、朔、悠；NPC同场合法鱼种固定seed预计算，快照保存。本年一次正式比赛，练习成绩不入榜。

所有数值为本轮可测试提案；缺适配时不能把说明文字当成已有功能。操作以移动、互动、确认、取消为抽象动作，键位交给现有输入系统。

## 4. 观赏演出

| 片段 | 建议秒数 | 动作与镜头内容 |
|---|---|---|
| 抛竿亮相 | 20 | NPC各自准备，悠先摆正帽子再发现竿放反。 |
| 称量公开 | 35 | 展示前三尾与尺寸换算，不用虚构稀有鱼充场。 |
| 放归 | 25 | 镜头停在水面涟漪，不出现失足或危险涉水。 |

演出可逐段跳过；所有镜头、动画、音频资源未绑定，实际画面仍待制作。正式事件内允许必要文字对白，普通村民间闲聊只用动作与表情。

## 5. 重点角色与关系

| NPC | 本场职责 |
|---|---|
| 滨野凑 | 参赛者 |
| 早濑诚一 | 参赛者 |
| 久野朔 | 参赛者 |
| 花井悠 | 青少年参赛者，家长同行 |
| 野村圭介 | 岸上观众 |
| 水泽修吾 | 观众兼可随时离席的必要岗位 |
| 滨野庄吉 | 主持人 |

其余角色全员在场，详见本章末56人出席表。儿童／青少年不进入恋爱或单独约会候选。已婚对象只对当前配偶说婚后句；不是按高心数判断。五组既定暧昧遵循原资料，进入玩家确认关系后转友情，不新增嫉妒系统。

## 6. 全部本场已写对白

| 稳定文本ID | 说话者 | 触发 | 硬条件 | 文本 |
|---|---|---|---|---|
| festival.autumn_fishing.text.001 | 滨野庄吉 | welcome | {} | 想比赛先报名，想看水也有座位。今天只记本场钓到的鱼。 |
| festival.autumn_fishing.text.002 | 滨野庄吉 | rules | {} | 正式计时八分钟，只取前三尾。旧鱼可别拿上称量桌。 |
| festival.autumn_fishing.text.003 | 滨野庄吉 | start | {} | 准备好就出发。剩余时间看比赛牌。 |
| festival.autumn_fishing.text.004 | 滨野庄吉 | result | {} | 总分{score}，名次{rank_label}。最后一尾算没算，记录上都写明了。 |
| festival.autumn_fishing.text.005 | 滨野庄吉 | close | {} | 鱼放回水里，成绩留在这里。今天就到这儿。 |
| festival.autumn_fishing.text.006 | 滨野庄吉 | decline | {} | 不参加也没关系，随意看看。 |
| festival.autumn_fishing.text.007 | 滨野庄吉 | late | {} | 正式报名已经结束了。你还可以留下看后面的活动。 |
| festival.autumn_fishing.text.008 | 滨野庄吉 | repeat_year | {} | 今年也来了。规则在这里，先看一看再决定。 |
| festival.autumn_fishing.text.009 | 系统 | leave_confirm | {} | 要结束这次节日活动吗？未完成的正式项目将按退出处理；已取得的结果和待领物会保留。 |
| festival.autumn_fishing.text.010 | 系统 | skip_show_confirm | {} | 跳过这一段演出？不会替你选择亲密回应，也不会自动赢得比赛。 |
| festival.autumn_fishing.text.012 | 滨野凑 | pre | {} | 准备好了再计时。现在多坐一会儿，不影响成绩。 |
| festival.autumn_fishing.text.013 | 滨野凑 | post | {} | 今天这几尾就够记一页了。大的小的，都是真的。 |
| festival.autumn_fishing.text.014 | 早濑诚一 | pre | {} | 钓点看牌子，别只听我说那边。今天我也得把话讲清楚。 |
| festival.autumn_fishing.text.015 | 早濑诚一 | post | {} | 我熟悉岸边，不等于每回都钓得最好。 |
| festival.autumn_fishing.text.016 | 久野朔 | pre | {} | 看过钓点了。比赛里只走开放的这一段。 |
| festival.autumn_fishing.text.017 | 久野朔 | post | {} | 没换多少地方。等的时间比走的长。 |
| festival.autumn_fishing.text.018 | 花井悠 | pre | {} | 我自己报的名，不是替餐馆拿鱼回去。 |
| festival.autumn_fishing.text.019 | 花井悠 | post | {} | 最后那竿没赶上，按规则不算。我明年会早点收。 |
| festival.autumn_fishing.text.020 | 野村圭介 | pre | {} | 我来看一会儿，等会儿还想陪桃走走。 |
| festival.autumn_fishing.text.021 | 野村圭介 | post | {} | 不一定要看懂输赢。她刚才指给我的那圈水纹，我看见了。 |
| festival.autumn_fishing.text.022 | 水泽修吾 | post | {} | 今天只是来坐坐。你问的那尾有多大，我倒真没量过。 |
| festival.autumn_fishing.text.023 | 久野朔 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.kuno_saku", "required_context_tags": ["companion_present", "not_on_duty"]} | 这里有空位。坐吗？ |
| festival.autumn_fishing.text.024 | 久野朔 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.kuno_saku", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.kuno_saku", "marriage_candidate": true, "adult": true} | 比赛结束了。我现在想和你一起待着。 |
| festival.autumn_fishing.text.025 | 久野朔 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.kuno_saku", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.kuno_saku", "adult": true} | 回农场走哪条公开路都行。今天不赶。 |
| festival.autumn_fishing.text.026 | 久野朔 | decline_contact | {"companion_npc_id": "npc.kuno_saku", "contact_response": "declined"} | 好，那就这样待着。 |
| festival.autumn_fishing.text.027 | 滨野凑 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.hamano_minato", "required_context_tags": ["companion_present", "not_on_duty"]} | 看鱼还是看水？我都能陪一会儿。 |
| festival.autumn_fishing.text.028 | 滨野凑 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.hamano_minato", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.hamano_minato", "marriage_candidate": true, "adult": true} | 要牵手的话，等我把竿放好。你愿意吗？ |
| festival.autumn_fishing.text.029 | 滨野凑 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.hamano_minato", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.hamano_minato", "adult": true} | 今晚回家慢慢讲。我记得你刚才还没说完。 |
| festival.autumn_fishing.text.030 | 滨野凑 | decline_contact | {"companion_npc_id": "npc.hamano_minato", "contact_response": "declined"} | 好，那就这样待着。 |

同行分支优先级：当前配偶→真实交往对象→普通／好友。基础同行分支已覆盖全部18名成年可婚者，见第14节；不能拿别人的恋人台词替换。牵手等邀请提供“接受／保持这样”两项；跳过或拒绝均不扣好感，只有接受分支写真实接触标记。

## 7. 奖励与年度重复

有效参加一局或观看称量：钓鱼大会纪念页；名次解锁金银铜鱼纹收藏；活动鱼全部离开临时池，不产生可出售经济收益。

本轮默认金币、好感、战斗和生产加成均为0；奖励是纪念收藏提案。收藏登记ID不等于现有物品ID。未映射实体物品时不生成物品。首次与每年奖励账本分开，重复点击不重复发放；未领权益跨年保留。

## 8. 邮件预告

发件人：滨野庄吉；前一游戏日早晨发送，同年只发一次。

> **秋钓鱼大会预告**
>
> {date_label}在{venue_label}集合，{cutoff_time}前报名。比赛只看本场钓到的鱼，计时和得分都会写在牌上。也欢迎只来观赛，别把以前的鱼拿来送展。

日期、时间、场地由配置替换，未绑定时不可把占位符直接展示给玩家。修复状态在发送后变化时更新公告，最多追加一次迁场通知。

## 9. 神庙两态与候选地图

| 状态 | 场地规则 |
|---|---|
| ruined | 原候选场地，无惊蛰宫附加活动。 |
| fully_restored | 与荒废状态使用相同活动场地、路线、奖励；不强行加入惊蛰宫。 |

部分修复完全走荒废版本，不新增布置、站位或对白中间态。入口实例锁定场地版本。

| 候选功能空间 | 正式地图ID | 坐标 |
|---|---|---|
| 湖岸公共可达钓点候选带 | null | null |
| 检录与称量桌 | null | null |
| 休息观赛区 | null | null |

候选路线键：`festival.autumn_fishing.route.main`；锚点顺序：festival.autumn_fishing.anchor.venue_1 → festival.autumn_fishing.anchor.stage → festival.autumn_fishing.anchor.result → festival.autumn_fishing.anchor.exit。只表达功能连接需求，不能当作地图已经完成。所有NPC另有独立候选站位键；空间不足就调整配置和分区，不删减出席者。

## 10. 状态机与存档

本场使用 `common_rules.json` 的完整转移表：`SCHEDULED → OPEN → PREPARED → ACTIVE → RESULT → SOCIAL → CLOSED`；只观赏走 `OPEN → SOCIAL`，整场不来为 `SKIPPED`，不可恢复技术错误为 `CANCELLED`。

本场核心控制器：`timed_catch_score`；步骤指针从 `festival.autumn_fishing.step.01` 开始，按上表推进。正式结果只由玩法完成／主动弃权／计时结束回调提交，不能由播放一句对白产生。

保存年度实例、场地快照、56人分工、阶段、正式次数、随机状态、玩法输入、同行与真实接触、展示进度、奖励和退还账本。具体字段与异常恢复见接入指南；保存时机服从主程序，不擅自加即时磁盘存档。

## 11. 本场特殊边界

- 时间到时仍在搏鱼：结束该竿且不计分，无额外工具损失；最后成功时间由权威会话判断。
- 无鱼咬钩/配置无合法鱼种：数据错误立即退赛保留重开资格；不能让玩家白等8分钟。
- 没有鱼竿且借竿适配未做：只观赛，入场前明确提示；正式发布前必须补齐借竿以保证新手参赛。

另适用总规则中迟到、背包满、存读档、失焦、跨年、关系变化、离场再入及全员到场边界。

## 12. 完整56人出席与对白覆盖

| 稳定NPC ID | 姓名 | 岗位／活动 | 基础节日对白 |
|---|---|---|---|
| npc.asakura_masaomi | 朝仓正臣 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.asakura_nao | 朝仓直央 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.asakura_chinatsu | 朝仓千夏 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kuze_moriichi | 久世守一 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kuze_kozumi | 久世小澄 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.fujino_sohei | 藤野宗平 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.fujino_harue | 藤野春枝 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_kosuke | 松原恒介 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_noriko | 松原纪子 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_haruto | 松原晴人 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_rio | 松原莉央 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_yota | 松原叶太 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_shogo | 花井庄吾 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_kano | 花井佳乃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_yui | 花井结衣 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hanai_yu | 花井悠 | 青少年参赛者，家长同行 | 活动前、活动后均已写 |
| npc.mizusawa_shugo | 水泽修吾 | 观众兼可随时离席的必要岗位 | 活动前、活动后均已写 |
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
| npc.hamano_shokichi | 滨野庄吉 | 主持人 | 活动前、活动后均已写 |
| npc.hamano_minato | 滨野凑 | 参赛者 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hamano_konagi | 滨野小凪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_seiichi | 早濑诚一 | 参赛者 | 活动前、活动后均已写 |
| npc.hayase_azusa | 早濑梓 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_itsuki | 早濑树 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_jin | 田所仁 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_sumie | 田所澄江 | 观众／自由交流 | 活动前、活动后均已写 |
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
| npc.urata_minoru | 浦田实 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_yuki | 高桥由纪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_osamu | 高桥修 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saegusa_toshi | 三枝登志 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saegusa_wataru | 三枝航 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_keisuke | 野村圭介 | 岸上观众 | 活动前、活动后均已写 |
| npc.nomura_miho | 野村美穗 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_momo | 野村桃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kuno_saku | 久野朔 | 参赛者 | 活动前、活动后均已写；同行三关系见第14节 |

出席56/56；活动前56/56、活动后56/56。18名成年可婚者每人均有普通同行、交往、婚后三分支。原主持和特殊节点文本保留。

## 13. 明确的指令、守卫与效果

以下为控制器实现合同，不是已有API；不得执行其中的描述文本。

|步骤|输入事件|通过条件|效果|
|---|---|---|---|
|报名|register|rod_or_valid_loan_available|reserve_loan_if_needed|
|准备|confirm_ready|legal_fish_and_points_configured|freeze_seed|
|比赛|land_catch|token_matches_and_landed_before_480s|append_catch_once|
|交回|finish|player_submits_or_timer_expires|freeze_top_three|
|称量颁奖|weigh|trusted_score_ready|commit_rank_once|
|观赏与归还|release|result_committed|clear_temporary_catches_and_return_loan|

候选结果时刻：16:00；候选散场：17:00。预留一小时自由交流，保障玩家能找到未参赛NPC；实际时间仍可配置。

天气备选：天气不允许岸钓时在当日候选有顶公共区办钓具展示、讲鱼和模拟称量；不生成正式钓赛冠军，正式尝试不消耗，参与纪念照常。

## 14. V1.1新增：全员节日对白与完整同行关系

所有句子按原人物性格逐人编写，不套用同一人的口气。活动后句要求NPC实际经历本场主节目或对应天气替代版本；不要求玩家参赛，不默认玩家获胜。同行句需真实同处、已选择该对象且非值班，普通同行不是告白。

### 朝仓正臣｜`npc.asakura_masaomi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.asakura_masaomi.pre | 比赛的规矩写在前面，想参加的人才知道自己答应了什么。我今天先听说明。 |
| 活动后 | festival.autumn_fishing.text.asakura_masaomi.post | 看大家为一个小差别认真讨论，倒也有趣。不过解释完了，还是得留时间喝口茶。 |

### 朝仓直央｜`npc.asakura_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.asakura_nao.pre | 选钓点和选棋路有点像，不能只看眼前方便。不过今天我只在旁边看，不替选手落子。 |
| 活动后 | festival.autumn_fishing.text.asakura_nao.post | 我原以为自己能猜到大家最在意哪一项规则。听了一圈，倒发现答案并不一样。 |
| 普通／好友同行 | festival.autumn_fishing.text.asakura_nao.friend | 你先说觉得哪条规则有意思。我若先解释太多，容易把闲聊弄成一场安排。 |
| 真实交往同行 | festival.autumn_fishing.text.asakura_nao.dating | 今天想与你在一块儿看热闹。我可以少猜一点，直接问你想聊什么。 |
| 当前配偶同行 | festival.autumn_fishing.text.asakura_nao.married | 我想把今天留一点空白，不每次都计划下一件事。和你一起待着，本身也算安排。 |

### 朝仓千夏｜`npc.asakura_chinatsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.asakura_chinatsu.pre | 我今天不拿纸鱼混进来，放心！那会让记分的人头疼，玩笑得挑不添麻烦的地方。 |
| 活动后 | festival.autumn_fishing.text.asakura_chinatsu.post | 大家一认真，连平常话多的人都能安静下来。我嘛，安静过，至于多久就别计时了。 |
| 普通／好友同行 | festival.autumn_fishing.text.asakura_chinatsu.friend | 要不要猜猜谁最想插话？只猜玩笑，不拿别人认真准备的事取乐。 |
| 真实交往同行 | festival.autumn_fishing.text.asakura_chinatsu.dating | 今天不拿你来当小把戏的观众。我想陪你看，也想听你笑得自然一点。 |
| 当前配偶同行 | festival.autumn_fishing.text.asakura_chinatsu.married | 我有个关于纸鱼的笨主意，想先讲给你听。不是考你看穿什么，单纯觉得你会觉得好玩。 |

### 久世守一｜`npc.kuze_moriichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.kuze_moriichi.pre | 我带着空手来，看别人忙。若有人问我的经验，就说我擅长等到可以吃点心。 |
| 活动后 | festival.autumn_fishing.text.kuze_moriichi.post | 今天听懂了几条规矩，没听懂的也问了。总比摆出一副早就知道的脸省心。 |

### 久世小澄｜`npc.kuze_kozumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.kuze_kozumi.pre | 想看比赛就看，不必拿报名来证明自己喜欢。站在旁边，也能有自己的意思。 |
| 活动后 | festival.autumn_fishing.text.kuze_kozumi.post | 有人只问结果，有人一直聊经过。我更想听后者，当然也不用替别人选。 |
| 普通／好友同行 | festival.autumn_fishing.text.kuze_kozumi.friend | 你想问我看懂多少，可以直接问。我不会因为不懂钓鱼，就不肯来过节。 |
| 真实交往同行 | festival.autumn_fishing.text.kuze_kozumi.dating | 我想和你待一会儿，不必一定聊比赛。你愿意说什么，就从那里说起。 |
| 当前配偶同行 | festival.autumn_fishing.text.kuze_kozumi.married | 今天不用总想着帮忙。我想和你有一段谁都不用负责解释什么的空闲。 |

### 藤野宗平｜`npc.fujino_sohei`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.fujino_sohei.pre | 今天我不主持，可以专心看一回了。若忍不住想讲话，你提醒我别抢庄吉的场。 |
| 活动后 | festival.autumn_fishing.text.fujino_sohei.post | 我原本想记个热闹的标题，后来记了几个普通人的问话。这样看起来，也挺像今天。 |

### 藤野春枝｜`npc.fujino_harue`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.fujino_harue.pre | 我想先听规矩，再找地方坐。若只顾着替旁人猜输赢，自己来看的乐趣就少了。 |
| 活动后 | festival.autumn_fishing.text.fujino_harue.post | 这里的人各有各的兴致。我听得开心就够了，不用替谁的神情猜出一段心事。 |

### 松原恒介｜`npc.matsubara_kosuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.matsubara_kosuke.pre | 借用的器材要记清归还，这点我赞成。大家用完都少一件，明年可就难办了。 |
| 活动后 | festival.autumn_fishing.text.matsubara_kosuke.post | 记分的方法算明白了，倒不能顺手拿来估鱼价。今天是活动，我分得清这两本账。 |

### 松原纪子｜`npc.matsubara_noriko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.matsubara_noriko.pre | 围着看时给后面留点空。个子不一样，光说大家都能看见，可不一定算数。 |
| 活动后 | festival.autumn_fishing.text.matsubara_noriko.post | 我本来想替叶太把问题问完，还是让他自己问了。说得慢一点，也不是等不起。 |

### 松原晴人｜`npc.matsubara_haruto`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.matsubara_haruto.pre | 我今天不推销钓鱼本事，免得一句说满，下一句就有人递竿给我。先当个好观众。 |
| 活动后 | festival.autumn_fishing.text.matsubara_haruto.post | 聊结果时最容易顺口夸得太大。我想换个具体的问题问问，才知道人家在意什么。 |
| 普通／好友同行 | festival.autumn_fishing.text.matsubara_haruto.friend | 要是我把自己说得像专家，你就提醒一句。我今天也有不少想听人讲的。 |
| 真实交往同行 | festival.autumn_fishing.text.matsubara_haruto.dating | 看热闹的时候也会想找你说话。不是怕冷场，就是想把心里那一句给你听。 |
| 当前配偶同行 | festival.autumn_fishing.text.matsubara_haruto.married | 我想听听你今天留意到了什么。平常我接话快，这次让你把话慢慢说完。 |

### 松原莉央｜`npc.matsubara_rio`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.matsubara_rio.pre | 我先看怎么算分，免得听到数字就跟着喊。喜欢热闹，也不妨碍把规则弄清楚。 |
| 活动后 | festival.autumn_fishing.text.matsubara_rio.post | 同分该怎么记就怎么记，临时添条件才麻烦。好，账算完了，我也该歇会儿。 |
| 普通／好友同行 | festival.autumn_fishing.text.matsubara_rio.friend | 规则可以一起看，不懂就问。你喜欢谁的准备方式，倒不必先征得我的同意。 |
| 真实交往同行 | festival.autumn_fishing.text.matsubara_rio.dating | 今天不是记账，我也不想一直用核对的口气跟你说话。只是想跟你待着。 |
| 当前配偶同行 | festival.autumn_fishing.text.matsubara_rio.married | 我会忍不住盯着数字，你若想聊别的就说。咱们一起过节，不必每回都顺着我的习惯。 |

### 松原叶太｜`npc.matsubara_yota`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.matsubara_yota.pre | 我想认出今天提到的鱼！要是认错了，先让我再看看，不用立刻替队长公布答案。 |
| 活动后 | festival.autumn_fishing.text.matsubara_yota.post | 有几种我还是没记牢。不过这回报告上写“不知道”，比随便编个威风名字准。 |

### 花井庄吾｜`npc.hanai_shogo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.hanai_shogo.pre | 这回不能拿鱼直接回店里做菜，我知道。看看它们的样子，也够我想一阵子了。 |
| 活动后 | festival.autumn_fishing.text.hanai_shogo.post | 别人聊长度，我差点又接上做法。先不把每条鱼都讲成一盘菜，今天听点别的。 |

### 花井佳乃｜`npc.hanai_kano`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.hanai_kano.pre | 我来给悠鼓劲，也想看自己的热闹。别因为是他妈妈，就把我安排成全程报时的。 |
| 活动后 | festival.autumn_fishing.text.hanai_kano.post | 今天听人争论规则，和我们玩牌时还挺像。谁认真谁就先看清，可不能只挑有利的听。 |

### 花井结衣｜`npc.hanai_yui`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.hanai_yui.pre | 听见鱼的名字，我已经开始想味道了。但今天先学着分清它们，别一律叫好吃的鱼。 |
| 活动后 | festival.autumn_fishing.text.hanai_yui.post | 我记住了一点新的样子。以后想菜名时，至少不会只剩“大鱼”和“小鱼”两种。 |
| 普通／好友同行 | festival.autumn_fishing.text.hanai_yui.friend | 听到鱼名，我脑中先想到吃的。你先讲你想到什么，说不定能把我拐到别处去。 |
| 真实交往同行 | festival.autumn_fishing.text.hanai_yui.dating | 和你一起看这些小事，我总想多问几句。不是非要弄懂，只是喜欢这样聊着。 |
| 当前配偶同行 | festival.autumn_fishing.text.hanai_yui.married | 今天我想先听你的见闻，再说我脑中的新菜名。给彼此留一半话题，这个安排怎么样？ |

### 花井悠｜`npc.hanai_yu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.hanai_yu.pre | 正式上场前我还想再看一遍规则。想参加就认真对待，不需要装作一点也不紧张。 |
| 活动后 | festival.autumn_fishing.text.hanai_yu.post | 紧张过之后，才知道准备和临场不是一回事。今天听明白的，我想留着下回用。 |

### 水泽修吾｜`npc.mizusawa_shugo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.mizusawa_shugo.pre | 我今天来当观众。要是只想聊鱼，就聊鱼，不必把每次见我都变成问诊。 |
| 活动后 | festival.autumn_fishing.text.mizusawa_shugo.post | 有人认真问一件小事，我差点习惯性地分析起来。后来发现，先说没听过也可以。 |

### 水泽奈绪｜`npc.mizusawa_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.mizusawa_nao.pre | 我以前分不清的鱼不少。今天能多认两种就好，不必一来就追上懂行的人。 |
| 活动后 | festival.autumn_fishing.text.mizusawa_nao.post | 听别人说得熟练，还是会有点羡慕。不过我也问出了自己的问题，这就不是白来。 |

### 水泽透｜`npc.mizusawa_toru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.mizusawa_toru.pre | 计时和记分得说清楚。别让人猜最后一下算不算，那不叫考技术，叫添乱。 |
| 活动后 | festival.autumn_fishing.text.mizusawa_toru.post | 规则能核对，争论就有个落点。可别让我来修“运气”，这种东西没有故障说明。 |
| 普通／好友同行 | festival.autumn_fishing.text.mizusawa_toru.friend | 我可以陪你看规则，但别叫我猜运气。想听吐槽倒有，先看你愿不愿意听。 |
| 真实交往同行 | festival.autumn_fishing.text.mizusawa_toru.dating | 今天和你一起就挺好。热闹听一阵，安静待一阵，不必一直找节目。 |
| 当前配偶同行 | festival.autumn_fishing.text.mizusawa_toru.married | 有意见我会说，你也照样说。一起过节不用替对方把每句话磨成好听的样子。 |

### 柏木信彦｜`npc.kashiwagi_nobuhiko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.kashiwagi_nobuhiko.pre | 先说明只取前三尾，比结束后才说公平。选手和观众都知道规则，才好一起看。 |
| 活动后 | festival.autumn_fishing.text.kashiwagi_nobuhiko.post | 有人问为什么这么算，不是故意添麻烦。问清楚以后再不同意，也比误会着好。 |

### 柏木美纪｜`npc.kashiwagi_miki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.kashiwagi_miki.pre | 钓鱼故事很容易讲出一条越来越大的鱼。今天我想听普通的版本，也让人觉得有趣。 |
| 活动后 | festival.autumn_fishing.text.kashiwagi_miki.post | 我脑中已经想好一个夸张结尾了。可若不是讲故事的场合，就不把它当真事说。 |

### 柏木纱穗｜`npc.kashiwagi_saho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.kashiwagi_saho.pre | 你会先看谁准备得从容，还是先看规则？我想猜一猜，但猜错了你可以直说。 |
| 活动后 | festival.autumn_fishing.text.kashiwagi_saho.post | 我留意到大家问的问题差别很大。想弄懂一个人的兴趣，光记他的答案还不够。 |
| 普通／好友同行 | festival.autumn_fishing.text.kashiwagi_saho.friend | 你会留意什么，我想听真实的答案。随便看看也可以，不用因为我问就想得很复杂。 |
| 真实交往同行 | festival.autumn_fishing.text.kashiwagi_saho.dating | 我有点想让你多分一点注意给我。可以吗？你想继续看，也直接告诉我。 |
| 当前配偶同行 | festival.autumn_fishing.text.kashiwagi_saho.married | 我想把我们今天聊的事记得仔细一点。可你不用为了让我满意，每个细节都说成和我一样。 |

### 柏木铃｜`npc.kashiwagi_suzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.kashiwagi_suzu.pre | 鱼的花纹不都一样。我想挑一小块画，不一定非要把整条塞进纸里。 |
| 活动后 | festival.autumn_fishing.text.kashiwagi_suzu.post | 想画得像鱼，也可以留一点没画完的地方。空白不是水，还是纸自己的颜色。 |

### 黑川源藏｜`npc.kurokawa_genzo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.kurokawa_genzo.pre | 借的竿也得当自己的东西看待，用完好好交还。工具结实，不等于经得起随便放。 |
| 活动后 | festival.autumn_fishing.text.kurokawa_genzo.post | 听人把规则讲清楚，倒挺痛快。不能含糊的地方，就别拿一句差不多带过去。 |

### 黑川铃音｜`npc.kurokawa_suzune`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.kurokawa_suzune.pre | 鱼纹有些很细，远看反而先看到轮廓。我想把这种差别记下来，先不急着想用处。 |
| 活动后 | festival.autumn_fishing.text.kurokawa_suzune.post | 今天最想记住的是形状，不只是名字。慢慢看，细处才不会都混成一种样子。 |
| 普通／好友同行 | festival.autumn_fishing.text.kurokawa_suzune.friend | 你若看到有意思的形状，可以指给我。不懂怎么形容也没关系，我也常想一会儿。 |
| 真实交往同行 | festival.autumn_fishing.text.kurokawa_suzune.dating | 我想和你慢慢看，不急着把每一点喜欢说成有用的发现。你觉得怎样？ |
| 当前配偶同行 | festival.autumn_fishing.text.kurokawa_suzune.married | 今天想把我的小发现多讲给你听。没有惊喜的成品，只有一些还没想完的念头。 |

### 片桐岳｜`npc.katagiri_gaku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.katagiri_gaku.pre | 今天我在旁边看，别一听我说加油就替我报个名。我也想认真学学人家怎么准备。 |
| 活动后 | festival.autumn_fishing.text.katagiri_gaku.post | 有些本事不是嗓门大就行。我这句说得响一点，是提醒自己记住，不是要抢场。 |
| 普通／好友同行 | festival.autumn_fishing.text.katagiri_gaku.friend | 我想问的问题可能有点直，你也别替我圆。不会就问，总比装会强。 |
| 真实交往同行 | festival.autumn_fishing.text.katagiri_gaku.dating | 和你一起当观众也挺好。今天不用急着证明什么，想说话就找你说。 |
| 当前配偶同行 | festival.autumn_fishing.text.katagiri_gaku.married | 我有时候连歇着都像在较劲。今天想试着不急，和你一起把这份空闲过完。 |

### 森田哲夫｜`npc.morita_tetsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.morita_tetsuo.pre | 器材的支架要稳，放下拿起也得顺手。我想看看它们怎么摆，不去随便动别人的。 |
| 活动后 | festival.autumn_fishing.text.morita_tetsuo.post | 看着别人收器材，才知道哪个位置用着顺。画得齐整，和拿得方便，有时不是一回事。 |

### 森田文枝｜`npc.morita_fumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.morita_fumie.pre | 我喜欢鱼身上那些不匀的颜色。若全涂成一样鲜艳，反而少了点我想看的。 |
| 活动后 | festival.autumn_fishing.text.morita_fumie.post | 今天看得最多的是形状和配色，倒没一直惦记名次。每个人都能有自己的看法吧。 |

### 森田真帆｜`npc.morita_maho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.morita_maho.pre | 我想看看器材怎么摆，但不会一上来就帮人改。先问一句，省得热心给人添乱。 |
| 活动后 | festival.autumn_fishing.text.morita_maho.post | 有个小地方让我很想动手试试。我先记住，别把人家节日的器材当自己的工作台。 |
| 普通／好友同行 | festival.autumn_fishing.text.morita_maho.friend | 一起看没问题，想换地方你就说。我也会说自己的主意，不让你一直猜。 |
| 真实交往同行 | festival.autumn_fishing.text.morita_maho.dating | 今天想陪你，手上的活不往这里搬。你有什么想聊的，咱们慢慢讲。 |
| 当前配偶同行 | festival.autumn_fishing.text.morita_maho.married | 我发现自己又在想怎样改器材了。先停一下，今天这段时间，我更想和你一起用。 |

### 滨野庄吉｜`npc.hamano_shokichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.hamano_shokichi.pre | 先把今天怎么算分讲清，我的旧故事可以晚点说。故事再长，也不能替代规则。 |
| 活动后 | festival.autumn_fishing.text.hamano_shokichi.post | 大家记住的若不止一串名次，我就挺高兴。想问鱼，想问这一天，都可以慢慢聊。 |

### 滨野凑｜`npc.hamano_minato`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.hamano_minato.pre | 我会认真准备，动作慢不代表没想好。开始前还没计时，这会儿不必跟着紧张。 |
| 活动后 | festival.autumn_fishing.text.hamano_minato.post | 今天该认真的地方认真过了，剩下的就歇一会儿。你想聊哪种鱼，我可以听听。 |
| 普通／好友同行 | festival.autumn_fishing.text.hamano_minato.friend | 你想聊鱼，还是只想找个伴？都行，我不要求一起待着得先有个话题。 |
| 真实交往同行 | festival.autumn_fishing.text.hamano_minato.dating | 平常等鱼能等很久，今天和你说话，倒不觉得要算过去多少时间。 |
| 当前配偶同行 | festival.autumn_fishing.text.hamano_minato.married | 我想陪你把这段空闲过慢一点。家里的事还在，咱们也可以有一会儿不忙着回想它。 |

### 滨野小凪｜`npc.hamano_konagi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.hamano_konagi.pre | 外公常说鱼有这么大。我想先学会看长度，免得每回只能跟着他的手比划。 |
| 活动后 | festival.autumn_fishing.text.hamano_konagi.post | 有了量法，就不必靠谁张开手比较宽。我还没全记住，会先把不会的问清楚。 |

### 早濑诚一｜`npc.hayase_seiichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.hayase_seiichi.pre | 开放范围和截止判定我都要先看。不能因为熟悉这里，就把自己的习惯当成比赛规矩。 |
| 活动后 | festival.autumn_fishing.text.hayase_seiichi.post | 今天的说明里有些细处值得记着。经验能帮忙，却不能替别人省掉该听的一句话。 |

### 早濑梓｜`npc.hayase_azusa`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.hayase_azusa.pre | 我想看看大家等的时候会做什么。安静也有好多种，有的人光是眉毛就忙起来了。 |
| 活动后 | festival.autumn_fishing.text.hayase_azusa.post | 来这里不一定只记鱼。我看了不少人的小动作，有意思，但不偷偷拿来取笑谁。 |

### 早濑树｜`npc.hayase_itsuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.hayase_itsuki.pre | 我不是来替父亲解释的。他的做法可以问他，我也有自己想看的地方。 |
| 活动后 | festival.autumn_fishing.text.hayase_itsuki.post | 有些问题我本来怕问得幼稚，听别人也在问，倒敢把话说完整了。 |

### 田所仁｜`npc.tadokoro_jin`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.tadokoro_jin.pre | 种地的人也想看看钓鱼。不过等会儿别让我一张嘴，又拿它和收成比起来。 |
| 活动后 | festival.autumn_fishing.text.tadokoro_jin.post | 听人聊时机和耐心，我总忍不住想到田里。相像的地方有，也不能当成一回事。 |

### 田所澄江｜`npc.tadokoro_sumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.tadokoro_sumie.pre | 我今天不替谁看东西，只想好好当观众。要是想坐下来，还会自己找位置的。 |
| 活动后 | festival.autumn_fishing.text.tadokoro_sumie.post | 不用忙着分拣，倒能注意到许多平常略过的事。这样的空闲，我还想再留几回。 |

### 田所日和｜`npc.tadokoro_hiyori`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.tadokoro_hiyori.pre | 这回我在旁边看，也会认真看。喊加油归喊加油，不能把自己的主意塞给选手。 |
| 活动后 | festival.autumn_fishing.text.tadokoro_hiyori.post | 看到别人较真我也来劲，但规则讲清楚了，就得照着来，不能凭声音大改结果。 |
| 普通／好友同行 | festival.autumn_fishing.text.tadokoro_hiyori.friend | 你喜欢认真看，我就认真陪；想开个玩笑也行，别拿别人的失误起哄就好。 |
| 真实交往同行 | festival.autumn_fishing.text.tadokoro_hiyori.dating | 今天没拉你比赛，是想好好和你待着。我不会每次都把喜欢说成挑战的。 |
| 当前配偶同行 | festival.autumn_fishing.text.tadokoro_hiyori.married | 我有不少想法，也想听你的。今天咱们别急着比谁更有道理，先把话都说完。 |

### 织部沙耶｜`npc.oribe_saya`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.oribe_saya.pre | 鱼的颜色有些只是一点变化，我反而喜欢那种细处。看热闹也可以看得慢一点。 |
| 活动后 | festival.autumn_fishing.text.oribe_saya.post | 今天记住的颜色不算艳，却耐看。要不要用在布上，我还想再琢磨，不急着决定。 |
| 普通／好友同行 | festival.autumn_fishing.text.oribe_saya.friend | 看得慢一点，能注意到别的东西。你想聊颜色，我愿意；想聊别的，也听听。 |
| 真实交往同行 | festival.autumn_fishing.text.oribe_saya.dating | 今天能和你一起闲看，我很喜欢。好看的东西不少，舒服的陪伴也一样难得。 |
| 当前配偶同行 | festival.autumn_fishing.text.oribe_saya.married | 我们不必对每样东西都看法相同。能各自喜欢，还愿意把感受讲给对方，我就很享受。 |

### 织部杏｜`npc.oribe_anzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.oribe_anzu.pre | 今天若有人问我什么招财好运，我可答不上来。规矩倒写在这里，咱们可以一起看。 |
| 活动后 | festival.autumn_fishing.text.oribe_anzu.post | 听完计分，再听大家的感想，原来喜欢一场活动也不必先会参加。这样挺好。 |

### 橘悠真｜`npc.tachibana_yuma`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.tachibana_yuma.pre | 观赛小队已就位！放心，我只负责给气氛添一点声，不会擅自宣布谁是水边勇者。 |
| 活动后 | festival.autumn_fishing.text.tachibana_yuma.post | 今天的记录里想加一句：没站上赛位的人，也各自看出了不同的热闹。 |
| 普通／好友同行 | festival.autumn_fishing.text.tachibana_yuma.friend | 今天的同行不设任务目标。若想听我的观赛报告，你得允许它有一点夸张标题。 |
| 真实交往同行 | festival.autumn_fishing.text.tachibana_yuma.dating | 我想陪你看，也想当你愿意找来说话的人。这回不借什么任务名义了。 |
| 当前配偶同行 | festival.autumn_fishing.text.tachibana_yuma.married | 今天的小记录咱们可以各写一段。我想知道你眼里的热闹，和我看见的哪里不一样。 |

### 榊怜司｜`npc.sakaki_reiji`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.sakaki_reiji.pre | 能坐着看，我就多看一会儿。别拿我没报名说事，当观众也不需要交什么勇气证明。 |
| 活动后 | festival.autumn_fishing.text.sakaki_reiji.post | 规则里有几处挺像游戏。我有意见可以聊，不过先说，不等于答应明年上场。 |
| 普通／好友同行 | festival.autumn_fishing.text.sakaki_reiji.friend | 我能陪着看，不代表突然想报名。你有自己的兴致也继续，不用忙着改造我。 |
| 真实交往同行 | festival.autumn_fishing.text.sakaki_reiji.dating | 你在旁边，我就不急着找下一件事。想聊就聊，安静也不算把约会浪费了。 |
| 当前配偶同行 | festival.autumn_fishing.text.sakaki_reiji.married | 我喜欢这种能各看各的，又随时能跟你搭一句话的感觉。用不着时时做同一件事。 |

### 片山辰夫｜`npc.katayama_tatsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.katayama_tatsuo.pre | 我能把“请看这边”喊得很有架势，不过今天还是把声音留给主持人。先忍一忍。 |
| 活动后 | festival.autumn_fishing.text.katayama_tatsuo.post | 做观众得会接住停顿，可不能每次都趁机插一句。今天我觉得自己忍得不错。 |

### 片山文｜`npc.katayama_fumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.katayama_fumi.pre | 同分怎么判，先给我看清楚。别等大家认真起来，才说只是玩玩不用计较。 |
| 活动后 | festival.autumn_fishing.text.katayama_fumi.post | 讲规则的时候认真，散场的时候也能轻松。输赢有边界，热闹才不会变成胡搅蛮缠。 |

### 佐伯史郎｜`npc.saeki_shiro`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.saeki_shiro.pre | 我熟悉昆虫，不代表鱼也全懂。今天若答不上来，就老老实实听懂行的人讲。 |
| 活动后 | festival.autumn_fishing.text.saeki_shiro.post | 不同领域也有相似的记录习惯。不过相似不是相同，不能凭这一点就抢着下结论。 |

### 南条律｜`npc.nanjo_ritsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.nanjo_ritsu.pre | 鱼种不同，尺寸直接比会有差别。我想先把换算弄懂，再看大家怎样讨论结果。 |
| 活动后 | festival.autumn_fishing.text.nanjo_ritsu.post | 我差点把每个问题都记下来，后来发现自己的笔还拿反了。记录再认真，也会有这种事。 |
| 普通／好友同行 | festival.autumn_fishing.text.nanjo_ritsu.friend | 我想把计分方式讲清楚，不过先问一句，你是想听这个，还是只想随便聊？ |
| 真实交往同行 | festival.autumn_fishing.text.nanjo_ritsu.dating | 我会忍不住留意许多细节，但也想留意你想说什么。你可以把话题带到别的地方。 |
| 当前配偶同行 | festival.autumn_fishing.text.nanjo_ritsu.married | 今天若漏掉一项记录，我大概还是会惦记。不过和你聊天时漏掉的，我愿意晚点再补。 |

### 浦田岩男｜`npc.urata_iwao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.urata_iwao.pre | 公用器材谁拿、谁还，说清楚最省心。我在旁边看看，不会替人擅自改装。 |
| 活动后 | festival.autumn_fishing.text.urata_iwao.post | 收拾时听听使用者怎么说，往往比自己猜有用。今天不急着把所有意见都变成修理活。 |

### 浦田实｜`npc.urata_minoru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.urata_minoru.pre | 我来看看鱼，不代表突然爱上出海了。喜欢在岸上听人聊，也算很认真地参加吧。 |
| 活动后 | festival.autumn_fishing.text.urata_minoru.post | 和种菜不一样的门道不少。我听懂一两处就高兴，不急着给自己添个钓鱼高手的名字。 |

### 高桥由纪｜`npc.takahashi_yuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.takahashi_yuki.pre | 规则里写的并列就该保留。表格若放不下两个名字，该改的是表格，不是人的名次。 |
| 活动后 | festival.autumn_fishing.text.takahashi_yuki.post | 有人想核对，就给他看清楚。公平不是一句我都一样处理，而是有据可查。 |

### 高桥修｜`npc.takahashi_osamu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.takahashi_osamu.pre | 有地方坐，又有人把规矩说明白，这活动对观众挺友好。我先慢慢看，不忙着报名。 |
| 活动后 | festival.autumn_fishing.text.takahashi_osamu.post | 脑子跟着算过几回，算累了就歇。来过节，不需要把自己也考个及格。 |

### 三枝登志｜`npc.saegusa_toshi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.saegusa_toshi.pre | 我想站着看时就站，想歇时就坐。你告诉我哪边不挡路，比替我决定有用。 |
| 活动后 | festival.autumn_fishing.text.saegusa_toshi.post | 今天听了些新说法，有兴趣的我还会问。可别见我点头，就以为全都已经懂了。 |

### 三枝航｜`npc.saegusa_wataru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.saegusa_wataru.pre | 姨母想看哪一处，她会自己挑。我也有点想弄懂这个分数换算，正好趁今天问清。 |
| 活动后 | festival.autumn_fishing.text.saegusa_wataru.post | 把一件小规则弄明白挺舒服。接下来我想只当观众，不再给每件事列检查表。 |

### 野村圭介｜`npc.nomura_keisuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.nomura_keisuke.pre | 我不太懂怎么分高低，但桃若有想看的，我能陪她认真看一会儿。 |
| 活动后 | festival.autumn_fishing.text.nomura_keisuke.post | 今天记得最清楚的，是家里人各自问了什么。没有买点纪念物，也不算空着回去。 |

### 野村美穗｜`npc.nomura_miho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.nomura_miho.pre | 小时候听过的钓鱼故事，和这里的说法有点不同。我想先听完，再说自己记得的。 |
| 活动后 | festival.autumn_fishing.text.nomura_miho.post | 那些不一样的叫法拿来聊天挺有趣。只是说另一种习惯，不必变成谁更懂的比赛。 |

### 野村桃｜`npc.nomura_momo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.nomura_momo.pre | 我想认一认鱼的样子。喜欢也不用带回家，有些东西就在原来的地方过得好。 |
| 活动后 | festival.autumn_fishing.text.nomura_momo.post | 今天想画的鱼有好几种。我先画一张给朋友看，这样不用每人都拿走什么。 |

### 久野朔｜`npc.kuno_saku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_fishing.text.kuno_saku.pre | 报名的事我会照规矩来。平常熟悉地形，今天也不能走没有开放的路。 |
| 活动后 | festival.autumn_fishing.text.kuno_saku.post | 有些事听明白以后，就不必再说满一页。我想记下有用的，剩下的慢慢看。 |
| 普通／好友同行 | festival.autumn_fishing.text.kuno_saku.friend | 我话不多，你有想问的就问。不懂的我也会说，不替自己添本事。 |
| 真实交往同行 | festival.autumn_fishing.text.kuno_saku.dating | 今天想和你待在同一处。不是为了看得更清楚，是想离你近一点。 |
| 当前配偶同行 | festival.autumn_fishing.text.kuno_saku.married | 我想听你说今天。哪一件事都行，不一定得是能记进成绩里的事。 |

新增166条：56×2条前后对白＋18×3条同行分支。旧主持、规则、胜负、两态和少数人物专属节点仍按各自硬条件调用，不由新基础句代替。


# V1.2 年度扩展

## 秋钓鱼大会

### B套：水面观察卡

候选入口：`festival.autumn_fishing.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“下竿前先看几张水纹图。挑喜欢的便好，可别拿它当我偷偷报的鱼情。”

**本段岗位**：主持滨野庄吉；图板/道具协助：滨野凑。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 平纹、细纹、圆纹三张水面图板依次揭开。
2. 主持将图板并排，只讲形状；不推断下方有哪种鱼。
3. 玩家选一个留在年度页；真实水面或天气替代场地都用同一组画卡。

| 选择 | 确认反馈 |
|---|---|
| 平纹 | 平纹图记入观察页。 |
| 细纹 | 细纹图记入观察页。 |
| 圆纹 | 圆纹图记入观察页。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“看水纹有看水纹的趣味。正式局的时间和渔获，照公布的规则来记。”

**预告邮件附文**：今年赛前加了水面观察卡；图板不提供鱼种线索或咬钩加成，观赛者也能参加。
### C套：器具示范台

候选入口：`festival.autumn_fishing.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“今天这张台子讲浮漂、收线和放归。只看就行，正式比赛到另一处再确认。”

**本段岗位**：主持滨野庄吉；图板/道具协助：滨野凑。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 工作人员用展示杆演示浮漂起伏，以图标说明当前只看示范。
2. 画面依次展示收线与放归；无实际鱼获、背包鱼或玩家操作成绩。
3. 三张图并列，玩家选喜欢的一项或跳过，不据此选择比赛策略。

| 选择 | 确认反馈 |
|---|---|
| 浮漂 | 浮漂示范图收进年度页。 |
| 收线 | 收线示范图收进年度页。 |
| 放归 | 放归示范图收进年度页。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“演示结束了。记得多少不用考，报名和只观赛的安排都在节目牌上。”

**预告邮件附文**：今年增设器具与放归示范，使用活动展示物，不耗自己的鱼饵，也不改变正式局时限。

### 56人年度主题对白

B/C句均用于已公布主题、核心开始前；不要求恋爱，不消耗每日普通交谈次数。

| 人物 | B套 | C套 |
|---|---|---|
| 朝仓正臣 | 我想选细纹。远看并不显眼，靠近才见层次，留在年度页上应该很耐看。 | 三段演示各有用处，我想先看放归。活动有开始，也要把结束的动作交代清楚。 |
| 朝仓直央 | 我偏向平纹。你若觉得太平淡，也可以选别的；这次三张图里没有我偷偷藏好的答案。 | 我想看浮漂。安安静静停在那儿，却很容易让人一直等它动，倒有一点谈话的意思。 |
| 朝仓千夏 | 圆纹吧，像有人在水上画了个不太圆的圈。纸上的圈不会抓人，你放心看就好了。 | 我想看放归，小动画里的鱼会不会转身？这是好奇，可不是准备给鱼安排谢幕台词。 |
| 久世守一 | 平纹好，眼睛不必忙着跟线条跑。选完这张，正好腾出精神想一想点心在哪儿。 | 浮漂那段吧。要是它静着，我也陪它静着，别先断定老头已经睡着了。 |
| 久世小澄 | 细纹。挤在一起却各有方向，我喜欢这样的线。图画得再像，也替不了眼前真实的水。 | 我想看放归。把动作看完整就好，不必非给它配上一段很大的感想。 |
| 藤野宗平 | 圆纹有向外展开的气势，放在纪念页上应该醒目！我选这个，别人可不必跟着村长选。 | 三段都安排得明白，介绍就不用我再加长了。我想看收线，看看短短一段怎样讲清动作。 |
| 藤野春枝 | 我选平纹，看着舒服。待会儿别人挑了不同的，凑在一起看应该也有趣。 | 放归那段我想看。今天来过节，看看别人怎样演示，也算好好给自己留了一会儿闲。 |
| 松原恒介 | 细纹吧，一张图能看出不少变化。年度页就占这么一点地方，也没显得敷衍。 | 我想看收线，收得妥当，下回再用就省事。我只是说自己的习惯，鱼的事得听懂行的。 |
| 松原纪子 | 圆纹一圈圈的，看着挺整齐。我先选自己的，别人的那张等人家开口再说。 | 浮漂那段我好奇。平时听广播时手里也闲不住，这回想看看自己能不能只看，不顺手忙别的。 |
| 松原晴人 | 细纹，看起来轻轻的，适合一句不太吵的夸奖。真好不好看，等看见图再认真说。 | 我想看放归，收尾做得干净也很好看。先说清，我夸的是节目题目，还没开始替它鼓掌呢。 |
| 松原莉央 | 平纹。线少一点，记号也清爽。我选它不代表我没认真看，只是偏好简单的。 | 收线那张，我想看过程交代得清不清楚。名字再漂亮，少了关键一步也不好懂。 |
| 松原叶太 | 圆纹！像水面秘密徽章。我知道它不告诉我哪里有大鱼，只负责在纪念页上好看。 | 浮漂演示我想看！名字像个能侦察的队员，不过我会先听规则，不给它加秘密能力。 |
| 花井庄吾 | 细纹有点像一碗清汤轻轻晃一下。你看，我又想到吃的了，水面图也没能拦住我。 | 放归那段吧。今天借这个机会看看鱼的样子，脑子里不必每次都跟着跑出一道菜。 |
| 花井佳乃 | 圆纹看着热闹，我就挑它。谁也选这张？你不用报给我，今天不拼这种消息。 | 收线我想看，动作要是利落，比听一大串介绍还清楚。待会儿我也想安静当一会儿观众。 |
| 花井结衣 | 圆纹像从小点慢慢画大的一只盘子。好啦，是水面图，不用真的拿来摆菜。 | 放归那段！我想看看画里的鱼怎么转身，比我拿勺子比画肯定清楚得多。 |
| 花井悠 | 细纹吧。我想认真看一看这些线的区别，挑纪念图和正式比赛是两件事，这个我记得。 | 我想先看收线那张，自己没看清的地方就承认。不是做出很懂的样子才算认真。 |
| 水泽修吾 | 平纹看着安静，我会选它。就这么坐着看图，也不一定要从里面找一个待解决的问题。 | 放归那段我想看完。把一件事好好做完的动作，有时比开头那一下更让我留意。 |
| 水泽奈绪 | 圆纹让我想起练节拍时一个接一个的圈。我还想多看细纹，先别急着替我作决定。 | 浮漂、收线、放归，我想从浮漂看起。不熟悉也没关系，今天本来就可以慢慢看懂。 |
| 水泽透 | 平纹。图上的线少，并不代表画得省事；把不需要的东西去掉，也得有判断。 | 收线那段。图和动画要是能把次序说清，就比一排好听的形容词管用。 |
| 柏木信彦 | 我会选细纹，看看一类变化如何被画成简单线条。选图不是答题，喜欢圆的也不需要改正。 | 我想看收线，示范有没有让外行看明白，得从第一步看起，不能只看最后做成了什么。 |
| 柏木美纪 | 圆纹像个故事从一句话散开，不过这是我的联想。今天不准备把它讲成什么古老传说。 | 放归那段适合留一个安静结尾。我想看画面自己怎样表达，先不替它配满旁白。 |
| 柏木纱穗 | 细纹。我会记住自己选它的理由，也有点想知道你的。不过你可以等想说的时候再讲。 | 浮漂那段我感兴趣。等待一个小变化很容易专心，但看完以后想做什么，仍可以重新决定。 |
| 柏木铃 | 圆纹像水下面有人轻轻敲了一下。只是我想象的，图里也可以什么人都没有。 | 放归那张会给鱼留一块空地方吗？我想看它游进去，画面不用每个角落都塞满。 |
| 黑川源藏 | 细纹吧，线的疏密看着有意思。看图不用急着下判断，先把样子看全再说。 | 收线的示范我想看。做熟的人容易觉得一带而过就够，外行可不一定跟得上那一步。 |
| 黑川铃音 | 我想选细纹，细小的变化常要多看一眼才注意得到。今天可以慢慢挑，我挺喜欢。 | 浮漂那段让我好奇。不是想知道比赛结果，只想看画面怎样把一个小动作表达清楚。 |
| 片桐岳 | 圆纹看着有劲！不过这次选图不能练出手艺，我还是知道的，喜欢就痛快选一张。 | 我想看收线，手上的动作总让我想看清。不会就先看，不急着拍胸脯说交给我。 |
| 森田哲夫 | 平纹，线清楚就行。我会留意图面怎么安排，不打算拿木工那套判断鱼躲在哪里。 | 收线那段，看动作省不省力。先看演示，再想理由，比凭名字猜要实在。 |
| 森田文枝 | 圆纹有趣，我喜欢看形状往外展开。要我挑纪念图，就别顺便问什么样才够稳重。 | 我想看放归，有个干净的结束挺好。喜欢哪段就看哪段，这种安排让我自在。 |
| 森田真帆 | 细纹！看线条怎么挤在一起，我很容易想动手画。不过先看现成的，不抢人家的展示。 | 收线那段我想看，手怎么动很有意思。不是自己的行当，我会把急着动手的劲先收住。 |
| 滨野庄吉 | 圆纹吧，看着就容易开口讲故事。你若问它说明有什么鱼，我可不能凭一张图给你吹出来。 | 放归我想多看看。演示要把最后一段也做明白，不能光顾着前面热闹，这点我赞成。 |
| 滨野凑 | 平纹适合我，安安静静放着也挺好。别问选它是不是知道什么诀窍，我只是看着顺眼。 | 浮漂那段吧。我看东西慢，正好；不过演示慢不慢，还得让人家按自己的节奏来。 |
| 滨野小凪 | 圆纹，我想看最外面的圈会画到哪里。选了以后不会告诉我们鱼在哪里，对吧？我先记清。 | 我想看放归，鱼从哪边离开，我会认真看。动画的事就是动画，我不会说今天真的发生过。 |
| 早濑诚一 | 细纹。图示用于看形状，实际情形要另看现场，这两个用途分清楚就没什么难的。 | 收线那段我想核对先后。不过我熟悉的做法不一定只有一种，先把演示完整看过。 |
| 早濑梓 | 圆纹像把一个小点逗开了花，我喜欢。是不是画得很规矩倒没关系，图卡可以有自己的样子。 | 放归那段，我想看最后那个转身。想象不出也没关系，等动画自己演给我们看。 |
| 早濑树 | 细纹值得多看，差一点就会当成同样的线。只是看图我也愿意认真，不需要别人来给分。 | 浮漂那段我想看，不用因为我年纪小就只给我看最短的。我看不懂会自己问。 |
| 田所仁 | 圆纹像一圈一圈往外长，我看着高兴。不过这回不比大，选图也不用拎我的筐来作证。 | 收线那段，和我熟悉的活差得挺远，正好看看。承认外行也没什么，谁都不是样样会。 |
| 田所澄江 | 平纹让我觉得舒服，先选这张。等会儿听别人怎么挑也有意思，不过不必替我换成热闹的。 | 放归那段我想看，忙过之后放下手的动作很有味道。别笑我，普通画面也能让人认真看。 |
| 田所日和 | 圆纹，干脆！这张不影响比赛，那就只按喜欢选。真要较量，还得回到正式规矩里。 | 我想看收线，动作有没有利落地接上，我最容易盯住这个。只是观摩，我不替人当教练。 |
| 织部沙耶 | 细纹很合我意，疏密让一块平面也有了轻重。我愿意花时间看，不急着给它找用途。 | 放归的画面我想看看，动作结束以后留下什么也重要。我希望它别把每一处都填得太满。 |
| 织部杏 | 平纹，我喜欢清楚点的。别说我选了静水就一定心静，手里还有杂事也不妨碍喜欢它。 | 浮漂那段吧。有人问我哪一段能带好运，我就请他挑喜欢的，演示没有这种承诺。 |
| 橘悠真 | 圆纹，水面信号的感觉很足！这是我瞎起的称呼，可别当成找鱼暗号，规则里可没有。 | 收线演示，像把一项任务妥当地收回来。我想看清楚，可不会看完就宣布自己精通了。 |
| 榊怜司 | 平纹，清爽。我不想为挑一张纪念图开个讨论会，看着顺眼就能结束，很好。 | 收线那段动画我想看，动作衔接值得琢磨。别误会，我在看演示怎么做，不是突然想报名比赛。 |
| 片山辰夫 | 圆纹有展开的气势，适合作为登场前的一小段想象。你放心，我不会站到图板前挡住大家。 | 放归也可以是漂亮的谢幕，收得住才好看。我先当观众，不能替人家的动画再加三遍退场。 |
| 片山文 | 细纹吧。说好了没有加成，那就别有人看我挑得认真，又问是不是研究出了赢法。 | 收线那段，我想看得明白。看不懂就问，跟谁年纪大没关系，别含含糊糊替我点头。 |
| 佐伯史郎 | 圆纹很容易让人猜起因，我会提醒自己这是图示。今天先欣赏画法，研究问题另找证据。 | 放归那段我有兴趣，不过动画展示到哪一步，我就只谈哪一步，不往外添一串未经证实的结论。 |
| 南条律 | 细纹，我想看看重复线条怎样表示水面。它不对应鱼种，这条我记得，只记录我的选择。 | 浮漂那段，我会留意每个动作。要是开始讲得太密，你可以提醒我，今天也给眼睛留点时间。 |
| 浦田岩男 | 平纹。我喜欢一眼能看清的东西，不必每一张纪念图都安排得很热闹。 | 收线那段想看看，收起东西的动作里也能看出习惯。不过懂修船，不等于所有渔具都由我来教。 |
| 浦田实 | 细纹挺好，我在这里看图就很自在。喜欢水面的样子，和想不想坐船可不是一回事。 | 浮漂那段我有点兴趣，看演示不用真上水面吧？那就很好，岸上也有很多值得看的东西。 |
| 高桥由纪 | 平纹，放进年度页清楚。今天挑这张只记我喜欢什么，不用整理成全村统计表。 | 放归那段我想看。结束也有自己完整的顺序，不能只忙着清点，把别人还在看的画面催掉。 |
| 高桥修 | 平纹。这名字听着就不忙，我喜欢。选完还可以发会儿呆，也没人要我证明观察得多认真。 | 浮漂吧，看着一个东西暂时不动也有意思。动起来我会看，没动也不用替它着急。 |
| 三枝登志 | 圆纹，看着有趣，我自己挑就行。别替我选最简单的图，我只是年纪大，眼睛还想看新鲜。 | 放归那段吧，我想知道最后怎么演。看完喜欢就喜欢，不用拉我总结一个适合老人的道理。 |
| 三枝航 | 细纹，我容易注意到重复里的区别。只选一张的话也不难，不必先替所有人列出利弊。 | 浮漂那段我想看。今天可以专心看一段不由我负责的过程，清单先收起来一会儿。 |
| 野村圭介 | 平纹，简单却不空。我做小东西常觉得要多加点才像样，这种图倒让我想多看一眼。 | 收线的短动画我有兴趣。把一件普通动作说清楚，就是很实在的本事，不必演得特别大。 |
| 野村美穗 | 圆纹。我喜欢看同样的东西被画出不同的感觉，也不用猜自己选得像不像本地人。 | 放归那段我想看，结尾留一点余地会让我舒服。别人喜欢热闹的，也不用跟我改成一样。 |
| 野村桃 | 圆纹像小动物在水上留下的脚印。我知道那不是真的脚印，是我觉得像，画册里可以这样想吧？ | 放归那段！我想看鱼往外游，不把喜欢的小东西都留在手里，也能一直觉得它好看。 |
| 久野朔 | 细纹。图上的方向值得看，但不拿来代替真实水面的判断。纪念页选它就好。 | 浮漂那段。我想看很小的变化怎样被画出来，动作少，也可以看得久。 |


## 个人剧情挂接

每条只在原事件真实完成、当前关系合格且玩家主动选择回顾时调用；细节条件见10号文件与JSON。

| 人物 | 原事件ID | 事件 | 当前关系要求 | 对白 |
|---|---|---|---|---|
| 久世小澄 | npc.kuze_kozumi.heart_06 | 不需要替我选 | 不限当前关系 | 来钓鱼大会，我反倒想起那回听鸟。一阵普通杂音，起初没听清。我后来承认自己也会认错，没什么可替我圆的。 |
| 久世小澄 | npc.kuze_kozumi.heart_20 | 没有名字的那一页 | 该NPC为当前配偶 | 讲观察，我就想起我们没认出的那声鸟叫。名字没填，节奏却记着；两个人模仿得都不像，也能笑好一阵。那一页并不空。 |
| 森田真帆 | npc.morita_maho.heart_04 | 站远一点试试 | 不限当前关系 | 桃说人多它不来，我们才一起退远点等。今天说起观察，我还记得那会儿：手里什么也没忙，眼睛倒看见了更多。 |
| 森田真帆 | npc.morita_maho.heart_10 | 它自己选的位置 | 不限当前关系 | 猫在我旁边停下，却没进盒子，我也没去搬它。说起看小动物，我喜欢那一刻，能安静高兴，不急着让它照我的摆法来。 |
| 滨野庄吉 | npc.hamano_shokichi.heart_06 | 不用出去也能教 | 不限当前关系 | 小凪当时只想学个小绳结，我差点又扯到一场大冒险。说到渔具就想起这事，坐稳了慢慢教，也够她高兴一阵。 |
| 早濑诚一 | npc.hayase_seiichi.heart_02 | 那个地方到底是哪里 | 不限当前关系 | 我纠正你的叫法，自己却用了只有熟人才懂的称呼，那回确实绕远了。比赛说明也得让初来的人听明白，不能只顾我方便。 |
| 早濑诚一 | npc.hayase_seiichi.heart_04 | 自己省掉的那一步 | 不限当前关系 | 树问到准备的理由，我和他把那部分说清了。今天谈到这些规矩，也得分清哪些有必要，哪些只是我做惯了。 |
| 早濑诚一 | npc.hayase_seiichi.heart_06 | 图上与脚下 | 不限当前关系 | 我和朔交换通行记录依据那回，双方都补了东西。来看比赛也是这个道理，纸上写明的和现场实际的，不能只挑自己熟的一半。 |
| 早濑树 | npc.hayase_itsuki.heart_04 | 自己记录的天气 | 不限当前关系 | 那份天气记录里没弄懂的地方，我后来愿意留着讨论了。今天谈水面也一样，只说真看见的，不知道的就先空着。 |
| 南条律 | npc.nanjo_ritsu.heart_06 | 记录已经写完了 | 不限当前关系 | 这里有人等着看水面，我就想到那次记录早写完了，我却还逐项解释。你问我在等什么，我才说想多待一会儿；那不是漏做的一项工作。 |
| 南条律 | npc.nanjo_ritsu.heart_18 | 没有等到的那一天 | 该NPC为当前配偶 | 等着看水面时，我会想起咱们没等到那个小现象的一天。没有新发现，回农场仍聊了不少琐事；我的预测没成真，也没把那一天变空。 |

# 春巡回马戏团

`festival.spring_circus`｜设计提案 V1.1，尚未接入引擎。

春日空地上的半日演出。玩家可坐着看，也可参加三项不影响主剧情的小节目；不把观看变成必须拿满分的考试。

## 1. 基本排期与全员出席

候选日期：spring / 8；候选开放 10:00，报名截止 16:00，散场 18:00。日期时间均可改。主持：藤野宗平（`npc.fujino_sohei`）。

**56人全部到场，参加核心活动的只是子集。** 普通日程在节日开放期间由出席配置覆盖；恋爱、好感和职业不影响到场。未参与核心活动的NPC在观众区、休息区或自由交流区，不能只在名单中出现而实际缺席。

## 2. 可执行流程

| 步骤 | 玩家／NPC行为 | 完成与推进 |
|---|---|---|
| 入场 | 查看节目牌，选择观看、参加互动或稍后再来；无门票，无物资要求。 | explicit_player_continue_or_subsystem_completion |
| 自由活动 | 试投软环、练习接彩球、看纸花道具；每项可练习，正式计分需单独确认。 | explicit_player_continue_or_subsystem_completion |
| 开场 | 村长短致辞，匿名巡演演员以动作亮相；演员仅临时演出实体，不增加常驻NPC。 | explicit_player_continue_or_subsystem_completion |
| 正式互动 | 玩家依次完成套环、接球、找纸花；任一项可跳过，成绩按已完成项累计。 | explicit_player_continue_or_subsystem_completion |
| 主秀 | 播放三段杂技与魔术；可逐段跳过，观看进度单独记录。 | explicit_player_continue_or_subsystem_completion |
| 散场 | 公布互动成绩，领取纪念记录；NPC恢复自由交流，玩家自选离场。 | explicit_player_continue_or_subsystem_completion |

## 3. 玩法、判定与操作

1. 软环：3次投掷，沿固定摆动指针确认力度；目标甜区命中10分，外圈5分，落空0分。
2. 接球：3个提示，提示后1.5秒内按对应单一互动键记10分；提前连按只消费当前一次，不扣负分。
3. 纸花：3次展示，每次3个容器，展示后遮盖并交换位置；选中10分，选错0分；练习显示最终位置。
4. 三项共90分；70—90精彩、40—69熟练、0—39参与。不是NPC排名赛事。辅助模式改为静态指针与无时限选择，奖励相同。
5. 正式成绩每年一次；提交前可免费练习。参加后中途退出保存已得分，可在截止前继续未完成站；离场确认放弃则不再重开正式成绩。

所有数值为本轮可测试提案；缺适配时不能把说明文字当成已有功能。操作以移动、互动、确认、取消为抽象动作，键位交给现有输入系统。

## 4. 观赏演出

| 片段 | 建议秒数 | 动作与镜头内容 |
|---|---|---|
| 彩球接力 | 35 | 演员交替抛接，最后一球变成纸花；观众只用表情响应。 |
| 空箱魔术 | 40 | 空箱开合、布幔遮挡、纸鸽展开；明确舞台手法，不表现真实神迹。 |
| 低台平衡谢幕 | 35 | 低台上持伞平衡，彩带落下；无动物竞技或危险模仿教学。 |

演出可逐段跳过；所有镜头、动画、音频资源未绑定，实际画面仍待制作。正式事件内允许必要文字对白，普通村民间闲聊只用动作与表情。

## 5. 重点角色与关系

| NPC | 本场职责 |
|---|---|
| 朝仓千夏 | 互动志愿者 |
| 榊怜司 | 器材与纸偶协作 |
| 片山辰夫 | 村民暖场演员 |
| 松原叶太 | 儿童观众，和家人同行 |
| 柏木铃 | 纸景观众，和家人同行 |
| 柏木信彦 | 家庭观众 |
| 野村美穗 | 自由观众 |
| 藤野宗平 | 主持人 |

其余角色全员在场，详见本章末56人出席表。儿童／青少年不进入恋爱或单独约会候选。已婚对象只对当前配偶说婚后句；不是按高心数判断。五组既定暧昧遵循原资料，进入玩家确认关系后转友情，不新增嫉妒系统。

## 6. 全部本场已写对白

| 稳定文本ID | 说话者 | 触发 | 硬条件 | 文本 |
|---|---|---|---|---|
| festival.spring_circus.text.001 | 藤野宗平 | welcome | {} | 舞台搭好了！想看演出就坐，想试一手就去互动台。 |
| festival.spring_circus.text.002 | 藤野宗平 | rules | {} | 正式互动三项共九十分，练习不计成绩。先看规则，再决定要不要开始。 |
| festival.spring_circus.text.003 | 藤野宗平 | start | {} | 演员准备好了，掌声有多少就来多少！ |
| festival.spring_circus.text.004 | 藤野宗平 | result | {} | 今天的互动成绩是{score}分，记在这张纪念页上。 |
| festival.spring_circus.text.005 | 藤野宗平 | close | {} | 节目到这里。没试完也别急，明年还会再见。 |
| festival.spring_circus.text.006 | 藤野宗平 | decline | {} | 不参加也没关系，随意看看。 |
| festival.spring_circus.text.007 | 藤野宗平 | late | {} | 正式报名已经结束了。你还可以留下看后面的活动。 |
| festival.spring_circus.text.008 | 藤野宗平 | repeat_year | {} | 今年也来了。规则在这里，先看一看再决定。 |
| festival.spring_circus.text.009 | 系统 | leave_confirm | {} | 要结束这次节日活动吗？未完成的正式项目将按退出处理；已取得的结果和待领物会保留。 |
| festival.spring_circus.text.010 | 系统 | skip_show_confirm | {} | 跳过这一段演出？不会替你选择亲密回应，也不会自动赢得比赛。 |
| festival.spring_circus.text.012 | 朝仓千夏 | pre | {} | 这次先看我的手。看错了可别怪纸花跑得快。 |
| festival.spring_circus.text.013 | 朝仓千夏 | post | {} | 被你看穿了？那也别急着说，给下一位留点惊喜。 |
| festival.spring_circus.text.014 | 榊怜司 | pre | {} | 箱子只是箱子。费劲的是把它搬到大家都看得见的地方。 |
| festival.spring_circus.text.015 | 榊怜司 | post | {} | 最后那只纸鸽不错。行吧，这趟没白出来。 |
| festival.spring_circus.text.016 | 片山辰夫 | pre | {} | 开场只有两句话？我能把第二句演得很有分量。 |
| festival.spring_circus.text.017 | 片山辰夫 | post | {} | 没加词。你听见的那声叹气，算动作。 |
| festival.spring_circus.text.018 | 松原叶太 | pre | {} | 我已经发现机关了！……等再看一次，就能确定。 |
| festival.spring_circus.text.019 | 松原叶太 | post | {} | 我猜错了两次。第三次是真看出来的！ |
| festival.spring_circus.text.020 | 柏木铃 | pre | {} | 纸花合起来的时候，也像一间小房子。 |
| festival.spring_circus.text.021 | 柏木铃 | post | {} | 我想画它还没打开的样子。 |
| festival.spring_circus.text.022 | 柏木信彦 | pre | {} | 今天不考你看懂了多少。我也有没看明白的地方。 |
| festival.spring_circus.text.023 | 野村美穗 | post | {} | 以前看过不同的变法。哪种更好？我今天只负责高兴。 |
| festival.spring_circus.text.024 | 朝仓千夏 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.asakura_chinatsu", "required_context_tags": ["companion_present", "not_on_duty"]} | 你坐这里，我先不剧透。 |
| festival.spring_circus.text.025 | 朝仓千夏 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.asakura_chinatsu", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.asakura_chinatsu", "marriage_candidate": true, "adult": true} | 要一起看下一场吗？这次轮到别人变戏法。 |
| festival.spring_circus.text.026 | 朝仓千夏 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.asakura_chinatsu", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.asakura_chinatsu", "adult": true} | 散场后一起回农场？今天的把戏留一个回家再讲。 |
| festival.spring_circus.text.027 | 朝仓千夏 | decline_contact | {"companion_npc_id": "npc.asakura_chinatsu", "contact_response": "declined"} | 好，那就这样待着。 |
| festival.spring_circus.text.028 | 榊怜司 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.sakaki_reiji", "required_context_tags": ["companion_present", "not_on_duty"]} | 这边不用一直站着。空位，自己挑。 |
| festival.spring_circus.text.029 | 榊怜司 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.sakaki_reiji", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.sakaki_reiji", "marriage_candidate": true, "adult": true} | 一起坐着看吧。不用为了陪我装作看懂。 |
| festival.spring_circus.text.030 | 榊怜司 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.sakaki_reiji", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.sakaki_reiji", "adult": true} | 回去再说哪一段最差。我想先听你笑完。 |
| festival.spring_circus.text.031 | 榊怜司 | decline_contact | {"companion_npc_id": "npc.sakaki_reiji", "contact_response": "declined"} | 好，那就这样待着。 |

同行分支优先级：当前配偶→真实交往对象→普通／好友。基础同行分支已覆盖全部18名成年可婚者，见第14节；不能拿别人的恋人台词替换。牵手等邀请提供“接受／保持这样”两项；跳过或拒绝均不扣好感，只有接受分支写真实接触标记。

## 7. 奖励与年度重复

首次有效观看或互动：巡演纪念页；达到40/70分分别点亮熟练/精彩印记，收藏标记一次，历年只记结果。

本轮默认金币、好感、战斗和生产加成均为0；奖励是纪念收藏提案。收藏登记ID不等于现有物品ID。未映射实体物品时不生成物品。首次与每年奖励账本分开，重复点击不重复发放；未领权益跨年保留。

## 8. 邮件预告

发件人：藤野宗平；前一游戏日早晨发送，同年只发一次。

> **春巡回马戏团预告**
>
> 今年的巡回演出来了！{date_label}，{venue_label}会搭起临时舞台。{open_time}起可自由入场，互动报名到{cutoff_time}。空手来就好，坐着看也欢迎。

日期、时间、场地由配置替换，未绑定时不可把占位符直接展示给玩家。修复状态在发送后变化时更新公告，最多追加一次迁场通知。

## 9. 神庙两态与候选地图

| 状态 | 场地规则 |
|---|---|
| ruined | 原候选场地，无惊蛰宫附加活动。 |
| fully_restored | 与荒废状态使用相同活动场地、路线、奖励；不强行加入惊蛰宫。 |

部分修复完全走荒废版本，不新增布置、站位或对白中间态。入口实例锁定场地版本。

| 候选功能空间 | 正式地图ID | 坐标 |
|---|---|---|
| 公共交通停靠区附近的可布置空地 | null | null |
| 帐篷表演区 | null | null |
| 观众席与休息区 | null | null |

候选路线键：`festival.spring_circus.route.main`；锚点顺序：festival.spring_circus.anchor.venue_1 → festival.spring_circus.anchor.stage → festival.spring_circus.anchor.result → festival.spring_circus.anchor.exit。只表达功能连接需求，不能当作地图已经完成。所有NPC另有独立候选站位键；空间不足就调整配置和分区，不删减出席者。

## 10. 状态机与存档

本场使用 `common_rules.json` 的完整转移表：`SCHEDULED → OPEN → PREPARED → ACTIVE → RESULT → SOCIAL → CLOSED`；只观赏走 `OPEN → SOCIAL`，整场不来为 `SKIPPED`，不可恢复技术错误为 `CANCELLED`。

本场核心控制器：`three_station_score`；步骤指针从 `festival.spring_circus.step.01` 开始，按上表推进。正式结果只由玩法完成／主动弃权／计时结束回调提交，不能由播放一句对白产生。

保存年度实例、场地快照、56人分工、阶段、正式次数、随机状态、玩法输入、同行与真实接触、展示进度、奖励和退还账本。具体字段与异常恢复见接入指南；保存时机服从主程序，不擅自加即时磁盘存档。

## 11. 本场特殊边界

- 错过开场可从下一节目加入，不强制补播；已落幕节目只看文字回顾，不伪造现场重演。
- 视听辅助开关关闭闪烁、提供节拍文字；不因此降奖。
- 临时演员资源缺失时整段用纸偶舞台替代，不能给56人新增永久职业。

另适用总规则中迟到、背包满、存读档、失焦、跨年、关系变化、离场再入及全员到场边界。

## 12. 完整56人出席与对白覆盖

| 稳定NPC ID | 姓名 | 岗位／活动 | 基础节日对白 |
|---|---|---|---|
| npc.asakura_masaomi | 朝仓正臣 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.asakura_nao | 朝仓直央 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.asakura_chinatsu | 朝仓千夏 | 互动志愿者 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kuze_moriichi | 久世守一 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kuze_kozumi | 久世小澄 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.fujino_sohei | 藤野宗平 | 主持人 | 活动前、活动后均已写 |
| npc.fujino_harue | 藤野春枝 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_kosuke | 松原恒介 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_noriko | 松原纪子 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_haruto | 松原晴人 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_rio | 松原莉央 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_yota | 松原叶太 | 儿童观众，和家人同行 | 活动前、活动后均已写 |
| npc.hanai_shogo | 花井庄吾 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_kano | 花井佳乃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_yui | 花井结衣 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hanai_yu | 花井悠 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_shugo | 水泽修吾 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_nao | 水泽奈绪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_toru | 水泽透 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kashiwagi_nobuhiko | 柏木信彦 | 家庭观众 | 活动前、活动后均已写 |
| npc.kashiwagi_miki | 柏木美纪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kashiwagi_saho | 柏木纱穗 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kashiwagi_suzu | 柏木铃 | 纸景观众，和家人同行 | 活动前、活动后均已写 |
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
| npc.hayase_azusa | 早濑梓 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_itsuki | 早濑树 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_jin | 田所仁 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_sumie | 田所澄江 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_hiyori | 田所日和 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_saya | 织部沙耶 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_anzu | 织部杏 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tachibana_yuma | 橘悠真 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.sakaki_reiji | 榊怜司 | 器材与纸偶协作 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.katayama_tatsuo | 片山辰夫 | 村民暖场演员 | 活动前、活动后均已写 |
| npc.katayama_fumi | 片山文 | 核心活动候选参加者（原职业不变） | 活动前、活动后均已写 |
| npc.saeki_shiro | 佐伯史郎 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nanjo_ritsu | 南条律 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.urata_iwao | 浦田岩男 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.urata_minoru | 浦田实 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_yuki | 高桥由纪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_osamu | 高桥修 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saegusa_toshi | 三枝登志 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saegusa_wataru | 三枝航 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_keisuke | 野村圭介 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_miho | 野村美穗 | 自由观众 | 活动前、活动后均已写 |
| npc.nomura_momo | 野村桃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kuno_saku | 久野朔 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |

出席56/56；活动前56/56、活动后56/56。18名成年可婚者每人均有普通同行、交往、婚后三分支。原主持和特殊节点文本保留。

## 13. 明确的指令、守卫与效果

以下为控制器实现合同，不是已有API；不得执行其中的描述文本。

|步骤|输入事件|通过条件|效果|
|---|---|---|---|
|入场|browse_program|program_seen|none|
|自由活动|choose_station|station_selected|none|
|开场|watch_opening|shown_or_skipped|mark_viewing_once|
|正式互动|submit_station_attempt|all_stations_done_or_abandoned|sum_station_scores_once|
|主秀|watch_main_show|all_segments_shown_or_skipped|persist_global_show_cursor|
|散场|collect_and_leave|result_acknowledged|grant_eligible_memo_once|

候选结果时刻：17:00；候选散场：18:00。预留一小时自由交流，保障玩家能找到未参赛NPC；实际时间仍可配置。

天气备选：雨天采用已验证56人容量的帐篷/公共室内候选区，缩减杂技为纸偶魔术；互动得分不变。

## 14. V1.1新增：全员节日对白与完整同行关系

所有句子按原人物性格逐人编写，不套用同一人的口气。活动后句要求NPC实际经历本场主节目或对应天气替代版本；不要求玩家参赛，不默认玩家获胜。同行句需真实同处、已选择该对象且非值班，普通同行不是告白。

### 朝仓正臣｜`npc.asakura_masaomi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.asakura_masaomi.pre | 我先把节目单看完。千夏要做什么，我还是等她自己介绍，免得又问得像在检查。 |
| 活动后 | festival.spring_circus.text.asakura_masaomi.post | 原来观众笑出声的时候，演员也会停一停。安排得再细，总还要给现场留些空隙。 |

### 朝仓直央｜`npc.asakura_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.asakura_nao.pre | 我打算先看魔术。猜得出手法是一种乐趣，猜不出，也可以装作原本就没打算猜。 |
| 活动后 | festival.spring_circus.text.asakura_nao.post | 那一下转移注意做得很漂亮。我看见了开头，却还是把后面看漏了。 |
| 普通／好友同行 | festival.spring_circus.text.asakura_nao.friend | 你想先看哪一项？选项都在节目牌上，这回我不另加隐藏的一条。 |
| 真实交往同行 | festival.spring_circus.text.asakura_nao.dating | 今天有人负责把戏，我就不绕着说了。能和你一起看，我很高兴。 |
| 当前配偶同行 | festival.spring_circus.text.asakura_nao.married | 你可以拆穿我的猜测，我不至于因此换个座位。难得有一局，我们都不知道机关。 |

### 朝仓千夏｜`npc.asakura_chinatsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.asakura_chinatsu.pre | 一会儿要是有人故作神秘，你先别急着相信。尤其是我，今天可有正当的演出理由。 |
| 活动后 | festival.spring_circus.text.asakura_chinatsu.post | 今天大家的反应比我想的还快。下次得换个开场，光靠突然提高嗓门可不够。 |
| 普通／好友同行 | festival.spring_circus.text.asakura_chinatsu.friend | 一起猜纸花吧。猜对了你得意，猜错了我们就再认真看一回。 |
| 真实交往同行 | festival.spring_circus.text.asakura_chinatsu.dating | 今天我最想看的，是你被逗笑时的样子。别紧张，这句后面没藏整蛊。 |
| 当前配偶同行 | festival.spring_circus.text.asakura_chinatsu.married | 今天我想让别人负责逗你笑，我在旁边看就好。不是休演，只是也想当一回观众。 |

### 久世守一｜`npc.kuze_moriichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.kuze_moriichi.pre | 听说有东西能从空箱子里变出来。若能把没吃完的点心也变回来，我倒愿意多看一场。 |
| 活动后 | festival.spring_circus.text.kuze_moriichi.post | 我猜中了一个机关。哪个？说出来就少了一桩可以得意的事，不说了。 |

### 久世小澄｜`npc.kuze_kozumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.kuze_kozumi.pre | 纸做的道具也能好好用。别还没看，就先嫌它不够像真的。 |
| 活动后 | festival.spring_circus.text.kuze_kozumi.post | 我喜欢能看见折痕的那种道具。知道它是纸，也不妨碍看得认真。 |
| 普通／好友同行 | festival.spring_circus.text.kuze_kozumi.friend | 这里没有谁非得表演一手。你想安静看，我也不会催你去互动台。 |
| 真实交往同行 | festival.spring_circus.text.kuze_kozumi.dating | 今天我不想一边看一边替别人收拾事。你陪我，就这样待一会儿。 |
| 当前配偶同行 | festival.spring_circus.text.kuze_kozumi.married | 我想看纸花，你想看别的也直说。两个人一起出来，不用把喜欢的东西硬排成同一个顺序。 |

### 藤野宗平｜`npc.fujino_sohei`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.fujino_sohei.pre | 开场词我写短了，节目总该让给演员。至于掌声，热闹一点倒没关系！ |
| 活动后 | festival.spring_circus.text.fujino_sohei.post | 能让大家坐在这里笑一阵，今天就算没白张罗。先别替我记，我还没打算写总结。 |

### 藤野春枝｜`npc.fujino_harue`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.fujino_harue.pre | 今天我要挑自己想看的节目。他的开场词我在家听过一遍，就不替他背第二遍了。 |
| 活动后 | festival.spring_circus.text.fujino_harue.post | 我一笑就忘了刚才在猜什么。这样也好，不必每个把戏都追着问答案。 |

### 松原恒介｜`npc.matsubara_kosuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.matsubara_kosuke.pre | 这些彩布能折回箱子里反复用，倒很合算。就是不知道每回收拾要费多少工夫。 |
| 活动后 | festival.spring_circus.text.matsubara_kosuke.post | 看着轻巧，样样都有用。我现在有点明白，演出的钱不只是买那几块布。 |

### 松原纪子｜`npc.matsubara_noriko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.matsubara_noriko.pre | 我想看空箱那一段。别急着跟我讲机关，我难得有半天只负责看。 |
| 活动后 | festival.spring_circus.text.matsubara_noriko.post | 散场才发现节目单被我捏出了好几道折痕。不是紧张，是手闲着就想找点事做。 |

### 松原晴人｜`npc.matsubara_haruto`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.matsubara_haruto.pre | 要不要猜最后会变出什么？先说明，我这回没提前听到消息，猜错了也得认。 |
| 活动后 | festival.spring_circus.text.matsubara_haruto.post | 台上的停顿真会拿捏。我要是学去招呼客人，莉央大概要催我赶紧报价格。 |
| 普通／好友同行 | festival.spring_circus.text.matsubara_haruto.friend | 你猜机关，我负责猜演员下一句。说不定两边都猜不中，也挺好笑。 |
| 真实交往同行 | festival.spring_circus.text.matsubara_haruto.dating | 我本来准备了好几句漂亮话，现在觉得不如陪你把节目看完。笑声已经够了。 |
| 当前配偶同行 | festival.spring_circus.text.matsubara_haruto.married | 你要听我评论节目，还是先听我闭嘴？后面那个也行，我今天愿意把注意力交给台上。 |

### 松原莉央｜`npc.matsubara_rio`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.matsubara_rio.pre | 我只想把演出从头看清楚。晴人要是又抢着解释，你可以让他先把话留到散场。 |
| 活动后 | festival.spring_circus.text.matsubara_rio.post | 猜机关比算账费神。线索倒不少，可我不知道演员故意让我看见的是哪一条。 |
| 普通／好友同行 | festival.spring_circus.text.matsubara_rio.friend | 一起看可以，但别把答案直接告诉我。我还想自己再猜一次。 |
| 真实交往同行 | festival.spring_circus.text.matsubara_rio.dating | 我想和你待着看完，不是怕一个人猜错。这个理由够清楚了吧？ |
| 当前配偶同行 | festival.spring_circus.text.matsubara_rio.married | 我想自己猜机关，你先别提醒。知道你有答案，和想直接听到答案，可是两件事。 |

### 松原叶太｜`npc.matsubara_yota`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.matsubara_yota.pre | 今天我要盯住箱子两边！中间当然也得看，所以还需要一个副队长帮忙。 |
| 活动后 | festival.spring_circus.text.matsubara_yota.post | 我发现眼睛不够用。下次先认准一处看，不能每次一响就跟着转头。 |

### 花井庄吾｜`npc.hanai_shogo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.hanai_shogo.pre | 演出前就闻见吃食的香气了。先看完再说，我可不想一边找座位一边惦记锅。 |
| 活动后 | festival.spring_circus.text.hanai_shogo.post | 手上动作利落，观众才看得舒服。我喜欢这种下了功夫却不忙着炫耀的本事。 |

### 花井佳乃｜`npc.hanai_kano`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.hanai_kano.pre | 我今天不忙着招呼人，谁也别一坐下就问我有什么好吃的。先猜猜那纸花藏在哪儿！ |
| 活动后 | festival.spring_circus.text.hanai_kano.post | 那个停顿逗得我直乐。回去讲给别人听，恐怕没现场这一眼来得好笑。 |

### 花井结衣｜`npc.hanai_yui`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.hanai_yui.pre | 彩球的颜色像一盘小点心。不过我知道不能吃，先别替我解释，我还没糊涂到那一步。 |
| 活动后 | festival.spring_circus.text.hanai_yui.post | 我本来想记下一个配色，后来光顾着笑了。今天不做成菜，好像也挺可惜……又挺轻松。 |
| 普通／好友同行 | festival.spring_circus.text.hanai_yui.friend | 你看动作，我看颜色，散场以后交换一下。这样是不是能少漏掉一半？ |
| 真实交往同行 | festival.spring_circus.text.hanai_yui.dating | 和你看演出也算约会吧？我今天还没想新菜，注意力难得这么整齐。 |
| 当前配偶同行 | festival.spring_circus.text.hanai_yui.married | 我不把每个彩球都叫成点心了。你要是又听见一个菜名，提醒我一句，今天先看节目。 |

### 花井悠｜`npc.hanai_yu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.hanai_yu.pre | 我想看看接球那一项怎么提示。看懂了再去试，比一上来喊自己肯定会强。 |
| 活动后 | festival.spring_circus.text.hanai_yu.post | 手里没拿球，我刚才还是往前伸了一下。要是姐姐看见，可别让她学给所有人看。 |

### 水泽修吾｜`npc.mizusawa_shugo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.mizusawa_shugo.pre | 今天不必给每个节目找个道理。我带了节目单，暂时还没发现它能解释什么。 |
| 活动后 | festival.spring_circus.text.mizusawa_shugo.post | 我把最后那个笑话想明白时，大家已经笑完了。现在再笑一声，不知道会不会太晚。 |

### 水泽奈绪｜`npc.mizusawa_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.mizusawa_nao.pre | 我想学着画一张小节目单，字歪一点也没关系。先把今天想看的顺序记上。 |
| 活动后 | festival.spring_circus.text.mizusawa_nao.post | 那些道具的变化，我回头可能画不全。能画出自己最喜欢的一个，就先从那个开始。 |

### 水泽透｜`npc.mizusawa_toru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.mizusawa_toru.pre | 说是空箱，不代表箱子里面没有结构。先看吧，我现在拆穿也不见得猜得对。 |
| 活动后 | festival.spring_circus.text.mizusawa_toru.post | 机关不算复杂，配合倒很准。省下的不是功夫，是不必要的解释。 |
| 普通／好友同行 | festival.spring_circus.text.mizusawa_toru.friend | 你想听我猜手法，就说。不想听，我也能把嘴闭到散场。 |
| 真实交往同行 | festival.spring_circus.text.mizusawa_toru.dating | 今天不用找最好看的节目。和你一起，有些没那么高明的把戏也挺有意思。 |
| 当前配偶同行 | festival.spring_circus.text.mizusawa_toru.married | 这机关我能猜几种，哪个是真还不知道。你想先看，我就先不把可能性全念给你听。 |

### 柏木信彦｜`npc.kashiwagi_nobuhiko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.kashiwagi_nobuhiko.pre | 孩子们想猜，我就陪着猜。答错也不用立刻纠正，演出还没结束呢。 |
| 活动后 | festival.spring_circus.text.kashiwagi_nobuhiko.post | 我刚才解释得太早，后面自己也没看懂。好在没人规定老师必须猜中。 |

### 柏木美纪｜`npc.kashiwagi_miki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.kashiwagi_miki.pre | 同一顶帽子，拿法变一变就能有不同故事。我先看看人家怎么把第一句接起来。 |
| 活动后 | festival.spring_circus.text.kashiwagi_miki.post | 最有意思的是观众突然笑出的那一下。写成故事时，恐怕得留一行空白给它。 |

### 柏木纱穗｜`npc.kashiwagi_saho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.kashiwagi_saho.pre | 我想先猜纸花。规则写在这里，这次倒不用问我有没有补充条件。 |
| 活动后 | festival.spring_circus.text.kashiwagi_saho.post | 演出结束，大家记住的地方都不一样。你先说，我想知道是不是我留意的那一处。 |
| 普通／好友同行 | festival.spring_circus.text.kashiwagi_saho.friend | 我们可以各猜各的，不必把答案先对齐。我想看看你会留意什么。 |
| 真实交往同行 | festival.spring_circus.text.kashiwagi_saho.dating | 你愿意把这一场留给我，我会记得。后面想去哪里，直接告诉我就好。 |
| 当前配偶同行 | festival.spring_circus.text.kashiwagi_saho.married | 我想知道你最留意哪一个动作。不必为了和我相同而改答案，今天我会认真听你的版本。 |

### 柏木铃｜`npc.kashiwagi_suzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.kashiwagi_suzu.pre | 我想看纸花还没打开的时候。它藏着颜色，可是纸边已经露出来了。 |
| 活动后 | festival.spring_circus.text.kashiwagi_suzu.post | 我记得的是箱子的小门。门一开，里面好像比外面还大一点。 |

### 黑川源藏｜`npc.kurokawa_genzo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.kurokawa_genzo.pre | 台子看着不高，站上去还是得稳。手上练过多少，等他一抬胳膊就知道了。 |
| 活动后 | festival.spring_circus.text.kurokawa_genzo.post | 能把一件小事做得让人挪不开眼，也得下功夫。不是拿着漂亮道具就算会了。 |

### 黑川铃音｜`npc.kurokawa_suzune`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.kurokawa_suzune.pre | 纸花展开的边缘，我很想仔细看看。可是演出时盯得太近，可能就漏了别的。 |
| 活动后 | festival.spring_circus.text.kurokawa_suzune.post | 我记住了一朵花的样子。不完全照着做，只想留下它刚打开时的那种轻巧。 |
| 普通／好友同行 | festival.spring_circus.text.kurokawa_suzune.friend | 那边的纸花我很想看。你若也有兴趣，我们一起等它展开吧。 |
| 真实交往同行 | festival.spring_circus.text.kurokawa_suzune.dating | 你在旁边，我有时候会忘了看台上。今天漏掉一点节目，好像也不太可惜。 |
| 当前配偶同行 | festival.spring_circus.text.kurokawa_suzune.married | 有些小地方，我想和你慢慢讨论。说得久一点也没关系，今天不用赶着把话收好。 |

### 片桐岳｜`npc.katagiri_gaku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.katagiri_gaku.pre | 抛球我没练过，先不说交给我。可看着真想试，手都跟着有点痒了。 |
| 活动后 | festival.spring_circus.text.katagiri_gaku.post | 我看见人家怎么接了，轮到自己会不会又是另一回事。这个倒和练手艺挺像。 |
| 普通／好友同行 | festival.spring_circus.text.katagiri_gaku.friend | 咱们先看人家怎么做。要是都看不懂，也不用硬装懂，我肯定不会。 |
| 真实交往同行 | festival.spring_circus.text.katagiri_gaku.dating | 陪你看节目怎么比看机关还让人分心。不是觉得无聊，是老想转头看你。 |
| 当前配偶同行 | festival.spring_circus.text.katagiri_gaku.married | 你要是看穿了机关，先让我再猜一次。猜不出来我会认，今天不在你面前硬撑行家。 |

### 森田哲夫｜`npc.morita_tetsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.morita_tetsuo.pre | 箱子做得轻，搬着省力。机关先不猜，等它用起来再看有没有多余的地方。 |
| 活动后 | festival.spring_circus.text.morita_tetsuo.post | 我想了半天箱子怎么开，彩球倒没看清几个。文枝说我这是只看了半张节目单。 |

### 森田文枝｜`npc.morita_fumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.morita_fumie.pre | 彩布鲜艳些才好看。我挑了个能看清颜色的位置，可不是来评谁穿得端庄的。 |
| 活动后 | festival.spring_circus.text.morita_fumie.post | 今天这些颜色撞在一起也不乱。我喜欢就记着，不必每样都问能不能用到正事上。 |

### 森田真帆｜`npc.morita_maho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.morita_maho.pre | 想试互动就去试，先看也行。我打算把节目看清，再挑一样动手的。 |
| 活动后 | festival.spring_circus.text.morita_maho.post | 刚才有个转身我没看明白。与其凭空猜一大堆，我更想找机会亲自试一下。 |
| 普通／好友同行 | festival.spring_circus.text.morita_maho.friend | 你挑下一项，我跟着去。先听完你的意思，这回不抢着替你决定。 |
| 真实交往同行 | festival.spring_circus.text.morita_maho.dating | 今天和你出来，我想把喜欢的节目一个个看过。你想歇了就告诉我。 |
| 当前配偶同行 | festival.spring_circus.text.morita_maho.married | 我知道自己一兴奋就走得快。今天你挑位置，我先听清你想去哪儿，再迈腿。 |

### 滨野庄吉｜`npc.hamano_shokichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.hamano_shokichi.pre | 这阵势让我想起以前见过的一回巡演。那回有多热闹？等我先把记忆里多加的那一层剥掉。 |
| 活动后 | festival.spring_circus.text.hamano_shokichi.post | 要讲今天的节目，我倒不用添太多。大家刚才那阵笑声已经够响了。 |

### 滨野凑｜`npc.hamano_minato`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.hamano_minato.pre | 坐在这里看别人忙活，还挺适合我。等到精彩的地方，掌声我不会省。 |
| 活动后 | festival.spring_circus.text.hamano_minato.post | 台上动作快，坐着看的人反而不用赶。今天这半天过得挺舒服。 |
| 普通／好友同行 | festival.spring_circus.text.hamano_minato.friend | 跟着节目慢慢看就行。猜不到机关也没关系，笑的时候不耽误。 |
| 真实交往同行 | festival.spring_circus.text.hamano_minato.dating | 跟你在这里坐着，我不太想赶下一场。你想换地方看，我再起来。 |
| 当前配偶同行 | festival.spring_circus.text.hamano_minato.married | 跟你坐在一起，节目有停顿也不觉得空。你想说话我就听，不想说就再看一会儿。 |

### 滨野小凪｜`npc.hamano_konagi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.hamano_konagi.pre | 外公说以前看过更大的箱子。我问他有多大，他就开始比画了，还没比完。 |
| 活动后 | festival.spring_circus.text.hamano_konagi.post | 我记了节目名字。回去要讲给爸妈听，免得只剩一句特别好看，说不出哪里好看。 |

### 早濑诚一｜`npc.hayase_seiichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.hayase_seiichi.pre | 出入口留着，站在这里也看得见。说完了，我今天不打算把每个人的位置都管一遍。 |
| 活动后 | festival.spring_circus.text.hayase_seiichi.post | 刚才我跟着彩球转了半天头。看路线习惯了，还以为自己不会被带着走。 |

### 早濑梓｜`npc.hayase_azusa`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.hayase_azusa.pre | 我想看纸花，也想看大家发现纸花时的脸。说不定后面那个更好玩。 |
| 活动后 | festival.spring_circus.text.hayase_azusa.post | 有一阵掌声忽然乱了，又自己合到一起。我挺喜欢这种没排好的热闹。 |

### 早濑树｜`npc.hayase_itsuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.hayase_itsuki.pre | 我知道是演出来的。知道归知道，还是想看看那箱子最后怎么打开。 |
| 活动后 | festival.spring_circus.text.hayase_itsuki.post | 本来想只站一会儿，后来就忘了这回事。回去问我看了什么，我应该能讲挺久。 |

### 田所仁｜`npc.tadokoro_jin`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.tadokoro_jin.pre | 抛球也讲究准头吧？我差点就想拿平时干活那点经验来比，还是先看看再说。 |
| 活动后 | festival.spring_circus.text.tadokoro_jin.post | 别人熟练的事情，总让旁边的人觉得简单。看完才知道，不能光凭一双有力气的手。 |

### 田所澄江｜`npc.tadokoro_sumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.tadokoro_sumie.pre | 我今天就来看热闹。谁要讨论下回收成，等节目散了再找我们家那位。 |
| 活动后 | festival.spring_circus.text.tadokoro_sumie.post | 笑得我脸都有点累了。好累和干活的累还真不一样，我可没嫌弃今天这半天。 |

### 田所日和｜`npc.tadokoro_hiyori`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.tadokoro_hiyori.pre | 互动台那边挺热闹。不过今天我也能老老实实当观众，先看看谁最会逗人笑。 |
| 活动后 | festival.spring_circus.text.tadokoro_hiyori.post | 看得我一直想替台上的人接住球。好在不用我上手，观众也有观众的乐趣。 |
| 普通／好友同行 | festival.spring_circus.text.tadokoro_hiyori.friend | 要看就看痛快点，猜错也不用装早知道。我今天可没给观众排胜负。 |
| 真实交往同行 | festival.spring_circus.text.tadokoro_hiyori.dating | 台上的人争掌声，我不跟他们争。我想把散场以后那一会儿留给你。 |
| 当前配偶同行 | festival.spring_circus.text.tadokoro_hiyori.married | 今天咱们不比谁猜得准。我想痛痛快快和你看场热闹，输赢先别占这个位置。 |

### 织部沙耶｜`npc.oribe_saya`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.oribe_saya.pre | 那条彩带我很喜欢，颜色亮得很坦然。要是每样都低调，舞台可要寂寞了。 |
| 活动后 | festival.spring_circus.text.oribe_saya.post | 我最中意的还是几块布打开又收起的样子。漂亮也可以只存在那么一小会儿。 |
| 普通／好友同行 | festival.spring_circus.text.oribe_saya.friend | 你喜欢哪组颜色就直说，不必迁就我。我倒想看看同一场节目能有几种看法。 |
| 真实交往同行 | festival.spring_circus.text.oribe_saya.dating | 我喜欢今天的彩带，也喜欢你坐在我旁边。这两件事都不想含糊地说。 |
| 当前配偶同行 | festival.spring_circus.text.oribe_saya.married | 你不用把喜欢的颜色讲得像要过我的审。我想看你自己的选择，也喜欢我们不一样的地方。 |

### 织部杏｜`npc.oribe_anzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.oribe_anzu.pre | 千夏今天有舞台可逗人，我倒想坐下来看看她能憋多久才笑场。 |
| 活动后 | festival.spring_circus.text.oribe_anzu.post | 我刚才笑得太早了，后面的包袱差点没听见。别问我复述，复述时大概还会笑。 |

### 橘悠真｜`npc.tachibana_yuma`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.tachibana_yuma.pre | 巡演见闻，准备开篇！先不定标题，省得节目还没开始，我就把后面的惊喜猜没了。 |
| 活动后 | festival.spring_circus.text.tachibana_yuma.post | 有些段落讲出来不够痛快，得连动作一起比画。嗯，我会看着点旁边，不挡别人走路。 |
| 普通／好友同行 | festival.spring_circus.text.tachibana_yuma.friend | 同行观演小队成立！任务很简单，遇到不懂的把戏，可以坦坦荡荡地惊讶。 |
| 真实交往同行 | festival.spring_circus.text.tachibana_yuma.dating | 今天没给约会另起名字。和你一起看演出，这几个字已经挺好了。 |
| 当前配偶同行 | festival.spring_circus.text.tachibana_yuma.married | 我可以把解说留到你想听的时候。今天先当你的同行者，旁白这份差事不急着接。 |

### 榊怜司｜`npc.sakaki_reiji`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.sakaki_reiji.pre | 纸偶和箱子都准备好了。别问我要剧透，我搬它们的时候也没空盯机关。 |
| 活动后 | festival.spring_circus.text.sakaki_reiji.post | 好的道具收起来不占多少地方，脑子里倒能留很久。那只纸鸽算一个。 |
| 普通／好友同行 | festival.spring_circus.text.sakaki_reiji.friend | 有个人能一起吐槽，倒省得我把话憋回去。你不想说，安静看也行。 |
| 真实交往同行 | festival.spring_circus.text.sakaki_reiji.dating | 机关没看懂也不丢人。你在这儿，我连猜错了都不太想找补。 |
| 当前配偶同行 | festival.spring_circus.text.sakaki_reiji.married | 你想专心看我就安静，想吐槽我也在。反正一起坐着，不需要每一刻都安排节目。 |

### 片山辰夫｜`npc.katayama_tatsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.katayama_tatsuo.pre | 暖场不能抢主角的戏，我知道。可一个鞠躬，也能有很讲究的起承转合！ |
| 活动后 | festival.spring_circus.text.katayama_tatsuo.post | 我今天收得还算及时。观众还在笑的时候下场，下回才有人想听我接着讲。 |

### 片山文｜`npc.katayama_fumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.katayama_fumi.pre | 我准备试试互动。规则先讲明白就行，可别看我年纪大，把目标悄悄挪近。 |
| 活动后 | festival.spring_circus.text.katayama_fumi.post | 看清了规则，才知道自己该练哪里。别急着安慰我，我还没说今天玩得不痛快呢。 |

### 佐伯史郎｜`npc.saeki_shiro`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.saeki_shiro.pre | 舞台上的眼睛很容易被引走。我今天也想试试，自己能不能分清看到的和猜到的。 |
| 活动后 | festival.spring_circus.text.saeki_shiro.post | 有几处我猜错了，不过那是好玩的错。等查明手法再说，现在还不急着宣布结论。 |

### 南条律｜`npc.nanjo_ritsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.nanjo_ritsu.pre | 我对魔术不熟，没法解释纸花怎么藏。倒是可以先看它展开的顺序——只是看，不做研究。 |
| 活动后 | festival.spring_circus.text.nanjo_ritsu.post | 我原本只留意道具，后来开始等演员那一下停顿。原来观众也会被节奏带着走。 |
| 普通／好友同行 | festival.spring_circus.text.nanjo_ritsu.friend | 我们可以各记一个最想问的问题。只记一个，免得散场变成整理资料。 |
| 真实交往同行 | festival.spring_circus.text.nanjo_ritsu.dating | 我努力只说一句：今天想和你一起看。别的观察，等你也想听再讲。 |
| 当前配偶同行 | festival.spring_circus.text.nanjo_ritsu.married | 我先把想分析的几处放一放。你要是笑了，我不想因为低头记道具而错过。 |

### 浦田岩男｜`npc.urata_iwao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.urata_iwao.pre | 那些要来回搬的道具，做得既轻又结实才方便。不过今天没人托我修，我先坐下看。 |
| 活动后 | festival.spring_circus.text.urata_iwao.post | 收道具的人也有自己的顺序。我看着想搭手，还是先问了人家要不要。 |

### 浦田实｜`npc.urata_minoru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.urata_minoru.pre | 我想试的是找纸花，不是抛球。住海边也不能说明我接东西就特别准，对吧？ |
| 活动后 | festival.spring_circus.text.urata_minoru.post | 这回不用顶着一脑袋机关回去。记住一个好笑的地方，够我讲一阵了。 |

### 高桥由纪｜`npc.takahashi_yuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.takahashi_yuki.pre | 节目牌的顺序很清楚。我先看想看的那一段，今天不替全场的人排座位。 |
| 活动后 | festival.spring_circus.text.takahashi_yuki.post | 只当观众还真得练习一下。我差点又去帮着核对道具，后来还是坐住了。 |

### 高桥修｜`npc.takahashi_osamu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.takahashi_osamu.pre | 这么多节目，不如先坐下再决定最喜欢哪个。站着琢磨，也不能让它早一点开场。 |
| 活动后 | festival.spring_circus.text.takahashi_osamu.post | 有个把戏我完全没看懂，倒省了回去解释的工夫。想起来还是觉得好笑。 |

### 三枝登志｜`npc.saegusa_toshi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.saegusa_toshi.pre | 我看得见，不用专门替我挪到最前面。等我真想换位置，会自己开口。 |
| 活动后 | festival.spring_circus.text.saegusa_toshi.post | 这场我坐得住，可不是因为有人把我按住了。想看的东西多，自己就不急着走。 |

### 三枝航｜`npc.saegusa_wataru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.saegusa_wataru.pre | 我把散场时间看清了，剩下的就先别排满。今天我自己也有想看的节目。 |
| 活动后 | festival.spring_circus.text.saegusa_wataru.post | 我原来想把每段记下来，后来漏了两处。没关系，今天不是来交一张完整清单的。 |

### 野村圭介｜`npc.nomura_keisuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.nomura_keisuke.pre | 活动场地这边热闹起来，和每天经过时很不一样。我今天有时间把一场看完。 |
| 活动后 | festival.spring_circus.text.nomura_keisuke.post | 桃大概会记得纸鸽，我记得她盯着箱子的样子。今天没有白抽出这段时间。 |

### 野村美穗｜`npc.nomura_miho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.nomura_miho.pre | 巡演每到一处，观众的笑声大概都不同。我不用装成早就见过，今天这套确实是新鲜的。 |
| 活动后 | festival.spring_circus.text.nomura_miho.post | 我喜欢他们收尾收得干脆。要是回回都再加一段，我这掌声恐怕就跟不上了。 |

### 野村桃｜`npc.nomura_momo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.nomura_momo.pre | 纸鸽会一直待在箱子里吗？我想看它展开，也想知道收起来会不会压皱。 |
| 活动后 | festival.spring_circus.text.nomura_momo.post | 我想画一只自己的纸鸽，不把台上的拿走。那只明天还得跟着演员去别的地方。 |

### 久野朔｜`npc.kuno_saku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_circus.text.kuno_saku.pre | 我看得到台上，也看得到出口。这位置合适，暂时不挪了。 |
| 活动后 | festival.spring_circus.text.kuno_saku.post | 刚才没看清的地方，我记着了。不过不问也行，看得高兴是真的。 |
| 普通／好友同行 | festival.spring_circus.text.kuno_saku.friend | 你想看什么就指给我。节目单我看过了，不用重新念一遍。 |
| 真实交往同行 | festival.spring_circus.text.kuno_saku.dating | 我选这个位置，是想和你坐一起。离机关近不近，倒不重要。 |
| 当前配偶同行 | festival.spring_circus.text.kuno_saku.married | 今天不量舞台，也不算路径。想和你在这里待着，这件事已经够明确了。 |

新增166条：56×2条前后对白＋18×3条同行分支。旧主持、规则、胜负、两态和少数人物专属节点仍按各自硬条件调用，不由新基础句代替。


# V1.2 年度扩展

## 春巡回马戏团

### B套：纸环与影子

候选入口：`festival.spring_circus.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“先看一小段纸影戏。圆环、纸鸟、花束，喜欢哪一个就留下哪一个，不考眼力。”

**本段岗位**：主持藤野宗平；主持与原节目表演实体承担演示。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 演员把纸环移近布幕，圆影由小变大。
2. 纸鸟从圆影中穿过；翻转纸片，展开一束纸花。
3. 三个剪影并排停留，玩家选择喜欢的一个，或直接退出。

| 选择 | 确认反馈 |
|---|---|
| 纸环 | 这一圈影子，就留在今年的页角。 |
| 纸鸟 | 纸鸟停在纸上，不必飞得更远。 |
| 花束 | 花束的轮廓已经记下，接着看戏吧。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“影子留好了。想去试投软环，或继续坐着看，都来得及。”

**预告邮件附文**：今年添了一段纸环影戏，喜欢的剪影可以留在年度纪念页；三项互动的规则照常。
### C套：倒序谢幕

候选入口：`festival.spring_circus.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“今天的加演，谢幕先走到前头了。等道具摆齐，再挑一条你喜欢的彩带吧。”

**本段岗位**：主持藤野宗平；主持与原节目表演实体承担演示。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 布幕后先递出花束，演员朝空着的台口行礼。
2. 纸鸟、彩球依次从布幕两端递出，演员发现道具次序反了，互相交换。
3. 三种谢幕彩带样式同时展示，玩家任选纹样作纪念。

| 选择 | 确认反馈 |
|---|---|
| 花束彩带 | 彩带配着花束收了尾。 |
| 纸鸟彩带 | 纸鸟旁的彩带展开了。 |
| 彩球彩带 | 最后把彩带系在画里的彩球旁。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“次序倒过来也有趣。正场仍按节目牌来，可别跟着道具排报名顺序。”

**预告邮件附文**：今年有“倒序谢幕”小戏和三种纪念彩带纹样，正场演出与互动分数照常。

### 56人年度主题对白

B/C句均用于已公布主题、核心开始前；不要求恋爱，不消耗每日普通交谈次数。

| 人物 | B套 | C套 |
|---|---|---|
| 朝仓正臣 | 纸环、纸鸟、花束，我都记在节目单上了。影子会变，次序总该有个准吧。 | 先递花束，最后才是彩球？那我不能照惯例，把见到花束当成散场信号。 |
| 朝仓直央 | 影子最容易让人自己补上答案。我想选纸环，看它能让多少人猜出别的东西。 | 把谢幕倒着排，观众就得重新猜一次。我喜欢这个安排，尤其喜欢不用自己排。 |
| 朝仓千夏 | 我想看纸鸟的影子！正面像鸟，侧面要是像勺子，那就有两出戏了。 | 花束先出来，彩球最后露面？我得管住嘴，不能替人家抢报结尾。 |
| 久世守一 | 我要看看纸环能变多大。东西没多，影子倒能摆阔气，这买卖有趣。 | 先献花再露彩球，像是夸奖先领了，活儿慢慢干。呵，是演出安排，我可没教人偷懒。 |
| 久世小澄 | 纸鸟的影子值得看。折痕一遮住，就只能凭轮廓认了，未必比看纸简单。 | 我想看纸鸟怎么从幕边递出来。别替它配身世，一张纸也能演得好。 |
| 藤野宗平 | 今年还添了影子小戏！我原想叫它春日奇观，春枝说先把“纸环”两个字写清楚。 | 倒序谢幕，名字很响亮吧？花束、纸鸟、彩球，我得按这张单子报，不能凭兴致调换。 |
| 藤野春枝 | 三种影子里，我偏爱花束。纪念页上不用写一大段缘由，我喜欢就够了。 | 节目倒着来倒有意思。宗平若问我开场词，我会请他先读自己的节目单。 |
| 松原恒介 | 一个纸环能投出几种样子，材料用得值。可别连影子的大小也按纸价算给我听。 | 先花束后彩球，东西一件不少，趣味却能换一回。这安排比换一整箱道具划算。 |
| 松原纪子 | 纸鸟那一页我想自己挑。别一听我说“好看”，就把全家的纪念图案都交给我选。 | 花束先出来，我大概会想拍手。提前高兴也没什么，只要别提前收凳子就成。 |
| 松原晴人 | 我正想说三种影子各有千秋。你别笑，确实都能夸；真让我选，我倒偏纸环。 | 彩球压到最后，倒像一句好话忍到收尾。行，今天先听演员怎么安排。 |
| 松原莉央 | 我挑图案只看最后留在纸上是什么样。纸花若够利落，我也不会嫌它没用。 | 倒过来递道具，就得想清楚每样怎么摆。别只把“倒序”写在牌子上敷衍人。 |
| 松原叶太 | 影子那么大，纸环却那么小？我要盯住边看！先声明，我说的是影子大。 | 先出来的是花束？那我就当它是去叫纸鸟起床的。彩球最后来，准是圆得不好排队！ |
| 花井庄吾 | 花束影子一团一团的，我就想起揉面。放心，我分得清，节目里那团不能下锅。 | 先花束后彩球，好比先端点心再上正餐。我倒想看看，这顺序怎么让人等得住。 |
| 花井佳乃 | 我想先猜影子，再看它是什么。猜错你也别替我圆，我又不是输不起这一句。 | 谢幕也能倒着来？我就等彩球出来再喊好，免得喊太早，被文说我抢先下注。 |
| 花井结衣 | 花束和纸鸟都要看。要是影子像小吃，我会先记住它的样子，不急着给它起菜名。 | 花束、纸鸟、彩球……我已经按这顺序想出三道菜了。还没做，只是肚子抢先编节目。 |
| 花井悠 | 我想看纸鸟的轮廓。影子里没有颜色，翅膀画得清不清楚就特别明显了。 | 彩球留到最后，我会想等一等。节目单只要写清楚，倒着来我也能跟上。 |
| 水泽修吾 | 影子戏不必我做记录吧？那我想看花束，单纯看看形状，今天不替它分类。 | 我已经记住彩球在最后了。到时若提前起身，多半是想去拿水，不是没听懂倒序。 |
| 水泽奈绪 | 我想看纸环影子慢慢变的那一段。跟着它数拍子应该有趣，数错也不会耽误演员。 | 我得忍住见花束就鼓掌的习惯。倒也不用忍，节目单没说掌声只能放最后嘛。 |
| 水泽透 | 我想看纸鸟。遮住折痕以后，轮廓若还能认出来，才算道具做到了点上。 | 道具倒着递，得让人看得懂，不是把清单翻过来就结束。我会留意幕边那一下。 |
| 柏木信彦 | 这回挑影子没有标准答案。我打算选纸环；解释到这里就够了，再讲就像出题了。 | 我想先把花束、纸鸟、彩球的次序记好。不是考你，是免得自己按旧习惯提醒错了。 |
| 柏木美纪 | 花束的影子像一段没写人物的故事。我想看看它怎么动，再给自己留个开头。 | 花束先出场，好像故事从掌声开始。彩球最后出来时，开头又能换一种讲法。 |
| 柏木纱穗 | 纸鸟要是被环影盖住，我可能会一直盯着交叠的地方。听起来比硬猜是什么有趣。 | 倒序谢幕写清楚就行。我可不想有人见了花束就来催后排的人收东西。 |
| 柏木铃 | 我想选纸鸟。影子没有纸的颜色，翅膀却还在，像画纸上留下的一块夜色。 | 我想等纸鸟从幕里出来。它前面是花束，后面是球，中间应该很好画。 |
| 黑川源藏 | 我看纸环，边缘歪不歪，投在幕上更显眼。看完再说做工，光听名字断不了。 | 东西从幕后递出来，拿稳是第一件事。顺序再新鲜，也别让道具抢了人的手。 |
| 黑川铃音 | 我想看花束轮廓。小细节隐去以后，哪一处还撑得住形状，很值得留心。 | 先花束后纸鸟，轻重和形状都变了。我想看看这两样之间怎样停顿。 |
| 片桐岳 | 纸环影子能变成什么样，我想猜一猜！先说好，猜错算眼力没跟上，不能怪纸环。 | 彩球留最后，好，我就等它！不过递花束也得有气势，不能因为先出来就随便一挥。 |
| 森田哲夫 | 我想看圆环。一个简单形状换角度就不同，比堆一箱新道具省事，也未必省工。 | 倒着递道具，放置的位置也得跟着调。我想看这点，别让漂亮谢幕变成到处找东西。 |
| 森田文枝 | 我偏要看影子里的花束，平时总被颜色先拉住眼睛，这回让轮廓先说话。 | 我想挑谢幕的彩带图案。既然节目敢倒着排，图案也别选得像公文边框那么拘谨。 |
| 森田真帆 | 我想看纸鸟转过去那一下。先坐着看明白，散场再琢磨自己的纸能不能折出那个轮廓。 | 纸鸟在花束后面出来？我想看看它怎么接住上一样的动作，小道具交接也很有看头。 |
| 滨野庄吉 | 纸环的影子再大，也大不过我见过的——好，好，我先看完这场再说尺寸。 | 从花束往回讲到彩球，我也能把故事这么讲。只是小凪八成会问，漏掉的中间怎么算。 |
| 滨野凑 | 我选纸环吧，形状简单，看着不费劲。也可能现场一看，又被纸鸟拐走了。 | 谢幕倒着来，我坐着看就行。道具顺序变了，也不用我跟着倒着坐吧。 |
| 滨野小凪 | 我想看纸鸟的影子到底多大。外公若说比船还大，我得问他指的是哪条边。 | 纸上写花束先、彩球后。我想看外公会不会没看节目单，就说自己早猜到了。 |
| 早濑诚一 | 影子会变，观赏的位置总有标记。我按现场安排站，别让自己的影子挡了纸鸟。 | 花束先出不等于结束，节目单这样写就够清楚。我会等最后的彩球，不提前催人走。 |
| 早濑梓 | 我想选花束影子。没有颜色，倒能先想象它是蓝的、绿的，或者三种都不是。 | 倒序谢幕里我最等纸鸟。不知道放在花束和彩球中间，它会不会显得特别轻巧。 |
| 早濑树 | 我会看纸鸟。先别问我它像什么，等轮廓出现再说，我不想照着名字猜。 | 彩球放到最后挺好。我想看整套道具怎么接上，不用特意给我讲什么叫倒序。 |
| 田所仁 | 我想挑花束，看着旺盛。可别问我影子能有多少收成，这回我是来凑热闹的。 | 花束先出场，够精神！至于最后的彩球能不能把场子撑住，我准备好好等着看。 |
| 田所澄江 | 纸环那样清清爽爽的，我想选它。农忙时什么都往篮里塞，纪念页倒不用挤满。 | 花束一出，我可能就想喊好。今天没人叫我凭掌声分高低，我想夸哪段就夸哪段。 |
| 田所日和 | 我想猜纸环最后像什么！不计分我也会认真猜，但别顺手把我排进什么名次里。 | 彩球最后亮相，听着挺有劲。我等它出来，不猜冠军，这又不是谁压轴谁就赢。 |
| 织部沙耶 | 我选花束，先看它边缘疏密。影子不用争颜色，反而更容易看出哪里该留空。 | 先花束再纸鸟，繁一点的形状退下，让轻的接住。我期待这个次序，不急着评价彩带。 |
| 织部杏 | 我想看纸鸟。影子戏就是人摆道具，猜错也没什么，别替我的选择添神秘解释。 | 先花束，再纸鸟，最后彩球，我记得。只要不是临时叫我代报节目，倒序也挺轻松。 |
| 橘悠真 | 今年的目标是纸鸟之影！目标听着壮阔，任务其实很小：认真看，再选一页喜欢的。 | 花束先行，纸鸟随后，彩球压阵！好，我把三样都记住了，今天不需要另外编一支队伍。 |
| 榊怜司 | 我来看影子戏，算是给纸偶找个同行。先声明，选纸鸟不代表我要上台介绍它的家谱。 | 倒序谢幕我能接受，倒序解释笑话就算了。彩球放最后，希望它不用把前情再讲一遍。 |
| 片山辰夫 | 影子也能占满一幅幕！我尤其想看花束，出场轮廓一定得让后排也认得出。 | 从谢幕的花束开演，好胆量！我今天先当观众，看看最后一只彩球怎么收住这个场。 |
| 片山文 | 我想猜纸环的样子，可没人记分就别替我算赢。玩得认真和非得比一场是两回事。 | 先花束后彩球，行，我等它亮全。辰夫若现在就谢幕，我可不会配合他再喊一次。 |
| 佐伯史郎 | 我对纸环投影最有兴趣，同一个圆换个方向就——先不展开，我想把演出看完整。 | 倒序的趣味得看观众原先期待什么。我打算先当观众，讲解等有人真想听再说。 |
| 南条律 | 三种影子我已列好了，可纪念页只选一种。我还在纸环和纸鸟之间比较线条。 | 花束、纸鸟、彩球，次序已核对。我得另写“这是演出安排”，免得自己当成记录错误。 |
| 浦田岩男 | 我想看看纸环怎么拿稳。影子变形可能是手法，也可能是纸软，得等眼睛看了再说。 | 幕边递东西时，前一位得给后一位留手。我对这个比彩带花样更在意。 |
| 浦田实 | 纸鸟我挺喜欢，花束也不错。可别因我爹修船，就说我该选像船帆的那个影子。 | 我等花束先出来那一刻，听起来像把结尾当开头。我看戏也爱这种不费劲的小意外。 |
| 高桥由纪 | 纸环、纸鸟、花束各有位置就好。纪念页只挑一个，我准备按自己的喜欢挑，不替大家统一。 | 我会按花束、纸鸟、彩球核对交接。顺序倒着排，清单就该照实际改，省得台后猜。 |
| 高桥修 | 纸环吧，简简单单一个圈。要是看着看着像个大饼，我会先找吃的，再回来聊天。 | 谢幕能倒着来，收道具可不能急。我先把自己的事做完，空下来再挑彩带图案。 |
| 三枝登志 | 我要看花束影子。看不见花色，就不忙着认是哪种，猜错了也不丢人。 | 顺序倒一倒就叫新节目？听着机灵，我得看看它怎么倒，不能光凭名字就夸。 |
| 三枝航 | 我想看纸鸟。姑妈若选花束也好，各留各的图案，不必为了照顾谁凑一对。 | 我准备认真看纸鸟那一段，彩带也自己挑一个。姑妈有她的安排，我不用代她选。 |
| 野村圭介 | 我想看纸环怎么变形。难得不用盯着路况判断尺寸，影子大一点小一点都能放心看。 | 彩球最后出来，我记下了。这回看节目照节目单，不能用平时收工的习惯判断结束。 |
| 野村美穗 | 影子戏只要看得懂轮廓就能跟上，我挺喜欢。花束那页，我想按自己的眼光挑。 | 倒序谢幕没有要我补认的老规矩，照今天的顺序看就行。我想把注意力留给纸鸟。 |
| 野村桃 | 我想看纸鸟！它会不会把翅膀展开？如果只是影子动，也可以，我会看纸怎么拿。 | 纸鸟在花束后面才出来，我会等。它是道具，我知道，不用给它准备吃的。 |
| 久野朔 | 我想看纸环从圆变窄的过程。同一件东西的轮廓变了，记录时得记清看的方向。 | 我想留意幕边递出纸鸟的瞬间。前后道具一样，顺序不同，记下来的场面也会不同。 |


## 个人剧情挂接

每条只在原事件真实完成、当前关系合格且玩家主动选择回顾时调用；细节条件见10号文件与JSON。

| 人物 | 原事件ID | 事件 | 当前关系要求 | 对白 |
|---|---|---|---|---|
| 朝仓正臣 | npc.asakura_masaomi.heart_02 | 没有客人的桌子 | 不限当前关系 | 一见观众席，我就记起那回排完座位，偏偏没给自己留一个。你陪我搬来的凳子，可比我纸上画的座位管用。 |
| 朝仓直央 | npc.asakura_nao.heart_02 | 先摆好的棋 | 不限当前关系 | 看着可以坐下来聊天的地方，我就想起那盘早摆好的棋。绕一圈才请你坐下，确实费事；只下一盘棋，本来也足够有趣。 |
| 朝仓直央 | npc.asakura_nao.heart_12 | 反过来的一次邀请 | 当前与该NPC交往或已婚 | 节目排得再周全，也可能像我那份被千夏揭穿的计划。收起来以后，我们照样玩得下去；只是我临场想赢的心可没收起来。 |
| 朝仓千夏 | npc.asakura_chinatsu.heart_02 | 袖子先露馅 | 不限当前关系 | 一说纸花，我就想起铃盯着我袖子的眼神。我还端着架子呢，她一句话，花没出场，破绽先出来了。那也算一个响亮开头！ |
| 朝仓千夏 | npc.asakura_chinatsu.heart_06 | 只有你能退票 | 不限当前关系 | 这里有纸花，就害我想起练习时那只怪鸟。明明准备的是花，它偏换个身份出来；失败版本我也记了一份，不能让它白忙。 |
| 朝仓千夏 | npc.asakura_chinatsu.heart_12 | 假退票真牵手 | 当前与该NPC交往或已婚 | 看见节目单，我就想起你识破我那回小把戏。后来一起弄出的失败节目更离谱，真让它上台，退票两个字恐怕得写大点。 |
| 久世小澄 | npc.kuze_kozumi.heart_18 | 祖父没来检查 | 该NPC为当前配偶 | 纸鸟道具让我想起爷爷来农场那次。三个人谁都记不全旧机关，最后折出怪动物。我和你偏留下最怪的，倒省了争哪只像。 |
| 藤野宗平 | npc.fujino_sohei.heart_02 | 标题比事情大 | 不限当前关系 | 一给节目写标题，我就想到那回的小改进清单。坐垫也想写出庆典的气派，春枝一句话把我拦住了。大标题我还是喜欢，但得配得上事情。 |
| 藤野宗平 | npc.fujino_sohei.heart_04 | 没参加的人也住在这里 | 不限当前关系 | 谈到参加方式，我就记得我们那回把选择说清楚的活动。今天大家都到场，玩哪项仍各自决定；一个“都”字不能替人答应全部。 |
| 藤野宗平 | npc.fujino_sohei.heart_08 | 没送出去的合影 | 不限当前关系 | 那张没直接拿去公开的合影，我记得。谁愿意留下什么得先问清；今天人都到场，也不等于人人都愿意进同一张记录。 |
| 藤野春枝 | npc.fujino_harue.heart_04 | 被排进去的一下午 | 不限当前关系 | 一见活动安排，我就记起那次被排进去的下午。我已经有约，宗平得重新找办法。愿意搭把手，跟随时都有空，可是两回事。 |
| 松原恒介 | npc.matsubara_kosuke.heart_08 | 客人没买的东西 | 不限当前关系 | 来看看未必就要买，这话我也对叶太讲过。那回他觉得客人空手走是不喜欢店，我嘴上劝他，其实自己也有过那份别扭。 |
| 松原晴人 | npc.matsubara_haruto.heart_12 | 被认真夸回来 | 当前与该NPC交往或已婚 | 马戏叫人等精彩，我却想到咱们聊那些出糗小事的约会。没把自己说成场场都能救回来的人，反而聊得更久，挺奇妙的。 |
| 松原莉央 | npc.matsubara_rio.heart_10 | 没有改掉的约定 | 不限当前关系 | 节目有正式安排，人也有自己的约。那回小制作，明明有省事的替代，我还是把时间留着；答应你是一回事，我自己想做也是一回事。 |
| 花井悠 | npc.hanai_yu.heart_04 | 答应的两件事 | 不限当前关系 | 活动一多，我就想起自己同时答应店里和朋友那回。我以为挤一挤就行，结果得分别去说明、重新约时间，谁都不能当作没答应过。 |
| 花井悠 | npc.hanai_yu.heart_06 | 今天我没有帮忙 | 不限当前关系 | 只看节目也很好。我想到有一天只顾着玩，回去还怕自己没帮上忙；妈妈叫我一起吃东西，原来那张饭桌不用先做完事才有我的位置。 |
| 水泽奈绪 | npc.mizusawa_nao.heart_02 | 总从第一页开始 | 不限当前关系 | 我以前练错一下就从头来，后半段都快等急了。那回请你听完整段，错音也留在中间。今天看人演节目，我倒会惦记他们怎么接着往下演。 |
| 水泽奈绪 | npc.mizusawa_nao.heart_06 | 没有用途的练习 | 不限当前关系 | 我和透还真讨论过，爱好能替家里做点什么。结果那段不打算登台的合奏，节奏乱了也好玩。今天来当观众挺好，不用看见舞台就想着交一份成果。 |
| 水泽奈绪 | npc.mizusawa_nao.heart_08 | 错了一拍的合奏 | 不限当前关系 | 修吾和透跟我试节奏那回，乐曲还没结束，大家先笑起来了。今天当观众，我又想起那一下错拍。那段留在家里玩，也很像个小节目呢。 |
| 水泽透 | npc.mizusawa_toru.heart_08 | 方案先别拿出来 | 不限当前关系 | 母亲说不是来请我修人的那回，我确实答不上话。她只讲练习不顺，我就忙着找问题。今天看演出，我仍会挑设计，可不把每个停顿都当故障。 |
| 柏木信彦 | npc.kashiwagi_nobuhiko.heart_04 | 两种都对的答案 | 不限当前关系 | 纱穗那种解法，我亲手试过才服气。这里的小节目也让我想看看别人会怎么做，不能只认我熟悉的一条路。 |
| 柏木美纪 | npc.kashiwagi_miki.heart_08 | 自己也会忘词 | 不限当前关系 | 我也有一句都接不下去的时候，多亏奈绪愿意陪我练。看人上台，我总会多留意那些还不太熟的停顿。 |
| 柏木纱穗 | npc.kashiwagi_saho.heart_02 | 多出来的一条规则 | 不限当前关系 | 那条临时添上的规则，只有我知道，当然不公平。这里的玩法写得明白，我也想让你能先看清，再决定玩不玩。 |
| 片桐岳 | npc.katagiri_gaku.heart_12 | 一句就说出来了 | 当前与该NPC交往或已婚 | 我们给卡住的小玩具添了个荒唐规则，结果玩得更开心。这里也有小节目，我倒想记着，笑出来比开场白练得顺不顺更实在。 |
| 森田文枝 | npc.morita_fumie.heart_08 | 唱错了也要把这一段唱完 | 不限当前关系 | 那次合唱越唱越乱，我最后也没想去比什么分。看人登台当然有趣，可我们自己聚着唱的那一段，也不缺个奖来收尾。 |
| 森田真帆 | npc.morita_maho.heart_12 | 这次换你选 | 当前与该NPC交往或已婚 | 那次计划断了，我一下拿出两个替代玩法。现在来到这些小节目旁，又想赶紧问你喜欢哪个；慢一步听回答，也不会少掉好玩的事。 |
| 滨野凑 | npc.hamano_minato.heart_02 | 慢慢拆就行 | 不限当前关系 | 那个纸游戏，我想半天是真没想明白，不是故意让你。今天看见小节目，也觉得不会就问一声，省得装懂还得装得很忙。 |
| 滨野凑 | npc.hamano_minato.heart_08 | 今天就是犯懒 | 不限当前关系 | 那天没去凑热闹，我就是想躺着，也有点怕不会玩。后来挑个小环节试试，没成也挺好，今天一样可以自己挑喜欢的。 |
| 滨野凑 | npc.hamano_minato.heart_10 | 轮到别人带路 | 不限当前关系 | 那回小凪负责的一小段，我跟着她的安排走，倒挺新鲜。这里也有不少玩法，我也想挑个自己好奇的，别总只问孩子想玩什么。 |
| 滨野凑 | npc.hamano_minato.heart_12 | 轮到我跟着你 | 当前与该NPC交往或已婚 | 你熟悉的那项小活动，我当新手还真出了几次错。想起来挺乐的，和你玩的时候，不必总轮到我教，今天也一样。 |
| 滨野凑 | npc.hamano_minato.heart_18 | 舅舅这次真不会 | 该NPC为当前配偶 | 小凪来农场玩纸游戏，我老在同一处弄错，最后只好请她再说一遍。你问我丢不丢脸？比起装作故意输，还是这句省力。 |
| 早濑诚一 | npc.hayase_seiichi.heart_08 | 木笛也要检查吗 | 不限当前关系 | 梓问我要不要把木笛吹错也记下来，我才知道自己查得太细。今天来看演出，我可以先听一听，收东西时再讲我的顺序。 |
| 早濑梓 | npc.hayase_azusa.heart_04 | 不管用的别着急 | 不限当前关系 | 我对悠真说别着急，他反而更烦，那回真是劝错了。这里忙热闹的时候，我想帮忙就问缺哪一步，不能只递一句轻飘飘的话。 |
| 早濑梓 | npc.hayase_azusa.heart_10 | 没排好的合奏 | 不限当前关系 | 我们那段旋律没合上，改成口哨还不是照样笑出来。这里有人认真演，我们认真看，自己的小合奏也不必赶着搬上台。 |
| 早濑树 | npc.hayase_itsuki.heart_02 | 装作只是路过 | 不限当前关系 | 我那时嘴上说只是路过，真的玩起来却笑得最大声。今天要是想参加小节目，我会自己说，不用先给自己找个成熟点的借口。 |
| 织部杏 | npc.oribe_anzu.heart_10 | 卸下工作话术以后 | 不限当前关系 | 想到我念给你听的那句包装话，现在还想笑。马戏的夸张是给大家看的，那句广告却一本正经，比我故意讲笑话还灵。 |
| 橘悠真 | npc.tachibana_yuma.heart_02 | 第一次任务就认错人 | 不限当前关系 | 舞台开场可以气派，送东西可不能气派到把名字念反！你陪我核外包装那次，我到现在还记得自己想圆场的样子，确实该先道歉。 |
| 片山辰夫 | npc.katayama_tatsuo.heart_02 | 出场结束，故事还没开始 | 不限当前关系 | 马戏开场再热闹，也得留工夫给正文。我那回一分钟小戏，致意反倒最长，自己数过才舍得删姿势；现在想起来，舍不得的还挺多！ |
| 片山辰夫 | npc.katayama_tatsuo.heart_08 | 别人的版本更好玩 | 不限当前关系 | 一看舞台，我就想起美纪改的那种演法。我起初还想纠正，自己试了才发现另有趣味；旧版是我想的，也不妨碍新版让我乐。 |
| 三枝航 | npc.saegusa_wataru.heart_06 | 留给自己的一件事 | 不限当前关系 | 来看节目，我会想起那次自己想参加的轻松活动。先问清姨母真实安排，我便去了，回来也愿意讲高兴；不必把有自己的去处说成亏欠。 |
| 野村美穗 | npc.nomura_miho.heart_08 | 不想参加也还是邻居 | 不限当前关系 | 今天来看节目，是我想来。你见过我向村长说明有项活动没兴趣，也说别的事愿帮；那次把选择讲清了，邻居之间不靠每回都点头。 |

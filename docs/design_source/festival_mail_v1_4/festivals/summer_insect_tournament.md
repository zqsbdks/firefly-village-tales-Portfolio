# 夏斗虫大会

`festival.summer_insect_tournament`｜设计提案 V1.1，尚未接入引擎。

村民正式斗虫赛事；让培育成果获得舞台，也让没有参赛昆虫的玩家完整观赛。修复改变场地，不改变赛制或奖励。

## 1. 基本排期与全员出席

候选日期：summer / 6；候选开放 09:00，报名截止 12:00，散场 17:00。日期时间均可改。主持：藤野宗平（`npc.fujino_sohei`）。

**56人全部到场，参加核心活动的只是子集。** 普通日程在节日开放期间由出席配置覆盖；恋爱、好感和职业不影响到场。未参与核心活动的NPC在观众区、休息区或自由交流区，不能只在名单中出现而实际缺席。

## 2. 可执行流程

| 步骤 | 玩家／NPC行为 | 完成与推进 |
|---|---|---|
| 检录 | 说明规则；检查一只自有且现有斗虫系统允许参赛的昆虫，锁定其引用与参赛快照。 | explicit_player_continue_or_subsystem_completion |
| 签表 | 玩家加7个NPC赛位生成8人签表，种子本年固定；显示对手，不提前泄露未解锁昆虫。 | explicit_player_continue_or_subsystem_completion |
| 八强至决赛 | 三轮单败；玩家败后可看剩余比赛或跳到结果。半决赛负者并列第三。 | explicit_player_continue_or_subsystem_completion |
| 表演赛 | 正式成绩之外，播放两只常见昆虫的短演示；不授予培养资源。 | explicit_player_continue_or_subsystem_completion |
| 颁奖 | 冠军、亚军、并列第三、参赛四种记录；归还临时占用，解除昆虫锁定。 | explicit_player_continue_or_subsystem_completion |
| 自由交流 | 与日和、律和观众聊结果，随后自由离场。 | explicit_player_continue_or_subsystem_completion |

## 3. 玩法、判定与操作

1. 复用现有斗虫合法性、八项属性、技能、胜负判定，不自创第九属性或新的伤亡规则。
2. 签表中NPC选手为日和、律、树、片山文、片桐岳、早濑梓、田所仁；均为本次候选参赛安排，不改变职业。
3. 比赛通过隔离快照调用既有战斗结算，节日不写回死亡、伤病、永久消耗；若引擎不支持隔离适配，正式参赛保持禁用。
4. 平局按现有结果重赛一次；仍平局读取战斗引擎提供的规范化剩余生命比例，高者胜；再同分以报名时固定公开抽签序号决胜。
5. 失败或主动弃权不阻止观看和参与纪念；没有虫可只观赛。练习模式使用演示虫，不纳入正式榜。
6. 本年一次正式检录。未开赛可撤回换虫；首轮开始后禁止换虫、交易、融合参赛对象。NPC结果以固定seed和同一战斗规则离线计算。

所有数值为本轮可测试提案；缺适配时不能把说明文字当成已有功能。操作以移动、互动、确认、取消为抽象动作，键位交给现有输入系统。

## 4. 观赏演出

| 片段 | 建议秒数 | 动作与镜头内容 |
|---|---|---|
| 选手亮相 | 30 | 展示参赛虫与训练者，不展出玩家尚未解锁的特殊种类。 |
| 动作慢放 | 25 | 以刚结束回合的真实记录回放一段；不伪造逆转胜负。 |
| 冠军合影 | 20 | 冠军站中间，其余人自愿入镜；玩家败北仍可参与。 |

演出可逐段跳过；所有镜头、动画、音频资源未绑定，实际画面仍待制作。正式事件内允许必要文字对白，普通村民间闲聊只用动作与表情。

## 5. 重点角色与关系

| NPC | 本场职责 |
|---|---|
| 田所日和 | 主参赛者 |
| 南条律 | 参赛兼赛后记录，不能同时当裁判 |
| 早濑树 | 青少年参赛者，家长同行 |
| 片山文 | 参赛者 |
| 佐伯史郎 | 规则解说 |
| 久世小澄 | 修复后场务；修复前观众 |
| 久世守一 | 观众 |
| 藤野宗平 | 主持人 |
| 片桐岳 | 候选正式参赛者 |
| 早濑梓 | 候选正式参赛者 |
| 田所仁 | 候选正式参赛者 |

其余角色全员在场，详见本章末56人出席表。儿童／青少年不进入恋爱或单独约会候选。已婚对象只对当前配偶说婚后句；不是按高心数判断。五组既定暧昧遵循原资料，进入玩家确认关系后转友情，不新增嫉妒系统。

## 6. 全部本场已写对白

| 稳定文本ID | 说话者 | 触发 | 硬条件 | 文本 |
|---|---|---|---|---|
| festival.summer_insect_tournament.text.001 | 藤野宗平 | welcome | {} | 检录在这里，观众从旁边入场。今天让虫子上台，各位在台下认真看。 |
| festival.summer_insect_tournament.text.002 | 藤野宗平 | rules | {} | 三轮单败，半决赛落败者并列第三。先确认参赛虫，再看签表。 |
| festival.summer_insect_tournament.text.003 | 藤野宗平 | start | {} | 这一轮双方准备！结果按赛台记录公布。 |
| festival.summer_insect_tournament.text.004 | 藤野宗平 | result | {} | 本年名次：{rank_label}。胜负写清楚，努力也值得记住。 |
| festival.summer_insect_tournament.text.005 | 藤野宗平 | close | {} | 比赛结束了。还想聊哪一回合，慢慢聊。 |
| festival.summer_insect_tournament.text.006 | 藤野宗平 | decline | {} | 不参加也没关系，随意看看。 |
| festival.summer_insect_tournament.text.007 | 藤野宗平 | late | {} | 正式报名已经结束了。你还可以留下看后面的活动。 |
| festival.summer_insect_tournament.text.008 | 藤野宗平 | repeat_year | {} | 今年也来了。规则在这里，先看一看再决定。 |
| festival.summer_insect_tournament.text.009 | 系统 | leave_confirm | {} | 要结束这次节日活动吗？未完成的正式项目将按退出处理；已取得的结果和待领物会保留。 |
| festival.summer_insect_tournament.text.010 | 系统 | skip_show_confirm | {} | 跳过这一段演出？不会替你选择亲密回应，也不会自动赢得比赛。 |
| festival.summer_insect_tournament.text.012 | 田所日和 | pre | {} | 今天只看赛场上的本事。你准备好了，我可就认真来了！ |
| festival.summer_insect_tournament.text.013 | 田所日和 | win | {"player_result": "won_against_speaker"} | 行，这一场你赢得漂亮。明年我还来！ |
| festival.summer_insect_tournament.text.014 | 田所日和 | lose | {"player_result": "lost_against_speaker"} | 赢了就是赢了！不过你刚才那一下，确实把我吓了一跳。 |
| festival.summer_insect_tournament.text.015 | 南条律 | pre | {} | 记录本放好了，参赛时不看。临场翻页确实不太合适。 |
| festival.summer_insect_tournament.text.016 | 南条律 | post | {} | 我想再看一次刚才那回合。先问清楚：你现在愿意聊吗？ |
| festival.summer_insect_tournament.text.017 | 早濑树 | pre | {} | 我不是只来看看。名字已经报上去了。 |
| festival.summer_insect_tournament.text.018 | 早濑树 | post | {} | 刚才有点紧张。结果我还是想记下来。 |
| festival.summer_insect_tournament.text.019 | 片山文 | pre | {} | 按规则来。别因为我年纪大就偷偷让一手。 |
| festival.summer_insect_tournament.text.020 | 片山文 | post | {} | 这回输了？好，先把我错在哪儿讲清楚。 |
| festival.summer_insect_tournament.text.021 | 佐伯史郎 | post | {} | 台上发生过什么，记录里就写什么。精彩也不用添一笔。 |
| festival.summer_insect_tournament.text.022 | 久世小澄 | ruined | {"venue_variant": "ruined"} | 今天比赛在公共活动场。庙里还没开放赛场，别走错了。 |
| festival.summer_insect_tournament.text.023 | 久世小澄 | restored | {"venue_variant": "fully_restored"} | 赛台在这边。路已经通了，规则还是原来的规则。 |
| festival.summer_insect_tournament.text.024 | 久世守一 | post | {} | 我来看看。可别一见我，就急着让我讲虫神怎么想。 |
| festival.summer_insect_tournament.text.025 | 田所日和 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.tadokoro_hiyori", "required_context_tags": ["companion_present", "not_on_duty"]} | 赛完一起歇会儿？输赢已经记好了。 |
| festival.summer_insect_tournament.text.026 | 田所日和 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.tadokoro_hiyori", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.tadokoro_hiyori", "marriage_candidate": true, "adult": true} | 想牵会儿手再看决赛，你愿意吗？ |
| festival.summer_insect_tournament.text.027 | 田所日和 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.tadokoro_hiyori", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.tadokoro_hiyori", "adult": true} | 回农场再复盘？先说好，今天吃饭不计分。 |
| festival.summer_insect_tournament.text.028 | 田所日和 | decline_contact | {"companion_npc_id": "npc.tadokoro_hiyori", "contact_response": "declined"} | 好，那就这样待着。 |
| festival.summer_insect_tournament.text.029 | 南条律 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.nanjo_ritsu", "required_context_tags": ["companion_present", "not_on_duty"]} | 我留了空白页，你想讲哪一回合？ |
| festival.summer_insect_tournament.text.030 | 南条律 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.nanjo_ritsu", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.nanjo_ritsu", "marriage_candidate": true, "adult": true} | 记录可以晚点写。我想先和你一起坐会儿。 |
| festival.summer_insect_tournament.text.031 | 南条律 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.nanjo_ritsu", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.nanjo_ritsu", "adult": true} | 回去那页我们各写各的。现在不用急着总结。 |
| festival.summer_insect_tournament.text.032 | 南条律 | decline_contact | {"companion_npc_id": "npc.nanjo_ritsu", "contact_response": "declined"} | 好，那就这样待着。 |

同行分支优先级：当前配偶→真实交往对象→普通／好友。基础同行分支已覆盖全部18名成年可婚者，见第14节；不能拿别人的恋人台词替换。牵手等邀请提供“接受／保持这样”两项；跳过或拒绝均不扣好感，只有接受分支写真实接触标记。

## 7. 奖励与年度重复

首次参赛或看完一轮：斗虫大会纪念页；首次取得各名次解锁对应奖牌收藏标记；同年只一份名次结果，无培养数值和奖金。

本轮默认金币、好感、战斗和生产加成均为0；奖励是纪念收藏提案。收藏登记ID不等于现有物品ID。未映射实体物品时不生成物品。首次与每年奖励账本分开，重复点击不重复发放；未领权益跨年保留。

## 8. 邮件预告

发件人：藤野宗平；前一游戏日早晨发送，同年只发一次。

> **夏斗虫大会预告**
>
> {date_label}举行斗虫大会，{open_time}开始检录，{cutoff_time}截止。比赛场地：{venue_label}。有合适的虫可以参赛，空手来也能看。地点以当天公告为准。

日期、时间、场地由配置替换，未绑定时不可把占位符直接展示给玩家。修复状态在发送后变化时更新公告，最多追加一次迁场通知。

## 9. 神庙两态与候选地图

| 状态 | 场地规则 |
|---|---|
| ruined | 原候选场地，无惊蛰宫附加活动。 |
| fully_restored | 主赛场迁至惊蛰宫已修复庭院；56人全部迁入本节日公共场地，赛制奖励不变。 |

部分修复完全走荒废版本，不新增布置、站位或对白中间态。入口实例锁定场地版本。

| 候选功能空间 | 正式地图ID | 坐标 |
|---|---|---|
| 村庄公共活动场候选区 | null | null |
| 惊蛰宫已修复庭院候选赛区 | null | null |
| 赛台与休息区 | null | null |

候选路线键：`festival.summer_insect_tournament.route.main`；锚点顺序：festival.summer_insect_tournament.anchor.venue_1 → festival.summer_insect_tournament.anchor.stage → festival.summer_insect_tournament.anchor.result → festival.summer_insect_tournament.anchor.exit。只表达功能连接需求，不能当作地图已经完成。所有NPC另有独立候选站位键；空间不足就调整配置和分区，不删减出席者。

## 10. 状态机与存档

本场使用 `common_rules.json` 的完整转移表：`SCHEDULED → OPEN → PREPARED → ACTIVE → RESULT → SOCIAL → CLOSED`；只观赏走 `OPEN → SOCIAL`，整场不来为 `SKIPPED`，不可恢复技术错误为 `CANCELLED`。

本场核心控制器：`existing_battle_bracket`；步骤指针从 `festival.summer_insect_tournament.step.01` 开始，按上表推进。正式结果只由玩法完成／主动弃权／计时结束回调提交，不能由播放一句对白产生。

保存年度实例、场地快照、56人分工、阶段、正式次数、随机状态、玩法输入、同行与真实接触、展示进度、奖励和退还账本。具体字段与异常恢复见接入指南；保存时机服从主程序，不擅自加即时磁盘存档。

## 11. 本场特殊边界

- 战斗异常不判玩家负；保留轮次与参赛快照，恢复同一随机状态；恢复失败退回本轮开场，不重抽签。
- 参赛虫在外部系统被移除：停止当前轮并记录技术撤赛，保留已获参与记录，不生成替代虫或复制实体。
- 完全修复当天才入场：入场前锁定两态之一；场内修复标记变化下次实例生效。

另适用总规则中迟到、背包满、存读档、失焦、跨年、关系变化、离场再入及全员到场边界。

## 12. 完整56人出席与对白覆盖

| 稳定NPC ID | 姓名 | 岗位／活动 | 基础节日对白 |
|---|---|---|---|
| npc.asakura_masaomi | 朝仓正臣 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.asakura_nao | 朝仓直央 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.asakura_chinatsu | 朝仓千夏 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kuze_moriichi | 久世守一 | 观众 | 活动前、活动后均已写 |
| npc.kuze_kozumi | 久世小澄 | 修复后场务；修复前观众 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.fujino_sohei | 藤野宗平 | 主持人 | 活动前、活动后均已写 |
| npc.fujino_harue | 藤野春枝 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_kosuke | 松原恒介 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_noriko | 松原纪子 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_haruto | 松原晴人 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_rio | 松原莉央 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_yota | 松原叶太 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_shogo | 花井庄吾 | 观众／自由交流 | 活动前、活动后均已写 |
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
| npc.katagiri_gaku | 片桐岳 | 候选正式参赛者 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.morita_tetsuo | 森田哲夫 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.morita_fumie | 森田文枝 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.morita_maho | 森田真帆 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hamano_shokichi | 滨野庄吉 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hamano_minato | 滨野凑 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hamano_konagi | 滨野小凪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_seiichi | 早濑诚一 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_azusa | 早濑梓 | 候选正式参赛者 | 活动前、活动后均已写 |
| npc.hayase_itsuki | 早濑树 | 青少年参赛者，家长同行 | 活动前、活动后均已写 |
| npc.tadokoro_jin | 田所仁 | 候选正式参赛者 | 活动前、活动后均已写 |
| npc.tadokoro_sumie | 田所澄江 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_hiyori | 田所日和 | 主参赛者 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_saya | 织部沙耶 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_anzu | 织部杏 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tachibana_yuma | 橘悠真 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.sakaki_reiji | 榊怜司 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.katayama_tatsuo | 片山辰夫 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.katayama_fumi | 片山文 | 参赛者 | 活动前、活动后均已写 |
| npc.saeki_shiro | 佐伯史郎 | 规则解说 | 活动前、活动后均已写 |
| npc.nanjo_ritsu | 南条律 | 参赛兼赛后记录，不能同时当裁判 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.urata_iwao | 浦田岩男 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.urata_minoru | 浦田实 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_yuki | 高桥由纪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_osamu | 高桥修 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saegusa_toshi | 三枝登志 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saegusa_wataru | 三枝航 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_keisuke | 野村圭介 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_miho | 野村美穗 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_momo | 野村桃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kuno_saku | 久野朔 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |

出席56/56；活动前56/56、活动后56/56。18名成年可婚者每人均有普通同行、交往、婚后三分支。原主持和特殊节点文本保留。

## 13. 明确的指令、守卫与效果

以下为控制器实现合同，不是已有API；不得执行其中的描述文本。

|步骤|输入事件|通过条件|效果|
|---|---|---|---|
|检录|submit_insect|existing_battle_service_accepts|reserve_insect_reference|
|签表|confirm_bracket|eight_unique_entrants_ready|freeze_roster_and_seed|
|八强至决赛|battle_round_result|trusted_winner_or_tiebreak_result|advance_bracket_once|
|表演赛|watch_exhibition|shown_or_skipped|no_combat_resource_gain|
|颁奖|acknowledge_awards|final_bracket_committed|release_insect_reservation|
|自由交流|leave_social|explicit_exit_or_close|restore_schedule|

候选结果时刻：16:00；候选散场：17:00。预留一小时自由交流，保障玩家能找到未参赛NPC；实际时间仍可配置。

天气备选：雨天使用同一主场的遮棚候选区；全员入遮棚观赛，战斗规则不变。

只观赛分支：松原晴人补齐第8赛位；在参赛/观赛选择后锁定签表，不中途插入玩家。

## 14. V1.1新增：全员节日对白与完整同行关系

所有句子按原人物性格逐人编写，不套用同一人的口气。活动后句要求NPC实际经历本场主节目或对应天气替代版本；不要求玩家参赛，不默认玩家获胜。同行句需真实同处、已选择该对象且非值班，普通同行不是告白。

### 朝仓正臣｜`npc.asakura_masaomi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.asakura_masaomi.pre | 比赛有比赛的规矩，观众也不必总听我叮嘱。我先把位置让开，你按自己的意思看。 |
| 活动后 | festival.summer_insect_tournament.text.asakura_masaomi.post | 刚才大家等结果的时候，反倒最安静。那种认真，不用站到台上也看得出来。 |

### 朝仓直央｜`npc.asakura_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.asakura_nao.pre | 签表排得很明白，猜结果就没那么容易了。你愿意说说看好哪一场，我不急着替你下判断。 |
| 活动后 | festival.summer_insect_tournament.text.asakura_nao.post | 我预想了几种走向，还是有没想到的地方。旁观的人把事情想得太周全，也会失算。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.asakura_nao.friend | 赛表在这里。你想聊规则还是只看热闹，我都可以陪一会儿。 |
| 真实交往同行 | festival.summer_insect_tournament.text.asakura_nao.dating | 我没有替今天排出最合算的顺序。想和你待着，这件事先放在前面。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.asakura_nao.married | 你看比赛的方式和我不太一样，这正好。我想听你的判断，不是等你认同我的那一句。 |

### 朝仓千夏｜`npc.asakura_chinatsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.asakura_chinatsu.pre | 今天没有我设的机关，大家还会一齐屏住气。看来让人紧张，不一定要藏东西。 |
| 活动后 | festival.summer_insect_tournament.text.asakura_chinatsu.post | 我本来想学个解说的腔调，试了一句就觉得太长。精彩的地方，喊一声反而够了。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.asakura_chinatsu.friend | 一起看吧。要是我抢着猜，你就提醒我还没轮到公布答案。 |
| 真实交往同行 | festival.summer_insect_tournament.text.asakura_chinatsu.dating | 我想和你待在一起，不用靠猜谁赢才有话说。今天我能认真一回，你信不信？ |
| 当前配偶同行 | festival.summer_insect_tournament.text.asakura_chinatsu.married | 今天我不拿赛表逗你猜心思。喜欢哪个动作就说，咱们可以各自起一个很不正经的名字。 |

### 久世守一｜`npc.kuze_moriichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.kuze_moriichi.pre | 有人问我站哪边。站不挡路的这边，先把比赛看清楚再说。 |
| 活动后 | festival.summer_insect_tournament.text.kuze_moriichi.post | 看完还是觉得，有些时候少说两句，眼睛能多瞧见一点。不是神谕，就是我今天的心得。 |

### 久世小澄｜`npc.kuze_kozumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.kuze_kozumi.pre | 参赛的认真，观众也不用假装懂。没看清就问，别替台上的虫乱编来历。 |
| 活动后 | festival.summer_insect_tournament.text.kuze_kozumi.post | 我记住的不是谁喊得最响。那个忽然安静下来的瞬间，倒让人看得更认真。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.kuze_kozumi.friend | 想问比赛就问，不想问也可以站着看。我没有一定要你弄懂的那一套。 |
| 真实交往同行 | festival.summer_insect_tournament.text.kuze_kozumi.dating | 和你在一起时，我不用每句话都想着怎么交代。今天想安静一点，你也可以直说。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.kuze_kozumi.married | 你不用一直替我找能帮的事。今天能一起待着，对我来说已经是件具体的好事。 |

### 藤野宗平｜`npc.fujino_sohei`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.fujino_sohei.pre | 名单核过了，奖项也写清楚了。剩下的交给比赛，可不能靠我把开场说得响就定名次。 |
| 活动后 | festival.summer_insect_tournament.text.fujino_sohei.post | 结果一项项落到纸上，今天这场才算交代清楚。还想问规则的，散场前都可以来。 |

### 藤野春枝｜`npc.fujino_harue`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.fujino_harue.pre | 文今天是认真的，我就好好当她的观众。偷偷劝她别在意输赢，她大概还要瞪我。 |
| 活动后 | festival.summer_insect_tournament.text.fujino_harue.post | 她想聊结果，我就听；她想歇一会儿，我也不追着问。朋友之间不必替人安排心情。 |

### 松原恒介｜`npc.matsubara_kosuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.matsubara_kosuke.pre | 名次和纪念要分清楚，省得大家以为看一眼就能领一座奖牌。规则清楚，热闹才不生误会。 |
| 活动后 | festival.summer_insect_tournament.text.matsubara_kosuke.post | 一份记录存好了，来年就有得比较。纪念品不必越做越大，收起来方便也要紧。 |

### 松原纪子｜`npc.matsubara_noriko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.matsubara_noriko.pre | 我先看比赛，等结束再找孩子们聊。不是每回全家出来，都得由我决定大家干什么。 |
| 活动后 | festival.summer_insect_tournament.text.matsubara_noriko.post | 看得太投入，差点替台上的人喊下一步。好在他们听不见我这一套瞎指挥。 |

### 松原晴人｜`npc.matsubara_haruto`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.matsubara_haruto.pre | 我先把赛表看清，轮到什么安排就认真做什么。可不能光靠嘴上说得像个行家。 |
| 活动后 | festival.summer_insect_tournament.text.matsubara_haruto.post | 台下夸一句容易，台上每一步可不是说出来的。我今天倒有几句夸奖想讲得具体些。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.matsubara_haruto.friend | 看比赛有不同乐趣。你爱看什么就说，我今天不负责把每个人都劝成一样。 |
| 真实交往同行 | festival.summer_insect_tournament.text.matsubara_haruto.dating | 要说好听的话，我倒会不少。可今天更想把这段不赶时间的空闲留给你。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.matsubara_haruto.married | 我能把每一场都夸得好听，可在你面前就不必卖力推销了。喜欢的和没懂的，我都照实讲。 |

### 松原莉央｜`npc.matsubara_rio`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.matsubara_rio.pre | 哪种结果算平局，牌上已经写了。先看清这个，等紧张起来就不用临时争。 |
| 活动后 | festival.summer_insect_tournament.text.matsubara_rio.post | 我喜欢把判定直接摆出来。看得明白，输了赢了才不必靠旁边的人乱猜。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.matsubara_rio.friend | 分数和名次写得清楚，我们可以照着看。有疑问就问，别靠人群喊得响判断。 |
| 真实交往同行 | festival.summer_insect_tournament.text.matsubara_rio.dating | 和你一起看，我也会分心。规则没记错，就是有时会忘了自己正要说哪句。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.matsubara_rio.married | 你有不同的看法就直接说。我想和你一起看，不是想再找一个只会点头的观众。 |

### 松原叶太｜`npc.matsubara_yota`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.matsubara_yota.pre | 今天我要记住最厉害的一招！招式名字先不编，不然小树又要问我到底看见了什么。 |
| 活动后 | festival.summer_insect_tournament.text.matsubara_yota.post | 我想给每场画一格，可有几格没看清。我先空着，不能为了画满就乱添。 |

### 花井庄吾｜`npc.hanai_shogo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.hanai_shogo.pre | 有比赛就有人惦记输赢，我懂。可看得再投入，散场以后也得想想自己饿不饿。 |
| 活动后 | festival.summer_insect_tournament.text.hanai_shogo.post | 这阵欢呼可真响。我刚才跟着喊了一声，转头差点忘了自己正和谁说话。 |

### 花井佳乃｜`npc.hanai_kano`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.hanai_kano.pre | 我还没决定支持谁，先把每个人的虫看清楚。文要是问起，我就照实说。 |
| 活动后 | festival.summer_insect_tournament.text.hanai_kano.post | 看得我手心都攥紧了，明明我又没参赛。等下坐下来，可别再让我猜谁会赢。 |

### 花井结衣｜`npc.hanai_yui`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.hanai_yui.pre | 今天我先当观众，不把什么都往新菜上想。虫子的动作和点心摆盘，差得可远了。 |
| 活动后 | festival.summer_insect_tournament.text.hanai_yui.post | 我发现认真看一场，时间过得挺快。等散场大家说饿，才想起来原来已经坐了这么久。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.hanai_yui.friend | 想听我猜吗？我对比赛还没那么懂，猜错了得让我重新看看。 |
| 真实交往同行 | festival.summer_insect_tournament.text.hanai_yui.dating | 我们就这样看一会儿吧。今天的约会不用另准备什么，热闹已经在这里了。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.hanai_yui.married | 我差点又问你饿不饿了。先问点别的吧，你今天最想慢慢聊的是哪一件事？ |

### 花井悠｜`npc.hanai_yu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.hanai_yu.pre | 我想听听每个结果为什么这样判。光跟着旁边的人喊，回头又说不清自己看了什么。 |
| 活动后 | festival.summer_insect_tournament.text.hanai_yu.post | 有几处我还是没弄懂。等会儿问小树，也先问他有没有空，不把他当一本随叫随到的规则书。 |

### 水泽修吾｜`npc.mizusawa_shugo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.mizusawa_shugo.pre | 今天我是来观赛的，不给输赢开方子。你要问哪边能赢，我也只能和你一起等结果。 |
| 活动后 | festival.summer_insect_tournament.text.mizusawa_shugo.post | 有些人很快就能把心情说出来，有些人得再坐一会儿。我先不替谁下结论。 |

### 水泽奈绪｜`npc.mizusawa_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.mizusawa_nao.pre | 我把规则看过一遍了，还是想边看边学。不会因为旁边的人都懂，就装作自己也懂。 |
| 活动后 | festival.summer_insect_tournament.text.mizusawa_nao.post | 能看明白的比开场多了一点。下回再来，我大概就不用一遇到停顿便跟着紧张。 |

### 水泽透｜`npc.mizusawa_toru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.mizusawa_toru.pre | 回放要看真实发生的那一段。只挑最热闹的角度，反而容易把关键漏掉。 |
| 活动后 | festival.summer_insect_tournament.text.mizusawa_toru.post | 慢放有用，得知道自己在看什么才行。不然只是把没看懂的地方又看慢了一遍。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.mizusawa_toru.friend | 你想听解释，我就讲知道的部分。不知道的留着问别人，比硬凑一个好。 |
| 真实交往同行 | festival.summer_insect_tournament.text.mizusawa_toru.dating | 我想跟你一起看。说得已经够明白了，不需要拿一堆比赛分析当开场。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.mizusawa_toru.married | 我挑剔归挑剔，没打算把你喜欢的地方一项项驳回。先说吧，我听着。 |

### 柏木信彦｜`npc.kashiwagi_nobuhiko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.kashiwagi_nobuhiko.pre | 我想让孩子们先说自己的观察，再听解说。意见不一样，也不用急着选一个标准答案。 |
| 活动后 | festival.summer_insect_tournament.text.kashiwagi_nobuhiko.post | 刚才有人提出的疑问很好，不是因为问得难，是把没看明白的地方讲得很清楚。 |

### 柏木美纪｜`npc.kashiwagi_miki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.kashiwagi_miki.pre | 比赛本身就有起伏，我今天少给它添故事。选手还没动手，先替人写好结局可不妥。 |
| 活动后 | festival.summer_insect_tournament.text.kashiwagi_miki.post | 回去讲这场时，我想把那些等结果的停顿也留下。可不能每句话都变成惊险万分。 |

### 柏木纱穗｜`npc.kashiwagi_saho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.kashiwagi_saho.pre | 你会先看动作，还是先看对手怎么应对？我只是好奇，不打算把你的答案拿来打分。 |
| 活动后 | festival.summer_insect_tournament.text.kashiwagi_saho.post | 我原先以为自己抓住规律了，后来又得重新想。今天这一点，比猜中结果还让我在意。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.kashiwagi_saho.friend | 你想怎么猜都可以，我不把这件事弄成答题。看法不同，才有值得聊的部分。 |
| 真实交往同行 | festival.summer_insect_tournament.text.kashiwagi_saho.dating | 能和你一起留在这里，我很喜欢。你若有别的安排，请当面告诉我，别让我自己猜。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.kashiwagi_saho.married | 我很想把这一段时间留给我们。你若想歇着就直说，不用猜哪种回答能让我高兴。 |

### 柏木铃｜`npc.kashiwagi_suzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.kashiwagi_suzu.pre | 看不清的时候，我就看大家的脸。有的人嘴巴没动，眉毛已经跑到很高的地方。 |
| 活动后 | festival.summer_insect_tournament.text.kashiwagi_suzu.post | 我想画一张很安静的比赛。不是没发生事情，是所有人都在等下一下。 |

### 黑川源藏｜`npc.kurokawa_genzo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.kurokawa_genzo.pre | 规矩定好了，就看临场的本事。岳要上场，我也不会站旁边替他把每句话都说了。 |
| 活动后 | festival.summer_insect_tournament.text.kurokawa_genzo.post | 手上有没有练过，紧张的时候最瞒不住。看出不足也不用急着丢脸，知道该练哪里就行。 |

### 黑川铃音｜`npc.kurokawa_suzune`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.kurokawa_suzune.pre | 我对比赛规则还在慢慢记。先看清动作，再问问题，应该能少打断别人一点。 |
| 活动后 | festival.summer_insect_tournament.text.kurokawa_suzune.post | 有人在名次之外也记下了过程，我觉得那张记录很有意思。过一阵再翻，可能会看到不同的事。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.kurokawa_suzune.friend | 你想仔细看，我就先不说话。想聊的时候再叫我，我也有几个小问题。 |
| 真实交往同行 | festival.summer_insect_tournament.text.kurokawa_suzune.dating | 我喜欢能和你一起专心做一件事的感觉。就算只是看比赛，也会记得很久。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.kurokawa_suzune.married | 和你一起看时，我有问题也比较敢慢慢问。不用马上答出来，想一想再说就好。 |

### 片桐岳｜`npc.katagiri_gaku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.katagiri_gaku.pre | 既然报了名，我就认真打。赛前把大话说完可没用，等上场再看本事。 |
| 活动后 | festival.summer_insect_tournament.text.katagiri_gaku.post | 有哪一步没做好，我自己也记着。先让我把今天的劲缓过来，再好好说下一回。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.katagiri_gaku.friend | 咱们可以各说一个最想弄明白的地方。一次别说太多，我也得认真想。 |
| 真实交往同行 | festival.summer_insect_tournament.text.katagiri_gaku.dating | 有你陪着，我确实高兴。不是要你替我鼓劲，就是想让你知道这一句。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.katagiri_gaku.married | 我在你面前还是会想逞强。不过今天你要听实话，我也能把没把握的地方说出来。 |

### 森田哲夫｜`npc.morita_tetsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.morita_tetsuo.pre | 赛台留了够用的位置，看起来简单，用起来才知道哪里不能省。我先看它怎样安排人。 |
| 活动后 | festival.summer_insect_tournament.text.morita_tetsuo.post | 人来人往，东西没碍着谁，就是安排得合适。台上我看，台边这些我也会留意。 |

### 森田文枝｜`npc.morita_fumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.morita_fumie.pre | 应援也不用都喊同一个口号。我喜欢哪一场，就按我自己的意思鼓掌。 |
| 活动后 | festival.summer_insect_tournament.text.morita_fumie.post | 大家热闹起来，穿什么颜色都显得有劲。我今天看得高兴，不必非挑一个理由。 |

### 森田真帆｜`npc.morita_maho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.morita_maho.pre | 岳要比赛，我就认真看。技术上的问题可以赛后聊，不用一开场就隔着人群喊过去。 |
| 活动后 | festival.summer_insect_tournament.text.morita_maho.post | 想问的地方我记着了。现在直接把人拦下来复盘，大概又是我太着急。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.morita_maho.friend | 想看哪边就去，我跟着。看不清的时候换个公开位置，别硬站着着急。 |
| 真实交往同行 | festival.summer_insect_tournament.text.morita_maho.dating | 我今天不替你安排最好看的部分。我想陪你看你愿意看的，理由就这么简单。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.morita_maho.married | 有想问的地方就讲，我不替你抢着问。今天让我练练陪着等，也挺有必要。 |

### 滨野庄吉｜`npc.hamano_shokichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.hamano_shokichi.pre | 看比赛，最忌讳把还没发生的事讲得跟已经赢了一样。我今天尽量管住这张嘴。 |
| 活动后 | festival.summer_insect_tournament.text.hamano_shokichi.post | 刚才那阵热闹够我讲一回了。真有哪处没看清，我就说没看清，不拿别的场补上。 |

### 滨野凑｜`npc.hamano_minato`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.hamano_minato.pre | 比赛的人忙着，我先在这里看。喊得大声也不见得帮得上忙，不过高兴了就拍两下手。 |
| 活动后 | festival.summer_insect_tournament.text.hamano_minato.post | 这一场一场地等，倒没觉得时间长。忙的不是自己，也能跟着认真一阵。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.hamano_minato.friend | 坐下慢慢看吧。听不懂的地方放一放，也不影响这一会儿过得舒服。 |
| 真实交往同行 | festival.summer_insect_tournament.text.hamano_minato.dating | 你在这里，我倒更愿意把时间放慢一点。比赛的节奏快，我们不用跟着忙。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.hamano_minato.married | 这边的时间可以过得慢一点。比赛里的事情急，咱们说句话不必也跟着抢节奏。 |

### 滨野小凪｜`npc.hamano_konagi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.hamano_konagi.pre | 我在看赛表，名字和轮次要对上。外公待会儿讲比赛时，我就知道他有没有又多算一回。 |
| 活动后 | festival.summer_insect_tournament.text.hamano_konagi.post | 我有一处没看清，所以记了一个问号。问号也是记录，不能随便把它涂成答案。 |

### 早濑诚一｜`npc.hayase_seiichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.hayase_seiichi.pre | 小树自己要参赛，就让他自己准备。我能提醒规则，不能替他把每个选择都做了。 |
| 活动后 | festival.summer_insect_tournament.text.hayase_seiichi.post | 看完想说的挺多，还是先听听小树自己的话。我的观察，不一定是他最在意的那一处。 |

### 早濑梓｜`npc.hayase_azusa`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.hayase_azusa.pre | 今天我也试一试。认真参赛和觉得新鲜不冲突，输赢都得按规矩算。 |
| 活动后 | festival.summer_insect_tournament.text.hayase_azusa.post | 上场时才知道，旁边看着觉得轻松的地方，也会让人忙乱。这回可算亲自试过了。 |

### 早濑树｜`npc.hayase_itsuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.hayase_itsuki.pre | 名字在赛表上，我已经确认过了。现在还想再看一遍规则，不是怕，只是不想漏。 |
| 活动后 | festival.summer_insect_tournament.text.hayase_itsuki.post | 看别人比赛和自己准备，感觉确实不一样。我想先记自己的部分，不急着和别人比感想。 |

### 田所仁｜`npc.tadokoro_jin`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.tadokoro_jin.pre | 平时爱说收成，今天换个场合试试本事。可不能种地有经验，就当什么都能凭经验来。 |
| 活动后 | festival.summer_insect_tournament.text.tadokoro_jin.post | 一场结束，才知道自己开场想得太简单。有意思，我还想弄明白几处，不能只盯着名次。 |

### 田所澄江｜`npc.tadokoro_sumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.tadokoro_sumie.pre | 他们父女都有自己的准备，我就不在旁边叮嘱一长串了。今天我也想认真看比赛。 |
| 活动后 | festival.summer_insect_tournament.text.tadokoro_sumie.post | 热闹看够了，嗓子倒比平常费些。你别笑，我刚才确实比自己想的喊得响。 |

### 田所日和｜`npc.tadokoro_hiyori`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.tadokoro_hiyori.pre | 签表一出来，我就想赶紧开打。可准备归准备，该核对的还得一项项来。 |
| 活动后 | festival.summer_insect_tournament.text.tadokoro_hiyori.post | 我还没把这股比赛的劲放下来。先歇会儿，再说哪一回合最想重看，别急着替我总结。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.tadokoro_hiyori.friend | 想说哪一场就直说，我还挺喜欢听不同的看法。不过可别指望我每句都同意。 |
| 真实交往同行 | festival.summer_insect_tournament.text.tadokoro_hiyori.dating | 和你待一会儿，我不需要再找个比试的理由。今天也有不计输赢的时候。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.tadokoro_hiyori.married | 我有时一兴奋就把话抢走。你叫我一声，我就停，今天还想好好听你说。 |

### 织部沙耶｜`npc.oribe_saya`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.oribe_saya.pre | 赛台上的动作我未必都懂，但那股集中起来的劲，我看得很清楚。不会的地方，等赛后再问。 |
| 活动后 | festival.summer_insect_tournament.text.oribe_saya.post | 看比赛也得给眼睛歇一歇。我想去挑个舒服的位置，把刚才喜欢的几处慢慢说完。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.oribe_saya.friend | 你若想认真分析，我可以听。只想聊看比赛的心情，也一样有意思。 |
| 真实交往同行 | festival.summer_insect_tournament.text.oribe_saya.dating | 我愿意把这段空闲花在你身上。至于比赛，我们不必连喜欢的选手都一致。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.oribe_saya.married | 你要聊输赢，我陪你聊。想把比赛放一边也可以，和你在这里并不是只有这一种乐趣。 |

### 织部杏｜`npc.oribe_anzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.oribe_anzu.pre | 今天不需要我解释神意，真好。哪里登记、哪里看赛表，这些我倒能说清。 |
| 活动后 | festival.summer_insect_tournament.text.oribe_anzu.post | 刚才那阵安静让我也屏住了气。神不神秘另说，我只是个看得投入的普通观众。 |

### 橘悠真｜`npc.tachibana_yuma`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.tachibana_yuma.pre | 今天的赛表就是冒险图！不过赢了哪一场，得等比赛记录，不能让旁白抢先宣布。 |
| 活动后 | festival.summer_insect_tournament.text.tachibana_yuma.post | 我给今天想了个很长的标题，后来还是删短了。真正的比赛，不需要每个回合都叫决战。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.tachibana_yuma.friend | 我们先当两位认真观众。解说要是留白，也不用由我马上填上一个冒险故事。 |
| 真实交往同行 | festival.summer_insect_tournament.text.tachibana_yuma.dating | 我想陪你，今天这句不用加任何称号。你听清楚就好，不用替我接得很隆重。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.tachibana_yuma.married | 我不把今天说成特别任务了。和你待在一起这种小事，也值得我认真留出时间。 |

### 榊怜司｜`npc.sakaki_reiji`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.sakaki_reiji.pre | 器材放好了，剩下的我坐着看。别看我没挤到前面，就当我没在认真听。 |
| 活动后 | festival.summer_insect_tournament.text.sakaki_reiji.post | 回放那段挺有意思。我愿意多看，不代表愿意把整场解说重听三遍。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.sakaki_reiji.friend | 坐这儿也看得到，不用非往最热闹的地方挤。你想聊哪段，再叫我。 |
| 真实交往同行 | festival.summer_insect_tournament.text.sakaki_reiji.dating | 比赛归比赛，我想和你待着归我想。两件事都是真的，没必要拐着解释。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.sakaki_reiji.married | 不用非选一个观点来争。你说你的，我也说我的，能坐在一起就挺好。 |

### 片山辰夫｜`npc.katayama_tatsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.katayama_tatsuo.pre | 今天轮不到我上台，没关系，观众也能鼓掌得很有气势！不过先等他们把名字报完。 |
| 活动后 | festival.summer_insect_tournament.text.katayama_tatsuo.post | 文要是想聊比赛，我就好好听。这会儿抢她的故事，恐怕比抢舞台还难讨好。 |

### 片山文｜`npc.katayama_fumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.katayama_fumi.pre | 先把平局怎么算说清楚。我可不想到了要紧处，才发现自己记的是另一套规矩。 |
| 活动后 | festival.summer_insect_tournament.text.katayama_fumi.post | 结果就按今天的记。我还想再琢磨几步，可不是叫你换一种说法哄我。 |

### 佐伯史郎｜`npc.saeki_shiro`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.saeki_shiro.pre | 我负责说明看得到的动作，不替选手预言结果。资料再多，比赛也还没开始。 |
| 活动后 | festival.summer_insect_tournament.text.saeki_shiro.post | 记录和第一眼的印象有出入时，我宁可再核对一次。好听的解释，得让事实站得住。 |

### 南条律｜`npc.nanjo_ritsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.nanjo_ritsu.pre | 参赛前要核对的我已经写好了。等上场时把本子收起来，不能每个动作都先抄一遍。 |
| 活动后 | festival.summer_insect_tournament.text.nanjo_ritsu.post | 我有几处想重看，不过不急着把今天说成证明了什么。一次比赛，能记下的也有边界。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.nanjo_ritsu.friend | 我们把问题一个个说，不用急着得出同一个结论。你看的角度可能正好是我漏的。 |
| 真实交往同行 | festival.summer_insect_tournament.text.nanjo_ritsu.dating | 我想听你的，不只是比赛意见。今天过得怎么样，这个我也很在意。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.nanjo_ritsu.married | 我把问题一个个问。你提醒我跑题了，我就回来，不把和你聊天也变成一整页记录。 |

### 浦田岩男｜`npc.urata_iwao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.urata_iwao.pre | 赛台旁能走动的地方留得很清楚。共享的场地，别为了自己看得近就挡着别人。 |
| 活动后 | festival.summer_insect_tournament.text.urata_iwao.post | 收场也是活儿。我等负责的人招呼，免得没问清就把还要用的东西搬走。 |

### 浦田实｜`npc.urata_minoru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.urata_minoru.pre | 我来看看大家怎么比赛。不用因为我住海边，就非得让我拿钓鱼来作比较。 |
| 活动后 | festival.summer_insect_tournament.text.urata_minoru.post | 我没押谁赢，倒看得挺自在。下回也能这样来，挑几场认真看看。 |

### 高桥由纪｜`npc.takahashi_yuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.takahashi_yuki.pre | 规则和名单要分开看。名字没落进这一轮，不等于被漏掉，先把赛程核对清楚。 |
| 活动后 | festival.summer_insect_tournament.text.takahashi_yuki.post | 结果写清楚，没看懂的人还可以再问。最怕散场以后，大家各自记着不一样的说法。 |

### 高桥修｜`npc.takahashi_osamu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.takahashi_osamu.pre | 选个看得清又不用踮脚的位置，比反复挤来挤去省力。今天这个办法还挺管用。 |
| 活动后 | festival.summer_insect_tournament.text.takahashi_osamu.post | 坐久了想换个姿势，偏偏总赶上大家屏住气。我这条腿的安排，比比赛还难猜。 |

### 三枝登志｜`npc.saegusa_toshi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.saegusa_toshi.pre | 我自己挑看哪场，不用拿年纪替我决定喜欢什么。规矩有不懂的，我会问。 |
| 活动后 | festival.summer_insect_tournament.text.saegusa_toshi.post | 紧张过了，现在坐一会儿正好。别一见我歇着，就当我后悔来凑热闹。 |

### 三枝航｜`npc.saegusa_wataru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.saegusa_wataru.pre | 我本来想把赛程全抄下来，后来发现拿着节目牌就够了。省下点心思，正好认真看。 |
| 活动后 | festival.summer_insect_tournament.text.saegusa_wataru.post | 最紧张的一段，我反而没做笔记。回头想想，今天也不是每件事都得交出一份记录。 |

### 野村圭介｜`npc.nomura_keisuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.nomura_keisuke.pre | 今天有人维护场内通道，我就不抢着干。把家人陪在旁边，也算一件要认真做的事。 |
| 活动后 | festival.summer_insect_tournament.text.nomura_keisuke.post | 有些规则我没看懂，桃倒问得很认真。今天能陪她多听几句，比我自己先猜对还好。 |

### 野村美穗｜`npc.nomura_miho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.nomura_miho.pre | 别人看得热闹，我还得先把规则捋一遍。不懂也没什么，装懂才没法问。 |
| 活动后 | festival.summer_insect_tournament.text.nomura_miho.post | 我现在能分清几种判定了。最开心的倒是旁边有人愿意慢慢解释，没有催我赶紧懂。 |

### 野村桃｜`npc.nomura_momo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.nomura_momo.pre | 我想看每只虫子上场的样子。喜欢它，也不用把它变成我自己的吧？ |
| 活动后 | festival.summer_insect_tournament.text.nomura_momo.post | 它们各有自己的主人和住处。我可以把喜欢的样子画下来，不必把什么都带回家。 |

### 久野朔｜`npc.kuno_saku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.summer_insect_tournament.text.kuno_saku.pre | 看赛表就知道要等多久。我今天留了时间，可以把想看的这一段看完。 |
| 活动后 | festival.summer_insect_tournament.text.kuno_saku.post | 几场看下来，最难记的是很短的那一下。慢放有用，但我也想记住当时的感觉。 |
| 普通／好友同行 | festival.summer_insect_tournament.text.kuno_saku.friend | 你想看就多留一会儿。我没把今天的空闲排得很满，等得起。 |
| 真实交往同行 | festival.summer_insect_tournament.text.kuno_saku.dating | 我在这里，是想陪你。比赛有什么看法，可以慢慢说，不急着找话题。 |
| 当前配偶同行 | festival.summer_insect_tournament.text.kuno_saku.married | 你想静一点，我就少说两句。还在这里陪着，不会因为安静就走开。 |

新增166条：56×2条前后对白＋18×3条同行分支。旧主持、规则、胜负、两态和少数人物专属节点仍按各自硬条件调用，不由新基础句代替。


# V1.2 年度扩展

## 夏斗虫大会

### B套：动作观察册

候选入口：`festival.summer_insect_tournament.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“开赛前，先看看起步、转向、停步。选你想记的一格就好，它不替谁预告胜负。”

**本段岗位**：主持藤野宗平；图板/道具协助：南条律。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 工作人员展示合法演示虫的起步慢动作；无攻击和胜负。
2. 画面依次显示转向、停步，图示标明仅为动作观察。
3. 三帧并列，玩家任选一帧记入年度页；演示虫来源取已解锁公共展示池。

| 选择 | 确认反馈 |
|---|---|
| 起步 | 观察册记下了起步这一格。 |
| 转向 | 观察册记下了转向这一格。 |
| 停步 | 观察册记下了停步这一格。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“观察册合上，签表还是原来的签表。参赛和观赛的朋友都请看清接下来的安排。”

**预告邮件附文**：赛前增加三段动作观察，空手也能选一帧留念；八人赛制和战斗规则照常。
### C套：纹样应援牌

候选入口：`festival.summer_insect_tournament.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“这三种应援牌只挑样子，不押输赢。喜欢哪块就选哪块，所有选手照一样的规则比赛。”

**本段岗位**：主持藤野宗平；图板/道具协助：南条律。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 工作人员把叶、点、线三种中性纹样牌展开，不印选手姓名。
2. 三牌轮流举起，观众用动作回应；无投票栏或支持率。
3. 玩家选纹样或只看，演示结束后应援牌退到背景层。

| 选择 | 确认反馈 |
|---|---|
| 叶纹 | 叶纹牌已记入今年的页角。 |
| 点纹 | 点纹牌已记入今年的页角。 |
| 线纹 | 线纹牌已记入今年的页角。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“牌子热闹，结果还是由赛台记录来报。现在把目光留给选手吧。”

**预告邮件附文**：今年备了叶、点、线三种应援牌纹样，可自由挑选留念，不影响任何选手属性。

### 56人年度主题对白

B/C句均用于已公布主题、核心开始前；不要求恋爱，不消耗每日普通交谈次数。

| 人物 | B套 | C套 |
|---|---|---|
| 朝仓正臣 | 起步、转向、停顿，观察册分得很明白。我想先看停顿，不能把没动都写成没准备好。 | 应援牌不押哪一位选手，这我明白。我要线纹，端正一点，举起来也不乱。 |
| 朝仓直央 | 我想看转向。直走时谁都好猜，换个方向才容易让旁观的人露出自己的预设。 | 我想选圆点。若你据此猜我支持谁，那可白猜了，牌子上没有那个答案。 |
| 朝仓千夏 | 我准备看停顿。要是我也跟着突然停住，你可别以为我忘词，这回先练忍笑。 | 我选圆点！点多一点，看起来就像一群小观众。对，这些观众不替谁算票。 |
| 久世守一 | 我想看停下来的那一段。热闹场里肯给停顿留一页，不错，老眼睛也能看个仔细。 | 叶纹吧，老头子也有挑花样的兴致。别问它能保谁赢，我连自己的棋都不敢保。 |
| 久世小澄 | 我看转向。把过程看清楚再记，别只画最后朝哪边；那样容易漏掉有趣的地方。 | 叶纹适合我。只是喜欢这个样子，不必追问它代表谁，更不用替我另画一层意思。 |
| 藤野宗平 | 动作观察册也准备好了！我想收下起步那页，给一场比赛留个开始，挺有精神。 | 三种纹样都能应援。我想选线纹，标题已经够醒目，手里的牌就别再挤大字了。 |
| 藤野春枝 | 我想挑转向那段。看惯了大家只催快一点，细看怎么换方向反倒新鲜。 | 圆点看着活泼，我就选它。宗平若喜欢线纹，正好，我们不用一人替两人决定。 |
| 松原恒介 | 观察册只选一个动作，我想选停顿。这可不是嫌另外两页费纸，是我真想看清楚。 | 我选线纹，清楚耐看。牌子不带胜率就更好，免得有人把好看也拿来算回报。 |
| 松原纪子 | 起步那一下我想认真看。平时总被喊去看这看那，这次先让我自己挑一段。 | 叶纹吧，看着清爽。这回我只负责自己的牌，家里谁要换花样，谁自己去选。 |
| 松原晴人 | 我想选起步，看着就让人想喊一声好。先看演示，正式签表怎么排再按安排来。 | 线纹容易看清，我想选这个。别把我的牌当招揽，今天举牌不替任何人保证胜负。 |
| 松原莉央 | 我看转向。起步快不快一眼能注意到，方向怎么换更值得占观察册的一格。 | 我挑线纹，干净。你喜欢圆点就选圆点，没必要为了显得有主见硬挑和我相反的。 |
| 松原叶太 | 我要看起步，给那页起个很响亮的名字！名字归名字，动作我得照看到的画。 | 我想选圆点，叫它满天小眼睛！不是侦察队的暗号，谁都能选，我只是给自己的起名字。 |
| 花井庄吾 | 我想看看停顿。下锅也不是一味催快，当然，虫的事我不拿灶台经验硬套。 | 我选圆点，看着像摆好的一盘小团子。你笑吧，我举应援牌也没耽误肚子想事。 |
| 花井佳乃 | 我想看转向，看看自己的眼睛能不能跟上。先别问我押谁，我连演示都还没看呢。 | 圆点吧，热热闹闹的。花样不算票，那我可以一会儿替这边喊，一会儿替那边叫好。 |
| 花井结衣 | 停顿也算一段，我挺想看。像菜名写完还没出锅的那会儿，大家反而最留意动静。 | 叶纹我喜欢，像给小菜找了张垫纸。放心，我不会拿应援牌垫真的食物。 |
| 花井悠 | 我想画转向前后的样子。只画一个姿势，别人未必看得出它是在转弯。 | 我喜欢叶纹，画起来可以换好多笔势。真要选牌的时候，我先看看线条清不清楚。 |
| 水泽修吾 | 我想留停顿那页，看看自己能不能只观察，不急着替每个动作找原因。 | 线纹看得清，我选它。举着牌也能闲聊，今天不必见我就先报告身体状况。 |
| 水泽奈绪 | 我想看起步接到转向的节奏。观察册只留一段的话，我可能选起步，像乐曲的第一拍。 | 我想选圆点，像一串等着敲出来的拍子。应援时可别真按我的节奏走，我还会数乱呢。 |
| 水泽透 | 我看停顿。演示没说原因，就别凭一幅画认定它犹豫；先记录看得见的东西。 | 线纹足够了。牌子是给人看着高兴的，谁拿它解释虫的胜率，我就不陪他算。 |
| 柏木信彦 | 我准备看转向，再留下一段记录。观察册没有标准选项，选停顿也一样完整。 | 三种纹样没分难易，我想选叶纹。若孩子问怎么选，我这次先听听他们喜欢什么。 |
| 柏木美纪 | 我想看停顿，故事里留白也会让人等下一句。不过这是观察册，情节留给我自己编。 | 圆点能想成掌声的小泡泡。我打算选它，拿来应援，不把想象说成虫子听得懂的暗号。 |
| 柏木纱穗 | 我要看转向的过程。只给起点终点不够看，希望演示肯把中间那一下留清楚。 | 线纹清楚，我选线纹。谁爱圆点就选圆点，别最后又叫我把所有人的牌排成一套。 |
| 柏木铃 | 我想看停顿，画里也会有不动的时候。我想把它留在观察册，不急着画下一格。 | 我要圆点。一点一点分开，像很小的掌声；我说的是画的样子，不是真的会响。 |
| 黑川源藏 | 我看起步，先看它怎么站稳再动。手艺上的道理未必套得上虫，眼睛总能先看。 | 叶纹层次多，我倒想选它。做牌的细节归细节，场上的输赢还得按比赛来。 |
| 黑川铃音 | 转向时轮廓会换，我想选这一段。小地方的变化，有时比整幅姿态更耐看。 | 我偏爱线纹，留一点空处才显得清楚。应援不一定要把每块地方都填满。 |
| 片桐岳 | 起步那段我得看看！先观察再上场，不能只凭自己觉得气势足，就说什么都懂了。 | 我选叶纹，举起来要有精神！牌子不替我赢，场上的事还得照规则认真来。 |
| 森田哲夫 | 我想看停顿，动和停总有前后。记得清楚比把一页画得花哨更合我的意思。 | 线纹省心，我就选它。做得太花也不妨碍别人喜欢，只是我看着这一种最顺眼。 |
| 森田文枝 | 我看转向，身子一转，原来那点色块就会换地方。光听名字，我已经想看了。 | 圆点我最想选。应援牌没规定一定庄重吧？那就让我拿点活泼的。 |
| 森田真帆 | 我要看转向，尤其想看动作怎样连起来。先观察，不把一段演示当万能训练法。 | 叶纹吧，形状舒展。我只是挑花样，你不用猜我是不是偷偷给某位选手做标记。 |
| 滨野庄吉 | 我想看起步。要讲这场比赛，总得先看清是怎样动的，不能一张嘴就说快得看不见。 | 我拿线纹，像水面那几道线。只说像，别让小凪以为我又把岸上的事讲成海上故事。 |
| 滨野凑 | 我想看停顿那页。大家都盯着快的地方，静一下也值得看，我正好不想赶眼睛。 | 我想拿圆点，远看也容易认。手累了就放一会儿，支持谁不靠一直把胳膊举着。 |
| 滨野小凪 | 我会选转向。外公要讲比赛，我就能问他看见的是往哪边转，不能光说厉害。 | 圆点牌我喜欢，数得清。点数可不是比分，我会把这两件事分开讲。 |
| 早濑诚一 | 转向那段我最想看。路线有变化时，先看清眼前怎么走，不能只凭原先想的方向。 | 我挑叶纹。站在观赏范围里举就行，花样选好了，也别举得挡住旁人的视线。 |
| 早濑梓 | 我想看转向，换个角度颜色也许就不一样。得亲眼看演示，先不替它定结论。 | 我选叶纹，不一定非得像哪片真叶子。光是图案也可以喜欢，不用拿去鉴定。 |
| 早濑树 | 我会留起步那段。我想自己看，不用有人在旁边每动一下就问我明白没有。 | 线纹挺好。我会自己选，牌子没绑选手，也不代表我在替自己的比赛拉票。 |
| 田所仁 | 起步那段我准备好好看，开头有精神总让人期待。不过这点演示可判不了最后谁赢。 | 我想挑叶纹，看着有劲。你若也选叶纹，算咱俩眼光相近，不算提前站在我这边。 |
| 田所澄江 | 我选停顿。大家都想看冲得快不快，我偏想看看它歇在那儿是什么样。 | 圆点牌我喜欢，热闹。田里的事按季节忙，今天举哪张牌我就按心情来。 |
| 田所日和 | 我要看转向，起步之外也得看仔细。别把观察册算成比赛，我想赢也分得清这是两回事。 | 我选线纹，看着利索。你也可以选，牌子没写我的名字，免得别人把同花样当拉队伍。 |
| 织部沙耶 | 我想看停顿，姿态停住才容易看清边缘。要留一页，我愿意留这份安静。 | 我会挑圆点，疏密合适就漂亮。你不用先问我哪种好，我倒想看看你的眼光。 |
| 织部杏 | 我选起步。演示只让人看动作，不必猜它预示什么，今年的小册子这样就挺好。 | 我想拿叶纹。清清楚楚一张应援牌，不用写愿望，也不用我替谁解读。 |
| 橘悠真 | 我准备观察转向！路线改变的一瞬间很有意思，不过今天只记演示，不编成秘密招式。 | 叶纹应援牌，就当我今天的观众徽记。没有专属阵营，谁有精彩表现都能喊好。 |
| 榊怜司 | 我想看停顿。不然观察册只剩一串冲来冲去，翻起来和我看不懂的热闹没区别。 | 我选圆点，够好认。举牌不强制喊口号吧？那我可以很认真地安静支持。 |
| 片山辰夫 | 起步就是出场！我想看这一段的劲头，当然，我的舞台经验不替参赛虫判断胜负。 | 我选线纹，举起来像一道开场的笔画。应援可以有气势，主角还是场上的选手。 |
| 片山文 | 我看转向。参赛归参赛，多看一段动作也不吃亏，但别把这册子说成必胜秘诀。 | 圆点吧，看着痛快。应援牌又不是选票，我拿哪张，你都不用算我站了谁的队。 |
| 佐伯史郎 | 我想观察停顿。记录能见到的姿态，与推断它为何停下，是两回事，我得分两栏记。 | 叶纹的细节让我想多看两眼。今天只选喜欢的形状，不用把整段说明都写上去。 |
| 南条律 | 我准备选转向，先记开始和结束的方向。中间没看清的，留空，不能补成想当然。 | 我选线纹，记在册子里也好辨认。我知道它不影响签表，只是想让纪念页整齐一点。 |
| 浦田岩男 | 我想看起步那段。平时修东西先看怎么受力，今天看看虫，未必能套用，先别瞎讲。 | 线纹我看着顺眼。举牌这事我也先问旁边有没有挡着，不然热心倒叫人看不见。 |
| 浦田实 | 我选停顿，虫停下来是什么模样也挺有意思。别一听我喜欢种苗，就只给我看叶子。 | 我想挑叶纹，这次真是自己喜欢。应援牌的样子和场上输赢分开，我就能轻松点选。 |
| 高桥由纪 | 我想选转向。三段都有清楚标识，记录时就不容易把自己的判断混进动作名称。 | 我想拿圆点。牌子不按选手分配，我也不用忙着替大家凑成看上去一样多。 |
| 高桥修 | 停顿那页我想留。看比赛也有慢一点的东西，正好，不必从头到尾都跟着提气。 | 我选线纹，挑得快就能多坐一会儿。只是我的选择快，没说别人该跟着省这点工。 |
| 三枝登志 | 我想看转向。小东西动得快，眼睛慢一点就看漏，有演示倒能补上这份热闹。 | 叶纹我喜欢，看着熟悉。可别问我是哪种能入药的叶子，一张花纹不管这个。 |
| 三枝航 | 我想记起步，试试看自己能注意到多少。姑妈若想看别段，就各看各的再聊。 | 线纹是我自己想选的。姑妈有她喜欢的花样，不用我先帮她挑完才轮到自己。 |
| 野村圭介 | 我会看转向。换方向以前那一下准备挺有看头，不光看它最终朝哪边走。 | 叶纹挺好，我想拿它。今天这张牌不报方向、不催出发，我也能松快地举一次。 |
| 野村美穗 | 停顿那页我有点兴趣。能选自己想看的部分，就不必硬装作对整场每个动作都很熟。 | 我选圆点，单纯觉得好看。有人问我更熟悉哪里的图样，我也可以只聊今天这一张。 |
| 野村桃 | 我要看起步，看看小脚是怎么先动的。隔着观赏位置也能看，不用伸手碰它。 | 我要圆点，像好多小圆眼睛。我可以给比赛喊加油，牌子不必写一只虫的名字吧。 |
| 久野朔 | 我选转向，想记下改变方向的过程。一页不够全记也无妨，先把看到的这段写准。 | 线纹最合我的意思，简单又清楚。纪念图案不需要像地图，每条线都指向一个地方。 |


## 个人剧情挂接

每条只在原事件真实完成、当前关系合格且玩家主动选择回顾时调用；细节条件见10号文件与JSON。

| 人物 | 原事件ID | 事件 | 当前关系要求 | 对白 |
|---|---|---|---|---|
| 朝仓直央 | npc.asakura_nao.heart_06 | 这盘只请了你 | 不限当前关系 | 比赛让人想看胜负，我却想起那盘故意留了空当的棋。我那时想把与你相处的时间拉长，算来算去，动机倒很简单。 |
| 松原叶太 | npc.matsubara_yota.heart_02 | 装不进盒子的战利品 | 不限当前关系 | 我看到斗虫的牌子，就想起那回把影子说得老大。你一问用什么装，我就说不下去了。影子可以大，观察记录得写我真看见的！ |
| 松原叶太 | npc.matsubara_yota.heart_06 | 大家都没看见 | 不限当前关系 | 看动作的活动让我想到那次小发现。大家没看懂，我差点把事情说大，幸好小树和你肯等我讲完。小事情讲全，也够有意思！ |
| 松原叶太 | npc.matsubara_yota.heart_08 | 给没赢的人画一张 | 不限当前关系 | 说比赛记录，我还记得自己输掉游戏那张纸。本来想藏，后来给别的没赢的人也画卡；他们做过的好玩事，可不只一个名次。 |
| 花井佳乃 | npc.hanai_kano.heart_02 | 老板娘也不让牌 | 不限当前关系 | 比赛规则可得讲清，不然就像我那回打牌，急着赢，把新手都讲晕了。文叫我重开，我重开了；规则说全，可没答应连赢也送人。 |
| 花井佳乃 | npc.hanai_kano.heart_08 | 输一局也要认真 | 不限当前关系 | 看谁认真准备，我就记起那回被孩子拆穿让牌。重新讲明规则后好好玩，夸哪一步也有凭据；故意输得漂亮，人家才不领情。 |
| 柏木纱穗 | npc.kashiwagi_saho.heart_14 | 不是我选的那一队 | 当前与该NPC交往或已婚 | 那场游戏分在不同队，我还是保留了原局。想和你多待一会儿是真的，也可以等大家各自玩完后，直接问你。 |
| 早濑诚一 | npc.hayase_seiichi.heart_10 | 理由要讲，语气也要讲 | 不限当前关系 | 那次讲准备事项，我已经说清哪一条只是个人习惯。今天比赛有比赛的规矩，但有人问为什么，不能因为我讲过就不许再问。 |
| 早濑梓 | npc.hayase_azusa.heart_06 | 孩子没选的那件事 | 不限当前关系 | 树没选我熟悉的兴趣，可他讲自己喜欢的东西时也有那么多话。今天看大家各有想看的，我也想先听听，而不是把人拉到我这边。 |
| 早濑树 | npc.hayase_itsuki.heart_06 | 不是替我答应 | 不限当前关系 | 我和父亲商量帮忙的那回，把愿意做哪一部分讲清楚了，语气也得自己负责。今天想看什么、想不想上场，我也想自己说明白。 |
| 早濑树 | npc.hayase_itsuki.heart_08 | 懂得多的人也会错 | 不限当前关系 | 那次观察讲错了，小澄说她也常去查，我就把记录改明白。今天聊虫，我可不想为了显得懂，把不准的地方说得特别响。 |
| 早濑树 | npc.hayase_itsuki.heart_10 | 给伙伴留的位置 | 不限当前关系 | 我组织那个观察小游戏时，认真说明，也让伙伴自己玩。今天说起看虫，我挺想听大家各自注意了什么，不只报我懂的那一份。 |
| 田所日和 | npc.tadokoro_hiyori.heart_02 | 连小事也要比一下 | 不限当前关系 | 我连整理都自顾自比快慢，你那时根本没在比赛，想起还挺好笑。今天想赢也得先看谁上场，不能我一兴奋就全算进来。 |
| 田所日和 | npc.tadokoro_hiyori.heart_04 | 先让他说完 | 不限当前关系 | 叶太垂着头，我就急着替他顶话，后来才知道是他吹牛露馅。今天谁有委屈我愿意听，但得先让本人把经过说完。 |
| 田所日和 | npc.tadokoro_hiyori.heart_06 | 多带的两份点心 | 不限当前关系 | 我带着那段斗虫观察去找你，讲到一半自己都记不准，点心倒是按你喜欢的带齐了。今天聊虫，我还是想认真听你怎么想。 |
| 田所日和 | npc.tadokoro_hiyori.heart_08 | 这次我也烦 | 不限当前关系 | 连续不顺那回，我嘴上还想比，心里已经烦得不想看。后来和你单纯观察了一阵，倒挺好；想赢归想赢，也可以先歇一段。 |
| 田所日和 | npc.tadokoro_hiyori.heart_10 | 帮忙不包办 | 不限当前关系 | 那次小演示我又抢了叶太的话，他想自己解释，我就得把话还回去。今天讨论起来我还会兴奋，可不能一高兴就替所有人说完。 |
| 田所日和 | npc.tadokoro_hiyori.heart_14 | 没有奖杯的小庆祝 | 当前与该NPC交往或已婚 | 没赢那次演示，我也约你吃点心庆祝，因为有一步真做得比以前好。今天的胜负我仍然在意，不过进步可不能等奖杯替我认。 |
| 田所日和 | npc.tadokoro_hiyori.heart_20 | 今天只当观众 | 该NPC为当前配偶 | 我们看孩子那段展示，他们的笨办法里还真有我没注意到的地方。今天聊起看比赛，我想把眼睛用足了，再问人家愿不愿听点评。 |
| 片山文 | npc.katayama_fumi.heart_02 | 别演输得很自然 | 不限当前关系 | 看比赛就看真结果。佳乃那次想把牌让给我，我当场叫重来，后来正常输了也还能再约；哄出来的赢，有什么好复盘的？ |
| 片山文 | npc.katayama_fumi.heart_04 | 规则错了也要讲清 | 不限当前关系 | 斗虫细则我也说错过，日和指出来时还争了两句。核对清楚就改口，有什么可遮的？可她另一个嘴快的说法，我也没打算放过去。 |
| 片山文 | npc.katayama_fumi.heart_08 | 改一条能一起玩的规则 | 不限当前关系 | 看规则时，我会想到和叶太那局。原办法让新手摸不着头脑，我们先说清改哪条，再认真玩；要调整就摆明，别偷着让。 |
| 片山文 | npc.katayama_fumi.heart_10 | 赢了也不放人走 | 不限当前关系 | 看人较量，我又想起那局打得来回有劲的牌。别人要走，我再想加一轮也只能约下次；后来和你复盘那步漂亮的，倒还没聊够。 |
| 佐伯史郎 | npc.saeki_shiro.heart_02 | 标签写得比观察快 | 不限当前关系 | 赛场上的动作值得看，标题先别替它赢一回。我那份记录就是你问实际见到什么，才把名字缩回去；兴奋可以留，结论得跟得上。 |
| 南条律 | npc.nanjo_ritsu.heart_08 | 没有完整答案的一次决定 | 不限当前关系 | 看人作决定，我会想起那次工作分配。我拖着想把每种情况都想全，后来还是自己选了一部分，并告诉前辈哪里不确定，没等到万能答案。 |
| 南条律 | npc.nanjo_ritsu.heart_10 | 先把想说的说出来 | 不限当前关系 | 观察也有很普通的结果。你参加我那次小尝试时，没有什么惊人发现，我还是高兴咱们真一起做过；今天也不必每段交流都有个漂亮结论。 |
| 南条律 | npc.nanjo_ritsu.heart_20 | 这一页先听你写 | 该NPC为当前配偶 | 看动作时，各人注意的可能不一样。整理那次短记，你补了另一件小事，我差点又先解释；让你说完再区分确认和猜测，记下来的反倒更有趣。 |
| 野村圭介 | npc.nomura_keisuke.heart_08 | 看不进去的比赛 | 不限当前关系 | 比赛平时是我爱听的，也有那回听不进去的时候。你和美穗陪我把广播放轻，聊工作里那点没缓过来的事；不用立刻精神起来，我挺感激。 |
| 野村桃 | npc.nomura_momo.heart_04 | 不是每次招手都过来 | 不限当前关系 | 看小虫时我会想起那回等小动物。我怕招手吓着它，就和真帆说离远一点，你也陪着等；它不一定要靠近，才算我们在看它。 |

# 泉水花火祭

`festival.spring_water_fireworks`｜设计提案 V1.1，尚未接入引擎。

清源神社夜祭与同一场烟花。摊位、短小心愿和同行观看构成慢节奏夜晚；惊蛰宫修复后只增加观赏区域。

## 1. 基本排期与全员出席

候选日期：summer / 16；候选开放 17:00，报名截止 20:00，散场 22:00。日期时间均可改。主持：朝仓正臣（`npc.asakura_masaomi`）。

**56人全部到场，参加核心活动的只是子集。** 普通日程在节日开放期间由出席配置覆盖；恋爱、好感和职业不影响到场。未参与核心活动的NPC在观众区、休息区或自由交流区，不能只在名单中出现而实际缺席。

## 2. 可执行流程

| 步骤 | 玩家／NPC行为 | 完成与推进 |
|---|---|---|
| 入场 | 读取节目牌和观赏时刻；夜祭摊位可看可聊，无强制购物。 | explicit_player_continue_or_subsystem_completion |
| 花笺 | 选花纹并写一条预置心愿或留白；仅活动记录，不消耗真实物品。 | explicit_player_continue_or_subsystem_completion |
| 邀请 | 在现场邀请一位可用成年NPC同行，或独自看；共同看不自动建立恋爱。 | explicit_player_continue_or_subsystem_completion |
| 选位 | 主观赏区始终可用；完全修复时增加惊蛰宫观赏区，经侧院通路往返。 | explicit_player_continue_or_subsystem_completion |
| 花火 | 三段同一烟花序列，片段间可换位；镜头切换不重播已经结束的天空事件。 | explicit_player_continue_or_subsystem_completion |
| 散场 | 共同看完或选择简略观看都登记参与；结束同行，恢复原日程。 | explicit_player_continue_or_subsystem_completion |

## 3. 玩法、判定与操作

1. 花笺3种花纹、4类愿望（平安/丰收/相处/留白）自由组合，无正确答案和赐福加成。
2. 花火20:00启动；在场选择“等到花火”只推进到当日该时刻，先确认时间变化。晚到从当前片段看起，可看图文回顾。
3. 同一实例保存全局show_index和show_offset，两观赏区只是不同镜头。不能通过切图刷完成或同行奖励。
4. 邀请可在节目开始前取消并更换一次；锁定开始后不同时邀请第二人。必要工作人员忙碌时礼貌拒绝并给独看选项。
5. 观看时玩家可退镜头，互动菜单与失焦暂停演出；跳过片段推进对应逻辑节点，不触发额外亲密动作。

所有数值为本轮可测试提案；缺适配时不能把说明文字当成已有功能。操作以移动、互动、确认、取消为抽象动作，键位交给现有输入系统。

## 4. 观赏演出

| 片段 | 建议秒数 | 动作与镜头内容 |
|---|---|---|
| 水纹花火 | 35 | 低亮度水纹形烟花和倒影，标题只是艺术图案，不陈述泉眼来历。 |
| 散花与停顿 | 45 | 花束展开，留十秒安静画面给同行短句。 |
| 满天纸色 | 40 | 连续色点合拢谢幕，开启静光模式时用渐变替代闪烁。 |

演出可逐段跳过；所有镜头、动画、音频资源未绑定，实际画面仍待制作。正式事件内允许必要文字对白，普通村民间闲聊只用动作与表情。

## 5. 重点角色与关系

| NPC | 本场职责 |
|---|---|
| 朝仓直央 | 观赏区引导，值班后可同行 |
| 织部杏 | 花笺与摊位 |
| 高桥由纪 | 入场与时间提示 |
| 织部沙耶 | 花色观众 |
| 早濑梓 | 观众 |
| 黑川铃音 | 观众 |
| 朝仓正臣 | 主持人 |

其余角色全员在场，详见本章末56人出席表。儿童／青少年不进入恋爱或单独约会候选。已婚对象只对当前配偶说婚后句；不是按高心数判断。五组既定暧昧遵循原资料，进入玩家确认关系后转友情，不新增嫉妒系统。

## 6. 全部本场已写对白

| 稳定文本ID | 说话者 | 触发 | 硬条件 | 文本 |
|---|---|---|---|---|
| festival.spring_water_fireworks.text.001 | 朝仓正臣 | welcome | {} | 今夜先逛一逛。花火的时刻写在牌上，不必一直站着等。 |
| festival.spring_water_fireworks.text.002 | 朝仓正臣 | rules | {} | 花笺可以不写，同行也不必勉强。想怎样看，由你自己选。 |
| festival.spring_water_fireworks.text.003 | 朝仓正臣 | start | {} | 花火开始了。请看同一片天空。 |
| festival.spring_water_fireworks.text.004 | 朝仓正臣 | result | {} | 愿签记下了。刚才最喜欢哪一段，可以留到散场再说。 |
| festival.spring_water_fireworks.text.005 | 朝仓正臣 | close | {} | 今夜到这里。回去的路也请慢慢走。 |
| festival.spring_water_fireworks.text.006 | 朝仓正臣 | decline | {} | 不参加也没关系，随意看看。 |
| festival.spring_water_fireworks.text.007 | 朝仓正臣 | late | {} | 正式报名已经结束了。你还可以留下看后面的活动。 |
| festival.spring_water_fireworks.text.008 | 朝仓正臣 | repeat_year | {} | 今年也来了。规则在这里，先看一看再决定。 |
| festival.spring_water_fireworks.text.009 | 系统 | leave_confirm | {} | 要结束这次节日活动吗？未完成的正式项目将按退出处理；已取得的结果和待领物会保留。 |
| festival.spring_water_fireworks.text.010 | 系统 | skip_show_confirm | {} | 跳过这一段演出？不会替你选择亲密回应，也不会自动赢得比赛。 |
| festival.spring_water_fireworks.text.012 | 朝仓直央 | pre | {} | 两边都看得到。你若问我选哪边，我想先听你的。 |
| festival.spring_water_fireworks.text.013 | 朝仓直央 | post | {} | 同一朵烟花，站的位置不同，倒真会记住不同的颜色。 |
| festival.spring_water_fireworks.text.014 | 织部杏 | pre | {} | 花笺可以留白。不用为了交给我，临时想一个大愿望。 |
| festival.spring_water_fireworks.text.015 | 织部杏 | post | {} | 今晚的工作到这里。接下来我也想当一会儿观众。 |
| festival.spring_water_fireworks.text.016 | 高桥由纪 | pre | {} | 花火只放一场。换地方看不用重新登记。 |
| festival.spring_water_fireworks.text.017 | 高桥由纪 | post | {} | 散场出口看这块牌。名单收好了，终于不用一边走一边数人。 |
| festival.spring_water_fireworks.text.018 | 织部沙耶 | pre | {} | 我喜欢刚亮起来那一下的颜色，不一定是最大的一朵。 |
| festival.spring_water_fireworks.text.019 | 织部沙耶 | post | {} | 刚才的蓝很好。回去能不能染出来，又是另一件事。 |
| festival.spring_water_fireworks.text.020 | 早濑梓 | post | {} | 我漏看了一朵。没关系，刚才那阵风也挺舒服。 |
| festival.spring_water_fireworks.text.021 | 黑川铃音 | pre | {} | 花纹可以再简一点。留些空白，晚上反而看得清。 |
| festival.spring_water_fireworks.text.022 | 黑川铃音 | post | {} | 最喜欢哪一朵？我想听你的，不急着和我选一样的。 |
| festival.spring_water_fireworks.text.023 | 朝仓直央 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.asakura_nao", "required_context_tags": ["companion_present", "not_on_duty"]} | 这里有空位。一起看吗？ |
| festival.spring_water_fireworks.text.024 | 朝仓直央 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.asakura_nao", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.asakura_nao", "marriage_candidate": true, "adult": true} | 我想和你坐近一点。位置由你挑。 |
| festival.spring_water_fireworks.text.025 | 朝仓直央 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.asakura_nao", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.asakura_nao", "adult": true} | 烟花结束再一起回农场。今晚不用另找送你的理由。 |
| festival.spring_water_fireworks.text.026 | 朝仓直央 | decline_contact | {"companion_npc_id": "npc.asakura_nao", "contact_response": "declined"} | 好，那就这样待着。 |
| festival.spring_water_fireworks.text.027 | 黑川铃音 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.kurokawa_suzune", "required_context_tags": ["companion_present", "not_on_duty"]} | 你愿意的话，可以坐这边。 |
| festival.spring_water_fireworks.text.028 | 黑川铃音 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.kurokawa_suzune", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.kurokawa_suzune", "marriage_candidate": true, "adult": true} | 我想牵着你的手看这一段，可以吗？ |
| festival.spring_water_fireworks.text.029 | 黑川铃音 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.kurokawa_suzune", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.kurokawa_suzune", "adult": true} | 回农场以后，我想把今晚的颜色画下来。你想添哪一笔？ |
| festival.spring_water_fireworks.text.030 | 黑川铃音 | decline_contact | {"companion_npc_id": "npc.kurokawa_suzune", "contact_response": "declined"} | 好，那就这样待着。 |

同行分支优先级：当前配偶→真实交往对象→普通／好友。基础同行分支已覆盖全部18名成年可婚者，见第14节；不能拿别人的恋人台词替换。牵手等邀请提供“接受／保持这样”两项；跳过或拒绝均不扣好感，只有接受分支写真实接触标记。

## 7. 奖励与年度重复

首次参与花笺或观看任一片段：花火纪念页；每年保留本年花笺和同行者记录，无额外战斗/经济增益。

本轮默认金币、好感、战斗和生产加成均为0；奖励是纪念收藏提案。收藏登记ID不等于现有物品ID。未映射实体物品时不生成物品。首次与每年奖励账本分开，重复点击不重复发放；未领权益跨年保留。

## 8. 邮件预告

发件人：朝仓正臣；前一游戏日早晨发送，同年只发一次。

> **泉水花火祭预告**
>
> {date_label}傍晚，欢迎到{venue_label}逛夜祭。{show_time}开始同一场花火，可以独自看，也可以当场问一位朋友是否同行。观赏区以当天指引为准。

日期、时间、场地由配置替换，未绑定时不可把占位符直接展示给玩家。修复状态在发送后变化时更新公告，最多追加一次迁场通知。

## 9. 神庙两态与候选地图

| 状态 | 场地规则 |
|---|---|
| ruined | 原候选场地，无惊蛰宫附加活动。 |
| fully_restored | 使用同一年度实例；56人分布在双社公开活动区，无重复分身；未看普通结局不说过去已办复兴祭。 |

部分修复完全走荒废版本，不新增布置、站位或对白中间态。入口实例锁定场地版本。

| 候选功能空间 | 正式地图ID | 坐标 |
|---|---|---|
| 清源神社参道旁公共区 | null | null |
| 清源神社候选观赏区 | null | null |
| 惊蛰宫修复后候选观赏庭院 | null | null |
| 双社侧院连接通路候选映射 | null | null |

候选路线键：`festival.spring_water_fireworks.route.main`；锚点顺序：festival.spring_water_fireworks.anchor.venue_1 → festival.spring_water_fireworks.anchor.stage → festival.spring_water_fireworks.anchor.result → festival.spring_water_fireworks.anchor.exit。只表达功能连接需求，不能当作地图已经完成。所有NPC另有独立候选站位键；空间不足就调整配置和分区，不删减出席者。

## 10. 状态机与存档

本场使用 `common_rules.json` 的完整转移表：`SCHEDULED → OPEN → PREPARED → ACTIVE → RESULT → SOCIAL → CLOSED`；只观赏走 `OPEN → SOCIAL`，整场不来为 `SKIPPED`，不可恢复技术错误为 `CANCELLED`。

本场核心控制器：`shared_timeline_viewing`；步骤指针从 `festival.spring_water_fireworks.step.01` 开始，按上表推进。正式结果只由玩法完成／主动弃权／计时结束回调提交，不能由播放一句对白产生。

保存年度实例、场地快照、56人分工、阶段、正式次数、随机状态、玩法输入、同行与真实接触、展示进度、奖励和退还账本。具体字段与异常恢复见接入指南；保存时机服从主程序，不擅自加即时磁盘存档。

## 11. 本场特殊边界

- 未修复或部分修复：惊蛰宫不设花火观赏区，侧院连通要求不增加解锁。
- 两区路径未配置或不可达：构建校验失败，不能发布双观赏版本；不能偷偷传送缩减设计。
- 大风取消实景：改为室内候选公共区的花火画卷回顾，公告明确取消；仍给参与纪念，不声称真的放过。

另适用总规则中迟到、背包满、存读档、失焦、跨年、关系变化、离场再入及全员到场边界。

## 12. 完整56人出席与对白覆盖

| 稳定NPC ID | 姓名 | 岗位／活动 | 基础节日对白 |
|---|---|---|---|
| npc.asakura_masaomi | 朝仓正臣 | 主持人 | 活动前、活动后均已写 |
| npc.asakura_nao | 朝仓直央 | 观赏区引导，值班后可同行 | 活动前、活动后均已写；同行三关系见第14节 |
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
| npc.hanai_yu | 花井悠 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_shugo | 水泽修吾 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_nao | 水泽奈绪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_toru | 水泽透 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kashiwagi_nobuhiko | 柏木信彦 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kashiwagi_miki | 柏木美纪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kashiwagi_saho | 柏木纱穗 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kashiwagi_suzu | 柏木铃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kurokawa_genzo | 黑川源藏 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kurokawa_suzune | 黑川铃音 | 观众 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.katagiri_gaku | 片桐岳 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.morita_tetsuo | 森田哲夫 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.morita_fumie | 森田文枝 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.morita_maho | 森田真帆 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hamano_shokichi | 滨野庄吉 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hamano_minato | 滨野凑 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hamano_konagi | 滨野小凪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_seiichi | 早濑诚一 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_azusa | 早濑梓 | 观众 | 活动前、活动后均已写 |
| npc.hayase_itsuki | 早濑树 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_jin | 田所仁 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_sumie | 田所澄江 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_hiyori | 田所日和 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_saya | 织部沙耶 | 花色观众 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_anzu | 织部杏 | 花笺与摊位 | 活动前、活动后均已写 |
| npc.tachibana_yuma | 橘悠真 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.sakaki_reiji | 榊怜司 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.katayama_tatsuo | 片山辰夫 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.katayama_fumi | 片山文 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saeki_shiro | 佐伯史郎 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nanjo_ritsu | 南条律 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.urata_iwao | 浦田岩男 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.urata_minoru | 浦田实 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_yuki | 高桥由纪 | 入场与时间提示 | 活动前、活动后均已写 |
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
|入场|browse|entered|none|
|花笺|submit_note|pattern_and_wish_selected|save_note_once|
|邀请|invite|adult_present_free_accepts_or_solo|reserve_one_companion|
|选位|choose_viewpoint|public_anchor_reachable|set_camera_only|
|花火|watch_segment|shared_timeline_segment_ended_or_skipped|advance_global_cursor_once|
|散场|leave|exit_confirmed|release_companion|

候选结果时刻：21:00；候选散场：22:00。预留一小时自由交流，保障玩家能找到未参赛NPC；实际时间仍可配置。

天气备选：风雨不适合花火时改公共候选室内花火画卷，不声称已放烟花；全员仍赴夜祭。

## 14. V1.1新增：全员节日对白与完整同行关系

所有句子按原人物性格逐人编写，不套用同一人的口气。活动后句要求NPC实际经历本场主节目或对应天气替代版本；不要求玩家参赛，不默认玩家获胜。同行句需真实同处、已选择该对象且非值班，普通同行不是告白。

### 朝仓正臣｜`npc.asakura_masaomi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.asakura_masaomi.pre | 愿签和观赏的安排都写在牌上。问我哪种愿望最好，我倒没有替你选的资格。 |
| 活动后 | festival.spring_water_fireworks.text.asakura_masaomi.post | 今晚总算也有自己能安静听一会儿的空当。茶不必喝得很正式，坐得舒服就好。 |

### 朝仓直央｜`npc.asakura_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.asakura_nao.pre | 指引已经放好了。你想走哪边先看看，不用把随便两个字交给我，让我替你安排。 |
| 活动后 | festival.spring_water_fireworks.text.asakura_nao.post | 忙的时候总在看谁还没走对方向，现在终于可以只看看夜祭本身了。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.asakura_nao.friend | 想停在哪边，我们可以慢慢选。我现在有空，不必把同行也排得像一张值班表。 |
| 真实交往同行 | festival.spring_water_fireworks.text.asakura_nao.dating | 今夜我想和你一起看。听起来很直接？这句确实没准备让你再猜。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.asakura_nao.married | 你想静静看，我就不把每个停顿填满。难得在灯下坐着，连不说话也有事情可做。 |

### 朝仓千夏｜`npc.asakura_chinatsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.asakura_chinatsu.pre | 我的花笺先不让你猜。不是藏了什么大秘密，只是猜得太准，我就没法故作神秘了。 |
| 活动后 | festival.spring_water_fireworks.text.asakura_chinatsu.post | 原来热闹散开以后，灯还可以慢慢看。我这次先不急着往安静里塞个笑话。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.asakura_chinatsu.friend | 你挑花纹，我可以陪你看。先声明，我不保证会给出很严肃的意见。 |
| 真实交往同行 | festival.spring_water_fireworks.text.asakura_chinatsu.dating | 今晚不变纸花，也不让你猜心思。我就是想多看你一会儿，可以吧？ |
| 当前配偶同行 | festival.spring_water_fireworks.text.asakura_chinatsu.married | 今晚我还想听你讲喜欢哪种颜色。你认真说，我认真听，先把逗你的机会留一留。 |

### 久世守一｜`npc.kuze_moriichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.kuze_moriichi.pre | 抽签若写着早点休息，我可要问问它能不能替我收东西。笑话归笑话，愿望自己写就好。 |
| 活动后 | festival.spring_water_fireworks.text.kuze_moriichi.post | 热茶喝完，才发现杯子捧得比节目单还久。今夜我记住的，大概还有这一点暖。 |

### 久世小澄｜`npc.kuze_kozumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.kuze_kozumi.pre | 我想看花笺上的小图案，不打算解释哪一个更灵。喜欢哪个就挑，别看着我等答案。 |
| 活动后 | festival.spring_water_fireworks.text.kuze_kozumi.post | 有的愿望写得很短，我挺喜欢。要记住一件事，也不一定得把整张纸填满。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.kuze_kozumi.friend | 愿望自己写，不用给我看。一起逛夜祭，也不等于什么都得互相交代。 |
| 真实交往同行 | festival.spring_water_fireworks.text.kuze_kozumi.dating | 我想和你待在这里，不需要再编一个来帮忙的理由。你也可以只说想陪我。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.kuze_kozumi.married | 今晚不用一边站着一边盘算回去还有什么没收。先把眼前这点好看的看够了。 |

### 藤野宗平｜`npc.fujino_sohei`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.fujino_sohei.pre | 今夜的节目牌我也得看，不能一当村长就假装样样知道。你照着自己的步调逛。 |
| 活动后 | festival.spring_water_fireworks.text.fujino_sohei.post | 大家聚在一起的样子很热闹。至于该怎么写成漂亮标题，今晚先让那支笔歇着。 |

### 藤野春枝｜`npc.fujino_harue`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.fujino_harue.pre | 我想先坐一会儿，看看大家挑花笺。要写什么是各人的事，我只看纸上的颜色。 |
| 活动后 | festival.spring_water_fireworks.text.fujino_harue.post | 灯下看人笑，总觉得比白天慢一些。我今天不急着问他们为什么高兴。 |

### 松原恒介｜`npc.matsubara_kosuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.matsubara_kosuke.pre | 花笺薄归薄，收的时候不能揉成一团。要留作纪念，先把边角护好才合算。 |
| 活动后 | festival.spring_water_fireworks.text.matsubara_kosuke.post | 今晚的颜色好看，不过搬回家一整套灯就不必了。留一张纸，也能记住今天。 |

### 松原纪子｜`npc.matsubara_noriko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.matsubara_noriko.pre | 我已经想好写什么了，但不替家里其他人选。他们的愿望，还是让他们自己写。 |
| 活动后 | festival.spring_water_fireworks.text.matsubara_noriko.post | 逛到最后，我反倒想再看一眼最简单的花纹。第一眼没留意的，有时候更耐看。 |

### 松原晴人｜`npc.matsubara_haruto`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.matsubara_haruto.pre | 今夜招呼人不用说得太满。问一声愿不愿意一起看，剩下的得听人家的回答。 |
| 活动后 | festival.spring_water_fireworks.text.matsubara_haruto.post | 灯下连普通的笑话都像多了点气氛。不过笑话归笑话，别把每句都当情话听。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.matsubara_haruto.friend | 你要是想慢慢挑，我就慢慢等。漂亮的介绍可以先省掉，眼睛比我会说得多。 |
| 真实交往同行 | festival.spring_water_fireworks.text.matsubara_haruto.dating | 我平时夸人很快，今晚反而想把话放慢。想和你一起看，这句不急着带过。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.matsubara_haruto.married | 我想给你讲个普通的小笑话，不必有漂亮结尾。你愿意笑一声，就够我高兴了。 |

### 松原莉央｜`npc.matsubara_rio`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.matsubara_rio.pre | 花笺好看就选，不用非解释它有什么用。别看我，我今天也没给每种花纹算价值。 |
| 活动后 | festival.spring_water_fireworks.text.matsubara_rio.post | 我把最喜欢的颜色记下了。至于回去能不能想起原来的样子，那又是一回事。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.matsubara_rio.friend | 不用问我哪张最值。今晚挑自己喜欢的就行，这可不是采购。 |
| 真实交往同行 | festival.spring_water_fireworks.text.matsubara_rio.dating | 我想留一点时间和你一起逛。不是刚好没安排，是特意想留给你的。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.matsubara_rio.married | 你喜欢的颜色可以和我不同。都看一会儿不就行了，谁规定我们得拿同一张花笺。 |

### 松原叶太｜`npc.matsubara_yota`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.matsubara_yota.pre | 我想给愿望起个名字，可太长了写不下。能不能只写队名？不行，我还没问过队员。 |
| 活动后 | festival.spring_water_fireworks.text.matsubara_yota.post | 我差点把花笺折成了指路旗。后来发现留平一点，画的东西才看得清。 |

### 花井庄吾｜`npc.hanai_shogo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.hanai_shogo.pre | 夜祭的香气一混起来，就知道人都到齐了。我先逛，今天不急着评论谁家的做法。 |
| 活动后 | festival.spring_water_fireworks.text.hanai_shogo.post | 热闹一过，坐着喝点茶正好。今晚先别问我想出什么新菜，我也有只想看看的时候。 |

### 花井佳乃｜`npc.hanai_kano`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.hanai_kano.pre | 有人一起看，有人自己看，都挺自在。我今天不抢着替谁安排一个旁边的座位。 |
| 活动后 | festival.spring_water_fireworks.text.hanai_kano.post | 聊天聊得起劲，茶已经凉了。我刚才还端着空杯子点头，好在没人又往里倒一轮。 |

### 花井结衣｜`npc.hanai_yui`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.hanai_yui.pre | 花笺上的团花挺像点心。你别笑，圆圆的东西摆在一起，我脑子里就是先有味道。 |
| 活动后 | festival.spring_water_fireworks.text.hanai_yui.post | 今晚的颜色让我想起几种新搭配。先记一个，剩下的留着看，不用全端上饭桌。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.hanai_yui.friend | 你挑花纹，我先不把它们全说成点心。真有哪张像，我小声告诉你。 |
| 真实交往同行 | festival.spring_water_fireworks.text.hanai_yui.dating | 能这样和你一起逛，我已经挺高兴了。晚一点想吃什么，我们可以慢慢想。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.hanai_yui.married | 今晚没有要你试味的东西。我就是想和你边看边聊，话题不落在吃的上也行。 |

### 花井悠｜`npc.hanai_yu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.hanai_yu.pre | 我想自己挑花纹，不用姐姐顺手替我拿。挑得慢也没关系，我还在看。 |
| 活动后 | festival.spring_water_fireworks.text.hanai_yu.post | 我选的那张越看越喜欢。不是别人都说好，才轮到我觉得它好看。 |

### 水泽修吾｜`npc.mizusawa_shugo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.mizusawa_shugo.pre | 今晚我也写一句简单的愿望。至于实现要分几步，至少现在可以先不列出来。 |
| 活动后 | festival.spring_water_fireworks.text.mizusawa_shugo.post | 安静坐着也能有许多话题。有人只是说颜色好看，并不等着我给一个更有用的回答。 |

### 水泽奈绪｜`npc.mizusawa_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.mizusawa_nao.pre | 我想把愿望写成一句能读给自己听的话。字写得好不好，今晚就先不跟别人比了。 |
| 活动后 | festival.spring_water_fireworks.text.mizusawa_nao.post | 刚才记住的几种颜色，我怕回去就弄混。弄混也没关系，画出来也许会是另一张喜欢的图。 |

### 水泽透｜`npc.mizusawa_toru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.mizusawa_toru.pre | 灯亮得够看清东西就行，不是越刺眼越有气氛。你觉得晃眼，也不必硬说漂亮。 |
| 活动后 | festival.spring_water_fireworks.text.mizusawa_toru.post | 我喜欢颜色停住的那一小会儿。动得太满，反而看不清到底想让人看什么。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.mizusawa_toru.friend | 你觉得太亮或者太吵，直接说。换个公开的观赏位置，不算错过整个节日。 |
| 真实交往同行 | festival.spring_water_fireworks.text.mizusawa_toru.dating | 灯光把话衬得好听，也不能替人把意思说清。我想陪你，就是这个意思。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.mizusawa_toru.married | 你继续说，我在听。安静一点不代表走神，也不用为了让我接话把每句都变成问题。 |

### 柏木信彦｜`npc.kashiwagi_nobuhiko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.kashiwagi_nobuhiko.pre | 写愿望不必像交作业。我看见空白，也不会先问为什么没写完。 |
| 活动后 | festival.spring_water_fireworks.text.kashiwagi_nobuhiko.post | 今晚没人需要交一份感想。我自己倒有些想说的，等有人愿意听再讲。 |

### 柏木美纪｜`npc.kashiwagi_miki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.kashiwagi_miki.pre | 花笺可以写成一句话，也可以只留个图案。把它变得像故事，是我的爱好，不是大家的规矩。 |
| 活动后 | festival.spring_water_fireworks.text.kashiwagi_miki.post | 夜祭里有许多小片段，真写下来可不能都替人加上结局。有的高兴，到这里就够了。 |

### 柏木纱穗｜`npc.kashiwagi_saho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.kashiwagi_saho.pre | 我喜欢这种要自己挑的花纹。别人推荐可以听，最后那一下还是自己决定比较有意思。 |
| 活动后 | festival.spring_water_fireworks.text.kashiwagi_saho.post | 你留意的是哪一处？我先不说我的，免得你为了接话，顺着我选了同一个。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.kashiwagi_saho.friend | 你想写就写，想留白也可以。我好奇，但不会追着看你纸上的东西。 |
| 真实交往同行 | festival.spring_water_fireworks.text.kashiwagi_saho.dating | 我很在意今晚能和你一起待着。你若想去看看别的，也请直接告诉我，我会听。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.kashiwagi_saho.married | 我想记住的是今晚和你一起的这一段。你不必和我记得一样细，回头我们可以交换着讲。 |

### 柏木铃｜`npc.kashiwagi_suzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.kashiwagi_suzu.pre | 我想留一块没画的地方。这样花旁边还有风可以过去，不是忘了涂颜色。 |
| 活动后 | festival.spring_water_fireworks.text.kashiwagi_suzu.post | 灯的边上有一点晕开的黄。我想把它画软一些，不用每一边都描得很清楚。 |

### 黑川源藏｜`npc.kurokawa_genzo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.kurokawa_genzo.pre | 这种小花纹，看着简单，线条一多就容易挤。留得住空白，也得心里有数。 |
| 活动后 | festival.spring_water_fireworks.text.kurokawa_genzo.post | 今天先把喜欢的记着，不用立刻琢磨能做成什么。手歇着，眼睛倒没少干活。 |

### 黑川铃音｜`npc.kurokawa_suzune`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.kurokawa_suzune.pre | 我在挑细一点的花纹。不是不喜欢热闹，只是小小的线条有时更让我想多看一会儿。 |
| 活动后 | festival.spring_water_fireworks.text.kurokawa_suzune.post | 有一种颜色我想记住，又怕画出来就不同了。不过不同也可以，算是我看到的这一晚。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.kurokawa_suzune.friend | 我想多看看花纹，你若愿意就一起。不想说话也没关系，我看得会慢一些。 |
| 真实交往同行 | festival.spring_water_fireworks.text.kurokawa_suzune.dating | 今晚有你在旁边，我想把几种喜欢的颜色慢慢看清。不是赶着记下来，就是舍不得一下走过。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.kurokawa_suzune.married | 这会儿能不忙着收拾东西，我挺喜欢。和你并排看看灯，待着本身就很舒服。 |

### 片桐岳｜`npc.katagiri_gaku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.katagiri_gaku.pre | 我挑花笺挑得比想的久。平时一眼就说行，今天总想再看看旁边那张。 |
| 活动后 | festival.spring_water_fireworks.text.katagiri_gaku.post | 花笺拿在手里转了好几圈，我还在想该怎么收才不折皱。平时做细活，今天倒被一张纸难住。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.katagiri_gaku.friend | 你想看哪一处就说，我跟着去。要是我走太快，直接叫住我，别勉强跟。 |
| 真实交往同行 | festival.spring_water_fireworks.text.katagiri_gaku.dating | 这种时候该说什么，我想了半天。还是直接说吧，今晚和你一起，我特别高兴。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.katagiri_gaku.married | 我想夸这灯，又想先夸你，话一下挤住了。你别替我接，我慢一点总能说清。 |

### 森田哲夫｜`npc.morita_tetsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.morita_tetsuo.pre | 灯和人之间留一点空，走动就方便。我看这些是习惯，不代表今晚还要拿尺子出来。 |
| 活动后 | festival.spring_water_fireworks.text.morita_tetsuo.post | 有的地方留着没摆东西，看着倒舒服。我今天记住的是这点空，不是一件新家具。 |

### 森田文枝｜`npc.morita_fumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.morita_fumie.pre | 今晚我想挑最亮的颜色。到了节日，喜欢鲜艳还得找个理由，岂不是太累了？ |
| 活动后 | festival.spring_water_fireworks.text.morita_fumie.post | 有些颜色我平时不会放在一起，今晚看着倒顺眼。先承认好看，别急着说不适合我。 |

### 森田真帆｜`npc.morita_maho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.morita_maho.pre | 你要挑花纹，我可以陪着看。不过我手快，你没选好之前，我先忍住不替你拿。 |
| 活动后 | festival.spring_water_fireworks.text.morita_maho.post | 我想再绕一小圈，看看有没有第一遍漏掉的颜色。你不用赶着答应，想歇也可以直说。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.morita_maho.friend | 我们各挑一个想停的地方吧。这样就不用每回都说随便，让另一个人替自己猜。 |
| 真实交往同行 | festival.spring_water_fireworks.text.morita_maho.dating | 今晚我想把步子放慢一点，好好和你一起逛。是我自己想的，不用你来劝。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.morita_maho.married | 我先不伸手改花笺上的折角。你喜欢怎么拿就怎么拿，我现在只想陪你看。 |

### 滨野庄吉｜`npc.hamano_shokichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.hamano_shokichi.pre | 夜祭的故事可多了。我先看今年这一晚，免得一开口又把过去讲得盖过眼前。 |
| 活动后 | festival.spring_water_fireworks.text.hamano_shokichi.post | 今天有几处特别想讲给别人听。我先记住真正看见的，再想怎么讲得好听。 |

### 滨野凑｜`npc.hamano_minato`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.hamano_minato.pre | 今晚灯亮着，人也齐了。我打算找个舒服的地方，先把这点热闹慢慢看进去。 |
| 活动后 | festival.spring_water_fireworks.text.hamano_minato.post | 看得舒服，就觉得时间没白过。今天不想把每一刻记清，留下大概的感觉也不错。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.hamano_minato.friend | 找到舒服的位置就多待一会儿。夜祭不必逛得像点名，样样报到才算来过。 |
| 真实交往同行 | festival.spring_water_fireworks.text.hamano_minato.dating | 我想和你一起把这一晚过慢一点。你有想看的地方，告诉我，我们再慢慢走。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.hamano_minato.married | 你想说话就说，不想说也可以。今天在一起，不用靠一直找话题来证明。 |

### 滨野小凪｜`npc.hamano_konagi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.hamano_konagi.pre | 我想把花笺的样子画进给爸妈的信里。不能只写很好看，他们又没和我站在同一个位置。 |
| 活动后 | festival.spring_water_fireworks.text.hamano_konagi.post | 有几种颜色说不清名字。我先画下来，等写信时再问问别人怎么叫。 |

### 早濑诚一｜`npc.hayase_seiichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.hayase_seiichi.pre | 路线牌看清楚就行，不用一直跟着熟路的人。我今天也先照牌子走，免得凭印象指错。 |
| 活动后 | festival.spring_water_fireworks.text.hayase_seiichi.post | 人多的时候，每个人都想停下看一眼。路留宽一些，比我站着反复催更有用。 |

### 早濑梓｜`npc.hayase_azusa`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.hayase_azusa.pre | 我要挑一个和自己平时不一样的花纹。新鲜不一定要很大，有时候换个颜色就够了。 |
| 活动后 | festival.spring_water_fireworks.text.hayase_azusa.post | 我刚才注意到一处影子，比亮的地方还好看。别人不觉得也行，今晚它先归我喜欢。 |

### 早濑树｜`npc.hayase_itsuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.hayase_itsuki.pre | 我还没想好写什么。先看一会儿也行，不会因为拿了纸，就得马上有个很大的愿望。 |
| 活动后 | festival.spring_water_fireworks.text.hayase_itsuki.post | 我只写了一小句，没加解释。等以后再看，自己大概知道今天为什么想起它。 |

### 田所仁｜`npc.tadokoro_jin`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.tadokoro_jin.pre | 丰收当然想要，可今晚的愿望不必全写庄稼。我还在想，有什么平时总说改天再做。 |
| 活动后 | festival.spring_water_fireworks.text.tadokoro_jin.post | 热闹看够了，人也松下来。明天再盘算地里的事，今晚这点空闲不能又全填上。 |

### 田所澄江｜`npc.tadokoro_sumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.tadokoro_sumie.pre | 我想和仁一起多逛一会儿，就当面说了。不然他又要以为我只是随口开玩笑。 |
| 活动后 | festival.spring_water_fireworks.text.tadokoro_sumie.post | 我今天没有急着走。看过想看的，再慢慢收尾，谁也别替我说是不是嫌热闹。 |

### 田所日和｜`npc.tadokoro_hiyori`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.tadokoro_hiyori.pre | 花笺上不写明年一定要赢了。我想想别的，比赛总归还会认真比，不靠纸上喊口号。 |
| 活动后 | festival.spring_water_fireworks.text.tadokoro_hiyori.post | 今天这样看一晚上也不错。可别马上给我下结论，说我终于不喜欢比赛了。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.tadokoro_hiyori.friend | 一起逛吧。别担心，我没打算比谁写愿望写得快，这种也没什么好赢的。 |
| 真实交往同行 | festival.spring_water_fireworks.text.tadokoro_hiyori.dating | 今夜我想和你待着，不是约你来比一场。这个理由够直接了吧？ |
| 当前配偶同行 | festival.spring_water_fireworks.text.tadokoro_hiyori.married | 你要是累了就说，没累我们再逛一会儿。我今天愿意听你的步调，不抢着当领队。 |

### 织部沙耶｜`npc.oribe_saya`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.oribe_saya.pre | 我想先看颜色最淡的那一组。喜欢浓烈，也不妨碍偶尔想看一点轻的。 |
| 活动后 | festival.spring_water_fireworks.text.oribe_saya.post | 今夜让我想记住的颜色不多，几种就够。我不想把喜欢的东西又做成一张工作清单。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.oribe_saya.friend | 我很乐意听你挑颜色的理由。只说喜欢也行，审美不用先交一篇说明。 |
| 真实交往同行 | festival.spring_water_fireworks.text.oribe_saya.dating | 灯光好看，和你一起看的心情也好。我想把两件喜欢的事都说清楚。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.oribe_saya.married | 现在没有样品要你评价。你喜欢的那一处指给我看，我们可以只当两位闲着看景的人。 |

### 织部杏｜`npc.oribe_anzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.oribe_anzu.pre | 花笺没有藏着哪种更灵的规矩。你问好不好看，我可以认真跟你聊这个。 |
| 活动后 | festival.spring_water_fireworks.text.oribe_anzu.post | 忙完自己再挑一张，居然也要犹豫半天。替别人指位置容易，选自己的就不同了。 |

### 橘悠真｜`npc.tachibana_yuma`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.tachibana_yuma.pre | 夜祭探访开始！今晚的任务只有逛到自己想逛的地方，不用替空白花笺编一个失传秘密。 |
| 活动后 | festival.spring_water_fireworks.text.tachibana_yuma.post | 我想把今天写得热闹一点，但不需要加什么神迹。大家在这里，本来就够热闹了。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.tachibana_yuma.friend | 今晚可以一起慢慢逛。我负责把夸张的开场说短点，给你留出挑路线的时间。 |
| 真实交往同行 | festival.spring_water_fireworks.text.tachibana_yuma.dating | 有件普通得不能再普通的心愿：想和你多待一会儿。不用加冒险称号，也很认真。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.tachibana_yuma.married | 灯下这点热闹不用编成传奇。和你一起过的普通一晚，我也想好好记住。 |

### 榊怜司｜`npc.sakaki_reiji`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.sakaki_reiji.pre | 今晚能坐着看，我就不来回折腾了。谁说参加夜祭一定得把每个摊位都走一遍。 |
| 活动后 | festival.spring_water_fireworks.text.sakaki_reiji.post | 今晚没白来。不过你要把这句话理解成我以后每晚都爱出门，那就想多了。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.sakaki_reiji.friend | 你想坐就一起坐，想逛也可以先说。别为了配合我，把想看的东西全省了。 |
| 真实交往同行 | festival.spring_water_fireworks.text.sakaki_reiji.dating | 你陪着，我就不用装得很热衷所有节目。喜欢这儿，也喜欢你在这儿。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.sakaki_reiji.married | 这么坐着挺好。你要觉得无聊也能直说，我们是一起过日子，又不是一起完成观赏指标。 |

### 片山辰夫｜`npc.katayama_tatsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.katayama_tatsuo.pre | 今晚让我当观众？也好，我的掌声同样有开头、有停顿，还有很有分量的收尾！ |
| 活动后 | festival.spring_water_fireworks.text.katayama_tatsuo.post | 我刚才差点替节目接一句旁白。忍住了，倒听见旁边有人轻轻笑，挺好。 |

### 片山文｜`npc.katayama_fumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.katayama_fumi.pre | 挑花纹不比输赢，我就挑自己喜欢的。可要是有人偏要说选得对不对，我也想问问规矩在哪儿。 |
| 活动后 | festival.spring_water_fireworks.text.katayama_fumi.post | 今天不争第一也挺痛快。明天再玩游戏，我可还是要认真赢的，别拿今晚的话来劝我。 |

### 佐伯史郎｜`npc.saeki_shiro`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.saeki_shiro.pre | 灯下看颜色，和白天往往不一样。我今天带眼睛来就够了，没必要把每张花笺都写上注释。 |
| 活动后 | festival.spring_water_fireworks.text.saeki_shiro.post | 我记下的只是今晚的观察。至于古老传说，不能因为夜色好看，就让它突然变成证据。 |

### 南条律｜`npc.nanjo_ritsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.nanjo_ritsu.pre | 愿望可以只写一句，这个限制倒挺难。我想先把想补充的三条放在心里，不全挤到纸上。 |
| 活动后 | festival.spring_water_fireworks.text.nanjo_ritsu.post | 我留下的那句话比想的短。原来不把每个条件写全，也能知道自己想说什么。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.nanjo_ritsu.friend | 花笺的花纹我还能看出几种安排，愿望就得各人自己选。我不把它写成一组条件。 |
| 真实交往同行 | festival.spring_water_fireworks.text.nanjo_ritsu.dating | 我想记住今晚，但不是为了整理材料。是因为和你在一起，这个理由很清楚。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.nanjo_ritsu.married | 我先不拿笔了。你说今晚的感想，我想完整听一遍，不在每个词后面加注释。 |

### 浦田岩男｜`npc.urata_iwao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.urata_iwao.pre | 灯边有些装饰轻轻碰着会响。我先听一听，不是每一种响声都需要人去修。 |
| 活动后 | festival.spring_water_fireworks.text.urata_iwao.post | 收东西前先问负责人还要不要留。我今天看得高兴，也不想手一快把别人的景收早了。 |

### 浦田实｜`npc.urata_minoru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.urata_minoru.pre | 今晚站在平地上看热闹，我挺自在。也没谁规定海边人一到节日就非得上船。 |
| 活动后 | festival.spring_water_fireworks.text.urata_minoru.post | 我想留下的是灯边那一小块暖色。要是能画在花笺上，大概比我讲半天更明白。 |

### 高桥由纪｜`npc.takahashi_yuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.takahashi_yuki.pre | 开放时间和观赏安排都在这张牌上。有看不懂的就问，不必怕给我添一件小事。 |
| 活动后 | festival.spring_water_fireworks.text.takahashi_yuki.post | 名单可以先放下了。今晚我也想挑一张花笺，不用写得像一份待办事项。 |

### 高桥修｜`npc.takahashi_osamu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.takahashi_osamu.pre | 花笺要留白也行，这安排我喜欢。不过真有想写的，可别为了省力连那一句都省掉。 |
| 活动后 | festival.spring_water_fireworks.text.takahashi_osamu.post | 我今晚坐的时间不短，看见的也不少。省力和敷衍不是一回事，这点得替我分清。 |

### 三枝登志｜`npc.saegusa_toshi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.saegusa_toshi.pre | 我想看看灯，也想找地方坐会儿，两件事不冲突。等我想走了，会自己告诉同行的人。 |
| 活动后 | festival.spring_water_fireworks.text.saegusa_toshi.post | 今天看够了，我就歇一会儿。还想多看的时候，也不会只因为有人催就急着走。 |

### 三枝航｜`npc.saegusa_wataru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.saegusa_wataru.pre | 我把散场安排看清了，接下来就先不替谁决定走哪边。我也有想停下来看的东西。 |
| 活动后 | festival.spring_water_fireworks.text.saegusa_wataru.post | 本来想把这一晚排得妥帖些，后来发现留一段没安排的，反而有机会好好看看灯。 |

### 野村圭介｜`npc.nomura_keisuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.nomura_keisuke.pre | 我今天不急着走。家里人想在哪儿停一会儿，就一起停，不用拿工作上的步子赶路。 |
| 活动后 | festival.spring_water_fireworks.text.nomura_keisuke.post | 我记住的不是最亮的地方，是一家人边看边说话那一会儿。这个不用买回去，也能带着。 |

### 野村美穗｜`npc.nomura_miho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.nomura_miho.pre | 我以前习惯的夜祭和这里不太一样。今晚我想看看这里的好，也不必装作自己从来没见过别的。 |
| 活动后 | festival.spring_water_fireworks.text.nomura_miho.post | 我喜欢今天这份热闹。说它好，并不等于以前那些就不值得惦记了。 |

### 野村桃｜`npc.nomura_momo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.nomura_momo.pre | 我想给花笺画一盏小灯。这样带回去的是画，真的灯还可以留在这里给大家看。 |
| 活动后 | festival.spring_water_fireworks.text.nomura_momo.post | 我今天记住了好多颜色，画的时候可能放不下。那就先画一盏，不用一口气把整晚装进去。 |

### 久野朔｜`npc.kuno_saku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.spring_water_fireworks.text.kuno_saku.pre | 我想找个不挡路的位置看看。夜里能看清的东西少一些，也就不用样样都追着看。 |
| 活动后 | festival.spring_water_fireworks.text.kuno_saku.post | 有几处颜色我记不准，也不打算量出来。今晚好看，这个倒记得很清楚。 |
| 普通／好友同行 | festival.spring_water_fireworks.text.kuno_saku.friend | 你想慢慢看，我们就慢慢看。夜里我不带你走没开放的地方，熟路也不例外。 |
| 真实交往同行 | festival.spring_water_fireworks.text.kuno_saku.dating | 今晚想离你近些。你觉得这个距离舒服，我们就停在这里看。 |
| 当前配偶同行 | festival.spring_water_fireworks.text.kuno_saku.married | 一起出来不用定很多事。你看灯，我也看，想说什么再慢慢说。 |

新增166条：56×2条前后对白＋18×3条同行分支。旧主持、规则、胜负、两态和少数人物专属节点仍按各自硬条件调用，不由新基础句代替。


# V1.2 年度扩展

## 泉水花火祭

### B套：折扇花纹

候选入口：`festival.spring_water_fireworks.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“花火前有一段纸扇小景。三种花纹各有趣味，不必问哪一种更吉利。”

**本段岗位**：主持朝仓正臣；图板/道具协助：高桥由纪。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 纸扇在柔光下缓慢展开，展示波纹、扇纹、点纹。
2. 布幕呈现纸扇投影，光线只渐变，不闪烁。
3. 三张纸卡放在同一画面，玩家选择或留白；纸卡不写私人愿望。

| 选择 | 确认反馈 |
|---|---|
| 波纹 | 纸卡留下波纹。 |
| 扇纹 | 纸卡留下扇纹。 |
| 点纹 | 纸卡留下点纹。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“花纹可以留在纸上。接下来按今夜节目安排观看，愿望由各位自己保管。”

**预告邮件附文**：今晚增设折扇灯影与三种纪念纸卡；遇天气调整，纸扇节目仍可在候选遮蔽场地呈现。
### C套：留白画框

候选入口：`festival.spring_water_fireworks.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“今年添了几只纸框。框里留白也好，挑喜欢的边样便是，没有规定要装下什么。”

**本段岗位**：主持朝仓正臣；图板/道具协助：高桥由纪。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 一张普通色纸在宽边、窄边、圆角三个纸框中轮流展示。
2. 镜头仅示构图差别，不拍玩家或NPC，不生成照片。
3. 玩家任选纪念框；中心保持抽象颜色，不补造实际看见烟花的记录。

| 选择 | 确认反馈 |
|---|---|
| 宽边 | 宽边画框留好，里面仍有空白。 |
| 窄边 | 窄边画框留好，里面仍有空白。 |
| 圆角 | 圆角画框留好，里面仍有空白。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“纸框收在年度页里。今夜能看见的景色，仍请按自己的步子慢慢看。”

**预告邮件附文**：今年可挑宽边、窄边或圆角纪念画框；无需拍照，正常花火和天气替代节目均可参加。

### 56人年度主题对白

B/C句均用于已公布主题、核心开始前；不要求恋爱，不消耗每日普通交谈次数。

| 人物 | B套 | C套 |
|---|---|---|
| 朝仓正臣 | 今年添了折扇光影，我要先核对开合的时机。纸上的波纹只作花样，不必多添寓意。 | 画框可以挑宽窄和圆角，我偏爱端正的宽框。规整是我的喜好，不是今晚的礼数。 |
| 朝仓直央 | 扇面收起来时，看不全花纹，倒能让人多等一下。我想看它展开，不急着猜藏了什么。 | 宽框容易让人看见全局，窄框更会挑选重点。我想选窄的，看看自己究竟舍不得删哪处。 |
| 朝仓千夏 | 扇面打开才见花纹，很适合吊人胃口。不过我今天只看，不偷偷给它夹一只纸鸟。 | 我想试圆角框，连尖尖的角都收起来了。它若能把我画得老实一点，那才算真有本事。 |
| 久世守一 | 折扇还没打开，就有人猜里头的花样了。呵，我要看波纹，开合两样都耐看。 | 窄一点的框，能不能只留住我精神的那一截？开个玩笑，纸框也不能替老头子挑表情。 |
| 久世小澄 | 我想看扇面的折线怎样把图案分开。折得齐不齐，展开时最藏不住。 | 我选窄框。留多少由我定，空着的地方不用替我解释成少了什么。 |
| 藤野宗平 | 折扇光影一展开，夜祭就多一段新鲜景致！花纹我想选点阵，看着很有热闹劲儿。 | 宽框有气派，我想选它。不过纪念页能装多少，得先问纸张，不能只问我的标题。 |
| 藤野春枝 | 扇面纹我挺喜欢，折线本身就好看。我想给自己选一张，不等宗平把大家的都点评完。 | 我偏爱圆角。照片都不用带来就能玩构图，很轻松，我愿意慢慢试一试。 |
| 松原恒介 | 纸扇开合能看两种样子，我倒想留波纹那张。值不值不光算纸，我知道还算工夫。 | 我喜欢窄框，占的地方少，内容也清楚。不过今天挑纪念花样，不必给我报材料差价。 |
| 松原纪子 | 我想看折扇一点点展开。这种不用有人喊我马上搭把手的停顿，正好慢慢看。 | 我选圆角，喜欢它不那么板正。家里人若要宽框，各选各的，别又叫我替全家统一。 |
| 松原晴人 | 点阵我挺喜欢，亮一点就有精神。差点又说三种都最适合你了，这回你自己挑。 | 我想试窄框，留下一点悬念。若什么都夸进同一页，翻开反倒不知道该看哪儿。 |
| 松原莉央 | 我想看扇面纹，线条整齐会很好看。不是因为折扇能扇风才选的，纸卡又不当工具。 | 我喜欢窄框，干净利落。别说我这是省纸，觉得好看就不能是正经理由了？ |
| 松原叶太 | 点阵像一群小队员，扇子一开就排好了！我说像，没说光里真藏着人。 | 我要宽框，让画面站得开一点。要是只选窄的，想画的大东西会不会挤得掉头？ |
| 花井庄吾 | 扇纹一格一格的，我看着就想整齐摆菜。先看节目，摆盘的事等我回厨房再想。 | 宽框我喜欢，像一张摆得下菜的大桌。可纸上的留白不必填满，不能拿盛饭的劲来管。 |
| 花井佳乃 | 我想看点阵怎么跟着纸扇展开。亮点多，眼睛可别忙得连身边人说话都听漏了。 | 我选圆角，看着亲切。你和谁选了同一个，也不等于就有故事，我先不乱猜。 |
| 花井结衣 | 我想选扇面纹，像把一张圆饼分得整整齐齐。别急着笑，我先把纸和吃的分清了。 | 圆角框让我想起点心盒。只想看它怎么圈住一幅画，不是又准备把画做成甜点。 |
| 花井悠 | 扇面展开时，线条会从挤在一起变成分开。我想看看图案怎么跟着变，不只看亮不亮。 | 我想试窄框，画东西时就知道该删什么。今天不必真的拿出一张画，也能先挑个样子。 |
| 水泽修吾 | 波纹那张我想选。看纸扇展开就好，若我又开始分析，请提醒我今天只是观众。 | 圆角框我喜欢，没什么特别理由。我的石子已经够多分类，纪念页就不必照办了。 |
| 水泽奈绪 | 我想看扇面慢慢展开，试着在心里跟它数拍子。跟丢也没事，节目还会往下走。 | 我想挑宽框，多留一点空处。学乐器时总想填满每一拍，纸上倒能试试空着也好看。 |
| 水泽透 | 我看扇面光影，折缝也算画的一部分。用纸有纸的长处，没必要非装成真花火。 | 窄框，我想试这个。不是把大框缩小就算构图，得看中间究竟留下了什么。 |
| 柏木信彦 | 我想选波纹，让眼睛慢慢跟着看。花纹只是偏好，孩子选点阵也不需要另交理由。 | 宽窄都能构图，我想先试窄框。这次没有需要大家做成同一种的示范作品。 |
| 柏木美纪 | 扇面合拢像把一句话暂时折起来。我想等它展开，波纹正适合给故事留个慢开头。 | 我想选宽框，让故事边上还容得下没讲的地方。当然，那些空白不用现在就编满。 |
| 柏木纱穗 | 我想看扇纹的边缘有没有连好。放心，我只看自己的纪念图案，不替别人改选择。 | 窄框能把重点拎出来，我想试试。若你喜欢宽的，就留宽的，我不替你裁掉边角。 |
| 柏木铃 | 我选点阵。纸扇合起来，点会挤得很近；打开以后，它们好像各自找到了位置。 | 我想试圆角框，像给画留一扇没有尖角的小窗。里面空着也可以，不必马上画东西。 |
| 黑川源藏 | 扇面能平顺打开，折线就得齐。我想先看这份工，再看花纹喜不喜欢。 | 我选宽框，看边角和中间怎么配。边框太抢眼，里头做得再好也容易被盖住。 |
| 黑川铃音 | 我喜欢扇面纹，一条折线就会改变亮暗。我想看这种细小的变化怎样展开。 | 圆角框值得一试。边缘柔和以后，里面若有细线条，也许能留出更舒服的间隔。 |
| 片桐岳 | 点阵有精神，我先挑这个！纸扇打开也得看清整个动作，不能只等最亮的那一下。 | 我想试宽框，东西铺开看得痛快。若边上空得太多，我再想怎么选，不急着说不好。 |
| 森田哲夫 | 我想看纸扇展开怎么撑住形状。折痕安排得好，花纹才不用跟着补来补去。 | 窄框合我心意，重点明确。不过框给谁用，还得让谁选，不能照我的习惯全裁窄。 |
| 森田文枝 | 我想挑点阵。小点一散开就活泼，不用每一处都画满，光也能显出花样来。 | 圆角框我想试，颜色的边缘就不那么硬了。给画面挑边框，跟给衣裳挑领口一样有趣。 |
| 森田真帆 | 我想看折扇的开合，折线怎么牵着花纹动。只看一遍未必看懂，先把眼睛留给它。 | 我选宽框，想比较整个画面怎么摆。真要动手做东西再量尺寸，今天先试眼光。 |
| 滨野庄吉 | 我选波纹，这个我总有话讲。不过纸上的波和海上的浪不一回事，今晚先看手艺。 | 宽框才装得下我的故事——嘿，只是句玩笑。故事太长也得自己收住，不能怪框小。 |
| 滨野凑 | 我想看波纹展开，听着就很适合坐一会儿。纸上有水的样子，也不用真往水边挪。 | 我偏爱宽框，边上松一点，看着舒服。没照片也能挑，那我今天正好两手空空来。 |
| 滨野小凪 | 我选波纹，想看扇子合起来时波浪会挤在哪边。外公讲海的事，我就先请他等这一段。 | 窄框会省掉两边，我想试试它留下什么。不是照片丢了，是画框本来就只挑一部分。 |
| 早濑诚一 | 波纹卡我想选，图案清楚。看纸扇演示就按现场位置站，不为看得近多跨一步。 | 宽框可以多留边缘，我比较喜欢。框里的景和实际的路分开，不能照一张构图找方向。 |
| 早濑梓 | 我想看点阵藏进折痕又打开。若给它想象一种颜色，我想选不那么常见的那种。 | 圆角框像把边缘轻轻卷起来，我想挑它。里面若留白，我也可以先想象一团奇怪颜色。 |
| 早濑树 | 我选波纹，想看它折起来和展开有什么差别。让我看完再问喜欢哪一段吧。 | 窄框挺好，留重点就够了。我不需要每次都把整幅都收下，才能证明认真看过。 |
| 田所仁 | 点阵看着热闹，我想选它。你若说像撒种子，也行，可别真让我数一页能长多少。 | 我想选宽框，摊开看得痛快。不是框大就更丰盛，只是我爱这种伸展开的样子。 |
| 田所澄江 | 我喜欢波纹，展开的时候应该挺舒展。今晚不想盯着一排排东西核数量了。 | 圆角框我想挑一个。今天的纪念页不用像田边记事那样，恨不得每个角都写满。 |
| 田所日和 | 我想选点阵，亮亮的很有劲！选花样又不比赛，我可以慢慢挑，不用抢第一个。 | 我想试窄框，看看最想留下的是什么。别把宽框叫大方、窄框叫小气，我可不认这个。 |
| 织部沙耶 | 扇面纹很适合看疏密，我想选它。光影一展开，颜色即使不多，也能有层次。 | 我喜欢圆角，不过要看它怎么留白。框是让里面更好看，不是自己占了整张纪念页。 |
| 织部杏 | 我想选波纹。它是今晚的纸上花样，不是给愿望分类，也不用请我解释吉凶。 | 我选宽框，简单一点就好。画框没封住愿望，留白也没有少完成一道仪式。 |
| 橘悠真 | 点阵如信号，折扇一展就传遍纸面！嗯，这是我给节目添的形容，没藏着真的暗号。 | 我想试窄框，像从一封长信里挑一句最想留的。只是比喻，我可不会挑别人的信来读。 |
| 榊怜司 | 我想看扇面光影。纸做的东西也能让人认真看，不需要先声明它替代不了多大场面。 | 窄框适合我，少一点画面就少一点拥挤。别接着问我是不是在影射今天的人数。 |
| 片山辰夫 | 纸扇打开也得有停顿，这才像登场！我想看扇面纹怎样从一线变成一幅。 | 我偏爱宽框，有舞台的气派。可是纸框小一点，演员也不能就把胳膊伸到别人那页去。 |
| 片山文 | 我选点阵，好认。谁先挑完都没奖，辰夫若催我，我就让他先去挑自己的。 | 我想试圆角，自己看得顺眼就留。选框不用分胜负，可也别敷衍说我选什么都一样。 |
| 佐伯史郎 | 扇面折线和投影关系很有趣。我想先看演示，再问细节，不从节目名字就推一套解释。 | 我准备试窄框，同一幅图删掉边缘，注意点就会变。今天观察这个，不另开一堂课。 |
| 南条律 | 我在波纹和扇面纹之间犹豫。折叠前后的样子不同，我想先看清楚再记录选择。 | 宽框和窄框的内容边界不同，我想选窄的。纪念页只要留偏好，不必附一整页比较表。 |
| 浦田岩男 | 我想看折扇展开，纸的折线也有讲究。先别让我伸手试，观赏道具得听主持安排。 | 宽框我看着顺手，边缘留得开。可画面不是修东西，多留一块未必都更牢靠。 |
| 浦田实 | 我选点阵，看着轻快。波纹也好，不过别因为我家修船，就替我把波纹挑好了。 | 我想试圆角，像给小小一幅画留个舒服位置。没带照片也行，我就不费心翻口袋了。 |
| 高桥由纪 | 我想选扇面纹。三种花样各有位置，但每个人选几张按规则来，不用恰好一样多。 | 圆角框我想试试。分配东西要清楚，自己的纪念页倒不必每边都留成同样宽。 |
| 高桥修 | 我偏爱波纹，慢慢展开就够看。我今晚不打算连挑张纸卡都给自己定个任务。 | 宽框吧，留点空也好。页边没填满不用补工作清单，休息的地方也得容得下休息。 |
| 三枝登志 | 我想看扇纹，开开合合，花样也跟着变。年纪大了也能喜欢这种新鲜小玩意儿。 | 圆角框我挑一个，看着顺眼。你别急着替我说适合老人，换个年纪我也能喜欢它。 |
| 三枝航 | 我想挑点阵，今天看看自己究竟喜欢什么。姑妈选别的，我也不必跟她拿一样。 | 我准备试窄框，留一处最想看的。姑妈的那页她自己选，我可以专心弄自己的。 |
| 野村圭介 | 扇面开合我想好好看，慢一点也不耽误什么。难得一段光影不用我盯着行程赶。 | 我想选宽框，多留点边景。这回纪念页不需要带回什么贵重东西，选个喜欢的就行。 |
| 野村美穗 | 波纹我很喜欢，不需要熟悉哪种旧习俗也能看。纸扇怎么展开，我想亲眼等着看。 | 圆角框我会选。我可以把自己的眼光放进去，不用先弄清大家通常选哪一种。 |
| 野村桃 | 点阵像很小的眼睛，扇子打开它们就分开了吧？我想坐着看清楚，不去摸光。 | 我要圆角框，像一个小窗。里面就算先空着，我也能想想要画哪只动物。 |
| 久野朔 | 我想看波纹在折痕处如何连起来。纸面展开前后，能看见的形状并不完全一样。 | 我会选窄框，练习只留一段景。纪念页的范围由人挑，不能当作完整地形记录。 |


## 个人剧情挂接

每条只在原事件真实完成、当前关系合格且玩家主动选择回顾时调用；细节条件见10号文件与JSON。

| 人物 | 原事件ID | 事件 | 当前关系要求 | 对白 |
|---|---|---|---|---|
| 朝仓千夏 | npc.asakura_chinatsu.heart_10 | 把包袱接回来 | 不限当前关系 | 花火祭可以安安静静待着，我挺喜欢。就像那回被杏逗完以后，我请你再留一会儿——没有下一段包袱，只是还想聊。 |
| 久世小澄 | npc.kuze_kozumi.heart_04 | 休息也不用交代理由 | 不限当前关系 | 夜祭留得出安静，我就想到那次折纸。我把空纸推给你，没有托你办事。今天提起来，也只是想说那一会儿待得舒服。 |
| 松原晴人 | npc.matsubara_haruto.heart_14 | 一张不用推销的邀请 | 当前与该NPC交往或已婚 | 这儿的邀请很简单，我就想起叶太画得像大广告的那张。我最后还是留下它，再亲口把普通邀约说清楚；不必真演一出盛大开场。 |
| 松原莉央 | npc.matsubara_rio.heart_04 | 明信片背面 | 不限当前关系 | 挑纪念图案时，我就会想到那张被哥哥翻出来的旧明信片。正面好看，背面私事归我自己；拿回来不是藏什么秘密价格。 |
| 水泽修吾 | npc.mizusawa_shugo.heart_10 | 把窗外的话听完 | 不限当前关系 | 那回我们看了一会儿窗外，我最后才说起自己的小烦恼。你不一定有答案，也没妨碍我觉得轻松。花火祭热闹，安静聊一会儿也好。 |
| 水泽透 | npc.mizusawa_toru.heart_12 | 这次不是评价电器 | 当前与该NPC交往或已婚 | 那回听节目，我嫌它的设计差，也把东西放远了。想陪你和嫌它难听，并不冲突。今天来过节也是这样，不用为了一起过节，连意见都说成一样。 |
| 柏木纱穗 | npc.kashiwagi_saho.heart_10 | 没有藏答案的邀请 | 不限当前关系 | 我把那几道试探划掉，才把想单独相处的话说出来。这样的夜晚容易让人期待很多，不过邀请该让你听得清楚。 |
| 田所澄江 | npc.tadokoro_sumie.heart_04 | 玩笑里的一次邀约 | 不限当前关系 | 那回邀仁一起做点事，我夹在玩笑里，他就没听明白。这样的夜晚要想约人，我宁可重新认真说一句，省得自己生闷气。 |
| 田所澄江 | npc.tadokoro_sumie.heart_10 | 不借谁的节日 | 不限当前关系 | 那天我直接约仁待一会儿，顺手留了份点心请你尝。普通一天都能把话说认真，到了花火祭，当然也不必只忙着凑热闹。 |
| 久野朔 | npc.kuno_saku.heart_06 | 不是顺路带你来 | 不限当前关系 | 这种看光的节日，会让我想起请你看普通光影那回。我把记录纸收起来，说了不是顺路工作；我们注意的地方不同，也没必要改成一样。 |
| 久野朔 | npc.kuno_saku.heart_12 | 夸奖听得太认真 | 当前与该NPC交往或已婚 | 看光景时，我会记起那次你借景夸我，我却认真讲天气。后来才懂你也在说和谁一起看；我的回答没变，和你看确实不同。 |

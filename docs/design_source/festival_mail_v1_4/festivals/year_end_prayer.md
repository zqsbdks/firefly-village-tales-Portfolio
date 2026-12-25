# 岁末祈福祭

`festival.year_end_prayer`｜设计提案 V1.1，尚未接入引擎。

回望一年、写愿望、参拜和听钟。修复前由清源神社举办，完全修复后双社共同开放；不重演复兴结局，不强制跨年。

## 1. 基本排期与全员出席

候选日期：winter / last_day；候选开放 17:00，报名截止 21:00，散场 22:00。日期时间均可改。主持：朝仓正臣（`npc.asakura_masaomi`）。

**56人全部到场，参加核心活动的只是子集。** 普通日程在节日开放期间由出席配置覆盖；恋爱、好感和职业不影响到场。未参与核心活动的NPC在观众区、休息区或自由交流区，不能只在名单中出现而实际缺席。

## 2. 可执行流程

| 步骤 | 玩家／NPC行为 | 完成与推进 |
|---|---|---|
| 入场 | 查看今夜参拜区域；不设费用与供物门槛，拒绝仪式仍可观赏。 | explicit_player_continue_or_subsystem_completion |
| 写愿望 | 选择平安/丰收/相处/自己的步调/留白之一；写成活动记录，不保证来年效果。 | explicit_player_continue_or_subsystem_completion |
| 参拜 | 清源神社一次可选；完全修复时惊蛰宫另一次可选；任一、两处或都不拜都能完成观赏参与。 | explicit_player_continue_or_subsystem_completion |
| 年签 | 从本年固定seed抽一张生活寄语：慢慢来/记下发现/留点空闲/尝试新事；无吉凶数值。 | explicit_player_continue_or_subsystem_completion |
| 钟声与小灯 | 播放单社或双社呼应短演出；不说两神首次和解或揭晓起源。 | explicit_player_continue_or_subsystem_completion |
| 散场回家 | 关闭愿签界面，保留年度记忆；22:00前返回出口，当日是否睡觉由玩家决定。 | explicit_player_continue_or_subsystem_completion |

## 3. 玩法、判定与操作

1. 只读shrine_repair_complete；false包含部分修复，绝不做中间第三态。两种场地奖励完全相同。
2. 神庙修复完成但普通结局尚未播放：仍允许本年双社岁末场地，文本只说“今晚两边开放”，不能说“继上次复兴祭以后”。普通结局由主系统另排队，本活动不写seen。
3. 两社各可祈愿一次，重复点击只回看；两处都参加不多发纪念奖励。原规则未确定双拜，本条是本次明确标注的设计提案。
4. 年签本年第一次抽取时固定，重复读取不重抽；不影响天气、收成、掉率、好感或三年评价。
5. 钟声是演出段落，不自动跨年；冬季最后一天用日历last_day解析，不默认永远28天。
6. 如果与主线或婚礼冲突，主系统按序排期；节日文本不得代替主线完成条件，也不因未参加取消次年评价。

所有数值为本轮可测试提案；缺适配时不能把说明文字当成已有功能。操作以移动、互动、确认、取消为抽象动作，键位交给现有输入系统。

## 4. 观赏演出

| 片段 | 建议秒数 | 动作与镜头内容 |
|---|---|---|
| 挂愿签 | 30 | NPC各自写或留白，镜头不窥看私人愿望；玩家自己的签可回读。 |
| 钟声与灯火 | 45 | 修复前清源神社一段；修复后两个庭院镜头交替，但同一条演出时间线。 |
| 归路 | 25 | 村民提灯散去，配偶走共同回家分支；其他NPC按原家庭与实际日程返回。 |

演出可逐段跳过；所有镜头、动画、音频资源未绑定，实际画面仍待制作。正式事件内允许必要文字对白，普通村民间闲聊只用动作与表情。

## 5. 重点角色与关系

| NPC | 本场职责 |
|---|---|
| 久世守一 | 修复后共同主持；修复前到清源神社公共活动区观赛参拜 |
| 久世小澄 | 修复后场务；修复前自由参拜观众 |
| 藤野宗平 | 普通参拜者，不做三年评价 |
| 藤野春枝 | 独立参拜者 |
| 片山文 | 观众 |
| 片山辰夫 | 观众 |
| 三枝登志 | 参拜或休息区观众 |
| 野村美穗 | 自选是否参拜 |
| 朝仓正臣 | 主持人 |
| 朝仓直央 | 成年同行候选，仍须先解除工作占用 |

其余角色全员在场，详见本章末56人出席表。儿童／青少年不进入恋爱或单独约会候选。已婚对象只对当前配偶说婚后句；不是按高心数判断。五组既定暧昧遵循原资料，进入玩家确认关系后转友情，不新增嫉妒系统。

## 6. 全部本场已写对白

| 稳定文本ID | 说话者 | 触发 | 硬条件 | 文本 |
|---|---|---|---|---|
| festival.year_end_prayer.text.001 | 朝仓正臣 | welcome | {} | 一年快走完了。今夜没有必须写下的愿望。 |
| festival.year_end_prayer.text.002 | 朝仓正臣 | rules | {} | 参拜和抽签都随你。签上的话只是寄语，不替你安排来年。 |
| festival.year_end_prayer.text.003 | 朝仓正臣 | start | {} | 钟声开始了。愿意的话，就在这里静静听一会儿。 |
| festival.year_end_prayer.text.004 | 朝仓正臣 | result | {} | 你的愿签已收好。留白也一样会留下这一年的日期。 |
| festival.year_end_prayer.text.005 | 朝仓正臣 | close | {} | 今夜的活动结束了。什么时候回家，按自己的步调来。 |
| festival.year_end_prayer.text.006 | 朝仓正臣 | decline | {} | 不参加也没关系，随意看看。 |
| festival.year_end_prayer.text.007 | 朝仓正臣 | late | {} | 正式报名已经结束了。你还可以留下看后面的活动。 |
| festival.year_end_prayer.text.008 | 朝仓正臣 | repeat_year | {} | 今年也来了。规则在这里，先看一看再决定。 |
| festival.year_end_prayer.text.009 | 系统 | leave_confirm | {} | 要结束这次节日活动吗？未完成的正式项目将按退出处理；已取得的结果和待领物会保留。 |
| festival.year_end_prayer.text.010 | 系统 | skip_show_confirm | {} | 跳过这一段演出？不会替你选择亲密回应，也不会自动赢得比赛。 |
| festival.year_end_prayer.text.012 | 朝仓正臣 | pre | {} | 愿望可以很小，也可以不写。今夜请按自己的步调来。 |
| festival.year_end_prayer.text.013 | 朝仓正臣 | post | {} | 参拜到这里就好。剩下的夜晚，也给自己留一点。 |
| festival.year_end_prayer.text.014 | 久世守一 | ruined | {"venue_variant": "ruined"} | 庙里今晚没有正式活动。你若路过，走外面的安全路就好。 |
| festival.year_end_prayer.text.015 | 久世守一 | restored | {"venue_variant": "fully_restored"} | 今晚两边都亮着灯。我也终于不用独自看着这一院子了。 |
| festival.year_end_prayer.text.016 | 久世小澄 | restored | {"venue_variant": "fully_restored"} | 愿签在这边。写不写都可以，别因为我站在这里就勉强。 |
| festival.year_end_prayer.text.017 | 藤野宗平 | pre | {} | 今年有多少值得记的事……咳，今晚不做总结了，先看灯。 |
| festival.year_end_prayer.text.018 | 藤野春枝 | post | {} | 我写了我自己的愿望。他的，让他自己说。 |
| festival.year_end_prayer.text.019 | 片山文 | pre | {} | 签上写慢慢来，也不妨碍我明年认真赢一局。 |
| festival.year_end_prayer.text.020 | 片山辰夫 | post | {} | 今天不加谢幕词。这阵钟声留着，挺好。 |
| festival.year_end_prayer.text.021 | 三枝登志 | pre | {} | 我在这儿坐一会儿。想参拜的时候，我会自己起身。 |
| festival.year_end_prayer.text.022 | 三枝登志 | post | {} | 明年想做的事，还有几件。不急着今晚全排完。 |
| festival.year_end_prayer.text.023 | 野村美穗 | post | {} | 我习惯的过年方式有点不同。这样一起坐着，也挺好。 |
| festival.year_end_prayer.text.024 | 久世小澄 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.kuze_kozumi", "required_context_tags": ["companion_present", "not_on_duty"]} | 走累了就坐会儿，不用一直帮忙。 |
| festival.year_end_prayer.text.025 | 久世小澄 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.kuze_kozumi", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.kuze_kozumi", "marriage_candidate": true, "adult": true} | 我想和你一起走回去。你今晚还想多待一会儿吗？ |
| festival.year_end_prayer.text.026 | 久世小澄 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.kuze_kozumi", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.kuze_kozumi", "adult": true} | 一会儿一起回农场。这里收完就好，不用等到所有灯都灭。 |
| festival.year_end_prayer.text.027 | 久世小澄 | decline_contact | {"companion_npc_id": "npc.kuze_kozumi", "contact_response": "declined"} | 好，那就这样待着。 |
| festival.year_end_prayer.text.028 | 朝仓直央 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.asakura_nao", "required_context_tags": ["companion_present", "not_on_duty"]} | 你想在哪边停一会儿？我不替你安排。 |
| festival.year_end_prayer.text.029 | 朝仓直央 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.asakura_nao", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.asakura_nao", "marriage_candidate": true, "adult": true} | 今晚没有藏起来的邀请。我想和你一起走。 |
| festival.year_end_prayer.text.030 | 朝仓直央 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.asakura_nao", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.asakura_nao", "adult": true} | 回农场后再喝一杯茶吧。新年的事明天慢慢说。 |
| festival.year_end_prayer.text.031 | 朝仓直央 | decline_contact | {"companion_npc_id": "npc.asakura_nao", "contact_response": "declined"} | 好，那就这样待着。 |

同行分支优先级：当前配偶→真实交往对象→普通／好友。基础同行分支已覆盖全部18名成年可婚者，见第14节；不能拿别人的恋人台词替换。牵手等邀请提供“接受／保持这样”两项；跳过或拒绝均不扣好感，只有接受分支写真实接触标记。

## 7. 奖励与年度重复

任一正式参拜或观看钟声：岁末纪念页；本年愿签与年签保存，可留白。两社各拜不双倍奖励，无许愿增益。

本轮默认金币、好感、战斗和生产加成均为0；奖励是纪念收藏提案。收藏登记ID不等于现有物品ID。未映射实体物品时不生成物品。首次与每年奖励账本分开，重复点击不重复发放；未领权益跨年保留。

## 8. 邮件预告

发件人：朝仓正臣；前一游戏日早晨发送，同年只发一次。

> **岁末祈福祭预告**
>
> {date_label}晚间，{venue_label}开放岁末祈福。可以写一句愿望，也可以只听钟声。{close_time}前散场，是否参拜、何时回家都由你决定。

日期、时间、场地由配置替换，未绑定时不可把占位符直接展示给玩家。修复状态在发送后变化时更新公告，最多追加一次迁场通知。

## 9. 神庙两态与候选地图

| 状态 | 场地规则 |
|---|---|
| ruined | 原候选场地，无惊蛰宫附加活动。 |
| fully_restored | 使用同一年度实例；56人分布在双社公开活动区，无重复分身；未看普通结局不说过去已办复兴祭。 |

部分修复完全走荒废版本，不新增布置、站位或对白中间态。入口实例锁定场地版本。

| 候选功能空间 | 正式地图ID | 坐标 |
|---|---|---|
| 清源神社候选参拜区 | null | null |
| 惊蛰宫完全修复后候选参拜庭院 | null | null |
| 双社侧院连接通路候选映射 | null | null |
| 各社公共休息区 | null | null |

候选路线键：`festival.year_end_prayer.route.main`；锚点顺序：festival.year_end_prayer.anchor.venue_1 → festival.year_end_prayer.anchor.stage → festival.year_end_prayer.anchor.result → festival.year_end_prayer.anchor.exit。只表达功能连接需求，不能当作地图已经完成。所有NPC另有独立候选站位键；空间不足就调整配置和分区，不删减出席者。

## 10. 状态机与存档

本场使用 `common_rules.json` 的完整转移表：`SCHEDULED → OPEN → PREPARED → ACTIVE → RESULT → SOCIAL → CLOSED`；只观赏走 `OPEN → SOCIAL`，整场不来为 `SKIPPED`，不可恢复技术错误为 `CANCELLED`。

本场核心控制器：`optional_prayer`；步骤指针从 `festival.year_end_prayer.step.01` 开始，按上表推进。正式结果只由玩法完成／主动弃权／计时结束回调提交，不能由播放一句对白产生。

保存年度实例、场地快照、56人分工、阶段、正式次数、随机状态、玩法输入、同行与真实接触、展示进度、奖励和退还账本。具体字段与异常恢复见接入指南；保存时机服从主程序，不擅自加即时磁盘存档。

## 11. 本场特殊边界

- 年末没来：次日照常进入新年，不扣好感、不阻止主线和第四年评价。
- 选择两社祈福不是完成双社复兴纪念祭，两个事件ID和持久标记必须分开。
- 修复前惊蛰宫安全外院可保持普通访问，但没有正式祈福摊位、主持仪式或第三种半修复布置。

另适用总规则中迟到、背包满、存读档、失焦、跨年、关系变化、离场再入及全员到场边界。

## 12. 完整56人出席与对白覆盖

| 稳定NPC ID | 姓名 | 岗位／活动 | 基础节日对白 |
|---|---|---|---|
| npc.asakura_masaomi | 朝仓正臣 | 主持人 | 活动前、活动后均已写 |
| npc.asakura_nao | 朝仓直央 | 成年同行候选，仍须先解除工作占用 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.asakura_chinatsu | 朝仓千夏 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kuze_moriichi | 久世守一 | 修复后共同主持；修复前到清源神社公共活动区观赛参拜 | 活动前、活动后均已写 |
| npc.kuze_kozumi | 久世小澄 | 修复后场务；修复前自由参拜观众 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.fujino_sohei | 藤野宗平 | 普通参拜者，不做三年评价 | 活动前、活动后均已写 |
| npc.fujino_harue | 藤野春枝 | 独立参拜者 | 活动前、活动后均已写 |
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
| npc.sakaki_reiji | 榊怜司 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.katayama_tatsuo | 片山辰夫 | 观众 | 活动前、活动后均已写 |
| npc.katayama_fumi | 片山文 | 观众 | 活动前、活动后均已写 |
| npc.saeki_shiro | 佐伯史郎 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nanjo_ritsu | 南条律 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.urata_iwao | 浦田岩男 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.urata_minoru | 浦田实 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_yuki | 高桥由纪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_osamu | 高桥修 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saegusa_toshi | 三枝登志 | 参拜或休息区观众 | 活动前、活动后均已写 |
| npc.saegusa_wataru | 三枝航 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_keisuke | 野村圭介 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_miho | 野村美穗 | 自选是否参拜 | 活动前、活动后均已写 |
| npc.nomura_momo | 野村桃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kuno_saku | 久野朔 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |

出席56/56；活动前56/56、活动后56/56。18名成年可婚者每人均有普通同行、交往、婚后三分支。原主持和特殊节点文本保留。

## 13. 明确的指令、守卫与效果

以下为控制器实现合同，不是已有API；不得执行其中的描述文本。

|步骤|输入事件|通过条件|效果|
|---|---|---|---|
|入场|view_open_shrines|venue_snapshot_valid|none|
|写愿望|submit_wish|valid_option_or_blank|save_wish_once|
|参拜|pray|shrine_open_and_not_prayed_this_year|add_shrine_to_prayer_set|
|年签|draw_fortune|first_draw_or_existing_fortune|store_once_or_return_existing|
|钟声与小灯|watch_bells|shown_or_skipped|advance_shared_cursor|
|散场回家|leave|explicit_exit_or_close|restore_schedule_no_calendar_rollover|

候选结果时刻：21:00；候选散场：22:00。预留一小时自由交流，保障玩家能找到未参赛NPC；实际时间仍可配置。

天气备选：风雪使用各开放神社的候选有顶参拜/休息区，路径不安全时只开放可达主会场的远望/愿签版本，仍56人到场；不冒充已到不可达的另一社。

## 14. V1.1新增：全员节日对白与完整同行关系

所有句子按原人物性格逐人编写，不套用同一人的口气。活动后句要求NPC实际经历本场主节目或对应天气替代版本；不要求玩家参赛，不默认玩家获胜。同行句需真实同处、已选择该对象且非值班，普通同行不是告白。

### 朝仓正臣｜`npc.asakura_masaomi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.asakura_masaomi.pre | 今夜的安排写在牌上，愿望却不需要按一样的样式写。你想留白，也不必解释。 |
| 活动后 | festival.year_end_prayer.text.asakura_masaomi.post | 钟声过去，大家各有想说的话。我先听着，不替每一个愿望补一句结论。 |

### 朝仓直央｜`npc.asakura_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.asakura_nao.pre | 我能告诉你流程，却不能替你选愿望。偶尔连选项也不替人列好，倒挺清爽。 |
| 活动后 | festival.year_end_prayer.text.asakura_nao.post | 签上只有一句话，想到哪里却不止一种。你若愿意讲，我也不急着替你解释。 |
| 普通／好友同行 | festival.year_end_prayer.text.asakura_nao.friend | 愿望若不想说，我们就聊别的。一起在这里待一会儿，不需要先交换秘密。 |
| 真实交往同行 | festival.year_end_prayer.text.asakura_nao.dating | 我的愿望里有你，不过不打算替你写同样一句。想听你的时候，我会先问愿不愿意说。 |
| 当前配偶同行 | festival.year_end_prayer.text.asakura_nao.married | 我想给我们留些不用安排得完美的日子。今天也是，听你怎么想，比列两种选项好。 |

### 朝仓千夏｜`npc.asakura_chinatsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.asakura_chinatsu.pre | 写愿望的时候我就不在旁边猜了。今天留一个不拆穿的小秘密，怎么样？ |
| 活动后 | festival.year_end_prayer.text.asakura_chinatsu.post | 钟声响起的时候，连我都想安静一会儿。不是没想出笑话，是不想抢这一下。 |
| 普通／好友同行 | festival.year_end_prayer.text.asakura_chinatsu.friend | 要不要互猜愿望？不想猜就算了，这次不开封也不算输。 |
| 真实交往同行 | festival.year_end_prayer.text.asakura_chinatsu.dating | 今天有句认真话：来年的期待里，我想继续和你一起。玩笑等这句说完再讲。 |
| 当前配偶同行 | festival.year_end_prayer.text.asakura_chinatsu.married | 我们给明年留一个不用准备节目的晚上吧。我也想安静待着，不一直负责逗你笑。 |

### 久世守一｜`npc.kuze_moriichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.kuze_moriichi.pre | 来问年签怎么解？先按字面看看。要我每句话都讲得玄乎，我这杯茶可就凉了。 |
| 活动后 | festival.year_end_prayer.text.kuze_moriichi.post | 热闹过后还能坐着说两句，我就觉得不错。愿望留着慢慢做，今晚不用全部开工。 |

### 久世小澄｜`npc.kuze_kozumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.kuze_kozumi.pre | 愿望写大写小都行，别替别人判断值不值得。我有想守住的东西，也有自己的安排。 |
| 活动后 | festival.year_end_prayer.text.kuze_kozumi.post | 看见别人的愿签，不等于可以替人猜完心事。你若想讲自己的，我倒可以听。 |
| 普通／好友同行 | festival.year_end_prayer.text.kuze_kozumi.friend | 愿签你自己留好。我不追问，愿意说的时候，挑你想讲的那部分就行。 |
| 真实交往同行 | festival.year_end_prayer.text.kuze_kozumi.dating | 你在我想过的来年里。不是说什么都安排好了，只是有些日子想和你一起过。 |
| 当前配偶同行 | festival.year_end_prayer.text.kuze_kozumi.married | 我想守着的东西，也包括我们现在的日常。说完了，不需要替我把它讲得更动人。 |

### 藤野宗平｜`npc.fujino_sohei`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.fujino_sohei.pre | 一到年末就想把做过的事列出来。不过今晚先不拿纸记功劳，给愿望留点地方。 |
| 活动后 | festival.year_end_prayer.text.fujino_sohei.post | 村里这一晚坐得下不同的愿望，我挺高兴。以后要做什么，也得听大家自己说。 |

### 藤野春枝｜`npc.fujino_harue`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.fujino_harue.pre | 我不替宗平写，也不替他保管。他有他的愿望，我今天想写一点自己的事。 |
| 活动后 | festival.year_end_prayer.text.fujino_harue.post | 有人聊得热闹，有人安静坐着，都挺好。哪份愿望没念出来，我也不会去打听。 |

### 松原恒介｜`npc.matsubara_kosuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.matsubara_kosuke.pre | 愿签这张纸再小，也该好好写。不是舍不得纸，是写完还得认得自己的字。 |
| 活动后 | festival.year_end_prayer.text.matsubara_kosuke.post | 账能一笔笔算清，愿望不全能。今晚先把想到的放着，没必要立刻算出值多少。 |

### 松原纪子｜`npc.matsubara_noriko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.matsubara_noriko.pre | 别人还没说完愿望，我可得忍住别接下半句。今天先听完整了，再说我自己的。 |
| 活动后 | festival.year_end_prayer.text.matsubara_noriko.post | 我给自己留了一点空白。明年想做什么，也不用今晚就替所有日子安排妥当。 |

### 松原晴人｜`npc.matsubara_haruto`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.matsubara_haruto.pre | 祝愿的话我能说一长串，可写给自己，倒想短一点。总不能每句都像在招呼客人。 |
| 活动后 | festival.year_end_prayer.text.matsubara_haruto.post | 人一安静下来，平常顺口的话反而说得慢。我想挑一句真想说的，慢慢说完。 |
| 普通／好友同行 | festival.year_end_prayer.text.matsubara_haruto.friend | 新年祝词我先不一口气说完。你想从哪件小事聊起，我听着。 |
| 真实交往同行 | festival.year_end_prayer.text.matsubara_haruto.dating | 我能说很多漂亮祝愿，不过这次想说短一点：明年也想多见你，认真相处。 |
| 当前配偶同行 | festival.year_end_prayer.text.matsubara_haruto.married | 我们的来年不必天天有惊喜。我想多些说到做到的小事，再多几句来得及当面讲的话。 |

### 松原莉央｜`npc.matsubara_rio`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.matsubara_rio.pre | 愿望不用写得面面俱到。把真正在意的一件说清楚，比列满一张还像样。 |
| 活动后 | festival.year_end_prayer.text.matsubara_rio.post | 年签写得简短倒好，剩下的让自己想。要我照着它把一年排好，我可不答应。 |
| 普通／好友同行 | festival.year_end_prayer.text.matsubara_rio.friend | 你写的不用拿来比较。各有各想做的事，讲出来就认真听，别替人改成标准答案。 |
| 真实交往同行 | festival.year_end_prayer.text.matsubara_rio.dating | 我想把和你相处的时间排进去。不是因为别的事不重要，是这件也重要。 |
| 当前配偶同行 | festival.year_end_prayer.text.matsubara_rio.married | 家里有些计划要一起商量，我自己的愿望也会直说。两样放在一张桌上，不用互相挤掉。 |

### 松原叶太｜`npc.matsubara_yota`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.matsubara_yota.pre | 我要写一个超级厉害的愿望！还没想好名字，不过这回不能只剩名字厉害。 |
| 活动后 | festival.year_end_prayer.text.matsubara_yota.post | 大家的愿望可以不念出来，那我的也可以先留着。等真做了再讲，会更有气势吧。 |

### 花井庄吾｜`npc.hanai_shogo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.hanai_shogo.pre | 我先想一件明年还愿意认真做的事。平常做熟了，也不等于每回都不用花心思。 |
| 活动后 | festival.year_end_prayer.text.hanai_shogo.post | 钟声听完，肚子也会按自己的时候饿。回去吃顿普通的饭，这一年也算好好收尾。 |

### 花井佳乃｜`npc.hanai_kano`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.hanai_kano.pre | 今天不替谁猜愿望。别人一起站着，也未必想的是同一件事，我知道啦。 |
| 活动后 | festival.year_end_prayer.text.hanai_kano.post | 我自己有想赢的、有想学的，写不下就先挑一件。别以为我只会替别人高兴。 |

### 花井结衣｜`npc.hanai_yui`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.hanai_yui.pre | 想写的事一想到吃就多起来了。我挑一个最想做的，剩下的不用挤在同一行。 |
| 活动后 | festival.year_end_prayer.text.hanai_yui.post | 明年想试新味道，也想留些熟悉的。两种都喜欢，应该不用让愿签替我选一个。 |
| 普通／好友同行 | festival.year_end_prayer.text.hanai_yui.friend | 要是愿望还没想好，我们就先聊点平常的。说不定讲着讲着，就知道最期待什么了。 |
| 真实交往同行 | festival.year_end_prayer.text.hanai_yui.dating | 我想和你多吃几顿不用赶时间的饭。听着普通？我是真的很期待。 |
| 当前配偶同行 | festival.year_end_prayer.text.hanai_yui.married | 我们可以给来年留几顿不试新菜的饭。吃熟悉的味道，聊各自喜欢的事，也很好。 |

### 花井悠｜`npc.hanai_yu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.hanai_yu.pre | 我想写的事不是多帮多少忙。现在还说不太清，不过想留一件我自己盼着的。 |
| 活动后 | festival.year_end_prayer.text.hanai_yu.post | 听完钟声，我想起一件小事。也许明年会去试，先不用把它说得特别厉害。 |

### 水泽修吾｜`npc.mizusawa_shugo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.mizusawa_shugo.pre | 若只是来聊聊愿望，我会先听。不是每次有人开口，都需要我立刻给个办法。 |
| 活动后 | festival.year_end_prayer.text.mizusawa_shugo.post | 这一晚没有一定要得出的结论。把别人的话听完，有时已经是完整的一件事。 |

### 水泽奈绪｜`npc.mizusawa_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.mizusawa_nao.pre | 我想写继续学一点新东西。别人的进度先放一边，这张签上只写我自己的步子。 |
| 活动后 | festival.year_end_prayer.text.mizusawa_nao.post | 有些事情还没学会，也没有因此从愿望里划掉。明年接着来，不必今晚赶完。 |

### 水泽透｜`npc.mizusawa_toru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.mizusawa_toru.pre | 年签不是使用说明。喜欢哪一句可以留着，别因为纸上写了就把自己的判断关掉。 |
| 活动后 | festival.year_end_prayer.text.mizusawa_toru.post | 钟声停了，耳边还像留着一点响。我不打算分析它，今天听着就行。 |
| 普通／好友同行 | festival.year_end_prayer.text.mizusawa_toru.friend | 不想解释年签就别解释。纸上就那么几个字，没必要硬讲成整个人生。 |
| 真实交往同行 | festival.year_end_prayer.text.mizusawa_toru.dating | 我不擅长许一长串愿望。想继续和你相处，这一句倒没什么需要修改。 |
| 当前配偶同行 | festival.year_end_prayer.text.mizusawa_toru.married | 别把来年过成待修清单。我也提醒自己，有些时候和你坐着，不找问题就够了。 |

### 柏木信彦｜`npc.kashiwagi_nobuhiko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.kashiwagi_nobuhiko.pre | 写愿望没有满分答案。若我说得太像出题，你提醒一句，我也得换种讲法。 |
| 活动后 | festival.year_end_prayer.text.kashiwagi_nobuhiko.post | 有人写得具体，有人只写一个词。没必要用同一把尺量，愿望不是作业。 |

### 柏木美纪｜`npc.kashiwagi_miki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.kashiwagi_miki.pre | 我想听愿意讲的人说自己的话。它不够像故事也没关系，我今天先不替人润色。 |
| 活动后 | festival.year_end_prayer.text.kashiwagi_miki.post | 有句话平平常常，却让我记住了。没有转折和漂亮结尾，也可以很好听。 |

### 柏木纱穗｜`npc.kashiwagi_saho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.kashiwagi_saho.pre | 如果不想让别人看见，折好就行。我当然会好奇，但好奇不等于你必须回答。 |
| 活动后 | festival.year_end_prayer.text.kashiwagi_saho.post | 这张签能留下的东西有限。我想记住的细节多一点，也得先问对方愿不愿意讲。 |
| 普通／好友同行 | festival.year_end_prayer.text.kashiwagi_saho.friend | 你若愿意讲，我会认真听。不愿意也可以，我不把不说理解成不信任。 |
| 真实交往同行 | festival.year_end_prayer.text.kashiwagi_saho.dating | 我会想知道自己在你的来年里占多少，可那不是要你报一个数。现在陪我聊一会儿，可以吗？ |
| 当前配偶同行 | festival.year_end_prayer.text.kashiwagi_saho.married | 我想记住我们各自的期待，也得给没商量好的事留位置。不是每个空白都要今晚填上。 |

### 柏木铃｜`npc.kashiwagi_suzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.kashiwagi_suzu.pre | 愿望能画出来吗？我想画一个留着空位的纸房间，不把里面全摆满。 |
| 活动后 | festival.year_end_prayer.text.kashiwagi_suzu.post | 听钟声的时候，我想到纸上的空白。留一点地方，后来想到什么还能添进去。 |

### 黑川源藏｜`npc.kurokawa_genzo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.kurokawa_genzo.pre | 明年想做的东西还没定，也可以先记一个方向。承诺说出口以前，心里得有分寸。 |
| 活动后 | festival.year_end_prayer.text.kurokawa_genzo.post | 做得好的一件值得记，没做好的也别一把擦掉。接着做时，才知道该改哪里。 |

### 黑川铃音｜`npc.kurokawa_suzune`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.kurokawa_suzune.pre | 我想写得简单一点，让自己以后再看也认得当时的心情。不是写给别人评好坏的。 |
| 活动后 | festival.year_end_prayer.text.kurokawa_suzune.post | 有些想法还没成形，我先不催它。今晚记住一点，等以后再慢慢添。 |
| 普通／好友同行 | festival.year_end_prayer.text.kurokawa_suzune.friend | 一起坐一会儿吧。愿望想说就说，不想说，我们也可以只听这一晚的声音。 |
| 真实交往同行 | festival.year_end_prayer.text.kurokawa_suzune.dating | 我想把来年的一些时间留给我们。不用每回都有特别安排，能慢慢聊也很好。 |
| 当前配偶同行 | festival.year_end_prayer.text.kurokawa_suzune.married | 我想给我们平常的日子留些空闲。各做各喜欢的东西，也能在同一张桌边说说话。 |

### 片桐岳｜`npc.katagiri_gaku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.katagiri_gaku.pre | 我想写的事挺多，得先挑一件真的肯练的。不能每回都把交给我写得最大。 |
| 活动后 | festival.year_end_prayer.text.katagiri_gaku.post | 刚才安静下来，我倒想起一处还没做好的细节。先记住，明天再动手，不急着逞能。 |
| 普通／好友同行 | festival.year_end_prayer.text.katagiri_gaku.friend | 愿望我还在挑，怕一兴奋又全答应下来。你若想听，我就先讲最想做的那件。 |
| 真实交往同行 | festival.year_end_prayer.text.katagiri_gaku.dating | 明年还想让你看我做的东西，也想多听你讲自己的事。不能一高兴又全说我自己。 |
| 当前配偶同行 | festival.year_end_prayer.text.katagiri_gaku.married | 我想把劲头用在该做的事上，也给咱们留点闲的时候。说到这儿就停，先听你讲。 |

### 森田哲夫｜`npc.morita_tetsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.morita_tetsuo.pre | 愿望写短些，也能说清。若只是想和家里人多坐一会儿，就不必绕成别的大事。 |
| 活动后 | festival.year_end_prayer.text.morita_tetsuo.post | 这一晚坐下来听人说话，也有收获。有些想法先听明白，比马上拿工具有用。 |

### 森田文枝｜`npc.morita_fumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.morita_fumie.pre | 我想写一件自己喜欢的事。不用证明回来住得好不好，日子是我自己在过。 |
| 活动后 | festival.year_end_prayer.text.morita_fumie.post | 听钟声时没想到什么大道理，就觉得这一晚不错。这样的感想，也没必要说得更大。 |

### 森田真帆｜`npc.morita_maho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.morita_maho.pre | 想做的我会写，暂时不想做的也不硬凑。愿望不是谁给我的活儿，不用抢着接。 |
| 活动后 | festival.year_end_prayer.text.morita_maho.post | 我差点一说完就想去动手。今天先忍住，和大家坐一会儿，明天照样来得及。 |
| 普通／好友同行 | festival.year_end_prayer.text.morita_maho.friend | 想一起聊来年的打算吗？先说想做什么，不用立刻拿出怎么完成的办法。 |
| 真实交往同行 | festival.year_end_prayer.text.morita_maho.dating | 我想和你多做些一起喜欢的事。具体是哪件，咱们慢慢挑，我不抢着全安排。 |
| 当前配偶同行 | festival.year_end_prayer.text.morita_maho.married | 我们的计划一起定，各自想做的也留下。今天先把话听完，明天再琢磨第一步。 |

### 滨野庄吉｜`npc.hamano_shokichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.hamano_shokichi.pre | 这一年的故事，有些我讲大了。写愿望的时候倒不用添浪，普通一点也站得住。 |
| 活动后 | festival.year_end_prayer.text.hamano_shokichi.post | 记得住的未必是最大的事。有一顿饭、一句笑话，也能让我讲得挺高兴。 |

### 滨野凑｜`npc.hamano_minato`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.hamano_minato.pre | 我还没急着落笔。想慢一点，不代表没有盼着的事，只是想挑清楚再写。 |
| 活动后 | festival.year_end_prayer.text.hamano_minato.post | 今天这段空闲挺好。我想把这样的时间也留一点给明年，不一定每次都得出远门。 |
| 普通／好友同行 | festival.year_end_prayer.text.hamano_minato.friend | 你慢慢想，我不催。还没落笔的愿望，不见得就比别人少了什么。 |
| 真实交往同行 | festival.year_end_prayer.text.hamano_minato.dating | 我想要来年有更多这样和你待着的时候。不一定热闹，时间够慢就挺好。 |
| 当前配偶同行 | festival.year_end_prayer.text.hamano_minato.married | 明年也给我们留一点没安排的空闲吧。一起坐着，不必先找个值得忙的理由。 |

### 滨野小凪｜`npc.hamano_konagi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.hamano_konagi.pre | 我要写的和寄给爸爸妈妈的信不完全一样。有些想法我先自己留着，之后再决定讲不讲。 |
| 活动后 | festival.year_end_prayer.text.hamano_konagi.post | 外公讲这一年的事，我只记下听清楚的。没记全也没关系，明年还能接着问。 |

### 早濑诚一｜`npc.hayase_seiichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.hayase_seiichi.pre | 愿望若写的是出门看看，也得按当时的条件安排。计划可以有，别一口气答应太满。 |
| 活动后 | festival.year_end_prayer.text.hayase_seiichi.post | 我原想列得仔细，后来发现有些事得留到当时再看。空着一格，不一定是漏了。 |

### 早濑梓｜`npc.hayase_azusa`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.hayase_azusa.pre | 我想给明年留一次试新东西的机会。试出来不好看也行，愿望不必连结果都先包办。 |
| 活动后 | festival.year_end_prayer.text.hayase_azusa.post | 听别人说期待什么，能想到很多新点子。不过先记自己的，别替人加一堆安排。 |

### 早濑树｜`npc.hayase_itsuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.hayase_itsuki.pre | 我想写一点自己发现的事。不是要证明比谁懂得多，只是想认真记过这一年。 |
| 活动后 | festival.year_end_prayer.text.hayase_itsuki.post | 有些没玩过的活动，我明年也想试。不一定每回都得先说只是路过。 |

### 田所仁｜`npc.tadokoro_jin`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.tadokoro_jin.pre | 当然想盼个好收成，不过不能把一切都算在自己本事上。我也想记住别人帮过的忙。 |
| 活动后 | festival.year_end_prayer.text.tadokoro_jin.post | 愿望写完了，田里的事还是得一步步做。今晚可以先歇一会儿，不算偷懒。 |

### 田所澄江｜`npc.tadokoro_sumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.tadokoro_sumie.pre | 我想有几次一起出去走走。得说得清楚一点，不能又讲成玩笑，让人听过去就算了。 |
| 活动后 | festival.year_end_prayer.text.tadokoro_sumie.post | 想说的话说出口，倒比猜别人懂没懂轻松。这不是替谁求的，是我自己的愿望。 |

### 田所日和｜`npc.tadokoro_hiyori`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.tadokoro_hiyori.pre | 明年还想认真比几场！也想有几天只看别人比，这两个愿望可不冲突。 |
| 活动后 | festival.year_end_prayer.text.tadokoro_hiyori.post | 今天不用宣布输赢，居然也能坐得住。我还是想赢，只是不必每一刻都在争。 |
| 普通／好友同行 | festival.year_end_prayer.text.tadokoro_hiyori.friend | 想说什么就直说，我不拿愿望分高低。你要说想赢，我倒能好好听一段！ |
| 真实交往同行 | festival.year_end_prayer.text.tadokoro_hiyori.dating | 明年想赢的比赛不少，想和你待着的日子也不少。这两件事，我都不打算含糊。 |
| 当前配偶同行 | festival.year_end_prayer.text.tadokoro_hiyori.married | 咱们的日子不必比谁过得更热闹。我还是爱比赛，但今天也想认真听你讲讲自己。 |

### 织部沙耶｜`npc.oribe_saya`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.oribe_saya.pre | 我想给喜欢的事情多留一点时间。不一定非得做得出什么成果，才算值得写。 |
| 活动后 | festival.year_end_prayer.text.oribe_saya.post | 这晚的颜色和声音都挺舒服。我想记住，理由只是喜欢，不必再配个大志向。 |
| 普通／好友同行 | festival.year_end_prayer.text.oribe_saya.friend | 我想听愿意分享的那部分。剩下的你自己留着，愿望不必全给别人看。 |
| 真实交往同行 | festival.year_end_prayer.text.oribe_saya.dating | 来年有些好看的、好吃的，我想和你一起遇见。不是说一个人不能喜欢，是想有你在。 |
| 当前配偶同行 | festival.year_end_prayer.text.oribe_saya.married | 我想让我们各自喜欢的东西都留得住。共同生活不需要把两种颜色染成一种。 |

### 织部杏｜`npc.oribe_anzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.oribe_anzu.pre | 年签是寄语，不是我替谁下的预言。你问哪里领、怎么收，我能说清，别的我不装懂。 |
| 活动后 | festival.year_end_prayer.text.oribe_anzu.post | 忙完后我也想留一会儿安静。这次不用忙着替大家找一句合适的解释。 |

### 橘悠真｜`npc.tachibana_yuma`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.tachibana_yuma.pre | 来年计划可以有响亮名字，不过我先把普通的事情写好。答应的事总得按时做到。 |
| 活动后 | festival.year_end_prayer.text.tachibana_yuma.post | 这一年未必每天都惊险，可有些普通送达，也值得记一笔。今晚不用硬加大结局。 |
| 普通／好友同行 | festival.year_end_prayer.text.tachibana_yuma.friend | 来年计划的名字可以响亮，内容也可以很小。我先讲一个普通的，你再决定说不说。 |
| 真实交往同行 | festival.year_end_prayer.text.tachibana_yuma.dating | 这次不写壮大的冒险宣言。我想多陪你，把答应的日常小事做好。 |
| 当前配偶同行 | festival.year_end_prayer.text.tachibana_yuma.married | 我们的故事明年还可以接着写。不是每天都有大事件，也有我想早点回来讲给你听的小事。 |

### 榊怜司｜`npc.sakaki_reiji`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.sakaki_reiji.pre | 我的愿望不打算写成出门次数。想做的事有在外面的，也有只想在自己地方慢慢做的。 |
| 活动后 | festival.year_end_prayer.text.sakaki_reiji.post | 人都安静下来的那一段挺好。来参加一次，也不用就此立志每晚都热热闹闹。 |
| 普通／好友同行 | festival.year_end_prayer.text.sakaki_reiji.friend | 不想念愿望就别念。坐着聊聊也行，别让一个节日又变成轮流发言。 |
| 真实交往同行 | festival.year_end_prayer.text.sakaki_reiji.dating | 我想把来年的一些时间留给你。不是每次都出门，也不是要你一直陪在屋里。 |
| 当前配偶同行 | festival.year_end_prayer.text.sakaki_reiji.married | 我想让咱们都能自在地做喜欢的事。一起待着的时候，不需要谁把自己改成另一种人。 |

### 片山辰夫｜`npc.katayama_tatsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.katayama_tatsuo.pre | 年末的愿望要不要念得有气势？文已经看过来了。好，我先安安静静写在纸上。 |
| 活动后 | festival.year_end_prayer.text.katayama_tatsuo.post | 钟声后面不该再接我的谢幕词。我忍住了，这件事也可以记个小小的功劳吧？ |

### 片山文｜`npc.katayama_fumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.katayama_fumi.pre | 签上写什么我会看，但不让它替我决定赢不赢。明年要玩，还是认真按规则来。 |
| 活动后 | festival.year_end_prayer.text.katayama_fumi.post | 今天不比谁的愿望更漂亮。要比也得先说规则，这种事就算了。 |

### 佐伯史郎｜`npc.saeki_shiro`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.saeki_shiro.pre | 我想给明年的记录留些空白。有的东西还没弄清，写不知道比先补个答案可靠。 |
| 活动后 | festival.year_end_prayer.text.saeki_shiro.post | 听人讲期待很有意思，不过愿望不是证据。想做什么，和已经发生什么，得分开记。 |

### 南条律｜`npc.nanjo_ritsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.nanjo_ritsu.pre | 我想写一件研究以外的事。不是研究不重要，是我的日子也不只有记录本这几页。 |
| 活动后 | festival.year_end_prayer.text.nanjo_ritsu.post | 刚才想到了好几条，最后还是留下最想说的一条。省掉的部分，不代表不重要。 |
| 普通／好友同行 | festival.year_end_prayer.text.nanjo_ritsu.friend | 你想说愿望，我就先不分析能不能实现。听完整了，才知道你是在期待什么。 |
| 真实交往同行 | festival.year_end_prayer.text.nanjo_ritsu.dating | 我想和你多留些不用记录的时间。说是这样说，记住你的话这件事，我还是愿意认真做。 |
| 当前配偶同行 | festival.year_end_prayer.text.nanjo_ritsu.married | 我们的日子不能只记做完了多少。我还想留下一些一起笑过的原因，普通的也算。 |

### 浦田岩男｜`npc.urata_iwao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.urata_iwao.pre | 明年想修的东西可以列，替别人做决定却不能顺手列进去。这条我也得提醒自己。 |
| 活动后 | festival.year_end_prayer.text.urata_iwao.post | 有些事先问明白再动手，反而省掉后面重做。愿望写得慢一点，我不着急。 |

### 浦田实｜`npc.urata_minoru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.urata_minoru.pre | 我的来年愿望可能和菜苗有关。住在海边不必每年都许一个出海的大愿望吧。 |
| 活动后 | festival.year_end_prayer.text.urata_minoru.post | 今晚没把喜欢的事说成玩笑，倒觉得轻松。普通的小期待，也能认真留着。 |

### 高桥由纪｜`npc.takahashi_yuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.takahashi_yuki.pre | 愿签放在哪里，牌上都有说明。内容长短不一，没必要为了整齐写成一样多。 |
| 活动后 | festival.year_end_prayer.text.takahashi_yuki.post | 安排收好了，我也有自己的时间。你想聊来年的小事，我这会儿不用记成名单。 |

### 高桥修｜`npc.takahashi_osamu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.takahashi_osamu.pre | 我的愿望里有少忙一点，也有好好做完几件事。听着不矛盾，排得别太满就行。 |
| 活动后 | festival.year_end_prayer.text.takahashi_osamu.post | 签不长，想的时间倒不短。现在想好了就先放着，不必今晚连第一步都赶出来。 |

### 三枝登志｜`npc.saegusa_toshi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.saegusa_toshi.pre | 我想写的事自己挑。需要人陪会开口，别因为我年纪大，就把愿望全换成坐着歇。 |
| 活动后 | festival.year_end_prayer.text.saegusa_toshi.post | 今晚我想坐的时候坐，想说的时候说。愿望也是这样，听听意见，还是自己拿主意。 |

### 三枝航｜`npc.saegusa_wataru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.saegusa_wataru.pre | 我会问姨母想做什么，也想留一句给自己。关心别人，不等于那张纸只能写别人的事。 |
| 活动后 | festival.year_end_prayer.text.saegusa_wataru.post | 今天听完她怎么想，我省下不少替她担心的猜测。自己的那件事，也该好好留着。 |

### 野村圭介｜`npc.nomura_keisuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.nomura_keisuke.pre | 我想多留些一起做小事的时间。先写自己真能争取的，不拿昂贵东西替我许愿。 |
| 活动后 | festival.year_end_prayer.text.nomura_keisuke.post | 今晚陪家里人在这里坐过，没买什么，也记得住。来年想有更多这种普通时候。 |

### 野村美穗｜`npc.nomura_miho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.nomura_miho.pre | 我过年的习惯有些不同，想保留一点，也想参加这里的热闹。不用选哪边才算自己人。 |
| 活动后 | festival.year_end_prayer.text.nomura_miho.post | 愿望不用照着邻座写。来到同一个节日，也可以各自带着不同的想念。 |

### 野村桃｜`npc.nomura_momo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.nomura_momo.pre | 我想写认识更多小动物，可不能都说要带回家。我先想想，自己能怎样好好看它们。 |
| 活动后 | festival.year_end_prayer.text.nomura_momo.post | 愿望很多，纸没那么大。我留了空白，回去还能想，不急着每件都答应下来。 |

### 久野朔｜`npc.kuno_saku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.year_end_prayer.text.kuno_saku.pre | 我想写的没几句。明年想去看看，具体去哪里，等条件合适了再定。 |
| 活动后 | festival.year_end_prayer.text.kuno_saku.post | 记住自己看见过什么就行。没走完的路还在，不必今晚把它全画满。 |
| 普通／好友同行 | festival.year_end_prayer.text.kuno_saku.friend | 想好就写，没想好就留着。我可以陪你等一会儿，不赶着替你想答案。 |
| 真实交往同行 | festival.year_end_prayer.text.kuno_saku.dating | 来年想独自去看的地方还是有。也有一些时刻，我很想让你在旁边。 |
| 当前配偶同行 | festival.year_end_prayer.text.kuno_saku.married | 我们各自会看见不同的东西，回来说给对方听。我想把这样的日子接着过下去。 |

新增166条：56×2条前后对白＋18×3条同行分支。旧主持、规则、胜负、两态和少数人物专属节点仍按各自硬条件调用，不由新基础句代替。


# V1.2 年度扩展

## 岁末祈福祭

### B套：留白年笺

候选入口：`festival.year_end_prayer.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“今年添了几种年笺纸样。选一种或留白都好，不必在这里把愿望说出来。”

**本段岗位**：主持朝仓正臣；图板/道具协助：高桥由纪。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 横线、圆点、素面三种纸样缓缓展开，纸上没有NPC愿望。
2. 镜头在空白纸面与灯光之间停留，留一个安静停顿。
3. 玩家选纸样；愿望仍去原祈愿入口自选，留白不扣任何奖励。

| 选择 | 确认反馈 |
|---|---|
| 横线 | 横线年笺样式记入年度页。 |
| 圆点 | 圆点年笺样式记入年度页。 |
| 素面 | 素面年笺样式记入年度页。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“纸样记下了。祈愿和听钟照常，也可以到此为止，按自己的时候回去。”

**预告邮件附文**：今年可选三种留白年笺纸样；不必公开愿望，听钟不自动结束当天或跨年。
### C套：灯影书签

候选入口：`festival.year_end_prayer.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“灯前这几张书签，折一下便有不同影子。只是纸的趣味，喜欢便留个样式。”

**本段岗位**：主持朝仓正臣；图板/道具协助：高桥由纪。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 叶形、弧形、方形纸书签在稳定柔光前展示。
2. 纸片折角改变投影，操作过程可见，不暗示神明显灵。
3. 玩家选纪念纹样；只写年度记录，不生成持有道具，不影响年签。

| 选择 | 确认反馈 |
|---|---|
| 叶形 | 叶形书签图记入年度页。 |
| 弧形 | 弧形书签图记入年度页。 |
| 方形 | 方形书签图记入年度页。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“书签的样式已留好。想写愿签、听钟或歇一会儿，都不必赶着做完。”

**预告邮件附文**：今年添了灯影书签演示，可选三种纪念样式；不影响祈愿、年签和年度评价。

### 56人年度主题对白

B/C句均用于已公布主题、核心开始前；不要求恋爱，不消耗每日普通交谈次数。

| 人物 | B套 | C套 |
|---|---|---|
| 朝仓正臣 | 横线、圆点、素面，年笺都可以选。若留白也不必解释，我想让今年这段安静真正留给每个人。 | 纸书签折光，我想先看方形那张，边角简单。喜欢一种光影就够了，不用从里面找我的祝词。 |
| 朝仓直央 | 三种年笺若都能写也能不写，选择便清楚了。我偏素面，至少不会让横线替我规定一句话有多长。 | 叶形、弧形、方形，我可以各说一个优点。不过我自己想留弧形，不打算把偏爱包装成最稳妥的建议。 |
| 朝仓千夏 | 圆点年笺看着像藏着一堆小句号，写到哪儿都能收尾！放心，我不会凑过去数别人写了几句。 | 方形书签折出光，会不会一下显得很神气？只是纸的把戏啦，我想看，可没打算替它编一句神谕。 |
| 久世守一 | 素面好，什么都不写，也不用和横线商量。年笺留白，可不等于老头子这一年没话可说。 | 叶形的纸书签，我想看看。若折出来的光像点心，那是我饿了，别急着把它记作天意。 |
| 久世小澄 | 我偏素面。想写的时候再写，不想写就让纸空着，没必要为了让人安心，交出一段解释。 | 叶形折光我有兴趣，纸上的边缘会变得怎样，值得看。只是喜欢这个小机关，不替它找神秘来历。 |
| 藤野宗平 | 年笺有三种，我这回想选横线，省得标题一大就没了正文的位置。留白也好，通知上得写清楚。 | 方形书签很稳当，我有点偏它。不过纪念纹样不评村庄气象，大家不必跟着村长选同一种。 |
| 藤野春枝 | 圆点那张我想看看，小小的，不催着人写满。我若留白，就是这会儿想留白，没藏什么谜语。 | 我喜欢弧形的名字，像一句话还留着笑意。等折光演示开始，再看看是不是我想的那样。 |
| 松原恒介 | 年笺留白也能留下，不算白费一张纸。哪天翻到它，记得当时没想好怎么写，也是一件实在事。 | 书签选图样，不是给店里添货。我想看方形折光，普通一张纸能有这种变化，材料用得有意思。 |
| 松原纪子 | 我想选圆点，空处多少自己定。家里谁想写什么，让他们慢慢说，我不抢着把后半句补完。 | 弧形我挺喜欢，做纪念看着轻巧。不过这是我的选择，不用顺便替家里每个人也定好。 |
| 松原晴人 | 横线年笺适合提醒我一句别说太满。写几句真想说的就够，漂亮开场可以省下来当聊天用。 | 叶形听起来就好夸，不过这回我先看再说。万一方形折出来更有意思，可别说我临时改了推介。 |
| 松原莉央 | 我想选圆点，只因为图样顺眼。年笺又不是盘点表，不需要每个空白都安排一项来年任务。 | 弧形好看，我先偏它。纪念纹样不用附上实用报告，别看我会算账，就觉得这也要算个值不值。 |
| 松原叶太 | 素面够大，可以放好多想法！不过不全写出来也行，有些还没编完，我不想被大家催着讲结尾。 | 叶形书签一折就有光？我要看！不是会发法术的叶子，我知道，是灯照着纸的样子变了。 |
| 花井庄吾 | 横线年笺让我想到菜单，可今天不必列得满满的。我想写的先记一点，剩下的慢慢过日子再说。 | 弧形让我想到碗边，我自己这个联想有点离不开吃的。先看折光演示，没准还会想到别的。 |
| 花井佳乃 | 圆点年笺看着热闹，我喜欢。别人的字就不凑过去看了，愿意聊什么，他们自己会来开口。 | 三种书签纹样里，我先偏叶形。选得和谁一样，也不能说明两人有什么，最多说明眼光碰巧一样。 |
| 花井结衣 | 圆点像撒了一点小糖粒，不过纸不能吃，我知道。我想看看这种年笺，空着也有轻轻快快的样子。 | 弧形的光会不会像勺子边？说出来又像吃饭了。可我真的想看纸怎么折，今天也能认真看纸。 |
| 花井悠 | 横线能帮我把字写齐，圆点又挺好看。我想先看展示再选，不因为想显得成熟就一定挑最规矩的。 | 叶形书签我想看，细的那一头折起来会怎样？纪念图能留下形状，就不用把每道光都画准。 |
| 水泽修吾 | 我会选素面，容得下短话，也容得下不写。不是每个安静的时候，都需要有人补一个结论。 | 方形折光听着简单，我倒想看它怎样变化。这回不用找实用价值，能让我专心看一会儿就够了。 |
| 水泽奈绪 | 圆点年笺很有意思，想起哪件事就写哪件，不必照着人生进度排顺序。我想先留一点空地方。 | 我想看弧形书签，折过以后线条会不会变得不同？新东西不一定很大，一张纸也够我好奇。 |
| 水泽透 | 素面省事。写下去的字不会替人把事做成，空着也不会少掉什么，别给纸添不存在的功能。 | 看折光可以，问它预示什么就免了。我想留方形，形状简单，不代表演示就能随便做。 |
| 柏木信彦 | 横线能让人写得整齐，却不是每个人都需要。我自己想选它，也想让不用横线的人自在留白。 | 方形的折光我想看，尤其是变亮之前那一下。如果介绍能把过程说清，就不必靠神秘显得有趣。 |
| 柏木美纪 | 素面像还没开头的故事，我喜欢它留着的余地。今天若不写，也不用急着替这一页补结尾。 | 叶形书签容易让我想到一段小故事，但演示本身也值得看。我先看光怎么走，不抢着替纸说话。 |
| 柏木纱穗 | 圆点之间的空隙可以自己安排，我想选这种。你会选哪张？嗯，内容不说也行，我只是想猜猜纸样。 | 三种书签形状都公布了，我更在意实际折起来的变化。你喜欢哪一种，可以说；没想好也不急着答。 |
| 柏木铃 | 素面不是真的什么都没有吧？没写的地方也能放我还没画好的屋子，我想选这一张。 | 我想看叶形那张，折过去后，光会不会像躲到纸背面了？是看不见，不是真的跑进另一个世界。 |
| 黑川源藏 | 横线那张合我习惯，话写清楚就行。别人的愿望不归我检查，留白也不能说人家不认真。 | 方形纸书签我想看，折得利落，边上的光应该也清楚。小手艺值得认真，不用吹成稀罕本事。 |
| 黑川铃音 | 我想看看圆点年笺，写少一点应该也不会显得空。我有想说的话，但不需要今晚就全部写好。 | 叶形书签的细边怎样接住光，我想看清楚。喜欢这个样子就可以，不必马上把它变成作品计划。 |
| 片桐岳 | 横线那张我想选，写起来不容易越写越斜。至于写多少，先别催我列一大串非赢不可的目标！ | 方形看着利落，我先押它——不对，没比赛，只是喜欢。折光演示我打算认真看，细活也有劲。 |
| 森田哲夫 | 横线适合我，几句话写明白。写不出的先空着，纸上的安排还得回到日子里慢慢做。 | 方形我想看。边角简单，折一下怎么变光，反而容易看清手上的讲究，不用额外装饰太多。 |
| 森田文枝 | 我喜欢圆点，不用沿着一条线往下写。想留空也留空，哪怕旁边有人写得满满当当。 | 弧形我先选在心里，看着应当舒展。要是演示出来另一个更漂亮，我也能大方改主意。 |
| 森田真帆 | 素面吧，想法来了可以换个位置写。不过今天不替谁填计划，有什么想做的，也得本人点头。 | 叶形折光我想看，边缘弯一点，光就可能不一样。先过眼瘾，别一听我有兴趣就催我做成木头的。 |
| 滨野庄吉 | 横线年笺能提醒我别把一句话拉得太长。真要写回忆，就写记得清楚的，不给它添一场大风浪。 | 弧形让我想到船边，不过只是形状像。我想看今年的纸上小演示，不拿一束光证明海上的旧故事。 |
| 滨野凑 | 我想留素面，写不写等当时再说。过一年已经做了不少决定，这张纸可以晚一点拿定主意。 | 弧形看着慢悠悠的，我有兴趣。折光只是一小段，也正好让我停着看，不用另外赶个什么成果。 |
| 滨野小凪 | 圆点是花纹，不是要求写几条，对吧？那我可以只写自己确定的一件，不为了凑点数再添。 | 叶形、弧形、方形，我想先数清是哪处折了。不问它许什么愿，只想知道眼前的光怎么变样。 |
| 早濑诚一 | 年笺留白既然是允许的，就不该再追问人为什么没写。我会选横线，方便我把话写清楚。 | 折光演示会让形状看起来变化，但纸还是纸。我想看方形那段，具体变化比猜寓意有意思。 |
| 早濑梓 | 圆点年笺像撒了小种子，不过不能保证它们长成愿望。我想看看，写不出时还可以欣赏那些点点。 | 叶形书签我有点偏爱，可弧形说不定像奇怪的新叶。我等着看，不急着给每个形状安好名字。 |
| 早濑树 | 素面看起来好留自己的位置。我可能写一点，也可能先不写，不用装作已经把下一年全想好了。 | 我想看叶形折光，普通纸也有能认真观察的东西。选纪念样式不用比谁看得多，倒能慢慢来。 |
| 田所仁 | 横线年笺挺合适，写收成时能把话收住点。我想记的也不光是大的好的，一年总有不同的事。 | 我先偏叶形，看着亲切。不过它只是纪念纹样，不替田里做事，来年怎样还得一天天过。 |
| 田所澄江 | 圆点看着轻快，我想选它。有些心里话不想写得像做事清单，留一处没字的也很好。 | 弧形书签我想看。等灯照过去那一下，大概会挺好看，不必非给它配一句夸张的广播台词。 |
| 田所日和 | 我想选横线，写得有劲也不能把字挤出边去。愿望可不是赛程表，不用每一项都分个胜负。 | 叶形我喜欢，可别说选它就能让我比赛更顺。那得靠平时练，今晚我就单纯看看纸和光。 |
| 织部沙耶 | 素面最合我这会儿的兴致。空白本身也好看，不用为了证明过得充实，把每个角落写满。 | 弧形书签听起来很舒服，我想看边缘的光。漂亮就是值得选的理由，不需要另外保证什么好运。 |
| 织部杏 | 圆点年笺我有兴趣，拿到手不一定马上写。我知道节目怎么安排，可不知道谁该许什么愿，也不装懂。 | 我想看叶形的折光。这件事就让纸和灯自己好看，不必来问我是不是藏着什么神秘的解释。 |
| 橘悠真 | 素面年笺可以写冒险开篇，也可以一句不写。放心，我不会把空白认作等待接下的秘密任务。 | 叶形书签像一道小小的光线徽记！只是我觉得像，节目没有魔法设定。我挺想看它折起来的样子。 |
| 榊怜司 | 素面就行。安静段要是能真的安静，我会喜欢；别一边说可以留白，一边挨个追问感想。 | 我想看方形，少几道边也不一定少变化。折光若好看，拿来编戏或许有意思，不过今天不答应开工。 |
| 片山辰夫 | 横线能管住我的字，未必管得住我的开场白，哈哈。安静段我知道，到了那时就把话收住。 | 叶形折光自带一点登场样子，我想看。纸和灯就能成戏，倒不需要编个神明替它撑场面。 |
| 片山文 | 三种年笺不分高下，我选圆点。有人写一整页，有人一字不写，都不用拉来比谁过得好。 | 方形干脆，我想留它的样子。折光演示又不是猜谜，没猜中下一步也不用替我留面子。 |
| 佐伯史郎 | 素面年笺很合适，有些事情确实暂时不知道。我会把没想清的留着，不用愿望把未知填成结论。 | 三种纸书签只是不同形状，光的变化有趣，但不提供神意的证据。我想看弧形，先享受这个演示。 |
| 南条律 | 横线让我容易把字排好，可年笺不是观察表，未知也不用标齐。我想选它，然后只写确实想写的。 | 我对叶形折光有兴趣，想看看折前折后的差别。纪念纹样只是个人选择，不能据此推断来年怎样。 |
| 浦田岩男 | 我偏横线，想说的几件事能摆得清楚。若有一行空着，就先留着，不为了整齐把话编满。 | 方形纸折出不同的光，我想看这个。平常见木片多，换成纸，也有值得停下来看一会儿的讲究。 |
| 浦田实 | 圆点年笺像许多还没长大的小叶芽，不过只是我的想象。我想挑它，至于写什么可以慢一点。 | 叶形当然会让我多看两眼。住在海边也能喜欢叶子嘛，这次不必先拿这个开自己的玩笑。 |
| 高桥由纪 | 年笺三种任选，写与留白都算完整参与。我自己偏素面，今晚不需要再为每段空白编一条用途。 | 方形折光我想看，规则已经说明白，剩下可以只管欣赏。选择图样不列成绩，也不另算谁更认真。 |
| 高桥修 | 素面省去琢磨怎么对齐，不过我也可能一字不写。省事不是没过好这一年，纸也不负责给我评分。 | 方形看着最省笔画，折起来未必最省心。我想看演示，看看这次我的省力判断准不准。 |
| 三枝登志 | 我想要圆点，写几句由我自己定。留白不是忘了，也不是不愿过节，别替我着急找原因。 | 叶形书签我想看，细处有什么变化，我自己能慢慢瞧。若需要帮忙，我会开口，不用先替我选好。 |
| 三枝航 | 我想选横线，但不把姨母的安排抄满一页。自己的事情也值得想，哪怕这会儿还没决定要写什么。 | 弧形我有兴趣，想看看折光时它的边怎么变。姨母选什么由她定，我也能留下自己喜欢的一种。 |
| 野村圭介 | 横线让我比较容易写清楚，写少一点也没事。有些想做的事还没安排好，我不想先写得太满。 | 方形书签让我想起做小东西时最普通的纸片。我想看看它如何变光，简单材料也能留住一点意思。 |
| 野村美穗 | 我偏素面，不必把这一年的想念分成这边和那边两栏。愿意写哪个就写哪个，也可以都先放在心里。 | 弧形我想看，选个图样不需要认清它属于哪里。今晚喜欢这一段光，就能成为自己的纪念。 |
| 野村桃 | 圆点年笺像有好多小脚印，但谁也不用按着它走，对吗？我想留一点空白给还没想好的事。 | 叶形书签会不会在光里像轻轻卷起来？我想看，不用真的摘一片叶子来跟它比谁更漂亮。 |
| 久野朔 | 素面好。想写的写清楚，不确定的留着，这里不用画完整路线，也不用把别人的事情记上去。 | 我想看弧形的折光，边缘往哪里偏，应该很清楚。只是今晚的小节目，不需要由它说明未来。 |


## 个人剧情挂接

每条只在原事件真实完成、当前关系合格且玩家主动选择回顾时调用；细节条件见10号文件与JSON。

| 人物 | 原事件ID | 事件 | 当前关系要求 | 对白 |
|---|---|---|---|---|
| 朝仓正臣 | npc.asakura_masaomi.heart_06 | 准许说不知道 | 不限当前关系 | 你问起旧事，我还记得守一说记录不够的那次。今晚听钟、写愿都好；来历说不准的，我不能为了讲得圆满补一句。 |
| 朝仓直央 | npc.asakura_nao.heart_08 | 被父亲看穿 | 不限当前关系 | 正经场合一多，我就会想起父亲那句“你不想去？”我绕了那么多话，被他一句拆完。如今想起来，棋输了也没那么快。 |
| 朝仓直央 | npc.asakura_nao.heart_20 | 下一局不看旧答案 | 该NPC为当前配偶 | 岁末总让人想翻旧记录。那回重看棋谱，我记得住落子，偏把旁边的闲话记错了；幸好有你纠正，不然我的记性真要称王。 |
| 朝仓千夏 | npc.asakura_chinatsu.heart_14 | 还没藏就说漏了 | 当前与该NPC交往或已婚 | 岁末的心愿可以藏着，我的惊喜可没藏住过那一回。礼物还在杏那里，话先从我嘴里跑完了，后来直接给你，反倒省了演技。 |
| 久世守一 | npc.kuze_moriichi.heart_04 | 同一句话的两种记法 | 不限当前关系 | 岁末讲旧事，最怕讲着讲着就只准有一种记法。那回两个人记得不同，我请你两种都留下；老头子的年纪，也不能替证据盖章。 |
| 久世小澄 | npc.kuze_kozumi.heart_14 | 守庙和回家 | 当前与该NPC交往或已婚 | 爷爷送那盏旧灯时，没有要我选舍下哪一边。那次把守庙和自己的生活放在一起谈，我说的都是实话，不是客气话。 |
| 藤野宗平 | npc.fujino_sohei.heart_06 | 给老友办得太体面 | 不限当前关系 | 守一那句“还要剪彩吗”，我现在想起仍有点脸热。普通一件事，被我办得太体面。岁末的仪式再郑重，也不能事事都往上套。 |
| 藤野春枝 | npc.fujino_harue.heart_06 | 不能转告的事 | 不限当前关系 | 有些话像今晚的愿签，不必摊给别人看。那回朋友的烦心事，我没代她说；后来由她自己开口，你也听得更明白。 |
| 松原晴人 | npc.matsubara_haruto.heart_10 | 准时的普通小事 | 不限当前关系 | 岁末回想起来，我挺喜欢那次按时赴约的小制作。没另藏惊喜，也没临时弄个大场面，答应的事照常做完，居然比夸奖还实在。 |
| 松原晴人 | npc.matsubara_haruto.heart_20 | 给普通日子留个名字 | 该NPC为当前配偶 | 给一年取个名字挺难，我就想到咱们那回给普通一天留半句话。没必要拿最好听的盖住你的那半句，合在一起，才知道说的是哪一天。 |
| 松原莉央 | npc.matsubara_rio.heart_16 | 盒子不是用来算账的 | 该NPC为当前配偶 | 岁末整理纪念，让我想到家里那只盒子。票据归票据，舍不得的纸归舍不得；那张折得不漂亮的，我也没拿新纸替掉。 |
| 松原莉央 | npc.matsubara_rio.heart_20 | 不等值的交换 | 该NPC为当前配偶 | 岁末选纪念，我就想到咱们交换那两件不成套的小物。值多少钱很容易比，为什么偏选这一件，得坐下来问才知道。那回问得值得。 |
| 松原叶太 | npc.matsubara_yota.heart_10 | 队长也能留空白 | 不限当前关系 | 一年要留几页纪念，我就想起给你看的观察本。队名很大，没认出的地方空着。那些空格不是忘写，是留给以后真的发现！ |
| 花井佳乃 | npc.hanai_kano.heart_06 | 牌子先别写名字 | 不限当前关系 | 愿签上的事得让本人说，我想起差点给杏写错祝贺牌那回，还是会笑自己。她明明只办成普通工作，我却把热闹猜到别处去了。 |
| 水泽奈绪 | npc.mizusawa_nao.heart_10 | 只想给你听一段 | 不限当前关系 | 那段练好的小节，我给你听时还是错了一拍，可我没有重来。岁末一想，这件小事居然记得很清楚。后面还有想学的，倒也不用今晚全写进计划。 |
| 水泽透 | npc.mizusawa_toru.heart_10 | 留下来的一个零件 | 不限当前关系 | 那件旧物不能继续用了，原因我能讲清，舍不得却没法一起修掉。后来和你说起自己的失落，倒没那么急着找答案。岁末收旧东西，也不用件件都得有个好结局。 |
| 水泽透 | npc.mizusawa_toru.heart_18 | 留哪一段由我们选 | 该NPC为当前配偶 | 一起整理录音那回，我先按音质挑，后来我们逐段听过，才谈留哪些。清楚不等于值得留。岁末收东西，也不必比谁存得多。 |
| 柏木信彦 | npc.kashiwagi_nobuhiko.heart_08 | 没有查到的那一页 | 不限当前关系 | 那一页资料，我和美纪翻过也没找全答案。岁末回头看，记得自己承认不知道，倒比记住一句顺口话踏实。 |
| 柏木纱穗 | npc.kashiwagi_saho.heart_20 | 信封里不放标准答案 | 该NPC为当前配偶 | 我们装进信封的两张题卡，你选那张的理由，我未必全懂。岁末整理起来，我还是很在意这份收藏，也愿意给没说完的意思留着位置。 |
| 黑川铃音 | npc.kurokawa_suzune.heart_08 | 她自己的打算 | 不限当前关系 | 和父亲讲出自己的打算那天，我确实很不安。岁末再想起，最清楚的还是那句话终于由我自己说了出来。 |
| 黑川铃音 | npc.kurokawa_suzune.heart_20 | 下一本一起挑 | 该NPC为当前配偶 | 我做的那一对书签，还让我记得我们怎样挑下一本书。岁末想留住的，不只有完成了多少事，也有你说喜欢另一种故事的时候。 |
| 森田文枝 | npc.morita_fumie.heart_04 | 旧照片的另一面 | 不限当前关系 | 旧照片里那段生活，有我喜欢的，也有不喜欢的。岁末翻旧事，我不想给每次来去都判个成败，照片装不下那么简单的结论。 |
| 森田文枝 | npc.morita_fumie.heart_10 | 今天过得挺好 | 不限当前关系 | 真帆问我有没有遗憾，我没说一件都没有。跟你做完那点日常小工时，我说眼下过得好，也是真话，两句可以一起留到岁末。 |
| 滨野小凪 | npc.hamano_konagi.heart_06 | 想寄但没画好的信 | 不限当前关系 | 给爸爸妈妈那封信，后来写进了普通小事，没等画变得最完美。岁末想写的话也很多，我可以先写今天真的想到的一件。 |
| 滨野小凪 | npc.hamano_konagi.heart_10 | 父母也会找不到东西 | 不限当前关系 | 爸爸妈妈回信里也会找不到东西，我读着直笑，自己还丢过图呢。岁末写信不用只报做得好的事，普通一天也能写满。 |
| 田所仁 | npc.tadokoro_jin.heart_08 | 值得讲的坏年份 | 不限当前关系 | 跟你讲那季不顺的时候，我原想跳过去，后来连误判也说了。岁末记一年，总不能只给自己挑那几筐最漂亮的留下。 |
| 田所澄江 | npc.tadokoro_sumie.heart_08 | 那天到底是谁先回头 | 不限当前关系 | 说到谁先回头，我和仁各记各的，越讲越对不上。岁末回想，我倒还记得说给他听的那句问候，别的先让他得意一会儿。 |
| 织部杏 | npc.oribe_anzu.heart_02 | 她也会说不知道 | 不限当前关系 | 岁末有人问得郑重，我也不能把不知道的事说得像答案。你见过我差点那样做，最后讲清了自己知道哪部分；今天也一样。 |
| 织部杏 | npc.oribe_anzu.heart_08 | 先给自己留一份 | 不限当前关系 | 看这边忙起来，我会想起自己把休息用品分完，才发现没留一份。后来由纪把工作人员也列进去，我按规则领自己的，没什么不好意思的。 |
| 橘悠真 | npc.tachibana_yuma.heart_06 | 这张卡没有任务 | 不限当前关系 | 年笺让我想起给你的那张图卡，背面没有任务，只有一件想告诉你的小事。那天我直接说想见面，竟比讲一大段冒险还费勇气。 |
| 橘悠真 | npc.tachibana_yuma.heart_08 | 一件很普通却不能丢的东西 | 不限当前关系 | 岁末回想起来，那件漏交的小物并没有因为普通就少让人等一次。那时你陪我说明，怜司帮核记录，该收尾的仍归我，不能换个响亮名字就算了。 |
| 橘悠真 | npc.tachibana_yuma.heart_10 | 没有惊天秘密的送达 | 不限当前关系 | 有件小交付终于送到时，我没有揭晓什么惊天秘密，照样高兴。今天回望一年，也想给那样的普通完成留个位置，别人等的东西本就重要。 |
| 橘悠真 | npc.tachibana_yuma.heart_14 | 这次当面交给你 | 当前与该NPC交往或已婚 | 年笺写好也不用立刻得到答复。我交给你那张卡之前，来回折了好几次，最后还是当面递过去；你可以慢慢看，这件事不是交付回执。 |
| 橘悠真 | npc.tachibana_yuma.heart_20 | 日常也可以写续集 | 该NPC为当前配偶 | 给这一年留记录，我会想起咱们写的那张日常冒险纸。有件不顺的事被我写得太漂亮，你指出来后补回真结尾，反倒更好笑了。 |
| 榊怜司 | npc.sakaki_reiji.heart_08 | 不是闲着就可以 | 不限当前关系 | 岁末会有人问有没有空，我宁愿先把自己的安排说清。悠真那回替我答应帮忙，我们后来讲明白了：人在家里，不等于等着别人派事。 |
| 佐伯史郎 | npc.saeki_shiro.heart_06 | 旧盒子没有给出答案 | 不限当前关系 | 那份旧标本相关文字，我和守一看过也没能确认样本经历。岁末在这里想起它，仍只能说不知道，不能拿祭礼替那处空白添个答案。 |
| 佐伯史郎 | npc.saeki_shiro.heart_10 | 留白的一栏 | 不限当前关系 | 留白年末也不必补满。我和律整理资料时，未知那一栏就是明确空着的；看到它，我反而记得还有什么值得慢慢观察。 |
| 高桥由纪 | npc.takahashi_yuki.heart_02 | 没有名字的帮忙人 | 不限当前关系 | 看到节日分工，我会想起那次漏了临时帮忙者的名单。咱们逐个问清了，人站在旁边不等于愿意接活，名字也不该到收尾时才想起。 |
| 高桥由纪 | npc.takahashi_yuki.heart_04 | 同样一份并不方便 | 不限当前关系 | 那回千夏和杏拿到同样安排，做起来却不是一样方便。我和她们把原因讲清才调整；过节再忙，也不能用表上整齐代替听具体需要。 |
| 高桥由纪 | npc.takahashi_yuki.heart_06 | 哥哥不是临时工 | 不限当前关系 | 岁末杂事多，我会想起和哥哥谈分工那回。有些能顺手帮，有些得先问，他有自己的安排；同住也不能把回家的路当临时派工处。 |
| 高桥由纪 | npc.takahashi_yuki.heart_08 | 说得出口的例外 | 不限当前关系 | 节日有规则，也可以把疑问讲出来。那回我向宫司说明一个例外的依据，并接受别人问，记得吗？理由说得清，才不是悄悄给谁方便。 |
| 高桥修 | npc.takahashi_osamu.heart_04 | 今天轮到谁就谁做 | 不限当前关系 | 岁末说分工，我会想起自己拖那项家务。由纪指出来，我做完自己那份，再一起商量省事办法；先把活推给妹妹，那可不叫省事。 |
| 高桥修 | npc.takahashi_osamu.heart_06 | 我现在这样就可以 | 不限当前关系 | 来年怎么过，总有人热心替我打算。你听过我婉拒那项安排，我也说清现在有取舍，却确实喜欢；今晚不需要为了年末再换个答案。 |
| 三枝登志 | npc.saegusa_toshi.heart_08 | 想做的留给她做 | 不限当前关系 | 岁末总有想整理的小东西，我会想起和航说分工那次。该帮的问清，喜欢亲手做的留给我；不是把一切都做完，日子才算照顾好了。 |
| 三枝航 | npc.saegusa_wataru.heart_02 | 写满别人事情的清单 | 不限当前关系 | 年末列事情，我会想到你看过的那张清单，几乎全是姨母的。问我自己想做什么时答不上来，聊起棋局却精神了；那一段我还记得。 |
| 三枝航 | npc.saegusa_wataru.heart_08 | 不是保证没有风险 | 不限当前关系 | 年末想替人安排时，我会记起和姨母谈那件普通活动。把能帮的说清，也听她需要什么，约好怎么沟通；剩下的过程不必由我包办。 |
| 野村美穗 | npc.nomura_miho.heart_02 | 不是第一次来的人 | 不限当前关系 | 节日规矩我也有熟悉的，记得那回别人又从头向我解释吗？我和你笑过几句，不是嫌新来的人多问，是住久了也想被认出来呀。 |
| 野村美穗 | npc.nomura_miho.heart_06 | 孩子问另一边的家 | 不限当前关系 | 岁末容易想起不同地方。桃问过家乡是不是比这里好，我说了喜欢的也说不方便的；你在旁边听着，那场聊天没必要选一个地方赢。 |
| 野村桃 | npc.nomura_momo.heart_06 | 答应以后要做什么 | 不限当前关系 | 写想做的事，我会想起爸爸和我谈照料那次。不是说喜欢就全做好了，我先参加已有的小事；可以一点点做，不用在纸上答应一大堆。 |
| 久野朔 | npc.kuno_saku.heart_10 | 留白是有原因的 | 不限当前关系 | 年笺有空白，我就想起整理个人记录那次。不确定的、不该公开的，我留着不写；和你共同喜欢的片刻另外记，不装成工作数据。 |
| 久野朔 | npc.kuno_saku.heart_20 | 留在边角的小图 | 该NPC为当前配偶 | 给一年留点记录，会想到咱们收纸时那幅边角小图。比例不准，记得的细节也不同，就都留下；私人记忆不用拿工作地图的标准重画。 |

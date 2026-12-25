# 百鬼夜行祭

`festival.autumn_night_parade`｜设计提案 V1.1，尚未接入引擎。

村民扮演妖怪的温暖夜游：看纸偶、戴面具、寻三盏灯。奇妙来自戏剧，不证明真实妖怪或神明现身。

## 1. 基本排期与全员出席

候选日期：autumn / 24；候选开放 18:00，报名截止 20:00，散场 22:00。日期时间均可改。主持：片山辰夫（`npc.katayama_tatsuo`）。

**56人全部到场，参加核心活动的只是子集。** 普通日程在节日开放期间由出席配置覆盖；恋爱、好感和职业不影响到场。未参与核心活动的NPC在观众区、休息区或自由交流区，不能只在名单中出现而实际缺席。

## 2. 可执行流程

| 步骤 | 玩家／NPC行为 | 完成与推进 |
|---|---|---|
| 集合 | 领活动纸面具；可不戴；阅读候选路线和随时退出方式。 | explicit_player_continue_or_subsystem_completion |
| 出发小戏 | 辰夫领队，怜司纸偶辅助；玩家可选择跟队或站在观众区。 | explicit_player_continue_or_subsystem_completion |
| 寻灯 | 沿候选路线找三盏有图案的灯；按提示选择对应图案，无倒计时追逐。 | explicit_player_continue_or_subsystem_completion |
| 会合 | 收齐三灯可交夜行卡；未齐也可直接前往收尾看戏。 | explicit_player_continue_or_subsystem_completion |
| 揭面谢幕 | 演员摘面具，短戏说明不过是村民排的节目；可保留未知的夜色氛围。 | explicit_player_continue_or_subsystem_completion |
| 送行 | 记寻灯完成或观赏参与，面具归活动收藏；不让玩家被迫走进未解锁地区。 | explicit_player_continue_or_subsystem_completion |

## 3. 玩法、判定与操作

1. 候选路线：集合锚点→公共步道灯A→月影竹林边缘灯B→返回通道灯C→收尾锚点；只定义顺序需求，不声明地名或距离已定。
2. 3盏灯分别匹配叶/月/波图案，交互显示提示并选3选1；错选只补提示，可重试，无惊吓、追赶或战斗。
3. 灯的发现顺序自由，集齐后手动提交；每灯以唯一ID去重。提示模式可显示方向标识，不降奖励。
4. 纸面具为活动外观层，不占装备、不加战斗属性；不影响玩家原发型或永久外观。
5. 参加夜行的儿童家庭团体走完整公共路线，若监护人不可用就留在集合观赏点；独行与成年同行均可，不强迫约会。
6. 队伍沿配置导引，不要求所有NPC实时跨图寻路；到达节点后按演出站位重组，玩家不会因此被自动传送到未知区域。

所有数值为本轮可测试提案；缺适配时不能把说明文字当成已有功能。操作以移动、互动、确认、取消为抽象动作，键位交给现有输入系统。

## 4. 观赏演出

| 片段 | 建议秒数 | 动作与镜头内容 |
|---|---|---|
| 纸伞怪出场 | 30 | 辰夫夸张迈步，被纸伞卡住衣袖，自己解开继续演。 |
| 灯影纸偶 | 40 | 布幕上的影子拉长又缩短；明确由村民操偶。 |
| 摘面与谢幕 | 30 | 熟悉面孔逐一亮相，队伍分流回到公共区域；没有怪物袭击。 |

演出可逐段跳过；所有镜头、动画、音频资源未绑定，实际画面仍待制作。正式事件内允许必要文字对白，普通村民间闲聊只用动作与表情。

## 5. 重点角色与关系

| NPC | 本场职责 |
|---|---|
| 柏木美纪 | 短戏讲述 |
| 橘悠真 | 领路志愿者 |
| 柏木纱穗 | 灯谜台 |
| 松原叶太 | 儿童寻灯团 |
| 柏木铃 | 灯画展示 |
| 野村桃 | 儿童寻灯团 |
| 久世小澄 | 观众或成年同行 |
| 榊怜司 | 纸偶场务 |
| 片山辰夫 | 主持人 |

其余角色全员在场，详见本章末56人出席表。儿童／青少年不进入恋爱或单独约会候选。已婚对象只对当前配偶说婚后句；不是按高心数判断。五组既定暧昧遵循原资料，进入玩家确认关系后转友情，不新增嫉妒系统。

## 6. 全部本场已写对白

| 稳定文本ID | 说话者 | 触发 | 硬条件 | 文本 |
|---|---|---|---|---|
| festival.autumn_night_parade.text.001 | 片山辰夫 | welcome | {} | 诸位观众，今晚纸伞怪带路！怕我加戏，就盯住路线牌。 |
| festival.autumn_night_parade.text.002 | 片山辰夫 | rules | {} | 三盏灯，顺序随意。答错还可以再试，谁也不会追你。 |
| festival.autumn_night_parade.text.003 | 片山辰夫 | start | {} | 小戏开场！留在原地看，也是一位好观众。 |
| festival.autumn_night_parade.text.004 | 片山辰夫 | result | {} | 灯卡收到了。你的这一段夜路，有自己的走法。 |
| festival.autumn_night_parade.text.005 | 片山辰夫 | close | {} | 面具摘下，名字还在。明年再来，我再想个出场步子。 |
| festival.autumn_night_parade.text.006 | 片山辰夫 | decline | {} | 不参加也没关系，随意看看。 |
| festival.autumn_night_parade.text.007 | 片山辰夫 | late | {} | 正式报名已经结束了。你还可以留下看后面的活动。 |
| festival.autumn_night_parade.text.008 | 片山辰夫 | repeat_year | {} | 今年也来了。规则在这里，先看一看再决定。 |
| festival.autumn_night_parade.text.009 | 系统 | leave_confirm | {} | 要结束这次节日活动吗？未完成的正式项目将按退出处理；已取得的结果和待领物会保留。 |
| festival.autumn_night_parade.text.010 | 系统 | skip_show_confirm | {} | 跳过这一段演出？不会替你选择亲密回应，也不会自动赢得比赛。 |
| festival.autumn_night_parade.text.012 | 片山辰夫 | pre | {} | 今晚我演纸伞怪。先说好，绊到衣袖也算戏里的一部分！ |
| festival.autumn_night_parade.text.013 | 片山辰夫 | post | {} | 面具一摘还是我。可刚才那一步，你记住了吧？ |
| festival.autumn_night_parade.text.014 | 柏木美纪 | pre | {} | 这是我们排的小故事，和真正的村史不是一回事。 |
| festival.autumn_night_parade.text.015 | 柏木美纪 | post | {} | 他们改了一个动作。我没替他们改回去，确实更好笑。 |
| festival.autumn_night_parade.text.016 | 橘悠真 | pre | {} | 夜行小队，出发！路线以这张牌为准，队长也不能乱加岔路。 |
| festival.autumn_night_parade.text.017 | 橘悠真 | post | {} | 任务完成。还有最后一件事——把借的面具放回对的箱子。 |
| festival.autumn_night_parade.text.018 | 柏木纱穗 | pre | {} | 你可以先看提示。规则就这三条，没有藏第四条。 |
| festival.autumn_night_parade.text.019 | 柏木纱穗 | post | {} | 你选的顺序和我想的不一样。我想听听你怎么想的。 |
| festival.autumn_night_parade.text.020 | 松原叶太 | post | {} | 三盏灯我都找到了！有一盏是桃先看见的，这也得写上。 |
| festival.autumn_night_parade.text.021 | 柏木铃 | pre | {} | 我的灯画是月亮，不一定要画得很圆。 |
| festival.autumn_night_parade.text.022 | 野村桃 | post | {} | 灯还是留在这里吧。明年大家也能看。 |
| festival.autumn_night_parade.text.023 | 久世小澄 | pre | {} | 我来看戏。别把我的面具也解释成什么古老秘密。 |
| festival.autumn_night_parade.text.024 | 榊怜司 | post | {} | 纸偶已经收了。剩下的影子是树，别给我加班。 |
| festival.autumn_night_parade.text.025 | 柏木纱穗 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.kashiwagi_saho", "required_context_tags": ["companion_present", "not_on_duty"]} | 一起找最后一盏？顺序由你选。 |
| festival.autumn_night_parade.text.026 | 柏木纱穗 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.kashiwagi_saho", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.kashiwagi_saho", "marriage_candidate": true, "adult": true} | 我想多留你一会儿。你还愿意一起走吗？ |
| festival.autumn_night_parade.text.027 | 柏木纱穗 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.kashiwagi_saho", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.kashiwagi_saho", "adult": true} | 回农场再说你最喜欢哪盏灯。我没准备标准答案。 |
| festival.autumn_night_parade.text.028 | 柏木纱穗 | decline_contact | {"companion_npc_id": "npc.kashiwagi_saho", "contact_response": "declined"} | 好，那就这样待着。 |
| festival.autumn_night_parade.text.029 | 久世小澄 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.kuze_kozumi", "required_context_tags": ["companion_present", "not_on_duty"]} | 同行就直说。这里可以慢慢走。 |
| festival.autumn_night_parade.text.030 | 久世小澄 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.kuze_kozumi", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.kuze_kozumi", "marriage_candidate": true, "adult": true} | 想牵手吗？我是问你，不是说这里有多可怕。 |
| festival.autumn_night_parade.text.031 | 久世小澄 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.kuze_kozumi", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.kuze_kozumi", "adult": true} | 回农场吧。庙里的事明天再忙，今晚先听你讲。 |
| festival.autumn_night_parade.text.032 | 久世小澄 | decline_contact | {"companion_npc_id": "npc.kuze_kozumi", "contact_response": "declined"} | 好，那就这样待着。 |

同行分支优先级：当前配偶→真实交往对象→普通／好友。基础同行分支已覆盖全部18名成年可婚者，见第14节；不能拿别人的恋人台词替换。牵手等邀请提供“接受／保持这样”两项；跳过或拒绝均不扣好感，只有接受分支写真实接触标记。

## 7. 奖励与年度重复

观看小戏或找到一灯：夜行纪念页；集齐三灯并提交：寻灯完成收藏印记；虚拟面具不转为战斗装备。

本轮默认金币、好感、战斗和生产加成均为0；奖励是纪念收藏提案。收藏登记ID不等于现有物品ID。未映射实体物品时不生成物品。首次与每年奖励账本分开，重复点击不重复发放；未领权益跨年保留。

## 8. 邮件预告

发件人：片山辰夫；前一游戏日早晨发送，同年只发一次。

> **百鬼夜行祭预告**
>
> {date_label}傍晚，村民们要扮成纸伞怪和各种小妖怪走一段路。{venue_label}集合，{cutoff_time}前可加入寻灯。路上有指引，不想戴面具、只想看戏也都可以。

日期、时间、场地由配置替换，未绑定时不可把占位符直接展示给玩家。修复状态在发送后变化时更新公告，最多追加一次迁场通知。

## 9. 神庙两态与候选地图

| 状态 | 场地规则 |
|---|---|
| ruined | 原候选场地，无惊蛰宫附加活动。 |
| fully_restored | 与荒废状态使用相同活动场地、路线、奖励；不强行加入惊蛰宫。 |

部分修复完全走荒废版本，不新增布置、站位或对白中间态。入口实例锁定场地版本。

| 候选功能空间 | 正式地图ID | 坐标 |
|---|---|---|
| 村庄公共集合区候选 | null | null |
| 公开步道候选 | null | null |
| 月影竹林边缘候选灯点 | null | null |
| 公共收尾区候选 | null | null |

候选路线键：`festival.autumn_night_parade.route.main`；锚点顺序：festival.autumn_night_parade.anchor.entry → festival.autumn_night_parade.anchor.lantern_1 → festival.autumn_night_parade.anchor.lantern_2 → festival.autumn_night_parade.anchor.lantern_3 → festival.autumn_night_parade.anchor.result。只表达功能连接需求，不能当作地图已经完成。所有NPC另有独立候选站位键；空间不足就调整配置和分区，不删减出席者。

## 10. 状态机与存档

本场使用 `common_rules.json` 的完整转移表：`SCHEDULED → OPEN → PREPARED → ACTIVE → RESULT → SOCIAL → CLOSED`；只观赏走 `OPEN → SOCIAL`，整场不来为 `SKIPPED`，不可恢复技术错误为 `CANCELLED`。

本场核心控制器：`lantern_search`；步骤指针从 `festival.autumn_night_parade.step.01` 开始，按上表推进。正式结果只由玩法完成／主动弃权／计时结束回调提交，不能由播放一句对白产生。

保存年度实例、场地快照、56人分工、阶段、正式次数、随机状态、玩法输入、同行与真实接触、展示进度、奖励和退还账本。具体字段与异常恢复见接入指南；保存时机服从主程序，不擅自加即时磁盘存档。

## 11. 本场特殊边界

- 完全修复不新增惊蛰宫支路，沿用最新定稿“其他节日不迁场”；旧讨论中的庙附近支路建议不采用。
- 灯点不可达或被装饰挡住：发布前阻断；运行时提示并允许跳过寻灯去看收尾，留错误日志与参与纪念。
- 怕暗/不喜欢面具：开启明亮灯光或不戴面具，目标、奖励不变；无强制惊吓。

另适用总规则中迟到、背包满、存读档、失焦、跨年、关系变化、离场再入及全员到场边界。

## 12. 完整56人出席与对白覆盖

| 稳定NPC ID | 姓名 | 岗位／活动 | 基础节日对白 |
|---|---|---|---|
| npc.asakura_masaomi | 朝仓正臣 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.asakura_nao | 朝仓直央 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.asakura_chinatsu | 朝仓千夏 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kuze_moriichi | 久世守一 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kuze_kozumi | 久世小澄 | 观众或成年同行 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.fujino_sohei | 藤野宗平 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.fujino_harue | 藤野春枝 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_kosuke | 松原恒介 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_noriko | 松原纪子 | 核心活动候选参加者（原职业不变） | 活动前、活动后均已写 |
| npc.matsubara_haruto | 松原晴人 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_rio | 松原莉央 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_yota | 松原叶太 | 儿童寻灯团 | 活动前、活动后均已写 |
| npc.hanai_shogo | 花井庄吾 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_kano | 花井佳乃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_yui | 花井结衣 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hanai_yu | 花井悠 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_shugo | 水泽修吾 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_nao | 水泽奈绪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_toru | 水泽透 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kashiwagi_nobuhiko | 柏木信彦 | 核心活动候选参加者（原职业不变） | 活动前、活动后均已写 |
| npc.kashiwagi_miki | 柏木美纪 | 短戏讲述 | 活动前、活动后均已写 |
| npc.kashiwagi_saho | 柏木纱穗 | 灯谜台 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kashiwagi_suzu | 柏木铃 | 灯画展示 | 活动前、活动后均已写 |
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
| npc.hayase_itsuki | 早濑树 | 核心活动候选参加者（原职业不变） | 活动前、活动后均已写 |
| npc.tadokoro_jin | 田所仁 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_sumie | 田所澄江 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_hiyori | 田所日和 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_saya | 织部沙耶 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_anzu | 织部杏 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tachibana_yuma | 橘悠真 | 领路志愿者 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.sakaki_reiji | 榊怜司 | 纸偶场务 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.katayama_tatsuo | 片山辰夫 | 主持人 | 活动前、活动后均已写 |
| npc.katayama_fumi | 片山文 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saeki_shiro | 佐伯史郎 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nanjo_ritsu | 南条律 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.urata_iwao | 浦田岩男 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.urata_minoru | 浦田实 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_yuki | 高桥由纪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_osamu | 高桥修 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saegusa_toshi | 三枝登志 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saegusa_wataru | 三枝航 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_keisuke | 野村圭介 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nomura_miho | 野村美穗 | 核心活动候选参加者（原职业不变） | 活动前、活动后均已写 |
| npc.nomura_momo | 野村桃 | 儿童寻灯团 | 活动前、活动后均已写 |
| npc.kuno_saku | 久野朔 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |

出席56/56；活动前56/56、活动后56/56。18名成年可婚者每人均有普通同行、交往、婚后三分支。原主持和特殊节点文本保留。

## 13. 明确的指令、守卫与效果

以下为控制器实现合同，不是已有API；不得执行其中的描述文本。

|步骤|输入事件|通过条件|效果|
|---|---|---|---|
|集合|choose_mask|valid_cosmetic_or_none|apply_temporary_overlay|
|出发小戏|watch_opening|shown_or_skipped|spawn_core_route_group_only|
|寻灯|answer_lantern|symbol_correct|add_unique_lantern_id|
|会合|submit_card|three_unique_lanterns_or_abandon|record_completed_or_partial|
|揭面谢幕|watch_unmask|shown_or_skipped|mark_viewing|
|送行|leave|explicit_exit_or_close|remove_temporary_mask_restore_outfit|

候选结果时刻：21:00；候选散场：22:00。预留一小时自由交流，保障玩家能找到未参赛NPC；实际时间仍可配置。

天气备选：雨天候选有顶公共空间内三灯寻灯和短戏，取消实际林路移动；全员出席，三灯完成奖励不变。

## 14. V1.1新增：全员节日对白与完整同行关系

所有句子按原人物性格逐人编写，不套用同一人的口气。活动后句要求NPC实际经历本场主节目或对应天气替代版本；不要求玩家参赛，不默认玩家获胜。同行句需真实同处、已选择该对象且非值班，普通同行不是告白。

### 朝仓正臣｜`npc.asakura_masaomi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.asakura_masaomi.pre | 面具戴不戴都可以。仪态若只剩下站得笔直，看戏恐怕就没意思了。 |
| 活动后 | festival.autumn_night_parade.text.asakura_masaomi.post | 刚才那把纸伞，我原以为出了差错。原来观众笑起来，也能把戏接住。 |

### 朝仓直央｜`npc.asakura_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.asakura_nao.pre | 灯谜给了三种答案，却没限制你先看哪盏。喜欢自己安排的人，应该会高兴。 |
| 活动后 | festival.autumn_night_parade.text.asakura_nao.post | 猜中了固然好，猜错时那句解释也很有趣。可惜大家往往急着看答案。 |
| 普通／好友同行 | festival.autumn_night_parade.text.asakura_nao.friend | 你先挑想看的灯，我会把自己的猜法留到最后说，免得扫了你的兴。 |
| 真实交往同行 | festival.autumn_night_parade.text.asakura_nao.dating | 今晚我想多陪你一段。放心，这一句没有藏着别的条件。 |
| 当前配偶同行 | festival.autumn_night_parade.text.asakura_nao.married | 你选灯，我猜面具，倒像两盘棋摆在一起。不过今晚不分输赢，我想听你慢慢讲。 |

### 朝仓千夏｜`npc.asakura_chinatsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.asakura_chinatsu.pre | 今晚不用我藏纸花了，人人都把脸藏起来。可有些人一开口就露馅，猜猜是谁？ |
| 活动后 | festival.autumn_night_parade.text.asakura_chinatsu.post | 我本来想学纸伞怪走路，试了两步就笑场了。看来演员也有我学不会的本事。 |
| 普通／好友同行 | festival.autumn_night_parade.text.asakura_chinatsu.friend | 一起猜面具下面是谁？我答错你尽管笑，轮到你时我也不会客气。 |
| 真实交往同行 | festival.autumn_night_parade.text.asakura_chinatsu.dating | 想逗你笑是真的，想和你一起过今晚也是真的。这回不用拆穿我。 |
| 当前配偶同行 | festival.autumn_night_parade.text.asakura_chinatsu.married | 我们要不要各挑一句小戏里的话学学？学不像也行，今晚只逗彼此笑。 |

### 久世守一｜`npc.kuze_moriichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.kuze_moriichi.pre | 问我认不认识这些妖怪？认得几个，平日不戴面具的时候还跟我讨茶喝呢。 |
| 活动后 | festival.autumn_night_parade.text.kuze_moriichi.post | 那个怪模怪样的影子倒挺有精神。至于是谁，我就不抢演员谢幕的风头了。 |

### 久世小澄｜`npc.kuze_kozumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.kuze_kozumi.pre | 纸面具的眼睛画歪一点，也不一定要重画。先戴上看看，别急着替它嫌丑。 |
| 活动后 | festival.autumn_night_parade.text.kuze_kozumi.post | 大家摘下面具以后还在笑，这就够了。没必要给每盏灯都编一段古老来历。 |
| 普通／好友同行 | festival.autumn_night_parade.text.kuze_kozumi.friend | 你想先看戏还是看灯？选一个就行，我不介意跟着走一段。 |
| 真实交往同行 | festival.autumn_night_parade.text.kuze_kozumi.dating | 面具遮不遮脸都一样，我今天就是想和你待着。别替我想别的理由。 |
| 当前配偶同行 | festival.autumn_night_parade.text.kuze_kozumi.married | 你看你的灯，我看我的纸影，不必非盯着同一处。一会儿交换着说，也挺好。 |

### 藤野宗平｜`npc.fujino_sohei`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.fujino_sohei.pre | 我想过一个响亮的开场标题，可辰夫说要留时间给戏。嗯，他说得有道理。 |
| 活动后 | festival.autumn_night_parade.text.fujino_sohei.post | 今晚的好处，是坐着看和跟着走的人都有乐子。这一点，比标题写得漂亮强。 |

### 藤野春枝｜`npc.fujino_harue`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.fujino_harue.pre | 我今天想看那把纸伞怎么迈步。宗平若要找人听致辞，你可别替我答应。 |
| 活动后 | festival.autumn_night_parade.text.fujino_harue.post | 辰夫一停顿，我就忍不住笑。不是他忘词，是我猜他又想多演一下。 |

### 松原恒介｜`npc.matsubara_kosuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.matsubara_kosuke.pre | 这些面具收好，下次还能用。借用要登记清楚，喜欢也不能直接带回家。 |
| 活动后 | festival.autumn_night_parade.text.matsubara_kosuke.post | 收回来的纸绳没全打死结，省了不少工夫。看戏的人里，细心的还真不少。 |

### 松原纪子｜`npc.matsubara_noriko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.matsubara_noriko.pre | 面具挑好再排队。你想要那张——等等，你自己说，我先不替你拿。 |
| 活动后 | festival.autumn_night_parade.text.matsubara_noriko.post | 我终于完整看了一段小戏，没中途想起该整理什么。这会儿先让我回味一下。 |

### 松原晴人｜`npc.matsubara_haruto`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.matsubara_haruto.pre | 这面具把人衬得很神秘？也可能只是看不见我在笑。要不要挑一张试试？ |
| 活动后 | festival.autumn_night_parade.text.matsubara_haruto.post | 今晚连我的好听话都没纸偶抢眼。服气，那个转身确实比我会讨掌声。 |
| 普通／好友同行 | festival.autumn_night_parade.text.matsubara_haruto.friend | 这张面具配你的表情很好笑。放心，不是推销，我自己那张更离谱。 |
| 真实交往同行 | festival.autumn_night_parade.text.matsubara_haruto.dating | 今天我不夸面具了。你肯陪我看这场戏，就已经让我挺高兴。 |
| 当前配偶同行 | festival.autumn_night_parade.text.matsubara_haruto.married | 在你面前，我这套夸张语气是不是特别好认？那我少演两句，认真陪你看。 |

### 松原莉央｜`npc.matsubara_rio`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.matsubara_rio.pre | 面具系带别扣太死，一会儿还要还。说明写在这里，省得大家各猜各的。 |
| 活动后 | festival.autumn_night_parade.text.matsubara_rio.post | 我喜欢灯上的简线条。远处能看清，总比凑近才知道画了什么实在。 |
| 普通／好友同行 | festival.autumn_night_parade.text.matsubara_rio.friend | 先说好，我不会替你解灯谜。一起看可以，答案各猜各的才有意思。 |
| 真实交往同行 | festival.autumn_night_parade.text.matsubara_rio.dating | 面具摘了我也认得你。别笑，我是说今晚跟你一起逛，我很高兴。 |
| 当前配偶同行 | festival.autumn_night_parade.text.matsubara_rio.married | 那张面具我确实喜欢，不是随口说说。和你一起挑，没必要还找个实用的借口。 |

### 松原叶太｜`npc.matsubara_yota`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.matsubara_yota.pre | 夜行队长已经准备好了！路线我会看牌，队长也不是什么岔路都能走。 |
| 活动后 | festival.autumn_night_parade.text.matsubara_yota.post | 灯谜不是只有猜中才好玩。我猜错的时候，小树还认真听完了我的理由。 |

### 花井庄吾｜`npc.hanai_shogo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.hanai_shogo.pre | 台上那只纸妖怪张着大嘴，我看着倒像在等开饭。别笑，我这行总先想这个。 |
| 活动后 | festival.autumn_night_parade.text.hanai_shogo.post | 纸偶那一转身很利落。像端一盘满菜，快不是本事，稳稳停住才难。 |

### 花井佳乃｜`npc.hanai_kano`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.hanai_kano.pre | 面具挡住脸，熟人的笑声可挡不住。我先猜猜，猜错了你再笑我。 |
| 活动后 | festival.autumn_night_parade.text.hanai_kano.post | 这下不用猜谁坐在谁旁边了，面具全摘了。人家只是一起看戏，我可没多说。 |

### 花井结衣｜`npc.hanai_yui`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.hanai_yui.pre | 波纹那盏灯让我想到撒开的面条……好吧，今天我努力先看图案，再想吃的。 |
| 活动后 | festival.autumn_night_parade.text.hanai_yui.post | 那个纸偶的肚子一鼓一鼓，我差点给它想了道菜名。戏讲完了，菜名还没想好。 |
| 普通／好友同行 | festival.autumn_night_parade.text.hanai_yui.friend | 要不要一起看那段纸偶？看完告诉我你想到什么，我尽量不全答成菜名。 |
| 真实交往同行 | festival.autumn_night_parade.text.hanai_yui.dating | 戴着面具也挡不住我想笑。和你一起看，连等下一段的时候都好玩。 |
| 当前配偶同行 | festival.autumn_night_parade.text.hanai_yui.married | 我们猜纸偶下一步会干什么吧。我若又猜成端菜，你可别马上笑到听不见下句。 |

### 花井悠｜`npc.hanai_yu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.hanai_yu.pre | 我想认真看那段纸偶戏。今天不是帮忙多一点，才有资格站到前面吧？ |
| 活动后 | festival.autumn_night_parade.text.hanai_yu.post | 我记住的不是最响那声笑，是纸偶停住的那一下。感觉下一步随时都会动。 |

### 水泽修吾｜`npc.mizusawa_shugo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.mizusawa_shugo.pre | 你是想问面具怎么系，还是只想让我看看？我先分清，免得又忙着给办法。 |
| 活动后 | festival.autumn_night_parade.text.mizusawa_shugo.post | 那段停顿让我笑得慢了半拍。别人以为我没听懂，其实我正在想它哪里好笑。 |

### 水泽奈绪｜`npc.mizusawa_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.mizusawa_nao.pre | 我想看看灯影怎样变大。现在还说不清原理，不过不妨碍我先觉得有趣。 |
| 活动后 | festival.autumn_night_parade.text.mizusawa_nao.post | 同一张纸影能变出那么多样子。我回去想记一笔，不必马上学得一样好。 |

### 水泽透｜`npc.mizusawa_toru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.mizusawa_toru.pre | 幕布上的影子拉长了，不代表纸偶也长高了。看着像一回事，做出来又是另一回事。 |
| 活动后 | festival.autumn_night_parade.text.mizusawa_toru.post | 那声响配得略早。我还是喜欢那个纸偶，缺点和喜欢可以同时说。 |
| 普通／好友同行 | festival.autumn_night_parade.text.mizusawa_toru.friend | 一起看可以。你若不想听我挑毛病，先说，我能把评价留到后面。 |
| 真实交往同行 | festival.autumn_night_parade.text.mizusawa_toru.dating | 纸偶的台词很绕，我的不用。今晚想和你一起看完。 |
| 当前配偶同行 | festival.autumn_night_parade.text.mizusawa_toru.married | 我想听你评价那段停顿。不用先夸它，你和我意见不一样时，往往更有意思。 |

### 柏木信彦｜`npc.kashiwagi_nobuhiko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.kashiwagi_nobuhiko.pre | 寻灯提示可以读两遍，不用抢答。规则是让大家玩得明白，不是催谁显得聪明。 |
| 活动后 | festival.autumn_night_parade.text.kashiwagi_nobuhiko.post | 有的孩子先看图，有的先读字。只要规则容许，就不用逼他们用同一种办法。 |

### 柏木美纪｜`npc.kashiwagi_miki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.kashiwagi_miki.pre | 这段故事是大家排出来的。谁要临时加一句，我只求他别把别人的话全挤掉。 |
| 活动后 | festival.autumn_night_parade.text.kashiwagi_miki.post | 有个笑声比我预想的早，我差点也跟着笑出来。故事有人听，节奏就会变。 |

### 柏木纱穗｜`npc.kashiwagi_saho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.kashiwagi_saho.pre | 提示放在这里，想看随时可以。你愿意先自己试，我也不会把答案凑到眼前。 |
| 活动后 | festival.autumn_night_parade.text.kashiwagi_saho.post | 有人记得灯的颜色，有人只记得图案。你记住了什么？我想听你自己讲。 |
| 普通／好友同行 | festival.autumn_night_parade.text.kashiwagi_saho.friend | 我想知道你的猜法，不过不想回答也可以。你先看，我不替你选顺序。 |
| 真实交往同行 | festival.autumn_night_parade.text.kashiwagi_saho.dating | 今晚还有一点空闲，我想留给我们。你有别的安排，就明确告诉我。 |
| 当前配偶同行 | festival.autumn_night_parade.text.kashiwagi_saho.married | 我想记住我们今晚各喜欢什么，不必选同一盏。你愿意多讲一点，我就多听一点。 |

### 柏木铃｜`npc.kashiwagi_suzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.kashiwagi_suzu.pre | 我的月亮灯没有画满。空着的那一块，也可以让影子经过。 |
| 活动后 | festival.autumn_night_parade.text.kashiwagi_suzu.post | 纸偶回到幕布后面，就又变小了。我想画它们还没出场时排队的样子。 |

### 黑川源藏｜`npc.kurokawa_genzo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.kurokawa_genzo.pre | 纸做的道具也得认真收边。轻巧不等于随便，观众拿起来才知道舒不舒服。 |
| 活动后 | festival.autumn_night_parade.text.kurokawa_genzo.post | 那把纸伞撑过一段戏，收起来还整齐。做道具的人想过怎么用，这点看得出来。 |

### 黑川铃音｜`npc.kurokawa_suzune`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.kurokawa_suzune.pre | 灯照过纸边时，会多出一层细细的亮色。我想先看它，不急着挑面具。 |
| 活动后 | festival.autumn_night_parade.text.kurokawa_suzune.post | 我喜欢纸偶慢慢转过去的那一小段。变化很轻，反而想再多看一眼。 |
| 普通／好友同行 | festival.autumn_night_parade.text.kurokawa_suzune.friend | 一起看灯边的纸纹吧。看不出区别也没关系，我可以说说我注意到的那一点。 |
| 真实交往同行 | festival.autumn_night_parade.text.kurokawa_suzune.dating | 我想和你再看一段。不是因为还没想好去哪儿，是觉得这样待着很好。 |
| 当前配偶同行 | festival.autumn_night_parade.text.kurokawa_suzune.married | 你看热闹的时候，我也想看那些小细节。不必配合我的速度，我们可以停下来交换着说。 |

### 片桐岳｜`npc.katagiri_gaku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.katagiri_gaku.pre | 要我选面具，得选一眼就认得出的！不过系带还是先试好，不能只顾着威风。 |
| 活动后 | festival.autumn_night_parade.text.katagiri_gaku.post | 刚才我差点跟着喊出声。演得好就该叫好，没什么不好意思的。 |
| 普通／好友同行 | festival.autumn_night_parade.text.katagiri_gaku.friend | 挑张有精神的面具，一起看戏去！你要选安静那张也行，我负责叫好。 |
| 真实交往同行 | festival.autumn_night_parade.text.katagiri_gaku.dating | 我本来准备了句很威风的话。算了，就说想跟你一起过今晚，够清楚吧？ |
| 当前配偶同行 | festival.autumn_night_parade.text.katagiri_gaku.married | 这面具一戴，我是不是更好认了？行，威风就先放一边，能让你笑出来也不亏。 |

### 森田哲夫｜`npc.morita_tetsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.morita_tetsuo.pre | 道具架得让小个子也够得着。站在这里看一会儿，比空想怎么摆更清楚。 |
| 活动后 | festival.autumn_night_parade.text.morita_tetsuo.post | 纸偶换场没有撞到架子。地方不大，留出手能动的空当就很要紧。 |

### 森田文枝｜`npc.morita_fumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.morita_fumie.pre | 我就喜欢那张颜色最亮的面具。扮妖怪也没规定非得灰扑扑，对吧？ |
| 活动后 | festival.autumn_night_parade.text.morita_fumie.post | 灯一照，鲜颜色反而变柔了。下次配色我还想大胆一点，这次没看够。 |

### 森田真帆｜`npc.morita_maho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.morita_maho.pre | 那把纸伞的动作我想看仔细点。不过先坐下，别一有兴趣就冲去摸人家的道具。 |
| 活动后 | festival.autumn_night_parade.text.morita_maho.post | 纸偶那一下转得漂亮！我想问问怎么做到的，先等收场，不能拽着人就问。 |
| 普通／好友同行 | festival.autumn_night_parade.text.morita_maho.friend | 要不要一起看纸偶？等收场再去问做法，这回我保证先把戏看完。 |
| 真实交往同行 | festival.autumn_night_parade.text.morita_maho.dating | 今天跟你一起，我倒愿意慢点走。你想在哪盏灯前停，就告诉我。 |
| 当前配偶同行 | festival.autumn_night_parade.text.morita_maho.married | 平常总想立刻动手，今晚跟你看戏，我想先把下一步交给演员。咱们只管看个高兴。 |

### 滨野庄吉｜`npc.hamano_shokichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.hamano_shokichi.pre | 从前我见过的纸偶可有这么大——好吧，是我站得近。今晚我换个位置再看。 |
| 活动后 | festival.autumn_night_parade.text.hamano_shokichi.post | 这一回我不把影子说成比房子还大。真正好看的，是它一下子缩回去的样子。 |

### 滨野凑｜`npc.hamano_minato`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.hamano_minato.pre | 看戏不用赶，我先挑个不挡人的地方。想跟队的人出发了，我们这里也挺热闹。 |
| 活动后 | festival.autumn_night_parade.text.hamano_minato.post | 面具摘下来，大家反倒还在演。我看那几个小动作，比谢幕词更好笑。 |
| 普通／好友同行 | festival.autumn_night_parade.text.hamano_minato.friend | 这边看得清，也不挡人。你想跟队就去，我可以先在这里看一会儿。 |
| 真实交往同行 | festival.autumn_night_parade.text.hamano_minato.dating | 灯亮着，人也在身边。我今天想要的热闹，大概就这么多。 |
| 当前配偶同行 | festival.autumn_night_parade.text.hamano_minato.married | 同一场戏，你笑的地方可能和我不同。我挺想听听理由，不急着把两种答案凑成一样。 |

### 滨野小凪｜`npc.hamano_konagi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.hamano_konagi.pre | 说是百鬼，那要数满一百个吗？如果只是名字，开始前告诉我，我就不忙着数了。 |
| 活动后 | festival.autumn_night_parade.text.hamano_konagi.post | 我记了几种面具，还留了空格。没认清的先空着，不把外公猜的全写进去。 |

### 早濑诚一｜`npc.hayase_seiichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.hayase_seiichi.pre | 跟队看活动指引，不跟队也别堵在出入口。我说清楚了，省得只指着说那边。 |
| 活动后 | festival.autumn_night_parade.text.hayase_seiichi.post | 指引上的三种图案很好认。我刚才倒差点把孩子举的画也当成提示，得看仔细。 |

### 早濑梓｜`npc.hayase_azusa`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.hayase_azusa.pre | 同一盏灯换个角度会不会像别的东西？我想试着看，可别替我把答案先说完。 |
| 活动后 | festival.autumn_night_parade.text.hayase_azusa.post | 那张歪嘴面具越看越有趣。整齐的好看，不整齐的有时也能让人记住。 |

### 早濑树｜`npc.hayase_itsuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.hayase_itsuki.pre | 我会参加寻灯。先说明，我是真的想玩，不是只来替叶太看提示的。 |
| 活动后 | festival.autumn_night_parade.text.hayase_itsuki.post | 提示写得明白，还是会有人想到别的答案。我听了一种，倒觉得也挺有意思。 |

### 田所仁｜`npc.tadokoro_jin`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.tadokoro_jin.pre | 灯上要是画一串谷穗，我准能一眼认出来。今晚换别的图案，也让我费点心思。 |
| 活动后 | festival.autumn_night_parade.text.tadokoro_jin.post | 看戏不用比谁笑得响。我刚才笑最大声，可没打算给自己记个第一。 |

### 田所澄江｜`npc.tadokoro_sumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.tadokoro_sumie.pre | 今天我想好好看戏。别人爱跟队就跟队，不用一见我坐着就问是不是累了。 |
| 活动后 | festival.autumn_night_parade.text.tadokoro_sumie.post | 那张面具的表情真像仁夸自家收成的时候。你别当着他的面学，我自己会说。 |

### 田所日和｜`npc.tadokoro_hiyori`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.tadokoro_hiyori.pre | 这回我在旁边看。不参加也能认真叫好，不过想听我指路，得先让我看懂牌子。 |
| 活动后 | festival.autumn_night_parade.text.tadokoro_hiyori.post | 有人猜错还肯再试，我挺喜欢这股劲。反倒是旁边抢着报答案的，急什么呀。 |
| 普通／好友同行 | festival.autumn_night_parade.text.tadokoro_hiyori.friend | 猜灯谜咱们各猜各的，谁也别抢着报答案。看戏的时候再一起叫好！ |
| 真实交往同行 | festival.autumn_night_parade.text.tadokoro_hiyori.dating | 今晚不跟你比谁认得快。我想把心思用来陪你，听清楚了吧？ |
| 当前配偶同行 | festival.autumn_night_parade.text.tadokoro_hiyori.married | 咱们可以各猜各的，可别因为和我一起来，就故意同意我的答案。你认真的样子我也喜欢。 |

### 织部沙耶｜`npc.oribe_saya`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.oribe_saya.pre | 灯下的颜色和白天不同，我打算慢慢挑一处看。哪张最艳，不一定哪张最好看。 |
| 活动后 | festival.autumn_night_parade.text.oribe_saya.post | 暗一点的颜色在灯边很有层次。这倒不是说白天的配色错了，场合不一样。 |
| 普通／好友同行 | festival.autumn_night_parade.text.oribe_saya.friend | 各选一张喜欢的面具怎么样？不必配成一套，放在一起看才有意思。 |
| 真实交往同行 | festival.autumn_night_parade.text.oribe_saya.dating | 我喜欢这盏灯，也喜欢你在旁边。两件事都可以直接说，不用藏在面具后面。 |
| 当前配偶同行 | festival.autumn_night_parade.text.oribe_saya.married | 我喜欢灯色，你也许喜欢纸偶的动作。我们的晚上够长，容得下两种看法。 |

### 织部杏｜`npc.oribe_anzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.oribe_anzu.pre | 别拿面具来问我它管什么运气。这是今晚演戏用的，真想知道就去看节目牌。 |
| 活动后 | festival.autumn_night_parade.text.oribe_anzu.post | 辰夫那声怪叫我差点没忍住。幸好今天不需要我板着脸，笑了就笑了。 |

### 橘悠真｜`npc.tachibana_yuma`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.tachibana_yuma.pre | 诸位，请把好奇心带上，把乱走的念头留下！这是开场白，实际路线还是按牌子走。 |
| 活动后 | festival.autumn_night_parade.text.tachibana_yuma.post | 夜行队的故事可以讲得热闹，人数却得数清楚。先把这件普通的事做好再夸功。 |
| 普通／好友同行 | festival.autumn_night_parade.text.tachibana_yuma.friend | 临时结成看戏搭档如何？没有额外任务，走哪段都按活动指引来。 |
| 真实交往同行 | festival.autumn_night_parade.text.tachibana_yuma.dating | 这回邀请里没有任务名。我想和你一起看灯，普通地高兴一下。 |
| 当前配偶同行 | festival.autumn_night_parade.text.tachibana_yuma.married | 今晚这个小故事，我最想和你一起讲得有趣。要是我把纸伞说得太威风，你就拆穿我。 |

### 榊怜司｜`npc.sakaki_reiji`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.sakaki_reiji.pre | 纸偶看着只有一片，翻过来还得认正反。别来帮倒忙，想看就从观众那边看。 |
| 活动后 | festival.autumn_night_parade.text.sakaki_reiji.post | 手臂酸归酸，那个停顿做出来了。辰夫这次没抢在纸偶前面谢幕，算配合。 |
| 普通／好友同行 | festival.autumn_night_parade.text.sakaki_reiji.friend | 一起看就行，别让我边看边讲纸偶怎么做。看完了有兴趣再问。 |
| 真实交往同行 | festival.autumn_night_parade.text.sakaki_reiji.dating | 后台忙完我最想做的，就是和你坐着看一会儿。别给这段再安排工作。 |
| 当前配偶同行 | festival.autumn_night_parade.text.sakaki_reiji.married | 你想看灯，我想看纸偶，都能看。咱们不用把每段安排得一模一样，坐在一块儿就挺好。 |

### 片山辰夫｜`npc.katayama_tatsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.katayama_tatsuo.pre | 衣袖会不会绊到？我试过了！至于试的时候绊没绊，那是排练的秘密。 |
| 活动后 | festival.autumn_night_parade.text.katayama_tatsuo.post | 退场也要讲步子，不过今天先不加一段。我看见文在数我的停顿了。 |

### 片山文｜`npc.katayama_fumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.katayama_fumi.pre | 我不提醒灯谜答案。猜的人自己还没急，旁边的人急着显聪明做什么？ |
| 活动后 | festival.autumn_night_parade.text.katayama_fumi.post | 辰夫的出场比我预计的还长一点。只长一点，我这回就不跟他算了。 |

### 佐伯史郎｜`npc.saeki_shiro`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.saeki_shiro.pre | 面具上的虫角画得夸张，作为道具很好看。若拿去当虫类图鉴，可就得重画了。 |
| 活动后 | festival.autumn_night_parade.text.saeki_shiro.post | 刚才那只影子我也认错了一次。先看清再下判断，讲给别人听之前更该如此。 |

### 南条律｜`npc.nanjo_ritsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.nanjo_ritsu.pre | 我想看看纸偶关节怎么表现活动。啊，节目还没开始，确实不该先跑去问后台。 |
| 活动后 | festival.autumn_night_parade.text.nanjo_ritsu.post | 影子放大以后，小动作也很明显。这个我想记下来，不过不需要把整场都写成记录。 |
| 普通／好友同行 | festival.autumn_night_parade.text.nanjo_ritsu.friend | 一起看看图案吧。你想直接猜，我就先不讲影子为什么会变形。 |
| 真实交往同行 | festival.autumn_night_parade.text.nanjo_ritsu.dating | 我想记住今晚，但不打算一直低头写。和你一起看的时候，也该好好看你。 |
| 当前配偶同行 | festival.autumn_night_parade.text.nanjo_ritsu.married | 今晚我不写观察报告了。我们各说一件记住的事，哪怕只是觉得某个动作很好笑。 |

### 浦田岩男｜`npc.urata_iwao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.urata_iwao.pre | 借来的道具用完归还原处，后面收拾的人省得找。想改系带，也先问一声主人。 |
| 活动后 | festival.autumn_night_parade.text.urata_iwao.post | 纸伞收起来不占多少地方，撑开却有那么大一片。这样的道具，我愿意多看两眼。 |

### 浦田实｜`npc.urata_minoru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.urata_minoru.pre | 今天看的是纸妖怪，不是海边传闻。终于没人见我站着，就让我讲一段惊涛骇浪。 |
| 活动后 | festival.autumn_night_parade.text.urata_minoru.post | 我最喜欢那个不怎么吓人的面具。看着有点呆，倒像正等人给它挪把椅子。 |

### 高桥由纪｜`npc.takahashi_yuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.takahashi_yuki.pre | 指引牌先看玩法，名字不用急着记全。有什么看不懂的直接问，不必不好意思。 |
| 活动后 | festival.autumn_night_parade.text.takahashi_yuki.post | 报名和借用的记录对上了。现在可以只聊哪张面具好笑，不用报编号。 |

### 高桥修｜`npc.takahashi_osamu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.takahashi_osamu.pre | 面具都选好了，我的办法是看一圈再决定。看一圈也是参与，不算拖延吧？ |
| 活动后 | festival.autumn_night_parade.text.takahashi_osamu.post | 站在这里就看了不少热闹。今晚的省力办法选得不错，我挺满意。 |

### 三枝登志｜`npc.saegusa_toshi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.saegusa_toshi.pre | 我想先坐着看纸偶，等会儿再决定做什么。替我留点选择，比替我全安排好强。 |
| 活动后 | festival.autumn_night_parade.text.saegusa_toshi.post | 有个笑点我没听清，后来自己看明白了。没事，不用把整段再讲给我一遍。 |

### 三枝航｜`npc.saegusa_wataru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.saegusa_wataru.pre | 姨母要先看戏，我就不替她挑路线了。我自己其实也想看看纸偶怎么动。 |
| 活动后 | festival.autumn_night_parade.text.saegusa_wataru.post | 我本来担心有人跟不上，后来发现坐着看也有完整节目。准备里留个选择，很有用。 |

### 野村圭介｜`npc.nomura_keisuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.nomura_keisuke.pre | 桃想找灯，我想听她回来讲。今天和家人一起看戏，也能记住不少小事。 |
| 活动后 | festival.autumn_night_parade.text.nomura_keisuke.post | 她有好些想法，我听得挺认真。下次还想留出这样的时间，不急着问结果。 |

### 野村美穗｜`npc.nomura_miho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.nomura_miho.pre | 每个地方扮妖怪的样子都不同。我熟悉的那种先不拿来比，今晚看看这里怎么演。 |
| 活动后 | festival.autumn_night_parade.text.nomura_miho.post | 我喜欢那个不急着解释的停顿。有些笑话换个地方也听得懂，有些慢慢学就行。 |

### 野村桃｜`npc.nomura_momo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.nomura_momo.pre | 我想找那盏画着叶子的灯。找到以后就留它在那里，让后面的人也来找。 |
| 活动后 | festival.autumn_night_parade.text.nomura_momo.post | 灯亮的时候像给纸画穿了一件衣服。要是画下来，也得把亮的地方留出来。 |

### 久野朔｜`npc.kuno_saku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.autumn_night_parade.text.kuno_saku.pre | 活动图不用画得像地形图。先看懂入口、灯点和出口，这几样够用了。 |
| 活动后 | festival.autumn_night_parade.text.kuno_saku.post | 一段路上停几次，每个人都不同。今晚看灯，停下来本来就是正事。 |
| 普通／好友同行 | festival.autumn_night_parade.text.kuno_saku.friend | 跟你一起看。你想停就停，活动又不按走得快慢评成绩。 |
| 真实交往同行 | festival.autumn_night_parade.text.kuno_saku.dating | 面具我认得不全，不过你不用戴特别的，我也会想找你说话。 |
| 当前配偶同行 | festival.autumn_night_parade.text.kuno_saku.married | 我们可以停在不同的灯前。想过去看看你看的那一盏时，我会直接说。 |

新增166条：56×2条前后对白＋18×3条同行分支。旧主持、规则、胜负、两态和少数人物专属节点仍按各自硬条件调用，不由新基础句代替。


# V1.2 年度扩展

## 百鬼夜行祭

### B套：影子换帽

候选入口：`festival.autumn_night_parade.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“各位瞧好！今晚这位纸偶不换脸，光换帽子。认得出来，也先给我留点悬念嘛。”

**本段岗位**：主持片山辰夫；主持与原节目表演实体承担演示。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 操偶者在布幕后给同一纸偶换圆帽，露出操作杆。
2. 尖帽、宽檐帽接着登场，纸偶夸张歪头，帽沿遮住自己的眼睛。
3. 三种剪影并排，玩家选一个；不把它作为三灯谜题答案。

| 选择 | 确认反馈 |
|---|---|
| 圆帽 | 圆帽影子记入年度页。 |
| 尖帽 | 尖帽影子记入年度页。 |
| 宽檐帽 | 宽檐帽影子记入年度页。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“帽子选好了，操偶的人还在布幕后头呢。想寻灯的，记得看另一张提示牌。”

**预告邮件附文**：今年有纸偶换帽小戏，三种帽影可作纪念；寻灯仍使用叶、月、波三种提示。
### C套：纸面具表情

候选入口：`festival.autumn_night_parade.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“笑的、困的、吃惊的，今天先让面具替人演一小段。你喜欢哪张，待会儿再挑。”

**本段岗位**：主持片山辰夫；主持与原节目表演实体承担演示。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 辰夫翻出笑脸面具，摆好架势又翻成困脸，动作慢半拍。
2. 下一页是惊讶脸，演员看见自己的面具也夸张一愣。
3. 三张表情并排，玩家选纪念图；不改变永久脸部或装备。

| 选择 | 确认反馈 |
|---|---|
| 笑脸 | 笑脸面具图记入年度页。 |
| 困脸 | 困脸面具图记入年度页。 |
| 惊讶脸 | 惊讶脸面具图记入年度页。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“脸谱换了，人还是这些熟人。收好你喜欢的一张，接着去看今晚的灯吧。”

**预告邮件附文**：今年添了纸面具翻页小戏，可选笑脸、困脸或惊讶脸作纪念，不更改永久外观。

### 56人年度主题对白

B/C句均用于已公布主题、核心开始前；不要求恋爱，不消耗每日普通交谈次数。

| 人物 | B套 | C套 |
|---|---|---|
| 朝仓正臣 | 纸偶换三顶帽子，是今年添的小戏。我倒想看它戴宽檐帽时怎样行礼，别让帽檐先碰了地。 | 笑脸、困脸和惊讶脸都可以留下作纪念。若我偏爱困脸，也请不要当作对筹备工作的评语。 |
| 朝仓直央 | 圆帽显得随和，尖帽容易惹人猜测。若让我推荐，我会先问您想看戏，还是想猜我的选择。 | 三张脸都把情绪画在纸面上，倒很坦率。不过惊讶若是演得太早，后面的翻页就少了趣味。 |
| 朝仓千夏 | 同一个纸偶换三顶帽子，就能假装三次出场！先声明，我笑的是纸偶，可没影射谁爱加戏。 | 我想留困脸。别人问怎么这么没精神，我就翻成惊讶脸——不过今天只有看戏，不现场抓人配合！ |
| 久世守一 | 有宽檐帽？那影子底下想必能躲点清闲。别急，纸偶的清闲归纸偶，我还得看它怎么换帽呢。 | 困脸也能当纪念，甚好。以后有人说这张不够精神，我便说，这是认真照着节目挑的。 |
| 久世小澄 | 帽沿只差一截，影子就能换个样子。我想看清换帽的机关，知道是怎么做的，也一样好玩。 | 困脸未必不高兴。有人只是话少，纸面具倒省得解释；不过它翻成笑脸也用不着谁来催。 |
| 藤野宗平 | 今年还加了换帽小戏，三顶帽子，三种气派！介绍到这里够了，再讲，帽子都要等我说完。 | 纸面具的小戏，我当然盼大家看得高兴。不过纪念图不必全选笑脸，困脸也是堂堂正正的一个选项。 |
| 藤野春枝 | 我等着看宽檐帽。帽檐一大，纸偶想偷偷探头，恐怕先让帽子把自己出卖了。 | 困脸忽然翻成惊讶脸，光想就想笑。我得记着先把眼镜扶好，免得还没开演便笑歪了。 |
| 松原恒介 | 三顶帽子轮着用一个纸偶，倒不浪费。我想看看它们收起时怎么摆，纸做的也该好好留着。 | 翻一页换一副表情，比另做三个大面具省材料。只是省归省，笑脸的嘴可不能少画一半。 |
| 松原纪子 | 圆帽简单，夹在纪念页里应当很清楚。我先说我的，你的那一顶，等你看过再挑也来得及。 | 今年这三张脸挺适合让我自己选。我想留惊讶脸，别看我平时接话快，新鲜事照样能把我问住。 |
| 松原晴人 | 想看一顶帽子换出多少气派？纸偶可比我省事，它不用开口夸自己，帽子先把场面撑好了。 | 笑脸我平时练得够熟了，倒想瞧瞧惊讶脸怎么翻。嘴快的人突然接不上话，也挺有看头的。 |
| 松原莉央 | 我在意宽檐帽的外形，留作纪念应该好认。别把这个说成精算过的选择，喜欢样子还用算账吗。 | 表情只是纪念图，不是叫人交一份心情说明。我偏想选困脸，理由嘛，看着顺眼就够了。 |
| 松原叶太 | 圆帽是队长，尖帽是副队长，宽檐帽是大队长！等等，它们是同一个纸偶？那它得开三次会！ | 困脸也能演妖怪吗？我想看它惊讶的时候，嘴会不会大得把自己的鼻子挤走。纸上可以吧！ |
| 花井庄吾 | 宽檐帽在影子里会不会像个大盘子？别笑，我确实先想到这个。换帽子的手法也想看一看。 | 困脸配上大笑脸，倒像点完菜还没等到上桌。我只是打个比方，这纸面具可不能拿来催饭。 |
| 花井佳乃 | 换一顶帽子就换一副架势，我倒想认认同一个纸偶哪些地方没变。认错了也不赖它藏得好。 | 三种表情翻来翻去，最容易让我猜后面要发生什么。猜错便猜错，别替我提前把结尾说了。 |
| 花井结衣 | 圆帽的影子会不会像扣着的小碗？我知道是帽子，只是越想越像。等演出来，我要认真分清。 | 笑脸、困脸、惊讶脸，像尝到三种不同的味道。可惜纸面具没有香味，只好看嘴巴怎么画了。 |
| 花井悠 | 我画菜单时也爱给东西加表情，这回想看帽子怎么让纸偶显得不同。不光靠把眼睛画大吧。 | 惊讶脸的嘴要画多大才好看？今年翻页戏正好能看看。我可不是只等着找毛病，是想学着画。 |
| 水泽修吾 | 我会留意三顶帽子换过去的间隔。不是要测什么，只是我常常到别人笑完，才明白笑点在哪。 | 纸面具只画三种表情，应该好懂。要是我一时没笑，可能还在想上一页，并不是没兴趣。 |
| 水泽奈绪 | 我想看换帽有没有固定的拍子。要是心里跟上了，手指大概也会动起来，先不装沉稳了。 | 翻页小戏听着很轻巧，我想看困脸怎样一下变得惊讶。光用纸就能换心情，挺新鲜的。 |
| 水泽透 | 帽子换了，纸偶还是同一个。若有人偏要问它究竟是什么妖怪，那得去问写戏的人，不是我。 | 表情能靠翻页换，人不行。纸面具的小戏可以看，别拿困脸当作别人不肯配合的证据。 |
| 柏木信彦 | 我想留意帽子摘下、换上的那一步。看过完整过程，再讲给人听，就不容易省掉关键处。 | 三张表情不需要猜标准答案，倒很好。喜欢惊讶脸的人，也未必比喜欢困脸的人更精神。 |
| 柏木美纪 | 圆帽、尖帽、宽檐帽，同一个人物可以有三种出场语气。我很想听操偶的人怎样配这几下。 | 我已经想给困脸配一段慢慢的旁白了。不过先听今年的演法，别把别人的小戏改成我的。 |
| 柏木纱穗 | 公布的顺序是圆帽、尖帽、宽檐帽。我想知道你会记住哪一种，不是让你猜我希望的答案。 | 三种表情都写明了，倒不必猜谁在笑给谁看。我更在意翻页之间那一下停顿，等着看看。 |
| 柏木铃 | 宽檐帽的影子下面，还能藏一个小小的影子吗？不是真的妖怪，是帽子遮住的一块纸。 | 困脸翻过去的时候，它是在做梦，还是换了一个人？我想先看，再给它画后面的小房间。 |
| 黑川源藏 | 帽子虽然是纸的，接得松也站不住。我想瞧瞧换帽时怎么稳当，不是非得拿铁来做才算手艺。 | 三副表情做清楚就不容易，没必要再挂一堆东西。我倒想看惊讶脸，能不能一翻就让人看明白。 |
| 黑川铃音 | 我想看尖帽换成宽檐帽的那一下，影子边缘应当差很多。小地方的变化，也会让人想继续看。 | 困脸看着也可以很有趣吧。我想等翻页戏演了再选，先不因为笑脸更讨喜就定下来。 |
| 片桐岳 | 我看好尖帽，出场肯定显精神！不过纸偶戴着宽帽怎么转身，我也想瞧清楚，没准更有劲。 | 要我挑，先挑笑脸。惊讶脸留着看戏用，碰上没料到的好点子，我可不保证自己比它镇定。 |
| 森田哲夫 | 我想看宽帽檐怎样接在小纸偶上。纸轻，样子也得稳；换帽那一下做顺了，便好看。 | 表情变了，纸面具的轮廓还在。我会看它哪里不动，剩下几笔怎样让人看出是笑是困。 |
| 森田文枝 | 我要看最宽的帽檐，既然演影子，当然要有点铺开的气势。小小圆帽也好，不过不合我这会儿的兴致。 | 三张脸里我最想留惊讶的那张。纪念页何必端端正正地微笑，张大嘴也可以很漂亮。 |
| 森田真帆 | 换帽机关我想看！不过光想动手还不行，今天先让做纸偶的人演完，我再琢磨自己的办法。 | 困脸要是翻得快，像不像被人突然叫醒？我想看看它怎么画，简单几笔也得把劲儿画出来。 |
| 滨野庄吉 | 宽檐帽的影子想必不小，容易让人把纸偶吹成了大人物。咳，这事我可只是提前提醒一句。 | 惊讶脸我很熟，讲故事时总爱用。不过今年是人操的纸面具，不能拿它证明我说的事都真。 |
| 滨野凑 | 我想看圆帽换成宽帽的那一下。只是坐着等一顶帽子变样，也挺好，不必急着猜后面的花招。 | 困脸很合我的胃口，连演戏都能留点慢劲儿。但愿操偶的人别立刻把它翻走，让我多看两眼。 |
| 滨野小凪 | 纸偶换三顶帽子，还是一个纸偶，对吧？那外公不能把它讲成三个来头特别大的客人。 | 节目写了三张脸。我会数清翻了几次，不是怕它骗人，是有时候换得快，我会漏掉喜欢的那张。 |
| 早濑诚一 | 看换帽可以，别把三顶帽子当寻灯提示。叶、月、波是原来的图案，分开记，省得绕乱。 | 今年加的是纸面具翻页戏，不是真有东西出没。说清楚这一点，我就能安心看它怎样装模作样。 |
| 早濑梓 | 我想看尖帽的影子拉开会像什么。像一片歪叶子也挺好，帽子又不一定只许像帽子嘛。 | 困脸有意思，画一朵垂头花也会长成那样吧？先看人的表情戏，回头再想我的怪图案。 |
| 早濑树 | 同一只纸偶换帽子，轮廓就变了。我想看，不是来检查它像不像真的；本来就是大家演着玩。 | 我想留惊讶脸。被好玩的东西惊到也没什么，非要一直显得早就知道，反而看不痛快。 |
| 田所仁 | 我估摸宽檐帽的影子最大。不过纪念图可不是比谁种得大，圆帽有人喜欢也很正常，哈哈。 | 笑脸看着就痛快，我先偏这一张。真到翻页小戏开演，困脸若更有意思，我也能改主意。 |
| 田所澄江 | 换三顶帽子就能把人看乐，可比有些广播里绕来绕去省事。我想等宽檐帽那段，看看有多神气。 | 困脸旁边摆个笑脸，不就是听热闹时想笑又嫌人吵嘛。我也有这种时候，挑它不丢人。 |
| 田所日和 | 三种帽子不比输赢啊？好，那我只管挑最有气势的。尖帽暂时领先，宽檐帽还有翻盘机会！ | 笑脸、困脸、惊讶脸，偏偏没有不服气的！算了，我先看小戏，没准哪张比我想的还好玩。 |
| 织部沙耶 | 宽檐帽留出的影子很值得看，我喜欢那种舒展开的轮廓。只要配得好，纸做的也能很讲究。 | 笑脸未必最耐看，困脸的线条也能画得很好。我想看过三种再挑，不用替我选个讨喜的。 |
| 织部杏 | 听说换帽小戏不带什么深意，那可太好了。这回我就等着看，不必替每顶帽子解释一段道理。 | 困脸我有兴趣。我能很认真地办事，也能喜欢一张没精打采的纸脸，这两件事并不冲突。 |
| 橘悠真 | 同一个纸偶，三种神秘身份！好吧，是三顶帽子。反正今年的小戏，我打算连换帽的间隙也盯着。 | 惊讶脸简直像冒险故事的开场。困脸也行，英雄出门前忘了睡够——只是编戏，可别当真的。 |
| 榊怜司 | 换帽有意思的地方是衔接，不是帽子多。我等着看圆帽拿走之后，纸偶那一下空头顶怎么演。 | 困脸翻成惊讶脸，一下翻完未必好笑，中间停多久才是本事。我对今年这段有点兴趣。 |
| 片山辰夫 | 诸位，今年一只纸偶能顶三种气派！我很看好宽檐帽，影子一展开，连登场都像多了两步。 | 三张面具，三副神情，翻得好才算戏！我就喜欢那种明明知道是纸，还是忍不住跟着它笑的劲头。 |
| 片山文 | 三顶帽子只挑喜欢的，不比赛？那就别问我哪顶算赢。我看好尖帽，纯粹因为看着利落。 | 困脸要是好笑，我也会选它。辰夫想让观众全留笑脸，那得凭演得好，不能先替人决定。 |
| 佐伯史郎 | 圆、尖、宽檐，遮住的轮廓不同，感觉也不同。我想看人怎样操偶，不急着拿它解释别的现象。 | 三张表情足够编一段戏，倒提醒我少写些没用的长说明。先看翻页怎样连起来，再谈感想。 |
| 南条律 | 帽子形状是三个明确条件，纸偶却没有变。我想看区别出现在哪一刻——只是感兴趣，不是现场研究任务。 | 困脸转成惊讶脸，眉和嘴应当都有变化。我可能会盯着比较，但纪念图还是选自己喜欢的，不用算。 |
| 浦田岩男 | 纸偶轮流戴帽，接口要合适。我想看看它怎么接得牢又换得下，轻东西也有值得琢磨的地方。 | 听说面具用翻页变脸，我想看纸片翻过去会不会遮到前一张。演得干净，也是细致活。 |
| 浦田实 | 宽檐帽的影子会不会像张摊开的叶子？我知道是帽子，可这个联想让我挺想看今年的小戏。 | 我想选困脸，光看介绍就觉得有点亲切。可别因此推断我今天没干活，表情图管不了这个。 |
| 高桥由纪 | 三顶帽子依次换，说明已经写清。我最想看宽檐那顶，这话是个人偏好，不在节目要求里。 | 我怕自己看困脸翻页时笑得收不住。先别说一定会，我连纸模型歪一点都常忍不住笑。 |
| 高桥修 | 一个纸偶换帽子，省下另外两位演员，多好。幕后未必省事？那我先看，再夸它省力。 | 我想留困脸，连画都替我歇了一会儿。放心，只是喜欢这个样子，轮到我的事还是会做。 |
| 三枝登志 | 宽帽檐有精神，我想看看。不必因为我年纪大，就认定我只爱最简单的圆帽，我能自己挑。 | 惊讶脸听着好玩。过节遇上没见过的演法就该惊讶，别要求我什么时候都一副见惯了的样子。 |
| 三枝航 | 今年的换帽戏，我对尖帽变宽檐帽最有兴趣。先选自己的喜欢，姨母那一顶，让她自己说。 | 困脸也有纪念样式，我想看看怎样画得有趣。不是每张脸都要精神十足，才能留在一页里。 |
| 野村圭介 | 我想看纸帽怎么换。平常做个小东西，总怕不够漂亮；影子这么一照，歪一点说不定还有意思。 | 翻页能让一张脸变样，材料不多，想法倒不少。等小戏开始，我想把那几个变化好好看清。 |
| 野村美穗 | 三种帽子谁都能凭喜欢来选，这点挺好。不需要知道本地哪句旧说法，也能看懂它在玩什么。 | 我偏爱惊讶脸，旁边要是困脸，反差应该很好笑。选一张纪念，也不用借此说明自己合不合群。 |
| 野村桃 | 宽檐帽下面能不能站下两个小纸人？我先看看帽子到底多大，再给它想客人，不把谁硬挤进去。 | 我想看困脸是不是连鼻子都困了。要是画下来给铃看，她大概会给它留一间睡觉的纸屋。 |
| 久野朔 | 三种帽子，轮廓容易分清。我想看宽帽檐投下来的边缘，没别的任务，就是想看。 | 困脸的线条可能最少。我想看几笔怎样让人认出来，纪念图还没定，等翻页戏演了再选。 |


## 个人剧情挂接

每条只在原事件真实完成、当前关系合格且玩家主动选择回顾时调用；细节条件见10号文件与JSON。

| 人物 | 原事件ID | 事件 | 当前关系要求 | 对白 |
|---|---|---|---|---|
| 朝仓直央 | npc.asakura_nao.heart_18 | 妹妹的怪棋 | 该NPC为当前配偶 | 纸面具让我想到千夏那套怪棋。她边玩边想规则，最后连自己也困住了。我们写在纸背的那些规矩，拿来演戏恐怕都嫌绕。 |
| 朝仓千夏 | npc.asakura_chinatsu.heart_04 | 假正经的两句话 | 不限当前关系 | 戴面具也别指望一定能装住正经。我那回想糊弄杏，最后让你的反问堵了嘴；想起自己那张脸，倒比台词还好笑。 |
| 朝仓千夏 | npc.asakura_chinatsu.heart_08 | 这次不好笑 | 不限当前关系 | 面具可以借，别人的难堪可不能借来当包袱。我拿哥哥开过那次玩笑，收道具、道歉都记得，笑点不是喊大声就能补回来。 |
| 朝仓千夏 | npc.asakura_chinatsu.heart_16 | 轮到你模仿我 | 该NPC为当前配偶 | 夜行祭的模仿得演给大家看，我倒想起家里那场只有咱俩的。你连我爱多添三句话都抓住了；具体怎么学的，留给咱俩笑。 |
| 久世小澄 | npc.kuze_kozumi.heart_12 | 现在不用忙 | 当前与该NPC交往或已婚 | 纸偶让我想起我们各折一只怪动物的那天。那只名字起得太直白，我自己先笑了。它没替谁办正事，只是折来玩的。 |
| 松原叶太 | npc.matsubara_yota.heart_04 | 交换错了的卡 | 不限当前关系 | 这里有好多纸做的东西，我就想起送给铃的那张卡。我想换回来，她不答应，我得重新商量交换，不能因为卡是我的画就抢。 |
| 花井佳乃 | npc.hanai_kano.heart_10 | 两种热闹 | 不限当前关系 | 纸偶让我想到那回小聚，一边聊天一边打牌，我还想都拉过来。怜司不买账，结果各玩各的也挺好，我和文还省得中断那一局。 |
| 花井结衣 | npc.hanai_yui.heart_14 | 失败菜名只给两人 | 当前与该NPC交往或已婚 | 纸偶那么古怪，我就想到我们给做坏的小吃起的名字。我后来还说漏到普通话里，你一听就懂；那名字不用拿去招待整间餐馆。 |
| 花井悠 | npc.hanai_yu.heart_10 | 留给朋友的空位 | 不限当前关系 | 一看到可以玩的东西，我就想起摆出自己画的游戏卡那天。答应的事先做完，也留好了玩的时间，朋友来了就能直接开局，不用临时解释。 |
| 柏木美纪 | npc.kashiwagi_miki.heart_04 | 没有结尾的作文 | 不限当前关系 | 桃那篇没有解开的结尾，我还挺喜欢。看纸偶时也会想，故事停下来的地方，不一定非得补上一句道理。 |
| 柏木美纪 | npc.kashiwagi_miki.heart_06 | 被改成笨人的角色 | 不限当前关系 | 把修的失误改成笑料那回，是我想得不周。纸偶再夸张，也得分清虚构角色和会坐在旁边听的人。 |
| 柏木纱穗 | npc.kashiwagi_saho.heart_06 | 只属于这一次的题 | 不限当前关系 | 你随口说的那些细节，被我写进了那道题。这里也有谜题，不过我记得那一题，是因为里面有我们聊过的事。 |
| 柏木纱穗 | npc.kashiwagi_saho.heart_08 | 没法替妹妹写结局 | 不限当前关系 | 铃自己选的纸景玩法，我记得很清楚。我喜欢认真准备，也确实想让人留下；这两件事，她不必照我的顺序理解。 |
| 柏木纱穗 | npc.kashiwagi_saho.heart_18 | 妹妹不按她的顺序 | 该NPC为当前配偶 | 我和铃从不同地方做起的纸景，最后居然接得上。说起纸偶，我就想把她做的那部分讲给你听，那可不是我的设计。 |
| 柏木铃 | npc.kashiwagi_suzu.heart_02 | 纸外面的房间 | 不限当前关系 | 那块纸外面的地方，是窗外，不是漏掉了。纸偶的影子也会走到边上，我会想，它是不是还有一间没画出来的房间。 |
| 柏木铃 | npc.kashiwagi_suzu.heart_06 | 不选冠军的纸世界 | 不限当前关系 | 我和姐姐玩的纸世界，没有选冠军。灯影里也能住下不一样的东西，我想看它们各自怎么动。 |
| 柏木铃 | npc.kashiwagi_suzu.heart_10 | 给你的一扇纸门 | 不限当前关系 | 你画的门后面，和我的画法不一样，也能接起来。纸偶的故事里，我也想给别人的想法留一扇门。 |
| 黑川铃音 | npc.kurokawa_suzune.heart_04 | 先别翻到最后 | 不限当前关系 | 我猜错那本故事的时候，还请你别翻到后面。这里的灯谜也让我有点想自己试，猜错了，就再看看漏掉了什么。 |
| 森田真帆 | npc.morita_maho.heart_18 | 一封猫写的信 | 该NPC为当前配偶 | 桃那封猫写的信，我加的请住进盒子被笑着划掉了。看这些纸偶就容易想起它，纸上能开口，真猫可没答应过我的盒子。 |
| 织部杏 | npc.oribe_anzu.heart_06 | 不需要笑着补救 | 不限当前关系 | 看小戏可以尽情热闹，台下的人却不用一直接梗。你记得千夏那回想安静，我还忙着圆场吗？后来不再补话，反倒省了两个人的力气。 |
| 橘悠真 | npc.tachibana_yuma.heart_04 | 需要勇气的那句话 | 不限当前关系 | 看人演妖怪就可以放心加戏，邀请别人却不总需要一整段开场。那回找纱穗试玩，我绕得太远，最后能作为朋友玩也高兴，这句才是真的。 |
| 橘悠真 | npc.tachibana_yuma.heart_12 | 空包出发的约会 | 当前与该NPC交往或已婚 | 这里的人扮妖怪，让我想起我们用普通东西编小冒险那回。我的包是空的，事情却一点不少；今天的纸偶也用不着真的魔法才好玩。 |
| 橘悠真 | npc.tachibana_yuma.heart_18 | 旧室友的寻人启事 | 该NPC为当前配偶 | 这类小戏最容易让我想起怜司那张寻人玩笑纸。我漏回了试玩约定，和你写再夸张的回函也得先认这件事；我们三人互拆台倒真有戏。 |
| 榊怜司 | npc.sakaki_reiji.heart_02 | 门里已经很热闹 | 不限当前关系 | 纸偶后面有人忙，这事你早见过。那回在我屋里，机关一坏，我哪还顾得上说只是打发时间；喜欢归喜欢，也会被一小片纸气到。 |
| 榊怜司 | npc.sakaki_reiji.heart_04 | 不去也有参与的办法 | 不限当前关系 | 我和辰夫说过不想上台，但纸偶和一句幕后对白可以试。那回能说清再一起做，比把我拖出来证明热情有用；看戏也不用人人站台中央。 |
| 榊怜司 | npc.sakaki_reiji.heart_06 | 给你腾了个位置 | 不限当前关系 | 这里有整段戏，我倒想起以前只给你看半截的那回。桌旁那把位置是专门清的，不是纸偶突然学会自己收东西；没做完也想让你看看。 |
| 榊怜司 | npc.sakaki_reiji.heart_10 | 门由我自己开 | 不限当前关系 | 那次小试演有一段我确实改得很认真，你见过。演完我就说要休息，也没耽误它是一场完整的小戏；今晚看节目，还是喜欢这种干脆。 |
| 榊怜司 | npc.sakaki_reiji.heart_12 | 在这里的约会 | 当前与该NPC交往或已婚 | 看小戏时，我总会想起咱们边听广播边改结尾的那回。各改一句试配音，你的意见没被我说没；有分歧照样聊得下去，这就够有意思。 |
| 榊怜司 | npc.sakaki_reiji.heart_18 | 这句不是我的台词 | 该NPC为当前配偶 | 听戏里的人说话，我会想起你指出我那句写得根本不像你。咱们换角色读过才发现，戏剧加工也不能把人换掉；那份版本留给我们自己就好。 |
| 榊怜司 | npc.sakaki_reiji.heart_20 | 小戏终于有了结尾 | 该NPC为当前配偶 | 纸偶卡一下未必毁戏，咱们家那次结尾就卡过。临时收尾和旧版本都留着，最后好歹完整演完；我花没花心思，你不用听我再嘴硬。 |
| 片山辰夫 | npc.katayama_tatsuo.heart_04 | 道具也有份 | 不限当前关系 | 纸伞和纸偶不是自己长出来的。我曾只谢上场的人，让怜司一句提醒才补上；那件事记得住，这类戏少了幕后就只剩我干比画。 |
| 片山辰夫 | npc.katayama_tatsuo.heart_06 | 观众去玩牌了 | 不限当前关系 | 看戏的人自己选才好。那回我给文留了好座，她要去玩牌，我还是有点失落；后来听她讲牌局，我又忍不住把自己的包袱补给她听。 |
| 片山辰夫 | npc.katayama_tatsuo.heart_10 | 一句台词演得很满 | 不限当前关系 | 一句台词也能演得满，可不能满得挤掉别人的戏。那回怜司笑我表情太足，咱们商量缩了些；留下的小动作，我到现在还挺得意。 |
| 片山文 | npc.katayama_fumi.heart_06 | 两张不同的邀约 | 不限当前关系 | 辰夫的小戏和春枝的聚会撞过一次，我们各去各的，回来再讲趣事。夜行也是，他演他的，我看哪段自己定，没谁因此少了伴。 |
| 高桥由纪 | npc.takahashi_yuki.heart_10 | 把名单收进包里 | 不限当前关系 | 纸偶让我想起那个站不起来的模型。那次下工我请你看，实在不想再列修正办法，只想笑一会儿；今天看这些小戏，也想留一点这样的心情。 |
| 野村桃 | npc.nomura_momo.heart_08 | 不带回家的一次喜欢 | 不限当前关系 | 看纸偶能把喜欢的东西留在纸上，我就想起画给铃看的小动物。我们分享它的样子，它还待在自己喜欢的地方，这样我也很高兴。 |
| 久野朔 | npc.kuno_saku.heart_02 | 脚步不是统一尺寸 | 不限当前关系 | 夜行想到步子，我会记起咱们比过的那次步测。同一段，结果不同，得说明原因；你看我外套皱，可那和记录准不准是两回事。 |
| 久野朔 | npc.kuno_saku.heart_04 | 纸上没写的停留 | 不限当前关系 | 看夜行怎么安排停留，会想到那张临时示意。诚一提醒有人会停，我原以为无关；后来和你收集用途，才分清走得短和用着方便。 |
| 久野朔 | npc.kuno_saku.heart_08 | 必须更正的一条线 | 不限当前关系 | 夜行要顾到走的人，我会想起登志指出我遗漏习惯那回。我和你重新核实，也公开改了；图画得清楚，不能代替别人说自己怎么过日子。 |

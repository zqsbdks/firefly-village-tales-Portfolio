# 海上舟宴

`festival.sea_boat_banquet`｜设计提案 V1.1，尚未接入引擎。

现场邀请、短程乘船、分餐和夕阳闲谈。没有恋人也能完整体验，不新增航海经营系统。

## 1. 基本排期与全员出席

候选日期：summer / 24；候选开放 15:00，报名截止 17:00，散场 20:00。日期时间均可改。主持：滨野庄吉（`npc.hamano_shokichi`）。

**56人全部到场，参加核心活动的只是子集。** 普通日程在节日开放期间由出席配置覆盖；恋爱、好感和职业不影响到场。未参与核心活动的NPC在观众区、休息区或自由交流区，不能只在名单中出现而实际缺席。

## 2. 可执行流程

| 步骤 | 玩家／NPC行为 | 完成与推进 |
|---|---|---|
| 集合 | 庄吉介绍宴会；岩男做演出中的检查；实负责岸上接待，不强迫他出海。 | explicit_player_continue_or_subsystem_completion |
| 现场邀请 | 点击在场成年NPC发出一份邀请；忙碌/不愿登船可拒绝，提供独自登船与公共座席。 | explicit_player_continue_or_subsystem_completion |
| 登船确认 | 展示返回时间、同行者和可随时提前返岸；确认后锁定人员并切节日甲板。 | explicit_player_continue_or_subsystem_completion |
| 分餐 | 从三份虚拟拼盘选一份递给同行者或公共桌；均被接受，无猜喜好测试。 | explicit_player_continue_or_subsystem_completion |
| 夕阳宴 | 分两段看海与小戏，片段之间可主动与同行者聊天。 | explicit_player_continue_or_subsystem_completion |
| 返岸 | 回到经过校验的登船点出口，派发参与纪念并释放同行日程；当晚不再开第二船。 | explicit_player_continue_or_subsystem_completion |

## 3. 玩法、判定与操作

1. 邀请资格为在场、成年、非关键岗位锁定、未被其他事件占用。未认识者先用节日称呼介绍，不占普通三次聊天，也不自动写已完成正式初识。
2. 一船一个同行名额；玩家独行可坐公共席，无奖励差别。未确认登船前可取消邀请，未登船不扣好感。
3. 分餐只有清淡/丰盛/甜点三种画面选项，不向背包增减料理、不解锁配方、不替代日常送礼。
4. 三段互动：问今天想看什么、选共享拼盘、选择安静看夕阳或继续聊天；安静选项是完整分支。
5. 恋人/配偶同行单独判断；亲密邀请接受才执行牵手。普通好友、已有其他伴侣者都用中性陪伴对白。
6. 提前返岸是淡出到合法出口，未完成的夕阳段记skipped；不允许玩家驾驶、落水或在海面自由离船。

所有数值为本轮可测试提案；缺适配时不能把说明文字当成已有功能。操作以移动、互动、确认、取消为抽象动作，键位交给现有输入系统。

## 4. 观赏演出

| 片段 | 建议秒数 | 动作与镜头内容 |
|---|---|---|
| 离岸小景 | 25 | 岸景缓慢平移，人员固定安全站位；船只是节日场景。 |
| 不夸张的海上故事 | 40 | 庄吉讲普通一天，小凪追问一处夸张数字；保留幽默，不引入海难。 |
| 夕阳与回航 | 45 | 海面渐暖，乐声退后，玩家可选静坐；随后甲板灯亮，返回岸边。 |

演出可逐段跳过；所有镜头、动画、音频资源未绑定，实际画面仍待制作。正式事件内允许必要文字对白，普通村民间闲聊只用动作与表情。

## 5. 重点角色与关系

| NPC | 本场职责 |
|---|---|
| 滨野凑 | 登船前可邀请的同行候选；分餐职责可轮班 |
| 浦田岩男 | 登船前场务 |
| 浦田实 | 岸上接待，默认不登船 |
| 花井结衣 | 拼盘展示与普通乘客 |
| 花井佳乃 | 接待后参加宴会 |
| 滨野小凪 | 与家人同行的儿童乘客 |
| 滨野庄吉 | 主持人 |

其余角色全员在场，详见本章末56人出席表。儿童／青少年不进入恋爱或单独约会候选。已婚对象只对当前配偶说婚后句；不是按高心数判断。五组既定暧昧遵循原资料，进入玩家确认关系后转友情，不新增嫉妒系统。

## 6. 全部本场已写对白

| 稳定文本ID | 说话者 | 触发 | 硬条件 | 文本 |
|---|---|---|---|---|
| festival.sea_boat_banquet.text.001 | 滨野庄吉 | welcome | {} | 先来集合，船还没开。想邀请谁，当面问一声就好。 |
| festival.sea_boat_banquet.text.002 | 滨野庄吉 | rules | {} | 坐公共席也行，留岸上也行。出发前再确认一次。 |
| festival.sea_boat_banquet.text.003 | 滨野庄吉 | start | {} | 人到齐了，那我们就看这一小段海。 |
| festival.sea_boat_banquet.text.004 | 滨野庄吉 | result | {} | 晚霞看过了，故事也讲够了。准备返岸。 |
| festival.sea_boat_banquet.text.005 | 滨野庄吉 | close | {} | 今天走得不远，记得的事倒不少。下次见。 |
| festival.sea_boat_banquet.text.006 | 滨野庄吉 | decline | {} | 不参加也没关系，随意看看。 |
| festival.sea_boat_banquet.text.007 | 滨野庄吉 | late | {} | 正式报名已经结束了。你还可以留下看后面的活动。 |
| festival.sea_boat_banquet.text.008 | 滨野庄吉 | repeat_year | {} | 今年也来了。规则在这里，先看一看再决定。 |
| festival.sea_boat_banquet.text.009 | 系统 | leave_confirm | {} | 要结束这次节日活动吗？未完成的正式项目将按退出处理；已取得的结果和待领物会保留。 |
| festival.sea_boat_banquet.text.010 | 系统 | skip_show_confirm | {} | 跳过这一段演出？不会替你选择亲密回应，也不会自动赢得比赛。 |
| festival.sea_boat_banquet.text.012 | 滨野庄吉 | pre | {} | 今晚只走这一小段。故事嘛，我尽量也讲短一点。 |
| festival.sea_boat_banquet.text.013 | 滨野庄吉 | post | {} | 浪没多高，是晚霞好看。照这样记就行。 |
| festival.sea_boat_banquet.text.014 | 滨野凑 | pre | {} | 先坐。船还没开，点心倒不用等它。 |
| festival.sea_boat_banquet.text.015 | 滨野凑 | post | {} | 慢慢下，不赶这一会儿。你今天最喜欢哪一段？ |
| festival.sea_boat_banquet.text.016 | 浦田岩男 | pre | {} | 名单和座位都看过了。还有谁想留在岸上，现在说就好。 |
| festival.sea_boat_banquet.text.017 | 浦田岩男 | post | {} | 东西都带齐再走。那块木牌不是纪念品，我还得收。 |
| festival.sea_boat_banquet.text.018 | 浦田实 | pre | {} | 我在岸上。看你们回来，也能算参加宴会吧？ |
| festival.sea_boat_banquet.text.019 | 浦田实 | post | {} | 留给我的这份正好。我还看完了那盆菜苗，谁也没耽误。 |
| festival.sea_boat_banquet.text.020 | 花井结衣 | pre | {} | 三种拼盘我都试过。要我选……先告诉我你现在饿不饿。 |
| festival.sea_boat_banquet.text.021 | 花井结衣 | post | {} | 夕阳像什么？等等，这次我不拿点心比。 |
| festival.sea_boat_banquet.text.022 | 花井佳乃 | pre | {} | 两个人坐一桌也可能就是朋友。我今天先不乱猜。 |
| festival.sea_boat_banquet.text.023 | 滨野小凪 | post | {} | 外公，这次我记的是船实际走了多远，不是故事里多远。 |
| festival.sea_boat_banquet.text.024 | 滨野凑 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.hamano_minato", "required_context_tags": ["companion_present", "not_on_duty"]} | 你想说话我就听，想安静也行。 |
| festival.sea_boat_banquet.text.025 | 滨野凑 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.hamano_minato", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.hamano_minato", "marriage_candidate": true, "adult": true} | 想靠近一点看夕阳吗？不想挪也没事。 |
| festival.sea_boat_banquet.text.026 | 滨野凑 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.hamano_minato", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.hamano_minato", "adult": true} | 回到农场再慢慢收东西。这段夕阳先一起看完。 |
| festival.sea_boat_banquet.text.027 | 滨野凑 | decline_contact | {"companion_npc_id": "npc.hamano_minato", "contact_response": "declined"} | 好，那就这样待着。 |
| festival.sea_boat_banquet.text.028 | 花井结衣 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.hanai_yui", "required_context_tags": ["companion_present", "not_on_duty"]} | 一起分这盘吧。你想从哪边开始？ |
| festival.sea_boat_banquet.text.029 | 花井结衣 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.hanai_yui", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.hanai_yui", "marriage_candidate": true, "adult": true} | 这次是和你一起吃饭，不是在试菜。 |
| festival.sea_boat_banquet.text.030 | 花井结衣 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.hanai_yui", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.hanai_yui", "adult": true} | 回家那顿做简单一点？今晚我还想和你多坐会儿。 |
| festival.sea_boat_banquet.text.031 | 花井结衣 | decline_contact | {"companion_npc_id": "npc.hanai_yui", "contact_response": "declined"} | 好，那就这样待着。 |

同行分支优先级：当前配偶→真实交往对象→普通／好友。基础同行分支已覆盖全部18名成年可婚者，见第14节；不能拿别人的恋人台词替换。牵手等邀请提供“接受／保持这样”两项；跳过或拒绝均不扣好感，只有接受分支写真实接触标记。

## 7. 奖励与年度重复

首次实际登船或参加天气备选岸宴：舟宴纪念页；历年记录同行者和静坐/聊天选择，不赠稀有鱼、航行权限或恋爱进度。

本轮默认金币、好感、战斗和生产加成均为0；奖励是纪念收藏提案。收藏登记ID不等于现有物品ID。未映射实体物品时不生成物品。首次与每年奖励账本分开，重复点击不重复发放；未领权益跨年保留。

## 8. 邮件预告

发件人：滨野庄吉；前一游戏日早晨发送，同年只发一次。

> **海上舟宴预告**
>
> {date_label}在{venue_label}集合，{cutoff_time}前确认登船。现场可邀请一位同行者，也可以自己来。预计{close_time}前返岸；天气不合适就留在岸上吃饭、看海。

日期、时间、场地由配置替换，未绑定时不可把占位符直接展示给玩家。修复状态在发送后变化时更新公告，最多追加一次迁场通知。

## 9. 神庙两态与候选地图

| 状态 | 场地规则 |
|---|---|
| ruined | 原候选场地，无惊蛰宫附加活动。 |
| fully_restored | 与荒废状态使用相同活动场地、路线、奖励；不强行加入惊蛰宫。 |

部分修复完全走荒废版本，不新增布置、站位或对白中间态。入口实例锁定场地版本。

| 候选功能空间 | 正式地图ID | 坐标 |
|---|---|---|
| 汐见港公共登船点候选区 | null | null |
| 节日游船甲板场景 | null | null |
| 岸上同主题备选宴席区 | null | null |

候选路线键：`festival.sea_boat_banquet.route.main`；锚点顺序：festival.sea_boat_banquet.anchor.venue_1 → festival.sea_boat_banquet.anchor.stage → festival.sea_boat_banquet.anchor.result → festival.sea_boat_banquet.anchor.exit。只表达功能连接需求，不能当作地图已经完成。所有NPC另有独立候选站位键；空间不足就调整配置和分区，不删减出席者。

## 10. 状态机与存档

本场使用 `common_rules.json` 的完整转移表：`SCHEDULED → OPEN → PREPARED → ACTIVE → RESULT → SOCIAL → CLOSED`；只观赏走 `OPEN → SOCIAL`，整场不来为 `SKIPPED`，不可恢复技术错误为 `CANCELLED`。

本场核心控制器：`invitation_and_banquet`；步骤指针从 `festival.sea_boat_banquet.step.01` 开始，按上表推进。正式结果只由玩法完成／主动弃权／计时结束回调提交，不能由播放一句对白产生。

保存年度实例、场地快照、56人分工、阶段、正式次数、随机状态、玩法输入、同行与真实接触、展示进度、奖励和退还账本。具体字段与异常恢复见接入指南；保存时机服从主程序，不擅自加即时磁盘存档。

## 11. 本场特殊边界

- 恶劣天气在登船前切岸宴版本；已经登船则在下一安全节点提前返岸，公共纪念不取消。
- 邀请对象临时被剧情占用：解除预订并说明，不替换为随机恋人；玩家重新选择或独行。
- 浦田实拒绝出海使用明确角色分支，不用高好感强制改变偏好。儿童只跟监护人团体乘船，不进入一对一约会选择。

另适用总规则中迟到、背包满、存读档、失焦、跨年、关系变化、离场再入及全员到场边界。

## 12. 完整56人出席与对白覆盖

| 稳定NPC ID | 姓名 | 岗位／活动 | 基础节日对白 |
|---|---|---|---|
| npc.asakura_masaomi | 朝仓正臣 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.asakura_nao | 朝仓直央 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.asakura_chinatsu | 朝仓千夏 | 核心活动候选参加者（原职业不变） | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kuze_moriichi | 久世守一 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kuze_kozumi | 久世小澄 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.fujino_sohei | 藤野宗平 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.fujino_harue | 藤野春枝 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_kosuke | 松原恒介 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_noriko | 松原纪子 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.matsubara_haruto | 松原晴人 | 核心活动候选参加者（原职业不变） | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_rio | 松原莉央 | 核心活动候选参加者（原职业不变） | 活动前、活动后均已写；同行三关系见第14节 |
| npc.matsubara_yota | 松原叶太 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_shogo | 花井庄吾 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_kano | 花井佳乃 | 接待后参加宴会 | 活动前、活动后均已写 |
| npc.hanai_yui | 花井结衣 | 拼盘展示与普通乘客 | 活动前、活动后均已写；同行三关系见第14节 |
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
| npc.hamano_shokichi | 滨野庄吉 | 主持人 | 活动前、活动后均已写 |
| npc.hamano_minato | 滨野凑 | 登船前可邀请的同行候选；分餐职责可轮班 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hamano_konagi | 滨野小凪 | 与家人同行的儿童乘客 | 活动前、活动后均已写 |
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
| npc.katayama_tatsuo | 片山辰夫 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.katayama_fumi | 片山文 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saeki_shiro | 佐伯史郎 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nanjo_ritsu | 南条律 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.urata_iwao | 浦田岩男 | 登船前场务 | 活动前、活动后均已写 |
| npc.urata_minoru | 浦田实 | 岸上接待，默认不登船 | 活动前、活动后均已写 |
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
|集合|gather|shore_arrival|none|
|现场邀请|invite|adult_present_free_accepts_or_solo|reserve_one_companion|
|登船确认|board|weather_safe_and_roster_valid|lock_boat_subset|
|分餐|choose_platter|valid_choice|record_choice_no_inventory_change|
|夕阳宴|watch_sunset|shown_or_skipped|record_viewing_and_explicit_contact_only|
|返岸|return|arrival_at_valid_shore_exit|release_all_boat_seats_and_companion|

候选结果时刻：19:00；候选散场：20:00。预留一小时自由交流，保障玩家能找到未参赛NPC；实际时间仍可配置。

天气备选：风雨改岸宴，保留邀请、分餐与海上故事；全员到岸上备选公共场地。

## 14. V1.1新增：全员节日对白与完整同行关系

所有句子按原人物性格逐人编写，不套用同一人的口气。活动后句要求NPC实际经历本场主节目或对应天气替代版本；不要求玩家参赛，不默认玩家获胜。同行句需真实同处、已选择该对象且非值班，普通同行不是告白。

### 朝仓正臣｜`npc.asakura_masaomi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.asakura_masaomi.pre | 我险些先替大家排好座次。还是问一句吧，你想靠着热闹，还是坐得清静些？ |
| 活动后 | festival.sea_boat_banquet.text.asakura_masaomi.post | 这顿宴席不用急着给出感想。吃得自在，本来就不必准备一篇答词。 |

### 朝仓直央｜`npc.asakura_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.asakura_nao.pre | 若我把靠近点心的位置推荐给你，你大概会以为我另有安排。其实我也想坐那里。 |
| 活动后 | festival.sea_boat_banquet.text.asakura_nao.post | 岸宴这边也有不少故事。认真听别人讲完，有时比替人接一句漂亮话更有意思。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.asakura_nao.friend | 若你想聊，我们可以从那份拼盘开始。这回我没准备让你猜的第三个选项。 |
| 真实交往同行 | festival.sea_boat_banquet.text.asakura_nao.dating | 今天选你同行，是想和你相处。海景只是恰好也很值得看。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.asakura_nao.married | 我很想替今晚安排一个妥帖的收尾。不过你若想继续坐着，我也愿意把计划放一放。 |

### 朝仓千夏｜`npc.asakura_chinatsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.asakura_chinatsu.pre | 先声明，今天的拼盘里没藏纸花。你这一脸怀疑，让我有点想临时加节目了。 |
| 活动后 | festival.sea_boat_banquet.text.asakura_chinatsu.post | 吃饭的时候没变戏法，我可忍住了。至于把海风说成掌声，那只是开个玩笑。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.asakura_chinatsu.friend | 你来选个话题，我负责不把它变成谜语。只保证这一轮，可别先笑。 |
| 真实交往同行 | festival.sea_boat_banquet.text.asakura_chinatsu.dating | 今晚想认真陪你吃顿饭。你若非要找机关，就当是我暂时没藏好心意。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.asakura_chinatsu.married | 今天先不考你看穿了几个把戏。我想听一句没拐弯的话——和我这样待着，你开心吗？ |

### 久世守一｜`npc.kuze_moriichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.kuze_moriichi.pre | 我来赴宴，不是来给海起个神秘名字。若有点心，名字简单些也不要紧。 |
| 活动后 | festival.sea_boat_banquet.text.kuze_moriichi.post | 坐着听人讲海，比我自己讲庙里的事轻松。今晚这安排，倒挺合我的心意。 |

### 久世小澄｜`npc.kuze_kozumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.kuze_kozumi.pre | 我选岸上的座位。没有别的缘故，只是想从这里看海。 |
| 活动后 | festival.sea_boat_banquet.text.kuze_kozumi.post | 大家都在说海上的故事。我倒觉得，留下来吃饭的这一桌也有得聊。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.kuze_kozumi.friend | 你想留在这里看海，就一起坐会儿。不用为了同行，替我找事情做。 |
| 真实交往同行 | festival.sea_boat_banquet.text.kuze_kozumi.dating | 选了和你一起过这晚，我就不想一直聊庙里的工作。说点你想说的。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.kuze_kozumi.married | 在这里坐着，不用谁照顾谁。我想跟你讲点小事，你也挑自己想说的。 |

### 藤野宗平｜`npc.fujino_sohei`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.fujino_sohei.pre | 全村聚在海边，这标题够热闹吧？不过今天主持另有其人，我也该坐下了。 |
| 活动后 | festival.sea_boat_banquet.text.fujino_sohei.post | 本来想说几句宴会总结，听见大家还在聊天，倒觉得不抢这个收尾也好。 |

### 藤野春枝｜`npc.fujino_harue`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.fujino_harue.pre | 我想找个能听见人说话的位置。看海和吃饭，哪一件都不必抢着完成。 |
| 活动后 | festival.sea_boat_banquet.text.fujino_harue.post | 宗平今天总算有空吃慢一点。我也只管我自己的那份，没替他记致辞。 |

### 松原恒介｜`npc.matsubara_kosuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.matsubara_kosuke.pre | 这些盘子能收回去再用吧？我只是顺口问问，没有打算把宴席算成账本。 |
| 活动后 | festival.sea_boat_banquet.text.matsubara_kosuke.post | 饭菜分得合适，收起来也省事。说我只顾这些？好吃的那份，我也记住了。 |

### 松原纪子｜`npc.matsubara_noriko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.matsubara_noriko.pre | 要选哪份拼盘？我先不替你指。今天我自己的主意，也想慢慢拿。 |
| 活动后 | festival.sea_boat_banquet.text.matsubara_noriko.post | 坐着看大家拿不同的点心，竟比忙着把盘子排齐有意思。偶尔这样挺好。 |

### 松原晴人｜`npc.matsubara_haruto`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.matsubara_haruto.pre | 今晚最适合的一句招呼，我已经想好了——先吃一点，再决定听谁讲故事。 |
| 活动后 | festival.sea_boat_banquet.text.matsubara_haruto.post | 原本想把每道点心都夸一遍，结果忙着吃，话反倒少了。你可别告诉我父亲。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.matsubara_haruto.friend | 我有几个海边的小笑话，听不听由你。先说，笑不出来也不用给我面子。 |
| 真实交往同行 | festival.sea_boat_banquet.text.matsubara_haruto.dating | 今晚好听的话准备了不少。可真和你在一起，我更想听你说。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.matsubara_haruto.married | 白天对谁都能接上话，现在却不想忙着撑场面。你在这里，我就能把话说得随意一点。 |

### 松原莉央｜`npc.matsubara_rio`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.matsubara_rio.pre | 菜单已经写得很清楚了。挑喜欢的就行，不必为了显得懂行，选最不想吃的。 |
| 活动后 | festival.sea_boat_banquet.text.matsubara_rio.post | 这回倒没有谁催着算账。空着这一会儿，也不一定非得安排点正经事。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.matsubara_rio.friend | 你挑你的拼盘，我挑我的。不必为了做个好同伴，连口味都和我一样。 |
| 真实交往同行 | festival.sea_boat_banquet.text.matsubara_rio.dating | 我想和你坐得久一点。不是没安排别的，只是今天更想选这件事。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.matsubara_rio.married | 我想选甜的那份。平常能商量的事多着呢，今晚这点喜好，就让我直说一次。 |

### 松原叶太｜`npc.matsubara_yota`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.matsubara_yota.pre | 我负责岸上的观察！不是远征队长也能有重要发现，比如哪张桌子先空盘。 |
| 活动后 | festival.sea_boat_banquet.text.matsubara_yota.post | 我记了三个浪花的样子，可它们一直变。观察报告大概不能只写“特别大”。 |

### 花井庄吾｜`npc.hanai_shogo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.hanai_shogo.pre | 宴席上的菜名可以好听，端出来还得让人想吃。我等着尝尝别人会怎么摆。 |
| 活动后 | festival.sea_boat_banquet.text.hanai_shogo.post | 换个地方吃，同样的味道也会慢下来。看来不必每一顿都由我来掌勺。 |

### 花井佳乃｜`npc.hanai_kano`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.hanai_kano.pre | 你找座位还是找人？别急着解释，我这次只问路，不替你编后半段。 |
| 活动后 | festival.sea_boat_banquet.text.hanai_kano.post | 招呼人入席时总想多说两句。现在轮到我坐着听，谁也别急着给我派活。 |

### 花井结衣｜`npc.hanai_yui`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.hanai_yui.pre | 清淡、丰盛、甜点都准备了。要是你问我哪份适合看海，我可能会认真想很久。 |
| 活动后 | festival.sea_boat_banquet.text.hanai_yui.post | 吃完再看那张菜单，怎么又有点想挑一次？不是没吃饱，是名字起得太诱人。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.hanai_yui.friend | 要不要聊聊最喜欢的摆盘？不评价也行，今天吃饭可以不用当试菜员。 |
| 真实交往同行 | festival.sea_boat_banquet.text.hanai_yui.dating | 这顿饭我最期待的不是新味道，是你坐在旁边，愿意跟我说些小事。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.hanai_yui.married | 难得坐着吃别人准备的饭，我想先不研究怎么做。和你吃得高兴，这顿就已经很成功。 |

### 花井悠｜`npc.hanai_yu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.hanai_yu.pre | 今天我想先当客人。端盘子我会，但不端也应该能好好参加宴会吧。 |
| 活动后 | festival.sea_boat_banquet.text.hanai_yu.post | 我没一直盯着菜看，海上的声音也听了。只是点心的味道比较容易记住。 |

### 水泽修吾｜`npc.mizusawa_shugo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.mizusawa_shugo.pre | 你要是只想聊海景，就直接聊。免得我又把一句闲话听成需要解决的问题。 |
| 活动后 | festival.sea_boat_banquet.text.mizusawa_shugo.post | 今天说了不少没有结论的话。起初有些不习惯，后来发现也没什么需要补上的。 |

### 水泽奈绪｜`npc.mizusawa_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.mizusawa_nao.pre | 我想学着把海边的颜色画下来。先看一会儿，不用今天就画得像样。 |
| 活动后 | festival.sea_boat_banquet.text.mizusawa_nao.post | 颜色没记全，倒记住盘边那一点蓝。兴趣才刚开始，也不急着和别人比进度。 |

### 水泽透｜`npc.mizusawa_toru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.mizusawa_toru.pre | 海风的声音不用调大。旁边人说句话还得重复，那就不是气氛，是吵。 |
| 活动后 | festival.sea_boat_banquet.text.mizusawa_toru.post | 宴席的声响挺杂。不过每个人都像有话要说，比坏掉的广播强。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.mizusawa_toru.friend | 坐一起不代表得一直找话题。你想看海就看，我也不靠说话证明没走神。 |
| 真实交往同行 | festival.sea_boat_banquet.text.mizusawa_toru.dating | 我不太会夸海景。想和你待着倒很确定，这句不需要修饰。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.mizusawa_toru.married | 周围吵归吵，你说话我听得清。就这样聊吧，不需要把每个空当都填满。 |

### 柏木信彦｜`npc.kashiwagi_nobuhiko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.kashiwagi_nobuhiko.pre | 公共席不需要先找到搭档。规则写得明白些，独自来的人也不用尴尬地站着。 |
| 活动后 | festival.sea_boat_banquet.text.kashiwagi_nobuhiko.post | 有人喜欢谈天，有人喜欢安静吃。若给两种都找个理由，饭都要凉了。 |

### 柏木美纪｜`npc.kashiwagi_miki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.kashiwagi_miki.pre | 海边的宴席很好开故事头。不过今天谁真经历了什么，得让本人来讲。 |
| 活动后 | festival.sea_boat_banquet.text.kashiwagi_miki.post | 听着听着就想替故事加一道大浪。还是忍住吧，人家普通的一天也挺有意思。 |

### 柏木纱穗｜`npc.kashiwagi_saho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.kashiwagi_saho.pre | 要是看菜单时拿不定主意，可以说说你在犹豫哪一份。我想听听，不打算替你选。 |
| 活动后 | festival.sea_boat_banquet.text.kashiwagi_saho.post | 同一张桌子上，每个人记住的事都不一样。你想讲自己的版本，我愿意听。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.kashiwagi_saho.friend | 你想先吃还是先聊？我有自己的偏好，但这次真的想听你的选择。 |
| 真实交往同行 | festival.sea_boat_banquet.text.kashiwagi_saho.dating | 我有点在意你是否也觉得这晚特别。你可以慢慢回答，不必挑我爱听的。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.kashiwagi_saho.married | 我想把今天记成只属于我们的一小段。不过你记住的细节，可能和我的很不一样。我也想听。 |

### 柏木铃｜`npc.kashiwagi_suzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.kashiwagi_suzu.pre | 盘子边上的花纹，像把海围成一小圈。我想先看它，不急着看很远。 |
| 活动后 | festival.sea_boat_banquet.text.kashiwagi_suzu.post | 我在想，如果把海画在纸边上，剩下的位置就能画今天坐着的人。 |

### 黑川源藏｜`npc.kurokawa_genzo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.kurokawa_genzo.pre | 岸上的桌子做得挺结实。可人是来吃饭的，我也不能光盯着桌脚看。 |
| 活动后 | festival.sea_boat_banquet.text.kurokawa_genzo.post | 听人聊得投入，才发现茶早就喝完了。这样的宴席，不需要什么精巧机关。 |

### 黑川铃音｜`npc.kurokawa_suzune`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.kurokawa_suzune.pre | 餐布上的线条很简单，放在海边正好。我有一点喜欢这种不用挤满的装饰。 |
| 活动后 | festival.sea_boat_banquet.text.kurokawa_suzune.post | 想记住的颜色多了，反而不知从哪一笔开始。我先留住印象最清楚的一处。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.kurokawa_suzune.friend | 想一起看看餐布的图案吗？你不做饰品，也可以只说看起来喜欢哪一处。 |
| 真实交往同行 | festival.sea_boat_banquet.text.kurokawa_suzune.dating | 今天我想多和你说几句话。没有要请你帮忙的事，就是想靠近你的生活一点。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.kurokawa_suzune.married | 今天我想多说一点自己的喜好。你愿意听，我就慢慢讲，不急着把话留到下次。 |

### 片桐岳｜`npc.katagiri_gaku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.katagiri_gaku.pre | 坐着吃饭也能认真？当然能！你看，我连要先尝哪份都……还没决定。 |
| 活动后 | festival.sea_boat_banquet.text.katagiri_gaku.post | 本来想讲个像样的感想，最后只说出好吃。简短一点，也不算没诚意吧。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.katagiri_gaku.friend | 我讲东西容易讲得太满。要是说烦了，你就喊停，别勉强当我的观众。 |
| 真实交往同行 | festival.sea_boat_banquet.text.katagiri_gaku.dating | 和你同桌时，反而想不出平常那些热闹话。那我直接说，今天很高兴。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.katagiri_gaku.married | 我想告诉你今天最得意的一件小事。没有特别厉害，可就是想先跟你讲。 |

### 森田哲夫｜`npc.morita_tetsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.morita_tetsuo.pre | 桌边留了位置，端着盘子的人能过去。坐下以后，才知道这点空隙有用。 |
| 活动后 | festival.sea_boat_banquet.text.morita_tetsuo.post | 看了一晚上别人怎么用桌椅。不是挑毛病，做东西的人也得有这种时候。 |

### 森田文枝｜`npc.morita_fumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.morita_fumie.pre | 我喜欢亮一点的餐布，摆在海边不怕抢眼。颜色热闹，饭吃得也有兴致。 |
| 活动后 | festival.sea_boat_banquet.text.morita_fumie.post | 别人觉得这配色太鲜，我倒喜欢。来赴个宴，不必连审美都排成一队。 |

### 森田真帆｜`npc.morita_maho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.morita_maho.pre | 一起看菜单吗？你说想吃哪份，我说我想吃哪份，别猜来猜去的。 |
| 活动后 | festival.sea_boat_banquet.text.morita_maho.post | 刚才差点顺手挪桌子，想想还是先问坐着的人。我自己觉得方便，可不够。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.morita_maho.friend | 你想看远一点，还是聊点近处的事？说出来，我们挑一个都乐意的。 |
| 真实交往同行 | festival.sea_boat_banquet.text.morita_maho.dating | 今晚想多陪你一会儿。你若想换话题、换位置，都直接告诉我。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.morita_maho.married | 今天我有点想只顾自己喜欢什么，也想知道你喜欢什么。来，我们各选一件说说。 |

### 滨野庄吉｜`npc.hamano_shokichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.hamano_shokichi.pre | 今天的故事从一顿普通的饭讲起。要是我忍不住添浪，你们记得提醒一声。 |
| 活动后 | festival.sea_boat_banquet.text.hamano_shokichi.post | 有人听完还想问点琐碎的事，我倒挺高兴。原来不夸张，也能讲得下去。 |

### 滨野凑｜`npc.hamano_minato`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.hamano_minato.pre | 宴会开始前也能先歇会儿。事情该准备的都准备了，不用把空闲也赶着用完。 |
| 活动后 | festival.sea_boat_banquet.text.hamano_minato.post | 大家吃得不算快，挺好。这顿饭要是只剩一个“赶上了”，未免太亏。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.hamano_minato.friend | 坐着看海不用有成果。你今天若只想歇一会儿，我们就把这一会儿留着。 |
| 真实交往同行 | festival.sea_boat_banquet.text.hamano_minato.dating | 和你一起，连等下一句话也不觉得空。我想慢一点，你着急时就告诉我。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.hamano_minato.married | 我现在想吃慢一点，也想听你说话。要做的事等会儿再想，这点空闲我愿意多留给你。 |

### 滨野小凪｜`npc.hamano_konagi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.hamano_konagi.pre | 外公说故事这次会短一点。我想先听完，再决定他有没有把“一点”说大了。 |
| 活动后 | festival.sea_boat_banquet.text.hamano_konagi.post | 我记住了一个普通的细节。寄给爸爸妈妈时，不用把每件事都写成大冒险。 |

### 早濑诚一｜`npc.hayase_seiichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.hayase_seiichi.pre | 集合的位置要说明白。只说海边那么大一片，第一次来的人可猜不出来。 |
| 活动后 | festival.sea_boat_banquet.text.hayase_seiichi.post | 听故事的时候，我差点也去核对路线。今晚不是通路调查，先让人讲完。 |

### 早濑梓｜`npc.hayase_azusa`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.hayase_azusa.pre | 把盘子换个方向看，颜色都变了。要不要试一下？不喜欢再转回来就好。 |
| 活动后 | festival.sea_boat_banquet.text.hayase_azusa.post | 今天想试的小主意不少，真正做的倒没几个。坐着看海，也能占掉好一阵子。 |

### 早濑树｜`npc.hayase_itsuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.hayase_itsuki.pre | 我留在岸上看。不是不敢坐船，只是想把近处那几道水纹看清楚。 |
| 活动后 | festival.sea_boat_banquet.text.hayase_itsuki.post | 我说只看一会儿，后来还是坐久了。也没什么不好，反正今天就是来玩的。 |

### 田所仁｜`npc.tadokoro_jin`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.tadokoro_jin.pre | 一提宴席，我就想起收成。今天先不比谁家种得多，尝味道总行吧？ |
| 活动后 | festival.sea_boat_banquet.text.tadokoro_jin.post | 聊着聊着又想谈田里的事。还好海就在眼前，提醒我偶尔也该看点别的。 |

### 田所澄江｜`npc.tadokoro_sumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.tadokoro_sumie.pre | 今天我想坐着慢慢吃。要问我有没有别的安排，就这一件，已经想好了。 |
| 活动后 | festival.sea_boat_banquet.text.tadokoro_sumie.post | 饭吃完了还舍不得马上走。平常说“有空再坐坐”，今天总算真有这份空。 |

### 田所日和｜`npc.tadokoro_hiyori`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.tadokoro_hiyori.pre | 今天不安排谁先吃完吧？那我就放心慢点吃，别看到我拿盘子就喊比赛。 |
| 活动后 | festival.sea_boat_banquet.text.tadokoro_hiyori.post | 不分输赢的热闹也挺痛快。下次比赛我照样认真，今天这顿先好好记着。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.tadokoro_hiyori.friend | 今天不拉你比赛。想听热闹的事，还是想安静吃，你先挑。 |
| 真实交往同行 | festival.sea_boat_banquet.text.tadokoro_hiyori.dating | 我想认真陪你吃顿饭，输赢先搁一边。你今天想说什么，我听着。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.tadokoro_hiyori.married | 今天就咱俩这样坐着，也不觉得少了点什么。热闹我照样喜欢，这份安静也想和你一起要。 |

### 织部沙耶｜`npc.oribe_saya`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.oribe_saya.pre | 我喜欢餐布碰到盘沿的那一小块颜色。大景色看多了，也想看点近处的漂亮。 |
| 活动后 | festival.sea_boat_banquet.text.oribe_saya.post | 这顿饭吃得舒服。漂亮的摆法有不少，不过我最喜欢的还是能轻松坐着说话。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.oribe_saya.friend | 漂亮的地方不必喜欢得一样。你挑一处你喜欢的，我也想换你的眼光看看。 |
| 真实交往同行 | festival.sea_boat_banquet.text.oribe_saya.dating | 这晚的东西都很合口味，不过我更喜欢和你坐在一起。这个判断很清楚。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.oribe_saya.married | 我喜欢我们各有偏好，还能坐在一起慢慢挑。没必要把两份拼盘都选成一样的。 |

### 织部杏｜`npc.oribe_anzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.oribe_anzu.pre | 今天没有轮到我讲祈愿的规矩。有人问海景好不好，我终于可以只说自己的喜好。 |
| 活动后 | festival.sea_boat_banquet.text.oribe_anzu.post | 我对海上的那些说法不都懂。点心好不好吃倒知道，这个我可以痛快回答。 |

### 橘悠真｜`npc.tachibana_yuma`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.tachibana_yuma.pre | 海边宴会，集合完毕！岸上席也是正式队伍，可别一听留岸就把人叫后勤。 |
| 活动后 | festival.sea_boat_banquet.text.tachibana_yuma.post | 今天没发现秘密航路，倒听到不少小事。这样的记录，也值得好好送达。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.tachibana_yuma.friend | 同行任务没有隐藏要求。吃饭、看海，或者听我讲个短故事，你选就行。 |
| 真实交往同行 | festival.sea_boat_banquet.text.tachibana_yuma.dating | 今天不把喜欢你说成什么远航计划。我只想和你安安稳稳吃一顿饭。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.tachibana_yuma.married | 今天的记录我想少写点大词。把和你吃饭时想说的几句记下来，已经够我写一页。 |

### 榊怜司｜`npc.sakaki_reiji`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.sakaki_reiji.pre | 我挑能坐着吃的地方。既然叫宴会，就别给每一口点心加个必须参加的环节。 |
| 活动后 | festival.sea_boat_banquet.text.sakaki_reiji.post | 人多确实吵，不过有几段故事听着还行。先别高兴，我没答应以后天天出门。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.sakaki_reiji.friend | 一起坐着还行。别要求我每隔一会儿就发表感想，我有想说的自然会说。 |
| 真实交往同行 | festival.sea_boat_banquet.text.sakaki_reiji.dating | 今天愿意把这段空闲给你。不是需要你带我变热闹，就这样挺好。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.sakaki_reiji.married | 有人陪着还不催我找话题，这种空闲很合我意。你想说就说，不想说也不用怕我觉得无聊。 |

### 片山辰夫｜`npc.katayama_tatsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.katayama_tatsuo.pre | 今天没人请我主持？很好，我可以把一声“请坐”演得特别像一位普通客人。 |
| 活动后 | festival.sea_boat_banquet.text.katayama_tatsuo.post | 光听也挺有趣。就是听到停顿时，总想替讲故事的人补一个漂亮的手势。 |

### 片山文｜`npc.katayama_fumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.katayama_fumi.pre | 宴席上我不和人比吃得快。真要玩个游戏，就先把规则说清，别临时偏袒谁。 |
| 活动后 | festival.sea_boat_banquet.text.katayama_fumi.post | 坐了一阵，倒听出谁讲故事最爱加料。这个我心里有数，就不当场排名了。 |

### 佐伯史郎｜`npc.saeki_shiro`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.saeki_shiro.pre | 海边的小事也值得记录，但今天我没打算开讲座。若讲长了，你可以拦我。 |
| 活动后 | festival.sea_boat_banquet.text.saeki_shiro.post | 我记下的只是今天听到的说法，还算不上验证。用铅笔写，后面也好修正。 |

### 南条律｜`npc.nanjo_ritsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.nanjo_ritsu.pre | 菜单上的“丰盛”具体是哪些？我不是挑剔，只想把自己要选的那一份弄明白。 |
| 活动后 | festival.sea_boat_banquet.text.nanjo_ritsu.post | 记了食物，差点忘记当时在聊什么。今天最有意思的部分，未必都能列表。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.nanjo_ritsu.friend | 如果我又把闲聊讲成记录，你提醒一下。我也想听听你怎么形容这一晚。 |
| 真实交往同行 | festival.sea_boat_banquet.text.nanjo_ritsu.dating | 我原来想说明为什么想和你同行，列到第三点才发现，说想你就够了。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.nanjo_ritsu.married | 我想把今天记下来，可一想到你就在这里，又觉得先聊天更划算。漏掉两项记录也没关系。 |

### 浦田岩男｜`npc.urata_iwao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.urata_iwao.pre | 想登船、想留岸上，都先把自己的意思说出来。安排座位才不会替谁作主。 |
| 活动后 | festival.sea_boat_banquet.text.urata_iwao.post | 大家各自选好了怎么过这一晚，我也省下许多猜测。该检查的事，照旧认真做。 |

### 浦田实｜`npc.urata_minoru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.urata_minoru.pre | 岸上的这一桌我挺喜欢。别忙着劝我上船，我又不是来克服什么难关的。 |
| 活动后 | festival.sea_boat_banquet.text.urata_minoru.post | 留在岸上也没少听故事。我现在最想讲的，是那盆菜苗终于肯长直一点了。 |

### 高桥由纪｜`npc.takahashi_yuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.takahashi_yuki.pre | 名单是用来确认谁到了，不是把所有人安排成一样。想留岸上可以直接登记。 |
| 活动后 | festival.sea_boat_banquet.text.takahashi_yuki.post | 座位和人数都核对过了。接下来若还有空，我想聊一件不需要写在表上的事。 |

### 高桥修｜`npc.takahashi_osamu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.takahashi_osamu.pre | 有海、有饭、有地方坐，这三样就够了。再排满一张日程，反而不好休息。 |
| 活动后 | festival.sea_boat_banquet.text.takahashi_osamu.post | 我把自己的盘子收好了。省力归省力，可不能靠让别人多忙一点来省。 |

### 三枝登志｜`npc.saegusa_toshi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.saegusa_toshi.pre | 我选坐哪儿，会自己看看。你若想帮忙，就告诉我空位在哪里，不必替我定。 |
| 活动后 | festival.sea_boat_banquet.text.saegusa_toshi.post | 今天坐得够久，也聊得够了。何时起身这件事，我还拿得定主意。 |

### 三枝航｜`npc.saegusa_wataru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.saegusa_wataru.pre | 我先问姨母想怎么安排，剩下的时间再挑我自己的位置。名单不必全写别人。 |
| 活动后 | festival.sea_boat_banquet.text.saegusa_wataru.post | 刚才有一段话题我很想听，就留下来听完了。回去时再和姨母互相讲讲。 |

### 野村圭介｜`npc.nomura_keisuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.nomura_keisuke.pre | 今天不用添什么新物件，一家人来这里坐坐就好。我想先把这段时间留出来。 |
| 活动后 | festival.sea_boat_banquet.text.nomura_keisuke.post | 桃记住的事和我看的不太一样。听她讲完，倒像又参加了一遍宴会。 |

### 野村美穗｜`npc.nomura_miho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.nomura_miho.pre | 海边吃饭的叫法，我以前听过另一种。名字不同，大家找座位时倒一样热闹。 |
| 活动后 | festival.sea_boat_banquet.text.nomura_miho.post | 有人问我习不习惯。我想说喜欢今天的宴席，不等于得把别处的习惯忘掉。 |

### 野村桃｜`npc.nomura_momo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.nomura_momo.pre | 我想看海，也想听大家说话。如果贝壳只是摆着让人看，就不拿回家。 |
| 活动后 | festival.sea_boat_banquet.text.nomura_momo.post | 今天有好多喜欢的东西。我先告诉妈妈喜欢哪里，不用每样都装进口袋。 |

### 久野朔｜`npc.kuno_saku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.sea_boat_banquet.text.kuno_saku.pre | 我不登船也能看海。今天没带测量纸，空出来的手正好拿盘子。 |
| 活动后 | festival.sea_boat_banquet.text.kuno_saku.post | 岸边坐着看，水还是一直在动。不必总换地方，才能记住一段时间。 |
| 普通／好友同行 | festival.sea_boat_banquet.text.kuno_saku.friend | 这里看得见海，也听得见你说话。一起坐着，不必非有个计划。 |
| 真实交往同行 | festival.sea_boat_banquet.text.kuno_saku.dating | 今天想看的东西很多，但我选了和你一起看。是这个意思，没有别的。 |
| 当前配偶同行 | festival.sea_boat_banquet.text.kuno_saku.married | 现在不想量水面，也不想找路。我想陪你坐着。这样的时间，待久一点也好。 |

新增166条：56×2条前后对白＋18×3条同行分支。旧主持、规则、胜负、两态和少数人物专属节点仍按各自硬条件调用，不由新基础句代替。


# V1.2 年度扩展

## 海上舟宴

### B套：桌边故事卡

候选入口：`festival.sea_boat_banquet.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“桌边有三张故事卡，想听哪张就指哪张。今天想安静吃，也没人催你开口。”

**本段岗位**：主持滨野庄吉；主持与原节目表演实体承担演示。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 风、餐具、归途三张故事卡放在桌面，岸席与船上提供同样内容。
2. 玩家选一张，显示对应短故事；也可选“安静待会儿”而不播任何故事。
3. 餐桌画面停留，故事结束后只记录选择，不切换船舱或强制登船。

| 选择 | 确认反馈 |
|---|---|
| 风 | 有一回晾的布老往一边跑。我转着绳找了半天，最后只是把夹子换了个位置。 |
| 餐具 | 分碗时多留了一摞，数来数去以为少了。后来发现，我把自己面前那只也算进去了。 |
| 归途 | 回去时总想再聊两句，话题就跟脚步一样慢。门口把话说完，倒比一路赶着说省心。 |
| 留白／不选了 | 这一页留着空白也可以。 |

另可选择“安静待会儿”：不播放故事，不视为缺失或失败。

**主持收尾**：“桌边的小节目就到这里。接下来吃点东西、看看眼前，哪一样都好。”

**预告邮件附文**：今年船上与岸席都放了桌边故事卡，可选普通生活小故事，也可安静用餐。
### C套：分餐色签

候选入口：`festival.sea_boat_banquet.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“今天多了几张桌签。先挑喜欢的样子，想吃哪一份，还是等分餐时自己说。”

**本段岗位**：主持滨野庄吉；主持与原节目表演实体承担演示。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 餐巾依次折成扇形、平角和小三角，只展示，不要求玩家操作。
2. 叶纹、格纹、素面三种桌签与餐巾并列。
3. 玩家选一张作年度记号；桌签不改变清淡、丰盛、甜点的分餐选择。

| 选择 | 确认反馈 |
|---|---|
| 叶纹 | 叶纹签放在纪念页中。 |
| 格纹 | 格纹签放在纪念页中。 |
| 素面 | 素面签放在纪念页中。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“小桌签记好了。它管好看，盘里吃什么可不由它作主。”

**预告邮件附文**：今年增设餐巾折形展示和纪念桌签；岸席同样齐全，分餐仍可自由选择。

### 56人年度主题对白

B/C句均用于已公布主题、核心开始前；不要求恋爱，不消耗每日普通交谈次数。

| 人物 | B套 | C套 |
|---|---|---|
| 朝仓正臣 | 故事卡也有安静这一项，很妥当。安排一桌人吃饭，不该顺手替大家安排想说的话。 | 桌签用素面就好，清楚又不抢菜色的风头。我会把自己那份饭也列进安排里。 |
| 朝仓直央 | 风、餐具、归途，看着都很普通，倒不好猜你的选择。我有点想听你怎么挑。 | 我偏向格纹，理由暂时保留。你可以选自己的，不必把这张小纸也当成我的暗示。 |
| 朝仓千夏 | 我要选餐具！先声明，碗不会突然开口，真开口了也别急着认定是我在捣鬼。 | 餐巾还能折出样子？我想看。可别折得太像点心，结衣认真夸好吃的时候就难解释了。 |
| 久世守一 | 让我选餐具的故事吧。听风还要竖耳朵，听餐具，至少眼前就有个碗可以认。 | 素面挺好，找起来省事。我挑桌签很快，挑吃什么可别催，这两件事差得远。 |
| 久世小澄 | 归途。普通人回到熟悉地方，也有值得讲的事。不过只听就好，我不交自己的故事。 | 叶纹吧。只是喜欢那个样子，不必替它找一层寓意。餐巾怎么折，我倒想看清楚。 |
| 藤野宗平 | 桌边故事，小中见大！嗯，牌上已经讲得够清楚了，我就不再给它加一个长标题。 | 格纹排开该挺精神。不过这是各自的桌签，不能为了整齐要求大家都听我的。 |
| 藤野春枝 | 我想听餐具，说不定是只普普通通的碗。听故事不用猜谁家发生过，省心多了。 | 叶纹和素面我都喜欢，等看过再定。宗平那张让他自己选，夫妻也不必配成一套。 |
| 松原恒介 | 三张故事卡可以轮着用，这主意不错。我要听餐具那张，旧碗要是还有用途就别急着扔。 | 格纹好辨认。桌签不是加菜的凭据吧？我先问明白，省得挑半天，算盘打错地方。 |
| 松原纪子 | 我选风。平时听广播总会顺手找零食，这次故事就在桌边，倒省得我分两头忙。 | 我想看餐巾怎么折，学不学得会另说。你先挑桌签，我忍住，不替你把后半句说完。 |
| 松原晴人 | 归途听着适合压低一点声音讲，不过我还没听，先不夸它。好听的话，夸奖留到后来。 | 选叶纹吧，摆在饭菜旁挺清爽。名字叫分餐色签，我刚看清，原来不会多分一份甜点。 |
| 松原莉央 | 餐具那张。如果故事讲得太长，我就先吃饭；选了卡片，也没答应把菜放凉。 | 格纹。好认，不容易拿错。你要是犹豫就慢慢选，菜的口味和这个又没有关系。 |
| 松原叶太 | 我宣布选择风之卡！就是桌上的风字那张，不用登船也能听吧？那我在这里等故事。 | 叶纹桌签，冒险队长的宴会记号！不加分我也要，吃饭又不是每一口都得算成绩。 |
| 花井庄吾 | 我听餐具。菜进了不同的碗，吃着心情都不一样，真要讲起这事，我也有不少话。 | 先选吃什么，再选桌签，这顺序对。我想看餐巾折形，可别把尝菜的时间全占了。 |
| 花井佳乃 | 归途那张听着就好聊。不过别担心，我不会看谁挑同一张，就把两个人凑成一对。 | 格纹好认。我想看折餐巾，平时忙着招呼大家，今天也想认真看一回这点小花样。 |
| 花井结衣 | 我选餐具！说不定能听到一把勺子的事。只是普通故事？普通勺子也很忙呀。 | 叶纹配清淡餐挺好看。不过我可能会选甜点，桌签喜欢什么就选什么，别让它替嘴作主。 |
| 花井悠 | 餐具的故事我想听，菜单画表情不稀奇，碗要是有自己的想法呢？我知道，是我乱想的。 | 格纹吧。我会先把自己要吃的那份选好，不能只顾看餐巾，等会儿又盯着姐姐的甜点。 |
| 水泽修吾 | 我想听风那张，不打算从里面找结论。原来桌边坐一坐，也可以只听一段小事。 | 素面就很好。餐巾展示我也想看，这一项不用我给出什么解决办法吧？那正合适。 |
| 水泽奈绪 | 归途让我有点好奇。不是要出去多远才配讲，我也想听听普通人怎样度过回家的那段时间。 | 我选叶纹，还想看看餐巾是从哪一折变出形状的。看慢一点也行，我不赶着学会。 |
| 水泽透 | 餐具。要是普通短故事，就不必先猜它想告诉我们什么道理。我想听它把事情讲清。 | 素面。纸签管记号，餐巾管展示，饭管好吃，分工明白，看着就比混在一起省事。 |
| 柏木信彦 | 我想听餐具那张，看看讲述者从哪一步说起。故事短，也不能把别人理解所需的一步省掉。 | 三种纹样不分高低，这句我看明白了。选格纹只是偏好，不打算给自己的答案写说明。 |
| 柏木美纪 | 归途那张我很想听。普通事情里的一句停顿，也许比我现编的漂亮结尾更有意思。 | 餐巾折形适合用眼睛看，我先不替它编一个人物。选个叶纹桌签，留点想象的地方。 |
| 柏木纱穗 | 你选哪张我会想知道，不过不用现在回答。我想听归途，听完以后也不必交一份感想。 | 我喜欢格纹，位置清楚。你的桌签放哪里，由你自己决定；我会记住，不擅自挪动。 |
| 柏木铃 | 我想听风。风看不见，故事里会有一扇开着的窗吗？没有也行，我可以自己想。 | 素面像一张小小的空地。桌签不用画满，我想给那个没有画出来的东西留位置。 |
| 黑川源藏 | 餐具吧，用久的东西总有些说头。不过故事就是故事，别听两句就急着拿工具去改。 | 格纹清楚。餐巾折得好不好，得看成形后的样子；只冲着名字夸，我可夸不出来。 |
| 黑川铃音 | 归途那张，我有点想听。不过不用先告诉我结尾，我喜欢沿着前面的细节慢慢猜。 | 叶纹的线条让我想多看一会儿。餐巾折形也有边角要照顾，做细小东西时我很在意这个。 |
| 片桐岳 | 我选餐具！小东西用起来顺不顺手，能说的可不少。先听人家的，我不抢着讲我的。 | 格纹吧，挺利落。我想看餐巾怎么折，软的东西和金属不一样，不能拿熟手的架势乱说。 |
| 森田哲夫 | 餐具合适。桌上天天见的东西，谁用着顺手，谁觉得碍事，问起来都是不同的故事。 | 素面就行。我会看看餐巾的折法，展示归展示，可别把普通吃饭也弄得无处下手。 |
| 森田文枝 | 风那张听着有意思。不必是远方的风，家门口吹得头巾乱跑，也够人笑一阵了。 | 叶纹吧，看样子顺眼就选。和哲夫那张不一样也没关系，我们吃饭又不用配统一颜色。 |
| 森田真帆 | 我要听餐具，看别人怎么用自己天天摸的东西。先听完，手痒想改也得问过人家。 | 我想看折餐巾，换个材料挺有意思。桌签选格纹，简单直接，不用猜哪一张是我的。 |
| 滨野庄吉 | 归途，我能讲的可多了。不过今天有现成故事卡，先听人家的，别又让我越讲越远。 | 素面就好，饭桌上最该显眼的还是菜。我倒想看看，一块餐巾能折出多少花样。 |
| 滨野凑 | 风那张吧，听着不费劲。也可以不听？挺好，我先坐会儿，再决定耳朵想不想忙。 | 素面，省得我挑太久。吃哪份还没定，别催我，桌签总比饭少一个香不香的问题。 |
| 滨野小凪 | 我想选归途。是每天都走的那种吗？先不用告诉我，我听的时候会记住它从哪里开始。 | 我想看叶纹桌签。选甜点还是选叶纹是两次选择，对吧？这回我可先把规则问清楚。 |
| 早濑诚一 | 风的故事不等于天气记录，我知道。既然写了普通生活，就按故事听，不拿来替今日安排下判断。 | 格纹。分餐和记号各有用途，这样写清楚很好；至于我偏爱哪种纹样，不是别人的规矩。 |
| 早濑梓 | 我想听风，说不定它只把一张纸吹歪了一点。小事情我也喜欢，不一定非得惊天动地。 | 叶纹！餐巾要是折得有点歪，也许像一片奇怪的叶子。不过先看人家怎么展示再说。 |
| 早濑树 | 我选风。不是准备做什么记录，只想听听。不过故事里有我没想过的细节，我也会记得。 | 格纹挺好。我想看餐巾从一块平布变成立起来的样子，别叫我小孩子玩具，我是真的好奇。 |
| 田所仁 | 归途那张吧。忙完回去想着吃什么，这样的小事我熟，听别人讲说不定还有不同的滋味。 | 我选叶纹，摆在饭旁边挺合适。丰盛那份也让我惦记，桌签再漂亮，总得先吃饱嘛。 |
| 田所澄江 | 餐具那张我想听。可别因为名字不热闹就小看它，广播里一只碗都能让我听得忘了手边的事。 | 素面好，饭菜颜色已经够多了。我想先看折餐巾，学不学另说，好看就值得看一眼。 |
| 田所日和 | 风那张！不过这回不比谁先听懂，连我都知道，吃饭时耳朵不用也冲第一。 | 格纹，清楚痛快。我选丰盛还是甜点还得想想，桌签可别替我把这场较量判完了。 |
| 织部沙耶 | 餐具。我在意盛放的样子，也想听人怎么描述手里的一只碗，未必要讲出大道理。 | 叶纹配桌面很好看，我会选这个。餐巾折形我想慢慢看，柔软的东西自有它的样子。 |
| 织部杏 | 归途吧。别因为我在神社工作，就等着听什么玄妙解释，我只是想听一段吃饭时合适的故事。 | 素面。要是有人问它代表什么好运，我就照实说：代表我喜欢素面，别再添一层了。 |
| 橘悠真 | 风之篇，听着正适合开场！放心，我知道是普通生活故事，夸张的名字只是我自己叫着高兴。 | 格纹，像给宴会任务盖个记号。任务内容很简单：好好吃饭，别把餐巾当成待取送的包裹。 |
| 榊怜司 | 有保持安静这一项，我已经满意一半了。真要听就选餐具，短一点的小事比较合胃口。 | 素面。我想看餐巾折形，手上有趣的功夫比热场话好看；只是看，别顺手给我报个表演。 |
| 片山辰夫 | 归途！三个字也能作隆重的开头。咳，今天是听故事，我先把我的登场姿势收一收。 | 我看那餐巾折形就很适合一个停顿。桌签选格纹，纹样不用抢戏，给表演留点余地嘛。 |
| 片山文 | 三张卡都不计分？那我选餐具。别说年纪大就该喜欢归途，我想听什么自己知道。 | 格纹。餐巾展示没输赢，我就专心看手法；吃饭也不用让着我，喜欢哪份我会直说。 |
| 佐伯史郎 | 风，我很容易顺着这个字讲远。不过卡上说生活短故事，我先把观察问题留在口袋里。 | 叶纹让我想看线条如何简化，但这只是纪念纹样，不能拿它当植物辨认图。喜欢就好。 |
| 南条律 | 我选风。先确认一下，是普通叙事，不记录实际风向？明白，那我这次可以不拿笔。 | 格纹吧，重复的间距看着舒服。餐巾演示我想看动作次序，不过不必把人家问成实验记录。 |
| 浦田岩男 | 餐具那张。有些东西换过几个人的手，用法也跟着变，这类普通故事我愿意听。 | 素面就够认了。餐巾柔软，折起来和木片不是一路，我想看看，先不急着猜它怎么站稳。 |
| 浦田实 | 归途挺好，走回熟悉的地方也有意思。我就在岸席听，故事卡可不会要求我先上船。 | 叶纹桌签正合我意。我在岸席看折餐巾就好，选个记号，可不附赠登船决心。 |
| 高桥由纪 | 餐具。我对名字普通的故事反而有点兴趣，最好能安心听一会儿，不同时核对一沓名单。 | 素面吧，记号清楚就行。餐巾展示的那段，我想把名单收好，认真看一次别人怎么折。 |
| 高桥修 | 我看中的是保持安静。不是对故事有意见，吃饭的时候，嘴也可以只干一份活。 | 素面，选得省事。餐巾要折几道我可以看，真轮到吃饭，展开这一道总归少不了。 |
| 三枝登志 | 归途吧，别人怎样过日子我愿意听。可别听完就替我总结，老人家都喜欢哪个结尾。 | 叶纹我喜欢，甜点那份也想吃。这两样都让我自己选，问清就好，不用提前替我排除。 |
| 三枝航 | 我想听餐具那张。平时清单总是记事情，坐在桌边听一件物品的故事，也算换个角度。 | 格纹，边界清楚。我会看餐巾展示，但不把每一折记成待办，出来吃顿饭可以轻松点。 |
| 野村圭介 | 餐具那张吧。我不会讲很热闹的故事，听一件日常小物怎么陪人吃饭，应该挺亲切。 | 素面就好。折餐巾的细节我想看看，普通东西变个样子，未必需要多花什么钱。 |
| 野村美穗 | 归途这个名字让我有点好奇。每个人说回去，想到的可能不同，故事不必替我们选一个答案。 | 叶纹挺好。今天我就按自己的喜欢挑，也想看看别人不同的桌签，不用配得一模一样。 |
| 野村桃 | 我选餐具！故事里要是有个小碗，我想知道它装过什么。只是听，不是真的带个碗回家。 | 叶纹像小小的叶子餐桌。我想看餐巾怎么折，先用眼睛记，不能乱动别人正在吃的那一块。 |
| 久野朔 | 风。标题不用长，讲清一个小地方就够。听完想不想说话，到时再看。 | 素面。记号能认出来就够。我想看折起来的边线，不一定想照着做。 |


## 个人剧情挂接

每条只在原事件真实完成、当前关系合格且玩家主动选择回顾时调用；细节条件见10号文件与JSON。

| 人物 | 原事件ID | 事件 | 当前关系要求 | 对白 |
|---|---|---|---|---|
| 朝仓直央 | npc.asakura_nao.heart_04 | 第三种回答 | 不限当前关系 | 舟宴列了几种选择，我就想到小澄把我的两个安排都拨开的那回。清单写得漂亮，也不能把人家的答案关在里面。 |
| 朝仓直央 | npc.asakura_nao.heart_14 | 不是两个选项 | 当前与该NPC交往或已婚 | 今天谈想吃什么，我就想到那回谈生活。我列的两个方案都方便自己，你听出来了吧？那次总算也把舍不得的习惯说清了。 |
| 久世守一 | npc.kuze_moriichi.heart_06 | 祖父没有替她答应 | 不限当前关系 | 一说同行，我便想起那回有人把我和小澄算作一份邀请。老头子演得像只听懂自己的，她一下就拆穿，倒省了我继续装。 |
| 藤野春枝 | npc.fujino_harue.heart_02 | 不是来找村长 | 不限当前关系 | 有空坐着聊，我就想到你单纯来找我的那回。我连办事纸条都准备好了，倒闹个笑话。后来聊的闲事，比替宗平接话有趣。 |
| 松原恒介 | npc.matsubara_kosuke.heart_04 | 说不清的人情账 | 不限当前关系 | 坐下来闲聊，倒让我记起那笔没说清的人情账。你帮着听明白，不是替谁付钱。把还款说清之后，朋友的话也好接多了。 |
| 松原纪子 | npc.matsubara_noriko.heart_04 | 被抢走的半句话 | 不限当前关系 | 选餐盘前先把话听完，这一点会让我想起莉央问事那回。我抢着猜她的后半句，结果还得请她重说。嘴快也不总省时间。 |
| 松原纪子 | npc.matsubara_noriko.heart_10 | 今天带自己喜欢的 | 不限当前关系 | 我看见菜单就想起那回和朋友小聚，带的是自己爱吃的。今天若聊口味，我也先讲自己的，家里几张嘴不用全排在我前面。 |
| 松原晴人 | npc.matsubara_haruto.heart_04 | 两头都说好了 | 不限当前关系 | 邀人之前先把时间看好，我可吃过这个亏。帮结衣和看店都答应了，解释得又花，结果她以为我在说一道菜，真把我噎住了。 |
| 松原晴人 | npc.matsubara_haruto.heart_06 | 这一份不是顺手 | 不限当前关系 | 看到拼盘，就想起那次先聊了一堆古怪搭配，才承认那份是特地给你留的。那一回解释得慢，吃东西倒没耽误我们说笑。 |
| 松原晴人 | npc.matsubara_haruto.heart_16 | 标签写反了 | 该NPC为当前配偶 | 一选口味，我就想起家里那两包被我写反的点心。名字起得再动听，打开还是要对上实物。后来重写标签，咱们又起了一轮大名字。 |
| 松原莉央 | npc.matsubara_rio.heart_12 | 偏偏选错口味 | 当前与该NPC交往或已婚 | 挑吃的就容易想起那回，我说得那么有把握，口味还是猜错了。后来换过来再问清楚，比我继续解释有用，虽然当时挺没面子的。 |
| 花井庄吾 | npc.hanai_shogo.heart_02 | 认错的一碗面 | 不限当前关系 | 一提挑口味，我就记起那份凭老习惯准备的吃食。熟客也能今天想吃别的，我再熟悉他的嘴，也得先问今天这一句。 |
| 花井佳乃 | npc.hanai_kano.heart_04 | 不是每张同桌都是约会 | 不限当前关系 | 一看同桌，我就想起那回猜错的热闹。人家凑着核对合租东西，我倒先编出约会，怜司那句吐槽可真不客气。今天先听人自己说。 |
| 花井结衣 | npc.hanai_yui.heart_04 | 你说的是老味道 | 不限当前关系 | 一边吃一边聊天，常会把我的脑筋带去锅边。晴人那回说老默契，我已经在列旧配方的材料了，难怪他解释得那么费劲。 |
| 花井结衣 | npc.hanai_yui.heart_10 | 特地想再吃一次 | 不限当前关系 | 舟宴可以慢慢吃，让我想到和你度过的那个普通下午。不赶下一道，也不用替新品打分，我才发现自己还想再有这样一段时间。 |
| 花井结衣 | npc.hanai_yui.heart_12 | 不是饭菜的意思 | 当前与该NPC交往或已婚 | 坐着谈口味，我总会想起那回约会。你明明在夸我，我却分析起做法；说到一半才听懂，后来那句喜欢，可没有再讲成配方。 |
| 花井悠 | npc.hanai_yu.heart_08 | 不一样的口味 | 不限当前关系 | 选拼盘让我想到桃不爱我最喜欢的那一口。我当时还以为谁都会喜欢，后来各选各的再聊，才知道不一样也有好多话可说。 |
| 水泽修吾 | npc.mizusawa_shugo.heart_04 | 不能立刻回答的担心 | 不限当前关系 | 美穗说担心那回，我太快拿出了建议，后来才把话听完。宴席上人人都有话，我也得记着，轮到别人说时，先别急着找结论。 |
| 水泽透 | npc.mizusawa_toru.heart_06 | 要听节目就坐近点 | 不限当前关系 | 那段节目，我记错了，你也没猜中。播放器倒没毛病，错的是我们两个信心太足。宴席上讲起小故事，我就想起那一回。 |
| 水泽透 | npc.mizusawa_toru.heart_14 | 不小心录下的笑声 | 当前与该NPC交往或已婚 | 我们试录音，准备好的话没留下，调试失败的笑声倒录进去了。后来争哪句吐槽该删，我也没想到会这么认真。桌边的小事，有时比预备好的故事好听。 |
| 水泽透 | npc.mizusawa_toru.heart_20 | 节目里的坏主意 | 该NPC为当前配偶 | 那段广播被我们改得越来越离谱，连原结尾都忘了。修法不行这点，我仍然坚持；你编的结局倒值得再听一遍。今天若聊故事，可别又从修理开始。 |
| 柏木美纪 | npc.kashiwagi_miki.heart_02 | 多出来的一只猫 | 不限当前关系 | 我添进去的那只猫，你还记得呀。桌边讲故事确实容易越讲越热闹，不过哪段是编的，我可得先说清。 |
| 柏木美纪 | npc.kashiwagi_miki.heart_10 | 照原来的话讲 | 不限当前关系 | 那段原话里不太顺的停顿，我和你再读时反而舍不得删。桌边说自己的日子，不必个个都讲成漂亮文章。 |
| 柏木纱穗 | npc.kashiwagi_saho.heart_04 | 留好的座位 | 不限当前关系 | 那天你换个空位，我竟追问起理由。宴席上空着的座位很多，我仍会留意你坐哪儿，但不该替你选。 |
| 柏木纱穗 | npc.kashiwagi_saho.heart_12 | 还要再确认一次 | 当前与该NPC交往或已婚 | 那次被招呼打断，我追问了太多。说清以后还能继续原本的小活动，我很珍惜；在宴席上，也不必拿旁人来排我们的先后。 |
| 黑川铃音 | npc.kurokawa_suzune.heart_12 | 不是顺路 | 当前与该NPC交往或已婚 | 那次我约你，没有作品要请你看，只是想一起待一会儿。像今天聊些普通小事，也可以很认真，不必每回先找个理由。 |
| 黑川铃音 | npc.kurokawa_suzune.heart_18 | 今天先到这里 | 该NPC为当前配偶 | 沙耶临时追加的那笔，我只接下能做好的一部分。今天聊起这件事，还是觉得把范围说明白，才有余地坐下来听你说话。 |
| 片桐岳 | npc.katagiri_gaku.heart_14 | 饭桌上的正式介绍 | 当前与该NPC交往或已婚 | 那顿家宴我说得太郑重，师傅问的却是普通日子。看见宴席就想起来，和你吃顿饭，真不用把每一句都练得像交作品。 |
| 森田哲夫 | npc.morita_tetsuo.heart_06 | 做得太快的承诺 | 不限当前关系 | 那次交期，我答应得太快，回头还得和文枝重新核对。今天谈起这事，觉得家里原先约好的事，也该当回事。 |
| 森田真帆 | npc.morita_maho.heart_06 | 不等猫也行 | 不限当前关系 | 等猫那次，它没来，我也没觉得白等。今天饭桌边聊起来还是这句话：想和你待一会儿，不一定得先有件东西要做好。 |
| 滨野庄吉 | npc.hamano_shokichi.heart_02 | 越讲越大的浪 | 不限当前关系 | 小凪掰着指头问浪到底多高，我那故事就没法继续长高了。宴席上聊旧事，你听见我添油，可得让我把真记得的那段讲清。 |
| 滨野庄吉 | npc.hamano_shokichi.heart_04 | 真正帮过忙的人 | 不限当前关系 | 岩男提醒那回，我才发现自己总把旁人出力的部分漏了。一起吃饭能凑成一桌，故事里也该让大家各有把椅子。 |
| 滨野庄吉 | npc.hamano_shokichi.heart_08 | 不夸张的一天 | 不限当前关系 | 那回认真听凑讲一天怎么过，我也听进不少小事。今天桌边有这么多人，不能一听到平淡二字，就又拿我的旧故事盖过去。 |
| 滨野庄吉 | npc.hamano_shokichi.heart_10 | 照这样记就好 | 不限当前关系 | 你帮我记的那段，删掉一点夸张，留下某人请大家吃饭，我反而记得更清楚。舟宴嘛，说到底我也喜欢有人坐下来一起吃。 |
| 滨野凑 | npc.hamano_minato.heart_06 | 这一会儿不赶 | 不限当前关系 | 那份冷点心，就是想找你坐着吃，没藏什么没做完的工作。桌边闲聊让我想起那一会儿，安静也不必急着找话补上。 |
| 滨野凑 | npc.hamano_minato.heart_14 | 不出发的纸旅行 | 当前与该NPC交往或已婚 | 看风景卡那回，远处的样子和眼前的日子，我都喜欢。今天在这里吃饭也挺好，不用走多远，才算我们一起有过新的见闻。 |
| 滨野凑 | npc.hamano_minato.heart_16 | 盛多了的那一份 | 该NPC为当前配偶 | 农场吃饭那次，我给两个人都盛多了，分清份量才省心。说到宴席，我还得记着先问，你和我的肚子可没约好一样大。 |
| 滨野凑 | npc.hamano_minato.heart_20 | 看不完的纸旅行 | 该NPC为当前配偶 | 那叠风景卡还没看够，就到了吃点心的时候。我们各留了个想再聊的问题，我喜欢这样，饭桌不用每次把话都说到结束。 |
| 滨野小凪 | npc.hamano_konagi.heart_04 | 浪又长高了一点 | 不限当前关系 | 外公的浪高变来变去，我记的也有一处不确定。桌边再讲到那段，我会先说哪句记不清，不能只查别人的错。 |
| 田所澄江 | npc.tadokoro_sumie.heart_02 | 听得比谁都认真 | 不限当前关系 | 我嫌广播故事夸张，却一个细节没落下，你可抓得准。桌边有人讲小事，我也爱听，听得认真又不是什么丢脸的事。 |
| 田所澄江 | npc.tadokoro_sumie.heart_06 | 他不喜欢的惊喜 | 不限当前关系 | 我照自己口味准备惊喜，仁却不习惯，我们那回才把喜欢怎么庆祝说清楚。宴席这么多选择，合不合口味，总得问本人。 |
| 田所日和 | npc.tadokoro_hiyori.heart_12 | 输了也想再待一会儿 | 当前与该NPC交往或已婚 | 那次小竞赛输了，我没急着再来，倒想先和你坐着吃东西。来宴席想起这件事还挺高兴，原来多待一会儿也不用找个对手。 |
| 田所日和 | npc.tadokoro_hiyori.heart_16 | 这顿饭不计分 | 该NPC为当前配偶 | 农场那顿饭，我连夹菜也要比，差点把自己的菜掉回去。说到分餐我就想笑，喜欢的菜分享出去，可不是给谁判了输赢。 |
| 田所日和 | npc.tadokoro_hiyori.heart_18 | 先听完再站起来 | 该NPC为当前配偶 | 你讲那点分歧时，我差点立刻站起来，后来先问要不要我插手。今天桌边聊起来，我也能有立场，又不急着替你把话接完。 |
| 织部沙耶 | npc.oribe_saya.heart_12 | 先尝我喜欢的这一口 | 当前与该NPC交往或已婚 | 舟宴能各选口味，我挺喜欢。记得那回偏酸的小食吧？我们各留喜欢的部分，谁也没装作口味完全一样，吃得倒自在。 |
| 榊怜司 | npc.sakaki_reiji.heart_14 | 不需要每天一起出门 | 当前与该NPC交往或已婚 | 舟宴有同行也有独处，我想到咱们谈活动偏好的那次。一起过日子不是每段时间都得同一个安排，想共处就好好约，不靠猜的。 |
| 南条律 | npc.nanjo_ritsu.heart_12 | 漏听的那一句 | 当前与该NPC交往或已婚 | 舟宴留着聊天的工夫，我想起那次约会。你示意有话，我终于把笔停下来听；后来还问研究话题能不能下次接着讲，倒真的很像我。 |
| 南条律 | npc.nanjo_ritsu.heart_14 | 不是研究同伴 | 当前与该NPC交往或已婚 | 同行不一定是来帮忙，这句话让我想起向前辈介绍咱们关系的那次。我也和你谈了为什么想介绍准确；这件事比补一长串说明重要。 |
| 浦田岩男 | npc.urata_iwao.heart_04 | 不只一个人的船 | 不限当前关系 | 今天一提到船，我就想起庄吉托我改那个共用部件。他开口也得先问其他使用者，老熟人能直说不，事情才不至于做完再难为人。 |
| 浦田实 | npc.urata_minoru.heart_04 | 不会的就说不会 | 不限当前关系 | 舟宴一热闹，容易让人以为住海边就什么都会。小凪那回请我教不擅长的事，我说不会，再聊自己懂的植物，她也没因此看轻我。 |
| 浦田实 | npc.urata_minoru.heart_08 | 我不是自嘲那一句 | 不限当前关系 | 在这种海边的节日，我更记得那次玩笑越说越过头。我后来讲清自己不喜欢那个称呼，你也在场；自嘲开过一次，不等于以后都得接着笑。 |
| 三枝登志 | npc.saegusa_toshi.heart_04 | 被换掉的点心 | 不限当前关系 | 舟宴能选口味，这点好。航那回替我换点心，偏偏没先问我想吃什么；后来各留喜欢的一份，不用把同一盘说成人人都合适。 |
| 三枝登志 | npc.saegusa_toshi.heart_10 | 各自忙完再喝茶 | 不限当前关系 | 有空坐着聊，跟咱们那回喝茶一样好。先把各自的事做完，航也去忙他的，碰面再说下回想尝什么点心，不需要特地弄得郑重。 |
| 野村圭介 | npc.nomura_keisuke.heart_04 | 有空却不知道做什么 | 不限当前关系 | 舟宴能只坐一会儿，让我想起美穗邀我闲聊那次。手闲下来反而不知道怎么办，还想找活；后来聊开了，才发觉不用做出什么才配休息。 |
| 久野朔 | npc.kuno_saku.heart_18 | 各自看见的那一段 | 该NPC为当前配偶 | 舟宴可以选同行，也能自己待一会儿。我想到咱们各忙各的那次，说清楚后分开，回农场再讲看见什么；重逢有话说，不需要先有一场冷战。 |

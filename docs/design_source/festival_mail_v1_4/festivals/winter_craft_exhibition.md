# 冬物产与工艺展

`festival.winter_craft_exhibition`｜设计提案 V1.1，尚未接入引擎。

冬日把加工品和手艺摆出来，展示作者与用途。观展重交流，参评不强制解锁昂贵设备。

## 1. 基本排期与全员出席

候选日期：winter / 14；候选开放 10:00，报名截止 13:00，散场 18:00。日期时间均可改。主持：高桥由纪（`npc.takahashi_yuki`）。

**56人全部到场，参加核心活动的只是子集。** 普通日程在节日开放期间由出席配置覆盖；恋爱、好感和职业不影响到场。未参与核心活动的NPC在观众区、休息区或自由交流区，不能只在名单中出现而实际缺席。

## 2. 可执行流程

| 步骤 | 玩家／NPC行为 | 完成与推进 |
|---|---|---|
| 布展与报名 | 分类看展；选1份已有加工物品或仅展示，介绍作者来源。 | explicit_player_continue_or_subsystem_completion |
| 封签 | 确认参评字段，锁定一份展品；缺类别或品质映射只展示。 | explicit_player_continue_or_subsystem_completion |
| 观展问答 | 三个演示台分别讲材料、用途、保留旧痕迹；玩家选择想听的，不考知识。 | explicit_player_continue_or_subsystem_completion |
| 工艺演示 | 木片拼形、布样配色、饰品装配以短动画表现，不新增制作配方。 | explicit_player_continue_or_subsystem_completion |
| 评议 | 按同类赛道评分并公开原因；加工品与手工品不混比售价。 | explicit_player_continue_or_subsystem_completion |
| 归还散展 | 展品原样返还，登记纪念；邀约与婚后回家对白只读真实关系。 | explicit_player_continue_or_subsystem_completion |

## 3. 玩法、判定与操作

1. 赛道分processed_food与handcraft；只接收现有物品表已实现的类别，酒类如无既有分类只作为酿造展示背景，不另加饮酒系统。
2. 评分Q(0..3规范品质)×20 + O(玩家实际制作来源=1，否则0)×20 + D(在报名菜单填写材料与用途两栏=1，否则0)×20，满分100。D只需两栏选择完成，不评“正确审美”。
3. 按赛道与NPC候选比较；加工品：庄吾、结衣、澄江；手工：铃音、真帆、沙耶、岳。同分并列，不把既有师徒或父女线的结局写成评奖条件。
4. 没有手工物品系统时只开放已映射加工品参评，手工展台为NPC演出；正式版本若要开放手工赛道需另行资源登记，禁止用临时空ID扣库存。
5. 展品锁定、撤回、归还按丰收祭同一合同；年度正式提交一次，展出不消费材料、不重复计算销售。
6. 档位80以上佳作、50—79匠心、其余参与；报名无手续费，观看三台任一演示即可纪念。

所有数值为本轮可测试提案；缺适配时不能把说明文字当成已有功能。操作以移动、互动、确认、取消为抽象动作，键位交给现有输入系统。

## 4. 观赏演出

| 片段 | 建议秒数 | 动作与镜头内容 |
|---|---|---|
| 木片与用途 | 35 | 哲夫让不同身量的人试拿样品，真帆展示两种握法；只作动画。 |
| 布色与金属小件 | 40 | 沙耶与铃音各选自己偏好的组合，不替玩家决定审美。 |
| 旧物的声音 | 30 | 透播放修好的短广播，保留一声旧杂音，由观众自己评价。 |

演出可逐段跳过；所有镜头、动画、音频资源未绑定，实际画面仍待制作。正式事件内允许必要文字对白，普通村民间闲聊只用动作与表情。

## 5. 重点角色与关系

| NPC | 本场职责 |
|---|---|
| 黑川源藏 | 工艺观众，保留父女剧情状态 |
| 黑川铃音 | 手工候选参评者 |
| 片桐岳 | 参评学徒 |
| 森田哲夫 | 木器演示 |
| 森田文枝 | 表面处理展示 |
| 森田真帆 | 参评与演示 |
| 水泽透 | 旧设备展示 |
| 水泽奈绪 | 兴趣观众 |
| 高桥修 | 纸模型观众 |
| 高桥由纪 | 主持人 |
| 织部沙耶 | 候选参评者 |
| 花井庄吾 | 候选参评者 |
| 花井结衣 | 候选参评者 |
| 田所澄江 | 候选参评者 |

其余角色全员在场，详见本章末56人出席表。儿童／青少年不进入恋爱或单独约会候选。已婚对象只对当前配偶说婚后句；不是按高心数判断。五组既定暧昧遵循原资料，进入玩家确认关系后转友情，不新增嫉妒系统。

## 6. 全部本场已写对白

| 稳定文本ID | 说话者 | 触发 | 硬条件 | 文本 |
|---|---|---|---|---|
| festival.winter_craft_exhibition.text.001 | 高桥由纪 | welcome | {} | 展台按类别分好了。想看、想问、想参评，都从这里开始。 |
| festival.winter_craft_exhibition.text.002 | 高桥由纪 | rules | {} | 送展前核对两栏说明和分数。展品会归还，不用把材料也交给我。 |
| festival.winter_craft_exhibition.text.003 | 高桥由纪 | start | {} | 登记截止，现在先看演示，再听评议。 |
| festival.winter_craft_exhibition.text.004 | 高桥由纪 | result | {} | 这份展品{score}分，名次{rank_label}。各项记录都在，不凭印象改。 |
| festival.winter_craft_exhibition.text.005 | 高桥由纪 | close | {} | 展签收好了。请把自己的物品也一起带回去。 |
| festival.winter_craft_exhibition.text.006 | 高桥由纪 | decline | {} | 不参加也没关系，随意看看。 |
| festival.winter_craft_exhibition.text.007 | 高桥由纪 | late | {} | 正式报名已经结束了。你还可以留下看后面的活动。 |
| festival.winter_craft_exhibition.text.008 | 高桥由纪 | repeat_year | {} | 今年也来了。规则在这里，先看一看再决定。 |
| festival.winter_craft_exhibition.text.009 | 系统 | leave_confirm | {} | 要结束这次节日活动吗？未完成的正式项目将按退出处理；已取得的结果和待领物会保留。 |
| festival.winter_craft_exhibition.text.010 | 系统 | skip_show_confirm | {} | 跳过这一段演出？不会替你选择亲密回应，也不会自动赢得比赛。 |
| festival.winter_craft_exhibition.text.012 | 黑川源藏 | pre | {} | 看作品先看怎么用。做它的人怎么想，也听完。 |
| festival.winter_craft_exhibition.text.013 | 黑川源藏 | post | {} | 这件不是照我的习惯做的。我先试，再说。 |
| festival.winter_craft_exhibition.text.014 | 黑川铃音 | pre | {} | 这张展签写的是制作者的名字。想听哪一处，我可以讲。 |
| festival.winter_craft_exhibition.text.015 | 黑川铃音 | post | {} | 有人喜欢，也有人选别的。我想把听到的先记下来。 |
| festival.winter_craft_exhibition.text.016 | 片桐岳 | pre | {} | 这件我练过好几回。先看成品，再听我吹……讲过程。 |
| festival.winter_craft_exhibition.text.017 | 片桐岳 | post | {} | 哪一处还差点，你直接说。我先得意一下再改。 |
| festival.winter_craft_exhibition.text.018 | 森田哲夫 | pre | {} | 拿起来试试。光看图，不知道你的手合不合适。 |
| festival.winter_craft_exhibition.text.019 | 森田文枝 | post | {} | 这颜色我喜欢。他喜欢素的，也不耽误摆在一张桌上。 |
| festival.winter_craft_exhibition.text.020 | 森田真帆 | pre | {} | 别只问结不结实。你想拿它干什么？ |
| festival.winter_craft_exhibition.text.021 | 森田真帆 | post | {} | 我听见你的意见了。先问一句，你是想我改，还是只聊聊？ |
| festival.winter_craft_exhibition.text.022 | 水泽透 | pre | {} | 有一点旧杂音。不是每个响声都得抹掉。 |
| festival.winter_craft_exhibition.text.023 | 水泽透 | post | {} | 评价我听到了。不全同意，但这回不会替你选。 |
| festival.winter_craft_exhibition.text.024 | 水泽奈绪 | post | {} | 我还没学会，不过今天想看的几样都记下来了。 |
| festival.winter_craft_exhibition.text.025 | 高桥修 | post | {} | 我的纸房子有点歪。先留着，还挺像有人住的。 |
| festival.winter_craft_exhibition.text.026 | 黑川铃音 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.kurokawa_suzune", "required_context_tags": ["companion_present", "not_on_duty"]} | 这份样图可以一起看看。你想先看哪边？ |
| festival.winter_craft_exhibition.text.027 | 黑川铃音 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.kurokawa_suzune", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.kurokawa_suzune", "marriage_candidate": true, "adult": true} | 展览结束以后，想和你坐一会儿。这次不谈订单。 |
| festival.winter_craft_exhibition.text.028 | 黑川铃音 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.kurokawa_suzune", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.kurokawa_suzune", "adult": true} | 回农场后再把东西放好。我想先靠着你歇一会儿，可以吗？ |
| festival.winter_craft_exhibition.text.029 | 黑川铃音 | decline_contact | {"companion_npc_id": "npc.kurokawa_suzune", "contact_response": "declined"} | 好，那就这样待着。 |
| festival.winter_craft_exhibition.text.030 | 森田真帆 | companion_friend_or_neutral | {"relationship_branch": "friend_or_neutral", "companion_npc_id": "npc.morita_maho", "required_context_tags": ["companion_present", "not_on_duty"]} | 走，一起看下个展台。你挑方向。 |
| festival.winter_craft_exhibition.text.031 | 森田真帆 | companion_dating | {"relationship_branch": "dating", "companion_npc_id": "npc.morita_maho", "required_context_tags": ["companion_present", "not_on_duty"], "actual_dating_npc_id": "npc.morita_maho", "marriage_candidate": true, "adult": true} | 我想牵你的手逛一圈，愿意吗？ |
| festival.winter_craft_exhibition.text.032 | 森田真帆 | companion_married | {"relationship_branch": "married", "companion_npc_id": "npc.morita_maho", "required_context_tags": ["companion_present", "not_on_duty"], "current_spouse_npc_id": "npc.morita_maho", "adult": true} | 回家再收工具。我今天想先听你聊喜欢的那件。 |
| festival.winter_craft_exhibition.text.033 | 森田真帆 | decline_contact | {"companion_npc_id": "npc.morita_maho", "contact_response": "declined"} | 好，那就这样待着。 |

同行分支优先级：当前配偶→真实交往对象→普通／好友。基础同行分支已覆盖全部18名成年可婚者，见第14节；不能拿别人的恋人台词替换。牵手等邀请提供“接受／保持这样”两项；跳过或拒绝均不扣好感，只有接受分支写真实接触标记。

## 7. 奖励与年度重复

首次观看演示或参展：冬展纪念页；达档收藏佳作/匠心展签；不授予无限加工加速、经营许可或未登记配方。

本轮默认金币、好感、战斗和生产加成均为0；奖励是纪念收藏提案。收藏登记ID不等于现有物品ID。未映射实体物品时不生成物品。首次与每年奖励账本分开，重复点击不重复发放；未领权益跨年保留。

## 8. 邮件预告

发件人：高桥由纪；前一游戏日早晨发送，同年只发一次。

> **冬物产与工艺展预告**
>
> {date_label}在{venue_label}举办物产与工艺展，{cutoff_time}截止送展。可以带一份自己做的成品，也可以只来看演示。评分和返还规则会在登记前说明。

日期、时间、场地由配置替换，未绑定时不可把占位符直接展示给玩家。修复状态在发送后变化时更新公告，最多追加一次迁场通知。

## 9. 神庙两态与候选地图

| 状态 | 场地规则 |
|---|---|
| ruined | 原候选场地，无惊蛰宫附加活动。 |
| fully_restored | 与荒废状态使用相同活动场地、路线、奖励；不强行加入惊蛰宫。 |

部分修复完全走荒废版本，不新增布置、站位或对白中间态。入口实例锁定场地版本。

| 候选功能空间 | 正式地图ID | 坐标 |
|---|---|---|
| 公共展览空间候选 | null | null |
| 加工品展桌 | null | null |
| 手工作品展桌 | null | null |
| 演示台与休息区 | null | null |

候选路线键：`festival.winter_craft_exhibition.route.main`；锚点顺序：festival.winter_craft_exhibition.anchor.venue_1 → festival.winter_craft_exhibition.anchor.stage → festival.winter_craft_exhibition.anchor.result → festival.winter_craft_exhibition.anchor.exit。只表达功能连接需求，不能当作地图已经完成。所有NPC另有独立候选站位键；空间不足就调整配置和分区，不删减出席者。

## 10. 状态机与存档

本场使用 `common_rules.json` 的完整转移表：`SCHEDULED → OPEN → PREPARED → ACTIVE → RESULT → SOCIAL → CLOSED`；只观赏走 `OPEN → SOCIAL`，整场不来为 `SKIPPED`，不可恢复技术错误为 `CANCELLED`。

本场核心控制器：`craft_exhibition`；步骤指针从 `festival.winter_craft_exhibition.step.01` 开始，按上表推进。正式结果只由玩法完成／主动弃权／计时结束回调提交，不能由播放一句对白产生。

保存年度实例、场地快照、56人分工、阶段、正式次数、随机状态、玩法输入、同行与真实接触、展示进度、奖励和退还账本。具体字段与异常恢复见接入指南；保存时机服从主程序，不擅自加即时磁盘存档。

## 11. 本场特殊边界

- 铃音展签只写作者，不宣称事业冲突已解决；如果谈父亲支持需额外事件门槛，本包不写该类断言。
- 玩家展品和NPC演示物分离，观看动画不能生成可售物或无成本配方。
- 类别/品质适配缺失，保留观看和说明，不以总售价替代评分。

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
| npc.hanai_shogo | 花井庄吾 | 候选参评者 | 活动前、活动后均已写 |
| npc.hanai_kano | 花井佳乃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hanai_yui | 花井结衣 | 候选参评者 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hanai_yu | 花井悠 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_shugo | 水泽修吾 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.mizusawa_nao | 水泽奈绪 | 兴趣观众 | 活动前、活动后均已写 |
| npc.mizusawa_toru | 水泽透 | 旧设备展示 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kashiwagi_nobuhiko | 柏木信彦 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kashiwagi_miki | 柏木美纪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kashiwagi_saho | 柏木纱穗 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.kashiwagi_suzu | 柏木铃 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.kurokawa_genzo | 黑川源藏 | 工艺观众，保留父女剧情状态 | 活动前、活动后均已写 |
| npc.kurokawa_suzune | 黑川铃音 | 手工候选参评者 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.katagiri_gaku | 片桐岳 | 参评学徒 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.morita_tetsuo | 森田哲夫 | 木器演示 | 活动前、活动后均已写 |
| npc.morita_fumie | 森田文枝 | 表面处理展示 | 活动前、活动后均已写 |
| npc.morita_maho | 森田真帆 | 参评与演示 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hamano_shokichi | 滨野庄吉 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hamano_minato | 滨野凑 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.hamano_konagi | 滨野小凪 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_seiichi | 早濑诚一 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_azusa | 早濑梓 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.hayase_itsuki | 早濑树 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_jin | 田所仁 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tadokoro_sumie | 田所澄江 | 候选参评者 | 活动前、活动后均已写 |
| npc.tadokoro_hiyori | 田所日和 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_saya | 织部沙耶 | 候选参评者 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.oribe_anzu | 织部杏 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.tachibana_yuma | 橘悠真 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.sakaki_reiji | 榊怜司 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.katayama_tatsuo | 片山辰夫 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.katayama_fumi | 片山文 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.saeki_shiro | 佐伯史郎 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.nanjo_ritsu | 南条律 | 观众／自由交流 | 活动前、活动后均已写；同行三关系见第14节 |
| npc.urata_iwao | 浦田岩男 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.urata_minoru | 浦田实 | 观众／自由交流 | 活动前、活动后均已写 |
| npc.takahashi_yuki | 高桥由纪 | 主持人 | 活动前、活动后均已写 |
| npc.takahashi_osamu | 高桥修 | 纸模型观众 | 活动前、活动后均已写 |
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
|布展与报名|submit_exhibit|track_and_source_valid|reserve_one_unit|
|封签|lock_entry|two_description_choices_done|freeze_entry_and_scores|
|观展问答|choose_demo|valid_demo|record_interest_no_recipe_unlock|
|工艺演示|watch_demo|shown_or_skipped|mark_viewing|
|评议|judge|within_track_score_computed|commit_rank_and_entitlements|
|归还散展|return_entry|result_committed|enqueue_original_item_return_once|

候选结果时刻：17:00；候选散场：18:00。预留一小时自由交流，保障玩家能找到未参赛NPC；实际时间仍可配置。

天气备选：风雪使用候选室内公共展区，56人仍全到；评比规则不变。

## 14. V1.1新增：全员节日对白与完整同行关系

所有句子按原人物性格逐人编写，不套用同一人的口气。活动后句要求NPC实际经历本场主节目或对应天气替代版本；不要求玩家参赛，不默认玩家获胜。同行句需真实同处、已选择该对象且非值班，普通同行不是告白。

### 朝仓正臣｜`npc.asakura_masaomi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.asakura_masaomi.pre | 展品摆得端正，自然好看。不过介绍的人若还没坐下，先别急着请他讲一长段。 |
| 活动后 | festival.winter_craft_exhibition.text.asakura_masaomi.post | 听制作者说完，我才知道自己一直看错了用途。客气地点头，有时候也会漏掉事情。 |

### 朝仓直央｜`npc.asakura_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.asakura_nao.pre | 先看说明，还是先猜用途？两种都可以，猜错时记得给自己留一句改口的话。 |
| 活动后 | festival.winter_craft_exhibition.text.asakura_nao.post | 有件东西看着简单，解释却很巧。我喜欢这种不一开始就把所有本事摆出来的做法。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.asakura_nao.friend | 你先挑想看的作品，我不把它变成猜心思的游戏。听理由本来就有趣。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.asakura_nao.dating | 今天想听你评价作品，也想听你评价我的眼光。意见不同，我照样想陪你逛。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.asakura_nao.married | 我们各挑一件最想问的作品。我这次不提前猜你的选择，留点真正不知道的也好。 |

### 朝仓千夏｜`npc.asakura_chinatsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.asakura_chinatsu.pre | 我想挑一件乍看猜不出用途的。先别告诉我答案，给我留一次出丑的机会嘛。 |
| 活动后 | festival.winter_craft_exhibition.text.asakura_chinatsu.post | 猜错用途也有好处，至少制作者笑了。我可没假装一开始就懂，别冤枉我。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.asakura_chinatsu.friend | 来猜这件小东西能做什么？我先说自己的，免得你觉得我偷听答案。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.asakura_chinatsu.dating | 我想选一件能让你笑的小东西，不过先说清，今天陪你逛不是为了找礼物借口。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.asakura_chinatsu.married | 你来猜我的评价，还是我先说？算啦，今天不设小把戏，我真的想听你喜欢哪件。 |

### 久世守一｜`npc.kuze_moriichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.kuze_moriichi.pre | 有的东西旧了还能用，有的只是舍不得扔。今天看看别人怎么分，我也省得自说自话。 |
| 活动后 | festival.winter_craft_exhibition.text.kuze_moriichi.post | 人家问我好不好看，我先说结不结实。唉，这耳朵倒会挑自己爱听的问题。 |

### 久世小澄｜`npc.kuze_kozumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.kuze_kozumi.pre | 我想看修过的旧物。能留下来当然好，但不能只因为旧，就要求别人永远留着。 |
| 活动后 | festival.winter_craft_exhibition.text.kuze_kozumi.post | 有一道痕迹留下了，有一道重新磨平。听完理由，比单说新旧更明白。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.kuze_kozumi.friend | 看中什么直接说。你不喜欢我喜欢的那件，也不用先替我找个台阶。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.kuze_kozumi.dating | 我愿意和你慢慢看。只是喜欢哪件，我还是会按自己的想法说，你也一样。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.kuze_kozumi.married | 同一件旧物，你注意的可能和我不同。一起看，不是为了最后必须说成一样。 |

### 藤野宗平｜`npc.fujino_sohei`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.fujino_sohei.pre | 我本想把展览叫得更隆重一些，后来看看这些展签，作者自己的名字就已经很好。 |
| 活动后 | festival.winter_craft_exhibition.text.fujino_sohei.post | 今天听到不少具体意见。我若只记一句大家都很满意，怕是白来听了。 |

### 藤野春枝｜`npc.fujino_harue`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.fujino_harue.pre | 我先逛自己喜欢的那几桌，晚点再找宗平。他看展爱听介绍，我有时只想慢慢看。 |
| 活动后 | festival.winter_craft_exhibition.text.fujino_harue.post | 有件颜色我很喜欢，问过了，和旁边那件不是同一种。眼睛也得慢慢学会分。 |

### 松原恒介｜`npc.matsubara_kosuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.matsubara_kosuke.pre | 成品讲材料，说明也得讲清楚。问花了多少工夫不算不懂欣赏，总得知道它为什么做成这样。 |
| 活动后 | festival.winter_craft_exhibition.text.matsubara_kosuke.post | 听完工夫花在哪里，再看成品就明白些。明白归明白，材料有没有浪费，我还是想问问。 |

### 松原纪子｜`npc.matsubara_noriko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.matsubara_noriko.pre | 想看哪一桌先自己选，我今天没排逛展顺序。不然一转眼，又替全家安排完了。 |
| 活动后 | festival.winter_craft_exhibition.text.matsubara_noriko.post | 我最喜欢那件容易收拾的小物。有人嫌它不够显眼，我反而觉得天天看也不烦。 |

### 松原晴人｜`npc.matsubara_haruto`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.matsubara_haruto.pre | 介绍作品得先听作者怎么说。要是我夸到完全不是那么回事，场面可就太热闹了。 |
| 活动后 | festival.winter_craft_exhibition.text.matsubara_haruto.post | 有个细节不听介绍真看不出。下次再夸这种东西，我总算能多说一句实在的。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.matsubara_haruto.friend | 要是我夸得太顺口，你就问我具体好在哪儿。看展也得防着自己的嘴跑太快。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.matsubara_haruto.dating | 今天我想听你的话多一点。别担心冷场，和你一起逛不需要我一直推销。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.matsubara_haruto.married | 有时候我解释半天，你一句就听明白了。逛展也是，和你说话不必先把场面铺得多漂亮。 |

### 松原莉央｜`npc.matsubara_rio`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.matsubara_rio.pre | 用途写得清楚，客人才知道要看哪里。漂亮当然能算理由，不过别把别的疑问都挡回去。 |
| 活动后 | festival.winter_craft_exhibition.text.matsubara_rio.post | 我挑的是收边整齐那件。不是只看实用，天天放在眼前的东西，好看也有用。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.matsubara_rio.friend | 一起看可以，别因为我说实用就全点头。你喜欢颜色，也算一个理由。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.matsubara_rio.dating | 我想听你说真正喜欢什么。和你逛，不是要证明我的判断每回都更划算。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.matsubara_rio.married | 别替我把喜欢全解释成会算账。今天这件，我就是觉得颜色好看，想认真和你聊聊。 |

### 松原叶太｜`npc.matsubara_yota`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.matsubara_yota.pre | 我想给最厉害的作品起个大名字！先听听它本来叫什么，不然作者可能不认。 |
| 活动后 | festival.winter_craft_exhibition.text.matsubara_yota.post | 我发现有些小零件很厉害，却藏在后面。下次给作品起名字，也得把它们想进去。 |

### 花井庄吾｜`npc.hanai_shogo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.hanai_shogo.pre | 做成品时能讲的细节不少。今天我会说得短一点，让你先看明白，再问想问的。 |
| 活动后 | festival.winter_craft_exhibition.text.hanai_shogo.post | 别人提的口味我未必全赞成。不过人家讲清了理由，我就愿意记着，再想一想。 |

### 花井佳乃｜`npc.hanai_kano`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.hanai_kano.pre | 逛展的两个人就一定是来挑一套？我先不猜了，省得又被结衣在旁边拆台。 |
| 活动后 | festival.winter_craft_exhibition.text.hanai_kano.post | 今天我喜欢的那件，庄吾没看上。正好，各讲各的理由，比硬说一样有意思。 |

### 花井结衣｜`npc.hanai_yui`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.hanai_yui.pre | 成品的名字不能只听着好吃，材料也要写清。可我还是忍不住想给它起个好名字。 |
| 活动后 | festival.winter_craft_exhibition.text.hanai_yui.post | 有人先问香气，有人先问口感。原来同一份东西，大家最想知道的地方真不一样。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.hanai_yui.friend | 我们各挑一件看着就想问的，再交换理由。我的理由里尽量只提一次吃的。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.hanai_yui.dating | 想和你逛展，连想法拐远了也能慢慢说。你提醒我跑题，我再绕回来。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.hanai_yui.married | 我们一边看一边聊，倒像平常吃饭时换着讲各自的见闻。只不过今天不用我收盘子。 |

### 花井悠｜`npc.hanai_yu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.hanai_yu.pre | 我先看完说明，再问问题。不是怕问得幼稚，是不想把写在眼前的那句漏掉。 |
| 活动后 | festival.winter_craft_exhibition.text.hanai_yu.post | 我问了一个说明里没有的问题，听到了很长的答案。原来认真问，也是在帮人讲清楚。 |

### 水泽修吾｜`npc.mizusawa_shugo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.mizusawa_shugo.pre | 我看器物时总先找哪里便于使用，奈绪还会问颜色。一起看，倒能多看见一层。 |
| 活动后 | festival.winter_craft_exhibition.text.mizusawa_shugo.post | 今天有几件事，听完也不需要我给出办法。只说喜欢哪一点，已经能聊很久。 |

### 水泽奈绪｜`npc.mizusawa_nao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.mizusawa_nao.pre | 我想试着记一种配色。不一定回去就做得出，先知道自己喜欢什么也算开始。 |
| 活动后 | festival.winter_craft_exhibition.text.mizusawa_nao.post | 演示的动作看着快，讲起来却很细。我慢慢学就好，不必按别人做熟的速度来。 |

### 水泽透｜`npc.mizusawa_toru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.mizusawa_toru.pre | 旧设备能发声，跟每一声都值得留下，是两件事。先听了再说，我不替你选。 |
| 活动后 | festival.winter_craft_exhibition.text.mizusawa_toru.post | 有人嫌那点杂音，有人喜欢。意见不同正常，至少他们都真的听了一遍。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.mizusawa_toru.friend | 一起看，但别把我的评价当标准答案。我挑剔的地方，你未必在意。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.mizusawa_toru.dating | 我喜欢跟你讨论这些。你不同意时讲得清楚，比一味夸我懂得多有意思。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.mizusawa_toru.married | 不用因为和我一起来，就跟着挑同样的毛病。我想听你的判断，包括觉得我太挑剔。 |

### 柏木信彦｜`npc.kashiwagi_nobuhiko`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.kashiwagi_nobuhiko.pre | 说明太长，人就容易只看标题。我想看看哪些展签能让没接触过的人也愿意读下去。 |
| 活动后 | festival.winter_craft_exhibition.text.kashiwagi_nobuhiko.post | 讲用途的那几句话，给不同的人听，会有不同的问题。说明也得留点被追问的余地。 |

### 柏木美纪｜`npc.kashiwagi_miki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.kashiwagi_miki.pre | 我想听作者怎样讲自己的作品，先不替它编故事。有时候原来的话就很好听。 |
| 活动后 | festival.winter_craft_exhibition.text.kashiwagi_miki.post | 差点把一道普通划痕说成难忘回忆。幸好问了一句，人家只是那天没放稳。 |

### 柏木纱穗｜`npc.kashiwagi_saho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.kashiwagi_saho.pre | 先看成品还是先听故事，会影响你怎么看它。我有自己的习惯，也想听听你的。 |
| 活动后 | festival.winter_craft_exhibition.text.kashiwagi_saho.post | 那件小东西的说明我又读了一遍。同样几个字，听过作者说话以后，感觉会变。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.kashiwagi_saho.friend | 我想听你先说喜欢哪件，免得我的评价影响你。也不用猜我在等哪个答案。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.kashiwagi_saho.dating | 能一起逛，我已经很高兴。我仍然想知道你最喜欢什么，但这次不是在考你。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.kashiwagi_saho.married | 我容易把你的一个选择记得很久，所以也想听你现在怎么想。喜好变了，可以重新告诉我。 |

### 柏木铃｜`npc.kashiwagi_suzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.kashiwagi_suzu.pre | 我想看小小的模型。不是越小越好，是想知道它把哪些东西留下来了。 |
| 活动后 | festival.winter_craft_exhibition.text.kashiwagi_suzu.post | 有个模型没做门把手，我反而一直看那扇门。空着的地方也能让人想到东西。 |

### 黑川源藏｜`npc.kurokawa_genzo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.kurokawa_genzo.pre | 手艺好不好，得看细处，也得看合不合用途。还没摸清做法，我先不下结论。 |
| 活动后 | festival.winter_craft_exhibition.text.kurokawa_genzo.post | 有些细处我会用另一种办法。不过先听人家为什么这样做，总比一句不对管用。 |

### 黑川铃音｜`npc.kurokawa_suzune`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.kurokawa_suzune.pre | 这件小配件的边缘我想多讲两句。若你只想看看颜色，也可以，问题不必一样。 |
| 活动后 | festival.winter_craft_exhibition.text.kurokawa_suzune.post | 听别人说喜欢哪一处，还挺新鲜的。我最在意的细节，不一定最先被看见。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.kurokawa_suzune.friend | 我们可以慢慢看不同的细节。你先注意到的，可能正是我还没看见的地方。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.kurokawa_suzune.dating | 我想听你谈喜欢的作品，也想聊一点与作品无关的事。今天和你一起，我不急。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.kurokawa_suzune.married | 有些细节我只想讲给你听，并不是秘密，只是和你说起来不用急着组织得很完整。 |

### 片桐岳｜`npc.katagiri_gaku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.katagiri_gaku.pre | 东西摆出来就别怕人看！说是这么说，等别人凑近时，我还是忍不住跟着看一眼。 |
| 活动后 | festival.winter_craft_exhibition.text.katagiri_gaku.post | 有人问到了我反复试的那一处，我一下就想讲长了。下次先问人家有没有空。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.katagiri_gaku.friend | 一起看细处怎么样？我发现不懂的就直接问，你可别把我每声点头都当懂了。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.katagiri_gaku.dating | 我想把得意的地方讲给你，也想让你看见还差的地方。你不用替我全说成好。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.katagiri_gaku.married | 我一讲做法就停不住，你若想换个展台就直接说。咱们今天一起逛，不是专门来听我讲课。 |

### 森田哲夫｜`npc.morita_tetsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.morita_tetsuo.pre | 试拿的时候别按我的手势学得一模一样。手不一样大，顺手的地方也可能不同。 |
| 活动后 | festival.winter_craft_exhibition.text.morita_tetsuo.post | 有人换了个拿法，反倒更稳。我记住了，图上没有的事，得看人真用一次。 |

### 森田文枝｜`npc.morita_fumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.morita_fumie.pre | 这几种颜色我就是想放在一块儿。你不喜欢也直说，别只因为我喜欢就跟着点头。 |
| 活动后 | festival.winter_craft_exhibition.text.morita_fumie.post | 听到了不同意见，我还是偏爱亮的。不过哪一处让人看着乱，我愿意再琢磨。 |

### 森田真帆｜`npc.morita_maho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.morita_maho.pre | 我的作品可以问用途，也可以挑不顺眼的地方。先说你想怎么用，咱们好聊清楚。 |
| 活动后 | festival.winter_craft_exhibition.text.morita_maho.post | 同一件东西被想出了别的用法，我有点想马上试。等收好展台再动手，不抢这会儿。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.morita_maho.friend | 走，一起看用途最奇怪的那件。猜不出来就问，光在这里猜也挺费劲。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.morita_maho.dating | 和你一起看，我总会多想一种用法。你要只是想逛，就说，我不把约会变讨论会。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.morita_maho.married | 你要只想看颜色，我就先不拆解做法。咱们各有喜欢的看法，不用每次都变成我的工作讨论。 |

### 滨野庄吉｜`npc.hamano_shokichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.hamano_shokichi.pre | 要我讲旧物的故事，能讲得很长。今天先看展签，省得我把作者的故事挤没了。 |
| 活动后 | festival.winter_craft_exhibition.text.hamano_shokichi.post | 看见旧痕迹就想起往事，这是我的毛病。刚才那件新作品，也挺值得多看一眼。 |

### 滨野凑｜`npc.hamano_minato`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.hamano_minato.pre | 看展不用一桌挨一桌赶。我想先找件喜欢的，多站一会儿，剩下的再慢慢看。 |
| 活动后 | festival.winter_craft_exhibition.text.hamano_minato.post | 没把每份说明都背下来。不过有几件真记住了，今晚这样逛，我挺满意。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.hamano_minato.friend | 你想细看就细看，我不催。要是这一桌看够了，换一桌也不用解释理由。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.hamano_minato.dating | 陪你慢慢逛挺合适。不是我今天懒得做别的，是我想把时间放在这里。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.hamano_minato.married | 我看得慢，你若发现有意思的，就喊我一声。这样各自看着，也像是在一起过个舒服下午。 |

### 滨野小凪｜`npc.hamano_konagi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.hamano_konagi.pre | 展签写的是做法还是用法？我想先分清，免得回去讲给爸爸妈妈听时弄混。 |
| 活动后 | festival.winter_craft_exhibition.text.hamano_konagi.post | 我记了作者的名字。只记作品长什么样，好像还是漏了做它的人。 |

### 早濑诚一｜`npc.hayase_seiichi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.hayase_seiichi.pre | 材料从哪儿来，和成品能做什么，最好分开讲。省一个词，有时就让人猜错意思。 |
| 活动后 | festival.winter_craft_exhibition.text.hayase_seiichi.post | 有份说明我读错了，不是作者没写清，是我先认定了用途。这回得改我的记录。 |

### 早濑梓｜`npc.hayase_azusa`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.hayase_azusa.pre | 我想看那些颜色有点出乎意料的布样。有时候第一眼嫌怪，第二眼反而舍不得挪开。 |
| 活动后 | festival.winter_craft_exhibition.text.hayase_azusa.post | 那两种颜色放在一起，我真没试过。记下来了，至于试得好不好，得以后再看。 |

### 早濑树｜`npc.hayase_itsuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.hayase_itsuki.pre | 小模型我也想看。不是非得能拿来做记录，才值得认真研究一会儿。 |
| 活动后 | festival.winter_craft_exhibition.text.hayase_itsuki.post | 有一处做得很像叶脉，我看了好久。作者说只是顺着材料做的，我倒没猜中。 |

### 田所仁｜`npc.tadokoro_jin`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.tadokoro_jin.pre | 加工品和刚收下来的东西不同，工夫得另算。今天我想听听别人怎么讲这段过程。 |
| 活动后 | festival.winter_craft_exhibition.text.tadokoro_jin.post | 光看摆出来那一点，真不知道前面忙过多少。以后夸成品，我也得把那份工夫算上。 |

### 田所澄江｜`npc.tadokoro_sumie`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.tadokoro_sumie.pre | 这份成品是我挑来展示的。问我为什么选它，比问日和她娘带了什么省事。 |
| 活动后 | festival.winter_craft_exhibition.text.tadokoro_sumie.post | 有人喜欢我也高兴，可今天最好玩的是听到不同吃法。先记着，不全照着改。 |

### 田所日和｜`npc.tadokoro_hiyori`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.tadokoro_hiyori.pre | 今天我看看别人怎么较真。手艺上的比法我未必懂，先听规则，不急着替人叫屈。 |
| 活动后 | festival.winter_craft_exhibition.text.tadokoro_hiyori.post | 喜欢的那件不一定分最高，我还是喜欢。认真评比和自己挑东西，本来是两回事。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.tadokoro_hiyori.friend | 评分归评分，喜欢归喜欢。一起看吧，你选的那件我也想听听理由。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.tadokoro_hiyori.dating | 跟你逛展不用非分出谁眼光好。要是真想比，我也更想先听你说完。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.tadokoro_hiyori.married | 今天不用咱们替谁分输赢。我想和你各选一件喜欢的，然后认真听听对方为什么选。 |

### 织部沙耶｜`npc.oribe_saya`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.oribe_saya.pre | 我愿意讲为什么这样配色，不过你不必跟着选。能看出自己不喜欢什么，也很好。 |
| 活动后 | festival.winter_craft_exhibition.text.oribe_saya.post | 我听见了几种不同看法。有一条不合我的口味，可说得很具体，值得留下来想想。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.oribe_saya.friend | 我们不必挑同一种颜色。各看各喜欢的，最后聊起来反而会多一点新东西。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.oribe_saya.dating | 我喜欢你认真说喜欢的样子。没听懂的地方就问，不需要为了陪我装成内行。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.oribe_saya.married | 我们不必把眼光磨得一模一样。你指出我没在意的颜色时，我还挺喜欢这种意外。 |

### 织部杏｜`npc.oribe_anzu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.oribe_anzu.pre | 姐姐的颜色我不一定都喜欢。正因为熟，也得把自己的意见说清，不能只会替她叫好。 |
| 活动后 | festival.winter_craft_exhibition.text.oribe_anzu.post | 有件不起眼的小物让我看了两遍。看展也不总是最先抢眼的那件留下来。 |

### 橘悠真｜`npc.tachibana_yuma`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.tachibana_yuma.pre | 今日任务：找到一件猜不出用途的作品！开玩笑的，展签我会好好读，不乱编身份。 |
| 活动后 | festival.winter_craft_exhibition.text.tachibana_yuma.post | 介绍里没有惊天秘密，也能很好听。只要把为什么做这件小事讲明白，就够了。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.tachibana_yuma.friend | 展台探访开始！正式一点说，就是一起逛逛，看到不懂的就老实问。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.tachibana_yuma.dating | 今天想和你一起找有趣的小东西。没有任务奖励，和你讨论就是我想要的部分。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.tachibana_yuma.married | 今天的展览小记，我想把你的评价也记上。不是替你总结，是原样记下你觉得好玩的地方。 |

### 榊怜司｜`npc.sakaki_reiji`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.sakaki_reiji.pre | 我想看小模型和会动的道具。别说我只挑自己喜欢的，逛展不就是来挑喜欢的吗？ |
| 活动后 | festival.winter_craft_exhibition.text.sakaki_reiji.post | 那个演示收得太快，我还想再看一个细节。等人家忙完再问，别堵着台子催。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.sakaki_reiji.friend | 一起看小模型吧。你要看别的也行，别拉着我把每份介绍都听一遍。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.sakaki_reiji.dating | 我愿意听你讲喜欢哪件。内容不一定是我的爱好，不过是你想说，我就想听。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.sakaki_reiji.married | 你想看哪一桌就说。我会说不感兴趣，也会陪你看一会儿，咱们不用全靠猜。 |

### 片山辰夫｜`npc.katayama_tatsuo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.katayama_tatsuo.pre | 道具展签要是容得下，我能写一段出场词！容不下？那先把用途写清，再谈气势。 |
| 活动后 | festival.winter_craft_exhibition.text.katayama_tatsuo.post | 看了几样小东西，回去排戏又有点子。借人家的东西前，当然得先问能不能借。 |

### 片山文｜`npc.katayama_fumi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.katayama_fumi.pre | 评分写在明面上就好。谁喜欢谁的作品另说，别把人情分悄悄混进规则里。 |
| 活动后 | festival.winter_craft_exhibition.text.katayama_fumi.post | 有个分项我起先没看明白，问过了，算得没错。该认就认，不耽误我喜欢别的。 |

### 佐伯史郎｜`npc.saeki_shiro`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.saeki_shiro.pre | 看材料不能只凭颜色下判断。我今天也得多问，离开熟悉的领域，猜错很正常。 |
| 活动后 | festival.winter_craft_exhibition.text.saeki_shiro.post | 作者讲了材料怎么变成成品，我才把两者连起来。此前的猜测，得在记录上划掉。 |

### 南条律｜`npc.nanjo_ritsu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.nanjo_ritsu.pre | 布样和金属搭配，问题不只是材料属性。我想听作者说观感，不然又会问偏了。 |
| 活动后 | festival.winter_craft_exhibition.text.nanjo_ritsu.post | 有个问题我用了半天术语，作者一句就说明白了。原来我想问的是摸起来如何。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.nanjo_ritsu.friend | 我想问的问题可能有点细。你想先看别处就告诉我，我不把你留在解释里。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.nanjo_ritsu.dating | 和你逛的时候，我想把记录本合一会儿。喜欢什么，我先听你说，之后再记也来得及。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.nanjo_ritsu.married | 我有时忙着解释，反而漏听你说喜欢。今天先让我把你的那句听完整，再说材料和做法。 |

### 浦田岩男｜`npc.urata_iwao`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.urata_iwao.pre | 同一件器物有几个人用，做法就得多问几个人。只听最先开口的，容易改错地方。 |
| 活动后 | festival.winter_craft_exhibition.text.urata_iwao.post | 看见有些旧部分留着，我挺有兴趣。不是舍不得修，是作者另有考虑，得听明白。 |

### 浦田实｜`npc.urata_minoru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.urata_minoru.pre | 我先看能放小花盆的那些物件。海边住的人来工艺展，也不用只挑船模型吧。 |
| 活动后 | festival.winter_craft_exhibition.text.urata_minoru.post | 有人问我看中了什么，我就老实说花盆架。普通喜欢也不用编个大理由。 |

### 高桥由纪｜`npc.takahashi_yuki`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.takahashi_yuki.pre | 分类和登记都在牌上。若有作品不好归类，先来说明，不能为了整齐把问题藏起来。 |
| 活动后 | festival.winter_craft_exhibition.text.takahashi_yuki.post | 名字与展品核对过了。剩下这些喜欢和不喜欢，不归表格管，你们慢慢聊。 |

### 高桥修｜`npc.takahashi_osamu`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.takahashi_osamu.pre | 我想看省力的小设计。不是每样东西都要多出个功能，少费一点手也很讨人喜欢。 |
| 活动后 | festival.winter_craft_exhibition.text.takahashi_osamu.post | 那个小机关看着不起眼，用起来却省一趟。我记下了，先不保证马上做出来。 |

### 三枝登志｜`npc.saegusa_toshi`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.saegusa_toshi.pre | 我要自己挑想看的桌子。哪件拿不动会请人帮，别一开始就把能碰的全替我挑好。 |
| 活动后 | festival.winter_craft_exhibition.text.saegusa_toshi.post | 有件把手不合我习惯，我问过能不能换种拿法。说清楚，比勉强夸好更有用。 |

### 三枝航｜`npc.saegusa_wataru`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.saegusa_wataru.pre | 我给自己留了一段看展的时间。姨母选她的，我想看看说明怎样写得简洁又明白。 |
| 活动后 | festival.winter_craft_exhibition.text.saegusa_wataru.post | 有张展签不长，却把需要知道的都写了。我工作里要能这样，能少让别人读不少字。 |

### 野村圭介｜`npc.nomura_keisuke`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.nomura_keisuke.pre | 我想看不太复杂的小制作。回去也许能和桃一起试一试，先别答应得比本事大。 |
| 活动后 | festival.winter_craft_exhibition.text.nomura_keisuke.post | 看完觉得，能一起动手的东西也值得挑。不一定做得最漂亮，才算一件好事。 |

### 野村美穗｜`npc.nomura_miho`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.nomura_miho.pre | 包装和里面的东西，我都想看看。好看的外表是邀请，可不能把真正的内容挤没了。 |
| 活动后 | festival.winter_craft_exhibition.text.nomura_miho.post | 有一种配色让我想到别处的做法，不过这里的也有自己的意思。没必要硬排个高低。 |

### 野村桃｜`npc.nomura_momo`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.nomura_momo.pre | 我喜欢那个小模型，可不一定要带回家。先问能不能画下来，好不好？ |
| 活动后 | festival.winter_craft_exhibition.text.nomura_momo.post | 模型里有给小动物留的空地。我想画大一点，让不一样的朋友都站得下。 |

### 久野朔｜`npc.kuno_saku`

| 分支 | 稳定文本ID | 对白 |
|---|---|---|
| 活动前 | festival.winter_craft_exhibition.text.kuno_saku.pre | 模型省掉了不少细节。省得有道理就好，不是越像真的，越容易让人看明白。 |
| 活动后 | festival.winter_craft_exhibition.text.kuno_saku.post | 那张说明图画得简单。我看懂了怎么用，已经比把每道纹路都画上去有用了。 |
| 普通／好友同行 | festival.winter_craft_exhibition.text.kuno_saku.friend | 你挑一件，我挑一件，再看看差在哪儿。只看外形也行，不非得有用。 |
| 真实交往同行 | festival.winter_craft_exhibition.text.kuno_saku.dating | 今天没想找什么工具。主要想和你一起看，看见有意思的再说。 |
| 当前配偶同行 | festival.winter_craft_exhibition.text.kuno_saku.married | 我不一定懂你的偏好，不过愿意听。我们一起看，正好能发现自己没留意的东西。 |

新增166条：56×2条前后对白＋18×3条同行分支。旧主持、规则、胜负、两态和少数人物专属节点仍按各自硬条件调用，不由新基础句代替。


# V1.2 年度扩展

## 冬物产与工艺展

### B套：材料触感图

候选入口：`festival.winter_craft_exhibition.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“先看这三幅纹理图。选底样只按喜欢，不在展品评分表里。”

**本段岗位**：主持高桥由纪；图板/道具协助：森田哲夫。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 展示木纹、布纹、锤纹三幅放大图，纹理来自活动示意素材。
2. 三幅图由近景切到完整图，说明是观察，不替玩家鉴定物品。
3. 玩家选纪念页底纹；不购买、不接受订单、不解锁制作。

| 选择 | 确认反馈 |
|---|---|
| 木纹 | 木纹底样记入年度页。 |
| 布纹 | 布纹底样记入年度页。 |
| 锤纹 | 锤纹底样记入年度页。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“选择已记下。接下来想看哪项演示，请按展台指引走，物品不用交到这里。”

**预告邮件附文**：今年新增木纹、布纹、锤纹观察图和纪念底样，不涉及购买或制作解锁。
### C套：用途翻页牌

候选入口：`festival.winter_craft_exhibition.anchor.annual_display`；未配置任何固定坐标。

**主持开场**：“这块翻页牌讲几种用途。挑图标不是答题，正式展品说明仍到报名处填写。”

**本段岗位**：主持高桥由纪；图板/道具协助：森田哲夫。均为可调整岗位，需先预约核心前空档；其余NPC仍全员出席，可观看或自由活动。

1. 三张翻页牌展示普通器物用于盛放、握持、装饰的图示。
2. 同一抽象器形从不同角度呈现，讲解不指定唯一用途。
3. 玩家选一个图标或留白；不改变展品描述栏或评审分数。

| 选择 | 确认反馈 |
|---|---|
| 盛放 | 盛放图标记入年度页。 |
| 握持 | 握持图标记入年度页。 |
| 装饰 | 装饰图标记入年度页。 |
| 留白／不选了 | 这一页留着空白也可以。 |


**主持收尾**：“图标选完了。用途可以讨论，评审则按已经公布的字段核对，两件事分开记。”

**预告邮件附文**：今年新增用途翻页牌，可自由选择纪念图标，不代填展品说明，不影响分数。

### 56人年度主题对白

B/C句均用于已公布主题、核心开始前；不要求恋爱，不消耗每日普通交谈次数。

| 人物 | B套 | C套 |
|---|---|---|
| 朝仓正臣 | 木纹、布纹、锤纹都是今年纪念页的底纹。我倾向木纹，朴素一些，空处也好留给别的记忆。 | 用途牌分盛放、握持、装饰。我想看看同一样物件换个说法，是否会让平日没注意的用处显出来。 |
| 朝仓直央 | 您若问我怎样选，我可以分析三种纹理。不过既然只是纪念，直接告诉您我喜欢布纹，或许更省心。 | 先问用途再谈好坏，倒能少绕几圈。我对握持那张有兴趣，东西看着得体，拿着未必合意。 |
| 朝仓千夏 | 我想选锤纹，听起来就很有动静，印在纸上却安安静静。放心，我不会敲你的纪念页试声音。 | 装饰也算正式用途？太好了，不必每件好看的东西都先编一个特别有用的理由。我替它松口气！ |
| 久世守一 | 布纹看着亲切，木纹也好。三幅都是图，可别盼着摸一摸便能变出一条布，纸没那本领。 | 盛放那张我想看，尤其适合放点心的东西。若图上没有点心，那是我自己想的，怪不着展牌。 |
| 久世小澄 | 木纹不会因为画在纸上就变成木头，不过留下样子也够了。我想选细节看得清的那种。 | 只是装饰也没什么不好。值得留下，不一定非得盛东西或让人拿着做活，自己喜欢也是用途。 |
| 藤野宗平 | 今年让大家把材料图带进纪念页，这个主意好！我想留木纹，别给它另起个过分响亮的名号就行。 | 用途图不用考人，我可以放心瞧了。要是连挑个纪念图标都得作一番总结，反而耽误看展。 |
| 藤野春枝 | 我想要布纹，翻纪念页时像添了一小块软布，虽然摸上去还是纸。这样的小意思我挺喜欢。 | 我先看装饰那张。家里那些逗人笑的小东西，要是非问能盛多少、握得稳不稳，可就冤枉它们了。 |
| 松原恒介 | 锤纹图能把细小凹凸画清楚的话，值得多看两眼。只是选底纹，不买材料，这个我分得清。 | 盛放的图标最合我习惯，收东西总想归成一处。不过光选图，纪念页里可不会多出收纳地方。 |
| 松原纪子 | 布纹配不同展品应该都不抢眼，我暂时偏它。难得有个选择不牵涉进货，就不用替全家合计了。 | 握持那张让我有兴趣，东西摆得整齐，拿起来还得顺手。展牌若能讲清这一点，我愿意慢慢看。 |
| 松原晴人 | 三幅纹理图，很适合让我夸得各有千秋。不过问到我自己，木纹就挺好，没必要三张都推销一遍。 | 装饰图标听着有点像我，先把场面摆好看。开玩笑的，我也想看看盛放那张，实用的讲究不少。 |
| 松原莉央 | 我想留布纹，不是因为它比别的更划算。每次喜欢什么都得附上实用理由，也够累的。 | 用途写明白值得看，免得光听一堆漂亮话。我偏握持，拿着顺不顺手，比摆台时显眼更要紧。 |
| 松原叶太 | 锤纹图里一个坑能不能当一座小山？只是我想象的地图，不是真的探险。我想挑它当背景！ | 盛放是把东西放进去，握持是拿住，那装饰能不能装得像个大宝箱？里面什么也没有的那种！ |
| 花井庄吾 | 我想看布纹怎么画，桌上铺什么样子，连菜的印象都会不同。今天先看图，不急着安排新桌布。 | 盛放那张正对我的兴趣。盘子不是越大越好，端到眼前舒服，留的空也有它的用处。 |
| 花井佳乃 | 木纹让我想到大家把椅子拖近的样子，纪念页用它挺热闹。只是我的联想，不是展品介绍。 | 我想看握持图，手柄做得好不好，端一次就知道。不过今天用图讲，我倒想看看它怎么说明白。 |
| 花井结衣 | 布纹图会不会画出一条条像细面的线？我先承认，这又是我的食物联想。等展示时再认真看纹理。 | 我对盛放最有兴趣，同一口吃的放进不同小碗，连想先吃哪边都可能变。图上会怎么画呢？ |
| 花井悠 | 木纹拐来拐去，很像画菜单时不小心画长的线。我想看它怎样排进一整页，还不会乱。 | 握持那张应该能讲清怎么拿。我画菜单也想让人一眼懂，不过今天先学着看图，不急着改自己的。 |
| 水泽修吾 | 三幅材料图里，我会先看木纹。理由并不专业，只是那种不完全相同的线条，看着能松口气。 | 盛放、握持、装饰，不是三道需要答对的题。我可能会挑装饰，给自己一个不用立刻派上用场的选择。 |
| 水泽奈绪 | 布纹图的一格一格让我想到节拍，可它未必规规矩矩。我想看清再选，不怕多花一点时间。 | 用途翻页牌听起来容易懂，我很想看。先猜它要用来做什么，再看看还有没有自己没想到的说法。 |
| 水泽透 | 锤纹值得看，图能显示样子，不能替材料本身作保证。单纯留个底纹倒没问题，我也有偏爱的。 | 先说明给谁拿、装什么，才谈得上合不合适。三个图标不是万能答案，能让人先问一句也好。 |
| 柏木信彦 | 只看图选纹理，不考认材料，这一点我很赞成。我想看看木纹怎么画，讲解时别把观察挤掉了。 | 用途牌如果把拿起物件的动作画全，会很清楚。我期待握持那页，最熟悉的一步也值得认真表现。 |
| 柏木美纪 | 三幅纹理像三个故事的背景，我会先看布纹。柔和还是热闹，得等画面出来，不能只靠名字替它定调。 | 装饰那张让我想给普通物件配一段故事。不过作者若只想说好看，我也该让这个答案留着。 |
| 柏木纱穗 | 三种底纹写得很清楚，偏好却未必能由名字猜出。我想听人说喜欢哪里，也给没想好的人留点时间。 | 用途牌只有三类，物件的故事却未必只有一种。我想看装饰那页，有些东西留下来，并不是为了替换谁。 |
| 柏木铃 | 布纹的格子中间，好像能留小窗。我要先看它有多密，再想象纸上的房间，不能都挤满了。 | 装饰那张能不能是没住人的纸屋？它在那里就好看，不一定非要装一只小纸人进去。 |
| 黑川源藏 | 锤纹图我会细看，做得均匀与否，眼睛也能看出些意思。不过图归图，不能当实物替人下结论。 | 握持那页值得讲明白。东西握不住，再好看的名头也帮不上忙；具体怎么用，先听用的人说。 |
| 黑川铃音 | 锤纹落在纸上会是什么感觉，我有点好奇。并不是一定选金属的那张，布纹也想仔细看看。 | 装饰也列在用途里，我挺高兴。让人愿意看、愿意佩戴，是很具体的事，不必总解释成别的用途。 |
| 片桐岳 | 我先盯锤纹图，毕竟天天见这些痕迹。可越熟越不能随口说懂，画里有没有细处，还得认真看！ | 握持那张我想看！漂亮东西拿在手里也得合适，图示怎么把那个劲儿表现出来，我挺好奇。 |
| 森田哲夫 | 木纹图我熟，也想细看。不同方向排在一页里，感觉会变，不能只说都是木头就算讲完。 | 盛放与握持有时得一起想。今天只是分开看图，倒方便听人说自己先在意哪一样。 |
| 森田文枝 | 三幅纹理我都想看，可纪念页先偏锤纹。硬朗的样子也能配鲜亮颜色，不必一提金属就只想到沉。 | 我选装饰的兴致最大。东西让人看了心情好，已经做了件实在的事，用不着为漂亮道歉。 |
| 森田真帆 | 木纹、布纹、锤纹，我想试着想象它们排在一起。不过今天先看图，脑子动了，不代表马上开工。 | 握持图值得看，我尤其想知道它给谁画。手大手小都算数，可不能默认人人和我拿法一样。 |
| 滨野庄吉 | 木纹这名字一听就熟。不过熟归熟，我想选看着最有意思的，不能因为常见木板，就非挑它不可。 | 盛放那张我有兴趣，饭碗、物件，各有各的讲法。别担心，我还没打算拿一张图讲一整夜往事。 |
| 滨野凑 | 我偏布纹，听起来就不着急。实际画得怎样，等展示时慢慢看，挑纪念页也不用抢第一。 | 装饰也很好，放在那里让人喜欢就行。什么都忙着证明有大用处，连一张图都不让它闲着。 |
| 滨野小凪 | 木纹和锤纹都不是一条条整齐排好的吧？我想看图有没有把不同的地方也画出来，不只画最好认的一块。 | 有些杯子既能盛放，也能拿着看，那它属于哪张？可以自己喜欢就选的话，我就不替它争了。 |
| 早濑诚一 | 三幅是材料纹样图，不是摸一摸就能辨材的教学。我会选木纹，但不拿一张图替实物作判断。 | 用途图讲握持，我想看它是否把用的人也算进去。只给一个标准手势，未必谁都方便。 |
| 早濑梓 | 我想看布纹图能不能让我想到一排怪叶子。材料名字归名字，选纪念底纹时多想一点也没关系。 | 装饰图最好玩，拧一点、歪一点，说不定就成另一种样子。我先看演示，别忙着替图上的东西改造。 |
| 早濑树 | 我会看木纹，想找里面不重复的地方。纪念页可以随喜欢选，就不用装作已经认得每一种材料了。 | 用途牌让我想看看一件东西能有几种理解。只选图标的话，我偏握持，动作画清楚挺有意思。 |
| 田所仁 | 木纹看着踏实，我先偏它。不过这回不比哪幅纹理多、哪幅纹理大，正好让我少比一会儿。 | 盛放那张最容易让我想到装收成的筐。只是图标，挑它不代表今年得有一大筐成绩拿出来。 |
| 田所澄江 | 布纹我喜欢，像给纪念页也铺了块布。图再像也不必伸手摸，摸了还是纸，自己想想就好。 | 装饰那张我得看看。平时总问够不够用，过节还不能喜欢点单纯顺眼的？我就想看这个。 |
| 田所日和 | 锤纹听着有劲，我暂时选它！可别给我排什么第一名，图样又不会上场较量，喜欢就行。 | 握持最勾我的兴趣，能拿稳才好使劲。不过这是看图的小节目，不用拉人来比谁力气大。 |
| 织部沙耶 | 布纹我当然有兴趣，但纪念页未必就选它。锤纹的细碎亮处也值得看，习惯一种材料不妨碍喜欢别的。 | 装饰这一类，我想好好看。漂亮也有用，只是用处不一定能盛进多少东西来计算，合眼缘很具体。 |
| 织部杏 | 我想看布纹，但不会因为姐姐做染织就一定选它。她有她喜欢的，我也能挑自己顺眼的一张。 | 用途图不必答正确，真省心。那我想看装饰，一件东西只负责好看，也不算偷懒吧。 |
| 橘悠真 | 锤纹像一页小小的陨石地形！这是我的戏剧说法，真要介绍材料我会说清楚，不给它编来历。 | 盛放、握持、装饰，装备说明竟然这么日常！我想看看装饰那张，出场气派有时全靠一点小东西。 |
| 榊怜司 | 木纹适合做纸偶背景，可这回只是纪念页底纹。我会看图，至于拿它编什么戏，先别催我交作业。 | 装饰有用，没必要什么道具都能装水。我想看那张翻页牌，不是说看完就答应帮人做一套。 |
| 片山辰夫 | 木纹、布纹、锤纹，各有一副登场气质！我想留布纹，像给纪念页也拉开一层小幕布。 | 装饰那张不能小看，道具一亮相，人还没开口就有戏。今天先听展牌怎么讲，我不抢它旁白。 |
| 片山文 | 三幅图随便选，不算谁更懂手艺？那我挑锤纹，看着干脆。别因为我问得认真，就给它弄成考试。 | 握持的图我想看，东西拿着别扭，再漂亮也要说。至于喜欢装饰的人，我也没说他们选错了。 |
| 佐伯史郎 | 纹理图能记下看见的样子，触感还得另说。我对布纹的画法感兴趣，想看看它怎样让人联想到柔软。 | 同一物件可能有多种用途，分成三张图只是方便交流。我想看看装饰那页，别把分类当作唯一答案。 |
| 南条律 | 材料触感图这个名字很有意思，图本身并不变软，却能让人想到软。我会留意布纹，先听感受再谈名称。 | 用途是按使用方式来分的。我想看握持，但如果一件东西也能装饰，就不必逼它只留一个归类。 |
| 浦田岩男 | 我想看木纹图，平常盯着接缝多，单看纹路反倒不多。图做底纹，也不需要担起木板的活。 | 先问拿来做什么，许多事才能谈。我最想看盛放那张，装的东西不同，合适的样子也不同。 |
| 浦田实 | 木纹图大概会让我想起种植架，可锤纹也像一片坑坑洼洼的小地。我想看过再定，不先替自己划范围。 | 装饰我有兴趣，盆栽摆着也常让我高兴。今天是看图，不需要立刻给它安排一项大用途。 |
| 高桥由纪 | 今年的三幅材料图只用于纪念页，按偏好选。我自己还在木纹和锤纹之间犹豫，主持人也不用提前答好。 | 盛放、握持、装饰，各选各的，没有正确分配。我想看看装饰那张，事务表里很少给这种喜欢留栏目。 |
| 高桥修 | 我想选木纹，像把木头的样子带走，又不用搬木头。当然只有图样，别指望它替你撑住什么。 | 装饰这用途合我心意，放着也能办成一件事。只是看图标，我不用为了证明喜欢就马上做个模型吧。 |
| 三枝登志 | 布纹顺眼，我想看看。不过别先替我挑最旧式的那张，我也会喜欢没见过的样子。 | 握持那张该让用的人说话。我手里顺的东西，别人未必喜欢；今天听不同看法，我不嫌麻烦。 |
| 三枝航 | 我想看看木纹怎样画进纪念页，先不研究它还能派什么用场。单是喜欢一种纹理，也能算我的选择。 | 盛放那张让我想到纸盒，不过今天不用替所有东西安排位置。我想听一听别人怎么理解它的用途。 |
| 野村圭介 | 木纹图让我想起做小物件时剩的边角。上面那些不齐的线也值得画下来，不必专挑规整的地方。 | 装饰那张我想多看看。有些东西不好装物件，拿着也不方便，可看一眼就想起是谁一起做的。 |
| 野村美穗 | 布纹有许多不同样子，听介绍就想看看。选一张喜欢的，不必问它像不像这里惯用的配色。 | 盛放的图能让我想起不同的餐桌用物，不过我不急着替它取家乡的名字。先听作者怎样说。 |
| 野村桃 | 布纹像好多小格子连在一起，我想给纸屋挑这种背景。只是画在纸上，不会真的变成小被子吧？ | 装饰是不是可以放一只不会动的纸动物？它不用帮忙装东西，待在那里让人高兴就好了。 |
| 久野朔 | 木纹的线不全一样，做纪念页会有意思。我想看它们在哪里拐弯，今天不需要量清楚。 | 我想看握持图。纸上画得简洁，还要让人看懂动作，这一点比图案是不是漂亮更吸引我。 |


## 个人剧情挂接

每条只在原事件真实完成、当前关系合格且玩家主动选择回顾时调用；细节条件见10号文件与JSON。

| 人物 | 原事件ID | 事件 | 当前关系要求 | 对白 |
|---|---|---|---|---|
| 朝仓正臣 | npc.asakura_masaomi.heart_10 | 留给别人的一句话 | 不限当前关系 | 由纪主持这场，我听着名字就想起那回请她先讲实际做的事。我少说一段，事情反而交代得更明白，倒也不是坏事。 |
| 朝仓直央 | npc.asakura_nao.heart_10 | 这次不用你替我圆 | 不限当前关系 | 展品背后有多少工夫，得问做的人。我那次安排说得漂亮，却让由纪多收尾；她把账一列，我才知道漂亮得由谁来付。 |
| 朝仓千夏 | npc.asakura_chinatsu.heart_18 | 认真的那张画 | 该NPC为当前配偶 | 这里讲做东西的工夫，我就记起铃画我修道具那张。想让她画夸张点，她偏要那个普通样子。画没改，我只在角落起了个怪名。 |
| 朝仓千夏 | npc.asakura_chinatsu.heart_20 | 休演但不退场 | 该NPC为当前配偶 | 旧道具一多，我就会想起咱们在家收拾那天。都忙完了，纸花才掉下来；那回真不是压轴，我自己也把它忘了。 |
| 久世守一 | npc.kuze_moriichi.heart_02 | 能用的那一堆 | 不限当前关系 | 看这些材料，我就想起自己那堆“将来有用”的绳子。其中一段真断了，还替它留了那么久。最短那截倒得了个长名字，算我补的面子。 |
| 久世守一 | npc.kuze_moriichi.heart_08 | 一件已经没有用的东西 | 不限当前关系 | 旧物展叫我想起那件已经不能用的东西。你陪我留一小块作念想，剩下怎么处置让我自己定；不用修好的事，也能认真做。 |
| 久世小澄 | npc.kuze_kozumi.heart_02 | 别替它说可怜 | 不限当前关系 | 看旧布做的东西，我就想到你看我补布那天。哪里还能用、哪里该丢，我指得很清楚。补一块布，不等于整个人生都等着人救。 |
| 久世小澄 | npc.kuze_kozumi.heart_08 | 不接受的那一种帮助 | 不限当前关系 | 旧东西摆出来，总有人问为什么留。那次我不肯全换，也承认有一件该处理；两句话都是真的，不必替我删掉一句。 |
| 久世小澄 | npc.kuze_kozumi.heart_10 | 把一件事交出去 | 不限当前关系 | 看人展示做法，我会想到小树帮忙整理那回。他的方法和我不同，东西却摆得合用。我没抢回来，忙完还能接着跟你折纸。 |
| 久世小澄 | npc.kuze_kozumi.heart_16 | 纸鸟的第二个底座 | 该NPC为当前配偶 | 看到底座，我就想到农场家里那只纸鸟。翅膀的旧折痕我喜欢，立不稳的是底下；换那一处，不用连喜欢的也一起换。 |
| 藤野春枝 | npc.fujino_harue.heart_08 | 第一次没做好的袋子 | 不限当前关系 | 一看到布袋，我就记起自己那次新针法。起初还想藏拙，文拿出她做坏的东西，我们倒笑得痛快。失败的缝也有得聊。 |
| 藤野春枝 | npc.fujino_harue.heart_10 | 属于春枝的邀约 | 不限当前关系 | 这类手工聚会我喜欢，尤其想到那次用自己名字发的邀请。宗平的茶让他自己找，我这边还有针线和朋友，忙得很高兴。 |
| 松原恒介 | npc.matsubara_kosuke.heart_02 | 一段绳省了半天 | 不限当前关系 | 看绳子我就想起那回：省了一小段，倒花了半天工夫。价签写错也得由我改，不能拿自己的折腾让客人补账。 |
| 松原恒介 | npc.matsubara_kosuke.heart_06 | 例外不能只有他知道 | 不限当前关系 | 展品标得清楚，看着就省心。我那次给朋友的优惠没和纪子讲，害她又核一遍；省下的价钱，险些变成她多出来的工夫。 |
| 松原恒介 | npc.matsubara_kosuke.heart_10 | 不用卖也值得修 | 不限当前关系 | 旧木盒这类东西，我一看就想起咱们关店后修的那个。盖子终于合上，我还在算省了多少，嘴上却已经想请你喝点东西了。 |
| 松原纪子 | npc.matsubara_noriko.heart_02 | 全凭她记得 | 不限当前关系 | 展品有标签，大家就能自己找。我想到那回把东西照标签摆好，家里人再问在哪儿，我可没急着一件件报出来。 |
| 松原纪子 | npc.matsubara_noriko.heart_06 | 只听到一半的故事 | 不限当前关系 | 这里有旧广播，我就想起总听不到结尾的那段日子。后来我专门留出听节目的时间，让家里自己接手，才不用靠猜把故事补完。 |
| 松原晴人 | npc.matsubara_haruto.heart_08 | 笑一笑也不算交代 | 不限当前关系 | 说起准备东西背后的工夫，我就想到父亲列给我的那些收尾活。那时我想笑着混过去，他一条一条念完，我也只能动手补上。 |
| 松原莉央 | npc.matsubara_rio.heart_02 | 看颜色也算理由 | 不限当前关系 | 展品一多，我就想到那位只挑颜色的客人。我把实用差别都说完了，人家还是要好看的；我也照样包好，没偷偷替他换。 |
| 松原莉央 | npc.matsubara_rio.heart_06 | 刚好多出的一份 | 不限当前关系 | 看到合手的小物，我会想到那回给你留的东西。先讲用途当然没错，可有一处就是猜你会喜欢，后来我也承认了，你别只记前半句。 |
| 松原莉央 | npc.matsubara_rio.heart_08 | 这次是我说重了 | 不限当前关系 | 看设计要亲手试，这让我想起和真帆那次争执。试完我没把意见全吞回去，但难听的说法是我的错，两件事得分清。 |
| 松原莉央 | npc.matsubara_rio.heart_14 | 戴给你看 | 当前与该NPC交往或已婚 | 看到小饰物，我就想到自己买那枚发夹的时候。请你看歪没歪，不是要一句满分评价；我说了为什么喜欢，最后也按自己的意思留下。 |
| 松原莉央 | npc.matsubara_rio.heart_18 | 改好以后再夸 | 该NPC为当前配偶 | 一看小收纳，我就想到家里那件卡手的。尺寸写得再整齐，手伸进去也不会照纸上的数让路；那次你指出得对，我还记着。 |
| 花井庄吾 | npc.hanai_shogo.heart_04 | 照着旧纸做 | 不限当前关系 | 写材料和做法，我会想起咱们照旧纸做出的两种东西。同一段话，做出来差那么多，却都能吃；食谱上的字也不能替人尝。 |
| 花井庄吾 | npc.hanai_shogo.heart_10 | 今天的普通菜 | 不限当前关系 | 加工品一摆出来，我就想到和结衣做的那道普通菜。留住大家喜欢的，也改了一小处。问你今天好不好吃，比追问像不像旧味干脆。 |
| 花井结衣 | npc.hanai_yui.heart_06 | 留在嘴边的一口 | 不限当前关系 | 这里要把食物说明写清，我就想起咱们试两种味道那次。我兴奋得把顺序记反，重新尝过再核对，纸上的漂亮次序才没骗过舌头。 |
| 花井结衣 | npc.hanai_yui.heart_20 | 下次还做这一道 | 该NPC为当前配偶 | 看小吃展台，我就想到咱们一起取名的那一份。名字不放进菜单，最后分得不好看还重分了一回；属于家里的味道，也能这么慢慢来。 |
| 水泽修吾 | npc.mizusawa_shugo.heart_02 | 一场没有症状的谈话 | 不限当前关系 | 你那回只是来问候，我却连记录都准备好了。后来聊到那颗普通石子，反而坐得挺久。今天看展，也可以只说自己觉得有趣的。 |
| 水泽修吾 | npc.mizusawa_shugo.heart_06 | 对儿子的外行提问 | 不限当前关系 | 透解释那件小电器时，我问得很外行。他倒讲得明白。今天来看手艺，我有不懂的就问，省得点头点得比听懂还快。 |
| 水泽奈绪 | npc.mizusawa_nao.heart_04 | 别人都学会了 | 不限当前关系 | 美纪说起进步那回，我嘴上替她高兴，回头却悄悄加练。和你把目标缩成一小段后，才不那么慌。来看别人的好东西，也不用马上给自己加一道功课。 |
| 水泽透 | npc.mizusawa_toru.heart_02 | 响声不是故障 | 不限当前关系 | 你那回听见响声就想修，我还问你是不是连钟也要修成哑的。后来物主说喜欢，检查也没问题。展品会不会响，和它是不是坏了，是两件事。 |
| 水泽透 | npc.mizusawa_toru.heart_04 | 修好的和原来的 | 不限当前关系 | 岩男提醒我先说清要换什么，那回你也在。东西修好，不代表别的变化都能略过不讲。这里介绍用途，我还想听听做过哪些改动。 |
| 水泽透 | npc.mizusawa_toru.heart_16 | 够照亮书页的灯 | 该NPC为当前配偶 | 农场那盏灯，试起来才发现我讲的一个参数不合用。最后够照清书页，就是我们要的效果。今天看用途说明，我还是信实际用过的那一下。 |
| 柏木信彦 | npc.kashiwagi_nobuhiko.heart_02 | 只有他看得懂的示意图 | 不限当前关系 | 我那张说明图，连自己照着做都卡住了。来看手艺演示，我会先找清那一步，不能又让熟练替我省掉它。 |
| 柏木信彦 | npc.kashiwagi_nobuhiko.heart_06 | 不点名的一次提问 | 不限当前关系 | 铃那时私下做给我看，我才知道她心里已经很清楚。今天聊展品，我也想给慢慢开口的人留一点时间。 |
| 柏木信彦 | npc.kashiwagi_nobuhiko.heart_10 | 让别人讲一遍 | 不限当前关系 | 那场分享里，我少讲了一些，反而记下更多新想法。来工艺展也是这样，我想先听做东西的人把话讲完。 |
| 柏木纱穗 | npc.kashiwagi_saho.heart_16 | 空出来的那一格 | 该NPC为当前配偶 | 家里那一格，是我们一起找出来的，不是我整理漂亮就算数。看展品怎么用，我也会想起你那件东西原本的意义。 |
| 柏木铃 | npc.kashiwagi_suzu.heart_04 | 想得比说得快 | 不限当前关系 | 叶太那时讲得快，我的纸景还没介绍完。你等我说的那一段，我记得。这里也有好多东西，要慢一点才能讲完。 |
| 柏木铃 | npc.kashiwagi_suzu.heart_08 | 我不想换这张 | 不限当前关系 | 我最喜欢的那张纸画，没有换出去。和朋友另做一张，也能一起玩。这里有喜欢的东西，我可以多看一会儿就好。 |
| 黑川源藏 | npc.kurokawa_genzo.heart_02 | 谁把工具放反了 | 不限当前关系 | 工具放反那回，是我自己收错了。看东西也一样，先把来龙去脉弄清，再开口挑人的毛病。 |
| 黑川源藏 | npc.kurokawa_genzo.heart_04 | 照我这样做还不够 | 不限当前关系 | 岳照着做却不明白，我还越演越急。你那个外行问题问得对，少讲了缘由，再熟的手势也教不清楚。 |
| 黑川源藏 | npc.kurokawa_genzo.heart_06 | 没有名字的成品 | 不限当前关系 | 那两件相近的东西摆一起，岳做得好的地方是实打实的。评价成品，不能先看是谁做的，再决定夸哪一句。 |
| 黑川源藏 | npc.kurokawa_genzo.heart_08 | 该退回去重做的一件 | 不限当前关系 | 我交出去那件有问题，就该自己说明、自己重做。展台上看着光鲜还不算完，用起来如何，手艺人得认账。 |
| 黑川源藏 | npc.kurokawa_genzo.heart_10 | 先听再下结论 | 不限当前关系 | 那回谈手工，我先问铃音想做什么。东西还没听她讲明白，就急着下结论，哪能叫认真看过。 |
| 黑川铃音 | npc.kurokawa_suzune.heart_02 | 磨圆的边角 | 不限当前关系 | 那枚小配件已经能用，我还是想把会勾衣料的边角磨好。来看展品时，你也可以留意这种不太显眼的地方。 |
| 黑川铃音 | npc.kurokawa_suzune.heart_06 | 给你留的那一枚 | 不限当前关系 | 给你的那枚，我按实际试用改过一处。比起别人说好看，你能告诉我哪里顺手，我会更清楚接下来该怎么做。 |
| 黑川铃音 | npc.kurokawa_suzune.heart_10 | 写着她名字的订单 | 不限当前关系 | 父亲那句请直接和我商量，我记得很清楚。这里聊到配件，我也想自己说明怎样改过细节，不能只借别人的话站着。 |
| 黑川铃音 | npc.kurokawa_suzune.heart_14 | 一起生活以后 | 当前与该NPC交往或已婚 | 我们商量书和工具怎么放的时候，才发现生活有那么多具体的小位置。看展品的用途，我也会想到这些，不只是它漂不漂亮。 |
| 黑川铃音 | npc.kurokawa_suzune.heart_16 | 不用每次收起来 | 该NPC为当前配偶 | 农场里那块长期放工具的位置，是我们试着摆过才合适的。我的书不用总装回箱子，也没有把你的常用地方挤掉。 |
| 片桐岳 | npc.katagiri_gaku.heart_02 | 先说了没问题 | 不限当前关系 | 我先说没问题，机关偏在最得意的地方卡住，真够响亮的。展台上东西再像样，我也会记得先弄清它哪里还不顺。 |
| 片桐岳 | npc.katagiri_gaku.heart_04 | 顺手做了三回 | 不限当前关系 | 给铃音帮那点小忙，我当时找了几回顺手的理由。工具就在手边，嘴倒绕得比手远，今天看见细材料，又想起那阵笨样。 |
| 片桐岳 | npc.katagiri_gaku.heart_06 | 这回是叫你来看 | 不限当前关系 | 那件练习，我还没把缺点讲完，就先把你叫来了。展品旁边说得再起劲，也比不上当时真想让你来看那股高兴。 |
| 片桐岳 | npc.katagiri_gaku.heart_08 | 不是作品的全部 | 不限当前关系 | 那回差点把整件东西重做，幸好师傅点出了能修的地方。我把错处记下了，来看成品时，也想知道它经过哪些修改。 |
| 片桐岳 | npc.katagiri_gaku.heart_10 | 写上自己的名字 | 不限当前关系 | 把名字留在那件作品上，我是真高兴。可我还是学徒，署名不是说什么都会了，是出了问题也认得找谁说明白。 |
| 片桐岳 | npc.katagiri_gaku.heart_16 | 只在家里试的挂钩 | 该NPC为当前配偶 | 家里那只挂钩，试过才发现角度不顺。我真喜欢我们把它改合用的过程，展品再精巧，也得给实际用的人留句话。 |
| 片桐岳 | npc.katagiri_gaku.heart_20 | 卡住的小机关 | 该NPC为当前配偶 | 旧机关那点余地留得太窄，难怪又卡住。我们修过它，它还会出怪声，倒让我更想再玩一次，不必装成崭新的才值得喜欢。 |
| 森田哲夫 | npc.morita_tetsuo.heart_02 | 谁坐着都一样吗 | 不限当前关系 | 那张座面稳归稳，坐着不舒服也不行。你当时把感觉说具体，我才有地方改。看展品，手和身子的话也得听。 |
| 森田哲夫 | npc.morita_tetsuo.heart_04 | 图上没有的手势 | 不限当前关系 | 登志亲手示范过，我才知道她要怎样用。展品旁边站着谁，都不能光看年纪就替人把习惯猜完了。 |
| 森田哲夫 | npc.morita_tetsuo.heart_08 | 不合他口味的颜色 | 不限当前关系 | 真帆选的颜色，我当时嫌花，用起来却没碍着什么。来看东西，我还是有自己的口味，但没必要把不同的都改掉。 |
| 森田哲夫 | npc.morita_tetsuo.heart_10 | 留在物件上的人 | 不限当前关系 | 那件小物介绍起来，我先说的是谁会用、为什么这样做。展场人多，听每个人讲清可能慢些，可这功夫省不得。 |
| 森田文枝 | npc.morita_fumie.heart_02 | 太鲜艳的头巾 | 不限当前关系 | 那条鲜亮头巾，我就是喜欢，理由没多神秘。今天来挑喜欢的颜色，也不用先问它是不是足够稳妥。 |
| 森田文枝 | npc.morita_fumie.heart_06 | 丈夫不喜欢也没关系 | 不限当前关系 | 我和哲夫那件各留一部分颜色的小物，搭不搭，我们自己还会笑。看展品也一样，非得喜欢成同一种，才真没意思。 |
| 森田真帆 | npc.morita_maho.heart_02 | 做得太漂亮的盒子 | 不限当前关系 | 我给猫做得那么认真，它偏去选旁边的纸箱！来工艺展就想起这个，做得漂亮不代表已经问过用的人，猫也算。 |
| 森田真帆 | npc.morita_maho.heart_08 | 没问就修好的东西 | 不限当前关系 | 替朋友改好的东西还得改回去，那回我认得很实在。展品写用途，我会认真看，再能干也不能把人原来的需要擦掉。 |
| 森田真帆 | npc.morita_maho.heart_14 | 喜欢就说喜欢 | 当前与该NPC交往或已婚 | 试那件双人坐具时，我们用起来的习惯还真不一样。看展品越看越觉得，一起过日子的想法，要放到这些小动作里才说得清。 |
| 森田真帆 | npc.morita_maho.heart_16 | 先别动那一格 | 该NPC为当前配偶 | 农场家里那一格，你有自己的用途。我照着用过，才明白原先漏看了哪一步；改收纳不能光看我画得多顺眼。 |
| 森田真帆 | npc.morita_maho.heart_20 | 成品留下的一道划痕 | 该NPC为当前配偶 | 我们那件小木器，试用时多了一道不碍事的划痕。留不留得一起商量，倒不妨碍我喜欢这回做它时最痛快的那一步。 |
| 滨野凑 | npc.hamano_minato.heart_04 | 她想自己试一次 | 不限当前关系 | 小凪那件手工，我已经替她准备得太多，后来才坐着等她做完。来看这些成品，也容易想起动手的人自己经历了多久。 |
| 滨野小凪 | npc.hamano_konagi.heart_08 | 这回我自己来 | 不限当前关系 | 那件歪一点的小手工，是我和朋友争过以后商量着做完的。这里有漂亮东西，可我也记得自己那件为什么歪。 |
| 早濑梓 | npc.hayase_azusa.heart_02 | 颜色丑得很特别 | 不限当前关系 | 那块怪颜色，沙耶说穿身上不合适，我也觉得好笑。来看漂亮布色，总会想起它，失败样本也能留下一个很具体的笑话。 |
| 早濑梓 | npc.hayase_azusa.heart_08 | 丈夫的整齐小标签 | 不限当前关系 | 我把两页色样贴反，连诚一的整齐标签都带乱了。我们重排留下的那个小标记，想起就好笑，今天看色样可得多认一眼。 |
| 织部沙耶 | npc.oribe_saya.heart_02 | 不一样的同一块布 | 不限当前关系 | 看展时别只盯着崭新的颜色。你见过我那两片同批的布，用过以后就不一样了；你喜欢哪一片，我当时是认真想听。 |
| 织部沙耶 | npc.oribe_saya.heart_04 | 借走的小样 | 不限当前关系 | 展台上的布让我想到杏用走的那块小样。我那时确实不高兴，后来才把能用和要先问的说清；喜欢作品，也别替作者省了这一句。 |
| 织部沙耶 | npc.oribe_saya.heart_06 | 我替你挑的颜色 | 不限当前关系 | 这里的组合看起来不同，让我想起咱们和律谈的那块样品。换个摆法，颜色就变了；三个说法都留下，比逼谁认同我的有趣。 |
| 织部沙耶 | npc.oribe_saya.heart_08 | 被退回的漂亮东西 | 不限当前关系 | 展签要说用途，我很赞成。我也有过好看却不好用的作品被退回来，是和铃音查清原因后才重做的，不能光替漂亮辩护。 |
| 织部沙耶 | npc.oribe_saya.heart_10 | 留着磨损的边 | 不限当前关系 | 我想起那位只要维护、不肯换新的人。东西用旧了还被认真需要，比一直摆得完美更让我高兴；看展时我也会想它以后怎样被用。 |
| 织部沙耶 | npc.oribe_saya.heart_14 | 两条不必成套的布带 | 当前与该NPC交往或已婚 | 看这些配色，我又想起那两条不成套的布带。杏说不像一对，我倒觉得咱们各自挑得好；在一起也不必把眼光磨成同一种。 |
| 织部沙耶 | npc.oribe_saya.heart_16 | 第一块擦旧的布 | 该NPC为当前配偶 | 展品还新，难免看不出最常用的是哪一处。咱们家那块布倒写得明白，磨得最快的正是最好用的地方，我那时一边心疼一边想笑。 |
| 织部沙耶 | npc.oribe_saya.heart_18 | 给自己留下的边角料 | 该NPC为当前配偶 | 那些边角料没配成一套，我们反倒各做了喜欢的小东西，放回家里真用。今天看展，我也想留一点心思给这种不用标价的高兴。 |
| 织部沙耶 | npc.oribe_saya.heart_20 | 不用重做成新的一套 | 该NPC为当前配偶 | 你说一件布物常用在哪里，比我猜它受欢迎更管用。整理那批旧布时咱们就是这样聊的，后来连光影都没急着记成样本；今天也想慢慢看。 |
| 织部杏 | npc.oribe_anzu.heart_04 | 姐姐做的不是我喜欢的 | 不限当前关系 | 姐姐挑的颜色再好，也有我更喜欢的另一种。那次说清后我们聊得挺轻松，今天看展我也想自己选，不必负责给谁当样板。 |
| 橘悠真 | npc.tachibana_yuma.heart_16 | 最后一只旧包 | 该NPC为当前配偶 | 看展品写明归属，我就想起那次物资交接。旧合租屋公用的东西先问清、分好，再带自己的回农场，叫得再像任务也不能把别人的算进去。 |
| 榊怜司 | npc.sakaki_reiji.heart_16 | 别扔那个怪东西 | 该NPC为当前配偶 | 展品都写用途，倒让我想起家里那些怪纸件。我说全记得，摊开就有一件说不出干什么；后来分清要留和可回收的，共用地方也该留出来。 |
| 佐伯史郎 | npc.saeki_shiro.heart_04 | 被省略的协作者 | 不限当前关系 | 展签写作者，我就想到自己漏记协作者那回。律和梓的记录不是顺手添上的帮助，来源补全以后，别人才能知道每部分从哪儿来。 |
| 佐伯史郎 | npc.saeki_shiro.heart_08 | 写给看过旧结论的人 | 不限当前关系 | 看说明牌会让我想起那条已经发出、后来发现不准的记录。我把影响范围讲清再更正，不是把旧字擦掉就算；做说明的人得认得自己的改动。 |
| 南条律 | npc.nanjo_ritsu.heart_02 | 找的东西在手里 | 不限当前关系 | 展签让我想起我找标签那次，找了半天，手里捏着的就是。你指给我时，我还认真解释怎么漏看的……后来自己也笑了，字倒没写错。 |
| 南条律 | npc.nanjo_ritsu.heart_04 | 她问的是摸起来 | 不限当前关系 | 看布色会想起沙耶说材料温暖的那次。我先解释温度，摸过才明白她说的是感受；那两种说法都留下了，没有谁必须把另一种删掉。 |
| 南条律 | npc.nanjo_ritsu.heart_16 | 同一页的两种记录 | 该NPC为当前配偶 | 看展签怎样摆，我就想到家里那张便笺。我自己的分类再整齐，你不好找也没用；后来留出我们都看得懂的位置，私人记录仍各放各的。 |
| 浦田岩男 | npc.urata_iwao.heart_02 | 口头说说的一块板 | 不限当前关系 | 看展时聊怎么改可以，不等于已经托我动手。你见过那回熟人只是问能不能，我差点就做上了；热心也得先把这句确认清楚。 |
| 浦田岩男 | npc.urata_iwao.heart_08 | 没必要全换新的地方 | 不限当前关系 | 旧物演示让我想到和透意见不同那回。先问使用者在意什么，再谈留哪处、换哪处；你帮我们理清意见，不必替两个修东西的人判个输赢。 |
| 浦田岩男 | npc.urata_iwao.heart_10 | 木屑拼成的鱼 | 不限当前关系 | 木片展示一摆，就想起咱们下工后的拼图。实摆菜叶，我摆的鱼却让人认错，笑完还把它们放在一起；不做成正经物件，也挺好。 |
| 高桥修 | npc.takahashi_osamu.heart_02 | 省一趟多忙半天 | 不限当前关系 | 看人讲物件怎么省事，我就想到那回想一趟搬完。支撑研究半天，两趟早走完了；没省成我认，可也不能因此宣布越累越正确吧。 |
| 高桥修 | npc.takahashi_osamu.heart_08 | 长歪的纸房子 | 不限当前关系 | 看工艺展，我会想起和由纪摆那两座纸屋。一版规整，一版故意歪，她喜欢她的，我喜欢我的；咱们都试过，没必要只剩一个合格答案。 |
| 高桥修 | npc.takahashi_osamu.heart_10 | 留一点不想改的地方 | 不限当前关系 | 那件完成的模型有一处不像，我却不舍得为完美把它拆了，你还记得吧？今天看展也会想，做的人究竟喜欢哪一处，未必就是最像的地方。 |
| 三枝登志 | npc.saegusa_toshi.heart_02 | 先问放在哪里 | 不限当前关系 | 展品讲用途，我听着就想到你想帮我搬东西那次。我先说放哪儿、拿来做什么，帮忙才落得准；问一句，可比替我猜全省力。 |
| 三枝登志 | npc.saegusa_toshi.heart_06 | 想不起是谁送的那块布 | 不限当前关系 | 看到布，我会想起那块没弄清是谁送的旧布。春枝的记法和我不同，翻过东西也没确定；我照样留着，没必要编个故事给它配齐。 |
| 三枝航 | npc.saegusa_wataru.heart_10 | 请你来看我做的 | 不限当前关系 | 看手工展，我想起请你看自己做的纸盒。那回没借给姨母做的名义，确实是我喜欢；她也来提意见，轮到我认真听她说。 |
| 野村圭介 | npc.nomura_keisuke.heart_02 | 买来的比做的好吗 | 不限当前关系 | 看木片小物，我就想起桃不肯换掉的歪风车。咱们修了需要修的地方，才听明白她留恋什么；新的能买来，一起做的那段不能替换。 |
| 野村圭介 | npc.nomura_keisuke.heart_06 | 答应的是一起做 | 不限当前关系 | 看手艺人做东西，我会想起答应和桃一起做，却提前替她做完那回。后来重新拿出材料，让她带着走一遍；陪着做，可不能省成一个成品。 |
| 野村圭介 | npc.nomura_keisuke.heart_10 | 普通的一家人 | 不限当前关系 | 今天一看作品上写作者，我就想起我们一家那件小成果。样子不算漂亮，里面却有三个人的做法，我请你看时，最想讲的就是这个。 |
| 野村桃 | npc.nomura_momo.heart_02 | 纸屋装不下的大朋友 | 不限当前关系 | 看展品讲用途，我想到那座想装下所有动物的纸屋。我们比过它们要什么，原来不是把门画大一点，就谁都能住进去。 |
| 野村桃 | npc.nomura_momo.heart_10 | 留给不同朋友的屋子 | 不限当前关系 | 这里有好多不同样子的东西，像我、铃和小凪把纸屋摆在一起那回。谁也不用把自己的改成别人的，我们还留了位置让你想一想。 |
| 久野朔 | npc.kuno_saku.heart_14 | 两张都很不像的图 | 当前与该NPC交往或已婚 | 看别人留下的图，我会想到咱们那两张。画的是同一次相处，重点却很不一样；我没有改你的比例，把它们并排留着就能看见两份记忆。 |
| 久野朔 | npc.kuno_saku.heart_16 | 图纸整齐，外套不一定 | 该NPC为当前配偶 | 展台东西摆得清楚，我会想到家里那次整理。工作纸整齐，外套却占了共用地方，说工作重要也没用；腾出来以后，连找错地方的小物也找到了。 |

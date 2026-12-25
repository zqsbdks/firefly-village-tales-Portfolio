# 有限战斗接线：瓢虫硬壳与瞬态命中反馈

> 历史记录：本文保留原阶段的接口、决策与验证结论，其中“当前”“尚未”等状态指当时版本。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

从冻结 `v10_20261028_0152` 复制到独立 `gg_game_battle_work`。只启用来源确认的瓢虫物理减伤；并非完整被动、技能学习、训练师、组队战役或新的剧情奖励。

## 来源与当前工程政策

《游戏档案.md》871：硬壳使受到的物理伤害减少15%，适用物种包含瓢虫。917—918给出普通攻击威力30与伤害公式；原文不要求这里新增取整或最后最低1伤害。原纯模块来源与边界见 [battle_mitigation_slice.md](battle_mitigation_slice.md)。

- 宿主在真实 `InsectDomain.stats(uid)` 成功后，只从已验证保存个体的**当前species**派生能力，不接受UI名称、被动、技能或属性声明。
- 当前只有canonical瓢虫ID映射 `hard_shell`。其他五种已开放农场虫仍显示来源被动名及 `passive_effect_implemented:false`；不是把这些能力一起实现了。历史蟋蟀保持不支持，蜕变后的菜粉蝶按当前物种重新派生，绝不继承瓢虫能力。
- 练习对手继续为同物种/相同已算属性/相同被动的镜像，沿用对手亲密0、空主动技能的既有政策。不是来源里绿色品质的命名训练师。该练习对手政策仍是 `implementation_provisional`。
- 不增加永久HP损失、金钱、物品、虫本体属性或额外XP奖励。**既有** `battle_won`→养虫技能10XP观察保持原样；不能把这次接线说成以前或现在所有练习都无XP。无新增可选技能、等级学习表、训练师解锁或奖励。

## 接口及计算含义

`battle_start{insect_id}`、`battle_finish{session_id}`、取消及幂等请求协议不变。客户端额外passive/skills/stats不用于创建actor。`view.insects[].passive_source_name/passive_effect_implemented`按真实当前物种生成。

核心原 `damage()` 不改，硬壳只乘物理计算结果×0.85（包含公式原来的+1）；暴击、背击、元素、本系等既有乘法均保留。零攻击的中性普通攻击原算1、减伤后0.85，不暗中取整或抬回1。

新命中事件仅在防守者实际硬壳且本次physical时附：

```
mitigation: {passive:"hard_shell", multiplier:0.85,
             damage_before:<仅去掉硬壳时的计算结果>,
             prevented_damage:<damage_before - damage>}
```

原始 `attacker/target/skill/kind/damage/back/critical` 保留。没有多抽RNG、二次扣血或额外规则。这里是**计算伤害的减免**，不是保证避免了多少HP损失：过量伤害、同帧治疗/中毒可使真实HP差不同。UI可组合“暴击/背击/硬壳·物理减伤15%”，不该互相遮掉，也不在magic命中说硬壳触发。

UI须先接收完成帧事件再切结果，并限制跳过时的展示队列；重复终止/重开结果不能重播事件或声音。这些只是瞬态表现，不写入游戏存档或奖励收据；最终GUI验收另记。

## 保存与历史回执

配置和 `SAVE_VERSION=10` 不变，没有新保存个体字段。严格 `last_battle` 仍只有 `reason/winner/seconds/remaining_ratios`。旧记录不会因现今能力可用而重算。新完整读取仍验证原全部资源/日历/来源/域/回执，包括v6—v9固定链。

旧完成请求在新活动期间精确重放，只返回原储存结果，不结束新活动、不重新给奖励。新活动仍禁止保存；坏档加载仍保留当前Arena及账本。能力由当前已验证个体即时派生，故无必要为这个无状态能力另建迁移或重定价旧回执。

`tests/fixtures/legacy_v10_battle_result.json` 为冻结v10真实自然抓获瓢虫后、当时双方passive=none的实际练习结果，不是手写虫或回执。旁边requests记录原始捕获和结算意图。新测试保证其保存账本按原编码相同、旧回执只回旧值，随后同一个真实个体开始新练习才使用硬壳。来源原件从不覆盖写回。

## 2026-10-28 02:06 UTC 主机作用域结果

- 30套作用域检查 **55,897 / 0失败**：29套既有/新增回归53,524，另真实自然主机路线2,373；无脚本错误/警告。不与以前v10或纯模块整体数字重复相加。
- 自然路线实际到第85天捕获全部六种开放虫，真实喂养/睡眠后蜕变；普通/细分步/跳过的完整Arena事件、保存账本和结果相同。请求伪造被动/技能/属性无法替代真实个体，旧start回执不能在取消后重新生成免费活动，世界时钟在活动中暂停。
- 原冻结v10真实瓢虫保存兼容74检查包含在上述53,524里。旧结果/旧回执不重算，新练习才获得硬壳，坏来源/战斗结果/计数/资源快照保持当前活动。
- 纯Arena追加事件的216组原版对照属于原模块既有证据，不冒充当前完整UI验收。
- 当前产品hash：Session `573537de66eab7c7fd60465dd2b39c2be3536a16ff67da1c7bfae24bc7d76710`；Arena `8dfbee9f3b772676f712406281f2b61f6c77f5526e4fdc475c475db1ec6edcef`；Adapter `49c70ea002922774f397c61fcfa6cf07a577d10757a8a8978650d77755fd0e53`。Config仍为v10 `4c8ceace42955acec9c3ebed98949f482c9c20387f78ab34cb888beef74431c2`。
- 日志 `/tmp/gg_battle_scoped/results.json`、`/tmp/gg_game_battle_passive.log`、`/tmp/gg_battle_compatibility.log`。自然样本/战斗时长决定逐帧断言数，后续独立运行计数可不同；必须以各次最终日志为准。
- UI、独立复核、整项目冻结gate与负责人实际GUI仍待单独完成；当前没有main port。

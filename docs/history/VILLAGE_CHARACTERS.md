# 三位村民：老村长、祭司、巫女

> 历史文档：本文说的 `runtime/village_characters.gd`、`config/village_characters.json` 和 `tests/core/test_village_characters.gd` 已在 2026-11-12 删除（游戏从 2026-11-07 起只用 `runtime/villagers.gd` 的 56 人）。本文只留作记录。

> 系统说明：本文保留模块接口与来源约定，其中版本号、接入范围和“当前”状态是原记录时的情况。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

## 本轮边界

只实现用户选择的三位：`mayor` 白村长、`priest` 老神官（虫神庙祭司）、`maiden` 巫女（老神官的孙女）。不新增其他村民，不沿用泛称 `neighbor` 作为第四人，不擅自开启恋爱或结婚。

人物身份、对白、日程和地图位置由 `config/village_characters.json` 集中配置。当前农场坐标、人物绘制和对白都是工作占位，不是完整十二地图、最终人物美术或已确认正式剧情。三个角色都返回 `provisional: true` 和内容说明，界面须保留工作内容提示。

## 来源与未定项

本轮检查的六份资料来自 `/workspace/shared/game_design_source_20261027/originals/farm_game/`：`README.md`，以及 `docs/世界观与主线剧情.md`、`游戏档案.md`、`完善进度.md`、`待确认.md`、`整合成品方案.md`。这些是设计依据，不代表旧主体源码已被移植。

| 项目 | 依据 | 当前做法 |
| --- | --- | --- |
| 老村长身份 | 《世界观与主线剧情》276–309：振兴村庄但不强迫居民，管理风物志 | 使用这两项身份；没有强制主线任务 |
| “白村长”称谓 | 《游戏档案》970–976 | 沿用来源称谓，没有添加全名 |
| 村长生日/喜好 | 同上：秋22；喜欢鲤鱼等 | 生日映射为一年第78天；目前物品 `fish` 明确映射鲤鱼，因此配置喜欢。未把通用 `meal` 冒充萝卜汤 |
| 村长日程 | 同上：06家、08村务所、12广场、15村务所、19广场、21家；雨天06家、09村务所、17家 | 保留时间；地点映射为可步行的农场占位点 |
| 老神官与孙女 | 《世界观与主线剧情》101–112：祖孙共同住在古庙、保护古庙，不一定知道虫神真实存在 | 两个独立可交谈角色；对白不声称他们已知晓隐藏真相 |
| 孙女与主角关系 | 同上247–274：主角从未来过，成年后初次相识 | 首次对白明确初次见面；无青梅竹马/童年回忆 |
| 孙女的“巫女”称谓 | 用户本轮选择“巫女”；资料支持孙女身份，但没有确认其职衔 | 工作映射为同一人，配置显式记录映射状态；不增加另一位巫女、不误把已故奶奶加入村民 |
| 祖孙名字、生日、喜好、精确日程 | 资料未给出；《待确认》120仍把正式村民和婚姻列为待定 | 无另编姓名；日程和喜好显式标为暂定；生日明确未知并禁用生日倍率，三人恋爱均关闭 |
| 天气避险 | 《游戏档案》37、《完善进度》223–232 | 雨、雷雨、雪、冰雹走雨天日程；风、雾保留普通日程 |
| 好感规则 | 《游戏档案》998–1001和已有 `core/social_progression.gd` | 每日首次聊天+20，独立赠礼额度/喜好/星级；仍由社交核心结算 |
| 剧情完整性 | 《待确认》5–7：走向与简短占位仍需确认 | 新对白都是可替换工作文本；没有把村长十段待确认走向做成已确认剧情 |

### 未确认生日：不产生虚构生日行为

社交核心现在支持每NPC可选 `birthday_enabled: bool`。旧配置省略时默认 `true`，完全保留既有生日规则；`false` 时不应用生日三倍，不改变普通好感、品质倍率、每日额度等规则。非法类型（包括0、1、字符串、null）直接拒绝配置。

村长设置 `birthday_enabled=true`，保留来源秋22（78）。祭司和巫女设置 `false`，界面视图返回 `birthday: null`、`birthday_known: false`、`birthday_status: "unknown_bonus_disabled"`，因此确实是生日未知，不是一个测试日期冒充正式设定。为兼容既有社交配置结构，内部仍保留未使用的112；即使到了第112天也没有生日加成，界面不得展示该内部数字。

社交存档结构不变；已有未带该开关的配置按原规则加载。村民存档配置指纹包含这个开关，按不同生日政策恢复同一村民存档会原子拒绝；游戏整体还需继续使用其宿主配置指纹检查。

未实现的心愿使用各NPC独立的 `pending_story_<id>_<star>` 门槛，不自动放行2/4/6/8/10星，也不发放虚构剧情奖励。

## 运行接口

文件：`runtime/village_characters.gd`，依赖现有 `core/npc_schedule.gd` 和 `core/social_progression.gd`。

```gdscript
const Village = preload("res://runtime/village_characters.gd")
var village = Village.new()
village.configure() # 或传入完整配置；失败不覆盖旧状态
var context = {"day": 1, "minute": 600, "season": "spring", "weather": "sun",
    "stars": {"mayor": 0, "priest": 0, "maiden": 0}}
var actors = village.view(context).characters
var line = village.dialogue("mayor", context) # 只读
var talked = village.register_talk("mayor", context) # 记录首次见面/本日交谈
var state = village.snapshot()
```

- `defaults()`：读取JSON并返回深拷贝。
- `social_config(config = {})`：生成三人的社交核心配置；不创建第四个兼容NPC。
- `configure(config = {})`：校验恰好三人、非恋爱、时刻、文本、位置、路线；构造现有日程核心规则。
- `advance(context)`：只同步角色状态日期，拒绝倒退；睡觉/日切后与时钟同事务提交。
- `view(context)`：只读，返回 `{ok, characters: Array}`。每条包含 `id/name/role/identity/position/destination/location_id/location_name/activity/available/walking/visible/portrait_color/provisional/content_notice/met/talked_today/birthday/birthday_known/birthday_status/preferences_status`。位置是JSON安全的 `[x,y]`。
- `dialogue(id, context, kind="talk", item_id="")`：只读，返回 `{ok,npc_id,name,text,dialogue_key,provisional,content_status}`。按夜间、首次、当日重复、天气、傍晚、好感、季节与轮换日常选择。`kind="gift"`按该角色喜好返回礼物回应。
- `register_talk(id, context)`：返回当前对白后记录相识；夜间拒绝。**不会增加好感，也不会发物品。** 宿主仍需调用社交核心的 `talk(id)`，两者作为同一候选事务提交。
- `snapshot()` / `restore(value, context)`：保存角色首次相识、交谈次数/日期与配置指纹。恢复要求宿主日期一致；非法、缺字段、外加NPC、未来交谈、配置不一致全部拒绝且不部分写入。

上下文必需：`day` 1–1000000、`minute` 0–1559、`season`、`weather`；`stars`可省略（默认各0）。24:00–25:59映射午夜日程；1560是宿主强制睡觉边界，不作为可交谈时刻。

## 位移、夜间与宿主集成

所有占位点在当前1536×1024农场里，避开膨胀后的房屋、池塘碰撞边界。配置校验对所有点对用线段与障碍物边界求交，防止雨天改道穿墙或穿池。直线路径之所以可用，是这些占位点被有意放在开阔上方区域；这不是通用十二地图A*寻路。

日程切换后30游戏分钟内从前一目的地线性行走，之后停留。位置完全由时刻、天气与配置推导：不需要把易损坏的坐标塞入存档，读档同一时刻精确恢复同一位置。界面可在时钟十分钟更新之间做显示插值，但互动距离应以宿主位置为准。

- 22:00–06:00归家且 `available=false`，`visible=true`，让界面可显示“休息”的占位人物；当前没有真实住宅室内。
- 雨天变化采用相应日程重新求值。天气切换不是独立路径状态，宿主/界面可平滑显示新目的地；不存在声称完成跨地图自主寻路的部分。
- 尚未实现六星夜间敲门、节日全员广场、住宅私人物品对话、正式心愿、剧情选择、婚恋与NPC奖励。
- UI不要把所有三个角色共用同一个 `npc_id`。`talk/gift`必须传选中ID；陌生ID应拒绝。
- 宿主在存档中保存 `village.snapshot()`，读档先配置同一数据再 `restore`；每天推进后先 `advance`。`view`字段需由宿主接入，不代表仅有此模块便已经在场景出现。
- 交谈成功后将 `register_talk` 的 `text` 放入命令反馈；赠礼成功后再使用 `dialogue(...,"gift",item_id)`。资源不足/夜间/距离不够失败，不应先记相识或显示“礼物已收”。

## 已验证

独立套件：`tests/core/test_village_characters.gd`，Godot4.6.3；3441项检查，0失败，无 `SCRIPT ERROR`。

社交回归：`tests/core/test_social_progression.gd`，134项检查，0失败。新增可选生日开关的旧行为兼容、真/假分支、正负/品质好感、严格类型拒绝、存档往返；村民套件同时检查未知生日视图、112天无虚构加成、村长78天保留加成、不同生日配置指纹拒绝。

覆盖：恰好三人、村长来源时间、晴雨边界、雷雨/雪/冰雹避险、风雾正常日程、22点/6点及午夜跨界、行走起终点/中间态、所有天气每10分钟位置安全、只读查询无副作用、首次/重复/天气/季节/友好对白、JSON读档位置和对白一致、坏档原子拒绝、NPC交谈/礼物额度与点数隔离、无自动恋爱。

测试命令须隔离HOME/XDG并扫描脚本错误。集成套件和实机图形验收由宿主/UI接入阶段另行完成；此页的独立测试不替代端到端验收。

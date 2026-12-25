# 云端可玩竖切应用层

> 历史记录：本文保留原阶段的接口、决策与验证结论，其中“当前”“尚未”等状态指当时版本。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

**当前隔离工作副本为 v14 鱼饵/物理鼠标/精准收线五技能片，保留来源农场九鱼及既有全部事务/首次规则。** 用户于2026-10-28 16:05 JST确认的新设计与暂定数值、严格固定13迁移见 [FISHING_CONTROLS_V14.md](FISHING_CONTROLS_V14.md)。专项、UI、独立审计与整体验收分别记录；下方历史分节不代表当前玩法。

冻结的独立战斗片曾在 v10 接入真实瓢虫硬壳，同种练习旧结果不重算；本次 v11 正规迁移另外更新礼物/日记配置。接口与限制见 [BATTLE_PRACTICE.md](BATTLE_PRACTICE.md)，UI/整体检查点另记。

v12 获取事件/旧档不确定性政策见 [ACQUISITION_HISTORY.md](ACQUISITION_HISTORY.md)。v11 接口、来源边界与旧档三处指纹转换见 [SOCIAL_MUTATION_V11.md](SOCIAL_MUTATION_V11.md)。

`runtime/game_session.gd` 是正式游戏应用服务，不实例化旧 GameState/LifeSystems，不导入 examples。
单一 `SequencedLedger v2`（通过 `runtime/session_ledger.gd` 私有适配） 保存钱、体力、背包和所有域的权威快照。Farm、Orchard、Livestock、Clock、Capture、InsectDomain、Gathering、Commerce、Production、SocialProgression、ProgressionCheckpoint 都在候选上执行；失败整笔弃置。Clock 的体力是经校验的镜像，不是第二份可独立消费的钱/体力。

## 界面接口
- `new_game() -> Dictionary`
- `command(action, args={}) -> Dictionary`：成功 `{ok:true,result:...,session_id:...,insect_id:...}`；失败 `{ok:false,error:...}`。
- `view()`：day/minute/season/weather/money/stamina/hp；inventory 数组 `{id,name,quantity,quality}`；plots 数组 `{id,crop,stage,cultivated,watered,...}`；insects 数组 `{id,name,stats,...}`；social.mayor/priest/maiden；characters三人实时位置数组；player_position 是 Vector2；fishing/battle/last_fish/last_battle；新增 `trees`、`orchard_plots`、`livestock`（下详）。
- `save_game(path)`、`load_game(path)`。
- `set_player_position(Vector2)` 不消耗事务。
- `advance_time(real_delta, paused=false)`：菜单/钓鱼/斗虫暂停不积累补时，标准速度每十真实秒为时钟汇聚边界，存档中的Clock小数余量参与下一边界，不产生资源操作回执；view 按状态代缓存。保存包含尚未汇聚的小数时间。

地块 ID `plot_01`…`plot_24`。动作：

|动作|参数|
|---|---|
|till/water/harvest/clear_withered|plot_id|
|sow|plot_id, crop_id；34项见view.crop_choices，默认turnip|
|buy|offer_id，quantity=1；实际来源商品行，不接受旧item_id新购买|
|sell|shop_id,item_id,quantity=1,quality=0|
|ship|item_id,quantity=1,quality=0；必须接近出货箱|
|refill|无，水补至24|
|capture|可选 point_id=meadow_0…meadow_15；仅真实开放/未用点，默认选附近可捕捉点；需网、1体力、104距离|
|metamorphose|insect_id, expected_species；实际来源条件和个体状态复核，不赠送钱或XP|
|feed|insect_id,item_id,quality0..3；UI显式选真实食物，缺省leaf_feed/0仅保留旧行为|
|talk/gift|npc_id=mayor/priest/maiden（默认mayor）；gift另item_id默认turnip、quality0..3默认0；要求实际在NPC104范围且非夜间|
|gather_hit|point_id=weeds_01…16,tool_id=hoe/watering_can/net/rod；真实工具/104距离/体力校验，无刷新|
|craft|recipe_id=fertilizer_normal；一批实际5纤维+2木材→5普通肥料；先quote_craft只读核验|
|cook|无，2萝卜→1蔬菜料理|
|eat|item_id=meal，quality0..3默认0；真实消耗对应品质1份，生命/体力均无收益时不消耗|
|sleep|可选 expected_day；建议UI传当天以防双击跨日|
|tree_plant|plot_id=orchard_01…06，species=cherry/peach/apple/persimmon（缺省peach）|
|tree_harvest|tree_id（真实tree:N，由plant返回）|
|animal_buy|species=chicken/cow；苏禾牧场104范围/09:00–16:00/非节日；sheep明确未解锁|
|animal_feed|quantity=1；从背包取干草存入饲料槽，不是凭空喂食|
|animal_grazing|enabled:bool，开关放牧|
|animal_care|animal_id；只摸摸，不收产物，每日一次|
|animal_collect|animal_id；只收已就绪产物，牛要求背包有普通挤奶器|
|fish_start|site_id=farm_pond,bait:bool；实际钓点104/真实rod/2体力；显式用饵成功扣1且WAIT×0.6暂定，不用饵独立选项|
|fish_finish|session_id；严格拒绝客户端奖品字段，只读固定物种和内部终局|
|fish_free_slot|session_id,slot_index,item_id,quality,quantity；仅同一终态真实满包失败后，明确确认精确整格丢弃；保护工具/任务物品|
|activity_discard|session_id，活跃或终态均可放弃；不返成本、不发奖励|
|battle_start|insect_id，开始练习斗虫|
|battle_finish|session_id（读取内部真实终局）|

普通UI点击不传请求身份，由单写host分配下一序列。外部重试必须同时带 `operation_id`、`request_seq`、`save_id`（view返回next_request_seq/save_id）；缺项拒绝，不会把旧ID重新包装成新seq。身份是固定档案分支+epoch1+host+seq，operation_id仅为绑定在请求指纹中的标签，绝不是可换seq重发的幂等依据。窗口内同序列同指纹返回原结果；不同请求冲突。窗口外 `request_retired`、`applied_now=false`，不比较旧内容、不重发奖励。调用方必须保留原序列，禁止给旧请求重新编号。

`fishing_session` 是活跃 FishingSession，UI 调 `advance(delta,left,right)` 与 `pull_hook()`。WAIT/TEASE 不能提竿，BITE 提竿进入 FIGHT；swim_direction 正向时左拉，负向时右拉，松开降张力；当前v14双按为真疲惫精准收线/错时张力成本，见上方合同，不再是玩家默认双按放线。`battle_arena.advance(delta)` 驱动完整实时自动战斗，读取 actors/positions/hp/result；不是运行一帧即结算。练习对手不发明剧情或冠军奖励。

## 存档
当前版本8 envelope 包含全配置指纹、payload SHA-256 校验。先写同目录 `.tmp`、flush、读取比对，然后原子 rename 替换；失败保留旧档与内存。读档先构建独立候选，校验配置、各域、日历一致性、体力一致性与位置，全部通过才交换。Clock 配置和 Capture 点位/规则也校验，不允许存档偷偷替换恢复配置。

睡眠与26点自动日终共用入口；旧天气结算旧日田地，同步结算果树成长、牲畜饲料槽/放牧/次日产出，再推进生产/社交/虫子/捕捉/商店，成功写自动档后才提交。写失败不推进一天；相同回执不会重复日结。自动日终执行 Clock 的50%恢复规则、至多100G医药费及受保护的不同格子掉物；正常睡眠无处罚、回满。两者均在成功存档后才把实际角色送到家门外安全出生点（见v7节）。钓鱼/斗虫过程中禁止手动保存和读入带活跃会话的档案，避免半场重放领奖；可正常加载已有完整档。

## 数据映射与明确的竖切默认
现已映射34种作物和11个明确命名变异，鱼/虫生成仍只有既有竖切；不是全量生态或最终平衡。

|运行ID|来源reference_catalog|采用值|
|---|---|---|
|turnip|source_ref:crops:3adafd3aa9ce56ca9bcb|萝卜，春，4天，种20G、售35G；阶段[1,1,2]|
|potato|source_ref:crops:3eefcbb445ad173360af|土豆，春，6天，种50G、售80G；阶段[2,2,2]|
|cricket|source_ref:insects:8344b7d11e27fa88f6db|蟋蟀、刃、1星成虫|
|cricket stats|source_ref:insect_stats:8f8c9e0d53b88bd114be|基础[15,18,11,12,9,20,21,14]，成长[2,2.4,1.4,1.6,1.3,2.6,2.9,1.8]|
|fish|source_ref:fish:e20ca8f0f81148fc8968|鲤鱼；出货40G/即时20G，钓鱼操作参数仍暂定|

蟋蟀春季开放捕捉是方便测试的显式覆盖（来源原为夏/秋）；鸣唱被动尚未接入，练习战使用 none，不声称还原。IV固定5、勇猛性格、100%网捕、每天8点、喂养+2亲密/+1攻击训练均为竖切默认。500G开局、48背包槽、24水容量、基础料理为默认；无NPC原创故事、婚恋、融合、任务冒充正式内容。v8采用来源原价出货、即时半价；不再使用旧两倍base_price适配。48格暂时保留，未来30格迁移另行处理，不能截物。

## 验证
专属测试 `tests/session/test_game_session.gd`：349检查、0失败。包含四夜农耕、成熟收获、料理/赠礼/聊天、买卖、捕虫UID、喂养、斗虫完整终局、钓鱼真正捕获、重复回执、资源不足原子失败、坏档/配置不匹配拒绝、位置恢复、写失败/自动保存失败、暂停与无receipt时间、26点统一日终。

```sh
mkdir -p /tmp/gg_game_session_home/{data,config,cache}
HOME=/tmp/gg_game_session_home \
XDG_DATA_HOME=/tmp/gg_game_session_home/data \
XDG_CONFIG_HOME=/tmp/gg_game_session_home/config \
XDG_CACHE_HOME=/tmp/gg_game_session_home/cache \
godot --headless --path /workspace/shared/gg_game_cloud --script res://tests/session/test_game_session.gd
```

## v2 有界请求协议（2026-10-27 修复）

首次建档生成随机save_id，恢复保留；不以每日/启动随机epoch来清历史。当前仅明确支持固定指纹的v6/v7迁移；v1—v5未发布测试档仍拒绝。这里v2指旧envelope，内部SequencedLedger仍是v2。配置指纹、SHA只是损坏检查，不是反作弊签名。

SequencedLedger只允许严格下一seq，64条近期回执及单调compacted_through；command结果同事务裁剪。Commerce与Production的host操作ID规范为seq:N，只移除已退役前缀的幂等元数据，不删除资源、商店累计售卖、生产完成状态。Production当前竖切只开放基础料理/睡眠；潜在设备队列引用的操作ID受到保护，不盲删未完成作业。读档校验请求窗口精确覆盖、领域操作不得超前、退役历史已裁剪。自动时钟不消费seq，睡眠/26点同正常事务滚窗。

当前验证为自然160次买卖+70次日结后，ledger receipts、commands、Commerce/Production histories均<=64；退役请求保存重开后仍拒绝。无任何“清空v1 receipts又允许旧ID当新请求”的路径。失败不消费seq，不修复为跳号；同期同步UI操作是可信单写host，不是持久网络队列，尚无异步队列恢复承诺。

仅解决本竖切去重历史增长，不宣称无限世界：虫子收藏等玩家内容不删除，仍有JSON大小/集合上限、1e9协议计数上限、1e6日历上限及磁盘容量；其他未接入域不能据此宣称长期支持。

满包时钓鱼终局保持可重试，也可activity_discard原子放弃；放弃后重复finish不再奖励。枯萎田块clear_withered保留耕地，清除作物/枯萎标记，非当季作物依然正常拒绝播种。bait仅接受布尔值，不接受字符串“false”。last_fish/last_battle严格校验Dictionary、字段、枚举、数值/真假关系，坏档拒绝且原活跃对象不变。


## v3 果树与畜牧应用整合（2026-10-27）

调用真实 `core/orchard_domain.gd`、`core/livestock_domain.gd`，不复制领域算法、不修改核心或旧版主体。已有349项应用回归继续通过；新增 `tests/session/test_game_farm_life.gd` 204项检查通过（Godot4.6.3，0失败、无SCRIPT ERROR）。测试文件采用带PID和Crypto随机nonce的独立 `/tmp/gg_game_session_<pid>_<nonce>` 与 `/tmp/gg_farm_life_<pid>_<nonce>`，可并行运行而不共用存档。当前工具命令可能在不同PID命名空间都返回PID2，故不能只依赖PID隔离。

### 视图与回执

- `trees`: `{id,species,name,plot,planted_day,growth,growth_days,fruit,hp,mature,harvestable}` 数组。`tree_plant` 返回 `tree_id`（顶层及result）；`tree_harvest.result.items` 是真实奖励条目。
- `orchard_plots`: 六个 `{id,tree_id,occupied}`。这些是宿主设计的独立果园位置，与24块农田分离；不接受客户端 `spacing_clear`、`farm_empty_ground` 等可信判断，也不开放任意地图摆放。读档同样拒绝树占用未知/农田位置。
- `livestock`: `{animals:[{id,name,species,serial,affection,touched,grazed,ready,outdoors,product,tool}],grazing,hay,capacity}`。`animal_buy` 返回 `animal_id`；收集回执 `result.items` / `result.events` 来自领域计划。`ready` 是可收产物，不等同于当天已喂。
- 新动作只接受上表字段和完整外部请求身份；额外 `price`、`reward`、`tool`、`placement` 等拒绝。喂养数量只接受1…10000范围整数，放牧只接受布尔。

### 饲料、日结与时钟

`animal_feed` 立即从背包扣除干草并增加持久化 `hay_store`（视图 `livestock.hay`）。没有动物也可先存粮；最多10000份。日结由宿主为未吃草动物按稳定记录顺序分配已有槽粮；不足的动物不会凭空吃饱，也不阻止过夜。消费的槽粮已预付，领域计划的hay成本会校验恰好等于分配数量后由槽粮结算，**不会再扣第二次背包**。剩余槽粮跨日/存档保留；已吃草动物不消耗槽粮。未喂饱的动物次日没有产物，产出状态按核心每日重算，不承诺积攒多个未收产物。

摸摸每日一次、无物资/体力成本；鸡的care不会顺带收蛋，collect仍保持核心捡蛋附带抚摸的规则。牛collect以宿主确定的挤奶器工具调用；要求背包持有普通品质工具，提交时消耗并归还同一工具，不允许客户端声称持有。满包/工具缺失时不清ready、不改变好感或随机状态；释放空间后可安全重试。

正常时钟推进同步畜牧，跨过9点—18点整个区间也会先经过9点放牧观察点；安全天气才记已吃草，18点后回棚。WorldClock的 `sun` 显式映射为Livestock的 `sunny`。同一天24…26点映射到Livestock允许的23:59，只有共同日结推进天数，不会提前进入第二天。暂停/钓鱼/斗虫保持原行为。保存的小数累计时间也同步牲畜候选，避免保存于9点边界时漏掉放牧。

睡眠失败丢弃整笔候选：果树成长/挂果、动物好感/就绪、槽粮、时钟、生产和主账序列均不发布；成功写自动档后才交换。每份存档必须同时有orchard/livestock/hay_store，验证各域日历、果树季节、饲料范围与配置指纹，不会只加载旧域、默默初始化新域。

### 真实来源与竖切边界

|运行映射|确认来源|采用值|
|---|---|---|
|cherry|source_ref:fruit_trees:d62b7b2327a33307f749|春结果，28天，苗900G，果80G|
|peach|source_ref:fruit_trees:ac28fc89131f2889063b|夏结果，28天，苗1200G，果120G|
|apple|source_ref:fruit_trees:ea03076a4b1cc439ed2c|秋结果，28天，苗1000G，果100G|
|persimmon|source_ref:fruit_trees:e972851e82b2fd34e718|冬结果，28天，苗1100G，果110G|
|hay|source_ref:shop_offers:ffb311ae28cbbc274e88|购买50G|
|milker/shears|source_ref:shop_offers:520273a1bf973ef33d0a / 5b19cb6dd8c4723f0a78|购买500/600G|
|chicken/cow/sheep|原始 `farm_game/docs/游戏档案.md` §5，158—164行|800/1500/2000G；羊锁定；容量8；吃草+10，干草+5；未摸-5|
|egg/milk/large_egg/large_milk/wool|同源1184行|出售50/125/95/200/180G|

成熟树在结果季每天结1果、最多3果，来自§4原文；不浇水、不缩短28天。全品种仍保留自然季节：春1种桃到夏1可首次收获；春1种樱桃长成时已入夏，需要等下个春季，不伪称同季立刻可收。原文未要求跨季清除已成熟挂果，故保留已有果子，仅停止非当季新增。

**明确的临时配置**：新增开局桃树苗1、干草4方便试玩，无编造赠礼剧情；保留500G。六个果园位置、全普通果品质、固定随机种子、摸动物+15、干草转售25G、统一村店全年全天交易是竖切策略，不声称正式平衡/完整地图/真实牧场营业时段。原文牧场9—16点尚未接独立商铺。果实/畜产品销售按Commerce半价规则显式设置2倍base_price。树苗转售价按原始1208行映射为购买价一半；挤奶器/剪刀售价100G按1210行设置。

只开放种树/成长/采果、鸡牛购买/放牧/喂食/摸摸/收集/出售。砍果树、野外采集、畜棚扩建、羊解锁、宠物与其心愿尚未接应用入口；核心支持不等于主体功能完成。


### 小数时间与失败恢复

`advance_time` 按ledger实例缓存Clock余量/周期/活跃状态，普通帧不重新构建全部域。存档前4秒、读档后6秒与不中断累计10秒同样到06:10，不会重新等满10秒。自动日终前所有验证和写盘成功才消费累计时间；失败保留旧ledger和完整 `_elapsed`，UI可暂停提示，修复路径后 `advance_time(0)` 精确重试。失败后手动保存可保留26点pending快照，读回后零增量也能完成日终；成功不重放第二次。钟内已生成pending保持50%恢复，不改写成主动睡眠100%。`tests/session/test_game_time_recovery.gd` 25项专测通过；反复失败、恢复一次、普通手动保存失败、暂停余量、零增量恢复均覆盖。


## v4 真实进度记录、图鉴、日记与练习委托

`runtime/game_progression.gd` 的纯候选规划器已接入同一GameSession事务，内部是 `ProgressionCheckpoint`、32事件尾窗。外部仍由64条主账回执先处理重试，回执命中不重新规划经验/交付/奖励；旧请求退役后不复活。内层事件序号不等于主账命令序号，包装层 `last_parent_seq` 绑定真实宿主命令。首次建档在seq1同时记录进度第1天；保存必须包含完整progression域，其save_id、配置、parent不超前、进度日与Clock一致，日记页只允许已经过去的日子。先前内部v1—v3档明确拒绝，不静默补空进度。

### UI命令

|动作|参数|结果|
|---|---|---|
|quest_accept|quest_id=practice_turnips/practice_carp|result.instance_id及顶层instance_id，宿主生成quest:seq|
|quest_deliver|instance_id、item_id、quantity（默认1，正整数）|从真实背包按低品质优先扣交付物；允许分批，禁止超交|
|quest_claim|instance_id|满足数量/图鉴条件且未过期后，仅一次发放配置奖励|

额外XP、cost、reward、facts、event_id、day、client instance等字段拒绝。没有通用award_xp、图鉴登记或日记发布入口。`temple_repair`、`visit_altar`、`choose_talent` 一律 `content_unavailable`，并非点击即可完成故事。顶层重复回执的详情以 `result` 为准。

`view().progression` 是只读展示投影：

- `skills[]`: `{id,name,xp,level,next_xp}`；7项技能，满级next_xp=0。
- `catalog[]`: `{id,name,category,count,best_size,size_known}`；已实际收获/捕获/收集的品种，count是已结算观察次数，不等于物品总数。
- `quests[]`: `{instance_id,quest_id,title,deadline,needs,delivered,claimed,expired,can_claim}`。
- `available_quests[]`: `{id,title,description,needs,reward,days,can_accept}`。集合类只接受一次；委托类至多3个未过期且未领取实例。
- `diary`: `{today:[{text,category}],pages:[{day,entries:[{text,category}]}]}`，按天排序。睡眠选取当天最多两个不同类别的主要记录；没有记录则生成明确的练习日记平静页。
- `provisional:true`、`bonuses_active:false`、`temple_available:false`、`talents_available:false`。经验/等级可记录，不宣称每级技能加成或天赋效果已经作用于其他域。

### 只观察实际成功的结果

|实际动作|记录内容|
|---|---|
|开垦/播种/首次浇水|种田XP1/2/1；同日已浇水的ok/no-op不加XP、不追加进度事件|
|作物收获|种田5+品质×3+变异10、真实产物图鉴、当日日记|
|果树采收|每个真实果子种田XP3、实际果种图鉴、当日日记|
|捕虫|注册成功的真实虫UID所含品种；5+星级×5，第一次图鉴再20|
|喂虫|实际成功并付款后养虫XP2；重复喂养失败不加|
|钓鱼完成|只读内部真实caught/perfect终局，已领取鱼才入图鉴/日记；5+难度×5，完美再10|
|摸动物|真实animal_touched事件XP3，重复摸摸不加|
|收畜产品|真实animal_product事件XP5、真实产物图鉴/日记；鸡若本次同时首次被摸，单个规划内再加XP3|
|练习斗虫胜利|真实终局获胜UID属于玩家虫子且非取消，养虫XP10；没有虚构冠军/金钱奖品|

钓鱼当前只明确鲤鱼身份、caught/perfect，并未测量尺寸；图鉴 `best_size=0,size_known=false`，不把1cm或随机尺寸当成真实捕获。来源确认鲤鱼难度1星（source_ref:fish:e20ca8f0f81148fc8968）、蟋蟀1星（source_ref:insects:8344b7d11e27fa88f6db）。尺寸范围资料存在不等于本次测得尺寸。

所有观察先产生候选，成功合并经济cost/reward与全部域后才发布。满包收获/鱼/畜产品、缺工具/饲料、失败赠礼等不偷偷留下经验或图鉴；渔获放弃不会登记。练习奖励满包时钱和claimed标志都不改变，腾出空间后可重试。日终关闭旧日日记并推进进度到次日，与Clock/果树/畜牧和写盘一起成功或一起回滚；自动26点沿用同一路径。

### 确认数据与临时练习数据的边界

技能累计阈值100/250/450/700/1000/1400/1900/2500/3200/4000来自原始 `游戏档案.md` §22（1158行）；上述经验数值来自1160行，**来源自身标注“暂定”**，不是最终平衡。所有已记录物品沿用当前实际runtime ID；没有把adapter的sample_fish/sample_insect或stone奖励默默带入主体。

两个委托均明确是练习，不属于任何正式NPC、主线、神社结局或已确认成就：

- `practice_turnips`「练习委托：交付萝卜」：7日期限、2萝卜、奖励80G+干草1。
- `practice_carp`「练习委托：登记鲤鱼」：336日期限、实际领取过1种鱼、奖励40G+鱼饵2；当前鱼种仅鲤鱼。

期限、数量、奖励、日记分数/模板均为本竖切临时设置。核心要求11个区域与天赋的结构字段，所以运行配置保留明确unavailable占位并关闭全部入口；读取到已修复区域、已选天赋、每日剧情选择、任何结局标志也拒绝。这些结构占位不是已做好的神社或剧情，更不代表补完世界观。

完整日记和委托记录属于玩家内容，不随重试尾窗裁剪；仍受核心4MB进度快照、外层保存大小和日历上限约束，不宣称全游戏无限常量存档。

专测 `tests/session/test_game_progression_session.gd`：248项通过、0失败。包含真实两地块收获、重复浇水防刷、真实鱼终局和满包后重试、无尺寸假记录、捕虫首次加成、动物双事件、部分交付/过期/奖励满包、旧回执退役、进度保存恢复/坏档拒绝与不可用故事状态拒绝。adapter自己的2206项测试不等同于主体全部功能可玩；界面验证由UI任务另行报告。


## v5 三名村民宿主整合

旧`neighbor`已替换，不保留假别名。当前只包括`mayor`白村长、`priest`老神官、`maiden`巫女（神官孙女、用户称谓映射），不另造未定本名。`runtime/village_characters.gd`与独立JSON负责工作版日程/对白，宿主负责把相识记录与社交、背包、主账共同提交。完整来源和暂定内容边界见 `docs/systems/VILLAGE_CHARACTERS.md`。

`view().characters`是三人数组，含id/name/role、position与destination（[x,y]）、activity/location_name、available/walking、met/talked_today、provisional、生日是否已知。`view().social`只含三人的Social状态。`talk/gift`返回`result.text/name/npc_id/dialogue_key/provisional`，而不是向界面打印底层字典。

宿主用实际角色位置与player_position验证104距离和22:00—06:00不可互动，不能通过UI参数伪造坐标或可用性。`live_characters()->Array`为轻量只读接口：每个ledger代缓存Village/Clock/Social，只对相邻合法游戏分钟位置插值；Clock小数余量与runtime小数累计参与位置，不需每帧提交经济账或重新构建所有域。view缓存、实时绘制与可交互距离使用相同投影；说话/赠礼使用对应有效分钟，避免画面走过去但宿主还判定旧位置。自动保存失败时不在画面上消费已回滚的时钟进度。

- 说话首次有介绍、当天重复有重复对白，但社交每天只加一次；外部重试不再增加见面次数。
- 礼物可以先于第一次说话，不冒称已经聊过。赠礼质量严格0普通/1银/2金/3紫，准确扣该品质物品；缺少该品质不会挪用另一品质。好感倍率1/1.15/1.3/1.5来自源规则。
- 白村长生日秋22（年度第78天）有已确认生日倍率；祖孙生日未知，核心新增可选`birthday_enabled=false`明确关闭加成，界面生日为null而非暴露内部占位112。
- 无恋爱/求婚/心愿完成入口。Social自动生成的泛用星级story token在候选层清除，不把一次普通聊天冒充未写的角色故事完成；有此类完成状态的存档拒绝。
- 村民day、社交day、Clock一致，encounter.last_talk_day与社交talk_day交叉验证；日终同事务推进。位置由时钟/规则计算，保存恢复不另存可分叉的位置权威。

`tests/session/test_game_village_session.gd`198项通过；包括自然走到第112天验证未知生日无倍率、已确认村长生日倍率、分人赠礼/聊天、金品质精确扣物、距离/夜间、走路中保存恢复、坏档和假故事完成拒绝。独立审查101项通过。对白、祖孙日程/喜好、农场内占位坐标仍是明确可替换工作内容，不代表完整村庄或正式剧情。

## v6 作物变异、肥料与准确商店报价

仅当前实际可种的萝卜/土豆接入变异，并登记独立物品`mutant_turnip`「变异萝卜」、`mutant_potato`「变异土豆」。不是把普通作物换成紫星就算变异。沿用真实FarmingDomain，不改写核心抽取算法；四阶段 `seed→seedling→half_mature→harvest` 保留用户最新要求。

来源为原始 `游戏档案.md` §3，92—102行：

|肥料ID|普通/银/金/紫概率|多收1个|变异|
|---|---|---|---|
|none|84.5%/12%/3%/0.5%|20%|1%|
|normal|53%/35%/10%/2%|20%|1%|
|advanced|24%/40%/30%/6%|20%|1%|
|harvest|84.5%/12%/3%/0.5%|60%|1%|
|strange|84.5%/12%/3%/0.5%|20%|10%|

这些是源数据，源文末仍明确尚未平衡。变异成功只收1个、默认紫星3，正常品质/额外产量与变异身份保持区分。`harvest.result.harvest`公开真实`{product,quantity,quality,mutated}`，进度记录使用真正变异ID、变异XP加成与较高日记权重，不接受客户端声称mutated。

`fertilize{plot_id,fertilizer_id="normal"}`：仅可施于已锄、未枯萎、没有其他肥料的地块，按宿主映射消费对应`fertilizer_*`物品1个，核心不额外扣体力；收获后肥料清空。缺物品/重复施肥/无效位置全部候选回滚，不留肥料状态；重试不多扣。`view().fertilizers[]`提供`id,item_id,name,quantity,obtainable,mutation_chance,bonus_chance`。

当前**只有普通肥料**按源杂货店全年30G出售。高级、丰收、奇异肥料的真实规则与物品已配置，但原配方所需纤维/煤/石头/铜矿/石英/蘑菇的完整取得链尚未开放，故明确`obtainable=false`；不编造商店出售或免费赠送，不声称已可自然制作这三种。测试可在独立fixture提供物品，不存在玩家作弊领取入口。源配方留待材料系统接入，不以临时假材料替代。

每个新游戏从随机save_id派生自己的Farm seed，并随Farm快照保存；不再让所有玩家固定seed71。实际抽取仍由持久化seed、Farm收获serial与地块确定。相同存档/相同动作序列结果一致；背包满导致的失败不推进serial，不改变作物/肥料，也不留下XP、图鉴、日记。腾出空间、买卖/查看/报价或重复同一回执不会重掷。真实改变收获顺序属于不同动作序列；这不是对修改本地存档的防作弊承诺。复现测试显式使用独立固定seed fixture，不把调试seed作为生产默认。

### 价格适配与报价

变异萝卜/土豆源最终售价105G/240G（正常35/80的3倍）。Commerce当前即时出售会先乘品质（紫×2）再半价，因此对这两件真实紫品质变异物设置base105/240，实际得到105/240，**不会再叠成6倍售价**。它们`shippable=false`，当前也没有运货入口；将来开放运货必须另做适配，不能直接拿当前base当最终运货价。

`quote_trade(action,args)->Dictionary` 是只读实际报价，action仅buy/sell，args仅item_id/quantity/quality。调用真实Commerce计划与一次不发布的主账候选检查，返回：

```
{ok,action,quantity,total_price,unit_price,cost,reward,can_commit,commit_error}
```

有效报价即使钱不足/满包也可`ok:true,can_commit:false`并显示真实金额；未知商品/数量类型错误/营业限制仍返回失败。报价不会扣钱、改库存、推进序列或登记Commerce操作；实际买卖再次按当时上下文校验，报价不是预授权。UI可提供1/5/全部选择，但不能自行重复一套售价公式。

存档头version/config_hash/checksum及活动ID补充显式类型检查，错误类型必须干净拒绝而不是触发GDScript错误。v6检查点的完整配置指纹变更，内部v1—v5旧测试档明确拒绝；没有声称已支持已发布版本迁移。后续版本迁移另行设计。

`tests/session/test_game_mutation.gd`99项通过，含源概率、普通肥料真实购买/一次扣物、两种真实源概率变异、1个紫品质独立身份、105/240实际售价、同档恢复一致、满包后修复与重试不重掷、变异图鉴/XP24；`tests/session/test_game_trade_quote.gd`74项通过，含只读真实报价、错误类型存档、连续位置/真实可互动范围和小数位置保存恢复。

当前加载还校验Farm季节、Capture季节/天气与Clock一致；checksum有效但农田偷偷改到冬季的春1档案也会整体拒绝，不会出现界面春季而播种按冬季判断。

嵌套Progression包装层config_hash/save_id与Village配置指纹也先验String类型，整型/数组/字典等损坏值直接拒绝；新增15项嵌套坏类型加载检查，避免GDScript比较异类值触发错误。


## v7 生存、受保护掉物与食物（2026-10-27）

依据原始 `游戏档案.md` §1第35—41行，复用真实 `WorldClock` 的时间、冰雹伤害、昏倒请求、恢复比例、进食和疲惫锁存，不增加原创剧情或伤害作弊指令。`Config.ID=cloud_farm_survival_v7`，envelope版本7；v1—v6内部测试档明确拒绝。尚未实现旧版本迁移，也没有把不完整旧档当新档读入。

### 真实日终事务

- 主动睡觉：不收费、不掉物，生命/体力回满；26:00超时或生命归零：收取 `min(100,当时金币)`，生命/体力各恢复上限一半。
- 采用Clock请求的1—3格掉物数量及确定种子。`game_survival.gd` 对**当前背包槽索引**进行稳定哈希排序（档案ID、旧日、请求种子、格子索引、物品ID和品质），选不同的合资格格子，各扣1个。格子不足就扣实际可选数；空包、无钱或全保护物品不会阻止次日结算。重试、读档和其他全局RNG不会改变选择。
- `tool`/`animal_tool`/`souvenir`/`recipe`/`cookware`/虫卵类型`egg`或`insect_egg`、ID `ring`/`bracelet`、`important`/`quest_item`标记均保护，Inventory自身的tool标记也保护。**鸡蛋不是虫卵**，仍是普通可丢失产物。当前真实工具及动物工具已映射，其余尚未开放的物品不虚构发放；保护策略用纯候选测试覆盖全部类型、ID和标记。
- 只检查背包slots，不读取/扣除虫子或任何箱子库存。当前主体还没有箱子操作；不得把它描述成已完成箱子系统。
- 相同ID、相同品质可以占不同格子，必须各扣1个，不能合并为“第一堆扣2个”。因此私有 `SessionLedger.commit_day_end` 在**全新候选engine**上按原索引先做精确扣除，再提交费用/恢复/各领域快照。完整掉物记录包含于 `last_day_end`，由同一序列payload指纹绑定。该接口不是玩家命令，不接收UI传来的掉物选择。任何索引、费用、容量或后续存档失败，都不交换原ledger。
- 农田/果树/牲畜/饲料槽/日记/社交/商店等仍同笔日结；成功写入自动档后才发布内存，并把**存档位置与实际player_position**都设为家门外安全点 `[295,330]`。坐标是当前地图的工作位置，不是来源地图的最终布局。
- 失败的自动日终保留原ledger、位置和累计时间。此时不能出售、进食或通过普通睡眠绕过处罚；`day_end_pending`阻止新经济操作。`advance_time(0)`或修复保存路径后再睡，都沿用原timeout/faint请求。可把待结算时间保存并重开，掉物和处罚一致。外部重复请求仍须原save_id/seq，近期回执返回原结果，不重复扣费/掉物/日记。

### UI投影

`view()`新增 `max_hp`、`max_stamina`、`exhausted`、`movement_multiplier`；体力真正扣至0后 `movement_multiplier=0.3`，**当天吃东西回体力也不解除**，正常或强制次日起床才清除。所有这些字段取真实Clock，不由UI猜测。

`view.last_day_end` 初始为空；以后只保留最近一次已成功结算的可读记录，同睡眠回执的 `result.last_day_end`：

```text
{id, day:旧日, next_day:新日, reason:"sleep"|"timeout"|"faint",
 medical_fee, money_before, requested_loss_count,
 losses:[{slot_index:旧包索引, id, name, quality, quantity:1}],
 recovery_fraction, hp:当时恢复值, stamina:当时恢复值,
 home_position:[295,330]}
```

这里hp/stamina是起床当时的结算值，不是后来进食/使用工具后的当前值。读取时校验字段类型、日历、原因/费率/恢复比例、合法品质、格子不重复、保护规则和真实物品名；异常报告不会部分载入。

### 进食与明确的临时设置

`command("eat", {item_id:"meal",quality:0..3})`，quality默认0；只接受意图及完整可选外部重试身份，不能注入恢复值、数量或buff。每次真实扣对应品质食物1份；不会拿普通品质代替紫色，也不会对品质另编恢复倍率。

当前`meal`仍是**临时蔬菜料理**：25体力，按来源基础规则默认恢复12.5生命；数值明确标注provisional，不把它冒称已完成来源的“萝卜汤”（后者另有工具消耗buff，本次未接）。`Config.foods`支持显式health覆盖；实际恢复调用Clock.eat，并受上限截断。只缺生命也可以吃；生命和体力都不能受益则返回`no_benefit`、物品不消耗。扣物失败也撤销候选恢复；没有食物就不能凭UI参数回血。

`view.foods[] = {id,name,stamina,health,provisional}`；成功回执含 `item_id,quality,stamina_gain,health_gain,exhausted`。基础料理制作仍2萝卜→1蔬菜料理，无凭空获得路径。

附带只读虫子UI字段：`insects[].fed_today`由真实虫子域day判断，`capture_sources_remaining`统计当前有效的每日网捕点剩余次数，非虫盒容量。未实现的虫盒上限不虚构；当日点位用尽与存储已满不是一回事。

### 验证与后续范围

`tests/session/test_game_survival.gd`覆盖全保护类别/标记/ID、同ID同品质多堆精确掉物、品质不同的槽、空包/全保护/少格、0/99/100/500G、原地失败回滚、保存恢复相同掉物、主动睡眠不能绕过待结算timeout、真实冰雹昏倒、只补生命进食、无收益/缺物/错品质、疲惫跨进食与存档锁存、日终home双状态、损坏报告和旧版本拒绝。全部测试存档采用Crypto随机目录，避免多个工具PID相同造成互相覆盖。

最终同一runtime源码验证：生存专属280项，原有七套应用回归1197项，共**1477检查、0失败**，Godot4.6.3无SCRIPT ERROR。另增满48格全保护工具和1/2/3格选择覆盖；所有核心文件未因本次生存整合修改。独立生存审计另91项通过（相同runtime/config/ledger/survival哈希），额外验证中间堆消失不偏移后续索引、旧日睡眠回执不能消除后来待结算处罚、真实种植→料理→进食及活跃钓鱼期间坏档保持对象。UI验收由其工作流继续，不能把应用层检查数冒称整项目全量结果。

本次**不更改**48格临时背包、商店即时售价double-base适配、作物品种数或料理buff。来源背包30格和商店“收购为出货价一半”的完整对齐，由下一次单独经济/库存与兼容性迭代处理；不能把当前价格映射当作已完成所有售卖渠道的最终来源规则。

## v7 性能等价优化检查点（不改变玩法/存档版本）

手工移植经过独立副本验证的性能变体2，仅修改 `core/progression_checkpoint.gd` 与 `runtime/game_session.gd`，未替换旧版Session整文件；v7生存、日历、待结算时间、槽索引损失、原子保存和畸形存档拒绝全部保留。Config、schema、价格、物品、喂虫和存档格式不变。

- 已验证的进度投影采用**单条**精确快照内容 + 配置hash + save_id缓存，返回深复制；非JSON安全值不能别名命中。外部load始终绕过投影缓存并完整验证，即使输入字节与缓存相同。
- load在后续只读校验期间复用本次已验证的完整domains候选，取消第二次同输入重建；依然最后才发布ledger、角色位置和活跃活动对象。
- 日记逐条/逐页全部验证，但每页close_diary只接收该天已验证的条目，不反复复制整本历史。
- ProgressionCheckpoint只为内部plan/adopt、prepare/commit候选启用单条精确字节memo，命中前仍校验结构、配置、身份、计数、大小。默认rebuild及任何load始终完整重建；memo不序列化、不新增重放权限。

最终同一源码的14套聚焦测试 **8865项、0失败**，含原v7应用1477项、进度域/检查点/事务协调器/bridge/Variant边界及新 `tests/session/test_game_perf_cache.gd` 57项。新测试覆盖外部相同字节加载仍忽略被测试故意污染的memo、坏生存报告保留活跃钓鱼、配置/身份/非JSON值、深复制和缓存容量。不是全项目GUI/FPS验收。

额外以同一份v7输入档对照优化前副本与当前主体，302项动作结果、ledger/view哈希、保存字节完全相同，涵盖32日日结、果树/动物/收获/捕虫/进度、回执、分数时间保存、错误报告、26点保存失败/普通睡觉绕过拒绝/恢复。该输入采用**显式合成资金和食物**来覆盖动作，不冒称自然长期经济旅程。轨迹SHA-256：`4be929d8969fd3a3036b8b4891e4560055609e3e60761c7461d8cdfa53d2e65e`；脚本 `/tmp/gg_v7_perf_equivalence.gd`，副本 `/tmp/gg-v7-perf-before-y64jynve`。

该封存检查点源码：Session `54770390409b900c7897211fca819d7864e5618f51fe9818159525aa582714a0`；Checkpoint `0cdf70170d397fb8a795bacc09ef39760abafc3b331c821998cf94fc65dfd7c6`。具体副本测量和仍存在的卡顿见 `PERFORMANCE_AUDIT.md`；不能把v6样本的微基准数值冒称当前GUI已达到60FPS。


## v8 来源经济、34作物、出货和旧档迁移（2026-10-27）

`Config.ID=cloud_farm_economy_v8`，envelope版本8，内部账本仍epoch1/window64。`game_economy.gd`只缓存从既有来源目录验证得到的可信配置，返回防御性副本；不会把存档或玩家参数当配置。110个实际背包ID、34作物、11明确命名变异、55条独立来源商品行。23种未列名称的变异不补造。34种总成熟/再生天数采用原表，四阶段遵循用户新决定；阶段细分、基础产量仍标暂定。

### 真实价格与功能入口

来源表价是出货全价，店内逐件折半取整。普通品质先乘1/1.25/1.5/2再取整；命名变异采用**经批准但原文仍有歧义的政策**：表价为最终出货价，不二次乘紫星。因此变异萝卜105出货/52店售、变异土豆240/120；鲤鱼40/20，鱼饵购买5G。旧钱包/收益不追溯重算。

8个未列可信售价的物品保持不可出售/不可出货，而非0G：hay、hoe、net、watering_can、rod、water、leaf_feed、meal。干草确有来源买价50G，所以独立购买事务可以购买，而不向Commerce伪造base_price。旧临时leaf_feed库存可喂，3G货架取消；虫果冻正常虫具店60G/全年/10–18，来源出货20G；50G早市行保留但整店章节门槛未解锁。料理与食物培养效果仍明确暂定。

`Config.interaction_sites()`是UI与主机唯一坐标源：杂货店[1040,200]、牧场[1060,795]、鱼具摊[1440,350]、工坊[1350,795]、虫具店[80,795]、出货箱[470,260]，reach104。这些是经批准的工作农场功能像素牌，不是最终地图，不新增社交NPC。杂货店9–17、牧场9–16、鱼具摊6–18、工坊8–17、虫具店10–18；类别/具体物品/季节/营业时段/距离均由主机检查。报价不锁定未来价格或营业权。

冬季种子winter_seeds、周六早市、温室、乡情篇折扣仍无合法闭环，保持锁定。春13、夏20、秋16、冬25为无条件节日闭店；夏8萤火虫祭未凭空解锁。星期采用明确宿主约定Monday0，`Config.WEEKDAY_NAMES`周一至周日；不把起始星期声称为原文确认值。

### 现行只读界面合同

- `quote_trade("buy"|"sell"|"ship"|"animal_buy",同command参数)`：真实unit_price/total_price/cost/reward/quantity，及can_commit/commit_error。缺钱/满包可返回价格但can_commit=false；门槛/不接受/未定价直接失败。不占序列、不改库存/历史。
- `view.calendar`是Clock.calendar，`forecast`是Clock.forecast字符串，`weekday_name`为宿主标签。
- `inventory[].content_id`对正式身份是既有规范美术ID；临时身份null，不用猜中文名绑定。
- `crop_choices[]`：crop_id/name/seed_item/content_id/seed_content_id、owned_by_quality[4]、quantity、usable_quantity、in_season/available、seasons、maturity_days/regrowth_days、stage_intervals_provisional/yield_provisional、mutation_status。当前播种按实际普通种子扣1；不能把稀有种子数量冒充可用普通种子。
- `merchants[]`：id/name/position/open_minute/close_minute/open/nearby/available/locked_reason/next_open_condition/accepts_categories/accepts_items/offers。锁定早市position=null，无虚构入口。offers含offer_id/item_id/name/content_id/price/seasons/required_unlocks/locked_reason/can_buy/quote_required。can_buy仅门槛/接近/钱包提示，实际容量必须用quote.can_commit；UI不能复制公式。
- `insect_foods[]`按实际物品+品质聚合库存，item_id/name/content_id/quality/quantity/affection/training/provisional_effects。虫果冻和作物喂养来源成立，+2亲密/+1攻击及不缩放品质是明确暂定配置，不冒充原数值。每天一次由InsectDomain记录，换食物不能绕过；缺物则整笔回滚。
- `shipping`：pending/shipped_total、lines[{item_id,name,content_id,quality,quantity,unit_price,value}]、legacy_pending/position/available/withdrawal_allowed=false/settlement="next_day"/fee_order。明细是已扣实物的记录，不是另一份背包。

### 出货与强制日终同一事务

`ship`同时提交指定品质实际扣物、Commerce.pending、shipping_manifest、外层回执。`shipping_manifest={day,lines,legacy_pending}`；同物品同品质合并，单价与来源配置一致，明细和legacy_pending之和必须精确等于pending。不同品质不能合并，损坏/重复行拒绝加载。

唯一付款入口是Commerce.next_day，和动物/果树/农田/进度日记/恢复/医药费/受保护掉物/home/自动档共同提交。正常睡眠满恢复无费，timeout/faint按**结算前钱包**扣至多100G，出货随后入账。`last_day_end.shipping_income`记录本次实际入账；manifest清空，shipped_total累积。保存失败保留旧账本、pending、精确槽和待结算时间，重试不改掉物、不重复付钱。

每个成功命令（包括委托奖励、出售，不仅ship）必须满足`wallet+pending<=1e9`，为已承诺收入预留空间；报价也检查。不能把存款推到强制日终期间无法修复的溢出死锁。核心仍有累计出货/协议/文件容量上限，未声称无限世界。

### 固定旧档完整验证 → 显式映射 → 当前完整验证

`legacy_save_validator.gd`只允许项目内v6/v7固定profile文件，并校验固定字节SHA；绝不执行存档提供的脚本/路径/配置。检查旧配置指纹、账本、每个域、季节/日历、进度/日记、NPC遇见/社交、活动、回执窗口、v7生存报告。每次外部迁移都完整验证，暖memo不跳过。

`game_save_migration.gd`保留钱包/48格逐槽品质/真实实体ID/RNG/成长/社交/日记/技能/委托、save_id/epoch/seq/退休水位/旧回执；仅以白名单替换必要配置哈希、扩展物品定义、把旧合法空商店售出表映射到新店，并加manifest/migration字段。旧pending金额原样放legacy_pending，不推测来源物品、不重价。旧wallet+pending已超上限则明确migration_wallet_pending_overflow拒绝，不截钱/物。

`migration={from_version:6|7,day,source_config_hash}`。v6未记录旧日终，保留`last_day_end={reason:"unknown",origin_version:6,next_day,shipping_income:null}`；v7真实报告保留，shipping_income=null表示旧字段未记录。仅迁移当日允许这些缺失形状；第一次实际v8日结替换为完整真实报告。UI必须显示“历史明细未记录”，不能补显示0医药费或猜测睡眠。

外层近期回执在新动作schema校验前匹配：旧`buy{item_id,...}`精确请求返回旧结果，不重扣钱；同seq改offer_id等字段则sequence_conflict。新序列购买必须offer_id；退休回执仍request_retired。加载所有校验通过前不替换当前ledger/位置/活跃Fishing/Arena对象；输入文件绝不自动重写。load_game成功返回migrated_from0/6/7、source_file_unchanged=true；下一次明确保存才写v8。版本1—5及不匹配的其他旧指纹仍明确拒绝。

黄金档与来源说明见`tests/fixtures/README_LEGACY_SAVES.md`。主机新增测试：`test_game_economy.gd`695项、`test_game_save_migration.gd`156项、`test_legacy_save_validator.gd`193项、`test_game_v8_bad_types.gd`423项，均独立随机临时目录。经济测试包括所有34真实域种植/成熟/再生、实际新作物购种生长与图鉴、真门槛/距离/过时报价、未定价、满包、品质扣物、出货合并/回放/重载、强制失败恢复/预留上限及损坏manifest。完整v8应用回归与GUI证据按最终快照另行汇总，不拿准备层数量代替整合验收。


v8独立审计发现并已修复两个输入类型日志缺陷：日终reason在与字符串比较前要求String，offer_id在查找商品行前要求String。对应原复现探针已干净拒绝；新增423项类型矩阵覆盖当前/原v7报告、域标量、迁移标记、买卖/出货/喂食参数，失败保留活跃Fishing对象。独立固定快照审计252项通过，包含实际v6第142天/141页日记/6树8动物迁移、原2G鱼饵回执不按5G重复扣款、真实48槽旧包、冰雹昏倒与保存失败后恢复。持久化原v7旧价/退休窗口黄金档也已加入仓库；不是由迁移器自己生成的假旧档。

v8首轮类型守卫后的源码：Session `f9d9235700cc98b58c6d48464a98977ba43f0ed2f62bb0a4adbb84f27125a320`，Config `dbe3886b823ed92f47b4da1385780c4c595c7b5bda0f0452d0f0c940d9d3c979`，Migration `5fb978352af9d520fdc3562934d68c160c4d68513f265510e9ec318e08aa0e82`。冻结前16套主体/来源/注册表专属复验日志位于`/tmp/gg_v8_frozen_owner`，前后运行时哈希比较一并保留；总gate和实际GUI仍由父任务另行记录。


### v8 r1：动物购买同样遵守真实牧场门槛

冻结前独立审计指出旧animal_buy仍能从畜牧面板远程下单；原文§10牧场明确另卖§5动物，父任务批准修正，不新增“远程订购”政策。现在只有共享suhe_ranch入口104范围内、09:00≤时间<16:00、非节日才允许新购买。畜牧面板只照料/饲喂/收产品，购买入口由UI放到牧场像素牌。

`quote_trade("animal_buy",{"species":"chicken"|"cow"|"sheep"})`与真正command复用同一Livestock.plan，再用独立候选账本检查付款，返回species/shop/quantity1/unit_price/total_price/cost/reward/can_commit/commit_error。不复制价格公式，不提前生成真实动物；sheep_locked和species_or_capacity仍由实际域决定。费用不足、距离、小时、节日、未知物种、伪造参数均不改变钱/动物/RNG/回执。

回执检查仍在新门槛之前：原v7在家06:00合法购买的已提交回执，迁移后仍返回原结果，不因新规则报错，也不再扣钱或生出第二只。`legacy_v7_animal_receipt.json`由原冻结v7真实售出起始树苗并买鸡生成，非手造快照；原文件保持不写。新`test_game_animal_market.gd`68项覆盖该历史重放、source价格、真实出货筹款、09:00和16:00/104边界、过期点击、次日动物存在、节日、稀有锁与恶意类型。

r1稳定运行时Session SHA：`48ea190857df26dcafbeee6954ce112e7f5eded3901bcc5a172fcfd88ea425ff`。Config/Economy/Migration/Legacy指纹与首轮保持不变，内部schema不变；原v6/v7档和已生成v8档均按各自已验证历史保存，不追溯否定原交易。旧畜牧测试改为先关放牧再在白天买动物，才能真正检验“只吃干草”的分支；没有改变Livestock既有日间采食规则。

extends RefCounted
## Application boundary: every resource/domain mutation is a candidate ledger swap.
const CarryLamps = preload("res://core/carry_lamps.gd")
const BoatTraderDomain = preload("res://core/boat_trader_domain.gd")
const BoatTraderConfig = preload("boat_trader_config.gd")
const Economy = preload("game_economy.gd")
const SaveGuard=preload("save_guard.gd")
const Acquisition=preload("game_acquisition.gd")
const FarmFishing=preload("game_fishing.gd")
const ItemNames=preload("item_names.gd")
const FurnitureSwitch=preload("furniture_switch.gd")
const OldMine=preload("old_mine.gd")
const InsectLife = preload("game_insect_life.gd")
const InsectBoxes = preload("insect_boxes.gd")  # 虫箱和捕虫笼（2026-11-12）
const Museum = preload("museum.gd")  # 流萤村博物馆（2026-11-13，docs/gameplay/博物馆.md）
const BattlePassive = preload("battle_passive_adapter.gd")
const BattleFamilies = preload("battle_families.gd")
const InsectNames = preload("insect_names.gd") ## 给虫取的名字：规则和存法
const WorldObjects = preload("world_objects.gd")
const Migration = preload("game_save_migration.gd")
const Survival = preload("game_survival.gd")
const Village = preload("villagers.gd")
const Traffic = preload("villager_traffic.gd")
const HeartEvents = preload("heart_events.gd")
const FestivalGames = preload("festival_games.gd")
const FestivalYears = preload("festival_years.gd")
const FestivalDecor = preload("festival_decor.gd")
const Letters = preload("game_letters.gd")
const VillagerHints = preload("villager_hints.gd")  ## 村民当面提示（2026-11-13）
const NpcMail = preload("npc_mail.gd")
const MainStory = preload("main_story.gd")
const Grandparents = preload("grandparents.gd")
const Achievements = preload("game_achievements.gd")
const Progression = preload("game_progression.gd")
const SessionLedger = preload("session_ledger.gd")
const Layout = preload("../core/inventory_layout.gd")
const Config = preload("game_config.gd")
const ClearMap = preload("clear_farm_map.gd")
const World = preload("clear_world.gd")
const WildDebris = preload("wild_debris.gd")  ## 每天补杂物（2026-11-13）
const TileMaps = preload("tile_maps.gd")
const HomeLayout = preload("home_layout.gd")
const Seats = preload("seats.gd")
const BedroomDoors = preload("bedroom_doors.gd")  ## 村民卧室的门（2026-11-16）
const BoxLayout = preload("insect_box_layout.gd")
const Ledger = preload("../core/inventory_ledger.gd")
const Farm = preload("../core/farming_domain.gd")
const Orchard = preload("../core/orchard_domain.gd")
const Livestock = preload("../core/livestock_domain.gd")
const Clock = preload("../core/world_clock.gd")
const WeatherCalendar = preload("weather_calendar.gd")
const Capture = preload("../core/capture_sources.gd")
const Insects = preload("../core/insect_domain.gd")
const Production = preload("../core/production_domain.gd")
const Catalog = preload("item_catalog.gd")
const Social = preload("../core/social_progression.gd")
const Commerce = preload("../core/commerce_domain.gd")
const Fishing = preload("../core/fishing_session.gd")
const Arena = preload("../core/battle_arena.gd")
const Tactics = preload("../core/battle_tactics.gd")
const Loc = preload("localization.gd")
const Insight = preload("../core/battle_insight.gd")
const BattleMatch = preload("../core/battle_match.gd")
const Dojo = preload("dojo_config.gd")
const RivalTiers = preload("rival_tiers.gd")
const Bracket = preload("../core/bug_bracket.gd")
const NS = "game"
# v15 clear-farm saves written before obstacle clearing (old item table and obstacle-blocked
# grid). They load through _upgrade_clear_save; nothing else may claim this fingerprint.
const LEGACY_CLEAR_V15_FINGERPRINT = "72ce5a64362106643ce031bc75d36a93f7a84ae0de025b4cb9858eb79ad52054"
# Every earlier clear-farm v15 configuration that saves were written with. Content
# additions append the previous fingerprint here; _upgrade_clear_save refreshes the
# configuration hashes while keeping all recorded progress.
## 只给测试用：跳过“玩法随惊蛰宫修复开放”的条件（不进存档）。
static var unlock_all := false
# 2026-11-18：工具显示名统一为铂，接纳改名前配置；存档格式、物品编号与数值不变。
# 11-21 两户改平面只换地图指纹。这个相邻版本的读档保留原账本及其他住户的位置。
const BEFORE_INTERIOR_SAMPLE = "eb5b446f5d84b8dfe3cf664ff85cfb811f56c57e094c7524d676999dcddf59aa"
const INTERIOR_SAMPLE_HASH = "246d85b7cbebd985b97efe6b15f6d3913c6a59eb4b76447bf0e3ea2b5ab1a182"
const INTERIOR_BATCH_ONE_HASH = "2198327b15a3c1b5c75f07c581da50c979d4022bfee35700c79795ddb6cf7375"
const INTERIOR_BATCH_TWO_HASH = "220f6f0189e5de9b0f81ab44ca8131c21b83376ee7e1a4487cbb50a2afefaff0"
const INTERIOR_BATCH_THREE_HASH = "24c18b53582dc706b808ffc17538b9d0bf1f3a165db8a7a7caddf40271d714ef"
const INTERIOR_BATCH_FOUR_HASH = "47c27d339ec18e0de0edcedd76456a21ab1f564777fd49334d5ce6b68455073d"
const PRIOR_CLEAR_FINGERPRINTS = ["21bbc89acd293ea5eb3913f78e1e74c52054ab20b4bfe92c8c93c11f40847e0e","29148de52c999ecbbf63cffd292f6c8502a2dd17e8fe33485f3da616c6eab716","4205cde6710f8e6c95734ef4eca5447446d1c24fea5a2f71bb18b0539f33aeab","f3d84d870f2e6332247d02e6a0b8cd9d1fef6e344a3a578e412b61dd72ff9057","91db1629b352dd3648a22df9ec7fdf08d37e83f667796ea12cddf366c623a585","d9c4e220b1d028bb58f35c794c3cf5416bb6a9b33031ad8a7a502c979f773015","a086b9beb2b6d6775e28dc3ffdaa1a910b02223ec89da49b49f9a9bbd2e659c7","c9b7da5cfbd08bd34bb2b9520a350f5f730e46bec14604673e7b64a5755a9093",INTERIOR_BATCH_THREE_HASH,INTERIOR_BATCH_TWO_HASH,INTERIOR_BATCH_ONE_HASH,INTERIOR_SAMPLE_HASH,BEFORE_INTERIOR_SAMPLE,"0348368d56afffd25530bfcb5b3c689d1d1953726017e7fc4cd99c24f758b9b4","e00895f848b1cba2a089ba68a46cd53e5053e95474bf7870b8db617faee07b60","563465c58a5fb84dc108c69ec0191e237753648b596d0f4973e7f04fa10d0ff3","8afbbc658b06848fccd3405015cd4b548acb714bb7b9d077e0d5ad578b25910c","f133b1b36a208a13f15afa3356bee5ee375f5313b4811514325d6a5b710ee506","17cab2f31d26d0389ab6039f4401f7d02d8d69ae4d8c2a8190610768d19f04c1","ade2e713b80032366cf04118cd58c0ac88b065acd66a777ea417acbf9b547632","d816e0b2e40e580db1505bf211b46cf372cc2d6531c8c90f8523e7ddaf0ac001","a59176f458fd2063f6bf0afa72019e4adc661c5b3a813d26a35c8ff0084c3804","deb907c3952b1c9e41801181d5583037293f89b2f9698749cf7966c6dfe5fb38","cba292529e175cbe1ca7e5dae5728f6bb4d7c0b2b8fc5436ed80c7801ee3cd1d","5b4b270dc5d9f584239b72b438cb12f267346332098b4b5cb201e6e990570ac9","a03d7436392a20ccba50ac976451bb61cb6c538bc4255cb61e5b9bb5dc31abb0","3242c14a3a9b1875fe47aa0ce2edddd2e4a6a8d12e33aa0c0839e47c2da1a191","5420513d4bbc14f159530b2fc8c30d2935332d77a6c7f0dd659122fbb34b7289","a51b4009a60f7c4e6dc870366bdb195be592bf801be2cc41a05db421c92270ef","187d6f9bb920bd6a7d577546f32613f500eaa70390d72d08bd7f17b9ab853a91","77f489fbf62a32265788be2d8e9b8ee75bacf5c44596d41a6c633c98d8d87e15","830277bbfbd292a27330c015c3cfe10ca6f8e125dbd2f5dfdcf688cb22f46a24","0c6b4b1d1d2bcfd16f55cb5320f1cfe0c70673b5aa92dc0e9ee075b69d53fbb1","d0e2593a729260f5828d95683de368a5e73e07bd0b88c3ee8cbf32afdb7d495f","3d0838532e15ac352b50b0093ee2e152e93dad5773c651e7a534d6cbf9c78922","6c29a7ccc657c3a57a559e32fbb19a5700b28e77ab82a6648f6c2bd34ecd5b99","d2a353fa910785380e08f9f2f1600666fff9c09d0d68163bf2fc4e07f003a2dc","1ef2c8a2bc152d937d25072d3f44fdb70c8216087ccf340f91fc668476bc3c74","74e82f4dd2df57f82127ecd3bdeeaa7d3a14ba6ef8efeb37cce4e69b69416569","b1c338732cd58a405c3763cae4a469814648fb74497622cfe540e75623dbc739","6481a3b789c3fe9b4614148b7ec76a2def5d5946377f87e4ed0384de8bb49858","d0479e939f5db229841a80a348788a671bdd18531622e9091bb67b506214d77f","73c003aa1943015ff9f86f97a6ceb24c0f7fb4645e27a3d9b7d2132e45aad493","f30cac8ddc7390a28b8c7388e2997dd0943126f671f66b839eb96d5a5247f18b","c42032d1c43a962259544ba0701396e44a56820720344720be0ece99fdd1cfc4","b508b78f9852c3cce8b8288b1c993dbce96f871cd0af421f38f574108149c7ef","d70bfef9a8e795f398a849971004ae1449859fbcca065f7b89dd69cd61f06db2","b836305ee6e2f465384c170629b98545e3dac77bce296fbc2b5e15eba4054b58","5e01d9ff1777288ade545c9a8669c11b2512ded5f1f5c9a602355cca60103f5b","5056240cb8f12b931058ad3d548148dd79fdf8d2d35261fa58001af4588e67a3","9891f583d6453afa1de09433f175a01af6ec32bbf2b385cdfc5a091e653feb41","97715ad7278ee2c2ae1f8ed331fe02669a5f96d7a770f1bd31f1730f6d0afa61","73a58756bd4da698d54f5135ef53c3d1a53141e24d00179bb01397559d30cd3d","34772a029b490baee253096b17c60ba5079df9b39124049faec30ff581512daa","dc7173dc821d01caddac93b64df5f557f719210a4a824d4c3d9c1e4b3ebf7b1a","66dfab74675c23bfef7c278f26079ba8577cc4dcde0d34b1c9e8ad6d3d43ef7d","bacf64b2a296846bd677175ec3117662fae7488693b0602e0aef832eab9ad1ea","5453a1cc88906f55c8048200c219edaab83eb095aa93ab1f0b55303a32de9a9d","452b01420f739b11d2dce3c9b3be9d0058610f75ece68bc6a07b7d777c11910c","b9a0396b89c004547784b359586163e648b6dc4a71b83367d737db00feed0067","bee986850ba77c2e27d5f44797215e0b32cb4e6f9d70238438c23c43501ffbb1","0e24f70ae23cd8eea50a4165672563f6124d88c54c3ae5e8289b4513c1e524c2","05eabcf04529ed3bd8fcddd5206b1abb229013c190000266a1840c2aa8fdc9f2","dab563ded7b9c0c37560166457138bc23af5f3d4812feaa007e13be99adefe1c","b840f023f6beb75e0aa0b5ef975485b1c481303a86b40785e547aab25e5b4e66","eab74ed9a9f9bd90da548eb7f5f862b9182dc3463969a67c8db2ebf433d60b05","5ce4091f61c0ad76ffbfbde623bef2e3f14232da18091094e3783ce88a955a37","e8501afc0c66953e95df3aee90f0201f0db6d84d6f27fc68d0a35e625da3151b","9b8d70350b8987ad92d3275914d93274e30243e120b1449112afcdd98f48c2b1","2d4af28739cb46934ac037fe024458dd1d053b2d01dde79d3a40abba4b649a97","f419ace65671b29ec052bd81fe980e89d8160d148b9736e4db2f21a280f755ca",
	"1a3dd77927159c7741c367f7ff9ce249bf1b04026feeb68eed08adbf1eb74ec7",
	"3dbd79ddcac8dd4e40675800e774f0ced7d95b2ab4838473a82b0abb3d7de740",
	"d680ccde6f85b44e5da484443408bec122672444b512531cabeddbb308caf95a",
	# Before off-farm fishing spots joined the fishing configuration.
	"dc64ded4462706ba62be258aa7a81f113f64dcd6fc8a52969789bcb2333f7926",
	# Before map-specific insect pools (ecology v1).
	"be4ac3049e5b2bb4209f430b394c3c2596aa228a4cb1ae682b85e0fc6280467f",
	# Before the surface fish expansion and fishing context v3.
	"6fec07c2014d6b56db98d0e8837d66f049f0ef00740ca20b0c559ab894771d07",
	"6430ff2e73890a3da692a3c65746c2488c427ac373f30a6f09ad8b76f2bbc67d",
	"1712188253e0005aed8eca7597978b3d93aa366e792727966018bfa27fd821cd",
	# Before pet food and reusable pet toy were registered.
	"610b7c7263441f068656a19202908f26add234d08adc1496a08a19cd8ee1d37e",
	# Before wild forage items and forage points were registered.
	"7b2f1b8c5f2e61671d4a2e232c5e60e0b166191c7afecdba5d098c77f5f4544d",
	# Before the sprinkler items handed out by the naturalist notes.
	"4caa00f067e5a88fa64be7ba05fd62606ca70aab8e783064e762f0fe411b074a",
	# Before coal and chest joined the item table for the season orders.
	"d9ef387dbdde972cd16ef866edb6adb1122920cdfbd4d8f5fdd1d69b4b451892",
	# Before charcoal and thunder wood from lightning-burnt trees.
	"afa1cac66de8d357ab48db032a41351003fb64fd6ebfbbe8d61c371e084c81a7",
	# Before wind junk and pine cones blown in by strong wind.
	"31d5257036188662ee09c710bb326e08722c59c298829d127bb0deb2b7b614ed",
	# Before the processing devices and their products.
	"8b8cb8ff496a85e979f61941baa14433680ee7d4cf98ba9cc1605ad0a410575d",
	# Before the sprinkler recipes.
	"63d3eafa3a61821b3fe0ae295937ee6c9e11ea15fbc43dc7c2b9c34cbf0819c7",
	# Before the stat jellies and insect honey.
	"4f886174259ce62df5b29e19ddff57ce028f0ec788867e4640da48377bfb470f",
	# Before the chest recipe.
	"3de2d153dd134d640fe3ce6bdbfbb156e081702b801a20eeffddef1916652640",
	# Before the source talents replaced the placeholder talent ids.
	"9d579093dbccea306e32a106179c13ebf74240b69693892873839a305dbe1864",
	# Before every map but the farm and home was deleted, popularity and the bridge removed, and the village shops,
	# board, villagers, festival square and temple gate moved to the farm edge (2026-11-05).
	"6eb9de38af90a0aa6cd39720787a2cf6aeed6adbc530922ce819ccfc8dbcccae",
	# Before the village centre tile map joined the world and the shops, board, villagers and temple gate moved into it (2026-11-05).
	"04adf1b70d07be21df3e2c25aaf30b689a6352a5f9f9dc69cb8485af8094a832",
	# Before place names switched to the user's new names (Liuying village, Qingyuan shrine, Jingzhe palace, ...) (2026-11-05).
	"6312c295e39ac685225479967258d5b9c63c4658ef2dd84f92640b9db4aed217",
	# 2026-11-07 村民日程刚合并时的 v17（心愿还没有条件）：存档内容不用改，读进来就行。
	"f141bcd339655042c44a0e96148b761fb0ebab3ab5780487de1fb0877f266e1b",
	# 2026-11-07 心愿分成交物、商量、约定、在家之前（370 个都交木材、石头、纤维）：存档内容不用改，读进来就行。
	"84d44a1a4ed992fd254f7e630371cf7b1d86dde11736611e0ef9b590497a06b1",
	# 2026-11-07 新图的采集点加进采集配置之前：存档内容不用改，读进来就行。
	"c47b0da7b216e68961e331ad6ccdb983688ebac9b77285fc8cfaa51e77e02298", "3fe70c968c1339f5c0e1e67c5d1bca15b364463fc492b130d7a463866c559af6", "a329342964f46ef925214a2f6f94cecdd171db50636afccc7fb6981e8b952254",
	# 2026-11-09 村民生日、礼物喜好换成正式内容之前（好感存档第 3 版读进来补 gift_day）：存档内容不用改，读进来就行；
	# 同一版也是农场边上的灌木、石头补碰撞、浅水不能走之前（被挡住的格不能再耕，_upgrade_clear_save 去掉这些格上的耕地）。
	"f419ace65671b29ec052bd81fe980e89d8160d148b9736e4db2f21a280f755ca",
	# 2026-11-09 第一轮整合前：生日礼物分支与任务解锁分支各自的存档。
	"51215feed518342917a8dbaf70d7b7546870f9fa0bc46843ffe134aab9b4c02e",
	"1c0c6688a85f1e839dee5ff4e2e4ee533af8692224876fce78070867662b529f",
	# 未完成系统分支整合前的存档。
	"786795d9968aee03c9ccd87f2b85a0b112e7184d6af2bca1f8eacb54335b310b",
	# 2026-11-09 第二轮合并后、浅水和摆设碰撞合进来之前（主分支 b5cef3eb 的实际指纹）。
	"95fd1405772ec1ec38f1d560fd38fd6a27899d0a8ead9adcd21d616e2ac69d88",
	# 升级与修复建筑的室内（2026-11-09）之前：自己家一间屋往东加宽、温室 24 格露天、没有牧棚和三殿室内。
	"a2e3fcab18ef4d9b51bd18cafcc826f064a4d1307ce5c98000a80377fed52bab",
	# 2026-11-09 第二批合并后（主分支 d3092ab7、b02513dd 的实际指纹），新物品和斗虫锻炼器材进物品表之前。
	"d984321d016ab43e39c6f6629264db24bf8fc36c08dc344fde2d59a557e5397f",
	# 2026-11-10 主分支 ae312d04（新物品、虫表 98 种）的实际指纹；之后加了耐力果冻、灵巧果冻、虫肉、新家具装饰、斗虫锻炼器材和奖杯摆件（只加物品），虫子存档升到第 4 版（体长、血统、招表写明，读档时补上）。
	"1f171feb573155e29d2dd9cffabae0c2f9165489708856956d4dc412b6d6d36c",
	# 2026-11-10 主分支 3b5e04a6（第四批合并）的实际指纹；之后装饰小件进了村民喜好表、补了物品来源、加了陷阱杯。
	"fb3816cd1b8413165632736ae1e73777f8c47621ce66fd0b5571945e5935ac71",
	# 2026-11-10 主分支（第五批合并）的实际指纹；之后按主管定的内容总账 6 条：镰刀退出物品表、杂物卖 1G 能进堆肥箱、
	# 田所牧场卖特制营养饮料、旧矿石头带古物、宠物挖宝和钓鱼宝箱加旧玩具、钓鱼能钓上杂物、采集点顺手捡海藻和舞茸。
	"f9e4d8c2010b1a883ff4f4205a34a24d5c71cb389dcc0dac04c922d0d7deba1f",
	# 2026-11-10 主管分支第六批合并后（da3cd5f9）的指纹；之后 M1-06 把 55 个 1 心心愿要交的东西换了（好感配置里的心愿条件变了）。
	# 存档内容不用改，读进来就行。
	"4e398608dbd37cfb7e84f70bce60f1379910510c022f10de002242938d52757c",
	# 2026-11-12 主分支 a29de2d5（第三版虫子名单、天气随存档，存档 18 版）的指纹；之后农场摆上牧棚、池塘和野草地改成不规则轮廓，
	# 能耕的格变了。旧档里落在牧棚、池塘新占格上的耕地读档时去掉（_upgrade_clear_save 里已有），别的不用改。
	# 同一时期农牧（畜牧产出间隔和牧场心愿、变异作物和大号产物、加工成品按主料定价）改了配置和物品，
	# 旧档的种田、畜牧等快照在 _upgrade_clear_save 换成新配置的哈希，存档内容不用改。
	# 同一天文本检查第 2 条（主管定甲方案）又把 110 个“整理”“小小试验”心愿从交物改回商量类（好感配置里的心愿条件变了），存档内容不用改。
	"7a489a9a576e53c71f3ac01540b05281c5149237da457365533ee4fc917d8a2f",
	# 2026-11-12 主分支 b5436f7d（农场改版已合入）的指纹；之后农牧分支合入，旧档的种田、畜牧快照同样在 _upgrade_clear_save 换哈希。
	# 文本分支（110 个“整理”“小小试验”心愿从交物改回商量类）也在这之后合入，存档内容不用改。
	"66b39dd0eb0bbb4de28548956267f8bd382d480c6be87a479b84615999719cde",
	# 2026-11-12 主分支 85c55103（农牧、美术、玩家体验合入之后）的实际指纹；之后合进文本分支，110 个“整理”“小小试验”心愿
	# 从交物改回商量类（好感配置里的心愿条件变了）。存档内容不用改，读进来就行。
	"a1f9df7be71117a6f7cdb4d9498f8aa64cc062ece0d61ad8914744c973ad6cf6",
	# 2026-11-12 主分支 af7c7b0d 的实际指纹；之后合进数值调整（claude/balance-audit-74c589：工具升级回原件价、物品价格、机器配方、商店货品，
	# 见 reports/balance_audit_20261111/），种田等快照的配置哈希照旧在 _upgrade_clear_save 换新，存档内容不用改。
	"54788f59186447a0a92609c5f4fa895b3b8b5e21c751e88a911b9c5da44dac20",
	# 2026-11-12 主分支 6efe06ef 的实际指纹；之后普通镰刀 tool_05_1 加回物品表当开局工具（只加物品，开局与玩法解锁）。
	"1788a58a6236855b869ade307f68b77be7d352c84c7b151e5d4160ec5f19d1d0",
	# 2026-11-12 普通镰刀进物品表后的指纹（主线分支合进 main 后 main 的测试常量一直写的这一个）；之后 main 合进竿上装饵、镰刀一挥收割、送竿等，重算。
	"9c03fe7a79bedbaaca334444db647e5c41ede2cf65ff3dfc503695ba0266d9f8",
	# 2026-11-12 主线分支合 main 9211af0c6 后的指纹；之后祖父母线的 8 件遗物摆件进物品表（只加物品）。
	"8de1fd474a58525e7568bbd7a5947df3d56ccdaaddf9c7790f1079f2cdcb5e06",
	# 2026-11-13 主分支（含斗虫会话五种偏虫修复）的实际指纹；之后数值会话调了虫子属性总量（类别、虫种两层系数，reports/balance_audit_20261111/斗虫平衡复核.md），
	# 虫子生态配置哈希变了，存档内容不用改。
	"1a4a5a28a6b8df261e47964f8007cf1a5f9b0073e894a0e576e4158d17033ad9",
	# 2026-11-13 斗虫平衡复核（57e293fae）后 main 的指纹；之后地图会话把博物馆两层和斗虫塔十层进了区域表（World.AREAS）和互动点表、
	# 榊怜司送网时一并送小虫包（NPC_GIFTS 多了字段）——全是新增，存档内容不用改，旧档读到时只换指纹。
	"1f5d31dd0ae47ebbf8a80ea45144e5f95c0d0b40cf6adce9638456cc650560ee",
	# 2026-11-13 主分支（博物馆、斗虫塔进区域表之后）的实际指纹；之后体力上限改 300、吃东西回体力×3、体力上限奖励×3（用户 11-13 定）。时钟读档时旧档的体力上限自动补 200，存档内容不用改。
	"49644f599cbd63ec2735db43e312b61d2e102bc9bcfcfe792ea695bb8b0fcbab",
	# 2026-11-14 地上的东西总表之前（规则改从 config/world_objects.json 读、合并种类、加扇贝、删旧杂草那套）。
	"296e41e619c572cc3ae3801ba59422669ab4af54e40b76163dbeeb0421802d4c",
	# 2026-11-14 雷击木单独成一件之前（物品表加 lightning_wood，雷击焦木改掉它；thunder_wood 照旧是硬木，存档内容不用改）。
	"308e3a5d3ce568cb4306086b77d49d04e670b9ff2739ff1c9853c54b4c273ed5",
	# 2026-11-14 雷击木单独成一件后的指纹（测试里记的当前指纹）；之后 85ae118b4 给矿洞矿点和雷击焦木登记图名（总表改了，指纹变了但没进这张表）。存档内容不用改。
	"64be130d1fae05721f637de9e5a25da7cd30e47ff059c4590cb4281831b75496",
	# 2026-11-15 main fb3a5647e 的实际指纹；之后种树照星露谷（总表加果树、树芽、小树三行和野树生长规则）。旧档里的果树都在六个默认果树位、
	# 野树种子都种在野外树坑，照旧读得进，存档内容不用改。
	"baab0582099ab68a6695c80a5e2d5d4eb921e32ab000b80b167bb69ec9a62dd5",
	# 2026-11-15 种树照星露谷之后 main 的指纹；之后野树幼苗接入（总表浅滩一行加图名 shallow_pool），只是图名，存档内容不用改。
	"fa983acc5b11d82b3d0188d2d6c667cfc53a21e26fb7e5685c1af4f8c81fade6",
	# 2026-11-15 野树幼苗接入之后 main 的指纹；之后捕虫生态第 4 版（多 24 个捕虫点、网捉不另卡 6～24 点、孵化池去掉超自然虫），读进来走 InsectLife.upgrade_spots。
	"97f59f1a04d63c3e95270445e5c227519c9f2a2c76f39f3191eb16af8bb5e1b8",
	# 2026-11-15 规则表统一第一轮之后 main 的指纹；之后地上物件表 14 处中文物品名统一成编号、加采集点顺带物和图上大树另掉的（换出的编号一样，存档内容不用改）。
	"31b15ec561fca987a850461cfd95fdc2c36e0c07cd14a82e2c3ab431b1dd2e2c",
	# 2026-11-15 系统检查修复前（工具升级材料改回矿石、繁殖经验 20、小石头掉 1～3、渔具摊和餐馆日程）。
	"ffe8976ba81479feaa2d6933ea91a2bd6cb423f255c3f2bb2082767c83f69ceb",
	# 2026-11-16 汤屋加男、女更衣室两张图（地图清单变了）；旧档没有这两张图的内容，不用迁移
	"210f0f55f0fd812d14d21b90f83fdf014389efffbc1181273d3b6ced9f8cb9ad",
	# 2026-11-16 家具开关：物品表加火把、篝火之前；同一个指纹也是博物馆水族馆 museum_aquarium 进区域表之前（都不用迁移）。
	"cea2ad793f93a7e2259b28e232820425a90d737f3ddc487aaaec8340c4a42287",
	# 2026-11-16 main 加了火把、篝火之后、水族馆进区域表之前（只加一个区域，存档内容不用改）。
	"e71ba91d749ff4e63fc4c91f6e91559eeb4929716ff48137ea3a71e4d2da1eb0",
	# 2026-11-16 水族馆进区域表、还没合火把篝火的分支指纹（只在水族馆分支上出现过）。
	"d75cc48f4277383d1e05d1244efa023a13034ff485686f02649a4c8915415c1b",
	# 2026-11-16 工具七级改五级之前（物品表银、钨级工具、地上东西的敲几下表）；_upgrade_clear_save 按 tool_tiers 记号把旧等级归并。
	"1645544a58dbd5544bd7d7109fd0a42d74bb1f971850c71d5a385ee87d7173b6",
	# 2026-11-17 大障碍角落第一版（b5d8ec4c9）；7af29b7fd 把五处角落重摆到天然凹处（布局变了），开过的宝箱按编号记，不用迁移。
	"a54844bb97583f50b4264c7e94a98c7bf1d2093d0a26740129b5fb89da74d0d7",
	# 2026-11-17 室内重设计之前（滨野家去掉二楼，地图清单变了）；旧档人在重做的三户屋里的，_upgrade_clear_save 放到这户进门处。
	"c6b4e9cdae230b3a05a69263435671b556eb2191915fdcda05ddb358fe654ee6",
	# 2026-11-21 旧告示板编号随第四批室内版存档迁移。
	INTERIOR_BATCH_FOUR_HASH,
	# 2026-11-18 牧草加入地上物规则表之前。
	"80e93bc2b5e78d80d140fd6bbd84b7ca8808caa9f87d4a54dda650fcc187d27e",
	# 2026-11-22 商店街从零重做之前（地图指纹、商店街采集点和捕虫点位置变了；人在商店街挡路格上的读档挪到最近能走处）。
	"e58565dd5116f5d01614ada67446437cf3e28519e69d09e62897cbad731260cb",
	"91d5add4bf6af36cacf42e3e700d24a1b2f3f4b3b7def74cbd930db65943de12"]
# 2026-11-11 时钟配置进了存档指纹、天气改成随存档（过去每一天的天气都变了，旧档里按天气记的捉虫来历、捕虫点、积水对不上）；
# 用户定旧档作废，改动前的指纹 f27787a6… 不进上面的升级表，读到时存档页显示“版本不符”。
var ledger
var _save_id="uninitialized"
# Current clear-farm area (World.AREAS); positions are local to it.
var _area="farm"
# Clear-farm areas the player has entered (档案 风物志「足迹篇」); saved as a sorted list.
var _visited={"farm":true}
var fishing_session
var battle_arena
## 对战流程（用户 2026-11-09 确认）：一场比赛的派虫轮次（只在内存里，比赛进行中不能存档）和这场的来历（模式、对手、押注、等级）。
var battle_match = null
var match_info: Dictionary = {}
## 虫箱容量（默认照配置；测试里调小，免得真捉 60 多只）。
var insect_box_cap: int = Config.INSECT_BOX_CAP
var autosave_path = "user://cloud_farm_slot.json"
var player_position = Vector2(295,330)
var _elapsed = 0.0
var _view_cache = {}
var _view_ledger_id = 0
var _time_ledger_id = 0
var _time_cache = {}
var _live_village_ledger_id = 0
var _live_village_cache = {}
var _live_social_ledger = null
var _live_social_context = {}
var _progression_inspection_cache = {}
var _fishing_private_cache = {}
var _fish_capacity_rejected = ""
var _map_id = "functional_farm"
var _map_fingerprint = ""
## 存档保护（M0-02）：最近一次写盘成功的结果（存到哪、日结备份留在哪、备份失败的原因），给界面提示用。
var last_save = {}
## 只给测试用的故障注入：write（写到一半失败）、verify（读回核对失败）、replace（替换失败）、backup（日结备份失败）、migration_backup（迁移前备份失败）。
var _save_fault = ""

func configure_map(map_id: String) -> Dictionary:
	if ledger != null: return _fail("map_already_started")
	if not map_id in ["functional_farm", ClearMap.ID]: return _fail("unknown_map")
	_map_id = map_id
	_map_fingerprint = ""
	if _map_id == ClearMap.ID:
		# 系统-23（2026-11-15）：没设存档路径的会话（测试、工具）睡觉时写到 user://session_scratch/，不再改写玩家存档目录里的 autosave.json；
		# 游戏界面开局、读档都会另设路径（farm.gd 的 _new_save_path、load_game）。
		autosave_path = "user://session_scratch/autosave.json"
		player_position = ClearMap.SPAWN
	else:
		autosave_path = "user://cloud_farm_slot.json"
		player_position = Vector2(Config.HOME_POSITION[0],Config.HOME_POSITION[1])
	return {"ok":true}

func _is_clear_farm() -> bool: return _map_id == ClearMap.ID
func current_area() -> String: return _area if _is_clear_farm() else ""
## Walk through an edge exit of the current area. Like movement, it is not a ledger
## command; the area is written with the position when saving or ending the day.
## 进屋（用户 2026-11-02）：在家门口进到“自己家”。
func enter_home() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return _fail("no_game")
	if fishing_session!=null or battle_arena!=null: return _fail("session_active")
	if _area!=World.FARM or not ClearMap.near_home(player_position,_cleared(_state_ro())): return _fail("home_out_of_reach")
	_area="home"; player_position=HomeLayout.arrive(World.home_level)
	return {"ok":true,"area":_area,"position":player_position}
func travel(exit_id: String) -> Dictionary:
	if ledger==null or not _is_clear_farm(): return _fail("no_game")
	if fishing_session!=null or battle_arena!=null: return _fail("session_active")
	if not World.EXITS.has(exit_id) or World.EXITS[exit_id].area!=_area: return _fail("unknown_exit")
	if not World.exit_rect(exit_id).has_area(): return _fail("unknown_exit")
	if not World.exit_rect(exit_id).grow(12).has_point(player_position): return _fail("exit_out_of_reach")
	var exit=World.EXITS[exit_id]
	_area=exit.to; player_position=World.exit_arrive(exit_id); _visited[_area]=true
	return {"ok":true,"area":_area,"position":player_position}
## 牧棚室内（2026-11-09，用户确认格局）：在农场畜栏旁按 E 进去，扩建后进大的那张；出门回到畜栏旁（同 travel，不是账本命令）。
func enter_barn() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return _fail("no_game")
	if fishing_session!=null or battle_arena!=null: return _fail("session_active")
	if _area!=World.FARM or not ClearMap.near_pen(player_position): return _fail("pen_out_of_reach")
	if _barn_old({"barn_repair":_sfield("barn_repair",{})}): return _fail("barn_not_repaired")
	var room=barn_room()
	_area=room; player_position=TileMaps.facts(room).points["进门"]; _visited[_area]=true
	return {"ok":true,"area":_area,"position":player_position}
## 现在的牧棚是哪张室内：扩建（动物上限 12）后是 barn_big。
func barn_room() -> String:
	if ledger==null: return World.BARNS[0]
	var d=_domains_for_tick()
	return World.BARNS[1] if d.ok and int(d.livestock.capacity())>=12 else World.BARNS[0]
## 惊蛰宫三殿（2026-11-09）：修好那一处以后，站在它的修复木牌前进去；修好前是废墟进不去。
func enter_hall(region: String) -> Dictionary:
	if ledger==null or not _is_clear_farm(): return _fail("no_game")
	if fishing_session!=null or battle_arena!=null: return _fail("session_active")
	if not World.HALLS.has(region): return _fail("unknown_exit")
	if _area!=ClearMap.TEMPLE_SITE.area or MainStory.board_near(_area,player_position)!=region: return _fail("temple_out_of_reach")
	if not _progress_regions(_state_ro()).has(region): return _fail("hall_unrepaired")
	_area=str(World.HALLS[region]); player_position=TileMaps.facts(_area).points["进门"]; _visited[_area]=true
	return {"ok":true,"area":_area,"position":player_position}
## 修好才能进的室内（温室、惊蛰宫三殿），没修好返回错误编号，能进为 ""。
func _room_locked(area: String) -> String:
	if area=="greenhouse" and not _state_ro().has("greenhouse"): return "greenhouse_locked"
	# 云隐温泉汤屋（2026-11-12 用户定）：男汤、女汤按开局选的性别进，另一边进不去
	# 2026-11-16 加了更衣室（大堂先进更衣室再进浴场），在更衣室门口就拦
	if area in ["room_onsen_men","room_onsen_women","room_onsen_men_change","room_onsen_women_change"] and area.begins_with("room_onsen_men")!=(str(profile().get("gender","male"))=="male"): return "wrong_bath"
	for region in World.HALLS:
		if World.HALLS[region]==area and not _progress_regions(_state_ro()).has(region): return "hall_unrepaired"
	if tower_floor(area) >= 2: return _tower_floor_locked(tower_floor(area))
	return ""
## 图块版地图（runtime/tile_maps.gd）里走进门或出口换图：人要站在这个触发点上（放宽 12），去的图要登记过、到达点要有。
## 同 travel() 不是账本命令。去的可以是图块版地图，也可以是正式世界的区域（clear_world.gd 的 TILE_TARGETS，如商店街东口回农场）；走到的图记进风物志足迹。
## 天镜湖的旧船（2026-11-07，World.BOAT）：修没修好；坐船不进存档，只挪人（码头 ↔ 湖心岛）。
func boat_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var s=_snapshot()
	var c=World.boat_cost()
	return {"repaired":s.has("boat"),"day":int(s.get("boat",0)),"needs":c.items,"money":int(c.money)}
func boat_ride() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return _fail("no_game")
	if fishing_session!=null or battle_arena!=null: return _fail("session_active")
	if _timing_state().get("stamp_active",false): return _fail("stamp_no_fast_travel")
	if not _state_ro().has("boat"): return _fail("boat_broken")
	var end=World.boat_end(_area,player_position)
	if end=="": return _fail("boat_out_of_reach")
	var to="island" if end=="dock" else "dock"
	set_player_position(World.boat_at(to))
	return {"ok":true,"to":to,"area":_area,"position":[player_position.x,player_position.y]}
## 村民卧室的门（2026-11-16，runtime/bedroom_doors.gd、config/bedroom_doors.json）：主角从 from 走到 pos，pos 在一扇进不去的卧室门上时给那扇门，
## 能走为空。人已经在那间卧室里或门洞上（剧情、读档）往外走不拦。门洞在地图上照旧能走，只有这里拦（界面的走路判断也问这里）。
func bedroom_door_locked(area: String, pos: Vector2, from: Vector2 = Vector2.INF) -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var door=BedroomDoors.door_at(area,pos)
	if door.is_empty() or BedroomDoors.inside(door,from) or _bedroom_open(area,door): return {}
	return door
func _bedroom_open(area: String, door: Dictionary) -> bool:
	var d=_domains_for_tick()
	if not d.get("ok",false): return false  # 存档读不出好感时按锁着算（人在屋里往外走另有 inside 不拦）
	return BedroomDoors.player_allowed(area,door,func(id: String) -> Dictionary: return d.social.status(id))
func travel_tile(exit_name: String) -> Dictionary:
	if ledger==null or not _is_clear_farm(): return _fail("no_game")
	if fishing_session!=null or battle_arena!=null: return _fail("session_active")
	if not TileMaps.has(_area): return _fail("unknown_exit")
	var exit={}
	for e in TileMaps.facts(_area).exits:
		if e.name==exit_name: exit=e
	if exit.is_empty(): return _fail("unknown_exit")
	if not TileMaps.exit_rect(exit).grow(12).has_point(player_position): return _fail("exit_out_of_reach")
	var target=World.tile_target(exit)
	if target.is_empty(): return _fail("unknown_map")
	# 被挡住的图（2026-11-07）：关卡没清开走不进去（石门是出口；倒木、落石、断桥是挡路格，没清开本来走不到出口）。
	var gate=World.gate_for(str(target.area))
	if gate!="" and not gate in _current_gates(): return {"ok":false,"error":"gate_locked","gate":gate}
	var locked=_room_locked(str(target.area))
	if locked!="": return _fail(locked)
	# 走梯子上去整张图就是卧室的（护林员家阁楼，2026-11-16）：同卧室门，好感不够上不去
	var loft=BedroomDoors.stair_room(str(target.area))
	if not loft.is_empty() and not _bedroom_open(str(target.area),loft): return {"ok":false,"error":"bedroom_locked","door":loft}
	# 博物馆（2026-11-13）：开馆时间外从外面进不去（佐伯史郎的日程由村民会话排，时间对齐）。
	if str(target.area) in Museum.AREAS and not _area in Museum.AREAS:
		var mv=_light_clock(); var mday=int(mv.get("day",1))
		var mfest=Village.festival_on(str(mv.get("season","spring")),(mday-1)%28+1)!=""
		if not Museum.open_at(int(mv.get("minute",360)),(mday-1)%7,mfest): return {"ok":false,"error":"museum_closed_hours","hours":Museum.HOURS_TEXT}
	# 村民的屋子（2026-11-07，照星露谷）：各家开门时间不同，锁着进不去；人在屋里锁门时不赶出来。
	if exit.kind=="门" and not Village.room(str(target.area)).is_empty():
		var v=_light_clock(); var day=int(v.get("day",1))
		var festival=Village.festival_on(str(v.get("season","spring")),(day-1)%28+1)!=""
		if not Village.door_open(str(target.area),int(v.get("minute",360)),(day-1)%7,festival) and _story_due_in(str(target.area))=="":
			return {"ok":false,"error":"door_locked","hours":Village.hours_text(str(target.area))}
	_area=target.area; player_position=target.position; _visited[_area]=true
	return {"ok":true,"area":_area,"position":player_position}
## 图块版地图的玩家改动，读档后放回地图用（map_root.gd 的 apply_changes）。存的指纹和登记的不一样（地图改过存档相关的格）就不给。
func tile_map_changes(map_id: String) -> Dictionary:
	if ledger==null: return _fail("no_game")
	var record=_sfield("tile_maps",{}).get(map_id)
	if record==null: return {"ok":true,"changes":{}}
	if not TileMaps.has(map_id) or record.fingerprint!=TileMaps.MAPS[map_id].fingerprint: return _fail("tile_map_changed")
	return {"ok":true,"changes":record.duplicate(true)}
func _is_paved(s: Dictionary, map_id: String, tile: Vector2i) -> bool:
	var rec = s.get("tile_maps", {}).get(map_id)
	if not rec is Dictionary: return false
	for e in rec.get("floors", []):
		if e is Array and e.size() >= 2 and int(e[0]) == tile.x and int(e[1]) == tile.y: return true
	return false
## 地砖入口和预览共用农场格规则；公共地图维持禁止铺设。
func _pave_tile_fits(f: Dictionary, tile: Vector2i) -> bool:
	var size: Vector2i = f.get("size", Vector2i.ZERO)
	return Rect2i(Vector2i.ZERO, size).has_point(tile) and not ClearMap.greenhouse_tile(tile)

func _pave_cell_error(s: Dictionary, f: Dictionary, tile: Vector2i, cleared: Dictionary, day: int) -> String:
	if _is_paved(s, _area, tile): return "already_paved"
	var plot := ClearMap.plot_id(tile)
	if ClearMap.reserved(tile) or _barn_blocks_plot(s,_area,tile) or s.get("farm", {}).get("plots", {}).has(plot): return "cannot_pave"
	if not ClearMap.obstacle_at(tile, cleared).is_empty() or _fruit_stump_at(s, tile) != "" or _debris_tree_cells(s).has(tile): return "cannot_pave"
	var idx := tile.y * int(f.size.x) + tile.x
	if f.blocked[idx] != 0: return "cannot_pave"
	var gi: int = f.ground[idx]
	if gi < 0 or gi >= TileMaps.Defs.GROUND.size(): return "cannot_pave"
	var g: Dictionary = TileMaps.Defs.GROUND[gi]
	if not g.get("soft", false) or not g.get("place", false) or _live_farm_grass(day, tile): return "cannot_pave"
	return ""

func can_pave_at(tile: Vector2i) -> bool:
	if ledger == null or not _is_clear_farm() or _area != World.FARM: return false
	var f := TileMaps.facts(World.FARM)
	if not _pave_tile_fits(f, tile): return false
	var s := _state_ro()
	return _pave_cell_error(s, f, tile, _cleared(s), int(clock_day_minute()[0])) == ""
func _ensure_tile_map_record(s: Dictionary, map_id: String) -> Dictionary:
	var existing = s.get("tile_maps", {}).get(map_id)
	if existing is Dictionary and existing.get("fingerprint", "") == TileMaps.MAPS[map_id].fingerprint:
		return existing.duplicate(true)
	return {"map_id": map_id, "fingerprint": TileMaps.MAPS[map_id].fingerprint, "floors": [], "tilled": [], "placed": [], "removed": [], "rooms": {}}
## 流萤风物志: 「足迹篇」 pays 3000G. "Every area around the village" is provisionally every map that exists in World.AREAS
## (2026-11-05 only the farm is left, so it is complete once the farm is visited).
## 村子人气（档案 §19）和修桥（档案 §11）用户 2026-11-05 删了：人气只用来解锁修桥去青叶峡，溪谷所在的地图也删了。
## 档案 §13: claim each species milestone once at 滨野庄吉. “全部”按游戏里实际能钓到的鱼的总数算
## （开发定，用户 2026-11-09 授权：鱼的名单换成新物品总表后跟着变，不写死 32 种），奖励照档案 5000G（体力上限 +10 用户 11-13 取消，体力上限改走技能、修庙、滋补料理成长）。
## 龙神鳞（2026-11-12 钓鱼新物品，开发定·暂定）：第一次钓到惊蛰鲤以后，到滨野渔具摊领（滨野庄吉送）。
const RuleTables = preload("res://runtime/rule_tables.gd")
static var FISH_BOOK_REWARDS: Dictionary = RuleTables.whole(RuleTables.rewards().fish_book)
func _fish_total() -> int:
	return FarmFishing.MAP_IDS.size()
func _fish_needed(milestone: String) -> int:
	return _fish_total() if milestone=="all" else int(milestone)
## 这一项鱼谱奖励够条件没有：按种数的够种数；“jingzhe”要钓到过惊蛰鲤。
func _fish_milestone_met(milestone: String, catalog: Dictionary) -> bool:
	var prize: Dictionary = FISH_BOOK_REWARDS[milestone]
	if prize.has("requires_species"): return catalog.has(ItemNames.id(str(prize.requires_species),""))
	return _fish_species_count(catalog)>=_fish_needed(milestone)
func _fish_species_count(catalog: Dictionary) -> int:
	var count=0
	for id in FarmFishing.MAP_IDS:
		if catalog.has(id): count+=1
	return count
## 档案 §9 placed processing devices: optional save field {plot id: {device, job}}; job is {} or
## {input, output, quantity, loaded_day, ready_day}. A finished job waits until collected.
## 加工几天：新机器每样原料自己的天数（inputs 值的第 5 项），旧设备按设备的天数。
func _machine_days(def: Dictionary, made: Array) -> int:
	return int(made[4]) if made.size()>4 else int(def.days)
func _valid_machines(value: Variant, s: Dictionary, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary: return false
	var defs=Config.machines()
	for plot in value:
		var m=value[plot]
		var spot=ClearMap.machine_spot(plot) if plot is String else {}
		if spot.is_empty() or (spot.area=="greenhouse" and (not s.has("greenhouse") or not ClearMap.greenhouse_placeable(spot.tile))) or s.farm.plots.has(plot) or not m is Dictionary or m.size()!=2 or not defs.has(m.get("device")) or not m.get("job") is Dictionary or (spot.area=="greenhouse" and not BoxLayout.parse(str(m.get("device"))).is_empty()): return false
		var job=m.job
		if job.is_empty(): continue
		var made=defs[m.device].inputs.get(job.get("input"))
		# 凑齐碎块复苏的复苏箱多记一个物种（用户 2026-11-09）。
		var restoring=m.device=="incubator" and job.has("species")
		if restoring and InsectLife.amber_set(str(job.species)).is_empty(): return false
		# 原料品质（2026-11-11 起，只记银星以上、只记保留品质的成品）。
		var graded=job.has("quality")
		if made==null or job.size()!=(6 if restoring else 5)+(1 if graded else 0) or not job.get("output") in [made[0],Config.machine_product(made,str(job.get("input","")))] or not Ledger._integer(job.get("quantity"),int(made[1]),int(made[1])) or not Ledger._integer(job.get("loaded_day"),1,today) or int(job.get("ready_day",-1))!=int(job.loaded_day)+_machine_days(defs[m.device],made): return false
		if graded and (not Ledger._integer(job.quality,1,3) or not _keeps_quality(str(made[0]))): return false
	return true
## 加工品保留原料品质（主管 2026-11-11 定）：酱、腌菜、酒、熏鱼、干货这类加工品和畜产品跟着原料的星；
## 材料（木炭、和纸、玻璃、锭、布）、肥料、补给不分品质，照旧普通。
func _keeps_quality(output: String) -> bool:
	return str(Economy.item_metadata(output).get("category","")) in ["processed_good","animal_product","food"]
## 今天戴着的护身符的效果（没戴、过了那天返回空）。
func _charm(s: Dictionary, day: int) -> Dictionary:
	var worn=s.get("charm",{})
	if not worn is Dictionary or int(worn.get("day",0))!=day: return {}
	return Config.CHARMS.get(str(worn.get("id","")),{})
## 农用设备对一格地的帮助（2026-11-11，作用见 Config.EQUIPMENT_EFFECTS）：{bonus, silver, head_start}，同一种作用取最大；同区才算（户外不跨墙算温室）。
func _equipment_aid(s: Dictionary, plot: String, crop: String) -> Dictionary:
	var out={"bonus":0.0,"silver":0.0,"head_start":0}
	var at=ClearMap.tile_from_id(plot)
	if not _is_clear_farm() or at.x<0: return out
	var in_gh: bool=ClearMap.greenhouse_tile(at)
	var name=str(Config.item_name(crop, ""))
	for p in s.get("machines",{}):
		var fx: Dictionary=Config.EQUIPMENT_EFFECTS.get(str(s.machines[p].device),{})
		if fx.is_empty(): continue
		var spot=ClearMap.machine_spot(str(p))
		if spot.is_empty() or (spot.area=="greenhouse")!=in_gh: continue
		var t: Vector2i=spot.tile
		if t==at or maxi(absi(t.x-at.x),absi(t.y-at.y))>int(fx.radius): continue
		if fx.get("climbing",false) and not name in Config.CLIMBING_CROPS: continue
		out.bonus=maxf(out.bonus,float(fx.get("bonus",0.0))); out.silver=maxf(out.silver,float(fx.get("silver",0.0))); out.head_start=maxi(out.head_start,int(fx.get("head_start",0)))
	return out
## 防霜罩罩着的地（紧挨着的 8 格里有作物的耕地）。
func _sheltered(s: Dictionary) -> Array:
	var out=[]
	if not _is_clear_farm(): return out
	for p in s.get("machines",{}):
		if not Config.EQUIPMENT_EFFECTS.get(str(s.machines[p].device),{}).get("shelter",false): continue
		var t=ClearMap.tile_from_id(p)
		for dy in range(-1,2):
			for dx in range(-1,2):
				var id=ClearMap.plot_id(t+Vector2i(dx,dy))
				if (dx!=0 or dy!=0) and str(s.farm.plots.get(id,{}).get("crop",""))!="" and not out.has(id): out.append(id)
	return out
## 人站的地方够得着雨水桶（同按 E 的距离）。
func _near_refill(s: Dictionary) -> bool:
	for p in s.get("machines",{}):
		if not Config.EQUIPMENT_EFFECTS.get(str(s.machines[p].device),{}).get("refill",false): continue
		var spot=ClearMap.machine_spot(str(p))
		if not spot.is_empty() and spot.area==_area and player_position.distance_to(ClearMap.tile_center(spot.tile))<=ClearMap.REACH: return true
	return false
## Tilled plots watered by placed sprinklers today (counted at the night's settlement).
func _sprinkled(s: Dictionary) -> Array:
	var out=[]; var defs=Config.machines_readonly()
	for plot in s.get("machines",{}):
		var device=str(s.machines[plot].device)
		if not defs[device].has("range"): continue
		var spot=ClearMap.machine_spot(str(plot))
		if spot.is_empty(): continue
		var at: Vector2i=spot.tile
		var in_gh: bool=spot.area=="greenhouse"
		for offset in defs[device].range:
			var dst: Vector2i=at+Vector2i(int(offset[0]),int(offset[1]))
			if ClearMap.greenhouse_tile(dst)!=in_gh: continue
			var id=ClearMap.plot_id(dst)
			if s.farm.plots.has(id) and s.farm.plots[id].get("tilled",false) and not out.has(id): out.append(id)
	# 配偶偶尔一早帮你把地浇了（游戏档案 §17“偶尔帮你浇水”；四分之一的日子，开发定（用户 2026-11-09 授权））：算进当天浇过的地。
	if _spouse_watered(s)!="":
		for id in s.farm.plots:
			if s.farm.plots[id].get("tilled",false) and not out.has(id): out.append(id)
	return out
## 今天帮你浇地的配偶（没有为 ""）：结婚第二天起，不下雨的早上四分之一的机会（概率开发定（用户 2026-11-09 授权），按存档和日子定，读档不变）。
func _spouse_watered(s: Dictionary) -> String:
	if not _is_clear_farm() or not s.get("social") is Dictionary: return ""
	var day=int(s.get("farm",{}).get("day",0))
	if str(s.get("capture",{}).get("weather","sun")) in ["rain","storm","snow","hail"]: return ""
	for id in s.social.get("npcs",{}):
		var n=s.social.npcs[id]
		if str(n.get("relationship",""))=="married" and int(n.get("wedding_day",0))>0 and int(n.wedding_day)<day:
			var roll=float(("%s|spouse_water|%d" % [_save_id,day]).sha256_text().substr(0,8).hex_to_int())/4294967296.0
			return str(id) if roll<0.25 else ""
	return ""
## 今天配偶帮忙浇了地没有（界面早上提示一句用）。
func spouse_help_today() -> String:
	if ledger==null: return ""
	return _spouse_watered(_snapshot())
## Placed chests' contents: optional save field {plot id: [{id, quality, quantity}]}; empty chests have no entry.
func _valid_chests(value: Variant, s: Dictionary) -> bool:
	if not _is_clear_farm() or not value is Dictionary: return false
	for plot in value:
		var stacks=value[plot]
		if _chest_capacity(s,str(plot))<1 or not stacks is Array or stacks.is_empty() or stacks.size()>_chest_capacity(s,str(plot)): return false
		var seen={}
		for stack in stacks:
			if not stack is Dictionary or stack.size()!=3 or not stack.get("id") is String or not Config.has_item(stack.id) or Config.survival_items().get(stack.id,{}).get("type","goods")!="goods" or not Ledger._integer(stack.get("quality"),0,3) or not Ledger._integer(stack.get("quantity"),1,100000000): return false
			# 2026-11-16 一键堆叠起同一种可以占好几格（一格满了另开一格）；旧档一格超过上限的照旧读得进
			seen["%s|%d" % [stack.id,int(stack.quality)]]=true
	return true
## 往箱子里放一种东西（2026-11-16 一键堆叠，规则 game_rules.json 的 CHEST_STACK）：先叠到箱子里同种同品质、还没满的格（按格子顺序），
## 都满了而箱子还有空格就另开一格，箱子满了就停。直接改 stacks，返回 {placed: 放进去几个, slots: 动过的格子下标}。
func _chest_fill(stacks: Array, item: String, quality: int, amount: int, capacity: int) -> Dictionary:
	var cap=Config.chest_slot_max()
	var left=amount; var touched=[]
	for i in stacks.size():
		if left<1: break
		if str(stacks[i].id)!=item or int(stacks[i].quality)!=quality: continue
		var room=maxi(0,cap-int(stacks[i].quantity))
		if room<1: continue
		var add=mini(room,left)
		stacks[i].quantity=int(stacks[i].quantity)+add; left-=add; touched.append(i)
	while left>0 and stacks.size()<capacity:
		var add=mini(cap,left)
		stacks.append({"id":item,"quality":quality,"quantity":add}); left-=add; touched.append(stacks.size()-1)
	return {"placed":amount-left,"slots":touched}
## 箱子能放几格：农场上摆的箱子看设备；家里的储物箱（HomeLayout.STORAGE，2026-11-11）固定 HomeLayout.STORAGE_SLOTS 格。
func _chest_capacity(s: Dictionary, plot: String) -> int:
	if plot==HomeLayout.STORAGE: return HomeLayout.STORAGE_SLOTS
	return Config.chest_slots(str(s.get("machines",{}).get(plot,{}).get("device","")))
## 站在家里（含二楼）某件家具旁边（2026-11-11：储物箱存东西、制作台制作）：离它的边不到 HomeLayout.PIECE_REACH 像素。
func _near_home_piece(s: Dictionary, item: String) -> bool:
	if not _is_clear_farm() or not _area in ["home",HomeLayout.UPSTAIRS]: return false
	var home: Dictionary=s.get("decor",{}).get(_area,{})
	for key in home:
		if Config.decor_item(str(home[key]))!=item: continue
		if HomeLayout.piece_distance(_decor_rect(key,str(home[key])),player_position)<=HomeLayout.PIECE_REACH: return true
	return false
func _machine_projection(s: Dictionary, today: int, brood_days: int = 3) -> Array:
	var out=[]
	for plot in s.get("machines",{}):
		var m=s.machines[plot]; var job=m.job
		var pair=s.insects.pairs.get(plot,{})
		var spot=ClearMap.machine_spot(str(plot))
		out.append({"area":str(spot.get("area",World.FARM)),"breeding":{} if pair.is_empty() else {"insects":[pair.a,pair.b],"start":int(pair.start),"ready":int(s.insects.day)-int(pair.start)>=brood_days,"mode":str(pair.mode)},"contents":s.get("chests",{}).get(plot,[]).duplicate(true),"plot_id":plot,"device":m.device,"content_id":item_content_id(m.device),"busy":not job.is_empty(),"ready":not job.is_empty() and today>=int(job.ready_day),"output":str(job.get("output","")),"output_content_id":item_content_id(str(job.get("output",""))) if not job.is_empty() else "","quantity":int(job.get("quantity",0)),"ready_day":int(job.get("ready_day",0))})
		if s.get("gu_jars",{}).has(plot):
			var jar=s.gu_jars[plot]
			out[-1]["gu"]={"insects":jar.bugs.keys().map(func(id): return str(InsectLife.metadata(str(jar.bugs[id].species)).get("name",""))),"ready":today>=int(jar.day)+int(Config.GU_JAR.days),"ready_day":int(jar.day)+int(Config.GU_JAR.days)}
	return out
## 档案 §1 大风: today's drops on every outdoor map are fixed per save and day, so changing maps or
## reloading never makes more. Optional save field {day, picked:{drop id:true}} keeps what was picked.
func _wind_roll(identity: String, day: int, salt: String) -> float:
	return float(("%s|wind|%d|%s" % [identity,day,salt]).sha256_text().substr(0,8).hex_to_int())/4294967296.0
func _wind_drops_for(s: Dictionary, clock, identity: String = "") -> Array:
	var c=clock.snapshot(); var out=[]
	if c.weather!="wind" or not _is_clear_farm(): return out
	var id=_save_id if identity=="" else identity; var day=int(c.day); var cleared=_cleared(s)
	var prior=int(s.get("review_rules_day",0))==day
	for area in World.AREAS:
		if World.AREAS[area].get("interior",false): continue
		var spots=[]
		if _wind_roll(id,day,area+"|ground")<(0.5 if prior else Config.WIND_GROUND_CHANCE):
			var size=World.size(area) if area!=World.FARM else Vector2(ClearMap.WIDTH*16,ClearMap.HEIGHT*16)
			for attempt in 12:
				var at=Vector2(_wind_roll(id,day,"%s|gx|%d" % [area,attempt])*size.x,_wind_roll(id,day,"%s|gy|%d" % [area,attempt])*size.y).round()
				if World.walkable(area,at,cleared):
					var item=Config.WIND_GROUND_ITEMS[Config.weighted_index([1,1,1] if prior else Config.WIND_GROUND_WEIGHTS,_wind_roll(id,day,area+"|item"))]
					spots.append({"id":"%s|ground" % area,"item":item,"kind":"ground","at":at}); break
		for spot in spots: out.append({"id":spot.id,"area":area,"x":spot.at.x,"y":spot.at.y,"item":spot.item,"kind":spot.kind})
	return out
## 刮大风那天在树旁补的树枝（2026-11-14 总表：风吹落的树枝不再用手捡，补成要斧头砍的“树枝”杂物，数量照总表“树枝”的 wind）：
## 这一天的杂物键 "图|格x|格y"；不刮风是空数组。位置按存档、日子定（同原来风吹落树枝的算法）。
func _wind_twig_keys(s: Dictionary, day: int) -> Array:
	var out=[]
	if not _is_clear_farm() or WeatherCalendar.weather_on(WeatherCalendar.seed_from_capture(InsectLife.seed_for(_save_id)),day)!="wind": return out
	var id=_save_id; var cleared=_cleared(s)
	for area in World.AREAS:
		if World.AREAS[area].get("interior",false): continue
		var trees=[]
		if area==World.FARM:
			for tile in ClearMap.objects():
				if _farm_tree_standing(s,tile): trees.append(ClearMap.tile_center(tile))
		else:
			var wtrees: Array = World.trees(area)
			for wi in wtrees.size():
				if World.active_wild_tree(area, wi): trees.append(Vector2(wtrees[wi][0], wtrees[wi][1]))
		if trees.is_empty(): continue
		var count=int(Config.WIND_BRANCHES[0])+int(_wind_roll(id,day,area+"|count")*(int(Config.WIND_BRANCHES[1])-int(Config.WIND_BRANCHES[0])+1))
		for i in count:
			for attempt in 8:
				var tree=trees[int(_wind_roll(id,day,"%s|tree|%d|%d" % [area,i,attempt])*trees.size())%trees.size()]
				var angle=_wind_roll(id,day,"%s|angle|%d|%d" % [area,i,attempt])*TAU
				var at=(tree+Vector2(cos(angle),sin(angle))*(20+12*_wind_roll(id,day,"%s|ring|%d|%d" % [area,i,attempt]))).round()
				if World.walkable(area,at,cleared):
					out.append(WildDebris.key_of(area,Vector2i((at/float(ClearMap.TILE)).floor()))); break
	return out
## 开局农场上的树还立着（没砍倒成树桩、没清掉）。
func _farm_tree_standing(s: Dictionary, tile: Vector2i) -> bool:
	var plot=ClearMap.plot_id(tile)
	return ClearMap.TREE_KINDS.has(str(ClearMap.objects().get(tile,{}).get("kind",""))) and not _cleared(s).has(plot) and not s.get("farm_stumps",{}).has(plot)
## 开局障碍这一格现在按总表哪一行打：开局的树砍倒以后是树桩（总表“树桩”），别的照 ClearMap.OBSTACLES。
func _obstacle_rule(s: Dictionary, plot: String, kind: String) -> Dictionary:
	if ClearMap.TREE_KINDS.has(kind) and s.get("farm_stumps",{}).has(plot): return WorldObjects.obstacle_rule("tree_stump")
	return ClearMap.OBSTACLES.get(kind,{})
## 存档里开局的树倒下留的树桩 farm_stumps {格编号: 倒下那天}（2026-11-14 开局的树改用野树规则）。
func _valid_farm_stumps(value: Variant, cleared: Dictionary, today: int) -> bool:
	if not value is Dictionary: return false
	for plot in value:
		if not plot is String or cleared.has(plot) or not ClearMap.TREE_KINDS.has(ClearMap.start_obstacle_at(ClearMap.tile_from_id(plot))) or not Ledger._integer(value[plot],1,today): return false
	return true
## 果树砍倒留的树桩 fruit_stumps {果树位: {day 倒下那天, species 果树种类, hits 已经砍了几下}}（2026-11-15 照星露谷，主管定）：
## 树桩按总表 tree_stump 那一行再用斧头砍（耐久、掉落同开局的树桩），砍掉前这一格不能种、不能耕、走不过去；砍掉后这一格空出来，能重新种。
## 没有这个字段的旧档照旧读（没有树桩）。
func _valid_fruit_stumps(value: Variant, trees: Dictionary, today: int) -> bool:
	if not value is Dictionary: return false
	var taken := {}
	for uid in trees: taken[str(trees[uid].get("plot",""))] = true
	var cap := int(WorldObjects.obstacle_rule("tree_stump").durability)
	for plot in value:
		var e = value[plot]
		if not plot is String or not ClearMap.valid_fruit_plot(plot) or taken.has(plot) or not e is Dictionary or e.size()!=3: return false
		if not Ledger._integer(e.get("day"),1,today) or not e.get("species") is String or not Config.orchard().has(e.species) or not Ledger._integer(e.get("hits"),0,cap-1): return false
	return true
func _fruit_stump_at(s: Dictionary, tile: Vector2i) -> String:
	var plot := ClearMap.fruit_plot_at(tile)
	return plot if s.get("fruit_stumps",{}).has(plot) else ""
## 旧存档升级（2026-11-14 地上的东西总表）：去掉表里已经没有的种类、对不上的伤痕和清理记录，不报错。
func _clean_world_objects(game: Dictionary) -> void:
	if game.has("debris"): game.debris=WildDebris.clean(game.debris)
	var clearing=game.get("clearing")
	if clearing is Dictionary and clearing.get("cleared") is Dictionary and clearing.get("damage") is Dictionary:
		for id in clearing.cleared.keys():
			if not id is String or ClearMap.start_obstacle_at(ClearMap.tile_from_id(id))=="": clearing.cleared.erase(id)
		for id in clearing.damage.keys():
			var kind=ClearMap.start_obstacle_at(ClearMap.tile_from_id(str(id)))
			if kind=="" or clearing.cleared.has(id) or not Ledger._integer(clearing.damage[id],1,_obstacle_cap(kind)-1): clearing.damage.erase(id)
	if game.get("farm_stumps") is Dictionary:
		for plot in game.farm_stumps.keys():
			if not ClearMap.TREE_KINDS.has(ClearMap.start_obstacle_at(ClearMap.tile_from_id(str(plot)))): game.farm_stumps.erase(plot)
	if game.get("wild_trees") is Dictionary:
		for key in game.wild_trees.keys():
			var rec=game.wild_trees[key]
			if rec is Dictionary and rec.has("species") and not ClearMap.WILD_SPECIES.has(rec.get("species")): game.wild_trees.erase(key)
## 开局障碍最多能敲几下（树按大树、树桩里多的那个算）。
func _obstacle_cap(kind: String) -> int:
	if ClearMap.TREE_KINDS.has(kind): return maxi(int(ClearMap.WILD_TREE.tree.durability),int(ClearMap.WILD_TREE.stump.durability))
	return int(ClearMap.OBSTACLES.get(kind,{}).get("durability",1))
## 宠物能力（用户 2026-11-02）：跟着你、好感够了才有。
func _pet_ability(s: Dictionary, skill: String) -> bool:
	var pet=s.get("livestock",{}).get("pet",{})
	return _is_clear_farm() and not pet.is_empty() and pet.get("follow",false) and int(pet.affection)>=int(Livestock.PET_UNLOCK[skill])
## 捡拾（好感 400）：跟着时替你把附近地上的收集品（野外采集点、风吹落物）叼过来；皮球训练度越高范围越大（2～6 格，开发定（用户 2026-11-09 授权））。
func _pet_reach(s: Dictionary) -> float:
	if not _pet_ability(s,"pickup") or _area=="home": return 0.0
	return 16.0*(2+Livestock.pet_drill(s.livestock.pet,"pickup")/25.0)
## 寻宝（好感 1000）：每张户外地图每天可能埋着一样东西，按存档和日子固定、读档不变；嗅嗅布袋训练度越高越常见
## （Config.PET_TREASURE_CHANCE，开发定（用户 2026-11-09 授权））。宠物跟着走近会停下刨土、转圈，调查那里就能挖出来。
## 可选存档 pet_dug {day, dug:{"<area>|treasure":true}}。
func _pet_treasures_for(s: Dictionary, clock, identity: String = "") -> Array:
	var out=[]; var pet=s.get("livestock",{}).get("pet",{})
	if not _is_clear_farm() or pet.is_empty(): return out
	var id=_save_id if identity=="" else identity; var day=int(clock.snapshot().day); var cleared=_cleared(s)
	var chance=Config.PET_TREASURE_CHANCE[0]+(Config.PET_TREASURE_CHANCE[1]-Config.PET_TREASURE_CHANCE[0])*Livestock.pet_drill(pet,"treasure")/100.0
	var pool=Config.PET_TREASURE_ITEMS
	for area in World.AREAS:
		if World.AREAS[area].get("interior",false) or _wind_roll(id,day,area+"|pet_treasure")>=chance: continue
		var size=World.size(area) if area!=World.FARM else Vector2(ClearMap.WIDTH*16,ClearMap.HEIGHT*16)
		for attempt in 12:
			var at=Vector2(_wind_roll(id,day,"%s|pet_tx|%d" % [area,attempt])*size.x,_wind_roll(id,day,"%s|pet_ty|%d" % [area,attempt])*size.y).round()
			if World.walkable(area,at,cleared):
				out.append({"id":area+"|treasure","area":area,"x":at.x,"y":at.y,"item":pool[Config.weighted_index(Config.PET_TREASURE_WEIGHTS,_wind_roll(id,day,area+"|pet_item"))]}); break
	return out
func _pet_treasure_projection(s: Dictionary, clock) -> Array:
	if not _pet_ability(s,"treasure"): return []
	var dug=s.get("pet_dug",{}); var today=int(clock.snapshot().day); var out=[]
	for spot in _pet_treasures_for(s,clock):
		if int(dug.get("day",0))==today and dug.get("dug",{}).has(spot.id): continue
		spot.content_id=item_content_id(spot.item); out.append(spot)
	return out
func _valid_pet_dug(value: Variant, today: int) -> bool:
	if not value is Dictionary or value.size()!=2 or not Ledger._integer(value.get("day"),1,today) or not value.get("dug") is Dictionary or value.dug.is_empty(): return false
	for key in value.dug:
		if not key is String or value.dug[key]!=true or not key.ends_with("|treasure"): return false
		var area=key.trim_suffix("|treasure")
		if not World.AREAS.has(area) or World.AREAS[area].get("interior",false): return false
	return true
func _wind_drop(drop_id: Variant, s: Dictionary, clock) -> Dictionary:
	if not drop_id is String: return {}
	var picked=s.get("wind_drops",{})
	if int(picked.get("day",0))==int(clock.snapshot().day) and picked.get("picked",{}).has(drop_id): return {}
	for drop in _wind_drops_for(s,clock):
		if drop.id==drop_id: return drop
	return {}
func _valid_wind_drops(value: Variant, s: Dictionary, clock, identity: String) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=2 or not Ledger._integer(value.get("day"),1,int(clock.snapshot().day)) or not value.get("picked") is Dictionary: return false
	if int(value.day)<int(clock.snapshot().day): return true
	var ids={}
	for drop in _wind_drops_for(s,clock,identity): ids[drop.id]=true
	for id in value.picked:
		if not ids.has(id) or value.picked[id]!=true: return false
	return true
func _wind_projection(s: Dictionary, clock) -> Array:
	var picked=s.get("wind_drops",{}); var today=int(clock.snapshot().day)
	var out=[]
	for drop in _wind_drops_for(s,clock):
		if int(picked.get("day",0))==today and picked.get("picked",{}).has(drop.id): continue
		drop.content_id=item_content_id(drop.item); out.append(drop)
	return out
## 档案 §1/§6 雷击焦木: in a thunderstorm every tree on every outdoor map, visited or not, has a 1.5%
## chance each hour to become burnt wood. Rolls are fixed per save, day, hour and tree, so reloading or
## changing maps never re-rolls. Optional save field {day, minute (settled through), burnt:{key:day},
## damage:{key:hits}, removed:{key:day}}. Keys: "farm|<plot id>" for farm trees, "<area>|<index>" for
## the other maps' trees. 果树见 _fruit_tree_struck（不变焦木，劈中的是当天树上的果子）。
static var LIGHTNING_CHANCE: float = Clock.LIGHTNING_PER_TREE  # 天气表 lightning（2026-11-15，和时钟共用一份）
## 正式地图的林子是一格一棵树，一张图一场雷雨能劈中几百棵；每张户外图一天最多劈中 3 棵（开发定，用户 2026-11-09 授权），农场的树不限。
const LIGHTNING_MAP_CAP=3
## 档案 §1“普通树与果树都可能遭雷击”：果树是玩家种的，劈成焦木就毁了，所以定为（开发定，用户 2026-11-09 授权）
## 雷雨天果树每小时也有 1.5% 机会被劈中，劈中后当天树上的果子烧焦，摘下来是木炭（个数同果子），树本身没事。
## 按存档、日子、钟点、树算（和焦木同一套掷法），不另存档，读档、换图都不重掷。
func _fruit_tree_struck(uid: String, clock) -> bool:
	var c=clock.snapshot()
	if str(c.weather)!="storm": return false
	var hour=420
	while hour<=mini(int(c.minute),1560):
		if float(("%s|lightning|%d|%d|orchard|%s" % [_save_id,int(c.day),hour,uid]).sha256_text().substr(0,8).hex_to_int())/4294967296.0<LIGHTNING_CHANCE: return true
		hour+=60
	return false
func _tree_place(key: String) -> Dictionary:
	var area=key.get_slice("|",0); var rest=key.substr(area.length()+1)
	if area==World.FARM:
		var tile=ClearMap.tile_from_id(rest)
		if tile.x<0 or not ClearMap.TREE_KINDS.has(ClearMap.obstacle_at(tile)): return {"area":"","position":Vector2(-1000,-1000)}  # obstacle_at 不复制整张表（objects() 每次深拷贝）
		return {"area":area,"position":ClearMap.tile_center(tile)}
	var trees=World.trees(area)
	if not rest.is_valid_int() or str(int(rest))!=rest or int(rest)<0 or int(rest)>=trees.size(): return {"area":"","position":Vector2(-1000,-1000)}
	return {"area":area,"position":Vector2(trees[int(rest)][0],trees[int(rest)][1])}
## only_area：只要这一张图上的（2026-11-16 用户试玩右键卡两秒多：honey_tree_near 每次右键都把 22 张图的树算一遍，
## 而且循环里每格都调一次 ClearMap.objects()——它每次深拷贝 1400 多件，平方级复制）。
func _lightning_trees(s: Dictionary, lightning: Dictionary, only_area: String = "") -> Array:
	var out=[]; var cleared=_cleared(s)
	if only_area=="" or only_area==World.FARM:
		var objs=ClearMap.objects(); var stumps=s.get("farm_stumps",{})
		for tile in objs:
			var plot=ClearMap.plot_id(tile)
			if ClearMap.TREE_KINDS.has(objs[tile].kind) and not cleared.has(plot) and not stumps.has(plot): out.append("farm|"+plot)
	var today=int(lightning.get("day",1)); var wild=s.get("wild_trees",{})
	for area in World.AREAS:
		if only_area!="" and area!=only_area: continue
		for i in World.trees(area).size():
			if not World.active_wild_tree(area, i): continue
			var key="%s|%d" % [area,i]
			# 砍倒、还没长回的野树不算树（不会遭雷击、不能摇、不能抹蜜）。
			if wild.has(key) and _wild_stage(s,key,today)!="tree": continue
			out.append(key)
	return out.filter(func(key): return not lightning.burnt.has(key) and not lightning.removed.has(key))
## 可砍伐野树（布局 points 里 kind 为 wood）此刻的样子："tree" 大树、"stump" 树桩、"empty" 空地、"sprout" 冒芽、"sapling" 小苗、"young" 小树。
## 没有记录就是大树；树桩一直留到砍掉；空地每天按机会冒芽，再按阶段慢慢长回大树（全按存档种子推算，不逐日结算）。
## 2026-11-15 照星露谷：冬天不长、不冒芽（总表 wild_growth.winter）；农场上种的野树（编号 "farm|<格编号>"）另按旁边有没有大树定，
## 见 _farm_wild_stages（farm 是算好的那张表，不给就现算）；农场上没有记录的格是空地（农场不会自己冒芽）。
func _wild_stage(s: Dictionary, key: String, day: int, farm: Variant = null) -> String:
	if key.begins_with(World.FARM+"|"): return str((farm if farm is Dictionary else _farm_wild_stages(s,day)).get(key,"empty"))
	var rec=s.get("wild_trees",{}).get(key)
	if not rec is Dictionary: return "tree"
	var rule=ClearMap.WILD_TREE; var start=int(rec.get("day",day))
	# 种下的树种子（2026-11-12）：种下当天就冒芽，照阶段长成大树。
	if str(rec.get("state",""))=="planted": return _grown_stage(_growing_days(start,day))
	if str(rec.get("state",""))!="empty": return str(rec.get("state","tree"))
	for d in range(start+1,mini(day,start+365)+1):
		if not bool(rule.get("winter",true)) and WildDebris.season_of(d)=="winter": continue
		if _wind_roll(_save_id,d,"wild|"+key)<float(rule.sprout_chance): return _grown_stage(_growing_days(d,day))
	return "empty"
## 长了 grown 天到哪一段（总表 wild_growth.stages，都过完是大树）。
func _grown_stage(grown: int) -> String:
	for stage in ClearMap.WILD_TREE.stages:
		if grown<int(stage[1]): return str(stage[0])
		grown-=int(stage[1])
	return "tree"
## 从 start 那天到 day 长了几天：总表 wild_growth.winter 为 false 时冬天的日子不算（照星露谷“树冬天不长”）。一季 28 天、一年四季。
func _growing_days(start: int, day: int) -> int:
	if day<=start: return 0
	if bool(ClearMap.WILD_TREE.get("winter",true)): return day-start
	return (day-start)-(_winter_days_through(day)-_winter_days_through(start))
## 第 1 天到第 n 天里有几天是冬天（每年第 85～112 天，同 WildDebris.season_of）。
static func _winter_days_through(n: int) -> int:
	if n<=0: return 0
	return int(n/112)*28+clampi(n%112-84,0,28)
## 种下第 start 天的树哪天长够 total 天（冬天不算）。
func _mature_day(start: int, total: int) -> int:
	var d := start
	while _growing_days(start,d)<total and d<start+total+400: d+=1
	return d
## 农场上种的野树这一刻长到哪一段（2026-11-15 照星露谷）：{野树编号: 段}。先按天数算各自该到哪段（冬天不算）；
## 天数够长成大树的，按长成那天先后（同一天按编号）一棵棵定：旁边八格已经有大树（总表 blocked_by：开局还立着的树、
## 先长成的种下的树、砍了一半的大树）就停在 blocked_stage（小树）。挡着的大树砍倒后，天数够的当天就长成（星露谷是每晚掷一次）。
func _farm_wild_stages(s: Dictionary, day: int) -> Dictionary:
	var out := {}; var ready := []
	var prefix := World.FARM+"|"
	var rule: Dictionary = ClearMap.WILD_TREE
	var hold := str(rule.get("blocked_stage",""))
	var total := 0
	for stage in rule.stages: total+=int(stage[1])
	for key in s.get("wild_trees",{}):
		var rec=s.wild_trees[key]
		if not str(key).begins_with(prefix) or not rec is Dictionary: continue
		if str(rec.get("state",""))!="planted":
			out[str(key)]=str(rec.get("state","empty"))
			continue
		var stage := _grown_stage(_growing_days(int(rec.get("day",day)),day))
		out[str(key)]=stage
		if stage=="tree" and hold!="":
			ready.append([_mature_day(int(rec.get("day",day)),total),str(key)])
			out[str(key)]=hold  # 先都当还没长成，下面按先后定
	if ready.is_empty(): return out
	ready.sort_custom(func(a,b): return a[0]<b[0] or (a[0]==b[0] and str(a[1])<str(b[1])))
	var cleared := _cleared(s); var stumps: Dictionary=s.get("farm_stumps",{}); var blockers: Array=rule.get("blocked_by",["tree"])
	for r in ready:
		var tile := ClearMap.tile_from_id(str(r[1]).substr(prefix.length()))
		var blocked := false
		for dy in range(-1,2):
			for dx in range(-1,2):
				if blocked or (dx==0 and dy==0): continue
				var n := tile+Vector2i(dx,dy)
				if ClearMap.TREE_KINDS.has(ClearMap.obstacle_at(n,cleared)) and ("stump" if stumps.has(ClearMap.plot_id(n)) else "tree") in blockers: blocked=true
				elif str(out.get(prefix+ClearMap.plot_id(n),"")) in blockers: blocked=true
		out[str(r[1])]=hold if blocked else "tree"
	return out
## 此刻能走过去的野树（2026-11-11）：砍光成空地、刚冒芽的（World.OPEN_TREE_STAGES），"地图|序号"。
func _open_trees(s: Dictionary, day: int) -> Array:
	var out=[]
	var farm := _farm_wild_stages(s,day)
	for key in s.get("wild_trees",{}):
		if _wild_stage(s,str(key),day,farm) in World.OPEN_TREE_STAGES: out.append(str(key))
	return out
## 同上，按这一版账本记住（日子从存档里的时钟读，换天也会换账本）。
var _open_trees_cache=[]
var _open_trees_ledger_id=0
func _current_open_trees() -> Array:
	if ledger==null or not _is_clear_farm(): return []
	if _open_trees_ledger_id!=ledger.get_instance_id():
		var s=_snapshot(); var clock=_parse_json(s.get("clock","")) if s.get("clock") is String else null
		var day=int(clock.get("state",{}).get("day",1)) if clock is Dictionary else 1
		_open_trees_cache=_open_trees(s,day); _open_trees_ledger_id=ledger.get_instance_id()
	return _open_trees_cache
## 每天补杂物（2026-11-13，runtime/wild_debris.gd）：把存档里的推到 day（没写进存档前，视图和命令用同一套确定的结果）。
## 视图用的按同一版账本、同一天只算一次（视图每次重建都要用，2026-11-13 画面耗时）；命令里的存档是改到一半的，现算、不走缓存。
var _debris_cache := {}
## for_view 只接受账本的只读状态；修改杂物的调用方拿独立副本。
func _debris_now(s: Dictionary, day: int, for_view: bool = false) -> Dictionary:
	var stamp := "%d|%d" % [ledger.get_instance_id() if ledger!=null else 0,day]
	if for_view and _debris_cache.get("stamp","")==stamp: return _debris_cache.state
	# 2026-11-15 存档越大越慢：存档里的杂物已经是今天的（advance 原样复制一份就返回，不看别的）而且还是上次那一份，直接沿用上次的结果
	# （杂物整份换新才会变，命令之间共用同一份；第 277 天约 10 万字，原来每换一版账本复制一遍约 1.4 毫秒）。
	var src=s.get("debris")
	var src_day := int(src.get("day",0)) if src is Dictionary else 0
	var needs_advance: bool = src_day<day or not src is Dictionary or (not _barn_old(s) and not src.has("pasture_stubble"))
	if for_view and int(_debris_cache.get("day",-1))==day:
		var same_inputs := _debris_cache.has("refs") and _debris_refs_match(s,_debris_cache.refs)
		if same_inputs or (not needs_advance and is_same(_debris_cache.get("src"),src)):
			_debris_cache.stamp=stamp
			return _debris_cache.state
	var trees := _debris_tree_cells(s)
	var fixed_grass := []
	if day>1 and src_day<day:
		var cleared := _cleared(s)
		var objects := ClearMap.objects()
		for cell in objects:
			if objects[cell].kind=="tallgrass" and not cleared.has(ClearMap.plot_id(cell)): fixed_grass.append([cell,"tallgrass"])
	var st := WildDebris.advance(src,day,_save_id,func(key): return _debris_blocked(s,str(key),trees),func(wind_day): return _wind_twig_keys(s,int(wind_day)),fixed_grass,true,not _barn_old(s))
	if for_view:
		_debris_cache={"stamp":stamp,"state":st,"src":src,"day":day}
		# 今天的杂物是新补的（存档里还是前一天的，或刚建档/旧档缺 pasture_stubble）：记下算的时候账本里各项是哪一份，第一条命令照样要补，没变就直接用（见 _debris_ready）。
		if needs_advance: _debris_cache.refs=s
	return st
## 每天第一条命令补杂物（2026-11-15 存档越大越慢）：起床取界面数据时已按同一份存档算过今天的杂物（_debris_now 的 for_view），
## 空闲帧再把它分批规整好（prepare_idle → _prepare_debris_canon）。第一条命令时账本里除时钟、牧场（推进时间只换这两项）外每一项都还是
## 当时那一份，补出来的必然一样，直接拿规整好的这份、提交时原样收下（_canon_adopt）。第 277 天的存档杂物约 10 万字，
## 原来这条命令补算约 12 毫秒、规整又约 12 毫秒。不满足就照旧现算。
var _canon_adopt = null
func _debris_ready(day: int) -> Variant:
	var c=_debris_cache
	if int(c.get("day",-1))!=day or not c.has("canon") or not c.has("refs"): return null
	if not _debris_refs_match(_state_ro(),c.refs): return null
	var canon=c.canon
	c.erase("canon")
	c.erase("refs")
	return canon

static func _debris_refs_match(ro: Dictionary, refs: Dictionary) -> bool:
	if ro.size()!=refs.size(): return false
	for k in ro:
		if k=="clock" or k=="livestock": continue
		if not refs.has(k) or not is_same(refs[k],ro[k]): return false
	return true
## 分批规整（每次不超过 budget_usec，至少一处）：杂物点 spots 一批批来，其余几项一次。结果和 Ledger._json_canonical(state, 3) 一样。
func _prepare_debris_canon(budget_usec: int = 4000) -> bool:
	if not _debris_cache.has("refs") or _debris_cache.has("canon"): return false
	var st: Dictionary=_debris_cache.state
	if not _debris_cache.has("work"):
		var head={}
		for k in st:
			if not (k is String or k is StringName): _debris_cache.erase("refs"); return true
			if k!="spots":
				var c=Ledger._json_canonical(st[k],4)
				if is_same(c,Ledger._BAD): _debris_cache.erase("refs"); return true
				head[String(k)]=c
		if not st.get("spots") is Dictionary: _debris_cache.erase("refs"); return true
		head["spots"]={}
		_debris_cache.work={"out":head,"keys":st.spots.keys()}
	var w: Dictionary=_debris_cache.work
	var started=Time.get_ticks_usec()
	while not w.keys.is_empty():
		var key=w.keys.pop_back()
		if not (key is String or key is StringName): _debris_cache.erase("refs"); _debris_cache.erase("work"); return true
		var c=Ledger._json_canonical(st.spots[key],5)
		if is_same(c,Ledger._BAD): _debris_cache.erase("refs"); _debris_cache.erase("work"); return true
		w.out.spots[String(key)]=c
		if Time.get_ticks_usec()-started>=budget_usec: return true
	_debris_cache.canon=w.out
	_debris_cache.erase("work")
	return true
## 农场上这一格现在不该有杂物：有清障的老障碍物、开垦了或旁边一格有耕地、摆了设备、是果树位、种着树（2026-11-15 起果树、野树种子能种在农场任何空地上）。
## 野外的格都不算（补杂物区本来就避开了）。树旁边一圈照星露谷不拦：杂物长在还没长成的果树旁边，那一夜果树就不长（见 _fruit_blocked）。
## trees 是 _debris_tree_cells 算好的种着树的格（不给就现算）。
func _debris_blocked(s: Dictionary, key: String, trees: Variant = null) -> bool:
	var p=WildDebris.parse_key(key)
	if p.is_empty(): return true
	if str(p.area)!=World.FARM: return false
	var cell: Vector2i=p.cell
	if _barn_blocks_plot(s,World.FARM,cell): return true
	if (not WildDebris.PASTURE_START.has_point(cell) or _barn_old(s)) and not ClearMap._cultivable(cell): return true
	if not ClearMap.terrain_walkable(ClearMap.tile_center(cell)) or _is_paved(s,World.FARM,cell): return true
	if ClearMap.obstacle_at(cell,_cleared(s))!="": return true
	var plots: Dictionary=s.get("farm",{}).get("plots",{}); var machines: Dictionary=s.get("machines",{})
	for dy in range(-1,2):
		for dx in range(-1,2):
			var id=ClearMap.plot_id(cell+Vector2i(dx,dy))
			if plots.has(id) or machines.has(id): return true
	for id in ClearMap.ORCHARD_TILES:
		if Vector2i(int(ClearMap.ORCHARD_TILES[id][0]),int(ClearMap.ORCHARD_TILES[id][1]))==cell: return true
	return (trees if trees is Dictionary else _debris_tree_cells(s)).has(cell)

func _live_farm_grass(day: int, cell: Vector2i) -> bool:
	var key := WildDebris.key_of(World.FARM,cell)
	# 命令还未改动地块。用账本原项检查，避免规整后的命令副本覆盖空闲帧准备好的杂物。
	return str(_debris_now(_state_ro(),day,true).spots.get(key,{}).get("kind","")) in ["tallgrass",WildDebris.PASTURE]
## ── 种树（2026-11-15 用户问“种树的规则和星露谷一样吧，三乘三”，照星露谷 Wiki 核实后改）──────────────────
## 规则数值在总表 config/world_objects.json 的 fruit_tree 一行和 wild_growth，说明见 docs/gameplay/工具交互规则.md 的“种树”一节。
## 农场上有树的格：{格: {kind: fruit 果树 / wild 种下的野树, id, stage}}。开局的树不在里面（它们是开局障碍，ClearMap.obstacle_at 认得）。
func _farm_tree_cells(s: Dictionary, day: int) -> Dictionary:
	var out := {}
	for uid in s.get("orchard",{}).get("trees",{}):
		var tile := ClearMap.fruit_tile(str(s.orchard.trees[uid].get("plot","")))
		if tile.x>=0: out[tile]={"kind":"fruit","id":str(uid)}
	for plot in s.get("fruit_stumps",{}):  # 果树砍倒留的树桩（2026-11-15）
		var stump_tile := ClearMap.fruit_tile(str(plot))
		if stump_tile.x>=0: out[stump_tile]={"kind":"fruit_stump","id":str(plot)}
	var stages := _farm_wild_stages(s,day)
	for key in stages:
		var tile := ClearMap.tile_from_id(str(key).substr(World.FARM.length()+1))
		if tile.x>=0 and str(stages[key])!="empty": out[tile]={"kind":"wild","id":str(key),"stage":str(stages[key])}
	return out
## 查“这一格有没有东西”要用的农场现状（一次取好，下面逐格查）。
func _farm_busy_context(s: Dictionary, day: int) -> Dictionary:
	return {"cleared":_cleared(s),"debris":_debris_now(s,day).get("spots",{}),"plots":s.get("farm",{}).get("plots",{}),"machines":s.get("machines",{}),"trees":_farm_tree_cells(s,day)}
## 这一格上有没有东西（星露谷：果树周围一圈要“空”——没有物件、地砖、杂草这类地上的东西）：开局障碍（含开局的树和树桩）、
## 每天补的杂物、摆着的设备、果树、种下的野树、种着作物的耕地（空耕地不算，同星露谷；center 为真时是要种树的那一格，有耕地也不行）。
## 房子、水、崖、篱笆这些地图本身的东西不算（星露谷：挨着房子这类固定的建筑也能种）。
func _farm_busy(ctx: Dictionary, tile: Vector2i, center: bool = false) -> bool:
	var pid := ClearMap.plot_id(tile)
	if pid=="": return false
	if ClearMap.obstacle_at(tile,ctx.cleared)!="" or ctx.machines.has(pid) or ctx.trees.has(tile): return true
	if ctx.debris.has(WildDebris.key_of(World.FARM,tile)): return true
	var plot=ctx.plots.get(pid)
	return plot is Dictionary and (center or (plot.get("crop") is String and str(plot.crop)!=""))
## 这一格有树（果树、种下的野树不管长到哪段，开局的树和它的树桩也算）。
func _farm_tree_near(ctx: Dictionary, tile: Vector2i) -> bool:
	return ctx.trees.has(tile) or ClearMap.TREE_KINDS.has(ClearMap.obstacle_at(tile,ctx.cleared))
## 这一格能不能种树：kind 是 fruit（果树苗）或 wild（野树种子）。能种返回 ""，不能返回错误码。
## 果树照星露谷：能种树的地、这一格空着；四周 spacing（2）格内没有别的树；周围 clear（1）圈八格都空。野树种子只要这一格是空地。
func _tree_plant_error(s: Dictionary, day: int, tile: Vector2i, kind: String) -> String:
	if not ClearMap.tree_ground(tile) or _barn_blocks_plot(s,World.FARM,tile): return "placement_denied"
	var ctx := _farm_busy_context(s,day)
	if _farm_busy(ctx,tile,true): return "tree_spot_taken"
	var rule := WorldObjects.fruit_tree()
	var spacing := int(rule.spacing) if kind=="fruit" else int(ClearMap.WILD_TREE.get("plant_spacing",0))
	for dy in range(-spacing,spacing+1):
		for dx in range(-spacing,spacing+1):
			if (dx!=0 or dy!=0) and _farm_tree_near(ctx,tile+Vector2i(dx,dy)): return "tree_too_close"
	if kind!="fruit": return ""
	var ring := int(rule.clear)
	for dy in range(-ring,ring+1):
		for dx in range(-ring,ring+1):
			if (dx!=0 or dy!=0) and _farm_busy(ctx,tile+Vector2i(dx,dy)): return "tree_needs_space"
	return ""
## 今夜长不了的果树编号（照星露谷：还没长成、周围一圈八格里有东西挡着，那一夜不长；长成以后旁边有什么都不碍事）。
## next_season 是明天的季节：总表 grow.winter 为 false 时冬天也一律不长（现在是 true：果树冬天照样长，同星露谷）。
func _fruit_blocked(s: Dictionary, day: int, next_season: String) -> Array:
	var out := []
	var trees: Dictionary=s.get("orchard",{}).get("trees",{})
	if trees.is_empty(): return out
	var rule := WorldObjects.fruit_tree(); var table := Config.orchard()
	var ctx := _farm_busy_context(s,day) if bool(rule.needs_clear) else {}
	var ring := int(rule.clear)
	for uid in trees:
		var t: Dictionary=trees[uid]
		if int(t.get("growth",0))>=int(table.get(str(t.get("species","")),{}).get("growth_days",28)): continue
		var tile := ClearMap.fruit_tile(str(t.get("plot","")))
		var stuck := not bool(rule.winter) and next_season=="winter"
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if not stuck and not ctx.is_empty() and tile.x>=0 and (dx!=0 or dy!=0) and _farm_busy(ctx,tile+Vector2i(dx,dy)): stuck=true
		if stuck: out.append(str(uid))
	return out
## 农场上种着树的格（果树、种下的野树，不管长到哪一段）：{格: true}。
func _debris_tree_cells(s: Dictionary) -> Dictionary:
	var out := {}
	for uid in s.get("orchard",{}).get("trees",{}):
		var tile := ClearMap.fruit_tile(str(s.orchard.trees[uid].get("plot","")))
		if tile.x >= 0: out[tile] = true
	for key in s.get("wild_trees",{}):
		if str(key).begins_with(World.FARM+"|"):
			var tile := ClearMap.tile_from_id(str(key).substr(World.FARM.length()+1))
			if tile.x >= 0: out[tile] = true
	return out
## 视图用的今天是第几天（存档里的时钟是 JSON 字符串）。
## ── 地上的掉落物（2026-11-14 照星露谷）────────────────────────────────
## 存档 ground_drops：[{id, item, quantity, quality, area, x, y, day}]，id 是 "d<命令号>_<序号>"；只认当天的，过夜没捡的作废。
## drops_to_ground 关掉时工具打掉的东西照旧直接进背包（只给不测掉落的旧测试用）。
var drops_to_ground := true
const DROP_PICK_REACH := 48.0  # 捡起时离人的最远距离（世界单位，3 格；界面在 2 格内开始吸）
const GROUND_DROPS_MAX := 400
func _tool_drop(action: String, args: Dictionary) -> bool:
	if action in ["clear_obstacle","tree_chop","wild_chop","burnt_chop","big_hit"]: return true
	return action=="debris_hit" and str(args.get("tool_id",""))!="hand"
## 捡起这张图上够得着的全部掉落物（测试、自动试玩用；界面平时由走近吸附逐个捡）。没有可捡的返回 {"ok": true, "picked": 0}。
func pick_ground_drops() -> Dictionary:
	if ledger==null: return _fail("no_game")
	var ids=[]
	for r in _ground_today(_snapshot(),int(clock_day_minute()[0])):
		if str(r.area)==_area and player_position.distance_to(Vector2(float(r.x),float(r.y)))<=DROP_PICK_REACH: ids.append(str(r.id))
	if ids.is_empty(): return {"ok":true,"picked":0}
	return command("drops_pick",{"ids":ids})
func _ground_today(s: Dictionary, day: int) -> Array:
	var rows=s.get("ground_drops",[])
	if not rows is Array: return []
	return rows.filter(func(r): return r is Dictionary and int(r.get("day",0))==day)
## 掉落起点：[地图, 位置]。按动作参数算出打掉的那样东西在哪；算不出来就落在人脚下。
func _drop_origin(action: String, args: Dictionary) -> Array:
	match action:
		"clear_obstacle":
			return [World.FARM,ClearMap.tile_center(ClearMap.tile_from_id(str(args.get("plot_id",""))))]
		"big_hit":
			var bo=World.big_by_id(str(args.get("id","")))
			if not bo.is_empty(): return [str(bo.area),World.big_foot(bo)+Vector2(0,-8)]
		"debris_hit":
			var k=WildDebris.parse_key(str(args.get("key","")))
			if not k.is_empty(): return [str(k.area),Vector2(k.cell)*float(ClearMap.TILE)+Vector2.ONE*float(ClearMap.TILE)/2.0]
		"wild_chop","burnt_chop":
			var key=str(args.get("tree_key","")); var place=_wild_place(key) if action=="wild_chop" else _tree_place(key)
			if place.get("position") is Vector2: return [key.get_slice("|",0),place.position]
		"tree_chop":
			var tree=ledger.domain_field(NS,"orchard",{}).get("trees",{}).get(str(args.get("tree_id","")),{})
			if tree.has("plot"): return [World.FARM,ClearMap.orchard_center(str(tree.plot))]
	return [_area,player_position]
func _ground_add(rows: Array, items: Array, area: String, origin: Vector2, day: int, seq: int) -> Array:
	var out=rows.duplicate(true)
	for i in items.size():
		var it: Dictionary=items[i]
		if out.size()>=GROUND_DROPS_MAX: out.pop_front()
		out.append({"id":"d%d_%d" % [seq,i],"item":str(it.id),"quantity":int(it.quantity),"quality":int(it.get("quality",0)),"area":area,"x":snappedf(origin.x,0.01),"y":snappedf(origin.y,0.01),"day":day})
	return out
## 摇果树掉的果子：一个一条（数量 1），按顺序绕树脚散开（黄金角，离树脚 8～16、往前 4～12 世界单位），编号 "f<命令号>_<序号>"。
func _fruit_drops(rows: Array, items: Array, foot: Vector2, day: int, seq: int) -> Array:
	var out=rows.duplicate(true)
	var n=0
	for it in items:
		for k in int(it.quantity):
			if out.size()>=GROUND_DROPS_MAX: out.pop_front()
			var a=float(n)*2.39996+0.6
			var at=foot+Vector2(cos(a)*(8.0+float(n%3)*4.0),4.0+absf(sin(a))*8.0)
			out.append({"id":"f%d_%d" % [seq,n],"item":str(it.id),"quantity":1,"quality":int(it.get("quality",0)),"area":World.FARM,"x":snappedf(at.x,0.01),"y":snappedf(at.y,0.01),"day":day})
			n+=1
	return out
func _valid_ground_drops(value: Variant, today: int) -> bool:
	if not _is_clear_farm() or not value is Array or value.size()>GROUND_DROPS_MAX: return false
	var seen={}
	for r in value:
		if not r is Dictionary or not Ledger._keys(r,["id","item","quantity","quality","area","x","y","day"]) or r.size()!=8: return false
		if not r.id is String or seen.has(r.id) or not r.item is String or not Config.has_item(r.item) or not r.area is String or not World.AREAS.has(r.area): return false
		if not Ledger._integer(r.quantity,1,9999) or not Ledger._integer(r.quality,0,3) or not Ledger._integer(r.day,1,today): return false
		if not (r.x is float or r.x is int) or not (r.y is float or r.y is int): return false
		seen[r.id]=true
	return true
func _view_day(s: Dictionary) -> int:
	var clock=_parse_json(s.get("clock","")) if s.get("clock") is String else null
	return int(clock.get("state",{}).get("day",1)) if clock is Dictionary else 1
## 这棵野树是什么树（ClearMap.WILD_SPECIES）：种下的按存档记的，别的按地图（World.wood）。
func _wild_species(s: Dictionary, key: String) -> String:
	var rec=s.get("wild_trees",{}).get(key)
	if rec is Dictionary and rec.has("species"): return str(rec.species)
	var area=key.get_slice("|",0); var rest=key.substr(area.length()+1)
	return str(World.wood(area).get(int(rest),"oak")) if rest.is_valid_int() else "oak"
## 能砍、能种野树种子的地方：野外地图上画的能砍的树（"地图|序号"），2026-11-15 起还有农场上的空地（"farm|<格编号>"，照星露谷）。
func _is_wood(key: String) -> bool:
	var area=key.get_slice("|",0); var rest=key.substr(area.length()+1)
	if area==World.FARM: return ClearMap.tile_from_id(rest).x>=0
	return rest.is_valid_int() and str(int(rest))==rest and World.wood(area).has(int(rest))
## 野树在哪（砍、种用）：农场上种的按格子，野外的同 _tree_place。
func _wild_place(key: String) -> Dictionary:
	if key.begins_with(World.FARM+"|"):
		var tile := ClearMap.tile_from_id(key.substr(World.FARM.length()+1))
		return {"area":World.FARM,"position":ClearMap.tile_center(tile)} if tile.x>=0 else {"area":"","position":Vector2(-1000,-1000)}
	return _tree_place(key)
## 视图里不是完好大树的野树：{编号: {stage, hits}}。
func _wild_view(s: Dictionary, day: int) -> Dictionary:
	var out={}
	var farm := _farm_wild_stages(s,day)
	for key in s.get("wild_trees",{}):
		var stage=_wild_stage(s,key,day,farm); var hits=int(s.wild_trees[key].get("hits",0))
		if stage!="tree" or hits>0 or s.wild_trees[key].has("species"): out[key]={"stage":stage,"hits":hits}
		if s.wild_trees[key].has("species"): out[key]["species"]=str(s.wild_trees[key].species)  # 种下的树（界面换成这种树的图）
	return out
func _valid_wild_trees(value: Variant, today: int) -> bool:
	if not value is Dictionary: return false
	for key in value:
		var rec=value[key]
		if not key is String or not _is_wood(key) or not rec is Dictionary or rec.size()!=(4 if rec.has("species") else 3): return false
		if rec.has("species") and not ClearMap.WILD_SPECIES.has(rec.get("species")): return false
		# 小树砍了一半（2026-11-15 小树也能砍）记成 young，停在小树不再长，砍完为止。
		if not rec.get("state") in ["tree","stump","empty","planted","young"] or not Ledger._integer(rec.get("day"),1,today): return false
		if rec.state=="planted" and not rec.has("species"): return false
		var cap=1 if rec.state in ["empty","planted"] else int(WorldObjects.wild_stage_rule(str(rec.state)).get("durability",1))
		if not Ledger._integer(rec.get("hits"),0,cap-1): return false
	return true
## Lightning state after settling every storm hour up to `minute` today; {} when nothing would change.
func _lightning_after(s: Dictionary, clock, minute: int) -> Dictionary:
	var c=clock.snapshot(); var day=int(c.day)
	var lightning=s.get("lightning",{"day":day,"minute":360,"burnt":{},"damage":{},"removed":{}}).duplicate(true)
	if int(lightning.day)!=day: lightning.day=day; lightning.minute=360
	var target=mini(minute,1560)
	if target<=int(lightning.minute): return {}
	if c.weather=="storm":
		var hour=(int(lightning.minute)/60+1)*60
		var trees=_lightning_trees(s,lightning)
		var struck={}
		for key in lightning.burnt:
			if int(lightning.burnt[key])==day: struck[str(key).get_slice("|",0)]=int(struck.get(str(key).get_slice("|",0),0))+1
		while hour<=target:
			for key in trees:
				if lightning.burnt.has(key): continue
				var place=key.get_slice("|",0)
				if place!=World.FARM and int(struck.get(place,0))>=LIGHTNING_MAP_CAP: continue
				if float(("%s|lightning|%d|%d|%s" % [_save_id,day,hour,key]).sha256_text().substr(0,8).hex_to_int())/4294967296.0<LIGHTNING_CHANCE:
					lightning.burnt[key]=day; struck[place]=int(struck.get(place,0))+1
					if key.begins_with("farm|"): s.clearing.damage.erase(key.substr(5))
			hour+=60
	elif not s.has("lightning"): return {}
	lightning.minute=target
	return lightning
func _valid_lightning(value: Variant, s: Dictionary, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=5: return false
	for key in ["burnt","damage","removed"]:
		if not value.get(key) is Dictionary: return false
	if not Ledger._integer(value.get("day"),1,today) or not Ledger._integer(value.get("minute"),360,1560): return false
	for group in ["burnt","removed"]:
		for key in value[group]:
			if not key is String or _tree_place(key).area=="" or not Ledger._integer(value[group][key],1,today): return false
			if group=="removed" and (key.begins_with("farm|") or value.burnt.has(key)): return false
			if group=="burnt" and key.begins_with("farm|") and (_cleared(s).has(key.substr(5)) or s.clearing.damage.has(key.substr(5))): return false
	for key in value.damage:
		if not value.burnt.has(key) or not Ledger._integer(value.damage[key],1,int(ClearMap.BURNT_TREE.durability)-1): return false
	return true
## Burnt trees for the view: settled ones plus storm hours that have passed since.
func _lightning_projection(s: Dictionary, clock) -> Dictionary:
	# 只有雷雨天推算时会改 s（烧掉的树清掉伤痕），其余天不改，不必整份复制（2026-11-14 卡顿修复）。
	var settled=_lightning_after(s.duplicate(true) if str(clock.snapshot().weather)=="storm" else s,clock,int(clock.snapshot().minute))
	var state=settled if not settled.is_empty() else s.get("lightning",{})
	return {"burnt":state.get("burnt",{}).duplicate(),"damage":state.get("damage",{}).duplicate(),"removed":state.get("removed",{}).duplicate()}
func tree_place(key: String) -> Dictionary: return _tree_place(key)
## 档案 §17 season orders: optional save field {"<year>:<season>": {order, delivered:{item:n}, completed_day}}.
## The order is fixed per save and season; unfinished orders of past seasons stay as a record.
func _order_key(clock) -> String:
	var calendar=clock.calendar()
	return "%d:%s" % [int(calendar.year),calendar.season]
func _season_order(key: String, identity: String = "") -> Dictionary:
	var season=key.get_slice(":",1); var options=Config.SEASON_ORDERS.get(season,[])
	if options.is_empty(): return {}
	return options[int(("%s|season_order|%s" % [_save_id if identity=="" else identity,key]).sha256_text().substr(0,8).hex_to_int())%options.size()]
func _order_reward(order: Dictionary) -> Dictionary:
	var reward={"money":int(order.money)}
	if not order.reward.is_empty():
		reward["items"]=[]
		for id in order.reward: reward.items.append({"id":id,"quantity":int(order.reward[id]),"quality":0})
	return reward
func _orders_completed(s: Dictionary) -> int:
	var count=0
	for key in s.get("season_orders",{}):
		if int(s.season_orders[key].get("completed_day",0))>0: count+=1
	return count
func _valid_season_orders(value: Variant, clock, identity: String = "") -> bool:
	if not _is_clear_farm() or not value is Dictionary: return false
	var today=int(clock.snapshot().day); var current=_order_key(clock)
	for key in value:
		var entry=value[key]
		if not key is String or key.get_slice_count(":")!=2 or not key.get_slice(":",0).is_valid_int() or int(key.get_slice(":",0))<1 or int(key.get_slice(":",0))>int(clock.calendar().year): return false
		if int(key.get_slice(":",0))==int(clock.calendar().year) and Clock.SEASONS.find(key.get_slice(":",1))>Clock.SEASONS.find(clock.calendar().season): return false
		var order=_season_order(key,identity)
		if order.is_empty() or not entry is Dictionary or entry.size()!=3 or entry.get("order")!=order.id or not entry.get("delivered") is Dictionary or not Ledger._integer(entry.get("completed_day"),0,today): return false
		var done=true
		for item in entry.delivered:
			if not item is String or not order.items.has(item) or not Ledger._integer(entry.delivered[item],1,int(order.items[item])): return false
		for item in order.items:
			if int(entry.delivered.get(item,0))<int(order.items[item]): done=false
		if done!=(int(entry.completed_day)>0): return false
	return true
func season_order_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var d=_domains_for_tick()
	if not d.ok: return {}
	var key=_order_key(d.clock); var order=_season_order(key)
	var entry=_sfield("season_orders",{}).get(key,{"delivered":{},"completed_day":0}); var items=[]
	for item in order.items:
		items.append({"id":item,"name":Config.item_name(item),"required":int(order.items[item]),"delivered":int(entry.delivered.get(item,0)),"owned":_quantity(item)})
	return {"key":key,"id":order.id,"name":order.name,"client":order.client,"items":items,"completed":int(entry.completed_day)>0,"reward":_order_reward(order),"stamina":int(order.stamina),"completed_count":_orders_completed(_snapshot())}
## 档案 §17 博物笔记: optional save field {donated:{item:day}, claimed:{chapter:day}}; absent = nothing donated.
func _naturalist(s: Dictionary) -> Dictionary:
	var notes=s.get("naturalist",{})
	return {"donated":notes.get("donated",{}).duplicate(),"claimed":notes.get("claimed",{}).duplicate()}
func _naturalist_chapter(item: String) -> String:
	for chapter in Config.NATURALIST_CHAPTERS:
		if item in Config.NATURALIST_CHAPTERS[chapter].items: return chapter
	return ""
func _naturalist_reward(chapter: String) -> Dictionary:
	var row=Config.NATURALIST_CHAPTERS[chapter]; var reward={}
	if int(row.money)>0: reward["money"]=int(row.money)
	if not row.reward.is_empty():
		reward["items"]=[]
		for id in row.reward: reward.items.append({"id":id,"quantity":int(row.reward[id]),"quality":0})
	return reward
func _valid_naturalist(value: Variant, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=2 or not value.get("donated") is Dictionary or not value.get("claimed") is Dictionary: return false
	for item in value.donated:
		if not item is String or _naturalist_chapter(item).is_empty() or not Ledger._integer(value.donated[item],1,today): return false
	for chapter in value.claimed:
		if not chapter is String or not Config.NATURALIST_CHAPTERS.has(chapter) or not Ledger._integer(value.claimed[chapter],1,today): return false
		for item in Config.NATURALIST_CHAPTERS[chapter].items:
			if not value.donated.has(item) or int(value.donated[item])>int(value.claimed[chapter]): return false
	return true
## 新家具装饰在木工坊的上架批次（2026-11-10，docs/gameplay/新家具装饰上架.md；规则写在物品表各件的 unlock）：
## start 开局；house:N 房屋到 N 级；letter:编号 读过这封目录信（好感套，2026-11-10）；heart:名字|名字:N 其中一人好感到 N 心；season:季 只在这季卖；festival:季 参加过这季的节日。
func _decor_open(item: String, d: Dictionary, s: Dictionary) -> bool:
	return decor_rule_open(str(Config.DECOR.get(item,{}).get("unlock","start")),int(d.production.snapshot().house),
		func(name: String) -> int:
			var id=Village.id_by_name(name)
			return int(d.social.status(id).get("stars",0)) if id!="" else 0,
		str(d.clock.calendar().season),s.get("festival_album",{}),s.get("letters",{}))
## stars：名字 → 心数；album：参加过的节日（festival_album，键是节日编号）；letters：读过的信（编号 → 哪天读的）。
static func decor_rule_open(rule: String, house: int, stars: Callable, season: String, album: Dictionary, letters: Dictionary = {}) -> bool:
	var arg=rule.get_slice(":",1)
	match rule.get_slice(":",0):
		"start": return true
		"letter": return letters.has(arg)
		"house": return house>=int(arg)
		"heart":
			for name in arg.split("|"):
				if int(stars.call(name))>=int(rule.get_slice(":",2)): return true
		"season": return season==arg
		"festival":
			var fests: Dictionary=Village.config().get("festivals",{})
			for fid in album:
				if str(fests.get(fid,{}).get("season",""))==arg: return true
	return false
## 木工坊货架用：带上架批次的新家具装饰 → 现在上没上架。
func decor_shelf() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var d=_domains_for_tick()
	if not d.get("ok",false): return {}
	var s=_state_ro(); var out={}
	for id in Config.DECOR:
		if Config.DECOR[id].has("unlock"): out[id]=_decor_open(id,d,s)
	return out
## Unlock ids earned from claimed chapters (shop gates such as winter_seeds).
## 店里的解锁：博物笔记给的（冬季种子），加上钓鱼技能等级（fishing_lv1～10，钓竿按等级卖）。
func _shop_unlocks() -> Array:
	var out=_naturalist_unlocks({"naturalist":_sfield("naturalist",{})})
	# 钓鱼等级读按账本缓存的校验结果（2026-11-09 卡顿修复：原来每次都把整份存档完整校验一遍，商店视图每刷新一次就要 90 多毫秒）。
	# 命令里各域已被这条命令拿走（_take_tick_domains），再要 _domains_for_tick() 会整份重建一遍（约 40 毫秒，买、卖、出货、
	# 买动物每条都中招）；这里只读钓鱼等级和滨野庄吉的心数，动作之前都没改，直接读拿走的那份（2026-11-15 买卖卡顿修复）。
	var d=_taken_domains.d if ledger!=null and int(_taken_domains.get("ledger",-1))==ledger.get_instance_id() else _domains_for_tick()
	var level=_skill_level(d,"fishing") if d.get("ok",false) else 0
	for lv in range(1,level+1): out.append("fishing_lv%d" % lv)
	# 滨野家的秘方饵（2026-11-12）：滨野庄吉 4 心以后渔具摊才卖。
	var hamano=Village.id_by_name("滨野庄吉")
	if d.get("ok",false) and hamano!="" and int(d.social.status(hamano).get("stars",0))>=4: out.append("hamano_heart_4")
	return out
func _naturalist_unlocks(s: Dictionary) -> Array:
	var out=[]
	for chapter in s.get("naturalist",{}).get("claimed",{}):
		var unlock=str(Config.NATURALIST_CHAPTERS.get(chapter,{}).get("unlock",""))
		if unlock!="": out.append(unlock)
	out.sort()
	return out
func naturalist_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var s=_snapshot(); var notes=_naturalist(s); var rows=[]
	for chapter in Config.NATURALIST_CHAPTERS:
		var row=Config.NATURALIST_CHAPTERS[chapter]; var items=[]; var complete=true
		for item in row.items:
			var donated=notes.donated.has(item); complete=complete and donated
			items.append({"id":item,"name":Config.item_name(item),"donated":donated,"owned":_quantity(item)})
		rows.append({"id":chapter,"name":row.name,"items":items,"claimed":notes.claimed.has(chapter),"ready":complete and not notes.claimed.has(chapter),"reward":_naturalist_reward(chapter),"unlock":row.unlock})
	return {"chapters":rows,"unlocks":_naturalist_unlocks(s)}
## 图鉴（2026-11-12，docs/gameplay/图鉴.md）：拿到过的物品（运行编号 → true），只读。
func codex_known_items() -> Dictionary:
	if ledger==null: return {}
	return _sfield("acquisition_history",{}).get("known_items",{}).duplicate()
func fish_book_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	# 2026-11-13 卡顿修复：只要进度里的图鉴，不再复制整份界面数据（约 13 毫秒）。
	var pv=_progress_view_now()
	var s=_state_ro(); var v={"progression":_progression_view(pv)} if not pv.is_empty() else view(); var count=v.progression.catalog.filter(func(entry): return entry.category=="fish").size()
	var claimed=s.get("fish_rewards",{}); var rows=[]
	var rod_max=_next_rod()==""
	for milestone in FISH_BOOK_REWARDS:
		rows.append({"id":milestone,"species":_fish_needed(milestone),"claimed":claimed.has(milestone),"ready":(count>=_fish_needed(milestone) if milestone!="jingzhe" else v.progression.catalog.any(func(entry): return str(entry.get("id",""))==ItemNames.id("惊蛰鲤",""))) and not claimed.has(milestone) and (milestone!="9" or not rod_max)})
	return {"count":count,"total":_fish_total(),"rows":rows,"rod_max":rod_max}

func daily_fish_hint() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var c := _light_clock()
	var weather := WeatherCalendar.weather_on(WeatherCalendar.seed_for(_save_id),int(c.day))
	return FarmFishing.pond_fish_hint(int(c.day),int(c.minute),str(c.season),weather,_save_id)
## 节日（2026-11-07 用户：旧的花舞节、斗虫大会、丰收祭、冬星夜、萤火虫祭换成原件 V1.4 的 10 场年度节日，日期和时间是原件的候选）：
## 全员 56 人开场时站到会场的固定位置（config/villagers.json 的 festivals）。玩法只有夏斗虫大会（原斗虫大会的对战）和
## 秋丰收祭（原丰收祭的参展）两场接上了，其余八场 2026-11-07 起是简单版小游戏（festival_games.gd，命令 festival_point、festival_game）；花舞节送种子、冬星夜全员加好感随旧节日删了。
const FESTIVAL_REACH=90.0
const FESTIVAL_GAMES={"bug_cup":"8 人签、三轮单败，每轮对手派 3 只；冠军 2500G、亚军 1200G、并列第三 600G","harvest":"选一件作物参展（不交出）：品质 ×20 + 这一季收的 20 + 自己种的 20，满分 100；只评成绩和名次，不发奖金"}
## 秋钓鱼大会限时 480 活动秒：开发定（用户 2026-11-09 授权）；只记到时前在会场地图钓到的鱼。
## 秋钓鱼大会（原件 02 节日策划第 3 节）：每条鱼按这种鱼的最小、最大尺寸换成 S=round(100×(尺寸-最小)/(最大-最小))，取最高三条相加（2026-11-07 起，原来按条数）。
func _festival_fish_score(species: String, size_cm: int) -> int:
	var span: Array=FarmFishing.ecology().species.get(species,{}).get("source_size_cm_range",[0,0])
	var lo=float(span[0]); var hi=float(span[1])
	return int(round(100.0*clampf((float(size_cm)-lo)/(hi-lo),0.0,1.0))) if hi>lo else 0
func _festival_fish(s: Dictionary, clock, score: int) -> void:
	var fest=_festival_today(clock)
	if fest.is_empty() or FestivalGames.game_of(str(fest.festival_id))!="fishing" or _area!=str(fest.area): return
	var fkey=FestivalGames.key(str(fest.festival_id),int(clock.snapshot().day))
	var games: Dictionary=s.get("festival_games",{}).duplicate(true)
	var rec: Dictionary=games.get(fkey,{})
	if not rec.has("started") or rec.get("done",false) or FestivalGames.fishing_elapsed(rec,int(clock.snapshot().minute))>=FestivalGames.FISHING_SECONDS or rec.get("fish",[]).size()>=50: return
	rec.fish=rec.get("fish",[])+[clampi(score,0,100)]
	games[fkey]=rec; s.festival_games=games
## 工艺展自制分只认成功提交的同物品、同品质制作记录；不从购买或旧档无来源的库存补造。
func _festival_record_crafted(s: Dictionary, action: String, reward: Dictionary) -> void:
	if not action in ["craft","cook","machine_collect"]: return
	var made: Dictionary=s.get("festival_crafted",{}).duplicate(true)
	for item in reward.get("items",[]):
		var id=str(item.id)
		if not str(Economy.item_metadata(id).get("category","")) in ["food","processed_good"]: continue
		var quality=str(int(item.get("quality",0)))
		if not made.has(id): made[id]={}
		made[id][quality]=true
	if not made.is_empty(): s.festival_crafted=made
## 纪念页和印记（2026-11-09 节日逐年变化，原件各场第 7 节）：第一次有效参加记纪念页，各档印记第一次达到时记，以后不再发；
## 结果里给 album（这次新得的），界面据此提示。
func _festival_album_add(s: Dictionary, fid: String, day: int, page: bool, marks: Array, result: Dictionary) -> void:
	var added=FestivalYears.album_add(s.get("festival_album",{}),fid,FestivalYears.year_of(day),page,marks)
	if added.album.is_empty(): return
	s.festival_album=added.album
	if added.page_new or not added.new_marks.is_empty():
		result["album"]={"festival_id":fid,"page_new":added.page_new,"new_marks":added.new_marks.map(FestivalYears.mark_name)}
## 丰收祭的收获来源（2026-11-10，原件第 3 节“自种来源可验证”）：每次收获成功记下这种作物、这档品质最近一次收获的日子；
## 买来的、旧档里没有记录的库存不补造。
func _festival_record_harvested(s: Dictionary, action: String, reward: Dictionary, day: int) -> void:
	if action!="harvest": return
	var grown: Dictionary=s.get("festival_harvested",{}).duplicate(true)
	for item in reward.get("items",[]):
		var id=str(item.id)
		if not Config.crops().has(id): continue
		if not grown.has(id): grown[id]={}
		grown[id][str(int(item.get("quality",0)))]=day
	if not grown.is_empty(): s.festival_harvested=grown
	# 第一次收获作物的日子（2026-11-12，开局与玩法解锁：第二天松原莉央来信教做菜）
	if not grown.is_empty() and not s.has("first_harvest_day"): s.first_harvest_day=day
## 第一次收获的日子：存档里记了就用；旧档没记的取收获来源里最早的那天；没收获过为 0。
func _first_harvest_day(s: Dictionary) -> int:
	if s.has("first_harvest_day"): return int(s.first_harvest_day)
	var first := 0
	for id in s.get("festival_harvested",{}):
		for q in s.festival_harvested[id]:
			var d := int(s.festival_harvested[id][q])
			if first==0 or d<first: first=d
	return first
func _valid_festival_harvested(value: Variant) -> bool:
	if not value is Dictionary or value.size()>Config.crops().size(): return false
	for id in value:
		if not id is String or not Config.crops().has(id) or not value[id] is Dictionary or value[id].size()>4: return false
		for quality in value[id]:
			if not quality in ["0","1","2","3"] or not Ledger._integer(value[id][quality],1,1000000): return false
	return true
## 送过的礼物（2026-11-11）：村民编号 → {物品编号: 第一次送的日子}。物品不核对是否还在物品表里（换表后旧档照样读，查看时跳过）。
func _valid_gift_log(value: Variant) -> bool:
	if not value is Dictionary or value.size()>Village.ids().size(): return false
	for id in value:
		if not id is String or not id in Village.ids() or not value[id] is Dictionary or value[id].size()>2000: return false
		for item in value[id]:
			if not item is String or not Ledger._integer(value[id][item],1,1000000): return false
	return true
func _valid_festival_crafted(value: Variant) -> bool:
	if not value is Dictionary or value.size()>Config.items().size(): return false
	for id in value:
		if not id is String or not Config.has_item(id) or not value[id] is Dictionary or value[id].size()>4: return false
		for quality in value[id]:
			if not quality in ["0","1","2","3"] or not value[id][quality] is bool or not value[id][quality]: return false
	return true
## 现在是这场节日的第几个时段（从 0 起）。
func _festival_phase_index(clock, id: String) -> int:
	var phases=_festival_phases(id,int(clock.snapshot().day)); var minute=int(clock.snapshot().minute); var at=0
	for i in phases.size():
		if minute>=int(phases[i].from): at=i
	return at
func _festival_today(clock) -> Dictionary:
	var calendar=clock.calendar()
	var id=_festival_id(calendar,int(clock.snapshot().day))
	if id=="": return {}
	var f=Village.festival(id); var phases=_festival_phases(id,int(clock.snapshot().day))
	var minute=int(clock.snapshot().minute); var now=phases[0]
	for ph in phases:
		if minute>=int(ph.from): now=ph
	var game=str(f.get("game",""))
	var areas:=[]  # 这一时段有村民的所有图（节日专用地图可以有几张，2026-11-09），界面在这些图都放节日曲
	for p in now.get("positions",{}).values():
		if not str(p[0]) in areas: areas.append(str(p[0]))
	return {"id":game if game!="" else id,"festival_id":id,"areas":areas,"name":str(f.name),"game":game,"reward":str(FESTIVAL_GAMES.get(game,FestivalGames.RULES.get(FestivalGames.game_of(id),""))),
		"open":minute>=int(phases[0].from) and minute<int(phases[-1].to),"from":int(phases[0].from),"to":int(phases[-1].to),"available":true,"cutoff":FestivalYears.cutoff_minute(id),
		"area":str(now.center[0]),"center":[float(now.center[1]),float(now.center[2])]}
## 这场节日的玩法：八场小游戏照 FestivalGames.GAMES，丰收祭、斗虫大会是 harvest、bug_cup。
func _festival_game(fest: Dictionary) -> String:
	var game=FestivalGames.game_of(str(fest.get("festival_id","")))
	return game if game!="" else str(fest.get("game",""))

func _stamp_event(s: Dictionary, fest: Dictionary, day: int, minute: int, action: String, args: Dictionary, result: Dictionary) -> Dictionary:
	var key := FestivalGames.key(FestivalGames.STAMP_RALLY,day)
	var games: Dictionary=s.get("festival_games",{}).duplicate(true)
	var record: Dictionary=games.get(key,{})
	var practice: Dictionary=record.get("practice",{})
	var practicing := not practice.is_empty()
	var attempt := practice if practicing else record
	if action=="festival_game":
		if not _at_festival(fest): return _fail("festival_out_of_reach")
		if attempt.get("done",false): return _fail("festival_joined")
		var done := FestivalGames.finish("stamps",args.result,{"record":attempt,"minute":minute,"practice":practicing})
		if not done.ok: return done
		if practicing:
			record.erase("practice")
		else:
			record=done.record
			record.done=true
			_festival_album_add(s,FestivalGames.STAMP_RALLY,day,true,FestivalYears.marks_for("stamps",record),result)
			var days: Array=s.get("festivals",[]).duplicate()
			if not days.has(day): days.append(day)
			s.festivals=days
		result.festival={"id":FestivalGames.STAMP_RALLY,"name":str(fest.name),"game":"stamps","text":str(done.text),"record":done.record.duplicate(true),"practice":practicing}
	else:
		var point := str(args.point)
		if point in ["register","start","practice","abandon"]:
			if not _at_festival(fest): return _fail("festival_out_of_reach")
			if point=="abandon":
				if practicing: record.erase("practice")
				elif not record.get("done",false): record={}
				else: return _fail("festival_joined")
			else:
				if FestivalGames.stamp_active(attempt): return _fail("contest_started")
				if point=="practice":
					record.practice={"started":minute,"elapsed_seconds":0.0}
				else:
					if record.get("done",false): return _fail("festival_joined")
					if not _festival_registration_open(s,fest,minute,day): return _fail("festival_registration_closed")
					if point=="register": record.registered=true
					elif record.get("registered",false):
						record.started=minute
						record.elapsed_seconds=0.0
					else: return _fail("stamp_register_required")
		else:
			if FestivalGames.point_near("stamps",_area,player_position)!=point: return _fail("point_out_of_reach")
			if not FestivalGames.stamp_active(attempt): return _fail("festival_joined" if attempt.get("done",false) else "stamp_register_required")
			var stamps: Array=attempt.get("stamps",[])
			if point in stamps: return _fail("stamp_already")
			attempt.stamps=stamps+[point]
		result.festival_point={"game":"stamps","point":point}
	if record.is_empty(): games.erase(key)
	else: games[key]=record
	s.festival_games=games
	return {"ok":true}

## 报名截止（2026-11-10 主管定，照原件候选）：截止后没开始参加的不能再报，开始了的能做完；斗虫大会按今年检录过（排了签表）算开始。
func _festival_registration_open(s: Dictionary, fest: Dictionary, minute: int, day: int) -> bool:
	var cutoff=int(fest.get("cutoff",-1))
	if cutoff<0 or minute<cutoff: return true
	if str(fest.get("id",""))=="bug_cup": return int(s.get("dojo",{}).get("cup",{}).get("year",-1))==FestivalYears.year_of(day)
	return FestivalGames.started(_festival_game(fest),s.get("festival_games",{}).get(FestivalGames.key(str(fest.festival_id),day),{}))
## 今天节日上展着的那一份（丰收祭、冬展，交了到散场锁定），没有为 {}。
func _festival_exhibit_held(s: Dictionary, clock) -> Dictionary:
	var fest=_festival_today(clock)
	if fest.is_empty() or int(clock.snapshot().minute)>=int(fest.to) or not _festival_game(fest) in FestivalGames.EXHIBIT_GAMES: return {}
	var rec: Dictionary=s.get("festival_games",{}).get(FestivalGames.key(str(fest.festival_id),int(clock.snapshot().day)),{})
	return rec if rec.has("item_id") else {}
## 走进这张图时有没有该演的好感剧情（界面换图、进屋、早上醒来时问一次；不改存档）。有就给 event_id。
func story_due() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var d=_domains_for_tick()
	if not d.ok: return {}
	var id=_story_due(d.clock,d.social)
	return {} if id=="" else {"event_id":id}
## 演剧情时“如果看过某段”的句子用。
func story_seen(event_id: String) -> bool:
	return HeartEvents.seen(event_id,_sfield("social",{}).get("npcs",{}))

func story_partner_matches(condition: Dictionary) -> bool:
	var npcs: Dictionary = _sfield("social",{}).get("npcs",{})
	var partner: Dictionary = npcs.get(condition.get("partner",""),{})
	return partner.has("relationship") and partner.relationship in condition.get("state",[])

## 锁着门的屋子里有没有此刻该演的好感剧情（2026-11-07：放学后的教室、打烊后的店这类剧情，对方在等你，门为你开着）。
func _story_due_in(area: String) -> String:
	if ledger==null: return ""
	var d=_domains_for_tick()
	return _story_due(d.clock,d.social,area) if d.ok else ""
func _story_due(clock,social,area: String="") -> String:
	var current=clock.snapshot(); var calendar=clock.calendar()
	var c={"day":int(current.day),"minute":int(current.minute),"season":calendar.season,"weather":current.weather,"festival":_festival_id(calendar,int(current.day))}
	var rest={}
	for id in Village.ids(): rest[id]=Village.person(id).get("rest",[])
	return HeartEvents.due(area if area!="" else _area,c,social.snapshot().npcs,rest)
func _festival_id(calendar: Dictionary, day: int = 0, s: Dictionary = {}) -> String:
	if not _is_clear_farm(): return ""
	# 联合祭典那天从按天缓存的村民事实里取（不为这个每次复制存档）。
	if day>0 and int(_village_facts(day).get("joint",-1))==day: return MainStory.JOINT
	return Village.festival_on(str(calendar.season),int(calendar.day))
## 这场节日这次的时段和会场：惊蛰宫完全修好（11 处）后有几场换会场，天镜湖打通前钓鱼大会在汐见港码头。
## day：今天（2026-11-09 节日逐年变化，B、C 年小节目展台旁的站位；不给就按第 1 年）。
func _festival_phases(id: String, day: int = 0) -> Array:
	var s=_snapshot() if ledger!=null else {}
	var repaired=_repaired_regions(s,1000000)
	return Village.festival_phases(id,repaired.size(),World.unlocked_maps(s.get("gates",[])),FestivalYears.variant_of_day(day) if day>0 else "A")
## 人在不在今天节日的会场（这一时段的会场中心附近）。
func _at_festival(today: Dictionary) -> bool:
	return not today.is_empty() and _area==str(today.area) and player_position.distance_to(Vector2(today.center[0],today.center[1]))<=FESTIVAL_REACH
## 修好了的惊蛰宫各处（修好当天不算，第二天起村民日程跟着变）。
## 2026-11-07 修：原来直接读 s.progression.regions，可修复记录其实在进度核心的视图里（s.progression 是核心的存档），一直读到空的，
## 修复阶段的村民日程、节日换会场都没生效；改成从核心视图读（_progress_regions，带缓存）。
func _repaired_regions(s: Dictionary, today: int) -> Array:
	var regions=_progress_regions(s)
	var out=[]
	for id in regions:
		if int(regions[id])<today: out.append(str(id))
	out.sort()
	return out
## Mailbox letters for the current save (档案 §20); read ones are recorded with their reading day.
## 村民生日开发定（用户 2026-11-09 授权，tools/data/villager_gifts.py），生日前一天村务所来信。
var _birthdays_cache={}
func _birthday_letters() -> Dictionary:
	if _birthdays_cache.is_empty():
		for id in Village.ids():
			if Village.person(id).has("birthday"): _birthdays_cache[id]=[int(Village.person(id).birthday),Village.name_of(id)]
	return _birthdays_cache
func _letters_delivered(s: Dictionary, d: Dictionary, day: int) -> Array:
	var stars={}
	for id in Village.ids(): stars[id]=int(d.social.status(id).get("stars",0))
	# 生日前一天村务所来信提醒（档案 §20；生日 2026-11-07 开发侧暂定）。
	# 成就谢礼信（2026-11-09）：达成后第二天村务所寄来。
	# 节日预告信写的会场（2026-11-10）：按寄信那天早上修好了几处、打通了哪些图算（2026-11-18 补 gate_days；旧档没记日子的按早就打通算）。
	var gates_now: Array=s.get("gates",[])
	var gate_days: Dictionary=s.get("gate_days",{})
	var regions_now: Dictionary=_progress_regions(s)
	var repaired_days: Array=regions_now.values()  # 只读一次进度，下面每封信只数日子
	var venue_state=func(on: int) -> Array:
		var opened_on: Array=[]
		for g in gates_now:
			if int(gate_days.get(g,0))<on: opened_on.append(g)
		return [repaired_days.filter(func(v): return int(v)<on).size(),World.unlocked_maps(opened_on)]
	var harvest_day=_first_harvest_day(s)
	var events={"first_harvest":harvest_day+1} if harvest_day>0 else {}
	# 参道修好的第二天久世守一来信，附拜殿要的水晶（2026-11-13 试玩：水晶挖不到又没人提）
	if int(regions_now.get("ruin_02",0))>0: events["ruin_02_restored"]=int(regions_now.ruin_02)+1
	# 拿到网的那天（第 2 天的领网信用，2026-11-13）：见面礼、捉虫套件记的日子；都没有但背包里有网的是老存档开局自带，算第 1 天。
	var net_day=int(s.get("npc_gifts",{}).get("ahu_welcome",0))
	if net_day==0 and s.has("insect_kit"): net_day=int(s.insect_kit)
	if net_day==0 and _quantity("net")>0: net_day=1
	var out=Letters.delivered(day,{"events":events,"net_day":net_day,"read":s.get("letters",{}),"stars":stars,"achievements":s.get("achievements",{}),"venue_state":venue_state},_birthday_letters())
	# 配偶送礼（档案：配偶偶尔送礼物；开发定，用户 2026-11-09 授权）：婚后早上大约每 7 天一次，配偶在桌上留一样东西
	#（每人按营生和喜好定的几样里挑，config/villagers.json 的 spouse_gifts），放在信箱里领。
	var rel=s.get("mail",{}).get("rel",{})
	var every=maxi(1,int(Village.gift_rules().get("spouse_gift_every",7)))
	for npc in rel:
		if not rel[npc] is Array or rel[npc].size()<2 or str(rel[npc][0])!="married" or not npc in Village.ids(): continue
		var items: Array=Village.spouse_gift_items(str(npc))
		if items.is_empty(): continue
		for on in range(int(rel[npc][1])+1,day+1):
			var roll=_spouse_gift_roll(npc,on)
			if roll%every!=0: continue
			var item=str(items[(roll/every)%items.size()])
			out.append({"id":"spouse_gift_%d" % on,"day":on,"sender":Village.name_of(str(npc)),"title":"给你留了点东西","body":"%s放在桌上了，记得拿。" % Village.item_name(item),"signoff":Village.name_of(str(npc)),"attachments":{item:1}})
	# 节日纪念品（2026-11-10，开发定·暂定）：春、夏、秋每年头一场做完小游戏的节日，第二天村务所寄来这季的纪念装饰（D25～D27），
	# 背包满了照邮件回执记在待领里。从 festival_games 的记录（“节日编号:第几年”，done）算，不另记存档。
	var firsts={}
	var games=s.get("festival_games",{})
	if games is Dictionary:
		for key in games:
			if not games[key] is Dictionary or not games[key].get("done",false): continue
			var f: Dictionary=Village.festival(str(key).get_slice(":",0))
			var season_at=["spring","summer","autumn","winter"].find(str(f.get("season","")))
			if f.is_empty() or season_at<0: continue
			var year=int(str(key).get_slice(":",1))
			var on=(year-1)*112+season_at*28+int(f.day)
			var slot="%s_y%d" % [str(f.season),year]
			if not firsts.has(slot) or on<int(firsts[slot][0]): firsts[slot]=[on,str(f.name),str(key).get_slice(":",0)]
	var slots=firsts.keys(); slots.sort()
	for slot in slots:
		var prize=Config.festival_prize(str(slot).get_slice("_",0))
		if prize=="" or int(firsts[slot][0])+1>day: continue
		# 春山巡游盖章赛仍使用主持的 SPR14（领奖时机）。
		var prize_line=FestivalYears.host_line(str(firsts[slot][2]),"prize")
		var text := FestivalYears.letter_text("festival_prize_%s_y{year}" % str(slot).get_slice("_",0))
		out.append({"id":"festival_prize_"+str(slot),"day":int(firsts[slot][0])+1,"sender":"村务所","title":text.subject,
			"body":prize_line if prize_line!="" else str(text.body).format({"festival_name":firsts[slot][1]}),
			"signoff":Village.name_of(FestivalGames.STAMP_HOST) if prize_line!="" else text.signoff,"attachments":{prize:1}})
	# 村民来信（2026-11-07，runtime/npc_mail.gd）：日结时放进存档 mail.box 的，按寄到的日子排在后面。
	var box: Dictionary=s.get("mail",{}).get("box",{})
	var previous := _previous_rescue(s)
	if not previous.is_empty():
		box=box.duplicate()
		box[previous.id]=previous.day
	var rows=[]
	for inst in box: rows.append([int(box[inst]),str(inst)])
	rows.sort()
	for row in rows:
		var l=NpcMail.letter(row[1])
		if l.is_empty(): continue
		var entry := NpcMail.view(row[1],row[0],Village.name_of(l.npc) if l.npc in Village.ids() else {"office":"村务所","clinic":"诊所"}.get(str(l.npc),str(l.signoff)))
		var saved: Dictionary = previous.details if previous.get("id")==row[1] else s.get("mail",{}).get("details",{}).get(row[1],{})
		entry.body=str(entry.body).format(saved)
		if l.has("pool"):
			var draw: Dictionary=s.mail.draws[row[1]]
			entry.attachments[draw.item]=int(entry.attachments.get(draw.item,0))+int(draw.quantity)
		entry.priority=NpcMail.priority(l)
		out.append(entry)
	for entry in out:
		if entry.has("priority"): continue
		var key := Letters.template_key(str(entry.id))
		var replacement: Dictionary=NpcMail.system_template(key)
		if not replacement.is_empty() and (not s.get("letters",{}).has(entry.id) or s.get("mail",{}).get("editions",{}).has(entry.id)):
			var tokens: Dictionary={"name":Village.name_of(str(entry.id).trim_prefix("birthday_").rsplit("_y",true,1)[0])} if key=="birthday" else {}
			entry.title=str(replacement.subject).format(tokens)
			entry.body=str(replacement.body).format(tokens)
			entry.signoff=replacement.signoff
			# 村务所、诊所寄的信，寄件人显示机构名，落款另行显示（2026-11-22 新稿）。
			entry.sender=Village.name_of(replacement.npc) if replacement.npc in Village.ids() else {"office":"村务所","clinic":"诊所"}.get(str(replacement.npc),str(replacement.signoff))
			entry.edition=replacement.id
		entry.priority=int(replacement.get("priority",NpcMail.system_priority(key)))
	out.sort_custom(func(a,b): return int(a.day)<int(b.day) if int(a.day)!=int(b.day) else int(a.priority)<int(b.priority))
	return out
## 第一次接下这位村民的心愿（2026-11-22 村民新稿 wish_tip.json 的 first_accept）：结果里带上本人这一句，界面在提示栏说。
func _first_accept(s: Dictionary, npc_id: String, result: Dictionary) -> void:
	if s.get("mail",{}).get("accepted",{}).keys().any(func(k): return str(k).begins_with(npc_id+":")): return
	var line := str(Village.person(npc_id).get("first_accept",""))
	if line!="": result["first_accept"]=line
## 写入命令候选，提交失败不会留下收信或首次达标记录。
func _mail_mark(s: Dictionary, group: String, key: String, day: int) -> void:
	var mail: Dictionary = s.get("mail",{}).duplicate()
	var marks: Dictionary = mail.get(group,{}).duplicate()
	if marks.has(key): return
	marks[key] = day
	mail[group] = marks
	s.mail = mail


func _previous_rescue(s: Dictionary) -> Dictionary:
	var report: Dictionary = s.get("last_day_end",{})
	if not report.get("reason","") in ["faint","timeout"]: return {}
	var day := int(report.next_day)
	var mail: Dictionary = s.get("mail",{})
	if mail.get("box",{}).keys().any(func(id): return int(mail.box[id])==day and NpcMail.letter(id).get("kind")=="rescue"): return {}
	var accident := _rescue_details(report)
	var best := NpcMail.rescue_template(accident)
	if best.is_empty(): return {}
	return {"id":NpcMail.instance(best,{"day":day,"year":(day-1)/112+1}),"day":day,"details":accident}


func _rescue_details(report: Dictionary) -> Dictionary:
	var origin: Dictionary=report.get("origin",{})
	var area: String=origin.get("area","")
	var finder: String=origin.get("finder","")
	return {"area":area,"floor":int(origin.get("floor",0)),"finder":finder,"reason":report.reason,
		"place":str(World.AREAS.get(area,{}).get("name",{"old_mine":"九曲旧矿","mine":"试炼之窟"}.get(area,""))),
		"finder_name":Village.name_of(finder) if finder!="" else "",
		"fee":report.medical_fee,"losses":"、".join(report.losses.map(func(x): return str(x.name)+"×"+str(int(x.quantity)))) if not report.losses.is_empty() else "无",
		"hp":report.hp,"stamina":report.stamina}


func _mail_savings(s: Dictionary, balance: int, day: int) -> void:
	var thresholds: Array = RuleTables.story().letters.savings_thresholds
	for i in thresholds.size():
		if balance >= int(thresholds[i]) and not s.get("mail",{}).get("savings",{}).has(str(i+1)):
			_mail_mark(s,"savings",str(i+1),day)


func _mail_notices(s: Dictionary, d: Dictionary, day: int, mail: Dictionary, festival: String) -> Dictionary:
	var tools: Dictionary = d.production.snapshot().tools
	var house: int = d.production.snapshot().house
	var animals: Dictionary = d.livestock.snapshot()
	var gates: Array = s.get("gates",[])
	var regions: Dictionary = d.progression_view.get("regions",{})
	var bugs: Dictionary = d.insects.snapshot()
	var team: bool = bugs.get("bag",{}).get("ids",[]).any(func(id): return _can_fight(bugs.bugs[id]))
	var weather: String = d.clock.snapshot().weather
	var shop: Dictionary = Village.config().shops.laozhou_fishing
	var todo: Dictionary = s.get("guide",{}).get("todo",{})
	var available := {
		"seed_bag":s.has("seed_bag") and _main_state(s).seen.has("opening"),
		"mail_howto":day>=3, "wish_tip":not mail.get("accepted",{}).is_empty(),
		"kitchen_tip":mail.box.keys().any(func(id): return NpcMail.letter(id).get("kind")=="recipe"),
		"pet_adopt":day>=2 and animals.get("pet",{}).is_empty(),
		"old_mine":todo.has("old_mine") and not s.has("old_mine"),
		"insect_team":team or s.get("npc_gifts",{}).has("ahu_welcome"),
		"fish_shop_weather":festival=="" and not (day-1)%7 in shop.closed_weekdays.map(func(n): return int(n)) and shop.weather_closed and not weather in shop.open_weather,
		"museum_visit":_visited.has("museum_1f") or s.get("guide",{}).get("tip",{}).has("week_museum"),
		"tool_upgrade":tools.values().any(func(n): return int(n)>0),
		"tool_discount":_wish_unlocked(d,"tool_discount"),
		"gold_tools":_wish_unlocked(d,"gold_tools") and tools.values().any(func(n): return int(n)==2),
		"platinum_tools":int(s.get("mine",{}).get("deepest",0))>=60 and tools.values().any(func(n): return int(n)==3),
		"bait_rod":s.has("rod_bait_gift"), "old_barn":_barn_old(s) and todo.has("barn"),
		"barn_repaired":s.get("barn_repair",{}).has("repaired_day"),
		"first_animal":not animals.animals.is_empty(), "sheep":animals.get("sheep",false),
		"barn_expanded":d.livestock.capacity()>=12,
		"house_1":house==1,"house_2":house==2,"house_3":house==3,
		"house_lv2":house==1 and _wish_unlocked(d,"house_lv2"),"house_lv3":house==2 and _wish_unlocked(d,"house_lv3"),
		"greenhouse_key":"greenhouse_key" in _naturalist_unlocks(s) and not s.has("greenhouse"),
		"greenhouse_repaired":s.has("greenhouse"),"winter_seeds":"winter_seeds" in _naturalist_unlocks(s),
		"saturday_market":s.get("chronicle",{}).has("weather"),"village_discount":s.get("chronicle",{}).has("kinship"),
		"cedar_log":int(tools.get("axe",0))>=1 and not "cedar_log" in gates,
		"crater_rocks":int(tools.get("pickaxe",0))>=1 and not "crater_rocks" in gates,
		"boat_needed":"cedar_log" in gates and not s.has("boat"),"boat_repaired":s.has("boat"),
		"aoba_bridge":"aoba_bridge" in gates,"stream_door":"aoba_bridge" in gates and regions.has("ruin_08") and not "stream_door" in gates,
		"dojo_challenge":int(s.get("dojo",{}).get("rank",0))>=Dojo.CHALLENGE_OPEN_RANK,
		"dojo_arena":team and festival=="" and (day-1)%7==Dojo.ARENA_WEEKDAY,
		"spring_stock":day>112 and (day-1)%112==0}
	var notices := {}
	for key in available:
		if available[key]: notices[key] = ""
	for key in regions: notices[key] = ""
	for key in mail.get("milestones",{}): notices[key] = ""
	for key in mail.get("skills",{}):
		if int(mail.skills[key])!=day-1: continue
		var skill: String = key.get_slice(":",0)
		var level := int(key.get_slice(":",1))
		var names := []
		for rid in Config.production_readonly().recipes:
			var learn := Config.craft_learn(str(rid)).split(":")
			if learn.size()==3 and learn[0]=="skill" and Config.Catalog.SKILL_NAMES.get(learn[1],learn[1])==skill and int(learn[2])==level:
				var materials := []
				var cost: Dictionary = Config.production_readonly().recipes[rid].cost.get("items",{})
				for item in cost: materials.append("%s×%d" % [Village.item_name(item),int(cost[item])])
				names.append("%s（%s）" % [Village.item_name(rid),"、".join(materials)])
		if not names.is_empty(): notices["craft_recipe"] = "、".join(names) if not notices.has("craft_recipe") else str(notices.craft_recipe)+"、"+"、".join(names)
		if level in [5,10] and not d.progression_view.talents.has(key):
			var tag := "talent_%d" % level
			var choices := []
			for option in Config.TALENTS[skill][str(level)]: choices.append(Config.TALENT_NAMES[option][0])
			if not notices.has(tag): notices[tag]={"skills":[],"detail":""}
			notices[tag].skills.append(skill)
			notices[tag].detail+=str(Config.progression_display().skills[skill])+" "+"、".join(choices)+" "

	return notices


func _deliver_mail(s: Dictionary, d: Dictionary, day: int, rescue := {}, only_trigger := "") -> Dictionary:
	var mail: Dictionary = s.get("mail",{}).duplicate(true)
	for key in ["box","open","rel","details","draws"]:
		if not mail.has(key): mail[key]={}
	var village: Dictionary = d.village.snapshot()
	var npcs: Dictionary = d.social.snapshot().npcs
	var ctx := _village_context(d.clock,d.social)
	var f := {"seed":_save_id,"day":day,"year":(day-1)/112+1,"season":ctx.season,"weather":ctx.weather,"festival":ctx.festival,
		"gates":s.get("gates",[]),"npcs":npcs,"seen":village.stories.seen,"met":{},"hearts":ctx.stars,"away":[],"spouse_gifts":[],"rescue":rescue,
		"box":mail.box,"rel":mail.rel,"savings":mail.get("savings",{})}
	if only_trigger!="": f.only_trigger=only_trigger
	for id in Village.ids():
		f.met[id]=village.talks.get(id,{}).get("met",false)
		var n: Dictionary = npcs.get(id,{})
		var rel: String = n.get("relationship","single")
		if mail.rel.get(id,["single",0])[0]!=rel: mail.rel[id]=[rel,day]
		if rel=="married":
			var wedding := int(n.wedding_day)
			mail.rel[id]=[rel,wedding]
			if d.village.has_outing(id,ctx): f.away.append(id)
			if day>wedding and _spouse_gift_roll(id,day)%maxi(1,int(Village.gift_rules().get("spouse_gift_every",7)))==0: f.spouse_gifts.append(id)
	f.notices=_mail_notices(s,d,day,mail,ctx.festival)
	if not mail.has("notice_days"): mail.notice_days={}
	for trigger in f.notices:
		if not mail.notice_days.has(trigger): mail.notice_days[trigger]=day
	for inst in NpcMail.due(f):
		var l := NpcMail.letter(inst)
		mail.box[inst]=day
		if l.has("pool"):
			var draw: Dictionary=l.pool[NpcMail.pool_index(l,_save_id,day)]
			mail.draws[inst]={"item":draw.item,"quantity":int(draw.quantity)}
		if l.kind=="rescue": mail.details[inst]=rescue.duplicate(true)
		elif l.has("trigger"):
			var detail=f.notices.get(l.trigger,"")
			if detail is Dictionary: detail=detail.detail
			if str(detail)!="": mail.details[inst]={"detail":str(detail).strip_edges()}
		if l.kind=="recipe":
			var learned := _learn_mail_recipe(d,l.attachments)
			if not learned.ok: return learned
	if _first_harvest_day(s)==day-1 and day>1:
		var learned := _learn_mail_recipe(d,Letters.ATTACHMENTS.get(COOKING_LETTER,{}))
		if not learned.ok: return learned
	s.mail=mail
	return {"ok":true}


func _learn_mail_recipe(d: Dictionary, items: Dictionary) -> Dictionary:
	for page in items:
		if str(page).begins_with("recipe_"): return d.production.learn_delivered_recipe(str(page).trim_prefix("recipe_"))
	return {"ok":true}


func _spouse_gift_roll(npc: String, day: int) -> int:
	return ("%s|spouse_gift|%s|%d" % [_save_id,npc,day]).sha256_text().left(8).hex_to_int()

## 档案 §21: counters grow with each committed harvest, catch and dish; achievements unlock once.
## 期限内修完惊蛰宫（成就“如期修复”）：直接看命令手上的进度视图（2026-11-07 卡顿修复：原来要把进度记录编码两遍）。
func _on_time_from(d: Dictionary) -> int:
	var regions: Dictionary=d.get("progression_view",{}).get("regions",{})
	if regions.size()<11: return 0
	var last=0
	for id in regions: last=maxi(last,int(regions[id]))
	return 1 if last<=MainStory.DEADLINE else 0
## 全部虫种（成就“虫类大全”按当前虫子图鉴的全部算，2026-11-09；只取一次名单）。
static var _all_insects: Array=[]
func _achievement_facts(s: Dictionary, d: Dictionary) -> Dictionary:
	var stats=s.get("stats",{}); var stars=0; var lowest=-1; var day=int(d.clock.snapshot().day)
	for id in Village.ids():
		var st=int(d.social.status(id).get("stars",0))
		stars=maxi(stars,st); lowest=st if lowest<0 else mini(lowest,st)
	if _all_insects.is_empty(): _all_insects=InsectLife.species().keys()
	var known: Dictionary=s.get("acquisition_history",{}).get("known_insects",{})
	var fish_total=FarmFishing.MAP_IDS.size()
	return {"museum_all":1 if s.get("museum",{}).size()>=_museum_total() else 0,"grandpa_pages":Grandparents.pages_owned(_main_state(s).lore),"min_stars":maxi(lowest,0),"insects_all":1 if not _all_insects.is_empty() and _all_insects.all(func(n): return known.has(n)) else 0,
		"fish_all":1 if fish_total>0 and _fish_species_count(d.get("progression_view",{}).get("catalog",{}))>=fish_total else 0,"chronicle":s.get("chronicle",{}).size() if s.get("chronicle",{}) is Dictionary else 0,"on_time":_on_time_from(d),"harvested":int(stats.get("harvested",0)),"fish":int(stats.get("fish",0)),"cooked":int(stats.get("cooked",0)),"shipped":int(s.commerce.shipped_total),"max_stars":stars,"day":day,"notes":s.get("naturalist",{}).get("claimed",{}).size(),"orders":_orders_completed(s),"greenhouse":1 if s.has("greenhouse") else 0,"valley":1 if "aoba_bridge" in s.get("gates",[]) else 0,"bug_cup":1 if s.get("trainers_beaten",{}).has("bug_cup") else 0,"laojin":1 if s.get("trainers_beaten",{}).has("laojin") else 0,"trial":1 if s.get("trainers_beaten",{}).has("trial_100") else 0,"ancient":1 if s.insect_ecology.origins.values().any(func(o): return o.get("kind","")=="revived") else 0,"insect_species":s.get("acquisition_history",{}).get("known_insects",{}).size(),"battles_won":int(stats.get("battles_won",0)),"minerals":s.get("acquisition_history",{}).get("known_items",{}).keys().filter(func(id): return str(id).ends_with("_ore") or str(Economy.item_metadata(str(id)).get("category","")) in ["mineral","gem"]).size(),"altars":Config.ALTARS.filter(func(row): return _altar_done(s,row[0])).size(),"urgent":d.progression_view.get("quests",{}).values().filter(func(q): return q.get("claimed",false) and str(q.get("id","")).ends_with("_rush")).size()}
func _track_achievements(s: Dictionary, d: Dictionary, action: String, result: Dictionary, observation_kind: String) -> void:
	var stats=s.get("stats",{}).duplicate()
	if action=="harvest" and result.get("harvest") is Dictionary:
		stats.harvested=int(stats.get("harvested",0))+int(result.harvest.quantity)
		for more in result.get("swept",[]): stats.harvested=int(stats.harvested)+int(more.quantity)
	if observation_kind=="fish_caught": stats.fish=int(stats.get("fish",0))+1
	if action=="cook" and result.get("cooking") is Dictionary: stats.cooked=int(stats.get("cooked",0))+1
	if observation_kind=="battle_won": stats["battles_won"]=int(stats.get("battles_won",0))+1
	s.stats=stats
	var got=s.get("achievements",{}).duplicate(); var unlocked=[]
	for id in Achievements.met(_achievement_facts(s,d)):
		if not got.has(id): got[id]=int(d.clock.snapshot().day); unlocked.append(id)
	s.achievements=got
	if not unlocked.is_empty(): result.achievements=unlocked
func achievements_status() -> Array:
	if ledger==null or not _is_clear_farm(): return []
	var got=_sfield("achievements",{}); var out=[]
	for row in Achievements.LIST: out.append({"id":row[0],"name":row[1],"condition":row[2],"available":row[3]!="unavailable","done_day":int(got.get(row[0],0)),"reward":Village.ItemNames.pick(row[5]) if row.size()>5 else {}})
	return out
## 配方补买能不能买、多少钱（0 为不能；原件 recipe_recovery 的条件）：原信读过、附件领过、配方还没学会、
## 背包、箱子、宠物背包、出货箱里都没有这张配方纸；价格照原件，不低于出货价。
func _rebuy_price(s: Dictionary, d: Dictionary, letter: Dictionary) -> int:
	var price=int(NpcMail.letter(str(letter.id)).get("rebuy",0))
	if price<=0 or not s.get("letters",{}).has(letter.id) or s.get("letter_pending",{}).has(letter.id): return 0
	var page=""
	for k in letter.get("attachments",{}): page=str(k)
	if not page.begins_with("recipe_") or (not NpcMail.letter(str(letter.id)).get("new_format",false) and page.trim_prefix("recipe_") in d.production.snapshot().get("learned",[])): return 0
	var mark="\""+page+"\""
	if _quantity(page)>0 or JSON.stringify(s.get("chests",{})).contains(mark) or JSON.stringify(s.get("pet_pack",[])).contains(mark) or JSON.stringify(s.get("shipping_manifest",{})).contains(mark): return 0
	var quote=Economy.quote_price(page,0,1)
	return maxi(price,int(quote.get("shipping_unit",0)) if quote.get("ok",false) else 0)
## 新手便签、手记的随手记和想做的事（2026-11-13，玩家体验会话；主管定“每个存档各记一次，开新档重新教”）：
## 存档可选字段 guide = {种类: {编号: 第几天}}，种类见 GUIDE_KINDS；旧档没有就是都没看过。只记编号，不影响别的规则。
const GUIDE_KINDS := ["tip", "note", "todo", "done", "read"]  # read：手账“奶奶的手记”里点开看过的页（目录小红点，2026-11-16）
## 界面下一条命令要顺带写进存档的引导标记 [[类, 编号], ...]（和 guide_mark 命令同样的规则；不合规、已记过的跳过）。
## 命令成功提交后清空，失败就留着等下一条。
var guide_marks_next: Array = []
func _apply_guide_marks(s: Dictionary, day: int) -> void:
	var g: Dictionary=s.get("guide",{}).duplicate(true)
	for m in guide_marks_next:
		if not m is Array or m.size()!=2: continue
		var gkind=str(m[0]); var gid=str(m[1])
		if not gkind in GUIDE_KINDS or gid=="" or gid.length()>48: continue
		if gid=="*":
			g.erase(gkind)
			continue
		var book: Dictionary=g.get(gkind,{})
		if book.has(gid) or book.size()>=300: continue
		book[gid]=day; g[gkind]=book
	if g.is_empty(): s.erase("guide")
	else: s["guide"]=g
func guide_record() -> Dictionary:
	return _sfield("guide", {}).duplicate(true) if ledger != null else {}

func _valid_guide(g, day: int) -> bool:
	if not g is Dictionary or g.size() > GUIDE_KINDS.size(): return false
	for kind in g:
		if not str(kind) in GUIDE_KINDS or not g[kind] is Dictionary or g[kind].size() > 300: return false
		for id in g[kind]:
			if str(id) == "" or str(id).length() > 48 or not Ledger._integer(g[kind][id], 1, day): return false
	return true

## 没看的信几封（和 letters_status().unread 一样；2026-11-15 剩下的卡顿）：新手便签每 1.5 秒查一次、邮筒旁的提示每帧查，
## 原来都走 letters_status（整份复制存档、每封信算补买价，第 278 天的存档一次约 17 毫秒）。这里只读、不算补买价，按这一版账本记住。
## 账本换了（每过游戏内 10 分钟、每做一件事都换）但寄到哪些信要看的那几项都没变时，沿用上次数的（算一遍寄到的信第 278 天约 18 毫秒）。
## 那几项见 _letters_delivered：日子、身上有没有网、各处修好的日子，和存档里的已读信、打通的地图、首次收获、见面礼、捉虫套件、
## 成就、村民来信、节日记录、好感。逐项用 == 比（不靠共用同一份），对不上就重数。
const UNREAD_INPUTS := ["last_day_end","letters","gates","festival_harvested","first_harvest_day","npc_gifts","insect_kit","achievements","mail","festival_games","social"]
var _unread_cache := {}
func unread_letters() -> int:
	if ledger==null or not _is_clear_farm(): return 0
	var id=ledger.get_instance_id()
	if int(_unread_cache.get("ledger",-1))==id: return int(_unread_cache.n)
	var d=_domains_for_tick()
	if not d.ok: return 0
	var s=_state_ro(); var day=int(clock_day_minute()[0])
	var inputs=[day,_quantity("net")>0,_progress_regions(s).duplicate(true)]
	for k in UNREAD_INPUTS: inputs.append(s.get(k))
	var before: Array=_unread_cache.get("inputs",[])
	if before.size()==inputs.size():
		var same=true
		for i in inputs.size():
			if typeof(before[i])!=typeof(inputs[i]) or not (is_same(before[i],inputs[i]) or before[i]==inputs[i]):
				same=false
				break
		if same:
			_unread_cache.ledger=id
			return int(_unread_cache.n)
	var read=s.get("letters",{}); var n=0
	for letter in _letters_delivered(s,d,day):
		if not read.has(letter.id): n+=1
	_unread_cache={"ledger":id,"n":n,"inputs":inputs}
	return n
func letters_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var s=_snapshot(); var d=_domains_for_tick()
	if not d.ok: return {}
	var read=s.get("letters",{}); var letters=[]; var unread=0
	for letter in _letters_delivered(s,d,int(clock_day_minute()[0])):
		letter.read=read.has(letter.id)
		letter.pending=s.get("letter_pending",{}).has(letter.id)
		letter.rebuy=_rebuy_price(s,d,letter)
		if not letter.read: unread+=1
		letters.append(letter)
	return {"letters":letters,"unread":unread}
func festival_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var clock=Clock.new()
	if not clock.load_json(_sfield("clock")).ok: return {}
	var today=_festival_today(clock)
	if today.is_empty(): return {}
	var minute=int(clock_day_minute()[1])
	today.open=today.available and minute>=int(today.from) and minute<int(today.to)
	var today_day=int(clock_day_minute()[0])
	today.joined=_sfield("festivals",[]).any(func(v): return int(v)==today_day)
	# 八场节日小游戏今年的记录（2026-11-07）
	today.record=_sfield("festival_games",{}).get(FestivalGames.key(str(today.festival_id),today_day),{}).duplicate(true)
	if FestivalGames.game_of(str(today.festival_id))=="fishing" and _festival_activity_key==FestivalGames.key(str(today.festival_id),today_day) and today.record.has("started") and not today.record.get("done",false):
		today.record.elapsed_seconds=minf(FestivalGames.FISHING_SECONDS,FestivalGames.fishing_elapsed(today.record,minute)+_festival_activity_pending)
	today.looked=bool(today.record.get("looked",false))  # 丰收祭、冬展只看了展台（2026-11-11）
	# 节日布置（2026-11-11，runtime/festival_decor.gd）：今天用的是分布草图那套站位（没因修复、打通换会场）才摆，所有时段的会场图都摆。
	var s_now=_snapshot()
	var base_phases=Village.festival_phases(str(today.festival_id),_repaired_regions(s_now,1000000).size(),World.unlocked_maps(s_now.get("gates",[])),"A")
	today.decor=is_same(base_phases,Village.festival(str(today.festival_id)).get("phases",[]))
	var decor_areas=[]
	if today.decor:
		for ph in base_phases:
			for p in ph.get("positions",{}).values():
				if not str(p[0]) in decor_areas: decor_areas.append(str(p[0]))
	today.decor_areas=decor_areas
	today.restored=_repaired_regions(_snapshot(),today_day).size()>=11
	# 报名截止、撤回展品（2026-11-10 主管定照原件）。
	today.registration_open=_festival_registration_open(_snapshot(),today,minute,today_day)
	if str(today.festival_id)==FestivalGames.STAMP_RALLY:
		var practice: Dictionary=today.record.get("practice",{})
		var attempt: Dictionary=practice if not practice.is_empty() else today.record
		if FestivalGames.stamp_active(attempt):
			attempt.elapsed_seconds=FestivalGames.stamp_elapsed(attempt,minute)
			if _festival_activity_key==FestivalGames.key(FestivalGames.STAMP_RALLY,today_day): attempt.elapsed_seconds+=_festival_activity_pending
	today.withdraw=_festival_game(today) in FestivalGames.EXHIBIT_GAMES and today.record.has("item_id") and int(today.record.get("withdrawn",0))<FestivalGames.WITHDRAW_LIMIT and (int(today.cutoff)<0 or minute<int(today.cutoff))
	# 逐年变化（2026-11-09）：第几年、本年版本、今年的小节目、纪念页、主持的话（只按存档里真实的去年记录提成绩）。
	var year=FestivalYears.year_of(today_day)
	var fid=str(today.festival_id)
	var album: Dictionary=_sfield("festival_album",{}).get(fid,{})
	today.year=year; today.variant=FestivalYears.variant(year)
	today.album=album.duplicate(true)
	var program=FestivalYears.program(fid,year)
	today.annual={}
	if not program.is_empty():
		today.annual={"title":str(program.title),"label":str(program.ui_label),"intro":"\n".join(program.intro),"steps":program.steps.duplicate(),"prompt":str(program.choice_prompt),
			"options":program.options.map(func(o): return str(o.label)),"option_ids":program.options.map(func(o): return str(o.id)),
			"chosen":str(album.get("annual",{}).get(str(year),"")),"open":FestivalYears.before_core(fid,minute)}
		# 展台在哪（2026-11-10）：只在展台所在的那张图还是这一时段的会场时给（修好惊蛰宫换了会场、百鬼夜行转场后都不给）。
		var display: Dictionary=Village.festival(fid).get("annual_display",{}).get(str(today.variant),{})
		if not display.is_empty() and str(display.area) in today.areas and _festival_phase_index(clock,fid)==int(display.get("phase",0)):
			today.annual.display={"area":str(display.area),"rect":display.rect.duplicate(),"name":str(display.name)}
	var last: Dictionary=_sfield("festival_games",{}).get("%s:%d" % [fid,year-1],{}) if year>1 else {}
	if not last.get("done",false) and not last.has("fortune"): last={}
	# 斗虫大会“去年夺冠”读名次记录 dojo.cup.history（2026-11-10；原来读 trainers_beaten.bug_cup 最近一次夺冠的日子）。
	var cup_state: Dictionary=_sfield("dojo",{}).get("cup",{})
	var cup_history: Dictionary=cup_state.get("history",{})
	var cup_won_last=fid==CUP_FESTIVAL and _cup_won_last(_snapshot(),year)
	if str(today.get("id",""))=="bug_cup":
		# 今年的名次（没打完是 0）、历年名次、这一轮能看的别人那几场（观赛）。
		var bracket=_cup_bracket_now(_snapshot(),today_day)
		var done=bracket!=null and bracket.done()
		today.cup={"placing":int(cup_history.get(str(year),0)),"history":cup_history.duplicate(),"watch_host":CUP_WATCH_HOST,
			"done":done,"can_spectate":bracket!=null and not done and bracket.round_index()==0,
			"watch":_cup_watch_list(_snapshot(),today_day).map(func(e): return {"round":int(e.round)+1,"a":Village.name_of(str(e.a)),"b":Village.name_of(str(e.b)),"decided":str(e.winner)!=""})}
	today.remarks=FestivalGames.host_remarks(fid,year,last,album,cup_won_last)
	return today
const CHRONICLE_FOOTPRINTS_MONEY=3000
func _visited_list() -> Array:
	var list=_visited.keys(); list.sort(); return list
func _footprints_missing() -> Array:
	return World.AREAS.keys().filter(func(a): return not _visited.has(a) and not World.AREAS[a].get("interior",false) and World.AREAS[a].get("footprint",true))
const ERRAND_REACH=30.0
## 按当天的天气、季节筛选，沿用第 2 天起的出现概率和抽签。
func _errand_today(d: Dictionary, day: int) -> String:
	if day<2 or _wind_roll(_save_id,day,"errand")>=Config.ERRAND_CHANCE: return ""
	var weather=str(d.clock.snapshot().weather)
	var season: String=Letters.SEASONS[((day-1)/28)%4]
	var pool=[]
	var errands=Config.street_errands()
	for id in errands:
		var row: Dictionary=errands[id]
		var weathers: Array=row.get("weather",[])
		var seasons: Array=row.get("seasons",[])
		if (weathers.is_empty() or weather in weathers) and (seasons.is_empty() or season in seasons): pool.append(id)
	if pool.is_empty(): return ""
	return pool[mini(pool.size()-1,int(_wind_roll(_save_id,day,"errand_pick")*pool.size()))]
func _errand_projection(s: Dictionary, d: Dictionary, day: int) -> Dictionary:
	var id=_errand_today(d,day)
	if id=="": return {}
	var errand=Config.street_errands()[id]; var record=s.get("errand",{})
	var today=int(record.get("day",0))==day and str(record.get("id",id))==id
	var target: Dictionary=errand.target
	var out={"id":id,"npc":errand.npc,"title":errand.title,"client":Village.name_of(errand.npc),"clue":errand.clue,"site":errand.site,"site_name":target.name,
		"hand_in":{"area":target.area,"x":float(target.position[0]),"y":float(target.position[1]),"reach":float(target.reach)+24.0},
		"items":errand.get("items",{}).duplicate(),"found":today and bool(record.found),"done":today and bool(record.done),"money":Config.ERRAND_MONEY}
	if errand.has("find"): out["find"]=errand.find.duplicate()
	return out
func _bag_limit(s: Dictionary) -> int:
	return Layout.capacity(int(s.get("backpack",0))) if _is_clear_farm() else 0
## 档案 §1: every carried slot in order (null when empty), in rows of 12.
func _bag_projection(s: Dictionary, slots: Array) -> Dictionary:
	var level=int(s.get("backpack",0)); var limit=Layout.capacity(level); var at=Layout.positions(s.get("layout",[]),slots)
	var cells=[]; var definitions=Economy.items_readonly()
	cells.resize(maxi(limit,at.max()+1 if not at.is_empty() else 0))
	for i in slots.size():
		if at[i]>=0: cells[at[i]]={"id":str(slots[i].id),"name":str(definitions[slots[i].id].name),"quality":int(slots[i].quality),"quantity":int(slots[i].quantity),"tool":bool(definitions[slots[i].id].get("tool",false))}
	var offer={} if level>=Config.BACKPACK_PRICES.size() else {"price":int(Config.BACKPACK_PRICES[level]),"slots":Layout.capacity(level+1)}
	return {"slots":cells,"capacity":limit,"row":Layout.ROW,"rows":limit/Layout.ROW,"upgrade":offer}
func _altar(id: String) -> Array:
	for row in Config.ALTARS:
		if row[0]==id: return row
	return []
## Whether an altar's blessing is active (every listed insect offered).
func _altar_done(s: Dictionary, id: String) -> bool:
	return s.get("altars",{}).get(id,[]).size()==_altar(id)[2].size()
## 读旧档时把供奉记录换成现在的祭坛名单（系统-03）：改名的照规则表 ALTAR_RENAMES 换成同一位置的新虫（已供奉过的虫算数），
## 名单里已经没有的虫去掉，去掉后空了的祭坛整条去掉；不认识的祭坛也去掉。
func _upgrade_altars(game: Dictionary) -> void:
	if not game.get("altars") is Dictionary: return
	var out={}
	for id in game.altars:
		var altar=_altar(str(id))
		if altar.is_empty() or not game.altars[id] is Array: continue
		var names=[]
		for name in game.altars[id]:
			var now=str(Config.ALTAR_RENAMES.get(str(id),{}).get(str(name),str(name)))
			if now in altar[2] and not now in names: names.append(now)
		if not names.is_empty(): out[str(id)]=names
	if out.is_empty(): game.erase("altars")
	else: game.altars=out
func _valid_altars(value: Variant) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty(): return false
	for id in value:
		var altar=_altar(str(id)) if id is String else []
		if altar.is_empty() or not value[id] is Array or value[id].is_empty(): return false
		var seen={}
		for name in value[id]:
			if not name is String or not name in altar[2] or seen.has(name): return false
			seen[name]=true
	return true
func _altar_projection(s: Dictionary) -> Array:
	var out=[]
	for row in Config.ALTARS:
		var offered=s.get("altars",{}).get(row[0],[])
		out.append({"id":row[0],"name":row[1],"species":row[2].duplicate(),"offered":offered.duplicate(),"blessing":row[3],"complete":offered.size()==row[2].size()})
	return out
# 晨间叼物为开发定（用户 2026-11-09 授权）：每天20%，野莓/木材各半、每次1件；木材代表树枝。
const PET_FETCH_AFFECTION=300
const PET_FETCH_CHANCE=0.2
const PET_FETCH_ITEMS=["wild_berry","wood"]
## What the pet brought home today, or {} (no pet, too little affection, no luck, or already taken).
func _pet_fetch_today(d: Dictionary, s: Dictionary, day: int) -> Dictionary:
	var pet=d.livestock.snapshot().get("pet",{})
	if pet.is_empty() or int(pet.get("affection",0))<PET_FETCH_AFFECTION or int(s.get("pet_fetch",{}).get("day",0))==day: return {}
	if _wind_roll(_save_id,day,"pet_fetch")>=PET_FETCH_CHANCE: return {}
	return {"item":PET_FETCH_ITEMS[mini(PET_FETCH_ITEMS.size()-1,int(_wind_roll(_save_id,day,"pet_fetch_item")*PET_FETCH_ITEMS.size()))]}
## Today's two or three board requests (fixed by save and day); one may be a rush job.
## 告示板今天抽到的委托只和存档、日期有关，按天缓存（2026-11-07 卡顿修复）。
## 畜产品看玩家有没有这种动物（2026-11-11 主管定，Config.board_animal）：按这一天第一次算告示板时牧场里有的动物定，
## 当天再买的从第二天起才算（存档只在睡觉时写，读档都从早上开始，所以读档后算出来的还是同一块板）。
## livestock 是牧场域（视图和接委托时传进来）；不传就现取。
var _board_today_cache={}
func _board_today(day: int, livestock=null) -> Array:
	var key="%s|%d" % [_save_id,day]
	if _board_today_cache.get("key","")!=key: _board_today_cache={"key":key,"ids":_board_today_pick(day,_board_species(livestock))}
	return _board_today_cache.ids.duplicate()
func _board_species(livestock) -> Array:
	if livestock==null:
		if ledger==null: return []
		livestock=_domains_for_tick().get("livestock")
		if livestock==null: return []
	var out=[]
	for animal in livestock.snapshot().get("animals",{}).values():
		if not str(animal.species) in out: out.append(str(animal.species))
	return out
func _board_today_pick(day: int, species: Array = []) -> Array:
	# 只抽当季物品，畜产品要求已有对应动物。数量档随进度放开。
	var count=2+(1 if _wind_roll(_save_id,day,"board_count")<0.5 else 0); var out=[]
	var order=[]
	var templates=Config.board_requests()
	for t in templates.size(): order.append([("%s|board|%d|%d" % [_save_id,day,t]).sha256_text(),t])
	order.sort_custom(func(a,b): return a[0]<b[0])
	var rush=_wind_roll(_save_id,day,"board_rush")<Config.BOARD_RUSH_CHANCE
	var season=Letters.SEASONS[((day-1)/28)%4]
	var board=Config.board_quests()
	for entry in order:
		if out.size()>=count: break
		var t=int(entry[1]); var row=templates[t]
		var tiers=Config.board_amount_tiers(day,row.amounts.size())
		var items=[]
		for i in row.items.size():
			var seasons: Array=row.items[i].seasons
			var id: String=Config.board_id(row.id,i,0)
			if (not seasons.is_empty() and not season in seasons) or not board.has(id): continue
			var animal: String=board[id].animal
			if animal=="" or animal in species: items.append(i)
		if items.is_empty(): continue
		var i=int(items[mini(items.size()-1,int(_wind_roll(_save_id,day,"board_item|%d" % t)*items.size()))])
		var k=mini(tiers-1,int(_wind_roll(_save_id,day,"board_amount|%d" % t)*tiers))
		out.append(Config.board_id(row.id,i,k,rush and out.is_empty()))
	return out
## Whether this board request was already taken today (its deadline marks the day it was taken).
func _board_taken(progression_view: Dictionary, id: String, day: int) -> bool:
	var days=0 if id.ends_with("_rush") else Config.BOARD_DAYS
	for task in progression_view.get("quests",{}).values():
		if str(task.id)==id and int(task.deadline)==day+days: return true
	return false
func _board_projection(progression_view: Dictionary, day: int, livestock=null) -> Array:
	var out=[]; var board=Config.board_quests()
	for id in _board_today(day,livestock):
		var q=board[id]
		out.append({"id":id,"npc":q.npc,"title":q.title,"description":q.description,"needs":q.def.needs.duplicate(),"reward":q.def.reward.duplicate(true),"rush":q.rush,"days":int(q.def.days),"taken":_board_taken(progression_view,id,day)})
	return out
## 「天时篇」: every weather that has occurred on a day the save has reached (days before today
## replay the clock's deterministic roll; today uses the live weather).
const WEATHER_NAMES={"sun":"晴","rain":"雨","storm":"雷雨","snow":"雪","hail":"冰雹","wind":"大风","fog":"雾"}
var _weather_cache={"day":0,"seen":{}}
func _weathers_missing(clock) -> Array:
	var today=int(clock.snapshot().day)
	if _weather_cache.day>today: _weather_cache={"day":0,"seen":{}}
	for day in range(int(_weather_cache.day)+1,today): _weather_cache.seen[clock._weather_for(day)]=true
	_weather_cache.day=maxi(int(_weather_cache.day),today-1)
	var seen=_weather_cache.seen.duplicate(); seen[str(clock.snapshot().weather)]=true
	return WEATHER_NAMES.keys().filter(func(w): return not seen.has(w))
## 风物志「乡情篇」（档案 §19：认识村里所有人，结下情谊；完成后全村九折）。条件暂定：现在能对话的村民都到 KINSHIP_STARS 星
## （其他村民的 1 星心愿还没资料，好感会卡在 1 星，所以先按“都认识了”算）。
const KINSHIP_STARS=1
func _kinship_missing(d: Dictionary) -> Array:
	var out=[]
	for id in Village.ids():
		if int(d.social.status(id).get("stars",0))<KINSHIP_STARS: out.append(id)
	return out
func _village_discount() -> bool:
	return _is_clear_farm() and ledger!=null and _sfield("chronicle",{}).has("kinship")
func chronicle_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var chronicle=_sfield("chronicle",{})
	var clock=Clock.new()
	if not clock.load_json(_sfield("clock")).ok: return {}
	var missing=_weathers_missing(clock).map(func(w): return WEATHER_NAMES[w])
	return {"footprints":{"name":"足迹篇","claimed_day":int(chronicle.get("footprints",0)),"visited":_visited_list(),"missing":_footprints_missing(),"money":CHRONICLE_FOOTPRINTS_MONEY},
		"weather":{"name":"天时篇","claimed_day":int(chronicle.get("weather",0)),"missing":missing,"seen":WEATHER_NAMES.size()-missing.size(),"money":0},
		"kinship":{"name":"乡情篇","claimed_day":int(chronicle.get("kinship",0)),"missing":_kinship_missing(_domains_for_tick()),"stars":KINSHIP_STARS,"money":0},
		"festivals":{"name":"节令篇","claimed_day":int(chronicle.get("festivals",0)),"missing":_chronicle_missing("festivals",_snapshot(),{}),"attended":_festivals_attended(_snapshot()).size(),"need":CHRONICLE_FESTIVALS,"money":CHRONICLE_FESTIVALS_MONEY},
		"underground":{"name":"地下篇","claimed_day":int(chronicle.get("underground",0)),"missing":_chronicle_missing("underground",_snapshot(),{}),"depth":CHRONICLE_UNDERGROUND_DEPTH,"money":CHRONICLE_UNDERGROUND_MONEY}}
## 风物志「节令篇」（档案 §19：参加四个传统节日；原件奖励的萤火虫祭不在现在的 10 场节日里，改给 2000G，暂定）和
## 「地下篇」（探索惊蛰宫地下的试炼之窟：到第 100 层，5000G）。2026-11-07 主线补上，五篇都写完才算风物志完成（隐藏结局要）。
const CHRONICLE_FESTIVALS=4
const CHRONICLE_FESTIVALS_MONEY=2000
const CHRONICLE_UNDERGROUND_DEPTH=100
const CHRONICLE_UNDERGROUND_MONEY=5000
const CHRONICLE_CHAPTERS=["footprints","weather","kinship","festivals","underground"]
func _festivals_attended(s: Dictionary) -> Array:
	var out=[]
	for v in s.get("festivals",[]):
		var on=int(v)
		var id=Village.festival_on(MainStory.season_of(on),(on-1)%28+1)
		if id!="" and not id in out: out.append(id)
	return out
func _chronicle_missing(chapter: String, s: Dictionary, d: Dictionary) -> Array:
	match chapter:
		"footprints": return _footprints_missing()
		"kinship": return _kinship_missing(d)
		"weather": return _weathers_missing(d.clock)
		"festivals":
			var n=_festivals_attended(s).size()
			return [] if n>=CHRONICLE_FESTIVALS else ["还差 %d 场节日" % (CHRONICLE_FESTIVALS-n)]
		"underground":
			var deep=int(s.get("mine",{}).get("deepest",0))
			return [] if deep>=CHRONICLE_UNDERGROUND_DEPTH else ["还差 %d 层" % (CHRONICLE_UNDERGROUND_DEPTH-deep)]
	return ["unknown"]
func _chronicle_done(s: Dictionary) -> bool:
	var c=s.get("chronicle",{})
	return c is Dictionary and CHRONICLE_CHAPTERS.all(func(k): return c.has(k))

# ---------------------------------------------------------------- 主线（2026-11-07，runtime/main_story.gd，设计 docs/gameplay/主线设计.md）
## 存档 s.main_story：{"seen": {场景: 第几天}, "lore": {线索: 第几天}, "evaluation": {first, day, best, last, tier, claimed, stored},
## "tasks": {修复的特殊任务（MainStory.TASKS，2026-11-12）：cages、lamp_* 是办成的日子，yard 是赢的村民斗虫场数；旧档没有就是空},
## "relics": {宝物殿陈列（2026-11-12）：古物的物品编号: 放进去的日子；旧档没有就是空}}。
func _main_state(s: Dictionary) -> Dictionary:
	var v=s.get("main_story",{})
	var out={"seen":{},"lore":{},"evaluation":{},"tasks":{},"relics":{},"pages":{},"dug":{},"taken":{}}
	if v is Dictionary:
		for k in out:
			if v.get(k) is Dictionary: out[k]=v[k].duplicate(true)
	return out
func _valid_main_story(v: Variant) -> bool:
	if not v is Dictionary or v.keys().any(func(k): return not k in ["seen","lore","evaluation","tasks","relics","pages","dug","taken"] or not v[k] is Dictionary): return false
	if v.get("taken",{}).keys().any(func(k): return not Grandparents.KEEPSAKE_ITEMS.has(k) or not v.get("lore",{}).has(k) or not Ledger._integer(v.taken[k],1,1000000)): return false
	# 祖父母线（2026-11-12）：pages = {"day": 最近掉页那天, "luck": {类: 连着没掉的次数}}；dug = {谜题页: 挖的那天}。
	var pages: Dictionary=v.get("pages",{})
	if pages.keys().any(func(k): return not k in ["day","luck"]) or (pages.has("day") and not Ledger._integer(pages.day,0,1000000)): return false
	if pages.has("luck") and (not pages.luck is Dictionary or pages.luck.keys().any(func(k): return not Grandparents.PAGES.has(k) or not Ledger._integer(pages.luck[k],0,Grandparents.PAGE_PITY))): return false
	if v.get("dug",{}).keys().any(func(k): return not Grandparents.DIGS.has(k) or not Ledger._integer(v.dug[k],1,1000000)): return false
	var shelf_ids=_treasury_ids()
	if v.get("relics",{}).keys().any(func(k): return not k in shelf_ids or not Ledger._integer(v.relics[k],1,1000000)): return false
	if v.get("tasks",{}).keys().any(func(k): return not k in MainStory.TASKS or not Ledger._integer(v.tasks[k],0,1000000)): return false
	if v.get("seen",{}).keys().any(func(k): return not k in MainStory.SCENES or not Ledger._integer(v.seen[k],1,1000000)): return false
	if v.get("lore",{}).keys().any(func(k): return not MainStory.LORE.has(k) or not Ledger._integer(v.lore[k],1,1000000)): return false
	var ev=v.get("evaluation",{})
	if ev.is_empty(): return true
	if ev.keys().any(func(k): return not k in ["first","day","best","last","tier","claimed","stored"]): return false
	for k in ["first","day"]:
		if not Ledger._integer(ev.get(k),1,1000000): return false
	for k in ["best","last"]:
		if not Ledger._integer(ev.get(k),0,MainStory.MILESTONES.size()): return false
	if not Ledger._integer(ev.get("tier"),1,4) or not ev.get("claimed") is Array or not ev.get("stored") is Array: return false
	var tiers={}
	for t in ev.claimed:
		if not Ledger._integer(t,1,4) or tiers.has(int(t)): return false
		tiers[int(t)]=true
	var rewards=MainStory.TIER_REWARDS.values()
	return ev.stored.size()<=4 and ev.stored.all(func(id): return id is String and id in rewards)
## 惊蛰宫 11 处全修好的那天（没修完为 -1）。
var _progress_runtime=null
var _progress_runtime_id=""
var _progress_runtime_result={}
## 配置好的进度对象按存档复用（2026-11-07 卡顿修复）：它只存配置，计划都按传进来的存档算，复用不会串档。
func _progression_runtime(id: String) -> Dictionary:
	if _progress_runtime==null or _progress_runtime_id!=id:
		var pr=Progression.new()
		_progress_runtime_result=pr.configure(Config.progression(),id,32)
		_progress_runtime=pr; _progress_runtime_id=id
	return {"runtime":_progress_runtime,"result":_progress_runtime_result}
## 这一版账本的进度视图（有缓存）。
func _progress_view_now() -> Dictionary:
	if int(_tick_domains.get("ledger",-1))==ledger.get_instance_id(): return _tick_domains.d.progression_view
	var s=_snapshot()
	if not s.get("progression") is Dictionary: return {}
	var made=_progression_runtime(_save_id)
	if not made.result.get("ok",false): return {}
	var checked=_inspect_progression(made.runtime,s.progression)
	return checked.view if checked.ok else {}
## 惊蛰宫各处修好的日子 {编号: 第几天}（进度核心视图里的 regions）。
func _progress_regions(s: Dictionary) -> Dictionary:
	if not s.get("progression") is Dictionary: return {}
	# 2026-11-07 卡顿修复：这一版账本的域还在时直接用它的进度视图（命令进行中域被拿走，照旧从记录读）。
	if ledger!=null and int(_tick_domains.get("ledger",-1))==ledger.get_instance_id(): return _tick_domains.d.progression_view.get("regions",{})
	var made=_progression_runtime(_save_id)
	if not made.result.get("ok",false): return {}
	var checked=_inspect_progression(made.runtime,s.progression)
	return checked.view.get("regions",{}) if checked.ok else {}
func _restored_day(s: Dictionary) -> int:
	var regions=_progress_regions(s)
	if not regions is Dictionary or regions.size()<11: return -1
	var last=0
	for id in regions: last=maxi(last,int(regions[id]))
	return last
var _festival_dates_cache={}
func _festival_dates() -> Dictionary:
	if _festival_dates_cache.is_empty():
		for id in Village.config().get("festivals",{}):
			var f=Village.festival(id)
			_festival_dates_cache["%s:%d" % [str(f.season),int(f.day)]]=true
	return _festival_dates_cache
## 两社联合祭典那天（11 处修完的第二天，碰上节日往后挪；只办一次）。
func _joint_day(s: Dictionary) -> int:
	return MainStory.joint_day(_restored_day(s),_festival_dates())
func _catalog_count(d: Dictionary, category: String) -> int:
	var cats=Config.progression().rules.catalog; var n=0
	for id in d.progression_view.get("catalog",{}):
		if str(cats.get(id,""))==category: n+=1
	return n
## 此刻这张图上该演的主线过场（开场由界面在新游戏时直接演，不在这里）：三年评价、初到惊蛰宫、联合祭典、《风物志的最后一页》。
func _main_due(s: Dictionary, d: Dictionary, area: String) -> String:
	var ms=_main_state(s); var day=int(d.clock.snapshot().day)
	var restored=_restored_day(s)
	if area==World.FARM and day>=MainStory.EVALUATION_DAY and not ms.seen.has("evaluation"): return "evaluation"
	# 初到惊蛰宫（2026-11-09）：第一次走进御岳、一处还没修时演一次。
	if area==MainStory.RUIN_AREA and not ms.seen.has("shrine") and _repaired_regions(s,day).is_empty(): return "shrine"
	if area==MainStory.RUIN_AREA and restored>0 and day>=_joint_day(s) and not ms.seen.has("joint"): return "joint"
	# 隐藏结局（2026-11-11 主管定“按原件”）：条件照原件（修好惊蛰宫、风物志写完）；先后照 NPC 集成规范 V4.1 补充第 1、4、5 条——
	# 普通结局是“修复＋对应祭典进度”，看过联合祭典（main.joint_festival_seen）才算，最后一页的台词提到祭典已经办过，所以要先看过联合祭典过场（暂定）。
	if area==World.FARM and restored>0 and not ms.seen.has("hidden") and ms.seen.has("joint") and day>_joint_day(s) and _chronicle_done(s) and d.progression_view.get("normal_ending",false) and _festival_id(d.clock.calendar(),day,s)=="": return "hidden"
	return ""
func main_due() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var s=_state_ro(); var d=_domains_for_tick()
	if not d.ok: return {}
	var id=_main_due(s,d,_area)
	return {} if id=="" else {"scene_id":id}
## 主线过场的数据（界面演，和好感剧情同一种格式）。
func main_scene(id: String) -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var s=_snapshot(); var d=_domains_for_tick()
	if not d.ok: return {}
	var f={}
	match id:
		# 祭典那天之后才来御岳的，演“讲给你听”的版本（2026-11-11，暂定，见 MainStory._joint_missed）。
		"joint": f={"on_time":_restored_day(s)>0 and _restored_day(s)<=MainStory.DEADLINE,"missed":int(d.clock.snapshot().day)>_joint_day(s)}
		"hidden": f=_hidden_facts(s,d)
		"evaluation":
			var plan=_evaluation_plan(s,d,_main_state(s))
			f={"result":plan.result,"rewards":plan.names,"stored":plan.stored}
	return MainStory.scene(id,f)
func main_story_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var s=_state_ro(); var d=_domains_for_tick()
	if not d.ok: return {}
	var ms=_main_state(s); var day=int(d.clock.snapshot().day); var restored=_restored_day(s)
	var ev: Dictionary=ms.evaluation
	return {"lore":MainStory.lore_list(ms.lore),"read":ms.lore.duplicate(),"deadline":MainStory.DEADLINE,"deadline_text":MainStory.date_text(MainStory.DEADLINE),
		"days_left":MainStory.days_left(day),"restored_day":restored,"on_time":restored>0 and restored<=MainStory.DEADLINE,"joint_day":_joint_day(s),
		"seen":ms.seen.duplicate(),"evaluation":ev.duplicate(true),"stored":ev.get("stored",[]).map(func(id): return str(Config.DECOR[str(id)].name)),
		"needs":_ruin_needs_all(s),"tasks":ms.tasks.duplicate(),"singers":_singers_in_bag(d),"digs":_grandpa_digs(ms),"pages":Grandparents.pages_owned(ms.lore),"keepsakes":_keepsakes_waiting(ms)}
## 祖父母线（2026-11-12，runtime/grandparents.gd，暂定）：命令做成以后，看要不要掉一页爷爷的散页、翻出遗物、学会奶奶的菜谱、听到村民的回忆。
func _grandparents_after(s: Dictionary, d: Dictionary, action: String, args: Dictionary, result: Dictionary, op: String, now: Variant, day: int, observation_kind: String, caught: bool) -> void:
	var ms=_main_state(s)
	var found=[]
	match action:
		"seed_bag_open": found.append_array(Grandparents.SEED_BAG)
		"home_drawer_open": found.append(Grandparents.OLD_NOTEBOOK)  # 爷爷木桌抽屉里的旧观察笔记，夹着的第一张照片跟着来（2026-11-16 从开场第一晚挪到第 1 天自己拉抽屉）
		"main_story_finish":
			if str(args.get("scene_id",""))=="opening":
				found.append(Grandparents.DIARY[0])  # 奶奶的日记·春（开场在春天）
		"npc_gift":
			if str(args.get("gift_id",""))=="ahu_welcome": found.append(Grandparents.TIP_NET)  # 领网时榊怜司递来爷爷夹在店里的一页
		"rod_gift": found.append(Grandparents.TIP_ROD)  # 领竿时滨野庄吉一起递过来
		"capture","investigate_catch":
			if caught and s.get("acquisition_history",{}).get("known_insects",{}).size()>=Grandparents.TIP_STONE_KINDS: found.append(Grandparents.TIP_STONE)
		"sleep":
			# 进到新的一季：奶奶的日记翻到那一季（漏了的也补上，每季一页）
			var next_day=maxi(int(d.clock.snapshot().day),int(day))
			var season=Grandparents.DIARY[((next_day-1)/28)%4]
			if ms.seen.has("opening") and not ms.lore.has(season): found.append(season)
			# 超自然虫的残页：修好后山小祠以后每天醒来翻出下一页（一天一页）
			if _progress_regions(s).has(Grandparents.SPIRIT_RUIN):
				for hint in Grandparents.SPIRIT_HINTS:
					if not ms.lore.has(hint):
						found.append(hint)
						break
		"upgrade_house": found.append_array(Grandparents.HOUSE.get(int(result.get("house",0)),[]))
		"temple_repair": found.append_array(Grandparents.REPAIR.get(str(args.get("id","")),[]))
		"chest_put":
			if str(args.get("plot_id",""))==HomeLayout.STORAGE: found.append_array(Grandparents.FIRST_STORAGE)
		"talk":
			var npc_id=str(args.get("npc_id","")); var st=d.social.status(npc_id)
			if st.ok:
				for row in Grandparents.MEMORIES:
					if str(row[0])!=npc_id or ms.lore.has(str(row[2])) or int(st.stars)<int(row[1]): continue
					var need := str(row[4])
					if need.begins_with("npc.") and not HeartEvents.seen(need,d.social.snapshot().npcs): continue
					if need!="" and not need.begins_with("npc.") and not _progress_regions(s).has(need): continue
					found.append(str(row[2])); found.append_array(row[3])
					break
	if Grandparents.METHODS.has(action) and ms.lore.has(Grandparents.OLD_NOTEBOOK):
		var ok_work=caught if action in ["capture","investigate_catch"] else observation_kind=="fish_caught" if action=="fish_finish" else true
		var method=str(Grandparents.METHODS[action]); var page=Grandparents.next_page(method,ms.lore)
		var pages: Dictionary=ms.pages.duplicate(true)
		if ok_work and page!="" and int(pages.get("day",0))!=day:
			var luck: Dictionary=pages.get("luck",{}).duplicate()
			var tries=int(luck.get(method,0))+1
			if tries>=Grandparents.PAGE_PITY or _wind_roll(_save_id,day,"grandpa_page|%s|%d|%s" % [method,tries,op])<Grandparents.PAGE_CHANCE:
				found.append(page); luck[method]=0; pages["day"]=day; result["grandpa_page"]={"method":Grandparents.METHOD_NAMES[method]}
			else: luck[method]=tries
			pages["luck"]=luck; ms.pages=pages; s.main_story=ms
	if not found.is_empty(): _grant_lore(s,d,found,result,op,now,day)
## 记下拿到的旧记（连同跟着来的照片、菜谱），菜谱顺便学会对应料理；结果里列出这次新拿到的。
func _grant_lore(s: Dictionary, d: Dictionary, ids: Array, result: Dictionary, op: String, now: Variant, day: int) -> void:
	var ms=_main_state(s); var queue=ids.duplicate(); var got=[]
	while not queue.is_empty():
		var id=str(queue.pop_front())
		if ms.lore.has(id) or not MainStory.LORE.has(id): continue
		ms.lore[id]=day; queue.append_array(Grandparents.followers(id))
		var row: Dictionary=MainStory.LORE[id]
		got.append({"id":id,"title":str(row.title),"kind":str(row.kind),"text":str(row.text),"who":str(row.get("who","")),"image":str(row.get("image","")),"item":str(Grandparents.KEEPSAKE_ITEMS.get(id,""))})
		# 奶奶的菜谱：学会对应料理要另发一条 grandma_recipe_learn（料理域一条命令只记一次操作），界面拿到就自动发。
		if Grandparents.RECIPES.has(id): got[-1]["dish"]=str(Grandparents.RECIPES[id]); got[-1]["dish_name"]=str(Catalog.name_of(str(Grandparents.RECIPES[id])))
	s.main_story=ms
	if not got.is_empty(): result["grandparents"]=result.get("grandparents",[])+got
## 谜题页的挖掘点（地图上的点加偏移，世界单位）。
func grandpa_dig_spot(page: String) -> Vector2:
	var dig: Dictionary=Grandparents.DIGS.get(page,{})
	if dig.is_empty(): return Vector2(-100000,-100000)
	var base=MainStory.board_at(str(dig.point)) if str(dig.point).begins_with("ruin_") else TileMaps.facts(str(dig.area)).points.get(str(dig.point),Vector2(-100000,-100000))
	return Vector2(base)+Vector2(dig.offset[0],dig.offset[1])
## 翻出来了、还没收进背包的遗物（界面在储物箱里列出来）。
func _keepsakes_waiting(ms: Dictionary) -> Array:
	var out=[]
	for id in Grandparents.KEEPSAKE_ITEMS:
		if ms.lore.has(id) and not ms.taken.has(id): out.append({"id":id,"title":str(MainStory.LORE[id].title),"item":str(Grandparents.KEEPSAKE_ITEMS[id])})
	return out
## 拿到了、还没挖的谜题页（界面提示和挖掘用）。
func _grandpa_digs(ms: Dictionary, only_area: String = "") -> Array:
	var out=[]
	for page in Grandparents.DIGS:
		if only_area!="" and str(Grandparents.DIGS[page].area)!=only_area: continue
		if ms.lore.has(page) and not ms.dug.has(page): out.append({"page":page,"area":str(Grandparents.DIGS[page].area),"at":grandpa_dig_spot(page)})
	return out

## 悬停只需可挖点，不重算整份主线状态（修复材料、背包、评价等）。
func grandpa_digs(only_area: String = "") -> Array:
	return _grandpa_digs(_main_state(_state_ro()),only_area) if ledger!=null else []
## 宝物殿陈列（2026-11-12 主管定要做，暂定）：试炼之窟出的古物每种放一件进宝物殿，佐伯史郎给每件写一张说明牌。
func _treasury_ids() -> Array:
	return Config.TRIAL_RELICS.duplicate()
func treasury_spot() -> Vector2:
	return TileMaps.facts(MainStory.TREASURY_AREA).points[MainStory.TREASURY_POINT]
func treasury_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var s=_snapshot(); var placed: Dictionary=_main_state(s).relics; var rows=[]
	for id in _treasury_ids():
		var relic_name=str(Config.item_name(id, id))
		rows.append({"id":id,"name":relic_name,"placed":placed.has(id),"day":int(placed.get(id,0)),"have":_quantity(id),"note":str(MainStory.RELIC_NOTES.get(relic_name,"")) if placed.has(id) else ""})
	return {"open":_progress_regions(s).has("ruin_08"),"rows":rows,"placed":placed.size(),"total":rows.size(),
		"near":_area==MainStory.TREASURY_AREA and player_position.distance_to(treasury_spot())<=MainStory.REACH}
## 修复的额外前置（MainStory.RUIN_NEEDS，2026-11-12 主管定，暂定）：逐条给出说明、做没做到、没做到去哪做。已经修好的处不追加（修的时候才查）。
func _ruin_needs(s: Dictionary, id: String) -> Array:
	var out=[]; var ms=_main_state(s)
	for need in MainStory.RUIN_NEEDS.get(id,[]):
		var row={"kind":str(need.kind),"done":false,"text":"","hint":""}
		match str(need.kind):
			"relic":
				var trainer="trial_%d" % int(need.trial)
				row.done=s.get("trainers_beaten",{}).has(trainer)
				row.text="古代遗物：%s" % str(need.name)
				row.hint="打赢试炼之窟第 %d 层的%s，他会把它交给你。" % [int(need.trial),str(Config.TRAINERS[trainer].name)]
				# 2026-11-12 数值会话建议：把那一层斗虫台刻的上场条件写上（第 10 层只用甲系，没备好甲系的虫会白等一季）。
				var platform_rule=Dojo.trial_text(int(need.trial))
				if platform_rule!="": row.hint+="那一层的斗虫台：%s，要提前备好合条件的虫。" % platform_rule
			"altar":
				var altar=_altar(str(need.altar))
				row.done=_altar_done(s,str(need.altar))
				row.text="献祭：供齐%s" % str(altar[1])
				row.hint="在惊蛰宫遗址的祭坛供上%s各一只。" % "、".join(altar[2])
			"altars":
				var have=Config.ALTARS.filter(func(a): return _altar_done(s,str(a[0]))).size()
				row.done=have>=int(need.count)
				row.text="献祭：五座祭坛供齐 %d 座（现在 %d 座）" % [int(need.count),have]
				row.hint="在惊蛰宫遗址的祭坛接着供奉。"
			"lore":
				var missing=need.ids.filter(func(k): return not ms.lore.has(k))
				row.done=missing.is_empty()
				row.text="历史线索：看过御岳的 %d 处石刻（现在 %d 处）" % [need.ids.size(),need.ids.size()-missing.size()]
				row.hint="还没看的：%s。" % "、".join(missing.map(func(k): return str(MainStory.LORE[k].title)))
			"task":
				row["task"]=str(need.task)
				match str(need.task):
					"cages":
						row.done=ms.tasks.has("cages")
						row.text="特殊任务：带 %d 种会叫的虫给小澄看" % MainStory.CAGE_KINDS
						row.hint="%s里任 %d 种，带在身上去找久世小澄（只看，不收走）。" % ["、".join(MainStory.CAGE_SINGERS),MainStory.CAGE_KINDS]
					"yard":
						var wins=int(ms.tasks.get("yard",0))
						row.done=wins>=MainStory.YARD_WINS
						row.text="特殊任务：赢 %d 场村民斗虫（现在 %d 场）" % [MainStory.YARD_WINS,mini(wins,MainStory.YARD_WINS)]
						row.hint="参道修好后能找村民斗虫，每人每周一场；名声传开，孩子们才肯回庭院。"
					"lamps":
						var asked=MainStory.LAMP_FAMILIES.keys().filter(func(k): return ms.tasks.has("lamp_"+str(k)))
						row.done=asked.size()>=MainStory.LAMP_FAMILIES.size()
						row.text="特殊任务：问过三户捐灯人家（现在 %d 户）" % asked.size()
						if not ms.lore.has(MainStory.LAMP_CLUE): row.hint="先去看看石灯笼底座上刻的名字。"
						else: row.hint="还没问的：%s（每户找一个人问就行）。" % "、".join(MainStory.LAMP_FAMILIES.keys().filter(func(k): return not k in asked).map(func(k): return str(MainStory.LAMP_FAMILIES[k])))
		if row.done: row.hint=""
		out.append(row)
	return out
func _ruin_needs_all(s: Dictionary) -> Dictionary:
	var out={}; var regions=_progress_regions(s)
	for id in MainStory.RUIN_NEEDS:
		if not (regions is Dictionary and regions.has(id)): out[id]=_ruin_needs(s,str(id))
	return out
## 主线（2026-11-12，暂定）：庭院修复前要赢够村民斗虫，赢一场记一场（两条斗虫流程的结算都调这里）。
func _count_yard_win(s: Dictionary) -> void:
	var ms=_main_state(s); ms.tasks["yard"]=mini(int(ms.tasks.get("yard",0))+1,1000000); s.main_story=ms
## 带在身上的会叫的虫有哪几种（东回廊的特殊任务）。
func _singers_in_bag(d: Dictionary) -> Array:
	var want={}
	for name in MainStory.CAGE_SINGERS: want[InsectLife.Catalog.species_id(name)]=name
	var out=[]; var bugs=d.insects.snapshot().bugs
	for id in bugs:
		var species=str(bugs[id].get("species",""))
		if want.has(species) and _in_bag(d,str(id)) and not want[species] in out: out.append(want[species])
	return out
func _hidden_facts(s: Dictionary, d: Dictionary) -> Dictionary:
	var friends=0; var best=""; var best_stars=-1; var spouse=""
	for id in Village.ids():
		var st=d.social.status(id)
		var stars=int(st.get("stars",0))
		if stars>=8: friends+=1
		if str(st.get("npc",{}).get("relationship","single"))=="married": spouse=id
		if stars>best_stars:
			best_stars=stars; best=id
	return {"days":int(d.clock.snapshot().day),"harvested":int(s.get("stats",{}).get("harvested",0)),"fish_species":_catalog_count(d,"fish"),
		"insect_species":s.get("acquisition_history",{}).get("known_insects",{}).size(),"restored_day":_restored_day(s),"friends":friends,
		"spouse_id":spouse,"spouse_name":Village.name_of(spouse) if spouse!="" else "","festivals":s.get("festivals",[]).size(),
		"best_id":best if best_stars>=4 else "","best_name":Village.name_of(best) if best!="" else "","bug_cup":s.get("trainers_beaten",{}).has("bug_cup")}
## 三年评价用的事实（MainStory.MILESTONES 的事实名）。
func _evaluation_facts(s: Dictionary, d: Dictionary) -> Dictionary:
	var friends=0
	for id in Village.ids():
		if int(d.social.status(id).get("stars",0))>=8: friends+=1
	var wishes=0; var stories=0
	var npcs=d.social.snapshot().get("npcs",{})
	for id in npcs:
		wishes+=npcs[id].get("wishes",[]).size(); stories+=npcs[id].get("stories",[]).size()
	var pet=s.get("livestock",{}).get("pet",{})
	var origins=s.get("insect_ecology",{}).get("origins",{})
	return {"shipped":int(s.get("commerce",{}).get("shipped_total",0)),"harvested":int(s.get("stats",{}).get("harvested",0)),"greenhouse":1 if s.has("greenhouse") else 0,
		"friends":friends,"wishes":wishes,"stories":stories,"insect_species":s.get("acquisition_history",{}).get("known_insects",{}).size(),
		"bred":1 if origins.values().any(func(o): return o is Dictionary and str(o.get("kind",""))=="bred") else 0,"battles_won":int(s.get("stats",{}).get("battles_won",0)),
		"fish_species":_catalog_count(d,"fish"),"footprints":1 if s.get("chronicle",{}).has("footprints") else 0,"mine_deepest":int(s.get("mine",{}).get("deepest",0)),
		"repairs":_progress_regions(s).size(),"animals":s.get("livestock",{}).get("animals",{}).size(),
		"pet_half":1 if pet is Dictionary and not pet.is_empty() and int(pet.get("affection",0))>=500 else 0}
## 评一次分：这次新到的档（每档只给一次），背包放不下就存在村务所。
func _evaluation_plan(s: Dictionary, d: Dictionary, ms: Dictionary) -> Dictionary:
	var result=MainStory.evaluate(_evaluation_facts(s,d))
	var claimed: Array=ms.evaluation.get("claimed",[])
	var ids=[]
	for t in range(1,int(result.tier)+1):
		if not claimed.any(func(c): return int(c)==t): ids.append(str(MainStory.TIER_REWARDS[t]))
	var items=ids.map(func(id): return {"id":id,"quantity":1,"quality":0})
	var stored=false
	if not items.is_empty():
		var fit=ledger.preview_resources({},JSON.parse_string(JSON.stringify({"items":items})),_bag_limit(s))
		stored=not fit.ok
	return {"result":result,"ids":ids,"items":items,"names":ids.map(func(id): return str(Config.DECOR[id].name)),"stored":stored}
func _evaluation_apply(s: Dictionary, d: Dictionary, ms: Dictionary, day: int) -> Dictionary:
	var plan=_evaluation_plan(s,d,ms)
	var ev: Dictionary=ms.evaluation.duplicate(true)
	if ev.is_empty(): ev={"first":day,"day":day,"best":0,"last":0,"tier":1,"claimed":[],"stored":[]}
	ev.day=day; ev.last=int(plan.result.total); ev.best=maxi(int(ev.best),int(plan.result.total)); ev.tier=maxi(int(ev.tier),int(plan.result.tier))
	var claimed: Array=ev.claimed
	for t in range(1,int(plan.result.tier)+1):
		if not claimed.any(func(c): return int(c)==t): claimed.append(t)
	ev.claimed=claimed
	if plan.stored: ev.stored=ev.stored+plan.ids
	ms.evaluation=ev
	return plan
func _home_position() -> Array:
	return [ClearMap.SPAWN.x, ClearMap.SPAWN.y] if _is_clear_farm() else Config.HOME_POSITION.duplicate()
func _home_vector() -> Vector2:
	var p = _home_position()
	return Vector2(p[0], p[1])
## 2026-11-05 农场换成新农场图块版，旧存档作废：存档版本 15 → 16（存档目录也换成 clear_farm_v16/）。
## 2026-11-07 换成 56 名村民（日程、交谈记录、婚恋）、加了 28 间室内、节日换成 10 场，旧存档再作废一次：16 → 17（目录 clear_farm_v17/）。
## 2026-11-11 虫子换成第三版名单 100 种（用户：“所有东西都换成最新版”），主管定旧档作废：17 → 18（目录 clear_farm_v18/），读到旧档提示“请开新档”。
func _save_version() -> int: return SaveGuard.CLEAR_SAVE_VERSION if _is_clear_farm() else Config.SAVE_VERSION
## 存档指纹的各项（2026-11-11 起含整份时钟配置：各季天气权重和固定天气日，改了会换指纹、旧档走升级）。
## 室内布局也参与版本识别：同名地图改布局时，旧档仍须走入口迁移；新档原位读回。
func _interior_layout_fingerprints() -> Dictionary:
	var out := {}
	for area in TileMaps.MAPS:
		if str(area).begins_with("room_"): out[area] = TileMaps.MAPS[area].fingerprint
	return out
func _fingerprint_inputs() -> Dictionary:
	return {"base":Config.fingerprint(),"world_objects":WorldObjects.fingerprint(),"map":ClearMap.fingerprint(),"version":16,"insects":Insects.VERSION,"capture_maps":InsectLife.config_hash(InsectLife.CAPTURE_VERSION),"fishing_maps":FarmFishing.configuration(3),"forage":Config.forage(),"greenhouse":[ClearMap.GREENHOUSE_TILES.position.x,ClearMap.GREENHOUSE_TILES.position.y,ClearMap.GREENHOUSE_TILES.size.x,ClearMap.GREENHOUSE_TILES.size.y],"home_layouts":FileAccess.get_file_as_string(HomeLayout.PATH).sha256_text(),"interior_layouts":_interior_layout_fingerprints(),"areas":World.AREAS.keys(),"clock":WeatherCalendar.template()}
func _save_fingerprint() -> String:
	if not _is_clear_farm(): return Config.fingerprint()
	if _map_fingerprint.is_empty():
		# 2026-11-05 起地图清单也算进指纹：地图删了或加了，旧存档走 _upgrade_clear_save（人在已删地图上的回农场等）。
		_map_fingerprint = JSON.stringify(_fingerprint_inputs()).sha256_text()
	return _map_fingerprint
## 这个存档的时钟配置：清透农场的天气随存档种子（和捕虫种子同源，见 runtime/weather_calendar.gd），旧功能农场照旧用默认配置。
func _clock_config(capture_seed: int) -> Dictionary:
	return WeatherCalendar.config(WeatherCalendar.seed_from_capture(capture_seed)) if _is_clear_farm() else Clock.defaults()
func _configure_farm(farm, seed_value: int) -> Dictionary:
	if _is_clear_farm(): return farm.configure_grid(Config.crops(), Config.fertilizers(), ClearMap.farm_grid_config(), seed_value)
	return farm.configure(Config.crops(), Config.fertilizers(), Config.plots(), seed_value)
func _valid_day_end_report(value: Variant, day: int, clock: Dictionary, migration: Dictionary) -> bool:
	if not _is_clear_farm(): return Migration.valid_report(value, day, clock, migration)
	if not value is Dictionary or not migration.is_empty(): return false
	if value.is_empty(): return day == 1
	if not Ledger._integer(value.get("shipping_income")): return false
	# 睡前结算（用户 2026-11-02）：出货明细与当天其他收入、花费；旧报告没有这三项。
	for key in ["earned","spent"]:
		if value.has(key) and not Ledger._integer(value.get(key)): return false
	if value.has("shipped") and (not value.shipped is Array or value.shipped.any(func(line): return not line is Dictionary or line.size()!=5 or not Config.has_item(str(line.get("item_id",""))) or not Ledger._integer(line.get("quality"),0,3) or not Ledger._integer(line.get("quantity"),1) or not Ledger._integer(line.get("unit_price")) or not Ledger._integer(line.get("value")))): return false
	# 昨晚没长的果树（2026-11-15 照星露谷，周围一圈有东西挡着）：树种编号列表，旧报告没有这一项。
	if value.has("orchard_blocked") and (not value.orchard_blocked is Array or value.orchard_blocked.size()>10000 or value.orchard_blocked.any(func(x): return not x is String or not Config.orchard().has(x))): return false
	if value.has("origin"):
		var origin = value.origin
		if not origin is Dictionary or origin.size()!=3 or value.get("reason")=="sleep": return false
		var area = origin.get("area")
		if not area in World.AREAS.keys()+["mine","old_mine"]: return false
		var limit := int(Config.MINE_FLOORS) if area=="mine" else (int(OldMine.FLOORS) if area=="old_mine" else 0)
		if not Ledger._integer(origin.get("floor"),1 if limit>0 else 0,limit): return false
		if not origin.get("finder") in Village.ids()+[""]: return false
	var report = value.duplicate(true)
	report.erase("origin")
	for key in ["shipping_income","shipped","earned","spent","orchard_blocked"]: report.erase(key)
	# 报告里记的是结算那一刻恢复到的体力。体力上限白天会被奖励加高（黑川源藏 9 心谢礼 +20、鱼谱集齐 +10），加完以后昨晚的报告
	# 就比现在的上限低：按结算时的上限核对（不低于起始的 100、不高于现在的上限）。2026-11-10 社交闭环实走查出来的——
	# 原来领完这类奖励后只要有一条命令失败（状态要重建），当天所有命令包括睡觉都报 invalid_day_end_report。
	var max_then=float(clock.max_stamina)
	var restored=report.get("stamina")
	if restored is int or restored is float:
		var fraction=1.0 if str(report.get("reason",""))=="sleep" else 0.5
		if float(restored)<max_then*fraction and float(restored)>=Clock.LEGACY_START_STAMINA*fraction: max_then=float(restored)/fraction
	return Survival.valid_report(report, day, clock.max_hp, max_then, Config.items(), Config.survival_items(), _home_position()) and int(report.money_before)-int(report.medical_fee)<=Economy.Rules.LIMIT-int(value.shipping_income)

## d：这一版账本的域（命令里传；2026-11-15 起店主在不在用它的村民、时钟、社交算，不再整套重建村民，约 11～16 毫秒）。
func _clear_farm_action_guard(action: String, args: Dictionary, clock, s: Dictionary, d: Dictionary = {}) -> Dictionary:
	if not action in ["guide_mark","till","sow","water","fertilize","harvest","clear_withered","restore_soil","pave","unpave","refill","sleep","eat","buy","sell","ship","clear_obstacle","big_hit","nook_chest","fish_start","fish_finish","fish_free_slot","activity_discard","item_discard","rod_equip","rod_unequip","talk","gift","tree_plant","tree_harvest","tree_chop","animal_buy","animal_feed","animal_grazing","animal_care","animal_collect","quest_accept","quest_deliver","quest_claim","craft","cook","capture","feed","metamorphose","battle_start","battle_finish","temple_repair","upgrade_tool","learn_recipe","install_cookware","upgrade_house","chronicle_claim","festival_join","letter_read","fish_book_claim","expand_barn","repair_barn","pet_adopt","pet_care","pet_rename","forage_gather","naturalist_donate","naturalist_claim","order_deliver","burnt_chop","wild_chop","wind_pick","machine_place","machine_load","machine_collect","machine_take","chest_put","chest_take","chest_stack","choose_talent","repair_greenhouse","stone_flip","puddle_scoop","breed_start","breed_collect","honey_apply","honey_collect","tree_shake","bush_search","investigate_catch","npc_gift","mine_enter","mine_hit","mine_descend","mine_leave","old_mine_enter","old_mine_hit","old_mine_descend","old_mine_leave","lamp_place","lamp_take","lamp_catch","leaves_search","wish_complete","pet_fetch","altar_offer","errand_search","errand_complete","slot_move","backpack_upgrade","insect_fuse","insect_unfuse","insect_regen","insect_bag","insect_bag_buy","insect_store","insect_move","insect_put_all","insect_release","insect_name","insect_name_many","insect_cage_buy","museum_donate","museum_donate_insect","spirit_call","insect_train","match_start","match_dispatch","match_concede","gu_seal","gu_open","sheep_unlock","ranch_wish","charm_use","decor_buy","decor_place","decor_take","decor_style","pet_toy_buy","pet_follow","pet_gift","pet_pack_put","pet_pack_take","pet_dig","tile_map_save","dating_start","propose","story_finish","gate_open","festival_point","festival_game","wish_accept","main_story_finish","lore_read","ruin_task","relic_place","seed_bag_open","home_drawer_open","grandpa_dig","grandma_recipe_learn","keepsake_take","evaluation_request","evaluation_claim","boat_repair","letter_claim","letter_rebuy","shallow_search","log_roll","hollow_peek","capture_scare","trap_place","trap_collect","insect_trade","insect_learn","amber_revive","amber_sell","amber_specimen","rod_gift","wild_plant","tool_swing","debris_hit","drops_pick","furniture_toggle","trader_buy","trader_order","trader_collect","trader_cancel","trader_ack"]:
		return _fail("content_unavailable")
	# 营业时间里店主不在柜台（午饭、休息日、渔具摊坏天气）才说“店主不在”；关门时照旧是“打烊”。
	if SHOP_ACTIONS.has(action) and _site_near(SHOP_ACTIONS[action]) and Economy.shop_access(SHOP_ACTIONS[action],_economy_context(clock).merged({"nearby_shop":SHOP_ACTIONS[action]},true)).ok and not _guard_keeper(SHOP_ACTIONS[action],d): return _fail("shop_keeper_away")
	# 档案 §8: cookware bought in a shop goes straight into the kitchen, wherever it was bought.
	if action in ["upgrade_house","expand_barn","repair_greenhouse","repair_barn"]:
		if not _site_near("azhu_workshop"): return _fail("shop_location_required")
		var workshop = Economy.shop_access("azhu_workshop", _economy_context(clock).merged({"nearby_shop":"azhu_workshop"},true))
		if not workshop.ok: return workshop
	if action=="backpack_upgrade":
		if not _site_near("mira_grocery"): return _fail("shop_location_required")
		var grocery=Economy.shop_access("mira_grocery",_economy_context(clock).merged({"nearby_shop":"mira_grocery"},true))
		if not grocery.ok: return grocery
	if action=="insect_bag_buy":
		if not _site_near("ahu_insect_shop"): return _fail("shop_location_required")
		var bug_shop=Economy.shop_access("ahu_insect_shop",_economy_context(clock).merged({"nearby_shop":"ahu_insect_shop"},true))
		if not bug_shop.ok: return bug_shop
		if not _insect_unlocked(_snapshot()): return _fail("insect_locked")
	if action=="decor_buy":
		if not _site_near("azhu_workshop"): return _fail("shop_location_required")
		var workshop=Economy.shop_access("azhu_workshop",_economy_context(clock).merged({"nearby_shop":"azhu_workshop"},true))
		if not workshop.ok: return workshop
	if action in ["trader_buy","trader_order","trader_collect","trader_cancel","trader_ack"]:
		var tcfg := BoatTraderConfig.all()
		if _area != str(BoatTraderConfig.harbor_layout().get("area","shiomi_harbor")) or not _site_near(BoatTraderConfig.site_id()): return _fail("shop_location_required")
		var tsnap: Dictionary = clock.snapshot()
		var tday := int(tsnap.day); var tmin := int(floor(_village_precise_minute(clock)))
		var tfest := _festival_id(clock.calendar(), tday)
		if not BoatTraderDomain.is_shop_open(tcfg, tday, tmin, str(tsnap.weather), tfest): return _fail("shop_closed")
	if action in ["decor_place","decor_take","decor_style","insect_train"] and not _area in ["home",HomeLayout.UPSTAIRS]: return _fail("home_inside_required")
	if action in ["pet_adopt","sheep_unlock","ranch_wish","pet_toy_buy"]:
		if not _site_near("suhe_ranch"): return _fail("shop_location_required")
		var ranch=Economy.shop_access("suhe_ranch",_economy_context(clock).merged({"nearby_shop":"suhe_ranch"},true))
		if not ranch.ok: return ranch
	# 2026-11-11 去掉家门口菜单后宠物在宠物窝旁照料（家门口照旧能）。
	if action in ["pet_care","pet_rename","pet_fetch","pet_follow","pet_gift"] and (_area!=World.FARM or not (ClearMap.near_home(player_position,_cleared(s)) or ClearMap.near_pet_bed(player_position))): return _fail("home_out_of_reach")
	if action == "upgrade_tool":
		if not _site_near("laotie_blacksmith"): return _fail("shop_location_required")
		var access = Economy.shop_access("laotie_blacksmith", _economy_context(clock).merged({"nearby_shop":"laotie_blacksmith"},true))
		if not access.ok: return access
	if action == "fish_book_claim":
		if not _site_near("laozhou_fishing"): return _fail("shop_location_required")
		var access=Economy.shop_access("laozhou_fishing",_economy_context(clock).merged({"nearby_shop":"laozhou_fishing"},true))
		if not access.ok: return access
	# 惊蛰宫修复（2026-11-07 主线）：在祭坛的修复牌前，或者站在那一处废墟前的木牌前都能修。
	if action=="altar_offer" and not ClearMap.near_temple(player_position): return _fail("temple_out_of_reach")
	if action=="temple_repair" and not ClearMap.near_temple(player_position) and MainStory.board_near(_area,player_position)!=str(args.get("id","")): return _fail("temple_out_of_reach")
	if action == "tree_plant":
		# 果树种在农场任何空地上（2026-11-15 照星露谷；六个果树位 orchard_0N 是默认位置，别的格用格编号，见 ClearMap.fruit_plot_at）：
		# 这一格空着、四周两格内没有别的树、周围一圈八格都空（_tree_plant_error，数值在总表 fruit_tree 一行）。
		var fruit_plot = args.get("plot_id")
		if not fruit_plot is String or not ClearMap.valid_fruit_plot(fruit_plot): return _fail("placement_denied")
		if player_position.distance_to(ClearMap.orchard_center(fruit_plot)) > ClearMap.REACH: return _fail("plot_out_of_reach")
		var plant_error := _tree_plant_error(s,int(clock.snapshot().day),ClearMap.fruit_tile(fruit_plot),"fruit")
		if plant_error != "": return _fail(plant_error)
	if action in ["tree_harvest","tree_chop"]:
		var tree = s.orchard.trees.get(args.get("tree_id", "")) if args.get("tree_id") is String else null
		if not tree is Dictionary: return _fail("unknown_tree")
		if player_position.distance_to(ClearMap.orchard_center(str(tree.plot))) > ClearMap.REACH: return _fail("plot_out_of_reach")
		# 用什么砍（2026-11-15 照星露谷）：不传是斧头；刚种下的树苗也能用锄头挖起（总表 fruit_tree.dig_up），锄头得在身上。
		if action == "tree_chop" and args.has("tool_id"):
			if not args.tool_id is String or not (args.tool_id == "axe" or args.tool_id in WorldObjects.fruit_tree().dig_tools): return _fail("wrong_tool")
			if _quantity(args.tool_id) < 1: return _fail("tool_required")
	if action == "order_deliver" and (_area != ClearMap.ORDER_BOARD.area or player_position.distance_to(Vector2(ClearMap.ORDER_BOARD.position[0], ClearMap.ORDER_BOARD.position[1])) > float(ClearMap.ORDER_BOARD.reach)): return _fail("order_board_out_of_reach")
	if (action == "battle_start" or (action == "match_start" and str(args.get("mode",""))=="trainer")) and args.has("trainer_id"):
		if not args.trainer_id is String or not Config.TRAINERS.has(args.trainer_id): return _fail("unknown_trainer")
		if Config.TRAINERS[args.trainer_id].has("trial"):
			if int(s.get("mine",{}).get("floor",0))!=int(Config.TRAINERS[args.trainer_id].trial): return _fail("trial_floor_required")
			if args.has("wager_id"): return _fail("wager_not_allowed")
		elif Config.TRAINERS[args.trainer_id].get("festival",false):
			var cup=_festival_today(clock)
			if cup.get("id","")!="bug_cup" or not cup.open: return _fail("no_festival_today")
			if not _at_festival(cup): return _fail("festival_out_of_reach")
			if args.has("wager_id"): return _fail("wager_not_allowed")
		elif not _site_near("ahu_insect_shop"): return _fail("shop_location_required")
	if action in ["honey_apply","honey_collect","tree_shake"]:
		var key = args.get("tree_key")
		if not key is String: return _fail("unknown_tree")
		var place = _tree_place(key)
		if place.area=="" or place.area!=_area or player_position.distance_to(place.position)>HONEY_REACH: return _fail("tree_out_of_reach")
		if action=="honey_apply" and place.area!=World.FARM and not World.active_wild_tree(place.area,int(str(key).get_slice("|",1))): return _fail("unknown_tree")
	if action == "puddle_scoop":
		var puddle = args.get("puddle_id")
		if not puddle is String or not ClearMap.PUDDLE_SPOTS.has(puddle): return _fail("unknown_puddle")
		if _area != ClearMap.puddle_area(puddle) or player_position.distance_to(ClearMap.puddle_spot(puddle)) > ClearMap.STONE_REACH: return _fail("puddle_out_of_reach")
	if action in ["shallow_search","log_roll","hollow_peek"]:
		var spot = _shallow_spot(str(args.get("spot_id",""))) if action=="shallow_search" else _log_spot(str(args.get("log_id",""))) if action=="log_roll" else _hollow_spot(str(args.get("tree_key","")))
		if spot.is_empty(): return _fail("no_search_spot")
		if _area != spot.area or player_position.distance_to(spot.position) > ClearMap.STONE_REACH: return _fail("search_out_of_reach")
	if action == "leaves_search":
		var pile = _leaf_pile(str(args.get("pile_id","")))
		if pile.is_empty(): return _fail("no_leaves")
		if _area != pile.area or player_position.distance_to(pile.position) > ClearMap.STONE_REACH: return _fail("leaves_out_of_reach")
	if action=="trap_collect":
		var trap = s.get("traps",{}).get(str(args.get("trap_id","")),{})
		if trap.is_empty(): return _fail("no_trap")
		if _area != str(trap.area) or player_position.distance_to(Vector2(float(trap.x),float(trap.y))) > HONEY_REACH: return _fail("trap_out_of_reach")
	if action in ["lamp_take","lamp_catch"]:
		var lamp = s.get("lamps",{}).get(str(args.get("lamp_id","")),{})
		if lamp.is_empty(): return _fail("no_lamp")
		if _area != str(lamp.area) or player_position.distance_to(Vector2(float(lamp.x),float(lamp.y))) > HONEY_REACH: return _fail("lamp_out_of_reach")
	if action == "lamp_place" and (not _area in LAMP_AREAS or not World.walkable(_area,player_position,_cleared(s))): return _fail("lamp_place_wild")
	if action == "mine_enter":
		if _area != ClearMap.TEMPLE_SITE.area or not ClearMap.near_temple(player_position): return _fail("temple_out_of_reach")
	if action == "old_mine_enter":
		if _area != ClearMap.OLD_MINE_SITE.area or not ClearMap.near_old_mine(player_position): return _fail("old_mine_out_of_reach")
	# 捕虫笼（2026-11-12）：笼子超出（满了又来一只、还没选放走哪只）时不能再得新虫；在设备跟前收虫，笼子满了就收不了。
	# 只读捕虫笼、笼里的虫这两项（2026-11-15：原来每条命令都为这个整份复制一遍存档，存档越大越慢，第 113 天的存档约 2.5 毫秒）。
	if _is_clear_farm():
		var cage=_sfield("insect_cage",Ledger._BAD)
		if not is_same(cage,Ledger._BAD):
			var cage_state: Dictionary={"insect_cage":cage}
			if cage_state.insect_cage.get("over",false) and action in CAGE_BLOCKED: return _fail("cage_full")
			if action in ["breed_collect","amber_revive","gu_open"] and _sfield("insect_storage",{}).size()>=_cage_cap(cage_state): return _fail("cage_full")
	if action == "rod_gift":
		# 第 2 天起渔具摊送竿（2026-11-12 开局与玩法解锁）：滨野庄吉当面给，营业时间、店主在柜台才行，只给一次。
		if _snapshot().has("rod_gift"): return _fail("rod_gift_received")
		if int(clock.snapshot().day) < ROD_GIFT.day: return _fail("rod_gift_not_yet")
		if not _site_near("laozhou_fishing"): return _fail("shop_location_required")
		var rod_access=Economy.shop_access("laozhou_fishing",_economy_context(clock).merged({"nearby_shop":"laozhou_fishing"},true))
		if not rod_access.ok: return rod_access
		if not _guard_keeper("laozhou_fishing",d): return _fail("shop_keeper_away")
	if action == "npc_gift":
		var gift = args.get("gift_id")
		if not gift is String or not Config.NPC_GIFTS.has(gift): return _fail("unknown_gift")
		if not _site_near(str(Config.NPC_GIFTS[gift].site)): return _fail("shop_location_required")
		# 开局与玩法解锁（2026-11-12 主管定）：见面礼由店主当面给，营业时间、店主在柜台才行。
		var gift_shop=str(Config.NPC_GIFTS[gift].site)
		var gift_access=Economy.shop_access(gift_shop,_economy_context(clock).merged({"nearby_shop":gift_shop},true))
		if not gift_access.ok: return gift_access
		if not _guard_keeper(gift_shop,d): return _fail("shop_keeper_away")
	if action == "bush_search":
		var bush = args.get("bush_id")
		if not bush is String or not ClearMap.BUSH_SPOTS.has(bush): return _fail("unknown_bush")
		if _area != ClearMap.bush_area(bush) or player_position.distance_to(ClearMap.bush_spot(bush)) > ClearMap.STONE_REACH: return _fail("bush_out_of_reach")
	if action == "stone_flip":
		var stone = args.get("stone_id")
		if not stone is String or not ClearMap.STONE_SPOTS.has(stone): return _fail("unknown_stone")
		if _area != ClearMap.stone_area(stone) or player_position.distance_to(ClearMap.stone_spot(stone)) > ClearMap.STONE_REACH: return _fail("stone_out_of_reach")
	if action == "forage_gather":
		var spot = args.get("spot_id")
		if not spot is String or not ClearMap.FORAGE_SPOTS.has(spot): return _fail("unknown_point")
		if _area != ClearMap.forage_area(spot) or player_position.distance_to(ClearMap.forage_spot(spot)) > maxf(ClearMap.FORAGE_REACH,_pet_reach(s)): return _fail("forage_out_of_reach")
	# 牧棚室内（2026-11-09）：在棚里也能照顾动物、喂干草、开关放牧。
	if action in ["animal_feed","animal_grazing","animal_care","animal_collect"]:
		if _barn_old(s): return _fail("barn_not_repaired")
		if not _area in World.BARNS and not ClearMap.near_pen(player_position): return _fail("pen_out_of_reach")
	# 灶台按互动键做料理（2026-11-09）：站在家里灶台旁边也能做；家门口照旧能做（旧流程、测试用）。
	var at_stove = action == "cook" and _near_stove(s)
	# 博物笔记在家里书架上翻（2026-11-11 去掉家门口菜单；档案 §17 本来就是“家里的书架”），在屋里任何地方都能交、领。
	var at_shelf = action in ["naturalist_donate","naturalist_claim"] and (_area in Museum.AREAS if _museum_built() else _area in ["home","home_2f"])
	# 制作台按互动键制作（2026-11-11 主管定）：站在家里制作台旁边也能做；家门口照旧能做。
	var at_bench = action == "craft" and _near_home_piece(s,"decor_workbench")
	# 2026-11-13 主管定：博物馆建好后，博物笔记改在馆里佐伯史郎的服务台交、领（家里书架不再收）；馆没建好照旧在家里。
	if action in ["naturalist_donate","naturalist_claim"] and _museum_built():
		if not _museum_reach(""): return _fail("museum_out_of_reach")
	elif action in ["craft","cook","naturalist_donate","naturalist_claim"] and not at_stove and not at_shelf and not at_bench and not ClearMap.near_home(player_position, _cleared(s)): return _fail("home_out_of_reach")
	var cleared = _cleared(s)
	var farm_only = ["till","sow","water","fertilize","harvest","clear_withered","restore_soil","clear_obstacle","tree_plant","tree_harvest","tree_chop","animal_feed","animal_grazing","animal_care","animal_collect","craft","cook","naturalist_donate","naturalist_claim"]
	# 温室修好后在温室屋里耕种（屋里的格子坐标和农场一样，只认温室苗床）；牧棚里照顾动物（2026-11-09）。
	var plot_actions = ["till","sow","water","fertilize","harvest","clear_withered","restore_soil"]
	var indoor_ok = at_stove or at_shelf or at_bench or (_area == "greenhouse" and action in plot_actions and args.get("plot_id") is String and ClearMap.greenhouse_tile(ClearMap.tile_from_id(args.plot_id))) or (_area in World.BARNS and action in ["animal_feed","animal_grazing","animal_care","animal_collect"])
	if action in farm_only and _area != World.FARM and not indoor_ok: return _fail("wrong_area")
	if action in plot_actions and _area == World.FARM and args.get("plot_id") is String and ClearMap.greenhouse_tile(ClearMap.tile_from_id(args.plot_id)): return _fail("greenhouse_inside_required")
	# 床按互动键睡觉（2026-11-09）：站在家里（含二楼）自己的床旁边也能睡；家门口照旧能睡（家里没床时用）。
	var at_bed = action == "sleep" and _near_bed(s)
	if action == "sleep" and clock.snapshot().pending.is_empty() and _area != World.FARM and not at_bed: return _fail("home_out_of_reach")
	if action in ["temple_repair","altar_offer"] and _area != ClearMap.TEMPLE_SITE.area: return _fail("temple_out_of_reach")
	# 融合改在惊蛰宫进行（用户 2026-11-02）。
	if action in ["insect_fuse","insect_unfuse"] and not near_fusion_altar(): return _fail("temple_out_of_reach")
	# 家里的储物箱（2026-11-11 主管定）：箱子编号 HomeLayout.STORAGE，站在储物箱旁边存取。
	if action in ["chest_put","chest_take","chest_stack"] and str(args.get("plot_id",""))==HomeLayout.STORAGE:
		if not _near_home_piece(s,"decor_storage"): return _fail("storage_out_of_reach")
	elif action in ["machine_place","machine_load","machine_collect","machine_take","chest_put","chest_take","chest_stack","breed_start","breed_collect","gu_seal","gu_open","amber_revive"]:
		if not _area in [World.FARM, "greenhouse"]: return _fail("wrong_area")
		if _area == "greenhouse" and not s.has("greenhouse"): return _fail("greenhouse_locked")
		var plot = args.get("plot_id")
		var spot = ClearMap.machine_spot(plot) if plot is String else {}
		if spot.is_empty(): return _fail("invalid_plot")
		if spot.area != _area: return _fail("placement_denied" if action == "machine_place" else "wrong_area")
		var tile: Vector2i = spot.tile
		if player_position.distance_to(ClearMap.tile_center(tile)) > ClearMap.REACH: return _fail("plot_out_of_reach")
		var placed = s.get("machines", {}).has(plot)
		if action == "machine_place":
			if placed: return _fail("machine_here")
			if _area == World.FARM:
				if ClearMap.greenhouse_tile(tile) or s.farm.plots.has(plot) or ClearMap.reserved(tile) or _barn_blocks_plot(s,_area,tile) or not ClearMap.walkable(ClearMap.tile_center(tile), _cleared(s)) or _barn_blocks_walk(s,_area,ClearMap.tile_center(tile)): return _fail("placement_denied")
			else:
				if s.farm.plots.has(plot) or not ClearMap.greenhouse_placeable(tile): return _fail("placement_denied")
		elif not placed: return _fail("no_machine")
		elif action in ["chest_put","chest_take","chest_stack"] and Config.chest_slots(str(s.machines[plot].device))<1: return _fail("not_a_chest")
		elif action in ["breed_start","breed_collect"] and s.machines[plot].device != "breeding_box": return _fail("not_a_breeding_box")
		elif action in ["gu_seal","gu_open"] and s.machines[plot].device != "gu_jar": return _fail("not_a_gu_jar")
	if action in ["till","sow"] and args.get("plot_id") is String and s.get("machines", {}).has(args.plot_id): return _fail("machine_here")
	# 种着树的格（2026-11-15 起果树、野树种子能种在农场任何空地上）不能耕、不能摆设备。
	if action in ["till","sow","machine_place"] and _area == World.FARM and args.get("plot_id") is String and _debris_tree_cells(s).has(ClearMap.tile_from_id(args.plot_id)): return _fail("tree_here")
	if action in ["till","sow"] and args.get("plot_id") is String and ClearMap.greenhouse_tile(ClearMap.tile_from_id(args.plot_id)) and not s.has("greenhouse"): return _fail("greenhouse_locked")
	if action == "wind_pick":
		var drop = _wind_drop(args.get("drop_id"), s, clock)
		if drop.is_empty(): return _fail("no_wind_drop")
		if drop.area != _area or player_position.distance_to(Vector2(drop.x, drop.y)) > maxf(ClearMap.FORAGE_REACH,_pet_reach(s)): return _fail("forage_out_of_reach")
	if action == "pet_dig":
		var spot = {}
		for t in _pet_treasure_projection(s, clock):
			if t.id == args.get("treasure_id"): spot = t
		if spot.is_empty(): return _fail("no_treasure")
		if spot.area != _area or player_position.distance_to(Vector2(spot.x, spot.y)) > ClearMap.FORAGE_REACH: return _fail("forage_out_of_reach")
	if action == "big_hit":
		# 固定大障碍（2026-11-16 工具五级）：在这张图、没打开、够得着、拿着对的工具（工具得在身上）、等级够。
		var bid = args.get("id"); var btool = args.get("tool_id")
		if not bid is String or not btool is String: return _fail("no_big_obstacle")
		var bo = World.big_by_id(bid)
		if bo.is_empty() or str(bo.area) != _area or s.get("big_obstacles", {}).get("cleared", {}).has(bid): return _fail("no_big_obstacle")
		if not _area_swing and World.big_distance(bo, player_position) > ClearMap.REACH + 8.0: return _fail("plot_out_of_reach")
		if not btool in WorldObjects.tools(str(bo.kind)): return _fail("wrong_tool")
		if _quantity(btool) < 1: return _fail("tool_required")
		if int(s.get("production", {}).get("tools", {}).get(btool, 0)) < WorldObjects.min_level(str(bo.kind)): return _fail("tool_too_weak")
	if action == "nook_chest":
		# 大障碍后面角落里的旧宝箱（2026-11-17）：这张图、障碍已打开、没开过、够得着。
		var cid = args.get("id")
		if not cid is String: return _fail("no_nook_chest")
		var co = World.big_by_id(cid)
		if co.is_empty() or co.chest.is_empty() or str(co.area) != _area: return _fail("no_nook_chest")
		if s.get("big_obstacles", {}).get("chests", {}).has(cid): return _fail("nook_chest_opened")
		if not s.get("big_obstacles", {}).get("cleared", {}).has(cid): return _fail("nook_chest_blocked")
		if player_position.distance_to(Vector2(co.chest.cell) * 16.0 + Vector2(8, 8)) > ClearMap.REACH + 8.0: return _fail("plot_out_of_reach")
	if action == "debris_hit":
		# 每天补的杂物（2026-11-13）：在这张图、够得着、拿着能打它的工具（工具得在身上）。
		var dkey = args.get("key"); var dtool = args.get("tool_id")
		if not dkey is String or not dtool is String: return _fail("no_debris")
		var dp = WildDebris.parse_key(dkey)
		if dp.is_empty() or str(dp.area) != _area: return _fail("no_debris")
		var spot_rec = _debris_now(s,int(clock.snapshot().day)).spots.get(dkey)
		if not spot_rec is Dictionary: return _fail("no_debris")
		if not _area_swing and player_position.distance_to(Vector2(dp.cell)*16.0+Vector2(8,8)) > ClearMap.REACH: return _fail("plot_out_of_reach")
		# 用手捡的（贝壳，2026-11-14）：tool_id 传 "hand"，不要工具
		if dtool == "hand":
			if not WildDebris.KINDS[str(spot_rec.kind)].get("hand", false): return _fail("wrong_tool")
		else:
			if not dtool in WildDebris.KINDS[str(spot_rec.kind)].tools: return _fail("wrong_tool")
			if _quantity(dtool) < 1: return _fail("tool_required")
	if action == "wild_plant":
		var plant_key = args.get("tree_key"); var seed_id = args.get("item_id")
		if not plant_key is String or not _is_wood(plant_key): return _fail("no_wild_tree")
		if not plant_key.begins_with(World.FARM+"|") and not World.active_wild_tree(plant_key.get_slice("|",0),int(plant_key.get_slice("|",1))): return _fail("no_wild_tree")
		if not seed_id is String or ClearMap.seed_species(seed_id) == "": return _fail("not_a_tree_seed")
		if _quantity(seed_id) < 1: return _fail("item_required")
		var spot = _wild_place(plant_key)
		if spot.area != _area or player_position.distance_to(spot.position) > ClearMap.REACH: return _fail("plot_out_of_reach")
		# 农场空地（2026-11-15 照星露谷）：能种树的地、这一格上什么都没有；野树种子不查旁边（总表 plant_spacing 0），长成时再看旁边有没有大树。
		if plant_key.begins_with(World.FARM+"|"):
			var seed_error := _tree_plant_error(s,int(clock.snapshot().day),ClearMap.tile_from_id(plant_key.substr(World.FARM.length()+1)),"wild")
			if seed_error != "": return _fail(seed_error)
		elif _wild_stage(s,plant_key,int(clock.snapshot().day)) != "empty": return _fail("wild_spot_taken")
	if action == "wild_chop":
		var key = args.get("tree_key")
		if not key is String or not _is_wood(key): return _fail("no_wild_tree")
		if not key.begins_with(World.FARM+"|") and not World.active_wild_tree(key.get_slice("|",0),int(key.get_slice("|",1))): return _fail("no_wild_tree")
		if s.get("lightning",{}).get("burnt",{}).has(key): return _fail("burnt_tree")
		var place = _wild_place(key)
		if place.area != _area or player_position.distance_to(place.position) > ClearMap.REACH: return _fail("plot_out_of_reach")
		# 各段按总表哪一行除掉（2026-11-15 照星露谷）：冒芽、小苗什么工具都行，小树、大树、树桩要斧头；空地没东西可砍。
		var chop_rule := WorldObjects.wild_stage_rule(_wild_stage(s,key,int(clock.snapshot().day)))
		if chop_rule.is_empty(): return _fail("no_wild_tree")
		var chop_tool = args.get("tool_id","axe")
		if not chop_tool is String or not chop_tool in chop_rule.tools: return _fail("wrong_tool")
		if args.has("tool_id") and _quantity(chop_tool) < 1: return _fail("tool_required")
		if int(s.get("production",{}).get("tools",{}).get(chop_tool,0)) < int(chop_rule.min_level): return _fail("tool_too_weak")
	if action == "burnt_chop":
		var key = args.get("tree_key")
		if not key is String or not s.get("lightning",{}).get("burnt",{}).has(key): return _fail("no_burnt_tree")
		var at = _tree_place(key)
		if at.area != _area or player_position.distance_to(at.position) > ClearMap.REACH: return _fail("plot_out_of_reach")
	if action == "tool_swing":
		# 挥一下工具（2026-11-12 工具手感）：空挥扣体力、蓄力按档加体力；工具要在背包里，蓄力不超过这把工具的等级。
		var swing_tool = str(args.get("tool_id",""))
		# 工具等级直接读这次命令的生产存档（2026-11-13 卡顿修复：原来为查等级整份重建全部的域，空挥一下多 25 毫秒）。
		if not Config.SWING_STAMINA.has(swing_tool): return _fail("unknown_tool")
		if _quantity(swing_tool) < 1: return _fail("tool_required")
		if not args.get("charge",0) is int or int(args.get("charge",0)) < 0 or int(args.get("charge",0)) > Config.max_charge(swing_tool, int(s.get("production",{}).get("tools",{}).get(swing_tool,0))): return _fail("invalid_charge")
		if not args.get("empty",false) is bool: return _fail("invalid_command_args")
	if action == "clear_obstacle":
		if not args.get("plot_id") is String or not args.get("tool_id") is String: return _fail("invalid_plot")
		if s.get("lightning",{}).get("burnt",{}).has("farm|"+str(args.plot_id)): return _fail("burnt_tree")
		var target = ClearMap.tile_from_id(args.plot_id)
		var kind = ClearMap.obstacle_at(target, cleared)
		if kind.is_empty() and _fruit_stump_at(s,target)!="": kind = "tree_stump"  # 果树砍倒留的树桩（2026-11-15）
		if kind.is_empty(): return _fail("no_obstacle")
		if not _area_swing and player_position.distance_to(ClearMap.tile_center(target)) > ClearMap.REACH: return _fail("plot_out_of_reach")
		if not (ClearMap.tool_fits(kind, args.tool_id) if ClearMap.OBSTACLES.has(kind) else args.tool_id in WorldObjects.tools(kind)): return _fail("wrong_tool")
		# 大树桩、大倒木要升过级的斧头（2026-11-14 照星露谷）
		if int(s.get("production",{}).get("tools",{}).get(args.tool_id,0)) < int(_obstacle_rule(s,str(args.plot_id),kind).get("min_level",0)): return _fail("tool_too_weak")
		if args.tool_id == "hoe" and _quantity("hoe") < 1: return _fail("tool_required")
		if args.tool_id == SICKLE and _quantity(SICKLE) < 1: return _fail("tool_required")
		return {"ok":true}
	if action in ["till","sow","water","fertilize","harvest","clear_withered","restore_soil"]:
		if not args.get("plot_id") is String: return _fail("invalid_plot")
		var tile = ClearMap.tile_from_id(args.plot_id)
		if not ClearMap.cultivable(tile, cleared) or (action == "till" and (ClearMap.reserved(tile) or _barn_blocks_plot(s,_area,tile))) or _fruit_stump_at(s,tile)!="": return _fail("not_cultivable")
		if action == "till" and _area == World.FARM and _is_paved(s, _area, tile): return _fail("already_paved")
		if action == "till" and _area == World.FARM and _live_farm_grass(int(clock.snapshot().day),tile): return _fail("not_cultivable")
		if not _area_swing and player_position.distance_to(ClearMap.tile_center(tile)) > ClearMap.REACH: return _fail("plot_out_of_reach")
		var tool = "hoe" if action in ["till","clear_withered"] else "watering_can" if action == "water" else ""
		if tool != "" and _quantity(tool) < 1: return _fail("tool_required")
	if action in ["pave", "unpave"]:
		if _area != World.FARM: return _fail("wrong_area")
		if not args.get("plot_id") is String: return _fail("invalid_plot")
		var tile = ClearMap.tile_from_id(args.plot_id)
		var f: Dictionary = TileMaps.facts(_area)
		if not _pave_tile_fits(f, tile): return _fail("invalid_plot")
		if not _area_swing and player_position.distance_to(ClearMap.tile_center(tile)) > ClearMap.REACH: return _fail("plot_out_of_reach")
		if action == "pave":
			var item_id = args.get("item_id", "")
			if not item_id is String or TileMaps.Defs.floor_for_item(item_id) == "": return _fail("unknown_item")
			if _quantity(item_id) < 1: return _fail("item_required")
			var reason := _pave_cell_error(s, f, tile, cleared, int(clock.snapshot().day))
			if reason != "": return _fail(reason)
		else:
			if not _is_paved(s, _area, tile): return _fail("not_paved")
	if action == "refill":
		# 家门口的水井也能打水（2026-11-11 主管定）；雨水桶（农用设备，2026-11-11）旁边也能补水。
		var near_water = (ClearMap.near_water(player_position, cleared) or ClearMap.near_well(player_position)) if _area == World.FARM else World._water_near(_area, player_position, Vector2.ZERO) != ""
		if not near_water and _area in [World.FARM, "greenhouse"]: near_water = _near_refill(s)
		if not near_water: return _fail("water_out_of_reach")
		if _quantity("watering_can") < 1: return _fail("tool_required")
	if action == "sleep" and clock.snapshot().pending.is_empty() and not at_bed and not ClearMap.near_home(player_position, cleared): return _fail("home_out_of_reach")
	return {"ok":true}
## 站在家里灶台旁边（灶台固定，见 runtime/home_layout.gd）。
func _near_stove(s: Dictionary) -> bool:
	return _is_clear_farm() and _area == "home" and HomeLayout.stove_distance(int(s.get("production",{}).get("house",0)),_area,player_position) < INF
## 站在家里（含二楼）自己的床旁边：床是能挪的家具，摆在哪就在哪睡（离床边不到 12 像素）。
func _near_bed(s: Dictionary) -> bool:
	if not _is_clear_farm() or not _area in ["home",HomeLayout.UPSTAIRS]: return false
	var home: Dictionary=s.get("decor",{}).get(_area,{})
	for key in home:
		if not Config.is_bed(str(home[key])): continue
		var r=_decor_rect(key,str(home[key]))
		if Rect2(Vector2(r.position)*16,Vector2(r.size)*16).grow(HomeLayout.BED_REACH).has_point(player_position): return true
	return false
## 配偶房的摆设（2026-11-09，开发定·暂定，config/spouse_rooms.json）：结了婚、婚礼那天起，房子 2 级起一楼后屋的配偶房按配偶摆三件。
## 只是摆设（不挡路、不进背包）；那几格原来摆着玩家家具的那件不摆，玩家家具也不能再摆上去。返回 [{npc, name, color, rect: [x, y, 宽, 深]}]。
func _spouse_room(s: Dictionary) -> Array:
	var out=[]
	if not _is_clear_farm() or not s.get("social") is Dictionary: return out
	var day=int(s.get("farm",{}).get("day",0)); var spouse=""
	for id in s.social.get("npcs",{}):
		var n=s.social.npcs[id]
		if str(n.get("relationship",""))=="married" and int(n.get("wedding_day",0))>0 and int(n.wedding_day)<=day: spouse=str(id)
	var home: Dictionary=s.get("decor",{}).get("home",{})
	for piece in HomeLayout.spouse_pieces(int(s.get("production",{}).get("house",0)),spouse):
		var rect: Rect2i=piece.rect
		if home.keys().any(func(k): return _decor_rect(k,str(home[k])).intersects(rect)): continue
		out.append({"npc":spouse,"name":piece.name,"color":piece.color,"art":piece.art,"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y]})
	return out
func _fail(code: String) -> Dictionary: return {"ok":false,"error":code}
## 账本里体力最多能到多少（清透农场）：体力上限会被奖励加高（黑川源藏 9 心谢礼 +20、鱼谱集齐 +10），账本原来写死 100，
## 上限一加，睡觉恢复体力就报 stamina_overflow、这一天永远结束不了（2026-11-10 社交闭环实走查出来的）。真正的上限由时钟管，
## 这里只留一个够用的顶。旧存档按旧指纹升级时配置整份换成这里的（_upgrade_clear_save），不用另做迁移。
const LEDGER_STAMINA_CEILING := 1000
func _ledger(identity: String = ""):
	var l=SessionLedger.new()
	var options={"capacity":48,"money":500}
	options.merge({"stamina":int(Clock.defaults_max_stamina()),"stamina_max":LEDGER_STAMINA_CEILING})
	l.configure(Config.items(),options,_save_id if identity=="" else identity)
	return l
func _farm_seed(identity: String) -> int: return identity.sha256_text().substr(0,15).hex_to_int()
func _domains(s: Dictionary = {}, identity: String = "") -> Dictionary:
	var farm_seed=_farm_seed(_save_id if identity=="" else identity)
	var f=Farm.new(); var p=Production.new(); var so=Social.new(); var c=Clock.new(); var ca=Capture.new(); var ins=Insects.new(InsectLife.core_config(),42); var shop=Commerce.new(); var orchard=Orchard.new(); var livestock=Livestock.new(); var progression_made=_progression_runtime(_save_id if identity=="" else identity); var progression=progression_made.runtime; var progress_view={}; var village=Village.new()
	var capture_version=InsectLife.CAPTURE_VERSION if _is_clear_farm() else 1
	var rules=InsectLife.capture_rules(capture_version)
	var points=InsectLife.capture_points(capture_version)
	var capture_seed=InsectLife.seed_for(_save_id if identity=="" else identity)
	for r in [_configure_farm(f,farm_seed),p.configure(Config.production()),so.configure(Config.social()),c.configure(_clock_config(capture_seed)),ca.configure(capture_seed,rules,points),shop.configure(Config.commerce()),orchard.configure(Config.orchard(),Config.forage() if _is_clear_farm() else {},87),livestock.configure(Config.livestock(),93),progression_made.result,village.configure(Config.village())]:
		if not r.ok: return r
	var first=InsectLife.begin_day(ca,1,"spring",c.snapshot().weather,capture_version)
	if not first.ok: return first
	if not s.is_empty():
		for k in ["farm","production","social","clock","capture","insects","commerce","orchard","livestock","progression","village"]:
			if not s.has(k): return _fail("missing_domain")
			if (k=="clock" and not s[k] is String) or (k!="clock" and not s[k] is Dictionary): return _fail("invalid_domain_type")
		var clock_doc=_parse_json(s.clock) if s.clock is String else null
		if not clock_doc is Dictionary or Ledger._encode(clock_doc.get("config",{}))!=Ledger._encode(_clock_config(capture_seed)): return _fail("clock_configuration_mismatch")
		if _is_clear_farm():
			if not s.get("insect_ecology") is Dictionary or s.insect_ecology.get("version")!=InsectLife.CAPTURE_VERSION: return _fail("invalid_insect_ecology")
			if not c.load_json(s.clock).ok or not Ledger._integer(s.insect_ecology.get("map_transition"),0,int(c.snapshot().day)): return _fail("invalid_insect_ecology")
			capture_version=InsectLife.rules_version(s.insect_ecology,int(c.snapshot().day))
			rules=InsectLife.capture_rules(capture_version); points=InsectLife.capture_points(capture_version)
		# 虫池的天气（2026-11-08 加的）不参与比较；以前的存档读进来换成现在带天气的虫池。
		if not s.capture is Dictionary or Ledger._encode(InsectLife.without_weather(s.capture.get("rules",{})))!=Ledger._encode(InsectLife.without_weather(rules)) or Ledger._encode(s.capture.get("points",{}))!=Ledger._encode(points): return _fail("capture_configuration_mismatch")
		var capture_state=s.capture
		if Ledger._encode(s.capture.get("rules",{}))!=Ledger._encode(rules):
			capture_state=s.capture.duplicate(true); capture_state.rules=rules.duplicate(true)
		for r in [f.load_snapshot(s.farm),p.load_snapshot(s.production),c.load_json(s.clock),ca.restore(capture_state),ins.load_snapshot(s.insects),shop.load_snapshot(s.commerce),orchard.load_snapshot(s.orchard),livestock.load_snapshot(s.livestock)]:
			if not r.ok: return r
		var r=so.restore(s.social,int(c.snapshot().day),HeartEvents.can_defer)
		if not r.ok: return r
		for id in Village.ids():
			var relationship=so.snapshot().npcs[id]
			# Only wishes with source content can be done; heart stories are not implemented yet（剧情系统是路线第 3 步）.
			# 交往、求婚、结婚 2026-11-07 起能存（交往要先完成 9 心心愿，好感核心自己核对）。
			if not relationship.wishes.all(func(w): return _is_clear_farm() and Config.WISH_INFO.get(id,{}).has(str(int(w)))): return _fail("unsupported_social_story_state")
		r=village.restore(s.village,_village_context(c,so))
		if not r.ok: return r
		var social_now=so.snapshot().npcs; var talks_now=village.snapshot().talks
		for id in Village.ids():
			if int(talks_now[id].day)!=int(social_now[id].talk_day): return _fail("npc_encounter_mismatch")
			# 好感剧情（2026-11-07）：好感核心记的剧情心级要和村民状态里看过的剧情一一对上。
			if village.seen_hearts(id)!=social_now[id].stories.map(func(x): return int(x)): return _fail("unsupported_social_story_state")
		var day=int(c.snapshot().day)
		if not InsectLife.valid_state(s.get("insect_ecology"),ins.snapshot(),ca.snapshot(),_save_id if identity=="" else identity,day): return _fail("invalid_insect_ecology")
		if not Migration.valid_marker(s.get("migration"),day): return _fail("invalid_migration_marker")
		if not _valid_day_end_report(s.get("last_day_end"),day,c.snapshot(),s.migration): return _fail("invalid_day_end_report")
		if not Economy.valid_manifest(s.get("shipping_manifest"),shop.snapshot(),s.migration): return _fail("invalid_shipping_manifest")
		if s.last_day_end.get("shipping_income")!=null and int(s.last_day_end.shipping_income)>int(shop.snapshot().shipped_total): return _fail("shipping_report_total_mismatch")
		if f.snapshot().day != day or ca.snapshot().day != day or ins.snapshot().day != day-1 or shop.snapshot().day != day or orchard.snapshot().day != day or livestock.snapshot().day != day: return _fail("calendar_mismatch")
		if f.snapshot().season!=c.calendar().season or ca.snapshot().season!=c.calendar().season or ca.snapshot().weather!=c.snapshot().weather or orchard.snapshot().season!=c.calendar().season or livestock.snapshot().minute>mini(int(c.snapshot().minute),1439): return _fail("calendar_mismatch")
		if not Ledger._integer(s.get("hay_store"),0,Config.MAX_HAY): return _fail("invalid_hay_store")
		var checked=_inspect_progression(progression,s.progression,identity)
		if not checked.ok: return checked
		progress_view=checked.view
		var history_check=_acquisition().validate(s.get("acquisition_history"))
		if not history_check.ok:return history_check
		if int(progress_view.day)!=day: return _fail("progression_calendar_mismatch")
		if not _unreleased_progression_locked(progress_view): return _fail("unsupported_progression_state")
		for key in progress_view.pages:
			if int(key)>=day: return _fail("progression_diary_day_mismatch")
		for tree in orchard.snapshot().trees.values():
			# 清透农场 2026-11-15 起果树能种在农场任何一格（格编号）；六个默认果树位照旧认 orchard_0N（旧存档里的树照旧读得进）。
			if not (tree.plot in Config.orchard_plots() or (_is_clear_farm() and ClearMap.valid_fruit_plot(str(tree.plot)))): return _fail("invalid_orchard_placement")
	# 每天随机刷新的点位按这个存档、这一天挑（2026-11-08，ClearMap.daily_context）。
	if _is_clear_farm(): ClearMap.daily_context(capture_seed,int(c.snapshot().day)); World.set_home_level(int(p.snapshot().house))
	return {"ok":true,"farm":f,"production":p,"social":so,"clock":c,"capture":ca,"insects":ins,"commerce":shop,"orchard":orchard,"livestock":livestock,"progression":progression,"progression_view":progress_view,"village":village}
func _inspect_progression(progression, saved: Variant, identity: String = "") -> Dictionary:
	# Reuse only an exact, previously validated pure projection. Untrusted load_game
	# always supplies identity and therefore always performs the complete inspector.
	# Guard canonical encoding so unsupported types cannot alias a cached JSON value.
	if not Ledger._json_safe(saved): return progression.inspect(saved)
	var key=progression._hash+"|"+(_save_id if identity=="" else identity)+"|"+Ledger._encode(saved)
	if identity=="" and _progression_inspection_cache.get("key","")==key:
		return _progression_inspection_cache.result.duplicate(true)
	var checked=progression.inspect(saved)
	if checked.ok: _progression_inspection_cache={"key":key,"result":checked.duplicate(true)}
	return checked
## 体力上限成长（用户 2026-11-13）：技能等级、修好的惊蛰宫、吃过的滋补料理算出该加的数（STAMINA_PER_*），减去存档里记的已加数（stamina_applied），
## 差额加进时钟的上限（硬封 1000）。旧档读到时按已达成的条件一次补齐；加上限的这一条命令返回里带 stamina_cap（gain、max）给界面弹提示。
func _stamina_cap_extra(s: Dictionary, d: Dictionary) -> int:
	var view: Dictionary=d.get("progression_view",{})
	var levels=0
	for skill in Config.ProgressRules.SKILLS: levels+=_skill_level({"progression_view":view},skill)
	var ruins=view.get("regions",{}).size()
	var tonics=0
	for id in s.get("tonics",[]):
		if id in Config.TONIC_DISHES: tonics+=1
	return levels*Config.STAMINA_PER_SKILL_LEVEL+ruins*Config.STAMINA_PER_RUIN+tonics*Config.STAMINA_PER_TONIC
func _sync_stamina_cap(s: Dictionary, d: Dictionary, result: Dictionary) -> void:
	if not _is_clear_farm(): return
	var need=_stamina_cap_extra(s,d)-int(s.get("stamina_applied",0))
	if need<=0: return
	var r=d.clock.raise_max_stamina(float(need))
	if not r.get("ok",false): return
	s["stamina_applied"]=int(s.get("stamina_applied",0))+need
	if float(r.get("raised",0.0))>0.0: result["stamina_cap"]={"gain":int(r.raised),"max":int(d.clock.snapshot().max_stamina)}
## normalize=false：不转文本读回（调用方紧接着提交前会整份转一遍，结果一样；2026-11-14 卡顿修复，省一次约 2.5 毫秒）。
## 各域的 snapshot() 都是深拷贝，之后改 s 不会改到域对象。
## 2026-11-15 存档越大越慢：命令里（normalize=false）这条命令没改的域不再整份复制，直接放账本里那一份（只读；随后的轻量记账
## 认出是同一份、原样沿用）。判断“没改”：域里的状态和账本那份逐项相等（引擎内建比较，类型严格，1 和 1.0 算不等，不等就照旧复制）。
## 之后还要改 s 里域数据的地方只有 _trim_history，它先复制再改。
func _save_domains(d: Dictionary, s: Dictionary, normalize: bool = true) -> Dictionary:
	var base=_command_base() if ledger!=null and not normalize else null
	for k in ["farm","production","social","capture","insects","commerce","orchard","livestock","village"]:
		if base is Dictionary and _domain_unchanged(k,d[k],base.get(k)): s[k]=base[k]
		else: s[k]=d[k].snapshot()
	s.erase("gathering")  # 旧杂草那套（gather_hit）2026-11-14 删了，旧档里的这一项不再留
	s.clock=d.clock.to_json()
	return JSON.parse_string(JSON.stringify(s)) if normalize else s
## 域对象的 snapshot() 和账本里存的 saved 一样（见 _save_domains）。农场的 snapshot() 另加一项 config_hash，逐项比；
## 捕虫的 snapshot() 是规整过的，状态里有带 .0 的数就判成改了（照旧复制，结果不变）。
func _domain_unchanged(k: String, obj: Object, saved: Variant) -> bool:
	var state=_domain_state_ref(obj)
	if state==null or not saved is Dictionary: return false
	if k=="farm":
		if obj._config.is_empty() or saved.size()!=state.size()+1 or state.has("config_hash") or not saved.get("config_hash") is String or saved.config_hash!=obj._config_hash: return false
		for key in state:
			if not saved.has(key) or typeof(saved[key])!=typeof(state[key]) or saved[key]!=state[key]: return false
		return true
	return typeof(state)==typeof(saved) and state==saved
## 新建人物（2026-11-09）：名字最多 8 个字、农场名最多 10 个字（去掉换行和首尾空白），性别只有 male、female。
## 2026-11-22 用户定删换装：主角只有默认那身；旧存档人物档案里的 look（换装记录）读进来直接丢掉，不报错。
static func clean_profile(p: Variant) -> Dictionary:
	var src: Dictionary = p if p is Dictionary else {}
	var nm := str(src.get("name", "")).replace("\n", "").replace("\r", "").strip_edges().left(8)
	var fm := str(src.get("farm", "")).replace("\n", "").replace("\r", "").strip_edges().left(10)
	var out := {"name": nm, "gender": "female" if str(src.get("gender", "")) == "female" else "male", "farm": fm}
	return out
static func _valid_profile(v: Variant) -> bool:
	if not v is Dictionary or v.keys().any(func(k): return not k in ["name", "gender", "farm", "look"]): return false
	return v.get("name", "") is String and v.get("farm", "") is String and str(v.get("gender", "male")) in ["male", "female"] and clean_profile(v).name == str(v.get("name", "")) and clean_profile(v).farm == str(v.get("farm", ""))
## 随身灯（2026-11-22 用户定删换装后）：背包里有哪几盏灯，自动带着最亮的那盏（config/carry_lamp_rules.json），没有返回 ""。
## 旧存档里的 wardrobe（换装拥有记录）不再读。
func carry_lamp() -> String:
	if ledger==null: return ""
	return CarryLamps.brightest(func(item: String) -> bool: return _quantity(item)>0)
## 这局的人物：名字、性别、农场名（旧存档没有，名字和农场名是空的、算男主角）。
func profile() -> Dictionary:
	return clean_profile(_sfield("profile", {}) if ledger != null else {})
func _apply_profile() -> void:
	var p := profile()
	HeartEvents.set_names(str(p.name), str(p.farm))
## 在建域之前取得身份；正式游戏仍使用加密随机，测试子类可给出可复现身份。
func _new_save_id() -> String:
	return "save:"+Crypto.new().generate_random_bytes(16).hex_encode()
## 清透农场开局的工具（用户 2026-11-12 定）：镰刀、锄头、镐子、斧头、水壶。镰刀是物品表的普通镰刀 tool_05_1。
const START_TOOLS := ["tool_05_1","hoe","pickaxe","axe","watering_can"]
## 家里床边的种子袋（用户 2026-11-12 定，像星露谷那样）：开局唯一的种子，照原来开局的数给芜菁种子 8、土豆种子 4；打开一次就收起来。
## 放在 0 级家里床右边一格（格坐标）；家具挪过来压住也照样能开。
## 第一晚屋里爷爷留下的旧家具（2026-11-13 主管第三轮：屋子太空）：开场演完（main_story_finish opening）时在默认家具外摆上
## 木桌、木椅、落地灯（暂用现有家具，蓑衣等旧物图以后补）；位置被占就就近挪，整屋摆不下的不给。直接开新档（测试、工具）不摆。
const FIRST_NIGHT_DECOR := [["decor_table", 3, 6], ["decor_chair", 5, 6], ["decor_lamp", 8, 2]]
const SEED_BAG := [["turnip_seed",8],["potato_seed",4]]
const SEED_BAG_TILE := Vector2i(3,4)
func seed_bag_spot() -> Vector2i:
	return SEED_BAG_TILE
## 爷爷的木桌（开场摆在 3,6，见 FIRST_NIGHT_DECOR）占的格子；玩家挪过桌子就跟着桌子走，桌子收起来了就还按 3,6 那一格。
const DRAWER_TILE := Vector2i(3,6)
func drawer_spot(s0 = null) -> Rect2i:
	var st = s0 if s0 is Dictionary else (_state_ro() if ledger!=null else {})
	var home: Dictionary = st.get("decor",{}).get("home",{}) if st is Dictionary else {}
	for key in home:
		if Config.decor_item(home[key])=="decor_table":
			var sz=Config.decor_size(home[key])
			return Rect2i(int(str(key).get_slice(",",0)),int(str(key).get_slice(",",1)),int(sz.x),int(sz.y))
	return Rect2i(DRAWER_TILE,Vector2i.ONE)
func new_game(person: Dictionary = {}) -> Dictionary:
	_seated={}
	_save_id=_new_save_id()
	var d=_domains()
	if not d.ok: return d
	var l=_ledger()
	var items=[]
	# 开局（用户 2026-11-12 定，docs/gameplay/开局与玩法解锁.md）：工具只有镰刀、锄头、镐子、斧头、水壶；种子放在家里床边的种子袋里（seed_bag），
	# 捕虫网、钓竿在捉虫、钓鱼解锁时拿到。旧测试世界（不是清透农场）照旧。
	for id in (START_TOOLS if _is_clear_farm() else ["hoe","net","watering_can","rod"]): items.append({"id":id,"quantity":1})
	# 旧测试世界的种子萝卜8/土豆4、鱼饵5为开发定（用户 2026-11-09 授权）。
	# 2026-11-12 数值会话定、主管交野外做：清透农场开局不送鱼饵（开局的竹竿挂不了饵），改成第一次买能挂饵的竿时渔具摊送 10 个蚯蚓（ROD_GIFT_BAIT）。
	for pair in [["water",_water_capacity(d)]]+([] if _is_clear_farm() else [["turnip_seed",8],["potato_seed",4],["bait",5],["leaf_feed",5],["peach_sapling",1],["hay",4]]): items.append({"id":pair[0],"quantity":pair[1]})
	var started=d.progression.plan_observation(d.progression.initial_snapshot(),1,"day_started",{},{"day":1})
	if not started.ok: return started
	var silent_items=[]
	for item in items:silent_items.append(item.id)
	var initial_history=_acquisition().observe(Acquisition.empty(),silent_items,[])
	if not initial_history.ok:return initial_history
	var initial={"fishing_state":FarmFishing.initial_state(),"acquisition_history":initial_history.candidate,"progression":started.candidate,"commands":{},"hay_store":0,"active_fish":"","active_battle":"","last_battle":{},"last_fish":{},"last_day_end":{},"shipping_manifest":Economy.manifest(1),"migration":{},"insect_ecology":InsectLife.initial_state(InsectLife.CAPTURE_VERSION if _is_clear_farm() else 1),"position":_home_position()}
	if _is_clear_farm(): initial["board_revision"]=Config.board_revision()
	if _is_clear_farm(): initial.clearing=_empty_clearing(); initial.area=World.FARM; initial["tool_tiers"]=5  # 工具五级记号（2026-11-16）
	# 床、书架、储物箱、制作台是玩家能挪的家具，新档照 0 级的默认位置摆好（2026-11-09 用户定）。
	if _is_clear_farm(): initial.decor={"home":HomeLayout.defaults(0)}; initial.home_layout=1
	# 开局背包两行 24 格（2026-11-11 主管定，玩家体验报告第 15 条：12 格里 6 格是工具，第 1 天钓两条鱼就满）；之后在杂货店升到 36、48 格。
	if _is_clear_farm(): initial.backpack=1
	# 开局牧棚是旧的（2026-11-12 开局与玩法解锁，主管定）：在森田木工坊修好后田所牧场才卖动物（BARN_REPAIR_COST）。
	if _is_clear_farm(): initial.barn_repair={"old":true}
	if _is_clear_farm(): initial.seed_bag=1 # 家里床边的种子袋还没打开（2026-11-12）
	if _is_clear_farm(): initial.drawer=1 # 爷爷木桌的抽屉还没拉开（2026-11-16）
	initial.profile=clean_profile(person)
	var s=_save_domains(d,initial)
	var r=l.commit_sequence(0,1,{},{"items":items},{NS:s})
	if not r.ok: return r
	ledger=l; _fish_capacity_rejected=""; fishing_session=null; battle_arena=null; player_position=_home_vector(); _area=World.FARM; _visited={World.FARM:true}; _weather_cache={"day":0,"seen":{}}; _elapsed=0
	_festival_activity_pending=0.0; _festival_activity_key=""
	_apply_profile()
	return {"ok":true}
func _snapshot() -> Dictionary: return ledger.domain_snapshot(NS) if ledger != null else {}
## 只读取用这一版账本的存档状态（2026-11-15 存档越大越慢）：不复制。_snapshot() 每次把整份存档深拷贝一遍（第 280 天的存档
## 一次几毫秒），一条命令前后取界面数据、田块、换图检查、主线状态原来要复制六七遍。只读的地方用这个；调用方不能改它，
## 交出去的东西（界面数据、返回值）里也不能直接放它里面的字典、数组（要放先复制），否则界面一改就改坏了账本。
## 测试 clear_farm_save_size 把账本状态整份设成只读再跑这些路径，查没有原地改、界面数据里没有夹带账本里的字典数组。
func _state_ro() -> Dictionary:
	if ledger == null: return {}
	var s = ledger.domain_ref(NS)
	if frozen_ledger and s is Dictionary: _freeze(s)
	return s if s is Dictionary else {}
## 命令里要改的存档副本（2026-11-15 存档越大越慢）：原来命令开头 _snapshot() 整份深拷贝（第 277 天的存档约 3～4 毫秒）。
## 下面这几项命令里只读、要改都是整份换新（各域由域对象改、最后 _save_domains 整份换；进度换成计划出来的候选；
## 杂物、雷击、信件改前先复制），直接放账本里那一份（只读）；其余各项照旧深拷贝。这几项占存档九成。
## 往这几项里原地写会改坏账本：测试打开 frozen_ledger（或环境变量 GG_FROZEN_LEDGER=1）时每次提交后把账本状态整份设成只读，原地写就报错。
const COMMAND_SHARED_KEYS := {"farm":true,"production":true,"social":true,"capture":true,"insects":true,"commerce":true,"orchard":true,"livestock":true,"village":true,"clock":true,"progression":true,"debris":true,"lightning":true,"letters":true}
func _command_snapshot() -> Dictionary:
	var base=_command_base()
	if frozen_ledger: _freeze(base)
	var s={}
	for k in base:
		var v=base[k]
		s[k]=v if COMMAND_SHARED_KEYS.has(k) or not (v is Dictionary or v is Array) else v.duplicate(true)
	return s
## 读档、睡觉（整份转文本读回）以后账本不知道规整过没有（_canon），第一条命令原来要把整份存档逐值规整一遍
## （第 277 天的存档三十多毫秒）。空闲帧里按时间预算一项项先规整好（_prepare_canon，结果和整份规整逐值相同），
## 第一条命令拿它当底（命令的副本、存回各域的比较、轻量记账都用它），提交时原样收下。没做完就照旧整份规整。
var _canon_ready := {}
func _canon_ready_ns() -> Variant:
	if ledger==null or int(_canon_ready.get("ledger",-1))!=ledger.get_instance_id() or not _canon_ready.get("done",false) or _canon_ready.get("bad",false): return null
	return _canon_ready.ns
## 命令要用的这一版存档：规整好的那份（有就用）或账本里的那份（只读）。
func _command_base() -> Dictionary:
	if ledger!=null and int(_canon.get("ledger",-1))!=ledger.get_instance_id():
		var ready=_canon_ready_ns()
		if ready!=null: return ready
	return _state_ro()
## 规整一批（不超过 budget_usec，至少一项），做了事返回 true。
func _prepare_canon(budget_usec: int) -> bool:
	if ledger==null: return false
	var id=ledger.get_instance_id()
	if int(_canon.get("ledger",-1))==id: return false
	if int(_canon_ready.get("ledger",-1))!=id:
		var ro=_state_ro()
		if ro.is_empty(): return false
		_canon_ready={"ledger":id,"ns":{},"src":ro,"keys":ro.keys(),"done":false}
	if _canon_ready.done: return false
	var src: Dictionary=_canon_ready.src
	var started=Time.get_ticks_usec()
	while not _canon_ready.keys.is_empty():
		var k=_canon_ready.keys.pop_back()
		if not (k is String or k is StringName):
			_canon_ready.done=true; _canon_ready.bad=true
			return true
		var c=Ledger._json_canonical(src[k],3)
		if is_same(c,Ledger._BAD):
			_canon_ready.done=true; _canon_ready.bad=true
			return true
		_canon_ready.ns[String(k)]=c
		if Time.get_ticks_usec()-started>=budget_usec: return true
	_canon_ready.done=true
	_canon_ready.erase("src")
	return true
var frozen_ledger := OS.get_environment("GG_FROZEN_LEDGER")=="1"
static func _freeze(v: Variant) -> void:
	if v is Dictionary:
		if v.is_read_only(): return
		for k in v: _freeze(v[k])
		v.make_read_only()
	elif v is Array:
		if v.is_read_only(): return
		for x in v: _freeze(x)
		v.make_read_only()
## 只读存档里的一项（2026-11-13 卡顿修复：原来很多地方为读一项整份复制全部存档状态，界面数据重建一次就要复制 7 遍，存档越大越慢）。
## 和 _snapshot().get(key, 默认) 结果一样（同样是复制出来的，改它不影响账本）。
func _sfield(key: String, default_value: Variant = null) -> Variant:
	return ledger.domain_field(NS, key, default_value) if ledger != null else default_value
func _context(d: Dictionary) -> Dictionary:
	var c=d.clock.snapshot()
	return {"day":int(c.day),"minute":int(c.minute),"season":d.clock.calendar().season,"festival":_festival(d.clock.calendar()),"unlocks":_naturalist_unlocks({"naturalist":_sfield("naturalist",{})}) if _is_clear_farm() and ledger!=null else [],"village_discount":_village_discount()}
## 2026-11-13 卡顿修复：命令失败（够不着、对方不在、材料不够等）原来会扔掉缓存的各域，下一帧整份重建约 50 毫秒。
## 失败时比对各域内容指纹（约 1 毫秒），一点没改就放回缓存；改过了照旧扔掉重建。
var _taken_domains={}
func command(action: String, args: Dictionary = {}) -> Dictionary:
	var outer_taken=_taken_domains
	_taken_domains={}
	var r=_command_impl(action,args)
	var taken=_taken_domains
	_taken_domains=outer_taken
	if not r.get("ok",false) and not taken.is_empty() and _tick_domains.is_empty() and ledger!=null and int(taken.ledger)==ledger.get_instance_id() and _domains_fingerprint(taken.d)==int(taken.fp):
		_tick_domains={"ledger":taken.ledger,"d":taken.d}
	return r
## 命令失败时判断借出去的域改没改用的指纹（约 1.2 毫秒），界面在动作后的空闲帧先算好（2026-11-14 卡顿第一档），
## 下一条命令借域时直接用；账本换了（推进时间、别的命令）就作废、借时照旧现算。
var _tick_fp := {}
## 2026-11-15：顺带做两件按时间预算分批的活（一次只做一件）：今天新补的杂物先规整好（见 _debris_ready）；
## 读档、睡觉以后整份存档先规整好（见 _prepare_canon）。界面在没有分帧同步的空闲帧和分帧收尾那步调。
## 返回这一帧做没做事（没活了界面再做自己的空闲活，2026-11-15）。
func prepare_idle(budget_usec: int = 4000) -> bool:
	if ledger==null: return false
	# 读档以后账本是新的：提交用的空引擎先配好（一次约 8 毫秒，原来在第一条命令里，2026-11-15 剩下的卡顿）。
	if ledger.warm(): return true
	if _prepare_debris_canon(budget_usec): return true
	if _prepare_canon(budget_usec): return true
	if int(_tick_domains.get("ledger",-1))!=ledger.get_instance_id() or int(_tick_fp.get("ledger",-1))==ledger.get_instance_id(): return false
	_tick_fp={"ledger":ledger.get_instance_id(),"fp":_domains_fingerprint(_tick_domains.d)}
	return true
## 白天轻量记账要的存档数据（2026-11-15 买卖卡顿修复）：结果和 Ledger._json_canonical({NS:s},1) 一样，只是这条命令没改的顶层项
## （和这一版账本里那一项完全相等、而且那一项已知是规整过的）直接沿用账本里那一份，不再逐值走一遍（整份规整新档约 2.8 毫秒、
## 第 113 天的存档 7～12 毫秒，大头是进度里只增不减的日记）。比较用引擎内建的 ==（类型严格：1 和 1.0、字符串和 StringName 值都算不等），
## 相等说明这一项规整出来就是账本里那一份；账本状态不原地改（sequenced_ledger.gd 的 share_engine），新旧账本共用没改的项。
## 哪些项规整过（_canon）：轻量记账提交后整份都是；推进时间、节日计时换了几项（with_domain_fields）就把那几项记成不知道；
## 别的方式换了账本（读档、睡觉、钓鱼丢格子、整份转文本读回、测试夹具）全不知道，照旧整份规整。
var _canon := {}
func _light_payload(s: Dictionary) -> Variant:
	var base=ledger.domain_ref(NS)
	var unknown: Dictionary={}
	if int(_canon.get("ledger",-1))==ledger.get_instance_id(): unknown=_canon.unknown
	else:
		# 读档、睡觉以后：空闲帧已整份规整好（_prepare_canon）就拿它当底，全部算规整过的（2026-11-15）。
		base=_canon_ready_ns()
		if base==null: return Ledger._json_canonical({NS:s},1)
	if not base is Dictionary or s.size()>10000: return Ledger._json_canonical({NS:s},1)
	var out={}
	for k in s:
		var key=k
		if not k is String:
			if not k is StringName: return Ledger._BAD
			key=String(k)
		# 预先规整好、这条命令原样放进来的那一份（_canon_adopt，见 _debris_ready）直接收下。
		var c=s[k] if _canon_adopt!=null and is_same(s[k],_canon_adopt) else (_canon_reuse(s[k],base[key],3) if not unknown.has(key) and base.has(key) else Ledger._json_canonical(s[k],3))
		if is_same(c,Ledger._BAD): return Ledger._BAD
		out[key]=c
	return {NS:out}
## 规整 v（结果和 Ledger._json_canonical(v, depth) 一样），和 b（账本里规整过的那一份）相等的部分直接沿用 b：
## 整个相等就是 b；都是字典就逐项比下去（命令记录 commands 每条命令只多一条、少一条）；别的照常规整。
static func _canon_reuse(v: Variant, b: Variant, depth: int) -> Variant:
	if typeof(v)==typeof(b) and v==b: return b
	if v is Dictionary and b is Dictionary and depth<=32 and v.size()<=10000:
		var out={}
		for k in v:
			var key=k
			if not k is String:
				if not k is StringName: return Ledger._BAD
				key=String(k)
			var c=_canon_reuse(v[k],b[key],depth+1) if b.has(key) else Ledger._json_canonical(v[k],depth+1)
			if is_same(c,Ledger._BAD): return Ledger._BAD
			out[key]=c
		return out
	return Ledger._json_canonical(v,depth)
## 账本换成只换了几项的新一版（with_domain_fields）：规整过的记录跟过去，换了的那几项记成不知道。
func _canon_carry(old_id: int, keys: Array) -> void:
	if int(_canon.get("ledger",-1))!=old_id:
		_canon={}
		# 读档、睡觉后预先规整好的那份（_canon_ready）也跟过去：换了的那几项（时钟、牧场，很小）重新规整，其余沿用（2026-11-15）。
		if int(_canon_ready.get("ledger",-1))==old_id and _canon_ready.get("done",false) and not _canon_ready.get("bad",false):
			var ns: Dictionary=_canon_ready.ns.duplicate(false); var ro=_state_ro()
			for k in keys:
				if not ro.has(k): ns.erase(k); continue
				var c=Ledger._json_canonical(ro[k],3)
				if is_same(c,Ledger._BAD):
					_canon_ready={}
					return
				ns[k]=c
			_canon_ready={"ledger":ledger.get_instance_id(),"ns":ns,"done":true}
		return
	var unknown: Dictionary=_canon.unknown.duplicate()
	for k in keys: unknown[k]=true
	_canon={"ledger":ledger.get_instance_id(),"unknown":unknown}
## 2026-11-15 存档越大越慢：原来每个域取 snapshot()（整份深拷贝）再算哈希，现在直接对域里的状态字典算（不复制；
## snapshot() 就是它的拷贝，内容一样）。只用来比较同一批域对象前后改没改。
func _domains_fingerprint(d: Dictionary) -> int:
	var parts=[]
	for k in d:
		var v=d[k]
		if v is Object:
			var state=_domain_state_ref(v)
			parts.append([k,v.get_instance_id(),state if state!=null else (v.snapshot() if v.has_method("snapshot") else null)])
		else: parts.append([k,v])
	return parts.hash()
## 域对象里存状态的那个字典（只读，不复制）；没有就是 null。
static func _domain_state_ref(v: Object) -> Variant:
	for field in ["_state","_s","state"]:
		var x=v.get(field)
		if x is Dictionary: return x
	return null
func _command_impl(action: String, args: Dictionary = {}) -> Dictionary:
	if ledger == null: return _fail("no_game")
	var festival_time=_flush_festival_activity()
	if not festival_time.ok: return festival_time
	var s=_command_snapshot()
	var state=ledger.resource_snapshot()
	var external=args.has("operation_id") or args.has("request_seq")
	if external and (not args.has("operation_id") or not args.has("request_seq") or not args.has("save_id")): return _fail("sequence_identity_required")
	if external and (not args.save_id is String or args.save_id!=_save_id): return _fail("foreign_save")
	var seq=args.get("request_seq",state.committed_seq+1)
	if not Ledger._integer(seq,1): return _fail("invalid_sequence")
	if seq<=state.compacted_through: return _fail("request_retired")
	var normalized={}
	for key in args:
		if not (key is String or key is StringName): return _fail("invalid_command_args")
		normalized[str(key)]=args[key]
	args=normalized
	if not Ledger._json_safe(args): return _fail("invalid_command_args")
	var op="seq:%d" % int(seq)
	var label=args.get("operation_id",op)
	if not Ledger._id(label): return _fail("invalid_operation")
	var fingerprint=Ledger._encode({"action":action,"args":args}).sha256_text()
	if s.commands.has(op):
		if s.commands[op].fingerprint != fingerprint: return _fail("sequence_conflict")
		return {"ok":true,"replayed":true,"applied_now":false,"result":_public_result(s.commands[op].result),"request_seq":seq,"save_id":_save_id}
	if seq!=state.committed_seq+1: return _fail("sequence_gap")
	if not FarmFishing.validate_state(s.get("fishing_state"),_save_id,int(state.committed_seq),s.active_fish,s.last_fish):return _fail("invalid_fishing_state")
	var schema=_new_action_schema(action)
	if _is_clear_farm():
		if action in ["till","water","harvest","clear_withered","restore_soil","unpave"]: schema=["plot_id"]
		elif action=="pave": schema=["plot_id","item_id"]
		elif action=="sow": schema=["plot_id","crop_id"]
		elif action in ["refill","expand_barn","repair_greenhouse","repair_barn"]: schema=["operation_id","request_seq","save_id"]
		elif action=="clear_obstacle": schema=["plot_id","tool_id"]
		elif action=="temple_repair": schema=["id"]
		elif action=="chronicle_claim": schema=["chapter"]
		elif action=="festival_join": schema=["item_id","quality"]
		elif action in ["letter_read","letter_claim","letter_rebuy"]: schema=["letter_id"]
		elif action=="upgrade_tool": schema=["tool_id"]
		elif action in ["cook","learn_recipe"]: schema=["recipe_id"]
		elif action=="install_cookware": schema=["cookware_id"]
		elif action=="fish_book_claim": schema=["milestone"]
		elif action=="tree_chop": schema=["tree_id","tool_id"]
		elif action=="forage_gather": schema=["spot_id"]
		elif action=="choose_talent": schema=["skill","tier","choice"]
		elif action=="stone_flip": schema=["stone_id","careful"]
		elif action=="bush_search": schema=["bush_id","careful"]
		elif action=="shallow_search": schema=["spot_id"]
		elif action=="capture_scare": schema=["point_id"]
		elif action=="trap_place": schema=[]
		elif action=="trap_collect": schema=["trap_id"]
		elif action=="insect_trade": schema=["npc_id","insect_id"]
		elif action=="log_roll": schema=["log_id","careful"]
		elif action=="hollow_peek": schema=["tree_key","careful"]
		elif action=="npc_gift": schema=["gift_id"]
		elif action in ["mine_enter","old_mine_enter"]: schema=["floor"]
		elif action=="lamp_place": schema=[]
		elif action=="leaves_search": schema=["pile_id","careful"]
		elif action in ["wish_complete","wish_accept"]: schema=["npc_id","star"]
		elif action=="story_finish": schema=["event_id","choices"]
		elif action=="gate_open": schema=["gate_id"]
		elif action=="main_story_finish": schema=["scene_id"]
		elif action=="lore_read": schema=["lore_id"]
		elif action=="ruin_task": schema=["task","npc_id"]
		elif action=="relic_place": schema=["item_id"]
		elif action=="seed_bag_open": schema=[]
		elif action=="home_drawer_open": schema=[]
		elif action=="guide_mark": schema=["kind","id"]
		elif action=="grandpa_dig": schema=["page_id"]
		elif action=="grandma_recipe_learn": schema=["lore_id"]
		elif action=="keepsake_take": schema=["lore_id"]
		elif action=="rod_gift": schema=[]
		elif action=="tool_swing": schema=["tool_id","charge","empty"]
		elif action in ["evaluation_request","evaluation_claim","boat_repair"]: schema=[]
		elif action=="festival_point": schema=["point","choice"]
		elif action=="festival_game": schema=["result"]
		elif action=="lamp_take": schema=["lamp_id"]
		elif action=="lamp_catch": schema=["lamp_id","slot"]
		elif action in ["mine_hit","old_mine_hit"]: schema=["node"]
		elif action in ["mine_descend","mine_leave","old_mine_descend","old_mine_leave"]: schema=[]
		elif action=="investigate_catch": schema=[]
		elif action=="battle_start": schema=["insect_id","trainer_id","wager_id","npc_id","tactic"]
		elif action=="insect_train": schema=["insect_id","style"]
		elif action=="match_start": schema=["mode","trainer_id","npc_id","wager_id","rank","archetype","challenge"]
		elif action=="match_dispatch": schema=["insect_id","tactic"]
		elif action=="match_concede": schema=[]
		elif action=="puddle_scoop": schema=["puddle_id"]
		elif action in ["honey_apply","honey_collect","tree_shake"]: schema=["tree_key"]
		elif action=="breed_start": schema=["plot_id","insect_a","insect_b"]
		elif action=="breed_collect": schema=["plot_id"]
		elif action=="insect_fuse": schema=["plot_id","insect_a","insect_b","skills","passive","seed"]
		elif action=="insect_unfuse": schema=["insect_id"]
		elif action=="insect_regen": schema=["insect_id"]
		elif action=="insect_learn": schema=["insect_id","skill","forget"]
		elif action=="amber_revive": schema=["plot_id","species"]
		elif action=="amber_sell": schema=["piece","quantity"]
		elif action=="amber_specimen": schema=["species"]
		elif action=="insect_bag": schema=["insect_id","put"]
		elif action=="insect_store": schema=["insect_id","put"]
		elif action=="insect_move": schema=["insect_id","box_id"]
		elif action=="insect_put_all": schema=["box_id"]
		elif action=="insect_release": schema=["insect_id"]
		elif action=="insect_name": schema=["insect_id","name"]
		elif action=="insect_name_many": schema=["names"]
		elif action=="insect_cage_buy": schema=["size"]
		elif action=="museum_donate": schema=["item_id"]
		elif action=="museum_donate_insect": schema=["insect_id"]
		elif action=="spirit_call": schema=[]
		elif action=="insect_bag_buy": schema=["size"]
		elif action=="gu_seal": schema=["plot_id","insects"]
		elif action=="gu_open": schema=["plot_id"]
		elif action=="naturalist_donate": schema=["item_id"]
		elif action=="naturalist_claim": schema=["chapter"]
		elif action=="order_deliver": schema=["item_id","quantity"]
		elif action=="burnt_chop": schema=["tree_key"]
		elif action=="wild_chop": schema=["tree_key","tool_id"]
		elif action=="wild_plant": schema=["tree_key","item_id"]
		elif action=="debris_hit": schema=["key","tool_id"]
		elif action=="big_hit": schema=["id","tool_id"]
		elif action=="nook_chest": schema=["id"]
		elif action=="drops_pick": schema=["ids"]
		elif action=="wind_pick": schema=["drop_id"]
		elif action=="pet_dig": schema=["treasure_id"]
		elif action=="machine_place": schema=["plot_id","item_id"]
		elif action=="machine_load": schema=["plot_id","item_id","quality"]
		elif action in ["machine_collect","machine_take"]: schema=["plot_id"]
		elif action in ["chest_put","chest_take"]: schema=["plot_id","item_id","quality","quantity"]
		elif action=="chest_stack": schema=["plot_id","keep_item","keep_quality"]
		elif action=="pet_adopt": schema=["kind"]
		elif action=="sheep_unlock": schema=[]
		elif action=="ranch_wish": schema=["wish"]
		elif action=="charm_use": schema=["item_id"]
		elif action=="decor_buy": schema=["item_id"]
		elif action=="decor_style": schema=["item_id","slot"]
		elif action=="decor_place": schema=["item_id","x","y","dir"]
		elif action=="decor_take": schema=["x","y","layer"]
		elif action=="furniture_toggle": schema=["key","value"]
		elif action=="pet_toy_buy": schema=["item_id"]
		elif action=="pet_follow": schema=["on"]
		elif action=="pet_gift": schema=["npc_id","item_id","quality"]
		elif action in ["pet_pack_put","pet_pack_take"]: schema=["item_id","quality","quantity"]
		elif action=="pet_care": schema=["care"]
		elif action=="pet_fetch": schema=[]
		elif action=="altar_offer": schema=["altar_id","insect_id"]
		elif action in ["errand_search","errand_complete","backpack_upgrade"]: schema=[]
		elif action=="slot_move": schema=["from","to"]
		elif action=="item_discard": schema=["slot","quantity"]
		elif action=="rod_equip": schema=["rod","slot","item_id","quantity"]
		elif action=="rod_unequip": schema=["rod","slot"]
		elif action=="pet_rename": schema=["name"]
		elif action=="tile_map_save": schema=["changes"]
		elif action in ["trader_buy","trader_order"]: schema=["item_id","quantity"]
		elif action in ["trader_collect","trader_cancel","trader_ack"]: schema=[]
	if not schema.is_empty() and not Ledger._keys(args,schema+["operation_id","request_seq","save_id"]): return _fail("invalid_command_args")
	# 2026-11-07 卡顿修复：复用这一版账本已经建好的域（从缓存里拿走归这条命令改，失败了不放回，下次重建）。
	var d=_take_tick_domains(s)
	if not d.ok: return d
	if d.clock.snapshot().stamina != ledger.resource_snapshot().stamina: return _fail("stamina_mismatch")
	# A failed timed autosave retains elapsed time. It must not become a free
	# manual sleep, or allow inventory changes to reroll the held loss selection.
	if _elapsed>0:
		var effective=Clock.new(); var effective_result=effective.load_json(d.clock.to_json())
		if not effective_result.ok: return effective_result
		effective_result=effective.advance_real(minf(_elapsed,86400.0))
		if not effective_result.ok: return effective_result
		if action=="sleep": d.clock=effective
		elif not effective.snapshot().pending.is_empty() and action!="activity_discard": return _fail("day_end_pending")
	# 等鱼等到半夜累倒时先作废这一竿再睡（2026-11-12）：作废不动背包，待过夜时也放行。
	if not d.clock.snapshot().pending.is_empty() and not action in ["sleep","activity_discard"]: return _fail("day_end_pending")
	if _is_clear_farm():
		# Thunderstorm strikes up to now (the rest of the day when sleeping) settle before anything else.
		var struck=_lightning_after(s,d.clock,1560 if action=="sleep" else int(d.clock.snapshot().minute))
		if not struck.is_empty(): s["lightning"]=struck
		var map_check = _clear_farm_action_guard(action, args, d.clock, s, d)
		if not map_check.ok: return map_check
	var synced=_advance_livestock(d,s)
	if not synced.ok: return synced
	var cost={}; var reward={}; var slot_losses=[]; var discarded_slot={}; var r={"ok":true}; var result={"action":action}
	var observation_kind=""; var observation_outcome={}; var progress_plan={}
	var acquisition=_acquisition();var known=acquisition.facts(state.slots,s,d.progression_view.catalog)
	if not known.ok:return known
	var observed=acquisition.observe(s.acquisition_history,known.items,known.species)
	if not observed.ok:return observed
	s.acquisition_history=observed.candidate
	var acquired_insects=[];var silently_known_species=[]
	var bugs_before=d.insects.snapshot().bugs.keys()
	var day=int(d.clock.snapshot().day)
	var now=(day-1)*1440+int(d.clock.snapshot().minute)
	# 每天补杂物（2026-11-13）：这一天第一条命令把夜里补好的写进存档，之后读档、换图都不重刷。
	_canon_adopt=null
	if _is_clear_farm() and (int(s.get("debris",{}).get("day",0))<day or (not _barn_old(s) and not s.get("debris",{}).has("pasture_stubble"))):
		var ready=_debris_ready(day)
		if ready!=null:
			s["debris"]=ready; _canon_adopt=ready
		else: s["debris"]=_debris_now(s,day)
	# 地上没捡的掉落物过夜就没了（2026-11-14 暂定）。
	if s.has("ground_drops") and _ground_today(s,day).size()!=s.ground_drops.size():
		if _ground_today(s,day).is_empty(): s.erase("ground_drops")
		else: s["ground_drops"]=_ground_today(s,day)
	var new_fish=null; var new_battle=null
	var busy=s.active_fish!="" or s.active_battle!=""
	if busy and not action in ["fish_finish","fish_free_slot","battle_finish","activity_discard","match_concede"]: return _fail("session_active")
	if battle_match!=null and not action in ["match_dispatch","match_concede","battle_finish","activity_discard"]: return _fail("match_in_progress")
	var new_match=null; var new_match_info={}; var end_match=false
	# 节日小节目借用 festival_point（point="annual"），单独一个分支（2026-11-09 节日逐年变化）。
	match ({"annual":"festival_annual","withdraw":"festival_withdraw","cup_watch":"festival_cup_watch","cup_spectate":"festival_cup_spectate","look":"festival_look"}.get(str(args.get("point","")),action) if action=="festival_point" else action):
		"quest_accept","quest_deliver","quest_claim":
			var intent={"action":action}
			if action=="quest_accept":
				intent["id"]=args.get("quest_id","")
				if str(intent.id).begins_with("board_"):
					# 档案 §19: today's board requests, taken at the square notice board, each once.
					if not _is_clear_farm() or not str(intent.id) in _board_today(day,d.livestock): return _fail("not_on_board")
					if _area!=ClearMap.ORDER_BOARD.area or player_position.distance_to(Vector2(ClearMap.ORDER_BOARD.position[0],ClearMap.ORDER_BOARD.position[1]))>float(ClearMap.ORDER_BOARD.reach): return _fail("order_board_out_of_reach")
					if _board_taken(d.progression_view,str(intent.id),day): return _fail("board_taken")
				result.instance_id="quest:%d" % int(seq)
			else:
				intent["instance"]=args.get("instance_id","")
				result.instance_id=intent.instance
				if action=="quest_deliver":
					intent["item"]=args.get("item_id",""); intent["quantity"]=args.get("quantity",1)
			if action=="quest_claim" and d.progression_view.quests.has(intent.instance) and d.progression_view.quests[intent.instance].id=="practice_carp" and not d.progression_view.catalog.has("fish"):return _fail("carp_catalog_required")
			progress_plan=d.progression.plan_intent(s.progression,int(seq),intent,{"day":day})
			if not progress_plan.ok: return progress_plan
			# 档案 §17：完成后给资料表所列的委托人加好感，加急 +50，普通 +30。
			if action=="quest_claim" and _is_clear_farm():
				var quest_id=str(d.progression_view.quests.get(intent.instance,{}).get("id",""))
				var client=str(Config.board_quests().get(quest_id,{}).get("npc",""))
				if client!="":
					var liked=d.social.gain(client,50 if quest_id.ends_with("_rush") else 30)
					if liked.ok: result["friendship"]={"npc_id":client,"gain":int(liked.gain)}
		"temple_repair":
			if not _is_clear_farm(): return _fail("content_unavailable")
			progress_plan=d.progression.plan_intent(s.progression,int(seq),{"action":"temple_repair","id":args.get("id","")},{"day":day,"trial":{"max_depth":int(s.get("mine",{}).get("deepest",0))}})
			if not progress_plan.ok: return progress_plan
			# 2026-11-12（主管定，暂定）：从本殿起每处多一样前置（古代遗物、历史线索、特殊任务、献祭），没办齐不能修。
			if _ruin_needs(s,str(args.id)).any(func(need): return not need.done): return _fail("ruin_need_missing")
			# 主线（2026-11-07）：修好每处给一段线索（拜殿、钟楼、后山小祠是奶奶的旧笔记），界面接着演这一处的过场。
			var gift=str(MainStory.RUIN_GIFTS.get(str(args.id),"")); var more: Array=MainStory.RUIN_GIFTS_MORE.get(str(args.id),[])
			if gift!="":
				var gifted=_main_state(s); gifted.lore[gift]=day
				for extra in more: gifted.lore[extra]=day
				s.main_story=gifted
			result.repair={"id":args.id,"scene":"repair."+str(args.id),"gift":gift,"more":more.duplicate()}
		"letter_read":
			if not _is_clear_farm(): return _fail("content_unavailable")
			if _area!=World.FARM or not (ClearMap.near_home(player_position,_cleared(s)) or ClearMap.near_mailbox(player_position)): return _fail("mailbox_out_of_reach")
			var letter_id=args.get("letter_id","")
			var letter={}
			for entry in _letters_delivered(s,d,day):
				if entry.id==letter_id: letter=entry
			if letter.is_empty(): return _fail("unknown_letter")
			if s.get("letters",{}).has(letter_id): return _fail("letter_read")
			if letter.has("edition"): _mail_mark(s,"editions",letter_id,int(day))
			var read=s.get("letters",{}).duplicate(); read[letter_id]=int(day); s.letters=read
			if not letter.attachments.is_empty():
				var items=[]
				for item in letter.attachments: items.append({"id":item,"quantity":int(letter.attachments[item]),"quality":0})
				# 邮件回执（原件 V1.4 邮件总规则，2026-11-07）：读信和领附件分开；背包放得下就一起收下，放不下信照读，附件记在待领里，空出位置再来领。
				var fit=ledger.preview_resources({},JSON.parse_string(JSON.stringify({"items":items})),_bag_limit(s))
				if fit.ok: reward={"items":items}
				else:
					var waiting=s.get("letter_pending",{}).duplicate(); waiting[letter_id]=int(day); s.letter_pending=waiting
					letter=letter.duplicate(true); letter["pending"]=letter.attachments.duplicate(); letter.attachments={}
			result.letter=letter
		"letter_claim":
			# 领信里待领的附件（2026-11-07，邮件回执：读信时背包满了先记着，空出位置再来领）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if _area!=World.FARM or not (ClearMap.near_home(player_position,_cleared(s)) or ClearMap.near_mailbox(player_position)): return _fail("mailbox_out_of_reach")
			var letter_id=str(args.letter_id)
			var waiting=s.get("letter_pending",{}).duplicate()
			if not waiting.has(letter_id): return _fail("nothing_pending")
			var letter={}
			for entry in _letters_delivered(s,d,day):
				if entry.id==letter_id: letter=entry
			if letter.is_empty() or letter.attachments.is_empty(): return _fail("unknown_letter")
			reward={"items":[]}
			for item in letter.attachments: reward.items.append({"id":item,"quantity":int(letter.attachments[item]),"quality":0})
			result["items"]=reward.items.duplicate(true)
			waiting.erase(letter_id); s.letter_pending=waiting
			result["letter"]={"id":letter_id}
		"letter_rebuy":
			# 配方补买（原件 V1.4 recipe_recovery，2026-11-07）：配方信的附件领过以后，配方没学、配方纸又不在了（比如误出货了），从原信付费补买一张。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if _area!=World.FARM or not (ClearMap.near_home(player_position,_cleared(s)) or ClearMap.near_mailbox(player_position)): return _fail("mailbox_out_of_reach")
			var letter_id=str(args.letter_id)
			var letter={}
			for entry in _letters_delivered(s,d,day):
				if entry.id==letter_id: letter=entry
			if letter.is_empty(): return _fail("unknown_letter")
			var price=_rebuy_price(s,d,letter)
			if price<=0: return _fail("rebuy_unavailable")
			var page=""
			for k in letter.attachments: page=str(k)
			cost={"money":price}; reward={"items":[{"id":page,"quantity":1,"quality":0}]}; result["items"]=reward.items.duplicate(true)
			result["rebuy"]={"letter_id":letter_id,"item":page,"price":price}
		"festival_join":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var fest=_festival_today(d.clock)
			if fest.is_empty(): return _fail("no_festival_today")
			if not fest.open: return _fail("festival_closed")
			if not _at_festival(fest): return _fail("festival_out_of_reach")
			# 一年一件看有没有展品（2026-11-11：只看展台也算参加过，看过照样能参展）。
			if s.get("festival_games",{}).get(FestivalGames.key(str(fest.festival_id),int(day)),{}).has("item_id"): return _fail("festival_joined")
			match fest.id:
				"bug_cup": return _fail("join_by_battle")
				"harvest":
					if not _festival_registration_open(s,fest,int(d.clock.snapshot().minute),int(day)): return _fail("festival_registration_closed")
					var item=args.get("item_id",""); var quality=args.get("quality",0)
					if not item is String or not Config.crops().has(item) or not Ledger._integer(quality,0,3) or _quantity_at(item,int(quality))<1: return _fail("festival_crop_required")
					var quote=Economy.quote_price(item,int(quality),1)
					if not quote.ok: return quote
					# 2026-11-10 照原件评分：品质、这一季收的、自己种的；只记成绩名次和展签，不发奖金。
					var last_harvest=int(s.get("festival_harvested",{}).get(item,{}).get(str(int(quality)),0))
					var shown=FestivalGames.harvest_record(item,int(quality),last_harvest>=(int(day)-1)/28*28+1,last_harvest>0,_save_id,FestivalYears.year_of(int(day)))
					var shows: Dictionary=s.get("festival_games",{}).duplicate(true)
					var withdrawn=int(shows.get(FestivalGames.key(str(fest.festival_id),int(day)),{}).get("withdrawn",0))
					if withdrawn>0: shown.withdrawn=withdrawn
					if shows.get(FestivalGames.key(str(fest.festival_id),int(day)),{}).get("looked",false): shown.looked=true
					shows[FestivalGames.key(str(fest.festival_id),int(day))]=shown; s.festival_games=shows
					reward={}; result.exhibit={"item_id":item,"quality":int(quality),"score":int(shown.score),"place":int(shown.place),"text":FestivalGames.harvest_text(shown)}
					_festival_album_add(s,str(fest.festival_id),int(day),true,FestivalYears.marks_for("harvest",shown),result)
				_: return _fail("festival_no_game")
			if not r.ok: return r
			if not s.get("festivals",[]).any(func(v): return int(v)==int(day)):
				var joined=s.get("festivals",[]).duplicate(); joined.append(int(day)); s.festivals=joined
			result.festival={"id":fest.id,"name":fest.name}
		"festival_annual":
			# 今年的小节目（2026-11-09 节日逐年变化，原件 09/11）：命令 festival_point，point="annual"，choice 是选项序号（最后一个是留白）；
			# B、C 年核心开始前在会场看，选了就定、不能改，只记在纪念页，不加钱、好感、物品。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var fest=_festival_today(d.clock)
			if fest.is_empty(): return _fail("no_festival_today")
			if not fest.open: return _fail("festival_closed")
			var year=FestivalYears.year_of(int(day))
			var program=FestivalYears.program(str(fest.festival_id),year)
			if program.is_empty(): return _fail("annual_unavailable")
			if not FestivalYears.before_core(str(fest.festival_id),float(d.clock.snapshot().minute)): return _fail("annual_closed")
			if not _at_festival(fest): return _fail("festival_out_of_reach")
			var options: Array=program.options
			if not Ledger._integer(args.choice,0,options.size()-1): return _fail("invalid_festival_result")
			var album: Dictionary=s.get("festival_album",{}).duplicate(true)
			var entry: Dictionary=album.get(str(fest.festival_id),{})
			var chosen: Dictionary=entry.get("annual",{})
			if chosen.has(str(year)): return _fail("annual_chosen")
			var option: Dictionary=options[int(args.choice)]
			chosen[str(year)]=str(option.id); entry.annual=chosen; album[str(fest.festival_id)]=entry; s.festival_album=album
			result["festival_annual"]={"festival_id":str(fest.festival_id),"year":year,"variant":FestivalYears.variant(year),"option":str(option.id),"label":str(option.label),
				"response":"
".join(option.response),"close":"
".join(program.close)}
		"festival_cup_spectate":
			# 只观赛：首轮空签的对手直接晋级，沿用同一签表和 NPC 掷骰。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var fest=_festival_today(d.clock)
			if str(fest.get("id",""))!="bug_cup": return _fail("no_festival_today")
			if not fest.open: return _fail("festival_closed")
			if not _at_festival(fest): return _fail("festival_out_of_reach")
			if not Ledger._integer(args.choice,0,0): return _fail("invalid_festival_result")
			var bracket=_cup_bracket_now(s,int(day))
			if bracket==null: return _fail("cup_config")
			if bracket.done() or bracket.round_index()!=0: return _fail("cup_done")
			var foe=bracket.opponent_of(Bracket.PLAYER)
			if foe=="": return _fail("cup_done")
			var year=FestivalYears.year_of(int(day)); var field=_cup_field()
			_bracket_after(bracket,false,foe,func(id): return _cup_tier(field.find(id),year),int(day),"cup")
			var dojo: Dictionary=s.get("dojo",{}).duplicate(true)
			var cup: Dictionary=dojo.get("cup",{})
			cup["year"]=year
			cup["bracket"]=bracket.snapshot()
			dojo["cup"]=cup; s["dojo"]=dojo
		"festival_cup_watch":
			# 斗虫大会看完一局（2026-11-10，原件第 7 节“首次参赛或看完一轮：斗虫大会纪念页”）：命令 festival_point，point="cup_watch"，
			# choice 是看的第几场；只记纪念页，不给钱、物品、好感。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var fest=_festival_today(d.clock)
			if str(fest.get("id",""))!="bug_cup": return _fail("no_festival_today")
			if not fest.open: return _fail("festival_closed")
			if not _at_festival(fest): return _fail("festival_out_of_reach")
			var bouts=_cup_watch_list(s,int(day))
			if bouts.is_empty() or not Ledger._integer(args.choice,0,bouts.size()-1): return _fail("invalid_festival_result")
			_festival_album_add(s,str(fest.festival_id),int(day),true,[],result)
			result["cup_watch"]={"bout":int(args.choice)}
		"festival_look":
			# 只看展台、不参展（2026-11-11 主管定，照原件：丰收祭主持“没有展品，也有你的座位”，冬展第 2 节“或仅展示”、
			# 第 3 节第 6 条“观看三台任一演示即可纪念”）：命令 festival_point，point="look"；丰收祭、冬展开着就能看（不受报名截止限），
			# 记纪念页、算参加过（节令篇、三年评价），不评分、不排名、不给东西；看过以后截止前照样能参展，交了展品就不用再看。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var fest=_festival_today(d.clock)
			if fest.is_empty(): return _fail("no_festival_today")
			if not fest.open: return _fail("festival_closed")
			var game=_festival_game(fest)
			if not game in FestivalGames.EXHIBIT_GAMES: return _fail("festival_no_game")
			if not _at_festival(fest): return _fail("festival_out_of_reach")
			var fkey=FestivalGames.key(str(fest.festival_id),int(day))
			var shows: Dictionary=s.get("festival_games",{}).duplicate(true)
			var rec: Dictionary=shows.get(fkey,{})
			if rec.has("item_id"): return _fail("festival_joined")
			if rec.get("looked",false): return _fail("festival_looked")
			rec.looked=true; shows[fkey]=rec; s.festival_games=shows
			if not s.get("festivals",[]).any(func(v): return int(v)==int(day)):
				var looked_days=s.get("festivals",[]).duplicate(); looked_days.append(int(day)); s.festivals=looked_days
			_festival_album_add(s,str(fest.festival_id),int(day),true,[],result)
			result["festival_look"]={"festival_id":str(fest.festival_id),"game":game,"text":FestivalGames.look_text(game,FestivalYears.year_of(int(day)))}
		"festival_withdraw":
			# 撤回展品（2026-11-10 主管定照原件：丰收祭第 4 条，冬展按同一合同）：命令 festival_point，point="withdraw"；
			# 报名截止前在会场撤回一次，可以再交一件；今年这件挣的展签收回（以前年份的不动），纪念页留着。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var fest=_festival_today(d.clock)
			if fest.is_empty(): return _fail("no_festival_today")
			if not fest.open: return _fail("festival_closed")
			var game=_festival_game(fest)
			if not game in FestivalGames.EXHIBIT_GAMES: return _fail("festival_no_game")
			if not _at_festival(fest): return _fail("festival_out_of_reach")
			var fkey=FestivalGames.key(str(fest.festival_id),int(day))
			var shows: Dictionary=s.get("festival_games",{}).duplicate(true)
			var rec: Dictionary=shows.get(fkey,{})
			if not rec.has("item_id"): return _fail("exhibit_missing")
			if int(fest.cutoff)>=0 and int(d.clock.snapshot().minute)>=int(fest.cutoff): return _fail("festival_registration_closed")
			var used=int(rec.get("withdrawn",0))
			if used>=FestivalGames.WITHDRAW_LIMIT: return _fail("exhibit_withdrawn")
			shows[fkey]={"withdrawn":used+1}
			# 看过展台的（2026-11-11）撤回展品后仍算参加过。
			if rec.get("looked",false): shows[fkey].looked=true
			else: s.festivals=s.get("festivals",[]).filter(func(v): return int(v)!=int(day))
			s.festival_games=shows
			var album: Dictionary=s.get("festival_album",{}).duplicate(true)
			var entry: Dictionary=album.get(str(fest.festival_id),{})
			if entry.has("marks"):
				var marks: Dictionary=entry.marks
				for m in FestivalYears.marks_for(game,rec):
					if int(marks.get(m,0))==FestivalYears.year_of(int(day)): marks.erase(m)
				album[str(fest.festival_id)]=entry; s.festival_album=album
			result["exhibit_withdrawn"]={"item_id":str(rec.item_id),"quality":int(rec.quality),"left":FestivalGames.WITHDRAW_LIMIT-used-1}
		"festival_point","festival_game":
			# 八场节日的小游戏（2026-11-07，简单版，规则在 runtime/festival_games.gd）：festival_point 是地图上的点（盖章、认灯、钓鱼开赛），
			# festival_game 在会场正中交成绩；奖励照策划默认 0，只记成绩，参加过的日子记进 festivals。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var fest=_festival_today(d.clock)
			if fest.is_empty(): return _fail("no_festival_today")
			if not fest.open: return _fail("festival_closed")
			var game=FestivalGames.game_of(str(fest.festival_id))
			if game=="": return _fail("festival_no_game")
			if game=="stamps":
				var stamp := _stamp_event(s,fest,int(day),int(d.clock.snapshot().minute),action,args,result)
				if not stamp.ok: return stamp
			else:
				var fkey=FestivalGames.key(str(fest.festival_id),day)
				var games: Dictionary=s.get("festival_games",{}).duplicate(true)
				var rec: Dictionary=games.get(fkey,{})
				if rec.get("done",false) and game!="prayer": return _fail("festival_joined")
				var minute=int(d.clock.snapshot().minute)
				if not _festival_registration_open(s,fest,minute,int(day)): return _fail("festival_registration_closed")
				if action=="festival_point":
					var point=str(args.point)
					match game:
						"lanterns":
							if FestivalGames.point_near("lanterns",_area,player_position)!=point: return _fail("point_out_of_reach")
							var found: Array=rec.get("found",[])
							if point in found: return _fail("lantern_already")
							if not Ledger._integer(args.choice,0,2): return _fail("invalid_festival_result")
							var lantern_year=FestivalYears.year_of(int(day))
							if int(args.choice)!=FestivalGames.lantern_pattern(point,lantern_year): return {"ok":false,"error":"lantern_wrong","hint":FestivalGames.lantern_hint(point,lantern_year)}
							rec.found=found+[point]
							_festival_album_add(s,str(fest.festival_id),int(day),true,[],result)
						"fishing":
							if point!="start": return _fail("invalid_festival_result")
							if rec.has("started"): return _fail("contest_started")
							if not _at_festival(fest): return _fail("festival_out_of_reach")
							rec.started=minute; rec.fish=[]; rec.elapsed_seconds=0.0
						_: return _fail("festival_no_game")
					result["festival_point"]={"game":game,"point":point}
				else:
					if not _at_festival(fest): return _fail("festival_out_of_reach")
					var present=[]
					var projected=_characters_projection(d.village,d.clock,d.social)
					if projected.ok:
						for c in projected.characters:
							if c.available and str(c.area)==_area: present.append(str(c.id))
					var bag={}
					for slot in state.slots:
						if not bag.has(slot.id): bag[slot.id]={}
						bag[slot.id][int(slot.quality)]=int(bag[slot.id].get(int(slot.quality),0))+int(slot.quantity)
					var asked=str(args.result.get("item_id","")) if args.result is Dictionary else ""
					var facts={"record":rec,"minute":minute,"day":day,"seed":_save_id,"inventory":bag,"categories":{asked:str(Economy.item_metadata(asked).get("category",""))} if asked!="" else {},
						"present":present,"adults":FestivalGames.adults(),"restored":_repaired_regions(s,day).size()>=11,"year":FestivalYears.year_of(int(day))}
					facts.crafted=s.get("festival_crafted",{}).get(asked,{}).get(str(int(args.result.quality)),false) if args.result is Dictionary and Ledger._integer(args.result.get("quality"),0,3) else false
					var done=FestivalGames.finish(game,args.result,facts)
					if not done.ok: return done
					var withdrawn=int(rec.get("withdrawn",0))
					var looked=bool(rec.get("looked",false))
					rec=done.record; rec.done=true
					if withdrawn>0: rec.withdrawn=withdrawn
					if looked: rec.looked=true
					_festival_album_add(s,str(fest.festival_id),int(day),true,FestivalYears.marks_for(game,rec),result)
					if not s.get("festivals",[]).any(func(v): return int(v)==int(day)):
						var joined_days=s.get("festivals",[]).duplicate(); joined_days.append(int(day)); s.festivals=joined_days
					result.festival={"id":str(fest.festival_id),"name":str(fest.name),"game":game,"text":str(done.text),"record":rec.duplicate(true)}
				games[fkey]=rec; s.festival_games=games
		"machine_place","machine_load","machine_collect","machine_take":
			var plot=str(args.plot_id); var machines=s.get("machines",{}).duplicate(true); var defs=Config.machines()
			var item=str(args.get("item_id",""))
			match action:
				"machine_place":
					if not defs.has(item): return _fail("not_a_machine")
					if _quantity(item)<1: return _fail("item_required")
					cost={"items":[{"id":item,"quantity":1,"quality_policy":"lowest_first"}]}
					# 虫箱（2026-11-12）：只能摆在农场地面上，摆下时登记一个箱子（箱子编号是地块编号）。
					if not BoxLayout.parse(item).is_empty():
						if _area!=World.FARM: return _fail("insect_box_area")
						var parts=BoxLayout.parse(item)
						var reg=_box_register(s,plot,str(parts[0]),str(parts[1]),"farm",[ClearMap.tile_center(ClearMap.tile_from_id(plot)).x,ClearMap.tile_center(ClearMap.tile_from_id(plot)).y])
						if not reg.ok: return reg
					machines[plot]={"device":item,"job":{}}
				"machine_load":
					var machine=machines[plot]
					if not machine.job.is_empty() or d.insects.snapshot().pairs.has(plot): return _fail("machine_busy")
					var made=defs[machine.device].inputs.get(item)
					if made==null: return _fail("machine_input_unsupported")
					# 用户 2026-11-09：普通琥珀不再能复苏，要凑齐一整套含虫碎块（amber_revive）。
					if machine.device=="incubator": return _fail("amber_needs_full_set")
					# 2026-11-09 新机器：[成品, 个数, {配料: 个数}, 主料个数, 天数]（见 Config.MACHINES）。
					var need=int(made[3]) if made.size()>3 else 1
					if _quantity(item)<need: return _fail("item_required")
					# 加工品保留原料品质（主管 2026-11-11 定）：指定了品质就放那一档；没指定就放够数的最低一档（凑不齐同一档时照旧按最低先扣、出普通品质）。
					var grade=-1
					if args.has("quality"):
						if not Ledger._integer(args.quality,0,3): return _fail("invalid_quality")
						grade=int(args.quality)
						if _quantity_at(item,grade)<need: return _fail("item_required")
					else:
						for q in 4:
							if grade<0 and _quantity_at(item,q)>=need: grade=q
					cost={"items":[{"id":item,"quantity":need,"quality":grade} if grade>=0 else {"id":item,"quantity":need,"quality_policy":"lowest_first"}]}
					var extras: Dictionary=made[2] if made.size()>2 else {}
					for extra in extras:
						if _quantity(extra)<int(extras[extra]): return _fail("machine_ingredient_required")
						cost.items.append({"id":extra,"quantity":int(extras[extra]),"quality_policy":"lowest_first"})
					# 2026-11-11 加工成品按主料定价：写类别的配方出这种主料自己的成品（“腌菜（芜菁）”）。
					machine.job={"input":item,"output":Config.machine_product(made,item),"quantity":int(made[1]),"loaded_day":int(day),"ready_day":int(day)+_machine_days(defs[machine.device],made)}
					if grade>0 and _keeps_quality(str(made[0])): machine.job["quality"]=grade
				"machine_collect":
					var job=machines[plot].job
					if job.is_empty(): return _fail("machine_empty")
					if int(day)<int(job.ready_day): return _fail("machine_not_ready")
					if str(job.output) in ["revived_insect","hatched_insect"]:
						var hatch=str(job.output)=="hatched_insect"
						var species=InsectLife.hatched_species(_save_id,plot,int(job.loaded_day),InsectLife.legacy_hatch(s.get("insect_ecology",{}),int(job.loaded_day))) if hatch else InsectLife.revived_species(_save_id,plot,int(job.loaded_day))
						# 凑齐一套碎块复苏的（用户 2026-11-09）出的是放进去的那一种。
						var restored=job.has("species")
						if restored: species=str(job.species)
						var bug=InsectLife.generated(_save_id,species,"%s|%s|%d" % ["restore" if restored else "hatch" if hatch else "revive",plot,int(job.loaded_day)])
						if bug.is_empty() or not d.insects.register(bug).ok: return _fail("insect_box_full")
						s.insect_ecology.origins[bug.id]={"kind":"restored" if restored else "hatched" if hatch else "revived","plot":plot,"loaded_day":int(job.loaded_day),"day":int(day),"species":species,"metamorphosed_day":0}
						acquired_insects.append({"species":bug.species,"quality":0,"quantity":1})
						result.insect_id=bug.id; result.revived={"species":bug.species,"quality":0}
					else: reward={"items":[{"id":job.output,"quantity":int(job.quantity),"quality":int(job.get("quality",0))}]}
					machines[plot].job={}
				"machine_take":
					if not machines[plot].job.is_empty() or d.insects.snapshot().pairs.has(plot) or s.get("gu_jars",{}).has(plot): return _fail("machine_busy")
					# 有人坐着的户外长椅、石桌石凳不能收（2026-11-12 座位）
					var mt=ClearMap.tile_from_id(plot)
					if _seated.keys().any(func(who): return seat_of(who).get_slice(":",1).begins_with("m%d,%d#" % [mt.x,mt.y])): return _fail("seat_in_use")
					if not s.get("chests",{}).get(plot,[]).is_empty(): return _fail("chest_not_empty")
					if not BoxLayout.parse(str(machines[plot].device)).is_empty():
						var unreg=_box_unregister(s,plot)
						if not unreg.ok: return unreg
					reward={"items":[{"id":machines[plot].device,"quantity":1,"quality":0}]}
					machines.erase(plot)
					_switch_forget(s,"m:"+plot)
			s["machines"]=machines
			result.items=reward.get("items",[]).duplicate(true); result.machine={"plot_id":plot,"device":str(machines.get(plot,{}).get("device",item))}
		"chest_put","chest_take":
			var plot=str(args.plot_id); var item=args.get("item_id",""); var quality=args.get("quality",0); var quantity=args.get("quantity",1)
			if not item is String or not Config.has_item(item) or not Ledger._integer(quality,0,3) or not Ledger._integer(quantity,1,100000): return _fail("invalid_chest_item")
			var chests=s.get("chests",{}).duplicate(true); var stacks=chests.get(plot,[]); var index=-1
			for i in stacks.size():
				if stacks[i].id==item and int(stacks[i].quality)==int(quality): index=i
			if action=="chest_put":
				if Config.survival_items().get(item,{}).get("type","goods")!="goods": return _fail("chest_refuses_tools")
				var amount=mini(int(quantity),_quantity_at(item,int(quality)))
				if amount<1: return _fail("item_required")
				# 2026-11-16 一键堆叠：箱子一格有上限（规则表 game_rules.json 的 CHEST_STACK.slot_max），满了另开一格，箱子满了放不下的留在背包
				var put=_chest_fill(stacks,item,int(quality),amount,_chest_capacity(s,plot))
				if int(put.placed)<1: return _fail("chest_full")
				cost={"items":[{"id":item,"quantity":int(put.placed),"quality":int(quality)}]}
			else:
				if index<0: return _fail("chest_item_missing")
				var amount=mini(int(quantity),int(stacks[index].quantity))
				stacks[index].quantity=int(stacks[index].quantity)-amount
				if stacks[index].quantity==0: stacks.remove_at(index)
				reward={"items":[{"id":item,"quantity":amount,"quality":int(quality)}]}
				result.items=reward.items.duplicate(true)
			if stacks.is_empty(): chests.erase(plot)
			else: chests[plot]=stacks
			s["chests"]=chests
			result.chest={"plot_id":plot,"item":item,"quality":int(quality)}
		"chest_stack":
			# 一键堆叠（2026-11-16 用户要，主管定；规则写在 config/game_rules.json 的 CHEST_STACK）：
			# 背包里凡是箱子里已有的同一种（同种、同品质）全部放进箱子叠上，那格满了另开一格，箱子满了放不下的留在背包；
			# 箱子里没有的不动，工具不动，手上正举着的那一种（keep_item、keep_quality）不动。
			var plot=str(args.plot_id); var keep=str(args.get("keep_item","")); var keep_q=args.get("keep_quality",0)
			if not Ledger._integer(keep_q,0,3): return _fail("invalid_chest_item")
			var chests=s.get("chests",{}).duplicate(true); var stacks: Array=chests.get(plot,[]).duplicate(true)
			var kinds={}
			for stack in stacks: kinds["%s|%d" % [stack.id,int(stack.quality)]]=true
			var bag={}
			for slot in state.slots:
				var key="%s|%d" % [slot.id,int(slot.quality)]
				if not kinds.has(key) or bag.has(key): continue
				if Config.survival_items().get(str(slot.id),{}).get("type","goods")!="goods": continue
				if str(slot.id)==keep and int(slot.quality)==int(keep_q): continue
				bag[key]=[str(slot.id),int(slot.quality)]
			var moved=[]; var touched={}; var items=[]
			for key in bag:
				var put=_chest_fill(stacks,bag[key][0],bag[key][1],_quantity_at(bag[key][0],bag[key][1]),_chest_capacity(s,plot))
				if int(put.placed)<1: continue
				items.append({"id":bag[key][0],"quantity":int(put.placed),"quality":bag[key][1]})
				moved.append({"id":bag[key][0],"quality":bag[key][1],"quantity":int(put.placed)})
				for i in put.slots: touched[int(i)]=true
			if moved.is_empty(): return _fail("nothing_to_stack")
			cost={"items":items}
			chests[plot]=stacks
			s["chests"]=chests
			var slots=touched.keys(); slots.sort()
			result.chest_stack={"plot_id":plot,"moved":moved,"kinds":moved.size(),"slots":slots}
		"wind_pick":
			var drop=_wind_drop(args.drop_id,s,d.clock)
			var picked=s.get("wind_drops",{"day":int(day),"picked":{}}).duplicate(true)
			if int(picked.day)!=int(day): picked={"day":int(day),"picked":{}}
			picked.picked[drop.id]=true; s["wind_drops"]=picked
			reward={"items":[{"id":drop.item,"quantity":1,"quality":0}]}
			result.items=reward.items.duplicate(true); result.wind_drop=drop.id
			observation_kind="forage"
		"pet_dig":
			var spot={}
			for t in _pet_treasure_projection(s,d.clock):
				if t.id==args.treasure_id: spot=t
			var dug=s.get("pet_dug",{"day":int(day),"dug":{}}).duplicate(true)
			if int(dug.day)!=int(day): dug={"day":int(day),"dug":{}}
			dug.dug[spot.id]=true; s["pet_dug"]=dug
			reward={"items":[{"id":spot.item,"quantity":1,"quality":0}]}
			result.items=reward.items.duplicate(true); result.treasure=spot.id
			observation_kind="forage"
		"burnt_chop":
			var key=str(args.tree_key); var rule=ClearMap.BURNT_TREE; var lightning=s.lightning.duplicate(true)
			# 用户 2026-11-16 定五级：按总表 hits 每级要敲几下（WorldObjects.power_of 换成每下伤害）。
			var power=WorldObjects.power_of(rule.hits,_tool_level(d,"axe"))
			var hits=mini(int(lightning.damage.get(key,0))+power,int(rule.durability)); var done=hits>=int(rule.durability); var rewards=[]
			cost={"stamina":int(ClearMap.TOOL_STAMINA.axe)}
			if done:
				lightning.burnt.erase(key); lightning.damage.erase(key)
				if key.begins_with("farm|"):
					var plot=key.substr(5); s.clearing.damage.erase(plot); s.clearing.cleared[plot]=true
				elif _is_wood(key):
					# 可砍伐的野树遭雷击、焦木砍掉后成空地，以后照样会冒芽长回。
					var wild=s.get("wild_trees",{}).duplicate(true); wild[key]={"state":"empty","day":int(day),"hits":0}; s["wild_trees"]=wild
				else: lightning.removed[key]=int(day)
				for drop in rule.drops:
					var quantity=_clearing_roll("burnt|"+key,drop)
					if quantity>0: rewards.append({"id":drop[0],"quantity":quantity,"quality":0})
				reward={"items":rewards}
			else: lightning.damage[key]=hits
			s.lightning=lightning
			result.burnt={"tree_key":key,"hits":hits,"durability":int(rule.durability),"cleared":done,"rewards":rewards.duplicate(true)}
		"wild_chop":
			# 砍大树：倒下留树桩；砍树桩：清成空地（之后慢慢长回）。有树洞的老树不能砍（用户 2026-11-08 调查物规则）。
			if str(args.tree_key) in _hollow_trees(): return _fail("old_tree_protected")
			# 2026-11-15 照星露谷（总表 wild_growth.stage_rows）：冒芽、小苗什么工具都行、一下除掉（冒芽还回种子，小苗照开局树苗那行掉东西），
			# 小树要斧头；农场上种的除掉、树桩砍掉以后就是空地（农场不会自己冒芽），野外的照旧成空地以后慢慢长回。
			var key=str(args.tree_key); var wild=s.get("wild_trees",{}).duplicate(true)
			var stage=_wild_stage(s,key,int(day)); var part=WorldObjects.wild_stage_rule(stage)
			var chop_tool=str(args.get("tool_id","axe")); var on_farm=key.begins_with(World.FARM+"|")
			var hits_before=int(wild[key].get("hits",0)) if wild.has(key) and str(wild[key].state)==stage else 0
			var power=WorldObjects.power_of(part.hits,_tool_level(d,"axe") if chop_tool=="axe" else 0)
			if power<=0: return _fail("tool_too_weak")
			var hits=mini(hits_before+power,int(part.durability)); var done=hits>=int(part.durability); var rewards=[]
			cost={"stamina":int(ClearMap.TOOL_STAMINA.get(chop_tool,2))}
			var kind=_wild_species(s,key); var planted=wild.get(key,{}).has("species")
			if done:
				if stage=="tree": wild[key]={"state":"stump","day":int(day),"hits":0}
				elif on_farm: wild.erase(key)
				else: wild[key]={"state":"empty","day":int(day),"hits":0}
				if planted and stage=="tree": wild[key]["species"]=kind  # 种下的树倒了，树桩还记着是什么树
				var drop_rows=ClearMap.wild_drops(key.get_slice("|",0),stage,kind) if stage in ["tree","stump"] else part.drops.map(func(x): return [WorldObjects.item_id(str(x[0])),int(x[1]),int(x[2])])
				if int(part.get("seed_back",0))>0: drop_rows.append([ClearMap.WorldObjects.item_id(str(ClearMap.WILD_SPECIES.get(kind,ClearMap.WILD_SPECIES.oak).seed)),int(part.seed_back),int(part.seed_back)])
				for drop in drop_rows:
					if str(drop[0])=="": continue
					var quantity=_clearing_roll("wild|%s|%d|%s" % [key,int(day),stage],drop)
					if quantity>0: rewards.append({"id":drop[0],"quantity":quantity,"quality":0})
				reward={"items":rewards}
			else:
				wild[key]={"state":stage,"day":int(day),"hits":hits}
				if planted: wild[key]["species"]=kind
			if wild.is_empty(): s.erase("wild_trees")
			else: s["wild_trees"]=wild
			result.wild={"species":kind,"tree_key":key,"stage":stage,"state":str(wild.get(key,{}).get("state","empty")),"hits":hits,"durability":int(part.durability),"felled":done,"rewards":rewards.duplicate(true)}
		"big_hit":
			# 固定大障碍（用户 2026-11-16 定工具每级一样新东西）：按总表 hits 每级要敲几下，换成血量累计；打开后记进存档、不再刷，掉落落地。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var bid=str(args.id); var btool=str(args.tool_id); var bo=World.big_by_id(bid); var bkind=str(bo.kind)
			var table=WorldObjects.hits(bkind); var hp=WorldObjects.durability(bkind)
			var bbuff=_active_buff(d,now)
			var bpower=WorldObjects.power_of(table,_tool_level(d,btool),int(bbuff.value) if str(bbuff.get("effect",""))==btool+"_power" else 0)
			if bpower<=0: return _fail("tool_too_weak")
			var big=s.get("big_obstacles",{"damage":{},"cleared":{}}).duplicate(true)
			var bhits=mini(int(big.damage.get(bid,0))+bpower,hp); var bdone=bhits>=hp; var brewards=[]
			if bdone:
				big.damage.erase(bid); big.cleared[bid]=int(day)
				for drop in WorldObjects.drops(bkind):
					var item=WorldObjects.item_id(str(drop[0]))
					if item=="": continue
					var quantity=_clearing_roll("big|"+bid,[item,int(drop[1]),int(drop[2])])
					if quantity>0: brewards.append({"id":item,"quantity":quantity,"quality":0})
				if not brewards.is_empty(): reward={"items":brewards}
			else: big.damage[bid]=bhits
			s["big_obstacles"]=big
			cost={"stamina":int(ClearMap.TOOL_STAMINA.get(btool,2))}
			result.big={"id":bid,"kind":bkind,"hits":bhits,"durability":hp,"cleared":bdone,"strikes":WorldObjects.hit_progress(table,bhits,_tool_level(d,btool)),"rewards":brewards.duplicate(true)}
		"nook_chest":
			# 打开大障碍后面角落里的旧宝箱（2026-11-17，东西在布局 JSON 里写，暂定）：一次性，存档记住。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var cid=str(args.id); var co=World.big_by_id(cid); var citems=[]
			for row in co.chest.items:
				var item=WorldObjects.item_id(str(row[0]))
				if item=="": continue
				var quantity=_clearing_roll("nook|"+cid,[item,int(row[1]),int(row[2])])
				if quantity>0: citems.append({"id":item,"quantity":quantity,"quality":0})
			var cbig=s.get("big_obstacles",{"damage":{},"cleared":{}}).duplicate(true)
			if not cbig.has("chests"): cbig["chests"]={}
			cbig.chests[cid]=int(day); s["big_obstacles"]=cbig
			reward={"items":citems}
			result["items"]=citems.duplicate(true)
			result.nook_chest={"id":cid,"items":citems.duplicate(true)}
		"debris_hit":
			# 打掉每天补的杂物（2026-11-13）：一下就掉东西；高草割了留草茬，几天后原地长回；用镰刀割高草按“割草”捉法看蹦不蹦出虫。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var key=str(args.key); var tool_id=str(args.tool_id)
			var st=_debris_now(s,int(day))
			if not st.spots.has(key): return _fail("no_debris")
			var rec=st.spots[key]; var kind=str(rec.kind); var rule=WildDebris.KINDS[kind]
			st.spots.erase(key)
			if rule.get("stubble",false): st.stubble[key]=int(day)
			s["debris"]=st
			var rewards=[]
			for drop in rule.drops:
				var id=str(drop[0]) if Config.has_item(str(drop[0])) else ItemNames.id(str(drop[0]),"")
				if id=="": continue
				var quantity=_clearing_roll("debris|%s|%d" % [key,int(day)],[id,int(drop[1]),int(drop[2])])
				if quantity>0: rewards.append({"id":id,"quantity":quantity,"quality":0})
			cost={"stamina":0 if tool_id=="hand" else int(ClearMap.TOOL_STAMINA.get(tool_id,2))}  # 用手捡不扣体力
			if not rewards.is_empty(): reward={"items":rewards}
			result["items"]=rewards.duplicate(true)
			result.debris={"key":key,"kind":kind,"stubble":bool(rule.get("stubble",false)),"rewards":rewards.duplicate(true)}
			if kind=="tallgrass" and tool_id==SICKLE and _insect_unlocked(s): _grass_pop(d,key,str(WildDebris.parse_key(key).area),int(day),result)
		"drops_pick":
			# 捡起地上的掉落物（2026-11-14 照星露谷：工具打掉的东西先落地，人走近吸到身上）：只能捡这张图上、够得着的，
			# 背包装不下整条命令失败（下面统一的背包预览会报 inventory_full），东西留在地上。不扣体力。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var ids=args.ids
			if not ids is Array or ids.is_empty() or ids.size()>64 or ids.any(func(x): return not x is String): return _fail("invalid_drop_ids")
			var lying: Array=_ground_today(s,int(day)); var keep=[]; var picked=[]; var wanted={}
			for x in ids: wanted[str(x)]=true
			for drop in lying:
				if not wanted.has(str(drop.id)): keep.append(drop); continue
				if str(drop.area)!=_area or player_position.distance_to(Vector2(float(drop.x),float(drop.y)))>DROP_PICK_REACH: return _fail("drop_out_of_reach")
				picked.append({"id":str(drop.item),"quantity":int(drop.quantity),"quality":int(drop.quality)})
				wanted.erase(str(drop.id))
			if not wanted.is_empty(): return _fail("drop_missing")
			if keep.is_empty(): s.erase("ground_drops")
			else: s["ground_drops"]=keep
			reward={"items":picked}
			result["items"]=picked.duplicate(true)
		"wild_plant":
			# 在砍光的空地上种树种子（2026-11-12，10 种野树）：照 WILD_TREE 的阶段从冒芽长起，长成这颗种子的树；存档记树种。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var key=str(args.tree_key); var item=str(args.item_id); var kind=ClearMap.seed_species(item)
			var wild=s.get("wild_trees",{}).duplicate(true)
			wild[key]={"state":"planted","day":int(day),"hits":0,"species":kind}
			s["wild_trees"]=wild
			cost={"items":[{"id":item,"quantity":1,"quality_policy":"lowest_first"}]}
			result.wild={"tree_key":key,"state":"planted","species":kind}
		"order_deliver":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var key=_order_key(d.clock); var order=_season_order(key)
			var orders=s.get("season_orders",{}).duplicate(true)
			var entry=orders.get(key,{"order":order.id,"delivered":{},"completed_day":0})
			if int(entry.completed_day)>0: return _fail("order_completed")
			var item=args.get("item_id",""); var quantity=args.get("quantity",1)
			if not item is String or not order.items.has(item): return _fail("not_ordered")
			if not Ledger._integer(quantity,1,10000): return _fail("invalid_quantity")
			var left=int(order.items[item])-int(entry.delivered.get(item,0))
			if left<=0: return _fail("order_item_full")
			var amount=mini(mini(int(quantity),left),_quantity(item))
			if amount<1: return _fail("item_required")
			cost={"items":[{"id":item,"quantity":amount,"quality_policy":"lowest_first"}]}
			entry.delivered[item]=int(entry.delivered.get(item,0))+amount
			var done=true
			for need in order.items:
				if int(entry.delivered.get(need,0))<int(order.items[need]): done=false
			if done:
				entry.completed_day=int(day)
				reward=_order_reward(order)
				result.items=reward.get("items",[]).duplicate(true)
				if int(order.stamina)>0: r=d.clock.raise_max_stamina(float(order.stamina))
			orders[key]=entry; s["season_orders"]=orders
			result["season_order"]={"key":key,"order":order.id,"item":item,"quantity":amount,"completed":done}
		"naturalist_donate":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var item=args.get("item_id","")
			if not item is String or _naturalist_chapter(item).is_empty(): return _fail("not_a_specimen")
			# 2026-11-13 主管定：交进博物笔记的那件同时算捐进博物馆（玩家只捐一次）；在哪交见命令前的站位检查。
			var notes=_naturalist(s)
			if notes.donated.has(item): return _fail("specimen_donated")
			if _quantity(item)<1: return _fail("item_required")
			cost={"items":[{"id":item,"quantity":1,"quality_policy":"lowest_first"}]}
			notes.donated[item]=int(day); s["naturalist"]=notes
			result["specimen"]=item
			_museum_record(s,d,Museum.donation_key(item),int(day),result,reward)
		"naturalist_claim":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var chapter=args.get("chapter","")
			if not chapter is String or not Config.NATURALIST_CHAPTERS.has(chapter): return _fail("unknown_chapter")
			var notes=_naturalist(s)
			if notes.claimed.has(chapter): return _fail("chapter_claimed")
			for item in Config.NATURALIST_CHAPTERS[chapter].items:
				if not notes.donated.has(item): return _fail("specimens_required")
			reward=_naturalist_reward(chapter)
			result.items=reward.get("items",[]).duplicate(true)
			notes.claimed[chapter]=int(day); s["naturalist"]=notes
			result["naturalist_chapter"]=chapter
		"fish_book_claim":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var milestone=args.get("milestone","")
			if not milestone is String or not FISH_BOOK_REWARDS.has(milestone): return _fail("unknown_fish_milestone")
			var claimed=s.get("fish_rewards",{}).duplicate()
			if claimed.has(milestone): return _fail("fish_reward_claimed")
			if not _fish_milestone_met(milestone,d.progression_view.catalog): return _fail("fish_species_required")
			var prize=FISH_BOOK_REWARDS[milestone]
			reward={"money":int(prize.money)}
			if int(prize.get("stamina",0))>0:
				r=d.clock.raise_max_stamina(float(prize.stamina))
				if not r.ok: return _fail("fish_reward_unavailable")
				result["max_stamina"]=int(d.clock.snapshot().max_stamina)
			if prize.bait>0: reward["items"]=[{"id":"bait","quantity":int(prize.bait),"quality":0}]
			if prize.has("item"): reward["items"]=reward.get("items",[])+[{"id":ItemNames.id(str(prize.item),""),"quantity":int(prize.quantity),"quality":0}]
			if milestone=="9":
				# 2026-11-11 主管定：铁匠铺不再升钓竿，“钓竿升一级”改成送比身上最好的再好一档的那根竿；已经是碳素竿就先不领、保留资格。
				var next_rod=_next_rod()
				if next_rod=="": return _fail("tool_max_or_unknown")
				reward["items"]=reward.get("items",[])+[{"id":next_rod,"quantity":1,"quality":0}]
				result.tool={"id":next_rod,"level":int(FarmFishing.rods()[next_rod].level)}
			claimed[milestone]=int(day); s["fish_rewards"]=claimed
			result["fish_reward"]=milestone
		"wish_complete":
			# 档案 §17: a wish unlocks at its star and holds friendship there until it is done.
			if not _is_clear_farm(): return _fail("content_unavailable")
			var npc_id=str(args.npc_id); var star=args.star
			if not Ledger._integer(star,1,19) or not Config.WISH_INFO.get(npc_id,{}).has(str(int(star))): return _fail("unknown_wish")
			r=_npc_reachable(d,npc_id)
			if not r.ok: return r
			# 四种心愿（2026-11-07，tools/data/build_villagers.py）：交物交东西；商量在窗口里答一句；约定要在约好的那天、时段、地方见到人；在家要对方正在家里。
			var wish_row: Dictionary=Village.person(npc_id).get("wishes",{}).get(str(int(star)),{})
			var kind=str(wish_row.get("kind","give"))
			var ctx=_village_context(d.clock,d.social,true)
			var booked: Dictionary=s.get("wish_appointments",{}).duplicate(true)
			if kind=="meet":
				var ap: Dictionary=booked.get(npc_id,{})
				if ap.is_empty() or int(ap.get("star",0))!=int(star): return _fail("appointment_missing")
				if int(ap.day)!=day or int(d.clock.snapshot().minute)<int(ap.from) or int(d.clock.snapshot().minute)>=int(ap.to): return _fail("appointment_not_now")
				if str(d.village.where(npc_id,ctx).get("place",""))!=str(ap.place): return _fail("appointment_not_here")
			elif kind=="home" and not d.village.at_home_now(npc_id,ctx): return _fail("not_at_home")
			var req=Config.social().npcs[npc_id].wishes[str(int(star))]; var facts={}
			for item in req: facts[item]=1 if str(item).begins_with("wish_") else _quantity(item)
			r=d.social.complete_wish(npc_id,int(star),facts)
			if r.ok:
				_first_accept(s,npc_id,result)
				_mail_mark(s,"accepted","%s:%d" % [npc_id,int(star)],int(day))
				if booked.has(npc_id):
					booked.erase(npc_id); s.wish_appointments=booked
				cost={"items":[]}
				for item in req:
					if not str(item).begins_with("wish_"): cost.items.append({"id":item,"quantity":int(req[item]),"quality_policy":"lowest_first"})
				var prize=Config.WISH_INFO[npc_id][str(int(star))][1]
				reward={}; result["items"]=[]
				if int(prize.get("money",0))>0: reward["money"]=int(prize.money)
				if not prize.get("items",{}).is_empty():
					reward["items"]=[]
					for item in prize.items: reward.items.append({"id":item,"quantity":int(prize.items[item]),"quality":0})
					result["items"]=reward.items.duplicate(true)
				result["wish"]={"npc_id":npc_id,"star":int(star),"money":int(prize.get("money",0))}
				# 谢礼里的体力上限（2026-11-09，档案 §16 老铁 10 星 → 黑川源藏 9 心）、开放项（工具八折、金级、房子 2/3 级，看 Config.WISH_UNLOCKS）。
				if int(prize.get("stamina",0))>0:
					var raised=d.clock.raise_max_stamina(float(prize.stamina))
					if not raised.get("ok",true): return raised
					result.wish["stamina"]=int(prize.stamina)
				if str(prize.get("note",""))!="": result.wish["note"]=str(prize.note)
		"wish_accept":
			# 答应心愿里的约定（2026-11-07）：定在下一个不过节的日子 16:00～18:00，地点是心愿写的 meet；一人一次只约一件，错过了可以重约。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var npc_id=str(args.npc_id); var star=args.star
			if not Ledger._integer(star,1,19) or not Config.WISH_INFO.get(npc_id,{}).has(str(int(star))): return _fail("unknown_wish")
			var wish_row: Dictionary=Village.person(npc_id).get("wishes",{}).get(str(int(star)),{})
			var st=d.social.status(npc_id)
			if not st.ok or int(st.stars)<int(star) or int(star) in st.npc.wishes.map(func(w): return int(w)): return _fail("wish_locked")
			r=_npc_reachable(d,npc_id)
			if not r.ok: return r
			var key := "%s:%d" % [npc_id,int(star)]
			if wish_row.kind!="meet" and s.get("mail",{}).get("accepted",{}).has(key): return _fail("wish_locked")
			_first_accept(s,npc_id,result)
			_mail_mark(s,"accepted",key,int(day))
			if wish_row.kind=="meet":
				var on=day+1
				# 2026-11-10：已经定下日子的联合祭典那天也避开（约好以后才定下的祭典撞上了，当天祭典优先，约定错过可以重约）。
				var joint_on=_joint_day(s)
				while Village.festival_on(["spring","summer","autumn","winter"][((on-1)/28)%4],(on-1)%28+1)!="" or on==joint_on: on+=1
				var booked: Dictionary=s.get("wish_appointments",{}).duplicate(true)
				if booked.has(npc_id) and int(booked[npc_id].day)>=day: return _fail("appointment_already")
				booked[npc_id]={"star":int(star),"day":on,"from":960,"to":1080,"place":str(wish_row.meet)}
				s.wish_appointments=booked
				result["appointment"]={"npc_id":npc_id,"name":Village.name_of(npc_id),"day":on,"from":960,"to":1080,"place":str(wish_row.meet),"place_name":str(Village.place(str(wish_row.meet)).get("name",""))}
		"tile_map_save":
			# 图块版地图的玩家改动（地砖、耕地、放置、拿走、墙纸地板），一张图存一份；规矩见 runtime/tile_maps.gd。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var record=args.get("changes")
			var problem=TileMaps.check_changes(record)
			if problem!="": return _fail(problem)
			if record.fingerprint!=TileMaps.MAPS[record.map_id].fingerprint: return _fail("tile_map_changed")
			var tile_maps=s.get("tile_maps",{}).duplicate(true); tile_maps[record.map_id]=record; s.tile_maps=tile_maps
			result.tile_map=record.map_id
		"pave":
			var tile = ClearMap.tile_from_id(str(args.plot_id))
			var item_id = str(args.item_id)
			var floor_id = TileMaps.Defs.floor_for_item(item_id)
			var record = _ensure_tile_map_record(s, _area)
			record.floors.append([tile.x, tile.y, floor_id])
			record.floors.sort_custom(func(a, b): return str(a) < str(b))
			var tile_maps = s.get("tile_maps", {}).duplicate(true)
			tile_maps[_area] = record
			s.tile_maps = tile_maps
			cost = {"items": [{"id": item_id, "quantity": 1, "quality_policy": "lowest_first"}]}
			result.pave = {"plot_id": str(args.plot_id), "tile": [tile.x, tile.y], "item_id": item_id, "floor_id": floor_id}
		"unpave":
			var tile = ClearMap.tile_from_id(str(args.plot_id))
			var record = _ensure_tile_map_record(s, _area)
			var floor_id = ""
			var kept := []
			for e in record.floors:
				if int(e[0]) == tile.x and int(e[1]) == tile.y and floor_id == "":
					floor_id = str(e[2])
				else:
					kept.append(e)
			record.floors = kept
			var tile_maps = s.get("tile_maps", {}).duplicate(true)
			tile_maps[_area] = record
			s.tile_maps = tile_maps
			var item_id = TileMaps.Defs.item_for_floor(floor_id)
			if item_id != "":
				reward = {"items": [{"id": item_id, "quantity": 1, "quality": 0}]}
				result.items = reward.items.duplicate(true)
			result.unpave = {"plot_id": str(args.plot_id), "tile": [tile.x, tile.y], "item_id": item_id, "floor_id": floor_id}
		"chronicle_claim":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var chapter=args.get("chapter","")
			if not chapter in CHRONICLE_CHAPTERS: return _fail("unknown_chapter")
			r=_npc_reachable(d,Village.MAYOR)
			if not r.ok: return r
			var chronicle=s.get("chronicle",{}).duplicate()
			if chronicle.has(chapter): return _fail("chapter_claimed")
			var left=_chronicle_missing(chapter,s,d)
			if not left.is_empty(): return _fail("chapter_incomplete")
			chronicle[chapter]=day; s.chronicle=chronicle
			var money=int({"footprints":CHRONICLE_FOOTPRINTS_MONEY,"festivals":CHRONICLE_FESTIVALS_MONEY,"underground":CHRONICLE_UNDERGROUND_MONEY}.get(chapter,0))
			if money>0: reward={"money":money}
			result.chronicle={"chapter":chapter,"money":money,"unlock":"saturday_market" if chapter=="weather" else ("village_discount" if chapter=="kinship" else "")}
		"learn_recipe":
			var dish=args.get("recipe_id","")
			if not dish is String or _quantity("recipe_"+dish)<1: return _fail("recipe_item_required")
			r=d.production.plan(op,{"action":"learn","id":dish},now)
			if r.ok:
				cost={"items":[{"id":"recipe_"+dish,"quantity":1}]}; result.learned=dish
				r=d.production.load_snapshot(r.candidate)
		"install_cookware":
			var cookware=args.get("cookware_id","")
			if not cookware is String or not Config.COOKWARE.has(cookware): return _fail("unknown_cookware")
			r=d.production.plan(op,{"action":"buy_kitchen","id":cookware},now)
			if r.ok:
				cost=r.cost; result.cookware=cookware
				r=d.production.load_snapshot(r.candidate)
		"decor_buy","decor_place","decor_take","decor_style":
			# 装饰品（用户 2026-11-02，色块占位）：森田木工房买；室内的在家里按格子摆放、收回；墙纸地板整屋替换。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var decor=s.get("decor",{}).duplicate(true)
			var item=str(args.get("item_id",""))
			match action:
				"decor_buy":
					if not Config.DECOR.has(item) or Config.DECOR[item].get("reward",false) or Config.DECOR[item].has("shop"): return _fail("unknown_decor")
					if not _decor_open(item,d,s): return _fail("decor_locked")
					cost={"money":int(Config.DECOR[item].price)}; reward={"items":[{"id":item,"quantity":1,"quality":0}]}
				"decor_style":
					# 换回默认的墙、地（2026-11-11，撤销换墙纸地板用）：item_id 为空、slot 写 wall 或 floor，换下来的退回背包。
					if item=="" and str(args.get("slot","")) in ["wall","floor"]:
						if not decor.has(str(args.slot)): return _fail("nothing_here")
						reward={"items":[{"id":str(decor[str(args.slot)]),"quantity":1,"quality":0}]}
						decor.erase(str(args.slot))
					else:
						if not Config.DECOR.has(item) or not Config.DECOR[item].place in ["wall","floor"]: return _fail("unknown_decor")
						var slot=str(Config.DECOR[item].place)
						cost={"items":[{"id":item,"quantity":1,"quality":0}]}
						if decor.has(slot): reward={"items":[{"id":str(decor[slot]),"quantity":1,"quality":0}]}
						decor[slot]=item
				"decor_place":
					# 规则在 decor_place_error（2026-11-11 起界面拿在手上的绿框红框也用它）。
					if not Ledger._integer(args.get("x"),0,255) or not Ledger._integer(args.get("y"),0,255): return _fail("decor_out_of_room")
					var dir=str(args.get("dir","down"))
					var house=int(d.production.snapshot().house)
					var home=decor.get(_area,{})
					var why=decor_place_error(house,_area,home,item,int(args.x),int(args.y),dir,Vector2i((player_position/16.0).floor()),_spouse_room(s) if _area=="home" else [])
					if why!="": return _fail(why)
					var value=item if dir=="down" else item+"@"+dir
					cost={"items":[{"id":item,"quantity":1,"quality":0}]}
					home[HomeLayout.key_for(Vector2i(int(args.x),int(args.y)),Config.decor_kind(value))]=value; decor[_area]=home
					_switch_forget(s,"%s:%s" % [_area,HomeLayout.key_for(Vector2i(int(args.x),int(args.y)),Config.decor_kind(value))])
				"decor_take":
					# 一格叠着几层的先收上面的（decor_take_key）；layer 给了就只收那一层（2026-11-11，撤销“摆地毯”用）。
					var home=decor.get(_area,{})
					if not Ledger._integer(args.get("x"),0,255) or not Ledger._integer(args.get("y"),0,255): return _fail("nothing_here")
					var layer=str(args.get("layer",""))
					if not layer in ["","floor","rug","wall","top"]: return _fail("nothing_here")
					var pieces=Config.decor_pieces(home)
					var hit=decor_take_key(home,Vector2i(int(args.x),int(args.y)),layer)
					if hit=="": return _fail("nothing_here")
					# 有人坐着、躺着的家具不能收（2026-11-12 座位）
					if _seated.keys().any(func(who): return seat_of(who).begins_with("%s:%s#" % [_area,hit])): return _fail("seat_in_use")
					var under: Rect2i=pieces.filter(func(p): return p.key==hit)[0].rect
					if Config.decor_kind(home[hit])=="surface" and pieces.any(func(p): return p.kind=="top" and under.encloses(p.rect)): return _fail("decor_has_items")
					# 储物箱里还有东西不能收（2026-11-11）
					if Config.decor_item(home[hit])=="decor_storage" and not s.get("chests",{}).get(HomeLayout.STORAGE,[]).is_empty(): return _fail("chest_not_empty")
					# 虫箱里有虫收不了、挪不了（2026-11-12，虫子会话定）
					if not BoxLayout.parse(Config.decor_item(home[hit])).is_empty() and not s.get("insect_boxes",{}).get("%s:%s" % [_area,hit],{}).get("ids",[]).is_empty(): return _fail("insect_box_not_empty")
					reward={"items":[{"id":Config.decor_item(home[hit]),"quantity":1,"quality":0}]}
					home.erase(hit)
					_switch_forget(s,"%s:%s" % [_area,hit])
					if home.is_empty(): decor.erase(_area)
					else: decor[_area]=home
			if decor.is_empty(): s.erase("decor")
			else: s["decor"]=decor
			if action in ["decor_place","decor_take"]: _box_reconcile(s)
			result.decor=decor.duplicate(true); result.items=reward.get("items",[]).duplicate(true)
		"furniture_toggle":
			# 家具开关（2026-11-16，用户：灯能开关、火能点能熄；交互照星露谷）：只有自己家和自己农场上摆的能碰。
			# key 是“区域:家具格子键”（家里）或“m:地块编号”（农场）；value 只有留声机用（曲子编号，空字符串是停）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var key=args.get("key")
			if not key is String: return _fail("not_switchable")
			var item=_switch_item(s,key)
			if item=="" or not FurnitureSwitch.saved(item): return _fail("not_switchable")
			var states: Dictionary=s.get("furniture_on",{}).duplicate(true)
			var was_on=FurnitureSwitch.is_on(states,key,item)
			var next: Variant=0 if was_on else 1
			if FurnitureSwitch.kind(item)=="phonograph":
				next=args.get("value","")
				if not next is String or (next!="" and not next in FurnitureSwitch.phonograph_tracks()): return _fail("not_switchable")
			if typeof(next)==typeof(FurnitureSwitch.default_value(item)) and next==FurnitureSwitch.default_value(item): states.erase(key)
			else: states[key]=next
			if states.is_empty(): s.erase("furniture_on")
			else: s["furniture_on"]=states
			result.furniture_on=states.duplicate(true); result.key=key; result.on=FurnitureSwitch.is_on(states,key,item)
		"pet_toy_buy":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var toy=str(args.get("item_id",""))
			if not Config.PET_TOYS.has(toy): return _fail("unknown_item")
			cost={"money":int(Config.PET_TOYS[toy][1])}; reward={"items":[{"id":toy,"quantity":1,"quality":0}]}
			result.items=reward.items.duplicate(true)
		"pet_follow":
			# 跟着出门（好感 200）：在家门口叫它跟着，它就跟你走遍各张地图。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if not args.get("on") is bool: return _fail("invalid_pet")
			r=d.livestock.plan({"action":"follow","on":args.on},day,_livestock_minute(d),_livestock_weather(d),_ranch_mods(d))
			if r.ok: r=d.livestock.load_snapshot(r.candidate)
		"pet_gift":
			# 跑腿送礼（好感 800）：在家门口把礼物交给它，替你送到村民手里；信封玩具训练度越高一天送得越多（1～3 人）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var pet=d.livestock.snapshot().pet
			if pet.is_empty() or int(pet.affection)<int(Livestock.PET_UNLOCK.errand): return _fail("pet_not_ready")
			var sent=s.get("pet_errands",{})
			var today_sent=int(sent.get("count",0)) if int(sent.get("day",0))==int(day) else 0
			if today_sent>=1+Livestock.pet_drill(pet,"errand")/50: return _fail("pet_errand_limit")
			var npc=str(args.get("npc_id","")); var gift_item=str(args.get("item_id","")); var gift_quality=args.get("quality",0)
			if not npc in Village.ids() or not Ledger._integer(gift_quality,0,3) or not Config.has_item(gift_item): return _fail("invalid_gift")
			r=d.social.gift(npc,Catalog.product_of(gift_item),["normal","silver","gold","purple"][int(gift_quality)])
			if r.ok:
				cost={"items":[{"id":gift_item,"quantity":1,"quality":int(gift_quality)}]}
				s["pet_errands"]={"day":int(day),"count":today_sent+1}
				result.gift={"npc_id":npc,"gain":int(r.gain),"by_pet":true}
		"pet_pack_put","pet_pack_take":
			# 小背包（好感 600）：宠物背上的储物格，跟着时随时存取、不跟着时在家门口存取；小背带训练度越高格数越多（2～8 格）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var pet=d.livestock.snapshot().pet
			if pet.is_empty() or int(pet.affection)<int(Livestock.PET_UNLOCK.pack): return _fail("pet_not_ready")
			if not pet.get("follow",false) and (_area!=World.FARM or not (ClearMap.near_home(player_position,_cleared(s)) or ClearMap.near_pet_bed(player_position))): return _fail("home_out_of_reach")
			var item=args.get("item_id",""); var quality=args.get("quality",0); var quantity=args.get("quantity",1)
			if not item is String or not Config.has_item(item) or not Ledger._integer(quality,0,3) or not Ledger._integer(quantity,1,100000): return _fail("invalid_chest_item")
			var stacks=s.get("pet_pack",[]).duplicate(true); var index=-1
			for i in stacks.size():
				if stacks[i].id==item and int(stacks[i].quality)==int(quality): index=i
			if action=="pet_pack_put":
				if Config.survival_items().get(item,{}).get("type","goods")!="goods": return _fail("chest_refuses_tools")
				var amount=mini(int(quantity),_quantity_at(item,int(quality)))
				if amount<1: return _fail("item_required")
				if index<0:
					if stacks.size()>=_pet_pack_slots(pet): return _fail("chest_full")
					stacks.append({"id":item,"quality":int(quality),"quantity":0}); index=stacks.size()-1
				stacks[index].quantity=int(stacks[index].quantity)+amount
				cost={"items":[{"id":item,"quantity":amount,"quality":int(quality)}]}
			else:
				if index<0: return _fail("chest_item_missing")
				var amount=mini(int(quantity),int(stacks[index].quantity))
				stacks[index].quantity=int(stacks[index].quantity)-amount
				if stacks[index].quantity==0: stacks.remove_at(index)
				reward={"items":[{"id":item,"quantity":amount,"quality":int(quality)}]}
			result.items=reward.get("items",[]).duplicate(true)
			if stacks.is_empty(): s.erase("pet_pack")
			else: s["pet_pack"]=stacks
		"sheep_unlock":
			# 田所澄江的心愿（档案 §16：交 5 瓶牛奶 → 牧场开始卖羊）；田所澄江成为可对话村民前先在牧场直接交（暂定）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			r=d.livestock.plan({"action":"unlock_sheep"},day,_livestock_minute(d),_livestock_weather(d),_ranch_mods(d))
			if r.ok:
				cost=r.cost
				r=d.livestock.load_snapshot(r.candidate)
				result.sheep=true
		"tool_swing":
			var swing_tool=str(args.tool_id)
			var charge=int(args.get("charge",0))
			cost={"stamina":(int(Config.SWING_STAMINA[swing_tool]) if bool(args.get("empty",false)) else 0)+int(Config.CHARGE_STAMINA.get(swing_tool,0))*charge}
			result.swing={"tool_id":swing_tool,"charge":charge,"empty":bool(args.get("empty",false))}
		"charm_use":
			# 护身符（2026-11-11，效果开发定·暂定，见 Config.CHARMS）：用掉一个，当天有效，新的换掉旧的。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var charm=str(args.get("item_id",""))
			if not Config.CHARMS.has(charm): return _fail("not_a_charm")
			if _quantity(charm)<1: return _fail("item_required")
			cost={"items":[{"id":charm,"quantity":1,"quality_policy":"lowest_first"}]}
			s["charm"]={"id":charm,"day":int(day)}
			result.charm=charm
		"ranch_wish":
			# 原件苏禾的两个心愿（主管 2026-11-11 定补上，田所澄江在牧场提）：她 6 心交 3 份羊毛 → 自动喂食器；8 心交大鸡蛋、大牛奶 → 送一头小牛、动物好感翻倍。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var wish=str(args.get("wish",""))
			if not Livestock.RANCH_WISHES.has(wish): return _fail("unknown_wish")
			if int(d.social.status(RANCH_WISH_NPC).get("stars",0))<int(RANCH_WISH_HEARTS[wish]): return _fail("wish_locked")
			r=d.livestock.plan({"action":"ranch_wish","wish":wish},day,_livestock_minute(d),_livestock_weather(d),_ranch_mods(d))
			if r.ok:
				cost=r.cost; result.ranch_wish=wish; result.events=r.events.duplicate(true)
				r=d.livestock.load_snapshot(r.candidate)
		"pet_adopt","pet_care","pet_rename":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var request={}
			if action=="pet_adopt": request={"action":"adopt","kind":args.get("kind","")}
			elif action=="pet_rename": request={"action":"rename","name":args.get("name","")}
			else:
				var care=args.get("care","")
				var held={"touch":"","food":"pet_food","water":"watering_can","train":"pet_toy"}
				if care is String and Livestock.PET_TOYS.has(care): held[care]=care # 指定哪种训练玩具（用户 2026-11-02）
				if not care is String or not held.has(care): return _fail("invalid_pet_care")
				request={"action":"pet","held":held[care]}
			r=d.livestock.plan(request,day,_livestock_minute(d),_livestock_weather(d),_ranch_mods(d))
			if r.ok:
				cost=r.cost; reward=r.reward
				for event in r.events:
					if event.type=="pet_cared": observation_kind="pet_care"
				r=d.livestock.load_snapshot(r.candidate)
		"slot_move":
			# 档案 §1 背包: rearrange slots; nothing enters or leaves the bag.
			if not _is_clear_farm(): return _fail("content_unavailable")
			var limit=Layout.capacity(int(s.get("backpack",0)))
			if not Ledger._integer(args.from,0,limit-1) or not Ledger._integer(args.to,0,limit-1) or int(args.from)==int(args.to): return _fail("invalid_slot")
			if not Layout.occupied(s.get("layout",[]),state.slots,int(args.from)): return _fail("empty_slot")
			s["layout"]=Layout.move(s.get("layout",[]),state.slots,int(args.from),int(args.to))
		"item_discard":
			# 扔东西（2026-11-11 主管定：背包满时在矿层面板、砍树时都能打开背包扔掉，不自动丢）：按背包里第几格扔几个，扔了就没了；工具不能扔。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var limit=Layout.capacity(int(s.get("backpack",0)))
			if not Ledger._integer(args.slot,0,limit-1) or not Ledger._integer(args.quantity,1,1000000): return _fail("invalid_slot")
			var stack_at=Layout.positions(s.get("layout",[]),state.slots).find(int(args.slot))
			if stack_at<0: return _fail("empty_slot")
			var stack=state.slots[stack_at]
			if bool(Config.item(str(stack.id)).get("tool",false)): return _fail("tool_not_discardable")
			var thrown=mini(int(args.quantity),int(stack.quantity))
			cost={"items":[{"id":str(stack.id),"quantity":thrown,"quality":int(stack.quality)}]}
			result["discarded"]={"id":str(stack.id),"quantity":thrown,"quality":int(stack.quality)}
		"rod_equip":
			# 饵、浮漂钓具、竿饰装在竿上（用户 2026-11-12 定）：从背包移到这根竿上，跟着竿走（同一种竿共用一套，暂定）。
			# 饵一格放一种，可以一整摞；钓具、竿饰一件。格子里已经有别的东西要先取下。背包里那件用了一半的假饵、钓具先装上去。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var rod=str(args.get("rod",""));var slot=str(args.get("slot",""));var item=str(args.get("item_id",""))
			if not FarmFishing.rods().has(rod) or _quantity(rod)<1: return _fail("fishing_rod_required")
			if not slot in ["bait","tackle","charm"]: return _fail("invalid_rod_slot")
			if not slot in _rod_slots(rod): return _fail("rod_cannot_"+slot)
			if not _slot_table(slot).has(item): return _fail("not_rod_"+slot)
			var have=_quantity(item)
			if have<1: return _fail(slot+"_required")
			var gear_all: Dictionary=s.get("rod_gear",{}).duplicate(true);var mine: Dictionary=gear_all.get(rod,{})
			var entry: Dictionary=mine.get(slot,{})
			if not entry.is_empty() and (str(entry.id)!=item or slot!="bait"): return _fail("rod_slot_taken")
			var n=1
			if slot=="bait":
				n=int(args.get("quantity",have)) if Ledger._integer(args.get("quantity",have),1,have) else -1
				if n<1: return _fail("invalid_quantity")
			if entry.is_empty():
				entry={"id":item}
				if slot=="bait": entry["count"]=0
				if slot!="charm":
					var wear: Dictionary=s.get("gear_wear",{}).duplicate()
					entry["used"]=int(wear.get(item,0));wear.erase(item)
					if wear.is_empty(): s.erase("gear_wear")
					else: s["gear_wear"]=wear
			if slot=="bait": entry.count=int(entry.count)+n
			mine[slot]=entry;gear_all[rod]=mine;s["rod_gear"]=gear_all
			cost={"items":[{"id":item,"quantity":n}]}
			result["rod"]=rod;result["slot"]=slot;result["item_id"]=item;result["quantity"]=n
		"rod_unequip":
			# 取下放回背包（背包满了取不下来）；用了一半的假饵、钓具，用过的竿数并回背包的磨损记录，总共能用的竿数不变。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var rod=str(args.get("rod",""));var slot=str(args.get("slot",""))
			var gear_all: Dictionary=s.get("rod_gear",{}).duplicate(true);var mine: Dictionary=gear_all.get(rod,{})
			if not mine.has(slot): return _fail("rod_slot_empty")
			var entry: Dictionary=mine[slot];var item=str(entry.id);var back=int(entry.get("count",1))
			if int(entry.get("used",0))>0:
				var wear: Dictionary=s.get("gear_wear",{}).duplicate();var total=int(wear.get(item,0))+int(entry.used)
				if total>=FarmFishing.gear_uses(item):
					back-=1;total-=FarmFishing.gear_uses(item)
				if total>0: wear[item]=total
				else: wear.erase(item)
				if wear.is_empty(): s.erase("gear_wear")
				else: s["gear_wear"]=wear
			mine.erase(slot)
			if mine.is_empty(): gear_all.erase(rod)
			else: gear_all[rod]=mine
			if gear_all.is_empty(): s.erase("rod_gear")
			else: s["rod_gear"]=gear_all
			if back>0:
				reward={"items":[{"id":item,"quantity":back,"quality":0}]}
				result["items"]=reward.items.duplicate(true)
			result["rod"]=rod;result["slot"]=slot;result["item_id"]=item;result["quantity"]=back
		"backpack_upgrade":
			# 背包容量照原件，升级价格为开发定（用户 2026-11-09 授权）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var level=int(s.get("backpack",0))
			if level>=Config.BACKPACK_PRICES.size(): return _fail("backpack_max")
			cost={"money":int(Config.BACKPACK_PRICES[level])}
			s["backpack"]=level+1; result["backpack"]=Layout.capacity(level+1)
		"errand_search","errand_complete":
			# 档案 §25：到线索位置搜索，在指定店铺或点位交还失物、交付材料。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var errand_id=_errand_today(d,int(day))
			if errand_id=="": return _fail("no_errand")
			var errand=Config.street_errands()[errand_id]; var record=s.get("errand",{}).duplicate()
			if int(record.get("day",0))!=int(day) or str(record.get("id",errand_id))!=errand_id: record={"day":int(day),"found":false,"done":false}
			record["id"]=errand_id
			if record.done: return _fail("errand_done")
			if action=="errand_search":
				if not errand.has("find") or record.found: return _fail("nothing_to_search")
				if _area!=str(errand.find.area) or player_position.distance_to(Vector2(errand.find.x,errand.find.y))>ERRAND_REACH: return _fail("errand_out_of_reach")
				record.found=true
			else:
				var site=errand.target
				if _area!=str(site.area) or player_position.distance_to(Vector2(site.position[0],site.position[1]))>float(site.reach)+24.0: return _fail("errand_site_out_of_reach")
				if errand.has("find") and not record.found: return _fail("errand_not_found")
				if errand.has("items"):
					var bring: Dictionary=errand.items
					cost={"items":[]}
					for item in bring:
						if _quantity(item)<int(bring[item]): return _fail("item_required")
						cost.items.append({"id":item,"quantity":int(bring[item]),"quality_policy":"lowest_first"})
				record.done=true; reward={"money":Config.ERRAND_MONEY}
				# 档案 §25：100G、委托人好感 +25。
				var client_id=str(errand.npc)
				if client_id!="":
					var liked=d.social.gain(client_id,Config.ERRAND_FRIENDSHIP)
					if liked.ok: result["friendship"]={"npc_id":client_id,"gain":int(liked.gain)}
			s["errand"]=record
			result["errand"]={"id":errand_id,"found":record.found,"done":record.done}
		"insect_bag","insect_bag_buy":
			# 斗虫虫包（用户 2026-11-01）：只有虫包里的虫能去挑战训练师、村民和大会；虫包在榊怜司店买（格数与价格开发定（用户 2026-11-09 授权））。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if s.active_battle!="": return _fail("session_active")
			if action=="insect_bag_buy":
				var kind=str(args.get("size",""))
				if not Config.INSECT_BAGS.has(kind): return _fail("unknown_insect_bag")
				r=d.insects.bag_resize(int(Config.INSECT_BAGS[kind].slots))
				cost={"money":int(Config.INSECT_BAGS[kind].price)}
				result.insect_bag=int(Config.INSECT_BAGS[kind].slots)
			else:
				var uid=str(args.get("insect_id",""))
				if not args.get("put") is bool: return _fail("invalid_insect_bag")
				if args.put and d.insects.snapshot().bugs.has(uid) and not d.insects.snapshot().bugs[uid].adult: return _fail("larva_cannot_battle")
				r=d.insects.bag_put(uid) if args.put else d.insects.bag_take(uid)
		"insect_store":
			# 虫箱仓库（2026-11-11 主管定，越玩越慢）：put 为真把虫箱里的一只放进仓库，为假从仓库取回虫箱（虫箱满了取不出）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if s.active_battle!="" or not match_info.is_empty(): return _fail("session_active")
			var uid=str(args.get("insect_id",""))
			if not args.get("put") is bool: return _fail("invalid_insect_store")
			var storage: Dictionary=s.get("insect_storage",{}).duplicate(true)
			# 虫箱（2026-11-12）：发过捉虫套件的存档里仓库就是捕虫笼：只能把箱里的虫装回笼子（笼子有空位、站在箱子跟前），取出用 insect_move。
			if _cage_mode(s):
				if not args.put: return _fail("use_insect_move")
				var from_box=_box_of(s,uid)
				if from_box=="": return _fail("insect_not_in_box")
				if not _near_box_group(s,str(s.insect_boxes[from_box].area)): return _fail("insect_box_out_of_reach")
				if storage.size()>=_cage_cap(s): return _fail("cage_full")
				if d.insects.snapshot().get("bag",{}).get("ids",[]).has(uid): return _fail("insect_in_bag")
			if args.put: r=_store_insect(s,d,storage,uid,int(day))
			elif not storage.has(uid): return _fail("unknown_insect")
			elif d.insects.snapshot().bugs.size()>=insect_box_cap: return _fail("insect_box_full")
			else:
				# 取出：到手天数按日历补上（同养蛊瓮开瓮），来历放回虫箱的来历表。
				var taken: Dictionary=storage[uid].bug.duplicate(true); taken.reared=int(taken.reared)+int(day)-int(storage[uid].day)
				r=d.insects.put_back(taken)
				if r.ok: s.insect_ecology.origins[uid]=storage[uid].origin; storage.erase(uid)
			if r.ok:
				if storage.is_empty(): s.erase("insect_storage")
				else: s["insect_storage"]=storage
				if _cage_mode(s) and args.put: _box_drop(s,uid)
				result.insect_box={"count":d.insects.snapshot().bugs.size(),"stored":storage.size()}
		"insect_cage_buy":
			# 买更大的捕虫笼（2026-11-12，斗虫用品店；中笼随时、大笼房屋 2 级后，暂定）：换掉旧的，笼里的虫跟着过去。
			if not _cage_mode(s): return _fail("content_unavailable")
			if not _site_near("ahu_insect_shop"): return _fail("shop_location_required")
			var size=str(args.get("size",""))
			if not InsectBoxes.CAGES.has(size) or InsectBoxes.cage_capacity(size)<=_cage_cap(s): return _fail("invalid_cage_size")
			if size=="large" and int(d.production.snapshot().get("house",0))<2: return _fail("cage_locked")
			cost={"money":int(InsectBoxes.CAGES[size].price)}
			var cage: Dictionary=s.insect_cage.duplicate(); cage.kind=size; s["insect_cage"]=cage
			_cage_over_check(s)
			result.cage=size; r={"ok":true}
		"insect_move","insect_put_all":
			# 虫箱（2026-11-12）：把笼里的虫放进箱子，或者在同一组的箱子之间搬家；“全放进来”按习性分到这一组住对的箱子，放不下的留在笼里。
			if not _cage_mode(s): return _fail("content_unavailable")
			if s.active_battle!="" or not match_info.is_empty(): return _fail("session_active")
			var target=str(args.get("box_id",""))
			var boxes: Dictionary=s.get("insect_boxes",{})
			if not boxes.has(target): return _fail("unknown_insect_box")
			var group=str(boxes[target].area)
			if not _near_box_group(s,group): return _fail("insect_box_out_of_reach")
			var storage: Dictionary=s.get("insect_storage",{}).duplicate(true)
			var porch: Dictionary=s.get("insect_porch",{}).duplicate(true)  # 家门口的临时虫笼（2026-11-13），回家放进虫箱时一起处理
			var moved=[]
			if action=="insect_move":
				var uid=str(args.get("insect_id",""))
				if _box_room(s,target)<1: return _fail("insect_box_full")
				var from_box=_box_of(s,uid)
				if from_box!="":
					if from_box==target: return _fail("insect_already_there")
					if str(boxes[from_box].area)!=group: return _fail("insect_box_other_group")
					_box_drop(s,uid)
				elif storage.has(uid):
					r=_thaw_insect(s,d,storage,uid,int(day))
					if not r.ok: return r
				elif porch.has(uid):
					r=_thaw_insect(s,d,porch,uid,int(day))
					if not r.ok: return r
				else: return _fail("unknown_insect")
				s.insect_boxes[target].ids.append(uid); moved.append({"insect_id":uid,"box_id":target})
			else:
				for held in [porch,storage]:
					for uid in held.keys():
						var species=str(held[uid].bug.species)
						var pick=_box_for(s,group,species,bool(held[uid].bug.get("adult",true)))
						if pick=="": continue
						if not _thaw_insect(s,d,held,uid,int(day)).ok: continue
						s.insect_boxes[pick].ids.append(uid); moved.append({"insect_id":uid,"box_id":pick})
			if storage.is_empty(): s.erase("insect_storage")
			else: s["insect_storage"]=storage
			if porch.is_empty(): s.erase("insect_porch")
			else: s["insect_porch"]=porch
			_cage_over_check(s)
			result.moved=moved; result.cage_left=storage.size(); result.porch_left=porch.size(); r={"ok":true}
		"insect_name":
			# 给虫取名字（用户 2026-11-16）：虫箱里随时能改、能清空；名字记在按虫编号的表里（规则见 insect_names.gd）。
			# name 是空的（或全是空格）就是不取名：照样记一笔“问过了”，第一次放进虫箱时不再问。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var uid=str(args.get("insect_id",""))
			if not args.get("name") is String: return _fail("invalid_insect_name")
			if not _insect_alive(s,d).has(uid): return _fail("unknown_insect")
			var given=InsectNames.clean(str(args.name))
			if not InsectNames.fits(given): return _fail("insect_name_too_long")
			var name_book: Dictionary=s.get("insect_names",{}).duplicate(true)
			name_book[uid]=given; s["insect_names"]=name_book
			result.insect_name={"insect_id":uid,"name":given}
		"insect_name_many":
			# 一次给好几只取名（第一次放进虫箱时合成一张列表问，每只一行，都能留空）：names {虫编号: 名字}。
			# 有一只不对就整条不算，不会只记一半。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var asked=args.get("names")
			if not asked is Dictionary or asked.is_empty() or asked.size()>InsectNames.MAX_BATCH: return _fail("invalid_insect_name")
			var living=_insect_alive(s,d); var many_book: Dictionary=s.get("insect_names",{}).duplicate(true); var written={}
			for key in asked:
				if not key is String or not asked[key] is String: return _fail("invalid_insect_name")
				if not living.has(key): return _fail("unknown_insect")
				var each=InsectNames.clean(str(asked[key]))
				if not InsectNames.fits(each): return _fail("insect_name_too_long")
				many_book[key]=each; written[key]=each
			s["insect_names"]=many_book
			result.insect_names=written
		"insect_release":
			# 放走一只（笼子满了又来新虫时当场选；平时笼里、箱里的也能放走）。放走的虫就没了。
			if not _cage_mode(s): return _fail("content_unavailable")
			if s.active_battle!="" or not match_info.is_empty(): return _fail("session_active")
			var uid=str(args.get("insect_id",""))
			var storage: Dictionary=s.get("insect_storage",{}).duplicate(true)
			if storage.has(uid):
				storage.erase(uid)
				if storage.is_empty(): s.erase("insect_storage")
				else: s["insect_storage"]=storage
			else:
				var from_box=_box_of(s,uid)
				if from_box=="": return _fail("unknown_insect")
				if not _near_box_group(s,str(s.insect_boxes[from_box].area)): return _fail("insect_box_out_of_reach")
				if d.insects.snapshot().get("bag",{}).get("ids",[]).has(uid): return _fail("insect_in_bag")
				r=d.insects.remove_bug(uid)
				if not r.ok: return r
				s.insect_ecology.origins.erase(uid); _box_drop(s,uid)
			_cage_over_check(s)
			result.released=uid; r={"ok":true}
		"gu_seal","gu_open":
			if action=="gu_seal" and not _unlocked(d,"gu_jar"): return _fail("feature_locked")
			# 养蛊瓮（封瓮时间开发定（用户 2026-11-09 授权），资格不变）：同体型、同类、都是 1 级的 3～6 只成虫连同来历一起封进瓮里（离开虫箱）；
			# 3 天后开瓮，两两真实斗虫到只剩一只，输的死去；活下来的那只成长加速 15%、得「蛊王」标记（用户 2026-11-02）；一只虫一生只能进一次瓮（防反复刷）；融合时这些都不继承。每场的双方与种子都给出来，开瓮后可以回放。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if s.active_battle!="": return _fail("session_active")
			var plot=str(args.plot_id); var jars=s.get("gu_jars",{}).duplicate(true)
			if action=="gu_seal":
				if jars.has(plot): return _fail("gu_jar_sealed")
				var ids=args.get("insects")
				if not ids is Array or ids.size()<int(Config.GU_JAR.min) or ids.size()>int(Config.GU_JAR.max): return _fail("gu_count")
				var bugs=d.insects.snapshot().bugs; var seen={}; var size=-1.0; var kind=""
				var run=s.get("trainer_run",{}); var duel=s.get("duel_run",{})
				var engaged=[run.get("fighter",""),duel.get("fighter","")]+run.get("fallen",[])+duel.get("fallen",[])
				for id in ids:
					if not id is String or seen.has(id) or not bugs.has(id): return _fail("unknown_insect")
					seen[id]=true
					var b=bugs[id]
					if not b.adult or b.get("legendary",false) or InsectLife.supernatural(str(b.species)) or int(b.level)!=1: return _fail("gu_rule_unmet")
					if b.has("gu"): return _fail("gu_once")
					if id in engaged: return _fail("insect_busy")
					for pair in d.insects.snapshot().pairs.values():
						if id in [pair.a,pair.b]: return _fail("already_owned_by_box")
					var body=Config.insect_size(str(InsectLife.metadata(str(b.get("parts",[b.species])[0])).get("name","")))
					if size<0.0:
						size=body; kind=_duel_kind(b)
					elif body!=size or _duel_kind(b)!=kind: return _fail("gu_rule_unmet")
				var jar={"day":int(day),"bugs":{},"origins":{}}
				for id in ids:
					jar.bugs[id]=bugs[id].duplicate(true); jar.origins[id]=s.insect_ecology.origins[id].duplicate(true)
					r=d.insects.remove_bug(id)
					if not r.ok: return r
					s.insect_ecology.origins.erase(id)
				jars[plot]=jar; s["gu_jars"]=jars
				result.gu={"sealed":ids.duplicate(),"ready_day":int(day)+int(Config.GU_JAR.days)}
			else:
				if not jars.has(plot): return _fail("gu_jar_empty")
				var jar=jars[plot]
				if int(day)<int(jar.day)+int(Config.GU_JAR.days): return _fail("gu_jar_not_ready")
				var alive=jar.bugs.keys(); alive.sort()
				var matches=[]; var bout=0
				while alive.size()>1:
					var i=mini(alive.size()-1,int(floor(_wind_roll(_save_id,int(day),"gu|%s|%d|a" % [plot,bout])*alive.size()))); var a=str(alive[i]); alive.remove_at(i)
					var j=mini(alive.size()-1,int(floor(_wind_roll(_save_id,int(day),"gu|%s|%d|b" % [plot,bout])*alive.size()))); var b=str(alive[j]); alive.remove_at(j)
					# 先存一遍再读出来，开瓮与回放用的数值完全一样。
					var left=JSON.parse_string(JSON.stringify(_gu_actor(jar.bugs[a],a))); var right=JSON.parse_string(JSON.stringify(_gu_actor(jar.bugs[b],b)))
					var fight_seed=int(_wind_roll(_save_id,int(day),"gu|%s|%d|seed" % [plot,bout])*2147483647.0)
					var fight=Arena.new()
					if not fight.configure(left,right,Config.battle_options(),fight_seed).ok: return _fail("gu_battle")
					var guard=0
					while fight.snapshot().result.is_empty() and guard<20000:
						fight.advance(0.5); guard+=1
					var won=str(fight.snapshot().result.get("winner",""))
					if won!=a and won!=b:
						# 平局：剩血比例高的活下来。
						var last=fight.snapshot().actors
						won=a if float(last[0].hp)/maxf(1.0,float(last[0].stats["血量"]))>=float(last[1].hp)/maxf(1.0,float(last[1].stats["血量"])) else b
					matches.append({"a":a,"b":b,"seed":fight_seed,"winner":won,"left":left,"right":right})
					alive.append(won); bout+=1
				var winner=str(alive[0]); var bug=jar.bugs[winner].duplicate(true); var eaten=jar.bugs.size()-1
				bug["gu"]=1
				bug.reared=int(bug.reared)+int(day)-int(jar.day)
				if eaten>=2 and not "gu_king" in bug.get("marks",[]): bug["marks"]=bug.get("marks",[])+["gu_king"]
				r=d.insects.put_back(bug)
				if not r.ok: return r
				s.insect_ecology.origins[winner]=jar.origins[winner]
				d.insects.bag_put(winner)
				var names={}
				for id in jar.bugs: names[id]=str(InsectLife.metadata(str(jar.bugs[id].species)).get("name",""))
				# 取了名字的（2026-11-16）：开瓮窗口和回放提示叫名字；死掉的那些名字随后清掉，这里先带出去。
				var nicks={}
				for id in jar.bugs:
					if InsectNames.of(s.get("insect_names",{}),str(id))!="": nicks[id]=InsectNames.of(s.get("insect_names",{}),str(id))
				jars.erase(plot); s["gu_jars"]=jars
				result.gu={"winner":winner,"eaten":eaten,"king":eaten>=2,"matches":matches,"names":names,"nicks":nicks}
		"match_start":
			# 对战流程（用户 2026-11-09 确认）：开局随机定谁先派，一次派一只；赛前不显示对手的阵容。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if battle_match!=null or s.active_battle!="": return _fail("session_active")
			var mode=str(args.get("mode","practice")); var bugs=d.insects.snapshot().bugs
			var players=[]; var rivals=[]; var opts={}; var info={"mode":mode,"levels":{}}
			# 2026-11-11 修：这场可能拿到的物品奖励（每组都要放得下）。原来打完才发现背包满，battle_finish 被拒、比赛卡死什么都做不了。
			var prize_sets=[]
			var item_list=func(table: Dictionary) -> Array:
				var out=[]
				for k in table: out.append({"id":str(k),"quantity":int(table[k])*(2 if str(k)=="rare_egg" and _altar_done(s,"forest") else 1),"quality":0})
				return out
			match mode:
				"practice":
					# 练习赛：虫包里的虫对一只等级相近的野虫，不伤虫、不赢钱。
					var top=1
					for id in bugs:
						if _can_fight(bugs[id]) and _in_bag(d,id): players.append(_player_fighter(d,id)); top=maxi(top,int(bugs[id].level))
					var wild=_practice_rival(top,int(day))
					if wild.is_empty(): return _fail("practice_unavailable")
					rivals.append(_rival_fighter(wild,0)); info.levels["rival_0"]=0; opts.rival_tier=1
					result["practice"]={"species":wild.species,"level":wild.level}
				"trainer":
					var trainer=str(args.get("trainer_id",""))
					if not Config.TRAINERS.has(trainer): return _fail("unknown_trainer")
					for id in bugs:
						if _can_fight(bugs[id]) and _in_bag(d,id): players.append(_player_fighter(d,id))
					var team=Config.TRAINERS[trainer].team
					for i in team.size():
						var made=_trainer_rival(trainer,i)
						if made.is_empty(): return _fail("trainer_config")
						rivals.append(_rival_fighter(made,i)); info.levels["rival_%d" % i]=int(team[i][1])
					opts.rival_tier=Config.trainer_tier(trainer,team.size()-1); info.trainer=trainer
					if args.has("wager_id"):
						# 档案 §15 赌虫：开打前押一只（传说虫不能押、手上至少 2 只、每位每天一次），对方随机押一只。
						var staked=args.wager_id
						if not staked is String or not bugs.has(staked) or bugs[staked].get("legendary",false) or InsectLife.supernatural(str(bugs[staked].species)) or bugs.size()<2: return _fail("wager_not_allowed")
						if int(s.get("trainers_beaten",{}).get(trainer,0))==int(day): return _fail("wager_once_a_day")
						for pair in d.insects.snapshot().pairs.values():
							if staked in [pair.a,pair.b]: return _fail("already_owned_by_box")
						info.wager={"mine":staked,"theirs":mini(team.size()-1,int(floor(_wind_roll(_save_id,int(day),"wager|"+trainer)*team.size())))}
				"duel":
					var npc=str(args.get("npc_id",""))
					if not Config.VILLAGER_DUELS.has(npc): return _fail("unknown_npc")
					if not _unlocked(d,"village_duels"): return _fail("feature_locked")
					var near=_npc_reachable(d,npc)
					if not near.ok: return near
					var week=int((day-1)/7)
					if int(s.get("duels",{}).get(npc,-1))==week: return _fail("duel_once_a_week")
					var rule=_duel_rule(npc,week); var team=_duel_team(d,npc,rule); var tier=int(Config.VILLAGER_DUELS[npc].tier)
					for id in bugs:
						if _can_fight(bugs[id]) and _in_bag(d,id) and _duel_fits(bugs[id],rule): players.append(_player_fighter(d,id))
					for i in team.size():
						var made=_duel_actor(team[i],tier,"duel|%s|%d|%d" % [npc,week,i])
						if made.is_empty(): return _fail("duel_config")
						rivals.append(_rival_fighter(made,i)); info.levels["rival_%d" % i]=int(team[i][1])
					opts.limit=int(rule.get("count",1)); opts.rival_tier=tier
					info.npc=npc; info.count=team.size()
					if not players.is_empty():
						var weeks=s.get("duels",{}).duplicate(); weeks[npc]=week; s["duels"]=weeks # 开打就算用掉这周
				"dojo":
					# 斗虫馆段位赛（用户 2026-11-09 确认）：三局两胜，每局换一套阵容；每位守关人每天一次；不加好感、不占每周切磋。
					var hall=_dojo_access(d,d.clock)
					if not hall.ok: return hall
					if not _dojo_has_fighter(d): return _fail("dojo_need_insect")
					var rank=int(args.get("rank",0)); var dojo=s.get("dojo",{}).duplicate(true); var cleared=int(dojo.get("rank",0))
					if tower_ready() and tower_floor(_area)!=rank: return _fail("tower_wrong_floor") # 斗虫塔：上到第 rank 层找那一层的守关人
					if rank<1 or rank>10 or rank>cleared+1: return _fail("dojo_rank_locked")
					if Dojo.GATES.has(rank) and not _unlocked_region(d,str(Dojo.GATES[rank])): return _fail("dojo_gate_locked")
					var series=dojo.get("series",{})
					if series.is_empty() or int(series.rank)!=rank or int(series.day)!=int(day):
						if int(dojo.get("tried",{}).get(str(rank),0))==int(day): return _fail("dojo_once_a_day")
						# 2026-11-11 修：今天另一段的三局两胜打了一半，先打完（原来开别的段会把它冲掉、输的局作废，同一段一天能反复重来）。
						if not series.is_empty() and int(series.day)==int(day) and int(series.game)>0: return _fail("dojo_series_in_progress")
						series={"rank":rank,"day":int(day),"game":0,"wins":0,"losses":0}
					dojo.series=series; s["dojo"]=dojo
					for id in bugs:
						if _can_fight(bugs[id]) and _in_bag(d,id): players.append(_player_fighter(d,id))
					var top=_bag_top_level(d)
					var keeper: Dictionary = Dojo.KEEPERS[rank-1]
					var lineup=_dojo_lineup(rank,int(series.game),Dojo.keeper_level(rank,top,cleared>=rank),"dojo|%d|%d|%d" % [rank,int(day),int(series.game)])
					for i in lineup.size(): rivals.append(_rival_fighter(lineup[i],i)); info.levels["rival_%d" % i]=int(lineup[i].level)
					if rivals.is_empty(): return _fail("dojo_config")
					opts.rival_tier=10 if keeper.get("smart",false) else rank
					info.rank=rank; info.keeper=str(keeper.name)
					if rank>cleared: prize_sets.append(item_list.call(Dojo.REWARDS[rank-1].items))
					result["dojo"]={"rank":rank,"keeper":str(keeper.name),"game":int(series.game),"wins":int(series.wins),"losses":int(series.losses),"archetype":str(Dojo.lineup_order(rank)[int(series.game)])}
				"spar":
					# 练习赛（陪练虫，可指定重甲、游击、连击、消耗）：不伤虫、不赢钱。
					var hall=_dojo_access(d,d.clock)
					if not hall.ok: return hall
					if not _dojo_has_fighter(d): return _fail("dojo_need_insect")
					var kind=str(args.get("archetype","heavy"))
					if not Dojo.SPAR.has(kind): return _fail("unknown_archetype")
					for id in bugs:
						if _can_fight(bugs[id]) and _in_bag(d,id): players.append(_player_fighter(d,id))
					var tier=clampi(2+int(s.get("dojo",{}).get("rank",0))/2,2,7)
					var team=_archetype_team(kind,Dojo.TEAM_SIZE,maxi(1,_bag_top_level(d)),tier,"spar|%s|%d|%d" % [kind,int(day),int(ledger.resource_snapshot().revision)])
					for i in team.size(): rivals.append(_rival_fighter(team[i],i)); info.levels["rival_%d" % i]=0
					opts.rival_tier=tier
				"challenge":
					# 限定挑战（用户 2026-11-09 确认）：第 3 段后开放，双方同样受限，每段一局，段位不超过普通段位。
					var hall=_dojo_access(d,d.clock)
					if not hall.ok: return hall
					if not _dojo_has_fighter(d): return _fail("dojo_need_insect")
					var kind=str(args.get("challenge","")); var spec: Dictionary=Dojo.CHALLENGES.get(kind,{})
					if spec.is_empty(): return _fail("unknown_challenge")
					var dojo=s.get("dojo",{}); var normal=int(dojo.get("rank",0))
					if normal<Dojo.CHALLENGE_OPEN_RANK: return _fail("challenge_locked")
					var record: Dictionary=dojo.get("challenges",{}).get(kind,{})
					var rank=int(args.get("rank",0))
					if rank<1 or rank>10 or rank>int(record.get("rank",0))+1 or rank>normal: return _fail("dojo_rank_locked")
					var rule: Dictionary=spec.rule.duplicate(true)
					var solo=str(record.get("bug",""))
					for id in bugs:
						if not (_can_fight(bugs[id]) and _in_bag(d,id) and _duel_fits(bugs[id],rule)): continue
						if kind=="solo" and solo!="" and id!=solo: continue
						players.append(_player_fighter(d,id))
					var team=_challenge_team(d,rule,rank,"challenge|%s|%d|%d" % [kind,rank,int(day)])
					for i in team.size(): rivals.append(_rival_fighter(team[i],i)); info.levels["rival_%d" % i]=int(team[i].level)
					if rivals.is_empty(): return _fail("challenge_config")
					opts.limit=int(rule.get("count",3)); opts.rival_tier=rank; opts.same_species=bool(rule.get("same_species",false))
					info.challenge=kind; info.rank=rank
					if rank==10 and rank>int(record.get("rank",0)): prize_sets.append(item_list.call({str(spec.trophy):1,Dojo.HALL_TROPHY:1}))
				"dojo_wager","dojo_winback":
					# 赌虫（原件保留）：对打过的守关人押一只，对方也押一只；输掉的虫 7 天内能找这位守关人赢回来（用户 2026-11-09 加的保护）。
					var hall=_dojo_access(d,d.clock)
					if not hall.ok: return hall
					if not _dojo_has_fighter(d): return _fail("dojo_need_insect")
					var dojo=s.get("dojo",{}).duplicate(true); var rank=int(args.get("rank",0))
					if rank<1 or rank>int(dojo.get("rank",0)): return _fail("dojo_rank_locked")
					if int(dojo.get("wagered",{}).get(str(rank),0))==int(day): return _fail("wager_once_a_day")
					var held: Dictionary=dojo.get("held",{}).get(str(rank),{})
					if mode=="dojo_winback" and (held.is_empty() or int(day)-int(held.day)>Dojo.WINBACK_DAYS): return _fail("nothing_to_win_back")
					var lineup=_dojo_lineup(rank,0,Dojo.keeper_level(rank,_bag_top_level(d),true),"wager|%d|%d" % [rank,int(day)])
					for id in bugs:
						if _can_fight(bugs[id]) and _in_bag(d,id): players.append(_player_fighter(d,id))
					for i in lineup.size(): rivals.append(_rival_fighter(lineup[i],i)); info.levels["rival_%d" % i]=int(lineup[i].level)
					if rivals.is_empty(): return _fail("dojo_config")
					if mode=="dojo_wager":
						var staked=args.get("wager_id")
						if not staked is String or not bugs.has(staked) or bugs[staked].get("legendary",false) or InsectLife.supernatural(str(bugs[staked].species)) or bugs.size()<2: return _fail("wager_not_allowed")
						if dojo.get("held",{}).has(str(rank)): return _fail("win_back_first")
						for pair in d.insects.snapshot().pairs.values():
							if staked in [pair.a,pair.b]: return _fail("already_owned_by_box")
						var theirs=mini(lineup.size()-1,int(floor(_wind_roll(_save_id,int(day),"dojo_wager|%d" % rank)*lineup.size())))
						info.wager={"mine":staked,"theirs":theirs,"species":str(lineup[theirs].species),"level":int(lineup[theirs].level)}
					var wagered=dojo.get("wagered",{}).duplicate(); wagered[str(rank)]=int(day); dojo["wagered"]=wagered; s["dojo"]=dojo
					opts.rival_tier=rank; info.rank=rank
				"arena":
					# 周六擂台赛（用户 2026-11-09 确认）：8 人小淘汰赛，每周一条限定条件；玩家那场真打，别人按实力掷骰。
					var hall=_dojo_access(d,d.clock,false)
					if not hall.ok: return hall
					if not _dojo_has_fighter(d): return _fail("dojo_need_insect")
					var minute=int(floor(_village_precise_minute(d.clock)))
					if int(d.clock.calendar().weekday)!=Dojo.ARENA_WEEKDAY or minute<Dojo.ARENA_OPEN or minute>=Dojo.ARENA_CLOSE: return _fail("arena_closed")
					var dojo=s.get("dojo",{}).duplicate(true); var week=int((day-1)/7); var arena: Dictionary=dojo.get("arena",{})
					if int(arena.get("week",-1))!=week:
						var b=Bracket.new(); var field=_arena_field(week)
						if field.size()<7: return _fail("arena_config")
						b.configure(field.slice(0,7)+[Bracket.PLAYER],int(_wind_roll(_save_id,int(day),"arena|%d" % week)*2147483647.0))
						arena={"week":week,"rule":_duel_rule("arena",week),"bracket":b.snapshot()}
						dojo["arena"]=arena; s["dojo"]=dojo
					var bracket=Bracket.new(); bracket.restore(arena.bracket)
					var foe=bracket.opponent_of(Bracket.PLAYER)
					if foe=="" or not bracket.alive(Bracket.PLAYER) or bracket.done(): return _fail("arena_done")
					var rule: Dictionary=arena.rule
					for id in bugs:
						if _can_fight(bugs[id]) and _in_bag(d,id) and _duel_fits(bugs[id],rule): players.append(_player_fighter(d,id))
					var team=_duel_team(d,foe,rule); var tier=int(Config.VILLAGER_DUELS[foe].tier)
					for i in team.size():
						var made=_duel_actor(team[i],tier,"arena|%d|%s|%d" % [week,foe,i])
						if made.is_empty(): return _fail("arena_config")
						rivals.append(_rival_fighter(made,i)); info.levels["rival_%d" % i]=int(team[i][1])
					opts.limit=int(rule.get("count",1)); opts.rival_tier=tier
					info.foe=foe; result["arena"]={"round":bracket.round_index(),"foe":Village.name_of(foe),"rule":_duel_rule_text(rule)}
				"cup":
					# 斗虫大会（用户 2026-11-09 确认，赛制照原件）：8 人签、三轮单败、每人 3 只；大会上受的伤不带走。
					var fest=_festival_today(d.clock)
					if str(fest.get("id",""))!="bug_cup" or not fest.get("open",false): return _fail("no_festival_today")
					if not _at_festival(fest): return _fail("festival_out_of_reach")
					# 检录截止（2026-11-10 主管定照原件 12:00）：截止前排过签表的能比完。
					if not _festival_registration_open(s,fest,int(d.clock.snapshot().minute),int(day)): return _fail("festival_registration_closed")
					var year=FestivalYears.year_of(int(day))
					var dojo=s.get("dojo",{}).duplicate(true); var cup: Dictionary=dojo.get("cup",{})
					if int(cup.get("year",-1))!=year:
						var b=Bracket.new(); var field=_cup_field()
						if field.size()!=7: return _fail("cup_config")
						b.configure(field+[Bracket.PLAYER],int(_wind_roll(_save_id,int(day),"cup|%d" % year)*2147483647.0))
						cup=cup.duplicate(true); cup["year"]=year; cup["bracket"]=b.snapshot()
						dojo["cup"]=cup; s["dojo"]=dojo
					var bracket=Bracket.new(); bracket.restore(cup.bracket)
					var foe=bracket.opponent_of(Bracket.PLAYER)
					if foe=="" or not bracket.alive(Bracket.PLAYER) or bracket.done(): return _fail("cup_done")
					for id in bugs:
						if _can_fight(bugs[id]) and _in_bag(d,id): players.append(_player_fighter(d,id))
					var tier=_cup_tier(_cup_field().find(foe),year)
					var team=_duel_team(d,foe,_cup_rule())
					for i in team.size():
						var made=_duel_actor(team[i],tier,"cup|%d|%s|%d" % [year,foe,i])
						if made.is_empty(): return _fail("cup_config")
						rivals.append(_rival_fighter(made,i)); info.levels["rival_%d" % i]=int(team[i][1])
					opts.limit=Dojo.CUP_TEAM; opts.rival_tier=tier
					info.foe=foe; info.year=year; result["cup"]={"round":bracket.round_index(),"foe":Village.name_of(foe)}
					for place in Dojo.CUP_PRIZES: prize_sets.append(item_list.call(Dojo.CUP_PRIZES[place].items))
				"trial":
					# 试炼之窟的斗虫台（用户 2026-11-09 确认）：台上刻的条件双方同样受限，对手是台里的虫（不能捕捉），输掉的虫当天不能再上。
					var trial=str(args.get("trainer_id",""))
					if not Config.TRAINERS.get(trial,{}).has("trial"): return _fail("unknown_trainer")
					var floor=int(Config.TRAINERS[trial].trial); var spec: Dictionary=Dojo.TRIALS.get(floor,{})
					if spec.is_empty(): return _fail("trial_config")
					if int(s.get("mine",{}).get("floor",0))!=floor: return _fail("trial_floor_required")
					var trial_beaten=s.get("trainers_beaten",{}).has(trial)
					var rule: Dictionary=spec.rule.duplicate(true)
					var fallen: Array=s.get("dojo",{}).get("trial_fallen",{}).get("ids",[]) if int(s.get("dojo",{}).get("trial_fallen",{}).get("day",0))==int(day) else []
					for id in bugs:
						if _can_fight(bugs[id]) and _in_bag(d,id) and _duel_fits(bugs[id],rule) and not id in fallen: players.append(_player_fighter(d,id))
					var tier=Config.trainer_tier(trial,0); var team=_trial_team(trial,rule)
					for i in team.size():
						var made=_duel_actor(team[i],tier,"trial|%s|%d" % [trial,i])
						if made.is_empty(): return _fail("trial_config")
						rivals.append(_rival_fighter(made,i)); info.levels["rival_%d" % i]=int(team[i][1])
					opts.limit=int(rule.get("count",3)); opts.rival_tier=tier
					if spec.get("blind",false): opts.blind=true; opts.first=0
					if spec.get("no_grass",false): opts.no_grass=true
					info.trial=trial; info.floor=floor; info.no_withdraw=bool(spec.get("no_grass",false))
					if spec.get("series",false):
						var series=s.get("dojo",{}).get("trial_series",{})
						if series.is_empty() or int(series.day)!=int(day): series={"day":int(day),"game":0,"wins":0,"losses":0}
						var dojo=s.get("dojo",{}).duplicate(true); dojo["trial_series"]=series; s["dojo"]=dojo
						info.series=true
					result["trial"]={"floor":floor,"name":str(spec.name),"rule":Dojo.trial_text(floor),"beaten":trial_beaten}
					if not trial_beaten: prize_sets.append(item_list.call(Config.TRAINERS[trial].get("items",{})))
				_: return _fail("unknown_mode")
			for prize_items in prize_sets:
				if prize_items.is_empty(): continue
				var room=ledger.preview_resources({},JSON.parse_string(JSON.stringify({"items":prize_items})),_bag_limit(s))
				if not room.ok: return _fail("prize_needs_bag_space")
			players=players.filter(func(a): return not a.is_empty())
			if players.is_empty(): return _fail("no_insect_can_fight")
			var m=BattleMatch.new()
			var match_seed=int(_wind_roll(_save_id,int(day),"match|%d" % int(ledger.resource_snapshot().revision))*2147483647.0)
			r=m.configure(players,rivals,match_seed,opts)
			if not r.ok: return r
			if m.turn()==1: m.dispatch(1,m.rival_pick())
			info.seed=match_seed; new_match=m; new_match_info=info
			result.match=m.view()
		"match_dispatch":
			# 派一只上台（打法暗中选，要练过）；对方该派时马上派（档位高的会挑克制的虫）；双方都上台就开打。
			if battle_match==null: return _fail("no_match")
			if s.active_battle!="": return _fail("session_active")
			if battle_match.phase()!="ready":
				var uid=str(args.get("insect_id","")); var tactic={}
				if args.has("tactic"):
					tactic=_trained_tactic(s,uid,str(args.tactic))
					if tactic.is_empty(): return _fail("playstyle_untrained")
				r=battle_match.dispatch(0,uid,tactic)
				if not r.ok: return r
				if battle_match.phase()=="dispatch" and battle_match.turn()==1: battle_match.dispatch(1,battle_match.rival_pick())
			if battle_match.phase()=="ready":
				var pair=battle_match.pair_actors()
				new_battle=Arena.new(); r=new_battle.configure(pair[0],pair[1],_battle_options(true,int(day),str(s.get("capture",{}).get("weather","sun")),str(match_info.get("mode",""))=="trial"),int(match_info.seed)+battle_match.snapshot().pairs.size()*7919+1)
				if not r.ok: return r
				s.active_battle="battle:"+str(ledger.resource_snapshot().revision); result.session_id=s.active_battle
			result.match=battle_match.view()
		"match_concede":
			# 认输：整场算输（收虫只输这一对，在斗盆里用 match_withdraw）。
			if battle_match==null: return _fail("no_match")
			s.active_battle=""
			battle_match.concede(0)
			var settled=_settle_match(s,d,false,int(day))
			reward=settled.reward; result.merge(settled.fields,true); end_match=true
		"insect_train":
			# 锻炼（用户 2026-11-09 确认）：在家里对着这种打法的器材练，每只虫每天一次；加熟练度和少量经验，不加属性。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var uid=str(args.get("insect_id","")); var style=str(args.get("style",""))
			if not Config.PLAYSTYLE_NAMES.has(style): return _fail("unknown_playstyle")
			if not d.insects.snapshot().bugs.has(uid): return _fail("unknown_insect")
			if not _can_fight(d.insects.snapshot().bugs[uid]): return _fail("larva_cannot_battle")
			if not _home_gear(s).has(style): return _fail("training_gear_missing")
			var book=s.get("insect_training",{}).duplicate(true); var row=book.get(uid,{"day":0,"styles":{}})
			if int(row.day)==int(day): return _fail("trained_today")
			row.day=int(day); row.styles[style]=mini(100,int(row.styles.get(style,0))+Config.TRAIN_GAIN)
			book[uid]=row; s["insect_training"]=book
			var grown=d.insects.gain_xp(uid,Config.TRAIN_XP)
			result.training={"insect_id":uid,"style":style,"skill":int(row.styles[style]),"xp":Config.TRAIN_XP}
			if grown.get("ok",false): result.insect_xp={"id":uid,"gained":Config.TRAIN_XP,"level":int(grown.level),"gained_levels":int(grown.gained_levels)}
		"amber_revive":
			# 凑齐同一种远古虫的整套碎块放进古虫复苏箱，5 天后复苏出这种虫（用户 2026-11-09）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var plot=str(args.plot_id); var species=str(args.get("species","")); var machines=s.get("machines",{}).duplicate(true)
			if str(machines[plot].device)!="incubator": return _fail("not_an_incubator")
			if not machines[plot].job.is_empty(): return _fail("machine_busy")
			var set=InsectLife.amber_set(species); var pieces: Dictionary=s.get("amber_pieces",{}).duplicate()
			if set.is_empty() or not set.all(func(k): return int(pieces.get(k,0))>=1): return _fail("amber_set_incomplete")
			for key in set:
				pieces[key]=int(pieces[key])-1
				if int(pieces[key])<=0: pieces.erase(key)
			if pieces.is_empty(): s.erase("amber_pieces")
			else: s["amber_pieces"]=pieces
			machines[plot].job={"input":"amber","output":"revived_insect","quantity":1,"loaded_day":int(day),"ready_day":int(day)+int(Config.machines().incubator.days),"species":species}
			s["machines"]=machines
			result.reviving={"plot_id":plot,"species":species,"name":str(InsectLife.metadata(species).get("name","")),"ready_day":int(machines[plot].job.ready_day)}
		"amber_sell","amber_specimen":
			# 重复的碎块可以卖（每种留一块）；凑齐的一套也可以不复苏，做成标本摆在家里（用户 2026-11-09，标本先给一个虫子标本框，暂定）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var pieces: Dictionary=s.get("amber_pieces",{}).duplicate()
			if action=="amber_sell":
				var key=str(args.get("piece","")); var quantity=args.get("quantity",1)
				if not Ledger._integer(quantity,1,999) or InsectLife.amber_piece(key).is_empty() or int(pieces.get(key,0))-int(quantity)<1: return _fail("amber_keep_one")
				pieces[key]=int(pieces[key])-int(quantity)
				reward={"money":int(quantity)*int(Config.AMBER_PIECE_PRICE)}
				result.amber_sold={"piece":key,"quantity":int(quantity),"money":int(reward.money)}
			else:
				var species=str(args.get("species","")); var set=InsectLife.amber_set(species)
				if set.is_empty() or not set.all(func(k): return int(pieces.get(k,0))>=1): return _fail("amber_set_incomplete")
				for key in set:
					pieces[key]=int(pieces[key])-1
					if int(pieces[key])<=0: pieces.erase(key)
				var shelf: Dictionary=s.get("specimens",{}).duplicate(); shelf[species]=int(shelf.get(species,0))+1; s["specimens"]=shelf
				reward={"items":[{"id":Config.SPECIMEN_FRAME,"quantity":1,"quality":0}]}  # 凑齐碎块的标本框（表 SPECIMEN_FRAME）
				result.specimen={"species":species,"name":str(InsectLife.metadata(species).get("name",""))}
			if pieces.is_empty(): s.erase("amber_pieces")
			else: s["amber_pieces"]=pieces
		"insect_learn":
			# 升级学招（用户 2026-11-09）：两个选项里学一个（或这次不学）；招式格满了由玩家选忘掉哪一招。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if s.active_battle!="": return _fail("session_active")
			var learner=str(args.get("insect_id","")); var skill=args.get("skill"); var forget=args.get("forget")
			if not skill is String or not forget is String or not d.insects.snapshot().bugs.has(learner): return _fail("invalid_skill_choice")
			r=d.insects.learn_skill(learner,skill,forget,InsectLife.learn_options(d.insects.snapshot().bugs[learner]))
			if r.ok and d.insects.state.bugs[learner].has("fusion_plan") and not InsectLife.valid_skill_list(d.insects.state.bugs[learner]): return _fail("invalid_skill_choice")
			if r.ok: result.learned={"insect_id":learner,"skill":skill,"forgot":forget if skill!="" and forget!="" and not forget in r.skills else "","skills":r.skills}
		"insect_regen":
			# 再生液（用户 2026-11-01，配方暂定）：带伤的虫接下来 3 晚每晚长回两处（平时一处）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if s.active_battle!="": return _fail("session_active")
			r=d.insects.regen(str(args.get("insect_id","")))
			cost={"items":[{"id":"regen_fluid","quantity":1,"quality":0}]}
			result.healed=str(args.get("insect_id",""))
		"insect_fuse","insect_unfuse":
			if not _is_clear_farm(): return _fail("content_unavailable")
			if not _unlocked(d,"fusion"): return _fail("feature_locked")
			if s.active_battle!="" or s.active_fish!="" or not match_info.is_empty(): return _fail("session_active")
			if action=="insect_unfuse":
				r = _unfuse(s,d,str(args.get("insect_id","")),day,result)
			else:
				var prepared := _fusion_pair(s,args.get("insect_a"),args.get("insect_b"),args.get("seed",randi() & 0x7fffffff))
				if not prepared.ok: return prepared
				var chosen = args.get("skills")
				if not InsectLife.valid_fusion_choices(chosen,prepared): return _fail("invalid_fusion_skills")
				var side = args.get("passive")
				if not prepared.passives.has(side): return _fail("invalid_passive")
				var a: String = args.insect_a
				var b: String = args.insect_b
				var saved := []
				for uid in [a,b]:
					r = _fusion_take_from_cage(s,d,uid,day)
					if not r.ok: return r
					var row := {"bug":d.insects.state.bugs[uid].duplicate(true),"origin":s.insect_ecology.origins[uid],"bag":uid in d.insects.state.get("bag",{}).get("ids",[]),"box":_box_of(s,uid)}
					if s.get("insect_names",{}).has(uid): row.name = s.insect_names[uid]
					saved.append(row)
				var fused_id="fused:"+("%s|%d" % [_save_id,int(seq)]).sha256_text()
				var fallback: String = prepared.passives[side] if side=="default" else ""
				r = d.insects.fuse(a,b,chosen,b if side=="b" else a,fused_id,{},prepared.plan,prepared.elements,fallback,prepared.score)
				if not r.ok: return r
				var child: Dictionary = d.insects.state.bugs[fused_id]
				var initial=child.duplicate(true); initial.erase("last_feed"); initial.erase("reared")
				s.insect_ecology.origins.erase(a); s.insect_ecology.origins.erase(b)
				s.insect_ecology.origins[fused_id]={"kind":"fused","day":int(day),"parents":[a,b],"initial":initial,"metamorphosed_day":0,"return_parents":saved}
				_box_prune(s,d.insects.state.bugs)
				for row in saved:
					if row.box!="" and _box_room(s,row.box)>0:
						s.insect_boxes[row.box].ids.append(fused_id)
						break
				acquired_insects.append({"species":child.species,"quality":0,"quantity":1})
				var book := _fusion_book(s)
				var combo := _fusion_key(child.parts)
				var fresh := not book.has(combo)
				var record: Dictionary = book.get(combo,{"day":day,"best":-1})
				record.best = maxi(int(record.best),int(prepared.score.total))
				book[combo] = record
				s.fusion_book = book
				result.insect_id=fused_id
				result.fused={"species":child.species,"parts":child.parts.duplicate(),"from":[a,b],"new_combo":fresh,"from_names":[saved[0].get("name",""),saved[1].get("name","")]}
		"altar_offer":
			# 档案 §19 祭坛: open with the temple gate (the mine opens with it too, provisional); the insect leaves the box.
			if not _is_clear_farm(): return _fail("content_unavailable")
			if not d.progression_view.get("regions",{}).has("ruin_01"): return _fail("altar_locked")
			var altar=_altar(str(args.altar_id))
			if altar.is_empty(): return _fail("unknown_altar")
			var id=str(args.insect_id); var bugs=d.insects.snapshot().bugs
			if not bugs.has(id): return _fail("unknown_insect")
			var name=str(InsectLife.metadata(bugs[id].species).get("name",""))
			var altars=s.get("altars",{}).duplicate(true); var offered=altars.get(altar[0],[]).duplicate()
			if not name in altar[2] or name in offered: return _fail("not_wanted_at_altar")
			r=d.insects.remove_bug(id)
			if r.ok:
				s.insect_ecology.origins.erase(id)
				offered.append(name); altars[altar[0]]=offered; s["altars"]=altars
				var complete=offered.size()==altar[2].size()
				result["altar"]={"id":altar[0],"species":name,"complete":complete}
				if complete and altar[0]=="rare":
					var species=InsectLife.Catalog.species_id("金蝉")
					var bug=InsectLife.generated("gift|altar_rare",species,"gift|altar_rare")
					if bug.is_empty(): return _fail("gift_config")
					bug.level=Config.ALTAR_GOLDEN_CICADA_LEVEL
					r=d.insects.register(bug)
					if r.ok:
						s.insect_ecology.origins[bug.id]={"kind":"gift","gift":"altar_rare","species":species,"level":Config.ALTAR_GOLDEN_CICADA_LEVEL,"day":int(day),"event":"gift|altar_rare","metamorphosed_day":0}
						acquired_insects.append({"species":species,"quality":0,"quantity":1})
						result.insect_id=bug.id; result["gift"]={"id":"altar_rare","npc":"珍虫之坛","species":species,"quality":0,"text":""}
		"pet_fetch":
			# 档案 §5 叼东西回家: from affection 300 the pet sometimes brings back wild fruit or a branch.
			if not _is_clear_farm(): return _fail("content_unavailable")
			var found=_pet_fetch_today(d,s,int(day))
			if found.is_empty(): return _fail("no_pet_fetch")
			s["pet_fetch"]={"day":int(day)}
			reward={"items":[{"id":str(found.item),"quantity":1,"quality":0}]}; result["items"]=reward.items.duplicate(true)
		"breed_start":
			# 档案 §14 繁殖: two adults of one species, affection 30+, three days in the box.
			if not _is_clear_farm(): return _fail("content_unavailable")
			var a=args.get("insect_a",""); var b=args.get("insect_b","")
			if not a is String or not b is String: return _fail("invalid_pair")
			if not s.machines[str(args.plot_id)].job.is_empty(): return _fail("machine_busy")
			for pick in [a,b]:
				if d.insects.snapshot().bugs.has(pick) and InsectLife.supernatural(str(d.insects.snapshot().bugs[pick].species)): return _fail("spirit_insect_locked")
			r=d.insects.start_pair(str(args.plot_id),a,b,"breed")
			if r.ok: result.breeding={"plot_id":str(args.plot_id),"insects":[a,b]}
		"breed_collect":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var plot=str(args.plot_id); var pair=d.insects.snapshot().pairs.get(plot,{})
			if pair.is_empty(): return _fail("breeding_box_empty")
			# 档案 §22 quick brood: two days instead of three; breeder (provisional) adds 2 to each attribute.
			r=d.insects.resolve_pair(plot,2 if _has_talent(d,"quick_brood") else 3,2 if _has_talent(d,"breeder") else 0)
			if r.ok:
				var child=d.insects.snapshot().bugs[r.id]
				child.flight_tier=InsectLife.FusionEngine.native_flight(child.species)
				d.insects.state.bugs[r.id].flight_tier=child.flight_tier
				r=d.insects.clear_pair(plot)
				if r.ok:
					var initial=child.duplicate(true); initial.erase("last_feed"); initial.erase("reared")
					s.insect_ecology.origins[child.id]={"kind":"bred","day":int(day),"parents":[pair.a,pair.b],"initial":initial,"metamorphosed_day":0}
					acquired_insects.append({"species":child.species,"quality":0,"quantity":1})
					result.insect_id=child.id; result.born={"species":child.species,"quality":0}
					observation_kind="insect_breed"
		"tree_shake":
			# 档案 §14 摇树: bare hands, 2 stamina, each tree once a day.
			if not _is_clear_farm(): return _fail("content_unavailable")
			var key=str(args.tree_key)
			if not key in _lightning_trees(s,s.get("lightning",{"burnt":{},"removed":{}})): return _fail("unknown_tree")
			var shakes=s.get("tree_shakes",{}); var used=shakes.get("used",[]).duplicate() if int(shakes.get("day",0))==int(day) else []
			if key in used: return _fail("tree_shaken")
			used.append(key); s["tree_shakes"]={"day":int(day),"used":used}
			cost={"stamina":WorldObjects.search_stamina("tree_shake")}; result.tree_key=key; result.items=[]; observation_kind="shake_tree"
		"honey_apply":
			# 档案 §14 诱虫蜜: smear it on a tree; from the next day 75% an insect waits there.
			if not _is_clear_farm(): return _fail("content_unavailable")
			var key=str(args.tree_key); var honeyed=s.get("honey_trees",{}).duplicate(true)
			if honeyed.has(key): return _fail("tree_honeyed")
			if not key in _lightning_trees(s,s.get("lightning",{"burnt":{},"removed":{}})): return _fail("unknown_tree")
			# 用户 2026-11-09：诱虫蜜改成发酵水果诱饵（熟香蕉饵：香蕉、黑糖加梅酒），夜里去看。
			var lure=_lure_bait()
			if lure=="" or _quantity(lure)<1: return _fail("item_required")
			cost={"items":[{"id":lure,"quantity":1,"quality_policy":"lowest_first"}]}
			honeyed[key]=int(day); s["honey_trees"]=honeyed; result.tree_key=key
		"honey_collect":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var key=str(args.tree_key); var honeyed=s.get("honey_trees",{}).duplicate(true)
			if not honeyed.has(key): return _fail("tree_not_honeyed")
			if int(honeyed[key])>=int(day) and int(d.clock.snapshot().minute)<InsectLife.NIGHT_MINUTE: return _fail("honey_not_ready")
			honeyed.erase(key)
			if honeyed.is_empty(): s.erase("honey_trees")
			else: s["honey_trees"]=honeyed
			result.tree_key=key; result.items=[]
		"puddle_scoop":
			# 档案 §14 积水捞虫: use the net on a puddle, once per puddle a day, 55% an insect.
			if not _is_clear_farm(): return _fail("content_unavailable")
			var puddle=str(args.puddle_id)
			if _quantity("net")<1: return _fail("net_required")
			if not puddle in _puddles_today(s,d.clock,int(day)): return _fail("no_puddle")
			var scoops=s.get("puddle_scoops",{}); var used=scoops.get("used",[]).duplicate() if int(scoops.get("day",0))==int(day) else []
			if puddle in used: return _fail("puddle_scooped")
			used.append(puddle); s["puddle_scoops"]={"day":int(day),"used":used}
			cost={"stamina":0 if _has_talent(d,"light_hand") else WorldObjects.search_stamina("puddle")}; result.puddle_id=puddle; result.items=[]
		"leaves_search":
			# 档案 §14 落叶堆: piles beside wild trees each day; 3 per map, 50% an insect, otherwise 40% an item (provisional).
			if not _is_clear_farm(): return _fail("content_unavailable")
			var pile=str(args.pile_id)
			if not pile in _leaf_piles_today(int(day)): return _fail("no_leaves")
			var searched=s.get("leaves_searched",{}); var used=searched.get("used",[]).duplicate() if int(searched.get("day",0))==int(day) else []
			if pile in used: return _fail("leaves_searched")
			used.append(pile); s["leaves_searched"]={"day":int(day),"used":used}
			cost={"stamina":WorldObjects.search_stamina("leaf_pile")}; result.pile_id=pile; result.items=[]; observation_kind="turn_stone"
			var leaf_items=WorldObjects.drop_ids("leaf_pile").map(func(x): return str(x[0]))
			if _found_species("leaves",pile.get_slice("|",0),int(day),pile,d)=="" and not leaf_items.is_empty() and _wind_roll(_save_id,int(day),"leaves_item|"+pile)<WorldObjects.search_chance("leaf_pile"):
				var loot=leaf_items[mini(leaf_items.size()-1,int(_wind_roll(_save_id,int(day),"leaves_kind|"+pile)*leaf_items.size()))]
				reward={"items":[{"id":loot,"quantity":1,"quality":0}]}; result.items=reward.items.duplicate(true)
		"shallow_search","log_roll","hollow_peek":
			# 第 8 步找法补齐（用户 2026-11-09）：浅滩走到水边摸（2 点体力，直接出结果）；朽木滚开、树洞往里看（各 1 点体力，近景里露出虫再点）。
			# 每处每天一次；没找到虫时有时摸到田螺、蘑菇、蜂蜜（暂定）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var field={"shallow_search":"shallow_searches","log_roll":"log_rolls","hollow_peek":"hollow_peeks"}[action]
			var spot=str(args.get({"shallow_search":"spot_id","log_roll":"log_id","hollow_peek":"tree_key"}[action],""))
			var today=_shallows_today(int(day)) if action=="shallow_search" else _logs_today(int(day)) if action=="log_roll" else _hollow_trees()
			if not spot in today: return _fail("no_search_spot")
			if action=="hollow_peek" and not spot in _lightning_trees(s,s.get("lightning",{"burnt":{},"removed":{}})): return _fail("no_search_spot")
			var searched=s.get(field,{}); var used=searched.get("used",[]).duplicate() if int(searched.get("day",0))==int(day) else []
			if spot in used: return _fail("spot_searched")
			used.append(spot); s[field]={"day":int(day),"used":used}
			var spot_row=SEARCH_ROWS[action]
			cost={"stamina":WorldObjects.search_stamina(spot_row)}; result.spot_id=spot; result.items=[]; observation_kind="turn_stone"
			var method=_search_method(action,d)
			if _found_species(method,spot.get_slice("|",0),int(day),spot,d)=="":
				var loots=WorldObjects.drop_ids(spot_row)
				if not loots.is_empty() and _wind_roll(_save_id,int(day),action+"_item|"+spot)<WorldObjects.search_chance(spot_row):
					reward={"items":[{"id":str(loots[0][0]),"quantity":int(loots[0][1]),"quality":0}]}; result.items=reward.items.duplicate(true)
		"lamp_place","lamp_take","lamp_catch":
			# 档案 §14 诱虫灯: set in the wild; after 19:00 two light-loving insects wait beside each lamp.
			if not _is_clear_farm(): return _fail("content_unavailable")
			var lamps=s.get("lamps",{}).duplicate(true)
			match action:
				"lamp_place":
					if _quantity("lure_lamp")<1: return _fail("item_required")
					if lamps.size()>=LAMP_LIMIT: return _fail("too_many_lamps")
					var id="lamp_%d" % int(seq)
					lamps[id]={"area":_area,"x":int(player_position.x),"y":int(player_position.y),"day":int(day),"caught":{}}
					cost={"items":[{"id":"lure_lamp","quantity":1,"quality_policy":"lowest_first"}]}; result.lamp_id=id
				"lamp_take":
					lamps.erase(str(args.lamp_id)); reward={"items":[{"id":"lure_lamp","quantity":1,"quality":0}]}; result.items=reward.items.duplicate(true)
				"lamp_catch":
					var id=str(args.lamp_id); var slot=args.get("slot")
					if not Ledger._integer(slot,0,1): return _fail("no_lamp_insect")
					if int(d.clock.snapshot().minute)<1140: return _fail("lamp_not_night")
					var caught=lamps[id].get("caught",{}); var today=caught.get(str(int(day)),[]).map(func(v): return int(v))
					if int(slot) in today: return _fail("lamp_insect_gone")
					if _quantity("net")<1: return _fail("capture_net_required")
					today.append(int(slot)); lamps[id]["caught"]={str(int(day)):today}
					cost={"stamina":0 if _has_talent(d,"light_hand") else 1}; result.lamp_id=id; result.items=[]
			s["lamps"]=lamps
		"insect_trade":
			# 和村民换虫（用户 2026-11-09）：这周他想换的那种，交出一只（不能是融合虫、不能在饲养箱里），换来他的一只同级的。每人每周一次。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var npc=str(args.npc_id); var uid=str(args.insect_id)
			if not Config.VILLAGER_DUELS.has(npc): return _fail("unknown_npc")
			var near=_npc_reachable(d,npc)
			if not near.ok: return near
			var week=int((day-1)/7); var offer=InsectLife.trade_offer(_save_id,npc,week,true)
			if offer.is_empty(): return _fail("no_trade_offer")
			var trades=s.get("insect_trades",{}); var done: Array=trades.get("npcs",[]).duplicate() if int(trades.get("week",-1))==week else []
			if npc in done: return _fail("trade_done")
			var bugs=d.insects.snapshot().bugs
			if not bugs.has(uid): return _fail("unknown_insect")
			if str(bugs[uid].species)!=str(offer.want) or bugs[uid].has("parts"): return _fail("not_wanted_in_trade")
			var level=int(bugs[uid].level)
			r=d.insects.remove_bug(uid)
			if r.ok:
				s.insect_ecology.origins.erase(uid)
				var event="trade|%s|%d" % [npc,week]
				var bug=InsectLife.generated("trade|"+npc,str(offer.give),event)
				if bug.is_empty(): return _fail("trade_config")
				bug.level=level
				r=d.insects.register(bug)
				if r.ok:
					s.insect_ecology.origins[bug.id]={"kind":"traded","npc":npc,"week":week,"species":str(offer.give),"level":level,"day":int(day),"event":event,"metamorphosed_day":0}
					done.append(npc); s["insect_trades"]={"week":week,"npcs":done}
					acquired_insects.append({"species":str(offer.give),"quality":0,"quantity":1})
					result.insect_id=bug.id; result.traded={"npc":npc,"gave":uid,"species":str(offer.give),"name":str(offer.give_name),"quality":0}
		"trap_place","trap_collect":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var traps=s.get("traps",{}).duplicate(true)
			if action=="trap_place":
				var cup=_trap_cup(); var bait=_trap_bait()
				if cup=="" or _quantity(cup)<1 or bait=="": return _fail("trap_needs_cup_and_bait")
				if traps.size()>=TRAP_LIMIT: return _fail("too_many_traps")
				if World.spec(_area).get("interior",false) or not World.walkable(_area,player_position,_cleared(s)): return _fail("trap_place_wild")
				var id="trap_%d" % int(seq)
				traps[id]={"area":_area,"x":int(player_position.x),"y":int(player_position.y),"day":int(day)}
				cost={"items":[{"id":cup,"quantity":1,"quality_policy":"lowest_first"},{"id":bait,"quantity":1,"quality_policy":"lowest_first"}]}; result.trap_id=id
			else:
				var id=str(args.trap_id)
				if int(traps[id].day)>=int(day): return _fail("trap_not_ready")
				result.trap_id=id; result.spot_id="%s|%s" % [str(traps[id].area),id]; traps.erase(id)
				reward={"items":[{"id":_trap_cup(),"quantity":1,"quality":0}]}; result.items=reward.items.duplicate(true)
			if traps.is_empty(): s.erase("traps")
			else: s["traps"]=traps
		"mine_enter","mine_hit","mine_descend","mine_leave":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var mine=s.get("mine",{"deepest":0,"floor":0,"visit":0,"broken":{},"ladder":false}).duplicate(true)
			match action:
				"mine_enter":
					# 修好山门就开（2026-11-12 主管定，照档案 §2“修好山门开祭坛与试炼之窟”；原来照 §12 要先供齐草虫之坛，那几种虫夏秋才有，第一年春天主线停住）。
					if not _trial_cave_open(s): return _fail("mine_locked")
					var floor=args.get("floor")
					if not Ledger._integer(floor,1,Config.MINE_FLOORS) or not (int(floor)==1 or (int(floor)%Config.MINE_REST_EVERY==0 and int(floor)<=int(mine.deepest))): return _fail("mine_floor_locked")
					mine.floor=int(floor); mine.visit=int(mine.visit)+1; mine.broken={}; mine.ladder=false
					mine.deepest=maxi(int(mine.deepest),int(floor))
				"mine_hit":
					if int(mine.floor)<1: return _fail("not_in_mine")
					var node=args.get("node")
					if not Ledger._integer(node,0,Config.MINE_NODES_PER_FLOOR-1): return _fail("unknown_mine_node")
					var key=str(int(node)); var layout=_mine_layout(int(mine.floor),int(mine.visit)); var kind=str(layout.nodes[int(node)])
					var rule=Config.MINE_NODE_RULES[kind]
					if int(mine.broken.get(key,0))>=int(rule.durability): return _fail("mine_node_broken")
					if _tool_level(d,"pickaxe")<int(rule.level): return _fail("pickaxe_too_weak")
					var buff=_active_buff(d,now)
					# 用户 2026-11-16 定五级：按表里每级要敲几下；“镐子力气”料理每点少敲一下（至少一下）。
					var power=WorldObjects.power_of(rule.hits,_tool_level(d,"pickaxe"),int(buff.value) if buff.get("effect","")=="pickaxe_power" else 0)
					cost={"stamina":maxi(0,int(ClearMap.TOOL_STAMINA.pickaxe)-(1 if _has_talent(d,"iron_arm") else 0))}
					var hits=mini(int(mine.broken.get(key,0))+power,int(rule.durability)); mine.broken[key]=hits
					result.mine={"floor":int(mine.floor),"node":int(node),"kind":kind,"hits":hits,"durability":int(rule.durability),"broken":hits>=int(rule.durability),"strikes":WorldObjects.hit_progress(rule.hits,hits,_tool_level(d,"pickaxe"))}
					if hits>=int(rule.durability):
						var drops=_mine_drops(int(mine.floor),int(mine.visit),int(node),kind,d)
						if not drops.is_empty(): reward={"items":drops}
						# 含虫碎块（用户 2026-11-09）：琥珀石里有时挖出远古虫的一块，越深越常见。
						if kind=="amber_stone":
							var salt="amber_piece|%d|%d|%d|" % [int(mine.floor),int(mine.visit),int(node)]; var key_day=int(mine.floor)*10000+int(mine.visit)
							var piece=InsectLife.dig_piece(int(mine.floor),[_wind_roll(_save_id,key_day,salt+"chance"),_wind_roll(_save_id,key_day,salt+"species"),_wind_roll(_save_id,key_day,salt+"part")])
							if piece!="":
								var found_pieces: Dictionary=s.get("amber_pieces",{}).duplicate(); found_pieces[piece]=int(found_pieces.get(piece,0))+1; s["amber_pieces"]=found_pieces
								result.amber_piece=InsectLife.amber_piece(piece)
						result.items=drops.duplicate(true)
						if int(node)==int(layout.ladder): mine.ladder=true; result.mine.ladder=true
						observation_kind="mine_mineral" if kind!="stone" else "mine_rock"
				"mine_descend":
					if int(mine.floor)<1: return _fail("not_in_mine")
					if not mine.ladder: return _fail("ladder_not_found")
					if int(mine.floor)>=Config.MINE_FLOORS: return _fail("mine_bottom")
					if int(mine.floor)%10==0 and not s.get("trainers_beaten",{}).has("trial_%d" % int(mine.floor)): return _fail("trial_not_passed")
					mine.floor=int(mine.floor)+1; mine.visit=int(mine.visit)+1; mine.broken={}; mine.ladder=false
					if int(mine.floor)>int(mine.deepest): mine.deepest=int(mine.floor); observation_kind="new_floor"
				"mine_leave":
					if int(mine.floor)<1: return _fail("not_in_mine")
					mine.floor=0; mine.broken={}; mine.ladder=false
			s["mine"]=mine; result.mine_floor=int(mine.floor); result.mine_deepest=int(mine.deepest)
		"old_mine_enter","old_mine_hit","old_mine_descend","old_mine_leave":
			# 九曲旧矿（runtime/old_mine.gd）：和试炼之窟一样一层层往下找梯子、每 5 层休息点，没有考验者；存档 old_mine 同 mine 的格式。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var pit=s.get("old_mine",{"deepest":0,"floor":0,"visit":0,"broken":{},"ladder":false}).duplicate(true)
			match action:
				"old_mine_enter":
					var depth=args.get("floor")
					if not Ledger._integer(depth,1,OldMine.FLOORS) or not (int(depth)==1 or (int(depth)%OldMine.REST_EVERY==0 and int(depth)<=int(pit.deepest))): return _fail("mine_floor_locked")
					pit.floor=int(depth); pit.visit=int(pit.visit)+1; pit.broken={}; pit.ladder=false
					pit.deepest=maxi(int(pit.deepest),int(depth))
				"old_mine_hit":
					if int(pit.floor)<1: return _fail("not_in_mine")
					var node=args.get("node")
					if not Ledger._integer(node,0,OldMine.NODES_PER_FLOOR-1): return _fail("unknown_mine_node")
					var key=str(int(node)); var layout=_old_mine_layout(int(pit.floor),int(pit.visit)); var kind=str(layout.nodes[int(node)])
					var rule=OldMine.rule(kind)
					if int(pit.broken.get(key,0))>=int(rule.durability): return _fail("mine_node_broken")
					if _tool_level(d,"pickaxe")<int(rule.level): return _fail("pickaxe_too_weak")
					var buff=_active_buff(d,now)
					# 用户 2026-11-16 定五级：按表里每级要敲几下；“镐子力气”料理每点少敲一下（至少一下）。
					var power=WorldObjects.power_of(rule.hits,_tool_level(d,"pickaxe"),int(buff.value) if buff.get("effect","")=="pickaxe_power" else 0)
					cost={"stamina":maxi(0,int(ClearMap.TOOL_STAMINA.pickaxe)-(1 if _has_talent(d,"iron_arm") else 0))}
					var hits=mini(int(pit.broken.get(key,0))+power,int(rule.durability)); pit.broken[key]=hits
					result.mine={"floor":int(pit.floor),"node":int(node),"kind":kind,"hits":hits,"durability":int(rule.durability),"broken":hits>=int(rule.durability),"strikes":WorldObjects.hit_progress(rule.hits,hits,_tool_level(d,"pickaxe"))}
					if hits>=int(rule.durability):
						var drops=_old_mine_drops(int(pit.floor),int(pit.visit),int(node),kind,d)
						if not drops.is_empty(): reward={"items":drops}
						result.items=drops.duplicate(true)
						if int(node)==int(layout.ladder): pit.ladder=true; result.mine.ladder=true
						observation_kind="mine_mineral" if kind!="stone" else "mine_rock"
				"old_mine_descend":
					if int(pit.floor)<1: return _fail("not_in_mine")
					if not pit.ladder: return _fail("ladder_not_found")
					if int(pit.floor)>=OldMine.FLOORS: return _fail("mine_bottom")
					pit.floor=int(pit.floor)+1; pit.visit=int(pit.visit)+1; pit.broken={}; pit.ladder=false
					if int(pit.floor)>int(pit.deepest): pit.deepest=int(pit.floor); observation_kind="new_floor"
				"old_mine_leave":
					if int(pit.floor)<1: return _fail("not_in_mine")
					pit.floor=0; pit.broken={}; pit.ladder=false
			s["old_mine"]=pit; result.mine_floor=int(pit.floor); result.mine_deepest=int(pit.deepest); result.cave="old"
		"npc_gift":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var gift=str(args.gift_id); var given=s.get("npc_gifts",{}).duplicate(true)
			if given.has(gift): return _fail("gift_received")
			var row=Config.NPC_GIFTS[gift]; var species=InsectLife.Catalog.species_id(str(row.species))
			var bug=InsectLife.generated("gift|"+gift,species,"gift|"+gift)
			if bug.is_empty(): return _fail("gift_config")
			bug.level=mini(int(row.level),Insects.MAX_LEVEL)
			r=d.insects.register(bug)
			if r.ok:
				given[gift]=int(day); s["npc_gifts"]=given
				s.insect_ecology.origins[bug.id]={"kind":"gift","gift":gift,"species":species,"level":int(row.level),"day":int(day),"event":"gift|"+gift,"metamorphosed_day":0}
				acquired_insects.append({"species":species,"quality":0,"quantity":1})
				result.insect_id=bug.id; result.gift={"id":gift,"npc":str(row.npc),"species":species,"quality":0,"text":str(row.text),"items":[]}
				# 见面礼顺带的东西（榊怜司送捕虫网，2026-11-12 开局与玩法解锁）：已经有的不重复给。
				var extra=[]
				for pair in row.get("items",[]):
					if _quantity(str(pair[0]))<1: extra.append({"id":str(pair[0]),"quantity":int(pair[1]),"quality":0})
				if not extra.is_empty(): reward={"items":extra}; result.gift.items=extra.duplicate(true)
				# 捉虫套件只在“没网、靠见面礼拿到网”时发（真实开局的解锁路径）；手上本来有网的（老开局、测试补回网的）照旧老虫箱。
				if row.get("insect_kit",false) and extra.any(func(it): return str(it.id)=="net") and _grant_insect_kit(s,int(day)): result.gift["insect_kit"]=true
				# 随身虫包当面一并送（用户 2026-11-13）；已经有虫包的不重复给。后面“第一次得到虫子自动送”看到有包就不再送。
				var bag_kind=str(row.get("insect_bag",""))
				if Config.INSECT_BAGS.has(bag_kind) and not d.insects.snapshot().has("bag") and d.insects.bag_resize(int(Config.INSECT_BAGS[bag_kind].slots)).ok:
					result.gift["insect_bag"]=int(Config.INSECT_BAGS[bag_kind].slots)
				observation_kind="insect_caught"; observation_outcome={"id":species,"size":int(bug.get("length",0))}
		"bush_search":
			# Part a grass clump in close-up (user design): 1 stamina, each clump once a day, 50% an insect (provisional).
			if not _is_clear_farm(): return _fail("content_unavailable")
			var bush=str(args.bush_id)
			if not bush in _bushes_today(_save_id,int(day)): return _fail("no_bush_today")
			var searched=s.get("bush_searches",{}); var used=searched.get("used",[]).duplicate() if int(searched.get("day",0))==int(day) else []
			if bush in used: return _fail("bush_searched")
			used.append(bush); s["bush_searches"]={"day":int(day),"used":used}
			cost={"stamina":WorldObjects.search_stamina("bush_clump")}; result.bush_id=bush; result.items=[]; observation_kind="turn_stone"
		"investigate_catch":
			# A revealed insect must be clicked within the window measured by the investigation timer.
			if not _is_clear_farm(): return _fail("content_unavailable")
			if _investigation.is_empty() or int(_investigation.day)!=int(day): return _fail("nothing_revealed")
			if float(_investigation.elapsed)>INVESTIGATION_WINDOW:
				_investigation={}
				return _fail("insect_escaped")
			result.items=[]
		"stone_flip":
			# 档案 §14 翻石块: bare hands, 1 stamina; half hide an insect, which needs the net within 5 s
			# (one-star +20% is a sure catch, so having the net counts); otherwise sometimes a stone.
			if not _is_clear_farm(): return _fail("content_unavailable")
			var stone=str(args.stone_id)
			if not stone in _stones_today(_save_id,int(day)): return _fail("no_stone_today")
			var flips=s.get("stone_flips",{}); var used=flips.get("used",[]).duplicate() if int(flips.get("day",0))==int(day) else []
			if stone in used: return _fail("stone_flipped")
			used.append(stone); s["stone_flips"]={"day":int(day),"used":used}
			cost={"stamina":WorldObjects.search_stamina("flip_slab")}; result.stone_id=stone; result.items=[]; observation_kind="turn_stone"
			if _found_species("stone",ClearMap.stone_area(stone),int(day),stone,d)=="":
				var slab_loot=WorldObjects.drop_ids("flip_slab")
				if not slab_loot.is_empty() and _wind_roll(_save_id,int(day),"stone_item|"+stone)<WorldObjects.search_chance("flip_slab"):
					reward={"items":[{"id":str(slab_loot[0][0]),"quantity":int(slab_loot[0][1]),"quality":0}]}; result.items=reward.items.duplicate(true)
		"repair_greenhouse":
			# 档案 §12 森田木工房: 8000G + wood 100, stone 100, iron ore 10; needs the greenhouse key.
			if not _is_clear_farm(): return _fail("content_unavailable")
			if s.has("greenhouse"): return _fail("greenhouse_repaired")
			if not "greenhouse_key" in _naturalist_unlocks(s): return _fail("greenhouse_key_required")
			cost=GREENHOUSE_COST.duplicate(true); s["greenhouse"]={"repaired_day":int(day)}; result["greenhouse"]=true; r={"ok":true}
		"repair_barn":
			if not _is_clear_farm(): return _fail("content_unavailable")
			if not _barn_old(s): return _fail("barn_repaired")
			var site_err=_barn_site_blocker(s,int(day))
			if not site_err.is_empty(): return _fail(site_err)
			cost=BARN_REPAIR_COST.duplicate(true); s["barn_repair"]={"repaired_day":int(day)}
			var barn_debris=s.get("debris",{}).duplicate(true)
			for y in range(ClearMap.BARN_RECT.position.y, ClearMap.BARN_RECT.end.y):
				for x in range(ClearMap.BARN_RECT.position.x, ClearMap.BARN_RECT.end.x):
					var dkey=WildDebris.key_of(World.FARM,Vector2i(x,y))
					if barn_debris.get("spots") is Dictionary: barn_debris.spots.erase(dkey)
					if barn_debris.get("stubble") is Dictionary: barn_debris.stubble.erase(dkey)
			s["debris"]=barn_debris; _debris_cache.clear()
			s["debris"]=_debris_now(s,int(day)); _debris_cache.clear()
			result["barn_repaired"]=true; r={"ok":true}
		"expand_barn":
			if not _is_clear_farm(): return _fail("content_unavailable")
			if _barn_old(s): return _fail("barn_not_repaired")
			r=d.livestock.plan({"action":"expand"},day,_livestock_minute(d),_livestock_weather(d),_ranch_mods(d))
			if r.ok:
				cost=r.cost; result["barn_capacity"]=12
				r=d.livestock.load_snapshot(r.candidate)
		"upgrade_house":
			# 房子 2、3 级（档案的 house_lv2、house_lv3，原件没写来源；2026-11-09 开发定：完成森田哲夫 3 心、7 心心愿后森田木工房才接）。
			if _is_clear_farm():
				var house_level=int(d.production.snapshot().get("house",0))
				if house_level==1 and not _wish_unlocked(d,"house_lv2"): return _fail("house_lv2_locked")
				if house_level==2 and not _wish_unlocked(d,"house_lv3"): return _fail("house_lv3_locked")
			r=d.production.plan(op,{"action":"upgrade_house"},now)
			if r.ok:
				cost=r.cost; result.house=int(r.candidate.house)
				r=d.production.load_snapshot(r.candidate)
				# 家按房子等级变大（home_layout.gd，2026-11-09 用户确认格局）：升 2 级前屋往下挪 10 格，家具跟着挪；
				# 压到新的墙、灶台、楼梯口的就近挪开，整屋都放不下的还回背包。
				if r.ok and _is_clear_farm():
					World.set_home_level(int(result.house))
					var decor=s.get("decor",{}).duplicate(true)
					# 升 3 级送一套二楼家具，直接摆在楼上（2026-11-11 主管定，HomeLayout.UPGRADE_GIFTS）。
					var gifts: Dictionary=HomeLayout.upgrade_gifts(int(result.house))
					for floor in gifts:
						var gift=HomeLayout.fit(int(result.house),floor,decor.get(floor,{}),_decor_sizes(),gifts[floor],_decor_kinds())
						if not gift.home.is_empty(): decor[floor]=gift.home
						result.gifts=gift.home.values()
					if decor.has("home"):
						var home_now=HomeLayout.moved(decor.home,HomeLayout.shift(int(result.house)))
						# 升 2 级把床搬进新主卧（2026-11-11 主管定）：原来跟着前屋留在起居室，新主卧是空的。
						var beds=HomeLayout.beds_to_bedroom(int(result.house),home_now,func(v): return Config.is_bed(v))
						for key in beds.moved: home_now.erase(key)
						var fitted=HomeLayout.fit(int(result.house),"home",home_now,_decor_sizes(),beds.extra,_decor_kinds())
						# 挪完要是把门口到床、灶台、楼梯的路堵了，挡路的那几件还回背包（2026-11-10，路线图 M1-03）。
						var opened=HomeLayout.open_path(int(result.house),"home",fitted.home,Config.decor_pieces(fitted.home),func(v): return Config.is_bed(v))
						fitted.home=opened.home; fitted.left.append_array(opened.left)
						if fitted.home.is_empty(): decor.erase("home")
						else: decor.home=fitted.home
						if not fitted.left.is_empty(): reward={"items":fitted.left.map(func(id): return {"id":Config.decor_item(id),"quantity":1,"quality":0})}
					if decor.is_empty(): s.erase("decor")
					else: s["decor"]=decor
					_box_reconcile(s)  # 家具挪了，箱子记录跟着走（2026-11-12 虫箱）
					result.decor=decor.duplicate(true)
		"upgrade_tool":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var tool_id=args.get("tool_id","")
			if not tool_id is String or not Config.tool_upgrades().has(tool_id): return _fail("unknown_tool")
			# 2026-11-11 主管定：钓竿照新物品总表在滨野渔具摊买，铁匠铺不再升。
			if tool_id=="rod": return _fail("rod_sold_at_stall")
			if _tool_level(d,tool_id)==Config.TOOL_UPGRADES.size()-1 and int(s.get("mine",{}).get("deepest",0))<Config.PLATINUM_TOOL_FLOOR: return _fail("trial_gate")
			# 档案 §11：金级要先完成老铁（→ 黑川源藏）的 4 星心愿（→ 3 心）；完成他的心愿后升级打八折（1 心，2026-11-09 接上）。
			if _tool_level(d,tool_id)==Config.GOLD_TOOL_LEVEL-1 and not _wish_unlocked(d,"gold_tools"): return _fail("gold_wish_required")
			r=d.production.plan(op,{"action":"upgrade_tool","id":tool_id},now)
			if r.ok:
				cost=r.cost; result.tool={"id":tool_id,"level":int(r.candidate.tools[tool_id])}
				if _wish_unlocked(d,"tool_discount") and int(cost.get("money",0))>0:
					cost=cost.duplicate(true); cost.money=int(round(int(cost.money)*Config.TOOL_DISCOUNT)); result.tool["discount"]=true
				r=d.production.load_snapshot(r.candidate)
		"choose_talent":
			if not _is_clear_farm(): return _fail("content_unavailable")
			progress_plan=d.progression.plan_intent(s.progression,int(seq),{"action":"choose_talent","skill":args.get("skill",""),"tier":args.get("tier",""),"choice":args.get("choice","")},{"day":day})
			if not progress_plan.ok: return progress_plan
			result.talent={"skill":args.skill,"tier":args.tier,"choice":args.choice}
		"visit_altar": return _fail("content_unavailable")
		"tree_plant":
			var plot=args.get("plot_id","")
			# 清透农场 2026-11-15 起农场空地都能种（格编号），站位和“空地、隔开两格、周围一圈都空”已在 _clear_farm_action_guard 查过。
			if not plot is String or not (plot in Config.orchard_plots() or (_is_clear_farm() and ClearMap.valid_fruit_plot(plot))): return _fail("placement_denied")
			# Both booleans are host-derived (authored sites, or the clear-farm guard's Stardew placement check), never from args.
			r=d.orchard.plan_plant(args.get("species","peach"),{"plot":plot,"farm_empty_ground":true,"spacing_clear":true})
			if r.ok:
				result.tree_id="tree:"+str(r.candidate.serial)
				cost=r.cost; reward=r.reward; r=d.orchard.load_snapshot(r.candidate)
		"tree_chop":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var uid=args.get("tree_id","")
			var level=_tool_level(d,"axe")
			# 2026-11-15 照星露谷（总表 fruit_tree）：刚种下的树苗（长到三成多以前，同地图上的树苗图）斧头或锄头一下挖起、还回树苗；
			# 再大就要斧头砍，砍倒掉木材，另外还回一棵树苗（星露谷 1.6）。
			var chop_tool=str(args.get("tool_id","axe")); var fruit_rule=WorldObjects.fruit_tree()
			var grow_days=int(Config.orchard().get(str(s.orchard.trees.get(str(uid),{}).get("species","")),{}).get("growth_days",28))
			var chop_rules={"dig_tools":fruit_rule.dig_tools,"dig_until":int(ceil(float(fruit_rule.dig_before)*grow_days)),"sapling_back":int(fruit_rule.sapling_back),"stamina":int(ClearMap.TOOL_STAMINA.get(chop_tool,2))}
			var chopped_tree: Dictionary=s.orchard.trees.get(str(uid),{}).duplicate()
			r=d.orchard.plan_chop(uid,{"kind":chop_tool,"level":level if chop_tool=="axe" else 0,"damage":maxi(1,WorldObjects.power_of(fruit_rule.hits,level)) if chop_tool=="axe" else 1},chop_rules)
			if r.ok:
				result.tree_id=uid; result.items=r.reward.get("items",[]).duplicate(true)
				var removed=not r.candidate.trees.has(uid)
				var dug=removed and not r.reward.get("items",[]).any(func(it): return str(it.id)==str(fruit_rule.wood))
				result["tree_chop"]={"removed":removed,"hp":int(r.candidate.trees.get(uid,{}).get("hp",0)),"dug_up":dug}
				# 砍倒（不是挖起树苗）留树桩（2026-11-15 照星露谷，主管定）：要再用斧头砍掉才空出来
				if removed and not dug and chopped_tree.has("plot"):
					var fs=s.get("fruit_stumps",{}).duplicate(true)
					fs[str(chopped_tree.plot)]={"day":int(day),"species":str(chopped_tree.species),"hits":0}
					s["fruit_stumps"]=fs
					result.tree_chop["stump"]=true
				cost=r.cost; reward=r.reward; r=d.orchard.load_snapshot(r.candidate)
		"forage_gather":
			if not _is_clear_farm(): return _fail("content_unavailable")
			var spot=str(args.get("spot_id",""))
			r=d.orchard.plan_gather(Config.forage_point(spot,d.clock.calendar().season))
			if not r.ok and r.get("error","")=="already_claimed" and _herb_regrown(s,d,spot,int(day)):
				# 档案 §22 herbalist: three of today's spots grow a second item.
				var picks=s.get("herb_picks",{}); var spots=picks.get("spots",[]).duplicate() if int(picks.get("day",0))==int(day) else []
				spots.append(spot); s["herb_picks"]={"day":int(day),"spots":spots}
				var today_item=Config.forage_today(spot,str(d.clock.calendar().season),_save_id,int(day))
				var item={"id":today_item if today_item!="" else Config.forage()[Config.forage_point(spot,d.clock.calendar().season)].item,"quantity":1,"quality":2 if _has_talent(d,"botanist") else 0}
				reward={"items":[item]}; result.spot_id=spot; result.items=reward.items.duplicate(true); result.herbalist=true
				observation_kind="forage"; r={"ok":true}
			elif r.ok:
				# 档案 §22 foraging: +3% per level to pick one more; botanist makes it gold.
				var picked=r.reward.items[0]
				# 2026-11-11 主管定：每天在这张图这一季能长的几样里随机出一样（Config.forage_today）。
				var today_pick=Config.forage_today(spot,str(d.clock.calendar().season),_save_id,int(day))
				if today_pick!="": picked.id=today_pick
				if _wind_roll(_save_id,int(day),"forage_extra|"+spot)<Config.FORAGE_EXTRA_PER_LEVEL*_skill_level(d,"foraging")+float(_charm(s,int(day)).get("forage",0.0)): picked.quantity=int(picked.quantity)+1
				if _has_talent(d,"botanist"): picked.quality=2
				# 2026-11-10 补来源：月影竹林的竹子、潮音滩的海藻、秋天森林的舞茸，采集点顺手捡到（ClearMap.FORAGE_EXTRAS，按季节和机会）。
				var extra=ClearMap.forage_extra(spot,str(d.clock.calendar().season))
				if not extra.is_empty() and _wind_roll(_save_id,int(day),"forage_extra_chance|"+spot)<float(extra[3]): r.reward.items.append({"id":extra[0],"quantity":int(extra[1])+int(_wind_roll(_save_id,int(day),"forage_bamboo|"+spot)*(int(extra[2])-int(extra[1])+1)),"quality":0})
				result.spot_id=spot; result.items=r.reward.get("items",[]).duplicate(true)
				observation_kind="forage"
				cost=r.cost; reward=r.reward; r=d.orchard.load_snapshot(r.candidate)
		"tree_harvest":
			r=d.orchard.plan_shake(args.get("tree_id",""))
			if r.ok:
				var charred=_is_clear_farm() and _fruit_tree_struck(str(args.get("tree_id","")),d.clock) and ItemNames.id("木炭","charcoal")!=""
				if charred:
					var burnt=0
					for item in r.reward.get("items",[]): burnt+=int(item.quantity)
					r.reward={"items":[{"id":ItemNames.id("木炭","charcoal"),"quantity":burnt,"quality":0}]}; result["struck"]=true
				result.tree_id=args.get("tree_id",""); result.items=r.reward.get("items",[]).duplicate(true)
				var count=0
				for item in result.items: count+=int(item.quantity)
				if not charred: observation_kind="orchard_harvest"; observation_outcome={"id":result.items[0].id,"quality":result.items[0].quality,"quantity":count,"mutated":false}
				cost=r.cost; reward=r.reward; r=d.orchard.load_snapshot(r.candidate)
		"animal_feed":
			var quantity=args.get("quantity",1)
			if not Ledger._integer(quantity,1,Config.MAX_HAY) or quantity>Config.MAX_HAY-int(s.hay_store): return _fail("invalid_feed_quantity")
			cost={"items":[{"id":"hay","quantity":int(quantity),"quality_policy":"lowest_first"}]}
			s.hay_store+=int(quantity); result.hay_store=s.hay_store
		"animal_buy":
			r=_plan_animal_purchase(d,args)
			if r.ok:
				result.events=r.events.duplicate(true); result.items=r.reward.get("items",[]).duplicate(true)
				for event in r.events:
					if event.type=="animal_bought": result.animal_id=event.uid
				cost=r.cost; reward=r.reward; r=d.livestock.load_snapshot(r.candidate)
		"animal_grazing","animal_care","animal_collect":
			var request={}
			if action=="animal_grazing": request={"action":"grazing","enabled":args.get("enabled")}
			else:
				var uid=args.get("animal_id","")
				var animals=d.livestock.snapshot().animals
				if not uid is String or not animals.has(uid): return _fail("unknown_animal")
				var animal=animals[uid]
				if action=="animal_collect" and not animal.ready: return _fail("animal_not_ready")
				var required_tool=Config.livestock().species[animal.species].tool
				if action=="animal_collect" and required_tool!="" and _quantity_at(required_tool,0)<1: return _fail("animal_tool_required")
				if action=="animal_care" and animal.touched: return _fail("already_cared")
				# Care uses a host-only marker so caring for a hen never silently claims an egg.
				request={"action":"animal","uid":uid,"held":"care" if action=="animal_care" else Config.livestock().species[animal.species].tool}
				result.animal_id=uid
			r=d.livestock.plan(request,day,_livestock_minute(d),_livestock_weather(d),_ranch_mods(d))
			if r.ok:
				result.events=r.events.duplicate(true)
				var touched=false; var product=""
				for event in r.events:
					if event.type=="animal_touched": touched=true
					if event.type=="animal_product": product=event.item
				if product!="":
					observation_kind="animal_collected"; observation_outcome={"id":product,"touched":touched}
				elif touched: observation_kind="animal_touch"
				for event in r.events:
					if event.type=="animal_bought": result.animal_id=event.uid
				result.items=r.reward.get("items",[]).duplicate(true)
				cost=r.cost; reward=r.reward; r=d.livestock.load_snapshot(r.candidate)
				if r.ok and action=="animal_grazing" and args.enabled: r=_advance_livestock(d,s)
		"clear_withered": r=d.farm.clear_withered(str(args.get("plot_id","")))
		"restore_soil":
			if not _is_clear_farm(): return _fail("unknown_action")
			r=d.farm.restore_soil(str(args.get("plot_id","")))
		"activity_discard":
			var sid=args.get("session_id","")
			if not sid is String or sid=="" or not sid in [s.active_fish,s.active_battle]: return _fail("invalid_session")
			if sid==s.active_fish: s.active_fish="";s.fishing_state.active={}
			if sid==s.active_battle: s.active_battle=""
			result.discarded=true;result.session_id=sid
		"till": r=d.farm.till(str(args.get("plot_id","")))
		"sow": r=d.farm.sow(str(args.get("plot_id","")),str(args.get("crop_id","turnip")),int(_equipment_aid(s,str(args.get("plot_id","")),str(args.get("crop_id",""))).head_start))
		"water": r=d.farm.water(str(args.get("plot_id","")))
		"fertilize":
			var fertilizer=args.get("fertilizer_id","normal")
			if not fertilizer is String or not Config.fertilizer_items().has(fertilizer): return _fail("unknown_fertilizer")
			r=d.farm.fertilize(str(args.get("plot_id","")),fertilizer)
			if r.ok:
				# Core supplies field semantics; host maps its fertilizer key to a real inventory item.
				r.costs["items"]={Config.fertilizer_items()[fertilizer]:1}
				result.fertilizer_id=fertilizer
		"harvest":
			# 档案 §22 farming: +1% silver-or-better per level; bumper +15% extra one; fine seed doubles
			# gold and purple; odd seed triples mutation.
			# 农用设备（2026-11-11）：稻草人、驱鸟风车多收一个，竹架让攀爬作物品质好一点。
			var aid=_equipment_aid(s,str(args.get("plot_id","")),str(s.farm.plots.get(str(args.get("plot_id","")),{}).get("crop","")))
			var lucky=_charm(s,int(day))
			# 谷物（稻、麦、荞麦、豆）要用镰刀收割，割一下收一片（2026-11-12 主管定，范围暂定）。
			var sweeping=_is_grain_plot(s,str(args.get("plot_id","")))
			if sweeping and _quantity(SICKLE)<1: return _fail("sickle_required")
			r=d.farm.harvest(str(args.get("plot_id","")),{"silver_add":Config.FARM_SILVER_PER_LEVEL*_skill_level(d,"farming")+float(aid.silver)+float(lucky.get("silver",0.0)),"bonus_add":(0.15 if _has_talent(d,"bumper") else 0.0)+float(aid.bonus)+float(lucky.get("harvest",0.0)),"top_mult":2.0 if _has_talent(d,"fine_seed") else 1.0,"mutation_mult":3.0 if _has_talent(d,"odd_seed") else 1.0})
			if r.ok:
				reward={"items":[{"id":r.product,"quantity":r.quantity,"quality":r.quality}]}
				observation_kind="harvest"; observation_outcome={"id":r.product,"quality":r.quality,"quantity":r.quantity,"mutated":r.mutated}
				result.harvest={"product":r.product,"quantity":r.quantity,"quality":r.quality,"mutated":r.mutated}
				if sweeping:
					var swept=[]; var extra=[]
					var centre=ClearMap.tile_from_id(str(args.get("plot_id","")))
					for dx in range(-SICKLE_SWEEP,SICKLE_SWEEP+1):
						for dy in range(-SICKLE_SWEEP,SICKLE_SWEEP+1):
							var near=ClearMap.plot_id(centre+Vector2i(dx,dy))
							if (dx==0 and dy==0) or not _is_grain_plot(s,near): continue
							var more=d.farm.harvest(near,{"silver_add":Config.FARM_SILVER_PER_LEVEL*_skill_level(d,"farming")+float(lucky.get("silver",0.0)),"bonus_add":(0.15 if _has_talent(d,"bumper") else 0.0)+float(lucky.get("harvest",0.0)),"top_mult":2.0 if _has_talent(d,"fine_seed") else 1.0,"mutation_mult":3.0 if _has_talent(d,"odd_seed") else 1.0})
							if not more.ok: continue
							extra.append({"id":more.product,"quantity":more.quantity,"quality":more.quality})
							swept.append({"plot_id":near,"product":more.product,"quantity":more.quantity,"quality":more.quality,"mutated":more.mutated})
					if not extra.is_empty():
						reward={"items":reward.items+extra}; result.swept=swept
		"buy","sell","ship":
			r=_plan_trade(d,s,op,action,args)
			if r.ok:
				cost=r.cost; reward=r.reward; result.trade=r.quote.duplicate(true)
				# 第一次买能挂饵的竿（和竿、玻璃钢竿、碳素竿），滨野渔具摊附送 10 个蚯蚓，每档一次（2026-11-12）。
				if action=="buy" and _is_clear_farm() and not s.has("rod_bait_gift") and bool(FarmFishing.rods().get(str(r.quote.get("item","")),{}).get("bait",false)) and FarmFishing.plain_bait()!="":
					reward=reward.duplicate(true); reward.items.append({"id":FarmFishing.plain_bait(),"quantity":ROD_GIFT_BAIT,"quality":0})
					result["gift"]={"id":FarmFishing.plain_bait(),"quantity":ROD_GIFT_BAIT}; s["rod_bait_gift"]=int(day)
				s.shipping_manifest=r.manifest
				r=d.commerce.load_snapshot(r.commerce)
		"clear_obstacle" when ClearMap.obstacle_at(ClearMap.tile_from_id(args.plot_id),_cleared(s))=="" and _fruit_stump_at(s,ClearMap.tile_from_id(args.plot_id))!="":
			# 果树砍倒留的树桩（2026-11-15）：按总表 tree_stump 那一行（耐久、掉落）；砍掉后这一格空出来（不记进 clearing.cleared），能重新种
			var ftile=ClearMap.tile_from_id(args.plot_id); var fplot=_fruit_stump_at(s,ftile); var frule=WorldObjects.obstacle_rule("tree_stump")
			var fpower=WorldObjects.power_of(frule.hits,_tool_level(d,"axe"))
			var fs=s.fruit_stumps.duplicate(true)
			var fhits=mini(int(fs[fplot].hits)+fpower,int(frule.durability)); var fdone=fhits>=int(frule.durability); var frewards=[]
			cost={"stamina":int(ClearMap.TOOL_STAMINA[args.tool_id])}
			if fdone:
				fs.erase(fplot)
				for drop in frule.drops:
					var item=WorldObjects.item_id(str(drop[0]))
					if item=="": continue
					var quantity=_clearing_roll(fplot+"|fruit_stump|%d" % int(s.fruit_stumps[fplot].day),[item,int(drop[1]),int(drop[2])])
					if quantity>0: frewards.append({"id":item,"quantity":quantity,"quality":0})
				if not frewards.is_empty(): reward={"items":frewards}
			else: fs[fplot].hits=fhits
			if fs.is_empty(): s.erase("fruit_stumps")
			else: s["fruit_stumps"]=fs
			result.clearing={"plot_id":ClearMap.plot_id(ftile),"kind":"tree_stump","tool_id":args.tool_id,"hits":fhits,"durability":int(frule.durability),"cleared":fdone,"stump":false,"rewards":frewards.duplicate(true),"fruit_stump":fplot}
		"clear_obstacle":
			var tile=ClearMap.tile_from_id(args.plot_id); var pid=ClearMap.plot_id(ClearMap.obstacle_main(tile)); var kind=ClearMap.obstacle_at(tile,_cleared(s)); var rule=_obstacle_rule(s,pid,kind)
			# 占好几格的（大树桩 2×2）打哪一格都记在左下角那格名下（pid）。
			# 开局的树照野树规则（2026-11-14 总表）：大树倒了留树桩、掉种子；树桩砍掉才清空。
			var is_tree=ClearMap.TREE_KINDS.has(kind); var was_stump=is_tree and s.get("farm_stumps",{}).has(pid)
			# 用户 2026-11-16 定五级（照星露谷）：斧头、镐子按总表 hits 每级要敲几下，换成每下伤害累计；别的工具按普通级算。
			var buff=_active_buff(d,now)
			var power=WorldObjects.power_of(rule.get("hits",[1]),_tool_level(d,args.tool_id) if args.tool_id in ["axe","pickaxe"] else 0,int(buff.value) if args.tool_id=="pickaxe" and buff.get("effect","")=="pickaxe_power" else 0)
			if power<=0: return _fail("tool_too_weak")
			var hits=mini(int(s.clearing.damage.get(pid,0))+power,int(rule.durability)); var done=hits>=int(rule.durability); var rewards=[]
			cost={"stamina":int(ClearMap.TOOL_STAMINA[args.tool_id])}
			var became_stump=false
			if done:
				s.clearing.damage.erase(pid)
				var drop_rows=rule.drops
				if is_tree:
					drop_rows=ClearMap.wild_drops(World.FARM,"stump" if was_stump else "tree",kind)
					var stumps=s.get("farm_stumps",{}).duplicate()
					if was_stump:
						stumps.erase(pid); s.clearing.cleared[pid]=true
					else:
						stumps[pid]=int(day); became_stump=true
					if stumps.is_empty(): s.erase("farm_stumps")
					else: s["farm_stumps"]=stumps
				else:
					s.clearing.cleared[pid]=true
				for drop in drop_rows:
					var item=WorldObjects.item_id(str(drop[0]))
					if item=="": continue
					var quantity=_clearing_roll(pid+("|stump" if was_stump else ""),[item,int(drop[1]),int(drop[2])])
					if quantity>0: rewards.append({"id":item,"quantity":quantity,"quality":0})
				# 高草割了留草茬，几天后原地长回（2026-11-14 总表：开局的草丛并进高草，农场上的也一样）。
				if WorldObjects.row(kind).get("again","")=="stubble" and _is_clear_farm():
					var dst=_debris_now(s,int(day)); dst.stubble[WildDebris.key_of(World.FARM,tile)]=int(day); s["debris"]=dst
				# 牧棚修好后，镰刀割杂草、草丛得干草，直接存进饲料槽（2026-11-12 主管定，数量暂定）；槽满了就放进背包。
				if args.tool_id==SICKLE and HAY_FROM_GRASS.has(kind) and _is_clear_farm() and not _barn_old(s):
					var hay=_clearing_roll(pid,["hay",HAY_FROM_GRASS[kind][0],HAY_FROM_GRASS[kind][1]])
					var room=Config.MAX_HAY-int(s.hay_store)
					var stored=mini(hay,room)
					if stored>0: s.hay_store=int(s.hay_store)+stored
					if hay-stored>0: rewards.append({"id":"hay","quantity":hay-stored,"quality":0})
					result["hay_stored"]=stored
				if not rewards.is_empty(): reward={"items":rewards}
			else: s.clearing.damage[pid]=hits
			result.clearing={"plot_id":pid,"kind":kind,"tool_id":args.tool_id,"hits":hits,"durability":int(rule.durability),"cleared":done and not became_stump,"stump":became_stump,"rewards":rewards.duplicate(true)}
		"refill":
			var amount=_water_capacity(d)-_quantity("water")
			if amount<=0: return _fail("water_full")
			reward={"items":[{"id":"water","quantity":amount}]}
			result.refill_quantity=amount
		"capture_scare":
			# 走近要轻（用户 2026-11-09）：跑着靠近停着、地上爬的虫，它就跑了，这个点今天没了（界面在人跑进 SCARE_RADIUS 时发）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var point=str(args.get("point_id",""))
			var here={}
			for entry in _capture_projection(d.capture,d.clock).points:
				if entry.id==point: here=entry
			if here.is_empty() or not here.available or str(here.species)=="": return _fail("nothing_to_scare")
			if InsectLife.flies(str(here.species)): return _fail("flying_insect")
			if str(here.area)!=_area or player_position.distance_to(Vector2(float(here.position[0]),float(here.position[1])))>SCARE_RADIUS: return _fail("too_far_to_scare")
			var fled=s.get("fled_points",{}); var used=fled.get("used",[]).duplicate() if int(fled.get("day",0))==int(day) else []
			used.append(point); s["fled_points"]={"day":int(day),"used":used}
			result.fled={"point_id":point,"species":str(here.species),"name":str(here.species_name)}
		"capture":
			var point=args.get("point_id","")
			if not point is String: return _fail("invalid_capture_point")
			var projected=_capture_projection(d.capture,d.clock)
			if point=="":
				for entry in projected.points:
					if entry.can_capture: point=entry.id; break
			if not InsectLife.sites(InsectLife.CAPTURE_VERSION).has(point): return _fail("invalid_capture_point")
			var selected={}
			for entry in projected.points:
				if entry.id==point: selected=entry; break
			if selected.is_empty(): return _fail("invalid_capture_point")
			if not selected.can_capture: return _fail(selected.blocked_reason)
			var minute=int(floor(_village_precise_minute(d.clock)))
			var buff=_active_buff(d,now)
			var bonus=minf(1.0,(float(buff.value) if buff.get("effect","")=="capture_rate" else 0.0)+float(_charm(s,int(day)).get("capture",0.0))+Config.CAPTURE_RATE_PER_LEVEL*_skill_level(d,"catching")+(0.1 if _is_clear_farm() and _altar_done(s,"grass") else 0.0))
			r=d.capture.interact(point,minute,"net",float((day-1)*1440+minute),_tool_level(d,"net") if _is_clear_farm() else 0,bonus)
			if r.ok:
				cost={"stamina":0 if _has_talent(d,"light_hand") else r.event.stamina}
				var event=r.event.duplicate(true)
				result.capture={"point_id":point,"caught":event.get("result",{}).get("kind","")=="insect","event_id":event.event_id}
				if result.capture.caught:
					var bug=InsectLife.generated(_save_id,event.result.id,event.event_id)
					if bug.is_empty(): return _fail("invalid_capture_species")
					result.insect_id=bug.id; result.capture.species=bug.species
					r=d.insects.register(bug)
					if r.ok:
						# 第 3 种算法：捕虫时虫池按天气筛过（2026-11-08）。
						s.insect_ecology.origins[bug.id]=InsectLife.capture_origin(str(event.result.id),day,point,event.event_id,3 if _is_clear_farm() else 1,_tool_level(d,"net") if _is_clear_farm() else 0,bonus)
						_veteran_levels(d,bug)
						acquired_insects.append({"species":bug.species,"quality":0,"quantity":1})
						observation_kind="insect_caught"; observation_outcome={"id":bug.species,"size":int(bug.get("length",0))}
		"feed":
			if _is_clear_farm():
				# 喂虫新规则（用户 2026-11-02）：蔬菜、水果、鱼，见 Config.feed_profile。
				var uid=str(args.get("insect_id",""))
				if not d.insects.snapshot().bugs.has(uid): return _fail("unknown_insect")
				# 虫箱（2026-11-12）：发过捉虫套件的存档，虫住在箱子里，要站在这一组箱子跟前才能喂；住对箱子好感 ×1.5。
				var fit_bonus=1.0
				if _cage_mode(s):
					var home_box=_box_of(s,uid)
					if home_box=="": return _fail("insect_not_in_box")
					if not _near_box_group(s,str(s.insect_boxes[home_box].area)): return _fail("insect_box_out_of_reach")
					if _box_fits(s,d,home_box,uid): fit_bonus=InsectBoxes.FIT_AFFECTION
				var item=str(args.get("item_id","")); var quality=args.get("quality",0)
				if not Ledger._integer(quality,0,3): return _fail("invalid_insect_food")
				var profile=Config.feed_profile(item,int(quality))
				if profile.is_empty(): return _fail("invalid_insect_food")
				cost={"items":[{"id":item,"quantity":1,"quality":int(quality)}]}
				# 食性（用户 2026-11-09）：合食性的全额加点、照常加好感；不合的点数减半、不加好感。
				var preview=InsectLife.feed_preview(d.insects.snapshot().bugs[uid],profile)
				r=d.insects.nourish(uid,float(preview.affection)*fit_bonus*(1.5 if _has_talent(d,"good_keeper") else 1.0)*(2.0 if _altar_done(s,"flower") else 1.0),preview.points)
				result.food={"class":profile["class"],"gained":r.get("gained",{}),"feeds":int(r.get("feeds",0)),"well_fed":r.get("well_fed",false),"likes":preview.likes}
			else:
				var item=args.get("item_id","leaf_feed"); var quality=args.get("quality",0)
				if not item is String or not Config.insect_foods().has(item) or not Ledger._integer(quality,0,3): return _fail("invalid_insect_food")
				var food=Config.insect_foods()[item]
				# 档案 §22 good keeper: feeding gives 50% more affection; 名师 (provisional) doubles the experience.
				r=d.insects.feed(str(args.get("insect_id","")),float(food.affection)*(1.5 if _has_talent(d,"good_keeper") else 1.0)*(2.0 if _is_clear_farm() and _altar_done(s,"flower") else 1.0),food.training,int(food.xp))
				cost={"items":[{"id":item,"quantity":1,"quality":int(quality)}]}
				result.food={"item_id":item,"quality":int(quality),"provisional_effects":true}
		"dating_start","propose":
			# 交往、求婚（2026-11-07 用户：一起做）：10 心送竹编手环开始交往（森田木工坊照原件货单卖，1000G），14 心送星石戒指求婚
			# （红宝石 1、金矿石 5 合成，数量暂定），3 天后婚礼、配偶搬进农场。
			# 心级、心愿、只能有一位伴侣这些由好感核心核对；婚礼过场以后和剧情系统一起做，现在当天早上提示一句。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var npc_id=str(args.get("npc_id",""))
			var reachable=_npc_reachable(d,npc_id)
			if not reachable.ok: return reachable
			var token=Village.DATING_ITEM if action=="dating_start" else Village.PROPOSAL_ITEM
			if _quantity(token)<1: return _fail("item_required")
			r=d.social.start_dating(npc_id) if action=="dating_start" else d.social.propose(npc_id)
			if r.ok:
				cost={"items":[{"id":token,"quantity":1,"quality_policy":"lowest_first"}]}
				if action=="dating_start":
					var mail: Dictionary=s.get("mail",{}).duplicate(true)
					if not mail.has("rel"): mail.rel={}
					mail.rel[npc_id]=["dating",int(day)]
					s.mail=mail
				result.romance={"npc_id":npc_id,"name":Village.name_of(npc_id),"relationship":"dating" if action=="dating_start" else "engaged","wedding_day":int(r.get("wedding_due",0))}
		"talk":
			var npc_id=str(args.get("npc_id",""))
			var reachable=_npc_reachable(d,npc_id)
			if not reachable.ok: return reachable
			var dialogue=d.village.register_talk(npc_id,_village_context(d.clock,d.social,true))
			if not dialogue.ok: return dialogue
			# 剧情不跟着说话记（2026-11-07 起走到剧情那张图演完才记，见 story_finish）。
			r=d.social.talk(npc_id,false)
			if r.ok:
				result=dialogue.duplicate(true); result.action=action; result.gain=r.gain
				# 村民当面提示（2026-11-13，和手记“想做的事”编号表对齐）：条件成立、归他说、还没说过，这次就说这句，记进存档不再说。
				var tip=_villager_tip(npc_id,int(day),d,s)
				if tip!="":
					var told=s.get("villager_hints",{}).duplicate(); told[tip]=int(day); s["villager_hints"]=told
					result.text=VillagerHints.line(tip); result["hint"]=tip
				else:
					# 超自然虫的传说（2026-11-13）：修好后山小祠后，第一次聊到必说，之后约五次里提一次（暂定）。
					var legend=_villager_legend(npc_id,int(day),d,s) if int(r.gain)>0 else ""  # 同找虫提示，只在当天第一次说话时讲（2026-11-23）
					if legend!="":
						var heard=s.get("villager_hints",{}).duplicate(); if not heard.has(legend): heard[legend]=int(day)
						s["villager_hints"]=heard
						result.text=VillagerHints.line(legend); result["legend"]=legend
				# 村民聊天时偶尔透露稀有虫的线索（用户 2026-11-09，四次里约一次，暂定）。
				# 只在当天第一次说话时提（2026-11-23 主管验收：照星露谷，同一天再聊不再先报找虫提示）；第一次说话才有那 +20 好感。
				var hint=_insect_hint(npc_id,int(day),d) if int(r.gain)>0 else ""
				if hint!="": result.insect_hint=hint
				var trade=_trade_view(npc_id,int(day),s)
				if not trade.is_empty(): result.trade_offer=trade
		"gate_open":
			# 清开挡路的关卡（2026-11-07；2026-11-09 定了正式条件，见 World.GATES）：站在跟前，倒木、落石要够级的斧头、镐子，
			# 断桥交材料和工钱，石门要先修好惊蛰宫宝物殿（拿到石钥匙）；打通后面的图。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var gate_id=str(args.gate_id)
			if not World.GATES.has(gate_id): return _fail("unknown_gate")
			var opened: Array=s.get("gates",[])
			if gate_id in opened: return _fail("gate_already_open")
			if World.gate_near(_area,player_position)!=gate_id: return _fail("gate_out_of_reach")
			var gate: Dictionary=World.GATES[gate_id]
			if gate.has("tool") and _tool_level(d,str(gate.tool))<int(gate.level): return _fail("gate_tool_required")
			if gate.has("region") and not d.get("progression_view",{}).get("regions",{}).has(str(gate.region)): return _fail("gate_key_required")
			var need: Dictionary=World.gate_cost(gate_id)
			for item in need.items:
				if _quantity(item)<int(need.items[item]): return _fail("item_required")
			cost={"items":[]}
			if int(need.money)>0: cost["money"]=int(need.money)
			for item in need.items: cost.items.append({"id":item,"quantity":int(need.items[item]),"quality_policy":"lowest_first"})
			var next_gates=opened.duplicate(); next_gates.append(gate_id); s.gates=next_gates
			var next_gate_days: Dictionary=s.get("gate_days",{}).duplicate(); next_gate_days[gate_id]=int(day); s.gate_days=next_gate_days
			result["gate"]={"id":gate_id,"name":World.GATES[gate_id].name,"opens":World.GATES[gate_id].opens.duplicate()}
		"boat_repair":
			# 请浦田岩男修天镜湖的旧船（2026-11-07）：天镜湖打通后才去得了；2026-11-09 起交木板、钉子、生漆和工钱（World.BOAT）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if s.has("boat"): return _fail("boat_repaired")
			if not str(World.BOAT.area) in World.unlocked_maps(s.get("gates",[])): return _fail("boat_lake_locked")
			r=_npc_reachable(d,str(World.BOAT.keeper))
			if not r.ok: return r
			var boat_need: Dictionary=World.boat_cost()
			for item in boat_need.items:
				if _quantity(item)<int(boat_need.items[item]): return _fail("item_required")
			cost={"items":[]}
			if int(boat_need.money)>0: cost["money"]=int(boat_need.money)
			for item in boat_need.items: cost.items.append({"id":item,"quantity":int(boat_need.items[item]),"quality_policy":"lowest_first"})
			s.boat=day
			result["boat"]={"day":day}
		"trader_buy":
			var t_item=args.get("item_id",""); var t_qty=args.get("quantity",1)
			if not t_item is String or not Ledger._integer(t_qty,1,1000): return _fail("invalid_quantity")
			var tplan=BoatTraderDomain.plan_buy(BoatTraderConfig.all(),s.get("trader",{}),_save_id,int(day),t_item,int(t_qty))
			if not tplan.ok: return _fail(tplan.error)
			if int(state.money)<int(tplan.cost_money): return _fail("insufficient_money")
			cost={"money":int(tplan.cost_money)}
			reward={"items":[{"id":str(tplan.item),"quantity":int(tplan.qty),"quality":0}]}
			if tplan.next_state.is_empty(): s.erase("trader")
			else: s["trader"]=tplan.next_state
			result={"action":"trader_buy","item":str(tplan.item),"quantity":int(tplan.qty),"cost":int(tplan.cost_money)}
			r={"ok":true}
		"trader_order":
			var o_item=args.get("item_id",""); var o_qty=args.get("quantity",1)
			if not o_item is String or not Ledger._integer(o_qty,1,1000): return _fail("invalid_quantity")
			var oplan=BoatTraderDomain.plan_order(BoatTraderConfig.all(),s.get("trader",{}),_save_id,int(day),o_item,int(o_qty))
			if not oplan.ok: return _fail(oplan.error)
			if int(state.money)<int(oplan.cost_money): return _fail("insufficient_money")
			cost={"money":int(oplan.cost_money)}
			if oplan.next_state.is_empty(): s.erase("trader")
			else: s["trader"]=oplan.next_state
			result={"action":"trader_order","item":str(oplan.order.item),"quantity":int(oplan.order.qty),"deposit":int(oplan.cost_money),"order":oplan.order.duplicate(true)}
			r={"ok":true}
		"trader_collect":
			var cplan=BoatTraderDomain.plan_collect(s.get("trader",{}))
			if not cplan.ok: return _fail(cplan.error)
			if int(state.money)<int(cplan.cost_money): return _fail("insufficient_money")
			cost={"money":int(cplan.cost_money)} if int(cplan.cost_money)>0 else {}
			reward={"items":[{"id":str(cplan.item),"quantity":int(cplan.qty),"quality":0}]}
			if cplan.next_state.is_empty(): s.erase("trader")
			else: s["trader"]=cplan.next_state
			result={"action":"trader_collect","item":str(cplan.item),"quantity":int(cplan.qty),"balance":int(cplan.cost_money)}
			r={"ok":true}
		"trader_cancel":
			var xplan=BoatTraderDomain.plan_cancel(BoatTraderConfig.all(),s.get("trader",{}))
			if not xplan.ok: return _fail(xplan.error)
			reward={"money":int(xplan.refund_money)}
			if xplan.next_state.is_empty(): s.erase("trader")
			else: s["trader"]=xplan.next_state
			result={"action":"trader_cancel","item":str(xplan.item),"quantity":int(xplan.qty),"refund":int(xplan.refund_money)}
			r={"ok":true}
		"trader_ack":
			var aplan=BoatTraderDomain.plan_ack(s.get("trader",{}))
			if aplan.next_state.is_empty(): s.erase("trader")
			else: s["trader"]=aplan.next_state
			result={"action":"trader_ack","expired":aplan.expired.duplicate(true)}
			r={"ok":true}
		"main_story_finish":
			# 主线过场演完（2026-11-07）：开场、联合祭典、三年评价、《风物志的最后一页》；只认此刻该演的那一段（开场是新游戏时界面直接演的）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var scene_id=str(args.scene_id)
			if not scene_id in MainStory.SCENES: return _fail("unknown_scene")
			var ms=_main_state(s)
			if ms.seen.has(scene_id): return _fail("scene_seen")
			if scene_id!="opening" and _main_due(s,d,_area)!=scene_id: return _fail("scene_not_due")
			match scene_id:
				"opening":
					ms.lore["letter.grandma"]=day  # 村长在农场门口亲手交的奶奶的信（2026-11-13），文书里能找到
					var decor0=s.get("decor",{}).duplicate(true)
					var extra0={}
					for e in FIRST_NIGHT_DECOR: extra0["%d,%d" % [int(e[1]),int(e[2])]]=str(e[0])
					decor0["home"]=HomeLayout.fit(int(d.production.snapshot().house),"home",decor0.get("home",{}),_decor_sizes(),extra0,_decor_kinds()).home
					s["decor"]=decor0
				"evaluation":
					var plan=_evaluation_apply(s,d,ms,day)
					if not plan.stored and not plan.items.is_empty(): reward={"items":plan.items}; result["items"]=plan.items.duplicate(true)
					result["evaluation"]={"total":int(plan.result.total),"tier":int(plan.result.tier),"rewards":plan.names,"stored":plan.stored}
				"hidden":
					# 隐藏结局（用户 2026-11-07：改成村长来农场找你，不用去祭坛），记进进度核心的 hidden_ending；
					# 核心的条件还是原件的“风物志写完＋在祭坛”，这里按在祭坛记（地点已由 _main_due 核对过）。
					progress_plan=d.progression.plan_intent(s.progression,int(seq),{"action":"visit_altar"},{"day":day,"chronicle":{"completed_chapters":["weather","festivals","footprints","friendship","underground"]},"location":{"map":"temple","spot":"altar"}})
					if not progress_plan.ok: return progress_plan
			ms.seen[scene_id]=day; s.main_story=ms
			result["main_story"]={"scene_id":scene_id}
		"guide_mark":
			# 记一条看过的便签、写进手记的随手记、想做的事、做完的事（只记编号和第几天）；id 为 "*" 是清空这一类（设置里“重新显示便签”）。
			var gkind=str(args.kind); var gid=str(args.id)
			if not gkind in GUIDE_KINDS or gid=="" or gid.length()>48: return _fail("invalid_guide_mark")
			var g=s.get("guide",{}).duplicate(true)
			if gid=="*": g.erase(gkind)
			else:
				var book: Dictionary=g.get(gkind,{})
				if book.has(gid): return _fail("guide_marked")
				if book.size()>=300: return _fail("invalid_guide_mark")
				book[gid]=int(day); g[gkind]=book
			if g.is_empty(): s.erase("guide")
			else: s["guide"]=g
			result["guide"]={"kind":gkind,"id":gid}
		"lore_read":
			# 查看地图上的石刻、旧记、笔记（2026-11-07 主线）：第一次看记进线索，以后在修复牌里能重看。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var lore_id=str(args.lore_id)
			if not MainStory.LORE.has(lore_id) or not MainStory.LORE[lore_id].has("area"): return _fail("unknown_lore")
			if MainStory.lore_near(_area,player_position)!=lore_id: return _fail("lore_out_of_reach")
			var ms=_main_state(s)
			var first=not ms.lore.has(lore_id)
			if first:
				ms.lore[lore_id]=day; s.main_story=ms
			result["lore"]={"id":lore_id,"title":str(MainStory.LORE[lore_id].title),"text":MainStory.lore_text(lore_id,ms.lore),"first":first}
		"ruin_task":
			# 修复的特殊任务（2026-11-12，暂定）：带三种会叫的虫给小澄看（cages）、问捐灯人家（lamps）。都要走到本人跟前；赢村民斗虫（yard）在比赛结算里记。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var task=str(args.task); var task_npc=str(args.npc_id); var tasks_state=_main_state(s)
			r=_npc_reachable(d,task_npc)
			if not r.ok: return r
			var said=""
			match task:
				"cages":
					if task_npc!=MainStory.MIKO: return _fail("unknown_task")
					if tasks_state.tasks.has("cages"): return _fail("task_done")
					var singers=_singers_in_bag(d)
					if singers.size()<MainStory.CAGE_KINDS: return _fail("task_not_ready")
					tasks_state.tasks["cages"]=day; said="、".join(singers)
				"lamps":
					var family=MainStory.lamp_family(task_npc)
					if family=="": return _fail("unknown_task")
					if not tasks_state.lore.has(MainStory.LAMP_CLUE): return _fail("task_locked")
					if tasks_state.tasks.has("lamp_"+family): return _fail("task_done")
					tasks_state.tasks["lamp_"+family]=day; said=str(MainStory.LAMP_FAMILIES[family])
				_: return _fail("unknown_task")
			s.main_story=tasks_state
			result["ruin_task"]={"task":task,"npc":task_npc,"lines":MainStory.task_lines(task,Village.name_of(task_npc),said)}
		"keepsake_take":
			# 把翻出来的遗物（和空相框）收进背包，之后能摆在家里（2026-11-12，祖父母线）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var keep_id=str(args.lore_id); var keep_ms=_main_state(s)
			if not Grandparents.KEEPSAKE_ITEMS.has(keep_id): return _fail("unknown_keepsake")
			if not keep_ms.lore.has(keep_id): return _fail("keepsake_not_found")
			if keep_ms.taken.has(keep_id): return _fail("keepsake_taken")
			keep_ms.taken[keep_id]=day; s.main_story=keep_ms
			reward={"items":[{"id":str(Grandparents.KEEPSAKE_ITEMS[keep_id]),"quantity":1,"quality":0}]}
			result["items"]=reward.items.duplicate(true)
		"grandma_recipe_learn":
			# 拿到奶奶的手写菜谱就学会对应料理（2026-11-12，祖父母线）：和菜谱纸学会的一样，只是不用菜谱纸。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var page_id=str(args.lore_id)
			if not Grandparents.RECIPES.has(page_id): return _fail("unknown_recipe")
			if not _main_state(s).lore.has(page_id): return _fail("recipe_not_found")
			r=d.production.plan(op,{"action":"learn","id":str(Grandparents.RECIPES[page_id])},now)
			if not r.ok: return _fail("recipe_known")
			result.learned=str(Grandparents.RECIPES[page_id]); result.learned_name=str(Catalog.name_of(result.learned))
			r=d.production.load_snapshot(r.candidate)
		"grandpa_dig":
			# 爷爷笔记里的谜题页（2026-11-12，祖父母线，暂定）：拿到那页以后，照草图到那里挖一次。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var page=str(args.page_id); var dig_ms=_main_state(s)
			if not Grandparents.DIGS.has(page): return _fail("unknown_dig")
			if not dig_ms.lore.has(page): return _fail("dig_unknown_spot")
			if dig_ms.dug.has(page): return _fail("dig_done")
			var spot=grandpa_dig_spot(page)
			if _area!=str(Grandparents.DIGS[page].area) or player_position.distance_to(spot)>Grandparents.DIG_REACH: return _fail("dig_out_of_reach")
			dig_ms.dug[page]=day; s.main_story=dig_ms
			var dug_items=[]
			for pair in Grandparents.DIGS[page].items: dug_items.append({"id":str(pair[0]),"quantity":int(pair[1]),"quality":0})
			if not dug_items.is_empty(): reward={"items":dug_items}
			result["items"]=dug_items.duplicate(true)
			result["dig"]={"page":page,"found":str(Grandparents.DIGS[page].found)}
			_grant_lore(s,d,Grandparents.DIGS[page].lore,result,op,now,day)
		"relic_place":
			# 宝物殿陈列（2026-11-12，暂定）：在宝物殿的台座前把一件试炼之窟的古物放进去，每种只放一件（宝物殿修好才进得去）。
			# 2026-11-13 主管定、主线会话同意：古物陈列搬到村里的博物馆（化石古物厅），宝物殿只留神社剧情，这里不再收古物；
			# 存档里已放的 main_story.relics 不动（读档时算已捐进博物馆）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			return _fail("relics_moved_to_museum")
		"spirit_call":
			# 超自然虫（2026-11-13，InsectLife.SUPERNATURAL）：修好后山小祠后，在它的地方满足条件按互动键，它现身，带着捕虫网当场罩住。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if not _spirit_unlocked(d): return _fail("spirit_locked")
			if _quantity("net")<1: return _fail("net_required")
			var spirit=_spirit_here(s,d,int(day))
			if spirit.is_empty(): return _fail("nothing_here")
			var rule: Dictionary=InsectLife.SUPERNATURAL[spirit.name]
			if str(rule.get("item",""))!="" and bool(rule.get("use",false)): cost={"items":[{"id":str(rule.item),"quantity":1,"quality_policy":"lowest_first"}]}
			var spirit_bug=InsectLife.spirit_bug(str(spirit.species))
			r=d.insects.register(spirit_bug)
			if not r.ok: return r
			s.insect_ecology.origins[spirit_bug.id]={"kind":"spirit","species":str(spirit.species),"day":int(day),"event":InsectLife.spirit_event(str(spirit.species)),"metamorphosed_day":0}
			acquired_insects.append({"species":str(spirit.species),"quality":0,"quantity":1})
			result["spirit"]={"species":str(spirit.species),"name":str(spirit.name)}; result.insect_id=spirit_bug.id
		"museum_donate","museum_donate_insect":
			# 博物馆（2026-11-13）：在馆里佐伯的服务台或这个厅的展柜前，从背包捐一件（鱼、物品），或从捕虫笼捐一只虫（做成标本）；同一种只捐一次。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if not _museum_built(): return _fail("museum_closed")
			var fish_ids: Array=FarmFishing.MAP_IDS; var bug_ids: Array=InsectLife.species().keys()
			var key=""
			if action=="museum_donate":
				var item=str(args.item_id)
				key=Museum.donation_key(item)
				var hall_id=Museum.hall_of(key,fish_ids,bug_ids)
				if hall_id=="" or hall_id=="insect": return _fail("not_museum_item")
				if not _museum_reach(hall_id): return _fail("museum_out_of_reach")
				if s.get("museum",{}).has(key): return _fail("museum_donated")
				if _quantity(item)<1: return _fail("item_required")
				cost={"items":[{"id":item,"quantity":1,"quality_policy":"lowest_first"}]}
			else:
				var uid=str(args.insect_id); var cage: Dictionary=s.get("insect_storage",{}).duplicate(true)
				if not cage.has(uid): return _fail("unknown_insect")
				key=str(cage[uid].bug.species)
				if Museum.hall_of(key,fish_ids,bug_ids)!="insect": return _fail("not_museum_item")
				if not _museum_reach("insect"): return _fail("museum_out_of_reach")
				if s.get("museum",{}).has(key): return _fail("museum_donated")
				cage.erase(uid)
				if cage.is_empty(): s.erase("insect_storage")
				else: s["insect_storage"]=cage
				_cage_over_check(s)
			_museum_record(s,d,key,int(day),result,reward)
			r={"ok":true}
		"rod_gift":
			# 第 2 天起第一次到滨野渔具摊（2026-11-12 开局与玩法解锁，送什么、台词暂定）：滨野庄吉送一根竹竿和 5 个鱼饵，只给一次。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if s.has("rod_gift"): return _fail("rod_gift_received")
			reward={"items":ROD_GIFT.items.map(func(pair): return {"id":pair[0],"quantity":pair[1],"quality":0})}
			s["rod_gift"]=int(day)
			result["items"]=reward.items.duplicate(true)
			result["rod_gift"]={"npc":ROD_GIFT.npc,"text":ROD_GIFT.text}
		"seed_bag_open":
			# 打开家里床边的种子袋（2026-11-12）：只能开一次，开了就收起来。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if not s.has("seed_bag"): return _fail("seed_bag_opened")
			if _area!="home" or HomeLayout.piece_distance(Rect2i(SEED_BAG_TILE,Vector2i.ONE),player_position)>HomeLayout.PIECE_REACH: return _fail("seed_bag_out_of_reach")
			reward={"items":SEED_BAG.map(func(pair): return {"id":pair[0],"quantity":pair[1],"quality":0})}
			s.erase("seed_bag")
			result["items"]=reward.items.duplicate(true)
		"home_drawer_open":
			# 拉开爷爷木桌的抽屉（2026-11-16 用户定，从开场第一晚挪到第 1 天自己拉）：只能拉一次；里面是爷爷的观察笔记（缺页的旧本子，夹着第一张照片）
			# ；奶奶的持家手记一开始就在手账里（第 1 天的便签已经按手记页出），这里只在台词里看到。要先演过开场。
			if not _is_clear_farm(): return _fail("content_unavailable")
			if not s.has("drawer"): return _fail("drawer_opened")
			var ms_d=_main_state(s)
			if not ms_d.seen.has("opening"): return _fail("scene_not_due")
			if _area!="home" or HomeLayout.piece_distance(drawer_spot(s),player_position)>HomeLayout.PIECE_REACH: return _fail("drawer_out_of_reach")
			s.erase("drawer")  # 旧笔记和照片由 _grandparents_after 记
		"evaluation_request","evaluation_claim":
			# 三年生活评价的复评、领存放的纪念品（2026-11-07）：第一次评价以后，到村务所找村长；每档只给一次。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var ms=_main_state(s)
			if ms.evaluation.is_empty(): return _fail("evaluation_not_started")
			if _area!="room_office": return _fail("office_required")
			r=_npc_reachable(d,MainStory.MAYOR)
			if not r.ok: return r
			if action=="evaluation_request":
				var plan=_evaluation_apply(s,d,ms,day)
				if not plan.stored and not plan.items.is_empty(): reward={"items":plan.items}; result["items"]=plan.items.duplicate(true)
				result["evaluation"]={"total":int(plan.result.total),"tier":int(plan.result.tier),"rewards":plan.names,"stored":plan.stored,"categories":plan.result.categories}
			else:
				var kept: Array=ms.evaluation.get("stored",[])
				if kept.is_empty(): return _fail("nothing_stored")
				reward={"items":kept.map(func(id): return {"id":str(id),"quantity":1,"quality":0})}; result["items"]=reward.items.duplicate(true)
				result["evaluation"]={"claimed":kept.map(func(id): return str(Config.DECOR[str(id)].name))}
				ms.evaluation.stored=[]
			s.main_story=ms
		"story_finish":
			# 好感剧情演完（2026-11-07）：只认此刻在这张图该演的那一段；选了哪几个选项一起记下（选项暂不影响好感）。
			if not _is_clear_farm(): return _fail("content_unavailable")
			var event_id=str(args.event_id); var choices=args.choices
			if not choices is Array or choices.size()>32 or not choices.all(func(x): return Ledger._integer(x,0,9)): return _fail("invalid_story_choices")
			if event_id=="" or _story_due(d.clock,d.social)!=event_id: return _fail("story_not_due")
			var story=HeartEvents.event(event_id)
			# 剧情里递过来的东西（2026-11-22 主管定）：按选过的分支收齐，背包放得下就收下，放不下掉在脚边，走近再捡。
			var handed=HeartEvents.given_items(event_id,choices,story_seen,story_partner_matches)
			if not handed.is_empty():
				var items=[]
				for item in handed: items.append({"id":Config.item_id_by_name(str(item)),"quantity":int(handed[item]),"quality":0})
				result["items"]=items.duplicate(true)
				if ledger.preview_resources({},JSON.parse_string(JSON.stringify({"items":items})),_bag_limit(s)).ok: reward={"items":items}
				else:
					s["ground_drops"]=_ground_add(_ground_today(s,int(day)),items,_area,player_position,int(day),int(seq))
					result["dropped"]=true
			r=d.social.see_story(str(story.npc),int(story.heart),HeartEvents.waiting.bind(story.npc,d.social.snapshot().npcs))
			if r.ok: r=d.village.see_story(event_id,day,choices.map(func(x): return int(x)))
			if r.ok: result["story"]={"event_id":event_id,"npc_id":str(story.npc),"name":Village.name_of(str(story.npc)),"heart":int(story.heart),"title":str(story.title)}
		"gift":
			var npc_id=str(args.get("npc_id",""))
			var item=str(args.get("item_id","turnip")); var quality=args.get("quality",0)
			if not _gift_allowed(item) or not Ledger._integer(quality,0,3): return _fail("invalid_gift")
			var reachable=_npc_reachable(d,npc_id)
			if not reachable.ok: return reachable
			# 按主料分的成品（“腌菜（芜菁）”）喜好照“腌菜”认。
			r=d.social.gift(npc_id,Catalog.product_of(item),["normal","silver","gold","purple"][int(quality)])
			if r.ok:
				var dialogue=d.village.dialogue(npc_id,_village_context(d.clock,d.social,true),"gift",Catalog.product_of(item))
				if not dialogue.ok: return dialogue
				result=dialogue.duplicate(true); result.action=action; result.gain=r.gain
				cost={"items":[{"id":item,"quantity":1,"quality":int(quality)}]}
				# 送过的礼物（2026-11-11 主管定：手账记下送过什么、对方哪一档；界面等玩家体验会话出，接口 gift_log）：
				# 只记每样第一次送的日子，档位查看时按现在的喜好表算，喜好表改了也不会过时。
				var gifts_so_far: Dictionary=s.get("gift_log",{}).duplicate(true)
				var to_npc: Dictionary=gifts_so_far.get(npc_id,{})
				if not to_npc.has(item):
					to_npc[item]=int(day); gifts_so_far[npc_id]=to_npc; s.gift_log=gifts_so_far
		"eat":
			var item=args.get("item_id",""); var quality=args.get("quality",0)
			if not item is String or not Config.foods().has(item) or not Ledger._integer(quality,0,3): return _fail("invalid_food")
			var food=Config.foods()[item]; var prior=d.clock.snapshot()
			r=d.clock.eat(food.stamina,food.get("health",-1.0))
			if r.get("error","")=="no_benefit" and Config.dish_foods().has(item) and not Config.dish_foods()[item].buff.is_empty(): r={"ok":true}
			if r.ok and Config.dish_foods().has(item) and not Config.dish_foods()[item].buff.is_empty():
				r=d.production.plan(op,{"action":"eat","id":item,"stamina":int(prior.stamina),"stamina_max":int(prior.max_stamina)},now)
				if r.ok:
					result.buff=Config.dish_foods()[item].buff.duplicate(true)
					r=d.production.load_snapshot(r.candidate)
			if r.ok:
				cost={"items":[{"id":item,"quality":int(quality),"quantity":1}]}
				reward={"stamina":int(d.clock.snapshot().stamina-prior.stamina)}
				if item in Config.TONIC_DISHES and not item in s.get("tonics",[]):
					var eaten: Array=s.get("tonics",[]).duplicate(); eaten.append(item); s["tonics"]=eaten
				result.merge({"item_id":item,"quality":int(quality),"stamina_gain":d.clock.snapshot().stamina-prior.stamina,"health_gain":d.clock.snapshot().hp-prior.hp,"exhausted":d.clock.snapshot().exhausted})
		"craft":
			r=_plan_craft(d,op,args,now)
			if r.ok:
				cost=r.cost; reward=r.reward
				result.crafting={"recipe_id":args.recipe_id,"cost":cost.duplicate(true),"reward":reward.duplicate(true),"quality_policy":"lowest_first"}
				r=d.production.load_snapshot(r.candidate)
		"cook":
			if not _kitchen_open(s,int(day)): return _fail("kitchen_locked")
			var dish=args.get("recipe_id","miso_soup")
			if not dish is String or not Config.production().recipes.has(dish) or Config.production().recipes[dish].kind!="cook": return _fail("unknown_recipe")
			result.cooking={"recipe_id":dish,"reward":Config.production().recipes[dish].reward.duplicate(true)}
			r=d.production.plan(op,{"action":"make","id":dish},now)
			if r.ok: cost=r.cost; reward=r.reward; r=d.production.load_snapshot(r.candidate)
		"fish_start":
			var bait=args.get("bait",false)
			if not bait is bool:return _fail("invalid_bait")
			# 用手里那根竿和它装着的东西（2026-11-12 用户定）：界面传 rod；不传就用身上最好的竿。
			var want={}
			if args.has("rod"):
				if not args.rod is String:return _fail("invalid_fishing_gear")
				want["rod"]=args.rod
			var prepared=_prepare_fishing(d.clock,args.get("site_id","farm_pond"),int(seq),bait,want)
			if not prepared.ok:return prepared
			bait=bool(prepared.get("bait_used",bait))
			var used_rod=str(prepared.get("rod",""))
			var used_bait=str(prepared.get("bait_item","bait"));var used_tackle=str(prepared.get("tackle_item",""))
			var buff=_active_buff(d,now)
			# 钓运护身符（2026-11-11）和烤鱼一类的“收线张力”加在一起。
			var calm=(-float(buff.value) if buff.get("effect","")=="fishing_tension" else 0.0)+float(_charm(s,int(day)).get("fishing",0.0))
			if calm>0.0:
				prepared=FarmFishing.prepare_context(prepared.context.cast_context,_save_id,int(seq),bait,calm,_rod_level(used_rod),3 if _is_clear_farm() else 2,_skill_level(d,"fishing"),_has_talent(d,"steady_hand"),_is_clear_farm(),_has_talent(d,"big_fish"),_has_talent(d,"treasure_seeker"),_is_clear_farm(),FarmFishing.TREASURE_POOL_VERSION if _is_clear_farm() else 1,FarmFishing.TUNING_VERSION,FarmFishing.JUNK_RULE_VERSION if _is_clear_farm() else 0,prepared.context.get("legend_excluded",[]),prepared.context.get("gear",{}),prepared.context.get("fish_pool",1),prepared.context.get("bite",1),prepared.context.get("caught_fish",[]))
				if not prepared.ok:return _fail("fishing_config")
			new_fish=Fishing.new();var sid=prepared.context.session_id
			if not new_fish.configure(prepared.engine_config,FarmFishing.seed_for(_save_id,int(seq)),sid).is_empty():return _fail("fishing_config")
			cost={"stamina":2}
			# 档案 §22 bait saver: half the casts keep the bait.
			var saved=_has_talent(d,"bait_saver") and _wind_roll(_save_id,int(seq),"bait_saver")<0.5
			if _is_clear_farm():
				# 饵、钓具装在竿上（2026-11-12）：从这根竿上扣。真饵一竿一个；毛钩、拟饵小鱼和浮漂钓具一件能用 30 竿（FarmFishing.gear_uses），
				# 用满才少一个。省饵天赋那一竿不耗饵（假饵也不算磨损）。
				var gear_all: Dictionary=s.get("rod_gear",{}).duplicate(true);var mine: Dictionary=gear_all.get(used_rod,{})
				for slot in (["bait"] if bait and not saved else [])+(["tackle"] if used_tackle!="" else []):
					var entry: Dictionary=mine[slot]
					entry.used=int(entry.used)+1
					if int(entry.used)<FarmFishing.gear_uses(str(entry.id)):continue
					entry.used=0
					if slot=="bait" and int(entry.count)>1:entry.count=int(entry.count)-1
					else:mine.erase(slot)
				if mine.is_empty():gear_all.erase(used_rod)
				else:gear_all[used_rod]=mine
				if gear_all.is_empty():s.erase("rod_gear")
				else:s["rod_gear"]=gear_all
			elif bait and not saved:
				cost.items=[{"id":"bait","quantity":1}]
			s.active_fish=sid;s.fishing_state.active=prepared.context.duplicate(true);result.session_id=sid
			result.fishing_context=FarmFishing.presentation(prepared.context,false)
			result.start_context=prepared.context.duplicate(true)
		"fish_free_slot":
			var sid=args.get("session_id","")
			if not sid is String or sid=="" or sid!=s.active_fish or sid!=_fish_capacity_rejected or fishing_session==null or not fishing_session.snapshot().result.get("caught",false):return _fail("fish_recovery_unavailable")
			if not Ledger._integer(args.get("slot_index"),0,state.slots.size()-1) or not args.get("item_id") is String or not Ledger._integer(args.get("quality"),0,3) or not Ledger._integer(args.get("quantity"),1):return _fail("invalid_discard_slot")
			var slot=state.slots[int(args.slot_index)]
			if args.item_id!=slot.id or args.quality!=slot.quality or args.quantity!=slot.quantity:return _fail("stale_discard_slot")
			if Survival.protected_item(slot.id,Config.item(slot.id),Config.survival_items().get(slot.id,{})):return _fail("protected_discard_item")
			var receipt=fishing_session.snapshot().result;var selected=s.fishing_state.active.encounter.species_id
			var preview=ledger.preview_resources({},{"items":FarmFishing.catch_items(s.fishing_state.active,receipt,_save_id)},_bag_limit(s))
			if preview.ok or preview.get("error")!="inventory_full":return _fail("fish_recovery_not_needed")
			discarded_slot={"slot_index":int(args.slot_index),"id":slot.id,"name":Config.item_name(slot.id),"quality":int(slot.quality),"quantity":int(slot.quantity)}
			result.session_id=sid;result.discarded=discarded_slot.duplicate(true)
		"fish_finish":
			var sid=args.get("session_id","")
			if not sid is String or sid=="" or sid!=s.active_fish or fishing_session==null:return _fail("invalid_session")
			var context=s.fishing_state.active
			if not FarmFishing.validate_context(context,_save_id,int(state.committed_seq)) or context.session_id!=sid or fishing_session._id!=sid or Ledger._encode(fishing_session._config).sha256_text()!=context.engine_config_hash:return _fail("fishing_context_mismatch")
			# Do not claim_result(): terminal state must remain retryable after failed bag commit.
			var receipt=fishing_session.snapshot().result
			if receipt.is_empty() or receipt.session_id!=sid:return _fail("session_not_finished")
			if receipt.caught:
				var selected=context.encounter.species_id
				reward={"items":FarmFishing.catch_items(context,receipt,_save_id)}
				# 钓到杂物（2026-11-10 主管定）：不算钓到鱼，不进鱼图鉴，也不算节日钓鱼分。
				if str(context.get("junk",""))=="":
					observation_kind="fish_caught";observation_outcome={"id":selected,"size":int(context.get("size_cm",0)),"perfect":receipt.perfect}
					_festival_fish(s,d.clock,_festival_fish_score(str(selected),int(context.get("size_cm",0))))
			s.active_fish="";s.last_fish=receipt;s.fishing_state.last=context.duplicate(true);s.fishing_state.last_binding=FarmFishing.bind_last(context,receipt,_save_id,int(seq));s.fishing_state.active={}
			result=receipt.duplicate(true);result.action="fish_finish";result.catch_context=context.duplicate(true)
			if reward.get("items",[]).size()>1:
				result["treasure_item"]=reward.items[1].duplicate(true)
				result["treasure_items"]=reward.items.slice(1).duplicate(true)
		"battle_start":
			var uid=str(args.get("insect_id",""))
			r=d.insects.stats(uid)
			if not r.ok: return r
			var bug=d.insects.snapshot().bugs[uid]
			# 用户 2026-11-01: larvae do not battle.
			if _is_clear_farm() and not bug.adult: return _fail("larva_cannot_battle")
			var capability=BattlePassive.resolve(InsectLife.passive_species(bug))
			var actor={"id":uid,"element":bug.element,"stats":r.values,"affection":bug.affection,"passive":capability.passive,"skills":InsectLife.battle_skills(InsectLife.known_skills(bug)) if _is_clear_farm() else []}
			if _is_clear_farm():
				_fighter_traits(actor,uid,str(bug.species))
				_apply_insect_inheritance(actor,bug) # 习性被动和参数（用户 2026-11-09 改定）
				# 打法（用户 2026-11-09 改定）：练过才能选，按熟练度生效。
				if args.has("tactic"):
					var skill=int(s.get("insect_training",{}).get(uid,{}).get("styles",{}).get(str(args.tactic),0))
					if not Config.PLAYSTYLE_NAMES.has(str(args.tactic)) or skill<=0: return _fail("playstyle_untrained")
					actor["tactic"]={"id":str(args.tactic),"skill":float(skill)/100.0}
			if bug.get("shiny",false): actor["shiny"]=true
			# 带着之前的伤上场（用户 2026-11-01）。
			if _is_clear_farm() and bug.has("injuries"):
				# 只带和体型对得上的伤（体型表以后若改，旧伤不会卡住上场）。
				var body=actor.get("body",{"legs":3,"wings":true,"jaws":true}); var hurt={"legs":[],"wings":[],"jaws":[]}
				for key in bug.injuries.get("legs",[]): if int(str(key)[1])<int(body.legs): hurt.legs.append(key)
				if body.wings: hurt.wings=bug.injuries.get("wings",[]).duplicate()
				if body.jaws: hurt.jaws=bug.injuries.get("jaws",[]).duplicate()
				if not (hurt.legs.is_empty() and hurt.wings.is_empty() and hurt.jaws.is_empty()): actor["injuries"]=hurt
			var rival=actor.duplicate(true); rival.id="practice_rival"; rival.affection=0
			# 练习赛（用户 2026-11-01 方案 A）：对手是随机一只等级相近的野虫。
			if _is_clear_farm() and not args.has("trainer_id") and not args.has("npc_id"):
				var wild=_practice_rival(int(bug.level),int(day))
				if not wild.is_empty():
					rival=wild.actor; result["practice"]={"species":wild.species,"level":wild.level}
			if args.has("trainer_id"):
				if not _is_clear_farm(): return _fail("content_unavailable")
				if not _in_bag(d,uid): return _fail("not_in_insect_bag")
				var trainer=str(args.trainer_id); var run=s.get("trainer_run",{})
				var index=int(run.get("index",0)) if run.get("trainer","")==trainer and int(run.get("day",0))==int(day) else 0
				var opponent=_trainer_rival(trainer,index)
				if opponent.is_empty(): return _fail("trainer_config")
				rival=opponent.actor
				# A run continues while the player still has insects that have not fallen to this trainer today.
				var continuing=run.get("trainer","")==trainer and int(run.get("day",0))==int(day)
				var fallen=run.get("fallen",[]).duplicate() if continuing else []
				if uid in fallen: return _fail("insect_fallen")
				var wager=run.get("wager",{}) if continuing and (index>0 or not fallen.is_empty()) else {}
				if args.has("wager_id"):
					# 档案 §15 赌虫: stake one (not legendary, at least two insects); the trainer stakes a random one.
					var bugs=d.insects.snapshot().bugs; var staked=args.wager_id
					if index>0 or not fallen.is_empty(): return _fail("wager_only_at_start")
					if not staked is String or not bugs.has(staked) or bugs[staked].get("legendary",false) or InsectLife.supernatural(str(bugs[staked].species)) or bugs.size()<2: return _fail("wager_not_allowed")
					if int(s.get("trainers_beaten",{}).get(trainer,0))==int(day): return _fail("wager_once_a_day")
					for pair in d.insects.snapshot().pairs.values():
						if staked in [pair.a,pair.b]: return _fail("already_owned_by_box")
					wager={"mine":staked,"theirs":mini(Config.TRAINERS[trainer].team.size()-1,int(floor(_wind_roll(_save_id,int(day),"wager|"+trainer)*Config.TRAINERS[trainer].team.size())))}
				s["trainer_run"]={"trainer":trainer,"index":index,"day":int(day),"fighter":uid}
				if not fallen.is_empty(): s.trainer_run["fallen"]=fallen
				if not wager.is_empty(): s.trainer_run["wager"]=wager; result.trainer_wager=wager.duplicate(true)
				result.trainer={"id":trainer,"index":index,"species":opponent.species,"level":opponent.level,"team_size":Config.TRAINERS[trainer].team.size()}
			if args.has("npc_id"):
				# 村民斗虫（用户 2026-11-01）：每周一次（开打就算用掉）；只能派虫包里合条件的虫；输了换虫，最多出场 count 只。
				if not _is_clear_farm(): return _fail("content_unavailable")
				if args.has("trainer_id"): return _fail("invalid_args")
				var npc=str(args.npc_id)
				if not Config.VILLAGER_DUELS.has(npc): return _fail("unknown_npc")
				if not _unlocked(d,"village_duels"): return _fail("feature_locked")
				var near=_npc_reachable(d,npc)
				if not near.ok: return near
				var week=int((day-1)/7)
				var duel=s.get("duel_run",{}).duplicate(true)
				var going=duel.get("npc","")==npc and int(duel.get("week",-1))==week
				var rule=duel.rule if going else _duel_rule(npc,week)
				if not _in_bag(d,uid): return _fail("not_in_insect_bag")
				if not _duel_fits(bug,rule): return _fail("duel_rule_unmet")
				if not going:
					if int(s.get("duels",{}).get(npc,-1))==week: return _fail("duel_once_a_week")
					duel={"npc":npc,"week":week,"index":0,"rule":rule,"team":_duel_team(d,npc,rule)}
					var weeks=s.get("duels",{}).duplicate(); weeks[npc]=week; s["duels"]=weeks
				if uid in duel.get("fallen",[]): return _fail("insect_fallen")
				var opponent=_duel_actor(duel.team[int(duel.index)],int(Config.VILLAGER_DUELS[npc].tier),"duel|%s|%d|%d" % [npc,week,int(duel.index)])
				if opponent.is_empty(): return _fail("duel_config")
				rival=opponent.actor
				duel.fighter=uid; s["duel_run"]=duel
				result.duel={"npc":npc,"index":int(duel.index),"species":opponent.species,"partner":opponent.partner,"level":opponent.level,"team_size":duel.team.size()}
			if _is_clear_farm():
				# 群居（档案 §14）：队伍里每有一只还能战斗的同伴攻击 +6%。我方数虫包里其余能上场、这一轮还没输过的成虫，对方数排在后面的虫（开发定（用户 2026-11-09 授权））。
				if actor.passive=="colony" and (args.has("trainer_id") or args.has("npc_id")):
					var down=s.get("trainer_run",{}).get("fallen",[]) if args.has("trainer_id") else s.get("duel_run",{}).get("fallen",[])
					var mates=d.insects.snapshot().bugs.keys().filter(func(id): return id!=uid and not id in down and _can_fight(d.insects.snapshot().bugs[id]) and _in_bag(d,id))
					actor["allies"]=mini(12,mates.size())
				if rival.get("passive","")=="colony":
					if result.has("trainer"): rival["allies"]=int(result.trainer.team_size)-int(result.trainer.index)-1
					elif result.has("duel"): rival["allies"]=int(result.duel.team_size)-int(result.duel.index)-1
				# 战后说明里的名字（只用于显示）。
				actor["label"]=_fighter_label(str(bug.get("id","")),str(bug.species))
				var rival_species=str(result.get("trainer",result.get("duel",result.get("practice",{}))).get("species",""))
				rival["label"]=Loc.t("insect.rival",{"name":Loc.insect(str(InsectLife.metadata(rival_species).get("name","")))}) if rival_species!="" else Loc.t("battle.side.theirs")
			# 每场独立的随机种子（由存档、日期和账本版本决定，重放一致）。
			var battle_seed=int(_wind_roll(_save_id,int(day),"battle|%d" % int(ledger.resource_snapshot().revision))*2147483647.0) if _is_clear_farm() else 42
			new_battle=Arena.new(); r=new_battle.configure(actor,rival,_battle_options(_is_clear_farm(),int(day),str(s.get("capture",{}).get("weather","sun"))),battle_seed)
			s.active_battle="battle:"+str(ledger.resource_snapshot().revision); result.session_id=s.active_battle
			if args.has("npc_id"): s.duel_run.battle=s.active_battle
		"battle_finish":
			var sid=str(args.get("session_id",""))
			if sid=="" or sid!=s.active_battle or battle_arena==null: return _fail("invalid_session")
			var receipt=battle_arena.snapshot().result
			if receipt.is_empty(): return _fail("session_not_finished")
			s.active_battle=""; s.last_battle=receipt; result=receipt.duplicate(true); result["action"]="battle_finish"
			# 战后“为什么赢/输”（只读核心统计，不进存档；加速、跳过与正常播放相同）。
			if _is_clear_farm():
				var finished_snap=battle_arena.snapshot()
				result["report"]=Insight.report(finished_snap,0,[str(finished_snap.actors[0].get("label","我方")),str(finished_snap.actors[1].get("label","对手"))],Loc.t)
			var is_duel=_is_clear_farm() and str(s.get("duel_run",{}).get("battle",""))==sid
			# 伤势带出斗虫（用户 2026-11-01）：挑战训练师、斗虫大会时断掉的部位留在虫身上；练习赛不伤虫。
			if _is_clear_farm() and (s.has("trainer_run") or is_duel):
				var fighter=battle_arena.snapshot().actors[0]
				if d.insects.snapshot().bugs.has(str(fighter.id)):
					d.insects.set_injuries(str(fighter.id),fighter.get("injuries",{}))
					if fighter.has("injuries"): result["injuries"]=fighter.injuries.duplicate(true)
			var rival_level=int(Config.TRAINERS[s.trainer_run.trainer].team[int(s.trainer_run.index)][1]) if s.has("trainer_run") and not is_duel else 0
			var run=s.get("trainer_run",{}) if not is_duel else {}
			if is_duel:
				var duel=s.duel_run.duplicate(true); var npc=str(duel.npc); rival_level=int(duel.team[int(duel.index)][1])
				var won=receipt.reason in ["knockout","timeout","conceded"] and d.insects.snapshot().bugs.has(receipt.winner)
				var count=duel.team.size(); var fallen=duel.get("fallen",[]).duplicate()
				var bugs=d.insects.snapshot().bugs
				var spare=bugs.keys().filter(func(id): return id!=str(duel.get("fighter","")) and not id in fallen and _in_bag(d,id) and _duel_fits(bugs[id],duel.rule))
				if won and int(duel.index)+1<count:
					var next={"npc":npc,"week":int(duel.week),"index":int(duel.index)+1,"rule":duel.rule.duplicate(true),"team":duel.team.duplicate(true)}
					if not fallen.is_empty(): next["fallen"]=fallen
					s["duel_run"]=next; result["duel"]={"npc":npc,"won_round":true,"next_index":int(duel.index)+1}
				elif not won and fallen.size()+1<count and not spare.is_empty():
					fallen.append(str(duel.get("fighter","")))
					s["duel_run"]={"npc":npc,"week":int(duel.week),"index":int(duel.index),"rule":duel.rule.duplicate(true),"team":duel.team.duplicate(true),"fallen":fallen}
					result["duel"]={"npc":npc,"lost_round":true,"remaining":mini(count-fallen.size(),spare.size())}
				else:
					s.erase("duel_run")
					result["duel"]={"npc":npc,"beaten":won}
					if won:
						# 奖金与好感（开发定（用户 2026-11-09 授权））。
						var prize=Config.duel_prize(int(Config.VILLAGER_DUELS[npc].tier),count)
						reward={"money":prize}; result.duel.prize=prize
						d.social.gain(npc,20)
						_count_yard_win(s)
			if not run.is_empty():
				var won=receipt.reason in ["knockout","timeout","conceded"] and d.insects.snapshot().bugs.has(receipt.winner)
				var team=Config.TRAINERS[run.trainer].team.size()
				if won and int(run.index)+1<team:
					s["trainer_run"]={"trainer":run.trainer,"index":int(run.index)+1,"day":int(run.day)}
					if run.has("wager"): s.trainer_run["wager"]=run.wager.duplicate(true)
					if run.has("fallen"): s.trainer_run["fallen"]=run.fallen.duplicate()
					result["trainer"]={"id":run.trainer,"won_round":true,"next_index":int(run.index)+1}
				elif not won and d.insects.snapshot().bugs.keys().any(func(id): return id!=str(run.get("fighter","")) and not id in run.get("fallen",[]) and _can_fight(d.insects.snapshot().bugs[id]) and _in_bag(d,id)):
					# 档案 §15: the next insect steps in; the run ends only when every insect has fallen.
					var fallen_now=run.get("fallen",[]).duplicate(); fallen_now.append(str(run.get("fighter","")))
					s["trainer_run"]={"trainer":run.trainer,"index":int(run.index),"day":int(run.day),"fallen":fallen_now}
					if run.has("wager"): s.trainer_run["wager"]=run.wager.duplicate(true)
					result["trainer"]={"id":run.trainer,"lost_round":true,"remaining":d.insects.snapshot().bugs.keys().filter(func(id): return not id in fallen_now and _can_fight(d.insects.snapshot().bugs[id]) and _in_bag(d,id)).size()}
				else:
					s.erase("trainer_run")
					result["trainer"]={"id":run.trainer,"won_round":won,"beaten":won}
					if won:
						var beaten=s.get("trainers_beaten",{}).duplicate(true)
						var trial_done=Config.TRAINERS[run.trainer].has("trial") and beaten.has(run.trainer)
						if int(beaten.get(run.trainer,0))!=int(day) and not trial_done:
							reward={"money":int(Config.TRAINERS[run.trainer].prize)}; result.trainer.prize=int(Config.TRAINERS[run.trainer].prize)
							var trial_items=[]
							# 林虫之坛 blessing: rare eggs come doubled.
							for item in Config.TRAINERS[run.trainer].get("items",{}): trial_items.append({"id":item,"quantity":int(Config.TRAINERS[run.trainer].items[item])*(2 if item=="rare_egg" and _altar_done(s,"forest") else 1),"quality":0})
							if not trial_items.is_empty(): reward["items"]=trial_items; result.items=trial_items.duplicate(true)
						beaten[run.trainer]=int(day); s["trainers_beaten"]=beaten
					if run.has("wager"):
						var mine=str(run.wager.mine)
						if won:
							var entry=Config.TRAINERS[run.trainer].team[int(run.wager.theirs)]
							var species=InsectLife.Catalog.species_id(str(entry[0])); var event="wager|%s|%d|%d" % [run.trainer,int(run.day),int(run.wager.theirs)]
							var prize_bug=InsectLife.generated("trainer|"+run.trainer,species,event)
							prize_bug.level=mini(int(entry[1]),Insects.MAX_LEVEL)
							if d.insects.register(prize_bug).ok:
								s.insect_ecology.origins[prize_bug.id]={"kind":"won","trainer":run.trainer,"species":species,"level":int(entry[1]),"day":int(run.day),"event":event,"metamorphosed_day":0}
								acquired_insects.append({"species":species,"quality":0,"quantity":1})
								result.trainer.won_insect={"id":prize_bug.id,"species":species,"quality":0}
						elif d.insects.snapshot().bugs.has(mine) and d.insects.remove_bug(mine).ok:
							s.insect_ecology.origins.erase(mine); result.trainer.lost_insect=mine
			if battle_match!=null:
				# 对战流程：一对打完，赢的留台、输的后派；比赛结束时结算（用户 2026-11-09 确认）。
				var msnap=battle_arena.snapshot()
				if str(match_info.get("mode","")) in ["trainer","duel","dojo"] and d.insects.snapshot().bugs.has(str(msnap.actors[0].id)):
					d.insects.set_injuries(str(msnap.actors[0].id),msnap.actors[0].get("injuries",{}))
					if msnap.actors[0].has("injuries"): result["injuries"]=msnap.actors[0].injuries.duplicate(true)
				rival_level=int(match_info.get("levels",{}).get(str(msnap.actors[1].id),0))
				var step=battle_match.finish_pair(msnap)
				if not step.ok: return step
				if not step.done and battle_match.turn()==1: battle_match.dispatch(1,battle_match.rival_pick())
				result.match=battle_match.view()
				if step.done:
					var settled=_settle_match(s,d,battle_match.winner()==0,int(day),result.get("report",{}))
					reward=settled.reward; acquired_insects.append_array(settled.acquired); result.merge(settled.fields,true); end_match=true
			if receipt.reason in ["knockout","timeout","conceded"] and d.insects.snapshot().bugs.has(receipt.winner):
				observation_kind="battle_won"
				# 虫子个体战斗经验（开发定（用户 2026-11-09 授权））： 10 + 6 × the rival's level for a trainer round, 5 for practice;
				# 档案 §22 raising: +3% per level.
				var gained=int(round((10+6*rival_level if rival_level>0 else 5)*(1.0+0.03*_skill_level(d,"raising"))*(1.5 if _is_clear_farm() and _altar_done(s,"night") else 1.0)*(1.5 if _is_clear_farm() and _has_talent(d,"mentor") else 1.0)))
				var grown=d.insects.gain_xp(str(receipt.winner),gained)
				if grown.ok: result["insect_xp"]={"id":str(receipt.winner),"gained":gained,"level":int(grown.level),"gained_levels":int(grown.gained_levels)}
		"sleep":
			if args.has("expected_day") and (not Ledger._integer(args.expected_day,1) or args.expected_day!=day): return _fail("day_mismatch")
			# 矿里时间照常走（2026-11-11 主管定）：在矿里撑到半夜累倒，同睡觉一样从矿里出来，下次从第 1 层或到过的休息层下去。
			var rescue_area: String = _area
			var rescue_floor := 0
			var rescue_finder := ""
			if _is_clear_farm() and d.clock.snapshot().get("pending",{}).get("reason","sleep")!="sleep":
				rescue_finder=d.village.rescuer_at(_area,player_position,_village_context(d.clock,d.social),ClearMap.NPC_REACH)
			for cave in ["mine","old_mine"]:
				if s.get(cave) is Dictionary and int(s[cave].get("floor",0))>0:
					rescue_area=cave; rescue_floor=int(s[cave].floor); rescue_finder=""
					var pit=s[cave].duplicate(true); pit.floor=0; pit.broken={}; pit.ladder=false; s[cave]=pit
			# Deposit already paid for hay; only hungry animals consume trough stock.
			var hay_uids=[]
			# 有了自动喂食器（田所澄江的心愿）就不吃槽里的干草。
			var feeder=bool(d.livestock.snapshot().get("feeder",false))
			for uid in d.livestock.snapshot().animals:
				if feeder or hay_uids.size()>=int(s.hay_store): break
				if not d.livestock.snapshot().animals[uid].grazed: hay_uids.append(uid)
			var animals_plan=d.livestock.plan({"action":"settle","hay_uids":hay_uids},day,_livestock_minute(d),_livestock_weather(d),_ranch_mods(d))
			if not animals_plan.ok: return animals_plan
			var expected_hay_cost={} if hay_uids.is_empty() else {"items":[{"id":"hay","quantity":hay_uids.size(),"quality_policy":"lowest_first"}]}
			if Ledger._encode(animals_plan.cost)!=Ledger._encode(expected_hay_cost): return _fail("unexpected_livestock_settlement_cost")
			r=d.livestock.load_snapshot(animals_plan.candidate)
			if not r.ok: return r
			s.hay_store-=hay_uids.size()
			reward=animals_plan.reward
			result.livestock_events=animals_plan.events
			result.hay_consumed=hay_uids.size()
			d.clock.sleep()
			var prepared=d.clock.prepare_day_end(d.clock.snapshot().pending.id)
			if not prepared.ok: return prepared
			var survival=Survival.plan(prepared.request,ledger.resource_snapshot().slots,int(ledger.resource_snapshot().money),Config.items(),Config.survival_items(),_save_id)
			if not survival.ok: return survival
			cost.money=survival.medical_fee; slot_losses=survival.losses
			var old_weather=d.clock.snapshot().weather
			r=d.clock.load_json(prepared.next_save_json)
			if not r.ok: return r
			# 还没长成的果树周围一圈有东西挡着，今夜不长（2026-11-15 照星露谷），第二天早上的结算里提一句。
			var stuck_trees=_fruit_blocked(s,int(day),str(d.clock.calendar().season)) if _is_clear_farm() else []
			var orchard_plan=d.orchard.plan_day(day,d.clock.calendar().season,stuck_trees)
			if not orchard_plan.ok: return orchard_plan
			r=d.orchard.load_snapshot(orchard_plan.candidate)
			if not r.ok: return r
			r=_advance_livestock(d,s)
			if not r.ok: return r
			# 档案 §1 冰雹伤作物，原件没给多少：露天生长中的作物 2% 倒退一天（用户 2026-11-08 定）。
			if _is_clear_farm() and old_weather=="hail":
				var struck=[]
				for plot in d.farm.snapshot().plots: if _wind_roll(_save_id,int(day),"hail|"+str(plot))<HAIL_DAMAGE_CHANCE: struck.append(plot)
				result.hail_damage=d.farm.hail_damage(struck).get("hit",[])
			for step in [d.farm.settle_day(day,d.clock.calendar().season,old_weather in ["rain","storm","snow"],_sprinkled(s),_sheltered(s)),d.capture.settle_day(day),InsectLife.begin_day(d.capture,day+1,d.clock.calendar().season,d.clock.snapshot().weather,InsectLife.CAPTURE_VERSION if _is_clear_farm() else 1),d.insects.advance_day(day),d.social.advance_day(day+1)]:
				if not step.ok: return step
			r=d.village.advance(_village_context(d.clock,d.social))
			if not r.ok: return r
			r=d.production.plan(op,{"action":"sleep"},day*1440+360)
			if not r.ok: return r
			r=d.production.load_snapshot(r.candidate)
			if not r.ok: return r
			r=d.commerce.plan(op,{"action":"next_day"},_context(d))
			if not r.ok: return r
			var shipping_income=int(r.reward.get("money",0))
			reward=_merge_bundle(reward,r.reward); r=d.commerce.load_snapshot(r.candidate)
			var shipped_lines=s.shipping_manifest.lines.duplicate(true)
			var tally=s.get("day_money",{}) if int(s.get("day_money",{}).get("day",0))==int(day) else {}
			s.erase("day_money")
			s.shipping_manifest=Economy.manifest(day+1)
			var difference=int(d.clock.snapshot().stamina)-int(ledger.resource_snapshot().stamina)
			if difference>=0: reward.stamina=difference
			else: cost.stamina=-difference
			result.day=day+1
			if _is_clear_farm():
				var previous := _previous_rescue(s)
				if not previous.is_empty():
					var mail: Dictionary=s.get("mail",{}).duplicate(true)
					if not mail.has("box"): mail.box={}
					if not mail.has("details"): mail.details={}
					mail.box[previous.id]=previous.day
					mail.details[previous.id]=previous.details
					s.mail=mail
			s.last_day_end={"id":prepared.request.id,"day":day,"next_day":day+1,"reason":prepared.request.reason,"medical_fee":survival.medical_fee,"shipping_income":shipping_income,"money_before":int(ledger.resource_snapshot().money),"losses":slot_losses,"requested_loss_count":survival.requested_loss_count,"recovery_fraction":prepared.request.recovery_fraction,"hp":d.clock.snapshot().hp,"stamina":d.clock.snapshot().stamina,"home_position":_home_position()}
			if _is_clear_farm(): s.last_day_end.merge({"shipped":shipped_lines,"earned":int(tally.get("earned",0)),"spent":int(tally.get("spent",0))},true)
			if _is_clear_farm() and not stuck_trees.is_empty(): s.last_day_end["orchard_blocked"]=stuck_trees.map(func(uid): return str(s.orchard.trees[uid].species))
			if _is_clear_farm():
				if not guide_marks_next.is_empty(): _apply_guide_marks(s,int(day))
				_mail_savings(s,int(ledger.resource_snapshot().money),int(day))
				_mail_savings(s,int(ledger.resource_snapshot().money)+shipping_income-int(survival.medical_fee),int(day))
				if s.has("trader"):
					var old_cal={"season":["spring","summer","autumn","winter"][((int(day)-1)/28)%4],"day":(int(day)-1)%28+1}
					var next_cal=d.clock.calendar()
					var tadv=BoatTraderDomain.on_day_advance(BoatTraderConfig.all(),s.trader,int(day),str(old_weather),_festival_id(old_cal,int(day)),int(day)+1,str(d.clock.snapshot().weather),_festival_id(next_cal,int(day)+1))
					if tadv.state.is_empty(): s.erase("trader")
					else: s["trader"]=tadv.state
					if int(tadv.refund_money)>0:
						reward=_merge_bundle(reward,{"money":int(tadv.refund_money)})
						result["trader_expired"]=tadv.expired.duplicate(true)
				var accident := {}
				if prepared.request.reason!="sleep":
					s.last_day_end["origin"]={"area":rescue_area,"floor":rescue_floor,"finder":rescue_finder}
					accident=_rescue_details(s.last_day_end)
				r=_deliver_mail(s,d,day+1,accident)
				if not r.ok: return r
			result.last_day_end=s.last_day_end.duplicate(true)
			progress_plan=d.progression.plan_sleep(s.progression,int(seq),{"day":day},{"day":day+1})
			if not progress_plan.ok: return progress_plan
		_ : return _fail("unknown_action")
	if not r.get("ok",false): return r
	if r.has("costs"):
		cost={"stamina":r.costs.get("stamina",0),"items":[]}
		for id in r.costs.get("items",{}): cost.items.append({"id":id,"quantity":r.costs.items[id]})
		if r.costs.get("water",0)>0: cost.items.append({"id":"water","quantity":r.costs.water})
	if action in ["till","water","restore_soil","clear_obstacle","tree_chop","fish_start","capture"]:
		var buff=_active_buff(d,now)
		if buff.get("effect","")=="tool_stamina": cost.stamina=maxi(0,int(cost.get("stamina",0))+int(buff.value))
	if action in ["till","water"] and _has_talent(d,"diligent"): cost.stamina=maxi(0,int(cost.get("stamina",0))-1)
	# 蓄力范围、镰刀扇形里的格子（swing_area）不另扣体力：这一下的体力由 tool_swing 按档扣过了，镰刀不耗体力（2026-11-12，暂定）。
	if _area_swing and action in ["till","water","clear_obstacle","harvest","debris_hit"]: cost.stamina=0
	if action in ["till","sow"]: observation_kind=action
	# 档案 §14: tilling (4%) and cutting grass (2%, user 2026-11-12; was 15%) on the farm can turn up an insect directly.
	var stone_find=action=="stone_flip" and r.get("ok",false); var puddle_find=action=="puddle_scoop" and r.get("ok",false); var honey_find=action=="honey_collect" and r.get("ok",false); var shake_find=action=="tree_shake" and r.get("ok",false); var bush_find=action=="bush_search" and r.get("ok",false); var catch_find=action=="investigate_catch" and r.get("ok",false); var lamp_find=action=="lamp_catch" and r.get("ok",false); var leaves_find=action=="leaves_search" and r.get("ok",false)
	var spot_find=action in ["shallow_search","log_roll","hollow_peek","trap_collect"] and r.get("ok",false)
	if _is_clear_farm() and r.get("ok",false) and (stone_find or puddle_find or honey_find or shake_find or bush_find or catch_find or lamp_find or leaves_find or spot_find or (_area==World.FARM and (action=="till" or (action=="clear_obstacle" and str(args.get("tool_id",""))==SICKLE and result.clearing.cleared and result.clearing.kind in SICKLE_FIND_KINDS)))):
		var evening=d.clock.calendar().season=="summer" and int(d.clock.snapshot().minute)>=1080
		var method=_search_method(action,d) if spot_find else "leaves" if leaves_find else "lamp" if lamp_find else str(_investigation.get("method","")) if catch_find else "stone" if stone_find else ("bush_night" if int(d.clock.snapshot().minute)>=InsectLife.NIGHT_MINUTE else "bush") if bush_find else "puddle_v2" if puddle_find else "honey" if honey_find else ("tree_evening" if evening else "tree") if shake_find else "hoe" if action=="till" else "grass"; var plot=str(result.spot_id) if spot_find else str(args.pile_id) if leaves_find else "%s|%s|%d" % [s.lamps[str(args.lamp_id)].area,str(args.lamp_id),int(args.slot)] if lamp_find else str(_investigation.get("target","")) if catch_find else str(args.stone_id) if stone_find else str(args.bush_id) if bush_find else str(args.puddle_id) if puddle_find else str(args.tree_key) if honey_find or shake_find else str(args.plot_id)
		var found=_found_species(method,ClearMap.stone_area(plot) if method=="stone" else ClearMap.bush_area(plot) if method in ["bush","bush_night"] else ClearMap.puddle_area(plot) if puddle_find else plot.get_slice("|",0) if honey_find or shake_find or lamp_find or leaves_find or spot_find or (catch_find and method in ["leaves","log","hollow","hollow_night"]) else "farm",int(day),plot,d)
		if catch_find: _investigation={}
		if found!="" and lamp_find:
			# Net at the star rate +15% (+5% per net level).
			var lamp_chance=minf(1.0,float(InsectLife.STAR_CATCH.get(str(int(InsectLife.metadata(found).get("stars",1))),0.36))+0.15+0.05*_tool_level(d,"net"))
			if _wind_roll(_save_id,int(day),"lamp_catch|"+plot)>=lamp_chance: result.escaped=found; found=""
		elif found!="" and (stone_find or bush_find or leaves_find or action in ["log_roll","hollow_peek"]) and args.get("careful",true)==false:
			# 挪得太快，虫被惊跑了（用户 2026-11-09：近景里要慢慢挪）。
			result.scared=found; found=""
		elif found!="" and (stone_find or bush_find or leaves_find or action in ["log_roll","hollow_peek","clear_obstacle"]):
			# Revealed but not yet caught: the player clicks it within the window (investigate_catch).
			_investigation={"method":method,"target":plot,"species":found,"day":int(day),"elapsed":0.0}
			result.revealed={"species":found,"name":str(InsectLife.metadata(found).get("name","")),"window":INVESTIGATION_WINDOW}
			found=""
		if found!="" and shake_find:
			# It drops for 5 s: the net catches it at the star rate +20% (+5% per net level).
			var stars=str(int(InsectLife.metadata(found).get("stars",1)))
			var chance=minf(1.0,float(InsectLife.STAR_CATCH.get(stars,0.36))+0.2+0.05*_tool_level(d,"net"))
			if _quantity("net")<1 or _wind_roll(_save_id,int(day),"shake_catch|"+plot)>=chance: result.escaped=found; found=""
		if found!="":
			var bug=InsectLife.generated(_save_id,found,InsectLife.found_event(method,int(day),plot))
			if not bug.is_empty() and d.insects.register(bug).ok:
				s.insect_ecology.origins[bug.id]=InsectLife.found_origin(method,found,int(day),plot,_find_talents(d,method))
				_veteran_levels(d,bug)
				acquired_insects.append({"species":bug.species,"quality":0,"quantity":1})
				result.insect_id=bug.id; result.found_insect={"species":bug.species,"method":method,"event_id":InsectLife.found_event(method,int(day),plot)}
				observation_kind="insect_caught"; observation_outcome={"id":bug.species,"size":int(bug.get("length",0))}
	# 工具打掉的东西先落地（2026-11-14 照星露谷，用户同意）：这条命令的物品奖励不进背包，记成地上的掉落物，
	# 人走近由界面发 drops_pick 捡起（数量、品质、结算规则不变，只是先落地再捡）。用手捡的（贝壳、采集点、风吹落的）照旧直接进背包。
	# 果树的果子照星露谷摇下来（2026-11-23 用户：“点一下这果树，这果树上面的果子要掉下来”）：一个果子一条掉落，散在树脚一圈，
	# 编号 f 开头（界面画成从树冠落下），人走近吸进背包；数量、品质、被雷劈成木炭的规则不变。
	if _is_clear_farm() and drops_to_ground and action=="tree_harvest" and not reward.get("items",[]).is_empty():
		var tree=ledger.domain_field(NS,"orchard",{}).get("trees",{}).get(str(args.get("tree_id","")),{})
		var foot=ClearMap.orchard_center(str(tree.plot))+Vector2(0,6) if tree.has("plot") else player_position
		s["ground_drops"]=_fruit_drops(_ground_today(s,int(day)),reward.items,foot,int(day),int(seq))
		result["dropped"]=true
		reward=reward.duplicate(); reward.erase("items")
	if _is_clear_farm() and drops_to_ground and _tool_drop(action,args) and not reward.get("items",[]).is_empty():
		var origin=_drop_origin(action,args)
		s["ground_drops"]=_ground_add(_ground_today(s,int(day)),reward.items,str(origin[0]),origin[1],int(day),int(seq))
		result["dropped"]=true
		reward=reward.duplicate(); reward.erase("items")
	if action=="water" and not r.get("already_watered",false): observation_kind="water"
	if action=="feed": observation_kind="insect_feed"
	if observation_kind!="":
		progress_plan=d.progression.plan_observation(s.progression,int(seq),observation_kind,observation_outcome,{"day":day})
		if not progress_plan.ok: return progress_plan
	if _is_clear_farm() and progress_plan.has("view") and progress_plan.view.get("xp",{})!=d.progression_view.get("xp",{}):
		for skill in progress_plan.view.xp:
			for level in range(_skill_level(d,skill)+1,_skill_level({"progression_view":progress_plan.view},skill)+1):
				_mail_mark(s,"skills","%s:%d" % [skill,level],int(day))
	if not progress_plan.is_empty():
		s.progression=progress_plan.candidate
		cost=_merge_bundle(cost,progress_plan.cost); reward=_merge_bundle(reward,progress_plan.reward)
		if action=="quest_claim": result.reward=progress_plan.reward.duplicate(true)
	# 当天收支（用户 2026-11-02 取消绘日记，改为参考星露谷的睡前结算）：白天每条命令的金钱进出都记下，睡觉时连同出货明细一起结算。
	if _is_clear_farm() and action!="sleep" and (int(reward.get("money",0))>0 or int(cost.get("money",0))>0):
		var tally=s.get("day_money",{})
		if int(tally.get("day",0))!=int(day): tally={"day":int(day),"earned":0,"spent":0}
		_mail_savings(s,int(state.money),int(day))
		_mail_savings(s,int(state.money)+int(reward.get("money",0))-int(cost.get("money",0)),int(day))
		tally.earned=int(tally.earned)+int(reward.get("money",0)); tally.spent=int(tally.spent)+int(cost.get("money",0)); s["day_money"]=tally
	if action!="sleep" and cost.get("stamina",0)>0:
		if not d.clock.spend_stamina(cost.stamina).ok: return _fail("clock_stamina")
	if _is_clear_farm(): _grandparents_after(s,d,action,args,result,op,now,int(day),observation_kind,not acquired_insects.is_empty())
	var after_slots=state.slots
	if not reward.get("items",[]).is_empty():
		var preview=ledger.preview_resources(JSON.parse_string(JSON.stringify(cost)),JSON.parse_string(JSON.stringify(reward)),_bag_limit(s))
		if not preview.ok:
			if action=="fish_finish" and preview.get("error")=="inventory_full":_fish_capacity_rejected=s.active_fish if s.active_fish!="" else result.session_id
			return preview
		after_slots=preview.slots
	if _is_clear_farm() and not acquired_insects.is_empty():
		# 斗虫虫包（用户 2026-11-01）：第一次得到虫子时送 3 格小虫包。2026-11-13 起正常是领捕虫网时榊怜司当面送（见面礼 ahu_welcome），
		# 这里只剩兜底：没领网先捉到虫（或旧档）才会走到；
		# 虫包有空位时，新来的成虫自动放进去。
		if not d.insects.snapshot().has("bag") and d.insects.bag_resize(int(Config.INSECT_BAGS.small.slots)).ok: result["insect_bag_gift"]=int(Config.INSECT_BAGS.small.slots)
		# 招表重配（2026-11-12）：存档里还按旧招表写着的招，过夜时照新表写回（读出来时已经按新表算，见 InsectLife.current_skills）。
		for id in d.insects.snapshot().bugs:
			var old_bug: Dictionary=d.insects.snapshot().bugs[id]
			if InsectLife.skills_outdated(old_bug): d.insects.set_skills(str(id),InsectLife.current_skills(old_bug))
		for id in d.insects.snapshot().bugs:
			if id in bugs_before: continue
			if d.insects.snapshot().bugs[id].adult: d.insects.bag_put(str(id))
			# 升级学招（用户 2026-11-09）：新得到的虫按等级写好明确的招表，之后升级二选一学。
			var newcomer: Dictionary=d.insects.snapshot().bugs[id]
			if not newcomer.has("parts") and newcomer.skills.is_empty(): d.insects.set_skills(str(id),InsectLife.skills_for(str(newcomer.species),int(newcomer.level)))
			# 异色（概率开发定（用户 2026-11-09 授权））：新得到的虫有小概率颜色不同；融合出来的不算。
			# 繁殖生的按父母算（用户 2026-11-09：一只异色 10%、两只 25%）。
			var shiny_chance=Config.SHINY_CHANCE
			var born_of: Dictionary=s.insect_ecology.origins.get(id,{})
			if born_of.get("kind","")=="bred": shiny_chance=Insects.breed_shiny_chance(d.insects.snapshot().bugs.get(str(born_of.parents[0]),{}),d.insects.snapshot().bugs.get(str(born_of.parents[1]),{}),Config.SHINY_CHANCE)
			if action!="insect_fuse" and _wind_roll(_save_id,day,"shiny|"+str(id))<shiny_chance:
				d.insects.set_shiny(str(id)); result["shiny"]=str(id)
	# 虫箱（2026-11-12）：发过捉虫套件的存档，这条命令新来的虫（捉到的、孵出的、送的、赢来的）一律先进捕虫笼；
	# 笼子满了还来，照样放进去、标记超出，界面当场让玩家选放走一只（放走之前捉不了新虫）。
	# 2026-11-13 主管定笼子满了怎么办：拿网捉的照旧进笼、标记超出、当场选放走一只；锄地挖出、野外碰到的（来历 found）笼满就放走；
	# 比赛赢来、换来、送的、孵出的这类“给你的”，笼满时直接送进家里有空位的虫箱（先挑住对的），都满了先放在家门口的临时虫笼（insect_porch）。
	if _cage_mode(s):
		_route_newcomers(s,d,bugs_before,int(day),result)
		# 2026-11-13 修：养蛊、供奉、换虫、押虫输掉这些把虫移走的地方没从虫箱名单里删，统一在这里清掉（存档里每只活动的虫正好住一个箱子）。
		_box_prune(s,d.insects.snapshot().bugs)
	# 虫箱容量（2026-11-11）：这条命令让虫箱超过上限时，把这条命令新进来的虫（最后进来的先）放进仓库，直到不超。
	elif _is_clear_farm() and d.insects.snapshot().bugs.size()>insect_box_cap:
		var storage: Dictionary=s.get("insect_storage",{}).duplicate(true); var moved=[]
		var newcomers=d.insects.snapshot().bugs.keys().filter(func(id): return not id in bugs_before)
		while not newcomers.is_empty() and d.insects.snapshot().bugs.size()>insect_box_cap:
			var last=str(newcomers.pop_back())
			if _store_insect(s,d,storage,last,int(day)).ok: moved.append(last)
		if not moved.is_empty(): s["insect_storage"]=storage; result["insect_stored"]=moved
	# 取的名字（2026-11-16）：虫没了，名字跟着清掉，表里只留还在的虫。只在会让虫离开的命令和过夜时做（别的命令不用多拷一遍虫的数据）；
	# 这里没列到的离开方式，过一夜也就清了。虫的编号不会重复使用，晚一点清不会让名字落到别的虫身上。
	if s.has("insect_names") and action in InsectNames.PRUNE_AFTER: s["insect_names"]=InsectNames.pruned(s.insect_names,_insect_alive(s,d))
	var gains=acquisition.plan(s.acquisition_history,state.slots,after_slots,acquired_insects,_save_id,seq)
	if not gains.ok:return gains
	var quiet=acquisition.observe(gains.candidate,[],silently_known_species)
	if not quiet.ok:return quiet
	s.acquisition_history=quiet.candidate
	if not gains.events.is_empty():
		# 同一条命令里交出去又作为谢礼拿回来的同种物品（如森田哲夫 1 心交木材 20、谢礼木材 100）：获得记录按净增算（+80），
		# 把交出的数量记进结果，核对（含读档重核）先从谢礼里减掉再比。2026-11-09 整年自动试玩查出，原来这 12 个心愿完成不了。
		var spent=_spent_also_received(cost,reward)
		if not spent.is_empty(): result["acquisition_spent"]=spent
		result["acquisitions"]=[]
		for event in gains.events:result.acquisitions.append(_acquisition_event(event))
		if not acquisition.valid_events(result.acquisitions,s.acquisition_history,_save_id,int(seq)) or not _acquisition_source_matches(result,_save_id,acquisition,int(seq),s.fishing_state):return _fail("invalid_acquisition_outcome")
	if _is_clear_farm():
		_festival_record_crafted(s,action,reward)
		_festival_record_harvested(s,action,reward,int(day))
	_sync_stamina_cap(s,d,result)
	# 到下面提交前这段只用 int()/str() 读值，提交时整份 s 会转文本读回一遍，这里不必先转一遍。
	s=_save_domains(d,s,false)
	if _is_clear_farm(): s["layout"]=Layout.store(s.get("layout",[]),after_slots)
	# 在家里床边睡的（2026-11-09），醒来还在床边；在家门口睡的照旧在门口醒。
	var wake_inside = action=="sleep" and _is_clear_farm() and _area in ["home",HomeLayout.UPSTAIRS]
	s.position=_home_position() if action=="sleep" and not wake_inside else [player_position.x,player_position.y]
	if _is_clear_farm(): s.area=World.FARM if action=="sleep" and not wake_inside else _area; s.visited=_visited_list()
	if _is_clear_farm():
		if action=="animal_buy": _mail_mark(s,"milestones","first_animal",int(day))
		if action=="upgrade_house": _mail_mark(s,"milestones","house_%d" % int(d.production.snapshot().house),int(day))
		_track_achievements(s,d,action,result,observation_kind)
		if action=="main_story_finish" and args.get("scene_id")=="opening":
			r=_deliver_mail(s,d,int(day),{},"seed_bag")
			if not r.ok: return r
	# 界面攒着的引导标记并进这一次提交（2026-11-13 卡顿修复：原来每条标记单独提交一次命令，新手期做一件事要提交两遍）。
	if action!="guide_mark" and not guide_marks_next.is_empty(): _apply_guide_marks(s,int(day))
	s.commands[op]={"fingerprint":fingerprint,"result":result}
	_trim_history(s,int(seq)-SessionLedger.WINDOW)
	# 展品锁定（2026-11-10 主管定照原件）：丰收祭、冬展交了的那一份到散场前不能被任何命令用掉（卖、做菜、送人、出货都算）。
	if _is_clear_farm() and not cost.get("items",[]).is_empty():
		var held=_festival_exhibit_held(s,d.clock)
		if not held.is_empty():
			var left=ledger.preview_resources(JSON.parse_string(JSON.stringify(cost)),JSON.parse_string(JSON.stringify(reward)),_bag_limit(s))
			if left.ok:
				var kept=0
				for slot in left.slots:
					if str(slot.id)==str(held.item_id) and int(slot.quality)==int(held.quality): kept+=int(slot.quantity)
				if kept<1: return _fail("exhibit_locked")
	# 2026-11-07 卡顿修复：候选账本照原样复制（原来转成文本再整份读回校验，十几毫秒）。
	# 要交“腌菜”这类成品的，换成背包里实际有的那几样（2026-11-11 加工成品按主料定价）。
	cost=_family_costs(cost,ledger.resource_snapshot().slots)
	# 2026-11-15：候选和这一版共用状态、不再整份深拷贝（提交都是另建候选整份换上，失败时这一版原样不动；见 SessionLedger.shared）。
	var candidate=ledger.shared()
	var light_used=false
	if action=="sleep":
		r=candidate.commit_day_end(candidate.resource_snapshot().revision,int(seq),JSON.parse_string(JSON.stringify(cost)),JSON.parse_string(JSON.stringify(reward)),JSON.parse_string(JSON.stringify({NS:s})),slot_losses)
	elif action=="fish_free_slot":
		r=candidate.commit_fishing_discard(candidate.resource_snapshot().revision,int(seq),JSON.parse_string(JSON.stringify({NS:s})),discarded_slot)
	else:
		# 2026-11-14 卡顿修复：存档数据是纯 JSON 时逐值规整一遍（取值和整份转文本读回一样，只是整数保留为整数，
		# 和推进时间、读档后账本里的样子相同），账本直接接过、不再整份校验规整；点号写出的 StringName 键、值换成字符串（2026-11-15），
		# 有别的类型（Vector2、整数键等）才照原来整份转文本读回。
		var payload_domains=_light_payload(s)
		if is_same(payload_domains,Ledger._BAD):
			r=candidate.commit_sequence(candidate.resource_snapshot().revision,int(seq),JSON.parse_string(JSON.stringify(cost)),JSON.parse_string(JSON.stringify(reward)),JSON.parse_string(JSON.stringify({NS:s})),true)
		else:
			# 白天轻量记账（2026-11-14 卡顿第一档）：收据指纹用这条命令的指纹，整份合法性和容量在写盘前查（_write_save）。
			r=candidate.commit_sequence_light(candidate.resource_snapshot().revision,int(seq),JSON.parse_string(JSON.stringify(cost)),JSON.parse_string(JSON.stringify(reward)),payload_domains,fingerprint)
			light_used=r.ok
	if not r.ok: return r
	if candidate.resource_snapshot().money>Economy.Rules.LIMIT-int(s.commerce.pending): return _fail("wallet_pending_overflow")
	if action=="sleep":
		var held_elapsed=_elapsed
		_elapsed=0
		r=_write_save(candidate,autosave_path,null if wake_inside else _home_vector())
		if not r.ok:
			_elapsed=held_elapsed
			return r
	ledger=candidate
	# 轻量记账提交的这一版，存档数据整份都是规整过的（见 _light_payload）；别的提交（睡觉、钓鱼丢格子、整份转文本读回）不知道。
	_canon={"ledger":ledger.get_instance_id(),"unknown":{}} if light_used else {}
	if action!="guide_mark": guide_marks_next=[]
	# 2026-11-07 卡顿修复：存档里的各域就是从 d 存回去的，命令成功后把 d（换上新的进度视图）记到新账本名下，
	# 紧接着的重建视图、推进时间、下一条命令都直接用；睡觉（整天结算）、钓鱼、斗虫会另起会话，不复用。
	if not action in TICK_NO_REUSE:
		if progress_plan.get("view") is Dictionary: d.progression_view=progress_plan.view
		_tick_domains={"ledger":ledger.get_instance_id(),"d":d}
	if action=="sleep" and not wake_inside: player_position=_home_vector(); _area=World.FARM
	if new_fish!=null: fishing_session=new_fish;_fish_capacity_rejected=""
	if new_battle!=null: battle_arena=new_battle
	if new_match!=null: battle_match=new_match; match_info=new_match_info
	if end_match: battle_match=null; match_info={}
	if action=="fish_finish" or (action=="activity_discard" and s.active_fish==""): fishing_session=null;_fish_capacity_rejected=""
	if action in ["battle_finish","match_concede"] or (action=="activity_discard" and s.active_battle==""): battle_arena=null
	return {"ok":true,"applied_now":true,"request_seq":seq,"save_id":_save_id,"result":_public_result(result),"session_id":result.get("session_id",""),"insect_id":result.get("insect_id",""),"tree_id":result.get("tree_id",""),"animal_id":result.get("animal_id",""),"instance_id":result.get("instance_id","")}
func _capture_projection(capture,clock) -> Dictionary:
	# 只读、取值都经 int()/str()，不必规整复制一份（2026-11-14 卡顿修复）。
	var state=capture.peek(); var current=clock.snapshot(); var minute=int(floor(_village_precise_minute(clock)))
	var result={"points":[],"remaining":0}; var resources=ledger.resource_snapshot()
	var buff=_buff_at(_sfield("production").buff,(int(current.day)-1)*1440+minute)
	var stamina_cost=maxi(0,1+(int(buff.value) if buff.get("effect","")=="tool_stamina" else 0))
	# 2026-11-07 卡顿修复：原来为查这个天赋整份重建全部的域（几十毫秒），改成读这一版的进度视图。
	if _is_clear_farm() and _progress_view_now().get("talents",{}).values().has("light_hand"): stamina_cost=0
	var busy=fishing_session!=null or battle_arena!=null
	var has_net=false
	for slot in resources.slots:
		if slot.id=="net": has_net=true; break
	var sites=InsectLife.sites(InsectLife.CAPTURE_VERSION)
	var fled=_sfield("fled_points",{}) if _is_clear_farm() else {}
	var fled_today: Array=fled.get("used",[]) if int(fled.get("day",0))==int(current.day) else []
	for id in sites:
		# 迁移那天（捕虫配置还是第 3 版）没有第 4 版新加的点。
		if not state.points.has(id): continue
		var map_id=state.points[id].map
		var time_open=capture._matches(state.rules.net,minute,"net",map_id)
		var candidates=false
		for entry in state.rules.net.pool:
			if capture._matches(entry,minute,"net",map_id): candidates=true; break
		if _is_clear_farm() and ClearMap.capture_retired(id): continue
		var site=sites[id]; var active=state.active.has(id); var used=int(state.used.get(id,0))
		var at=ClearMap.capture_spot(id) if _is_clear_farm() else Vector2(site.position[0],site.position[1])
		var nearby=player_position.distance_to(at)<=(ClearMap.CAPTURE_REACH if _is_clear_farm() else float(site.reach)) and (not _is_clear_farm() or ClearMap.capture_area(id)==_area)
		var reason=""
		if state.settled or not current.pending.is_empty(): reason="day_end_pending"
		elif not active: reason="capture_not_generated"
		elif not time_open: reason="capture_hours"
		elif not candidates: reason="capture_no_species"
		elif used>=1: reason="daily_limit"
		elif id in fled_today: reason="insect_fled"
		var available=reason==""
		if available:
			result.remaining+=1
			if not nearby: reason="capture_out_of_reach"
			elif not has_net: reason="capture_net_required"
			elif resources.stamina<stamina_cost: reason="clock_stamina"
			elif busy: reason="session_active"
		# 幼虫位显示它的成虫（用户 2026-11-09 去掉幼虫）。
		var roaming=InsectLife.adult_form(InsectLife.roaming_species(int(state.seed),int(current.day),id,state.rules,state.points,str(state.weather))) if active and used==0 and candidates and not id in fled_today else ""
		# 稀有虫条件不够（用户 2026-11-09）：这只虫今天不出来，点上没虫。
		if roaming!="" and not _rare_ok(roaming,"net",id,int(current.day),minute,str(state.weather)):
			roaming=""
			if available: available=false; result.remaining-=1
			if reason=="" or reason in ["capture_out_of_reach","capture_net_required","clock_stamina","session_active"]: reason="rare_condition"
		result.points.append({"species":roaming,"species_name":str(InsectLife.metadata(roaming).get("name","")) if roaming!="" else "","id":id,"name":site.name,"position":[at.x,at.y],"area":ClearMap.capture_area(id) if _is_clear_farm() else "","active":active,"used":used,"available":available,"nearby":nearby,"can_capture":reason=="","blocked_reason":reason})
	return result
func _quantity_at(id: String, quality: int) -> int:
	var n=0
	for slot in ledger.resource_snapshot().slots:
		if slot.id==id and int(slot.quality)==quality: n+=int(slot.quantity)
	return n
## 背包里有多少个；按主料分的成品（腌菜、果酒、果酱、刨冰、熏鱼、鱼干）问原成品时任何主料的都算（2026-11-11）。
func _quantity(id: String) -> int:
	var n=0
	var family: Array=Catalog.made_family(id)
	for slot in ledger.slots_ref():
		if slot.id==id or (family.size()>1 and slot.id in family): n+=int(slot.quantity)
	return n
## 要交“腌菜”这类成品（没指定品质、最低品质先扣的）时，换成背包里实际有的那几样：先扣便宜的、同价先扣品质低的；
## 不够就原样留着（照旧报材料不足）。指定了品质的（出货、当面卖、送礼、存箱子）是玩家自己挑的那一堆，不动。
func _family_costs(cost: Dictionary, slots: Array) -> Dictionary:
	if not cost.get("items") is Array or not cost.items.any(func(e): return e is Dictionary and e.has("quality_policy") and Catalog.has_made_family(str(e.get("id","")))): return cost
	var out=cost.duplicate(true); var items=[]
	var prices=Catalog.items()
	for entry in out.items:
		if not entry is Dictionary or not entry.has("quality_policy") or not Catalog.has_made_family(str(entry.get("id",""))):
			items.append(entry); continue
		var family: Array=Catalog.made_family(str(entry.id)); var stacks=[]
		for slot in slots:
			if slot.id in family: stacks.append(slot)
		stacks.sort_custom(func(a,b):
			var pa=int(prices[a.id].price); var pb=int(prices[b.id].price)
			if pa!=pb: return pa<pb
			if int(a.quality)!=int(b.quality): return int(a.quality)<int(b.quality)
			return str(a.id)<str(b.id))
		var need=int(entry.quantity); var picked=[]
		for slot in stacks:
			if need<=0: break
			var take=mini(need,int(slot.quantity))
			picked.append({"id":str(slot.id),"quantity":take,"quality":int(slot.quality)}); need-=take
		if need>0: items.append(entry)
		else: items.append_array(picked)
	out.items=items
	return out
## 牧场视图（动物、宠物、干草等；2026-11-12 从 view() 里抽出来，冷路径和时钟刻度的轻量路径共用）。
func _livestock_view(s: Dictionary, d: Dictionary) -> Dictionary:
	var animals=[]
	var animal_names=Config.animal_names(); var livestock_cfg=Config.livestock()
	for id in s.livestock.animals:
		var entry=s.livestock.animals[id].duplicate(true); entry.id=id; entry.name=animal_names[entry.species]
		entry.product=livestock_cfg.species[entry.species].product; entry.tool=livestock_cfg.species[entry.species].tool
		entry["tool_owned"]=entry.tool=="" or _quantity_at(entry.tool,0)>0
		# 几天出一次产物的（羊）：还要吃饱几天才出（2026-11-11）。
		var every=int(livestock_cfg.species[entry.species].get("every",1))
		entry["every"]=every
		entry["wait"]=0 if entry.ready or every<=1 else every-int(entry.get("since",0))
		animals.append(entry)
	var out={"animals":animals,"grazing":s.livestock.grazing,"hay":int(s.hay_store),"capacity":d.livestock.capacity(),"pet":s.livestock.pet.duplicate(true),"sheep":s.livestock.get("sheep",false),"feeder":s.livestock.get("feeder",false),"love":s.livestock.get("love",false)}
	if not out.pet.is_empty(): out.pet.indoors=_livestock_weather(d) in Livestock.UNSAFE
	return out
## 时钟刻度的轻量路径（2026-11-12 卡顿排查）：每过游戏内 10 分钟 advance_time 换一份新账本（只换了时钟和牧场两块），
## 原来视图缓存整个作废、整份重算约 28 毫秒。现在这条路径只重算随时间变的那几项，没变的大块（背包、地块、虫子……）沿用上一份视图。
## 只在“上一份视图属于刻度前的账本、同一天、没有挂着的日结”时走；别的情况（命令提交过、换天、读档）仍走完整重算。
## 测试 clear_farm_view_cost 逐刻度核对“轻量视图 = 完整重算的视图”。
var _view_tick_source := -1
var _view_tick_target := -1
var _view_tick_day := -1
## 轻量视图分两半做（界面在刻度后分两帧取，每帧不超过预算）：前半 _view_tick_begin 算时钟、牧场、村民、商店，存在 _view_part 里；
## 后半 _view_tick_finish 接着算点位、天气特效、钓鱼，合成完整视图。后半必须接在同一份账本上，账本变了（有命令提交）就放弃前半，走别的路径。
var _view_part := {}
var _view_part_ledger := -1
var _view_part_s := {}
var _view_part_d := {}
var _view_part_c := {}
func _view_tick_ready() -> bool:
	return ledger!=null and _view_tick_target==ledger.get_instance_id() and _view_ledger_id==_view_tick_source and not _view_cache.is_empty()
## 给界面用：时钟刻度后先做前半（不返回视图）。条件不满足就什么都不做，之后 view() 照常处理。
func view_tick_begin() -> void:
	if _view_part_ledger==-1 or ledger==null or _view_part_ledger!=ledger.get_instance_id():
		if _view_tick_ready(): _view_tick_begin()
func _view_for_tick() -> Dictionary:
	if _view_part_ledger!=ledger.get_instance_id() and not _view_tick_begin(): return {}
	return _view_tick_finish()
func _view_tick_begin() -> bool:
	_view_part_ledger=-1
	var s=_state_ro(); var d=_domains_for_tick()
	if not d.ok: return false
	var c=d.clock.snapshot()
	if int(c.day)!=_view_tick_day or not c.pending.is_empty(): return false
	# 村民投影和实时村民缓存照完整路径的写法用现成的领域对象（live_characters() 在新账本上要把村民、社交、捕虫、采集整套重新还原，约 25～40 毫秒）。
	var projected=_characters_projection(d.village,d.clock,d.social)
	if not projected.ok: return false
	_live_village_ledger_id=ledger.get_instance_id()
	_live_village_cache={"village":d.village,"clock":d.clock,"social":d.social,"capture":d.capture}
	var characters=_live_rows(projected.characters,d.village,_village_context(d.clock,d.social,true))
	var v=_view_cache.duplicate(false)
	v.minute=int(c.minute); v.season=d.clock.calendar().season; v.weather=c.weather; v.hp=c.hp; v.max_hp=c.max_hp; v.max_stamina=c.max_stamina
	v.exhausted=c.exhausted; v.movement_multiplier=d.clock.movement_multiplier()
	v.calendar=d.clock.calendar(); v.forecast=d.clock.forecast()
	v.livestock=_livestock_view(s,d)
	v.player_position=player_position; v.area=_area; v.outfit=World.outfit_in(_area)
	v.characters=characters
	v.merchants=_merchant_view(_live_village_cache.clock)
	v.shipping=_view_cache.shipping.duplicate(); v.shipping.available=_site_near("shipping_bin")
	_view_part=v; _view_part_s=s; _view_part_d=d; _view_part_c=c
	_view_part_ledger=ledger.get_instance_id()
	return true
func _view_tick_finish() -> Dictionary:
	var v=_view_part; var s=_view_part_s; var d=_view_part_d; var c=_view_part_c
	_view_part_ledger=-1; _view_part={}; _view_part_s={}; _view_part_d={}; _view_part_c={}
	var capture_view=_capture_projection(_live_village_cache.capture,_live_village_cache.clock)
	v.capture_points=capture_view.points; v.capture_sources_remaining=capture_view.remaining
	if _is_clear_farm():
		v.lightning=_lightning_projection(s,_live_village_cache.clock)
		v.wild=_wild_view(s,int(_live_village_cache.clock.snapshot().day))
		v.lamps=_lamp_projection(s,d,int(c.day),int(c.minute))
		v.bushes=_bush_projection(s,int(c.day),d,int(c.minute))
		v.honey_trees=_honey_projection(s,int(c.day),int(c.minute))
		v.puddles=_puddle_projection(s,d.clock,int(c.day))
		v.wind_drops=_wind_projection(s,d.clock)
		# 料理增益的剩余分钟随时间减少、到点消失（和完整路径同一写法；漏了它 cooking 测试才发现）
		var now_abs=(int(c.day)-1)*1440+int(c.minute)
		var buff_now=_active_buff(d,now_abs)
		if not buff_now.is_empty(): buff_now.remaining=int(buff_now.end)-now_abs
		v.buff=buff_now
	v.pet_treasures=_pet_treasure_projection(s,d.clock)
	v.fishing={} if fishing_session==null else fishing_session.snapshot()
	v.fishing_context=_fishing_presentation(_fishing_private_cache)
	v.fishing_recovery=_fishing_recovery()
	v.fishing_sites=_fishing_sites_view(_live_village_cache.clock)
	v.battle={} if battle_arena==null else battle_arena.snapshot()
	_view_cache=v
	_view_ledger_id=ledger.get_instance_id()
	_view_tick_target=-1
	return v.duplicate(false)
## 时钟上的日子和分钟（不取视图；界面在时钟刻度后判断有没有换天、先把顶栏时间更新）。
## 2026-11-13 性能：界面每帧都调这个读几点几分。原来走 _domains_for_tick，玩家每做一个动作账本换代后要把全部域重建一遍
## （约 95 毫秒，动作后下一帧“卡一下”）。现在只读时钟那一项，按账本代缓存。
var _clock_dm_ledger := -1
var _clock_dm := [0,0]
## 只要第几天、几点、哪一季时用它（2026-11-13 卡顿修复：原来进门、节日状态各取一整份界面数据，每次十几到二十几毫秒）。
func _light_clock() -> Dictionary:
	var dm=clock_day_minute()
	return {"day":int(dm[0]),"minute":int(dm[1]),"season":["spring","summer","autumn","winter"][int((maxi(1,int(dm[0]))-1)/28)%4]}
func clock_day_minute() -> Array:
	if ledger==null: return [0,0]
	var id=ledger.get_instance_id()
	if int(_tick_domains.get("ledger",-1))==id:
		var c=_tick_domains.d.clock.snapshot()
		return [int(c.day),int(c.minute)]
	if _clock_dm_ledger==id: return _clock_dm
	var raw=ledger.domain_field(NS,"clock")
	var parsed=JSON.parse_string(raw) if raw is String else null
	if not parsed is Dictionary or not parsed.get("state") is Dictionary:
		var d=_domains_for_tick()
		if not d.ok: return [0,0]
		var c2=d.clock.snapshot()
		return [int(c2.day),int(c2.minute)]
	_clock_dm_ledger=id
	_clock_dm=[int(parsed.state.get("day",0)),int(parsed.state.get("minute",0))]
	return _clock_dm
## 视图里的田块一项（view() 和 plots_view() 共用）。
func _plots_projection(s: Dictionary, d: Dictionary, c: Dictionary) -> Array:
	var plots=[]; var food_items=Economy.items_readonly()
	var sprinkled_today=_sprinkled(s) if _is_clear_farm() else []
	var spouse_help=_spouse_watered(s)!="" if _is_clear_farm() else false
	var mutation_crops=Config.crops(); var mutation_fertilizers=Config.fertilizers(); var mutations={}
	for id in s.farm.plots:
		var entry=s.farm.plots[id].duplicate(true); entry.id=id; entry.stage=d.farm.stage(id); entry.cultivated=entry.tilled
		var weather_watered=c.weather in ["rain","storm","snow"]; var sprinkled=sprinkled_today.has(id)
		entry.watering_coverage={"manual":entry.watered,"weather":weather_watered,"sprinkler":sprinkled,"covered_today":entry.watered or weather_watered or sprinkled,"source":"manual" if entry.watered else "weather" if weather_watered else (("spouse" if spouse_help else "sprinkler") if sprinkled else "none"),"weather_kind":c.weather}
		entry.mutation={}
		if entry.crop!="":
			if not mutations.has(entry.crop): mutations[entry.crop]={}
			if not mutations[entry.crop].has(entry.fertilizer):
				mutations[entry.crop][entry.fertilizer]=_mutation_info(entry.crop,entry.fertilizer,mutation_crops,mutation_fertilizers,food_items)
			entry.mutation=mutations[entry.crop][entry.fertilizer].duplicate(true)
		plots.append(entry)
	return plots

## 锄地、浇水打中那一帧界面只要田块（2026-11-14 卡顿第一档）：只算视图里的田块一项，其余界面数据由 view_split_begin
## 和时钟刻度那套分帧（view_tick_begin → view()）在后面几帧补上。返回 [] 表示取不到（界面就照常整份同步）。
func plots_view() -> Array:
	if ledger==null or int(_tick_domains.get("ledger",-1))!=ledger.get_instance_id(): return []
	var d: Dictionary=_tick_domains.d
	return _plots_projection(_state_ro(),d,d.clock.snapshot())

## 分帧同步的第一步（2026-11-14 卡顿第一档）：按新账本重建视图，但随时间、位置变的那些段（村民、商店、捕虫点、采集点、
## 钓点、雷击、野树、灯、草丛、蜜、水洼、风、宠物寻宝）先沿用上一份，紧接着由时钟刻度那套分帧（_view_tick_begin/_finish）
## 重算，所以不会留下旧值。条件和时钟刻度一样：同一天、没有待结算的过夜；不满足就返回 false，界面照常整份同步。
var _view_skip_world := false
var _view_old := {}
func view_split_begin() -> bool:
	if ledger==null or _view_cache.is_empty() or _view_ledger_id==ledger.get_instance_id(): return false
	if int(_tick_domains.get("ledger",-1))!=ledger.get_instance_id(): return false
	var c=_tick_domains.d.clock.snapshot()
	if int(c.day)!=int(_view_cache.get("day",-1)) or not c.pending.is_empty(): return false
	_view_old=_view_cache; _view_skip_world=true
	view()
	_view_skip_world=false; _view_old={}
	if _view_ledger_id!=ledger.get_instance_id(): return false
	_view_tick_source=ledger.get_instance_id(); _view_tick_target=ledger.get_instance_id(); _view_tick_day=int(c.day)
	return true

func view() -> Dictionary:
	if ledger==null: return {}
	if _view_tick_ready():
		var light=_view_for_tick()
		if not light.is_empty(): return light
	if _view_ledger_id==ledger.get_instance_id() and not _view_cache.is_empty():
		var cached=_view_cache.duplicate(true)
		cached.player_position=player_position
		cached.area=_area
		cached.outfit=World.outfit_in(_area)
		cached.characters=live_characters()
		cached.merchants=_merchant_view(_live_village_cache.clock)
		cached.shipping.available=_site_near("shipping_bin")
		var capture_view=_capture_projection(_live_village_cache.capture,_live_village_cache.clock)
		cached.capture_points=capture_view.points; cached.capture_sources_remaining=capture_view.remaining
		if _is_clear_farm(): cached.lightning=_lightning_projection(_state_ro(),_live_village_cache.clock)
		if _is_clear_farm(): cached.wild=_wild_view(_state_ro(),int(_live_village_cache.clock.snapshot().day))
		cached.fishing={} if fishing_session==null else fishing_session.snapshot()
		cached.fishing_context=_fishing_presentation(_fishing_private_cache)
		cached.fishing_recovery=_fishing_recovery()
		cached.fishing_sites=_fishing_sites_view(_live_village_cache.clock)
		cached.battle={} if battle_arena==null else battle_arena.snapshot()
		return cached
	var s=_state_ro(); var d=_domains_for_tick()
	if not d.ok: return {}
	var c=d.clock.snapshot(); var l=ledger.resource_snapshot()
	var foods=[]
	# 2026-11-07 卡顿修复：配置表在循环外只取一次（原来每一轮都重建一整张表）。
	var food_table=Config.foods(); var food_items=Economy.items_readonly()
	for id in food_table:
		var food=food_table[id]
		foods.append({"id":id,"name":food_items[id].name,"stamina":food.stamina,"health":food.get("health",float(food.stamina)/2.0),"provisional":food.provisional})
	var inventory=[]; var plots=[]; var insects=[]; var trees=[]; var orchard_sites=[]
	for slot in l.slots:
		var entry=slot.duplicate(true); entry.name=food_items[slot.id].name; entry.content_id=Economy.item_metadata(slot.id).get("content_id"); inventory.append(entry)
	plots=_plots_projection(s,d,c)
	for id in s.insects.bugs:
		var entry=s.insects.bugs[id].duplicate(true); var source=InsectLife.metadata(entry.species)
		entry.name=source.get("name",entry.species); entry.content_id=source.get("content_id")
		entry.nickname=InsectNames.of(s.get("insect_names",{}),str(id)); entry.name_asked=InsectNames.asked(s.get("insect_names",{}),str(id))
		var capability=_bug_passive(entry)
		entry.passive_source_name=capability.passive_source_name; entry.passive_effect_implemented=capability.passive_effect_implemented
		# 习性被动的叫法和效果（界面显示，用户 2026-11-09 改定）。
		entry.training=s.get("insect_training",{}).get(id,{}).get("styles",{}).duplicate(); entry.trained_today=int(s.get("insect_training",{}).get(id,{}).get("day",0))==int(c.day)
		entry.passive_kind=capability.passive
		entry.flight_tier=InsectLife.flight_tier(entry)
		entry.passive_p=capability.get("passive_p",-1.0); entry.passive_t=capability.get("passive_t",-1.0)
		entry.passive_name=str(capability.passive_name); entry.passive_text=Insight.passive_text(str(capability.passive),float(capability.get("passive_p",-1.0)),float(capability.get("passive_t",-1.0)))
		entry.fed_today=int(entry.last_feed)==int(s.insects.day); entry.stats=d.insects.stats(id).get("values",{})
		entry.origin=s.insect_ecology.origins[id].kind
		entry.in_bag=id in s.insects.get("bag",{}).get("ids",[])
		if _is_clear_farm():
			entry.mark_names=entry.get("marks",[]).map(func(m): return str(Config.INSECT_MARKS.get(m,[m])[0]))
			# 血统（用户 2026-11-09）：连续繁殖到第 5 代起叫「名门」，只是名号。
			if Insects.generation_of(entry)>=Insects.PEDIGREE_GENERATION: entry.mark_names.append("名门")
		entry["skill_names"]=InsectLife.known_skills(entry)
		entry["learn_options"]=InsectLife.learn_options(entry)
		entry["diet"]=InsectLife.diet_of(entry)
		insects.append(entry)
	var orchard_table=Config.orchard()
	for id in s.orchard.trees:
		var entry=s.orchard.trees[id].duplicate(true); entry.id=id
		entry.name=food_items[entry.species+"_sapling"].name.trim_suffix("苗")
		entry.growth_days=orchard_table[entry.species].growth_days
		entry.mature=entry.growth>=entry.growth_days; entry.harvestable=entry.fruit>0
		trees.append(entry)
	for id in Config.orchard_plots():
		var site={"id":id,"tree_id":"","occupied":false}
		for tree in trees:
			if tree.plot==id: site.tree_id=tree.id; site.occupied=true
		orchard_sites.append(site)
	var livestock_view=_livestock_view(s,d)
	var fertilizers=[]
	var fertilizer_table=Config.fertilizer_items(); var fertilizer_defs=Config.fertilizers()
	for id in fertilizer_table:
		var item=fertilizer_table[id]; var definition=fertilizer_defs[id]
		fertilizers.append({"id":id,"item_id":item,"name":food_items[item].name,"quantity":_quantity(item),"obtainable":id in ["normal","harvest"] or (id in ["strange","advanced"] and _is_clear_farm()),"mutation_chance":definition.mutation_chance,"bonus_chance":definition.bonus_chance})
	var characters=_characters_projection(d.village,d.clock,d.social) if not _view_skip_world else {"ok":true,"characters":_view_old.get("characters",[])}
	if not characters.ok: return {}
	if not _view_skip_world: characters.characters=_live_rows(characters.characters,d.village,_village_context(d.clock,d.social,true))
	_live_village_ledger_id=ledger.get_instance_id()
	_live_village_cache={"village":d.village,"clock":d.clock,"social":d.social,"capture":d.capture}
	var social={}
	for id in Village.ids(): social[id]=d.social.status(id)
	_view_ledger_id=ledger.get_instance_id()
	_view_cache={"day":int(c.day),"minute":int(c.minute),"season":d.clock.calendar().season,"weather":c.weather,"money":l.money,"stamina":l.stamina,"hp":c.hp,"max_hp":c.max_hp,"max_stamina":c.max_stamina,"exhausted":c.exhausted,"movement_multiplier":d.clock.movement_multiplier(),"foods":foods,"last_day_end":_day_report_view(s.last_day_end),"inventory":inventory,"fertilizers":fertilizers,"plots":plots,"trees":trees,"orchard_plots":orchard_sites,"livestock":livestock_view,"insects":insects,"capture_sources_remaining":0,"social":social,"characters":characters.characters,"player_position":player_position,"fishing":{} if fishing_session==null else fishing_session.snapshot(),"battle":{} if battle_arena==null else battle_arena.snapshot(),"last_fish":s.last_fish.duplicate(true),"last_battle":s.last_battle.duplicate(true),"active_fish":s.active_fish,"active_battle":s.active_battle,"save_id":_save_id,"next_request_seq":l.committed_seq+1,"compacted_through":l.compacted_through,"progression":_progression_view(d.progression_view)}
	# 虫箱仓库（2026-11-11）：仓库里的虫只列名字等几样，不逐只算属性和招表；insect_box 给界面显示“虫箱几只 / 上限、仓库几只”。
	var stored_rows=[]
	for id in s.get("insect_storage",{}):
		var kept: Dictionary=s.insect_storage[id]; var kept_meta=InsectLife.metadata(str(kept.bug.species))
		stored_rows.append({"id":id,"nickname":InsectNames.of(s.get("insect_names",{}),str(id)),"name_asked":InsectNames.asked(s.get("insect_names",{}),str(id)),"species":str(kept.bug.species),"name":str(kept_meta.get("name",kept.bug.species)),"content_id":kept_meta.get("content_id"),"level":int(kept.bug.level),"stars":int(kept.bug.get("stars",0)),"shiny":bool(kept.bug.get("shiny",false)),"stored_day":int(kept.day)})
	_view_cache.insect_storage=stored_rows
	_view_cache.insect_box={"count":insects.size(),"capacity":insect_box_cap,"stored":stored_rows.size()}
	# 虫箱和捕虫笼（2026-11-12）：每只虫住哪个箱子、住得对不对、有没有伤；箱子列表；笼子（就是上面的 insect_storage）。
	for entry in insects:
		entry["injured"]=entry.get("injuries",{}) is Dictionary and entry.get("injuries",{}).values().any(func(v): return v is Array and not v.is_empty())
		# 旧档带来（2026-11-13）：超自然虫改成只能请出之前，旧存档里按普通来历得到的那几只照收、保留，界面标“旧档带来”。
		entry["legacy_spirit"]=InsectLife.supernatural(str(entry.get("species",""))) and str(s.get("insect_ecology",{}).get("origins",{}).get(str(entry.id),{}).get("kind",""))!="spirit"
	if _cage_mode(s):
		var box_rows=[]
		for id in s.get("insect_boxes",{}):
			var box: Dictionary=s.insect_boxes[id]
			box_rows.append({"id":str(id),"kind":str(box.kind),"tier":str(box.tier),"name":InsectBoxes.box_name(str(box.kind),str(box.tier)),"area":str(box.area),"group":str(box.area),
				"pos":box.pos.duplicate(),"capacity":InsectBoxes.capacity(str(box.tier)),"insect_ids":box.ids.duplicate()})
		for entry in insects:
			var home_box=_box_of(s,str(entry.id))
			entry["box_id"]=home_box
			entry["box_fit"]=home_box!="" and _box_fits(s,d,home_box,str(entry.id))
		_view_cache.insect_boxes=box_rows
		_view_cache.insect_cage={"kind":str(s.insect_cage.kind),"name":str(InsectBoxes.CAGES[str(s.insect_cage.kind)].name),"capacity":_cage_cap(s),"count":stored_rows.size(),"over":bool(s.insect_cage.get("over",false)),"porch":s.get("insect_porch",{}).size()}
	if _is_clear_farm(): _view_cache.museum={"donated":s.get("museum",{}).duplicate(),"total":_museum_total(),"built":_museum_built()}
	var capture_view=_capture_projection(d.capture,d.clock) if not _view_skip_world else {"points":_view_old.get("capture_points",[]),"remaining":_view_old.get("capture_sources_remaining",0)}
	_view_cache.capture_points=capture_view.points; _view_cache.capture_sources_remaining=capture_view.remaining
	_view_cache.stones=_stone_projection(s,int(c.day)) if _is_clear_farm() else []
	_view_cache.leaf_piles=_leaf_projection(s,int(c.day)) if _is_clear_farm() else []
	_view_cache.search_spots=_spot_projection(s,int(c.day)) if _is_clear_farm() else []
	_view_cache.board=_board_projection(d.progression_view,int(c.day),d.livestock) if _is_clear_farm() else []
	_view_cache.gates=s.get("gates",[]).duplicate() if _is_clear_farm() else []
	# 固定大障碍（2026-11-16）：打开过的编号、打了一半的血量
	_view_cache.big_cleared=s.get("big_obstacles",{}).get("cleared",{}).keys() if _is_clear_farm() else []
	_view_cache.big_damage=s.get("big_obstacles",{}).get("damage",{}).duplicate() if _is_clear_farm() else {}
	_view_cache.big_chests=s.get("big_obstacles",{}).get("chests",{}).keys() if _is_clear_farm() else []
	_view_cache.wish_unlocks={}
	for key in Config.WISH_UNLOCKS: _view_cache.wish_unlocks[key]=_wish_unlocked(d,key)
	_view_cache.wish_appointments=s.get("wish_appointments",{}).duplicate(true) if _is_clear_farm() else {}
	_view_cache.pet_fetch=_pet_fetch_today(d,s,int(c.day)) if _is_clear_farm() else {}
	_view_cache.altars=_altar_projection(s) if _is_clear_farm() else []
	_view_cache.errand=_errand_projection(s,d,int(c.day)) if _is_clear_farm() else {}  # 11-18 座位核对合并时误删，补回（矿洞测试 test_errands 发现）
	if _is_clear_farm(): _view_cache.bag=_bag_projection(s,l.slots)
	_view_cache.insect_bag=s.insects.get("bag",{}).duplicate(true) if _is_clear_farm() else {}
	# 融合图鉴（用户 2026-11-09）：合出过的组合，按第一次的日子排。
	var combos: Array=[]
	var fusion_records := _fusion_book(s)
	for combo in fusion_records: combos.append({"main":combo.get_slice("|",0),"other":combo.get_slice("|",1),"main_name":str(InsectLife.metadata(combo.get_slice("|",0)).get("name","")),"other_name":str(InsectLife.metadata(combo.get_slice("|",1)).get("name","")),"day":fusion_records[combo].day,"best":fusion_records[combo].best})
	combos.sort_custom(func(x,y): return x.day<y.day)
	_view_cache.fusion_book=combos
	# 含虫碎块（用户 2026-11-09）：对着光看得出是哪种虫的哪一块；按物种列出凑齐了几块。
	var shelf=[]
	for name in InsectLife.ANCIENT_PIECES:
		var species=InsectLife.ancient_id(name); var set=InsectLife.amber_set(species); var have={}
		for key in set: have[key.get_slice("|",1)]=int(s.get("amber_pieces",{}).get(key,0))
		if have.values().any(func(n): return n>0) or s.get("specimens",{}).has(species): shelf.append({"species":species,"name":name,"fossil":bool(InsectLife.ANCIENT_PIECES[name].fossil),"parts":have,"complete":have.values().all(func(n): return n>0),"specimens":int(s.get("specimens",{}).get(species,0))})
	_view_cache.amber_pieces=shelf
	_view_cache.decor=s.get("decor",{}).duplicate(true)
	_view_cache.furniture_on=s.get("furniture_on",{}).duplicate(true)  # 家具开关（2026-11-16）
	_view_cache.train_gear=_home_gear(s) # 家里能练哪些打法（锻炼器材）
	_view_cache.spouse_room=_spouse_room(s)
	# 今天戴着的护身符（2026-11-11）。
	_view_cache.charm=str(s.get("charm",{}).get("id","")) if int(s.get("charm",{}).get("day",0))==int(c.day) else ""
	_view_cache.home_storage=s.get("chests",{}).get(HomeLayout.STORAGE,[]).duplicate(true) # 家里储物箱里的东西（2026-11-11）
	_view_cache.ground_drops=_ground_today(s,int(c.day)) if _is_clear_farm() else []
	_view_cache.accepted_wishes=s.get("mail",{}).get("accepted",{}).duplicate()
	_view_cache.seed_bag=s.has("seed_bag") # 家里床边的种子袋还没打开（2026-11-12）
	_view_cache.drawer=s.has("drawer") # 爷爷木桌的抽屉还没拉开（2026-11-16）
	# 每天补的杂物（2026-11-13）：{"图|x|y": {kind, art}}，草茬 {"图|x|y": 割的那天}（界面画）。
	if _is_clear_farm():
		var dnow=_debris_now(s,_view_day(s),true)
		_view_cache.debris=dnow.spots; _view_cache.debris_stubble=dnow.stubble.merged(dnow.get("pasture_stubble",{}))
	_view_cache.pet_pack={"stacks":s.get("pet_pack",[]).duplicate(true),"slots":_pet_pack_slots(s.livestock.pet) if not s.livestock.pet.is_empty() else 0}
	if not _view_cache.insect_bag.is_empty(): _view_cache.insect_bag.slots=int(_view_cache.insect_bag.slots)
	_view_cache.lamps=_view_old.get("lamps") if _view_skip_world else (_lamp_projection(s,d,int(c.day),int(c.minute)) if _is_clear_farm() else [])
	_view_cache.bushes=_view_old.get("bushes") if _view_skip_world else (_bush_projection(s,int(c.day),d,int(c.minute)) if _is_clear_farm() else [])
	_view_cache.honey_trees=_view_old.get("honey_trees") if _view_skip_world else (_honey_projection(s,int(c.day),int(c.minute)) if _is_clear_farm() else [])
	_view_cache.traps=_trap_projection(s,int(c.day)) if _is_clear_farm() else []
	_view_cache.puddles=_view_old.get("puddles") if _view_skip_world else (_puddle_projection(s,d.clock,int(c.day)) if _is_clear_farm() else [])
	_view_cache.forage_points=_forage_projection(s.orchard,str(_view_cache.season),s,d,int(c.day)) if _is_clear_farm() else []
	_view_cache.lightning=_view_old.get("lightning") if _view_skip_world else (_lightning_projection(s,d.clock) if _is_clear_farm() else {})
	_view_cache.wild=_view_old.get("wild") if _view_skip_world else (_wild_view(s,int(d.clock.snapshot().day)) if _is_clear_farm() else {})
	_view_cache.wind_drops=_view_old.get("wind_drops") if _view_skip_world else (_wind_projection(s,d.clock) if _is_clear_farm() else [])
	_view_cache.pet_treasures=_view_old.get("pet_treasures") if _view_skip_world else (_pet_treasure_projection(s,d.clock))
	_view_cache.pet_reach=_pet_reach(s)
	_view_cache.machines=_machine_projection(s,int(c.day),2 if _has_talent(d,"quick_brood") else 3) if _is_clear_farm() else []
	_view_cache.barn_old=_barn_old(s)
	_view_cache.greenhouse={"repaired":s.has("greenhouse"),"rect":[ClearMap.GREENHOUSE_RECT.position.x,ClearMap.GREENHOUSE_RECT.position.y,ClearMap.GREENHOUSE_RECT.size.x,ClearMap.GREENHOUSE_RECT.size.y]} if _is_clear_farm() else {}
	# 2026-11-14 卡顿修复：虫子规则运行中不变，只取一次（原来每次深拷贝整份虫子配置约 1 毫秒；返回前整份视图会再复制）。
	if _insect_tuning_ro.is_empty(): _insect_tuning_ro=InsectLife.configuration().tuning
	_view_cache.insect_policy=_insect_tuning_ro
	# 2026-11-09：堆肥改用堆肥箱做，开局就会合成的肥料是草木灰（木材 3 → 5 份）。
	var ash=Config.item_id_by_name("草木灰"); var recipe=Config.production_readonly().recipes[ash]
	_view_cache.craft_recipes=[{"id":ash,"name":"草木灰","cost":d.production.ledger_bundle(recipe.cost,true),"reward":d.production.ledger_bundle(recipe.reward,false),"source_line":0,"quote_required":true,"quality_policy":"lowest_first"}]
	_view_cache.calendar=d.clock.calendar(); _view_cache.forecast=d.clock.forecast(); _view_cache.weekday_name=Config.WEEKDAY_NAMES[int(d.clock.calendar().weekday)]
	_view_cache.crop_choices=_crop_choices(d.clock.calendar().season,l.slots)
	_view_cache.insect_foods=_feed_choices(l.slots) if _is_clear_farm() else _insect_food_choices(l.slots)
	_view_cache.merchants=_view_old.get("merchants") if _view_skip_world else (_merchant_view(d.clock))
	_view_cache.shipping=_shipping_view(s)
	_view_cache.migration=s.migration.duplicate(true)
	_fishing_private_cache=s.fishing_state.active.duplicate(true)
	_view_cache.fishing_context=_fishing_presentation(_fishing_private_cache)
	_view_cache.fishing_recovery=_fishing_recovery()
	_view_cache.last_fish_context=FarmFishing.presentation(s.fishing_state.last,s.last_fish.get("caught",false))
	_view_cache.fishing_sites=_view_old.get("fishing_sites") if _view_skip_world else (_fishing_sites_view(d.clock))
	if _is_clear_farm():
		_view_cache.area=_area
		_view_cache.outfit=World.outfit_in(_area)  # 在汤屋浴池一侧裹浴巾（2026-11-16），只看所在的图
		_view_cache.tool_levels=d.production.snapshot().tools.duplicate(true)
		# 钓竿不再是铁匠铺的等级：按身上最好的竿算（2026-11-11）；背包里挑饵、挑钓具用 fishing_gear。
		_view_cache.tool_levels["rod"]=_rod_level()
		_view_cache.fishing_gear=_fishing_gear_view()
		var kitchen_state=d.production.snapshot()
		if _is_clear_farm(): World.set_home_level(int(kitchen_state.house))
		_view_cache.kitchen={"house":int(kitchen_state.house),"cookware":kitchen_state.kitchen.duplicate(),"learned":kitchen_state.learned.duplicate(),"open":_kitchen_open(s,int(c.day))}
		var buff_now=_active_buff(d,(int(c.day)-1)*1440+int(c.minute))
		if not buff_now.is_empty(): buff_now.remaining=int(buff_now.end)-((int(c.day)-1)*1440+int(c.minute))
		_view_cache.buff=buff_now
		_view_cache.water_capacity=_water_capacity(d)
		_view_cache.cleared=s.clearing.cleared.duplicate(true)
		_view_cache.obstacle_damage=s.clearing.damage.duplicate(true)
		_view_cache.farm_stumps=s.get("farm_stumps",{}).duplicate()  # 开局的树砍倒留的树桩（2026-11-14）
		_view_cache.fruit_stumps=s.get("fruit_stumps",{}).duplicate(true)  # 果树砍倒留的树桩（2026-11-15）
	if _view_skip_world: return {}
	return _view_cache.duplicate(true)
## Food buff still running at this absolute minute, as {effect, value, minutes, food, end}.
func _active_buff(d: Dictionary, now: int) -> Dictionary:
	return _buff_at(d.production.snapshot().buff,now)
func _buff_at(buff: Dictionary, now: int) -> Dictionary:
	if buff.is_empty() or int(buff.end)<=now or not Config.dish_foods().has(buff.food): return {}
	var out=Config.dish_foods()[buff.food].buff.duplicate(true)
	out.food=buff.food; out.end=int(buff.end)
	return out
func _tool_level(d: Dictionary, tool: String) -> int:
	return int(d.production.snapshot().tools.get(tool,0))
## 心愿谢礼开放的东西（Config.WISH_UNLOCKS，2026-11-09 开发定）：对应村民那颗心的心愿完成了没有。
func _wish_unlocked(d: Dictionary, key: String) -> bool:
	var row: Array=Config.WISH_UNLOCKS.get(key,[])
	if row.is_empty() or not _is_clear_farm(): return false
	var st: Dictionary=d.social.status(str(row[0]))
	return bool(st.get("ok",false)) and st.get("npc",{}).get("wishes",[]).any(func(w): return int(w)==int(row[1]))
# 档案 §11：清透农场水壶容量随等级增长；旧档已有超额水保留到消耗。
func _water_capacity(d: Dictionary) -> int:
	# 用户 2026-11-16 定五级（照星露谷）：普通、铜、铁、金、铂 20、35、50、70、90。
	return [20,35,50,70,90][clampi(_tool_level(d,"watering_can"),0,4)] if _is_clear_farm() else 24
func _empty_clearing() -> Dictionary: return {"cleared":{},"damage":{}}
func _cleared(s: Dictionary) -> Dictionary:
	return s.clearing.cleared if _is_clear_farm() and s.get("clearing") is Dictionary else {}
# Cleared set for the live ledger; rebuilt only when a commit replaces the ledger.
var _cleared_cache={}
var _cleared_ledger_id=0
# 清开的关卡（World.GATES），同上按账本记住。
var _gates_cache=[]
var _gates_ledger_id=0
func _current_gates() -> Array:
	if ledger==null: return []
	if _gates_ledger_id!=ledger.get_instance_id():
		_gates_cache=_sfield("gates",[]).duplicate(); _gates_ledger_id=ledger.get_instance_id()
	return _gates_cache
## 自己家这层的家具（落地的挡路，2026-11-10）；不在家里为空。
var _pieces_cache=[]
var _pieces_key=""
func _current_home_pieces() -> Array:
	if ledger==null or not _area in ["home",HomeLayout.UPSTAIRS]: return []
	var key="%d|%s" % [ledger.get_instance_id(),_area]
	if _pieces_key!=key:
		_pieces_cache=Config.decor_pieces(_sfield("decor",{}).get(_area,{})); _pieces_key=key
	return _pieces_cache
func _current_cleared() -> Dictionary:
	if ledger==null: return {}
	if _cleared_ledger_id!=ledger.get_instance_id():
		_cleared_cache=_cleared(_snapshot()); _cleared_ledger_id=ledger.get_instance_id()
	return _cleared_cache
func _clearing_roll(plot_id: String, drop: Array) -> int:
	# Keyed by save and tile only, so retries after a failed commit cannot reroll.
	var sample=(_save_id+"|clear_obstacle_v1|"+plot_id+"|"+str(drop[0])).sha256_text().substr(0,8).hex_to_int()
	return int(drop[1])+sample%(int(drop[2])-int(drop[1])+1)
func _valid_clearing(v: Variant) -> bool:
	if not v is Dictionary or v.size()!=2 or not v.get("cleared") is Dictionary or not v.get("damage") is Dictionary: return false
	if v.cleared.size()>ClearMap.WIDTH*ClearMap.HEIGHT: return false
	for id in v.cleared:
		if not id is String or v.cleared[id]!=true or ClearMap.start_obstacle_at(ClearMap.tile_from_id(id)).is_empty(): return false
	for id in v.damage:
		if not id is String or v.cleared.has(id): return false
		var kind=ClearMap.start_obstacle_at(ClearMap.tile_from_id(id))
		if kind.is_empty() or not Ledger._integer(v.damage[id],1,_obstacle_cap(kind)-1): return false
	return true
## Upgrade of a verified earlier clear-farm payload: current item table (ledger,
## production, commerce and progression hashes), current farm grid hash and, for
## pre-clearing saves, an empty clearing record. Recorded progress is kept as is.
## 2026-11-22 商店街从零重做：几个捕虫点挪了位置（编号、所在地图、来源不变）。旧档存着捕虫点坐标，读档按现在的配置逐项核对，
## 按旧指纹读进来的存档（升级和只换布局两条路）先把这些点的坐标换成现在的，后面的升级、核对照旧（不然报 capture_configuration_mismatch）。
func _refresh_capture_spots(payload: String) -> String:
	var root=_parse_json(payload)
	var domains=root.get("state",{}).get("domains") if root is Dictionary and root.get("state") is Dictionary else null
	var game=domains.get(NS) if domains is Dictionary else null
	if not game is Dictionary or not game.get("capture") is Dictionary or not game.capture.get("points") is Dictionary: return payload
	var now_points: Dictionary = InsectLife.capture_points(InsectLife.CAPTURE_VERSION)
	var changed := false
	for id in game.capture.points:
		var old = game.capture.points[id]
		var cur = now_points.get(id)
		if old is Dictionary and cur is Dictionary and str(old.get("map","")) == str(cur.get("map","")) and str(old.get("source","")) == str(cur.get("source","")) and (old.get("x") != cur.x or old.get("y") != cur.y):
			old.x = cur.x; old.y = cur.y; changed = true
	return Ledger._encode(root) if changed else payload
func _upgrade_clear_save(payload: String) -> Dictionary:
	var root=_parse_json(payload)
	if not root is Dictionary or not root.get("config") is Dictionary or not Ledger._id(root.config.get("save_id")) or not root.get("state") is Dictionary: return _fail("invalid_save_identity")
	var identity=str(root.config.save_id)
	var domains=root.state.get("domains")
	var game=domains.get(NS) if domains is Dictionary else null
	if not game is Dictionary or not game.get("farm") is Dictionary: return _fail("invalid_game_state")
	# 档案 §11 (用户 2026-11-01): six attributes, 10 levels, no teaching; old insects are converted first.
	if game.get("insects") is Dictionary and game.insects.get("version") in [1,2,1.0,2.0] and game.get("insect_ecology") is Dictionary:
		var converted=InsectLife.upgrade_insects(game.insects,game.insect_ecology,identity)
		if not converted.ok: return converted
		game.insects=converted.insects; game.insect_ecology=converted.ecology
	# 用户 2026-11-09：去掉幼虫和蜕变，旧档里的幼虫换成对应的成虫（虫子存档 3 -> 4）。
	if game.get("insects") is Dictionary and game.insects.get("version") in [3,3.0] and game.get("insect_ecology") is Dictionary:
		var adults=InsectLife.upgrade_adults(game.insects,game.insect_ecology,identity)
		if not adults.ok: return adults
		game.insects=adults.insects; game.insect_ecology=adults.ecology
	if game.get("insect_ecology") is Dictionary and game.insect_ecology.get("version")==1:
		var clock=Clock.new()
		if not game.get("clock") is String or not clock.load_json(game.clock).ok or not game.get("insects") is Dictionary or not game.get("capture") is Dictionary: return _fail("invalid_insect_ecology")
		var ecology=InsectLife.upgrade_maps(game.insect_ecology,game.insects,game.capture,identity,int(clock.snapshot().day))
		if not ecology.ok: return ecology
		game.insect_ecology=ecology.state
	if game.get("insect_ecology") is Dictionary and game.insect_ecology.get("version")==2:
		var roster_clock=Clock.new()
		if not game.get("clock") is String or not roster_clock.load_json(game.clock).ok or not game.get("capture") is Dictionary: return _fail("invalid_insect_ecology")
		var roster=InsectLife.upgrade_roster(game.insect_ecology,game.capture,int(roster_clock.snapshot().day))
		if not roster.ok: return roster
		game.insect_ecology=roster.state
	# 2026-11-11 找 bug：虫子配置（虫池、星级、喂养上限）改过以后，旧档记着的虫子配置指纹是旧值，升级时换成现在的
	# （第五批存档在第六批读不进、报 invalid_insect_ecology 就是这个）。每只虫的来历照样按现在的规则核对，不放宽。
	if game.get("insect_ecology") is Dictionary and game.insect_ecology.get("version") in [3,3.0]: game.insect_ecology.config_hash=InsectLife.config_hash(3)
	# 2026-11-15 生态第 4 版：多 24 个捕虫点（明天起）、孵化池去掉超自然虫（迁移那天以前放的蛋照旧），见 InsectLife.upgrade_spots。
	if game.get("insect_ecology") is Dictionary and game.insect_ecology.get("version") in [3,3.0]:
		var spot_clock=Clock.new()
		if not game.get("clock") is String or not spot_clock.load_json(game.clock).ok or not game.get("capture") is Dictionary: return _fail("invalid_insect_ecology")
		game.insect_ecology.version=3
		var spots=InsectLife.upgrade_spots(game.insect_ecology,game.capture,int(spot_clock.snapshot().day))
		if not spots.ok: return spots
		game.insect_ecology=spots.state
	if game.get("insect_ecology") is Dictionary and game.insect_ecology.get("version") in [4,4.0]: game.insect_ecology.config_hash=InsectLife.config_hash(4)
	var farm=Farm.new()
	var configured=_configure_farm(farm,_farm_seed(identity))
	if not configured.ok: return configured
	game.farm.config_hash=farm.snapshot().config_hash
	# Older saves predate the greenhouse: soil tilled inside it returns to untilled ground.
	if not game.has("greenhouse") and game.farm.get("plots") is Dictionary:
		for plot in game.farm.plots.keys():
			if ClearMap.greenhouse_tile(ClearMap.tile_from_id(str(plot))): game.farm.plots.erase(plot)
	# 2026-11-09 农场边上的灌木、石头补了碰撞（用户：能走到灌木丛后面去），被挡住的格不能再耕：旧档里这些格上的耕地连同作物去掉。
	if game.farm.get("plots") is Dictionary:
		for plot in game.farm.plots.keys():
			var tile=ClearMap.tile_from_id(str(plot))
			if tile.x>=0 and (not ClearMap.terrain_cultivable(tile) or _barn_blocks_plot(game,World.FARM,tile)): game.farm.plots.erase(plot)
	var production=Production.new(); var commerce=Commerce.new()
	for pair in [["production",production.configure(Config.production()),production],["commerce",commerce.configure(Config.commerce()),commerce]]:
		if not pair[1].ok or not game.get(pair[0]) is Dictionary: return _fail("invalid_game_state")
		game[pair[0]].config_hash=pair[2].snapshot().config_hash
	# New shops start with an empty sold-count record.
	for shop in Config.commerce().shops:
		if not game.commerce.get("sold",{}).has(shop): game.commerce.sold[shop]={}
	for tool in Config.tool_upgrades():
		if not game.production.get("tools",{}).has(tool): game.production.tools[tool]=0
	# 用户 2026-11-16 定工具七级改五级：没有 tool_tiers 记号的旧档，工具等级按 普通、铜、铁、银、金、钨、钛 → 普通、铜、铁、铁、金、金、钛
	# 向下归并（Config.TOOL_LEVEL_FROM_SEVEN）；矿洞里敲了一半的石头按新的血量封顶，藏梯子那块重新对一下。
	if not game.has("tool_tiers"):
		for tool in game.production.get("tools",{}).keys():
			game.production.tools[tool]=int(Config.TOOL_LEVEL_FROM_SEVEN[clampi(int(game.production.tools[tool]),0,Config.TOOL_LEVEL_FROM_SEVEN.size()-1)])
		for pair in [["mine",Config.MINE_NODE_RULES.stone],["old_mine",OldMine.rule("stone")]]:
			var m=game.get(pair[0])
			if not m is Dictionary or int(m.get("floor",0))<1 or not m.get("broken") is Dictionary: continue
			var layout=_mine_layout(int(m.floor),int(m.get("visit",0)),str(root.config.save_id)) if pair[0]=="mine" else _old_mine_layout(int(m.floor),int(m.get("visit",0)),str(root.config.save_id))
			for key in m.broken.keys():
				if not str(key).is_valid_int() or int(key)<0 or int(key)>=layout.nodes.size(): continue
				var kind=str(layout.nodes[int(key)])
				var cap=int(Config.MINE_NODE_RULES[kind].durability) if pair[0]=="mine" else int(OldMine.rule(kind).durability)
				m.broken[key]=mini(int(m.broken[key]),cap)
			m.ladder=int(m.broken.get(str(layout.ladder),0))>=int(pair[1].durability)
		game["tool_tiers"]=5
	# Earlier configurations had no forage points; the claimed record stays empty.
	var orchard=Orchard.new()
	configured=orchard.configure(Config.orchard(),Config.forage(),87)
	if not configured.ok or not game.get("orchard") is Dictionary: return _fail("invalid_game_state")
	game.orchard.config_hash=orchard.snapshot().config_hash
	# 2026-11-11 找 bug：畜牧、采集的配置（动物价格、掉落表等）改过以后，旧档记着的配置指纹也换成现在的（同上面几项）；
	# 原来不换，调一次动物价格所有存档就读不进（invalid_snapshot_header）。采集的指纹带每档的种子，用同一个种子算。
	var livestock=Livestock.new()
	configured=livestock.configure(Config.livestock(),93)
	if not configured.ok or not game.get("livestock") is Dictionary: return _fail("invalid_game_state")
	game.livestock.config_hash=livestock.snapshot().config_hash
	game.erase("gathering")  # 旧杂草那套（gather_hit）2026-11-14 删了
	_clean_world_objects(game)
	_upgrade_altars(game)
	# 系统-03（2026-11-15）：地图改过以后，旧档里“今天翻过的浅滩、朽木、树洞”可能指向已经没有的点，找不到的去掉（空了整条去掉）。
	for field in ["shallow_searches","log_rolls","hollow_peeks"]:
		if not game.get(field) is Dictionary or not game[field].get("used") is Array: continue
		var used=game[field].used.filter(func(spot): return spot is String and not (_shallow_spot(spot) if field=="shallow_searches" else _log_spot(spot) if field=="log_rolls" else _hollow_spot(spot)).is_empty())
		if used.is_empty(): game.erase(field)
		else: game[field].used=used
	# 调参迁移当天保留旧风吹掉落和采药人候选，已领取记录不失效；次日起自然使用新规则。
	var review_clock=Clock.new()
	if not game.get("clock") is String or not review_clock.load_json(game.clock).ok: return _fail("invalid_review_clock")
	if not game.has("review_rules_day"): game["review_rules_day"]=int(review_clock.snapshot().day)
	var progression=Progression.new()
	configured=progression.configure(Config.progression(),identity,32)
	if not configured.ok or not game.get("progression") is Dictionary: return _fail("invalid_game_state")
	if not game.progression.get("progress") is Dictionary: return _fail("invalid_game_state")
	progression.migrate_board_requests(game.progression,not game.has("board_revision"))
	game["board_revision"]=Config.board_revision()
	if not game.has("clearing"): game.clearing=_empty_clearing()
	# 2026-11-05 农场和自己家以外的地图删了（用户要求，以后用图块版重做）：人在被删的地图上的回出生点；去过的地图、诱虫灯、宠物寻宝、
	# 摇树、抹蜜树、雷击树、落叶堆、大风掉落里指向被删地图的记录去掉（诱虫灯连同灯里的虫一起没了）；人气和修桥删了，修桥记录和“通往溪谷”成就去掉。
	# 2026-11-17 室内重设计：滨野家、杂货店、青年合租屋的格局整个换了（滨野家二楼删了），旧档人在这几户屋里（含二楼）的放到这户进门处。
	var redone={"room_hamano":"room_hamano","room_hamano_2f":"room_hamano","room_grocery":"room_grocery","room_grocery_2f":"room_grocery","room_shared":"room_shared","room_shared_2f":"room_shared","room_asakura":"room_asakura","room_asakura_2f":"room_asakura","room_kuze":"room_kuze","room_mayor":"room_mayor","room_mayor_2f":"room_mayor","room_restaurant":"room_restaurant","room_restaurant_2f":"room_restaurant","room_clinic":"room_clinic","room_clinic_2f":"room_clinic","room_kashiwagi":"room_kashiwagi","room_kashiwagi_2f":"room_kashiwagi","room_smithy":"room_smithy","room_smithy_2f":"room_smithy","room_carpenter":"room_carpenter","room_carpenter_2f":"room_carpenter","room_forester":"room_forester","room_forester_2f":"room_forester","room_ranch":"room_ranch","room_ranch_2f":"room_ranch","room_dyework":"room_dyework","room_dyework_2f":"room_dyework","room_katayama":"room_katayama","room_katayama_2f":"room_katayama","room_research":"room_research","room_research_2f":"room_research","room_boat":"room_boat","room_takahashi":"room_takahashi","room_takahashi_2f":"room_takahashi","room_saegusa":"room_saegusa","room_nomura":"room_nomura","room_nomura_2f":"room_nomura","room_kuno":"room_kuno","room_bug_shop":"room_bug_shop","room_repair":"room_repair","room_repair_2f":"room_repair","room_school":"room_school","room_school_2f":"room_school","room_office":"room_office","room_office_2f":"room_office","room_post":"room_post","room_shrine_office":"room_shrine_office","room_hall":"room_hall"}
	if redone.has(str(game.get("area",""))):
		var into=TileMaps.facts(str(redone[str(game.area)])).points.get("进门")
		if into is Vector2: game.area=str(redone[str(game.area)]); game.position=[into.x,into.y]
	var kept=func(area): return World.AREAS.has(str(area)) or TileMaps.has(str(area))
	var on_kept_map=func(key): return World.AREAS.has(str(key).get_slice("|",0))
	if not kept.call(game.get("area",World.FARM)):
		game.area=World.FARM; game.position=[ClearMap.SPAWN.x,ClearMap.SPAWN.y]
	if game.get("visited") is Array: game.visited=game.visited.filter(func(a): return World.AREAS.has(str(a)))
	game.erase("bridge")
	if game.get("achievements") is Dictionary: game.achievements.erase("bridge")
	if game.get("lamps") is Dictionary:
		for id in game.lamps.keys():
			if not game.lamps[id] is Dictionary or not kept.call(game.lamps[id].get("area","")): game.lamps.erase(id)
		if game.lamps.is_empty(): game.erase("lamps")
	if game.get("pet_dug") is Dictionary and game.pet_dug.get("dug") is Dictionary:
		for key in game.pet_dug.dug.keys():
			if not World.AREAS.has(str(key).trim_suffix("|treasure")): game.pet_dug.dug.erase(key)
		if game.pet_dug.dug.is_empty(): game.erase("pet_dug")
	for field in ["leaves_searched","tree_shakes"]:
		if game.get(field) is Dictionary and game[field].get("used") is Array:
			game[field].used=game[field].used.filter(on_kept_map)
			if game[field].used.is_empty(): game.erase(field)
	if game.get("honey_trees") is Dictionary:
		for key in game.honey_trees.keys():
			if not on_kept_map.call(key): game.honey_trees.erase(key)
		if game.honey_trees.is_empty(): game.erase("honey_trees")
	if game.get("lightning") is Dictionary:
		for group in ["burnt","damage","removed"]:
			if game.lightning.get(group) is Dictionary:
				for key in game.lightning[group].keys():
					if not on_kept_map.call(key): game.lightning[group].erase(key)
	if game.get("wind_drops") is Dictionary and game.wind_drops.get("picked") is Dictionary:
		for key in game.wind_drops.picked.keys():
			if not on_kept_map.call(key): game.wind_drops.picked.erase(key)
	# 档案 §1: the axe and pickaxe became carried tools; old saves keep their 48-slot bag.
	if root.state.get("slots") is Array:
		for tool in ["axe","pickaxe"]:
			if root.state.slots.size()<Layout.MAX_SLOTS and root.state.slots.filter(func(slot): return slot is Dictionary and slot.get("id")==tool).is_empty(): root.state.slots.append({"id":tool,"quantity":1,"quality":0})
		if game.get("acquisition_history") is Dictionary:
			var known=_acquisition().observe(game.acquisition_history,["axe","pickaxe"],[])
			if not known.ok: return known
			game.acquisition_history=known.candidate
		# Bags were 48 stacks before slots existed, so old saves keep that room.
		if not game.has("backpack"): game.backpack=Layout.LEVELS.size()-1
	# 2026-11-09 自己家按用户确认的格局重做（home_layout.gd，只做一次，做完记 home_layout）：2 级起前屋往下挪 10 格；
	# 压到墙、灶台、门口的家具就近挪开，整屋放不下的还回背包；床、书架、储物箱、制作台变成家具，照这一级的默认位置补上（有东西占着就就近放）。
	# 人在家里的站到进门处。温室原来那 24 格苗床就在新的 48 格里，编号不变。
	if not game.has("home_layout"):
		var house_level=clampi(int(game.get("production",{}).get("house",0)),0,3)
		var home_decor: Dictionary = game.decor.home if game.get("decor") is Dictionary and game.decor.get("home") is Dictionary else {}
		if house_level>=2: home_decor=HomeLayout.moved(home_decor,Vector2i(0,10))
		var fitted=HomeLayout.fit(house_level,"home",home_decor,_decor_sizes(),HomeLayout.defaults(house_level),_decor_kinds())
		var opened=HomeLayout.open_path(house_level,"home",fitted.home,Config.decor_pieces(fitted.home),func(v): return Config.is_bed(v))
		fitted.home=opened.home; fitted.left.append_array(opened.left)
		if not game.get("decor") is Dictionary: game.decor={}
		if fitted.home.is_empty(): game.decor.erase("home")
		else: game.decor.home=fitted.home
		if game.decor.is_empty(): game.erase("decor")
		if root.state.get("slots") is Array:
			for id in fitted.left:
				if root.state.slots.size()<Layout.MAX_SLOTS: root.state.slots.append({"id":Config.decor_item(id),"quantity":1,"quality":0})
		if str(game.get("area",""))=="home": game.position=[HomeLayout.arrive(house_level).x,HomeLayout.arrive(house_level).y]
		game.home_layout=1
	# 2026-11-10 家具分层：地毯、挂墙的、桌上小件的键补上层后缀，好和同一格的落地家具分开。
	if game.get("decor") is Dictionary:
		for floor in ["home",HomeLayout.UPSTAIRS]:
			if game.decor.get(floor) is Dictionary: game.decor[floor]=_decor_rekey(game.decor[floor])
		# 2026-11-10 挂钟、挂轴、吊灯这些改成挂墙：旧档里摆在地上的就近挪到后墙，后墙挂不下的还回背包（背包也放不下就照旧不动）。
		var level=clampi(int(game.get("production",{}).get("house",0)),0,3)
		for floor in ["home",HomeLayout.UPSTAIRS]:
			if not game.decor.get(floor) is Dictionary: continue
			var hung=_decor_rehang(game.decor[floor],level,floor)
			var slots=root.state.get("slots")
			if hung.left.size()>(Layout.MAX_SLOTS-slots.size() if slots is Array else 0): continue
			game.decor[floor]=hung.home
			for id in hung.left: slots.append({"id":Config.decor_item(id),"quantity":1,"quality":0})
	root.config=_parse_json(_ledger(identity).to_json()).config
	return {"ok":true,"payload":Ledger._encode(root)}
## 座位（2026-11-12 用户要求能坐、能躺；家园会话，方案 docs/gameplay/座位与坐下.md，座位从哪来见 runtime/seats.gd）：
## 谁坐在哪只记在这里，不进账本、不存档（读档、新游戏清空）。who 是 "player" 或村民编号。一个座位同一时刻只坐一个人。
## 玩家坐着时 player_position 不动（还是坐下前站的地方，起身就站回去）；换了地图、被挪了位置（睡觉、过场）、家具挪走了都算站起来了。
## 给村民会话的接口：seats、free_seats、take_seat、leave_seat、seat_of、who_sits、seated_in；玩家用 sit、stand。
var _seated := {}  # who -> {id, face, stand}
## 一张图（或自家某层）的全部座位，格式见 seats.gd。
func seats(area: String) -> Array:
	if area in ["home",HomeLayout.UPSTAIRS]: return Seats.home_seats(area,_sfield("decor",{}).get(area,{})) if ledger!=null else []
	var out=Seats.map_seats(area).duplicate()
	# 农场（温室）上按设备摆的户外长椅、石桌石凳：设备画在格子下沿正中
	if area in [World.FARM,"greenhouse"] and ledger!=null:
		var machines=_sfield("machines",{})
		for plot in machines:
			var found=Seats.art_family(str(Config.DECOR.get(str(machines[plot].get("device","")),{}).get("art","")))
			var spot=ClearMap.machine_spot(str(plot))
			if found.is_empty() or spot.is_empty() or spot.area!=area: continue
			var t: Vector2i=spot.tile
			out.append_array(Seats.make(area,area,str(found[0]),str(found[1]),ClearMap.tile_center(t)+Vector2(0,ClearMap.TILE/2.0),Rect2i(t,Vector2i.ONE),"m%d,%d" % [t.x,t.y]))
	if ledger!=null:
		out.append_array(_festival_decor_seats(area))
	return out
## 节日会场当天摆出的长凳、宴席长桌等座位（散场后或非节日不生成）。
var _festival_seat_ledger := -1
var _festival_seat_cache := {}

func _festival_decor_seats(area: String) -> Array:
	# 夜场移动镜头时，目标提示和描边每帧都查座位。会场、散场时刻和摆设只随账本提交变动。
	var version: int = ledger.get_instance_id()
	if _festival_seat_ledger != version:
		_festival_seat_ledger = version
		_festival_seat_cache.clear()
	if not _festival_seat_cache.has(area):
		_festival_seat_cache[area] = _build_festival_decor_seats(area)
	return _festival_seat_cache[area].duplicate(true)

func _build_festival_decor_seats(area: String) -> Array:
	var dm=clock_day_minute()
	var day=int(dm[0])
	if day<=0: return []
	var calendar={"season":["spring","summer","autumn","winter"][((day-1)/28)%4],"day":(day-1)%28+1}
	var fid=_festival_id(calendar,day)
	if fid=="": return []
	var phases=_festival_phases(fid,day)
	if phases.is_empty() or int(dm[1])>=int(phases[-1].to): return []
	var s_now=_snapshot()
	var base_phases=Village.festival_phases(fid,_repaired_regions(s_now,1000000).size(),World.unlocked_maps(s_now.get("gates",[])),"A")
	if not is_same(base_phases,Village.festival(fid).get("phases",[])): return []
	var has_area=false
	for ph in base_phases:
		for p in ph.get("positions",{}).values():
			if str(p[0])==area:
				has_area=true
				break
		if has_area: break
	if not has_area: return []
	var out=[]
	var pieces=FestivalDecor.pieces(fid,area)
	for i in pieces.size():
		var piece=pieces[i]
		var path=FestivalDecor.texture(str(piece.kind))
		if path=="": continue
		var found=Seats.art_family(path)
		if found.is_empty(): continue
		if str(piece.kind)=="banquet_table":
			const CUSHIONS:=[[9,-8,"down"],[69,-8,"down"],[129,-8,"down"],[189,-8,"down"],[9,50,"up"],[69,50,"up"],[129,50,"up"],[189,50,"up"]]
			for j in CUSHIONS.size():
				var c: Array=CUSHIONS[j]
				var c_foot: Vector2=piece.at+Vector2(float(c[0])+29.0-128.0,float(c[1])+38.0-90.0)/4.0
				var c_cells:=Rect2i(Vector2i(floori(c_foot.x/ClearMap.TILE),floori((c_foot.y-4.0)/ClearMap.TILE)),Vector2i.ONE)
				var made: Array=Seats.make(area,area,"banquet_cushion","down",c_foot,c_cells,"fest_banquet_table_%d_%d" % [i,j])
				for st in made: st.face=str(c[2])
				out.append_array(made)
			continue
		var r: Rect2=piece.rect
		var cells=Rect2i(Vector2i(floori(r.position.x/ClearMap.TILE),floori(r.position.y/ClearMap.TILE)),Vector2i(maxi(1,roundi(r.size.x/ClearMap.TILE)),maxi(1,roundi(r.size.y/ClearMap.TILE))))
		out.append_array(Seats.make(area,area,str(found[0]),str(found[1]),piece.at,cells,"fest_%s_%d" % [str(piece.kind),i]))
	return out
func _seat_by_id(seat_id: String) -> Dictionary:
	for seat in seats(Seats.area_of(seat_id)):
		if seat.id==seat_id: return seat
	return {}
## 谁坐在哪个座位，没坐（或已经算站起来了）返回 ""。
func seat_of(who: String) -> String:
	var e=_seated.get(who)
	if not e is Dictionary: return ""
	var gone=_seat_by_id(str(e.id)).is_empty()
	if who=="player" and (Seats.area_of(str(e.id))!=_area or player_position!=e.stand): gone=true
	if gone:
		_seated.erase(who)
		return ""
	return str(e.id)
## 这个座位上坐着谁，没人返回 ""。
func who_sits(seat_id: String) -> String:
	for who in _seated.keys():
		if str(_seated[who].id)==seat_id and seat_of(who)!="": return who
	return ""
## 此刻空着的座位；group 空是整张图。
func free_seats(area: String, group: String = "") -> Array:
	var taken={}
	for who in _seated.keys():
		var id=seat_of(who)
		if id!="": taken[id]=true
	return seats(area).filter(func(seat): return not taken.has(seat.id) and (group=="" or seat.group==group))
## 占座：有人坐报 seat_taken，没这个座报 no_seat；同一个人换座先自动起身。facing 给跟人朝向的座位（凳子、坐垫）用。
func take_seat(who: String, seat_id: String, facing: String = "") -> Dictionary:
	var seat=_seat_by_id(seat_id)
	if who=="" or seat.is_empty(): return _fail("no_seat")
	var sitter=who_sits(seat_id)
	if sitter!="" and sitter!=who: return _fail("seat_taken")
	_seated[who]={"id":seat_id,"face":Seats.face_for(seat,facing),"stand":player_position if who=="player" else Vector2.ZERO}
	return {"ok":true,"seat":_seat_view(who)}
## 起身，空出座位。
func leave_seat(who: String) -> void:
	_seated.erase(who)
## 一张图上坐着的人：{who: {id, pos, face, pose, sort, foot, art, size, front, flip, height}}（界面画坐姿和前挡用）。
func seated_in(area: String) -> Dictionary:
	var out={}
	for who in _seated.keys():
		var id=seat_of(who)
		if id!="" and Seats.area_of(id)==area: out[who]=_seat_view(who)
	return out
func _seat_view(who: String) -> Dictionary:
	var seat=_seat_by_id(str(_seated[who].id)).duplicate()
	seat.face=str(_seated[who].face)
	return seat
## 玩家坐下：座位要在这张图上、够得着（离家具边不超过 Seats.REACH）、没人坐。
func sit(seat_id: String, facing: String = "") -> Dictionary:
	if ledger==null: return _fail("no_game")
	var seat=_seat_by_id(seat_id)
	if seat.is_empty() or seat.area!=_area: return _fail("no_seat")
	if Seats.distance(seat,player_position)>Seats.REACH: return _fail("seat_out_of_reach")
	return take_seat("player",seat_id,facing)
## 玩家起身：站回坐下前那个地方（摆家具不能摆在人站的格上，那里总是空的）。
func stand() -> Dictionary:
	_seated.erase("player")
	return {"ok":true,"position":player_position}
func set_player_position(position: Vector2) -> void:
	if not bedroom_door_locked(_area,position,player_position).is_empty(): return
	if is_finite(position.x) and is_finite(position.y) and not _barn_blocks_walk({"barn_repair":_sfield("barn_repair",{})},_area,position) and (not _is_clear_farm() or ((TileMaps.walkable(_area,position) or World.gate_at(_area,position,_current_gates())!="" or World.tree_open_at(_area,position,_current_open_trees())) if TileMaps.has(_area) else World.walkable(_area,position,_current_cleared()) and not HomeLayout.furniture_blocks(_current_home_pieces(),position))): player_position=position
func _with_position(l, position_override: Variant = null):
	var candidate=_ledger(); var doc=JSON.parse_string(l.to_json())
	doc.state.domains[NS].position=[player_position.x,player_position.y] if position_override==null else [position_override.x,position_override.y]
	if _is_clear_farm(): doc.state.domains[NS].area=_area if position_override==null else World.FARM; doc.state.domains[NS].visited=_visited_list()
	if _elapsed>0:
		var clock=Clock.new()
		if not clock.load_json(doc.state.domains[NS].clock).ok: return null
		if not clock.advance_real(_elapsed).ok: return null
		doc.state.domains[NS].clock=clock.to_json()
		var d=_domains(doc.state.domains[NS])
		if not d.ok or not _advance_livestock(d,doc.state.domains[NS]).ok: return null
		doc.state.domains[NS].livestock=d.livestock.snapshot()
	var model=_acquisition();var game=doc.state.domains[NS]
	var facts=model.facts(doc.state.slots,game,{})
	if not facts.ok:return null
	var recorded=model.observe(game.get("acquisition_history"),facts.items,facts.species)
	if not recorded.ok:return null
	game.acquisition_history=recorded.candidate
	if not candidate.load_json(JSON.stringify(doc)).ok: return null
	return candidate
func _write_save(l, path: String, position_override: Variant = null) -> Dictionary:
	if path.is_empty(): return _fail("invalid_path")
	if _is_clear_farm() and (path.begins_with("user://clear_farm_v18/") or path.begins_with("user://session_scratch/")):
		if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir())) != OK: return _fail("save_open_failed")
	var adjusted=_with_position(l,position_override)
	if adjusted==null: return _fail("invalid_candidate")
	# 白天的命令走轻量记账，整份合法性和存档容量在写盘前一次查完；不通过不写盘（日结和以前容量超限时一样被拒绝）。
	var checked=adjusted.validate_for_save()
	if not checked.ok: return checked
	var payload=adjusted.to_json()
	var envelope={"version":_save_version(),"config_hash":_save_fingerprint(),"payload":payload,"checksum":payload.sha256_text()}
	if _is_clear_farm(): envelope["map_id"]=_map_id
	var text=JSON.stringify(envelope)
	var temporary=path+".tmp"
	var file=FileAccess.open(temporary,FileAccess.WRITE)
	if file==null: return _fail("save_open_failed")
	file.store_string(text.left(text.length()/2) if _save_fault=="write" else text); file.flush()
	var error=file.get_error(); file.close()
	if error!=OK or _save_fault=="write": return _fail("save_write_failed")
	# Verify bytes before atomic replacement. A failed write never touches current slot.
	if FileAccess.get_file_as_string(temporary)!=text or _save_fault=="verify": return _fail("save_verify_failed")
	# 存档保护（M0-02）：替换前把原档（上一份好档）留一份日结备份。备份失败不拦日结，记在 last_save 里给界面提示。
	var backup=SaveGuard.keep_day_backup(path,_save_fault=="backup") if _is_clear_farm() else {"ok":true,"backup":""}
	if _save_fault=="replace" or DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path))!=OK: return _fail("save_replace_failed")
	last_save={"path":path,"backup":backup.get("backup",""),"backup_error":"" if backup.ok else str(backup.error)}
	return {"ok":true,"path":path,"backup":last_save.backup,"backup_error":last_save.backup_error}
func save_game(path: String) -> Dictionary:
	if ledger==null: return _fail("no_game")
	var festival_time=_flush_festival_activity()
	if not festival_time.ok: return festival_time
	var s=_snapshot()
	if s.active_fish!="" or s.active_battle!="": return _fail("finish_session_before_save")
	if battle_match!=null: return _fail("finish_match_before_save")
	return _write_save(ledger,path)
## 存档保护（路线图 M0-02）：查这份存档的情况和能拿来恢复的备份。只读文件，不动当前这局。
## 返回 status（ok/missing/damaged/unsupported）、error、message（给玩家看的话）、day、backups（每份 path/kind/day/saved_at/version，最近的在前）。
func save_recovery(path: String) -> Dictionary:
	return SaveGuard.inspect(path,_supported_save_versions(),_map_id if _is_clear_farm() else "",[_save_fingerprint()]+(PRIOR_CLEAR_FINGERPRINTS if _is_clear_farm() else []))
## 从备份恢复（只认这份存档自己 backups/ 里的日结、迁移前备份）：先把原档原样留底（damaged_），再把备份完整读进来
## （读不进就到此为止，当前这局照旧），最后用备份替换原档；之后睡觉照旧存回原档。只能回到备份那天早上，备份之后的进度没有了。
func recover_save(path: String, backup: String) -> Dictionary:
	if not SaveGuard.owns(path,backup): return _fail("backup_not_for_save")
	var current=SaveGuard.read_envelope(path)
	if current.ok:
		var problem=SaveGuard.compatibility(current.doc,_supported_save_versions(),_map_id if _is_clear_farm() else "",[_save_fingerprint()]+(PRIOR_CLEAR_FINGERPRINTS if _is_clear_farm() else []))
		if not problem.is_empty():
			problem["ok"]=false
			return problem
	var kept=SaveGuard.keep_damaged(path)
	if not kept.ok: return kept
	var loaded=load_game(backup)
	if not loaded.ok: return loaded
	autosave_path=path
	var replaced=SaveGuard.restore_file(path,backup)
	return {"ok":true,"path":path,"restored_from":backup,"day":int(replaced.get("day",0)),"kept_damaged":kept.get("backup",""),"replaced":replaced.ok,"replace_error":replaced.get("error","")}
func _supported_save_versions() -> Array: return SaveGuard.SUPPORTED_CLEAR_VERSIONS if _is_clear_farm() else [Config.SAVE_VERSION]
## 正式地图改版（2026-11 起）后旧档照样能读：站在已挡路处（树、房子、水）的位置挪到最近的可走处；
## 指向已不存在的地图树的记录（雷击、摇树、抹蜜、落叶堆）和不再是野树的砍伐记录丢掉。
## 2026-11-11 后屋最下一排（被起居室北墙墙面盖住的那排）不能摆家具（主管定）：读档时把摆在那排的就近挪开，别的不动；
## 挪不下的还回背包，背包也放不下就留在原处（读档照旧认）。
## 2026-11-23 主角家新做法：厨房、浴室、脱衣间补了固定装修件（F 格），旧档里压在这些格上的玩家家具就近挪开，挪不下的退回背包，绝不丢失。
func _settle_home_fixtures(root: Dictionary, game: Dictionary) -> void:
	if not _is_clear_farm(): return
	var level=clampi(int(game.get("production",{}).get("house",0)) if game.get("production") is Dictionary else 0,0,3)
	var area=str(game.get("area",World.FARM))
	if area in ["home",HomeLayout.UPSTAIRS] and game.get("position") is Array and game.position.size()==2:
		var at=Vector2(float(game.position[0]),float(game.position[1]))
		if not HomeLayout.walkable(level,area,at):
			var to := HomeLayout.arrive(level) if area=="home" else HomeLayout.stairs_arrive(level,area)
			game.position=[to.x,to.y]
	if not game.get("decor") is Dictionary: return
	for floor in ["home",HomeLayout.UPSTAIRS]:
		var home=game.decor.get(floor)
		if not home is Dictionary: continue
		var blocked=home.keys().filter(func(k): return k is String and home[k] is String and k.get_slice_count(",") in [2,3] and not HomeLayout.placeable(level,floor,_decor_rect(k,str(home[k]))))
		if blocked.is_empty(): continue
		var moved=HomeLayout.move_out(level,floor,home,blocked,_decor_sizes(),_decor_kinds())
		var slots=root.state.get("slots")
		game.decor[floor]=moved.home
		if slots is Array:
			for id in moved.left: slots.append({"id":Config.decor_item(id),"quantity":1,"quality":0})
func _settle_hidden_decor(root: Dictionary, game: Dictionary) -> void:
	if not _is_clear_farm() or not game.get("decor") is Dictionary: return
	var level=clampi(int(game.get("production",{}).get("house",0)) if game.get("production") is Dictionary else 0,0,3)
	for floor in ["home",HomeLayout.UPSTAIRS]:
		var home=game.decor.get(floor)
		if not home is Dictionary: continue
		var hidden=home.keys().filter(func(k): return k is String and home[k] is String and k.get_slice_count(",") in [2,3] and HomeLayout.hidden_spot(level,floor,_decor_rect(k,str(home[k]))))
		if hidden.is_empty(): continue
		var moved=HomeLayout.move_out(level,floor,home,hidden,_decor_sizes(),_decor_kinds())
		var slots=root.state.get("slots")
		if moved.left.size()>(Layout.MAX_SLOTS-slots.size() if slots is Array else 0): continue
		game.decor[floor]=moved.home
		for id in moved.left: slots.append({"id":Config.decor_item(id),"quantity":1,"quality":0})
## 2026-11-12 电视前不能堵死（主管定，报告第 14 条）：旧档里一楼家具把电视前够得着的地方全挡住的，读档时把挡路的落地家具
## 一件件收回背包直到够得着（HomeLayout.open_path）；背包放不下就留着不动。
func _settle_tv_path(root: Dictionary, game: Dictionary) -> void:
	if not _is_clear_farm() or not game.get("decor") is Dictionary or not game.decor.get("home") is Dictionary: return
	var level=clampi(int(game.get("production",{}).get("house",0)) if game.get("production") is Dictionary else 0,0,3)
	var home: Dictionary=game.decor.home
	if home.keys().any(func(k): return not k is String or not home[k] is String or not Config.DECOR.has(Config.decor_item(str(home[k])))): return
	var pieces=Config.decor_pieces(home)
	if HomeLayout.reachable(level,"home",pieces,pieces.filter(func(p): return Config.is_bed(str(p.value))).map(func(p): return p.rect)): return
	var opened=HomeLayout.open_path(level,"home",home,pieces,func(v): return Config.is_bed(v))
	var slots=root.state.get("slots")
	if opened.left.size()>(Layout.MAX_SLOTS-slots.size() if slots is Array else 0): return
	game.decor.home=opened.home
	for id in opened.left: slots.append({"id":Config.decor_item(id),"quantity":1,"quality":0})
## 床按比例尺加长（2026-11-21，主管定）：单人床、双层床、被褥 2×3，双人床 3×3（原来都占 2×2，被褥 1×1）。
## 旧档里按旧占地摆得下、加长后出了屋、被隔墙盖住、压到别的落地家具，或堵住门口到床、灶台、楼梯、电视的路的床，收回背包；
## 背包放不下就留着不动。收回几张记在 _beds_returned，读档后界面提示一次（returned_bed_count 取走即清零）。
## 旧占地在 config/game_rules.json 的 OLD_BED_FOOTPRINTS（Config.OLD_BED_FOOTPRINTS）。
var _beds_returned := 0
func returned_bed_count() -> int:
	var n=_beds_returned
	_beds_returned=0
	return n
func _settle_long_beds(root: Dictionary, game: Dictionary) -> void:
	if not _is_clear_farm() or not game.get("decor") is Dictionary: return
	var slots=root.state.get("slots")
	if not slots is Array: return
	var level=clampi(int(game.get("production",{}).get("house",0)) if game.get("production") is Dictionary else 0,0,3)
	for floor in ["home",HomeLayout.UPSTAIRS]:
		var home=game.decor.get(floor)
		if not home is Dictionary: continue
		if home.keys().any(func(k): return not k is String or not home[k] is String or not Config.DECOR.has(Config.decor_item(str(home[k])))): continue
		for key in home.keys():
			var value=str(home[key])
			if not Config.OLD_BED_FOOTPRINTS.has(Config.decor_item(value)) or key.get_slice_count(",")!=2: continue
			var pieces=Config.decor_pieces(home)
			var me: Dictionary=pieces.filter(func(p): return p.key==key)[0]
			var others=pieces.filter(func(p): return p.key!=key)
			var old: Array=Config.OLD_BED_FOOTPRINTS[Config.decor_item(value)]
			var old_size=Vector2i(int(old[1]),int(old[0])) if Config.decor_dir(value) in ["left","right"] else Vector2i(int(old[0]),int(old[1]))
			var old_pieces=others+[{"key":key,"value":value,"id":me.id,"kind":me.kind,"rect":Rect2i(me.rect.position,old_size)}]
			var beds_of=func(list): return list.filter(func(p): return Config.is_bed(str(p.value))).map(func(p): return p.rect)
			var bad=HomeLayout.fits(level,floor,me.rect,str(me.kind),others)!=""
			if not bad: bad=HomeLayout.reachable(level,floor,old_pieces,beds_of.call(old_pieces)) and not HomeLayout.reachable(level,floor,pieces,beds_of.call(pieces))
			if not bad or slots.size()>=Layout.MAX_SLOTS: continue
			home.erase(key)
			slots.append({"id":Config.decor_item(value),"quantity":1,"quality":0})
			_beds_returned+=1
func _settle_relayout(payload: String, migrate_legacy_board: bool = false) -> String:
	var root=_parse_json(payload)
	if not root is Dictionary or not root.get("state") is Dictionary or not root.state.get("domains") is Dictionary: return payload
	var game=root.state.domains.get(NS)
	if not game is Dictionary: return payload
	var before=JSON.stringify(game)
	# 告示板换表会改内层指纹。只在读档时迁移，整份账本解码后仍会核对进度。
	var old_board = game.get("board_revision")
	var board_changed: bool = old_board is String and old_board.length()==64 and old_board.is_valid_hex_number() and old_board!=Config.board_revision()
	if (migrate_legacy_board or board_changed) and root.get("config") is Dictionary and root.config.get("save_id") is String and game.get("progression") is Dictionary:
		var made := _progression_runtime(root.config.save_id)
		if made.result.ok:
			made.runtime.migrate_board_requests(game.progression,migrate_legacy_board and old_board==null)
			game["board_revision"]=Config.board_revision()
	# 博物馆（2026-11-13）：宝物殿已放的古物（main_story.relics）、博物笔记已交的标本（naturalist.donated）都算已捐进博物馆。
	var museum_index=Museum.index(FarmFishing.MAP_IDS,InsectLife.species().keys())
	var museum: Dictionary=game.get("museum",{}) if game.get("museum") is Dictionary else {}
	for source in [game.get("main_story",{}).get("relics",{}) if game.get("main_story") is Dictionary else {}, game.get("naturalist",{}).get("donated",{}) if game.get("naturalist") is Dictionary else {}]:
		if not source is Dictionary: continue
		for item in source:
			var key=Museum.donation_key(str(item))
			if museum_index.has(key) and not museum.has(key) and (source[item] is int or source[item] is float) and int(source[item])>=1: museum[key]=int(source[item])
	if not museum.is_empty(): game["museum"]=museum
	# 虫箱（2026-11-13 修）：已经存成这样的旧档——箱子名单挂着已移走的虫、捕虫笼“超出”标记和笼里只数对不上——每次读档时理顺（同版本存档不走升级，所以放在这里）。
	if game.get("insects") is Dictionary and game.insects.get("bugs") is Dictionary: _box_prune(game,game.insects.bugs)
	if game.get("insect_cage") is Dictionary and InsectBoxes.CAGES.has(str(game.insect_cage.get("kind",""))) and (game.get("insect_storage",{}) is Dictionary):
		if game.get("insect_storage",{}).size()>InsectBoxes.cage_capacity(str(game.insect_cage.kind)): game.insect_cage["over"]=true
		else: game.insect_cage.erase("over")
	var area=str(game.get("area",World.FARM))
	if World.AREAS.has(area) and game.get("position") is Array and game.position.size()==2 and (game.position[0] is int or game.position[0] is float) and (game.position[1] is int or game.position[1] is float):
		var at=Vector2(game.position[0],game.position[1])
		var gates=game.get("gates",[]) if game.get("gates",[]) is Array else []
		# 站在清开的关卡格上（2026-11-07）不算走不了。2026-11-09 起农场也查（用户改：浅水不能走；摆设补了碰撞）：
		# 站在浅水里、摆设底下的挪到最近的能走处（岸上）。
		if at.is_finite() and not _stand_ok(area,at,gates):
			var to=_nearest_walkable(area,at,gates)
			game.position=[to.x,to.y]
	_settle_home_fixtures(root,game)
	_settle_hidden_decor(root,game)
	_settle_tv_path(root,game)
	_settle_long_beds(root,game)
	if game.get("insect_boxes") is Dictionary and game.insect_boxes.has("home:old") and not (game.get("decor",{}).get("home",{}) as Dictionary).values().has("insect_box_old_s"): _place_old_box(game)  # 虫箱代码第一段存的“home:old”补上家具
	_box_reconcile(game)
	var gone=func(key): return not key is String or _tree_place(key).area==""
	if game.get("lightning") is Dictionary:
		for group in ["burnt","damage","removed"]:
			if game.lightning.get(group) is Dictionary:
				for key in game.lightning[group].keys():
					if gone.call(key): game.lightning[group].erase(key)
	if game.get("honey_trees") is Dictionary:
		for key in game.honey_trees.keys():
			if gone.call(key): game.honey_trees.erase(key)
		if game.honey_trees.is_empty(): game.erase("honey_trees")
	for field in ["tree_shakes","leaves_searched"]:
		if game.get(field) is Dictionary and game[field].get("used") is Array:
			game[field].used=game[field].used.filter(func(key): return not gone.call(key) if field=="tree_shakes" else key is String and not _leaf_pile(key).is_empty())
			if game[field].used.is_empty(): game.erase(field)
	if game.get("wild_trees") is Dictionary:
		for key in game.wild_trees.keys():
			if not key is String or not _is_wood(key): game.wild_trees.erase(key)
		if game.wild_trees.is_empty(): game.erase("wild_trees")
	# 2026-11-03 地图上不再有可翻石块、草丛、水洼和采集点，也没有树：旧存档里这几样当天的使用记录、草药记录，
	# 以及树上吹落树枝的拾取记录对不上了，直接清掉（都只是当天的记录）。大风天地上随机出现的掉落物不靠树，照旧。
	for field in [["stone_flips",ClearMap.STONE_SPOTS],["bush_searches",ClearMap.BUSH_SPOTS],["puddle_scoops",ClearMap.PUDDLE_SPOTS]]:
		var used=game.get(field[0],{}).get("used") if game.get(field[0]) is Dictionary else null
		if used is Array and used.any(func(id): return not field[1].has(id)): game.erase(field[0])
	var herbs=game.get("herb_picks",{}).get("spots") if game.get("herb_picks") is Dictionary else null
	if herbs is Array and herbs.any(func(id): return not ClearMap.FORAGE_SPOTS.has(id)): game.erase("herb_picks")
	if game.get("wind_drops") is Dictionary and game.wind_drops.get("picked") is Dictionary:
		for id in game.wind_drops.picked.keys():
			if not id is String or (id.contains("|branch|") and _treeless(id.get_slice("|",0))): game.wind_drops.picked.erase(id)
	if JSON.stringify(game)==before: return payload
	return Ledger._encode(root)
## 这张图上现在一棵树都没有（农场看开局障碍物里的树，其他图看布局里的树点）。
func _treeless(area: String) -> bool:
	if area==World.FARM: return not ClearMap.objects().values().any(func(o): return ClearMap.TREE_KINDS.has(o.kind))
	return World.trees(area).is_empty()
## 读档时这一点能不能站（同读档核对位置：图块地图只看地图本身，清开的关卡格也算）。
func _stand_ok(area: String, at: Vector2, gates: Array) -> bool:
	if TileMaps.has(area): return TileMaps.walkable(area,at) or World.gate_at(area,at,gates)!=""
	return World.walkable(area,at,{},gates)
## 离 at 最近的可走处（由近到远绕圈找）；整张图都找不到就用进这张图的第一个到达点。
func _nearest_walkable(area: String, at: Vector2, gates: Array = []) -> Vector2:
	for radius in range(8,800,4):
		for step in 16:
			var candidate=at+Vector2.from_angle(TAU*step/16.0)*radius
			if _stand_ok(area,candidate,gates): return candidate
	for id in World.EXITS:
		if World.EXITS[id].to==area: return Vector2(World.EXITS[id].arrive[0],World.EXITS[id].arrive[1])
	return at
func load_game(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return _fail("save_not_found")
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>20000000: return _fail("save_unreadable")
	var text=file.get_as_text(); file.close()
	var doc=_parse_json(text)
	if not doc is Dictionary: return _fail("save_damaged")
	# Old-body v6-v14 saves are no longer migrated; only current versions load.
	# 存档保护（M0-02）：不支持的版本说清是太旧还是太新，不假装能读或能恢复（版本规则见 docs/systems/存档保护.md）。
	var migrated_from=0
	var migration_backup=""
	var layout_only := false
	if not Ledger._integer(doc.get("version"),_save_version(),_save_version()):
		var refused=_fail("unsupported_save_version"); refused.merge(SaveGuard.version_problem(doc.get("version"),_supported_save_versions()))
		return refused
	if _is_clear_farm() and doc.get("map_id")!=_map_id: return _fail("save_map_mismatch")
	if _is_clear_farm() and doc.get("config_hash") in PRIOR_CLEAR_FINGERPRINTS and doc.get("payload") is String and doc.get("checksum")==doc.payload.sha256_text():
		# 按旧指纹升级前先把原文件留一份迁移前备份；留不下就不升级、不读。
		var kept=SaveGuard.keep_before_migration(path,text,_save_fault=="migration_backup")
		if not kept.ok: return _fail(kept.error)
		migration_backup=kept.backup
		layout_only = doc.config_hash in [BEFORE_INTERIOR_SAMPLE, INTERIOR_SAMPLE_HASH, INTERIOR_BATCH_ONE_HASH, INTERIOR_BATCH_TWO_HASH, INTERIOR_BATCH_THREE_HASH, INTERIOR_BATCH_FOUR_HASH]
		doc.payload=_refresh_capture_spots(doc.payload)
		doc.checksum=doc.payload.sha256_text()
		if not layout_only:
			var upgraded=_upgrade_clear_save(doc.payload)
			if not upgraded.ok: return upgraded
			doc.payload=upgraded.payload
			doc.checksum=doc.payload.sha256_text()
		doc.config_hash=_save_fingerprint()  # 同版整理在下方按可走位置进行
	if not doc.get("config_hash") is String or doc.config_hash!=_save_fingerprint() or not doc.get("payload") is String: return _fail("save_version_or_config")
	if not doc.get("checksum") is String or doc.checksum!=doc.payload.sha256_text(): return _fail("save_checksum")
	if _is_clear_farm(): doc.payload=_settle_relayout(doc.payload,layout_only)
	var payload_doc=_parse_json(doc.payload)
	if not payload_doc is Dictionary or not payload_doc.get("config") is Dictionary or not Ledger._id(payload_doc.config.get("save_id")): return _fail("invalid_save_identity")
	var candidate=_ledger(payload_doc.config.save_id); var r=candidate.load_json(doc.payload)
	if not r.ok: return r
	var s=candidate.domain_snapshot(NS)
	for key in ["commands","active_fish","active_battle","last_fish","last_battle","last_day_end","position","hay_store","fishing_state"]:
		if not s.has(key): return _fail("invalid_game_state")
	if not s.commands is Dictionary or not s.active_fish is String or not s.active_battle is String or s.active_fish!="" or s.active_battle!="" or not s.position is Array or s.position.size()!=2: return _fail("invalid_game_state")
	if not _valid_last_fish(s.last_fish) or not _valid_last_battle(s.last_battle): return _fail("invalid_activity_result")
	var protocol=candidate.resource_snapshot()
	var required_count=int(protocol.committed_seq)-maxi(1,int(protocol.compacted_through))
	if s.commands.size()!=required_count: return _fail("command_window_mismatch")
	for seq in range(maxi(2,int(protocol.compacted_through)+1),int(protocol.committed_seq)+1):
		if not s.commands.has("seq:%d" % seq): return _fail("command_window_gap")
	for op in s.commands:
		var entry=s.commands[op]
		if not Ledger._id(op) or not entry is Dictionary or not entry.get("fingerprint") is String or entry.fingerprint.length()!=64 or not entry.get("result") is Dictionary: return _fail("invalid_command_receipt")
		for ch in entry.fingerprint:
			if not ch in "0123456789abcdef": return _fail("invalid_command_fingerprint")
	for n in s.position:
		if not (n is float or n is int) or not is_finite(float(n)): return _fail("invalid_position")
	if _is_clear_farm():
		if not _valid_clearing(s.get("clearing")): return _fail("invalid_clearing_state")
		if s.has("farm_stumps") and not _valid_farm_stumps(s.farm_stumps,s.clearing.cleared,1000000): return _fail("invalid_clearing_state")
		if s.has("fruit_stumps") and not _valid_fruit_stumps(s.fruit_stumps,s.get("orchard",{}).get("trees",{}),1000000): return _fail("invalid_clearing_state")
		if s.has("furniture_on") and not FurnitureSwitch.valid_states(s.furniture_on): return _fail("invalid_furniture_state")  # 家具开关（2026-11-16）
		# Saves from before areas existed have no area field and are on the farm.
		var saved_area=s.get("area",World.FARM)
		if not saved_area is String or not (World.AREAS.has(saved_area) or TileMaps.has(saved_area)): return _fail("invalid_area")
		var saved_at=Vector2(s.position[0],s.position[1])
		# 清开的关卡（2026-11-07）：编号要认得、不重复。
		if s.has("big_obstacles") and not _valid_big_obstacles(s.big_obstacles): return _fail("invalid_big_obstacles")
		if s.has("gates") and (not s.gates is Array or s.gates.any(func(g): return not g is String or not World.GATES.has(g) or s.gates.count(g)>1)): return _fail("invalid_gates")
		if s.has("gate_days") and (not s.gate_days is Dictionary or s.gate_days.keys().any(func(g): return not g is String or not World.GATES.has(g) or not g in s.get("gates",[])) or s.gate_days.values().any(func(v): return not Ledger._integer(v,1,1000000))): return _fail("invalid_gates")
		if _barn_blocks_walk(s,saved_area,saved_at) or not ((TileMaps.walkable(saved_area,saved_at) or World.gate_at(saved_area,saved_at,s.get("gates",[]))!="") if TileMaps.has(saved_area) else World.walkable(saved_area,saved_at,s.clearing.cleared)): return _fail("invalid_position")
		if s.has("tile_maps") and (not s.tile_maps is Dictionary or s.tile_maps.keys().any(func(k): return not s.tile_maps[k] is Dictionary or s.tile_maps[k].get("map_id")!=k or TileMaps.check_changes(s.tile_maps[k])!="")): return _fail("invalid_tile_maps")
		if s.has("stats") and (not s.stats is Dictionary or s.stats.keys().any(func(k): return not k in ["harvested","fish","cooked","battles_won"]) or s.stats.values().any(func(v): return not Ledger._integer(v,0,1000000000))): return _fail("invalid_stats")
		if s.has("achievements") and (not s.achievements is Dictionary or s.achievements.keys().any(func(k): return not Achievements.LIST.any(func(row): return row[0]==k)) or s.achievements.values().any(func(v): return not Ledger._integer(v,1,1000000))): return _fail("invalid_achievements")
		if s.has("letters") and (not s.letters is Dictionary or s.letters.values().any(func(v): return not Ledger._integer(v,1,1000000))): return _fail("invalid_letters")
		if s.has("festivals") and (not s.festivals is Array or s.festivals.any(func(v): return not Ledger._integer(v,1,1000000))): return _fail("invalid_festivals")
		if s.has("mail") and (not s.mail is Dictionary or not s.mail.get("box",{}) is Dictionary or not s.mail.get("open",{}) is Dictionary or not s.mail.get("rel",{}) is Dictionary or s.mail.get("box",{}).keys().any(func(k): return NpcMail.letter(str(k)).is_empty() or not Ledger._integer(s.mail.box[k],1,1000000)) or s.mail.get("open",{}).values().any(func(v): return not Ledger._integer(v,1,1000000)) or s.mail.get("rel",{}).keys().any(func(k): return not k in Village.ids() or not s.mail.rel[k] is Array or s.mail.rel[k].size()!=2)): return _fail("invalid_mail")
		if s.has("wish_appointments") and (not s.wish_appointments is Dictionary or s.wish_appointments.keys().any(func(k): return not k in Village.ids() or not s.wish_appointments[k] is Dictionary or not Ledger._integer(s.wish_appointments[k].get("day"),1,1000000) or not Ledger._integer(s.wish_appointments[k].get("star"),1,19) or not Ledger._integer(s.wish_appointments[k].get("from"),0,1560) or not Ledger._integer(s.wish_appointments[k].get("to"),0,1560) or Village.place(str(s.wish_appointments[k].get("place",""))).is_empty())): return _fail("invalid_wish_appointments")
		if s.has("main_story") and not _valid_main_story(s.main_story): return _fail("invalid_main_story")
		if s.has("profile") and not _valid_profile(s.profile): return _fail("invalid_profile")
		if s.has("boat") and not Ledger._integer(s.boat,1,1000000): return _fail("invalid_boat")
		if s.has("villager_hints") and (not s.villager_hints is Dictionary or s.villager_hints.keys().any(func(k): return not VillagerHints.known(str(k))) or s.villager_hints.values().any(func(v): return not Ledger._integer(v,1,1000000))): return _fail("invalid_villager_hints")
		if s.has("letter_pending") and (not s.letter_pending is Dictionary or s.letter_pending.keys().any(func(id): return not s.get("letters",{}).has(id) or not Ledger._integer(s.letter_pending[id],1,1000000))): return _fail("invalid_letter_pending")
		if s.has("festival_games") and (not s.festival_games is Dictionary or s.festival_games.size()>400 or s.festival_games.keys().any(func(k): return not FestivalGames.valid_record(k,s.festival_games[k]))): return _fail("invalid_festival_games")
		if s.has("festival_crafted") and not _valid_festival_crafted(s.festival_crafted): return _fail("invalid_festival_crafted")
		if s.has("festival_album") and not FestivalYears.valid_album(s.festival_album): return _fail("invalid_festival_album")
		if s.has("festival_harvested") and not _valid_festival_harvested(s.festival_harvested): return _fail("invalid_festival_harvested")
		if s.has("first_harvest_day") and not Ledger._integer(s.first_harvest_day,1,1000000): return _fail("invalid_first_harvest_day")
		if s.has("gift_log") and not _valid_gift_log(s.gift_log): return _fail("invalid_gift_log")
		if s.has("tonics") and (not s.tonics is Array or s.tonics.size()>Config.TONIC_DISHES.size() or s.tonics.any(func(id): return not id is String or not id in Config.TONIC_DISHES)): return _fail("invalid_tonics")
		if s.has("stamina_applied") and not Ledger._integer(s.stamina_applied,0,1000): return _fail("invalid_stamina_applied")
		if s.has("visited") and (not s.visited is Array or s.visited.any(func(a): return not a is String or not World.AREAS.has(a))): return _fail("invalid_visited")
		if s.has("chronicle") and (not s.chronicle is Dictionary or not Ledger._keys(s.chronicle,s.chronicle.keys()) or s.chronicle.keys().any(func(k): return not k in CHRONICLE_CHAPTERS) or s.chronicle.values().any(func(v): return not Ledger._integer(v,1,1000000))): return _fail("invalid_chronicle")
	if not s.get("progression") is Dictionary or not Ledger._integer(s.progression.get("last_parent_seq"),1,int(protocol.committed_seq)): return _fail("invalid_progression_parent")
	var validated_domains=_domains(s,candidate.save_id)
	if not validated_domains.ok: return validated_domains
	var trimmed=s.duplicate(true)
	_trim_history(trimmed,int(protocol.compacted_through))
	if Ledger._encode(trimmed)!=Ledger._encode(s): return _fail("unretired_domain_history")
	for domain in ["commerce","production"]:
		for op in s[domain].operations:
			if not op.begins_with("seq:") or not op.substr(4).is_valid_int() or int(op.substr(4))>protocol.committed_seq: return _fail("invalid_domain_sequence")
	# All subsequent checks are read-only; reuse this exact validated candidate.
	var d=validated_domains
	if s.has("fish_rewards"):
		if not _is_clear_farm() or not s.fish_rewards is Dictionary: return _fail("invalid_fish_rewards")
		for milestone in s.fish_rewards:
			if not milestone is String or not FISH_BOOK_REWARDS.has(milestone) or not Ledger._integer(s.fish_rewards[milestone],1,int(d.clock.snapshot().day)) or not _fish_milestone_met(milestone,d.progression_view.catalog): return _fail("invalid_fish_rewards")
			if milestone=="9" and int(s.production.tools.rod)<1: return _fail("invalid_fish_rewards")
	if s.has("mail") and not NpcMail.valid_saved(s.mail,int(d.clock.snapshot().day)): return _fail("invalid_mail")
	if s.has("machines") and not _valid_machines(s.machines,s,int(d.clock.snapshot().day)): return _fail("invalid_machines")
	if s.has("chests") and not _valid_chests(s.chests,s): return _fail("invalid_chests")
	if s.has("errand") and (not _is_clear_farm() or not s.errand is Dictionary or s.errand.size()!=(4 if s.errand.has("id") else 3) or not Ledger._id(s.errand.get("id","legacy")) or not Ledger._integer(s.errand.get("day"),2,int(d.clock.snapshot().day)) or not s.errand.get("found") is bool or not s.errand.get("done") is bool): return _fail("invalid_errand")
	if s.has("layout") and (not _is_clear_farm() or not Layout.valid(s.layout,Config.items())): return _fail("invalid_layout")
	if s.has("backpack") and (not _is_clear_farm() or not Ledger._integer(s.backpack,1,Layout.LEVELS.size()-1)): return _fail("invalid_backpack")
	if s.has("altars") and not _valid_altars(s.altars): return _fail("invalid_altars")
	if s.has("pet_fetch") and (not _is_clear_farm() or not s.pet_fetch is Dictionary or s.pet_fetch.size()!=1 or not Ledger._integer(s.pet_fetch.get("day"),1,int(d.clock.snapshot().day))): return _fail("invalid_pet_fetch")
	if s.has("leaves_searched") and not _valid_leaves_searched(s.leaves_searched,int(d.clock.snapshot().day)): return _fail("invalid_leaves")
	for field in ["shallow_searches","log_rolls","hollow_peeks"]:
		if s.has(field) and not _valid_spot_searches(field,s[field],int(d.clock.snapshot().day)): return _fail("invalid_spot_searches")
	if s.has("fled_points") and not (_is_clear_farm() and s.fled_points is Dictionary and s.fled_points.size()==2 and Ledger._integer(s.fled_points.get("day"),1,int(d.clock.snapshot().day)) and s.fled_points.get("used") is Array and not s.fled_points.used.is_empty() and s.fled_points.used.all(func(p): return p is String and InsectLife.sites(InsectLife.CAPTURE_VERSION).has(p))): return _fail("invalid_fled_points")
	if s.has("lamps") and not _valid_lamps(s.lamps,int(d.clock.snapshot().day)): return _fail("invalid_lamps")
	if s.has("traps") and not _valid_traps(s.traps,int(d.clock.snapshot().day)): return _fail("invalid_traps")
	if s.has("insect_trades") and not (_is_clear_farm() and s.insect_trades is Dictionary and s.insect_trades.size()==2 and Ledger._integer(s.insect_trades.get("week"),0,(int(d.clock.snapshot().day)-1)/7) and s.insect_trades.get("npcs") is Array and not s.insect_trades.npcs.is_empty() and s.insect_trades.npcs.all(func(n): return n is String and Config.VILLAGER_DUELS.has(n))): return _fail("invalid_insect_trades")
	if s.has("mine") and not _valid_mine(s.mine,candidate.save_id): return _fail("invalid_mine")
	if s.has("old_mine") and not _valid_old_mine(s.old_mine,candidate.save_id): return _fail("invalid_old_mine")
	if s.has("amber_pieces") and not (s.amber_pieces is Dictionary and not s.amber_pieces.is_empty() and s.amber_pieces.keys().all(func(k): return k is String and not InsectLife.amber_piece(k).is_empty() and Ledger._integer(s.amber_pieces[k],1,9999))): return _fail("invalid_amber_pieces")
	if s.has("specimens") and not (s.specimens is Dictionary and not s.specimens.is_empty() and s.specimens.keys().all(func(k): return k is String and not InsectLife.amber_set(k).is_empty() and Ledger._integer(s.specimens[k],1,9999))): return _fail("invalid_specimens")
	if s.has("fusion_book") and not (s.fusion_book is Dictionary and not s.fusion_book.is_empty() and s.fusion_book.keys().all(func(k): return k is String and k.get_slice_count("|")==2 and not InsectLife.metadata(k.get_slice("|",0)).is_empty() and not InsectLife.metadata(k.get_slice("|",1)).is_empty() and _valid_fusion_record(s.fusion_book[k],int(d.clock.snapshot().day)))): return _fail("invalid_fusion_book")
	if s.has("npc_gifts") and not (s.npc_gifts is Dictionary and not s.npc_gifts.is_empty() and s.npc_gifts.keys().all(func(k): return Config.NPC_GIFTS.has(k) and Ledger._integer(s.npc_gifts[k],1,int(d.clock.snapshot().day)))): return _fail("invalid_npc_gifts")
	for origin in s.insect_ecology.origins.values():
		if origin.get("kind","")=="gift" and (not Config.NPC_GIFTS.has(origin.gift) or InsectLife.Catalog.species_id(str(Config.NPC_GIFTS[origin.gift].species))!=origin.species or int(Config.NPC_GIFTS[origin.gift].level)!=int(origin.level) or not s.get("npc_gifts",{}).has(origin.gift)): return _fail("invalid_gift_insect")
	if s.has("bush_searches") and not _valid_bush_searches(s.bush_searches,candidate.save_id,int(d.clock.snapshot().day)): return _fail("invalid_bush_searches")
	if s.has("tree_shakes") and not _valid_tree_shakes(s.tree_shakes,int(d.clock.snapshot().day)): return _fail("invalid_tree_shakes")
	if s.has("honey_trees") and not _valid_honey_trees(s.honey_trees,s,int(d.clock.snapshot().day)): return _fail("invalid_honey_trees")
	if s.has("trainer_run") and not _valid_trainer_run(s.trainer_run,int(d.clock.snapshot().day),s.insects.bugs): return _fail("invalid_trainer_run")
	for origin in s.insect_ecology.origins.values():
		if origin.get("kind","")=="won" and str(origin.get("trainer","")).begins_with("dojo_") and not _dojo_prize_ok(origin): return _fail("invalid_won_insect")
		if origin.get("kind","")=="won" and not str(origin.get("trainer","")).begins_with("dojo_") and not Config.TRAINERS.get(origin.trainer,{}).get("team",[]).any(func(e): return InsectLife.Catalog.species_id(str(e[0]))==origin.species and int(e[1])==int(origin.level)): return _fail("invalid_wager_insect")
	if s.has("trainers_beaten") and not _valid_trainers_beaten(s.trainers_beaten,int(d.clock.snapshot().day)): return _fail("invalid_trainers_beaten")
	if s.has("duel_run") and not _valid_duel_run(s.duel_run,int(d.clock.snapshot().day)): return _fail("invalid_duel_run")
	if s.has("gu_jars") and not _valid_gu_jars(s.gu_jars,s,d,int(d.clock.snapshot().day)): return _fail("invalid_gu_jars")
	if s.has("decor") and not _valid_decor(s.decor,int(d.production.snapshot().house)): return _fail("invalid_decor")
	if s.has("pet_pack") and (not s.pet_pack is Array or s.pet_pack.is_empty() or s.pet_pack.size()>8 or s.pet_pack.any(func(st): return not st is Dictionary or not Config.has_item(str(st.get("id",""))) or not Ledger._integer(st.get("quality"),0,3) or not Ledger._integer(st.get("quantity"),1,100000))): return _fail("invalid_pet_pack")
	if s.has("charm") and (not s.charm is Dictionary or s.charm.size()!=2 or not Config.CHARMS.has(str(s.charm.get("id",""))) or not Ledger._integer(s.charm.get("day"),1,int(d.clock.snapshot().day))): return _fail("invalid_charm")
	if s.has("pet_errands") and (not s.pet_errands is Dictionary or not Ledger._integer(s.pet_errands.get("day"),1,int(d.clock.snapshot().day)) or not Ledger._integer(s.pet_errands.get("count"),1,3)): return _fail("invalid_pet_errands")
	if s.has("duels") and not _valid_duels(s.duels,int(d.clock.snapshot().day)): return _fail("invalid_duels")
	if s.has("dojo") and not _valid_dojo(s.dojo,int(d.clock.snapshot().day),d,s.insects.bugs): return _fail("invalid_dojo")
	if s.has("insect_training") and not _valid_insect_training(s.insect_training,s.insects.bugs,int(d.clock.snapshot().day)): return _fail("invalid_insect_training")
	if s.has("insect_names") and not InsectNames.valid_book(s.insect_names): return _fail("invalid_insect_names")
	if s.has("insect_cage") or s.has("insect_boxes"):
		if not _valid_insect_boxes(s,d): return _fail("invalid_insect_boxes")
	if s.has("museum") and not _valid_museum(s.museum,int(d.clock.snapshot().day)): return _fail("invalid_museum")
	if s.has("insect_porch") and (not _cage_mode(s) or not s.insect_porch is Dictionary or s.insect_porch.is_empty() or s.insect_porch.keys().any(func(k): return s.get("insect_storage",{}).has(k))): return _fail("invalid_insect_porch")
	if (s.has("insect_storage") or s.has("insect_porch")) and not _valid_insect_storage(s.get("insect_storage",{}).merged(s.get("insect_porch",{})),s,d,int(d.clock.snapshot().day),str(candidate.save_id)): return _fail("invalid_insect_storage")
	if s.has("puddle_scoops") and not _valid_puddle_scoops(s.puddle_scoops,s,d.clock,int(d.clock.snapshot().day)): return _fail("invalid_puddle_scoops")
	if s.has("stone_flips") and not _valid_stone_flips(s.stone_flips,candidate.save_id,int(d.clock.snapshot().day)): return _fail("invalid_stone_flips")
	if s.has("barn_repair") and not _valid_barn_repair(s.barn_repair,int(d.clock.snapshot().day)): return _fail("invalid_barn_repair")
	if s.has("greenhouse") and not _valid_greenhouse(s.greenhouse,s,int(d.clock.snapshot().day)): return _fail("invalid_greenhouse")
	if s.has("review_rules_day") and not Ledger._integer(s.review_rules_day,1,int(d.clock.snapshot().day)): return _fail("invalid_review_rules_day")
	if s.has("home_layout") and not Ledger._integer(s.home_layout,1,1): return _fail("invalid_home_layout")
	if s.has("seed_bag") and not Ledger._integer(s.seed_bag,1,1): return _fail("invalid_seed_bag")
	if s.has("drawer") and not Ledger._integer(s.drawer,1,1): return _fail("invalid_drawer")
	if s.has("ground_drops") and not _valid_ground_drops(s.ground_drops,int(d.clock.snapshot().day)): return _fail("invalid_ground_drops")
	if s.has("guide") and not _valid_guide(s.guide,int(d.clock.snapshot().day)): return _fail("invalid_guide")
	if s.has("debris") and (not _is_clear_farm() or not WildDebris.valid(s.debris,int(d.clock.snapshot().day))): return _fail("invalid_debris")
	if s.has("rod_gift") and (not _is_clear_farm() or not Ledger._integer(s.rod_gift,1,int(d.clock.snapshot().day))): return _fail("invalid_rod_gift")
	if s.has("gear_wear") and not _valid_gear_wear(s.gear_wear): return _fail("invalid_gear_wear")
	if s.has("rod_gear") and not _valid_rod_gear(s.rod_gear): return _fail("invalid_rod_gear")
	if s.has("rod_bait_gift") and (not _is_clear_farm() or not Ledger._integer(s.rod_bait_gift,1,int(d.clock.snapshot().day))): return _fail("invalid_rod_bait_gift")
	if s.has("insect_kit") and (not _is_clear_farm() or not Ledger._integer(s.insect_kit,1,int(d.clock.snapshot().day))): return _fail("invalid_insect_kit")
	if s.has("herb_picks") and not _valid_herb_picks(s.herb_picks,candidate.save_id,int(d.clock.snapshot().day),int(s.get("review_rules_day",0))): return _fail("invalid_herb_picks")
	if s.has("wind_drops") and not _valid_wind_drops(s.wind_drops,s,d.clock,str(candidate.save_id)): return _fail("invalid_wind_drops")
	if s.has("pet_dug") and not _valid_pet_dug(s.pet_dug,int(d.clock.snapshot().day)): return _fail("invalid_pet_dug")
	if s.has("day_money") and (not s.day_money is Dictionary or s.day_money.size()!=3 or not Ledger._integer(s.day_money.get("day"),int(d.clock.snapshot().day),int(d.clock.snapshot().day)) or not Ledger._integer(s.day_money.get("earned")) or not Ledger._integer(s.day_money.get("spent"))): return _fail("invalid_day_money")
	if s.has("lightning") and not _valid_lightning(s.lightning,s,int(d.clock.snapshot().day)): return _fail("invalid_lightning")
	if s.has("wild_trees") and not _valid_wild_trees(s.wild_trees,int(d.clock.snapshot().day)): return _fail("invalid_wild_trees")
	if s.has("season_orders") and not _valid_season_orders(s.season_orders,d.clock,str(candidate.save_id)): return _fail("invalid_season_orders")
	if s.has("naturalist") and not _valid_naturalist(s.naturalist,int(d.clock.snapshot().day)): return _fail("invalid_naturalist")
	if s.has("trader") and (not _is_clear_farm() or not BoatTraderDomain.valid_state(BoatTraderConfig.all(),s.trader,int(d.clock.snapshot().day))): return _fail("invalid_trader")
	if not FarmFishing.validate_state(s.fishing_state,candidate.save_id,int(protocol.committed_seq),s.active_fish,s.last_fish):return _fail("invalid_fishing_state")
	if not _valid_fishing_links(s,candidate.save_id,protocol,int(d.clock.snapshot().day)):return _fail("fishing_history_mismatch")
	if s.fishing_state.last.get("origin") is String and s.fishing_state.last.origin=="source_farm" and s.last_fish.caught:
		var caught_species=s.fishing_state.last.encounter.species_id
		# 钓到杂物（2026-11-10）：进背包的是杂物，不进鱼图鉴。
		if str(s.fishing_state.last.get("junk",""))!="":
			if not s.acquisition_history.known_items.has(str(s.fishing_state.last.junk)):return _fail("fishing_catalog_mismatch")
		elif not d.progression_view.catalog.has(caught_species) or not s.acquisition_history.known_items.has(caught_species):return _fail("fishing_catalog_mismatch")
	var acquisition=_acquisition();var facts=acquisition.facts(candidate.resource_snapshot().slots,s,d.progression_view.catalog)
	if not facts.ok:return facts
	if not acquisition.consistent(s.acquisition_history,facts.items,facts.species):return _fail("acquisition_facts_mismatch")
	if not acquisition.valid_provenance(s.acquisition_history,int(protocol.committed_seq),int(protocol.compacted_through),s.commands):return _fail("invalid_first_provenance")
	for op in s.commands:
		var stored=s.commands[op].result
		if stored.get("action")=="order_deliver" and (not stored.get("season_order") is Dictionary or not s.get("season_orders",{}).has(str(stored.season_order.get("key","")))): return _fail("invalid_order_receipt")
		if stored.get("action")=="naturalist_claim" and (not stored.get("naturalist_chapter") is String or not s.get("naturalist",{}).get("claimed",{}).has(stored.naturalist_chapter)): return _fail("invalid_naturalist_receipt")
		if stored.get("action")=="naturalist_donate" and (not stored.get("specimen") is String or not s.get("naturalist",{}).get("donated",{}).has(stored.specimen)): return _fail("invalid_naturalist_receipt")
		if stored.get("action")=="fish_book_claim":
			if not stored.get("fish_reward") is String or not s.get("fish_rewards",{}).has(stored.fish_reward): return _fail("invalid_fish_reward_receipt")
		if stored.has("achievements"):
			if not stored.achievements is Array or stored.achievements.is_empty():return _fail("invalid_achievement_receipt")
			var seen={}
			for id in stored.achievements:
				if not id is String or seen.has(id) or not s.get("achievements",{}).has(id):return _fail("invalid_achievement_receipt")
				seen[id]=true
		var terminal=_fish_terminal_receipt(stored)
		if stored.has("catch_context") or (stored.get("action") is String and stored.action=="fish_finish") or (not terminal.is_empty() and _valid_last_fish(terminal)):
			if not _valid_last_fish(terminal) or terminal.is_empty() or not FarmFishing.result_species(stored,int(op.substr(4)),s.fishing_state,candidate.save_id).ok:return _fail("invalid_fish_receipt_context")
		if stored.has("acquisitions"):
			if not acquisition.valid_events(stored.acquisitions,s.acquisition_history,candidate.save_id,int(op.substr(4))):return _fail("invalid_acquisition_receipt")
			if not _acquisition_source_matches(stored,candidate.save_id,acquisition,int(op.substr(4)),s.fishing_state):return _fail("acquisition_outcome_mismatch")
			for event in stored.acquisitions:
				var expected=_acquisition_event(event)
				if event.name!=expected.name or Ledger._encode(event.content_id)!=Ledger._encode(expected.content_id):return _fail("invalid_acquisition_receipt")
	# 上一场对战的获胜者不再要求还在虫库里（2026-11-13 三年试玩：赢了的虫后来被押掉、喂蛊瓮、供奉、放生、换走以后，
	# 这条记录还指着它，存档再也读不回来 invalid_battle_winner）。记录只用来显示结果，格式在 _valid_last_battle 里照样检查。
	if d.clock.snapshot().stamina!=candidate.resource_snapshot().stamina: return _fail("stamina_mismatch")
	if candidate.resource_snapshot().money>Economy.Rules.LIMIT-int(s.commerce.pending): return _fail("wallet_pending_overflow")
	_seated={}  # 成功读档后站着，拒绝读档时保留当前坐姿。
	_save_id=candidate.save_id
	ledger=candidate; player_position=Vector2(s.position[0],s.position[1]); _area=str(s.get("area",World.FARM)) if _is_clear_farm() else World.FARM; _visited={World.FARM:true}; _weather_cache={"day":0,"seen":{}}
	if World.AREAS.has(_area): _visited[_area]=true
	for a in s.get("visited",[]): _visited[a]=true
	_fish_capacity_rejected=""; fishing_session=null; battle_arena=null; _elapsed=0
	_festival_activity_pending=0.0; _festival_activity_key=""
	_apply_profile()
	return {"ok":true,"migrated_from":migrated_from,"source_file_unchanged":true,"migration_backup":migration_backup}
func advance_time(real_delta: float, paused: bool = false) -> Dictionary:
	if ledger==null: return _fail("no_game")
	if not is_finite(real_delta) or real_delta<0 or real_delta>86400: return _fail("invalid_delta")
	if paused: return {"ok":true}
	# Decode once per ledger generation, not once per frame. Persisted fractional
	# remainder participates in the same tick boundary as an uninterrupted session.
	var timing=_timing_state()
	if not timing.get("ok",false): return timing
	if timing.get("stamp_active",false) or (timing.get("festival_fishing_key","")!="" and float(timing.get("festival_elapsed",0.0))+_festival_activity_pending<FestivalGames.FISHING_SECONDS): return {"ok":true}
	if timing.busy and not _fish_waiting(timing): return {"ok":true}
	_elapsed+=real_delta
	if not timing.pending and _elapsed+timing.remainder<timing.interval-0.00000001: return {"ok":true}
	# 2026-11-07 卡顿修复：复用这一版账本已经建好的域（原来每过 10 分钟整份重建一次），推进时钟、牧场后记到新账本名下。
	var d=_domains_for_tick()
	if not d.ok: return d
	_tick_domains={}
	var applied_elapsed=minf(_elapsed,86400.0)
	# 冰雹只在露天扣血：屋里和伏流洞（有岩顶）不算（2026-11-11）
	var r=d.clock.advance_real(applied_elapsed,not World.sheltered(_area))
	if not r.ok:
		_live_village_cache={}
		return r
	# Time is not an economic operation and creates no receipt; still candidate-validated.
	# 2026-11-07 卡顿修复：照原样复制账本、只换时钟和牧场两项（原来整份转成文本再读回校验，二十毫秒左右）。
	var changes := {}
	r=_advance_livestock(d,changes,_state_ro())
	if not r.ok:
		_live_village_cache={}
		return r
	changes.merge({"clock":d.clock.to_json(),"livestock":JSON.parse_string(JSON.stringify(d.livestock.snapshot()))})
	r=ledger.with_domain_fields(NS,changes)
	if not r.ok:
		_live_village_cache={}
		return r
	var candidate=r.ledger
	var previous=ledger
	var held_elapsed=_elapsed
	var view_was_current=_view_ledger_id==previous.get_instance_id() and not _view_cache.is_empty()
	ledger=candidate
	_canon_carry(previous.get_instance_id(),changes.keys())
	if not d.clock.snapshot().pending.is_empty():
		# The timed candidate already contains this elapsed time. Do not apply it
		# a second time while writing the next-day autosave inside command(sleep).
		_elapsed=0
		# 等鱼咬钩时到了半夜累倒（2026-11-12）：先收竿作废这一竿（同放弃，体力和饵不退），再睡。
		var waiting_fish=str(_sfield("active_fish",""))
		if waiting_fish!="":
			var dropped=command("activity_discard",{"session_id":waiting_fish})
			if not dropped.ok:
				ledger=previous
				_elapsed=held_elapsed
				return dropped
		r=command("sleep",{"expected_day":int(d.clock.snapshot().day),"operation_id":"day_end:%d" % int(d.clock.snapshot().day),"request_seq":ledger.resource_snapshot().committed_seq+1,"save_id":_save_id})
		if not r.ok:
			ledger=previous
			_elapsed=held_elapsed
		return r
	_elapsed=maxf(0,held_elapsed-applied_elapsed)
	# 视图缓存还属于刻度之前的账本：登记起来，下一次取视图走轻量路径（见 _view_for_tick）。
	if view_was_current and not changes.has("debris"):
		_view_tick_source=previous.get_instance_id(); _view_tick_target=ledger.get_instance_id(); _view_tick_day=int(d.clock.snapshot().day)
	else: _view_tick_target=-1
	# 时钟、牧场从新账本读回（和重建时一模一样），留给下一次推进和重建视图用。
	# 2026-11-15：只取这两项（原来整份复制存档）。
	if d.clock.load_json(str(_sfield("clock",""))).ok and d.livestock.load_snapshot(_sfield("livestock",{})).ok: _tick_domains={"ledger":ledger.get_instance_id(),"d":d}
	return {"ok":true}
## 活动计时由会话持有并保存；界面只传未乘世界钟速的活动秒及暂停状态。
## 帧间小数留在会话，每满一秒落账；命令、保存和到时前刷入余量，避免每帧复制和编码整份账本。
var _festival_activity_pending := 0.0
var _festival_activity_key := ""
func advance_festival_activity(real_delta: float, paused: bool = false) -> Dictionary:
	if ledger==null: return _fail("no_game")
	if not is_finite(real_delta) or real_delta<0.0 or real_delta>86400.0: return _fail("invalid_delta")
	if paused or real_delta==0.0: return {"ok":true}
	var timing=_timing_state()
	if not timing.get("ok",false): return timing
	var key=str(timing.get("festival_stamp_key",timing.get("festival_fishing_key","")))
	var limit: float = INF if timing.get("stamp_active",false) else FestivalGames.FISHING_SECONDS
	if key=="" or float(timing.get("festival_elapsed",0.0))>=limit: return {"ok":true}
	if _festival_activity_key!=key:
		_festival_activity_key=key; _festival_activity_pending=0.0
	_festival_activity_pending=minf(limit-float(timing.festival_elapsed),_festival_activity_pending+real_delta)
	if float(timing.festival_elapsed)+_festival_activity_pending>=limit: return _flush_festival_activity()
	if _festival_activity_pending>=1.0: return _flush_festival_activity(false)
	return {"ok":true}
func _flush_festival_activity(all_seconds: bool = true) -> Dictionary:
	if _festival_activity_pending<=0.0: return {"ok":true}
	var timing=_timing_state()
	if not timing.get("ok",false): return timing
	var key=str(timing.get("festival_stamp_key",timing.get("festival_fishing_key","")))
	if key=="" or key!=_festival_activity_key:
		_festival_activity_pending=0.0; _festival_activity_key=""
		return {"ok":true}
	var seconds=_festival_activity_pending if all_seconds else floorf(_festival_activity_pending)
	if seconds<=0.0: return {"ok":true}
	var games: Dictionary=_sfield("festival_games",{}).duplicate(true)
	var attempt: Dictionary=games[key].practice if timing.get("stamp_practice",false) else games[key]
	var limit: float = INF if timing.get("stamp_active",false) else FestivalGames.FISHING_SECONDS
	attempt.elapsed_seconds=minf(limit,float(timing.festival_elapsed)+seconds)
	var old_id=ledger.get_instance_id()
	var changed=ledger.with_domain_fields(NS,{"festival_games":games})
	if not changed.ok: return changed
	ledger=changed.ledger
	_canon_carry(old_id,["festival_games"])
	# 只改节日计时，没有改领域规则和普通时钟；沿用已有只读缓存。
	if int(_tick_domains.get("ledger",-1))==old_id: _tick_domains.ledger=ledger.get_instance_id()
	_time_ledger_id=ledger.get_instance_id()
	_time_cache.festival_elapsed=attempt.elapsed_seconds
	_festival_activity_pending=maxf(0.0,_festival_activity_pending-seconds)
	return {"ok":true}
## 只读的查询（各种状态、窗口要的数据）也都用它，不再各自整份重建；要拿域做演算的报价、制作预览、钓鱼准备照旧各自重建。
## 这一版账本已经建好的域（2026-11-07 卡顿修复）：重建视图只读；推进时间只推进时钟和牧场；命令从这里拿走自己改，成功后再记回新账本名下。
var _tick_domains={}
const TICK_NO_REUSE=["sleep","fish_start","fish_finish","fish_free_slot","activity_discard","battle_start","battle_finish"]
func _take_tick_domains(s: Dictionary) -> Dictionary:
	if int(_tick_domains.get("ledger",-1))==ledger.get_instance_id():
		var d: Dictionary=_tick_domains.d
		var fp=int(_tick_fp.fp) if int(_tick_fp.get("ledger",-1))==int(_tick_domains.ledger) else _domains_fingerprint(d)
		_tick_fp={}
		_taken_domains={"ledger":_tick_domains.ledger,"d":d,"fp":fp}
		_tick_domains={}
		# 重建视图把这几个对象借给了村民投影的缓存；命令要改它们，先断开，免得命令失败时留下改了一半的对象。
		if _live_village_cache.get("village")==d.village: _live_village_cache={}
		_daily_context(d)
		return d
	var built=_domains(s)
	if built.get("ok",false): _taken_domains={"ledger":ledger.get_instance_id(),"d":built,"fp":_domains_fingerprint(built)}
	return built
## 缓存的域过了一夜（睡觉的命令把日子推到第二天）以后，每天刷新的点位要跟着换到这一天。
func _daily_context(d: Dictionary) -> void:
	if _is_clear_farm() and d.get("clock")!=null: ClearMap.daily_context(InsectLife.seed_for(_save_id),int(d.clock.snapshot().day))
func _domains_for_tick() -> Dictionary:
	var id=ledger.get_instance_id()
	if int(_tick_domains.get("ledger",-1))==id:
		_daily_context(_tick_domains.d)
		return _tick_domains.d
	var d=_domains(_snapshot())
	if d.ok: _tick_domains={"ledger":id,"d":d}
	return d

## 等鱼咬钩时时间照走（用户 2026-11-12 定）：钓鱼只有拉扯小游戏（FIGHT）和收尾时停，浮漂在水里等鱼、鱼试探、咬钩时照常走；斗虫照旧停。
func _fish_waiting(timing: Dictionary) -> bool:
	return not timing.get("battle",false) and fishing_session!=null and str(fishing_session._state) in ["WAIT","TEASE","BITE"]

func _timing_state() -> Dictionary:
	if _time_ledger_id==ledger.get_instance_id() and not _time_cache.is_empty(): return _time_cache
	# 2026-11-13 性能：每个命令之后账本换代，这里原来取整份快照（深拷全部存档，约 90 毫秒，玩家每做一个动作下一帧就卡一下），
	# 现在只取用到的几项。
	var s={"clock":ledger.domain_field(NS,"clock"),"active_fish":ledger.domain_field(NS,"active_fish",""),"active_battle":ledger.domain_field(NS,"active_battle",""),"festival_games":ledger.domain_field(NS,"festival_games",{})}
	if s.festival_games==null: s.festival_games={}
	if not s.get("clock") is String: return _fail("invalid_clock_state")
	var parsed=JSON.parse_string(s.clock)
	if not parsed is Dictionary or not parsed.get("state") is Dictionary: return _fail("invalid_clock_state")
	var interval=float(Clock.SPEEDS[Clock.defaults().speed])
	if not _finite_number(parsed.state.get("remainder"),0,interval) or parsed.state.remainder>=interval or not parsed.state.get("pending") is Dictionary: return _fail("invalid_clock_state")
	_time_ledger_id=ledger.get_instance_id()
	_time_cache={"ok":true,"remainder":float(parsed.state.remainder),"interval":interval,"pending":not parsed.state.pending.is_empty(),"busy":s.get("active_fish","")!="" or s.get("active_battle","")!="","battle":s.get("active_battle","")!=""}
	if _is_clear_farm():
		var day=int(parsed.state.day)
		var calendar={"season":["spring","summer","autumn","winter"][((day-1)/28)%4],"day":(day-1)%28+1}
		var festival=_festival_id(calendar,day,s)
		if FestivalGames.game_of(festival)=="fishing":
			var key=FestivalGames.key(festival,day)
			var record: Dictionary=s.get("festival_games",{}).get(key,{})
			if record.has("started") and not record.get("done",false):
				_time_cache.festival_fishing_key=key
				_time_cache.festival_elapsed=FestivalGames.fishing_elapsed(record,int(parsed.state.minute))
		elif festival==FestivalGames.STAMP_RALLY:
			var key := FestivalGames.key(festival,day)
			var record: Dictionary=s.festival_games.get(key,{})
			var practice: Dictionary=record.get("practice",{})
			var attempt: Dictionary=practice if not practice.is_empty() else record
			if FestivalGames.stamp_active(attempt) and (attempt.has("elapsed_seconds") or int(parsed.state.minute)<900):
				_time_cache.stamp_active=true
				_time_cache.stamp_practice=not practice.is_empty()
				_time_cache.festival_stamp_key=key
				_time_cache.festival_elapsed=FestivalGames.stamp_elapsed(attempt,int(parsed.state.minute))
	return _time_cache

func _trim_history(s: Dictionary, through: int) -> void:
	# Only host-owned retry metadata is retired; actual economy/domain state remains.
	for op in s.commands.keys():
		if op.begins_with("seq:") and int(op.substr(4))<=through: s.commands.erase(op)
	var protected={}
	for device in s.production.devices.values():
		for job in device.queue: protected[job.id]=true
	for domain in ["commerce","production"]:
		var copied=false
		for op in s[domain].operations.keys():
			if op.begins_with("seq:") and int(op.substr(4))<=through and not (domain=="production" and protected.has(op)):
				# 写时复制（2026-11-15）：没改的域 s 里放的是账本那一份（只读，见 _save_domains），要删先复制这两层。
				if not copied:
					s[domain]=s[domain].duplicate(); s[domain].operations=s[domain].operations.duplicate(); copied=true
				s[domain].operations.erase(op)

func _finite_number(v: Variant, low: float, high: float) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and v>=low and v<=high
func _valid_last_fish(v: Variant) -> bool:
	if not v is Dictionary: return false
	if v.is_empty(): return true
	if v.size()!=7 or not Ledger._keys(v,["session_id","reason","caught","perfect","treasure","peak_danger","fight_seconds"]): return false
	return _valid_fish_fields(v)
func _valid_fish_fields(v: Dictionary) -> bool:
	# Current FishingSession publishes seven fields.
	if not Ledger._id(v.get("session_id")) or not v.get("reason") in ["caught","early_pull","missed_bite","line_broken","escaped","cancelled"]: return false
	for k in ["caught","perfect","treasure"]:
		if not v.get(k) is bool: return false
	if v.caught!=(v.reason=="caught") or (not v.caught and (v.perfect or v.treasure)): return false
	if not _finite_number(v.get("peak_danger"),0,1) or not _finite_number(v.get("fight_seconds"),0,1000000): return false
	return v.perfect==(v.caught and v.peak_danger<=0.70)
func _valid_last_battle(v: Variant) -> bool:
	if not v is Dictionary: return false
	if v.is_empty(): return true
	if v.size()!=4 or not Ledger._keys(v,["reason","winner","seconds","remaining_ratios"]): return false
	if not v.get("reason") in ["knockout","timeout","conceded","cancelled"] or not Ledger._id(v.get("winner")) or not _finite_number(v.get("seconds"),0,1000000): return false
	if not v.get("remaining_ratios") is Array or v.remaining_ratios.size()!=2: return false
	return _finite_number(v.remaining_ratios[0],0,1) and _finite_number(v.remaining_ratios[1],0,1)

# New domain commands deliberately expose intents only, not trusted placement/tool/economy facts.
func _new_action_schema(action: String) -> Array:
	return {"fish_free_slot":["session_id","slot_index","item_id","quality","quantity"],"fish_start":["site_id","bait","rod"],"fish_finish":["session_id"],"craft":["recipe_id"],"capture":["point_id"],"buy":["offer_id","quantity"],"sell":["shop_id","item_id","quality","quantity"],"ship":["item_id","quality","quantity"],"feed":["insect_id","item_id","quality"],"sleep":["expected_day"],"eat":["item_id","quality"],"fertilize":["plot_id","fertilizer_id"],"talk":["npc_id"],"dating_start":["npc_id"],"propose":["npc_id"],"gift":["npc_id","item_id","quality"],"quest_accept":["quest_id"],"quest_deliver":["instance_id","item_id","quantity"],"quest_claim":["instance_id"],"tree_plant":["plot_id","species"],"tree_harvest":["tree_id"],"animal_buy":["species"],"animal_feed":["quantity"],"animal_grazing":["enabled"],"animal_care":["animal_id"],"animal_collect":["animal_id"]}.get(action,[])
## 档案 §22 skill level (from XP) and chosen talents, read from the validated progression view.
func _skill_level(d: Dictionary, skill: String) -> int:
	if not _is_clear_farm(): return 0
	var xp=int(d.get("progression_view",{}).get("xp",{}).get(skill,0)); var level=0
	for threshold in [100,250,450,700,1000,1400,1900,2500,3200,4000]:
		if xp>=threshold: level+=1
	return level
## 档案 §22 ranching: +1 affection per level on touch and pet care; gentle doubles it; rancher makes
## large products from 300; prolific 25% one more product; tamer +5 training.
func _ranch_mods(d: Dictionary) -> Dictionary:
	var mods := {"care_add":_skill_level(d,"ranching"),"care_mult":2 if _has_talent(d,"gentle") else 1,"large_at":300 if _has_talent(d,"rancher") else 600,"extra_chance":0.25 if _has_talent(d,"prolific") else 0.0,"train_add":5 if _has_talent(d,"tamer") else 0}
	if _is_clear_farm(): mods.pasture_fed=[]
	return mods
func _has_talent(d: Dictionary, talent: String) -> bool:
	return _is_clear_farm() and d.get("progression_view",{}).get("talents",{}).values().has(talent)
## Stable content identity of an item, for art lookups (presentation only).
func item_content_id(item_id: String) -> String:
	return str(Economy.item_metadata_readonly(item_id).get("content_id",""))
## Today's forage spots: the season's item and whether it is still there (claimed resets each morning).
## 档案 §22 herbalist: "three more wild items a day" — three deterministic in-season spots per day
## 开发定（用户 2026-11-09 授权）：只从普通季节采集点选，灵芝特殊点不参加。
func _herb_spots(identity: String, day: int, season: String, prior: bool = false) -> Array:
	var ranked=[]; var points=Config.forage()
	for spot in ClearMap.FORAGE_SPOTS:
		var point=Config.forage_point(spot,season)
		if points.has(point) and (prior or points[point].item!="lingzhi") and season in points[point].seasons: ranked.append([("%s|herb|%d|%s" % [identity,day,spot]).sha256_text(),spot])
	ranked.sort_custom(func(a,b): return a[0]<b[0])
	var out=[]
	for i in mini(3,ranked.size()): out.append(ranked[i][1])
	return out
func _herb_regrown(s: Dictionary, d: Dictionary, spot: String, day: int) -> bool:
	if not _has_talent(d,"herbalist") or not spot in _herb_spots(_save_id,day,d.clock.calendar().season,int(s.get("review_rules_day",0))==day): return false
	var picks=s.get("herb_picks",{})
	return not (int(picks.get("day",0))==day and spot in picks.get("spots",[]))
func _valid_herb_picks(value: Variant, identity: String, today: int, prior_day: int = 0) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=2 or not Ledger._integer(value.get("day"),1,today) or not value.get("spots") is Array or value.spots.is_empty(): return false
	var allowed=_herb_spots(identity,int(value.day),["spring","summer","autumn","winter"][int((int(value.day)-1)/28)%4],prior_day>0 and int(value.day)<=prior_day); var seen={}
	for spot in value.spots:
		if not spot is String or not spot in allowed or seen.has(spot): return false
		seen[spot]=true
	return true
## 点位、今天出什么只随存档、季节、日子变：记住这一天的那几行，每次只重算能不能采（2026-11-14 卡顿修复，原来每次约 1 毫秒）。
var _forage_rows_key := ""
var _forage_rows := []
func _forage_projection(orchard: Dictionary, season: String, s: Dictionary = {}, d: Dictionary = {}, day: int = 0) -> Array:
	var key="%s|%s|%d|%d" % [_save_id,season,day,ClearMap.FORAGE_SPOTS.hash()]
	if _forage_rows_key!=key:
		_forage_rows=[]; var points=Config.forage()
		for spot in ClearMap.FORAGE_SPOTS:
			var point=Config.forage_point(spot,season)
			if not points.has(point) or not season in points[point].seasons: continue
			var at=ClearMap.forage_spot(spot)
			var today_item=Config.forage_today(spot,season,_save_id,day) if day>0 else ""
			var item=today_item if today_item!="" else str(points[point].item)
			_forage_rows.append([point,{"id":spot,"area":ClearMap.forage_area(spot),"x":at.x,"y":at.y,"item":item,"content_id":str(Economy.item_metadata(item).get("content_id",""))}])
		_forage_rows_key=key
	var out=[]
	for row in _forage_rows:
		var entry: Dictionary=row[1].duplicate(); var spot=str(entry.id)
		entry["available"]=not orchard.get("claimed",{}).has(row[0]) or (not d.is_empty() and _herb_regrown(s,d,spot,day))
		out.append(entry)
	return out
func _livestock_minute(d: Dictionary) -> int: return mini(int(d.clock.snapshot().minute),1439)
func _livestock_weather(d: Dictionary) -> String:
	var weather=str(d.clock.snapshot().weather)
	return "sunny" if weather=="sun" else weather
func _advance_livestock(d: Dictionary, changes: Dictionary, source: Dictionary = {}) -> Dictionary:
	var day=int(d.clock.snapshot().day)
	var minute=_livestock_minute(d)
	# Observe the start of grazing even when a legitimate clock step skips over 09:00–18:00.
	var steps=[]
	if int(d.livestock.snapshot().minute)<540 and minute>=540: steps.append(540)
	steps.append(minute)
	for target in steps:
		var mods := {}
		var weather := _livestock_weather(d)
		if _is_clear_farm():
			mods.pasture_fed=[]
			var herd: Dictionary=d.livestock.snapshot()
			if herd.grazing and not weather in Livestock.UNSAFE and target>=540 and target<1080 and WildDebris.season_of(day)!="winter":
				var hungry: Array=herd.animals.keys().filter(func(uid): return not herd.animals[uid].grazed)
				hungry.sort_custom(func(a,b): return int(herd.animals[a].serial)<int(herd.animals[b].serial))
				if not hungry.is_empty():
					var debris := _debris_now(changes if source.is_empty() or changes.has("debris") else source,day)
					mods.pasture_fed=WildDebris.graze(debris,day,hungry)
					if not mods.pasture_fed.is_empty(): changes["debris"]=debris  # 点号写入的键是 StringName，账本按 JSON 规则判不合法（推进时间 invalid_domains）
		var r=d.livestock.plan({"action":"advance"},day,target,weather,mods)
		if not r.ok: return r
		r=d.livestock.load_snapshot(r.candidate)
		if not r.ok: return r
	return {"ok":true}
func _merge_bundle(left: Dictionary, right: Dictionary) -> Dictionary:
	var result=left.duplicate(true)
	for key in ["money","stamina"]:
		if right.has(key): result[key]=int(result.get(key,0))+int(right[key])
	if right.has("items"):
		if not result.has("items"): result.items=[]
		result.items.append_array(right.items.duplicate(true))
	return result

func _unreleased_progression_locked(v: Dictionary) -> bool:
	# No restored story/talent/daily state is legitimate while these host paths are closed.
	# 2026-11-07 主线：图块版农场里惊蛰宫能修完，两个结局都开了（核心另有校验：普通结局要 11 处修完，隐藏结局要先有普通结局）。
	return (v.regions.is_empty() or _is_clear_farm()) and (v.talents.is_empty() or _is_clear_farm()) and v.daily_rolls.is_empty() and ((not v.normal_ending and not v.hidden_ending and v.restored_day==-1) or _is_clear_farm())
## 进度视图只取决于进度记录本身，按记录内容缓存（2026-11-07 卡顿修复：原来每过 10 分钟重算一次）。
var _progression_view_cache={}
func _progression_view(v: Dictionary) -> Dictionary:
	# 2026-11-10 越玩越慢修复：还是上次那个视图对象时直接用上次的结果。进度视图里有每一天的日记页，
	# 原来每重建一次界面视图都要把它整份编码一遍当缓存键；域里的进度视图只会被整份换掉（命令成功后换成新算的），不会被原地改。
	# 2026-11-14 卡顿修复：每条命令都换上新算的进度视图对象，原来要整份编码一遍（约 2 毫秒）才知道内容变没变；
	# 上次那个对象不会被原地改，直接和它比内容（引擎里逐项比，快得多）。
	if _progression_view_cache.has("ref") and (is_same(_progression_view_cache.ref,v) or _progression_view_cache.ref==v):
		_progression_view_cache.ref=v
		return _progression_view_cache.view.duplicate(true)
	var key=Ledger._encode(v)
	if _progression_view_cache.get("key","")==key:
		_progression_view_cache.ref=v
		return _progression_view_cache.view.duplicate(true)
	var out=_progression_view_build(v)
	_progression_view_cache={"key":key,"ref":v,"view":out.duplicate(true)}
	return out
static func _quest_order(instance: String) -> Array:
	var tail=instance.get_slice(":",1)
	return [instance.get_slice(":",0),int(tail) if tail.is_valid_int() else 0,instance]
func _progression_view_build(v: Dictionary) -> Dictionary:
	var cfg=Config.progression_readonly(); var display=Config.progression_display()
	var skills=[]; var catalog=[]; var quests=[]; var available=[]; var today=[]; var pages=[]
	for id in Config.ProgressRules.SKILLS:
		var xp=int(v.xp.get(id,0)); var level=0
		for threshold in cfg.rules.skills[id].thresholds:
			if xp>=threshold: level+=1
		skills.append({"id":id,"name":display.skills[id],"xp":xp,"level":level,"next_xp":0 if level>=10 else cfg.rules.skills[id].thresholds[level],"talents":{"5":str(v.talents.get(id+":5","")),"10":str(v.talents.get(id+":10",""))}})
	var facts={"fish_species":0,"insect_species":0}
	for id in v.catalog:
		var record=v.catalog[id]; var category=cfg.rules.catalog[id]
		if category=="fish": facts.fish_species+=1
		if category=="insect": facts.insect_species+=1
		catalog.append({"id":id,"name":InsectLife.metadata(id).get("name",id) if category=="insect" else Config.item_name(id),"category":category,"count":int(record.count),"best_size":int(record.best),"size_known":category=="fish" and record.best>0})
	var active_commissions=0
	for instance in v.quests:
		var task=v.quests[instance]; var def=cfg.rules.quests[task.id]
		var expired=int(v.day)>int(task.deadline); var can_claim=not task.claimed and not expired
		if task.id=="practice_carp" and not v.catalog.has("fish"):can_claim=false
		for item in def.needs:
			if task.delivered.get(item,0)!=def.needs[item]: can_claim=false
		for key in def.conditions:
			if facts.get(key,0)<def.conditions[key]: can_claim=false
		if def.kind=="commission" and not task.claimed and not expired: active_commissions+=1
		quests.append({"instance_id":instance,"quest_id":task.id,"title":display.quests[task.id].title,"deadline":int(task.deadline),"needs":def.needs.duplicate(true),"delivered":task.delivered.duplicate(true),"claimed":task.claimed,"expired":expired,"can_claim":can_claim})
	# 系统-02（2026-11-15）：进度里委托的先后在内存里是接取先后，读档后是存档文本排过序的（"quest:10165" 排在 "quest:6753" 前），
	# 界面列表读档前后顺序会变。这里统一按接取先后排（编号里的命令序号、日子按数字比）。
	quests.sort_custom(func(a,b): return _quest_order(a.instance_id)<_quest_order(b.instance_id))
	for id in cfg.rules.quests:
		if id.begins_with("board_"): continue
		# 两个练习委托是早期验证流程用的临时内容（docs/PROGRESS.md “临时内容”），2026-11-09 起清透农场不再列出；配置留着给旧存档核对。
		if id.begins_with("practice_") and _is_clear_farm(): continue
		var def=cfg.rules.quests[id]; var can_accept=active_commissions<3 if def.kind=="commission" else true
		if def.kind=="collection":
			for task in v.quests.values():
				if task.id==id: can_accept=false
		available.append({"id":id,"title":display.quests[id].title,"description":display.quests[id].description,"needs":def.needs.duplicate(true),"reward":def.reward.duplicate(true),"days":def.days,"can_accept":can_accept})
	for entry in v.diary.get(str(int(v.day)),{}).values(): today.append(_diary_view_entry(entry,cfg))
	var page_days=[]
	for key in v.pages: page_days.append(int(key))
	page_days.sort()
	for page_day in page_days:
		var entries=[]
		for entry in v.pages[str(page_day)]: entries.append(_diary_view_entry(entry,cfg))
		pages.append({"day":page_day,"entries":entries})
	var regions=[]; var previous_done=true
	for row in Config.TEMPLE_REGIONS:
		var done=v.regions.has(row[0]); var cost={"money":row[6],"items":{"wood":row[2],"stone":row[3],"fiber":row[4]}}
		cost.items.merge(row[5])
		regions.append({"id":row[0],"name":row[1],"restored":done,"restored_day":int(v.regions.get(row[0],-1)),"cost":cost,"trial_depth":row[7],"unlocked":previous_done and not done})
		previous_done=done
	return {"regions":regions,"day":int(v.day),"skills":skills,"catalog":catalog,"quests":quests,"available_quests":available,"diary":{"today":today,"pages":pages},"provisional":true,"temple_available":false,"talents_available":false,"bonuses_active":false}
func _diary_view_entry(entry: Dictionary,cfg: Dictionary) -> Dictionary:
	var shown={"text":cfg.rules.templates[entry.template],"category":entry.category}
	for item in cfg.get("mutation_templates",{}):
		var rule=cfg.mutation_templates[item]
		if entry.template==rule.template:
			shown.merge({"mutated":true,"item_id":item,"name":Config.item_name(item),"quality":int(rule.quality),"content_id":Economy.item_metadata(item).get("content_id")})
	return shown

## 村民日程的上下文（runtime/villagers.gd）：日子、时刻（fractional 为真时带小数，走路平滑）、季节、天气、节日、
## 惊蛰宫修好的地方（修好当天不算）、和玩家的关系、好感星数、开了的玩法（周六早市）、存档编号（选句器取随机用）。
## 被挡住的 6 张图（2026-11-07 起清开 World.GATES 的关卡打通）：unlocked 是打通了的图，去那些图的日程打通后才生效。
## 修好的惊蛰宫各处、开了的玩法：从存档读，按账本（每次提交都换新的）和日子记住，免得每帧都拷整份存档。
var _village_facts_key=""
var _village_facts_value={}
func _village_facts(day: int) -> Dictionary:
	var key="%d|%d" % [ledger.get_instance_id() if ledger!=null else 0,day]
	if key!=_village_facts_key:
		var s=_state_ro()
		var flags=[]
		if s.get("chronicle",{}) is Dictionary and s.get("chronicle",{}).has("weather"): flags.append("saturday_market")
		if _museum_built(): flags.append("museum_built")
		# 主线（2026-11-07）：三年评价那天上午村长到农场；《风物志的最后一页》那天傍晚全村到商店街广场。
		if day==MainStory.EVALUATION_DAY: flags.append("evaluation_day")
		if int(_main_state(s).seen.get("hidden",0))==day: flags.append("last_page")
		# 心愿的约定（2026-11-07）：今天的约定交给村民日程，到时候人会走过去。
		var appointments={}
		var booked=s.get("wish_appointments",{})
		if booked is Dictionary:
			for npc in booked:
				if int(booked[npc].get("day",0))==day: appointments[npc]={"place":str(booked[npc].place),"from":int(booked[npc].from),"to":int(booked[npc].to)}
		_village_facts_value={"joint":_joint_day(s),"repaired":_repaired_regions(s,day),"flags":flags,"unlocked":World.unlocked_maps(s.get("gates",[])),"appointments":appointments}
		_village_facts_key=key
	return _village_facts_value
func _village_social_context(social) -> Dictionary:
	var stars={}; var rel={}
	for id in Village.ids():
		var st=social.status(id)
		stars[id]=int(st.get("stars",0)); rel[id]=str(st.get("npc",{}).get("relationship","single"))
	return {"stars":stars,"rel":rel}
func _village_context(clock, social, fractional: bool = false, committed_social: Dictionary = {}) -> Dictionary:
	# 只有已提交的 live_characters 传缓存；命令候选和恢复始终读取自身社交域。
	var current=clock.snapshot()
	var social_context=_village_social_context(social) if committed_social.is_empty() else committed_social
	var stars=social_context.stars; var rel=social_context.rel
	var calendar=clock.calendar()
	var facts=_village_facts(int(current.day))
	var repaired=facts.repaired; var flags=facts.flags
	return {"day":int(current.day),"minute":_village_precise_minute(clock) if fractional else float(mini(int(current.minute),1559)),"season":calendar.season,"weather":current.weather,
		"stars":stars,"rel":rel,"festival":MainStory.JOINT if int(facts.get("joint",-1))==int(current.day) else _festival_id(calendar),"repairs":repaired.size(),"repaired":repaired,"unlocked":facts.unlocked,"flags":flags,"seed":_save_id,"appointments":facts.appointments}
func _npc_reachable(d: Dictionary,npc_id: String) -> Dictionary:
	if not npc_id in Village.ids(): return _fail("unknown_npc")
	var projected=_characters_projection(d.village,d.clock,d.social)
	if not projected.ok: return projected
	for npc in projected.characters:
		if npc.id!=npc_id: continue
		if not npc.available: return _fail("npc_unavailable")
		if _is_clear_farm() and str(npc.get("area",""))!=_area: return _fail("npc_out_of_reach")
		# 让路以后画在哪就按哪算距离（2026-11-16 村民让路：停下等人、往旁边让的那一会儿和日程上的位置差一两格）
		var npc_at=_traffic.positions.get(npc_id,Vector2(npc.position[0],npc.position[1])) if _traffic._area==_area else Vector2(npc.position[0],npc.position[1])
		if player_position.distance_to(npc_at)>(ClearMap.NPC_REACH if _is_clear_farm() else Config.NPC_REACH): return _fail("npc_out_of_reach")
		return {"ok":true}
	return _fail("unknown_npc")

# Read-only authoritative shop quotation. A quote never publishes its candidate,
# consumes a sequence, changes stock, or guarantees a later command's context.
## A floor's nodes and the stone hiding the ladder, from save, floor and visit (stable within a visit).
func _mine_layout(floor: int, visit: int, identity: String = "") -> Dictionary:
	var tier=Config.mine_tier(floor); var total=0; var nodes=[]; var id_key=_save_id if identity=="" else identity
	for kind in tier.nodes: total+=int(tier.nodes[kind])
	for i in Config.MINE_NODES_PER_FLOOR:
		var pick=_wind_roll(id_key,floor*10000+visit,"mine_node|%d" % i)*total
		var chosen="stone"
		for kind in tier.nodes:
			pick-=int(tier.nodes[kind])
			if pick<0: chosen=kind; break
		nodes.append(chosen)
	var stones=[]
	for i in nodes.size():
		if nodes[i]=="stone": stones.append(i)
	if stones.is_empty(): nodes[0]="stone"; stones=[0]
	return {"nodes":nodes,"ladder":stones[mini(stones.size()-1,int(_wind_roll(id_key,floor*10000+visit,"mine_ladder")*stones.size()))]}
func _mine_drops(depth: int, visit: int, node: int, kind: String, d: Dictionary) -> Array:
	var tier=Config.mine_tier(depth); var out=[]; var salt="mine_drop|%d|%d|%d|" % [depth,visit,node]; var day_key=depth*10000+visit
	var digger=_has_talent(d,"archaeologist")
	if kind=="amber_stone":
		# 琥珀石：琥珀 1（考古一半机会多 1），十分之一是虫珀（新物品总表里有才出）。
		# 琥珀石、石头掉什么、几个在 config/mine_rules.json 的 trial 一节（2026-11-15 规则表统一）。
		var rule: Dictionary=Config.MINE_RULES.amber_stone
		var id=str(rule.insect_amber) if _wind_roll(_save_id,day_key,salt+"insect_amber")<Config.INSECT_AMBER_CHANCE else str(rule.item)
		out.append({"id":id,"quantity":1+(1 if digger and _wind_roll(_save_id,day_key,salt+"amber_extra")<float(rule.archaeologist_extra) else 0),"quality":0})
		return out
	var stone: Dictionary=Config.MINE_RULES.stone
	var span=int(stone.max)-int(stone.min)+1
	out.append({"id":str(stone.item),"quantity":int(stone.min)+int(floor(_wind_roll(_save_id,day_key,salt+"stone")*span)),"quality":0})
	var scale=float(Config.MINE_RULES.archaeologist_scale) if digger else 1.0
	if _wind_roll(_save_id,day_key,salt+"relic")<float(tier.relic)*scale:
		var relics=Config.TRIAL_RELICS
		if not relics.is_empty(): out.append({"id":str(relics[int(_wind_roll(_save_id,day_key,salt+"relic_kind")*relics.size())%relics.size()]),"quantity":1,"quality":0})
	if _wind_roll(_save_id,day_key,salt+"amber")<float(tier.amber)*scale: out.append({"id":str(Config.MINE_RULES.amber_item),"quantity":1,"quality":0})
	return out
func _weighted_pick(weights: Dictionary, roll: float) -> String:
	var total=0
	for id in weights: total+=int(weights[id])
	var pick=roll*total; var chosen=""
	for id in weights:
		chosen=id; pick-=int(weights[id])
		if pick<0: break
	return chosen
## 固定大障碍的存档（2026-11-16）：{damage: {编号: 已扣血 1～血量-1}, cleared: {编号: 打开那天}}，编号要认得、两边不重叠。
func _valid_big_obstacles(value: Variant) -> bool:
	if not value is Dictionary or not value.get("damage") is Dictionary or not value.get("cleared") is Dictionary: return false
	if value.keys().any(func(k): return not k in ["damage","cleared","chests"]) or (value.has("chests") and not value.chests is Dictionary): return false
	for id in value.get("chests",{}):
		if not id is String or World.big_by_id(id).get("chest",{}).is_empty() or not value.cleared.has(id) or not Ledger._integer(value.chests[id],1,1000000): return false
	for id in value.cleared:
		if not id is String or World.big_by_id(id).is_empty() or not Ledger._integer(value.cleared[id],1,1000000) or value.damage.has(id): return false
	for id in value.damage:
		if not id is String or World.big_by_id(id).is_empty() or not Ledger._integer(value.damage[id],1,WorldObjects.durability(str(World.big_by_id(id).kind))-1): return false
	return true
func _valid_mine(value: Variant, identity: String = "") -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=5 or not Ledger._integer(value.get("deepest"),1,Config.MINE_FLOORS) or not Ledger._integer(value.get("floor"),0,int(value.deepest)) or not Ledger._integer(value.get("visit"),1,1000000000) or not value.get("broken") is Dictionary or not value.get("ladder") is bool: return false
	if int(value.floor)==0 and (not value.broken.is_empty() or value.ladder): return false
	if int(value.floor)>0:
		var layout=_mine_layout(int(value.floor),int(value.visit),identity)
		for key in value.broken:
			if not key is String or not key.is_valid_int() or int(key)<0 or int(key)>=Config.MINE_NODES_PER_FLOOR or not Ledger._integer(value.broken[key],1,int(Config.MINE_NODE_RULES[layout.nodes[int(key)]].durability)): return false
		if value.ladder!=(int(value.broken.get(str(layout.ladder),0))>=int(Config.MINE_NODE_RULES.stone.durability)): return false
	return true
## 九曲旧矿：按存档、层数、第几次下来定的随机数（和试炼之窟分开掷）。
func _old_mine_roll(depth: int, visit: int, identity: String = "") -> Callable:
	var id_key=_save_id if identity=="" else identity
	return func(salt: String) -> float: return _wind_roll(id_key,depth*10000+visit,"old_mine|"+salt)
func _old_mine_layout(depth: int, visit: int, identity: String = "") -> Dictionary:
	return OldMine.layout(depth,_old_mine_roll(depth,visit,identity))
func _old_mine_drops(depth: int, visit: int, node: int, kind: String, d: Dictionary) -> Array:
	var roll=_old_mine_roll(depth,visit)
	var node_roll=func(salt: String) -> float: return float(roll.call("drop|%d|%s" % [node,salt]))
	return OldMine.drops(kind,depth,node_roll,{"prospector":_has_talent(d,"prospector"),"gem_hunter":_has_talent(d,"gem_hunter"),"archaeologist":_has_talent(d,"archaeologist"),"mining":_skill_level(d,"mining")})
func _valid_old_mine(value: Variant, identity: String = "") -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=5 or not Ledger._integer(value.get("deepest"),1,OldMine.FLOORS) or not Ledger._integer(value.get("floor"),0,int(value.deepest)) or not Ledger._integer(value.get("visit"),1,1000000000) or not value.get("broken") is Dictionary or not value.get("ladder") is bool: return false
	if int(value.floor)==0 and (not value.broken.is_empty() or value.ladder): return false
	if int(value.floor)>0:
		var layout=_old_mine_layout(int(value.floor),int(value.visit),identity)
		for key in value.broken:
			if not key is String or not key.is_valid_int() or int(key)<0 or int(key)>=OldMine.NODES_PER_FLOOR or not Ledger._integer(value.broken[key],1,int(OldMine.rule(str(layout.nodes[int(key)])).durability)): return false
		if value.ladder!=(int(value.broken.get(str(layout.ladder),0))>=int(OldMine.rule("stone").durability)): return false
	return true
## 九曲旧矿的画面数据：这一层的矿点、进度、能从哪几层下去。
func old_mine_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var s=_state_ro(); var pit=s.get("old_mine",{})
	var out={"open":true,"title":"九曲旧矿","deepest":int(pit.get("deepest",0)),"floor":int(pit.get("floor",0)),"ladder":bool(pit.get("ladder",false)),"entries":[1],"nodes":[],"trial":"","floors":OldMine.FLOORS}
	for f in range(OldMine.REST_EVERY,int(pit.get("deepest",0))+1,OldMine.REST_EVERY): out.entries.append(f)
	if out.floor>0:
		var layout=_old_mine_layout(out.floor,int(pit.visit))
		out["segment"]=str(OldMine.segment(out.floor).name)
		for i in layout.nodes.size():
			var kind=str(layout.nodes[i]); var hits=int(pit.broken.get(str(i),0)); var rule=OldMine.rule(kind)
			out.nodes.append({"index":i,"kind":kind,"name":str(rule.name),"art":str(rule.art),"hits":hits,"durability":int(rule.durability),"broken":hits>=int(rule.durability),"level":int(rule.level)})
		out["ladder_index"]=int(layout.ladder) if bool(pit.get("ladder",false)) else -1
	return out
## 试炼之窟开没开：山门修好了（2026-11-12 主管定，照档案 §2；原来看草虫之坛供齐没有）。
func _trial_cave_open(s: Dictionary) -> bool:
	return unlock_all or _progress_regions(s).has(str(Config.TEMPLE_REGIONS[0][0]))
## Mine view: the current floor's nodes and progress.
func mine_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var s=_state_ro(); var mine=s.get("mine",{}); var d=_domains_for_tick()
	var out={"open":_trial_cave_open(s),"title":"试炼之窟","deepest":int(mine.get("deepest",0)),"floor":int(mine.get("floor",0)),"ladder":bool(mine.get("ladder",false)),"entries":[1],"nodes":[],"trial":"","floors":Config.MINE_FLOORS}
	for f in range(5,int(mine.get("deepest",0))+1,5): out.entries.append(f)
	if out.floor>0:
		var layout=_mine_layout(out.floor,int(mine.visit))
		for i in layout.nodes.size():
			var kind=str(layout.nodes[i]); var hits=int(mine.broken.get(str(i),0))
			out.nodes.append({"index":i,"kind":kind,"name":Config.MINE_NODE_RULES[kind].name,"art":str(Config.MINE_NODE_RULES[kind].art),"hits":hits,"durability":int(Config.MINE_NODE_RULES[kind].durability),"broken":hits>=int(Config.MINE_NODE_RULES[kind].durability),"level":int(Config.MINE_NODE_RULES[kind].level)})
		if out.floor%10==0 and not s.get("trainers_beaten",{}).has("trial_%d" % out.floor): out.trial="trial_%d" % out.floor
		out["ladder_index"]=int(layout.ladder) if bool(mine.get("ladder",false)) else -1
	return out
const HONEY_REACH=40.0
## 冰雹当晚露天生长中的作物倒退一天的机会（用户 2026-11-08 从 20% 改成 2%）。
const HAIL_DAMAGE_CHANCE=0.02
const LAMP_LIMIT=10
## 落叶堆所在的野外地图：档案 §14 的两片林子，正式世界的蝉时雨森林、千年杉林（2026-11-09 接回）。
## 2026-11-15 鱼虫核对后补：虫表写了能翻落叶的有野树的图都在树旁刷；没有野树的农场、商店街、樱坂、伏流洞按 ClearMap.LEAF_SPOTS 刷。
const LEAF_PILE_AREAS=["cicada_forest","cedar_forest","furinkoji","tadokoro_ranch","misake","hinata_slope","bamboo_grove","cloud_onsen","jizo_path",
	"kyokyoku_trail","reed_boardwalk","mirror_lake","star_crater","aoba_gorge"]
## 诱虫灯能放的地图：档案 §14 的蝉时雨森林、千年杉林、风铃巷（2026-11-09 接回），农场照旧能放；
## 2026-11-15 鱼虫核对后补上虫表写了“诱虫灯”的其余各图。
const LAMP_AREAS=["farm","cicada_forest","cedar_forest","furinkoji","shop_street","sakurazaka","tadokoro_ranch","misake","hinata_slope","bamboo_grove",
	"jizo_path","kyokyoku_trail","reed_boardwalk","mirror_lake","aoba_gorge"]
## Today's leaf piles: three per wild map beside a tree (within two tiles), fixed by save and day.
## Only trees whose pile spot is walkable take part (formal maps pack wild trees close together).
## 按存档和日子定，同一天不变：记住当天的结果（2026-11-14 卡顿修复：原来每次重建视图都算几十次 sha256）。
var _leaf_today_key := ""
var _leaf_today := []
func _leaf_piles_today(day: int) -> Array:
	var key="%s|%d" % [_save_id,day]
	if _leaf_today_key!=key:
		_leaf_today=_leaf_piles_build(day); _leaf_today_key=key
	return _leaf_today.duplicate()
func _leaf_piles_build(day: int) -> Array:
	var out=[]
	for area in LEAF_PILE_AREAS:
		var ranked=[]
		for i in _open_tree_spots(area,Vector2(18,10)):
			ranked.append([("%s|leaves|%d|%s|%d" % [_save_id,day,area,i]).sha256_text(),i])
		ranked.sort_custom(func(a,b): return a[0]<b[0])
		for k in mini(3,ranked.size()): out.append("%s|%d" % [area,int(ranked[k][1])])
	# 没有野树的图（2026-11-15）：登记的三堆每天都在，位置每天换。
	var spots=ClearMap.LEAF_SPOTS.keys(); spots.sort()
	out.append_array(spots)
	return out
func _leaf_pile(id: String) -> Dictionary:
	if ClearMap.LEAF_SPOTS.has(id): return {"area":str(ClearMap.LEAF_SPOTS[id][0]),"position":ClearMap.leaf_spot(id)}
	var area=id.get_slice("|",0); var rest=id.get_slice("|",1); var trees=World.trees(area)
	if not area in LEAF_PILE_AREAS or not rest.is_valid_int() or int(rest)<0 or int(rest)>=trees.size(): return {}
	return {"area":area,"position":Vector2(trees[int(rest)][0],trees[int(rest)][1])+Vector2(18,10)}
func _valid_leaves_searched(value: Variant, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=2 or not Ledger._integer(value.get("day"),1,today) or not value.get("used") is Array or value.used.is_empty(): return false
	for pile in value.used:
		if not pile is String or _leaf_pile(pile).is_empty(): return false
	return true
func _leaf_projection(s: Dictionary, day: int) -> Array:
	var searched=s.get("leaves_searched",{}); var used=searched.get("used",[]) if int(searched.get("day",0))==day else []; var out=[]
	for id in _leaf_piles_today(day):
		var pile=_leaf_pile(id)
		out.append({"id":id,"area":pile.area,"x":pile.position.x,"y":pile.position.y,"available":not id in used})
	return out
## 第 8 步找法补齐（用户 2026-11-09《虫子获取途径》，调查物规则见《物品重新设计》第 1 类，数量暂定）：
## 浅滩：出浅水虫的图每天 2 处（岸上对着河、湖、池塘的浅水，不算海）；朽木：林子图每天 2 根（树旁）；树洞：林子图里固定 3 棵老树（不能砍）。
const WOOD_AREAS=["cicada_forest","cedar_forest","kyokyoku_trail","misake","bamboo_grove"]
## 有树洞老树的图（2026-11-15 鱼虫核对后补：虫表写了能看树洞、又有野树的日向坡、青叶峡、天镜湖、风铃巷）。加在后面，原来的老树编号不变。
const HOLLOW_AREAS=["cicada_forest","cedar_forest","kyokyoku_trail","misake","bamboo_grove","hinata_slope","aoba_gorge","mirror_lake","furinkoji"]
const SHALLOWS_PER_MAP=2
## 跑着进到这么近，停着、地上爬的虫就被吓跑（世界单位，暂定；捕虫网够得着是 30）。
const SCARE_RADIUS=56.0
const LOGS_PER_MAP=2
const HOLLOWS_PER_MAP=3
## 翻找命令 → 总表哪一行（没找到虫时偶尔摸到的东西、机会、体力都在表里，暂定）。
const SEARCH_ROWS={"shallow_search":"shallow","log_roll":"rotten_log","hollow_peek":"tree_hollow"}
static var _shores={}
static var _hollows=[]
var _spot_days={}
func _search_method(action: String, d: Dictionary) -> String:
	if action=="trap_collect": return "trap"
	if action=="shallow_search": return "shallow"
	if action=="log_roll": return "log"
	return "hollow_night" if d.clock.calendar().season=="summer" and int(d.clock.snapshot().minute)>=1140 else "hollow"
## 一张图里站在岸上、面前 20 单位是浅水（河、湖、池塘，不算海）的地方（按两格一点扫，存起来）。
static func _shore_spots(area: String) -> Array:
	if _shores.has(area): return _shores[area]
	var out=[]
	if World.AREAS.has(area) and not World.spec(area).get("interior",false):
		var span=World.size(area)
		for y in range(8,int(span.y),32):
			for x in range(8,int(span.x),32):
				var p=Vector2(x,y)
				if not World.walkable(area,p): continue
				for dir in [Vector2.DOWN,Vector2.UP,Vector2.LEFT,Vector2.RIGHT]:
					var kind=World.water_kind_at(area,p+dir*20.0)
					if kind!="" and kind!="sea":
						out.append(p); break
	_shores[area]=out
	return out
func _ranked_today(kind: String, day: int, area: String, count: int, n: int) -> Array:
	var ranked=[]
	for i in n: ranked.append([("%s|%s|%d|%s|%d" % [_save_id,kind,day,area,i]).sha256_text(),i])
	ranked.sort_custom(func(a,b): return a[0]<b[0])
	return ranked.slice(0,mini(count,ranked.size())).map(func(r): return int(r[1]))
func _shallows_today(day: int) -> Array:
	var key="shallow|%s|%d" % [_save_id,day]
	if not _spot_days.has(key):
		var out=[]
		for area in InsectLife.method_areas("shallow"):
			for i in _ranked_today("shallow",day,area,SHALLOWS_PER_MAP,_shore_spots(area).size()): out.append("%s|shallow|%d" % [area,i])
		_spot_days[key]=out
	return _spot_days[key]
func _shallow_spot(id: String) -> Dictionary:
	var area=id.get_slice("|",0); var rest=id.get_slice("|",2)
	if id.get_slice_count("|")!=3 or id.get_slice("|",1)!="shallow" or not rest.is_valid_int() or int(rest)<0 or int(rest)>=_shore_spots(area).size(): return {}
	return {"area":area,"position":_shore_spots(area)[int(rest)]}
## 朽木：林子图里树旁能走的地方（和落叶堆错开一边），每天按存档挑两根。
func _log_spot(id: String) -> Dictionary:
	var area=id.get_slice("|",0); var rest=id.get_slice("|",2)
	if id.get_slice_count("|")!=3 or id.get_slice("|",1)!="log" or not area in WOOD_AREAS or not rest.is_valid_int() or int(rest)<0 or int(rest)>=World.trees(area).size(): return {}
	var tree=World.trees(area)[int(rest)]
	return {"area":area,"position":Vector2(tree[0],tree[1])+Vector2(-26,14)}
func _logs_today(day: int) -> Array:
	var key="log|%s|%d" % [_save_id,day]
	if not _spot_days.has(key):
		var out=[]
		for area in WOOD_AREAS:
			var fit=_open_tree_spots(area,Vector2(-26,14))
			for k in _ranked_today("log",day,area,LOGS_PER_MAP,fit.size()): out.append("%s|log|%d" % [area,int(fit[k])])
		_spot_days[key]=out
	return _spot_days[key]
## 别刷在树冠底下（2026-11-11 虫子检查：蝉时雨森林约一成的朽木、落叶堆位置被南边的树整个盖住，地图上看不见）：
## 地图按纵向排序，脚底更靠下的树画在前面；野树图约 32～39 宽、44～58 高（世界单位），树脚在“能砍的树”格（布局里的 c）里，
## 成片的林子（f，砍不动）图更大，约 72 宽、80 高，竹丛也差不多。这里按格粗算、宁可多躲一点：点南边、左右在下面的范围里有树格就算盖住。
## 只改每天挑哪几处，翻过的记录照旧按编号核对。
const CANOPY_REACH={"c":Vector2(25,58),"f":Vector2(34,74)}
static var _open_spots={}
static var _tree_cells={}
static func _open_tree_spots(area: String, offset: Vector2) -> Array:
	var key="%s|%d|%d" % [area,int(offset.x),int(offset.y)]
	if not _open_spots.has(key):
		var trees=World.trees(area); var out=[]
		for i in trees.size():
			if not World.active_wild_tree(area,i): continue
			var at=Vector2(trees[i][0],trees[i][1])+offset
			if World.walkable(area,at) and not _under_canopy(area,at): out.append(i)
		_open_spots[key]=out
	return _open_spots[key]
static func _under_canopy(area: String, pos: Vector2) -> bool:
	if not _tree_cells.has(area):
		var cells={}; var path=World.GRID_LAYOUT_DIR+area+".json"
		var data=JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if data is Dictionary and data.get("rows") is Array:
			for y in data.rows.size():
				var row=str(data.rows[y])
				for x in row.length():
					if CANOPY_REACH.has(row[x]): cells[Vector2i(x,y)]=CANOPY_REACH[row[x]]
		_tree_cells[area]=cells
	var cells: Dictionary=_tree_cells[area]
	for cy in range(floori((pos.y-14.0)/16.0),floori((pos.y+66.0)/16.0)+1):
		for cx in range(floori((pos.x-42.0)/16.0),floori((pos.x+26.0)/16.0)+1):
			var reach=cells.get(Vector2i(cx,cy))
			if reach==null: continue
			var center=Vector2(cx*16+8,cy*16+8)
			if center.y-pos.y>-6.0 and center.y-pos.y<reach.y and absf(center.x-pos.x)<reach.x: return true
	return false
## 树洞老树：林子图里固定的几棵（不按存档、不按天），编号就是野树编号“图|序号”。
static func _hollow_trees() -> Array:
	if _hollows.is_empty():
		for area in HOLLOW_AREAS:
			var trees=World.trees(area); var ranked=[]
			for i in trees.size():
				if not World.active_wild_tree(area,i): continue
				if World.walkable(area,Vector2(trees[i][0],trees[i][1])+Vector2(0,16)): ranked.append([("hollow|%s|%d" % [area,i]).sha256_text(),i])
			ranked.sort_custom(func(a,b): return a[0]<b[0])
			for k in mini(HOLLOWS_PER_MAP,ranked.size()): _hollows.append("%s|%d" % [area,int(ranked[k][1])])
	return _hollows
func _hollow_spot(key: String) -> Dictionary:
	if not key in _hollow_trees(): return {}
	var area=key.get_slice("|",0); var tree=World.trees(area)[int(key.get_slice("|",1))]
	return {"area":area,"position":Vector2(tree[0],tree[1])+Vector2(0,16)}
func _valid_spot_searches(field: String, value: Variant, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=2 or not Ledger._integer(value.get("day"),1,today) or not value.get("used") is Array or value.used.is_empty(): return false
	var seen={}
	for spot in value.used:
		if not spot is String or seen.has(spot): return false
		seen[spot]=true
		var place=_shallow_spot(spot) if field=="shallow_searches" else _log_spot(spot) if field=="log_rolls" else _hollow_spot(spot)
		if place.is_empty(): return false
	return true
## 地图上今天的浅滩、朽木和树洞（翻过的标 available=false）。
func _spot_projection(s: Dictionary, day: int) -> Array:
	var out=[]
	for kind in [["shallow","shallow_searches",_shallows_today(day)],["log","log_rolls",_logs_today(day)],["hollow","hollow_peeks",_hollow_trees()]]:
		var searched=s.get(kind[1],{}); var used=searched.get("used",[]) if int(searched.get("day",0))==day else []
		for id in kind[2]:
			var place=_shallow_spot(id) if kind[0]=="shallow" else _log_spot(id) if kind[0]=="log" else _hollow_spot(id)
			out.append({"id":id,"kind":kind[0],"area":place.area,"x":place.position.x,"y":place.position.y,"available":not id in used})
	return out
func _valid_lamps(value: Variant, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty() or value.size()>LAMP_LIMIT: return false
	for id in value:
		var lamp=value[id]
		if not id is String or not id.begins_with("lamp_") or not lamp is Dictionary or lamp.size()!=5 or not lamp.get("area") in LAMP_AREAS or not Ledger._integer(lamp.get("x"),0,100000) or not Ledger._integer(lamp.get("y"),0,100000) or not Ledger._integer(lamp.get("day"),1,today) or not lamp.get("caught") is Dictionary or lamp.caught.size()>1: return false
		for key in lamp.caught:
			if not key is String or not key.is_valid_int() or int(key)<1 or int(key)>today or not lamp.caught[key] is Array or lamp.caught[key].size()>2: return false
	return true
## Lamps on the map with tonight's two insects (species shown only after 19:00).
## 档案 §22 老手: a caught insect arrives two levels up, kept as experience so the reload check holds.
func _veteran_levels(d: Dictionary, bug: Dictionary) -> void:
	if not _has_talent(d,"veteran"): return
	var level=int(bug.level)
	d.insects.gain_xp(str(bug.id),Insects.xp_for_level(mini(Insects.MAX_LEVEL,level+2))-Insects.xp_for_level(level))
## Found-insect talents the player holds now, recorded on the origin so a reload re-checks the same roll.
## 翻出来的虫要看天气（用户 2026-11-08）：虫不爱今天的天气就当没找到；积水里捞的不看（积水本身就是下过雨）。
## 镰刀割草蹦虫（2026-11-12 开局与玩法解锁，原件“割草”捉法）：用镰刀割掉杂草、草时 2% 蹦出一只虫（用户 2026-11-12 从 15% 改），和翻石块一样露出来、5 秒内捉
## （investigate_catch；计时走 investigation_advance）。别的工具清草不出虫。镰刀物品编号 tool_05_1（主线会话加回物品表）。
const SICKLE := "tool_05_1"
## 农场上用镰刀割掉会蹦虫的开局障碍（“割草”捉法）：杂草、高草。2026-11-15 修：11-14 总表合并把“草丛”（grass）并进了高草（tallgrass），
## 这里原来还写着 grass，农场开局的高草割了从此不蹦虫（核对工具 tools/qa/catch_audit/ 查出来的）。野外的高草走 _grass_pop。
const SICKLE_FIND_KINDS := ["weeds", "tallgrass"]
## 镰刀的两个用处（2026-11-12 主管定，数值暂定，交数值会话复核）：
## 一、谷物（总表 grain：稻穗、小麦、荞麦、大豆、红豆）成熟后要镰刀收割，割一下收一片：以点中的那格为中心 3×3（SICKLE_SWEEP=1）里
##   所有熟了的谷物格一起收，不多花体力。二、牧棚修好后割杂草、草丛得干草（[最少, 最多]），存进饲料槽；纤维照原来的掉。
## 2026-11-12 工具手感：谷物收割改成跟着镰刀扇形（Config.sickle_tiles，sickle_swing 一格格收），不再以点中那格为中心收 3×3。
const SICKLE_SWEEP := 0
## 区域挥动（2026-11-12 工具手感，参考星露谷）：蓄力的锄头、水壶，镰刀扇形。tiles 里每格照常走一条命令（各自检查能不能做），
## 只是免掉“够得着”检查、不另扣体力（体力由 tool_swing 按蓄力档扣）。返回每格的结果（按 tiles 顺序）。
var _area_swing := false
## runner：界面传自己的命令入口（它在命令外再弹获得物品、放音效、显示蹦出的虫），不传就直接走 command。
func swing_area(action: String, tiles: Array, extra: Dictionary = {}, runner: Callable = Callable()) -> Array:
	var out := []
	_area_swing = true
	for t in tiles:
		var args := {"plot_id": ClearMap.plot_id(t)}
		args.merge(extra)
		out.append(runner.call(action, args) if runner.is_valid() else command(action, args))
	_area_swing = false
	return out
## 镰刀挥一下（2026-11-12 用户：镰刀割面前一片）：人站的格子往面前数 2 排、每排 3 格（Config.sickle_tiles）；
## 熟了的谷物收割、杂草和草丛割掉（掉纤维、牧棚修好后得干草、可能蹦虫），别的格子不动。不耗体力。
## 返回 {"ok": true, "tiles": 这一片的格子, "cut": [{"tile", "action", "result"}...]}（只列做成了的）。
func sickle_swing(step: Vector2i, runner: Callable = Callable()) -> Dictionary:
	if _quantity(SICKLE) < 1: return _fail("tool_required")
	var here := Vector2i((player_position / float(ClearMap.TILE)).floor())
	var tiles: Array = Config.sickle_tiles(here, step)
	var cut := []
	# 每天补的杂物（2026-11-13）：这一片里镰刀能割的（杂草、高草；2026-11-14 起树枝、贝壳不算）一起割，农场、野外都算。
	var ds: Dictionary = _snapshot()
	var dstate := _debris_now(ds, _view_day(ds))
	for t in tiles:
		var dk := WildDebris.key_of(_area, t)
		var drec = dstate.spots.get(dk)
		if not drec is Dictionary or not SICKLE in WildDebris.KINDS[str(drec.kind)].tools: continue
		_area_swing = true
		var dr: Dictionary = runner.call("debris_hit", {"key": dk, "tool_id": SICKLE}) if runner.is_valid() else command("debris_hit", {"key": dk, "tool_id": SICKLE})
		_area_swing = false
		if dr.get("ok", false): cut.append({"tile": t, "action": "debris_hit", "result": dr})
	# 刚冒出来的野树小苗（农场上种的、野外的）镰刀也割得掉（2026-11-16 用户定：总表 wild_growth.stage_rows 里允许镰刀的段）
	var wday := int(_view_day(ds))
	for t in tiles:
		var tkey := ""
		if _area == World.FARM: tkey = World.FARM + "|" + ClearMap.plot_id(t)
		else:
			var idx := World.tree_index_at(_area, ClearMap.tile_center(t))
			if idx >= 0 and World.wood(_area).has(idx) and World.active_wild_tree(_area, idx): tkey = "%s|%d" % [_area, idx]
		if tkey == "" or not SICKLE in WorldObjects.wild_stage_rule(_wild_stage(ds, tkey, wday)).get("tools", []): continue
		_area_swing = true
		var wr: Dictionary = runner.call("wild_chop", {"tree_key": tkey, "tool_id": SICKLE}) if runner.is_valid() else command("wild_chop", {"tree_key": tkey, "tool_id": SICKLE})
		_area_swing = false
		if wr.get("ok", false): cut.append({"tile": t, "action": "wild_chop", "result": wr})
	if _area != World.FARM: return {"ok": true, "tiles": tiles, "cut": cut}
	var s: Dictionary = _snapshot()
	var cleared := _cleared(s)
	for t in tiles:
		var id := ClearMap.plot_id(t)
		var act := ""
		var plot: Dictionary = s.get("farm",{}).get("plots",{}).get(id,{})
		if _is_grain_plot(s, id) and not plot.is_empty(): act = "harvest"
		elif ClearMap.obstacle_at(t, cleared) != "" and ClearMap.tool_fits(ClearMap.obstacle_at(t, cleared), SICKLE): act = "clear_obstacle"
		if act == "": continue
		var r: Array = swing_area(act, [t], {"tool_id": SICKLE} if act == "clear_obstacle" else {}, runner)
		if r[0].get("ok", false): cut.append({"tile": t, "action": act, "result": r[0]})
	return {"ok": true, "tiles": tiles, "cut": cut}
const HAY_FROM_GRASS := {"weeds": [0, 1], "tallgrass": [1, 2]}
## 这种作物是不是谷物（要镰刀收割）；界面用它决定提示。
func is_grain_crop(crop: String) -> bool:
	return _is_clear_farm() and crop!="" and str(Catalog.items().get(crop,{}).get("cls",""))=="grain"
func _is_grain_plot(s: Dictionary, plot_id: String) -> bool:
	if not _is_clear_farm(): return false
	var crop=str(s.get("farm",{}).get("plots",{}).get(plot_id,{}).get("crop",""))
	return crop!="" and str(Catalog.items().get(crop,{}).get("cls",""))=="grain"
## 给野外会话的镰刀割杂草调：在 spot（这一丛草的编号）、area（地块所在区域）割下去，按“割草”捉法看蹦不蹦出虫；
## 蹦出来就写进 result.revealed（界面照割草的样子显示、等玩家按互动键捉）。要在命令执行里、捉虫解锁以后调；没网时自然不出虫。
func _grass_pop(d: Dictionary, spot: String, area: String, day: int, result: Dictionary) -> void:
	var found=_found_species("grass",area,day,spot,d)
	if found=="": return
	_investigation={"method":"grass","target":spot,"species":found,"day":day,"elapsed":0.0}
	result["revealed"]={"species":found,"name":str(InsectLife.metadata(found).get("name","")),"window":INVESTIGATION_WINDOW}
## 捉虫玩法解锁（2026-11-12 主管定，docs/gameplay/开局与玩法解锁.md 第三节）：第一次在斗虫用品店见到榊怜司，送捕虫网和瓢虫的同时给捉虫套件。
## 套件是小捕虫笼、在家里默认位置摆一个旧虫箱（docs/gameplay/虫箱.md 第五节）；虫箱和捕虫笼还没做（等用户认可样张），
## 现在只记下哪天解锁的（存档 insect_kit），做好后在这里补上发笼子、摆箱子。只给一次，给了返回 true。
func _grant_insect_kit(s: Dictionary, day: int) -> bool:
	if s.has("insect_kit"): return false
	s["insect_kit"]=day
	# 2026-11-12 虫箱代码：小捕虫笼，加家里储物箱旁边一个旧虫箱（小箱）。旧虫箱的家具图和摆放交家园会话接，这里先登记箱子。
	s["insect_cage"]={"kind":"small"}
	_place_old_box(s)
	return true
## 捉虫解锁了没有：拿到过捉虫套件，或者手上有捕虫网、已经有虫（老开局、测试给了网的照旧算解锁）。
func _insect_unlocked(s: Dictionary) -> bool:
	if not _is_clear_farm() or s.has("insect_kit") or _quantity("net")>0: return true
	return not s.get("insect_ecology",{}).get("origins",{}).is_empty()
## 捉虫解锁前做不了的东西（和虫有关的设备、家具；虫箱做好后加进来）。
const INSECT_UNLOCK_RECIPES=["breeding_box"]
func _found_species(method: String, area: String, day: int, plot: String, d: Dictionary) -> String:
	# 没有捕虫网之前（2026-11-12 开局与玩法解锁）：翻石块、摇树、割草这些只掉东西不出虫。
	if _is_clear_farm() and _quantity("net")<1: return ""
	var found=InsectLife.found_species(_save_id,method,area,day,plot,_find_talents(d,method))
	if found!="" and method!="puddle_v2" and not InsectLife.likes_weather(found,str(d.clock.snapshot().weather)): return ""
	if found!="" and not _rare_ok(found,method,plot,day,int(d.clock.snapshot().minute),str(d.clock.snapshot().weather)): return ""
	return found
## 稀有虫的条件满足了没有（用户 2026-11-09，见 InsectLife.RARE_CONDITIONS）；不是稀有虫的总算满足。
## 和天气一样只在出现时把关，读档核对不重算。
func _rare_ok(species: String, method: String, plot: String, day: int, minute: int, weather: String) -> bool:
	# 超自然虫（2026-11-13）：普通捕虫点、采集、诱饵这些来源都不出，只按各自的条件现身（spirit_call）。
	if InsectLife.supernatural(species): return false
	# 出没时段（2026-11-15 主管定，图鉴写的就是规则）：不在这种虫的时段里就不出来；陷阱杯埋了一整夜，不看收的钟点。
	# 只管清透农场；旧玩法农场（捕虫配置第 1 版）保留原来的示例语义。
	if _is_clear_farm() and not method in InsectLife.TIME_FREE_METHODS and not InsectLife.active_at(species,minute): return false
	match InsectLife.rare_condition(species):
		"night": return minute>=InsectLife.NIGHT_MINUTE
		"sun": return weather=="sun"
		"full_moon": return InsectLife.full_moon(day)
		"storm": return weather=="storm"
		"bait": return method in ["honey","trap"]
		"old_tree": return method in ["hollow","hollow_night","tree","tree_evening"] and plot in _oldest_trees()
	return true
## 超自然虫要修好惊蛰宫后山小祠（ruin_11）才出现。测试的会话子类可以改写。
func _spirit_unlocked(d: Dictionary) -> bool:
	return d.progression_view.get("regions",{}).has(InsectLife.SPIRIT_UNLOCK)
## 界面用：此刻在这里按互动键能不能请出一只超自然虫（修好后山小祠、带着网、条件都对上）；返回 {name, species} 或空。
## 家里电视用（2026-11-13）：后山小祠修好了没有、哪几种超自然虫已经见过（没修好为空）。
func tv_context() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var d=_domains_for_tick()
	if not d.get("ok",false) or not _spirit_unlocked(d): return {}
	var known: Dictionary=_sfield("acquisition_history",{}).get("known_insects",{})
	var caught=[]
	for name in InsectLife.SUPERNATURAL:
		var species=InsectLife.Catalog.species_id(str(name))
		if species=="" or known.has(species): caught.append(str(name))
	return {"spirit":true,"caught":caught}
func spirit_ready() -> Dictionary:
	if ledger==null or not _is_clear_farm() or _quantity("net")<1: return {}
	var d=_domains_for_tick()
	if not d.get("ok",false) or not _spirit_unlocked(d): return {}
	return _spirit_here(_snapshot(),d,int(d.clock.snapshot().day))
## 超自然虫（2026-11-13）：站的地方、时段、天气、季节、满月、手上带的东西都对上、还没捉到过的那一种（没有为空）。
func _spirit_here(s: Dictionary, d: Dictionary, day: int) -> Dictionary:
	var clock: Dictionary=d.clock.snapshot(); var minute=int(clock.minute); var weather=str(clock.weather); var season=str(d.clock.calendar().season)
	var known: Dictionary=s.get("acquisition_history",{}).get("known_insects",{})
	for name in InsectLife.SUPERNATURAL:
		var rule: Dictionary=InsectLife.SUPERNATURAL[name]
		if rule.get("altar",false): continue
		var species=InsectLife.Catalog.species_id(str(name))
		if species=="" or known.has(species) or d.insects.snapshot().bugs.has(InsectLife.spirit_bug(species).get("id","")): continue
		if str(rule.get("area",""))!="" and _area!=str(rule.area): continue
		if rule.has("weather") and not weather in rule.weather: continue
		if rule.has("season") and season!=str(rule.season): continue
		if rule.get("full_moon",false) and not InsectLife.full_moon(day): continue
		if not InsectLife.spirit_time_ok(rule,minute): continue
		if str(rule.get("item",""))!="" and _quantity(str(rule.item))<1: continue
		if not _spirit_spot(s,str(rule.get("point","")),day): continue
		return {"name":str(name),"species":species}
	return {}
func _spirit_spot(s: Dictionary, point: String, _day: int) -> bool:
	if point=="burnt":
		for key in s.get("lightning",{}).get("burnt",{}):
			var place=_tree_place(str(key))
			if str(place.area)==_area and player_position.distance_to(place.position)<=InsectLife.SPIRIT_REACH: return true
		return false
	if not TileMaps.has(_area): return false
	var points: Dictionary=TileMaps.facts(_area).get("points",{})
	return points.has(point) and player_position.distance_to(points[point])<=InsectLife.SPIRIT_REACH
## 每张林子图最老的那棵树：树洞老树里排第一的（固定）。
## 今天这位村民透露的线索：挑一种还没捉到的稀有虫（按存档、村民、天定）。
## 村民当面提示：这位村民这次该说哪句（编号），没有就空。条件照玩家体验会话的编号表（2026-11-13，暂定）。
## 旧矿（黑川源藏）、施肥（松原莉央）两句由界面在进铁匠铺、杂货店时说，聊天不重复。
func _villager_tip(npc_id: String, day: int, d: Dictionary, s: Dictionary) -> String:
	if not _is_clear_farm(): return ""
	var ready=[]
	if day>=2 and not s.has("rod_gift") and _rod_item()=="": ready.append("rod")
	if day>=3 and s.get("livestock",{}).get("pet",{}).is_empty(): ready.append("pet")
	if day>=5: ready.append("furniture")
	if day>=8 and _barn_old(s): ready.append("barn")
	var bugs: Dictionary=d.insects.snapshot().bugs
	if bugs.size()>=3: ready.append("bug_tools")
	var kinds={}
	for id in bugs:
		var sp=str(bugs[id].get("species",""))
		if kinds.has(sp):
			ready.append("breeding")
			break
		kinds[sp]=true
	return VillagerHints.pick(npc_id,ready,s.get("villager_hints",{}))
## 超自然虫的传说：这次该讲哪段（hint.legend.<编号>），没有就空。要修好惊蛰宫后山小祠（ruin_11）。
func _villager_legend(npc_id: String, day: int, d: Dictionary, s: Dictionary) -> String:
	if not _is_clear_farm() or not d.get("progression_view",{}).get("regions",{}).has("ruin_11"): return ""
	var caught=[]
	for id in d.get("progression_view",{}).get("catalog",{}): caught.append(str(InsectLife.metadata(str(id)).get("name","")))
	var got=VillagerHints.legend_for(npc_id,caught,s.get("villager_hints",{}))
	if got.is_empty(): return ""
	if not got[1] and _wind_roll(_save_id,day,"legend|"+npc_id)>=0.2: return ""
	return str(got[0])
func _insect_hint(npc_id: String, day: int, d: Dictionary) -> String:
	if not _is_clear_farm() or _wind_roll(_save_id,day,"insect_hint|"+npc_id)>=0.25: return ""
	var caught=d.get("progression_view",{}).get("catalog",{})
	var pool=[]
	for id in InsectLife.species():
		if InsectLife.rare_condition(id)!="" and not InsectLife.supernatural(id) and not caught.has(id): pool.append(id)
	if pool.is_empty(): return ""
	pool.sort()
	var pick=pool[mini(pool.size()-1,int(_wind_roll(_save_id,day,"insect_hint_pick|"+npc_id)*pool.size()))]
	return InsectLife.rare_hint(pick,func(area): return World.area_name(area))
## 这位村民这周想换的虫（没有或已换过为空）。
func _trade_view(npc_id: String, day: int, s: Dictionary) -> Dictionary:
	if not _is_clear_farm() or not Config.VILLAGER_DUELS.has(npc_id): return {}
	var week=int((day-1)/7); var offer=InsectLife.trade_offer(_save_id,npc_id,week,true)
	var trades=s.get("insect_trades",{})
	if offer.is_empty() or (int(trades.get("week",-1))==week and npc_id in trades.get("npcs",[])): return {}
	offer["text"]="我想要一只%s，拿我的%s跟你换，怎么样？（换来的和你交出的同级）" % [offer.want_name,offer.give_name]
	return offer
func _oldest_trees() -> Array:
	var out=[]; var seen={}
	for key in _hollow_trees():
		var area=key.get_slice("|",0)
		if not seen.has(area): seen[area]=true; out.append(key)
	return out
func _find_talents(d: Dictionary, method: String) -> Dictionary:
	var out={}
	var talent={"stone":"sharp_eye","tree":"tree_shaker","tree_evening":"tree_shaker","honey":"lure_master"}.get(method,"")
	if talent!="" and _has_talent(d,talent): out["bonus"]=float(InsectLife.TALENT_BONUS[method])
	if _has_talent(d,"expert"): out["expert"]=true
	return out
func _lamp_projection(s: Dictionary, d: Dictionary, day: int, minute: int) -> Array:
	var out=[]
	for id in s.get("lamps",{}):
		var lamp=s.lamps[id]; var caught=lamp.get("caught",{}).get(str(day),[]).map(func(v): return int(v)); var bugs=[]
		for slot in 2:
			var species=_found_species("lamp",str(lamp.area),day,"%s|%s|%d" % [lamp.area,id,slot],d) if minute>=1140 and not slot in caught else ""
			bugs.append({"slot":slot,"species":species,"species_name":str(InsectLife.metadata(species).get("name","")) if species!="" else ""})
		out.append({"id":id,"area":str(lamp.area),"x":float(lamp.x),"y":float(lamp.y),"insects":bugs})
	return out
# Seconds a revealed insect waits for the click (档案 §14 says 5 s for stones; also used for grass).
const INVESTIGATION_WINDOW=5.0
## The revealed-but-uncaught insect of a close-up search (not saved: leaving or reloading lets it go).
var _investigation={}
## Advanced by the close-up screen each frame, like the fishing and battle engines.
func investigation_advance(delta: float) -> Dictionary:
	if _investigation.is_empty() or not is_finite(delta) or delta<0: return {}
	_investigation.elapsed=float(_investigation.elapsed)+minf(delta,0.5)
	return {"elapsed":_investigation.elapsed,"window":INVESTIGATION_WINDOW,"escaped":_investigation.elapsed>INVESTIGATION_WINDOW}
func investigation_cancel() -> void:
	_investigation={}
## Today's grass clumps: three per map, chosen by save and day (provisional).
func _bushes_today(identity: String, day: int) -> Array:
	return _today_list("bushes",identity,day,ClearMap.BUSH_SPOTS,_bushes_build.bind(identity,day))
func _bushes_build(identity: String, day: int) -> Array:
	var by_area={}
	for id in ClearMap.BUSH_SPOTS:
		var area=ClearMap.bush_area(id)
		if not by_area.has(area): by_area[area]=[]
		by_area[area].append([("%s|bushes|%d|%s" % [identity,day,id]).sha256_text(),id])
	var out=[]
	for area in by_area:
		var ranked=by_area[area]; ranked.sort_custom(func(a,b): return a[0]<b[0])
		for i in mini(3,ranked.size()): out.append(ranked[i][1])
	out.sort()
	return out
func _valid_bush_searches(value: Variant, identity: String, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=2 or not Ledger._integer(value.get("day"),1,today) or not value.get("used") is Array or value.used.is_empty(): return false
	var allowed=_bushes_today(identity,int(value.day)); var seen={}
	for bush in value.used:
		if not bush is String or not bush in allowed or seen.has(bush): return false
		seen[bush]=true
	return true
## 夜里有鸣虫在叫的草丛标 singing（界面在那儿放虫鸣，地图上不画虫，用户 2026-11-09 听声找虫）。
func _bush_projection(s: Dictionary, day: int, d: Dictionary = {}, minute: int = 0) -> Array:
	var searched=s.get("bush_searches",{}); var used=searched.get("used",[]) if int(searched.get("day",0))==day else []; var out=[]
	var night=not d.is_empty() and minute>=InsectLife.NIGHT_MINUTE
	for id in _bushes_today(_save_id,day):
		var at=ClearMap.bush_spot(id); var open=not id in used
		var singers=_singers_tonight(day,d) if night and open else {}
		var bush={"id":id,"area":ClearMap.bush_area(id),"x":at.x,"y":at.y,"available":open,"singing":singers.has(id)}
		# 叫的是哪种虫就放哪种叫声（2026-11-10），只给声音编号，不给虫名。
		if singers.has(id): bush.song=InsectLife.song_of(str(singers[id]))
		out.append(bush)
	return out
## 今晚哪些草丛里藏着鸣虫：草丛 → 虫种（按存档、天气、天赋，一天算一次）。
func _singers_tonight(day: int, d: Dictionary) -> Dictionary:
	var key="%s|%d|%s|%s" % [_save_id,day,str(d.clock.snapshot().weather),JSON.stringify(_find_talents(d,"bush_night"))]
	if not _spot_days.has(key):
		var out={}
		for id in _bushes_today(_save_id,day):
			var found=_found_species("bush_night",ClearMap.bush_area(id),day,id,d)
			if found!="": out[id]=found
		_spot_days[key]=out
	return _spot_days[key]
func _valid_tree_shakes(value: Variant, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=2 or not Ledger._integer(value.get("day"),1,today) or not value.get("used") is Array or value.used.is_empty(): return false
	var seen={}
	for key in value.used:
		if not key is String or _tree_place(key).area=="" or seen.has(key): return false
		seen[key]=true
	return true
func _valid_honey_trees(value: Variant, s: Dictionary, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty(): return false
	for key in value:
		if not key is String or _tree_place(key).area=="" or not Ledger._integer(value[key],1,today): return false
	return true
## The nearest live tree within reach in `area` (for smearing honey), or "".
func honey_tree_near(area: String, pos: Vector2) -> String:
	if ledger==null or not _is_clear_farm(): return ""
	var s=_snapshot(); var best=""; var best_distance=HONEY_REACH
	for key in _lightning_trees(s,s.get("lightning",{"burnt":{},"removed":{}}),area):
		var place=_tree_place(key)
		if place.area==area and pos.distance_to(place.position)<=best_distance: best=key; best_distance=pos.distance_to(place.position)
	return best
## 抹了诱饵的树：当天夜里（19 点后）或第二天起能去看（用户 2026-11-09）。
func _honey_projection(s: Dictionary, day: int, minute: int = 0) -> Array:
	var out=[]
	for key in s.get("honey_trees",{}):
		var place=_tree_place(key)
		out.append({"key":key,"area":place.area,"x":place.position.x,"y":place.position.y,"ready":int(s.honey_trees[key])<day or minute>=InsectLife.NIGHT_MINUTE})
	return out
## 抹树的发酵水果诱饵：熟香蕉饵（新表编号沿用 swift_jelly）。
const LURE_BAIT="熟香蕉饵"
func _lure_bait() -> String:
	return ItemNames.id(LURE_BAIT,"swift_jelly")
## 陷阱杯（用户 2026-11-09）：埋在户外地上放饵，第二天收，收的时候杯子拿回来。杯子是物品“陷阱杯”（trap_cup，物品会话 2026-11-10 加）；
## 物品表里还没有它时（物品分支合进来之前）先拿陶碗代替。
const TRAP_LIMIT=3
const TRAP_CUPS=["陷阱杯","陶碗"]
func _trap_cup() -> String:
	for name in TRAP_CUPS:
		var id=ItemNames.id(name)
		if id!="": return id
	return ""
const TRAP_BAITS=["熟香蕉饵","蚕蛹饵","鲣节碎"]
func _trap_bait() -> String:
	for name in TRAP_BAITS:
		var id=ItemNames.id(name)
		if id!="" and _quantity(id)>0: return id
	return ""
func _valid_traps(value: Variant, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty() or value.size()>TRAP_LIMIT: return false
	for id in value:
		var trap=value[id]
		if not id is String or not id.begins_with("trap_") or not id.trim_prefix("trap_").is_valid_int() or not trap is Dictionary or trap.size()!=4 or not Ledger._keys(trap,["area","x","y","day"]): return false
		if not World.AREAS.has(str(trap.get("area",""))) or World.spec(str(trap.area)).get("interior",false) or not Ledger._integer(trap.get("x"),0,100000) or not Ledger._integer(trap.get("y"),0,100000) or not Ledger._integer(trap.get("day"),1,today): return false
	return true
func _trap_projection(s: Dictionary, day: int) -> Array:
	var out=[]
	for id in s.get("traps",{}):
		var trap=s.traps[id]
		out.append({"id":id,"area":str(trap.area),"x":float(trap.x),"y":float(trap.y),"ready":int(trap.day)<day})
	return out
## A trainer's insect for round `index`: generated like a capture, at the listed level.
## 能上场斗虫：农场里幼虫不能斗（用户 2026-11-01），换人、算剩几只时只数成虫。
## 村民斗虫：这只虫算哪一类（融合虫、远古虫、普通虫）。
func _duel_kind(bug: Dictionary) -> String:
	if bug.has("parts"): return "fused"
	return "ancient" if InsectLife.metadata(str(bug.species)).get("ancient",false) else "normal"
## 这只虫合不合条件（种类、体型；融合虫按主体看体型）。
func _duel_fits(bug: Dictionary, rule: Dictionary) -> bool:
	if not bug.get("adult",true): return false
	if rule.has("kinds") and not _duel_kind(bug) in rule.kinds: return false
	var size=Config.insect_size(str(InsectLife.metadata(str(bug.get("parts",[bug.species])[0])).get("name","")))
	if rule.has("size_max") and size>float(rule.size_max)+0.001: return false
	if rule.has("size_min") and size<float(rule.size_min)-0.001: return false
	if rule.has("element") and str(bug.element)!=str(rule.element): return false
	return true
## 这只虫哪几项不合条件（切磋面板在虫卡上标原因用，2026-11-16）："kind" 种类、"size" 体型、"element" 系别；判定同 _duel_fits。
func _duel_misfit(bug: Dictionary, rule: Dictionary) -> Array:
	var out=[]
	if rule.has("kinds") and not _duel_kind(bug) in rule.kinds: out.append("kind")
	var size=Config.insect_size(str(InsectLife.metadata(str(bug.get("parts",[bug.species])[0])).get("name","")))
	if (rule.has("size_max") and size>float(rule.size_max)+0.001) or (rule.has("size_min") and size<float(rule.size_min)-0.001): out.append("size")
	if rule.has("element") and str(bug.element)!=str(rule.element): out.append("element")
	return out
func _duel_rule_text(rule: Dictionary) -> String:
	var parts=[]
	if rule.has("kinds"): parts.append("只能用"+"、".join(rule.kinds.map(func(k): return Config.DUEL_KIND_NAMES.get(k,k))))
	if rule.has("size_min") and rule.has("size_max"): parts.append("只能用%s的虫" % Config.SIZE_NAMES.get(float(rule.size_max),""))
	elif rule.has("size_max"): parts.append("只能用%s的虫" % Config.SIZE_NAMES.get(float(rule.size_max),"") if float(rule.size_max)<0.6 else "只能用%s及以下的虫" % Config.SIZE_NAMES.get(float(rule.size_max),""))
	elif rule.has("size_min"): parts.append("只能用%s及以上的虫" % Config.SIZE_NAMES.get(float(rule.size_min),""))
	parts.append("出场 %d 只" % int(rule.get("count",1)))
	return "，".join(parts)
## 本周出场条件（用户 2026-11-01：每周换）：按存档、村民、周数从种类、体型、数量里抽一到三项；
## 村民凑不出合条件的虫时重抽。
func _duel_rule(npc: String, week: int) -> Dictionary:
	var unl=_rival_unlocks(); var kid=RivalTiers.normal_only(Village.person(npc))
	for attempt in 12:
		var roll=func(tag: String) -> float: return _wind_roll(_save_id,week*7+1,"duel_rule|%s|%d|%s" % [npc,attempt,tag])
		var r=roll.call("n"); var n=1 if r<0.6 else (2 if r<0.9 else 3)
		var order=["kinds","size","count"]; var picked=[]
		for i in n:
			var k=mini(order.size()-1,int(floor(roll.call("dim%d" % i)*order.size()))); picked.append(order[k]); order.remove_at(k)
		var rule={"count":1}
		for dim in picked:
			var options: Array=Config.DUEL_RULE_OPTIONS[dim]
			var index=Config.weighted_index(Config.DUEL_KIND_WEIGHTS,roll.call(dim)) if dim=="kinds" else mini(options.size()-1,int(floor(roll.call(dim)*options.size())))
			var choice=options[index]
			if dim=="kinds":
				rule.kinds=choice.duplicate()
				# 2026-11-13：玩家还没解锁的种类不出（远古要宝物殿、融合要本殿）；孩子只用普通虫，不出种类条件。
				if kid or ("ancient" in choice and not unl.ancient) or ("fused" in choice and not unl.fused): rule.erase("kinds")
			elif dim=="size": rule.merge(choice)
			else: rule.count=int(choice)
		if _duel_pool(rule).size()>=int(rule.count): return rule
	return {"count":1}
## 村民这边能上的虫种：没限种类时用普通虫；限远古就用远古虫；限融合时主体是普通虫（另配一只融合的另一半）。
## NPC 对手能用的虫种类跟着玩家的惊蛰宫修复进度走（用户 2026-11-13 定，见 runtime/rival_tiers.gd）：修好了哪几处。
func _rival_unlocks() -> Dictionary:
	if unlock_all: return {"fused":true,"ancient":true,"super":true}
	return RivalTiers.unlocks(_progress_regions(_snapshot()) if ledger!=null else {})
## 斗虫大会的强弱（2026-11-13 用户定：不按年份，按玩家当时的解锁进度换对手阵容，决赛要拼尽全力才能赢）。
func _cup_tier(index: int, _year: int = 0) -> int:
	return Dojo.cup_tier_stage(index,RivalTiers.stage(_rival_unlocks()))
## 斗虫大会对手的虫：解锁了远古就混远古虫，解锁了超自然就混超自然虫，解锁了融合每人一只配上另一半。
func _cup_rule() -> Dictionary:
	var u=_rival_unlocks()
	return {"count":Dojo.CUP_TEAM,"kinds":["normal","ancient"] if u.ancient else ["normal"],"super":u.super,"fuse_slots":1 if u.fused else 0}
## 合条件的虫种。kinds 是种类条件（双方同受限）；super 为真时普通虫里混超自然虫（超自然虫只有后山小祠修好后才给 NPC 用）；
## tiers 直接指定要哪几级（试炼之窟按层用，不看 kinds）。
func _duel_pool(rule: Dictionary) -> Array:
	var kinds=rule.get("kinds",["normal"]); var tiers: Array=rule.get("tiers",[]); var out=[]
	for id in InsectLife.species():
		var m=InsectLife.metadata(id)
		if not m.get("adult",false) or m.get("legendary",false): continue
		var tier=RivalTiers.tier_of(m)
		if not tiers.is_empty():
			if not tier in tiers: continue
			if tier=="normal" and m.get("acquisition_kind","")!="wild_capture": continue
		elif tier=="ancient":
			if not "ancient" in kinds: continue
		elif tier=="super":
			if not rule.get("super",false) or not ("normal" in kinds or "fused" in kinds): continue
		elif m.get("acquisition_kind","")!="wild_capture" or not ("normal" in kinds or "fused" in kinds): continue
		var size=Config.insect_size(str(m.get("name","")))
		if rule.has("size_max") and size>float(rule.size_max)+0.001: continue
		if rule.has("size_min") and size<float(rule.size_min)-0.001: continue
		if rule.has("element") and str(m.get("element",""))!=str(rule.element): continue
		out.append(str(id))
	out.sort()
	return out
## 村民的队伍（开打时定下）：六成用自己偏爱的虫种（合条件的话），其余从合条件的虫种里抽；
## 等级＝玩家虫包里合条件的最强几只的平均等级，惊蛰宫每修好一处，下限高 1 级（开发定（用户 2026-11-09 授权））。
func _duel_team(d: Dictionary, npc: String, rule: Dictionary) -> Array:
	var count=int(rule.get("count",1)); var bugs=d.insects.snapshot().bugs; var levels=[]
	for id in bugs:
		if _in_bag(d,id) and _duel_fits(bugs[id],rule): levels.append(int(bugs[id].level))
	levels.sort(); levels.reverse()
	var top=levels.slice(0,count); var total=0
	for level in top: total+=level
	var base=1 if top.is_empty() else int(round(float(total)/top.size()))
	var level=clampi(maxi(base,1+d.progression_view.get("regions",{}).size()),1,Insects.MAX_LEVEL)
	# 2026-11-13：种类不超过玩家已解锁的。孩子和不碰虫的（1～2 档、身份是儿童或青少年，见 rival_tiers.gd 的 normal_only）只用普通虫，斗虫大会里也是；大人在后山小祠修好后普通虫里混超自然虫；
	# 偏爱远古虫的（巫女久世小澄、老祭司久世守一）在宝物殿修好后、没限种类时也用自己的远古虫。
	var unl=_rival_unlocks(); var adult=not RivalTiers.normal_only(Village.person(npc))
	var prule=rule.duplicate(true); prule["super"]=(bool(rule.get("super",false)) or unl.super) and adult
	if not adult: prule["kinds"]=["normal"]; prule.erase("fuse_slots") # 孩子和不碰虫的连斗虫大会也只用普通虫
	if "ancient" in prule.get("kinds",[]) and not unl.ancient: prule.kinds=prule.kinds.filter(func(k): return k!="ancient")
	if "fused" in prule.get("kinds",[]) and not unl.fused: prule.kinds=prule.kinds.filter(func(k): return k!="fused")
	if prule.has("kinds") and prule.kinds.is_empty(): prule.kinds=["normal"]
	var pool=_duel_pool(prule); var partners=_duel_pool({"kinds":["normal"]}); var team=[]
	var all_favorites=Config.VILLAGER_DUELS[npc].favorites.map(func(n): return InsectLife.Catalog.species_id(str(n))).filter(func(id): return id!=null)
	if unl.ancient and adult and not rule.has("kinds"):
		var ancients=_duel_pool(prule.merged({"kinds":["ancient"]},true))
		for id in all_favorites:
			if str(id) in ancients and not str(id) in pool: pool.append(str(id))
	var favorites=all_favorites.filter(func(id): return id in pool)
	var week=int((int(d.clock.snapshot().day)-1)/7)
	for i in count:
		var roll=func(tag: String) -> float: return _wind_roll(_save_id,week*7+1,"duel_team|%s|%d|%s" % [npc,i,tag])
		var source=favorites if not favorites.is_empty() and roll.call("fav")<0.6 else pool
		var species=str(source[mini(source.size()-1,int(floor(roll.call("pick")*source.size())))])
		pool.erase(species); favorites.erase(species)
		var entry=[species,level]
		if "fused" in prule.get("kinds",[]) or i<int(prule.get("fuse_slots",0)):
			var others=partners.filter(func(id): return id!=species)
			entry.append(str(others[mini(others.size()-1,int(floor(roll.call("partner")*others.size())))]))
		team.append(entry)
	return team
## 斗虫强度的粗估：血量按五分之一计，加上其余五项（开发定（用户 2026-11-09 授权））。
static func _duel_budget(stats: Dictionary) -> float:
	return float(stats["血量"])*0.2+float(stats["攻击"])+float(stats["防御"])+float(stats["耐久"])+float(stats["速度"])+float(stats["敏捷"])
## 村民的一只虫（用户 2026-11-01）：难度档就是培养程度——个体值在本种范围里的位置（1 档最低、10 档最高）、
## 喂养加成（2 档以下没喂，10 档喂满）、技能（高档提前学会好技能）、被动（8 档以上给好被动，暂时只有硬壳能生效）；
## 融合虫每项取两种里高的、技能两边挑。最后把属性总量缩放到“同种同级、没培养过的野虫（个体居中、没喂）× 档位系数”
## （隐藏系数，用户 2026-11-01：刚抓的野虫打 1～5 档胜率约九成、七成、四成、两成、几乎赢不了，6～10 档要培养才打得过），
## 个体值、喂养分配和缩放为开发定（用户 2026-11-09 授权）；技能取得和被动门槛仍由对应会话处理。factor 只给标定模拟用。
func _duel_actor(entry: Array, tier: int, event: String, factor: float = -1.0) -> Dictionary:
	var main=str(entry[0]); var level=int(entry[1]); var partner=str(entry[2]) if entry.size()>2 else ""
	var bug=InsectLife.generated("duel",main,event)
	if bug.is_empty(): return {}
	tier=clampi(tier,1,10)
	var rng=RandomNumberGenerator.new(); rng.seed=(_save_id+"|duel_quality|"+event).sha256_text().substr(0,15).hex_to_int()
	var q=float(tier-1)/9.0; var kinds=[main]+([partner] if partner!="" else [])
	var plain=bug.duplicate(true); bug["nourish"]={}
	for attr in Insects.ATTRS:
		var mid=0.0
		for sp in kinds:
			var span=InsectLife.core_config().species_data[sp].range[attr]; mid=maxf(mid,(float(span[0])+float(span[1]))*0.5)
		plain.stats[attr]=mid; plain.fed[attr]=0
		var best=0.0
		for sp in kinds:
			var span=InsectLife.core_config().species_data[sp].range[attr]
			best=maxf(best,float(span[0])+(float(span[1])-float(span[0]))*clampf(q+rng.randf_range(-0.05,0.05),0.0,1.0))
			bug.growth[attr]=maxf(float(bug.growth[attr]),float(InsectLife.core_config().species_data[sp].growth[attr]))
		bug.stats[attr]=int(round(best))
		if tier>2: bug.nourish[attr]=clampi(int(round(Insects.NOURISH_CAP*float(tier-2)/8.0))+rng.randi_range(-2,2),0,Insects.NOURISH_CAP)
	bug.level=level
	plain.level=level; plain.growth=bug.growth.duplicate()
	var values=Insects.stats_of(bug)
	var target=_duel_budget(Insects.stats_of(plain))*(float(Config.DUEL_TIER_FACTORS[tier]) if factor<0.0 else factor)
	var scale=clampf(target/maxf(1.0,_duel_budget(values)),0.4,3.0)
	for attr in values: values[attr]=round(float(values[attr])*scale)
	var skill_level=clampi(level+tier-5,1,Insects.MAX_LEVEL) if tier>=5 else clampi(level-int((5-tier)/2),1,Insects.MAX_LEVEL)
	var names=InsectLife.skills_for(main,skill_level)
	if partner!="":
		for name in InsectLife.skills_for(partner,skill_level):
			if not name in names: names.append(name)
		names=names.slice(maxi(0,names.size()-4))
	var actor={"id":"practice_rival","element":bug.element,"stats":values,"affection":0,"passive":"none","skills":InsectLife.battle_skills(names)}
	_fighter_traits(actor,str(bug.id),main)
	BattlePassive.apply(actor,main) # 习性被动（用户 2026-11-09 改定：每种虫都有，不再给 8 档以上补硬壳）
	# 对手的打法（开发定（用户 2026-11-09 授权））：3 档起按虫种身法挑一种，熟练度随档位升到满。
	if tier>=3: actor["tactic"]={"id":{"brawler":"guard","skirmisher":"skirmish","scrapper":"grapple"}.get(str(actor.style),"assault"),"skill":clampf(float(tier-2)/8.0,0.0,1.0)}
	return {"species":main,"partner":partner,"level":level,"actor":actor}
## 村民斗虫面板：条件、本周对手、能派的虫（虫包里合条件、这轮还没输过的）和不合条件的虫。
func duel_status(npc: String) -> Dictionary:
	if ledger==null or not _is_clear_farm() or not Config.VILLAGER_DUELS.has(npc): return {}
	var s=_snapshot(); var d=_domains_for_tick(); var week=int((int(d.clock.snapshot().day)-1)/7)
	var spec=Config.VILLAGER_DUELS[npc]; var run=s.get("duel_run",{})
	var going=run.get("npc","")==npc and int(run.get("week",-1))==week
	var rule=run.rule if going else _duel_rule(npc,week)
	var team=run.team if going else _duel_team(d,npc,rule)
	var bugs=d.insects.snapshot().bugs; var eligible=[]; var blocked=[]
	for id in bugs:
		if not _in_bag(d,id) or not bugs[id].adult or (going and id in run.get("fallen",[])): continue
		if _duel_fits(bugs[id],rule): eligible.append(id)
		else: blocked.append(id)
	var tier=int(spec.tier)
	return {"rule":_duel_rule_text(rule),"count":int(rule.get("count",1)),"tier":tier,"tier_name":Config.DUEL_TIER_NAMES[clampi(tier,1,10)],"prize":Config.duel_prize(tier,int(rule.get("count",1))),"done":int(s.get("duels",{}).get(npc,-1))==week and not going,"round":int(run.index) if going else 0,
		"team":team.map(func(e): return {"name":str(InsectLife.metadata(str(e[0])).get("name",""))+("·"+str(InsectLife.metadata(str(e[2])).get("name",""))+"（融合）" if e.size()>2 else ""),"level":int(e[1])}),"eligible":eligible,"blocked":blocked,
		"spec":rule.duplicate(true),"why":blocked.reduce(func(acc,id): acc[id]=_duel_misfit(bugs[id],rule); return acc,{})}
func _valid_duel_run(value: Variant, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or not Config.VILLAGER_DUELS.has(value.get("npc","")): return false
	for key in value:
		if not key in ["npc","week","index","rule","team","fighter","fallen","battle"]: return false
	var rule=value.get("rule")
	if not rule is Dictionary or not Ledger._integer(rule.get("count"),1,3): return false
	for key in rule:
		if not key in ["count","kinds","size_max","size_min"]: return false
	if rule.has("kinds") and (not rule.kinds is Array or rule.kinds.is_empty() or rule.kinds.any(func(k): return not k in ["normal","ancient","fused"])): return false
	for key in ["size_max","size_min"]:
		if rule.has(key) and not Arena._number(rule[key],0.4,2.0): return false
	var count=int(rule.count)
	if not Ledger._integer(value.get("week"),0,int((today-1)/7)) or not value.get("team") is Array or value.team.size()!=count or not Ledger._integer(value.get("index"),0,count-1): return false
	for e in value.team:
		if not e is Array or not e.size() in [2,3] or not e[0] is String or InsectLife.metadata(str(e[0])).is_empty() or not Ledger._integer(e[1],1,Insects.MAX_LEVEL): return false
		if e.size()==3 and (not e[2] is String or InsectLife.metadata(str(e[2])).is_empty()): return false
	if value.has("fighter") and not value.fighter is String: return false
	if value.has("battle") and not value.battle is String: return false
	return not value.has("fallen") or (value.fallen is Array and value.fallen.size()<count and value.fallen.all(func(id): return id is String))
## 锻炼记录（可选字段，旧档没有）：{虫编号: {"day": 最近一次练的日子, "styles": {打法: 熟练度 1～100}}}。
## 虫被押掉、进养蛊瓮、融合掉后记录还在也算对（虫编号不会重复使用；从瓮里活着回来的虫接着用）。
## 虫箱仓库（2026-11-11 主管定，越玩越慢）。可选存档 insect_storage {虫编号: {"bug": 整只虫, "origin": 来历, "day": 入库那天}}。
## 仓库里的虫不在虫箱（insects.bugs）和来历表（insect_ecology.origins）里：每天结算、每条命令的来历核对、视图里逐只算属性
## 都轮不到它们，喂养、虫包、繁殖、养蛊、融合、献虫、换虫、斗虫这些按编号找虫箱的入口自然找不到。
## —— 虫箱和捕虫笼（2026-11-12，docs/gameplay/虫箱.md）——
## 发过捉虫套件（存档 insect_cage）的存档进新模式：虫住在箱子里（存档 insect_boxes {箱子编号: {kind, tier, area, pos, ids}}），
## 箱外的虫在捕虫笼里（就是原来的仓库 insect_storage：不参与每天结算，取出时补到手天数）。老存档和测试的老开局不进新模式。
## 旧虫箱默认摆在一楼储物箱旁边（格 11,11，房子 2 级起前屋往下挪 10 格是 11,21），是真的家具（insect_box_old_s，家园会话 2026-11-12）；
## 位置被占就近放（整屋放不下的极少，不补）。
func _place_old_box(s: Dictionary) -> void:
	var level=clampi(int(s.get("production",{}).get("house",0)),0,3)
	var decor: Dictionary=s.get("decor",{}).duplicate(true)
	var fitted=HomeLayout.fit(level,"home",decor.get("home",{}),_decor_sizes(),{"11,%d" % (21 if level>=2 else 11):"insect_box_old_s"},_decor_kinds())
	decor["home"]=fitted.home; s["decor"]=decor
	_box_reconcile(s)
## 屋里的虫箱家具（升级、迁移、收回背包、摆下收起都会让它们挪位置或换键）对上存档里的箱子记录，规则在 insect_box_layout.gd。
func _box_reconcile(s: Dictionary) -> void:
	var furniture={}
	for area in BoxLayout.AREAS:
		var home=s.get("decor",{}).get(area,{}) if s.get("decor") is Dictionary else {}
		if not home is Dictionary: continue
		for key in home:
			if not key is String or key.get_slice_count(",")!=2 or not home[key] is String: continue
			var parts=BoxLayout.parse(Config.decor_item(home[key]))
			if parts.is_empty(): continue
			var size=Config.decor_size(home[key])
			furniture["%s:%s" % [area,key]]={"kind":parts[0],"tier":parts[1],"area":area,"pos":[(int(key.get_slice(",",0))+size.x/2.0)*16.0,(int(key.get_slice(",",1))+size.y/2.0)*16.0]}
	if furniture.is_empty() and not s.has("insect_boxes"): return
	var boxes=BoxLayout.reconcile(s.get("insect_boxes",{}),furniture)
	if boxes.is_empty(): s.erase("insect_boxes")
	else: s["insect_boxes"]=boxes
const CAGE_BLOCKED := ["spirit_call","capture","investigate_catch","stone_flip","bush_search","leaves_search","shallow_search","log_roll","hollow_peek","lamp_catch","tree_shake","puddle_scoop","honey_collect","trap_collect","breed_collect","amber_revive","gu_open","npc_gift","insect_trade","altar_offer"]
## 本殿外阵供品台的南缘。和地图里的六格桌面相邻，门口仍然用于出殿。
func near_fusion_altar() -> bool:
	return _area=="temple_honden" and Rect2(8*16,10*16,6*16,2*16).has_point(player_position)

func _fusion_bug(s: Dictionary, uid: String) -> Dictionary:
	return s.insects.bugs.get(uid,s.get("insect_storage",{}).get(uid,{}).get("bug",{}))

func _fusion_busy(s: Dictionary, uid: String) -> bool:
	var run: Dictionary = s.get("trainer_run",{})
	if uid in [run.get("fighter","")]+run.get("fallen",[]): return true
	for pair in s.insects.pairs.values():
		if uid in [pair.a,pair.b]: return true
	return false

func _fusion_pair(s: Dictionary, a: Variant, b: Variant, seed_value: Variant) -> Dictionary:
	if not a is String or not b is String or a==b: return _fail("invalid_pair")
	if not Ledger._integer(seed_value,0,2147483647): return _fail("invalid_command_args")
	var parents := []
	for uid in [a,b]:
		var bug := _fusion_bug(s,uid)
		if bug.is_empty(): return _fail("invalid_pair")
		if bug.has("parts"): return _fail("fused_cannot_fuse")
		if InsectLife.supernatural(str(bug.species)): return _fail("spirit_insect_locked")
		if not bug.adult or int(bug.level)!=Insects.MAX_LEVEL: return _fail("fusion_needs_max_level")
		if _fusion_busy(s,uid): return _fail("insect_busy")
		parents.append(InsectLife.fusion_parent(bug))
	var engine := InsectLife.fusion_engine()
	var receipt := engine.draw(parents,int(seed_value))
	if receipt.has("error"): return _fail("fusion_no_plan")
	if engine.release_id != engine.table_hash: receipt.plan.art_version = engine.release_id
	return {"ok":true,"plan":receipt.plan,"score":receipt.score}.merged(InsectLife.fusion_choices(receipt.plan))

func fusion_roster() -> Array:
	var s := _state_ro()
	var rows := []
	var ids: Array = s.insects.bugs.keys() + s.get("insect_storage",{}).keys()
	for uid in ids:
		var bug := _fusion_bug(s,uid)
		var detail: bool = bug.has("fusion_plan")
		if not detail and (bug.has("parts") or not bug.adult or int(bug.level)!=Insects.MAX_LEVEL or InsectLife.supernatural(bug.species)): continue
		if _fusion_busy(s,uid): continue
		rows.append({"id":uid,"species":bug.species,"name":InsectLife.metadata(bug.species).name,"nickname":InsectNames.of(s.get("insect_names",{}),uid),"level":bug.level,"fused":detail})
	return rows

func fusion_information(uid: String) -> Dictionary:
	var s := _state_ro()
	var bug := _fusion_bug(s,uid)
	if not bug.has("fusion_plan"): return {}
	var origin: Dictionary = s.insect_ecology.origins.get(uid,s.get("insect_storage",{}).get(uid,{}).get("origin",{}))
	var names := []
	var parents := []
	for row in origin.return_parents:
		var parent := {"nickname":row.get("name",""), "name":InsectLife.metadata(row.bug.species).name}
		parents.append(parent)
		names.append(InsectNames.shown(parent.nickname,parent.name))
	var cap := _bug_passive(bug)
	return {"id":uid,"species":bug.species,"parts":bug.parts.duplicate(),"length":bug.length,"affection":bug.affection,"skill_names":bug.skills.duplicate(),"passive_kind":cap.passive,"passive_name":cap.passive_name,"passive_p":cap.get("passive_p",-1.0),"passive_t":cap.get("passive_t",-1.0),"name":InsectLife.metadata(bug.species).name,"nickname":InsectNames.of(s.get("insect_names",{}),uid),"level":bug.level,"fusion_plan":bug.fusion_plan.duplicate(true),"flight_tier":InsectLife.flight_tier(bug),"harmony":bug.harmony.duplicate(true),"parent_names":names,"parents":parents}

func fusion_preview(a: String,b: String) -> Dictionary:
	if not near_fusion_altar(): return _fail("temple_out_of_reach")
	if not _unlocked(_domains_for_tick(),"fusion"): return _fail("feature_locked")
	return _fusion_pair(_state_ro(),a,b,randi() & 0x7fffffff)

func _fusion_take_from_cage(s: Dictionary,d: Dictionary,uid: String,day: int) -> Dictionary:
	if d.insects.state.bugs.has(uid): return {"ok":true}
	var cage: Dictionary = s.get("insect_storage",{}).duplicate()
	var thaw := _thaw_insect(s,d,cage,uid,day)
	if thaw.ok:
		if cage.is_empty(): s.erase("insect_storage")
		else: s.insect_storage = cage
		_cage_over_check(s)
	return thaw

func _unfuse(s: Dictionary,d: Dictionary,uid: String,day: int,result: Dictionary) -> Dictionary:
	if _fusion_busy(s,uid): return _fail("insect_busy")
	var thaw := _fusion_take_from_cage(s,d,uid,day)
	if not thaw.ok: return thaw
	var origin: Dictionary = s.insect_ecology.origins[uid]
	if not origin.has("return_parents"): return _fail("fusion_no_parents")
	var removed: Dictionary = d.insects.remove_bug(uid)
	if not removed.ok: return removed
	s.insect_ecology.origins.erase(uid)
	_box_prune(s,d.insects.state.bugs)
	for row in origin.return_parents:
		var parent: Dictionary = row.bug.duplicate(true)
		parent.reared = int(parent.reared)+day-int(origin.day)
		var put: Dictionary = d.insects.put_back(parent)
		if not put.ok: return put
		s.insect_ecology.origins[parent.id] = row.origin
		if row.has("name"):
			if not s.has("insect_names"): s.insect_names = {}
			s.insect_names[parent.id] = row.name
		if row.bag: d.insects.bag_put(parent.id)
		if s.get("insect_boxes",{}).has(row.box) and _box_room(s,row.box)>0: s.insect_boxes[row.box].ids.append(parent.id)
	result.unfused = origin.parents.duplicate()
	return {"ok":true}

static func _valid_fusion_record(value: Variant, today: int) -> bool:
	if value is Dictionary:
		return value.size()==2 and Ledger._integer(value.get("day"),1,today) and Ledger._integer(value.get("best"),-1,100)
	return Ledger._integer(value,1,today)

static func _fusion_key(parts: Array) -> String:
	var sorted := parts.duplicate()
	sorted.sort()
	return "|".join(sorted)

## 老档按有序组合保存首日，双向记录合并，未评分用 -1 区分真实零分。
static func _fusion_book(s: Dictionary) -> Dictionary:
	var out := {}
	for key in s.get("fusion_book",{}):
		var value = s.fusion_book[key]
		var combo := _fusion_key(Array(str(key).split("|")))
		var day := int(value.day) if value is Dictionary else int(value)
		var best := int(value.best) if value is Dictionary else -1
		var prev: Dictionary = out.get(combo,{"day":day,"best":best})
		out[combo] = {"day":mini(day,int(prev.day)),"best":maxi(best,int(prev.best))}
	return out

func _cage_mode(s: Dictionary) -> bool:
	return _is_clear_farm() and s.has("insect_cage")
func _cage_cap(s: Dictionary) -> int:
	return InsectBoxes.cage_capacity(str(s.get("insect_cage",{}).get("kind","small")))
## 这条命令新来的虫放哪（2026-11-13 主管定，见上面调用处的说明）；测试直接调。
func _route_newcomers(s: Dictionary, d: Dictionary, bugs_before: Array, day: int, result: Dictionary) -> void:
	var cage: Dictionary=s.get("insect_storage",{}).duplicate(true); var caged=[]
	var porch: Dictionary=s.get("insect_porch",{}).duplicate(true); var homed=[]; var porched=[]; var freed=[]
	for id in d.insects.snapshot().bugs.keys():
		if id in bugs_before or _box_of(s,str(id))!="": continue
		var uid=str(id); var kind=str(s.insect_ecology.origins.get(uid,{}).get("kind",""))
		var bug: Dictionary=d.insects.snapshot().bugs[uid]
		var name=str(InsectLife.metadata(str(bug.species)).get("name",""))
		if cage.size()<_cage_cap(s) or kind=="capture":
			if _store_insect(s,d,cage,uid,int(day)).ok: caged.append(uid)
		elif kind=="found" and not result.has("unfused"):
			if d.insects.remove_bug(uid).ok:
				s.insect_ecology.origins.erase(uid); freed.append(name)
		else:
			var home_box=_box_for(s,"home",str(bug.species),bool(bug.get("adult",true)))
			if home_box=="": home_box=_box_for(s,"home_2f",str(bug.species),bool(bug.get("adult",true)))
			if home_box!="": s.insect_boxes[home_box].ids.append(uid); homed.append({"insect_id":uid,"name":name,"box_id":home_box,"box":InsectBoxes.box_name(str(s.insect_boxes[home_box].kind),str(s.insect_boxes[home_box].tier))})
			elif _store_insect(s,d,porch,uid,int(day)).ok: porched.append({"insect_id":uid,"name":name})
	if not homed.is_empty(): result["insect_homed"]=homed
	if not porched.is_empty():
		s["insect_porch"]=porch; result["insect_porched"]=porched
	if not freed.is_empty(): result["insect_freed"]=freed
	if not caged.is_empty():
		s["insect_storage"]=cage; result["insect_caged"]=caged
		_cage_over_check(s)
		if s.insect_cage.get("over",false): result["cage_full"]={"count":cage.size(),"capacity":_cage_cap(s)}
## 博物馆（2026-11-13）：馆建好了没有（地图会话把一楼室内图登记进 TileMaps 才算）。
func _museum_built() -> bool:
	return TileMaps.has(Museum.AREAS[0])
## 站在服务台前，或者这个厅的任一展柜前（hall 为空只看服务台）。测试的会话子类可以改写。
func _museum_reach(hall_id: String) -> bool:
	if not _museum_built() or not _area in Museum.AREAS: return false
	var points: Dictionary=TileMaps.facts(_area).get("points",{})
	var names=[Museum.DESK,Museum.DESK_FRONT]
	var h=Museum.hall(hall_id)
	if not h.is_empty():
		for i in range(1,int(h[4])+1): names.append(Museum.case_point(hall_id,i))
	for n in names:
		if points.has(n) and player_position.distance_to(points[n])<=Museum.REACH: return true
	return false
## 记下一件捐赠：好感、捐满总数和集齐一个厅的奖励（加进这条命令的 reward）。不收的、捐过的不记。
func _museum_record(s: Dictionary, d: Dictionary, key: String, day: int, result: Dictionary, reward: Dictionary) -> void:
	var fish_ids: Array=FarmFishing.MAP_IDS; var bug_ids: Array=InsectLife.species().keys()
	var hall_id=Museum.hall_of(key,fish_ids,bug_ids)
	var donated: Dictionary=s.get("museum",{}).duplicate()
	if hall_id=="" or donated.has(key): return
	donated[key]=day; s["museum"]=donated
	d.social.gain(Museum.KEEPER,Museum.THANKS)
	var name=str(InsectLife.metadata(key).get("name","")) if hall_id=="insect" else str(Catalog.name_of(key))
	var row={"key":key,"name":name,"hall":hall_id,"count":donated.size(),"total":Museum.total(fish_ids,bug_ids)}
	# 化石古物厅：佐伯史郎原来给宝物殿古物写的说明牌（MainStory.RELIC_NOTES）挪到这里用。
	if str(MainStory.RELIC_NOTES.get(name,""))!="": row["note"]=str(MainStory.RELIC_NOTES[name])
	var money=0; var gifts={}
	var step=Museum.total_reward(donated.size())
	if not step.is_empty():
		money+=int(step[1])
		for n in step[2]: gifts[n]=int(gifts.get(n,0))+int(step[2][n])
	if Museum.entries(hall_id,fish_ids,bug_ids).all(func(k): return donated.has(str(k))):
		row["hall_complete"]=true
		for n in Museum.HALL_REWARDS.get(hall_id,{}): gifts[n]=int(gifts.get(n,0))+int(Museum.HALL_REWARDS[hall_id][n])
	if money>0 or not gifts.is_empty():
		row["reward"]={"money":money,"items":gifts.duplicate()}
		if money>0: reward["money"]=int(reward.get("money",0))+money
		var items: Array=reward.get("items",[])
		for n in gifts:
			var rid=str(n)  # 博物馆奖励在表里写物品编号（2026-11-15）
			if rid!="": items.append({"id":rid,"quantity":int(gifts[n]),"quality":0})
		if not items.is_empty():
			reward["items"]=items
			result["items"]=items.duplicate(true)
	result["museum"]=row
	if not step.is_empty(): _mail_mark(s,"milestones","museum_%d" % donated.size(),day)
	if row.get("hall_complete",false): _mail_mark(s,"milestones","hall_"+hall_id,day)
## 读档核对：每个编号都是博物馆收的，日子在 1 到今天之间。
func _valid_museum(value: Variant, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty(): return false
	var index=Museum.index(FarmFishing.MAP_IDS,InsectLife.species().keys())
	for key in value:
		if not key is String or not index.has(key) or not Ledger._integer(value[key],1,today): return false
	return true
## 虫箱名单里已经不在的虫去掉（命令后和读旧档时都用）。
func _box_prune(s: Dictionary, alive: Dictionary) -> void:
	if not s.get("insect_boxes") is Dictionary: return
	var boxes: Dictionary=s.insect_boxes.duplicate(true); var changed=false
	for key in boxes:
		var box=boxes[key]
		if not box is Dictionary or not box.get("ids") is Array: continue
		var kept=box.ids.filter(func(u): return alive.has(str(u)))
		if kept.size()!=box.ids.size(): box.ids=kept; changed=true
	if changed: s["insect_boxes"]=boxes
func _cage_over_check(s: Dictionary) -> void:
	if not s.has("insect_cage"): return
	var cage: Dictionary=s.insect_cage.duplicate()
	if s.get("insect_storage",{}).size()>_cage_cap(s): cage["over"]=true
	else: cage.erase("over")
	s["insect_cage"]=cage
func _box_of(s: Dictionary, uid: String) -> String:
	var boxes: Dictionary=s.get("insect_boxes",{})
	for id in boxes:
		if uid in boxes[id].ids: return str(id)
	return ""
func _box_room(s: Dictionary, box_id: String) -> int:
	var box: Dictionary=s.get("insect_boxes",{}).get(box_id,{})
	return InsectBoxes.capacity(str(box.get("tier",""))) - box.get("ids",[]).size() if not box.is_empty() else 0
func _box_drop(s: Dictionary, uid: String) -> void:
	var from_box=_box_of(s,uid)
	if from_box!="": s.insect_boxes[from_box].ids.erase(uid)
func _box_fits(s: Dictionary, d: Dictionary, box_id: String, uid: String) -> bool:
	var bug: Dictionary=d.insects.snapshot().bugs.get(uid,{})
	var meta: Dictionary=InsectLife.metadata(str(bug.get("species","")))
	return InsectBoxes.fits(str(s.insect_boxes[box_id].kind),str(meta.get("name","")),bool(meta.get("ancient",false)),bool(bug.get("adult",true)))
## 这一组里给这种虫挑箱子：先挑住对的有空位的，再挑别的有空位的；都满了给空。
func _box_for(s: Dictionary, group: String, species: String, adult: bool) -> String:
	var meta: Dictionary=InsectLife.metadata(species)
	var fallback=""
	for id in s.get("insect_boxes",{}):
		var box: Dictionary=s.insect_boxes[id]
		if str(box.area)!=group or _box_room(s,str(id))<1: continue
		if InsectBoxes.fits(str(box.kind),str(meta.get("name","")),bool(meta.get("ancient",false)),adult): return str(id)
		if fallback=="": fallback=str(id)
	return fallback
## 站在这一组某个箱子跟前没有（不能远程开箱、远程喂）。
func _near_box_group(s: Dictionary, group: String) -> bool:
	if _area!=group: return false
	for id in s.get("insect_boxes",{}):
		var box: Dictionary=s.insect_boxes[id]
		if str(box.area)==group and player_position.distance_to(Vector2(float(box.pos[0]),float(box.pos[1])))<=InsectBoxes.REACH: return true
	return false
## 摆下、收起一个箱子（家园会话的家具摆放、农场的设备摆放调这两个）。箱里有虫收不了。
func _box_register(s: Dictionary, box_id: String, kind: String, tier: String, area: String, pos: Array) -> Dictionary:
	var boxes: Dictionary=s.get("insect_boxes",{}).duplicate(true)
	if boxes.has(box_id): return _fail("insect_box_here")
	var box={"kind":kind,"tier":tier,"area":area,"pos":[float(pos[0]),float(pos[1])],"ids":[]}
	if not InsectBoxes.valid_box(box): return _fail("invalid_insect_box")
	boxes[box_id]=box; s["insect_boxes"]=boxes
	return {"ok":true}
func _box_unregister(s: Dictionary, box_id: String) -> Dictionary:
	var boxes: Dictionary=s.get("insect_boxes",{}).duplicate(true)
	if not boxes.has(box_id): return _fail("unknown_insect_box")
	if not boxes[box_id].ids.is_empty(): return _fail("insect_box_not_empty")
	boxes.erase(box_id)
	if boxes.is_empty(): s.erase("insect_boxes")
	else: s["insect_boxes"]=boxes
	return {"ok":true}
## 笼里的一只取出来放回活动的虫里（到手天数按日历补上，同养蛊瓮开瓮）。
func _thaw_insect(s: Dictionary, d: Dictionary, storage: Dictionary, uid: String, day: int) -> Dictionary:
	if not storage.has(uid): return _fail("unknown_insect")
	var taken: Dictionary=storage[uid].bug.duplicate(true); taken.reared=int(taken.reared)+day-int(storage[uid].day)
	var r=d.insects.put_back(taken)
	if r.ok: s.insect_ecology.origins[uid]=storage[uid].origin; storage.erase(uid)
	return r
## 把虫箱里的一只连同来历放进仓库（被饲养箱占着的放不了）。
func _store_insect(s: Dictionary, d: Dictionary, storage: Dictionary, uid: String, day: int) -> Dictionary:
	var bugs: Dictionary=d.insects.snapshot().bugs
	if not bugs.has(uid) or not s.insect_ecology.origins.has(uid) or storage.has(uid): return _fail("unknown_insect")
	var bug: Dictionary=bugs[uid].duplicate(true); var origin: Dictionary=s.insect_ecology.origins[uid].duplicate(true)
	var r=d.insects.remove_bug(uid)
	if not r.ok: return r
	s.insect_ecology.origins.erase(uid)
	storage[uid]={"bug":bug,"origin":origin,"day":day}
	return {"ok":true}
## 读档核对仓库：每只按“取出来”的样子（到手天数补到今天）和虫箱里的合在一起，走整套来历核对（InsectLife.valid_state），
## 和虫箱里的虫一样严；平时每条命令不核对仓库（它们动不了），省下的就是这部分时间。
const INSECT_STORAGE_MAX=5000
func _valid_insect_storage(value: Variant, s: Dictionary, d: Dictionary, today: int, identity: String) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty() or value.size()>INSECT_STORAGE_MAX: return false
	var box: Dictionary=d.insects.snapshot().bugs
	var all_bugs: Dictionary=box.duplicate(true); var ecology: Dictionary=s.insect_ecology.duplicate(true)
	for id in value:
		var entry=value[id]
		if not id is String or not entry is Dictionary or entry.size()!=3 or not entry.get("bug") is Dictionary or not entry.get("origin") is Dictionary or not Ledger._integer(entry.get("day"),1,today): return false
		if str(entry.bug.get("id",""))!=id or box.has(id) or ecology.origins.has(id) or not d.insects.valid_bug(entry.bug): return false
		if not Ledger._integer(entry.bug.get("last_feed"),-1,int(entry.day)) or not Ledger._integer(entry.bug.get("reared"),0,int(entry.day)): return false
		var thawed: Dictionary=entry.bug.duplicate(true); thawed.reared=int(thawed.reared)+today-int(entry.day); thawed.last_feed=int(thawed.last_feed)
		all_bugs[id]=thawed; ecology.origins[id]=entry.origin
	return InsectLife.valid_state(ecology,{"bugs":all_bugs},d.capture.snapshot(),identity,today)
## 读档核对虫箱和捕虫笼：只有发过捉虫套件的存档有；笼子种类合法、超出标记和笼里只数对得上；每只活动的虫正好住在一个箱子里。
func _valid_insect_boxes(s: Dictionary, d: Dictionary) -> bool:
	if not _is_clear_farm() or not s.has("insect_kit") or not s.has("insect_cage"): return false
	var cage = s.insect_cage
	if not cage is Dictionary or not InsectBoxes.CAGES.has(str(cage.get("kind",""))) or cage.keys().any(func(k): return not k in ["kind","over"]): return false
	var stored: int=s.get("insect_storage",{}).size()
	# 2026-11-13 修（三年试玩第 126 天读档失败）：笼子超出时只挡捉虫这几样，送的、赢的、孵出的照样进笼，可能超出不止一只；只核对超出标记。
	if bool(cage.get("over",false))!=(stored>_cage_cap(s)): return false
	var bugs: Dictionary=d.insects.snapshot().bugs
	var seen={}
	for id in s.get("insect_boxes",{}):
		var box=s.insect_boxes[id]
		if not id is String or not InsectBoxes.valid_box(box): return false
		for uid in box.ids:
			if seen.has(uid) or not bugs.has(uid): return false
			seen[uid]=true
	return seen.size()==bugs.size()
func _valid_insect_training(value: Variant, _bugs: Dictionary, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty(): return false
	for id in value:
		var row=value[id]
		if not id is String or id.is_empty() or not row is Dictionary or row.size()!=2 or not Ledger._integer(row.get("day"),1,today) or not row.get("styles") is Dictionary or row.styles.is_empty(): return false
		for style in row.styles:
			if not Config.PLAYSTYLE_NAMES.has(style) or not Ledger._integer(row.styles[style],1,100): return false
	return true
## 家里摆着的锻炼器材能练哪些打法（一楼、二楼都算）。
func _home_gear(s: Dictionary) -> Array:
	var out=[]
	for area in s.get("decor",{}):
		if not s.decor[area] is Dictionary: continue
		for key in s.decor[area]:
			var style=str(Config.DECOR.get(Config.decor_item(s.decor[area][key]),{}).get("train",""))
			if style!="" and not style in out: out.append(style)
	return out
func _valid_duels(value: Variant, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty(): return false
	for id in value:
		if not Config.VILLAGER_DUELS.has(id) or not Ledger._integer(value[id],0,int((today-1)/7)): return false
	return true
## 养蛊瓮里一只虫上场的样子（与斗虫开打时相同：属性、技能、被动、打法、体型）。
func _gu_actor(bug: Dictionary, id: String) -> Dictionary:
	# 数值取整到固定位数：开瓮结果经存档后小数不变，回放才和开瓮时一模一样。
	var stats=Insects.stats_of(bug)
	for attr in stats: stats[attr]=snappedf(float(stats[attr]),0.01)
	var actor={"id":id,"element":bug.element,"stats":stats,"affection":int(bug.affection),"passive":BattlePassive.resolve(InsectLife.passive_species(bug)).passive,"skills":InsectLife.battle_skills(InsectLife.known_skills(bug))}
	_fighter_traits(actor,id,str(bug.species))
	_apply_insect_inheritance(actor,bug)
	for key in actor.temper: actor.temper[key]=snappedf(float(actor.temper[key]),0.001)
	if bug.get("shiny",false): actor["shiny"]=true
	return actor
func _valid_gu_jars(value: Variant, s: Dictionary, d: Dictionary, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary: return false
	for plot in value:
		var jar=value[plot]
		if not s.get("machines",{}).has(plot) or str(s.machines[plot].get("device",""))!="gu_jar": return false
		if not jar is Dictionary or jar.size()!=3 or not Ledger._integer(jar.get("day"),1,today) or not jar.get("bugs") is Dictionary or not jar.get("origins") is Dictionary: return false
		if jar.bugs.size()<int(Config.GU_JAR.min) or jar.bugs.size()>int(Config.GU_JAR.max) or jar.origins.size()!=jar.bugs.size(): return false
		for id in jar.bugs:
			if not jar.origins.has(id) or s.insects.bugs.has(id) or not jar.bugs[id] is Dictionary or str(jar.bugs[id].get("id",""))!=id or not d.insects.valid_bug(jar.bugs[id]): return false
	return true
## 玩法是否已随惊蛰宫修复开放（Config.UNLOCKS）。
func _unlocked(d: Dictionary, feature: String) -> bool:
	if unlock_all or not _is_clear_farm(): return true
	var need=str(Config.UNLOCKS.get(feature,""))
	return need=="" or d.progression_view.get("regions",{}).has(need)
## 各玩法的开放情况，界面用：{玩法: {"open":是否开放,"need":要修好的那一处}}。
func unlock_status() -> Dictionary:
	if ledger==null: return {}
	var d=_domains_for_tick(); var out={}
	for feature in Config.UNLOCKS: out[feature]={"open":_unlocked(d,feature),"need":Config.temple_name(str(Config.UNLOCKS[feature])),"name":str(Config.UNLOCK_NAMES.get(feature,feature))}
	return out
## 摆一件家具行不行（2026-11-11 抽出来：命令 decor_place 和界面拿在手上的绿框红框共用）：返回错误码，行为 ""。
## 能摆的格看这一级的格局（home_layout.gd：墙、灶台、门口、楼梯口、后屋最下一排不能摆）；2026-11-10 分层：落地家具挡路、
## 不能堵死门口到床、灶台、楼梯的路，地毯能压在家具下面，挂墙的贴后墙，小件放在桌柜上；椅子、床、卡座能转方向（dir）。
## home 是这一层现在的家具，player 是人站的格，spouse 是配偶房摆设（view().spouse_room 的格式，只在一楼）。
## 家具开关的键对着哪件家具（2026-11-16）：家里要人在那一层，农场要人在农场；没有、不是这层的为 ""。
func _switch_item(s: Dictionary, key: String) -> String:
	if key.begins_with("m:"):
		var spot=ClearMap.machine_spot(key.substr(2))
		if spot.is_empty() or spot.area!=_area: return ""
		return str(s.get("machines",{}).get(key.substr(2),{}).get("device",""))
	var at=key.get_slice(":",0)
	if at!=_area or not at in ["home",HomeLayout.UPSTAIRS] or key.get_slice_count(":")!=2: return ""
	var home=s.get("decor",{}).get(at,{})
	return Config.decor_item(home[key.get_slice(":",1)]) if home.has(key.get_slice(":",1)) else ""
## 家具收走、换上别的时，这一格的开关记录一起清掉。
func _switch_forget(s: Dictionary, key: String) -> void:
	if not s.get("furniture_on",{}).has(key): return
	var states: Dictionary=s.furniture_on.duplicate(true)
	states.erase(key)
	if states.is_empty(): s.erase("furniture_on")
	else: s["furniture_on"]=states
static func decor_place_error(house: int, area: String, home: Dictionary, item: String, x: int, y: int, dir: String, player: Vector2i, spouse: Array) -> String:
	if not Config.DECOR.has(item) or Config.DECOR[item].place!="indoor": return "unknown_decor"
	if not dir in Config.decor_dirs(item): return "decor_bad_dir"
	var value=item if dir=="down" else item+"@"+dir
	var kind=Config.decor_kind(value)
	var spot=Rect2i(Vector2i(x,y),Config.decor_size(value))
	var pieces=Config.decor_pieces(home)
	var why=HomeLayout.fits(house,area,spot,kind,pieces)
	if why!="": return why
	if home.has(HomeLayout.key_for(spot.position,kind)): return "decor_occupied"
	if area=="home" and spouse.any(func(p): return Rect2i(int(p.rect[0]),int(p.rect[1]),int(p.rect[2]),int(p.rect[3])).intersects(spot)): return "decor_occupied"
	if HomeLayout.layer_of(kind)=="floor":
		# 进门、上下楼落脚的那一格不能摆落地家具（2026-11-10，不然一进屋就站进家具里）。
		if HomeLayout.entry_cells(house,area).any(func(c): return spot.has_point(c)): return "decor_blocks_path"
		if spot.has_point(player): return "decor_on_player"
		pieces.append({"rect":spot,"kind":kind,"value":value})
		var beds=pieces.filter(func(p): return Config.is_bed(str(p.get("value","")))).map(func(p): return p.rect)
		if not HomeLayout.reachable(house,area,pieces,beds): return "decor_blocks_path"
	return ""
## 收这一格的家具收哪件（命令 decor_take 和界面“拿起面前的家具”共用）：叠着几层的先收上面的——桌上小件、落地家具、挂墙的、地毯；
## layer（floor、rug、wall、top）给了就只看那一层。没有为 ""。
static func decor_take_key(home: Dictionary, at: Vector2i, layer: String = "") -> String:
	var hit=""; var best=99
	for p in Config.decor_pieces(home):
		if layer!="" and HomeLayout.layer_of(str(p.kind))!=layer: continue
		var order=["top","surface","block","wall","rug"].find(str(p.kind))
		if p.rect.has_point(at) and order<best: hit=str(p.key); best=order
	return hit
## 室内装饰占的格子（键是左上角“x,y”）。
static func _decor_rect(key: String, item: String) -> Rect2i:
	return Rect2i(Vector2i(int(key.get_slice(",",0)),int(key.get_slice(",",1))),Config.decor_size(item))
func _valid_decor(value: Variant, house: int = 0) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty(): return false
	for key in value:
		if not key in ["wall","floor","home",HomeLayout.UPSTAIRS]: return false
	for slot in ["wall","floor"]:
		if value.has(slot) and (not value[slot] is String or Config.DECOR.get(value[slot],{}).get("place","")!=slot): return false
	for floor in ["home",HomeLayout.UPSTAIRS]:
		if not value.has(floor): continue
		if not value[floor] is Dictionary or value[floor].is_empty() or HomeLayout.size(house,floor).x==0: return false
		var pieces=[]
		for key in value[floor]:
			var item=value[floor][key]
			if not key is String or not key.get_slice_count(",") in [2,3] or not key.get_slice(",",0).is_valid_int() or not key.get_slice(",",1).is_valid_int(): return false
			if not item is String or Config.DECOR.get(Config.decor_item(item),{}).get("place","")!="indoor" or not Config.decor_dir(item) in Config.decor_dirs(Config.decor_item(item)): return false
			# 层后缀要对得上摆法（2026-11-10 以前的旧档没有后缀，读档时补上）
			if key.get_slice_count(",")==3 and ","+key.get_slice(",",2)!=HomeLayout.LAYER_SUFFIX.get(Config.decor_kind(item),""): return false
			pieces.append({"rect":_decor_rect(key,item),"kind":Config.decor_kind(item)})
		for i in pieces.size():
			var others=pieces.duplicate(); others.remove_at(i)
			# 2026-11-10 以前摆在地上的桌上小件照旧认（读档不报错，画在原地）；2026-11-11 起后屋最下一排不能摆，
			# 以前摆在那排的读档时挪开（_settle_relayout），背包满挪不了的照旧认。
			if not HomeLayout.fits(house,floor,pieces[i].rect,pieces[i].kind,others) in ["","decor_needs_table","decor_behind_wall"]: return false
	return true
## 家具占地：编号 → [宽, 深]（HomeLayout.fit 用）。
static func _decor_sizes() -> Dictionary:
	var out={}
	for id in Config.DECOR: out[id]=Config.DECOR[id].get("size",[1,1])
	return out
## 家具摆法：编号 → block、surface、rug、wall、top（HomeLayout.fit 用）。
static func _decor_kinds() -> Dictionary:
	var out={}
	for id in Config.DECOR: out[id]=Config.decor_kind(id)
	return out
## 一层楼的家具键补上层后缀（2026-11-10 起地毯、挂墙的、桌上小件的键带“,r”“,w”“,t”）；已经对的不动。
static func _decor_rekey(home: Dictionary) -> Dictionary:
	var out={}
	for key in home:
		var k=str(key)
		if not home[key] is String or k.get_slice_count(",")!=2: out[key]=home[key]; continue
		var to=HomeLayout.key_for(Vector2i(int(k.get_slice(",",0)),int(k.get_slice(",",1))),Config.decor_kind(home[key]))
		out[to if not out.has(to) and not home.has(to) else k]=home[key]
	return out
## 挂墙的没贴着后墙（旧档里按落地摆的挂钟等）：整屋按层重新排一遍（HomeLayout.fit，摆得下的不动，挂墙的就近挪到后墙），left 是挂不下的。
static func _decor_rehang(home: Dictionary, level: int, area: String) -> Dictionary:
	var pieces: Array=Config.decor_pieces(home)
	var off=pieces.any(func(p): return str(p.kind)=="wall" and HomeLayout.fits(level,area,p.rect,"wall",pieces.filter(func(q): return q.key!=p.key))!="")
	if not off: return {"home":home,"left":[]}
	return HomeLayout.fit(level,area,home,_decor_sizes(),{},_decor_kinds())
## 宠物小背包（开发定（用户 2026-11-09 授权））：2+floor(6×训练度/100)，最多8格。
static func _pet_pack_slots(pet: Dictionary) -> int:
	return mini(8,2+floori(6.0*Livestock.pet_drill(pet,"pack")/100.0))
func _can_fight(bug: Dictionary) -> bool:
	return bug.get("adult",true) or not _is_clear_farm()
## 虫包里的虫才能去挑战（没有虫包时不限制：还没抓到虫或旧档）。
func _in_bag(d: Dictionary, id: String) -> bool:
	var bag=d.insects.snapshot().get("bag",{})
	return bag.is_empty() or id in bag.ids
## 对战流程（用户 2026-11-09 确认）：我方一只虫上斗盆的样子（属性、被动、身法、体型、带着的伤、名字）。
const FUSION_FALLBACK = {"坚忍":"grit","耐力":"vigor","群居":"colony","伏击":"ambush"}
func fusion_passive_kind(preview: Dictionary, side: String) -> String:
	if side=="default": return FUSION_FALLBACK[preview.passives[side]]
	return BattlePassive.resolve(preview.plan.parents[0 if side=="a" else 1].id).passive

func _bug_passive(bug: Dictionary) -> Dictionary:
	if not bug.has("fusion_passive"):
		var cap := BattlePassive.resolve(InsectLife.passive_species(bug))
		if cap.passive == "flight":
			cap = cap.duplicate()
			cap.flight_tier = InsectLife.flight_tier(bug)
			cap.passive_p = Tactics.passive_arg(cap,"p")
			cap.passive_t = Tactics.passive_arg(cap,"t")
		return cap
	var name: String = bug.fusion_passive
	return {"passive":FUSION_FALLBACK[name],"passive_name":name,"passive_source_name":name,"passive_effect_implemented":true}

func _apply_insect_inheritance(actor: Dictionary, bug: Dictionary) -> void:
	actor.flight_tier = InsectLife.flight_tier(bug)
	if not bug.has("fusion_plan"):
		BattlePassive.apply(actor,InsectLife.passive_species(bug))
		return
	if bug.has("fusion_passive"):
		actor.passive=FUSION_FALLBACK[bug.fusion_passive]
		actor.passive_name=bug.fusion_passive
	else:
		BattlePassive.apply(actor,InsectLife.passive_species(bug))
	if bug.has("secondary_element"): actor.secondary_element = bug.secondary_element
	actor.size = InsectLife.FusionEngine.SCALES[int(bug.fusion_plan.grade)-1]
	var wings := false
	for slot in ["W1","W2"]:
		if bug.fusion_plan.parts.get(slot,{}).get("source") != null: wings = true
	actor.body = actor.body.duplicate()
	actor.body.wings = wings
	actor.erase("trait")

func _player_fighter(d: Dictionary, uid: String) -> Dictionary:
	var r=d.insects.stats(uid)
	if not r.ok: return {}
	var bug=d.insects.snapshot().bugs[uid]
	if not _can_fight(bug): return {}
	var actor={"id":uid,"element":bug.element,"stats":r.values,"affection":int(bug.affection),"passive":"none","skills":InsectLife.battle_skills(InsectLife.known_skills(bug))}
	_fighter_traits(actor,uid,str(bug.species))
	_apply_insect_inheritance(actor,bug)
	if bug.get("shiny",false): actor["shiny"]=true
	if bug.has("injuries"):
		var body=actor.body; var hurt={"legs":[],"wings":[],"jaws":[]}
		for key in bug.injuries.get("legs",[]): if int(str(key)[1])<int(body.legs): hurt.legs.append(key)
		if body.wings: hurt.wings=bug.injuries.get("wings",[]).duplicate()
		if body.jaws: hurt.jaws=bug.injuries.get("jaws",[]).duplicate()
		if not (hurt.legs.is_empty() and hurt.wings.is_empty() and hurt.jaws.is_empty()): actor["injuries"]=hurt
	actor["species"]=str(bug.species); actor["label"]=_fighter_label(uid,str(bug.species))
	return actor
## 玩家手里还在的虫的编号：虫箱和虫包（活动的虫）、捕虫笼（insect_storage）、家门口临时笼（insect_porch）、封在养蛊瓮里的、
## 赌虫输掉被守关人扣着的（dojo.held，7 天内能原样赢回来）。
## 取名、清名字按它认虫：瓮里的虫还会活着回来一只、扣着的能赢回来，名字先留着；放走、送人、融合掉、供奉掉、押给村民输掉的不在里面。
func _insect_alive(s: Dictionary, d: Dictionary) -> Dictionary:
	var out={}
	for id in d.insects.snapshot().bugs: out[str(id)]=true
	for place in ["insect_storage","insect_porch"]:
		if s.get(place) is Dictionary:
			for id in s[place]: out[str(id)]=true
	if s.get("gu_jars") is Dictionary:
		for jar in s.gu_jars.values():
			if jar is Dictionary and jar.get("bugs") is Dictionary:
				for id in jar.bugs: out[str(id)]=true
	if s.get("dojo") is Dictionary and s.dojo.get("held") is Dictionary:
		for kept in s.dojo.held.values():
			if kept is Dictionary and kept.get("bug") is Dictionary: out[str(kept.bug.get("id",""))]=true
	return out
## 战后说明里我方这只虫怎么称呼：取了名字用名字，没取是“我方”加虫种名。
func _fighter_label(uid: String, species: String) -> String:
	var given=InsectNames.of(_state_ro().get("insect_names",{}),uid)
	return given if given!="" else Loc.t("insect.mine",{"name":Loc.insect(str(InsectLife.metadata(species).get("name","")))})
func _rival_fighter(made: Dictionary, index: int) -> Dictionary:
	var actor=made.actor.duplicate(true); actor.id="rival_%d" % index
	actor["species"]=str(made.species); actor["label"]=Loc.t("insect.rival",{"name":Loc.insect(str(InsectLife.metadata(str(made.species)).get("name","")))})
	return actor
## 我方这只虫练过的打法（熟练度 0～1）；没练过返回空。
func _trained_tactic(s: Dictionary, uid: String, style: String) -> Dictionary:
	var skill=int(s.get("insect_training",{}).get(uid,{}).get("styles",{}).get(style,0))
	return {"id":style,"skill":float(skill)/100.0} if Config.PLAYSTYLE_NAMES.has(style) and skill>0 else {}
## 斗虫馆营业（暂定）：周二到周日 13:00～21:00，周一和节日当天休息；要在斗虫用品店（后屋就是斗虫馆）。
## 斗虫塔（用户 2026-11-13 确认）：斗虫馆搬出斗虫用品店后屋，改成商店街一座十层的塔；原来的第 n 段就是第 n 层，存档里的段数就是层数。
## 区域 bug_tower_1f～bug_tower_10f（地图会话建室内图，2026-11-13 e9b56462e；也认 tower_ 写法）；塔还没建好（没有这张图）时照旧在用品店里开，免得玩法断掉。
static func tower_floor(area: String) -> int:
	var m := RegEx.create_from_string("^(?:bug_)?tower_(\\d+)f$").search(area)
	return clampi(int(m.get_string(1)), 1, 10) if m != null else 0
func tower_ready() -> bool:
	return _is_clear_farm() and (TileMaps.has("tower_1f") or TileMaps.has("bug_tower_1f"))
## 走楼梯上第 n 层：前一层没打过、要等惊蛰宫修到那一处的上不去（楼层锁，走 _room_locked）。
func _tower_floor_locked(n: int) -> String:
	if n <= 1 or ledger == null: return ""
	var s=_snapshot()
	if n > int(s.get("dojo",{}).get("rank",0)) + 1: return "tower_floor_locked"
	if Dojo.GATES.has(n) and not _unlocked_region(_domains_for_tick(),str(Dojo.GATES[n])): return "tower_floor_gated"
	return ""
## 第 n 层现在走不走得上去（界面画上楼口的拦绳用）。
func tower_floor_open(n: int) -> bool:
	return _tower_floor_locked(n) == ""
func _dojo_access(d: Dictionary, clock, hours: bool = true) -> Dictionary:
	if tower_ready():
		if tower_floor(_area) <= 0: return _fail("dojo_location_required")
	elif not _site_near("ahu_insect_shop"): return _fail("dojo_location_required")
	if not hours: return {"ok":true}
	var minute=int(floor(_village_precise_minute(clock)))
	if int(clock.calendar().weekday)==Dojo.CLOSED_WEEKDAY or minute<Dojo.OPEN_MINUTE or minute>=Dojo.CLOSE_MINUTE or not _festival_today(clock).is_empty(): return _fail("dojo_closed")
	return {"ok":true}
## 斗虫馆要有能上场的虫才让报名（开局与玩法解锁，主线会话 2026-11-12 协调）：虫包里没有能上场的虫时，段位赛、练习赛、
## 挑战、赌虫、擂台都不让报名（观赛照常）；还没有虫包（老存档）时按身上能上场的虫算。虫包和第一只虫由捉虫解锁时给。
func _dojo_has_fighter(d: Dictionary) -> bool:
	var bugs=d.insects.snapshot().bugs
	for id in bugs:
		if _can_fight(bugs[id]) and _in_bag(d,str(id)): return true
	return false
## 这周擂台赛的村民（切磋档位 3 档以上的，按存档和周数洗牌取前几位）。
func _arena_field(week: int) -> Array:
	var pool=Config.VILLAGER_DUELS.keys().filter(func(id): return int(Config.VILLAGER_DUELS[id].tier)>=Dojo.ARENA_MIN_TIER)
	pool.sort()
	var rng=RandomNumberGenerator.new(); rng.seed=int(_wind_roll(_save_id,week*7+1,"arena_field")*2147483647.0)
	for i in range(pool.size()-1,0,-1):
		var j=rng.randi_range(0,i); var tmp=pool[i]; pool[i]=pool[j]; pool[j]=tmp
	return pool
## 斗虫大会的参赛村民（照原件名单，名字对到村民编号）。
func _cup_field() -> Array:
	var out=[]
	for name in Dojo.CUP_ENTRANTS:
		for id in Village.ids():
			if Village.name_of(id)==name and Config.VILLAGER_DUELS.has(id): out.append(id); break
	return out
## 斗虫台里的虫：原件考验者队伍里合条件的虫种优先，不够再从合条件的虫里补（等级照原件，超过 10 级按 10 级）。
## 2026-11-13 用户定：台里的虫按层开放种类——1～10 层普通虫；11～30 层加融合；31～50 层加远古；51～100 层加超自然；第 100 层整队超自然。
## 原件队伍里不在这一层能出的种类（比如前 50 层的超自然虫）换掉，从这一层能出的虫里补；11 层起第一只配一只另一半（融合）。
func _trial_team(trial: String, rule: Dictionary) -> Array:
	var team: Array=Config.TRAINERS[trial].team; var count=int(rule.get("count",3)); var out=[]
	var floor_no=int(Config.TRAINERS[trial].get("trial",0)); var allow: Dictionary=RivalTiers.trial_tiers(floor_no)
	var tiers: Array=["ancient"] if "ancient" in rule.get("kinds",[]) else allow.tiers
	var top=1
	for e in team: top=maxi(top,mini(int(e[1]),Insects.MAX_LEVEL))
	for e in team:
		var id=InsectLife.Catalog.species_id(str(e[0]))
		if id==null or out.size()>=count: continue
		var m=InsectLife.metadata(str(id))
		if not RivalTiers.tier_of(m) in tiers or m.get("legendary",false): continue
		var fake={"species":str(id),"element":str(m.get("element","")),"adult":true}
		if _duel_fits(fake,rule): out.append([str(id),mini(int(e[1]),Insects.MAX_LEVEL)])
	var prule=rule.duplicate(true); prule["tiers"]=tiers
	var pool=_duel_pool(prule)
	# 2026-11-13 数值会话：原件队伍凑不够条件的位置从全部合条件的虫里随机补，会补出 5 星的长戟大兜虫（第 10 层时野虫一档 0%）；
	# 补位的虫星级不超过 3 + 层数÷40（第 10～30 层 3 星、第 40～70 层 4 星、第 80 层起 5 星）；远古虫台不限（远古虫最低 4 星）。数值开发定，暂定。
	if not "ancient" in rule.get("kinds",[]):
		var star_cap=3+int(Config.TRAINERS[trial].get("trial",0))/40
		var capped=pool.filter(func(id): return int(InsectLife.metadata(str(id)).get("stars",1))<=star_cap)
		if not capped.is_empty(): pool=capped
	var i=0
	while out.size()<count and not pool.is_empty() and i<40:
		var pick=str(pool[mini(pool.size()-1,int(floor(_wind_roll(_save_id,0,"trial_fill|%s|%d" % [trial,i])*pool.size())))])
		if not out.any(func(e): return e[0]==pick): out.append([pick,top])
		i+=1
	if allow.fused and not out.is_empty() and out[0].size()<3:
		var partners=_duel_pool({"tiers":["normal"]}).filter(func(id): return id!=out[0][0])
		if not partners.is_empty(): out[0].append(str(partners[mini(partners.size()-1,int(floor(_wind_roll(_save_id,0,"trial_fuse|%s" % trial)*partners.size())))]))
	return out
## 斗虫台一场打完：赢了台子移开（记进 trainers_beaten，下一层能走），第一次赢给原件的奖励；输掉的虫当天不能再上；第 100 层三局两胜。
func _settle_trial(s: Dictionary, d: Dictionary, won: bool, day: int, out: Dictionary) -> Dictionary:
	var trial=str(match_info.trial); var dojo=s.get("dojo",{}).duplicate(true)
	var view={"floor":int(match_info.floor),"won":won}
	var lost_ids: Array=battle_match.snapshot().lost[0] if battle_match!=null else []
	if not lost_ids.is_empty():
		var fallen=dojo.get("trial_fallen",{}) if int(dojo.get("trial_fallen",{}).get("day",0))==day else {"day":day,"ids":[]}
		fallen=fallen.duplicate(true)
		for id in lost_ids:
			if not id in fallen.ids: fallen.ids.append(id)
		dojo["trial_fallen"]=fallen
	var cleared=won
	if match_info.get("series",false):
		var series=dojo.get("trial_series",{}).duplicate()
		series.game=int(series.game)+1
		if won: series.wins=int(series.wins)+1
		else: series.losses=int(series.losses)+1
		view.wins=int(series.wins); view.losses=int(series.losses)
		cleared=int(series.wins)>=2
		if int(series.wins)>=2 or int(series.losses)>=2: dojo.erase("trial_series")
		else: dojo["trial_series"]=series
	if cleared:
		var beaten=s.get("trainers_beaten",{}).duplicate(true)
		if not beaten.has(trial):
			var items=[]
			for item in Config.TRAINERS[trial].get("items",{}): items.append({"id":item,"quantity":int(Config.TRAINERS[trial].items[item])*(2 if item=="rare_egg" and _altar_done(s,"forest") else 1),"quality":0})
			out.reward={"money":int(Config.TRAINERS[trial].prize)}
			if not items.is_empty(): out.reward["items"]=items; out.fields.items=items.duplicate(true)
		# 主线（2026-11-12，暂定）：第 10、20、30、50 层的考验者第一次打赢时交出一件古代遗物（惊蛰宫修复要用，MainStory.RUIN_NEEDS）。
		if not beaten.has(trial):
			view["relic"]=MainStory.relic_of(int(match_info.floor))
			# 试炼斗虫台奖励含虫碎块（docs/gameplay/虫子喂养锻炼与远古虫.md、PROGRESS.md）。
			var piece=InsectLife.dig_piece(int(match_info.floor),[0.0,_wind_roll(_save_id,day,"trial_piece|%s|species" % trial),_wind_roll(_save_id,day,"trial_piece|%s|part" % trial)])
			if piece!="":
				var found_pieces: Dictionary=s.get("amber_pieces",{}).duplicate()
				found_pieces[piece]=int(found_pieces.get(piece,0))+1
				s["amber_pieces"]=found_pieces
				view["amber_piece"]=piece
		beaten[trial]=day; s["trainers_beaten"]=beaten; view.cleared=true
	s["dojo"]=dojo
	out.fields.trial=view
	return out
## 别人之间的那几场按实力掷骰（开发定（用户 2026-11-09 授权））：胜率 = 档位系数⁴ 之比。
func _bracket_roll(bracket, tier_of: Callable, day: int, tag: String) -> void:
	for i in bracket.pending():
		var pair: Array=bracket.snapshot().pairs[i]
		if Bracket.PLAYER in pair: continue
		var fa=float(Config.DUEL_TIER_FACTORS[clampi(int(tier_of.call(pair[0])),1,10)]); var fb=float(Config.DUEL_TIER_FACTORS[clampi(int(tier_of.call(pair[1])),1,10)])
		var p=pow(fa,4.0)/(pow(fa,4.0)+pow(fb,4.0))
		bracket.record(str(pair[0]) if _wind_roll(_save_id,day,"%s|%d|%d" % [tag,bracket.round_index(),i])<p else str(pair[1]))
## 玩家这场打完：记胜负，同一轮别人掷骰；玩家出局就把剩下的轮次都掷完。
func _bracket_after(bracket, won: bool, foe: String, tier_of: Callable, day: int, tag: String) -> void:
	bracket.record(Bracket.PLAYER if won else foe)
	_bracket_roll(bracket,tier_of,day,tag); bracket.advance()
	while not bracket.done() and not bracket.alive(Bracket.PLAYER):
		_bracket_roll(bracket,tier_of,day,tag); bracket.advance()
func _settle_arena(s: Dictionary, won: bool, day: int, out: Dictionary) -> Dictionary:
	var dojo=s.get("dojo",{}).duplicate(true); var arena=dojo.arena.duplicate(true)
	var bracket=Bracket.new(); bracket.restore(arena.bracket)
	_bracket_after(bracket,won,str(match_info.foe),func(id): return Config.VILLAGER_DUELS.get(id,{}).get("tier",3),day,"arena")
	arena.bracket=bracket.snapshot(); dojo["arena"]=arena
	var view={"round":bracket.round_index(),"won":won,"done":bracket.done()}
	if bracket.done():
		# 积分：冠军 10、亚军 6、并列第三 3、其余 1（暂定）；季末前三名有奖。
		var season_key="%d-%d" % [int((day-1)/112),int(((day-1)%112)/28)] # 第几年-第几季（一季 28 天）
		var season=dojo.get("season",{}).duplicate(true)
		if str(season.get("key",""))!=season_key: season={"key":season_key,"points":{}}
		for e in bracket.snapshot().entrants:
			season.points[e]=int(season.points.get(e,0))+int(Dojo.ARENA_POINTS.get(bracket.placing(e),1))
		view.placing=bracket.placing(Bracket.PLAYER); view.points=int(Dojo.ARENA_POINTS.get(view.placing,1))
		if (day-1)%28>=21 and not season.get("paid",false):
			var ranking=season.points.keys(); ranking.sort_custom(func(a,b): return int(season.points[a])>int(season.points[b]) or (int(season.points[a])==int(season.points[b]) and str(a)<str(b)))
			var place=ranking.find(Bracket.PLAYER)
			if place>=0 and place<Dojo.SEASON_PRIZES.size():
				out.reward={"money":int(Dojo.SEASON_PRIZES[place])}; view.season_place=place+1; view.season_money=int(Dojo.SEASON_PRIZES[place])
			season["paid"]=true
		dojo["season"]=season
	s["dojo"]=dojo
	out.fields.arena=view
	return out
func _settle_cup(s: Dictionary, won: bool, day: int, out: Dictionary) -> Dictionary:
	var dojo=s.get("dojo",{}).duplicate(true); var cup=dojo.cup.duplicate(true); var year=int(cup.year)
	var bracket=Bracket.new(); bracket.restore(cup.bracket)
	var field=_cup_field()
	_bracket_after(bracket,won,str(match_info.foe),func(id): return _cup_tier(field.find(id),year),day,"cup")
	cup.bracket=bracket.snapshot()
	var view={"round":bracket.round_index(),"won":won,"done":bracket.done()}
	var placing=bracket.placing(Bracket.PLAYER)
	if placing>0:
		# 名次记录（照原件：冠军、亚军、并列第三、参赛），奖杯和奖金暂定；连续夺冠有称号；夺冠照旧记进 trainers_beaten.bug_cup（成就、主持台词读它）。
		var history=cup.get("history",{}).duplicate(); history[str(year)]=placing; cup["history"]=history
		view.placing=placing
		var prize: Dictionary=Dojo.CUP_PRIZES.get(placing,{})
		if not prize.is_empty():
			var items=[]
			for item in prize.items: items.append({"id":str(item),"quantity":int(prize.items[item]),"quality":0})
			out.reward={"money":int(prize.money),"items":items}; view.money=int(prize.money)
			if not items.is_empty(): out.fields.items=items.duplicate(true)
		if placing==1:
			cup["streak"]=int(cup.get("streak",0))+1 if int(history.get(str(year-1),0))==1 else 1
			if int(cup.streak)>=2: view.title=Dojo.CUP_STREAK_TITLE
			var beaten=s.get("trainers_beaten",{}).duplicate(true); beaten["bug_cup"]=day; s["trainers_beaten"]=beaten
		elif cup.has("streak"): cup.erase("streak")
	dojo["cup"]=cup; s["dojo"]=dojo
	# 纪念页和名次奖牌（2026-11-10，原件第 7 节）：第一次上场记纪念页；第一次拿到冠军、亚军、并列第三各记一枚奖牌（只是纪念册里的收藏标记）。
	var noted={}
	_festival_album_add(s,CUP_FESTIVAL,day,true,FestivalYears.marks_for("bug_cup",{"placing":placing}),noted)
	if noted.has("album"): view.album=noted.album
	out.fields.cup=view
	return out
func _unlocked_region(d: Dictionary, region: String) -> bool:
	return unlock_all or d.progression_view.get("regions",{}).has(region)
## 虫包里最强三只的平均等级（守关人复赛、陪练跟着玩家变强）。
func _bag_top_level(d: Dictionary) -> int:
	var bugs=d.insects.snapshot().bugs; var levels=[]
	for id in bugs:
		if _can_fight(bugs[id]) and _in_bag(d,id): levels.append(int(bugs[id].level))
	levels.sort(); levels.reverse()
	var top=levels.slice(0,3)
	if top.is_empty(): return 1
	return int(round(float(top.reduce(func(a,b): return a+b,0))/float(top.size())))
## 一套阵容：从这种打法的虫里挑 count 只（按存档、事件固定），按难度档培养，带上这种打法（熟练度随档位）。
## star_cap > 0 时，星级比它高的虫属性总量压到 star_cap 星；star_floor > 0 时，星级比它低的抬到 star_floor 星（档位系数 × 星级总值之比），见 dojo_config.gd 的 STAR_TOTAL。
## extra（2026-11-13 种类跟着解锁进度走）：any_tier 不只用普通虫（久世小澄的远古池）；fuse_slot 这一位配一只另一半（融合）；
## ancient_slot / super_slot 这一位换成远古虫 / 超自然虫。没给 any_tier 时只用普通虫（原来混在打法池里的幻想虫不再出）。
func _archetype_team(kind: String, count: int, level: int, tier: int, event: String, pool: Array = [], star_cap: float = 0.0, star_floor: float = 0.0, extra: Dictionary = {}) -> Array:
	var names: Array = pool if not pool.is_empty() else Dojo.ARCHETYPES[kind].species
	var as_ids=func(list: Array, any_tier: bool) -> Array:
		var got=[]
		for name in list:
			var id=InsectLife.Catalog.species_id(str(name))
			if id==null: continue
			var meta=InsectLife.metadata(str(id))
			if meta.is_empty() or meta.get("legendary",false) and not any_tier: continue
			if any_tier or RivalTiers.tier_of(meta)=="normal": got.append(str(id))
		return got
	var ids=as_ids.call(names,bool(extra.get("any_tier",not pool.is_empty()))) # 调用方给了虫池就照用；打法默认池里混着幻想虫，只取普通虫
	var special={int(extra.get("ancient_slot",-1)):as_ids.call(Dojo.ANCIENT,true),int(extra.get("super_slot",-1)):as_ids.call(RivalTiers.SUPERNATURAL.filter(func(n): return n!="金蝉"),true)}
	special.erase(-1)
	var out=[]
	for i in count:
		var src: Array=special.get(i,ids) if not special.get(i,[]).is_empty() else ids
		if src.is_empty(): break
		var pick=str(src[mini(src.size()-1,int(floor(_wind_roll(_save_id,0,"%s|pick|%d" % [event,i])*src.size())))])
		var factor=-1.0
		var stars=int(InsectLife.metadata(pick).get("stars",0))
		var target_star=star_cap if star_cap>0.0 and float(stars)>star_cap else (star_floor if star_floor>0.0 and stars>0 and float(stars)<star_floor else 0.0)
		if target_star>0.0 and Dojo.STAR_TOTAL.has(stars): factor=float(Config.DUEL_TIER_FACTORS[clampi(tier,1,10)])*Dojo.star_total(target_star)/float(Dojo.STAR_TOTAL[stars])
		var entry=[pick,clampi(level,1,Insects.MAX_LEVEL)]
		if int(extra.get("fuse_slot",-1))==i:
			var partners=_duel_pool({"tiers":["normal"]}).filter(func(id): return id!=pick)
			if not partners.is_empty(): entry.append(str(partners[mini(partners.size()-1,int(floor(_wind_roll(_save_id,0,"%s|fuse|%d" % [event,i])*partners.size())))]))
		var made=_duel_actor(entry,clampi(tier,1,10),"%s|%d" % [event,i],factor)
		if made.is_empty(): continue
		made.actor["tactic"]={"id":str(Dojo.ARCHETYPES[kind].tactic),"skill":clampf(float(tier)/10.0,0.1,1.0)}
		out.append(made)
	return out
## 第 rank 段第 game 局的阵容（三套打法不同；孩子用普通虫，南条律用冷门虫，久世小澄带远古虫，橘悠真一只一种打法）。
## 2026-11-13 用户定（种类跟着玩家的惊蛰宫修复进度走，玩家没解锁的守关人也不用）：1～3 层野虫到中等普通虫；4～6 层养满普通虫，
## 本殿修好后每局一只融合虫；7～8 层宝物殿修好后出现远古虫（第 8 层久世小澄本来就是远古池，修好宝物殿才开放）；第 9 层远古加融合；
## 第 10 层名人战久世守一带一只超自然虫（修好后山小祠才开放）。培养程度照各层档位，数值会话测胜率再调。
func _dojo_lineup(rank: int, game: int, level: int, event: String) -> Array:
	var keeper: Dictionary = Dojo.KEEPERS[rank-1]
	var kind=str(Dojo.lineup_order(rank)[clampi(game,0,2)])
	var unl=_rival_unlocks(); var slot=clampi(game,0,Dojo.TEAM_SIZE-1); var extra={}
	if rank in [4,5,6,9] and unl.fused: extra["fuse_slot"]=slot
	if rank in [7,9] and unl.ancient: extra["ancient_slot"]=(slot+1)%Dojo.TEAM_SIZE
	if rank==10 and unl.super: extra["super_slot"]=slot
	match str(keeper.get("pool","normal")):
		"common":
			var commons=Dojo.ARCHETYPES[kind].species.filter(func(n): var id=InsectLife.Catalog.species_id(str(n)); return id!=null and int(InsectLife.metadata(str(id)).get("stars",9))<=2)
			return _archetype_team(kind,Dojo.TEAM_SIZE,level,rank,event,commons,0.0,0.0,extra.merged({"any_tier":false}))
		"rare": return _archetype_team(kind,Dojo.TEAM_SIZE,level,rank,event,Dojo.RARE,0.0,float(keeper.get("star_floor",0.0)),extra.merged({"any_tier":false}))
		"ancient": return _archetype_team(kind,Dojo.TEAM_SIZE,level-int(keeper.get("level_drop",0)),rank,event,Dojo.ANCIENT,float(keeper.get("star_cap",0.0)),0.0,extra.merged({"any_tier":true}))
		"mixed":
			var out=[]
			for i in Dojo.TEAM_SIZE: out.append_array(_archetype_team(str(Dojo.ARCHETYPE_ORDER[(game+i)%4]),1,level,rank,"%s|mix%d" % [event,i],[],0.0,0.0,{"fuse_slot":0} if extra.has("fuse_slot") and i==slot else {}))
			return out
	return _archetype_team(kind,Dojo.TEAM_SIZE,level,rank,event,[],0.0,0.0,extra)
## 赌赢、限定挑战送的虫（来源 won，训练师写 dojo_段 或 dojo_ch_挑战）：虫种要在斗虫馆的阵容或这条挑战的虫池里。
func _dojo_prize_ok(origin: Dictionary) -> bool:
	var who=str(origin.trainer); var species=str(origin.species); var level=int(origin.get("level",0))
	if level<1 or level>Insects.MAX_LEVEL: return false
	if who.begins_with("dojo_ch_"):
		var kind=who.substr(8)
		if not Dojo.CHALLENGES.has(kind): return false
		var rule=Dojo.CHALLENGES[kind].rule.duplicate(true)
		if "fused" in rule.get("kinds",[]): rule.kinds=["normal"]
		return species in _duel_pool(rule)
	var rank=who.substr(5)
	if not rank.is_valid_int() or int(rank)<1 or int(rank)>10: return false
	var names=Dojo.RARE+Dojo.ANCIENT+RivalTiers.SUPERNATURAL
	for kind in Dojo.ARCHETYPES: names.append_array(Dojo.ARCHETYPES[kind].species)
	return names.any(func(n): return str(InsectLife.Catalog.species_id(str(n)))==species)
## 限定挑战的对手：按条件从合条件的虫里配（一族同一种、独虫一只、融合赛配融合虫），按这条挑战的段位培养。
func _challenge_team(d: Dictionary, rule: Dictionary, rank: int, event: String) -> Array:
	var count=int(rule.get("count",3)); var pool=_duel_pool(rule.duplicate(true)) if not "fused" in rule.get("kinds",[]) else _duel_pool({"kinds":["normal"]})
	if pool.is_empty(): return []
	var bugs=d.insects.snapshot().bugs; var levels=[]
	for id in bugs:
		if _can_fight(bugs[id]) and _in_bag(d,id) and _duel_fits(bugs[id],rule): levels.append(int(bugs[id].level))
	levels.sort(); levels.reverse()
	var top=levels.slice(0,count)
	var level=clampi(maxi(rank+1,int(round(float(top.reduce(func(a,b): return a+b,0))/maxf(1.0,float(top.size()))))),1,Insects.MAX_LEVEL)
	var first=str(pool[mini(pool.size()-1,int(floor(_wind_roll(_save_id,0,event+"|kin")*pool.size())))])
	var out=[]
	for i in count:
		var species=first if rule.get("same_species",false) else str(pool[mini(pool.size()-1,int(floor(_wind_roll(_save_id,0,"%s|pick|%d" % [event,i])*pool.size())))])
		var entry=[species,level]
		if "fused" in rule.get("kinds",[]):
			var others=pool.filter(func(id): return id!=species)
			if not others.is_empty(): entry.append(str(others[mini(others.size()-1,int(floor(_wind_roll(_save_id,0,"%s|partner|%d" % [event,i])*others.size())))]))
		var made=_duel_actor(entry,rank,"%s|%d" % [event,i])
		if not made.is_empty(): out.append(made)
	return out
## 一只送出去的虫：来源 won（斗虫馆名义），可选异色。
func _dojo_prize_bug(s: Dictionary, d: Dictionary, who: String, species: String, level: int, day: int, index: int, shiny: bool) -> Dictionary:
	var event="wager|%s|%d|%d" % [who,day,index]
	var prize=InsectLife.generated("trainer|"+who,species,event)
	if prize.is_empty(): return {}
	prize.level=mini(level,Insects.MAX_LEVEL)
	if not d.insects.register(prize).ok: return {}
	s.insect_ecology.origins[prize.id]={"kind":"won","trainer":who,"species":species,"level":level,"day":day,"event":event,"metamorphosed_day":0}
	if shiny: d.insects.set_shiny(str(prize.id))
	return {"id":prize.id,"species":species,"quality":0,"shiny":shiny}
## 限定挑战一局打完：第一次打过这一段给钱；独虫记下用的那只；打通第 10 段给奖杯、称号、异色虫；九条都通进名人堂、得金斗盆。
func _settle_challenge(s: Dictionary, d: Dictionary, won: bool, day: int, out: Dictionary) -> Dictionary:
	var kind=str(match_info.challenge); var rank=int(match_info.rank); var spec: Dictionary=Dojo.CHALLENGES[kind]
	var dojo=s.get("dojo",{}).duplicate(true); var all=dojo.get("challenges",{}).duplicate(true); var rec: Dictionary=all.get(kind,{}).duplicate()
	var view={"challenge":kind,"name":str(spec.name),"rank":rank,"won":won}
	if won and rank>int(rec.get("rank",0)):
		rec["rank"]=rank; out.reward={"money":100*rank}; view.money=100*rank
		if kind=="solo" and not rec.has("bug") and battle_match!=null: rec["bug"]=str(battle_match.snapshot().sent[0][0])
		if rank==10:
			var items=[{"id":str(spec.trophy),"quantity":1,"quality":0}]
			var rule=spec.rule.duplicate(true)
			if "fused" in rule.get("kinds",[]): rule.kinds=["normal"]
			var pool=_duel_pool(rule)
			if not pool.is_empty():
				var gift=_dojo_prize_bug(s,d,"dojo_ch_"+kind,str(pool[mini(pool.size()-1,int(floor(_wind_roll(_save_id,day,"challenge_gift|"+kind)*pool.size())))]),1,day,0,true)
				if not gift.is_empty(): out.acquired.append({"species":gift.species,"quality":0,"quantity":1}); view.gift=gift
			view.title=str(spec.title)
			all[kind]=rec
			if Dojo.CHALLENGES.keys().all(func(k): return int(all.get(k,{}).get("rank",0))>=10) and not dojo.get("hall",false):
				dojo["hall"]=true; items.append({"id":Dojo.HALL_TROPHY,"quantity":1,"quality":0}); view.hall=true
			out.reward["items"]=items; out.fields.items=items.duplicate(true)
		all[kind]=rec
	dojo["challenges"]=all; s["dojo"]=dojo
	out.fields.challenge=view
	return out
## 赌虫一局打完：赢了带走对方押的虫；输了押的虫归守关人，7 天内能赢回来；赢回来的局赢了虫回来。
func _settle_wager(s: Dictionary, d: Dictionary, won: bool, day: int, out: Dictionary) -> Dictionary:
	var rank=int(match_info.rank); var dojo=s.get("dojo",{}).duplicate(true); var held=dojo.get("held",{}).duplicate(true)
	var view={"rank":rank,"keeper":str(Dojo.KEEPERS[rank-1].name),"won":won}
	if str(match_info.mode)=="dojo_wager":
		var mine=str(match_info.wager.mine)
		if won:
			var gift=_dojo_prize_bug(s,d,"dojo_%d" % rank,str(match_info.wager.species),int(match_info.wager.level),day,int(match_info.wager.theirs),false)
			if not gift.is_empty(): out.acquired.append({"species":gift.species,"quality":0,"quantity":1}); view.won_insect=gift
		elif d.insects.snapshot().bugs.has(mine):
			var bug=d.insects.snapshot().bugs[mine].duplicate(true); var origin=s.insect_ecology.origins.get(mine,{}).duplicate(true)
			if d.insects.remove_bug(mine).ok:
				s.insect_ecology.origins.erase(mine); held[str(rank)]={"bug":bug,"origin":origin,"day":day}; view.lost_insect=mine
	elif won and held.has(str(rank)):
		var h=held[str(rank)]
		# 押出去的天数也算进“到手天数”（同养蛊瓮开瓮）：读档核对来历要求 到手天数 = 今天 − 来历日，
		# 原来不补，隔天赢回来以后每条命令都报 invalid_insect_ecology（2026-11-11 找 bug）。
		var kept: Dictionary=h.bug.duplicate(true); kept.reared=int(kept.reared)+maxi(0,day-int(h.day))
		if d.insects.put_back(kept).ok:
			s.insect_ecology.origins[str(h.bug.id)]=h.origin; held.erase(str(rank)); view.won_back=str(h.bug.id)
	if held.is_empty(): dojo.erase("held")
	else: dojo["held"]=held
	s["dojo"]=dojo
	out.fields.wager=view
	return out
## 段位赛一局打完：三局两胜，赢两局升段（第一次打过给奖励和称号），输两局今天到此为止。
func _settle_dojo(s: Dictionary, won: bool, day: int, out: Dictionary, report: Dictionary = {}) -> Dictionary:
	var dojo=s.get("dojo",{}).duplicate(true); var series=dojo.get("series",{}).duplicate()
	if series.is_empty(): return out
	var rank=int(series.rank)
	series.game=int(series.game)+1
	if won: series.wins=int(series.wins)+1
	else: series.losses=int(series.losses)+1
	var view={"rank":rank,"keeper":str(Dojo.KEEPERS[rank-1].name),"game":int(series.game),"wins":int(series.wins),"losses":int(series.losses)}
	if int(series.wins)>=Dojo.SERIES_WINS or int(series.losses)>=Dojo.SERIES_WINS:
		dojo.erase("series")
		var tried=dojo.get("tried",{}).duplicate(); tried[str(rank)]=day; dojo["tried"]=tried
		if int(series.wins)>=Dojo.SERIES_WINS:
			view.promoted=true
			if rank>int(dojo.get("rank",0)):
				dojo["rank"]=rank
				if rank==10:
					# 打通段位赛就是新一代斗虫王（原来的“击败老金”成就照旧读 trainers_beaten.laojin）。
					var beaten=s.get("trainers_beaten",{}).duplicate(true); beaten["laojin"]=day; s["trainers_beaten"]=beaten
				var prize: Dictionary=Dojo.REWARDS[rank-1]
				var items=[]
				for item in prize.items: items.append({"id":str(item),"quantity":int(prize.items[item]),"quality":0})
				out.reward={"money":int(prize.money)}
				# 2026-11-11 修：物品也写进结果的 items（来源核对读它），原来第一次拿到器材时整条 battle_finish 被拒、比赛卡死。
				if not items.is_empty(): out.reward["items"]=items; out.fields.items=items.duplicate(true)
				view.reward={"money":int(prize.money),"items":items.duplicate(true),"title":str(prize.title)}
		else: view.failed=true
	else: dojo["series"]=series
	view["comment"]=Dojo.keeper_comment(rank,won,bool(view.get("promoted",false)),bool(view.get("failed",false)),report)
	s["dojo"]=dojo
	out.fields.dojo=view
	return out
## 斗虫馆存档（可选字段，旧档没有）：{"rank": 打过的最高段 0～10, "tried": {段: 最近挑战的日子}, "series": 今天进行中的三局两胜}。
func _valid_dojo(value: Variant, today: int, d: Dictionary = {}, bugs: Dictionary = {}) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty(): return false
	for key in value:
		if not key in ["rank","tried","series","challenges","hall","held","wagered","arena","season","cup","trial_fallen","trial_series"]: return false
	if value.has("trial_fallen"):
		var f=value.trial_fallen
		if not f is Dictionary or f.size()!=2 or not Ledger._integer(f.get("day"),1,today) or not f.get("ids") is Array or f.ids.any(func(i): return not i is String): return false
	if value.has("trial_series"):
		var x=value.trial_series
		if not x is Dictionary or x.size()!=4 or not Ledger._integer(x.get("day"),1,today) or not Ledger._integer(x.get("game"),0,2) or not Ledger._integer(x.get("wins"),0,1) or not Ledger._integer(x.get("losses"),0,1) or int(x.wins)+int(x.losses)!=int(x.game): return false
	var people=Config.VILLAGER_DUELS.keys()+[Bracket.PLAYER]
	if value.has("arena"):
		var a=value.arena
		if not a is Dictionary or a.size()!=3 or not Ledger._integer(a.get("week"),0,int((today-1)/7)) or not a.get("rule") is Dictionary or not Bracket.valid(a.get("bracket"),people): return false
	if value.has("season"):
		var e=value.season
		if not e is Dictionary or not e.get("key") is String or not e.get("points") is Dictionary: return false
		for k in e:
			if not k in ["key","points","paid"]: return false
		for k in e.points:
			if not k in people or not Ledger._integer(e.points[k],0,100000): return false
	if value.has("cup"):
		var c=value.cup
		if not c is Dictionary or not Ledger._integer(c.get("year"),1,1000) or not Bracket.valid(c.get("bracket"),people): return false
		for k in c:
			if not k in ["year","bracket","history","streak"]: return false
		if c.has("streak") and not Ledger._integer(c.streak,1,1000): return false
		if c.has("history"):
			if not c.history is Dictionary: return false
			for k in c.history:
				if not k is String or not k.is_valid_int() or not int(c.history[k]) in [1,2,3,5]: return false
	if value.has("hall") and not value.hall is bool: return false
	if value.has("wagered"):
		if not value.wagered is Dictionary: return false
		for k in value.wagered:
			if not k is String or not k.is_valid_int() or int(k)<1 or int(k)>10 or not Ledger._integer(value.wagered[k],1,today): return false
	if value.has("challenges"):
		if not value.challenges is Dictionary: return false
		for k in value.challenges:
			var rec=value.challenges[k]
			if not Dojo.CHALLENGES.has(k) or not rec is Dictionary or not Ledger._integer(rec.get("rank"),1,10): return false
			for f in rec:
				if not f in ["rank","bug"]: return false
			if rec.has("bug") and (k!="solo" or not rec.bug is String): return false
	if value.has("held"):
		if not value.held is Dictionary: return false
		for k in value.held:
			var h=value.held[k]
			if not k is String or not k.is_valid_int() or int(k)<1 or int(k)>10 or not h is Dictionary or h.size()!=3 or not Ledger._integer(h.get("day"),1,today): return false
			if not h.get("bug") is Dictionary or not h.get("origin") is Dictionary or bugs.has(str(h.bug.get("id",""))): return false
			if not d.is_empty() and not d.insects.valid_bug(h.bug): return false
	if value.has("rank") and not Ledger._integer(value.rank,0,10): return false
	if value.has("tried"):
		if not value.tried is Dictionary: return false
		for k in value.tried:
			if not k is String or not k.is_valid_int() or int(k)<1 or int(k)>10 or not Ledger._integer(value.tried[k],1,today): return false
	if value.has("series"):
		var x=value.series
		if not x is Dictionary or x.size()!=5 or not Ledger._integer(x.get("rank"),1,10) or not Ledger._integer(x.get("day"),1,today) or not Ledger._integer(x.get("game"),0,2) or not Ledger._integer(x.get("wins"),0,1) or not Ledger._integer(x.get("losses"),0,1): return false
		if int(x.wins)+int(x.losses)!=int(x.game): return false
	return true
## 周六擂台赛的面板：今天开不开、这周打到第几轮、下一场对手是谁（只说人，不说虫）、赛季积分前五。
func _arena_view(s: Dictionary, d: Dictionary, today: int) -> Dictionary:
	var minute=int(floor(_village_precise_minute(d.clock))); var week=int((today-1)/7)
	var open=int(d.clock.calendar().weekday)==Dojo.ARENA_WEEKDAY and minute>=Dojo.ARENA_OPEN and minute<Dojo.ARENA_CLOSE
	var arena: Dictionary=s.get("dojo",{}).get("arena",{}); var out={"open":open,"hours":"周六 18:00～21:00","standing":[]}
	if int(arena.get("week",-1))==week:
		var b=Bracket.new(); b.restore(arena.bracket)
		out.rule=_duel_rule_text(arena.rule); out.round=b.round_index(); out.done=b.done() or not b.alive(Bracket.PLAYER)
		out.foe=Village.name_of(b.opponent_of(Bracket.PLAYER)) if b.opponent_of(Bracket.PLAYER)!="" else ""
		out.placing=b.placing(Bracket.PLAYER)
	var season: Dictionary=s.get("dojo",{}).get("season",{})
	var ranking=season.get("points",{}).keys(); ranking.sort_custom(func(a,b): return int(season.points[a])>int(season.points[b]))
	for id in ranking.slice(0,5): out.standing.append({"name":"你" if id==Bracket.PLAYER else Village.name_of(id),"points":int(season.points[id])})
	return out
## 斗虫馆面板：营业、段位、下一段守关人、今天进行中的三局两胜、打过的段（可复赛）、陪练。
func dojo_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {}
	var s=_snapshot(); var d=_domains_for_tick(); var clock=d.clock
	var dojo=s.get("dojo",{}); var cleared=int(dojo.get("rank",0)); var today=int(clock.snapshot().day)
	var minute=int(floor(_village_precise_minute(clock)))
	var open=int(clock.calendar().weekday)!=Dojo.CLOSED_WEEKDAY and minute>=Dojo.OPEN_MINUTE and minute<Dojo.CLOSE_MINUTE and _festival_today(clock).is_empty()
	var ranks=[]
	for rank in range(1,11):
		var keeper: Dictionary=Dojo.KEEPERS[rank-1]
		var series=dojo.get("series",{}) if int(dojo.get("series",{}).get("rank",0))==rank and int(dojo.get("series",{}).get("day",0))==today else {}
		ranks.append({"rank":rank,"keeper":str(keeper.name),"note":str(keeper.note),"beaten":rank<=cleared,"available":rank<=cleared+1,
			"gate":Config.temple_name(str(Dojo.GATES.get(rank,""))) if Dojo.GATES.has(rank) and not _unlocked_region(d,str(Dojo.GATES[rank])) else "",
			"tried_today":int(dojo.get("tried",{}).get(str(rank),0))==today and series.is_empty(),"series":series.duplicate()})
	var challenges=[]
	for kind in Dojo.CHALLENGES:
		var rec=dojo.get("challenges",{}).get(kind,{})
		challenges.append({"id":kind,"name":str(Dojo.CHALLENGES[kind].name),"rank":int(rec.get("rank",0)),"next":mini(10,int(rec.get("rank",0))+1),"open":cleared>=Dojo.CHALLENGE_OPEN_RANK and int(rec.get("rank",0))<10 and int(rec.get("rank",0))+1<=cleared})
	var held=[]
	for k in dojo.get("held",{}):
		var h=dojo.held[k]
		held.append({"rank":int(k),"keeper":str(Dojo.KEEPERS[int(k)-1].name),"name":str(InsectLife.metadata(str(h.bug.species)).get("name","")),"days_left":Dojo.WINBACK_DAYS-(today-int(h.day))})
	return {"open":open,"need_insect":not _dojo_has_fighter(d),"tower":tower_ready(),"floor":tower_floor(_area),"rank":cleared,"title":Dojo.title_of(cleared),"ranks":ranks,"spar":Dojo.SPAR.duplicate(),"hours":"周二到周日 13:00～21:00",
		"arena":_arena_view(s,d,today),
		"challenges":challenges,"challenge_open":cleared>=Dojo.CHALLENGE_OPEN_RANK,"held":held,"hall":bool(dojo.get("hall",false)),"wagered":dojo.get("wagered",{}).duplicate(),
		"watch":_watch_pairs(today).map(func(p): return {"a":Village.name_of(str(p[0])),"b":Village.name_of(str(p[1]))}),"watch_host":WATCH_HOST}
## 观赛（docs/gameplay/斗虫馆.md：坐在观众席看村民之间对打，学打法、看没见过的虫种，片山文解说；开发定（用户 2026-11-09 授权））：
## 每天 3 场，对阵按存档和日子洗牌两两配；双方各派这周切磋会派的那只（阵容、培养程度、打法照切磋），同一个种子重打结果每次一样。
## 只看不结算：不进账本、不改存档、不记图鉴。
const WATCH_BOUTS=3
const WATCH_HOST="片山文"
const WATCH_STYLE_TEXT={"assault":"猛攻：一上来就压着打，出手多，怕稳守硬接下来反打","guard":"稳守：先扛住再找破绽反击，怕游击绕着走、专打背后",
	"skirmish":"游击：打一下就走、专找背后，怕缠斗贴上来锁住","grapple":"缠斗：贴身锁住、掀翻，怕猛攻抢先手压着打"}
## 打法克制圈（模拟复测 2026-11-10）：键克值。
const WATCH_STYLE_BEATS={"skirmish":"guard","grapple":"skirmish","assault":"grapple","guard":"assault"}
func _watch_pairs(day: int) -> Array:
	var pool=Config.VILLAGER_DUELS.keys(); pool.sort()
	var rng=RandomNumberGenerator.new(); rng.seed=int(_wind_roll(_save_id,day,"dojo_watch")*2147483647.0)
	for i in range(pool.size()-1,0,-1):
		var j=rng.randi_range(0,i); var tmp=pool[i]; pool[i]=pool[j]; pool[j]=tmp
	var out=[]
	for bout in mini(WATCH_BOUTS,int(pool.size()/2)): out.append([str(pool[bout*2]),str(pool[bout*2+1])])
	return out
## 看第几场（0 起）：返回双方斗盆条目和种子（界面用斗盆照着重打一遍，和回放一样）、开场解说；打完用 watch_commentary 出赛后解说。
func dojo_watch(bout: int) -> Dictionary:
	if ledger==null or not _is_clear_farm(): return _fail("content_unavailable")
	if fishing_session!=null or battle_arena!=null or battle_match!=null: return _fail("session_active")
	var d=_domains_for_tick(); var access=_dojo_access(d,d.clock)
	if not access.ok: return access
	var day=int(d.clock.snapshot().day); var pairs=_watch_pairs(day)
	if bout<0 or bout>=pairs.size(): return _fail("unknown_bout")
	var sides=[]
	for i in 2:
		var npc=str(pairs[bout][i]); var tier=int(Config.VILLAGER_DUELS[npc].tier)
		var team=_duel_team(d,npc,{"count":1})
		var made=_duel_actor(team[0],tier,"watch|%d|%d|%s" % [day,bout,npc]) if not team.is_empty() else {}
		if made.is_empty(): return _fail("watch_config")
		var actor: Dictionary=made.actor.duplicate(true); actor.id="watch_%d" % i
		var species=str(InsectLife.metadata(str(made.species)).get("name",""))
		actor["label"]=Loc.t("insect.owned",{"owner":Loc.content(Village.name_of(npc)), "bug":Loc.insect(species)})
		sides.append({"npc":npc,"name":Village.name_of(npc),"species":species,"level":int(made.level),"actor":actor})
	var seed=int(_wind_roll(_save_id,day,"dojo_watch_seed|%d" % bout)*2147483647.0)
	return {"ok":true,"bout":bout,"left":sides[0].actor,"right":sides[1].actor,"seed":seed,"host":WATCH_HOST,
		"names":{"watch_0":str(sides[0].actor.label),"watch_1":str(sides[1].actor.label)},"species":[sides[0].species,sides[1].species],
		"intro":_watch_intro(bout,sides)}
## 斗虫大会（节日编号）和大会观赛的解说人（主持藤野宗平；片山文自己参赛）。
const CUP_FESTIVAL="festival.summer_insect_tournament"
const CUP_WATCH_HOST="藤野宗平"
## 去年斗虫大会是不是冠军：读名次记录 dojo.cup.history（年份 → 名次）。
static func _cup_won_last(s: Dictionary, year: int) -> bool:
	return year>1 and int(s.get("dojo",{}).get("cup",{}).get("history",{}).get(str(year-1),0))==1
## 今年大会的签表：已经开赛读存档里的；没开赛照开赛时同一个种子现排（不存档，和上场时排出来的一样）。
func _cup_bracket_now(s: Dictionary, day: int):
	var year=FestivalYears.year_of(day); var cup: Dictionary=s.get("dojo",{}).get("cup",{})
	var b=Bracket.new()
	if int(cup.get("year",-1))==year and cup.has("bracket"):
		b.restore(cup.bracket); return b
	var field=_cup_field()
	if field.size()!=7: return null
	b.configure(field+[Bracket.PLAYER],int(_wind_roll(_save_id,day,"cup|%d" % year)*2147483647.0))
	return b
## 现在能看的别人那几场，每场 {round, a, b, winner}（winner 空着是还没打）：没出局时是这一轮别人还没打的几场；
## 出局后签表已经掷完，照同一个签表种子和掷骰把后面几轮重排出来，看剩下的比赛（原件“输了还能看完剩下的比赛”）。
## 夺冠、或打进决赛才输，就没有剩下的场次。没上过场也能看第一轮别人那三场。
func _cup_watch_list(s: Dictionary, day: int) -> Array:
	var now=_cup_bracket_now(s,day); var out=[]
	if now==null: return out
	if not now.done():
		var snap: Dictionary=now.snapshot()
		for i in now.pending():
			var pair: Array=snap.pairs[i]
			if not Bracket.PLAYER in pair: out.append({"round":int(now.round_index()),"a":str(pair[0]),"b":str(pair[1]),"winner":""})
		return out
	var lost_round=int(now.snapshot().lost.get(Bracket.PLAYER,-1))
	if lost_round<0: return out
	var year=FestivalYears.year_of(day); var field=_cup_field(); var b=Bracket.new()
	var spectated=lost_round==0 and not s.get("dojo",{}).get("cup",{}).get("history",{}).has(str(year))
	if not b.configure(field+[Bracket.PLAYER],int(_wind_roll(_save_id,day,"cup|%d" % year)*2147483647.0)).ok: return out
	var tier_of=func(id): return _cup_tier(field.find(id),year)
	while not b.done():
		var r=int(b.round_index()); var pairs: Array=b.snapshot().pairs
		var foe=b.opponent_of(Bracket.PLAYER)
		if foe!="": b.record(Bracket.PLAYER if r<lost_round else foe)
		_bracket_roll(b,tier_of,day,"cup")
		var winners: Array=b.snapshot().winners
		if r>lost_round or spectated:
			for i in pairs.size():
				if not Bracket.PLAYER in pairs[i]:
					out.append({"round":r,"a":str(pairs[i][0]),"b":str(pairs[i][1]),"winner":str(winners[i])})
		if not b.advance(): break
	return out
## 斗虫大会观赛（2026-11-10）：看别人那场的头阵一局（各出第一只，就是上场会遇到的那只），藤野宗平解说，和斗虫馆观赛一样照种子重打。
## 只看不结算：这一局谁赢不决定这场谁晋级（每人 3 只，晋级照旧按实力掷骰）。看完由界面发 festival_point（point="cup_watch"）记纪念页。
func cup_watch(index: int) -> Dictionary:
	if ledger==null or not _is_clear_farm(): return _fail("content_unavailable")
	if fishing_session!=null or battle_arena!=null or battle_match!=null: return _fail("session_active")
	var d=_domains_for_tick(); var fest=_festival_today(d.clock)
	if str(fest.get("id",""))!="bug_cup" or not fest.get("open",false): return _fail("no_festival_today")
	if not _at_festival(fest): return _fail("festival_out_of_reach")
	var day=int(d.clock.snapshot().day); var year=FestivalYears.year_of(day)
	var list=_cup_watch_list(_snapshot(),day)
	if index<0 or index>=list.size(): return _fail("unknown_bout")
	var entry: Dictionary=list[index]; var round_now=int(entry.round); var field=_cup_field(); var sides=[]
	for i in 2:
		var npc=str(entry.a if i==0 else entry.b); var tier=_cup_tier(field.find(npc),year)
		var team=_duel_team(d,npc,_cup_rule())
		var made=_duel_actor(team[0],tier,"cup|%d|%s|%d" % [year,npc,0]) if not team.is_empty() else {}
		if made.is_empty(): return _fail("watch_config")
		var actor: Dictionary=made.actor.duplicate(true); actor.id="watch_%d" % i
		var species=str(InsectLife.metadata(str(made.species)).get("name",""))
		actor["label"]=Loc.t("insect.owned",{"owner":Loc.content(Village.name_of(npc)), "bug":Loc.insect(species)})
		sides.append({"npc":npc,"name":Village.name_of(npc),"species":species,"level":int(made.level),"actor":actor})
	var seed=int(_wind_roll(_save_id,day,"cup_watch_seed|%d|%s|%s" % [round_now,str(entry.a),str(entry.b)])*2147483647.0)
	# winner：这一场已经决出的话是晋级的人（出局后看的都是打完的场次），没打完是空的。
	return {"ok":true,"bout":index,"round":round_now,"left":sides[0].actor,"right":sides[1].actor,"seed":seed,"host":CUP_WATCH_HOST,
		"winner":Village.name_of(str(entry.winner)) if str(entry.winner)!="" else "",
		"names":{"watch_0":str(sides[0].actor.label),"watch_1":str(sides[1].actor.label)},"species":[sides[0].species,sides[1].species],
		"intro":_watch_intro(index,sides,CUP_WATCH_HOST,Loc.t("insect.watch.round",{"n":round_now+1}))}
func _watch_intro(bout: int, sides: Array, host: String = WATCH_HOST, head: String = "") -> Array:
	var a: Dictionary=sides[0].actor; var b: Dictionary=sides[1].actor; var lines=[]
	var desc=func(x: Dictionary, side: Dictionary) -> String:
		var style=str(x.get("tactic",{}).get("id",""))
		return Loc.t("insect.watch.entry",{"owner":Loc.content(side.name),"bug":Loc.insect(side.species),"level":side.level,"element":Loc.insect_element(x.element),"style":Loc.t("battle.playstyle."+style) if Config.PLAYSTYLE_NAMES.has(style) else Loc.t("insect.watch.untrained")})
	lines.append(Loc.t("insect.watch.intro",{"host":Loc.content(host),"round":head if head!="" else Loc.t("insect.watch.bout",{"n":bout+1}),"a":desc.call(a,sides[0]),"b":desc.call(b,sides[1])}))
	for pair in [[a,b,sides[0]],[b,a,sides[1]]]:
		if Arena.element_multiplier(str(pair[0].element),str(pair[1].element))>1.0: lines.append(Loc.t("insect.watch.types",{"a":Loc.insect_element(pair[0].element),"b":Loc.insect_element(pair[1].element),"trainer":Loc.content(pair[2].name)}))
	for pair in [[a,sides[0]],[b,sides[1]]]:
		var style=str(pair[0].get("tactic",{}).get("id",""))
		if WATCH_STYLE_TEXT.has(style): lines.append(Loc.t("insect.watch.style",{"trainer":Loc.content(pair[1].name),"style":Loc.t("insect.watch.style_"+style)}))
		if str(pair[0].get("passive_name",""))!="": lines.append(Loc.t("insect.watch.habit",{"bug":Loc.insect(pair[1].species),"habit":Loc.habit(pair[0].passive_name),"effect":Insight.passive_text(str(pair[0].passive),float(pair[0].get("passive_p",-1.0)),float(pair[0].get("passive_t",-1.0)),Loc.t)}))
	var sa=str(a.get("tactic",{}).get("id","")); var sb=str(b.get("tactic",{}).get("id",""))
	if sa!="" and sb!="" and (WATCH_STYLE_BEATS.get(sa,"")==sb or WATCH_STYLE_BEATS.get(sb,"")==sa):
		var first=sides[0] if WATCH_STYLE_BEATS.get(sa,"")==sb else sides[1]
		lines.append(Loc.t("insect.watch.edge",{"trainer":Loc.content(first.name)}))
	return lines
## 赛后解说（打完的斗盆快照 + dojo_watch 给的 names）：谁赢、赢在哪、几个关键时刻，再点一句打法上的门道。
static func watch_commentary(snap: Dictionary, names: Dictionary, host: String = WATCH_HOST) -> Dictionary:
	if snap.get("result",{}).is_empty() or snap.get("actors",[]).size()!=2: return {}
	var order=[str(names.get(str(snap.actors[0].id),"左边")),str(names.get(str(snap.actors[1].id),"右边"))]
	var w=-1
	for i in 2:
		if str(snap.actors[i].id)==str(snap.result.get("winner","")): w=i
	var r=Insight.report(snap,maxi(w,0),order,Loc.t)
	var lines=[Loc.t("insect.watch.headline",{"host":Loc.content(host),"result":str(r.get("headline",""))})]
	if str(r.get("why",""))!="": lines.append(str(r.why))
	for reason in r.get("reasons",[]): lines.append("· "+str(reason))
	for m in r.get("moments",[]): lines.append("· "+str(m))
	if w>=0:
		var ws=str(snap.actors[w].get("tactic",{}).get("id","")); var ls=str(snap.actors[1-w].get("tactic",{}).get("id",""))
		# 两边都得练过打法才谈克制（1、2 档村民的虫没练打法）。
		if ws=="" or ls=="": pass
		elif WATCH_STYLE_BEATS.get(ws,"")==ls: lines.append(Loc.t("insect.watch.counter",{"host":Loc.content(host),"a":Loc.t("battle.playstyle."+ws),"b":Loc.t("battle.playstyle."+ls)}))
		elif WATCH_STYLE_BEATS.get(ls,"")==ws: lines.append(Loc.t("insect.watch.upset",{"host":Loc.content(host),"a":Loc.t("battle.playstyle."+ls),"b":Loc.t("battle.playstyle."+ws)}))
	return {"report":r,"lines":lines}
## 比赛结束的结算：训练师（奖金、物品、赌虫）、村民切磋（奖金、好感）、段位赛（三局两胜、升段奖励）；练习赛、陪练没有。
func _settle_match(s: Dictionary, d: Dictionary, won: bool, day: int, report: Dictionary = {}) -> Dictionary:
	var out={"reward":{},"acquired":[],"fields":{}}
	var info=match_info
	match str(info.get("mode","")):
		"trainer":
			var trainer=str(info.trainer); var t={"id":trainer,"beaten":won,"won_round":won}
			if won:
				var beaten=s.get("trainers_beaten",{}).duplicate(true)
				var trial_done=Config.TRAINERS[trainer].has("trial") and beaten.has(trainer)
				if int(beaten.get(trainer,0))!=day and not trial_done:
					out.reward={"money":int(Config.TRAINERS[trainer].prize)}; t.prize=int(Config.TRAINERS[trainer].prize)
					var items=[]
					for item in Config.TRAINERS[trainer].get("items",{}): items.append({"id":item,"quantity":int(Config.TRAINERS[trainer].items[item])*(2 if item=="rare_egg" and _altar_done(s,"forest") else 1),"quality":0})
					if not items.is_empty(): out.reward["items"]=items; out.fields.items=items.duplicate(true)
				beaten[trainer]=day; s["trainers_beaten"]=beaten
			if info.has("wager"):
				var mine=str(info.wager.mine)
				if won:
					var entry=Config.TRAINERS[trainer].team[int(info.wager.theirs)]
					var species=InsectLife.Catalog.species_id(str(entry[0])); var event="wager|%s|%d|%d" % [trainer,day,int(info.wager.theirs)]
					var prize_bug=InsectLife.generated("trainer|"+trainer,species,event)
					prize_bug.level=mini(int(entry[1]),Insects.MAX_LEVEL)
					if d.insects.register(prize_bug).ok:
						s.insect_ecology.origins[prize_bug.id]={"kind":"won","trainer":trainer,"species":species,"level":int(entry[1]),"day":day,"event":event,"metamorphosed_day":0}
						out.acquired.append({"species":species,"quality":0,"quantity":1}); t.won_insect={"id":prize_bug.id,"species":species,"quality":0}
				elif d.insects.snapshot().bugs.has(mine) and d.insects.remove_bug(mine).ok:
					s.insect_ecology.origins.erase(mine); t.lost_insect=mine
			out.fields.trainer=t
		"duel":
			var npc=str(info.npc); var duel={"npc":npc,"beaten":won}
			if won:
				var prize=Config.duel_prize(int(Config.VILLAGER_DUELS[npc].tier),int(info.count))
				out.reward={"money":prize}; duel.prize=prize; d.social.gain(npc,20)
				_count_yard_win(s)
			out.fields.duel=duel
		"dojo":
			out=_settle_dojo(s,won,day,out,report)
		"challenge":
			out=_settle_challenge(s,d,won,day,out)
		"dojo_wager","dojo_winback":
			out=_settle_wager(s,d,won,day,out)
		"arena":
			out=_settle_arena(s,won,day,out)
		"trial":
			out=_settle_trial(s,d,won,day,out)
		"cup":
			out=_settle_cup(s,won,day,out)
	out.fields.match_result={"mode":str(info.get("mode","")),"won":won,"pairs":battle_match.snapshot().pairs.size() if battle_match!=null else 0}
	return out
## 斗盆里玩家能做的（不进账本，直接改这一对的斗盆）：引草、开打后换一次打法、收虫、跳过时交给自动引草。
func match_grass(kind: String) -> Dictionary:
	if battle_match==null or battle_arena==null: return _fail("no_match")
	return battle_arena.grass(0,kind)
func match_switch(style: String) -> Dictionary:
	if battle_match==null or battle_arena==null: return _fail("no_match")
	var uid=battle_match.on_stage(0); var tactic=_trained_tactic(_snapshot(),uid,style)
	if tactic.is_empty(): return _fail("playstyle_untrained")
	return battle_arena.switch_tactic(0,tactic)
func match_withdraw() -> Dictionary:
	if battle_match==null or battle_arena==null: return _fail("no_match")
	if match_info.get("no_withdraw",false): return _fail("no_withdraw_here")
	return battle_arena.withdraw(0)
func match_auto(on: bool) -> Dictionary:
	if battle_arena==null: return _fail("no_battle")
	return battle_arena.set_auto(0,on)
func match_view() -> Dictionary:
	return battle_match.view() if battle_match!=null else {}
func _trainer_rival(trainer: String, index: int) -> Dictionary:
	var team=Config.TRAINERS.get(trainer,{}).get("team",[])
	if index<0 or index>=team.size(): return {}
	var species=InsectLife.Catalog.species_id(str(team[index][0]))
	# 用户 2026-11-02 重调：按难度档生成（见 Config.TRAINER_TIERS），等级照设定。
	var made=_duel_actor([species,mini(int(team[index][1]),Insects.MAX_LEVEL)],Config.trainer_tier(trainer,index),"trainer|%s|%d" % [trainer,index])
	# 训练师的出招倾向（开发定（用户 2026-11-09 授权））：只调战术 AI 的出手倾向（进攻、谨慎、耐心等），不是虫的性格，也不进存档。
	if not made.is_empty():
		var lean=Config.trainer_temper(trainer,index)
		for key in lean: made.actor.temper[key]=clampf(float(made.actor.temper[key])+float(lean[key]),0.0,1.0)
	return made
## 练习赛对手：成虫、非传说、非远古、可野外捕捉的虫种里按存档与当次账本版本抽一种，等级为自己的 −1～+1。
func _practice_rival(level: int, day: int) -> Dictionary:
	var pool=[]
	for id in InsectLife.species():
		var m=InsectLife.metadata(id)
		if m.get("adult",false) and not m.get("legendary",false) and not m.get("ancient",false) and m.get("acquisition_kind","")=="wild_capture": pool.append(str(id))
	if pool.is_empty(): return {}
	pool.sort()
	var event="practice|%d|%d" % [day,int(ledger.resource_snapshot().revision)]
	var species=pool[mini(pool.size()-1,int(floor(_wind_roll(_save_id,day,event+"|species")*pool.size())))]
	var near=clampi(level-1+mini(2,int(floor(_wind_roll(_save_id,day,event+"|level")*3.0))),1,Insects.MAX_LEVEL)
	return _rival_actor(species,near,"practice",event)
## 开一场斗虫的场地参数：Config.battle_options 加上当天的情况——冬天、下雪或下冰雹算冷天，试炼之窟的斗虫台在地下深处也算
## （蛩蠊的专属特性“耐寒活化石”用，2026-11-12）。蛊瓮和节日观战的对局要能原样重演，不用这个。
func _battle_options(tactics: bool, day: int, weather: String, underground: bool = false) -> Dictionary:
	var out=Config.battle_options(tactics)
	if tactics and (underground or ((day-1)/28)%4==3 or weather in ["snow","hail"]): out["cold"]=true
	return out
## 存档里有几只虫的招还按旧招表写着（招表重配后读旧存档时界面提示一次用；只读）。
func outdated_skill_count() -> int:
	if ledger==null: return 0
	var bugs: Dictionary=ledger.domain_snapshot(NS).get("insects",{}).get("bugs",{})
	var n=0
	for id in bugs:
		if InsectLife.skills_outdated(bugs[id]): n+=1
	return n
## 斗虫打法与个体性格：打法按虫种（融合虫按主体），没归类的按属性推；性格按个体编号固定。
func _fighter_traits(actor: Dictionary, identity: String, species: String) -> void:
	actor.flight_tier = InsectLife.FusionEngine.native_flight(species)
	var style=Config.insect_style(str(InsectLife.metadata(species).get("name","")))
	if style=="": style=Tactics.style_from_stats(actor.stats)
	actor["style"]=style; actor["temper"]=Tactics.temper_for(identity,style)
	var family=BattleFamilies.of(str(InsectLife.metadata(species).get("name","")))
	if family!="": actor["family"]=family
	var trait_id=str(InsectLife.BattleSkills.TRAITS.get(str(InsectLife.metadata(species).get("name","")),""))
	if trait_id!="": actor["trait"]=trait_id
	actor["body"]=Config.insect_body(str(InsectLife.metadata(species).get("name","")))
	actor["size"]=Config.insect_size(str(InsectLife.metadata(species).get("name","")))
func _rival_actor(species: String, level: int, source: String, event: String) -> Dictionary:
	var bug=InsectLife.generated(source,species,event)
	if bug.is_empty(): return {}
	bug.level=mini(level,Insects.MAX_LEVEL)
	var box=Insects.new(InsectLife.core_config(),42)
	if not box.register(bug).ok: return {}
	var stats=box.stats(bug.id)
	if not stats.ok: return {}
	var capability=BattlePassive.resolve(species)
	var actor={"id":"practice_rival","element":bug.element,"stats":stats.values,"affection":0,"passive":capability.passive,"skills":InsectLife.battle_skills(InsectLife.skills_for(species,int(bug.level)))}
	_fighter_traits(actor,str(bug.id),species)
	BattlePassive.apply(actor,species)
	return {"species":species,"level":int(bug.level),"actor":actor}
func _valid_trainer_run(value: Variant, today: int, bugs: Dictionary = {}) -> bool:
	if value is Dictionary and (value.has("fighter") or value.has("fallen")):
		var plain_run=value.duplicate(true)
		if plain_run.has("fighter") and not plain_run.fighter is String: return false # 出场的虫不要求还在虫库（2026-11-13，同 invalid_battle_winner；用到时先判断）
		if plain_run.has("fallen") and (not plain_run.fallen is Array or plain_run.fallen.is_empty() or plain_run.fallen.any(func(id): return not id is String)): return false
		plain_run.erase("fighter"); plain_run.erase("fallen"); value=plain_run
	if value is Dictionary and value.has("wager"):
		var w=value.wager
		if not w is Dictionary or w.size()!=2 or not w.get("mine") is String or not Config.TRAINERS.has(value.get("trainer","")) or not Ledger._integer(w.get("theirs"),0,Config.TRAINERS[value.trainer].team.size()-1): return false
		var plain=value.duplicate(true); plain.erase("wager"); value=plain
	return _is_clear_farm() and value is Dictionary and value.size()==3 and Config.TRAINERS.has(value.get("trainer","")) and Ledger._integer(value.get("index"),0,Config.TRAINERS[value.trainer].team.size()-1) and Ledger._integer(value.get("day"),1,today)
func _valid_trainers_beaten(value: Variant, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty(): return false
	for id in value:
		if not Config.TRAINERS.has(id) or not Ledger._integer(value[id],1,today): return false
	return true
## 斗虫馆 view: the next opponent for each trainer today.
## Story insect gifts the player can still receive at the given site.
## 渔具摊送竿（2026-11-12 开局与玩法解锁，暂定）：开局不给竿，第 2 天起第一次到滨野渔具摊，滨野庄吉送竹竿和 5 个鱼饵（原来开局的那 5 个）。
## 存档 rod_gift 记哪天送的。原件没写竿怎么来；2026-11-13 主管定（避开“来信送竿”）：竿是爷爷寄放在渔具摊的，第 2 天起滨野庄吉聊天提一句（hint.rod），到摊上交给你。
const ROD_GIFT={"npc":"滨野庄吉","day":2,"items":[["rod",1],["bait",5]],
	"text":"可算等到你了。这根竹竿是你爷爷的，那年他说腰不行了、先寄在我这儿，一放就是好些年——我隔一阵上一回油，没让它裂。鱼饵也拿着，竿袋里还夹着他的一页字。水边站稳，浮漂一沉就拉，他从前就这么教我的。"}
## 渔具摊窗口要不要出“和滨野庄吉打招呼”：清透农场、第 2 天起、还没送过（店主在不在由命令再核对）。
func rod_gift_ready() -> bool:
	if ledger==null or not _is_clear_farm(): return false
	var s=_snapshot()
	if s.has("rod_gift"): return false
	var clock=_parse_json(s.get("clock","")) if s.get("clock") is String else null
	return (int(clock.get("state",{}).get("day",1)) if clock is Dictionary else 1)>=int(ROD_GIFT.day)
func npc_gifts_status(site: String) -> Array:
	if ledger==null or not _is_clear_farm(): return []
	var given: Dictionary=_sfield("npc_gifts",{}); var out=[]  # 只读这一项（2026-11-15：原来整份复制存档，开一次商店约 0.5 毫秒）
	for id in Config.NPC_GIFTS:
		if str(Config.NPC_GIFTS[id].site)==site and not given.has(id): out.append({"id":id,"npc":str(Config.NPC_GIFTS[id].npc)})
	return out
func trainers_status() -> Array:
	if ledger==null or not _is_clear_farm(): return []
	var s=_snapshot(); var day=int(s.get("trainer_run",{}).get("day",0)); var out=[]
	var today=int(_domains_for_tick().clock.snapshot().day)
	for id in Config.TRAINERS:
		var run=s.get("trainer_run",{})
		var index=int(run.index) if run.get("trainer","")==id and day==today else 0
		var next=_trainer_rival(id,index)
		out.append({"id":id,"name":Config.TRAINERS[id].name,"title":Config.TRAINERS[id].title,"prize":int(Config.TRAINERS[id].prize),"round":index,"team_size":Config.TRAINERS[id].team.size(),"next_species":next.get("species",""),"next_name":InsectLife.metadata(next.get("species","")).get("name",""),"next_level":int(next.get("level",0)),"prize_paid_today":int(s.get("trainers_beaten",{}).get(id,0))==today,"festival":Config.TRAINERS[id].get("festival",false) or Config.TRAINERS[id].has("trial")})
	return out
## Puddles form on a rain or storm day and stay the next day; four of the spots, by save and day.
func _puddles_today(s: Dictionary, clock, day: int) -> Array:
	# 2026-11-08 起每张户外图都有积水（农场 4 滩、别的图各 2 滩），位置每天随机；农场上开垦过的地不出。
	if not _puddle_day(clock,day): return []
	# 每张图每天最多出这么多滩（农场 4、别的图 2；测试的旧世界农场有 7 个旧积水点，按当天顺序挑 4 个）。
	var by_area={}
	for id in ClearMap.PUDDLE_SPOTS:
		var at=ClearMap.puddle_spot(id)
		if at.x<0: continue
		var area=ClearMap.puddle_area(id)
		if area==World.FARM and s.farm.plots.has(ClearMap.plot_id(Vector2i(int(at.x)/ClearMap.TILE,int(at.y)/ClearMap.TILE))): continue
		if not by_area.has(area): by_area[area]=[]
		by_area[area].append(id)
	var out=[]
	for area in by_area:
		var ids:Array=by_area[area]
		ids.sort_custom(func(a,b): return ("%d|%d|%s" % [ClearMap.spot_seed,day,a]).sha256_text()<("%d|%d|%s" % [ClearMap.spot_seed,day,b]).sha256_text())
		out.append_array(ids.slice(0,int(ClearMap.PUDDLES_PER_MAP.get(area,2))))
	out.sort()
	return out
func _valid_puddle_scoops(value: Variant, s: Dictionary, clock, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=2 or not Ledger._integer(value.get("day"),1,today) or not value.get("used") is Array or value.used.is_empty(): return false
	var seen={}
	for puddle in value.used:
		if not puddle is String or not ClearMap.PUDDLE_SPOTS.has(puddle) or seen.has(puddle): return false
		seen[puddle]=true
	# A scooped puddle may be tilled over later the same day, so only the wet day itself is required.
	return _puddle_day(clock,int(value.day))
func _puddle_day(clock, day: int) -> bool:
	return clock._weather_for(day) in ["rain","storm"] or (day>1 and clock._weather_for(day-1) in ["rain","storm"])
func _puddle_projection(s: Dictionary, clock, day: int) -> Array:
	var scoops=s.get("puddle_scoops",{}); var used=scoops.get("used",[]) if int(scoops.get("day",0))==day else []; var out=[]
	for id in _puddles_today(s,clock,day):
		var at=ClearMap.puddle_spot(id)
		out.append({"id":id,"area":ClearMap.puddle_area(id),"x":at.x,"y":at.y,"available":not id in used})
	return out
## Today's batch: three stones per wild map, chosen by save and day (provisional).
## 今天哪几处（石头、草丛）只随存档、日子和点位表变，记住结果（2026-11-14 卡顿修复：原来每次重建视图各算几十次 sha256）。
var _today_lists := {}
func _today_list(kind: String, identity: String, day: int, spots: Dictionary, build: Callable) -> Array:
	var key="%s|%s|%d|%d" % [kind,identity,day,spots.hash()]
	if not _today_lists.has(key):
		if _today_lists.size()>32: _today_lists.clear()
		_today_lists[key]=build.call()
	return _today_lists[key].duplicate()
func _stones_today(identity: String, day: int) -> Array:
	return _today_list("stones",identity,day,ClearMap.STONE_SPOTS,_stones_build.bind(identity,day))
func _stones_build(identity: String, day: int) -> Array:
	var by_area={}
	for id in ClearMap.STONE_SPOTS:
		var area=ClearMap.stone_area(id)
		if not by_area.has(area): by_area[area]=[]
		by_area[area].append([("%s|stones|%d|%s" % [identity,day,id]).sha256_text(),id])
	var out=[]
	for area in by_area:
		var ranked=by_area[area]; ranked.sort_custom(func(a,b): return a[0]<b[0])
		for i in mini(3,ranked.size()): out.append(ranked[i][1])
	out.sort()
	return out
func _valid_stone_flips(value: Variant, identity: String, today: int) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.size()!=2 or not Ledger._integer(value.get("day"),1,today) or not value.get("used") is Array or value.used.is_empty(): return false
	var allowed=_stones_today(identity,int(value.day)); var seen={}
	for stone in value.used:
		if not stone is String or not stone in allowed or seen.has(stone): return false
		seen[stone]=true
	return true
func _stone_projection(s: Dictionary, day: int) -> Array:
	var flips=s.get("stone_flips",{}); var used=flips.get("used",[]) if int(flips.get("day",0))==day else []; var out=[]
	for id in _stones_today(_save_id,day):
		var at=ClearMap.stone_spot(id)
		out.append({"id":id,"area":ClearMap.stone_area(id),"x":at.x,"y":at.y,"available":not id in used})
	return out
## 温室修复花费（2026-11-15 规则表统一第二轮：在 config/game_rules.json 的 GREENHOUSE_COST）。
static var GREENHOUSE_COST: Dictionary = Config.GREENHOUSE_COST
func _valid_greenhouse(value: Variant, s: Dictionary, today: int) -> bool:
	return _is_clear_farm() and value is Dictionary and value.size()==1 and Ledger._integer(value.get("repaired_day"),1,today) and "greenhouse_key" in _naturalist_unlocks(s)
func greenhouse_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {"available":false}
	var s=_state_ro(); var d=_domains_for_tick()
	if not d.ok: return {"available":false}
	var reason="greenhouse_repaired" if s.has("greenhouse") else "" if "greenhouse_key" in _naturalist_unlocks(s) else "greenhouse_key_required"
	if reason.is_empty():
		var access=_clear_farm_action_guard("repair_greenhouse",{},d.clock,s,d)
		if not access.ok: reason=access.error
	if reason.is_empty():
		var resources=ledger.preview_resources(GREENHOUSE_COST,{})
		if not resources.ok: reason=resources.error
	return {"available":true,"repaired":s.has("greenhouse"),"cost":GREENHOUSE_COST.duplicate(true),"can_commit":reason.is_empty(),"blocked_reason":reason,"rect":[ClearMap.GREENHOUSE_RECT.position.x,ClearMap.GREENHOUSE_RECT.position.y,ClearMap.GREENHOUSE_RECT.size.x,ClearMap.GREENHOUSE_RECT.size.y]}
## 料理信（2026-11-12 开局与玩法解锁，主管定）：第一次收获作物后的第二天松原莉央来信（信编号 matsubara_cooking，村民会话写），
## 灶台与系统信共用首次收获次晨这个事实。已读信和历史做菜次数也保留旧档资格。
const COOKING_LETTER="matsubara_cooking"
func _kitchen_open(s: Dictionary, today: int) -> bool:
	if not _is_clear_farm() or int(s.get("stats",{}).get("cooked",0))>0 or s.get("letters",{}).has(COOKING_LETTER): return true
	var harvest := _first_harvest_day(s)
	if harvest>0 and today>harvest: return true
	# 早期存档可能只保留了自制展品的来源，只有亲手做过的料理算用过灶。
	var dishes: Dictionary=Config.production_readonly().recipes
	return s.get("festival_crafted",{}).keys().any(func(id): return dishes.get(id,{}).get("kind")=="cook")
## 开局农场空无牧棚（2026-12-01 用户：“农场不要畜棚”；原旧牧棚方案调整）：新档开局 barn_repair={"old":true}，
## 在森田木工坊建起牧棚后记成 {"repaired_day":N}；建成前农场东北角为空草地且不可买动物、进牧棚、扩建。旧存档没有这个字段，算已建成。
const BARN_REPAIR_COST={"money":2000,"items":[{"id":"wood","quantity":100,"quality_policy":"lowest_first"},{"id":"stone","quantity":50,"quality_policy":"lowest_first"}]}
func _barn_old(s: Dictionary) -> bool:
	return _is_clear_farm() and s.get("barn_repair",{}) is Dictionary and s.get("barn_repair",{}).get("old",false)==true
func _barn_blocks_walk(s: Dictionary, area: String, pos: Vector2) -> bool:
	return _is_clear_farm() and area==World.FARM and not _barn_old(s) and ClearMap.barn_wall_tile(Vector2i(floori(pos.x/float(ClearMap.TILE)),floori(pos.y/float(ClearMap.TILE))))
func _barn_blocks_plot(s: Dictionary, area: String, tile: Vector2i) -> bool:
	return _is_clear_farm() and area==World.FARM and not _barn_old(s) and ClearMap.barn_tile(tile)
func _barn_site_blocker(s: Dictionary, day: int) -> String:
	var plots: Dictionary=s.get("farm",{}).get("plots",{})
	var machines: Dictionary=s.get("machines",{})
	var trees := _debris_tree_cells(s)
	for y in range(ClearMap.BARN_RECT.position.y, ClearMap.BARN_RECT.end.y):
		for x in range(ClearMap.BARN_RECT.position.x, ClearMap.BARN_RECT.end.x):
			var c := Vector2i(x, y)
			var pid := ClearMap.plot_id(c)
			if plots.has(pid) or machines.has(pid) or trees.has(c) or _is_paved(s, World.FARM, c):
				return "barn_site_blocked"
	var _unused = day
	return ""
func _valid_barn_repair(value: Variant, today: int) -> bool:
	return _is_clear_farm() and value is Dictionary and value.size()==1 and (value.get("old")==true or Ledger._integer(value.get("repaired_day"),1,today))
func barn_repair_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {"available":false}
	var s=_state_ro(); var d=_domains_for_tick()
	if not d.ok: return {"available":false}
	var reason="" if _barn_old(s) else "barn_repaired"
	if reason.is_empty():
		var access=_clear_farm_action_guard("repair_barn",{},d.clock,s,d)
		if not access.ok: reason=access.error
	if reason.is_empty():
		reason=_barn_site_blocker(s,int(d.clock.snapshot().day))
	if reason.is_empty():
		var resources=ledger.preview_resources(BARN_REPAIR_COST,{})
		if not resources.ok: reason=resources.error
	return {"available":true,"repaired":not _barn_old(s),"cost":BARN_REPAIR_COST.duplicate(true),"can_commit":reason.is_empty(),"blocked_reason":reason}
func barn_upgrade_status() -> Dictionary:
	if ledger==null or not _is_clear_farm(): return {"available":false}
	var s=_state_ro(); var d=_domains_for_tick()
	if not d.ok: return {"available":false}
	var capacity=int(d.livestock.capacity())
	if _barn_old(s): return {"available":false}
	var reason="barn_expanded" if capacity>=12 else ""
	if reason.is_empty():
		var access=_clear_farm_action_guard("expand_barn",{},d.clock,s,d)
		if not access.ok: reason=access.error
	if reason.is_empty():
		var resources=ledger.preview_resources(Livestock.EXPANSION_COST,{})
		if not resources.ok: reason=resources.error
	return {"available":true,"capacity":capacity,"cost":Livestock.EXPANSION_COST.duplicate(true),"can_commit":reason.is_empty(),"blocked_reason":reason}

func quote_trade(action: String,args: Dictionary) -> Dictionary:
	if ledger==null: return _fail("no_game")
	if not action in ["buy","sell","ship","animal_buy"]: return _fail("invalid_trade_action")
	var normalized={}
	for key in args:
		if not (key is String or key is StringName): return _fail("invalid_trade_args")
		normalized[str(key)]=args[key]
	if not Ledger._json_safe(normalized) or not Ledger._keys(normalized,_new_action_schema(action)): return _fail("invalid_trade_args")
	# 报价只读这几项（2026-11-15 买卖卡顿修复：原来整份复制存档，每件约 0.35 毫秒）。
	# 2026-11-15 存档越大越慢：只读取用，不再逐件复制出货清单（_plan_trade 改它之前自己先复制）。
	var ro=_state_ro()
	var s={"active_fish":str(ro.get("active_fish","")),"active_battle":str(ro.get("active_battle","")),"shipping_manifest":ro.get("shipping_manifest",{}),"migration":ro.get("migration",{})}
	if s.active_fish!="" or s.active_battle!="": return _fail("session_active")
	# 2026-11-13 卡顿修复：出货箱、商店出售列表每件物品各报一次价，原来每次都整份重建各域、把账本转成文本再读回（每件约 45 毫秒，
	# 背包 30 件开一次窗口一秒多）。现在借用这一版账本已经建好的域。
	# 2026-11-15：报价的演算（_plan_trade）只读这些域、算出候选，不改域本身，报价前后不再各算一遍各域内容指纹（每件约 2 毫秒）；
	# “报价不改域”由 test_clear_farm_trade_cost 逐家店、出货箱、买动物核对。
	var d=_domains_for_tick()
	if not d.ok: return d
	# 同一版账本、同样的累计秒数、人在同一处时同一件的报价不变（2026-11-15 剩下的卡顿：窗口开着时点货、加减数量、翻面
	# 要整窗重算，背包 30 件的出售报价约 7 毫秒）。交出去的是复制的。
	var memo_key=[ledger.get_instance_id(),_elapsed,_area,player_position]
	if _quote_memo.get("key")!=memo_key: _quote_memo={"key":memo_key,"map":{}}
	var item_key=[action,normalized]
	if _quote_memo.map.has(item_key): return _quote_memo.map[item_key].duplicate(true)
	var planned_result=_quote_trade_with(d,s,action,normalized)
	_quote_memo.map[item_key]=planned_result.duplicate(true)
	return planned_result
## 报价的共用部分（2026-11-15 买卖卡顿修复）：同一份账本、同样的累计秒数下（窗口开着时间停着），有效时钟查不查得过、经济上下文、
## 核心上下文、各家店主在不在，对每件货都一样；开一次窗口逐件报价时只算一次（原来每件都把时钟转文本读回再推进一遍，约 0.15 毫秒）。
## 账本换了或累计秒数变了就重算。只给报价用，命令照旧现算。
var _quote_shared := {}
var _quote_memo := {}
func _quote_shared_for(d: Dictionary) -> Dictionary:
	var key=[ledger.get_instance_id(),_elapsed]
	if _quote_shared.get("key")==key: return _quote_shared
	var clock_check={"ok":true}
	if _elapsed>0:
		var effective=Clock.new(); clock_check=effective.load_json(d.clock.to_json())
		if clock_check.ok: clock_check=effective.advance_real(minf(_elapsed,86400.0))
		if clock_check.ok and not effective.snapshot().pending.is_empty(): clock_check=_fail("day_end_pending")
	if clock_check.ok and not d.clock.snapshot().pending.is_empty(): clock_check=_fail("day_end_pending")
	_quote_shared={"key":key,"clock":clock_check,"economy":_economy_context(d.clock),"core":_context(d),"keepers":{}}
	return _quote_shared
func _quote_trade_with(d: Dictionary, s: Dictionary, action: String, normalized: Dictionary) -> Dictionary:
	var shared=_quote_shared_for(d)
	if not shared.clock.ok: return shared.clock.duplicate(true)
	# 账本计数、背包只读取用（2026-11-15：resource_snapshot() 每次整份复制背包，逐件报价时每件两遍）。
	var counters=ledger.counters()
	var sequence=int(counters.committed_seq)+1
	var planned=_plan_trade(d,s,"quote:%d" % sequence,action,normalized,shared)
	if not planned.ok: return planned
	var resources={"revision":counters.revision}
	planned.cost=_family_costs(planned.cost,ledger.slots_ref())
	# 能不能提交：和命令实际提交（白天轻量记账）同一套试算，不改账本（2026-11-15 买卖卡顿修复：原来复制整个账本、整份校验并编码
	# 全部存档查上限，每件约 11 毫秒；实际提交早就把上限留到写盘前查了）。
	var checked=ledger.check_sequence_light(int(resources.revision),sequence,planned.cost,planned.reward)
	if checked.ok and int(checked.money)>Economy.Rules.LIMIT-int(planned.commerce.pending): checked=_fail("wallet_pending_overflow")
	var quote=planned.quote.duplicate(true)
	quote.merge({"ok":true,"action":action,"cost":planned.cost.duplicate(true),"reward":planned.reward.duplicate(true),"can_commit":checked.ok,"commit_error":checked.get("error","")},true)
	return quote
## shared：报价时传 _quote_shared_for 的共用部分；命令不传，照旧现算。
func _plan_trade(d: Dictionary,s: Dictionary,op: String,action: String,args: Dictionary,shared: Dictionary = {}) -> Dictionary:
	if action=="animal_buy": return _plan_animal_purchase(d,args,shared)
	var quantity=args.get("quantity",1)
	if not Ledger._integer(quantity,1,1000000): return _fail("invalid_quantity")
	# 报价（shared 不空）只读商店域、不复制（2026-11-15）；命令照旧复制。
	var cost={}; var reward={}; var commerce=d.commerce.snapshot() if shared.is_empty() else _domain_state_ref(d.commerce); var manifest=s.shipping_manifest.duplicate(true); var quote={}
	var context=shared.economy.duplicate(true) if not shared.is_empty() else _economy_context(d.clock)
	if action=="buy":
		var offer=args.get("offer_id","")
		if not offer is String: return _fail("invalid_offer")
		var shop=Economy.offer_shop(offer)  # 原来每次深拷贝 570 条报价再逐条找（约 2 毫秒，2026-11-15）
		context.nearby_shop=shop if _site_near(shop) else ""
		quote=Economy.quote_purchase(offer,quantity,context)
		if not quote.ok: return quote
		if not _trade_keeper(shared,shop,d): return _fail("shop_keeper_away")
		cost={"money":quote.total}; reward={"items":[{"id":quote.item,"quantity":int(quantity),"quality":0}]}
		quote.total_price=quote.total
	else:
		var item=args.get("item_id",""); var quality=args.get("quality",0)
		if not item is String or not Ledger._integer(quality,0,3): return _fail("invalid_item_request")
		var request={"action":action,"item":item,"quantity":int(quantity),"quality":int(quality)}
		if action=="sell":
			var shop=args.get("shop_id","")
			context.nearby_shop=shop if shop is String and _site_near(shop) else ""
			quote=Economy.quote_sale(shop,item,quality,quantity,context)
			if not quote.ok: return quote
			if not _trade_keeper(shared,shop,d): return _fail("shop_keeper_away")
			request["shop"]=shop; quote.total_price=quote.total
			quote.zero_proceeds=int(quote.total)==0
			quote.warnings=["zero_sale_proceeds"] if quote.zero_proceeds else []
		else:
			if not _site_near("shipping_bin"): return _fail("shipping_location_required")
			quote=Economy.quote_price(item,quality,quantity)
			if not quote.ok: return quote
			quote.unit_price=quote.shipping_unit; quote.total_price=quote.shipping_total; quote.payment="next_day"
			var added=Economy.add_line(manifest,item,int(quality),int(quantity))
			if not added.ok: return added
			manifest=added.candidate
		var core_context=shared.core.duplicate(true) if not shared.is_empty() else _context(d); core_context.minute=context.minute
		var planned=d.commerce.plan(op,request,core_context)
		if not planned.ok: return planned
		cost=planned.cost; reward=planned.reward; commerce=planned.candidate
		if not Economy.valid_manifest(manifest,commerce,s.migration): return _fail("invalid_shipping_manifest")
	return {"ok":true,"cost":cost,"reward":reward,"commerce":commerce,"manifest":manifest,"quote":quote}
## 报价时店主在不在按账本和累计秒数记住（见 _quote_shared_for）；命令（shared 为空）照旧现算。
func _trade_keeper(shared: Dictionary, shop: String, d: Dictionary) -> bool:
	if shared.is_empty(): return _keeper_here(shop,d.village,d.clock,d.social)
	if not shared.keepers.has(shop): shared.keepers[shop]=_keeper_here(shop,d.village,d.clock,d.social)
	return bool(shared.keepers[shop])
func _plan_animal_purchase(d: Dictionary,args: Dictionary,shared: Dictionary = {}) -> Dictionary:
	var species=args.get("species","")
	if not species is String: return _fail("invalid_species")
	var context=shared.economy.duplicate(true) if not shared.is_empty() else _economy_context(d.clock)
	context.nearby_shop="suhe_ranch" if _site_near("suhe_ranch") else ""
	var access=Economy.shop_access("suhe_ranch",context)
	if not access.ok: return access
	if not _trade_keeper(shared,"suhe_ranch",d): return _fail("shop_keeper_away")
	if _barn_old({"barn_repair":_sfield("barn_repair",{})}): return _fail("barn_not_repaired")  # 只读这一项，不整份复制存档（2026-11-15）
	var planned=d.livestock.plan({"action":"buy","species":species},int(d.clock.snapshot().day),_livestock_minute(d),_livestock_weather(d),_ranch_mods(d))
	if not planned.ok: return planned
	planned["commerce"]=d.commerce.snapshot()
	planned["quote"]={"species":species,"shop":"suhe_ranch","quantity":1,"unit_price":int(planned.cost.money),"total_price":int(planned.cost.money)}
	return planned
static func _festival(calendar: Dictionary) -> bool:
	# Four unconditional source festivals. Locked summer8 fireflies are NOT invented.
	return int(calendar.day)==int({"spring":13,"summer":20,"autumn":16,"winter":25}[calendar.season])
func _economy_context(clock) -> Dictionary:
	var calendar=clock.calendar()
	return {"minute":int(floor(_village_precise_minute(clock))),"season":calendar.season,"festival":_festival(calendar),"unlocks":_shop_unlocks() if _is_clear_farm() and ledger!=null else [],"village_discount":_village_discount(),"nearby_shop":"","weekday":Economy.Rules.WEEKDAYS[int(calendar.weekday)],"market_chapter_complete":_is_clear_farm() and ledger!=null and _sfield("chronicle",{}).has("weather")}
# The clear farm places its own placeholder sites; other maps keep the test-farm signs.
## 交互点表（只读，调用方不能改；2026-11-13 卡顿修复：原来每次都深拷贝整张表，界面数据重建、找出货箱、商店视图各拷一遍）。
var _sites_ro := {}
static var _insect_tuning_ro := {}
## 博物馆总件数（鱼和虫的名单运行中不变，2026-11-14 卡顿修复：原来每次重建视图都把整份虫种表深拷贝一遍再数）。
static var _museum_total_n := -1
func _museum_total() -> int:
	if _museum_total_n<0: _museum_total_n=Museum.total(FarmFishing.MAP_IDS,InsectLife.species().keys())
	return _museum_total_n
func _interaction_sites() -> Dictionary:
	if not _is_clear_farm(): return Config.interaction_sites()
	if _sites_ro.is_empty(): _sites_ro=ClearMap.sites()
	return _sites_ro
## 店主在不在柜台（用户 2026-11-06：营业时间店主站在店铺室内的柜台后面，不在就买不了，和星露谷一样）。
## 店主按日程走：休息日、午饭、关门后不在；渔具摊坏天气不出摊；早市只有周六。出货箱这类没有店主的算在。
## context：调用方已算好的村民时间上下文（同一帧里逐家店查时共用，2026-11-14 卡顿修复：原来每家店各算一遍约 0.35 毫秒）；
## 只能是用实时村民缓存（_live_village_cache）的时钟、社交算出来的。
func _keeper_here(shop: String, village=null, clock=null, social=null, context: Dictionary = {}) -> bool:
	if not _is_clear_farm() or ledger==null or Village.config().get("shops",{}).get(shop)==null: return true
	if village==null:
		if _live_village_cache.is_empty() or _live_village_ledger_id!=ledger.get_instance_id(): live_characters()
		if _live_village_cache.is_empty(): return false
		village=_live_village_cache.village; clock=_live_village_cache.clock; social=_live_village_cache.social
	return village.keeper_present(shop,context if not context.is_empty() else _village_context(clock,social,true))
func _guard_keeper(shop: String, d: Dictionary) -> bool:
	if d.get("village")!=null and d.get("clock")!=null and d.get("social")!=null: return _keeper_here(shop,d.village,d.clock,d.social)
	return _keeper_here(shop)
## 牧场心愿（原件苏禾，2026-11-11 起田所澄江提）：谁提、要她几心。
const RANCH_WISH_NPC="npc.tadokoro_sumie"
const RANCH_WISH_HEARTS={"feeder":6,"love":8}
## 要在店里办的事（不是买卖）对应哪家店，店主不在就办不了。
const SHOP_ACTIONS={"upgrade_house":"azhu_workshop","expand_barn":"azhu_workshop","repair_barn":"azhu_workshop","repair_greenhouse":"azhu_workshop","decor_buy":"azhu_workshop",
	"backpack_upgrade":"mira_grocery","insect_bag_buy":"ahu_insect_shop","insect_cage_buy":"ahu_insect_shop","pet_adopt":"suhe_ranch","sheep_unlock":"suhe_ranch","ranch_wish":"suhe_ranch","pet_toy_buy":"suhe_ranch",
	"upgrade_tool":"laotie_blacksmith","fish_book_claim":"laozhou_fishing"}
func _site_near(id: String) -> bool:
	var sites=_interaction_sites()
	if not sites.has(id): return false
	if _is_clear_farm() and str(sites[id].get("area","farm"))!=_area: return false
	var site=sites[id]
	return player_position.distance_to(Vector2(site.position[0],site.position[1]))<=float(site.reach)
static func _parse_json(raw: String) -> Variant:
	var parser=JSON.new()
	return parser.data if parser.parse(raw)==OK else null

func _village_precise_minute(clock) -> float:
	var current=clock.snapshot(); var interval=float(Clock.SPEEDS[Clock.defaults().speed])
	var fraction=float(current.remainder)+_elapsed
	# At/over a tick the normal clock path must publish first. If publication
	# failed, hold its old position rather than consume rolled-back time visually.
	if fraction>=interval-0.00000001: fraction=float(current.remainder)
	return clampf(float(current.minute)+fraction*10.0/interval,0,1559)
## 村民这一刻在哪（2026-11-07：runtime/villagers.gd 按日程和路线算各人所在的图和位置，时刻带小数，走路平滑）。
func _characters_projection(village,clock,social) -> Dictionary:
	return village.view(_village_context(clock,social,true))
## 村民让路（2026-11-16，用户：“NPC 是没有碰撞体积的吗？都重叠到一起了，直接从他身上穿过去了”）：主角所在这张图上走着的人
## 遇到主角、别人先停、再绕，实在过不去才穿过（runtime/villager_traffic.gd）。只在内存里，不进存档。
var _traffic = Traffic.new()
func live_characters() -> Array:
	if ledger==null: return []
	if _live_village_ledger_id!=ledger.get_instance_id() or _live_village_cache.is_empty():
		_traffic.reset()
		var s=_snapshot(); var clock=Clock.new(); var social=Social.new(); var village=Village.new()
		if not clock.load_json(s.clock).ok or not social.configure(Config.social()).ok or not social.restore(s.social,int(clock.snapshot().day),HeartEvents.can_defer).ok: return []
		if not village.configure(Config.village()).ok or not village.restore(s.village,_village_context(clock,social)).ok: return []
		_live_village_ledger_id=ledger.get_instance_id(); var capture=Capture.new()
		if not capture.restore(s.capture).ok: return []
		_live_village_cache={"clock":clock,"social":social,"village":village,"capture":capture}
	if _live_social_ledger != ledger:
		_live_social_context=_village_social_context(_live_village_cache.social)
		_live_social_ledger=ledger
	var vctx=_village_context(_live_village_cache.clock,_live_village_cache.social,true,_live_social_context)
	var village=_live_village_cache.village
	var result=village.view(vctx)
	if not result.ok: return []
	return _live_rows(result.characters,village,vctx)

## 日程投影之上叠加坐椅躺床、让路（2026-11-17：view() 的完整重建和每刻轻量两路原来直接用日程投影，读档后第一次取视图村民没坐上椅子，
## 和之后走缓存的 live_characters() 不一致；三路都走这里）。
func _live_rows(projected: Array, village, vctx: Dictionary) -> Array:
	var rows=_seat_villagers(projected)
	if not _is_clear_farm() or not TileMaps.has(_area): return rows
	var vc=village._ctx(vctx)
	return _traffic.apply(rows,_area,player_position,float(vctx.minute),func(id,m): return village._locate(id,vc,m),Callable())

## 村民坐到椅凳上（2026-11-16 用户：为什么她不是坐在凳子上；椅凳是单独的物件，能拉出来坐上去）：
## 日程里该坐着的村民（stance 是 sit），日程的点旁边 SEAT_BIND_RADIUS 以内有座位（Seats：地图上按图认出的椅子、拆分表里的椅凳、
## 自家的家具）就占那个座：加 seat {id, pos, face, movable}，朝向跟座位；座位被别人占着（主角先坐了）就站在点上不坐。
## 不坐了、走开了就空出座位。占座表不存档，读档后按日程重新占。
const SEAT_BIND_RADIUS := 22.0
var _npc_seat_near := {}  # "图|x,y" → 座位编号（"" 是旁边没有座位）；地图上的座位不变，自家的不记
## 村民睡哪张床（2026-11-16 用户：坐卧照星露谷，夜里村民回自己房间躺在床上睡，被子盖着；docs/gameplay/坐卧做法_对照星露谷.md）：
## 原件只写了每人睡在自己卧室的“床边·<名字>”，没写哪张床——暂定按常理：同一间卧室里把床边点和床位（座位表里躺的座位，
## 双人床两个位子）按离得近的两两配上，近的先配；床比人少的那几位配不上，照旧站在床边（缺床的卧室写在文档里，等地图会话补床）。
## 结果按卧室缓存：{床边点的 location_id: 床位编号}。
var _bed_plan := {}
func bed_plan(area: String) -> Dictionary:
	if _bed_plan.has(area): return _bed_plan[area]
	var plan := {}
	var pairs := []
	if TileMaps.has(area):
		var points: Dictionary = TileMaps.facts(area).get("points",{})
		var beds: Array = seats(area).filter(func(x): return str(x.pose)=="lie")
		for name in points:
			if not str(name).begins_with("床边·"): continue
			for b in beds: pairs.append([(points[name] as Vector2).distance_to(b.pos as Vector2),"%s/%s" % [area,name],str(b.id)])
	pairs.sort_custom(func(a, b): return float(a[0])<float(b[0]) or (float(a[0])==float(b[0]) and str(a[1])<str(b[1])))
	var used := {}
	for p in pairs:
		if plan.has(p[1]) or used.has(p[2]): continue
		plan[p[1]] = p[2]
		used[p[2]] = true
	_bed_plan[area] = plan
	return plan

func _villager_requested_seat(c: Dictionary) -> String:
	var area := str(c.get("area",""))
	var place := str(c.get("location_id",""))
	if c.get("asleep",false) and not c.get("walking",false) and place.get_slice("/",1).begins_with("床边·"):
		return str(bed_plan(area).get(place,""))
	if str(c.get("stance",""))!="sit": return ""
	var pos := Vector2(float(c.position[0]),float(c.position[1]))
	var key := "%s|%d,%d" % [area,int(pos.x),int(pos.y)]
	var seat_id := str(_npc_seat_near.get(key,"?"))
	if seat_id=="?":
		var available := seats(area)
		var seat := Seats.near(available,pos,SEAT_BIND_RADIUS)
		# 餐凳的日程点在凳脚前的地板上；按坐面距离会把前排客人绑到下一排。
		if area == "room_restaurant":
			for stool in available:
				var approach: Vector2 = stool.foot + Vector2(0, 8)
				if stool.face == "up" and Vector2i((approach / 16.0).floor()) == Vector2i((pos / 16.0).floor()):
					seat = stool
					break
		seat_id = str(seat.get("id",""))
		if not area in ["home",HomeLayout.UPSTAIRS]: _npc_seat_near[key] = seat_id
	return seat_id

func _seat_villagers(chars: Array) -> Array:
	# 同一刻换人坐时先释放离座者，避免第一次投影仍挡座、再读一次才坐下。
	var requested := {}
	for c in chars:
		var id := _villager_requested_seat(c)
		if id!="": requested[str(c.id)] = id
	for who in _seated.keys():
		if who!="player" and not who.begins_with("demo.") and _seated[who].get("requested_id",_seated[who].id)!=requested.get(who,""):
			_seated.erase(who)
	var sitting := {}
	var waiting := []
	var out := chars
	for i in chars.size():
		var c: Dictionary = chars[i]
		# 在汤屋浴池一侧的村民裹浴巾（2026-11-16，同主角：只看在更衣室那道门的哪一侧）
		var wear := World.outfit_in(str(c.get("area","")))
		if wear!="":
			if out==chars: out = chars.duplicate()
			c = c.duplicate()
			c["outfit"] = wear
			out[i] = c
		# 睡觉：到了自己的床边，躺到配给他的床位上（配不上床的照旧站着）
		if bool(c.get("asleep",false)) and not bool(c.get("walking",false)) and str(c.get("location_id","")).get_slice("/",1).begins_with("床边·"):
			var bed_id := str(requested.get(str(c.id),""))
			var who := str(c.id)
			if bed_id!="" and (who_sits(bed_id)=="" or who_sits(bed_id)==who) and take_seat(who,bed_id).get("ok",false):
				if out==chars: out = chars.duplicate()
				c = c.duplicate()
				out[i] = c
				sitting[who] = true
				var bed := _seat_by_id(bed_id)
				c["stance"] = "lie"
				c["face"] = str(_seated[who].face)
				c["seat"] = {"id":bed_id,"pos":[(bed.pos as Vector2).x,(bed.pos as Vector2).y],"face":str(_seated[who].face),"movable":false,"pose":"lie","foot":[(bed.foot as Vector2).x,(bed.foot as Vector2).y]}
			continue
		if str(c.get("stance",""))!="sit": continue
		var seat_id := str(requested.get(str(c.id),""))
		if seat_id=="": continue
		var area := str(c.get("area",""))  # 11-19 两个分支合并时丢了这两行（座位就近重绑要用），补回
		var pos := Vector2(float(c.position[0]),float(c.position[1]))
		var who := str(c.id)
		if out==chars: out = chars.duplicate()
		c = c.duplicate()
		out[i] = c
		if _seated.has(who):
			var cur_sid := str(_seated[who].id)
			var cur_seat := _seat_by_id(cur_sid)
			if str(cur_seat.get("area",""))==area and str(cur_seat.get("pose",""))!="lie" and (cur_seat.pos as Vector2).distance_to(pos)<=48.0:
				seat_id = cur_sid
		var sitter := who_sits(seat_id)
		if sitter!="" and sitter!=who:
			var alt_id := ""
			var alt_d := 48.0
			for st in seats(area):
				if str(st.get("pose",""))=="lie": continue
				var st_id := str(st.get("id",""))
				if who_sits(st_id)!="": continue
				var d := (st.pos as Vector2).distance_to(pos)
				if d<=alt_d:
					alt_d = d
					alt_id = st_id
			if alt_id=="":
				c["stance"] = ""  # 附近座位都有人了：站在旁边
				if area == _area: waiting.append(i)
				continue
			seat_id = alt_id
			sitter = ""
		if sitter=="" and not take_seat(who,seat_id,str(c.get("face",""))).get("ok",false): continue
		if area == "room_restaurant":
			_seated[who]["requested_id"] = requested[who]
		sitting[who] = true
		var seat := _seat_by_id(seat_id)
		c["face"] = str(_seated[who].face)
		c["seat"] = {"id":seat_id,"pos":[(seat.pos as Vector2).x,(seat.pos as Vector2).y],"face":str(_seated[who].face),"movable":Seats.movable(seat),"pose":str(seat.pose)}
	for who in _seated.keys():
		if who!="player" and not who.begins_with("demo.") and not sitting.has(who): _seated.erase(who)  # demo.：录像、测试里摆的演示人物，自己管坐下起身
	if not waiting.is_empty(): _space_seat_queue(out, waiting)
	return out

## 餐馆先分散到门边、墙边和结伴站点，其余候座者沿用相邻可达空格。
func _space_seat_queue(rows: Array, waiting: Array) -> void:
	var occupied := {}
	for i in rows.size():
		var row: Dictionary = rows[i]
		if row.area != _area or not row.visible or i in waiting: continue
		var pos := Vector2(row.position[0], row.position[1])
		if row.has("seat"):
			pos.x = float(row.seat.pos[0])
		occupied[Vector2i((pos / 16.0).floor())] = true
	var spots: Array = Traffic.Idle.rules().get("seat_waiting_spots", {}).get(_area, [])
	if not spots.is_empty():
		occupied[Vector2i((player_position / 16.0).floor())] = true
		waiting = _place_waiting_guests(rows, waiting, occupied, spots)
	for i in waiting:
		var row: Dictionary = rows[i]
		var origin := Vector2(row.position[0], row.position[1])
		var cell := Vector2i((origin / 16.0).floor())
		if occupied.has(cell):
			for slot in range(1, 49):
				var pos := Village.Routes.slot(_area, origin, slot)
				var candidate := Vector2i((pos / 16.0).floor())
				if occupied.has(candidate) or candidate == Vector2i((player_position / 16.0).floor()): continue
				row.position = [pos.x, pos.y]
				row["waiting_for_seat"] = true
				cell = candidate
				break
		occupied[cell] = true

func _place_waiting_guests(rows: Array, waiting: Array, occupied: Dictionary, spots: Array) -> Array:
	var free := {}
	for spot in spots:
		var cell := Vector2i(spot[0], spot[1])
		var pos := (Vector2(cell) + Vector2(0.5, 0.5)) * 16.0
		if not occupied.has(cell) and Village.Routes.walkable(_area, pos):
			free[pos] = spot[2]
	# 先留住还在候座的人，再安排刚来的客人，避免增减一人就换遍全厅的位置。
	var remaining := waiting.filter(func(i): return rows[i].visible)
	for keep in [true, false]:
		for i in remaining.duplicate():
			var row: Dictionary = rows[i]
			var origin := Vector2(row.position[0], row.position[1])
			for pos: Vector2 in free.keys():
				if keep and (_traffic._area != _area or _traffic.positions.get(row.id, Vector2.INF) != pos): continue
				if not Village.Routes.route(_area, origin, _area, pos).ok: continue
				row.position = [pos.x, pos.y]
				row.face = free[pos]
				row["waiting_for_seat"] = true
				occupied[Vector2i((pos / 16.0).floor())] = true
				remaining.erase(i)
				free.erase(pos)
				break
	return remaining

## 作物选择只取决于季节和背包，按这两样缓存（2026-11-07 卡顿修复）。
var _crop_choices_cache={}
func _crop_choices(season: String,slots: Array) -> Array:
	var key=season+"|"+Ledger._encode(slots)
	if _crop_choices_cache.get("key","")!=key: _crop_choices_cache={"key":key,"choices":_crop_choices_build(season,slots)}
	return _crop_choices_cache.choices.duplicate(true)
static var _crop_mutation := {}
static var _crop_mutation_key := []
func _crop_choices_build(season: String,slots: Array) -> Array:
	# 2026-11-09 卡顿修复：作物、肥料、物品表只取一次（原来每种作物的变异信息都要各深拷贝一遍，作物多了就慢）。
	# 2026-11-15 买卖卡顿修复：背包一变就要重建，作物表、作物资料、物品表改只读取用（只读不改，原来每次各深拷贝一遍，约 1.5 毫秒）。
	var choices=[]; var crops=Economy.crops_readonly(); var metadata=Economy.metadata_readonly(); var fertilizer_table=Config.fertilizers(); var item_table=Economy.items_readonly()
	# 每种作物不施肥时的变异说明只和作物、物品表、是不是清透农场有关，记住（2026-11-15，原来每次每种作物都现算一遍）。
	var mutation_key=[_is_clear_farm(),item_table.size(),crops.size()]
	if _crop_mutation_key!=mutation_key: _crop_mutation_key=mutation_key; _crop_mutation={}
	for id in crops:
		var crop=crops[id]; var source=metadata[id]; var owned=[0,0,0,0]
		if not _crop_mutation.has(id): _crop_mutation[id]=_mutation_info(id,"none",crops,fertilizer_table,item_table)
		for slot in slots:
			if slot.id==crop.seed_item: owned[int(slot.quality)]+=int(slot.quantity)
		choices.append({"crop_id":id,"name":source.name,"seed_item":crop.seed_item,"content_id":source.content_id,"seed_content_id":source.seed_content_id,"owned_by_quality":owned,"quantity":owned[0]+owned[1]+owned[2]+owned[3],"usable_quantity":owned[0],"in_season":season in crop.seasons,"available":season in crop.seasons and owned[0]>0,"seasons":crop.seasons.duplicate(),"maturity_days":source.maturity_days,"regrowth_days":source.regrowth_days,"stage_intervals_provisional":true,"yield_provisional":true,"mutation_status":source.mutation_status,"mutation":_crop_mutation[id].duplicate(true)})
	return choices
## 农场的喂食选项：背包里能喂的食物，按物品与品质分组，写明加哪几项、各几点。
func _feed_choices(slots: Array) -> Array:
	var choices=[]; var grouped={}
	for slot in slots:
		var profile=Config.feed_profile(str(slot.id),int(slot.quality))
		if profile.is_empty(): continue
		var key=str(slot.id)+":"+str(int(slot.quality))
		if grouped.has(key):
			choices[int(grouped[key])].quantity+=int(slot.quantity)
			continue
		grouped[key]=choices.size()
		choices.append({"item_id":str(slot.id),"name":Config.item_name(slot.id),"quality":int(slot.quality),"quantity":int(slot.quantity),"class":profile["class"],"points":profile.points,"variant":profile.variant,"affection":int(profile.affection)})
	return choices
func _insect_food_choices(slots: Array) -> Array:
	var choices=[]; var foods=Config.insect_foods(); var grouped={}
	for slot in slots:
		if not foods.has(slot.id): continue
		var key=slot.id+":"+str(int(slot.quality))
		if grouped.has(key):
			choices[int(grouped[key])].quantity+=int(slot.quantity)
			continue
		var food=foods[slot.id]; var metadata=Economy.item_metadata(slot.id)
		grouped[key]=choices.size()
		choices.append({"item_id":slot.id,"name":Config.item_name(slot.id),"content_id":metadata.get("content_id"),"quality":int(slot.quality),"quantity":int(slot.quantity),"affection":food.affection,"training":food.training.duplicate(true),"provisional_effects":true})
	return choices
## 睡前结算的出货明细按种田、采集、钓鱼、矿物、畜牧、其他分组（参考星露谷，分组暂定）。
const SHIPPING_GROUPS={"crop":"种田","crop_variant":"种田","fruit":"种田","seed":"种田","sapling":"种田","forage":"采集","material":"采集","fish":"钓鱼","mineral":"矿物","animal_product":"畜牧"}
func _day_report_view(report: Variant) -> Variant:
	# 取界面数据时 report 可能是账本里的那一份（只读，见 _state_ro），交出去的一律是复制的。
	if not report is Dictionary or not report.has("shipped"): return report.duplicate(true) if report is Dictionary or report is Array else report
	var out=report.duplicate(true)
	# 昨晚没长的果树换成名字（桃树苗 → 桃树），界面在结算里提一句（2026-11-15）。
	if out.has("orchard_blocked"):
		var table=Config.orchard()
		out["orchard_blocked_names"]=out.orchard_blocked.map(func(sp): return str(Config.item_name(str(table.get(str(sp),{}).get("sapling","")),str(sp))).trim_suffix("苗"))
	for line in out.shipped:
		line.name=str(Config.item_name(line.item_id, line.item_id))
		line.group="矿物" if str(line.item_id).ends_with("_ore") or line.item_id in ["stone","coal"] else SHIPPING_GROUPS.get(str(Economy.item_metadata(line.item_id).get("category","")),"其他")
	return out
func _shipping_view(s: Dictionary) -> Dictionary:
	var lines=s.shipping_manifest.lines.duplicate(true)
	for line in lines:
		line.name=Config.item_name(line.item_id); line.content_id=Economy.item_metadata(line.item_id).get("content_id")
	return {"pending":int(s.commerce.pending),"shipped_total":int(s.commerce.shipped_total),"lines":lines,"legacy_pending":int(s.shipping_manifest.legacy_pending),"position":_interaction_sites().shipping_bin.position,"available":_site_near("shipping_bin"),"withdrawal_allowed":false,"settlement":"next_day","fee_order":"pre_settlement_wallet_then_shipping_income"}
## 商店视图（2026-11-12 卡顿排查）：原来每次取视图都把 570 条报价从头算一遍（每次深拷贝报价表和每件物品资料），
## 约 14 毫秒，占一次视图的四成，每过游戏内 10 分钟界面重取一次视图，整个游戏顿一下。现在：
## ①每件商品不变的部分（编号、名字、图、价格、季节、解锁条件）全局只准备一次；
## ②报价结果只随“季节、节日、解锁、折扣、星期、这家店开没开”变，不随分钟变，按这些缓存（换天、换季、开关门才重算）；
## ③每次只补上会变的两样：能不能买（站在店前、钱够不够）和店有没有开。
static var _merchant_rows := {}
var _merchant_quotes := {}
func _merchant_static_rows() -> Dictionary:
	if _merchant_rows.is_empty():
		var rows := {}
		for offer in Economy.offers():
			var metadata=Economy.item_metadata(offer.item)
			if not rows.has(offer.shop): rows[offer.shop]=[]
			rows[offer.shop].append({"offer_id":offer.reference_id,"item_id":offer.item,"name":offer.name,"content_id":metadata.get("content_id"),"price":int(offer.price),"seasons":offer.seasons.duplicate(),"required_unlocks":offer.required_unlocks.duplicate(),"quote_required":true})
		_merchant_rows=rows
	return _merchant_rows
## 只取界面数据里商店那一项（2026-11-15 剩下的卡顿）：账本没换时进店只有“人在不在柜台旁”会变，和 view() 走缓存那条路
## 算的一样（先确保实时村民缓存是这一版账本的，再按此刻位置算），不用整份取界面数据（第 278 天的存档约 16 毫秒）。
func merchants_view() -> Array:
	if ledger==null: return []
	if _live_village_cache.is_empty() or _live_village_ledger_id!=ledger.get_instance_id(): live_characters()
	return _merchant_view(_live_village_cache.clock)
func _merchant_view(clock) -> Array:
	var merchants=[]; var shops=Economy.shops(); var sites=_interaction_sites(); var context=_economy_context(clock); var wallet=int(ledger.resource_snapshot().money)
	var static_rows=_merchant_static_rows()
	var keeper_context={}
	for id in shops:
		if _is_clear_farm() and not sites.has(id): continue
		var shop=shops[id]; var nearby=_site_near(id); var trusted=context.duplicate(true); trusted.nearby_shop=id
		var access=Economy.shop_access(id,trusted)
		if access.ok and _is_clear_farm() and keeper_context.is_empty() and Village.config().get("shops",{}).get(id)!=null:
			if _live_village_cache.is_empty() or _live_village_ledger_id!=ledger.get_instance_id(): live_characters()
			if not _live_village_cache.is_empty(): keeper_context=_village_context(_live_village_cache.clock,_live_village_cache.social,true)
		if access.ok and not _keeper_here(id,null,null,null,keeper_context): access={"ok":false,"error":"shop_keeper_away"}
		var merchant={"id":id,"name":sites[id].name if sites.has(id) else "周六早市","position":sites[id].position.duplicate() if sites.has(id) else null,"open_minute":int(shop.open),"close_minute":int(shop.close),"open":not context.festival and context.minute>=shop.open and context.minute<shop.close,"nearby":nearby,"available":access.ok and nearby,"locked_reason":access.get("error",""),"accepts_categories":shop.accepts_categories.duplicate(),"accepts_items":shop.accepts_items.duplicate(),"offers":[],"next_open_condition":"完成天时篇后，每周六08:00–14:00；节日休息" if id=="saturday_market" else "非节日 %02d:%02d–%02d:%02d" % [int(shop.open)/60,int(shop.open)%60,int(shop.close)/60,int(shop.close)%60]}
		if access.get("error","")=="shop_keeper_away": merchant.open=false; merchant.keeper_away=true
		# 系统-17（2026-11-15）：店铺的休息日（村民资料 shops 的 closed_weekdays，暂定）那天窗口写“今天休息”，不写“店主不在柜台”。
		if merchant.get("keeper_away",false) and ["monday","tuesday","wednesday","thursday","friday","saturday","sunday"].find(str(context.weekday)) in Village.config().get("shops",{}).get(id,{}).get("closed_weekdays",[]).map(func(w): return int(w)): merchant.rest_day=true
		var stall: Dictionary = Village.config().shops.get(id,{})
		merchant.weather_closed = stall.get("weather_closed",false) and not clock.snapshot().weather in stall.get("open_weather",[])
		var rows: Array=static_rows.get(id,[])
		var open_now: bool=not context.festival and context.minute>=shop.open and context.minute<shop.close
		var signature=trusted.duplicate(); signature.erase("minute")
		var key="%s|%s|%s" % [id,open_now,JSON.stringify(signature)]
		if not _merchant_quotes.has(key):
			if _merchant_quotes.size()>64: _merchant_quotes.clear()
			var quotes=[]
			for row in rows:
				var quote=Economy.quote_purchase(row.offer_id,1,trusted)
				quotes.append([str(quote.get("error","")),bool(quote.ok)])
			_merchant_quotes[key]=quotes
		var quotes: Array=_merchant_quotes[key]
		for i in rows.size():
			var offer=rows[i].duplicate(); offer.locked_reason=quotes[i][0]; offer.can_buy=bool(quotes[i][1]) and nearby and wallet>=int(offer.price)
			merchant.offers.append(offer)
		merchants.append(merchant)
	return merchants

func _plan_craft(d: Dictionary,op: String,args: Dictionary,now: int) -> Dictionary:
	var recipe=args.get("recipe_id")
	if recipe is String and recipe=="incubator" and not _unlocked(d,"incubator"): return _fail("recipe_locked")
	if recipe is String and recipe=="gu_jar" and not _unlocked(d,"gu_jar"): return _fail("recipe_locked")
	if recipe is String and recipe=="fusion_table" and _is_clear_farm(): return _fail("recipe_locked")
	if recipe is String and recipe in INSECT_UNLOCK_RECIPES and _is_clear_farm() and not _insect_unlocked(_snapshot()): return _fail("insect_locked")
	if recipe is String and Config.machines().get(recipe,{}).get("decor",false): return _fail("recipe_locked")
	if not recipe is String or not (Config.machines().has(recipe) or Config.CRAFT_RECIPES.has(recipe)) or not Config.production().recipes.has(recipe) or Config.production().recipes[recipe].kind!="craft": return _fail("unknown_craft_recipe")
	# 2026-11-09 合成按技能等级学会（Config.craft_learn：skill:<技能>:<级>），没到等级不能做。
	var learn=Config.craft_learn(recipe).split(":")
	if learn.size()==3 and learn[0]=="skill" and _skill_level(d,Catalog.SKILL_NAMES.get(learn[1],learn[1]))<int(learn[2]) and _is_clear_farm(): return _fail("recipe_locked")
	return d.production.plan(op,{"action":"make","id":recipe},now)
func quote_craft(args: Dictionary) -> Dictionary:
	if ledger==null: return _fail("no_game")
	var normalized={}
	for key in args:
		if not (key is String or key is StringName): return _fail("invalid_craft_args")
		normalized[str(key)]=args[key]
	if not Ledger._json_safe(normalized) or not Ledger._keys(normalized,["recipe_id"]): return _fail("invalid_craft_args")
	var s=_snapshot()
	if s.active_fish!="" or s.active_battle!="": return _fail("session_active")
	var d=_domains(s)
	if not d.ok: return d
	if _elapsed>0:
		var effective=Clock.new(); var restored=effective.load_json(d.clock.to_json())
		if not restored.ok: return restored
		var advanced=effective.advance_real(minf(_elapsed,86400.0))
		if not advanced.ok: return advanced
		if not effective.snapshot().pending.is_empty(): return _fail("day_end_pending")
	if not d.clock.snapshot().pending.is_empty(): return _fail("day_end_pending")
	var sequence=int(ledger.resource_snapshot().committed_seq)+1
	var now=(int(d.clock.snapshot().day)-1)*1440+int(d.clock.snapshot().minute)
	var planned=_plan_craft(d,"quote_craft:%d"%sequence,normalized,now)
	if not planned.ok: return planned
	planned.cost=_family_costs(planned.cost,ledger.resource_snapshot().slots)
	var candidate=_ledger(); var loaded=candidate.load_json(ledger.to_json())
	if not loaded.ok: return loaded
	var checked=candidate.commit_sequence(candidate.resource_snapshot().revision,sequence,planned.cost,planned.reward,{})
	return {"ok":true,"recipe_id":normalized.recipe_id,"cost":planned.cost.duplicate(true),"reward":planned.reward.duplicate(true),"can_commit":checked.ok,"commit_error":checked.get("error",""),"quality_policy":"lowest_first","quote_only":true}

# Shared conservative gift subset. Neither source prohibition nor client metadata.
func _gift_allowed(item_id: Variant) -> bool:
	if not item_id is String: return false
	var items=Economy.items_readonly()
	if not items.has(item_id) or items[item_id].get("tool",false): return false
	var policy=Config.gift_policy()
	var meta=Economy.item_metadata(item_id)
	return item_id in policy.items or str(meta.get("cls","")) in policy.categories or str(meta.get("category","")) in policy.categories
## 送过的礼物（2026-11-11 主管定；手账村民页用，界面由玩家体验会话出）：这位村民收过的每样东西和他现在对它的档位，
## 最爱、喜欢、一般、讨厌、最讨厌排序，同档按第一次送的日子。{ok, npc_id, gifts: [{item_id, name, tier, tier_name, day}], tiers: {档位: 几样}}。
const GIFT_TIER_NAMES={"love":"最爱","like":"喜欢","neutral":"一般","dislike":"讨厌","hate":"最讨厌"}
func gift_log(npc_id: Variant) -> Dictionary:
	if ledger==null: return _fail("no_game")
	if not npc_id is String or not npc_id in Village.ids(): return _fail("unknown_npc")
	var given: Dictionary=_sfield("gift_log",{}).get(npc_id,{})
	var order=GIFT_TIER_NAMES.keys()
	var rows=[]; var tiers={}
	for item in given:
		if not Config.has_item(item): continue
		var tier=Village.gift_tier(npc_id,str(item))
		rows.append({"item_id":str(item),"name":Village.item_name(str(item)),"tier":tier,"tier_name":str(GIFT_TIER_NAMES.get(tier,tier)),"day":int(given[item])})
		tiers[tier]=int(tiers.get(tier,0))+1
	rows.sort_custom(func(a,b): return order.find(a.tier)<order.find(b.tier) if a.tier!=b.tier else int(a.day)<int(b.day))
	return {"ok":true,"npc_id":npc_id,"gifts":rows,"tiers":tiers}
## 今天还能不能给这位村民送礼（只读，便宜：只看好感域，不翻背包、不查够不够得着；2026-11-16 头顶提示和手账名册用）。
## can：今天这周还能送；reason：gift_daily_limit 今天送过了、gift_weekly_limit 这周送满了；left：这周还能送几次普通礼物；birthday：今天是不是生日。
func gift_today(npc_id: Variant) -> Dictionary:
	if ledger==null: return _fail("no_game")
	if not npc_id is String or not npc_id in Village.ids(): return _fail("unknown_npc")
	var d=_domains_for_tick()
	if not d.ok: return d
	var reason=str(d.social.gift_block(npc_id))
	return {"ok":true,"npc_id":npc_id,"can":reason=="","reason":reason,"left":int(d.social.gifts_left(npc_id)),"birthday":bool(d.social.is_birthday(npc_id))}
func gift_candidates(npc_id: Variant) -> Dictionary:
	if ledger==null: return _fail("no_game")
	if not npc_id is String or not npc_id in Village.ids(): return _fail("unknown_npc")
	var s=_snapshot(); var d=_domains_for_tick()
	if not d.ok: return d
	var day=int(d.clock.snapshot().day); var reason=""
	if not d.clock.snapshot().pending.is_empty(): reason="day_end_pending"
	if reason=="" and _elapsed>0:
		var effective=Clock.new(); var restored=effective.load_json(d.clock.to_json())
		if not restored.ok: return restored
		var advanced=effective.advance_real(minf(_elapsed,86400.0))
		if not advanced.ok: return advanced
		if not effective.snapshot().pending.is_empty(): reason="day_end_pending"
	if reason=="" and (s.active_fish!="" or s.active_battle!=""): reason="session_active"
	if reason=="":
		var reach=_npc_reachable(d,npc_id)
		if not reach.ok: reason=reach.error
	# 每人每天一次、每周两次，生日那天另算一次（好感核心 gift_block）。
	if reason=="": reason=d.social.gift_block(npc_id)
	var choices=[]; var grouped={}; var definitions=Economy.items_readonly()
	for slot in ledger.resource_snapshot().slots:
		if not _gift_allowed(slot.id): continue
		var key=slot.id+":"+str(int(slot.quality))
		if grouped.has(key): choices[int(grouped[key])].quantity+=int(slot.quantity); continue
		grouped[key]=choices.size()
		choices.append({"item_id":slot.id,"name":definitions[slot.id].name,"content_id":Economy.item_metadata(slot.id).get("content_id"),"quality":int(slot.quality),"quantity":int(slot.quantity),"can_gift":reason=="","blocked_reason":reason,"provisional_item":slot.id in Config.gift_policy().provisional_items})
	return {"ok":true,"npc_id":npc_id,"day":day,"save_id":_save_id,"available":reason=="","blocked_reason":reason,"items":choices,"quantity_per_gift":1,"policy_status":Config.gift_policy().status}
func mutation_info(crop_id: Variant,fertilizer_id: Variant="none") -> Dictionary:
	return _mutation_info(crop_id,fertilizer_id,Config.crops(),Config.fertilizers(),Config.items())
func _mutation_info(crop_id: Variant,fertilizer_id: Variant,crops: Dictionary,fertilizers: Dictionary,items: Dictionary) -> Dictionary:
	if not crop_id is String or not crops.has(crop_id): return _fail("unknown_crop")
	if not fertilizer_id is String or not fertilizers.has(fertilizer_id): return _fail("unknown_fertilizer")
	var crop=crops[crop_id]; var source=Economy.crop_metadata(crop_id)
	var available=crop.mutant!="" and items.has(crop.mutant)
	var chance=float(fertilizers[fertilizer_id].mutation_chance)
	return {"ok":true,"crop_id":crop_id,"crop_name":source.name,"source_name_known":source.mutant_name!=null,"runtime_variant_available":available,"mutant_item_id":crop.mutant,"mutant_name":source.mutant_name,"mutant_content_id":source.mutant_content_id,"fertilizer_id":fertilizer_id,"source_default_chance":float(fertilizers.none.mutation_chance),"fertilizer_chance":chance,"runtime_chance":chance if available else 0.0,"mutant_quantity":1,"mutant_quality":3,"roll_timing":"harvest_not_daily","failed_commit_rerolls":false,"name_status":source.mutation_status,"strange_fertilizer":{"required":false,"chance":float(fertilizers.strange.mutation_chance),"normally_obtainable":_is_clear_farm(),"reason":"" if _is_clear_farm() else "recipe_materials_not_available_in_slice"}}

## 2026-11-13 卡顿修复：获得记录的核对器只记物品和虫种名单，没有别的状态；原来每次用都复制整张物品表再逐个核对 1600 多个编号。
## 名单运行中不变，共用一个（物品表变了就重建；虫种表跟着配置一起定，运行中不变）。
static var _acquisition_model=null
static var _acquisition_key=""
func _acquisition():
	var items=Economy.items_readonly()
	var key="%d|%d" % [items.size(),items.keys().hash()]
	if _acquisition_model==null or _acquisition_key!=key:
		var model=Acquisition.new()
		model.configure(items.keys(),InsectLife.species().keys())
		_acquisition_model=model; _acquisition_key=key
	return _acquisition_model
func _acquisition_event(raw:Dictionary)->Dictionary:
	var event=raw.duplicate(true)
	var metadata=Economy.item_metadata(event.item_id) if event.kind=="item" else InsectLife.metadata(event.species)
	event["name"]=Config.item_name(event.item_id) if event.kind=="item" else metadata.name
	event["content_id"]=metadata.get("content_id")
	return event

## Current v12 receipt semantics only. Historical receipts without events are never repriced.
func _acquisition_source_matches(result:Dictionary,identity:String,model,seq:int,fish_state:Dictionary)->bool:
	var action=result.get("action","");var items=[];var captured=[]
	if not action is String:return false
	match action:
		"buy":
			var trade=result.get("trade")
			if not trade is Dictionary or not trade.get("item") is String or not Ledger._integer(trade.get("quantity"),1):return false
			items=[{"id":trade.item,"quantity":int(trade.quantity),"quality":0}]
			# 第一次买能挂饵的竿附送的蚯蚓（2026-11-12）
			if result.has("gift"):
				var gift=result.gift
				if not gift is Dictionary or gift.get("id")!=FarmFishing.plain_bait() or not Ledger._integer(gift.get("quantity"),ROD_GIFT_BAIT,ROD_GIFT_BAIT) or not bool(FarmFishing.rods().get(trade.item,{}).get("bait",false)):return false
				items.append({"id":str(gift.id),"quantity":int(gift.quantity),"quality":0})
		"trader_buy","trader_collect":
			if not result.get("item") is String or not Ledger._integer(result.get("quantity"),1):return false
			items=[{"id":result.item,"quantity":int(result.quantity),"quality":0}]
		"harvest":
			var harvest=result.get("harvest")
			if not harvest is Dictionary or not harvest.get("product") is String or not Ledger._integer(harvest.get("quantity"),1) or not Ledger._integer(harvest.get("quality"),0,3):return false
			items=[{"id":harvest.product,"quantity":int(harvest.quantity),"quality":int(harvest.quality)}]
			# 镰刀一挥顺带收的那几格（swept）也是这次得到的东西。
			if result.get("swept",[]) is Array:
				for more in result.get("swept",[]): items.append({"id":str(more.product),"quantity":int(more.quantity),"quality":int(more.quality)})
		"museum_donate","museum_donate_insect","naturalist_donate":items=result.get("items",[])  # 博物馆的谢礼（2026-11-13）
		"tree_harvest","tree_chop","forage_gather","naturalist_claim","decor_buy","decor_take","decor_style","pet_toy_buy","pet_pack_take","seed_bag_open","home_drawer_open","rod_unequip","rod_gift","grandpa_dig","keepsake_take","debris_hit":items=result.get("items",[])
		"order_deliver","wish_complete","pet_fetch","main_story_finish","story_finish","evaluation_request","evaluation_claim","letter_claim","letter_rebuy":items=result.get("items",[])
		"wind_pick","pet_dig","drops_pick","nook_chest":items=result.get("items",[])  # drops_pick：捡起地上的掉落物（2026-11-14）
		"machine_collect","machine_take","chest_take":
			items=result.get("items",[])
			if result.get("revived") is Dictionary and result.revived.get("species") is String and Ledger._integer(result.revived.get("quality"),0,4): captured=[{"species":result.revived.species,"quality":int(result.revived.quality),"quantity":1}]
		"burnt_chop":
			if not result.get("burnt") is Dictionary:return false
			items=result.burnt.get("rewards")
		"wild_chop":
			if not result.get("wild") is Dictionary:return false
			items=result.wild.get("rewards")
		"animal_collect","animal_care":
			if not result.get("items") is Array or not result.get("events") is Array:return false
			var products={}
			for event in result.events:
				if not event is Dictionary or not event.get("type") is String:return false
				if event.type=="animal_product":
					if not event.get("item") is String:return false
					products[event.item]=true
			for entry in result.items:
				if not entry is Dictionary or not entry.get("id") is String:return false
				if products.has(entry.id):items.append(entry)
		"gather_hit":
			if not result.get("gathering") is Dictionary:return false
			items=result.gathering.get("rewards")
		"battle_finish":
			items=result.get("items",[])
			# 赢来的虫：训练师赌虫 trainer.won_insect；2026-11-11 补上斗虫馆赌虫 wager.won_insect、限定挑战打通的异色虫 challenge.gift
			# （原来只认训练师那一种，第一次赢到这些虫时整条 battle_finish 被拒、比赛卡死）。
			for holder in ["trainer","wager","challenge"]:
				var block=result.get(holder)
				var prize=block.get("gift" if holder=="challenge" else "won_insect") if block is Dictionary else null
				if prize==null: continue
				if not prize is Dictionary or not prize.get("species") is String or not Ledger._integer(prize.get("quality"),0,4):return false
				captured.append({"species":prize.species,"quality":int(prize.quality),"quantity":1})
		"spirit_call":
			var spirit=result.get("spirit")
			if not spirit is Dictionary or not spirit.get("species") is String or not InsectLife.supernatural(str(spirit.species)) or InsectLife.spirit_bug(str(spirit.species)).get("id","")!=result.get("insect_id",""):return false
			captured=[{"species":str(spirit.species),"quality":0,"quantity":1}]
		"insect_trade":
			var traded=result.get("traded")
			if not traded is Dictionary or not traded.get("species") is String or not result.get("insect_id") is String:return false
			captured=[{"species":traded.species,"quality":0,"quantity":1}]
		"npc_gift","altar_offer":
			if action=="altar_offer" and not result.has("gift"): return true
			var gift=result.get("gift")
			if not gift is Dictionary or not gift.get("species") is String or not Ledger._integer(gift.get("quality"),0,4):return false
			captured=[{"species":gift.species,"quality":int(gift.quality),"quantity":1}]
			# 见面礼顺带的东西（榊怜司送捕虫网，2026-11-12）：只认 NPC_GIFTS 里写的那几样。
			if action=="npc_gift" and gift.get("items") is Array:
				var allowed=Config.NPC_GIFTS.get(str(gift.get("id","")),{}).get("items",[]).map(func(pair): return str(pair[0]))
				for entry in gift.items:
					if not entry is Dictionary or not str(entry.get("id","")) in allowed:return false
					items.append({"id":str(entry.id),"quantity":int(entry.quantity),"quality":0})
		"insect_fuse":
			var fused=result.get("fused")
			if not fused is Dictionary or not fused.get("species") is String or not result.get("insect_id") is String:return false
			captured=[{"species":fused.species,"quality":0,"quantity":1}]
		"breed_collect":
			var born=result.get("born")
			# A teaching (removed 2026-11-01) handed back the same two insects: nothing new was acquired.
			if result.get("taught") is Dictionary and not result.has("born"): return true
			if not born is Dictionary or not born.get("species") is String or not Ledger._integer(born.get("quality"),0,4) or not result.get("insect_id") is String:return false
			captured=[{"species":born.species,"quality":int(born.quality),"quantity":1}]
		"mine_hit","old_mine_hit":items=result.get("items",[])
		"amber_specimen":items=[{"id":"decor_bug_frame","quantity":1,"quality":0}]
		"lamp_take","unpave":items=result.get("items",[])
		"clear_obstacle","till","stone_flip","puddle_scoop","honey_collect","tree_shake","bush_search","investigate_catch","lamp_catch","leaves_search","shallow_search","log_roll","hollow_peek","trap_collect":
			if action=="clear_obstacle" and not result.get("clearing") is Dictionary:return false
			items=result.clearing.get("rewards") if action=="clear_obstacle" else result.get("items",[]) if action in ["stone_flip","honey_collect","tree_shake","bush_search","investigate_catch","lamp_catch","leaves_search","shallow_search","log_roll","hollow_peek","trap_collect"] else []
			var found=result.get("found_insect")
			if found is Dictionary:
				if not found.get("species") is String or not found.get("event_id") is String or not result.get("insect_id") is String:return false
				var bug=InsectLife.generated(identity,found.species,found.event_id)
				if bug.is_empty() or bug.id!=result.insect_id:return false
				captured=[{"species":bug.species,"quality":0,"quantity":1}]
		"craft":
			if not result.get("crafting") is Dictionary or not result.crafting.get("reward") is Dictionary:return false
			items=result.crafting.reward.get("items",[])
		"cook":
			var made=result.get("cooking",{}).get("reward",Config.production().recipes.miso_soup.reward)
			for id in made.items:items.append({"id":id,"quality":0,"quantity":made.items[id]})
		"refill":
			if not Ledger._integer(result.get("refill_quantity"),1,90):return false
			items=[{"id":"water","quality":0,"quantity":int(result.refill_quantity)}]
		"quest_claim":
			if not result.get("reward") is Dictionary:return false
			items=result.reward.get("items",[])
		"fish_book_claim":
			var milestone=result.get("fish_reward")
			if not milestone is String or not FISH_BOOK_REWARDS.has(milestone):return false
			var amount=int(FISH_BOOK_REWARDS[milestone].bait)
			if amount>0:items=[{"id":"bait","quality":0,"quantity":amount}]
			if FISH_BOOK_REWARDS[milestone].has("item"):items=items+[{"id":ItemNames.id(str(FISH_BOOK_REWARDS[milestone].item),""),"quality":0,"quantity":int(FISH_BOOK_REWARDS[milestone].quantity)}]
			if milestone=="9":
				var rod_prize=result.get("tool")
				if not rod_prize is Dictionary or not FarmFishing.rods().has(rod_prize.get("id")):return false
				items=items+[{"id":str(rod_prize.id),"quality":0,"quantity":1}]
		"letter_read":
			if not result.get("letter") is Dictionary or not result.letter.get("attachments") is Dictionary:return false
			for item in result.letter.attachments:items.append({"id":item,"quality":0,"quantity":int(result.letter.attachments[item])})
		"festival_join":
			# 花舞节送种子 2026-11-07 随旧节日删了，现在参加节日不给东西。
			return false
		"capture":
			var capture=result.get("capture")
			if not capture is Dictionary or not capture.get("caught") is bool or not capture.caught or not capture.get("species") is String or not capture.get("event_id") is String or not result.get("insect_id") is String:return false
			var bug=InsectLife.generated(identity,capture.species,capture.event_id)
			if bug.is_empty() or bug.id!=result.insect_id:return false
			captured=[{"species":bug.species,"quality":0,"quantity":1}]
		"","fish_finish":
			var fish=_fish_terminal_receipt(result)
			if not _valid_last_fish(fish) or fish.is_empty() or not fish.caught:return false
			var selected=FarmFishing.result_species(result,seq,fish_state,identity)
			if not selected.ok:return false
			items=FarmFishing.catch_items(result.catch_context,fish,identity) if result.get("catch_context") is Dictionary else [{"id":selected.species_id,"quality":1 if fish.perfect else 0,"quantity":1}]
		_:return false
	if result.has("acquisition_spent"):
		var net=_net_of_spent(items,result.acquisition_spent)
		if net==null:return false
		items=net
	return model.matches_outcomes(result.acquisitions,items,captured)
## 本条命令的花费里、谢礼也给的同种物品：[{id, quantity}]（按物品合计、按编号排序）。
static func _spent_also_received(cost:Dictionary,reward:Dictionary)->Array:
	var got={}
	for item in reward.get("items",[]):
		if item is Dictionary and item.get("id") is String:got[item.id]=true
	var paid={}
	for item in cost.get("items",[]):
		if item is Dictionary and item.get("id") is String and got.has(item.id) and Ledger._integer(item.get("quantity"),1):paid[item.id]=int(paid.get(item.id,0))+int(item.quantity)
	var ids=paid.keys();ids.sort()
	var out=[]
	for id in ids:out.append({"id":id,"quantity":int(paid[id])})
	return out
## 谢礼减去同一条命令交出的同种物品（先减低品质），减完为 0 的去掉；记录格式不对返回 null。
static func _net_of_spent(items:Variant,spent:Variant)->Variant:
	if not items is Array or not spent is Array:return null
	var out=items.duplicate(true);var emptied={}
	for paid in spent:
		if not paid is Dictionary or paid.size()!=2 or not paid.get("id") is String or not Ledger._integer(paid.get("quantity"),1):return null
		var left=int(paid.quantity)
		var rows=[]
		for i in out.size():
			if out[i] is Dictionary and out[i].get("id")==paid.id:rows.append(i)
		rows.sort_custom(func(a,b):return int(out[a].get("quality",0))<int(out[b].get("quality",0)))
		for i in rows:
			var take=mini(left,int(out[i].get("quantity",0)))
			out[i].quantity=int(out[i].get("quantity",0))-take;left-=take
			if int(out[i].quantity)<=0:emptied[i]=true
	var kept=[]
	for i in out.size():
		if not emptied.has(i):kept.append(out[i])
	return kept

func _fishing_presentation(context:Dictionary)->Dictionary:
	var caught=false
	if fishing_session!=null:caught=fishing_session.snapshot().result.get("caught",false)
	return FarmFishing.presentation(context,caught)
# The clear farm's ponds bind to the working farm_pond fishing site: the host checks
# the real shoreline, then records the site anchor as the casting position.
## 第一次买能挂饵的竿时渔具摊附送几个蚯蚓（存档 rod_bait_gift 记哪天送的，每档一次）。
const ROD_GIFT_BAIT=10
## 钓竿（2026-11-11 主管定：照新物品总表在滨野渔具摊买，铁匠铺不再升）：钓鱼时用身上最好的那根，没有为 ""。
func _rod_item()->String:
	var best="";var best_level=-1;var rods: Dictionary=FarmFishing.rods()
	for id in rods:
		if int(rods[id].level)>best_level and _quantity(str(id))>0: best=str(id);best_level=int(rods[id].level)
	return best
## 比身上最好的竿再好一档的那根（鱼谱 9 种的奖励）；已经是最好的为 ""。
func _next_rod()->String:
	var rods: Dictionary=FarmFishing.rods();var have=_rod_item()
	var level=int(rods[have].level) if have!="" else -1
	var next="";var next_level=1000
	for id in rods:
		if int(rods[id].level)>level and int(rods[id].level)<next_level: next=str(id);next_level=int(rods[id].level)
	return next
## 这根竿相当于原来几级钓竿（张力、收线、提竿、大鱼、杂物都按它）；不给就按身上最好的竿。
func _rod_level(rod: String="")->int:
	if not _is_clear_farm(): return 0
	if rod=="": rod=_rod_item()
	return int(FarmFishing.rods()[rod].level) if FarmFishing.rods().has(rod) else 0
## 这一竿用哪根竿（2026-11-12）：界面传手里拿的那根（want.rod），不传用身上最好的；身上没有为 ""。
func _fishing_rod(want: Dictionary) -> String:
	var rod=str(want.get("rod",""))
	if rod=="": return _rod_item()
	return rod if FarmFishing.rods().has(rod) and _quantity(rod)>0 else ""
## 饵、浮漂钓具、竿饰装在竿上（用户 2026-11-12 定）：存档 rod_gear：{竿编号: {bait:{id,count,used}, tackle:{id,used}, charm:{id}}}，
## 同一种竿有两根时共用一套（暂定）。used 是手上这一件已经用了几竿（能用好几竿的假饵、钓具才会大于 0）。
func _rod_slots(rod: String) -> Array:
	var spec: Dictionary=FarmFishing.rods().get(rod,{})
	var out=[]
	for slot in ["bait","tackle","charm"]:
		if bool(spec.get(slot,false)): out.append(slot)
	return out
func _slot_table(slot: String) -> Dictionary:
	return FarmFishing.baits() if slot=="bait" else (FarmFishing.tackles() if slot=="tackle" else FarmFishing.charms())
func _valid_rod_gear(value: Variant) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty(): return false
	for rod in value:
		var mine=value[rod]
		if not rod is String or not FarmFishing.rods().has(rod) or not mine is Dictionary or mine.is_empty(): return false
		for slot in mine:
			var entry=mine[slot]
			if not slot in _rod_slots(rod) or not entry is Dictionary or not entry.get("id") is String or not _slot_table(slot).has(entry.id): return false
			var keys=["id","count","used"] if slot=="bait" else (["id","used"] if slot=="tackle" else ["id"])
			if entry.size()!=keys.size() or not entry.keys().all(func(k): return k in keys): return false
			if slot=="bait" and not Ledger._integer(entry.count,1,1000000): return false
			if slot!="charm" and not Ledger._integer(entry.used,0,FarmFishing.gear_uses(entry.id)-1): return false
	return true
## 这一竿装着什么（2026-11-12 起装在竿上）：手里那根竿挂着饵就用饵，装着钓具就用钓具。
## 返回 {ok, rod, bait（挂没挂饵）, gear（记进这一竿的记录）, bait_item, tackle_item}。
func _fishing_gear(want: Dictionary) -> Dictionary:
	var rod=_fishing_rod(want)
	if rod=="": return _fail("fishing_rod_required")
	var mine: Dictionary=_sfield("rod_gear",{}).get(rod,{})
	var out={"ok":true,"rod":rod,"bait":mine.has("bait"),"gear":{},"bait_item":str(mine.get("bait",{}).get("id","")),"tackle_item":str(mine.get("tackle",{}).get("id",""))}
	if rod!=FarmFishing.plain_rod(): out.gear["rod"]=rod
	if out.bait_item!="" and out.bait_item!=FarmFishing.plain_bait(): out.gear["bait"]=out.bait_item
	if out.tackle_item!="": out.gear["tackle"]=out.tackle_item
	if mine.has("charm"): out.gear["charm"]=str(mine.charm.id)
	return out
## 假饵、浮漂钓具用了几竿（存档 gear_wear：{编号: 已用几竿}，只记背包里能用好几竿的，1 到 用满前一竿）。
func _valid_gear_wear(value: Variant) -> bool:
	if not _is_clear_farm() or not value is Dictionary or value.is_empty(): return false
	for id in value:
		if not id is String or FarmFishing.gear_uses(id)<=1 or not Ledger._integer(value[id],1,FarmFishing.gear_uses(id)-1): return false
	return true
## 钓竿卡片和背包用（2026-11-12）：身上每根竿能装哪几格、装着什么；背包里能装的饵、钓具、竿饰（从便宜到贵；uses 一件能用几竿，
## left 竿上那件或背包里用了一半那件还能用几竿）。best 是身上最好的竿。
func _fishing_gear_view() -> Dictionary:
	var rods: Dictionary=FarmFishing.rods();var wear: Dictionary=_sfield("gear_wear",{});var on: Dictionary=_sfield("rod_gear",{})
	var out={"best":_rod_item(),"rods":{},"baits":[],"tackles":[],"charms":[]}
	for rod in rods:
		if _quantity(str(rod))<1: continue
		var row={"id":str(rod),"name":str(rods[rod].name),"slots":_rod_slots(str(rod)),"order":int(rods[rod].order)}
		var mine: Dictionary=on.get(rod,{})
		for slot in mine:
			var entry: Dictionary=mine[slot];var id=str(entry.id)
			row[slot]={"id":id,"name":str(_slot_table(slot)[id].name),"count":int(entry.get("count",1)),"uses":FarmFishing.gear_uses(id),"left":FarmFishing.gear_uses(id)-int(entry.get("used",0)),"note":_gear_note(slot,id)}
		out.rods[str(rod)]=row
	for pair in [["bait","baits"],["tackle","tackles"],["charm","charms"]]:
		var table: Dictionary=_slot_table(pair[0])
		for id in table: out[pair[1]].append({"id":str(id),"name":str(table[id].name),"quantity":_quantity(str(id)),"note":_gear_note(pair[0],str(id)),"uses":FarmFishing.gear_uses(str(id)),"left":FarmFishing.gear_uses(str(id))-int(wear.get(id,0))})
	return out
func _gear_note(slot: String, id: String) -> String:
	if slot=="bait": return FarmFishing.bait_note(id)
	return str(_slot_table(slot).get(id,{}).get("note",""))
func _fishing_sites()->Dictionary:
	return FarmFishing.sites(3 if _is_clear_farm() else 2)
## 站在这里往上下左右抛得到的钓点（World.fishing_sites_near）。视图每次重建都要对每个钓点核对一遍够不够得着（_fishing_sites_view），
## 按地图、站的格、这一版账本记住，同一处只算一次（抛竿只看人站的格，同一格里挪动结果不变）。
var _cast_sites_key=""
var _cast_sites_cache=[]
func _cast_sites_here() -> Array:
	var key="%s|%s|%d" % [_area,str(Vector2i((player_position/16.0).floor())),ledger.get_instance_id() if ledger!=null else 0]
	if key!=_cast_sites_key:
		_cast_sites_cache=World.fishing_sites_near(_area,player_position,_cast_opened)
		_cast_sites_key=key
	return _cast_sites_cache
## 抛竿隔着的高格此刻矮了、通了没有（World.cast_target 只在碰到高格时才问；视图每次重建都要核对一遍各钓点够不够得着，平时不读存档）：
## 农场开局的树砍倒成树桩或清掉了；野树是树桩、小苗、冒芽、空地（World.CAST_LOW_TREE_STAGES）；关卡的坎清开了。
func _cast_opened(p: Vector2) -> bool:
	if _area==World.FARM:
		var tile=Vector2i((p/float(ClearMap.TILE)).floor())
		if not ClearMap.TREE_KINDS.has(ClearMap.obstacle_at(tile)): return false
		var plot=ClearMap.plot_id(tile)
		return _current_cleared().has(plot) or _sfield("farm_stumps",{}).has(plot)
	var i=World.tree_index_at(_area,p)
	if i>=0: return _current_low_trees().has("%s|%d" % [_area,i])
	return World.gate_at(_area,p,_current_gates())!=""
## 此刻矮的野树（"地图|序号"，阶段见 World.CAST_LOW_TREE_STAGES）：同 _current_open_trees 按这一版账本记住，抛竿隔着野树时才算。
var _low_trees_cache=[]
var _low_trees_ledger_id=0
func _current_low_trees() -> Array:
	if ledger==null or not _is_clear_farm(): return []
	if _low_trees_ledger_id!=ledger.get_instance_id():
		var s=_snapshot(); var clock=_parse_json(s.get("clock","")) if s.get("clock") is String else null
		var day=int(clock.get("state",{}).get("day",1)) if clock is Dictionary else 1
		_low_trees_cache=[]
		for key in s.get("wild_trees",{}):
			if _wild_stage(s,str(key),day) in World.CAST_LOW_TREE_STAGES: _low_trees_cache.append(str(key))
		_low_trees_ledger_id=ledger.get_instance_id()
	return _low_trees_cache
func _fishing_host_context(clock,site:String)->Dictionary:
	var current=clock.snapshot()
	var cast=_fishing_sites()[site].position.duplicate() if _is_clear_farm() else [player_position.x,player_position.y]
	var host={"runtime_map_id":"functional_farm","site_id":site,"day":int(current.day),"season":clock.calendar().season,"minute":int(floor(_village_precise_minute(clock))),"weather":current.weather,"player_position":cast}
	# 钓鱼规则要“桥修没修好”这一项（青叶峡要修桥）；修桥和溪谷 2026-11-05 删了，一律没修好。
	if _is_clear_farm():
		host["verified_gates"]={"bridge_repaired":false}
		host["area"]=str(_area)
	return host
func _prepare_fishing(clock,site:Variant,seq:int,bait:bool,want:Dictionary={})->Dictionary:
	if not site is String or not _fishing_sites().has(site):return _fail("unknown_fishing_site")
	var target=_fishing_sites()[site]
	if _is_clear_farm():
		# 面前是水就能钓（用户 2026-11-03）：正前方抛得到水，且这片水对应的就是要钓的地点。
		# 界面按面朝方向挑钓点，这里看上下左右里有没有这处（2026-11-11，河海交界的岸边原来会报够不着）。
		# 2026-11-15 起照抛竿的规则（World.cast_target：正前方最远 3 格，隔着矮的挡路格也能抛，隔着高的不行）。
		if not site in _cast_sites_here():return _fail("site_out_of_reach")
	elif player_position.distance_to(Vector2(target.position[0],target.position[1]))>target.reach:return _fail("site_out_of_reach")
	if (_rod_item()=="" if _is_clear_farm() else _quantity("rod")<=0):return _fail("fishing_rod_required")
	var stamina_cost=2
	var now=(int(clock.snapshot().day)-1)*1440+int(floor(_village_precise_minute(clock)))
	var buff=_buff_at(_sfield("production").buff,now)
	if buff.get("effect","")=="tool_stamina": stamina_cost=maxi(0,stamina_cost+int(buff.value))
	if ledger.resource_snapshot().stamina<stamina_cost:return _fail("insufficient_stamina")
	# 竿、饵、浮漂钓具（2026-11-12 起装在竿上）：清透农场用手里那根竿和它装着的东西；旧功能农场照旧只认 bait。
	var picked={"ok":true,"gear":{},"bait_item":"bait" if bait else "","tackle_item":""}
	if _is_clear_farm():
		picked=_fishing_gear(want)
		if not picked.ok:return picked
		bait=bool(picked.bait)
	elif bait and _quantity("bait")<1:return _fail("bait_required")
	# 2026-11-10 越玩越慢修复：钓鱼等级和三个天赋只读进度视图。原来这一行为了读它们把全部系统从存档整份重建四遍，
	# 而站在水边带着鱼竿时每刷新一次视图就要走到这里；改成读这一版账本缓存的进度视图（和重建出来的是同一份）。
	var pv={"progression_view":_progress_view_now()}
	var prepared=FarmFishing.prepare_context(_fishing_host_context(clock,site),_save_id,seq,bait,0.0,_rod_level(str(picked.get("rod",""))),3 if _is_clear_farm() else 2,_skill_level(pv,"fishing"),_has_talent(pv,"steady_hand"),_is_clear_farm(),_has_talent(pv,"big_fish"),_has_talent(pv,"treasure_seeker"),_is_clear_farm(),FarmFishing.TREASURE_POOL_VERSION if _is_clear_farm() else 1,FarmFishing.TUNING_VERSION,FarmFishing.JUNK_RULE_VERSION if _is_clear_farm() else 0,_caught_legends(pv) if _is_clear_farm() else [],picked.gear,FarmFishing.FISH_POOL_VERSION if _is_clear_farm() else 1,FarmFishing.BITE_VERSION if _is_clear_farm() else 1,_caught_species(pv) if _is_clear_farm() else [])
	if not prepared.ok:return _fail(str(prepared.get("errors",["fishing_configuration"])[0]))
	prepared["bait_item"]=str(picked.bait_item);prepared["tackle_item"]=str(picked.tackle_item);prepared["rod"]=str(picked.get("rod",""));prepared["bait_used"]=bait
	return prepared
## 全屏钓鱼小游戏要的这条鱼（2026-11-12 用户定）：哪种鱼（杂物就是杂物）、钓到过没有（鱼谱里有画真鱼，没有画深色鱼影）、什么性格。
## 只给画面用，不改结算；没在钓鱼为空。
func fishing_encounter_view() -> Dictionary:
	if ledger==null: return {}
	var active: Dictionary=_sfield("fishing_state",{}).get("active",{})
	if active.is_empty(): return {}
	var junk=str(active.get("junk",""))
	var species=junk if junk!="" else str(active.get("encounter",{}).get("species_id",""))
	var catalog: Dictionary=_progress_view_now().get("catalog",{})
	# 星级、这一竿的尺寸、鱼谱里原来的最大尺寸（2026-11-15 钓鱼玩法深化第一版：全屏画面钓起时庆祝大鱼、演破纪录；只给画面看，不改结算）
	var sp: Dictionary=FarmFishing.ecology().species.get(species,{})
	var rec: Variant=catalog.get(species,{})
	return {"species":species,"known":junk=="" and catalog.has(species),"style":str(sp.get("engine_style","")),"junk":junk!="",
		"stars":0 if junk!="" else int(sp.get("difficulty_stars",0)),"size_cm":0 if junk!="" else int(active.get("size_cm",0)),"best_cm":int(rec.get("best",0)) if rec is Dictionary else 0}
## 五星鱼每种只能钓一次（2026-11-11 主管定，像传说鱼）：鱼谱里钓到过的五星鱼，编号排好序（见 FarmFishing.prepare_context 的 legends）。
func _caught_legends(pv: Dictionary) -> Array:
	var out=[]
	var catalog=pv.get("progression_view",{}).get("catalog",{})
	var species: Dictionary=FarmFishing.ecology().get("species",{})
	for id in species:
		if int(species[id].get("difficulty_stars",0))==5 and catalog is Dictionary and catalog.has(id): out.append(str(id))
	out.sort()
	return out
func _caught_species(pv: Dictionary) -> Array:
	var out=[]
	var catalog=pv.get("progression_view",{}).get("catalog",{})
	var species: Dictionary=FarmFishing.ecology().get("species",{})
	if catalog is Dictionary:
		for id in species:
			if catalog.has(id): out.append(str(id))
	out.sort()
	return out
const FISHING_SITE_NAMES={"farm_pond":"农场池塘","coast_pond":"海岸鱼塘","shrine_spring":"神社泉水","lake_shore":"天镜湖","pond":"池塘","river":"河","lake":"湖","sea":"海","stream":"溪流","hotspring":"温泉","underground":"地下河"}
func _fishing_sites_view(clock)->Array:
	var out=[];var current=clock.snapshot()
	for id in _fishing_sites():
		var site=_fishing_sites()[id];var reason=""
		if not current.pending.is_empty():reason="day_end_pending"
		elif fishing_session!=null or battle_arena!=null:reason="session_active"
		else:
			var prepared=_prepare_fishing(clock,id,int(ledger.resource_snapshot().committed_seq)+1,false)
			if not prepared.ok:reason=prepared.error
		out.append({"id":id,"name":FISHING_SITE_NAMES[id],"position":site.position.duplicate(),"reach":site.reach,"can_cast":reason=="","blocked_reason":reason,"has_rod":(_rod_item()!="" if _is_clear_farm() else _quantity("rod")>0),"bait_quantity":_quantity("bait"),"stamina_cost":2,"bait_effect_implemented":true,"bait_wait_multiplier":FarmFishing.BAIT_WAIT_MULTIPLIER,"bait_policy_status":"provisional_tuning","can_cast_with_bait":reason=="" and _quantity("bait")>0,"bait_blocked_reason":reason if reason!="" else "bait_required" if _quantity("bait")<1 else "","provisional_policy":true})
	return out

# Presentation redaction is separate from the complete authoritative stored receipt.
func _public_result(stored:Dictionary)->Dictionary:
	var result=stored.duplicate(true)
	result.erase("start_context")
	if result.get("action") is String and result.action=="fish_finish" and not result.get("caught",false):result.erase("catch_context")
	return result
func _fish_terminal_receipt(result:Dictionary)->Dictionary:
	var terminal=result.duplicate(true)
	for field in ["acquisitions","catch_context","action","achievements","treasure_item","stamina_cap"]:terminal.erase(field)
	return terminal
func _valid_fishing_links(s:Dictionary,identity:String,protocol:Dictionary,day:int)->bool:
	var state=s.fishing_state;var latest_seq=0;var latest={};var contexts={}
	for context in [state.active,state.last]:
		if context.get("origin") is String and context.origin=="source_farm":
			if int(context.cast_context.day)>day:return false
			contexts[context.session_id]=context
	for op in s.commands:
		var seq=int(op.substr(4));var result=s.commands[op].result.duplicate(true)
		result.erase("achievements");result.erase("stamina_cap")
		var action=result.get("action","")
		if not action is String:continue
		if result.has("fishing_context") and action!="fish_start":return false
		if action=="fish_free_slot":
			if not _valid_discard_receipt(result,seq,state,identity):return false
		if action=="fish_start" and seq<int(state.policy_start_seq):
			if result.size()!=2 or not Ledger._keys(result,["action","session_id"]) or not FarmFishing.legacy_session_id(result.get("session_id")):return false
		if result.has("start_context") and action!="fish_start":return false
		if action=="fish_start" and seq>=int(state.policy_start_seq):
			if result.size()!=4 or not Ledger._keys(result,["action","session_id","fishing_context","start_context"]):return false
			var context=result.start_context
			if not FarmFishing.validate_context(context,identity,seq) or not FarmFishing.context_policy_matches(context,state) or int(context.start_seq)!=seq or int(context.cast_context.day)>day or not result.session_id is String or result.session_id!=context.session_id:return false
			if Ledger._encode(result.fishing_context)!=Ledger._encode(FarmFishing.presentation(context,false)):return false
			if contexts.has(context.session_id) and Ledger._encode(contexts[context.session_id])!=Ledger._encode(context):return false
			contexts[context.session_id]=context
		var terminal=_fish_terminal_receipt(result)
		if terminal.is_empty() or not _valid_last_fish(terminal):continue
		if seq>=int(state.policy_start_seq):
			if not FarmFishing.result_species(result,seq,state,identity).ok:return false
			if terminal.caught:
				if not result.get("acquisitions") is Array or result.acquisitions.size()!=FarmFishing.catch_items(result.catch_context,terminal,identity).size():return false
			elif result.has("acquisitions"):return false
			var context=result.catch_context
			if int(context.cast_context.day)>day:return false
			if contexts.has(context.session_id) and Ledger._encode(contexts[context.session_id])!=Ledger._encode(context):return false
			contexts[context.session_id]=context
		if seq>latest_seq:latest_seq=seq;latest={"terminal":terminal,"context":result.get("catch_context",{})}
	for context in contexts.values():
		if int(context.start_seq)>int(protocol.compacted_through):
			var start=s.commands.get("seq:%d"%int(context.start_seq),{}).get("result",{})
			if not start.get("action") is String or start.action!="fish_start" or Ledger._encode(start.get("start_context"))!=Ledger._encode(context):return false
	if latest_seq>0:
		if Ledger._encode(latest.terminal)!=Ledger._encode(s.last_fish):return false
		if latest_seq>=int(state.policy_start_seq) and (Ledger._encode(latest.context)!=Ledger._encode(state.last) or int(state.last_binding.finish_seq)!=latest_seq):return false
	elif state.last.get("origin") is String and state.last.origin=="source_farm" and int(state.last_binding.finish_seq)>int(protocol.compacted_through):return false
	return true

func _fishing_recovery()->Dictionary:
	var projection={"available":false,"session_id":"","blocked_reason":"no_rejected_catch","candidates":[]}
	if fishing_session==null or _fish_capacity_rejected=="":return projection
	var terminal=fishing_session.snapshot().result
	if not terminal.get("caught",false) or terminal.session_id!=_fish_capacity_rejected:return projection
	projection.session_id=_fish_capacity_rejected
	var context=_fishing_private_cache
	if not context.is_empty():
		var capacity=ledger.preview_resources({},{"items":FarmFishing.catch_items(context,terminal,_save_id)},_bag_limit(_snapshot()))
		if capacity.ok:projection.blocked_reason="capacity_available";return projection
	var state=ledger.resource_snapshot();var definitions=Config.items();var metadata=Config.survival_items()
	for i in state.slots.size():
		var slot=state.slots[i]
		if Survival.protected_item(slot.id,definitions[slot.id],metadata.get(slot.id,{})):continue
		projection.candidates.append({"slot_index":i,"item_id":slot.id,"name":definitions[slot.id].name,"content_id":Economy.item_metadata(slot.id).get("content_id"),"quality":int(slot.quality),"quantity":int(slot.quantity)})
	projection.available=not projection.candidates.is_empty();projection.blocked_reason="" if projection.available else "no_disposable_stack"
	return projection

func _valid_discard_receipt(result:Dictionary,seq:int,state:Dictionary,identity:String)->bool:
	if result.size()!=3 or not Ledger._keys(result,["action","session_id","discarded"]) or not result.get("session_id") is String or not result.get("discarded") is Dictionary:return false
	var prefix="fish:"+identity.sha256_text().substr(0,16)+":";var sid=result.session_id
	if not sid.begins_with(prefix):return false
	var start=sid.substr(prefix.length())
	if not start.is_valid_int() or str(int(start))!=start or int(start)<int(state.policy_start_seq) or int(start)>=seq:return false
	var item=result.discarded;var definitions=Config.items()
	if item.size()!=5 or not Ledger._keys(item,["slot_index","id","name","quality","quantity"]) or not Ledger._integer(item.get("slot_index"),0,47) or not item.get("id") is String or not definitions.has(item.id) or not item.get("name") is String or item.name!=definitions[item.id].name or not Ledger._integer(item.get("quality"),0,3) or not Ledger._integer(item.get("quantity"),1,definitions[item.id].get("stack_max",1 if definitions[item.id].get("tool",false) else 99)):return false
	return not Survival.protected_item(item.id,definitions[item.id],Config.survival_items().get(item.id,{}))

func boat_trader_status() -> Dictionary:
	if not _is_clear_farm() or ledger == null: return {}
	var d = _domains_for_tick()
	if not d.get("ok", false): return {}
	var cfg := BoatTraderConfig.all()
	var snap: Dictionary = d.clock.snapshot()
	var cal: Dictionary = d.clock.calendar()
	var day := int(snap.day)
	var minute := int(floor(_village_precise_minute(d.clock)))
	var weather := str(snap.weather)
	var festival := _festival_id(cal, day)
	var rt := BoatTraderDomain.route_for(cfg, _save_id, day)
	var tstate := BoatTraderDomain.normalized_state(_sfield("trader", {}))
	var bought := BoatTraderDomain.effective_bought(tstate, day)
	var offers := []
	for row in BoatTraderDomain.manifest_for(cfg, _save_id, day):
		var id := str(row.item)
		var bq := int(bought.get(id, 0))
		var left := maxi(0, int(row.max_stock) - bq)
		var o: Dictionary = row.duplicate(true)
		o["name"] = Config.item_name(id)
		o["bought"] = bq
		o["left"] = left
		o["order_quote"] = BoatTraderDomain.order_quote(cfg, int(row.buy), 1)
		offers.append(o)
	var order: Dictionary = tstate.get("order", {}).duplicate(true)
	if not order.is_empty():
		order["item_name"] = Config.item_name(str(order.item))
		order["ready"] = int(order.visits) >= 1
	var expired: Dictionary = tstate.get("expired", {}).duplicate(true)
	if not expired.is_empty():
		expired["item_name"] = Config.item_name(str(expired.item))
	var layout := BoatTraderConfig.harbor_layout()
	return {
		"scheduled": BoatTraderDomain.is_scheduled_day(cfg, day, weather, festival),
		"docked": BoatTraderDomain.is_docked(cfg, day, minute, weather, festival),
		"open": BoatTraderDomain.is_shop_open(cfg, day, minute, weather, festival),
		"near": _site_near(BoatTraderConfig.site_id()),
		"day": day, "minute": minute, "season": str(cal.season), "weather": weather, "festival": festival,
		"route": rt, "route_name_key": BoatTraderConfig.route_name_key(rt),
		"flag_art": BoatTraderConfig.route_flag_art(rt),
		"offers": offers, "order": order, "expired": expired,
		"dialogues": BoatTraderConfig.dialogue_keys(rt, str(cal.season), _save_id, day),
		"layout": layout,
		"npc_portrait": BoatTraderConfig.art("npc_portrait"),
	}

func boat_trader_calendar(start_day: int) -> Dictionary:
	if not _is_clear_farm() or ledger == null: return {}
	var d = _domains_for_tick()
	if not d.get("ok", false): return {}
	var cfg := BoatTraderConfig.all()
	var today := int(d.clock.snapshot().day)
	var weather_today := str(d.clock.snapshot().weather)
	var forecast := str(d.clock.forecast())
	var tstate := BoatTraderDomain.normalized_state(_sfield("trader", {}))
	var order: Dictionary = tstate.get("order", {})
	var order_item_name := Config.item_name(str(order.get("item", ""))) if not order.is_empty() else ""
	var parcel_day := -1
	var parcel_ready := false
	if not order.is_empty():
		parcel_ready = int(order.get("visits", 0)) >= 1
		var start_off := 0 if parcel_ready else 1
		for off in range(start_off, 60):
			var cand := today + off
			if not parcel_ready and cand <= int(order.get("ordered_day", 0)):
				continue
			var ccal := {"season": ["spring","summer","autumn","winter"][((cand - 1) / 28) % 4], "day": (cand - 1) % 28 + 1}
			var cfest := _festival_id(ccal, cand)
			var cw := weather_today if cand == today else (forecast if cand == today + 1 else "")
			if BoatTraderDomain.is_scheduled_day(cfg, cand, cw, cfest):
				parcel_day = cand
				break
	var days := {}
	for i in 28:
		var dd := start_day + i
		var cal := {"season": ["spring","summer","autumn","winter"][((dd - 1) / 28) % 4], "day": (dd - 1) % 28 + 1}
		var fest := _festival_id(cal, dd)
		var w := ""
		if dd < today: w = d.clock._weather_for(dd)
		elif dd == today: w = weather_today
		elif dd == today + 1: w = forecast
		var raw_ok: bool = BoatTraderDomain.is_scheduled_day(cfg, dd, "", fest)
		var storm_skip: bool = raw_ok and (w in cfg.get("schedule", {}).get("skip_weathers", []))
		if raw_ok:
			days[dd] = {
				"boat": true,
				"storm_skip": storm_skip,
				"package": parcel_day == dd and not storm_skip,
				"package_ready": parcel_ready and parcel_day == dd and not storm_skip,
				"order_item": order_item_name,
				"order_qty": int(order.get("qty", 0)),
			}
	return days

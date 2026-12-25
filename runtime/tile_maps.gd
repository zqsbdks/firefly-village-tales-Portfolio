extends RefCounted
## 图块版地图登记表（地图格式见 docs/systems/地图格式.md）：正式游戏认得的图块版地图和登记时的地图指纹，
## 以及从地图场景里读出的存档相关资料（大小、挡路、门和出口、到达点）。会话用它存玩家改动、在图块版地图之间换图。
## 2026-11-06 起正式世界是 22 张正式地图的色块灰盒：正式农场（farm，tools/art/farm_formal/）和其余 21 张（tools/art/map_grid/scenes/），
## 地图编号就是区域编号（clear_world.gd 的 AREAS），走边上的出口来回；测试村中心和测试农场退出世界（文件留着）。室内样例只给测试用。
## 2026-11-07 加了 28 间村民住家、店铺、学校等的色块室内（room_xxx，同在 tools/art/map_grid/scenes/），从外面的门进出。
## 指纹变了说明存档相关的格改了（能耕、能放置的格）：先定旧档里的改动怎么处理，再更新这里的指纹（同 ClearMap 指纹的规矩）。

const Defs := preload("res://tools/art/map_format/map_defs.gd")
const MapRules := preload("res://runtime/map_rules.gd")

const MAPS := {
	"room_office_2f": {"scene": "res://tools/art/map_grid/scenes/room_office_2f.tscn", "fingerprint": "9be86aec58d48aaf37e878a4d03279ad4979c33796d89aaf047d45a518cffb06"},
	"room_school_2f": {"scene": "res://tools/art/map_grid/scenes/room_school_2f.tscn", "fingerprint": "749f7d5774af2732bc10b828629fb85c7b825f676f808c24fe156c964778f420"},
	"room_repair_2f": {"scene": "res://tools/art/map_grid/scenes/room_repair_2f.tscn", "fingerprint": "9954604e54aaaed1b3f3f83782f7f8642357b2607d6353322776a4003bea5767"},
	"room_research_2f": {"scene": "res://tools/art/map_grid/scenes/room_research_2f.tscn", "fingerprint": "e8c2f2e1768c22544d0d1c22a0178b1e8bd555a9005534ab6fa8fedfe03fc330"},
	# 2026-11-15 地图检查修复（地图-05、18、20、21、22、27）：户外图收边（图边、林边一格缝封成林子、灌木、礁石）、潮音滩和御岳加摆设、天镜湖岛上加码头，
	# 封掉的草地原来能放东西，18 张图指纹重算（界面从不存别的图的玩家改动，旧档没有这些图的改动）。
	# 2026-11-11 农场改版（牧棚、池塘和野草地改形），指纹重算。
	"farm": {"scene": "res://tools/art/farm_formal/farm_formal_graybox.tscn", "fingerprint": "8bf8a650e66a245920705cedefed7a62efe7906fed6da0701e326e9f5aeb0deb"},
	# 2026-11-11 商店街改版（圆角广场、神木、路灯摆设、小公园、步道），指纹重算（界面从不存别的图的玩家改动，旧档没有商店街的改动）。
	# 2026-11-17 房子重画后商店街存档相关的格变了，指纹重算（旧指纹 f442893e9e4cfe6183a344d02f673decd81abc06ea07d6a9b88aff6840771f59；用户定全部用最新版、旧档可作废：
	# 旧档里这张图的玩家改动读档时指纹不符就不放回，见 game_session.tile_map_changes，不另做迁移）。
	# 2026-11-22 商店街从零重做（100×80，河湾广场；用户：“这商店街你可以完全重置”），指纹重算（旧指纹 250b690c…；旧档这张图的改动指纹不符不放回）。
	# 2026-11-23 商店街换成第二版（照一屏试做推到全图的候选 A，96×76，土崖图块；用户：“直接换正式格式”），指纹重算（旧指纹 bae7d051…；旧档这张图的改动指纹不符不放回）。
	"shop_street": {"scene": "res://tools/art/map_grid/scenes/shop_street.tscn", "fingerprint": "3d28e6a1e934f604349deccad1609068a34aff3ba4382a8aa0745e31189ba172"},
	# 2026-11-11 樱坂两道石垣开三个口子、铺小路，小路格不能放东西，指纹重算（界面从不存别的图的玩家改动，旧档没有樱坂的改动）。
	# 2026-11-24 樱坂照效果图换成第二版正式格式（通用脚本 outdoor_v2：樱花坡道、灰石矮石垣七个石阶口、操场、实验田、池塘石岸），指纹重算（旧指纹 23e4a77b…；旧档这张图的改动指纹不符不放回）。
	"sakurazaka": {"scene": "res://tools/art/map_grid/scenes/sakurazaka.tscn", "fingerprint": "2488cccd71ebc996e04cd2193239a5701c0ba393cdf180688d9853ba353fe345"},
	# 2026-11-24 风铃巷照效果图与设计说明换成第二版正式格式（第二轮：3 格规整 S 形石板主巷、填满空草地与树团、加厚北林缘、放大染布架、7 栋风铃），指纹重算（旧指纹 2f7a2daf…；旧档这张图的改动指纹不符不放回）。
	"furinkoji": {"scene": "res://tools/art/map_grid/scenes/furinkoji.tscn", "fingerprint": "9518d2ec9e23fdf304f79e9995fbf29c5f50d0743807f186e07a15b5ea60143f"},
	"tadokoro_ranch": {"scene": "res://tools/art/map_grid/scenes/tadokoro_ranch.tscn", "fingerprint": "6cd9e587897619496093b8ee342da020e8ae4b8016e9d93cef36952daf4c163b"},
	"cicada_forest": {"scene": "res://tools/art/map_grid/scenes/cicada_forest.tscn", "fingerprint": "baf170cf9dfb702d75df3ec1ef5a96f95d4cdc02034d24a4660541a1854d2e81"},
	# 2026-11-16 海岸线改成曲折不规则（海面层），岸边沙、海格和礁石变了，指纹重算；2026-11-17 单块礁石只挡底边、靠水的格改成海，再算一次（界面从不存别的图的玩家改动，旧档没有这张图的改动）。
	"shiomi_harbor": {"scene": "res://tools/art/map_grid/scenes/shiomi_harbor.tscn", "fingerprint": "9b6e225d3bb78f4e389cdbb1ce9d6ffe0b43bce5803ad9e0db1ba3f2e4bc4e0d"},
	# 2026-11-16 海岸线改成曲折不规则（海面层），岸边沙、海格和礁石变了，指纹重算（界面从不存别的图的玩家改动，旧档没有这张图的改动）。
	"shionone_beach": {"scene": "res://tools/art/map_grid/scenes/shionone_beach.tscn", "fingerprint": "d41b578f75298fbf499a0dae912b03607d0298a354b52c30a5e30b40ca306001"},
	# 2026-11-24 御岳（清源神社）照效果图换成第二版正式格式（通用脚本 outdoor_v2，参道石灯笼、两座鸟居、狛犬、手水舍、惊蛰宫遗址、椎树林），指纹重算（旧指纹 b069fab6…；旧档这张图的改动指纹不符不放回）。
	"misake": {"scene": "res://tools/art/map_grid/scenes/misake.tscn", "fingerprint": "c75de98a893b69f8935504d823eb61c0c12e8e8eb4cc8b8653b01919b626f195"},
	"hinata_slope": {"scene": "res://tools/art/map_grid/scenes/hinata_slope.tscn", "fingerprint": "90486289a8c0faee08b3841c11b82cefb3e7a0d53fe15bbce25b9e4415725e85"},
	"bamboo_grove": {"scene": "res://tools/art/map_grid/scenes/bamboo_grove.tscn", "fingerprint": "2aae2d317aba3db0cfab418db2b34e2b47cfc761e25fe04b6320475467c61450"},
	"cloud_onsen": {"scene": "res://tools/art/map_grid/scenes/cloud_onsen.tscn", "fingerprint": "1dd653a241f529ebd53a3a7c30d41f704bd835b4c680596bdc1576238c528554"},
	"bus_stop": {"scene": "res://tools/art/map_grid/scenes/bus_stop.tscn", "fingerprint": "531cb2e9a7dba3a67821541e51f6411e98268f7f0d920f94dff276cbe49e7a65"},
	# 2026-11-16 海岸线改成曲折不规则（海面层），岸边沙、海格和礁石变了，指纹重算（界面从不存别的图的玩家改动，旧档没有这张图的改动）。
	# 2026-11-24 潮风坂照效果图与主管验收意见换成第二版正式格式（通用脚本 outdoor_v2，连绵海边草坡、2 格宽之字石阶、圆石底座观景台、有机成团防风黑松林、海边石堤），指纹重算（旧指纹 db05e977…；旧档这张图的改动指纹不符不放回）。
	"sea_slope": {"scene": "res://tools/art/map_grid/scenes/sea_slope.tscn", "fingerprint": "9f9f8b6c7294e8a0ab8b558ce50fa99e1954559223276743c1fe471da923bafa"},
	"jizo_path": {"scene": "res://tools/art/map_grid/scenes/jizo_path.tscn", "fingerprint": "7307c99ff7e471872d26a934d9d002e0d433fd86d3a5cbdc951ce2dc7510de7c"},
	"kyokyoku_trail": {"scene": "res://tools/art/map_grid/scenes/kyokyoku_trail.tscn", "fingerprint": "48cc572db26b16caeef147ef5443bd28ab1bfba712106036606d8bf5a34d4851"},
	# 2026-11-24 芦花栈道第二版（第二轮：新绘四季大团芦苇丛密叠铺满湿地、自然泥岸水道与萤川踏石、4 段长直栈道配连续原木栏杆、东西草地装饰树团与花石组），指纹重算（旧指纹 9ae8c3b4…；旧档这张图的改动指纹不符不放回）。
	"reed_boardwalk": {"scene": "res://tools/art/map_grid/scenes/reed_boardwalk.tscn", "fingerprint": "ab795686d0204cae2b910c14e24928bec9e3389d58c15186105b2f81f77f4eea"},
	"cedar_forest": {"scene": "res://tools/art/map_grid/scenes/cedar_forest.tscn", "fingerprint": "28362adf85580c7a5baaeb156980cc6e8ba18a0845764eb59e90798a9a195ecd"},
	"mirror_lake": {"scene": "res://tools/art/map_grid/scenes/mirror_lake.tscn", "fingerprint": "038078358766c1e1696d31bc8e568f4cd914626746e05e116b4d14269e920f02"},
	"star_crater": {"scene": "res://tools/art/map_grid/scenes/star_crater.tscn", "fingerprint": "77508cf1d2ad713a57f901f84b2030f067dc98b4a0379ab8d9887588455df13c"},
	"aoba_gorge": {"scene": "res://tools/art/map_grid/scenes/aoba_gorge.tscn", "fingerprint": "12ce37e0962ec5b8ec7894cee5dffc62c8d40ca58fa29fc345616343f3992114"},
	"underground_stream": {"scene": "res://tools/art/map_grid/scenes/underground_stream.tscn", "fingerprint": "2db90fc528caf61ef57fa508658bb56bc57ebdd1a7070649372450eee04ca836"},
	# 2026-11-09 按住户重做格局，两层的加二楼 room_<户>_2f（楼梯口换图），护林员小屋加阁楼；指纹全部重算（屋里玩家不能放东西，旧存档没有这些图的改动）。
	# 村民住家、店铺、学校等的色块室内（2026-11-07，tools/art/map_grid/maps_interiors.py）。
	"room_asakura": {"scene": "res://tools/art/map_grid/scenes/room_asakura.tscn", "fingerprint": "b202640b03382f8d5ccfed2e89bdc81e2c1f93f45c130200cb3cf774610529de"},
	"room_asakura_2f": {"scene": "res://tools/art/map_grid/scenes/room_asakura_2f.tscn", "fingerprint": "bd1af54fc55eb23f642355c79a10593808f271427a69f68e1a91f7224d737b74"},
	"room_boat": {"scene": "res://tools/art/map_grid/scenes/room_boat.tscn", "fingerprint": "349a7f23b74e7f9a19fc644dcbcc18637760482ecd24531c0a73676517b12fc4"},
	"room_bug_shop": {"scene": "res://tools/art/map_grid/scenes/room_bug_shop.tscn", "fingerprint": "f46245a6525661ca2fe09da897aa6aedacc0e2a00d1a6842243a2df236a7e91f"},
	"room_carpenter": {"scene": "res://tools/art/map_grid/scenes/room_carpenter.tscn", "fingerprint": "10be4c8a06775d41a45778e6f2d93575fc257377450f6ec700ae950f08a42131"},
	"room_clinic": {"scene": "res://tools/art/map_grid/scenes/room_clinic.tscn", "fingerprint": "62319af17acb3f9ba22fd299b8eb1c30c075cee5535e3df9655dc4605f58ee46"},
	"room_clinic_2f": {"scene": "res://tools/art/map_grid/scenes/room_clinic_2f.tscn", "fingerprint": "0a39dbbe213e7dee696785dcf169f28ed2d23f80aebfdbe094b65cafdd25ca29"},
	"room_dyework": {"scene": "res://tools/art/map_grid/scenes/room_dyework.tscn", "fingerprint": "86b3d48561921133bb1c4e61a51ad6b07c5a90ab815aa074ab41a4408749de0c"},
	"room_dyework_2f": {"scene": "res://tools/art/map_grid/scenes/room_dyework_2f.tscn", "fingerprint": "dc973d7440f71c80bb368923b8549397bacf40300b909952d8605d73db7c22fe"},
	"room_forester": {"scene": "res://tools/art/map_grid/scenes/room_forester.tscn", "fingerprint": "0f1a97cc288944746f7af34065d4ce533846ee0f38aa20de3b9e9f45b1f87d45"},
	"room_grocery": {"scene": "res://tools/art/map_grid/scenes/room_grocery.tscn", "fingerprint": "bbfa874aaa7467fd1b506bbbb39ace2367c8c862750ab6d335c9945cea56508a"},
	"room_grocery_2f": {"scene": "res://tools/art/map_grid/scenes/room_grocery_2f.tscn", "fingerprint": "4f05c9bebf3704ea065a48105e87a9169f1b88665c1af290c3b9441808f30c04"},
	"room_hall": {"scene": "res://tools/art/map_grid/scenes/room_hall.tscn", "fingerprint": "a1f946af32c5f4cc990c7795bacaa824c73fbe9d8c0cb2dfd2af78b65bf0a5bc"},
	"room_hamano": {"scene": "res://tools/art/map_grid/scenes/room_hamano.tscn", "fingerprint": "5769040df684b67321e197736104570d657e28476074dd62883f1c375b35ead0"},
	"room_kashiwagi": {"scene": "res://tools/art/map_grid/scenes/room_kashiwagi.tscn", "fingerprint": "14e4439b0b2f271aa0d892c3d808142a5c00684fac707ff1c28a28a1551c46d8"},
	"room_kashiwagi_2f": {"scene": "res://tools/art/map_grid/scenes/room_kashiwagi_2f.tscn", "fingerprint": "3a7a3eb138a4513077c01799115c267a58c33acb933e5c5ae8002e1d8c54d792"},
	"room_katayama": {"scene": "res://tools/art/map_grid/scenes/room_katayama.tscn", "fingerprint": "f44d86e5242ff41caa0e0c9cf6f78bd38a74d663c4e8b81560d57e8b3af483f1"},
	"room_kuno": {"scene": "res://tools/art/map_grid/scenes/room_kuno.tscn", "fingerprint": "a176db224928fdae01129194f51503e68928f5b260fb7ef03cf9c682898baab7"},
	"room_kuze": {"scene": "res://tools/art/map_grid/scenes/room_kuze.tscn", "fingerprint": "0db587d71e7e535d7f25b896468359a92cca54ff8c09f2fe8b220532be9b8197"},
	"room_mayor": {"scene": "res://tools/art/map_grid/scenes/room_mayor.tscn", "fingerprint": "049b8ca4cb6f13100d1bcecd687e64e11853a0592c6d17b433e5fec9aa4ffca3"},
	"room_nomura": {"scene": "res://tools/art/map_grid/scenes/room_nomura.tscn", "fingerprint": "9be30bdfc3abb3709ba1301b2e9ce99b4250c1e9de4b38ba051abb4175bbcefc"},
	"room_nomura_2f": {"scene": "res://tools/art/map_grid/scenes/room_nomura_2f.tscn", "fingerprint": "52be3b306bc0b92ddebb8ed8a0f212ad174566447a99365f7684cb61d091ead9"},
	"room_office": {"scene": "res://tools/art/map_grid/scenes/room_office.tscn", "fingerprint": "3c3950249d17eb87148c7f3d0890203acde558449ccbeab52e2d9f379e147090"},
	"room_post": {"scene": "res://tools/art/map_grid/scenes/room_post.tscn", "fingerprint": "b8fd6eba4fd2442537097a1b897c93c609638ccd44a99ee67a3a63e42270e491"},
	"room_onsen_bath": {"scene": "res://tools/art/map_grid/scenes/room_onsen_bath.tscn", "fingerprint": "47f4ce681cfc3d5bedf49963c05c8c1fe89a0b3b7a4291281062caea0cc45e15"},
	"room_onsen_men": {"scene": "res://tools/art/map_grid/scenes/room_onsen_men.tscn", "fingerprint": "cb37e10573710a30dae148da3f52f94d120773bf0a01ead0fce65ce2c37718b8"},
	"room_onsen_men_change": {"scene": "res://tools/art/map_grid/scenes/room_onsen_men_change.tscn", "fingerprint": "263e5f182267364be50ee40f07c85a8ad08e8c727c1a0a505825b1031f16e782"},
	"room_onsen_women_change": {"scene": "res://tools/art/map_grid/scenes/room_onsen_women_change.tscn", "fingerprint": "39a0117d53fed8d324282645e364296bf6b677c8ee77f9c7a1a866c5f7987c8a"},
	"room_onsen_women": {"scene": "res://tools/art/map_grid/scenes/room_onsen_women.tscn", "fingerprint": "d95093456f86ca7884cf77cc92badaac49ef4aac8b8cc778efee655634f40e09"},
	"museum_1f": {"scene": "res://tools/art/map_grid/scenes/museum_1f.tscn", "fingerprint": "d80eab803e144919eeda7757631e4a4bf607f0eb67b792198ec832b89822c5b2"},
	"museum_2f": {"scene": "res://tools/art/map_grid/scenes/museum_2f.tscn", "fingerprint": "7bd7bfe34a985239fd1aa6b4407a8bf6fa85a130e773450b4e9d6817512213fe"},
	"museum_aquarium": {"scene": "res://tools/art/map_grid/scenes/museum_aquarium.tscn", "fingerprint": "6a22aa1dcb1cf64c7385af5eb9798b5dcf732d44b4cdd3dbba93d6eb7e0e4719"},
	"bug_tower_1f": {"scene": "res://tools/art/map_grid/scenes/bug_tower_1f.tscn", "fingerprint": "3ef145e437bc5f27b1e92701627440ff42d7befc064e2a6591366b2d97dc67c4"},
	"bug_tower_2f": {"scene": "res://tools/art/map_grid/scenes/bug_tower_2f.tscn", "fingerprint": "c40ec5ce0295375ee7adc858370da8f79ca49dc316d627fa5955d09872d02d7f"},
	"bug_tower_3f": {"scene": "res://tools/art/map_grid/scenes/bug_tower_3f.tscn", "fingerprint": "ea09c4c9bfb34cdf5fdf7a52365d5514fefdcec8949a44d1d2b3a173aae08c66"},
	"bug_tower_4f": {"scene": "res://tools/art/map_grid/scenes/bug_tower_4f.tscn", "fingerprint": "cf9f0f7a6ac3c27e49252e085da2d856a29b633c8a39e76ca1766ac0ecb678db"},
	"bug_tower_5f": {"scene": "res://tools/art/map_grid/scenes/bug_tower_5f.tscn", "fingerprint": "a67aea7d7b39df2dcd87ae7dda2d212fd91699409dab4e95ac329a595f827812"},
	"bug_tower_6f": {"scene": "res://tools/art/map_grid/scenes/bug_tower_6f.tscn", "fingerprint": "fbc7d01f5edeada609d704c46dc27d320c1897a9cca10770a12b3023c311377a"},
	"bug_tower_7f": {"scene": "res://tools/art/map_grid/scenes/bug_tower_7f.tscn", "fingerprint": "b3148143168af484bd90f1ce693e0f76089e7ec2896906b6d6cb2b9a859c185f"},
	"bug_tower_8f": {"scene": "res://tools/art/map_grid/scenes/bug_tower_8f.tscn", "fingerprint": "b55c6271526a78bbc95540be9ec287d9b85d06cddd19a4b9db52968b8dfefab9"},
	"bug_tower_9f": {"scene": "res://tools/art/map_grid/scenes/bug_tower_9f.tscn", "fingerprint": "23d6b95ac13fe7d402e9b7f945a3d80cc6d86d14ef8e162d15dad94f36da5e44"},
	"bug_tower_10f": {"scene": "res://tools/art/map_grid/scenes/bug_tower_10f.tscn", "fingerprint": "00be87fc6691ebcc5be2f128dc276063143b8ce339df15ae507d7c9e3faf6351"},
	"room_ranch": {"scene": "res://tools/art/map_grid/scenes/room_ranch.tscn", "fingerprint": "7c43aae94b98704bb25e522b33ebbcbf656b738447a1c71776f09749b56d2975"},
	"room_ranch_2f": {"scene": "res://tools/art/map_grid/scenes/room_ranch_2f.tscn", "fingerprint": "d46739cde75ec65f0a6f9d5d279806fb2054f64af739afdb91e8786ae6d602bb"},
	"room_repair": {"scene": "res://tools/art/map_grid/scenes/room_repair.tscn", "fingerprint": "5a19b9a09097f5317f84dd8c6a7034a6abd36914b94f8d909a713742d52bd1d4"},
	"room_research": {"scene": "res://tools/art/map_grid/scenes/room_research.tscn", "fingerprint": "cb760f741469a2aaaabe76b31520db3f408ef68b17ac50785af34adddcde0685"},
	"room_restaurant": {"scene": "res://tools/art/map_grid/scenes/room_restaurant.tscn", "fingerprint": "4d7d539f3d78c9a6b0b0e1185b2b16189bd9ecaf6c04db76e7c3f1abab89e551"},
	"room_restaurant_2f": {"scene": "res://tools/art/map_grid/scenes/room_restaurant_2f.tscn", "fingerprint": "d695addda768239c857757a23f2f5dd0fede57e209ab2fb7658b38d5943350cd"},
	"room_saegusa": {"scene": "res://tools/art/map_grid/scenes/room_saegusa.tscn", "fingerprint": "f3aeeb4190be449bd84aa384dd0e7fcec68365cb7f5d88e69ee98a1b0e979ebb"},
	"room_school": {"scene": "res://tools/art/map_grid/scenes/room_school.tscn", "fingerprint": "b84e7cd4fa2c48070d07a904bc610d7604b45f7c3cc0cb0df7c0431411c70bbf"},
	"room_shared": {"scene": "res://tools/art/map_grid/scenes/room_shared.tscn", "fingerprint": "2c86bd93820ae2b6be2ed321a915f37094b72a522cfcc7f2553eeb5175a18dcd"},
	"room_shared_2f": {"scene": "res://tools/art/map_grid/scenes/room_shared_2f.tscn", "fingerprint": "17c922129539667ebfbb74dfbbb404a1956af4c6cedddef9952783ce88486509"},
	"room_shrine_office": {"scene": "res://tools/art/map_grid/scenes/room_shrine_office.tscn", "fingerprint": "d69674df59dbcc782b01752003dd57d8013bf25447c114e3dec3e0d4e3104b17"},
	"room_smithy": {"scene": "res://tools/art/map_grid/scenes/room_smithy.tscn", "fingerprint": "3610baf89b6c3fc448050a14ad3d69605ced95cfe914f1e58b3e52abcefa6e6b"},
	"room_smithy_2f": {"scene": "res://tools/art/map_grid/scenes/room_smithy_2f.tscn", "fingerprint": "2b5b88de856d0bd1eec590ee4703f8d555d403ecd66c6d4174bb40e041715f9d"},
	"room_takahashi": {"scene": "res://tools/art/map_grid/scenes/room_takahashi.tscn", "fingerprint": "0e5d2de855a995f0ad5feda14b3873ac9b23783900d96747e23595e2b828f2a0"},
	"room_takahashi_2f": {"scene": "res://tools/art/map_grid/scenes/room_takahashi_2f.tscn", "fingerprint": "b20499e06d607a58fe5e2c7920163e4716fdd036e01a0629a27dd0aeb7c5aed8"},
	# 2026-11-23 补做室内：风铃巷两栋空屋
	"room_vacant_tailor": {"scene": "res://tools/art/map_grid/scenes/room_vacant_tailor.tscn", "fingerprint": "587a0f9552bae46f6f8beb19781156701a2eb49f8f4c35de65b612444fb2e5b1"},
	"room_vacant_book": {"scene": "res://tools/art/map_grid/scenes/room_vacant_book.tscn", "fingerprint": "d2d7a786fa1a997575563fa867378ad2e3dacdc4b3c664aeeca06f2201bc64c0"},
	"room_vacant_book_2f": {"scene": "res://tools/art/map_grid/scenes/room_vacant_book_2f.tscn", "fingerprint": "17c751b9c44e130d5db3a0f6d4c7b99e16c95bdac43252ab49dc7a6642ed336f"},
	"room_vacant_puppet": {"scene": "res://tools/art/map_grid/scenes/room_vacant_puppet.tscn", "fingerprint": "ae0ff23b6e37a7394807653c9ce01fe595e83e0231ed366f648465648042f3c8"},
	"room_fruit_store": {"scene": "res://tools/art/map_grid/scenes/room_fruit_store.tscn", "fingerprint": "cfb6e1fc3eae1992be656f9e5e2d271b25aa4ac58f1093eb7c19249db59ba5fa"},
	"room_ranch_barn": {"scene": "res://tools/art/map_grid/scenes/room_ranch_barn.tscn", "fingerprint": "87292aae11f9f4c9b6f4b0aa7ccd7acb7374d68904a2807d9045779bdc939cbe"},
	"room_hay_shed": {"scene": "res://tools/art/map_grid/scenes/room_hay_shed.tscn", "fingerprint": "2ed41e2dc2c9144723c8045921e5d81805f8002be4f90fae07d07b1baa6b02ae"},
	# 升级与修复建筑的室内（2026-11-09，tools/art/map_grid/maps_upgrade_rooms.py）：温室、牧棚扩建前后、惊蛰宫三殿。
	"greenhouse": {"scene": "res://tools/art/map_grid/scenes/greenhouse.tscn", "fingerprint": "0c544d5058b1c44fdff84ac196ad52c5fb0fe9223f1cfee11965fb03a50f3b7c"},
	"barn": {"scene": "res://tools/art/map_grid/scenes/barn.tscn", "fingerprint": "47bc976576a013c268aa8e088604acb8d3c3b615b7fae4f3b4458ff27e83f25c"},
	"barn_big": {"scene": "res://tools/art/map_grid/scenes/barn_big.tscn", "fingerprint": "f1e40c80263186554845dd61db4cc1198c7843c10c94871807789a7c70fd872c"},
	"temple_haiden": {"scene": "res://tools/art/map_grid/scenes/temple_haiden.tscn", "fingerprint": "017905eb0681eb491775c89348d1fc0b43c5b7c936594f722244c4f6f49df9c0"},
	"temple_honden": {"scene": "res://tools/art/map_grid/scenes/temple_honden.tscn", "fingerprint": "32eb80d4993f97a504d3c100bef075d153d27d24e229c48f6a82050f7a49e225"},
	"temple_treasury": {"scene": "res://tools/art/map_grid/scenes/temple_treasury.tscn", "fingerprint": "94c7aecc36b384bd42ca608cc8fb3bd253d605e9d68c2e58c6ab3ac55fa23e5a"},
	"interior_demo": {"scene": "res://tools/art/map_format/demo/interior_demo.tscn", "fingerprint": "7fdce7f8322df1bfe0722d5067ea8395a6d90c3f8c261fd00c630c9aeeaf5f8e"},
}
const CHANGE_KEYS := ["map_id", "fingerprint", "floors", "tilled", "placed", "removed", "rooms"]
const TEXTURE_EXT := ["png", "webp", "res"]
## 地面种类里的水（map_defs.gd 的 GROUND.water）和正式游戏的水的种类（clear_world.gd 的钓场对照用）。温泉 2026-11-15 加（云隐温泉的源泉池）。
const WATER_KINDS := ["河", "池塘", "海", "温泉"]
const WATER_IDS := ["river", "pond", "sea", "hotspring"]

static var _facts := {}


static func has(map_id: String) -> bool:
	return MAPS.has(map_id)


## 一张图的存档相关资料，读一次记住（只实例化、不进场景树、不画）：
## size 格数，fingerprint 指纹，blocked 挡路表（每格 1 挡），till 能耕表（每格 1 能耕），water 水面表（每格 0 不是水、1 河、2 池塘、3 海、4 温泉），ground 地面种类表（Defs.GROUND 的序号），points 到达点等 {名字: 位置}，exits 门和出口 [{name, kind, cells, to, point}]（门在房子最下一排，人站在门下一格进门）。
## 地图资料（挡路、水、地面、点位、出口）：先看预先算好的缓存（config/tile_map_facts.bin，见下面“缓存”一节），
## 缓存里没有这张图、或这张图的场景文件变了，才现算（实例化地图，每张 22～400 毫秒，76 张合计约 6.6 秒）。
static func facts(map_id: String) -> Dictionary:
	if _facts.has(map_id):
		return _facts[map_id]
	if not MAPS.has(map_id) or not ResourceLoader.exists(MAPS[map_id].scene):
		return {}
	if cache_hit(map_id):
		_facts[map_id] = _cache.maps[map_id].facts
		return _facts[map_id]
	var out := compute_facts(map_id)
	if not out.is_empty():
		_facts[map_id] = out
	return out


## 现算一张图的资料（不看缓存、不记住）：缓存的重建和核对用。
static func compute_facts(map_id: String) -> Dictionary:
	if not MAPS.has(map_id) or not ResourceLoader.exists(MAPS[map_id].scene):
		return {}
	var root: Node = load(MAPS[map_id].scene).instantiate()
	var out := {"size": root.size, "fingerprint": root.fingerprint(), "blocked": root.blocked_grid(), "till": root.till_grid(), "water": PackedByteArray(), "ground": PackedByteArray(), "wild_trees": root.wild_tree_cells(), "points": {}, "exits": []}
	out.water.resize(root.size.x * root.size.y)
	out.ground.resize(root.size.x * root.size.y)
	var ids: Array = Defs.GROUND.map(func(g): return str(g.id))
	for y in root.size.y:
		for x in root.size.x:
			var g: Dictionary = root.ground().type_at(Vector2i(x, y))
			out.water[y * root.size.x + x] = WATER_KINDS.find(str(g.get("water", ""))) + 1
			# 地面种类（Defs.GROUND 的序号，认不得的记 255）：每天随机刷新的点位挑草地、泥地用（runtime/daily_spots.gd）。
			var k: int = ids.find(str(g.get("id", "")))
			out.ground[y * root.size.x + x] = k if k >= 0 else 255
	for p in root.get_node("点位").get_children():
		out.points[p.point_name] = p.position
	for t in root.get_node("触发点").get_children():
		if t.kind in ["门", "出口"] and t.target_map != "":
			out.exits.append({"name": String(t.name), "kind": t.kind, "cells": t.cells(), "to": t.target_map, "point": t.target_point})
	root.free()
	return out


# ---------------------------------------------------------------- 缓存（2026-11-12，找 bug 会话）
## 开局、读档后第一次取视图要等 7～8 秒，主要是在逐张实例化 76 张地图算上面这些资料。资料只随地图场景和地图格式脚本变，
## 预先算好存成 config/tile_map_facts.bin：{"source": 全局键, "maps": {地图: {"scene": 场景文件 sha256, "facts": 资料}}}。
## 全局键 = 地图格式脚本、地块集资源、建图脚本和本文件的 sha256 合起来；每张图再单独核对场景文件的 sha256。
## 对不上就这张图（全局键对不上就全部）照旧现算，只是慢，结果不会错。测试 clear_farm_tile_map_facts_cache 逐张核对“缓存 = 现算”，
## 改了地图或地图格式脚本以后要重建：Godot_console --headless --path . --script res://tools/art/map_format/build_facts_cache.gd
const CACHE_PATH := "res://config/tile_map_facts.bin"
const SOURCE_DIRS := ["res://tools/art/map_format/", "res://tools/art/map_format/tilesets/", "res://tools/art/map_grid/", "res://tools/art/farm_formal/"]
static var _cache := {}
static var _cache_loaded := false
static var _source_key_memo := ""


## 影响地图资料的脚本和资源文件的合并 sha256（只看 .gd 和 .tres）。
## 2026-11-15 起摆设层的装饰按背景规则表默认挡路：读表模块 map_rules.gd 算进来，规则表只算和挡路有关的部分
## （MapRules.block_fingerprint：图、类别、挡路规则、特例；改名字、互动、说明不用重建缓存）。
static func source_key() -> String:
	if _source_key_memo.is_empty():
		var parts := PackedStringArray()
		parts.append("decor_rules:" + MapRules.block_fingerprint())
		var paths := ["res://runtime/tile_maps.gd", "res://runtime/map_rules.gd"]
		for dir in SOURCE_DIRS:
			var d := DirAccess.open(dir)
			if d == null:
				continue
			for f in d.get_files():
				if (f.ends_with(".gd") or f.ends_with(".tres")) and not _visual_only(f):
					paths.append(dir + f)
		paths.sort()
		for p in paths:
			# 去掉回车再算（2026-11-24）：Windows 上改过的工作区文件可能是 CRLF，同一提交在别的目录算出的键会不一样，缓存全部判过期。
			parts.append(p + ":" + FileAccess.get_file_as_string(p).replace("\r", "").sha256_text())
		_source_key_memo = "
".join(parts).sha256_text()
	return _source_key_memo


## 不影响地图资料的脚本，不算进全局键（2026-11-15）：只管画面的（环境动画、昼夜、房屋特效、横条、铺纹理、影子、灰盒色块）
## 和出图、截图、试玩、检查工具（它们改了地图，场景文件的 sha256 自然会变）。原来连这些也算，11-15 改了麻雀动画
## （map_ambience.gd）没重建缓存，全局键对不上，游戏里每进一张图都现算资料（每张 22～400 毫秒，换图卡一下）。
const VISUAL_ONLY_PREFIXES := ["check_", "capture_", "play_", "record_", "build_", "prepare_", "art_", "house_fx", "house_motion", "house_pinwheel", "house_sway", "map_ambience",
	"map_daynight", "map_env", "map_play", "graybox_view"]
static func _visual_only(file: String) -> bool:
	for p in VISUAL_ONLY_PREFIXES:
		if file.begins_with(p): return true
	return false


static func _load_cache() -> void:
	if _cache_loaded:
		return
	_cache_loaded = true
	_cache = {}
	if not FileAccess.file_exists(CACHE_PATH):
		return
	var data = bytes_to_var(FileAccess.get_file_as_bytes(CACHE_PATH))
	if data is Dictionary and data.get("maps") is Dictionary and str(data.get("source", "")) == source_key():
		_cache = data


## 缓存读得进、全局键对得上。
static func cache_ready() -> bool:
	_load_cache()
	return not _cache.is_empty()


## 这张图能不能直接用缓存（缓存里有、场景文件的 sha256 也对得上）。
static func cache_hit(map_id: String) -> bool:
	_load_cache()
	if _cache.is_empty() or not MAPS.has(map_id):
		return false
	var entry = _cache.maps.get(map_id)
	return entry is Dictionary and str(entry.get("scene", "")) == FileAccess.get_sha256(MAPS[map_id].scene)


## 重建用：现算全部地图的资料，连同全局键和场景 sha256 一起返回。
static func build_cache() -> Dictionary:
	var maps := {}
	for id in MAPS:
		var out := compute_facts(id)
		if out.is_empty():
			continue
		maps[id] = {"scene": FileAccess.get_sha256(MAPS[id].scene), "facts": out}
	return {"source": source_key(), "maps": maps}


static func walkable(map_id: String, pos: Vector2) -> bool:
	var f := facts(map_id)
	if f.is_empty() or not pos.is_finite():
		return false
	var c := Vector2i((pos / Defs.TILE).floor())
	var size: Vector2i = f.size
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y and f.blocked[c.y * size.x + c.x] == 0


static var _wild_tree_sets := {}


static func has_wild_tree(map_id: String, pos: Vector2) -> bool:
	var f := facts(map_id)
	if f.is_empty() or not pos.is_finite():
		return false
	var c := Vector2i((pos / Defs.TILE).floor())
	var size: Vector2i = f.size
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return false
	if not _wild_tree_sets.has(map_id):
		var m := {}
		for idx in f.get("wild_trees", PackedInt32Array()):
			m[int(idx)] = true
		_wild_tree_sets[map_id] = m
	return _wild_tree_sets[map_id].has(c.y * size.x + c.x)


## 这一点是哪种水（river 河、pond 池塘、sea 海、hotspring 温泉），不是水或不在图里为 ""。
static func water_kind_at(map_id: String, pos: Vector2) -> String:
	var f := facts(map_id)
	if f.is_empty() or not pos.is_finite():
		return ""
	var c := Vector2i((pos / Defs.TILE).floor())
	var size: Vector2i = f.size
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return ""
	var i: int = f.water[c.y * size.x + c.x]
	return WATER_IDS[i - 1] if i > 0 else ""


static func exit_rect(exit: Dictionary) -> Rect2:
	var r := Rect2(Vector2(exit.cells[0]) * Defs.TILE, Vector2.ZERO)
	for c in exit.cells:
		r = r.merge(Rect2(Vector2(c) * Defs.TILE, Vector2.ONE * Defs.TILE))
	return r


## 一份玩家改动（map_root.gd 的 export_changes 存出来的样子）合不合规矩，返回错误编号，空字符串是没问题：
## 地图登记过；格子在图里；地砖、耕地、墙纸、地板的种类认得；一格只有一种铺面（地砖和耕地不重叠）；一格只放一件东西。
## 是哪种地面、能不能走、能不能放由地图放回时再查（apply_changes）。指纹对不对另外看（changes_for）。
static func check_changes(d: Variant) -> String:
	if not d is Dictionary or d.size() != CHANGE_KEYS.size() or not d.has_all(CHANGE_KEYS):
		return "invalid_tile_map_changes"
	if not d.map_id is String or not MAPS.has(d.map_id):
		return "unknown_tile_map"
	if not d.fingerprint is String or d.fingerprint.length() != 64 or not d.fingerprint.is_valid_hex_number():
		return "invalid_tile_map_changes"
	if not (d.floors is Array and d.tilled is Array and d.placed is Array and d.removed is Array and d.rooms is Dictionary):
		return "invalid_tile_map_changes"
	var size: Vector2i = facts(d.map_id).get("size", Vector2i.ZERO)
	var paved := {}
	for pair in [[d.floors, Defs.FLOOR], [d.tilled, Defs.TILLED]]:
		for e in pair[0]:
			if not e is Array or e.size() != 3 or not _cell_ok(e, size) or not e[2] is String or Defs.find(pair[1], e[2]) < 0:
				return "invalid_tile_map_changes"
			var key := Vector2i(int(e[0]), int(e[1]))
			if paved.has(key):
				return "tile_map_cell_paved"
			paved[key] = true
	var used := {}
	for e in d.placed:
		if not e is Array or e.size() != 6 or not _cell_ok(e, size) or not e[2] is String or e[2].length() > 64 or not _texture_ok(e[3]):
			return "invalid_tile_map_changes"
		if not (e[4] is float or e[4] is int) or not (e[5] is float or e[5] is int) or not is_finite(e[4]) or not is_finite(e[5]):
			return "invalid_tile_map_changes"
		var key := Vector2i(int(e[0]), int(e[1]))
		if used.has(key):
			return "tile_map_cell_taken"
		used[key] = true
	for n in d.removed:
		if not n is String or n == "" or n.length() > 128:
			return "invalid_tile_map_changes"
	for region in d.rooms:
		var style: Variant = d.rooms[region]
		if not region is String or Defs.find(Defs.ROOMS, region) < 0 or not style is String:
			return "invalid_tile_map_changes"
		if Defs.find(Defs.WALLPAPERS if region.begins_with("wall") else Defs.INDOOR_FLOORS, style) < 0:
			return "invalid_tile_map_changes"
	return ""


static func _cell_ok(e: Array, size: Vector2i) -> bool:
	for i in 2:
		if not (e[i] is int or (e[i] is float and is_finite(e[i]) and e[i] == floorf(e[i]))):
			return false
	return int(e[0]) >= 0 and int(e[1]) >= 0 and int(e[0]) < size.x and int(e[1]) < size.y


static func _texture_ok(path: Variant) -> bool:
	return path is String and path.begins_with("res://") and not ".." in path and path.get_extension().to_lower() in TEXTURE_EXT

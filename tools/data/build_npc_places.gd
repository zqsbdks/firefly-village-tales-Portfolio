extends SceneTree
## 生成 config/npc_places.json：56 名 NPC 的候选住处、工作地点与日程（内容接入阶段②三）。
## 住处按《村民与日常对白接入设计》第 5 节对应到测试建筑门口；工作地点按人物身份对应到公共设施、店铺或野外。
## 全部标 candidate，坐标只为验证功能，正式地图定稿后替换。运行：Godot --headless --path . -s res://tools/data/build_npc_places.gd
const World = preload("res://runtime/clear_world.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
const OUT = "res://config/npc_places.json"
const HOMES = {
	"home.spring_shrine": ["shrine", "朝仓家"], "home.insect_shrine": ["forest", "久世家"], "home.mayor": ["public_life", "藤野家"],
	"home.grocery": ["village", "松原杂货店"], "home.restaurant": ["village", "花井餐馆"], "home.clinic": ["public_life", "水泽家"],
	"home.teacher": ["public_life", "柏木家"], "home.smith": ["village", "黑川铁匠铺"], "home.carpenter": ["village", "森田木工房"],
	"home.fisher": ["coast", "滨野家"], "home.forester": ["orchard", "早濑家"], "home.farmer": ["orchard", "田所家"],
	"home.dyework": ["residential_lane", "织部染织坊"], "home.shared_youth": ["public_life", "青年合租屋"], "home.retired": ["residential_lane", "片山家"],
	"home.research": ["residential_lane", "研究工作住处"], "home.boat_repair": ["coast", "浦田修船屋"], "home.shrine_clerk": ["village", "高桥家"],
	"home.herbal": ["orchard", "三枝家"], "home.residents": ["residential_lane", "野村家"], "home.surveyor": ["residential_lane", "久野家"],
}
## 工作地点：建筑名，或 "@区域" 表示野外（取该区域里一个可走的点），"@plaza" 为商店街广场，"@site:键" 为农场旁摊位。
const WORK = {
	"npc.asakura_masaomi": "清源神社本殿", "npc.asakura_nao": "拜殿", "npc.asakura_chinatsu": "清源神社本殿",
	"npc.kuze_moriichi": "倒塌的惊蛰宫", "npc.kuze_kozumi": "倒塌的惊蛰宫", "npc.fujino_sohei": "村务所", "npc.fujino_harue": "@plaza",
	"npc.matsubara_kosuke": "松原杂货店", "npc.matsubara_noriko": "松原杂货店", "npc.matsubara_haruto": "松原杂货店", "npc.matsubara_rio": "松原杂货店", "npc.matsubara_yota": "小学校",
	"npc.hanai_shogo": "花井餐馆", "npc.hanai_kano": "花井餐馆", "npc.hanai_yui": "花井餐馆", "npc.hanai_yu": "小学校",
	"npc.mizusawa_shugo": "诊所", "npc.mizusawa_nao": "诊所", "npc.mizusawa_toru": "邮务站",
	"npc.kashiwagi_nobuhiko": "小学校", "npc.kashiwagi_miki": "小学校", "npc.kashiwagi_saho": "小学校", "npc.kashiwagi_suzu": "小学校",
	"npc.kurokawa_genzo": "黑川铁匠铺", "npc.kurokawa_suzune": "黑川铁匠铺", "npc.katagiri_gaku": "黑川铁匠铺",
	"npc.morita_tetsuo": "森田木工房", "npc.morita_fumie": "森田木工房", "npc.morita_maho": "森田木工房",
	"npc.hamano_shokichi": "@coast", "npc.hamano_minato": "@site:laozhou_fishing", "npc.hamano_konagi": "小学校",
	"npc.hayase_seiichi": "@deep_forest", "npc.hayase_azusa": "早濑家", "npc.hayase_itsuki": "小学校",
	"npc.tadokoro_jin": "@site:suhe_ranch", "npc.tadokoro_sumie": "@site:suhe_ranch", "npc.tadokoro_hiyori": "@site:suhe_ranch",
	"npc.oribe_saya": "织部染织坊", "npc.oribe_anzu": "神社事务所", "npc.tachibana_yuma": "终点站", "npc.sakaki_reiji": "斗虫用品店",
	"npc.katayama_tatsuo": "@plaza", "npc.katayama_fumi": "@plaza", "npc.saeki_shiro": "@forest", "npc.nanjo_ritsu": "@forest",
	"npc.urata_iwao": "浦田修船屋", "npc.urata_minoru": "浦田修船屋", "npc.takahashi_yuki": "神社事务所", "npc.takahashi_osamu": "@plaza",
	"npc.saegusa_toshi": "@orchard", "npc.saegusa_wataru": "三枝家", "npc.nomura_keisuke": "终点站", "npc.nomura_miho": "@site:suhe_ranch",
	"npc.nomura_momo": "小学校", "npc.kuno_saku": "@lake",
}
const INDOOR_WORK = ["松原杂货店", "花井餐馆", "诊所", "邮务站", "小学校", "黑川铁匠铺", "森田木工房", "织部染织坊", "神社事务所", "斗虫用品店", "村务所", "早濑家", "三枝家", "浦田修船屋"]

var places = {}
var used = {}

func _initialize() -> void:
	var roster = JSON.parse_string(FileAccess.get_file_as_string("res://config/npc_roster.json"))
	var people = {}
	for person in roster.people:
		var home = HOMES.get(person.household_id)
		if home == null or not WORK.has(person.id): return _fail("缺少住处或工作对应：" + person.id)
		var home_id = _building(home[0], home[1])
		if home_id == "": return _fail("找不到住处建筑：" + home[1])
		var work_id = _work(WORK[person.id], person.id)
		if work_id == "": return _fail("找不到工作地点：" + str(WORK[person.id]))
		var outdoor = not str(WORK[person.id]) in INDOOR_WORK
		people[person.id] = {"home": home_id, "work": work_id,
			"schedule": [[360, home_id], [480, work_id], [1020, home_id]],
			"rain_schedule": [[360, home_id], [480, home_id if outdoor else work_id], [1020, home_id]]}
	var doc = {"version": 1, "candidate": true, "notice": "全部为候选位置与日程，只为验证功能；正式地图与作息定稿后替换。", "places": places, "people": people}
	var file = FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(doc, " ", false) + "\n")
	file.close()
	print("NPC_PLACES ok places=%d people=%d" % [places.size(), people.size()])
	quit(0)

func _fail(text: String) -> void:
	push_error(text)
	quit(1)

func _building(area: String, name: String) -> String:
	for b in World.buildings(area):
		if b.name != name: continue
		var r = b.rect
		var id = "%s.%s" % [area, name]
		if places.has(id): return id
		var at = _free(area, Vector2(r[0] + r[2] / 2.0, r[1] + r[3] + 14))
		if at == Vector2.INF: return ""
		places[id] = {"area": area, "position": [at.x, at.y], "name": name, "candidate": true}
		return id
	return ""

func _work(spec: String, npc: String) -> String:
	if spec == "@plaza":
		return _outdoor("village", Map.npc_spot("village_square"), "商店街广场", "village.plaza")
	if spec.begins_with("@site:"):
		var site = Map.SITES[spec.substr(6)]
		return _outdoor(site.area, Vector2(site.position[0], site.position[1] + 20), site.name, "site." + spec.substr(6))
	if spec.begins_with("@"):
		var area = spec.substr(1)
		var start = World.size(area) / 2.0
		for exit_id in World.EXITS:
			if World.EXITS[exit_id].to == area:
				start = Vector2(World.EXITS[exit_id].arrive[0], World.EXITS[exit_id].arrive[1])
				break
		return _outdoor(area, start, World.area_name(area), area + ".field." + npc.trim_prefix("npc."))
	for area in World.AREAS:
		for b in World.buildings(area):
			if b.name == spec: return _building(area, spec)
	return ""

func _outdoor(area: String, near: Vector2, name: String, id: String) -> String:
	if places.has(id): return id
	var at = _free(area, near)
	if at == Vector2.INF: return ""
	places[id] = {"area": area, "position": [at.x, at.y], "name": name, "candidate": true}
	return id

## 从起点向外螺旋找一个可走、且没被别的站点占用的整数坐标。
func _free(area: String, start: Vector2) -> Vector2:
	for radius in range(0, 400, 8):
		for step in 16:
			var angle = TAU * step / 16.0
			var at = (start + Vector2(cos(angle), sin(angle)) * radius).round()
			var key = "%s|%d|%d" % [area, int(at.x / 12), int(at.y / 12)]
			if World.walkable(area, at, {}) and not used.has(key):
				used[key] = true
				return at
			if radius == 0: break
	return Vector2.INF

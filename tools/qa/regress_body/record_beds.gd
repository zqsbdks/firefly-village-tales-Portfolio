extends SceneTree
## 上床与人物大小对照录像（2026-11-19，回退排查与修复）：
## ①村民从床的另一侧绕过床尾，到可走的床边站点后依次侧坐、入被、躺好。
## ②主角完整一遍：走到床前调查 → “要睡觉吗？” → 是 → 黑一下换睡衣 → 坐床沿 → 钻被子 → 躺好睡 → 过夜 →
##   早上掀被子、坐床沿、站起来 → 黑一下换回衣服。
## ③白天村里：主角站在大人、小孩旁边比身高，村民走、跑各一段。只录不改玩法。
## 录像：Godot_console --path . --resolution 1280x720 --write-movie <输出.avi> --fixed-fps 30 --script res://tools/qa/regress_body/record_beds.gd
## 转 MP4：ffmpeg -i x.avi -c:v libx264 -pix_fmt yuv420p -crf 26 -c:a aac x.mp4

## 跟拍不同床位、靠墙的床、儿童和被褥。
const WALK_IN := ["npc.asakura_nao", "npc.morita_fumie", "npc.oribe_saya", "npc.hamano_minato", "npc.hamano_konagi", "npc.hanai_yu"]
const REPLAY := ["npc.kurokawa_genzo", "npc.hamano_shokichi", "npc.kuze_moriichi", "npc.urata_iwao", "npc.katayama_fumi",
	"npc.matsubara_kosuke", "npc.matsubara_yota", "npc.kashiwagi_suzu", "npc.nomura_momo", "npc.saegusa_toshi"]

var farm
var steps: Array = []
var hold := 0
var bed_seat := {}


func _initialize() -> void:
	create_timer(300).timeout.connect(func(): quit(2))
	call_deferred("_start")


func _start() -> void:
	farm = load("res://clear_farm.tscn").instantiate()
	farm.save_root = "user://record_beds/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://record_beds/"))
	root.add_child(farm)
	await process_frame
	farm.guide.enabled = false
	print("REC 开新档 ", farm.start_new_game().get("ok", false))
	farm._close_modal()
	farm.UiMotion.reduced = false
	steps = [[_hold.bind(10)]]
	for who in WALK_IN:
		steps += [[_room.bind("", who)], [_hold.bind(15)], [_walk_in.bind(who)], [_hold.bind(170)]]
	for who in REPLAY:
		steps += [[_room.bind("", who)], [_hold.bind(15)], [_replay_lie], [_hold.bind(80)]]
	steps += [[_hero_home], [_hold.bind(40)], [_hero_ask], [_hold.bind(45)], [_hero_yes], [_hold.bind(150)]]
	for i in 8:
		steps += [[_close_modal], [_hold.bind(30)]]
	steps += [[_hold.bind(60)], [_village], [_hold.bind(60)]]
	for i in 2:
		steps += [[_run_villager.bind(false)], [_hold.bind(45)], [_run_villager.bind(true)], [_hold.bind(45)]]
	process_frame.connect(_tick)


func _tick() -> void:
	if hold > 0:
		hold -= 1
		return
	if steps.is_empty():
		print("REC 录完")
		quit()
		return
	var s: Array = steps.pop_front()
	(s[0] as Callable).call()


func _hold(n: int) -> void:
	hold = n


func _to_minute(m: int) -> void:
	var now := int(farm.session.view().minute)
	if m > now: farm.session.advance_time(float(m - now), false)
	farm._sync_view()
	farm._update_npcs()


func _char(id: String) -> Dictionary:
	for c in farm.characters:
		if str(c.id) == id: return c
	return {}


## 进卧室：镜头对准 who（空就是这间屋第一个躺床的人）的床
func _room(area: String, who: String) -> void:
	_to_minute(maxi(int(farm.session.view().minute), 25 * 60))
	if area == "": area = str(_char(who).get("area", ""))
	farm.session._area = area
	farm._apply_area()
	farm._update_npcs()
	var at := Vector2.INF
	for c in farm.characters:
		if str(c.get("area", "")) == area and str(c.get("seat", {}).get("pose", "")) == "lie" and (who == "" or str(c.id) == who):
			at = Vector2(c.seat.pos[0], c.seat.pos[1])
			break
	if at == Vector2.INF: at = farm.player.position
	var pos := at + Vector2(0, 40)
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.canvas.visible = false  # 床靠屋子上沿，界面会挡住；只在卧室这段藏起来
	farm.view_zoom = 2.4
	farm._update_camera()
	print("REC 进卧室 ", area)


## 让 who 从床的另一侧重新走过来上床：先把人放到对侧床边，起点、路线由 farm 的 _bed_walk 照正常流程算
func _walk_in(who: String) -> void:
	var n = farm.npc_nodes.get(who)
	var c := _char(who)
	if n == null or c.is_empty(): return
	var bed: Dictionary = farm.session._seat_by_id(str(c.seat.id))
	var stand: Vector2 = farm._bed_stand(who, bed)
	if stand == Vector2.INF: return
	var foot: Vector2 = bed.foot
	var R = load("res://runtime/villager_routes.gd")
	var half := float(bed.size.x) / 8.0
	var start := Vector2.INF
	for cand in [Vector2(-(half + 14.0), -float(bed.size.y) / 4.0 * 0.45), Vector2(-(half + 6.0), 14.0), Vector2(-half * 0.5, 22.0), Vector2(0, 26.0)]:
		var q := (foot + Vector2(cand.x * signf(stand.x), cand.y)).round()
		if R.walkable(str(c.area), q):
			start = q
			break
	if start == Vector2.INF: start = (foot + Vector2(0, 26)).round()
	farm._bed_route.erase(who)
	n.seat_id = ""; n.seat_bound = false; n.layer_seat = {}
	n._held = ""; n._pose_amt = 0.0
	n.position = start
	n._last = start
	n._lag = Vector2.ZERO
	n.queue_redraw()
	print("REC ", who, " 从", "右" if stand.x < 0 else "左", "边过来上床，起点 ", start, " 站点 ", foot + stand)


## 这间屋里躺着的人从站着重演一遍躺下
func _replay_lie() -> void:
	for who in farm.npc_nodes:
		var n = farm.npc_nodes[who]
		if n.area_id != str(farm.session._area) or n._held != "lie": continue
		n._held = ""
		n._pose_amt = 0.0
		n._lag = Vector2.ZERO
		print("REC 重演躺下 ", who, " ", n.seat_id)


func _hero_home() -> void:
	farm.canvas.visible = true
	farm.view_zoom = farm._user_zoom()
	farm.session._area = "farm"
	farm.session.set_player_position(farm.Map.SPAWN)
	farm._enter_home()
	var home: Dictionary = farm.state.get("decor", {}).get("home", {})
	var bed: String = home.keys().filter(func(k): return str(home[k]) == "decor_bed")[0]
	var b := Vector2i(int(bed.get_slice(",", 0)), int(bed.get_slice(",", 1)))
	var pos := (Vector2(b.x + 2, b.y + 1) + Vector2(0.5, 0.9)) * 16.0
	farm.session.set_player_position(pos)
	farm.player.position = pos
	farm.player.facing = Vector2.LEFT
	farm._update_decor_hold()
	for f in [Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2.RIGHT]:
		farm.player.facing = f
		var s: Dictionary = farm._seat_target()
		if str(s.get("pose", "")) == "lie":
			bed_seat = s
			break
	print("REC 主角到床边")


func _hero_ask() -> void:
	farm._lie_down(bed_seat)
	print("REC 问睡不睡 弹窗=", is_instance_valid(farm.modal), " 躺下=", farm.player.seat_pose)


func _hero_yes() -> void:
	farm._go_to_bed(bed_seat)
	print("REC 选是")
	farm.get_tree().create_timer(0.8).timeout.connect(func(): print("REC 晚上 朝向=", farm.player.seat_face, " 座点=", farm.player.seat_point, " 帧=", farm.player.cat_frame()))


func _close_modal() -> void:
	print("REC 早上 朝向=", farm.player.seat_face, " 座点=", farm.player.seat_point, " pose=", farm.player.seat_pose, " 睡衣=", farm.player.sleepwear, " 起身=", farm.player.rising, " 帧=", farm.player.cat_frame() if farm.player.seat_pose != "" else "-", " 等起床=", farm._wake_rise_pending, " 弹窗=", is_instance_valid(farm.modal), " 黑幕=", is_instance_valid(farm.day_curtain))
	if is_instance_valid(farm.modal): farm._close_modal()


func _village() -> void:
	_to_minute(10 * 60)
	farm._close_modal()
	var c: Dictionary = {}
	for want in ["npc.hamano_konagi", "npc.nomura_momo", "npc.matsubara_yota", "npc.kashiwagi_suzu", "npc.hanai_yu", "npc.asakura_chinatsu"]:
		for x in farm.session.live_characters():
			var a := str(x.get("area", ""))
			if str(x.id) == want and not a.begins_with("room_") and a != "home" and x.get("seat", {}).is_empty() and c.is_empty():
				c = x
	for x in ([] if not c.is_empty() else farm.session.live_characters()):
		var a := str(x.get("area", ""))
		if not a.begins_with("room_") and a != "home" and a != "" and str(x.get("stance", "")) == "" and x.get("seat", {}).is_empty():
			c = x
			break
	farm.session._area = str(c.area)
	farm._apply_area()
	farm._update_npcs()
	var at := Vector2(c.position[0], c.position[1]) + Vector2(24, 0)
	farm.session.set_player_position(at)
	farm.player.position = at
	set_meta("who", str(c.id))
	print("REC 村里站在 ", c.id, " 旁边")


func _run_villager(run: bool) -> void:
	var n = farm.npc_nodes.get(str(get_meta("who")))
	if n == null: return
	n.running = run
	n._lag = Vector2(-40, 0)
	print("REC 村民", "跑" if run else "走")

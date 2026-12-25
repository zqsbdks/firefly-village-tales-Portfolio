extends SceneTree
## 2026-11-22 补画的村民动作接进游戏（ui/clear_farm/npc_sprite.gd、work_poses.gd、tools/data/build_heart_events.py）：
## poses2.png 的通用格（pose 16 起）、推车按朝向取四向、props.png 新格和单轮车、跳绳的循环帧、
## 日程活动配扫地写字干活的动作；好感剧情按对照表（data/villager_text/heart_poses.json）都摆上了。
const NpcSprite = preload("res://ui/clear_farm/npc_sprite.gd")
const WorkPoses = preload("res://ui/clear_farm/work_poses.gd")
var checks := 0
var failures := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	create_timer(120).timeout.connect(func(): quit(2))
	call_deferred("_run")


func _sprite(id: String) -> Node2D:
	var n = NpcSprite.new()
	n.setup(id, Color.WHITE, "", null)
	root.add_child(n)
	n.position = Vector2(100, 100)
	n._process(0.016)
	return n


func _walk(lines: Array, out: Array) -> Array:
	for l in lines:
		out.append(l)
		for k in ["lines", "else"]: _walk(l.get(k, []), out)
		for o in l.get("options", []): _walk(o.lines, out)
	return out


func _run() -> void:
	var needs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art_work/villager_poses_20261122/needs.json"))
	var code := {"hold": 16, "raise": 17, "write": 18, "work": 19, "sweep": 20, "wipe": 21, "cart": 24}
	# 画了的格都读得到，没画的格是空的（照旧站着）
	var drawn := 0
	for id in needs:
		var n = _sprite("npc." + id)
		if code.keys().any(func(c): return c in needs[id]): check(n._poses2 != null, "%s 有 poses2.png" % id)
		for c in code:
			if c in needs[id]:
				drawn += 1
				check(n.has_pose2(code[c]), "%s 画了 %s" % [id, c])
		n.queue_free()
	check(drawn >= 80, "通用格至少 80 格（%d）" % drawn)
	var plain = _sprite("npc.asakura_masaomi")
	check(not plain.has_pose2(20), "正臣没画扫地，这格是空的")
	plain.queue_free()
	# 推车四向：朝向变了取不同的格
	var yuma = _sprite("npc.tachibana_yuma")
	var cells := {}
	for row in 4:
		yuma._row = row
		check(yuma.has_pose2(24), "悠真推车朝向 %d 画了" % row)
		cells[yuma._pose2_region(24).position] = true
	check(cells.size() == 4, "推车四个朝向各一格")
	yuma.queue_free()
	# 专属新格：真帆单轮车、岳跳绳轮播；直央折扇是新的第 0 格
	var maho = _sprite("npc.morita_maho")
	check(maho._props != null and maho._props.get_width() >= 6 * 192, "真帆 props.png 接上了单轮车 4 帧")
	maho.prop = 2
	var seen := {}
	for i in 60:
		maho._process(0.05)
		seen[maho._prop_shown()] = true
	check(seen.keys().all(func(k): return k >= 2 and k <= 5) and seen.size() == 4, "单轮车 2～5 格轮播（%s）" % [seen.keys()])
	maho.prop = 0
	check(maho._prop_shown() == 0, "别的专属动作不轮播")
	maho.queue_free()
	var gaku = _sprite("npc.katagiri_gaku")
	gaku.prop = 1
	seen = {}
	for i in 60:
		gaku._process(0.05)
		seen[gaku._prop_shown()] = true
	check(seen.size() == 4, "跳绳 4 帧轮播")
	gaku.queue_free()
	var nao = _sprite("npc.asakura_nao")
	check(nao._props != null and nao._props.get_width() >= 192, "直央有折扇这格")
	nao.queue_free()
	# 日程活动：扫地、写字、干活对上，吃饭下棋这些不摆
	check(WorkPoses.pose_for("扫拜殿前落叶，陪来客多问几个题") == 20, "扫落叶配扫地")
	check(WorkPoses.pose_for("细削铅笔，在旧明信片背面写字") == 18, "写字配写字")
	check(WorkPoses.pose_for("在店内擦干货箱并清点进货单") == 19, "擦货箱配干活")
	check(WorkPoses.pose_for("同爸妈吃午饭，顺手拧紧松钟盖") == -1, "吃饭不配干活")
	check(WorkPoses.pose_for("摆双面棋子拆残局，备微苦茶点") == -1, "下棋不配干活")
	var kozumi = _sprite("npc.kuze_kozumi")
	kozumi.face = "down"
	kozumi.work_pose = 20
	check(kozumi._work_now(), "小澄站定时摆扫地")
	kozumi.stance = "sit"
	check(not kozumi._work_now(), "坐着不摆")
	kozumi.stance = ""
	kozumi.position = Vector2(100, 80)
	kozumi._process(0.016)
	check(not kozumi._work_now(), "走着不摆")
	kozumi.queue_free()
	# 好感剧情：对照表要的动作每条都摆上了，新格只给画了的人
	var events: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/heart_events.json")).events
	var wants: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/villager_text/heart_poses.json")).acts
	var placed := 0
	for w in wants:
		var kind := "prop" if w.has("prop") else "pose"
		if _walk(events[w.event].lines, []).any(func(l): return (l.get("acts", []) as Array).any(func(a): return a.who == w.who and int(a.get(kind, -1)) == int(w[kind]))):
			placed += 1
	check(wants.size() >= 280 and placed == wants.size(), "对照表的动作都摆上了（%d / %d）" % [placed, wants.size()])
	var wrong := 0
	for e in events.values():
		for l in _walk(e.lines, []):
			for a in l.get("acts", []):
				var p := int(a.get("pose", -1))
				if p >= 16 and not code.keys().any(func(c): return code[c] == p and c in needs.get(str(a.who).trim_prefix("npc."), [])): wrong += 1
	check(wrong == 0, "新格只标给画了这格的人（%d 处不对）" % wrong)
	print("Clear farm villager drawn poses: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

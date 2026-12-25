extends "res://tools/qa/regression/shot_beds.gd"
## 按日程跟拍坐卧姿势：小孩少年 6 人、睡被褥 9 人、柏木信彦，第 1 天按真实日程跟拍坐椅、上床。
## 第一遍不出画面逐分钟推进，记每人第一次坐下（sit）、躺下（lie）的时刻、地图和位置；第二遍新开一档按时刻跟拍，
## 换帧就存一张裁剪图。每 0.5 秒记位置：落在不可走格子记“穿墙”，走路中 3 秒没挪动记“卡住”。
## 用法同回归画面脚本：--script res://tools/qa/regression/shot_beds_redraw.gd -- out=<目录>
const TileMaps := preload("res://runtime/tile_maps.gd")
const KIDS := ["hamano_konagi", "hanai_yu", "hayase_itsuki", "kashiwagi_suzu", "matsubara_yota", "nomura_momo"]
const FUTON := ["hamano_shokichi", "katayama_fumi", "katayama_tatsuo", "kurokawa_genzo", "kuze_moriichi", "matsubara_kosuke", "matsubara_noriko", "saegusa_toshi", "urata_iwao"]
const NOBU := "kashiwagi_nobuhiko"


func _scan() -> Array:
	var targets: Array = KIDS + FUTON + [NOBU]
	var events: Array = []
	var got := {}
	var prev := {}
	var start := int(farm.session.view().get("minute", 360))
	for c in farm.session.live_characters():  # 开档时已经睡着、坐着的不算
		var st0 := str(c.get("stance", ""))
		prev[str(c.id).trim_prefix("npc.")] = "lie" if st0 == "lie" else ("sit" if st0 == "sit" else "")
	for m in range(start, 26 * 60):
		farm.session.advance_time(1.0, false)
		for c in farm.session.live_characters():
			var id := str(c.id).trim_prefix("npc.")
			if not id in targets: continue
			var st := str(c.get("stance", ""))
			var kind := "lie" if st == "lie" else ("sit" if st == "sit" else "")
			if kind != "" and prev.get(id, "") != kind and not got.has(id + kind) and (kind == "lie" or id in KIDS):
				got[id + kind] = true
				events.append({"id": id, "kind": kind, "minute": m + 1, "area": str(c.area), "pos": Vector2(c.position[0], c.position[1]), "name": str(c.get("name", id))})
			prev[id] = kind
	events.sort_custom(func(a, b): return a.minute < b.minute)
	return events


func _follow_one(ev: Dictionary) -> Dictionary:
	var id := "npc." + str(ev.id)
	if int(farm.session.view().get("minute", 360)) > int(ev.minute) - 8:  # 同一时刻的上一位已经拍过去了：新开一档重来
		farm.queue_free()
		await wait(0.2)
		await new_farm("beds_redraw_" + str(ev.id))
		follow = Follow.new()
		follow.farm = farm
		farm.add_child(follow)
	await _jump_to(int(ev.minute) - 8)
	await _room(str(ev.area), ev.pos)
	shot_no = 0
	last_key = ""
	var seen: Array = []
	var t0 := now()
	var done_t := -1.0
	var wall := 0
	var stuck := 0
	var last_pos := Vector2.INF
	var still := 0.0
	var last_sample := -1.0
	var final_t := -1.0
	var jumps: Array = []
	while now() - t0 < 120.0:
		await tick()
		var key := _npc_key(id)
		if seen.is_empty() or seen[-1] != key: seen.append(key)
		await _maybe_shot(str(ev.id) + "_" + str(ev.kind), key)
		var c := _who(id)
		if now() - last_sample >= 0.5 and not c.is_empty():
			last_sample = now()
			var p := Vector2(c.position[0], c.position[1])
			var area := str(c.area)
			var walking := bool(c.get("walking", false))
			if walking and TileMaps.has(area) and not TileMaps.walkable(area, p): wall += 1
			if last_pos != Vector2.INF and p.distance_to(last_pos) > 40.0: jumps.append("%.1f→%.1f" % [last_pos.distance_to(p), now()])
			if walking and last_pos != Vector2.INF and p.distance_to(last_pos) < 0.5: still += 0.5
			else: still = 0.0
			if still >= 3.0: stuck += 1; still = 0.0
			last_pos = p
			logline("%s,%.2f,%s,%.1f,%.1f,%s,%s" % [ev.id, now(), area, p.x, p.y, walking, key])
		if done_t < 0.0 and str(c.get("stance", "")) == ev.kind: done_t = now()
		var settled: bool = (ev.kind == "sit" and done_t >= 0.0) or key == "躺好"
		if settled and final_t < 0.0: final_t = now()
		if done_t >= 0.0 and ((final_t >= 0.0 and now() - final_t > (10.0 if ev.kind == "sit" else 3.0)) or now() - done_t > 20.0): break
	return {"seen": seen, "done": done_t >= 0.0, "wall": wall, "stuck": stuck, "jumps": jumps}


func _main() -> void:
	print("REG 第一遍 ", await new_farm("beds_redraw_scan"))
	var events := await _scan()
	for arg in OS.get_cmdline_user_args():  # only=甲,乙：只跟拍这几人（对照用）
		if arg.begins_with("only="):
			var only := arg.trim_prefix("only=").split(",")
			events = events.filter(func(e): return str(e.id) in only)
	print("REG 事件 %d 个" % events.size())
	for ev in events: print("REG ", ev.minute / 60, ":", "%02d " % (ev.minute % 60), ev.id, " ", ev.kind, " ", ev.area)
	farm.queue_free()
	await wait(0.2)
	print("REG 第二遍 ", await new_farm("beds_redraw"))
	clean = true
	follow = Follow.new()
	follow.farm = farm
	farm.add_child(follow)
	logline("人,时间,地图,x,y,走路,画的帧")
	var lied := {}
	for ev in events:
		var r := await _follow_one(ev)
		var beds: Array = r.seen.filter(func(k): return str(k) in ["坐床沿", "入被", "躺好"])
		if ev.kind == "lie":
			lied[ev.id] = true
			check("上床", r.done, "%s %d:%02d 按时躺好" % [ev.name, ev.minute / 60, ev.minute % 60], r.seen)
			var order_ok := beds.slice(0, 3) == ["坐床沿", "入被", "躺好"]
			check("上床", order_ok, "%s 依次 坐床沿 → 钻被子 → 躺好" % ev.name, beds)

		else:
			check("坐椅", r.done, "%s %d:%02d 坐下" % [ev.name, ev.minute / 60, ev.minute % 60], r.seen)
		check("走路", r.wall == 0, "%s 走去%s时没走进不可走格子（%d 次）" % [ev.name, "床" if ev.kind == "lie" else "座位", r.wall], r.wall)
		check("走路", r.jumps.is_empty(), "%s 去%s没有瞬移（0.5 秒内挪动超过 40 单位：%s）" % [ev.name, "床" if ev.kind == "lie" else "座位", r.jumps], r.jumps)
		check("走路", r.stuck == 0, "%s 走去%s时没卡住（%d 次）" % [ev.name, "床" if ev.kind == "lie" else "座位", r.stuck], r.stuck)
	for id in KIDS + FUTON + [NOBU]:
		if not events.any(func(e): return e.id == id): continue
		check("上床", lied.has(id), "%s 第 1 天晚上上了床" % id, lied.has(id))

extends SceneTree
## 比例尺重画：长凳改 3 格后，马戏团、钓鱼大赛、水上烟火这三场“要坐”的村民有没有座位、有没有两人同座、有没有坐在没长凳的地方。
## 用法：Godot --headless --path . --script res://tools/qa/ruler_redraw/check_fest_seats.gd
const Session = preload("res://tests/support/deterministic_session.gd")
const FESTS := [["festival.spring_circus", 8], ["festival.spring_water_fireworks", 44], ["festival.autumn_fishing", 72]]

func _initialize() -> void:
	var s = Session.new()
	s.configure_map("clear_farm")
	s.autosave_path = "user://check_fest_seats.json"
	s.new_game()
	var cfg: Dictionary = load("res://config/villagers.json").data.festivals
	for f in FESTS:
		while int(s.view().day) < int(f[1]):
			s.advance_time(1200.0, false)
		for ph in cfg[f[0]].phases:
			var mid := int((int(ph.from) + int(ph.to)) / 2)
			var cur := int(s.view().minute)
			if cur < mid: s.advance_time(float(mid - cur), false)
			s._area = str(ph.center[0])
			s.set_player_position(Vector2(float(ph.center[1]), float(ph.center[2])))
			var v: Dictionary = s.view()
			var want := 0
			var seated := 0
			var air := []
			var used := {}
			var dup := []
			for c in v.get("characters", []):
				if not str(c.get("id","")).begins_with("npc."): continue
				var sit := str(c.get("stance","")) == "sit"
				var seat: Dictionary = c.get("seat", {})
				if sit: want += 1
				if not seat.is_empty():
					seated += 1
					var sid := str(seat.get("id",""))
					if used.has(sid): dup.append(sid)
					used[sid] = 1
				elif sit:
					air.append(str(c.id))
			var here := 0
			var stances := {}
			for c in v.get("characters", []):
				if str(c.get("area","")) == str(ph.center[0]):
					here += 1
					stances[str(c.get("stance",""))] = int(stances.get(str(c.get("stance","")),0)) + 1
			print("  会场里村民 %d 人，stance 分布 %s，地点样例 %s" % [here, stances, str(v.characters[0].get("location_id","")) if v.get("characters",[]).size() > 0 else ""])
			print("%s %d-%d 中间：要坐 %d，坐上 %d，没座位还坐着 %s，同座 %s" % [f[0], int(ph.from), int(ph.to), want, seated, air, dup])
	quit()

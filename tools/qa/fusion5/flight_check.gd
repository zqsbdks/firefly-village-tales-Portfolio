extends "res://tools/qa/fusion5/balance.gd"
## 验收会话（2026-11-20）：斗虫里三档飞行的飞起脱离对照。临时复制到被测工程 res://tools/qa/fusion5_check/ 跑，跑完删掉。
## 同一只带飞行习性的融合虫（红蜻蜓 × 虎甲，种子 8），把飞行档分别改成 none / weak / full，对同样的对手、同样的种子各打若干场，
## 每 0.05 秒看一次斗盆内部状态：起飞次数（flight_cd 从 0 跳起）、每次腾空时长、两次起飞的最短间隔、巡飞时间、需要飞行的招还在不在。
## 另列出三只真实样本抽出来的飞行档。

func _initialize() -> void:
	var out: Array = []
	for pair in [["insect_v3_036","insect_v3_017",8],["insect_v3_088","insect_v3_001",4],["insect_v3_088","insect_v3_036",8]]:
		var s := specimen(pair[0],pair[1],pair[2])
		out.append("样本 %s × %s 种子 %d：飞行档 %s，习性 %s" % [Life.metadata(pair[0]).name,Life.metadata(pair[1]).name,pair[2],s.plan.flight_tier,s.actor.get("passive","")])
	var base := specimen("insect_v3_036","insect_v3_017",8)
	var rivals := []
	for id in ["insect_v3_001","insect_v3_003","insect_v3_011","insect_v3_060"]:
		rivals.append(game._rival_actor(id,LEVEL,"fusion5_check",id).actor)
	for tier in ["none","weak","full"]:
		var stat := {"fights":0,"takeoffs":0,"air":[],"gap":999.0,"cruise":0.0,"flyskills":0,"wins":0}
		for r in rivals.size():
			for k in 10:
				var me: Dictionary = base.actor.duplicate(true)
				me.flight_tier = tier
				var arena := Arena.new()
				var left := k % 2 == 0
				if not arena.configure(me if left else rivals[r], rivals[r] if left else me, Session.Config.battle_options(), 1000 + r * 37 + k).ok:
					out.append("配置失败 " + tier); continue
				var i := 0 if left else 1
				var actor: Dictionary = arena._actors[i]
				stat.flyskills += actor.skills.filter(func(s): return s.get("requires_flight", false)).size()
				stat.fights += 1
				var last_cd := 0.0
				var last_take := -999.0
				var air_start := -1.0
				var t := 0.0
				for step in 6400:
					var res: Dictionary = arena.advance(0.05).result
					t += 0.05
					var ai: Dictionary = arena._actors[i].get("ai", {})
					var cd := float(ai.get("flight_cd", 0.0))
					if cd > last_cd + 0.5:
						stat.takeoffs += 1
						if last_take > 0: stat.gap = minf(stat.gap, t - last_take)
						last_take = t
						air_start = t
					var air := float(ai.get("airborne", 0.0))
					if air_start >= 0 and air <= 0.0:
						stat.air.append(t - air_start); air_start = -1.0
					if ai.get("cruising", false): stat.cruise += 0.05
					last_cd = cd
					if not res.is_empty():
						stat.wins += int(res.winner == me.id)
						break
		var avg := 0.0
		for a in stat.air: avg += a
		avg = avg / maxf(1, stat.air.size())
		out.append("档 %s：%d 场，起飞脱离 %d 次（每场 %.2f），平均腾空 %.2f 秒，最短起飞间隔 %s 秒，巡飞 %.1f 秒，需飞行招 %d 个/场，胜 %d" % [
			tier, stat.fights, stat.takeoffs, stat.takeoffs / maxf(1, stat.fights), avg, "无" if stat.gap > 900 else "%.2f" % stat.gap, stat.cruise, stat.flyskills / maxi(1, stat.fights), stat.wins])
	var rules: Dictionary = preload("res://core/battle_tactics.gd").FLIGHT.tiers
	out.append("规则表：" + JSON.stringify(rules))
	for line in out: print("CHECK ", line)
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	quit(0)

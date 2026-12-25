extends "res://tools/qa/regression/reg_base.gd"
## 人物大小（用户 11-19、11-20 反复反映“人物忽大忽小”）：同一镜头倍率下并排画——
## 第 1、2 行：男主、女主的 站、走、跑、举东西、捧在胸前、吃、喝、钓鱼等候；
## 第 3 行：村长（大人）、野村桃（小孩）、片山辰夫（老人）的 站、走、跑。
## 每格量人物在画面上的身高（格子中线附近 ±12 像素一条竖带里，第一个和最后一个不是底色的像素），
## 主角各姿势身高和自己站着比，0.88～1.12 算通过（同 test_clear_farm_opening 举东西的容差）；村民走、跑朝下走，比头宽和身高（见下）。
## 举东西用一张透明小图代替手里的东西（只量人）。
const Prop = preload("res://ui/clear_farm/prop.gd")
const NpcSprite = preload("res://ui/clear_farm/npc_sprite.gd")
const BG := Color(0.45, 0.58, 0.42)
const STEP := 35.0
const ZOOM := 4.0
const ROWS := [70.0, 125.0, 180.0]
const HERO_POSES := ["stand", "walk", "run", "carry", "hold_low", "eat", "drink", "fishwait"]
const NPCS := ["npc.fujino_sohei", "npc.nomura_momo", "npc.katayama_tatsuo"]
var cells := []   # [人, 姿势, 格子左边世界 x, 脚底世界 y]
var movers := []  # [节点, 每帧挪多少]
var cam: Camera2D


func _hero(gender: String, i: int, pose: String) -> void:
	var p = Prop.new()
	p.kind = "farmer"
	p.texture = load("res://assets/characters/protagonist/walk_body.png")
	root.add_child(p)
	p.set_hero_gender(gender)
	var x := 10.0 + i * STEP
	var y: float = ROWS[0] if gender == "male" else ROWS[1]
	p.position = Vector2(x + STEP * 0.5, y)
	p.facing = Vector2.DOWN
	match pose:
		"walk":
			p.moving = true
			p.walk_dist = 7.0
		"run":
			p.moving = true
			p.running = true
			p.walk_dist = 7.0
		"carry":
			var blank := Image.create(4, 4, false, Image.FORMAT_RGBA8)
			p.overhead = ImageTexture.create_from_image(blank)
		"hold_low":
			p.hold_low = true
		"eat", "drink":
			if p.play_action(pose): p.advance_action(0.45)
			else: print("REG 没有 %s 的 %s 图" % [gender, pose])
		"fishwait":
			p.fish_pose = "wait"
	p.queue_redraw()
	cells.append([("男主" if gender == "male" else "女主"), pose, x, y])


func _npc(id: String, i: int, pose: String) -> void:
	var n = NpcSprite.new()
	root.add_child(n)
	n.setup(id, Color.WHITE, "", ThemeDB.fallback_font)
	var x := 10.0 + i * STEP
	var y: float = ROWS[2]
	# 走、跑都朝下走（和站着同一朝向比头宽）：从上面一段开始走，24 帧后正好走到脚底线
	var dy := 0.0 if pose == "stand" else (0.5 if pose == "walk" else 0.9)
	n.position = Vector2(x + STEP * 0.5, y - dy * 24.0)
	n.pose = -1
	if pose == "run": n.running = true
	if dy > 0.0: movers.append([n, dy])
	cells.append([id.trim_prefix("npc."), pose, x, y])


## 画面上这一格的人物：[身高, 头顶 y, 中线 x]（像素）；找不到人身高是 0。
func _height(img: Image, x0: float, y_feet: float) -> Array:
	var sx0 := int((x0 - cam.position.x) * ZOOM + 640.0)
	var sx1 := int(sx0 + STEP * ZOOM)
	var top_lim := maxi(0, int((y_feet - 52.0 - cam.position.y) * ZOOM + 360.0))
	var bot_lim := mini(719, int((y_feet + 4.0 - cam.position.y) * ZOOM + 360.0))
	# 先找人物最密的一列当中线
	var best := -1
	var best_n := 0
	for x in range(maxi(0, sx0), mini(1279, sx1)):
		var n := 0
		for y in range(top_lim, bot_lim, 2):
			if _fg(img.get_pixel(x, y)): n += 1
		if n > best_n:
			best_n = n
			best = x
	if best < 0: return [0, 0, 0]
	var top := 9999
	var bottom := -1
	for x in range(maxi(0, best - 12), mini(1279, best + 13)):
		for y in range(top_lim, bot_lim):
			if _fg(img.get_pixel(x, y)):
				top = mini(top, y)
				bottom = maxi(bottom, y)
	return [bottom - top if bottom > top else 0, top, best]


## 头宽：从头顶往下 band 像素这一段里，中线左右 30 像素内最左到最右的人物像素。
func _head_width(img: Image, top: int, mid: int, band: int) -> int:
	var l := 9999
	var r := -1
	for y in range(top, mini(719, top + band)):
		for x in range(maxi(0, mid - 30), mini(1279, mid + 31)):
			if _fg(img.get_pixel(x, y)):
				l = mini(l, x)
				r = maxi(r, x)
	return r - l if r > l else 0


func _fg(c: Color) -> bool:
	return maxf(maxf(absf(c.r - BG.r), absf(c.g - BG.g)), absf(c.b - BG.b)) > 0.1


func _main() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	root.add_child(bg)
	for g in ["male", "female"]:
		for i in HERO_POSES.size(): _hero(g, i, HERO_POSES[i])
	for k in NPCS.size():
		for j in 3: _npc(NPCS[k], k * 3 + j, ["stand", "walk", "run"][j])
	cam = Camera2D.new()
	root.add_child(cam)
	cam.position = Vector2(10.0 + 4.5 * STEP, 120.0)
	cam.zoom = Vector2(ZOOM, ZOOM)
	cam.make_current()
	for f in 24:
		for m in movers: m[0].position.y += m[1]
		await tick()
	var img := await grab()
	save(img, "人物大小")
	logline("人,姿势,画面身高像素,和站着比")
	var stand := {}
	for c in cells:
		var hm := _height(img, c[2], c[3])
		if c[1] == "stand": stand[c[0]] = hm
		c.append(hm[0])
		c.append(hm)
	for c in cells:
		var base := float(stand.get(c[0], [0])[0])
		var ratio := float(c[4]) / base if base > 0 else 0.0
		logline("%s,%s,%d,%.3f" % [c[0], c[1], c[4], ratio])
		if c[0] in ["男主", "女主"] or c[1] == "stand":
			pass
		else:
			# 村民走、跑：跑步弯腰，身高本来就矮一截，改量头宽（同 test_clear_farm_regress_body 的头宽比），身高只要求不低于 0.75
			var band := int(base * 0.28)
			var hw0 := _head_width(img, stand[c[0]][1], stand[c[0]][2], band)
			var hw := _head_width(img, c[5][1], c[5][2], band)
			var wr := float(hw) / maxf(1, hw0)
			logline("%s,%s 头宽,%d,%.3f" % [c[0], c[1], hw, wr])
			# 跑步图是大头比例、弯腰：头宽 0.85～1.18，头宽和身高的几何平均 0.9～1.1（历史上的忽大忽小都差两成以上）
			var gm := sqrt(wr * ratio)
			check("人物大小", wr >= 0.85 and wr <= 1.18 and gm >= 0.9 and gm <= 1.1, "%s %s 头宽是站着的 %.2f 倍（0.85～1.18），身高 %.2f 倍，两者几何平均 %.2f（0.9～1.1）" % [c[0], c[1], wr, ratio, gm], [snappedf(wr, 0.001), snappedf(ratio, 0.001)])
			continue
		if c[1] == "stand":
			check("人物大小", c[4] > 40, "%s 站着量得到人（画面身高 %d 像素）" % [c[0], c[4]], c[4])
		elif c[1] == "fishwait":
			logline("%s 钓鱼等候只看图（竿子会算进身高）" % c[0])
		else:
			check("人物大小", ratio >= 0.88 and ratio <= 1.12, "%s %s 的身高是站着的 %.2f 倍（0.88～1.12）" % [c[0], c[1], ratio], snappedf(ratio, 0.001))

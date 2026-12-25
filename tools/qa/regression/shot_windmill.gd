extends "res://tools/qa/regression/reg_base.gd"
## 候车亭风车（用户 11-19、11-20 反复反映；11-20 全面检查：旋转中间角度叶片被裁掉，旧验收只看了几帧）：
## 终点站、春天白天，镜头放大对准风车，把转动层停住（motion=0），转角从 0° 到 355° 每 5° 拍一帧，存风车附近的裁剪图。
## 自动检查：①每个角度看得见的叶片像素数（和藏起转动层的画面比，变了的像素）最少/最多 ≥ 0.85——某些角度叶片被裁掉就过不了；
## ②转动半径以外的像素各角度和 0° 一样（底板不跟着转）；③每个角度叶片重心离轮毂不超过转动半径的 0.25（绕自己中心转，不是甩着转）。
## 找转动层：终点站“候车亭”下面用 house_sway 着色器 mode 2（转）的那张；拆成独立物件后（house_pinwheel.gd）找房子是候车亭的那件下面的“叶片”，直接改 rotation。
const ZOOM := 6.0


func _find(n: Node, acc: Array) -> void:
	for c in n.get_children(): _find(c, acc)
	if not (n is Sprite2D) or not n.is_visible_in_tree(): return
	var path: String = str(n.get_path()) + " " + (str(n.texture.resource_path) if n.texture != null else "")
	# 2026-11-20 起风车拆成独立物件（tools/art/map_format/house_pinwheel.gd）：房子是候车亭的那件下面的“叶片”，靠 rotation 转
	var owner_node = n.get_parent()
	if str(n.name) == "叶片" and owner_node != null and owner_node.get("house") != null:
		var h = owner_node.get("house")
		if h is Sprite2D and h.texture != null and str(h.texture.resource_path).find("候车亭") >= 0:
			acc.append(n)
		return
	if path.find("候车亭") < 0 and str(n.name).find("风车") < 0: return
	var m = n.material
	if m is ShaderMaterial and int(m.get_shader_parameter("mode")) == 2: acc.append(n)
	elif str(n.name).find("风车") >= 0: acc.append(n)


func _set_angle(sp: Sprite2D, deg: float) -> void:
	var m = sp.material
	if m is ShaderMaterial and int(m.get_shader_parameter("mode")) == 2:
		m.set_shader_parameter("motion", 0.0)
		m.set_shader_parameter("phase", deg_to_rad(deg))
	else:
		sp.rotation = deg_to_rad(deg)


func _main() -> void:
	print("REG 开新档 ", await new_farm("windmill"))
	clean = true
	load("res://tools/art/map_format/map_env.gd").reduced = true  # 树、布帘等别的动静停住，只看风车（风车角度下面直接给）
	farm.session.advance_time(float(10 * 60 - 360), false)
	goto_area("bus_stop", Vector2(24 * 16 + 40, 10.6 * 16 + 40), Vector2.UP)
	await wait(0.5)
	var found := []
	_find(farm, found)
	check("风车", not found.is_empty(), "终点站找到候车亭风车的转动层", found.map(func(n): return str(n.get_path())))
	if found.is_empty(): return
	var sp: Sprite2D = found[0]
	# 镜头对到风车上
	var tex_size: Vector2 = sp.texture.get_size()
	var pivot_local := Vector2.ZERO if sp.centered else tex_size * 0.5
	var radius := maxf(tex_size.x, tex_size.y) * 0.5
	var m = sp.material
	if m is ShaderMaterial:
		pivot_local = m.get_shader_parameter("pivot_px")
		var r := float(m.get_shader_parameter("spin_radius"))
		if r > 0.0: radius = r
	var hub_world: Vector2 = sp.global_transform * pivot_local
	farm.player.visible = false
	lock.zoom = ZOOM
	lock.goal = hub_world
	await wait(0.3)
	var xf: Transform2D = sp.get_global_transform_with_canvas()
	var hub: Vector2 = (xf * pivot_local) * stretch()
	var k := xf.get_scale().x * stretch().x
	var r_scr := radius * k
	var half := int(r_scr * 1.6) + 8
	var crop := Rect2i(int(hub.x) - half, int(hub.y) - half, half * 2, half * 2).intersection(Rect2i(0, 0, 1280, 720))
	logline("角度,叶片像素,重心离轮毂像素,半径外变了的像素")
	check("风车", crop.size.x > 40 and crop.size.y > 40, "风车在画面里（轮毂 %s，转动半径 %.0f 像素）" % [hub.round(), r_scr], [crop.position.x, crop.position.y, crop.size.x, crop.size.y])
	# 藏起转动层的底图
	sp.visible = false
	await wait(0.1)
	var base := (await grab()).get_region(crop)
	sp.visible = true
	save(base, "风车_底图")
	var counts := []
	var worst_off := 0.0
	var worst_out := 0
	var first: Image
	var reach := r_scr
	for a in range(0, 360, 5):
		_set_angle(sp, float(a))
		await wait(0.1)
		var img := (await grab()).get_region(crop)
		save(img, "风车_%03d" % a)
		if first == null: first = img
		var n := 0
		var sum := Vector2.ZERO
		var outside := 0
		for y in crop.size.y:
			for x in crop.size.x:
				var c := img.get_pixel(x, y)
				var b := base.get_pixel(x, y)
				var d := Vector2(x + crop.position.x, y + crop.position.y) - hub
				if maxf(maxf(absf(c.r - b.r), absf(c.g - b.g)), absf(c.b - b.b)) > 0.06:
					n += 1
					sum += d
				if d.length() > reach + 3.0:
					var f := first.get_pixel(x, y)
					if maxf(maxf(absf(c.r - f.r), absf(c.g - f.g)), absf(c.b - f.b)) > 0.06: outside += 1
		if a == 0:
			# 0° 时叶片伸到多远：叶片整片转的做法会超出着色器的转动半径，“底板不转”只看叶片扫不到的地方
			for y in crop.size.y:
				for x in crop.size.x:
					var c0 := img.get_pixel(x, y)
					var b0 := base.get_pixel(x, y)
					if maxf(maxf(absf(c0.r - b0.r), absf(c0.g - b0.g)), absf(c0.b - b0.b)) > 0.06:
						reach = maxf(reach, (Vector2(x + crop.position.x, y + crop.position.y) - hub).length())
		var off := (sum / maxf(1, n)).length()
		counts.append(n)
		worst_off = maxf(worst_off, off)
		worst_out = maxi(worst_out, outside)
		logline("%d,%d,%.1f,%d" % [a, n, off, outside])
	var lo: int = counts.min()
	var hi: int = counts.max()
	var ratio := float(lo) / maxf(1, hi)
	var lo_at: int = range(0, 360, 5)[counts.find(lo)]
	check("风车", lo > 30, "每个角度都看得见叶片（最少 %d 像素）" % lo, lo)
	check("风车", ratio >= 0.85, "叶片像素最少/最多 = %.2f（≥0.85；最少在 %d°），转到哪个角度都不被裁" % [ratio, lo_at], snappedf(ratio, 0.001))
	check("风车", worst_out <= int(crop.get_area() * 0.005), "叶片扫到的圆以外各角度和 0° 一样（最多变了 %d 像素），底板不跟着转" % worst_out, worst_out)
	check("风车", worst_off <= r_scr * 0.25, "叶片重心离轮毂最多 %.1f 像素（≤ 半径 %.0f 的 0.25），绕自己中心转" % [worst_off, r_scr], snappedf(worst_off, 0.1))
	# 放回去接着转，再录一张整体（候车亭全貌）
	var m2 = sp.material
	load("res://tools/art/map_format/map_env.gd").reduced = false
	if m2 is ShaderMaterial: m2.set_shader_parameter("motion", 1.0)
	lock.zoom = 3.0  # 拉回平时的远近看候车亭全貌
	await wait(0.5)
	save(await grab(), "风车_候车亭全貌")

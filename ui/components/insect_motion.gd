extends RefCounted
## 虫子动作库（2026-11-10 重新设计，设计见 docs/gameplay/虫子动作设计.md）：按体形复用的待机、行走、转身、威吓、受击、
## 仰面蹬腿、死亡等。和骨架组件一样，姿态只由时间决定（方便逐帧截图和回放）；只管表现。
## 这里的函数都接在 insect_rig.gd 的 pose() 后面：进来时各部件已经回到静止姿势，只写要动的量。
## 骨架没标膝的腿、没有后半截的腹会自动降级（leg_set、wings_open 等控制函数在骨架组件里）。

## 体形：布局或外观里写了 motion 的用它；否则按骨架的结构猜（斗虫画面会按虫名传进来，见 kind_for）。
const KINDS := ["stag", "horn", "beetle", "mantis", "hopper", "butterfly", "dragonfly", "wasp", "ant", "spider", "cicada", "waterbug", "stick", "strider", "roller"]
## 物品表的 shape → 体形；归得不对的按虫名另写。
const SHAPE_KIND := {"stag": "stag", "beetle": "beetle", "small_hard": "beetle", "firefly": "beetle", "lava": "horn", "butterfly": "butterfly",
	"dragonfly": "dragonfly", "cicada": "cicada", "golden": "cicada", "cricket": "hopper", "mantis": "mantis", "wasp": "wasp", "ant": "ant", "spider": "spider", "ancient": "beetle"}
const NAME_KIND := {"独角仙": "horn", "虎甲": "stag", "提琴甲": "stag", "竹节虫": "stick", "原蜚蠊": "stick", "水黾": "strider", "龙虱": "waterbug", "豉甲": "waterbug", "仰泳蝽": "waterbug", "奇虾": "waterbug", "鼠妇": "roller", "三叶虫": "roller", "古马陆": "roller", "板足鲎": "spider", "琥珀蚁": "spider", "巨脉蜻蜓": "dragonfly", "透翅天蛾": "butterfly", "草蛉": "dragonfly", "蜉蝣": "dragonfly", "巨型古跳蚤": "hopper", "蠼螋": "ant", "叶䗛": "stick", "鲎": "roller", "蜈蚣": "spider", "蚰蜒": "spider", "鞭蛛": "spider", "骆驼蜘蛛": "spider", "穴居马陆": "roller"}
## 头能转多少度：螳螂、蜻蜓、蜘蛛（跳蛛）转得多。
const HEAD_TURN := {"mantis": 40.0, "dragonfly": 40.0, "spider": 32.0, "wasp": 30.0, "ant": 30.0}
## 腹部露在外面、会左右摆的体形；甲虫、蝉的腹部盖在翅下面，是硬的，不摆。
const SOFT_BELLY := ["mantis", "hopper", "butterfly", "dragonfly", "wasp", "ant", "spider", "stick", "strider"]
## 以飞为主的体形：移动时扑翅，不走步态。
const FLYERS := ["butterfly", "dragonfly"]
static var _shapes := {}


static func kind(rig) -> String:
	if rig.layout.has("motion"): return str(rig.layout.motion)
	if rig.look.has("motion"): return str(rig.look.motion)
	if rig.has_meta("motion_kind"): return str(rig.get_meta("motion_kind"))
	var guess := "beetle"
	if rig.legs.size() >= 8: guess = "spider"
	elif not rig.layout.is_empty():
		if str(rig.layout.get("horn", "")) == "claw": guess = "mantis"
		elif rig.spread: guess = "butterfly" if rig.layout.parts.has("antenna") or rig.legs.size() < 6 else "dragonfly"
		elif rig.layout.parts.has("mandible"): guess = "stag"
	elif rig.look.get("horn", {}).get("kind", "") == "claw": guess = "mantis"
	elif rig.look.get("wings", {}).get("kind", "") == "membrane": guess = "butterfly"
	elif rig.look.get("horn", {}).get("kind", "") == "mandible": guess = "stag"
	rig.set_meta("motion_kind", guess)
	return guess


## 按虫名查体形（物品表的 shape 加上面的更正）；查不到给空。
static func kind_for(insect_name: String) -> String:
	if NAME_KIND.has(insect_name): return str(NAME_KIND[insect_name])
	if _shapes.is_empty():
		var doc = JSON.parse_string(FileAccess.get_file_as_string("res://config/items_v2.json"))
		if doc is Dictionary:
			for key in doc.get("items", {}):
				var item: Dictionary = doc.items[key]
				if str(item.get("cls", "")) == "insect": _shapes[str(item.name)] = str(item.get("insect", {}).get("shape", ""))
		_shapes[""] = ""
	return str(SHAPE_KIND.get(str(_shapes.get(insect_name, "")), ""))


static func head_turn(rig) -> float:
	return float(HEAD_TURN.get(kind(rig), 25.0))


## 缓入缓出。
static func smooth(u: float) -> float:
	var x := clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## 每隔 period 秒快抖三下的小脉冲（触角、足尖突然动一下）。
static func twitch(t: float, period: float) -> float:
	var u := fposmod(t, period)
	return sin(u * TAU * 9.0) * (1.0 - u / 0.35) if u < 0.35 else 0.0


## 转过去停一下再转回来的波（−1～1）：在两头停得久，中间过得快。
static func dwell(x: float) -> float:
	var s := sin(TAU * x)
	return signf(s) * pow(absf(s), 0.35)


## 底层小动作（叠在所有站着的动作上）：腹部呼吸、两根触角各自探动、头慢慢转过去停一下、两片颚错开着微动。
static func alive(rig, t: float, amount: float = 1.0) -> void:
	# 幅度按“缩到游戏里的大小（整只约 120 像素）也看得出来”定（主管 2026-11-10）。
	rig.abdomen.scale.y *= 1.0 + 0.06 * amount * sin(TAU * t / 1.6)
	rig.body.scale *= Vector2(1.0 + 0.012 * amount * sin(TAU * t / 1.6), 1.0)
	rig.feeler(-1, (22.0 * sin(TAU * t / 1.1) + 16.0 * twitch(t, 3.7)) * amount)
	rig.feeler(1, (22.0 * sin(TAU * t / 1.4 + 1.3) + 16.0 * twitch(t + 1.9, 4.3)) * amount)
	rig.head.rotation += deg_to_rad(11.0 * amount) * dwell(t / 3.2)
	rig.body.rotation += deg_to_rad(1.6 * amount) * dwell(t / 5.1 + 0.2)
	# 大颚基本合拢（0～5 度），每 5.3 秒偶尔张合一下（0.7 秒、再张开约 12 度，两片错开一点）；威吓、夹击由各自的动作张大。
	# 主管 2026-11-11：原来一直张开 10～20 度，有大颚的虫静止时比整只图张得开。
	rig.jaw(-1, -(2.5 + 2.5 * sin(TAU * t / 1.7) + 12.0 * pulse(t, 5.3, 0.7)) * amount)
	rig.jaw(1, -(2.5 + 2.5 * sin(TAU * t / 1.7 + 0.9) + 12.0 * pulse(t - 0.1, 5.3, 0.7)) * amount)


## 每隔 period 秒来一次的 0→1→0（持续 dur 秒），其余时间是 0。
static func pulse(t: float, period: float, dur: float) -> float:
	var u := fposmod(t, period)
	return sin(u / dur * PI) if u < dur else 0.0


## 待机：底层小动作，上面每 8 秒按体形插几个小节目（开合大颚、理触角、蹭足、抖翅、晃身子……）。
static func idle(rig, t: float) -> void:
	alive(rig, t)
	var k := kind(rig)
	var cyc := fposmod(t, 8.0)
	# 蛾或蜂换上鞘翅后，待机按实际翅组停歇，后翅在飞行时才展开。
	var idle_wing_motion: bool = rig.spread or not rig.layout.get("dorsal_order", false)
	var side := -1 if int(floor(t / 8.0)) % 2 == 0 else 1
	match k:
		"stag", "horn", "ant":
			# 2.0～3.4 秒：大颚慢慢张开再合上（从合拢张到约 24 度，比威吓的 44 度小），两片错开一点；独角仙改成低头拱一下。
			if cyc > 2.0 and cyc < 3.4:
				var u := (cyc - 2.0) / 1.4
				if k == "horn": rig.head.position.y += 4.0 * sin(u * PI); rig.body.position.y -= 1.5 * sin(u * PI)
				else:
					rig.jaw(-1, -2.0 - 22.0 * sin(clampf(u * 1.15, 0.0, 1.0) * PI))
					rig.jaw(1, -2.0 - 22.0 * sin(clampf(u * 1.15 - 0.15, 0.0, 1.0) * PI))
					rig.head.position.y -= 2.0 * sin(u * PI)
		"mantis", "stick":
			# 整只前后轻轻晃，像风里的叶子；螳螂 2.5 秒时把镰送到嘴边理一下。
			rig.body.position.y += 1.6 * sin(TAU * t / 1.9)
			rig.body.rotation += deg_to_rad(1.5) * sin(TAU * t / 2.7)
			if k == "mantis" and cyc > 2.5 and cyc < 3.6:
				var u2 := sin((cyc - 2.5) / 1.1 * PI)
				rig.jaw(side, 26.0 * u2); rig.head.rotation += deg_to_rad(10.0 * side) * u2
		"hopper":
			# 长触角大幅慢扫。
			rig.feeler(-1, 26.0 * sin(TAU * t / 2.3)); rig.feeler(1, 26.0 * sin(TAU * t / 2.9 + 0.8))
		"butterfly":
			# 停着时翅膀慢慢开合，6 秒时快扇两下。
			var fold := 0.5 + 0.5 * sin(TAU * t / 2.4)
			if cyc > 6.0 and cyc < 6.6: fold = 0.5 + 0.5 * sin((cyc - 6.0) / 0.6 * TAU * 2.0)
			if idle_wing_motion: rig.wings_open(0.75 * fold, 1.0)
			# 3.4～4.8 秒：卷着的喙伸出去探一下再卷回来（骨架有口器件 mouth 才有）。
			if rig.head.has_meta("mouth") and cyc > 3.4 and cyc < 4.8:
				var sip := sin((cyc - 3.4) / 1.4 * PI)
				rig.head.get_meta("mouth").scale = Vector2(1.0 - 0.15 * sip, 1.0 + 1.3 * sip)
				rig.head.get_meta("mouth").rotation = deg_to_rad(8.0) * sip * sin((cyc - 3.4) * TAU * 2.0)
		"dragonfly":
			# 腹部一下一下上翘（俯视里是缩短），头快速转一下。
			rig.abdomen.scale.y *= 1.0 - 0.07 * maxf(0.0, sin(TAU * t / 1.3))
			rig.head.rotation += deg_to_rad(14.0) * twitch(t, 2.6)
		"wasp", "cicada":
			# 腹部明显一抽一抽。
			rig.abdomen.scale.y *= 1.0 + 0.05 * sin(TAU * t / 0.55)
			if idle_wing_motion and k == "wasp" and cyc > 3.0 and cyc < 3.5: rig.wings_open(0.25, sin((cyc - 3.0) * TAU * 14.0))
		"spider":
			# 触肢交替摆动，足尖轻点。
			rig.feeler(-1, 20.0 * sin(TAU * t / 0.9)); rig.feeler(1, -20.0 * sin(TAU * t / 0.9))
			for leg in rig.legs.values():
				if leg.get_meta("i") == 0: rig.leg_set(leg, 3.0 * twitch(t + leg.get_meta("s"), 2.2), 0.0, 0.3 * absf(twitch(t + leg.get_meta("s"), 2.2)))
		"waterbug", "strider":
			for leg in rig.legs.values():
				if leg.get_meta("i") > 0: rig.leg_set(leg, 6.0 * sin(TAU * t / 2.2 + leg.get_meta("i")))
	if k in ["ant", "roller"]:
		# 触角不停交替点地。
		rig.feeler(-1, 18.0 * sin(TAU * t / 0.35)); rig.feeler(1, -18.0 * sin(TAU * t / 0.35))
	# 5.0～5.9 秒：理触角（一侧前足抬起勾到头前，把同侧触角从根捋到尖），每轮换一侧。
	if cyc > 5.0 and cyc < 5.9 and not k in ["butterfly", "dragonfly", "strider", "waterbug", "roller"]:
		groom(rig, side, (cyc - 5.0) / 0.9)
	# 7.0～7.8 秒：蹭后足（甲虫、蝗虫、蜂、蝉）。
	elif cyc > 7.0 and cyc < 7.8 and k in ["beetle", "hopper", "wasp", "cicada", "horn"]:
		var rub := (cyc - 7.0) / 0.8
		var up := sin(rub * PI)
		for leg in rig.legs.values():
			if leg.get_meta("last"): rig.leg_set(leg, -14.0 * up + 6.0 * up * sin(rub * TAU * 3.0 + leg.get_meta("s")), 30.0 * up, 0.7 * up)
		rig.abdomen.scale.y *= 1.0 - 0.04 * up


## 理触角（0.9 秒，u 是 0～1 的进度）：抬足 0.2、捋 0.5、放回 0.2。
static func groom(rig, side: int, u: float) -> void:
	var k := smooth(u / 0.22) * (1.0 - smooth((u - 0.78) / 0.22))
	var stroke := clampf((u - 0.22) / 0.56, 0.0, 1.0)
	if str(rig.look.get("horn", {}).get("kind", "")) == "claw":
		# 螳螂这类用镰刀前足理：镰抬到头前，半张开把触角捋下来。
		rig.jaw(side, 24.0 * k)
		rig.claw(side, -22.0 * k + 8.0 * stroke * k, -34.0 * k)
	else:
		for leg in rig.legs.values():
			if leg.get_meta("i") == 0 and leg.get_meta("s") == side:
				rig.leg_set(leg, (-42.0 + 14.0 * stroke) * k, 55.0 * k, k)
	rig.feeler(side, (30.0 + 22.0 * stroke) * k + 5.0 * sin(u * TAU * 5.0) * k)
	rig.head.rotation += deg_to_rad(8.0 * side) * k


## 行走（t 每 1 是两步，也就是一个完整的步态循环走两遍）：三足步态，每条足一步分摆动相（抬腿屈膝往前伸，40%）和
## 支撑相（落地往后划，60%）；身体随步子左右摆、前后微窜，头反着摆把视线稳住，腹部滞后拖着摆。
## 骨架的 turn（−1～1，正是往右转）让外侧足迈大步、内侧足倒踩，头先转、腹后甩。
static func walk(rig, t: float, stride: float = 1.0, turning: float = NAN) -> void:
	var k := kind(rig)
	if k in FLYERS:
		flutter(rig, t)
		return
	var phase := t * 2.0
	var turn := clampf(float(rig.get_meta("turn", 0.0)) if is_nan(turning) else turning, -1.0, 1.0)
	var rowing: bool = k in ["waterbug", "strider"]
	var n: int = maxi(1, rig.legs.size() / 2)
	for leg in rig.legs.values():
		var s: int = leg.get_meta("s"); var i: int = leg.get_meta("i")
		var group := (i + (1 if s > 0 else 0)) % 2
		var p := fposmod(phase + 0.5 * group, 1.0)
		if k == "roller": p = fposmod(phase + float(i) / float(n) * 0.9 + (0.5 if s > 0 else 0.0), 1.0)
		if rowing: p = fposmod(phase, 1.0) # 划水足左右一起划
		var amp := (16.0 if i == 0 else (20.0 if i < n - 1 else 16.0)) * stride
		if rowing: amp = (4.0 if i == 0 else 30.0) * stride
		# 转弯：外侧足步子大，内侧足步子小，急转时内侧倒踩。
		amp *= 1.0 + 0.5 * turn * (-s)
		if absf(turn) > 0.7 and signf(turn) == float(s): amp *= -0.6
		var swing := 0.0; var lift := 0.0; var bend := 0.0
		var air := 0.4 if not rowing else 0.65 # 划水是快划慢收
		if p < air:
			var u := p / air
			swing = lerpf(amp, -amp, smooth(u)); lift = sin(u * PI); bend = 16.0 * sin(u * PI)
			if rowing: lift *= 0.3
		else:
			var v := (p - air) / (1.0 - air)
			swing = lerpf(-amp, amp, v); bend = -6.0 * sin(v * PI)
		rig.leg_set(leg, swing, bend, lift)
	var sway := sin(TAU * phase)
	rig.body.rotation += deg_to_rad(3.0 * stride) * sway
	rig.body.position.x += 0.8 * sway
	rig.body.position.y -= 0.7 * cos(2.0 * TAU * phase)
	rig.head.rotation += -deg_to_rad(1.5 * stride) * sway + deg_to_rad(12.0) * turn
	if k in SOFT_BELLY: rig.abdomen.rotation = -deg_to_rad(4.0 * stride) * sin(TAU * phase - PI * 0.5) - deg_to_rad(10.0) * turn
	rig.abdomen.scale.y *= 1.0 + 0.02 * sway
	rig.head.set_meta("ant", 5.0 * sin(TAU * phase * 2.0))
	rig.feeler(-1, 6.0 * sin(TAU * phase * 2.0 + 0.6)); rig.feeler(1, 6.0 * sin(TAU * phase * 2.0 + 2.1))
	rig.jaw(-1, -8.0); rig.jaw(1, -8.0 - 3.0 * sway)
	if k in ["mantis", "stick"]: rig.body.position.y += 1.8 * sin(TAU * phase * 2.0) # 每步身体前后一晃
	if k == "hopper": rig.feeler(-1, 20.0 * sin(TAU * phase * 0.5)); rig.feeler(1, 20.0 * sin(TAU * phase * 0.5 + 1.0))


## 捕捉足（螳螂、田鳖、红娘华）：reach 0 是折着的静止姿势、1 是三节全甩开伸到最前，负值是折得更紧（蓄力）；
## grab 0～1 是最后一节（胫节那片刀）扣回来抓住。只有两节或一节的骨架自动少做几样。
static func claws(rig, reach: float, grab: float) -> void:
	for s in [-1, 1]:
		rig.claw(s, -68.0 * reach, -95.0 * maxf(reach, 0.0) * (1.0 - grab) + 14.0 * grab + 10.0 * minf(reach, 0.0))


## 原地掉头（u 是 0～1，全长见骨架组件的 ABOUT）：三步转完 180 度。每一步都是头先转过去、胸跟上、腹最后甩过来；
## 外侧三条足往前迈大步，内侧三条足往后倒踩，前后足交替挪。蝶蛾蜻蜓是扑着翅转。
static func about(rig, u: float) -> void:
	var steps := 3.0
	var su := clampf(u, 0.0, 1.0) * steps
	var idx := floorf(minf(su, steps - 0.001))
	var f := su - idx
	walk(rig, u * steps * 0.5, 1.15, 1.0)
	rig.body.rotation += PI * (idx + smooth(f)) / steps
	var lead := sin(f * PI) * (1.0 - 0.3 * u)
	rig.head.rotation += deg_to_rad(16.0) * lead
	rig.head.set_meta("ant", -8.0 * lead)
	if kind(rig) in SOFT_BELLY: rig.abdomen.rotation -= deg_to_rad(14.0) * lead


## 扑翅移动（蝶、蛾、蜻蜓）：蝶是大幅慢扑、上下起伏不规则，蜻蜓是高频小幅、身子很稳。
static func flutter(rig, t: float) -> void:
	var k := kind(rig)
	var rate := 7.0 if k == "butterfly" else 22.0
	var beat := sin(TAU * t * rate)
	rig.wings_open(1.0 if k == "butterfly" else 0.45, beat)
	rig.body.position.y += (2.2 * sin(TAU * t * 1.7) + 1.1 * sin(TAU * t * 2.9 + 1.0)) if k == "butterfly" else 0.5 * sin(TAU * t * 3.0)
	rig.body.scale *= 1.05 + (0.04 * beat if k == "butterfly" else 0.0)
	rig.shadow.scale = Vector2.ONE * 0.8; rig.shadow.modulate.a = 0.65; rig.shadow.position = Vector2(0, 4)
	for leg in rig.legs.values(): rig.leg_set(leg, 0.0, 45.0, 0.9) # 足收到身下
	rig.abdomen.rotation = deg_to_rad(4.0) * sin(TAU * t * 1.7 + 0.6)
	rig.head.set_meta("ant", 10.0)


## 威吓、对峙：0.25 秒把前半身撑高，之后保持、每 0.6 秒往前虚晃一下；按体形张颚、举镰、展翅、举前足。
static func threat(rig, t: float) -> void:
	alive(rig, t, 0.5)
	var k := kind(rig)
	var up := smooth(t / 0.25)
	var feint := maxf(0.0, sin(TAU * t / 0.6)) ** 3.0
	rig.body.scale *= 1.0 + 0.08 * up
	rig.shadow.scale = Vector2.ONE * (1.0 - 0.08 * up); rig.shadow.position = Vector2(0, 3.0 * up)
	rig.body.position.y -= 2.5 * up * feint
	rig.head.position.y -= 3.0 * up
	rig.head.set_meta("ant", -22.0 * up)
	for leg in rig.legs.values():
		var i: int = leg.get_meta("i")
		if i == 0: rig.leg_set(leg, -8.0 * up, -14.0 * up) # 前足撑直
		else: rig.leg_set(leg, 5.0 * up * (1.0 if leg.get_meta("last") else 0.0), 0.0)
	match k:
		"stag", "ant":
			# 大颚张到最大，两片左右错动。
			rig.jaw(-1, (-44.0 + 7.0 * sin(TAU * t / 0.5)) * up)
			rig.jaw(1, (-44.0 - 7.0 * sin(TAU * t / 0.5)) * up)
		"horn":
			rig.head.position.y -= 4.0 * up; rig.head.scale = Vector2(1.0, 1.0 + 0.12 * up)
			# 鞘翅弹开一下再合上（露出一点后翅），约 1.6 秒一次（主管 2026-11-11：给用户看鞘翅能动）。
			rig.wings_open(0.4 * up * maxf(0.0, sin(TAU * t / 1.6)), 0.0)
		"mantis":
			rig._jaws(-42.0 * up); claws(rig, 0.4 * up, 0.0) # 双镰高举、半张开
			rig.wings_open(0.85 * up, sin(TAU * t / 0.3))
		"butterfly": rig.wings_open(0.0); rig.body.scale *= 1.0 + 0.04 * up
		"hopper", "cicada": rig.wings_open(0.4 * up, sin(TAU * t * 16.0))
		"wasp":
			rig.wings_open(0.5 * up, sin(TAU * t * 20.0))
			rig.abdomen.scale.y *= 1.0 - 0.18 * up # 腹部前勾亮出刺
		"dragonfly": rig.abdomen.scale.y *= 1.0 - 0.15 * up
		"spider":
			# 只举第一对足、往两侧撇开、伸直（膝弯了长腿的蛛足尖会在头顶合成拱），第二对不动。2026-11-11 改：原来前两对足一起往前转 38°，
			# 开场、胜利画面放大后像头上长了两对角（第 8 组拼虫发现，主管转）。
			for leg in rig.legs.values():
				if leg.get_meta("i") == 0: rig.leg_set(leg, (16.0 + 4.0 * sin(TAU * t / 0.4)) * up, -12.0 * up, 0.5 * up)
			rig.feeler(-1, -25.0 * up); rig.feeler(1, -25.0 * up)
		"beetle": rig.wings_open(0.3 * up)


## 受击（u 是 0～1，全长 0.35 秒）：沿受击方向后挫并压扁，头缩、触角往后甩，六足向外撑开；回弹时过头一点再站稳。
static func hit(rig, u: float) -> void:
	var e := exp(-6.0 * u) * cos(u * 13.0)
	var e0 := exp(-6.0 * u)
	rig.body.position.y += 4.0 * e
	rig.body.scale *= Vector2(1.0 + 0.08 * e, 1.0 - 0.1 * e)
	rig.body.rotation += 0.12 * sin(38.0 * u) * exp(-5.0 * u)
	rig.flash = exp(-8.0 * u)
	rig.head.position.y += 3.0 * e0
	rig.head.set_meta("ant", 30.0 * e0)
	rig.feeler(-1, 10.0 * sin(u * 40.0) * e0); rig.feeler(1, -10.0 * sin(u * 34.0) * e0)
	rig._jaws(-18.0 * e0)
	for leg in rig.legs.values():
		var i: int = leg.get_meta("i")
		rig.leg_set(leg, (-10.0 if i == 0 else (12.0 if leg.get_meta("last") else 2.0)) * e0, -10.0 * e0)
	if kind(rig) in SOFT_BELLY: rig.abdomen.rotation = 0.1 * sin(u * 22.0) * e0


## 仰面蹬腿：六条足各蹬各的（频率不同、膝大幅屈伸），腹部左右扭，颚一张一合。strength 越大越急。
static func flail(rig, t: float, strength: float) -> void:
	for leg in rig.legs.values():
		var s: int = leg.get_meta("s"); var i: int = leg.get_meta("i")
		var f := 3.2 + 0.47 * i + (0.55 if s > 0 else 0.0)
		rig.leg_set(leg, 26.0 * strength * sin(TAU * f * t + i * 1.3 + s), 30.0 + 28.0 * sin(TAU * f * 1.3 * t + i * 0.7), 0.4)
	rig.head.set_meta("ant", 18.0 * strength * sin(TAU * 4.0 * t))
	rig.feeler(-1, 12.0 * sin(TAU * 5.3 * t)); rig.feeler(1, 12.0 * sin(TAU * 4.1 * t + 1.0))
	if kind(rig) in SOFT_BELLY: rig.abdomen.rotation = 0.14 * strength * sin(TAU * 1.9 * t)
	rig.jaw(-1, -14.0 + 14.0 * sin(TAU * 2.6 * t)); rig.jaw(1, -14.0 + 14.0 * sin(TAU * 2.6 * t + 1.1))


## 死亡（仰面之后）：蹬腿越来越弱，足慢慢蜷向腹部（膝全屈），抽动两下，不动。
static func curl(rig, t: float) -> void:
	var fade := clampf(1.0 - t / 1.6, 0.0, 1.0)
	var spasm := 0.0
	for at in [1.9, 2.5]:
		if t > at and t < at + 0.18: spasm = sin((t - at) / 0.18 * PI)
	for leg in rig.legs.values():
		var s: int = leg.get_meta("s"); var i: int = leg.get_meta("i")
		var toward: float = -rig._base(leg) * 0.55 * (1.0 - fade) # 往身体中线收
		rig.leg_set(leg, toward + 24.0 * fade * sin(TAU * 4.0 * t + i * 1.3 + s) + 8.0 * spasm, lerpf(70.0, 30.0, fade) - 14.0 * spasm, 0.5 + 0.3 * (1.0 - fade))
	rig.head.set_meta("ant", 16.0 * fade * sin(TAU * 3.0 * t) + 25.0 * (1.0 - fade))
	rig.jaw(-1, -10.0 * fade); rig.jaw(1, -10.0 * fade)
	rig.abdomen.scale.y *= 1.0 - 0.05 * (1.0 - fade)


## 飞行（循环）：翅膀全开高频扇，足收到身下（膝弯起来），身体小幅起伏；蝶蛾扇得慢而大。
static func fly(rig, t: float) -> void:
	var k := kind(rig)
	var rate := 7.0 if k == "butterfly" else (22.0 if k in ["dragonfly", "wasp", "cicada"] else 14.0)
	rig.wings_open(1.0, sin(TAU * t * rate))
	rig.body.scale *= LIFT
	rig.body.position.y += -5.0 + 0.8 * sin(TAU * t / 0.5)
	rig.shadow.scale = Vector2(0.7, 0.7); rig.shadow.modulate.a = 0.6; rig.shadow.position = Vector2(0, 5)
	for leg in rig.legs.values(): rig.leg_set(leg, 18.0 if leg.get_meta("last") else (0.0 if leg.get_meta("i") > 0 else -12.0), 48.0, 0.9)
	rig.head.set_meta("ant", -12.0)
	rig.feeler(-1, 5.0 * sin(TAU * t * 3.0)); rig.feeler(1, 5.0 * sin(TAU * t * 3.0 + 1.0))
	if k in SOFT_BELLY: rig.abdomen.rotation = deg_to_rad(3.0) * sin(TAU * t * 1.7)


## 飞起来时整只放大多少（俯视里离地 = 变大、影子变小拉开）。
const LIFT := 1.14


## 起飞（u 是 0～1，全长见骨架组件的 TAKEOFF）：伏低蓄力 → 鞘翅弹开、后翅展开 → 越扇越快离地，足收到身下。
static func takeoff(rig, u: float) -> void:
	var k := kind(rig)
	var rate := 7.0 if k == "butterfly" else 22.0
	if u < 0.3:
		var c := smooth(u / 0.3)
		rig.body.scale *= Vector2(1.0 + 0.04 * c, 1.0 - 0.05 * c)
		for leg in rig.legs.values(): rig.leg_set(leg, 0.0, 22.0 * c)
		rig.head.set_meta("ant", -16.0 * c)
		if k in FLYERS: rig.wings_open(0.4 * c, -1.0)
		return
	var v := (u - 0.3) / 0.7
	var open := smooth(minf(1.0, v / 0.3))
	rig.wings_open(open, sin(TAU * v * 0.7 * rate * (0.5 + 0.5 * v)))
	var up := smooth(maxf(0.0, (v - 0.2) / 0.8))
	rig.body.scale *= lerpf(1.0, LIFT, up)
	rig.body.position.y -= 5.0 * up
	rig.shadow.scale = Vector2.ONE * lerpf(1.0, 0.7, up); rig.shadow.modulate.a = lerpf(1.0, 0.6, up); rig.shadow.position = Vector2(0, 5.0 * up)
	for leg in rig.legs.values(): rig.leg_set(leg, (18.0 if leg.get_meta("last") else 0.0) * up, lerpf(22.0, 48.0, up), 0.9 * up)
	rig.head.set_meta("ant", -12.0)


## 落地（u 是 0～1，全长见 LAND）：足先伸出 → 着地一压一弹 → 后翅先收、鞘翅再合上。
static func land(rig, u: float) -> void:
	var k := kind(rig)
	var rate := 7.0 if k == "butterfly" else 22.0
	var down := smooth(minf(1.0, u / 0.45))
	rig.body.scale *= lerpf(LIFT, 1.0, down)
	rig.body.position.y -= 5.0 * (1.0 - down)
	rig.shadow.scale = Vector2.ONE * lerpf(0.7, 1.0, down); rig.shadow.modulate.a = lerpf(0.6, 1.0, down); rig.shadow.position = Vector2(0, 5.0 * (1.0 - down))
	for leg in rig.legs.values(): rig.leg_set(leg, 0.0, lerpf(48.0, -6.0, smooth(minf(1.0, u / 0.35))), 0.9 * (1.0 - smooth(minf(1.0, u / 0.3))))
	if u > 0.45 and u < 0.62: # 着地压扁一下
		var s := sin((u - 0.45) / 0.17 * PI)
		rig.body.scale *= Vector2(1.0 + 0.05 * s, 1.0 - 0.06 * s)
	var fold := 1.0 - smooth(clampf((u - 0.5) / 0.5, 0.0, 1.0))
	rig.wings_open(fold if not k in FLYERS else maxf(fold, 0.3), sin(TAU * u * rate * 0.3) * fold)


## 鸣叫（k 是 0～1 的起落，t 是秒）：蟋蟀螽斯抬起前翅高速小幅摩擦；蝉是腹部高速鼓动、翅微开；别的虫抖触角。
static func sing(rig, k: float, t: float) -> void:
	var who := kind(rig)
	if who == "cicada":
		rig.abdomen.scale.y *= 1.0 + 0.06 * k * sin(TAU * t * 12.0)
		rig.wings_open(0.12 * k)
	elif who == "hopper":
		for s in rig.wings: rig.wings[s].rotation = s * deg_to_rad(-30.0 * k - 5.0 * k * sin(TAU * t * 22.0))
		rig.abdomen.scale.y *= 1.0 + 0.03 * k * sin(TAU * t * 6.0)
	else:
		for s in rig.wings: rig.wings[s].rotation = s * deg_to_rad(-10.0 * k - 6.0 * k * sin(TAU * t * 22.0))
	rig.head.position.y -= 3.0 * k
	rig.head.set_meta("ant", 30.0 * k)
	rig.body.position.y -= 1.0 * k


## 被夹住、被丝缠住：身子拧着往外挣，足撑地乱蹬（膝一屈一伸），触角乱甩，颚朝对方空咬。
static func struggle(rig, t: float) -> void:
	for leg in rig.legs.values():
		var s: int = leg.get_meta("s"); var i: int = leg.get_meta("i")
		var f := 4.0 + 0.6 * i + (0.4 if s > 0 else 0.0)
		rig.leg_set(leg, 24.0 * sin(TAU * f * t + i * 1.7 + s), 14.0 + 16.0 * sin(TAU * f * t * 1.2 + i), 0.25 * maxf(0.0, sin(TAU * f * t + i)))
	rig.body.rotation += 0.12 * sin(TAU * 2.2 * t) + 0.04 * sin(TAU * 5.1 * t)
	rig.body.position.x += 1.2 * sin(TAU * 3.1 * t)
	rig.jaw(-1, -18.0 + 18.0 * sin(TAU * 3.0 * t)); rig.jaw(1, -18.0 + 18.0 * sin(TAU * 3.0 * t + 1.2))
	rig.head.set_meta("ant", 22.0 * sin(TAU * 5.0 * t))
	rig.feeler(-1, 14.0 * sin(TAU * 6.3 * t)); rig.feeler(1, 14.0 * sin(TAU * 4.9 * t + 0.7))
	rig.abdomen.scale.y *= 1.0 + 0.06 * sin(TAU * 3.0 * t)
	if kind(rig) in SOFT_BELLY: rig.abdomen.rotation = 0.16 * sin(TAU * 2.2 * t + 0.8)


## 赢了（循环）：撑着威吓的架势，一下一下往上挺；蟋蟀螽斯和蝉边挺边叫，蝶蛾扇翅。
static func win(rig, t: float) -> void:
	threat(rig, t + 0.3)
	var beat := absf(sin(t * PI * 1.2))
	rig.body.scale *= 1.0 + 0.05 * beat
	rig.body.position.y -= 3.0 * beat
	var k := kind(rig)
	if k in ["hopper", "cicada"]: sing(rig, 0.6 + 0.4 * beat, t)
	elif k == "butterfly": rig.wings_open(0.8 * beat, 1.0)
	elif k == "horn": rig.head.position.y -= 3.0 * beat


# ---------- 虫子动作四点（2026-11-17，用户 11-16 定；设计见 docs/gameplay/虫子动作设计.md 第九节） ----------

const RETREAT := 1.4 ## 败退一遍多长（秒）
const NOTICE := 0.7 ## 察觉一下多长


## 败退：身子缩低、触角往后贴，倒退两步（足往后倒踩），再原地掉头（三步转 180 度）背对着走开。u 是 0～1。
static func retreat(rig, u: float) -> void:
	var back: float = clampf(u / 0.45, 0.0, 1.0)
	var turn: float = clampf((u - 0.45) / 0.55, 0.0, 1.0)
	if u < 0.45:
		walk(rig, -back * 1.2, 0.8) # 倒着放步态：足往后倒踩
		rig.body.position.y += 12.0 * smooth(back)
	else:
		about(rig, turn)
		rig.body.position.y += 12.0
	rig.body.scale *= Vector2(1.04, 0.93) # 缩低
	rig.head.position.y += 3.0
	rig.head.set_meta("ant", 34.0) # 触角往后贴
	rig.abdomen.scale.y *= 0.96


## 察觉（捉虫时被手、脚步惊到）：一顿——身子僵住压低一点，两根触角猛地竖起前指再一抖，头转向惊动它的方向（画面写进 look），
## 之后保持警觉（触角竖着微微探）。u 是秒数。
static func notice(rig, t: float) -> void:
	var k: float = smooth(clampf(t / 0.12, 0.0, 1.0))
	var freeze := 1.0 - clampf((t - NOTICE) / 0.3, 0.0, 1.0) * 0.5
	rig.body.scale *= Vector2(1.0 + 0.03 * k, 1.0 - 0.05 * k * freeze)
	rig.head.set_meta("ant", -36.0 * k) # 竖起前指
	var flick := twitch(t, 0.9) * 0.6
	rig.feeler(-1, 10.0 * flick + 4.0 * sin(t * TAU * 1.3))
	rig.feeler(1, -10.0 * flick + 4.0 * sin(t * TAU * 1.1 + 0.7))
	rig.abdomen.scale.y *= 1.0 + 0.04 * sin(t * TAU * 2.4) * k # 腹部急促地喘


## 吃东西：头低下往前探，大颚一张一合嚼（约每秒三下），触角往下点着碰食物，前足扶着；身子跟着嚼一点一点。drink：慢一些、头一点一点地吸水。
static func eat(rig, t: float, drink: bool = false) -> void:
	alive(rig, t, 0.4)
	var rate := 1.2 if drink else 3.0
	var chew := 0.5 + 0.5 * sin(t * TAU * rate)
	rig.head.position.y -= 5.0 + 2.0 * chew
	rig.head.scale *= 0.96
	rig.jaw(-1, -18.0 * chew + 4.0); rig.jaw(1, -18.0 * (0.5 + 0.5 * sin(t * TAU * rate + 0.6)) + 4.0)
	rig.head.set_meta("ant", 24.0 + 10.0 * sin(t * TAU * 0.8))
	rig.body.position.y -= 1.5 * chew
	for leg in rig.legs.values():
		if int(leg.get_meta("i")) == 0: rig.leg_set(leg, -14.0, 24.0)


## 钻进朽木（u 0→1）：前足刨两下、头往下扎，身子一点点变小没进去（变淡由虫箱画面按进度调整只虫的透明度）；倒过来播就是钻出来。
static func burrow(rig, u: float) -> void:
	walk(rig, u * 2.0, 0.6)
	var dig := absf(sin(u * TAU * 2.5))
	for leg in rig.legs.values():
		if int(leg.get_meta("i")) == 0: rig.leg_set(leg, -20.0 + 30.0 * dig, 20.0)
	rig.head.position.y += 4.0 * u
	rig.body.scale *= 1.0 - 0.45 * smooth(u)


## 爬树枝：身子离地（放大、影子错开），步子又慢又大、每条腿伸得远去够枝条，停一下张望。
static func climb(rig, t: float) -> void:
	walk(rig, t * 0.6, 1.35)
	rig.body.scale *= 1.1
	rig.shadow.scale = Vector2.ONE * 0.8; rig.shadow.modulate.a = 0.6; rig.shadow.position = Vector2(0, 10)
	rig.head.set_meta("ant", -12.0 + 8.0 * sin(t * TAU * 0.5))

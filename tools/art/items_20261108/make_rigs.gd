extends SceneTree
## 新虫的斗虫骨架（2026-11-09 用户：用旧的 7 只骨架当模板，给新画的 100 只拼骨架）。
## 每只按身体结构套 assets/minigames/battle/rigs/ 的一只模板（甲虫→锹形虫、蝶蛾→凤蝶、蜻蜓豆娘→大蜻蜓、蝉和直翅类→蟋蟀、
## 螳螂和捕捉足的水生虫→螳螂、蜂蚁→蚂蚁、蜘蛛蝎子→跳蛛；独角仙幼虫是幼虫，不拼）：
## - 躯干、头、腹（和腹面图）：接点在图里的比例、彼此的相对位置照模板，按新部件的大小换算；腹面图缩到和背面同高。
## - 腿、触角、大颚（螳螂是镰刀前足）、翅膀：接点在部件图里自己找（腿、触角、大颚取关节圆头那端，膜翅取窄的那端，鞘翅取内侧上角），
##   挂的位置照模板相对躯干（或头）的位置，再转到和模板同一个朝向、同一个弯法。模板没有的部件借别的模板（触角借蚂蚁、翅膀借蟋蟀）。
## - 部件都按同一个比例（同一张部件表画的），整只的长度和模板差不多；front（原点到颚尖，模板里是手调的）按新虫和模板几何长度之比换算。
## 写成 assets/items/insect_parts/insect_NNN_rig.json（部件文件名相对这个目录）。
## Godot_console --headless --path . --script res://tools/art/items_20261108/make_rigs.gd [-- 编号 …]
##   check：拿 7 只模板自己算 front，和模板里手调的值对比（检查换算）。

const PARTS := "res://assets/items/insect_parts/"
const INDEX := "res://assets/items/index.json"
const TPL := "res://assets/minigames/battle/rigs/"
const GROUPS := {
	"stag_beetle": [1, [3, 22], 74, 75, 79, 86, 87, 91, [95, 98]],
	"swallowtail": [[23, 37], 92, 99],
	"giant_dragonfly": [[38, 45], 76, 78, 85],
	"cricket": [[46, 62], 65, 88, 90, 94, 100],
	"mantis": [63, 64, 71, 73],
	"ant": [[66, 70], 72, 77, 80, 89],
	"jumping_spider": [[81, 84], 93],
}
const SKIP := {2: "独角仙幼虫是幼虫，斗虫里用幼虫画法", 48: "部件表翅膀碎成几块，要人工看", 65: "竹节虫身体太细，部件切碎了，要人工看", 72: "水黾部件切碎了，要人工看"}
## 大颚（螯肢）明显、要装上的：锹形虫、步行虫、虎甲、蚂蚁、蚁狮、蜘蛛；别的虫口器很小，部件表里画大了，装上像头顶一顶冠
const MANDIBLES := [3, 4, 5, 6, 7, 20, 21, 69, 77, 81, 82, 83, 89]
const NO_WINGS := [65, 72, 84, 93]  # 第一行多出来的不是翅膀（竹节虫身体节、水黾和盲蛛的腿、蝎子的钳尾）
const SHARED_HINDWING := "shared_hindwing.png"  # 借旧锹形虫的后翅（部件表没画后翅的虫共用，暂定）
const BORROW := {"antenna": "ant", "elytron": "cricket", "hindwing": "giant_dragonfly", "mandible": "stag_beetle"}

const MATCH_DIR := "res://.test_runs/rig_match/"
const MATCH_OK := 0.5  # 比对得分（0 一模一样，1 完全不像）低于这个才用找到的位置
var tpl := {}  # 模板名 → {layout, info: {部件: 几何}}
var jobs_mode := false  # -- jobs：只写比对任务（match_parts.ps1 去找），骨架照估的先写
var jobs := []
var match_result := {}  # 编号 → {部件: {score, s, rot, mirror, x, y}}
var notes := []


func _initialize() -> void:
	var args := Array(OS.get_cmdline_user_args())
	for name in GROUPS:
		tpl[name] = _load_template(name)
	DirAccess.copy_absolute(ProjectSettings.globalize_path(TPL + str(tpl.stag_beetle.layout.parts.hindwing.file)), ProjectSettings.globalize_path(PARTS + SHARED_HINDWING))
	jobs_mode = not args.is_empty() and args[0] == "jobs"
	if jobs_mode:
		args = args.slice(1)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MATCH_DIR))
	elif FileAccess.file_exists(MATCH_DIR + "result.json"):
		match_result = JSON.parse_string(FileAccess.get_file_as_string(MATCH_DIR + "result.json"))
	if not args.is_empty() and args[0] == "check":
		for name in tpl:
			var t: Dictionary = tpl[name]
			print("%s front 手调 %s，算出 %.0f" % [name, t.layout.get("front", 190), _front(t.layout, t.info)])
		quit()
		return
	var by_no := {}
	for name in GROUPS:
		for g in GROUPS[name]:
			if g is Array:
				for n in range(g[0], g[1] + 1):
					by_no[n] = name
			else:
				by_no[g] = name
	var parts := {}  # 编号 → [{use, file, n}]
	var items := {}
	for e in JSON.parse_string(FileAccess.get_file_as_string(INDEX)).files:
		if str(e.kind) == "insect_parts":
			var no := int(str(e.sheet).substr(7, 3))
			if not parts.has(no):
				parts[no] = []
			parts[no].append(e)
			items[no] = str(e.item)
	var want := args.map(func(a): return int(a))
	var made := 0
	for no in range(1, 101):
		if not want.is_empty() and not no in want:
			continue
		if SKIP.has(no):
			notes.append("%03d %s：%s" % [no, items.get(no, ""), SKIP[no]])
			continue
		if not parts.has(no):
			notes.append("%03d 没有部件" % no)
			continue
		var rig := _make(no, str(items[no]), by_no[no], parts[no])
		if rig.is_empty():
			continue
		var path := ProjectSettings.globalize_path(PARTS + "insect_%03d_rig.json" % no)
		var f: FileAccess = null
		for attempt in 20:  # 杀毒软件扫刚写的文件时偶尔打不开，等一下再试
			f = FileAccess.open(path, FileAccess.WRITE)
			if f != null:
				break
			OS.delay_msec(100)
		if f == null:
			notes.append("%03d 骨架文件写不进去" % no)
			continue
		f.store_string(JSON.stringify(rig, " "))
		f.close()
		made += 1
	if jobs_mode:
		var jf := FileAccess.open(ProjectSettings.globalize_path(MATCH_DIR + "jobs.json"), FileAccess.WRITE)
		jf.store_string(JSON.stringify(jobs, " "))
		jf.close()
		print("JOBS %d 只" % jobs.size())
	for n in notes:
		print("NOTE ", n)
	print("DONE 骨架 %d 只" % made)
	quit()


## ---------- 模板 ----------

func _load_template(name: String) -> Dictionary:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TPL + name + "_rig.json"))
	var info := {}
	for key in layout.parts:
		var spec: Dictionary = layout.parts[key]
		if not spec.has("file"):
			continue
		var img := Image.load_from_file(ProjectSettings.globalize_path(TPL + str(spec.file)))
		img.convert(Image.FORMAT_RGBA8)
		var g := _info(img)
		var pivot := _v(spec.pivot)
		# 部件的末端：离接点最远的不透明点；转到骨架里的朝向和弯法（重心在接点到末端连线的哪一边）
		var tip := _farthest(g.pts, pivot)
		var fx := -1.0 if spec.get("flip", false) else 1.0
		var fy := -1.0 if spec.get("flip_y", false) else 1.0
		var rot := float(spec.get("rot", 0.0))
		var dir := _xf(tip - pivot, fx, fy, rot)
		var mass := _xf(g.c - pivot, fx, fy, rot)
		g["angle"] = dir.angle()
		g["tip_len"] = (tip - pivot).length()
		g["chir"] = signf(dir.cross(mass)) if absf(dir.cross(mass)) > 1.0 else 1.0
		info[key] = g
	return {"layout": layout, "info": info}


## 部件的显示外框（骨架坐标）：节点位置 at、接点 pivot、缩放 k、图大小（不管旋转，只给躯干、头、腹用）。
static func _box(at: Vector2, pivot: Vector2, k: float, size: Vector2) -> Rect2:
	return Rect2(at - pivot * k, size * k)


## 模板里一个部件相对父外框（躯干或头）的位置：(-1,-1) 左上角、(1,1) 右下角。
static func _rel(p: Vector2, box: Rect2) -> Vector2:
	var half := box.size * 0.5
	return (p - box.get_center()) / Vector2(maxf(half.x, 1.0), maxf(half.y, 1.0))


static func _unrel(u: Vector2, box: Rect2) -> Vector2:
	return box.get_center() + u * box.size * 0.5


func _tpl_box(t: Dictionary, key: String) -> Rect2:
	var spec: Dictionary = t.layout.parts[key]
	if not t.info.has(key):  # 跳蛛的头没有图：当成躯干前面一个小方块
		var th := _tpl_box(t, "thorax")
		return Rect2(_v(spec.at) - Vector2(th.size.x * 0.3, th.size.y * 0.25), Vector2(th.size.x * 0.6, th.size.y * 0.3))
	return _box(_v(spec.at), _v(spec.pivot), float(spec.get("scale", 1.0)), t.info[key].size)


## 骨架原点到最前面（颚尖或头顶）的距离。
func _front(layout: Dictionary, info: Dictionary) -> float:
	var p: Dictionary = layout.parts
	var top := 0.0
	if info.has("head"):
		top = minf(top, _tpl_box_of(layout, info, "head").position.y)
	if p.has("mandible") and info.has("mandible"):
		var spec: Dictionary = p.mandible
		var claw := str(layout.get("horn", "mandible")) == "claw"
		var node := _v(spec.at) + (Vector2.ZERO if claw else _v(p.head.at))
		var fx := -1.0 if spec.get("flip", false) else 1.0
		var fy := -1.0 if spec.get("flip_y", false) else 1.0
		var k := float(spec.get("scale", 1.0))
		for q in info.mandible.hull:
			top = minf(top, (node + _xf((q - _v(spec.pivot)) * k, fx, fy, float(spec.get("rot", 0.0)))).y)
	return -top


func _tpl_box_of(layout: Dictionary, info: Dictionary, key: String) -> Rect2:
	var spec: Dictionary = layout.parts[key]
	return _box(_v(spec.at), _v(spec.pivot), float(spec.get("scale", 1.0)), info[key].size)


## ---------- 新虫 ----------

func _make(no: int, item: String, tname: String, entries: Array) -> Dictionary:
	var t: Dictionary = tpl[tname]
	var tl: Dictionary = t.layout
	entries.sort_custom(func(a, b): return int(a.n) < int(b.n))
	var by := {}
	var wings := []
	var row1 := []
	for e in entries:
		var use := str(e.use)
		by[use] = e
		if use.begins_with("wing"):
			wings.append(e)
		elif use == "antenna" or use.begins_with("mouth") or use.begins_with("limb") or use.begins_with("leg_"):
			row1.append(e)
	for need in ["head", "thorax", "abdomen"]:
		if not by.has(need):
			notes.append("%03d %s：没有 %s，没拼" % [no, item, need])
			return {}
	if row1.size() < 3:
		notes.append("%03d %s：腿不到 3 条，没拼" % [no, item])
		return {}
	var img := {}  # 用途 → Image
	var geo := {}
	for e in entries:
		var im := Image.load_from_file(ProjectSettings.globalize_path(PARTS + str(e.file).get_file()))
		im.convert(Image.FORMAT_RGBA8)
		img[str(e.use)] = im
		geo[str(e.use)] = _info(im)
	# 头上的附肢（腿前面那几件）：提示词的顺序是触角、口器。触角常画成左右一对两件（大小、长短差不多），用右边那件、左右靠镜像；
	# 剩下的最大一件当口器（大颚）。只有一件时细长的算触角。
	var legs := row1.slice(row1.size() - 3)
	var heads := row1.slice(0, row1.size() - 3)
	var antenna := ""
	var mouths := []
	if heads.size() == 1:
		if _thin(geo[str(heads[0].use)]):
			antenna = str(heads[0].use)
		else:
			mouths = heads
	elif heads.size() >= 2:
		var a0: Dictionary = geo[str(heads[0].use)]
		var a1: Dictionary = geo[str(heads[1].use)]
		var pair: bool = absf(a0.area - a1.area) < 0.3 * maxf(a0.area, a1.area) and absf(a0.len - a1.len) < 0.25 * maxf(a0.len, a1.len)
		antenna = str(heads[1].use) if pair else str(heads[0].use)
		mouths = heads.slice(2 if pair else 1)
	var mouth := ""
	if not mouths.is_empty():
		mouths.sort_custom(func(a, b): return geo[str(a.use)].area > geo[str(b.use)].area)
		mouth = str(mouths[0].use)
	var pl := {}  # 新骨架的 parts
	var files := {}  # 骨架部件 → 用途
	# 部件比例：头、胸、腹总高和模板一样长
	var tsum := 0.0
	for key in ["head", "thorax", "abdomen"]:
		if t.info.has(key):
			tsum += _tpl_box(t, key).size.y
	var nsum: float = geo.head.size.y + geo.thorax.size.y + geo.abdomen.size.y
	if not t.info.has("head"):
		nsum -= geo.head.size.y
	var k := tsum / maxf(1.0, nsum)
	# 躯干：原点在躯干外框里的相对位置、接点比例照模板
	var tbox := _tpl_box(t, "thorax")
	var u0 := _rel(Vector2.ZERO, tbox)
	var tsize: Vector2 = geo.thorax.size
	var nbox := Rect2(Vector2.ZERO, tsize * k)
	nbox.position = -(u0 + Vector2.ONE) * nbox.size * 0.5
	_body(pl, files, "thorax", "thorax", t, nbox, tsize, k, nbox)
	# 头、腹：节点位置相对躯干外框、接点比例照模板
	var hbox := _place(pl, files, "head", "head", t, geo, k, nbox, tbox)
	_place(pl, files, "abdomen", "abdomen", t, geo, k, nbox, tbox)
	for pair in [["head_belly", "head"], ["thorax_belly", "thorax"], ["abdomen_belly", "abdomen"]]:
		if by.has(pair[0]):
			_belly(pl, files, pair[0], pair[1], geo, k)
	# 腿
	var leg_keys: Array = tl.get("legs", ["leg_front", "leg_mid", "leg_hind"])
	var leg_src := [str(legs[0].use), str(legs[1].use), str(legs[2].use)]
	var claw := str(tl.get("horn", "mandible")) == "claw"
	if claw:
		leg_src = [str(legs[1].use), str(legs[2].use)]  # 螳螂：前腿是镰刀，挂在大颚槽
	elif leg_keys.size() == 4:
		leg_src = [str(legs[0].use), str(legs[1].use), str(legs[1].use), str(legs[2].use)]  # 蜘蛛四对腿：只画了三条，中间那条用两次
	for i in leg_keys.size():
		_limb(pl, files, leg_keys[i], leg_src[i], t, tname, geo, img, k, nbox, tbox, "thick")
	# 镰刀前足、大颚（螯肢）
	if claw:
		_limb(pl, files, "mandible", str(legs[0].use), t, tname, geo, img, k, nbox, tbox, "thick")
	elif mouth != "" and no in MANDIBLES:
		# 大颚：只给整只样子里看得见大颚的虫装（用户 2026-11-09：瓢虫这种从上面看不到颚，装上张开时像嘴上多一把钳子）。
		# 一对画在一件里的切出右半边单独存一张，左右靠镜像才能张合
		var mt: Dictionary = t if t.layout.parts.has("mandible") else tpl[BORROW.mandible]
		var mo := mouth
		if _sym(img[mouth]) > 0.8:
			mo = _half_jaw(no, mouth, img, geo, by)
		_limb(pl, files, "mandible", mo, mt, tname, geo, img, k, hbox, _tpl_box(mt, "head"), "thick", true)
	if antenna != "" and _head_has_antennae(img.head):
		notes.append("%03d 头那件自己画了触角，不另装" % no)
		antenna = ""
	if antenna != "":
		var src_t: Dictionary = t if t.layout.parts.has("antenna") else tpl[BORROW.antenna]
		_limb(pl, files, "antenna", antenna, src_t, tname, geo, img, k, hbox, _tpl_box(src_t, "head"), "thick", true)
	# 翅膀：第一件当前翅（甲虫是鞘翅），第二件不是第一件的镜像时当后翅
	var es := {}  # 甲虫鞘翅：一对画成两件 {left, right}，画成一整块 {pair, right, r_off}（right 是右半片）
	if not wings.is_empty() and tname != "jumping_spider" and not no in NO_WINGS:
		var w1 := str(wings[0].use)
		var w2 := ""
		if wings.size() > 1:
			var a: Dictionary = geo[w1]
			var b: Dictionary = geo[str(wings[1].use)]
			if tl.get("wings_spread", false):
				# 展翅的（蝶蛾、蜻蜓）：两件就是前翅和后翅（大小差不多，不是镜像）；更细长的那件当前翅
				if b.size.x / maxf(1.0, b.size.y) > a.size.x / maxf(1.0, a.size.y):
					w2 = w1
					w1 = str(wings[1].use)
				else:
					w2 = str(wings[1].use)
			else:
				var pair_like: bool = absf(a.area - b.area) < 0.18 * maxf(a.area, b.area) and absf(a.size.y - b.size.y) < 0.15 * a.size.y
				if not pair_like:
					w2 = str(wings[1].use)
		var ft: Dictionary = t if t.layout.parts.has("elytron") else tpl[BORROW.elytron]
		if tname == "stag_beetle":
			# 鞘翅成对画成两件时，第一件（左边那件）就是左鞘翅；只有一件时再按内侧边是直的来判断
			if wings.size() == 1 and _sym(img[w1]) > 0.8:  # 两片鞘翅画成一整块：切出右半片当右鞘翅，左边镜像（展翅时才不会整块交叉）
				var whole_pair := w1
				w1 = _half_piece(no, w1, "elytron", img, geo, by)
				es = {"pair": whole_pair, "right": w1, "r_off": float(img[whole_pair].get_width() / 2)}
				_elytron(pl, files, w1, ft, geo, img, k, nbox, _tpl_box(ft, "thorax"), -1)
			else:
				if wings.size() > 1 and w2 == "":
					es = {"left": w1, "right": str(wings[1].use)}
				_elytron(pl, files, w1, ft, geo, img, k, nbox, _tpl_box(ft, "thorax"), 1 if wings.size() > 1 and w2 == "" else 0)
		else:
			_limb(pl, files, "elytron", w1, ft, tname, geo, img, k, nbox, _tpl_box(ft, "thorax"), "thin")
		if w2 != "":
			var ht: Dictionary = t if t.layout.parts.has("hindwing") else tpl[BORROW.hindwing]
			_limb(pl, files, "hindwing", w2, ht, tname, geo, img, k, nbox, _tpl_box(ht, "thorax"), "thin")
		elif not tl.get("wings_spread", false):
			# 部件表没画后翅（甲虫只画了鞘翅，蝉、蝗虫、蜂只画了前翅）：先借旧锹形虫那片后翅（暂定，以后补画），展翅、飞的时候才露出来振动
			var st: Dictionary = tpl.stag_beetle
			var u := _rel(_v(st.layout.parts.hindwing.at), _tpl_box(st, "thorax"))
			var hat := _unrel(u, nbox)
			var new_len: float = float(geo[w1].len) * float(pl.elytron.scale)
			var tpl_len: float = float(st.info.elytron.len) * float(st.layout.parts.elytron.get("scale", 1.0))
			pl["hindwing"] = {"pivot": st.layout.parts.hindwing.pivot, "scale": snappedf(new_len / maxf(1.0, tpl_len), 0.001),
				"at": [snappedf(hat.x, 0.1), snappedf(hat.y, 0.1)]}
			files["hindwing"] = "@" + SHARED_HINDWING
	# 按整只的样子校正比例（部件表里腿、翅膀常画得和身体不成比例）：整只的身长对上拼好的头到腹尾，换算出每像素几个骨架单位，
	# 展翅的按整只的翼展定翅膀大小，别的按身体中段的腿展定腿和触角大小（限制在身体比例的 0.6～1.6 倍）；甲虫鞘翅拉到盖住腹部。
	var chain_top := float(pl.head.at[1]) - float(pl.head.pivot[1]) * k
	var chain_bot := float(pl.abdomen.at[1]) + (float(geo.abdomen.size.y) - float(pl.abdomen.pivot[1])) * k
	var whole_q := 0.0
	if img.has("whole"):
		var wm := _whole_measure(img.whole)
		var q := (chain_bot - chain_top) / maxf(1.0, float(wm.len))
		whole_q = q
		var bases: Array = tl.get("leg_base", [-50.0, 5.0, 45.0])
		if tl.get("wings_spread", false):
			if pl.has("elytron"):
				var reach := _reach(pl.elytron, geo[files.elytron], 0.0)
				if reach > 1.0:
					var sw := clampf((q * float(wm.half) - float(pl.elytron.at[0])) / reach, 0.4 * k, 4.0 * k)
					pl.elytron.scale = snappedf(sw, 0.001)
					if pl.has("hindwing"):
						pl.hindwing.scale = pl.elytron.scale
			# 展翅的虫腿藏在翅膀下面，整只量不到：腿长和身长之比照模板（部件表里腿常画得太大，蜻蜓会像蜘蛛一样张开）
			var tchain := _tpl_chain(t)
			var want_len := 0.0
			var have_len := 0.0
			for i in leg_keys.size():
				var tk: String = leg_keys[i]
				if t.info.has(tk):
					want_len += float(t.info[tk].tip_len) * float(tl.parts[tk].get("scale", 1.0)) / tchain * (chain_bot - chain_top)
					have_len += float(geo[files[tk]].len)
			if have_len > 1.0:
				var sl := clampf(want_len / have_len, 0.3 * k, 1.6 * k)
				for key in leg_keys:
					pl[key].scale = snappedf(sl, 0.001)
		else:
			var best := -1e9
			var sl := k
			for i in leg_keys.size():
				var part: Dictionary = pl[leg_keys[i]]
				var reach := _reach(part, geo[files[leg_keys[i]]], float(bases[i]))
				if reach > 1.0 and float(part.at[0]) + k * reach > best:
					best = float(part.at[0]) + k * reach
					sl = (q * float(wm.mid) - float(part.at[0])) / reach
			sl = clampf(sl, 0.6 * k, 1.6 * k)
			for key in leg_keys:
				pl[key].scale = snappedf(sl, 0.001)
			if pl.has("antenna"):
				pl.antenna.scale = snappedf(sl, 0.001)
	if tname == "stag_beetle" and pl.has("elytron"):
		var below := float(geo[files.elytron].size.y) - float(pl.elytron.pivot[1])
		pl.elytron.scale = snappedf(clampf((chain_bot - float(pl.elytron.at[1])) / maxf(1.0, below), 0.7 * k, 1.5 * k), 0.001)
	# 在整只样子里逐件找位置（2026-11-09 用户：拼出来多一块、触角像长在脚上、比例不对）：上面估的拼法当起点，
	# match_parts.ps1 在整只背面那张里找每件的位置、大小、角度，找准的件照整只摆（头大半压在前胸下这种也就对了）
	var matched := false
	if img.has("whole"):
		var q2 := (chain_bot - chain_top) / 120.0  # 每个工作像素合几个骨架单位（整只缩成身长 120 像素来找）
		if jobs_mode:
			_add_job(no, tname, pl, files, img, by, es, q2, leg_keys)
		elif match_result.has(str(no)):
			matched = _apply_match(no, tname, tl, pl, files, geo, img, by, es, q2, leg_keys, match_result[str(no)])
	# 翻倒时腿根：找到的照腿根位置，没有就照模板相对躯干外框
	var joints := []
	var tj: Array = tl.get("belly_joints", [])
	for i in leg_keys.size():
		var j: Vector2 = _v(tj[i]) if i < tj.size() else _v(tl.parts[leg_keys[i]].at)
		var p := _unrel(_rel(j, tbox), nbox)
		if matched:
			p = Vector2(float(pl[leg_keys[i]].at[0]) * 0.85, float(pl[leg_keys[i]].at[1]))
		joints.append([snappedf(p.x, 0.1), snappedf(p.y, 0.1)])
	for key in pl:
		if files.has(key) and str(files[key]).begins_with("@"):
			pl[key]["file"] = str(files[key]).substr(1)
			continue
		pl[key]["file"] = str(by[files[key]].file).get_file() if files.has(key) else null
		if pl[key]["file"] == null:
			pl[key].erase("file")
	var rig := {"note": "%s 的斗虫骨架（2026-11-09 自动拼：模板 %s，tools/art/items_20261108/make_rigs.gd）" % [item, tname],
		"source": "insect_%03d_parts.png" % no, "template": tname, "fx_scale": float(tl.get("fx_scale", 8.0)),
		"legs": leg_keys, "leg_base": tl.get("leg_base", [-50.0, 5.0, 45.0]), "belly_joints": joints, "parts": pl}
	if whole_q > 0.0:
		rig["whole_q"] = snappedf(whole_q, 0.001)  # 整只背面那张每像素合几个骨架单位（验收图左右同比例用）
	if tl.has("horn"):
		rig["horn"] = tl.horn
	if tl.get("wings_spread", false):
		rig["wings_spread"] = true
	var finfo := {}
	for key in ["head", "mandible"]:
		if pl.has(key) and pl[key].has("file"):
			finfo[key] = geo[files[key]]
	# front 是手调的打斗手感（不完全是几何上的颚尖距离）：按新虫和模板几何长度之比换算模板的值
	rig["front"] = snappedf(float(tl.get("front", 190.0)) * _front(rig, finfo) / maxf(1.0, _front(tl, t.info)), 1.0)
	return rig


## 躯干、头、腹：接点按模板比例落在新图上。
func _body(pl: Dictionary, files: Dictionary, key: String, use: String, t: Dictionary, box: Rect2, size: Vector2, k: float, _nbox: Rect2) -> void:
	var tp := _tpl_pivot_frac(t, key)
	var pivot := tp * size
	pl[key] = {"pivot": [snappedf(pivot.x, 0.1), snappedf(pivot.y, 0.1)], "scale": snappedf(k, 0.001),
		"at": [snappedf(box.position.x + pivot.x * k, 0.1), snappedf(box.position.y + pivot.y * k, 0.1)]}
	files[key] = use


func _tpl_pivot_frac(t: Dictionary, key: String) -> Vector2:
	if t.info.has(key):
		return _v(t.layout.parts[key].pivot) / t.info[key].size
	return {"head": Vector2(0.5, 0.92), "abdomen": Vector2(0.5, 0.04), "thorax": Vector2(0.5, 0.5)}[key]


## 头、腹：模板里节点（接点）相对躯干外框的位置换到新躯干外框上；返回新外框。
func _place(pl: Dictionary, files: Dictionary, key: String, use: String, t: Dictionary, geo: Dictionary, k: float, nbox: Rect2, tbox: Rect2) -> Rect2:
	var at := _unrel(_rel(_v(t.layout.parts[key].at), tbox), nbox)
	var size: Vector2 = geo[use].size
	var pivot := _tpl_pivot_frac(t, key) * size
	pl[key] = {"pivot": [snappedf(pivot.x, 0.1), snappedf(pivot.y, 0.1)], "scale": snappedf(k, 0.001), "at": [snappedf(at.x, 0.1), snappedf(at.y, 0.1)]}
	files[key] = use
	return _box(at, pivot, k, size)


## 腹面图：接点比例照背面那件，缩到和背面同高，位置跟背面那件（躯干、腹的 at 一样）。
func _belly(pl: Dictionary, files: Dictionary, key: String, of: String, geo: Dictionary, k: float) -> void:
	var size: Vector2 = geo[key].size
	var back: Dictionary = pl[of]
	var osize: Vector2 = geo[of].size
	var frac: Vector2 = _v(back.pivot) / osize
	var kb: float = float(back.scale) * osize.y / maxf(1.0, size.y)
	var pivot: Vector2 = frac * size
	pl[key] = {"pivot": [snappedf(pivot.x, 0.1), snappedf(pivot.y, 0.1)], "scale": snappedf(kb, 0.001)}
	if of != "head":
		pl[key]["at"] = back.at
	files[key] = key


## 腿、触角、大颚、膜翅：接点是部件图里关节那端（thick：粗的一端；thin：窄的一端），挂的位置照模板相对父外框，
## 转到模板的朝向、弯法一样（镜像只用上下翻，左右靠转）；左右对称的一对（画在一件里）挂在中线、不转。
func _limb(pl: Dictionary, files: Dictionary, key: String, use: String, t: Dictionary, _tname: String, geo: Dictionary, img: Dictionary,
		k: float, nbox: Rect2, tbox: Rect2, end: String, on_head := false) -> void:
	var g: Dictionary = geo[use]
	var spec: Dictionary = t.layout.parts[key]
	var tat := _v(spec.at)
	if on_head:  # 触角、大颚的 at 相对头节点：先换成骨架坐标再算相对头外框的位置
		tat += _v(t.layout.parts.head.at)
	var u := _rel(tat, tbox)
	var base: Vector2 = g.e1
	var tip: Vector2 = g.e2
	if (end == "thick") == (g.n2 > g.n1):
		base = g.e2
		tip = g.e1
	var fy := 1.0
	var rot := 0.0
	if _sym(img[use]) > 0.8 and key in ["antenna", "mandible"]:
		base = Vector2(g.size.x * 0.5, g.size.y * 0.92)
		u.x = 0.0
	else:
		var d := tip - base
		var m: Vector2 = g.c - base
		var tg: Dictionary = t.info[key] if t.info.has(key) else {"angle": 0.0, "chir": 1.0}
		var c := d.cross(m)
		fy = float(tg.chir) * (signf(c) if absf(c) > 1.0 else 1.0)
		rot = rad_to_deg(float(tg.angle) - atan2(fy * d.y, d.x))
	var at := _unrel(u, nbox)
	if on_head:
		at -= _v(pl.head.at)
	var part := {"pivot": [snappedf(base.x, 0.1), snappedf(base.y, 0.1)], "scale": snappedf(k, 0.001),
		"at": [snappedf(at.x, 0.1), snappedf(at.y, 0.1)]}
	if absf(rot) > 0.05:
		part["rot"] = snappedf(wrapf(rot, -180.0, 180.0), 0.1)
	if fy < 0.0:
		part["flip_y"] = true
	pl[key] = part
	files[key] = use


## 甲虫鞘翅：接点在内侧上角（内侧边是直的：每行边缘位置变化小的那边）；画的是左片就照模板左右翻。
func _elytron(pl: Dictionary, files: Dictionary, use: String, t: Dictionary, geo: Dictionary, img: Dictionary, k: float, nbox: Rect2, tbox: Rect2, left_piece := 0) -> void:
	var im: Image = img[use]
	var size: Vector2 = geo[use].size
	var u := _rel(_v(t.layout.parts.elytron.at), tbox)
	var part := {"scale": snappedf(k, 0.001)}
	if left_piece == 0 and _sym(im) > 0.8:  # 一对鞘翅画在一件里：挂中线
		part["pivot"] = [snappedf(size.x * 0.5, 0.1), snappedf(size.y * 0.03, 0.1)]
		u.x = 0.0
	else:
		var w := im.get_width()
		var h := im.get_height()
		var lefts := []
		var rights := []
		for y in range(int(h * 0.15), int(h * 0.85)):
			var lo := -1
			var hi := -1
			for x in w:
				if im.get_pixel(x, y).a > 0.5:
					if lo < 0:
						lo = x
					hi = x
			if lo >= 0:
				lefts.append(lo)
				rights.append(hi)
		var inner_right := _spread(rights) < _spread(lefts) if left_piece == 0 else left_piece > 0
		var top := 0
		while top < h - 1 and im.get_pixel(int(w * (0.85 if inner_right else 0.15)), top).a < 0.5:
			top += 1
		part["pivot"] = [snappedf(float(rights.max() if inner_right else lefts.min()), 0.1), snappedf(float(top), 0.1)]
		if inner_right:
			part["flip"] = true
	var at := _unrel(u, nbox)
	part["at"] = [snappedf(at.x, 0.1), snappedf(at.y, 0.1)]
	pl["elytron"] = part
	files["elytron"] = use


## 模板头顶到腹尾的长度（骨架单位）。
func _tpl_chain(t: Dictionary) -> float:
	var top := _tpl_box(t, "head").position.y
	var ab := _tpl_box(t, "abdomen")
	return maxf(1.0, ab.end.y - top)


## 部件在静止时（腿转到 leg_base）往外伸出多远（骨架单位，缩放 1 时，从接点算）。
func _reach(part: Dictionary, g: Dictionary, base_deg: float) -> float:
	var pivot := _v(part.pivot)
	var fx := -1.0 if part.get("flip", false) else 1.0
	var fy := -1.0 if part.get("flip_y", false) else 1.0
	var rot := float(part.get("rot", 0.0))
	var best := 0.0
	var pts: PackedVector2Array = g.pts
	for i in range(0, pts.size(), 3):
		best = maxf(best, _xf(pts[i] - pivot, fx, fy, rot).rotated(deg_to_rad(base_deg)).x)
	return best


## 整只背面那张：中线上从头到尾的长度、最宽处离中线多远（翼展一半）、身体中段（身长 25%～95%）最宽处离中线多远（腿展一半，避开头上的触角）。
func _whole_measure(im: Image) -> Dictionary:
	var w := im.get_width()
	var h := im.get_height()
	var data := im.get_data()
	var cx := w / 2
	var band := maxi(2, int(w * 0.04))
	var top := -1
	var bot := -1
	for y in h:
		for x in range(maxi(0, cx - band), mini(w, cx + band + 1)):
			if data[(y * w + x) * 4 + 3] > 127:
				if top < 0:
					top = y
				bot = y
				break
	var length := float(maxi(1, bot - top + 1))
	var half := 0.0
	var mid := 0.0
	for y in h:
		var in_mid := y >= top + length * 0.25 and y <= top + length * 0.95
		for x in w:
			if data[(y * w + x) * 4 + 3] > 127:
				var d := absf(x - cx)
				half = maxf(half, d)
				if in_mid:
					mid = maxf(mid, d)
	return {"len": length, "half": half, "mid": mid, "top": float(top)}


## ---------- 在整只样子里找位置 ----------

func _use_path(by: Dictionary, use: String) -> String:
	return ProjectSettings.globalize_path(PARTS + str(by[use].file).get_file())


func _add_job(no: int, tname: String, pl: Dictionary, files: Dictionary, img: Dictionary, by: Dictionary, es: Dictionary, q2: float, leg_keys: Array) -> void:
	var wm := _whole_measure(img.whole)
	var parts := {}
	for key in ["head", "thorax", "abdomen"]:
		if pl.has(key) and files.has(key):
			parts[key] = _job_part(_use_path(by, files[key]), float(pl[key].scale) / q2, "body")
	if tname == "stag_beetle":
		if pl.has("elytron") and es.has("left"):
			var comp := _composite(img[es.left], img[es.right])
			var path := ProjectSettings.globalize_path(MATCH_DIR + "insect_%03d_elytra.png" % no)
			comp.save_png(path)
			parts["elytra"] = _job_part(path, float(pl.elytron.scale) / q2, "body")
		elif pl.has("elytron") and es.has("pair"):
			parts["elytra"] = _job_part(_use_path(by, es.pair), float(pl.elytron.scale) / q2, "body")
	elif pl.has("elytron") and not str(files.elytron).begins_with("@"):
		var spread := tname in ["swallowtail", "giant_dragonfly"]
		parts["fore"] = _job_part(_use_path(by, files.elytron), float(pl.elytron.scale) / q2, "wing" if spread else "limb")
		if pl.has("hindwing") and not str(files.hindwing).begins_with("@"):
			parts["hind"] = _job_part(_use_path(by, files.hindwing), float(pl.hindwing.scale) / q2, "wing" if spread else "limb")
	# 腿、触角、大颚太细、常被身体压住，在整只里找不准，不找（2026-11-09 试过：得分大多不合格）
	jobs.append({"no": no, "whole": _use_path(by, "whole"), "whole_scale": snappedf(120.0 / maxf(1.0, float(wm.len)), 0.0001), "parts": parts})


static func _job_part(path: String, s0: float, kind: String, y0f := 0.0, y1f := 1.0) -> Dictionary:
	return {"file": path, "s0": snappedf(s0, 0.0001), "kind": kind, "y0f": y0f, "y1f": y1f}


func _composite(a: Image, b: Image) -> Image:
	var out := Image.create(a.get_width() + 2 + b.get_width(), maxi(a.get_height(), b.get_height()), false, Image.FORMAT_RGBA8)
	out.blit_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i.ZERO)
	out.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(a.get_width() + 2, 0))
	return out


## 部件图里一点在工作尺寸里的位置（比对结果：缩放 s、左右翻 mirror、再顺时针转 rot、图中心在 x、y）。
static func _w_of(m: Dictionary, size: Vector2, p: Vector2) -> Vector2:
	var v := (p - size * 0.5) * float(m.s)
	if int(m.mirror) == 1:
		v.x = -v.x
	return Vector2(float(m.x), float(m.y)) + v.rotated(deg_to_rad(float(m.rot)))


static func _ok(m: Dictionary, key: String) -> bool:
	return m.has(key) and float(m[key].score) <= MATCH_OK


## 右鞘翅（内侧边在左）的内侧上角。
static func _inner_top(im: Image) -> Vector2:
	var w := im.get_width()
	var h := im.get_height()
	var lo := w
	for y in range(int(h * 0.15), int(h * 0.85)):
		for x in w:
			if im.get_pixel(x, y).a > 0.5:
				lo = mini(lo, x)
				break
	var top := 0
	while top < h - 1 and im.get_pixel(clampi(int(w * 0.15), 0, w - 1), top).a < 0.5:
		top += 1
	return Vector2(lo, top)


## 照比对结果摆一件（腿静止时会转 leg_base，图的角度要扣掉）；返回摆没摆。
func _put_match(pl: Dictionary, files: Dictionary, geo: Dictionary, m: Dictionary, key: String, mk: String, base_deg: float,
		oc: Vector2, ow: Vector2, q2: float, missed: Array) -> bool:
	if not pl.has(key) or not files.has(key) or str(files[key]).begins_with("@"):
		return false
	if not _ok(m, mk):
		missed.append(mk)
		return false
	var mm: Dictionary = m[mk]
	var r := oc + (_w_of(mm, geo[files[key]].size, _v(pl[key].pivot)) - ow) * q2
	pl[key].at = [snappedf(r.x, 0.1), snappedf(r.y, 0.1)]
	pl[key].scale = snappedf(float(mm.s) * q2, 0.001)
	pl[key].rot = snappedf(wrapf(float(mm.rot) - base_deg, -180.0, 180.0), 0.1)
	pl[key].erase("flip_y")
	if int(mm.mirror) == 1:
		pl[key].flip = true
	else:
		pl[key].erase("flip")
	return true


## 头那件自己画了触角：整张图比头壳（下半截最宽的那一行）宽出三成半以上，而且头顶两侧外缘都有东西（触角伸出去；
## 独角仙的角在正中、蜻蜓的大眼睛属于头壳，都不算）。
static func _head_has_antennae(im: Image) -> bool:
	var w := im.get_width()
	var h := im.get_height()
	var core := 0
	for y in range(int(h * 0.5), int(h * 0.9)):
		var lo := -1
		var hi := -1
		for x in w:
			if im.get_pixel(x, y).a > 0.5:
				if lo < 0:
					lo = x
				hi = x
		if lo >= 0:
			core = maxi(core, hi - lo + 1)
	if core <= 0 or float(w) < 1.35 * core:
		return false
	var sides := 0
	for side in [0, 1]:
		var x0 := 0 if side == 0 else int(w * 0.8)
		var x1 := int(w * 0.2) if side == 0 else w
		var n := 0
		for y in int(h * 0.6):
			for x in range(x0, x1):
				if im.get_pixel(x, y).a > 0.5:
					n += 1
		if n > 0:
			sides += 1
	return sides == 2


## 照比对结果重摆（2026-11-09）：前胸、腹、甲虫鞘翅、展开的翅膀找准了就照整只摆；头顶对齐整只最前端（大半压到前胸下）；
## 挂在前胸上的腿、收拢的翅、镰刀前足和翻倒时的腿根，按前胸外框的变化跟着挪（缩放不动，腿长已按整只的腿展定过）。
func _apply_match(no: int, tname: String, tl: Dictionary, pl: Dictionary, files: Dictionary, geo: Dictionary, img: Dictionary, _by: Dictionary,
		es: Dictionary, q2: float, leg_keys: Array, m: Dictionary) -> bool:
	if not _ok(m, "thorax"):
		notes.append("%03d 前胸在整只里没找准（%s），照估的拼" % [no, str(m.get("thorax", {}).get("score", "-"))])
		return false
	var tsize: Vector2 = geo[files.thorax].size
	var old_box := _part_box(pl.thorax, tsize)
	var old_top := old_box.position.y
	var old_bot := _part_box(pl.abdomen, geo[files.abdomen].size).end.y if pl.has("abdomen") else old_box.end.y
	if tname == "stag_beetle" and pl.has("elytron"):
		old_bot = maxf(old_bot, _part_box(pl.elytron, geo[files.elytron].size).end.y)
	var oc := old_box.get_center()  # 原来估的前胸中心（骨架坐标）
	var ow := Vector2(float(m.thorax.x), float(m.thorax.y))  # 找到的前胸中心（工作坐标）
	var missed := []
	# 前胸
	var r := oc + (_w_of(m.thorax, tsize, _v(pl.thorax.pivot)) - ow) * q2
	pl.thorax.at = [0.0, snappedf(r.y, 0.1)]
	pl.thorax.scale = snappedf(float(m.thorax.s) * q2, 0.001)
	var new_box := _part_box(pl.thorax, tsize)
	var follow := func(v: Vector2) -> Vector2: return _unrel(_rel(v, old_box), new_box)
	# 腹（甲虫的藏在鞘翅下，后面按鞘翅定）
	if tname != "stag_beetle" and pl.has("abdomen"):
		if _ok(m, "abdomen"):
			var ra := oc + (_w_of(m.abdomen, geo[files.abdomen].size, _v(pl.abdomen.pivot)) - ow) * q2
			pl.abdomen.at = [0.0, snappedf(ra.y, 0.1)]
			pl.abdomen.scale = snappedf(float(m.abdomen.s) * q2, 0.001)
		else:
			missed.append("abdomen")
			var va: Vector2 = follow.call(_v(pl.abdomen.at))
			pl.abdomen.at = [0.0, snappedf(va.y, 0.1)]
	# 甲虫鞘翅：一对的位置大小照整只；右半片当右鞘翅（内侧上角接中线），腹部缩到鞘翅宽的 0.84 藏在下面
	if tname == "stag_beetle" and not es.is_empty() and _ok(m, "elytra"):
		var e: Dictionary = m.elytra
		var pair_size: Vector2
		var r_off := 0.0
		if es.has("left"):
			pair_size = Vector2(img[es.left].get_width() + 2 + img[es.right].get_width(), maxi(img[es.left].get_height(), img[es.right].get_height()))
			r_off = float(img[es.left].get_width() + 2)
		else:
			pair_size = Vector2(img[es.pair].get_size())
			r_off = float(es.r_off)
		var rimg: Image = img[es.right]
		var piv := _inner_top(rimg)
		var re := oc + (_w_of(e, pair_size, Vector2(r_off, 0.0) + piv) - ow) * q2
		var ks := float(e.s) * q2
		# 鞘翅顶端接在前胸下缘（压进前胸 0～15%）：比对偏了、中间裂缝或盖过前胸时拉回来
		var tb := new_box.end.y
		re.y = clampf(re.y, tb - 0.15 * new_box.size.y, tb)
		pl.elytron = {"pivot": [snappedf(piv.x, 0.1), snappedf(piv.y, 0.1)], "scale": snappedf(ks, 0.001), "at": [snappedf(maxf(0.5, re.x - oc.x), 0.1), snappedf(re.y, 0.1)]}
		files.elytron = es.right
		if pl.has("abdomen"):
			var asize: Vector2 = geo[files.abdomen].size
			pl.abdomen.scale = snappedf(0.84 * pair_size.x * ks / maxf(1.0, asize.x), 0.001)
			pl.abdomen.at = [0.0, snappedf(re.y + 0.03 * pair_size.y * ks, 0.1)]
		if pl.has("hindwing") and str(files.get("hindwing", "")).begins_with("@"):
			var st: Dictionary = tpl.stag_beetle
			var tlen: float = float(st.info.elytron.len) * float(st.layout.parts.elytron.get("scale", 1.0))
			var elen: float = float(_info(rimg).len) * ks
			pl.hindwing.scale = snappedf(elen / maxf(1.0, tlen), 0.001)
			pl.hindwing.at = [snappedf(float(pl.elytron.at[0]) + 3.0, 0.1), snappedf(float(pl.elytron.at[1]) + 0.05 * elen, 0.1)]
	elif tname == "stag_beetle":
		missed.append("elytra")
		if pl.has("elytron"):
			var ve: Vector2 = follow.call(_v(pl.elytron.at))
			pl.elytron.at = [snappedf(ve.x, 0.1), snappedf(ve.y, 0.1)]
		if pl.has("abdomen"):
			var vb: Vector2 = follow.call(_v(pl.abdomen.at))
			pl.abdomen.at = [0.0, snappedf(vb.y, 0.1)]
	# 挂在前胸上、没比对的件（腿、收拢的翅、镰刀前足）：上下按“前胸顶到腹尾”的身长比例挪，左右按前胸宽的比例
	# （直接按前胸外框等比挪，锹形虫这种腿接在前胸外面很远的会被挪过头）
	var new_top := new_box.position.y
	var new_bot := _part_box(pl.abdomen, geo[files.abdomen].size).end.y if pl.has("abdomen") else new_box.end.y
	if tname == "stag_beetle" and pl.has("elytron"):
		new_bot = maxf(new_bot, _part_box(pl.elytron, geo[files.elytron].size).end.y)
	var sy := (new_bot - new_top) / maxf(1.0, old_bot - old_top)
	var sx := new_box.size.x / maxf(1.0, old_box.size.x)
	var on_thorax: Array = leg_keys.duplicate()
	if str(tl.get("horn", "mandible")) == "claw":
		on_thorax.append("mandible")
	if tname != "stag_beetle" and not tl.get("wings_spread", false):
		on_thorax.append_array(["elytron", "hindwing"])
	for key in on_thorax:
		if pl.has(key):
			var v := _v(pl[key].at)
			pl[key].at = [snappedf(v.x * sx, 0.1), snappedf(new_top + (v.y - old_top) * sy, 0.1)]
	# 展开的翅膀（蝶蛾、蜻蜓）：找准了照整只的位置、角度
	if tl.get("wings_spread", false):
		for pair in [["elytron", "fore"], ["hindwing", "hind"]]:
			if not pl.has(pair[0]) or str(files.get(pair[0], "@")).begins_with("@"):
				continue
			if _ok(m, pair[1]):
				var mm: Dictionary = m[pair[1]]
				var rw := oc + (_w_of(mm, geo[files[pair[0]]].size, _v(pl[pair[0]].pivot)) - ow) * q2
				pl[pair[0]].at = [snappedf(rw.x, 0.1), snappedf(rw.y, 0.1)]
				pl[pair[0]].scale = snappedf(float(mm.s) * q2, 0.001)
				pl[pair[0]].rot = snappedf(wrapf(float(mm.rot), -180.0, 180.0), 0.1)
				pl[pair[0]].erase("flip_y")
				if int(mm.mirror) == 1:
					pl[pair[0]].flip = true
				else:
					pl[pair[0]].erase("flip")
			else:
				missed.append(pair[1])
				var vw: Vector2 = follow.call(_v(pl[pair[0]].at))
				pl[pair[0]].at = [snappedf(vw.x, 0.1), snappedf(vw.y, 0.1)]
	# 头：大小照和前胸的比例（同一张部件表画的）；位置让头顶对齐整只最前端，其余压到前胸下面。
	# 大颚明显的虫（锹形虫这种头在前面、整只最前端是大颚尖）照前胸外框跟着挪
	var old_head := _v(pl.head.at)
	var old_hk := float(pl.head.scale)
	var hk := old_hk * float(pl.thorax.scale) / maxf(0.0001, float(old_box.size.x) / tsize.x)
	pl.head.scale = snappedf(hk, 0.001)
	var hsize: Vector2 = geo[files.head].size
	if tname != "stag_beetle" and _ok(m, "head"):  # 蚂蚁、蝗虫、蜂这类头在前面：找准了照整只放
		hk = float(m.head.s) * q2
		pl.head.scale = snappedf(hk, 0.001)
		var rh := oc + (_w_of(m.head, hsize, _v(pl.head.pivot)) - ow) * q2
		pl.head.at = [0.0, snappedf(rh.y, 0.1)]
	elif no in MANDIBLES or not img.has("whole") or tname != "stag_beetle":  # 头缩进前胸只有甲虫、蝽这类
		var vh: Vector2 = follow.call(old_head)
		pl.head.at = [0.0, snappedf(vh.y, 0.1)]
	else:
		var wm := _whole_measure(img.whole)
		var ws := 120.0 / maxf(1.0, float(wm.len))
		var top_w := float(wm.top) * ws + 1.0  # 整只最前端在工作坐标里（缩放时四周多 1 像素）
		var top_r := oc.y + (top_w - ow.y) * q2
		var head_top_local := 0.0  # 头中间那段不透明的最上一行
		var first := 0
		var himg: Image = img.head
		var hd: PackedByteArray = himg.get_data()
		var hw: int = himg.get_width()
		for y in himg.get_height():
			var found := false
			for x in range(int(hw * 0.3), int(hw * 0.7)):
				if hd[(y * hw + x) * 4 + 3] > 127:
					found = true
					break
			if found:
				first = y
				break
		head_top_local = float(first)
		var at_y := top_r + (float(pl.head.pivot[1]) - head_top_local) * hk
		# 头不能整个缩进前胸里：至少露出两成
		var thorax_top := float(new_box.position.y)
		at_y = minf(at_y, thorax_top + (float(pl.head.pivot[1]) - 0.2 * hsize.y) * hk)
		# 也不能和前胸分开（整只最前端量到触角、喙这种时）：头的下边至少压进前胸一成
		at_y = maxf(at_y, thorax_top + 0.1 * hsize.y * hk - (hsize.y - float(pl.head.pivot[1])) * hk)
		pl.head.at = [0.0, snappedf(at_y, 0.1)]
	# 头、胸、腹要连着（全黑、全棕的虫比对时前胸可能认到别处，头和身子中间会裂开）：
	# 非甲虫的头下缘压进前胸 5%～35%，腹的上缘接在前胸下缘（压进 0～35%），超出就拉回来
	if tname != "stag_beetle":
		var hb := _part_box(pl.head, hsize)
		var hh := hb.size.y
		var bottom := hb.end.y
		var lo_b := new_box.position.y + 0.05 * hh
		var hi_b := new_box.position.y + 0.35 * hh
		if bottom < lo_b or bottom > hi_b:
			var want := new_box.position.y + 0.15 * hh
			pl.head.at = [0.0, snappedf(float(pl.head.at[1]) + (want - bottom), 0.1)]
		if pl.has("abdomen"):
			var asz: Vector2 = geo[files.abdomen].size
			var ab := _part_box(pl.abdomen, asz)
			var ah := ab.size.y
			var lo_t := new_box.end.y - 0.35 * ah
			var hi_t := new_box.end.y
			if ab.position.y < lo_t or ab.position.y > hi_t:
				var want_t := new_box.end.y - 0.1 * ah
				pl.abdomen.at = [0.0, snappedf(float(pl.abdomen.at[1]) + (want_t - ab.position.y), 0.1)]
	# 触角、大颚挂在头节点上：头按接点缩放了，挂的位置跟着同比例（大颚的大小也跟着头）
	var ratio := hk / maxf(0.0001, old_hk)
	for key in ["antenna", "mandible"]:
		if pl.has(key) and not (key == "mandible" and str(tl.get("horn", "mandible")) == "claw"):
			var rel := _v(pl[key].at) * ratio
			pl[key].at = [snappedf(rel.x, 0.1), snappedf(rel.y, 0.1)]
			if key == "mandible":
				pl[key].scale = snappedf(float(pl[key].scale) * ratio, 0.001)
	for pair in [["head_belly", "head"], ["thorax_belly", "thorax"], ["abdomen_belly", "abdomen"]]:
		if pl.has(pair[0]):
			_belly(pl, files, pair[0], pair[1], geo, float(pl[pair[1]].scale))
	if not missed.is_empty():
		notes.append("%03d 没找准、照估的：%s" % [no, "、".join(missed)])
	return true


## 部件的显示外框（骨架坐标，不管旋转）。
static func _part_box(part: Dictionary, size: Vector2) -> Rect2:
	var k := float(part.scale)
	return Rect2(_v(part.at) - _v(part.pivot) * k, size * k)


## 一对大颚画在一件里：切出右半边存成 insect_NNN_jaw.png，登记成用途 jaw。
func _half_jaw(no: int, use: String, img: Dictionary, geo: Dictionary, by: Dictionary) -> String:
	return _half_piece(no, use, "jaw", img, geo, by)


## 左右对称画在一件里的一对（大颚、鞘翅）：切出右半边存成 insect_NNN_<名>.png，登记成用途 <名>。
func _half_piece(no: int, use: String, name: String, img: Dictionary, geo: Dictionary, by: Dictionary) -> String:
	var im: Image = img[use]
	var w := im.get_width()
	var half := im.get_region(Rect2i(w / 2, 0, w - w / 2, im.get_height()))
	var u := half.get_used_rect()
	if u.size.x > 0 and u.size.y > 0:
		half = half.get_region(u)
	var file := "insect_%03d_%s.png" % [no, name]
	half.save_png(ProjectSettings.globalize_path(PARTS + file))
	img[name] = half
	geo[name] = _info(half)
	by[name] = {"file": file}
	return name


## ---------- 几何 ----------

## 不透明像素（大图隔一个取一个）、重心、两头（离重心最远的点和离它最远的点）、两头附近的像素数、凸出的点。
func _info(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var step := 1 if w * h < 40000 else 2
	var pts := PackedVector2Array()
	var sum := Vector2.ZERO
	for y in range(0, h, step):
		for x in range(0, w, step):
			if data[(y * w + x) * 4 + 3] > 127:
				pts.append(Vector2(x, y))
				sum += Vector2(x, y)
	var c := sum / maxf(1.0, pts.size())
	var e1 := _farthest(pts, c)
	var e2 := _farthest(pts, e1)
	var length := e1.distance_to(e2)
	var r := maxf(4.0, length * 0.12)
	var n1 := 0
	var n2 := 0
	for p in pts:
		if p.distance_to(e1) < r:
			n1 += 1
		if p.distance_to(e2) < r:
			n2 += 1
	var hull := PackedVector2Array()  # 外框四边上的点，算 front 用
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	for p in pts:
		if p.x == lo.x or p.x == hi.x or p.y == lo.y or p.y == hi.y:
			hull.append(p)
	return {"size": Vector2(w, h), "area": float(pts.size() * step * step), "c": c, "e1": e1, "e2": e2, "n1": n1, "n2": n2,
		"len": length, "pts": pts, "hull": hull}


static func _farthest(pts: PackedVector2Array, from: Vector2) -> Vector2:
	var best := from
	var bd := -1.0
	for p in pts:
		var d := p.distance_squared_to(from)
		if d > bd:
			bd = d
			best = p
	return best


## 细长：面积比两头距离的平方小（触角）。
static func _thin(g: Dictionary) -> bool:
	return float(g.area) < 0.09 * float(g.len) * float(g.len)


## 左右对称程度：图和它左右翻过来的不透明部分重合比例。
static func _sym(img: Image) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var both := 0
	var either := 0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var a := img.get_pixel(x, y).a > 0.5
			var b := img.get_pixel(w - 1 - x, y).a > 0.5
			if a and b:
				both += 1
			if a or b:
				either += 1
	return float(both) / maxf(1.0, either)


static func _spread(xs: Array) -> float:
	if xs.size() < 2:
		return 0.0
	var mean := 0.0
	for x in xs:
		mean += x
	mean /= xs.size()
	var v := 0.0
	for x in xs:
		v += (x - mean) * (x - mean)
	return v / xs.size()


static func _xf(v: Vector2, fx: float, fy: float, rot_deg: float) -> Vector2:
	return Vector2(v.x * fx, v.y * fy).rotated(deg_to_rad(rot_deg))


static func _v(value) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))

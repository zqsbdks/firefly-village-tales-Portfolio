extends SceneTree
## 主角高清预览图（2026-11-22 用户：创建页、读档页、选人物页的小人用高清大图画）：
## ①男女主角各有 preview_hd.png：8 列 × 2 行，每格是游戏一格 96×128 的 3.75 倍，带多级缩小图（平滑缩小）；
##   第 1 行朝下走 8 帧、第 2 行前 4 格站姿（朝下、朝上、朝左、朝右），其余 4 格是空的。
## ②高清帧缩到游戏大小时和地图上的小人重合：朝下走每一帧的人物外框和走路图朝下那行差 ≤1.5 源像素。
## ③四张站姿一样高、脚底在同一条线上（差 ≤2 源像素；各方向画的大小不同，已经烤进图里）。
## ④屏幕上不会被放大：格子倍数 ≥ 界面里用到的最大倍数（选人物页 zoom 3.6、2560×1440 界面放大 4 倍，是游戏原图的 3.6 倍）。
## ⑤预览小人默认那身读到高清图。
const Prop = preload("res://ui/clear_farm/prop.gd")
const HeroFigure = preload("res://ui/clear_farm/hero_preview.gd")
const CELL := Vector2i(96, 128)
const MAX_SHOWN := 3.6
var checks := 0
var failures := 0


func _initialize() -> void:
	create_timer(120).timeout.connect(func(): quit(2))
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _img(path: String) -> Image:
	var im := Image.load_from_file(ProjectSettings.globalize_path(path))
	if im != null: im.convert(Image.FORMAT_RGBA8)
	return im


## r 范围里不透明（透明度超过 thr）像素的外框；没有返回空矩形
func _bbox(im: Image, r: Rect2i, thr: float) -> Rect2i:
	var x0 := r.end.x
	var y0 := r.end.y
	var x1 := -1
	var y1 := -1
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if im.get_pixel(x, y).a * 255.0 > thr:
				x0 = mini(x0, x); x1 = maxi(x1, x); y0 = mini(y0, y); y1 = maxi(y1, y)
	return Rect2i() if x1 < 0 else Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


func _run() -> void:
	for gender in ["male", "female"]:
		var dir: String = Prop.HERO_FEMALE_DIR if gender == "female" else Prop.HERO_DIR
		var path := dir + HeroFigure.HD_FILE
		check(ResourceLoader.exists(path), "%s 有高清预览图" % gender)
		if not ResourceLoader.exists(path): continue
		var tex: Texture2D = load(path)
		check(tex.get_image().has_mipmaps(), "%s 高清图导入时带多级缩小图（缩小才平滑）" % gender)
		var hd := _img(path)
		var k := float(hd.get_width()) / float(HeroFigure.HD_COLS) / float(CELL.x)
		var cell := Vector2i(hd.get_width() / HeroFigure.HD_COLS, hd.get_height() / 2)
		check(hd.get_width() % HeroFigure.HD_COLS == 0 and is_equal_approx(float(cell.y) / float(CELL.y), k), "%s 高清图 8 列 × 2 行、每格和游戏一格同比例（%d×%d）" % [gender, cell.x, cell.y])
		check(k >= MAX_SHOWN, "%s 高清图每格是游戏的 %.2f 倍，要 ≥%.1f（屏幕上最大的小人）才不会被放大" % [gender, k, MAX_SHOWN])
		# 走路图朝下那行的人物外框（各层叠起来）
		var layers: Array = []
		for l in Prop.HERO_LAYERS:
			if FileAccess.file_exists(dir + "walk_%s.png" % l): layers.append(_img(dir + "walk_%s.png" % l))
		for f in HeroFigure.HD_COLS:
			var hb := _bbox(hd, Rect2i(f * cell.x, 0, cell.x, cell.y), 100.0)
			check(hb.size != Vector2i.ZERO, "%s 朝下走第 %d 帧有图" % [gender, f])
			var game := Rect2i()
			for im in layers:
				var b := _bbox(im, Rect2i(f * CELL.x, 0, CELL.x, CELL.y), 100.0)
				if b.size != Vector2i.ZERO: game = b if game.size == Vector2i.ZERO else game.merge(b)
			# 高清外框换算到游戏一格里的坐标
			var top := float(hb.position.y) / k
			var bottom := float(hb.end.y) / k
			var cx := (float(hb.position.x + hb.end.x) * 0.5 - f * cell.x) / k
			var gcx := float(game.position.x + game.end.x) * 0.5 - f * CELL.x
			check(absf(top - game.position.y) <= 1.5 and absf(bottom - game.end.y) <= 1.5 and absf(cx - gcx) <= 1.5, "%s 朝下走第 %d 帧和地图上的小人重合（高清 顶 %.1f 底 %.1f 中 %.1f；游戏 顶 %d 底 %d 中 %.1f）" % [gender, f, top, bottom, cx, game.position.y, game.end.y, gcx])
		var stand_h := -1.0
		var stand_foot := -1.0
		for c in HeroFigure.HD_COLS:
			var sb := _bbox(hd, Rect2i(c * cell.x, cell.y, cell.x, cell.y), 100.0)
			if c >= 4:
				check(sb.size == Vector2i.ZERO, "%s 第 2 行第 %d 格是空的" % [gender, c])
				continue
			check(sb.size != Vector2i.ZERO, "%s 站姿第 %d 张（下上左右）有图" % [gender, c])
			var h := float(sb.size.y) / k
			var foot := float(cell.y * 2 - sb.end.y) / k
			if c == 0:
				stand_h = h
				stand_foot = foot
			check(absf(h - stand_h) <= 2.0 and absf(foot - stand_foot) <= 2.0, "%s 站姿第 %d 张身高 %.1f、脚底离格子底 %.1f，朝下那张 %.1f、%.1f，差要 ≤2" % [gender, c, h, foot, stand_h, stand_foot])
		# 预览小人读到高清图
		var fig = HeroFigure.new().setup(gender, 3.0, true, true)
		check(fig.hd != null and HeroFigure.use_hd, "%s 预览小人默认那身用高清图" % gender)
		fig.free()
	print("Clear farm hero preview hd: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

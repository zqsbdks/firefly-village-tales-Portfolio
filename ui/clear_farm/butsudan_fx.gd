extends Node2D
## 爷爷奶奶祭坛的动态分件控制器（2026-11-24）：挂在祭坛底座 Sprite2D 下，
## 按 config/home_layouts.json 的 altar_parts 对位点挂载：
## - 左右两瓶花（随游戏季节换图，右瓶水平镜像）
## - 左右两支烛火（4x3 共 12 帧循环动画，约 9 fps，两支错开 5 帧）
## - 香炉线香烟（4x3 共 12 帧循环动画，约 7 fps）
const HomeLayout = preload("res://runtime/home_layout.gd")

var _season := "spring"
var _time := 0.0
var _flame_fps := 9.0
var _smoke_fps := 7.0
var _right_offset := 5
var _vase_base := ""

var _vase_left: Sprite2D
var _vase_right: Sprite2D
var _flame_left: Sprite2D
var _flame_right: Sprite2D
var _smoke: Sprite2D


func _ready() -> void:
	ensure_built()
	set_season(_season)
	_apply_frames()


func ensure_built() -> void:
	if _flame_left != null:
		return
	var cfg := HomeLayout.altar_parts()
	if cfg.is_empty():
		return
	var base_offset := Vector2(-64.0, -115.0)
	if get_parent() is Sprite2D:
		base_offset = (get_parent() as Sprite2D).offset
	_flame_fps = float(cfg.get("flame_fps", 9.0))
	_smoke_fps = float(cfg.get("smoke_fps", 7.0))
	_right_offset = int(cfg.get("flame_right_offset_frames", 5))
	_vase_base = str(cfg.get("vase_art", "res://assets/map_interior/iv/spring/butsudan_vase.png"))

	var vase_tex: Texture2D = load(_vase_base) if ResourceLoader.exists(_vase_base) else null
	if vase_tex != null:
		var vl: Array = cfg.get("vase_left_px", [31.5, 60.5])
		var vr: Array = cfg.get("vase_right_px", [96.5, 60.5])
		_vase_left = _make_part("左花瓶", vase_tex, Vector2(float(vl[0]), float(vl[1])) + base_offset, false, 1, 1)
		_vase_right = _make_part("右花瓶", vase_tex, Vector2(float(vr[0]), float(vr[1])) + base_offset, bool(cfg.get("vase_right_flip_h", true)), 1, 1)
		_vase_left.set_meta("spring_texture", _vase_base)
		_vase_right.set_meta("spring_texture", _vase_base)

	var flame_path := str(cfg.get("flame_art", "res://assets/map_interior/iv/butsudan_flame_frames.png"))
	var flame_tex: Texture2D = load(flame_path) if ResourceLoader.exists(flame_path) else null
	if flame_tex != null:
		var fg: Array = cfg.get("flame_grid", [4, 3])
		var fl: Array = cfg.get("flame_left_px", [45.0, 60.5])
		var fr: Array = cfg.get("flame_right_px", [82.6, 60.5])
		_flame_left = _make_part("左烛火", flame_tex, Vector2(float(fl[0]), float(fl[1])) + base_offset, false, int(fg[0]), int(fg[1]))
		_flame_right = _make_part("右烛火", flame_tex, Vector2(float(fr[0]), float(fr[1])) + base_offset, false, int(fg[0]), int(fg[1]))

	var smoke_path := str(cfg.get("smoke_art", "res://assets/map_interior/iv/butsudan_smoke_frames.png"))
	var smoke_tex: Texture2D = load(smoke_path) if ResourceLoader.exists(smoke_path) else null
	if smoke_tex != null:
		var sg: Array = cfg.get("smoke_grid", [4, 3])
		var sp: Array = cfg.get("smoke_px", [64.0, 56.5])
		_smoke = _make_part("香烟", smoke_tex, Vector2(float(sp[0]), float(sp[1])) + base_offset, false, int(sg[0]), int(sg[1]))


func _make_part(part_name: String, tex: Texture2D, pos: Vector2, flip_h: bool, hframes: int, vframes: int) -> Sprite2D:
	var sp := get_node_or_null(part_name) as Sprite2D
	if sp == null:
		sp = Sprite2D.new()
		sp.name = part_name
		add_child(sp)
	sp.texture = tex
	sp.centered = false
	sp.flip_h = flip_h
	sp.hframes = hframes
	sp.vframes = vframes
	var fw := float(tex.get_width()) / float(maxi(1, hframes))
	var fh := float(tex.get_height()) / float(maxi(1, vframes))
	sp.offset = Vector2(-roundf(fw / 2.0), -fh)
	sp.position = pos
	return sp


func _process(delta: float) -> void:
	_time += delta
	_apply_frames()


func advance_to(t: float) -> void:
	ensure_built()
	_time = maxf(0.0, t)
	_apply_frames()


func _apply_frames() -> void:
	if _flame_left != null:
		var total := maxi(1, _flame_left.hframes * _flame_left.vframes)
		var f := int(floor(_time * _flame_fps)) % total
		_flame_left.frame = f
		if _flame_right != null:
			_flame_right.frame = (f + _right_offset) % total
	if _smoke != null:
		var stotal := maxi(1, _smoke.hframes * _smoke.vframes)
		_smoke.frame = int(floor(_time * _smoke_fps)) % stotal


func set_season(season: String) -> void:
	_season = season if season in ["spring", "summer", "autumn", "winter"] else "spring"
	ensure_built()
	if _vase_base == "":
		return
	var target := _vase_base if _season == "spring" else _vase_base.replace("/spring/", "/%s/" % _season)
	if not ResourceLoader.exists(target):
		target = _vase_base
	var tex: Texture2D = load(target) if ResourceLoader.exists(target) else null
	if tex == null:
		return
	if _vase_left != null:
		_vase_left.texture = tex
	if _vase_right != null:
		_vase_right.texture = tex


func current_season() -> String:
	return _season

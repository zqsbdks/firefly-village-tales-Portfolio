extends SceneTree
## 村民形象换图后的游戏内验收板（2026-11-11，美术会话）：用游戏自己的 NpcSprite（地图小人）和 CharacterArt.pick_portrait（对话头像）取图，
## 每个版本（春夏秋冬、浴衣、新年、百鬼夜行）一页 18 人，每人一格：普通表情头像 + 小人朝下、朝上、朝左、朝右四个方向（1080p 下和游戏里一样大）；
## 每格画一条脚底线（小人脚底应该都贴着它）。再按人拼表情页：每人 7 个版本 × 6 个表情。
## 用法：Godot_console --path . --position -6000,-6000 --script res://tools/art/characters/capture_npc_board.gd -- out=<目录> [faces] [props] [only_props]
## 输出 <目录>/board_<版本>_<页>.png；加 faces 再出 faces_<页>.png；加 props 再出 props.png（16 人的专属道具动作，游戏里的村民精灵摆 prop）；
## only_props 只出 props.png。原图放 .test_runs/，不进仓库。

const NpcSprite := preload("res://ui/clear_farm/npc_sprite.gd")
const CharacterArt := preload("res://ui/clear_farm/character_art.gd")
const Slicer := preload("res://tools/art/characters/slice_characters.gd")  ## 取 PROPS（谁有专属道具动作、几个）
const VERSIONS := ["spring", "summer", "autumn", "winter", "yukata", "newyear", "hyakki"]
const VER_CN := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬", "yukata": "浴衣", "newyear": "新年", "hyakki": "百鬼夜行"}
const FACES := ["normal", "smile", "happy", "angry", "shy", "surprised"]
const PER_PAGE := 18
const CELL := Vector2(640, 172)

var out_dir := "res://.test_runs/npc_board/"
var faces := false
var props := false
var only_props := false
var people: Array = []   # [编号, 名字]
var font: Font


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out_dir = a.substr(4)
		elif a == "faces": faces = true
		elif a == "props": props = true
		elif a == "only_props":
			props = true
			only_props = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var roster = JSON.parse_string(FileAccess.get_file_as_string("res://config/npc_roster.json"))
	for p in roster.people:
		people.append([str(p.id).trim_prefix("npc."), str(p.name)])
	font = load("res://assets/ChineseFont.ttc")
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	for i in 3: await process_frame
	for ver in ([] if only_props else VERSIONS):
		var season: String = ver if ver in CharacterArt.SEASONS else "autumn" if ver == "hyakki" else "winter" if ver == "newyear" else "summer"
		for page in ceili(people.size() / float(PER_PAGE)):
			var holder := _page(ver, season, page)
			root.add_child(holder)
			for i in 4: await process_frame
			_save("board_%s_%d" % [ver, page + 1])
			holder.free()
	if faces:
		for page in ceili(people.size() / 6.0):
			var holder := _faces_page(page)
			root.add_child(holder)
			for i in 4: await process_frame
			_save("faces_%d" % (page + 1))
			holder.free()
	if props:
		var holder := _props_page()
		root.add_child(holder)
		for i in 4: await process_frame
		_save("props")
		holder.free()
	print("NPCBOARD 完成")
	quit()


func _save(name: String) -> void:
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("NPCBOARD 截图 ", name)


func _bg() -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Color("6f9a52")  # 接近草地的颜色，看紫边、白边
	bg.size = Vector2(1920, 1080)
	return bg


func _label(text: String, at: Vector2, size: int = 18) -> Label:
	var l := Label.new()
	l.text = text
	l.position = at
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("fff6dc"))
	l.add_theme_color_override("font_outline_color", Color("20140a"))
	l.add_theme_constant_override("outline_size", 4)
	return l


func _page(ver: String, season: String, page: int) -> Node:
	var holder := Node2D.new()
	holder.add_child(_bg())
	holder.add_child(_label("%s版 第 %d 页（头像：普通表情；小人：朝下、朝上、朝左、朝右；红线是脚底线）" % [VER_CN[ver], page + 1], Vector2(12, 4), 20))
	var list := people.slice(page * PER_PAGE, (page + 1) * PER_PAGE)
	for i in list.size():
		var id: String = list[i][0]
		var at := Vector2((i % 3) * CELL.x, 36 + (i / 3) * CELL.y)
		var dir := "res://assets/characters/%s/" % id
		var path := CharacterArt.pick_portrait(dir, ver, season, "normal", ResourceLoader.exists)
		if path != "":
			var tr := TextureRect.new()
			tr.texture = load(path)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.position = at + Vector2(6, 4)
			tr.size = Vector2(142, 142)
			holder.add_child(tr)
		var used := path.get_file().replace(".png", "") if path != "" else "没有头像"
		holder.add_child(_label("%s  %s" % [list[i][1], used], at + Vector2(6, 146), 14))
		var world := Node2D.new()
		world.position = at + Vector2(200, 142)
		world.scale = Vector2(4, 4)  # 世界单位 → 1080p 屏幕像素（游戏里一格 64 像素）
		holder.add_child(world)
		var line := Line2D.new()
		line.points = PackedVector2Array([Vector2(-14, 0), Vector2(110, 0)])
		line.width = 0.25
		line.default_color = Color(1, 0.2, 0.2, 0.8)
		world.add_child(line)
		for d in 4:
			var s := NpcSprite.new()
			s.setup("npc." + id, Color.WHITE, list[i][1], font)
			s.season = season
			s.outfit = ver
			s.position = Vector2(d * 26, 0)  # 脚底在 position 上（格子底往上 2 源像素）
			s.set("_row", d)
			s.set_process(false)
			world.add_child(s)
	return holder


func _faces_page(page: int) -> Node:
	var holder := Node2D.new()
	holder.add_child(_bg())
	holder.add_child(_label("表情页 %d（每人一行 7 个版本：春夏秋冬、浴衣、新年、百鬼夜行；每版 6 个表情）" % (page + 1), Vector2(12, 4), 20))
	var list := people.slice(page * 6, (page + 1) * 6)
	var w := 1920.0 / (VERSIONS.size() * FACES.size())
	for i in list.size():
		var y := 36.0 + i * 172.0
		holder.add_child(_label(list[i][1], Vector2(4, y), 14))
		for v in VERSIONS.size():
			var ver: String = VERSIONS[v]
			var season: String = ver if ver in CharacterArt.SEASONS else "autumn" if ver == "hyakki" else "winter" if ver == "newyear" else "summer"
			for f in FACES.size():
				var path := CharacterArt.pick_portrait("res://assets/characters/%s/" % list[i][0], ver, season, FACES[f], ResourceLoader.exists)
				if path == "": continue
				var tr := TextureRect.new()
				tr.texture = load(path)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.position = Vector2((v * FACES.size() + f) * w, y + 20)
				tr.size = Vector2(w - 1, 148)
				# 退回别的版本、别的表情时标红边，一眼看出缺图
				if not path.ends_with(("portrait_%s.png" % FACES[f]) if ver == "spring" else ("portrait_%s_%s.png" % [ver, FACES[f]])):
					var mark := ColorRect.new()
					mark.color = Color(1, 0, 0, 0.35)
					mark.position = tr.position
					mark.size = Vector2(w - 1, 6)
					holder.add_child(mark)
				holder.add_child(tr)
	return holder


## 专属道具动作页：每人一格，左边春装小人（朝下），右边依次是 props.png 的每个动作；缩放 3（1080p 下游戏里是 4），红线是脚底线。
func _props_page() -> Node:
	var holder := Node2D.new()
	holder.add_child(_bg())
	holder.add_child(_label("专属道具动作（游戏里的村民精灵摆 prop；缩放 3 倍，游戏里 1080p 是 4 倍；最左是春装小人，红线是脚底线）", Vector2(12, 4), 20))
	var names := {}
	for p in people:
		names[p[0]] = p[1]
	var ids: Array = Slicer.PROPS.keys()
	for i in ids.size():
		var id: String = ids[i]
		var at := Vector2((i % 3) * 640, 36 + (i / 3) * 174)
		holder.add_child(_label("%s（%s）" % [names.get(id, id), "、".join(Slicer.PROPS[id])], at + Vector2(6, 0), 13))
		var world := Node2D.new()
		world.position = at + Vector2(46, 166)
		world.scale = Vector2(3, 3)
		holder.add_child(world)
		var line := Line2D.new()
		line.points = PackedVector2Array([Vector2(-14, 0), Vector2(190, 0)])
		line.width = 0.33
		line.default_color = Color(1, 0.2, 0.2, 0.8)
		world.add_child(line)
		var walker := NpcSprite.new()
		walker.setup("npc." + id, Color.WHITE, id, font)
		walker.set_process(false)
		world.add_child(walker)
		for k in Slicer.PROPS[id].size():
			var s := NpcSprite.new()
			s.setup("npc." + id, Color.WHITE, id, font)
			s.prop = k
			s.position = Vector2(46 + k * 50, 0)
			s.set_process(false)
			world.add_child(s)
	return holder

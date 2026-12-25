extends RefCounted
## 村民换装取图规则（2026-11-09）：按季节和节日换地图走路图、对话半身像；这一版的图还没有就自动退回现有的那张。
## 文件命名（assets/characters/<编号>/，和 art_work/npc_portraits_v6_20261109/slice_check.py 切出的文件一致）：
##   版本：spring、summer、autumn、winter（四季常服），yukata（夏日祭浴衣）、newyear（年末祈福）、hyakki（百鬼夜行）
##   地图：walk.png、run.png 是春装；walk_<版本>.png、run_<版本>.png；节日版只画走路（含站立帧），跑步也用 walk_<版本>.png
##   对话半身像：portrait_<表情>.png 是春装；portrait_<版本>_<表情>.png（表情 normal、smile、happy、angry、shy、surprised）
##   全身：outfit_<版本>.png

const SEASONS := ["spring", "summer", "autumn", "winter"]
const FESTIVAL_VERSIONS := ["yukata", "newyear", "hyakki"]
## 汤屋浴池一侧裹浴巾的走路图 walk_towel.png（2026-11-16，排法同 walk.png；只有走路一张，跑也用它）。图没到时退回季节版，
## 界面另有图到之前的办法（farm.gd：村民不显示穿着衣服走进池子，直接出现在池里）。
const BATH_VERSION := "towel"
## 节日当天穿哪套：花火祭、海上舟宴穿浴衣，岁末祈福穿新年装，整天都穿；百鬼夜行从开场（傍晚）起换，白天照常。
const FESTIVAL_OUTFITS := {
	"festival.spring_water_fireworks": "yukata", "festival.sea_boat_banquet": "yukata",
	"festival.year_end_prayer": "newyear", "festival.autumn_night_parade": "hyakki"}
const EVENING_ONLY := ["festival.autumn_night_parade"]


## 今天该穿的版本。festival 是 game_session.festival_status() 的结果（不过节为空字典），minute 是当天分钟数。
static func version(season: String, festival: Dictionary, minute: int) -> String:
	var id := str(festival.get("festival_id", ""))
	if FESTIVAL_OUTFITS.has(id) and (not id in EVENING_ONLY or minute >= int(festival.get("from", 0))):
		return FESTIVAL_OUTFITS[id]
	return season if season in SEASONS else "spring"


## 地图走路、跑步图路径 [走路, 跑步]：节日版有走路图就走路跑步都用它；没有就退回季节版（走路、跑步两张都有才用，
## 免得走路夏装、跑步春装）；再没有就是春装 walk.png、run.png（这两张存不存在由调用方判断）。exists 一般传 ResourceLoader.exists。
static func sprite_paths(dir: String, ver: String, season: String, exists: Callable) -> Array:
	if ver in FESTIVAL_VERSIONS or ver == BATH_VERSION:
		var fw := dir + "walk_%s.png" % ver
		if exists.call(fw):
			return [fw, fw]
		ver = season
	if ver in SEASONS and ver != "spring":
		var w := dir + "walk_%s.png" % ver
		var r := dir + "run_%s.png" % ver
		if exists.call(w) and exists.call(r):
			return [w, r]
	return [dir + "walk.png", dir + "run.png"]


## 对话半身像的候选路径，按顺序取第一张存在的：这一版的这个表情 → 这一版的普通表情 → 节日版退回季节版 → 春装（现有的 portrait_<表情>.png）。
static func portrait_paths(dir: String, ver: String, season: String, face: String) -> Array:
	var faces := [face] if face == "normal" else [face, "normal"]
	var out := []
	for v in [ver, season]:
		if v == "spring" or not (v in SEASONS or v in FESTIVAL_VERSIONS):
			continue
		for f in faces:
			var p := dir + "portrait_%s_%s.png" % [v, f]
			if not p in out:
				out.append(p)
	for f in faces:
		out.append(dir + "portrait_%s.png" % f)
	return out


## 取第一张存在的半身像路径，都没有返回空字符串。
static func pick_portrait(dir: String, ver: String, season: String, face: String, exists: Callable) -> String:
	for p in portrait_paths(dir, ver, season, face):
		if exists.call(p):
			return p
	return ""

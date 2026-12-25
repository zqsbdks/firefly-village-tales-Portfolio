extends RefCounted
const Loc = preload("res://runtime/localization.gd")
## Read-only formatting and world-only tint. Never calculates or rerolls weather.
const SEASON_NAMES = {"spring":"春", "summer":"夏", "autumn":"秋", "winter":"冬"}
const WEATHER_NAMES = {"sun":"晴", "rain":"雨", "storm":"雷雨", "snow":"雪", "hail":"冰雹", "wind":"大风", "fog":"雾"}
const WEEKDAY_NAMES = {"monday":"周一", "tuesday":"周二", "wednesday":"周三", "thursday":"周四", "friday":"周五", "saturday":"周六", "sunday":"周日"}

static func weather_name(id: String) -> String:
	return Loc.wrap("ui.weather." + id, WEATHER_NAMES[id]) if WEATHER_NAMES.has(id) else Loc.t("ui.weather.unknown")

static func calendar_label(view: Dictionary, weekday_ids: Array = []) -> String:
	var calendar: Dictionary = view.get("calendar",{})
	if calendar.is_empty(): return Loc.t("ui.weather.day_n", {"day": int(view.get("day",1))})
	var weekday = int(calendar.get("weekday",-1))
	var weekday_name = str(view.get("weekday_name",""))
	if weekday_name.is_empty() and weekday>=0 and weekday<weekday_ids.size():
		var wid := str(weekday_ids[weekday])
		weekday_name = Loc.wrap("ui.weekday." + wid, WEEKDAY_NAMES[wid]) if WEEKDAY_NAMES.has(wid) else ""
	var sid := str(calendar.get("season",""))
	var season_name := Loc.wrap("ui.season." + sid, SEASON_NAMES[sid]) if SEASON_NAMES.has(sid) else Loc.t("ui.season.unknown")
	return Loc.t("ui.weather.calendar_label", {"year": int(calendar.get("year",1)), "season": season_name, "day": int(calendar.get("day",1)), "weekday": " · "+weekday_name if not weekday_name.is_empty() else ""})

static func forecast_text(view: Dictionary, weekday_ids: Array = []) -> String:
	var forecast = str(view.get("forecast",""))
	return Loc.t("ui.weather.forecast_text", {"calendar": calendar_label(view,weekday_ids), "day": int(view.get("day",1)), "today": weather_name(str(view.get("weather",""))), "tomorrow": weather_name(forecast) if not forecast.is_empty() else Loc.t("ui.weather.forecast_na")})

static func tint(minute: float, weather: String) -> Color:
	# Cosmetic only. The clock still owns time, weather, damage and all farm effects.
	var time = clampf(minute,0,1560)
	var darkness = 0.0
	if time<480: darkness = lerpf(.18,0,clampf((time-360)/120.0,0,1))
	elif time>=1080: darkness = .24*clampf((time-1080)/240.0,0,1)
	var result = Color(.04,.10,.24,darkness)
	var weather_tint = Color(.35,.45,.55,0)
	match weather:
		"rain": weather_tint.a=.06
		"storm","hail": weather_tint=Color(.16,.22,.30,.09)
		"fog": weather_tint=Color(.70,.74,.72,.10)
		"snow": weather_tint=Color(.72,.83,.93,.05)
	return result.blend(weather_tint)

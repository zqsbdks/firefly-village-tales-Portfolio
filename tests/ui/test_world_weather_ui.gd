extends SceneTree
const Weather = preload("res://ui/components/world_weather.gd")
var checks := 0
var failures := 0
func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures += 1; printerr("FAIL: "+message)
func _initialize() -> void:
	var weekdays: Array = ["monday","tuesday","wednesday","thursday","friday","saturday","sunday"]
	var view = {"day":29,"calendar":{"year":1,"season":"summer","day":1,"weekday":0},"weather":"rain","forecast":"sun"}
	var before = view.duplicate(true)
	check(Weather.calendar_label(view,weekdays)=="第1年 · 夏1日 · 周一","calendar uses supplied real season/day/weekday, not cumulative-day text")
	check(Weather.forecast_text(view,weekdays).contains("今日：雨") and Weather.forecast_text(view,weekdays).contains("明日预报：晴"),"forecast reads supplied today/tomorrow without a random draw")
	check(Weather.forecast_text(view,weekdays).contains("累计第29天"),"forecast retains useful absolute day separately")
	for day in 7:
		view.calendar.weekday=day
		check(Weather.calendar_label(view,weekdays).ends_with(Weather.WEEKDAY_NAMES[weekdays[day]]),"weekday follows provided shared host mapping"+str(day))
	view.calendar.weekday=0
	check(view==before,"formatting never changes source snapshot")
	check(Weather.calendar_label(view,[])=="第1年 · 夏1日","missing weekday mapping is not guessed")
	var host_view=view.duplicate(true); host_view.weekday_name="周一"
	check(Weather.calendar_label(host_view)=="第1年 · 夏1日 · 周一","host-provided weekday label needs no duplicate mapping")
	check(Weather.forecast_text(host_view).contains("周一"),"forecast panel uses authoritative host weekday label")
	check(Weather.calendar_label(host_view,["sunday"])=="第1年 · 夏1日 · 周一","host weekday label takes precedence over fallback convention")
	check(Weather.calendar_label({"day":5},weekdays)=="第5天","missing calendar preserves honest fallback")
	check(Weather.forecast_text({"day":1,"weather":"sun"},weekdays).contains("明日预报：暂不可用"),"missing tomorrow forecast is not invented")
	for weather in Weather.WEATHER_NAMES:
		check(not Weather.weather_name(weather).is_empty(),"supported source weather has readable label "+weather)
		for minute in [360,480,720,1080,1200,1320,1440,1560]:
			var color = Weather.tint(minute,weather)
			check(color.a>=0 and color.a<=.32,"world tint stays readable across time/weather "+str(minute)+weather)
	check(is_zero_approx(Weather.tint(720,"sun").a),"clear noon does not dim the world")
	check(Weather.tint(1320,"sun").a>Weather.tint(1200,"sun").a and Weather.tint(1200,"sun").a>Weather.tint(1080,"sun").a,"night feedback grows gradually through evening")
	check(Weather.tint(360,"sun").a>Weather.tint(420,"sun").a and Weather.tint(420,"sun").a>Weather.tint(480,"sun").a,"dawn feedback fades gradually")
	check(Weather.weather_name("unconfigured")=="未知天气","unknown weather never pretends to be sunny")
	print("WORLD_WEATHER_UI ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

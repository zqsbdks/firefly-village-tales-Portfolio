extends SceneTree
const Watering = preload("res://ui/components/plot_watering.gd")
var checks := 0
var failures := 0
func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures += 1; printerr("FAIL: "+message)
func _initialize() -> void:
	var plot = {"id":"plot_02","tilled":true,"crop":"strawberry","stage":"seed","watered":false,"withered":false}
	check(Watering.presentation(plot).label == "缺水","legacy v8 projection keeps its existing unwatered fallback")
	check(not Watering.presentation(plot).marker_visible,"legacy unwatered plot has no claimed coverage")
	plot.weather="rain"
	check(Watering.presentation(plot).label == "缺水","weather string alone never invents authoritative coverage")
	plot.watered=true
	check(Watering.presentation(plot).label == "已浇水","legacy manual watering remains supported")
	check(Watering.presentation(plot).marker_visible,"legacy manual water retains visible marker")
	plot.watered=false
	for weather_id in ["rain","storm","snow","sun","fog","unconfigured"]:
		plot.weather=weather_id
		plot.watering_coverage={"manual":false,"weather":true,"covered_today":true,"source":"weather"}
		var before=plot.duplicate(true)
		var shown=Watering.presentation(plot)
		check(shown.label=="老天赏雨润地 · 今儿免劳浇水","uses host coverage, not independent weather rules "+weather_id)
		check(shown.marker_visible and shown.source=="weather","host weather coverage has a distinguishable marker "+weather_id)
		check(not shown.manual and not plot.watered,"weather is never presented or persisted as manual water "+weather_id)
		check(shown.asset_key=="world/plot/watering/weather","weather marker has independent replaceable asset key "+weather_id)
		check(not Watering.marker_blocks(plot).is_empty(),"weather coverage draws visible pixel geometry "+weather_id)
		check(plot==before,"presentation is read-only "+weather_id)
		plot.watering_coverage={"manual":false,"weather":false,"covered_today":false,"source":"none"}
		check(Watering.presentation(plot).label=="缺水" and Watering.marker_blocks(plot).is_empty(),"host says uncovered even if raw weather would suggest rain "+weather_id)
	plot.watering_coverage={"manual":false,"weather":true,"covered_today":true,"source":"weather"}
	var weather_blocks=Watering.marker_blocks(plot)
	plot.watered=true
	plot.watering_coverage={"manual":true,"weather":true,"covered_today":true,"source":"manual"}
	check(Watering.presentation(plot).label=="已浇水","manual action remains explicit when weather also covers plot")
	check(Watering.presentation(plot).asset_key=="world/plot/watering/manual","manual marker asset remains separate")
	check(Watering.marker_blocks(plot)!=weather_blocks,"manual and weather silhouettes are different without relying only on color")
	check(Watering.presentation(plot).weather,"manual label does not erase true weather coverage")
	for stage in ["seed","seedling","half_mature","harvest"]:
		plot.stage=stage
		check(Watering.presentation(plot).label=="已浇水" and Watering.presentation(plot).marker_visible,"all living crop stages have consistent manual indicator "+stage)
	plot.stage="withered"
	check(Watering.presentation(plot).label.is_empty() and not Watering.presentation(plot).marker_visible,"withered crop does not misleadingly request water")
	plot.stage="seed"; plot.withered=true
	check(Watering.presentation(plot).label.is_empty() and Watering.marker_blocks(plot).is_empty(),"authoritative withered flag also removes care suggestion")
	plot.withered=false; plot.crop=""; plot.stage="empty"
	check(Watering.presentation(plot).label.is_empty(),"empty plot does not ask player to water a nonexistent crop")
	check(Watering.presentation(plot).marker_visible,"tilled empty soil can still honestly show existing water")
	plot.tilled=false
	check(not Watering.presentation(plot).marker_visible,"untilled terrain never gains a soil-water icon")
	plot={"tilled":true,"crop":"turnip","stage":"seed","watered":true,"watering_coverage":{"manual":false,"weather":false,"covered_today":false,"source":"none"}}
	check(Watering.presentation(plot).label=="缺水","new host projection takes precedence over stale legacy boolean")
	print("PLOT_WATERING_UI ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

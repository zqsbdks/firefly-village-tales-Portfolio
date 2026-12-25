extends RefCounted
## Cosmetic projection only. The host decides weather coverage; never infer it
## from the HUD's weather name, mutate watered, or award crop growth here.
const MANUAL_COLOR = Color("83cee7")
const WEATHER_COLOR = Color("b4e8e4")

static func presentation(plot: Dictionary) -> Dictionary:
	var coverage: Variant = plot.get("watering_coverage",null)
	var manual: bool = plot.get("watered",false) == true
	var weather := false
	var covered := manual
	if coverage is Dictionary:
		manual = coverage.get("manual",false) == true
		weather = coverage.get("weather",false) == true
		covered = coverage.get("covered_today",false) == true
	var source = "manual" if manual and covered else ("weather" if weather and covered else "none")
	var growing = not str(plot.get("crop","")).is_empty() and str(plot.get("stage","")) != "withered" and not plot.get("withered",false)
	var label = ""
	const Loc = preload("res://runtime/localization.gd")
	if growing:
		if source == "manual": label = Loc.t("ui.plot.watered_manual")
		elif source == "weather": label = Loc.t("ui.plot.watered_weather")
		elif covered: label = Loc.t("ui.plot.watered_covered")
		else: label = Loc.t("ui.plot.dry")
	return {"manual":manual,"weather":weather,"covered_today":covered,"source":source,"label":label,
		"marker_visible":bool(plot.get("tilled",false)) and covered and not plot.get("withered",false) and str(plot.get("stage","")) != "withered",
		"marker_color":MANUAL_COLOR if source == "manual" else WEATHER_COLOR,
		"asset_key":"world/plot/watering/"+source}

static func marker_blocks(plot: Dictionary) -> Array:
	var shown = presentation(plot)
	if not shown.marker_visible: return []
	# Distinct pixel silhouettes: one manual droplet versus paired weather drops.
	if shown.source == "manual":
		return [Rect2(-1,-5,2,2),Rect2(-3,-3,6,6),Rect2(-1,3,2,2)]
	return [Rect2(-5,-5,2,2),Rect2(-7,-3,6,4),Rect2(3,-1,2,2),Rect2(1,1,6,4)]

static func draw_marker(canvas: CanvasItem, position: Vector2, plot: Dictionary) -> void:
	var shown = presentation(plot)
	for block in marker_blocks(plot):
		canvas.draw_rect(Rect2(position+block.position,block.size),shown.marker_color)

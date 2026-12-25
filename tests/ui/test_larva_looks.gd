extends SceneTree
## 幼虫外观接口（用户 2026-11-01）：固定几种体型模板，虫种按体型套用，专属素材优先；引用的素材都要在。
const Looks = preload("res://ui/components/larva_looks.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func _initialize() -> void:
	check(Looks.look("毛毛虫").type == "caterpillar" and Looks.look("毛毛虫").frames.size() == 4, "the caterpillar uses the four-frame caterpillar template")
	check(Looks.look("蝉若虫").type == "nymph" and Looks.look("蝉若虫").has("rig"), "the cicada nymph uses the nymph skeleton")
	check(Looks.type_of("某种若虫") == "nymph" and Looks.type_of("未知幼虫") == "caterpillar", "unlisted larvae fall back by name")
	for kind in Looks.TYPES:
		var spec: Dictionary = Looks.TYPES[kind]
		for f in spec.get("frames", []): check(FileAccess.file_exists(Looks.ROOT + f), "frame exists " + f)
		if spec.has("rig"): check(FileAccess.file_exists(Looks.ROOT + spec.rig), "rig exists " + spec.rig)
		if spec.has("segments"):
			var layout = JSON.parse_string(FileAccess.get_file_as_string(Looks.ROOT + spec.segments))
			for seg in layout.segments: check(FileAccess.file_exists(Looks.ROOT + seg.file), "segment exists " + seg.file)
	print("LARVA_LOOKS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

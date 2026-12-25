extends RefCounted
## 幼虫外观（用户 2026-11-01）：先只做几种固定体型的幼虫，各虫种按体型套用；以后要给某种虫画专属幼虫，
## 在 SPECIES_ART 里加一行指向它自己的素材即可，没加的继续用体型模板。只管画面，不影响规则和存档。
## 素材目前是测试稿（art_work/larva_20261101/，待用户验收），动画做法见 tools/art/capture_larva.gd。
const ROOT = "res://art_work/larva_20261101/"
## 体型模板：caterpillar 毛虫型（蝶、蛾，用四帧整只动画，用户 2026-11-01 选定）、grub 蛴螬型（甲虫，四帧蜷动往返）、
## nymph 若虫型（不完全变态，像没翅的小成虫，用成虫同一套骨架）。
const TYPES := {
	"caterpillar": {"name": "毛虫型", "frames": ["caterpillar/frame_1.png", "caterpillar/frame_2.png", "caterpillar/frame_3.png", "caterpillar/frame_4.png"], "frame_time": 0.15},
	"grub": {"name": "蛴螬型", "frames": ["grub/frame_1.png", "grub/frame_2.png", "grub/frame_3.png", "grub/frame_4.png", "grub/frame_3.png", "grub/frame_2.png"], "frame_time": 0.3},
	"nymph": {"name": "若虫型", "rig": "nymph_rig.json"},
}
## 虫种 → 体型（暂定）。没列的幼虫按名字里的“若虫”判断，其余当毛虫型。
const SPECIES_TYPE := {"毛毛虫": "caterpillar", "蝉若虫": "nymph", "独角仙幼虫": "grub"}
## 专属幼虫素材：{虫种名: {"frames": [...]} 或 {"rig": "..."}}，路径相对 ROOT。现在没有，留作以后加。
const SPECIES_ART := {}

static func type_of(species_name: String) -> String:
	if SPECIES_TYPE.has(species_name): return SPECIES_TYPE[species_name]
	return "nymph" if "若虫" in species_name else "caterpillar"

## 这只幼虫用什么画：专属素材优先，没有就用体型模板。返回 {type, frames?, frame_time?, rig?}，路径已补全。
static func look(species_name: String) -> Dictionary:
	var kind := type_of(species_name)
	var spec: Dictionary = TYPES[kind].duplicate(true)
	spec.merge(SPECIES_ART.get(species_name, {}), true)
	spec["type"] = kind
	if spec.has("frames"): spec.frames = spec.frames.map(func(f): return ROOT + f)
	if spec.has("rig"): spec.rig = ROOT + str(spec.rig)
	if spec.has("segments"): spec.segments = ROOT + str(spec.segments)
	return spec

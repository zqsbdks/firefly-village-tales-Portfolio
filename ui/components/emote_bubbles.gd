extends RefCounted
## Cosmetic-only overhead emotes. No session/domain references and no save data.
## The world owns actor existence, head positions and the simulation/pause clock.

const Loc = preload("res://runtime/localization.gd")
const DURATION := 3.0
const MAX_ACTORS := 32
const MAX_QUEUED := 2
const MAX_PRIORITY := 3
const MAX_ID_LENGTH := 64
## 2026-11-16（用户：村民头上的气泡没看到）：样稿的 16 个泡泡全部登记。前 6 个原有像素占位（没图时画）；后 10 个只用图，不做像素占位。
const EMOTE_ORDER := ["happy", "sad", "surprise", "question", "heart", "angry",
	"silence", "sweat", "idea", "sleep", "gloomy", "sparkle", "heartbreak", "shy", "dizzy", "gift",
	# 2026-11-16 第二批“在做什么”的气泡（用户：“吃饭的时候也可以单独来个吃饭的气泡”；图单见 assets/ui/emotes_new.json）
	"eat", "tea", "drink", "cook", "music", "read", "study", "paint", "work", "clean", "shop", "fish", "bug", "flower", "onsen", "pray", "rain", "cold", "hot", "chat", "hungry",
	# 2026-11-19 借过（缺图总表 T06）：走路被挡住、等人让开时冒
	"excuse",
	# 2026-11-21 爱好气泡（用户：“如果不够的话再生成”；村民做爱好时冒，规则在 config/villager_emotes.json）
	"game", "sport", "perform", "photo", "craft", "radio", "scenery", "walk"]
## 弹出、淡出各用多久（秒）；日常活动冒的气泡比对话、送礼的短一点（trigger 的 seconds）。
const POP_IN := 0.22
const FADE_OUT := 0.35
const EMOTES := {
	"happy": {"asset_key":"emotes/happy", "color":"f6c95c", "pixel_rows":["000000000","001000100","001000100","000000000","010000010","001000100","000111000","000000000","000000000"]},
	"sad": {"asset_key":"emotes/sad", "color":"82b9e5", "pixel_rows":["000000000","001000100","001000100","000000010","000111010","001000100","010000010","000000000","000000000"]},
	"surprise": {"asset_key":"emotes/surprise", "color":"f2b178", "pixel_rows":["000010000","000010000","000010000","000010000","000010000","000000000","000010000","000000000","000000000"]},
	"question": {"asset_key":"emotes/question", "color":"bfafe7", "pixel_rows":["000111000","001000100","000000100","000001000","000010000","000000000","000010000","000000000","000000000"]},
	"heart": {"asset_key":"emotes/heart", "color":"f084a3", "pixel_rows":["000000000","011000110","111101111","111111111","011111110","001111100","000111000","000010000","000000000"]},
	"angry": {"asset_key":"emotes/angry", "color":"ef8869", "pixel_rows":["010000010","001000100","000101000","000000000","000111000","001000100","010000010","000000000","000000000"]},
	"silence": {"asset_key":"emotes/silence", "color":"b9b4a8"},
	"sweat": {"asset_key":"emotes/sweat", "color":"7fc4e8"},
	"idea": {"asset_key":"emotes/idea", "color":"f6d75c"},
	"sleep": {"asset_key":"emotes/sleep", "color":"9fb2e0"},
	"gloomy": {"asset_key":"emotes/gloomy", "color":"8f93b8"},
	"sparkle": {"asset_key":"emotes/sparkle", "color":"f8e08a"},
	"heartbreak": {"asset_key":"emotes/heartbreak", "color":"c98aa0"},
	"shy": {"asset_key":"emotes/shy", "color":"f4a6a6"},
	"dizzy": {"asset_key":"emotes/dizzy", "color":"c9b46a"},
	"gift": {"asset_key":"emotes/gift", "color":"e88a8a"},
	"eat": {"asset_key":"emotes/eat", "color":"f0b46a"},
	"tea": {"asset_key":"emotes/tea", "color":"9fc98a"},
	"drink": {"asset_key":"emotes/drink", "color":"c9a06a"},
	"cook": {"asset_key":"emotes/cook", "color":"e8a25c"},
	"music": {"asset_key":"emotes/music", "color":"f2c14e"},
	"read": {"asset_key":"emotes/read", "color":"7fb0e0"},
	"study": {"asset_key":"emotes/study", "color":"e0b25c"},
	"paint": {"asset_key":"emotes/paint", "color":"d98ab0"},
	"work": {"asset_key":"emotes/work", "color":"c08a5c"},
	"clean": {"asset_key":"emotes/clean", "color":"c9b28a"},
	"shop": {"asset_key":"emotes/shop", "color":"e0b040"},
	"fish": {"asset_key":"emotes/fish", "color":"6fb0e0"},
	"bug": {"asset_key":"emotes/bug", "color":"e06a5c"},
	"flower": {"asset_key":"emotes/flower", "color":"e08aa8"},
	"onsen": {"asset_key":"emotes/onsen", "color":"8fc9d9"},
	"pray": {"asset_key":"emotes/pray", "color":"e0b84e"},
	"rain": {"asset_key":"emotes/rain", "color":"7fa8d9"},
	"cold": {"asset_key":"emotes/cold", "color":"9fc9e8"},
	"hot": {"asset_key":"emotes/hot", "color":"f0a040"},
	"chat": {"asset_key":"emotes/chat", "color":"8ab8e0"},
	"hungry": {"asset_key":"emotes/hungry", "color":"b0a890"},
	"excuse": {"asset_key":"emotes/excuse", "color":"f0c890"},
	"game": {"asset_key":"emotes/game", "color":"d9a066"},
	"sport": {"asset_key":"emotes/sport", "color":"7fc98a"},
	"perform": {"asset_key":"emotes/perform", "color":"e08a8a"},
	"photo": {"asset_key":"emotes/photo", "color":"9fa8b8"},
	"craft": {"asset_key":"emotes/craft", "color":"e0a8c0"},
	"radio": {"asset_key":"emotes/radio", "color":"c0905c"},
	"scenery": {"asset_key":"emotes/scenery", "color":"8fc0e8"},
	"walk": {"asset_key":"emotes/walk", "color":"b8c98a"}
}

var _actors: Dictionary = {}
var _states: Dictionary = {}
var _paused := false
var _textures: Dictionary = {}

## 正式泡泡图（2026-11-08 人物样稿画的一套，assets/ui/<asset_key 的 / 换成 _>.png，如 emotes_happy.png）；没有就画像素占位。
## 样稿一共 16 个泡泡，2026-11-16 起全部登记（EMOTE_ORDER）。
func texture_for(emote_id: Variant) -> Texture2D:
	var id := _emote_id(emote_id)
	if id.is_empty(): return null
	if not _textures.has(id):
		var path := "res://assets/ui/%s.png" % str(EMOTES[id].asset_key).replace("/", "_")
		_textures[id] = load(path) if ResourceLoader.exists(path) else null
	return _textures[id]

## 这种气泡的图在不在（“在做什么”那批图没到时，规则表里写的后备气泡顶上，见 ui/clear_farm/npc_emotes.gd）。
func has_art(emote_id: Variant) -> bool:
	return texture_for(emote_id) != null

## Public entry points accept Variants deliberately: malformed event data is a
## rejected cosmetic request, not a runtime type error or gameplay interruption.
func register_actor(actor_id: Variant) -> bool:
	var id := _valid_id(actor_id)
	if id.is_empty(): return false
	if _actors.has(id): return true
	if _actors.size() >= MAX_ACTORS: return false
	_actors[id] = true
	return true

## Atomically replace the known-actor set, pruning removed NPCs and their queues.
## Invalid entries are ignored. An invalid container is rejected without changes.
func sync_actors(actor_ids: Variant) -> bool:
	if not actor_ids is Array: return false
	var next: Dictionary = {}
	for actor in actor_ids:
		var id := _valid_id(actor)
		if id.is_empty() or next.has(id): continue
		if next.size() >= MAX_ACTORS: break
		next[id] = true
	_actors = next
	for id in _states.keys():
		if not _actors.has(id): _states.erase(id)
	return true

## Higher priority replaces the visible emote; interrupted bubbles are discarded.
## Equal/lower priorities queue. Duplicate requests never extend display lifetime.
## seconds：这个泡泡显示多久（默认 DURATION；日常活动冒的短一点），夹在 0.8～DURATION 之间。
func trigger(actor_id: Variant, emote_id: Variant, priority: Variant = 0, seconds: Variant = DURATION) -> bool:
	var id := _valid_id(actor_id)
	var emote := _emote_id(emote_id)
	if id.is_empty() or not _actors.has(id) or emote.is_empty(): return false
	if not priority is int: return false
	if not seconds is int and not seconds is float: return false
	var life := clampf(float(seconds), 0.8, DURATION) if is_finite(float(seconds)) else DURATION
	var rank := clampi(priority, 0, MAX_PRIORITY)
	if not _states.has(id):
		_states[id] = {"active":_request(emote, rank, life), "queue":[]}
		return true
	var state: Dictionary = _states[id]
	var active: Dictionary = state.active
	var queue: Array = state.queue
	if active.emote_id == emote:
		active.priority = maxi(active.priority, rank)
		return true
	# A queued duplicate can be promoted, but never becomes a second copy.
	var duplicate_index := -1
	for i in queue.size():
		if queue[i].emote_id == emote:
			duplicate_index = i
			rank = maxi(rank, queue[i].priority)
			break
	if rank > active.priority:
		if duplicate_index >= 0: queue.remove_at(duplicate_index)
		state.active = _request(emote, rank, life)
		return true
	if duplicate_index >= 0:
		queue[duplicate_index].priority = rank
		return true
	if queue.size() < MAX_QUEUED:
		queue.append(_request(emote, rank, life))
		return true
	# Prefer higher-priority requests; preserve older arrivals on equal priority.
	var lowest := 0
	for i in range(1, queue.size()):
		if queue[i].priority <= queue[lowest].priority: lowest = i
	if rank <= queue[lowest].priority: return false
	queue.remove_at(lowest)
	queue.append(_request(emote, rank, life))
	return true

func set_paused(value: Variant) -> bool:
	if not value is bool: return false
	_paused = value
	return true

## Use only world-active elapsed seconds. Paused clocks do not accumulate debt.
## Every call consumes at most the entire bounded queue lifetime (9 seconds).
func advance(delta: Variant) -> void:
	if _paused or (not delta is int and not delta is float): return
	var seconds := float(delta)
	if not is_finite(seconds) or seconds <= 0.0: return
	seconds = minf(seconds, DURATION * (MAX_QUEUED + 1))
	for id in _states.keys():
		var state: Dictionary = _states[id]
		var left := seconds
		while left > 0.0:
			var active: Dictionary = state.active
			var remaining: float = active.remaining
			if left < remaining:
				active.remaining = remaining - left
				break
			left -= remaining
			var queue: Array = state.queue
			if queue.is_empty():
				_states.erase(id)
				break
			# Highest priority first, stable FIFO for ties.
			var first := 0
			for i in range(1, queue.size()):
				if queue[i].priority > queue[first].priority: first = i
			state.active = queue[first]
			queue.remove_at(first)

## Visible rows only, actor-sorted and deep copied so renderers cannot mutate us.
func snapshot() -> Array:
	var result: Array = []
	var ids := _states.keys()
	ids.sort()
	for id in ids:
		var state: Dictionary = _states[id]
		var row: Dictionary = state.active.duplicate(true)
		row.actor_id = id
		row.duration = float(state.active.get("duration", DURATION))
		row.queued_count = state.queue.size()
		var metadata: Dictionary = EMOTES[row.emote_id]
		row.name_zh = Loc.t("ui.emote." + row.emote_id)
		row.asset_key = metadata.asset_key
		row.color = metadata.color
		row.pixel_rows = metadata.get("pixel_rows", []).duplicate()
		result.append(row)
	return result

func catalog() -> Array:
	var result: Array = []
	for id in EMOTE_ORDER:
		var row: Dictionary = EMOTES[id].duplicate(true)
		row.emote_id = id
		row.name_zh = Loc.t("ui.emote." + id)
		result.append(row)
	return result

## Remove the bubble AND actor registration, for despawn/map departure.
func clear_actor(actor_id: Variant) -> void:
	var id := _valid_id(actor_id)
	if id.is_empty(): return
	_states.erase(id)
	_actors.erase(id)

## Always call on new game/load/map replacement. Re-sync the current actor set.
func clear_all() -> void:
	_states.clear()
	_actors.clear()
	_paused = false

func actor_count() -> int: return _actors.size()

func _request(emote: String, priority: int, seconds: float = DURATION) -> Dictionary:
	return {"emote_id":emote, "priority":priority, "remaining":seconds, "duration":seconds}

## 这个人头上现在有没有泡泡（含排队的）。
func busy(actor_id: Variant) -> bool:
	return _states.has(_valid_id(actor_id))

## 现在一共几个人头上有泡泡。
func visible_count() -> int:
	return _states.size()

## 弹出、淡出的小动画（2026-11-16）：给一行 snapshot，返回 {scale, alpha}。弹出先放大过头一点再落回，最后淡出；
## reduced（设置“减少动态效果”）时不放大，只淡入淡出。
static func motion(row: Dictionary, reduced: bool = false) -> Dictionary:
	var life := float(row.get("duration", DURATION))
	var left := clampf(float(row.get("remaining", life)), 0.0, life)
	var age := life - left
	var alpha := minf(1.0, age / (POP_IN * 0.6)) * minf(1.0, left / FADE_OUT)
	var scale := 1.0
	if not reduced and age < POP_IN:
		var t := age / POP_IN
		scale = lerpf(0.45, 1.12, t / 0.7) if t < 0.7 else lerpf(1.12, 1.0, (t - 0.7) / 0.3)
	return {"scale": scale, "alpha": clampf(alpha, 0.0, 1.0)}

func _valid_id(value: Variant) -> String:
	if not value is String and not value is StringName: return ""
	var id := str(value)
	if id.is_empty() or id.length() > MAX_ID_LENGTH or id != id.strip_edges(): return ""
	for code in id.length():
		var point := id.unicode_at(code)
		if point < 32 or point == 127: return ""
	return id

func _emote_id(value: Variant) -> String:
	var id := _valid_id(value)
	return id if EMOTES.has(id) else ""

## Rects are in the caller's WORLD coordinates. Supply the current top of the
## actor's head each draw, not a cached screen-space position. Scalar size keeps
## the icon's 9x9 aspect ratio; never independently stretch width and height.
func bubble_geometry(world_head: Variant, pixel_scale: Variant = 2.0) -> Dictionary:
	if not world_head is Vector2: return {}
	if not is_finite(world_head.x) or not is_finite(world_head.y): return {}
	if not pixel_scale is int and not pixel_scale is float: return {}
	var scale := float(pixel_scale)
	if not is_finite(scale) or scale <= 0.0: return {}
	scale = clampf(scale, 0.5, 4.0)
	var frame := Rect2(world_head + Vector2(-6.5, -17.0) * scale, Vector2(13, 13) * scale)
	return {"frame":frame, "icon":Rect2(frame.position + Vector2(2, 2) * scale, Vector2(9, 9) * scale), "tail":Rect2(world_head + Vector2(-1.5, -4) * scale, Vector2(3, 2) * scale), "pixel_scale":scale}

## Call from CanvasItem._draw(). Geometry only; does not alter the draw transform.
func draw_bubble(canvas: CanvasItem, world_head: Vector2, emote_id: Variant, pixel_scale: Variant = 2.0, alpha: float = 1.0) -> void:
	var id := _emote_id(emote_id)
	if not is_instance_valid(canvas) or id.is_empty() or not is_finite(alpha): return
	var shape := bubble_geometry(world_head, pixel_scale)
	if shape.is_empty(): return
	var scale: float = shape.pixel_scale
	var frame: Rect2 = shape.frame
	var opacity := clampf(alpha, 0.0, 1.0)
	var tex := texture_for(id)
	if tex != null:  # 正式图：和占位泡泡一样宽，尖角落在头顶上方一点
		var w := frame.size.x
		var h := w * tex.get_height() / tex.get_width()
		canvas.draw_texture_rect(tex, Rect2(world_head + Vector2(-w * 0.5, -h - scale), Vector2(w, h)), false, Color(1, 1, 1, opacity))
		return
	var border := Color("3c4449"); border.a = opacity
	var paper := Color("fff5d8"); paper.a = opacity
	var ink := Color("3c3340"); ink.a = opacity
	var accent := Color(EMOTES[id].color); accent.a = opacity
	var shadow := Color(0.09, 0.13, 0.15, 0.25 * opacity)
	canvas.draw_rect(Rect2(frame.position + Vector2.ONE * scale, frame.size), shadow)
	canvas.draw_rect(shape.tail, border)
	canvas.draw_rect(frame, border)
	canvas.draw_rect(frame.grow(-scale), paper)
	canvas.draw_rect(Rect2(frame.position + Vector2(2, 1) * scale, Vector2(9, 1) * scale), accent)
	canvas.draw_rect(Rect2(world_head + Vector2(-0.5, -4) * scale, Vector2.ONE * scale), paper)
	var rows: Array = EMOTES[id].get("pixel_rows", [])
	var icon: Rect2 = shape.icon
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "1":
				canvas.draw_rect(Rect2(icon.position + Vector2(x, y) * scale, Vector2.ONE * scale), accent if id == "heart" else ink)

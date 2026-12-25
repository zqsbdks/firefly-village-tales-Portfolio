extends "res://ui/clear_farm/opening_village.gd"
## 录像探针：只演 C3 农场门口、C4 第一晚（其余照 run）。

func run_short(owner_farm) -> void:
	_prepare_stage(owner_farm)
	farm.insect_look_due = false
	var audio = _audio()
	if audio != null: audio.push_music("op_village")
	await _farm_gate()
	await _first_night()
	if audio != null: audio.pop_music("op_village_night"); audio.pop_music("op_village"); audio.ambient([], 1.0)
	if is_instance_valid(lamp): lamp.queue_free()
	if is_instance_valid(book): book.queue_free()
	_clear_props()
	farm.canvas.visible = true
	farm.view_zoom = farm._user_zoom()
	farm.focused = true
	done.emit()
	farm._opening_end()
	queue_free()

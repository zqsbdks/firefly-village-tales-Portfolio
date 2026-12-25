extends RefCounted
## Pure farming state; caller commits this candidate state with inventory costs atomically.
const VERSION = 1
const GRID_VERSION = 2
const SEASONS = ["spring", "summer", "autumn", "winter"]
const STAGES = ["seed", "seedling", "half_mature", "harvest"]
const OPEN_GRID_TERRAIN = {"cultivable": true, "greenhouse": false}
const BLOCKED_GRID_TERRAIN = {"cultivable": false, "greenhouse": false}
# Grid rows: "0" open field, "1" blocked, "2" greenhouse (cultivable, no seasons, no rain).
const GREENHOUSE_GRID_TERRAIN = {"cultivable": true, "greenhouse": true}
static var _last_grid_encoded = ""
static var _last_grid: Dictionary = {}
static var _last_grid_cells: Dictionary = {}
var _config: Dictionary = {}
var _state: Dictionary = {}
var _config_hash = ""
var _grid_cells: Dictionary = {}

static func _int(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floor(float(v)) and v >= lo and v <= hi
static func _prob(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and v >= 0 and v <= 1
static func _id(v: Variant) -> bool:
	return v is String and not v.is_empty() and v.length() <= 100
static func _fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}
static func _ok(extra: Dictionary = {}) -> Dictionary:
	var out = {"ok": true}
	out.merge(extra)
	return out

func configure(crops: Dictionary, fertilizers: Dictionary, plots: Dictionary, seed_value: int, season: String = "spring") -> Dictionary:
	return _configure(crops, fertilizers, plots, {}, seed_value, season)

## Grid terrain is immutable host configuration. Only tilled cells enter the state.
func configure_grid(crops: Dictionary, fertilizers: Dictionary, grid: Dictionary, seed_value: int, season: String = "spring") -> Dictionary:
	var prepared = _prepare_grid(grid)
	if not prepared.ok: return prepared
	var result = _configure(crops, fertilizers, {}, prepared.grid, seed_value, season)
	if result.ok: _grid_cells = prepared.cells
	return result

static func _prepare_grid(grid: Dictionary) -> Dictionary:
	if grid.size() != 5 or not _id(grid.get("map_id")) or not _int(grid.get("width"), 1, 1000) or not _int(grid.get("height"), 1, 1000) or not _int(grid.get("tile_size"), 1, 1024): return _fail("invalid_grid")
	var map_id: String = grid.map_id
	if map_id.length() > 64: return _fail("invalid_grid")
	for character in map_id:
		if not character in "abcdefghijklmnopqrstuvwxyz0123456789_-": return _fail("invalid_grid")
	var width = int(grid.width); var height = int(grid.height)
	if width * height > 10000 or not grid.get("blocked_rows") is Array or grid.blocked_rows.size() != height: return _fail("invalid_grid")
	var rows: Array = []
	for row in grid.blocked_rows:
		if not row is String or row.length() != width: return _fail("invalid_grid")
		rows.append(row)
	var normalized = {"map_id": map_id, "width": width, "height": height, "tile_size": int(grid.tile_size), "blocked_rows": rows}
	var encoded = JSON.stringify(normalized)
	# Cache only an exact canonical match of typed host rules, never save state.
	# One entry bounds memory; previously configured farms retain their own lookup.
	if encoded != _last_grid_encoded:
		for row in rows:
			if not row.replace("0", "").replace("1", "").replace("2", "").is_empty(): return _fail("invalid_grid")
		var cells = {}
		var prefix = map_id + ":tile:"
		for y in height:
			for x in width: cells[prefix + str(x) + ":" + str(y)] = rows[y][x]
		_last_grid_encoded = encoded
		_last_grid = normalized
		_last_grid_cells = cells
	return _ok({"grid": _last_grid.duplicate(true), "cells": _last_grid_cells})

func _configure(crops: Dictionary, fertilizers: Dictionary, plots: Dictionary, grid: Dictionary, seed_value: int, season: String) -> Dictionary:
	if not season in SEASONS or crops.is_empty() or (plots.is_empty() and grid.is_empty()) or not fertilizers.has("none"):
		return _fail("invalid_configuration")
	var c = crops.duplicate(true)
	var f = fertilizers.duplicate(true)
	for key in c:
		if not _id(key) or not c[key] is Dictionary: return _fail("invalid_crop")
		var v: Dictionary = c[key]
		if not _id(v.get("seed_item")) or not _id(v.get("product")): return _fail("invalid_crop_items")
		if not v.get("mutant", "") is String or v.get("mutant", "").length() > 100: return _fail("invalid_mutant")
		if not v.get("seasons") is Array or v.seasons.is_empty(): return _fail("invalid_seasons")
		for s in v.seasons:
			if not s in SEASONS: return _fail("invalid_season")
		if not v.get("stage_days") is Array or v.stage_days.size() != 3: return _fail("four_stages_required")
		for i in range(3):
			if not _int(v.stage_days[i], 1, 10000): return _fail("invalid_stage_days")
			v.stage_days[i] = int(v.stage_days[i])
		if not _int(v.get("regrow_days", 0), 0, 10000) or not _int(v.get("yield", 1), 1, 999): return _fail("invalid_yield_or_regrow")
		v.regrow_days = int(v.get("regrow_days", 0)); v["yield"] = int(v.get("yield", 1)); v.mutant = v.get("mutant", "")
	for key in f:
		if not _id(key) or not f[key] is Dictionary: return _fail("invalid_fertilizer")
		var v: Dictionary = f[key]
		if not v.get("quality") is Array or v.quality.size() != 4: return _fail("invalid_quality")
		var total = 0.0
		for probability in v.quality:
			if not _prob(probability): return _fail("invalid_quality")
			total += float(probability)
		if absf(total - 1.0) > 0.000001 or not _prob(v.get("bonus_chance")) or not _prob(v.get("mutation_chance")): return _fail("invalid_probabilities")
	var terrain = {}
	var records = {}
	for key in plots:
		if not _id(key) or not plots[key] is Dictionary: return _fail("invalid_plot")
		var p: Dictionary = plots[key]
		if not p.get("cultivable") is bool or not p.get("greenhouse", false) is bool: return _fail("invalid_terrain")
		terrain[key] = {"cultivable": p.cultivable, "greenhouse": p.get("greenhouse", false)}
		records[key] = _empty_plot()
	_config = {"crops": c, "fertilizers": f, "terrain": terrain}
	_state = {"version": VERSION, "day": 1, "season": season, "seed": str(seed_value), "serial": 0, "plots": records}
	if not grid.is_empty():
		_config.erase("terrain")
		_config["grid"] = grid
		_state.version = GRID_VERSION
	_grid_cells = {}
	_config_hash = JSON.stringify(_config).sha256_text()
	return _ok()

static func _empty_plot() -> Dictionary:
	return {"tilled": false, "crop": "", "growth": 0, "watered": false, "withered": false, "empty_nights": 0, "fertilizer": "none", "regrowing": false, "regrow_progress": 0}
func _exists(plot: String) -> bool:
	return not _state.is_empty() and _state.plots.has(plot)
func _grid_mode() -> bool:
	return _config.has("grid")
func _terrain(plot: String) -> Dictionary:
	if not _grid_mode(): return _config.get("terrain", {}).get(plot, {})
	if not _grid_cells.has(plot): return {}
	return OPEN_GRID_TERRAIN if _grid_cells[plot] == "0" else GREENHOUSE_GRID_TERRAIN if _grid_cells[plot] == "2" else BLOCKED_GRID_TERRAIN
func _total(crop: Dictionary) -> int:
	return int(crop.stage_days[0]) + int(crop.stage_days[1]) + int(crop.stage_days[2])
func stage(plot: String) -> String:
	if not _exists(plot): return "empty" if _grid_mode() and _terrain(plot).get("cultivable", false) else "invalid"
	var p: Dictionary = _state.plots[plot]
	if p.crop == "": return "empty"
	if p.withered: return "withered"
	var c: Dictionary = _config.crops[p.crop]
	if p.regrowing: return "harvest" if p.regrow_progress >= c.regrow_days else "half_mature"
	if p.growth >= _total(c): return "harvest"
	if p.growth >= c.stage_days[0] + c.stage_days[1]: return "half_mature"
	if p.growth >= c.stage_days[0]: return "seedling"
	return "seed"
func till(plot: String) -> Dictionary:
	if not _terrain(plot).get("cultivable", false): return _fail("not_cultivable")
	if not _exists(plot):
		if not _grid_mode(): return _fail("not_cultivable")
		_state.plots[plot] = _empty_plot()
	if _state.plots[plot].tilled: return _fail("already_tilled")
	_state.plots[plot].tilled = true
	return _ok({"costs": {"stamina": 2}})
## head_start：新播的种子先长几天（苗床箱，2026-11-11），最多长到熟前一天。
func sow(plot: String, crop_id: String, head_start: int = 0) -> Dictionary:
	if not _exists(plot) or not _config.crops.has(crop_id): return _fail("unknown_plot_or_crop")
	var p: Dictionary = _state.plots[plot]
	var c: Dictionary = _config.crops[crop_id]
	if not p.tilled or p.crop != "": return _fail("plot_unavailable")
	if not _terrain(plot).greenhouse and not _state.season in c.seasons: return _fail("wrong_season")
	p.crop = crop_id; p.growth = clampi(head_start, 0, _total(c) - 1); p.empty_nights = 0; p.withered = false; p.regrowing = false; p.regrow_progress = 0
	return _ok({"costs": {"items": {c.seed_item: 1}}})
func water(plot: String) -> Dictionary:
	if not _exists(plot) or not _state.plots[plot].tilled: return _fail("not_tilled")
	if _state.plots[plot].watered: return _ok({"already_watered": true, "costs": {}})
	_state.plots[plot].watered = true
	return _ok({"costs": {"stamina": 1, "water": 1}})
func fertilize(plot: String, fertilizer: String) -> Dictionary:
	if not _exists(plot) or not _config.fertilizers.has(fertilizer) or fertilizer == "none": return _fail("invalid_fertilizer")
	var p: Dictionary = _state.plots[plot]
	if not p.tilled or p.fertilizer != "none" or p.withered: return _fail("cannot_fertilize")
	p.fertilizer = fertilizer
	return _ok({"costs": {"items": {fertilizer: 1}}})
func restore_soil(plot: String) -> Dictionary:
	if not _exists(plot) or not _state.plots[plot].tilled or _state.plots[plot].crop != "": return _fail("requires_empty_tilled_plot")
	_state.plots[plot] = _empty_plot()
	if _grid_mode(): _state.plots.erase(plot)
	return _ok({"costs": {"stamina": 2}})
func clear_withered(plot: String) -> Dictionary:
	if not _exists(plot) or not _state.plots[plot].withered: return _fail("not_withered")
	var p: Dictionary = _state.plots[plot]
	p.crop = ""; p.growth = 0; p.withered = false; p.regrowing = false; p.regrow_progress = 0; p.empty_nights = 0
	return _ok()

## expected_day is the day being ended. Rain is outdoor-only; sprinklers list explicit covered IDs.
## Hail sets the listed growing crops back one day (host chooses which; greenhouse soil is skipped).
func hail_damage(ids: Array) -> Dictionary:
	var hit = []
	for id in ids:
		if not id is String or not _state.plots.has(id) or _terrain(id).greenhouse: continue
		var p: Dictionary = _state.plots[id]
		if p.crop == "" or p.withered or p.regrowing or int(p.growth) <= 0: continue
		p.growth = int(p.growth) - 1; hit.append(id)
	return _ok({"hit": hit})
## sheltered_ids：防霜罩罩着的地（2026-11-11）：换季不枯萎；当天不合季节就不长（熟了的留着能收，能再生的到了自己的季节接着结）。
func settle_day(expected_day: int, next_season: String, rain: bool = false, sprinkled_ids: Array = [], sheltered_ids: Array = []) -> Dictionary:
	if _state.is_empty() or expected_day < 1 or not next_season in SEASONS: return _fail("invalid_day_context")
	if expected_day < _state.day: return _ok({"already_settled": true})
	if expected_day != _state.day or expected_day >= 1000000: return _fail("nonsequential_day")
	for id in sprinkled_ids:
		if not id is String or not _exists(id): return _fail("unknown_sprinkler_target")
	var candidate = _state.duplicate(true)
	for id in candidate.plots.keys():
		var p: Dictionary = candidate.plots[id]
		var wet: bool = p.watered or (rain and not _terrain(id).greenhouse) or sprinkled_ids.has(id)
		if p.tilled:
			if p.crop == "":
				p.empty_nights += 1
				if p.empty_nights >= 3:
					if _grid_mode(): candidate.plots.erase(id)
					else: candidate.plots[id] = _empty_plot()
					continue
			elif not p.withered:
				var c: Dictionary = _config.crops[p.crop]
				var sheltered: bool = sheltered_ids.has(id)
				var in_season: bool = _terrain(id).greenhouse or candidate.season in c.seasons
				if wet and (in_season or not sheltered):
					if p.regrowing: p.regrow_progress = mini(p.regrow_progress + 1, c.regrow_days)
					else: p.growth = mini(p.growth + 1, _total(c))
				if not _terrain(id).greenhouse and not next_season in c.seasons and not sheltered: p.withered = true
		p.watered = false
	candidate.day += 1; candidate.season = next_season
	_state = candidate
	return _ok({"day": _state.day})
## mods (host skill bonuses, all optional): silver_add moves that much chance from normal to silver,
## top_mult multiplies the gold and purple chances (taken from normal), bonus_add raises the extra-one
## chance, mutation_mult multiplies the mutation chance. Probabilities stay clamped to [0, 1].
func harvest(plot: String, mods: Dictionary = {}) -> Dictionary:
	if stage(plot) != "harvest": return _fail("not_ready")
	if _state.serial >= 1000000: return _fail("serial_limit")
	var p: Dictionary = _state.plots[plot]
	var c: Dictionary = _config.crops[p.crop]
	var f: Dictionary = _config.fertilizers[p.fertilizer]
	var key = _state.seed + ":" + str(_state.serial) + ":" + plot
	var rng = RandomNumberGenerator.new()
	rng.seed = (key.sha256_text().substr(0, 15)).hex_to_int()
	var mutation_chance = minf(1.0, float(f.mutation_chance) * float(mods.get("mutation_mult", 1.0)))
	var bonus_chance = minf(1.0, float(f.bonus_chance) + float(mods.get("bonus_add", 0.0)))
	var odds: Array = [float(f.quality[0]), float(f.quality[1]), float(f.quality[2]) * float(mods.get("top_mult", 1.0)), float(f.quality[3]) * float(mods.get("top_mult", 1.0))]
	odds[1] += float(mods.get("silver_add", 0.0))
	odds[0] = 1.0 - odds[1] - odds[2] - odds[3]
	if odds[0] < 0.0:
		odds[1] = maxf(0.0, odds[1] + odds[0]); odds[0] = 0.0
	var mutated: bool = c.mutant != "" and rng.randf() < mutation_chance
	var quantity = 1 if mutated else c["yield"] + (1 if rng.randf() < bonus_chance else 0)
	var quality = 3 if mutated else 0
	if not mutated:
		var roll = rng.randf(); var cumulative = 0.0
		for i in range(4):
			cumulative += float(odds[i])
			if roll < cumulative: quality = i; break
	var event_id = "harvest:" + str(_state.serial) + ":" + plot
	_state.serial += 1; p.fertilizer = "none"
	if c.regrow_days > 0:
		p.regrowing = true; p.regrow_progress = 0
	else:
		p.crop = ""; p.growth = 0; p.regrowing = false; p.regrow_progress = 0; p.empty_nights = 0
	return _ok({"event_id": event_id, "product": c.mutant if mutated else c.product, "quantity": quantity, "quality": quality, "mutated": mutated})
func snapshot() -> Dictionary:
	var out = _state.duplicate(true)
	out["config_hash"] = _config_hash if not _config.is_empty() else JSON.stringify(_config).sha256_text()
	return out
func load_snapshot(value: Variant) -> Dictionary:
	if _config.is_empty() or not value is Dictionary: return _fail("invalid_snapshot")
	var v: Dictionary = value.duplicate(true)
	if v.size() != 7: return _fail("unexpected_snapshot_fields")
	var expected_version = GRID_VERSION if _grid_mode() else VERSION
	if not v.get("config_hash") is String or v.config_hash != _config_hash or not _int(v.get("version"), expected_version, expected_version) or not _int(v.get("day"), 1, 1000000) or not _int(v.get("serial"), 0, 1000000): return _fail("version_or_config_mismatch")
	if not v.get("season") in SEASONS or not v.get("seed") is String or v.seed.length() > 20 or not v.seed.is_valid_int(): return _fail("invalid_context")
	if not v.get("plots") is Dictionary: return _fail("invalid_plots")
	if _grid_mode():
		if v.plots.size() > _config.grid.width * _config.grid.height: return _fail("invalid_plots")
	elif v.plots.size() != _config.terrain.size(): return _fail("invalid_plots")
	for id in v.plots:
		if not id is String or _terrain(id).is_empty() or not v.plots[id] is Dictionary: return _fail("invalid_plot")
		var p: Dictionary = v.plots[id]
		if p.size() != 9: return _fail("unexpected_plot_fields")
		for field in ["tilled", "watered", "withered", "regrowing"]:
			if not p.get(field) is bool: return _fail("invalid_plot_bool")
		for field in ["growth", "empty_nights", "regrow_progress"]:
			if not _int(p.get(field), 0, 30000): return _fail("invalid_plot_integer")
			p[field] = int(p[field])
		if not p.get("crop") is String or not p.get("fertilizer") is String or not _config.fertilizers.has(p.fertilizer): return _fail("invalid_plot_reference")
		if not p.tilled:
			if _grid_mode(): return _fail("sparse_untilled_record")
			if p != _empty_plot(): return _fail("untilled_state_conflict")
		elif not _terrain(id).cultivable: return _fail("uncultivable_tilled")
		if p.crop == "":
			if p.growth != 0 or p.withered or p.regrowing or p.regrow_progress != 0 or p.empty_nights > 2: return _fail("empty_state_conflict")
		else:
			if not p.tilled or not _config.crops.has(p.crop) or p.empty_nights != 0: return _fail("crop_state_conflict")
			var c: Dictionary = _config.crops[p.crop]
			if p.growth > _total(c) or p.regrow_progress > c.regrow_days: return _fail("growth_out_of_range")
			if p.regrowing and (c.regrow_days == 0 or p.growth != _total(c)): return _fail("regrow_conflict")
			if not p.regrowing and p.regrow_progress != 0: return _fail("regrow_conflict")
			# 2026-11-11 起防霜罩罩着的作物可以过季不枯萎，这里不再要求作物和季节对得上。
	v.erase("config_hash")
	v.version = int(v.version); v.day = int(v.day); v.serial = int(v.serial)
	_state = v
	return _ok()

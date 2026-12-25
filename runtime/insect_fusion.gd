extends RefCounted
## 第三轮收据与背面静姿。查表只读有条件的可见面积和插头几何。
const TABLE := "res://config/insect_fusion_lookup.zip"
const SKINS := "res://config/insect_fusion_skins.zip"
const FLIGHT := "res://config/insect_fusion_flight.json"
const Tables = preload("res://runtime/rule_tables.gd")
const SCALES := [0.55, 0.75, 1.0, 1.25, 1.5]
var pack_dir := "res://config"
var parts_dir := "res://assets/items/insect_parts_v3"
var original_files := {}
var archive := ZIPReader.new()
var skins: ZIPReader
var meta: Dictionary
var rules: Dictionary
var settings: Dictionary
var atlas: Dictionary
var signatures: Dictionary
var patches: Dictionary
var bodies := {}
var release_id := ""
var table_hash := ""
var scoring_hash := ""
var last_appearance := {}
var flight_table: Dictionary

static func native_flight(id: String) -> String:
	return Tables.doc(FLIGHT).species.get(id,{}).get("native","none")

func flight_tier(parents: Array, owner: int, mask: int, profile: int, grade: int) -> String:
	var row: Dictionary = flight_table.species[parents[owner].id]
	var wing_bit := int(row.wing_bit)
	# 第四轮发布的换头包没有飞行表。翅和胸腹沿用原件，翼源位从历史包自身读取。
	if flight_table.geometry_sha256 != table_hash:
		wing_bit = _geometry(parents, grade, owner, profile).table.slots.find("W1")
	var wing := (mask >> wing_bit) & 1 if wing_bit >= 0 else 0
	var pair: String = row.pairs[int(str(parents[1-owner].id).right(3))-1]
	return flight_table.tiers[int(pair[(2*profile + wing)*5 + grade-1])]

class Stream:
	var state: int
	func _init(value: int) -> void:
		state = posmod(value, 2147483646) + 1
	func take() -> int:
		state = (48271 * state) % 2147483647
		return state

func _init(directory: String = "res://config") -> void:
	pack_dir = directory
	if directory != "res://config":
		var filenames = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("originals.json")))
		if not filenames is Dictionary: return
		original_files = filenames
		parts_dir = directory.get_base_dir().path_join("images")
	var table_path := directory.path_join(TABLE.get_file())
	if archive.open(table_path) != OK:
		return
	meta = _entry("meta.json")
	var flight_path := directory.path_join(FLIGHT.get_file())
	flight_table = Tables.doc(flight_path if FileAccess.file_exists(flight_path) else FLIGHT)
	rules = _config("rules")
	settings = rules.harmony
	atlas = _config("parts").species
	signatures = _config("signatures").species
	table_hash = FileAccess.get_sha256(table_path)
	var legacy_head_pack := directory != "res://config" and not rules.has("flight") and not FileAccess.file_exists(flight_path)
	if flight_table.is_empty() or (flight_table.get("geometry_sha256") != table_hash and not legacy_head_pack):
		meta = {}
		return
	var marker := pack_dir.path_join("insect_fusion_version.json")
	release_id = str(JSON.parse_string(FileAccess.get_file_as_string(marker))) if FileAccess.file_exists(marker) else table_hash
	var coeffs := PackedStringArray()
	for weight in settings.weights: coeffs.append(str(int(weight)))
	coeffs.append(str(int(settings.balance_power)))
	var ranges: Array = settings.visual_range.duplicate()
	var keys := rules.length_limits.keys() as Array
	keys.sort()
	for key in keys: ranges.append(rules.length_limits[key])
	for bounds in ranges:
		for value in bounds: coeffs.append(str(roundi(float(value)*10000)))
	var source := FileAccess.get_file_as_string(pack_dir.path_join("insect_fusion_signatures.json")).replace("\r\n","\n")
	scoring_hash = ("3/"+",".join(coeffs)+"/"+source).sha256_text()

func _config(suffix: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(pack_dir.path_join("insect_fusion_%s.json" % suffix)))

func _entry(filename: String) -> Dictionary:
	return JSON.parse_string(archive.read_file(filename).get_string_from_utf8())

func parent(id: String, individual: Dictionary = {}) -> Dictionary:
	if id.length() == 3 and id.is_valid_int(): id = "insect_v3_" + id
	if not meta.get("parents", {}).has(id):
		for key in atlas:
			if atlas[key].name == id:
				id = key
				break
	if not meta.get("parents", {}).has(id): return {}
	var result: Dictionary = meta.parents[id].duplicate(true)
	result.merge(individual, true)
	return result

func _geometry(parents: Array, grade: int, owner: int, override: int = -1) -> Dictionary:
	var host: Dictionary = parents[owner]
	var other: Dictionary = parents[1-owner]
	var centers: Array = meta.grade_mm
	var mm := 0.0
	for p in parents:
		mm += float(p.length_mm) / float(centers[int(p.grade)-1])
	mm *= float(centers[grade-1]) / 2.0
	var profile := 0
	var best := INF
	for i in settings.scale_profiles.size():
		var dist := absf(float(settings.scale_profiles[i])-float(other.length_mm)/mm)
		if dist < best:
			profile = i
			best = dist
	if override >= 0: profile = override
	if not bodies.has(host.id):
		# One interaction loads at most two bodies; bound the lifetime cache across visits.
		if bodies.size() >= 4: bodies.erase(bodies.keys()[0])
		bodies[host.id] = _entry("body%s_001_100.json" % str(host.id).right(3))
	var table: Dictionary = bodies[host.id]
	var other_key := str(int(str(other.id).right(3)))
	return {"table":table, "heads":table.pairs[other_key][profile], "mm":mm,
		"profile":profile, "other":other_key, "grade":grade}

func _feature_fraction(parents: Array, kept: Array, mouths: Array) -> Variant:
	var sum_ratio := 0.0
	var count := 0
	var missed := false
	for d in 2:
		var share := 0.0
		var traits := 0
		var id: String = parents[d].id
		for feature in signatures[id]:
			var refs: Array = feature.slots
			if refs.is_empty(): continue
			traits += 1
			if feature["说明"] == "枯叶形合翅": continue
			var hits := 0
			for s in refs:
				if not kept[d].has(s): continue
				if s == "head" and not mouths[d]:
					var desc: String = feature["说明"]
					var oral := false
					for word in ["颚","钳","喙","口器"]:
						if word in desc: oral = true
					if oral:
						var separate := false
						for piece in atlas[id].plugs.head.pieces:
							if piece.begins_with("mandible") or piece.begins_with("mouth"): separate = true
						if separate: continue
				hits += 1
			share += float(hits)/refs.size()
		if traits:
			count += 1
			sum_ratio += share/traits
			if share == 0: missed = true
	if count == 0: return null
	return minf(sum_ratio/count, 0.6 if missed else 1.0)

func _score(values: Array) -> Dictionary:
	var items := []
	var total := 0
	for i in values.size():
		if values[i] == null:
			items.append(null)
			continue
		var value: float = values[i]
		if i < 3:
			var bounds: Array = settings.visual_range[i]
			value = clampf((value-bounds[0])/(bounds[1]-bounds[0]), 0, 1)
		elif i == 3:
			value = 1.0-pow(1.0-value,settings.balance_power)
		var points := floori(value * float(settings.weights[i]) + 0.5)
		items.append(points)
		total += points
	if values.back() == null: total = floori(total * 100.0/(100-settings.weights.back()) + 0.5)
	var band := 0
	for threshold in [40,60,80,90]:
		if total >= threshold: band += 1
	return {"items":items, "total":total, "band":band}

func _candidate(parents: Array, owner: int, geo: Dictionary, mask: int) -> Dictionary:
	var slots: Array = geo.table.slots
	mask &= (1 << slots.size())-2
	if "W2" in slots:
		var fore := slots.find("W1")
		var hind := slots.find("W2")
		mask = (mask & ~(1<<hind)) | (((mask>>fore)&1)<<hind)
	for slot in rules.organ_owner:
		var bit := 1 << slots.find(slot)
		mask = (mask & ~bit) | (((mask >> slots.find(rules.organ_owner[slot])) & 1) * bit)
	var ctx: Dictionary = geo.heads[(mask>>1)&1]
	var rows := []
	var bad := 0
	var area := PackedInt64Array()
	area.resize(slots.size())
	var color_area := {}
	var visible_mouth := false
	for i in slots.size():
		var recipe: Array = geo.table.recipes[ctx.p[i][(mask>>i)&1]]
		rows.append(recipe)
		var scale_factor: float = SCALES[int(geo.grade)-1]
		if not recipe[5].is_empty() or recipe[6]*scale_factor*scale_factor > float(rules.review.gap_px)**2:
			bad |= 1<<i
	for pair in ctx.clash:
		var i := int(pair[0])
		var j := int(pair[2])
		if (mask>>i)&1 == int(pair[1]) and (mask>>j)&1 == int(pair[3]): bad |= (1<<i)|(1<<j)
	if bad: return {"mask":mask,"rows":rows,"bad":bad,"sided":false}
	for term in ctx.visible:
		if (mask & int(term[1])) or (mask & int(term[2])) != int(term[2]): continue
		var i := int(term[0])
		var count := int(term[4])
		area[i] += count
		if int(term[5]) != 0: visible_mouth = true
		if int(term[3]) >= 0:
			var family := ((int(term[3])+15)/30)%12
			color_area[family] = int(color_area.get(family,0))+count
	var contributions := [0,0]
	var retained := [{},{}]
	var mouths := [false,false]
	var ratio := 0.0
	var sizes := 0
	var host: Dictionary = atlas[parents[owner].id]
	for i in slots.size():
		var part: Dictionary = rows[i][0]
		var donor := owner ^ int(part.donor)
		contributions[donor] += area[i]
		if area[i] == 0: continue
		retained[donor][part.source] = true
		if slots[i] == "head": mouths[donor] = visible_mouth
		if int(part.donor) and int(rows[i][4]):
			var kind: String = host.slots[slots[i]].type
			var bounds: Array = rules.length_limits["head" if kind == "neck" else kind]
			ratio += clampf(1-absf(2*float(rows[i][4])/10000-bounds[0]-bounds[1])/(bounds[1]-bounds[0]),0,1)
			sizes += 1
	var raw := 0
	for term in ctx.raw:
		if int(term[0]) and (int(term[1]) == -1 or ((mask>>int(term[0]))&1) == int(term[1])):
			raw += int(term[2])
	var total := int(contributions[0]+contributions[1])
	var colored := 0
	for count in color_area.values(): colored += int(count)
	var active := 0
	var conflict := 0.0
	for h in color_area:
		var a := int(color_area[h])
		if a >= 0.06*colored: active += 1
		for k in color_area:
			var distance := absi(int(k)-int(h))
			var cost: float = [0,0.08,0.35,1,0.8,0.25,0][mini(distance,12-distance)]
			conflict += a*int(color_area[k])*cost
	var values := [ratio/sizes if sizes else 1.0, float(total-area[0])/maxi(1,raw),
		clampf(1-conflict/maxi(1,colored*colored)-0.09*maxi(0,active-2),0,1),
		clampf((float(mini(contributions[0],contributions[1]))/total-0.1)/0.4,0,1),
		_feature_fraction(parents,retained,mouths)]
	return {"mask":mask,"rows":rows,"bad":bad,"area":contributions,"visible":area,"score":_score(values),
		"sided":maxi(contributions[0],contributions[1]) >= float(settings.one_sided_threshold)*total}

func _valid_parents(parents: Array) -> bool:
	if meta.is_empty() or parents.size() != 2: return false
	for p in parents:
		if not p is Dictionary or not atlas.has(p.get("id","")) or int(p.get("grade",0)) not in range(1,6):
			return false
		if not is_finite(float(p.get("length_mm",0))) or float(p.get("length_mm",0)) <= 0:
			return false
	return true

func draw(parents: Array, seed_input: Variant = null, one_sided: Variant = null) -> Dictionary:
	if not _valid_parents(parents): return {"error":"invalid_parents_or_table"}
	var fresh := seed_input == null
	var seed_value: int = (randi() & 0x7fffffff) if fresh else int(seed_input)
	var ids := [parents[0].id,parents[1].id]
	ids.sort()
	var pair := "/".join(ids)
	var rng := Stream.new(seed_value)
	var strict: bool = settings.reroll_if_one_sided if one_sided == null else one_sided
	var grade_sum := int(parents[0].grade) + int(parents[1].grade)
	var grade := grade_sum/2 + (((rng.take()>>8)&1) if grade_sum%2 else 0)
	var geometry := [_geometry(parents,grade,0),_geometry(parents,grade,1)]
	var limit := int(settings.attempts)
	var locks := 0
	var owner := 0
	var trial := {}
	var maximum := limit + int(settings.locked_attempts)
	for attempt in range(maximum):
		if attempt < limit: owner = (rng.take()>>8)&1
		var geo: Dictionary = geometry[owner]
		if attempt >= limit and strict:
			var rescue: Array = geo.table.rescue[geo.other]
			if rescue[geo.profile].is_empty():
				var distance := rescue.size()
				var closest := -1
				for i in rescue.size():
					if not rescue[i].is_empty() and absi(i-geo.profile) < distance:
						distance = absi(i-geo.profile)
						closest = i
				if closest >= 0: geo = _geometry(parents,grade,owner,closest)
		trial = _candidate(parents,owner,geo,rng.take() & ~locks)
		if not trial.bad and not (strict and trial.sided):
			if not fresh or _new_appearance(pair,parents,owner,grade,geo,trial):
				return _receipt(parents,seed_value,owner,grade,geo,trial,attempt,locks)
		if attempt == limit-1:
			locks = trial.bad
			var slots: Array = geometry[owner].table.slots
			if "W1" in slots:
				var wings := (1<<slots.find("W1")) | (1<<slots.find("W2"))
				if locks & wings: locks |= wings
	var options := []
	for body in [owner,1-owner]:
		var geo: Dictionary = geometry[body]
		for profile in settings.scale_profiles.size():
			for safe in geo.table.rescue[geo.other][profile]:
				options.append([absi(geo.profile-profile),int(body!=owner),int((int(safe)&locks)!=0),rng.take(),profile,int(safe),body])
	options.sort()
	var safe_result := {}
	for option in options:
		var body := int(option[6])
		var geo := _geometry(parents,grade,body,option[4])
		trial = _candidate(parents,body,geo,option[5])
		if not trial.bad and not (strict and trial.sided):
			safe_result = _receipt(parents,seed_value,body,grade,geo,trial,maximum,locks)
			if not fresh or _new_appearance(pair,parents,body,grade,geo,trial): return safe_result
	if not safe_result.is_empty(): return safe_result
	return {"error":"no_certified_geometry"}

func _new_appearance(pair: String, parents: Array, owner: int, grade: int, geo: Dictionary, trial: Dictionary) -> bool:
	var visible := [grade]
	for i in trial.rows.size():
		if trial.visible[i] == 0: continue
		var row: Array = trial.rows[i]
		visible.append([geo.table.slots[i],parents[owner ^ int(row[0].donor)].id,row[0].source,row[0].factor,row[1]])
	var signature := JSON.stringify(visible).sha256_text()
	if last_appearance.get(pair,"") == signature: return false
	last_appearance[pair] = signature
	return true

func _receipt(parents: Array, seed_value: int, owner: int, grade: int, geo: Dictionary,
		trial: Dictionary, retries: int, locks: int) -> Dictionary:
	var parts := {}
	for i in geo.table.slots.size():
		var part: Dictionary = trial.rows[i][0].duplicate(true)
		part.donor = owner ^ int(part.donor)
		parts[geo.table.slots[i]] = part
	var plan := {"version":3,"catalog_sha256":meta.atlas,"lookup_sha256":table_hash,"scoring_sha256":scoring_hash,
		"parents":parents.duplicate(true),"seed":seed_value,
		"body":owner,"grade":grade,"body_px":settings.canvas_body_px,"length_mm":floorf(geo.mm*1000+0.5)/1000,
		"scale_profile":geo.profile,"mask":trial.mask,"parts":parts,
		"flight_tier":flight_tier(parents,owner,trial.mask,geo.profile,grade)}
	return {"plan":plan,"score":trial.score,"area":trial.area,"retries":retries,
		"fallback":retries>=int(settings.attempts),"locked_mask":locks}

func restore(plan: Dictionary, with_layout: bool = false) -> Dictionary:
	if (plan.get("version") != 3 or plan.get("catalog_sha256") != meta.get("atlas")
			or plan.get("lookup_sha256") != table_hash or plan.get("scoring_sha256") != scoring_hash
			or plan.get("art_version",release_id) != release_id):
		return {"error":"incompatible_fusion_record"}
	if not plan.get("parents") is Array or not _valid_parents(plan.parents): return {"error":"invalid_parents"}
	for key in ["body","grade","body_px","length_mm","parts","mask","seed","scale_profile"]:
		if not plan.has(key): return {"error":"incomplete_record"}
	var owner := int(plan.body)
	var grade_sum := int(plan.parents[0].grade)+int(plan.parents[1].grade)
	if owner not in [0,1] or int(plan.grade) not in [grade_sum/2,(grade_sum+1)/2]:
		return {"error":"incompatible_body"}
	var profile := int(plan.get("scale_profile",-1))
	if profile < 0 or profile >= settings.scale_profiles.size(): return {"error":"incompatible_scale"}
	var geo := _geometry(plan.parents,int(plan.grade),owner,profile)
	var trial := _candidate(plan.parents,owner,geo,int(plan.mask))
	if trial.bad: return {"error":"invalid_geometry"}
	var canonical := _receipt(plan.parents,int(plan.seed),owner,int(plan.grade),geo,trial,0,0)
	if not plan.has("flight_tier"):
		canonical.plan.erase("flight_tier")
	elif plan.flight_tier != canonical.plan.flight_tier:
		return {"error":"inconsistent_flight_tier"}
	if plan.mask != trial.mask or absf(plan.length_mm-canonical.plan.length_mm) > 0.000001 or plan.body_px != settings.canvas_body_px:
		return {"error":"inconsistent_measurements"}
	# JSON has one number type. A freshly built donor index is int, a decoded index is float.
	var expected = JSON.parse_string(JSON.stringify(canonical.plan.parts))
	var received = JSON.parse_string(JSON.stringify(plan.parts))
	if expected != received: return {"error":"inconsistent_parts"}
	if plan.has("art_version"): canonical.plan.art_version = release_id
	if with_layout:
		if skins == null:
			var reader := ZIPReader.new()
			var skins_path := pack_dir.path_join(SKINS.get_file())
			if FileAccess.get_sha256(skins_path) != meta.skins_sha256 or reader.open(skins_path) != OK:
				return {"error":"incompatible_fusion_skins"}
			skins = reader
		canonical.layout = _layout(plan,geo,trial)
	return canonical

func _layout(plan: Dictionary, geo: Dictionary, trial: Dictionary) -> Dictionary:
	for id in patches.keys():
		if id != plan.parents[0].id and id != plan.parents[1].id: patches.erase(id)
	for parent_data in plan.parents:
		var id: String = parent_data.id
		if not patches.has(id):
			patches[id] = JSON.parse_string(skins.read_file("skin%s.json" % id.right(3)).get_string_from_utf8())
	var host: Dictionary = atlas[plan.parents[int(plan.body)].id]
	var px := float(plan.body_px)
	var result := {"parts_dir":parts_dir,"parts":{},"legs":[],"extras":[],
		"motion":host.motion,"body":px,"front":host.front*px/host.body,"fx_scale":px/35,"leg_base":[],"dorsal_order":true}
	for i in geo.table.slots.size():
		var slot: String = geo.table.slots[i]
		var part: Dictionary = plan.parts[slot]
		if part.source == null: continue
		var id: String = plan.parents[int(part.donor)].id
		var species: Dictionary = atlas[id]
		var plug: Dictionary = species.plugs[part.source]
		var recipe: Array = trial.rows[i]
		for j in plug.pieces.size():
			var key: String = plug.pieces[j]
			var spec: Dictionary = species.pieces[key].duplicate(true)
			if not original_files.is_empty(): spec.file = original_files[spec.file]
			var joint: Array = recipe[1][j]
			spec.at = [joint[0],joint[1]]
			spec.dorsal_z = int(joint[2])
			if joint.size() > 3:
				spec.pivot = joint[3]
			if host.slots[slot].get("borrowed", false):
				spec.layer_role = rules.dorsal_socket_roles[host.slots[slot].type].borrowed
				for layer_index in rules.dorsal_layers.size():
					if spec.layer_role in rules.dorsal_layers[layer_index]:
						spec.layer = layer_index + 1
						break
			spec.layer_order = spec.dorsal_z
			spec.scale *= float(part.factor) * float(part.get("piece_scale", {}).get(key, 1.0))
			if part.has("rotation"): spec.rot = float(spec.get("rot",0))+float(part.rotation)
			spec.merge(patches[id].get(key,{}),true)
			if spec.has("png"):
				spec.erase("region")
			var node := key
			var attached := ""
			if slot == "body" or slot == "head":
				pass
			elif slot.begins_with("L"):
				node = slot if j == 0 else "%s_%d" % [slot,j+1]
				if j == 0:
					result.legs.append(node)
					result.leg_base.append(0)
			elif slot == "W1":
				node = "elytron"
				result.wings_spread = plug.type in ["膜翅","鳞翅"]
			elif slot == "W2":
				node = "hindwing"
				result.wings_spread = not plug.hidden_rest or part.get("exposed", false)
				result.hind_under = true
			elif slot == "A" and plug.paired:
				node = "antenna"
			else:
				node = "extra_" + slot
				attached = "head" if slot in ["A","H"] else ("abdomen" if slot == "T" else "thorax")
			if node in ["antenna","mandible","mouth"]:
				spec.at = [spec.at[0]-result.parts.head.at[0],spec.at[1]-result.parts.head.at[1]]
			if not attached.is_empty():
				result.extras.append({"key":node,"parent":attached,"paired":plug.paired,"z":-1 if slot=="A" else 1})
			result.parts[node] = spec
		for seam in recipe[2]:
			var node := "seam_%d" % result.extras.size()
			result.parts[node] = {"file":"","png":geo.table.collars[seam[0]],"pivot":[0,0],"at":[seam[1],seam[2]],"scale":1,"dorsal_z":int(seam[3])}
			result.extras.append({"key":node,"parent":"head" if slot in ["A","H"] else "thorax","paired":false,"z":-1})
	if not result.parts.has("abdomen"):
		result.parts.abdomen = {"file":"","png":"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYGBgAAAABQABpfZFQAAAAABJRU5ErkJggg==","at":[0,0],"pivot":[0,0]}
	return result

func _missing(name: String, tags: Array, table: Dictionary) -> Array:
	var missing := []
	for clause in table[name]:
		if not clause.any(func(t): return tags.has(t)): missing.append(clause)
	return missing

func battle_traits(plan: Dictionary, historical_choices: bool = false) -> Dictionary:
	var tags := []
	var parents: Array = plan.parents
	var rng := Stream.new(int(plan.seed) ^ int(plan.mask))
	var shape: String = atlas[parents[int(plan.body)].id].action_shape
	for part in plan.parts.values():
		if part.source == null: continue
		var plug: Dictionary = atlas[parents[int(part.donor)].id].plugs[part.source]
		for tag in plug.tags:
			if not tags.has(tag): tags.append(tag)
		if historical_choices and plug.can_fly and not tags.has("能飞"): tags.append("能飞")
	var tier := flight_tier(parents,int(plan.body),int(plan.mask),int(plan.scale_profile),int(plan.grade))
	if not historical_choices and tier != "none": tags.append("能飞")
	var allowed := []
	var excluded := {}
	var options := []
	for p in parents:
		for move in p.skills:
			var missing := _missing(move,tags,rules.skills)
			if not missing.is_empty(): excluded[move] = missing
			elif not allowed.has(move): allowed.append(move)
		if _missing(p.passive,tags,rules.passives).is_empty(): options.append(p.passive)
	var moves := allowed.duplicate()
	for i in range(moves.size()-1,0,-1):
		var j := rng.take() % (i+1)
		var tmp = moves[i]
		moves[i] = moves[j]
		moves[j] = tmp
	moves.append_array(rules.default_skills[shape])
	var chosen := []
	var exclusive := false
	for move in moves:
		if chosen.has(move) or (exclusive and move in meta.unique): continue
		if not _missing(move,tags,rules.skills).is_empty(): continue
		chosen.append(move)
		if move in meta.unique: exclusive = true
		if chosen.size() == 4: break
	var a: String = parents[0].element
	var b: String = parents[1].element
	return {"passive_options":options,"tags":tags,"flight_tier":tier,"can_fly":tags.has("能飞"),"allowed":allowed,"excluded":excluded,"skills":chosen,
		"motion":atlas[parents[int(plan.body)].id].motion,"action_shape":shape,
		"elements":[a] if a == b else [[a],[b],[a,b]][rng.take()%3],
		"passive_fallback":options.is_empty(),"passive":rules.default_passives[shape] if options.is_empty() else options[rng.take()%options.size()]}

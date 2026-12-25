extends RefCounted
## 档案 §1 背包格位: the ledger keeps compact stacks; this maps each visible stack to a
## fixed slot; rows of 12, the hotbar shows one row at a time. Pure rules, no ledger writes.
## A stored layout is [[slot, id, quality], ...]; stacks match it by id and quality in
## order, unmatched stacks take the lowest free slot, so items stay where they were put.
const ROW = 12
const LEVELS = [12, 24, 36, 48]
const MAX_SLOTS = 48
# Water in the can is a ledger stack, not something carried in a slot.
const HIDDEN = ["water"]

static func capacity(level: int) -> int:
	return int(LEVELS[clampi(level, 0, LEVELS.size() - 1)])

static func visible_count(slots: Array) -> int:
	var n = 0
	for slot in slots:
		if not str(slot.id) in HIDDEN: n += 1
	return n

## Slot index for every ledger stack (-1 for hidden ones), same order as `slots`.
static func positions(stored: Array, slots: Array) -> Array:
	var used = {}; var claimed = {}; var out = []
	for slot in slots:
		var at = -1
		if not str(slot.id) in HIDDEN:
			for i in stored.size():
				var entry = stored[i]
				if not claimed.has(i) and not used.has(int(entry[0])) and str(entry[1]) == str(slot.id) and int(entry[2]) == int(slot.quality):
					at = int(entry[0]); claimed[i] = true; break
			if at >= 0: used[at] = true
		out.append(at)
	for i in out.size():
		if out[i] == -1 and not str(slots[i].id) in HIDDEN:
			var free = 0
			while used.has(free): free += 1
			out[i] = free; used[free] = true
	return out

static func store(stored: Array, slots: Array) -> Array:
	var at = positions(stored, slots); var out = []
	for i in slots.size():
		if at[i] >= 0: out.append([at[i], str(slots[i].id), int(slots[i].quality)])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out

## Moves the stack in `from` to `to`, swapping with whatever is there.
static func move(stored: Array, slots: Array, from: int, to: int) -> Array:
	var out = store(stored, slots)
	for entry in out:
		if entry[0] == from: entry[0] = to
		elif entry[0] == to: entry[0] = from
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out

static func occupied(stored: Array, slots: Array, index: int) -> bool:
	return index in positions(stored, slots)

static func valid(value: Variant, definitions: Dictionary) -> bool:
	if not value is Array or value.size() > MAX_SLOTS: return false
	var seen = {}
	for entry in value:
		if not entry is Array or entry.size() != 3 or not (entry[0] is int or entry[0] is float) or not entry[1] is String or not (entry[2] is int or entry[2] is float): return false
		if float(entry[0]) != floor(float(entry[0])) or int(entry[0]) < 0 or int(entry[0]) >= MAX_SLOTS or seen.has(int(entry[0])): return false
		if not definitions.has(entry[1]) or entry[1] in HIDDEN or float(entry[2]) != floor(float(entry[2])) or int(entry[2]) < 0 or int(entry[2]) > 3: return false
		seen[int(entry[0])] = true
	return true

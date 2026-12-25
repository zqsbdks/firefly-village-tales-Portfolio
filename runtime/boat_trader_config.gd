extends RefCounted
## Config reader for config/boat_trader.json via RuleTables.
const RuleTables = preload("rule_tables.gd")


static func all() -> Dictionary:
	return RuleTables.boat_trader()


static func npc_id() -> String:
	return str(all().get("npc_id", "kusumi_koichi"))


static func shop_id() -> String:
	return str(all().get("shop_id", "boat_trader"))


static func site_id() -> String:
	return str(all().get("site_id", "boat_trader"))


static func harbor_layout() -> Dictionary:
	return all().get("harbor_layout", {})


static func route_name_key(route_id: String) -> String:
	return str(all().get("routes", {}).get(route_id, {}).get("name_key", ""))


static func route_flag_art(route_id: String) -> String:
	return str(all().get("routes", {}).get(route_id, {}).get("flag_art", ""))


static func art(key: String) -> String:
	return str(all().get("art", {}).get(key, ""))


static func dialogue_keys(route_id: String, season: String, save_id: String, day: int) -> Dictionary:
	var d: Dictionary = all().get("dialogues", {})
	var greets: Array = d.get("greetings", [])
	var lores: Array = d.get("lore", {}).get(route_id, {}).get(season, [])
	var gh := ("%s|boat_greet|%d" % [save_id, day]).sha256_text().substr(0, 8).hex_to_int()
	var lh := ("%s|boat_lore|%d" % [save_id, day]).sha256_text().substr(0, 8).hex_to_int()
	return {
		"greeting_key": str(greets[posmod(gh, greets.size())]) if not greets.is_empty() else "",
		"lore_key": str(lores[posmod(lh, lores.size())]) if not lores.is_empty() else "",
	}

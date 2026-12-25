extends RefCounted
## Validators for migration markers and day-end reports kept in current saves.
## Old-body v6-v14 save conversion was removed with the old body.
const FarmFishing=preload("game_fishing.gd")
const Config=preload("game_config.gd")
const Economy=preload("game_economy.gd")
const L=preload("../core/inventory_ledger.gd")
const Survival=preload("game_survival.gd")
const OLD_HASHES={6:"5a9612f65671f529acb52cb97223f5e3dbbeb8c65915d6334ad63dd4916a6043",7:"d77d9a7223dc7b0e14393a1b8097e57314daad4b3c688c53df9107fcbad2173a"}
static func valid_marker(value: Variant,day: int) -> bool:
	if not value is Dictionary: return false
	if value.is_empty(): return true
	return value.size()==3 and L._keys(value,["from_version","day","source_config_hash"]) and L._integer(value.get("from_version"),6,7) and L._integer(value.get("day"),1,day) and value.get("source_config_hash") is String and value.source_config_hash==OLD_HASHES[int(value.from_version)]
static func valid_report(value: Variant,day: int,clock: Dictionary,migration: Dictionary) -> bool:
	if not value is Dictionary: return false
	if value.is_empty(): return Survival.valid_report(value,day,clock.max_hp,clock.max_stamina,Config.items(),Config.survival_items(),Config.HOME_POSITION)
	if not value.get("reason") is String: return false
	if value.reason=="unknown":
		return value.size()==4 and L._keys(value,["reason","origin_version","next_day","shipping_income"]) and not migration.is_empty() and migration.from_version==6 and migration.day==day and L._integer(value.get("origin_version"),6,6) and L._integer(value.get("next_day"),day,day) and value.has("shipping_income") and value.shipping_income==null
	if not value.has("shipping_income"): return false
	if value.shipping_income==null:
		if migration.is_empty() or migration.from_version!=7 or migration.day!=day: return false
	elif not L._integer(value.shipping_income): return false
	var report=value.duplicate(true); report.erase("shipping_income")
	if not Survival.valid_report(report,day,clock.max_hp,clock.max_stamina,Config.items(),Config.survival_items(),Config.HOME_POSITION): return false
	return value.shipping_income==null or int(report.money_before)-int(report.medical_fee)<=Economy.Rules.LIMIT-int(value.shipping_income)

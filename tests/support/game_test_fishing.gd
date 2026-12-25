extends RefCounted
## Test-only navigation helper. Real shared site and host gates; no grants/seed overrides.
const C=preload("res://runtime/game_config.gd")
static func prepare(s)->void:
 var site=C.fishing_sites().farm_pond;s.set_player_position(Vector2(site.position[0],site.position[1]))
static func start(s,args:Dictionary={})->Dictionary:
 prepare(s);return s.command("fish_start",args)

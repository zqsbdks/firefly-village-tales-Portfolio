extends SceneTree
## Portable local test build using the same installed engine, not another project checkout.
const OUT="res://build/clear_farm_art/"
var pack=PCKPacker.new()
var added={}
func add(path: String) -> void:
	if added.has(path): return
	var err=pack.add_file(path,path)
	if err!=OK: push_error("Pack failed: "+path); quit(1); return
	added[path]=true
func directory(path: String) -> void:
	for file in DirAccess.get_files_at(path):
		if file.ends_with(".gd") or file.ends_with(".gdshader") or file.ends_with(".json") or file.ends_with(".tscn") or file.ends_with(".tres"): add(path+"/"+file)
	for folder in DirAccess.get_directories_at(path):
		if not folder.begins_with("."): directory(path+"/"+folder)
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	ProjectSettings.set_setting("application/run/main_scene","res://clear_farm.tscn")
	# Only the packaged configuration changes. project.godot and the shared save name stay unchanged.
	var binary=OUT+"project.binary"
	var err=ProjectSettings.save_custom(binary)
	if err!=OK: push_error("Could not save build settings"); quit(1); return
	err=pack.pck_start(OUT+"清透农场_统一手绘版.pck")
	if err!=OK: push_error("Could not start PCK"); quit(1); return
	pack.add_file("res://project.binary",binary)
	for folder in ["core","runtime","config","ui/clear_farm","ui/components"]: directory("res://"+folder)
	add("res://clear_farm.tscn")
	var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://assets/clear_farm/standard_v1/catalog.json"))
	add("res://assets/clear_farm/standard_v1/catalog.json")
	for entry in catalog.assets.values():
		var cfg=ConfigFile.new()
		cfg.load(entry.path+".import")
		add(entry.path+".import")
		add(cfg.get_value("remap","path"))
	# A deterministic smoke driver is included but never runs on an ordinary launch.
	add("res://tools/build/smoke_clear_farm_build.gd")
	err=pack.flush()
	if err!=OK: push_error("Could not finish PCK"); quit(1); return
	print("PACKAGED ",added.size()," files")
	quit()

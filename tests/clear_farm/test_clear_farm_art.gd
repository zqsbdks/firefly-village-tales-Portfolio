extends SceneTree
const Catalog = preload("res://ui/clear_farm/asset_catalog.gd")
const Map = preload("res://runtime/clear_farm_map.gd")
var failures: Array[String] = []
var checks = 0
var rows = []
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok: failures.append(message); push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var catalog=Catalog.new()
	for id in catalog.assets:
		var entry=catalog.assets[id]
		var texture=catalog.texture(id)
		check(texture!=null,id+": valid imported texture")
		var img=Image.new()
		img.load_png_from_buffer(FileAccess.get_file_as_bytes(entry.path))
		check(img.get_size()==Vector2i(entry.pixels[0],entry.pixels[1]),id+": declared dimensions")
		check(catalog.world_size(id)*4.0==texture.get_size(),id+": native pixel density")
		var anchor=catalog.anchor(id)*4
		check(anchor.x>=0 and anchor.x<img.get_width() and anchor.y>=0 and anchor.y<img.get_height(),id+": anchor within canvas")
		var alpha_ok=true
		var empty=0
		for y in img.get_height():
			for x in img.get_width():
				var a=img.get_pixel(x,y).a
				if a==0: empty+=1
				if a!=0 and a!=1: alpha_ok=false
		# 2026-11-14 主管定：画风是手绘插画（美术标准 §2），带透明的图边缘允许半透明抗锯齿，只要求背景透明；地面材质仍要全不透明。
		check(empty>0 if entry.alpha else (alpha_ok and empty==0),id+": transparent background or opaque material")
		var import_config=ConfigFile.new()
		import_config.load(entry.path+".import")
		check(import_config.get_value("params","compress/mode")==0 and not import_config.get_value("params","mipmaps/generate"),id+": lossless/no mipmaps")
		rows.append({"id":id,"source_pixels":entry.pixels,"world_size":entry.native_world_size,"anchor_px":entry.anchor_px,"category":entry.category,"source":entry.source,"alpha_ok":alpha_ok,"transparent_pixels":empty})
	# 2026-11-09 作物换成新物品：每种作物五个阶段的图在 assets/items/crop_stages（美术编号 item:<key>，art_variants.gd 现生成登记）。
	var Items=preload("res://runtime/item_catalog.gd")
	for crop in preload("res://runtime/game_config.gd").crops():
		var record=Items.art_record(Items.content_id(crop))
		for stage in ["seed","seedling","half_mature","harvest","withered"]:
			var found=record.get("variants",[]).filter(func(v): return str(v.get("stage",""))==stage)
			check(found.size()==1 and ResourceLoader.exists(str(found[0].path)),"crop stage art exists: "+crop+"/"+stage)
	var farm=load("res://clear_farm.tscn").instantiate()
	farm.save_root="user://art_audit_"+str(Time.get_ticks_usec())+"/"
	root.add_child(farm)
	await process_frame
	check(farm.objects==Map.objects(),"art preserves authoritative obstacle layout")
	# 2026-11-11 虫子检查：捕虫点、诱虫灯上的虫原来只找“地图图”，新物品表的虫都没有，地图上一只都看不见；没有就用图标缩小画。
	var Life=preload("res://runtime/game_insect_life.gd")
	var missing=[]
	for id in Life.species():
		var meta=Life.metadata(id)
		if meta.get("ancient",false) or meta.get("acquisition_kind","")!="wild_capture": continue
		var shown=farm._insect_map_visual(str(meta.name))
		if shown[0].is_empty() or float(shown[1])*float(shown[0].display_size.x)>16.0: missing.append(str(meta.name))
	check(missing.is_empty(),"every wild insect can be drawn on the map, no bigger than a tile: "+str(missing))
	# 2026-11-11 第三版名单：100 种都有自己的手工骨架（assets/items/insect_parts_v3，由 tools/art/insect_v3/make_insect_v3_art.py 从拼虫目录同步），
	# 近景和斗虫都用它；每只都要搭得起来、部件图都在。
	var Rig=preload("res://ui/components/insect_rig.gd")
	var no_rig=[]
	for id in Life.species():
		var name=str(Life.metadata(id).name)
		var path=farm._own_rig(name)
		if path=="" or not path.begins_with("res://assets/items/insect_parts_v3/"): no_rig.append(name); continue
		var layout=JSON.parse_string(FileAccess.get_file_as_string(path))
		var parts_ok=layout is Dictionary and layout.get("parts") is Dictionary and layout.parts.values().all(func(p): return not p is Dictionary or not p.has("file") or ResourceLoader.exists(path.get_base_dir().path_join(str(p.file))))
		var rig=Rig.new(); rig.setup({"rig":path}); root.add_child(rig)
		if not parts_ok or rig.body_length()<=0.0: no_rig.append(name)
		rig.queue_free()
	check(no_rig.is_empty() and Life.species().size()==100,"all 100 v3 insects have their own hand-made rig with every part image: "+str(no_rig))
	var loaded_ids={}
	for prop in farm.farm_root.get_children()+farm.layer.get_children():
		if not prop.has_meta("asset_id"): continue
		var id=prop.get_meta("asset_id","")
		loaded_ids[id]=true
		# A seasonal picture registered in config/art_variants.json is the newer standard, not a legacy resource.
		var registered = farm._art_visual("scenery:"+id,{"usage":"map","season":farm._art_season()}).get("texture")==prop.texture
		# 2026-11-14 开局三种树换成野外能砍的树四季图（farm.gd 的 FARM_TREE_ART），锚点按图的不透明范围算，不再是旧素材表的锚点。
		var farm_tree:bool = farm.FARM_TREE_ART.has(id) and prop.texture.resource_path.begins_with("res://assets/map_world/")
		# 2026-11-15 开局的树苗换成野树的小苗图（farm.gd 的 _apply_farm_sapling_art）：就是登记表 scenery:world_wildtree_<树种>_sapling 当季那张，锚点同登记。
		if id=="sapling" and prop.has_meta("sapling_species"):
			var art_name=str(farm.Map.WILD_SPECIES[str(prop.get_meta("sapling_species"))].art)
			var shown=farm._art_visual("scenery:world_wildtree_%s_sapling" % art_name,{"usage":"map","season":farm._art_season()})
			farm_tree = not shown.is_empty() and shown.texture==prop.texture and prop.anchor==shown.anchor_px/4.0
			check(farm_tree,"farm sapling uses the registered wild sapling picture: "+art_name)
		check(farm_tree or (catalog.assets.has(id) and (prop.texture.resource_path.begins_with("res://assets/clear_farm/standard_v1/") or registered)),"no legacy prop resource: "+id)
		if prop.kind in ["pebble","rock","weeds"]:
			var used: Rect2i = farm.Ruler.bounds(prop.texture)
			check(prop.anchor*4.0==Vector2(used.position.x+used.size.x*0.5,used.end.y-1),"草石对准有效像素脚底 "+id)
		elif not farm_tree and not prop.has_meta("stump_species") and _ruler_model(farm,prop)!="":
			# 户外比例尺（9bdbd7802）：草丛、树枝、大障碍按型号框缩放，锚点对准有效像素脚底；缩后装进框、至少一边贴边
			var used: Rect2i = farm.Ruler.bounds(prop.texture)
			var target: Vector2 = farm.Ruler.frame_tiles(_ruler_model(farm,prop))
			var tol: float = float(farm.Ruler.TABLE.data.tolerance)
			var shown: Vector2 = Vector2(used.size)/4.0*float(prop.scale.x)
			check(prop.anchor*4.0==Vector2(used.position.x+used.size.x*0.5,used.end.y-1),"杂物对准有效像素脚底 "+id)
			check(is_equal_approx(prop.scale.x,prop.scale.y) and shown.x<=target.x*(1.0+tol)+0.01 and shown.y<=target.y*(1.0+tol)+0.01 and (shown.x>=target.x*(1.0-tol)-0.01 or shown.y>=target.y*(1.0-tol)-0.01),"杂物按比例尺型号缩放 %s %s 框 %s" % [id,str(shown),str(target)])
		elif not farm_tree and not prop.has_meta("stump_species"):
			check(prop.scale==Vector2.ONE and prop.anchor==catalog.anchor(id),"native parent/anchor: "+id)
		if prop.foliage!=null:
			check(prop.foliage.scale==Vector2.ONE/4.0 and prop.foliage.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"native foliage sampling: "+id)
	# 2026-11-05 起农场是图块版地图（旧农场的 landscape.gd、terrain_art.gd 删了），地图里的东西按地图格式画。
	for file in ["farm.gd","prop.gd"]:
		var source=FileAccess.get_file_as_string("res://ui/clear_farm/"+file)
		check(not source.contains("terrain_hd/") and not source.contains("assets/clear_farm/props.png") and not source.contains("assets/clear_farm/environment.png"),"no old artwork dependency: "+file)
	# The 2026-10-29 audit is acceptance evidence; ordinary runs must not rewrite it. Pass -- --write-audit to refresh it.
	if "--write-audit" in OS.get_cmdline_user_args():
		var output="res://reports/clear_farm_art_20261029/"
		DirAccess.make_dir_recursive_absolute(output)
		var report=FileAccess.open(output+"asset_audit.json",FileAccess.WRITE)
		report.store_string(JSON.stringify({"checks":checks,"failures":failures,"assets":rows,"scene_prop_ids":loaded_ids.keys(),"map_fingerprint":Map.fingerprint()},"\t"))
		report.close()
	farm.queue_free()
	await process_frame
	print("CLEAR FARM ART: %d assets, %d checks, %d failures" % [rows.size(),checks,failures.size()])
	quit(0 if failures.is_empty() else 1)

## 和 farm.gd 的 _scale_small_prop 同一张型号对照：小杂物用 small 框，大障碍按 config/outdoor_scale.json 的 obstacle_models。
func _ruler_model(farm, prop) -> String:
	if prop.texture == null: return ""
	match str(prop.kind):
		"rock","pebble","weeds","grass","tallgrass","pasture_grass","twig","driftwood": return "small"
		"nook_chest": return "nook_chest"
	return str(farm.Ruler.TABLE.data.obstacle_models.get(str(prop.kind),""))

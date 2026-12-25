extends RefCounted
## Pixel placeholder choreography. Rendering receives cached actual content art.
## Coordinates are relative to existing player; no scene, audio, time or input owner.
const ContentSprite=preload("res://ui/components/content_sprite.gd")
static func sample(frame: Dictionary) -> Dictionary:
	if not frame.get("visible",false): return {"visible":false}
	var t=clampf(float(frame.get("progress",0)),0,1); t=t*t*(3-2*t)
	var hand=Vector2(22,6); var waist=Vector2(11,18); var raised=Vector2(0,-48)
	var center=hand; var scale=1.0
	match str(frame.get("phase","")):
		"raise": center=hand.lerp(raised,t)
		"hold": center=raised
		"lower": center=raised.lerp(hand,t)
		"stash": center=hand.lerp(waist,t)
		"shrink": center=waist; scale=1-t
		_: return {"visible":false}
	return {"visible":true,"center":center,"scale":scale,"arm_target":center+Vector2(0,9) if frame.phase not in ["stash","shrink"] else center}
static func caption(frame: Dictionary) -> String:
	if not frame.get("visible",false): return ""
	var entry: Dictionary=frame.entry
	const Loc = preload("res://runtime/localization.gd")
	var label=(Loc.t("ui.acq.first_insect") if entry.kind=="insect" else Loc.t("ui.acq.first_item")) if entry.first else ""
	label+="%s ×%d" % [entry.name,int(entry.quantity)]
	label+=Loc.t("ui.acq.to_box") if entry.kind=="insect" else Loc.t("ui.acq.to_bag")
	label+=Loc.t("ui.acq.pending", {"count": int(frame.pending)-1}) if int(frame.pending)>1 else Loc.t("ui.acq.skip")
	return label
static func layout(frame: Dictionary, player: Vector2, transform: Transform2D, viewport: Rect2, safe_top: float, safe_bottom: float, font: Font) -> Dictionary:
	var pose=sample(frame)
	if not pose.visible: return pose
	var zoom=maxf(0.1,transform.get_scale().x)
	var text=caption(frame)
	var text_width=minf(360.0,maxf(80.0,viewport.size.x-24.0))
	# Measure the same quantized world font/line width used by the draw call.
	# CENTER alignment needs a background covering that whole width, not just
	# the shorter intrinsic line width (which shifted text ~55px outside it).
	var font_size=maxi(1,roundi(18.0/zoom))
	var size=font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,text_width/zoom,font_size)*zoom
	size.x=text_width
	var held_center=player+pose.center
	var center=held_center
	# Keep the first overhead icon visible below HUD at the north edge, without
	# moving the authoritative actor. Arms/connector still point back to player.
	if frame.phase in ["raise","hold","lower"]:
		var screen=transform*center
		# Keep the full measured caption above the block, not just inside HUD:
		# a fixed70px margin let the caption background obscure the icon.
		var safe_item_top=safe_top+5+size.y+30
		var safe=Vector2(clampf(screen.x,20,viewport.size.x-20),clampf(screen.y,safe_item_top,maxf(safe_item_top,safe_bottom-20)))
		center=transform.affine_inverse()*safe
	var displaced=center.distance_to(held_center)>.5/zoom
	var screen_center=transform*center
	var origin=Vector2(clampf(screen_center.x-size.x*.5,12,maxf(12,viewport.size.x-size.x-12)),clampf(screen_center.y-30-size.y,safe_top+5,maxf(safe_top+5,safe_bottom-size.y-5)))
	return {"visible":true,"center":center,"scale":pose.scale,"pixel_scale":1.7/zoom,"arm_target":held_center+(Vector2(0,9/zoom) if frame.phase in ["raise","hold","lower"] else Vector2.ZERO),"held_center":held_center,"displaced":displaced,"caption":text,"caption_origin":transform.affine_inverse()*origin,"caption_width":text_width/zoom,"caption_size":size/zoom,"font_size":font_size,"caption_screen_rect":Rect2(origin,size),"zoom":zoom}
static func draw(canvas: CanvasItem, frame: Dictionary, data: Dictionary, player: Vector2, visual: Dictionary, font: Font) -> void:
	if not data.get("visible",false): return
	# A HUD-displaced preview is visibly linked to the real pose, never a giant
	# stretched arm or an unexplained stationary icon in a screen corner.
	if data.get("displaced",false):
		canvas.draw_line(data.held_center,data.center,Color("d9e4c680"),1.2/float(data.zoom),false)
	var skin=Color("dfb088"); var outline=Color("4c3d36")
	var left=player+Vector2(-11,8); var right=player+Vector2(11,8)
	var reach: Vector2=data.arm_target
	# Chunky straight placeholder arms deliberately stay separate from art assets.
	for shoulder in [left,right]:
		var target=reach+Vector2(-6 if shoulder==left else 6,0)
		canvas.draw_line(shoulder.round(),target.round(),outline,6.0,false)
		canvas.draw_line(shoulder.round(),target.round(),skin,4.0,false)
	var scale=float(data.pixel_scale)*float(data.scale)
	if visual.is_empty(): canvas.draw_rect(Rect2(data.center-Vector2(8,8)*scale,Vector2(16,16)*scale),Color("d7bd76"))
	else: ContentSprite.draw_visual(canvas,data.center+Vector2(0,8*scale),visual,scale)
	var padding=Vector2(5,4)/float(data.zoom)
	canvas.draw_rect(Rect2(data.caption_origin-padding,data.caption_size+padding*2),Color("23312fe8"))
	canvas.draw_multiline_string(font,data.caption_origin+Vector2(0,data.font_size),data.caption,HORIZONTAL_ALIGNMENT_CENTER,data.caption_width,data.font_size,-1,Color("ffe8a6") if frame.entry.first else Color("f2f4e6"))

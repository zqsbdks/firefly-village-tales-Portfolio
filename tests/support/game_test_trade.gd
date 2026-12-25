extends RefCounted
## Test-only convenience. Resolves source offers and walks/waits to real host gates.
## Does NOT rewrite production APIs, grant money/items, bypass gates, or fake time.
const Fish=preload("res://tests/support/game_test_fishing.gd")
const Catch=preload("res://tests/support/game_test_insects.gd")
const Config=preload("res://runtime/game_config.gd")
const Economy=preload("res://runtime/game_economy.gd")
static func offer(id: String,shop: String="") -> Dictionary:
	for entry in Economy.offers():
		if entry.item==id and (shop=="" and entry.shop!="saturday_market" or entry.shop==shop): return entry
	return {}
static func prepare(s,action: String,args: Dictionary) -> Dictionary:
	var request=args.duplicate(true);var shop=""
	if action=="fish_start":Fish.prepare(s)
	if action=="buy" and request.has("item_id"):
		var entry=offer(request.item_id)
		if entry.is_empty(): return {"ok":false,"error":"test_source_offer_missing"}
		request.erase("item_id"); request.erase("quality");request["offer_id"]=entry.reference_id;shop=entry.shop
	elif action=="sell":
		shop=request.get("shop_id","")
		if shop=="":
			var category=Economy.item_metadata(request.get("item_id","")).get("category","")
			shop="suhe_ranch" if category=="animal_product" else "laozhou_fishing" if category=="fish" else "mira_grocery"
			request["shop_id"]=shop
	elif action=="ship":shop="shipping_bin"
	elif action=="animal_buy":shop="suhe_ranch"
	if shop!="":
		var site=Config.interaction_sites()[shop];s.set_player_position(Vector2(site.position[0],site.position[1]))
		if shop!="shipping_bin":
			var opening=int(Economy.shops()[shop].open);var minute=int(s.view().minute)
			if minute<opening:
				var advanced=s.advance_time(float(opening-minute))
				if not advanced.ok:return advanced
	return {"ok":true,"args":request}
static func command(s,action: String,args: Dictionary) -> Dictionary:
	if action=="capture" and args.is_empty(): return Catch.capture(s)
	var prepared=prepare(s,action,args)
	return s.command(action,prepared.args) if prepared.ok else prepared

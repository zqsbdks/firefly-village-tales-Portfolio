extends RefCounted
## Test travel/time setup uses real host actions; never grants money or inventory.
static func prepare(session: RefCounted, shop_id: String) -> Dictionary:
	for merchant in session.view().get("merchants",[]):
		if merchant.id!=shop_id or merchant.position==null: continue
		session.set_player_position(Vector2(merchant.position[0],merchant.position[1]))
		var minute=float(session.view().minute)
		if minute<float(merchant.open_minute):
			var advanced: Dictionary=session.advance_time(float(merchant.open_minute)-minute)
			if not advanced.get("ok",false): return advanced
		return {"ok":true,"position":Vector2(merchant.position[0],merchant.position[1])}
	return {"ok":false,"error":"fixture_shop_not_found"}
static func offer(session: RefCounted, item_id: String, shop_id: String = "") -> Dictionary:
	for merchant in session.view().get("merchants",[]):
		if not shop_id.is_empty() and merchant.id!=shop_id: continue
		for entry in merchant.offers:
			if entry.item_id==item_id: return {"shop_id":merchant.id,"offer_id":entry.offer_id}
	return {}
static func buy(session: RefCounted, item_id: String, quantity: int = 1) -> Dictionary:
	var selected=offer(session,item_id)
	if selected.is_empty(): return {"ok":false,"error":"fixture_offer_not_found"}
	var prepared=prepare(session,selected.shop_id)
	if not prepared.ok: return prepared
	return session.command("buy",{"offer_id":selected.offer_id,"quantity":quantity})
static func world_shop(world: Node, shop_id: String) -> Dictionary:
	var result=prepare(world.session,shop_id)
	if result.get("ok",false): world.player_position=result.position; world.refresh()
	return result

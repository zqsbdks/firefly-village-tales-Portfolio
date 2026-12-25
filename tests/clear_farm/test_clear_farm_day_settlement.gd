extends "res://tests/clear_farm/test_clear_farm_cooking.gd"
## 睡前结算（用户 2026-11-02 取消绘日记，参考星露谷）：出货明细按类别分组，另记当天其他收入与花费。

func test_day_settlement() -> void:
	var s=new_session()
	ingredients(s,{"turnip":3,"fish":3},500)
	at_site(s,"shipping_bin")
	run(s,"ship",{"item_id":"turnip","quantity":3}); run(s,"ship",{"item_id":"fish","quantity":2})
	until(s,540); at_site(s,"laozhou_fishing")
	run(s,"sell",{"shop_id":"laozhou_fishing","item_id":"fish","quality":0,"quantity":1})
	var offer=""
	for merchant in s.view().merchants:
		if merchant.id=="laozhou_fishing" and not merchant.offers.is_empty(): offer=str(merchant.offers[0].offer_id)
	run(s,"buy",{"offer_id":offer,"quantity":1})
	var tally=s._snapshot().get("day_money",{})
	check(int(tally.get("earned",0))>0 and int(tally.get("spent",0))>0,"today's other income and spending are tallied")
	home(s); run(s,"sleep")
	var report=s.view().last_day_end
	check(report.shipped.size()==2 and int(report.earned)==int(tally.earned) and int(report.spent)==int(tally.spent),"the settlement keeps today's shipments and money")
	check(report.shipped.any(func(l): return l.item_id=="turnip" and l.group=="种田") and report.shipped.any(func(l): return l.item_id=="fish" and l.group=="钓鱼"),"shipments are grouped by kind")
	var total=0
	for line in report.shipped: total+=int(line.value)
	check(total==int(report.shipping_income) and total>0,"shipment lines add up to the shipping income")
	check(not s._snapshot().has("day_money"),"the tally starts over each day")
	var file=temp_root+"/settlement.json"
	var loaded=Session.new(); loaded.configure_map("clear_farm")
	check(s.save_game(file).ok and loaded.load_game(file).ok and loaded.view().last_day_end.shipped.size()==2,"the settlement survives a reload")
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(file)); var root=JSON.parse_string(envelope.payload)
	root.state.domains.game["day_money"]={"day":1,"earned":5,"spent":0}
	envelope.payload=JSON.stringify(root); envelope.checksum=envelope.payload.sha256_text()
	write_text(file,JSON.stringify(envelope))
	var stale=Session.new(); stale.configure_map("clear_farm")
	check(stale.load_game(file).get("error","")=="invalid_day_money","a stale day tally is rejected")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_root))
	test_day_settlement()
	print("Clear farm day settlement: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

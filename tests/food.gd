extends SceneTree

const Village = preload("res://game/village.gd")
const Main = preload("res://ui/main.gd")
var checks = 0
var failures = 0


func _initialize():
	call_deferred("run")


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func build(g, b, plot):
	if g.Buildings.is_random(b):
		g.cards.grant_random(b)
	return g.cards.craft(g, b) and g.cards.play(g, g.cards.BUILDING, plot)


func setup(g):
	g.stock["木材"] = 60
	g.stock["木板"] = 30
	g.stock["石砖"] = 30
	g.stock["熟食"] = 60
	g.cards.play(g, g.terrain.find("松树林"), 0)
	check(build(g, "伐木场", 8), "logging")
	g.move_unit(0, 8)


func test_maps():
	var seen = {}
	for n in 100:
		var g = Village.new(n, true)
		check(g.terrain.size() == 8 and g.cards.resource_deck.size() == 24, "finite deck")
		check("松树林" in g.terrain and "岩石群" in g.terrain and ("野果丛" in g.terrain or "肥沃土地" in g.terrain), "opening staples")
		check(g.terrain.any(func(t): return t in g.Terrain.FOOD_SITES), "at least one new opening food site")
		for land in g.Terrain.FOOD_SITES:
			check(g.cards.resource_deck.any(func(c): return c.name == land), "finite reserve includes " + land)
			if land in g.terrain:
				seen[land] = true
		check(g.trade.deck.size() == 12 and ("山珍商" in g.trade.route.slice(0,3) or "粮点商" in g.trade.route.slice(0,3)), "new random market and food merchant")
	check(seen.size() == 4, "all expanded landscapes")
	# Extract from each new site, check depletion and replacement against preview.
	for land in Village.Terrain.FOOD_SITES:
		var g = Village.new(164, true)
		g.terrain[0] = land
		g.cards.hand.clear()
		g.cards.deal(g)
		g.cards.play(g, 0, 0)
		var b = g.Terrain.SITES[land].options[0]
		check(build(g, b, 8), "new basic building " + b)
		g.move_unit(0, 8)
		var resource = g.cards.source_card(0)
		resource.remaining = 1
		var preview = g.simulate()
		var product = g.Recipes.BOOK[g.production.plans[8].order[0]].product
		check(preview.outputs[0][product] == 1 and resource.remaining == 1, "preview truncates resource stock")
		check(g.end_turn() and resource.remaining == 0 and g.cards.discard_pile.size() == 1 and g.cards.sources[0] == -1, "resource exhausted and replaced")


func test_variants():
	var g = Village.new(164, true)
	setup(g)
	var p = g.production
	check(build(g, "腌制坊", 9), "random preserve workshop")
	g.move_unit(1, 9)
	p.pin(9, "坛腌")
	g.stock["兽肉"] = 3
	g.stock["鱼"] = 3
	g.stock["蘑菇"] = 4
	g.stock["盐"] = 2
	g.stock["陶器"] = 1
	g.stock["木桶"] = 1
	var preview = g.simulate()
	check(preview.details[9].cost == {"盐":1, "兽肉":3, "陶器":1}, "default grouped cost")
	p.plans[9].preferred["坛腌"] = ["鱼", "木桶"]
	preview = g.simulate()
	check(preview.details[9].cost == {"盐":1, "鱼":3, "木桶":1}, "preferred route")
	p.reserve["鱼"] = 3
	p.reserve["木桶"] = 1
	preview = g.simulate()
	check(preview.details[9].cost == {"盐":1,"兽肉":3,"陶器":1}, "fallback respects reserve")
	var before = g.stock.duplicate()
	check(g.simulate() == preview and g.stock == before, "preview pure")
	check(g.end_turn() and g.stock == preview.stock and g.stock["鱼"] == 3 and g.stock["腌货"] > 0, "actual stock equals preview")
	g.stock["兽肉"] = 2
	g.stock["鱼"] = 2
	g.stock["蘑菇"] = 3
	g.stock["盐"] = 2
	g.stock["陶器"] = 1
	check(not g.simulate().details[9].key, "group cannot mix insufficient materials")
	check(g.Recipes.variants("陈年米酒").has({"粮食":3,"陶器":1}), "existing brew accepts pottery")


func test_pipeline():
	var g = Village.new(164, true)
	setup(g)
	check(build(g,"磨坊",9) and build(g,"糕饼坊",10), "grain pipeline buildings")
	g.move_unit(1,9)
	g.move_unit(2,10)
	g.stock["粮食"] = 15
	g.stock["野果"] = 3
	g.production.pin(9,"磨粉")
	g.production.pin(10,"精制糕点")
	var kind = g.kinds[1]
	g.morale.supply[kind] = true
	var preview = g.simulate()
	check(preview.details[9].amount >= 3 and preview.details[10].cost["面粉"] == 2, "new intermediate used same turn")
	check(g.morale.PREMIUM[kind] == "糕点" and preview.morale.spent.get("糕点",0) == 1, "premium morale consumes new food")
	var group = preview.morale.groups.filter(func(row): return row.kind == kind)[0]
	check(group.preference == 16 and group.premium == 1, "advanced food higher morale benefit")
	check(g.end_turn() and g.stock == preview.stock, "pipeline with consumption pure")
	# Buy from one of the new merchants, never directly resell for profit.
	var m = g.trade
	g.stock["铜钱"] = 100
	for t in 20:
		if m.present(g) and "盐" in m.goods:
			check(m.exchange(g,"盐",1,true), "purchase new ingredient")
			check(m.price("盐",true) > m.price("盐",false), "no resale arbitrage")
			break
		g.end_turn()
	check(g.stock["盐"] == 1, "food merchant accessible")


func test_ui():
	var ui = Main.new()
	root.add_child(ui)
	ui.game = Village.new(164,true)
	var g = ui.game
	setup(g)
	check(build(g,"腌制坊",9), "preserve for UI")
	ui.show_panel("production",9)
	ui.queue_redraw()
	await process_frame
	await process_frame
	var action = ["ingredient_open","坛腌"]
	check(ui.panel.controls.has(action), "alternative recipe control")
	ui.panel.click(ui,ui.panel.controls[action].get_center())
	check(ui.dialog == "ingredients", "ingredient panel")
	ui.queue_redraw()
	await process_frame
	await process_frame
	action = ["ingredient_pick",0,"鱼"]
	check(ui.panel.controls.has(action), "ingredient choice visible")
	ui.panel.click(ui,ui.panel.controls[action].get_center())
	check(g.production.plans[9].preferred["坛腌"][0] == "鱼", "ingredient UI applies preference")
	ui.dismiss()
	ui.click(ui.FOOD_ENTRY.get_center())
	ui.queue_redraw()
	await process_frame
	await process_frame
	check(ui.panel.food_page and ui.panel.controls.has(["reserve","腌货",1]), "food stock page controls")
	ui.dismiss()
	ui.open_build(10,2)
	check(ui.choices.size() == 12 and ui.catalog.page == 0, "random building list expands")
	ui.click(ui.catalog.NEXT.get_center())
	check(ui.catalog.page == 1, "second page reachable")
	ui.dismiss()
	ui.market.open(ui)
	ui.market.execute(ui,["side",false])
	ui.market.execute(ui,["goods_page",1])
	ui.queue_redraw()
	await process_frame
	await process_frame
	check(ui.market.goods_page == 1 and ui.market.controls.has(["item","腌货"]), "additional goods market page")
	ui.queue_free()


func run():
	test_maps()
	test_variants()
	test_pipeline()
	await test_ui()
	print("Food expansion: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

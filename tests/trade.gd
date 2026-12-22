extends SceneTree

const Village = preload("res://game/village.gd")
const Trade = preload("res://game/trade.gd")
const Main = preload("res://ui/main.gd")
var checks = 0
var failures = 0


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize():
	call_deferred("run")


func snapshot(g):
	var m = g.trade
	return [g.stock, m.money, m.goods, m.offers, m.sold, m.purchased_count, g.cards.random_cards, m.arrival, m.merchant,
		g.turns, g.alert.value, g.buildings, g.slots, g.tiers, g.invested, g.production.plans].duplicate(true)


func test_visits():
	var seen = {}
	for n in 40:
		var g = Village.new(n)
		var m = g.trade
		var same = Village.new(n).trade
		check(m.deck == same.deck and m.route == same.route, "seeded visits")
		check(m.offers[0] in ["锯木坊", "石匠坊"] and g.stock["铜钱"] == 8, "affordable start")
		var original = snapshot(g)
		check(not g.end_turn() and snapshot(g) == original, "idle month preserves visit")
		g.move_unit(0, g.buildings.find("伐木场"))
		var plans = {}
		var forecast = []
		for t in 16:
			check(m.present(g) == (t % 3 == 0), "first month only")
			if t % 3 == 0:
				seen[m.merchant] = true
				check(m.offers.size() == 3 and m.money == 32 and m.goods.size() == 5, "new stock")
				check(m.merchant == same.route[(t / 3) % 5], "route across years")
				if t:
					check(forecast == [m.merchant, m.goods, m.offers], "preview honored")
				for b in m.offers:
					plans[b] = true
				if t == 6:
					check(plans.size() == 9, "first three visits show all nine cards")
			else:
				var before = snapshot(g)
				check(not m.exchange(g, "木材", 1, false), "absent seller")
				check(not m.exchange(g, m.goods.keys()[0], 1, true), "absent buyer")
				check(not m.buy_card(g, m.offers[0]) and before == snapshot(g), "absent plan")
				forecast = [m.merchant, m.goods, m.offers].duplicate(true)
			check(g.end_turn(), "advance to next visit")
	check(seen.size() == 5, "all merchants appear")


func test_economy():
	var offered = {}
	for n in 5:
		var g = Village.new(35)
		var m = g.trade
		g.move_unit(0, g.buildings.find("伐木场"))
		for t in 3 * n:
			g.end_turn()
		for key in Trade.VALUE:
			var bonus = int(key in Trade.MERCHANTS[m.merchant].wants)
			check(m.price(key, false) == Trade.VALUE[key] + bonus, "preferred price")
			check(m.price(key, true) > Trade.VALUE[key] + 1, "no direct resale profit")
		g.stock["铜钱"] = 500
		for key in m.goods:
			offered[key] = true
			var qty = m.goods[key]
			var money = g.stock["铜钱"]
			var stock = g.stock[key]
			var cost = qty * m.price(key, true)
			var before = snapshot(g)
			check(not m.exchange(g, key, qty + 1, true) and snapshot(g) == before, "reject excess quantity")
			check(m.exchange(g, key, qty, true), "buy entire stock")
			check(m.goods[key] == 0 and g.stock[key] == stock + qty and g.stock["铜钱"] == money - cost, "goods transfer")
			check(g.stock["铜钱"] + m.money == 532 and not m.exchange(g, key, 1, true), "cash conserved and sold out")
	check(offered.size() == 14, "all ordinary goods can be bought")
	var g = Village.new(42)
	var m = g.trade
	var before = snapshot(g)
	for key in ["铜钱", "法宝"]:
		check(not m.exchange(g, key, 1, false) and not m.exchange(g, key, 1, true), "protected " + key)
	check(not m.exchange(g, "木材", 1, "卖"), "invalid direction")
	check(not Village.new(42).trade.exchange(g, "木材", 1, false), "reject stale shop")
	for qty in [0, -1, 1.5, 100000000000]:
		check(not m.exchange(g, "木材", qty, false), "reject invalid quantity")
	check(snapshot(g) == before, "invalid requests atomic")
	var wanted = Trade.MERCHANTS[m.merchant].wants[0]
	g.stock[wanted] = 50
	g.production.reserve[wanted] = 48
	check(m.maximum(g, wanted, false) == 2 and not m.exchange(g, wanted, 3, false), "reserve")
	check(m.exchange(g, wanted, 2, false) and g.stock[wanted] == 48, "sell down to reserve")
	check(g.stock["铜钱"] == 8 + 2 * (Trade.VALUE[wanted] + 1), "premium receipt")
	g.production.reserve[wanted] = 0
	var max_sale = m.maximum(g, wanted, false)
	check(not m.exchange(g, wanted, max_sale + 1, false), "merchant cannot overspend")
	check(m.exchange(g, wanted, max_sale, false) and m.money >= 0, "finite purse")
	check(m.maximum(g, wanted, false) == 0 and g.stock["铜钱"] + m.money == 40, "stop at budget")
	g.stock["铜钱"] = 0
	before = snapshot(g)
	check(not m.exchange(g, m.goods.keys()[0], 1, true) and snapshot(g) == before, "village cannot overspend")
	check(g.turns == 0 and g.alert.value == 0, "trade is free of time and alert")


func test_random_cards():
	var g = Village.new(37)
	var m = g.trade
	for key in ["木材", "石砖", "木板"]:
		g.stock[key] = 60
	var before = snapshot(g)
	for b in Trade.CARD_PRICES:
		var i = g.row_start(g.Buildings.region(b)) + 2
		check(not g.build(i, b) and not g.build(13, b), "card required for construction and conversion " + b)
		if b not in m.offers or Trade.CARD_PRICES[b] > 8:
			check(not m.buy_card(g, b), "unavailable or unaffordable")
	check(not m.buy_card(g, "简易厨房") and snapshot(g) == before, "locked operations atomic")
	var plan = m.offers[0]
	var offerings = m.offers.duplicate()
	check(m.buy_card(g, plan) and g.cards.random_count(plan) == 1 and g.stock["铜钱"] == 0, "buy a single card")
	check(m.money == 40 and m.offers == offerings and g.alert.value == 0 and g.turns == 0, "fixed offer slots")
	g.stock["铜钱"] = 200
	check(not m.buy_card(g, plan) and g.stock["铜钱"] == 200, "one copy per visit")
	check(g.build(14, plan) and g.cards.random_count(plan) == 0 and g.stock["木材"] == 56, "construction consumes card and materials")
	check(not g.build(13, plan) and g.buildings[13] == "简易厨房", "no permanent unlock")
	check(g.demolish(14) and not g.cards.random_count(plan), "demolition does not return a consumed card")
	g.move_unit(0, g.buildings.find("伐木场"))
	for t in 9:
		check(g.end_turn(), "advance to repeat visit")
	check(m.available_card(plan) and m.buy_card(g, plan) and g.cards.random_count(plan) == 1, "same building card can be bought on later visit")
	check(g.build(13, plan) and not g.cards.random_count(plan), "conversion also consumes card")
	for end in ["win", "defeat"]:
		g = Village.new(37)
		if end == "win":
			g.orders.completed.resize(g.orders.goal)
		else:
			g.alert.record("季度", 100, 0)
			g.move_unit(0, g.buildings.find("伐木场"))
			for t in 3:
				g.end_turn()
		before = snapshot(g)
		m = g.trade
		check(g.locked() and not m.present(g), "market closes at " + end)
		check(not m.exchange(g, "木材", 1, false) and not m.buy_card(g, m.offers[0]) and snapshot(g) == before, "locked trade")


func repaint(ui):
	ui.queue_redraw()
	await process_frame
	await process_frame


func press(ui, action):
	var controls = ui.market.controls
	check(controls.has(action), "market control " + str(action))
	if controls.has(action):
		ui.click(controls[action].get_center())
	await repaint(ui)


func test_ui():
	var ui = Main.new()
	ui.game = Village.new(42)
	root.add_child(ui)
	var g = ui.game
	var m = g.trade
	var plan = m.offers[0]
	ui.click(ui.tile(14).get_center())
	ui.click(ui.catalog.tab_rect(2).get_center())
	await repaint(ui)
	ui.click(ui.choice_rect(ui.choices.find(plan)).get_center())
	await repaint(ui)
	check(ui.dialog == "trade" and ui.market.focus_card == plan, "locked tile opens shop")
	await press(ui, ["card", plan])
	check(g.cards.random_count(plan) == 1 and not ui.market.controls.has(["card", plan]), "plan purchase UI")
	await press(ui, ["close"])
	check(ui.dialog == "build" and ui.plot == 14, "return to same tile")
	g.stock["木材"] = 10
	ui.click(ui.choice_rect(ui.choices.find(plan)).get_center())
	check(g.buildings[14] == plan and g.stock["木材"] == 6, "separate construction")
	ui.click(ui.market.ENTRY.get_center())
	await repaint(ui)
	check(ui.dialog == "trade" and not ui.market.controls.has(["exchange"]), "zero balance")
	await press(ui, ["side", false])
	await press(ui, ["item", "木材"])
	await press(ui, ["max"])
	check(ui.market.quantity == 6, "maximum quantity")
	await press(ui, ["qty", -1])
	await press(ui, ["exchange"])
	check(g.stock["木材"] == 1 and g.stock["铜钱"] == 5 * m.price("木材", false), "sell UI")
	await press(ui, ["side", true])
	await press(ui, ["item", "木材"])
	var initial = m.goods["木材"]
	await press(ui, ["exchange"])
	await press(ui, ["close"])
	ui.click(ui.market.ENTRY.get_center())
	await repaint(ui)
	check(m.goods["木材"] == initial - 1 and g.stock["木材"] == 2, "buy and reopen without refresh")
	await press(ui, ["wanted", Trade.MERCHANTS[m.merchant].wants[0]])
	check(not ui.market.buying, "wanted shortcut")
	await press(ui, ["close"])
	g.move_unit(0, g.buildings.find("伐木场"))
	ui.click(ui.END_TURN.get_center())
	ui.click(ui.market.ENTRY.get_center())
	await repaint(ui)
	check(not m.present(g) and not ui.market.controls.has(["exchange"]), "preview only after departure")
	await press(ui, ["close"])
	ui.restart_game()
	check(ui.game.cards.random_total() == 0 and ui.game.stock["铜钱"] == 8 and ui.game.trade.present(ui.game), "reset market")
	ui.queue_free()
	await process_frame


func run():
	test_visits()
	test_economy()
	test_random_cards()
	await test_ui()
	print("Trade checks: ", checks, ", failures: ", failures)
	quit(1 if failures else 0)

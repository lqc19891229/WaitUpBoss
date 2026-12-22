extends SceneTree

const Fixture = preload("res://tests/fixture.gd")
const Main = preload("res://ui/main.gd")
var failures = 0
var checks = 0


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize():
	call_deferred("run")


func supplied():
	var g = Fixture.village()
	for k in g.stock:
		g.stock[k] = 100
	return g


func test_sources():
	var g = Fixture.village()
	var a = g.alert
	check(a.value == 0 and a.stage() == 0, "opening is free")
	check(not g.upgrade(0) and not g.build(14, "酿酒坊") and not g.end_turn(), "no resources")
	check(a.value == 0 and not g.hide_aura(0), "no failed action charge")
	g = supplied()
	a = g.alert
	check(g.build(14, "简易厨房") and a.value == 1, "new plot")
	check(g.build(14, "酿酒坊") and g.move_building(14, 15) and a.value == 1, "convert and move")
	check(g.upgrade(15) and a.value == 2, "tier 2")
	check(g.upgrade(15) and a.value == 4, "tier 3")
	check(not g.upgrade(15) and g.demolish(15) and a.value == 4, "no refund")
	check(g.build(8, "招妖幡") and a.value == 5, "banner")
	var kind = g.offer(8)[0]
	check(a.value == 5 and g.recruit(8, kind) and a.value == 6, "recruit, not offer")
	for expected in [10, 14, 19, 27]:
		check(Fixture.complete(g), "claim")
		check(a.value == expected, "order and actual arrivals")
	check(g.waiting.size() == 3 and a.totals["入村"] == 2, "waiting outside")
	check(g.build(9, "简陋住房") and a.value == 30 and g.waiting.size() == 1, "new beds and arrivals")
	check(not g.build(9, "招妖幡") and a.value == 30, "failed housing rollback")
	check(g.upgrade(9) and a.value == 32 and not g.waiting, "last arrival")
	check(Fixture.complete(g), "claim")
	check(g.won() and a.value == 32 and a.totals["任务"] == 20, "fifth order wins")
	for n in [0, 19, 20, 39, 40, 59, 60, 79, 80, 99, 100]:
		var state = g.Alert.new()
		state.record("季度", n, 0)
		check(state.stage() == n / 20 and state.besieged() == (n == 100), "threshold %d" % n)


func test_hide():
	var g = supplied()
	g.move_unit(0, 0)
	for i in 12:
		var before = g.alert.value
		var gain = 2 if i % 3 == 2 else 0
		check(g.simulate().alert_gain == gain and before == g.alert.value, "forecast only")
		check(g.end_turn() and g.alert.value == before + gain, "quarter gain")
		if i == 10:
			g.stock["灵草"] = 2
			var stock = g.stock.duplicate()
			check(not g.hide_aura(0) and stock == g.stock and g.alert.hidden_year == 0, "no partial charge")
			g.stock["灵草"] = 3
			check(g.hide_aura(0) and g.alert.value == 1 and g.stock["药品"] == 97 and g.stock["灵草"] == 0, "December concealment")
			check(not g.hide_aura(1) and g.stock["铜钱"] == 100 and g.turns == 11, "shared annual limit")
	check(g.alert.value == 3 and g.hide_aura(1) and g.stock["铜钱"] == 94, "January alternative")
	check(g.alert.value == 0 and g.alert.totals["隐匿"] == -8, "clamp and ledger")


func test_time_pressure():
	var g = Fixture.village()
	g.move_unit(0, 0)
	for month in 153:
		check(g.end_turn(), "natural clock")
		if month == 148:
			check(g.alert.value == 98 and not g.alert.besieged(), "before 50th quarter")
		if month == 149:
			check(g.alert.left(g.turns) == 3, "50th quarter")
	check(g.lost() and g.turns == 153 and g.alert.totals["季度"] == 100, "natural defeat")
	check(not g.simulate().possible and g.simulate().stock == g.stock, "no production after defeat")


func test_siege():
	var g = supplied()
	g.turns = 2
	g.alert.record("季度", 99, 2)
	check(not g.end_turn() and g.alert.value == 99, "idle quarter end")
	g.move_unit(0, 0)
	check(g.simulate().alert_gain == 1 and g.end_turn(), "capped quarter gain")
	check(g.alert.value == 100 and g.alert.left(g.turns) == 3 and not g.lost(), "three full months")
	check(g.build(14, "锯木坊") and g.upgrade(14) and not g.hide_aura(0), "no reset or concealment")
	g.move_unit(0, -1)
	check(not g.end_turn() and g.alert.left(g.turns) == 3, "idle month freezes deadline")
	g.move_unit(0, 0)
	for left in [2, 1, 0]:
		check(g.end_turn() and g.alert.left(g.turns) == left, "one month per settlement")
		check(g.lost() == (left == 0), "loss on third settlement only")
	var stock = g.stock.duplicate()
	check(not g.orders.claim(g), "loss locks orders")
	g.move_unit(0, -1)
	check(g.slots[0] == 0 and not g.end_turn() and not g.move_building(14, 15), "loss locks board")
	check(not g.demolish(14) and not g.upgrade(14) and not g.build(15, "简易厨房") and g.stock == stock, "loss locks purchases")
	check(g.calendar().month == 6 and not g.won(), "loss month")
	g = supplied()
	g.alert.record("新建", 99, 0)
	check(g.build(14, "简易厨房") and g.alert.left(0) == 3, "construction can trigger siege")
	Fixture.complete(g)
	check(g.alert.deadline == 3 and g.alert.value == 100, "unlock cannot extend siege")
	for i in 4:
		check(Fixture.complete(g), "claim")
	check(g.won() and not g.lost() and not g.end_turn(), "rescue during siege")


func run():
	test_sources()
	test_hide()
	test_time_pressure()
	test_siege()
	var ui = Main.new()
	root.add_child(ui)
	var g = supplied()
	ui.game = g
	g.alert.record("季度", 10, 0)
	g.production.reserve["药品"] = 100
	ui.click(ui.watch.BADGE.get_center())
	await process_frame
	await process_frame
	check(ui.dialog == "alert", "open alert")
	ui.click(ui.watch.METHODS[0].get_center())
	check(ui.dialog == "spend", "confirm reserve")
	ui.click(ui.CANCEL.get_center())
	check(g.alert.hidden_year == 0 and g.stock["药品"] == 100, "cancel concealment")
	ui.click(ui.watch.BADGE.get_center())
	ui.click(ui.watch.METHODS[0].get_center())
	ui.click(ui.CONFIRM.get_center())
	check(g.alert.value == 5 and g.stock["药品"] == 97, "confirmed concealment")
	g.alert.record("新建", 95, 0)
	g.move_unit(0, 0)
	for i in 3:
		ui.click(ui.END_TURN.get_center())
	check(ui.dialog == "last_month" and g.turns == 2, "loss warning before spending last month")
	ui.click(ui.CANCEL.get_center())
	check(g.turns == 2 and not g.lost(), "return to adjustments")
	ui.click(ui.END_TURN.get_center())
	ui.click(ui.CONFIRM.get_center())
	ui.queue_redraw()
	await process_frame
	check(ui.dialog == "defeat" and g.lost(), "defeat panel")
	ui.click(ui.CONFIRM.get_center())
	check(ui.game.turns == 0 and ui.game.alert.value == 0 and not ui.game.locked(), "new village")
	g = supplied()
	ui.game = g
	Fixture.final_order(g)
	g.orders.progress = {"熟食": 60, "木板": 8}
	check(g.build(14, "锯木坊"), "final sawmill")
	g.move_unit(3, 14)
	g.alert.record("季度", 100, 0)
	for i in 3:
		ui.click(ui.END_TURN.get_center())
	check(g.deadline_reached() and not g.finished() and g.orders.ready(g), "third batch usable")
	ui.click(ui.END_TURN.get_center())
	check(g.turns == 3 and not ui.dialog, "no fourth month")
	ui.click(ui.orders_panel.ENTRY.get_center())
	ui.click(ui.orders_panel.card(0).get_center())
	check(g.won() and not g.lost() and g.profile.wins == 1, "manual victory at deadline")
	ui.queue_free()
	print("Alert checks: ", checks, ", failures: ", failures)
	quit(1 if failures else 0)

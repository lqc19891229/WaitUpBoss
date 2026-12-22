extends SceneTree

const Fixture = preload("res://tests/fixture.gd")
const Village = preload("res://game/village.gd")
const Main = preload("res://ui/main.gd")
var failures = 0


func check(ok, label):
	if not ok:
		failures += 1
		push_error("Failed: " + label)


func mouse(screen, point, down, button = MOUSE_BUTTON_LEFT):
	var e = InputEventMouseButton.new()
	e.button_index = button
	e.position = point
	e.pressed = down
	screen._input(e)


func drag(screen, start, end):
	mouse(screen, start, true)
	var motion = InputEventMouseMotion.new()
	motion.position = end
	screen._input(motion)
	mouse(screen, end, false)


func _initialize():
	call_deferred("run")


func test_board():
	var g = Fixture.village()
	check(g.buildings.size() == 18 and g.kinds.size() == 4, "opening")
	check(g.buildings[1] == "果园" and g.buildings[2] == "稻田", "separate orchard and field")
	g.end_turn()
	check(not g.orders.claim(g), "cannot claim before accepting")
	check(g.turns == 0 and g.orders.completed.is_empty(), "no negative resources")
	check(not g.build(9, "果园") and not g.build(8, "稻田"), "no cross-row buildings")
	g.terrain[3] = "松树林"
	g.terrain[4] = "松树林"
	check(g.build(3, "伐木场") and not g.build(4, "伐木场"), "construction cost")
	g.move_unit(0, 4)
	check(0 in g.hand, "no units on land")
	g.move_unit(0, 0)
	g.move_unit(1, 3)
	g.move_unit(0, 3)
	check(g.slots[0] == 1 and g.slots[3] == 0, "swap")
	g.stock["熟食"] = 8
	g.end_turn()
	check(g.stock["木材"] == 6 and g.stock["野果"] == 0, "worker bonus, no free gathering")
	g.move_unit(0, -1)
	g.move_unit(2, 0)
	check(1 in g.hand and 0 in g.hand and 2 not in g.hand, "replace")
	g.move_unit(0, 1)
	g.end_turn()
	check(g.stock["木材"] == 8 and g.stock["野果"] == 3, "lumber and orchard")
	g.stock["熟食"] = 10
	g.production.targets["熟食"] = 10
	g.move_unit(2, 13)
	g.move_unit(0, -1)
	var count = g.turns
	g.end_turn()
	check(g.turns == count and g.stock["野果"] == 3, "reached target preserves input")
	g.stock["熟食"] = 100
	g.move_unit(0, 0)
	g.end_turn()
	check(g.stock["熟食"] == 96, "uncapped food")
	g.move_unit(0, -1)
	g.move_unit(2, -1)
	g.stock["木材"] = 10
	check(not g.build(9, "仓库") and g.stock["木材"] == 10, "retired building unavailable")
	g.stock["木板"] = 18
	check(g.build(9, "简陋住房") and g.pop_limit() == 8, "passive housing")
	check(not g.upgrade(9) and g.stock["木板"] == 16, "bricks required, planks retained")
	g.stock["石砖"] = 8
	check(g.upgrade(9) and g.pop_limit() == 10, "upgrade housing")
	g.add_unit(5)
	g.move_unit(4, 1)
	check(g.worker_bonus(1) == 1 and g.specialty(5).begins_with("果园 · 野果 +1") and "采菇棚" in g.specialty(5), "squirrel orchard bonus")
	g.stock["木材"] = 350
	g.move_unit(4, -1)
	check(4 in g.hand and g.stock["木材"] == 350, "recall with large stocks")
	check(g.upgrade(9) and g.pop_limit() == 12 and not g.upgrade(9), "max level")
	g.production.edible["粮食"] = false
	g.move_unit(1, 2)
	g.end_turn()
	check(g.stock["粮食"] == 4, "field")
	g.upgrade(2)
	g.upgrade(2)
	g.end_turn()
	check(g.stock["粮食"] == 11 and g.stock["石砖"] == 0, "field upgrades")


func test_recruit():
	var g = Fixture.village()
	g.stock["木板"] = 3
	check(g.build(9, "招妖幡"), "banner")
	check(g.offer(9).is_empty(), "not enough food")
	g.stock["野果"] = 6
	g.stock["粮食"] = 7
	check(g.payment(true)["野果"] == 5 and g.payment(false)["粮食"] == 5, "choose priority")
	g.stock["野果"] = 3
	g.stock["粮食"] = 3
	var offer = g.offer(9)
	check(offer.size() == 2 and offer == g.offer(9), "stable choices")
	check(not g.recruit(9, 7) and g.stock["粮食"] == 3, "reject forged choice")
	check(g.recruit(9, offer[0]) and g.stock["粮食"] == 0 and g.stock["野果"] == 1, "mixed cost")
	var kind = g.kinds[4]
	g.move_unit(4, 0)
	g.move_unit(kind, 1)
	check(g.slots[0] == 4 and g.slots[1] == kind, "duplicates are independent")
	g.stock["野果"] = 8
	g.stock["木板"] = 8
	g.stock["石砖"] = 4
	g.upgrade(9)
	check(g.offer(9).size() == 3, "banner level 2")
	g.upgrade(9)
	g.move_unit(3, 9)
	offer = g.offer(9)
	check(offer.size() == 4 and offer[-1] >= 4, "fox and tier 3")
	g.recruit(9, offer[-1], true)
	check(g.kinds.size() == 6 and g.stock["野果"] == 3, "population counts workers and hand")
	g.stock["粮食"] = 10
	check(not g.recruit(9, 1) and g.stock["粮食"] == 10, "housing limit")
	for i in 3:
		check(Fixture.complete(g), "complete order")
	check(g.waiting.size() == 3 and g.kinds.size() == 6, "orders at full pop")
	g.stock["木板"] = 8
	g.stock["石砖"] = 1
	g.build(10, "简陋住房")
	check(g.kinds.size() == 8 and g.waiting.size() == 1, "fill beds")
	g.move_unit(1, 10)
	check(g.kinds.size() == 9 and not g.waiting, "rabbit bonus")
	g.move_unit(1, -1)
	check(g.slots[10] == 1, "protect occupied beds")
	g.upgrade(10)
	g.move_unit(1, -1)
	check(g.pop_limit() == 10 and 1 in g.hand, "recall after upgrade")
	check(not g.build(10, "招妖幡") and g.buildings[10] == "简陋住房", "keep enough housing")


func run():
	test_board()
	test_recruit()
	var ui = Main.new()
	ui.game = Fixture.village()
	root.add_child(ui)
	await process_frame
	drag(ui, ui.card(0).get_center(), ui.tile(0).get_center())
	check(ui.game.slots[0] == 0, "drag")
	mouse(ui, ui.tile(0).get_center(), true, MOUSE_BUTTON_RIGHT)
	check(ui.game.hand.has(0), "recall")
	ui.game.stock["木板"] = 3
	ui.click(ui.tile(9).get_center())
	ui.queue_redraw()
	await process_frame
	check(ui.choices == ["简陋住房", "招妖幡"], "village build menu")
	ui.click(ui.choice_rect(ui.choices.find("招妖幡")).get_center())
	check(ui.game.buildings[9] == "招妖幡", "build via board")
	ui.click(ui.card(ui.game.hand.find(1)).get_center())
	ui.click(ui.tile(2).get_center())
	ui.game.production.edible["粮食"] = false
	ui.click(ui.row_summary(0).get_center())
	check(ui.game.turns == 0, "summary does not activate a row")
	ui.click(ui.END_TURN.get_center())
	ui.click(ui.END_TURN.get_center())
	ui.click(ui.tile(9).get_center())
	ui.queue_redraw()
	await process_frame
	ui.click(ui.choice_rect(0).get_center())
	ui.queue_redraw()
	await process_frame
	check(ui.dialog == "recruit", "open candidates")
	var offered = ui.choices
	ui.click(ui.BACK.get_center())
	check(ui.game.stock["粮食"] == 10 and not ui.dialog, "free cancel")
	ui.click(ui.tile(9).get_center())
	ui.click(ui.choice_rect(0).get_center())
	check(ui.choices == offered, "retained candidates")
	ui.click(ui.choice_rect(0).get_center())
	check(ui.game.stock["粮食"] == 5 and ui.game.kinds.size() == 5, "recruit from board")
	ui.game.stock["野果"] = 5
	ui.game.stock["酒水"] = 2
	ui.game.production.reserve["酒水"] = 1
	ui.click(ui.tile(9).get_center())
	ui.click(ui.choice_rect(ui.choices.find("美酒招募")).get_center())
	check(ui.choices.size() == 2 and ui.choices.min() >= 4, "wine attracts advanced candidates")
	var advanced = ui.choices
	ui.click(ui.choice_rect(0).get_center())
	check(ui.dialog == "spend", "wine reserve warning")
	ui.click(ui.CANCEL.get_center())
	check(ui.game.stock["酒水"] == 2 and ui.game.kinds.size() == 5, "cancel wine")
	ui.click(ui.tile(9).get_center())
	ui.click(ui.choice_rect(ui.choices.find("美酒招募")).get_center())
	check(ui.choices == advanced, "stable advanced candidates")
	ui.click(ui.PAY.get_center())
	ui.click(ui.choice_rect(0).get_center())
	ui.click(ui.CONFIRM.get_center())
	check(
		(
			ui.game.kinds[-1] == advanced[0]
			and ui.game.stock["酒水"] == 0
			and ui.game.stock["野果"] == 0
			and ui.game.stock["粮食"] == 5
		),
		"wine with fruit first"
	)
	ui.game.stock["木板"] = 5
	ui.game.stock["石砖"] = 1
	ui.click(ui.tile(10).get_center())
	ui.click(ui.choice_rect(ui.choices.find("简陋住房")).get_center())
	ui.click(ui.tile(10).get_center())
	ui.click(ui.choice_rect(ui.choices.find("升级")).get_center())
	check(ui.game.pop_limit() == 10, "upgrade via board")
	for i in 4:
		ui.game.add_unit(0)
	ui.click(ui.PAGE_RIGHT.get_center())
	check(ui.unit_at(ui.card(0).get_center()) == 9, "paginated hand")
	ui.click(ui.RESET.get_center())
	ui.click(ui.CONFIRM.get_center())
	check(ui.page == 0 and ui.game.kinds.size() == 4, "reset page")
	ui.game = Fixture.village()
	ui.click(ui.tile(6).get_center())
	check(ui.choices == ["果园", "采药棚"], "mountain choices")
	ui.click(ui.choice_rect(0).get_center())
	check(ui.game.buildings[6] == "果园", "orchard via menu")
	ui.game.move_unit(0, 0)
	ui.game.end_turn()
	ui.click(ui.tile(6).get_center())
	ui.click(ui.choice_rect(ui.choices.find("改建")).get_center())
	ui.click(ui.choice_rect(ui.choices.find("采药棚")).get_center())
	check(ui.game.buildings[6] == "采药棚" and ui.game.stock["木材"] == 0, "rebuild via menu")
	ui.click(ui.RESET.get_center())
	ui.click(ui.CONFIRM.get_center())
	ui.game = Fixture.village()
	for i in 4:
		ui.click(ui.card(ui.game.hand.find(i)).get_center())
		ui.click(ui.tile([0, 2, 13, 1][i]).get_center())
	check(ui.game.hand.is_empty(), "click to assign")
	var task = ui.orders_panel.card(0).get_center()
	ui.click(ui.orders_panel.ENTRY.get_center())
	ui.click(task)
	ui.click(task)
	check(ui.game.orders.completed.size() == 1, "claim construction order")
	ui.click(task)
	ui.click(ui.orders_panel.TASK_CLOSE.get_center())
	while not ui.game.orders.ready(ui.game) and ui.game.turns < 20:
		var preview = ui.game.simulate()
		ui.click(ui.END_TURN.get_center())
		check(preview.stock == ui.game.stock, "preview")
	ui.click(ui.orders_panel.ENTRY.get_center())
	ui.click(task)
	ui.click(ui.orders_panel.TASK_CLOSE.get_center())
	check(ui.game.orders.completed.size() == 2, "claim cooked meals")
	for j in 3:
		check(Fixture.complete(ui.game), "remaining orders")
	ui.queue_redraw()
	await process_frame
	check(ui.game.won() and ui.game.waiting.size() == 2, "win at full capacity")
	var old = ui.game.turns
	ui.click(ui.END_TURN.get_center())
	check(old == ui.game.turns, "win lock")
	ui.click(ui.RESET.get_center())
	ui.queue_redraw()
	await process_frame
	ui.click(ui.CANCEL.get_center())
	check(ui.game.won(), "cancel restart")
	ui.click(ui.RESET.get_center())
	ui.click(ui.CONFIRM.get_center())
	check(ui.game.turns == 0 and ui.game.orders.completed.is_empty(), "restart")
	print("Village smoke test failures: ", failures)
	quit(failures)

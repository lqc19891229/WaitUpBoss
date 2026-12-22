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


func test_opening():
	for n in 100:
		var g = Village.new(n)
		var d = g.cards
		var mine = g.terrain.find("岩石群")
		check(d.remaining == 2 and d.hand.size() == 4, "initial hand")
		check(d.play(g, 2, mine) and g.stock["木材"] == 1, "discounted quarry")
		check(g.alert.value == 1 and g.invested[mine] == {"木材": 2}, "real cost")
		check(d.play(g, 3, mine) and g.worker_bonus(mine) == 1, "bear specialty")
		check(g.kinds.size() == 4 and g.hand.size() == 4 and g.alert.value == 1, "guest isolation")
		var preview = g.simulate()
		check(preview.active == [mine] and preview.needs.need == 4 + g.calendar().weather.food, "guest production")
		check(not d.play(g, 0) and d.remaining == 0 and g.stock["木材"] == 1, "play limit")
		check(g.end_turn() and g.stock == preview.stock, "settlement matches preview")
		check(d.guest_plot == -1 and g.worker_kind(mine) < 0 and d.remaining == 2, "guest expires")
		check(g.buildings[mine] == "采石场" and g.demolition_preview(mine).refund == {"木材": 1}, "permanent building")
		var other = Village.new(n)
		other.build(mine, "采石场")
		other.move_unit(0, mine)
		other.end_turn()
		check(other.cards.hand == d.hand, "same board and seed reproduce draw")


func test_rules():
	var g = Village.new(164)
	var d = g.cards
	var mine = g.terrain.find("岩石群")
	var wood = g.buildings.find("伐木场")
	var original = d.hand.duplicate(true)
	check(not d.play(g, 2, 13) and not d.play(g, 3, 8), "invalid targets")
	check(not d.play(g, 0, wood) and not d.play(g, -1) and not d.play(g, 4), "invalid input")
	g.stock["木材"] = 1
	check(not d.play(g, 2, mine) and g.stock["木材"] == 1, "unaffordable")
	check(d.remaining == 2 and d.hand == original, "failed plays free")
	check(d.play(g, 0) and not d.play(g, 0) and g.stock["木材"] == 4, "resource once")
	var before = d.hand.duplicate(true)
	check(not g.end_turn() and d.hand == before and d.remaining == 1, "no free redraw")
	g.move_unit(0, wood)
	check(not d.play(g, 3, wood) and g.slots[wood] == 0, "occupied")
	check(d.play(g, 3, 13) and g.move_building(13, 14) and d.guest_plot == 14, "guest moves")
	check(g.build(13, "简易工坊") and g.move_building(13, 14) and d.guest_plot == 13, "guest swapped back")
	g.move_unit(0, 13)
	check(d.remaining == 1 and d.guest_plot == -1 and not d.hand[3].used, "resident replaces guest")
	d.recall()
	check(d.remaining == 1, "cannot refund twice")
	check(d.play(g, 3, wood) and g.demolish(wood) and d.remaining == 1, "demolition returns guest")
	g.stock["木材"] = 10
	check(g.build(wood, "伐木场") and d.play(g, 3, 13) == false, "normal construction and resident")
	check(d.play(g, 3, wood) and g.end_turn(), "guest can be replayed")
	g.stock["灵力"] = 100
	for j in 5:
		g.unseal()
	check(g.won() and not d.hand and not d.play(g, 0), "no cards on victory")
	g = Village.new(3)
	g.alert.record("新建", 100, 0)
	g.move_unit(0, g.buildings.find("伐木场"))
	for i in 3:
		g.end_turn()
	check(g.lost() and not g.cards.hand and not g.cards.play(g, 1), "no cards on defeat")


func test_draw():
	var g = Village.new(7)
	var d = g.cards
	var goods = {}
	var buildings = {}
	var kinds = {}
	for t in range(1, 121):
		g.turns = t
		d.deal(g)
		check(d.hand[0].name != d.hand[1].name, "two different resources")
		goods[d.hand[0].name] = true
		goods[d.hand[1].name] = true
		kinds[d.hand[3].kind] = true
		var b = d.hand[2].name
		check(g.trade.unlocked(b), "blueprints respected")
		buildings[b] = true
	check(goods.size() == 14 and kinds.size() == 8 and buildings.size() > 4, "variety")
	g.trade.learned = ["大厨房"]
	for i in g.BOARD_SIZE:
		if not g.buildings[i]:
			g.buildings[i] = g.options_at(i)[0]
	d.deal(g)
	check(d.hand[2].type == "资源", "full board gets supplies")
	g.buildings[14] = ""
	for t in range(1, 101):
		g.turns = t
		d.deal(g)
		if d.hand[2].name == "大厨房":
			break
	check(d.hand[2].name == "大厨房" and d.hand[2].cost == {"木板": 2, "石砖": 2}, "learned blueprint")
	g.stock["木板"] = 2
	g.stock["石砖"] = 2
	check(d.play(g, 2, 14) and g.stock["木板"] == 0 and g.stock["石砖"] == 0, "two materials")


func mouse(ui, p, down, button = MOUSE_BUTTON_LEFT):
	var e = InputEventMouseButton.new()
	e.position = p
	e.button_index = button
	e.pressed = down
	ui._input(e)


func drag(ui, from, to):
	mouse(ui, from, true)
	var e = InputEventMouseMotion.new()
	e.position = to
	ui._input(e)
	await process_frame
	mouse(ui, to, false)


func run():
	test_opening()
	test_rules()
	test_draw()
	var ui = Main.new()
	ui.game = Village.new(164)
	root.add_child(ui)
	await process_frame
	var g = ui.game
	var d = g.cards
	var mine = g.terrain.find("岩石群")
	var site = ui.tile(mine).get_center()
	var build = ui.monthly.rect(2).get_center()
	var guest = ui.monthly.rect(3).get_center()
	g.production.reserve["木材"] = 2
	ui.click(build)
	ui.queue_redraw()
	await process_frame
	ui.click(site)
	check(ui.dialog == "spend", "reserve confirmation")
	ui.click(ui.CANCEL.get_center())
	check(g.stock["木材"] == 3 and not g.buildings[mine] and d.remaining == 2, "free cancel")
	await drag(ui, build, site)
	ui.click(ui.CONFIRM.get_center())
	check(g.buildings[mine] == "采石场" and d.remaining == 1, "confirm once")
	await drag(ui, guest, site)
	check(d.guest_plot == mine and d.remaining == 0, "drag guest")
	await process_frame
	mouse(ui, site, true, MOUSE_BUTTON_RIGHT)
	check(d.guest_plot == -1 and d.remaining == 1, "recall")
	ui.click(guest)
	ui.click(site)
	check(g.worker_kind(mine) == 4, "click guest")
	ui.click(ui.END_TURN.get_center())
	await process_frame
	check(g.turns == 1 and d.remaining == 2, "next month")
	ui.restart_game()
	g = ui.game
	var resource = ui.monthly.rect(0).get_center()
	await drag(ui, resource, site)
	check(g.stock["木材"] == 3 and g.cards.remaining == 2, "bad resource drop")
	await drag(ui, resource, ui.STOCK_BAR.get_center())
	check(g.stock["木材"] == 6 and not ui.dialog, "drag supply to stock")
	ui.click(ui.monthly.rect(1).get_center())
	check(g.stock["粮食"] == 3 and g.cards.remaining == 0, "click supply")
	ui.restart_game()
	ui.click(guest)
	mouse(ui, ui.tile(13).get_center(), true, MOUSE_BUTTON_RIGHT)
	check(ui.monthly.selected == -1 and ui.game.cards.remaining == 2, "right click cancel")
	ui.queue_free()
	await process_frame
	print("Monthly cards: ", checks, " checks, ", failures, " failures")
	quit(int(failures > 0))

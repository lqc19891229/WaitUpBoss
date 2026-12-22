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


func build_card(g, b, i):
	return g.cards.craft(g, b) and g.cards.play(g, g.cards.BUILDING, i)


func test_opening():
	for n in 100:
		var g = Village.new(n, true)
		var d = g.cards
		var forest = g.terrain.find("松树林")
		var farm = g.terrain.find("肥沃土地" if g.kinds[1] == 1 else "野果丛")
		check(g.buildings.count("") == 23 and g.hand.size() == 4, "no starting structures")
		check(d.hand.size() == 3 and d.hand[0].type == "资源" and d.hand[1].type == "资源" and d.hand[2].type == "小妖", "only resources and workers")
		check(not g.end_turn() and d.remaining == 2, "cannot skip opening hand")
		check(not d.craft(g, "伐木场") and not d.has_building(), "cannot craft from unplayed cards")
		check(not d.play(g, 0, forest) and d.remaining == 2, "resource cannot occupy a site")
		check(d.play(g, 0) and not d.play(g, 0) and g.stock["木材"] == 12, "resource to stock once")
		check(not g.build(forest, "伐木场"), "no direct construction")
		check(d.craft(g, "伐木场") and g.stock["木材"] == 9 and not g.alert.value, "craft consumes once")
		check(not d.craft(g, "稻田") and g.stock["木材"] == 9, "existing building card protected")
		check(not d.play(g, 3, 13) and d.has_building(), "invalid drop keeps card")
		check(d.play(g, 3, forest) and not g.place_crafted(forest) and not d.refund(g), "single placement")
		check(g.stock["木材"] == 9 and g.alert.value == 1 and g.invested[forest] == {"木材": 3}, "no second payment")
		check(d.play(g, 1) and d.remaining == 0 and not d.play(g, 2, forest), "monthly limit")
		check(build_card(g, g.JOB[g.kinds[1]], farm), "building independent of draw limit")
		g.move_unit(0, forest)
		g.move_unit(1, farm)
		check(g.worker_bonus(farm) and g.worker_bonus(forest), "starting specialties")
		check(d.craft(g, "简易厨房"), "prepare hand for next month")
		var preview = g.simulate()
		check(g.end_turn() and g.stock == preview.stock, "forecast and settlement")
		check(d.remaining == 2 and d.hand[3].name == "简易厨房", "paid card survives draw")
		check(d.play(g, 3, 13) and g.buildings[13] == "简易厨房", "later placement")
		for card in d.hand:
			check(card.type != "建筑", "never draw buildings")
		check(d.play(g, 2, 13) and g.worker_kind(13) == d.hand[2].kind and g.kinds.size() == 4, "guest staffing")
		check(g.end_turn() and d.guest_plot < 0 and g.worker_kind(13) < 0, "guest expires")


func test_rules():
	var g = Village.new(164, true)
	var d = g.cards
	var forest = g.terrain.find("松树林")
	check(not d.craft(g, "不存在") and not d.play(g, -1) and not d.play(g, 4), "bad inputs")
	d.play(g, 0)
	g.stock["野果"] = 6
	var before = d.hand.duplicate(true)
	check(not g.end_turn() and d.hand == before and d.remaining == 1, "no free redraw")
	g.stock["木板"] = 3
	g.stock["石砖"] = 2
	check(not d.craft(g, "大厨房") and not d.has_building(), "blueprint locked")
	g.trade.learned.append("大厨房")
	check(d.craft(g, "大厨房") and not g.stock["木板"] and not g.stock["石砖"], "two materials")
	check(d.refund(g) and not d.refund(g) and g.stock["木板"] == 3 and g.stock["石砖"] == 2, "full refund once")
	check(build_card(g, "大厨房", 13) and d.play(g, 2, 13), "learned building")
	check(g.move_building(13, 14) and d.guest_plot == 14, "guest moves")
	check(build_card(g, "简易工坊", 13) and g.move_building(13, 14) and d.guest_plot == 13, "guest swapped back")
	g.move_unit(0, 13)
	check(d.remaining == 1 and d.guest_plot == -1 and not d.hand[2].used, "resident replaces guest")
	d.recall()
	check(d.remaining == 1 and not d.play(g, 2, 13), "cannot refund twice or overlap")
	check(build_card(g, "伐木场", forest) and d.play(g, 2, forest) and g.demolish(forest) and d.remaining == 1, "demolition returns guest")
	check(d.craft(g, "简易厨房") and not d.play(g, 3, 14) and g.buildings[14] == "简易工坊", "cannot overwrite")
	check(d.refund(g) and g.build(14, "简易厨房") and g.stock["木材"] == 4, "explicit conversion charges once")
	g.stock["灵力"] = 100
	for j in 5:
		g.unseal()
	check(g.won() and not d.hand and not d.play(g, 0) and not d.craft(g, "采石场"), "victory lock")
	g = Village.new(3, true)
	g.cards.play(g, 0)
	forest = g.terrain.find("松树林")
	build_card(g, "伐木场", forest)
	g.move_unit(0, forest)
	g.alert.record("新建", 100, 0)
	for i in 3:
		g.end_turn()
	check(g.lost() and not g.cards.hand and not g.cards.play(g, 1), "defeat lock")


func test_draw():
	var g = Village.new(7, true)
	var d = g.cards
	var goods = {}
	var kinds = {}
	for t in range(1, 121):
		g.turns = t
		d.deal(g)
		var other = Village.new(7, true)
		other.turns = t
		other.cards.deal(other)
		check(other.cards.hand == d.hand, "same map and month reproduce draw")
		check(d.hand.size() == 3 and d.hand[0].name != d.hand[1].name, "two distinct resources")
		goods[d.hand[0].name] = true
		goods[d.hand[1].name] = true
		kinds[d.hand[2].kind] = true
	check(goods.size() == 14 and kinds.size() == 8, "variety")


# 不使用商路与蓝图。开局种植和伐木，先加工建材，再走熟食制贡路线。
func playthrough(n):
	var g = Village.new(n, true)
	var d = g.cards
	var forest = g.terrain.find("松树林")
	var farm = g.terrain.find("肥沃土地" if g.kinds[1] == 1 else "野果丛")
	var mine = g.terrain.find("岩石群")
	d.play(g, 0)
	d.play(g, 1)
	for site in [forest, farm, mine, 13]:
		if not build_card(g, g.options_at(site)[0], site):
			return -1
	g.move_unit(0, forest)
	g.move_unit(1, farm)
	g.move_unit(2, 13)
	g.move_unit(3, mine)
	g.production.reserve["木材"] = 2
	for turn in 120:
		if turn:
			d.play(g, 0)
			d.play(g, 1)
		if not g.buildings[14] and g.stock["木材"] >= 3:
			build_card(g, "简易工坊", 14)
		var next = 13 if g.tiers[13] < 2 else farm
		var cost = {}
		var site = -1
		var name = ""
		if g.tiers[next] < 2:
			cost = g.UPGRADE_COST[g.tiers[next]]
		elif not g.buildings[18]:
			name = "简易贡品坊"
			site = 18
			cost = g.build_cost(name)
		elif not g.buildings[19]:
			name = "祭坛"
			site = 19
			cost = g.build_cost(name)
		if cost:
			if g.can_afford(cost):
				if site >= 0:
					build_card(g, name, site)
				else:
					g.upgrade(next)
			elif g.buildings[14]:
				var bricks = g.stock["石砖"] < cost["石砖"]
				var key = "简砌" if bricks else "简锯"
				if g.production.plans[14].fixed != key:
					g.production.pin(14, key)
				g.move_unit(3, mine if bricks and g.stock["石材"] < 4 else 14)
		else:
			g.move_unit(3, 19 if g.stock["贡品"] or g.kinds.size() > 4 else 18)
			if g.kinds.size() > 4:
				g.move_unit(4, 18)
		if not g.end_turn():
			return -1
		if g.stock["灵力"] >= Village.COSTS[g.level]:
			g.unseal()
		if g.won():
			return g.turns
	return -1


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
	var wins = []
	for n in 100:
		var turns = playthrough(n)
		check(turns > 0, "full card playthrough " + str(n))
		if turns > 0:
			wins.append(turns)
	print("Card board wins: ", wins.size(), "/100, turns ", wins.min(), "–", wins.max())
	var ui = Main.new()
	root.add_child(ui)
	await process_frame
	var g = ui.game
	var d = g.cards
	check(g.card_mode and g.buildings.count("") == 23, "actual start is a card board")
	for i in g.BOARD_SIZE:
		for j in i:
			check(not ui.tile(i).intersects(ui.tile(j)), "separate grid cells")
	var forest = g.terrain.find("松树林")
	var site = ui.tile(forest).get_center()
	var build = ui.monthly.rect(3).get_center()
	var guest = ui.monthly.rect(2).get_center()
	var resource = ui.monthly.rect(0).get_center()
	await drag(ui, resource, site)
	check(g.stock["木材"] == 0 and d.remaining == 2, "bad resource drop")
	await drag(ui, resource, ui.STOCK_BAR.get_center())
	check(g.stock["木材"] == 12 and not ui.dialog, "drag supply to stock")
	g.production.reserve["木材"] = 10
	ui.click(site)
	ui.click(ui.choice_rect(ui.choices.find("伐木场")).get_center())
	check(ui.dialog == "spend", "confirm before consuming protected inventory")
	ui.click(ui.CANCEL.get_center())
	check(g.stock["木材"] == 12 and not d.has_building(), "free cancel")
	ui.click(build)
	check(ui.dialog == "catalog", "recipe entry")
	ui.queue_redraw()
	await process_frame
	ui.click(ui.catalog.CRAFT.get_center())
	ui.click(ui.CONFIRM.get_center())
	check(g.stock["木材"] == 9 and d.has_building() and not g.buildings[forest], "paid but not placed")
	await drag(ui, build, ui.tile(13).get_center())
	check(d.has_building() and not g.buildings[13], "wrong region")
	mouse(ui, build, true, MOUSE_BUTTON_RIGHT)
	check(not d.has_building() and g.stock["木材"] == 12, "refund unplaced")
	g.production.reserve["木材"] = 0
	ui.click(site)
	ui.click(ui.choice_rect(0).get_center())
	await drag(ui, build, site)
	check(g.buildings[forest] == "伐木场" and d.remaining == 1 and g.stock["木材"] == 9, "drag building")
	await drag(ui, guest, ui.job_rect(forest).get_center())
	check(d.guest_plot == forest and d.remaining == 0, "guest job")
	mouse(ui, site, true, MOUSE_BUTTON_RIGHT)
	check(d.guest_plot == -1 and d.remaining == 1, "recall")
	ui.click(ui.monthly.rect(1).get_center())
	ui.click(ui.tile(13).get_center())
	ui.click(ui.choice_rect(ui.choices.find("简易厨房")).get_center())
	ui.click(build)
	ui.click(ui.tile(13).get_center())
	check(g.buildings[13] == "简易厨房" and not d.remaining, "click placement with zero plays")
	ui.click(ui.card(0).get_center())
	ui.click(ui.job_rect(forest).get_center())
	check(g.slots[forest] == 0 and g.worker_bonus(forest) == 1, "resident job")
	ui.click(ui.END_TURN.get_center())
	await process_frame
	check(g.turns == 1 and d.remaining == 2 and d.hand.size() == 3, "new month")
	ui.restart_game()
	ui.click(guest)
	mouse(ui, site, true, MOUSE_BUTTON_RIGHT)
	check(ui.monthly.selected == -1 and ui.game.cards.remaining == 2 and not ui.game.cards.has_building(), "reset and cancel")
	ui.queue_free()
	await process_frame
	print("Card board: ", checks, " checks, ", failures, " failures")
	quit(int(failures > 0))

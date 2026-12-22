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
		var stock = g.stock.duplicate()
		check(g.buildings.count("") == 23 and g.hand.size() == 4, "no starting structures")
		check(d.hand.size() == 9 and d.hand[d.HELPER].type == "小妖", "helper plus map")
		for i in 8:
			check(d.hand[i].type == "资源" and d.hand[i].name == g.terrain[i], "map revealed")
		check(not g.end_turn() and not d.craft(g, "伐木场"), "no extraction before selection")
		check(not d.play(g, forest) and not d.play(g, forest, 4), "no stock or building zone drop")
		check(d.play(g, forest, 0) and not d.play(g, forest, 1), "place a card once")
		check(not d.play(g, farm, 0) and d.sources[0] == forest, "no stacking")
		check(g.options_at(0).is_empty() and g.options_at(4) == ["伐木场"] and not g.options_at(5), "only matching building slot")
		check(g.stock == stock and not g.simulate().possible, "resource is not inventory")
		g.move_unit(0, 0)
		check(0 in g.hand and not d.play(g, d.HELPER, 0), "cannot staff resource")
		check(not d.craft(g, "采石场") and not g.build(4, "伐木场"), "no unrelated recipe or free building")
		check(d.craft(g, "伐木场") and g.stock["木材"] == 9 and not g.alert.value, "craft consumes once")
		check(not d.craft(g, "简易工坊") and not d.play(g, d.BUILDING, 0), "existing card protected")
		check(not d.play(g, d.BUILDING, 5) and d.has_building(), "wrong building slot")
		check(d.play(g, d.BUILDING, 4) and not d.refund(g), "single placement")
		check(g.stock["木材"] == 9 and g.alert.value == 1 and not g.simulate().possible, "building alone does not produce")
		check(not d.return_source(g, 0) and not g.move_building(4, 0), "occupied pair protected")
		check(d.play(g, farm, 1) and build_card(g, g.JOB[g.kinds[1]], 5), "food source")
		g.move_unit(0, 4)
		g.move_unit(1, 5)
		check(g.worker_bonus(4) and g.worker_bonus(5), "starting specialties")
		check(d.craft(g, "简易厨房"), "prepare hand for next month")
		var preview = g.simulate()
		check(preview.active == [4, 5] and preview.outputs[0]["木材"] == 4 + g.output_bonus("伐木场"), "worker unlocks yield")
		check(g.end_turn() and g.stock == preview.stock, "forecast and settlement")
		check(d.sources == [forest, farm, -1, -1] and d.hand[d.BUILDING].name == "简易厨房", "sources and paid card survive draw")
		check(d.play(g, d.BUILDING, 13) and d.play(g, d.HELPER, 13), "paid kitchen and helper")
		check(g.end_turn() and d.guest_plot < 0 and g.worker_kind(13) < 0, "guest expires")


func test_rules():
	var g = Village.new(164, true)
	var d = g.cards
	var forest = g.terrain.find("松树林")
	check(not d.craft(g, "不存在") and not d.play(g, -1) and not d.play(g, 12), "bad inputs")
	var before = d.hand.duplicate(true)
	check(not g.end_turn() and d.hand == before, "no free redraw")
	g.stock["木板"] = 3
	g.stock["石砖"] = 2
	check(not d.craft(g, "大厨房") and not d.has_building(), "blueprint locked")
	g.trade.learned.append("大厨房")
	check(d.craft(g, "大厨房") and not g.stock["木板"] and not g.stock["石砖"], "two materials")
	check(d.refund(g) and not d.refund(g) and g.stock["木板"] == 3 and g.stock["石砖"] == 2, "full refund once")
	check(build_card(g, "大厨房", 13) and d.play(g, d.HELPER, 13), "learned building")
	check(g.move_building(13, 14) and d.guest_plot == 14, "guest moves")
	check(build_card(g, "简易工坊", 13) and g.move_building(13, 14) and d.guest_plot == 13, "guest swapped back")
	g.move_unit(0, 13)
	check(d.guest_plot == -1 and not d.play(g, d.HELPER, 13), "resident replaces guest")
	check(d.play(g, forest, 0) and build_card(g, "伐木场", 4) and d.play(g, d.HELPER, 4), "staff extraction")
	check(g.demolish(4) and d.guest_plot == -1 and d.sources[0] == forest, "demolition keeps source")
	check(d.return_source(g, 0) and not d.return_source(g, 0) and not g.options_at(4), "return and relock")
	check(d.craft(g, "简易厨房") and not d.play(g, d.BUILDING, 14) and g.buildings[14] == "简易工坊", "cannot overwrite")
	check(d.refund(g) and g.build(14, "简易厨房") and g.stock["木材"] == 4, "explicit conversion charges once")
	g.stock["灵力"] = 100
	for j in 5:
		g.unseal()
	check(g.won() and not d.hand and not d.play(g, 0) and not d.craft(g, "采石场"), "victory lock")
	g = Village.new(3, true)
	g.cards.play(g, g.terrain.find("松树林"), 0)
	build_card(g, "伐木场", 4)
	g.move_unit(0, 4)
	g.alert.record("新建", 100, 0)
	for i in 3:
		g.end_turn()
	check(g.lost() and not g.cards.hand and not g.cards.return_source(g, 0), "defeat lock")


func test_logging():
	var g = Village.new(19, true)
	var forest = g.terrain.find("松树林")
	check(g.trade.maximum(g, "木材", false) == 9, "keep 3 wood before lumber camp")
	check(build_card(g, "简易厨房", 13), "kitchen")
	g.move_unit(0, 13)
	g.stock["木材"] = 3
	check(not g.cards.craft(g, "简易工坊") and not g.simulate().possible, "no spending the last wood")
	check(g.cards.play(g, forest, 0) and build_card(g, "伐木场", 4), "can still start logging")
	check(not g.demolish(4) and not g.stock["木材"], "keep last production route")
	g.move_unit(0, 4)
	check(g.end_turn() and g.demolish(4), "harvest then release")


func test_draw():
	var g = Village.new(7, true)
	var d = g.cards
	var kinds = {}
	var map_cards = d.hand.slice(0, 8)
	for t in range(1, 121):
		g.turns = t
		d.deal(g)
		var other = Village.new(7, true)
		other.turns = t
		other.cards.deal(other)
		check(other.cards.hand == d.hand, "same map and month reproduce draw")
		check(d.hand.slice(0, 8) == map_cards, "fixed map throughout the run")
		kinds[d.hand[d.HELPER].kind] = true
	check(kinds.size() == 8, "helper variety")
	g = Village.new(2, true)
	g.terrain = ["松树林", "松树林", "百年古树", "河谷", "矿山", "花谷", "肥沃土地", "灵草丛"]
	g.cards.hand.clear()
	g.cards.deal(g)
	for i in 4:
		check(g.cards.play(g, i, i), "separate sources including duplicate names")
	check(not g.cards.play(g, 4, 3) and g.options_at(7) == ["稻田", "采药棚", "采泥场"], "four slots and river choices")
	check(build_card(g, "伐木场", 4), "basic tree")
	g.move_unit(0, 4)
	var wood = g.simulate().outputs[0]["木材"]
	check(g.move_building(4, 6) and g.cards.return_source(g, 0), "building moves and releases old source")
	check(g.simulate().outputs[0] == {"木材": wood + 2, "灵草": 1}, "bonus and byproduct follow selected source")
	check(not g.move_building(6, 7) and not g.cards.return_source(g, 2), "incompatible move is atomic")
	check(g.cards.play(g, 4, 0) and build_card(g, "采石场", 4), "reuse released slot")
	check(g.cards.craft(g, "稻田") and g.cards.return_source(g, 3), "can revise unused slot")
	check(not g.place_crafted(7) and g.cards.refund(g), "placement revalidates changed source")


# 不使用商路与蓝图。开局种植和伐木，先加工建材，再走熟食制贡路线。
func playthrough(n):
	var g = Village.new(n, true)
	var d = g.cards
	var forest = 4
	var farm = 5
	var mine = 6
	d.play(g, g.terrain.find("松树林"), 0)
	d.play(g, g.terrain.find("肥沃土地" if g.kinds[1] == 1 else "野果丛"), 1)
	d.play(g, g.terrain.find("岩石群"), 2)
	for site in [forest, farm, mine, 13]:
		if not build_card(g, g.options_at(site)[0], site):
			return -1
	g.move_unit(0, forest)
	g.move_unit(1, farm)
	g.move_unit(2, 13)
	g.move_unit(3, mine)
	g.production.reserve["木材"] = 2
	for turn in 120:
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
	test_logging()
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
	var site = ui.tile(4).get_center()
	var build = ui.monthly.rect(d.BUILDING).get_center()
	var guest = ui.monthly.rect(d.HELPER).get_center()
	var resource = ui.monthly.rect(g.terrain.find("松树林")).get_center()
	for i in 10:
		for j in i:
			check(not ui.monthly.rect(i).intersects(ui.monthly.rect(j)), "distinct hand cards")
		check(not ui.card(0).intersects(ui.monthly.rect(i)), "separate residents")
	await drag(ui, resource, ui.STOCK_BAR.get_center())
	check(g.stock["木材"] == 12 and d.sources.count(-1) == 4, "no direct stock gain")
	ui.click(site)
	check(not ui.dialog and not g.options_at(4), "no menu before resource")
	ui.click(resource)
	ui.click(ui.tile(0).get_center())
	check(g.site_name(4) == "松树林" and g.stock["木材"] == 12, "click resource")
	mouse(ui, ui.tile(0).get_center(), true, MOUSE_BUTTON_RIGHT)
	check(not g.site_name(4), "right click returns resource")
	await drag(ui, resource, ui.tile(0).get_center())
	check(g.site_name(4) == "松树林", "drag resource to acquisition slot")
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
	check(g.stock["木材"] == 9 and d.has_building() and not g.buildings[4], "paid but not placed")
	await drag(ui, build, ui.tile(0).get_center())
	check(d.has_building() and not g.buildings[0], "no building on source")
	mouse(ui, build, true, MOUSE_BUTTON_RIGHT)
	check(not d.has_building() and g.stock["木材"] == 12, "refund unplaced")
	g.production.reserve["木材"] = 0
	ui.click(site)
	ui.click(ui.choice_rect(0).get_center())
	await drag(ui, build, site)
	check(g.buildings[4] == "伐木场" and g.stock["木材"] == 9, "drag building")
	await drag(ui, guest, ui.job_rect(4).get_center())
	check(d.guest_plot == 4, "guest job")
	mouse(ui, site, true, MOUSE_BUTTON_RIGHT)
	check(d.guest_plot == -1, "recall")
	ui.click(ui.tile(13).get_center())
	ui.click(ui.choice_rect(ui.choices.find("简易厨房")).get_center())
	ui.click(build)
	ui.click(ui.tile(13).get_center())
	check(g.buildings[13] == "简易厨房", "click placement")
	ui.click(ui.card(0).get_center())
	ui.click(ui.job_rect(4).get_center())
	check(g.slots[4] == 0 and g.worker_bonus(4) == 1, "resident job")
	ui.click(ui.END_TURN.get_center())
	await process_frame
	check(g.turns == 1 and g.site_name(4) == "松树林" and d.hand.size() == 9, "new month")
	ui.restart_game()
	ui.click(guest)
	mouse(ui, site, true, MOUSE_BUTTON_RIGHT)
	check(ui.monthly.selected == -1 and ui.game.cards.sources.count(-1) == 4 and not ui.game.cards.has_building(), "reset and cancel")
	ui.queue_free()
	await process_frame
	print("Card board: ", checks, " checks, ", failures, " failures")
	quit(int(failures > 0))

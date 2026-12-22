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
		check(g.buildings.count("") == 24 and g.hand.size() == 4, "no starting structures")
		check(d.hand.size() == 8 and d.hand.all(func(c): return c.type == "资源"), "only map resources")
		for i in 8:
			check(d.hand[i].type == "资源" and d.hand[i].name == g.terrain[i], "map revealed")
		check(not g.end_turn() and not d.craft(g, "伐木场"), "no extraction before selection")
		check(not d.play(g, forest) and not d.play(g, forest, 8), "no stock or building zone drop")
		check(d.play(g, forest, 0) and not d.play(g, forest, 1), "place a card once")
		check(not d.play(g, farm, 0) and d.sources[0] == forest, "no stacking")
		check(g.options_at(0).is_empty() and "伐木场" in g.options_at(8) and g.options_at(8) == g.options_at(21), "any building slot")
		check(g.stock == stock and not g.simulate().possible, "resource is not inventory")
		g.move_unit(0, 0)
		check(0 in g.hand and g.slots[0] == -1, "cannot staff resource")
		check(not d.craft(g, "采石场") and not g.build(8, "伐木场"), "no unrelated recipe or free building")
		check(d.craft(g, "伐木场") and g.stock["木材"] == 9 and not g.alert.value, "craft consumes once")
		check(not d.craft(g, "简易工坊") and not d.play(g, d.BUILDING, 0), "existing card protected")
		check(not d.play(g, d.BUILDING, 3) and d.has_building(), "resource zone rejects buildings")
		check(d.play(g, d.BUILDING, 8) and not d.refund(g), "single placement")
		check(g.stock["木材"] == 9 and g.alert.value == 1 and not g.simulate().possible, "building alone does not produce")
		check(not d.return_source(g, 0) and not g.move_building(8, 0), "occupied pair protected")
		check(d.play(g, farm, 1) and build_card(g, g.JOB[g.kinds[1]], 9), "food source")
		g.move_unit(0, 8)
		g.move_unit(1, 9)
		check(g.worker_bonus(8) and g.worker_bonus(9), "starting specialties")
		check(d.craft(g, "简易厨房"), "prepare hand for next month")
		var preview = g.simulate()
		check(preview.active == [8, 9] and preview.outputs[0]["木材"] == 4 + g.output_bonus("伐木场"), "worker unlocks yield")
		check(g.end_turn() and g.stock == preview.stock, "forecast and settlement")
		check(d.sources == [forest, farm, -1, -1, -1, -1, -1, -1] and d.hand[d.BUILDING].name == "简易厨房", "sources and paid card survive draw")
		check(d.play(g, d.BUILDING, 17), "paid kitchen")
		g.move_unit(2, 17)
		check(g.end_turn() and g.slots[17] == 2 and d.hand.size() == 8, "resident persists; no monthly helper")


func test_rules():
	var g = Village.new(164, true)
	var d = g.cards
	var forest = g.terrain.find("松树林")
	check(not d.craft(g, "不存在") and not d.play(g, -1) and not d.play(g, 12), "bad inputs")
	var before = d.hand.duplicate(true)
	check(not g.end_turn() and d.hand == before, "no free redraw")
	g.stock["木板"] = 3
	g.stock["石砖"] = 2
	check(not d.craft(g, "大厨房") and not d.has_building(), "random card required")
	d.grant_random("大厨房")
	check(d.craft(g, "大厨房") and not g.stock["木板"] and not g.stock["石砖"] and not d.random_count("大厨房"), "reserve one random card and pay materials")
	check(d.refund(g) and not d.refund(g) and g.stock["木板"] == 3 and g.stock["石砖"] == 2 and d.random_count("大厨房") == 1, "full material and card refund once")
	check(build_card(g, "大厨房", 17), "one-use random building")
	g.move_unit(0, 17)
	check(not d.random_count("大厨房") and not d.craft(g, "大厨房"), "placed card cannot build a second copy")
	check(g.move_building(17, 18) and g.slots[18] == 0, "resident moves")
	check(build_card(g, "简易工坊", 17) and g.move_building(17, 18) and g.slots[17] == 0, "resident swapped back")
	g.move_unit(1, 17)
	check(g.slots[17] == 1 and 0 in g.hand, "resident replaces resident")
	check(d.play(g, forest, 0) and build_card(g, "伐木场", 8), "staff extraction")
	g.move_unit(0, 8)
	check(g.demolish(8) and 0 in g.hand and d.sources[0] == forest, "demolition keeps source")
	check(d.return_source(g, 0) and not d.return_source(g, 0) and "伐木场" not in g.options_at(8), "return and relock")
	check(d.craft(g, "简易厨房") and not d.play(g, d.BUILDING, 18) and g.buildings[18] == "简易工坊", "cannot overwrite")
	check(d.refund(g) and g.build(18, "简易厨房") and g.stock["木材"] == 4, "explicit conversion charges once")
	preload("res://tests/fixture.gd").final_order(g)
	g.orders.progress = {"熟食": 60, "木板": 12}
	check(g.orders.claim(g), "complete final order")
	check(g.won() and not d.hand and not d.play(g, 0) and not d.craft(g, "采石场"), "victory lock")
	g = Village.new(3, true)
	g.cards.play(g, g.terrain.find("松树林"), 0)
	build_card(g, "伐木场", 8)
	g.move_unit(0, 8)
	g.alert.record("新建", 100, 0)
	for i in 3:
		g.end_turn()
	check(g.lost() and not g.cards.hand and not g.cards.return_source(g, 0), "defeat lock")


func test_logging():
	var g = Village.new(19, true)
	var forest = g.terrain.find("松树林")
	check(g.trade.maximum(g, "木材", false) == 9, "keep 3 wood before lumber camp")
	check(build_card(g, "简易厨房", 17), "kitchen")
	g.move_unit(0, 17)
	g.stock["木材"] = 3
	check(not g.cards.craft(g, "简易工坊") and not g.simulate().possible, "no spending the last wood")
	check(g.cards.play(g, forest, 0) and build_card(g, "伐木场", 8), "can still start logging")
	check(not g.demolish(8) and not g.stock["木材"], "keep last production route")
	g.move_unit(0, 8)
	check(g.end_turn() and g.demolish(8), "harvest then release")


func test_draw():
	var g = Village.new(7, true)
	var d = g.cards
	var map_cards = d.hand.slice(0, 8)
	for t in range(1, 121):
		g.turns = t
		d.deal(g)
		var other = Village.new(7, true)
		other.turns = t
		other.cards.deal(other)
		check(other.cards.hand == d.hand, "same map and month reproduce draw")
		check(d.hand.slice(0, 8) == map_cards, "fixed map throughout the run")
		check(d.hand.size() == 8, "no monthly helper draw")
	g = Village.new(2, true)
	g.terrain = ["松树林", "松树林", "百年古树", "河谷", "矿山", "花谷", "肥沃土地", "灵草丛"]
	g.cards.hand.clear()
	g.cards.deal(g)
	for i in 4:
		check(g.cards.play(g, i, i), "separate sources including duplicate names")
	check(not g.cards.play(g, 4, 3) and g.site(3).options == ["稻田", "采药棚", "采泥场"], "occupied slot and river choices")
	check(build_card(g, "伐木场", 8), "basic tree")
	g.move_unit(0, 8)
	var wood = g.simulate().outputs[0]["木材"]
	check(g.move_building(8, 20) and not g.cards.return_source(g, 0), "move preserves source")
	check(g.cards.change_source(g, 20, 2) and g.cards.return_source(g, 0), "change source without demolition")
	check(g.simulate().outputs[0] == {"木材": wood + 2, "灵草": 1}, "bonus and byproduct follow selected source")
	check(not g.cards.change_source(g, 20, 3) and not g.cards.return_source(g, 2), "incompatible change is atomic")
	check(g.cards.play(g, 4, 0) and build_card(g, "采石场", 8), "reuse released slot")
	check(g.cards.craft(g, "稻田") and g.cards.return_source(g, 3), "can revise unused slot")
	check(not g.place_crafted(11) and g.cards.refund(g), "placement revalidates changed source")


func test_full_resource_row():
	var g = Village.new(164, true)
	var d = g.cards
	check(d.SITE_COUNT == 8 and g.BUILDING_COUNT == 16 and g.BOARD_SIZE == 24, "actual board capacity")
	for i in d.RESOURCE_COUNT:
		check(d.play(g, i, i), "all eight revealed resources can be placed")
		check(not d.play(g, i, (i + 1) % d.SITE_COUNT), "duplicate placement rejected")
	check(d.sources == range(8) and d.links.count(-1) == 8, "all eight independent resource slots")
	check(d.return_source(g, 7) and d.play(g, 7, 7), "eighth resource reusable")
	g.stock["木材"] = 100
	for i in range(8, 24):
		check(build_card(g, "简易厨房", i), "all sixteen building spaces")
	check(not d.craft(g, "简易厨房"), "seventeenth building blocked")
	g.move_unit(0, 23)
	check(g.move_building(23, 8) and g.slots[8] == 0, "last cell swaps resident and building")
	check(d.hand.size() == 8 and g.kinds.size() == 4, "no helper in deck or population")


func test_depletion():
	var g = Village.new(164, true)
	var d = g.cards
	check(d.resource_deck.size() == 24 and d.discard_pile.is_empty(), "finite reserve deck at opening")
	var ids = []
	for c in d.resource_cards + d.resource_deck:
		ids.append(c.id)
		check(c.remaining == c.capacity and c.capacity > 0, "positive initial capacity")
	check(ids.size() == 32 and ids.duplicate() == range(32), "unique resource instances")
	check(d.resource_deck == Village.new(164, true).cards.resource_deck, "seed reproduces reserve deck")

	# 百年古树最后一批不足产量，主产物受储量限制，副产物仍可产出。
	g.terrain = ["百年古树", "松树林", "岩石群", "松树林", "肥沃土地", "竹林", "矿山", "野果丛"]
	d.hand.clear()
	d.deal(g)
	check(d.play(g, 0, 0) and build_card(g, "伐木场", 8), "build limited forest")
	g.move_unit(0, 8)
	var old = d.resource_at(0)
	old.remaining = 2
	var next_card = d.resource_deck.front().duplicate()
	var before_stock = g.stock.duplicate()
	var before_deck = d.resource_deck.duplicate(true)
	var preview = g.simulate()
	check(preview.outputs[0] == {"木材": 2, "灵草": 1} and preview.resource_usage == {0: 2}, "partial last batch with byproduct")
	check(g.simulate() == preview and old.remaining == 2 and g.stock == before_stock and d.resource_deck == before_deck, "pure preview")
	g.production.plans[8].paused = true
	check(g.simulate().resource_usage.is_empty() and not g.end_turn() and old.remaining == 2, "paused site not depleted")
	g.production.plans[8].paused = false
	g.production.targets["木材"] = 1
	check(g.simulate().resource_usage.is_empty(), "inventory target avoids depletion")
	g.production.targets["木材"] = 0
	check(g.end_turn() and g.stock == preview.stock, "commit partial batch once")
	check(old.remaining == 0 and d.discard_pile == [old] and d.resource_deck.size() == 23, "depleted card discarded and replaced")
	check(d.resource_at(0) == next_card and d.hand[0] == next_card and d.resource_at(0).id != old.id, "normal replacement from top of deck")
	check(d.sources[0] == -1 and d.links[0] == -1 and g.slots[8] == 0 and g.buildings[8] == "伐木场", "depletion frees source and retains workplace")
	check(g.simulate().details[8].status == "缺少资源点" and not g.simulate().possible, "unbound collector stops")
	check(d.play(g, 1, 0) and d.links[0] == 8 and g.slots[8] == 0, "compatible replacement resumes existing worker")
	var fresh = d.source_card(0)
	var expected = g.simulate().resource_usage[0]
	check(g.end_turn() and fresh.remaining == fresh.capacity - expected, "replacement consumed on subsequent turn")
	check(d.play(g, 3, 1) and d.change_source(g, 8, 1), "switch to another independent forest")
	check(d.return_source(g, 0) and d.play(g, 1, 0) and d.source_card(0).remaining == fresh.capacity - expected, "return and replay preserves remaining")
	check(d.change_source(g, 8, 0), "restore original forest")
	check(g.move_building(8, 21) and d.links[0] == 21 and d.source_card(0).id == fresh.id, "move preserves resource identity")

	# 两张同名牌独立扣量；同一回合可以耗尽多个资源点。
	g.stock["木材"] = 30
	check(build_card(g, "伐木场", 9), "another forest")
	g.move_unit(1, 9)
	d.source_card(0).remaining = 1
	d.source_card(1).remaining = 1
	var a = d.source_card(0).id
	var b = d.source_card(1).id
	d.resource_deck.clear()
	var final = g.simulate()
	check(final.resource_usage == {0: 1, 1: 1} and final.outputs[0]["木材"] == 2, "independent simultaneous exhaustion")
	check(g.end_turn() and d.discard_pile.size() == 3, "multiple discarded in a month")
	check(d.discard_pile[1].id == a and d.discard_pile[2].id == b, "discard exact instances")
	check(d.resource_at(1).type == "空" and d.resource_at(3).type == "空" and not d.play(g, 1, 0), "empty deck gives no replacement or reuse")
	check(d.sources.count(-1) == 8 and d.links.count(-1) == 8 and not g.simulate().possible, "no infinite mining after deck empties")

	# 仅当无其他闲置兼容资源时，有限牌堆中优先补抽兼容牌。
	g = Village.new(164, true)
	d = g.cards
	g.terrain = ["松树林", "岩石群", "肥沃土地", "灵草丛", "黏土滩", "矿山", "沃野", "野果丛"]
	d.hand.clear()
	d.deal(g)
	check(d.play(g, 0, 0) and build_card(g, "伐木场", 8), "single wood source")
	g.move_unit(0, 8)
	d.source_card(0).remaining = 1
	d.resource_deck = [d.new_resource(g, "河谷"), d.new_resource(g, "竹林"), d.new_resource(g, "矿山")]
	var compatible_id = d.resource_deck[1].id
	check(g.end_turn() and d.resource_at(0).id == compatible_id and d.resource_deck[0].name == "河谷", "safety draw uses finite compatible card")
	check(d.play(g, 0, 0) and d.links[0] == 8, "safety draw restores extraction")


# 不使用商路与随机卡。每个阶段均走基础路线，从空棋盘开始。
func playthrough(n):
	var g = Village.new(n, true)
	var d = g.cards
	var forest = 8
	var farm = 9
	var mine = 10
	d.play(g, g.terrain.find("松树林"), 0)
	d.play(g, g.terrain.find("肥沃土地" if g.kinds[1] == 1 else "野果丛"), 1)
	d.play(g, g.terrain.find("岩石群"), 2)
	var opening = {forest: "伐木场", farm: g.JOB[g.kinds[1]], mine: "采石场", 17: "简易厨房"}
	for site in opening:
		if not build_card(g, opening[site], site):
			return -1
	g.move_unit(0, forest)
	g.move_unit(1, farm)
	g.move_unit(2, 17)
	g.move_unit(3, mine)
	g.production.reserve["木材"] = 2
	for turn in 120:
		# 耗尽后主动选择兼容的新资源牌，复用原建筑和岗位。
		for plot in [forest, farm, mine]:
			if plot in d.links:
				continue
			for slot in d.SITE_COUNT:
				if d.available(g, slot, g.buildings[plot]):
					d.change_source(g, plot, slot)
					break
			if plot in d.links:
				continue
			var free = d.sources.find(-1)
			for i in d.RESOURCE_COUNT:
				var c = d.resource_at(i)
				if c.type == "资源" and i not in d.sources and g.buildings[plot] in g.Terrain.SITES[c.name].options:
					d.play(g, i, free)
					break
		if not g.buildings[18] and g.stock["木材"] >= 3:
			build_card(g, "简易工坊", 18)
		if not preload("res://tests/route.gd").step(g, farm, mine):
			return -1
		if g.won():
			return g.turns
	return -1


func test_zones():
	var g = Village.new(164, true)
	var d = g.cards
	g.terrain = ["原始森林", "河谷", "岩石群", "松树林", "肥沃土地", "竹林", "矿山", "野果丛"]
	d.hand.clear()
	d.deal(g)
	for slot in 4:
		d.play(g, slot, slot)
	g.stock["木材"] = 100
	g.stock["木板"] = 30
	g.stock["石砖"] = 30
	for b in g.Buildings.RANDOM_PRICES:
		d.grant_random(b, 2)
	for i in range(d.SITE_COUNT, g.BOARD_SIZE):
		check(g.options_at(i).size() == 21, "all compatible building types at any position")
		for category in g.OPTIONS:
			for b in category:
				check(d.can_place(g, b, i) == (b in g.options_at(i)), "compatible placement %d %s" % [i, b])
	check(build_card(g, "简易厨房", 8) and build_card(g, "稻田", 21), "kitchen before field")
	g.stock["粮食"] = 0
	g.move_unit(0, 8)
	g.move_unit(1, 21)
	var preview = g.simulate()
	check(preview.active == [21, 8] and preview.outputs[2]["熟食"] == 6, "harvest before processing regardless of index")
	check(g.end_turn() and g.stock == preview.stock and d.links[1] == 21, "commit mixed layout")
	check(not d.craft(g, "采药棚") and not d.craft(g, "稻田"), "one resource cannot supply two buildings")
	check(g.build(21, "采药棚") and d.links[1] == 21, "compatible conversion keeps resource")
	check(build_card(g, "采石场", 16) and build_card(g, "伐木场", 14), "extraction on any row")
	check(g.orders.accept(g, 0) and g.orders.ready(g), "order counts collectors by type")
	check(g.move_building(21, 16) and d.links == [14, 16, 21, -1, -1, -1, -1, -1] and g.slots[16] == 1, "swap resource links and workers")
	check(g.move_building(16, 8) and g.site_name(8) == "河谷" and not g.site_name(16), "swap different building types")
	check(g.build(8, "简陋住房") and d.return_source(g, 1) and not g.orders.ready(g), "housing releases source")
	check(g.build(8, "伐木场") and g.site_name(8) == "松树林", "convert housing to gathering")
	check(not d.change_source(g, 8, 0) and g.site_name(8) == "松树林", "cannot steal another resource")
	check(g.demolish(8) and d.links[3] == -1 and d.return_source(g, 3), "release only demolished connection")
	check(build_card(g, "食堂", 8) and build_card(g, "医馆", 9), "services outside old band")
	check(g.shared_meals() == 1, "canteen bonus anywhere")
	g.move_unit(0, 14)
	g.stock["药品"] = 3
	for key in g.production.FOODS:
		g.stock[key] = 0
	check(g.simulate().needs.relief == 1, "clinic anywhere")
	for i in range(d.SITE_COUNT, g.BOARD_SIZE):
		if not g.buildings[i]:
			check(build_card(g, "简易厨房", i), "fill all positions")
	check(not d.craft(g, "简易厨房") and g.buildings.count("") == d.SITE_COUNT, "resource slots never accept buildings")


func test_zone_ui(ui):
	ui.game = Village.new(164, true)
	var g = ui.game
	g.terrain = ["松树林", "百年古树", "河谷", "花谷", "矿山", "竹林", "黏土滩", "野果丛"]
	g.cards.hand.clear()
	g.cards.deal(g)
	var chosen = [0, 2, 3, 4]
	for i in chosen.size():
		g.cards.play(g, chosen[i], i)
	ui.click(ui.tile(23).get_center())
	check(ui.choices.size() == 9, "all nine basic choices")
	for j in ui.choices.size():
		var cell = ui.choice_rect(j)
		check(cell.end.y < 658 and cell.end.x < 1475, "choices fit above footer")
		for k in j:
			check(not cell.intersects(ui.choice_rect(k)), "independent menu choices")
	ui.click(ui.choice_rect(ui.choices.find("伐木场")).get_center())
	ui.click(ui.tile(23).get_center())
	check(g.cards.links[0] == 23, "free placement in last cell")
	ui.click(ui.tile(0).get_center())
	check(ui.dialog == "manage" and ui.plot == 23, "linked resource opens management")
	ui.click(ui.choice_rect(ui.choices.find("更换资源")).get_center())
	check(not ui.dialog and g.cards.links[0] == 23, "no compatible replacement")
	g.cards.return_source(g, 1)
	g.cards.play(g, 1, 1)
	ui.click(ui.tile(23).get_center())
	ui.click(ui.choice_rect(ui.choices.find("更换资源")).get_center())
	check(ui.dialog == "source", "choose available source")
	ui.queue_redraw()
	await process_frame
	ui.click(ui.tile(1).get_center())
	check(not ui.dialog and g.site_name(23) == "百年古树" and g.site_bonus(23) == 2, "rebind from UI")
	for i in g.BOARD_SIZE:
		check(not ui.tile(i).intersects(ui.row_summary(1)), "upkeep separated from board")
		if i >= g.cards.SITE_COUNT:
			check(ui.tile(i).encloses(ui.job_rect(i)), "job inside building")
	ui.restart_game()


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


func test_random_card_ui(ui):
	ui.game = Village.new(164, true)
	ui.dismiss()
	ui.monthly.reset()
	ui.page = 0
	var g = ui.game
	var d = g.cards
	var shop = g.trade
	var b = shop.offers[0]
	g.stock["木材"] = 30
	ui.click(ui.market.ENTRY.get_center())
	ui.queue_redraw()
	await process_frame
	await process_frame
	check(ui.market.controls.has(["card", b]), "merchant offers actual card")
	ui.click(ui.market.controls[["card", b]].get_center())
	ui.queue_redraw()
	await process_frame
	await process_frame
	check(d.random_count(b) == 1 and g.stock["铜钱"] == 0 and g.stock["木材"] == 30, "merchant grants card, leaves materials")
	check(not ui.market.controls.has(["card", b]), "sold out until next visit")
	ui.click(ui.market.controls[["close"]].get_center())
	ui.click(ui.monthly.filter_rect(2).get_center())
	var entry = ui.monthly.find_rect(ui, "random", "name", b).get_center()
	check(ui.monthly.at(ui, entry).get("name") == b, "actual random card appears in hand")
	await drag(ui, entry, ui.tile(0).get_center())
	check(d.random_count(b) == 1 and not g.buildings[0] and g.stock["木材"] == 30, "invalid placement preserves card")
	g.production.reserve["木材"] = 29
	await drag(ui, entry, ui.tile(17).get_center())
	check(ui.dialog == "spend" and d.random_count(b) == 1, "random placement protects reserved materials")
	ui.click(ui.CANCEL.get_center())
	check(d.random_count(b) == 1 and not g.buildings[17] and g.stock["木材"] == 30, "cancel preserves card and materials")
	g.production.reserve["木材"] = 0
	await drag(ui, entry, ui.tile(17).get_center())
	check(g.buildings[17] == b and not d.random_count(b) and not d.has_building() and g.stock["木材"] == 26, "direct play charges once")
	check(g.demolish(17) and not d.random_count(b) and not d.craft(g, b), "demolish cannot recover one-use card")
	d.grant_random(b, 2)
	check(ui.monthly.filtered(g).size() == 2, "two separate copies in hand")
	check(build_card(g, b, 18) and d.random_count(b) == 1, "first copy")
	check(build_card(g, b, 19) and d.random_total() == 0, "second copy")
	check(not d.craft(g, b), "no third copy")
	ui.restart_game()
	check(ui.game.cards.random_total() == 0 and ui.monthly.filter == 0, "restart clears cards and filter")


func run():
	test_opening()
	test_rules()
	test_logging()
	test_draw()
	test_depletion()
	test_full_resource_row()
	test_zones()
	var wins = []
	for n in 100:
		var turns = playthrough(n)
		check(turns > 0, "full card playthrough " + str(n))
		if turns > 0:
			wins.append(turns)
	print("Card board wins: ", wins.size(), "/100, turns ", wins.min(), "–", wins.max())
	var ui = Main.new()
	root.add_child(ui)
	await test_zone_ui(ui)
	await process_frame
	var g = ui.game
	var d = g.cards
	check(g.card_mode and g.buildings.count("") == 24, "actual start is a card board")
	for i in g.BOARD_SIZE:
		for j in i:
			check(not ui.tile(i).intersects(ui.tile(j)), "separate grid cells")
	check(ui.tile(0).position.y == ui.tile(7).position.y and ui.tile(8).position.y == ui.tile(15).position.y and ui.tile(16).position.y == ui.tile(23).position.y, "three rows of eight")
	check(ui.tile(7).end.y < ui.tile(8).position.y and ui.tile(15).end.y < ui.tile(16).position.y, "resource above two building rows")
	for i in g.BOARD_SIZE:
		check(not ui.tile(i).intersects(ui.orders_panel.ENTRY) and not ui.tile(i).intersects(ui.HAND), "board separate from task button and hand")
	var site = ui.tile(8).get_center()
	var resource = ui.monthly.find_rect(ui, "resource", "index", g.terrain.find("松树林")).get_center()
	check(ui.monthly.visible(ui).size() == 12, "eight resource and four resident cards in unified hand")
	for i in 12:
		for j in i:
			check(not ui.monthly.slot_rect(i).intersects(ui.monthly.slot_rect(j)), "independent poker-style card hit regions")
	await drag(ui, resource, ui.STOCK_BAR.get_center())
	check(g.stock["木材"] == 12 and d.sources.count(-1) == 8, "no direct stock gain")
	ui.click(site)
	check(ui.dialog == "build" and "伐木场" not in ui.choices and "简易厨房" in ui.choices, "non-extraction always available")
	ui.dismiss()
	ui.click(resource)
	ui.click(ui.tile(0).get_center())
	check(g.site_name(0) == "松树林" and g.stock["木材"] == 12, "click resource")
	mouse(ui, ui.tile(0).get_center(), true, MOUSE_BUTTON_RIGHT)
	check(not g.site_name(0), "right click returns resource")
	await drag(ui, resource, ui.tile(0).get_center())
	check(g.site_name(0) == "松树林", "drag resource to acquisition slot")
	g.production.reserve["木材"] = 10
	ui.click(site)
	ui.click(ui.choice_rect(ui.choices.find("伐木场")).get_center())
	check(ui.dialog == "spend", "confirm before consuming protected inventory")
	ui.click(ui.CANCEL.get_center())
	check(g.stock["木材"] == 12 and not d.has_building(), "free cancel")
	ui.click(ui.BUILD_ENTRY.get_center())
	check(ui.dialog == "build" and ui.catalog.section == 0, "independent base building button")
	ui.click(ui.choice_rect(ui.choices.find("伐木场")).get_center())
	ui.click(ui.CONFIRM.get_center())
	check(g.stock["木材"] == 9 and d.has_building() and not g.buildings[8], "paid but not placed")
	var build = ui.monthly.find_rect(ui, "paid", "index", d.BUILDING).get_center()
	await drag(ui, build, ui.tile(0).get_center())
	check(d.has_building() and not g.buildings[0], "no building on source")
	mouse(ui, build, true, MOUSE_BUTTON_RIGHT)
	check(not d.has_building() and g.stock["木材"] == 12, "refund unplaced")
	g.production.reserve["木材"] = 0
	ui.click(site)
	ui.click(ui.choice_rect(0).get_center())
	build = ui.monthly.find_rect(ui, "paid", "index", d.BUILDING).get_center()
	await drag(ui, build, site)
	check(g.buildings[8] == "伐木场" and g.stock["木材"] == 9, "drag building")
	await drag(ui, ui.card(0).get_center(), ui.job_rect(8).get_center())
	check(g.slots[8] == 0, "resident drag job")
	mouse(ui, site, true, MOUSE_BUTTON_RIGHT)
	check(g.slots[8] == -1 and 0 in g.hand, "recall")
	ui.click(ui.tile(17).get_center())
	ui.click(ui.choice_rect(ui.choices.find("简易厨房")).get_center())
	ui.click(ui.monthly.find_rect(ui, "paid", "index", d.BUILDING).get_center())
	ui.click(ui.tile(17).get_center())
	check(g.buildings[17] == "简易厨房", "click placement")
	ui.click(ui.card(g.hand.find(0)).get_center())
	ui.click(ui.job_rect(8).get_center())
	check(g.slots[8] == 0 and g.worker_bonus(8) == 1, "resident job")
	ui.click(ui.END_TURN.get_center())
	await process_frame
	check(g.turns == 1 and g.site_name(8) == "松树林" and d.hand.size() == 8 and g.slots[8] == 0, "new month")
	ui.restart_game()
	ui.click(ui.monthly.find_rect(ui, "resource", "index", 0).get_center())
	mouse(ui, site, true, MOUSE_BUTTON_RIGHT)
	check(ui.monthly.selected.is_empty() and ui.game.cards.sources.count(-1) == 8 and not ui.game.cards.has_building(), "reset and cancel")
	await test_random_card_ui(ui)
	ui.queue_free()
	await process_frame
	print("Card board: ", checks, " checks, ", failures, " failures")
	quit(int(failures > 0))

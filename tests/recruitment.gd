extends SceneTree

const Village = preload("res://game/village.gd")
const Main = preload("res://ui/main.gd")
var failures = 0
var checks = 0


func _initialize():
	call_deferred("run")


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error("Failed: " + label)


func opening(seed_value = 164):
	var g = Village.new(seed_value, true)
	g.cards.play(g, g.terrain.find("松树林"), 0)
	g.cards.craft(g, "伐木场")
	g.cards.play(g, g.cards.BUILDING, 8)
	g.move_unit(0, 8)
	g.stock["粮食"] = 100
	g.stock["木材"] = 100
	g.stock["木板"] = 30
	g.stock["石砖"] = 30
	g.stock["酒水"] = 7
	return g


func advance(g, months):
	for i in months:
		check(g.end_turn(), "valid monthly settlement")


func test_quarter():
	var g = opening()
	var other = opening()
	var initial = g.kinds.duplicate()
	check(g.kinds.size() == 4 and g.waiting.is_empty(), "only initial residents at opening")
	check("招妖幡" not in g.OPTIONS[1] and not g.cards.craft(g, "招妖幡"), "banner entirely retired")
	check(g.quarterly_arrivals().is_empty(), "no duplicate spring arrivals")
	g.move_unit(0, -1)
	check(not g.end_turn() and g.turns == 0 and g.waiting.is_empty(), "failed round cannot award")
	g.move_unit(0, 8)
	advance(g, 2)
	check(g.kinds == initial and g.waiting.is_empty(), "no monthly recruits")
	var before = g.simulate()
	var old_alert = g.alert.totals["入村"]
	check(g.end_turn() and g.turns == 3, "first quarterly boundary")
	check(g.kinds.size() == 6 and g.waiting.size() == 2, "four cards received; only two available beds")
	check(g.stock == before.stock and g.stock["酒水"] == 7, "no food or wine recruitment payment")
	check(g.alert.totals["入村"] == old_alert + 2 and g.simulate().needs.need >= 6, "only actual residents count")
	var arrivals = g.kinds.slice(4) + g.waiting
	check(g.quarterly_arrivals().is_empty() and g.kinds.slice(4) + g.waiting == arrivals, "no repeat draw in same quarter")
	advance(other, 3)
	check(other.kinds.slice(4) + other.waiting == arrivals, "deterministic per map seed")
	var waiting = g.waiting.duplicate()
	check(g.cards.craft(g, "简陋住房") and g.cards.play(g, g.cards.BUILDING, 9), "add housing for waiting cards")
	check(g.kinds.size() == 8 and g.waiting.is_empty() and g.kinds.slice(6) == waiting, "queued cards become residents in arrival order")
	check(g.hand.has(6) and g.hand.has(7), "admitted workers are available in hand")
	advance(g, 3)
	check(g.turns == 6 and g.waiting.size() == 4 and g.kinds.size() == 8, "exactly four each quarter even at capacity")
	var total = g.kinds.size() + g.waiting.size()
	check(not g.demolish(9) and g.kinds.size() + g.waiting.size() == total, "beds protected")
	g.morale.points = g.orders.goal
	check(g.quarterly_arrivals().is_empty() and not g.end_turn(), "no arrivals after victory")
	var seen = {}
	for seed_value in 24:
		var fresh = Village.new(seed_value, true)
		fresh.turns = 3
		var cards = fresh.quarterly_arrivals()
		check(cards.size() == 4 and cards.all(func(k): return k >= 0 and k < fresh.YAO.size()), "valid quarterly species")
		for kind in cards:
			seen[kind] = true
	check(seen.size() == 8, "all eight species can arrive")


func test_hand():
	var ui = Main.new()
	ui.game = opening()
	var g = ui.game
	root.add_child(ui)
	await process_frame
	# Placed map card and assigned worker are not duplicated in the hand.
	var all = ui.monthly.entries(g)
	check(all.size() == 10 and all.filter(func(c): return c.type == "resource").size() == 7, "only unplayed resource and idle employee cards")
	advance(g, 3)
	ui.click(ui.monthly.filter_rect(3).get_center())
	var list = ui.monthly.visible(ui)
	check(list.size() == 7 and list.filter(func(c): return c.type == "waiting").size() == 2, "all arriving cards visible, including two bedless")
	var waiting_rect = ui.monthly.find_rect(ui, "waiting", "index", 0)
	var before = g.slots.duplicate()
	ui.click(waiting_rect.get_center())
	ui.click(ui.tile(8).get_center())
	check(g.slots == before and g.waiting.size() == 2, "waiting card cannot be assigned")
	ui.dismiss()
	ui.click(ui.BUILD_ENTRY.get_center())
	check(ui.dialog == "build" and ui.catalog.section == 0, "distinct build button opens basic choices")
	ui.click(ui.choice_rect(ui.choices.find("简陋住房")).get_center())
	var paid = ui.monthly.find_rect(ui, "paid", "index", g.cards.BUILDING)
	check(paid.has_area(), "constructed card appears in building hand")
	ui.click(paid.get_center())
	ui.click(ui.tile(9).get_center())
	check(g.kinds.size() == 8 and g.waiting.is_empty(), "housing plays and waiting cards admit")
	ui.click(ui.monthly.filter_rect(3).get_center())
	check(ui.monthly.visible(ui).size() == 7, "all idle residents remain in hand")
	ui.queue_redraw()
	await process_frame
	ui.queue_free()
	await process_frame


func run():
	test_quarter()
	await test_hand()
	print("Quarterly recruitment / unified hand: ", checks, " checks, ", failures, " failures")
	quit(int(failures > 0))

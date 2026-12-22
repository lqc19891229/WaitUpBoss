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


func build(g, label, plot):
	return g.cards.craft(g, label) and g.cards.play(g, g.cards.BUILDING, plot)


func opening():
	var g = Village.new(164, true)
	g.cards.play(g, g.terrain.find("松树林"), 0)
	check(build(g, "伐木场", 8), "logging")
	g.move_unit(0, 8)
	return g


func supplied(g):
	g.stock["木材"] = 50
	g.stock["熟食"] = 100
	g.stock["木板"] = 20
	g.stock["酒水"] = 10
	g.stock["陶器"] = 10
	g.stock["野果"] = 10
	g.stock["灵草"] = 10
	check(build(g, "简陋住房", 9), "comfort house")
	for kind in g.kinds:
		g.morale.supply[kind] = true


func run():
	var g = opening()
	var m = g.morale
	var normal = g.simulate().details[8].amount
	m.values[0] = m.HIGH
	check(g.simulate().details[8].amount == normal + 1, "high mood increases output")
	m.values[0] = m.LOW - 1
	check(g.simulate().details[8].amount == normal - 1, "low mood decreases output")
	m.values[0] = m.BASE[0]
	supplied(g)
	g.production.reserve["酒水"] = 10
	var before = g.stock.duplicate()
	var values = m.values.duplicate()
	var p = g.simulate()
	check(p == g.simulate() and g.stock == before and m.values == values, "pure repeated preview")
	check(not p.morale.spent.has("酒水") and p.stock["酒水"] == 10, "reserve protected")
	g.production.reserve["酒水"] = 0
	p = g.simulate()
	check(p.morale.spent["酒水"] >= 1 and p.morale.groups[0].preference == 12, "optional supply for species")
	check(g.end_turn() and g.stock == p.stock and m.values == p.morale.values, "preview commits once")
	check(m.values[0] <= m.BASE[0] + m.RISE, "monthly rise bounded")
	g = opening()
	m = g.morale
	g.move_unit(0, -1)
	m.values[0] = 0
	m.low_months[0] = m.LEAVE_MONTHS - 1
	check(not g.end_turn() and m.values[0] == 0 and m.low_months[0] == m.LEAVE_MONTHS - 1, "empty turn no departure")
	g.move_unit(0, 8)
	# Distinct same-species IDs, preferred idle departure. Subsequent IDs are remapped.
	g.add_unit(0)
	g.add_unit(3)
	check(build(g, "简易工坊", 10), "second worker plot")
	g.move_unit(5, 10)
	for key in g.production.FOODS:
		g.stock[key] = 0
		g.production.edible[key] = false
	p = g.simulate()
	check(p.morale.departures == [4] and g.kinds.size() == 6, "departure preview")
	check(g.end_turn() and g.kinds.size() == 5 and g.slots[8] == 0 and g.slots[10] == 4 and g.kinds[4] == 3, "departure removes idle and remaps slots")
	check(m.low_months[0] == 0 and 4 not in g.hand, "departure timer and no ghost cards")
	g = opening()
	# A sustained collapse can end the run; losing population is not a free way to remove hunger.
	for id in [3, 2, 1]:
		g.remove_unit(id)
	g.morale.values[0] = 0
	g.morale.low_months[0] = 2
	for food in g.production.FOODS:
		g.stock[food] = 0
		g.production.edible[food] = false
	check(g.simulate().morale.departures == [0], "final resident departure preview")
	check(g.end_turn() and g.lost() and g.kinds.is_empty() and g.locked() and not g.cards.hand, "all leave defeat")
	g = opening()
	m = g.morale
	supplied(g)
	for k in g.kinds:
		m.values[k] = 95
	m.goodwill = m.threshold() - 1
	p = g.simulate()
	check(p.morale.earned == 1 and p.morale.points == 1 and m.points == 0, "high morale predicts progress")
	check(g.end_turn() and g.victory_progress() == 1 and g.orders.completed.is_empty() and m.points == 1, "progress without task rewards")
	check(m.threshold() == 10 and g.cards.random_total() == 0, "rising threshold and no building reward")
	m.points = 4
	m.goodwill = m.threshold() - 1
	for k in g.kinds:
		m.values[k] = 95
	check(g.final_ready(g.simulate()), "morale can win on last month preview")
	check(g.end_turn() and g.won() and g.locked() and g.profile.wins == 1, "morale-only victory and profile")
	check(not g.end_turn() and g.profile.wins == 1 and not g.cards.hand, "victory once")
	g = opening()
	m = g.morale
	m.points = 4
	g.orders.accept(g, 0)
	for b in ["稻田", "采石场"]:
		var slot = g.cards.sources.find(-1)
		var land = g.terrain.find("肥沃土地" if b == "稻田" else "岩石群")
		if land < 0:
			b = "果园"
			land = g.terrain.find("野果丛")
		g.cards.play(g, land, slot)
		check(build(g, b, g.cards.SITE_COUNT + slot), "task building " + b)
	check(g.orders.ready(g) and g.orders.claim(g) and g.won() and g.profile.wins == 1, "mixed task and morale victory")
	# UI click and toggle use the same actual state as production.
	var ui = Main.new()
	root.add_child(ui)
	ui.game = opening()
	ui.click(ui.MORALE_ENTRY.get_center())
	check(ui.dialog == "morale", "board morale button")
	ui.queue_redraw()
	await process_frame
	var action = ["favor", 0]
	check(action in ui.panel.controls, "species supply control")
	ui.panel.click(ui, ui.panel.controls[action].get_center())
	check(ui.game.morale.supply[0], "toggle supply")
	ui.queue_free()
	print("Morale: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

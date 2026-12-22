extends SceneTree

const Village = preload("res://game/village.gd")
const Profile = preload("res://game/king_profile.gd")
const Main = preload("res://ui/main.gd")
const Fixture = preload("res://tests/fixture.gd")
var failures = 0
var checks = 0


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize():
	call_deferred("run")


func test_deal():
	var seen = {}
	for seed_value in 100:
		var g = Village.new(seed_value, true)
		var o = g.orders
		var other = Village.new(seed_value, true).orders
		check(o.offers == other.offers and o.building_rewards == other.building_rewards, "seeded orders and random rewards")
		check(o.building_rewards.size() == 4 and o.building_rewards.all(func(b): return g.Buildings.is_random(b)), "four valid card rewards")
		check(o.offers.size() == o.goal and not o.current(), "five stages")
		for pair in o.offers:
			check(pair.size() == 2 and pair[0] != pair[1], "two different offers")
			for order in pair:
				seen[order.name] = true
				for key in order.reward:
					check(key in g.stock, "reward is usable")
				if order.type in ["生产", "交付"]:
					for key in order.goals:
						check(key in g.stock, "resource exists")
	check(seen.size() == 18, "all variants appear")


func test_progress():
	var g = Fixture.village()
	var o = g.orders
	check(not o.claim(g) and not o.accept(g, 2), "bad selection")
	g.stock["粮食"] = 24
	g.move_unit(0, 0)
	g.end_turn()
	check(not o.progress, "no progress before acceptance")
	o.accept(g, 1)
	var key = o.current().goals.keys()[0]
	g.stock[key] = 100
	check(not o.ready(g), "stock is not production")
	if key == "石材":
		g.build(3, "采石场")
		g.move_unit(0, 3)
	var preview = g.simulate()
	check(g.simulate() == preview and not o.progress, "previews do not advance orders")
	check(g.end_turn() and o.progress[key] == preview.outputs[0][key], "count gross production once")
	check(not o.accept(g, 1) and o.progress[key] > 0, "same selection retains count")
	o.accept(g, 0)
	check(not o.progress and o.ready(g), "switch clears counters and checks existing buildings")
	var stock = g.stock["木材"]
	var reward = o.reward_card()
	var held = g.cards.random_count(reward)
	check(o.claim(g) and g.stock["木材"] == stock + 6 and g.kinds.size() == 5 and g.cards.random_count(reward) == held + 1, "reward immediately includes one random card")
	check(not o.claim(g) and g.stock["木材"] == stock + 6 and g.cards.random_count(reward) == held + 1, "no duplicate claim")
	o.accept(g, 0)
	g.stock["粮食"] = 100
	g.move_unit(1, 13)
	g.end_turn()
	check(o.progress["熟食"] == 6 and g.stock["熟食"] == 1, "meals consumed still count")
	g = Fixture.village()
	o = g.orders
	o.completed.append("开山立寨")
	o.offers[1][1] = o.STAGES[1][1]
	o.accept(g, 1)
	g.stock["粮食"] = 8
	g.move_unit(0, 0)
	for j in 2:
		g.end_turn()
	check(o.progress["吃饱取暖"] == 2, "two fed months")
	g.end_turn()
	check(o.progress["吃饱取暖"] == 0, "shortfall breaks streak")
	g.stock["熟食"] = 30
	for j in 5:
		g.end_turn()
	check(o.ready(g) and o.claim(g), "complete streak")
	o.accept(g, 0)
	g.stock["木板"] = 6
	g.stock["石砖"] = 3
	check(not o.claim(g) and g.stock["木板"] == 6, "incomplete delivery is atomic")
	g.stock["石砖"] += 1
	check(o.claim(g) and not g.stock["木板"] and not g.stock["石砖"], "deduct once")
	o.accept(g, 0)
	g.stock["木板"] = 6
	g.stock["石砖"] = 2
	g.upgrade(0)
	g.upgrade(2)
	check(o.ready(g) and g.demolish(2) and not o.claim(g), "revalidate buildings at submission")


func test_growth():
	var path = "user://test_growth_%d.cfg" % OS.get_process_id()
	var profile = Profile.new(path)
	for n in 4:
		var g = Village.new(42, true, profile)
		check(g.stock["木材"] == (15 if n >= 1 else 12), "starting wood")
		check(g.stock["粮食"] == (12 if n >= 2 else 6), "starting food")
		check(g.stock["铜钱"] == (12 if n >= 3 else 8), "starting money")
		check(g.orders.completed.is_empty() and g.orders.selected == -1, "fresh run")
		Fixture.final_order(g)
		var before = g.stock.duplicate()
		check(Fixture.complete(g) and g.won() and before == g.stock, "win bonus deferred")
		check(not g.orders.claim(g) and not g.orders.accept(g, 0), "win locks rewards")
		profile = Profile.new(path)
		check(not profile.error and profile.wins == n + 1, "reload from disk")
	var lost = Village.new(12, false, profile)
	lost.move_unit(0, lost.buildings.find("伐木场"))
	lost.alert.record("新建", 100, 0)
	for i in 3:
		lost.end_turn()
	check(lost.lost() and Profile.new(path).wins == 4, "defeat preserves progress")
	var corrupt = ConfigFile.new()
	corrupt.set_value("king", "wins", -1)
	corrupt.save(path)
	var safe = Profile.new(path)
	check(safe.wins == 0 and not safe.error.is_empty(), "invalid data cannot grant powers")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func run():
	test_deal()
	test_progress()
	test_growth()
	var ui = Main.new()
	ui.profile = Profile.new()
	ui.restart_game()
	root.add_child(ui)
	await process_frame
	var g = ui.game
	var panel = ui.orders_panel
	for j in 2:
		for i in g.BOARD_SIZE:
			check(not panel.ENTRY.intersects(ui.tile(i)), "task entry outside grid")
	check(ui.dialog == "", "tasks hidden by default")
	ui.click(panel.ENTRY.get_center())
	check(ui.dialog == "orders", "open task panel")
	ui.click(panel.card(1).get_center())
	ui.click(panel.card(0).get_center())
	await process_frame
	check(ui.dialog == "switch_order", "confirm change")
	ui.click(ui.CANCEL.get_center())
	check(g.orders.selected == 1, "cancel keeps progress")
	ui.click(panel.card(0).get_center())
	ui.click(ui.CONFIRM.get_center())
	check(g.orders.selected == 0, "switch")
	g.orders.completed = ["开山立寨", "灶火不息"]
	g.stock["木板"] = 6
	g.stock["石砖"] = 4
	g.production.reserve["木板"] = 1
	ui.click(panel.card(0).get_center())
	check(ui.dialog == "spend", "confirm protected materials")
	ui.click(ui.CANCEL.get_center())
	check(g.stock["木板"] == 6 and g.orders.ready(g), "cancel spends nothing")
	ui.click(panel.card(0).get_center())
	ui.click(ui.CONFIRM.get_center())
	check(not g.stock["木板"] and g.orders.completed.size() == 3, "submit delivery")
	Fixture.final_order(g)
	g.orders.progress = {"熟食": 60, "木板": 12}
	ui.click(panel.card(0).get_center())
	check(g.won() and ui.profile.wins == 1, "victory via UI")
	ui.click(panel.TASK_CLOSE.get_center())
	ui.click(panel.GROWTH.get_center())
	ui.queue_redraw()
	await process_frame
	await process_frame
	check(ui.dialog == "growth", "view powers after win")
	ui.click(panel.CLOSE.get_center())
	ui.restart_game()
	check(ui.game.stock["木材"] == 15 and not ui.game.orders.completed, "persistent power after restart")
	ui.queue_free()
	await process_frame
	print("Order checks: ", checks, ", failures: ", failures)
	quit(int(failures > 0))

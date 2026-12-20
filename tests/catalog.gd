extends SceneTree

const Village = preload("res://game/village.gd")
const Fixture = preload("res://tests/fixture.gd")
const Main = preload("res://ui/main.gd")
const Weather = preload("res://data/weather.gd")

var failures = 0
var checks = 0


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error("Failed: " + label)


func _initialize():
	call_deferred("run")


func test_openings():
	var absent = {}
	for n in 100:
		var g = Village.new(n)
		var farm = maxi(g.buildings.find("果园"), g.buildings.find("稻田"))
		g.move_unit(0, g.buildings.find("伐木场"))
		g.move_unit(1, farm)
		g.move_unit(2, 13)
		g.move_unit(3, 18)
		var result = g.simulate()
		check(result.details[13].amount == 6 and result.needs.fed == 4, "starter meal %d" % n)
		var counts = [0, 0, 0, 0]
		var basic = 0
		for row in 4:
			for b in Village.OPTIONS[row]:
				if b in g.trade.deck:
					counts[row] += 1
				elif b in g.Trade.BLUEPRINTS:
					absent[b] = true
					check(g.trade.source(b) == "本局不售" and not g.trade.buy_plan(g, b), "absent plan")
				else:
					basic += 1
					check(g.trade.unlocked(b), "basic " + b)
		check(basic == 12 and counts == [0, 1, 6, 2], "balanced selection")
	check(absent.size() == 12, "all plans rotate between runs")


func test_meals():
	var g = Fixture.village()
	g.stock["木板"] = 12
	g.stock["石砖"] = 8
	g.stock["熟食"] = 5
	check(g.build(18, "灵膳坊"), "convert to feast hall")
	g.move_unit(0, 18)
	g.production.pin(18, "灵膳")
	check(g.simulate().details[18].status == "优先留饭", "protect four meals")
	check(g.build(8, "食堂"), "build canteen")
	var preview = g.simulate()
	check(preview.details[18].amount == 3 and preview.needs.shared == 1, "share after production")
	check(preview.needs.fed == 4 and preview.needs.used == {"熟食": 3}, "three meals feed four")
	check(g.build(9, "食堂") and g.shared_meals() == 2, "stack canteens")
	g.add_unit(6)
	g.move_unit(4, 8)
	check(g.shared_meals() == 3, "mouse helps canteen")
	preview = g.simulate()
	check(preview.needs.fed == 5 and preview.needs.shared == 2, "odd population")
	check(g.end_turn() and preview.stock == g.stock, "commit shared meal")
	g.move_unit(0, 0)
	g.stock["熟食"] = 1
	preview = g.simulate()
	check(preview.needs.fed == 2 and preview.needs.next_penalty == 1, "limited food")
	g.production.edible["熟食"] = false
	preview = g.simulate()
	check(preview.needs.fed == 0 and preview.needs.shared == 0 and preview.stock["熟食"] == 1, "forbidden meal")


func test_advanced():
	var g = Fixture.village()
	g.stock["木板"] = 6
	g.stock["石砖"] = 4
	g.stock["粮食"] = 2
	g.stock["灵草"] = 1
	check(g.build(13, "大厨房") and g.build(18, "灵膳坊"), "upgrade food route")
	g.move_unit(0, 13)
	g.move_unit(1, 18)
	g.move_unit(2, 19)
	var result = g.simulate()
	check(result.active == [13, 18, 19] and result.stock["熟食"] == 3, "herbal meal into feast")
	check(result.stock["灵力"] == 2 and result.stock["贡品"] == 2, "feast into spirit")
	check(g.end_turn() and g.stock == result.stock, "settle feast")
	var eclipse = Weather.report("天狗食日", 1, 1, 80)
	var final_month = Weather.calamity(1, 1, 1)
	for b in ["简易贡品坊", "灵膳坊", "仙酿坊", "炼丹房"]:
		check(eclipse.output[b] == -1 and final_month.output[b] == -1, "tribute weather " + b)
	check(eclipse.output["祭坛"] == -2 and "祭坛" not in final_month.output, "altar exception")
	check(g.Seasons.bonus("大厨房", 2) == 1 and final_month.output["大厨房"] == -1, "kitchen weather")


func test_guide():
	var ui = Main.new()
	ui.game = Village.new(42)
	root.add_child(ui)
	var g = ui.game
	var guide = ui.catalog
	var before = g.stock.duplicate()
	ui.click(guide.ENTRY.get_center())
	check(ui.dialog == "catalog", "independent guide")
	var visited = {}
	for row in 4:
		ui.click(guide.tab_rect(row).get_center())
		for j in g.OPTIONS[row].size():
			ui.click(guide.item(j).get_center())
			var b = g.OPTIONS[row][j]
			check(guide.selected == b, "select " + b)
			visited[b] = true
			await process_frame
	ui.click(guide.CLOSE.get_center())
	check(not ui.dialog and visited.size() == 24 and before == g.stock, "read-only guide")
	ui.click(ui.tile(14).get_center())
	check(ui.choices == ["简易厨房", "简易工坊"], "basic tab")
	ui.click(guide.tab_rect(1).get_center())
	check(ui.choices.is_empty(), "no learned plans")
	ui.click(guide.tab_rect(2).get_center())
	var unavailable = ""
	for b in ui.choices:
		if b not in g.trade.deck:
			unavailable = b
	check(unavailable != "", "unavailable workshop visible")
	ui.click(ui.choice_rect(ui.choices.find(unavailable)).get_center())
	check(ui.dialog == "catalog" and guide.selected == unavailable, "open unavailable plan")
	ui.click(guide.CLOSE.get_center())
	check(ui.dialog == "build" and ui.plot == 14 and guide.section == 2, "restore tab")
	ui.click(guide.GUIDE.get_center())
	check(ui.dialog == "catalog" and guide.region == 2, "guide from build")
	ui.click(guide.CLOSE.get_center())
	check(g.stock == before and g.turns == 0, "viewing plans is free")
	ui.queue_free()
	await process_frame


func run():
	test_openings()
	test_meals()
	test_advanced()
	await test_guide()
	print("Catalog checks: ", checks, ", failures: ", failures)
	quit(failures)

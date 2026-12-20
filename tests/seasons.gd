extends SceneTree

const Fixture = preload("res://tests/fixture.gd")
const Main = preload("res://ui/main.gd")
var failures = 0
var checks = 0


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error("Failed: " + label)


func _initialize():
	call_deferred("run")


func check_calendar():
	var g = Fixture.village()
	g.stock["粮食"] = 96
	check(not g.end_turn() and g.turns == 0, "idle village stays in January")
	g.move_unit(0, 0)
	var burned = 0
	for elapsed in 24:
		var before = g.stock.duplicate()
		var forecast = g.simulate()
		var c = forecast.calendar
		var m = elapsed % 12 + 1
		check(g.stock == before and g.turns == elapsed, "preview is read-only")
		check(c.year == elapsed / 12 + 1 and c.month == m, "year and month")
		check(c.name == ["春季", "夏季", "秋季", "冬季"][(m - 1) / 3], "season")
		check(c.until_winter == maxi(0, 10 - m), "winter countdown")
		check(c.winter_months == mini(3, 13 - m) and c.winter_fuel == 3 * c.winter_months, "winter months including current")
		var fuel = 3 if m >= 10 else 1
		check(forecast.needs.fuel == fuel and forecast.needs.due == fuel, "firewood")
		burned += forecast.needs.fuel
		check(g.end_turn() and g.stock == forecast.stock and g.turns == elapsed + 1, "settlement")
		check(g.stock["粮食"] == 96 - (elapsed + 1) * 4, "year-round rations")
		if m == 12:
			check(burned == 18, "annual fuel")
			burned = 0
	check(g.calendar().year == 3 and g.calendar().month == 1, "new year")
	g.level = 4
	g.stock["灵力"] = 30
	g.unseal()
	check(g.won() and g.calendar().date == "第 2 年 · 12 月", "victory date")
	check(not g.end_turn() and g.turns == 24, "won game stops")


func check_yields():
	# 一级普通地块，无专长。按春夏秋冬直接检查实产。
	var outputs = {
		0: [3, 4, 3, 2], 1: [3, 5, 4, 1], 2: [4, 3, 5, 1],
		3: [2, 3, 2, 1], 4: [4, 3, 2, 1], 13: [6, 6, 7, 6],
		14: [2, 2, 3, 2], 15: [2, 2, 2, 2], 18: [1, 1, 1, 1], 19: [2, 2, 2, 2]
	}
	for i in outputs:
		var g = Fixture.village()
		g.stock["木材"] = 50
		g.stock["木板"] = 3
		g.stock["石砖"] = 2
		g.stock["粮食"] = 10
		g.stock["贡品"] = 1
		var build = {3: "采石场", 4: "采药棚", 14: "酿酒坊", 15: "锯木坊"}
		if i in build:
			check(g.build(i, build[i]), "build " + build[i])
		g.move_unit(1 if i == 19 else 3, i)
		for season in 4:
			g.turns = 3 * season
			var preview = g.simulate()
			check(preview.details[i].amount == outputs[i][season], g.buildings[i] + preview.calendar.name)
			if i == 13 or i == 14:
				var grain_used = 4 if i == 13 else 7  # 厨房先吃熟食，酒坊需另留 4 粮。
				check(preview.delta["粮食"] == -grain_used, "recipe and ration order")
				g.production.penalty = 2
				check(g.simulate().details[i].amount == maxi(1, outputs[i][season] - 2), "shortage floor")
				g.production.penalty = 0
	var g = Fixture.village()
	g.terrain[0] = "百年古树"
	g.stock["木板"] = 3
	g.stock["石砖"] = 1
	g.upgrade(0)
	g.move_unit(0, 0)
	g.turns = 9
	var winter = g.simulate()
	check(winter.details[0].amount == 6, "tier + terrain + specialty + winter")
	check(winter.delta["灵草"] == 1, "byproduct unchanged")


func run():
	check_calendar()
	check_yields()
	var ui = Main.new()
	root.add_child(ui)
	ui.game = Fixture.village()
	ui.game.turns = 8
	ui.click(ui.CALENDAR.get_center())
	await process_frame
	await process_frame
	check(ui.dialog == "calendar" and ui.panel.controls.has(["upkeep"]), "open calendar")
	if ui.panel.controls.has(["upkeep"]):
		ui.click(ui.panel.controls[["upkeep"]].get_center())
		check(ui.dialog == "upkeep" and ui.game.turns == 8, "inspect upkeep without advancing")
	ui.queue_free()
	print("Season checks: ", checks, ", failures: ", failures)
	quit(1 if failures else 0)

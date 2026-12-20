extends SceneTree

const Fixture = preload("res://tests/fixture.gd")
const Village = preload("res://game/village.gd")
const Weather = preload("res://data/weather.gd")
const Management = preload("res://ui/management.gd")
var checks = 0
var failures = 0


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize():
	test_rates()
	test_forecasts()
	test_batches()
	test_winter()
	test_final()
	print("Weather checks: ", checks, ", failures: ", failures)
	quit(1 if failures else 0)


func test_rates():
	var expected = [[60, 40, 0], [55, 20, 25], [40, 10, 50], [25, 0, 75], [0, 0, 100]]
	for value in 100:
		var counts = [0, 0, 0]
		for roll in 100:
			counts[Weather.category(value, roll)] += 1
		check(counts == expected[value / 20], "probability at %d" % value)
	var seen = {}
	for level in 5:
		for season in 4:
			for n in 200:
				var w = Weather.forecast(n, season, season, Village.Seasons.FUEL[season], level * 20)
				check(w.tier <= level and (level < 4 or w.adverse), "disaster threshold")
				check(Weather.RULES[w.name].get("season", season) == season, "season restriction")
				if not w.adverse and w.name != "普通天气":
					check(level < 3 and w.name in Weather.BENEFITS[season], "eligible benefit")
				seen[w.name] = true
	check(seen.size() == 27, "normal, eight benefits and eighteen disasters")


func test_forecasts():
	for n in 32:
		var g = Village.new(n)
		var same = Village.new(n)
		var before = g.calendar()
		check(not g.end_turn() and g.calendar() == before, "idle forecast")
		g.move_unit(0, g.buildings.find("伐木场"))
		same.move_unit(1, same.buildings.find("伐木场"))
		g.stock["熟食"] = 200
		g.stock["木材"] = 200
		for month in 36:
			var cal = g.calendar()
			check(cal == same.calendar(), "same seed despite different actions")
			check(cal.remaining == 3 - month % 3, "time until forecast")
			check(cal.winter_known == (month % 12 >= 6), "winter forecast horizon")
			check(cal.forecast.season == (cal.season + 1) % 4, "next season")
			var preview = g.simulate()
			check(preview.calendar == cal and g.simulate() == preview, "stable preview")
			check(g.end_turn() and g.stock == preview.stock, "commit preview")
			check(same.end_turn(), "second village advances")
			var after = g.calendar()
			if cal.remaining == 1:
				check(cal.forecast == after.weather, "forecast becomes current, including new year")
			else:
				check(cal.weather == after.weather and cal.forecast == after.forecast, "stable quarter")
	var g = Fixture.village()
	var initial = g.calendar()
	g.alert.record("新建", 78, 0)
	g.stock["灵力"] = 6
	g.stock["熟食"] = 50
	g.move_unit(0, 0)
	check(initial == g.calendar(), "threshold crossing keeps current and next")
	for month in 3:
		check(g.end_turn(), "advance spring")
	var summer = g.calendar()
	check(summer.weather == initial.forecast, "published summer unchanged")
	check(summer.forecast.alert == 80 and summer.forecast.adverse, "season gain before forecast")
	check(g.hide_aura(1) and g.alert.value == 75 and summer == g.calendar(), "hide cannot reroll")
	for month in 3:
		check(g.end_turn(), "advance summer")
	check(g.calendar().weather == summer.forecast and g.calendar().forecast.alert == 77, "hide affects future forecast")


func test_batches():
	# 由狐狸精逐格开工，只有祭坛享受其专长。以下是未计季节和天气时的产量。
	var base = {0: 3, 1: 3, 2: 3, 3: 2, 4: 2, 13: 6, 14: 2, 15: 2, 16: 2, 17: 3, 18: 2, 19: 3}
	var mountain = {0: -1, 1: -1, 2: -1, 3: -1, 4: -1}
	var shops = {13: -1, 14: -1, 15: -1, 16: -1, 17: -1}
	var mixed = shops.merged({18: -1, 19: -1})
	var cases = {
		"春雨绵绵": {2: 1}, "百花齐放": {1: 1, 4: 1}, "雨水充沛": {1: 1, 2: 1},
		"草木繁茂": {0: 1}, "五谷丰登": {2: 2}, "灵气涌动": {19: 1},
		"秋高气爽": {13: 1, 14: 1, 15: 1, 16: 1, 17: 1},
		"连绵阴雨": {0: -1}, "山间迷雾": {3: -1}, "烈日炎炎": {2: -1},
		"山洪": {0: -1, 3: -1}, "大旱": {2: -2, 4: -1}, "蝗灾": {1: -1, 2: -1},
		"天雷降世": shops, "遮天蔽日": mountain, "天火焚山": {0: -2},
		"灵气紊乱": {19: -1}, "腐蚀酸雨": {15: -1, 16: -1, 17: -1},
		"九天雷劫": mixed, "千里冰封": mountain, "天狗食日": {18: -1, 19: -2},
		"天地异变": mixed.merged(mountain)
	}
	var management = Management.new()
	var g = Fixture.village()
	for key in ["木材", "石材", "木板", "石砖", "熟食", "粮食", "贡品"]:
		g.stock[key] = 50
	var buildings = {3: "采石场", 4: "采药棚", 14: "酿酒坊", 15: "锯木坊", 16: "石匠坊", 17: "木器坊"}
	for i in buildings:
		check(g.build(i, buildings[i]), "build " + buildings[i])
	for season in 4:
		g.turns = 3 * season
		for n in 400:
			g.map_seed = n
			g.forecast_alerts[season] = 0 if n < 50 else 80
			var name = g.calendar().weather.name
			if not cases.has(name):
				continue
			for i in base:
				g.move_unit(3, i)
				var step = g.simulate().details[i]
				var amount = maxi(1, base[i] + Village.Seasons.bonus(g.buildings[i], season) + cases[name].get(i, 0))
				check(step.amount == amount, name + " " + g.buildings[i])
				var label = management.effect(g, g.buildings[i], step.key, 0, g.worker_bonus(i))
				check(label.ends_with("%d%s" % [amount, g.Recipes.BOOK[step.key].product]), "upgrade panel")
				if i == 13:
					g.production.penalty = 2
					check(g.simulate().details[i].amount == amount - 2, "season + weather − shortage")
					g.production.penalty = 0
				if i == 1 and name == "百花齐放":
					g.terrain[i] = "灵桃林"
					var fruit = g.simulate()
					check(fruit.details[i].amount == 5 and fruit.delta["灵草"] == 1, "fixed byproduct")
					g.terrain[i] = "野果丛"
			if name == "天火焚山":
				check(g.simulate().needs.due == 2, "summer firewood")
			cases.erase(name)
	check(cases.is_empty(), "tested all weather output rules")


func test_winter():
	var rates = {"暖冬": 2, "普通天气": 3, "灵气涌动": 3, "寒风侵袭": 4, "暴雪": 5, "千里冰封": 5, "三昧真火": 6}
	for n in 256:
		var g = Fixture.village()
		g.map_seed = n
		g.turns = 8
		g.forecast_alerts[3] = 0 if n < 32 else 80
		var autumn = g.calendar()
		var name = autumn.forecast.name
		if not rates.has(name):
			continue
		var extra = 2 if name == "三昧真火" else 0
		var rate = rates[name]
		check(autumn.fuel == 1 and autumn.winter_fuel == rate * 3, "September estimate")
		check(autumn.winter_food_extra == 3 * extra, "additional food estimate")
		g.stock["木材"] = rate * 3  # 九月烧 1 木，十二月恰好缺 1 木。
		g.stock["熟食"] = 16 + 3 * extra
		g.move_unit(1, 2)
		g.end_turn()
		for month in 3:
			var preview = g.simulate()
			check(preview.calendar.winter_fuel == (3 - month) * rate, "remaining winter fuel")
			check(preview.needs.due == rate and preview.needs.need == 4 + extra, "monthly upkeep")
			check(g.end_turn() and g.stock == preview.stock, "winter settlement")
			check(g.production.penalty == int(month == 2), "shortage only in December")
		check(g.stock["木材"] == 0 and g.stock["熟食"] == 0 and g.calendar().fuel == 1, "January reset")
		if extra:
			var fire = Fixture.village()
			fire.turns = 9
			fire.forecast_alerts[3] = 80
			fire.map_seed = n
			fire.stock["熟食"] = 7
			fire.move_unit(3, 18)
			fire.production.pin(18, "美食贡品")
			check(fire.simulate().details[18].status == "优先留饭", "protect extra meals")
		rates.erase(name)
	check(rates.is_empty(), "all winter forecasts")


func test_final():
	var g = Fixture.village()
	g.turns = 8
	g.map_seed = 51
	g.forecast_alerts = {2: 60, 3: 80}
	for key in ["木材", "粮食", "熟食", "贡品"]:
		g.stock[key] = 50
	g.alert.record("新建", 100, g.turns)
	check(not g.end_turn() and g.calendar().final_left == 3, "idle month does not advance calamity")
	for i in 4:
		g.move_unit(i, [0, 13, 18, 19][i])
	for stage in 3:
		var result = g.simulate()
		var cal = result.calendar
		check(cal.weather.name == "九重天劫" and cal.final_left == 3 - stage, "calamity replaces weather")
		check(cal.final_fuel == [7, 6, 3][stage] and result.needs.need == 4, "cross-season upkeep")
		check(result.details[0].amount == [3, 2, 2][stage], "mountain from first month")
		check(result.details[13].amount == [7, 5, 5][stage], "workshop from second month")
		check(result.details[18].amount == [2, 2, 1][stage], "tribute in third month")
		check(result.details[19].amount == 3, "altar unaffected by calamity")
		check(g.end_turn() and g.stock == result.stock, "calamity settlement")
		if stage < 2:
			check(g.calendar().weather == cal.forecast, "next month's warning")
		else:
			check(cal.forecast.is_empty() and g.lost() and g.calendar() == cal, "final month frozen")

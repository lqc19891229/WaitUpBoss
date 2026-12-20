extends SceneTree

const Fixture = preload("res://tests/fixture.gd")
const Village = preload("res://game/village.gd")
const Main = preload("res://ui/main.gd")
var failures = 0
var assertions = 0


func check(ok, label):
	assertions += 1
	if not ok:
		failures += 1
		push_error("Failed: " + label)


func _initialize():
	call_deferred("run")


func test_offerings():
	var cases = {
		"精装贡品": [{"熟食": 3, "木桶": 1}, 4],
		"陶封贡品": [{"陶器": 1, "酒水": 2}, 5],
		"百年佳酿": [{"酒水": 3, "木桶": 1}, 6],
		"山果贡品": [{"野果": 4}, 1],
		"五谷贡品": [{"粮食": 4}, 1],
		"灵草贡品": [{"灵草": 3}, 2],
		"美食贡品": [{"熟食": 3}, 2],
		"美酒贡品": [{"酒水": 2}, 3],
		"酒肉贡品": [{"熟食": 2, "酒水": 1}, 4],
		"丰盛贡品": [{"熟食": 3, "酒水": 2, "野果": 2}, 6]
	}
	for key in cases:
		var g = Fixture.village()
		g.production.protect_meals = false
		var inputs = cases[key][0]
		g.move_unit(0, 18)
		g.production.pin(18, key)
		var expected = g.stock.duplicate()
		expected["贡品"] = cases[key][1]
		expected["木材"] -= 1
		for ingredient in inputs:
			g.stock[ingredient] = inputs[ingredient]
		for ingredient in inputs:
			g.stock[ingredient] -= 1
			var before = g.stock.duplicate()
			g.end_turn()
			check(g.stock == before and g.turns == 0, key + " missing " + ingredient)
			g.stock[ingredient] += 1
		check(g.simulate().stock == expected, key + " preview")
		g.end_turn()
		check(g.stock == expected and g.turns == 1, key + " settlement")
	var g = Fixture.village()
	g.move_unit(3, 19)
	g.production.protect_meals = false
	g.stock["熟食"] = 3
	g.stock["酒水"] = 2
	g.stock["野果"] = 4
	var p = g.production
	check(not g.simulate().possible, "altar cannot consume food or wine")
	g.move_unit(0, 18)
	check(g.simulate().stock["贡品"] == 5 and g.simulate().stock["灵力"] == 3, "richest first with fox")
	p.reserve["野果"] = 3
	check(g.simulate().details[18].key == "酒肉贡品", "fallback to combo")
	p.reserve["熟食"] = 2
	check(g.simulate().details[18].key == "美酒贡品", "fallback to wine")
	p.pin(18, "丰盛贡品")
	g.end_turn()
	check(g.turns == 0 and g.stock["酒水"] == 2 and g.stock["熟食"] == 3, "protected combo")
	p.reserve["熟食"] = 0
	p.reserve["野果"] = 0
	p.targets["贡品"] = 5
	check(g.simulate().details[18].amount == 6, "whole tribute batch crosses target")
	p.targets["贡品"] = 0
	p.reserve["贡品"] = 6
	check(g.simulate().details[19].status == "保留贡品", "protect tribute from altar")
	p.reserve["贡品"] = 0
	p.targets["灵力"] = 2
	check(g.simulate().stock["贡品"] == 5 and g.simulate().stock["灵力"] == 3, "specialty crosses target")


func test_industry():
	var g = Fixture.village()
	var p = g.production
	g.stock["木材"] = 12
	g.stock["木板"] = 6
	g.stock["石砖"] = 2
	check(g.build(14, "锯木坊") and g.build(15, "石匠坊"), "workshops need only wood")
	check(g.build(16, "木器坊") and g.build(17, "酿酒坊"), "fill workshop row")
	check(g.stock["木材"] == 4 and g.stock["木板"] == 0 and g.stock["石砖"] == 0, "building costs")
	g.stock["石材"] = 3
	g.stock["野果"] = 3
	g.stock["熟食"] = 6
	g.add_unit(4)
	g.add_unit(5)
	for i in 6:
		g.move_unit(i, [14, 15, 16, 19, 17, 18][i])
	var before = g.stock.duplicate()
	var chain = g.simulate()
	check(chain.active == [14, 15, 16, 17, 18, 19], "one turn from timber to spirit")
	check(chain.outputs[2] == {"木板": 2, "石砖": 2, "木桶": 3, "酒水": 4}, "workshop outputs")
	check(chain.details[17].key == "陈年果酒" and chain.details[18].key == "百年佳酿", "premium route")
	check(chain.stock["木桶"] == 1 and chain.stock["酒水"] == 1, "separate barrels for wine and tribute")
	check(chain.stock["贡品"] == 5 and chain.stock["灵力"] == 3, "altar uses fresh tribute")
	check(chain.stock["木材"] == 1 and chain.stock["石材"] == 1 and chain.needs.next_penalty == 0, "wood shared with fire")
	p.stop_below["木材"] = 5
	var low_wood = g.simulate()
	check(low_wood.active == [18, 19], "wood gate stops workshops but leaves spirit row active")
	for i in [14, 15, 16, 17]:
		check(low_wood.details[i].status == "木材低于5", "workshop reports threshold")
	p.stop_below["木材"] = 0
	p.reserve["木板"] = 1
	var blocked = g.simulate()
	check(blocked.details[16].status == "保留木板" and blocked.details[17].key == "果酒", "ordinary fallback")
	p.reserve["木板"] = 0
	p.reserve["木桶"] = 3
	check(g.simulate().details[17].key == "果酒", "barrel reserve")
	p.reserve["木桶"] = 0
	check(g.move_building(14, 16) and g.simulate().details[14].status == "缺2木板", "order matters")
	check(g.move_building(16, 14) and g.stock == before, "preview and reordering are free")
	check(g.end_turn() and g.stock == chain.stock, "commit entire industrial chain once")


func test_workshop_routes():
	var g = Fixture.village()
	var p = g.production
	check(g.stock["铜钱"] == Village.Trade.START_MONEY and g.build(14, "简易工坊"), "starter workshop without blueprints")
	for key in ["简锯", "刨板", "锯板"]:
		var rank = ["简锯", "刨板", "锯板"].find(key) + 1
		check(g.Recipes.stars(key).length() == rank, "displayed rank " + key)
		check(g.Recipes.inputs(key) == {"木材": 5 - rank}, "material efficiency " + key)
		check(g.Recipes.amount(key) == 2, "equal baseline " + key)
	g.move_unit(1, 14)
	g.stock["木材"] = 5
	g.stock["石材"] = 4
	g.stock["木板"] = 4
	var plan = p.plans[14]
	plan.limits["木板"] = 4
	var step = g.simulate().details[14]
	check(step.key == "简砌" and step.reasons["简锯"] == "已达目标", "plank target allows bricks")
	p.targets["石砖"] = 2
	g.stock["石砖"] = 2
	check(g.simulate().details[14].key == "简桶", "barrels remain available")
	p.reserve["木板"] = 1
	check(not g.simulate().possible, "other product respects reserved inputs")
	p.pin(14, "简砌")
	check(not g.simulate().possible, "pinned product at target stops")
	check(g.upgrade(14) and g.move_building(14, 15), "relocate multi-product building")
	check(p.plans[15].limits == {"木板": 4} and p.plans[15].fixed == "简砌", "settings travel")
	check(g.build(15, "锯木坊") and p.plans[15].limits.is_empty(), "rebuild clears limits")
	g.stock["木材"] = 10
	g.stock["木板"] = 5
	p.targets["木板"] = 5
	check(not g.simulate().possible, "old workshop does not silently consume planks")
	p.toggle(15, "拼桶")
	check(g.simulate().details[15].key == "拼桶", "opt in to secondary product")


func test_pottery():
	var g = Fixture.village()
	g.terrain[5] = "黏土滩"
	g.stock["木板"] = 2
	g.stock["石砖"] = 2
	check(g.build(5, "采泥场") and g.build(14, "窑场"), "clay and kiln")
	g.stock["木材"] = 2
	g.stock["酒水"] = 2
	g.stock["熟食"] = 4
	for i in 4:
		g.move_unit(i, [5, 14, 18, 19][i])
	g.production.pin(14, "烧陶")
	var preview = g.simulate()
	check(preview.details[18].key == "陶封贡品" and preview.details[18].amount == 5, "fresh pottery")
	check(preview.stock["黏土"] == 1 and preview.stock["陶器"] == 1 and preview.stock["酒水"] == 0, "clay costs")
	check(preview.stock["贡品"] == 4 and preview.stock["灵力"] == 3, "same month offering")
	check(g.end_turn() and g.stock == preview.stock and g.stock["铜钱"] == Village.Trade.START_MONEY, "exact pottery settlement")
	g.stock["木材"] = 10
	g.production.pin(14, "烧炭")
	g.turns = 9
	var winter = g.simulate()
	check(winter.needs.coal == 1 and winter.needs.wood == 0 and winter.stock["木炭"] == 1, "fresh coal fuels winter")
	var rain = g.Seasons.Weather.report("腐蚀酸雨", 0, 1, 60)
	check(g.Recipes.weather_bonus("烧砖", rain) == -1 and g.Recipes.weather_bonus("烧陶", rain) == 0, "acid rain follows product")
	for weather in ["天地异变", "遮天蔽日", "天雷降世"]:
		var report = g.Seasons.Weather.report(weather, 0, 1, 80)
		for b in ["简易工坊", "制药坊", "窑场", "采泥场"]:
			var applies = weather == "天地异变" or (b == "采泥场") == (weather == "遮天蔽日")
			check(report.output.get(b, 0) == -int(applies), weather + b)


func test_heat_and_clinic():
	var g = Fixture.village()
	var p = g.production
	# 热力需求、库存木、库存炭、应烧木、应烧炭、实际热力。
	for c in [[1, 1, 1, 1, 0, 1], [1, 0, 1, 0, 1, 1], [3, 3, 1, 0, 1, 3],
			[5, 2, 2, 2, 1, 5], [5, 1, 2, 0, 2, 5], [5, 1, 1, 1, 1, 4], [6, 4, 2, 0, 2, 6]]:
		var stock = g.stock.duplicate()
		stock["木材"] = c[1]
		stock["木炭"] = c[2]
		var n = p.upkeep(g, stock, true, c[0], 0)
		check(n.wood == c[3] and n.coal == c[4] and n.fuel == c[5], "heat mix " + str(c))
		check(stock["木材"] == c[1] - c[3] and stock["木炭"] == c[2] - c[4], "fuel deduction")
	g.stock["木板"] = 15
	g.stock["石砖"] = 10
	check(g.build(8, "医馆") and g.build(14, "制药坊"), "clinic industry")
	g.stock["木材"] = 0
	g.stock["木炭"] = 1
	g.stock["灵草"] = 2
	g.stock["药品"] = 1
	p.reserve["木炭"] = 1
	p.reserve["药品"] = 1
	check(not g.end_turn() and g.stock["药品"] == 1, "idle consumes nothing")
	g.move_unit(1, 14)
	var result = g.simulate()
	check(result.needs.next_penalty == 2 and result.stock["药品"] == 3, "reserved medicine and charcoal")
	p.reserve["药品"] = 0
	result = g.simulate()
	check(result.needs.relief == 1 and result.needs.medicine == 3 and result.needs.next_penalty == 1, "fresh medicine")
	check(g.upgrade(8) and g.simulate().needs.medicine == 2, "second tier dose")
	check(g.upgrade(8) and g.simulate().needs.medicine == 1, "third tier dose")
	g.add_unit(7)
	g.move_unit(4, 8)
	result = g.simulate()
	check(result.needs.relief == 2 and result.needs.next_penalty == 0, "white snake treats double shortage")
	check(result == g.simulate() and g.end_turn() and g.stock == result.stock, "clinic preview is pure")
	g.stock["熟食"] = 5
	g.stock["灵草"] = 2
	p.reserve["木炭"] = 0
	check(g.simulate().needs.medicine == 0 and g.simulate().needs.coal == 1, "healthy village saves medicine")


func test_materials():
	var g = Fixture.village()
	check(g.stock.size() == 17 and g.build(3, "采石场"), "new mountain")
	g.move_unit(0, 0)
	g.move_unit(1, 3)
	g.stock["熟食"] = 8
	g.end_turn()
	g.end_turn()
	check(g.stock["石材"] == 4 and g.build(4, "采药棚"), "stone")
	g.move_unit(2, 4)
	g.stock["熟食"] = 8
	g.end_turn()
	g.stock["木板"] = 7
	g.stock["石砖"] = 6
	check(g.stock["灵草"] == 4 and g.build(20, "祭坛") and g.stock["石材"] == 6, "herbs and altar")
	g.move_unit(3, 19)
	g.move_unit(0, 20)
	g.move_unit(1, -1)
	g.move_unit(2, -1)
	g.stock["贡品"] = 1
	var step = g.simulate()
	check(step.stock["灵力"] == 3 and step.active == [19], "one tribute for two altars")
	g.move_building(19, 20)
	check(g.simulate().stock["灵力"] == 2, "altar order")
	g.stock["木材"] = 3
	g.build(14, "酿酒坊")
	g.move_unit(2, 14)
	g.stock["木材"] = 4
	g.stock["熟食"] = 10
	g.stock["粮食"] = 5
	g.stock["野果"] = 4
	g.end_turn()
	check(g.stock["酒水"] == 4 and g.stock["粮食"] == 3 and g.stock["灵草"] == 3, "herb wine")
	g.production.toggle(14, "灵草酒")
	g.end_turn()
	check(g.stock["酒水"] == 7 and g.stock["野果"] == 1, "fruit wine")
	g.end_turn()
	check(g.stock["酒水"] == 10 and g.stock["粮食"] == 0, "rice wine")


func test_village_turn():
	var g = Fixture.village()
	check(not g.end_turn() and g.turns == 0 and g.stock["木材"] == 3, "no passive output")
	g.move_unit(0, 13)
	g.move_unit(1, 2)
	g.move_unit(2, 18)
	g.move_unit(3, 19)
	var before = g.stock.duplicate()
	var result = g.simulate()
	check(result.active == [2, 13, 18, 19], "whole chain in one turn")
	check(result.needs.used == {"粮食": 1, "熟食": 3} and result.delta["熟食"] == 0, "same-turn grain and meals")
	check(result.outputs[3]["贡品"] == 2 and result.delta["贡品"] == 1, "gross versus net")
	check(result.stock["灵力"] == 3 and result.stock["木材"] == 1, "fox and fuel")
	g.move_building(18, 19)
	check(g.simulate().active == [2, 13, 19, 18], "altar on left still last")
	check(g.simulate().stock == result.stock and g.stock == before, "pure and order-independent")
	g.end_turn()
	check(g.stock == result.stock and g.turns == 1, "commit full turn once")

	g = Fixture.village()
	g.stock["木板"] = 8
	g.stock["石砖"] = 4
	g.upgrade(19)
	g.upgrade(19)
	g.move_unit(0, 19)
	for count in [1, 2, 3]:
		g.stock["贡品"] = count
		var offer = g.simulate()
		check(offer.stock["贡品"] == 0, "one offering per altar")
		check(offer.stock["灵力"] == [2, 5, 9][count - 1], "altar auto fallback")
	g.production.pin(19, "三份供奉")
	g.stock["贡品"] = 2
	check(not g.simulate().possible, "no fallback when pinned")
	g.production.pin(19, "单份供奉")
	check(g.simulate().stock["贡品"] == 1, "retained smaller recipe")
	g.production.edible["粮食"] = false
	g.stock["贡品"] = 10
	g.production.targets["贡品"] = 10
	g.stock["粮食"] = 4
	g.move_unit(1, 18)
	g.end_turn()
	check(g.stock["贡品"] == 9 and g.stock["粮食"] == 4, "tribute at target, no retroactive crafting")
	g.end_turn()
	check(g.stock["贡品"] == 9 and g.stock["粮食"] == 0, "resume below target")
	g = Fixture.village()
	g.stock["木板"] = 4
	g.stock["石砖"] = 2
	check(g.build(20, "简易贡品坊"), "second tribute hall")
	g.move_unit(0, 18)
	g.move_unit(1, 20)
	g.move_unit(3, 19)
	g.stock["粮食"] = 8
	g.production.protect_meals = false
	check(g.simulate().active == [18, 20, 19], "all halls run before any altar")
	g.production.plans[18].paused = true
	check(g.simulate().active == [20, 19], "paused halls skipped")
	g.production.reserve["粮食"] = 5
	check(not g.simulate().possible, "reserves protect across stages")


func test_emergency():
	var g = Fixture.village()
	g.build(3, "采石场")
	g.demolish(0)
	for i in 4:
		g.move_unit(i, [1, 2, 18, 19][i])
	check(not g.simulate().gathered, "no emergency without a free worker")
	g.move_unit(0, -1)
	g.production.targets["木材"] = 1
	g.end_turn()
	check(g.stock["木材"] == 1 and not g.simulate().gathered, "emergency respects global target")
	g.production.targets["木材"] = 0
	g.end_turn()
	g.end_turn()
	check(g.stock["木材"] == 3 and not g.simulate().gathered, "stop at recovery cost")
	check(g.build(0, "伐木场") and not g.simulate().gathered, "no free wood with camp")
	g = Fixture.village()
	g.demolish(1)
	check(not g.simulate().gathered, "rice field still available")
	g.demolish(2)
	g.production.edible["野果"] = false
	for i in 5:
		g.end_turn()
	check(g.stock["野果"] == 5 and not g.simulate().gathered, "forage up to recruitment cost")


func test_fallback():
	var g = Fixture.village()
	var p = g.production
	g.stock["木板"] = 3
	g.stock["石砖"] = 2
	check(g.build(13, "大厨房"), "replace basic kitchen")
	g.move_unit(2, 13)
	g.stock["野果"] = 3
	g.stock["粮食"] = 5
	g.stock["灵草"] = 1
	var before = g.stock.duplicate()
	var result = g.simulate()
	check(result.stock["熟食"] == 5 and result.details[13].key == "灵草饭", "herbal meal")
	check(g.stock == before and g.turns == 0, "non-mutating preview")
	p.reserve["灵草"] = 1
	check(g.simulate().details[13].key == "精炊饭", "second recipe")
	p.reserve["粮食"] = 4
	result = g.simulate()
	check(
		(
			result.stock["野果"] == 1
			and result.stock["木材"] == 1
			and result.stock["粮食"] == 5
			and result.stock["熟食"] == 2
		),
		"fruit meal"
	)
	check(result.details[13].key == "炭烤山果", "third recipe")
	p.pin(13, "精炊饭")
	check(
		not g.simulate().possible and g.simulate().details[13].status == "保留粮食",
		"pinned no fallback"
	)
	p.pin(13, "精炊饭")
	p.toggle(13, "炭烤山果")
	check(not g.simulate().possible, "disabled recipe skipped")
	p.reserve["粮食"] = 0
	p.reserve["灵草"] = 0

	check(g.simulate().stock["熟食"] == 5, "only kitchen")

	p.shift(13, "精炊饭", -1)
	check(g.simulate().details[13].key == "精炊饭", "priority")
	p.plans[13].paused = true
	g.end_turn()
	check(g.turns == 0 and g.stock == before, "paused preserves inventory and turn")
	p.plans[13].paused = false
	p.toggle(13, "精炊饭")
	p.toggle(13, "灵草饭")
	check(g.simulate().details[13].status == "全部禁用", "none enabled")
	p.pin(13, "炭烤山果")
	g.end_turn()
	check(g.turns == 1 and g.stock == result.stock, "preview and execution match")


func test_targets():
	var g = Fixture.village()
	var p = g.production
	g.move_unit(0, 0)
	g.move_unit(1, 2)
	g.move_unit(2, 13)
	g.stock["木材"] = 99
	g.stock["粮食"] = 20
	g.stock["熟食"] = 16
	var before = g.stock.duplicate()
	var first = g.simulate()
	check(first.stock["木材"] == 101 and first.stock["粮食"] == 21, "gather above old caps")
	check(first.details[13].amount == 6 and first.delta["熟食"] == 2, "16 plus 6 minus 4")
	check(g.stock == before and g.end_turn() and g.stock == first.stock, "uncapped forecast")
	var meals = 18
	for turn in 35:
		meals += 3 if g.turns % 12 in [6, 7, 8] else 2
		if g.calendar().weather.name == "秋高气爽":
			meals += 1
		check(g.end_turn() and g.stock["熟食"] == meals, "continuous cooking including autumn")

	g.stock["熟食"] = 18
	p.targets["熟食"] = 20
	p.plans[13].limits["熟食"] = 30
	check(g.end_turn() and g.stock["熟食"] == 20, "18 plus 6 minus 4")
	check(g.simulate().details[13].status == "已达目标", "global target stops next batch")
	check(g.end_turn() and g.stock["熟食"] == 16, "upkeep while kitchen idle")
	check(g.end_turn() and g.stock["熟食"] == 18, "resume under target")
	p.plans[13].limits["熟食"] = 17
	check(g.simulate().details[13].status == "已达目标", "lower local target")
	p.targets["熟食"] = 0
	check(g.simulate().details[13].status == "已达目标", "local only")
	p.plans[13].limits["熟食"] = 0
	check(g.simulate().details[13].amount == 6, "both targets disabled")

	check(g.build(14, "简易厨房"), "second kitchen")
	g.move_unit(3, 14)
	p.targets["熟食"] = 20
	var result = g.simulate()
	check(result.details[13].amount == 6 and result.details[14].status == "已达目标", "shared target")
	check(result.stock["粮食"] == g.stock["粮食"] + result.outputs[0]["粮食"] - 4, "only the first kitchen spends grain")
	g = Fixture.village()
	g.move_unit(0, 19)
	g.stock["贡品"] = 1
	g.production.targets["灵力"] = 1
	check(g.simulate().stock["灵力"] == 2, "full offering")
	g.stock["灵力"] = 2
	check(not g.simulate().possible and g.stock["贡品"] == 1, "above spirit target")
	g.production.targets["灵力"] = 0
	check(g.simulate().possible, "unlimited spirit")


func test_swap():
	var g = Fixture.village()
	var p = g.production
	g.build(14, "简易厨房")

	p.pin(13, "烤山果")
	p.pin(14, "烤山果")
	p.plans[13].limits["熟食"] = 6
	g.add_unit(6)
	g.move_unit(4, 13)
	g.move_unit(0, 14)
	g.stock["野果"] = 4
	g.stock["木材"] = 1
	var result = g.simulate()
	check(
		result.outputs[2]["熟食"] == 7 and result.details[14].status == "缺4野果",
		"leftmost gets scarce input"
	)
	check(not g.move_building(13, 19), "reject different area")
	check(
		g.move_building(13, 14) and g.slots[14] == 4 and p.plans[14].limits["熟食"] == 6,
		"swap plan and worker"
	)
	check(g.simulate().outputs[2]["熟食"] == 6, "new order changes production")
	check(g.move_building(14, 17) and g.buildings[14] == "" and not p.plans[14], "move to land")
	p.toggle(17, "烤山果")
	check(p.plans[13].disabled.is_empty(), "independent state")
	g.stock["木材"] = 10
	g.stock["木板"] = 3
	g.stock["石砖"] = 1
	g.upgrade(2)
	g.move_unit(1, 2)
	p.plans[2].paused = true
	g.move_building(2, 7)
	check(g.tiers[7] == 1 and g.slots[7] == 1 and p.plans[7].paused, "field retains tier and pause")
	g.build(7, "采药棚")
	check(p.plans[7].order == ["采药"] and not p.plans[7].paused, "rebuild removes stale plan")


func test_upkeep():
	var g = Fixture.village()
	var p = g.production
	g.stock["熟食"] = 2
	g.stock["野果"] = 1
	g.stock["粮食"] = 5
	g.turns = 8
	var before = g.stock.duplicate()
	check(not g.end_turn() and g.stock == before and g.turns == 8, "idle village consumes nothing")
	g.move_unit(0, 0)
	p.reserve["野果"] = 1
	p.reserve["木材"] = 7
	var first = g.simulate()
	check(first.needs.used == {"熟食": 2, "野果": 1, "粮食": 1}, "meal order, includes hand")
	check(first.calendar.until_winter == 1 and first.needs.fuel == 1, "normal fire, next turn cold")
	check(first.stock["木材"] == 6 and first.stock["野果"] == 0, "upkeep can use reserves")
	check(g.simulate() == first and g.stock == before and p.penalty == 0, "pure forecast")
	check(g.end_turn() and g.stock == first.stock, "single settlement")
	g.move_unit(0, -1)
	g.move_unit(3, 19)
	g.stock["贡品"] = 3
	g.stock["木材"] = 1
	p.edible["粮食"] = false
	var cold = g.simulate()
	check(cold.calendar.until_winter == 0 and cold.needs.due == 3 and cold.needs.fuel == 1, "cold shortfall")
	check(cold.needs.fed == 0 and cold.stock["粮食"] == 4, "forbidden grain untouched")
	check(cold.stock["灵力"] == 3 and cold.needs.next_penalty == 2, "penalty deferred")
	check(g.end_turn() and p.penalty == 2 and g.stock["木材"] == 0, "both shortages stack")
	g.move_unit(0, 0)
	g.move_unit(1, 2)
	g.move_unit(2, 13)
	g.stock["木材"] = 1
	p.reserve["木材"] = 0
	var recovery = g.simulate()
	check(recovery.details[0].amount == 3 and recovery.details[2].amount == 2, "winter harvest unaffected by shortage")
	check(recovery.details[13].amount == 4 and recovery.details[19].amount == 1, "processing penalty")
	check(recovery.needs.fed == 4 and recovery.needs.next_penalty == 0, "recover on fresh meals")
	check(g.end_turn() and p.penalty == 0 and g.simulate().details[19].amount == 3, "penalty cleared")
	check(g.simulate().needs.due == 3 and g.calendar().month == 12, "winter until December")
	g = Fixture.village()
	g.move_unit(0, 0)
	check(g.end_turn() and g.production.penalty == 1, "hunger only")
	g.stock["木材"] = 0
	g.move_unit(0, 2)
	g.stock["熟食"] = 4
	check(g.end_turn() and g.production.penalty == 1, "cold only, no cumulative debt")
	g.move_unit(0, 19)
	g.stock["贡品"] = 1
	check(g.simulate().details[19].amount == 1, "minimum yield")
	g.add_unit(4)
	g.add_unit(5)
	g.stock["灵力"] = 10
	g.unseal()
	check(g.waiting.size() == 1 and g.simulate().needs.need == 6, "exclude waiting visitors")


func test_meal_policy():
	var g = Fixture.village()
	var p = g.production
	g.move_unit(0, 18)
	g.stock["熟食"] = 5
	g.stock["灵草"] = 3
	var step = g.simulate().details[18]
	check(step.key == "灵草贡品" and step.reasons["美食贡品"] == "优先留饭", "fallback preserves meals")
	p.pin(18, "美食贡品")
	check(not g.simulate().possible, "pin respects meals")
	g.stock["野果"] = 2
	check(g.simulate().needs.fed == 4 and g.simulate().details[18].amount == 2, "exactly enough left")
	p.edible["野果"] = false
	check(not g.simulate().possible, "forbidden fruit does not count")
	p.protect_meals = false
	check(g.simulate().needs.fed == 2 and g.simulate().needs.next_penalty == 1, "risk override")
	p.protect_meals = true
	p.stop_below["粮食"] = 10
	p.stop_below["木材"] = 5
	g.stock["粮食"] = 10
	g.stock["熟食"] = 0
	g.move_unit(1, 13)
	var low = g.simulate()
	check(low.details[13].status == "木材低于5" and not low.possible, "workshop gate")
	g.stock["木材"] = 5
	var cooked = g.simulate()
	check(cooked.details[13].key == "炊饭" and cooked.details[18].status == "粮食低于10", "after cooking")
	g.move_unit(1, -1)
	g.stock["熟食"] = 3
	check(g.simulate().details[18].key == "美食贡品", "at threshold")
	g.stock["木材"] = 5
	p.targets["熟食"] = 20
	g.stock["熟食"] = 20
	g.move_unit(1, 13)
	check(g.simulate().details[13].status == "已达目标", "stop cooking at 20 before meals")


func redraw(ui):
	ui.queue_redraw()
	await process_frame
	await process_frame


func press(ui, key):
	if not ui.panel.controls.has(key):
		check(false, "missing button " + str(key))
		return
	var pos = ui.panel.controls[key].get_center()
	for down in [true, false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.pressed = down
		ui._input(event)


func test_industry_panel():
	var ui = Main.new()
	ui.game = Fixture.village()
	root.add_child(ui)
	var g = ui.game
	g.stock["木板"] = 2
	g.stock["石砖"] = 2
	g.stock["黏土"] = 2
	ui.click(ui.tile(14).get_center())
	ui.click(ui.catalog.tab_rect(1).get_center())
	await redraw(ui)
	check(ui.choices.size() == 7, "learned workshops offered")
	for j in ui.choices.size():
		var rect = ui.choice_rect(j)
		check(Rect2(125, 68, 1350, 763).encloses(rect), "workshop within dialog")
		for earlier in j:
			check(not rect.intersects(ui.choice_rect(earlier)), "independent choices")
	ui.click(ui.choice_rect(ui.choices.find("窑场")).get_center())
	g.move_unit(1, 14)
	ui.click(ui.tile(14).position + Vector2(55, 94))
	ui.click(ui.choice_rect(ui.choices.find("生产配方")).get_center())
	await redraw(ui)
	press(ui, ["limit", "木炭", 1])
	await redraw(ui)
	press(ui, ["limit", "陶器", 5])
	await redraw(ui)
	press(ui, ["limit", "石砖", 1])
	await redraw(ui)
	var limits = g.production.plans[14].limits
	check(limits == {"木炭": 1, "陶器": 5, "石砖": 1}, "three independent limits")
	g.stock["木炭"] = 1
	check(g.simulate().details[14].key == "烧陶", "skip only targeted product")
	ui.queue_free()
	await process_frame


func test_panel():
	var ui = Main.new()
	ui.game = Fixture.village()
	root.add_child(ui)
	var g = ui.game
	var p = g.production
	g.move_unit(2, 13)
	ui.click(ui.tile(13).position + Vector2(55, 94))
	await redraw(ui)
	check(ui.dialog == "manage", "occupied footer")
	ui.click(ui.choice_rect(ui.choices.find("生产配方")).get_center())
	await redraw(ui)
	press(ui, ["shift", "烤山果", -1])
	await redraw(ui)
	check(p.plans[13].order[0] == "烤山果", "move recipe")
	press(ui, ["pin", "烤山果"])
	await redraw(ui)
	check(p.plans[13].fixed == "烤山果", "pin")
	press(ui, ["enable", "烤山果"])
	await redraw(ui)
	check(not p.plans[13].fixed and "烤山果" in p.plans[13].disabled, "disable pinned")
	press(ui, ["pause"])
	await redraw(ui)
	press(ui, ["limit", "熟食", 5])
	await redraw(ui)
	check(p.plans[13].paused and p.plans[13].limits["熟食"] == 5, "pause and limit")
	press(ui, ["move"])
	ui.click(ui.tile(16).get_center())
	check(g.buildings[16] == "简易厨房" and p.plans[16].paused, "relocate via panel")
	ui.click(ui.tile(18).get_center())
	ui.click(ui.choice_rect(ui.choices.find("生产配方")).get_center())
	await redraw(ui)
	press(ui, ["pin", "精装贡品"])
	await redraw(ui)
	check(p.plans[18].fixed == "精装贡品", "premium recipe clickable")
	press(ui, ["pin", "五谷贡品"])
	await redraw(ui)
	check(p.plans[18].fixed == "五谷贡品", "last tribute recipe clickable")
	ui.dismiss()
	ui.click(ui.INVENTORY.get_center())
	await redraw(ui)
	press(ui, ["reserve", "木材", 1])
	await redraw(ui)
	press(ui, ["target", "木桶", 5])
	await redraw(ui)
	press(ui, ["target", "灵力", 5])
	check(p.targets["木桶"] == 5 and p.targets["灵力"] == 5, "industrial and last inventory controls")
	await redraw(ui)
	press(ui, ["target", "野果", 5])
	await redraw(ui)
	press(ui, ["reserve", "贡品", 1])
	await redraw(ui)
	press(ui, ["done"])
	ui.click(Vector2(325, 87))
	await redraw(ui)
	check(ui.dialog == "inventory" and ui.panel.industry_page, "industry shortcut")
	press(ui, ["reserve", "木炭", 1])
	await redraw(ui)
	press(ui, ["target", "陶器", 5])
	await redraw(ui)
	check(p.reserve["木炭"] == 1 and p.targets["陶器"] == 5, "new material controls")
	press(ui, ["stock_tab", false])
	await redraw(ui)
	press(ui, ["stock_tab", true])
	await redraw(ui)
	press(ui, ["done"])
	check(p.reserve["木材"] == 1 and p.targets["野果"] == 5 and p.reserve["贡品"] == 1, "stock policy")
	ui.click(ui.tile(14).get_center())
	ui.click(ui.choice_rect(0).get_center())
	check(ui.dialog == "spend" and g.stock["木材"] == 3, "protected spend confirm")
	ui.click(ui.CANCEL.get_center())
	check(g.stock["木材"] == 3 and not g.buildings[14], "cancel without side effects")
	ui.click(ui.tile(14).get_center())
	ui.click(ui.choice_rect(0).get_center())
	ui.click(ui.CONFIRM.get_center())
	check(g.stock["木材"] == 0 and g.buildings[14] == "简易厨房", "manual spend confirmed")
	g.stock["木板"] = 3
	g.stock["石砖"] = 2
	p.reserve["木板"] = 1
	ui.click(ui.tile(14).get_center())
	await redraw(ui)
	ui.click(ui.choice_rect(ui.choices.find("改建")).get_center())
	ui.click(ui.catalog.tab_rect(1).get_center())
	ui.click(ui.choice_rect(ui.choices.find("酿酒坊")).get_center())
	ui.click(ui.CONFIRM.get_center())
	check(g.buildings[14] == "酿酒坊" and "果酒" in p.plans[14].order, "convert kitchen")
	ui.click(ui.tile(2).get_center())
	ui.click(ui.choice_rect(ui.choices.find("生产配方")).get_center())
	check(ui.dialog == "production" and ui.plot == 2, "field access")
	ui.dismiss()
	g.stock["木材"] = 10
	ui.click(ui.STOCK_BAR.get_center())
	check(ui.dialog == "inventory", "stock bar access without building")
	await redraw(ui)
	press(ui, ["upkeep"])
	await redraw(ui)
	press(ui, ["food", "熟食"])
	await redraw(ui)
	press(ui, ["protect"])
	await redraw(ui)
	press(ui, ["threshold", "粮食", 5])
	await redraw(ui)
	press(ui, ["threshold", "木材", -5])
	check(not p.edible["熟食"] and not p.protect_meals, "meal buttons")
	check(p.stop_below == {"粮食": 5, "木材": 0}, "threshold buttons")
	await redraw(ui)
	press(ui, ["inventory"])
	check(ui.dialog == "inventory", "back to inventory")
	ui.dismiss()
	ui.click(ui.row_summary(1).get_center())
	check(ui.dialog == "upkeep", "village shortcut")
	ui.dismiss()
	g.stock["灵力"] = 10
	p.reserve["灵力"] = 1
	ui.click(ui.SEAL.get_center())
	check(ui.dialog == "spend" and g.level == 0, "protected spirit")
	ui.click(ui.CONFIRM.get_center())
	check(g.level == 1 and g.stock["灵力"] == 0, "confirmed seal")
	ui.click(ui.RESET.get_center())
	ui.click(ui.CONFIRM.get_center())
	check(
		ui.game.production.reserve["木材"] == 0 and ui.game.production.reserve["贡品"] == 0, "clean restart"
	)
	var fresh = ui.game.production
	check(fresh.edible["熟食"] and fresh.protect_meals and not fresh.stop_below["粮食"], "reset policy")
	ui.queue_free()


func run():
	test_upkeep()
	test_meal_policy()
	test_village_turn()
	test_emergency()
	test_offerings()
	test_industry()
	test_materials()
	test_workshop_routes()
	test_pottery()
	test_heat_and_clinic()
	test_fallback()
	test_targets()
	test_swap()
	await test_industry_panel()
	await test_panel()
	print("Production checks: %d, failures: %d" % [assertions, failures])
	quit(failures)

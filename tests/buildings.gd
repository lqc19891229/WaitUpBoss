extends SceneTree

const Fixture = preload("res://tests/fixture.gd")
const Village = preload("res://game/village.gd")
const Main = preload("res://ui/main.gd")
const Management = preload("res://ui/management.gd")
const YIELDS = {
	"伐木": [3, 4, 5], "采果": [3, 4, 5], "采石": [2, 3, 4], "采药": [2, 3, 4],
	"种粮": [3, 5, 6], "炊饭": [6, 7, 8], "烤山果": [6, 7, 8], "灵草饭": [9, 10, 11],
	"精炊饭": [6, 8, 10], "炭烤山果": [6, 8, 10], "山珍宴": [6, 7, 8], "灵膳": [3, 4, 5],
	"仙酿大典": [7, 8, 9], "仙酿": [3, 4, 5], "金丹": [5, 6, 7], "草丹": [3, 4, 5],
	"锯板": [2, 3, 4], "制砖": [2, 3, 4], "制桶": [3, 4, 5],
	"采泥": [3, 4, 5], "简锯": [2, 3, 4], "简砌": [2, 3, 4], "简桶": [3, 4, 5],
	"刨板": [2, 3, 4], "烧砖": [2, 3, 4], "拼桶": [3, 4, 5], "闷炭": [2, 3, 4],
	"烧炭": [2, 3, 4], "粗陶": [2, 3, 4], "烧陶": [2, 3, 4], "煎药": [2, 3, 4],
	"制药": [2, 3, 4], "杂粮饭": [6, 7, 7], "土酿": [2, 3, 3], "陶封贡品": [5, 6, 7],
	"陈年米酒": [4, 5, 6], "陈年果酒": [4, 5, 6],
	"精装贡品": [4, 5, 6], "百年佳酿": [6, 7, 8],
	"米酒": [2, 3, 3], "果酒": [2, 3, 3], "灵草酒": [3, 4, 5],
	"山果贡品": [1, 2, 3], "五谷贡品": [1, 2, 3], "灵草贡品": [2, 3, 4],
	"美食贡品": [2, 3, 4], "美酒贡品": [3, 4, 5], "酒肉贡品": [4, 5, 6], "丰盛贡品": [6, 7, 8],
	"单份供奉": [2, 2, 2], "双份供奉": [0, 5, 5], "三份供奉": [0, 0, 9]
}
var failures = 0
var checks = 0


func _initialize():
	call_deferred("run")


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error("Failed: " + label)


func supply(g):
	g.stock["木材"] = 10
	g.stock["石材"] = 5
	g.stock["木板"] = 12
	g.stock["石砖"] = 8


func test_production():
	var screen = Management.new()
	var tested = []
	for row in Village.OPTIONS.size():
		for b in Village.OPTIONS[row]:
			if b not in Village.Recipes.BUILDINGS:
				continue
			var g = Fixture.village()
			var i = g.row_start(row) + 3
			supply(g)
			if row == 0:
				g.terrain[i] = Fixture.normal_site(b)
			check(g.build(i, b), b + " build")
			g.move_unit(1 if b == "伐木场" else 0, i)

			for tier in 3:
				if tier > 0:
					supply(g)
					check(g.upgrade(i), b + " upgrade")
				for key in Village.Recipes.BUILDINGS[b]:
					if tier == 0 and key not in tested:
						tested.append(key)
					var plan = g.production.plans[i]
					if not YIELDS[key][tier]:
						check(key not in plan.order, "locked " + key)
						check("解锁" in screen.effect(g, b, key, tier, 0), "unlock preview")
						continue
					if plan.fixed != key:
						g.production.pin(i, key)
					var r = Village.Recipes.BOOK[key]
					var inputs = r.inputs.duplicate()
					if r.has("material"):
						inputs[r.material] = [0, 4, 3, 2][r.stars]
					if tier == 2 and key in ["炊饭", "烤山果", "米酒", "果酒"]:
						inputs["粮食" if key in ["炊饭", "米酒"] else "野果"] = 3 if key in ["炊饭", "烤山果"] else 2
					for resource in g.stock:
						g.stock[resource] = inputs.get(resource, 0)
					# 在无季节修正的月份检查配方表的基础值。
					g.turns = {"稻田": 3, "采药棚": 6}.get(b, 0)
					var expected = g.stock.duplicate()
					for resource in inputs:
						expected[resource] = 0
					expected[r.product] = YIELDS[key][tier]
					var text = screen.effect(g, b, key, tier, 0)
					check(text.ends_with("%d%s" % [expected[r.product], r.product]), key + " label")
					for resource in inputs:
						check("%d%s" % [inputs[resource], resource] in text, key + " cost label")
					# 按独立的正常批次验证，补足生活物资，扣除本轮的实际消耗。
					g.production.penalty = 0
					g.production.protect_meals = false
					g.stock["木材"] += 1
					g.stock["熟食"] += 4 if r.product != "熟食" else 0
					if r.product == "熟食":
						expected["熟食"] -= 4
					var result = g.simulate()
					check(result.stock == expected, key + " preview")
					g.end_turn()
					check(g.stock == expected, key + " execution")
	check(tested.size() == YIELDS.size(), "all recipes tested")


func test_safeguards():
	var g = Fixture.village()
	check(not g.demolish(-1) and not g.upgrade(23) and not g.demolish(4), "invalid plots")
	check(g.demolition_preview(19).refund.is_empty(), "free starting altar")
	supply(g)
	g.upgrade(19)
	g.move_unit(3, 19)
	g.production.pin(19, "单份供奉")
	g.production.plans[19].paused = true
	check(g.demolition_preview(19).refund == {"木板": 1}, "only actual spend")
	g.stock["木材"] = 9
	check(not g.demolition_preview(19).error and g.stock["木材"] == 9, "refund preview is pure")
	check(g.slots[19] == 3 and g.production.plans[19].paused, "preview preserves occupant and plan")
	check(g.build(20, "祭坛"), "second altar")
	check(g.move_building(19, 20), "swap altars")
	check(g.demolition_preview(19).refund == {"木板": 2, "石砖": 2}, "swap investments")
	check(g.production.plans[20].paused and g.tiers[20] == 1, "swap settings")
	check(g.demolish(20) and g.hand.count(3) == 1, "worker returned")
	check(not g.demolish(20) and g.stock["木板"] == 6, "no double refund")
	check(not g.build(20, "祭坛") and g.stock["木板"] == 6, "missing brick preserves planks")
	g.stock["石砖"] += 1
	check(g.build(20, "祭坛") and not g.production.plans[20].paused, "fresh plan on reuse")

	g = Fixture.village()
	supply(g)
	check(g.build(9, "招妖幡"), "banner setup")
	g.stock["木板"] = 1000
	g.stock["野果"] = 111
	check(g.build(9, "简陋住房") and g.stock["木板"] == 998, "convert with large inventory")
	check(g.demolish(9) and g.stock["木板"] == 999 and g.stock["野果"] == 111, "refund above old limits")
	g.build(9, "简陋住房")
	g.move_unit(1, 9)
	g.stock["灵力"] = 100
	for j in 3:
		g.unseal()
	check(g.kinds.size() == 7 and not g.demolish(9), "protect occupied beds")
	check(g.buildings[9] == "简陋住房" and g.slots[9] == 1 and 1 not in g.hand, "failed recall")
	g.build(10, "简陋住房")
	check(g.demolish(9) and 1 in g.hand, "safe after expanding")
	g.unseal()
	g.unseal()
	check(g.won() and not g.demolish(10) and not g.upgrade(10), "won lock")

	g = Fixture.village()
	g.move_unit(2, 13)
	g.production.pin(13, "炊饭")
	g.production.plans[13].limits["熟食"] = 7
	for j in 2:
		supply(g)
		g.upgrade(13)
	g.stock["粮食"] = 3
	g.production.reserve["粮食"] = 1
	check(not g.simulate().possible, "max tier respects reserves")
	g.stock["粮食"] = 4
	g.production.plans[13].limits["熟食"] = 6
	check(g.simulate().details[13].amount == 8, "upgraded batch may exceed target")
	g.production.plans[13].limits["熟食"] = 7
	g.end_turn()
	check(g.stock["粮食"] == 1 and g.stock["熟食"] == 4, "reduced inputs with reserve, then four meals")


func choose(ui, action):
	if ui.dialog == "build":
		ui.click(ui.catalog.tab_rect(ui.game.Buildings.group(action, ui.game.trade)).get_center())
	var index = ui.choices.find(action)
	check(index >= 0, ui.dialog + " offers " + action)
	if index >= 0:
		ui.click(ui.choice_rect(index).get_center())


func open(ui, i):
	ui.click(ui.tile(i).position + Vector2(60, 93))
	check(ui.dialog == "manage" and ui.plot == i, "unified management")


func test_board(ui, row, b):
	ui.game = Fixture.village()
	var g = ui.game
	var i = g.row_start(row) + 3
	var dest = i + 1
	if row == 0:
		g.terrain[i] = Fixture.normal_site(b)
		g.terrain[dest] = {
			"伐木场": "原始森林", "采石场": "矿山", "果园": "花谷", "稻田": "河谷", "采药棚": "河谷", "采泥场": "河谷"
		}[b]
	supply(g)
	ui.click(ui.tile(i).get_center())
	choose(ui, b)
	check(g.buildings[i] == b, b + " board build")
	g.move_unit(0, i)
	var plan = g.production.plans[i]
	if plan:
		plan.paused = true
		plan.limits[g.Recipes.BOOK[plan.order[0]].product] = 9
		g.production.pin(i, plan.order[-1])
	var saved = plan.duplicate(true)
	for tier in [1, 2]:
		supply(g)
		open(ui, i)
		ui.queue_redraw()
		await process_frame
		choose(ui, "升级")
		check(g.tiers[i] == tier and g.slots[i] == 0, b + " upgrade in place")
		if b == "祭坛":
			saved.order.push_front("双份供奉" if tier == 1 else "三份供奉")
		check(g.production.plans[i] == saved, b + " keep plan")
	open(ui, i)
	check("升级" not in ui.choices and not g.upgrade(i), b + " max level")
	choose(ui, "移动建筑")
	ui.click(ui.tile(dest).get_center())
	check(g.slots[dest] == 0 and g.tiers[dest] == 2 and not g.buildings[i], b + " move")
	check(g.production.plans[dest] == saved, b + " move strategy")
	var refund = {"木板": 4, "石砖": 2}
	for key in g.build_cost(b):
		refund[key] = refund.get(key, 0) + int(g.build_cost(b)[key] / 2)
	var after = g.stock.duplicate()
	for key in refund:
		after[key] += refund[key]
	check(g.demolition_preview(dest).refund == refund, b + " cumulative refund")
	open(ui, dest)
	choose(ui, "拆除")
	ui.click(ui.CANCEL.get_center())
	check(g.buildings[dest] == b and g.slots[dest] == 0, b + " cancel demolition")
	choose(ui, "拆除")
	ui.click(ui.CONFIRM.get_center())
	check(g.stock == after, b + " refund")
	check(g.hand.count(0) == 1 and g.slots[dest] == -1, b + " worker back")
	check(not g.buildings[dest] and not g.production.plans[dest] and not g.tiers[dest], b + " clear")
	supply(g)
	check(g.build(dest, b) and g.upgrade(dest), b + " reuse")
	g.move_unit(0, dest)
	if g.production.plans[dest]:
		g.production.plans[dest].paused = true
	supply(g)
	open(ui, dest)
	var options = g.options_at(dest)
	if options.size() == 1:
		check("改建" not in ui.choices and not g.build(dest, "果园"), "single-use terrain")
		ui.dismiss()
		return
	choose(ui, "改建")
	var other = options[(options.find(b) + 1) % options.size()]
	choose(ui, other)
	check(g.buildings[dest] == other and g.slots[dest] == 0 and not g.tiers[dest], b + " rebuild")
	check(g.production.plans[dest] == g.Production.new_plan(other), b + " reset plan")
	check(g.invested[dest] == g.build_cost(other), b + " reset investment")
	check(g.turns == 0, b + " no action spent")


func run():
	test_production()
	test_safeguards()
	var ui = Main.new()
	ui.game = Fixture.village()
	root.add_child(ui)
	for row in Village.OPTIONS.size():
		for b in Village.OPTIONS[row]:
			await test_board(ui, row, b)
	ui.game = Fixture.village()
	var g = ui.game
	supply(g)
	g.production.reserve["石砖"] = 8
	open(ui, 0)
	choose(ui, "升级")
	check(ui.dialog == "spend", "upgrade reserve warning")
	ui.click(ui.CANCEL.get_center())
	check(not g.tiers[0] and g.invested[0].is_empty(), "cancel protected upgrade")
	open(ui, 0)
	choose(ui, "升级")
	ui.click(ui.CONFIRM.get_center())
	check(g.tiers[0] == 1 and g.stock["石砖"] == 7, "confirmed upgrade")
	print("Building checks: %d, failures: %d" % [checks, failures])
	quit(failures)

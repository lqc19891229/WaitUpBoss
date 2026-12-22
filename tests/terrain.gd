extends SceneTree

const Village = preload("res://game/village.gd")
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


# 只卖实际生产的余料，攒钱购买工业路线所需的四种随机建筑卡。
func trade_industry(g):
	var m = g.trade
	if not m.present(g):
		return
	var required = ["锯木坊", "石匠坊", "木器坊", "酿酒坊"]
	if required.all(func(b): return b in g.buildings or g.cards.random_count(b) > 0):
		return
	for key in ["木材", "石材"]:
		var spare = g.stock[key] - (10 if key == "木材" else 8)
		var count = mini(spare, m.maximum(g, key, false))
		if count > 0:
			check(m.exchange(g, key, count, false), "sell surplus " + key)
	for b in ["锯木坊", "石匠坊", "木器坊", "酿酒坊"]:
		if b not in g.buildings and not g.cards.random_count(b) and m.available_card(b) and g.stock["铜钱"] >= m.CARD_PRICES[b]:
			check(m.buy_card(g, b), "purchase " + b)


func test_maps():
	var seen = {}
	var missing = {"果园": 0, "稻田": 0, "采药棚": 0, "采泥场": 0}
	var starts = {}
	var rounds = {"果园": [], "稻田": []}
	var alerts = []
	var played_without = {"果园": 0, "稻田": 0, "灵草": 0, "黏土": 0}
	for n in 1000:
		var g = Village.new(n)
		check(g.terrain.size() == 8 and g.buildings.size() == 18, "plot count")
		check(g.terrain == Village.new(n).terrain, "reproducible seed")
		check("松树林" in g.terrain and "岩石群" in g.terrain, "wood and stone")
		check("野果丛" in g.terrain or "肥沃土地" in g.terrain, "food")
		var special = 0
		var available = []
		var extra_herbs = false
		for i in 8:
			var land = g.terrain[i]
			seen[land] = true
			extra_herbs = extra_herbs or g.extra_product(i) == "灵草"
			special += int(land in g.Terrain.SPECIAL)
			available.append_array(g.options_at(i))
			check(not g.buildings[i] or g.buildings[i] in g.options_at(i), "valid starter")
		check(special == 2, "two special plots")
		var food = "稻田" if "稻田" in g.buildings else "果园"
		check(g.buildings.count(food) == 1 and g.buildings.count("伐木场") == 1, "starter economy")
		check(g.buildings.count("") == 15, "three prebuilt")
		starts[g.buildings.find("伐木场")] = true
		for b in missing:
			if b not in available:
				missing[b] += 1
		# 这条专精路线需要四种随机建筑卡。全种子的基础通关另见 basic.gd。
		var eligible = true
		for plan in ["锯木坊", "石匠坊", "木器坊", "酿酒坊"]:
			if plan not in g.trade.deck:
				eligible = false
		if alerts.size() >= 100 or not eligible:
			continue
		for b in ["果园", "稻田"]:
			if b not in available:
				played_without[b] += 1
		if "采泥场" not in available:
			played_without["黏土"] += 1
		if "采药棚" not in available and not extra_herbs:
			played_without["灵草"] += 1
		# 从零开采、锯板、制砖，升级厨房与食物建筑后再完成任务。
		var farm = g.buildings.find(food)
		var mine = g.terrain.find("岩石群")
		check(g.build(mine, "采石场"), "build quarry")
		g.move_unit(0, g.buildings.find("伐木场"))
		g.move_unit(1, farm)
		g.move_unit(2, g.buildings.find("简易厨房"))
		g.move_unit(3, mine)
		g.production.reserve["木材"] = 2
		var brewed = false
		g.production.protect_meals = false
		for t in 100:
			trade_industry(g)
			if g.cards.random_count("锯木坊") > 0 and not g.buildings[14] and g.stock["木材"] >= 4:
				check(g.build(14, "锯木坊"), "build sawmill")
			if g.cards.random_count("石匠坊") > 0 and not g.buildings[15] and g.stock["木材"] >= 4:
				check(g.build(15, "石匠坊"), "build mason")
			var next = 13 if g.tiers[13] < 2 else farm
			if g.tiers[next] < 2:
				var cost = Village.UPGRADE_COST[g.tiers[next]]
				if g.can_afford(cost):
					check(g.upgrade(next), "upgrade kitchen or farm")
				elif g.stock["石砖"] < cost["石砖"]:
					g.move_unit(3, 15 if g.buildings[15] and g.stock["石材"] >= Village.Recipes.inputs("制砖")["石材"] else mine)
				else:
					g.move_unit(3, 14)
			elif (not g.cards.random_count("木器坊") and "木器坊" not in g.buildings) or (not g.cards.random_count("酿酒坊") and "酿酒坊" not in g.buildings):
				g.move_unit(3, mine)
			elif not brewed:
				# 额外做一批陈年酒。全程不向库存注入材料。
				if not g.buildings[16] and g.stock["木板"] >= 3:
					check(g.build(16, "木器坊"), "build cooper")
				if not g.buildings[17] and g.can_afford(g.build_cost("酿酒坊")):
					check(g.build(17, "酿酒坊"), "build brewery")
				if not g.buildings[16] or (not g.buildings[17] and g.stock["木板"] < 3):
					g.move_unit(3, 14)
				elif not g.buildings[17]:
					g.move_unit(3, 15 if g.stock["石材"] >= Village.Recipes.inputs("制砖")["石材"] else mine)
				elif not g.stock["木桶"]:
					g.move_unit(3, 16 if g.stock["木板"] >= 2 else 14)
				else:
					g.move_unit(3, 17)
			else:
				var stage = g.orders.completed.size()
				if g.orders.selected == -1:
					g.orders.accept(g, 0)
				if stage == 2 and g.stock["石砖"] < 4:
					g.move_unit(3, 15 if g.stock["石材"] >= 2 else mine)
				else:
					g.move_unit(3, 14)
			var preview = g.simulate()
			if 17 in preview.active:
				brewed = preview.details[17].key in ["陈年米酒", "陈年果酒"]
			check(g.end_turn() and g.stock == preview.stock, "turn %d seed %d" % [t, n])
			if g.orders.ready(g):
				check(g.orders.claim(g), "submit industrial order")
			if g.won():
				break
		check(["锯木坊", "石匠坊", "木器坊", "酿酒坊"].all(func(b): return b in g.buildings) and brewed and g.won(), "industrial win seed %d" % n)
		rounds[food].append(g.turns)
		alerts.append(g.alert.value)
		check(g.alert.value == mini(100, g.turns / 3 * 2 + 5 + 6 + 2 + 20), "industrial alert ledger")
	check(alerts.size() == 100, "100 full industrial runs")
	print("通关警戒范围 ", alerts.min(), "–", alerts.max())
	for start in rounds:
		print(start, " turns: ", rounds[start].min(), "–", rounds[start].max())
	check(seen.size() == 14 and starts.size() == 8, "diverse terrain and starting positions")
	for b in missing:
		check(missing[b] > 0, "optional " + b)
	for source in played_without:
		check(played_without[source] > 0, "playthrough without " + source)
	print("Playthroughs without each source: ", played_without)
	print("1000 maps, 100 playthroughs. Missing sources across all maps: ", missing)


func test_rules():
	var expected = {
		"松树林": [["伐木场"], 0], "岩石群": [["采石场"], 0], "野果丛": [["果园"], 0],
		"肥沃土地": [["稻田"], 0], "灵草丛": [["采药棚"], 0], "黏土滩": [["采泥场"], 0], "竹林": [["伐木场"], 1],
		"百年古树": [["伐木场"], 2], "灵桃林": [["果园"], 1], "矿山": [["采石场"], 2],
		"河谷": [["稻田", "采药棚", "采泥场"], 1], "花谷": [["果园", "采药棚"], 1],
		"沃野": [["稻田"], 2], "原始森林": [["伐木场", "果园"], 1]
	}
	for name in expected:
		for b in Village.OPTIONS[0]:
			var g = Fixture.village()
			g.terrain[7] = name
			var ok = b in expected[name][0]
			check(g.build(7, b) == ok, name + " permits " + b)
			if not ok:
				check(g.stock["木材"] == 3 and not g.buildings[7], "incompatible construction is free")
				continue
			check(not g.simulate().possible, "unstaffed terrain has no yield")
			g.move_unit(3, 7)
			var recipe = g.Recipes.BOOK[g.production.plans[7].order[0]]
			var result = g.simulate()
			var amount = recipe.levels[0] + expected[name][1] + {"稻田": 1, "采药棚": 2}.get(b, 0)
			check(result.outputs[0][recipe.product] == amount, name + " primary")
			var herb = 1 if name in ["百年古树", "灵桃林"] else 0
			if recipe.product != "灵草":
				check(result.stock["灵草"] == herb, name + " extra")
			check(g.end_turn() and result.stock == g.stock, "preview matches harvest")
			var terrain = g.terrain.duplicate()
			check(g.demolish(7) and g.terrain == terrain, "demolition preserves land")
			g.stock["木材"] = 3
			check(g.build(7, b) and not g.production.plans[7].paused, "redevelop land")


func test_moves():
	var g = Fixture.village()
	g.terrain[5] = "百年古树"
	g.stock["木板"] = 3
	g.stock["石砖"] = 1
	g.move_unit(0, 0)
	g.production.pin(0, "伐木")
	check(g.upgrade(0), "upgrade")
	check(not g.move_building(0, 3) and not g.move_building(0, 8), "wrong site and region")
	check(g.move_building(0, 5), "move to ancient tree")
	check(g.slots[5] == 0 and g.production.plans[5].fixed == "伐木", "worker and policy follow")
	check(g.simulate().outputs[0]["木材"] == 7 and g.simulate().stock["灵草"] == 1, "stack bonuses")
	check(g.demolition_preview(5).refund == {"木板": 1}, "investment follows")
	g.stock["灵草"] = 10
	check(g.simulate().outputs[0]["木材"] == 7 and g.simulate().stock["灵草"] == 11, "extra has no cap")
	g.stock["灵草"] = 1
	g.production.targets["灵草"] = 1
	check(g.simulate().stock["灵草"] == 1 and g.simulate().details[5].extra == "", "extra target")
	g.production.targets["灵草"] = 0
	g.production.targets["木材"] = 10
	g.stock["木材"] = 10
	check(not g.simulate().possible, "no extra when main at target")
	g.stock["木材"] = 9
	check(g.simulate().stock["木材"] == 15 and g.simulate().stock["灵草"] == 2, "full harvest over target")
	g.stock["木材"] = 0
	g.production.plans[5].paused = true
	check(not g.simulate().possible, "no extra when paused")
	g.production.plans[5].paused = false
	check(g.move_building(5, 0) and g.simulate().outputs[0]["木材"] == 5, "bonus stays on land")

	g = Fixture.village()
	check(g.build(6, "采药棚"), "develop flower valley")
	g.move_unit(1, 6)
	check(not g.move_building(1, 6), "reverse swap would put herbs in wild fruit")
	check(g.slots[6] == 1 and g.buildings[1] == "果园", "failed swap atomic")
	g.stock["木材"] = 6
	g.terrain[7] = "花谷"
	check(g.build(7, "果园") and g.move_building(6, 7), "compatible swap")
	check(g.buildings[7] == "采药棚" and g.slots[7] == 1, "transferred herb post")
	check(not g.build(7, "稻田") and g.stock["木材"] == 3, "incompatible conversion")
	check(g.build(7, "果园") and g.slots[7] == 1, "compatible conversion")


func test_board():
	var ui = Main.new()
	root.add_child(ui)
	ui.game = Fixture.village()
	var g = ui.game
	for i in g.BOARD_SIZE:
		var tile = ui.tile(i)
		check(tile.position.y > ui.CALENDAR.end.y and tile.end.y < ui.PAGE_LEFT.position.y, "within board")
		for j in i:
			check(not tile.intersects(ui.tile(j)), "no overlapping slots")
	ui.click(ui.tile(7).get_center())
	check(ui.choices == ["稻田", "采药棚", "采泥场"], "river valley menu")
	ui.click(ui.choice_rect(0).get_center())
	ui.click(ui.card(1).get_center())
	ui.click(ui.tile(7).get_center())
	check(g.simulate().outputs[0]["粮食"] == 6, "rabbit and valley in spring")
	ui.click(ui.tile(7).position + Vector2(120, 78))
	check(ui.dialog == "manage" and "改建" in ui.choices, "occupied tile footer")
	ui.click(ui.choice_rect(ui.choices.find("移动建筑")).get_center())
	ui.click(ui.tile(3).get_center())
	check(ui.moving == 7 and g.slots[7] == 1, "invalid destination")
	ui.click(ui.tile(2).get_center())
	check(ui.moving == -1 and g.slots[2] == 1, "compatible destination")
	ui.click(ui.tile(2).position + Vector2(120, 78))
	check("改建" not in ui.choices, "single building type")
	ui.dismiss()
	ui.click(ui.RESET.get_center())
	ui.click(ui.CANCEL.get_center())
	check(g == ui.game, "cancel reset")
	ui.click(ui.RESET.get_center())
	ui.click(ui.CONFIRM.get_center())
	check(g != ui.game and ui.game.terrain.size() == 8, "generate new map")
	ui.queue_free()


func run():
	test_maps()
	test_rules()
	test_moves()
	test_board()
	print("Terrain checks: %d, failures: %d" % [checks, failures])
	quit(failures)

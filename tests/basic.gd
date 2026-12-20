extends SceneTree

const Village = preload("res://game/village.gd")


# 两组共用同一建设和派遣策略，仅后一组卖余木、买供奉原料和口粮。
func restock(g):
	var m = g.trade
	if not m.present(g):
		return
	var count = mini(g.stock["木材"] - 12, m.maximum(g, "木材", false))
	if count > 0:
		m.exchange(g, "木材", count, false)
	for key in ["酒水", "熟食", "灵草", "粮食", "野果"]:
		var available = m.maximum(g, key, true)
		if available > 0:
			m.exchange(g, key, available, true)


func play(seed_value, trading):
	var g = Village.new(seed_value)
	var mine = g.terrain.find("岩石群")
	var farm = maxi(g.buildings.find("稻田"), g.buildings.find("果园"))
	if not g.build(mine, "采石场"):
		return -1
	g.move_unit(0, g.buildings.find("伐木场"))
	g.move_unit(1, farm)
	g.move_unit(2, 13)
	g.move_unit(3, mine)
	g.production.reserve["木材"] = 2
	for t in 105:
		if trading:
			restock(g)
		if not g.buildings[14] and g.stock["木材"] >= 3:
			g.build(14, "简易工坊")
		var next = 13 if g.tiers[13] < 2 else farm
		if g.tiers[next] < 2:
			var cost = Village.UPGRADE_COST[g.tiers[next]]
			if g.can_afford(cost):
				g.upgrade(next)
			elif g.buildings[14]:
				var bricks = g.stock["石砖"] < cost["石砖"]
				var key = "简砌" if bricks else "简锯"
				if g.production.plans[14].fixed != key:
					g.production.pin(14, key)
				g.move_unit(3, mine if bricks and g.stock["石材"] < 4 else 14)
		else:
			g.move_unit(3, 19 if g.stock["贡品"] or g.kinds.size() > 4 else 18)
			if g.kinds.size() > 4:
				g.move_unit(4, 18)
		if not g.end_turn():
			break
		if g.stock["灵力"] >= Village.COSTS[g.level]:
			g.unseal()
		if g.won() and g.trade.learned.is_empty() and (trading or g.stock["铜钱"] == 8):
			return g.turns
	return -1


func _initialize():
	var failed = []
	var results = []
	for trading in [false, true]:
		var wins = []
		for n in 100:
			var turns = play(n, trading)
			if turns > 0:
				wins.append(turns)
			else:
				failed.append([n, trading])
		results.append(wins)
		var total = wins.reduce(func(a, b): return a + b, 0)
		print("Trade ", trading, ": ", wins.size(), " wins, turns ", wins.min(), "–", wins.max(), ", mean ", float(total) / maxi(1, wins.size()))
	if failed.is_empty():
		var faster = 0
		for n in 100:
			faster += int(results[1][n] < results[0][n])
		print("Faster with trade: ", faster, "/100")
	else:
		print("Failed seeds: ", failed)
	quit(0 if failed.is_empty() else 1)

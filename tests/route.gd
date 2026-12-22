extends RefCounted

# 全程只使用保证出现在每局的第一张任务卡。手动分派第四只小妖，
# 采够石材后在同一座简易工坊切换配方，不直接发放材料。
static func step(g, farm, mine):
	var orders = g.orders
	if orders.selected < 0:
		orders.accept(g, 0)
	if orders.ready(g):
		return orders.claim(g)
	var stage = orders.completed.size()
	if stage == 3:
		for i in [13, farm]:
			if g.tiers[i] == 0 and g.can_afford(g.UPGRADE_COST[0]):
				g.upgrade(i)
	if g.buildings[14]:
		var bricks = stage == 2 and g.stock["石砖"] < 4 or stage == 3 and g.stock["石砖"] < 1
		var key = "简砌" if bricks else "简锯"
		if g.production.plans[14].fixed != key:
			g.production.pin(14, key)
		g.move_unit(3, mine if bricks and g.stock["石材"] < 4 else 14)
	if not g.end_turn():
		return false
	if orders.ready(g):
		return orders.claim(g)
	return true

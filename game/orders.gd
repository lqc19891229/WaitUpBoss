extends RefCounted

const STAGES = preload("res://data/orders.gd").STAGES
var goal = STAGES.size()
var offers = []
var completed = []
var selected = -1
var progress = {}


func _init(map_seed):
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(["orders", map_seed])
	for stage in STAGES:
		offers.append([stage[0], stage[rng.randi_range(1, stage.size() - 1)]])


func current():
	return {} if selected < 0 else offers[completed.size()][selected]


func accept(g, index):
	if g.locked() or index not in [0, 1] or selected == index:
		return false
	selected = index
	progress.clear()
	g.message = "已接「%s」。达标后点击任务卡领取奖励。" % current().name
	return true


func count(g, order, key, preview = null):
	match order.type:
		"拥有":
			match key:
				"采集建筑":
					return g.MOUNTAIN_SIZE - g.buildings.slice(0, g.MOUNTAIN_SIZE).count("")
				"二级及以上":
					return g.tiers.count(1) + g.tiers.count(2)
				"三级建筑":
					return g.tiers.count(2)
				"常驻小妖":
					return g.kinds.size()
			return g.buildings.count(key)
		"交付":
			var inventory = g.stock if preview == null else preview.stock
			return maxi(0, inventory[key] - (g.logging_reserve() if key == "木材" else 0))
	var value = progress.get(key, 0)
	if preview != null and preview.possible:
		if order.type == "连续":
			var n = preview.needs
			return value + 1 if n.fed == n.need and n.fuel == n.due else 0
		for row in preview.outputs:
			value += row.get(key, 0)
	return value


func ready(g, preview = null):
	var order = current()
	if not order:
		return false
	for key in order.goals:
		if count(g, order, key, preview) < order.goals[key]:
			return false
	return true


func record_month(g, result):
	var order = current()
	if order and order.type in ["生产", "连续"]:
		for key in order.goals:
			progress[key] = count(g, order, key, result)


func cost():
	var order = current()
	return order.goals if order and order.type == "交付" else {}


func claim(g):
	if g.finished() or not ready(g):
		return false
	var order = current()
	for key in cost():
		g.stock[key] -= order.goals[key]
	for key in order.reward:
		g.stock[key] += order.reward[key]
	completed.append(order.name)
	selected = -1
	progress.clear()
	if g.won():
		g.cards.deal(g)
		g.message = "大王归来！共用 %d 个月完成全部任务。" % g.turns
		g.profile.record_win()
	else:
		g.alert.record("任务", g.Alert.ORDERS[completed.size() - 1], g.turns)
		g.message = "完成「%s」，获得 %s。请选择下一道任务。" % [order.name, g.material_label(order.reward)]
		g.waiting.append(g.visitors.pop_back())
		g.settle_waiting()
		if g.waiting:
			g.message += " 伙伴在村口等候。"
	return true

extends RefCounted

const Config = preload("res://data/orders.gd")
const STAGES = Config.STAGES
var goal = STAGES.size()
var offers = []
var completed = []
var selected = -1
var progress = {}
var building_rewards = []


func _init(map_seed, expanded = true):
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(["orders", map_seed])
	for i in STAGES.size():
		var stage = STAGES[i]
		var choices = stage.slice(1)
		if expanded and i in Config.FOOD_STAGES:
			choices.append(Config.FOOD_STAGES[i])
		offers.append([stage[0], choices[rng.randi_range(0, choices.size() - 1)]])
	# 每个非终局阶段奖励一张随机建筑卡；固定种子防止改接任务刷卡。
	var buildings = preload("res://data/buildings.gd")
	var pool = buildings.RANDOM_PRICES.keys()
	if not expanded:
		for b in buildings.FOOD_RANDOM:
			pool.erase(b)
	for i in goal - 1:
		building_rewards.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))


func reward_card():
	return building_rewards[completed.size()] if completed.size() < building_rewards.size() else ""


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
					return g.buildings.filter(func(b): return b in g.OPTIONS[0]).size()
				"二级及以上":
					return g.tiers.count(1) + g.tiers.count(2)
				"三级建筑":
					return g.tiers.count(2)
				"常驻小妖":
					return g.kinds.size() - (preview.morale.departures.size() if preview != null else 0)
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
	var reward = reward_card()
	for key in cost():
		g.stock[key] -= order.goals[key]
	for key in order.reward:
		g.stock[key] += order.reward[key]
	completed.append(order.name)
	selected = -1
	progress.clear()
	if g.won():
		g.cards.deal(g)
		g.message = "大王归来！任务 %d + 民心 %d，历时 %d 个月。" % [completed.size(), g.morale.points, g.turns]
		g.profile.record_win()
	else:
		g.alert.record("任务", g.Alert.ORDERS[completed.size() - 1], g.turns)
		g.cards.grant_random(reward)
		g.message = "完成「%s」，获得%s建筑卡 ×1、%s。请选择下一道任务。" % [order.name, reward, g.material_label(order.reward)]
		g.waiting.append(g.visitors.pop_back())
		g.settle_waiting()
		if g.waiting:
			g.message += " 伙伴在村口等候。"
	return true

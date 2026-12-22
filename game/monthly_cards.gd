extends RefCounted

# 一局只抽一次资源。四张已选资源按卡号记录，同名牌也能分别放置。
const SITE_COUNT = 4
const HELPER = SITE_COUNT * 2
const BUILDING = HELPER + 1
var hand = []
var sources = [-1, -1, -1, -1]
var guest_plot = -1


func deal(g):
	guest_plot = -1
	if g.locked():
		hand.clear()
		return
	if hand.is_empty():
		for land in g.terrain:
			hand.append({"type": "资源", "name": land})
		hand.append({})
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(["monthly_helper", g.map_seed, g.turns])
	var kind = rng.randi_range(0, g.YAO.size() - 1)
	hand[HELPER] = {"type": "小妖", "name": g.YAO[kind], "kind": kind}


func return_source(g, slot):
	if g.locked() or slot < 0 or slot >= SITE_COUNT or sources[slot] < 0:
		return false
	var b = g.buildings[slot + SITE_COUNT]
	if b:
		g.message = "第 %d 格正供%s使用，迁走或拆除建筑后可收回资源牌。" % [slot + 1, b]
		return false
	g.message = "%s 已回到本局资源牌。" % g.terrain[sources[slot]]
	sources[slot] = -1
	return true


func has_building():
	return hand.size() > BUILDING


func can_place(g, b, i):
	return i >= 0 and i < g.BOARD_SIZE and not g.buildings[i] and b in g.options_at(i)


func craft_error(g, b):
	if g.locked() or not g.card_mode or g.Buildings.region(b) < 0:
		return "当前无法合成。"
	if has_building():
		return "请先摆放建筑牌，或右键退回建材。"
	if not g.trade.unlocked(b):
		return "需要先向商人购买蓝图。"
	var price = g.build_cost(b)
	if not g.can_afford(price):
		return "需要 " + g.material_label(price)
	for i in g.BOARD_SIZE:
		if can_place(g, b, i):
			return g.building_reserve_error(b, price)
	if g.Buildings.region(b) == 0:
		return "先放入能建%s的资源牌，并留出对应建筑格。" % b
	return "没有适合的空地。"


func craft(g, b):
	var reason = craft_error(g, b)
	if reason:
		g.message = reason
		return false
	var price = g.build_cost(b)
	if not g.pay_materials(price):
		return false
	hand.append({"type": "建筑", "name": b, "cost": price})
	g.message = "已消耗 %s 合成%s。把金色建筑牌放到高亮空格，右键点牌退回建材。" % [g.material_label(price), b]
	return true


func refund(g):
	if g.locked() or not has_building():
		return false
	var c = hand.pop_back()
	for key in c.cost:
		g.stock[key] += c.cost[key]
	g.message = "已撤销%s，退回 %s。" % [c.name, g.material_label(c.cost)]
	return true


func error(g, index, target = -1):
	if g.locked() or index < 0 or index >= hand.size():
		return "当前无法出牌。"
	var c = hand[index]
	if index < HELPER:
		if not g.card_mode or target < 0 or target >= SITE_COUNT:
			return "请选择绿色的资源取得格。"
		if index in sources:
			return "这张资源牌已放置。"
		if sources[target] >= 0:
			return "该格已有资源，右键可以收回未开发的资源牌。"
	elif index == BUILDING:
		if not can_place(g, c.name, target):
			return "请把%s放在对应的建筑空格。" % c.name
	elif guest_plot >= 0:
		return "右键召回本月帮工后可重新指派。"
	elif target < 0 or target >= g.BOARD_SIZE or not g.production.plans[target] or g.slots[target] >= 0:
		return "请指派到生产建筑的空闲岗位。"
	return ""


func play(g, index, target = -1):
	var reason = error(g, index, target)
	if reason:
		g.message = reason
		return false
	var c = hand[index]
	if index == BUILDING:
		return g.place_crafted(target)
	if index < HELPER:
		sources[target] = index
		var options = "、".join(g.options_at(target + SITE_COUNT))
		g.message = "%s 已放入资源格 %d。点右侧 %d 号采集建筑格，可建%s。" % [c.name, target + 1, target + 1, options]
	else:
		guest_plot = target
		g.message = "%s 本月在%s帮工，右键可召回。" % [c.name, g.buildings[target]]
	return true


func recall():
	guest_plot = -1

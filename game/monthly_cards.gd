extends RefCounted

# 每月四个固定牌位。小妖牌只代表当月帮工，始终与常驻人口分开。
const LIMIT = 2
const SUPPLIES = {
	"木材": 3, "石材": 3, "粮食": 3, "野果": 3, "黏土": 3, "灵草": 2,
	"木板": 1, "石砖": 1, "熟食": 2, "木炭": 1, "木桶": 1, "陶器": 1,
	"酒水": 1, "药品": 1
}
const HELPER = 3
var hand = []
var remaining = 0
var guest_plot = -1


func deal(g):
	hand.clear()
	guest_plot = -1
	remaining = 0
	if g.locked():
		return
	remaining = LIMIT
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(["monthly_cards", g.map_seed, g.turns])
	var goods = SUPPLIES.keys()
	g.Trade.shuffle_with(goods, rng)
	# 开局送一套可连出的牌，每张地图都保证有空岩石群。
	if g.turns == 0:
		goods = ["木材", "粮食", "石材"]
	for i in 2:
		hand.append(supply(goods[i]))
	var available = []
	for i in g.BOARD_SIZE:
		if g.buildings[i]:
			continue
		for b in g.options_at(i):
			if b not in available and g.trade.unlocked(b):
				available.append(b)
	if available:
		available.sort()
		var b = "采石场" if g.turns == 0 and "采石场" in available else available[rng.randi_range(0, available.size() - 1)]
		var price = g.build_cost(b)
		# 减免第一种建材一份，返还和库存保护均按实际支付计算。
		price[price.keys()[0]] -= 1
		hand.append({"type": "建筑", "name": b, "cost": price, "used": false})
	else:
		hand.append(supply(goods[2]))
	var kind = 4 if g.turns == 0 else rng.randi_range(0, g.YAO.size() - 1)
	hand.append({"type": "小妖", "name": g.YAO[kind], "kind": kind, "used": false})


func supply(key):
	return {"type": "资源", "name": key, "amount": SUPPLIES[key], "used": false}


func error(g, index, target = -1):
	if g.locked() or index < 0 or index >= hand.size():
		return "当前无法出牌。"
	var c = hand[index]
	if c.used:
		return "这张牌已打出。"
	if not remaining:
		return "本月出牌次数已用完。"
	if c.type == "资源":
		return "" if target == -1 else "请点击资源牌，或拖到顶部库存。"
	if target < 0 or target >= g.BOARD_SIZE:
		return "请选择棋盘上的地块。"
	if c.type == "建筑":
		if g.buildings[target] or c.name not in g.options_at(target):
			return "请选择可以建造%s的空地。" % c.name
		if not g.trade.unlocked(c.name):
			return "尚未获得这张蓝图。"
		if not g.can_afford(c.cost):
			return "建材不足，需要 " + g.material_label(c.cost)
	elif not g.production.plans[target] or g.slots[target] >= 0:
		return "请把小妖放到无人值守的生产建筑。"
	return ""


func play(g, index, target = -1):
	var reason = error(g, index, target)
	if reason:
		g.message = reason
		return false
	var c = hand[index]
	match c.type:
		"资源":
			g.stock[c.name] += c.amount
			g.message = "已入库  ·  %s +%d" % [c.name, c.amount]
		"建筑":
			if not g.construct(target, c.name, c.cost.duplicate()):
				return false
		"小妖":
			guest_plot = target
			g.message = "%s 本月在%s帮工，右键召回可退还出牌次数。" % [c.name, g.buildings[target]]
	c.used = true
	remaining -= 1
	return true


func recall():
	if guest_plot < 0:
		return
	guest_plot = -1
	hand[HELPER].used = false
	remaining += 1

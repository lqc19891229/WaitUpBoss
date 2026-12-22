extends RefCounted

# 左侧三张按月更新。最右侧只放已经支付过建材的建筑牌，跨月保留。
const LIMIT = 2
const HELPER = 2
const BUILDING = 3
const SUPPLIES = {
	"木材": 3, "石材": 3, "粮食": 3, "野果": 3, "黏土": 3, "灵草": 2,
	"木板": 1, "石砖": 1, "熟食": 2, "木炭": 1, "木桶": 1, "陶器": 1,
	"酒水": 1, "药品": 1
}
var hand = []
var remaining = 0
var guest_plot = -1


func deal(g):
	var saved = hand[BUILDING] if has_building() else {}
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
	if g.turns == 0:
		hand.append(supply("木材", 12))
		hand.append(supply("粮食", 6))
	else:
		for i in 2:
			hand.append(supply(goods[i], SUPPLIES[goods[i]]))
	var kind = rng.randi_range(0, g.YAO.size() - 1)
	hand.append({"type": "小妖", "name": g.YAO[kind], "kind": kind, "used": false})
	if saved:
		hand.append(saved)


func supply(key, amount):
	return {"type": "资源", "name": key, "amount": amount, "used": false}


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
			return ""
	return "没有适合的空地。"


func craft(g, b):
	var reason = craft_error(g, b)
	if reason:
		g.message = reason
		return false
	var price = g.build_cost(b)
	if not g.pay_materials(price):
		return false
	hand.append({"type": "建筑", "name": b, "cost": price, "used": false})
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
	if index == BUILDING:
		if not can_place(g, c.name, target):
			return "请把%s放在对应的空格。" % c.name
		return ""
	if c.used:
		return "这张牌已打出。"
	if not remaining:
		return "本月出牌次数已用完。"
	if c.type == "资源":
		return "" if target == -1 else "请点击资源牌，或拖到顶部库存。"
	if target < 0 or target >= g.BOARD_SIZE or not g.production.plans[target] or g.slots[target] >= 0:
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
	if c.type == "资源":
		g.stock[c.name] += c.amount
		g.message = "已入库  ·  %s +%d。点空格选择配方，消耗库存合成建筑牌。" % [c.name, c.amount]
	else:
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

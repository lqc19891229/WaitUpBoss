extends RefCounted
const Village = preload("res://game/village.gd")

# 将经济和交互回归用例固定在同时拥有稻田、果园的局面。随机开局另见 terrain.gd。
static func village():
	var g = Village.new(164)  # 前两年均为普通天气，隔离基础经济测试。
	# 生产与建筑测试覆盖已解锁后的全部路线，真实开局和交易另测。
	g.stock["野果"] = 0
	g.trade.deck = g.Trade.BLUEPRINTS.keys()
	g.trade.learned = g.trade.deck.duplicate()
	g.terrain = ["松树林", "野果丛", "肥沃土地", "岩石群", "灵草丛", "松树林", "花谷", "河谷"]
	for i in g.MOUNTAIN_SIZE:
		g.buildings[i] = ["伐木场", "果园", "稻田"][i] if i < 3 else ""
		g.production.plans[i] = g.Production.new_plan(g.buildings[i])
	return g


static func normal_site(b):
	for land in Village.Terrain.NORMAL:
		if b in Village.Terrain.SITES[land].options:
			return land
	return ""

extends RefCounted
const Village = preload("res://game/village.gd")

# 将经济和交互回归用例固定在同时拥有稻田、果园的局面。随机开局另见 terrain.gd。
static func village():
	var g = Village.new(164)  # 前两年均为普通天气，隔离基础经济测试。
	# 生产与建筑测试授予充足的随机卡以覆盖全部路线，真实开局和交易另测。
	g.stock["野果"] = 0
	for b in g.Buildings.RANDOM_PRICES:
		g.cards.grant_random(b, 30)
	g.terrain = ["松树林", "野果丛", "肥沃土地", "岩石群", "灵草丛", "松树林", "花谷", "河谷"]
	for i in g.MOUNTAIN_SIZE:
		g.buildings[i] = ["伐木场", "果园", "稻田"][i] if i < 3 else ""
		g.production.plans[i] = g.Production.new_plan(g.buildings[i])
	return g


static func normal_site(b):
	for land in Village.Terrain.NORMAL + Village.Terrain.FOOD_SITES:
		if b in Village.Terrain.SITES[land].options:
			return land
	return ""


# 在需要验证终局锁定或奖励的单元测试中准备当前任务，完整经营路线见 cards.gd。
static func complete(g):
	var o = g.orders
	if o.selected < 0:
		o.accept(g, 0)
	var task = o.current()
	if task.type == "交付":
		for key in task.goals:
			g.stock[key] = maxi(g.stock[key], task.goals[key])
	elif task.type == "拥有":
		if "二级及以上" in task.goals:
			g.tiers[0] = 1
			g.tiers[1] = 1
	else:
		o.progress = task.goals.duplicate()
	return o.claim(g)


static func final_order(g):
	g.orders.completed = ["开山立寨", "灶火不息", "修缮山门", "百业兴旺"]
	g.orders.accept(g, 0)

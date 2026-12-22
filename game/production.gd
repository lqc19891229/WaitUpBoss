extends RefCounted
const Recipes = preload("res://data/recipes.gd")

# 每种产物分别检查全村和单栋目标。0 表示不限。
const HEAT = 3
var reserve = {}
var targets = {}
var plans = []

const FOODS = ["熟食", "野果", "粮食", "蘑菇", "糕点", "腌货"]
var edible = {"熟食": true, "野果": true, "粮食": true, "蘑菇": true, "糕点": true, "腌货": true}
var protect_meals = true
# 开工前检查库存，独立于配方扣款后的最低保留量。
var stop_below = {"粮食": 0, "木材": 0}
# 上回合短缺只影响这回合的工坊。采集不受短缺影响。
var penalty = 0


func _init(resources, buildings):
	for key in resources:
		reserve[key] = 0
		targets[key] = 0
	for b in buildings:
		plans.append(new_plan(b))


static func new_plan(b):
	if b not in Recipes.BUILDINGS:
		return {}
	return {
		"order": Recipes.available(b, 0),
		"disabled": Recipes.OPTIONAL.get(b, []).duplicate(),
		"fixed": "",
		"paused": false,
		"limits": {},
		"preferred": {}
	}


func toggle(i, key):
	var plan = plans[i]
	if key not in plan.order:
		return
	if key in plan.disabled:
		plan.disabled.erase(key)
	else:
		plan.disabled.append(key)
		if plan.fixed == key:
			plan.fixed = ""


func pin(i, key):
	var plan = plans[i]
	if key not in plan.order:
		return
	plan.disabled.erase(key)
	plan.fixed = "" if plan.fixed == key else key


func shift(i, key, direction):
	var order = plans[i].order
	var j = order.find(key)
	if j < 0 or j + direction < 0 or j + direction >= order.size():
		return
	order.remove_at(j)
	order.insert(j + direction, key)


func protected_spend(stock, cost):
	var warnings = []
	for key in cost:
		var left = stock[key] - cost[key]
		if left < 0:
			return ""
		if cost[key] > 0 and left < reserve[key]:
			warnings.append("%s余 %d，保留 %d" % [key, left, reserve[key]])
	return "   /   ".join(warnings)


func meal_count(stock, cost, sharing):
	var count = 0
	for food in FOODS:
		if edible[food]:
			var left = stock[food] - cost.get(food, 0)
			count += left
			if food == "熟食":
				count += mini(left, sharing)
	return count


# 目标只决定是否开工。各建筑使用轮到自己时的库存，最后一批完整入库。
func at_target(stock, product, local_limit = 0):
	var count = stock[product]
	return ((targets[product] > 0 and count >= targets[product])
		or (local_limit > 0 and count >= local_limit))


# 纯计算。只以传入的临时库存为准，试算失败不会预扣任何材料。
func inspect_batch(stock, key, tier, bonus, limit, mouths, sharing, wood_floor, preferred = []):
	var product = Recipes.BOOK[key].product
	if product == "酒水" and stock["粮食"] < stop_below["粮食"]:
		return {"reason": "粮食低于%d" % stop_below["粮食"]}
	var amount = Recipes.amount(key, tier, bonus)
	if at_target(stock, product, limit):
		return {"reason": "已达目标"}
	var first_reason = ""
	for cost in Recipes.variants(key, tier, preferred):
		var reason = ""
		if cost and stock["木材"] < stop_below["木材"]:
			reason = "木材低于%d" % stop_below["木材"]
		if not reason:
			for k in cost:
				if stock[k] < cost[k]:
					reason = "缺%d%s" % [cost[k] - stock[k], k]
				elif k == "木材" and stock[k] - cost[k] < wood_floor:
					reason = "为伐木场留木"
				elif stock[k] - cost[k] < reserve[k]:
					reason = "保留" + k
				if reason:
					break
		if not reason and product in ["酒水", "面粉", "糕点", "腌货"] and protect_meals:
			var after = meal_count(stock, cost, sharing)
			if edible.get(product, false):
				after += maxi(1, amount - penalty)
			if after < mini(meal_count(stock, {}, sharing), mouths):
				reason = "优先留饭"
		if not reason:
			return {"reason": "", "amount": maxi(1, amount - penalty) if cost else amount, "cost": cost}
		if not first_reason or reason == "优先留饭":
			first_reason = reason
	return {"reason": first_reason}


func apply_batch(stock, key, batch):
	# 直接扣除本批次在检查保留量时用过的原料。
	for k in batch.cost:
		stock[k] -= batch.cost[k]
	stock[Recipes.BOOK[key].product] += batch.amount


# 每个生产建筑每次只做一批。为面板同时计算所有路线的阻塞原因。
func plan_step(stock, i, tier, bonus, staffed, mouths, weather, sharing, wood_floor):
	var plan = plans[i]
	var step = {"key": "", "amount": 0, "status": "", "reasons": {}}
	if plan.paused:
		step.status = "已暂停"
	elif not staffed:
		step.status = "待入驻"
	var reason = ""
	for key in plan.order:
		var product = Recipes.BOOK[key].product
		var adjustment = bonus + Recipes.weather_bonus(key, weather)
		var batch = inspect_batch(stock, key, tier, adjustment, plan.limits.get(product, 0), mouths, sharing, wood_floor, plan.preferred.get(key, []))
		var blocked = batch.reason
		if key in plan.disabled:
			blocked = "已禁用"
		elif plan.fixed and key != plan.fixed:
			blocked = "未指定"
		elif not step.status and not step.key:
			if not blocked:
				step.key = key
				step.amount = batch.amount
				step.cost = batch.cost
			elif not reason or blocked == "优先留饭":
				reason = blocked
		step.reasons[key] = blocked
	if not step.key and not step.status:
		step.status = reason if reason else "全部禁用"
	return step


# 无对应生产建筑时，只允许一只手牌小妖应急采集，优先补足重建伐木场的木材。
func emergency_resource(game):
	# 卡牌棋盘只有派到建筑岗位的小妖会生产，待命小妖不自动采集。
	if game.card_mode:
		return ""
	if "伐木场" not in game.buildings and game.stock["木材"] < game.BUILD_COST:
		return "木材"
	if "果园" not in game.buildings and "稻田" not in game.buildings:
		if game.stock["野果"] + game.stock["粮食"] < game.EMERGENCY_FOOD:
			return "野果"
	return ""


# 生产结束后才从临时库存扣口粮和燃料。无有效生产时只显示需求。
func upkeep(game, stock, possible, due, mouths):
	var result = {
		"need": mouths, "fed": 0, "used": {}, "shared": 0,
		"fuel": 0, "due": due, "wood": 0, "coal": 0,
		"medicine": 0, "relief": 0, "next_penalty": penalty
	}
	if not possible:
		return result
	for food in FOODS:
		if not edible[food]:
			continue
		if food == "熟食":
			result.shared = mini(mini(stock[food], game.shared_meals()), mouths / 2)
			result.fed += result.shared
		var amount = mini(stock[food], mouths - result.fed)
		if amount > 0:
			stock[food] -= amount
			result.used[food] = amount
			result.fed += amount
	# 缺失伐木场时，保住重建所需的木材，避免每回合拾取的木材立刻烧完。
	var protected_wood = game.BUILD_COST if "伐木场" not in game.buildings else 0
	# 每炭供 3 热力。先抵整组，余量优先用木，木材不足才追加一炭。
	var wood = maxi(0, stock["木材"] - protected_wood)
	var coal = maxi(0, stock["木炭"] - reserve["木炭"])
	result.coal = mini(coal, due / HEAT)
	var rest = due - result.coal * HEAT
	if rest > wood and result.coal < coal:
		result.coal += 1
		rest = 0
	result.wood = mini(wood, rest)
	result.fuel = mini(due, result.coal * HEAT + result.wood)
	stock["木材"] -= result.wood
	stock["木炭"] -= result.coal
	result.next_penalty = int(result.fed < mouths) + int(result.fuel < due)
	# 按建筑格编号处理，每馆每月至多用药一次，不补发物资。
	for i in game.BOARD_SIZE:
		if not result.next_penalty:
			break
		if game.buildings[i] != "医馆":
			continue
		var cost = game.MEDICINE_COST[game.tiers[i]]
		if stock["药品"] - cost < reserve["药品"]:
			continue
		var relief = mini(result.next_penalty, 1 + game.worker_bonus(i))
		result.next_penalty -= relief
		result.relief += relief
		result.medicine += cost
		stock["药品"] -= cost
	return result


# 一次全村试算。按资源流向结算，同阶段按格号排序。
func simulate(game):
	var calendar = game.calendar()
	var sharing = game.shared_meals()
	var meals = game.kinds.size() + calendar.weather.food
	var stock = game.stock.duplicate()
	var fired = []
	var details = {}
	var resource_usage = {}
	var yields = []
	for row in game.ROWS:
		yields.append({})
	# 先采集再加工，同类按建筑格编号。建筑搬迁不改变生产阶段。
	var producers = []
	for category in [0, 2]:
		for i in plans.size():
			if plans[i] and game.category(i) == category:
				producers.append(i)
	var stopped = game.locked()
	var emergency = "" if stopped else emergency_resource(game)
	var gathered = false
	if emergency and game.hand and not at_target(stock, emergency):
		stock[emergency] += 1
		yields[0][emergency] = 1
		gathered = true

	var wood_floor = game.logging_reserve()
	for i in producers:
		if stopped:
			details[i] = {"status": "结算结束", "key": "", "amount": 0, "extra": "", "reasons": {}}
			continue
		var source = -1
		if game.card_mode and game.category(i) == 0:
			source = game.cards.links.find(i)
			if source < 0 or game.cards.source_card(source).get("remaining", 0) <= 0:
				var reasons = {}
				for key in plans[i].order:
					reasons[key] = "缺少资源点"
				details[i] = {"status": "缺少资源点", "key": "", "amount": 0, "extra": "", "reasons": reasons}
				continue
		var bonus = game.worker_bonus(i) + game.site_bonus(i) + game.morale_bonus(i)
		bonus += game.output_bonus(game.buildings[i], calendar)
		var step = plan_step(stock, i, game.tiers[i], bonus, game.worker_kind(i) >= 0, meals, calendar.weather, sharing, wood_floor)
		step.extra = ""
		details[i] = step
		if not step.key:
			continue
		# 储量以主产物单位计，最后一批最多取剩余储量；不扣副产物。
		if source >= 0:
			step.amount = mini(step.amount, game.cards.source_card(source).remaining)
			resource_usage[source] = step.amount
		apply_batch(stock, step.key, step)
		fired.append(i)
		var product = Recipes.BOOK[step.key].product
		var output = yields[game.category(i)]
		output[product] = output.get(product, 0) + step.amount
		# 仅主产物实际入库后才有副产物。副产物达标时不阻塞主产物。
		var extra = game.extra_product(i)
		if extra and not at_target(stock, extra):
			stock[extra] += 1
			output[extra] = output.get(extra, 0) + 1
			step.extra = extra
	var possible = gathered or not fired.is_empty()
	var needs = upkeep(game, stock, possible, calendar.fuel, meals)
	var morale = game.morale.evaluate(game, stock, needs, calendar, possible)
	var delta = {}
	var terms = []
	for key in stock:
		var change = stock[key] - game.stock[key]
		delta[key] = change
		if change:
			terms.append("%s %+d" % [key, change])
	return {
		"calendar": calendar,
		"stock": stock,
		"active": fired,
		"label": "  ".join(terms) if terms else "库存不变",
		"delta": delta,
		"possible": possible,
		"needs": needs,
		"morale": morale,
		"details": details,
		"outputs": yields,
		"resource_usage": resource_usage,
		"emergency": emergency,
		"gathered": gathered
	}

extends RefCounted

# 每个种族独立记录士气；数值只在正式卡牌局的有效月结后改变。
const BASE = [52, 55, 50, 48, 56, 54, 53, 49]
const FAVORS = ["酒水", "野果", "酒水", "陶器", "熟食", "野果", "熟食", "灵草"]
const PREMIUM = ["腌货", "糕点", "腌货", "糕点", "腌货", "糕点", "糕点", ""]
const HIGH = 85
const LOW = 30
const CRITICAL = 18
const LEAVE_MONTHS = 3
const RISE = 10
const FALL = 15
var values = BASE.duplicate()
var low_months = [0, 0, 0, 0, 0, 0, 0, 0]
# 可选择在口粮、燃料和医疗结算完毕后，额外提供偏好物资；默认不消耗。
var supply = [false, false, false, false, false, false, false, false]
var goodwill = 0
var points = 0


func threshold(earned = -1):
	return 8 + 2 * (points if earned < 0 else earned)


func bonus(kind):
	if kind < 0:
		return 0
	return 1 if values[kind] >= HIGH else (-1 if values[kind] < LOW else 0)


func average(g):
	if g.kinds.is_empty():
		return 0
	var total = 0
	for kind in g.kinds:
		total += values[kind]
	return roundi(float(total) / g.kinds.size())


# 纯试算：stock 是生产模块的副本，允许扣除试算中的犒赏；不改任何局内士气状态。
func evaluate(g, stock, needs, calendar, possible):
	var result = {"groups": [], "values": values.duplicate(), "low_months": low_months.duplicate(),
		"goodwill": goodwill, "points": points, "gain": 0, "earned": 0, "departures": [], "spent": {}}
	if not g.card_mode:
		return result
	var pop = g.kinds.size()
	if not pop:
		return result
	var food = roundi(62.0 * needs.fed / maxi(1, needs.need)) - 50
	var warmth = roundi(28.0 * needs.fuel / maxi(1, needs.due)) - 20
	var cooked = mini(6, roundi(6.0 * (needs.used.get("熟食", 0) + needs.used.get("糕点", 0) + needs.used.get("腌货", 0) + needs.shared) / pop))
	var housing = mini(10, roundi(10.0 * (g.pop_limit() - g.BASE_POP) / pop))
	var weather = -2 * calendar.weather.tier
	for kind in BASE.size():
		var count = g.kinds.count(kind)
		if not count:
			result.values[kind] = BASE[kind]
			result.low_months[kind] = 0
			continue
		var experts = 0
		for i in g.slots.size():
			if g.slots[i] >= 0 and g.kinds[g.slots[i]] == kind and g.worker_bonus(i) > 0:
				experts += 1
		var work = roundi(4.0 * experts / count)
		var favor = FAVORS[kind]
		var premium = PREMIUM[kind]
		var supplied = 0
		var premium_count = 0
		if possible and supply[kind]:
			if premium:
				premium_count = mini(count, maxi(0, stock[premium] - g.production.reserve[premium]))
				stock[premium] -= premium_count
				if premium_count:
					result.spent[premium] = result.spent.get(premium, 0) + premium_count
			var basic_count = mini(count - premium_count, maxi(0, stock[favor] - g.production.reserve[favor]))
			stock[favor] -= basic_count
			if basic_count:
				result.spent[favor] = result.spent.get(favor, 0) + basic_count
			supplied = basic_count + premium_count
		var preference = roundi((12.0 * supplied + 4.0 * premium_count) / count)
		var choices = premium + "/" + favor if premium else favor
		var target = clampi(BASE[kind] + food + warmth + cooked + housing + work + weather + preference, 0, 100)
		var next = values[kind]
		var streak = low_months[kind]
		var departing = false
		if possible:
			next = clampi(target, maxi(0, next - FALL), mini(100, next + RISE))
			streak = streak + 1 if next <= CRITICAL else 0
			if streak >= LEAVE_MONTHS:
				# 同种族最多一只/次，优先选择待命者，避免必然中断生产线。
				var id = -1
				for h in g.hand:
					if g.kinds[h] == kind:
						id = h
						break
				if id < 0:
					id = g.kinds.rfind(kind)
				result.departures.append(id)
				departing = true
				streak = 0
			if next >= HIGH:
				result.gain += 1
		result.values[kind] = next
		result.low_months[kind] = streak
		result.groups.append({"kind": kind, "count": count, "now": values[kind], "next": next, "target": target if possible else values[kind],
			"food": food if possible else 0, "warmth": warmth if possible else 0, "cooked": cooked, "housing": housing, "work": work,
			"weather": weather, "favor": choices, "supplied": supplied, "premium": premium_count, "preference": preference, "streak": streak, "departing": departing})
	if possible:
		result.goodwill += result.gain
		while result.goodwill >= threshold(result.points) and g.orders.completed.size() + result.points < g.orders.goal:
			result.goodwill -= threshold(result.points)
			result.points += 1
			result.earned += 1
	return result


func commit(g, result):
	values = result.values
	low_months = result.low_months
	goodwill = result.goodwill
	points = result.points
	var leaving = []
	var ids = result.departures.duplicate()
	ids.sort()
	ids.reverse()
	for id in ids:
		leaving.append(g.YAO[g.kinds[id]])
		g.remove_unit(id)
	for kind in BASE.size():
		if kind not in g.kinds:
			values[kind] = BASE[kind]
			low_months[kind] = 0
	return leaving

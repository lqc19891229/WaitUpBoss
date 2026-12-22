extends RefCounted
# 配方名是稳定策略键。inputs 为固定原料，groups 每组任选一种；各组同时满足，不混用同组原料。
# 使用 GDScript 常量，让导出的游戏随 preload 一并打包配置。
const BOOK = {
	"伐木": {"inputs": {}, "product": "木材", "levels": [3, 4, 5]},
	"采果": {"inputs": {}, "product": "野果", "levels": [3, 4, 5]},
	"采石": {"inputs": {}, "product": "石材", "levels": [2, 3, 4]},
	"采药": {"inputs": {}, "product": "灵草", "levels": [2, 3, 4]},
	"种粮": {"inputs": {}, "product": "粮食", "levels": [3, 5, 6]},
	"采泥": {"inputs": {}, "product": "黏土", "levels": [3, 4, 5]},
	"采菇": {"inputs": {}, "product": "蘑菇", "levels": [3, 4, 5]},
	"狩猎": {"inputs": {}, "product": "兽肉", "levels": [3, 4, 5]},
	"捕鱼": {"inputs": {}, "product": "鱼", "levels": [3, 4, 5]},
	"晒盐": {"inputs": {}, "product": "盐", "levels": [2, 3, 4]},
	"简锯": {"stars": 1, "material": "木材", "inputs": {}, "product": "木板", "levels": [2, 3, 4]},
	"刨板": {"stars": 2, "material": "木材", "inputs": {}, "product": "木板", "levels": [2, 3, 4]},
	"锯板": {"stars": 3, "material": "木材", "inputs": {}, "product": "木板", "levels": [2, 3, 4]},
	"简砌": {"stars": 1, "material": "石材", "inputs": {}, "product": "石砖", "levels": [2, 3, 4]},
	"烧砖": {"stars": 2, "material": "石材", "inputs": {}, "product": "石砖", "levels": [2, 3, 4]},
	"制砖": {"stars": 3, "material": "石材", "inputs": {}, "product": "石砖", "levels": [2, 3, 4]},
	"简桶": {"stars": 1, "material": "木板", "inputs": {}, "product": "木桶", "levels": [3, 4, 5]},
	"拼桶": {"stars": 2, "material": "木板", "inputs": {}, "product": "木桶", "levels": [3, 4, 5]},
	"制桶": {"stars": 3, "material": "木板", "inputs": {}, "product": "木桶", "levels": [3, 4, 5]},
	"闷炭": {"stars": 1, "material": "木材", "inputs": {}, "product": "木炭", "levels": [2, 3, 4]},
	"烧炭": {"stars": 3, "material": "木材", "inputs": {}, "product": "木炭", "levels": [2, 3, 4]},
	"粗陶": {"stars": 1, "material": "黏土", "inputs": {"木材": 1}, "product": "陶器", "levels": [2, 3, 4]},
	"烧陶": {"stars": 3, "material": "黏土", "inputs": {"木材": 1}, "product": "陶器", "levels": [2, 3, 4]},
	"煎药": {"stars": 1, "material": "灵草", "inputs": {}, "product": "药品", "levels": [2, 3, 4]},
	"制药": {"stars": 3, "material": "灵草", "inputs": {}, "product": "药品", "levels": [2, 3, 4]},
	"杂粮饭": {"stars": 2, "inputs": {"粮食": 4, "木材": 1}, "product": "熟食", "levels": [6, 7, 7]},
	"土酿": {"stars": 2, "inputs": {"粮食": 4}, "product": "酒水", "levels": [2, 3, 3]},
	"炊饭": {"stars": 1, "inputs": {"粮食": 4, "木材": 1}, "product": "熟食", "levels": [6, 7, 8]},
	"烤山果": {"stars": 1, "inputs": {"野果": 4, "木材": 1}, "product": "熟食", "levels": [6, 7, 8]},
	"精炊饭": {"stars": 3, "inputs": {"粮食": 2, "木材": 1}, "product": "熟食", "levels": [6, 8, 10]},
	"炭烤山果": {"stars": 3, "inputs": {"野果": 2, "木材": 1}, "product": "熟食", "levels": [6, 8, 10]},
	"灵草饭": {"stars": 3, "inputs": {"粮食": 2, "灵草": 1}, "product": "熟食", "levels": [9, 10, 11]},
	"陈年米酒": {"stars": 3, "inputs": {"粮食": 3}, "groups": [{"木桶": 1, "陶器": 1}], "product": "酒水", "levels": [4, 5, 6]},
	"陈年果酒": {"stars": 3, "inputs": {"野果": 3}, "groups": [{"木桶": 1, "陶器": 1}], "product": "酒水", "levels": [4, 5, 6]},
	"灵草酒": {"stars": 3, "inputs": {"粮食": 2, "灵草": 1}, "product": "酒水", "levels": [3, 4, 5]},
	"果酒": {"stars": 3, "inputs": {"野果": 3}, "product": "酒水", "levels": [2, 3, 3]},
	"米酒": {"stars": 3, "inputs": {"粮食": 3}, "product": "酒水", "levels": [2, 3, 3]},
	"山野炖煮": {"stars": 1, "inputs": {"木材": 1}, "groups": [{"蘑菇": 4, "兽肉": 3, "鱼": 3}], "product": "熟食", "levels": [6, 7, 8]},
	"百味鲜锅": {"stars": 3, "inputs": {}, "groups": [{"蘑菇": 2, "兽肉": 2, "鱼": 2}, {"木材": 1, "木炭": 1}], "product": "熟食", "levels": [6, 8, 10]},
	"磨粉": {"stars": 3, "inputs": {"粮食": 3}, "product": "面粉", "levels": [3, 4, 5]},
	"面糊": {"stars": 2, "inputs": {"面粉": 3, "木材": 1}, "product": "熟食", "levels": [6, 7, 8]},
	"精制糕点": {"stars": 3, "inputs": {"面粉": 2}, "groups": [{"野果": 1, "灵草": 1}, {"木材": 1, "木炭": 1}], "product": "糕点", "levels": [4, 5, 6]},
	"粗制糕点": {"stars": 1, "inputs": {"木材": 1}, "groups": [{"粮食": 3, "面粉": 3}, {"野果": 1, "灵草": 1}], "product": "糕点", "levels": [3, 4, 5]},
	"坛腌": {"stars": 3, "inputs": {"盐": 1}, "groups": [{"兽肉": 3, "鱼": 3, "蘑菇": 4}, {"陶器": 1, "木桶": 1}], "product": "腌货", "levels": [4, 5, 6]},
}
# 三级时只替换这四条配方的原料。
const MAX_INPUTS = {
	"炊饭": {"粮食": 3, "木材": 1},
	"烤山果": {"野果": 3, "木材": 1},
	"果酒": {"野果": 2},
	"米酒": {"粮食": 2}
}
const Buildings = preload("res://data/buildings.gd")
const BUILDINGS = Buildings.RECIPES
const OPTIONAL = Buildings.OPTIONAL


static func stars(key):
	return "★".repeat(BOOK[key].get("stars", 0))


static func products(keys):
	var result = []
	for key in keys:
		var product = BOOK[key].product
		if product not in result:
			result.append(product)
	return result


# 酸雨按产品结算，避免同一建筑的备用配方跟着受罚。
static func weather_bonus(key, weather):
	return -1 if BOOK[key].product in weather.get("products", []) else 0


static func available(b, tier):
	var keys = []
	for key in BUILDINGS[b]:
		if BOOK[key].get("tier", 0) <= tier:
			keys.append(key)
	return keys


static func fixed_inputs(key, tier = 0):
	if tier == 2 and key in MAX_INPUTS:
		return MAX_INPUTS[key]
	# 标准加工配方用星级计算主料。配方附加耗材（如烧陶用木）单独计入。
	var recipe = BOOK[key]
	if not recipe.has("material"):
		return recipe.inputs
	var cost = {recipe.material: 5 - recipe.stars}
	cost.merge(recipe.inputs)
	return cost


# Cartesian product of ingredient groups; aggregate repeated materials before availability checks.
static func variants(key, tier = 0, preferred = []):
	var all = [fixed_inputs(key, tier).duplicate()]
	for index in BOOK[key].get("groups", []).size():
		var group = BOOK[key].groups[index]
		var keys = group.keys()
		if index < preferred.size() and preferred[index] in keys:
			keys.erase(preferred[index])
			keys.push_front(preferred[index])
		var next = []
		for cost in all:
			for material in keys:
				var option = cost.duplicate()
				option[material] = option.get(material, 0) + group[material]
				next.append(option)
		all = next
	return all


static func inputs(key, tier = 0):
	return variants(key, tier)[0]


static func cost_label(cost):
	var parts = []
	for k in cost:
		parts.append("%d%s" % [cost[k], k])
	return " + ".join(parts)


static func amount(key, tier = 0, bonus = 0):
	var recipe = BOOK[key]
	var base = recipe.levels[tier] if recipe.has("levels") else recipe.amount
	return maxi(1, base + bonus)


static func label(key, tier = 0, bonus = 0):
	var recipe = BOOK[key]
	var parts = []
	var cost = fixed_inputs(key, tier)
	for k in cost:
		parts.append("%d%s" % [cost[k], k])
	for group in recipe.get("groups", []):
		var choices = []
		for k in group:
			choices.append("%d%s" % [group[k], k])
		parts.append("(" + "/".join(choices) + ")")
	var prefix = " + ".join(parts) + " → " if parts else ""
	return prefix + "%d%s" % [amount(key, tier, bonus), recipe.product]

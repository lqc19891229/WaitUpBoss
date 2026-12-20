extends RefCounted
# 配方名也是稳定的策略键。inputs 内的原料须同时满足，替代路线各占一项。
# 使用 GDScript 常量，让导出的游戏随 preload 一并打包配置。
const BOOK = {
	"伐木": {"inputs": {}, "product": "木材", "levels": [3, 4, 5]},
	"采果": {"inputs": {}, "product": "野果", "levels": [3, 4, 5]},
	"采石": {"inputs": {}, "product": "石材", "levels": [2, 3, 4]},
	"采药": {"inputs": {}, "product": "灵草", "levels": [2, 3, 4]},
	"种粮": {"inputs": {}, "product": "粮食", "levels": [3, 5, 6]},
	"采泥": {"inputs": {}, "product": "黏土", "levels": [3, 4, 5]},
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
	"陶封贡品": {"inputs": {"陶器": 1, "酒水": 2}, "product": "贡品", "levels": [5, 6, 7]},
	"炊饭": {"stars": 1, "inputs": {"粮食": 4, "木材": 1}, "product": "熟食", "levels": [6, 7, 8]},
	"烤山果": {"stars": 1, "inputs": {"野果": 4, "木材": 1}, "product": "熟食", "levels": [6, 7, 8]},
	"精炊饭": {"stars": 3, "inputs": {"粮食": 2, "木材": 1}, "product": "熟食", "levels": [6, 8, 10]},
	"炭烤山果": {"stars": 3, "inputs": {"野果": 2, "木材": 1}, "product": "熟食", "levels": [6, 8, 10]},
	"灵草饭": {"stars": 3, "inputs": {"粮食": 2, "灵草": 1}, "product": "熟食", "levels": [9, 10, 11]},
	"山珍宴": {"stars": 3, "inputs": {"熟食": 3, "陶器": 1}, "product": "贡品", "levels": [6, 7, 8]},
	"灵膳": {"stars": 3, "inputs": {"熟食": 2}, "product": "贡品", "levels": [3, 4, 5]},
	"仙酿大典": {"stars": 3, "inputs": {"酒水": 2, "木桶": 1}, "product": "贡品", "levels": [7, 8, 9]},
	"仙酿": {"stars": 3, "inputs": {"酒水": 1}, "product": "贡品", "levels": [3, 4, 5]},
	"金丹": {"stars": 3, "inputs": {"药品": 2}, "product": "贡品", "levels": [5, 6, 7]},
	"草丹": {"stars": 3, "inputs": {"灵草": 2}, "product": "贡品", "levels": [3, 4, 5]},
	"陈年米酒": {"stars": 3, "inputs": {"粮食": 3, "木桶": 1}, "product": "酒水", "levels": [4, 5, 6]},
	"陈年果酒": {"stars": 3, "inputs": {"野果": 3, "木桶": 1}, "product": "酒水", "levels": [4, 5, 6]},
	"灵草酒": {"stars": 3, "inputs": {"粮食": 2, "灵草": 1}, "product": "酒水", "levels": [3, 4, 5]},
	"果酒": {"stars": 3, "inputs": {"野果": 3}, "product": "酒水", "levels": [2, 3, 3]},
	"米酒": {"stars": 3, "inputs": {"粮食": 3}, "product": "酒水", "levels": [2, 3, 3]},
	"山果贡品": {"inputs": {"野果": 4}, "product": "贡品", "levels": [1, 2, 3]},
	"五谷贡品": {"inputs": {"粮食": 4}, "product": "贡品", "levels": [1, 2, 3]},
	"灵草贡品": {"inputs": {"灵草": 3}, "product": "贡品", "levels": [2, 3, 4]},
	"美食贡品": {"inputs": {"熟食": 3}, "product": "贡品", "levels": [2, 3, 4]},
	"美酒贡品": {"inputs": {"酒水": 2}, "product": "贡品", "levels": [3, 4, 5]},
	"酒肉贡品": {"inputs": {"熟食": 2, "酒水": 1}, "product": "贡品", "levels": [4, 5, 6]},
	"丰盛贡品": {"inputs": {"熟食": 3, "酒水": 2, "野果": 2}, "product": "贡品", "levels": [6, 7, 8]},
	"精装贡品": {"inputs": {"熟食": 3, "木桶": 1}, "product": "贡品", "levels": [4, 5, 6]},
	"百年佳酿": {"inputs": {"酒水": 3, "木桶": 1}, "product": "贡品", "levels": [6, 7, 8]},
	"单份供奉": {"inputs": {"贡品": 1}, "product": "灵力", "amount": 2},
	"双份供奉": {"inputs": {"贡品": 2}, "product": "灵力", "amount": 5, "tier": 1},
	"三份供奉": {"inputs": {"贡品": 3}, "product": "灵力", "amount": 9, "tier": 2}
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


static func inputs(key, tier = 0):
	if tier == 2 and key in MAX_INPUTS:
		return MAX_INPUTS[key]
	# 标准加工配方用星级计算主料。配方附加耗材（如烧陶用木）单独计入。
	var recipe = BOOK[key]
	if not recipe.has("material"):
		return recipe.inputs
	var cost = {recipe.material: 5 - recipe.stars}
	cost.merge(recipe.inputs)
	return cost


static func amount(key, tier = 0, bonus = 0):
	var recipe = BOOK[key]
	var base = recipe.levels[tier] if recipe.has("levels") else recipe.amount
	return maxi(1, base + bonus)


static func label(key, tier = 0, bonus = 0):
	var recipe = BOOK[key]
	var parts = []
	var cost = inputs(key, tier)
	for k in cost:
		parts.append("%d%s" % [cost[k], k])
	var prefix = " + ".join(parts) + " → " if parts else ""
	return prefix + "%d%s" % [amount(key, tier, bonus), recipe.product]

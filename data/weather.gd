extends RefCounted

const Alert = preload("res://game/alert.gd")
# 每档依次为普通、有利、灾害的百分比。满警戒由天劫直接接管。
const RATES = [[60, 40, 0], [55, 20, 25], [40, 10, 50], [25, 0, 75], [0, 0, 100]]
const BENEFITS = [
	["春雨绵绵", "百花齐放"], ["雨水充沛", "草木繁茂"],
	["五谷丰登", "秋高气爽"], ["暖冬", "灵气涌动"]
]
const Buildings = preload("res://data/buildings.gd")
const MOUNTAIN = Buildings.OPTIONS[0]
const WORKSHOPS = Buildings.OPTIONS[2]
const SHRINES = Buildings.OPTIONS[3]
const PRODUCERS = MOUNTAIN + WORKSHOPS + SHRINES
# 未指定季节的高阶天气可跨季出现。全村额外口粮按月计，不按人口倍增。
const RULES = {
	"普通天气": {"effect": "无额外影响"},
	"春雨绵绵": {"effect": "稻田 +1", "output": {"稻田": 1}},
	"百花齐放": {"effect": "采药棚、果园 +1", "output": {"采药棚": 1, "果园": 1}},
	"雨水充沛": {"effect": "稻田、果园 +1", "output": {"稻田": 1, "果园": 1}},
	"草木繁茂": {"effect": "伐木场 +1", "output": {"伐木场": 1}},
	"五谷丰登": {"effect": "稻田 +2", "output": {"稻田": 2}},
	"秋高气爽": {"effect": "所有工坊 +1", "group": WORKSHOPS, "change": 1},
	"暖冬": {"fuel": -1},
	"灵气涌动": {"effect": "祭坛灵力 +1", "output": {"祭坛": 1}},

	"连绵阴雨": {"tier": 1, "season": 0, "effect": "伐木场 −1", "output": {"伐木场": -1}},
	"烈日炎炎": {"tier": 1, "season": 1, "effect": "稻田 −1", "output": {"稻田": -1}},
	"山间迷雾": {"tier": 1, "season": 2, "effect": "采石场 −1", "output": {"采石场": -1}},
	"寒风侵袭": {"tier": 1, "season": 3, "fuel": 1},

	"山洪": {"tier": 2, "season": 0, "effect": "伐木场、采石场 −1", "output": {"伐木场": -1, "采石场": -1}},
	"大旱": {"tier": 2, "season": 1, "effect": "稻田 −2、采药棚 −1", "output": {"稻田": -2, "采药棚": -1}},
	"蝗灾": {"tier": 2, "season": 2, "effect": "稻田、果园 −1", "output": {"稻田": -1, "果园": -1}},
	"暴雪": {"tier": 2, "season": 3, "fuel": 2},

	"天雷降世": {"tier": 3, "effect": "所有工坊 −1", "group": WORKSHOPS},
	"遮天蔽日": {"tier": 3, "effect": "后山 −1", "group": MOUNTAIN},
	"天火焚山": {"tier": 3, "season": 1, "effect": "伐木 −2、需热 +1", "output": {"伐木场": -2}, "fuel": 1},
	"灵气紊乱": {"tier": 3, "effect": "祭坛灵力 −1", "output": {"祭坛": -1}},
	"腐蚀酸雨": {"tier": 3, "season": 0, "effect": "板、砖、桶 −1", "products": ["木板", "石砖", "木桶"]},

	"九天雷劫": {"tier": 4, "effect": "工坊、灵境 −1", "group": WORKSHOPS + SHRINES},
	"千里冰封": {"tier": 4, "season": 3, "effect": "后山 −1、需热 +2", "group": MOUNTAIN, "fuel": 2},
	"天狗食日": {"tier": 4, "effect": "贡品 −1、灵力 −2", "group": SHRINES, "output": {"祭坛": -2}},
	"天地异变": {"tier": 4, "effect": "所有生产 −1", "group": PRODUCERS},
	"三昧真火": {"tier": 4, "effect": "需热 +3、口粮 +2", "fuel": 3, "food": 2}
}
const FINAL = ["后山 −1", "后山、工坊 −1", "后山、工坊、贡品 −1"]


static func rates(alert):
	return RATES[clampi(int(alert / Alert.STEP), 0, RATES.size() - 1)]


static func category(alert, roll):
	var chances = rates(alert)
	if roll < chances[0]:
		return 0
	return 1 if roll < chances[0] + chances[1] else 2


static func report(name, season, base_fuel, alert):
	var rule = RULES[name]
	var output = rule.get("output", {}).duplicate()
	for building in rule.get("group", []):
		if building not in output:
			output[building] = rule.get("change", -1)
	var fuel = base_fuel + rule.get("fuel", 0)
	return {
		"name": name, "season": season, "fuel": fuel, "food": rule.get("food", 0),
		"effect": rule.get("effect", "篝火每月需 %d 热力" % fuel),
		"output": output, "products": rule.get("products", []), "adverse": rule.has("tier"), "tier": rule.get("tier", 0),
		"alert": alert
	}


# 每个季次独立取样。先按发布预报时的警戒选类别，再等概率选已解锁等级及当季天气。
static func forecast(map_seed, index, season, base_fuel, alert):
	if alert >= Alert.LIMIT:
		return calamity(Alert.GRACE, season, base_fuel)
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(["weather", map_seed, index])
	var name = "普通天气"
	match category(alert, rng.randi_range(0, 99)):
		1:
			name = BENEFITS[season][rng.randi_range(0, 1)]
		2:
			var tier = rng.randi_range(1, int(alert / Alert.STEP))
			var pool = []
			for key in RULES:
				var rule = RULES[key]
				if rule.get("tier", 0) == tier and rule.get("season", season) == season:
					pool.append(key)
			name = pool[rng.randi_range(0, pool.size() - 1)]
	return report(name, season, base_fuel, alert)


static func calamity(left, season, base_fuel):
	var stage = Alert.GRACE - left
	var output = {}
	for building in MOUNTAIN:
		output[building] = -1
	if stage >= 1:
		for building in WORKSHOPS:
			output[building] = -1
	if stage >= 2:
		for b in SHRINES:
			if b != "祭坛":
				output[b] = -1
	return {
		"name": "九重天劫", "season": season, "fuel": base_fuel, "food": 0,
		"effect": FINAL[stage], "output": output, "adverse": true,
		"tier": 5, "alert": Alert.LIMIT
	}

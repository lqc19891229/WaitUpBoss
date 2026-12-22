extends RefCounted

const Seasons = preload("res://data/seasons.gd")
const START_MONEY = 8
const PURSE = 32
const Buildings = preload("res://data/buildings.gd")
const BLUEPRINTS = Buildings.BLUEPRINTS
# 妖村的普通卖价。偏好品每份加一，商人的零售价始终高于最高收购价。
const VALUE = {
	"木材": 1, "石材": 1, "野果": 1, "粮食": 1, "黏土": 1,
	"灵草": 2, "熟食": 2, "木板": 2, "石砖": 2, "木炭": 2,
	"木桶": 3, "酒水": 3, "陶器": 3, "药品": 4
}
const MERCHANTS = {
	"山下货郎": {
		"wants": ["野果", "熟食", "木炭"],
		"goods": {"粮食": 8, "木材": 8, "石材": 6, "灵草": 4, "木桶": 3}
	},
	"药材商": {
		"wants": ["灵草", "药品", "陶器"],
		"goods": {"灵草": 8, "药品": 4, "野果": 6, "熟食": 5, "酒水": 3}
	},
	"木匠": {
		"wants": ["木材", "木板", "木桶"],
		"goods": {"木材": 8, "木板": 5, "石砖": 4, "木桶": 4, "木炭": 4}
	},
	"酒商": {
		"wants": ["粮食", "酒水", "木桶"],
		"goods": {"酒水": 5, "木桶": 4, "陶器": 4, "粮食": 8, "野果": 6}
	},
	"窑主": {
		"wants": ["黏土", "石材", "石砖"],
		"goods": {"黏土": 8, "陶器": 5, "木炭": 5, "石砖": 4, "木板": 4}
	}
}

var route = []
var deck = []
var learned = []
# 离场后保存下次来访的货单。打开、关闭和试算均不重抽。
var arrival = 0
var merchant = ""
var goods = {}
var money = 0
var offers = []


func _init(map_seed):
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(["market", map_seed])
	route = MERCHANTS.keys()
	shuffle_with(route, rng)
	# 村落、工坊各留一种蓝图到其他局，保留首访建材保障。
	var starter = ["锯木坊", "石匠坊"][rng.randi_range(0, 1)]
	for row in range(1, Buildings.OPTIONS.size()):
		var pool = []
		for b in Buildings.OPTIONS[row]:
			if b in BLUEPRINTS and b != starter:
				pool.append(b)
		shuffle_with(pool, rng)
		pool.pop_back()
		deck.append_array(pool)
	shuffle_with(deck, rng)
	deck.push_front(starter)
	prepare(0)


static func shuffle_with(items, rng):
	for i in range(items.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var saved = items[i]
		items[i] = items[j]
		items[j] = saved


func merchant_at(turn):
	return route[(turn / Seasons.MONTHS) % route.size()]


func prepare(turn):
	arrival = turn
	merchant = merchant_at(turn)
	goods = MERCHANTS[merchant].goods.duplicate()
	money = PURSE
	offers.clear()
	# 每季前移三张。跳过已购图纸，前三次来访覆盖本局七种。
	var start = (turn / Seasons.MONTHS) * 3
	for i in deck.size():
		var b = deck[(start + i) % deck.size()]
		if b not in learned:
			offers.append(b)
			if offers.size() == 3:
				break


func after_month(turns):
	if turns > arrival:
		prepare(ceili(float(turns) / Seasons.MONTHS) * Seasons.MONTHS)


func present(game):
	return game.trade == self and game.turns == arrival and not game.locked()


func unlocked(b):
	return b not in BLUEPRINTS or b in learned


func source(b):
	if b not in BLUEPRINTS:
		return "开局可建"
	if b in learned:
		return "已获蓝图"
	if b not in deck:
		return "本局不售"
	return "商路有售" if b in offers else "等待轮换"


func price(key, buying):
	if key not in VALUE:
		return 0
	if buying:
		return VALUE[key] * 2 + 1
	return VALUE[key] + int(key in MERCHANTS[merchant].wants)


func maximum(game, key, buying):
	if not present(game) or key not in VALUE:
		return 0
	var unit = price(key, buying)
	if buying:
		return mini(goods.get(key, 0), game.stock["铜钱"] / unit)
	var keep = game.production.reserve[key]
	if key == "木材":
		keep = maxi(keep, game.logging_reserve())
	var spare = maxi(0, game.stock[key] - keep)
	return mini(spare, money / unit)


func exchange(game, key, amount, buying):
	if typeof(buying) != TYPE_BOOL or typeof(amount) != TYPE_INT or amount < 1:
		return false
	if amount > maximum(game, key, buying):
		return false
	var bill = amount * price(key, buying)
	if buying:
		goods[key] -= amount
	game.stock[key] += amount if buying else -amount
	game.stock["铜钱"] += -bill if buying else bill
	money += bill if buying else -bill
	game.message = "%s %d %s，%s %d 铜钱。" % ["买入" if buying else "卖出", amount, key, "支付" if buying else "获得", bill]
	return true


func buy_plan(game, b):
	if not present(game) or b not in offers or unlocked(b):
		return false
	var cost = BLUEPRINTS[b]
	if game.stock["铜钱"] < cost:
		return false
	game.stock["铜钱"] -= cost
	money += cost
	learned.append(b)
	game.message = "花费 %d 铜钱购得「%s」蓝图，本局可重复建造。" % [cost, b]
	return true

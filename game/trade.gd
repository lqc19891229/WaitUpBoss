extends RefCounted

const Seasons = preload("res://data/seasons.gd")
const START_MONEY = 8
const PURSE = 32
const Buildings = preload("res://data/buildings.gd")
const CARD_PRICES = Buildings.RANDOM_PRICES
# 妖村的普通卖价。偏好品每份加一，商人的零售价始终高于最高收购价。
const VALUE = {
	"木材": 1, "石材": 1, "野果": 1, "粮食": 1, "黏土": 1,
	"灵草": 2, "熟食": 2, "木板": 2, "石砖": 2, "木炭": 2,
	"木桶": 3, "酒水": 3, "陶器": 3, "药品": 4,
	"蘑菇": 1, "兽肉": 2, "鱼": 2, "盐": 2, "面粉": 2, "糕点": 4, "腌货": 4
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
	},
	"山珍商": {
		"wants": ["蘑菇", "兽肉", "腌货"],
		"goods": {"蘑菇": 8, "兽肉": 6, "鱼": 6, "盐": 6, "腌货": 4}
	},
	"粮点商": {
		"wants": ["面粉", "糕点", "野果"],
		"goods": {"粮食": 8, "面粉": 6, "糕点": 5, "盐": 4, "野果": 6}
	}
}

var route = []
var deck = []
var sold = []
var purchased_count = 0
# 离场后保存下次来访的货单。打开、关闭和试算均不重抽。
var arrival = 0
var merchant = ""
var goods = {}
var money = 0
var offers = []


func _init(map_seed, expanded = true):
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(["market", map_seed])
	route = MERCHANTS.keys() if expanded else MERCHANTS.keys().slice(0, 5)
	shuffle_with(route, rng)
	if expanded and "山珍商" not in route.slice(0, 3) and "粮点商" not in route.slice(0, 3):
		var food_index = mini(route.find("山珍商"), route.find("粮点商"))
		var swap = route[2]
		route[2] = route[food_index]
		route[food_index] = swap
	# 打乱本局的随机建筑池。首访至少一张可负担的加工建筑卡。
	var starter = ["锯木坊", "石匠坊"][rng.randi_range(0, 1)]
	deck = CARD_PRICES.keys()
	if not expanded:
		for b in Buildings.FOOD_RANDOM:
			deck.erase(b)
	deck.erase(starter)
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
	sold.clear()
	# 每次来访展示三张，每张本次仅售一份；以后来访可再次出售同名卡。
	var start = (turn / Seasons.MONTHS) * 3
	for i in 3:
		offers.append(deck[(start + i) % deck.size()])


func after_month(turns):
	if turns > arrival:
		prepare(ceili(float(turns) / Seasons.MONTHS) * Seasons.MONTHS)


func present(game):
	return game.trade == self and game.turns == arrival and not game.locked()


func available_card(b):
	return b in offers and b not in sold


func source(b):
	if not Buildings.is_random(b):
		return "基础建筑"
	if b in sold:
		return "本次售罄"
	return "商路有售" if b in offers else "任务 / 商人"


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


func buy_card(game, b):
	if not present(game) or not available_card(b):
		return false
	var cost = CARD_PRICES[b]
	if game.stock["铜钱"] < cost:
		return false
	game.stock["铜钱"] -= cost
	money += cost
	sold.append(b)
	purchased_count += 1
	game.cards.grant_random(b)
	game.message = "花费 %d 铜钱获得「%s」建筑卡 ×1；建造另付建材。" % [cost, b]
	return true

extends RefCounted

# 特殊地形对所有可选建筑给予相同的主产量加成。副产物单独检查全村生产目标。
const FOOD_SITES = ["菌林", "野兽栖息地", "溪流", "盐泉"]
const NORMAL = ["松树林", "岩石群", "野果丛", "肥沃土地", "灵草丛", "黏土滩"]
const SPECIAL = ["竹林", "百年古树", "灵桃林", "河谷", "矿山", "花谷", "沃野", "原始森林"]
const SITES = {
	"松树林": {"capacity": 48, "options": ["伐木场"]},
	"岩石群": {"capacity": 32, "options": ["采石场"]},
	"野果丛": {"capacity": 48, "options": ["果园"]},
	"肥沃土地": {"capacity": 48, "options": ["稻田"]},
	"灵草丛": {"capacity": 28, "options": ["采药棚"]},
	"黏土滩": {"capacity": 32, "options": ["采泥场"]},
	"菌林": {"capacity": 36, "options": ["采菇棚"]},
	"野兽栖息地": {"capacity": 32, "options": ["狩猎场"]},
	"溪流": {"capacity": 44, "options": ["渔场"]},
	"盐泉": {"capacity": 28, "options": ["晒盐场"]},
	"竹林": {"capacity": 52, "options": ["伐木场"], "bonus": 1},
	"百年古树": {"capacity": 56, "options": ["伐木场"], "bonus": 2, "extra": "灵草"},
	"灵桃林": {"capacity": 52, "options": ["果园"], "bonus": 1, "extra": "灵草"},
	"河谷": {"capacity": 52, "options": ["稻田", "采药棚", "采泥场"], "bonus": 1},
	"矿山": {"capacity": 44, "options": ["采石场"], "bonus": 2},
	"花谷": {"capacity": 44, "options": ["果园", "采药棚"], "bonus": 1},
	"沃野": {"capacity": 56, "options": ["稻田"], "bonus": 2},
	"原始森林": {"capacity": 52, "options": ["伐木场", "果园"], "bonus": 1}
}


static func generate(map_seed, expanded = false):
	var rng = RandomNumberGenerator.new()
	rng.seed = map_seed
	var food = ["野果丛", "肥沃土地"][rng.randi_range(0, 1)]
	var sites = ["松树林", "岩石群", food]
	for j in 3:
		var pool = FOOD_SITES if expanded and j == 0 else (NORMAL + FOOD_SITES if expanded else NORMAL)
		sites.append(pool[rng.randi_range(0, pool.size() - 1)])
	for j in 2:
		sites.append(SPECIAL[rng.randi_range(0, SPECIAL.size() - 1)])
	# 用地图自己的随机数生成器洗牌，方便复现，不受招募和来访次序影响。
	for i in range(sites.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var tmp = sites[i]
		sites[i] = sites[j]
		sites[j] = tmp
	return {"sites": sites, "food": food}


# 开局 8 张之外还有 24 张有限储备牌。每组含木、食物、石材和随机地形，
# 独立种子打乱整副牌；耗尽的卡永不重新洗回牌堆。
static func reserve_deck(map_seed, food, expanded = false):
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(["resource_deck", map_seed])
	var deck = []
	for j in 4:
		deck.append(["松树林", "竹林", "百年古树", "原始森林"][rng.randi_range(0, 3)])
		deck.append(food)
		deck.append(["岩石群", "矿山"][rng.randi_range(0, 1)])
		deck.append(FOOD_SITES[j] if expanded else NORMAL[rng.randi_range(0, NORMAL.size() - 1)])
		deck.append(SPECIAL[rng.randi_range(0, SPECIAL.size() - 1)])
		deck.append(SPECIAL[rng.randi_range(0, SPECIAL.size() - 1)])
	for i in range(deck.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var tmp = deck[i]
		deck[i] = deck[j]
		deck[j] = tmp
	return deck

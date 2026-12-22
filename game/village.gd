extends RefCounted

const Buildings = preload("res://data/buildings.gd")
const Trade = preload("res://game/trade.gd")
const Alert = preload("res://game/alert.gd")
const Seasons = preload("res://data/seasons.gd")
const Terrain = preload("res://data/terrain.gd")
const Cards = preload("res://game/monthly_cards.gd")
const BUILDING_COUNT = 14
const BOARD_SIZE = Cards.SITE_COUNT + BUILDING_COUNT
# 预建村庄仅用于旧经济测试，保留固定地形位置。
const MOUNTAIN_SIZE = 8
const COLS = 5
const BUILD_COST = Buildings.BASE_COST
const UPGRADE_COST = [{"木板": 3, "石砖": 1}, {"木板": 5, "石砖": 3}]
const SOURCES = {
	"木材": "在松树林建伐木场", "石材": "在岩石群建采石场",
	"木板": "用简易工坊或锯木坊加工木材", "石砖": "用简易工坊或石匠坊加工石材"
}
const WINE = 2
const BASE_POP = 6
const FOOD = 5
const RESOURCES = [
	"木材", "石材", "木板", "石砖", "木桶", "灵草",
	"野果", "粮食", "熟食", "酒水",
	"黏土", "陶器", "木炭", "药品", "铜钱",
	"蘑菇", "兽肉", "鱼", "盐", "面粉", "糕点", "腌货"
]
const ROWS = Buildings.ROWS
const OPTIONS = Buildings.OPTIONS
const Recipes = preload("res://data/recipes.gd")
const Production = preload("res://game/production.gd")
const Morale = preload("res://game/morale.gd")
const BEDS = [2, 4, 6]
const PICKS = [2, 3, 3]
const Orders = preload("res://game/orders.gd")
const Profile = preload("res://game/king_profile.gd")
const VOICE = ["小的们，选一道任务吧！", "有了根基，先顾好口粮。", "该为村子添砖加瓦了。", "好！让村子更兴旺些。", "只剩最后一道任务了！", "哈哈哈，本王回来了！"]
const YAO = ["野猪妖", "兔子精", "狸猫妖", "狐狸精", "黑熊精", "松鼠妖", "小鼠精", "白蛇精"]
const FUR = ["bd795b", "f5e4ce", "bb7f49", "ec7945", "765347", "d4914c", "93abb8", "85cca0"]
const FOOD_SPECIALTY = {"采菇棚": 5, "狩猎场": 0, "渔场": 2, "晒盐场": 4, "磨坊": 1, "糕饼坊": 6, "腌制坊": 7}
const JOB = ["伐木场", "稻田", "酿酒坊", "简易工坊", "采石场", "果园", "简易厨房", "采药棚"]
const HELPERS = Buildings.HELPERS
const BONUS = Buildings.BONUS
const MEDICINE_COST = Buildings.MEDICINE_COST
const OPENING = {13: "简易厨房"}

var terrain = []
var map_seed

var stock = {}
var buildings = []
var tiers = []
# 每格记录当前建筑实际支付的建造和升级材料，开局赠送的建筑为零。
var invested = []
# -1 表示无人。每只小妖有独立编号，允许多只同种小妖同时在场。
var slots = []
var kinds = [0, 1, 2, 3]
var hand = [0, 1, 2, 3]
var visitors = [4, 5, 6, 7]
var waiting = []
var candidates = []
var alert = Alert.new()
var orders
var profile
var turns = 0
# 季序从零起算。开局发布春、夏两季，之后每次换季只发布下一个新预报。
var forecast_alerts = {0: 0, 1: 0}
var message = ""
var active = []
var production
var morale = Morale.new()
var trade
var card_mode = false
var cards = Cards.new()


func _init(seed_value = null, use_card_board = false, king_profile = null):
	profile = king_profile if king_profile != null else Profile.new()
	card_mode = use_card_board
	map_seed = randi() if seed_value == null else seed_value
	orders = Orders.new(map_seed, card_mode)
	var landscape = Terrain.generate(map_seed, card_mode)
	terrain = landscape.sites
	var opening = {}
	var food = Terrain.SITES[landscape.food].options[0]
	if card_mode:
		message = "把松树林放入资源区，再点建筑区任意空格合成伐木场，放下后派野猪妖开工。"
		var rng = RandomNumberGenerator.new()
		rng.seed = hash(["villagers", map_seed])
		var farmers = 1 if food == "稻田" else 5
		kinds = [0, farmers, [2, 4, 6, 7][rng.randi_range(0, 3)], 3]
	else:
		opening = OPENING.duplicate()
		opening[terrain.find("松树林")] = "伐木场"
		opening[terrain.find(landscape.food)] = food
		message = "先派小妖去伐木场、%s和简易厨房。" % food
	for key in RESOURCES:
		stock[key] = 0
	stock["木材"] = 12 if card_mode else 3
	if card_mode:
		stock["粮食"] = 6
	# 普通春季果园只产 3 果，补齐第一批烤山果。
	if not card_mode and food == "果园":
		stock["野果"] = 1
	stock["铜钱"] = Trade.START_MONEY
	profile.apply(stock)
	trade = Trade.new(map_seed, card_mode)
	for i in BOARD_SIZE:
		buildings.append(opening.get(i, ""))
		tiers.append(0)
		invested.append({})
		slots.append(-1)
	visitors.shuffle()
	production = Production.new(RESOURCES, buildings)
	cards.deal(self)


static func row_of(i):
	return 0 if i < MOUNTAIN_SIZE else 1 + (i - MOUNTAIN_SIZE) / COLS


static func row_start(row):
	return 0 if row == 0 else MOUNTAIN_SIZE + (row - 1) * COLS


static func row_size(row):
	return MOUNTAIN_SIZE if row == 0 else COLS


func category(i):
	if not card_mode:
		return row_of(i)
	return Buildings.region(buildings[i])


func site_name(i):
	if i < 0 or i >= BOARD_SIZE:
		return ""
	if not card_mode:
		return terrain[i] if i < MOUNTAIN_SIZE else ""
	var slot = i if i < Cards.SITE_COUNT else cards.links.find(i)
	if slot < 0 or cards.sources[slot] < 0:
		return ""
	return cards.source_card(slot).get("name", "")


func site(i):
	return Terrain.SITES.get(site_name(i), {})


func options_at(i):
	if i < 0 or i >= BOARD_SIZE:
		return []
	if card_mode:
		if i < Cards.SITE_COUNT:
			return []
		var choices = []
		for b in OPTIONS[0]:
			if cards.source_for(self, b, i) >= 0:
				choices.append(b)
		return choices + OPTIONS[1] + OPTIONS[2]
	return site(i).get("options", []) if i < MOUNTAIN_SIZE else OPTIONS[row_of(i)]


func calendar():
	# 结局界面停在最后一次结算的月份。
	return Seasons.calendar(maxi(0, turns - int(locked())), map_seed, forecast_alerts, alert.deadline)


func output_bonus(b, cal = null):
	if cal == null:
		cal = calendar()
	return Seasons.bonus(b, cal.season) + cal.weather.output.get(b, 0)


func modifier_label(b, cal):
	var parts = []
	var seasonal = Seasons.bonus(b, cal.season)
	var weather = cal.weather.output.get(b, 0)
	if seasonal:
		parts.append("%s %+d" % [cal.name, seasonal])
	if weather:
		parts.append("%s %+d" % [cal.weather.name, weather])
	return "、".join(parts) + " 已计入" if parts else ""


func site_bonus(i):
	return site(i).get("bonus", 0)


func extra_product(i):
	return site(i).get("extra", "")


func site_effect(i):
	if not site_name(i):
		return "缺少资源点"
	if not site_bonus(i):
		return "普通资源"
	var text = "主产量 +%d" % site_bonus(i)
	if extra_product(i):
		text += "  ·  %s +1" % extra_product(i)
	return text


func site_label(i):
	if card_mode:
		if i < Cards.SITE_COUNT:
			return "资源区 %d" % (i + 1)
		var label = "建筑区 %02d" % (i - Cards.SITE_COUNT + 1)
		var slot = cards.links.find(i)
		if slot >= 0:
			label += "  /  资源 %d · %s" % [slot + 1, site_name(i)]
		elif buildings[i] in OPTIONS[0]:
			label += "  /  待接入资源"
		return label
	var text = "%s · 第 %d 格" % [ROWS[row_of(i)][0], i - row_start(row_of(i)) + 1]
	if i < MOUNTAIN_SIZE:
		text += "  /  " + terrain[i]
	return text


func victory_progress():
	return mini(orders.goal, orders.completed.size() + morale.points)


func won():
	return victory_progress() >= orders.goal


func final_ready(preview = null):
	var total = victory_progress()
	if preview != null:
		total = orders.completed.size() + preview.morale.points
		if total >= orders.goal:
			return true
		if card_mode and kinds.size() <= preview.morale.departures.size():
			return false
	return total == orders.goal - 1 and orders.ready(self, preview)


func deadline_reached():
	return alert.besieged() and alert.left(turns) == 0


func lost():
	return not won() and ((card_mode and kinds.is_empty()) or (deadline_reached() and not final_ready()))


func finished():
	return won() or lost()


# 最后一月仅允许提交已达标的最终任务。
func locked():
	return won() or deadline_reached() or (card_mode and kinds.is_empty())


func hide_error(method):
	if locked() or method < 0 or method >= Alert.COSTS.size():
		return "当前无法隐匿。"
	var reason = alert.hide_error(calendar().year)
	if reason:
		return reason
	var cost = Alert.COSTS[method]
	if not can_afford(cost):
		return "材料不足，需 " + material_label(cost)
	return ""


func hide_aura(method):
	if locked():
		return false
	var error = hide_error(method)
	if error:
		message = error
		return false
	var cost = Alert.COSTS[method]
	for key in cost:
		stock[key] -= cost[key]
	var before = alert.value
	alert.hidden_year = calendar().year
	alert.record("隐匿", -Alert.REDUCTION, turns)
	message = "隐匿妖气，消耗 %s，警戒降低 %d 点。次年 1 月恢复。" % [material_label(cost), before - alert.value]
	return true


func job_row(kind):
	for row in OPTIONS.size():
		if JOB[kind] in OPTIONS[row]:
			return row
	return 0


func specialty(kind):
	var job = JOB[kind]
	if kind == 6:
		return "两种厨房、糕饼坊 +1 / 食堂 +1"
	var products = Recipes.products(Recipes.BUILDINGS[job])
	var label = job + " · " + (products[0] if products.size() == 1 else "产量") + " +1"
	for b in HELPERS:
		if HELPERS[b] == kind:
			return label + "  /  " + b
	for b in FOOD_SPECIALTY:
		if FOOD_SPECIALTY[b] == kind:
			label += "  /  " + b + " +1"
	return label


func worker_kind(i):
	if cards.guest_plot == i:
		return cards.hand[cards.HELPER].kind
	return kinds[slots[i]] if slots[i] >= 0 else -1


func worker_label(i):
	var kind = worker_kind(i)
	if kind < 0:
		return "待入驻"
	return YAO[kind] + ("·帮工" if cards.guest_plot == i else "")


func worker_bonus(i):
	var b = buildings[i]
	var kind = worker_kind(i)
	if kind < 0:
		return 0
	if b in Recipes.BUILDINGS:
		return int(JOB[kind] == b or (kind == 6 and b == "大厨房") or FOOD_SPECIALTY.get(b, -1) == kind)
	return BONUS[b] if HELPERS[b] == kind else 0


# 食堂每月把有限份熟食分给两只小妖。多座食堂的份数相加。
func morale_bonus(i):
	return morale.bonus(worker_kind(i)) if card_mode and slots[i] >= 0 else 0


func shared_meals():
	var total = 0
	for i in BOARD_SIZE:
		if buildings[i] == "食堂":
			total += tiers[i] + 1 + worker_bonus(i)
	return total


func pop_limit(excluded = -1):
	var total = BASE_POP
	for i in buildings.size():
		if i != excluded and buildings[i] == "简陋住房":
			total += BEDS[tiers[i]] + worker_bonus(i)
	return total


func housing_error(excluded = -1):
	if kinds.size() > pop_limit(excluded):
		return "变更后床位不足，先增建或升级住房。"
	return ""


func describe(b, tier = 0, bonus = 0):
	match b:
		"简陋住房":
			return "人口上限 +%d" % (BEDS[tier] + bonus)
		"食堂":
			return "每月 %d 熟食可分餐" % (tier + 1 + bonus)
		"医馆":
			return "%d 药抵 %d 减产" % [MEDICINE_COST[tier], 1 + bonus]
		"招妖幡":
			return "%d 食物 · %d 选 1" % [FOOD, PICKS[tier] + bonus]
	var key = Recipes.available(b, tier)[0]
	var cal = calendar()
	return Recipes.label(key, tier, bonus + output_bonus(b, cal) + Recipes.weather_bonus(key, cal.weather))


func move_error(source, target):
	if source < 0 or target < 0 or source >= BOARD_SIZE or target >= BOARD_SIZE:
		return "请选择棋盘内的地块。"
	if not buildings[source] or source == target:
		return "请选择另一处建筑格。"
	if card_mode:
		return "建筑只能在建筑区移动。" if target < Cards.SITE_COUNT else ""
	if row_of(source) != row_of(target):
		return "请在同一区域选择其他格子。"
	if buildings[source] not in options_at(target):
		return "%s无法迁入%s。" % [buildings[source], site_name(target)]
	if buildings[target] and buildings[target] not in options_at(source):
		return "无法交换，%s不能建在%s。" % [buildings[target], site_name(source)]
	return ""


func move_building(source, target):
	if locked():
		return false
	var error = move_error(source, target)
	if error:
		message = error
		return false
	for items in [buildings, tiers, slots, production.plans, invested]:
		var other = items[target]
		items[target] = items[source]
		items[source] = other
	for slot in Cards.SITE_COUNT:
		if cards.links[slot] == source:
			cards.links[slot] = target
		elif cards.links[slot] == target:
			cards.links[slot] = source
	if cards.guest_plot == source:
		cards.guest_plot = target
	elif cards.guest_plot == target:
		cards.guest_plot = source
	active.clear()
	message = "已调整建筑顺序，小妖、等级和生产设置一起移动。"
	return true


# 卡牌局没有自动捡木。无伐木场时保留建第一座的费用，防止村庄失去木材来源。
func logging_reserve(excluded = -1):
	if not card_mode:
		return 0
	var count = buildings.count("伐木场")
	if excluded >= 0 and buildings[excluded] == "伐木场":
		count -= 1
	return 0 if count else BUILD_COST


func building_reserve_error(b, cost, excluded = -1):
	var wood = cost.get("木材", 0)
	if b != "伐木场" and stock["木材"] - wood < logging_reserve(excluded):
		return "需为伐木场留出 %d 木材。" % BUILD_COST
	return ""


func build_cost(b):
	# 每座建筑独立累计投入，升级不能改写其他建筑的价格或返还量。
	return Buildings.cost(b)


static func material_label(cost, available = {}):
	var parts = []
	for key in cost:
		parts.append("%d %s" % [available.get(key, cost[key]), key])
	return " + ".join(parts)


func can_afford(cost):
	for key in cost:
		if stock[key] < cost[key]:
			return false
	return true


func pay_materials(cost):
	for key in cost:
		if stock[key] < cost[key]:
			message = "还缺 %d %s，先%s。" % [cost[key] - stock[key], key, SOURCES[key]]
			return false
	for key in cost:
		stock[key] -= cost[key]
	return true


func build(i, b):
	# 空格只能接收已付费的建筑牌。管理面板的改建仍按新配方原地替换。
	if card_mode and i >= 0 and i < BOARD_SIZE and not buildings[i]:
		message = "先用库存合成建筑牌。"
		return false
	return _construct(i, b, build_cost(b))


func place_crafted(i):
	if not card_mode or not cards.has_building():
		return false
	var c = cards.hand[cards.BUILDING]
	if not cards.can_place(self, c.name, i):
		return false
	if not _construct(i, c.name, c.cost, true):
		return false
	cards.hand.pop_back()
	return true


func _construct(i, b, cost, prepaid = false):
	if locked() or i < 0 or i >= slots.size():
		return false
	if b not in options_at(i):
		message = "此处仅可建造%s。" % "、".join(options_at(i))
		return false
	if buildings[i] == b:
		return false
	var random = Buildings.is_random(b)
	if random and not prepaid and cards.random_count(b) <= 0:
		message = "没有%s建筑卡，请完成大王任务或向商人购买。" % b
		return false
	if not prepaid:
		var protected = building_reserve_error(b, cost, i)
		if protected:
			message = protected
			return false
		if not pay_materials(cost):
			return false
	var old = buildings[i]
	var old_tier = tiers[i]
	buildings[i] = b
	tiers[i] = 0
	var error = housing_error()
	if error:
		buildings[i] = old
		tiers[i] = old_tier
		if not prepaid:
			for key in cost:
				stock[key] += cost[key]
		message = error
		return false
	# 已付费待放置的卡在准备时已从卡包取出；直接改建在成功后扣卡。
	if random and not prepaid:
		cards.take_random(b)
	if card_mode:
		cards.bind_source(i, cards.source_for(self, b, i))
	if cards.guest_plot == i:
		cards.recall()
	if not old:
		alert.record("新建", 1, turns)
	invested[i] = cost
	production.plans[i] = Production.new_plan(b)
	active.clear()
	message = ("已改建为%s。" if old else "已建%s。") % b
	if slots[i] >= 0:
		message += "%s 已留在岗位。" % YAO[kinds[slots[i]]]
	elif b == "招妖幡":
		message += "点招妖幡招募小妖。"
	elif b not in HELPERS:
		message += "派小妖入驻即可开工。"
	settle_waiting()
	return true


func upgrade(i):
	if locked() or i < 0 or i >= slots.size() or not buildings[i] or tiers[i] >= UPGRADE_COST.size():
		return false
	var cost = UPGRADE_COST[tiers[i]]
	if not pay_materials(cost):
		return false
	for key in cost:
		invested[i][key] = invested[i].get(key, 0) + cost[key]
	alert.record("升级", Alert.UPGRADES[tiers[i]], turns)
	tiers[i] += 1
	if buildings[i] in Recipes.BUILDINGS:
		var plan = production.plans[i]
		# 新解锁的配方排在前面，旧配方的相对优先级、指定和暂停状态保持不变。
		for key in Recipes.available(buildings[i], tiers[i]):
			if key not in plan.order:
				plan.order.push_front(key)
	message = "%s已升至 %d 级。" % [buildings[i], tiers[i] + 1]
	if buildings[i] in HELPERS:
		message += describe(buildings[i], tiers[i], worker_bonus(i))
	else:
		message += "生产设置已保留，点底栏查看配方。"
	settle_waiting()
	return true


func demolition_preview(i):
	if locked() or i < 0 or i >= buildings.size() or not buildings[i]:
		return {"error": "没有可拆除的建筑。", "refund": {}}
	var refund = {}
	for key in invested[i]:
		var count = floori(invested[i][key] * 0.5)
		if count > 0:
			refund[key] = count
	if buildings[i] == "伐木场" and stock["木材"] + refund.get("木材", 0) < logging_reserve(i):
		return {"error": "拆除后不足 3 木材重建伐木场，请先伐木。", "refund": refund}
	return {"error": housing_error(i), "refund": refund}


func demolish(i):
	if locked():
		return false
	var preview = demolition_preview(i)
	if preview.error:
		message = preview.error
		return false
	var id = slots[i]
	if id >= 0:
		hand.append(id)
	for key in preview.refund:
		stock[key] += preview.refund[key]
	message = "已拆除%s。" % buildings[i]
	if site_name(i):
		message += "%s 已保留，可重新开发。" % site_name(i)
	if card_mode:
		cards.bind_source(i, -1)
	if id >= 0:
		message += "%s 已回到手牌。" % YAO[kinds[id]]
	if cards.guest_plot == i:
		cards.recall()
	buildings[i] = ""
	tiers[i] = 0
	slots[i] = -1
	invested[i] = {}
	production.plans[i] = {}
	active.clear()
	return true


func move_unit(id, target):
	if locked() or id < 0 or id >= kinds.size() or target < -1 or target >= slots.size():
		return
	var source = slots.find(id)
	if source == target or (source == -1 and id not in hand):
		return
	if target >= 0 and not buildings[target]:
		message = "请先在建筑区建好建筑，再指派小妖。"
		return
	var other = slots[target] if target >= 0 else -1
	# 按换位后的总床位检查，避免交换相同加成时误判。
	if source >= 0:
		slots[source] = other
	if target >= 0:
		slots[target] = id
	var error = housing_error()
	if error:
		if source >= 0:
			slots[source] = id
		if target >= 0:
			slots[target] = other
		message = error
		return
	if target >= 0 and target == cards.guest_plot:
		cards.recall()
	if source < 0:
		hand.erase(id)
		if other >= 0:
			hand.append(other)
	var name = YAO[kinds[id]]
	if target < 0:
		hand.append(id)
		message = name + " 已回到手牌。"
	else:
		var b = buildings[target]
		if production.plans[target]:
			message = "%s 已入住%s，点建筑底栏调整生产。" % [name, b]
		else:
			message = "%s 已入住%s，%s。" % [name, b, describe(b, tiers[target], worker_bonus(target))]
		if b in HELPERS and not worker_bonus(target):
			message += "此处派驻%s才有额外加成。" % YAO[HELPERS[b]]
	settle_waiting()


func add_unit(kind):
	if locked():
		return
	alert.record("入村", 1, turns)
	hand.append(kinds.size())
	kinds.append(kind)


func remove_unit(id):
	# 倒序删除并重编号，所有岗位与手牌继续指向正确的小妖。
	if id < 0 or id >= kinds.size():
		return
	kinds.remove_at(id)
	hand.erase(id)
	for j in hand.size():
		if hand[j] > id:
			hand[j] -= 1
	for j in slots.size():
		if slots[j] == id:
			slots[j] = -1
		elif slots[j] > id:
			slots[j] -= 1


func settle_waiting():
	while not locked() and waiting and kinds.size() < pop_limit():
		var kind = waiting.pop_front()
		add_unit(kind)
		message += " %s 已入村。" % YAO[kind]


func recruitment_error(i, with_wine = false):
	if locked() or i < 0 or i >= slots.size() or buildings[i] != "招妖幡":
		return "需要先建招妖幡。"
	if kinds.size() >= pop_limit():
		return "人口已满，先建造或升级住房。"
	if stock["粮食"] + stock["野果"] < FOOD:
		return "需 5 粮食或野果，可混用。"
	if with_wine and stock["酒水"] < WINE:
		return "还需 %d 酒水" % (WINE - stock["酒水"])
	return ""


func offer(i, with_wine = false):
	if locked():
		return []
	var error = recruitment_error(i, with_wine)
	if error:
		message = error
		return []
	# 同一批候选保留到招募成功，取消后不可反复免费重抽。
	if candidates.is_empty():
		var ordinary = [0, 1, 2, 3]
		var rare = [4, 5, 6, 7]
		ordinary.shuffle()
		rare.shuffle()
		candidates = ordinary + rare
	var count = PICKS[tiers[i]] + worker_bonus(i)
	if with_wine:
		return candidates.slice(4, 4 + count)
	var result = candidates.slice(0, count)
	if tiers[i] == 2:
		result[-1] = candidates[4]
	return result


func payment(fruit_first, with_wine = false):
	var fruit = mini(FOOD, stock["野果"]) if fruit_first else maxi(0, FOOD - stock["粮食"])
	var cost = {"野果": fruit, "粮食": FOOD - fruit}
	if with_wine:
		cost["酒水"] = WINE
	return cost


func recruit(i, kind, fruit_first = false, with_wine = false):
	if kind not in offer(i, with_wine):
		return false
	var cost = payment(fruit_first, with_wine)
	for k in cost:
		stock[k] -= cost[k]
	add_unit(kind)
	candidates.clear()
	message = "%s 加入村庄，消耗 %d 粮食、%d 野果。" % [YAO[kind], cost["粮食"], cost["野果"]]
	if with_wine:
		message += "另用 %d 酒水。" % WINE
	return true


func simulate():
	var result = production.simulate(self)
	result.alert_gain = 0
	if result.possible and not locked() and result.calendar.remaining == 1:
		result.alert_gain = mini(Alert.QUARTER, Alert.LIMIT - alert.value)
	return result


func end_turn():
	if locked():
		return false
	var result = simulate()
	if not result.possible:
		message = "全村暂无产出，未推进回合。请检查派驻、原料和生产目标。"
		if result.emergency and not hand:
			message = "请召回一只小妖，留在手牌中应急采集%s。" % result.emergency
		return false
	var needs = result.needs
	orders.record_month(self, result)
	production.penalty = needs.next_penalty
	stock = result.stock
	var depletion = cards.consume(self, result.resource_usage) if card_mode else ""
	active = result.active
	var leaving = morale.commit(self, result.morale) if card_mode else []
	turns += 1
	trade.after_month(turns)
	if result.alert_gain:
		alert.record("季度", result.alert_gain, turns)
	if turns % Seasons.MONTHS == 0 and not alert.besieged():
		forecast_alerts[turns / Seasons.MONTHS + 1] = alert.value
	message = "%s  ·  口粮 %d/%d  ·  篝火 %d/%d 热力  |  %s" % [
		result.calendar.date, needs.fed, needs.need, needs.fuel, needs.due, result.label
	]
	if needs.medicine:
		message += "  ·  医馆抵消 %d 点减产" % needs.relief
	if production.penalty:
		message += "  ·  下回合工坊每批 −%d" % production.penalty
	if result.gathered:
		message += "  ·  手牌小妖应急采集%s" % result.emergency
	if result.alert_gain:
		message += "  ·  警戒 +%d" % result.alert_gain
	if trade.present(self):
		message += "  ·  %s到访，仅留本月" % trade.merchant
	if depletion:
		message = depletion + "  |  " + message
	if result.morale.earned:
		message += "  ·  民心通关进度 +%d" % result.morale.earned
	if leaving:
		message += "  ·  %s因士气低落离村" % "、".join(leaving)
		settle_waiting()
	cards.deal(self)
	if won():
		profile.record_win()
		message = "大王归来！任务 %d + 民心 %d，历时 %d 个月。" % [orders.completed.size(), morale.points, turns]
	elif lost():
		message = ("小妖全部离村，妖村覆灭。" if kinds.is_empty() else "妖村未能渡过天劫。") + " 通关进度 %d/%d" % [victory_progress(), orders.goal]
	elif deadline_reached():
		message = "最后的任务已达成，点击任务卡接大王回家！"
	return true

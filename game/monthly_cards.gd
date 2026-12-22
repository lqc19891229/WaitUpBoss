extends RefCounted

# 开局翻开 8 张资源；耗尽后从有限牌堆补抽，同名牌也有独立储量。
const SITE_COUNT = 4
const HELPER = SITE_COUNT * 2
const BUILDING = HELPER + 1
var hand = []
# 按名称计数的单次建造卡，购买/奖励不等于永久解锁。
var random_cards = {}
# 固定的 8 个公开牌位，关联按牌位记录；手牌清空后仍能查看终局棋盘。
var resource_cards = []
var resource_deck = []
var discard_pile = []
var next_id = 0
var sources = [-1, -1, -1, -1]
# 每个资源格至多供一座采集建筑使用，记录其位置，与建筑格编号无关。
var links = [-1, -1, -1, -1]
var guest_plot = -1


func deal(g):
	guest_plot = -1
	if g.locked():
		hand.clear()
		return
	if hand.is_empty():
		resource_cards.clear()
		resource_deck.clear()
		discard_pile.clear()
		next_id = 0
		for land in g.terrain:
			resource_cards.append(new_resource(g, land))
		hand.assign(resource_cards)
		hand.append({})
		var food = "肥沃土地" if g.kinds[1] == 1 else "野果丛"
		for land in g.Terrain.reserve_deck(g.map_seed, food, g.card_mode):
			resource_deck.append(new_resource(g, land))
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(["monthly_helper", g.map_seed, g.turns])
	var kind = rng.randi_range(0, g.YAO.size() - 1)
	hand[HELPER] = {"type": "小妖", "name": g.YAO[kind], "kind": kind}


func new_resource(g, land):
	var capacity = g.Terrain.SITES[land].capacity
	var card = {"type": "资源", "name": land, "id": next_id, "capacity": capacity, "remaining": capacity}
	next_id += 1
	return card


func resource_at(index):
	if index < 0 or index >= resource_cards.size():
		return {}
	return resource_cards[index]


func source_card(slot):
	if slot < 0 or slot >= SITE_COUNT:
		return {}
	return resource_at(sources[slot])


# 只在真正执行回合后扣除储量。试算使用独立用量表，重复刷新不耗资源。
func consume(g, usage):
	var notes = []
	# 先同步所有储量，再处理补抽，避免同一回合将要耗尽的牌被当作可用牌。
	for slot in SITE_COUNT:
		var amount = usage.get(slot, 0)
		if amount > 0:
			source_card(slot).remaining -= amount
	for slot in SITE_COUNT:
		if usage.get(slot, 0) <= 0:
			continue
		var index = sources[slot]
		var card = resource_at(index)
		if card.remaining > 0:
			continue
		var building = g.buildings[links[slot]]
		discard_pile.append(card)
		sources[slot] = -1
		links[slot] = -1
		var replacement = {"type": "空", "name": "", "remaining": 0, "capacity": 0}
		var note = card.name + "已耗尽"
		if not resource_deck.is_empty():
			replacement = draw_replacement(g, building)
			note += "，补抽" + replacement.name
		else:
			note += "，资源牌堆已空"
		resource_cards[index] = replacement
		hand[index] = replacement
		notes.append(note)
	return "；".join(notes)


# 普通情况按预先打乱的牌序补抽。若当前公开牌已没有闲置的兼容资源，
# 优先从同一有限牌堆抽取首张兼容牌，防止仅因抽牌顺序而断掉基础生产。
func draw_replacement(g, building):
	var compatible = false
	for i in resource_cards.size():
		var c = resource_cards[i]
		if c.remaining <= 0 or building not in g.Terrain.SITES[c.name].options:
			continue
		var slot = sources.find(i)
		if slot < 0 or links[slot] < 0:
			compatible = true
			break
	if not compatible:
		for i in resource_deck.size():
			if building in g.Terrain.SITES[resource_deck[i].name].options:
				var card = resource_deck[i]
				resource_deck.remove_at(i)
				return card
	return resource_deck.pop_front()


func available(g, slot, b):
	return slot >= 0 and slot < SITE_COUNT and links[slot] < 0 and b in g.site(slot).get("options", [])


func source_for(g, b, plot = -1):
	if b not in g.OPTIONS[0]:
		return -1
	var old = links.find(plot) if plot >= SITE_COUNT else -1
	if old >= 0 and b in g.site(old).options:
		return old
	for slot in SITE_COUNT:
		if available(g, slot, b):
			return slot
	return -1


func bind_source(plot, slot):
	var old = links.find(plot)
	if old >= 0:
		links[old] = -1
	if slot >= 0:
		links[slot] = plot


func change_source(g, plot, slot):
	if g.locked() or plot < SITE_COUNT or plot >= g.BOARD_SIZE or g.buildings[plot] not in g.OPTIONS[0]:
		return false
	if not available(g, slot, g.buildings[plot]):
		g.message = "请选择高亮的空闲资源点。"
		return false
	bind_source(plot, slot)
	g.active.clear()
	g.message = "%s 已改用资源 %d · %s。" % [g.buildings[plot], slot + 1, g.site_name(slot)]
	return true


func return_source(g, slot):
	if g.locked() or slot < 0 or slot >= SITE_COUNT or sources[slot] < 0:
		return false
	if links[slot] >= 0:
		g.message = "资源 %d 正供%s使用。请先更换资源、改建或拆除建筑。" % [slot + 1, g.buildings[links[slot]]]
		return false
	g.message = "%s 已回到本局资源牌。" % source_card(slot).name
	sources[slot] = -1
	return true


func random_count(b):
	return random_cards.get(b, 0)


func random_total():
	var total = 0
	for count in random_cards.values():
		total += count
	return total


func grant_random(b, count = 1):
	if b not in preload("res://data/buildings.gd").RANDOM_PRICES or count <= 0:
		return false
	random_cards[b] = random_count(b) + count
	return true


func take_random(b):
	if random_count(b) <= 0:
		return false
	if random_count(b) == 1:
		random_cards.erase(b)
	else:
		random_cards[b] -= 1
	return true


func has_building():
	return hand.size() > BUILDING


func can_place(g, b, i):
	if not g.card_mode or i < SITE_COUNT or i >= g.BOARD_SIZE or g.buildings[i]:
		return false
	if b in g.OPTIONS[0]:
		return source_for(g, b) >= 0
	return b in g.OPTIONS[1] or b in g.OPTIONS[2]


func craft_error(g, b):
	if g.locked() or not g.card_mode or g.Buildings.region(b) < 0:
		return "当前无法合成。"
	if has_building():
		return "请先摆放建筑牌，或右键退回建材。"
	if g.Buildings.is_random(b) and random_count(b) <= 0:
		return "没有此随机建筑卡；完成大王任务或向商人购买。"
	var price = g.build_cost(b)
	if not g.can_afford(price):
		return "需要 " + g.material_label(price)
	if b in g.OPTIONS[0] and source_for(g, b) < 0:
		return "先放入可供%s使用的空闲资源牌。" % b
	if g.buildings.find("", SITE_COUNT) < 0:
		return "建筑区已满，请先拆除或选择改建。"
	return g.building_reserve_error(b, price)


func craft(g, b):
	var reason = craft_error(g, b)
	if reason:
		g.message = reason
		return false
	var price = g.build_cost(b)
	if not g.pay_materials(price):
		return false
	var random = g.Buildings.is_random(b)
	if random:
		take_random(b)
	hand.append({"type": "建筑", "name": b, "cost": price, "random": random})
	g.message = "已支付 %s，%s待放置。右键取消可退回建材%s。" % [g.material_label(price), b, "及随机卡" if random else ""]
	return true


func refund(g):
	if g.locked() or not has_building():
		return false
	var c = hand.pop_back()
	for key in c.cost:
		g.stock[key] += c.cost[key]
	if c.get("random", false):
		grant_random(c.name)
	g.message = "已撤销%s，退回 %s%s。" % [c.name, g.material_label(c.cost), "及随机卡" if c.get("random", false) else ""]
	return true


func error(g, index, target = -1):
	if g.locked() or index < 0 or index >= hand.size():
		return "当前无法出牌。"
	var c = hand[index]
	if index < HELPER:
		if c.type != "资源" or c.remaining <= 0:
			return "此牌位已空。"
		if not g.card_mode or target < 0 or target >= SITE_COUNT:
			return "请选择左侧资源区的空格。"
		if index in sources:
			return "这张资源牌已放置。"
		if sources[target] >= 0:
			return "该格已有资源，右键可以收回未开发的资源牌。"
	elif index == BUILDING:
		if not can_place(g, c.name, target):
			return "请检查可用资源点，把%s放入建筑区空格。" % c.name
	elif guest_plot >= 0:
		return "右键召回本月帮工后可重新指派。"
	elif target < 0 or target >= g.BOARD_SIZE or not g.production.plans[target] or g.slots[target] >= 0:
		return "请指派到生产建筑的空闲岗位。"
	return ""


func play(g, index, target = -1):
	var reason = error(g, index, target)
	if reason:
		g.message = reason
		return false
	var c = hand[index]
	if index == BUILDING:
		return g.place_crafted(target)
	if index < HELPER:
		sources[target] = index
		var options = "、".join(g.site(target).options)
		g.message = "%s 已放入资源格 %d。点建筑区任意空格，可建%s。" % [c.name, target + 1, options]
		# 兼容的停工采集建筑可直接复用，原有岗位、等级与配方不变。
		for plot in range(SITE_COUNT, g.BOARD_SIZE):
			if plot not in links and g.buildings[plot] in g.site(target).options:
				bind_source(plot, target)
				g.active.clear()
				g.message = "%s 已接入%s，储量 %d。" % [c.name, g.buildings[plot], c.remaining]
				break
	else:
		guest_plot = target
		g.message = "%s 本月在%s帮工，右键可召回。" % [c.name, g.buildings[target]]
	return true


func recall():
	guest_plot = -1

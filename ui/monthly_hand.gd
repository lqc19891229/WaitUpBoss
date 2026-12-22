extends RefCounted

# 统一手牌视图：资源、建筑、常驻小妖、待入村小妖使用同一张卡的尺寸与交互。
const Deck = preload("res://game/monthly_cards.gd")
const GREEN = "92d5af"
const BLUE = "9ac6e5"
const TRAY = Rect2(32, 748, 1536, 138)
const FILTERS = ["全部", "资源", "建筑", "小妖"]
const PAGE_SIZE = 12
var filter = 0
var selected = {}
var pressed = {}


func clear():
	selected = {}
	pressed = {}


func reset():
	clear()
	filter = 0


func filter_rect(i):
	return Rect2(164 + i * 104, 683, 98, 32)


func entries(g):
	var list = []
	if g.card_mode and not g.locked():
		for i in mini(Deck.RESOURCE_COUNT, g.cards.hand.size()):
			if g.cards.hand[i].type == "资源" and i not in g.cards.sources:
				list.append({"type": "resource", "index": i, "name": g.cards.hand[i].name})
		if g.cards.has_building():
			list.append({"type": "paid", "index": Deck.BUILDING, "name": g.cards.hand[Deck.BUILDING].name})
		for b in g.cards.random_cards:
			for i in g.cards.random_count(b):
				list.append({"type": "random", "name": b, "copy": i})
	for id in g.hand:
		list.append({"type": "unit", "id": id, "kind": g.kinds[id], "name": g.YAO[g.kinds[id]]})
	for i in g.waiting.size():
		list.append({"type": "waiting", "index": i, "kind": g.waiting[i], "name": g.YAO[g.waiting[i]]})
	return list


func group(entry):
	match entry.type:
		"resource": return 1
		"paid", "random": return 2
		_: return 3


func filtered(g):
	var list = entries(g)
	return list if filter == 0 else list.filter(func(c): return group(c) == filter)


func page_count(g):
	return maxi(1, ceili(float(filtered(g).size()) / PAGE_SIZE))


func visible(ui):
	var list = filtered(ui.game)
	ui.page = clampi(ui.page, 0, page_count(ui.game) - 1)
	return list.slice(ui.page * PAGE_SIZE, mini(list.size(), (ui.page + 1) * PAGE_SIZE))


func slot_rect(i):
	return Rect2(42 + i * 126, 755, 118, 124)


func find_rect(ui, type, key, value):
	var list = visible(ui)
	for i in list.size():
		var c = list[i]
		if c.type == type and c.get(key) == value:
			return slot_rect(i)
	return Rect2()


func at(ui, p):
	var list = visible(ui)
	for i in list.size():
		if slot_rect(i).has_point(p):
			return list[i]
	return {}


func is_playable(c):
	return not c.is_empty() and c.type in ["resource", "paid", "random"]


func select_card(ui, c):
	var cancel = c == selected
	ui.clear_selection()
	if not cancel:
		selected = c


func play_at(ui, c, p):
	var g = ui.game
	ui.clear_selection()
	for i in g.BOARD_SIZE:
		if not ui.tile(i).has_point(p):
			continue
		if c.type == "random":
			if not g.cards.can_place(g, c.name, i):
				g.message = "随机建筑牌只能放入兼容的建筑区空格。"
				return
			if not g.can_afford(g.build_cost(c.name)):
				g.message = "需要 " + g.material_label(g.build_cost(c.name))
				return
			ui.spend(g.build_cost(c.name), g.place_random.bind(i, c.name))
		else:
			g.cards.play(g, c.index, i)
		return
	g.message = "请将手牌放到对应的棋盘格。"


func hint(g, c):
	match c.type:
		"resource":
			var land = g.cards.hand[c.index]
			var site = g.Terrain.SITES[land.name]
			return "%s · 储量 %d/%d · 可建 %s · 拖到资源区" % [land.name, land.remaining, land.capacity, " / ".join(site.options)]
		"paid":
			var card = g.cards.hand[Deck.BUILDING]
			return "%s · 已付 %s · 放到建筑空格；右键退回全部建材%s" % [card.name, g.material_label(card.cost), "及随机卡" if card.random else ""]
		"random":
			return "%s · 随机建筑卡（限建一次） · 放置时扣除 %s" % [c.name, g.material_label(g.build_cost(c.name))]
		"unit":
			return "%s · %s · 士气 %d · 拖到建筑岗位" % [c.name, g.specialty(c.kind), g.morale.values[c.kind]]
		"waiting":
			return "%s · 待入村，暂不占床位、不消耗口粮，住房有空位后自动入村" % c.name
	return ""


func valid_target(g, c, i):
	if c.type == "random":
		return g.cards.can_place(g, c.name, i) and g.can_afford(g.build_cost(c.name))
	return not g.cards.error(g, c.index, i)


func draw_targets(ui, c):
	var g = ui.game
	var color = GREEN if c.type == "resource" else ui.GOLD
	for i in g.BOARD_SIZE:
		if valid_target(g, c, i):
			var t = ui.tile(i)
			ui.box(t, "f6ffe724" if t.has_point(ui.pointer) else "ffffff00", 12, color, 3)


func draw_card(ui, c, r, focus):
	var g = ui.game
	var x = r.position.x
	var y = r.position.y
	var border = GREEN if group(c) == 1 else (ui.GOLD if group(c) == 2 else BLUE)
	var fill = "e8eed7" if group(c) == 1 else ("f3dfb4" if group(c) == 2 else "e0eaf0")
	if c.type == "waiting":
		fill = "cdc9bc"
		border = ui.MUTE
	var label = FILTERS[group(c)] + "牌"
	if c.type == "waiting":
		label = "待入村"
	ui.box(r, "fff2d1" if focus else fill, 10, ui.GOLD if focus else border, 3 if focus else 1)
	ui.box(Rect2(x + 6, y + 5, 106, 20), "294946" if group(c) == 1 else ("73532c" if group(c) == 2 else "324c60"), 5)
	ui.mid(x + 6, y + 15, 106, label, 13, "ffffff", true)
	match c.type:
		"resource":
			ui.draw_set_transform(Vector2(x + 59, y + 50), 0, Vector2(0.83, 0.83))
			ui.landscape_icon(0, 0, c.name)
			ui.draw_set_transform(Vector2.ZERO)
		"paid", "random":
			ui.draw_set_transform(Vector2(x + 59, y + 49), 0, Vector2(0.83, 0.83))
			ui.hut(0, 0, g.Buildings.region(c.name), c.name)
			ui.draw_set_transform(Vector2.ZERO)
		"unit", "waiting":
			ui.portrait(x + 59, y + 51, c.kind, 25)
	ui.mid(x + 5, y + 85, 108, c.name, 19, ui.INK, true)
	var detail = ""
	match c.type:
		"resource":
			var land = g.cards.hand[c.index]
			detail = "储量 %d/%d" % [land.remaining, land.capacity]
		"paid":
			detail = "已支付 · 待放置"
		"random":
			detail = g.material_label(g.build_cost(c.name))
		"unit":
			detail = "士气 %d · 待命" % g.morale.values[c.kind]
		"waiting":
			detail = "等待空余床位"
	ui.box(Rect2(x + 6, y + 98, 106, 20), ui.INK, 5)
	ui.mid(x + 6, y + 108, 106, detail, 13, border)


func draw(ui):
	var g = ui.game
	var list = visible(ui)
	ui.box(TRAY, "19383c", 15, "547068")
	var counts = [0, 0, 0, 0]
	for c in entries(g):
		counts[0] += 1
		counts[group(c)] += 1
	ui.box(ui.BUILD_ENTRY, "375751" if g.locked() else ("e9cc88" if ui.hovered(ui.BUILD_ENTRY) else ui.GOLD), 8)
	ui.mid(ui.BUILD_ENTRY.position.x, ui.BUILD_ENTRY.get_center().y, ui.BUILD_ENTRY.size.x, "＋ 建造", 20, ui.MUTE if g.locked() else ui.INK, true)
	for i in FILTERS.size():
		var r = filter_rect(i)
		ui.box(r, "456456" if filter == i else "1a3739", 7, ui.GOLD if filter == i else "50746b")
		ui.mid(r.position.x, r.get_center().y, r.size.x, "%s %d" % [FILTERS[i], counts[i]], 17, ui.GOLD if filter == i else ui.PAPER)
	var months = g.Seasons.MONTHS - g.turns % g.Seasons.MONTHS
	var note = "下季 +%d 小妖 · %d 月后" % [g.QUARTERLY_YAO, months]
	if g.card_mode and g.turns > 0 and g.turns % g.Seasons.MONTHS == 0 and not g.locked():
		note = "本季获得 %d 张小妖牌 · 下季 %d 月后" % [g.QUARTERLY_YAO, months]
	if g.waiting:
		note += " · 待入村 %d" % g.waiting.size()
	ui.txt(590, 699, 705, note + "  |  资源牌堆 %d · 废牌 %d" % [g.cards.resource_deck.size(), g.cards.discard_pile.size()], 17, ui.MUTE)
	for r in [ui.PAGE_LEFT, ui.PAGE_RIGHT]:
		ui.box(r, "375751" if ui.hovered(r) else ui.INK, 7, ui.MUTE)
		ui.mid(r.position.x, r.get_center().y, r.size.x, "‹" if r == ui.PAGE_LEFT else "›", 23, ui.PAPER)
	ui.mid(1370, 699, 85, "%d / %d" % [ui.page + 1, page_count(g)], 17, ui.PAPER)
	if not list:
		ui.mid(32, 817, 1536, "没有这类手牌", 21, ui.MUTE)
	for i in list.size():
		var c = list[i]
		var r = slot_rect(i)
		var focus = c == (pressed if ui.dragging else selected) or (c.type == "unit" and c.id == ui.selected) or ui.hovered(r)
		draw_card(ui, c, r, focus)
	var focus = pressed if ui.dragging else selected
	if is_playable(focus) and not g.locked():
		draw_targets(ui, focus)
		if ui.dragging:
			if focus.type == "resource":
				ui.landscape_icon(ui.pointer.x, ui.pointer.y - 30, focus.name)
			else:
				ui.hut(ui.pointer.x, ui.pointer.y - 30, g.Buildings.region(focus.name), focus.name)

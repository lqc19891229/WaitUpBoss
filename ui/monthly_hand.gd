extends RefCounted

const Deck = preload("res://game/monthly_cards.gd")
const GREEN = "92d5af"
const LILAC = "d2b6f6"
const TRAY = Rect2(32, 748, 904, 138)
var selected = -1
var pressed = -1


func clear():
	selected = -1
	pressed = -1


func rect(i):
	if i < Deck.HELPER:
		return Rect2(42 + (i % 4) * 148, 757 + (i / 4) * 63, 141, 57)
	return Rect2(634 + (i - Deck.HELPER) * 149, 757, 142, 120)


func at(g, p):
	for i in g.cards.hand.size():
		if g.cards.hand[i].type != "空" and rect(i).has_point(p):
			return i
	return -1


func select_card(ui, index):
	var deck = ui.game.cards
	var cancel = index == selected
	ui.clear_selection()
	if cancel:
		return
	if index in deck.sources or (index == Deck.HELPER and deck.guest_plot >= 0):
		ui.game.message = hint(ui.game, index)
		return
	selected = index


func play_at(ui, index, p):
	var g = ui.game
	ui.clear_selection()
	for i in g.BOARD_SIZE:
		if ui.tile(i).has_point(p):
			g.cards.play(g, index, i)
			return
	if index < Deck.HELPER:
		g.message = "资源牌只能放入左侧资源区，派小妖到对应建筑工作后才有产出。"


func outputs(g, site):
	var products = []
	for b in site.options:
		var recipe = g.Recipes.BUILDINGS[b][0]
		products.append(g.Recipes.BOOK[recipe].product)
	return " / ".join(products)


func hint(g, index):
	var c = g.cards.hand[index]
	match c.type:
		"资源":
			var site = g.Terrain.SITES[c.name]
			var placed = g.cards.sources.find(index)
			var tip = "选中后点绿色资源格" if placed < 0 else "已放在 %d 号格，未使用时右键点资源格收回" % (placed + 1)
			var effect = ""
			if site.has("bonus"):
				effect = "  ·  产量 +%d" % site.bonus
			if site.has("extra"):
				effect += "  ·  %s +1" % site.extra
			return "%s  ·  储量 %d/%d  →  %s  →  %s%s  ·  %s" % [c.name, c.remaining, c.capacity, " / ".join(site.options), outputs(g, site), effect, tip]
		"建筑":
			return "已付 %s，放到高亮的建筑空格。右键取消可退回全部建材%s。" % [g.material_label(c.cost), "及随机卡" if c.get("random", false) else ""]
		"小妖":
			if g.cards.guest_plot >= 0:
				return "已在%s帮工，右键点击建筑可召回。" % g.buildings[g.cards.guest_plot]
			return "指派到空闲生产岗位，帮工一个月，不占床位和口粮。专长建筑「%s」产量 +1。" % g.JOB[c.kind]
	return ""


func draw_targets(ui, index):
	var g = ui.game
	var c = g.cards.hand[index]
	var color = GREEN if c.type == "资源" else (LILAC if c.type == "小妖" else ui.GOLD)
	for i in g.BOARD_SIZE:
		if not g.cards.error(g, index, i):
			var t = ui.job_rect(i) if c.type == "小妖" else ui.tile(i)
			ui.box(t, "f6ffe724" if t.has_point(ui.pointer) else "ffffff00", 12, color, 3)


func draw_resource(ui, index, focus):
	var g = ui.game
	var r = rect(index)
	var x = r.position.x
	var y = r.position.y
	var card = g.cards.hand[index]
	if card.type == "空":
		ui.box(r, "162f32", 8, "54706a")
		ui.mid(x + 4, y + 28, 133, "无牌可补抽", 16, ui.MUTE)
		return
	var land = card.name
	var site = g.Terrain.SITES[land]
	var slot = g.cards.sources.find(index)
	var tone = ui.GOLD if site.has("bonus") else GREEN
	var active = index == focus or ui.hovered(r)
	var label = "储量 %d/%d" % [card.remaining, card.capacity]
	if slot >= 0:
		label = "资%d · 余%d" % [slot + 1, card.remaining]
		tone = ui.MUTE
	ui.box(r, "416456" if active else ("21473f" if slot < 0 else "162f32"), 8, tone, 2 if active else 1)
	ui.draw_set_transform(Vector2(x + 25, y + 28), 0, Vector2(0.7, 0.7))
	ui.landscape_icon(0, 0, land)
	ui.draw_set_transform(Vector2.ZERO)
	ui.mid(x + 47, y + 17, 91, land, 17, tone, true)
	ui.mid(x + 43, y + 40, 95, label, 14, ui.PAPER if slot < 0 else ui.MUTE)


func draw(ui):
	var g = ui.game
	var deck = g.cards
	ui.box(TRAY, "19383c", 15, "547068")
	if g.locked():
		ui.mid(32, 817, 904, "本局已结束采集", 21, ui.MUTE)
		return
	var focus = pressed if ui.dragging else selected
	ui.txt(42, 701, 275, "本局资源牌   ·   已选 %d / 4" % (4 - deck.sources.count(-1)), 19, GREEN, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.txt(317, 701, 302, "资源牌堆 %d  ·  废卡堆 %d" % [deck.resource_deck.size(), deck.discard_pile.size()], 16, ui.MUTE, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in Deck.HELPER:
		draw_resource(ui, i, focus)
	for i in [Deck.HELPER, Deck.BUILDING]:
		var r = rect(i)
		var x = r.position.x
		var guest = i == Deck.HELPER
		var tone = LILAC if guest else ui.GOLD
		var active = focus == i or ui.hovered(r)
		ui.mid(x, 701, r.size.x, "本月帮工" if guest else "建筑卡包 · %d" % deck.random_total(), 17, tone, true)
		ui.box(r, "415c54" if active else ("32384c" if guest else "383d34"), 10, tone, 2 if active else 1)
		var title = "合成建筑牌"
		var label = "消耗库存  ›"
		if guest:
			var c = deck.hand[i]
			ui.portrait(x + 71, 791, c.kind, 24)
			title = c.name
			label = g.JOB[c.kind] + " +1" if deck.guest_plot < 0 else "已指派"
		else:
			if deck.has_building():
				title = deck.hand[i].name
				label = "随机卡·待放置" if deck.hand[i].get("random", false) else "基础卡·待放置"
			elif deck.random_total() > 0:
				title = "选择建筑卡"
				label = "随机卡 %d 张 ›" % deck.random_total()
			var b = deck.hand[i].name if deck.has_building() else (deck.random_cards.keys()[0] if deck.random_total() > 0 else "简易工坊")
			ui.hut(x + 71, 789, g.Buildings.region(b), b)
		ui.mid(x + 3, 829, 136, title, 19, ui.PAPER, true)
		ui.box(Rect2(x + 6, 844, 130, 27), ui.INK, 6)
		ui.mid(x + 6, 857, 130, label, 15, tone)
		if guest and ui.deal_time > 0:
			ui.draw_rect(r.grow(-4), Color(1, 0.9, 0.68, ui.deal_time * 0.42))
	if focus >= 0:
		draw_targets(ui, focus)
		if ui.dragging:
			var c = deck.hand[focus]
			var x = ui.pointer.x
			var y = ui.pointer.y - 33
			match c.type:
				"资源":
					ui.landscape_icon(x, y, c.name)
				"建筑":
					ui.hut(x, y, g.Buildings.region(c.name), c.name)
				"小妖":
					ui.portrait(x, y, c.kind, 28)

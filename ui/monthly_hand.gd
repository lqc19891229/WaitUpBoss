extends RefCounted

const COLORS = {"资源": "92d5af", "建筑": "f5c576", "小妖": "d2b6f6"}
const TRAY = Rect2(32, 748, 760, 138)
var selected = -1
var pressed = -1


func clear():
	selected = -1
	pressed = -1


func rect(i):
	return Rect2(42 + 187 * i, 757, 179, 120)


func at(g, p):
	for i in g.cards.hand.size():
		if rect(i).has_point(p):
			return i
	return -1


func select_card(ui, index):
	var g = ui.game
	var c = g.cards.hand[index]
	var cancel = index == selected
	ui.clear_selection()
	if cancel:
		return
	if c.used or not g.cards.remaining or c.type == "资源":
		g.cards.play(g, index)
	elif c.type == "建筑" and not g.can_afford(c.cost):
		g.message = "建材不足，需要 " + g.material_label(c.cost)
	else:
		selected = index


func play_at(ui, index, p):
	var g = ui.game
	var c = g.cards.hand[index]
	ui.clear_selection()
	if c.type == "资源":
		if ui.STOCK_BAR.has_point(p) or ui.INVENTORY.has_point(p):
			g.cards.play(g, index)
		else:
			g.message = "点击资源牌，或拖到顶部库存。"
		return
	for i in g.BOARD_SIZE:
		if ui.tile(i).has_point(p):
			var reason = g.cards.error(g, index, i)
			if reason:
				g.message = reason
			elif c.type == "建筑":
				ui.spend(c.cost, g.cards.play.bind(g, index, i))
			else:
				g.cards.play(g, index, i)
			return


func hint(g, index):
	var c = g.cards.hand[index]
	if c.used:
		return "已派出，右键点击帮工可撤回并退还次数。" if c.type == "小妖" else "本月已打出这张牌。"
	if not g.cards.remaining:
		return "本月出牌次数已用完，仍可自由安排常驻小妖。"
	match c.type:
		"资源":
			return "点击或拖到顶部库存，立即获得 %d %s，可用于本月建造和生产。" % [c.amount, c.name]
		"建筑":
			var row = g.Buildings.region(c.name)
			var cost = g.material_label(c.cost)
			if not g.can_afford(c.cost):
				return "建材不足，优惠后需 %s。现有 %s。" % [cost, g.material_label(c.cost, g.stock)]
			return "放到%s高亮空地，花 %s 建造%s，节省 1 %s。" % [g.ROWS[row][0], cost, c.name, c.cost.keys()[0]]
		"小妖":
			return "放到空闲生产建筑，帮工一个月，不占床位和口粮。专长建筑「%s」产量 +1。" % g.JOB[c.kind]
	return ""


func draw_targets(ui, index):
	var g = ui.game
	var c = g.cards.hand[index]
	if c.used or not g.cards.remaining:
		return
	var color = Color(COLORS[c.type])
	if c.type == "资源":
		ui.draw_rect(ui.STOCK_BAR, color, false, 3)
	else:
		for i in g.BOARD_SIZE:
			if not g.cards.error(g, index, i):
				var t = ui.tile(i)
				ui.box(t, "f6ffe724" if t.has_point(ui.pointer) else "ffffff00", 12, COLORS[c.type], 4)


func icon(ui, c, x, y):
	match c.type:
		"资源":
			ui.dot(x, y, 29, "153333")
			ui.dot(x, y, 25, "34594d")
			ui.symbol(x, y, c.name)
		"建筑":
			ui.hut(x, y, ui.Village.Buildings.region(c.name), c.name)
		"小妖":
			ui.portrait(x, y, c.kind, 28)


func draw(ui):
	var g = ui.game
	var deck = g.cards
	var focus = pressed if ui.dragging else selected
	if focus >= 0:
		draw_targets(ui, focus)
		if ui.dragging:
			icon(ui, deck.hand[focus], ui.pointer.x, ui.pointer.y - 35)
	ui.box(TRAY, "19383c", 15, "547068")
	if g.locked():
		ui.mid(32, 817, 760, "本局已停止发牌", 21, ui.MUTE)
		return
	ui.txt(40, 701, 120, "本月手牌", 20, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	for j in deck.LIMIT:
		ui.dot(155 + j * 23, 701, 8, ui.GOLD if j < deck.remaining else "41605b")
	ui.txt(200, 701, 230, "还能出 %d 张" % deck.remaining if deck.remaining else "次数已用完", 17, ui.PAPER)
	ui.txt(400, 701, 380, "每月抽 4 张   ·   月末弃掉余牌", 16, ui.MUTE, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in deck.hand.size():
		var c = deck.hand[i]
		var r = rect(i)
		# 依次亮起新牌，不延迟点击和拖放。
		var glow = clampf((ui.deal_time - (3 - i) * 0.07) / 0.24, 0, 1)
		var x = r.position.x
		var tone = COLORS[c.type]
		var active = not c.used and deck.remaining > 0
		var hover = active and (i == focus or ui.hovered(r))
		var label = ""
		var shortfall = c.type == "建筑" and not g.can_afford(c.cost)
		match c.type:
			"资源":
				label = "点击入库  +%d" % c.amount
			"建筑":
				label = g.material_label(c.cost) + ("  ·  不足" if shortfall else "  ·  建造")
			"小妖":
				label = g.JOB[c.kind] + " +1  ·  帮工"
		if not active:
			label = "已打出" if c.used else "次数用完"
			tone = ui.MUTE
		ui.box(r, "375953" if hover else "224443", 11, tone, 3 if hover else 1)
		icon(ui, c, x + 43, 798)
		ui.box(Rect2(x + 84, 766, 74, 23), tone, 6)
		ui.mid(x + 84, 777, 74, c.type + "牌", 15, ui.INK, true)
		ui.mid(x + 73, 810, 98, c.name, 21, ui.PAPER, true)
		if not active:
			ui.box(r, "11282b88", 11)
		ui.box(Rect2(x + 8, 834, 163, 34), tone if hover else ui.INK, 8)
		var ink = "ffad87" if active and shortfall else tone
		ui.mid(x + 8, 851, 163, label, 17, ui.INK if hover else ink)
		if glow and active:
			ui.draw_rect(Rect2(x + 9, 758, 161, 3), Color(1, 0.88, 0.6, glow))
			ui.draw_rect(r.grow(-4), Color(1, 0.9, 0.68, glow * 0.22))

extends RefCounted

const Trade = preload("res://game/trade.gd")
const ENTRY = Rect2(1195, 72, 177, 31)
const DARK = "102e31"
const JADE = "8fe2bb"
const CORAL = "ffae87"

var controls = {}
const PAGE_SIZE = 14
var goods_page = 0
var buying = true
var selected = ""
var quantity = 1
var notice = ""
var origin_plot = -1
var focus_card = ""


func open(ui, plot = -1, building = ""):
	ui.show_panel("trade")
	origin_plot = plot
	focus_card = building
	controls.clear()
	notice = ""
	var market = ui.game.trade
	buying = true
	goods_page = 0
	selected = market.goods.keys()[0]
	quantity = 1
	if building:
		var price = ui.game.material_label(ui.game.build_cost(building))
		notice = "%s每张卡限建一次，建造另需 %s。" % [building, price]
		if building not in market.offers:
			notice += "这位商人没有携带，留意后续商队。"
		elif not market.present(ui.game):
			notice += "待商人到访后可购买。"
		else:
			notice += "可在右侧购买。"


func badge(ui):
	var g = ui.game
	var market = g.trade
	var here = market.present(g)
	var text = "商路  ·  %s到访" % market.merchant if here else "商路  ·  %d 个月后到访" % (market.arrival - g.turns)
	if g.locked():
		text = "商路已关闭"
	ui.box(ENTRY, "efc67e" if here else "294e4d", 7, ui.PAPER if ui.hovered(ENTRY) else "977e53")
	ui.mid(1195, 87, 177, text, 16, DARK if here else ui.GOLD, true)


func button(ui, action, rect, text, active = false, enabled = true):
	if enabled:
		controls[action] = rect
	var hover = enabled and rect.has_point(ui.pointer)
	var bg = "426963" if hover else "27494b"
	if active:
		bg = "ffdfa0" if hover else ui.GOLD
	ui.box(rect, bg if enabled else DARK, 8, ui.GOLD if hover else "476461")
	var color = DARK if active else ui.PAPER
	ui.mid(rect.position.x + 3, rect.get_center().y, rect.size.x - 6, text, 18, color if enabled else ui.MUTE, active)


func stall(ui, x, y):
	ui.box(Rect2(x - 33, y - 12, 66, 38), DARK, 5, "c28954", 3)
	for j in 5:
		var u = x - 42 + j * 17
		var fabric = "e87e56" if j % 2 == 0 else "f8da98"
		ui.poly(u, y, [0, -9, 6 - j * 3, -31, 20 - j * 3, -31, 17, -9], fabric)
		ui.dot(u + 8.5, y - 9, 8.5, fabric)
	ui.box(Rect2(x - 39, y + 17, 78, 12), "bd7145", 3)
	ui.line(x - 38, y + 17, x + 38, y + 17, ui.GOLD, 3)
	for j in 4:
		ui.dot(x - 20 + j * 13, y + 10, 6, "f99463" if j < 2 else "9ac66c")


func draw(ui):
	controls.clear()
	var g = ui.game
	var m = g.trade
	var here = m.present(g)
	ui.draw_rect(Rect2(0, 0, 1600, 900), Color("071a20e3"))
	ui.box(Rect2(120, 57, 1360, 786), "193b3d", 20, "ac8b57", 2)
	stall(ui, 201, 121)
	var title = "山下商路  /  " + m.merchant
	ui.txt(266, 106, 446, title, 31, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	var status = "本月到访，结算后离开" if here else "货单预告  ·  %d 个月后到访" % (m.arrival - g.turns)
	ui.txt(266, 147, 580, status + "    高价收购  " + "、".join(Trade.MERCHANTS[m.merchant].wants), 17, JADE)
	ui.symbol(928, 117, "铜钱")
	ui.txt(958, 117, 175, "妖村  %d 文" % g.stock["铜钱"], 21, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.txt(1136, 117, 154, "商人  %d 文" % m.money, 19, ui.PAPER)
	button(ui, ["close"], Rect2(1300, 92, 135, 49), "返回建造" if origin_plot >= 0 else "返回妖村")
	ui.line(163, 174, 1437, 174, "52716b")
	draw_goods(ui, m)
	draw_order(ui, m, here)
	draw_cards(ui, m, here)
	ui.line(163, 746, 1437, 746, "52716b")
	var hint = "交易不推进月份。卖出会留足最低保留量。购卡进入卡包，建造另付建材，每张限建一次。"
	if not here:
		hint = "商人尚未抵达，可以提前备货。预告期间无法成交。"
	ui.txt(167, 772, 1240, notice if notice else hint, 19, ui.GOLD if notice else ui.PAPER)
	var next = m.merchant_at(m.arrival + g.Seasons.MONTHS)
	ui.txt(167, 811, 1230, "下一位  ·  %s    高价收购  %s" % [next, "、".join(Trade.MERCHANTS[next].wants)], 17, ui.MUTE)


func draw_goods(ui, m):
	var g = ui.game
	button(ui, ["side", true], Rect2(163, 196, 155, 46), "买入物资", buying)
	button(ui, ["side", false], Rect2(330, 196, 155, 46), "卖出物资", not buying)
	var items = m.goods.keys() if buying else Trade.VALUE.keys()
	if items.size() > PAGE_SIZE:
		button(ui, ["goods_page", -1], Rect2(508, 196, 92, 46), "上一页", false, goods_page > 0)
		button(ui, ["goods_page", 1], Rect2(767, 196, 92, 46), "下一页", false, (goods_page + 1) * PAGE_SIZE < items.size())
		ui.mid(601, 220, 165, "%d / %d 页" % [goods_page + 1, ceili(float(items.size()) / PAGE_SIZE)], 18, ui.MUTE)
	else:
		ui.txt(508, 220, 345, "单价按铜钱计  ·  选中物资查看总价", 16, ui.MUTE)
	items = items.slice(goods_page * PAGE_SIZE, (goods_page + 1) * PAGE_SIZE)
	for j in items.size():
		var key = items[j]
		var x = 163 + (j % 2) * 355
		var y = 257 + (j / 2) * 67
		var rect = Rect2(x, y, 343, 59)
		controls[["item", key]] = rect
		var chosen = key == selected
		var hot = not buying and key in Trade.MERCHANTS[m.merchant].wants
		var color = ui.GOLD if chosen else ("719889" if rect.has_point(ui.pointer) else "355557")
		ui.box(rect, "315853" if chosen else DARK, 10, color, 2 if chosen else 1)
		ui.symbol(x + 31, y + 30, key)
		ui.txt(x + 57, y + 29, 64, key, 20, ui.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
		var count = "余 %d" % m.goods[key] if buying else "库存 %d" % g.stock[key]
		ui.mid(x + 115, y + 29, 99, count, 17, ui.MUTE)
		var price = ("高价 " if hot else "") + "%d 文" % m.price(key, buying)
		ui.mid(x + 215, y + 29, 120, price, 19, ui.GOLD if hot else JADE, hot)
	if buying:
		ui.box(Rect2(163, 476, 698, 242), DARK, 12)
		ui.txt(188, 511, 628, "本次收购偏好   /   每份多付 1 文", 20, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
		for j in 3:
			var key = Trade.MERCHANTS[m.merchant].wants[j]
			var x = 185 + j * 219
			var rect = Rect2(x, 542, 202, 73)
			controls[["wanted", key]] = rect
			ui.box(rect, "365953" if rect.has_point(ui.pointer) else "234647", 10, "4e7367")
			ui.symbol(x + 33, 578, key)
			ui.txt(x + 61, 564, 132, "%s  ·  %d 文" % [key, m.price(key, false)], 18, JADE)
			ui.txt(x + 61, 594, 132, "库存 %d  ›" % g.stock[key], 16, ui.PAPER)
		ui.txt(188, 653, 655, "点偏好物资切换到卖出。商人也按普通价格收购其他物资。", 17, ui.MUTE)
		ui.txt(188, 689, 655, "买入物资可用于交付任务，不能计入生产任务。每位商人带来的货物数量有限。", 17, ui.MUTE)


func draw_order(ui, m, here):
	var g = ui.game
	var key = selected
	var price = m.price(key, buying)
	var maximum = m.maximum(g, key, buying)
	var reserve = g.production.reserve[key]
	ui.box(Rect2(888, 194, 548, 246), DARK, 12, "53716b")
	ui.symbol(924, 229, key)
	ui.txt(951, 229, 175, ("买入  " if buying else "卖出  ") + key, 22, ui.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.txt(1115, 229, 298, "库存 %d   ·   保留 %d" % [g.stock[key], reserve], 18, ui.MUTE, HORIZONTAL_ALIGNMENT_RIGHT)
	for j in 4:
		var n = [-5, -1, 1, 5][j]
		var ok = quantity > 1 if n < 0 else quantity < maximum
		button(ui, ["qty", n], Rect2(910 + [0, 65, 225, 290][j], 265, 57, 43), "%+d" % n, false, ok)
	ui.mid(1033, 287, 100, quantity, 22, JADE, true)
	button(ui, ["max"], Rect2(1274, 265, 139, 43), "最大 %d" % maximum, false, maximum > 0)
	var reason = ""
	if not here:
		reason = "到访后可交易"
	elif buying and not m.goods[key]:
		reason = "本批已售罄"
	elif buying and not maximum:
		reason = "铜钱不足，可先卖货"
	elif not buying and g.stock[key] <= reserve:
		reason = "没有可出售的余量"
	elif not buying and not maximum:
		reason = "商人铜钱不足"
	var bill = price * quantity
	var balance = g.stock["铜钱"] + (-bill if buying else bill)
	var total = "共 %d 文   ·   交易后剩 %d 文" % [bill, balance]
	ui.mid(903, 341, 517, reason if reason else total, 18, CORAL if reason else ui.PAPER)
	var action = "确认买入" if buying else "确认卖出"
	button(ui, ["exchange"], Rect2(910, 371, 503, 49), action + "   ·   %d 文 × %d" % [price, quantity], not reason, not reason)


func draw_cards(ui, m, here):
	var g = ui.game
	ui.txt(892, 475, 529, "随机建筑卡   /   卡包 %d 张 · 本次售出 %d/%d" % [g.cards.random_total(), m.sold.size(), m.offers.size()], 21, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	if not m.offers:
		ui.mid(887, 594, 548, "本次没有建筑卡。", 20, JADE)
	for j in m.offers.size():
		var b = m.offers[j]
		var y = 505 + j * 78
		var cost = Trade.CARD_PRICES[b]
		var sold = b in m.sold
		var ok = here and not sold and g.stock["铜钱"] >= cost
		var price = "本次售罄" if sold else "购卡 %d 文" % cost
		if not sold and not ok:
			price = "%d 文 · 差 %d" % [cost, cost - g.stock["铜钱"]] if here else "建筑卡 %d 文" % cost
		ui.box(Rect2(888, y, 548, 70), DARK, 10, ui.GOLD if b == focus_card else "41615c")
		ui.hut(935, y + 35, g.Buildings.region(b), b)
		ui.txt(981, y + 21, 91, b, 20, ui.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
		ui.txt(1075, y + 21, 185, "建造 " + g.material_label(g.build_cost(b)), 16, ui.GOLD)
		var desc = g.Buildings.TIPS.get(b, "")
		if not desc and b in g.Recipes.BUILDINGS:
			desc = "  ".join(g.Recipes.products(g.Recipes.BUILDINGS[b]))
		ui.txt(981, y + 48, 277, desc, 16, ui.MUTE)
		button(ui, ["card", b], Rect2(1274, y + 12, 144, 46), price, ok, ok)


func click(ui, p):
	for action in controls:
		if controls[action].has_point(p):
			controls.clear()
			execute(ui, action)
			return


func execute(ui, action):
	var g = ui.game
	var m = g.trade
	notice = ""
	match action[0]:
		"close":
			ui.dismiss()
			if origin_plot >= 0:
				ui.open_build(origin_plot, 1 if g.cards.random_count(focus_card) > 0 else 2)
		"side":
			buying = action[1]
			selected = m.goods.keys()[0] if buying else Trade.MERCHANTS[m.merchant].wants[0]
			goods_page = 0 if buying else Trade.VALUE.keys().find(selected) / PAGE_SIZE
			quantity = 1
		"item", "wanted":
			if action[0] == "wanted":
				buying = false
				goods_page = Trade.VALUE.keys().find(action[1]) / PAGE_SIZE
			selected = action[1]
			quantity = 1
		"goods_page":
			goods_page = clampi(goods_page + action[1], 0, (Trade.VALUE.size() - 1) / PAGE_SIZE)
		"qty":
			quantity = clampi(quantity + action[1], 1, maxi(1, m.maximum(g, selected, buying)))
		"max":
			quantity = maxi(1, m.maximum(g, selected, buying))
		"exchange":
			if m.exchange(g, selected, quantity, buying):
				notice = g.message
				quantity = 1
		"card":
			if m.buy_card(g, action[1]):
				notice = g.message
				quantity = 1

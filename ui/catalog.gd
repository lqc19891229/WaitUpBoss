extends RefCounted

const Buildings = preload("res://data/buildings.gd")
const Recipes = preload("res://data/recipes.gd")
const ENTRY = Rect2(151, 65, 111, 32)
const CRAFT = Rect2(901, 748, 312, 49)
const GUIDE = Rect2(1206, 155, 236, 53)
const PREV = Rect2(1090, 664, 102, 42)
const NEXT = Rect2(1338, 664, 102, 42)
const CLOSE = Rect2(1230, 748, 210, 49)
const GROUPS = ["基础建筑", "持有随机卡", "未持有随机卡"]
const JADE = "93e0be"
const DARK = "102e31"
var section = 0
var origin = -1
var region = 0
var selected = ""
var page = 0
const PAGE_SIZE = 10


func button(ui, r, title, active = false):
	var hover = r.has_point(ui.pointer)
	ui.box(r, "365e53" if active or hover else DARK, 9, ui.GOLD if active else "50746b")
	ui.mid(r.position.x, r.get_center().y, r.size.x, title, 20, ui.GOLD if active else ui.PAPER, true)


func tab_rect(index):
	return Rect2(161 + 269 * index, 155, 253, 53)


func card(index):
	var j = index % PAGE_SIZE
	return Rect2(161 + (j % 5) * 258, 231 + (j / 5) * 208, 246, 192)


func item(index):
	return Rect2(161, 221 + index * 40, 315, 36)


func tab(ui, index):
	section = index
	page = 0
	ui.choices = []
	for b in ui.game.options_at(ui.plot):
		if Buildings.group(b, ui.game.cards) == section:
			ui.choices.append(b)
	ui.queue_redraw()


func open(ui, plot = -1, building = ""):
	origin = plot
	region = 0 if plot < 0 else maxi(0, ui.game.category(plot))
	if building:
		region = Buildings.region(building)
	selected = building if building else Buildings.OPTIONS[region][0]
	ui.show_panel("catalog")


func click(ui, p):
	var guide = ui.dialog == "catalog"
	if guide and ui.game.card_mode and CRAFT.has_point(p):
		if Buildings.is_random(selected) and ui.game.cards.random_count(selected) <= 0:
			if ui.game.trade.available_card(selected):
				ui.market.open(ui, origin, selected)
			else:
				ui.game.message = "完成大王任务或等待商人出售该随机建筑卡。"
		else:
			ui.craft(selected)
		return
	if CLOSE.has_point(p):
		if guide and origin >= 0:
			ui.open_build(origin, section)
		else:
			ui.dismiss()
		return
	for j in (Buildings.ROWS.size() if guide else GROUPS.size()):
		if tab_rect(j).has_point(p):
			if guide:
				region = j
				selected = Buildings.OPTIONS[j][0]
			else:
				tab(ui, j)
			return
	if guide:
		for j in Buildings.OPTIONS[region].size():
			if item(j).has_point(p):
				selected = Buildings.OPTIONS[region][j]
	elif ui.choices.size() > PAGE_SIZE and (PREV.has_point(p) or NEXT.has_point(p)):
		page = clampi(page + (-1 if PREV.has_point(p) else 1), 0, (ui.choices.size() - 1) / PAGE_SIZE)
	elif GUIDE.has_point(p):
		open(ui, ui.plot, ui.choices.front() if ui.choices else "")
	else:
		for j in range(page * PAGE_SIZE, mini(ui.choices.size(), (page + 1) * PAGE_SIZE)):
			if card(j).has_point(p):
				ui.pick(j)
				return


func draw(ui):
	ui.draw_rect(Rect2(0, 0, 1600, 900), Color("081a20df"))
	ui.box(Rect2(125, 68, 1350, 763), "1c3c3d", 20, "967b50", 2)
	if ui.dialog == "catalog":
		draw_guide(ui)
	else:
		draw_build(ui)
	var back = ui.dialog == "catalog" and origin >= 0
	button(ui, CLOSE, "返回建造" if back else "关闭    Esc")


func draw_build(ui):
	var g = ui.game
	var current = g.buildings[ui.plot]
	var location = g.site_label(ui.plot)
	var title = "改建「%s」" % current if current else "选择建筑"
	ui.txt(161, 111, 590, location + "   /   " + title, 30, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.mid(785, 111, 650, "现有    %d 木材    %d 木板    %d 石砖    %d 铜钱" % [g.stock["木材"], g.stock["木板"], g.stock["石砖"], g.stock["铜钱"]], 20)
	var counts = [0, 0, 0]
	for b in g.options_at(ui.plot):
		counts[Buildings.group(b, g.cards)] += 1
	for j in GROUPS.size():
		button(ui, tab_rect(j), "%s   ·   %d" % [GROUPS[j], counts[j]], j == section)
	button(ui, GUIDE, "建筑图鉴    ›")
	if not ui.choices:
		var empty = "此处没有对应的建筑"
		if counts[2] and section == 1:
			empty = "没有可用的随机建筑卡。完成大王任务或向商人购买。"
		ui.mid(170, 410, 1260, empty, 23, ui.MUTE)
	for j in range(page * PAGE_SIZE, mini(ui.choices.size(), (page + 1) * PAGE_SIZE)):
		var b = ui.choices[j]
		var r = card(j)
		var x = r.position.x
		var y = r.position.y
		var cost = g.build_cost(b)
		var available = g.can_afford(cost)
		var hover = r.has_point(ui.pointer)
		ui.box(r, "34584f" if hover else DARK, 12, ui.GOLD if hover else "55786d")
		var row = Buildings.region(b)
		ui.hut(x + 43, y + 49, row, b)
		var name = b
		if section == 1:
			name += " ×%d" % g.cards.random_count(b)
		ui.txt(x + 87, y + 32, 150, name, 22, ui.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
		ui.txt(x + 87, y + 65, 150, g.material_label(cost), 17, ui.GOLD if available else "ffac89")
		ui.line(x + 12, y + 93, x + 234, y + 93, "385957")
		var summary = ""
		if row == 0:
			var source = g.cards.source_for(g, b, ui.plot) if g.card_mode else ui.plot
			var prefix = "资%d · %s   " % [source + 1, g.site_name(source)] if g.card_mode else ""
			summary = prefix + g.describe(b, 0, g.site_bonus(source))
			if g.extra_product(source):
				summary += " + 1灵草"
		elif row == 1:
			summary = g.describe(b)
		if row == 2:
			var routes = {}
			for key in Recipes.BUILDINGS[b]:
				var product = Recipes.BOOK[key].product
				routes[product] = maxi(routes.get(product, 0), Recipes.BOOK[key].get("stars", 0))
			var labels = []
			for product in routes:
				labels.append(product + "★".repeat(routes[product]))
			summary = "  ".join(labels)
		ui.mid(x + 7, y + 119, 232, summary, 17, ui.MUTE)
		var action = "点击改建" if current else ("支付建材 · 准备卡" if section == 1 else ("合成建筑牌" if g.card_mode else "点击建造"))
		if section == 2:
			action = "购卡 %d 文  ›" % Buildings.RANDOM_PRICES[b] if g.trade.available_card(b) else "任务奖励 / 商人  ›"
		elif b == current:
			action = "当前建筑"
		elif not available:
			action = "建材不足"
		ui.mid(x + 7, y + 161, 232, action, 19, ui.GOLD if section == 2 else JADE, true)
	ui.line(161, 658, 1440, 658, "486961")
	var hint = "基础建筑可反复合成；随机建筑消耗一张卡和对应建材。"
	if not g.card_mode and g.category(ui.plot) == 0:
		hint = g.site_effect(ui.plot)
	elif section == 2:
		hint = "随机建筑卡来自任务奖励和商人。点击本次有售的卡进入商路。"
	if g.card_mode and not current and section != 2:
		hint = "支付建材，将待建牌放入建筑区。随机卡每张限建一次，取消准备可退回卡及建材。"
	ui.txt(163, 694, 900 if ui.choices.size() > PAGE_SIZE else 1260, hint, 19, ui.MUTE)
	if ui.choices.size() > PAGE_SIZE:
		button(ui, PREV, "上一页")
		button(ui, NEXT, "下一页")
		ui.mid(1193, 685, 145, "%d / %d" % [page + 1, ceili(float(ui.choices.size()) / PAGE_SIZE)], 18, ui.MUTE)
	var impact = "保留住户，重置为一级和默认配方，原建筑不返还材料。" if current else ""
	if not g.alert.besieged():
		impact += "改建不增加警戒" if current else "新建建筑，天界警戒 +1"
		if "简陋住房" in ui.choices and g.waiting:
			impact += "。接引等候的小妖，每只另加 1 点。"
	ui.txt(163, 771, 1040, impact, 18, ui.GOLD)


func draw_guide(ui):
	var g = ui.game
	var b = selected
	ui.txt(161, 111, 495, "建筑图鉴", 30, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.mid(713, 111, 715, "基础建筑 %d 种   ·   随机建筑 %d 种   ·   卡包 %d 张" % [Buildings.OPTIONS[0].size() + Buildings.OPTIONS[1].size() + Buildings.OPTIONS[2].size() - Buildings.RANDOM_PRICES.size(), Buildings.RANDOM_PRICES.size(), g.cards.random_total()], 20)
	for j in Buildings.ROWS.size():
		button(ui, tab_rect(j), "%s   ·   %d" % [Buildings.ROWS[j][0], Buildings.OPTIONS[j].size()], region == j)
	for j in Buildings.OPTIONS[region].size():
		var name = Buildings.OPTIONS[region][j]
		var r = item(j)
		var active = name == b
		ui.box(r, "365e53" if active or r.has_point(ui.pointer) else DARK, 8, ui.GOLD if active else "375954")
		ui.txt(179, r.get_center().y, 154, name, 20, ui.PAPER)
		var owned = g.cards.random_count(name)
		var kind = ("持有 ×%d" % owned if owned else "随机建筑") if Buildings.is_random(name) else "基础建筑"
		ui.mid(339, r.get_center().y, 120, kind, 16, JADE if owned or not Buildings.is_random(name) else ui.MUTE)
	ui.box(Rect2(494, 221, 946, 498), DARK, 12)
	ui.hut(552, 272, region, b)
	ui.txt(610, 251, 200, b, 24, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.txt(823, 251, 560, "建造   " + g.material_label(g.build_cost(b)), 19)
	var source = "基础建筑   ·   开局可建"
	if Buildings.is_random(b):
		source = "随机建筑·持有 %d 张  /  任务奖励或商人 %d 文·每卡限建一次" % [g.cards.random_count(b), Buildings.RANDOM_PRICES[b]]
	if b in Buildings.TIPS:
		source += "    /    " + Buildings.TIPS[b]
	ui.txt(610, 291, 785, source, 19, JADE)
	ui.txt(515, 340, 165, "建筑功能" if b in Buildings.HELPERS else "配方", 17, ui.MUTE)
	var keys = Recipes.BUILDINGS.get(b, [b])
	for level in 3:
		ui.mid(685 + level * 245, 340, 243, "%d 级" % (level + 1), 17, ui.MUTE)
	for j in keys.size():
		var key = keys[j]
		var y = 379 + j * 33
		ui.line(514, y - 17, 1420, y - 17, "365855")
		var recipe = key in Recipes.BOOK
		var label = key + " " + Recipes.stars(key) if recipe else "民生加成"
		ui.txt(516, y, 158, label, 17, ui.GOLD)
		for level in 3:
			var value = ""
			if recipe:
				value = Recipes.label(key, level) if level >= Recipes.BOOK[key].get("tier", 0) else "未解锁"
			else:
				value = g.describe(b, level)
			ui.mid(685 + level * 245, y, 243, value, 16)
	if b in Buildings.HELPERS:
		var info = ui.management.hint_for_helper(g, b)
		ui.txt(517, 455, 895, info, 18, ui.MUTE)
	elif b in Buildings.OPTIONAL:
		ui.txt(517, 682, 895, "默认关闭的副业   ·   " + "、".join(Buildings.OPTIONAL[b]) + "。可在「生产配方」中开启。", 17, ui.MUTE)
	if g.card_mode:
		var reason = g.cards.craft_error(g, b)
		if Buildings.is_random(b) and g.cards.random_count(b) <= 0:
			reason = "前往商路购卡  ›" if g.trade.available_card(b) else "未持有 · 任务或商人获取"
		var action = "支付建材 · 准备随机卡" if Buildings.is_random(b) else "消耗库存合成建筑牌"
		button(ui, CRAFT, reason if reason else action, not reason)
		ui.txt(161, 772, 722, "建筑牌可跨月保留。随机建筑每张卡限建一座，取消准备全额返还。", 18, ui.MUTE)
	else:
		ui.txt(161, 772, 1020, "图鉴列出基础数值。地块、季节、天气、小妖专长和物资短缺会影响实际产量。", 18, ui.MUTE)

extends RefCounted

const Recipes = preload("res://data/recipes.gd")
const JADE = "8addbe"
const WARN = "ffb697"
const DARK = "112e32"

var top = 0
var footer = 0
var buttons = {}


# 打开面板时生成命中区域，绘制和鼠标操作共用。
func layout(g, i):
	var b = g.buildings[i]
	var count = Recipes.BUILDINGS.get(b, [b]).size()
	top = 450 - (354 + count * 48) / 2
	footer = top + 154 + count * 48
	buttons.clear()
	if b == "招妖幡":
		buttons["招募"] = Rect2(278, footer + 121, 144, 49)
		buttons["美酒招募"] = Rect2(434, footer + 121, 166, 49)
	elif b in Recipes.BUILDINGS:
		buttons["生产配方"] = Rect2(278, footer + 121, 196, 49)
		if g.card_mode and b in g.OPTIONS[0]:
			buttons["更换资源"] = Rect2(490, footer + 121, 166, 49)
	if g.tiers[i] < g.UPGRADE_COST.size():
		buttons["升级"] = Rect2(1104, footer + 31, 218, 54)
	buttons["移动建筑"] = Rect2(835, footer + 121, 154, 49)
	if g.options_at(i).size() > 1:
		buttons["改建"] = Rect2(1001, footer + 121, 154, 49)
	buttons["拆除"] = Rect2(1167, footer + 121, 155, 49)
	buttons["关闭"] = Rect2(1216, top + 31, 106, 46)
	return buttons.keys()


func effect(g, b, key, tier, bonus):
	if b in Recipes.BUILDINGS:
		var required = Recipes.BOOK[key].get("tier", 0)
		if tier < required:
			return "%d 级解锁" % (required + 1)
		var cal = g.calendar()
		return Recipes.label(key, tier, bonus + g.output_bonus(b, cal) + Recipes.weather_bonus(key, cal.weather))
	var value = g.describe(b, tier, bonus)
	if b == "招妖幡" and tier == 2:
		value += "  ·  保底一位进阶"
	return value


func hint_for_helper(g, b):
	match b:
		"简陋住房":
			return "建成即生效。兔子精入驻可再增加 1 个床位。"
		"食堂":
			return "每份分餐熟食可喂饱两只小妖。小鼠精入驻可多分 1 份，多座食堂可叠加。"
		"医馆":
			return "缺粮或缺燃料时自动用药一次，白蛇精入驻可多抵 1 点减产。保留的药品不动用。"
		"招妖幡":
			return "粮食和野果可以混用。额外支付 %d 酒水，候选全部为进阶小妖。" % g.WINE
	return ""


func hint(g, i):
	var b = g.buildings[i]
	if b in g.HELPERS:
		return hint_for_helper(g, b)
	if g.card_mode and b in g.OPTIONS[0]:
		var slot = g.cards.links.find(i)
		if slot < 0:
			return "资源耗尽后停工。放入兼容资源牌，或点「更换资源」接入空闲资源点。"
		var card = g.cards.source_card(slot)
		return "储量 %d/%d  ·  %s  ·  点「更换资源」接入空闲资源点。" % [card.remaining, card.capacity, g.site_effect(i)]
	if not g.card_mode and i < g.MOUNTAIN_SIZE:
		return "%s  ·  可建%s。拆除或搬迁后保留地形。" % [g.site_effect(i), "、".join(g.options_at(i))]
	var plan = g.production.plans[i]
	var detail = "按优先级生产"
	if plan.paused:
		detail = "已暂停生产"
	elif plan.fixed:
		detail = "已指定「%s」" % plan.fixed
	elif g.worker_kind(i) < 0:
		detail = "派小妖入驻后开工"
	if b in g.OPTIONS[2]:
		return detail + "  ·  同种产品星级越高越省料。点「生产配方」调整路线。"
	return "%s  ·  每次一批，升级保留住户及生产设置。" % detail


func draw(ui):
	var g = ui.game
	var i = ui.plot
	var b = g.buildings[i]
	var tier = g.tiers[i]
	var bonus = g.worker_bonus(i)
	var row = g.category(i)
	var full = tier == g.UPGRADE_COST.size()
	var left = tier - 1 if full else tier
	var right = left + 1
	ui.draw_rect(Rect2(0, 0, 1600, 900), Color("071a20de"))
	ui.box(Rect2(242, top, 1116, footer + 200 - top), "193b3d", 20, "977e53", 2)
	ui.hut(315, top + 55, row, b)
	ui.txt(375, top + 41, 374, "%s   ·   %d 级" % [b, tier + 1], 30, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.txt(375, top + 79, 374, g.site_label(i), 18, ui.MUTE)
	var resident = "暂无住户" if b in g.HELPERS else "等待小妖入驻"
	var kind = g.worker_kind(i)
	if kind >= 0:
		ui.portrait(881, top + 55, kind, 28)
		resident = g.worker_label(i) + ("  ·  专长生效" if bonus else "") + ("  ·  士气 %+d" % g.morale_bonus(i) if g.morale_bonus(i) else "")
	ui.txt(927, top + 55, 270, resident, 20, JADE if bonus else ui.MUTE)
	ui.line(278, top + 107, 1322, top + 107, "47655e")
	ui.txt(297, top + 132, 170, "生产配方" if b in Recipes.BUILDINGS else "建筑功能", 18, ui.MUTE)
	ui.txt(493, top + 132, 360, "上一级  ·  2 级" if full else "当前  ·  %d 级" % (left + 1), 18, ui.MUTE)
	ui.txt(927, top + 132, 376, "当前  ·  已满级" if full else "升级后  ·  %d 级" % (right + 1), 18, JADE)
	var keys = Recipes.BUILDINGS.get(b, [b])
	var total = bonus + g.site_bonus(i) + g.morale_bonus(i)
	var extra = " + 1灵草" if g.extra_product(i) else ""
	for j in keys.size():
		var key = keys[j]
		var y = top + 176 + j * 48
		ui.box(Rect2(278, y - 22, 1044, 44), DARK, 7)
		ui.txt(297, y, 182, key + "  " + Recipes.stars(key) if key in Recipes.BOOK else key, 19, ui.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
		ui.txt(493, y, 365, effect(g, b, key, left, total) + extra, 18, ui.MUTE if full else ui.PAPER)
		ui.mid(865, y, 42, "→", 21, ui.GOLD)
		ui.txt(927, y, 376, effect(g, b, key, right, total) + extra, 18, JADE)
	var note = hint(g, i)
	if b == "简陋住房" and not full and g.waiting and not g.alert.besieged():
		note = "升级后接引 %d 只小妖，每只入村另加 1 点警戒。" % mini(g.waiting.size(), g.BEDS[tier + 1] - g.BEDS[tier])
	var modifiers = g.modifier_label(b, g.calendar())
	if modifiers:
		note = modifiers + "  ·  " + note
	ui.txt(280, footer + 29, 800, note, 17, ui.MUTE)
	if full:
		ui.txt(280, footer + 69, 750, "已达三级", 21, ui.GOLD)
	else:
		var cost = g.UPGRADE_COST[tier]
		var price = "升级消耗    " + g.material_label(cost)
		ui.txt(280, footer + 69, 330, price, 20, ui.GOLD)
		var enough = g.can_afford(cost)
		var stock = "现有    " + g.material_label(cost, g.stock)
		ui.txt(645, footer + 69, 435, stock, 18, ui.MUTE if enough else WARN)
	ui.line(278, footer + 99, 1322, footer + 99, "47655e")
	for action in buttons:
		var rect = buttons[action]
		var hover = rect.has_point(ui.pointer)
		var fill = "426860" if hover else "27484a"
		var ink = ui.PAPER
		var label = action
		if action == "升级":
			fill = "ffe1a1" if hover else ui.GOLD
			ink = ui.INK
			label = "升至 %d 级" % (tier + 2)
			if not g.alert.besieged():
				label += " · 警戒 +%d" % g.Alert.UPGRADES[tier]
		elif action == "拆除":
			fill = "794638" if hover else "4d3734"
			ink = WARN
		elif action in ["生产配方", "招募", "美酒招募"]:
			ink = JADE
		ui.box(rect, fill, 9, "52716b" if action != "拆除" else "96604a")
		ui.mid(rect.position.x, rect.get_center().y, rect.size.x, label, 19, ink)


func draw_demolition(ui):
	var g = ui.game
	var i = ui.plot
	var preview = g.demolition_preview(i)
	var parts = []
	for key in preview.refund:
		parts.append("%d %s" % [preview.refund[key], key])
	var refund = "返还  " + "  +  ".join(parts) if parts else "无可返还的材料"
	ui.draw_rect(Rect2(0, 0, 1600, 900), Color("071a20de"))
	ui.box(Rect2(442, 262, 716, 306), "193b3d", 20, "977e53", 2)
	ui.mid(460, 315, 680, "拆除 %d 级%s？" % [g.tiers[i] + 1, g.buildings[i]], 29, ui.GOLD, true)
	ui.mid(460, 368, 680, refund + "  ·  实际投入的 50%，逐项向下取整", 19, ui.PAPER)
	var detail = "清空本格及其设置。" if not g.site_name(i) else "保留%s，清除建筑及设置。" % g.site_name(i)
	if g.cards.guest_plot == i:
		detail += "帮工牌和出牌次数将退回。"
	elif g.slots[i] >= 0:
		detail += "%s 将回到手牌。" % g.YAO[g.kinds[g.slots[i]]]
	ui.mid(460, 424, 680, preview.error if preview.error else detail, 20, WARN if preview.error else ui.MUTE)
	ui.box(ui.CANCEL, "426860" if ui.CANCEL.has_point(ui.pointer) else "27484a")
	ui.mid(ui.CANCEL.position.x, ui.CANCEL.get_center().y, ui.CANCEL.size.x, "取消")
	ui.box(ui.CONFIRM, "354847" if preview.error else "a34d37")
	var label = "暂不可拆" if preview.error else "确认拆除"
	ui.mid(ui.CONFIRM.position.x, ui.CONFIRM.get_center().y, ui.CONFIRM.size.x, label, 20, ui.MUTE if preview.error else ui.PAPER)

extends RefCounted

const Recipes = preload("res://data/recipes.gd")
const GOLD = "efc67e"
const MUTE = "aecbc0"
const JADE = "8addbe"
const DARK = "112e32"
const CREAM = "fff1ce"

# 画按钮时登记同一个矩形用于命中测试，不保留界面节点引用。
var controls = {}
var industry_page = false
var food_page = false
var recipe_key = ""


func button(ui, rect, label, action, on = false):
	controls[action] = rect
	var hover = rect.has_point(ui.pointer)
	ui.box(
		rect,
		("ffe1a1" if hover else GOLD) if on else ("426860" if hover else "27484a"),
		8,
		GOLD if hover else "50746d"
	)
	ui.mid(
		rect.position.x + 4, rect.get_center().y, rect.size.x - 8, label, 17, DARK if on else CREAM
	)


func stepper(ui, x, y, value, setting, key):
	var label = str(value)
	if setting != "reserve" and value == 0:
		label = "不限"
	ui.mid(x + 88, y, 82, label, 21, JADE, true)
	for j in 4:
		var n = [-5, -1, 1, 5][j]
		button(ui, Rect2(x + [0, 45, 170, 215][j], y - 19, 41, 38), "%+d" % n, [setting, key, n])


func draw(ui):
	controls.clear()
	ui.draw_rect(Rect2(0, 0, 1600, 900), Color("071a20de"))
	ui.box(Rect2(207, 73, 1186, 754), "193b3d", 20, "977e53", 2)
	if ui.dialog == "inventory":
		inventory(ui)
	elif ui.dialog == "calendar":
		calendar(ui)
	elif ui.dialog == "upkeep":
		upkeep(ui)
	elif ui.dialog == "morale":
		morale_panel(ui)
	elif ui.dialog == "ingredients":
		ingredients(ui)
	else:
		workshop(ui)
	ui.line(248, 731, 1352, 731, "47655e")
	var hint = "每次结算推进一个月。Esc 或右键关闭。" if ui.dialog == "calendar" else "设置立即生效。Esc 或右键关闭。"
	ui.txt(254, 776, 720, hint, 17, MUTE)
	button(ui, Rect2(1138, 752, 205, 47), "完成", ["done"], true)


func calendar(ui):
	var g = ui.game
	var cal = g.calendar()
	var seasons = g.Seasons
	var tint = ui.SEASON_TONES[cal.season]
	ui.txt(257, 117, 720, "四季历   /   " + cal.date + " · " + cal.name, 30, tint, HORIZONTAL_ALIGNMENT_LEFT, true)
	button(ui, Rect2(1076, 94, 266, 44), "口粮与篝火  ›", ["upkeep"])
	for j in 2:
		var x = 248 + j * 562
		var report = cal.weather if j == 0 else cal.forecast
		if not report:
			ui.box(Rect2(x, 154, 542, 80), DARK, 10, GOLD)
			ui.mid(x, 179, 542, "最后一个月", 20, GOLD, true)
			ui.mid(x, 212, 542, "结算后可提交已达标的最终任务。", 17, CREAM)
			continue
		var color = ui.weather_color(report)
		var caption = "当前 · 含本月还剩 %d 个月" % cal.remaining
		if j:
			caption = "下季预报 · %s%s季" % ["明年" if report.season == 0 else "", seasons.NAMES[report.season]]
		if cal.final_left:
			caption = "下月天劫" if j else "本月天劫"
		else:
			caption += "  ·  发布时警戒 %d" % report.alert
			if report.tier:
				caption += "  ·  %d 级灾害" % report.tier
		ui.box(Rect2(x, 154, 542, 80), DARK, 10, color)
		ui.txt(x + 18, 177, 508, caption, 17, MUTE)
		ui.txt(x + 18, 211, 122, report.name, 23, color, HORIZONTAL_ALIGNMENT_LEFT, true)
		ui.txt(x + 155, 211, 372, report.effect, 20, CREAM)
	ui.txt(257, 260, 1090, "下表仅列季节基础变化。天气、地形和专长可叠加，正常开工每批至少产 1 份。", 18, MUTE)
	ui.txt(277, 302, 226, "建筑 / 月份", 19, GOLD)
	var names = seasons.OUTPUT.keys()
	for j in names.size() + 1:
		var y = 342 + j * 36
		ui.box(Rect2(248, y - 16, 1104, 32), DARK, 7)
		var name = names[j] if j < names.size() else "篝火热力 / 月"
		ui.txt(276, y, 226, name, 18, CREAM)
	for s in 4:
		var x = 501 + s * 211
		var tone = ui.SEASON_TONES[s]
		if s == cal.season:
			ui.box(Rect2(x, 282, 202, 332), "2b514e", 11, tone)
		ui.mid(x, 302, 202, "%s季   %d–%d 月" % [seasons.NAMES[s], 1 + 3 * s, 3 + 3 * s], 20, tone, true)
		for j in names.size():
			var change = seasons.bonus(names[j], s)
			var shade = JADE if change > 0 else ("ffac85" if change < 0 else MUTE)
			ui.mid(x, 342 + j * 36, 202, "%+d" % change if change else "—", 19, shade)
		ui.mid(x, 594, 202, "%d 点" % seasons.FUEL[s], 18, GOLD)
	if cal.final_left:
		ui.txt(258, 649, 1080, "天劫含本月还剩 %d 个月，共需 %d 份口粮和 %d 点热力维持篝火。" % [
			cal.final_left, g.kinds.size() * cal.final_left + 2, cal.final_fuel
		], 20, GOLD)
		ui.txt(258, 693, 1080, "首月采集建筑每批减 1，次月工坊也每批减 1，末月全村再多吃 2 份口粮。", 17, MUTE)
		return
	var months = cal.winter_months
	var period = "整个冬季" if cal.until_winter else "从本月到冬末"
	var fuel = "%d 点热力" % cal.winter_fuel if cal.winter_known else "约 %d 点热力（常规估算）" % cal.winter_fuel
	ui.txt(258, 649, 1080, "%s共 %d 个月，按当前 %d 只小妖计算，需 %d 份口粮和 %s维持篝火。" % [
		period, months, g.kinds.size(), g.kinds.size() * months + cal.winter_food_extra, fuel
	], 20, GOLD)
	var note = "已计入冬季天气。" if cal.winter_known else "入秋后按冬季预报更新热力。"
	ui.txt(258, 693, 1080, note + "1 木材供 1 热力，1 木炭供 3 热力。以上用量未扣除期间的生产。", 17, MUTE)



func inventory(ui):
	var g = ui.game
	var prod = g.production
	var simulation = g.simulate()
	ui.txt(257, 116, 405, "全村库存  /  生产管理", 31, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	button(ui, Rect2(1076, 94, 266, 44), "口粮与篝火  ›", ["upkeep"], true)
	button(ui, Rect2(650, 94, 130, 44), "常用物资", ["stock_tab", false], not industry_page and not food_page)
	button(ui, Rect2(790, 94, 137, 44), "产业与铜钱", ["stock_tab", true], industry_page and not food_page)
	button(ui, Rect2(937, 94, 128, 44), "食品产业", ["stock_food"], food_page)
	ui.txt(257, 156, 1090, "库存无上限。开工前达标即停，最后一批可超目标。口粮和篝火用木可动用保留量。", 19, MUTE)
	for col in [["物资", 257], ["当前库存", 407], ["预计结余", 565], ["最低保留量", 798], ["全村生产目标", 1135]]:
		ui.txt(col[1], 193, 195, col[0], 17, GOLD)
	var items = g.RESOURCES.slice(15) if food_page else (g.RESOURCES.slice(10, 15) if industry_page else g.RESOURCES.slice(0, 10))
	for j in items.size():
		var key = items[j]
		var y = 228 + 40 * j
		ui.box(Rect2(244, y - 19, 1112, 38), DARK, 9)
		ui.symbol(275, y, key)
		ui.txt(306, y, 90, key, 21, CREAM, HORIZONTAL_ALIGNMENT_LEFT, true)
		ui.mid(407, y, 87, g.stock[key], 20, CREAM)
		ui.mid(567, y, 87, simulation.stock[key], 20, JADE)
		if key == "铜钱":
			button(ui, Rect2(837, y - 18, 359, 36), "山下商路  ·  交易与建筑卡  ›", ["trade"])
			continue
		stepper(ui, 712, y, prod.reserve[key], "reserve", key)
		stepper(ui, 1060, y, prod.targets[key], "target", key)
	if industry_page and not food_page:
		ui.txt(257, 464, 1080, "产业用途", 21, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
		var notes = [
			"黏土   ·   在黏土滩或河谷建采泥场。窑场和石匠坊可用黏土烧陶。",
			"陶器   ·   可在山下商路卖出，遇到偏好陶器的商人每份多卖 1 文。",
			"木炭   ·   1 炭供 3 热力，篝火优先烧整份炭，余量用木材补足，缺木时再添炭。",
			"药品   ·   短缺时医馆自动用药，减轻下月减产。木炭和药品都会留足最低保留量。"
		]
		for j in notes.size():
			ui.txt(259, 514 + j * 45, 1080, notes[j], 18, CREAM)
	ui.txt(257, 707, 1090, "全村净变化    " + simulation.label, 19, JADE)


func upkeep(ui):
	var g = ui.game
	var prod = g.production
	var forecast = g.simulate()
	var n = forecast.needs
	var warn = "ff9979"
	ui.txt(257, 116, 650, "全村  /  口粮与篝火", 31, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	button(ui, Rect2(1100, 94, 242, 44), "全村库存  ›", ["inventory"])
	ui.txt(257, 162, 1090, "每只在岗和手牌小妖每回合吃 1 份，村口等候者不计。生产完成后按从左到右的顺序开饭。", 18, MUTE)
	for j in prod.FOODS.size():
		var key = prod.FOODS[j]
		var x = 248 + (j % 3) * 373
		var y = 190 + (j / 3) * 77
		var on = prod.edible[key]
		ui.box(Rect2(x, y, 355, 71), DARK, 10, "48796b" if on else "355555")
		ui.symbol(x + 31, y + 27, key)
		ui.txt(x + 58, y + 22, 130, key, 20, CREAM, HORIZONTAL_ALIGNMENT_LEFT, true)
		button(ui, Rect2(x + 202, y + 10, 134, 39), "允许食用" if on else "禁止食用", ["food", key], on)
		ui.txt(x + 58, y + 50, 138, "食用 %d · 余 %d" % [n.used.get(key, 0), forecast.stock[key]], 15, JADE if on else MUTE)
	button(ui, Rect2(249, 350, 208, 45), "优先留饭  ·  " + ("开" if prod.protect_meals else "关"), ["protect"], prod.protect_meals)
	ui.txt(480, 372, 865, "开启时，酿酒、磨粉及高级食品加工会为全村留足口粮，余粮不足时改试其他配方。", 18, CREAM)
	var cal = forecast.calendar
	ui.box(Rect2(248, 421, 1104, 122), DARK, 12)
	ui.txt(269, 453, 280, cal.date + "  ·  " + cal.name, 19, GOLD)
	var food = "口粮需 %d 份" % n.need
	var fire = "篝火需 %d 热力" % n.due
	if forecast.possible:
		food = "口粮  %d / %d 份" % [n.fed, n.need]
		fire = "篝火  %d / %d 热力" % [n.fuel, n.due]
	ui.txt(610, 453, 300, food, 20, warn if forecast.possible and n.fed < n.need else JADE)
	ui.txt(987, 453, 320, fire, 20, warn if forecast.possible and n.fuel < n.due else JADE)
	var rule = "%s  ·  1 木供 1 热力，1 炭供 3 热力。" % cal.weather.name
	if cal.weather.food:
		rule += "  每月额外消耗 %d 份口粮。" % cal.weather.food
	if cal.final_left:
		rule += "  天劫结束前共需 %d 热力。" % cal.final_fuel
	elif not cal.until_winter:
		rule += "  本月起还需 %d 热力过冬。" % cal.winter_fuel
	elif cal.winter_known:
		rule += "  冬季预报为%s，篝火共需 %d 热力。" % [cal.forecast.name, cal.winter_fuel]
	else:
		rule += "  距入冬 %d 个月。" % cal.until_winter
	if "伐木场" not in g.buildings:
		rule += "  没有伐木场时留出 3 木重建。"
	ui.txt(269, 486, 1055, rule, 17, MUTE)
	var consumption = "本月篝火消耗 %d 木材、%d 木炭" % [n.wood, n.coal]
	if n.shared:
		consumption += "   ·   食堂分餐 %d 份，节省 %d 熟食" % [n.shared, n.shared]
	if n.medicine:
		consumption += "   ·   医馆消耗 %d 药品，抵消 %d 点减产" % [n.medicine, n.relief]
	elif "医馆" in g.buildings:
		consumption += "   ·   医馆可用药不足" if n.next_penalty and forecast.possible else "   ·   医馆无需用药"
	ui.txt(269, 519, 1055, consumption, 17, GOLD)
	var now = "本回合每批 −%d" % prod.penalty if prod.penalty else "本回合正常生产"
	var upcoming = "下回合每批 −%d" % n.next_penalty if n.next_penalty else "下回合正常生产"
	if not forecast.possible:
		upcoming = "暂无产出，不推进回合、不消耗物资"
	ui.txt(258, 570, 1080, now + "    →    " + upcoming, 21, warn if n.next_penalty else JADE)
	ui.txt(258, 607, 1080, "缺口粮、缺燃料各使下回合工坊每批减产 1，最低产 1。补足后下一回合恢复。采集不受短缺直接影响，但受长期士气影响。", 18, CREAM)
	ui.txt(258, 646, 1080, "开工前库存低于下列数值时暂停对应建筑。0 表示不限，无稻田的村庄建议保持粮食不限。", 17, MUTE)
	ui.txt(258, 693, 245, "酿酒  ·  粮食低于", 19, GOLD)
	stepper(ui, 489, 693, prod.stop_below["粮食"], "threshold", "粮食")
	ui.txt(830, 693, 245, "工坊  ·  木材低于", 19, GOLD)
	stepper(ui, 1080, 693, prod.stop_below["木材"], "threshold", "木材")


func morale_panel(ui):
	var g = ui.game
	var forecast = g.simulate()
	var m = forecast.morale
	var state = g.morale
	ui.txt(257, 116, 610, "小妖士气  /  安居与民心", 31, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	button(ui, Rect2(1090, 94, 252, 44), "口粮与篝火  ›", ["upkeep"])
	var total = "任务 %d + 民心 %d = 通关 %d/%d" % [g.orders.completed.size(), state.points, g.victory_progress(), g.orders.goal]
	ui.txt(258, 157, 560, total, 20, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.txt(815, 157, 530, "民心积累 %d/%d  ·  本月 +%d" % [state.goodwill, state.threshold(), m.gain], 19, JADE, HORIZONTAL_ALIGNMENT_RIGHT)
	ui.txt(258, 190, 1085, "每个士气 ≥85 的在村种族每月贡献 1 民心；首次 8 点兑换通关进度 +1，此后门槛每次 +2。", 17, MUTE)
	for j in m.groups.size():
		var row = m.groups[j]
		var k = row.kind
		var y = 231 + j * 59
		var tone = JADE if row.next >= state.HIGH else ("ffac85" if row.next < state.LOW else CREAM)
		ui.box(Rect2(248, y - 23, 1104, 55), DARK, 8, tone if row.departing else "47655e")
		ui.portrait(275, y + 4, k, 19)
		ui.txt(303, y - 7, 134, g.YAO[k], 19, CREAM, HORIZONTAL_ALIGNMENT_LEFT, true)
		ui.txt(303, y + 14, 134, "%d 只" % row.count, 15, MUTE)
		ui.txt(438, y - 7, 148, "%d → %d" % [row.now, row.next], 24, tone, HORIZONTAL_ALIGNMENT_LEFT, true)
		ui.box(Rect2(440, y + 14, 125, 7), "294946", 3)
		if row.next:
			ui.box(Rect2(440, y + 14, 125 * row.next / 100.0, 7), tone, 3)
		var status = "离村 1 只" if row.departing else ("低落 %d/%d 月" % [row.streak, state.LEAVE_MONTHS] if row.next <= state.CRITICAL else ("民心 +1" if row.next >= state.HIGH else "目标 %d" % row.target))
		ui.txt(583, y - 7, 170, status if forecast.possible else "未结算", 18, tone)
		ui.txt(583, y + 14, 442, "饱腹%+d  温暖%+d  熟食+%d  住房+%d  专长+%d  天气%+d" % [row.food, row.warmth, row.cooked, row.housing, row.work, row.weather], 14, MUTE)
		ui.txt(1005, y - 7, 184, "%s %d/%d · +%d" % [row.favor, row.supplied, row.count, row.preference], 16, JADE if row.supplied else MUTE)
		if row.premium:
			ui.txt(1018, y + 14, 170, "高级偏好 %d 份" % row.premium, 14, JADE)
		if not g.locked():
			button(ui, Rect2(1191, y - 17, 145, 42), "已供应" if state.supply[k] else "供应偏好", ["favor", k], state.supply[k])
		else:
			ui.mid(1191, y + 4, 145, "本局已结束", 16, MUTE)
	if m.groups.is_empty():
		ui.mid(248, 400, 1104, "当前没有常驻小妖。", 24, MUTE)
	ui.txt(258, 707, 1088, "士气 ≥85 每批 +1；低于30 每批 −1；≤18 连续3月，1只该族离村。犒赏优先留足口粮、燃料及保留库存。", 17, MUTE)


func ingredients(ui):
	var g = ui.game
	var r = Recipes.BOOK[recipe_key]
	var pref = g.production.plans[ui.plot].preferred.get(recipe_key, [])
	ui.txt(257, 116, 790, g.buildings[ui.plot] + " / " + recipe_key + " · 原料优先级", 30, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	button(ui, Rect2(1100, 94, 242, 44), "返回生产配方", ["ingredient_back"])
	ui.txt(257, 162, 1090, "每组任选一种，各组同时满足；优先原料不足或受库存保留限制时自动切换，不混用组内不同原料。", 18, MUTE)
	ui.txt(257, 202, 1090, "固定原料：" + (Recipes.cost_label(Recipes.fixed_inputs(recipe_key, g.tiers[ui.plot])) if Recipes.fixed_inputs(recipe_key, g.tiers[ui.plot]) else "无"), 19, GOLD)
	for j in r.groups.size():
		var y = 252 + j * 170
		ui.txt(257, y, 500, "原料组 %d · 每组任选其一" % (j + 1), 22, CREAM, HORIZONTAL_ALIGNMENT_LEFT, true)
		var current = pref[j] if j < pref.size() else ""
		button(ui, Rect2(248, y + 27, 230, 75), "默认顺序", ["ingredient_pick", j, ""], not current)
		var k = 0
		for resource in r.groups[j]:
			var label = "%d %s · 库存 %d" % [r.groups[j][resource], resource, g.stock[resource]]
			button(ui, Rect2(490 + k * 285, y + 27, 270, 75), label, ["ingredient_pick", j, resource], current == resource)
			k += 1
	var step = g.simulate().details[ui.plot]
	var actual = Recipes.cost_label(step.cost) if step.key == recipe_key else "本回合未选择该配方"
	ui.txt(257, 650, 1080, "本月实际原料：" + actual, 22, JADE, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.txt(257, 694, 1080, "可在全村库存设置最低保留量。调整不会立即消耗物资或推进月份。", 18, MUTE)


func workshop(ui):
	var g = ui.game
	var i = ui.plot
	var row = g.category(i)
	var prod = g.production
	var plan = prod.plans[i]
	var simulation = g.simulate()
	var step = simulation.details[i]
	var bonus = g.worker_bonus(i)
	var mood = g.morale_bonus(i)
	var b = g.buildings[i]
	var staff = g.worker_label(i)
	ui.txt(
		257,
		127,
		555,
		"%s · %d 级   /   %s" % [b, g.tiers[i] + 1, g.site_label(i)],
		30,
		GOLD,
		HORIZONTAL_ALIGNMENT_LEFT,
		true
	)
	ui.txt(
		257,
		174,
		610,
		(
			"工位  "
			+ staff
			+ ("  ·  专长 +1" if bonus else "")
			+ ("  ·  士气 %+d" % mood if mood else "")
			+ "    |    "
			+ ("已暂停" if plan.paused else ("指定 " + plan.fixed if plan.fixed else "自动择优"))
		),
		18,
		MUTE
	)
	button(ui, Rect2(782, 111, 126, 51), "建筑管理", ["manage"])
	button(ui, Rect2(924, 111, 186, 51), "恢复生产" if plan.paused else "暂停生产", ["pause"], plan.paused)
	button(ui, Rect2(1126, 111, 214, 51), "移动建筑", ["move"])
	ui.box(Rect2(248, 195, 1104, 60), DARK, 10)
	var products = Recipes.products(Recipes.BUILDINGS[b])
	var selected = step.key if step.key else (plan.fixed if plan.fixed else plan.order[0])
	var product = Recipes.BOOK[selected].product
	ui.txt(270, 225, 510, "全村库存  ·  %s    %d → %d" % [product, g.stock[product], simulation.stock[product]], 19, JADE)
	var context = g.site_effect(i) if row == 0 else "采集建筑  →  工坊  →  口粮与篝火"
	var adjustment = g.output_bonus(b, simulation.calendar)
	var modifiers = g.modifier_label(b, simulation.calendar)
	if modifiers:
		context = modifiers + ("  ·  " + context if row == 0 else "")
	if row == 2 and simulation.calendar.weather.get("products", []):
		modifiers = simulation.calendar.weather.name + "  ·  仅木板、石砖、木桶 −1"
		context = modifiers
	if row > 0 and prod.penalty:
		context = (modifiers + "  ·  " if modifiers else "") + "本月另因短缺每批 −%d" % prod.penalty
	ui.txt(800, 225, 520, context, 18, MUTE)
	var tip = "每月按顺序选一条可用配方。点「指定」锁定，再点恢复自动。"
	if row == 2:
		tip += "同产品星级越高越省料。"
	ui.txt(255, 276, 1068, tip, 18, CREAM)
	var spacing = mini(46, (323 - (products.size() - 1) * 46) / plan.order.size())
	var height = spacing - 4
	for j in plan.order.size():
		var key = plan.order[j]
		var y = 296 + spacing / 2 + j * spacing
		var used = step.key == key
		ui.box(
			Rect2(248, y - spacing / 2 + 1, 1104, spacing - 2), "214f49" if used else DARK, 9, JADE if used else "345555"
		)
		ui.mid(249, y, 56, Recipes.stars(key) if Recipes.stars(key) else str(j + 1), 16, GOLD, true)
		ui.txt(305, y, 96, key, 19, CREAM, HORIZONTAL_ALIGNMENT_LEFT, true)
		var weather = Recipes.weather_bonus(key, simulation.calendar.weather)
		var cut = prod.penalty if row > 0 else 0
		var formula = Recipes.label(key, g.tiers[i], bonus + mood + g.site_bonus(i) + adjustment + weather - cut)
		if g.extra_product(i):
			formula += " + 1灵草"
		if Recipes.BOOK[key].has("groups"):
			var route = Recipes.cost_label(step.cost) + " → " + str(step.amount) + Recipes.BOOK[key].product if used else formula
			button(ui, Rect2(403, y - height / 2, 287, height), route + "  ›", ["ingredient_open", key])
		else:
			ui.txt(404, y, 288, formula, 17, CREAM)
		var state = step.reasons[key]
		if used:
			state = "本次 +%d" % step.amount + (" / 草+1" if step.extra else "")
		elif not state:
			state = step.status if step.status else "备用"
		ui.mid(695, y, 143, state, 17, JADE if used else MUTE)
		button(
			ui,
			Rect2(845, y - height / 2, 108, height),
			"已禁用" if key in plan.disabled else "已启用",
			["enable", key],
			key not in plan.disabled
		)
		button(
			ui,
			Rect2(967, y - height / 2, 125, height),
			"已指定" if plan.fixed == key else "指定",
			["pin", key],
			plan.fixed == key
		)
		if j > 0:
			button(ui, Rect2(1110, y - height / 2, 102, height), "上移", ["shift", key, -1])
		if j + 1 < plan.order.size():
			button(ui, Rect2(1225, y - height / 2, 102, height), "下移", ["shift", key, 1])
	for j in products.size():
		var item = products[j]
		var y = 646 - (products.size() - 1 - j) * 46
		ui.txt(256, y, 206, "本建筑目标 · " + item, 19, GOLD)
		stepper(ui, 469, y, plan.limits.get(item, 0), "limit", item)
		ui.txt(754, y, 330, "库存 %d → %d   ·   达标跳过该产品" % [g.stock[item], simulation.stock[item]], 16, MUTE)
	button(ui, Rect2(1108, 625, 225, 42), "全村库存", ["inventory"])
	ui.box(Rect2(248, 677, 1104, 43), DARK, 8)
	ui.txt(
		268,
		699,
		375,
		"本格    " + (step.key + " · " + product + " +%d" % step.amount if step.key else step.status),
		20,
		GOLD
	)
	ui.txt(650, 699, 675, "全村净变化    " + simulation.label, 20, JADE)


func click(ui, p):
	for action in controls:
		if controls[action].has_point(p):
			execute(ui, action)
			controls.clear()
			return


func execute(ui, action):
	var prod = ui.game.production
	var i = ui.plot
	match action[0]:
		"done":
			ui.dismiss()
		"inventory", "upkeep":
			ui.show_panel(action[0])
		"trade":
			ui.market.open(ui)
		"favor":
			if not ui.game.locked():
				ui.game.morale.supply[action[1]] = not ui.game.morale.supply[action[1]]
		"food":
			prod.edible[action[1]] = not prod.edible[action[1]]
		"protect":
			prod.protect_meals = not prod.protect_meals
		"threshold":
			prod.stop_below[action[1]] = maxi(0, prod.stop_below[action[1]] + action[2])
		"manage":
			ui.manage(i)
		"move":
			ui.start_move(i)
		"enable":
			prod.toggle(i, action[1])
		"pin":
			prod.pin(i, action[1])
		"pause":
			prod.plans[i].paused = not prod.plans[i].paused
		"shift":
			prod.shift(i, action[1], action[2])
		"limit":
			var limits = prod.plans[i].limits
			limits[action[1]] = maxi(0, limits.get(action[1], 0) + action[2])
		"stock_tab":
			industry_page = action[1]
			food_page = false
		"stock_food":
			food_page = true
			industry_page = false
		"ingredient_open":
			recipe_key = action[1]
			ui.show_panel("ingredients", i)
		"ingredient_back":
			ui.show_panel("production", i)
		"ingredient_pick":
			var pref = prod.plans[i].preferred.get(recipe_key, [])
			while pref.size() <= action[1]:
				pref.append("")
			pref[action[1]] = action[2]
			prod.plans[i].preferred[recipe_key] = pref
		"reserve", "target":
			var settings = prod.reserve if action[0] == "reserve" else prod.targets
			settings[action[1]] = maxi(0, settings[action[1]] + action[2])

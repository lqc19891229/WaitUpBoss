extends "res://ui/art.gd"

const CALENDAR = Rect2(32, 112, 1536, 40)
const BOARD_TOP = 193
const GRID_COLS = 8
const GRID_LEFT = 32
const GRID_STEP = 146
const BUILDING_TOP = 363
const HAND = Rect2(32, 748, 1536, 138)
const Profile = preload("res://game/king_profile.gd")
const END_TURN = Rect2(1232, 610, 310, 65)
const STOCK_BAR = Rect2(280, 3, 1095, 100)
const DRILL = Rect2(1380, 65, 91, 32)
const RESET = Rect2(1479, 65, 91, 32)
const CONFIRM = Rect2(810, 479, 154, 52)
const CANCEL = Rect2(636, 479, 154, 52)
const BACK = Rect2(681, 587, 238, 47)
const PAY = Rect2(570, 500, 460, 52)
const PAGE_LEFT = Rect2(1300, 692, 64, 48)
const PAGE_RIGHT = Rect2(1465, 692, 64, 48)
const PAGE_SIZE = 8
const INVENTORY = Rect2(36, 65, 108, 32)
const FOOD_ENTRY = Rect2(1000, 327, 190, 31)
const MORALE_ENTRY = Rect2(1232, 563, 310, 39)
var monthly = preload("res://ui/monthly_hand.gd").new()
var catalog = preload("res://ui/catalog.gd").new()
var market = preload("res://ui/trade_panel.gd").new()
var arena = preload("res://ui/battle_panel.gd").new()
var watch = preload("res://ui/alert_panel.gd").new()
var management = preload("res://ui/management.gd").new()
var panel = preload("res://ui/production_panel.gd").new()
var moving = -1
var pending = Callable()
var warning = ""
var spend_return = ""

var orders_panel = preload("res://ui/orders_panel.gd").new()
var profile = Profile.new(Profile.SAVE_PATH)
var game = Village.new(null, true, profile)
var selected = -1
var pressed = -1
var origin = Vector2.ZERO
var pointer = Vector2(-100, -100)
var dragging = false
var page = 0
var dialog = ""
var plot = -1
var choices = []
var fruit_first = false
var with_wine = false
var flash = 0.0


func _ready():
	setup_fonts()
	queue_redraw()


func _process(delta):
	if dialog == "battle" and arena.update(delta):
		queue_redraw()
	if flash > 0.0:
		flash = maxf(0, flash - delta)
		queue_redraw()


func row_summary(row):
	return Rect2(1210, 488, 354, 67) if row == 1 else Rect2()


func tile(i):
	if not game.card_mode:
		return Rect2(32 + i % 9 * 130, BOARD_TOP + i / 9 * 157, 122, 148)
	if i < game.cards.SITE_COUNT:
		return Rect2(GRID_LEFT + i * GRID_STEP, BOARD_TOP, 138, 128)
	var position_id = i - game.cards.SITE_COUNT
	return Rect2(GRID_LEFT + position_id % GRID_COLS * GRID_STEP, BUILDING_TOP + position_id / GRID_COLS * 157, 138, 148)


func job_rect(i):
	var r = tile(i)
	return Rect2(r.position + Vector2(5, 5), Vector2(r.size.x - 10, 30))


func card(i):
	var pos = i % PAGE_SIZE
	var x = 954 + (pos % 4) * 152
	if game.hand.size() - (i / PAGE_SIZE) * PAGE_SIZE > 4:
		return Rect2(x, 757 + (pos / 4) * 63, 145, 57)
	return Rect2(x, 757, 145, 120)


func visible_cards():
	page = clampi(page, 0, maxi(0, game.hand.size() - 1) / PAGE_SIZE)
	return range(page * PAGE_SIZE, mini(game.hand.size(), (page + 1) * PAGE_SIZE))


func choice_rect(index):
	if dialog == "manage":
		return management.buttons[choices[index]]
	if dialog == "build":
		return catalog.card(index)
	return Rect2(800 - choices.size() * 115 + index * 230 + 7, 298, 216, 175)


func show_panel(kind, i = -1):
	dismiss()
	dialog = kind
	plot = i
	panel.controls.clear()
	panel.industry_page = false
	panel.food_page = false


func start_move(i):
	dismiss()
	moving = i


func spend(cost, operation):
	var previous = dialog if dialog == "orders" else ""
	warning = game.production.protected_spend(game.stock, cost)
	if warning:
		pending = operation
		spend_return = previous
		dialog = "spend"
		return
	operation.call()
	show_panel(previous)



func dismiss():
	moving = -1
	pending = Callable()
	warning = ""
	spend_return = ""
	dialog = ""
	choices = []
	plot = -1
	clear_selection()


func unit_at(p):
	for i in visible_cards():
		if card(i).has_point(p):
			return game.hand[i]
	for i in game.slots.size():
		if job_rect(i).has_point(p) and game.slots[i] >= 0:
			return game.slots[i]
	return -1


func _input(event):
	if dialog == "battle":
		battle_input(event)
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		dismiss()
	if event is InputEventMouseMotion:
		pointer = event.position
		if (pressed >= 0 or monthly.pressed >= 0) and origin.distance_to(pointer) > 8:
			dragging = true
		queue_redraw()
	if event is InputEventMouseButton:
		pointer = event.position
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			var free = not dialog and moving < 0 and not game.locked()
			if free and game.cards.has_building() and monthly.rect(game.cards.BUILDING).has_point(pointer):
				game.cards.refund(game)
			elif free and monthly.selected < 0 and monthly.pressed < 0:
				if game.card_mode:
					for slot in game.cards.SITE_COUNT:
						if tile(slot).has_point(pointer):
							game.cards.return_source(game, slot)
				for i in game.BOARD_SIZE:
					if game.slots[i] >= 0 and tile(i).has_point(pointer):
						game.move_unit(game.slots[i], -1)
						break
			dismiss()
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				origin = pointer
				if not dialog and moving < 0 and not game.locked():
					monthly.pressed = monthly.at(game, pointer)
					if monthly.selected < 0:
						pressed = unit_at(pointer)
			else:
				if dragging and monthly.pressed >= 0:
					monthly.play_at(self, monthly.pressed, pointer)
				elif dragging:
					drop(pressed, pointer)
				elif origin.distance_to(pointer) < 9:
					click(pointer)
				pressed = -1
				monthly.pressed = -1
				dragging = false
				queue_redraw()


func battle_input(event):
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		dismiss()
	if event is InputEventMouseMotion:
		pointer = event.position
		if pressed >= 0 and origin.distance_to(pointer) > 8:
			dragging = true
	if event is InputEventMouseButton:
		pointer = event.position
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			arena.remove(pointer)
			clear_selection()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				origin = pointer
				pressed = arena.unit_at(pointer)
			else:
				if dragging:
					arena.drop(pressed, pointer)
				elif origin.distance_to(pointer) < 9:
					click(pointer)
				clear_selection()
	queue_redraw()


func clear_selection():
	monthly.clear()
	selected = -1
	pressed = -1
	dragging = false
	queue_redraw()


func drop(id, p):
	for i in game.slots.size():
		if tile(i).has_point(p):
			game.move_unit(id, i)
			break
	if HAND.has_point(p):
		game.move_unit(id, -1)
	clear_selection()


func craft(b):
	var reason = game.cards.craft_error(game, b)
	if reason:
		game.message = reason
		dismiss()
		return
	spend(game.build_cost(b), game.cards.craft.bind(game, b))


func open_build(i, section = 0):
	show_panel("build", i)
	catalog.tab(self, section)


func manage(i):
	show_panel("manage", i)
	choices = management.layout(game, i)


func pick(index):
	var action = choices[index]
	match dialog:
		"build":
			if game.buildings[plot] == action:
				return
			if game.Buildings.is_random(action) and game.cards.random_count(action) <= 0:
				if game.trade.available_card(action):
					market.open(self, plot, action)
				else:
					catalog.open(self, plot, action)
				return
			if game.card_mode and not game.buildings[plot]:
				craft(action)
			else:
				spend(game.build_cost(action), game.build.bind(plot, action))
			return
		"manage":
			match action:
				"改建":
					open_build(plot)
					return
				"更换资源":
					if game.cards.source_for(game, game.buildings[plot]) < 0:
						game.message = "未找到可替换的资源点。请先在资源区放入另一张兼容的资源牌。"
						dismiss()
						return
					show_panel("source", plot)
					return
				"移动建筑":
					start_move(plot)
					return
				"拆除":
					show_panel("demolish", plot)
					return
				"生产配方":
					show_panel("production", plot)
					return
				"升级":
					spend(Village.UPGRADE_COST[game.tiers[plot]], game.upgrade.bind(plot))
					return
			if action in ["招募", "美酒招募"]:
				with_wine = action == "美酒招募"
				choices = game.offer(plot, with_wine)
				if choices:
					fruit_first = false
					dialog = "recruit"
					return
		"recruit":
			spend(
				game.payment(fruit_first, with_wine),
				finish_recruit.bind(plot, action, fruit_first, with_wine)
			)
			return
	dismiss()


func finish_recruit(i, kind, priority, wine):
	if game.recruit(i, kind, priority, wine):
		page = (game.hand.size() - 1) / PAGE_SIZE


func restart_game():
	arena.battle = null
	game = Village.new(null, true, profile)
	flash = 0
	page = 0
	dismiss()


func finish_month():
	flash = 0.65 if game.end_turn() else 0.0
	clear_selection()
	if game.lost():
		show_panel("defeat")


func click(p):
	if dialog == "source":
		for slot in game.cards.SITE_COUNT:
			if tile(slot).has_point(p):
				if game.cards.change_source(game, plot, slot):
					dismiss()
				return
		dismiss()
		return
	if dialog == "growth":
		if orders_panel.CLOSE.has_point(p):
			dismiss()
		return
	if dialog == "orders":
		orders_panel.click(self, p)
		return
	if dialog == "switch_order":
		if CONFIRM.has_point(p):
			game.orders.accept(game, plot)
			show_panel("orders")
		elif CANCEL.has_point(p):
			show_panel("orders")
		return
	if dialog in ["build", "catalog"]:
		catalog.click(self, p)
		queue_redraw()
		return
	if dialog == "trade":
		market.click(self, p)
		return
	if dialog == "battle":
		arena.click(self, p)
		return
	if dialog == "alert":
		watch.click(self, p)
		return
	if dialog in ["last_month", "defeat"]:
		if CANCEL.has_point(p):
			dismiss()
		elif CONFIRM.has_point(p):
			if dialog == "defeat":
				restart_game()
			else:
				dismiss()
				finish_month()
		return
	if dialog == "spend":
		var previous = spend_return
		if CONFIRM.has_point(p):
			pending.call()
			show_panel(previous)
		elif CANCEL.has_point(p):
			show_panel(previous)
		return
	if dialog in ["production", "inventory", "upkeep", "calendar", "morale", "ingredients"]:
		panel.click(self, p)
		return
	if dialog == "demolish":
		if CANCEL.has_point(p):
			manage(plot)
		elif CONFIRM.has_point(p) and game.demolish(plot):
			dismiss()
		return
	if moving >= 0:
		for i in game.buildings.size():
			if tile(i).has_point(p):
				if moving == i or game.move_building(moving, i):
					moving = -1
					flash = 0.0
				return
		dismiss()
		return
	if dialog == "reset":
		if CONFIRM.has_point(p):
			restart_game()
		elif CANCEL.has_point(p):
			dismiss()
		return
	if dialog:
		if dialog != "manage" and BACK.has_point(p):
			dismiss()
		elif dialog == "recruit" and PAY.has_point(p):
			fruit_first = not fruit_first
		else:
			for j in choices.size():
				if choice_rect(j).has_point(p):
					pick(j)
					break
		return
	if RESET.has_point(p) or (game.finished() and END_TURN.has_point(p)):
		clear_selection()
		dialog = "reset"
		return
	if game.card_mode and FOOD_ENTRY.has_point(p):
		show_panel("inventory")
		panel.food_page = true
		return
	if game.card_mode and MORALE_ENTRY.has_point(p):
		show_panel("morale")
		return
	if orders_panel.click(self, p) or game.locked():
		return
	if game.card_mode and not game.cards.has_building() and monthly.rect(game.cards.BUILDING).has_point(p):
		var free = game.buildings.find("", game.cards.SITE_COUNT)
		if game.cards.random_total() > 0 and free >= 0:
			open_build(free, 1)
		else:
			catalog.open(self)
		return
	var index = monthly.at(game, p)
	if index >= 0:
		monthly.select_card(self, index)
		return
	if monthly.selected >= 0:
		monthly.play_at(self, monthly.selected, p)
		return
	if DRILL.has_point(p):
		arena.open(game.kinds)
		show_panel("battle")
		return
	if watch.BADGE.has_point(p):
		show_panel("alert")
		return
	if CALENDAR.has_point(p):
		show_panel("calendar")
		return
	if row_summary(1).has_point(p):
		show_panel("upkeep")
		return
	if market.ENTRY.has_point(p):
		market.open(self)
		return
	if catalog.ENTRY.has_point(p):
		catalog.open(self)
		return
	if INVENTORY.has_point(p) or STOCK_BAR.has_point(p):
		show_panel("inventory")
		panel.industry_page = STOCK_BAR.has_point(p) and p.y >= 71 and p.x < 1195
		return
	if END_TURN.has_point(p):
		if game.alert.left(game.turns) == 1:
			var preview = game.simulate()
			if preview.possible and not game.final_ready(preview):
				show_panel("last_month")
				return
		finish_month()
		return
	if game.hand.size() > PAGE_SIZE and (PAGE_LEFT.has_point(p) or PAGE_RIGHT.has_point(p)):
		page += -1 if PAGE_LEFT.has_point(p) else 1
		page = clampi(page, 0, (game.hand.size() - 1) / PAGE_SIZE)
		selected = -1
		return
	for i in game.slots.size():
		var r = tile(i)
		if r.has_point(p):
			if game.card_mode and i < game.cards.SITE_COUNT:
				clear_selection()
				var linked = game.cards.links[i]
				if linked >= 0:
					manage(linked)
				elif game.site_name(i):
					game.message = "可建%s；右键收回空闲资源牌，保留剩余储量。" % "、".join(game.site(i).options)
				else:
					game.message = "先从下方本局资源牌中选一张，放进此格。"
			elif not game.buildings[i]:
				if selected >= 0:
					game.message = "空地没有岗位，请先合成并放置建筑。"
					clear_selection()
				elif game.cards.has_building():
					monthly.play_at(self, game.cards.BUILDING, p)
				else:
					open_build(i)
			elif selected >= 0 and selected != game.slots[i]:
				drop(selected, p)
			elif game.card_mode and job_rect(i).has_point(p) and game.worker_kind(i) < 0:
				game.message = "选择下方小妖牌，再点这个岗位。也可以把小妖拖到岗位栏。"
			elif not job_rect(i).has_point(p) or game.slots[i] < 0:
				manage(i)
			elif game.slots[i] >= 0:
				selected = game.slots[i] if selected < 0 else -1
			else:
				game.message = "请先选中一张小妖牌，再点这座空房。"
			return
	var id = unit_at(p)
	if id >= 0:
		selected = id if selected != id else -1
	elif selected >= 0 and HAND.has_point(p):
		drop(selected, p)
	else:
		selected = -1


func hovered(r):
	return not dialog and r.has_point(pointer)


func weather_color(report):
	if report.adverse:
		return "ffad87"
	return MUTE if report.name == "普通天气" else "90e0bc"


func draw_calendar(cal):
	var y = CALENDAR.get_center().y
	var tone = SEASON_TONES[cal.season]
	box(CALENDAR, "345653" if hovered(CALENDAR) else "18383b", 10, tone)
	txt(47, y, 152, cal.date, 20, PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	for season in 4:
		var x = 206 + season * 89
		var active = season == cal.season
		var color = SEASON_TONES[season] if active else MUTE
		mid(x, y, 28, Village.Seasons.NAMES[season], 20, color, active)
		for j in 3:
			var month = 1 + season * 3 + j
			var cx = x + 35 + 17 * j
			if month == cal.month:
				dot(cx, y, 8, tone)
				dot(cx, y, 4, INK)
			else:
				dot(cx, y, 5, SEASON_TONES[season] if month < cal.month else "476366")
	for j in 2:
		var report = cal.weather if j == 0 else cal.forecast
		var x = 562 + j * 343
		line(x, y - 11, x, y + 11, "56736d")
		if j == 1 and game.locked():
			var end = "天劫已结束" if game.lost() else "任务达成  ·  点击提交"
			mid(x + 8, y, 328, "大王归来" if game.won() else end, 18, GOLD, true)
			continue
		if not report:
			mid(x + 8, y, 328, "最后一月  ·  抓紧完成任务", 18, GOLD, true)
			continue
		var color = weather_color(report)
		var label = "下月" if cal.final_left else "下季"
		mid(x + 6, y, 57, "当前" if j == 0 else label, 17, MUTE)
		mid(x + 64, y, 90, report.name, 19, color, true)
		mid(x + 157, y, 177, report.effect, 17, PAPER)
	line(1248, y - 11, 1248, y + 11, "56736d")
	var countdown = "距入冬 %d 个月" % cal.until_winter
	if game.locked():
		countdown = "本局结束" if game.finished() else "结算结束"
	elif cal.final_left:
		countdown = "天劫剩余 %d 个月" % cal.final_left
	elif not cal.until_winter:
		countdown = "余冬需 %d 热力" % cal.winter_fuel
	elif cal.until_winter == 1:
		countdown = "下月入冬 · %d 热力" % cal.winter_fuel
	mid(1244, y, 176, countdown, 17, GOLD if cal.until_winter == 1 else PAPER)
	mid(1422, y, 134, "四季历  ›", 18, tone, true)


func _draw():
	if dialog == "battle":
		arena.draw(self)
		return
	var preview = game.simulate()
	season_index = preview.calendar.season
	draw_rect(Rect2(0, 0, 1600, 900), Color(SEASON_BG[season_index]))
	box(Rect2(0, 0, 1600, 106), "18373a", 0)
	line(0, 105, 1600, 105, "44615a")
	txt(35, 35, 275, "大王，等我！", 37, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	box(INVENTORY, "43655a" if hovered(INVENTORY) else "244b49", 7, "537a6a")
	mid(36, 81, 108, "全村库存  ›", 16, PAPER)
	box(catalog.ENTRY, "43655a" if hovered(catalog.ENTRY) else "244b49", 7, "537a6a")
	mid(151, 81, 111, "建筑图鉴  ›", 16, GOLD)
	draw_calendar(preview.calendar)
	for k in 15:
		var key = Village.RESOURCES[k]
		var x = 280 + (k % 5) * 183
		var y = 19 + (k / 5) * 34
		box(Rect2(x, y - 15, 177, 31), "102c30", 7, "385753")
		symbol(x + 22, y, key)
		txt(x + 44, y, 44, key, 18, MUTE)
		txt(x + 82, y, 50, game.stock[key], 20, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, true)
		var change = preview.delta[key]
		if change and not game.locked():
			var tint = "90e0bc" if change > 0 else "ffb187"
			mid(x + 132, y, 45, "%+d" % change, 17, tint)
	market.badge(self)
	var pop = game.kinds.size()
	var beds = game.pop_limit()
	var waiting = "  ·  等候 %d" % game.waiting.size() if game.waiting else ""
	mid(1380, 46, 194, "人口 %d / %d" % [pop, beds] + waiting, 17, GOLD if pop >= beds else PAPER)
	mid(1380, 20, 194, "第 %d 回合" % (game.turns + int(not game.locked())), 18, MUTE)
	if not game.locked():
		box(DRILL, "64523b" if hovered(DRILL) else "433c31", 10, GOLD)
		mid(DRILL.position.x, 81, DRILL.size.x, "演武场", 17, GOLD, true)
	box(RESET, "426059" if hovered(RESET) else "1e4042", 10, "62817a")
	mid(RESET.position.x, 81, RESET.size.x, "重新开始", 16)
	draw_grid(preview)
	draw_orders(preview)
	draw_hand()
	monthly.draw(self)
	if dragging and pressed >= 0:
		portrait(pointer.x, pointer.y, game.kinds[pressed], 34)
	if dialog in ["build", "catalog"]:
		catalog.draw(self)
	elif dialog == "trade":
		market.draw(self)
	elif dialog == "alert":
		watch.draw(self)
	elif dialog in ["last_month", "defeat"]:
		draw_calamity(preview)
	elif dialog in ["production", "inventory", "upkeep", "calendar", "morale", "ingredients"]:
		panel.draw(self)
	elif dialog == "manage":
		management.draw(self)
	elif dialog == "demolish":
		management.draw_demolition(self)
	elif dialog == "growth":
		orders_panel.draw_growth(self)
	elif dialog == "orders":
		orders_panel.draw_cards(self)
	elif dialog in ["spend", "switch_order"]:
		draw_rect(Rect2(0, 0, 1600, 900), Color("091c22cc"))
		box(Rect2(468, 325, 664, 250), "214244", 20, GOLD)
		var switching = dialog == "switch_order"
		mid(486, 378, 628, "改接另一道任务？" if switching else "使用保留的物资？", 30, GOLD, true)
		mid(486, 432, 628, "本轮累计产量和连续月份将清零，已完成的任务不受影响。" if switching else warning, 20)
		box(CANCEL, "34585b" if CANCEL.has_point(pointer) else INK)
		box(CONFIRM, PAPER if CONFIRM.has_point(pointer) else GOLD)
		mid(636, 505, 154, "取消")
		mid(810, 505, 154, "确认改接" if switching else "继续使用", 20, INK)
	elif dialog and dialog not in ["reset", "source"]:
		draw_dialog()
	if dialog == "reset":
		draw_rect(Rect2(0, 0, 1600, 900), Color("091c22cc"))
		box(Rect2(542, 325, 516, 250), "214244", 20, GOLD)
		mid(555, 380, 490, "重新生成地图？", 32, GOLD, true)
		mid(555, 430, 490, "清空本局进度并生成新地图，保留大王能力。", 20)
		box(CANCEL, "34585b" if CANCEL.has_point(pointer) else INK)
		box(CONFIRM, PAPER if CONFIRM.has_point(pointer) else GOLD)
		mid(636, 505, 154, "继续游戏")
		mid(810, 505, 154, "重新开始", 20, INK)


func draw_source(i, preview):
	var r = tile(i)
	var x = r.position.x
	var y = r.position.y
	var land = game.site_name(i)
	var linked = game.cards.links[i]
	var picking = dialog == "source"
	var valid = picking and game.cards.available(game, i, game.buildings[plot])
	var focus = hovered(r) or (linked >= 0 and hovered(tile(linked))) or (valid and r.has_point(pointer))
	var tone = GOLD if game.site_bonus(i) else GREEN
	if picking:
		tone = GOLD if valid else "486460"
	box(r, "30594a" if valid or focus else ("204139" if land else "162f30"), 12, PAPER if focus else tone, 3 if valid or focus else 1)
	box(Rect2(x + 7, y + 7, 34, 21), tone, 5)
	mid(x + 7, y + 17, 34, "资%d" % (i + 1), 13, INK, true)
	if land:
		draw_set_transform(Vector2(x + 69, y + 38), 0, Vector2(0.78, 0.78))
		landscape_icon(0, 0, land)
		draw_set_transform(Vector2.ZERO)
		mid(x + 3, y + 65, 132, land, 18, PAPER, true)
		var c = game.cards.source_card(i)
		var depleted = preview.resource_usage.get(i, 0) >= c.remaining
		var ink = "ffb697" if depleted else tone
		mid(x + 3, y + 83, 132, "%d/%d%s" % [c.remaining, c.capacity, " · 将耗尽" if depleted else ""], 14, ink)
		box(Rect2(x + 9, y + 94, 120, 4), INK, 2)
		box(Rect2(x + 9, y + 94, 120.0 * c.remaining / c.capacity, 4), ink, 2)
	else:
		dot(x + 69, y + 53, 23, INK)
		mid(x + 45, y + 53, 48, "＋", 26, GREEN)
		mid(x + 3, y + 84, 132, "空闲资源格", 15, MUTE)
	var status = "放入资源牌" if not land else " / ".join(game.site(i).options)
	if linked >= 0:
		status = "→ %02d %s" % [linked - game.cards.SITE_COUNT + 1, game.buildings[linked]]
	if valid:
		status = "改用此处"
	box(Rect2(x + 5, y + 102, 128, 21), GOLD if valid else INK, 5)
	mid(x + 7, y + 112, 124, status, 13, INK if valid else PAPER)


func draw_grid(preview):
	var worker = pressed if dragging else selected
	var start = game.cards.SITE_COUNT if game.card_mode else 0
	if game.card_mode:
		var used = start - game.cards.sources.count(-1)
		txt(34, 173, 220, "资源区   %d / %d" % [used, start], 22, GREEN, HORIZONTAL_ALIGNMENT_LEFT, true)
		txt(270, 173, 920, "更换资源 · 点击高亮资源点" if dialog == "source" else "选择下方资源牌，放入空闲格；每处资源供一座采集建筑使用", 17, MUTE, HORIZONTAL_ALIGNMENT_RIGHT)
		txt(34, 343, 260, "建筑区   %d / %d" % [game.BOARD_SIZE - game.buildings.count(""), game.BUILDING_COUNT], 22, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
		txt(300, 343, 682, "采集、民生、加工共用空格  ·  先采集，再按格号加工", 16, MUTE, HORIZONTAL_ALIGNMENT_RIGHT)
		box(FOOD_ENTRY, "345c54" if hovered(FOOD_ENTRY) else "213e3e", 7, "54776a")
		mid(FOOD_ENTRY.position.x, FOOD_ENTRY.get_center().y, FOOD_ENTRY.size.x, "食品库存  ›", 17, GOLD, true)
		for slot in start:
			draw_source(slot, preview)
	for i in range(start, game.BOARD_SIZE):
		var r = tile(i)
		var x = r.position.x
		var y = r.position.y
		var b = game.buildings[i]
		var number = i - start + 1
		var hover = hovered(r)
		var ready = moving >= 0 and not game.move_error(moving, i)
		if not b:
			var paid = game.cards.has_building() and game.cards.can_place(game, game.cards.hand[game.cards.BUILDING].name, i)
			var edge = GOLD if ready or paid or hover else "54706a"
			box(r, "294946" if hover else "162f32", 12, edge, 2 if ready or paid else 1)
			txt(x + 12, y + 19, 98, "%02d" % number, 16, edge, HORIZONTAL_ALIGNMENT_LEFT, true)
			dot(x + r.size.x / 2, y + 61, 22, INK)
			line(x + r.size.x / 2 - 11, y + 61, x + r.size.x / 2 + 11, y + 61, edge, 3)
			line(x + r.size.x / 2, y + 50, x + r.size.x / 2, y + 72, edge, 3)
			var label = "移到这里" if ready else "合成建筑"
			if paid:
				label = "放置" + game.cards.hand[game.cards.BUILDING].name
			mid(x + 5, y + 107, r.size.x - 10, label, 17, GOLD if paid or ready else MUTE)
			continue
		var row = game.category(i)
		var tone = TONES[row]
		var slot = game.cards.links.find(i)
		var paired = slot >= 0 and hovered(tile(slot))
		var border = GOLD if hover or ready or moving == i or paired else tone
		var glow = flash > 0 and i in game.active
		box(r, "43634e" if glow else ("315653" if hover else "214446"), 12, border, 2)
		var job = job_rect(i)
		var highlight = worker >= 0 and game.slots[i] != worker
		box(job, "395951" if highlight else INK, 7, GOLD if highlight else "476960")
		if game.worker_kind(i) >= 0:
			portrait(x + 21, y + 20, game.worker_kind(i), 12)
			mid(x + 36, y + 20, r.size.x - 44, game.worker_label(i), 15, GOLD if game.worker_bonus(i) else PAPER)
		else:
			mid(x + 6, y + 20, r.size.x - 12, "＋ 指派小妖" if row != 1 else "＋ 可派助手", 16, GOLD if highlight else MUTE)
		hut(x + r.size.x / 2, y + 66, row, b)
		mid(x + 3, y + 49, 27, "%02d" % number, 14, MUTE)
		if slot >= 0:
			box(Rect2(x + r.size.x - 35, y + 40, 31, 21), GREEN, 5)
			mid(x + r.size.x - 35, y + 50, 31, "资%d" % (slot + 1), 13, INK, true)
		elif game.card_mode and row == 0:
			box(Rect2(x + r.size.x - 48, y + 40, 44, 21), "9b5742", 5)
			mid(x + r.size.x - 48, y + 50, 44, "缺资源", 12, PAPER, true)
		mid(x + 4, y + 102, r.size.x - 8, "%s · %d级" % [b, game.tiers[i] + 1], 16, PAPER, true)
		var result = game.describe(b, game.tiers[i], game.worker_bonus(i))
		if i in preview.details:
			var step = preview.details[i]
			result = step.status
			if step.key:
				result = "%s +%d" % [Village.Recipes.BOOK[step.key].product, step.amount]
				if step.extra:
					result += "  " + step.extra + "+1"
		box(Rect2(x + 5, y + 116, r.size.x - 10, 26), INK, 7)
		mid(x + 6, y + 129, r.size.x - 12, result + "  ›", 15, tone)
	var n = preview.needs
	var pos = row_summary(1).position
	box(row_summary(1), "304c48" if hovered(row_summary(1)) else "19383c", 12, "71897a")
	mid(pos.x, pos.y + 16, 354, "口粮与篝火  ›", 17, GOLD, true)
	symbol(pos.x + 35, pos.y + 44, "熟食")
	mid(pos.x + 59, pos.y + 44, 105, "%d / %d" % [n.fed, n.need], 18, PAPER if n.fed == n.need else "ffae86")
	symbol(pos.x + 202, pos.y + 44, "木炭")
	mid(pos.x + 226, pos.y + 44, 105, "%d / %d" % [n.fuel, n.due], 18, PAPER if n.fuel == n.due else "ffae86")
	if game.card_mode:
		var score = game.morale.average(game)
		var tint = "ffac85" if score < game.Morale.LOW else (GREEN if score >= game.Morale.HIGH else GOLD)
		box(MORALE_ENTRY, "345c54" if hovered(MORALE_ENTRY) else "213e3e", 9, tint)
		mid(MORALE_ENTRY.position.x, MORALE_ENTRY.get_center().y, MORALE_ENTRY.size.x, "小妖士气 %d  ›" % score, 18, tint, true)


func draw_calamity(preview):
	var lost = game.lost()
	draw_rect(Rect2(0, 0, 1600, 900), Color("091c22de"))
	box(Rect2(467, 282, 666, 305), "402e32", 20, "ef9479", 2)
	mid(480, 340, 640, "妖村覆灭" if lost else "九重天劫  ·  最后一个月", 34, GOLD, true)
	var note = "按当前安排，结算后无法达到通关进度，妖村将失守。"
	if lost:
		note = ("小妖全部离村。" if game.kinds.is_empty() else "%s，妖村未能渡过天劫。" % game.calendar().date) + " 通关进度 %d / %d。" % [game.victory_progress(), game.orders.goal]
	mid(492, 400, 616, note, 20, PAPER)
	var hint = "可返回棋盘，提交任务或调整生产及士气供应。" if not lost else "下次可在警戒达到 100 前隐匿妖气，争取更多时间。"
	mid(492, 440, 616, hint, 17, MUTE)
	box(CANCEL, "34585b" if CANCEL.has_point(pointer) else INK)
	box(CONFIRM, PAPER if CONFIRM.has_point(pointer) else GOLD)
	mid(636, 505, 154, "查看棋盘" if lost else "返回调整")
	mid(810, 505, 154, "重新开始" if lost else "结束回合", 20, INK)


func draw_orders(preview):
	var x = 1210
	watch.badge(self, preview)
	orders_panel.draw_progress(self)
	if game.finished():
		box(END_TURN, GOLD)
		mid(x, 642, 354, "再建一座村庄", 23, INK, true)
		return
	if game.deadline_reached():
		mid(x + 12, 642, 330, "打开大王任务提交！", 21, GOLD, true)
		return
	var tint = INK if preview.possible else MUTE
	box(END_TURN, (PAPER if hovered(END_TURN) else GOLD) if preview.possible else "294946", 12, GOLD)
	var end_label = "结束回合"
	if game.alert.besieged():
		end_label += "  ·  还差 %d 进度" % (game.orders.goal - game.victory_progress())
	elif preview.alert_gain and game.alert.value + preview.alert_gain == game.Alert.LIMIT:
		end_label += "  ·  触发天劫"
	mid(x + 26, 630, 302, end_label, 24, tint, true)
	var summary = "%d 座开工  ·  木材 %+d  熟食 %+d" % [preview.active.size(), preview.delta["木材"], preview.delta["熟食"]]
	if not preview.possible:
		summary = "暂无产出，请检查岗位与配方"
		if game.card_mode and game.cards.sources.count(-1) == game.cards.SITE_COUNT:
			summary = "先从下方选一张资源牌放入绿色格"
		if preview.emergency and not game.hand:
			summary = "召回一只小妖应急采集" + preview.emergency
	elif preview.gathered:
		summary = "%d 座开工  ·  应急采集%s +1" % [preview.active.size(), preview.emergency]
	if preview.needs.relief:
		summary = "医馆用药 %d 份  ·  抵消 %d 点减产" % [preview.needs.medicine, preview.needs.relief]
	if preview.possible and preview.needs.next_penalty:
		var n = preview.needs
		var missing = []
		if n.fed < n.need:
			missing.append("缺 %d 口粮" % (n.need - n.fed))
		if n.fuel < n.due:
			missing.append("缺 %d 热力" % (n.due - n.fuel))
		summary = "、".join(missing) + "  ·  下回合每批 −%d" % n.next_penalty
		tint = "883a26"
	if preview.morale.departures:
		summary = "警告：%d 只小妖预计离村" % preview.morale.departures.size()
		tint = "883a26"
	elif preview.morale.earned:
		summary = "本月预计获得民心进度 +%d" % preview.morale.earned
	mid(x, 659, 354, summary, 16, tint)


func draw_hand():
	var cards = visible_cards()
	var info = game.message
	if dialog == "source":
		info = "为%s选择高亮的空闲资源点。右键或 Esc 取消。" % game.buildings[plot]
	if moving >= 0:
		info = "移动「%s」 ·  点建筑交换位置，或点空格搬迁。资源关联与岗位保留。Esc 取消。" % game.buildings[moving]
	if selected >= 0:
		info = Village.YAO[game.kinds[selected]] + "  ·  士气 %d" % game.morale.values[game.kinds[selected]] + "  ·  点建筑指派岗位，点手牌区空白处召回。"
	if not dialog and moving < 0 and not game.locked():
		var index = monthly.pressed if dragging else monthly.selected
		if index < 0:
			index = monthly.at(game, pointer)
		if index >= 0:
			info = monthly.hint(game, index)
		elif selected < 0 and not dragging:
			for i in game.BOARD_SIZE:
				if hovered(tile(i)) and game.buildings[i]:
					var effect = "  ·  " + game.site_effect(i) if game.site_name(i) else ""
					info = game.site_label(i) + effect + "  ·  点建筑查看生产与升级，右键召回小妖。"
	txt(40, 730, 1240, info, 18, PAPER)
	txt(954, 701, 205, "常驻小妖   ·   待命 %d" % game.hand.size(), 19, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	if game.hand.size() > PAGE_SIZE:
		for rect in [PAGE_LEFT, PAGE_RIGHT]:
			box(rect, "375751" if hovered(rect) else INK, 8, MUTE)
			mid(
				rect.position.x,
				rect.position.y + rect.size.y / 2,
				rect.size.x,
				"‹" if rect == PAGE_LEFT else "›",
				25
			)
		mid(1364, 716, 101, "%d / %d" % [page + 1, 1 + (game.hand.size() - 1) / PAGE_SIZE], 17)
	txt(1160, 701, 130 if game.hand.size() > PAGE_SIZE else 390, "右键召回", 16, MUTE, HORIZONTAL_ALIGNMENT_RIGHT)
	box(Rect2(944, 748, 624, 138), "19383c", 15, "355351")
	if game.hand.is_empty():
		mid(944, 797, 624, "常驻小妖全部在岗", 24, MUTE, true)
		mid(944, 837, 624, "右键召回，或拖动小妖交换岗位。", 18, MUTE)
	for i in cards:
		var r = card(i)
		var uid = game.hand[i]
		var id = game.kinds[uid]
		var x = r.position.x
		var tone = TONES[game.job_row(id)]
		var focus = hovered(r) or selected == uid
		box(r, "fff1d1" if focus else "ead9b6", 12, GOLD if focus else "94794d", 3 if focus else 1)
		if r.size.y < 100:
			var y = r.position.y
			portrait(x + 29, y + 29, id, 20)
			mid(x + 52, y + 17, 89, Village.YAO[id], 18, INK, true)
			mid(x + 52, y + 40, 89, "士气 %d" % game.morale.values[id] if game.card_mode else Village.JOB[id] + " +1", 15, INK)
		else:
			portrait(x + 72, 791, id, 25)
			mid(x + 3, 829, 139, Village.YAO[id], 19, INK, true)
			box(Rect2(x + 6, 844, 133, 27), INK, 6)
			mid(x + 6, 857, 133, ("%s +1 · %d" % [Village.JOB[id], game.morale.values[id]]) if game.card_mode else Village.JOB[id] + " +1", 14, tone)


func draw_dialog():
	draw_rect(Rect2(0, 0, 1600, 900), Color("081a20d9"))
	box(Rect2(198, 201, 1204, 459), "1c3c3d", 20, "967b50", 2)
	var title = "美酒招募   /   选择一位进阶小妖" if with_wine else "招妖幡   /   选择一位新伙伴"
	mid(300, 250, 1000, title, 28, GOLD, true)
	for j in choices.size():
		var action = choices[j]
		var r = choice_rect(j)
		var x = r.position.x
		var focus = r.has_point(pointer)
		box(r, "385b50" if focus else "122e33", 13, GOLD if focus else "54736a", 2)
		if action >= 4:
			txt(x + 12, 320, 48, "进阶", 16, GOLD)
		portrait(x + 108, 352, action, 36)
		mid(x + 8, 410, 200, Village.YAO[action], 23, PAPER, true)
		mid(x + 8, 448, 200, game.specialty(action), 17, MUTE)
	var pay = game.payment(fruit_first, with_wine)
	box(PAY, "3a5f54" if PAY.has_point(pointer) else INK, 9, "719586")
	var ingredients = "%d 粮食 + %d 野果" % [pay["粮食"], pay["野果"]]
	if with_wine:
		ingredients += " + %d 酒水" % pay["酒水"]
	mid(570, 526, 460, ingredients + "   /   点击切换优先项", 18, PAPER)
	if not game.alert.besieged():
		mid(380, 564, 840, "小妖入村，警戒 +1", 17, GOLD)
	box(BACK, "43655c" if BACK.has_point(pointer) else "2e504d", 10)
	mid(681, 610, 238, "取消    Esc", 18)

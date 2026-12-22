extends "res://ui/art.gd"

const CALENDAR = Rect2(32, 112, 1536, 40)
const BOARD_TOP = 160
const HAND = Rect2(32, 748, 1536, 138)
const SEAL = Rect2(1232, 523, 310, 55)
const END_TURN = Rect2(1232, 591, 310, 70)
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

var game = Village.new(null, true)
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
var deal_time = 0.45


func _ready():
	setup_fonts()
	queue_redraw()


func _process(delta):
	if dialog == "battle" and arena.update(delta):
		queue_redraw()
	if deal_time > 0.0:
		deal_time = maxf(0, deal_time - delta)
		queue_redraw()
	if flash > 0.0:
		flash = maxf(0, flash - delta)
		queue_redraw()


# 后山八格。工坊、灵境各五格靠左，村落五格在右侧，右下格查看口粮。
func row_summary(row):
	return Rect2(1054, 510, 138, 165) if row == 1 else Rect2(-100, -100, 0, 0)


func tile(i):
	var row = Village.row_of(i)
	var offset = i - Village.row_start(row)
	var col = 5 + offset % 3 if row == 1 else offset
	var band = 1 + offset / 3 if row == 1 else maxi(0, row - 1)
	return Rect2(32 + col * 146, BOARD_TOP + band * 175, 138, 165)


func job_rect(i):
	var pos = tile(i).position
	return Rect2(pos.x + 6, pos.y + 6, 126, 35)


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


func start_move(i):
	dismiss()
	moving = i


func spend(cost, operation):
	warning = game.production.protected_spend(game.stock, cost)
	if warning:
		pending = operation
		dialog = "spend"
		return
	operation.call()
	dismiss()


func dismiss():
	moving = -1
	pending = Callable()
	warning = ""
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
				var guest = game.cards.guest_plot
				if guest >= 0 and tile(guest).has_point(pointer):
					game.cards.recall()
					game.message = "帮工已召回，可重新指派。"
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
			if not game.trade.unlocked(action):
				if action in game.trade.deck:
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
	game = Village.new(null, true)
	deal_time = 0.45
	flash = 0
	page = 0
	dismiss()


func finish_month():
	flash = 0.65 if game.end_turn() else 0.0
	if flash and not game.locked():
		deal_time = 0.45
	clear_selection()
	if game.lost():
		show_panel("defeat")


func click(p):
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
		if CONFIRM.has_point(p):
			pending.call()
			dismiss()
		elif CANCEL.has_point(p):
			dismiss()
		return
	if dialog in ["production", "inventory", "upkeep", "calendar"]:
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
	if RESET.has_point(p) or (game.finished() and SEAL.has_point(p)):
		clear_selection()
		dialog = "reset"
		return
	if game.locked():
		if not game.finished() and SEAL.has_point(p):
			spend({"灵力": Village.COSTS[game.level]}, game.unseal)
		return
	if game.card_mode and not game.cards.has_building() and monthly.rect(game.cards.BUILDING).has_point(p):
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
	if SEAL.has_point(p):
		spend({"灵力": Village.COSTS[game.level]}, game.unseal)
		return
	if END_TURN.has_point(p):
		if game.alert.left(game.turns) == 1:
			var preview = game.simulate()
			if preview.possible and preview.stock["灵力"] < game.remaining_spirit():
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
				if game.site_name(i):
					game.message = "资源格 %d 对应右侧 %d 号建筑格。未开发的资源可右键收回。" % [i + 1, i + 1]
				else:
					game.message = "先从下方本局资源牌中选一张，放进此格。"
			elif game.card_mode and i < game.MOUNTAIN_SIZE and not game.site_name(i):
				clear_selection()
				game.message = "先将资源牌放进左侧 %d 号资源取得格。" % (i - game.cards.SITE_COUNT + 1)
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
			var end = "天劫已结束" if game.lost() else "灵力已足  ·  立即解封"
			mid(x + 8, y, 328, "大王归来" if game.won() else end, 18, GOLD, true)
			continue
		if not report:
			mid(x + 8, y, 328, "最后一月  ·  立即解封", 18, GOLD, true)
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
	for k in Village.RESOURCES.size():
		var key = Village.RESOURCES[k]
		var x = 280 + (k % 6) * 183
		var y = 19 + (k / 6) * 34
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
	draw_seals(preview)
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
	elif dialog in ["production", "inventory", "upkeep", "calendar"]:
		panel.draw(self)
	elif dialog == "manage":
		management.draw(self)
	elif dialog == "demolish":
		management.draw_demolition(self)
	elif dialog == "spend":
		draw_rect(Rect2(0, 0, 1600, 900), Color("091c22cc"))
		box(Rect2(468, 325, 664, 250), "214244", 20, GOLD)
		mid(486, 378, 628, "使用保留的物资？", 30, GOLD, true)
		mid(486, 432, 628, warning, 20)
		box(CANCEL, "34585b" if CANCEL.has_point(pointer) else INK)
		box(CONFIRM, PAPER if CONFIRM.has_point(pointer) else GOLD)
		mid(636, 505, 154, "取消")
		mid(810, 505, 154, "继续使用", 20, INK)
	elif dialog and dialog != "reset":
		draw_dialog()
	if dialog == "reset":
		draw_rect(Rect2(0, 0, 1600, 900), Color("091c22cc"))
		box(Rect2(542, 325, 516, 250), "214244", 20, GOLD)
		mid(555, 380, 490, "重新生成地图？", 32, GOLD, true)
		mid(555, 430, 490, "后山和天气将重新生成，当前村庄与进度将清空。", 20)
		box(CANCEL, "34585b" if CANCEL.has_point(pointer) else INK)
		box(CONFIRM, PAPER if CONFIRM.has_point(pointer) else GOLD)
		mid(636, 505, 154, "继续游戏")
		mid(810, 505, 154, "重新开始", 20, INK)


# 顶排左侧放资源，右侧相同编号建采集建筑。只在建筑格显示岗位。
func draw_source_pair(i):
	var r = tile(i)
	var x = r.position.x
	var y = r.position.y
	var count = game.cards.SITE_COUNT
	var source = i < count
	var num = i % count
	var other = num + count if source else num
	var land = game.site_name(i)
	var highlight = hovered(r) or hovered(tile(other))
	var tone = GREEN if source else GOLD
	var label = "放入资源牌" if source else "等待资源"
	var title = "资源取得  %d" if source else "采集建筑  %d"
	var detail = "从下方选牌" if source else "对应资源格 %d" % (num + 1)
	if land:
		var buildings = " / ".join(game.options_at(num + count))
		if source:
			detail = land
			label = game.site_effect(i) if game.site_bonus(i) else monthly.outputs(game, game.site(i))
		else:
			detail = buildings
			label = "合成 · %d 木材" % game.BUILD_COST
			if game.cards.has_building() and game.cards.can_place(game, game.cards.hand[game.cards.BUILDING].name, i):
				label = "放置 " + game.cards.hand[game.cards.BUILDING].name
				highlight = true
			elif moving >= 0 and not game.move_error(moving, i):
				label = "移到这里"
				highlight = true
	var fill = "224838" if source else "403b2d"
	box(r, fill if land or highlight else "172f30", 12, PAPER if highlight else tone, 3 if highlight else 1)
	box(Rect2(x + 6, y + 6, 126, 30), tone, 6)
	mid(x + 6, y + 21, 126, title % (num + 1), 17, INK, true)
	if source and land:
		landscape_icon(x + 69, y + 70, land)
	else:
		dot(x + 69, y + 70, 24, INK)
		mid(x + 40, y + 69, 58, "＋" if source or land else "—", 28, tone if source or land else MUTE)
	mid(x + 4, y + 111, 130, detail, 17, PAPER if land else MUTE, true)
	box(Rect2(x + 6, y + 128, 126, 29), INK, 6)
	mid(x + 7, y + 142, 124, label, 16, tone if land or source else MUTE)


func draw_grid(preview):
	var worker = pressed if dragging else selected
	for i in Village.BOARD_SIZE:
		var row = Village.row_of(i)
		var r = tile(i)
		var x = r.position.x
		var y = r.position.y
		var b = game.buildings[i]
		var tone = TONES[row]
		var hover = hovered(r)
		var ready = moving >= 0 and not game.move_error(moving, i)
		var paired = game.card_mode and row == 0 and i >= game.cards.SITE_COUNT and hovered(tile(i - game.cards.SITE_COUNT))
		var border = GOLD if hover or ready or moving == i or paired else tone
		if game.card_mode and row == 0 and not b:
			draw_source_pair(i)
			continue
		if not b:
			var special = row == 0 and game.site_bonus(i) > 0
			var edge = GOLD if special else border
			var fill = ["213f38", "3e3931", "292f40", "193d40"][row]
			box(r, "34594f" if hover else fill, 12, edge, 2 if special or hover else 1)
			mid(x + 5, y + 20, 128, game.terrain[i] if row == 0 else Village.ROWS[row][0] + "空地", 18, edge, true)
			if row == 0:
				landscape_icon(x + 69, y + 68, game.terrain[i])
				mid(x + 4, y + 108, 130, " / ".join(game.options_at(i)), 16, PAPER)
			else:
				dot(x + 69, y + 69, 27, INK)
				line(x + 57, y + 69, x + 81, y + 69, edge, 3)
				line(x + 69, y + 57, x + 69, y + 81, edge, 3)
				mid(x + 3, y + 108, 132, ["", "住房 · 招募", "加工 · 烹饪", "制贡 · 供奉"][row], 15, tone)
			var label = "合成建筑" if game.card_mode else "建造"
			if special:
				label = "产量 +%d" % game.site_bonus(i) + (" · " + game.extra_product(i) if game.extra_product(i) else "")
			if ready:
				label = "移到这里"
			elif game.cards.has_building() and game.cards.can_place(game, game.cards.hand[game.cards.BUILDING].name, i):
				label = "放置 " + game.cards.hand[game.cards.BUILDING].name
				box(r, "ffffff08", 12, GOLD, 3)
			box(Rect2(x + 7, y + 127, 124, 30), INK, 7)
			mid(x + 8, y + 142, 122, label, 16, edge)
			continue
		var glow = flash > 0 and i in game.active
		box(r, "43634e" if glow else ("315653" if hover else "214446"), 12, border, 2)
		var job = job_rect(i)
		var assigned = game.worker_kind(i) >= 0
		var highlight = worker >= 0 and game.slots[i] != worker
		box(job, "395951" if highlight else INK, 7, GOLD if highlight else "476960")
		if assigned:
			portrait(x + 26, y + 23, game.worker_kind(i), 13)
			mid(x + 42, y + 23, 88, game.worker_label(i), 15, GOLD if game.worker_bonus(i) else PAPER)
		else:
			mid(x + 7, y + 23, 124, "＋ 指派小妖" if row != 1 else "＋ 可派助手", 16, GOLD if highlight else MUTE)
		hut(x + 69, y + 75, row, b)
		if game.card_mode and row == 0:
			dot(x + 117, y + 61, 13, GOLD)
			mid(x + 104, y + 61, 26, i - game.cards.SITE_COUNT + 1, 16, INK, true)
		mid(x + 4, y + 111, 130, "%s · %d级" % [b, game.tiers[i] + 1], 17, PAPER, true)
		var result = game.describe(b, game.tiers[i], game.worker_bonus(i))
		if i in preview.details:
			var step = preview.details[i]
			result = step.status
			if step.key:
				result = "%s +%d" % [Village.Recipes.BOOK[step.key].product, step.amount]
				if step.extra:
					result += "  " + step.extra + "+1"
		box(Rect2(x + 7, y + 127, 124, 30), INK, 7)
		mid(x + 8, y + 142, 122, result + "  ›", 16, tone)
	var n = preview.needs
	var pos = row_summary(1).position
	box(row_summary(1), "304c48" if hovered(row_summary(1)) else "19383c", 12, "71897a")
	mid(pos.x, pos.y + 23, 138, "口粮与篝火", 18, GOLD, true)
	symbol(pos.x + 26, pos.y + 65, "熟食")
	mid(pos.x + 48, pos.y + 65, 80, "%d / %d" % [n.fed, n.need], 18, PAPER if n.fed == n.need else "ffae86")
	symbol(pos.x + 26, pos.y + 104, "木炭")
	mid(pos.x + 48, pos.y + 104, 80, "%d / %d" % [n.fuel, n.due], 18, PAPER if n.fuel == n.due else "ffae86")
	mid(pos.x, pos.y + 142, 138, "调整用量  ›", 16, MUTE)


func draw_calamity(preview):
	var lost = game.lost()
	draw_rect(Rect2(0, 0, 1600, 900), Color("091c22de"))
	box(Rect2(467, 282, 666, 305), "402e32", 20, "ef9479", 2)
	mid(480, 340, 640, "妖村覆灭" if lost else "九重天劫  ·  最后一个月", 34, GOLD, true)
	var missing = game.remaining_spirit() - (game.stock if lost else preview.stock)["灵力"]
	var note = "按当前安排，结算后仍差 %d 灵力，妖村将失守。" % missing
	if lost:
		note = "%s，妖村未能渡过天劫。解开 %d 层，还差 %d 灵力。" % [game.calendar().date, game.level, missing]
	mid(492, 400, 616, note, 20, PAPER)
	var hint = "可以返回棋盘，调整岗位或祭坛配方。" if not lost else "下次可在警戒达到 100 前隐匿妖气，争取更多时间。"
	mid(492, 440, 616, hint, 17, MUTE)
	box(CANCEL, "34585b" if CANCEL.has_point(pointer) else INK)
	box(CONFIRM, PAPER if CONFIRM.has_point(pointer) else GOLD)
	mid(636, 505, 154, "查看棋盘" if lost else "返回调整")
	mid(810, 505, 154, "重新开始" if lost else "结束回合", 20, INK)


func draw_seals(preview):
	var x = 1210
	var level = game.level
	watch.badge(self, preview)
	box(Rect2(x, 267, 354, 412), "1e4142", 16, "816f4d")
	tower(x, 267, level, game.alert.stage())
	mid(x, 417, 354, "锁妖塔   ·   %d / 5" % level, 24, GOLD, true)
	for j in 5:
		var dx = x + 28 + j * 62
		var on = level == j
		box(Rect2(dx, 437, 51, 32), GOLD if level > j else INK, 8, GOLD if on else "47635c")
		mid(dx, 453, 51, Village.SEALS[j], 17, INK if level > j else PAPER if on else MUTE)
	if game.finished():
		mid(x, 495, 354, "大王重获自由！" if game.won() else "妖村覆灭", 26, GOLD, true)
		box(SEAL, GOLD)
		mid(x, SEAL.get_center().y, 354, "再建一座村庄", 23, INK, true)
		return
	var cost = Village.COSTS[level]
	var got = game.stock["灵力"]
	mid(x, 488, 354, "灵力   %d / %d" % [got, cost], 20)
	box(Rect2(x + 24, 505, 306, 8), INK, 4)
	if got > 0:
		box(Rect2(x + 24, 505, 306 * minf(float(got) / cost, 1), 8), "7cdbcb", 4)
	var ready = got >= cost
	box(SEAL, "69ceae" if ready else "315557", 10, PAPER if hovered(SEAL) else "52716b")
	var label = "解开「%s」" % Village.SEALS[level]
	if level == 4:
		label += "  ·  大王回家"
	elif not game.alert.besieged():
		var arrival = game.kinds.size() < game.pop_limit()
		var gain = game.Alert.SEALS[level] + int(arrival)
		if game.alert.value + gain >= game.Alert.LIMIT:
			label += "  ·  触发天劫"
		else:
			label += "  ·  " + ("含入村 " if arrival else "") + "警戒 +%d" % gain
	mid(x + 26, SEAL.get_center().y, 302, label, 20, INK if ready else MUTE, true)
	if game.deadline_reached():
		mid(x + 12, 619, 330, "灵力已足，立即解封！", 21, GOLD, true)
		return
	var tint = INK if preview.possible else MUTE
	box(END_TURN, (PAPER if hovered(END_TURN) else GOLD) if preview.possible else "294946", 12, GOLD)
	var end_label = "结束回合"
	if game.alert.besieged():
		end_label += "  ·  还差 %d 灵力" % maxi(0, game.remaining_spirit() - got)
	elif preview.alert_gain and game.alert.value + preview.alert_gain == game.Alert.LIMIT:
		end_label += "  ·  触发天劫"
	elif preview.possible:
		end_label += "  ·  换帮工"
	mid(x + 26, 613, 302, end_label, 24, tint, true)
	var summary = "%d 座开工  ·  净变化  贡品 %+d  灵力 %+d" % [
		preview.active.size(), preview.delta["贡品"], preview.delta["灵力"]
	]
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
	mid(x, 643, 354, summary, 16, tint)


func draw_hand():
	var cards = visible_cards()
	var info = game.message
	if moving >= 0:
		info = "移动「%s」 ·  点同一区域的建筑交换位置，或点空地搬迁。Esc 取消。" % game.buildings[moving]
		if Village.row_of(moving) == 0:
			info = "移动「%s」 ·  选择兼容地块。交换时双方都须符合地形，地形加成留在原地。" % game.buildings[moving]
			for target in Village.MOUNTAIN_SIZE:
				if not hovered(tile(target)) or target == moving:
					continue
				var reason = game.move_error(moving, target)
				if reason:
					info = reason + "  请选择其他资源点。"
				else:
					info = "迁入%s  ·  %s  →  %s" % [
						game.site_name(target), game.site_effect(moving), game.site_effect(target)
					]
				break
	if selected >= 0:
		info = Village.YAO[game.kinds[selected]] + "  ·  点建筑指派岗位，点手牌区空白处召回。"
	if not dialog and moving < 0 and not game.locked():
		var index = monthly.pressed if dragging else monthly.selected
		if index < 0:
			index = monthly.at(game, pointer)
		if index >= 0:
			info = monthly.hint(game, index)
		elif selected < 0 and not dragging:
			for i in game.MOUNTAIN_SIZE:
				if hovered(tile(i)) and game.buildings[i]:
					info = game.site_label(i) + "  ·  " + game.site_effect(i) + "  ·  点建筑查看生产与升级，右键召回小妖。"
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
			mid(x + 52, y + 40, 89, Village.JOB[id] + " +1", 15, INK)
		else:
			portrait(x + 72, 791, id, 25)
			mid(x + 3, 829, 139, Village.YAO[id], 19, INK, true)
			box(Rect2(x + 6, 844, 133, 27), INK, 6)
			mid(x + 6, 857, 133, Village.JOB[id] + " +1", 16, tone)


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

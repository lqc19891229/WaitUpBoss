extends RefCounted

const ENTRY = Rect2(1232, 365, 310, 49)
const GROWTH = Rect2(1232, 423, 310, 48)
const TASK_CLOSE = Rect2(673, 631, 254, 52)
const CLOSE = Rect2(673, 650, 254, 52)
const HINTS = {"连续": "连续满足口粮与热力，中断重计", "生产": "接令后累计产量，不扣库存", "交付": "提交时扣除所列物资", "拥有": "提交时检查村庄现状"}


func card(j):
	return Rect2(362 + j * 444, 317, 432, 244)


func click(ui, p):
	var g = ui.game
	var orders = g.orders
	if ui.dialog != "orders":
		if ENTRY.has_point(p):
			ui.show_panel("orders")
			return true
		if GROWTH.has_point(p):
			ui.show_panel("growth")
			return true
		return false
	if TASK_CLOSE.has_point(p):
		ui.dismiss()
		return true
	if g.finished():
		return true
	for j in 2:
		if not card(j).has_point(p):
			continue
		ui.clear_selection()
		if orders.selected == j:
			if orders.ready(g):
				ui.spend(orders.cost(), orders.claim.bind(g))
			else:
				g.message = HINTS[orders.current().type] + "。达标后再提交。"
		elif not g.locked():
			if orders.selected >= 0:
				ui.show_panel("switch_order", j)
			else:
				orders.accept(g, j)
		return true
	return true


func draw_cards(ui):
	var g = ui.game
	var orders = g.orders
	var stage = orders.completed.size()
	ui.draw_rect(Rect2(0, 0, 1600, 900), Color("091c22dc"))
	ui.box(Rect2(324, 183, 952, 535), "193b3d", 20, ui.GOLD, 2)
	ui.mid(346, 233, 908, "大王任务", 34, ui.GOLD, true)
	ui.mid(346, 273, 908, "通关进度 %d / %d   ·   任务 %d   +   民心 %d" % [g.victory_progress(), orders.goal, stage, g.morale.points], 21)
	ui.box(TASK_CLOSE, ui.PAPER if TASK_CLOSE.has_point(ui.pointer) else ui.GOLD)
	ui.mid(673, 657, 254, "返回棋盘", 21, ui.INK, true)
	if g.finished():
		ui.mid(362, 359, 876, "万妖谷  ·  " + ("大王归来" if g.won() else "妖村覆灭"), 28, ui.GOLD, true)
		ui.mid(362, 415, 876, "历时 %d 个月   ·   任务 %d  +  民心 %d" % [g.turns, stage, g.morale.points], 19)
		var text = "、".join(orders.completed) if stage else ("民心得胜，大王归来。" if g.won() else "重新开局，选择第一道任务。")
		ui.mid(362, 473, 876, text, 18, ui.MUTE)
		return
	for j in 2:
		var r = card(j)
		var x = r.position.x
		var active = orders.selected == j
		var ready = active and orders.ready(g)
		var other = orders.selected >= 0 and not active
		var o = orders.offers[stage][j]
		var tone = ui.GREEN if active else (ui.MUTE if other else ui.GOLD)
		var focus = r.has_point(ui.pointer) and not (other and g.locked())
		ui.box(r, "254e42" if active else "213a3e", 12, ui.PAPER if focus else tone, 2 if active or focus else 1)
		ui.box(Rect2(x + 16, 335, 69, 28), tone, 6)
		ui.mid(x + 16, 349, 69, o.type, 16, ui.INK, true)
		ui.txt(x + 100, 349, 316, o.name, 22, ui.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
		var goals = []
		for k in o.goals:
			var value = orders.count(g, o, k) if active or o.type in ["拥有", "交付"] else 0
			goals.append("%s %d/%d" % [k, value, o.goals[k]] + (" 月" if o.type == "连续" else ""))
		for k in goals.size():
			ui.mid(x + 9, 384 + k * 26, 414, goals[k], 19, tone, true)
		ui.mid(x + 9, 441, 414, HINTS[o.type], 16, ui.MUTE)
		var building_reward = orders.reward_card()
		if building_reward:
			ui.mid(x + 9, 473, 414, "额外奖励：%s建筑卡 ×1" % building_reward, 16, ui.GOLD)
		var action = "提交任务" if ready else ("进行中" if active else ("改接" if other else "接取"))
		if other and g.locked():
			action = "已关闭"
		var reward = g.material_label(o.reward) + " 和伙伴" if o.reward else "本局通关"
		ui.box(Rect2(x + 12, 499, 408, 48), tone if ready or focus else ui.INK, 8)
		ui.mid(x + 14, 523, 404, action + "   ·   " + reward, 18, ui.INK if ready or focus else tone, true)

	ui.mid(350, 593, 900, "接取或提交任务不会推进月份。改接会清除本轮累计进度。", 18, ui.MUTE)


func draw_progress(ui):
	var g = ui.game
	var orders = g.orders
	var tasks = orders.completed.size()
	var done = g.victory_progress()
	var x = 1210
	ui.box(Rect2(x, 267, 354, 214), "1e4142", 16, "816f4d")
	ui.mid(x, 293, 354, "通关进度   ·   %d / %d" % [done, orders.goal], 24, ui.GOLD, true)
	for j in orders.goal:
		ui.box(Rect2(x + 24 + 62 * j, 315, 57, 10), ui.GOLD if j < tasks else (ui.GREEN if j < done else ui.INK), 5)
	var progress_note = "任务 %d  + 民心 %d" % [tasks, g.morale.points]
	if g.finished():
		progress_note = "本局通关 · 大王归来" if g.won() else "本局结束 · 妖村覆灭"
	ui.mid(x + 12, 345, 330, progress_note, 18, ui.PAPER, true)
	var ready = not g.finished() and orders.selected >= 0 and orders.ready(g)
	var label = "大王任务  ·  查看 ›" if g.finished() else ("大王任务  ·  可提交 ›" if ready else "大王任务  ›")
	ui.box(ENTRY, ui.GOLD if ready else ("3b6557" if ui.hovered(ENTRY) else "2c5250"), 10, ui.GOLD)
	ui.mid(ENTRY.position.x, ENTRY.get_center().y, ENTRY.size.x, label, 22, ui.INK if ready else ui.GOLD, true)
	var powers = g.profile.POWERS
	var wins = g.profile.wins
	label = "大王能力   %d / %d   ›" % [mini(wins, powers.size()), powers.size()]
	ui.box(GROWTH, "3b6557" if ui.hovered(GROWTH) else "2c5250", 10, ui.GOLD)
	ui.mid(GROWTH.position.x, GROWTH.get_center().y, GROWTH.size.x, label, 19, ui.GOLD, true)


func draw_growth(ui):
	var profile = ui.game.profile
	ui.draw_rect(Rect2(0, 0, 1600, 900), Color("091c22dc"))
	ui.box(Rect2(324, 153, 952, 590), "193b3d", 20, ui.GOLD, 2)
	ui.mid(345, 220, 910, "大王能力   ·   已通关 %d 次" % profile.wins, 34, ui.GOLD, true)
	ui.mid(345, 272, 910, "能力在下一局自动生效，可叠加。重新开局保留已解锁的能力。", 19)
	for i in profile.POWERS.size():
		var power = profile.POWERS[i]
		var y = 349 + i * 93
		var enabled = i < profile.wins
		var tone = ui.GREEN if enabled else ui.MUTE
		ui.box(Rect2(386, y - 38, 828, 76), "264d45" if enabled else ui.INK, 10, tone)
		ui.symbol(429, y, power.resource)
		ui.txt(473, y, 170, power.name, 23, ui.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
		ui.txt(655, y, 274, "开局 %s +%d" % [power.resource, power.amount], 20)
		ui.mid(936, y, 235, "已解锁" if enabled else "累计通关 %d 次解锁" % (i + 1), 18, tone)
	ui.mid(380, 611, 840, profile.error if profile.error else "通关后自动保存到本机。每局的地图、建筑和任务单独计算。", 17, ui.MUTE)
	ui.box(CLOSE, ui.PAPER if CLOSE.has_point(ui.pointer) else ui.GOLD)
	ui.mid(673, 676, 254, "返回棋盘", 21, ui.INK, true)
